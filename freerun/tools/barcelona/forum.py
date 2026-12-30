"""Parc del Fòrum (Barcelona / Sant Adrià) -> sectores para Godot. Uso: forum.py osm.json carpeta_raster salida
Capas: real (OSM + relieve y alturas láser del ICGC) · estimado (fachadas, barandillas, pilares) · parkour (añadido) · ambiente."""
import sys, os, json, heapq
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nucleo as N, subsol, time
_t = [time.time()]
def tic(n): print('   [%s %.1f s]' % (n, time.time()-_t[0])); _t[0] = time.time()
from nucleo import *
from PIL import Image, ImageDraw, ImageFilter
from shapely.strtree import STRtree
from shapely.prepared import prep
OSM, RAS, OUT = sys.argv[1:4]; os.makedirs(OUT, exist_ok=True); random.seed(11); rng = np.random.default_rng(11)
LA0, LO0, LA1, LO1 = 41.40953, 2.21974, 41.41430, 2.22879; N.centra(LA0, LO0, LA1, LO1); E = json.load(open(OSM))['elements']
Y0 = 9.5; MAR = -Y0; FK = ('f', 'f')
M_ = lambda x, y: xz(41.4075+y/111070, 2.2150+x/83400)      # metros del plano de estudio -> juego
# ---------------------------------------------------------------- relieve láser (1 m), con los muros afilados
RT = np.load(RAS+'/fterreny.npy').astype(float); RH = np.load(RAS+'/falcaria.npy').astype(float); SEA = np.isnan(RT)
from scipy import ndimage as ndi
lab, nl = ndi.label(SEA); tam = ndi.sum(SEA, lab, range(1, nl+1)); chico = np.isin(lab, [k+1 for k in range(nl) if tam[k] < 4000])      # huecos sin dato tierra adentro: no son mar, se rellenan con el terreno vecino
if chico.any(): ix = ndi.distance_transform_edt(SEA, return_distances=False, return_indices=True); RT[chico] = RT[ix[0][chico], ix[1][chico]]; SEA &= ~chico; print('huecos sin dato rellenados:', int(chico.sum()), 'm2')
RT[SEA] = -3.0; RH[SEA | np.isnan(RH)] = 0
def afila(A, r=2):                                             # Kuwahara: cada punto toma la media del cuadrante más liso
    P = np.pad(A, r, 'edge'); k = r+1; c = np.lib.stride_tricks.sliding_window_view(P, (k, k)); m, s = c.mean((2, 3)), c.std((2, 3)); H, W = A.shape
    M = np.stack([m[a:a+H, b:b+W] for a in (0, r) for b in (0, r)]); S = np.stack([s[a:a+H, b:b+W] for a in (0, r) for b in (0, r)]); i = S.argmin(0); return np.take_along_axis(M, i[None], 0)[0]
RA = afila(afila(RT, 3), 3); RA[SEA] = -3.0
def lee(A, x, z, cerca=False):
    x, z = np.asarray(x, float), np.asarray(z, float); la = N.CLA-z/N.KY; lo = N.CLO+x/N.KX; v = np.clip((41.4150-la)/.0075*833-.5, 0, 831.99); u = np.clip((lo-2.2190)/.01*835-.5, 0, 833.99)
    if cerca: return A[np.round(v).astype(int), np.round(u).astype(int)]
    i, j = v.astype(int), u.astype(int); a, b = v-i, u-j; return A[i,j]*(1-a)*(1-b)+A[i+1,j]*a*(1-b)+A[i,j+1]*(1-a)*b+A[i+1,j+1]*a*b
zx0, zz1 = xz(LA0, LO0); zx1, zz0 = xz(LA1, LO1); zona = box(zx0, zz0, zx1, zz1); print('zona %.0f x %.0f m' % (zx1-zx0, zz1-zz0))
C = 2.5; nx, nz = int((zx1-zx0)/C), int((zz1-zz0)/C); gx = zx0+C*np.arange(nx+1); gz = zz0+C*np.arange(nz+1)
cx, cz = np.meshgrid(gx[:-1]+C/2, gz[:-1]+C/2); H = sum(lee(RA, cx+a, cz+b, True) for a in (-.5, .5) for b in (-.5, .5))/4-Y0; mar = sum(lee(SEA*1.0, cx+a, cz+b, True) for a in (-.6, .6) for b in (-.6, .6)) >= 2
H[mar] = MAR-3
T_ = 1.05; Hp = np.pad(H, 1, 'edge'); K = np.zeros((nz, nx, 2, 2))      # altura de cada esquina, sin mezclar a los dos lados de un muro
for a in (0, 1):
    for b in (0, 1):
        s = H.copy(); n = np.ones_like(H)
        for da, db in ((1, 0), (0, 1), (1, 1)):
            q = Hp[1+(2*a-1)*da:1+(2*a-1)*da+nz, 1+(2*b-1)*db:1+(2*b-1)*db+nx]; o = abs(q-H) < T_*(1.4 if da and db else 1); s += np.where(o, q, 0); n += o
        K[:, :, a, b] = s/n
VX, VZ = np.meshgrid(gx, gz); AR = collections.defaultdict(set)         # los muros en diagonal se alisan moviendo sus vértices
def salto(i, j, di, dj): return abs(H[i, j]-H[i+di, j+dj]) > T_
for i in range(nz):
    for j in range(nx):
        if j+1 < nx and salto(i, j, 0, 1): a, b = (i, j+1), (i+1, j+1); AR[a].add(b); AR[b].add(a)
        if i+1 < nz and salto(i, j, 1, 0): a, b = (i+1, j), (i+1, j+1); AR[a].add(b); AR[b].add(a)
base = {v: (VX[v], VZ[v]) for v in AR}
for _ in range(10):
    nu = {}
    for v, w in AR.items():
        if len(w) != 2 or v[0] in (0, nz) or v[1] in (0, nx): continue
        w = list(w); p = [(VX[v]*2+VX[w[0]]+VX[w[1]])/4, (VZ[v]*2+VZ[w[0]]+VZ[w[1]])/4]; b = base[v]; nu[v] = [min(max(p[k], b[k]-1.15), b[k]+1.15) for k in (0, 1)]
    for v, p in nu.items(): VX[v], VZ[v] = p
def suelo(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); j = np.clip(((x-zx0)/C).astype(int), 0, nx-1); i = np.clip(((z-zz0)/C).astype(int), 0, nz-1); u = np.clip((x-gx[j])/C, 0, 1); v = np.clip((z-gz[i])/C, 0, 1)
    return K[i,j,0,0]*(1-v)*(1-u)+K[i,j,1,0]*v*(1-u)+K[i,j,0,1]*(1-v)*u+K[i,j,1,1]*v*u
N.suelo = suelo; S1 = lambda x, z: float(suelo(x, z))
def alto(p, q=55):                                            # altura láser de lo que hay dentro de un polígono
    b = p.buffer(-1.2); b = b if b.area > 6 else p; x0, z0, x1, z1 = b.bounds; X, Z = np.meshgrid(np.arange(x0, x1, 1.0), np.arange(z0, z1, 1.0)); m = shapely.contains_xy(b, X, Z); return (float(np.percentile(lee(RH, X[m], Z[m]), q)) if m.sum() > 3 else 3.2)
def plano_techo(p):                                           # plano que mejor ajusta la cubierta medida
    b = p.buffer(-2); x0, z0, x1, z1 = b.bounds; X, Z = np.meshgrid(np.arange(x0, x1, 1.0), np.arange(z0, z1, 1.0)); m = shapely.contains_xy(b, X, Z); X, Z = X[m], Z[m]; Y = lee(RH, X, Z)+lee(RT, X, Z)-Y0; k = np.ones(len(X), bool)
    for _ in range(4): c = np.linalg.lstsq(np.c_[X[k], Z[k], np.ones(k.sum())], Y[k], rcond=None)[0]; r = Y-(X*c[0]+Z*c[1]+c[2]); k = abs(r-np.median(r[k])) < max(1.0, 1.5*r[k].std())
    return lambda x, z: c[0]*x+c[1]*z+c[2], c, float(r[k].std())
tg = lambda e: e.get('tags', {}); vias = [(e, tg(e)) for e in E if e['type'] == 'way' and 'highway' in tg(e)]
# ---------------------------------------------------------------- volúmenes de OSM
partes = [p for e in E if 'building:part' in tg(e) for p in polys(e)]; tp = STRtree(partes); ed, cub = [], []; MUS = None; pm = Point(M_(505, 400))
for e in E:
    t = tg(e)
    if 'building' not in t or t.get('location') == 'underground': continue
    for p in polys(e):
        if not p.intersects(zona) or p.area < 6: continue
        if p.contains(pm): MUS = p; continue
        if t['building'] == 'roof': cub.append((p, t, e['id'])); continue
        ps = [partes[i] for i in tp.query(p) if partes[i].intersection(p).area > .6*partes[i].area]; hh = num(t.get('height')) or (num(t.get('building:levels')) or 0)*3.4
        r = p.difference(unary_union(ps).buffer(.05)) if ps else p
        for q in ps+piezas(r.buffer(-.4).buffer(.4), 8): a = alto(q); a = a if a > 2.4 else (hh or 3.4); ed.append((q.simplify(.15), a, t, e['id']))
PER = next(p for e in E if e['id'] == 114551758 for p in polys(e)); ocup = Polygon(); EDI = []
for q, a, t, i in sorted(ed, key=lambda q: -q[1]):
    q = q.difference(ocup) if not ocup.is_empty else q; q = shapely.set_precision(q, .01)
    for r in piezas(q.buffer(-.15, join_style='mitre').buffer(.15, join_style='mitre'), 5): EDI.append((r, a, t, i))
    ocup = unary_union([ocup, q])
OC = unary_union([q[0] for q in EDI]); print('edificios', len(EDI), 'cubiertas', len(cub), 'museo m2', round(MUS.area), 'pérgola m2', round(PER.area))
# ---------------------------------------------------------------- SUBSUELO: red de alcantarillas bajo todo el mapa (añadido)
ZB = prep(zona.buffer(-6)); tierra = lambda x, z: ZB.contains(Point(x, z)) and float(lee(SEA*1.0, x, z, True)) < .5 and S1(x, z) > MAR+.8
ESC0 = unary_union([LineString(linea(e)).buffer(3.5) for e, t in vias if t['highway'] == 'steps' and len(linea(e)) > 1])
lin = [LineString(linea(e)) for e, t in vias if t['highway'] in ('footway', 'pedestrian', 'service', 'cycleway', 'path', 'residential', 'tertiary', 'secondary') and 'tunnel' not in t and len(linea(e)) > 1]
for k in range(-7, 8):                                     # y una malla que asegura galerías bajo todo el mapa
    for sg in (1, -1): lin.append(LineString([(zx0+k*135-400, zz0 if sg > 0 else zz1), (zx0+k*135+400+(zz1-zz0), zz1 if sg > 0 else zz0)]))
