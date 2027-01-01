#!/usr/bin/env python3
"""Emblema de las FUSIONES (trazado de la lámina de Sebastián), sin nada de la imagen original: solo la forma.
   assets/formas/emblema/emblema.png  R borde luminoso · G faceta (clara / oscura) · B resplandor de alrededor · A forma
   assets/tienda/camiseta_alas/logo.png  el mismo, blanco sobre negro, para la camiseta ALAS de la tienda"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
HOJA = [(0, 185), (71, 368), (56, 412), (70, 432), (70, 762), (126, 705), (0, 978)]
PLUMAS = [[(528, 83), (436, 303), (107, 500), (107, 383)], [(405, 370), (335, 475), (108, 574), (146, 518)], [(320, 512), (290, 557), (150, 640), (146, 668), (100, 720), (105, 594)]]
N = 2048; E = N / 1240.0
def px(x, y): return (N / 2 + x * E, (y - 531) * E + N / 2)
m = Image.new('L', (N, N)); d = ImageDraw.Draw(m); f = Image.new('L', (N, N), 110); df = ImageDraw.Draw(f)
for s in (-1, 1):
    for p in [HOJA] + PLUMAS: d.polygon([px(s * x, y) for x, y in p], fill=255)
df.polygon([px(-x, y) for x, y in HOJA], fill=235)
for p in PLUMAS:                                       # facetas: cada pluma partida a lo largo
    for s in (-1, 1):
        q = [(s * x, y) for x, y in p]
        df.polygon([px(*v) for v in q], fill=150 if s < 0 else 105)
        df.polygon([px(*q[0]), px(*q[1]), px(*[(q[1][i] + q[-2][i]) / 2 for i in (0, 1)])], fill=225 if s < 0 else 185)
M = np.asarray(m, np.float32) / 255
k = m.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(5)); borde = np.clip(M - np.asarray(k, np.float32) / 255, 0, 1)
eje = Image.new('L', (N, N)); ImageDraw.Draw(eje).line([px(0, 185), px(0, 978)], fill=255, width=7)
borde = np.maximum(np.clip(borde * 1.5, 0, 1), np.asarray(eje.filter(ImageFilter.GaussianBlur(2)), np.float32) / 255 * .9) * M
halo = sum(np.asarray(m.filter(ImageFilter.GaussianBlur(r)), np.float32) / 255 * w for r, w in ((18, .45), (60, .35), (130, .30)))
out = np.dstack([borde, np.asarray(f.filter(ImageFilter.GaussianBlur(3)), np.float32) / 255, np.clip(halo, 0, 1), M])
def red(a, n): return np.dstack([np.asarray(Image.fromarray((a[..., i] * 255).astype(np.uint8)).resize((n, n), Image.LANCZOS)) for i in range(a.shape[2])])
Image.fromarray(red(out, 512), 'RGBA').save('assets/formas/emblema/emblema.png', optimize=True)
c = int(N * .07); Image.fromarray((M * 255).astype(np.uint8)).crop((c, c, N - c, N - c)).resize((512, 512), Image.LANCZOS).save('assets/tienda/camiseta_alas/logo.png', optimize=True)
