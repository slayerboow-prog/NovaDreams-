"""Parque de la Estación de Torrevieja (el «parque de las pistas»): skatepark de hormigón, glorieta, banco curvo y ficus grande.
Reales: sitio, planta y tamaño, leídos en la foto aérea (PNOA, CC BY 4.0 scne.es). Estimado: la altura de las rampas, los cajones y la barandilla (el Ayuntamiento solo cita rampas, barandilla y cajones)."""
import math, numpy as np
from shapely.geometry import Polygon, Point
LA1, LO0, KLA, KLO = 37.9788, -.6925, .0014/1420, .0021/1600      # recuadro de la foto en que están medidos los puntos
PISTA = ((812, 445), (867, 496), (833, 538), (881, 582), (845, 624), (857, 634), (940, 530), (958, 527), (1041, 607), (1041, 620), (960, 711), (958, 728), (910, 792), (880, 788), (725, 641), (706, 617), (703, 596), (718, 562))
# rampas curvas: (lo alto: a, b), (el pie: a, b), altura, barandilla. El pie es la línea oscura de la foto aérea
RAMPAS = ((((812, 445), (718, 563)), ((829, 461), (735, 571)), 1.55, 1), (((866, 497), (790, 578)), ((852, 484), (776, 562)), 1.55, 0), (((832, 539), (790, 578)), ((845, 552), (804, 590)), 1.55, 0), (((881, 582), (845, 624)), ((866, 569), (829, 609)), 1.55, 1),
    (((725, 641), (884, 790)), ((740, 627), (892, 772)), 1.55, 1), (((908, 792), (958, 726)), ((892, 772), (939, 716)), 1.55, 1), (((958, 527), (1041, 607)), ((953, 540), (1030, 616)), .85, 0), (((1042, 618), (959, 712)), ((1030, 616), (942, 709)), .85, 0), (((940, 530), (857, 634)), ((953, 540), (868, 634)), .85, 0))
MUROS = ((((812, 445), (867, 496)), 1.55), (((833, 538), (881, 582)), 1.55)); RAYAS = ((752, 612), (800, 660), (822, 636), (774, 589)); BORDILLO = ((868, 638), (938, 710))
BANCO = ((686, 690), (712, 727), (752, 762), (805, 791), (865, 811), (930, 822), (992, 824), (1040, 776), (1086, 722)); GLOR = (513, 418, 2.6); FICUS = (580, 570)
def q(D, p): w = D.xz(Point(*D.plano(LA1-p[1]*KLA, LO0+p[0]*KLO))); return np.array([w.x, w.y])
def zona(D):
    if not hasattr(D, '_ESTA'): z = Polygon([q(D, p) for p in ((690, 430), (1110, 430), (1110, 840), (690, 840))]); D._ESTA = z if D.zona.buffer(-4).contains(z) else None
    return D._ESTA
