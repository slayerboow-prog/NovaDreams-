"""RUINAS EXTERIORES: la explanada alta al oeste del Foro. Puerta del Origen, campamento de Bruno, Campo de Pilares, acueducto y su viga,
Palacio Caído, anfiteatro, los dos Colosos y la muralla con la Puerta del Norte. Mismos ejes que puentes.py; Z0 es la explanada."""
import math, numpy as np
from mathutils import noise, Vector
import geo as G, comun as K
from geo import R, block, wall, course, slabs, steps, beam, hexa, solid, quoins, tiles, rot, add, grid, house, boxuv
from comun import anillo, planta, mata, hiedra
Z0 = 4.; ESC = -80.
BORDE = [(-168, 10), (-120, 10), (-100, 11), (-90, 12), (-46, 12), (-38, 20), (-30, 31), (-20, 35.5), (-12, 36)]
FIN = 104.
RISCO = [(6, 80), (-10, 96), (-34, 103), (-62, 104), (-90, 105), (-116, 100), (-138, 88), (-152, 66), (-155, 44), (-150, 22), (-134, 4), (-114, -8), (-102, -28), (-80, -48), (-54, -62), (-30, -70)]
VIA = [[(-140, 38), (-118, 39), (-100, 42), (-84, 40), (-80, 30), (-80, 10)], [(-81, 40), (-62, 49), (-40, 53), (-17, 51)]]
BAJA = [[(-80, 3), (-78, -.5), (-70, -.4), (-58, 0)]]
CAS = (-58., 26.); PAL = (-84., 72.); COLOSOS = [((-42, 67), math.radians(18), 0), ((-25.5, 40.8), math.radians(205), 1)]
edge = lambda x: float(np.interp(x, [p[0] for p in BORDE], [p[1] for p in BORDE]))
def dist(l, x, y):
    m = 1e9
    for (ax, ay), (bx, by) in zip(l, l[1:]): dx, dy = bx - ax, by - ay; t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy))); m = min(m, math.hypot(x - ax - dx * t, y - ay - dy * t))
    return m
via = lambda x, y: min(dist(l, x, y) for l in VIA)
inside = lambda x, y: any(abs((x - c[0]) * math.cos(c[6]) + (y - c[1]) * math.sin(c[6])) < c[3] / 2 - .02 and abs(-(x - c[0]) * math.sin(c[6]) + (y - c[1]) * math.cos(c[6])) < c[4] / 2 - .02 and c[2] + c[5] / 2 > (Z0 if y > edge(x) else 0) + .05 for c in G.COL if abs(c[0] - x) < 20)
ruido = lambda x, y, s, f=.2: noise.noise(Vector((x * f, y * f, s)))
def cierre():   # la línea de riscos y, por dentro, el límite invisible
    for (ax, ay), (bx, by) in zip(RISCO, RISCO[1:]):
        d = np.array([bx - ax, by - ay], float); L = np.linalg.norm(d); d /= L; n = np.array([-d[1], d[0]]); c = np.array([ax + bx, ay + by]) / 2 + n * 8.5; G.COL.append((c[0], c[1], 14, L + 8, 2, 44, math.atan2(d[1], d[0])))
def riscos(cu):
    acc = 0; L = 0
    for (ax, ay), (bx, by) in zip(RISCO, RISCO[1:]):
        l = math.hypot(bx - ax, by - ay)
        while acc < L + l: t = (acc - L) / l; k = R.uniform(.92, 1.15); x, y = ax + (bx - ax) * t, ay + (by - ay) * t; cu.append((x, y, R.uniform(-2, 0) + (2.5 if y > 5 else 0), (2.3 * k, 1.8, R.uniform(1.3, 2.1)), math.atan2(by - ay, bx - ax) + R.uniform(-.15, .15) + math.pi)); acc += 18.5 * k
        L += l
