"""Distrito real de OpenStreetMap -> sectores para Godot. Uso: distrito.py osm.json mdt.tif salida lat0 lon0 lat1 lon1
Capas: real (OSM) · estimado (fachadas, cornisas, pretiles, trastos de azotea) · parkour (cables, farolas, mástiles)."""
import sys, json, math, random, os, collections
import numpy as np
from PIL import Image
import shapely
from shapely.geometry import Polygon, LineString, Point, box, MultiPoint
from shapely.ops import polygonize, unary_union, split, linemerge
from shapely.strtree import STRtree
import mapbox_earcut as earcut
OSM, TIF, OUT = sys.argv[1:4]
LA0, LO0, LA1, LO1 = map(float, sys.argv[4:8])
os.makedirs(OUT, exist_ok=True)
random.seed(7); ANCHO_CALLE = float(sys.argv[8]) if len(sys.argv) > 8 else 3.0   # veces el ancho real (1 = real)
PLANTA = 3.2; SEC = 64.0
E = json.load(open(OSM))['elements']
la = math.radians((LA0+LA1)/2); e2 = 0.00669438; W = 1-e2*math.sin(la)**2
KY = math.pi/180*6378137*(1-e2)/W**1.5; KX = math.pi/180*6378137*math.cos(la)/W**.5
CLA, CLO = (LA0+LA1)/2, (LO0+LO1)/2
def plano(la_, lo_): return ((lo_-CLO)*KX, (la_-CLA)*KY)
def num(x):
    try: return float(str(x).replace('m','').replace(',', '.').split(';')[0])
    except Exception: return None
def polys(e):
    """Polígonos de una vía cerrada o de un multipolígono (en metros, este/norte)."""
    if e['type'] == 'way':
        g = [plano(p['lat'], p['lon']) for p in e.get('geometry', [])]
        return [Polygon(g)] if len(g) > 3 and g[0] == g[-1] else []
    out, inn = [], []
    for m in e.get('members', []):
        g = m.get('geometry')
        if m['type'] == 'way' and g and len(g) > 1:
            (inn if m['role'] == 'inner' else out).append(LineString([plano(p['lat'], p['lon']) for p in g]))
    f = lambda L: list(polygonize(unary_union(L))) if L else []
    o = unary_union(f(out)) if out else Polygon()
    if inn: o = o.difference(unary_union(f(inn)))
    return piezas(o)
def piezas(g, amin=.5):
    if g.is_empty: return []
    gs = g.geoms if hasattr(g, 'geoms') else [g]
    return [p for p in gs if p.geom_type == 'Polygon' and p.area > amin]
zona0 = box(*plano(LA0, LO0), *plano(LA1, LO1))
# giro: la orientación dominante de las fachadas se alinea con los ejes
ac = 0j
for e in E:
    if 'building:part' in e.get('tags', {}) or 'building' in e.get('tags', {}):
        for p in polys(e):
            c = np.array(p.exterior.coords); d = np.diff(c, axis=0); L = np.hypot(*d.T); a = np.arctan2(d[:,1], d[:,0])
            ac += (L*np.exp(4j*a)).sum()
GIRO = -np.angle(ac)/4; COSG, SENG = math.cos(GIRO), math.sin(GIRO)
def xz(g):  # este/norte -> x, z del juego (z = -norte girado)
    return shapely.transform(g, lambda c: np.c_[c[:,0]*COSG-c[:,1]*SENG, -(c[:,0]*SENG+c[:,1]*COSG)])
zona = xz(zona0)
# --- suelo (IGN MDT02)
T = Image.open(TIF); A = np.array(T).astype(float); sc = T.tag_v2[33550]; tp = T.tag_v2[33922]
if A.max() > 1000: A /= 10
def suelo(x, z):
    x = np.asarray(x, float); n = -np.asarray(z, float)
    e = x*COSG+n*SENG; no = -x*SENG+n*COSG
    u = np.clip((e/KX+CLO-tp[3])/sc[0]-.5, 0, A.shape[1]-2); v = np.clip((tp[4]-(no/KY+CLA))/sc[1]-.5, 0, A.shape[0]-2)
    i, j = np.floor(v).astype(int), np.floor(u).astype(int); fv, fu = v-i, u-j
    return AS[i,j]*(1-fv)*(1-fu)+AS[i+1,j]*fv*(1-fu)+AS[i,j+1]*(1-fv)*fu+AS[i+1,j+1]*fv*fu-Y0
AS = A.copy()
for _ in range(6):
    P = np.pad(AS, 1, 'edge'); AS = (P[:-2,1:-1]+P[2:,1:-1]+P[1:-1,:-2]+P[1:-1,2:]+4*P[1:-1,1:-1])/8
Y0 = 0.0; Y0 = float(suelo(0, 0))
# --- volúmenes
MONU = {'cathedral','church','chapel','palace','townhall','synagogue'}
bl, pa = [], []
for e in E:
    t = e.get('tags', {})
    if 'building' in t or 'building:part' in t or t.get('man_made') == 'tower':
        for p in polys(e):
            p = xz(p).buffer(0)
            if p.is_empty or not p.intersects(zona): continue
            (pa if 'building:part' in t or t.get('man_made') == 'tower' else bl).append((p, t, e['id']))
btree = STRtree([b[0] for b in bl])
def alturas(t):
    h, lv = num(t.get('height')), num(t.get('building:levels'))
    b = num(t.get('min_height'));
    if b is None: b = (num(t.get('building:min_level')) or 0)*PLANTA
    src = 'altura OSM' if h else 'plantas OSM' if lv else 'sin dato'
    return b, (h or (lv*PLANTA if lv else None)), src
cuenta = collections.Counter()
V = []  # volúmenes: poli, base, muro, techo(alto), forma, t, bid, monumento
for p, t, i in pa:
    b, h, src = alturas(t)
    if h is None: h = b+PLANTA
    cuenta['partes: '+src] += 1
    rs = t.get('roof:shape', 'flat'); rh = num(t.get('roof:height'))
    if rs != 'flat':
        if rh is None: rh = min(3.0, .22*math.sqrt(p.area)); top = h
        else: top = h-rh if 'height' in t else h
    else: rh, top = 0, h
    V.append([p, b, top, rh, rs, t, None, i])
ptree = STRtree([v[0] for v in V]) if V else None
restos = []
for k, (p, t, i) in enumerate(bl):
    b, h, src = alturas(t)
    dentro = [V[j][0] for j in ptree.query(p) if V[j][0].intersection(p).area > .5*V[j][0].area]
    r = p.difference(unary_union(dentro).buffer(.05)) if dentro else p
    for q in piezas(r.buffer(-.3).buffer(.3), 4):
        if h is None:
            if dentro: cuenta['resto de edificio sin altura (patio abierto)'] += 1; restos.append((i, round(q.area))); continue
            cuenta['edificios: sin dato (1 planta supuesta)'] += 1
        else: cuenta['edificios: '+src] += 1
        V.append([q, b, h or PLANTA, 0, 'flat', t, k, i])
for v in V:
    c = v[0].representative_point(); js = [j for j in btree.query(c) if bl[j][0].contains(c)]
    v[6] = js[0] if js else -1
# pasajes: la calle atraviesa el edificio
pas = []
for e in E:
    t = e.get('tags', {})
    if 'highway' in t and t.get('tunnel') in ('building_passage', 'yes') and e['type'] == 'way':
        pas.append(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(1.7, cap_style='square'))
PAS = unary_union(pas) if pas else Polygon()
suelo_v, alto_v = [], []
for v in sorted(V, key=lambda v: -v[2]): (alto_v if v[1] > .5 else suelo_v).append(v)
ocup = Polygon(); base0 = []
for v in suelo_v:
    q = v[0].simplify(.06).buffer(0)
    if not ocup.is_empty: q = q.difference(ocup)
    q = shapely.set_precision(q, .01)
    for r in piezas(q.buffer(-.12, join_style='mitre').buffer(.12, join_style='mitre'), 1.5):
        if v[2] > 4 and r.intersects(PAS):
            for c in piezas(r.intersection(PAS), 1): alto_v.append([c, PLANTA, v[2]] + v[3:]); cuenta['pasajes bajo edificio'] += 1
            for c in piezas(r.difference(PAS), 1): base0.append([c]+v[1:])
        else: base0.append([r]+v[1:])
    ocup = unary_union([ocup, q])
# cota de cada edificio
cot = {}
def cota(v):
    k = v[6] if v[6] >= 0 else ('v', v[7])
    if k not in cot:
        g = bl[v[6]][0] if v[6] >= 0 else v[0]
        c = np.array(g.exterior.coords); cot[k] = float(np.median(suelo(c[:,0], c[:,1])))
    return cot[k]
def dato(v): return bl[v[6]][1] if v[6] >= 0 else v[5]
for v in base0+alto_v:
    y = cota(v); d = dato(v); v.append(y)
    n = (d.get('name', '')+' '+v[5].get('name', '')).lower()
    v.append(d.get('building') in MONU or v[5].get('building:part') in ('palace','chapel') or 'historic' in v[5] or any(w in n for w in ('catedral','palau','casa de l','capella','pont del')) or v[5].get('man_made') == 'tower')
    v.append('catedral de la santa' in n)
base0 = [v for v in base0 if v[0].is_valid]
# --- ENSANCHE: las manzanas se separan enteras (los edificios no cambian de forma ni de medida) hasta que cada calle mide ANCHO_CALLE veces la real
EJES = []
for e in E:
    t = e.get('tags', {})
    if e['type'] == 'way' and 'highway' in t and t.get('area') != 'yes' and 'tunnel' not in t and t['highway'] not in ('steps', 'cycleway', 'corridor'):
        g = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).intersection(zona.buffer(8))
        EJES += [(l_, t.get('name')) for l_ in (g.geoms if hasattr(g, 'geoms') else [g]) if l_.geom_type == 'LineString' and l_.length > 1]
corte = unary_union([l_.buffer(.45) for l_, _ in EJES]) if ANCHO_CALLE > 1 else Polygon()
BL = [g for g in piezas(unary_union([v[0].buffer(.4, join_style='mitre') for v in base0]).difference(corte), 1)]; BT = STRtree(BL)
for v in base0: v.append(int(BT.nearest(v[0].representative_point())))
us = sorted({v[11] for v in base0})
for v in base0: v[11] = us.index(v[11])
BR = [unary_union([v[0] for v in base0 if v[11] == i]) for i in range(len(us))]; D = np.zeros((len(BR), 2)); pares = []; medida = []
TR = STRtree(BR)
def ancho(q, w, tree, sel):
    """Anchura libre en q a lo largo de w y qué manzana hay a cada lado."""
    out, ids = 0, []
    for sg in (1, -1):
        L = LineString([q, q+w*sg*80]); c = [(Point(q).distance(g), j) for j in tree.query(L) if not (g := L.intersection(sel[j])).is_empty]
        if not c: return None
        m_ = min(c); out += m_[0]; ids.append(m_[1])
    return out, ids
mues = []
for l_, nom_ in EJES:
    for s in np.arange(1.5, l_.length-1, 3.0):
        a, b, m_ = (np.array(l_.interpolate(k).coords[0]) for k in (s-.5, s+.5, s)); d = (b-a)/np.linalg.norm(b-a); w = np.array([-d[1], d[0]]); q = ancho(m_, w, TR, BR)
        if q and 1 < q[0] <= 12 and zona.buffer(-2).contains(Point(m_)): mues.append((m_, w, q[0], q[1], nom_))
