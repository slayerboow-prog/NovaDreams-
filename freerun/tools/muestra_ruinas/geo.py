"""Piezas de la muestra de acabado de Ruinas Olvidadas: todo en metros, x este, y norte, z arriba."""
import numpy as np, math, random
from mathutils import noise, Vector
R = random.Random(7)
M = {}      # material -> dict de listas
GR = ''     # sufijo de grupo: piezas que se mueven juntas
COL = []    # cajas de colisión: centro, tamaño, giro z
SC = dict(wall=2.6, rubble=2.4, trim=1.7, floor=1.9, ground=3.0, roof=1.5, wood=1.3, blue=1.3, cliff=6.0, cloth=1.0, iron=1.0, dark=1.0, under=2.0, core=2.4)

def add(mat, P, N, UV, T, K):
    m = M.setdefault(mat + GR, dict(P=[], N=[], UV=[], T=[], K=[], n=0)); P = np.asarray(P, 'f'); N = np.asarray(N, 'f'); T = np.array(T, 'i')
    q = P[T]; w = (np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]) * N[T].sum(1)).sum(1) < 0; T[w] = T[w][:, ::-1]   # cara hacia su normal
    m['P'].append(P); m['N'].append(N); m['UV'].append(np.asarray(UV, 'f')); m['T'].append(T + m['n']); m['K'].append(np.asarray(K, 'f')); m['n'] += len(P)

def boxuv(p, n, s, off=(0, 0)):
    a = [abs(v) for v in n]
    if a[2] >= a[0] and a[2] >= a[1]: return (p[0] / s + off[0], p[1] / s + off[1])
    return ((p[1] if a[0] > a[1] else p[0]) / s + off[0], -p[2] / s + off[1])

F6 = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]   # abajo, arriba, sur, este, norte, oeste
def hexa(c, b, mat, k=(0, .2, None, 0), jit=0.0, skip=(), swap=False):
    """Piedra de 8 esquinas con cantos biselados. k: revoco, suciedad, azar, musgo."""
    c = np.array(c, float); rnd = R.random() if k[2] is None else k[2]
    if jit: c += np.array([[R.uniform(-jit, jit) for _ in range(3)] for _ in range(8)])
    P, N, UV, T, idx = [], [], [], [], {}; off = (R.random() * 7, R.random() * 7); s = SC[mat]
    for fi, f in enumerate(F6):
        q = c[list(f)]; n = np.cross(q[1] - q[0], q[2] - q[0]) + np.cross(q[2] - q[0], q[3] - q[0]); L = np.linalg.norm(n); n = n / L if L > 1e-9 else np.array([0, 0, 1.])
        for i in range(4):
            e1 = q[(i + 1) % 4] - q[i]; e2 = q[(i - 1) % 4] - q[i]; l1 = np.linalg.norm(e1) + 1e-9; l2 = np.linalg.norm(e2) + 1e-9
            p = q[i] + e1 / l1 * min(b, l1 * .45) + e2 / l2 * min(b, l2 * .45); idx[(fi, f[i])] = len(P); P.append(p); N.append(n); u = boxuv(p, n, s, off); UV.append(u[::-1] if swap else u)
        if fi not in skip: a = idx[(fi, f[0])]; T += [(a, a + 1, a + 2), (a, a + 2, a + 3)]
    for i, f in enumerate(F6):
        for j, g in enumerate(F6):
            if j <= i: continue
            sh = [v for v in f if v in g]
            if len(sh) == 2:
                a, d = sh; ia = f.index(a)
                if f[(ia + 1) % 4] != d: a, d = d, a
                T += [(idx[(i, d)], idx[(i, a)], idx[(j, a)]), (idx[(i, d)], idx[(j, a)], idx[(j, d)])]
    for v in range(8):
        fs = [i for i, f in enumerate(F6) if v in f]; t = [idx[(i, v)] for i in fs]; p = [P[i] for i in t]
        if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), N[t[0]] + N[t[1]] + N[t[2]]) < 0: t = t[::-1]
        T.append(tuple(t))
    add(mat, P, N, UV, T, [(k[0], k[1], rnd, k[3])] * len(P))

