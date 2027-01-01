"""Palau Nacional de Montjuïc y sus cascadas, hechos a medida.
Reales: la planta (OpenStreetMap), el sitio y la altura de cada cuerpo, torre y cúpula (láser del ICGC, CC BY 4.0) y los estanques. Estimado: el reparto de ventanas, columnas y
adornos, hecho mirando fotos libres de Wikimedia Commons. Ejes: a = a lo largo de la fachada, b = hacia la ciudad; el origen es la cúpula central."""
import math, random, numpy as np, shapely
from shapely.geometry import Polygon, Point, LineString
from shapely.ops import unary_union
O = (41.3686, 2.15347); V = (-.44698, .89455)
MU, TR, CO, CL, VI, CUP = (1.0,.92,.78), (1.06,.97,.84), (1.10,1.02,.90), (1.0,.95,.86), (.055,.075,.10), (.92,.86,.76)
def esta(D):
    if not hasattr(D, '_PAL'):
        D._PAL = None
        for e in D.E:
            if e.get('tags', {}).get('name') == 'Palau Nacional' and 'building' in e['tags']:
                p = [D.xz(q).buffer(0) for q in D.polys(e)]
                if p: D._PAL = max(p, key=lambda q: q.area).buffer(1.5)
    return D._PAL
class F:
    """Un paño de pared: s a lo largo, o hacia fuera."""
    def __init__(s, D, a, b): s.D = D; s.a, b = np.array(a, float), np.array(b, float); s.L = float(np.linalg.norm(b-s.a)); s.u = (b-s.a)/s.L; s.n = np.array([-s.u[1], s.u[0]])
    def P(s, x, o): return s.a+s.u*x+s.n*o
    def bx(s, mat, x, o0, o1, y0, y1, l, col=MU, ch=False, niv='base'): q = s.P(x, (o0+o1)/2); s.D.caja0('estimado', niv, mat, (float(q[0]), (y0+y1)/2, float(q[1])), (l, y1-y0, abs(o1-o0)), (float(s.u[0]), float(s.u[1])), col, choca=ch)
    def ex(s, mat, pts, o0, o1, col=MU, niv='base', ch=False):
        """Extruye un polígono convexo dibujado en el plano de la pared (x, alto)."""
        f = lambda p, o: (*(lambda q: (float(q[0]), float(p[1]), float(q[1])))(s.P(p[0], o)),); A, B = [f(p, o1) for p in pts], [f(p, o0) for p in pts]; n = len(pts); T = [(0, i, i+1) for i in range(1, n-1)]; c = np.mean(A+B, 0)
        for q, t in [(A, T)]+[([A[i], A[(i+1) % n], B[(i+1) % n], B[i]], [(0,1,2),(0,2,3)]) for i in range(n)]:
            nn = np.cross(np.subtract(q[t[0][1]], q[t[0][0]]), np.subtract(q[t[0][2]], q[t[0][0]])); t = t if np.dot(nn, np.subtract(np.mean(q, 0), c)) > 0 else [(i, k, j) for i, j, k in t]; s.D.add((s.D.sec(c[0], c[2]), 'estimado', niv, mat), q, t, col)
        if ch: s.D.choque('estimado', A+B)
    def arco(s, x, y, w, h, prof=.5, col=TR, vid=VI, n=10, sal=.25, partes=0):
        """Vano de medio punto con su arquivolta; partes = columnillas que lo dividen."""
        R = w/2; yc = y+h-R; pt = [(x-R, y), (x+R, y)]+[(x+R*math.cos(t), yc+R*math.sin(t)) for t in np.linspace(0, math.pi, n+1)]; s.ex('pintada', pt, -.05, .03, vid)
        for t0, t1 in zip(np.linspace(0, math.pi, n+1)[:-1], np.linspace(0, math.pi, n+1)[1:]): r = R+w*.10; s.ex('piedra', [(x+R*math.cos(t0), yc+R*math.sin(t0)), (x+r*math.cos(t0), yc+r*math.sin(t0)), (x+r*math.cos(t1), yc+r*math.sin(t1)), (x+R*math.cos(t1), yc+R*math.sin(t1))], 0, sal, col)
        for g in (-1, 1): s.bx('piedra', x+g*(R+w*.05), 0, sal, y, yc, w*.10, col)
        s.bx('piedra', x, 0, sal+.22, y+h-.1, y+h+w*.16, w*.13, CO)
        for k in range(partes): s.bx('piedra', x-R+w*(k+1)/(partes+1), 0, .2, y, yc+R*.55, .28, col)
        if partes: s.bx('piedra', x, 0, .16, yc-.16, yc+.16, w, col)
    def fronton(s, x, y, w, h, o1, col=MU, mat='mamposteria', o0=0):
        s.ex(mat, [(x-w/2, y), (x+w/2, y), (x, y+h)], o0, o1-.25, col, ch=True); s.bx('piedra', x, o0, o1+.25, y-.25, y+.2, w+.9, CO, True)
        for g in (-1, 1): s.ex('piedra', [(x+g*(w/2+.45), y+.2), (x+g*(w/2+.45), y+.65), (x, y+h+.65), (x, y+h+.2)], o0, o1+.25, CO, ch=True)
def columna(D, c, y0, y1, r, col=CO, n=10, cap=True, niv='base'):
    h = y1-y0; x, z = float(c[0]), float(c[1]); D.prisma('estimado', niv, 'piedra', (x, y0, z), r*1.35, r*1.25, h*.05, n, col); D.prisma('estimado', niv, 'piedra', (x, y0+h*.05, z), r, r*.86, h*(.84 if cap else .95), n, col, choca=True)
    if cap: D.prisma('estimado', niv, 'piedra', (x, y0+h*.89, z), r*.88, r*1.4, h*.08, n, col); D.caja0('estimado', niv, 'piedra', (x, y1-h*.015, z), (r*2.7, h*.03, r*2.7), (float(V[0]), float(-V[1])), col)
