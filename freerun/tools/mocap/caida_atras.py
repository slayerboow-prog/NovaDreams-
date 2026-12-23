#!/usr/bin/env python3
"""Caída hacia atrás completa, a velocidad real:
  A  empujón y dos pasos atrás .... CMU 141_31 (pasos reales) + reacción de tronco, cabeza y brazos
  B  el talón resbala, cae la cadera  puente de 0,4 s que respeta la velocidad de los dos lados, con el pie clavado
  C  manos atrás, impacto, giro sobre la mano, de pie y andando .... CMU 88_04, una sola toma sin cortes
Uso: caida_atras.py carpeta_npz salida.json"""
import sys, json, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from cuerpo_entero import AT, HUESOS, R, nrm, gaussian_filter1d, cuadro, entre, marco
FPS = 60.; EJE_Y = np.array([0, 1., 0])

def s5(x): x = np.clip(x, 0, 1); return x * x * x * (x * (x * 6 - 15) + 10)
def gira(c, a, pto=None):
    g = R.from_euler('y', a); c["rot"] = {h: g * v for h, v in c["rot"].items()}; c["pel"] = g.apply(c["pel"])
def corta(c, a, b): return {"rot": {h: v[a:b] for h, v in c["rot"].items()}, "pel": c["pel"][a:b].copy()}
def pon_k(c, k, rot, hs):
    for h in hs: c["q"][h][k] = R.from_matrix(rot[h]).as_quat()
def abre(c): c["q"] = {h: v.as_quat() for h, v in c["rot"].items()}
def cierra(c): c["rot"] = {h: R.from_quat(v) for h, v in c.pop("q").items()}
def donde(c, h): return np.array([AT.fk(*cuadro(c, k))[AT.nom[h]][:3, 3] for k in range(len(c["pel"]))])

def ik(rot, G, a, b, c, meta):
    """Dos huesos con bisagra de verdad: la rodilla apunta a donde mira el muslo y el codo queda por detrás del brazo."""
    at = -1. if a.startswith('thigh') else 1.; pa, pb, pc = (G[AT.nom[x]][:3, 3] for x in (a, b, c)); l1, l2 = np.linalg.norm(pb - pa), np.linalg.norm(pc - pb)
    v = meta - pa; d = np.clip(np.linalg.norm(v), .12, (l1 + l2) * .9985); u = nrm(v); d0 = nrm(AT.p0[b] - AT.p0[a]); h0 = np.cross(d0, np.array([0, 0, at])); f0 = nrm(np.cross(nrm(h0), d0))      # hacia dónde dobla en reposo
    w = rot[a] @ AT.r0[a].T; act = nrm(pb - pa); giro = entre(act, u); pol = -(giro @ w @ f0); pol = nrm(pol - u * (pol @ u))
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d); nb = pa + u * x + pol * np.sqrt(max(l1 * l1 - x * x, 0)); nc = pa + u * d; h = np.cross(u, -pol)
    for q, p, r, q2 in ((a, pa, nb, b), (b, nb, nc, c)):
        e0 = AT.p0[q2] - AT.p0[q]; rot[q] = marco(r - p, h) @ marco(e0, np.cross(nrm(e0), np.array([0, 0, at]))).T @ AT.r0[q]

def herm(p0, v0, p1, v1, T, t):
    x = (t / T)[:, None]; return (2 * x**3 - 3 * x**2 + 1) * p0 + (x**3 - 2 * x**2 + x) * T * v0 + (-2 * x**3 + 3 * x**2) * p1 + (x**3 - x**2) * T * v1
def curva(claves):
    """claves = [(t, R, w o None)]: giro que pasa por todas, con velocidad continua (Hermite en el espacio de giros)."""
    W = []
    for i, (t, q, w) in enumerate(claves):
        if w is None:
            (t0, q0, _), (t2, q2, _) = claves[i - 1], claves[i + 1]; w = ((q * q0.inv()).as_rotvec() / (t - t0) + (q2 * q.inv()).as_rotvec() / (t2 - t)) / 2
        W.append(w)
    def f(t):
        out = []
        for x in t:
            i = min(max(np.searchsorted([c[0] for c in claves], x, 'right') - 1, 0), len(claves) - 2); (a, qa, _), (b, qb, _) = claves[i], claves[i + 1]; T = b - a
            d = (qb * qa.inv()).as_rotvec(); out.append((R.from_rotvec(herm(np.zeros(3), W[i], d, W[i + 1], T, np.array([x - a]))[0]) * qa).as_quat())
        return np.array(out)
    return f

