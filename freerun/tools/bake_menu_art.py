#!/usr/bin/env python3
"""Separa las imágenes de los modos (1672×941, con textos y botones pintados) en capas para el menú:
  <modo>.jpg        fondo sin barra superior, sin panel y sin nubes
  <modo>_panel.png  logo, insignia, textos y botón (transparente, borde fundido)
  <modo>_sky.png    máscara del cielo a media resolución (blanco = cielo): las nubes pasan por detrás
Uso: bake_menu_art.py <carpeta_imágenes> <salida> [carpeta_revisión]   (<carpeta>/<modo>.png)"""
import sys, os
import numpy as np, cv2
import scipy.sparse as sp, scipy.sparse.linalg as sl

# bar: barra pintada · items: polígonos del panel · sky: y máxima del cielo · solid: cajas que no son cielo
MODES = {
 "competitivo": dict(bar=[(606,8,1010,114),(1008,10,1528,112),(1530,10,1656,114)],
    items=[[(18,8),(455,8),(455,142),(18,142)], [(2,345),(2,300),(60,172),(640,196),(604,352),(30,352)],
           [(46,358),(505,358),(505,522),(46,522)], [(60,532),(436,532),(436,722),(60,722)], [(14,872),(14,820),(66,736),(578,736),(578,766),(538,872)]],
    clouds=[(728,118,832,184),(758,182,858,232),(1364,128,1472,204),(1172,170,1376,262)],
    drop=[(506,100,604,240)], sky=420, fade=(215, 300), solid=[(512,105,592,225),(900,150,1180,400),(1550,112,1672,300),(668,232,812,420),(1268,232,1414,420)]),
 "desafios": dict(bar=[(616,8,1008,112),(1010,10,1522,110),(1526,8,1652,114)],
    items=[[(18,4),(434,4),(434,138),(18,138)], [(0,338),(0,290),(48,180),(626,180),(578,338)],
           [(40,346),(504,346),(504,486),(40,486)], [(52,512),(400,512),(400,724),(52,724)], [(12,872),(12,820),(62,734),(584,734),(538,872)]],
    clouds=[(690,122,780,172),(664,168,732,216),(1318,152,1454,208),(1448,136,1566,200)],
    grow=61, sky=440, fade=(230, 330), solid=[(1148,150,1246,440),(738,195,812,440),(1352,270,1656,372),(1348,275,1368,440),(1626,185,1656,372),(1480,212,1656,372),(846,280,1052,440)]),
 "origins": dict(bar=[(734,10,1080,106),(1086,12,1554,106),(1558,10,1664,106)],
    items=[[(18,12),(410,12),(410,144),(18,144)], [(16,312),(16,262),(62,178),(562,178),(510,312)],
           [(46,316),(450,316),(450,444),(46,444)], [(48,462),(366,462),(366,646),(48,646)], [(16,814),(16,766),(62,676),(532,676),(486,814)]],
    clouds=[],
    sky=440, fade=(250, 350), solid=[(466,94,598,190),(652,55,706,190),(622,180,736,440),(806,152,1222,266),(940,290,1090,416),(1128,150,1580,440),(1434,138,1584,206),(1490,200,1532,262)]),
}

CLOUDS = []

def cut(im, clear, bx):
    """Nube pintada → recorte (blanco/sombra + alfa), con el borde de la caja fundido"""
    a, b, x, d = bx
    p, q = im[b:d, a:x], clear[b:d, a:x]
    al = np.clip((p[..., 2] - q[..., 2] - 10) / (235 - q[..., 2]), 0, 1)
    h, w = al.shape
    e = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None, :], np.minimum(np.arange(h), np.arange(h)[::-1])[:, None])
    al = al * np.clip(e / 14.0, 0, 1)
    col = np.where(al[..., None] > 0.05, (p - q * (1 - al[..., None])) / np.maximum(al[..., None], 0.05), 255)
    return np.dstack([col.clip(150, 255), al * 255])

