"""Piezas propias de Torrevieja con dato real de sitio y tamaño: el submarino museo S-61 Delfín (contorno de OpenStreetMap; la forma, simplificada) y las fuentes."""
import math, os, json, random, shapely, numpy as np
from shapely.geometry import Point
from shapely.ops import unary_union
def roca(D, x, z, y0, r, h, rn):
    """Peñasco de escollera: bola achatada de 20 caras con los vértices movidos. Choca como un bloque, así que se pisa y se trepa."""
    t = (1+5**.5)/2; V = np.array([(-1,t,0),(1,t,0),(-1,-t,0),(1,-t,0),(0,-1,t),(0,1,t),(0,-1,-t),(0,1,-t),(t,0,-1),(t,0,1),(-t,0,-1),(-t,0,1)], float)/1.902
    F = [(0,11,5),(0,5,1),(0,1,7),(0,7,10),(0,10,11),(1,5,9),(5,11,4),(11,10,2),(10,7,6),(7,1,8),(3,9,4),(3,4,2),(3,2,6),(3,6,8),(3,8,9),(4,9,5),(2,4,11),(6,2,10),(8,6,7),(9,8,1)]
    a = rn.uniform(0, 6.28); ca, sa = math.cos(a), math.sin(a); P = [];
    for v in V: k = rn.uniform(.78, 1.12); px, py, pz = v[0]*r*1.15*k, v[1]*h/2*k, v[2]*r*.88*k; P.append((x+px*ca-pz*sa, y0+h/2+py, z+px*sa+pz*ca))
    g = rn.uniform(.86, 1.06); D.add((D.sec(x, z), 'estimado', 'detalle', 'piedra'), P, F, (.92*g, .84*g, .70*g)); D.COL[D.sec(x, z)]['cajas'].append(['estimado']+[round(float(q), 3) for q in (x, y0+h*.44, z, r*1.65, h*.88, r*1.35, -a)])
SALVO = []      # lo que tiene sitio medido: que el repaso del mobiliario inventado no lo quite
def pon(D, nom, x, z, *a): D.pon(nom, x, z, *a); SALVO.append([round(float(x), 3), round(float(z), 3)])
def monta(D, M):
    import cala, naciones, patio; naciones.monta(D); patio.monta(D); import sal; sal.monta(D)
    if M.hay: cala.monta(D, M, M.roca); playa(D, M); dunas(D, M); espigones(D, M); paseo(D, M)
    aparcados(D)
    for e in D.E:
        t = e.get('tags', {})
        if t.get('historic') == 'ship' and 'S-61' in t.get('name', ''):
            for p in D.polys(e): submarino(D, D.xz(p), M)
        if t.get('amenity') == 'fountain':
            q = D.xz(Point(*D.plano(e['lat'], e['lon']))) if e['type'] == 'node' else next((D.xz(p) for p in D.polys(e)), None)
            if q is None: continue
            c = q.centroid; r = 1.5 if q.geom_type == 'Point' else math.sqrt(q.area/math.pi)
            if D.zona.buffer(-4).contains(c) and D.tope(np.array([[c.x, c.y]]))[0] < -50: D.pon('fuente', c.x, c.y, (0, 1), None, min(3.2, max(.8, r/1.5)), capa='real'); D.est['fuentes reales'] += 1