if ANCHO_CALLE > 1:
    from shapely.affinity import translate
    from shapely.ops import nearest_points
    HB = [g.simplify(.3) for g in BR]; C0 = np.array([g.centroid.coords[0] for g in BR]); tam = np.array([g.area for g in BR])
    for i in range(len(BR)):
        for j in range(i+1, len(BR)):
            d = HB[i].distance(HB[j])
            if d < 30 : pares.append((i, j, d, min(d, 6)*(ANCHO_CALLE-1)+d if d <= 12 else d))
    D = C0*.12
    HB = [g.simplify(.8) for g in BR]; PI, PJ, d0, ob = (np.array([p_[k] for p_ in pares]) for k in range(4)); PI, PJ = PI.astype(int), PJ.astype(int)
    M_ = [m for m in mues if m[3][0] != m[3][1]]; SI, SJ = (np.array([m[3][k] for m in M_]) for k in (0, 1)); SW = np.array([m[1] for m in M_]); ST = np.c_[-SW[:,1], SW[:,0]]; S0 = np.array([m[2] for m in M_])
    MC = {n_: np.median([m[2] for m in mues if m[4] == n_]) for n_ in {m[4] for m in mues}}; nec = (ANCHO_CALLE*1.03-1)*np.minimum(S0, np.maximum(6, [1.2*MC[m[4]] for m in M_]))   # una placita no ensancha toda su calle; wp = tam[PJ]/(tam[PI]+tam[PJ]); ws = tam[SJ]/(tam[SI]+tam[SJ]); grado = np.maximum(np.bincount(np.r_[SI, SJ], minlength=len(D)), 1)
    # programa lineal: lo mínimo que hay que mover las manzanas para que cada calle cumpla; se afina 8 veces con las distancias nuevas
    from scipy.optimize import linprog
    from scipy.sparse import lil_matrix
    nB, nS, nP = len(D), len(M_), len(pares); NV = 2*nB+2*nS+2*nP    # D, exceso y resbalón de cada punto; exceso y holgura de cada pareja
    for it in range(8):
        TH = np.array([translate(g, *D[k]) for k, g in enumerate(HB)], dtype=object); c = shapely.get_coordinates(shapely.shortest_line(TH[PI], TH[PJ])).reshape(-1, 4); q = c[:,2:]-c[:,:2]; L0 = np.hypot(*q.T)
        VU = np.where(L0[:,None] > .05, q/np.maximum(L0, .05)[:,None], (C0+D)[PJ]-(C0+D)[PI]); VU /= np.linalg.norm(VU, axis=1)[:,None]
        A_ = lil_matrix((2*nS+nS+2*nP, NV)); b_ = np.zeros(A_.shape[0]); cst = np.zeros(NV); cst[2*nB:2*nB+nS] = 1; cst[2*nB+nS:2*nB+2*nS] = .7; cst[2*nB+2*nS:2*nB+2*nS+nP] = .3; cst[2*nB+2*nS+nP:] = 60; f_ = 0
        for k in range(nS):
            i, j = SI[k], SJ[k]
            for a in (0, 1): A_[f_, 2*i+a] -= SW[k,a]; A_[f_, 2*j+a] += SW[k,a]; A_[f_+1, 2*i+a] += SW[k,a]; A_[f_+1, 2*j+a] -= SW[k,a]
            b_[f_] = -nec[k]; A_[f_+1, 2*nB+k] = -1; b_[f_+1] = nec[k]; f_ += 2
        for k in range(nS):      # |resbalón| <= t (una desigualdad por signo, alternando no basta: se suma como dos columnas)
            i, j = SI[k], SJ[k]
            for a in (0, 1): A_[f_, 2*i+a] += ST[k,a]; A_[f_, 2*j+a] -= ST[k,a]
            A_[f_, 2*nB+nS+k] = -1; f_ += 1
        for k in range(nP):
            i, j = PI[k], PJ[k]; k0 = L0[k]-(D[j]-D[i])@VU[k]
            for a in (0, 1): A_[f_, 2*j+a] -= VU[k,a]; A_[f_, 2*i+a] += VU[k,a]; A_[f_+1, 2*j+a] += VU[k,a]; A_[f_+1, 2*i+a] -= VU[k,a]
            A_[f_, 2*nB+2*nS+nP+k] = -1; b_[f_] = k0-ob[k]*1.02; A_[f_+1, 2*nB+2*nS+k] = -1; b_[f_+1] = ob[k]*1.02-k0; f_ += 2
        neg = A_[2*nS:3*nS].copy().tocsr(); neg[:, :2*nB] *= -1; from scipy.sparse import vstack as _vs
        A2 = _vs([A_.tocsr(), neg]); b2 = np.r_[b_, np.zeros(nS)]
        lim = [(None, None)]*(2*nB)+[(0, None)]*(NV-2*nB); lim[0] = lim[1] = (0, 0)
        R0 = linprog(cst, A_ub=A2, b_ub=b2, bounds=lim, method='highs')
        if R0.status != 0: print('LP', R0.message); break
        N_ = R0.x[:2*nB].reshape(-1, 2); mov = np.abs(N_-D).max(); D = N_ if it < 2 else D+(N_-D)*.8
        if mov < .05: break
    L = np.array([translate(HB[i], *D[i]).distance(translate(HB[j], *D[j])) for i, j in zip(PI, PJ)]); peor = max(0, float(((ob-L)/np.maximum(ob, 1)).max())); peor_s = max(0, float(((nec-((D[SI]-D[SJ])*SW).sum(1))/(3*S0)).max()))
    D -= (D*tam[:,None]).sum(0)/tam.sum()
    print('ensanche: manzanas', len(BR), 'pares', len(pares), 'vueltas', it, 'falta máx. entre manzanas %.1f%%, en calles %.1f%%' % (peor*100, peor_s*100)); assert np.isfinite(D).all()
def desp(P):
    P = np.asarray(P, float); q = shapely.points(P); d = np.stack([shapely.distance(q, g) for g in BR], 1); w = 1/(d+1e-3)**3; return (w@D)/w.sum(1)[:, None]
def deforma(g, paso=0):
    if paso: g = shapely.segmentize(g, paso)
    return shapely.transform(g, lambda c: np.round(c+desp(c), 5))
zona_r = zona; suelo_r = suelo; xz_r = xz
if ANCHO_CALLE > 1:
    from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
    x0, z0, x1, z1 = zona_r.bounds; gx, gz = np.meshgrid(np.arange(x0-14, x1+14, 4.0), np.arange(z0-14, z1+14, 4.0)); P = np.c_[gx.ravel(), gz.ravel()]; Q = P+desp(P); hs = suelo_r(P[:,0], P[:,1])
    LI, NI = LinearNDInterpolator(Q, hs), NearestNDInterpolator(Q, hs)
    def suelo(x, z):
        x, z = np.asarray(x, float), np.asarray(z, float); h = LI(x, z); return np.where(np.isnan(h), NI(x, z), h)
    for v in base0: v[0] = shapely.set_precision(shapely.affinity.translate(v[0], *D[v[11]]), .01)
    for v in alto_v:      # puentes y pasajes se estiran con la calle; si el estirón los retuerce, vale su envolvente
        g = deforma(v[0], 0); v[0] = g if g.is_valid and g.geom_type == 'Polygon' else shapely.geometry.Polygon(g.convex_hull.exterior)
    zona = deforma(zona_r, 10).buffer(0).simplify(1.0)
    xz = lambda g: deforma(xz_r(g), 4).simplify(.08) if g.geom_type != 'Point' else deforma(xz_r(g))
bt = STRtree([v[0] for v in base0]); topes = np.array([v[8]+v[2] for v in base0])
altos = unary_union([v[0] for v in alto_v]) if alto_v else Polygon()
def tope(pts):
    r = np.full(len(pts), -99.0); a, b = bt.query(shapely.points(pts), predicate='intersects'); np.maximum.at(r, a, topes[b]); return r
# --- acumulador de geometría
G = collections.defaultdict(lambda: [[], [], [], []]); COL = collections.defaultdict(lambda: {'cajas': [], 'convexos': [], 'suelo': []})
def sec(x, z): return (math.floor(x/SEC), math.floor(z/SEC))
def add(k, vs, tri, col, uv=None):
    g = G[k]; o = len(g[0]); g[3].extend(uv or [(0.0, 0.0)]*len(vs)); g[0].extend(vs); g[1].extend([(a+o, b+o, c+o) for a, b, c in tri]); g[2].extend([(*col, 1.0)[:4]]*len(vs))
def cuadro(capa, niv, mat, c, w, h, u, n, col=(1,1,1), uv=(0,0,1,1), inc=0.0):
    """Panel plano que mira hacia n (c = centro). inc: cuánto sale por abajo (toldos)."""
    x0, y0, x1, y1 = uv; vs = [(c[0]+u[0]*a*w/2+n[0]*o, c[1]+b*h/2, c[2]+u[1]*a*w/2+n[1]*o) for a, b, o in ((-1,1,0),(1,1,0),(1,-1,inc),(-1,-1,inc))]; uvs = [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]
    d = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); f = d[0]*n[0]+d[2]*n[1] > 0
    if u[0]*n[1]-u[1]*n[0] < 0: uvs = [(x1,y0),(x0,y0),(x0,y1),(x1,y1)]      # que los rótulos no salgan del revés
    add((sec(c[0], c[2]), capa, niv, mat), vs, [(0,1,2),(0,2,3)] if f else [(0,2,1),(0,3,2)], col, uvs)
EMI = []
def emite(x, y, z, col, i, halo=0.0):
    """Punto de luz: va al mapa horneado (charcos de luz y reflejos) y, si lleva halo, un resplandor."""
    EMI.append((x, y, z, *col, i))
    if halo: INST[sec(x, z)]['halo'].append([round(q, 3) for q in (x, y, z, 0, halo, *col)])
CAL = (1.0, .68, .40)
INST = collections.defaultdict(lambda: collections.defaultdict(list)); ROM = collections.defaultdict(list); tiendas = []; frentes = []
CAJAS = {'mesa': (.6,.74,.6), 'banco': (1.9,.47,.5), 'papelera': (.4,.86,.4), 'buzon': (.46,1.3,.46), 'quiosco': (2.7,2.46,1.9), 'contenedor': (1.5,1.45,1.0), 'jardinera': (1.5,.54,.5), 'puesto': (2.8,.88,1.3), 'flores': (1.8,.6,.9), 'fruta': (1.8,.75,.9), 'fuente': (2.4,.62,2.4), 'platano': (.36,3.4,.36), 'naranjo': (.9,.62,.9), 'palmera': (.36,7.4,.36), 'aparcabici': (1.9,.8,.75), 'armario': (.52,1.12,.43), 'cubo': (.6,.9,.56), 'pizarra': (.6,.98,.4)}
def pon(nom, x, z, n, y=None, e=1.0, col=(1,1,1), capa='ambiente'):
    """Pieza repetida del mobiliario (props.py): su cara mira hacia n."""
    y = float(suelo(x, z)) if y is None else y; yaw = math.atan2(n[0], n[1]); s_ = sec(x, z); INST[s_][nom].append([round(q, 3) for q in (x, y, z, yaw, e, *col)])
    if nom in CAJAS: t = CAJAS[nom]; COL[s_]['cajas'].append([capa]+[round(q, 3) for q in (x, y+t[1]*e/2, z, t[0]*e, t[1]*e, t[2]*e, yaw)])
    est['mobiliario: '+nom] += 1
def rompe(x, y, z, t, clase, giro): ROM[sec(x, z)].append([round(q, 3) for q in (x, y, z, *t)]+[clase, round(giro, 3)])
est = collections.Counter()
CU = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
CI = [(0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),(3,6,2),(3,7,6),(0,4,7),(0,7,3),(1,2,6),(1,6,5)]
def caja(capa, niv, mat, c, t, u, col=(1,1,1), choca=False, ver=True, n=None):
    """Caja: centro, tamaño (a lo largo de u, alto, a lo ancho), u = dirección horizontal unitaria."""
    ux, uz = u; s = sec(c[0], c[2]); hx, hy, hz = t[0]/2, t[1]/2, t[2]/2
    if ver:
        vs = [(c[0]+a*hx*ux-d*hz*uz, c[1]+b*hy, c[2]+a*hx*uz+d*hz*ux) for a, b, d in CU]
        ci = CI
        if n is not None:      # pegada a la pared: la cara de atrás no se ve; un panel fino solo enseña el frente
            f = 1 if -uz*n[0]+ux*n[1] > 0 else -1; fr = [t_ for t_ in CI if all(CU[i][2] == f for i in t_)]
            ci = fr if t[2] <= .085 else [t_ for t_ in CI if not all(CU[i][2] == -f for i in t_)]
        elif niv == 'fino': ci = [t_ for t_ in CI if len({CU[i][1] for i in t_}) > 1]
        add((s, capa, niv, mat), vs, ci, col)
    if choca: COL[s]['cajas'].append([capa]+[round(q, 3) for q in (*c, *t, math.atan2(-uz, ux))])
caja0 = caja
def prisma(capa, niv, mat, c, r0, r1, h, n=6, col=(1,1,1), choca=False):
    s = sec(c[0], c[2]); vs = []
    for i in range(n):
        a = 2*math.pi*(i+.5)/n
        vs += [(c[0]+r0*math.cos(a), c[1], c[2]+r0*math.sin(a)), (c[0]+r1*math.cos(a), c[1]+h, c[2]+r1*math.sin(a))]
    tr = []
    for i in range(n):
        a, b = 2*i, 2*((i+1)%n); tr += [(a, a+1, b), (b, a+1, b+1)]
    vs.append((c[0], c[1]+h, c[2])); tr += [(2*i+1, 2*n, 2*((i+1)%n)+1) for i in range(n)]
    add((s, capa, niv, mat), vs, tr, col)
    if choca:
        r = max(r0, r1)*.9; COL[s]['cajas'].append([capa]+[round(q, 3) for q in (c[0], c[1]+h/2, c[2], r*1.8, h, r*1.8, 0)])
def cable(capa, a, b, y, mat='hierro', r=.03, choca=True):
    L = math.hypot(b[0]-a[0], b[1]-a[1])
    # se parte por sectores cortos para que cada tramo viva en el suyo
    caja(capa, 'detalle', mat, ((a[0]+b[0])/2, y, (a[1]+b[1])/2), (L, 2*r, 2*r), ((b[0]-a[0])/L, (b[1]-a[1])/L), choca=choca)
def tria(p):
    rs = [np.array(r.coords)[:-1] for r in [p.exterior, *p.interiors]]; v = np.vstack(rs)
    i = earcut.triangulate_float64(v, np.cumsum([len(r) for r in rs]).astype(np.uint32)).reshape(-1, 3)
    out = []
    for a, b, c in i:
        cr = (v[b][0]-v[a][0])*(v[c][1]-v[a][1])-(v[b][1]-v[a][1])*(v[c][0]-v[a][0])
        if abs(cr) > 1e-4: out.append((a, b, c) if cr < 0 else (a, c, b))   # mirando hacia +y (x,z)
    return v, out
def convexos(p):
    v, tr = tria(p); P = [list(t) for t in tr]; ca = True
    def conv(q):
        n = len(q); return all((v[q[(i+1)%n]][0]-v[q[i]][0])*(v[q[(i+2)%n]][1]-v[q[(i+1)%n]][1])-(v[q[(i+1)%n]][1]-v[q[i]][1])*(v[q[(i+2)%n]][0]-v[q[(i+1)%n]][0]) <= 1e-6 for i in range(n))
    while ca:
        ca = False; ed = {}
        for k, q in enumerate(P):
            for i in range(len(q)): ed[(q[i], q[(i+1)%len(q)])] = k
        for (a, b), k in ed.items():
            m = ed.get((b, a))
            if m is None or m == k: continue
            q, r = P[k], P[m]; i = q.index(a); j = r.index(b)
            u = q[i+1:]+q[:i+1]; w = r[j+1:]+r[:j+1]; n = u+w[1:-1]     # u: b..a, w: a..b
            if len(set(n)) == len(n) and conv(n):
                P[k] = n; P.pop(m); ca = True; break
    return [[v[i] for i in q] for q in P]
def choque(capa, pts):
    c = np.mean(pts, axis=0); COL[sec(c[0], c[2])]['convexos'].append([capa]+[round(float(q), 3) for p in pts for q in p])
