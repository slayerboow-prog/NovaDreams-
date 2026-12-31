"""Monumentos hechos a medida sobre su planta y su altura reales (OSM). La forma fina es estimada; lo de trepar va en la capa «parkour»."""
import math, numpy as np
def ejes(p):
    q = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; a, b = q[1]-q[0], q[3]-q[0]
    if np.hypot(*a) < np.hypot(*b): a, b = b, a
    return q.mean(0), a/np.hypot(*a), np.hypot(*a), b/np.hypot(*b), np.hypot(*b)
def arc(v, y, caja, prisma, choque, add, sec, suelo, est):
    """Arc de Triomf: ladrillo visto, 29 m, un solo vano con arco, friso de piedra y coronas"""
    c, d, L, w, W = ejes(v[0]); H = 29.0; LA, PI = (1.0,.88,.76), (.90,.84,.72); vano = min(14.0, L*.52); R = vano/2; imp = 12.0; pl = (L-vano)/2; cl = imp+R+1.2
    c2 = np.array(v[0].exterior.coords); g = float(suelo(c2[:, 0], c2[:, 1]).min())-.5; P = lambda a, b: c+d*a+w*b
    def bx(capa, mat, a, b, y0, y1, la, an, col, ch=True, niv='base'): q = P(a, b); caja(capa, niv, mat, (q[0], (y0+y1)/2, q[1]), (la, y1-y0, an), tuple(d), col, ch)
    bx('real', 'losa', 0, 0, g, y+.03, L, W, (1,1,1))
    for s in (-1, 1):
        a = s*(vano/2+pl/2); bx('real', 'ladrillo', a, 0, y, y+cl, pl, W-.8, LA); bx('estimado', 'piedra', a, 0, y, y+1.1, pl+.5, W, PI)
        for e in (-1, 1):
            for b in (-1, 1): bx('estimado', 'ladrillo', a+e*(pl/2-.7), b*(W/2-.35), y+1.1, y+cl, 1.3, .7, (.92,.80,.70), True, 'detalle')
        for k in range(int((cl-2)/2.05)):       # hiladas salientes: se trepa por las cuatro caras hasta arriba
            yk = y+2.6+k*2.05
            for b in (-1, 1): bx('parkour', 'piedra', a, b*(W/2-.28), yk-.18, yk, pl-2.8, .34, PI, True, 'detalle')
            q = P(s*(L/2+.12), 0); caja('parkour', 'detalle', 'piedra', (q[0], yk-.09, q[1]), (W*.55, .18, .34), tuple(w), PI, True)
    n = 12; ang = [math.pi*i/n for i in range(n+1)]       # dovelas: del arco al dintel
    for b0, b1 in ((-W/2+.4, W/2-.4),):
        for t0, t1 in zip(ang[:-1], ang[1:]):
            q0, q1 = (-R*math.cos(t0), y+imp+R*math.sin(t0)), (-R*math.cos(t1), y+imp+R*math.sin(t1)); vs = []
            for a_, yy in (q0, q1, (q1[0], y+cl), (q0[0], y+cl)):
                for b in (b0, b1): z = P(a_, b); vs.append((z[0], yy, z[1]))
            choque('real', vs); T = [(0,2,4),(0,4,6),(1,5,3),(1,7,5),(0,1,3),(0,3,2)]; m = np.mean(vs, 0); add((sec(m[0], m[2]), 'real', 'base', 'ladrillo'), vs, T+[(a_, c_, b_) for a_, b_, c_ in T], LA)
    bx('estimado', 'piedra', 0, 0, y+cl, y+cl+.5, L+1.0, W+1.0, PI); bx('real', 'ladrillo', 0, 0, y+cl+.5, y+H-3.2, L, W-.4, LA); bx('estimado', 'piedra', 0, 0, y+cl+1.0, y+H-4.0, L-3, W-.1, (.86,.79,.68), False, 'detalle')
    bx('estimado', 'piedra', 0, 0, y+H-3.2, y+H-2.6, L+1.4, W+1.4, PI)
    for b in (-1, 1): bx('real', 'ladrillo', 0, b*(W/2-.1), y+H-2.6, y+H-1.6, L+.6, .4, LA, True, 'detalle')
    for k in range(int((H-3.2-cl-.5)/2.0)):
        for b in (-1, 1): bx('parkour', 'piedra', L*.32, b*(W/2-.05), y+cl+2.2+k*2.0, y+cl+2.38+k*2.0, 2.6, .34, PI, True, 'detalle')
    for a in np.linspace(-L/2+1, L/2-1, 6):
        for b in (-1, 1): q = P(a, b*(W/2-.6)); prisma('estimado', 'detalle', 'piedra', (q[0], y+H-2.6, q[1]), .62, .50, 2.0, 8, PI, True); prisma('estimado', 'detalle', 'piedra', (q[0], y+H-.6, q[1]), .60, .95, .7, 8, PI)
    est['Arc de Triomf'] += 1