def submarino(D, p, M):
    r = np.array(p.minimum_rotated_rectangle.exterior.coords); a, b = r[1]-r[0], r[2]-r[1]; a, b = (a, b) if np.hypot(*a) > np.hypot(*b) else (b, a); L, W = float(np.hypot(*a)), float(np.hypot(*b)); u = a/L; w = np.array([-u[1], u[0]]); c = np.array(p.centroid.coords[0]); y = M.nivel+.55; R = min(W/2, 3.4); N = 12
    X = [(-.5, .05), (-.47, .45), (-.40, .78), (-.28, .97), (0, 1), (.30, .97), (.42, .80), (.48, .45), (.5, .08)]; col = (.20, .21, .23); vs = []; tr = []
    for x, f in X:
        for k in range(N): an = 2*math.pi*k/N; q = c+u*x*L+w*math.cos(an)*R*f; vs.append((q[0], y+math.sin(an)*R*f, q[1]))
    for i in range(len(X)-1):
        for k in range(N):
            i0, i1, i2, i3 = i*N+k, i*N+(k+1) % N, (i+1)*N+k, (i+1)*N+(k+1) % N
            for q_ in ((i0, i2, i1), (i1, i2, i3)): tr.append(q_)
    m = np.mean(vs, 0); n = np.cross(np.subtract(vs[tr[60][1]], vs[tr[60][0]]), np.subtract(vs[tr[60][2]], vs[tr[60][0]]))
    if np.dot(n, np.subtract(vs[tr[60][0]], [m[0], y, m[2]])) < 0: tr = [(a_, c_, b_) for a_, b_, c_ in tr]
    D.add((D.sec(c[0], c[1]), 'real', 'base', 'pintada'), vs, tr, col)
    C = lambda x, z, yy, t, ch=True, cl=col, mt='pintada': D.caja0('real', 'base', mt, (*(lambda q: (q[0], yy, q[1]))(c+u*x+w*z),), t, (float(u[0]), float(u[1])), cl, choca=ch)
    top = y+R*.92; C(0, 0, top+.12, (L*.80, .35, R*.95)); C(L*.06, 0, top+2.6, (8.6, 4.8, 1.9)); C(L*.06+3.6, 0, top+2.0, (2.4, 3.4, 1.5)); C(L*.06, 0, top+5.06, (7.8, .12, 2.2)); C(-L*.455, 0, y+1.6, (3.0, 3.6, .35)); C(-L*.44, 0, y+.2, (2.2, .3, 7.4)); C(L*.36, 0, top-.5, (2.0, .28, 6.6))
    for x, h in ((L*.06+1.6, 3.4), (L*.06-.2, 4.6), (L*.06-1.8, 2.8)): C(x, 0, top+5.1+h/2, (.22, h, .22), True, (.42,.43,.45), 'hierro')
    for s in (-1, 1):
        for x in np.arange(-L*.36, L*.37, 2.4): C(x, s*R*.45, top+.85, (.05, 1.1, .05), False, (.7,.7,.7), 'hierro')
        C(0, s*R*.45, top+1.4, (L*.73, .05, .05), True, (.7,.7,.7), 'hierro')
    for x in np.arange(-L*.34, L*.35, 5.5): D.choque('real', [(*(lambda q: (float(q[0]), yy, float(q[1])))(c+u*(x+dx)+w*R*.93*dz),) for dx in (0, 5.5) for dz in (-1, 1) for yy in (y-R*.3, y+R*.45)])
    D.est['submarino S-61 (forma simplificada)'] += 1; print('submarino S-61', round(L, 1), 'x', round(W, 1), 'm en', c.round(1))

def _datos(n):
    f = os.environ.get('VIALS', '').replace('_municipal.json', '_'+n+'.json'); return json.load(open(f)) if f and os.path.exists(f) else []
