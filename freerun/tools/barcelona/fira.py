"""Palacios de la Exposición de 1929 (Fira de Montjuïc). Reales: la planta (OpenStreetMap), la altura (láser ICGC, CC BY 4.0) y dónde están las torres de esquina. Estimado: el reparto de arcos, pilastras y remates."""
import os, math, numpy as np, shapely
from shapely.geometry import Point, Polygon
from palau import F, lienzo, columna, urna, torno, CO, TR, VI
GR = (.60, .60, .55)
NOM = {"palau d'alfons xiii": 'puig', 'palau de victòria eugènia': 'puig', 'palau de comunicacions i transports': 'colum', 'palau de la metal·lúrgia': 'moderno', 'palau del vestit': 'colum', 'pavelló 3': 'moderno', 'palau del cinquantenari': 'moderno'}
COL = {'puig': (1.06, .84, .50), 'colum': (.98, .92, .83), 'moderno': (.84, .81, .76)}
def plantas(D):
    if not hasattr(D, '_FIRA'):
        D._FIRA = []
        for e in D.E:
            t = e.get('tags', {}); n = t.get('name', '').lower()
            if 'building' in t and n in NOM:
                q = [D.xz(p).buffer(0) for p in D.polys(e)]; q = [p for p in q if p.geom_type == 'Polygon' and p.area > 400 and D.zona.buffer(-4).contains(p)]
                if q: D._FIRA.append([max(q, key=lambda p: p.area).simplify(.8), NOM[n], e['tags']['name'], False])
    return D._FIRA
def alto(D, p):
    f = os.environ.get('ALT', '')
    if not f or not os.path.exists(f): return 13.0
    a = np.load(f); x0, z0, x1, z1 = p.bounds; X, Z = np.meshgrid(np.linspace(x0, x1, 60), np.linspace(z0, z1, 60)); ok = shapely.contains_xy(p.buffer(-3), X.ravel(), Z.ravel()); x, z = X.ravel()[ok], Z.ravel()[ok]; n = -z; e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; la, lo = no/D.KY+D.CLA, e/D.KX+D.CLO
    h = a['h'][np.clip(((float(a['lat1'])-la)/float(a['dla'])).astype(int), 0, a['h'].shape[0]-1), np.clip(((lo-float(a['lon0']))/float(a['dlo'])).astype(int), 0, a['h'].shape[1]-1)]; h = h[h > 5]; return float(np.clip(np.percentile(h, 55), 9, 19)) if len(h) else 13.0
def _pico(D, p, H):
    a = np.load(os.environ['ALT']); x0, z0, x1, z1 = p.bounds; X, Z = np.meshgrid(np.arange(x0, x1, 1.5), np.arange(z0, z1, 1.5)); ok = shapely.contains_xy(p.buffer(-4), X.ravel(), Z.ravel()); x, z = X.ravel()[ok], Z.ravel()[ok]; n = -z; e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; la, lo = no/D.KY+D.CLA, e/D.KX+D.CLO
    h = a['h'][np.clip(((float(a['lat1'])-la)/float(a['dla'])).astype(int), 0, a['h'].shape[0]-1), np.clip(((lo-float(a['lon0']))/float(a['dlo'])).astype(int), 0, a['h'].shape[1]-1)]; k = h > H+5
    if k.sum() < 40: return None
    cx, cz = np.median(x[k]), np.median(z[k]); k &= np.hypot(x-cx, z-cz) < 40; return float(cx), float(cz), float(np.clip(math.sqrt(k.sum()*2.25/math.pi)*1.15, 8, 26)), float(np.percentile(h[k], 97)-H)
def es(D, v):
    c = v[0].centroid
    for q in plantas(D):
        if q[0].buffer(1).contains(c):
            if not q[3]: q[3] = True; _palacio(D, *q[:3])
            return True
    return False
