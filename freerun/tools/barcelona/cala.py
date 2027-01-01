"""Acantilados, calas, pozas e islotes de la costa: relieve del IGN de 2 m sin alisar + límite roca/agua de la foto aérea (agua_foto.py). Reales: la planta, las alturas y las
escaleras (OpenStreetMap). Estimado: el grano de la roca (hasta 35 cm) y el fondo del mar (sin dato abierto de profundidad; se deja agua suficiente bajo los saltos)."""
import math, json, os, numpy as np, shapely
from shapely.geometry import Polygon, Point, LineString, box
from shapely.ops import unary_union
from scipy import ndimage as ndi
PASO = 1.0; HONDO = 4.2
def _dat():
    f = os.environ.get('VIALS', '').replace('_municipal.json', '_agua.json'); return json.load(open(f)) if f and os.path.exists(f) else None
def orilla(D, AG):
    """Cambia la línea de costa del mapa, que va a grandes trazos, por la que se ve en la foto."""
    d = _dat()
    if not d: return AG
    P = lambda L: unary_union([Polygon([D.plano(*q) for q in p[0]], [[D.plano(*q) for q in r] for r in p[1:]]).buffer(0) for p in L]); b, a = P(d['banda']), P(d['agua'])
    return AG.difference(b).union(a.intersection(D.zona0.buffer(14, join_style='mitre'))).buffer(.05).buffer(-.05)
def afina(D):
    """Donde hay acantilado, el relieve sin suavizar: un corte de 8 m no puede quedar en rampa."""
    if not _dat() or not D.MARX.hay: return
    r = ndi.maximum_filter(D.A, 5)-ndi.minimum_filter(D.A, 5); k = ndi.gaussian_filter((ndi.maximum_filter(r, 5) > 2.0).astype(float), 1.0); D.AS = D.AS*(1-k)+D.A*k
def _malla(D, g):
    x0, z0, x1, z1 = g.bounds; X = np.arange(math.floor(x0)-1, x1+2, PASO); Z = np.arange(math.floor(z0)-1, z1+2, PASO); XX, ZZ = np.meshgrid(X, Z); return X, Z, XX, ZZ