def leidos(D, solo=None):
    """Coches aparcados que se ven en la foto aérea: tramos de 3,2 a 5,6 m junto al bordillo que no son del color del asfalto. Devuelve (x, z, dirección, color)."""
    f = os.environ.get('ORTO', ''); g = os.path.join(os.path.dirname(f), os.path.basename(f).replace('orto_', 'orto_paseo_')); f = g if os.path.exists(g) else f
    if not f or not os.path.exists(f): return []
    o = np.load(f); im = o['im']; la1, lo0, dla, dlo = (float(o[k]) for k in ('lat1', 'lon0', 'dla', 'dlo')); R = []
    def lee(x, z): n = -z; e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; i = np.clip(((la1-(no/D.KY+D.CLA))/dla).astype(int), 0, im.shape[0]-1); j = np.clip(((e/D.KX+D.CLO-lo0)/dlo).astype(int), 0, im.shape[1]-1); return im[i, j].astype(np.float32)
    LAT = np.array([.6, .9, 1.2, 1.5])
    for p in D.piezas(D.CZ, 60):
        for r in D.anillos(p.simplify(.35)):
            for a, b in zip(r[:-1], r[1:]):
                a, b = np.array(a), np.array(b); L = math.dist(a, b)
                if L < 11: continue
                u = (b-a)/L; n = np.array([-u[1], u[0]]); n = n if p.contains(Point((a+b)/2+n*.5)) else -n
                if not p.contains(Point((a+b)/2+n*4.3)): continue      # calle estrecha: no hay sitio para aparcar
                s = np.arange(2.5, L-2.5, .25); q = a+np.outer(s, u); c = np.stack([lee(q[:, 0]+n[0]*d, q[:, 1]+n[1]*d) for d in LAT], 1); m = c.mean(1); asf = np.median(np.stack([lee(q[:, 0]+n[0]*d, q[:, 1]+n[1]*d) for d in (3.2, 3.8, 4.4)], 1).reshape(-1, 3), 0)
                lu = m.mean(1); raro = (np.abs(m-asf).max(1) > 26) | (c.mean(2).std(1) > 17); raro &= ~((m[:, 1] > m[:, 0]*1.06) & (m[:, 1] > m[:, 2]*1.1)); raro &= ~((m[:, 0] > m[:, 2]*1.25) & (lu > 120))      # ni árboles ni acera rojiza
                i = 0
                while i < len(s):
                    if not raro[i]: i += 1; continue
                    j = i
                    while j < len(s) and raro[j]: j += 1
                    w = (j-i)*.25
                    if w >= 3.2:
                        k = max(1, round(w/5.0))
                        if w/k <= 6.2:
                            for t in range(k): c0 = a+u*(s[i]+w*(t+.5)/k)+n*1.05; i2 = i+int((j-i)*(t+.3)/k); j2 = max(i2+1, i+int((j-i)*(t+.7)/k)); R.append((float(c0[0]), float(c0[1]), (float(u[0]), float(u[1])), tuple(float(v) for v in np.median(c[i2:j2].reshape(-1, 3), 0))))
                    i = j
    return R
def aparcados(D):
    """Uno de cada dos coches vistos en la foto, en su sitio y de su color."""
    rn = random.Random(4); V = leidos(D); D.est['coches aparcados vistos en la foto aérea'] += len(V); z = D.zona.buffer(-5)
    for k, (x, y, u, c) in enumerate(V):
        if k % 2 or not z.contains(Point(x, y)) or D.tope(np.array([[x, y]]))[0] > -50: continue
        m = max(c); col = tuple(min(.95, (v/255.)**1.25) for v in c) if m-min(c) > 22 else (lambda g: (g, g, g*1.02))(min(.92, max(.05, (m/255.)**1.4))); pon(D, rn.choices(('turismo', 'a4b', 'ranchera', 'furgoneta'), (5, 2, 2, 1))[0], x, y, u if rn.random() < .5 else (-u[0], -u[1]), None, 1.0, col); D.est['coches aparcados puestos'] += 1
def dunas(D, M):
    """Matorral de las dunas: una mata donde la foto aérea se ve más oscura que la arena de alrededor."""
    f = os.environ.get('ORTO', ''); ps = [D.xz(p).buffer(-1.5) for e in D.E if e.get('tags', {}).get('natural') in ('dune', 'scrub', 'heath') for p in D.polys(e)]
    if not ps or not os.path.exists(f): return
    o = np.load(f); im = o['im'].astype(np.float32); rn = np.random.default_rng(5); P = []
    for p in ps:
        p = p.intersection(D.zona.buffer(-6)).difference(D.OC.buffer(2)).difference(D.CZ.buffer(3))
        if p.is_empty: continue
        x0, z0, x1, z1 = p.bounds; X, Z = np.meshgrid(np.arange(x0, x1, 2.6), np.arange(z0, z1, 2.6)); X, Z = X.ravel()+rn.uniform(-1, 1, X.size), Z.ravel()+rn.uniform(-1, 1, X.size); k = shapely.contains_xy(p, X, Z); X, Z = X[k], Z[k]
        if len(X) < 5: continue
        n = -Z; e = X*D.COSG+n*D.SENG; no = -X*D.SENG+n*D.COSG; i = np.clip(((float(o['lat1'])-(no/D.KY+D.CLA))/float(o['dla'])).astype(int), 1, im.shape[0]-2); j = np.clip(((e/D.KX+D.CLO-float(o['lon0']))/float(o['dlo'])).astype(int), 1, im.shape[1]-2); c = (im[i, j]+im[i+1, j]+im[i, j+1]+im[i-1, j]+im[i, j-1])/5; l = c.sum(1)/3; ve = c[:, 1]/(c.sum(1)+1); s_ = np.maximum(0, np.median(l)-l)/40+np.maximum(0, ve-.345)*30
        for q in np.nonzero(s_ > .32)[0]: P.append((float(s_[q]), float(X[q]), float(Z[q])))
    for s_, x, z in sorted(P, reverse=True)[:900]: pon(D, 'arbusto', x, z, (math.cos(x), math.sin(x)), None, float(np.clip(.35+.55*s_, .4, 1.25)), (float(rn.uniform(.75, 1.0)),)*3); D.est['matorral de las dunas (visto en la foto)'] += 1