def monta(D):
    """Alturas, barandillas y pintura, por las fotos que enseñó el usuario y las públicas del parque (no se guardan)."""
    if zona(D) is None: return
    P = np.array([q(D, p) for p in PISTA]); pol = Polygon(P).buffer(0); ks = D.sec(*pol.centroid.coords[0]); TAN, GRI, MET = (.62, .56, .46), (.60, .63, .655), (.13, .13, .14); y = float(np.max(D.suelo(P[:, 0], P[:, 1])))+.30; f3 = lambda p, h: (float(p[0]), float(h), float(p[1]))
    def cara(v, col, n=None, mat='pista'):
        nn = np.cross(np.subtract(v[1], v[0]), np.subtract(v[2], v[0])); ok = nn[1] > 0 if n is None else float(np.dot(nn, n)) > 0; D.add((ks, 'real', 'base', mat), v, [(0, 1, 2), (0, 2, 3)][:len(v)-2] if ok else [(0, 2, 1), (0, 3, 2)][:len(v)-2], col)
    def barra(a, b, r, col=(.55, .57, .58), ch=False): a, b = np.array(a, float), np.array(b, float); d = b-a; L = float(np.hypot(d[0], d[2])); m = (a+b)/2; D.caja0('estimado', 'base', 'pintada', tuple(float(w) for w in m), (L, r, r), (float(d[0]/L), float(d[2]/L)), col, choca=ch)
    def baranda(a, b, h):
        L = math.dist(a, b); n = max(1, round(L/1.9)); [barra(f3(a, y+h+k), f3(b, y+h+k), .05, ch=k > .9) for k in (.55, 1.0)]
        for i in range(n+1): c = a+(b-a)*i/n; D.caja0('estimado', 'base', 'pintada', (float(c[0]), y+h+.5, float(c[1])), (.05, 1.0, .05), (1, 0), (.55, .57, .58))
    vv, tr = D.tria(pol)
    for t in tr: a = [f3(vv[i], y) for i in t]; cara(a, TAN); D.choque('real', a+[(w[0], y-.9, w[2]) for w in a])
    for a, b in zip(P, np.roll(P, -1, 0)):      # zócalo de la losa, que queda levantada sobre la plaza
        L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2; gl = float(D.suelo(*m))-.5; D.caja0('real', 'base', 'piedra', (float(m[0]), (gl+y)/2, float(m[1])), (L+.1, y-gl, .22), (float(u[0]), float(u[1])), GRI, choca=True)
    th = np.radians(np.linspace(0, 76, 8)); X = np.sin(th)/math.sin(th[-1]); Y = (1-np.cos(th))/(1-math.cos(th[-1]))      # arco de círculo, como la transición de un quarter
    for (a, b), (c, d), H, ba in RAMPAS:
        a, b, c, d = (q(D, k) for k in (a, b, c, d)); F = lambda i: (f3(c+(a-c)*X[i], y+.01+H*Y[i]), f3(d+(b-d)*X[i], y+.01+H*Y[i])); ce = (a+b+c+d)/4; e0 = np.array([*(c+a-d-b)/2]); e0 = np.array([e0[0], 0, e0[1]])
        for i in range(len(X)-1):
            p0, p1 = F(i); r0, r1 = F(i+1); cara([p0, p1, r1, r0], GRI); D.choque('real', [p0, p1, r0, r1]+[(w[0], y-.25, w[2]) for w in (p0, p1, r0, r1)])
            for u0, u1, n in ((p0, r0, e0), (p1, r1, -e0)): cara([(u0[0], y, u0[2]), (u1[0], y, u1[2]), u1, u0], GRI, n)      # costados
        barra(f3(c, y+.03), f3(d, y+.03), .10, MET); barra(f3(a, y+H+.02), f3(b, y+H+.02), .07)      # chapa del pie y tubo del canto
        o = (a-c)/max(1e-6, np.linalg.norm(a-c)); L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2+o*.13
        if (a == q(D, (866, 497))).all() or (a == q(D, (832, 539))).all(): continue      # el lomo doble del centro no lleva muro detrás
        gl = float(D.suelo(*m))-.5; D.caja0('real', 'base', 'piedra', (float(m[0]), (gl+y+H)/2, float(m[1])), (L+.2, y+H-gl, .26), (float(u[0]), float(u[1])), GRI, choca=True); ba and baranda(a+o*.13, b+o*.13, H)
    a, b = q(D, (866, 497)), q(D, (833, 538)); L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2; D.caja0('real', 'base', 'piedra', (float(m[0]), y+.5, float(m[1])), (L, 2.1, .26), (float(u[0]), float(u[1])), GRI, choca=True); baranda(a, b, 1.55)
    for (a, b), H in MUROS: a, b = q(D, a), q(D, b); L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2; gl = float(D.suelo(*m))-.5; D.caja0('real', 'base', 'piedra', (float(m[0]), (gl+y+H)/2, float(m[1])), (L+.2, y+H-gl, .28), (float(u[0]), float(u[1])), GRI, choca=True); baranda(a, b, H)
    a, b = (q(D, k) for k in BORDILLO); L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2; D.caja0('real', 'base', 'piedra', (float(m[0]), y+.15, float(m[1])), (L, .30, .35), (float(u[0]), float(u[1])), GRI, choca=True)
    R = [q(D, k) for k in RAYAS]; k_ = 0
    for a, b in zip(R, R[1:]+R[:1]):      # rectángulo pintado a trazos naranjas y negros
        L = math.dist(a, b); u = (b-a)/L; n = int(L/.34)
        for i in range(n): c = a+u*(i+.5)*L/n; k_ += 1; D.caja0('estimado', 'detalle', 'pintada', (float(c[0]), y+.008, float(c[1])), (.26, .012, .14), (float(u[0]), float(u[1])), (.78, .26, .10) if k_ % 2 else (.10, .10, .10))
    c0 = q(D, (760, 600))
    for i in range(3):      # los tres escalones curvos de la entrada
        for a, b in zip(((718, 562), (703, 596), (706, 617)), ((703, 596), (706, 617), (725, 641))): a, b = q(D, a), q(D, b); m = (a+b)/2; o = (m-c0)/np.linalg.norm(m-c0); L = math.dist(a, b); u = (b-a)/L; m = m+o*(.2+.34*i); D.caja0('real', 'base', 'piedra', (float(m[0]), y-.10-.10*i-.4, float(m[1])), (L+.25*i+.2, .8, .36), (float(u[0]), float(u[1])), (1.0, .95, .85), choca=True)
    for a, b in zip(BANCO[:-1], BANCO[1:]): a, b = q(D, a), q(D, b); L = math.dist(a, b); u = (b-a)/L; m = (a+b)/2; g = float(D.suelo(*m)); D.caja0('real', 'base', 'piedra', (float(m[0]), g+.15, float(m[1])), (L+.12, .9, .55), (float(u[0]), float(u[1])), (1.05, 1.0, .92), choca=True)
    c = q(D, GLOR); g = float(D.suelo(*c)); D.prisma('real', 'base', 'piedra', (float(c[0]), g-.3, float(c[1])), 2.7, 2.7, .75, 24, (1.02, .98, .9), choca=True); D.prisma('real', 'base', 'cesped', (float(c[0]), g+.40, float(c[1])), 2.35, 2.3, .09, 24, (1, 1, 1)); D.prisma('estimado', 'base', 'piedra', (float(c[0]), g+.4, float(c[1])), .7, .5, 1.7, 8, (1, 1, 1), choca=True)
    D.est['skatepark del Parque de la Estación (planta real, m2)'] += round(pol.area)
    vias(D)
