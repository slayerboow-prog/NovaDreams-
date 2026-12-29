#!/usr/bin/env python3
"""SALTO HACIA DELANTE DESDE PARADO con el cuerpo entero: CMU 13_19 (forward jump), una sola toma: brazos atrás y se sienta, lanza los
brazos y se estira de puntillas, recoge las rodillas, saca los pies delante y los recibe doblando las piernas con los brazos abajo.
El vuelo no lleva altura (la pone el juego): la cadera va de la altura de despegue a la de llegada.
Uso: salto_parado.py carpeta_npz salida.json
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from arranque import donde
from caida_rueda import tobillos
A, DESPEGA, LLEGA, B = 30., 62., 78., 100.
RITMO = [[30, 2.2], [40, 2.0], [48, 1.0], [94, 1.0], [100, 1.0]]

def t_de(f):
    x, t = A, 0.
    while x < f: x += .5 * np.interp(x, *zip(*RITMO)); t += 1 / 60
    return t
if __name__ == "__main__":
    c = ce.tramo(ce.Toma(sys.argv[1] + '/13_19.npz'), A, B, RITMO)
    a, b = c["pel"][0], c["pel"][-1]; g = R.from_euler('y', -np.arctan2(b[0] - a[0], b[2] - a[2])); c = {"rot": {h: g * v for h, v in c["rot"].items()}, "pel": g.apply(c["pel"])}
    ce.suaviza(c, 1.0); ce.cabeza(c, .3); tobillos(c); n = len(c["pel"]); k0, k1 = round(t_de(DESPEGA) * 60), round(t_de(LLEGA) * 60)
    lo = ce.bajo(c); print("suelo", (lo * 100).round().astype(int)); k = np.arange(n); y = c["pel"][:, 1] - lo
    c["pel"][:, 1] = np.where((k >= k0) & (k <= k1), np.interp(k, [k0, k1], [y[k0], y[k1]]), y)
    c["pel"][:, 1] = ce.gaussian_filter1d(c["pel"][:, 1], 1.2); c["dedos"] = [[.3, .3]] * n; c["palma"] = np.zeros((n, 2))
    m = {"despega": round(k0 / 60, 3), "llega": round(k1 / 60, 3), "baja": round(t_de(47), 3)}; print("pasos", n, m, "cadera", c["pel"][::4, 1].round(2))
    ce.saca(c, sys.argv[2], {"dedos": c["dedos"], "rumbo_fin": 0., "marcas": m, "fuente": "CMU mocap 13_19, mocap.cs.cmu.edu"})