def playa(D, M):
    """Sombrillas (posición y color de la foto aérea) y terrazas de restaurante medidas a mano sobre ella."""
    rn = random.Random(8)
    for la, lo, c in _datos('sombrillas'):
        q = D.xz(Point(*D.plano(la, lo)))
        if not D.zona.buffer(-3).contains(q) or M.agua.contains(q) or not M.arena.buffer(1).contains(q): continue
        k = max(c); c = [min(1.0, v/max(k, .05)*.92) for v in c] if max(c)-min(c) > .10 else rn.choice([(.95,.93,.88),(.80,.70,.50),(.25,.45,.75),(.86,.25,.20),(.95,.80,.25)])
        pon(D, 'sombrilla', q.x, q.y, (math.cos(la*9e4), math.sin(la*9e4)), None, .92, tuple(c)); D.est['sombrillas de la foto aérea'] += 1
    for t in _datos('a_mano'):
        q = D.xz(Point(*D.plano(t['lat'], t['lon']))); a = math.radians(t['giro']); p2 = D.xz(Point(*(np.array(D.plano(t['lat'], t['lon']))+np.array([math.cos(a), math.sin(a)])))); u = np.array([p2.x-q.x, p2.y-q.y]); u /= np.linalg.norm(u); w = np.array([-u[1], u[0]]); c = np.array([q.x, q.y]); L, F = t['largo'], t['fondo']; H = 2.75
        if not D.zona.buffer(-3).contains(q): continue
        y = float(D.suelo(*c)); U = (float(u[0]), float(u[1])); C = lambda x, z, yy, d, mt, cl, ch=True: D.caja0('estimado', 'detalle', mt, (*(lambda k: (float(k[0]), yy, float(k[1])))(c+u*x+w*z),), d, U, cl, choca=ch)
        if t['tipo'] == 'quiosco': C(0, 0, y+1.35, (L*.7, 2.7, F*.7), 'pintada', (.93,.92,.88)); C(0, 0, y+2.8, (L, .18, F), 'pintada', (.96,.95,.92)); [C(0, s*F*.36, y+1.5, (L*.5, 1.1, .06), 'pintada', (.20,.42,.60), False) for s in (-1, 1)]; D.est['quioscos de playa'] += 1; continue
        n = max(1, round(L/4.2))
        for i in range(n+1):
            for s in (-1, 1): C(-L/2+L*i/n, s*(F/2-.1), y+H/2, (.09, H, .09), 'pintada', (.93,.93,.92))
        for s in (-1, 1): C(0, s*(F/2-.1), y+H, (L, .12, .10), 'pintada', (.93,.93,.92))
        for i in range(n):      # toldo tenso, un paño por módulo: aguanta y rebota la vista, y por él se corre
            C(-L/2+L*(i+.5)/n, 0, y+H+.10, (L/n-.12, .07, F-.1), 'revoco', (.97,.96,.92) if i % 3 else (.90,.87,.78))
            for z in np.arange(-F/2+1.3, F/2-.8, 2.3):
                k = c+u*(-L/2+L*(i+.5)/n)+w*z; pon(D, 'mesa', float(k[0]), float(k[1]), U)
                for s in (-1, 1): pon(D, 'silla', float(k[0]+u[0]*s*.75), float(k[1]+u[1]*s*.75), (float(-u[0]*s), float(-u[1]*s)))
        D.est['terrazas medidas a mano'] += 1