# --- Vías de la línea Albatera-Torrevieja (abandonada) y edificios de la antigua estación. Reales: trazado y plantas (foto aérea y OpenStreetMap). Estimado: el alzado, por fotos.
VIA = ((776, 318), (938, 480)); ANDEN = ((800, 362), (936, 506)); CASAS = (((830, 245), (1006, 420), (1055, 362), (877, 191)), ((1128, 491), (1226, 587), (1335, 464), (1235, 371)))
def vias(D):
    a, b = q(D, VIA[0]), q(D, VIA[1]); L = math.dist(a, b); u = (b-a)/L; w = np.array([-u[1], u[0]]); U, WW = (float(u[0]), float(u[1])), (float(w[0]), float(w[1])); n = int(L/.62); g = lambda c: float(D.suelo(*c)); N = max(1, int(L/4))
    for i in range(N): c = a+u*(i+.5)*L/N; D.caja0('real', 'base', 'mamposteria', (float(c[0]), g(c)-.02, float(c[1])), (L/N+.05, .16, 3.1), U, (.62, .58, .54), choca=False)      # balasto
    for i in range(n): c = a+u*(i+.5)*L/n; D.caja0('real', 'base', 'corteza', (float(c[0]), g(c)+.09, float(c[1])), (2.55, .14, .24), WW, (.80, .70, .62), choca=False)      # traviesas
    for s_ in (-1, 1):
        for i in range(N): c = a+u*(i+.5)*L/N+w*s_*.87; y = g(c); [D.caja0('real', 'base', 'hierro', (float(c[0]), y+h, float(c[1])), (L/N+.02, e, an), U, (.46, .30, .22) if h < .28 else (.62, .60, .58), choca=ch) for h, e, an, ch in ((.18, .04, .15, False), (.235, .09, .03, False), (.30, .045, .075, True))]      # carril: patín, alma y cabeza
    p, r = q(D, ANDEN[0]), q(D, ANDEN[1]); M = math.dist(p, r); m = (p+r)/2; k = (r-p)/M; D.caja0('real', 'base', 'piedra', (float(m[0]), g(m)+.02, float(m[1])), (M, .36, .45), (float(k[0]), float(k[1])), (1.08, 1.04, .96), choca=True); D.est['metros de vía de la antigua estación'] += round(L)
