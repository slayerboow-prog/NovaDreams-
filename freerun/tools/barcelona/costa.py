"""Piezas propias de Torrevieja con dato real de sitio y tamaño: el submarino museo S-61 Delfín (contorno de OpenStreetMap; la forma, simplificada) y las fuentes."""
import math, os, json, random, numpy as np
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
    playa(D, M); espigones(D, M)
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
    tie = D.zona.difference(M.agua); fin = tie.difference(tie.buffer(-7.5).buffer(8.4)).intersection(M.agua.buffer(16)).difference(D.OC.buffer(3)).difference(D.CZ.buffer(3)).difference(M.arena.buffer(1.5)); rn = random.Random(3)
    mue = unary_union([g for e in D.E if e.get('tags', {}).get('man_made') in ('pier', 'quay') and e['type'] != 'node' for g in [D.xz(q).buffer(6) for q in D.polys(e)]]); n = 0
    for p in D.piezas(fin.difference(mue), 45):
        x0, z0, x1, z1 = p.bounds
        for x in np.arange(x0, x1, 1.55):
            for z in np.arange(z0, z1, 1.55):
                q = (x+rn.uniform(-.4, .4), z+rn.uniform(-.4, .4))
                if n > 7000 or not p.contains(Point(q)): continue
                roca(D, q[0], q[1], float(D.suelo(*q))-.55, rn.uniform(.75, 1.2), rn.uniform(1.0, 1.9), rn); n += 1
    D.est['rocas de espigón'] += n; print('rocas de espigón', n)