def espigones(D, M):
    """Las lenguas estrechas de tierra que entran en el mar son escollera, no acera: se llenan de roca."""
    tie = D.zona.difference(M.agua); fin = tie.difference(tie.buffer(-7.5).buffer(8.4)).intersection(M.agua.buffer(16)).difference(D.OC.buffer(3)).difference(D.CZ.buffer(3)).difference(M.arena.buffer(1.5)).difference(zona_roca(D).buffer(2)); rn = random.Random(3)
    mue = unary_union([g for e in D.E if e.get('tags', {}).get('man_made') in ('pier', 'quay') and e['type'] != 'node' for g in [D.xz(q).buffer(6) for q in D.polys(e)]]); n = 0
    for p in D.piezas(fin.difference(mue), 45):
        x0, z0, x1, z1 = p.bounds
        for x in np.arange(x0, x1, 1.55):
            for z in np.arange(z0, z1, 1.55):
                q = (x+rn.uniform(-.4, .4), z+rn.uniform(-.4, .4))
                if n > 7000 or not p.contains(Point(q)): continue
                roca(D, q[0], q[1], float(D.suelo(*q))-.55, rn.uniform(.75, 1.2), rn.uniform(1.0, 1.9), rn); n += 1
    D.est['rocas de espigón'] += n; print('rocas de espigón', n)

def zona_roca(D):      # celdas de 2 m vistas en la foto (roca.py)
    from shapely.geometry import Polygon
    g = [D.xz(Polygon([D.plano(a, b), D.plano(a, d), D.plano(c, d), D.plano(c, b)])).buffer(.15) for a, b, c, d in _datos('roca')]
    if not g or not D.MARX.hay: return Point(0, 9e6).buffer(1)
    M = D.MARX; tie = D.zona.buffer(-2).difference(M.agua); r = unary_union(g).buffer(.8).buffer(-.8).simplify(.4).intersection(tie).difference(M.arena.buffer(.5)).buffer(-1.6).buffer(1.6).buffer(4).buffer(-4).intersection(tie).difference(M.arena.buffer(.5))
    toca = lambda p: p.boundary.intersection(M.agua.buffer(3.5)).length > .18*p.length      # una mancha ocre que no llega al mar es suelo, no roca de la costa
    return unary_union([Polygon(p.exterior).simplify(1.0) for p in D.piezas(r, 90) if toca(p)]+[Point(0, 9e6).buffer(1)])