SUB = subsol.nueva(lin, zona, suelo, tierra, unary_union([OC.buffer(2.5), ESC0]), ncol=2, maxcol=650)
tic('red del subsuelo'); hoyc = np.zeros((nz, nx), bool)
for c in SUB.pozos: hoyc |= (abs(cx-c[0]) < 1.5+C/2+.05) & (abs(cz-c[1]) < 1.5+C/2+.05)
# ---------------------------------------------------------------- pavimentos
ANC = {'trunk': 5.5, 'trunk_link': 3.2, 'secondary': 5.0, 'tertiary': 4.2, 'tertiary_link': 3, 'secondary_link': 3, 'residential': 3.2, 'service': 2.4}
rod = unary_union([LineString(linea(e)).buffer(ANC[t['highway']], cap_style='flat') for e, t in vias if t['highway'] in ANC and 'tunnel' not in t and (num(t.get('layer')) or 0) >= 0 and len(linea(e)) > 1]).simplify(.2)
ver = unary_union([p for e in E if tg(e).get('landuse') in ('grass', 'forest') or tg(e).get('natural') in ('grassland', 'scrub') or tg(e).get('leisure') in ('garden',) for p in polys(e)]+[p for e in E if tg(e).get('name') in ('Parc dels Auditoris', 'Parc del Camp de la Bota') for p in polys(e)]).intersection(zona.buffer(4))
cam = unary_union([LineString(linea(e)).buffer(1.5) for e, t in vias if t['highway'] in ('footway', 'cycleway', 'steps', 'path') and len(linea(e)) > 1]); are = unary_union([p for e in E if tg(e).get('natural') in ('beach', 'sand') for p in polys(e)]+[Polygon()])
REG = [(rod, 'suelo', (1,1,1)), (are, 'arena', (1,1,1)), (ver.difference(cam), 'cesped', (1,1,1)), (ver.intersection(cam), 'losa', (.86,.82,.74))]
ex0 = box(*M_(530, 780)[:1], zz0, zx1, zz1); se = [Point(rng.uniform(zx0, zx1), rng.uniform(zz0, zz1)) for _ in range(130)]      # la explanada real es un mosaico de asfaltos de colores
COLE = [(.80,.79,.77),(.66,.65,.65),(.88,.68,.56),(.88,.79,.60),(.56,.57,.60),(.76,.72,.66)]
for k, v in enumerate(shapely.voronoi_polygons(shapely.MultiPoint(se), extend_to=zona).geoms): REG.append((v, 'asfalto', COLE[(k*7+k//3) % 6]))
ids = np.full((nz+1, nx+1), -1); idc = np.full((nz, nx), -1)
for k, (g, *_r) in enumerate(REG):
    if g.is_empty: continue
    m = shapely.contains_xy(g, VX, VZ) & (ids < 0); ids[m] = k; m = shapely.contains_xy(g, cx, cz) & (idc < 0); idc[m] = k
RP = [prep(g) for g, *_r in REG]; ntr = 0; muro_ed = []
def tris(s, mat, vs, tr, col, capa='real'):
    add((s, capa, 'base', mat), vs, tr, col); COL[s]['suelo'].extend(round(float(q), 3) for t in tr for i in t for q in vs[i])
for i in range(nz):
    for j in range(nx):
        s = sec(cx[i, j], cz[i, j]); q = [(VX[i+a, j+b], K[i, j, a, b], VZ[i+a, j+b]) for a, b in ((0,0),(0,1),(1,1),(1,0))]
        if not mar[i, j]:
            r = {ids[i, j], ids[i, j+1], ids[i+1, j], ids[i+1, j+1], idc[i, j]}; T2 = [(0,2,1),(0,3,2)] if abs(q[0][1]-q[2][1]) <= abs(q[1][1]-q[3][1]) else [(0,3,1),(1,3,2)]
            if len(r) == 1 and not hoyc[i, j]: g, mat, col = REG[idc[i, j]]; tris(s, mat, q, T2, col)
            else:
                for t in T2:
                    A = np.array([q[k] for k in t]); p0 = Polygon(A[:, [0, 2]]); M2 = np.c_[A[:, [0, 2]], np.ones(3)]
                    if p0.area < .01: continue
                    pl = np.linalg.solve(M2, A[:, 1])
                    for p in (piezas(p0.difference(SUB.HO), .004) if hoyc[i, j] else [p0]):
                        for k in sorted(x for x in r if x >= 0):
                            g, mat, col = REG[k]; o = p.intersection(g)
                            for w in piezas(o, .004): vv, tr = tria(w); tris(s, mat, [(a, a*pl[0]+b*pl[1]+pl[2], b) for a, b in vv], tr, col)
                            p = p.difference(g)
                            if p.is_empty: break
        for di, dj, a, b, c, d in ((0, 1, (0,1), (1,1), (0,0), (1,0)), (1, 0, (1,0), (1,1), (0,0), (0,1))):      # escalón o muro con la celda vecina
            if i+di >= nz or j+dj >= nx or (mar[i, j] and mar[i+di, j+dj]): continue
            k0, k1 = K[i, j], K[i+di, j+dj]; va, vb = (i+a[0], j+a[1]), (i+b[0], j+b[1]); ya, yb, wa, wb = k0[a], k0[b], k1[c], k1[d]
            if abs(ya-wa)+abs(yb-wb) < .012: continue
            pa, pb = (VX[va], VZ[va]), (VX[vb], VZ[vb]); h = max(abs(ya-wa), abs(yb-wb)); mat = 'hormigon' if h > .5 else REG[idc[i, j]][1]; col = (.80,.79,.77) if h > .5 else REG[idc[i, j]][2]
            vs = [(pa[0], ya, pa[1]), (pb[0], yb, pb[1]), (pb[0], wb, pb[1]), (pa[0], wa, pa[1])]; hi = ya+yb > wa+wb; nn = np.array(pb)-np.array(pa); nn = np.array([nn[1], -nn[0]]); cc = np.array([cx[i+di, j+dj]-cx[i, j], cz[i+di, j+dj]-cz[i, j]]); nn = nn if (nn@cc > 0) == hi else -nn
            f = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); f = f if np.linalg.norm(f) > 1e-6 else np.cross(np.subtract(vs[2], vs[0]), np.subtract(vs[3], vs[0])); T2 = [(0,1,2),(0,2,3)] if f[0]*nn[0]+f[2]*nn[1] > 0 else [(0,2,1),(0,3,2)]; tris(s, mat, vs, T2, col)
            if h > 1.8: muro_ed.append((np.array(pa), np.array(pb), nn/np.linalg.norm(nn), max(ya, wa), max(yb, wb), h, mar[i, j] or mar[i+di, j+dj]))
tic('suelo'); print('suelo tri', sum(len(g[1]) for g in G.values()), 'bordes de muro', len(muro_ed))
# ---------------------------------------------------------------- utilidades de forma
def pilar(capa, mat, a, b, r0, r1, n=8, col=(1,1,1), choca=True, niv='detalle'):
    a, b = np.array(a, float), np.array(b, float); s = sec(*(((a+b)/2)[[0, 2]])); d = (b-a)/np.linalg.norm(b-a); e = np.cross(d, (1,0,0) if abs(d[0]) < .7 else (0,0,1)); e /= np.linalg.norm(e); f = np.cross(d, e); V = []
    for k in range(n): w = 2*math.pi*(k+.5)/n; o = e*math.cos(w)+f*math.sin(w); V += [tuple(a+o*r0), tuple(b+o*r1)]
    tr = []
    for k in range(n): p, q = 2*k, 2*((k+1) % n); tr += [(p, p+1, q), (q, p+1, q+1)]
    tr += [(1, 2*k+1, 2*k+3) for k in range(1, n-1)]+[(0, 2*k+2, 2*k) for k in range(1, n-1)]; v = np.array(V); t = tr[0]; m = np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[0]])
    if m@(v[t[0]]-(a+b)/2) < 0: tr = [(x, z, y) for x, y, z in tr]
    add((s, capa, niv, mat), V, tr, col)
    if choca: COL[s]['convexos'].append([capa]+[round(float(q), 3) for p in V for q in p])
def losa(capa, niv, p, fy, gr, mat, bajo, borde, col=(1,1,1), choca=True, cs=(1,1,1)):
    """Forjado o cubierta de canto gr cuya cara de arriba sigue fy(x, z)"""
    for q in convexos(p):
        if choca and len(q) > 2: choque(capa, [(a, fy(a, b), b) for a, b in q]+[(a, fy(a, b)-gr, b) for a, b in q])
    for c in troceos(p):
        s = sec(*c.representative_point().coords[0]); vv, tr = tria(c); add((s, capa, niv, mat), [(a, fy(a, b), b) for a, b in vv], tr, col); add((s, capa, niv, bajo), [(a, fy(a, b)-gr, b) for a, b in vv], [(x, z, y) for x, y, z in tr], cs)
    for r in anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            if math.dist(a, b) < .02: continue
            pared((a[0], fy(*a)-gr, a[1]), (b[0], fy(*b)-gr, b[1]), fy(*a), fy(*b), capa, niv, borde, cs)
def troceos(p):
    x0, z0, x1, z1 = p.bounds; o = []
    for i in range(math.floor(x0/SEC), math.floor(x1/SEC)+1):
        for j in range(math.floor(z0/SEC), math.floor(z1/SEC)+1): o += piezas(p.intersection(box(i*SEC, j*SEC, (i+1)*SEC, (j+1)*SEC)), .02)
    return o
def pared(a, b, ya, yb, capa, niv, mat, col):
    vs = [a, b, (b[0], yb, b[2]), (a[0], ya, a[2])]; n = (b[2]-a[2], -(b[0]-a[0])); f = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec((a[0]+b[0])/2, (a[2]+b[2])/2), capa, niv, mat), vs, [(0,1,2),(0,2,3)] if f[0]*n[0]+f[2]*n[1] > 0 else [(0,2,1),(0,3,2)], col)
est = N.est; azot = []; huellas = []; flota = []
def edificio(p, y0, y1, col, vid=.62, planta=3.6, mat='hormigon'):
    """Bloque moderno: huella y altura reales; bandas de vidrio, montantes y repisas por planta estimados"""
    losa('real', 'base', p, lambda x, z: y1, .3, 'losa', 'hormigon', mat, (.70,.69,.67), False, col)
    for q in convexos(p):
        if len(q) > 2: choque('real', [(a, y1, b) for a, b in q]+[(a, y0-1.0, b) for a, b in q])
    n = max(1, round((y1-y0)/planta)); h = (y1-y0)/n; azot.append((p, y1)); huellas.append((p, y1))
    for r in anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            L = math.dist(a, b)
            if L < .05: continue
            u = (b-a)/L; nn = np.array([u[1], -u[0]]); k = max(1, int(L/24))
            for w in range(k): A, B = a+(b-a)*w/k, a+(b-a)*(w+1)/k; pared((A[0], y0-1, A[1]), (B[0], y0-1, B[1]), y1-.3, y1-.3, 'real', 'base', mat, col)
            if L < 1.6: continue
            m_ = (a+b)/2; caja('estimado', 'detalle', 'hormigon', (m_[0]+nn[0]*.02, y1+.42, m_[1]+nn[1]*.02), (L+.3, .85, .30), u, (.80,.79,.77), True); est['pretiles'] += 1
            for f_ in range(n):
                y = y0+f_*h; hv = h*vid; c = m_+nn*.05
                for w in range(k): e = a+u*(L*(w+.5)/k)+nn*.05; caja('estimado', 'detalle', 'vidrio', (e[0], y+h*.12+hv/2+.35, e[1]), (L/k-.3 if k == 1 else L/k, hv, .06), u, n=nn)
                if f_: e = m_+nn*.16; caja('estimado', 'detalle', 'hormigon', (e[0], y, e[1]), (L, .22, .34), u, (.86,.85,.82), True); est['repisas'] += 1
                for w in range(1, int(L/2.4)): e = a+u*w*2.4+nn*.10; caja('estimado', 'fino', 'hierro', (e[0], y+h*.12+hv/2+.35, e[1]), (.07, hv, .14), u)