def terreno():
    n = 90; m = 48; P, N, UV, T, C = [], [], [], [], []
    for i in range(n + 1):
        x = -160 + (148.) * i / n
        for j in range(m + 1): y0 = edge(x) - .1; y = y0 + (FIN - y0) * j / m; z = Z0 - .07 + .05 * ruido(x, y, 2, .5); P.append((x, y, z)); UV.append((x / 3, y / 3)); C.append((0, .5, .5, max(0, .42 + ruido(x, y, 9) * .7 - max(0, 1 - via(x, y) / 5) * .5)))
    w = m + 1; q = lambda i, j: i * w + j; T = [t for i in range(n) for j in range(m) for t in ((q(i, j), q(i + 1, j), q(i + 1, j + 1)), (q(i, j), q(i + 1, j + 1), q(i, j + 1)))]; add('ground', P, [(0, 0, 1)] * len(P), UV, T, C)
    # muro de contención, con contrafuertes y remate
    for (ax, ay), (bx, by) in zip(BORDE[1:], BORDE[2:]):
        k = max(1, round(math.hypot(bx - ax, by - ay) / 9))
        for i in range(k):
            a = (ax + (bx - ax) * i / k, ay + (by - ay) * i / k); b = (ax + (bx - ax) * (i + 1) / k, ay + (by - ay) * (i + 1) / k); an = math.atan2(b[1] - a[1], b[0] - a[0]); nx, ny = math.sin(an), -math.cos(an)
            if a[0] < ESC < b[0]:   # hueco de la escalinata
                for p, r in ((a, (ESC - 3.2, ay)), ((ESC + 3.2, ay), b)): wall(p, r, -.3, Z0 + .2, (), -1, dirt=.9, moss=.4, mat='rubble'); course(p, r, Z0 - .28, .3, .8, l=1.2, moss=.4); solid(p[0], ay - .3, -1, r[0], ay + 1, Z0)
                continue
            wall(a, b, -.3, Z0 + .2, (), -1, dirt=.9, moss=.4, mat='rubble'); course(a, b, Z0 - .28, .3, .8, l=1.2, moss=.4); m = (a[0] + b[0]) / 2 - nx * 1.4, (a[1] + b[1]) / 2 - ny * 1.4; G.COL.append((*m, Z0 / 2 - 2, math.dist(a, b) + .1, 3.4, Z0 + 4, an))
            for h, (s, t) in enumerate(((0, 1.5), (1.5, 1.1), (2.9, .7))): block(a[0] + nx * .3, a[1] + ny * .3, s - .3, 1.3 - h * .15, t, (1.55, 1.45, .75)[h], 'trim', .04, an, (0, .6, None, .4), .015, col=True)
    a, b = (-12, 36), (-12, 98); wall(a, b, -.3, Z0 + .2, (), -1, dirt=.8, moss=.3, mat='rubble')
    x = -160.
    while x < -12: y = max(edge(x), edge(x + 2)) ; solid(x, y, -8, x + 2, FIN + 6, Z0); x += 2
    # escalinata ancha con zancas
    y1 = 12.1; steps(ESC, y1 - 9.2, 0, Z0, 6, 9.2, math.pi / 2)
    for s in (-1, 1):
        for i in range(7):
            y = y1 - 9.2 + (i + .5) * 9.2 / 7; h = Z0 * (i + 1) / 7 + .35; z = -.3
            while z < h - .1: hh = min(.55, h - z); block(ESC + s * 3.35, y, z, .72, 9.2 / 7 - .012, hh - .012, 'trim', .035, 0, (0, .45, None, .25), .01); z += hh
            solid(ESC + s * 3.35 - .36, y - .66, -.3, ESC + s * 3.35 + .36, y + .66, h)
    for l, z, an, w in ((VIA[0], Z0, 2.7, .36), (VIA[1], Z0, 2.4, .3), (BAJA[0], 0, 2.5, .34)):
        xs = [p[0] for p in l]; ys = [p[1] for p in l]; y0 = min(ys) - 3; slabs(min(xs) - 2, y0, max(xs) + 2, max(ys) + 3, z, lambda x, y: dist(l, x, y) < an and (z == 0 or y > edge(x) + .2) and ruido(x, y, 5, .28) < (w if dist(l, x, y) < an * .7 else .02), s=1.05)
# ---------- piezas
def muro(x, y, w, d, z, h, pl=.1, roto=0, cap=True, moss=.25, s=0):
    """Lienzo exento de sillería, con las cuatro caras, esquinas de sillar y albardilla. roto: mordiscos en el remate."""
    x0, x1, y0, y1 = x - w / 2, x + w / 2, y - d / 2, y + d / 2
    for a, b in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        L = math.dist(a, b); wall(a, b, z, h, (), pl if L > 2 else -1, dirt=.75, moss=moss, tono=.5)
        if L > 2: course(a, b, z, .36, .16, moss=.5)
    for a, b, u, v in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)): quoins(a, b, u, v, z, h) if min(w, d) > 1.3 else None
    grid('rubble', (x0, y0, z + h), (1, 0, 0), (0, 1, 0), w, d, lambda p, u, v: (0, .5, .5, .3), step=.6)
    lar = w > d; L = max(w, d); u = -L / 2; g = min(w, d) + .12
    while u < L / 2 - .05 and cap:
        l = min(R.uniform(.7, 1.15), L / 2 - u); l = L / 2 - u if L / 2 - u - l < .3 else l; c = u + l / 2
        gastado = roto and ruido(c, x + y, 6, .55) > .25; block(x + (c if lar else 0), y + (0 if lar else c), z + h, (l - .012) if lar else g, g if lar else (l - .012), .25 - .07 * gastado, 'trim', .035 + .05 * gastado, 0, (0, .35, None, .35), .01)
        u += l
    solid(x0, y0, z, x1, y1, z + h + (.25 if cap else 0))
