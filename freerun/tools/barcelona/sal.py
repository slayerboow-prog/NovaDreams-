"""Las Salinas de Torrevieja y el pump track de La Siesta.
Reales: planta de la sal, del agua rosa y de las islas del circuito (foto aérea PNOA), alturas de las montañas de sal (relieve del IGN) y trazado de las cintas. Estimado: altura de
las cintas, fondo de la laguna, altura de los lomos y flamencos. Añadido nuestro (huevo de Pascua): la cueva dentro de una montaña de sal, con un barco de sal, la artesanía de aquí."""
import math, os, json, random, numpy as np, shapely
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import unary_union
from scipy import ndimage as ndi
F = lambda x, y: (37.9870-y*.9/111070, -.7105+(x-882)*.9/83400)      # del píxel de la foto de trabajo a grados
CINTAS = ([F(1100, 880), F(1855, 852)], [F(1100, 880), F(884, 598)]); APILA = (F(1519, 858), F(1513, 822), F(1517, 906)); CUEVA = (F(1692, 940), F(1692, 893))
def _dat():
    f = os.environ.get('VIALS', '').replace('_municipal.json', '_sal.json'); return json.load(open(f)) if f and os.path.exists(f) else {}
def afina(D):
    if _dat().get('sal'): r = ndi.maximum_filter(D.A, 5)-ndi.minimum_filter(D.A, 5); k = ndi.gaussian_filter((r > 1.0).astype(float), 1.0); D.AS = D.AS*(1-k)+D.A*k
def _pol(D, n): return unary_union([D.xz(Polygon([D.plano(*q) for q in p[0]], [[D.plano(*q) for q in r] for r in p[1:]])).buffer(0) for p in _dat().get(n, [])]) if _dat().get(n) else Polygon()
def hueco(D):
    zo = D.hz; fu = D.OCB.buffer(.6); D.ROSA = _pol(D, 'rosa').intersection(zo).difference(fu); D.SALR = _pol(D, 'sal').intersection(zo).difference(fu).difference(D.ROSA); D.PUMP = _pol(D, 'pista').intersection(zo).difference(fu)
    g = [q for q in (D.ROSA, D.SALR, D.PUMP) if not q.is_empty]; return unary_union(g) if g else Polygon()
def malla(D, g, alto, color, mat, paso, quita=None, borde=.25):
    x0, z0, x1, z1 = g.bounds; X = np.arange(math.floor(x0)-1, x1+1+paso, paso); Z = np.arange(math.floor(z0)-1, z1+1+paso, paso); XX, ZZ = np.meshgrid(X, Z); f, h = XX.ravel(), ZZ.ravel(); y = alto(f, h); fu = shapely.distance(g, shapely.points(f, h)) > .05; y = np.where(fu, D.suelo(f, h)-borde, y); C = color(f, h, y)
    ok = shapely.distance(g, shapely.points(f+paso/2, h+paso/2)) < paso*.72; W = len(X); S_ = {}; n = 0
    for o in np.flatnonzero(ok):
        j, i = divmod(int(o), W)
        if i < W-1 and j < len(Z)-1 and not (quita and quita(f[o]+paso/2, h[o]+paso/2, y[[o, o+1, o+W, o+W+1]])): S_.setdefault(D.sec(f[o]+paso/2, h[o]+paso/2), []).append(int(o))
    for s, L in S_.items():
        ix, V, K, T = {}, [], [], []
        for o in L:
            q = []
            for p in (o, o+W, o+W+1, o+1):
                if p not in ix: ix[p] = len(V); V.append((float(f[p]), float(y[p]), float(h[p]))); K.append([*map(float, C[p]), 1.0])
                q.append(ix[p])
            T += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        G = D.G[(s, 'real', 'base', mat)]; b = len(G[0])//3; G[0].extend(w for v in V for w in v); G[1].extend(w+b for t in T for w in t); G[2].extend(w for k in K for w in k)
        D.COL[s]['suelo'].extend(round(w, 3) for t in T for p in t for w in V[p]); n += len(T)
    return n