TON = [(.86,.84,.81),(.72,.70,.68),(.86,.78,.69),(.62,.64,.67),(.80,.74,.67)]
for p, a, t, i in EDI:
    x0, z0, x1, z1 = p.bounds; b = np.vstack([r for r in anillos(p)]); g = suelo(b[:, 0], b[:, 1]); g = g[g > MAR+.2] if (g > MAR+.2).any() else np.array([MAR+1]); edificio(p, float(g.min()), float(np.median(g))+a, TON[i % 5], mat='revoco'); est['edificios reales'] += 1
# --- Edifici Fòrum: triángulo azul que flota sobre la plaza
b = MUS.simplify(.8); X, Z = np.meshgrid(np.arange(b.bounds[0], b.bounds[2], 3), np.arange(b.bounds[1], b.bounds[3], 3)); m = shapely.contains_xy(b, X, Z); gs = suelo(X[m], Z[m]); ytop = float(np.percentile(lee(RH, X[m], Z[m])+lee(RT, X[m], Z[m])-Y0, 60)); yb_ = float(np.percentile(gs, 95))+3.3; print('museo: suelo', gs.min().round(1), gs.max().round(1), 'vientre', round(yb_, 1), 'azotea', round(ytop, 1))
losa('real', 'base', b, lambda x, z: ytop, ytop-yb_, 'losa', 'cromo', 'revoco', (.66,.70,.76), True, (.15,.20,.37)); azot.append((b, ytop)); huellas.append((b, ytop)); flota.append(b)
for r in anillos(b):
    for a, c in zip(r[:-1], r[1:]):
        L = math.dist(a, c)
        if L < 3: continue
        u = (c-a)/L; nn = np.array([u[1], -u[0]]); m_ = (a+c)/2; k = int(L/6)
        for w in range(k):                                   # cortes de espejo inclinados, como los del edificio real
            e0 = a+u*(L*(w+rng.uniform(.2, .8))/k); hh = ytop-yb_; y = yb_+rng.uniform(.1, .5)*hh; l1 = rng.uniform(2.5, 6.5); inc = rng.uniform(-.5, .5); e1 = e0+u*l1*inc; e2 = e0+u*rng.uniform(.7, 1.6); y2 = min(y+l1*1.5, ytop-.6); o = nn*.05
            vs = [(e0[0]+o[0], y, e0[1]+o[1]), (e2[0]+o[0], y, e2[1]+o[1]), (e1[0]+o[0]+u[0]*.6, y2, e1[1]+o[1]+u[1]*.6), (e1[0]+o[0], y2, e1[1]+o[1])]; f = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec(*e0), 'estimado', 'detalle', 'cromo'), vs, [(0,1,2),(0,2,3)] if f[0]*nn[0]+f[2]*nn[1] > 0 else [(0,2,1),(0,3,2)], (1,1,1)); est['cortes de espejo'] += 1
        for y in np.arange(yb_+1.9, ytop-1.0, 2.1): e = m_+nn*.14; caja('estimado', 'detalle', 'hierro', (e[0], y, e[1]), (L, .14, .30), u, (1,1,1), True); est['repisas'] += 1
        e = m_+nn*.0; caja('estimado', 'detalle', 'revoco', (e[0], ytop+.45, e[1]), (L, .9, .30), u, (.15,.20,.37), True)
for k in range(3):                                           # núcleos de vidrio que lo sostienen
    c0 = np.array(b.centroid.coords[0]); v = np.array(b.convex_hull.simplify(20).exterior.coords)[k % 3]; c = c0+(v-c0)*.52; q = shapely.affinity.rotate(box(c[0]-5, c[1]-3.5, c[0]+5, c[1]+3.5), k*37); g = S1(*c); losa('estimado', 'detalle', q, lambda x, z: yb_, yb_-g+1.5, 'hormigon', 'hormigon', 'vidrio', (1,1,1))
# --- cubiertas ligeras: boscos de columnes y Ocellets
barras = []; PQ = []; SIT = []
def barra(A, B, y, r=.035, capa='parkour'): cable(capa, A, B, y, r=r); w = np.subtract(B, A); w = w/np.linalg.norm(w); barras.append(((np.array(A)+np.array(B))/2, y, w))
for p, t, i in cub:
    p = p.simplify(.4).buffer(0); fy, c, r = plano_techo(p); cc = np.array(p.centroid.coords[0]); g = S1(*cc)
    if fy(*cc)-g < 2.6: k0 = g+4.0-fy(*cc); f0 = fy; fy = lambda x, z, f0=f0, k0=k0: f0(x, z)+k0
    gran = p.area > 1500; print('  cubierta', t.get('name'), round(p.area), 'altura', round(fy(*cc)-g, 1), 'pendiente', c[:2].round(3)); losa('real', 'base', p, fy, .35, 'hormigon', 'pintada' if not gran else 'hormigon', 'hormigon', (.9,.9,.9), True, (.92,.92,.90)); azot.append((p, fy(*cc))); huellas.append((p, float(fy(*cc)))); flota.append(p); SIT.append((t.get('name') or 'Coberta', cc, g))
    x0, z0, x1, z1 = p.bounds; P7 = 7.5 if gran else 6.0; ma = {}
    for a in range(int((x1-x0)/P7)+1):
        for d in range(int((z1-z0)/P7)+1):
            q = np.array([x0+2+a*P7, z0+2+d*P7])
            if not p.buffer(-1.0).contains(Point(q)) or any(math.dist(q, c) < 2.4 for c in SUB.pozos): continue
            ma[(a, d)] = q; o = rng.uniform(-.55, .55, 2) if gran else rng.uniform(-.9, .9, 2); gq = S1(*q); pilar('estimado', 'hormigon' if gran else 'hierro', (q[0], gq-.3, q[1]), (q[0]+o[0], fy(*(q+o))-.3, q[1]+o[1]), .24 if gran else .12, .20 if gran else .10, 8, (.98,.97,.95)); est['columnas'] += 1
    if gran:
        for k, z in enumerate(np.arange(z0+1.5, z1-1.5, 3.0)):   # filas de placas solares, con pasillos
            if k % 4 == 3: continue
            for s in piezas(p.buffer(-1.0).intersection(box(x0, z, x1, z+1.9)), 3):
                a, _, d, _ = s.bounds; zz0_, zz1_ = z+.1, z+1.8
                for w in np.arange(a+.3, d-2.4, 9.0):
                    w1 = min(w+8.2, d-.3)
                    if not p.contains(box(w, zz0_, w1, zz1_)): continue
                    v = [(w, fy(w, zz1_)+.25, zz1_), (w1, fy(w1, zz1_)+.25, zz1_), (w1, fy(w1, zz0_)+.95, zz0_), (w, fy(w, zz0_)+.95, zz0_)]; s_ = sec((w+w1)/2, z+1); add((s_, 'real', 'detalle', 'solar'), v, [(0,1,2),(0,2,3)], (1,1,1)); add((s_, 'real', 'detalle', 'hierro'), v, [(0,2,1),(0,3,2)], (1,1,1)); COL[s_]['convexos'].append(['real']+[round(float(q), 3) for u in v+[(x, y-.18, zz) for x, y, zz in v] for q in u]); est['placas solares'] += 1
        for lane in range(1, 40, 3):                          # escaleras colgantes entre columnas: barra a barra
            fila = sorted(d for (a, d) in ma if a == lane and (a+1, d) in ma)
            if len(fila) < 4: continue
            for d in fila[:-1]:
                if d+1 not in fila: continue
                A, B, A1, B1 = ma[(lane, d)], ma[(lane+1, d)], ma[(lane, d+1)], ma[(lane+1, d+1)]; Y = max(S1(*q) for q in (A, B, A1, B1))+2.95
                if fy(*A) - Y < 1.2: continue
                for q0, q1 in ((A, A1), (B, B1)): caja('parkour', 'detalle', 'hierro', ((q0[0]+q1[0])/2, Y, (q0[1]+q1[1])/2), (math.dist(q0, q1), .09, .09), (q1-q0)/math.dist(q0, q1))
                for w in (.17, .5, .83): barra(A+(A1-A)*w, B+(B1-B)*w, Y); est['barras colgadas'] += 1
# --- Pèrgola fotovoltaica: la gran placa inclinada
PER = PER.simplify(.5); fp, c, r = plano_techo(PER); q = np.array(PER.exterior.coords)[:-1]; ys = [fp(*a) for a in q]; cc = np.array(PER.centroid.coords[0]); up = -np.array([c[0], c[1]]); inc = math.degrees(math.atan(np.linalg.norm(up))); up = -up/np.linalg.norm(up); la_ = np.array([-up[1], up[0]]); print('pérgola: de', round(min(ys)+Y0, 1), 'a', round(max(ys)+Y0, 1), 'm sobre el mar; inclinación', round(inc, 1), 'desajuste', round(r, 2), 'suelo', round(S1(*cc)+Y0, 1))
losa('real', 'base', PER, fp, .9, 'solar', 'hormigon', 'hormigon', (1,1,1), True, (.95,.94,.92)); SIT.append(('Pèrgola fotovoltaica', cc, S1(*cc))); huellas.append((PER, float(fp(*cc))))
e_ = np.array([((a-cc)@la_, (a-cc)@up) for a in q]); l0, l1, u0, u1 = e_[:,0].min(), e_[:,0].max(), e_[:,1].min(), e_[:,1].max(); T2 = lambda a, b: cc+la_*a+up*b
for k in np.arange(u0+1.2, u1-.5, 2.3):                      # largueros entre placas: apoyo para subir andando
    a, b = LineString([T2(l0-5, k), T2(l1+5, k)]).intersection(PER.buffer(-.3)).coords[:2]; a, b = np.array(a), np.array(b); k_ = max(1, int(math.dist(a, b)/12))
    for w in range(k_): p0, p1 = a+(b-a)*w/k_, a+(b-a)*(w+1)/k_; pilar('real', 'hierro', (p0[0], fp(*p0)+.05, p0[1]), (p1[0], fp(*p1)+.05, p1[1]), .11, .11, 4)
for k in np.arange(l0+2, l1-1, 6.0):
    g_ = LineString([T2(k, u0-5), T2(k, u1+5)]).intersection(PER.buffer(-.6))
    if g_.geom_type != 'LineString' or g_.length < 5: continue
    a, b = g_.coords[0], g_.coords[-1]; pilar('estimado', 'hormigon', (a[0], fp(*a)-1.25, a[1]), (b[0], fp(*b)-1.25, b[1]), .42, .42, 4, (.78,.77,.75), choca=False)
