"""Comparación del puente de entrada al Foro. blender -b --python puentes.py -- <modelos> <cielo.hdr> <salida> <largo> [muestras] [estatua.npz]
Origen: borde oeste de la isla del Foro, a la altura del tablero. x este, y norte. Región = (x - 20, y, z - 4)."""
import sys, os, math, random, time, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import noise, Vector
import geo as G, comun as K, bpy, mecanismos as Q, exteriores as E, aguas as W3
from geo import R, block, wall, house, course, slabs, steps, beam, hexa, solid, grid, tiles, add
from comun import anillo, model, arboles, planta, mata, hiedra, inside, VEG
A = sys.argv[sys.argv.index('--') + 1:]; MOD, SKY, OUT = A[:3]; LEN = float(A[3]); SMP = int(A[4]); K.MOD = MOD; EST = A[5] if len(A) > 5 else OUT + '/../estatua.npz'; CLS = A[6] if len(A) > 6 else OUT + '/../coloso.npz'
bpy.ops.wm.read_factory_settings(use_empty=True)
CX, RI, BED = 20., 20., -6.
pol = lambda r, a: (CX + r * math.cos(a), r * math.sin(a))
def ro(a):
    """Borde exterior del foso: 14 m en todo el anillo; al oeste se abre hasta el largo del puente."""
    d = abs(math.degrees((a - math.pi + math.pi) % math.tau - math.pi)); t = min(1, max(0, (d - 20) / 32)); return RI + 14 + (LEN - 14) * (1 - t * t * (3 - 2 * t))
def polar(mat, f0, f1, z, kf, dr, da, amp=.04, a0=0, a1=math.tau, zf=None):
    na = round((a1 - a0) / da); nr = max(1, round(max(f1(a0 + i * da) - f0(a0 + i * da) for i in range(na)) / dr)); P, N, UV, T, C = [], [], [], [], []
    for i in range(na + 1):
        a = a0 + (a1 - a0) * i / na
        for j in range(nr + 1):
            t = j / nr; r = f0(a) + (f1(a) - f0(a)) * t; x, y = pol(r, a); h = z + (zf(x, y, t) if zf else 0) + amp * noise.noise(Vector((x * .5, y * .5, 2))) * 2; P.append((x, y, h)); UV.append((x / G.SC[mat], y / G.SC[mat])); C.append(kf((x, y, h), t))
    P = np.array(P); w = nr + 1; g = P.reshape(na + 1, w, 3); n = np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)); n *= np.sign(n[..., 2:]); n /= np.linalg.norm(n, axis=2)[..., None] + 1e-9
    for i in range(na):
        for j in range(nr): q = i * w + j; T += [(q, q + 1, q + w + 1), (q, q + w + 1, q + w)]
    add(mat, P, n.reshape(-1, 3), UV, T, C)
gk = lambda p, *_: (0, .5, .5, max(0, .42 + noise.noise(Vector((p[0] * .2, p[1] * .2, 9))) * .7))
# ---------- foso seco, orillas y plaza del Foro
polar('ground', lambda a: RI - .5, lambda a: ro(a) + .5, BED, lambda p, t: (0, .75, .5, max(0, .3 + noise.noise(Vector((p[0] * .15, p[1] * .15, 4))) * .8)), 1.0, math.radians(1.6), .06, zf=lambda x, y, t: .1 * (abs(2 * t - 1) ** 3) + .08)
polar('ground', lambda a: ro(a) + .2, lambda a: 128, -.07, gk, 2.2, math.radians(2.4), .05, zf=lambda x, y, t: 0)
polar('ground', lambda a: .2, lambda a: RI - .2, -.1, gk, 1.6, math.radians(4), .02)
OCO = []   # colisión de los contrafuertes y del canto: se añade tras vaciar la provisional
def orilla(f, sent, n):
    for i in range(n):
        a, b = (math.tau * (i + q) / n for q in (0, 1)); p, q = pol(f(a), a), pol(f(b), b); p, q = (p, q) if sent > 0 else (q, p); m = (np.array(p) + q) / 2; far = math.hypot(m[0] + 10, m[1]) > 75
        wall(p, q, BED - .3, 6.2, (), -1, dirt=.9, moss=.45, mat='rubble'); course(p, q, -.18, .3, .75, l=1.2, moss=.4)
        L = math.dist(p, q); k = max(1, round(L / 7)); an = math.atan2(q[1] - p[1], q[0] - p[0]); OCO.append((m[0] - math.sin(an) * .9, m[1] + math.cos(an) * .9, BED / 2 - .15, L, 2.66, -BED + .3, an))
        if i % 2 == 0 and not far:   # contrafuertes
            an = math.atan2(q[1] - p[1], q[0] - p[0]); nx, ny = math.sin(an), -math.cos(an)
            for h, (s, t) in enumerate(((.0, 1.5), (1.5, 1.15), (3.4, .8))): block(p[0] + nx * .3, p[1] + ny * .3, BED - .3 + s, 1.3 - h * .15, t, (1.55, 1.95, 1.9)[h], 'trim', .04, an, (0, .6, None, .4), .015); OCO.append((p[0] + nx * .3, p[1] + ny * .3, BED - .3 + s + (1.55, 1.95, 1.9)[h] / 2, 1.3 - h * .15, t, (1.55, 1.95, 1.9)[h], an))