def sillar(x, y, z, w, d, h, a=0): block(x, y, z, w, d, h, 'trim', .045, a, (0, .45, None, .3), .015, col=True)
def puerta():
    X, Y = -126., 38.
    for s in (-1, 1):
        y = Y + s * 5.6; house(X - 2.3, y - 2, X + 2.3, y + 2, Z0, [4.9, 4.4], 'hip', 1.9, (.2, .55), E=[(2, 1.3, .5, 1.5, 'n'), (2, 6.1, .95, 1.7, 'wa')], W=[(2, 6.1, .95, 1.7, 'wa')], N=[(2.3, 6.1, .9, 1.6, 'wa')], S=[(2.3, 6.1, .9, 1.6, 'wa')], dent=True, moss=.3, tono=.5)
    a = Y - 3.6; b = Y + 3.6; ops = [(3.6, 0, 4.9, 6.1, 'aTq')]
    wall((X + 1.3, a), (X + 1.3, b), Z0, 8.2, ops, .1, dirt=.6, moss=.2, back=2.6, tono=.5); wall((X - 1.3, b), (X - 1.3, a), Z0, 8.2, ops, .1, dirt=.6, moss=.2, back=.1, tono=.5)
    for x, p, q in ((X + 1.3, (X + 1.3, a), (X + 1.3, b)), (X - 1.3, (X - 1.3, b), (X - 1.3, a))): course(p, q, Z0 + 8.1, .3, .5, moss=.2); course(p, q, Z0 + 8.4, .55, .35, l=.9, moss=.3); course(p, q, Z0 + 8.95, .14, .5, l=1.1, moss=.5)
    grid('floor', (X - 1.3, a, Z0 + 8.25), (1, 0, 0), (0, 1, 0), 2.6, 7.2, lambda p, u, v: (0, .5, .5, .3), step=.6)
    for x in (X - 1.32, X + 1.32):   # signo de los Trazadores sobre el arco
        for d, l in ((-.55, .6), (0, 1.0), (.55, .6)): block(x, Y + d, Z0 + 6.75 + abs(d) * .4, .1, .26, l, 'floor', .02, 0, (0, .1, .9, 0))
    solid(X - 1.3, a, Z0 + 5.6, X + 1.3, b, Z0 + 8.95)
    for s in (-1, 1): solid(X - 1.3, Y + s * 2.95 - .5, Z0, X + 1.3, Y + s * 2.95 + .5, Z0 + 6)
    for x, y, h in ((-133, 33.6, 2.2), (-133, 42.6, 4.4), (-119.5, 34.3, 3.0), (-119.5, 44, 1.2), (-112, 45.6, 4.6)): PIEZA['columna'](x, y, Z0 + .32, h, .55, False)
def campamento():
    X, Y = -107., 24.; z = Z0
    for u in (-2.9, 2.9):
        for v in (-2, 2): beam((X + u, Y + v, z - .2), (X + u * .97, Y + v * .97, z + (2.75 if v > 0 else 2.2)), .13, .13); 
        beam((X + u * .97, Y - 1.95, z + 2.2), (X + u * .97, Y + 1.95, z + 2.75), .1, .1)
    for v, h in ((-1.95, 2.2), (1.95, 2.75)): beam((X - 3, Y + v, z + h), (X + 3, Y + v, z + h), .1, .1)
    P, U, T = [], [], []; n, m = 20, 14   # lona a rayas, vencida entre las varas
    for i in range(n + 1):
        for j in range(m + 1): u, v = i / n, j / m; P.append((X - 3.2 + 6.4 * u, Y - 2.4 + 4.8 * v, z + 2.2 + .55 * (v * 1.2 - .1) + .06 - .3 * math.sin(math.pi * u) * math.sin(math.pi * v) - (.28 * max(0, .1 - v) * 10 if v < .1 else 0) + .02 * math.sin(u * 21))); U.append((u * 6.4, v * 4.8))
    P = np.array(P); g = P.reshape(n + 1, m + 1, 3); N = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)).reshape(-1, 3); N /= np.linalg.norm(N, axis=1)[:, None]
    T = [t for i in range(n) for j in range(m) for a in [i * (m + 1) + j] for t in ((a, a + 1, a + m + 2), (a, a + m + 2, a + m + 1))]; add('cloth', P, N, U, T, [(0, .3, .5, 0)] * len(P)); add('cloth', P - N * .035, -N, U, T, [(1, .3, .5, 0)] * len(P))
    for i in range(4): beam((X - 2.2, Y - .3 + i * .24, z + .82), (X - .1, Y - .3 + i * .24, z + .82), .22, .05)   # mesa de trabajo
    for u in (-2.05, -.25):
        for v in (-.2, .34): beam((X + u, Y + v, z - .05), (X + u, Y + v, z + .8), .08, .08)
    solid(X - 2.25, Y - .42, z, X - .05, Y + .55, z + .85)
    for x, y, s, h, a in ((X - 4.3, Y - 1.9, .85, .7, .2), (X - 4.6, Y - 2.9, .7, .6, .5), (X - 4.25, Y - 1.95, .6, .5, .7)):   # cajas
        zz = z if h != .5 else z + .7
        for i in range(4): c = rot((0, 0), a, (x, y)); block(c[0], c[1], zz + i * h / 4, s, s, h / 4 - .012, 'wood', .012, a, (R.random() * .3, .4, None, 0))
        G.COL.append((x, y, zz + h / 2, s, s, h, a))
    ax, ay = X + 6.2, Y - .6; dv = math.pi / 9; f = lambda r, t, v: (ax + r * math.cos(t), ay + v, z + .4 + r * math.sin(t))   # el arco que está tallando Bruno, sobre su cimbra
    for i in (0, 1, 2, 3, 4, 7, 8): a0, a1 = math.pi - i * dv - .012, math.pi - (i + 1) * dv + .012; hexa([f(r, t, v) for v in (.4, -.4) for r, t in ((1.3, a0), (1.3, a1), (1.85, a1), (1.85, a0))], .035, 'trim', (0, .2, None, 0), .008)
    for i in range(9): a0, a1 = math.pi - i * dv, math.pi - (i + 1) * dv; [hexa([f(r, t, v) for v in (w + .06, w - .06) for r, t in ((1.12, a0), (1.12, a1), (1.29, a1), (1.29, a0))], .01, 'wood') for w in (-.26, .26)]
    beam((ax - 1.2, ay, z + .42), (ax + 1.2, ay, z + .42), .5, .1); beam((ax, ay, z + .4), (ax - .8, ay, z + 1.25), .1, .1); beam((ax, ay, z + .4), (ax + .8, ay, z + 1.25), .1, .1)
    for s in (-1, 1): sillar(X + 6.2 + s * 1.58, Y - .6, z - .05, .7, .95, .42)
    beam((ax, ay, z), (ax, ay, z + 1.6), .14, .14); solid(X + 4.4, Y - 1, z, X + 8, Y - .2, z + 1.9)
    for x, y, a, h in ((X + 9.6, Y + .4, .2, .5), (X + 9.4, Y - .8, .5, .45), (X + 9.55, Y - .1, .3, .42)): sillar(x, y, z + (0 if h != .42 else .47), .95, .7, h, a)
    for i in range(9): a = i * math.tau / 9; block(X + 1.2 + .55 * math.cos(a), Y - 4.4 + .55 * math.sin(a), z - .05, .3, .24, .22, 'rubble', .05, a, (0, .8, None, 0), .03)   # hoguera
    for i in range(4): a = i * .8; beam((X + 1.2 - .4 * math.cos(a), Y - 4.4 - .4 * math.sin(a), z + .06), (X + 1.2 + .4 * math.cos(a), Y - 4.4 + .4 * math.sin(a), z + .2), .09, .09)