TONOS = [(.95,.80,.58),(.88,.66,.48),(.90,.84,.70),(.80,.62,.46),(.93,.88,.78),(.78,.70,.58),(.92,.74,.56),(.70,.72,.64),(.86,.76,.66)]
PERS = [(.16,.30,.20),(.30,.17,.09),(.20,.26,.24),(.36,.24,.12)]
# --- tejados inclinados
def tejado(v, y):
    p, rh, rs = v[0], v[3], v[4]; mat = 'piedra' if v[10] and rs == 'pyramidal' else 'teja'
    r = p.minimum_rotated_rectangle; q = np.array(r.exterior.coords)[:4]
    l0, l1 = np.linalg.norm(q[1]-q[0]), np.linalg.norm(q[2]-q[1])
    if l0 < l1: q = np.roll(q, -1, axis=0); l0, l1 = l1, l0
    c = q.mean(0); u = (q[1]-q[0])/l0; w = np.array([-u[1], u[0]]); hl, hw = l0/2, l1/2; F = 60
    seg = lambda a, b: LineString([a-(b-a)*0, b])
    if rs == 'gabled':
        cor = [LineString([c-u*F, c+u*F])]; f = lambda P: rh*(1-np.abs((P-c)@w)/hw)
    elif rs == 'hipped':
        cor = [LineString([c-u*F, c+u*F])]+[LineString([k, k+(s*u+t*w)*F]) for k, s, t in ((c-u*hl-w*hw,1,1),(c-u*hl+w*hw,1,-1),(c+u*hl-w*hw,-1,1),(c+u*hl+w*hw,-1,-1))]
        f = lambda P: rh*np.clip(np.minimum(1-np.abs((P-c)@w)/hw, (hl-np.abs((P-c)@u))/hw), 0, 1)
    else:   # pyramidal, dome y otros: abanico al centro
        ce = np.array(p.centroid.coords[0]); ring = np.array(p.exterior.coords)[:-1]; cap = [1.0, 0.0] if rs != 'dome' else [math.cos(a) for a in np.linspace(0, math.pi/2, 6)]
        hs = [0, rh] if rs != 'dome' else [rh*math.sin(a) for a in np.linspace(0, math.pi/2, 6)]
        s = sec(*ce); ccw = Polygon(ring).exterior.is_ccw; n = len(ring)
        for k in range(len(cap)-1):
            A_, B_ = ce+(ring-ce)*cap[k], ce+(ring-ce)*cap[k+1]
            vs = [(a[0], y+hs[k], a[1]) for a in A_]+[(b[0], y+hs[k+1], b[1]) for b in B_]; tr = []
            for i in range(n):
                j = (i+1)%n; t1 = [(i, n+i, j), (j, n+i, n+j)]; tr += t1 if not ccw else [(a, c_, b) for a, b, c_ in t1]
            # orientación por comprobación directa (hacia fuera)
            a, b, c_ = [np.array(vs[q_]) for q_ in tr[0]]; nn = np.cross(b-a, c_-a)
            if nn @ (a-np.array([ce[0], y, ce[1]])) < 0: tr = [(a, c2, b) for a, b, c2 in tr]
            add((s, 'real', 'base', mat), vs, tr, (1,1,1))
        for q_ in convexos(p): choque('real', [(a[0], y-.3, a[1]) for a in q_]+[((ce+(a-ce)*.02)[0], y+rh, (ce+(a-ce)*.02)[1]) for a in q_])
        return lambda P: np.zeros(len(P))
    ps = [p]
    for L in cor:
        n = []
        for k in ps:
            try: n += piezas(split(k, L), .01)
            except Exception: n.append(k)
        ps = n
    for k in ps:
        vv, tr = tria(k); h = f(vv); s = sec(*c)
        add((s, 'real', 'base', mat), [(a[0], y+max(b, 0), a[1]) for a, b in zip(vv, h)], tr, (1,1,1))
        for t in tr:
            m = vv[list(t)]; hh = np.maximum(h[list(t)], 0)
            choque('real', [(a[0], y-.3, a[1]) for a in m]+[(a[0], y+b, a[1]) for a, b in zip(m, hh)])
    return f
# --- muros
def anillos(p):
    p = shapely.geometry.polygon.orient(p, 1.0)     # exterior antihorario en (x,z): fuera = (dz,-dx)
    for r in [p.exterior, *p.interiors]: yield np.array(r.coords)
apoyos = []; bordes = []; YB = None
def pared(capa, mat, a, b, y0, y1a, y1b, n, col):
    if YB is not None: col = (*col[:3], (YB+12)/24)      # cota de la planta baja: el sombreador oscurece bajo cada cornisa
    """Paño vertical que mira hacia n."""
    s = sec((a[0]+b[0])/2, (a[1]+b[1])/2); vs = [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1b, b[1]), (a[0], y1a, a[1])]
    nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)]
    add((s, capa, 'base', mat), vs, t, col)
def arco(u, m, y, w, h, n, mat, sal, col, niv='detalle'):
    """Ventana ojival en relieve: hueco oscuro y dos dovelas."""
    c = (m[0]+n[0]*.02, m[1]+n[1]*.02)
    caja('estimado', niv, 'vitral', (c[0], y+h*.38, c[1]), (w, h*.76, .06), u, (random.random(), random.random(), 1), n=n)
    for s in (-1, 1):
        caja('estimado', niv, mat, (c[0]+u[0]*s*(w/2+.08), y+h*.38, c[1]+u[1]*s*(w/2+.08)), (.16, h*.76, sal), u, col, n=n)
        p = [(s*w/2, h*.76), (s*(w/2+.16), h*.76), (0, h+.16), (0, h)]; sc_ = sec(*c); o = sal/2
        vs = [(m[0]+u[0]*a+n[0]*o, y+b, m[1]+u[1]*a+n[1]*o) for a, b in p]; t = [(0,1,2),(0,2,3)]
        nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0]))
        if nn[0]*n[0]+nn[2]*n[1] < 0: t = [(a_, c_, b_) for a_, b_, c_ in t]
        add((sc_, 'estimado', niv, mat), vs, t, col)
        vs = [(m[0]+u[0]*a+n[0]*.05, y+b, m[1]+u[1]*a+n[1]*.05) for a, b in ((-w/2, h*.76), (w/2, h*.76), (0, h))]
    nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0]))
    add((sec(*c), 'estimado', niv, 'vitral'), vs, [(0,1,2)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1)], (1,1,1))