def strip(path, W=2048, H=256):
    """Tira en bucle con todas las nubes, a alturas distintas"""
    out = np.zeros((H, W, 4), np.float32); out[..., :3] = 255
    tot = sum(c.shape[1] for c in CLOUDS); gap = (W - tot) / len(CLOUDS); x = gap / 2
    order = np.random.default_rng(4).permutation(len(CLOUDS))
    for k, i in enumerate(order):
        c = CLOUDS[i]; h, w = c.shape[:2]; y = int((H - h) * [0.15, 0.8, 0.45, 0.95, 0.05, 0.6][k % 6])
        out[y:y + h, int(x):int(x) + w] = c; x += w + gap
    cv2.imwrite(path, out.clip(0, 255).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 9])
    return out

def membrane(im, m, noise=1.2):
    """Rellena im donde m con la superficie más suave que respeta los bordes (Laplace)."""
    H, W = m.shape
    ys, xs = np.nonzero(m); N = len(ys)
    idx = -np.ones((H, W), int); idx[ys, xs] = np.arange(N)
    R, C, V = [np.arange(N)], [np.arange(N)], []
    diag = np.zeros(N); B = np.zeros((N, 3))
    for dy, dx in ((0,1),(0,-1),(1,0),(-1,0)):
        y, x = ys + dy, xs + dx
        ok = (y >= 0) & (y < H) & (x >= 0) & (x < W)
        diag += ok
        j = np.where(ok, idx[y.clip(0,H-1), x.clip(0,W-1)], -2)
        k = j >= 0; R.append(np.nonzero(k)[0]); C.append(j[k]); V.append(-np.ones(k.sum()))
        b = j == -1; B[b] += im[y[b], x[b]]
    A = sp.csc_matrix((np.concatenate([diag] + V), (np.concatenate(R), np.concatenate(C))), shape=(N, N))
    s = sl.splu(A); rng = np.random.default_rng(1); n = rng.normal(0, noise, N)
    out = im.copy()
    for c in range(3): out[ys, xs, c] = s.solve(B[:, c]) + n
    return out

