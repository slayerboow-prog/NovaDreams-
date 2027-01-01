"""Parque de las Naciones de Torrevieja: el tobogán del dragón, los toldos y el lago con el mapa de Europa. Reales: el sitio de cada cosa y el contorno (OpenStreetMap y foto
aérea PNOA). El dragón es un modelo propio hecho mirando las fotos de la web municipal de turismo; su tamaño (6,6 m de alto y 9,5 de largo) y el fondo del lago son estimados."""
import math, os, json, random, numpy as np
from shapely.geometry import Polygon, Point
from shapely.ops import unary_union
DRAGON = (37.98224, -.68980); CABEZA = (.87, -.50)      # centro y hacia dónde mira (este, norte)
TOLDOS = (((37.982500, -.689830), (37.982498, -.689722), (37.982419, -.689722), (37.982418, -.689835), (.10, .22, .62)), ((37.982300, -.689600), (37.982209, -.689561), (37.982172, -.689671), (37.982257, -.689710), (.93, .74, .20)),
    ((37.9798219, -0.6668237), (37.9798402, -0.6667115), (37.9797484, -0.6667115), (37.9797408, -0.6668281), (.24, .38, .50)))      # este, en la plaza de la Marina Española
VER, VER2, MOR, ROJ, AZU, NEG, BLA = (.07,.27,.06), (.17,.38,.09), (.40,.12,.32), (.44,.08,.05), (.06,.17,.36), (.03,.03,.04), (.92,.92,.90)
def _lago(D):
    f = os.environ.get('VIALS', '').replace('_municipal.json', '_lago.json')
    if not f or not os.path.exists(f): return None
    d = json.load(open(f)); P = lambda q: D.xz(Polygon([D.plano(*w) for w in q])).buffer(0); return P(d['lago']).difference(unary_union([P(q) for q in d['islas']])).buffer(0)
def hueco(D):
    g = _lago(D); D.LAGO = g if g is not None else Polygon(); return D.LAGO
def dentro(D, la, lo): return D.zona.buffer(-6).contains(D.xz(Point(*D.plano(la, lo))))
def cerca(D, x, z):      # donde están el dragón y los toldos no crece ningún árbol
    if not hasattr(D, 'CLARO'): D.CLARO = [(D.xz(Point(*D.plano(*DRAGON))).coords[0], 7.5)]+[(D.xz(Point(*D.plano(sum(p[0] for p in t[:4])/4, sum(p[1] for p in t[:4])/4))).coords[0], 5.5) for t in TOLDOS]
    return any(math.dist((x, z), c) < r for c, r in D.CLARO)
def monta(D):
    if not getattr(D, 'LAGO', Polygon()).is_empty: lago(D, D.LAGO)
    if dentro(D, *DRAGON): dragon(D)
    toldos(D)
def lago(D, g):
    rn = random.Random(4); y = min(float(D.suelo(*c)) for p in D.piezas(g, 1) for c in p.exterior.coords[::4]); ag, fo = y-.28, y-.95
    def capa(p, h, mat, col, choca):
        from shapely.geometry import box
        x0, z0, x1, z1 = p.bounds
        for i in range(math.floor(x0/16), math.ceil(x1/16)):
            for j in range(math.floor(z0/16), math.ceil(z1/16)):
                for q in D.piezas(p.intersection(box(i*16, j*16, i*16+16, j*16+16)), .02):
                    vv, tr = D.tria(q); vs = [(float(a[0]), h, float(a[1])) for a in vv]; s = D.sec(q.centroid.x, q.centroid.y); tr = [t if np.cross(np.subtract(vs[t[1]], vs[t[0]]), np.subtract(vs[t[2]], vs[t[0]]))[1] > 0 else (t[0], t[2], t[1]) for t in tr]
                    D.add((s, 'real', 'base', mat), vs, tr, col)
                    if choca: D.COL[s]['suelo'].extend(round(float(w), 3) for t in tr for q_ in t for w in vs[q_])
    capa(g, fo, 'piedra', (.40,.50,.46), True); capa(g, ag, 'aigua', (1,1,1), False)
    for p in D.piezas(g, 1):
        for r in D.anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                L = math.dist(a, b)
                if L < .1: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); c = (a+b)/2; n = n if g.contains(Point(c+n*.05)) else -n; ya, yb = float(D.suelo(*a)), float(D.suelo(*b)); D.pared('real', 'piedra', a, b, fo, ya, yb, n, (.86,.72,.58))
                D.COL[D.sec(*c)]['suelo'].extend(round(float(w), 3) for t in (((a[0], fo, a[1]), (b[0], fo, b[1]), (b[0], yb, b[1])), ((a[0], fo, a[1]), (b[0], yb, b[1]), (a[0], ya, a[1]))) for v in t for w in v)
                if L > 1.2 and rn.random() < .5:
                    import costa; q = a+u*rn.uniform(.3, L-.3); costa.roca(D, float(q[0]), float(q[1]), ag-.25, rn.uniform(.35, .7), rn.uniform(.6, 1.0), rn)
    D.est['m2 de lago real'] += round(g.area)