# ---- suelo y contactos, por partes del cuerpo ----
def grupos():
    g = []
    for nm, js, ib, P, J, W in AT.piel:
        m = np.array([AT.N[js[J[i, W[i].argmax()]]]['name'] for i in range(len(J))])
        for x in m:
            l = x[-1] if x[-2:] in ('_l', '_r') else ''
            b = x[:-2] if l else x
            if b == 'calf': g.append('pierna'); continue
            g.append(('pie_' if b in ('foot', 'ball') else 'mano_' if b in ('hand', 'lowerarm') or b[:-3] in ('thumb', 'index', 'middle', 'ring', 'pinky') else 'cuerpo') + (l if b in ('foot', 'ball', 'hand', 'lowerarm') or b[:-3] in ('thumb', 'index', 'middle', 'ring', 'pinky') else ''))
    return np.array(g)
GR = grupos()
def minimos(c):
    o = {g: [] for g in ('cuerpo', 'pie_l', 'pie_r', 'mano_l', 'mano_r')}
    for k in range(len(c["pel"])):
        y = AT.malla(AT.fk(*cuadro(c, k)))[:, 1]
        for g in o: o[g].append(y[GR == g].min())
    return {g: np.array(v) for g, v in o.items()}
def cubre(x, r=6, s=3.):
    """Curva suave que nunca queda por debajo de x."""
    from scipy.ndimage import maximum_filter1d
    return gaussian_filter1d(maximum_filter1d(x, 2 * r + 1), s)
def tramos_q(q, largo):
    o = []; k = 0
    while k < len(q):
        if q[k]:
            e = k
            while e + 1 < len(q) and (q[e + 1] or q[e + 2:e + 4].any()): e += 1
            if e - k >= largo: o.append((k, e))
            k = e + 1
        else: k += 1
    return o
def peso(n, k0, k1, sube=6): x = np.arange(n); return np.minimum(s5((x - k0 + sube) / sube), s5((k1 + sube - x) / sube))

BRAZOS = [b + l for b in ("clavicle_", "upperarm_", "lowerarm_", "hand_") for l in "lr"]
def vence(c, t1, claves):
    """Cintura en la caída: el tronco se vence hacia atrás lo que dicen las claves (t, grados hacia delante), repartido entre
    cadera, vientre y pecho; la cabeza aguanta mirando al frente y los brazos acompañan solo a medias."""
    n = len(c["pel"]); t = np.arange(n) / FPS; T = donde(c, 'neck_01') - donde(c, 'pelvis'); y = ce.rumbo(c, 0)
    ad = R.from_euler('y', y).apply([0, 0, 1.]); la = R.from_euler('y', y).apply([1., 0, 0]); hay = np.degrees(np.arctan2(T @ ad, T[:, 1]))
    from scipy.interpolate import PchipInterpolator as Pc
    k = np.array(claves, float); d = (Pc(k[:, 0], k[:, 1])(np.clip(t, 0, k[-1, 0])) - hay) * (1 - s5((t - t1 + .12) / .12)); d = gaussian_filter1d(d, 3.)
    aplica_giro(c, np.tile(la, (n, 1)), d, .45)
def yergue(c, a, b, grados):
    """Al levantarse sobre la mano, el pecho no se queda colgando: se acerca a la vertical."""
    n = len(c["pel"]); T = nrm(donde(c, 'neck_01') - donde(c, 'pelvis')); eje = np.cross(T, EJE_Y); L = np.linalg.norm(eje, axis=1, keepdims=True); eje = gaussian_filter1d(eje / np.maximum(L, 1e-3), 4., axis=0)
    x = np.arange(n) / FPS; m = (a + b) / 2; aplica_giro(c, nrm(eje), grados * s5((x - a) / (m - a)) * s5((b - x) / (b - m)), 0.)
def aplica_giro(c, eje, gr, cad):
    for h, p in [("pelvis", cad), ("spine_01", cad + (1 - cad) * .35), ("spine_02", cad + (1 - cad) * .7), ("spine_03", 1.), ("neck_01", .7), ("Head", .4)] + [(b, .55 if not b.startswith("clavicle") else 1.) for b in BRAZOS]:
        c["rot"][h] = R.from_rotvec(eje * np.radians(gr * p)[:, None]) * c["rot"][h]

