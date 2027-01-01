"""Edificios y monumentos famosos, hechos uno a uno sobre su planta y su altura reales (OSM / láser ICGC).
La forma fina es una interpretación propia (capa «estimado»); los salientes para trepar van en la capa «parkour»."""
import math, numpy as np
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union
from hitos import ejes
MAO, PIE, CRE, BRO = (1.0,.94,.84), (.90,.85,.75), (.96,.90,.78), (.42,.36,.26)
class K:
    """Cajas y cilindros en los ejes propios de una pieza: a = a lo largo de d, b = a lo ancho."""
    def __init__(s, D, c, d, w): s.D, s.c, s.d, s.w = D, np.array(c, float), np.array(d, float), np.array(w, float)
    def P(s, a, b): return s.c+s.d*a+s.w*b
    def bx(s, mat, a, b, y0, y1, la, an, col, ch=True, niv='base', capa='estimado', gir=False): q = s.P(a, b); s.D.caja(capa, niv, mat, (q[0], (y0+y1)/2, q[1]), (la, y1-y0, an), tuple(s.w if gir else s.d), col, ch)
    def ci(s, mat, a, b, y0, y1, r0, r1, n=12, col=(1,1,1), ch=True, niv='base', capa='estimado'): q = s.P(a, b); s.D.prisma(capa, niv, mat, (q[0], y0, q[1]), r0, r1, y1-y0, n, col, ch)
    def cupula(s, mat, a, b, y, r, h, col, n=16, linterna=True):
        t = [math.radians(k) for k in (0, 22, 42, 60, 76, 88)]
        for t0, t1 in zip(t[:-1], t[1:]): s.ci(mat, a, b, y+h*math.sin(t0), y+h*math.sin(t1), r*math.cos(t0), r*math.cos(t1), n, col, True)
        if linterna: l = max(.5, r*.16); s.ci('piedra', a, b, y+h*.985, y+h+l*2.2, l, l, 8, PIE); s.ci(mat, a, b, y+h+l*2.2, y+h+l*4.2, l*1.25, .05, 8, col)
    def arco(s, a, b, y, w, h, mat, col, fondo=None, sal=.35, gir=False, herr=False, niv='detalle'):
        """Vano con arco de medio punto (o de herradura) resaltado en una cara: b lleva el signo de la cara."""
        R = w/2; n = 7; sg = 1 if b >= 0 else -1; pin = 0.34 if herr else 0; ang = np.linspace(-pin, math.pi+pin, n+1); yc = y+h-R
        f = lambda x, z: (z, x) if gir else (x, z)
        if fondo: s.bx(fondo, *f(a, b+sg*.02), y, yc+R*.55, w*.92, .06, (.16,.15,.17) if fondo == 'pintada' else (1,1,1), False, niv, gir=gir)
        for t0, t1 in zip(ang[:-1], ang[1:]):
            x0, x1 = a+R*math.cos(t0), a+R*math.cos(t1); z0, z1 = yc+R*math.sin(t0), yc+R*math.sin(t1); s._dov(f, x0, z0, x1, z1, a, yc, b, sg, sal, mat, col, niv)
        for q in (-1, 1): s.bx(mat, *f(a+q*(R*math.cos(pin)+.12), b+sg*sal/2), y, yc-R*math.sin(pin), .26, sal, col, False, niv, gir=gir)
    def _dov(s, f, x0, z0, x1, z1, cx, cy, b, sg, sal, mat, col, niv):
        e = .30; o = lambda x, z: (x+(x-cx)/math.hypot(x-cx, z-cy)*e, z+(z-cy)/math.hypot(x-cx, z-cy)*e); q = [(x0, z0), (x1, z1), o(x1, z1), o(x0, z0)]; vs = []
        for bb in (b, b+sg*sal): vs += [(s.P(*f(x, bb))[0], z, s.P(*f(x, bb))[1]) for x, z in q]
        T = [(4,5,6),(4,6,7),(0,5,4),(0,1,5),(3,7,6),(3,6,2)]; m = np.mean(vs, 0); T = T+[(i, k, j) for i, j, k in T]; s.D.add((s.D.sec(m[0], m[2]), 'estimado', niv, mat), vs, T, col)
def _agarres(k, L, W, y0, y1, col, paso=2.0, ancho=2.4):
    """Hiladas salientes en las cuatro caras: se trepa hasta arriba."""
    for i in range(1, int((y1-y0)/paso)+1):
        y = y0+i*paso
        for s in (-1, 1): k.bx('piedra', 0, s*(W/2+.14), y-.18, y, min(ancho, L*.8), .30, col, True, 'detalle', 'parkour'); k.bx('piedra', s*(L/2+.14), 0, y-.18, y, .30, min(ancho, W*.8), col, True, 'detalle', 'parkour')
def veneciana(D, v, y):
    """Torre Veneciana: 47 m, fuste de ladrillo, mirador de piedra con columnas y tejado en punta."""
    c, d, L, w, W = ejes(v[0]); L = W = min(L, W, 9.0) if min(L, W) < 11 else 7.2; k = K(D, c, d, w); H = 47.0
    k.bx('piedra', 0, 0, y-.8, y+5.2, L+1.2, W+1.2, PIE); k.bx('piedra', 0, 0, y+5.2, y+5.8, L+1.8, W+1.8, PIE); k.bx('ladrillo', 0, 0, y+5.8, y+31, L-.5, W-.5, MAO, capa='real')
    for a in (-1, 1):
        for b in (-1, 1): k.bx('ladrillo', a*(L/2-.5), b*(W/2-.5), y+5.8, y+31, 1.0, 1.0, (.88,.82,.74), True)
    for s in (-1, 1):
        k.arco(0, s*(W/2+.6), y+.2, 2.6, 4.2, 'piedra', PIE, 'pintada')
        for yy in (12, 19, 26): k.arco(0, s*(W/2-.25), y+yy, 1.0, 2.4, 'piedra', PIE, 'pintada', .2); k.arco(0, s*(L/2-.25), y+yy, 1.0, 2.4, 'piedra', PIE, 'pintada', .2, gir=True)
    k.bx('piedra', 0, 0, y+31, y+32, L+1.0, W+1.0, PIE); k.bx('piedra', 0, 0, y+32, y+32.5, L+1.8, W+1.8, PIE)
    for i in range(4):       # mirador abierto: se pasa entre las columnas
        t = -L/2+.6+i*(L-1.2)/3
        for s in (-1, 1): k.ci('piedra', t, s*(W/2-.6), y+32.5, y+38, .34, .30, 8, PIE); (0 < i < 3) and k.ci('piedra', s*(L/2-.6), t, y+32.5, y+38, .34, .30, 8, PIE)
    k.bx('piedra', 0, 0, y+38, y+39, L+.8, W+.8, PIE); k.bx('ladrillo', 0, 0, y+39, y+41, L-1.6, W-1.6, MAO); k.bx('piedra', 0, 0, y+41, y+41.4, L-.8, W-.8, PIE)
    q = k.P(0, 0); r = (L-1.6)/2*1.414; V = [(k.P(a*(L-1.4)/2, b*(W-1.4)/2)[0], y+41.4, k.P(a*(L-1.4)/2, b*(W-1.4)/2)[1]) for a, b in ((-1,-1),(1,-1),(1,1),(-1,1))]+[(q[0], y+H, q[1])]
    T = [(i, (i+1) % 4, 4) for i in range(4)]; D.add((D.sec(*q), 'estimado', 'base', 'teja'), V, T+[(a, c_, b) for a, b, c_ in T], (.80,.50,.36)); D.choque('estimado', V)
    _agarres(k, L-.5, W-.5, y+5.8, y+31, PIE); _agarres(k, L+1.2, W+1.2, y, y+5.2, PIE); D.est['Torres Venecianes'] += 1