def _curva(P, n):
    P = np.array(P, float); P = np.vstack([2*P[0]-P[1], P, 2*P[-1]-P[-2]]); O = []
    for i in range(1, len(P)-2):
        for t in np.arange(n)/n: a, b, c, d = P[i-1:i+3]; O.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(O+[P[-2]])
def dragon(D):
    c = np.array(D.xz(Point(*D.plano(*DRAGON))).coords[0]); h = np.array(D.xz(Point(*(np.array(D.plano(*DRAGON))+np.array(CABEZA)))).coords[0])-c; h /= np.linalg.norm(h); l = np.array([-h[1], h[0]]); y0 = float(D.suelo(*c)); s = D.sec(*c); rn = random.Random(8)
    M = lambda f, y, w: (float(c[0]+h[0]*f+l[0]*w), y0+float(y), float(c[1]+h[1]*f+l[1]*w)); hoja = lambda V, T, col: D.add((s, 'real', 'detalle', 'pintada'), V, T, col)
    def cara(q, cen, col):      # polígono plano mirando hacia fuera de cen
        n = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); q = q if np.dot(n, np.subtract(np.mean(q, 0), cen)) > 0 else q[::-1]; hoja(q, [(0, i, i+1) for i in range(1, len(q)-1)], tuple(min(1., float(w)) for w in col))
    def tubo(P, R, col, m=14, n=3, choca=True, ach=1.0):      # P: (avance, alto, lado); anillos perpendiculares a la curva
        K = _curva([(*p, r) for p, r in zip(P, R)], n); T = np.gradient(K[:, :3], axis=0); A = []
        for k, t in zip(K, T):
            t = t/np.linalg.norm(t); w = np.array([0, 0, 1.0]) if abs(t[2]) < .9 else np.array([1.0, 0, 0]); w = w-t*np.dot(w, t); w /= np.linalg.norm(w); v = np.cross(w, t); A.append([k[:3]+max(k[3], .02)*(w*math.cos(a)*ach+v*math.sin(a)) for a in np.arange(m)*2*math.pi/m])
        for i in range(len(A)-1):
            ce = M(*(K[i, :3]+K[i+1, :3])/2)
            for j in range(m): q = [A[i][j], A[i][(j+1) % m], A[i+1][(j+1) % m], A[i+1][j]]; nn = np.mean(q, 0)-(K[i, :3]+K[i+1, :3])/2; cara([M(*w) for w in q], ce, col(nn/np.linalg.norm(nn), i, j) if callable(col) else col)
            if choca: D.choque('real', [M(*w) for w in A[i][::2]+A[i+1][::2]])
        for e, k in ((0, 1), (-1, -2)): cara([M(*w) for w in A[e]], M(*K[k, :3]), col(np.array([0, 1, 0]), 0, 0) if callable(col) else col)
        return K
    def bola(p, r, col, m=10):
        V = lambda a, b: M(p[0]+r[0]*math.cos(b)*math.cos(a), p[1]+r[1]*math.sin(b), p[2]+r[2]*math.cos(b)*math.sin(a))
        for j in range(m//2):
            for i in range(m):
                a, a2, b, b2 = 2*math.pi*i/m, 2*math.pi*(i+1)/m, math.pi*(j/(m//2)-.5), math.pi*((j+1)/(m//2)-.5); q = [V(a, b), V(a2, b), V(a2, b2), V(a, b2)]; q = q[1:] if j == 0 else q[:3] if j == m//2-1 else q
                cara(q, M(*p), col)
    def piel(n, i, j):      # escamas: dos verdes al tresbolillo; la barriga y la garganta, moradas con anillos
        if n[0]*.75-n[1]*.75 > .58 and abs(n[2]) < .62: return tuple(np.array(MOR)*(1.0 if i % 4 else .55))
        t = .5+.5*math.sin(i*1.9)*math.cos((j+(i % 2)*.5)*2.5); return tuple((np.array(VER)*(1-t)+np.array(VER2)*t)*rn.uniform(.80, 1.12))
    LOM = [(-6.0,.14,0), (-4.7,.42,0), (-3.2,1.05,0), (-1.8,1.85,0), (-.5,2.45,0), (.7,3.05,0), (1.35,3.95,0), (1.62,4.85,0), (1.80,5.65,0)]; RAD = [.10, .34, .68, 1.05, 1.30, 1.18, .86, .64, .56]; K = tubo(LOM, RAD, piel, 24, 8, ach=1.05)
    bola((2.0, 6.10, 0), (.72, .62, .66), VER2, 12); D.choque('real', [M(2.0+a, 6.1+b, w) for a in (-.6, .6) for b in (-.5, .5) for w in (-.55, .55)])
    bola((2.72, 6.02, 0), (.78, .34, .74), MOR, 12); bola((2.55, 5.32, 0), (.62, .20, .50), MOR, 12); bola((2.45, 5.66, 0), (.52, .42, .46), NEG, 10); tubo([(2.35,5.48,0), (2.75,5.52,0), (3.05,5.40,0)], [.20, .17, .05], ROJ, 8, 2, False)
    for g in (-1, 1):
        bola((2.36, 6.62, .27*g), (.20, .27, .19), BLA, 10); bola((2.52, 6.62, .27*g), (.09, .15, .09), NEG, 8); tubo([(1.85,6.45,.5*g), (1.80,6.42,1.05*g), (1.78,6.62,1.55*g), (1.78,7.05,1.95*g)], [.24, .21, .15, .03], lambda n, i, j: tuple(np.array(AZU)*(1.15 if i % 2 else .85)), 8, 3)
        for f, w, r, col in ((1.15, .82, .50, piel), (-1.25, .98, .46, lambda n, i, j: tuple(np.array((.22,.14,.33))*(1.0 if (i+j) % 2 else .75)))):      # patas y uñas
            tubo([(f-.15, 2.1, w*g*.85), (f, 1.1, w*g), (f+.05, .28, w*g), (f+.12, 0, w*g)], [r*1.25, r, r*.92, r*1.1], col, 10, 2)
            for k in (-1, 0, 1): bola((f+.62, .10, w*g+k*.24), (.17, .11, .11), BLA, 6)
        A_ = [(.35,3.35,1.02*g), (.75,4.45,1.55*g), (.10,4.15,2.05*g), (-.35,3.55,2.0*g), (-.55,2.95,1.45*g)]      # ala corta, azul por dentro
        for q, col in ((A_, VER), ([(a+.07, b, e) for a, b, e in A_], (.16,.12,.50))):
            for i in range(1, len(q)-1): t = [M(*q[0]), M(*q[i]), M(*q[i+1])]; hoja(t, [(0,1,2)], col); hoja(t, [(0,2,1)], col)
    tob = [k for k in K if -5.7 < k[0] < .55]      # tobogán rojo por el lomo, entre las dos crestas
    N = [np.array([k[0], k[1]+k[3]*.98, 0]) for k in tob]
    for a, b in zip(N[:-1], N[1:]):
        t = (b-a)/np.linalg.norm(b-a); up = np.array([-t[1], t[0], 0]); w = np.array([0, 0, .46]); q = [a-w, a+w, b+w, b-w]; pl = [x+up*.10 for x in q]; cara([M(*x) for x in pl], M(*(np.mean(pl, 0)-up)), ROJ); D.choque('real', [M(*x) for x in q+pl])
    lar = np.r_[0, np.cumsum([np.linalg.norm(b-a) for a, b in zip(N[:-1], N[1:])])]; NN = np.array(N)
    for g in (-1, 1):
        for d in np.arange(.15, lar[-1]-.1, .56):
            p = np.array([np.interp(d, lar, NN[:, i]) for i in range(3)]); e = np.array([np.interp(d+.1, lar, NN[:, i]) for i in range(3)]); t = (e-p)/np.linalg.norm(e-p); up = np.array([-t[1], t[0], 0]); al = .30+.50*d/lar[-1]; an = .33; w = np.array([0, 0, .52*g])
            B = [p+w-t*an-up*.25, p+w+t*an-up*.25, p+w+t*an*1.08+up*al*.55, p+w+t*an*.5+up*al, p+w-t*an*.4+up*al*.96, p+w-t*an+up*al*.5]; C = [x+np.array([0, 0, .13*g]) for x in B]; m = M(*np.mean(B+C, 0)); col = tuple(np.array(ROJ)*rn.uniform(.85, 1.2))
            for q in [B, C]+[[B[i], B[(i+1) % 6], C[(i+1) % 6], C[i]] for i in range(6)]: cara([M(*x) for x in q], m, col)
            D.choque('real', [M(*x) for x in B+C])
    for f, w, r, col in ((-.4, 0, 4.6, (.06,.18,.42)), (-4.6, 1.2, 2.3, (.62,.12,.10)), (2.9, -1.4, 2.4, (.14,.46,.20)), (-3.2, -2.6, 1.9, (.78,.60,.16))):      # suelo de caucho de colores
        q = [M(f+r*math.cos(a), 0, w+r*.8*math.sin(a)) for a in np.arange(20)*math.pi/10]; q = [(x, float(D.suelo(x, z))+.012+.004*(r < 4), z) for x, _, z in q]; cara(q, (c[0], y0-5, c[1]), col)
    D.est['tobogán del dragón (sitio real, medidas estimadas)'] += 1
def toldos(D):
    for *P, col in TOLDOS:
        if not all(dentro(D, *p) for p in P): continue
        Q = [np.array(D.xz(Point(*D.plano(*p))).coords[0]) for p in P]; ys = [float(D.suelo(*q))+(4.4 if i % 2 else 3.3) for i, q in enumerate(Q)]; n = 8; c = np.mean(Q, 0); s = D.sec(*c)
        for q, y in zip(Q, ys): D.prisma('real', 'detalle', 'hierro', (float(q[0]), y-(3.3 if y-ys[0] < .5 else 4.4), float(q[1])), .09, .08, (3.35 if y-ys[0] < .5 else 4.45), 8, (.35,.35,.37), choca=True)
        G = [[(*(Q[0]*(1-u)*(1-v)+Q[1]*u*(1-v)+Q[2]*u*v+Q[3]*(1-u)*v), ys[0]*(1-u)*(1-v)+ys[1]*u*(1-v)+ys[2]*u*v+ys[3]*(1-u)*v) for u in np.arange(n+1)/n] for v in np.arange(n+1)/n]
        def f(i, j): x, z, y = G[i][j]; b = max(abs(i/n-.5), abs(j/n-.5))*2; k = .10*(1-min(abs(i/n-.5), abs(j/n-.5))*2)*b**3; return (float(x+(c[0]-x)*k*1.6), float(y), float(z+(c[1]-z)*k*1.6))
        for i in range(n):
            for j in range(n):
                q = [f(i, j), f(i, j+1), f(i+1, j+1), f(i+1, j)]; D.add((s, 'real', 'detalle', 'pintada'), q, [(0,1,2),(0,2,3)], col); D.add((s, 'real', 'detalle', 'pintada'), q, [(0,2,1),(0,3,2)], tuple(k*.8 for k in col))
        D.est['toldos del parque reales'] += 1