def franja(p, y, h, caja, est, zona, sal=.30):
    """Franja de escalada en una torre: sillares salientes cada 2 m en la cara más larga, y descansillo cada 12 m"""
    c0 = np.array(p.exterior.coords); L = np.hypot(*(c0[1:]-c0[:-1]).T); i = int(np.argmax(L)); a, b = c0[i], c0[i+1]; m = (a+b)/2; u = (b-a)/L[i]; n = np.array([u[1], -u[0]])
    from shapely.geometry import Point
    if p.contains(Point(m+n*.2)): n = -n
    for k in range(1, int((h-.6)/2.0)+1):
        g = k % 6 == 0; q = m+n*(.45 if g else sal/2)+u*(.5*(-1)**k if not g else 0); caja('parkour', 'detalle', 'piedra', (q[0], y+k*2.0-.09, q[1]), (min(L[i], 2.6) if g else min(L[i]*.8, 1.7), .18, .9 if g else sal), tuple(u), (.93,.88,.78), True)
    est['franjas de escalada'] += 1
def vanos(A, u, n, l, y0, top, arco, caja, col, est):
    """Pared de templo: nervios verticales y ventanas ojivales altas, sin balcones ni ventanas de piso"""
    k = max(1, int(l/3.4)); w = min(l/k*.42, 1.5); alto = 6.5
    for i in range(k):
        m = A+u*l*(i+.5)/k; y = y0+2.4
        while y+alto < top-1.2: arco(u, m, y, w, alto*.72, n, 'piedra', .26, col); est['ventanales del templo'] += 1; y += alto+2.0
    for i in range(k+1):
        m = A+u*min(max(l*i/k, .2), l-.2)+n*.12; caja('estimado', 'detalle', 'piedra', (m[0], (y0+top)/2, m[1]), (.34, top-y0, .30), u, col)
def remate(c, y, rh, prisma, caja, est, cruz=False):
    """Pináculo de mosaico (y la cruz de cuatro brazos en la torre de Jesús)"""
    y -= rh*.02
    for y0, r0, r1, h, q in ((0, .45, .9, .9, (.95,.90,.78)), (.9, .9, .15, 1.1, (.86,.30,.16)), (2.0, .15, .7, .7, (.93,.72,.20)), (2.7, .7, .05, 1.3, (.95,.90,.78))): prisma('estimado', 'detalle', 'piedra', (c[0], y+y0, c[1]), r0, r1, h, 8, q)
    if cruz: caja('estimado', 'detalle', 'piedra', (c[0], y+7, c[1]), (1.6, 12, 1.6), (1.0, 0.0), (1,.98,.92)); caja('estimado', 'detalle', 'piedra', (c[0], y+8.5, c[1]), (8, 1.6, 1.6), (1.0, 0.0), (1,.98,.92)); caja('estimado', 'detalle', 'piedra', (c[0], y+8.5, c[1]), (1.6, 1.6, 8), (1.0, 0.0), (1,.98,.92))
    est['pináculos'] += 1
