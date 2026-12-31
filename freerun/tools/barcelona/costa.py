"""Piezas propias de Torrevieja con dato real de sitio y tamaño: el submarino museo S-61 Delfín (contorno de OpenStreetMap; la forma, simplificada) y las fuentes."""
import math, numpy as np
from shapely.geometry import Point
def monta(D, M):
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