def torre(D, c, u, y0, yt, col):
    """Torrecilla de esquina de Puig i Cadafalch (fotos libres de Commons): cuerpo con arcos sobre la cornisa, templete de cuatro columnas y tejadillo de teja de alero volado."""
    c = np.array(c, float); w = np.array([-u[1], u[0]]); U = (float(u[0]), float(u[1])); bx = lambda m, a, b, s, k=col, ch=True: D.caja0('estimado', 'base', m, (float(c[0]), (a+b)/2, float(c[1])), (s, b-a, s), U, k, choca=ch); bx('piedra', yt-.4, yt+.5, 6.4, CO); bx('revoco', yt+.5, yt+5.4, 4.8); bx('piedra', yt+5.4, yt+5.9, 5.7, CO); ym = yt+5.9; bx('piedra', ym, ym+.5, 4.0, CO); bx('piedra', ym+3.3, ym+3.7, 3.9, CO)
    for d, t in ((u, w), (-u, -w), (w, -u), (-w, u)):
        f = F(D, c+d*2.4-t*2.4, c+d*2.4+t*2.4); f = f if f.n@d > 0 else F(D, c+d*2.4+t*2.4, c+d*2.4-t*2.4); f.arco(2.4, yt+1.1, 1.9, 3.3, sal=.25, n=8); [f.bx('piedra', k, 0, .22, yt+.5, yt+5.4, .5, TR) for k in (.35, 4.45)]; f.bx('piedra', 2.4, 0, .5, yt+.75, yt+1.05, 2.6, CO, True)
        for k in (-1, 1): q = c+d*3.0+t*k*3.0; urna(D, q, yt+.5, .7) if k > 0 else None; columna(D, c+d*1.55+t*k*1.55, ym+.5, ym+3.3, .19, n=7) if k > 0 else None
    torno(D, c, [(3.9, ym+3.7), (3.7, ym+4.0), (2.1, ym+4.7), (1.0, ym+5.9), (.25, ym+7.0)], 4, 'teja', (.55, .42, .36), giro=math.atan2(u[1], u[0])+math.pi/4); D.prisma('estimado', 'base', 'hierro', (float(c[0]), ym+6.9, float(c[1])), .10, .02, 2.4, 6, (.25, .25, .25))