def rot(p, a, o=(0, 0)):
    c, s = math.cos(a), math.sin(a); return (o[0] + p[0] * c - p[1] * s, o[1] + p[0] * s + p[1] * c)
def block(x, y, z, sx, sy, sz, mat='trim', b=.025, a=0, k=(0, .2, None, 0), jit=.008, skip=(), col=False, swap=False, top=None):
    """Bloque con base en z y centro en x, y. top: escala de la cara de arriba."""
    t = top or 1; c = [rot((u * sx / 2 * w, v * sy / 2 * w), a, (x, y)) + (h,) for h, w in ((z, 1), (z + sz, t)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    hexa(c, b, mat, k, jit, skip, swap)
    if col: COL.append((x, y, z + sz / 2, sx, sy, sz, a))
MAC = []    # colisión de forma libre: nubes de puntos convexas (fustes redondos, escalones en rampa, estatuas)
CIR = []    # (x, y, r): lo que ocupan en planta, para no plantar hierba dentro
def macizo(pts): MAC.append([tuple(float(v) for v in p) for p in pts])
def casco(P):
    """Envoltura convexa aproximada de una malla."""
    P = np.asarray(P); macizo([P[np.argmax(P @ np.array([math.cos(t) * math.cos(e), math.sin(t) * math.cos(e), math.sin(e)]))] for e in (-1.4, -.6, 0, .6, 1.1, 1.5) for t in np.linspace(0, math.tau, 8, endpoint=False)])
    CIR.append((*((P.min(0) + P.max(0)) / 2)[:2], float(np.ptp(P[:, :2], axis=0).min()) / 2))
def cono(x, y, z0, z1, r0, r1, n=12):
    macizo([(x + r * math.cos(math.tau * i / n), y + r * math.sin(math.tau * i / n), z) for r, z in ((r0, z0), (r1, z1)) for i in range(n)]); CIR.append((x, y, max(r0, r1)))
def solid(x0, y0, z0, x1, y1, z1): COL.append(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, 0))

def grid(mat, o, du, dv, lu, lv, kf, step=.35, us=(), vs=(), hole=None, amp=.012, nrm=None, off=(0, 0)):
    """Superficie rectangular con malla fina: la luz horneada va en los vértices."""
    o, du, dv = (np.array(v, float) for v in (o, du, dv)); n = np.cross(du, dv) if nrm is None else np.array(nrm, float)
    def cuts(l, ex):
        ex = sorted({0., l, *[round(e, 4) for e in ex if 0 < e < l]}); r = []
        for a, b in zip(ex, ex[1:]): m = max(1, round((b - a) / step)); r += [a + (b - a) * i / m for i in range(m)]
        return r + [l]
    U, W = cuts(lu, us), cuts(lv, vs); P, N, UV, T, K = [], [], [], [], []
    for v in W:
        for u in U:
            p = o + du * u + dv * v; q = p + n * amp * noise.noise(Vector(p * 1.3)) * 2; P.append(q); N.append(n); UV.append(boxuv(p, n, SC[mat], off)); K.append(kf(p, u, v))
    w = len(U)
    for j in range(len(W) - 1):
        for i in range(w - 1):
            if hole and hole((U[i] + U[i + 1]) / 2, (W[j] + W[j + 1]) / 2): continue
            a = j * w + i; T += [(a, a + 1, a + w + 1), (a, a + w + 1, a + w)]
    add(mat, P, N, UV, T, K)

def poly(mat, pts, uv, k=(0, .3, .5, 0), n=None):
    pts = [np.array(p, float) for p in pts]; n = np.cross(pts[1] - pts[0], pts[2] - pts[0]) if n is None else np.array(n, float); n = n / np.linalg.norm(n); add(mat, pts, [n] * len(pts), uv, [(0, i, i + 1) for i in range(1, len(pts) - 1)], [k] * len(pts))

def wall(a, b, z0, h, ops=(), plaster=.5, z_pl=0, depth=.3, dirt=.5, moss=.1, mat='wall', back=None, tono=.8):
    """Muro de a hacia b visto desde fuera (fuera = derecha de a->b). ops: (u, z, ancho, alto, tipo)."""
    a, b = np.array([*a, z0], float), np.array([*b, z0], float); L = np.linalg.norm(b - a); du = (b - a) / L; n = np.array([du[1], -du[0], 0]); up = np.array([0, 0, 1.]); us, vs, box = [], [], []; an = math.atan2(du[1], du[0])
    for u, z, w, hh, t in ops:
        r = w / 2 if 'a' in t else 0; box.append((u - w / 2, z, u + w / 2, z + hh, r)); us += [u - w / 2, u + w / 2]; vs += [z, z + hh]
    hole = lambda u, v: any(x0 < u < x1 and y0 < v < y1 for x0, y0, x1, y1, _ in box)
    seed = R.random() * 50
    def kf(p, u, v):
        q = Vector((p[0] * .32 + seed, p[1] * .32, p[2] * .4)); m = noise.noise(q) + .4 * noise.noise(q * 3.1)
        low = max(0, 1 - v / 1.1); pl = plaster + m * .75 - low * .35 - (1 if v < z_pl else 0); near = min([1] + [max(abs(u - (x0 + x1) / 2) - (x1 - x0) / 2, 0) + max(y0 - v, v - y1, 0) for x0, y0, x1, y1, _ in box]); pl -= max(0, .35 - near) * 1.2
        under = sum(max(0, 1 - (y0 - v) / 1.3) for x0, y0, x1, y1, _ in box if x0 - .1 < u < x1 + .1 and v < y0 and y0 > .5)
        return (min(1, max(0, pl)), min(1, dirt * (low * .9 + .25 + m * .4) + under * .35), tono, min(1, max(0, moss * (low * 2 + .4 + m))))
    grid(mat, a, du, up, L, h, kf, us=us, vs=vs, hole=hole, nrm=n)
    k0 = (0, .35, .5, .05); P = lambda u, z, d=0: a + du * u + up * z - n * d
    for (x0, y0, x1, y1, r), (u, z, w, hh, t) in zip(box, ops):
        D = depth if 'T' not in t else back; ys = y1 - r; arc = [(u + r * math.cos(i / 12 * math.pi), ys + r * math.sin(i / 12 * math.pi)) for i in range(13)] if r else [(x1, y1), (x0, y1)]
        if r:   # enjutas: del arco al borde recto
            for (p, q) in zip(arc, arc[1:]):
                pts = [P(p[0], p[1]), P(p[0], y1), P(q[0], y1), P(q[0], q[1])]; poly(mat, pts, [boxuv(v, n, SC[mat]) for v in pts], kf(P(p[0], y1), p[0], y1), n)
        line = [(x1, y0)] + arc + [(x0, y0)]; ll = 0
        for p, q in zip(line, line[1:]):   # jambas e intradós
            if abs(p[0] - q[0]) + abs(p[1] - q[1]) < 1e-5: continue
            l0 = ll; ll += math.hypot(p[0] - q[0], p[1] - q[1]); uvs = [(l0 / 1.7, 0), (ll / 1.7, 0), (ll / 1.7, D / 1.7), (l0 / 1.7, D / 1.7)]
            pts = [P(*p), P(*q), P(*q, D), P(*p, D)]; nn = np.cross(pts[1] - pts[0], pts[3] - pts[0]); mid = P(u, (y0 + y1) / 2, D / 2); c = sum(pts) / 4
            if np.dot(nn, mid - c) < 0: pts = pts[::-1]; uvs = uvs[::-1]
            poly('trim', pts, uvs, k0)
        if (y0 > .05 or 'T' in t) and 'q' not in t: pts = [P(x0, y0), P(x1, y0), P(x1, y0, D), P(x0, y0, D)]; poly('trim', pts, [(v[0] / 1.7, v[1] / 1.7) for v in pts], k0, up)
        yaw = an
        if 'T' not in t: pts = [P(x0, y0, D), P(x1, y0, D), P(x1, y1, D), P(x0, y1, D)]; poly('dark', pts, [(0, 0)] * 4, k0, n)
        def B(uu, zz, dd, sx, sy, sz, m='trim', **kw): p = P(uu, zz, dd); block(p[0], p[1], p[2], sx, sy, sz, m, a=yaw, **kw)
        def ring(r0, r1, d0, d1, cnt):
            for i in range(cnt):
                t0, t1 = (i + .03) / cnt * math.pi, (i + .97) / cnt * math.pi; f = lambda rr, th, dd: P(u + rr * math.cos(th), ys + rr * math.sin(th), dd); e = .05 if i == cnt // 2 else 0
                hexa([f(r0, t1, d0), f(r0, t0, d0), f(r0, t0, d1), f(r0, t1, d1), f(r1 + e, t1, d0 - e), f(r1 + e, t0, d0 - e), f(r1 + e, t0, d1), f(r1 + e, t1, d1)], .018, 'trim', (0, .3, None, .05), .005)
        if r: ring(r, r + (.22 if w < 1.6 else .42), -.05, .12, 9 if w < 1.6 else 13)
        elif 'n' not in t: B(u, y1, .06, w + .5, .24, .24)
        if 'w' in t:
            B(u, y0 - .13, 0, w + .34, .34, .13, k=(0, .5, None, .2)); 
            for s in (-1, 1):
                if not r: B(u + s * (w / 2 + .09), y0, .04, .17, .2, hh)
            for i in range(1, 4): B(u - w / 2 + w * i / 4, y0, D - .06, .035, .035, y1 - y0 - (r * .3 if r else 0), 'wood', b=.005)
            B(u, y0 + hh * .5, D - .06, w, .04, .05, 'wood', b=.005)
        if 's' in t:   # contraventanas de lamas pintadas
            for s in (-1, 1):
                ang = R.uniform(.1, .5) * s; W2 = w / 2
                for i in range(4):
                    d = (i + .5) / 4 * W2; p = P(u + s * (w / 2 + .1 + d * math.cos(ang)), y0 + .02, -.07 - abs(d * math.sin(ang))); block(p[0], p[1], p[2], W2 / 4 - .008, .035, (ys if r else y1) - y0 - .04, 'blue', .006, yaw - ang, (R.random() * .3, .3, None, 0))
                for zz in (.18, .78): d = W2 / 2; p = P(u + s * (w / 2 + .1 + d * math.cos(ang)), y0 + ((ys if r else y1) - y0) * zz, -.10 - abs(d * math.sin(ang))); block(p[0], p[1], p[2], W2, .03, .08, 'blue', .006, yaw - ang)
        if 'd' in t:
            for i in range(6): B(u - w / 2 + w * (i + .5) / 6, y0, D * .7, w / 6 - .008, .05, y1 - y0 - (0 if not r else r * (1 - math.sqrt(max(0, 1 - ((i - 2.5) / 3) ** 2)))) - .01, 'blue' if 'b' in t else 'wood', b=.008, k=(R.random() * .3, .5, None, 0))
            for zz in (.2, .7): B(u, y0 + hh * zz, D * .7 - .035, w - .04, .02, .07, 'iron', b=.004)
            B(u, 0, -.3, w + .5, .6, y0 if y0 > .05 else .1, k=(0, .5, None, .2))
            if not r:
                for s in (-1, 1): B(u + s * (w / 2 + .12), y0, .02, .24, .26, hh)
    return P, du, n

def quoins(x, y, sx, sy, z0, h, mat='trim'):
    """Cadenas de esquina: sillares largos y cortos alternos. sx, sy: hacia dónde queda la casa."""
    z, i = z0, R.randint(0, 1)
    while z < z0 + h - .1:
        hh = min(R.uniform(.34, .44), z0 + h - z); l, s = (.62, .36) if i % 2 else (.36, .62); l += R.uniform(-.05, .05); p = .045
        block(x + sx * (l / 2 - p), y + sy * (s / 2 - p), z, l, s, hh - .012, mat, .022, 0, (0, .55 if z - z0 < .8 else .2, None, .25 if z - z0 < .5 else .02), .01); z += hh; i += 1

def course(a, b, z, h, d, mat='trim', l=.8, moss=.1, gap=.008):
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); du = (b - a) / L; an = math.atan2(du[1], du[0]); u = 0
    while u < L - .02:
        w = min(R.uniform(l * .7, l * 1.3), L - u); w = L - u if L - u - w < .25 else w; p = a + du * (u + w / 2); block(p[0], p[1], z, w - gap, d, h, mat, .025, an, (0, .35, None, R.random() * moss * 2), .008); u += w