def lib_ropa(v): return not v[9]
def fachada(v, a, b, u, n, L, y0, yb, top, col, mat, libre):
    """Elementos agarrables de la fachada entre yb (primer punto visible) y top."""
    y = v[8]; m = lambda s, d=0.0: (a[0]+u[0]*s+n[0]*d, a[1]+u[1]*s+n[1]*d)
    caja = lambda *a_, **k_: caja0(*a_, n=n if a_[1] != 'fino' else None, **k_)
    monu, cate = v[9], v[10]; k0 = max(1, math.ceil((yb-y+.3)/PLANTA)); ks = [k for k in range(k0, 40) if y+k*PLANTA < top-.8]
    H = top-yb
    for k in ks:   # imposta corrida en cada planta
        c = m(L/2, .11); caja('estimado', 'detalle', 'piedra', (c[0], y+k*PLANTA-.07, c[1]), (L, .14, .24), u, col if not monu else (1,1,1), True); est['impostas'] += 1
    c = m(L/2, .15); caja('estimado', 'detalle', 'piedra', (c[0], top-.11, c[1]), (L+.1, .22, .34), u, (1,1,1), True)
    if monu:
        nb = int(L//5.2)
        if cate and H > 7:
            for i in range(nb+1):
                s = L*(i+.0)/max(nb, 1) if nb else L/2; s = min(max(s, .5), L-.5); c = m(s, .28); hh = H*.86
                caja('estimado', 'detalle', 'piedra', (c[0], yb+hh/2, c[1]), (.8, hh, .56), u, (1,1,1), True); est['contrafuertes'] += 1
                prisma('estimado', 'detalle', 'piedra', (c[0], yb+hh, c[1]), .42, .02, 1.9, 4)
        nv = int(L//2.6)
        for i in range(nv):
            s = L*(i+.5)/nv
            for k in ([0] if yb-y < .8 else [])+ks[::1]:
                if y+k*PLANTA+2.6 > top: continue
                arco(u, m(s), y+k*PLANTA+.7, .8, 1.75, n, 'piedra', .2, (1,1,1)); est['ventanas ojivales'] += 1
                if k: c = m(s, .13); caja('estimado', 'detalle', 'piedra', (c[0], y+k*PLANTA+.62, c[1]), (1.3, .12, .28), u, (1,1,1), True)
        return
    nv = max(1, int(L//2.7)); per = PERS[v[7]%4]
    if L > 3:       # bajantes y cables que cruzan la fachada
        c = m(.18, .07); caja('estimado', 'detalle', 'hierro', (c[0], (yb+top)/2, c[1]), (.10, top-yb, .10), u, (1,.8,.6))
        for k in ks[:4]: c = m(L/2, .03); caja('estimado', 'fino', 'hierro', (c[0], y+k*PLANTA-.22-.05*(k%2), c[1]), (L, .025, .03), u)
    for i in range(nv):
        s = L*(i+.5)/nv
        for k in ks:
            yk = y+k*PLANTA
            if yk+2.7 > top: continue
            bal = (i+k+v[7]) % 3 != 0 and libre > 2.6 and L > 2.6
            if bal:
                d = .62 if libre > 4 else .42; c = m(s, d/2); caja('estimado', 'detalle', 'piedra', (c[0], yk+.02, c[1]), (1.7, .13, d), u, (1,1,1), True); est['balcones'] += 1
                c = m(s, d-.03); caja('estimado', 'detalle', 'hierro', (c[0], yk+1.02, c[1]), (1.7, .05, .09), u); caja('estimado', 'detalle', 'hierro', (c[0], yk+.58, c[1]), (1.7, .95, .05), u, choca=True, ver=False)
                for q in np.linspace(-.8, .8, 9): caja('estimado', 'fino', 'hierro', (c[0]+u[0]*q, yk+.55, c[1]+u[1]*q), (.025, .9, .025), u)
                for q in (-.83, .83): c2 = m(s+q, d/2); caja('estimado', 'detalle', 'hierro', (c2[0], yk+.55, c2[1]), (.03, .95, d), u, choca=True, ver=False); caja('estimado', 'detalle', 'hierro', (c2[0], yk+1.02, c2[1]), (.04, .05, d), u)
                yv, hv = yk+.1, 2.2
            else:
                yv, hv = yk+.95, 1.35; c = m(s, .13); caja('estimado', 'detalle', 'piedra', (c[0], yv-.06, c[1]), (1.25, .12, .28), u, (1,1,1), True); est['ventanas'] += 1
            c = m(s, .03); cuadro('estimado', 'detalleuv', 'ventana', (c[0], yv+hv/2, c[1]), .86, hv, u, n, (random.random(), random.random(), hv/2.2))
            q0 = random.random()
            if not bal and q0 < .22: c = m(s+.1, .0); pon('clima', c[0], c[1], n, yv-1.02, .8)
            c = m(s, .07); caja('estimado', 'detalle', 'piedra', (c[0], yv+hv+.16, c[1]), (1.3, .10, .18), u)
            if bal and q0 < .55: c = m(s, d-.02); pon('colgante', c[0], c[1], n, yk+.75, 1, random.choice([(.9,.2,.3),(.95,.5,.75),(.98,.8,.3),(.9,.9,.95)]))
            if bal and .35 < q0 < .7:
                for g_ in (-.55, .5): c = m(s+g_, d*.55); pon('maceta', c[0], c[1], n, yk+.08, 1, random.choice([(.9,.2,.2),(.95,.7,.2),(.85,.4,.8)]))
            if bal and q0 > .82 and lib_ropa(v): c = m(s, d+.06); pon('ropa', c[0], c[1], n, yk+.98)
            for q in (-.62, .62): c2 = m(s+q, .04); caja('estimado', 'detalle', 'pintada', (c2[0], yv+hv/2, c2[1]), (.42, hv, .07), u, per)
            c = m(s, .05); caja('estimado', 'fino', 'piedra', (c[0], yv+hv+.07, c[1]), (1.1, .14, .12), u)
        if yb-y < .8 and top-y > 3:    # planta baja: tienda con escaparate, rótulo y toldo, o portal
            w = min(L/nv-.5, 3.2); ti = (v[7]*3+i*5) % 16; ce = lambda o: m(s, o)
            if w > 1.7 and libre > 3 and random.random() < .13:      # cerrada: persianas pintadas
                np_ = max(1, int(w//1.08)); [pon('persiana', *ce2, n, y0) for q in range(np_) for ce2 in [m(s+(q-(np_-1)/2)*1.08, .02)]]; c = m(s, .06); caja('estimado', 'detalle', 'piedra', (c[0], y0+2.6, c[1]), (w+.2, .3, .24), u, (1,1,1), True); est['tiendas cerradas'] += 1
            elif w > 1.7 and (i+v[7]) % 3 != 2 and libre > 3:
                c = ce(.03); cuadro('estimado', 'detalleuv', 'aparador', (c[0], y0+1.28, c[1]), w, 2.3, u, n, (random.random(), random.random(), w/3.2)); c = ce(.06)
                for q in (-w/2, w/2): c2 = m(s+q, .06); caja('estimado', 'detalle', 'pintada', (c2[0], y0+1.35, c2[1]), (.14, 2.7, .14), u, per)
                caja('estimado', 'detalle', 'pintada', (c[0], y0+.12, c[1]), (w, .24, .16), u, per); c = ce(.09); caja('estimado', 'detalle', 'pintada', (c[0], y0+2.74, c[1]), (w+.14, .56, .18), u, per, True)
                c = ce(.19); cuadro('estimado', 'detalleuv', 'rotulo', (c[0], y0+2.74, c[1]), min(w, 2.2), min(w, 2.2)/4, u, n, (1,1,1), ((ti%2)*.5, (ti//2)*.125, (ti%2)*.5+.5, (ti//2)*.125+.125)); est['tiendas'] += 1; neo = (i*7+v[7]) % 5; cl = (1.0, .74, .45)
                for q in np.linspace(-w*.38, w*.38, 4): c2 = m(s+q, .25); emite(c2[0], y0+1.5, c2[1], cl, .30)
                NC = [(1,.16,.2),(.2,.8,1),(1,.7,.2),(1,.2,.7),(.3,1,.6),(1,.42,.12),(.5,.35,1),(1,.8,.5)]
                if ti == 1 or neo in (0, 1, 3):
                    nx = (i*3+v[7]) % 8; al, an, yy, uvn = (1.0, 1.0, y0+3.9, (0, .875, .125, 1)) if ti == 1 else (3.0, .75, y0+5.3, (nx/8, 0, nx/8+.125, .5)); cn = (.25,1,.45) if ti == 1 else NC[nx]; q_ = m(s+w/2+.15, .55 if ti != 1 else .7)
                    for sg in (-1, 1): cuadro('estimado', 'detalleuv', 'neon', (q_[0]+u[0]*sg*.09, yy, q_[1]+u[1]*sg*.09), an, al, n, (u[0]*sg, u[1]*sg), (random.random(), 1, 1), uvn)
                    caja0('estimado', 'detalle', 'hierro', (q_[0], yy, q_[1]), (.15, al+.06, an+.06), u); caja0('estimado', 'detalle', 'hierro', (m(s+w/2+.15, .12)[0], yy+al*.3, m(s+w/2+.15, .12)[1]), (.05, .05, .3), u); emite(q_[0], yy, q_[1], cn, 1.5 if ti != 1 else .9, 2.6 if ti != 1 else 1.6); est['neones'] += 1
                elif neo == 2 and w > 2: nx = (i+v[7]) % 4; c = m(s, .24); cuadro('estimado', 'detalleuv', 'neon', (c[0], y0+3.42, c[1]), 2.6, .97, u, n, (random.random(), 1, 1), ((nx%2)*.5, .5+(nx//2)*.1875, (nx%2)*.5+.5, .5+(nx//2)*.1875+.1875)); emite(c[0]+n[0]*.3, y0+3.4, c[1]+n[1]*.3, [(1,.25,.32),(1,.68,.2),(.25,.8,1),(1,.2,.5)][nx], 1.2, 2.2); est['neones'] += 1
                tiendas.append((ce(0), n, ti, libre, w, u))
                if (i+v[7]) % 2 == 0 and libre > 4: tc = FIESTA[(v[7]+i) % 5]; c = ce(.2); cuadro('estimado', 'detalleuv', 'toldo', (c[0], y0+2.32, c[1]), w+.2, .42, u, n, tc, (0, 0, w/.36, 1), 1.15); c = m(s, 1.35); cuadro('estimado', 'detalleuv', 'toldo', (c[0], y0+2.02, c[1]), w+.2, .2, u, n, tc, (0, 0, w/.36, .2)); c = m(s, .75); caja('estimado', 'detalle', 'hierro', (c[0], y0+2.28, c[1]), (w+.2, .06, 1.1), u, choca=True, ver=False); est['toldos'] += 1
            else:
                if L > 5 and random.random() < .5: gx = random.randrange(6); c = m(min(s+1.9, L-1.2), .03); cuadro('estimado', 'detalleuv', 'pintadas', (c[0], y0+1.35, c[1]), 2.3, 1.15, u, n, (1,1,1), ((gx%3)/3, (gx//3)*.45+.05, (gx%3)/3+1/3, (gx//3)*.45+.45)); est['pintadas'] += 1
                w = 1.25; c = ce(.03); caja('estimado', 'detalle', 'madera_v', (c[0], y0+1.2, c[1]), (w, 2.4, .08), u, per); c = ce(.07); caja('estimado', 'detalle', 'piedra', (c[0], y0+2.5, c[1]), (w+.4, .22, .2), u, (1,1,1), True)
                for q in (-w/2-.1, w/2+.1): c2 = m(s+q, .05); caja('estimado', 'detalle', 'piedra', (c2[0], y0+1.2, c2[1]), (.2, 2.4, .14), u)
                for q in (-.28, .28): c2 = m(s+q, .08); caja('estimado', 'fino', 'pintada', (c2[0], y0+1.5, c2[1]), (.4, 1.1, .05), u, tuple(k*1.5 for k in per))
ABE = []; AGU = []
def hueco(v):
    """Edificio por el que se pasa por dentro: plantas huecas, forjados con agujero y cajón para subir, cristales que se rompen."""
    p, y, h = v[0], v[8], v[2]; K = int(round(h/PLANTA)); top = y+h; col = TONOS[v[6]%len(TONOS) if v[6] >= 0 else v[7]%len(TONOS)]; c0 = np.array(p.exterior.coords); gmin = float(suelo(c0[:,0], c0[:,1]).min())-.6; per = PERS[v[7]%4]
    q = np.array(p.minimum_rotated_rectangle.exterior.coords); d = q[1]-q[0]; d /= np.linalg.norm(d); w = np.array([-d[1], d[0]]); g = p.buffer(-1.9) if not p.buffer(-1.9).is_empty else p; ax = np.array(g.minimum_rotated_rectangle.exterior.coords); lar = max((ax[1]-ax[0], ax[2]-ax[1]), key=np.linalg.norm); ce = np.array(g.representative_point().coords[0]); cand = [ce]
    for f in (-.35, .35): z_ = ce+lar*f; cand += [z_] if g.contains(Point(z_)) else []
    ag = [cand[-1], cand[-2] if len(cand) > 1 else cand[0]]; cuad = lambda c, r: Polygon([c+d*r+w*r, c-d*r+w*r, c-d*r-w*r, c+d*r-w*r])
    def forjado(pp, y0, y1, arriba, abajo):
        for pz in piezas(pp, .2):
            for q_ in convexos(pz): choque('interior', [(a[0], yy, a[1]) for a in q_ for yy in (y0, y1)])
            vv, tr = tria(pz); s_ = sec(*vv.mean(0))
            if arriba: add((s_, 'real' if arriba == 'azotea' else 'interior', 'base', arriba), [(a[0], y1, a[1]) for a in vv], tr, (1,1,1))
            if abajo: add((s_, 'interior', 'base', 'interior'), [(a[0], y0, a[1]) for a in vv], [(a, c_, b) for a, b, c_ in tr], (.93,.91,.86))
    forjado(p, gmin, y+.02, 'hidraulic', None)
    for k in range(1, K+1):
        c = ag[k%2]; forjado(p.difference(cuad(c, 1.25)), y+k*PLANTA-.26, y+k*PLANTA, 'azotea' if k == K else 'hidraulic', True); s1 = c-d*.55
        caja('interior', 'detalle', 'madera_v', (s1[0], y+(k-1)*PLANTA+.6, s1[1]), (1.15, 1.2, 1.5), d, (1,.85,.6), True)
        for a_, b_ in ((d, w), (w, d)):      # canto del agujero
            for sg in (-1, 1): e_ = c+a_*sg*1.25; caja('interior', 'detalle', 'piedra', (e_[0], y+k*PLANTA-.12, e_[1]), (2.6, .30, .10), b_)
        AGU.append([c[0], y+(k-1)*PLANTA, c[1], d[0], d[1], y+k*PLANTA])
        if k == K: rompe(c[0], top+.02, c[1], (2.4, .05, 2.4), 'cristal', math.atan2(-d[1], d[0]))      # claraboya
    v.append([ag[K%2]]); n0 = len(ABE)
    for r_ in anillos(p):
        for a, b in zip(r_[:-1], r_[1:]):
            L = math.dist(a, b)
            if L < .05: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); N = max(1, int(L/.5)); P = a+np.outer((np.arange(N)+.5)/N, b-a); nb = np.maximum(tope(P+n*.13), tope(P+n*1.1)); lib = 9.0
            for dd in (2, 3, 4, 6):
                if tope(((a+b)/2+n*dd)[None])[0] > y+3: lib = dd-.5; break
            gy = float(suelo(*((a+b)/2))); nv = int(L//3.0) if L >= 2.4 else 0; nv = max(nv, 1) if L >= 2.4 else 0; an = 1.5
            for k in range(K):
                yk = y+k*PLANTA; blo = lambda s0, s1: nb[min(int(s0/L*N), N-1):max(int(s1/L*N), int(s0/L*N)+1)].max() > yk+.3
                ab = [L*(i+.5)/nv for i in range(nv) if lib > 2 and not blo(L*(i+.5)/nv-.8, L*(i+.5)/nv+.8) and (k > 0 or abs(float(suelo(*(a+u*L*(i+.5)/nv+n*.4)))-y) < .42)]; x_ = 0.0
                def muro(s0, s1, y0, y1):
                    if s1-s0 < .03: return
                    c = a+u*(s0+s1)/2-n*.1; caja('real', 'base', 'revoco', (c[0], (y0+y1)/2, c[1]), (s1-s0, y1-y0, .2), u, (*col, (y+12)/24), True); c = a+u*(s0+s1)/2-n*.215; cuadro('interior', 'base', 'interior', (c[0], (y0+y1)/2, c[1]), s1-s0, y1-y0, u, -n, (*[(.86,.80,.68),(.62,.72,.70),(.84,.66,.56),(.75,.74,.62)][(v[7]+k)%4], (y+12)/24))
                for s_ in ab:
                    muro(x_, s_-an/2, yk if k else gmin, yk+PLANTA); muro(s_-an/2, s_+an/2, yk+2.42, yk+PLANTA); x_ = s_+an/2
                    if k == 0: muro(s_-an/2, s_+an/2, gmin, y+.02)
                    c = a+u*s_-n*.08; gi = math.atan2(-n[1], n[0]); rompe(c[0], yk+.02, c[1], (.05, 2.4, an), 'cristal', gi); ABE.append([c[0], yk+.02, c[1], n[0], n[1], k]); est['cristales que se rompen'] += 1
                    for q_ in (-an/2, an/2): c2 = a+u*(s_+q_)+n*.03; caja('interior', 'detalle', 'pintada', (c2[0], yk+1.2, c2[1]), (.1, 2.45, .1), u, (.85,.55,.12))
                    c2 = a+u*s_+n*.04; caja('interior', 'detalle', 'pintada', (c2[0], yk+2.46, c2[1]), (an+.2, .1, .14), u, (.85,.55,.12))
                    if k: c = a+u*s_+n*.4; caja('estimado', 'detalle', 'piedra', (c[0], yk-.06, c[1]), (an+.5, .14, .8), u, (1,1,1), True)
                muro(x_, L, yk if k else gmin, yk+PLANTA)
                if k and L > 1.6 and not blo(0, L): c = a+u*L/2+n*.1; caja('estimado', 'detalle', 'piedra', (c[0], yk-.07, c[1]), (L, .14, .22), u, col, True)
            if L > .8 and nb.max() < top-1.2:
                c = a+u*L/2-n*.12; caja('estimado', 'detalle', 'revoco', (c[0], top+.42, c[1]), (L, .84, .22), u, col, True); caja('estimado', 'detalle', 'piedra', (c[0], top+.88, c[1]), (L+.04, .08, .32), u, (1,1,1), True)
                if L >= 3.4: bordes.append((a, b, u, n, L, top))
            if nv and nb.max() < y+1 and lib > 4: frentes.append((a, b, u, n, L, gy, lib))
    # muebles: algo que saltar y algo que romper
    for k in range(K):
        g = p.buffer(-1.7).difference(unary_union([cuad(c, 1.7) for c in ag])); x0, z0, x1, z1 = g.bounds if not g.is_empty else (0, 0, 0, 0); pu = []
        for _ in range(40):
            q_ = np.array([random.uniform(x0, x1), random.uniform(z0, z1)])
            if len(pu) >= 5 or g.is_empty: break
            if not g.contains(Point(q_)) or any(math.dist(q_, o) < 2.5 for o in pu) or any(math.hypot(q_[0]-o[0], q_[1]-o[2]) < 2.7 for o in ABE[n0:] if o[5] == k): continue
            i = len(pu); pu.append(q_); yk = y+k*PLANTA+.02
            if i == 0: caja('interior', 'detalle', 'madera_v', (q_[0], yk+.5, q_[1]), (2.2, 1.0, .6), d, (.8,.6,.45), True); [rompe(q_[0]+d[0]*o, yk+1.0, q_[1]+d[1]*o, (.09, .3, .09), 'botella', 0) for o in (-.8,-.4,0,.5,.9)]
            elif i in (1, 3): pon('mesa', q_[0], q_[1], w, yk, capa='interior'); [pon('silla', q_[0]+w[0]*o, q_[1]+w[1]*o, w*np.sign(o), yk) for o in (-.62, .62)]
            else: rompe(q_[0], yk, q_[1], (.62, .5, .5), 'carton', .3); rompe(q_[0]+.05, yk+.5, q_[1], (.48, .4, .42), 'carton', .9); rompe(q_[0]+d[0]*.7, yk, q_[1]+d[1]*.7, (.55, .45, .5), 'carton', 1.2)
    est['edificios con interior'] += 1; est['plantas interiores'] += K
def abribles():
    out = []; c_ = []
    for v in base0:
        p, h = v[0], v[2]; q = v[0].buffer(-1.9)
        if v[9] or v[3] > 0 or not 9 < h < 23 or not 42 < p.area < 520 or p.area/p.convex_hull.area < .76 or q.is_empty or q.geom_type != 'Polygon' or not zona.buffer(-4).contains(p): continue
        nor = []
        for a, b in zip(*(lambda c: (c[:-1], c[1:]))(next(anillos(p)))):
            L = math.dist(a, b)
            if L < 3.6: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); m_ = (a+b)/2
            if tope(np.array([m_+n*k for k in (.2, 1.2, 3, 5)])).max() < v[8]+1: nor.append(n)
        if not nor: continue
        paso = max((-(a@b) for a in nor for b in nor), default=-1); c_.append((paso+.3*min(len(nor), 3)+p.area/900, v))
    for f, v in sorted(c_, key=lambda t: -t[0]):
        if len(out) < 34 and all(v[0].distance(o[0]) > 4 for o in out): out.append(v)
    return out
AB = abribles(); ABI = {id(v) for v in AB}; print('edificios por dentro', len(AB))
FIESTA = [(.85,.16,.12),(.95,.72,.12),(.12,.42,.62),(.20,.55,.28),(.92,.45,.12)]
for v in base0+alto_v:
    if id(v) in ABI: hueco(v); continue
    p, b0, h, rh, rs = v[:5]; y = v[8]; top = y+h; alto = b0 > .5; YB = y
    monu = v[9]; mat = 'mamposteria' if monu and not v[10] else 'piedra' if monu else 'esgrafiat' if (v[6]*7+3) % 5 == 0 else 'revoco'
    col = (1,.97,.9) if monu else TONOS[v[6]%len(TONOS) if v[6] >= 0 else v[7]%len(TONOS)]
    f = None
    if rh > 0: f = tejado(v, top)
    else:
        vv, tr = tria(p); s = sec(*np.mean(vv, axis=0))
        for t in tr:      # la azotea se reparte por sectores con el centro de cada triángulo
            m_ = vv[list(t)].mean(0); add((sec(*m_), 'real', 'base', 'losa' if monu else 'azotea'), [(vv[i][0], top, vv[i][1]) for i in t], [(0,1,2)], (1,1,1))
    c0 = np.array(p.exterior.coords); gmin = float(suelo(c0[:,0], c0[:,1]).min())-.6
    yb0 = y+b0 if alto else min(gmin, y-.6)
    for q in convexos(p): choque('real', [(a[0], yy, a[1]) for a in q for yy in (yb0, top)])
    if alto:
        vv, tr = tria(p); s = sec(*np.mean(vv, axis=0)); add((s, 'real', 'base', mat), [(a[0], yb0, a[1]) for a in vv], [(a, c, b) for a, b, c in tr], col)
    for r in anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            L = math.hypot(*(b-a))
            if L < .05: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); N = max(1, int(L/.5)); ts = (np.arange(N)+.5)/N; P = a+np.outer(ts, b-a)
            nb = tope(P+n*.13) if not alto else np.full(N, -99.0); nb[nb >= top-.02] = 1e6
            i = 0
            while i < N:
                j = i
                while j+1 < N and abs(nb[j+1]-nb[i]) < .02: j += 1
                A_, B_ = a+(b-a)*i/N, a+(b-a)*(j+1)/N; l = L*(j+1-i)/N; lo = nb[i]; i = j+1
                if lo > 1e5: continue
                yb = max(yb0, lo)
                ya, yc = (top+float(max(q, 0)) for q in f(np.array([A_, B_]))) if f else (top, top)
                if f and rs == 'gabled':
                    M = (A_+B_)/2; ym = top+float(max(f(np.array([M]))[0], 0)); pared('real', mat, A_, M, yb, ya, ym, n, col); pared('real', mat, M, B_, yb, ym, yc, n, col)
                else: pared('real', mat, A_, B_, yb, ya, yc, n, col)
                if l < 1.0 or top-yb < 1.0: continue
                Q = A_+np.outer((np.arange(3)+.5)/3, B_-A_); cerca = tope(Q+n*1.1).max(); gy = float(suelo(*(A_+B_)/2))
                yv = max(yb, cerca, y+b0 if alto else gy)
                if not alto and Point(*((A_+B_)/2+n*.5)).distance(altos) < .3 and altos.area: yv = max(yv, y+PLANTA*3+.3)
                if l >= 1.6 and top-yv > 2.2:
                    lib = 9.0
                    for d in (2, 3, 4, 6):
                        if tope(((A_+B_)/2+n*d)[None])[0] > yv+2: lib = d-.5; break
                    fachada(v, A_, B_, u, n, l, gy, yv, top, col, mat, lib)
                    if yv-gy < .8 and lib > 4: frentes.append((A_, B_, u, n, l, gy, lib))
                if rh == 0 and top-max(yb, cerca if cerca < top-.02 else yb) > 1.2 and l > .8:
                    c = (A_+B_)/2-n*.12; caja('estimado', 'detalle', 'piedra' if monu else 'revoco', (c[0], top+.42, c[1]), (l, .84, .22), u, col, True); caja('estimado', 'detalle', 'piedra', (c[0], top+.88, c[1]), (l+.04, .08, .32), u, (1,1,1), True); est['metros de pretil'] += int(l)
                    if top-yb > 5: bordes.append((A_, B_, u, n, l, top))
                if v[10] and h > 14 and l > 2 and rh == 0:
                    c = A_-n*.3; prisma('estimado', 'detalle', 'piedra', (c[0], top, c[1]), .34, .30, 1.6, 4, choca=True); prisma('estimado', 'detalle', 'piedra', (c[0], top+1.6, c[1]), .42, .02, 2.4, 4)
# --- trastos de azotea
for v in base0:
    if v[3] > 0 or v[9] or v[2] < 5: continue
    evita = v[12][0] if len(v) > 12 else None
    top = v[8]+v[2]; g = v[0].buffer(-1.6)
    if g.is_empty: continue
    libres = []
    def sitio(r):
        x0, z0, x1, z1 = g.bounds
        for _ in range(30):
            q = (random.uniform(x0, x1), random.uniform(z0, z1))
            if g.contains(Point(q)) and (evita is None or math.dist(q, evita) > r+1.9) and all(math.dist(q, w) > r+rr for w, rr in libres): libres.append((q, r)); return q
    u = (1.0, 0.0); a = v[0].area
    if a > 90 and (q := sitio(2.6)):
        caja('estimado', 'detalle', 'revoco', (q[0], top+1.2, q[1]), (2.4, 2.4, 3.2), u, TONOS[v[7]%9], True); caja('estimado', 'detalle', 'piedra', (q[0], top+2.46, q[1]), (2.7, .12, 3.5), u, (1,1,1), True); caja('estimado', 'detalle', 'pintada', (q[0], top+1.0, q[1]+1.62), (.9, 2.0, .06), u, PERS[v[7]%4]); est['casetas de escalera'] += 1
    if a > 45 and (q := sitio(2.8)):    # tendedero: alambres a 2,25 m, agarrables
        w = (1.0, 0.0) if v[7] % 2 else (0.0, 1.0); P_ = [(q[0]+w[0]*s*1.9, q[1]+w[1]*s*1.9) for s in (-1, 1)]
        for c in P_: caja('estimado', 'detalle', 'hierro', (c[0], top+1.14, c[1]), (.07, 2.28, .07), u, choca=True)
        cable('estimado', P_[0], P_[1], top+2.25, r=.025); est['tendederos'] += 1
    for _ in range(min(4, int(a//40)+1)):
        if q := sitio(.8):
            hh = random.choice((.9, 1.3, 1.8)); caja('estimado', 'detalle', 'ladrillo', (q[0], top+hh/2, q[1]), (.6, hh, .9), u, (1,1,1), True); caja('estimado', 'detalle', 'piedra', (q[0], top+hh+.05, q[1]), (.8, .1, 1.1), u, (1,1,1), True); est['chimeneas'] += 1
# --- suelo, calzadas y bordillos
OC = unary_union([v[0] for v in base0]); hz = zona.buffer(6, join_style='mitre'); libre = shapely.set_precision(hz.difference(OC.buffer(-.02)), .01)
calz = []
ANCHO = {'secondary': 6.5, 'residential': 3.0, 'primary': 7, 'tertiary': 4, 'service': 2.2}
for e in E:
    t = e.get('tags', {})
    if e['type'] == 'way' and t.get('highway') in ANCHO and t.get('surface') == 'asphalt':
        calz.append(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(ANCHO[t['highway']], cap_style='flat'))
CZ = unary_union(calz).intersection(libre) if calz else Polygon()
ACERA = OC.simplify(.5).buffer(3.0, join_style='mitre'); x0, z0, x1, z1 = libre.bounds; CEL = 6.0
for gx in range(math.floor(x0/CEL), math.ceil(x1/CEL)):
    for gz in range(math.floor(z0/CEL), math.ceil(z1/CEL)):
        c = box(gx*CEL, gz*CEL, (gx+1)*CEL, (gz+1)*CEL); L = libre.intersection(c)
        if L.is_empty: continue
        for g, mat, dy in ((L.difference(CZ).intersection(ACERA), 'panot', 0), (L.difference(CZ).difference(ACERA), 'llamborda', 0), (L.intersection(CZ), 'suelo', -.13)):
            for p in piezas(g, .02):
                vv, tr = tria(p); ys = suelo(vv[:,0], vv[:,1])+dy; s = sec((gx+.5)*CEL, (gz+.5)*CEL); vs = [(a[0], float(q), a[1]) for a, q in zip(vv, ys)]
                add((s, 'real', 'base', mat), vs, tr, (1,1,1)); COL[s]['suelo'].extend(round(q, 3) for t in tr for i in t for q in vs[i])
for p in piezas(CZ):
    for r in anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            for q in range(k := max(1, int(math.dist(a, b)/6))):
                A_, B_ = a+(b-a)*q/k, a+(b-a)*(q+1)/k; m_ = (A_+B_)/2
                if math.dist(A_, B_) < .05 or tope(m_[None])[0] > -50 or not hz.buffer(-.1).contains(Point(m_)): continue
                u = (B_-A_)/math.dist(A_, B_); n = np.array([u[1], -u[0]]); ya, yb = (float(suelo(*w)) for w in (A_, B_)); s = sec(*m_)
                vs = [(A_[0], ya-.13, A_[1]), (B_[0], yb-.13, B_[1]), (B_[0], yb, B_[1]), (A_[0], ya, A_[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] < 0 else [(0,2,1),(0,3,2)]
                add((s, 'real', 'base', 'piedra'), vs, t, (.8,.8,.8)); COL[s]['suelo'].extend(round(w, 3) for q_ in t for i in q_ for w in vs[i])
# --- sitios míticos: arco rebajado bajo los puentes de calle (estimado)
for v in alto_v:
    if 'pont del bisbe' not in v[5].get('name', '').lower(): continue
    r = v[0].minimum_rotated_rectangle; q = np.array(r.exterior.coords)[:4]; ls_ = [np.linalg.norm(q[(i+1)%4]-q[i]) for i in range(4)]
    print('puente', q.round(1).tolist())
    for i in range(4):
        a, b = q[i], q[(i+1)%4]; m_ = (a+b)/2; u = (b-a)/ls_[i]; n = m_-q.mean(0); n /= np.linalg.norm(n)
        if tope((m_+n*.6)[None])[0] > -50: continue      # esa cara da a un edificio
        yb = v[8]+v[1]; L = ls_[i]; s_ = sec(*m_); N = 12
        for k in range(N):
            x0_, x1_ = -L/2+L*k/N, -L/2+L*(k+1)/N; g = lambda x: -.95*(abs(x)/(L/2))**2.2
            for off, inv in ((.02, 0), (-.28, 1)):
                P_ = [m_+u*x+n*off for x in (x0_, x1_)]; vs = [(P_[0][0], yb+g(x0_), P_[0][1]), (P_[1][0], yb+g(x1_), P_[1][1]), (P_[1][0], yb+.01, P_[1][1]), (P_[0][0], yb+.01, P_[0][1])]
                nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); f = (nn[0]*n[0]+nn[2]*n[1] > 0) != bool(inv); add((s_, 'estimado', 'detalle', 'piedra'), vs, [(0,1,2),(0,2,3)] if f else [(0,2,1),(0,3,2)], (1,1,1))
        est['arcos de puente'] += 1
        H = v[2]-v[1]; na = 5     # galería de ventanas ojivales, impostas, calado y pináculos (como el puente neogótico de Joan Rubió, simplificado)
        for k in range(na): arco(u, m_+u*(-L/2+L*(k+.5)/na)+n*0, yb+.75, L/na*.62, H*.62, n, 'piedra', .22, (1,1,1)); est['ventanas ojivales'] += 1
        for yy, sal in ((yb+.12, .3), (yb+.62, .26), (yb+H-.1, .42)): c = m_+n*sal/2; caja('estimado', 'detalle', 'piedra', (c[0], yy, c[1]), (L, .16, sal), u, (1,1,1), True, n=n)
        for k in range(na+1): c = m_+u*(-L/2+L*k/na)+n*.12; caja('estimado', 'detalle', 'piedra', (c[0], yb+H/2, c[1]), (.26, H, .24), u, (1,1,1), True, n=n)
        for k in range(na*2+1): c = m_+u*(-L/2+L*k/(na*2))-n*.2; prisma('estimado', 'detalle', 'piedra', (c[0], yb+H+.9, c[1]), .17, .02, 1.1 if k % 2 else .6, 4)
# --- portada de la Catedral: estimada, sobre el muro real más largo que mira a la plaza
cand = []
for v in base0:
    if not v[10]: continue
    for r in anillos(v[0]):
        for a, b in zip(r[:-1], r[1:]):
            L = math.dist(a, b)
            if L < 9: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); m_ = (a+b)/2; lib = next((d for d in range(2, 60, 2) if tope((m_+n*d)[None])[0] > -50), 60); cand.append((min(lib, 50)+L*.6+(30 if n[1] < -.7 else 0), v, m_, u, n, L))
if cand:
    _, v, m_, u, n, L = max(cand, key=lambda c: c[0]); gy = float(suelo(*(m_+n))); H = v[8]+v[2]-gy; print('portada', m_.round(1), 'ancho', round(L, 1), 'alto', round(H, 1), n.round(2)); W_ = min(7.0, L*.55); PI_ = (1,1,1)
    for i in range(5): arco(u, m_+n*.02*i, gy, W_-i*.95, min(10.5, H*.55)-i*.75, n, 'piedra', 1.9-i*.36, PI_); 
    for sg in (-1, 1): c = m_+u*sg*W_*.115+n*.14; caja('estimado', 'detalle', 'madera_v', (c[0], gy+2.3, c[1]), (W_*.21, 4.6, .12), u, (.8,.6,.45), True)
    c = m_+n*.18; caja('estimado', 'detalle', 'piedra', (c[0], gy+4.75, c[1]), (W_*.5, .3, .4), u, PI_, True); yr = gy+min(10.5, H*.55)+4.0; s_ = sec(*m_)      # gablete y rosetón
    if yr+3 < gy+H:
        for r0, r1, o, mt, k0 in ((0, 2.3, .10, 'vitral', PI_), (2.3, 2.85, .34, 'piedra', PI_)):
            for k in range(24):
                a0, a1 = 2*math.pi*k/24, 2*math.pi*(k+1)/24; P_ = [(r0, a0), (r1, a0), (r1, a1), (r0, a1)]; vs = [((m_+u*r_*math.cos(a_)+n*o)[0], yr+r_*math.sin(a_), (m_+u*r_*math.cos(a_)+n*o)[1]) for r_, a_ in P_]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((s_, 'estimado', 'detalle', mt), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], k0)
        for k in range(8): a_ = math.pi*k/8; c = m_+n*.2; P_ = [c+u*x*math.cos(a_) for x in (-2.3, 2.3)]; Q_ = np.array([-math.sin(a_), math.cos(a_)])*.07; vs = [((c+u*(x*math.cos(a_)+w_*Q_[0]))[0], yr+x*math.sin(a_)+w_*Q_[1], (c+u*(x*math.cos(a_)+w_*Q_[0]))[1]) for x, w_ in ((-2.3,-1),(2.3,-1),(2.3,1),(-2.3,1))]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((s_, 'estimado', 'detalle', 'piedra'), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], PI_)
    for sg in (-1, 1):
        for yy in np.arange(gy+2.2, gy+H-1, 2.2): c = m_+u*sg*(W_/2+1.1)+n*.42; caja('estimado', 'detalle', 'piedra', (c[0], yy, c[1]), (1.5, .22, .95), u, PI_, True)      # contrafuertes con salientes: se trepan
        c = m_+u*sg*(W_/2+1.1)+n*.35; caja('estimado', 'detalle', 'piedra', (c[0], gy+H/2, c[1]), (1.1, H, .7), u, PI_, True); prisma('estimado', 'detalle', 'piedra', (c[0], gy+H, c[1]), .6, .03, 4.6, 4); est['portada de la Catedral'] = 1
# --- murallas, muros, vallas y árboles
for e in E:
    t = e.get('tags', {}); ba = t.get('barrier')
    if ba in ('city_wall', 'wall', 'retaining_wall', 'fence') and e['type'] == 'way':
        g = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']]))
        hh, w = {'city_wall': (6.4, 1.3), 'wall': (1.8, .3), 'retaining_wall': (1.0, .4), 'fence': (1.1, .08)}[ba]
        g = g.intersection(zona).difference(OC.buffer(.3))
        for s_ in (g.geoms if hasattr(g, 'geoms') else [g]):
            if s_.geom_type != 'LineString' or s_.length < .8: continue
            c = np.array(s_.coords)
            for a, b in zip(c[:-1], c[1:]):
                L = math.dist(a, b)
                if L < .4: continue
                m_ = (a+b)/2; y = float(suelo(*m_)); caja('real', 'detalle', 'mamposteria' if hh > 1.2 else 'piedra' if w > .1 else 'hierro', (m_[0], y+hh/2-.2, m_[1]), (L, hh+.4, w), (b-a)/L, (1,1,1), True); cuenta['tramos de '+ba] += 1
arb = 0
for e in E:
    if e['type'] == 'node' and e.get('tags', {}).get('natural') == 'tree':
        p = xz(Point(*plano(e['lat'], e['lon'])))
        if zona.contains(p) and tope(np.array([[p.x, p.y]]))[0] < -50:
            y = float(suelo(p.x, p.y)); arb += 1; prisma('real', 'detalle', 'madera_v', (p.x, y, p.y), .19, .13, 4.2, 7, choca=True)
            for _ in range(5):
                a = random.uniform(0, 6.28); d = random.uniform(0, 1.1); r = random.uniform(1.1, 1.6); c = (p.x+d*math.cos(a), y+random.uniform(3.6, 4.8), p.y+d*math.sin(a)); prisma('real', 'detalle', 'hoja', c, r*.7, r, r*.7, 7); prisma('real', 'detalle', 'hoja', (c[0], c[1]+r*.7, c[2]), r, r*.35, r*.8, 7)
# --- PARKOUR: cables, farolas y mástiles
red = []
def ray(o, d, mx, H):
    """Primer edificio en línea recta con altura suficiente: distancia o None."""
    P = np.array(o)+np.outer(np.arange(.1, mx, .1), d); t = tope(P); i = np.where(t > -50)[0]
    return None if not len(i) else ((i[0]+1)*.1, t[i[0]]) if t[i[0]] > H else None
def guirnalda(a, b, y):
    """Banderines de fiesta mayor por encima del cable: solo adorno, no estorban las manos ni la cabeza."""
    a, b = np.array(a), np.array(b); L = np.linalg.norm(b-a); u = (b-a)/L; n = max(2, int(L/.45)); s_ = sec(*((a+b)/2))
    for k in range(n):
        c = a+u*(k+.5)*L/n; h = 4*.35*((k+.5)/n)*(1-(k+.5)/n); yy = y+.62-h
        vs = [(c[0]-u[0]*.16, yy, c[1]-u[1]*.16), (c[0]+u[0]*.16, yy, c[1]+u[1]*.16), (c[0], yy-.24, c[1])]; add((s_, 'parkour', 'detalle', 'pintada'), vs+vs, [(0,1,2),(3,5,4)], FIESTA[k%5])
def farola(p, y, giro):
    emite(p[0], y+2.4, p[1], CAL, 1.7); [emite(p[0]+a*.84*giro[0]+b*.84*-giro[1], y+2.42, p[1]+a*.84*giro[1]+b*.84*giro[0], CAL, .02, .85) for a, b in ((1,0),(-1,0),(0,1),(0,-1))]
    prisma('parkour', 'detalle', 'hierro', (p[0], y, p[1]), .26, .17, .6, 8, choca=True); prisma('parkour', 'detalle', 'hierro', (p[0], y+.6, p[1]), .08, .06, 2.75, 8)
    COL[sec(*p)]['cajas'].append(['parkour']+[round(q, 3) for q in (p[0], y+1.95, p[1], .13, 2.7, .13, 0)])
    for u in (giro, (-giro[1], giro[0])):
        cable('parkour', (p[0]-u[0]*.95, p[1]-u[1]*.95), (p[0]+u[0]*.95, p[1]+u[1]*.95), y+2.72, r=.035)
        for s in (-1, 1): c = (p[0]+u[0]*s*.84, y+2.2, p[1]+u[1]*s*.84); prisma('parkour', 'detalle', 'farol', c, .09, .15, .4, 6); prisma('parkour', 'detalle', 'hierro', (c[0], c[1]+.4, c[2]), .19, .03, .14, 6)
    caja('parkour', 'detalle', 'piedra', (p[0], y+3.4, p[1]), (.62, .1, .62), giro, choca=True); est['farolas de pie'] += 1
hechos = []; nt = 0; fars = []
for e in E:
    t = e.get('tags', {})
    if e['type'] != 'way' or 'highway' not in t or t.get('area') == 'yes' or 'tunnel' in t or t['highway'] in ('steps', 'cycleway', 'corridor', 'secondary', 'tertiary', 'primary'): continue
    g = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).intersection(zona.buffer(-2))
    for ls in (g.geoms if hasattr(g, 'geoms') else [g]):
        if ls.geom_type != 'LineString' or ls.length < 3: continue
        s = 1.2; k = 0
        while s < ls.length-.6:
            a, b = ls.interpolate(max(s-.4, 0)), ls.interpolate(min(s+.4, ls.length)); m_ = ls.interpolate(s); q = np.array([m_.x, m_.y]); d = np.array([b.x-a.x, b.y-a.y]); d /= max(np.linalg.norm(d), 1e-6); w = np.array([-d[1], d[0]]); s += 3.3
            if any(math.dist(q, h_) < 2.7 for h_ in hechos) or tope(q[None])[0] > -50 or (altos.area and Point(q).distance(altos) < 1.6): continue
            y = float(suelo(*q)); Y = y+3.1; r1, r2 = ray(q, w, 24, Y+.3), ray(q, -w, 24, Y+.3); hechos.append(q); nt += 1; k += 1
            if r1 and r2 and r1[0]+r2[0] < 34 and r1[0]+r2[0] > 1.6:
                A_, B_ = q+w*(r1[0]+.05), q-w*(r2[0]+.05); M = (A_+B_)/2; cable('parkour', A_, B_, Y); est['cables de calle'] += 1; red.append((M, Y, 'barra', w))
                if k % 2:    # farol colgado encima del cable (no estorba al balanceo)
                    c = q+w*.0; prisma('parkour', 'detalle', 'hierro', (c[0], Y+.03, c[1]), .02, .02, .28, 5); prisma('parkour', 'detalle', 'farol', (c[0], Y+.3, c[1]), .13, .19, .42, 6); prisma('parkour', 'detalle', 'hierro', (c[0], Y+.72, c[1]), .25, .03, .18, 6); emite(c[0], Y+.5, c[1], CAL, 1.0, 1.1); est['faroles colgados'] += 1
                if k % 2 == 0: guirnalda(A_, B_, Y)
                if min(r1[1], r2[1]) > y+10:   # segundo nivel
                    cable('parkour', A_, B_, y+7.9); est['cables altos'] += 1; red.append((M, y+7.9, 'alta', w))
                if r1[0]+r2[0] > 7.5:       # calle ancha: farolas junto a las dos aceras, alternas
                    lado = w*(r1[0]-2.1) if k % 2 else -w*(r2[0]-2.1); f_ = q+lado
                    if tope(np.array([f_, f_+w, f_-w])).max() < -50 and all(math.dist(f_, h_) > 5.5 for h_ in fars): fars.append(f_); farola(f_, float(suelo(*f_)), tuple(d)); red.append((f_, float(suelo(*f_))+3.45, 'pie', w))
            else:
                if k % 2: farola(q, y, tuple(d)); red.append((q, y+2.72, 'barra', w)); red.append((q, y+3.45, 'pie', w))
                else:        # tramo abierto: guirnalda entre dos postes
                    A_, B_ = q+w*2.2, q-w*2.2
                    if tope(np.array([A_, B_])).max() > -50: continue
                    for c in (A_, B_): prisma('parkour', 'detalle', 'hierro', (c[0], y-.1, c[1]), .07, .05, 3.9, 7, choca=True); prisma('parkour', 'detalle', 'farol', (c[0], y+3.8, c[1]), .12, .18, .3, 7); emite(c[0], y+3.95, c[1], CAL, .6, .9)
                    cable('parkour', A_, B_, Y); guirnalda(A_, B_, Y); est['guirnaldas entre postes'] += 1; red.append((q, Y, 'barra', w))
BD = [shapely.affinity.translate(g, *D[i]) for i, g in enumerate(BR)]; t1 = STRtree(BD); med = []
for m_, w, w0, ids, nom_ in mues:
    if ids[0] == ids[1]: med.append((1.0, w0, w0, nom_, 'misma')); continue
    a, b = m_+w*.01, m_-w*.01; M_ = m_+(D[ids[0]]+D[ids[1]])/2; q = ancho(M_, w, t1, BD)
    if q: med.append((q[0]/w0, w0, q[0], nom_, 'otra'))
es = [m for m in med if m[1] <= 6]; print('  calles de hasta 6 m: puntos', len(es), 'ancho %.1f -> %.1f m' % (np.median([m[1] for m in es]), np.median([m[2] for m in es])), 'al triple o más:', sum(m[0] >= 2.95 for m in es), 'mediana x%.2f' % np.median([m[0] for m in es]))
md = np.array([m[0] for m in med]); print('CALLES medidas', len(med), 'ancho real mediano %.1f -> %.1f m' % (np.median([m[1] for m in med]), np.median([m[2] for m in med])), 'veces: mín %.2f p10 %.2f mediana %.2f' % (md.min(), np.percentile(md, 10), np.median(md)), 'por debajo de 2.9:', int((md < 2.9).sum())); print('cortas', collections.Counter((m[3], m[4]) for m in med if m[0] < 2.9))
# cruces de azotea a azotea
def dentro(p): return zona.contains(Point(p))
cr = []; saltos = 0; vigas = []; cadena = []
for A_, B_, u, n, l, top in bordes:
    if l < 3.4: continue
    for s in np.arange(1.7, l-1.6, 4.0):
        o = A_+u*s
        if not dentro(o): continue
        P = o+np.outer(np.arange(.3, 42, .1), n); t = tope(P); i = np.where(t > top-3.5)[0]
        if not len(i): continue
        gap = .3+i[0]*.1; dst = t[i[0]]; mid = o+n*gap/2
        if gap < 1.2: continue
        if gap <= 4.0 and -3.2 <= dst-top <= .9: saltos += 1; continue
        if gap < 4.0 or gap > 40 or abs(dst-top) > 1.7 or any(math.dist(mid, c) < 9 for c in cr): continue
        Y = max(top, dst)+.92+2.1; w = 1.35; ok = True
        for sg in (-w, w):
            e1, e2 = o+u*sg-n*.55, o+u*sg+n*(gap+.55); t1, t2 = tope(np.array([e1, e2]))
            if abs(t1-top) > .1 or abs(t2-dst) > .1: ok = False
        if not ok: continue
        cr.append(mid)
        if len(cr) % 3 == 0 and gap < 26 and abs(dst-top) < 1.7:     # viga de equilibrio, apoyada en los dos pretiles
            y1, y2 = top+.99, dst+.99; e1, e2 = o-n*.3, o+n*(gap+.3); yy = max(y1, y2); caja('parkour', 'detalle', 'madera_v', ((e1[0]+e2[0])/2, yy, (e1[1]+e2[1])/2), (gap+.6, .16, .34), n, (1,1,1), True); est['vigas entre azoteas'] += 1; vigas.append((o+n*gap/2, yy+.08, n, gap)); continue
        for sg in (-w, w):
            e1, e2 = o+u*sg-n*.55, o+u*sg+n*(gap+.55)
            for c, tt in ((e1, top), (e2, dst)): prisma('parkour', 'detalle', 'hierro', (c[0], tt, c[1]), .07, .05, Y-tt+.35, 7, choca=True)
            cable('parkour', e1, e2, Y+.0, r=.022, choca=False)
        nb = 1 if gap <= 3.4 else 1+max(1, math.ceil((gap-2.6)/2.95)); cadena.append((o, top, n, gap, dst, Y, nb))
        for q in range(nb):
            c = o+n*(gap/2 if nb == 1 else 1.3+(gap-2.6)*q/(nb-1)); cable('parkour', c-u*w, c+u*w, Y, r=.035); red.append((c, Y, 'cruce', u))
        est['cruces de azotea con barra'] += 1
# --- GRAN ESCALA: andamios, grúa y ruta
def lejosde(q, L_, d): return all(math.dist(q, o) > d for o in L_)
andas = []
for A_, B_, u, n, l, gy, lib in sorted(frentes, key=lambda f: -f[4]):
    m_ = (A_+B_)/2
    if len(andas) >= 14 or l < 7.5 or lib < 7 or not lejosde(m_, andas, 38) or not zona.buffer(-3).contains(Point(m_)): continue
    H = tope((m_-n*.4)[None])[0]-gy
    if H < 9: continue
    andas.append(m_); W_ = min(l-1, 9.0); niv = int(H//2.05)
    for k in range(int(W_/2.25)+1):
        for o in (.25, 1.35): c = m_+u*(-W_/2+k*W_/int(W_/2.25))+n*o; caja('parkour', 'detalle', 'hierro', (c[0], gy+(niv*2.05+1)/2, c[1]), (.06, niv*2.05+1, .06), u, choca=True)
    for j in range(1, niv+1):
        s0, s1 = (-W_/2, W_*.2) if j % 2 else (-W_*.2, W_/2); c = m_+u*(s0+s1)/2+n*.8; caja('parkour', 'detalle', 'madera_v', (c[0], gy+j*2.05, c[1]), (s1-s0, .08, 1.0), u, (1,.9,.7), True)
        c = m_+n*1.35; caja('parkour', 'detalle', 'pintada', (c[0], gy+j*2.05+.04, c[1]), (W_, .06, .06), u, (.9,.6,.1), True)
        if j % 3 == 2: c = m_+u*(s0+s1)/2+n*1.40; cuadro('parkour', 'detalleuv', 'tela', (c[0], gy+j*2.05+1.05, c[1]), s1-s0, 1.9, u, n, (.18,.42,.30))
    est['andamios'] += 1
# la grúa, en el claro más grande
from shapely.ops import polylabel
gr = max(piezas(libre.intersection(zona).buffer(-1)), key=lambda g: g.area); gc = np.array(polylabel(gr, 1).coords[0]); gy = float(suelo(*gc)); HG = 27.0; cat_ = next(x for x in [unary_union([v[0] for v in base0 if v[10]]).centroid]); dg = np.array([cat_.x, cat_.y])-gc; dg /= np.linalg.norm(dg); wg = np.array([-dg[1], dg[0]]); AM = (.93,.66,.08)
caja('parkour', 'detalle', 'piedra', (gc[0], gy+.45, gc[1]), (3.6, .9, 3.6), dg, choca=True)
for a in (-.7, .7):
    for b in (-.7, .7): c = gc+dg*a+wg*b; caja('parkour', 'lejos', 'pintada', (c[0], gy+HG/2, c[1]), (.13, HG, .13), dg, AM)
caja('parkour', 'detalle', 'hierro', (gc[0], gy+HG/2, gc[1]), (1.3, HG-.4, 1.3), dg, choca=True, ver=False)
for k in range(int(HG/2.1)):
    y_ = gy+1.0+k*2.1
    for a, b, L in ((dg, wg, 1.55), (wg, dg, 1.55)):
        for sg in (-1, 1): c = gc+a*sg*.72; caja('parkour', 'lejos', 'pintada', (c[0], y_, c[1]), (L, .1, .1), b, AM); 
    caja('parkour', 'detalle', 'hierro', (gc[0], y_, gc[1]), (1.9, .12, 1.9), dg, choca=True, ver=False); [caja('parkour', 'detalle', 'pintada', (*(gc+dg*sg*.88)[:1], y_, (gc+dg*sg*.88)[1]), (1.9, .1, .22), wg, AM) for sg in (-1, 1)]; [caja('parkour', 'detalle', 'pintada', ((gc+wg*sg*.88)[0], y_, (gc+wg*sg*.88)[1]), (1.9, .1, .22), dg, AM) for sg in (-1, 1)]
LB = 44.0
for s0 in np.arange(-10, LB, 6.0):
    c = gc+dg*(s0+3); caja('parkour', 'lejos', 'madera_v', (c[0], gy+HG, c[1]), (6.0, .12, 1.1), dg, (1,.9,.7), True)
    for b in (-.6, .6): c2 = c+wg*b; caja('parkour', 'lejos', 'pintada', (c2[0], gy+HG+.03, c2[1]), (6.0, .16, .1), dg, AM); caja('parkour', 'lejos', 'pintada', (c2[0], gy+HG+.95, c2[1]), (6.0, .05, .05), dg, AM)
caja('parkour', 'lejos', 'pintada', (gc[0], gy+HG+2.8, gc[1]), (.7, 5.4, .7), dg, AM); c = gc-dg*9; caja('parkour', 'detalle', 'piedra', (c[0], gy+HG-.9, c[1]), (2.2, 1.6, 1.4), dg, choca=True)
for q in np.arange(4, LB-1, 3.0): c = gc+dg*q; cable('parkour', c-wg*1.1, c+wg*1.1, gy+HG-.45, r=.035); red.append((c, gy+HG-.45, 'grua', wg))
est['grúas'] += 1; OCU = [gc]
# ruta larga que une los sitios míticos por las calles
import heapq
gra = collections.defaultdict(dict)
for l_, _ in EJES:
    c = [tuple(np.round(q, 1)) for q in l_.coords]
    for a, b in zip(c[:-1], c[1:]):
        d = math.dist(a, b); q_ = np.array(a)+np.outer(np.linspace(0, 1, max(3, int(d))), np.array(b)-np.array(a)); q_ = q_+desp(q_); d *= 1+40*(tope(q_).max() > -50); gra[a][b] = d; gra[b][a] = d
def camino(a, b):
    D_, Q = {a: 0}, [(0, a, None)]; an_ = {}
    while Q:
        d, k, pr = heapq.heappop(Q)
        if k in an_: continue
        an_[k] = pr
        if k == b: break
        for m, w in gra[k].items():
            if m not in an_ and d+w < D_.get(m, 1e9): D_[m] = d+w; heapq.heappush(Q, (d+w, m, k))
    if b not in an_: return []
    o = [b]
    while an_[o[-1]] is not None: o.append(an_[o[-1]])
    return o[::-1]
vis = {}
for k in list(gra):
    if k in vis: continue
    pila = [k]; vis[k] = k
    while pila:
        x = pila.pop()
        for m in gra[x]:
            if m not in vis: vis[m] = k; pila.append(m)
gran = collections.Counter(vis.values()).most_common(1)[0][0]; nodos = np.array([k for k in gra if vis[k] == gran]); rec = []; paradas = []
def sitio_r(t): return next((np.array((bl[v[6]][0] if v[6] >= 0 else xz_r(Point(0, 0))).centroid.coords[0]) for v in V if t in (dato(v).get('name', '')+v[5].get('name', ''))), None)
for t in ('Sant Felip Neri', "Casa de l'Ardiaca", 'Pia Almoina', 'Excursionista', 'Pont del Bisbe', 'Casa Vives', 'Sant Felip Neri'):
    q = sitio_r(t)
    if q is None: print('sin sitio', t); continue
    k = tuple(nodos[np.argmin(np.hypot(*(nodos-q).T))]); paradas.append(t)
    if rec: c = camino(rec[-1], k); rec += c[1:]
    else: rec = [k]
RT = deforma(LineString(rec), 3)
def aparta(L):      # la ruta va por un lado de la calle: el centro es de las farolas y los cables
    o = []
    obst = [tuple(np.array(f)) for f in fars]+[(q[0][0], q[0][1]) for q in red if q[2] == 'pie']
    for k in np.arange(0, L.length, 2.5):
        a, b = (np.array(L.interpolate(min(max(k+e, 0), L.length)).coords[0]) for e in (-1.5, 1.5)); d = b-a; d /= max(np.linalg.norm(d), 1e-6); w = np.array([-d[1], d[0]]); c = (a+b)/2; mej = None
        for e in (1.3, 1.7, 1.0, .6, 0, -.6):
            p_ = c+w*e
            if tope(np.array([p_, p_+w*.6, p_-w*.6, p_+d*.6, p_-d*.6])).max() > -50: continue
            h = min((math.dist(p_, q) for q in obst), default=9)
            if mej is None or min(h, 1.1) > mej[0]+.05: mej = (min(h, 1.1), p_)
        o.append(mej[1] if mej else c)
    return LineString(o).simplify(.12)
RT = shapely.segmentize(aparta(RT), 3.0); print('ruta', round(RT.length), 'm', paradas)
fle = []
for q in np.arange(4, RT.length, 7.0):
    a, b = (np.array(RT.interpolate(k).coords[0]) for k in (q-.4, q+.4)); d = b-a
    if np.linalg.norm(d) < .1: continue
    d /= np.linalg.norm(d); w = np.array([-d[1], d[0]]); c = (a+b)/2
    if tope(c[None])[0] > -50 or any(math.dist(c, o) < 4 for o in fle): continue
    fle.append(c)
    for sg in (-1, 1):       # flecha pintada en el suelo
        P_ = [c+d*.55, c+d*.25, c+w*sg*.6-d*.35, c+w*sg*.6-d*.05]; vs = [(x[0], float(suelo(*x))+.025, x[1]) for x in P_]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec(*c), 'parkour', 'detalle', 'pintura'), vs, [(0,1,2),(0,2,3)] if nn[1] > 0 else [(0,2,1),(0,3,2)], (.98,.76,.10))
# --- AMBIENTE: la calle amueblada
pas_ = [np.array(q[0]) for q in red if q[2] != 'cruce' and q[2] != 'grua']; PT = shapely.STRtree([Point(q) for q in pas_]); POS = [f for f in fars]
def cabe(q, rr, eje=1.5):
    if not zona.buffer(-1.5).contains(Point(q)) or tope(np.array([q, q+[rr, 0], q-[rr, 0], q+[0, rr], q-[0, rr]])).max() > -50: return False
    if any(math.hypot(q[0]-o[0], q[1]-o[1]) < rr+o[2] for o in OCU2): return False
    if RT.distance(Point(q)) < rr+1.5: return False        # el carril de la ruta, libre
    return PT.query(Point(q).buffer(rr+eje), predicate='intersects').size == 0
OCU2 = [(*f, 1.0) for f in fars]+[(gc[0], gc[1], 3.5)]+[(*a, 5.0) for a in andas]+[(a[0]+a[3]*o, a[2]+a[4]*o, 1.5) for a in ABE if a[5] == 0 for o in (1.2, 3.4)]; CZB = CZ.buffer(.8)
def mete(nom, q, rr, n, eje=1.5, **k):
    if not cabe(q, rr, eje) or (not CZ.is_empty and CZB.contains(Point(q))): return False
    OCU2.append((q[0], q[1], rr)); pon(nom, q[0], q[1], n, **k); return True
PARA = [(.93,.90,.82),(.72,.16,.13),(.16,.36,.30),(.95,.75,.35)]
for c, n, ti, lib, w, u in tiendas:
    c = np.array(c); n = np.array(n); u = np.array(u)
    if lib < 5: continue
    if ti == 3: mete('flores', c+n*.75+u*w*.2, .9, n, 0); mete('flores', c+n*.75-u*w*.45, .9, n, 0)
    elif ti == 6: mete('fruta', c+n*.75, .9, n, 0); mete('fruta', c+n*.75+u*1.95, .9, n, 0)
    elif ti in (2, 5, 10, 11, 14):
        pc = PARA[(ti+int(c[0])) % 4]; mete('pizarra', c+n*.8+u*(w/2+.2), .35, n, 0)
        for o in (-1.5, 1.5):
            q = c+n*2.3+u*o
            if mete('mesa', q, 1.05, n, .3, col=(1,1,1)):
                for a in (0, 2.1, 4.2): g_ = np.array([math.cos(a+o), math.sin(a+o)]); pon('silla', *(q+g_*.68), -g_)
                if o < 0: x = q+u*1.5; pon('sombrilla', x[0], x[1], n, col=pc)
    else: mete(random.choice(('jardinera', 'pizarra', 'jardinera')), c+n*.7+u*(w/2+.1), .5, n, 0)
for A_, B_, u, n, l, gy, lib in frentes:
    if lib < 6: continue
    for q in np.arange(random.uniform(1, 4), l, 8.5): mete('platano', A_+u*q+n*4.2, .7, n, .9, e=random.uniform(.85, 1.15), col=(random.uniform(.9, 1.1),)*3)
    for q in np.arange(random.uniform(1, 3), l, 4.6):
        nom = random.choices(('banco', 'aparcabici', 'jardinera', 'contenedor', 'papelera', 'buzon', 'naranjo'), (5, 3, 4, 2, 4, 1, 4))[0]; c = A_+u*q+n*3.4
        if nom == 'contenedor':
            for k, cc in enumerate(((.95,.80,.12),(.12,.36,.62),(.16,.50,.24))): mete(nom, c+u*k*1.7, .8, n, .6, col=cc)
        elif nom == 'aparcabici':
            if mete(nom, c, 1.0, n, .6): [pon('bici', *(c+u*o), (n+u*.12)/np.linalg.norm(n+u*.12), col=random.choice([(.75,.12,.10),(.12,.30,.55),(.9,.9,.88),(.15,.45,.35)])) for o in (-1.05, -.15, .75) if random.random() < .8]
        else: mete(nom, c, 1.0 if nom in ('banco', 'jardinera') else .5, n if nom != 'banco' else (n if random.random() < .5 else -n), .6)
for A_, B_, u, n, l, gy, lib in frentes:
    for q in np.arange(2.7, l-.5, 10.8): c = A_+u*q; pon('farol_pared', c[0], c[1], n, float(suelo(*(c+n)))+2.35, .82); c = c+n*.42; emite(c[0], gy+3.5, c[1], CAL, .6, 1.0)
    for q in np.arange(random.uniform(2, 9), l, 21): c = A_+u*q+n*.5; nom = random.choice(('armario', 'cubo', 'cubo')); mete(nom, c, .4, n, 0) if tope(np.array([c]))[0] < -50 else None
for q in pas_[::11]:
    c = q+np.array([.9, .5]); y = float(suelo(*c)); INST[sec(*c)]['vapor'].append([round(float(w_), 3) for w_ in (c[0], y, c[1], random.random()*6.28, random.uniform(.8, 1.3), 1, 1, 1)]); prisma('ambiente', 'detalle', 'hierro', (c[0], y-.02, c[1]), .34, .34, .035, 12)
# plazas
pl = zona.buffer(-4).difference(OC.buffer(9)).difference(CZ.buffer(3)); 
for g in piezas(pl, 60):
    q = np.array(polylabel(g, 1).coords[0]); mete('fuente', q, 2.4, (0, 1), .3); x0, z0, x1, z1 = g.bounds; nq = 0
    for a in np.arange(x0, x1, 5.2):
        for b in np.arange(z0, z1, 5.2):
            q = np.array([a+random.uniform(-.8, .8), b+random.uniform(-.8, .8)])
            if not g.contains(Point(q)): continue
            fila = int(b//5.2) % 4; ang = random.choice(((0, 1), (0, -1)))
            if fila == 0: mete('puesto', q, 1.9, ang, .8, col=random.choice([(.93,.90,.82),(.80,.22,.18),(.22,.42,.55),(.93,.72,.28)]))
            elif fila == 2: mete(random.choices(('palmera', 'naranjo', 'platano'), (2, 3, 3))[0], q, .9, ang, .9, e=random.uniform(.9, 1.1))
            else:
                nom = random.choices(('banco', 'jardinera', 'quiosco', 'naranjo', 'papelera', None), (4, 3, 1, 3, 2, 3))[0]
                if nom: mete(nom, q, 1.9 if nom == 'quiosco' else 1.0, ang, .8)
# --- FONDO: los edificios reales de alrededor, solo a la vista
FK = ('f', 'f'); nf = 0; tapa_z = unary_union([OC, zona]).buffer(1.5)
for e in E:
    t = e.get('tags', {})
    if 'building' not in t: continue
    h = alturas(t)[1]
    if h is None: continue
    for p in polys(e):
        p = xz_r(p).buffer(0)
        if p.is_empty or p.geom_type != 'Polygon' or p.intersects(zona_r): continue
        c = np.array(p.centroid.coords[0]); y = float(suelo_r(*c)); d = desp(c[None])[0]; f_ = c-np.array(zona_r.centroid.coords[0]); f_ /= np.linalg.norm(f_)
        for k in range(14):       # lo más cerca posible sin pisar la zona jugable ni a otro
            q = shapely.affinity.translate(p, *(d*.8+f_*k*4)).simplify(.5)
            if q.geom_type == 'Polygon' and not q.intersects(tapa_z): break
        else: continue
        tapa_z = tapa_z.union(q.buffer(-.4))
        nf += 1; col = TONOS[e['id'] % 9]; vv, tr = tria(q); add((FK, 'real', 'base', 'azotea'), [(a[0], y+h, a[1]) for a in vv], tr, (1,1,1))
        for r_ in anillos(q):
            for a, b in zip(r_[:-1], r_[1:]):
                L = math.dist(a, b)
                if L < .1: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); vs = [(a[0], y-12, a[1]), (b[0], y-12, b[1]), (b[0], y+h, b[1]), (a[0], y+h, a[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((FK, 'real', 'base', 'revoco'), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], col)
c = shapely.segmentize(zona.buffer(-.2).exterior, 3.0).coords       # vallas de obra: cierran la calle donde acaba la prueba
for a, b in zip(c[:-1], c[1:]):
    a, b = np.array(a), np.array(b); L = math.dist(a, b); m_ = (a+b)/2
    if L < .4 or tope(np.array([m_, a, b])).max() > -50: continue
    u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if zona.contains(Point(m_+n*.6)) else -n; y = float(suelo(*m_)); caja0('ambiente', 'detalle', 'pintada', (m_[0], y+1.2, m_[1]), (L+.02, 2.5, .08), u, (.30,.36,.40), True); caja0('ambiente', 'detalle', 'hierro', (a[0], y+1.3, a[1]), (.08, 2.7, .12), u); caja0('ambiente', 'detalle', 'pintada', (m_[0], y+2.48, m_[1]), (L, .10, .14), u, (.85,.30,.08))
    if random.random() < .55: gx = random.randrange(6); cuadro('ambiente', 'detalleuv', 'pintadas', (m_[0]+n[0]*.06, y+1.25, m_[1]+n[1]*.06), min(L, 2.7), 1.35, u, n, (1,1,1), ((gx%3)/3, (gx//3)*.45+.05, (gx%3)/3+1/3, (gx//3)*.45+.45))
    est['vallas de obra'] += 1
sx, sz = zona.centroid.x, zona.centroid.y; add((FK, 'real', 'base', 'suelo'), [(sx+470*math.cos(k*math.pi/12), -9.0, sz+470*math.sin(k*math.pi/12)) for k in range(24)]+[(sx, -9.0, sz)], [(24, (k+1)%24, k) for k in range(24)], (1,1,1)); est['edificios de fondo'] = nf
# --- MAPAS: luz que cae (RGB), focos para los reflejos (RGB) y alturas (suelo, tejados, rincones)
from PIL import ImageDraw, ImageFilter
bx0, bz0, bx1, bz1 = zona.buffer(8).bounds; LAD = max(bx1-bx0, bz1-bz0); N2, N1 = 2048, 1024
def difunde(im, nuc):
    n = im.shape[0]+nuc.shape[0]; F = np.fft.irfft2(np.fft.rfft2(im, (n, n))*np.fft.rfft2(nuc, (n, n)), (n, n)); k = nuc.shape[0]//2; return np.maximum(F[k:k+im.shape[0], k:k+im.shape[1]], 0)
foc = np.zeros((N2, N2, 3)); luz = np.zeros((N1, N1, 3))
for x, y, z, r_, g_, b_, i_ in EMI:
    for im, n_ in ((foc, N2), (luz, N1)):
        a, b = int((z-bz0)/LAD*n_), int((x-bx0)/LAD*n_)
        if 0 <= a < n_ and 0 <= b < n_: im[a, b] += np.array([r_, g_, b_])*i_
px = LAD/N1; R_ = int(13/px); gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; d2 = gx_**2+gy_**2; nuc = 5.8/(d2+5.8)**1.35*np.clip(1-np.sqrt(d2)/13, 0, 1)
luz = np.dstack([difunde(luz[..., k], nuc) for k in range(3)])
px = LAD/N2; R_ = int(1.6/px); gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; nuc = np.exp(-(gx_**2+gy_**2)/(2*.30**2)); foc = np.dstack([difunde(foc[..., k], nuc) for k in range(3)])
LMAX, FMAX = 1.6, 2.2; g8 = lambda a, m_: (np.clip(a/m_, 0, 1)**(1/2.2)*255).astype(np.uint8); Image.fromarray(g8(luz, LMAX)).save(OUT+'/mapa_luz.png'); Image.fromarray(g8(foc, FMAX)).save(OUT+'/mapa_focos.png')
ce_ = (np.arange(N1)+.5)/N1*LAD; X_, Z_ = np.meshgrid(ce_+bx0, ce_+bz0); hs = suelo(X_.ravel(), Z_.ravel()).reshape(N1, N1); ti_ = Image.new('F', (N1, N1), -10.0); dr = ImageDraw.Draw(ti_)
for v in sorted(base0, key=lambda v: v[8]+v[2]): dr.polygon([((a-bx0)/LAD*N1, (b-bz0)/LAD*N1) for a, b in v[0].exterior.coords], fill=float(v[8]+v[2]))
tj = np.array(ti_); ed = Image.fromarray(((tj > -9)*255).astype(np.uint8)); ao = .55*np.array(ed.filter(ImageFilter.GaussianBlur(.9/LAD*N1)))/255.+.45*np.array(ed.filter(ImageFilter.GaussianBlur(7/LAD*N1)))/255.
Image.fromarray(np.dstack([np.clip((hs+12)/24, 0, 1)*255, np.clip((tj+10)/100, 0, 1)*255, (1-ao)*255]).astype(np.uint8)).save(OUT+'/mapa_alto.png'); print('luces', len(EMI), 'luz máx', luz.max().round(2), 'media en calle', luz[tj < -9].mean().round(3))
# --- salida
sectores = sorted(({k[0] for k in G} | set(COL) | set(INST) | set(ROM))-{('f', 'f')}); arr = {}
for (s, capa, niv, mat), (v, t, c, uv_) in G.items():
    n = f'{s[0]}_{s[1]}|{capa}|{niv}|{mat}'; arr[n+'|v'] = np.array(v, np.float32); arr[n+'|t'] = np.array(t, np.int32); arr[n+'|c'] = np.array(c, np.float32)
    if niv.endswith('uv'): arr[n+'|u'] = np.array(uv_, np.float32)
np.savez(OUT+'/malla.npz', **arr)
for s in sectores: COL[s]['piezas'] = INST[s]; COL[s]['rompibles'] = ROM[s]; json.dump(COL[s], open(f'{OUT}/s_{s[0]}_{s[1]}.json', 'w'), separators=(',', ':'))
nom = []
for v in V:
    n = v[5].get('name') or (dato(v).get('name') if v[6] >= 0 else None)
    if n and not any(x['nombre'] == n for x in nom): c = (bl[v[6]][0] if v[6] >= 0 else v[0]).centroid; c = Point(*(np.array(c.coords[0])+desp([c.coords[0]])[0])); nom.append({'nombre': n, 'x': round(c.x, 1), 'z': round(c.y, 1), 'y': round(cot.get(v[6] if v[6] >= 0 else ('v', v[7]), 0), 1)})
man = {'zona': [LA0, LO0, LA1, LO1], 'giro_grados': math.degrees(GIRO), 'cota_msnm': Y0, 'sector_m': SEC, 'sectores': [list(s) for s in sectores], 'limites': [round(q, 2) for q in zona.bounds], 'contorno': [[round(a, 2), round(b, 2)] for a, b in zona.exterior.coords], 'datos': dict(cuenta), 'estimado': dict(est), 'arboles': arb, 'saltos_de_azotea_directos': saltos, 'sitios': nom, 'atribucion': '© OpenStreetMap contributors (ODbL) · Relieve: MDT02 © Instituto Geográfico Nacional (CC BY 4.0)',
       'ancho_calle': ANCHO_CALLE, 'tiendas': [[round(float(q), 2) for q in (*c, *n, ti, lib)] for c, n, ti, lib, w, u in tiendas], 'mapa': [round(bx0, 3), round(bz0, 3), round(LAD, 3)], 'ruta': [[round(a, 1), round(float(suelo(a, b)), 1), round(b, 1)] for a, b in RT.coords], 'grua': [round(float(q), 2) for q in (*gc, gy, HG, *dg)], 'aberturas': [[round(float(q), 2) for q in a] for a in ABE], 'agujeros': [[round(float(q), 2) for q in a] for a in AGU], 'abiertos': [[round(v[0].representative_point().x, 1), round(v[8], 2), round(v[0].representative_point().y, 1), round(v[2], 1)] for v in AB], 'vigas': [[round(float(q), 2) for q in (p[0], y, p[1], *n, g_)] for p, y, n, g_ in vigas], 'cadenas': [[round(float(q), 2) for q in (o[0], t_, o[1], *n, g_, d_, Y_, nb_)] for o, t_, n, g_, d_, Y_, nb_ in cadena],
       'red': [[round(float(p[0]), 2), round(float(y), 2), round(float(p[1]), 2), k, round(float(w[0]), 3), round(float(w[1]), 3)] for p, y, k, w in red],
       'azoteas': [[round(v[0].representative_point().x, 2), round(v[8]+v[2], 2), round(v[0].representative_point().y, 2), round(v[0].area, 1), v[7]] for v in base0 if v[3] == 0]}
json.dump(man, open(OUT+'/distrito.json', 'w'), ensure_ascii=False, indent=0)
tr = collections.Counter()
for (s, capa, niv, mat), g in G.items(): tr[(capa, niv)] += len(g[1])
json.dump([[round(v[8]+v[2], 2), [[[round(a, 2), round(b, 2)] for a, b in r] for r in anillos(v[0])]] for v in base0], open(OUT+'/huellas.json', 'w'))
print('sectores', len(sectores), 'vol', len(base0), '+', len(alto_v), 'giro', round(man['giro_grados'], 1), 'cota', Y0, 'crudo', A.min(), A.max()); print(dict(cuenta)); print(dict(est), 'arboles', arb, 'saltos', saltos); print('triángulos', dict(tr), sum(tr.values()))
print('choque: cajas', sum(len(c['cajas']) for c in COL.values()), 'convexos', sum(len(c['convexos']) for c in COL.values())); print('restos', restos[:20])
for s in ('Catedral','Bisbe','Sant Felip','Ardiaca'):
    print([x for x in nom if s in x['nombre']][:2])