def _ru(x, z, L, s): import cala; return cala._ruido(x, z, L, s)-.5
def monta(D):
    if not D.PUMP.is_empty: pump(D)
    if not D.SALR.is_empty: sal(D)
    if not D.ROSA.is_empty: rosa(D)
    for c in CINTAS: cinta(D, c)
    if D.zona.buffer(-10).contains(D.xz(Point(*D.plano(*APILA[0])))): apiladora(D)
def pump(D):
    """Pump track: asfalto negro con lomos seguidos e islas verdes. Los lomos van a lo largo del borde de cada isla; las curvas se peraltan hacia fuera."""
    isl = [D.xz(Polygon([D.plano(*q) for q in p[0]])).buffer(0) for p in _dat()['islas']]; isl = [p.simplify(.25) for q in isl for p in D.piezas(q, 4)]; U = unary_union(isl); B = [p.exterior for p in isl]; base = float(np.median(D.suelo(*np.array(D.PUMP.exterior.coords).T)))
    def alto(x, z):
        P = shapely.points(x, z); d = np.array([shapely.distance(p, P) for p in isl]); k = d.argmin(0); dm = d.min(0); s = np.zeros(len(x))
        for i, b in enumerate(B): q = k == i; s[q] = shapely.line_locate_point(b, P[q])
        pe = np.array([max(3.0, b.length/max(1, round(b.length/3.3))) for b in B])[k]; lom = .5+.5*np.cos(2*math.pi*s/pe); dt = np.where(dm > 0, 0, shapely.distance(U.boundary, P)); ex = shapely.distance(D.PUMP.exterior, P); lim = np.clip(ex/1.2, 0, 1)
        y = np.where(dm <= 0, .42+.55*(1-np.exp(-dt/1.3)), .10+.78*lom*np.clip(1-abs(dm-1.6)/2.3, 0, 1)**.6+.20*np.clip((dm-2.2)/1.2, 0, 1)); return D.suelo(x, z)*.0+np.maximum(D.suelo(x, z), base-.6)+y*lim+.03
    def col(x, z, y): v = shapely.contains_xy(U, x, z)[:, None]; n = _ru(x, z, 2.1, 4)[:, None]; return np.where(v, np.array([[.38, .55, .12]])*(1+.12*n), np.array([[.19, .19, .20]])*(1+.25*n))
    D.est['m2 de pump track (planta real)'] += round(D.PUMP.area); D.est['triángulos de pump track'] += malla(D, D.PUMP, alto, col, 'pista', .5)
def _tunel(D):
    a, b = (np.array(D.xz(Point(*D.plano(*p))).coords[0]) for p in CUEVA)
    if not (D.zona.buffer(-6).contains(Point(a)) and D.SALR.buffer(6).contains(Point(b))): return None
    L = np.linalg.norm(b-a); u = (b-a)/L; t = np.arange(0, L, .5); h = D.suelo(*(a[:, None]+u[:, None]*t)); i = int(np.argmax(h > h[0]+2.9)); return a, b, u, float(h[0]), float(t[i]), float(D.suelo(*b))
def sal(D):
    tu = _tunel(D); D.TUNEL = tu
    alto = lambda x, z: D.suelo(x, z)+np.where(D.suelo(x, z) > float(D.suelo(x, z).min())+2.5, _ru(x, z, 5.0, 1)*.35+_ru(x, z, 1.9, 2)*.16, _ru(x, z, 3.0, 1)*.05)
    def col(x, z, y): n = _ru(x, z, 7.0, 3)[:, None]; n2 = _ru(x, z, 1.7, 6)[:, None]; r = np.clip(_ru(x, z, 23.0, 8)*2.4, 0, 1)[:, None]*(y < np.median(y)+.6)[:, None]; return np.clip(np.array([[.94, .94, .95]])*(1+.07*n+.05*n2)*(1-r*.35)+np.array([[.90, .62, .58]])*r*.35, .2, 1)
    def quita(x, z, y):
        if tu is None: return False
        a, b, u, y0, t0, hb = tu; q = np.array([x, z])-a; l, w = q@u, abs(q@np.array([-u[1], u[0]])); return w < 1.35 and -.5 < l < t0+1.2 and y.max() < y0+3.4 and y.max() > y0-.3+.0
    D.est['m2 de sal (planta y altura reales)'] += round(D.SALR.area); D.est['triángulos de sal'] += malla(D, D.SALR, alto, col, 'sal', 1.5, quita); D.est['altura de la montaña de sal (dm)'] = round(10*float(max(D.suelo(*np.array(D.SALR.representative_point().coords[0])), *[float(D.suelo(x, z)) for x, z in np.array(unary_union([D.SALR]).minimum_rotated_rectangle.exterior.coords)]))) if False else 0
    if tu: cueva(D, tu)
