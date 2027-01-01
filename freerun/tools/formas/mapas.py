#!/usr/bin/env python3
"""Mapas de energía de las formas de ORIGINS: se calculan en 3D sobre el cuerpo en reposo y se guardan en la UV de cada prenda.
  1) godot --headless res://tests/formas/vuelca.tscn -- --out=DIR     (mallas del atleta)
  2) python3 tools/formas/mapas.py DIR assets/formas
Canales: R distancia a los hilos (el sombreado la afila: finos aunque la textura sea pequeña) que recorren cuerpo y miembros · G ramas eléctricas · B distancia al pecho (para que la luz viaje) ·
         A según la prenda: bordes de la tela (camiseta y pantalón: cuello, mangas, bajos), vueltas de energía en los brazos (piel)."""
import sys, json, numpy as np
from PIL import Image
from scipy import ndimage as nd
SRC, OUT = sys.argv[1].rstrip('/') + '/', sys.argv[2].rstrip('/') + '/'
H = {k: np.array(v) for k, v in json.load(open(SRC + 'info.json'))['huesos'].items()}
rng = np.random.default_rng(7)

# ---------- ruido 3D suave ----------
REJ = [rng.standard_normal((48, 48, 48)).astype(np.float32) for _ in range(6)]
def ruido(p, celda, i):
    q = (p / celda + 11.3 * (i + 1)).T
    return nd.map_coordinates(REJ[i % 6], q, order=3, mode='grid-wrap', prefilter=False) * 1.75
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

SEG = [('tronco', H['pelvis'] - [0, .10, 0], H['neck_01'] + [0, .02, 0], .165), ('cabeza', H['neck_01'] + [0, .02, 0], H['Head'] + [0, .14, .02], .09)]
for l in 'lr':
    SEG += [('brazo', H['upperarm_' + l], H['lowerarm_' + l], .07), ('antebrazo', H['lowerarm_' + l], H['hand_' + l], .05),
            ('mano', H['hand_' + l], H['hand_' + l] + (H['hand_' + l] - H['lowerarm_' + l]) * .75, .05),
            ('muslo', H['thigh_' + l], H['calf_' + l], .105), ('gemelo', H['calf_' + l], H['foot_' + l] - [0, .09, 0], .085)]
FASE0 = {'tronco': 0, 'cabeza': .30, 'brazo': .24, 'antebrazo': .50, 'mano': .74, 'muslo': .42, 'gemelo': .90}
HILOS = {'tronco': 46, 'cabeza': 8, 'brazo': 15, 'antebrazo': 15, 'mano': 14, 'muslo': 26, 'gemelo': 26}

def campo(p, nr, cual, borde=None):
    n = len(p); mejor = np.full(n, 9e9); seg = np.zeros(n, int); tt = np.zeros(n); seg2 = np.full(n, 9e9)
    for i, (nom, a, b, r) in enumerate(SEG):
        if cual == 'zapatillas' and nom != 'gemelo': continue
        u = b - a; L2 = u @ u
        t = ((p - a) @ u) / L2; tc = np.clip(t, 0, 1)
        d = np.linalg.norm(p - a - tc[:, None] * u, axis=1) / r
        cerca = d < mejor
        seg2 = np.where(cerca, mejor, np.minimum(seg2, d)); mejor = np.where(cerca, d, mejor)
        seg[cerca] = i; tt[cerca] = t[cerca]
    junta = sm(0.0, .22, seg2 - mejor)                     # en los cruces de miembros los hilos se apagan: no se ven cortes
    R = np.zeros(n); B = np.zeros(n); A = np.zeros(n)
    w1, w2, w3 = ruido(p, .085, 0), ruido(p, .16, 1), ruido(p, .05, 2)
    for i, (nom, a, b, r) in enumerate(SEG):
        k = np.where(seg == i)[0]
        if len(k) == 0: continue
        q = p[k]; u = b - a; L = np.linalg.norm(u); u = u / L; t = tt[k]
        f = np.array([0, 0, 1.]); f = f - (f @ u) * u; f /= np.linalg.norm(f); s = np.cross(u, f)
        e = q - a; e = e - (e @ u)[:, None] * u; ra = np.linalg.norm(e, axis=1) + 1e-5
        an = np.arctan2(e @ s, e @ f)
        B[k] = FASE0[nom] + np.clip(t, -.2, 1.3) * L if nom != 'tronco' else np.abs(q[:, 1] - 1.40)
        h = np.random.default_rng(40 + i)
        for j in range(HILOS[nom]):
            a0 = h.uniform(-np.pi, np.pi); tw = h.choice([-1, 1]) * h.uniform(.3, 2.9) * (1.7 if nom in ('gemelo', 'antebrazo') else 1)
            on = h.uniform(.2, .6); gordo = h.random() < .22
            cen = a0 + tw * t + on * w1[k] * .22 + .55 * on * w2[k] + .13 * np.sin(t * h.uniform(5, 11) + h.uniform(0, 6))
            dd = np.abs((an - cen + np.pi) % (2 * np.pi) - np.pi) * ra
            dd = dd / np.sqrt(1 + (tw * ra / L) ** 2)
            vive = sm(-.35, .55, np.sin(t * h.uniform(2, 5) + h.uniform(0, 6)) + .5 * w2[k])
            ancho = .0115 if gordo else .0075
            R[k] = np.maximum(R[k], np.clip(1 - dd / ancho, 0, 1) * (.62 + .38 * vive) * sm(.02, .30, vive))
        if cual == 'piel' and nom == 'antebrazo' or cual == 'piel' and nom == 'brazo':
            z = t * L / .030 + an / (2 * np.pi) + .10 * w1[k]; c = z - np.floor(z)
            z2 = t * L / .047 - an / (2 * np.pi) + .12 * w2[k]; c2 = z2 - np.floor(z2)
            v = .58 + .42 * sm(0, .5, c) * (1 - .55 * sm(.86, 1, c)); v = np.where(c < .07, .36, v)
            v = np.where((c2 < .32) & (w3[k] > -.4), .68 + .30 * sm(0, .28, c2), v)
            A[k] = v * (sm(.0, .05, t - .30) if nom == 'brazo' else 1) * (1 - sm(1.0, 1.03, t) if nom == 'antebrazo' else 1)
    if borde is not None: A = np.clip(1 - borde / .020, 0, 1)
    pe = p * np.array([1, .42, 1.]) if cual != 'piel' else p          # ramas alargadas, como los pliegues
    w = pe + .030 * np.stack([ruido(p, .07, 3), ruido(p, .07, 4), ruido(p, .07, 5)], 1)
    r1, r2 = ruido(w, .11, 0), ruido(w, .045, 2)
    G = np.maximum(np.clip(1 - np.abs(r1) / .16, 0, 1) * (.55 + .45 * sm(-.6, .8, ruido(p, .19, 3))), np.clip(1 - np.abs(r2) / .26, 0, 1) * (.45 + .5 * sm(-.3, 1.0, ruido(p, .13, 5))))
    R = R * junta
    if cual == 'pantalon':                                    # la cadera, tranquila: la luz empieza en el muslo
        z = sm(.80, .92, p[:, 1]) * sm(.26, .16, np.abs(p[:, 0])); R = R * (1 - z); G = G * (1 - z)
    if cual == 'camiseta':                                    # y la axila, donde se juntan las telas
        z = sm(.13, .07, np.linalg.norm(np.stack([np.abs(p[:, 0]) - .215, p[:, 1] - 1.42], 1), axis=1)); R = R * (1 - z); G = G * (1 - z)
    if cual == 'piel': R = R * (1 - .9 * sm(1.70, 1.76, p[:, 1]))      # la cara, limpia
    return np.stack([R, np.clip(G, 0, 1), np.clip(B / 1.6, 0, 1), np.clip(A, 0, 1)], 1)