PIL = []
def pilares():
    p = np.array([0., 0.]); q = [p.copy()]
    for i in range(10): h = 1.75 - .5 * i / 9 + .95 * math.cos(i * 1.15); p = p + 2.7 * np.array([math.cos(h), math.sin(h)]); q.append(p.copy())
    q = np.array(q); q += np.array([-114.6, 61.3]) - q[-1]
    for i, (x, y) in enumerate(q): h = [.95, 1.25, 1.6, 1.4, 1.9, 2.2, 1.95, 2.4, 2.2, 2.6, 2.95][i]; PIEZA['columna'](x, y, Z0 + .32, h - .32, .72, False); PIL.append([round(float(x), 2), round(float(y), 2), Z0 + h])
    for i, (x, y) in enumerate(q[1:-1:3]): PIEZA['tumbada'](x + (3.4 if i % 2 else -4.2), y - 1.5, Z0, R.uniform(.05, .25), R.uniform(2.4, 3.6), .55)
    sillar(q[0][0] - 1.3, q[0][1] - 1.1, Z0 - .05, 1.2, .9, .55, .3)
CAN = 5.35
def acueducto():
    """Canal sobre arcos que baja de los riscos. Del último tramo solo queda un pretil: la Viga."""
    y = 64.; xs = [-141.5, -134.5, -127.5, -120.5, -113.5]; z1 = Z0 + CAN
    for x in xs[1:]:
        z = Z0 - .3; k = 0
        for w, d, h in ((2.0, 3.4, .7),): block(x, y, z, w, d, h, 'trim', .05, 0, (0, .6, None, .5), .01)
        z += .7
        while z < z1 - 2.9:
            hh = .56
            for v in (-1, 0, 1): block(x + (R.uniform(-.02, .02)), y + v * .93, z, 1.5, .915, hh - .012, 'trim', .035, 0, (0, .4, None, .25), .012)
            z += hh
        for v in (-1, 1): block(x, y + v * 1.5, z - .1, 1.8, .25, .22, 'trim', .03, 0, (0, .4, None, .3))
        solid(x - .75, y - 1.4, Z0, x + .75, y + 1.4, z1 - .4); solid(x - 1, y - 1.7, Z0 - .3, x + 1, y + 1.7, Z0 + .4)
    for a, b in zip(xs, xs[1:]):
        op = [((b - a) / 2, 0, b - a - 1.5, 2.5, 'aTq')]; zb = z1 - 3.1
        wall((a, y - 1.4), (b, y - 1.4), zb, 2.9, op, -1, dirt=.6, moss=.35, back=2.8); wall((b, y + 1.4), (a, y + 1.4), zb, 2.9, op, -1, dirt=.6, moss=.35, back=.1)
        slabs(a, y - 1.05, b, y + 1.05, z1 - .02, None, s=.9)
        for v in (-1, 1): course((a, y + v * 1.3, ), (b, y + v * 1.3), z1 - .25, .27, .75, l=1.1, moss=.5); [block(x + .5, y + v * 1.3, z1, .97, .34, R.choice((.5, .5, .5, .22)), 'trim', .035, 0, (0, .35, None, .4), .012) for x in np.arange(a, b - .1, 1.)] if b < -114 else None
        solid(a, y - 1.6, z1 - .5, b, y + 1.6, z1); [solid(a, y + v * 1.3 - .17, z1, b, y + v * 1.3 + .17, z1 + .45) for v in (-1, 1)] if b < -114 else None
    wall((xs[-1] + .75, y - 1.4), (xs[-1] + .75, y + 1.4), Z0, CAN - .05, (), -1, dirt=.6, mat='rubble')   # corte roto
    x = xs[-1] + .3; e = PAL[0] - 16.2
    while x < e - .1:   # la viga: el pretil que aguantó, de punta a punta
        l = min(R.uniform(1.3, 1.9), e - x); l = e - x if e - x - l < .6 else l; block(x + l / 2, y, z1 - .62, l - .01, .52, .62, 'trim', .03, 0, (0, .35, None, .35), .008); x += l
    solid(xs[-1] + .3, y - .26, z1 - .62, e, y + .26, z1)
    for x, h in ((-107.2, 2.3), (-108.6, .9)): block(x, y + (0 if h > 2 else .8), Z0 - .2, 1.6, 2.2 if h > 2 else 1.1, h, 'rubble', .08, .15, (0, .7, None, .5), .06, col=True)
    beam((-107.2, y, Z0 + 2), (-107.2, y, z1 - .6), .34, .34); beam((-107.2, y, Z0 + 3), (-105.6, y, z1 - .62), .2, .2); beam((-107.2, y, Z0 + 3), (-108.8, y, z1 - .62), .2, .2)   # puntal de los albañiles de Bruno