def cueva(D, tu):
    """Huevo de Pascua (añadido): pasadizo a ras de suelo por la cara sur de la montaña, sala de sal y dentro un barco de sal y un flamenco dorado."""
    a, b, u, y0, t0, hb = tu; L = np.linalg.norm(b-a); v = np.array([-u[1], u[0]]); U = (float(u[0]), float(u[1])); c_ = lambda t, w: a+u*t+v*w; blo = lambda t, w, y, d, col=(.90,.89,.90), ch=True: D.caja0('parkour', 'detalle', 'sal_luz', (float(c_(t, w)[0]), y, float(c_(t, w)[1])), d, U, col, choca=ch); R = 4.2; al = min(4.2, hb-y0-.7); fin = L-R
    l0 = t0-1.0; m = (l0+fin)/2; l = fin-l0
    blo((fin-.5)/2, 0, y0-.10, (fin+1.0, .22, 4.4)); blo(m, 1.45, y0+1.25, (l, 2.7, .4)); blo(m, -1.45, y0+1.25, (l, 2.7, .4)); blo(m, 0, y0+2.62, (l, .3, 3.2)); blo(l0, 0, y0+2.75, (.5, .5, 3.4), (.96,.95,.96))
    blo(L, 0, y0-.10, (2*R, .22, 2*R)); blo(L, 0, y0+al+.1, (2*R+.4, .3, 2*R+.4)); blo(L+R, 0, y0+al/2, (.4, al+.2, 2*R))
    for s in (-1, 1): blo(L, s*R, y0+al/2, (2*R, al+.2, .4)); blo(L-R, s*(R+1.3)/2, y0+al/2, (.4, al+.2, R-1.3))
    blo(L-R, 0, y0+(al+2.5)/2, (.4, al-2.4, 2.8)); rn = random.Random(3)
    for k in range(34):      # cristales: cubos, como cristaliza la sal
        an = rn.uniform(0, 6.28); r = rn.uniform(2.9, 3.8); q = c_(L, 0)+np.array([math.cos(an), math.sin(an)])*r
        if abs((q-a)@v) < 1.4 and (q-a)@u < L-1.5: continue
        t_ = rn.uniform(.18, .62); w = rn.uniform(0, 1.5); D.caja0('parkour', 'detalle', 'sal_luz', (float(q[0]), y0+t_*.4, float(q[1])), (t_, t_, t_), (math.cos(w), math.sin(w)), (.95, .74+.2*rn.random(), .78+.2*rn.random()), choca=t_ > .4)
    D.emite(float(c_(L, 0)[0]), y0+al-.7, float(c_(L, 0)[1]), (1.0, .55, .60), 1.6); D.emite(float(c_(fin, 0)[0]), y0+1.9, float(c_(fin, 0)[1]), (1.0, .62, .55), .8)
    for s in (-1, 1):      # faroles de sal a la entrada y en la sala
        for t in (fin-2.0, L-R+1.0, L+R-.8): q = c_(t, s*(1.05 if t < fin else 3.4)); D.prisma('parkour', 'detalle', 'farol', (float(q[0]), y0+.02, float(q[1])), .14, .09, .34, 6, (1.0,.72,.62))
    blo(L+.6, 0, y0+.45, (2.4, .9, 1.0), (.55,.40,.30)); barco(D, c_(L+.6, 0), y0+.92, u); flamenco(D, c_(L-.3, 2.2), y0, -u, (.80,.55,.12)); D.est['cueva de sal con barco (huevo de Pascua, añadido)'] += 1