pat = [(a, b) for a in (l0*.62, l1*.62) for b in (u0*.62, u1*.55)]
for a, b in pat:
    t = T2(a, b); f = T2(a*.80, b*.45); g = S1(*f); g = g if g > MAR else MAR-2; pilar('real', 'hormigon', (f[0], g-1, f[1]), (t[0], fp(*t)-.8, t[1]), 1.9, 1.2, 4, (.97,.96,.93), niv='base'); est['patas de la pérgola'] += 1
    n = int((fp(*t)-g)/1.75)
    for k in range(1, n): w = k/n; m_ = f+(t-f)*w; y = g+(fp(*t)-g)*w; r_ = 1.9+(1.2-1.9)*w; caja('parkour', 'detalle', 'hierro', (m_[0], y, m_[1]), (r_*2+.9, .16, r_*2+.9), tuple(la_), (1,1,1), True); est['peldaños de las patas'] += 1
# ---------------------------------------------------------------- escaleras reales
RES = [];
for e, t in vias:
    if t['highway'] != 'steps' or (num(t.get('layer')) or 0) < 0: continue
    L_ = LineString(linea(e)) if len(linea(e)) > 1 else None
    if L_ is None or not zona.buffer(-3).contains(L_) or OC.intersects(L_): continue
    a, b = L_.coords[0], L_.coords[-1]; ya, yb = S1(*a), S1(*b)
    if min(ya, yb) < MAR+.1: ya, yb = max(ya, MAR+.4), max(yb, MAR+.4)
    dh = yb-ya; w = num(t.get('width')) or 4.0; RES.append(L_.buffer(w/2+1)); n = max(1, round(abs(dh)/.17))
    if abs(dh) < .5: continue
    for k in range(n):
        p0, p1 = L_.interpolate(k/n, True), L_.interpolate((k+1)/n, True); p0, p1 = np.array(p0.coords[0]), np.array(p1.coords[0]); l = math.dist(p0, p1); y = ya+dh*(k+(1 if dh > 0 else 0))/n; u = (p1-p0)/max(l, 1e-6); m_ = (p0+p1)/2; caja('real', 'detalle', 'hormigon', (m_[0], y-.45, m_[1]), (l+.04, .9, w), u, (.84,.82,.78), True)
    for sg in (-1, 1):                                       # barandilla para deslizarse
        for k in range(len(L_.coords)-1):
            p0, p1 = np.array(L_.coords[k]), np.array(L_.coords[k+1]); u = (p1-p0)/math.dist(p0, p1); o = np.array([-u[1], u[0]])*sg*(w/2-.1); d0, d1 = L_.project(Point(p0))/L_.length, L_.project(Point(p1))/L_.length; pilar('estimado', 'hierro', (p0[0]+o[0], ya+dh*d0+.92, p0[1]+o[1]), (p1[0]+o[0], ya+dh*d1+.92, p1[1]+o[1]), .04, .04, 6)
    est['escaleras reales'] += 1; est['peldaños'] += n
RESU = unary_union(RES) if RES else Polygon()
# --- barandillas y pretiles al borde de los muros
for k, (a, b, nn, ya, yb, h, m) in enumerate(muro_ed):
    c = (a+b)/2; L = math.dist(a, b)
    q1, q2 = c-nn*4.0, c+nn*4.0
    if h < 2.4 or S1(*q1)-S1(*q2) < 2.6 or L < .3 or RESU.contains(Point(c)) or OC.distance(Point(c)) < 1.2: continue
    z = (int(c[0]//23)*7+int(c[1]//19)*13) % 10
    if z == 9: continue
    u = (b-a)/L; p = c-nn*.28; y = (ya+yb)/2
    if z < 5: caja('estimado', 'detalle', 'hormigon', (p[0], y+.42, p[1]), (L+.12, .95, .30), u, (.86,.85,.82), True); est['pretil de muro (m)'] += L
    else:
        for dy in (.35, .68, 1.0): caja('estimado', 'detalle', 'hierro', (p[0], y+dy, p[1]), (L+.05, .05, .05), u)
        caja('estimado', 'detalle', 'hierro', (a[0]-nn[0]*.28, y+.5, a[1]-nn[1]*.28), (.05, 1.0, .05), u); COL[sec(*p)]['cajas'].append(['estimado']+[round(float(q), 3) for q in (p[0], y+.5, p[1], L+.1, 1.04, .08, math.atan2(-u[1], u[0]))]); est['barandilla (m)'] += L
# ---------------------------------------------------------------- árboles y farolas, en su sitio real
OCU = [(c, 3.4) for c in SUB.pozos]
def libre_(q, r): return zona.buffer(-3).contains(Point(q)) and all(math.dist(q, o) > r+w for o, w in OCU) and OC.distance(Point(q)) > r and not RESU.intersects(Point(q).buffer(r)) and S1(*q) > MAR+.3
for e in E:
    t = tg(e)
    if e['type'] != 'node' or not (t.get('natural') == 'tree' or t.get('highway') == 'street_lamp'): continue
    q = np.array(xz(e['lat'], e['lon']))
    if not zona.buffer(-2).contains(Point(q)) or S1(*q) < MAR+.3 or OC.contains(Point(q)) or any(math.dist(q, c) < 3.0 for c in SUB.pozos): continue
    if t.get('natural') == 'tree':
        a = float(lee(RH, *q)); y = S1(*q); k = 'palmera' if (e['id'] % 7 == 0) else 'platano' if a > 5 else 'naranjo'; esc = np.clip(a/8.5, .55, 1.25) if k != 'naranjo' else np.clip(a/3.2, .7, 1.4); pon(k, q[0], q[1], (math.cos(e['id']), math.sin(e['id'])), e=float(esc)); OCU.append((q, 1.0)); est['árboles reales'] += 1
    else:
        y = S1(*q); prisma('real', 'detalle', 'hierro', (q[0], y, q[1]), .11, .06, 7.2, 8); COL[sec(*q)]['cajas'].append(['real']+[round(float(v), 3) for v in (q[0], y+3.6, q[1], .17, 7.2, .17, 0)]); g = e['id'] % 7
        d = np.array([math.cos(g), math.sin(g)]); caja('real', 'detalle', 'hierro', (q[0]+d[0]*.7, y+7.15, q[1]+d[1]*.7), (1.7, .09, .30), d); caja('real', 'detalle', 'farol', (q[0]+d[0]*1.0, y+7.08, q[1]+d[1]*1.0), (.9, .05, .22), d); emite(q[0]+d[0], y+7.0, q[1]+d[1], (1.0,.82,.60), 2.4, 1.6)
        for w in (d, np.array([-d[1], d[0]])): barra(q-w*.95, q+w*.95, y+2.85)
        OCU.append((q, 1.2)); est['farolas reales'] += 1
# ---------------------------------------------------------------- PARKOUR añadido sobre la explanada
def en_llano(q, r):
    P = np.array([q+np.array([math.cos(a), math.sin(a)])*r*k for a in np.arange(0, 6.28, .52) for k in (.5, 1)]); g = suelo(P[:, 0], P[:, 1]); return np.ptp(g) < r*.16+.5 and g.min() > MAR+2 and not rod.intersects(Point(q).buffer(r)) and libre_(q, r) and PER.distance(Point(q)) > r
techos = unary_union([p for p, *_ in cub]+[MUS])
def sitio(r, n, zona_=None, fuera=True):
    o = []
    for _ in range(14000):
        q = np.array([rng.uniform(zx0+20, zx1-20), rng.uniform(zz0+20, zz1-20)])
        if zona_ is not None and not zona_.contains(Point(q)): continue
        if fuera and techos.distance(Point(q)) < r: continue
        if en_llano(q, r): OCU.append((q, r)); o.append(q); 
        if len(o) == n: break
    return o
def bloque(c, t, u, col=(.86,.85,.82), mat='hormigon', capa='parkour', dy=0): y = S1(c[0], c[1])+dy; caja(capa, 'detalle', mat, (c[0], y+t[1]/2-.15, c[1]), (t[0], t[1]+.3, t[2]), u, col, True)
def rot(a): return np.array([math.cos(a), math.sin(a)])
AZ = [(.30,.55,.80),(.92,.62,.18),(.80,.26,.20),(.93,.92,.88),(.22,.48,.42),(.45,.47,.50)]
esc = sitio(17, 1)                                           # escenario de festival con torres de andamio
for q in esc:
    u = rot(.55); v = np.array([-u[1], u[0]]); y = S1(*q); bloque(q, (20, 1.4, 11), u, (.35,.35,.37), 'pintada'); PQ.append([*q, y, 10, 6, 'escenario'])
    for a in (-10, 10):
        for b in (-5.5, 5.5): c = q+u*a+v*b; prisma('parkour', 'detalle', 'hierro', (c[0], y-.2, c[1]), .28, .28, 9.4, 4, choca=True); [caja('parkour', 'detalle', 'hierro', (c[0], y+k, c[1]), (.95, .10, .95), u, (1,1,1), True) for k in np.arange(2.0, 9, 1.8)]
    for b in (-5.5, 0, 5.5): c = q+v*b; caja('parkour', 'detalle', 'hierro', (c[0], y+8.8, c[1]), (20.4, .35, .35), u, (1,1,1), True)
    for a in np.arange(-8.85, 9, 2.95): barra(q+u*a-v*5.5, q+u*a+v*5.5, y+4.35)
    for b in (-5.5, 5.5): c = q+v*b; caja('parkour', 'detalle', 'hierro', (c[0], y+4.35, c[1]), (20, .12, .12), u)
    c = q-v*5.3; caja('parkour', 'detalle', 'pintada', (c[0], y+5.6, c[1]), (13, 3.4, .12), u, (.10,.12,.20), True); est['escenario'] += 1
for q in sitio(10.5, 12):                                       # contenedores apilados
    a0 = rng.uniform(0, 3.14); u = rot(a0); v = np.array([-u[1], u[0]]); y = S1(*q)
    for a, b, n, g in ((-3.4, -3.2, 1, 0), (3.2, -2.9, 3, 0), (0.2, 2.6, 2, 0), (6.6, 2.9, 1, 1)):
        for k in range(n):
            c = q+u*a+v*(b+.35*(k % 2)); w = v if g else u; ko = AZ[rng.integers(6)]; hh = 2.59; yy = y+k*hh-.05; caja('parkour', 'detalle', 'pintada', (c[0], yy+hh/2, c[1]), (6.06, hh, 2.44), w, ko, True); n_ = np.array([-w[1], w[0]])
            for s in (-1, 1):
                for r_ in np.arange(-2.7, 2.8, .45): e = c+w*r_+n_*s*1.235; caja('parkour', 'fino', 'pintada', (e[0], yy+hh/2, e[1]), (.20, hh-.3, .05), w, tuple(q_*.88 for q_ in ko))
            est['contenedores'] += 1
    PQ.append([*q, y, 9, 7, 'contenedores'])
for q in sitio(8.5, 30):                                       # campos de bloques de precisión, muros paralelos y barandillas
    a0 = rng.uniform(0, 3.14); u = rot(a0); v = np.array([-u[1], u[0]]); y = S1(*q); tipo = int(rng.integers(3)); PQ.append([*q, y, 8, 7, 'bloques'])
    if tipo == 0:
        for a in range(-3, 4):
            for b in range(-2, 3):
                if (a+b) % 2 == 0: bloque(q+u*a*1.95+v*b*2.0, (.9, rng.choice([.45, .8, 1.15, 1.6, 2.1]), .9), u, (.84,.82,.78) if rng.random() < .8 else AZ[1])
    elif tipo == 1:
        for k in range(5): bloque(q+u*(-6+k*3.0), (.32, 1.1+.35*(k % 3), 7), u)
        bloque(q+v*6.2, (9, 2.7, .4), u); bloque(q+v*8.2+u*1.2, (9, 3.4, .4), u)
    else:
        for k in range(4): bloque(q+u*(-5+k*3.3)+v*(-3), (2.2, .6+.65*k, 2.2), u, (.86,.85,.82) if k != 2 else AZ[0])
        for k in range(3): c = q+u*(-3+k*3)+v*3.4; caja('parkour', 'detalle', 'hierro', (c[0], y+.95, c[1]), (2.6, .06, .06), u, choca=True); [caja('parkour', 'detalle', 'hierro', (c[0]+u[0]*s, y+.45, c[1]+u[1]*s), (.06, 1.0, .06), u) for s in (-1.2, 1.2)]
        bloque(q+u*7, (.4, 2.4, 6), u)
    est['campos de bloques'] += 1
for q in sitio(9.5, 10):                                       # calistenia: jaula de barras
    u = rot(rng.uniform(0, 3.14)); v = np.array([-u[1], u[0]]); y = S1(*q); PQ.append([*q, y, 8, 4, 'barras'])
    for b in (-2.2, 2.2):
        for a in np.arange(-8.85, 9, 5.9): c = q+u*a+v*b; prisma('parkour', 'detalle', 'hierro', (c[0], y-.3, c[1]), .06, .06, 3.4, 8, choca=True)
        c = q+v*b; caja('parkour', 'detalle', 'hierro', (c[0], y+3.0, c[1]), (17.8, .08, .08), u)
    for a in np.arange(-8.85, 9, 2.95): barra(q+u*a-v*2.2, q+u*a+v*2.2, y+3.0)
    for a, h_ in ((-5, 1.3), (-3.4, 1.7), (3, 1.2)): c = q+u*a+v*5; barra(c-v*1.2, c+v*1.2, y+h_); [prisma('parkour', 'detalle', 'hierro', (c[0]+v[0]*s, y-.2, c[1]+v[1]*s), .05, .05, h_+.2, 6, choca=True) for s in (-1.2, 1.2)]
    est['jaulas de barras'] += 1
def andamio(q, u, y, top):
    v = np.array([-u[1], u[0]]); n = math.ceil((top-y)/1.95)
    for a in (-1.5, 1.5):
        for b in (-1.0, 1.0): c = q+u*a+v*b; prisma('parkour', 'detalle', 'hierro', (c[0], y-.3, c[1]), .05, .05, top-y+1.3, 6, choca=True)
    for k in range(1, n+1): c = q+u*(.75 if k % 2 else -.75); yy = min(y+k*1.95, top); caja('parkour', 'detalle', 'madera_v', (c[0], yy-.05, c[1]), (1.6, .10, 2.1), u, choca=True)
    est['andamios'] += 1; OCU.append((q, 3))
for p, yy in [(MUS.simplify(.8), ytop)]+[(p, None) for p, t, i in cub if p.area > 1500]:      # subir a las cubiertas grandes
    r = anillos(p)[0]; L = [(math.dist(a, b), a, b) for a, b in zip(r[:-1], r[1:]) if math.dist(a, b) > 3.4]; L.sort(key=lambda k: -k[0]); f0 = plano_techo(p)[0]; pu = []
    for l, a, b in L:
        u = (b-a)/l; nn = np.array([u[1], -u[0]]); m_ = (a+b)/2+nn*1.45
        if len(pu) >= 4 or any(math.dist(m_, w) < 25 for w in pu) or S1(*m_) < MAR+1: continue
        pu.append(m_); andamio(m_, u, S1(*m_), yy if yy is not None else float(f0(*m_)))
tic('edificios y parkour')
# ---------------------------------------------------------------- TOBOGANES de agua: de las azoteas de las torres al suelo, y por la gran placa (añadido)
TOB = []; ASC = []; rt = random.Random(4); SUP = lambda x, z: float(lee(RH, x, z, True)+lee(RT, x, z, True))-Y0; esmar = lambda q: float(lee(SEA*1.0, q[0], q[1], True)) > .5
def cara(s, mat, q, d, col):
    f = np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])); add((s, 'parkour', 'detalle', mat), q, [(0,1,2),(0,2,3)] if f@np.array(d) > 0 else [(0,2,1),(0,3,2)], col)