def tiles(e0, e1, r0, r1, z0, z1, over=.35):
    """Faldón de teja árabe: alero e0->e1 (a derechas visto desde fuera), cumbrera r0->r1."""
    A, Bb, C, D = np.array([*e0, z0], float), np.array([*e1, z0], float), np.array([*r1, z1], float), np.array([*r0, z1], float); du = (Bb - A) / np.linalg.norm(Bb - A); up = D - A; up = up - du * np.dot(up, du); H = np.linalg.norm(up); up /= H; n = np.cross(du, up); L = np.linalg.norm(Bb - A); l0, l1 = np.dot(D - A, du), np.dot(C - A, du)
    pts = [A - up * over, Bb - up * over, C, D]; poly('under', pts, [(np.dot(p - A, du) / 2, np.dot(p - A, up) / 2) for p in pts], (0, .9, .2, .1), n); poly('wood', [p - n * .09 for p in pts[::-1]], [(np.dot(p - A, du), np.dot(p - A, up)) for p in pts[::-1]], (0, .8, .3, 0), -n)
    s, st = .225, .36; ang = [math.pi * i / 5 for i in range(6)]; v = -over; row = 0
    while v < H - .1:
        t = max(0, v / H); a0, a1 = l0 * t, L + (l1 - L) * t; cnt = int((a1 - a0) / s)
        for i in range(cnt):
            u = a0 + (a1 - a0 - cnt * s) / 2 + (i + .5) * s + R.uniform(-.008, .008); tilt = R.uniform(-.012, .012); lift = R.uniform(0, .012); rr = R.random(); P, N, UV, T = [], [], [], []; o = (R.random() * 5, R.random() * 5)
            for q, (vv, rad, hh) in enumerate(((v, .118, .035 + lift), (v + st + .05, .098, .012))):
                for th in ang:
                    P.append(A + du * (u + math.cos(th) * rad + tilt * q * 3) + up * vv + n * (math.sin(th) * rad * .85 + hh)); N.append(du * math.cos(th) + n * (math.sin(th) + .15)); UV.append((o[0] + th * .045, o[1] + q * .28))
            for i2 in range(5): a = i2; T += [(a, a + 6, a + 7), (a, a + 7, a + 1)]
            c = len(P)   # canto de la teja
            for th in ang: P.append(A + du * (u + math.cos(th) * .098) + up * v + n * (math.sin(th) * .098 * .85 + .02 + lift)); N.append(-up); UV.append((o[0] + th * .045, o[1]))
            for i2 in range(5): T += [(i2, i2 + 1, c + i2 + 1), (i2, c + i2 + 1, c + i2)]
            add('roof', P, N, UV, [t[::-1] for t in T], [(0, .15 + .25 * R.random() + (.25 if v < .1 else 0), rr, max(0, noise.noise(Vector((u * .5, v * .5, A[0]))) - .1) * .9)] * len(P))
        v += st; row += 1
    # canes del alero
    m = int(L / .55)
    for i in range(m): u = (i + .5) * L / m; p = A + du * u - up * (over * .45) - n * .17; q = up; an = math.atan2(up[1], up[0]); block(p[0], p[1], p[2] - .06, .75, .09, .11, 'wood', .012, an, (0, .5, None, 0), 0)
