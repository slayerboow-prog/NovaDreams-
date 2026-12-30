"""Alcantarillado bajo un distrito: red de túneles que sigue las calles, colectores con corriente, cisternas y pozos de registro.
Capa 'subsol' (añadida: no es geometría real). A = módulo con add/caja/prisma/COL/sec/tria/piezas/anillos/est; suelo(x, z) = calle."""
import math, heapq, collections, random, numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union, linemerge, substring
from shapely.prepared import prep
from scipy.spatial import cKDTree
from scipy.ndimage import minimum_filter, gaussian_filter, distance_transform_edt
from PIL import Image, ImageDraw
HB, HC, CAN, CANC = 3.0, 4.6, .85, 2.9
ANI = [(1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0)]      # vuelta al pozo        # medio ancho de galería y de colector; medio ancho del canal en cada uno
def chai(P, n=2):
    P = [np.array(p, float) for p in P]
    for _ in range(n):
        o = [P[0]]
        for a, b in zip(P[:-1], P[1:]): o += [a*.75+b*.25, a*.25+b*.75]
        P = o+[P[-1]]
    return P
class Red:
    def __init__(s, lineas, zona, suelo, tierra, prohibido, ncol=4, semilla=5):
        s.rn = random.Random(semilla); s.suelo = suelo; Z = zona.buffer(-7); s.zona = zona
        L = []; ac = Polygon()                                  # se eligen calles que cubran todo el mapa sin amontonarse
        for l in sorted(lineas, key=lambda l: -l.length):
            for g in (lambda k: k.geoms if hasattr(k, 'geoms') else [k])(l.intersection(Z)):
                if g.geom_type != 'LineString' or g.length < 9: continue
                Q = [g.interpolate(t) for t in np.linspace(0, g.length, max(3, int(g.length/5)))]; runs = [[]]
                for q in Q:
                    if tierra(q.x, q.y): runs[-1].append(q)
                    elif runs[-1]: runs.append([])
                for P in runs:
                    if len(P) < 3 or (not ac.is_empty and sum(ac.distance(q) < 30 for q in P) > len(P)*.5): continue
                    g2 = LineString([(q.x, q.y) for q in P]).simplify(1.2); L.append(g2); ac = unary_union([ac, g2.buffer(1)])
        def grupos(L):
            G = [g for g in (lambda u: u.geoms if hasattr(u, 'geoms') else [u])(unary_union([l.buffer(HB*.9) for l in L]))]; return G
        G = grupos(L)                                           # todo conectado: puentes entre trozos sueltos
        while len(G) > 1:
            G.sort(key=lambda g: g.area); a = G[0]; b = min(G[1:], key=lambda g: g.distance(a)); p, q = shapely.shortest_line(a, b).coords; v = np.subtract(q, p); v = v/max(np.linalg.norm(v), 1e-6); L.append(LineString([np.subtract(p, v*3), np.add(q, v*3)])); G = grupos(L)
        n = unary_union(L); s.L = [g for g in (n.geoms if hasattr(n, 'geoms') else [n])]
        # nodos cercanos se funden, para que haya camino
        nd = []; 
        def nodo(p):
            for k, q in enumerate(nd):
                if math.dist(p, q) < 6.5: return k
            nd.append(p); return len(nd)-1
        gr = collections.defaultdict(dict)
        for g in s.L:
            a, b = nodo(g.coords[0]), nodo(g.coords[-1])
            if a != b and g.length < gr[a].get(b, (1e9,))[0]: gr[a][b] = (g.length, g); gr[b][a] = (g.length, g)
        s.nd = nd; s.gr = gr; s.col = []; usa = set()
        def dij(o):
            D = {o: 0}; V = {}; h = [(0, o)]
            while h:
                d, k = heapq.heappop(h)
                if d > D[k]: continue
                for m, (l, g) in gr[k].items():
                    if (min(k, m), max(k, m)) in usa: continue
                    if d+l < D.get(m, 1e9): D[m] = d+l; V[m] = k; heapq.heappush(h, (d+l, m))
            return D, V
        for _ in range(ncol):                                   # colectores: los recorridos más largos que se pueden hacer sin repetir
            best = (0,)
            for o in list(gr)[:]:
                D, V = dij(o); m = max(D, key=D.get)
                if D[m] > best[0]: best = (D[m], o, m, V)
            if best[0] < 90: break
            _, o, m, V = best; r = [m]
            while r[-1] != o: r.append(V[r[-1]])
            P = []
            for a, b in zip(r[:-1], r[1:]):
                g = list(gr[a][b][1].coords); g = g if math.dist(g[0], nd[a]) < math.dist(g[-1], nd[a]) else g[::-1]; P += g; usa.add((min(a, b), max(a, b)))
            l = LineString([p for k, p in enumerate(P) if not k or math.dist(p, P[k-1]) > .05]).simplify(2.0); l = LineString(chai(list(l.coords), 3))
            if l.length > 420: l = substring(l, 0, 420)
            s.col.append(l)
        s.cis = []                                              # cisternas en los cruces grandes
        for k in sorted(gr, key=lambda k: -len(gr[k])):
            p = Point(nd[k])
            if len(gr[k]) >= 3 and Z.buffer(-6).contains(p) and all(math.dist(nd[k], c) > 45 for c in s.cis) and all(l.distance(p) > 14 for l in s.col): s.cis.append(tuple(nd[k]))
            if len(s.cis) >= 7: break
        s.CO = unary_union([l.buffer(HC) for l in s.col]) if s.col else Polygon(); s.poli = unary_union([l.buffer(HB) for l in s.L]+[s.CO]+[Point(c).buffer(9) for c in s.cis]).buffer(-.3).buffer(.3)
        s.canal = unary_union([l.buffer(CANC) for l in s.col]+[l.buffer(CAN) for l in s.L]).difference(unary_union([Point(c).buffer(8) for c in s.cis]) if s.cis else Polygon()).intersection(s.poli.buffer(-.9))
        s.RR = .5; b0, b1, b2, b3 = s.poli.bounds; s.bx0, s.bz0 = b0-4, b1-4; im = Image.new('1', (int((b2-b0+8)/s.RR), int((b3-b1+8)/s.RR)), 0); dr = ImageDraw.Draw(im); px = lambda c: [((x-s.bx0)/s.RR, (z-s.bz0)/s.RR) for x, z in c]
        for g in (s.poli.geoms if hasattr(s.poli, 'geoms') else [s.poli]):
            dr.polygon(px(g.exterior.coords), fill=1)
            for h in g.interiors: dr.polygon(px(h.coords), fill=0)
        s.DT = distance_transform_edt(np.array(im))*s.RR       # distancia a la pared, para la bóveda
        # cota: por debajo de la calle, con pendiente suave (envolvente inferior)
        s.x0, s.z0, x1, z1 = s.poli.buffer(12).bounds; s.R = 2.0; X, Zz = np.meshgrid(np.arange(s.x0, x1, s.R), np.arange(s.z0, z1, s.R)); h = minimum_filter(suelo(X, Zz), size=9)-8.0
        for _ in range(4):
            for ax in (0, 1):
                for sg in (1, -1):
                    B = np.moveaxis(h, ax, 0)[::sg]
                    for i in range(1, len(B)): B[i] = np.minimum(B[i], B[i-1]+.16*s.R)
        s.h = np.minimum(gaussian_filter(h, 2.5), h+.6)
        # pozos de registro repartidos por todo el mapa
        s.pozos = []; axis = unary_union(s.L)
        cand = [np.array(g.interpolate(t).coords[0]) for g in s.L for t in np.arange(3, max(g.length-2, 3.1), 3.0)]; s.rn.shuffle(cand)
        for sep in (52, 40):
            for c in cand:
                if all(math.dist(c, p) > sep for p in s.pozos) and not s.CO.buffer(1).contains(Point(c)) and all(math.dist(c, q) > 13 for q in s.cis) and tierra(*c) and not prohibido.intersects(Point(c).buffer(2.6)) and np.ptp(suelo(c[0]+np.array([-1.3, 1.3, -1.3, 1.3]), c[1]+np.array([-1.3, -1.3, 1.3, 1.3]))) < .9: s.pozos.append(c)
        for l in s.col:                                         # y uno junto a la salida de cada colector
            for t in (4.0, l.length-4.0):
                p = np.array(l.interpolate(t).coords[0]); q = min(s.pozos, key=lambda w: math.dist(w, p)) if s.pozos else None
        s.hoyos = [box(c[0]-1.5, c[1]-1.5, c[0]+1.5, c[1]+1.5) for c in s.pozos]; s.HO = unary_union(s.hoyos)
        if s.pozos: s.canal = s.canal.difference(unary_union([Point(p).buffer(2.4) for p in s.pozos]))
        if s.col: s.canal = unary_union([s.canal, unary_union([l.buffer(CANC) for l in s.col]).intersection(s.poli.buffer(-.9))])      # el canal de los colectores no se corta
        print('subsuelo: galerías', round(sum(g.length for g in s.L)), 'm, superficie', round(s.poli.area), 'm2, pozos', len(s.pozos), 'colectores', [round(l.length) for l in s.col], 'cisternas', len(s.cis))
    def dist(s, x, z):
        j = np.clip(((np.asarray(x, float)-s.bx0)/s.RR).astype(int), 0, s.DT.shape[1]-1); i = np.clip(((np.asarray(z, float)-s.bz0)/s.RR).astype(int), 0, s.DT.shape[0]-1); return s.DT[i, j]
    def y(s, x, z):
        u = np.clip((np.asarray(x, float)-s.x0)/s.R, 0, s.h.shape[1]-1.001); v = np.clip((np.asarray(z, float)-s.z0)/s.R, 0, s.h.shape[0]-1.001); i, j = v.astype(int), u.astype(int); a, b = v-i, u-j
        return s.h[i,j]*(1-a)*(1-b)+s.h[i+1,j]*a*(1-b)+s.h[i,j+1]*(1-a)*b+s.h[i+1,j+1]*a*b
    def techo(s, x, z, d): d = np.clip(d, 0, 9); return s.y(x, z)+2.35+1.75*np.sqrt(np.clip(1-(1-np.clip(d/3.0, 0, 1))**2, 0, 1))+np.clip(d-3.0, 0, 5)*.30
    def construye(s, A):
        SEC = A.SEC; PR = {}; lam = []; K = 2.0; bd = s.poli.boundary; x0, z0, x1, z1 = s.poli.bounds; Y = lambda x, z: float(s.y(x, z))
        def malla(sc, mat, vs, tr, col=(1,1,1), choca=False, niv='detalle'):
            A.add((sc, 'subsol', niv, mat), vs, tr, col)
            if choca: A.COL[sc]['suelo'].extend(round(float(q), 3) for t in tr for i in t for q in vs[i])
        seco = s.poli.difference(s.canal); prs = prep(s.poli); tapa = s.poli.difference(s.HO); PG = [prep(seco), prep(s.canal), prep(tapa)]
        def trozos(g, pg, c): return [c] if pg.contains(c) else A.piezas(g.intersection(c), .01) if pg.intersects(c) else []
        for gx in range(math.floor(x0/K), math.ceil(x1/K)):
            for gz in range(math.floor(z0/K), math.ceil(z1/K)):
                c = box(gx*K, gz*K, (gx+1)*K, (gz+1)*K)
                if not prs.intersects(c): continue
                sc = A.sec((gx+.5)*K, (gz+.5)*K)
                for g, pg, dy, mat in ((seco, PG[0], 0, 'cl_suelo'), (s.canal, PG[1], -.62, 'cl_suelo'), (s.canal, PG[1], -.20, 'aiguota')):
                    for p in trozos(g, pg, c):
                        v, t = A.tria(p); h = s.y(v[:, 0], v[:, 1])+dy; malla(sc, mat, [(a, float(b), d) for (a, d), b in zip(v, h)], t, (1,1,1), mat != 'aiguota')
                for p in trozos(tapa, PG[2], c):
                    v, t = A.tria(p); d = s.dist(v[:, 0], v[:, 1]); h = s.techo(v[:, 0], v[:, 1], d); malla(sc, 'cl_ladrillo', [(a, float(b), e) for (a, e), b in zip(v, h)], [(a, d_, b) for a, b, d_ in t], (1,1,1), True)
        def muro(r, ya, yb, mat, fuera, paso=2.0):
            for a, b in zip(r[:-1], r[1:]):
                L = math.dist(a, b); k = max(1, int(L/paso))
                if L < .02: continue
                n = np.array([b[1]-a[1], a[0]-b[0]])/L*(1 if fuera else -1)
                for w in range(k):
                    p, q = a+(b-a)*w/k, a+(b-a)*(w+1)/k; m = (p+q)/2; vs = [(p[0], ya(*p), p[1]), (q[0], ya(*q), q[1]), (q[0], yb(*q), q[1]), (p[0], yb(*p), p[1])]; f = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); malla(A.sec(*m), mat, vs, [(0,1,2),(0,2,3)] if f[0]*n[0]+f[2]*n[1] > 0 else [(0,2,1),(0,3,2)], (1,1,1), True)
        for p in A.piezas(s.poli):
            for r in A.anillos(p): muro(r, Y, lambda x, z: Y(x, z)+2.36, 'cl_ladrillo', False)
        for p in A.piezas(s.canal):
            for r in A.anillos(p): muro(r, lambda x, z: Y(x, z)-.62, Y, 'cl_suelo', False)
        # pozos: hueco en la bóveda, paredes hasta la calle y plataformas alternas para bajar y volver a subir
        for c, h in zip(s.pozos, s.hoyos):
            y0 = Y(*c); g = lambda x, z: float(s.suelo(x, z)); yt = min(g(c[0]+a, c[1]+b) for a in (-1.45, 1.45) for b in (-1.45, 1.45)); r = A.anillos(h)[0]; bj = lambda x, z: float(s.techo(x, z, s.dist(x, z)))-.05; muro(r, bj, lambda x, z: g(x, z)+.02, 'cl_ladrillo', False)
            muro(r, lambda x, z: g(x, z)-.02, lambda x, z: g(x, z)+.14, 'hierro', True, 9); H = yt-y0; nr = max(4, round(H/.6)); dd = H/nr; ce = 1.0
            A.caja('subsol', 'detalle', 'cl_ladrillo', (c[0], y0+H/2, c[1]), (.5, H, .5), (1, 0), (1,1,1), True)      # rampa de caracol alrededor de un machón: se baja y se sube andando
            for k in range(nr):
                (i0, j0), (i1, j1), (i2, j2) = (ANI[(2*k) % 8], ANI[(2*k+1) % 8], ANI[(2*k+2) % 8]); ya = yt-k*dd; yb = ya-dd; sc = A.sec(c[0], c[1])
                if k: A.caja('subsol', 'detalle', 'cl_metal', (c[0]+i0*ce, ya-.06, c[1]+j0*ce), (ce, .12, ce), (1, 0), (1,1,1), True)
                ux, uz = (i2-i0)/2, (j2-j0)/2; hi = [(c[0]+i1*ce-ux*ce/2-uz*w*ce/2, ya, c[1]+j1*ce-uz*ce/2+ux*w*ce/2) for w in (-1, 1)]; lo = [(c[0]+i1*ce+ux*ce/2-uz*w*ce/2, yb, c[1]+j1*ce+uz*ce/2+ux*w*ce/2) for w in (1, -1)]; q = hi+lo
                f = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); A.add((sc, 'subsol', 'detalle', 'cl_metal'), q, [(0,1,2),(0,2,3)] if f[1] > 0 else [(0,2,1),(0,3,2)], (1,1,1)); A.COL[sc]['convexos'].append(['subsol']+[round(float(v), 3) for u in q+[(x, y-.14, z) for x, y, z in q] for v in u])
            lam.append((c[0], y0+H*.55, c[1], (.75,.85,1.0), 1.3)); s.boca(A, c, g); A.caja('subsol', 'detalle', 'cl_luz', (c[0]-2.25, y0+.03, c[1]), (1.1, .06, 1.1), (1, 0), (.10,.5,.22)); lam.append((c[0]-2.25, y0+.6, c[1], (.3,1.0,.5), 1.1)); s.salidas.append([float(c[0])-2.25, y0, float(c[1]), float(c[0])+3.3, g(c[0]+3.3, c[1])+.25, float(c[1]), 1.0, 0.0])
        # luces, tuberías con las que balancearse y rótulos de galería
        hechas = []
        for g in s.L:
            t = 3.0
            while t < g.length-1:
                p = np.array(g.interpolate(t).coords[0]); q = np.array(g.interpolate(min(t+.5, g.length)).coords[0]); u = q-p; u = u/max(np.linalg.norm(u), 1e-6); w = np.array([-u[1], u[0]]); t += 9.5
                if any(math.dist(p, k) < 7.5 for k in hechas): continue
                hechas.append(p); y = Y(*p); R = 1.0
                while s.dist(*(p+w*(R+.25))) > 0 and R < 9.5: R += .25
                e = p+w*(R-.10); A.caja('subsol', 'detalle', 'cl_metal', (e[0], y+2.15, e[1]), (.34, .22, .16), u); A.caja('subsol', 'detalle', 'cl_luz', (e[0]-w[0]*.09, y+2.15, e[1]-w[1]*.09), (.26, .14, .06), u, (1.0,.72,.38)); lam.append((*(p+w*(R-.6))[:1], y+2.1, (p+w*(R-.6))[1], (1.0,.66,.34), 1.5))
                R2 = 1.0
                while s.dist(*(p-w*(R2+.25))) > 0 and R2 < 9.5: R2 += .25
                if R+R2 < 10.5 and not s.HO.intersects(Point(p).buffer(3)): a, b = p+w*(R-.02), p-w*(R2-.02); A.caja('subsol', 'detalle', 'cl_tubo', ((a[0]+b[0])/2, y+2.98, (a[1]+b[1])/2), (R+R2, .08, .08), w, (1,1,1), True); s.barras.append((p, y+2.98, w))
        for p, g in [(l, l) for l in s.L]:                      # tubería larga pegada a la pared
            for a, b in zip(list(g.coords)[:-1], list(g.coords)[1:]):
                a, b = np.array(a), np.array(b); L = math.dist(a, b)
                if L < 4: continue
                u = (b-a)/L; w = np.array([-u[1], u[0]]); k = max(1, int(L/6))
                for i in range(k):
                    m = a+(b-a)*(i+.5)/k-w*(HB-.24)
                    if 0 < float(s.dist(*m)) < .8: y = Y(*m); A.caja('subsol', 'detalle', 'cl_tubo', (m[0], y+1.75, m[1]), (L/k+.05, .26, .26), u, (.8,.95,.8) if i % 5 else (1.2,.6,.4)); A.caja('subsol', 'detalle', 'cl_tubo', (m[0], y+1.42, m[1]), (L/k+.05, .13, .13), u, (1.1,.9,.6))
        for c in s.cis:                                         # cisternas: pilares, bloques y vigas para jugar
            c = np.array(c); y = Y(*c); s.salas.append([float(c[0]), y, float(c[1])])
            for k in range(6): a = k*math.pi/3+.3; q = c+np.array([math.cos(a), math.sin(a)])*5.6; A.caja('subsol', 'detalle', 'cl_ladrillo', (q[0], y+2.9, q[1]), (.85, 6.2, .85), (1, 0), (1,1,1), True); lam.append((q[0]*.8+c[0]*.2, y+2.6, q[1]*.8+c[1]*.2, (.45,.85,.80) if k % 2 else (1.0,.62,.30), 1.6))
            for k, (h_, r_) in enumerate(((.55, 1.4), (1.1, 2.6), (1.7, 3.2), (2.3, 2.4))): a = k*1.5+.8; q = c+np.array([math.cos(a), math.sin(a)])*r_; A.caja('subsol', 'detalle', 'cl_suelo', (q[0], y+h_/2-.1, q[1]), (1.2, h_+.2, 1.2), (math.cos(a), math.sin(a)), (1,1,1), True)
            for k in range(3): a = k*math.pi/3+.3; v = np.array([math.cos(a), math.sin(a)])*5.3; A.caja('subsol', 'detalle', 'cl_tubo', (c[0], y+3.35+.02*k, c[1]), (10.6, .09, .09), v/5.3, (1,1,1), True)
        # colectores: canal ancho con corriente y obstáculos
        for l in s.col: s.tob.append(tobogan(A, [(p[0], Y(p[0], p[1])-.62, p[1]) for p in (l.interpolate(t).coords[0] for t in np.arange(0, l.length, 1.0))], CANC-.35, s.rn, 'subsol', lam))
        # luz horneada en los vértices
        T = cKDTree([q[:3] for q in lam]); LC = np.array([[*q[3], q[4]] for q in lam])
        for k, (v, t, c, uv) in A.G.items():
            if k[1] != 'subsol' or k[2] == 'base' or k[3] in ('cl_luz', 'corrent') or not len(v): continue
            V = np.array(v, float); d, i = T.query(V, k=min(6, len(lam))); f = .62*LC[i][..., 3]/(1+(d/2.1)**2)*np.clip(1.15-d/13, 0, 1); col = (LC[i][..., :3]*f[..., None]).sum(1)+np.array([.045, .055, .065]); C = np.array([q[:3] for q in c])*np.clip(col, 0, 1.9)*.5; c[:] = [(*q, 1.0) for q in C]
    barras = None
    def boca(s, A, c, g):
        """Lo que se ve desde la calle: marco, tapas levantadas y valla baja con hueco para entrar"""
        y = g(*c)
        for sx in (-1, 1): A.caja('subsol', 'base', 'cl_tapa', (c[0]+sx*2.2, y+.06, c[1]), (1.15, .06, 2.8), (1, 0), (.5,.5,.5))
        for sz in (-1, 1):
            z = c[1]+sz*1.75; A.caja('subsol', 'base', 'cl_aviso', (c[0], y+.80, z), (3.0, .22, .06), (1, 0), (.5,.5,.5), True)
            for sx in (-1, 1): A.caja('subsol', 'base', 'cl_aviso', (c[0]+sx*1.45, y+.45, z), (.07, .9, .07), (1, 0), (.5,.5,.5))
