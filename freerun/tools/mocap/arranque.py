#!/usr/bin/env python3
"""ARRANCAR A CORRER DESDE PARADO con el cuerpo entero: CMU 143_03 (Start to Run), una sola toma: se deja caer, empuja con la
pierna de atrás y tres zancadas que se alargan. Encima, lo acordado para el juego: más inclinado, brazadas más grandes y barbilla
recogida; los pies no se mueven de donde pisaron.
Uso: arranque.py carpeta_npz salida_izq.json salida_der.json   (izq/der: pie que empuja)
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from caida_rueda import espejo, tobillos
AT = ce.AT
A, B = 32., 57.
RITMO = [[32, .46], [33.5, .50], [36, .72], [42, .64], [57, .68]]
INCLINA = [[0, .02], [.19, .74], [.31, .76], [.57, .46], [1.0, .44], [1.4, .52]]      # rad que se echa además hacia delante
# cuánto baja la cadera (m): se encoge sobre las piernas, se dispara y en cada paso recibe un poco menos agachado
AGACHA = [[0, 0], [.16, .42], [.29, .42], [.47, .12], [.60, .15], [.75, .11], [.91, .13], [1.05, .09], [1.4, .07]]
LARGO = 1.474                                                             # pasos más largos que los de la toma
SUBE = .13                                                               # m que sube además el pie que va por el aire: la rodilla, más arriba
BRAZOS = 1.75                                                            # brazadas más amplias que las de la toma

def donde(c, h): return np.array([AT.fk(*ce.cuadro(c, k))[AT.nom[h]][:3, 3] for k in range(len(c["pel"]))])

def echa(c, tabla, cabeza):
    """El tronco entero cae hacia delante desde la cadera y la cadera se adelanta; las piernas llegan a los mismos sitios."""
    n = len(c["pel"]); P = {s: donde(c, "foot_" + s) for s in "lr"}; z0 = c["pel"][0, 2]
    for s in "lr":
        x = P[s]; v = np.abs(np.gradient(x[:, 2])) * 60; aire = np.clip((v - 2.4) / 4., 0, 1); aire = ce.gaussian_filter1d(aire, 1.5); x[:, 1] += SUBE * aire; x[:, 2] = z0 + (x[:, 2] - z0) * LARGO
    c["pel"][:, 2] = z0 + (c["pel"][:, 2] - z0) * LARGO
    for k in range(n):
        a = np.interp(k / 60., *zip(*tabla)); f = ce.rumbo(c, k); lat = R.from_euler('y', f).apply([1., 0, 0]); g = R.from_rotvec(lat * a).as_matrix()
        rot, p = ce.cuadro(c, k); p = p - np.array([0, np.interp(k / 60., *zip(*AGACHA)), 0]); c["pel"][k] = p
        for h in ce.HUESOS:
            if not any(x in h for x in ("thigh", "calf", "foot", "ball")): rot[h] = g @ rot[h]
        cabeza = np.interp(k / 60., [0, .18, .32, .55], [-.12, -.50, -.50, -.12])      # encogido mira al frente
        gc = R.from_rotvec(lat * a * cabeza).as_matrix()
        rot["Head"] = gc @ rot["Head"]; rot["neck_01"] = R.from_rotvec(lat * a * cabeza * .5).as_matrix() @ rot["neck_01"]
        for s in "lr":
            fin = rot["foot_" + s].copy(); ce.ik(rot, AT.fk(rot, p), "thigh_" + s, "calf_" + s, "foot_" + s, P[s][k]); rot["foot_" + s] = fin
        for h in ce.HUESOS: c["rot"].setdefault("_" + h, []).append(rot[h])
    for h in ce.HUESOS: c["rot"][h] = R.from_matrix(np.array(c["rot"].pop("_" + h)))

def brazadas(c, g, desde=.12):
    """Agranda el vaivén de cada brazo alrededor de su media, sin tocar el codo."""
    n = len(c["pel"]); tr = c["rot"]["spine_03"]
    for s in "lr":
        q = tr.inv() * c["rot"]["upperarm_" + s]; m = q[int(n * .4):].mean(); v = (m.inv() * q).as_rotvec(); w = 1 + (g - 1) * np.clip(np.arange(n) / 60. / desde, 0, 1)
        nue = tr * (m * R.from_rotvec(v * w[:, None])); d = nue * c["rot"]["upperarm_" + s].inv()
        for h in ("upperarm", "lowerarm", "hand"): c["rot"][f"{h}_{s}"] = d * c["rot"][f"{h}_{s}"]

if __name__ == "__main__":
    c = ce.tramo(ce.Toma(sys.argv[1] + '/143_03.npz'), A, B, RITMO)
    a, b = c["pel"][0], c["pel"][-1]; g = R.from_euler('y', -np.arctan2(b[0] - a[0], b[2] - a[2])); c = {"rot": {h: g * v for h, v in c["rot"].items()}, "pel": g.apply(c["pel"])}
    ce.suaviza(c, 1.0); ce.cabeza(c, .3); n = len(c["pel"])
    lo = ce.bajo(c); c["pel"][:, 1] -= np.interp(np.arange(n), [0, n - 1], [lo[0], np.sort(lo[n // 2:])[2]]); brazadas(c, BRAZOS); echa(c, INCLINA, -.12)
    inf = ce.fija(c, alto_pie=.22, vel=2.6 * LARGO, largo=3, funde=4); tobillos(c); lo = ce.bajo(c); c["pel"][:, 1] += np.maximum(-lo, 0); lo = ce.bajo(c)
    c["dedos"] = [[.35, .35]] * n; c["palma"] = np.zeros((n, 2))
    v = np.linalg.norm(np.diff(c["pel"][:, [0, 2]], axis=0), axis=1) * 60
    print("pasos", n, "avanza", (c["pel"][-1] - c["pel"][0]).round(2), "v", v[::4].round(1)); print("suelo", lo.round(2)); print("apoyos", {k: [(round(a / 60, 2), round(b / 60, 2)) for a, b in q] for k, q in inf.items()})
    for s in "lr": print("pie", s, donde(c, "foot_" + s)[:, 1].round(2)[::2], "z", donde(c, "foot_" + s)[:, 2].round(2)[::2])
    z = {s: donde(c, "ball_" + s)[:, 2] - c["pel"][0, 2] for s in "lr"}      # apoyos: empieza, acaba, puntera por delante de la salida
    PASOS = sorted([[round(a / 60, 3), round(b / 60, 3), round(float(np.median(z[s][a:b + 1])), 3), s] for s in "lr" for a, b in inf["foot_" + s] if a > 6]); print("PASOS", PASOS)
    for c_, r in zip((c, espejo(c)), sys.argv[2:]): ce.saca(c_, r, {"dedos": c_["dedos"], "rumbo_fin": 0., "pasos": PASOS, "fuente": "CMU mocap 143_03, mocap.cs.cmu.edu"})