def ridge(a, b):
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; s = np.cross(d, [0, 0, 1]); s /= np.linalg.norm(s); n = np.cross(s, d); k = max(1, int(L / .36))
    for i in range(k):
        P, N, UV, T = [], [], [], []; o = (R.random() * 5, R.random() * 5)
        for q, (t, r, h) in enumerate(((i * L / k - .03, .14, .03), ((i + 1) * L / k + .03, .12, .005))):
            for j in range(7): th = math.pi * j / 6; P.append(a + d * t + s * math.cos(th) * r + n * (math.sin(th) * r + h)); N.append(s * math.cos(th) + n * math.sin(th)); UV.append((o[0] + th * .05, o[1] + q * .28))
        for j in range(6): T += [(j, j + 7, j + 8), (j, j + 8, j + 1)]
        c = np.cross(np.array(P[7]) - P[0], np.array(P[8]) - P[0]); T = T if np.dot(c, N[0]) > 0 else [t[::-1] for t in T]
        add('roof', P, N, UV, T, [(0, .3, R.random(), .1)] * len(P))
def hip(x0, y0, x1, y1, z, rise):
    w, d = x1 - x0, y1 - y0; m = min(w, d) / 2; r0, r1 = ((x0 + m, (y0 + y1) / 2), (x1 - m, (y0 + y1) / 2)) if w >= d else (((x0 + x1) / 2, y0 + m), ((x0 + x1) / 2, y1 - m)); z1 = z + rise
    S, E, Nn, W = (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0)))
    if w >= d: tiles(*S, r0, r1, z, z1); tiles(*E, r1, r1, z, z1); tiles(*Nn, r1, r0, z, z1); tiles(*W, r0, r0, z, z1)
    else: tiles(*S, r0, r0, z, z1); tiles(*E, r0, r1, z, z1); tiles(*Nn, r1, r1, z, z1); tiles(*W, r1, r0, z, z1)
    for c, r in (((x0, y0), r0), ((x1, y0), r0 if w < d else r1), ((x1, y1), r1), ((x0, y1), r1 if w < d else r0)): ridge([*c, z + .06], [*r, z1 + .06])
    if max(w, d) - 2 * m > .3: ridge([*r0, z1 + .06], [*r1, z1 + .06])