def bake(name, src, out, dbg):
    c = MODES[name]
    im = cv2.imread(f"{src}/{name}.png")[:, :, :3].astype(np.float64)
    H, W = im.shape[:2]
    m = np.zeros((H, W), bool)
    it0 = [np.array([(a, b), (x, b), (x, d), (a, d)], np.int32) for a, b, x, d in c.get("drop", [])]
    for a, b, x, d in c["bar"]: m[b:d, a:x] = 1
    im = membrane(im, m)
    # --- panel
    it = np.zeros((H, W), np.uint8)
    for p in c["items"]: cv2.fillPoly(it, [np.array(p, np.int32)], 255)
    soft = cv2.GaussianBlur(cv2.erode(it, np.ones((9, 9))), (0, 0), 5) / 255.0
    # logo, textos e iconos: solo las letras (sin el rectángulo de fondo)
    txt = np.zeros((H, W), np.uint8)
    for i in (0, 2, 3): cv2.fillPoly(txt, [np.array(c["items"][i], np.int32)], 1)
    ink = np.clip((im[..., 1] - 88) / 60.0, 0, 1)
    ink = np.maximum(ink, cv2.GaussianBlur(cv2.dilate(ink, np.ones((3, 3))), (0, 0), 1.0) * 0.6)
    soft = np.where(txt > 0, ink, soft)
    X = np.tile(np.arange(W), (H, 1))
    t = np.clip((X - 130) / 220.0, 0, 1); fade = 1 - t * t * (3 - 2 * t)
    al = np.maximum(soft, fade)
    pw = 648
    rgba = np.dstack([im, al * 255])[:, :pw].clip(0, 255).astype(np.uint8)
    cv2.imwrite(f"{out}/{name}_panel.png", rgba, [cv2.IMWRITE_PNG_COMPRESSION, 9])
    for q in it0: cv2.fillPoly(it, [q], 255)
    bg = membrane(im, cv2.dilate(it, np.ones((c.get("grow", 33),) * 2)) > 0)
    # --- cielo: azul vivo o nube, por encima del horizonte y unido al borde superior
    f = cv2.GaussianBlur(bg.astype(np.float32), (0, 0), 0.8)
    b, g, r = f[..., 0], f[..., 1], f[..., 2]
    blue = (b > 195) & (b - r > 75) & (g > r * 0.9)
    cloud = (np.minimum(np.minimum(r, g), b) > 88) & (b >= r - 6) & (b > 160)
    sky = blue | cloud
    sky[c["sky"]:] = 0
    s8 = cv2.morphologyEx(sky.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3)))
    solid = np.zeros((H, W), bool)
    for a, b0, x, d in c["solid"]: solid[b0:d, a:x] = 1
    s8[solid & ~blue] = 0                    # focos, trofeo, pancartas: blanco no es nube
    n, lab = cv2.connectedComponents(s8, connectivity=4)
    top = np.unique(lab[:4][s8[:4] > 0])
    s8 = np.isin(lab, top[top > 0]).astype(np.uint8)
    # agujeros dentro del cielo (sombras de las nubes), no los objetos marcados
    n, lab, st, _ = cv2.connectedComponentsWithStats(1 - s8, connectivity=4)
    for i in range(1, n):
        reg = lab == i
        if st[i, 4] < 5000 and st[i, 1] + st[i, 3] < c["sky"] and (reg & solid).sum() < 20: s8[reg] = 1
    # cerca del horizonte se conserva el cielo pintado (y los edificios lejanos)
    y0, y1 = c["fade"]
    Y = np.tile(np.arange(H)[:, None], (1, W))
    q = np.clip((Y - y0) / float(y1 - y0), 0, 1); keep = 1 - q * q * (3 - 2 * q)
    mk = cv2.GaussianBlur(cv2.erode(s8, np.ones((3, 3))).astype(np.float32), (0, 0), 1.2) * keep
    # --- cielo despejado: superficie suave ajustada a los píxeles sin nube (las nubes nuevas se mueven)
    ys, xs = np.nonzero((s8 > 0) & (Y < y1) & (X > 700)); ys, xs = ys[::7], xs[::7]
    def base(y, x):
        u, v = x / W, y / float(y1)
        return np.stack([np.ones_like(u), u, v, u * u, u * v, v * v, v * v * v], -1)
    A = base(ys.astype(float), xs.astype(float)); P = im[ys, xs]; w = np.ones(len(ys), bool)
    for _ in range(8):
        co = np.linalg.lstsq(A[w], P[w], rcond=None)[0]
        w = P[:, 2] - (A @ co)[:, 2] < 10
    clear = base(Y.astype(float), X.astype(float)) @ co
    clear += np.random.default_rng(2).normal(0, 1.0, (H, W, 1))
    # hacia la izquierda el cielo se oscurece tras el panel: ahí manda la imagen
    lx = np.clip((X - 440) / 110.0, 0, 1)[..., None]
    a = mk[..., None]
    CLOUDS.extend(cut(im, clear, bx) for bx in c["clouds"])
    bg = bg * (1 - a * lx) + clear * a * lx
    mk = mk * 255
    # sombra azul marino detrás del panel, en diagonal como en las imágenes
    e = np.clip((X + (Y - H / 2) * 0.18 - 400) / 290.0, 0, 1); e = (1 - e * e * (3 - 2 * e))[..., None] * 0.97
    bg = bg * (1 - e) + np.array([66, 24, 5.]) * e          # BGR
    mk = mk * (1 - e[..., 0])
    cv2.imwrite(f"{out}/{name}.jpg", bg.clip(0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 94, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, 0x111111])
    cv2.imwrite(f"{out}/{name}_sky.png", cv2.resize(mk, (W // 2, H // 2), interpolation=cv2.INTER_AREA).astype(np.uint8))
    if dbg:
        v = np.hstack([bg, np.dstack([mk] * 3) * 0.6 + im * 0.4]); v = cv2.resize(v, (1672, 470))
        cv2.imwrite(f"{dbg}/bk_{name}.png", v)

if __name__ == "__main__":
    src, out = sys.argv[1:3]
    for n in MODES:
        if os.path.exists(f"{src}/{n}.png"): bake(n, src, out, sys.argv[3] if len(sys.argv) > 3 else "")
    if CLOUDS:
        CLOUDS += [c[:, ::-1] for c in CLOUDS]
        o = strip(f"{out}/clouds.png")
        if len(sys.argv) > 3:
            a = o[..., 3:] / 255; cv2.imwrite(f"{sys.argv[3]}/clp.png", (np.array([240, 125, 30.]) * (1 - a) + o[..., :3] * a).astype(np.uint8))