def orillas(v, ix):
    """Puntos de los bordes abiertos de la prenda (aristas de un solo triángulo, soldando los vértices repetidos)."""
    _, g = np.unique(np.round(v, 4), axis=0, return_inverse=True); g = g.reshape(-1)
    t = g[ix]; e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    o = np.concatenate([ix[:, [0, 1]], ix[:, [1, 2]], ix[:, [2, 0]]])
    _, inv, c = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    q = o[(c[inv.reshape(-1)] == 1) & (e[:, 0] != e[:, 1])]
    return np.concatenate([v[q[:, 0]] * (1 - k) + v[q[:, 1]] * k for k in (0, .25, .5, .75)])

def hornea(m, n):
    v = np.fromfile(SRC + m + '_0.v', '<f4').reshape(-1, 3).astype(float); nr = np.fromfile(SRC + m + '_0.n', '<f4').reshape(-1, 3).astype(float)
    uv = np.fromfile(SRC + m + '_0.uv', '<f4').reshape(-1, 2).astype(float); ix = np.fromfile(SRC + m + '_0.i', '<i4').reshape(-1, 3)
    if m == 'zapatillas': v[:, 0] = np.abs(v[:, 0])           # las dos zapatillas comparten dibujo
    P = np.zeros((n, n, 3)); N = np.zeros((n, n, 3)); M = np.zeros((n, n), bool)
    T = uv[ix] * n - .5
    for a, (i0, i1, i2) in zip(T, ix):
        x0, y0 = np.floor(a.min(0)).astype(int); x1, y1 = np.ceil(a.max(0)).astype(int)
        x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, n - 1), min(y1, n - 1)
        if x1 < x0 or y1 < y0 or x1 - x0 > n // 3: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        e1, e2 = a[1] - a[0], a[2] - a[0]; D = e1[0] * e2[1] - e1[1] * e2[0]
        if abs(D) < 1e-9: continue
        dx, dy = X - a[0][0], Y - a[0][1]
        b = (dx * e2[1] - dy * e2[0]) / D; c = (e1[0] * dy - e1[1] * dx) / D; q = 1 - b - c
        k = (q > -.02) & (b > -.02) & (c > -.02)
        if not k.any(): continue
        yy, xx = Y[k], X[k]; w = np.stack([q[k], b[k], c[k]], 1)
        P[yy, xx] = w @ v[[i0, i1, i2]]; N[yy, xx] = w @ nr[[i0, i1, i2]]; M[yy, xx] = True
    O = np.zeros((n, n, 4), np.float32); 
    B = None
    if m in ('camiseta', 'pantalon'):
        from scipy.spatial import cKDTree
        o = orillas(v, ix); x = np.abs(o[:, 0]); y = o[:, 1]
        # solo los bordes que se ven: cuello, mangas y bajo; en el pantalón, los tobillos (la cintura va tapada)
        o = o[((y > 1.56) & (x < .17)) | (x > .33) | (y < .93)] if m == 'camiseta' else o[y < .30]
        B = cKDTree(o).query(P[M])[0]
    O[M] = campo(P[M], N[M], m, B)
    near = nd.distance_transform_edt(~M, return_distances=False, return_indices=True)
    O = O[near[0], near[1]]
    Image.fromarray((np.clip(O, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(OUT + m + '.png', optimize=True)
    print(m, M.mean().round(3), 'R', O[M][:, 0].mean().round(3), 'G', O[M][:, 1].mean().round(3))

for m, n in (('camiseta', 1024), ('pantalon', 1024), ('piel', 1024), ('zapatillas', 512)):
    hornea(m, n)
