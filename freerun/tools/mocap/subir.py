#!/usr/bin/env python3
"""SUBIR UN MURO BAJO SIN PARAR: tronco, cabeza y brazos de CMU 127_33 (Run Over): pisa arriba con el derecho, se echa sobre él y el
izquierdo pasa. Las piernas las pone el juego (AtletaSubida), porque cada muro tiene su altura.
Uso: subir.py carpeta_npz salida_izq.json salida_der.json   (izq/der: pie que sube antes)
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from arranque import brazadas, echa
from caida_rueda import espejo
A, SOBRE, B = 18., 28., 38.
if __name__ == "__main__":
    c = ce.tramo(ce.Toma(sys.argv[1] + '/127_33.npz'), A, B, [[A, 1.], [B, 1.]])
    a, b = c["pel"][0], c["pel"][-1]; g = R.from_euler('y', -np.arctan2(b[0] - a[0], b[2] - a[2])); c = {"rot": {h: g * v for h, v in c["rot"].items()}, "pel": g.apply(c["pel"])}
    ce.suaviza(c, 1.4); ce.cabeza(c, .3); n = len(c["pel"]); brazadas(c, 1.35, .01); echa(c, [[0, .08], [.33, .2], [.7, .08]], -.4)
    c["dedos"] = [[.35, .35]] * n; c["palma"] = np.zeros((n, 2)); print("pasos", n)
    for c_, r in zip((espejo(c), c), sys.argv[2:]): ce.saca(c_, r, {"dedos": c_["dedos"], "rumbo_fin": 0., "marcas": {"sobre": round((SOBRE - A) / 30, 3)}, "fuente": "CMU mocap 127_33, mocap.cs.cmu.edu"})