orilla(lambda a: RI, 1, 36); orilla(ro, -1, 48)
mus = lambda s, u: (lambda x, y: noise.noise(Vector((x * .2, y * .2, s))) < u)
R0 = lambda x, y: math.hypot(x - CX, y)
slabs(.6, -19.4, 39.4, 19.4, 0, lambda x, y: R0(x, y) < 19.1 and not 5.2 < R0(x, y) < 6.6 and mus(1, .42)(x, y), s=1.15)
slabs(-LEN - 30, -2.9, -LEN - .5, 2.9, 0, lambda x, y: noise.noise(Vector((x * .28, y * .28, 5))) < (.34 if abs(y) < 2 else .05))
for i in range(-15, 16): solid(-LEN - 60, -60, -3, -ro(math.pi) - .1 + 20, 60, 0) if i == 0 else None
G.COL.clear(); G.COL += OCO
# colisión: orilla oeste por franjas que siguen la curva, isla, fondo y orillas lejanas
for i in range(-30, 30):
    y0, y1 = i * 2., i * 2. + 2; ym = (y0 + y1) / 2
    xs = [pol(ro(a), a) for a in np.linspace(math.pi * .5, math.pi * 1.5, 241)]; xb = min((abs(p[1] - ym), p[0]) for p in xs)[1]; solid(-LEN - 90, y0, -7, xb, y1, 0)
    if abs(ym) < 20: h = math.sqrt(400 - ym * ym); solid(CX - h, y0, -7, CX + h, y1, 0)
solid(-LEN - 20, -60, -7, 60, 60, BED + .1); solid(54, -60, -7, 90, 60, 0)
for i in range(17):   # orillas norte y sur de la mitad este
    x0 = CX + i * 2.; h = math.sqrt(max(0, 34 ** 2 - (i * 2. + 1) ** 2)); solid(x0, h, -7, x0 + 2, 60, 0); solid(x0, -60, -7, x0 + 2, -h, 0)
for x0, y0, x1, y1 in ((79, -60, 81, 60), (-8, 55, 81, 57), (-LEN - 47, -57, 81, -55)): solid(x0, y0, -8, x1, y1, 30)   # fin de la zona: el pie de los riscos
# ---------- el puente
W = 4.4; NV = max(4, round(LEN / 3.7)); PS = LEN / NV; PW = 1.05; RAD = (PS - PW) / 2 + .02
def giro_grupo(g, x, dz, ang, ax):
    c, s = math.cos(ang), math.sin(ang)
    for k, m in G.M.items():
        if k.split('.')[0].split('#')[-1] != g[1:]: continue
        for key, o in (('P', 1), ('N', 0)):
            for v in m[key]:
                q = v - np.array([x, 0, -.5], 'f') * o
                if ax == 0: v[:] = np.stack([q[:, 0], q[:, 1] * c - q[:, 2] * s, q[:, 1] * s + q[:, 2] * c], 1) + np.array([x, 0, -.5 + dz], 'f') * o
                else: v[:] = np.stack([q[:, 0] * c + q[:, 2] * s, q[:, 1], -q[:, 0] * s + q[:, 2] * c], 1) + np.array([x, 0, -.5 + dz], 'f') * o
def taj(x, s, y, z0, z1, w, e0, e1):
    c = []
    for z, e in ((z0, e0), (z1, e1)): q = [(x - w, y), (x + w, y), (x + (.08 if e > .1 else w * .6), y + e), (x - (.08 if e > .1 else w * .6), y + e)]; c += [(u, v, z) for u, v in q] if s > 0 else [(u, -v, z) for u, v in (q[3], q[2], q[1], q[0])]
    hexa(c, .03, 'trim', (0, .5, None, .4), .01)
# ---------- trozos: cada vano se parte en dovelas macizas (corazón de cascote) con sus sillares, losas y revoco pegados
TR = []; CORTE = (0, .235, .41, .6, .775, 1)   # cortes a lo largo del vano, en fracción
def prisma(pts, y0, y1, b=.0):
    """Macizo de perfil pts (x, z, en sentido antihorario visto desde el sur) entre y0 e y1, con las caras rotas."""
    n = len(pts); m = np.mean(pts, 0); P, N, UV, T = [], [], [], []
    def cara(q, nn):
        q = np.array(q, float); c = len(P); ce = q.mean(0); k = len(q); 
        for v in list(q) + [ce + np.array(nn) * -.05]: P.append(v); N.append(nn); UV.append(G.boxuv(v, nn, 2.0))
        for i in range(k): T.append((c + i, c + (i + 1) % k, c + k))
    for y, sg in ((y0, -1), (y1, 1)): cara([(x, y, z) for x, z in pts], (0, sg, 0))
    for (x0, z0), (x1, z1) in zip(pts, pts[1:] + pts[:1]):
        d = np.array([z1 - z0, 0, -(x1 - x0)], float); L = np.linalg.norm(d); 
        if L > 1e-6: cara([(x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0)], tuple(d / L))
    add('core', P, N, UV, T, [(0, .55, .4 + .3 * R.random(), 0)] * len(P))
def dovelas(i, x0, x1, rn):
    xm = (x0 + x1) / 2; L = x1 - x0; zi = lambda x: ZP + 1.95 - RAD + math.sqrt(max(0, RAD * RAD - (x - xm) ** 2)) if abs(x - xm) < RAD else ZP
    cy = [rn.uniform(-.45, .45) for _ in CORTE[1:]]; cx = [x0 + L * f + (rn.uniform(-.06, .06) if 0 < f < 1 else 0) for f in CORTE]
    for q in range(5):
        a, b = cx[q], cx[q + 1]; g = .015; xs = [a + g + (b - a - 2 * g) * t / 4 for t in range(5)]; low = [(x, zi(x) + .03) for x in xs]
        if q in (0, 4): e = xm - RAD if q == 0 else xm + RAD; low = [(xs[0], ZP + .02), (e, ZP + .02), (xs[-1], zi(xs[-1]) + .03)] if q == 0 else [(xs[0], zi(xs[0]) + .03), (e, ZP + .02), (xs[-1], ZP + .02)]
        for h, (y0, y1) in enumerate(((-W / 2 + .05, cy[q]), (cy[q] + .02, W / 2 - .05))):
            G.GR = '#%d.%d' % (i, q * 2 + h); pf = low + [(xs[-1], -.13), (xs[0], -.13)]; prisma(pf, y0, y1)
            TR.append(dict(v=i, s=q, k='dovela', c=q * 2 + h, p=[[x, y, z] for x, z in pf + [(xs[-1], 0), (xs[0], 0)] for y in (y0, y1)]))
    G.GR = '#%d' % i; return cx, cy