def palacio():
    X, Y = PAL; z = Z0
    M = [(-16, 0, 1, 28, 3), (16, 0, 1, 28, 3), (0, 13.5, 33, 1, 3), (-9, -13.5, 14, 1, 3), (10, -13.5, 13, 1, 3), (-10, 4, 1, 14, 2.4), (-4, -4, 1, 14, 3), (-7, -4, 6, 1, 2.4), (2, 6, 12, 1, 5), (2, -2, 1, 10, 3), (8, -4, 1, 14, 2.4), (5, -9, 6, 1, 3), (12, 3, 8, 1, 5)]
    for i, (x, y, w, d, h) in enumerate(M): muro(X + x, Y + y, w, d, z, h - .25, (.5, .1, .7, .3)[i % 4], roto=h < 5, moss=.3)
    for sx in (-1, 1):   # torreones de esquina
        for sy in (-1, 1): x, y = X + sx * 15.6, Y + sy * 13; muro(x, y, 3, 3, z, 4.6, .3, cap=False); [course(a, b, z + 4.5, .3, .6, moss=.4) for a, b in (((x - 1.5, y - 1.5), (x + 1.5, y - 1.5)), ((x + 1.5, y - 1.5), (x + 1.5, y + 1.5)), ((x + 1.5, y + 1.5), (x - 1.5, y + 1.5)), ((x - 1.5, y + 1.5), (x - 1.5, y - 1.5)))]; slabs(x - 1.5, y - 1.5, x + 1.5, y + 1.5, z + 4.8, None, .9); solid(x - 1.7, y - 1.7, z + 4.5, x + 1.7, y + 1.7, z + 4.8)
    for x, y, w, d in ((2, 4, 8, 5), (11, 4, 5, 3)):   # los dos suelos altos que quedan: losa sobre vigas
        slabs(X + x - w / 2, Y + y - d / 2, X + x + w / 2, Y + y + d / 2, z + 5, None, .95); grid('wood', (X + x - w / 2, Y + y + d / 2, z + 4.8), (1, 0, 0), (0, -1, 0), w, d, lambda p, u, v: (0, .6, .4, 0), step=1); solid(X + x - w / 2, Y + y - d / 2, z + 4.7, X + x + w / 2, Y + y + d / 2, z + 5)
        for v in np.arange(-w / 2 + .3, w / 2, .95): beam((X + x + v, Y + y - d / 2 - .15, z + 4.68), (X + x + v, Y + y + d / 2 + .1, z + 4.68), .2, .24)
        for a, b in (((-w / 2, -d / 2), (w / 2, -d / 2)), ((w / 2, -d / 2), (w / 2, d / 2)), ((-w / 2, d / 2), (-w / 2, -d / 2))): course((X + x + a[0], Y + y + a[1]), (X + x + b[0], Y + y + b[1]), z + 4.8, .2, .3, moss=.4)
    # rellano de llegada de la viga: un resto de forjado pegado al muro oeste
    x0, x1, y0, y1 = X - 15.5, X - 11.9, 62.4, 65.6; slabs(x0, y0, x1, y1, z + 3, None, .9); grid('wood', (x0, y1, z + 2.8), (1, 0, 0), (0, -1, 0), x1 - x0, y1 - y0, lambda p, u, v: (0, .6, .4, 0), step=1); solid(x0, y0, z + 2.7, x1, y1, z + 3)
    for p, q in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1))): course(p, q, z + 2.8, .2, .3, moss=.4)
    for y in np.arange(y0 + .3, y1, .85): beam((x0, y, z + 2.68), (x1 + .12, y, z + 2.68), .2, .24)
    for y in (y0 + .35, y1 - .35): PIEZA['columna'](x1 - .35, y, z + .32, 2.2, .3, False)
    for x, y in ((-1.6, 1.9), (5.6, 1.9), (13, 2.9), (9, 5.2), (-6, 9), (-13, 2)): PIEZA['columna'](X + x, Y + y, z + .32, 4.0 if y < 4 and x > -5 else R.choice((1.4, 2.4)), .42, False)
    # sillares caídos: los escalones de quien sabe mirar
    for x, y, w, d, h, a in ((-8.6, -11.9, 1.5, 1.2, 1.0, .1), (-5.4, -7, 1.3, 1.3, 1.1, 0), (-13.4, 7.6, 1.4, 1.2, 1.05, .2), (-2.6, -9.6, 1.2, 1.4, 1.1, .1), (.6, -11.2, 1.3, 1.1, 1.0, .3), (9.7, -6, 1.3, 1.5, 1.0, .1), (14, -2.4, 1.4, 1.3, 1.1, .1), (3.4, 9.2, 1.4, 1.3, 1.05, 0), (12.6, 11, 1.5, 1.2, 1, .2), (-14.4, -9, 1.2, 1.5, 1.0, 0)): sillar(X + x, Y + y, z - .05, w, d, h, a)
    for w, x0, y0, x1, y1 in ((1, -15.4, -12.9, 15.4, 12.9),): slabs(X + x0, Y + y0, X + x1, Y + y1, z, lambda x, y: ruido(x, y, 3, .3) < .12 and not inside(x, y), s=1.1)