def _pz(D, V, T, col, cen, mat='sal', capa='parkour'):
    n = np.cross(np.subtract(V[T[0][1]], V[T[0][0]]), np.subtract(V[T[0][2]], V[T[0][0]])); T = T if np.dot(n, np.subtract(V[T[0][0]], cen)) > 0 else [(a, c, b) for a, b, c in T]; D.add((D.sec(cen[0], cen[2]), capa, 'detalle', mat), [tuple(float(w) for w in v) for v in V], T, col)
def palo(D, a, b, r0, r1, col, mat='sal', capa='parkour', n=6):
    a, b = np.array(a, float), np.array(b, float); t = (b-a)/np.linalg.norm(b-a); s = np.cross(t, (0, 1, 0) if abs(t[1]) < .9 else (1, 0, 0)); s /= np.linalg.norm(s); k = np.cross(s, t); V = [p+(s*math.cos(q)+k*math.sin(q))*r for p, r in ((a, r0), (b, r1)) for q in np.arange(n)*2*math.pi/n]; _pz(D, V, [w for j in range(n) for m in [(j+1) % n] for w in ((j, j+n, m), (m, j+n, m+n))], col, tuple((a+b)/2), mat, capa)
def barco(D, c, y, u, m='sal_viva'):
    """Barco de sal: casco, tres palos, vergas y jarcia, todo blanco de sal. 1,9 m de eslora."""
    v = np.array([-u[1], u[0]]); P = lambda l, h, w: (c[0]+u[0]*l+v[0]*w, y+h, c[1]+u[1]*l+v[1]*w); B = (.97,.97,.98); S_ = []
    for l, w, h0, h1 in ((-.90,.10,.18,.46), (-.60,.19,.06,.38), (0,.24,.02,.33), (.55,.19,.05,.37), (.92,.02,.20,.48)): S_.append([P(l, h1, -w), P(l, h0, -w*.45), P(l, h0, w*.45), P(l, h1, w)])
    for i in range(4):
        for j in range(3): q = [S_[i][j], S_[i+1][j], S_[i+1][j+1], S_[i][j+1]]; _pz(D, q, [(0, 1, 2), (0, 2, 3)], B, P(0, .5, 0) if False else tuple(np.mean([P(-.1, .3, 0), P(.1, .3, 0)], 0)), m)
        q = [S_[i][0], S_[i][3], S_[i+1][3], S_[i+1][0]]; _pz(D, q, [(0, 1, 2), (0, 2, 3)], B, P(0, 0, 0), m)
    for l, h in ((-.50, 1.05), (.02, 1.30), (.48, 1.12)):
        palo(D, P(l, .3, 0), P(l, .3+h, 0), .022, .012, B, m)
        for k in (.38, .62, .84): palo(D, P(l, .3+h*k, -.30*(1.15-k*.6)), P(l, .3+h*k, .30*(1.15-k*.6)), .012, .012, B, m, n=4); q = [P(l+.015, .3+h*k, -.28*(1.15-k*.6)), P(l+.015, .3+h*k, .28*(1.15-k*.6)), P(l+.05, .3+h*(k-.17), .31*(1.15-k*.6)), P(l+.05, .3+h*(k-.17), -.31*(1.15-k*.6))]; [D.add((D.sec(*c), 'parkour', 'detalle', 'sal_viva'), [tuple(map(float, w)) for w in q], t, (.99,.97,.97)) for t in ([(0,1,2),(0,2,3)], [(0,2,1),(0,3,2)])]
        for s in (-1, 1): palo(D, P(l, .3+h*.95, 0), P(l, .36, .2*s), .006, .006, B, m, n=3)
    palo(D, P(.85, .45, 0), P(1.30, .68, 0), .018, .008, B, m)