def casa(D, v):
    """True si el volumen es uno de los dos edificios de la estación (se hacen aquí, una vez)."""
    if zona(D) is None: return False
    from palau import F
    for i, K in enumerate(CASAS):
        P = np.array([q(D, p) for p in K]); pol = Polygon(P).buffer(0)
        if not pol.buffer(1.5).contains(v[0].centroid): continue
        if not hasattr(D, '_CASAS'): D._CASAS = set()
        if i in D._CASAS: return True
        D._CASAS.add(i); a, b, c, d = P; L, W = math.dist(a, b), math.dist(b, c); g = float(np.max(D.suelo(P[:, 0], P[:, 1]))); g0 = float(np.min(D.suelo(P[:, 0], P[:, 1]))); H, R = (4.9, 2.1) if i == 0 else (4.5, 2.4); CRE, TEJ, MAR, BLA = (1.08, .86, .56), (.86, .46, .30), (.30, .15, .09), (1.1, 1.04, .94); ce = P.mean(0); u = (b-a)/L; w = np.array([-u[1], u[0]]); w = w if w@(d-a) > 0 else -w; a, b, c, d = ce-u*L/2-w*W/2, ce+u*L/2-w*W/2, ce+u*L/2+w*W/2, ce-u*L/2+w*W/2; U = (float(u[0]), float(u[1]))
        D.caja0('real', 'base', 'revoco', (float(ce[0]), (g0-.6+g+H)/2, float(ce[1])), (L, g+H-g0+.6, W), U, CRE, choca=True); o = .75; A, B, C, E_ = a-u*o-w*o, b+u*o-w*o, c+u*o+w*o, d-u*o+w*o; r0, r1 = (A+E_)/2, (B+C)/2; y = g+H; f3 = lambda p, h: (float(p[0]), float(h), float(p[1])); ks = D.sec(float(ce[0]), float(ce[1]))
        for q0, q1, s0, s1 in ((A, B, r0, r1), (C, E_, r1, r0)):
            f = [f3(q0, y-.15), f3(q1, y-.15), f3(s1, y+R), f3(s0, y+R)]; nn = np.cross(np.subtract(f[1], f[0]), np.subtract(f[2], f[0])); D.add((ks, 'real', 'base', 'teja'), f, [(0, 1, 2), (0, 2, 3)] if nn[1] > 0 else [(0, 2, 1), (0, 3, 2)], (.80, .60, .50)); D.add((ks, 'real', 'base', 'revoco'), [(x_, y_-.10, z_) for x_, y_, z_ in f], [(0, 2, 1), (0, 3, 2)] if nn[1] > 0 else [(0, 1, 2), (0, 2, 3)], BLA); D.choque('real', f+[(x_, y_-.25, z_) for x_, y_, z_ in f])
        for (p0, p1) in ((a, b), (b, c), (c, d), (d, a)):
            f = F(D, p0, p1); f = f if f.n@((p0+p1)/2-ce) > 0 else F(D, p1, p0); l = f.L; f.bx('revoco', l/2, 0, .07, g0-.3, g+.85, l+.12, TEJ); f.bx('piedra', l/2, 0, .14, g+.85, g+.97, l+.2, BLA, True); f.bx('revoco', l/2, 0, .12, y-.55, y-.15, l+.2, TEJ); [f.bx('piedra', x, 0, .10, g+.97, y-.55, .55, BLA) for x in (.28, l-.28)]
            if l < 1.3*W: f.ex('revoco', [(0, y-.2), (l, y-.2), (l/2, y+R-.25)], -.3, 0, CRE); f.arco(l/2, y-.05, .9, .95, sal=.1, col=BLA, vid=MAR, n=8)
            n = max(1, int(l/3.3)); s_ = l/n
            for j in range(n): x = (j+.5)*s_; pu = j % 3 == 1 or n < 3; y0 = g+.05 if pu else g+1.05; f.arco(x, y0, 1.35, 3.05 if pu else 2.05, sal=.14, col=TEJ, vid=MAR, n=8); f.bx('pintada', x, 0, .06, y0+.1, y0+(2.3 if pu else 1.3), .05, (.16, .08, .05)); None if pu else f.bx('piedra', x, 0, .30, y0-.14, y0, 1.75, BLA, True)
        for x_ in (.3, .7) if i == 0 else (.5,): c_ = r0+(r1-r0)*x_+w*1.2; D.caja0('estimado', 'base', 'revoco', (float(c_[0]), y+R+.2, float(c_[1])), (.7, 1.9, .55), U, BLA, choca=True)
        D.est['antigua estación de Torrevieja (planta real)'] += 1; return True
    return False
def plaza(D): return Polygon([q(D, p) for p in ((690, 430), (745, 300), (830, 250), (1006, 420), (1120, 490), (1240, 620), (1200, 760), (1080, 850), (980, 830), (800, 790), (690, 690))]) if zona(D) is not None else None      # pavimento rosado alrededor de la pista
def solares(D): return [Polygon([q(D, p) for p in K]).buffer(1.5) for K in CASAS] if zona(D) is not None else []