def anfiteatro():
    X, Y = CAS; z = Z0; n = 15
    for i in range(5):
        r = 7.8 + i * 1.6; h = .8 * (i + 1)
        for s in range(n):
            a = math.pi * (s + .5) / n; w = 2 * (r + .8) * math.tan(math.pi / n / 2); x, y = X + r * math.cos(a), Y + r * math.sin(a); falta = i == 4 and s in (3, 4, 11) or i == 3 and s == 4; cun = s in (2, 7, 12)
            hh = h - (.8 if falta else 0); G.COL.append((x + (.4 * math.cos(a) if i == 4 else 0), y + (.4 * math.sin(a) if i == 4 else 0), z + hh / 2, 2.4 if i == 4 else 1.6, w, hh, a))
            f = lambda q, v, zz: (X + q * math.cos(a) - v * math.sin(a), Y + q * math.sin(a) + v * math.cos(a), zz); k = max(1, round(w / 1.15)); t = math.tan(math.pi / n / 2)
            for j in range(k):   # frente de sillares y asiento con vuelo
                g = lambda q, u, zz: f(q, q * t * 2 * (u - .5), zz); u1, u0 = (j + .006) / k, (j + .994) / k
                hexa([g(r - .8, u0, z + hh - .82), g(r - .8, u1, z + hh - .82), g(r + .85, u1, z + hh - .82), g(r + .85, u0, z + hh - .82), g(r - .8, u0, z + hh - .2), g(r - .8, u1, z + hh - .2), g(r + .85, u1, z + hh - .2), g(r + .85, u0, z + hh - .2)], .03, 'trim', (0, .5, None, .25), .008)
                hexa([g(r - .9, u0, z + hh - .19), g(r - .9, u1, z + hh - .19), g(r + .8, u1, z + hh - .19), g(r + .8, u0, z + hh - .19), g(r - .9, u0, z + hh), g(r - .9, u1, z + hh), g(r + .8, u1, z + hh), g(r + .8, u0, z + hh)], .035, 'floor' if not cun else 'trim', (0, .3, None, .3), .01)
            if cun and not falta: c = f(r - 1.02, 0, z + hh - .8); block(*c, .42, 1.25, .4, 'trim', .03, a, (0, .4, None, .2))
            if i == 4: p, q = (X + 15.8 * math.cos(a + math.pi / n / 2), Y + 15.8 * math.sin(a + math.pi / n / 2)), (X + 15.8 * math.cos(a - math.pi / n / 2), Y + 15.8 * math.sin(a - math.pi / n / 2)); wall(q, p, z, hh, [(math.dist(p, q) / 2, 0, 1.7, 2.6, 'a')] if s % 2 == 0 and not falta else (), .2, dirt=.6, moss=.3, depth=1.1)
        for sg in (-1, 1): x = X + sg * r; wall(*(((x - .8, Y), (x + .8, Y))), z, h, (), -1, dirt=.7, moss=.3); block(x, Y - .12, z + h - .19, 1.6, .3, .2, 'trim', .03, 0, (0, .4, None, .3))
    for r0, r1, m in ((.0, 1.5, 8), (1.52, 3.2, 16), (3.22, 4.9, 24), (4.92, 6.6, 30)): anillo(X, Y, z - .1, r0, r1, .25, m, (0, .25, None if r0 != 3.22 else .95, .1), 'floor')
    solid(X - 4.6, Y - 4.6, z, X + 4.6, Y + 4.6, z + .15); [G.COL.append((X, Y, z + .075, 13, 2.7, .15, math.pi * i / 8)) for i in range(8)]
    for s in (-1, 1): sillar(X + s * 8.6, Y - 3.2, z - .05, 2.2, 1.8, 1.25); PIEZA['columna'](X + s * 11.6, Y - 3.2, z + .32, 4.6 if s > 0 else 2.6, .6, s > 0)
