#!/usr/bin/env python3
"""Movimiento reconstruido en 3D a partir de un vídeo -> clip de cuerpo entero del atleta (y su versión espejo).

Entrada: .npz con J (fotogramas, 15 articulaciones, 3), en metros, y hacia arriba; `oido` y `nariz` para la cabeza, `apoyo` (tiempos de la mano) y
`dedos` (hacia dónde apuntan, ya en el sistema del clip).
Articulaciones: caderas, hombros, codos, muñecas, rodillas, tobillos y punteras (izquierda, derecha) y cabeza.
El avance del movimiento va por -x en la entrada y por +z en el clip.

Uso: video_a_clip.py entrada.npz salida_izq.json salida_der.json
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from scipy.ndimage import gaussian_filter1d
import cuerpo_entero as ce
AT, nrm, marco = ce.AT, ce.nrm, ce.marco
HL, HR, SL, SR, EL, ER, WL, WR, KL, KR, AL, AR, TL, TR, CAB = range(15)

def base(lado, arriba):
    x = nrm(lado); y = nrm(arriba - x * (arriba * x).sum(-1, keepdims=True)); return np.stack([x, y, np.cross(x, y)], -1)

def eje(da, db, cuerpo, d0, minimo=.30):
    """Eje de la rodilla o del codo: el que marca la flexión; estirado, el último bueno, llevado por el cuerpo."""
    cr = np.cross(da, db); s = np.linalg.norm(cr, axis=1); w = np.clip((s - .12) / minimo, 0, 1)
    loc = np.einsum('kji,kj->ki', cuerpo, cr / (s[:, None] + 1e-9)); n = len(s)
    peso = np.exp(-((np.arange(n)[:, None] - np.arange(n)[None]) / 7.) ** 2) * (w ** 2)[None] + 1e-4 * np.exp(-((np.arange(n)[:, None] - np.arange(n)[None]) / 40.) ** 2) * (w ** 2)[None]
    m = nrm(peso @ loc + 1e-7 * d0); return np.einsum('kij,kj->ki', cuerpo, m)

def eje_cadera(da, db, pel, tope=np.radians(38)):
    """Eje de la rodilla: el del muslo llevado sin torsión desde la pelvis, más el giro de cadera que se ve con la rodilla doblada."""
    n = len(da); L = np.einsum('kji,kj->ki', pel, da); ab = np.array([0., -1, 0]); w0 = np.zeros((n, 3))
    for k in range(n):
        v = np.cross(ab, L[k]); c = ab @ L[k]; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
        w0[k] = pel[k] @ ((np.eye(3) + K + K @ K / (1 + c + 1e-6)) @ np.array([1., 0, 0]))
    cr = np.cross(da, db); s = np.linalg.norm(cr, axis=1); q = np.clip((s - .2) / .4, 0, 1); u = cr / (s[:, None] + 1e-9)
    a = np.arctan2((np.cross(w0, u) * da).sum(-1), (w0 * u).sum(-1)); a = np.clip(a, -tope, tope) * (np.abs(a) < 2.2)
    a = gaussian_filter1d(a * q, 4) / (gaussian_filter1d(q, 4) + .15)
    return nrm(w0 * np.cos(a)[:, None] + np.cross(da, w0) * np.sin(a)[:, None])

def calzado(c):
    """Punto más bajo de calzado y pantalón. Las manos no cuentan: la palma aún no está doblada sobre el suelo."""
    return np.array([min(AT.malla(AT.fk(*ce.cuadro(c, k)), (p,))[:, 1].min() for p in ('zapatillas', 'pantalon')) for k in range(len(c["pel"]))])

def clip(J, oido, nariz, eventos, sal, s_mano):
    n = len(J); rot = {}
    esp = (J[:, SL] + J[:, SR] - J[:, HL] - J[:, HR]) / 2
    a0 = {k: AT.p0[k] for k in ce.HUESOS}
    pb0 = base(a0['thigh_l'] - a0['thigh_r'], (a0['upperarm_l'] + a0['upperarm_r'] - a0['thigh_l'] - a0['thigh_r']) / 2)
    pel = base(J[:, HL] - J[:, HR], esp) @ pb0.T
    tor = base(J[:, SL] - J[:, SR], esp) @ base(a0['upperarm_l'] - a0['upperarm_r'], (a0['upperarm_l'] + a0['upperarm_r'] - a0['thigh_l'] - a0['thigh_r']) / 2).T
    P, C = R.from_matrix(pel), R.from_matrix(tor); d = (P.inv() * C).as_rotvec()
    for h, t in (('pelvis', 0), ('spine_01', .35), ('spine_02', .7), ('spine_03', 1.)): rot[h] = (P * R.from_rotvec(d * t)).as_matrix() @ AT.r0[h]
    # el hombro acompaña al brazo: adelanta, sube o baja parte de lo que se aparta de su reposo
    for s, a_, b_ in (('l', SL, EL), ('r', SR, ER)):
        u0 = nrm(a0['lowerarm_' + s] - a0['upperarm_' + s]); u = np.einsum('kji,kj->ki', tor, nrm(J[:, b_] - J[:, a_])); v = np.cross(u0, u)
        an = np.arctan2(np.linalg.norm(v, axis=1), u @ u0); v = gaussian_filter1d(nrm(v + 1e-9) * (np.minimum(an * .24, np.radians(24)) * np.clip((np.pi - an) / .5, 0, 1))[:, None], 2, axis=0)
        rot['clavicle_' + s] = (C * R.from_rotvec(v)).as_matrix() @ AT.r0['clavicle_' + s]
    # cabeza: orejas y nariz, sin pasar de lo que gira un cuello
    cab = base(oido, np.cross(nariz, oido)); rel = (C.inv() * R.from_matrix(cab)).as_rotvec(); rel = gaussian_filter1d(rel, 3, axis=0)
    an = np.linalg.norm(rel, axis=1, keepdims=True); rel = rel * np.minimum(1, np.radians(55) / (an + 1e-9)); H = C * R.from_rotvec(rel)
    rot['Head'] = H.as_matrix() @ AT.r0['Head']; rot['neck_01'] = (C * R.from_rotvec(rel * .55)).as_matrix() @ AT.r0['neck_01']
    for s, (a, b, c, t) in {'l': (HL, KL, AL, TL), 'r': (HR, KR, AR, TR)}.items():
        da, db = nrm(J[:, b] - J[:, a]), nrm(J[:, c] - J[:, b]); w = eje_cadera(da, db, pel)
        for h, dd, h2 in ((f'thigh_{s}', da, f'calf_{s}'), (f'calf_{s}', db, f'foot_{s}')):
            d0 = a0[h2] - a0[h]; rot[h] = marco(dd, w) @ marco(d0, np.cross(nrm(d0), np.array([0, 0, -1.]))).T @ AT.r0[h]
        dt = nrm(J[:, t] - J[:, c]); d0 = a0[f'ball_{s}'] - a0[f'foot_{s}']
        F = marco(dt, w) @ marco(d0, np.cross(nrm(a0[f'calf_{s}'] - a0[f'thigh_{s}']), np.array([0, 0, -1.]))).T
        rot[f'foot_{s}'] = F @ AT.r0[f'foot_{s}']; rot[f'ball_{s}'] = F @ AT.r0[f'ball_{s}']
    for s, (a, b, c) in {'l': (SL, EL, WL), 'r': (SR, ER, WR)}.items():
        da, db = nrm(J[:, b] - J[:, a]), nrm(J[:, c] - J[:, b]); w = eje(da, db, tor, np.array([0., -1, 0]))
        for e in eventos:      # brazo que aguanta: el codo mira hacia donde apuntan los dedos, así la muñeca no se retuerce
            if e[0] == s and len(e) > 5:
                t = np.arange(n) / 60; m = np.clip((t - e[1] + .1) / .12, 0, 1) * np.clip((e[4] + .06 - t) / .12, 0, 1); m = gaussian_filter1d(m, 1.5)[:, None]
                w2 = nrm(np.cross(da, np.array(e[5]))); w = nrm(w * (1 - m) + w2 * (m + 1e-3))
        for h, dd, h2 in ((f'upperarm_{s}', da, f'lowerarm_{s}'), (f'lowerarm_{s}', db, f'hand_{s}')):
            d0 = a0[h2] - a0[h]; rot[h] = marco(dd, w) @ marco(d0, np.cross(nrm(d0), np.array([0, 0, 1.]))).T @ AT.r0[h]
        rot[f'hand_{s}'] = rot[f'lowerarm_{s}'] @ AT.r0[f'lowerarm_{s}'].T @ AT.r0[f'hand_{s}']
    off = (a0['thigh_l'] + a0['thigh_r']) / 2 - a0['pelvis']
    c = {"rot": {h: R.from_matrix(rot[h]) for h in ce.HUESOS}, "pel": (J[:, HL] + J[:, HR]) / 2 - pel @ off}
    ce.suaviza(c, 1.3)
    # el atleta es más ancho de hombros que la persona: con el cuerpo en la mano, sube lo justo para que ese brazo siga recto
    for e in eventos:
        if len(e) > 5:
            t = np.arange(n) / 60; m = gaussian_filter1d(np.clip((t - e[2] - .02) / .12, 0, 1) * np.clip((e[3] + .03 - t) / .12, 0, 1), 1.5)
            h = np.array([AT.fk(*ce.cuadro(c, k))[AT.nom['upperarm_' + e[0]]][:3, 3] for k in range(n)])
            c["pel"] = c["pel"] + gaussian_filter1d(J[:, SL if e[0] == 'l' else SR] - h, 2, axis=0) * m[:, None]
    lo = calzado(c); print('malla bajo el suelo: min', lo.min().round(3), 'máx', lo.max().round(3))
    c["pel"][:, 1] += gaussian_filter1d(np.maximum(-lo, 0), 2)
    ce.fija(c, alto_pie=.17); ce.manos(c, [e[:5] + [[0, 0], e[5]] if len(e) > 5 else e for e in eventos]); lo = ce.bajo(c); print('tras fijar', lo.min().round(3), lo.max().round(3))
    gir = {h: float(np.degrees(np.linalg.norm((c["rot"][h][:-1].inv() * c["rot"][h][1:]).as_rotvec(), axis=1).max() * 60)) for h in ce.HUESOS}
    print('giro máx °/s', sorted(((round(x), h) for h, x in gir.items()), reverse=True)[:6])
    ce.saca(c, sal, {"rumbo_fin": np.pi * s_mano, "fuente": "Reconstrucción 3D propia a partir de vídeo de referencia"})
    return c

if __name__ == "__main__":
    e = np.load(sys.argv[1]); g = np.array([[0, 0, 1.], [0, 1, 0], [-1, 0, 0]])      # -x -> +z
    J, o, nz = (e[k] @ g.T for k in ('J', 'oido', 'nariz')); ev = [list(x) for x in e['apoyo']]
    clip(J, o, nz, [['l', *x, d] for x, d in zip(ev, e['dedos'].tolist())], sys.argv[2], 1)
    E = np.array([-1., 1, 1]); par = [1, 0, 3, 2, 5, 4, 7, 6, 9, 8, 11, 10, 13, 12, 14]
    clip(J[:, par] * E, -o * E, nz * E, [['r', *x, [-d[0], d[1], d[2]]] for x, d in zip(ev, e['dedos'].tolist())], sys.argv[3], -1)