def urna(D, c, y, e, niv='base'): x, z = float(c[0]), float(c[1]); D.prisma('estimado', niv, 'piedra', (x, y, z), .42*e, .36*e, .7*e, 6, CO); D.prisma('estimado', niv, 'piedra', (x, y+.7*e, z), .2*e, .44*e, .55*e, 7, CO); D.prisma('estimado', niv, 'piedra', (x, y+1.25*e, z), .44*e, .05*e, 1.0*e, 7, CO)
def torno(D, c, P, n, mat, col, ch=True, niv='base', ej=None, giro=0.0):
    """Cuerpo de revolución (o elíptico, con ej = (ua, ub) y radios dobles): P = [(radio o (ra, rb), alto)]."""
    c = np.array(c, float); ua, ub = ej or (np.array([1., 0]), np.array([0, 1.])); R = []
    for r, y in P: ra, rb = r if isinstance(r, tuple) else (r, r); R.append([tuple(float(w) for w in (*(lambda q: (q[0], y, q[1]))(c+ua*ra*math.cos(t)+ub*rb*math.sin(t)),)) for t in giro+np.arange(n)*2*math.pi/n])
    for i in range(len(R)-1):
        for j in range(n):
            k = (j+1) % n; q = [R[i][j], R[i][k], R[i+1][k], R[i+1][j]]; nn = np.cross(np.subtract(q[2], q[0]), np.subtract(q[3], q[1])); m = np.mean(q, 0); fu = np.array([m[0]-c[0], 0, m[2]-c[1]]); pl = abs(P[i+1][1]-P[i][1]) < .05; ok = (nn[1] > 0) if pl else np.dot(nn, fu) > 0
            q = q if ok else q[::-1]; D.add((D.sec(m[0], m[2]), 'estimado', niv, mat), q, [(0,1,2),(0,2,3)], col)
        if ch and abs(P[i+1][1]-P[i][1]) > .05: D.choque('estimado', R[i][::max(1, n//12)]+R[i+1][::max(1, n//12)])
def lienzo(D, a, b, yg, yt, yb, paso=5.4, bajo='ranuras', alto='ventana', orden=True, bal=True, zoc=1.3):
    """Pared con orden de pilastras: zócalo, planta baja, imposta (repisa), planta noble, entablamento y balaustrada."""
    f = F(D, a, b); L = f.L
    if L < 1: return f
    f.bx('mamposteria', L/2, 0, .38, yg-1.2, yg+zoc, L+.6, MU, True); f.bx('piedra', L/2, 0, .55, yb-.25, yb+.30, L+.8, TR, True); f.bx('piedra', L/2, 0, .30, yt-2.7, yt-1.9, L+.4, TR); f.bx('piedra', L/2, 0, .52, yt-.95, yt-.35, L+1.0, CO, True); f.bx('piedra', L/2, 0, .55, yt-1.25, yt-.95, L+.8, TR)
    for k in range(3): f.bx('mamposteria', L/2, 0, .07, yg+zoc+(yb-yg-zoc)*(k+.30)/3, yg+zoc+(yb-yg-zoc)*(k+.95)/3-.06, L, MU)
    n = max(1, int(round(L/paso))); w = L/n; hv = yt-2.9-(yb+.3)
    for i in range(n+1):
        if orden: x = min(max(i*w, .5), L-.5); f.bx('piedra', x, 0, .34, yb+.3, yt-2.7, .95, TR); f.bx('piedra', x, 0, .52, yt-3.35, yt-2.7, 1.3, CO); f.bx('piedra', x, 0, .46, yb+.3, yb+.85, 1.2, CO)
        if bal: f.bx('piedra', min(max(i*w, .4), L-.4), -.2, .35, yt-.35, yt+1.0, .7, CO, True)
    for i in range(n):
        x = (i+.5)*w; z = w-1.5
        if bajo == 'ranuras':
            for d in (-1, 0, 1): f.bx('pintada', x+d*min(1.25, z*.3), 0, .09, yg+zoc+1.0, yb-1.5, .62, VI)
            f.bx('piedra', x, 0, .30, yb-1.45, yb-1.15, min(4.2, z), TR); f.bx('piedra', x, 0, .34, yg+zoc+.72, yg+zoc+1.0, min(4.2, z), TR, True)
        if alto == 'ventana' and hv > 4.5:
            a_, h = min(2.5, z*.62), min(5.2, hv*.62); y = yb+1.25; f.bx('pintada', x, 0, .10, y, y+h, a_, VI); f.bx('piedra', x, 0, .14, y, y+h, .14, TR); f.bx('piedra', x, 0, .13, y+h*.62, y+h*.62+.14, a_, TR)
            for g in (-1, 1): f.bx('piedra', x+g*(a_/2+.17), 0, .26, y-.1, y+h+.1, .34, CO)
            f.bx('piedra', x, 0, .55, y-.40, y-.08, a_+1.1, CO, True); f.bx('piedra', x, 0, .50, y+h+.1, y+h+.50, a_+1.1, CO, True)
            if i % 2: f.ex('piedra', [(x-a_/2-.5, y+h+.5), (x+a_/2+.5, y+h+.5), (x, y+h+1.25)], 0, .42, CO)
        elif alto == 'panel' and hv > 3: f.bx('carreus', x, 0, .12, yb+1.3, yt-4.0, z*.80, (1.05,.97,.84)); f.bx('piedra', x, 0, .20, yb+1.0, yb+1.3, z*.86, TR, True)
        if bal:
            f.bx('piedra', x, -.12, .27, yt+.72, yt+1.0, w-.7, CO, True); m = int((w-.9)/.42)
            for j in range(m): q = f.P(i*w+.45+(w-.9)*(j+.5)/m, .07); D.prisma('estimado', 'detalle', 'piedra', (float(q[0]), yt-.35, float(q[1])), .085, .12, 1.08, 5, CO)
    return f
def palacio(D):
    c0 = np.array(D.xz(Point(*D.plano(*O))).coords[0]); q = np.array(D.xz(Point(*(np.array(D.plano(*O))+np.array(V)))).coords[0])-c0; vb = q/np.linalg.norm(q); ua = np.array([-vb[1], vb[0]]); ua = ua if ua@(np.array(D.xz(Point(*(np.array(D.plano(*O))+np.array([V[1], -V[0]])))).coords[0])-c0) > 0 else -ua
    P = lambda a, b: c0+ua*a+vb*b; g = lambda a, b: float(D.suelo(*P(a, b))); U = (float(ua[0]), float(ua[1])); der = np.array([-ua[1], ua[0]])@vb > 0      # ¿girar ua 90° da hacia fuera?
    def W(a0, b0, a1, b1, **k): return lienzo(D, P(a0, b0), P(a1, b1), **k) if der else lienzo(D, P(a1, b1), P(a0, b0), **k)      # se recorre dejando el exterior al mismo lado
    def frente(a0, b0, a1, b1): return F(D, P(a0, b0), P(a1, b1)) if der else F(D, P(a1, b1), P(a0, b0))
    def B(a0, a1, b0, b1, y0, y1, mat='mamposteria', col=MU, te='azotea', tc=(1,1,1)): mat = 'carreus' if mat == 'mamposteria' else mat; m = P((a0+a1)/2, (b0+b1)/2); D.caja0('real', 'base', mat, (float(m[0]), (y0+y1)/2, float(m[1])), (abs(a1-a0), y1-y0, abs(b1-b0)), U, col, choca=True); te and D.caja0('real', 'base', te, (float(m[0]), y1+.03, float(m[1])), (abs(a1-a0)-.3, .07, abs(b1-b0)-.3), U, tc)
    def rodea(a0, a1, b0, b1, yt, yb, lados='fdti', **k):      # las cuatro caras de un cuerpo: f frente, t trasera, d derecha (a+), i izquierda
        for l, (p, q_) in dict(f=((a0, b1), (a1, b1)), d=((a1, b1), (a1, b0)), t=((a1, b0), (a0, b0)), i=((a0, b0), (a0, b1))).items():
            if l in lados: m = ((p[0]+q_[0])/2, (p[1]+q_[1])/2); W(*p, *q_, yg=min(g(*p), g(*q_), g(*m)), yt=yt, yb=max(yb, max(g(*p), g(*q_))+3.5), **k)
    gf = g(0, 34); base = min(g(a, b) for a in range(-80, 85, 20) for b in (30, 0, -50, -110))-2.0; yI = gf+7.2; TE = (.95,1.0,1.0); ZN = (.62,.66,.70)
    alas = gf+24.0; tras = gf+20.5; fin = gf+25.5
    for s_ in (-1, 1):      # alas: cuerpo de fachada, patio interior y cuerpo de atrás
        a0, a1 = (-65.2, -22.0) if s_ < 0 else (20.6, 64.2)
        B(a0, a1, 11.0, 24.2, base, alas, te='losa', tc=ZN); B(a0, a1, -23.0, -5.0, base, tras, te='losa', tc=ZN); pa = (-58.5, -30.0) if s_ < 0 else (29.0, 56.5); B(*sorted((a0, pa[0])), -5.0, 11.0, base, tras, te='losa', tc=ZN); B(*sorted((pa[1], a1)), -5.0, 11.0, base, tras, te='losa', tc=ZN); B(*pa, -5.0, 11.0, base, gf+12.0, te='azotea')
        W(a0, 24.2, a1, 24.2, yg=gf, yt=alas, yb=yI, paso=5.4, alto='panel'); e0, e1 = (-79.6, -65.1) if s_ < 0 else (64.2, 78.0); x0, x1 = (-84.6, -79.0) if s_ < 0 else (77.4, 83.6)
        W(pa[0], 11.0, pa[1], 11.0, yg=gf+12.0, yt=alas, yb=gf+15.5, bajo=None, alto='panel', bal=False) if False else None
        # pabellón del extremo con frontones y su cúpula
        B(e0, e1, -29.5, 30.4, base, fin, te='azotea'); W(e0, 30.4, e1, 30.4, yg=g((e0+e1)/2, 31), yt=fin, yb=yI, paso=7.0, alto=None, bajo='ranuras', bal=False); f = frente(e0, 30.4, e1, 30.4); m = f.L/2; f.arco(m, yI+6.2, 5.0, 4.4, partes=2); f.bx('pintada', m, 0, .12, yI+1.2, yI+5.4, 2.0, VI); [f.bx('piedra', m+k*1.25, 0, .3, yI+.9, yI+5.6, .4, CO) for k in (-1, 1)]; f.bx('piedra', m, 0, .6, yI+5.5, yI+6.0, 7.0, CO, True); f.fronton(m, fin+.1, f.L-1.5, 3.3, .9, o0=-6.0)
        W(e1, -29.5, e0, -29.5, yg=g((e0+e1)/2, -31), yt=fin-1.5, yb=max(yI, g((e0+e1)/2, -31)+5), paso=5.0)
        ex, en_ = (e0, e1) if s_ < 0 else (e1, e0); la = lambda b0, b1: W(ex, b0, ex, b1, yg=min(g(ex, b0), g(ex, b1)), yt=fin, yb=max(yI, g(ex, (b0+b1)/2)+4.5), paso=5.2) if s_ < 0 else W(ex, b1, ex, b0, yg=min(g(ex, b0), g(ex, b1)), yt=fin, yb=max(yI, g(ex, (b0+b1)/2)+4.5), paso=5.2)
        la(-29.5, -9.5); la(9.5, 30.4); B(x0, x1, -9.8, 9.6, base, fin+.3, te='azotea'); gl = g(x0 if s_ < 0 else x1, 0); f = frente(x0, -9.8, x0, 9.6) if s_ < 0 else frente(x1, 9.6, x1, -9.8); m = f.L/2      # cuerpo lateral: gran arco abajo, galería de columnas y frontón arriba
        f.bx('mamposteria', m, 0, .4, gl-1.5, gl+1.6, f.L+.7, MU, True); ym = gl+11.5; f.arco(m, gl+3.2, 10.0, 6.4, sal=.5, partes=2); f.bx('piedra', m, 0, 1.0, gl+2.5, gl+3.1, 11.5, CO, True); f.bx('piedra', m, 0, .7, ym-.3, ym+.4, f.L+.9, CO, True)
        f.bx('pintada', m, 0, .05, ym+.4, fin-3.2, 11.6, (.10,.085,.07)); [columna(D, f.P(m+k, .75), ym+.4, fin-3.0, .55) for k in (-5.4, -1.85, 1.85, 5.4)]; f.bx('piedra', m, 0, 1.5, ym+.05, ym+.4, 13.2, TR, True); [f.bx('pintada', m+k*3.6, 0, .12, ym+1.2, ym+3.9, 1.7, VI) for k in (-1, 1)]; f.bx('piedra', m, 0, 1.6, fin-3.0, fin-1.8, f.L+.8, TR, True); f.bx('piedra', m, 0, 1.9, fin-.7, fin, f.L+1.4, CO, True); f.fronton(m, fin+.3, 12.5, 3.2, 1.5, o0=-4.0)
        for k in (-1, 1): f.bx('pintada', m+k*7.9, 0, .1, ym+2.2, ym+5.4, 1.5, VI); f.bx('piedra', m+k*7.9, 0, .45, ym+1.8, ym+2.15, 2.4, CO, True)
        cp = P(-73.0, .5) if s_ < 0 else P(70.5, 2.4); cupulita(D, cp, fin, gf+(47.6 if s_ < 0 else 47.0))
        p0, p1 = (-22.5, -11.7) if s_ < 0 else (10.3, 20.8); ct = gf+27.0      # los dos cuerpos que flanquean la entrada
        B(p0, p1, 11.0, 32.5, base, ct); W(p0, 32.5, p1, 32.5, yg=gf, yt=ct, yb=yI, paso=11.0, alto=None, bajo=None); f = frente(p0, 32.5, p1, 32.5); m = f.L/2; f.arco(m, yI+1.2, 4.4, 7.4, partes=2); f.arco(m, ct-6.3, 1.9, 3.4, n=8); f.bx('pintada', m, 0, .1, gf+1.6, gf+5.4, 2.6, VI); f.bx('piedra', m, 0, .6, gf+5.5, gf+5.9, 4.2, CO, True); [f.bx('piedra', m+k*3.9, 0, .38, yI+.3, ct-2.7, 1.5, TR) for k in (-1, 1)]; f.fronton(m, ct+.1, f.L-.8, 2.6, .9, o0=-7.0)
        for b0, b1, a_, kk in ((24.4, 32.5, p0 if s_ < 0 else p1, s_), (29.0, 32.5, p1 if s_ < 0 else p0, -s_)): W(*((a_, b0, a_, b1) if kk < 0 else (a_, b1, a_, b0)), yg=gf, yt=ct, yb=yI, paso=8.0, alto=None, bajo=None, bal=False)
        [urna(D, P(a_, 32.0), ct+.9, 1.1) for a_ in (p0+.6, p1-.6)]
    # entrada: tres arcos entre columnas pareadas sobre un basamento con puertas
    ce = gf+22.4; B(-11.7, 10.3, 11.0, 27.0, base, ce); f = frente(-11.7, 27.0, 10.3, 27.0); m = f.L/2; f.bx('mamposteria', m, 0, 4.2, gf-1.5, gf+6.6, f.L, MU, True); f.bx('piedra', m, 0, 4.7, gf+6.6, gf+7.2, f.L, CO, True)
    for k in (-1, 0, 1): x = m+k*6.7; f.arco(x, yI+.2, 4.5, 8.6, sal=.45, partes=0); f.bx('piedra', x, 0, .18, yI+4.6, yI+4.8, 4.5, TR); f.bx('pintada', x, 4.2, 4.3, gf+.05, gf+4.3, 3.6, VI); f.bx('piedra', x, 4.2, 4.6, gf+4.3, gf+4.9, 4.6, CO, True); [f.bx('piedra', x+q_*2.05, 4.2, 4.5, gf, gf+4.4, .5, CO) for q_ in (-1, 1)]
    for x in (-10.1, -3.95, -2.75, 2.75, 3.95, 10.1): columna(D, f.P(m+x, 2.9), yI, ce-3.4, .62, n=12)
    for x in (-3.35, 3.35, -10.0, 10.0): f.bx('piedra', m+x, 2.0, 3.9, yI, yI+.9, 2.6 if abs(x) < 5 else 1.8, TR, True)
    f.bx('piedra', m, 0, 3.6, ce-3.4, ce-1.9, f.L, TR, True); f.bx('piedra', m, 0, 4.3, ce-1.9, ce-1.3, f.L, CO, True); [f.bx('piedra', i*f.L/7, 3.3, 3.9, ce-1.3, ce+.4, .7, CO, True) for i in range(8)]; f.bx('piedra', m, 3.4, 3.8, ce+.05, ce+.4, f.L, CO, True)
    for j in range(46): q = f.P((j+.5)*f.L/46, 3.6); D.prisma('estimado', 'detalle', 'piedra', (float(q[0]), ce-1.3, float(q[1])), .09, .13, 1.4, 5, CO)
    B(-13.6, 12.8, -12.2, 12.4, base, gf+30.5, te='losa', tc=(.9,.86,.78)); f = frente(-13.6, 12.4, 12.8, 12.4); m = f.L/2; f.ex('mamposteria', [(m-12, ce), (m+12, ce), (m+12, ce+2.5), (m, ce+8.3), (m-12, ce+2.5)], 0, 1.6, MU, ch=True)      # ático con frontón y arco rebajado
    for g_ in (-1, 1): f.ex('piedra', [(m+g_*12.6, ce+2.4), (m+g_*12.6, ce+3.1), (m, ce+9.1), (m, ce+8.3)], 0, 2.2, CO, ch=True)
    f.ex('pintada', [(m-6.2, ce+1.2), (m+6.2, ce+1.2)]+[(m+6.2*math.cos(t), ce+1.2+3.6*math.sin(t)) for t in np.linspace(0, math.pi, 13)], 1.6, 1.66, (.16,.13,.10)); [f.ex('piedra', [(m+6.2*math.cos(t0), ce+1.2+3.6*math.sin(t0)), (m+7.0*math.cos(t0), ce+1.2+4.3*math.sin(t0)), (m+7.0*math.cos(t1), ce+1.2+4.3*math.sin(t1)), (m+6.2*math.cos(t1), ce+1.2+3.6*math.sin(t1))], 1.6, 2.0, CO) for t0, t1 in zip(np.linspace(0, math.pi, 13)[:-1], np.linspace(0, math.pi, 13)[1:])]; [f.bx('piedra', m+k, 1.6, 1.95, ce+.6, ce+4.1, .5, CO) for k in (-3.4, -1.2, 1.2, 3.4)]
    [urna(D, P(a_, b_), gf+30.6, 1.7) for a_ in (-12.6, 11.8) for b_ in (11.4, -11.2)]; cupula(D, P(-.6, .5), gf+30.5, gf)
    for s_ in (-1, 1): x0, x1 = (-22.0, -13.6) if s_ < 0 else (12.8, 20.6); B(x0, x1, -19.5, 11.0, base, gf+9.5, te='azotea')
    B(-22.0, 20.6, -19.5, -12.2, base, gf+10.0, te='azotea')
    # sala oval y su cuerpo rectangular con terraza roja
    yh = gf+21.0; B(-49.8, 48.4, -92.5, -19.5, base, yh, te='azotea', tc=(1.25,1.1,1.0))
    for p, q_ in (((-49.8, -92.5), (-49.8, -23.2)), ((48.4, -22.5), (48.4, -91.0)), ((-16.6, -92.5), (-49.8, -92.5)), ((48.4, -91.0), (15.4, -91.0))): gg = [g(*p), g(*q_), g((p[0]+q_[0])/2, (p[1]+q_[1])/2)]; W(*p, *q_, yg=min(gg), yt=yh, yb=min(max(max(gg)+4.5, yI), yh-8), paso=5.6)
    for s_ in (-1, 1):
        x0, x1 = (-54.0, -49.6) if s_ < 0 else (48.2, 52.5); B(x0, x1, -60.5, -43.4, base, yh+1.0); f = frente(x0, -60.5, x0, -43.4) if s_ < 0 else frente(x1, -43.4, x1, -60.5); m = f.L/2; gl = g(x0 if s_ < 0 else x1, -52); f.bx('mamposteria', m, 0, .4, gl-1.5, gl+1.5, f.L+.6, MU, True); f.arco(m, yh-9.2, 7.6, 6.2, sal=.5, partes=2); f.bx('piedra', m, 0, .9, yh-10.0, yh-9.5, 10.5, CO, True); f.bx('piedra', m, 0, 1.1, yh-.1, yh+.6, f.L+1.2, CO, True); f.fronton(m, yh+1.0, 11.0, 2.3, .9, o0=-3.5); [f.bx('piedra', m+k*6.6, 0, .4, gl+1.5, yh-.1, 1.3, TR) for k in (-1, 1)]; [f.bx('pintada', m+k, 0, .1, gl+2.6, gl+5.4, 1.0, VI) for k in (-3, 0, 3)]
    ov = P(-.8, -51.2); ej = (ua, vb); torno(D, ov, [((44.5, 31.2), yh), ((44.5, 31.2), yh+5.6)], 56, 'ladrillo', (1.1,1.0,.92), ej=ej); torno(D, ov, [((45.2, 31.9), yh+5.2), ((45.2, 31.9), yh+5.9)], 56, 'piedra', CO, ej=ej)
    yr = yh+5.9; torno(D, ov, [((45.2, 31.9), yr), ((33.5, 21.0), yr+4.2), ((21.5, 8.6), yr+7.4)], 56, 'losa', ZN, ej=ej); torno(D, ov, [((21.5, 8.6), yr+7.4), ((21.0, 8.2), yr+10.2), ((20.0, 7.4), yr+10.5), ((9.0, 1.2), yr+13.2)], 40, 'losa', (.66,.68,.70), ej=ej)
    for i in range(28):      # nervios rojos del techo y lunetos de la sala
        t = (i+.5)*2*math.pi/28; q0, q1 = ov+ua*45.0*math.cos(t)+vb*31.7*math.sin(t), ov+ua*21.6*math.cos(t)+vb*8.7*math.sin(t); tira(D, q0, q1, yr+.12, yr+7.5, .55, 'teja', (1,1,1)); t2 = i*2*math.pi/28; q = ov+ua*44.55*math.cos(t2)+vb*31.25*math.sin(t2); r = ov+ua*44.55*math.cos(t2+.05)+vb*31.25*math.sin(t2+.05); d = (r-q)/np.linalg.norm(r-q); f = F(D, q-d*2.6, q+d*2.6)
        if np.dot(f.n, q-ov) < 0: f = F(D, q+d*2.6, q-d*2.6)
        f.ex('pintada', [(.3, yh+1.5), (4.9, yh+1.5)]+[(2.6+2.3*math.cos(t_), yh+1.5+2.6*math.sin(t_)) for t_ in np.linspace(0, math.pi, 9)], .0, .16, (.10,.13,.16))
    yz = g(0, -113); rt = gf+19.5; B(-17.2, 17.0, -114.2, -91.5, base, rt, te='azotea'); W(17.0, -114.2, -17.2, -114.2, yg=yz, yt=rt, yb=min(yz+5, rt-8), paso=5.7); W(-17.2, -114.2, -17.2, -92.5, yg=g(-17, -104), yt=rt, yb=min(yz+5, rt-8)); W(17.0, -91.0, 17.0, -114.2, yg=g(17, -104), yt=rt, yb=min(yz+5, rt-8)); torno(D, P(-.5, -89), [(8.2, yh), (8.2, yh+2.0), (7.6, yh+4.0), (5.6, yh+6.0), (2.6, yh+7.2), (.1, yh+7.6)], 20, 'losa', (.9,.86,.78))
    for a_, b_, h in ((-44.0, -16.0, 60.3), (42.6, -16.0, 59.6), (43.2, -85.3, 59.0), (-43.6, -86.4, 59.3)): torre(D, P(a_, b_), ua, vb, base, yh, gf+h)
    D.est['Palau Nacional (volúmenes por láser, adornos por fotos)'] += 1
def tira(D, p, q, y0, y1, an, mat, col):
    d = (q-p)/np.linalg.norm(q-p); n = np.array([-d[1], d[0]])*an/2; vs = [tuple(float(w) for w in v) for v in ((*(p+n)[:1], y0, (p+n)[1]), (*(p-n)[:1], y0, (p-n)[1]), (*(q-n)[:1], y1, (q-n)[1]), (*(q+n)[:1], y1, (q+n)[1]))]; t = [(0,1,2),(0,2,3)]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); D.add((D.sec(*(p+q)/2), 'estimado', 'base', mat), vs, t if nn[1] > 0 else [(0,2,1),(0,3,2)], col)
def linterna(D, c, y, r, h, n=8):
    """Templete de columnas con cupulín y aguja."""
    torno(D, c, [(r*1.25, y), (r*1.25, y+h*.07), (r*.72, y+h*.07), (r*.72, y+h*.46)], 12, 'pintada', (.30,.27,.22))
    for i in range(n): t = 2*math.pi*(i+.5)/n; columna(D, np.array(c)+r*np.array([math.cos(t), math.sin(t)]), y+h*.07, y+h*.44, r*.15, n=6, cap=False)
    torno(D, c, [(r*1.32, y+h*.44), (r*1.32, y+h*.50), (r*1.0, y+h*.53), (r*.95, y+h*.60), (r*.66, y+h*.69), (r*.24, y+h*.75), (r*.20, y+h*.80), (r*.30, y+h*.83), (r*.10, y+h*.87), (.03, y+h)], 12, 'piedra', CO)
def cupula(D, c, y, gf):
    """La gran cúpula: tambor con columnas y ventanales, balaustrada con jarrones, media naranja nervada y linterna hasta los 70 m."""
    c = np.array(c); torno(D, c, [(13.0, y-.5), (13.0, y+1.6), (11.6, y+1.6), (11.6, y+12.0)], 32, 'mamposteria', MU); yt = y+12.0; n = 24
    for i in range(n):
        t = 2*math.pi*i/n; d = np.array([math.cos(t), math.sin(t)]); tg = np.array([-d[1], d[0]]); columna(D, c+d*12.15, y+1.6, yt-.3, .46, n=8)
        if i % 4 != 3: t2 = t+math.pi/n; d2 = np.array([math.cos(t2), math.sin(t2)]); g2 = np.array([-d2[1], d2[0]]); f = F(D, c+d2*11.52-g2, c+d2*11.52+g2); f = f if f.n@d2 > 0 else F(D, c+d2*11.52+g2, c+d2*11.52-g2); f.bx('pintada', 1, 0, .16, y+3.0, yt-1.9, 1.45, VI); f.bx('piedra', 1, 0, .22, y+3.0, yt-1.9, .12, TR); [f.bx('piedra', 1, 0, .22, y+3+(yt-y-4.9)*q, y+3.1+(yt-y-4.9)*q, 1.45, TR) for q in (.33, .66)]
        if i % 2 == 0: urna(D, c+d*12.5, yt+1.9, 1.0)
    torno(D, c, [(12.9, yt-.3), (12.9, yt+.5), (13.5, yt+.9), (13.5, yt+1.4), (12.4, yt+1.4), (12.4, yt+2.6), (11.4, yt+2.6)], 32, 'piedra', CO); r0, y0, h = 11.0, yt+2.6, gf+59.3-(yt+2.6); A = [math.radians(q) for q in (0, 14, 28, 42, 55, 67, 77)]; torno(D, c, [(r0*math.cos(t), y0+h*math.sin(t)/math.sin(A[-1])) for t in A], 32, 'piedra', CUP)
    for i in range(16):      # nervios y ojos de buey
        t = 2*math.pi*i/16; d = np.array([math.cos(t), math.sin(t)])
        for t0, t1 in zip(A[:-1], A[1:]): tira(D, c+d*(r0*math.cos(t0)+.16), c+d*(r0*math.cos(t1)+.16), y0+h*math.sin(t0)/math.sin(A[-1])+.05, y0+h*math.sin(t1)/math.sin(A[-1])+.14, .55, 'piedra', CO)
        if i % 2: d2 = np.array([math.cos(t+math.pi/16), math.sin(t+math.pi/16)]); q = c+d2*(r0*.80); D.prisma('estimado', 'base', 'piedra', (float(q[0]), y0+h*.50, float(q[1])), .85, .55, 1.3, 8, CO)
    linterna(D, c, gf+59.0, 2.3, 14.0)
def cupulita(D, c, y, yt):
    """Cúpula de los pabellones de los extremos: tambor con pilastras, media naranja lisa y linterna."""
    c = np.array(c); D.caja0('estimado', 'base', 'mamposteria', (float(c[0]), y+1.0, float(c[1])), (15.0, 2.0, 15.0), (float(V[1]), float(V[0])), MU, choca=True) if False else None; h = yt-y; torno(D, c, [(7.6, y), (7.6, y+1.2), (6.3, y+1.2), (6.3, y+h*.36)], 24, 'mamposteria', MU)
    for i in range(12):
        t = 2*math.pi*i/12; d = np.array([math.cos(t), math.sin(t)]); columna(D, c+d*6.55, y+1.2, y+h*.35, .34, n=6); t += math.pi/12; d = np.array([math.cos(t), math.sin(t)]); g = np.array([-d[1], d[0]]); f = F(D, c+d*6.2-g, c+d*6.2+g); f = f if f.n@d > 0 else F(D, c+d*6.2+g, c+d*6.2-g); f.bx('pintada', 1, 0, .14, y+2.3, y+h*.35-1.1, 1.3, VI)
    y1 = y+h*.36; torno(D, c, [(7.2, y1-.2), (7.4, y1+.6), (6.5, y1+.6), (6.5, y1+1.3), (6.1, y1+1.3)], 24, 'piedra', CO); H = h*.30; A = [math.radians(q) for q in (0, 18, 36, 54, 70, 80)]; torno(D, c, [(6.0*math.cos(t), y1+1.3+H*math.sin(t)) for t in A], 24, 'piedra', CUP); linterna(D, c, y1+1.2+H, 1.05, yt-(y1+1.2+H)+3.0, 6)
def torre(D, c, ua, vb, y0, yr, yt):
    """Torre de 60 m: fuste liso con ventanitas, gran cornisa con jarrones, cuerpo de hornacinas, remate escalonado y templete con aguja."""
    c = np.array(c); U = (float(ua[0]), float(ua[1])); bx = lambda y_, y1, l, mat='carreus', col=MU, ch=True, niv='base': D.caja0('real', niv, mat, (float(c[0]), (y_+y1)/2, float(c[1])), (l, y1-y_, l), U, col, choca=ch); H = yt-yr; y1, y2, y3 = yr+H*.40, yr+H*.63, yr+H*.72; s = 12.6
    bx(y0, y1, s-1.0); bx(yr-.3, yr+1.0, s+.2, 'piedra', TR); bx(y1-3.4, y1-2.9, s-.3, 'piedra', TR); bx(y1-.7, y1, s+.5, 'piedra', CO); bx(y1, y1+.6, s+1.7, 'piedra', CO)
    for d, t in ((ua, vb), (-ua, -vb), (vb, -ua), (-vb, ua)):
        f = F(D, c+d*(s-1)/2-t*(s-1)/2, c+d*(s-1)/2+t*(s-1)/2); f = f if f.n@d > 0 else F(D, c+d*(s-1)/2+t*(s-1)/2, c+d*(s-1)/2-t*(s-1)/2); L = f.L
        for x in (.9, L*.33, L*.67, L-.9): f.bx('piedra', x, 0, .32, yr+1.0, y1-3.4, 1.3 if x in (.9, L-.9) else .9, TR)
        for k in (-1, 0, 1):
            f.bx('pintada', L/2+k*L*.31, 0, .1, y1-2.5, y1-1.2, .95, VI); f.bx('piedra', L/2+k*L*.31, 0, .34, y1-2.85, y1-2.55, 1.5, CO, True)
            for q in (.30, .62): f.bx('piedra', L/2+k*L*.31, 0, .30, yr+1+(y1-yr-5)*q, yr+1.3+(y1-yr-5)*q, 1.9, CO, True)
        b = (s-4.0)/2; f = F(D, c+d*b-t*b, c+d*b+t*b); f = f if f.n@d > 0 else F(D, c+d*b+t*b, c+d*b-t*b); m = f.L/2; f.arco(m, y1+1.4, 2.1, (y2-y1)*.66, sal=.35, n=8); [columna(D, f.P(m+k*2.0, .55), y1+.8, y2-1.5, .34, n=8) for k in (-1, 1)]; f.bx('piedra', m, 0, 1.0, y2-1.5, y2-.8, 5.4, CO, True); f.fronton(m, y2-.8, 5.2, 1.5, .8); f.bx('piedra', m, 0, 1.0, y1+.6, y1+1.2, 5.6, CO, True)
        for k in (-1, 1): urna(D, c+d*(s/2+.1)+t*k*(s/2+.1), y1+.6, 1.35)
    bx(y1, y2, s-4.0); bx(y2-.2, y2+.5, s-2.9, 'piedra', CO)
    for d in (ua+vb, ua-vb, -ua+vb, -ua-vb): urna(D, c+d*(s-4.2)/2, y2+.5, 1.05)
    torno(D, c, [(4.3, y2+.5), (4.0, y2+1.5), (2.7, y3-.6), (2.5, y3)], 8, 'piedra', MU, giro=math.pi/8); torno(D, c, [(2.9, y3), (2.9, y3+.5), (2.3, y3+.5)], 8, 'piedra', CO, giro=math.pi/8); linterna(D, c, y3+.4, 1.9, yt-y3+4.0)
PILAS = (126852911, 126852914, 126852916, 126852917, 126852919, 126852920, 560649528, 126852909, 9385567, 9385566, 126852910, 126852912, 126852913, 126852908)
def cascadas(D):
    gradas(D); _cascadas(D)
def _cascadas(D):
    """Estanques escalonados bajo el Palau: cada uno a su altura, con pretil, y el agua cayendo de uno al siguiente."""
    Q = []
    for e in D.E:
        if e['id'] in PILAS:
            for p in D.polys(e):
                p = D.xz(p).buffer(0)
                if p.area > 6 and D.zona.buffer(-3).contains(p): b = np.array(p.exterior.coords); Q.append([p, float(np.percentile(D.suelo(b[:, 0], b[:, 1]), 70))])
    if not Q: return
    c0 = np.array(D.xz(Point(*D.plano(*O))).coords[0]); Q.sort(key=lambda q: Point(c0).distance(q[0])); g = unary_union([q[0].buffer(.6) for q in Q]); Q = [q for q in Q if not any(o is not q and o[0].buffer(.3).contains(q[0]) and o[0].area > q[0].area for o in Q)]
    for i, (p, y) in enumerate(Q):
        vv, tr = D.tria(p); s = D.sec(p.centroid.x, p.centroid.y); vs = [(float(a[0]), y+.25, float(a[1])) for a in vv]; tr = [t if np.cross(np.subtract(vs[t[1]], vs[t[0]]), np.subtract(vs[t[2]], vs[t[0]]))[1] > 0 else (t[0], t[2], t[1]) for t in tr]; D.add((s, 'real', 'base', 'aigua'), vs, tr, (1,1,1))
        for r in D.anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                L = math.dist(a, b)
                if L < .3: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); c = (a+b)/2; n = n if not p.contains(Point(c+n*.05)) else -n; fu = c+n*2.2; yf = float(D.suelo(*fu)); ot = [q for q in Q if q[0] is not p and q[0].distance(Point(c)) < 9 and q[1] < y-.5 and np.dot(np.array(q[0].centroid.coords[0])-c, n) > 0]; ya = min([q[1] for q in ot]+[yf]); D.caja0('real', 'base', 'piedra', (float(c[0]), (y+.55+min(ya, y)-1.2)/2, float(c[1])), (L+.3, y+.55-min(ya, y)+1.2, .5), (float(u[0]), float(u[1])), TR, choca=True)
                if ot and np.dot(n, c-c0) > .30*np.linalg.norm(c-c0) and y-ya > .7:      # el agua rebosa por el lado de la ciudad
                    f = F(D, a, b); f = f if f.n@n > 0 else F(D, b, a); f.bx('cascada', L/2, .27, .33, ya+.2, y+.62, L, (1,1,1)); f.bx('cascada', L/2, -.25, .33, y+.57, y+.63, L, (1,1,1)); D.est['metros de cascada'] += int(round(L))
    D.est['estanques de la cascada'] += len(Q)
# --- Les Cascades: los bloques de piedra que bajan en escalera, las dos escalinatas anchas y los cipreses en cubo.
# Reales: sitio, número y planta (leídos en la ortofoto de 10 cm del ICGC, CC BY 4.0) y el desnivel (láser). Estimado: el alto de cada bloque, por fotos libres.
LA1, LO0, KLA, KLO = 41.3701, 2.1521, .0007/1399, .0010/1500      # recuadro de la ortofoto en que están medidos los puntos de abajo, en píxeles
BLO = ((516, 440, 808, 1022), (893, 248, 1180, 830)); ESCA = ((312, 560, 600, 1165), (1147, 128, 1445, 735)); MECA = ((440, 455, 745, 1090), (960, 185, 1275, 820))
CIP = ((395, 490), (460, 640), (545, 785), (600, 880), (655, 1020), (475, 450), (555, 590), (610, 730), (665, 840), (735, 975), (797, 1080), (1020, 175), (1075, 310), (1140, 450), (1210, 580), (1285, 700), (935, 220), (990, 360), (1055, 490), (1120, 620), (1190, 750), (1230, 840))
LINEAS = (61885577, 61885618, 61885621, 61885591)      # estas escaleras de OpenStreetMap se hacen aquí, con su ancho de verdad
def _q(D, x, y): p = D.xz(Point(*D.plano(LA1-y*KLA, LO0+x*KLO))); return np.array([p.x, p.y])
def piedras(D):
    """Zona ocupada por los bloques y escalinatas (ni árboles ni trastos encima); None si queda fuera del mapa."""
    if not hasattr(D, '_PIED'): z = Polygon([tuple(_q(D, *c)) for c in ((200, 560), (1260, 60), (1570, 740), (500, 1230))]); D._PIED = z if D.zona.buffer(-6).contains(z) else None
    return D._PIED
def gradas(D):
    if piedras(D) is None: return
    SIL = (1.0, .83, .62); ca = lambda c, y0, y1, l, w, u, mat, col=(1, 1, 1), ch=True, niv='base': D.caja0('real', niv, mat, (float(c[0]), (y0+y1)/2, float(c[1])), (l, y1-y0, w), (float(u[0]), float(u[1])), col, choca=ch); su = lambda c: float(D.suelo(*c))
    a0, a1 = _q(D, *ESCA[1][:2]), _q(D, *ESCA[1][2:]); d = (a1-a0)/np.linalg.norm(a1-a0); w = np.array([-d[1], d[0]])      # d = cuesta arriba, hacia el Palau
    for x0, y0, x1, y1 in BLO:
        p, q = _q(D, x0, y0), _q(D, x1, y1); n = 13; ba, al = su(p-d*3.0), su(q+d*3.0); sube = (al-ba)/n
        for i in range(n):
            c = p+(q-p)*i/(n-1); top = ba+1.35+sube*(i+.55); fo = min(su(c-d*1.8), su(c+d*1.8), su(c))-.8; ca(c, fo, top-.42, 3.02, 3.36, d, 'carreus', SIL); ca(c, top-.42, top-.38, 2.4, 2.7, d, 'aigua', (1, 1, 1), False)
            for g, l, an in ((1, 3.36, w), (-1, 3.36, w)): ca(c+d*g*1.36, top-.45, top, l, .30, an, 'piedra', (1.05, .98, .88))
            for g in (-1, 1): ca(c+w*g*1.53, top-.45, top, 2.42, .30, d, 'piedra', (1.05, .98, .88))
        D.est['bloques de piedra de les Cascades'] += n
    for x0, y0, x1, y1 in ESCA:      # seis tramos de peldaños con descansillo
        p, q = _q(D, x0, y0), _q(D, x1, y1); L = float(np.linalg.norm(q-p)); ba, al = su(p-d*1.5), su(q+d*1.5); N, T, AN = 74, 6, 11.0; de = 1.5; hu = (L-de*(T-1))/N; s = 0.0; k = 0
        for t in range(T):
            m = N//T+(1 if t < N % T else 0)
            for j in range(m): k += 1; yt = ba+(al-ba)*k/N; c = p+d*(s+hu/2); ca(c, yt-.9, yt, AN, hu+.03, w, 'piedra', (.96, .93, .88)); s += hu
            if t < T-1: yt = ba+(al-ba)*k/N; ca(p+d*(s+de/2), yt-.9, yt, AN, de+.03, w, 'piedra', (.92, .89, .84)); s += de
        for g in (-1, 1):      # pretil de balaustres en pendiente, con pilares y jarrones
            o = w*g*(AN/2+.25); f = F(D, p+o, q+o); y = lambda x: ba+(al-ba)*x/L
            for x0_, x1_ in zip(np.linspace(0, L, T+1)[:-1], np.linspace(0, L, T+1)[1:]):
                f.ex('carreus', [(x0_, y(x0_)-1.6), (x1_, y(x1_)-1.6), (x1_, y(x1_)+.35), (x0_, y(x0_)+.35)], -.25, .25, SIL, ch=True); f.ex('piedra', [(x0_, y(x0_)+.95), (x1_, y(x1_)+.95), (x1_, y(x1_)+1.15), (x0_, y(x0_)+1.15)], -.26, .26, CO, ch=True)
                for b in np.arange(x0_+.5, x1_-.4, .42): v = f.P(b, 0); D.prisma('estimado', 'detalle', 'piedra', (float(v[0]), y(b)+.33, float(v[1])), .09, .13, .64, 5, CO)
            for i, x in enumerate(np.linspace(0, L, T+1)): v = f.P(x, 0); ca(v, y(x)-1.6, y(x)+1.45, .85, .85, d, 'carreus', SIL); ca(v, y(x)+1.45, y(x)+1.6, 1.05, 1.05, d, 'piedra', CO); urna(D, v, y(x)+1.6, .8) if i % 2 == 0 else None
        D.est['escalinatas anchas de les Cascades'] += 1
    for x0, y0, x1, y1 in MECA:      # escalera mecánica al aire libre
        p, q = _q(D, x0, y0), _q(D, x1, y1); L = float(np.linalg.norm(q-p)); ba, al = su(p), su(q); N = max(8, int(abs(al-ba)/.2))
        for j in range(N): yt = ba+(al-ba)*(j+1)/N; ca(p+(q-p)*(j+.5)/N, yt-.5, yt, 1.3, L/N+.02, w, 'hierro', (.34, .35, .37))
        for g in (-1, 1): f = F(D, p+w*g*.8, q+w*g*.8); f.ex('hierro', [(0, ba-.4), (L, al-.4), (L, al+.95), (0, ba+.95)], -.07, .07, (.55, .57, .60), ch=True)
    for x, y in CIP: c = _q(D, x, y); g = su(c); ca(c, g+.25, g+3.9, 3.3, 3.3, d, 'seto', (.42, .55, .46)); D.prisma('estimado', 'base', 'corteza', (float(c[0]), g-.3, float(c[1])), .22, .18, .7, 6, (1, 1, 1)); D.est['cipreses recortados'] += 1
