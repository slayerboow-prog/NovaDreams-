"""Metro y tren subterráneo por el trazado real de OSM (railway=subway / rail). El trazado y las estaciones son dato real;
la profundidad, la sección del túnel, los andenes y los ascensores de calle son estimados. Va por debajo del alcantarillado (capa subsol)."""
import math, collections, numpy as np
from shapely.geometry import LineString, Point
from shapely.ops import linemerge, unary_union
VIA, HW, HE, PAN, LS = 1.75, 4.5, 7.4, 3.3, 72.0      # vía al eje, medio ancho de túnel y de estación, borde del andén, largo de estación
def eje(lineas, zona):
    """eje entre las dos vías: la línea más larga, corrida hacia su pareja"""
    u = unary_union(lineas).intersection(zona.buffer(-7)); u = linemerge(u) if u.geom_type != 'LineString' else u
    g = sorted(u.geoms if hasattr(u, 'geoms') else [u], key=lambda l: -l.length); g = [l for l in g if l.geom_type == 'LineString']
    if not g or g[0].length < 95: return None
    a = g[0].simplify(1.0); m = a.interpolate(a.length/2); par = [l for l in g[1:] if l.length > 40 and 1.5 < l.distance(m) < 14]
    if par:
        for lado in ('left', 'right'):
            o = a.parallel_offset(par[0].distance(m)/2, lado)
            if o.geom_type == 'LineString' and par[0].distance(o.interpolate(o.length/2)) < par[0].distance(m)-.3: a = o; break
    P = np.array(a.coords)[:, :2]
    for _ in range(3): P = np.vstack([P[:1], *[np.array([.75*p+.25*q, .25*p+.75*q]) for p, q in zip(P[:-1], P[1:])], P[-1:]])
    a = LineString(P); n = int(a.length//4); return np.array([a.interpolate(k*a.length/n).coords[0] for k in range(n+1)])
def construye(A, SUB, suelo, zona, vias, estaciones, entradas, libre, ocupa):
    """vias: [(tipo, LineString)], estaciones: [(tipo, nombre, xz)], entradas: [xz] -> (lista para el juego, ascensores)"""
    A.ANDENES = []; A.ROTULOS = []; lineas, asc, hechos = [], [], []; SUB.extra = getattr(SUB, 'extra', [])
    for tipo in ('subway', 'rail'):
        P = eje([l for t, l in vias if t == tipo], zona) if any(t == tipo for t, _ in vias) else None
        if P is None: continue
        D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1, keepdims=True); W = np.c_[-D[:, 1], D[:, 0]]; S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); L = S[-1]
        tapa = np.min([np.minimum(SUB.y((P+W*o)[:, 0], (P+W*o)[:, 1])-9.6, suelo((P+W*o)[:, 0], (P+W*o)[:, 1])-18) for o in (-HE, 0, HE)], axis=0)
        for P2, Y2 in hechos:      # si pasa cerca de otra línea, por debajo
            d = np.linalg.norm(P[:, None]-P2[None], axis=2); c = d.min(1) < 17; tapa = np.where(c, np.minimum(tapa, Y2[d.argmin(1)]-9.0), tapa)
        m, b = np.polyfit(S, tapa, 1); m = float(np.clip(m, -.035, .035))
        es = [(float(np.linalg.norm(P-q, axis=1).min()), n, q) for t, n, q in estaciones if t == tipo]; es = min(es, key=lambda e: e[0]) if es else (0, 'Metro' if tipo == 'subway' else 'Rodalies', P[len(P)//2])
        sc = float(np.clip(S[np.linalg.norm(P-es[2], axis=1).argmin()], LS/2+14, L-LS/2-14)) if L > LS+30 else L/2
        f_ = S-sc; f_ = np.sign(f_)*np.maximum(np.abs(f_)-LS/2-6, 0); y = m*f_; y = y+np.min(tapa-y); hechos.append((P, y))      # la estación, llana; la pendiente, solo en los túneles
        def cj(i, o, dy, t, mat, col=(1, 1, 1), ch=False, a=0.0): A.caja('subsol', 'detalle', mat, ((P[i, 0]+P[i+1, 0])/2+W[i, 0]*o+D[i, 0]*a, (y[i]+y[i+1])/2+dy, (P[i, 1]+P[i+1, 1])/2+W[i, 1]*o+D[i, 1]*a), t, tuple((P[i+1]-P[i])/np.linalg.norm(P[i+1]-P[i])), col, ch)
        ant = None; az = (.55, .75, 1.35) if tipo == 'subway' else (1.35, .85, .5)
        for i in range(len(P)-1):
            sm = (S[i]+S[i+1])/2; l = S[i+1]-S[i]+.12; st = abs(sm-sc) < LS/2; hw, hc = (HE, 7.7) if st else (HW, 7.4)      # altos a propósito: hay que poder correr y saltar sobre los trenes
            cj(i, 0, -.25, (l, .5, 2*hw), 'cl_suelo', (.7, .7, .7), True); cj(i, 0, hc+.2, (l, .4, 2*hw+.8), 'cl_suelo', (.8, .8, .85), True)
            for g in (-1, 1):
                cj(i, g*(hw+.2), hc/2, (l, hc, .4), 'cl_suelo' if st else 'cl_ladrillo', (1.3, 1.3, 1.3) if st else (1, 1, 1), True)
                if st:
                    cj(i, g*(hw+PAN)/2, .585, (l, 1.17, hw-PAN), 'cl_suelo', (1.15, 1.12, 1.05), True); cj(i, g*(PAN+.35), 1.185, (l, .03, .32), 'cl_aviso', (1, .85, .2)); cj(i, g*(hw-.02), 2.3, (l, .5, .06), 'cl_luz', az)
                    cj(i, g*4.9, hc-.12, (2.8, .08, .30), 'cl_luz', (1.2, 1.2, 1.15)); p = P[i]+W[i]*g*4.9; SUB.extra.append((p[0], y[i]+hc-.6, p[1], (1.0, .98, .92), 2.0))
                    if i % 3 == 0: cj(i, g*5.9, hc/2+.58, (.5, hc-1.16, .5), 'cl_metal', (1.1, 1.1, 1.15), True)      # pilares
                    if i % 6 == 2: cj(i, g*(hw-.45), 1.62, (2.6, .10, .5), 'cl_madera', (1.2, 1.0, .8), True); cj(i, g*(hw-.45), 1.37, (2.2, .4, .1), 'cl_metal')
                    if i % 6 == 4: cj(i, g*5.9, 3.75, (3.9, .08, .08), 'cl_tubo', (1, 1, 1), True)                     # barras para colgarse sobre el andén
                else: cj(i, g*(HW+3.55)/2, .5, (l, 1.0, HW-3.55), 'cl_suelo', (.9, .9, .9), True); cj(i, g*(HW-.15), 2.6, (l, .16, .16), 'cl_tubo', (.9, .7, .5)); cj(i, g*(HW-.12), 2.95, (l, .08, .08), 'cl_tubo', (.6, .8, .7))      # acera de servicio y tuberías
                for r in (-.72, .72): cj(i, g*VIA+r, .07, (l, .14, .08), 'cl_metal', (1.4, 1.4, 1.5))
                for q in (-1.3, 0, 1.3): cj(i, g*VIA, .02, (.26, .07, 2.3), 'cl_madera', (.7, .6, .5), a=q)
            if not st and i % 3 == 0:
                g = 1 if i % 6 == 0 else -1; cj(i, g*(HW-.06), 3.6, (.5, .22, .1), 'cl_luz', (1.0, .75, .42)); p = P[i]+W[i]*g*(HW-.7); SUB.extra.append((p[0], y[i]+3.5, p[1], (1.0, .70, .38), 1.8))
            if ant is not None and ant != st:
                for g in (-1, 1): A.caja('subsol', 'detalle', 'cl_suelo', (P[i, 0]+W[i, 0]*g*(HE+HW)/2, y[i]+3.85, P[i, 1]+W[i, 1]*g*(HE+HW)/2), (.4, 7.7, HE-HW+.4), tuple(D[i]), (1.2, 1.2, 1.2), True)
            ant = st
        for i in (0, len(P)-1): A.caja('subsol', 'detalle', 'cl_tapa', (P[i, 0], y[i]+3.7, P[i, 1]), (.3, 7.4, 2*HW), tuple(D[i]), (0, 0, 0), True)       # boca negra: el túnel sigue, el mapa no
        # ascensores: de la calle al andén y vuelta (los de verdad están en las bocas de metro de OSM)
        q0 = np.array([np.interp(sc, S, P[:, 0]), np.interp(sc, S, P[:, 1])]); ys = float(np.interp(sc, S, y)); n = 0; cand = sorted(entradas, key=lambda e: np.linalg.norm(e-q0))[:8]+[q0]
        for e in cand:
            if n >= 2: break
            for r in (0, 3, 5, 8, 11, 15, 20, 27, 35):
                hit = next((e+np.array([math.cos(a), math.sin(a)])*r for a in np.arange(0, 6.28, .5) if libre(e+np.array([math.cos(a), math.sin(a)])*r)), None)
                if hit is not None: break
            if hit is None or any(np.linalg.norm(hit-np.array(x[0:3:2])) < 25 for x in asc): continue
            g = 1 if n == 0 else -1; sp = sc+g*18; i = int(np.clip(np.searchsorted(S, sp), 0, len(P)-2)); pl = P[i]+W[i]*g*6.6; fr = D[i]*-g; yp = y[i]+1.17; gy = float(suelo(*hit)); d = np.array([1.0, 0.0]); ocupa(hit)
            for sx, sz in ((-1.15, 0), (0, 1.15), (0, -1.15)): A.caja('estimado', 'detalle', 'vidrio', (hit[0]+sx, gy+1.45, hit[1]+sz), (.06, 2.5, 2.3) if sx else (2.3, 2.5, .06), (1, 0), (.55, .65, .72), True)
            for sx in (-1.15, 1.15):
                for sz in (-1.15, 1.15): A.caja('estimado', 'detalle', 'hierro', (hit[0]+sx, gy+1.4, hit[1]+sz), (.12, 2.8, .12), (1, 0), (1, 1, 1), True)
            A.caja('estimado', 'detalle', 'hierro', (hit[0], gy+2.9, hit[1]), (2.6, .22, 2.6), (1, 0), (1, 1, 1), True); A.caja('estimado', 'detalle', 'cl_luz', (hit[0]+1.32, gy+2.9, hit[1]), (.04, .26, 1.8), (1, 0), az); A.caja('estimado', 'detalle', 'cl_luz', (hit[0], gy+.04, hit[1]), (1.5, .05, 1.5), (1, 0), (.15, .4, .7))
            A.caja('subsol', 'detalle', 'cl_luz', (pl[0], yp+.03, pl[1]), (1.5, .05, 1.2), tuple(D[i]), (.10, .5, .22)); SUB.extra.append((pl[0], yp+1.4, pl[1], (.4, 1.0, .6), 1.4)); a_ = pl+fr*3.0
            asc.append([float(hit[0]), gy, float(hit[1]), float(a_[0]), float(yp)+.15, float(a_[1]), float(fr[0]), float(fr[1])]); A.ANDENES.append((es[1], (float(a_[0]), float(yp)+.15, float(a_[1])), (float(fr[0]), float(fr[1])), (float((pl+fr*6.5)[0]), float(yp), float((pl+fr*6.5)[1])))) if n == 0 else None; _totem(A, hit, gy, es[1], tipo); asc.append([float(pl[0]), float(yp), float(pl[1]), float(hit[0]+3.2), float(suelo(hit[0]+3.2, hit[1]))+.2, float(hit[1]), 1.0, 0.0]); n += 1
        r2 = lambda Q: [[round(float(v), 2) for v in q] for q in Q]
        lineas.append({'tipo': tipo, 'nombre': es[1], 'vias': [r2(np.c_[(P+W*VIA)[:, 0], y+.14, (P+W*VIA)[:, 1]]), r2(np.c_[(P-W*VIA)[:, 0], y+.14, (P-W*VIA)[:, 1]][::-1])], 'para': [round(sc, 2), round(float(L-sc), 2)], 'coches': 3, 'bajo': True})
        print('metro', tipo, es[1], 'túnel', round(L), 'm, vía entre', round(float(y.min()), 1), 'y', round(float(y.max()), 1), 'pendiente %.1f %%' % (100*m), 'ascensores', n)
    return lineas, asc

def _totem(A, q, y, nom, tipo):
    """Poste alto con rombo iluminado: la boca se ve desde lejos."""
    c = (q[0]-1.9, q[1]); col = (.40, .02, .02) if tipo == 'subway' else (.36, .14, .02); A.prisma('estimado', 'detalle', 'hierro', (c[0], y, c[1]), .09, .07, 4.0, 8, (1, 1, 1), True)
    for u in ((1, 0), (0, 1)):
        k = .62; m = (c[0], y+4.55, c[1]); vs = [(m[0]-u[0]*k, m[1], m[2]-u[1]*k), (m[0], m[1]-k, m[2]), (m[0]+u[0]*k, m[1], m[2]+u[1]*k), (m[0], m[1]+k, m[2])]; A.add((A.sec(*q), 'estimado', 'detalle', 'cl_luz'), vs, [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)], col)
    A.ROTULOS.append([float(c[0]), float(y)+3.45, float(c[1]), 0, 0, 'boca', ('METRO · ' if tipo == 'subway' else 'TREN · ')+nom, 0, 0]); A.est['tótems de metro'] += 1
def tranvia(A, lineas, para, suelo, zona, nombre, tierra):
    """Tranvía por la calle (railway=tram de OSM): carriles a ras de suelo y dos recorridos para el juego"""
    u = unary_union(lineas).intersection(zona.buffer(-7)); u = linemerge(u) if u.geom_type != 'LineString' else u; g = sorted([l for l in (u.geoms if hasattr(u, 'geoms') else [u]) if l.geom_type == 'LineString'], key=lambda l: -l.length)[:2]; vias = []; pa = []
    if not g or g[0].length < 90: print('tranvía: sin recorrido', [round(l.length) for l in g]); return None
    for l in g:
        if l.length < 90: continue
        n = int(l.length//3); P = np.array([l.interpolate(k*l.length/n).coords[0][:2] for k in range(n+1)]); D = np.gradient(P, axis=0); D /= np.linalg.norm(D, axis=1, keepdims=True); W = np.c_[-D[:, 1], D[:, 0]]
        y = np.array([max(float(suelo(*(q+w*o))) for o in (-1.2, 0, 1.2)) for q, w in zip(P, W)]); y = np.convolve(np.pad(y, 3, 'edge'), np.ones(7)/7, 'valid')
        for i in range(n):
            u_ = P[i+1]-P[i]; L_ = float(np.linalg.norm(u_)); u_ = tuple(u_/L_)
            for r in (-.72, .72): c = (P[i]+P[i+1])/2+W[i]*r; A.caja('estimado', 'detalle', 'cl_metal', (c[0], (y[i]+y[i+1])/2+.03, c[1]), (L_+.08, .06, .08), u_, (.5, .5, .52))
        ot = [np.array(o.interpolate(o.project(Point(P[len(P)//2]))).coords[0][:2]) for o in g if o is not l]; S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); sp = float(np.clip(S[np.linalg.norm(P-para, axis=1).argmin()], 40, S[-1]-40)); Q = np.c_[P[:, 0], y, P[:, 1]]
        lado = -1.0 if ot and np.dot(ot[0]-P[len(P)//2], W[len(P)//2]) > 0 else 1.0      # andén bajo por fuera, a ras de la puerta, con rampa en las puntas
        for i in range(n):
            sm = (S[i]+S[i+1])/2; k = abs(sm-sp); u_ = P[i+1]-P[i]; L_ = float(np.linalg.norm(u_)); u_ = tuple(u_/L_)
            if k < 27:
                h = 1.02 if k < 22 else .55; c = (P[i]+P[i+1])/2+W[i]*lado*2.75; A.caja('estimado', 'detalle', 'cl_suelo', (c[0], (y[i]+y[i+1])/2+h/2-.25, c[1]), (L_+.1, h+.5, 2.5), u_, (.8, .8, .78), True)
                c = (P[i]+P[i+1])/2+W[i]*lado*1.66; h == 1.02 and A.caja('estimado', 'detalle', 'cl_aviso', (c[0], (y[i]+y[i+1])/2+1.03, c[1]), (L_+.1, .03, .25), u_, (.6, .5, .15))
        if len(vias) == 1 and np.dot(P[-1]-P[0], np.array(vias[0][-1])[[0, 2]]-np.array(vias[0][0])[[0, 2]]) > 0: Q = Q[::-1]; sp = float(S[-1]-sp)
        vias.append([[round(float(v), 2) for v in q] for q in Q]); pa.append(round(sp, 2))
    print('tranvía', nombre, [round(l.length) for l in g]); return {'tipo': 'tram', 'nombre': nombre, 'vias': vias, 'para': pa, 'coches': 3, 'bajo': False}