def region(D):
    """Lo que es roca: junto al mar, donde el suelo cae a plomo o es la repisa baja. Fuera quedan la arena, las casas y las calles."""
    M = D.MARX; nada = Polygon()
    if not _dat() or not M.hay: return nada
    tie = D.hz.intersection(M.agua.buffer(70)).difference(M.agua)
    if tie.is_empty: return nada
    X, Z, XX, ZZ = _malla(D, tie); h = D.suelo(XX.ravel(), ZZ.ravel()).reshape(XX.shape); niv = -D.Y0; r = ndi.maximum_filter(h, 5)-ndi.minimum_filter(h, 5)
    d = shapely.distance(M.agua, shapely.points(XX.ravel(), ZZ.ravel())).reshape(XX.shape)
    if not any(e.get('tags', {}).get('natural') == 'cliff' for e in D.E) and ((r > 3.0) & (d < 35)).sum() < 250: return nada      # playa abierta con dunas: no hay roca
    w = ndi.maximum_filter(r > 1.7, 5) | (h < niv+5.0) & (d < 34) | (d < 4); w = ndi.binary_closing(np.pad(w, 4), iterations=3)[4:-4, 4:-4]; F = []
    for j in range(w.shape[0]):
        t = np.flatnonzero(np.diff(np.r_[0, w[j].astype(np.int8), 0])); F += [box(X[0]+(a-.5)*PASO, Z[j]-.5*PASO, X[0]+(b-.5)*PASO, Z[j]+.5*PASO) for a, b in zip(t[::2], t[1::2])]
    via = unary_union([D.xz(LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(4.5) for e in D.E if e['type'] == 'way' and e.get('tags', {}).get('highway') in ('residential', 'secondary', 'tertiary', 'primary', 'unclassified', 'living_street', 'service') and len(e.get('geometry') or []) > 1]+[Point(9e6, 9e6).buffer(1)])
    g = unary_union(F).intersection(tie).difference(M.arena.buffer(.6)).difference(D.OCB.buffer(1.2)).difference(via).buffer(-.7).buffer(.7).simplify(.35); g = unary_union([Polygon(p.exterior, [i for i in p.interiors if Polygon(i).area > 25]) for p in D.piezas(g, 3)]) if not g.is_empty else g
    M = getattr(D, 'MARX', None); ar = M.arena if M is not None and M.hay else None
    if ar is not None and not ar.is_empty and not g.is_empty:      # el escalón del paseo, con la playa por medio, no es un acantilado: ahí va acera
        fuera = ar.buffer(14).difference(M.agua.buffer(16)); n = g.area; g = g.difference(fuera).buffer(-.6).buffer(.6); g = unary_union([q for q in D.piezas(g, 30)]) if not g.is_empty else g; print('paseo que no es roca m2', round(n-g.area))
    print('roca de costa m2', round(g.area)); return g
def corta(h, r):
    """El relieve de 2 m redondea los cortes: donde hay más de 1,6 m de salto en 7 m, se devuelve la pared casi vertical, en el mismo sitio y con la misma altura."""
    for _ in range(2):
        lo, hi = ndi.minimum_filter(h, 7), ndi.maximum_filter(h, 7); lo, hi = ndi.uniform_filter(lo, 3), ndi.uniform_filter(hi, 3); d = np.maximum(hi-lo, .01); t = np.clip((h-lo)/d, 0, 1); h = h+(lo+d*np.clip((t-.5+(r-.5)*.22)*3.0+.5, 0, 1)-h)*np.clip((d-1.6)/1.2, 0, 1)*.8
    return h
def _ruido(x, z, L, s):      # ruido de valor suave, fijo
    u, v = x/L, z/L; i, j = np.floor(u), np.floor(v); f, g = u-i, v-j; f, g = f*f*(3-2*f), g*g*(3-2*g); H = lambda a, b: np.modf(np.abs(np.sin(a*127.1+b*311.7+s*74.7)*43758.5453))[0]
    return (H(i, j)*(1-f)+H(i+1, j)*f)*(1-g)+(H(i, j+1)*(1-f)+H(i+1, j+1)*f)*g
def monta(D, M, RO):
    if RO.is_empty: return
    niv = -D.Y0; AG = M.agua; g = RO.union(RO.buffer(3.4).intersection(AG)).intersection(D.hz); X, Z, XX, ZZ = _malla(D, g); fx, fz = XX.ravel(), ZZ.ravel(); pts = shapely.points(fx, fz); da = shapely.distance(AG, pts); shapely.prepare(AG); en = shapely.contains_xy(AG, fx, fz)
    dt = np.where(en, shapely.distance(AG.boundary, pts), 0.0); dr = shapely.distance(RO.union(AG.buffer(.1)), pts); h = D.suelo(fx, fz); h0 = h; h = corta(h.reshape(XX.shape), _ruido(fx, fz, 4.3, 5).reshape(XX.shape)).ravel(); h = np.where(dr > .2, h0, h); gr = ndi.maximum_filter(h.reshape(XX.shape), 3)-ndi.minimum_filter(h.reshape(XX.shape), 3); gr = gr.ravel(); pend = np.clip(gr/1.6, 0, 1); n4 = 1-2*np.abs(_ruido(fx, fz, 2.3, 9)-.5)
    n1, n2, n3 = _ruido(fx, fz, 3.1, 1)-.5, _ruido(fx, fz, 1.35, 2)-.5, _ruido(fx, fz, 9.0, 3)-.5; rug = np.clip(1.4-dr*2, 0, 1)*np.where(da < 9, 1.0, .45)
    y = h+rug*(n1*.55+n2*.42-(n4 > .80)*np.clip((n4-.80)/.12, 0, 1)*.45)*(.75+.8*pend); ES = .95; cap = (y-niv)/ES+n3*.5; ff = cap-np.floor(cap); y = np.where(pend > .3, y+(np.clip((ff-.5)*3.4+.5, 0, 1)-ff)*ES*.85, y)      # estratos: la pared se lee en capas y da agarres
    y = np.where(en, np.minimum(niv-np.minimum(HONDO, .35+2.6*dt), h), np.maximum(y, niv+.22+.3*(n2+.5))); y = np.where(dr > .2, h-.30, y)
    x_, z_ = fx+np.where(dr > .2, 0, n2*.5+n1*.3), fz+np.where(dr > .2, 0, _ruido(fx, fz, 1.35, 7)*.5-.25); W = len(X); dentro = shapely.distance(g, shapely.points(fx+.5, fz+.5)) < .75
    al = y-niv; dry = np.array([1.0, .93, .82]); roj = np.array([.98, .80, .62]); gris = np.array([.62, .57, .50]); alga = np.array([.40, .44, .24]); k = np.clip(n3+.5+pend*.35, 0, 1)[:, None]; C = dry*(1-k)+roj*k; mj = np.clip((1.25-al)/.8, 0, 1)[:, None]; C = C*(1-mj)+gris*mj; av = (np.clip(1-np.abs(al-.35)/.45, 0, 1)*np.clip(n1+.75, 0, 1))[:, None]*.5; C = C*(1-av)+alga*av; C *= (.74+.46*(n2+.5)-.22*(n4 > .85))[:, None]*np.where(en, .62, 1.0)[:, None]
    P = np.c_[x_, y, z_]; S_ = {}; tr = 0
    for j in range(len(Z)-1):
        for i in range(W-1):
            o = j*W+i
            if dentro[o]: S_.setdefault(D.sec(X[i]+.5, Z[j]+.5), []).append(o)
    for s, L in S_.items():
        ix = {}; V = []; K = []; T = []
        def v(q):
            if q not in ix: ix[q] = len(V); V.append(tuple(float(w) for w in P[q])); K.append(C[q])
            return ix[q]
        for o in L:
            a, b, c, d = o, o+1, o+W, o+W+1
            for t in (((a, c, b), (b, c, d)) if abs(P[a, 1]-P[d, 1]) > abs(P[b, 1]-P[c, 1]) else ((a, d, b), (a, c, d))): T.append(tuple(v(q) for q in t))
        N = np.cross(np.subtract(V[T[0][1]], V[T[0][0]]), np.subtract(V[T[0][2]], V[T[0][0]])); T = T if N[1] > 0 else [(a, c, b) for a, b, c in T]
        for t in T: D.add((s, 'real', 'base', 'roca'), [V[q] for q in t], [(0, 1, 2)], np.clip(np.mean([K[q] for q in t], 0), 0, 1.2))
        D.COL[s]['suelo'].extend(round(w, 3) for t in T for q in t for w in V[q]); tr += len(T)
    D.est['triángulos de acantilado'] += tr; print('acantilado', tr, 'triángulos; alto máx', round(float(al[~en].max()), 1)); escaleras(D, RO)
def tronco(D, a, b, r, col):
    a, b = np.array(a, float), np.array(b, float); d = (b-a)/np.linalg.norm(b-a); s = np.cross(d, (0, 1, 0)); s /= np.linalg.norm(s); t = np.cross(s, d); K = [(math.cos(q), math.sin(q)) for q in np.arange(6)*math.pi/3]
    V = [tuple(float(w) for w in p+(s*c+t*e)*r) for p in (a, b) for c, e in K]; T = [q for i in range(6) for j in [(i+1) % 6] for q in ((i, i+6, j), (j, i+6, j+6))]; n = np.cross(np.subtract(V[T[0][1]], V[T[0][0]]), np.subtract(V[T[0][2]], V[T[0][0]]))
    if np.dot(n, np.subtract(V[T[0][0]], a)) < 0: T = [(x, z, y) for x, y, z in T]
    D.add((D.sec((a[0]+b[0])/2, (a[2]+b[2])/2), 'real', 'detalle', 'madera_v'), V, T, col)
def escaleras(D, RO):
    """Escaleras de madera con baranda de troncos, en el sitio y con la planta de OpenStreetMap; bajan de lo alto a la repisa."""
    for e in D.E:
        t = e.get('tags', {})
        if e['type'] != 'way' or t.get('highway') != 'steps' or len(e.get('geometry') or []) < 2: continue
        l = D.xz(LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']]))
        if not l.intersects(RO.buffer(1)) or l.length < 1.5: continue
        H = [float(D.suelo(*l.interpolate(q).coords[0])) for q in (0, l.length)]; dy = H[1]-H[0]; n = max(2, round(max(abs(dy)/.17, 1))); n = min(n, int(l.length/.24)); pos = lambda q: np.array(l.interpolate(q).coords[0])
        if abs(dy) < .5: continue
        for i in range(n):
            a, b = pos(l.length*i/n), pos(l.length*(i+1)/n); L = math.dist(a, b); u = (b-a)/max(L, .01); c = (a+b)/2; y = H[0]+dy*(i+(1 if dy > 0 else 0))/n; D.caja0('real', 'detalle', 'madera_v', (c[0], y-.05, c[1]), (1.7, .10, L+.05), (float(-u[1]), float(u[0])), (.95,.86,.70), choca=True)
            if i % 5 == 0 or i == n-1:
                for g in (-.88, .88): q = c+np.array([-u[1], u[0]])*g; D.prisma('real', 'detalle', 'madera_v', (q[0], y-1.4, q[1]), .07, .065, 2.45, 7, (1.0,.86,.66), choca=False)
        for g in (-.88, .88):
            for k in range(m := max(1, int(l.length/1.6))):
                a, b = pos(l.length*k/m), pos(l.length*(k+1)/m); u = (b-a)/max(math.dist(a, b), .01); w = np.array([-u[1], u[0]])*g; ya, yb = H[0]+dy*k/m, H[0]+dy*(k+1)/m
                for al in (.95, .5): tronco(D, (a[0]+w[0], ya+al, a[1]+w[1]), (b[0]+w[0], yb+al, b[1]+w[1]), .05, (1.0,.86,.66))
        D.est['escaleras de madera reales'] += 1