def colosos(F):
    d = np.load(F); X_ = []
    for (x, y), a, q in COLOSOS:
        z = Z0; an = a
        for (w, h, z0, m) in ((9.0, .6, -.2, .5), (8.2, 2.2, .4, .3), (8.8, .45, 2.6, .4), (7.0, .95, 3.05, .3)):   # pedestal de hiladas
            k = max(3, round(w / 1.45)); filas = max(1, round(h / .7))
            for f in range(filas):
                for i in range(k):
                    for s in range(4): u = (i + .5) * w / k - w / 2; p = rot((u, -w / 2 + .5), an + s * math.pi / 2, (x, y)); block(p[0], p[1], z + z0 + f * h / filas, w / k - .012, 1.0, h / filas - .012, 'trim', .04, an + s * math.pi / 2, (0, .4, None, m), .012) if i < k - 1 or True else None
            c = [rot((u * w / 2, v * w / 2), an, (x, y)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; add('trim', [(*p, z + z0 + h - .02) for p in c], [(0, 0, 1)] * 4, [(p[0] / 1.7, p[1] / 1.7) for p in c], [(0, 1, 2), (0, 2, 3)], [(0, .4, .5, .3)] * 4); G.COL.append((x, y, z + z0 + h / 2, w, w, h, an))
        for s in range(4): p = rot((0, -4.18), an + s * math.pi / 2, (x, y)); [block(*rot((g, -4.16), an + s * math.pi / 2, (x, y)), z + .95 + abs(g) * .4, .3, .12, 1.2 if g == 0 else .75, 'floor', .02, an + s * math.pi / 2, (0, .1, .9, 0)) for g in (-.7, 0, .7)]
        zb = z + 3.95; P, N, T = d[f'P{q}'], d[f'N{q}'], d[f'T{q}']; c, s = math.cos(an), math.sin(an); M = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]]); V = P[T].reshape(-1, 3); W = N[T].reshape(-1, 3); th = np.arctan2(V[:, 0], -V[:, 1]).reshape(-1, 3); th[(th.max(1) - th.min(1) > math.pi)] %= 2 * math.pi; UV = np.stack([th.reshape(-1) * 2.2 / 1.7, V[:, 2] / 1.7], 1)
        key = np.concatenate([V.round(4), UV.round(4)], 1); _, fi, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); V, W, UV = V[fi], W[fi], UV[fi]; hil = np.floor(V[:, 2] / 1.45)   # hiladas: cada tambor de sillares, con su tono
        add('trim', V @ M.T + np.array([x, y, zb]), W @ M.T, UV, inv.reshape(-1, 3), [(0, .22 + .4 * max(0, 1 - v[2] / 2.5) + .25 * max(0, noise.noise(Vector((v[0], v[1], v[2] * .25)))), .5, max(0, noise.noise(Vector((v[0] * .5, v[1] * .5, v[2] * .4 + 3))) * .9 - .12)) for v, h in zip(V, hil)])
        V0 = P @ M.T + np.array([x, y, zb]); hz = V0[:, 2]
        for lo in np.arange(zb, hz.max() - .3, 1.8):   # la figura, por rebanadas convexas
            s_ = V0[(hz >= lo - .1) & (hz <= lo + 1.9)]; pts = [s_[np.argmax(s_ @ np.array([math.cos(t) * math.cos(e), math.sin(t) * math.cos(e), math.sin(e)]))] for e in (-1, -.4, .4, 1) for t in np.linspace(0, math.tau, 10, endpoint=False)]; G.macizo(pts)
        L = 16.2 if not q else 9.3; lz = rot((-.12, -2.72), an, (x, y)); zz = zb   # lanza de sillares cilíndricos
        while zz < zb + L - .1: hh = min(1.35, zb + L - zz); anillo(lz[0], lz[1], zz, 0, .2, hh - .01, 8, (0, .35, .75, .1)); zz += hh
        if not q: o = rot((0, 0), an, lz); hexa([rot((u * .42, v * .16), an, lz) + (zz,) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [rot((u * .5, v * .14), an, lz) + (zz + .7,) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .04, 'trim'); hexa([rot((u * .5, v * .14), an, lz) + (zz + .7,) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [rot((u * .03, v * .03), an, lz) + (zz + 2.4,) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .02, 'trim')
        else:
            for i, (u, v, r) in enumerate(((5.6, -4, .8), (6.4, -2.2, 2.2), (4.6, -5.8, .3), (7.2, -4.8, 1.4))): p = rot((u, v), an, (x, y)); block(p[0], p[1], z - .1, 1.6 - i * .2, 1.0, .9 - i * .12, 'trim', .12, r, (0, .5, None, .5), .1, col=True)
def muralla():
    """Muralla del Norte, con la puerta atrancada por dentro."""
    X = -16.5; z = Z0; Y0, Y1 = 38.5, 92; P = 50.6
    for a, b in ((Y0, P - 4.2), (P + 4.2, 72), (72, Y1)):
        wall((X + 1.4, a), (X + 1.4, b), z, 8.2, (), .3, dirt=.5, moss=.15, tono=.6); wall((X - 1.4, b), (X - 1.4, a), z, 8.2, [(u, 3.6, .45, 1.6, 'n') for u in np.arange(3.5, b - a - 2, 5.5)], .35, dirt=.7, moss=.3, tono=.5, back=.4)
        for s in (-1, 1):
            p, q = (X + s * 1.4, a), (X + s * 1.4, b); course(p, q, z, .5, .3, moss=.5); course(p, q, z + 5.5, .22, .2); course(p, q, z + 8.1, .3, .55, moss=.3); y = a + .5
            while y < b - .5: block(X + s * 1.35, y, z + 8.4, .5, 1.15, R.choice((1.2, 1.2, 1.2, .5)), 'trim', .04, 0, (0, .35, None, .3), .015); y += 1.95
        grid('floor', (X - 1.4, a, z + 8.25), (1, 0, 0), (0, 1, 0), 2.8, b - a, lambda p, u, v: (0, .5, .5, .3), step=.8); solid(X - 1.6, a, z, X + 1.6, b, z + 30)
    for y in (P - 5.7, P + 5.7, 74): house(X - 3, y - 2.6, X + 2.4, y + 2.6, z, [5.5, 5.2], 'hip' if y < 70 else 'flat', 2.2, (.25, .5), W=[(2.6, 1.6, .5, 1.6, 'n'), (2.6, 7, 1.0, 1.8, 'wa')], S=[(2.6, 7, .9, 1.7, 'wa')], N=[(2.6, 7, .9, 1.7, 'wa')], dent=True, moss=.25, tono=.45)
    a, b = P - 3.2, P + 3.2; op = [(3.2, 0, 4.4, 5.6, 'aTq')]; wall((X - 1.5, b), (X - 1.5, a), z, 9, op, .1, back=1.2, dirt=.6, moss=.2, tono=.45); wall((X + 1.5, a), (X + 1.5, b), z, 9, (), .1, tono=.45); course((X - 1.5, b), (X - 1.5, a), z + 8.9, .35, .7, moss=.3)
    G.GR = '#340'   # hojas de la puerta: tablones con herrajes y la tranca echada por detrás
    for i in range(12): v = -2.2 + 4.4 * (i + .5) / 12; h = 3.4 + math.sqrt(max(0, 2.2 ** 2 - v * v)) - .05; beam((X - .75, P + v, z + .05), (X - .75, P + v, z + h), .14, .355)
    for h in (.7, 2.2, 3.6): block(X - .86, P, z + h, .06, 4.2, .2, 'iron', .01); [block(X - .9, P + v, z + h + .05, .08, .1, .1, 'iron', .02) for v in np.arange(-1.9, 2, .55)]
    for s in (-1, 1): anillo(X - .92, P + s * .35, z + 1.55, .0, .12, .06, 8, mat='iron')
    G.GR = ''; solid(X - 1.2, a, z, X + 1.2, b, z + 30)
    for s in (-1, 1): PIEZA['columna'](X - 5.4, P + s * 5.2, z + .32, 5.2, .55, True)
PIEZA = {}
ARB = [(-133, 50, 1.9, .3), (-137, 28, 1.7, 2), (-120, 29.5, 1.6, 1), (-113, 17.5, 1.7, 4), (-97, 20, 1.6, 2.6), (-92, 30, 1.4, 5), (-122, 72, 1.8, .7), (-104, 84, 1.8, 2.2), (-108, 73, 1.5, 3.4), (-60, 64, 1.7, 1.1), (-52, 80, 1.9, 4.2), (-67, 90, 1.8, .2), (-36, 82, 1.7, 2.7), (-28, 64, 1.5, 5), (-40, 34, 1.5, 1.8), (-76, 47.5, 1.4, 3.1), (-88, -6, 1.7, .5), (-70, -10, 1.6, 2.4), (-92, 4, 1.5, 4.1), (-79, 82, 1.25, 2), (-73, 64, 1.1, 1)]
def verde():
    ok = lambda x, y, m=0: y > edge(x) + .5 and -152 < x < -19 and not inside(x, y) and via(x, y) > m and math.hypot(x - CAS[0], y - CAS[1]) > (6.7 if y < CAS[1] else 16)
    for _ in range(230):
        x = R.uniform(-150, -20); y = R.uniform(edge(x) + .8, 92)
        if ok(x, y, 3.4): mata(x, y, Z0, R.uniform(.5, 1.5), n=3)
    for _ in range(50):
        x = R.uniform(-98, -34); y = R.uniform(-24, 11)
        if x < -60 and y < edge(x) - 1 and abs(x - ESC) > 4.4 and dist(BAJA[0], x, y) > 3 and not inside(x, y): mata(x, y, 0, R.uniform(.5, 1.3), n=3)
    n = 0
    for _ in range(26000):
        if R.random() < .55: l = R.choice(VIA + VIA[:1]); k = R.randrange(len(l) - 1); t = R.random(); x = l[k][0] + (l[k + 1][0] - l[k][0]) * t + R.gauss(0, 6); y = l[k][1] + (l[k + 1][1] - l[k][1]) * t + R.gauss(0, 6)
        elif R.random() < .5: x, y = PAL[0] + R.uniform(-19, 19), PAL[1] + R.uniform(-17, 16)
        else: x = R.uniform(-140, -20); y = R.uniform(14, 90)
        d = via(x, y) if y > edge(x) else 99; m = ruido(x, y, 5)
        if not ok(x, y) or R.random() > (.12 if d < 2.6 else .75 if m > .05 else .28): continue
        planta(x, y, Z0 - .03, R.uniform(.14, .34) * (1.5 if m > .3 else 1), R.choice((8, 14, 9, 9)), 2, None, None, .25); n += 1
    print('hierba de la explanada', n, flush=True)
    for a, b in zip(BORDE[2:], BORDE[3:]):
        d = np.array(b, float) - a; L = np.linalg.norm(d); d /= L
        for _ in range(int(L / 7)): u = R.uniform(.5, L - .5); hiedra((*a, 0), (*d, 0), (0, 0, 1), (d[1], -d[0], 0), [(u, 3.2, R.uniform(.8, 1.4), 36)]) if abs(a[0] + d[0] * u - ESC) > 5 else None
    X, Y = PAL
    for o, du, n_, p in (((X - 16, Y - 14.02, Z0), (1, 0, 0), (0, -1, 0), ((3, 2.2, 1.2, 40), (11, 2.4, 1.0, 34), (24, 2.3, 1.3, 40))), ((X - 16.52, Y + 14, Z0), (0, -1, 0), (-1, 0, 0), ((6, 2.3, 1.2, 40), (20, 2.2, 1.0, 34))), ((X - 4, Y + 5.48, Z0), (1, 0, 0), (0, -1, 0), ((1, 4.2, 1.1, 36), (11, 4, 1.2, 36)))): hiedra(o, du, (0, 0, 1), n_, p)
    hiedra((-17.92, 72, Z0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(4, 7, 1.6, 70), (13, 7.4, 1.3, 50)]); hiedra((-123.7, 30.4, Z0), (0, 1, 0), (0, 0, 1), (1, 0, 0), [(.8, 7.6, 1.2, 50), (3.4, 4, 1.2, 40)])
    for x in (-134.5, -120.5): hiedra((x - .75, 62.58, Z0), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(.7, 3, 1.1, 44)])
def todo(col, tumb, colo):
    PIEZA.update(columna=col, tumbada=tumb); cierre(); terreno(); puerta(); campamento(); pilares(); acueducto(); palacio(); anfiteatro(); colosos(colo); muralla()