def partir(i, cx, cy):
    """Reparte lo construido en el vano entre sus trozos: piedra a piedra, y los paños de muro por triángulos."""
    su = {}
    def trozo(p):
        x = p[0] + (.09 * math.sin(p[2] * 9 + p[1]) if len(p) > 2 else 0); q = min(4, max(0, sum(x > c for c in cx[1:5]))); return q * 2 + int(p[1] > cy[q])
    for k in [k for k in G.M if k.endswith('#%d' % i)]:
        m = G.M.pop(k); base = k.split('#')[0]; of = 0
        if base == 'ground': base = 'core'
        if base == 'rubble': continue   # los topes ya los da el corazón de las dovelas
        for P, N, UV, T, K in zip(m['P'], m['N'], m['UV'], m['T'], m['K']):
            T = T - of; of += len(P); ce = P.mean(0)
            if len(P) <= 24 and base == 'trim' and ce[2] > .02:   # pretil: piedras sueltas
                w = P.max(0) - P.min(0)
                if w[2] > .3 and w[0] > .5 and len(su) < 5: su[len(su)] = 10 + len(su); q = 10 + len(su) - 1; TR.append(dict(v=i, s=trozo(ce) // 2, k='suelta', c=q, p=[[x, y, z] for x in (P[:, 0].min(), P[:, 0].max()) for y in (P[:, 1].min(), P[:, 1].max()) for z in (P[:, 2].min(), P[:, 2].max())]))
                else: q = trozo(ce)
                grupos = {q: np.arange(len(T))}
            elif len(P) <= 24: grupos = {trozo(ce): np.arange(len(T))}
            else: tc = P[T].mean(1); qs = np.array([trozo(c) for c in tc]); grupos = {q: np.nonzero(qs == q)[0] for q in set(qs.tolist())}
            for q, ti in grupos.items():
                u, inv = np.unique(T[ti], return_inverse=True); d = G.M.setdefault('%s#%d.%d' % (base, i, q), dict(P=[], N=[], UV=[], T=[], K=[], n=0))
                for a, v in zip(('P', 'N', 'UV', 'K'), (P, N, UV, K)): d[a].append(v[u])
                d['T'].append(inv.reshape(-1, 3).astype('i') + d['n']); d['n'] += len(u)
def pila(x, z1, roto=0):
    b = BED - .4; hw = W / 2 - .1
    for k, (g, h0, h1) in enumerate(((.38, b, b + 1.1), (.16, b + 1.1, b + 1.8), (0, b + 1.8, z1 - .3))):
        w2 = PW / 2 + g; y = hw + g; c = [(x - w2, -y), (x + w2, -y), (x + w2, y), (x - w2, y)]
        if k < 2:
            n = 5
            for i in range(n): yy = -y + (i + .5) * 2 * y / n; block(x, yy, h0, 2 * w2, 2 * y / n - .015, h1 - h0, 'trim', .04, 0, (0, .75, None, .5), .015)
        else:
            z = h0
            while z < h1 - .05:
                hh = min(R.uniform(.42, .56), h1 - z); hh = h1 - z if h1 - z - hh < .25 else hh; n = R.choice((4, 5)); off = R.uniform(-.2, .2)
                for i in range(n): a0, a1 = (-y + 2 * y * q / n + (off if 0 < q < n else 0) for q in (i, i + 1)); block(x, (a0 + a1) / 2, z, 2 * w2 + R.uniform(-.03, .03), a1 - a0 - .015, hh - .012, 'trim', .03, 0, (0, .45, None, .35 * max(0, 1 - (z - b) / 4) + R.random() * .15), .014)
                z += hh
        if k == 2:   # tajamares
            for s in (-1, 1):
                z = b + 1.1
                while z < z1 - .9: hh = R.uniform(.5, .7); e = 1.0; taj(x, s, y, z, z + hh - .012, w2, e, e); z += hh
                taj(x, s, y, z, z + .7, w2, 1, .06)
    for i in range(4): block(x, -hw - .15 + (i + .5) * (2 * hw + .3) / 4, z1 - .3, PW + .34, (2 * hw + .3) / 4 - .015, .3, 'trim', .035, 0, (0, .4, None, .2))
    solid(x - PW / 2, -hw, BED, x + PW / 2, hw, z1)
ZP = -2.45; rnd = random.Random(11)
for i in range(1, NV):   # la pila entera; las que ceden llevan el fuste en dos trozos que vuelcan
    x = -LEN + i * PS; ced = 1 < i < NV - 1 and i % 3 != 1; n0 = len(G.COL); G.GR = '#%d' % (100 + i) if ced else ''; pila(x, ZP); G.GR = ''
    if ced:
        m = G.M.pop('trim#%d' % (100 + i)); of = 0; hz = BED + 1.75
        for P, N, UV, T, KK in zip(m['P'], m['N'], m['UV'], m['T'], m['K']):
            T = T - of; of += len(P); z = P[:, 2].mean(); nm = 'trim' if z < hz else 'trim#%d.%d' % (100 + i, int(z > hz + .95)); d = G.M.setdefault(nm, dict(P=[], N=[], UV=[], T=[], K=[], n=0))
            for a, v in zip(('P', 'N', 'UV', 'K'), (P, N, UV, KK)): d[a].append(v)
            d['T'].append(T + d['n']); d['n'] += len(P)
        for q, (a, b) in enumerate(((hz - .35, hz + .95), (hz + .95, ZP))): TR.append(dict(v=100 + i, s=0, k='pila', c=q, p=[[x + u, y, z] for u in (-PW / 2, PW / 2) for y in (-W / 2 + .1, W / 2 - .1) for z in (a, b)]))
        c = G.COL.pop(); solid(x - PW / 2, -W / 2 + .1, BED, x + PW / 2, W / 2 - .1, BED + 1.4); solid(x - PW / 2, -W / 2 + .1, BED + 1.4, x + PW / 2, W / 2 - .1, ZP); G.COL[-1] = (*G.COL[-1][:7], 100 + i, 0)
HU = []
for i in range(NV):
    G.GR = '#%d' % i; n0 = len(G.COL); x0, x1 = -LEN + i * PS + .012, -LEN + (i + 1) * PS - .012; xm = (x0 + x1) / 2; mal = 0 < i < NV - 1; op = [((x1 - x0) / 2, 0, 2 * RAD, 1.95, 'aTq')]
    wall((x0, -W / 2), (x1, -W / 2), ZP, 2.3, op, -1, dirt=.7, moss=.3, back=W / 2 + .02, mat='wall'); wall((x1, W / 2), (x0, W / 2), ZP, 2.3, op, -1, dirt=.7, moss=.3, back=W / 2 + .02, mat='wall')
    for a, b in (((x0, W / 2), (x0, -W / 2)), ((x1, -W / 2), (x1, W / 2))): wall(a, b, ZP, 2.3, (), -1, dirt=.6, mat='rubble')
    slabs(x0, -W / 2 + .1, x1, W / 2 - .1, 0, (lambda x, y: noise.noise(Vector((x * .9, y * .9, 8))) < .42) if mal else None, s=.85); slabs(x0, -W / 2, x1, W / 2, -.1, s=2.2, mat='ground')
    cx, cy = dovelas(i, x0, x1, rnd) if mal else ([x0, x1], [0]); nc = len(G.COL)
    for q in range(len(cx) - 1): solid(cx[q] - (.02 if q == 0 else 0), -W / 2, -.5, cx[q + 1] + (.02 if q == len(cx) - 2 else 0), W / 2, 0); G.COL[-1] = (*G.COL[-1][:7], i, q)
    for s in (-1, 1):
        y = s * (W / 2 - .05); course((x0, y + s * .06), (x1, y + s * .06), -.24, .22, .42, l=.9, moss=.4); u = x0
        roto = mal and rnd.random() < .5
        while u < x1 - .1:   # pretil con mordiscos
            l = min(rnd.uniform(.6, .95), x1 - u); l = x1 - u if x1 - u - l < .3 else l; f = 1 if not roto else (0 if rnd.random() < .62 else rnd.uniform(.35, .8))
            if f: block(u + l / 2, y, 0, l - .012, .3, .62 * f, 'trim', .03, 0, (0, .35, None, .25), .012)
            if f == 1: block(u + l / 2, y, .62, l - .006, .42, .14, 'trim', .03, 0, (0, .3, None, .4), .01)
            u += l
        if not roto:
            for q in range(len(cx) - 1): solid(cx[q], y - .17, 0, cx[q + 1], y + .17, .76); G.COL[-1] = (*G.COL[-1][:7], i, q)
    dz = 0 if not mal else -[.05, .11, .08, .02][i % 4]; G.GR = ''
    if mal: giro_grupo('#%d' % i, xm, dz, rnd.uniform(-.016, .016), i % 2); partir(i, cx, cy)   # la colisión sigue lisa: un labio de 8 cm frenaba en seco al personaje
    HU.append([round(xm, 2), round(x0, 2)])
# estribos y pilonos de entrada
def pilono(x, y, h, s):
    solid(x - .8, y - .8, -1, x + .8, y + .8, h); solid(x - 1, y - 1, -1, x + 1, y + 1, .5)
    for i, (w, z0, z1) in enumerate(((2.0, -.2, .5), (1.75, .5, .7))): block(x, y, z0, w, w, z1 - z0, 'trim', .05, 0, (0, .6, None, .4))
    z = .7
    while z < h - .45: hh = R.uniform(.42, .55); [block(x + u * .38, y + v * .38, z, .75 + R.uniform(-.02, .02), .75, hh - .012, 'trim', .03, 0, (0, .3, None, .06), .012) for u in (-1, 1) for v in (-1, 1)]; z += hh
    for w, q in ((1.75, .16), (2.05, .18), (1.7, .14)): block(x, y, z, w, w, q, 'trim', .035, 0, (0, .3, None, .25)); z += q
    block(x, y, z, 1.2, 1.2, .5, 'trim', .04, 0, (0, .3, None, .2), top=.72); anillo(x, y, z + .5, .0, .5, .5, 8, (0, .3, None, .1))
for s in (-1, 1): pilono(-LEN - 1.2, s * 3.35, 3.9, s); pilono(1.9, s * 3.35, 2.9, s)   # retirado del borde: por ahí se sale trepando del foso
# ---------- columnas, obelisco y restos
def columna(x, y, z, h, r, cap=True, tumb=None, k=.1):
    n = 32; drums = max(1, round(h / 1.35)); t0 = R.random(); a1 = R.random() * 6
    for d in range(drums):
        za, zb = z + h * d / drums, z + h * (d + 1) / drums - .015; ra, rb = (r * (1 - .14 * q / drums) for q in (d, d + 1)); P, N, UV = [], [], []; off = R.random() * 5; tw = R.uniform(-.03, .03); sx, sy = R.uniform(-.012, .012), R.uniform(-.012, .012); tr = R.random()
        for zz, rr, nz in ((za, ra - .025, -.7), (za + .03, ra, 0), (zb - .03, rb, 0), (zb, rb - .025, .7)):
            for i in range(n + 1): a = math.tau * i / n + tw; f = 1 - .075 * (i % 2); P.append((x + sx + math.cos(a) * rr * f, y + sy + math.sin(a) * rr * f, zz)); N.append((math.cos(a), math.sin(a), nz)); UV.append((off + a * r / 1.7, -zz / 1.7))
        N = np.array(N); N /= np.linalg.norm(N, axis=1)[:, None]; T = [t for j in range(3) for i in range(n) for q in [j * (n + 1) + i] for t in ((q, q + 1, q + n + 2), (q, q + n + 2, q + n + 1))]; c = len(P)
        P.append((x, y, zb)); UV.append((off, off)); N = np.concatenate([N, [[0, 0, 1]] * (n + 2)]); P += [(*p[:2], zb) for p in P[3 * (n + 1):4 * (n + 1)]]; UV += [(off + p[0] / 1.7, off + p[1] / 1.7) for p in P[c + 1:]]; T += [(c, c + 1 + i, c + 2 + i) for i in range(n)]
        P = np.array(P)
        if tumb: P = tumb(P); N = tumb(N, 0)
        add('trim', P, N, UV, T, [(0, .3 + (.3 if d == 0 else 0), tr, k * (2 if d == 0 else .6))] * len(P))
    if not tumb:
        block(x, y, z - .32, r * 2.7, r * 2.7, .2, 'trim', .03, 0, (0, .5, None, .3)); anillo(x, y, z - .12, 0, r * 1.22, .12, 12)
        if cap: q = z + h; anillo(x, y, q, 0, r * 1.05, .1, 12); block(x, y, q + .1, r * 1.8, r * 1.8, .3, 'trim', .04, 0, (0, .3, None, .1), top=1.35); block(x, y, q + .4, r * 2.6, r * 2.6, .16, 'trim', .03, 0, (0, .3, None, .2))
        if G.GR: solid(x - r, y - r, 0, x + r, y + r, z + h)
        else: G.cono(x, y, z - .4, z + h, r, r * .88)
        G.cono(x, y, z - .32, z, r * 1.75, r * 1.25)
def tumbada(x, y, z, an, l, r):
    c, s = math.cos(an), math.sin(an); m = np.array([[0, -s, c], [0, c, s], [-1, 0, 0]], float); columna(0, 0, 0, l, r, tumb=lambda P, o=1: np.asarray(P) @ m.T + np.array([x, y, z + r * .93]) * o); u = np.array([c, s])
    G.macizo([(x + c * q - s * f * math.cos(a), y + s * q + c * f * math.cos(a), z + r * .93 + f * math.sin(a)) for q, f in ((0, r), (l, r * .87)) for a in (math.tau * (i + .5) / 10 for i in range(10))]); G.CIR += [(x + c * q, y + s * q, r) for q in np.arange(0, l + .1, r)]
COLS = []
def cae(v, x, y, z, h, r, d, modo):
    """Columna que se derrumba: la basa queda en su sitio y cada tambor, y el capitel, son un trozo aparte."""
    G.GR = '#%d' % v; columna(x, y, z, h, r); G.GR = ''; n = max(1, round(h / 1.35)); m = G.M.pop('trim#%d' % v); of = 0; G.COL[-1] = (*G.COL[-1][:7], v, 0)
    for P, N, UV, T, KK in zip(m['P'], m['N'], m['UV'], m['T'], m['K']):
        T = T - of; of += len(P); zc = (P[:, 2].min() + P[:, 2].max()) / 2; q = -1 if zc < z else n if zc > z + h - .02 else int((zc - z) / h * n); e = G.M.setdefault('trim' if q < 0 else 'trim#%d.%d' % (v, q), dict(P=[], N=[], UV=[], T=[], K=[], n=0))
        for a, b in zip(('P', 'N', 'UV', 'K'), (P, N, UV, KK)): e[a].append(b)
        e['T'].append(T + e['n']); e['n'] += len(P)
    for q in range(n + 1):
        za, zb = (z + h * q / n, z + h * (q + 1) / n - .015) if q < n else (z + h, z + h + .56); ra = r * (1 - .14 * q / n) if q < n else r * 1.15; G.GR = '#%d.%d' % (v, q); m = 20
        for zz, sg in ((za, -1), (zb, 1)):
            if q == n and sg > 0: continue
            rr = ra * .955; c = [(x, y, zz + sg * .002)] + [(x + rr * math.cos(math.tau * i / m), y + rr * math.sin(math.tau * i / m), zz) for i in range(m)]
            add('core', c, [(0, 0, sg)] * (m + 1), [(p[0] / 2, p[1] / 2) for p in c], [(0, i + 1, (i + 1) % m + 1) for i in range(m)], [(0, .15 if i == 0 else .75, .5, 0) for i in range(m + 1)])
        TR.append(dict(v=v, s=0, k='tambor' if q < n else 'capitel', c=q, p=[[x + ra * math.cos(math.tau * (i + .5) / 14), y + ra * math.sin(math.tau * (i + .5) / 14), zz] for i in range(14) for zz in (za, zb)]))
    G.GR = ''; COLS.append(dict(v=v, pie=[x, z, -y], dir=[d[0], 0, -d[1]], h=h, r=r, modo=modo))
# la gran columna del sur cruza el foso al caer; la otra se parte en la plaza
cae(200, CX, -18.1, .45, 17, .95, (0, -1), 'puente'); cae(201, 29.5, -8.6, .4, 6.6, .56, (-1, 0), 'rota')
solid(CX - 14, -62, -7, CX + 16, -34.1, 0); solid(CX - 1.5, -19.6, 0, CX + 1.5, -16.6, .3)
G.GR = '#290'; block(CX, -13.2, 0, 1.7, 1.7, .14, 'floor', .04, 0, (0, .1, .9, 0)); G.GR = ''   # losa que hace de palanca
CO = []
for i in range(18):
    a = math.tau * (i + .5) / 18
    if abs(math.cos(a)) > .965 or abs(math.sin(a)) > .97: continue
    x, y = pol(16.9, a); h = [6.2, 6.2, 6.2, 3.1, 6.2, 6.2, 1.5, 6.2, 6.2, 4.4, 6.2, 6.2, 6.2, 2.2, 6.2, 6.2, 6.2, 5.0][i]; columna(x, y, .32, h, .52, h > 6); CO.append((i, a, h > 6))
for (i, a, e), (j, b, f) in zip(CO, CO[1:]):   # entablamento donde aún aguanta
    if e and f and j == i + 1:
        p, q = pol(16.9, a), pol(16.9, b); course(p, q, 7.08, .5, .85, l=1.7, moss=.15); course(p, q, 7.58, .34, .72, l=1.2, moss=.1); course(p, q, 7.92, .2, 1.15, l=1.1, moss=.4)
        L = math.dist(p, q); u = (np.array(q) - p) / L; [block(*(np.array(p) + u * (.25 + .5 * k)), 7.7, .22, 1.0, .2, 'trim', .02, math.atan2(u[1], u[0])) for k in range(int(L / .5))]
for r1, z, h, n in ((6.6, -.05, .32, 30), (5.9, .27, .3, 26), (5.2, .57, .3, 22)): anillo(CX, 0, z, r1 - 1.3, r1, h, n, (0, .45, None, .3))
polar('floor', lambda a: .1, lambda a: 4.2, .86, lambda p, t: (0, .5, .5, .25), .7, math.radians(12)); G.cono(CX, 0, 0, .86, 6.8, 5.05, 24)
z = .86
for w, h, t in ((4.6, .5, 1), (4.2, .3, .93), (3.7, 1.8, 1), (4.1, .22, 1), (4.3, .2, 1)): n = 3; [block(CX + (i - 1) * w / n, (j - 1) * w / n, z, w / n - .012, w / n - .012, h, 'trim', .035, 0, (0, .35, None, .15)) for i in range(n) for j in range(n) if (i, j) != (1, 1)]; z += h
zz = z; HO = 15.5
while zz < z + HO - .1:
    hh = min(R.uniform(.85, 1.15), z + HO - zz); s0, s1 = (2.5 - 1.0 * (q - z) / HO for q in (zz, zz + hh)); m = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; hexa([(CX + u * s / 2, v * s / 2, q) for s, q in ((s0, zz), (s1, zz + hh - .014)) for u, v in m], .035, 'trim', (0, .2 + .2 * R.random(), None, .04), .012)
    if int((zz - z) / 1.0) % 2 == 0 and zz > z + 1:   # relieve de los Ancestrales
        for u, v, an in ((-1, 0, math.pi / 2), (0, -1, 0), (0, 1, 0)):
            sm = (s0 + s1) / 2; f = sm / 2 + .02; [block(CX + u * f + (0 if u else d), v * f + (d if u else 0), zz + .14 + abs(d) * .5, .16, .09, hh * .55, 'trim', .015, an, (0, .75, .75, 0)) for d in (-.42, -.14, .14, .42)]
    zz += hh
hexa([(CX + u * .95, v * .95, zz) for u, v in m] + [(CX + u * .95, v * .95, zz + .35) for u, v in m], .03, 'trim'); hexa([(CX + u * .72, v * .72, zz + .35) for u, v in m] + [(CX + u * .05, v * .05, zz + 2.2) for u, v in m], .02, 'trim', (0, .1, .9, 0)); solid(CX - 2, -2, 0, CX + 2, 2, 20)
tumbada(6.5, 8.5, 0, .5, 4.2, .5); tumbada(-LEN - 9, 6.6, 0, .12, 4.8, .55); tumbada(-LEN * .55, 9, BED - .1, .7, 4, .5)
for x, y in ((-LEN - 7, -5.2), (-LEN - 13, -5.2), (-LEN - 19, -5.2), (-LEN - 13, 5.2), (-LEN - 19, 5.2), (-LEN - 25, 5.2)): columna(x, y, .32, R.choice((1.3, 4.6, 5.4, 2.4)), .55, False)
for x, y, z, s in [(-LEN - 5, 7.8, 0, 1), (-LEN - 11, -7.5, 0, 1.1), (4.5, -9.5, 0, .9), (9.5, 11.5, 0, 1), (-LEN * .3, -4.2, BED, 1.2), (-LEN * .7, 5, BED, 1), (-LEN * .5, -6.5, BED, 1.3), (-3, 6, BED, 1)]: block(x, y, z - .05, 1.3 * s, .85 * s, .66 * s, 'trim', .05, R.random() * 3, (0, .5, None, .4), .05, col=True); block(x + 1.2, y + .5, z - .05, .7 * s, .55 * s, .42 * s, 'trim', .05, R.random() * 3, (0, .5, None, .4), .05, col=True)
# los 16 obeliscos: camino de precisión en zigzag por el suroeste de la plaza
OBE = []
for i in range(16):
    a = 3.34 + i * .0705; r = 14.7 if i % 2 else 12.3; x, y = CX + r * math.sin(a), r * math.cos(a); h = [1.0, 1.3, 1.7, 2.1, 2.5, 2.2, 1.8, 1.4, 1.7, 2.1, 2.5, 2.8, 2.4, 2.0, 1.6, 1.2][i]; an = -a
    block(x, y, -.05, 1.12, 1.12, .3, 'trim', .035, an, (0, .5, None, .35)); z = .25
    while z < h - .3: hh = h - .22 - z if h - .22 - z < .8 else .55; w = .92 - .16 * z / 2.6; block(x, y, z, w, w, hh - .01, 'trim', .03, an, (0, .3, None, .12), .008); z += hh
    block(x, y, h - .22, .98, .98, .22, 'trim', .035, an, (0, .25, None if i % 5 else .95, .15)); G.COL.append((x, y, h / 2, .92, .92, h, an)); OBE.append([round(x, 2), round(y, 2), h])
# ---------- mecanismos: el peso, el tiempo y la pasarela que emerge
Q.camara(17, 9.4, 23, 15, 5.4, dict(S=[(3, 1.9, 2.9)])); Q.losa(300, 20, 9.65, 2.14, 2.95, 0); Q.placa(301, 25.5, 7.5, 1.9, 'placa')
Q.estatua(302, 31.4, 7.5, EST); Q.sillar(303, 25.5, 12.6); Q.palanca(304, 20, 13.2, -math.pi / 2)
Q.camara(29.6, -2.9, 35.2, 2.9, 5.4, dict(W=[(2.9, 1.9, 2.9)], E=[(2.9, 1.9, 2.9)])); Q.losa(310, 29.85, 0, 2.14, 2.95, math.pi / 2)
Q.losa(312, 34.95, 0, 2.14, 2.95, math.pi / 2); Q.pasarela(320, 40.0, 54.0, 6, BED); W3.todo(EST)
for f, a in ((RI + 1.05, math.radians(212)), (RI + 1.05, math.radians(330)), (RI + 12.9, math.radians(60)), (RI + 1.05, math.radians(167.5)), (RI + 1.05, math.radians(192.5)), (RI + LEN - 1.1, math.radians(174.6)), (RI + LEN - 1.1, math.radians(185.4))): Q.escala(CX, 0, f, a, BED, 1)
Q.escala(CX, 0, ro(math.radians(162)) - 1.05, math.radians(162), BED, 1)
E.todo(columna, tumbada, CLS)
# ---------- la ciudad al otro lado: cada casa, distinta
house(58, -17, 66, -9.5, 0, [3.6, 3.1], 'hip', 1.7, (.35, 1.1), tono=.4, dent=True, W=[(1.6, 1.1, .9, 1.3, 'wa'), (3.8, .1, 1.35, 2.5, 'dba'), (6, 1.1, .9, 1.3, 'wa'), (1.6, 4.6, .85, 1.35, 'ws'), (3.8, 4.6, .85, 1.35, 'ws'), (6, 4.6, .85, 1.35, 'ws')], N=[(2, 4.6, .85, 1.35, 'ws'), (5.5, 4.6, .85, 1.35, 'ws')])
house(59, 6, 67, 13, 0, [3.8, 3.2, 3.0], 'hip', 1.5, (-.1, .3, 1.1), tono=.6, dent=True, W=[(1.4, .1, 1.5, 2.8, 'aT'), (3.5, .1, 1.5, 2.8, 'aT'), (5.6, .1, 1.5, 2.8, 'aT'), (1.4, 4.9, .95, 1.6, 'wa'), (3.5, 4.9, .95, 1.6, 'wa'), (5.6, 4.9, .95, 1.6, 'wa'), (2, 8.1, .8, 1.3, 'ws'), (5, 8.1, .8, 1.3, 'ws')])
house(57, 16, 64, 23, 0, [3.6], 'flat', pl=(.8,), tono=.15, W=[(2, 1.1, .9, 1.4, 'ws'), (5, .1, 1.2, 2.4, 'da')]); house(57, -29, 65, -20, 0, [3.4, 2.9], 'flat', pl=(.3, 1), tono=.6, W=[(2, 4.3, .85, 1.3, 'ws'), (4.5, 4.3, .85, 1.3, 'ws'), (6.8, .1, 1.2, 2.3, 'dn')])
house(70, -5, 75, 0, 0, [6.5, 5.5, 4.5], 'hip', 2.1, (-.2, -.1, 0), dent=True, W=[(2.5, 2.8, .8, 1.6, 'wa'), (2.5, 8.2, .8, 1.6, 'wa'), (1.4, 12.5, 1.1, 2.6, 'aT'), (3.6, 12.5, 1.1, 2.6, 'aT')]); house(68, 24, 76, 31, 0, [3.6, 3, 2.7], 'hip', 1.6, (.2, 1, 1.1), tono=.15, W=[(2, 4.6, .9, 1.4, 'wa'), (5, 4.6, .9, 1.4, 'wa'), (3.5, 7.5, .8, 1.3, 'ws')])
house(69, -27, 77, -19, 0, [3.5, 3.1], 'hip', 1.7, (.5, 1.1), tono=.4, W=[(2, 4.6, .85, 1.3, 'ws'), (5.5, 4.6, .85, 1.3, 'ws')])
print('obra', round(time.time() - K.t0, 1), flush=True)
cu, ang = [], 0
EX = CX - (LEN + 24) / 2 + 6; AX, AY = 62 + (LEN + 24) / 2, 74
while ang < math.tau - .1: x, y = EX + AX * math.cos(ang), AY * math.sin(ang); k = R.uniform(.9, 1.15); (cu.append if x > 2 or (y < 0 and x > -34) else id)((x, y, R.uniform(-3, -1), (2.3 * k, 1.8, R.uniform(1.25, 2.1)), ang + math.pi / 2 + R.uniform(-.15, .15) + math.pi)); ang += 19.5 * k / math.hypot(AX * math.sin(ang), AY * math.cos(ang))
E.riscos(cu); model('mountainside', '', .03, cu, 'm_cliff')
fz = [(-LEN * .25, 3.9, BED, .8, 1), (-LEN * .62, -4.6, BED, .9, 2), (-LEN - 5.5, -8, -.1, .8, 1.5), (6, -16.5, -.1, .55, 3), (-LEN - 16, 9.5, -.1, 1.2, .4), (-2.5, -7, BED, .7, 2.6), (-LEN + 2, 8, BED, 1.0, .8)] + [(pol((RI + ro(a)) / 2 + R.uniform(-3, 3), a) + (BED, R.uniform(.5, 1.2), R.random() * 6)) for a in np.linspace(1.9, 4.4, 9)]
model('namaqualand_boulder_03', '', .06, fz, 'm_boulder')
TREE = [(-LEN - 7, 10.5, 0, 1.6, .4), (-LEN - 9, -11, 0, 1.7, 2.2), (-LEN - 21, -10, 0, 1.8, 1), (-LEN - 23, 11, 0, 1.7, 3.2), (-LEN - 4, 21, 0, 1.7, 5), (-LEN - 3, -22, 0, 1.6, .8), (7.5, 13.2, 0, 1.3, 4), (8.4, -11.4, 0, 1.2, 2), (55.6, 9.6, 0, 1.6, 1), (55.5, -19, 0, 1.5, .3), (54.5, 14.6, 0, 1.4, 2.6), (62, 34, 0, 1.8, 1.2), (60, -36, 0, 1.7, 3), (30, 46, 0, 1.8, 0), (2, 48, 0, 1.7, 2), (20, -48, 0, 1.7, 5), (-14, -50 - LEN * .1, 0, 1.7, 1), (44, 44, 0, 1.8, 3)]
TREE += [(x, y, E.Z0 if y > E.edge(x) else 0, s, a) for x, y, s, a in E.ARB]
arboles(TREE, .07, lambda x, y: -LEN - 12 < x < 12 and abs(y) < 14 or E.via(x, y) < 14 and x > -140)
for _ in range(150):
    a = R.random() * math.tau; r = R.uniform(RI + 1.5, ro(a) - 1.5); x, y = pol(r, a)
    if abs(y) > 3.4 and not inside(x, y): mata(x, y, BED + (.9 * abs(2 * (r - RI) / (ro(a) - RI) - 1) ** 3) - .1, R.uniform(.6, 1.5), n=3)
for _ in range(170):
    a = R.random() * math.tau; x, y = pol(ro(a) + R.uniform(.9, 16), a)
    if x < -LEN + 2 and abs(y) < 3.4 or x > 53 and R.random() < .5: continue
    mata(x, y, 0, R.uniform(.6, 1.6), n=4 if x < 5 else 3)
for _ in range(26):
    a = R.random() * math.tau; x, y = pol(R.uniform(14, 19), a)
    if x < 5 and abs(y) < 4: continue
    mata(x, y, 0, R.uniform(.45, 1.0), n=3)
hiedra((58, 6, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(1.2, 3.4, 1.1, 60), (3.2, 3.6, .8, 40), (6.3, 4.9, .8, 36), (9.4, 3.2, 1.0, 50)]); hiedra((69.48, 6, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(1.4, 3.6, 1.2, 60), (4.2, 3.8, 1.0, 50)]); hiedra((65.48, .1, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(4.2, 3.0, .8, 40)]); hiedra((33.98, 10.6, 0), (0, -1, 0), (0, 0, 1), (-1, 0, 0), [(.3, 3.4, .8, 40), (6, 3.6, .7, 36)])
cnt = 0
for _ in range(17000):
    if R.random() < .5: x, y = R.uniform(-LEN - 24, -LEN - .6), R.gauss(0, 7)
    elif R.random() < .6: a, r = R.random() * math.tau, RI * math.sqrt(R.random()) * .97; x, y = pol(r, a)
    else: a = R.uniform(1.7, 4.6); x, y = pol(R.uniform(RI + 1, ro(a) - 1), a)
    fo = RI < R0(x, y) < ro(math.atan2(y, x - CX)); isla = R0(x, y) <= RI
    if fo and abs(y) < 3: continue
    if isla and R0(x, y) < 6.7: continue
    m = noise.noise(Vector((x * .2, y * .2, 1 if isla else 5))); w = (.9 if m > .3 else .1) if isla or abs(y) < 2.9 else .8
    if R.random() > w: continue
    planta(x, y, (BED - .05 if fo else -.03), R.uniform(.14, .34) * (1.5 if m > .3 or fo else 1), R.choice((8, 14, 9, 9)), 2, None, None, .25); cnt += 1
for i in range(NV):   # matojos en las grietas del puente
    for _ in range(5): planta(-LEN + (i + R.random()) * PS, R.choice((-1, 1)) * R.uniform(1.5, 1.95), -.06, R.uniform(.12, .26), R.choice((8, 9)), 2) if i in (0, NV - 1) else None
for i in range(0, 36):   # hiedra en las orillas
    for f, s in ((lambda a: RI, 1), (ro, -1)):
        a, b = math.tau * i / 36, math.tau * (i + 1) / 36
        if not 1.5 < a < 4.8 or R.random() < .45: continue
        p, q = pol(f(a), a), pol(f(b), b); p, q = (p, q) if s > 0 else (q, p); d = np.array(q) - p; L = np.linalg.norm(d); d /= L; hiedra((*p, BED), (*d, 0), (0, 0, 1), (d[1], -d[0], 0), [(R.uniform(.5, L), 5.2, R.uniform(.8, 1.4), 40)])
for i in range(1, NV): 
    if i % 3 == 1: x = -LEN + i * PS; hiedra((x - PW / 2, -W / 2, BED), (1, 0, 0), (0, 0, 1), (0, -1, 0), [(PW / 2, 1.0, .5, 24)])
E.verde()
print('vegetación', K.vn // 2, 'hierba', cnt, round(time.time() - K.t0, 1), flush=True)
K.hornear(SKY, OUT, SMP, TREE, -999, dict(mec=[dict(m, **{q: [round(float(m[q][0]), 3), round(float(m[q][2]), 3), round(-float(m[q][1]), 3)] for q in ('p', 'eje', 'dir') if q in m}) for m in Q.MEC], seco=1, rampas=[[E.ESC, -2.9, -12.1, E.Z0, 6]], pilares=E.PIL, cauces=[dict(c, a=[c['a'][0], c['a'][2], -c['a'][1]], b=[c['b'][0], c['b'][2], -c['b'][1]]) for c in W3.CAU], marcas=[[x, z, -y, a] for x, y, z, a in W3.LUZ], obeliscos=OBE, largo=LEN, vanos=HU, columnas=COLS, trozos=[dict(t, s=int(t['s']), c=int(t['c']), p=[[round(float(a), 3), round(float(c), 3), round(-float(b), 3)] for a, b, c in t['p']]) for t in TR]))