def _palacio(D, p, tipo, nom):
    col = COL[tipo]; c = np.array(p.exterior.coords); g = D.suelo(c[:, 0], c[:, 1]); H = alto(D, p); yt = float(np.median(g))+H; y0 = float(g.min())-1.2; yt = max(yt, float(g.max())+7); vv, tr = D.tria(p); ci = Point(p.representative_point()); s = D.sec(*p.centroid.coords[0]); t = [(i, k, j) if np.cross(np.r_[vv[j]-vv[i], 0], np.r_[vv[k]-vv[i], 0])[2] > 0 else (i, j, k) for i, j, k in tr]
    for a in t: q = [(float(vv[i][0]), yt+.02, float(vv[i][1])) for i in a]; m = np.mean(q, 0); D.add((D.sec(m[0], m[2]), 'real', 'base', 'azotea'), q, [(0, 1, 2)], (.95, .9, .86)); D.choque('real', q+[(w[0], y0, w[2]) for w in q])
    for r in D.anillos(p):
        ex = r is D.anillos(p)[0] if False else True
        for a, b in zip(r[:-1], r[1:]):
            a, b = np.array(a), np.array(b); L = math.dist(a, b)
            if L < .2: continue
            f = F(D, a, b); m = (a+b)/2
            if p.contains(Point(m+f.n*.15)): a, b = b, a; f = F(D, a, b)
            gl = float(min(D.suelo(*a), D.suelo(*b), D.suelo(*m))); ga = float(max(D.suelo(*a), D.suelo(*b))); f.ex('revoco' if tipo == 'puig' else 'carreus', [(0, y0), (L, y0), (L, yt), (0, yt)], -.35, 0, col)
            if L < 3: f.bx('piedra', L/2, 0, .50, yt-.95, yt-.35, L+1.2, CO, True); f.bx('piedra', L/2, -.2, .3, yt-.35, yt+1.0, L, CO, True); continue
            yb = max(ga+1.0, gl+1.6); n = max(1, round(L/7.2)); w = L/n; f.bx('mamposteria', L/2, 0, .4, gl-1.2, yb, L+.6, (.95, .86, .74), True); f.bx('piedra', L/2, 0, .52, yt-.95, yt-.35, L+1.3, CO, True); f.bx('piedra', L/2, 0, .5, yt-1.5, yt-.95, L+.7, TR); f.bx('piedra', L/2, 0, .28, yt-2.6, yt-2.3, L+.3, TR); ha = yt-2.9-yb; grande = L > 55; mid = {n//2, (n-1)//2} if grande else set()
            for i in range(n+1):
                x = min(max(i*w, .5), L-.5)
                if tipo == 'colum' and ha > 5: columna(D, f.P(x, .75), yb, yt-2.6, .48, n=10); f.bx('piedra', x, 0, 1.4, yt-2.6, yt-1.5, 1.35, TR, True); f.bx('piedra', x, 0, 1.45, yb-1.1, yb, 1.5, TR, True)
                else: f.bx('piedra', x, 0, .36, yb, yt-2.6, 1.0, TR); f.bx('piedra', x, 0, .55, yt-3.2, yt-2.6, 1.35, CO)
                f.bx('piedra', x, -.2, .36, yt-.35, yt+1.1, .75, CO, True); i % 2 and urna(D, f.P(x, .05), yt+1.1, .8)
            for i in range(n):
                x = (i+.5)*w; an = min(w-2.4, 4.4)
                if an < 1.2: continue
                if tipo == 'puig':      # muros ciegos ocres con columnas salomónicas esgrafiadas en gris
                    for k in (-1, 0, 1) if w > 6 else (0,):
                        x_ = x+k*w*.28; f.bx('pintada', x_, 0, .03, yb+ha*.90, yb+ha*.97, 1.15, GR); f.bx('pintada', x_, 0, .03, yb+.5, yb+.8, 1.1, GR); m_ = max(3, int(ha*.8/1.1))
                        for q in range(m_): y_ = yb+.85+(ha*.88-.9)*q/m_; h_ = (ha*.88-.9)/m_; g_ = .10 if q % 2 else -.10; f.ex('pintada', [(x_+g_-.40, y_+.08), (x_+g_+.40, y_+.08), (x_+g_+.52, y_+h_*.5), (x_+g_+.40, y_+h_-.05), (x_+g_-.40, y_+h_-.05), (x_+g_-.52, y_+h_*.5)], 0, .02, GR); f.ex('revoco', [(x_+g_-.30, y_+.18), (x_+g_+.30, y_+.18), (x_+g_+.40, y_+h_*.5), (x_+g_+.30, y_+h_-.15), (x_+g_-.30, y_+h_-.15), (x_+g_-.40, y_+h_*.5)], .0, .035, col)
                    if L > 20 and i in (0, n-1):      # busto en óculo, junto a la torre
                        pt = [(x+1.0*math.cos(q), yb+ha*.60+1.0*math.sin(q)) for q in np.arange(16)*math.pi/8]; f.bx('piedra', x, 0, .22, yb+ha*.40, yb+ha*.80, 2.9, TR); f.ex('pintada', pt, .2, .26, (.16, .13, .11)); f.ex('piedra', [(x-.35, yb+ha*.52), (x+.35, yb+ha*.52), (x+.28, yb+ha*.66), (x, yb+ha*.70), (x-.28, yb+ha*.66)], .2, .55, CO); f.bx('piedra', x, 0, .6, yb+ha*.37, yb+ha*.40, 3.3, CO, True)
                elif tipo == 'colum': f.bx('pintada', x, 0, .10, yb+.9, yt-3.4, w-2.3, VI); [f.bx('piedra', x+k*(w-2.3)/3, 0, .22, yb+.9, yt-3.4, .16, TR) for k in (-.5, .5)]; [f.bx('piedra', x, 0, .25, yb+.9+ha*q, yb+1.15+ha*q, w-2.3, TR, True) for q in (.30, .62)]; f.bx('piedra', x, 0, .7, yb+.45, yb+.9, w-1.6, CO, True)
                elif i in mid: pass
                elif (i+int(L)) % 3 == 0 and ha > 4: f.bx('pintada', x, 0, .10, yt-4.6, yt-2.9, w-1.8, VI); f.bx('piedra', x, 0, .45, yt-4.95, yt-4.6, w-1.2, TR, True)
            f.bx('piedra', L/2, -.12, .25, yt+.75, yt+1.05, L, CO, True)
            for j in range(int(L/.55)): q = f.P((j+.5)*.55, .06); D.prisma('estimado', 'detalle', 'piedra', (float(q[0]), yt-.35, float(q[1])), .09, .13, 1.12, 5, CO)
            if tipo == 'moderno':
                if L > 45:      # portada enmarcada: dos machones, celosía de lamas y puertas acristaladas debajo
                    x = L/2; A_ = 15.0; yp = yt+5.5; yd = gl+5.6
                    for k in (-1, 1): f.bx('carreus', x+k*(A_+2), -1.5, 2.6, y0, yp, 4.2, (.90, .87, .82), True)
                    f.bx('carreus', x, -1.5, 2.2, yp-1.8, yp, 2*A_, (.90, .87, .82), True); f.bx('pintada', x, 0, 1.0, yd+.9, yp-1.8, 2*A_, (.22, .15, .11), True); [f.bx('pintada', x-A_+(j+.5)*.9, 1.0, 1.28, yd+.9, yp-1.8, .34, (.34, .24, .18)) for j in range(int(2*A_/.9))]; f.bx('piedra', x, -.5, 4.6, yd+.35, yd+.9, 2*A_+1, (.90, .87, .82), True); f.bx('pintada', x, .1, .16, gl+.1, yd+.35, 2*A_-2, VI); [f.bx('carreus', x+k*A_*.36, 0, 1.6, gl-.5, yd+.35, 1.5, (.90, .87, .82), True) for k in (-1.9, -.65, .65, 1.9)]; D.est['portadas de la Fira'] += 1
            elif grande and tipo == 'colum': x = L/2; f.ex('carreus', [(x-8, yt+1.0), (x+8, yt+1.0), (x+8, yt+2.6), (x, yt+5.8), (x-8, yt+2.6)], -2.5, .5, col, ch=True); f.fronton(x, yt+2.5, 16.5, 3.4, 1.0, col, 'carreus', o0=-2.6); [urna(D, f.P(x+k*8, -.6), yt+2.7, 1.5) for k in (-1, 1)]; D.est['portadas de la Fira'] += 1
    nt = 0
    if tipo == 'puig':      # una torrecilla en cada esquina del palacio
        R = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; u = (R[1]-R[0])/math.dist(R[0], R[1])
        for q in R: v_ = max((w_ for w_ in c[:-1]), key=lambda w_: -math.dist(w_, q)); ce = np.array(p.centroid.coords[0]); d = (ce-v_)/math.dist(ce, v_); torre(D, v_+d*4.4, u, y0, yt, col); nt += 1
    if 'metal' in nom.lower():      # la gran cúpula gallonada de la Metal·lúrgia, donde la mide el láser
        o = _pico(D, p, H)
        if o: cx, cz, r, h = o; yc = yt; n = 16; torno(D, (cx, cz), [(r, yc), (r, yc+2.6), (r*1.03, yc+2.6), (r*.98, yc+3.0), (r*.72, yc+3.0+(h-4.5)*.62), (r*.34, yc+h-1.6)], n, 'losa', (.80, .84, .88)); torno(D, (cx, cz), [(r*.34, yc+h-1.6), (r*.34, yc+h-.2), (r*.39, yc+h-.2), (.1, yc+h+1.2)], n, 'losa', (.62, .68, .72)); D.est['cúpula de la Metal·lúrgia'] += 1
    # lucernarios a dos aguas: cubren la nave y dan carreras por el tejado
    R = np.array(p.minimum_rotated_rectangle.exterior.coords); a, b = (R[0], R[1]) if math.dist(R[0], R[1]) > math.dist(R[1], R[2]) else (R[1], R[2]); u = (b-a)/math.dist(a, b); w = np.array([-u[1], u[0]]); cc = np.array(p.minimum_rotated_rectangle.centroid.coords[0]); Lg = math.dist(a, b)
    for k in np.arange(-Lg/2+12, Lg/2-10, 15.0):
        for lado in (-1, 1):
            m = cc+u*k+w*lado*13; z_ = Polygon([m+u*3.2+w*9.5, m-u*3.2+w*9.5, m-u*3.2-w*9.5, m+u*3.2-w*9.5])
            if not p.buffer(-3).contains(z_): continue
            f = F(D, m-u*3.2-w*9.5, m+u*3.2-w*9.5); s_ = -1 if (f.n@w) > 0 else 1; o0, o1 = (0, 19) if s_ < 0 else (-19, 0); f.ex('vidrio' if False else 'losa', [(0, yt), (6.4, yt), (6.4, yt+.7), (3.2, yt+2.2), (0, yt+.7)], o0, o1, (.55, .62, .68), ch=True); D.est['lucernarios de la Fira'] += 1
    D.est['palacios de la Fira (planta y altura reales)'] += 1; D.est['torres de la Fira'] += nt
def fuente_espanya(D, p):
    """Monumento de Jujol en Plaça d'Espanya (fotos libres de Commons): estanque de tres lóbulos, basamento rústico escalonado, tres hornacinas con grupos blancos entre columnas y pebetero de bronce. Reales: sitio y contorno del estanque."""
    import palau; c = np.array(p.centroid.coords[0]); b = np.array(p.exterior.coords); y = float(np.max(D.suelo(b[:, 0], b[:, 1]))); BR = (.20, .17, .13); ROC = (.93, .90, .84); BL = (1.12, 1.10, 1.05); cols = []
    vv, tr = D.tria(p); D.add((D.sec(*c), 'real', 'base', 'aigua'), [(float(a[0]), y+.55, float(a[1])) for a in vv], [t if np.cross(np.r_[vv[t[1]]-vv[t[0]], 0], np.r_[vv[t[2]]-vv[t[0]], 0])[2] < 0 else (t[0], t[2], t[1]) for t in tr], (1, 1, 1))
    for q0, q1 in zip(b[:-1], b[1:]):
        L = math.dist(q0, q1)
        if L > .2: u = (q1-q0)/L; m = (q0+q1)/2; D.caja0('real', 'base', 'piedra', (float(m[0]), y+.1, float(m[1])), (L+.35, 2.0, .7), (float(u[0]), float(u[1])), TR, choca=True); D.caja0('real', 'base', 'piedra', (float(m[0]), y+1.15, float(m[1])), (L+.5, .22, 1.0), (float(u[0]), float(u[1])), CO, choca=True)
    R = float(min(Point(c).distance(p.exterior), 12)); g0 = .5
    for r, h0, h1 in ((min(R*.86, 9.4), -1, 1.9), (7.6, 1.9, 3.4), (6.4, 3.4, 5.0)): torno(D, c, [(r, y+h0), (r*.97, y+h1), (r*.5, y+h1+.02)], 12, 'mamposteria', ROC, giro=g0)
    torno(D, c, [(5.5, y+5.0), (5.5, y+6.0), (2.4, y+6.0), (2.2, y+19.4)], 6, 'piedra', CO, giro=g0)
    for i in range(3):
        t = 2*math.pi*i/3+g0; d = np.array([math.cos(t), math.sin(t)]); w = np.array([-d[1], d[0]]); o = c+d*3.1; f = F(D, o-w*2.6, o+w*2.6); f = f if f.n@d > 0 else F(D, o+w*2.6, o-w*2.6); f.bx('piedra', 2.6, -1.6, .0, y+6, y+19.2, 4.6, CO, True); f.arco(2.6, y+7.2, 2.5, 9.0, sal=.3, n=10); f.bx('piedra', 2.6, 0, 1.5, y+6.0, y+7.0, 3.6, TR, True)
        for k, h in ((-.55, 2.9), (.5, 3.4), (0, 4.6)): q = f.P(2.6+k, .55); x, z = float(q[0]), float(q[1]); D.prisma('estimado', 'base', 'piedra', (x, y+7.0, z), .48, .34, h*.55, 8, BL); D.prisma('estimado', 'base', 'piedra', (x, y+7.0+h*.55, z), .40, .28, h*.25, 8, BL); D.prisma('estimado', 'base', 'piedra', (x, y+7.0+h*.82, z), .20, .17, h*.15, 7, BL)      # grupo de figuras
        for k in (-.15, 5.35): columna(D, f.P(k, .35), y+6.0, y+18.6, .50, n=12, col=TR)
        f.bx('piedra', 2.6, -2.0, 1.2, y+18.6, y+20.0, 7.0, CO, True); f.bx('piedra', 2.6, -2.0, 1.8, y+20.0, y+20.7, 8.2, CO, True)
        for k in (-.9, 6.1): q = f.P(k, .9); x, z = float(q[0]), float(q[1]); D.prisma('estimado', 'detalle', 'hierro', (x, y+20.7, z), .12, .08, 2.6, 6, BR); [D.prisma('estimado', 'detalle', 'farol', (x+.5*math.cos(a), y+22.9, z+.5*math.sin(a)), .20, .20, .36, 6, (1, 1, 1)) for a in (0, 2.1, 4.2)]; D.prisma('estimado', 'detalle', 'farol', (x, y+23.3, z), .24, .22, .42, 6, (1, 1, 1))
        q = c+d*(R*.66); x, z = float(q[0]), float(q[1]); D.prisma('estimado', 'base', 'mamposteria', (x, y-.5, z), 1.9, 1.6, 2.6, 8, ROC, choca=True); D.prisma('estimado', 'base', 'pintada', (x, y+2.1, z), .75, .45, 1.5, 8, BR); D.prisma('estimado', 'base', 'pintada', (x+.2, y+3.5, z), .36, .16, .9, 7, BR)
        t2 = t+math.pi/3; q = c+np.array([math.cos(t2), math.sin(t2)])*7.8; f2 = F(D, q-np.array([-math.sin(t2), math.cos(t2)])*1.6, q+np.array([-math.sin(t2), math.cos(t2)])*1.6); f2.bx('cascada', 1.6, -.05, .05, y+.5, y+3.3, 2.6, (1, 1, 1))
    torno(D, c, [(3.3, y+20.7), (3.0, y+21.6), (2.0, y+21.9), (1.5, y+23.4), (1.9, y+23.9), (1.0, y+24.3)], 9, 'piedra', CO, giro=g0); torno(D, c, [(.5, y+24.3), (.6, y+25.4), (1.9, y+26.6), (2.0, y+27.0), (1.5, y+27.1), (.1, y+27.6)], 12, 'pintada', BR); D.est["Monument de la Plaça d'Espanya"] += 1
