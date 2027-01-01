"""Mar, playas y muelles reales: línea de costa y dársenas de OpenStreetMap (natural=coastline, water=harbour, natural=beach, man_made=pier/bridge)."""
import math, numpy as np, shapely
from shapely.geometry import Polygon, LineString, Point, box
from shapely.ops import unary_union, polygonize
FONDO = 3.0        # metros de agua en los muelles
def prepara(D):
    """Antes de alisar el relieve: qué es agua, y el terreno del borde sin mezclar con ella."""
    s = type('Mar', (), {})(); s.agua = Polygon(); s.arena = Polygon(); s.hay = False
    costa = [LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']]) for e in D.E if e['type'] == 'way' and e.get('tags', {}).get('natural') == 'coastline' and len(e.get('geometry') or []) > 1]
    dar = [p for e in D.E if e.get('tags', {}).get('natural') == 'water' and e['tags'].get('water') == 'harbour' for p in D.polys(e)]
    if not costa and not dar: return s
    Z = D.zona0.buffer(14, join_style='mitre'); ag = []
    if costa:
        red = unary_union(costa+[Z.exterior]); cars = [f for f in polygonize(red) if Z.contains(f.representative_point())]; voto = [0.0]*len(cars); T = shapely.STRtree(cars)
        for l in costa:                                       # el mar queda a la derecha de la línea de costa
            c = np.array(l.coords)
            for a, b in zip(c[:-1], c[1:]):
                L = math.dist(a, b)
                if L < .3: continue
                m, d = (a+b)/2, (b-a)/L
                for sg in (1, -1):
                    p = Point(m+np.array([d[1], -d[0]])*.25*sg)
                    for i in T.query(p): 
                        if cars[i].contains(p): voto[i] += L*sg
        ag = [f for f, v in zip(cars, voto) if v > 0]
    AG = unary_union([p.buffer(0) for p in ag+dar]).intersection(Z)
    import cala; AG = cala.orilla(D, AG)
    pue = [p for e in D.E if e.get('tags', {}).get('man_made') == 'bridge' for p in D.polys(e)]
    if pue: AG = AG.difference(unary_union(pue).buffer(0))       # los puentes (Rambla de Mar) son suelo firme
    s.agua = D.xz(AG).buffer(-.05).buffer(.05); s.arena = D.xz(unary_union([p.buffer(0) for e in D.E if e.get('tags', {}).get('natural') in ('beach', 'sand') for p in D.polys(e)])).buffer(0); s.hay = s.agua.area > 400
    if not s.hay: return s
    if not s.arena.is_empty:      # entre la playa dibujada en el mapa y el agua no hay acera: los primeros 5 m son arena mojada y el resto, mar (la espuma engaña a la foto)
        fir = [v_.buffer(0) for e in D.E if 'building' in e.get('tags', {}) or e.get('tags', {}).get('man_made') in ('pier', 'breakwater', 'groyne') for v_ in D.polys(e)]+[LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']]).buffer(2) for e in D.E if e['type'] == 'way' and ('highway' in e.get('tags', {}) or e.get('tags', {}).get('man_made') in ('pier', 'breakwater', 'groyne')) and len(e.get('geometry') or []) > 1]
        fir = D.xz(unary_union(fir)).buffer(0); zz = D.xz(Z); hue = zz.difference(s.agua).difference(s.arena.buffer(.3)).intersection(s.arena.buffer(55)).difference(fir.buffer(3)); xs = []; hondo = s.agua.buffer(-6)
        for p in D.piezas(hue, 1.0) if not hondo.is_empty else []:
            x0, z0, x1, z1 = p.bounds
            for i in range(int(x0//3), int(x1//3)+1):
                for k in range(int(z0//3), int(z1//3)+1):
                    q = box(i*3, k*3, i*3+3, k*3+3); c = q.centroid
                    if p.intersects(q) and s.agua.distance(c) < 45 and hondo.distance(c) < fir.distance(c) and hondo.distance(c) < 60: xs.append(q)
        if xs: ga = unary_union(xs).buffer(1.6).buffer(-1.6).intersection(hue); mo = ga.intersection(s.arena.buffer(5.0)); s.agua = unary_union([s.agua, ga.difference(mo)]).buffer(.6).buffer(-.6).difference(s.arena); s.arena = unary_union([s.arena, mo]).buffer(.6).buffer(-.6).difference(s.agua); print('orilla corregida m2: arena', round(mo.area), 'mar', round(ga.area-mo.area))
    from scipy import ndimage as ndi
    A = D.A; jj, ii = np.meshgrid(np.arange(A.shape[1]), np.arange(A.shape[0])); lo = D.tp[3]+(jj+.5)*D.sc[0]; la = D.tp[4]-(ii+.5)*D.sc[1]
    e, n = (lo-D.CLO)*D.KX, (la-D.CLA)*D.KY; x, z = e*D.COSG-n*D.SENG, -(e*D.SENG+n*D.COSG); M = s.agua.buffer(1.2); shapely.prepare(M); w = shapely.contains_xy(M, x.ravel(), z.ravel()).reshape(A.shape)
    ix = ndi.distance_transform_edt(w, return_distances=False, return_indices=True); D.A[w] = np.maximum(A[ix[0][w], ix[1][w]], .35)
    print('mar m2', round(s.agua.area), 'arena m2', round(s.arena.area)); return s
def monta(D, s):
    """Lámina de agua, fondo, muros de muelle, orilla de arena, pantalanes, rampas y barcos."""
    add, COL, sec, tria, piezas, suelo, est, zona = D.add, D.COL, D.sec, D.tria, D.piezas, D.suelo, D.est, D.zona
    NIV = -D.Y0; s.nivel = NIV; hz = D.hz; AG = s.agua.intersection(hz).difference(unary_union([v[0] for v in D.base0])); PL = s.arena.buffer(1.5); shapely.prepare(PL)
    def pieza(capa, niv, mat, p, f, col=(1,1,1), choca=True, k=None, abajo=False):
        for q in piezas(p, .05):
            vv, tr = tria(q); c = q.centroid; ks = k or sec(c.x, c.y); y = f(vv[:, 0], vv[:, 1]); vs = [(a[0], float(h), a[1]) for a, h in zip(vv, y)]
            t2 = [(t[0], t[2], t[1]) if (np.cross(np.subtract(vs[t[1]], vs[t[0]]), np.subtract(vs[t[2]], vs[t[0]]))[1] > 0) == abajo else tuple(t) for t in tr]
            add((ks, capa, niv, mat), vs, t2, col)
            if choca: COL[ks]['suelo'].extend(round(float(w), 3) for t in t2 for i in t for w in vs[i])
    def muro(capa, a, b, y0, y1, ya, yb, n, mat, col):
        ks = sec(*(np.add(a, b)/2)); vs = [(a[0], y0, a[1]), (b[0], y1, b[1]), (b[0], yb, b[1]), (a[0], ya, a[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)]
        add((ks, capa, 'base', mat), vs, t, col); COL[ks]['suelo'].extend(round(float(w), 3) for q in t for i in q for w in vs[i])
    # orilla: la arena sigue bajo el agua con un 9 % de pendiente
    ori = s.arena.intersection(hz); fon = lambda x, z: np.full(len(x), NIV-FONDO)
    def baja(x, z):
        d = shapely.distance(ori, shapely.points(x, z)); return np.minimum(suelo(x, z)-.09*d, suelo(x, z))
    OR = AG.intersection(ori.buffer(48)) if not ori.is_empty else Polygon(); x0, z0, x1, z1 = hz.bounds; C = 64.0
    def celdas(g, c):
        gx0, gz0, gx1, gz1 = g.bounds
        for i in range(math.floor(gx0/c), math.ceil(gx1/c)):
            for j in range(math.floor(gz0/c), math.ceil(gz1/c)):
                q = g.intersection(box(i*c, j*c, (i+1)*c, (j+1)*c))
                if not q.is_empty: yield q
    if not OR.is_empty:
        for q in celdas(OR, 8.0): pieza('real', 'base', 'arena', q, lambda x, z: np.maximum(baja(x, z), NIV-FONDO))
    for q in celdas(AG.difference(OR), C): pieza('real', 'base', 'arena', q, fon, (.45,.55,.55))
    if not ori.is_empty:      # rompiente: una franja de espuma pegada a la arena y otra ola más adentro
        for r0, r1 in ((0, .55), (3.2, 3.6)): pieza('ambiente', 'base', 'blanco', AG.intersection(ori.buffer(r1).difference(ori.buffer(r0))) if r0 else AG.intersection(ori.buffer(r1)), lambda x, z: np.full(len(x), NIV+.03), choca=False)
    # lámina: dentro de la zona, lo que es agua; fuera, sigue recta hasta el horizonte por donde el mar toca el borde
    FK = ('f', 'f'); lam = [AG.buffer(.06)]; xa, za, xb, zb = hz.bounds; R = 3000.0; cont = AG.buffer(.5)
    lados = [((xa, za), (xb, za), (0, -1)), ((xb, za), (xb, zb), (1, 0)), ((xb, zb), (xa, zb), (0, 1)), ((xa, zb), (xa, za), (-1, 0))]
    esq = []
    # el borde de la zona está girado: se trabaja con sus cuatro lados de verdad
    P = np.array(hz.simplify(.5).exterior.coords)[:-1]; ce = P.mean(0); toca = {}
    for i in range(len(P)):
        a, b = P[i], P[(i+1) % len(P)]; L = math.dist(a, b); u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if np.dot(n, a-ce) > 0 else -n; g = LineString([a, b]).intersection(cont)
        for t in getattr(g, 'geoms', [g]):
            if t.is_empty or t.length < 3: continue
            c = np.array(t.coords); p0, p1 = c[0], c[-1]; lam.append(Polygon([p0, p1, p1+n*R, p0+n*R]).buffer(.05)); 
            if math.dist(p0, a) < 1.5: toca.setdefault(i, []).append(n)
            if math.dist(p1, b) < 1.5: toca.setdefault((i+1) % len(P), []).append(n)
    for i, ns in toca.items():
        if len(ns) == 2: lam.append(Polygon([P[i], P[i]+ns[0]*R, P[i]+(ns[0]+ns[1])*R, P[i]+ns[1]*R]).convex_hull)
    s.lamina = unary_union([shapely.set_precision(g, .01) for g in lam]); pieza('real', 'base', 'aigua', s.lamina, lambda x, z: np.full(len(x), NIV), choca=False, k=FK)
    # muros de muelle donde la orilla no es playa; en costa abierta, además, escollera y roca por la que se puede trepar y salir del agua
    bor = []; CAR = getattr(D, 'CAR', ''); rr = np.random.default_rng(5); import costa as COSTA, random; RN_ = random.Random(6)
    mue = unary_union([g for e in D.E if e.get('tags', {}).get('man_made') in ('pier', 'quay') or e.get('tags', {}).get('leisure') == 'marina' for g in ([D.xz(q).buffer(9) for q in D.polys(e)] if e['type'] != 'node' and (e['type'] == 'relation' or e['geometry'][0] == e['geometry'][-1]) else [D.xz(LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(9)] if e['type'] == 'way' else [])]) if CAR == 'costa' else Polygon()
    for q in piezas(AG, 5):
        for r in D.anillos(q):
            for a, b in zip(r[:-1], r[1:]):
                L0 = math.dist(a, b)
                if L0 < .05: continue
                for k in range(m := max(1, int(math.ceil(L0/6)))):
                    A_, B_ = a+(b-a)*k/m, a+(b-a)*(k+1)/m; c = (A_+B_)/2; u = (b-a)/L0; n = np.array([u[1], -u[0]]); n = n if AG.contains(Point(c+n*.2)) else -n
                    if not hz.buffer(-.1).contains(Point(c)) or D.OCB.distance(Point(c)) < .1: continue
                    pla = PL.contains(Point(c)); ya, yb = (float(suelo(*w)) for w in (A_, B_))
                    if pla or getattr(s, 'roca', None) is not None and s.roca.distance(Point(c)) < 1.5: continue
                    muro('real', A_, B_, NIV-FONDO, NIV-FONDO, ya, yb, n, 'piedra', (.90,.80,.66) if CAR == 'costa' else (.74,.72,.68))
                    if CAR == 'costa' and mue.distance(Point(c)) > 0:
                        al = max(.5, min(ya, yb)-NIV)
                        for f_ in range(3):
                            for t_ in np.arange(.5, L0/m, 1.7-.2*f_): r_ = float(rr.uniform(.75, 1.3)); w_ = A_+u*(t_+rr.uniform(-.3, .3))+n*(.35+f_*1.25+rr.uniform(-.2, .3)); h_ = al*(1.02-.42*f_)+rr.uniform(-.25, .2); COSTA.roca(D, float(w_[0]), float(w_[1]), NIV-1.2, r_, 1.3+max(.15, float(h_)), RN_); est['rocas de la orilla'] += 1
                    est['metros de muelle'] += int(round(L0/m)); bor.append((c, n, min(ya, yb), u))
    # pantalanes: tablas a 85 cm del agua
    pan = []
    for e in D.E:
        t = e.get('tags', {})
        if t.get('man_made') != 'pier' or e['type'] != 'way': continue
        g = D.polys(e) if t.get('area') == 'yes' or (e['geometry'][0] == e['geometry'][-1]) else [LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']]).buffer((D.num(t.get('width')) or 2.4)/2, cap_style='flat')]
        pan += [D.xz(p).buffer(0) for p in g]
    PA = unary_union(pan).intersection(AG.buffer(.3)).intersection(hz) if pan else Polygon()
    for p in piezas(PA, 3):
        for q in celdas(p, C): pieza('real', 'detalle', 'madera_v', q, lambda x, z: np.full(len(x), NIV+.85))
        for r in D.anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                L = math.dist(a, b)
                if L < .1: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if not p.contains(Point((a+b)/2+n*.05)) else -n; muro('real', a, b, NIV+.3, NIV+.3, NIV+.85, NIV+.85, n, 'madera_v', (.8,.8,.8))
        est['pantalanes'] += 1
    lib = AG.difference(PA.buffer(.4)); shapely.prepare(lib)
    # para salir del agua andando: rampas de varada cada ~45 m (añadidas)
    ram = []; ocu = []
    for c, n, y, u in bor:
        if getattr(s, 'roca', None) is not None and s.roca.distance(Point(c)) < 6: continue      # en la roca se sale por la repisa
        L = max(5.0, (y-NIV+2.2)*1.9)
        if y-NIV > 6 or any(math.dist(c, w) < 45 for w in ram) or not lib.contains(LineString([c+n*.6, c+n*(L+.5)]).buffer(1.8, cap_style='flat')) or not zona.contains(Point(c+n*L)) or D.OCB.distance(Point(c-n*2)) < 2: continue
        t = np.array([-n[1], n[0]]); i0, i1 = c-n*.3, c+n*L; ks = sec(*c); V = [(i0[0]+t[0]*w, y+.02, i0[1]+t[1]*w) for w in (-1.7, 1.7)]+[(i1[0]+t[0]*w, NIV-2.2, i1[1]+t[1]*w) for w in (1.7, -1.7)]; VB = [(q[0], q[1]-1.2, q[2]) for q in V]
        f = np.cross(np.subtract(V[1], V[0]), np.subtract(V[2], V[0])); add((ks, 'parkour', 'detalle', 'hormigon'), V, [(0,1,2),(0,2,3)] if f[1] > 0 else [(0,2,1),(0,3,2)], (.80,.78,.74)); COL[ks]['convexos'].append(['parkour']+[round(float(v), 3) for q in V+VB for v in q])
        for i, j in ((1, 2), (3, 0), (2, 1), (0, 3)): add((ks, 'parkour', 'detalle', 'hormigon'), [VB[i], VB[j], V[j], V[i]], [(0,1,2),(0,2,3)], (.70,.68,.65))
        ram.append(c); ocu.append((c+n*L/2, L/2+1.5)); est['rampas de varada'] += 1
    # veleros amarrados a los pantalanes y a los muelles bajos
    am = []
    for p in piezas(PA, 12):
        for r in D.anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                L = math.dist(a, b); u = (b-a)/max(L, .01); n = np.array([u[1], -u[0]]); n = n if not p.contains(Point((a+b)/2+n*.05)) else -n
                am += [(a+u*d, n) for d in np.arange(2.4, L-1.5, 4.4)]
    bar = []
    for c, n in am:
        q = c+n*5.6; h = LineString([c+n*.7, c+n*10.4]).buffer(1.6, cap_style='flat')
        if len(bar) >= 150 or not lib.contains(h) or not zona.contains(h) or any(math.dist(q, w) < 4.2 for w in bar) or any(math.dist(q, w) < r+4 for w, r in ocu): continue
        bar.append(q); D.pon('barca', q[0], q[1], n, y=NIV-.05, e=1.0, col=[(1,1,1),(.93,.94,.96),(.20,.28,.45),(.95,.92,.85)][len(bar) % 4]); est['veleros'] += 1
    # playa: sombrillas y toallas de sol en la arena seca, lejos de la orilla
    seca = ori.difference(AG.buffer(9)).buffer(-3).difference(D.OCB.buffer(3)).intersection(zona.buffer(-4)) if not ori.is_empty else Polygon(); s.playa = []
    if not seca.is_empty:
        import random; rn = random.Random(11); xa, za, xb, zb = seca.bounds; shapely.prepare(seca)
        for x in np.arange(xa, xb, 9.0):
            for z in np.arange(za, zb, 9.0):
                q = np.array([x+rn.uniform(-3, 3), z+rn.uniform(-3, 3)])
                if rn.random() < .30 and seca.contains(Point(q)): D.pon('sombrilla', q[0], q[1], (1, 0), y=float(suelo(*q)), col=rn.choice([(.92,.62,.18),(.80,.20,.18),(.18,.42,.70),(.95,.93,.88),(.20,.55,.45)])); s.playa.append(q); est['sombrillas de playa'] += 1
    s.lib = lib; s.celda = 2.5
    from PIL import Image
    nx, nz = int((x1-x0)/2.5), int((z1-z0)/2.5); X, Z = np.meshgrid(x0+(np.arange(nx)+.5)*2.5, z0+(np.arange(nz)+.5)*2.5); M = s.lamina.buffer(.2); shapely.prepare(M)
    _mm = shapely.contains_xy(M, X.ravel(), Z.ravel()).reshape(nz, nx); _ab = _mm if getattr(s, 'roca', None) is None or s.roca.is_empty else _mm | shapely.contains_xy(s.roca.buffer(3), X.ravel(), Z.ravel()).reshape(nz, nx)
    Image.fromarray((np.dstack([_mm, _ab, _mm])*255).astype(np.uint8)).save(D.OUT+'/mapa_mar.png'); s.red = [round(x0, 3), round(z0, 3), 2.5]
