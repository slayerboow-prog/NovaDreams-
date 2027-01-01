#!/usr/bin/env python3
"""RONDADA con el cuerpo entero: CMU 88_05 (una persona entra corriendo, hace la rondada y sale en mortal atrás), una sola toma.
Entra de lado, el tronco baja en horizontal, el cuerpo hace una curva (no pasa por la vertical), los codos ceden al recibir el
peso y las piernas pasan por fuera y se juntan al bajar.
Uso: rondada.py carpeta_npz salida_izq.json salida_der.json
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from caida_rueda import espejo, tobillos
AT, HUESOS, cuadro = ce.AT, ce.HUESOS, ce.cuadro
A, B = 1., 18.
RITMO = [[1, .72], [5, .72], [6, .80], [11, .80], [13, .8], [16, .7], [18, .7]]

def t_de(f):
    """Segundo del clip en que pasa el fotograma f de la toma."""
    x, t = A, 0.
    while x < f: x += 30. / 60 * np.interp(x, *zip(*RITMO)); t += 1 / 60
    return t
def donde(c, h): return np.array([AT.fk(*cuadro(c, k))[AT.nom[h]][:3, 3] for k in range(len(c["pel"]))])
def monta(D):
    c = ce.tramo(ce.Toma(D + '/88_05.npz'), A, B, RITMO)
    a, b = c["pel"][0], c["pel"][round(t_de(12) * 60)]; g = R.from_euler('y', -np.arctan2(b[0] - a[0], b[2] - a[2]))      # viaja hacia +z
    return {"rot": {h: g * v for h, v in c["rot"].items()}, "pel": g.apply(c["pel"])}
if __name__ == "__main__":
    c = monta(sys.argv[1]); ce.suaviza(c, 1.0); ce.cabeza(c, .35); lo = ce.bajo(c)
    # la altura de la toma deriva unos centímetros: se corrige donde hay un apoyo de verdad y se respeta el vuelo entre medias
    n = len(c["pel"]); fin = 42; k = [0, 5, 11, 20, 25, 32, n - 1]; v = lo[k].copy(); v[4] = v[3]; v[-1] = v[-2]; c["pel"][:, 1] -= np.interp(np.arange(n), k, v)
    lo = ce.bajo(c); c["pel"][33:, 1] -= lo[33:]      # el rebote: los pies, a ras; lo que sube lo pone el salto del jugador
    lo = ce.bajo(c); c["pel"][:, 1] -= np.where(lo > 0, lo - .17 * np.tanh(lo / .17), 0)      # la toma exagera el vuelo entre las manos y los pies
    c = {"rot": {h: v[:fin] for h, v in c["rot"].items()}, "pel": c["pel"][:fin]}; n = fin
    ce.fija(c, vel=1.3); tobillos(c)
    MA = [["r", .08, .17, .30, .40], ["l", .23, .32, .43, .52]]
    ce.manos(c, MA); lo = ce.bajo(c); c["pel"][:, 1] += np.maximum(-lo, 0); ce.manos(c, MA); lo = ce.bajo(c)
    c["dedos"] = [[.12, .12]] * n
    P = {h: donde(c, h) for h in ("hand_l", "hand_r", "foot_l", "foot_r")}
    print("pasos", n, "avanza", (c["pel"][-1] - c["pel"][0]).round(2), "rumbo", [round(float(np.degrees(ce.rumbo(c, k)))) for k in range(0, n, 4)]); print("suelo", lo.round(2))
    for s in "lr":
        a, b, e = (donde(c, x + s) for x in ("upperarm_", "lowerarm_", "hand_")); u, w = ce.nrm(a - b), ce.nrm(e - b); print("codo", s, np.degrees(np.arccos((u * w).sum(1))).round()[::2], "mano y", P["hand_" + s][::2, 1].round(2), "pie y", P["foot_" + s][::2, 1].round(2))
    for c_, r in zip((c, espejo(c)), sys.argv[2:]): ce.saca(c_, r, {"dedos": c_["dedos"], "rumbo_fin": float(ce.rumbo(c_, 35)), "marcas": {"pies": .5, "fin": 35 / 60}, "fuente": "CMU mocap 88_05, mocap.cs.cmu.edu"})