def flamenco(D, c, y, u, col=(.86,.42,.42), capa='ambiente'):
    v = np.array([-u[1], u[0]]); P = lambda l, h, w=0: (c[0]+u[0]*l+v[0]*w, y+h, c[1]+u[1]*l+v[1]*w); p = lambda a, b, r, s, k=col, n=6: palo(D, a, b, r, s, k, 'pintada', capa, n); pa = tuple(q*.8 for q in col)
    p(P(0, 0, .04), P(-.03, .72, .04), .012, .018, pa, 4); p(P(.10, .30, -.04), P(-.03, .72, -.04), .012, .018, pa, 4); p(P(-.34, .74), P(-.05, .80), .03, .15); p(P(-.05, .80), P(.18, .84), .15, .06)
    K = [(.16,.84), (.28,.93), (.25,1.06), (.16,1.16), (.18,1.28), (.28,1.33)]
    for a, b in zip(K[:-1], K[1:]): p(P(*a), P(*b), .032, .028)
    p(P(.27, 1.33), P(.36, 1.30), .045, .03); p(P(.36, 1.30), P(.40, 1.20), .026, .008, (.05,.05,.05))
def rosa(D):
    """Laguna rosa: agua con alga Dunaliella. Se vadea: el fondo de sal queda a 60 cm."""
    g = D.ROSA; pr = np.array([q.coords[0] for q in [p.representative_point() for p in D.piezas(g, 50)]]); niv = float(np.median(D.suelo(pr[:, 0], pr[:, 1]))); fo = niv-.62; L_ = 32.0
    for h, mat, col, ch in ((niv-.04, 'rosa', (1, 1, 1), False), (fo, 'sal', (.80, .55, .55), True)):
        x0, z0, x1, z1 = g.bounds
        for i in range(math.floor(x0/L_), math.ceil(x1/L_)):
            for j in range(math.floor(z0/L_), math.ceil(z1/L_)):
                for q in D.piezas(g.buffer(.35 if ch else .05).intersection(box(i*L_, j*L_, i*L_+L_, j*L_+L_)), .05):
                    vv, tr = D.tria(q); vs = [(float(a[0]), h, float(a[1])) for a in vv]; s = D.sec(q.centroid.x, q.centroid.y); tr = [t if np.cross(np.subtract(vs[t[1]], vs[t[0]]), np.subtract(vs[t[2]], vs[t[0]]))[1] > 0 else (t[0], t[2], t[1]) for t in tr]; D.add((s, 'real', 'base', mat), vs, tr, col)
                    if ch: D.COL[s]['suelo'].extend(round(float(w), 3) for t in tr for p in t for w in vs[p])
    for p in D.piezas(g, 50):      # orilla con costra de sal
        for r in D.anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                if math.dist(a, b) < .1 or not D.zona.buffer(-1).contains(Point((a+b)/2)): continue
                u = (b-a)/math.dist(a, b); n = np.array([u[1], -u[0]]); c = (a+b)/2; n = n if g.contains(Point(c+n*.1)) else -n; ya, yb = (max(float(D.suelo(*w)), niv)+.02 for w in (a, b)); D.pared('real', 'sal', a, b, fo, ya, yb, n, (.95,.86,.85)); D.COL[D.sec(*c)]['suelo'].extend(round(float(w), 3) for t in (((a[0], fo, a[1]), (b[0], fo, b[1]), (b[0], yb, b[1])), ((a[0], fo, a[1]), (b[0], yb, b[1]), (a[0], ya, a[1]))) for v in t for w in v)
    rn = random.Random(12); ce = D.zona.centroid; G_ = [q for q in D.piezas(g.buffer(-5).intersection(D.zona.buffer(-10)), 300)]; n = 0; sitios = []
    while G_ and n < 400 and len(sitios) < 5:
        n += 1; p = rn.choice(G_); x0, z0, x1, z1 = p.bounds; q = (rn.uniform(x0, x1), rn.uniform(z0, z1))
        if p.contains(Point(q)) and p.exterior.distance(Point(q)) < 14 and all(math.dist(q, w) > 60 for w in sitios): sitios.append(q)
    for s in sitios:
        for k in range(rn.randint(5, 9)): an = rn.uniform(0, 6.28); flamenco(D, np.array(s)+np.array([rn.uniform(-4, 4), rn.uniform(-3, 3)]), fo, np.array([math.cos(an), math.sin(an)]), tuple(w*rn.uniform(.9, 1.08) for w in (.86,.50,.50))); D.est['flamencos (especie real, sitio estimado)'] += 1
    D.est['m2 de laguna rosa real'] += round(g.area)