def pies(c, ev, abre_pies=None):
    """Cada pie: clavado en planta mientras está apoyado, la suela justo en el suelo, y nunca por debajo."""
    n = len(c["pel"]); info = {}
    for vuelta in range(2):
        lo = minimos(c)
        for s in "lr":
            P = donde(c, 'foot_' + s); T = P.copy(); w = np.zeros(n); y = lo['pie_' + s]
            for k0, k1 in ev[s]:
                p = peso(n, k0, k1); cen = np.median(P[k0:k1 + 1], axis=0); T[:, [0, 2]] += (cen - P)[:, [0, 2]] * p[:, None]; w = np.maximum(w, p)
            if abre_pies is not None and vuelta == 0: T += abre_pies[s]
            T[:, 1] -= y * w; T[:, 1] += cubre(np.maximum(-(y * (1 - w)), 0), 3, 2.); info[s] = ev[s]
            abre(c)
            for k in range(n):
                rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; ik(rot, AT.fk(rot, c["pel"][k]), f'thigh_{s}', f'calf_{s}', f'foot_{s}', T[k]); pon_k(c, k, rot, (f'thigh_{s}', f'calf_{s}'))
            cierra(c)
    return info

def zancada(c, k0, largo=1.85, lento=1.65, sobra=5):
    """Al ponerse de pie sale con pasos largos: lo que avanza por delante del pie de empuje se alarga (cadera y pies a la vez, así
    el pie apoyado no patina) y el ritmo baja. La captura salía con pasitos de 36 cm cada 0,2 s."""
    from scipy.spatial.transform import Slerp
    n = len(c["pel"]) - sobra; P = {s: donde(c, 'foot_' + s)[:n] for s in "lr"}; ad = nrm((c["pel"][n - 1] - c["pel"][k0 + 6]) * [1, 0, 1]); o = P["r"][k0] * [1, 0, 1]
    def f(p): x = (p - o) @ ad - .06; b = .07; return p + ad * ((largo - 1) * b * np.logaddexp(0, x / b))[:, None]
    pel = f(c["pel"][:n]); P = {s: f(v) for s, v in P.items()}
    x = np.arange(n); vel = 1 + (lento - 1) * s5((x - k0) / 9.); T = np.r_[0, np.cumsum((vel[1:] + vel[:-1]) / 2)]; m = int(T[-1]) + 1; u = np.interp(np.arange(m), T, x)
    z = lambda v: np.stack([np.interp(u, x, v[:, i]) for i in range(3)], 1)
    c["rot"] = {h: Slerp(x, q[:n])(u) for h, q in c["rot"].items()}; c["pel"] = z(pel); P = {s: z(v) for s, v in P.items()}
    cad = {s: donde(c, 'thigh_' + s) for s in "lr"}; L = np.linalg.norm(AT.p0['calf_l'] - AT.p0['thigh_l']) + np.linalg.norm(AT.p0['foot_l'] - AT.p0['calf_l']); falta = np.zeros(m)
    for s in "lr": d = P[s] - cad[s]; falta = np.maximum(falta, -d[:, 1] - np.sqrt(np.maximum((L * .985)**2 - d[:, 0]**2 - d[:, 2]**2, 0)))
    c["pel"][:, 1] -= cubre(np.maximum(falta, 0) * (np.arange(m) > k0), 4, 4.); print("zancada: la cadera baja", falta.max().round(3)); abre(c)
    for s in "lr":
        for k in range(k0 - 6, m):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; ik(rot, AT.fk(rot, c["pel"][k]), f'thigh_{s}', f'calf_{s}', f'foot_{s}', P[s][k]); pon_k(c, k, rot, (f'thigh_{s}', f'calf_{s}'))
    cierra(c); return m

def escapula(c):
    """La clavícula va con el pecho y solo acompaña al brazo como en una persona: sube hasta 16° al levantarlo, 10° adelante o atrás."""
    p = c["rot"]["spine_03"]; r0 = AT.r0["spine_03"]
    for s, g in (("l", 1.), ("r", -1.)):
        base = p * R.from_matrix(r0.T @ AT.r0["clavicle_" + s]); u = (p * R.from_matrix(r0.T)).inv().apply(nrm(donde(c, 'lowerarm_' + s) - donde(c, 'upperarm_' + s)))      # brazo visto desde el pecho
        sube = gaussian_filter1d(16 * s5((u[:, 1] + .75) / 1.5), 3.); ad = gaussian_filter1d(np.clip(u[:, 2], -1, 1) * 10, 3.)
        M = p * R.from_matrix(r0.T); c["rot"]["clavicle_" + s] = M * R.from_euler('y', (-g * ad)[:, None], degrees=True) * R.from_euler('z', (g * sube)[:, None], degrees=True) * M.inv() * base