def house(x0, y0, x1, y1, z0, fl, roof='hip', rise=1.5, pl=(.1, .7), S=(), E=(), N=(), W=(), dent=False, moss=.1, sides='SENW', tono=.8):
    """Casa de varias plantas. Los huecos van por lado: (u, z, ancho, alto, tipo), u desde la esquina izquierda vista desde fuera."""
    H = sum(fl); C = dict(S=((x0, y0), (x1, y0)), E=((x1, y0), (x1, y1)), N=((x1, y1), (x0, y1)), W=((x0, y1), (x0, y0))); ops = dict(S=S, E=E, N=N, W=W); z = z0
    for i, h in enumerate(fl):
        for s in sides: wall(*C[s], z, h, [(u, zz - (z - z0), w, hh, t) for u, zz, w, hh, t in ops[s] if z - z0 <= zz < z - z0 + h], pl[min(i, len(pl) - 1)], dirt=.7 if i == 0 else .35, moss=moss if i == 0 else moss * .3, back=.4, tono=tono)
        z += h
        if i < len(fl) - 1:
            for s in sides: a, b = C[s]; course(a, b, z - .11, .2, .2)
    for x, y, a, b in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)): quoins(x, y, a, b, z0, H)
    for s in sides: a, b = C[s]; course(a, b, z - .02, .2, .42); course(a, b, z - .16, .15, .24)
    if dent:
        for s in sides:
            a, b = np.array(C[s][0], float), np.array(C[s][1], float); L = np.linalg.norm(b - a)
            for i in range(int(L / .45)): p = a + (b - a) * ((i + .5) * .45 / L); block(p[0], p[1], z - .3, .16, .34, .15, a=math.atan2(*(b - a)[::-1]))
    solid(x0, y0, z0, x1, y1, z + .15)
    if roof == 'hip': hip(x0 - .12, y0 - .12, x1 + .12, y1 + .12, z + .2, rise); solid((x0 * 3 + x1) / 4, (y0 * 3 + y1) / 4, z, (x0 + 3 * x1) / 4, (y0 + 3 * y1) / 4, z + rise * .6)
    else:
        grid('floor', (x0, y0, z + .1), (1, 0, 0), (0, 1, 0), x1 - x0, y1 - y0, lambda p, u, v: (0, .5, .5, .15), step=.6)
        for s in sides:
            a, b = C[s]; course(a, b, z + .16, .5, .3, l=.9); course(a, b, z + .66, .12, .4, l=1.1, moss=.3)
        for c in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)): block(*c, z + .1, .5, .5, .95, col=True); block(*c, z + 1.05, .58, .58, .1)
        for (ax, ay), (bx, by) in [C[s] for s in sides]: solid(min(ax, bx) - .15, min(ay, by) - .15, z, max(ax, bx) + .15, max(ay, by) + .15, z + .78)