def canal(P, hw, nombre, col, agua=True):
    P = np.array(P, float); T = np.gradient(P, axis=0); Hh = T[:, [0, 2]]; Hh /= np.linalg.norm(Hh, axis=1, keepdims=True); W = np.c_[-Hh[:, 1], Hh[:, 0]]; v3 = lambda p, w, k, dy=0.0: (p[0]+w[0]*k, p[1]+dy, p[2]+w[1]*k)
    for i in range(len(P)-1):
        a, b, wa, wb = P[i], P[i+1], W[i], W[i+1]; s = sec(a[0], a[2]); q = [v3(a, wa, -hw), v3(a, wa, hw), v3(b, wb, hw), v3(b, wb, -hw)]; qb = [(x, y-.28, z) for x, y, z in q]; cara(s, 'cl_tobo', q, (0, 1, 0), col); cara(s, 'cl_tobo', qb, (0, -1, 0), tuple(k*.6 for k in col)); COL[s]['convexos'].append(['parkour']+[round(float(k), 3) for u in q+qb for k in u])
        for sg in (-1, 1):
            n3 = (wa[0]*sg, 0, wa[1]*sg); i0, i1 = [v3(a, wa, sg*hw, -.28), v3(b, wb, sg*hw, -.28), v3(b, wb, sg*hw, 1.0), v3(a, wa, sg*hw, 1.0)], [v3(a, wa, sg*(hw+.16), -.28), v3(b, wb, sg*(hw+.16), -.28), v3(b, wb, sg*(hw+.16), 1.0), v3(a, wa, sg*(hw+.16), 1.0)]
            cara(s, 'cl_tobo', i0, tuple(-k for k in n3), col); cara(s, 'cl_tobo', i1, n3, tuple(k*.8 for k in col)); cara(s, 'cl_tobo', [i0[3], i0[2], i1[2], i1[3]], (0, 1, 0), (.5,.5,.5)); COL[s]['convexos'].append(['parkour']+[round(float(k), 3) for u in i0+i1 for k in u])
        if i % 8 == 4:
            g = S1(a[0], a[2]); g = g if not esmar((a[0], a[2])) else MAR-2
            if a[1]-SUP(a[0], a[2]) > 2.5 and a[1]-g > 3: pilar('parkour', 'hormigon', (a[0], g-.5, a[2]), (a[0], a[1]-.3, a[2]), .55, .38, 8, (.80,.79,.77), choca=a[1]-g < 30); est['pilares de tobogán'] += 1
    d = subsol.tobogan(N, P, hw-.25, rt, 'parkour', [], .5, 1, agua=agua); d['nombre'] = nombre; TOB.append(d); print('  tobogán', nombre, round(d['largo']), 'm, baja', round(P[0][1]-P[-1][1], 1), 'm, obstáculos', len(d['obst']))