def arenas(D, v, y):
    """Las Arenas: antigua plaza de toros neomudéjar; arcos de herradura en dos alturas, franjas de ladrillo y la cúpula con mirador."""
    p = v[0]; c = np.array(p.centroid.coords[0]); R = math.sqrt(p.area/math.pi); H = 17.0; q = np.array(p.exterior.coords); k = K(D, c, (1, 0), (0, 1)); n = 40; ys = float(D.suelo(q[:, 0], q[:, 1]).min())-.8
    f = lambda t, r: np.array([math.cos(t), math.sin(t)])*r
    for i in range(n):
        t = 2*math.pi*(i+.5)/n; m = c+f(t, R); u = np.array([-math.sin(t), math.cos(t)]); j = K(D, m, u, f(t, 1)); l = 2*math.pi*R/n+.12; cr = i % (n//4) == 0
        j.bx('ladrillo', 0, -1.0, ys, y+H+(4 if cr else 0), l, 2.0, MAO, capa='real')
        for a, b in ((4.8, 5.3), (6.0, 6.3), (11.2, 11.7), (H-.5, H+.2)): j.bx('piedra', 0, .1, y+a, y+b, l, .42, PIE, True, 'detalle')
        j.arco(0, 0, y+.2, l*.56, 4.2, 'piedra', PIE, 'pintada', .3, herr=True); j.arco(-l*.23, 0, y+6.8, l*.32, 3.6, 'piedra', PIE, 'pintada', .25, herr=True); j.arco(l*.23, 0, y+6.8, l*.32, 3.6, 'piedra', PIE, 'pintada', .25, herr=True)
        for a in (-l*.3, 0, l*.3): j.bx('ladrillo', a, .06, y+12.4, y+15.6, l*.16, .22, (.80,.74,.66), False, 'detalle')
        for a in range(4): j.bx('piedra', -l/2+l*(a+.5)/4, -.4, y+H+(4 if cr else 0), y+H+(4.9 if cr else .9), l/8, .5, PIE, True, 'detalle')
        if i % 5 == 2: [j.bx('piedra', 0, .12, y+z-.18, y+z, 2.2, .42, PIE, True, 'detalle', 'parkour') for z in np.arange(2.0, H, 2.0)]
    vv, tr = D.tria(Point(c).buffer(R-1, 12)); D.add((D.sec(*c), 'real', 'base', 'azotea'), [(a[0], y+H-1.1, a[1]) for a in vv], tr, (1,1,1)); D.choque('real', [(*(c+f(t, R-1))[:1], yy, (c+f(t, R-1))[1]) for t in np.linspace(0, 2*math.pi, 17)[:-1] for yy in (ys, y+H-1.1)])
    r = R*.74; k.ci('blanco', 0, 0, y+H-1.1, y+H+4.4, r, r, 28, (1,1,1), False, capa='real'); D.choque('real', [((c+f(t, r))[0], yy, (c+f(t, r))[1]) for t in np.linspace(0, 2*math.pi, 17)[:-1] for yy in (y+H-1.1, y+H+4.4)])
    k.ci('madera_v', 0, 0, y+H+4.4, y+H+4.9, r+2.2, r+2.2, 28, (.8,.7,.6), False); D.choque('estimado', [((c+f(t, r+2.1))[0], yy, (c+f(t, r+2.1))[1]) for t in np.linspace(0, 2*math.pi, 17)[:-1] for yy in (y+H+4.4, y+H+4.9)])
    a_ = [0, 25, 50, 72, 88]; rc = r*.86
    for t0, t1 in zip(map(math.radians, a_[:-1]), map(math.radians, a_[1:])): k.ci('blanco', 0, 0, y+H+4.9+8*math.sin(t0), y+H+4.9+8*math.sin(t1), rc*math.cos(t0), rc*math.cos(t1), 28, (.95,.95,.97), False); D.choque('estimado', [((c+f(t, rr))[0], yy, (c+f(t, rr))[1]) for t in np.linspace(0, 2*math.pi, 17)[:-1] for rr, yy in ((rc*math.cos(t0), y+H+4.9+8*math.sin(t0)), (rc*math.cos(t1), y+H+4.9+8*math.sin(t1)))])
    for i in range(0, 8): t = 2*math.pi*(i+.35)/8; m = c+f(t, r+.25); j = K(D, m, (-math.sin(t), math.cos(t)), f(t, 1)); [j.bx('hierro', 0, 0, y+H-1.1+z, y+H-1.02+z, 2.0, .5, (.5,.5,.52), True, 'detalle', 'parkour') for z in (1.8, 3.6)]
    D.est['Les Arenes'] += 1
def cupula_real(D, v, y):
    """Cúpula marcada en OSM: tambor con ventanas, media naranja y linterna."""
    p = v[0]; c, d, L, w, W = ejes(p); r = math.sqrt(p.area/math.pi); k = K(D, c, d, w); h = max(v[2], 6.0); t = max(h-.5*r, h*.6); g = float(D.suelo(*c)); n = 16
    k.ci('piedra', 0, 0, g-.5, y+t, r, r, n, CRE, True, capa='real'); k.ci('piedra', 0, 0, y+t, y+t+.6, r*1.06, r*1.06, n, PIE)
    for i in range(n):
        a = 2*math.pi*i/n; m = c+np.array([math.cos(a), math.sin(a)])*r*.985; j = K(D, m, (-math.sin(a), math.cos(a)), (math.cos(a), math.sin(a))); j.ci('piedra', 0, .1, y+max(t-r*.9, t*.5), y+t, r*.05+.08, r*.05+.06, 6, PIE, False, 'detalle')
    k.cupula('losa', 0, 0, y+t+.6, r*.98, r*1.02, (.62,.60,.52)); D.est['cúpulas reales'] += 1
def colom(D, v, y):
    """Monument a Colom: 57 m; pedestal octogonal con leones, columna de hierro, capitel, esfera y la figura señalando."""
    c = np.array(v[0].centroid.coords[0]); k = K(D, c, (1, 0), (0, 1)); H = 57.0
    for i, (r, h) in enumerate(((13.5, .5), (12.6, 1.0), (11.7, 1.5), (10.8, 2.0))): k.ci('piedra', 0, 0, y-.6, y+h, r, r, 20, PIE, False, capa='real'); D.choque('real', [(c[0]+r*math.cos(t), yy, c[1]+r*math.sin(t)) for t in np.linspace(0, 6.2832, 17)[:-1] for yy in (y-.6, y+h)])
    k.ci('piedra', 0, 0, y+2, y+6.4, 5.4, 5.0, 8, PIE); k.ci('piedra', 0, 0, y+6.4, y+7.0, 5.6, 5.6, 8, PIE); k.ci('piedra', 0, 0, y+7, y+13, 3.6, 3.3, 8, CRE); k.ci('piedra', 0, 0, y+13, y+13.8, 4.2, 4.2, 8, PIE)
    for i in range(8):
        t = 2*math.pi*(i+.5)/8; m = np.array([math.cos(t), math.sin(t)]); j = K(D, c+m*8.6, m, (-m[1], m[0])); j.bx('piedra', 0, 0, y+2, y+3.0, 3.0, 1.5, PIE); j.bx('hierro', -.1, 0, y+3.0, y+3.9, 2.0, .75, BRO); j.ci('hierro', 1.0, 0, y+3.5, y+4.6, .52, .40, 8, BRO); [j.bx('hierro', a, b, y+3.0, y+3.5, .34, .22, BRO, False) for a in (-.9, 1.1) for b in (-.28, .28)]      # leones
        j2 = K(D, c+m*4.6, m, (-m[1], m[0])); j2.ci('hierro', 0, 0, y+7, y+9.4, .42, .22, 6, BRO); j2.ci('hierro', 0, 0, y+9.4, y+9.9, .20, .18, 6, BRO)
    k.ci('hierro', 0, 0, y+13.8, y+17, 2.0, 1.5, 12, BRO); k.ci('hierro', 0, 0, y+17, y+42, 1.35, 1.10, 14, BRO); k.ci('hierro', 0, 0, y+26, y+26.7, 1.6, 1.6, 14, BRO)
    for z in np.arange(15.5, 42, 2.0): k.ci('hierro', 0, 0, y+z-.16, y+z, 1.95, 1.95, 10, BRO, True, 'detalle', 'parkour')      # anillos: se trepa por la columna
    k.ci('hierro', 0, 0, y+42, y+44.6, 1.2, 2.5, 12, BRO); k.ci('hierro', 0, 0, y+44.6, y+45.1, 2.9, 2.9, 12, BRO); k.ci('hierro', 0, 0, y+45.1, y+47.2, 1.2, 1.5, 12, BRO); k.cupula('hierro', 0, 0, y+47.2, 1.5, 1.7, BRO, 12, False)
    e = K(D, c, *_mirando(D)); z = y+48.8; [e.ci('hierro', 0, b, z, z+3.4, .34, .42, 8, BRO) for b in (-.42, .42)]; e.ci('hierro', 0, 0, z+3.0, z+6.0, 1.0, .72, 8, BRO); e.ci('hierro', 0, 0, z+6.2, z+7.4, .46, .40, 8, BRO); e.bx('hierro', 1.35, .55, z+5.2, z+5.65, 2.7, .42, BRO); e.bx('hierro', -.1, -.9, z+3.6, z+5.6, .42, .40, BRO); D.est['Monument a Colom'] += 1
def _mirando(D):       # hacia el mar (sureste)
    b = math.radians(135); d = np.array([math.sin(b)*D.COSG-math.cos(b)*D.SENG, -(math.sin(b)*D.SENG+math.cos(b)*D.COSG)]); return d, np.array([-d[1], d[0]])
def celosia(D, v, y, H=78.4, nom='Torre de Sant Sebastià'):
    """Torre del teleférico: celosía de acero de cuatro patas; las vigas son barras de las que colgarse."""
    c, d, L, w, W = ejes(v[0]); k = K(D, c, d, w); G = (.62,.64,.66); a0 = min(L, W)*.36; hw = lambda z: a0+(2.9-a0)*min(1, z/(H-14))**.8; zs = list(np.arange(0, H-13.9, 4.6))+[H-13]
    k.bx('hormigon', 0, 0, y-.8, y+.4, a0*2+3, a0*2+3, (.8,.8,.78))
    for z0, z1 in zip(zs[:-1], zs[1:]):
        h0, h1 = hw(z0), hw(z1)
        for i, (a, b) in enumerate(((-1,-1),(1,-1),(1,1),(-1,1))):
            a2, b2 = ((-1,-1),(1,-1),(1,1),(-1,1))[(i+1) % 4]; _viga(D, k, (a*h0, y+z0, b*h0), (a*h1, y+z1, b*h1), .34, G); _viga(D, k, (a*h1, y+z1, b*h1), (a2*h1, y+z1, b2*h1), .16, G, 'parkour'); _viga(D, k, (a*h0, y+z0, b*h0), (a2*h1, y+z1, b2*h1), .13, G, 'estimado', False); _viga(D, k, (a2*h0, y+z0, b2*h0), (a*h1, y+z1, b*h1), .13, G, 'estimado', False)
    k.bx('hormigon', 0, 0, y+H-13, y+H-12.5, 9.5, 9.5, (.8,.8,.8)); [k.bx('pintada', a, b, y+H-12.5, y+H-8.4, .35, .35, G) for a in (-4, 4) for b in (-4, 4)]; k.bx('pintada', 0, 0, y+H-12.5, y+H-11.4, 8.2, 8.2, (.72,.18,.14)); k.bx('hormigon', 0, 0, y+H-8.4, y+H-7.9, 10.5, 10.5, (.8,.8,.8)); k.bx('ventana' if False else 'pintada', 0, 0, y+H-7.9, y+H-4.6, 6.4, 6.4, (.86,.86,.84)); k.bx('hormigon', 0, 0, y+H-4.6, y+H-4.2, 8, 8, (.8,.8,.8)); k.ci('hierro', 0, 0, y+H-4.2, y+H, .12, .05, 6)
    for z in np.arange(1.9, H-13, 1.9): k.bx('hierro', 0, -hw(z), y+z-.08, y+z, 1.1, .16, (.5,.5,.5), True, 'detalle', 'parkour')
    for z in np.arange(1.9, H-12.6, 1.9): k.bx('hierro', 0, hw(z)-.2, y+z-.08, y+z, 1.1, .16, (.5,.5,.5), True, 'detalle', 'parkour')
    D.est[nom] += 1
def _viga(D, k, p, q, g, col, capa='real', ch=True):
    A, B = np.array([*k.P(p[0], p[2]), p[1]]), np.array([*k.P(q[0], q[2]), q[1]]); A, B = A[[0, 2, 1]], B[[0, 2, 1]]; d = (B-A)/np.linalg.norm(B-A); e = np.cross(d, (0, 1, 0)); e = e/np.linalg.norm(e) if np.linalg.norm(e) > .05 else np.array([1., 0, 0]); f = np.cross(d, e)
    vs = [tuple(o+e*a*g/2+f*b*g/2) for o in (A, B) for a, b in ((-1,-1),(1,-1),(1,1),(-1,1))]; T = [t for i in range(4) for t in ((i, (i+1) % 4, 4+i), ((i+1) % 4, 4+(i+1) % 4, 4+i))]; m = (A+B)/2; D.add((D.sec(m[0], m[2]), capa, 'base', 'hierro'), vs, T, col)
    if ch: D.choque(capa, vs)
def rellotge(D, v, y):
    """Torre del Rellotge: el antiguo faro del puerto, blanco, con reloj en cada cara."""
    c, d, L, w, W = ejes(v[0]); k = K(D, c, d, w); k.bx('piedra', 0, 0, y-.6, y+3.6, L, W, PIE, capa='real'); l = min(L, W)*.62; k.bx('blanco', 0, 0, y+3.6, y+15, l, l, (1,.98,.94)); k.bx('piedra', 0, 0, y+15, y+15.5, l+1.2, l+1.2, PIE); k.ci('blanco', 0, 0, y+15.5, y+17.4, l*.38, l*.38, 8, (1,1,1)); k.ci('teja', 0, 0, y+17.4, y+19, l*.45, .05, 8, (.4,.45,.5))
    for s in (-1, 1):
        for g in (0, 1): f = (lambda a, b: (b, a)) if g else (lambda a, b: (a, b)); k.bx('piedra', *f(0, s*(l/2+.03)), y+11.6, y+13.8, 2.2, .10, PIE, False, 'detalle', gir=g == 1); k.bx('pintada', *f(0, s*(l/2+.1)), y+11.8, y+13.6, 1.8, .06, (.96,.95,.9), False, 'detalle', gir=g == 1); k.bx('pintada', *f(0, s*(l/2+.15)), y+12.7, y+13.5, .10, .05, (.08,.08,.08), False, 'detalle', gir=g == 1); k.bx('pintada', *f(.3, s*(l/2+.15)), y+12.66, y+12.76, .6, .05, (.08,.08,.08), False, 'detalle', gir=g == 1)
    _agarres(k, l, l, y+3.6, y+15, PIE, 1.9, 1.6); D.est['Torre del Rellotge'] += 1
def mila(D, v, y):
    """La Pedrera, encima de la fachada ondulada real: cornisas gruesas en ola y los guerreros y torres de escalera de la azotea."""
    p = v[0]; top = y+v[2]; r = p.buffer(-3.2); rn = np.random.RandomState(5); hechos = []
    if r.is_empty: return
    x0, z0, x1, z1 = r.bounds; t = 0
    while len(hechos) < 34 and t < 4000:
        t += 1; q = np.array([rn.uniform(x0, x1), rn.uniform(z0, z1)]); gr = len(hechos) < 6
        if not r.contains(Point(q).buffer(1.8 if gr else .7)) or any(math.dist(q, o) < (9 if gr else 3.0)+.0 for o in hechos): continue
        hechos.append(q); k = K(D, q, (1, 0), (0, 1))
        if gr: [k.ci('piedra' if i % 2 else 'trencadis', 0, 0, top+z, top+z+dz, a, b, 10, (1,.97,.90)) for i, (z, dz, a, b) in enumerate(((0, 1.8, 1.7, 1.5), (1.8, 1.2, 1.5, 1.75), (3.0, 1.6, 1.75, 1.1), (4.6, .9, 1.1, .5)))]; k.bx('piedra', 0, 0, top+5.4, top+7.0, .3, .3, CRE); k.bx('piedra', 0, 0, top+6.0, top+6.35, 1.2, .3, CRE); k.bx('piedra', 0, 0, top+6.0, top+6.35, .3, 1.2, CRE)
        else: k.ci('piedra', 0, 0, top, top+2.2, .34, .46, 6, (.86,.72,.55)); k.ci('piedra', 0, 0, top+2.2, top+3.0, .60, .48, 6, (.88,.75,.58)); k.ci('piedra', 0, 0, top+3.0, top+3.5, .48, .06, 6, (.88,.75,.58))
    D.est['guerreros de La Pedrera'] += len(hechos)
def pieza(D, v, nom, y):
    """True si el volumen queda hecho entero aquí."""
    t = v[5]
    UNI = {'torres venecianes': veneciana, 'arenas de barcelona': arenas, 'monument a colom': colom, 'torre de sant sebastià': celosia, 'torre del rellotge': rellotge}
    if nom in UNI:       # una sola vez por edificio, aunque OSM lo parta en trozos: con la planta de todos juntos
        if not hasattr(D, 'HECHOS'): D.HECHOS = {}
        g = D.HECHOS.setdefault(nom, [])
        if any(q.distance(v[0]) < 1.5 for q in g): return True
        tr = [v[0]]; ot = [w for w in D.base0+D.alto_v if w is not v and w[0].distance(v[0]) < 60 and (w[5].get('name') or (D.bl[w[6]][1].get('name') if w[6] >= 0 else '') or '').lower() == nom]
        for _ in range(6): tr += [w[0] for w in ot if w[0] not in tr and any(w[0].distance(q) < 1.5 for q in tr)]
        P_ = unary_union([q.buffer(.05) for q in tr]); P_ = max(P_.geoms, key=lambda q: q.area) if hasattr(P_, 'geoms') else P_; g.append(P_); w = list(v); w[0] = Polygon(P_.exterior).simplify(.1); b_ = np.array(w[0].exterior.coords); UNI[nom](D, w, float(np.median(D.suelo(b_[:, 0], b_[:, 1])))); return True
    if _ascensor(D, v): c = np.array(v[0].centroid.coords[0]); q = K(D, c, (1, 0), (0, 1)); q.ci('blanco', 0, 0, y-.6, y+20, 3.2, 3.2, 16, (.9,.92,.95), True, capa='real'); q.ci('hormigon', 0, 0, y+20, y+20.6, 5.2, 5.2, 16, (.8,.8,.8)); [q.ci('hierro', 0, 0, y+z-.16, y+z, 3.6, 3.6, 16, (.6,.6,.62), True, 'detalle', 'parkour') for z in np.arange(2, 20, 2.0)]; return True
    import palau
    if palau.esta(D) is not None and palau.esta(D).contains(v[0].centroid):      # el Palau Nacional va entero y a medida, con sus torres y cúpulas
        if not hasattr(D, 'PALHECHO'): D.PALHECHO = True; palau.palacio(D)
        return True
    import estacion
    if estacion.casa(D, v): return True      # la antigua estación de Torrevieja
    import fira
    if fira.es(D, v): return True      # los palacios de la Fira, también a medida
    if nom == "font de la plaça d'espanya": return True      # la hace extra()
    for i, (la, lo) in enumerate(PAVS):
        if _cerca(D, v[0].centroid, la, lo, 13):       # todas las partes del pabellón se hacen de una vez, con su contorno entero
            w = list(v); w[0] = unary_union([o[0].buffer(.05) for o in D.base0+D.alto_v if _cerca(D, o[0].centroid, la, lo, 13)]).convex_hull; _pavello(D, w, y, i == 1); return True
    if nom == 'casa milà': mila(D, v, y)
    if nom == 'palau nacional' or t.get('building:part') == 'dome':
        if any(w is not v and (w[5].get('building:part') == 'dome' or w[5].get('roof:shape') == 'dome') and w[0].area > 2*v[0].area and w[0].buffer(1).contains(v[0].centroid) for w in D.base0+D.alto_v): return True      # es la linterna de una cúpula mayor
        if t.get('building:part') == 'dome' or t.get('roof:shape') == 'dome': cupula_real(D, v, y); return True
    return False
def _el(D, *n):
    return [(e, [D.xz(p).buffer(0) for p in D.polys(e)]) for e in D.E if e.get('tags', {}).get('name', '') in n]
def extra(D):
    """Monumentos que no son edificios."""
    import palau, estacion; palau.cascadas(D); estacion.monta(D)
    dentro = lambda c: D.zona.buffer(-3).contains(Point(c)); hechos = set()
    for e, ps in _el(D, 'Font Màgica de Montjuïc'):
        if not ps or not dentro(ps[0].centroid): continue
        p = max(ps, key=lambda q: q.area); c, d, L, w, W = ejes(p); b = np.array(p.exterior.coords); y = float(np.max(D.suelo(b[:, 0], b[:, 1])))-.35; k = K(D, c, d, w); n = 36; el = lambda f, t: k.P(L/2*f*math.cos(t), W/2*f*math.sin(t))      # por el borde más alto: si no, el terreno asomaba dentro del agua
        for f0, h, ag in ((.96, .75, .55), (.62, 1.7, 1.5), (.30, 3.0, 2.8)):        # tres tazas ovaladas en escalera
            for i in range(n):
                t0, t1 = 2*math.pi*i/n, 2*math.pi*(i+1)/n; A, B = el(f0, t0), el(f0, t1); m = (A+B)/2; u = (B-A)/math.dist(A, B); D.caja('real', 'base', 'piedra', (m[0], y+h/2-1.4, m[1]), (math.dist(A, B)+.15, h+2.8, .8), tuple(u), PIE, True)
            P_ = Polygon([el(f0, 2*math.pi*i/n) for i in range(n)]); vv, tr = D.tria(P_); D.add((D.sec(*c), 'real', 'base', 'aigua'), [(a[0], y+ag, a[1]) for a in vv], tr, (1,1,1)); D.choque('real', [(q[0], yy, q[1]) for i in range(16) for q in [el(f0-.02, 2*math.pi*i/16)] for yy in (y-.6, y+ag-.35)])
        for f0, h, m_ in ((.80, 4.0, 40), (.46, 8.0, 26), (.16, 15.0, 11), (0, 22.0, 1)):       # chorros
            for i in range(m_): q = el(f0, 2*math.pi*i/m_); _chorro(D, q, y+.4, h, i)
        D.est['Font Màgica'] += 1
    for e, ps in _el(D, 'Les Quatre Columnes'):
        for p in ps:
            c = np.array(p.centroid.coords[0]); k = K(D, c, (1, 0), (0, 1)); y = float(D.suelo(*c))
            if not dentro(c): continue
            k.bx('piedra', 0, 0, y-.6, y+1.4, 3.2, 3.2, CRE, capa='real'); k.ci('piedra', 0, 0, y+1.4, y+17.6, 1.22, 1.02, 16, CRE, capa='real'); k.ci('piedra', 0, 0, y+1.4, y+2.0, 1.5, 1.3, 16, CRE); k.bx('piedra', 0, 0, y+18.2, y+18.9, 3.0, 2.6, CRE); [k.ci('piedra', a, b, y+17.4, y+18.2, .5, .5, 10, CRE) for a in (-1.05, 1.05) for b in (-.75, .75)]
            for z in np.arange(3.6, 17.5, 2.0): k.ci('piedra', 0, 0, y+z-.16, y+z, 1.45, 1.45, 12, CRE, True, 'detalle', 'parkour')
            D.est['Les Quatre Columnes'] += 1
    for e, ps in _el(D, "Font de la Plaça d'Espanya"):
        for p in ps[:1]:
            import fira; fira.fuente_espanya(D, p)
    b_ = _el(D, 'Banc del Park Güell'); [_banc(D, e) for e, ps in b_]
    if b_: _hipostila(D, [e for e, _ in b_])
    for e, _ in _el(D, 'El Drac'): _drac(D, e)
def _espanya(D, p):
    c = np.array(p.centroid.coords[0]); y = float(D.suelo(*c)); k = K(D, c, (1, 0), (0, 1)); R = math.sqrt(p.area/math.pi)
    k.ci('piedra', 0, 0, y+.2, y+4.5, 6.2, 5.6, 12, PIE, capa='real'); k.ci('piedra', 0, 0, y+4.5, y+5.1, 6.4, 6.4, 12, PIE); k.ci('piedra', 0, 0, y+5.1, y+21, 3.2, 2.9, 12, CRE)
    for i in range(3):
        t = 2*math.pi*i/3+.5; m = np.array([math.cos(t), math.sin(t)]); j = K(D, c+m*4.9, m, (-m[1], m[0])); j.bx('piedra', 0, 0, y+.2, y+6.2, 4.2, 5.6, PIE); [j.ci('piedra', .6, b, y+6.2, y+17, .55, .48, 12, CRE) for b in (-1.7, 1.7)]; j.bx('piedra', 0, 0, y+17, y+18.4, 3.6, 5.2, PIE); j.ci('pintada', .3, 0, y+18.4, y+21.4, .75, .4, 8, BRO); j.ci('pintada', .3, 0, y+21.4, y+22.2, .32, .28, 8, BRO)
        g = K(D, c+m*(R*.62), m, (-m[1], m[0])); g.bx('piedra', 0, 0, y+.2, y+2.2, 2.4, 3.6, PIE); [g.ci('pintada', 0, b, y+2.2, y+4.0, .62, .3, 7, BRO) for b in (-.9, .5)]
        [j.bx('piedra', 2.2, 0, y+z-.18, y+z, .34, 2.2, PIE, True, 'detalle', 'parkour') for z in (2., 4., 6.)]
    k.ci('piedra', 0, 0, y+21, y+22.4, 4.0, 4.0, 12, PIE); k.ci('pintada', 0, 0, y+22.4, y+24.4, 1.0, 2.6, 12, BRO); k.ci('pintada', 0, 0, y+24.4, y+25, 2.8, 2.8, 12, BRO); k.ci('neon' if False else 'pintada', 0, 0, y+25, y+28, 1.2, .1, 8, (.95,.55,.15)); D.est["Monument de la Plaça d'Espanya"] += 1
def _banc(D, e):
    """El banco ondulado de trencadís, por su línea real."""
    from shapely.geometry import LineString
    g = e.get('geometry') or []
    if len(g) < 2: return
    l = D.xz(LineString([D.plano(p['lat'], p['lon']) for p in g])); n = max(1, int(l.length/.9)); q = [np.array(l.interpolate(i/n, True).coords[0]) for i in range(n+1)]
    for a, b in zip(q[:-1], q[1:]):
        m = (a+b)/2; L = math.dist(a, b)
        if L < .05 or not D.zona.contains(Point(m)): continue
        u = (b-a)/L; w = np.array([-u[1], u[0]]); y = float(D.suelo(*m)); D.caja('real', 'base', 'trencadis', (m[0], y+.22, m[1]), (L+.1, .46, .62), tuple(u), (1,1,1), True); D.caja('real', 'base', 'trencadis', (m[0]+w[0]*.34, y+.55, m[1]+w[1]*.34), (L+.1, 1.12, .20), tuple(u), (1,1,1), True)
    D.est['metros del banc de Gaudí'] += int(l.length)
def _drac(D, e):
    g = (e.get('geometry') or [e])[0]; q = D.xz(Point(*D.plano(g['lat'], g['lon']))); c = np.array([q.x, q.y]); y = float(D.suelo(*c)); d, w = _mirando(D); k = K(D, c, d, w); T = 'trencadis'
    k.bx('piedra', 0, 0, y-.4, y+.5, 3.6, 2.2, PIE)
    for i, (a, r, z) in enumerate(((1.35, .24, 1.0), (.95, .34, .98), (.5, .44, .92), (0, .50, .88), (-.5, .42, .85), (-1.0, .28, .80), (-1.5, .15, .74), (-1.9, .08, .72))): k.ci(T, a, .12*math.sin(a*2.4), y+z-r*.8, y+z+r*.7, r, r*.62, 8, (1,1,1))
    [k.bx(T, a, b, y+.5, y+.85, .22, .5, (1,1,1), False) for a in (.75, -.65) for b in (-.55, .55)]; D.est['El Drac'] += 1

def _cerca(D, p, la, lo, r): q = D.xz(Point(*D.plano(la, lo))); return p.distance(q) < r
def _pavello(D, v, y, torre):
    """Pabellones de la entrada del Park Güell: piedra rústica con cenefa de trencadís y tejado ondulado como de azúcar."""
    if not hasattr(D, 'PAV'): D.PAV = []
    if any(q.distance(v[0]) < 6 for q in D.PAV): return
    D.PAV.append(v[0]); p = v[0]; c, d, L, w, W = ejes(p); k = K(D, c, d, w); g = float(D.suelo(*c)); L, W = min(L, 15), min(W, 11); r = min(L, W)/2; B = (.98,.96,.90); M = (.80,.58,.40)
    k.bx('mamposteria', 0, 0, g-.8, g+6.4, L-r, W, M, capa='real'); [k.ci('mamposteria', s*(L/2-r/2), 0, g-.8, g+6.4, r, r, 16, M, True, capa='real') for s in (-1, 1)]
    for z in (3.4, 6.4): k.bx('trencadis', 0, 0, g+z, g+z+.7, L-r, W+.5, (1,1,1)); [k.ci('trencadis', s*(L/2-r/2), 0, g+z, g+z+.7, r+.25, r+.25, 16, (1,1,1)) for s in (-1, 1)]
    for s in (-1, 1): [k.arco(a, s*(W/2), g+z, 1.2, 1.9, 'trencadis', (1,1,1), 'pintada', .2) for a in (-(L-r)*.3, 0, (L-r)*.3) for z in (1.0, 4.2)]
    for i, (f, z) in enumerate(((1.0, 0), (.86, 1.0), (.62, 1.9), (.34, 2.5))): k.bx('trencadis', 0, 0, g+7.1+z, g+7.1+z+1.05, (L-r)*f+r*f*.9, W*f, B); [k.ci('trencadis', s*(L/2-r/2)*f, 0, g+7.1+z, g+7.1+z+1.05, r*f, r*f*.86, 16, B) for s in (-1, 1)]
    [k.ci('trencadis', s*L*.24, 0, g+10.2, g+11.6, .55, .45, 8, (.85,.45,.35)) or k.cupula('trencadis', s*L*.24, 0, g+11.6, .9, .8, (.80,.28,.22), 10, False) for s in (-1, 1)]
    if torre:       # la torre de cuadros azules y blancos con la cruz de cuatro brazos
        a = L*.30
        for i in range(10): k.ci('trencadis', a, 0, g+9+i*1.7, g+10.7+i*1.7, 1.5-i*.07, 1.43-i*.07, 10, (.45,.62,.86) if i % 2 else (1,1,1)); k.ci('piedra', a, 0, g+10.5+i*1.7, g+10.7+i*1.7, 1.95-i*.07, 1.95-i*.07, 10, PIE, True, 'detalle', 'parkour')
        k.ci('trencadis', a, 0, g+26, g+27.6, .9, .1, 8, (1,1,1)); k.bx('piedra', a, 0, g+27, g+30, .3, .3, B); k.bx('piedra', a, 0, g+28.2, g+28.6, 1.7, .3, B); k.bx('piedra', a, 0, g+28.2, g+28.6, .3, 1.7, B)
    D.est['pavellons del Park Güell'] += 1
def _hipostila(D, es):
    """Sala hipóstila: columnas dóricas bajo el borde de la plaza, donde el terreno real baja."""
    from shapely.geometry import LineString
    L_ = [D.xz(LineString([D.plano(p['lat'], p['lon']) for p in e['geometry']])) for e in es if len(e.get('geometry') or []) > 1]
    if not L_: return
    T = unary_union(L_); ce = np.array(T.convex_hull.centroid.coords[0]); hu = T.convex_hull; ya = float(np.median(D.suelo(np.array(hu.exterior.coords)[:, 0], np.array(hu.exterior.coords)[:, 1]))); B = hu.exterior; N = int(B.length/3.4); hecho = 0
    for fila, sal in enumerate((2.2, 5.6)):
        for i in range(N):
            q = np.array(B.interpolate(i/N, True).coords[0]); o = q-ce; o = o/np.linalg.norm(o); m = q+o*sal; g = float(D.suelo(*m))
            if ya-g < 3.2 or not D.zona.buffer(-3).contains(Point(m)) or D.OCB.distance(Point(m)) < 1.4: continue
            k = K(D, m, o, (-o[1], o[0])); k.ci('trencadis', 0, 0, g-.5, g+1.8, .66, .62, 14, (1,1,1)); k.ci('piedra', 0, 0, g+1.8, ya-1.0, .62, .52, 14, CRE); k.ci('piedra', 0, 0, ya-1.0, ya-.55, .55, 1.0, 14, CRE); k.bx('piedra', 0, 0, ya-.55, ya-.2, 2.1, 2.1, CRE); k.bx('piedra', -.6, 0, ya-.2, ya+.05, 4.6, 3.9, CRE); hecho += 1
    D.est['columnas de la sala hipóstila'] += hecho

def _chorro(D, q, y, h, i):
    """Chorro fino que se abre arriba y cae en gotas."""
    a = i*2.4; C = (.72,.84,.92); D.prisma('ambiente', 'detalle', 'agua', (q[0], y, q[1]), .05+h*.004, .035, h, 5, C)
    for k in range(5): t = a+k*1.2566; z = h*(.62+.07*(k % 3)); D.prisma('ambiente', 'detalle', 'agua', (q[0]+math.cos(t)*(.14+h*.011), y+z*.55, q[1]+math.sin(t)*(.14+h*.011)), .02, .035+h*.002, z*.42, 4, C)
PAVS = ((41.41356, 2.15319), (41.41342, 2.15297))      # los dos pabellones de la entrada del Park Güell
ALTO = {'arenas de barcelona': 17.0}
SOLOS = ('torres venecianes', 'arenas de barcelona', 'monument a colom', 'torre de sant sebastià', 'torre del rellotge', "font de la plaça d'espanya", 'casa del guarda', 'casa milà')
def nombre(D, v): return (v[5].get('name') or (D.bl[v[6]][1].get('name') if v[6] >= 0 else '') or '').lower()
def prepara(D):
    """Antes de levantar nada: los volúmenes que se hacen a mano no llevan casetas, chimeneas ni caminos de azotea encima."""
    for v in D.base0+D.alto_v:
        n = nombre(D, v); t = v[5]; asc = _ascensor(D, v) or any(_cerca(D, v[0].centroid, *q, 13) for q in PAVS)
        if not (n in SOLOS or t.get('roof:shape') == 'dome' or t.get('building:part') == 'dome' or asc): continue
        if n in ALTO: v[2] = ALTO[n]
        if _ascensor(D, v): v[2] = 21.0
        if n != 'casa milà': v[3] = 99.0
        v[9] = True
def _ascensor(D, v): return v[0].area < 260 and _cerca(D, v[0], 41.3757525, 2.1492608, 3)      # el ascensor del mirador de Les Arenes
# ---------------------------------------------------------------- segunda tanda: Sant Pau, Tibidabo, Palau de la Música, castillo y anilla olímpica
def _recinto(D):
    if not hasattr(D, 'SANTPAU'):
        ps = [D.xz(p).buffer(0) for e in D.E if e.get('tags', {}).get('name') == 'Sant Pau Recinte Modernista' for p in D.polys(e)]; D.SANTPAU = unary_union(ps) if ps else Polygon()
    return D.SANTPAU
def aspecto(D, v, nom):
    """Material y color propios de algunos edificios que sí llevan la fachada normal. None = el de siempre."""
    r = _recinto(D)
    if not r.is_empty and r.contains(v[0].centroid): return 'rajola', (1.0,.86,.74)
    if nom.startswith('palau de la música'): return 'rajola', (1.0,.80,.66)
    if v[5].get('building') == 'stadium' or 'estadi olímpic' in nom: return 'piedra', (.94,.84,.66)
    return None
def _coronas(D):
    """Sant Pau: cúpulas de cerámica y torrecillas sobre los pabellones reales; en el más cercano a la entrada, la torre del reloj."""
    r = _recinto(D)
    if r.is_empty: return
    B = [v for v in D.base0 if v[0].area > 220 and r.contains(v[0].centroid) and v[3] == 0]
    if not B: return
    sur = D.xz(Point(*D.plano(41.4113, 2.1744))); pr = min(B, key=lambda v: v[0].distance(sur))
    for v in B:
        c, d, L, w, W = ejes(v[0]); q = v[0].representative_point(); t = v[8]+v[2]; pp = v is pr; R = min(W*.24, 5.5); m = np.array(v[0].centroid.coords[0]) if v[0].buffer(-R).contains(v[0].centroid) else np.array([q.x, q.y])
        if not v[0].buffer(-R*.6).contains(Point(m)): continue
        k = K(D, m, d, w); i = v[7] % 3; C = ((.90,.62,.30), (.35,.58,.45), (.80,.40,.28))[i]
        if pp:
            k.bx('ladrillo', 0, 0, t, t+12, 6.4, 6.4, MAO); k.bx('piedra', 0, 0, t+12, t+12.8, 7.4, 7.4, PIE)
            for s in (-1, 1): k.bx('pintada', 0, s*3.28, t+7.4, t+10.2, 2.8, .1, (.96,.95,.9), False); k.bx('pintada', 0, s*3.36, t+8.7, t+9.9, .14, .06, (.1,.1,.1), False); k.bx('pintada', .5, s*3.36, t+8.65, t+8.8, 1.0, .06, (.1,.1,.1), False)
            k.ci('ladrillo', 0, 0, t+12.8, t+18, 2.4, 2.2, 8, MAO); k.ci('trencadis', 0, 0, t+18, t+29, 2.5, .15, 8, (.95,.80,.50)); _agarres(k, 6.4, 6.4, t, t+12, PIE)
        else: k.ci('ladrillo', 0, 0, t, t+3.2, R, R, 12, MAO); k.ci('piedra', 0, 0, t+3.2, t+3.7, R+.35, R+.35, 12, PIE); k.cupula('trencadis', 0, 0, t+3.7, R, R*1.05, C, 14)
        for a in (-1, 1):
            for b in (-1, 1):
                z = c+d*a*(L/2-1.6)+w*b*(W/2-1.6)
                if v[0].buffer(-.9).contains(Point(z)): j = K(D, z, d, w); j.ci('ladrillo', 0, 0, t, t+3.4, .95, .95, 8, MAO); j.ci('trencadis', 0, 0, t+3.4, t+6.6, 1.15, .06, 8, C)
        D.est['pabellones de Sant Pau'] += 1
def sagratcor(D, v, y):
    """Temple del Sagrat Cor (Tibidabo): cripta de piedra tostada, iglesia clara con cinco torres y la figura de brazos abiertos."""
    c, d, L, w, W = ejes(v[0]); k = K(D, c, d, w); L, W = min(L, 40.), min(W, 34.); TO, CL = (.80,.64,.46), (.93,.91,.86)
    k.bx('piedra', 0, 0, y-2, y+13, L, W, TO, capa='real'); k.bx('piedra', 0, 0, y+13, y+13.8, L+1.2, W+1.2, CL); l = min(L, W)*.80
    for s in (-1, 1):
        for a in (-L*.3, 0, L*.3): k.arco(a, s*W/2, y+.2, 4.0, 8.0, 'piedra', CL, 'pintada', .5)
        for b in (-W*.28, W*.28): k.arco(b, s*L/2, y+.2, 3.4, 7.0, 'piedra', CL, 'pintada', .5, gir=True)
    k.bx('piedra', 0, 0, y+13.8, y+32, l, l*.62, CL, capa='real'); k.bx('piedra', 0, 0, y+13.8, y+32, l*.62, l, CL, capa='real')
    for s in (-1, 1):
        k.arco(0, s*l/2, y+15, 5.0, 11, 'piedra', CL, 'pintada', .6); k.arco(0, s*l/2, y+15, 5.0, 11, 'piedra', CL, 'pintada', .6, gir=True)
        for b in (-1, 1): k.bx('piedra', s*l*.38, b*l*.38, y+13.8, y+36, 4.6, 4.6, CL); k.ci('piedra', s*l*.38, b*l*.38, y+36, y+40, 2.2, 2.0, 8, CL); k.ci('piedra', s*l*.38, b*l*.38, y+40, y+49, 2.3, .1, 8, (.80,.76,.68))
    k.ci('piedra', 0, 0, y+32, y+45, 6.6, 6.0, 8, CL); k.ci('piedra', 0, 0, y+45, y+46, 7.2, 7.2, 8, CL); k.ci('piedra', 0, 0, y+46, y+57, 5.4, 1.7, 8, (.86,.82,.74)); k.ci('piedra', 0, 0, y+57, y+58, 2.3, 2.3, 8, CL)
    e = K(D, c, *_mirando(D)); z = y+58; e.ci('hierro', 0, 0, z, z+5.4, 1.0, .75, 8, (.95,.80,.45)); e.ci('hierro', 0, 0, z+5.6, z+7, .48, .4, 8, (.95,.80,.45)); [e.bx('hierro', .25, s*1.9, z+4.6, z+5.1, .5, 2.6, (.95,.80,.45)) for s in (-1, 1)]
    _agarres(k, L, W, y, y+13, CL); [k.ci('piedra', 0, 0, y+32+t-.18, y+32+t, 6.9, 6.9, 8, CL, True, 'detalle', 'parkour') for t in np.arange(2, 13, 2.)]; [k.bx('piedra', l*.31+.15, 0, y+13.8+t-.18, y+13.8+t, l*.4, 2.0, CL, True, 'detalle', 'parkour') for t in np.arange(2, 18, 2.)]; D.est['Temple del Tibidabo'] += 1
def fuerte(D, v, y):
    """Murallas de piedra de Montjuïc sin ventanas, con garitas en las esquinas y pretil."""
    p = v[0].simplify(.3); q = np.array(p.exterior.coords); g = float(D.suelo(q[:, 0], q[:, 1]).min())-.8; h = max(v[2], 5.0); t = y+h; ST = (.90,.80,.64)
    for r in D.anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            L = math.dist(a, b)
            if L < .1: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if not p.contains(Point((a+b)/2+n*.05)) else -n; D.pared('real', 'montjuic', a, b, g, t, t, n, ST)
            if L > 1: m = (a+b)/2-n*.3; D.caja('estimado', 'detalle', 'montjuic', (m[0], t+.5, m[1]), (L, 1.0, .6), tuple(u), ST, True)
            for z in np.arange(g+2.4, t-.6, 2.0):
                if L > 4: m = (a+b)/2+n*.12; D.caja('parkour', 'detalle', 'piedra', (m[0], z, m[1]), (min(L*.5, 6), .18, .34), tuple(u), PIE, True)
    vv, tr = D.tria(p); [D.add((D.sec(*vv[list(i)].mean(0)), 'real', 'base', 'losa'), [(vv[j][0], t, vv[j][1]) for j in i], [(0,1,2)], (1,.95,.85)) for i in tr]
    for o in D.convexos(p): D.choque('real', [(a[0], yy, a[1]) for a in o for yy in (g, t)])
    D.est['murallas del castillo'] += 1
def calatrava(D, c):
    """Torre de Calatrava: 136 m, blanca, con el aro inclinado y la aguja."""
    y = float(D.suelo(*c)); k = K(D, c, *_mirando(D)); B = (.96,.96,.97); P = []
    k.ci('trencadis', 0, 0, y-.5, y+2.4, 8.5, 7.5, 16, (1,1,1))
    for i in range(23): t = i/22; P.append((-9*math.sin(t*math.pi*.62)*(1-t*.55), y+2+t*86, 0.0))
    for a, b in zip(P[:-1], P[1:]): _viga(D, k, a, b, 3.4-1.6*(a[1]-y)/90, B, 'real')
    for i in range(20): a0, a1 = math.radians(200+i*13), math.radians(213+i*13); f = lambda t: (4+15*math.cos(t), y+72+19*math.sin(t), 5*math.cos(t)); _viga(D, k, f(a0), f(a1), 1.7, B)
    _viga(D, k, P[-1], (P[-1][0]+1, y+136, 0), .9, B); _viga(D, k, (-9, y+60, 0), (-11, y+62, 0), 1.2, B)
    for z in np.arange(4, 86, 2.0): t = (z-2)/86; x = -9*math.sin(t*math.pi*.62)*(1-t*.55); k.bx('hierro', x+1.9, 0, y+z-.1, y+z, .5, 1.6, (.6,.6,.62), True, 'detalle', 'parkour')
    D.est['Torre de Calatrava'] += 1
def santjordi(D, v, y):
    """Palau Sant Jordi: muros bajos y la gran cubierta curva."""
    c, d, L, w, W = ejes(v[0]); k = K(D, c, d, w); g = float(D.suelo(*c)); k.bx('hormigon', 0, 0, g-1, g+13, L, W, (.92,.90,.86), capa='real'); [k.arco(a, s*W/2, g+.5, 6, 9, 'hormigon', (1,1,1), 'pintada', .8) for s in (-1, 1) for a in np.arange(-L/2+8, L/2-6, 10)]
    for i in range(6): t0, t1 = math.radians(i*14), math.radians((i+1)*14); f = math.cos(t0); k.bx('chapa' if False else 'hierro', 0, 0, g+13+22*math.sin(t0)*.9, g+13+22*math.sin(t1)*.9, L*(.35+.63*f), W*(.25+.73*f), (.50,.53,.58))
    D.est['Palau Sant Jordi'] += 1
def musica(D, v, y):
    """Palau de la Música: columnas de mosaico, arcos de ladrillo y remates con cúpula sobre la fachada."""
    p = v[0]; t = y+v[2]; q = np.array(p.exterior.coords)
    for a, b in zip(q[:-1], q[1:]):
        L = math.dist(a, b)
        if L < 9: continue
        u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if not p.contains(Point((a+b)/2+n*.1)) else -n; m = (a+b)/2; g = float(D.suelo(*(m+n)))
        if D.tope((m+n*2.5)[None])[0] > g+3: continue
        k = K(D, m, u, n); N = max(2, int(L/3.4))
        for i in range(N):
            x = -L/2+L*(i+.5)/N; k.arco(x, .02, g+5.6, L/N*.72, 6.2, 'ladrillo', (1.0,.80,.66), None, .5); k.ci('trencadis', x-L/N/2, .45, g+5.4, g+10.4, .24, .22, 10, (1,1,1)); k.ci('piedra', x-L/N/2, .45, g+10.4, g+11, .24, .44, 10, PIE)
        k.bx('piedra', 0, .5, g+5.0, g+5.4, L, 1.1, PIE); k.bx('trencadis', 0, .12, t-1.8, t-.5, L, .22, (1,1,1), False)
        for x in (-L*.36, L*.36): k.ci('ladrillo', x, -1.3, t, t+3.2, 1.1, 1.1, 10, MAO); k.cupula('trencadis', x, -1.3, t+3.2, 1.3, 1.5, (.95,.70,.55), 12)
    D.est['Palau de la Música'] += 1
_pieza1, _extra1, _prep1 = pieza, extra, prepara
def _clase(D, v):
    t = v[5]; n = nombre(D, v); b = t.get('building') or (D.bl[v[6]][1].get('building') if v[6] >= 0 else '')
    if 'sagrat cor' in n and v[0].area > 200: return 'sagratcor'
    if 'palau sant jordi' in n and v[0].area > 3000: return 'santjordi'
    if b in ('castle', 'fort', 'fortress', 'bastion') or 'castell de montjuïc' in n: return 'fuerte'
    return None
def prepara(D):
    _prep1(D); import palau, fira, estacion; _pl = [palau.esta(D)]+[q[0].buffer(1) for q in fira.plantas(D)]+estacion.solares(D)
    for v in D.base0+D.alto_v:
        if any(q is not None and q.contains(v[0].centroid) for q in _pl): v[9] = True; v[3] = 99.0; continue      # hechos a medida: sin trastos ni tiendas encima
        if aspecto(D, v, nombre(D, v)): v[9] = True      # ni obras, ni bajos abiertos, ni trastos: la fachada sigue siendo la suya
        c = _clase(D, v)
        if c: v[9] = True; v[3] = 99.0 if c != 'fuerte' else v[3]
def pieza(D, v, nom, y):
    c = _clase(D, v)
    if c == 'fuerte': fuerte(D, v, y); return True
    if c:
        if not hasattr(D, 'HECHOS2'): D.HECHOS2 = set()
        if c in D.HECHOS2: return True
        D.HECHOS2.add(c); w = max((o for o in D.base0+D.alto_v if _clase(D, o) == c), key=lambda o: o[0].area); globals()[c](D, w, y); return True
    if nom.startswith('palau de la música'): musica(D, v, y)
    return _pieza1(D, v, nom, y)
def extra(D):
    _extra1(D); _coronas(D)
    for e in D.E:
        t = e.get('tags', {}); n = t.get('name', '').lower()
        if ('calatrava' in n or 'comunicacions de montjuïc' in n or 'torre telefònica' in n) and t.get('man_made') and (e.get('geometry') or 'lat' in e):
            g = e.get('geometry') or [e]; q = D.xz(Point(*D.plano(np.mean([p['lat'] for p in g]), np.mean([p['lon'] for p in g]))))
            if D.zona.buffer(-12).contains(q) and not D.est['Torre de Calatrava']: calatrava(D, np.array([q.x, q.y]))
