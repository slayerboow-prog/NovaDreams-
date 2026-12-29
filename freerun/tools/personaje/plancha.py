#!/usr/bin/env python3
"""Plancha la camiseta: quita del relieve y de las sombras los pliegues dibujados y deja costuras, dobladillos y pespuntes.

Uso: plancha.py entrada_n.png entrada_m.png salida_n.png salida_m.png [cuánto pliegue queda, 0..1] [igual]
"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

en, em, sn, sm = sys.argv[1:5]
queda = float(sys.argv[5]) if len(sys.argv) > 5 else 0.12
n = np.asarray(Image.open(en).convert("RGB")).astype(float) / 127.5 - 1
f = n.shape[0] / 2048
xy = n[:, :, :2]
bajo = np.stack([gaussian_filter(xy[:, :, i], 5 * f) for i in (0, 1)], 2)
ancho = np.stack([gaussian_filter(xy[:, :, i], 34 * f) for i in (0, 1)], 2)
fino = xy - bajo
# lo fino que es pliegue (sin borde marcado) también sobra: sólo pasa lo que tiene fuerza de costura
fza = gaussian_filter(np.hypot(fino[:, :, 0], fino[:, :, 1]), 3 * f)
fino *= np.clip((fza - 0.020) / 0.025, 0, 1)[:, :, None]
xy = fino + ancho * queda
z = np.sqrt(np.clip(1 - (xy ** 2).sum(2), 0.05, 1))
Image.fromarray(np.clip((np.dstack([xy, z]) + 1) * 127.5 + 0.5, 0, 255).astype("u1")).save(sn)
im = Image.open(em)
m = np.asarray(im).astype(float)
nube = gaussian_filter(m[:, :, 1], 70 * f)
m[:, :, 1] = nube + (m[:, :, 1] - gaussian_filter(m[:, :, 1], 5 * f)) * 0.6
r = m[:, :, 0]
m[:, :, 0] = np.clip(r + (gaussian_filter(r, 60 * f) - gaussian_filter(r, 5 * f)) * 0.85, 0, 255)
if len(sys.argv) > 6:
    # mismo tono en todas las piezas: se quita la sombra ancha horneada (lo tapado por los bolsillos, casi negro, no cuenta)
    vale = (m[:, :, 0] > 90).astype(float)
    peso = np.maximum(gaussian_filter(vale, 60 * f), 1e-3)
    for c in (0, 1):
        med = np.median(m[:, :, c][vale > 0])
        nube = gaussian_filter(m[:, :, c] * vale, 60 * f) / peso
        m[:, :, c] += (med - nube) * 0.9 * vale
Image.fromarray(np.clip(m + 0.5, 0, 255).astype("u1"), im.mode).save(sm)