def separa(c, r0=.33):
    """Ninguna mano ni muñeca pasa por dentro de la cadera o la camiseta: se aparta en horizontal hasta r0 del eje del cuerpo."""
    n = len(c["pel"]); abre(c); X = {}
    for s in "lr":
        H = donde_q(c, 'hand_' + s); d = (H - c["pel"]) * [1, 0, 1]; L = np.linalg.norm(d, axis=1); alto = 1 - s5((np.abs(H[:, 1] - c["pel"][:, 1]) - .22) / .18)
        sent = 1 - s5((c["pel"][:, 1] - .45) / .25); e = np.maximum(r0 - L, 0) * alto * sent; e = cubre(e, 3, 2.5) * (e.max() > 0); lado = R.from_quat(c["q"]["pelvis"]).as_matrix() @ AT.r0["pelvis"].T @ np.array([1. if s == "l" else -1., 0, -.25])
        u = nrm(gaussian_filter1d(nrm(d + lado * [1, 0, 1] * .12), 3., axis=0)); X[s] = u * e[:, None]
        for k in np.flatnonzero(e > .003):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; ik(rot, AT.fk(rot, c["pel"][k]), f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}', H[k] + X[s][k]); pon_k(c, k, rot, (f'upperarm_{s}', f'lowerarm_{s}'))
        print("separa mano", s, "hasta", e.max().round(3), "m")
    cierra(c)
def esquiva(c, r0=.17):
    """El antebrazo rodea los muslos por fuera en vez de atravesarlos."""
    n = len(c["pel"])
    for vuelta in range(2):
        abre(c)
        for s in "lr":
            H, E = donde_q(c, 'hand_' + s), donde_q(c, 'lowerarm_' + s); A, B = donde_q(c, 'thigh_' + s), donde_q(c, 'calf_' + s); otra = donde_q(c, 'thigh_' + ('r' if s == 'l' else 'l')); fuera = nrm((A - otra) * [1, 0, 1]); e = np.zeros(n)
            for f in (0., .25, .5, .75):
                q = H * (1 - f) + E * f; ab = B - A; u = ((q - A) * ab).sum(1) / (ab * ab).sum(1); d = q - A - ab * np.clip(u, 0, 1)[:, None]; b = (d * fuera).sum(1); cc = (d * d).sum(1) - r0 * r0
                e = np.maximum(e, np.where((cc < 0) & (u > -.05) & (u < 1.05), -b + np.sqrt(np.maximum(b * b - cc, 0)), 0) / (1 - f * .7))
            e = cubre(np.minimum(e, .30), 3, 2.) if e.max() > 0 else e; e *= 1 - s5((c["pel"][:, 1] - .72) / .15)
            for k in np.flatnonzero(e > .003):
                rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; ik(rot, AT.fk(rot, c["pel"][k]), f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}', H[k] + fuera[k] * e[k]); pon_k(c, k, rot, (f'upperarm_{s}', f'lowerarm_{s}'))
            print("rodea muslo", s, e.max().round(3), "m en", int(e.argmax()))
        cierra(c)
def donde_q(c, h): return np.array([AT.fk({b: R.from_quat(c["q"][b][k]).as_matrix() for b in HUESOS}, c["pel"][k])[AT.nom[h]][:3, 3] for k in range(len(c["pel"]))])