MOT = collections.Counter()
def baja(e, d, yt, slope, amp):
    w = np.array([-d[1], d[0]]); P = []; t = -7.0; top = max(SUP(*(e+d*k+w*j)) for k in np.arange(-12.5, 2.1, 1.5) for j in (-2.5, 0, 2.5))      # la plataforma de salida va por encima de lo que haya en la azotea
    if top > yt+12: MOT['azotea ocupada'] += 1; return None
    yt = max(yt, top-.6)
    while t < 640:
        q = e+d*t+w*amp*math.sin(t/15.0)*min(1, max(t, 0)/25); y = yt+1.0 if t <= -1 else yt+1.0-slope*(t+1)
        if 1 < t <= 8 and max(SUP(*(q+w*j)) for j in (-2.6, 0, 2.6)) > y-1.2: MOT['choca al salir'] += 1; return None
        if t > 8:
            if not ZC.contains(Point(q)): MOT['sale de la zona'] += 1; return None
            g = S1(*q); su = SUP(*q)
            if y-g < 8 and any(math.dist(q, o) < w_+3.2 for o, w_ in OCU): MOT['algo en el camino'] += 1; return None
            if y <= g+.5:
                if esmar(q) or su-g > 1.2: MOT['llega sobre algo o al mar'] += 1; return None
                for k in range(6):                            # frenada a ras de suelo
                    q = q+d*3.0
                    if not ZC.contains(Point(q)) or esmar(q) or SUP(*q)-S1(*q) > 1.6 or OC.distance(Point(q)) < 3 or abs(S1(*q)-g) > 1.2: MOT['sin sitio para frenar'] += 1; return None
                    P.append((q[0], S1(*q)+.08, q[1]))
                return P
            if su-g > 1.2 and y < su+2.6: MOT['choca a %d m' % (t//20*20)] += 1; return None
        P.append((q[0], y, q[1])); t += 3.0
    return None
ZC = prep(zona.buffer(-12)); hechas = []; COLT = [(.10,.36,.55),(.55,.30,.08),(.42,.10,.12),(.12,.42,.30),(.40,.38,.10)]
def ascensor(base, top, d, baja=False):
    b = None
    for r_ in (3, 6, 9, 13, 18, 25, 34, 45):
        for s_ in (0, 5, -5, 10, -10, 18, -18):
            q = base+d*r_+np.array([-d[1], d[0]])*s_
            if b is None and tierra(*q) and OC.distance(Point(q)) > 2 and SUP(*q)-S1(*q) < 1.6 and all(math.dist(q, o) > w_+2 for o, w_ in OCU): b = q
    if b is None: print('   sin sitio para el ascensor'); return
    OCU.append((b, 3)); y = S1(*b); ASC.append([round(float(v), 2) for v in ((b[0], y, b[1], top[0], top[1], top[2], d[0], d[1]) if not baja else (top[0], top[1], top[2], b[0], y+.2, b[1], d[0], d[1]))]); caja('parkour', 'detalle', 'cl_luz', (b[0], y+.05, b[1]), (2.3, .10, 2.3), (1, 0), (.15,.45,.5))
    for sx in (-1, 1):
        for sz in (-1, 1): caja('parkour', 'detalle', 'cl_aviso', (b[0]+sx*1.15, y+1.4, b[1]+sz*1.15), (.12, 2.8, .12), (1, 0), (.5,.5,.5), True)
    for sx in (-1, 1): caja('parkour', 'detalle', 'cl_aviso', (b[0]+sx*1.15, y+2.75, b[1]), (.14, .22, 2.4), (1, 0), (.5,.5,.5)); caja('parkour', 'detalle', 'cl_aviso', (b[0], y+2.75, b[1]+sx*1.15), (2.4, .22, .14), (1, 0), (.5,.5,.5))
    caja('parkour', 'detalle', 'cl_luz', (top[0], top[1]-.1, top[2]), (2.3, .10, 2.3), (1, 0), (.15,.45,.5)); est['ascensores'] += 1
import supertobo
_hm = Image.new('F', (int(zx1-zx0)+1, int(zz1-zz0)+1), -99.0); _dr = ImageDraw.Draw(_hm)      # alturas de lo que de verdad hay construido en el mapa
for p_, y_ in sorted(huellas, key=lambda v: v[1]): _dr.polygon([(a_-zx0, b_-zz0) for a_, b_ in p_.exterior.coords], fill=float(y_ if not p_.equals(PER) else max(fp(*q_) for q_ in p_.exterior.coords)))
HM = np.array(_hm)
def SUPM(x, z): return max(float(HM[min(max(int(z-zz0), 0), HM.shape[0]-1), min(max(int(x-zx0), 0), HM.shape[1]-1)]), S1(x, z))
gru = collections.defaultdict(list)
for p_, a_, t_, i_ in EDI: gru[i_].append((a_, p_))
tor = sorted([(max(a_ for a_, _ in l), unary_union([p_ for _, p_ in l]).convex_hull, i_) for i_, l in gru.items() if max(a_ for a_, _ in l) > 30 and zona.buffer(-25).contains(unary_union([p_ for _, p_ in l]).centroid)], key=lambda k: -k[0])[:5]; nst = 0      # cada edificio entero, con todas sus partes
for nt, (a, p, i) in enumerate(tor if os.environ.get('TOBO_CIELO') else []):      # desactivado: nada de toboganes a la vista por el cielo; las bajadas largas son atajos bajo tierra
    if nst >= 2: break
    c = np.array(p.centroid.coords[0]); b = np.vstack(anillos(p)); g = suelo(b[:, 0], b[:, 1]); yt = float(np.median(g[g > MAR+.2]) if (g > MAR+.2).any() else MAR+1)+a; Rt = float(np.hypot(*(b-c).T).max())
    top = max(SUP(c[0]+math.cos(w_)*r_, c[1]+math.sin(w_)*r_) for w_ in np.arange(0, 6.28, .4) for r_ in (Rt*.5, Rt*.9, Rt+4, Rt+10)); top = min(top, yt+14)
    ctx = {'rn': rt, 'C': c, 'Rt': Rt, 'y0': max(yt, top-.6)+1.0, 'ZC': ZC, 'torre': prep(p.buffer(4.2)), 'S1': S1, 'SUP': SUPM, 'esmar': esmar, 'MAR': MAR, 'OCU': OCU, 'pilar': pilar, 'meta': M_(800, 470)}
    r_ = supertobo.haz(N, ctx, 'Súper tobogán de la torre de %d m' % round(a), COLT[nt % 5], 130)
    if not r_: print('  torre', i, round(a), 'm: sin recorrido'); continue
    d_, P, res = r_; TOB.append(d_); nst += 1; hechas.append([q[:3] for q in P]); OCU += [(np.array((q[0], q[2])), 5.0) for q in P[::2] if q[1]-S1(q[0], q[2]) < 8]; print('  SÚPER TOBOGÁN torre', round(a), 'm:', round(res['largo']), 'm, vueltas', res['vueltas'], 'saltos', res['saltos'], 'túneles', res['tuneles'], 'caídas', res['caidas'], 'al mar' if res['mar'] else 'a piscina en alto' if res['piscina'] else 'a tierra', 'obstáculos', len(d_['obst']), 'anillas', len(d_['anillas']))
    ph = res['phi']; dr = np.array([math.cos(ph), math.sin(ph)]); y0 = ctx['y0']; r0, r1 = max(Rt-9, 2), res['Rh']+supertobo.HW; m_ = c+dr*(r0+r1)/2; caja('parkour', 'detalle', 'cl_tobo', (m_[0], y0-.14, m_[1]), (r1-r0, .28, 6.4), tuple(dr), COLT[nt % 5], True)      # pasarela de la azotea a la salida
    for sg in (-1, 1): k_ = m_+np.array([-dr[1], dr[0]])*sg*3.1; caja('parkour', 'detalle', 'cl_aviso', (k_[0], y0+.5, k_[1]), (r1-r0, 1.0, .12), tuple(dr), (.5,.5,.5), True) if False else None
    t_ = c+dr*(res['Rh']-supertobo.HW-2.6); ascensor(c+dr*(Rt+1), [float(t_[0]), y0+.2, float(t_[1])], dr)
    if res['piscina']:                                       # final en alto: tope y placa para bajar a la calle
        f_ = np.array(P[-1]); df = np.array([math.cos(f_[3]), math.sin(f_[3])]); k_ = np.array([f_[0], f_[2]]); caja('parkour', 'detalle', 'cl_tobo', (k_[0]+df[0]*1.1, f_[1]+.55, k_[1]+df[1]*1.1), (.3, 1.7, supertobo.HW*2+.4), tuple(df), COLT[nt % 5], True)
        ascensor(k_, [float(k_[0]-df[0]*1.5), float(f_[1])+.1, float(k_[1]-df[1]*1.5)], df, True)
if os.environ.get('SOLO_TOBO'): sys.exit()
P = [T2(0, k) for k in np.arange(u1-2.0, u0+.6, -2.5)]; P = [(q[0], fp(*q)+.26, q[1]) for q in P if PER.buffer(-2.9).contains(Point(q))]      # por la gran placa solar
if len(P) > 6:
    q = np.array([P[-1][0], P[-1][2]]); y = P[-1][1]; dn = -up; k = 0
    while k < 60:
        q = q+dn*3.0; k += 1; g = S1(*q)
        if esmar(q) or not zona.buffer(-6).contains(Point(q)):
            for _ in range(2): P.append((q[0], y, q[1])); q = q+dn*3.0
            break
        y = max(y-1.35, g+.08); P.append((q[0], y, q[1]))
        if y <= g+.1 and k > 3 and len([1 for w_ in P[-5:] if abs(w_[1]-S1(w_[0], w_[2])) < .2]) >= 4: break
    canal(P, 2.4, 'La Placa', (.05,.06,.08), agua=False)      # del color del vidrio de la placa y en seco: de lejos no se distingue; OCU += [(np.array((q[0], q[2])), 4.0) for q in P[::2] if q[1]-S1(q[0], q[2]) < 8]; t0_ = T2(0, u1-3.5); ascensor(T2(0, u0-6), [float(t0_[0]), float(fp(*t0_))+.5, float(t0_[1])], up)
# ---------------------------------------------------------------- puerto: pantalanes y veleros
for e in E:
    if tg(e).get('man_made') != 'pier' or tg(e).get('name'): continue
    for p in polys(e):
        if p.area < 15 or not p.intersects(zona.buffer(90)): continue
        losa('real', 'base' if not p.intersects(zona) else 'detalle', p, lambda x, z: MAR+.85, .5, 'madera_v', 'madera_v', 'madera_v'); est['pantalanes'] += 1
bar = []; ramp = []
for (a, b, nn, ya, yb, h, m) in muro_ed:                     # rampas de varada: por aquí se sale del agua andando
    if not m or max(ya, yb) > MAR+3.4 or len(ramp) >= 26: continue
    c = (a+b)/2; y = min(ya, yb); L = max(5.0, (y-MAR+2.2)*1.9)
    if any(math.dist(c, w) < 34 for w in ramp) or not zona.contains(Point(c+nn*(L+1))): continue
    t = np.array([-nn[1], nn[0]]); P_ = np.array([c+nn*k+t*w for k in (2.2, L*.6, L) for w in (-1.8, 0, 1.8)])
    if lee(SEA*1.0, P_[:, 0], P_[:, 1], True).min() < .5: continue
    ramp.append(c); bar.append(c+nn*3); bar.append(c+nn*L); s = sec(*c); i0 = c-nn*1.3; i1 = c+nn*L; V = [(i0[0]+t[0]*w, y+.02, i0[1]+t[1]*w) for w in (-1.7, 1.7)]+[(i1[0]+t[0]*w, MAR-2.2, i1[1]+t[1]*w) for w in (1.7, -1.7)]; VB = [(q[0], q[1]-1.2, q[2]) for q in V]
    f = np.cross(np.subtract(V[1], V[0]), np.subtract(V[2], V[0])); add((s, 'parkour', 'detalle', 'hormigon'), V, [(0,1,2),(0,2,3)] if f[1] > 0 else [(0,2,1),(0,3,2)], (.80,.78,.74)); COL[s]['convexos'].append(['parkour']+[round(float(v), 3) for q in V+VB for v in q])
    for k in (0, 1): i_, j_ = (1, 2) if k else (3, 0); pared(VB[i_], VB[j_], V[i_][1], V[j_][1], 'parkour', 'detalle', 'hormigon', (.70,.68,.65)); pared(VB[j_], VB[i_], V[j_][1], V[i_][1], 'parkour', 'detalle', 'hormigon', (.70,.68,.65))
    est['rampas de varada'] += 1
nr = len(bar)
for (a, b, nn, ya, yb, h, m) in muro_ed:
    if not m or max(ya, yb) > MAR+4.5: continue
    c = (a+b)/2+nn*6.0
    if any(math.dist(c, w) < 5.2 for w in bar): continue
    P_ = np.array([(a+b)/2+nn*k+np.array([-nn[1], nn[0]])*w for k in (2.5, 5, 8, 11) for w in (-1.6, 0, 1.6)])
    if not zona.contains(Point(P_[-1])) or lee(SEA*1.0, P_[:, 0], P_[:, 1], True).min() < .5 or c[0] < zx0 or M_(1000, 600)[1] < c[1]: continue
    bar.append(c); pon('barca', c[0], c[1], nn, y=MAR-.05, e=1.0, col=[(1,1,1),(.93,.94,.96),(.20,.28,.45),(.95,.92,.85)][len(bar) % 4]); y = MAR; u = np.array(nn)
    for q in ((0, .55, 0, 2.3, 1.15, 7.6), (0, 1.35, .3, 1.5, .5, 2.8)): COL[sec(*c)]['cajas'].append(['ambiente']+[round(float(v), 3) for v in (c[0]+u[0]*q[2], y+q[1], c[1]+u[1]*q[2], q[3], q[4], q[5], math.atan2(u[0], u[1]))])
    k = c+u*.9; COL[sec(*k)]['cajas'].append(['ambiente']+[round(float(v), 3) for v in (k[0], y+5.5, k[1], .14, 9.5, .14, 0)]); est['veleros'] += 1
A4C = [(.62,.64,.66),(.05,.13,.42),(.55,.03,.04),(.36,.38,.40),(.86,.86,.84),(.08,.22,.17)]; nc = 0
q0 = np.array(M_(690, 470)); 
for k in range(400):                                         # el Audi, cerca de la salida
    q = q0+rng.uniform(-22, 22, 2)
    if en_llano(q, 3.0): pon('a4', q[0], q[1], rot(2.2), col=(.150,.152,.160)); OCU.append((q, 3)); A4 = [*q, *rot(2.2)]; break
else: A4 = []
for k in range(8):
    for q in sitio(1.3, 1): pon(['banco', 'papelera', 'quiosco', 'aparcabici'][k % 4], q[0], q[1], rot(k)); 
for q in sitio(1.4, 60): pon('banco' if rng.random() < .6 else 'papelera', q[0], q[1], rot(rng.uniform(0, 6.28)))
for q in sitio(1.8, 8): pon('sombrilla', q[0], q[1], rot(0), col=(.92,.62,.18)); [pon('silla', *(q+rot(w)*.8), -rot(w)) for w in (0, 2.1, 4.2)]
# ---------------------------------------------------------------- fondo: ciudad real alrededor, mar y perfil del horizonte
nf = 0
for e in E:
    t = tg(e)
    if 'building' not in t or t['building'] == 'roof': continue
    for p in polys(e):
        if p.is_empty or p.intersects(zona) or p.area < 40: continue
        p = p.simplify(.6); c = p.centroid; lo = N.CLO+c.x/N.KX; y = float(lee(RT, c.x, c.y))-Y0 if 2.2191 < lo < 2.2289 else 5-Y0; h = num(t.get('height')) or (num(t.get('building:levels')) or 0)*3.3 or (alto(p) if 2.2191 < lo < 2.2289 else 14); h = max(h, 3.5); nf += 1; col = [(.93,.90,.84),(.86,.78,.66),(.80,.80,.80),(.90,.82,.72),(.74,.70,.66)][e['id'] % 5]
        if p.geom_type != 'Polygon': continue
        vv, tr = tria(p); add((FK, 'real', 'base', 'losa'), [(a, y+h, b) for a, b in vv], tr, (1,1,1))
        for r in anillos(p):
            for a, b in zip(r[:-1], r[1:]):
                if math.dist(a, b) < .1: continue
                vs = [(a[0], y-6, a[1]), (b[0], y-6, b[1]), (b[0], y+h, b[1]), (a[0], y+h, a[1])]; n = (b[1]-a[1], a[0]-b[0]); f_ = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((FK, 'real', 'base', 'revoco'), vs, [(0,1,2),(0,2,3)] if f_[0]*n[0]+f_[2]*n[1] > 0 else [(0,2,1),(0,3,2)], col)
est['edificios de fondo'] = nf; R1 = 2200
g_ = 40.0      # terreno de alrededor (relieve real donde hay datos), por debajo del de la zona
for x in np.arange(-900, 900, g_):
    for z in np.arange(-700, 700, g_):
        c = box(x, z, x+g_, z+g_)
        if zona.buffer(-.5).contains(c): continue
        q = [(x, z), (x+g_, z), (x+g_, z+g_), (x, z+g_)]; la_lo = [(N.CLA-b/N.KY, N.CLO+a/N.KX) for a, b in q]; y = []
        for (la, lo), (a, b) in zip(la_lo, q):
            if 41.4076 < la < 41.4149 and 2.2191 < lo < 2.2289: k = float(lee(RT, a, b)); y.append(k-Y0-.4)
            else: la1, lo1 = min(max(la, 41.4078), 41.4147), min(max(lo, 2.2192), 2.2288); w = xz(la1, lo1); y.append((-8 if lee(SEA*1.0, *w, True) > .5 or lo > 2.2296 or (lo > 2.2262 and la > 41.4149) else max(4.0, float(lee(RT, *w))-.4 if abs(la1-la)+abs(lo1-lo) < .0006 else 4.0))-Y0)
        if max(y) < MAR: continue
        for w in piezas(c.difference(zona), .5): vv, tr = tria(w); f = lambda a, b: (y[0]*(1-(a-x)/g_)*(1-(b-z)/g_)+y[1]*(a-x)/g_*(1-(b-z)/g_)+y[2]*(a-x)/g_*(b-z)/g_+y[3]*(1-(a-x)/g_)*(b-z)/g_); add((FK, 'real', 'base', 'losa'), [(a, f(a, b), b) for a, b in vv], tr, (.62,.62,.60))
for x in np.arange(-R1, R1, 200):
    for z in np.arange(-R1, R1, 200): add((FK, 'real', 'base', 'aigua'), [(x, MAR, z), (x+200, MAR, z), (x+200, MAR, z+200), (x, MAR, z+200)], [(0,2,1),(0,3,2)], (1,1,1))
rumbo = lambda b: np.array([math.sin(b), -math.cos(b)])
if len(sys.argv) > 4:
    EX = 1.35
    for perf, R_, cl in zip(json.load(open(sys.argv[4])), (1150, 1250, 1350), ((.36,.42,.37),(.44,.51,.56),(.58,.65,.74))):
        P_ = np.array(perf); P_ = np.array([P_[(k-1) % 360]*.25+P_[k]*.5+P_[(k+1) % 360]*.25 for k in range(360)])
        for k in range(360):
            a, b = rumbo(math.radians(k))*R_, rumbo(math.radians(k+1))*R_; h0, h1 = P_[k]*R_*EX, P_[(k+1) % 360]*R_*EX
            if max(h0, h1) > 1.5: add((FK, 'real', 'base', 'monte'), [(a[0], -10, a[1]), (b[0], -10, b[1]), (b[0], h1, b[1]), (a[0], h0, a[1])], [(0,1,2),(0,2,3)], cl)
def lejano(la, lo, fn, R=1100, ex=1.0):
    v = np.array(xz(la, lo)); d = np.linalg.norm(v); k = min(1, R/d); fn(v*k, k*ex)
pr = lambda c, z0, r0, r1, h, k, cl, n=12, mat='monte': add((FK, 'real', 'base', mat), [(c[0]+r*k*math.cos(6.2832*i/n), MAR+z*k, c[1]+r*k*math.sin(6.2832*i/n)) for r, z in ((r0, z0), (r1, z0+h)) for i in range(n)], [t for i in range(n) for t in ((i, n+i, (i+1) % n), ((i+1) % n, n+i, n+(i+1) % n))], cl)
def xemeneies(c, k):                                         # las Tres Chimeneas de Sant Adrià: 200 m
    e = np.array([.52, -.85]); e /= np.linalg.norm(e); f = np.array([-e[1], e[0]])
    for i in (-1, 0, 1):
        q = c+e*i*46*k; pr(q, 0, 13, 9.5, 120, k, (.66,.56,.46), 14); pr(q, 120, 9.5, 8, 72, k, (.68,.58,.48), 14); pr(q, 192, 8.6, 8.6, 8, k, (.80,.36,.28), 14)
        b = q+f*26*k; add((FK, 'real', 'base', 'monte'), [(b[0]+(e[0]*s-f[0]*t)*20*k, MAR+y*k, b[1]+(e[1]*s-f[1]*t)*20*k) for y in (0, 72) for s, t in ((-1,-1),(1,-1),(1,1),(-1,1))], [(0,4,1),(1,4,5),(1,5,2),(2,5,6),(2,6,3),(3,6,7),(3,7,0),(0,7,4),(4,7,6),(4,6,5)], (.60,.52,.44))
lejano(41.4243, 2.2322, xemeneies); est['Tres Chimeneas'] = 1
lejano(41.4035, 2.1895, lambda c, k: (pr(c, 0, 17, 18, 95, k, (.46,.42,.56)), pr(c, 95, 18, 3, 48, k, (.46,.42,.56)))); lejano(41.3868, 2.1975, lambda c, k: pr(c, 0, 20, 20, 154, k, (.52,.58,.66), 4)); lejano(41.3873, 2.1965, lambda c, k: pr(c, 0, 20, 20, 154, k, (.48,.54,.60), 4)); lejano(41.3683, 2.1901, lambda c, k: pr(c, 0, 34, 14, 99, k, (.55,.64,.74), 4)); lejano(41.4225, 2.1187, lambda c, k: (pr(c, 480, 45, 40, 35, k*1.5, (.66,.62,.60), 4), pr(c, 515, 12, 1, 50, k*1.5, (.70,.66,.62)))); lejano(41.4173, 2.1143, lambda c, k: (pr(c, 430, 6, 4, 260, k*1.2, (.74,.74,.76)), pr(c, 510, 22, 22, 26, k*1.2, (.74,.74,.76))))
c = shapely.segmentize(zona.buffer(-.3).exterior, 3.0).coords      # valla de obra solo donde hay tierra
for a, b in zip(c[:-1], c[1:]):
    a, b = np.array(a), np.array(b); m_ = (a+b)/2
    if S1(*m_) < MAR+.3 or OC.distance(Point(m_)) < .5: continue
    u = (b-a)/math.dist(a, b); y = min(S1(*a), S1(*b)); caja('ambiente', 'detalle', 'pintada', (m_[0], y+1.1, m_[1]), (math.dist(a, b)+.02, 2.7, .08), u, (.30,.36,.40), True); caja('ambiente', 'detalle', 'pintada', (m_[0], y+2.48, m_[1]), (math.dist(a, b), .10, .14), u, (.20,.45,.75))
# ---------------------------------------------------------------- recorrido: camino a pie por celdas, sin muros ni obstáculos
blo = mar.copy()
for s in COL.values():
    for q in s['cajas']:
        if q[2]+q[5]/2 < float(suelo(q[1], q[3]))+.45 or q[2]-q[5]/2 > float(suelo(q[1], q[3]))+1.9: continue
        r = max(q[4], q[6])/2+.4; co, si = math.cos(q[7]), math.sin(q[7])
        for a in np.arange(-q[4]/2, q[4]/2+.01, 1.0):
            for b in np.arange(-q[6]/2, q[6]/2+.01, 1.0):
                i, j = int((q[3]-si*a+co*b-zz0)/C), int((q[1]+co*a+si*b-zx0)/C)
                if 0 <= i < nz and 0 <= j < nx: blo[i, j] = True
ESC = shapely.contains_xy(RESU.buffer(2.0), cx, cz); blo[shapely.contains_xy(RESU.buffer(.3), cx, cz)] = False; blo |= shapely.contains_xy(OC.buffer(1.2), cx, cz) | hoyc
def camino(p, q):
    f = lambda w: (int((w[1]-zz0)/C), int((w[0]-zx0)/C))
    def cerca(k): return min(((abs(i-k[0])+abs(j-k[1]), (i, j)) for i in range(max(0, k[0]-8), min(nz, k[0]+9)) for j in range(max(0, k[1]-8), min(nx, k[1]+9)) if not blo[i, j]), default=(0, None))[1]
    a, b = cerca(f(p)), cerca(f(q)); D = {a: 0}; V = {}; h = [(0, a)]
    while h:
        d, k = heapq.heappop(h)
        if k == b: break
        for di, dj in ((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)):
            n = (k[0]+di, k[1]+dj)
            if not (0 <= n[0] < nz and 0 <= n[1] < nx) or blo[n] or abs(H[n]-H[k]) > (6.0 if ESC[n] and ESC[k] else .85): continue
            if di and dj and (blo[k[0]+di, k[1]] or blo[k[0], k[1]+dj]): continue
            w = D[k]+math.hypot(di, dj)
            if w < D.get(n, 1e9): D[n] = w; V[n] = k; heapq.heappush(h, (w+math.hypot(n[0]-b[0], n[1]-b[1]), n))
    if b not in V: print('   sin paso a', q); return []
    o = [b]
    while o[-1] != a: o.append(V[o[-1]])
    return [(gx[j]+C/2, gz[i]+C/2) for i, j in o[::-1]]
hit = [M_(630, 440), M_(700, 520), M_(790, 500), M_(860, 460), M_(930, 520), M_(1000, 640), M_(900, 560), M_(905, 380), M_(840, 300), M_(935, 330)]; RUT = []
for a, b in zip(hit[:-1], hit[1:]): w = camino(a, b); print('  tramo', len(w)*C if w else 'SIN PASO'); RUT += w
import metro
_tr = [LineString(linea(e)) for e in E if e['type'] == 'way' and e.get('tags', {}).get('railway') == 'tram' and len(e.get('geometry', [])) > 1]; _tp = [np.array(xz(e['lat'], e['lon'])) for e in E if e['type'] == 'node' and e.get('tags', {}).get('railway') == 'tram_stop']
TRAM = metro.tranvia(N, _tr, _tp[0], S1, zona, 'Fòrum · T4', tierra) if _tr and _tp else None
tic('toboganes, puerto, fondo y ruta'); SUB.construye(N); tic('subsuelo')
import relleno
from scipy.spatial import cKDTree as _KD
_RK = _KD(np.array([[float(p[0]), float(p[-1])] for p in RUT])); _VIA = unary_union([l.buffer(3.2) for l in _tr]) if _tr else Polygon(); shapely.prepare(_VIA); _s0 = np.array(M_(685, 490))
_zi = prep(zona.buffer(-4)); _ed = unary_union([OC.buffer(.6), RESU]); shapely.prepare(_ed)
def _porque(q, r):
    p = Point(q); ch = r < 1.0; y = float(S1(*q))
    if not _zi.contains(p): return 'zona'
    if y < MAR+1.0: return 'agua'
    if _ed.distance(p) < r: return 'edificio o escalera'
    if _VIA.distance(p) < r: return 'tranvía'
    if _RK.query(q)[0] < r+(.4 if ch else 1.6): return 'ruta'
    if math.dist(q, _s0) < r+5: return 'salida'
    if any(math.dist(q, o) < r+w*(.45 if ch else .8) for o, w in OCU if w < 6): return 'ocupado'
    P = np.array([q+np.array([math.cos(a), math.sin(a)])*r for a in np.arange(0, 6.28, .79)]+[q]); g = suelo(P[:, 0], P[:, 1]); return '' if np.ptp(g) < r*.16+(.8 if ch else .45) else 'pendiente'
_cabe = lambda q, r: not _porque(q, r)
print('relleno', relleno.rellena(COL, zona, _cabe, lambda x, z: float(S1(x, z)), caja, prisma, cable, OC, est, 4.0, porque=_porque), 'módulos'); tic('relleno'); est['pozos de alcantarilla'] = len(SUB.pozos); est['galerías (m)'] = sum(g.length for g in SUB.L); est['cisternas'] = len(SUB.cis)
Image.fromarray((mar*255).astype(np.uint8)).save(OUT+'/mapa_mar.png')
# ---------------------------------------------------------------- mapas de luz y alturas
LAD = max(zx1-zx0, zz1-zz0)+16; bx0, bz0 = zx0-8, zz0-8; N2, N1 = 2048, 1024
def difunde(im, nuc): n = im.shape[0]+nuc.shape[0]; F = np.fft.irfft2(np.fft.rfft2(im, (n, n))*np.fft.rfft2(nuc, (n, n)), (n, n)); k = nuc.shape[0]//2; return np.maximum(F[k:k+im.shape[0], k:k+im.shape[1]], 0)
foc, luz = np.zeros((N2, N2, 3)), np.zeros((N1, N1, 3))
for x, y, z, r_, g__, b_, i_ in EMI:
    for im_, n_ in ((foc, N2), (luz, N1)):
        a, b = int((z-bz0)/LAD*n_), int((x-bx0)/LAD*n_)
        if 0 <= a < n_ and 0 <= b < n_: im_[a, b] += np.array([r_, g__, b_])*i_*(.55 if n_ == N1 else .25)
px = LAD/N1; R_ = int(16/px); gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; d2 = gx_**2+gy_**2; nuc = 14/(d2+14)**1.35*np.clip(1-np.sqrt(d2)/16, 0, 1); luz = np.dstack([difunde(luz[..., k], nuc) for k in range(3)])
px = LAD/N2; R_ = 5; gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; nuc = np.exp(-(gx_**2+gy_**2)/(2*.45**2)); foc = np.dstack([difunde(foc[..., k], nuc) for k in range(3)])
g8 = lambda a, m: (np.clip(a/m, 0, 1)**(1/2.2)*255).astype(np.uint8); Image.fromarray(g8(luz, 1.6)).save(OUT+'/mapa_luz.png'); Image.fromarray(g8(foc, 2.2)).save(OUT+'/mapa_focos.png')
ce = (np.arange(N1)+.5)/N1*LAD; X_, Z_ = np.meshgrid(ce+bx0, ce+bz0); hs = suelo(X_, Z_); q_ = np.lib.stride_tricks.sliding_window_view(np.pad(hs, 3, 'edge'), (7, 7)); hs = q_.min((2, 3)); ti = Image.new('F', (N1, N1), -10.0); dr = ImageDraw.Draw(ti)
for p, y in sorted(huellas, key=lambda v: v[1]): dr.polygon([((a-bx0)/LAD*N1, (b-bz0)/LAD*N1) for a, b in p.exterior.coords], fill=float(y)) if p.area > 0 and not p.equals(PER) else None
tj = np.array(ti); edm = Image.fromarray(((tj > -9.9)*255).astype(np.uint8)); ao = .55*np.array(edm.filter(ImageFilter.GaussianBlur(1.4/LAD*N1)))/255.+.35*np.array(edm.filter(ImageFilter.GaussianBlur(7/LAD*N1)))/255.
Image.fromarray(np.dstack([np.clip((hs+12)/24, 0, 1)*255, np.clip((tj+10)/100, 0, 1)*255, (1-ao)*255]).astype(np.uint8)).save(OUT+'/mapa_alto.png')
# ---------------------------------------------------------------- salida
sectores = sorted(({k[0] for k in G} | set(COL) | set(INST))-{FK}); arr = {}; dentro = lambda s: zona.buffer(1).intersects(box(s[0]*SEC, s[1]*SEC, (s[0]+1)*SEC, (s[1]+1)*SEC))
for (s, capa, niv, mat), (v, t, c, uv) in G.items(): n = f'{s[0]}_{s[1]}|{capa}|{niv}|{mat}'; arr[n+'|v'] = np.array(v, np.float32); arr[n+'|t'] = np.array(t, np.int32); arr[n+'|c'] = np.array(c, np.float32); arr.update({n+'|u': np.array(uv, np.float32)} if niv.endswith('uv') else {})
np.savez(OUT+'/malla.npz', **arr)
for s in sectores: COL[s]['piezas'] = INST[s]; COL[s]['rompibles'] = ROM[s]; json.dump(COL[s], open(f'{OUT}/s_{s[0]}_{s[1]}.json', 'w'), separators=(',', ':'))
r2 = lambda *a: [round(float(q), 2) for q in a]; cs = [np.array(M_(x, y)) for x in range(650, 720, 4) for y in range(440, 540, 4)]; cs = [c for c in cs if en_llano(c, 2.5)]; sa = min(cs, key=lambda c: math.dist(c, M_(672, 470))) if cs else M_(640, 440); di = np.subtract(M_(1090, 440), sa); di = di/np.linalg.norm(di)
SIT += [('Edifici Fòrum', np.array(MUS.centroid.coords[0]), S1(*MUS.centroid.coords[0])), ('Port Fòrum', np.array(M_(905, 640)), MAR), ("Parc dels Auditoris", np.array(M_(925, 330)), S1(*M_(925, 330)))]
man = {'lugar': 'Parc del Fòrum', 'zona': [LA0, LO0, LA1, LO1], 'giro_grados': 0.0, 'cota_msnm': Y0, 'sector_m': SEC, 'sectores': [list(s) for s in sectores], 'contorno': [r2(a, b) for a, b in zona.exterior.coords], 'estimado': {k: round(float(v)) for k, v in est.items()}, 'sitios': [{'nombre': n, 'x': round(float(c[0]), 1), 'y': round(float(y), 1), 'z': round(float(c[1]), 1)} for n, c, y in SIT],
  'atribucion': '© OpenStreetMap contributors (ODbL) · Relieve y alturas: © Institut Cartogràfic i Geològic de Catalunya (CC BY 4.0)', 'salida': r2(sa[0], sa[1], S1(*sa), di[0], di[1]), 'mapa': [round(bx0, 3), round(bz0, 3), round(LAD, 3)], 'mar': MAR, 'mar_red': r2(zx0, zz0, C), 'toboganes': TOB+[dict(t, nombre='Atajo %d' % (k+1)) for k, t in enumerate(SUB.tob)], 'metro': [TRAM] if TRAM else [], 'ascensores': ASC+[r2(*q) for q in SUB.salidas], 'n_ascensores': len(ASC), 'pozos': [r2(c[0], S1(*c), c[1], float(SUB.y(*c))) for c in SUB.pozos], 'cisternas': [r2(*c) for c in SUB.salas], 'tubos': [r2(p_[0], y_, p_[1], w_[0], w_[1]) for p_, y_, w_ in SUB.barras], 'coche': r2(*A4) if A4 else [], 'secretos': {}, 'parques': [r2(*q[:1], q[2], q[1], *q[3:5])+[q[5]] for q in PQ], 'obras': [], 'tiendas': [], 'ruta': [r2(a, S1(a, b), b) for a, b in RUT], 'red': [r2(p[0], y, p[1])+['barra']+r2(*w) for p, y, w in barras], 'cadenas': [], 'vigas': [], 'aberturas': [], 'agujeros': [], 'abiertos': [], 'barcas': [r2(*c) for c in bar[nr:]], 'varadas': [r2(*c) for c in ramp], 'azoteas': [r2(p.representative_point().x, y, p.representative_point().y, p.area)+[0] for p, y in azot]}
json.dump(man, open(OUT+'/distrito.json', 'w'), ensure_ascii=False, indent=0); json.dump([[round(float(y), 2), [r2(0,0)[:0]+[[round(a, 2), round(b, 2)] for a, b in r] for r in anillos(p)]] for p, y in huellas if not p.equals(PER) and p.area > 0 and not any(p is f for f in flota)], open(OUT+'/huellas.json', 'w'))
tr = collections.Counter()
for (s, capa, niv, mat), g in G.items(): tr[(capa, niv)] += len(g[1])
print('sectores', len(sectores), 'triángulos', dict(tr), sum(tr.values())); print('choque: cajas', sum(len(c['cajas']) for c in COL.values()), 'convexos', sum(len(c['convexos']) for c in COL.values())); print({k: round(float(v)) for k, v in est.items()})
