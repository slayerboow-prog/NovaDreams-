"""Puentes de calle, carretera y paseo (OpenStreetMap, bridge=yes). El relieve oficial trae muchos puentes como si fueran tierra: aquí se excava el paso
de la vía que va por debajo y se pone el tablero, con su canto, su pretil, su barandilla y sus pilas. También se asienta la calzada que va en terraplén.
Reales: la traza, el ancho por carriles y lo que cruza por debajo. Estimados: el canto, el pretil y las pilas."""
import os, math, collections, numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import linemerge, unary_union
from scipy.spatial import cKDTree
ACTIVO = os.environ.get('CARACTER') == 'costa'; L = []; IDS = {}
COCHE = {'motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'residential', 'unclassified', 'living_street', 'service', 'motorway_link', 'trunk_link', 'primary_link', 'secondary_link', 'tertiary_link'}
PIE = {'footway', 'path', 'cycleway', 'pedestrian', 'track', 'steps'}
def _ancho(t):
    h = t['highway']
    try: n = int(float(t.get('lanes', 1 if t.get('oneway') == 'yes' else 2)))
    except ValueError: n = 2
    return max(n*3.3+(2.0 if h in COCHE else 0), 7.0 if h in ('motorway', 'trunk') else 4.5) if h in COCHE else 3.0
def _malla(D, x, z):
    """Casilla del relieve de un punto del juego, en decimales."""
    n = -z; e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; return (D.tp[4]-(no/D.KY+D.CLA))/D.sc[1]-.5, (e/D.KX+D.CLO-D.tp[3])/D.sc[0]-.5
def _alt(D, P):
    v, u = _malla(D, P[:, 0], P[:, 1]); i = np.clip(np.floor(v).astype(int), 0, D.A.shape[0]-2); j = np.clip(np.floor(u).astype(int), 0, D.A.shape[1]-2); f, g = np.clip(v-i, 0, 1), np.clip(u-j, 0, 1); S = D.AS
    return S[i, j]*(1-f)*(1-g)+S[i+1, j]*f*(1-g)+S[i, j+1]*(1-f)*g+S[i+1, j+1]*f*g
def _pts(l, paso):
    T = np.linspace(0, l.length, max(2, int(l.length/paso)+1)); return T, np.array([l.interpolate(t).coords[0] for t in T])
def _asienta(D, P, H, w):
    """Lleva el relieve a la altura H del punto del eje más cercano, en w metros a cada lado."""
    if not len(P): return
    v, u = _malla(D, P[:, 0], P[:, 1]); r = int(w/2)+2; i0, i1 = int(max(0, v.min()-r)), int(min(D.A.shape[0]-1, v.max()+r)); j0, j1 = int(max(0, u.min()-r)), int(min(D.A.shape[1]-1, u.max()+r))
    if i1 <= i0 or j1 <= j0: return
    jj, ii = np.meshgrid(np.arange(j0, j1+1), np.arange(i0, i1+1)); lo = D.tp[3]+(jj+.5)*D.sc[0]; la = D.tp[4]-(ii+.5)*D.sc[1]; e, n = (lo-D.CLO)*D.KX, (la-D.CLA)*D.KY; x, z = e*D.COSG-n*D.SENG, -(e*D.SENG+n*D.COSG)
    d, k = cKDTree(P).query(np.c_[x.ravel(), z.ravel()], distance_upper_bound=w+1.5); ok = np.isfinite(d); q = np.clip((w+1.5-d[ok])/1.5, 0, 1); a = D.AS[ii.ravel()[ok], jj.ravel()[ok]]; D.AS[ii.ravel()[ok], jj.ravel()[ok]] = a*(1-q)+H[k[ok]]*q
def afina(D):
    L.clear(); IDS.clear()
    if not ACTIVO: return
    Z = D.zona.buffer(30); V = []; B = collections.defaultdict(list)
    for e in D.E:
        t = e.get('tags', {}); h = t.get('highway')
        if e['type'] != 'way' or h not in COCHE | PIE or len(e.get('geometry') or []) < 2 or t.get('area') == 'yes' or 'tunnel' in t: continue
        l = D.xz(LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']]))
        if l.length < 2 or not l.intersects(Z): continue
        if t.get('bridge') not in (None, 'no'): B[(h in COCHE, round(_ancho(t), 1))].append((l, e['id'], h, t.get('name', '')))
        elif h in COCHE and h != 'service' and t.get('covered') != 'yes': V.append((l, _ancho(t), h))
    for (co, w), ls in B.items():      # un puente partido en varios tramos es uno solo
        g = linemerge([l for l, *_ in ls]) if len(ls) > 1 else ls[0][0]
        for l in getattr(g, 'geoms', [g]): L.append(dict(l=l, w=w, coche=co, ids=[i for m, i, *_ in ls if l.buffer(.5).contains(m)], nom=next((n for m, _, _, n in ls if n and l.buffer(.5).contains(m)), '')))
    hu = unary_union([b['l'].buffer(b['w']/2+2.5, cap_style='flat') for b in L]) if L else Polygon(); shapely.prepare(hu)
    # 1. la calzada, a nivel de lado a lado: un terraplén estrecho no puede caer hacia los bordes
    for l, w, h in V:
        T, P = _pts(l, 1.5); H = _alt(D, P); dentro = shapely.contains_xy(hu, P[:, 0], P[:, 1]); n = max(1, int(5/1.5)); H1 = np.convolve(np.pad(H, n, 'edge'), np.ones(2*n+1)/(2*n+1), 'valid')
        if dentro.any() and not dentro.all():      # por debajo de un puente: de la altura de un lado a la del otro, no la del relieve, que trae el puente dentro
            lej = np.array([shapely.distance(hu, Point(p)) for p in P]) > 9.0; H1 = np.interp(T, T[lej], H1[lej]) if lej.sum() > 1 else H1
        _asienta(D, P, H1, w/2+1.2)
    # 2. tablero: de extremo a extremo, recto
    for b in list(L):
        l = b['l']; T, P = _pts(l, 2.0); a, c = (_alt(D, P[[0]])[0], _alt(D, P[[-1]])[0]); b['y'] = (a, c); H = a+(c-a)*T/max(l.length, .1); hue = H-_alt(D, P)
        if b['coche'] and hue.max() < 1.5 or not b['coche'] and hue.max() < 1.0: L.remove(b); continue      # un paso de agua, no un puente: la calle sigue sobre el relieve
        v, u = _malla(D, P[:, 0], P[:, 1]); _ = [IDS.__setitem__(i, b) for i in b['ids']]
        for p, h_ in zip(P, H):      # nada de tierra por encima del tablero
            i, j = _malla(D, p[0], p[1]); r = int(b['w']/4)+2; s = D.AS[max(0, int(i)-r):int(i)+r+1, max(0, int(j)-r):int(j)+r+1]; m = shapely.distance(Point(p), Point(l.coords[0])) > 2.5 and shapely.distance(Point(p), Point(l.coords[-1])) > 2.5
            if m: s[:] = np.minimum(s, h_-.25)
    print('puentes', len(L), [(b['nom'][:22], round(b['l'].length), b['w']) for b in L])
def alto(D, b, x, z):
    l = b['l']; t = l.project(Point(float(x), float(z)))/max(l.length, .1); return b['y'][0]+(b['y'][1]-b['y'][0])*t-D.Y0
def monta(D):
    for b in L:
        l, w = b['l'], b['w']; T, P = _pts(l, 4.0); d = np.gradient(P, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]; n = np.c_[-d[:, 1], d[:, 0]]; H = (b['y'][0]+(b['y'][1]-b['y'][0])*T/max(l.length, .1))-D.Y0; gr = .75 if b['coche'] else .35
        mat = 'suelo' if b['coche'] else 'hormigon'; h = w/2
        def cara(k, a, c, d_, e, mt, col):
            s = D.sec(*((P[k]+P[k+1])/2)); q = [a, c, d_, e]; D.add((s, 'real', 'base', mt), q, [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)], col); D.COL[s]['suelo'].extend(round(float(v), 3) for t in ((0, 1, 2), (0, 2, 3)) for i in t for v in q[i])
        for k in range(len(P)-1):
            e = [(P[k]+n[k]*h, H[k]), (P[k+1]+n[k+1]*h, H[k+1]), (P[k+1]-n[k+1]*h, H[k+1]), (P[k]-n[k]*h, H[k])]; ar = [(q[0], y+.02, q[1]) for q, y in e]; ab = [(q[0], y-gr, q[1]) for q, y in e]
            cara(k, *ar, mat, (1, 1, 1)); cara(k, *ab, 'hormigon', (.8, .8, .78)); cara(k, ar[0], ar[1], ab[1], ab[0], 'hormigon', (.9, .9, .87)); cara(k, ar[3], ar[2], ab[2], ab[3], 'hormigon', (.9, .9, .87))
            u = (P[k+1]-P[k])/math.dist(P[k], P[k+1]); m = np.array([-u[1], u[0]]); c = (P[k]+P[k+1])/2; y = (H[k]+H[k+1])/2; lg = math.dist(P[k], P[k+1])+.04
            for sg in (1, -1):      # pretil de hormigón y barandilla encima
                q = c+m*(h-.14)*sg; D.caja('real', 'base', 'hormigon', (q[0], y+(.28 if b['coche'] else .08), q[1]), (lg, .60 if b['coche'] else .2, .28), u, (.95, .95, .92), True); D.caja('estimado', 'detalle', 'hierro', (q[0], y+1.06, q[1]), (lg, .07, .07), u, (.75, .77, .78), True)
                for o in (-.25, .25): q2 = q+u*lg*o; D.caja('estimado', 'detalle', 'hierro', (q2[0], y+.80, q2[1]), (.05, .50, .05), u, (.75, .77, .78), False)
        # pilas: donde el suelo está hondo y no pasa una calzada por debajo
        cz = getattr(D, 'CZ', None); ult = -99
        for t, p, y in zip(T, P, H):
            g = float(D.suelo(*p)); li = y-gr-g
            if li < 2.2 or t-ult < 11 or t < 4 or l.length-t < 4 or (cz is not None and cz.buffer(.8).contains(Point(p)) and l.length < 60): continue
            k = int(np.argmin(np.linalg.norm(P-p, axis=1))); ult = t
            for o in ((-.3, .3) if w > 6 else (0,)): q = p+n[k]*w*o; D.caja('real', 'base', 'hormigon', (q[0], g+li/2-.1, q[1]), (.8, li+.2, .8), d[k], (.88, .88, .85), True)
        D.est['puentes con tablero'] += 1