def manos(c, ev, acerca={}):
    """Apoyo de mano: llega, la palma se posa y queda clavada mientras el cuerpo gira encima, y despega por los dedos."""
    n = len(c["pel"]); out = np.zeros((n, 2))
    for s, a, k0, k1, b in ev:
        P = donde(c, 'hand_' + s); cen = np.median(P[k0:k1 + 1], axis=0); x = np.arange(n); w = np.where(x < k0, s5((x - a) / (k0 - a)), np.where(x > k1, s5((b - x) / (b - k1)), 1.)) * ((x >= a) & (x <= b))
        H = donde(c, 'upperarm_' + s)[k0:k1 + 1].mean(0) - cen; cen = cen + H * [1, 0, 1] * acerca.get((s, k0), 0.)      # más debajo del hombro: el brazo empuja, no se tumba
        km = int(k0 + (k1 - k0) * .55); rk, pk = cuadro(c, km); G = AT.fk(rk, pk); fijo = ce.palma(rk, G, s, 1.2); abre(c)
        for k in range(a, min(b, n - 1) + 1):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; G = AT.fk(rot, c["pel"][k]); h = G[AT.nom['hand_' + s]][:3, 3]; q0 = R.from_matrix(rot['hand_' + s])
            meta = h * (1 - w[k]) + np.array([cen[0], .064, cen[2]]) * w[k]; ik(rot, G, f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}', meta)
            q1 = R.from_matrix(fijo); rot['hand_' + s] = (q0 * R.from_rotvec((q0.inv() * q1).as_rotvec() * w[k])).as_matrix(); pon_k(c, k, rot, (f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}'))
        cierra(c); out[:, 'lr'.index(s)] = np.maximum(out[:, 'lr'.index(s)], w)
    c["palma"] = out

def manos_fuera(c):
    lo = minimos(c); abre(c)
    for s in "lr":      # y si no apoya, no se mete en el suelo
        sube = cubre(np.maximum(.004 - lo['mano_' + s], 0), 3, 2.)
        for k in np.flatnonzero(sube > .002):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; G = AT.fk(rot, c["pel"][k]); ik(rot, G, f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}', G[AT.nom['hand_' + s]][:3, 3] + np.array([0, sube[k], 0])); pon_k(c, k, rot, (f'upperarm_{s}', f'lowerarm_{s}'))
    cierra(c)

def munecas(c, tope=78.):
    """La mano nunca se dobla más de lo que da una muñeca, y el giro del antebrazo se reparte."""
    abre(c)
    for s in "lr":
        a, m = R.from_quat(c["q"][f'lowerarm_{s}']), R.from_quat(c["q"][f'hand_{s}']); r0 = R.from_matrix(AT.r0[f'lowerarm_{s}'].T @ AT.r0[f'hand_{s}']); rel = (a.inv() * m) * r0.inv(); v = rel.as_rotvec(degrees=True)
        eje = AT.r0[f'lowerarm_{s}'].T @ nrm(AT.p0[f'hand_{s}'] - AT.p0[f'lowerarm_{s}']); tw = gaussian_filter1d(np.clip(v @ eje, -85, 85), 3); a = a * R.from_rotvec(eje * np.radians(tw * .5)[:, None])
        rel = (a.inv() * m) * r0.inv(); v = rel.as_rotvec(degrees=True); L = np.linalg.norm(v, axis=1); f = np.where(L > tope, (tope + (np.minimum(L, 180) - tope) * .15) / np.maximum(L, 1e-6), 1.); f = gaussian_filter1d(f, 2.)
        c["q"][f'lowerarm_{s}'] = a.as_quat(); c["q"][f'hand_{s}'] = (a * R.from_rotvec(np.radians(v * f[:, None])) * r0).as_quat()
    cierra(c)

def monta(D, A0=85, A1=102, C0=255, C1=300, TB=.40):
    A = ce.tramo(ce.Toma(D + '/141_31.npz'), A0, A1, [[0, 1.]]); C = ce.tramo(ce.Toma(D + '/88_04.npz'), C0 - 1, C1, [[0, 1.]]); nA = len(A["pel"])
    for c in (A, C): ce.suaviza(c, 1.)
    C = corta(C, 2, None)
    pA, pC = donde(A, 'foot_l'), donde(C, 'foot_l'); rA = donde(A, 'foot_r'); rC = donde(C, 'foot_r')
    # el pie izquierdo que acaba de pisar es el mismo que aguanta la caída; los dos apoyos dan el rumbo
    f = lambda v: np.arctan2(v[0], v[2]); gira(A, f(rC[0] - pC[0]) - f(rA[-1] - pA[-1]) + np.radians(12)); pA = donde(A, 'foot_l')
    A["pel"][:, [0, 2]] += (pC[0] - pA[-1])[[0, 2]]
    pie = lambda c, i: np.percentile([donde(corta(c, i, i + 1), f'foot_{s}')[0, 1] for s in "lr"], 0)
    A["pel"][:, 1] += .085 - np.percentile(np.r_[donde(A, 'foot_l')[:, 1], donde(A, 'foot_r')[:, 1]], 12)
    C["pel"][:, 1] += .085 - np.percentile(np.r_[donde(C, 'foot_l')[-40:, 1], donde(C, 'foot_r')[-40:, 1]], 12)
    # ---- reacción en los pasos: el pecho se va atrás, la cabeza se queda, luego el cuerpo se encoge para no caer
    n = nA; t = np.arange(n) / FPS; yA = ce.rumbo(A, n - 1); lado = R.from_euler('y', yA).apply([1., 0, 0]); T1 = t[-1]
    pecho = -13 * np.exp(-((t - .13) / .085)**2) + 24 * s5((t - .16) / (T1 - .16)); cab = 13 * np.exp(-((t - .11) / .07)**2) + 8 * s5((t - .25) / .3)
    for h, k in (("spine_01", .3), ("spine_02", .65), ("spine_03", 1.), ("clavicle_l", 1.), ("clavicle_r", 1.), ("upperarm_l", .8), ("upperarm_r", .8), ("lowerarm_l", .8), ("lowerarm_r", .8), ("hand_l", .8), ("hand_r", .8)):
        A["rot"][h] = R.from_rotvec(lado * np.radians(pecho * k)[:, None]) * A["rot"][h]
    for h, k in (("neck_01", .5), ("Head", 1.)): A["rot"][h] = R.from_rotvec(lado * np.radians(pecho * (.5 if h == "neck_01" else .15) + cab * k)[:, None]) * A["rot"][h]
    A["pel"][:, 1] -= .11 * s5((t - .1) / (T1 - .1)); 
    # ---- puente
    nB = round(TB * FPS); tb = np.arange(1, nB) / FPS; vp = lambda c, i, j: (c["pel"][j] - c["pel"][i]) / ((j - i) / FPS)
    N = nA + nB - 1 + len(C["pel"]); o = {"q": {}, "pel": np.zeros((N, 3))}; o["pel"][:nA] = A["pel"]; o["pel"][nA + nB - 1:] = C["pel"]
    o["pel"][nA:nA + nB - 1] = herm(A["pel"][-1], vp(A, -5, -1), C["pel"][0], vp(C, 0, 4), TB, tb)
    w_ = lambda q, i, j: (q[j] * q[i].inv()).as_rotvec() / ((j - i) / FPS)
    def dirige(h, sig, d):      # hueso apuntando a d desde su postura en la última pisada
        G = AT.fk(*cuadro(A, nA - 1)); u = G[AT.nom[sig]][:3, 3] - G[AT.nom[h]][:3, 3]; return R.from_matrix(entre(u, R.from_euler('y', yA).apply(d))) * A["rot"][h][nA - 1]
    # brazos: suben al frente y a los lados buscando el equilibrio, y después van atrás a buscar el suelo
    alza = {"upperarm_l": ("lowerarm_l", (.86, -.42, .28)), "lowerarm_l": ("hand_l", (.42, .02, .90)), "upperarm_r": ("lowerarm_r", (-.80, -.55, .20)), "lowerarm_r": ("hand_r", (-.30, .22, .93))}
    for h in HUESOS:
        qa, qc = A["rot"][h], C["rot"][h]; b = h[:-2]
        e = 8 if b in ("clavicle", "upperarm", "lowerarm", "hand") else 4 if h.startswith(("spine", "neck", "Head")) else 0      # el tronco y los brazos entran un poco después en la toma
        t0, t1 = (nA - 1) / FPS, (nA + nB - 1 + e) / FPS; cl = [(t0, qa[nA - 1], w_(qa, nA - 5, nA - 1)), (t1, qc[e], w_(qc, e, e + 4))]
        ini = nA
        if h in alza or b == "hand":
            ka = nA - 14; ini = ka + 1; q1 = dirige(h, *alza[h]) if h in alza else dirige("lowerarm_" + h[-1], *alza["lowerarm_" + h[-1]]) * A["rot"]["lowerarm_" + h[-1]][nA - 1].inv() * qa[nA - 1]
            cl = [(ka / FPS, qa[ka], w_(qa, ka - 4, ka)), (t0 + .10, q1, None), cl[1]]
        q = np.zeros((N, 4)); q[:nA] = qa.as_quat(); q[nA + nB - 1:] = qc.as_quat(); fin = nA + nB - 1 + e; q[ini:fin] = curva(cl)(np.arange(ini, fin) / FPS); o["q"][h] = q
    cierra(o); o["marcas"] = {"A": nA, "C": nA + nB - 1}
    return o

if __name__ == "__main__":
    D, sal = sys.argv[1:3]; c = monta(D); m = c["marcas"]; n = len(c["pel"]); g = -ce.rumbo(c, 0); gira(c, g); c0 = m["C"]; F = lambda x: int(round(c0 + (x - 255) * 2))
    vence(c, 1.12, [(0, 3), (.13, -11), (.30, -7), (.50, -2), (.70, 3), (.88, 9), (1.0, 2), (1.12, -12)]); yergue(c, F(265) / 60, F(284) / 60, 24.)
    # el tronco y las piernas (sin manos ni pies) descansan en el suelo
    lo = minimos(c)['cuerpo']; c["pel"][:, 1] += cubre(np.maximum(-lo, 0), 5, 3.)
    k = np.arange(n); w = s5((k - F(284)) / 14.); c["pel"][:, 1] = c["pel"][:, 1] * (1 - w) + gaussian_filter1d(c["pel"][:, 1], 7.) * w      # la cadera no bota al echar a andar
    P = {s: donde(c, 'foot_' + s) for s in "lr"}; y = minimos(c); ev = {}
    for s in "lr":
        v = np.linalg.norm(np.gradient(gaussian_filter1d(P[s], 1.5, axis=0), axis=0)[:, [0, 2]], axis=1) * FPS; ev[s] = tramos_q((v < np.where(k > F(286), 1.3, .75)) & (y['pie_' + s] < np.where(k > F(286), .11, .07)), 5)
    lat = R.from_euler('y', ce.rumbo(c, 0)).apply([1., 0, 0]); t = k / FPS; an = (.092 * (1 - s5((t - .74) / .24)))[:, None]
    pies(c, ev, {"l": lat * an, "r": -lat * an})      # base de los pies: no pisa en línea
    T = np.min(list(minimos(c).values()), axis=0); c["pel"][:, 1] -= gaussian_filter1d(np.where(k > F(283), np.maximum(T, 0), 0), 2.5); pies(c, ev)      # andando siempre hay un pie en el suelo
    n = zancada(c, F(283) + 2)
    ce_m = [("r", F(255) - 8, F(256), F(262), F(265)), ("l", F(255), F(258.5), F(266), F(269)), ("r", F(264.5), F(267), F(280), F(283.5))]
    escapula(c); separa(c); manos(c, ce_m, {('r', F(267)): .45}); esquiva(c); manos_fuera(c); munecas(c); manos_fuera(c)
    for h in HUESOS:
        q = c["rot"][h].as_quat()
        for k in range(1, n):
            if q[k] @ q[k - 1] < 0: q[k] = -q[k]
        c["rot"][h] = R.from_quat(nrm(gaussian_filter1d(q, 1.3, axis=0)))
    # dedos: 0 estirados, 1 puño. Sueltos al andar, se abren al perder el equilibrio y al buscar el suelo, planos en el apoyo
    D_ = [(0, .42, .46), (.2, .34, .40), (.45, .14, .20), (.75, .16, .24), (.95, .10, .06), (F(258) / 60, .05, .02), (F(268) / 60, .10, .02), (F(273) / 60, .36, .02), (F(281) / 60, .44, .10), (F(287) / 60, .46, .40), (n / 60, .46, .48)]
    from scipy.interpolate import PchipInterpolator as Pc
    c["dedos"] = np.round(Pc([d[0] for d in D_], [d[1:] for d in D_])(np.arange(n) / 60), 3).tolist()
    y = minimos(c); print("pasos", n, "dura", round(n / FPS, 2), "marcas s", {k: round(v / FPS, 2) for k, v in m.items()}, "pies", {s: [(round(a / 60, 2), round(b / 60, 2)) for a, b in v] for s, v in ev.items()})
    print("lo más hundido por parte", {g: (round(float(v.min()), 3), int(v.argmin())) for g, v in y.items()}); T = np.min(list(y.values()), axis=0); print("hueco máx", T.max().round(3), "en", int(T.argmax()))
    np.save(sal.replace('.json', '_y.npy'), T); ce.saca(c, sal, {"dedos": c["dedos"], "rumbo_fin": float(ce.rumbo(c, n - 1)), "de_pie": round(F(289) / FPS, 3), "fuente": "CMU mocap 141_31 y 88_04, mocap.cs.cmu.edu"})