def tobogan(A, P, hw, rn, capa, lam, kc=1.0, cada=2):
    """Obstáculos y agua con corriente sobre una línea P [(x, y del fondo, z)] de medio ancho hw. Devuelve lo que necesita el juego"""
    P = np.array(P, float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); H = T[:, [0, 2]]/np.linalg.norm(T[:, [0, 2]], axis=1, keepdims=True); W = np.c_[-H[:, 1], H[:, 0]]; S = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); ob = []
    for i in range(len(P)-1):                                   # lámina de agua con las coordenadas a lo largo, para que corra
        a, b = P[i], P[i+1]; q = [(a[0]+W[i][0]*k*hw, a[1]+.10, a[2]+W[i][1]*k*hw) for k in (-1, 1)]+[(b[0]+W[i+1][0]*k*hw, b[1]+.10, b[2]+W[i+1][1]*k*hw) for k in (1, -1)]; f = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); A.add((A.sec(a[0], a[2]), capa, 'detalleuv', 'corrent'), q, [(0,1,2),(0,2,3)] if f[1] > 0 else [(0,2,1),(0,3,2)], (1,1,1), [(0, S[i]/4), (1, S[i]/4), (1, S[i+1]/4), (0, S[i+1]/4)])
    s = 22.0; prev = None; lado = 1
    while s < S[-1]-12:
        i = int(np.searchsorted(S, s)); p, w, u = P[i], W[i], H[i]; tipo = rn.choice([t for t in ('pilar', 'media', 'doble', 'viga', 'puerta', 'zigzag') if t != prev]); prev = tipo; lado = -lado if rn.random() < .7 else lado
        at = lambda k, d=0.0: (p[0]+w[0]*k+u[0]*d, p[2]+w[1]*k+u[1]*d)
        if tipo == 'pilar':
            for k, d in ((lado*hw*.45, 0), (-lado*hw*.55, 3.6)): q = at(k, d); A.prisma(capa, 'detalle', 'cl_aviso', (q[0], p[1]-.1, q[1]), .34, .34, 2.0, 10, (kc,kc,kc), True)
        elif tipo == 'media': q = at(lado*hw*.52); A.caja(capa, 'detalle', 'cl_aviso', (q[0], p[1]+.6, q[1]), (hw*.98, 1.3, .30), tuple(w), (kc,kc,kc), True)
        elif tipo == 'doble':
            for k in (-hw*.66, hw*.66): q = at(k); A.prisma(capa, 'detalle', 'cl_aviso', (q[0], p[1]-.1, q[1]), .42, .42, 2.0, 10, (kc,kc,kc), True)
        elif tipo == 'viga': q = at(0); A.caja(capa, 'detalle', 'cl_aviso', (q[0], p[1]+1.32, q[1]), (hw*2+.4, .30, .30), tuple(w), (kc,kc,kc), True)
        elif tipo == 'puerta':
            c_ = lado*hw*.25; g = .85
            for a, b in ((-hw, c_-g), (c_+g, hw)):
                if b-a > .2: q = at((a+b)/2); A.caja(capa, 'detalle', 'cl_aviso', (q[0], p[1]+.55, q[1]), (b-a, 1.2, .28), tuple(w), (kc,kc,kc), True)
        else:
            for k, d in ((lado*hw*.6, 0), (-lado*hw*.6, 4.2), (lado*hw*.6, 8.4)): q = at(k, d); A.caja(capa, 'detalle', 'cl_aviso', (q[0], p[1]+.5, q[1]), (hw*.75, 1.1, .28), tuple(w), (kc,kc,kc), True)
        ob.append([round(s, 1), tipo]); s += {'zigzag': 18, 'pilar': 13}.get(tipo, 10)+rn.uniform(0, 3.5)
    for i in range(0, len(P), 14):                              # flechas de sentido, luz verde al salir y roja al llegar
        lam.append((P[i][0], P[i][1]+2.4, P[i][2], (.35,.85,.9) if i % 28 else (.9,.75,.45), 1.4))
    A.est['metros de deslizamiento'] += S[-1]; A.est['obstáculos de deslizamiento'] += len(ob); return {'p': [[round(float(q), 2) for q in p] for p in P[::cada]], 'w': round(hw, 2), 'obst': ob, 'largo': round(float(S[-1]), 1)}
def nueva(*a, **k): r = Red(*a, **k); r.barras = []; r.salas = []; r.tob = []; r.salidas = []; return r