def paseo(D, M):
    from shapely.geometry import Polygon
    """El borde del paseo, como en las fotos de la web municipal de turismo: murete blanco donde hay arena; banco corrido de madera donde hay roca; roca ocre hasta el
    agua, muretes blancos sobre ella y farolas negras altas con focos. La línea sale de los datos; el reparto exacto de farolas y muretes sueltos es estimado."""
    rn = random.Random(21); est = D.est; mue = unary_union([g for e in D.E if e.get('tags', {}).get('man_made') in ('pier', 'quay', 'breakwater') and e['type'] != 'node' for g in [D.xz(q).buffer(8) for q in D.polys(e)]]+[Point(0, 9e6).buffer(1)])
    tie = D.zona.buffer(-2).difference(M.agua); anc = tie.buffer(-7.5).buffer(8.4); lejos_ = Point(0, 9e6).buffer(1)
    roca_ = zona_roca(D).difference(D.CZ.buffer(1.5)); roca_ = unary_union(D.piezas(roca_, 60)+[lejos_]); n = 0
    for p in D.piezas(roca_, 30):
        if p.centroid.y > 8e6: continue
        x0, z0, x1, z1 = p.bounds
        for x in np.arange(x0, x1, 2.1):
            for z in np.arange(z0, z1, 2.1):
                q = (x+rn.uniform(-.6, .6), z+rn.uniform(-.6, .6))
                if n < 6000 and p.contains(Point(q)): roca(D, q[0], q[1], float(D.suelo(*q))-.45, rn.uniform(1.1, 1.9), rn.uniform(.7, 1.25), rn); n += 1
    est['rocas junto al paseo'] += n
    def tramos(li, paso):
        for l in getattr(li, 'geoms', [li]):
            if l.geom_type != 'LineString' or l.length < 5: continue
            for t in np.arange(0, l.length-paso*.6, paso):
                a, b = (np.array(l.interpolate(min(k, l.length)).coords[0]) for k in (t, t+paso)); L = math.dist(a, b)
                if L > .5: yield a, b, L, (b-a)/L, t
    from shapely.ops import linemerge
    une = lambda g: linemerge(g) if g.geom_type == 'MultiLineString' else g
    nat = M.roca if getattr(M, 'roca', None) is not None and not M.roca.is_empty else lejos_; ok = lambda c: nat.distance(Point(c)) > 30 and D.tope(np.array([c]))[0] < -50 and D.CZ.distance(Point(c)) > 1.2 and D.zona.buffer(-4).contains(Point(c))
    pav = tie.difference(M.arena).difference(roca_).buffer(-.3).buffer(.3); al = 0
    if not M.arena.is_empty:      # murete blanco entre la arena y el paseo, con pasos cada 36 m
        for a, b, L, u, t in tramos(une(M.arena.buffer(.4).boundary.intersection(anc).difference(M.agua.buffer(3.5))), 3.0):
            c = (a+b)/2
            if (t % 36) < 3 or not ok(c): continue
            y = max(float(D.suelo(*a)), float(D.suelo(*b))); D.caja0('estimado', 'detalle', 'blanco', (c[0], y+.18, c[1]), (L+.05, 1.35, .38), (float(u[0]), float(u[1])), (.95,.95,.94), choca=True); est['metros de murete blanco'] += int(L)
    for a, b, L, u, t in tramos(une(pav.boundary.intersection(roca_.buffer(1.4))), 2.4):      # banco corrido: 1,3 m de fondo y 50 cm de alto
        c = (a+b)/2; w = np.array([-u[1], u[0]]); w = w if pav.contains(Point(c+w*1.2)) else -w; c = c+w*.75
        if (t % 48) < 2.5 or not ok(c): continue
        U = (float(u[0]), float(u[1])); y = float(D.suelo(*c)); est['metros de banco corrido'] += int(round(L))
        for k in range(5): q = c+w*(-.52+k*.26); D.caja0('estimado', 'detalle', 'madera_v', (q[0], y+.49, q[1]), (L+.02, .06, .23), U, (.42,.27,.22))
        D.COL[D.sec(*c)]['cajas'].append(['estimado']+[round(float(q), 3) for q in (c[0], y+.26, c[1], L+.02, .52, 1.3, math.atan2(-u[1], u[0]))])
        for g in (-.4, .4): q = c+w*g; D.caja0('estimado', 'detalle', 'blanco', (q[0], y+.23, q[1]), (.07, .46, .07), U, (.95,.95,.95))
    bor = unary_union([g for g in (roca_, M.arena) if not g.is_empty])
    for a, b, L, u, t in tramos(une(pav.boundary.intersection(bor.buffer(1.6))), 27.0):      # farolas del paseo: 9 m, negras, con tres focos
        c = a; w = np.array([-u[1], u[0]]); w = w if pav.contains(Point(c+w*2)) else -w; c = c+w*2.6
        if not ok(c): continue
        y = float(D.suelo(*c)); D.prisma('estimado', 'detalle', 'hierro', (c[0], y, c[1]), .13, .11, 9.0, 8, (.5,.5,.5), choca=True); est['farolas del paseo (sitio estimado)'] += 1
        for k in range(3): an = k*2.1; D.caja0('estimado', 'detalle', 'pintada', (c[0]+math.cos(an)*.3, y+8.7-k*.45, c[1]+math.sin(an)*.3), (.36, .36, .30), (math.cos(an), math.sin(an)), (.82,.83,.84)); D.emite(c[0]+math.cos(an), y+3.2, c[1]+math.sin(an), (1, .9, .72), .5)
    for p in D.piezas(roca_, 220):      # muretes blancos sobre la roca
        if p.centroid.y > 8e6: continue
        for k in range(min(5, int(p.area/420)+1)):
            x0, z0, x1, z1 = p.bounds; q = next((q for _ in range(30) for q in [(rn.uniform(x0, x1), rn.uniform(z0, z1))] if p.buffer(-2).contains(Point(q))), None)
            if q is None: continue
            a0 = rn.uniform(0, 3.1); y = float(D.suelo(*q)); D.caja0('estimado', 'detalle', 'blanco', (q[0], y+.55, q[1]), (6.5, 1.1, .5), (math.cos(a0), math.sin(a0)), (.95,.95,.94), choca=True); est['muretes sobre la roca (sitio estimado)'] += 1