def slabs(x0, y0, x1, y1, z, mask=None, s=.95, mat='floor'):
    y = y0
    while y < y1 - .05:
        d = min(R.uniform(s * .75, s * 1.2), y1 - y); d = y1 - y if y1 - y - d < .35 else d; x = x0
        while x < x1 - .05:
            w = min(R.uniform(s * .7, s * 1.6), x1 - x); w = x1 - x if x1 - x - w < .35 else w; cx, cy = x + w / 2, y + d / 2
            if not mask or mask(cx, cy):
                m = noise.noise(Vector((cx * .25, cy * .25, 3))); dz = R.uniform(-.02, .012); t = R.uniform(-.008, .008)
                c = [(cx + u * (w / 2 - .012), cy + v * (d / 2 - .012), zz) for zz in (z - .12, z) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; c = [(p[0], p[1], p[2] + (dz + t * p[0] % .01 if i > 3 else 0)) for i, p in enumerate(c)]
                hexa(c, .03, mat, (0, .2 + .5 * max(0, m), None, max(0, m * 1.2 - .1)), .008, (0,))
            x += w
        y += d
def steps(x, y, z0, z1, w, run, a, mat='trim', col=True):
    """Escalera que sube desde (x, y) en dirección a."""
    n = max(1, round((z1 - z0) / .19)); h = (z1 - z0) / n
    for i in range(n):
        u = -w / 2
        while u < w / 2 - .05:
            l = min(R.uniform(.9, 1.5), w / 2 - u); l = w / 2 - u if w / 2 - u - l < .4 else l; q = rot(((i + .5) * run / n, u + l / 2), a, (x, y)); block(q[0], q[1], z0 + i * h - .25, run / n + .06, l - .01, h + .25, mat, .03, a, (0, .4, None, R.random() * .3), .01); u += l
        if col: q = rot(((i + .5) * run / n, 0), a, (x, y)); COL.append((q[0], q[1], (z0 + z0 + (i + 1) * h) / 2, run / n, w, (i + 1) * h, a))
def beam(a, b, w, h, mat='wood', col=False):
    a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; s = np.cross([0, 0, 1], d) if abs(d[2]) < .95 else np.array([1., 0, 0]); s /= np.linalg.norm(s); n = np.cross(d, s)
    hexa([p + s * w / 2 * v + n * h / 2 * q for q in (-1, 1) for p, v in ((a, 1), (a, -1), (b, -1), (b, 1))], .015, mat, (R.random() * .3, .3, None, 0), .004, swap=abs(d[0]) > abs(d[1]) and abs(d[2]) < .7)
    if col and abs(d[2]) < .3: c = (a + b) / 2; COL.append((c[0], c[1], c[2], L, w, h, math.atan2(d[1], d[0])))