def cinta(D, P):
    """Cinta transportadora sobre caballetes: un raíl de cientos de metros para correr por encima."""
    l = D.xz(LineString([D.plano(*p) for p in P])).intersection(D.zona.buffer(-4))
    if l.is_empty or l.geom_type != 'LineString' or l.length < 12: return
    a, b = (np.array(q) for q in (l.coords[0], l.coords[-1])); L = math.dist(a, b); u = (b-a)/L; U = (float(u[0]), float(u[1])); v = np.array([-u[1], u[0]]); n = max(1, int(L/8)); y = np.array([float(D.suelo(*(a+u*L*i/n))) for i in range(n+1)]); yt = ndi.uniform_filter1d(y, 9, mode='nearest')+3.2; yt = np.maximum(yt, y+1.0)
    for i in range(n):
        c = a+u*L*(i+.5)/n; h = (yt[i]+yt[i+1])/2; s = D.sec(*c); d = L/n
        D.caja0('real', 'detalle', 'hierro', (float(c[0]), h, float(c[1])), (d+.03, .16, 1.3), U, (.85,.52,.30), choca=True); D.caja0('real', 'detalle', 'pintada', (float(c[0]), h+.10, float(c[1])), (d+.03, .05, .9), U, (.07,.07,.07))
        for g in (-.72, .72): q = c+v*g; D.caja0('real', 'detalle', 'hierro', (float(q[0]), h+.05, float(q[1])), (d+.03, .32, .08), U, (.72,.40,.22))
        q = a+u*L*i/n
        for g in (-.62, .62): w = q+v*g; D.caja0('real', 'detalle', 'hierro', (float(w[0]), (y[i]+yt[i])/2-.2, float(w[1])), (.16, yt[i]-y[i]+.4, .16), U, (.72,.42,.26), choca=True)
        w = q; D.caja0('real', 'detalle', 'hierro', (float(w[0]), (y[i]*.4+yt[i]*.6), float(w[1])), (.10, .10, 1.3), U, (.72,.42,.26))
    D.est['metros de cinta transportadora (trazado real)'] += round(L)
def apiladora(D):
    c, p1, p2 = (np.array(D.xz(Point(*D.plano(*p))).coords[0]) for p in APILA); y = float(D.suelo(*c)); u = (p2-p1)/np.linalg.norm(p2-p1); U = (float(u[0]), float(u[1])); col = (.80,.58,.16)
    for i in (-2.2, 2.2):
        for k in (-2.0, 2.0): q = c+u*i+np.array([-u[1], u[0]])*k; palo(D, (q[0], y, q[1]), (c[0]+u[0]*i*.45, y+9.5, c[1]+u[1]*i*.45), .16, .14, col, 'hierro', 'real', 6); D.choque('real', [(q[0]+a, y+b, q[1]+d) for a in (-.15, .15) for b in (0, 3) for d in (-.15, .15)])
    for p in (p1, p2):
        L = math.dist(c, p); n = max(2, int(L/4))
        for i in range(n): a, b = c+(p-c)*i/n, c+(p-c)*(i+1)/n; m = (a+b)/2; h = y+9.6+1.6*(i+.5)/n; D.caja0('real', 'detalle', 'hierro', (float(m[0]), h, float(m[1])), (L/n+.1, .45, 1.1), U, col, choca=True)
        palo(D, (c[0], y+14.5, c[1]), (p[0], y+11.3, p[1]), .05, .05, col, 'hierro', 'real', 5)
    palo(D, (c[0], y+9.5, c[1]), (c[0], y+14.6, c[1]), .22, .14, col, 'hierro', 'real', 8); D.est['apiladora de sal (sitio y brazos reales, altura estimada)'] += 1
