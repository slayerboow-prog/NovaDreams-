"""Distrito real de OpenStreetMap -> sectores para Godot. Uso: distrito.py osm.json mdt.tif salida lat0 lon0 lat1 lon1
Capas: real (OSM) · estimado (fachadas, cornisas, pretiles, trastos de azotea) · parkour (cables, farolas, mástiles)."""
import sys, json, math, random, os, collections
import numpy as np
from PIL import Image
import shapely, hitos
from shapely.geometry import Polygon, LineString, Point, box, MultiPoint
from shapely.ops import polygonize, unary_union, split, linemerge
from shapely.strtree import STRtree
import mapbox_earcut as earcut
OSM, TIF, OUT = sys.argv[1:4]
LA0, LO0, LA1, LO1 = map(float, sys.argv[4:8])
os.makedirs(OUT, exist_ok=True)
VIALS = bool(os.environ.get('VIALS')); MODERNO = os.environ.get('ESTILO') == 'moderno'; HITO = os.environ.get('HITO', '').lower()      # barrio de bloques de los 60-70; edificio señalado por su nombre en OSM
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
if os.environ.get('CONTORNO'):      # un municipio entero por su límite real, no un recuadro
    zona0 = max(piezas(Polygon([plano(*q) for q in json.load(open(os.environ['CONTORNO']))]).buffer(0).intersection(zona0)), key=lambda p: p.area); zona0 = Polygon(zona0.exterior)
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
import mar as _mar; MARX = _mar.prepara(sys.modules[__name__])      # costa, dársenas y playas
AS = A.copy()
for _ in range(6):
    P = np.pad(AS, 1, 'edge'); AS = (P[:-2,1:-1]+P[2:,1:-1]+P[1:-1,:-2]+P[1:-1,2:]+4*P[1:-1,1:-1])/8
import cala, sal; cala.afina(sys.modules[__name__]); sal.afina(sys.modules[__name__])
import puentes; puentes.afina(sys.modules[__name__])      # pasos elevados: la tierra de debajo, excavada
Y0 = 0.0; Y0 = float(suelo(0, 0)); _ch = AS-Y0; COTA = (-12.0, 24.0) if not VIALS else (math.floor(float(_ch.min()))-3.0, math.ceil(float(_ch.max()-_ch.min()))+6.0)      # intervalo de alturas de la calle que guardan los mapas
# --- volúmenes
MONU = {'cathedral','church','chapel','palace','townhall','synagogue'}
bl, pa = [], []
for e in E:
    t = e.get('tags', {})
    if 'building' in t or 'building:part' in t or t.get('man_made') == 'tower':
        for p in polys(e):
            p = xz(p).buffer(0)
            if p.is_empty or not p.intersects(zona): continue
            if p.area < 60 and p.buffer(-.55).is_empty: continue      # recortes del Catastro de menos de 1,1 m de ancho: no son un edificio ni una azotea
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
if os.environ.get('ALT'):      # alturas láser del ICGC: cada edificio sin altura medida toma la suya, y si tiene cuerpos de alturas muy distintas se parte en ellos
    _z = np.load(os.environ['ALT']); _H = _z['h']; NV = []
    def _laser(xs, zs):
        n_ = -zs; e_ = xs*COSG+n_*SENG; o_ = -xs*SENG+n_*COSG; j = ((e_/KX+CLO-_z['lon0'])/_z['dlo']).astype(int); i = ((_z['lat1']-(o_/KY+CLA))/_z['dla']).astype(int)
        ok = (i >= 0) & (j >= 0) & (i < _H.shape[0]) & (j < _H.shape[1]); r = np.full(len(xs), np.nan); r[ok] = _H[i[ok], j[ok]]; return r
    for v in V:
        x0_, z0_, x1_, z1_ = v[0].bounds; X_, Z_ = [q.ravel() for q in np.meshgrid(np.arange(x0_+.5, x1_, 1.0), np.arange(z0_+.5, z1_, 1.0))]
        d_ = shapely.contains_xy(v[0].buffer(-.7), X_, Z_); X_, Z_ = X_[d_], Z_[d_]; h_ = _laser(X_, Z_); k_ = ~np.isnan(h_); X_, Z_, h_ = X_[k_], Z_[k_], h_[k_]
        if v[1] > .5 or 'height' in v[5] or len(h_) < 6 or np.median(h_) < 2.2: NV.append(v); continue
        lo_, hi_ = np.percentile(h_, [12, 92]); alto_ = Polygon()
        if hi_-lo_ > 6 and len(h_) > 150:
            um = (np.median(h_[h_ < (lo_+hi_)/2])+np.median(h_[h_ >= (lo_+hi_)/2]))/2; m_ = h_ > um
            alto_ = unary_union(shapely.box(X_[m_]-.52, Z_[m_]-.52, X_[m_]+.52, Z_[m_]+.52)).buffer(2, join_style='mitre').buffer(-4, join_style='mitre').buffer(2, join_style='mitre').simplify(1.6).intersection(v[0])
        if alto_.area > 60 and v[0].area-alto_.area > 60:
            for g_, sel in ((alto_, True), (v[0].difference(alto_), False)):
                for q_ in piezas(g_.buffer(-.5, join_style='mitre').buffer(.5, join_style='mitre'), 20): NV.append([q_, 0.0, float(np.median(h_[m_ == sel])), 0, 'flat']+v[5:])
            cuenta['edificios partidos por altura láser'] += 1
        else: NV.append([v[0], v[1], float(np.median(h_)), 0, 'flat']+v[5:]); cuenta['altura láser'] += 1
    V = NV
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
_ord = [v[0].simplify(.06).buffer(0) for v in suelo_v]; _ot = STRtree(_ord); base0 = []
for _iv, v in enumerate(suelo_v):
    q = _ord[_iv]; _ve = [_ord[j] for j in _ot.query(q, predicate='intersects') if j < _iv]      # solo los vecinos ya colocados
    if _ve: q = q.difference(unary_union(_ve))
    q = shapely.set_precision(q, .01)
    for r in piezas(q.buffer(-.12, join_style='mitre').buffer(.12, join_style='mitre'), 1.5):
        if v[2] > 4 and r.intersects(PAS):
            for c in piezas(r.intersection(PAS), 1): alto_v.append([c, PLANTA, v[2]] + v[3:]); cuenta['pasajes bajo edificio'] += 1
            for c in piezas(r.difference(PAS), 1): base0.append([c]+v[1:])
        else: base0.append([r]+v[1:])
# cota de cada edificio
cot = {}
def cota(v):
    k = v[6] if v[6] >= 0 else ('v', v[7])
    if k not in cot:
        g = bl[v[6]][0] if v[6] >= 0 else v[0]
        c = np.array(g.exterior.coords); cot[k] = float(np.median(suelo(c[:,0], c[:,1])))
    return cot[k]
def dato(v): return bl[v[6]][1] if v[6] >= 0 else v[5]
def templo(v): return 'basílica de la sagrada' in dato(v).get('name', '').lower()
MODERNOS = set(); PLZ = []
for v in base0+alto_v:
    y = cota(v); d = dato(v); v.append(y)
    n = (d.get('name', '')+' '+v[5].get('name', '')).lower()
    if HITO and HITO in n: MODERNOS.add(id(v)); v[3] = 0
    if 'art contemporani' in n and d.get('building') == 'museum': MODERNOS.add(id(v)); v[2] = max(v[2], 22.0); v[3] = 0
    v.append(id(v) not in MODERNOS and (d.get('building') in (MONU if not VIALS else {'cathedral','church','chapel'}) or v[5].get('building:part') in ('palace','chapel') or ('historic' in v[5] and not VIALS) or any(w in n for w in ('catedral',)+(() if VIALS else ('palau','casa de l'))+('capella','pont del','basílica de la sagrada')) or v[5].get('man_made') == 'tower'))
    v.append('catedral de la santa' in n)
base0 = [v for v in base0 if v[0].is_valid]
import iconos; iconos.prepara(sys.modules[__name__]) if VIALS else None      # antes de elegir obras y edificios abiertos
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
zona_r = zona; suelo_r = suelo; xz_r = xz; import vista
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
FA = max(1.0, zona.area/150000.0); print('tamaño', round(zona.area), 'm2 de juego · factor', round(FA, 1), '· lado', [round(q) for q in zona.bounds])
bt = STRtree([v[0] for v in base0]); topes = np.array([v[8]+v[2] for v in base0])
altos = unary_union([v[0] for v in alto_v]) if alto_v else Polygon()
def tope(pts):
    r = np.full(len(pts), -99.0); a, b = bt.query(shapely.points(pts), predicate='intersects'); np.maximum.at(r, a, topes[b]); return r
# --- acumulador de geometría
from array import array
G = collections.defaultdict(lambda: [array('f'), array('i'), array('f'), array('f')]); COL = collections.defaultdict(lambda: {'cajas': [], 'convexos': [], 'suelo': []})
def sec(x, z): return (math.floor(x/SEC), math.floor(z/SEC))
def add(k, vs, tri, col, uv=None):
    g = G[k]; o = len(g[0])//3; m_ = len(vs)
    if k[2].endswith('uv') or uv: g[3].extend([q for p in (uv or [(0.0, 0.0)]*m_) for q in p])
    g[0].extend([q for p in vs for q in p]); g[1].extend([q+o for p in tri for q in p]); g[2].extend([float(q) for q in (*col, 1.0)[:4]]*m_)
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
INST = collections.defaultdict(lambda: collections.defaultdict(list)); ROM = collections.defaultdict(list); tiendas = []; frentes = []; TOL = []
CAJAS = {'font_beure': (.34,1.1,.34), 'pilona': (.15,.9,.15), 'hidrant': (.22,.72,.22), 'bicing': (.5,1.0,1.7), 'marquesina': (4.3,2.55,1.4), 'fanal_gracia': (3.0,.48,1.2), 'boca_metro': (3.2,1.06,4.7), 'mupi': (1.34,2.6,.24), 'semaforo': (.16,3.5,.16), 'banderola': (.12,4.6,.12), 'senal': (.1,2.6,.1), 'barrera': (1.54,.83,.6), 'palet': (1.2,.15,1.0), 'ladrillos': (1.1,.72,.9), 'hormigonera': (.95,1.1,.95), 'e_caballo': (.12,.17,.08), 'e_gotica': (.9,1.7,.9), 'e_gato': (.13,.26,.2), 'e_ballena': (.7,.9,.9), 'e_toro': (.24,.38,.22), 'mesa': (.6,.74,.6), 'banco': (1.9,.47,.5), 'buzon': (.46,1.3,.46), 'quiosco': (2.7,2.46,1.9), 'contenedor': (1.5,1.45,1.0), 'jardinera': (1.5,.54,.5), 'puesto': (2.8,.88,1.3), 'flores': (1.8,.6,.9), 'fruta': (1.8,.75,.9), 'fuente': (2.4,.62,2.4), 'platano': (.36,3.4,.36), 'pino': (.36,3.6,.36), 'naranjo': (.9,.62,.9), 'palmera': (.36,7.4,.36), 'aparcabici': (1.9,.8,.75), 'armario': (.52,1.12,.43), }
_c = lambda L, w, hb, H, lu, za: [((0, .55*hb+.05, 0), (w*2, hb*.88, L-.1)), ((0, (hb+H)/2, (lu+za)/2-.05), (w*1.62, H-hb+.02, (lu-za)*.72))]
COCHES = {'a4': [((0, .58, 0), (1.76, .72, 4.5)), ((0, 1.17, -.55), (1.36, .48, 2.55))], 'a4b': [((0, .58, 0), (1.76, .72, 4.5)), ((0, 1.17, -.55), (1.36, .48, 2.55))], 'turismo': _c(4.05, .87, .92, 1.46, .92, -1.1), 'ranchera': _c(4.45, .90, .92, 1.55, 1.05, -1.72), 'taxi': [((0, .58, 0), (1.76, .72, 4.5)), ((0, 1.17, -.55), (1.36, .48, 2.55))], 'furgoneta': [((0, .55, 0), (1.9, .95, 4.8)), ((0, 1.5, -.55), (1.75, .98, 3.6))], 'moto': [((0, .5, -.05), (.4, .85, 1.7))], 'coche_tapado': [((0, .5, 0), (1.8, .95, 4.4)), ((0, 1.15, -.1), (1.5, .55, 2.2))], 'drac': [((.05, .75, .2), (1.0, .9, 2.6)), ((.12, 1.2, 2.2), (.7, .7, 1.1)), ((.3, .5, -1.9), (.55, .5, 2.0))]}
def pon(nom, x, z, n, y=None, e=1.0, col=(1,1,1), capa='ambiente'):
    """Pieza repetida del mobiliario (props.py): su cara mira hacia n."""
    y = float(suelo(x, z)) if y is None else y; yaw = math.atan2(n[0], n[1]); s_ = sec(x, z); INST[s_][nom].append([round(q, 3) for q in (x, y, z, yaw, e, *col)])
    if nom in COCHES:
        for (x_, y_, z_), t in COCHES[nom]: c_ = (x+math.cos(yaw)*x_*e+math.sin(yaw)*z_*e, z-math.sin(yaw)*x_*e+math.cos(yaw)*z_*e); COL[sec(*c_)]['cajas'].append([capa]+[round(q, 3) for q in (c_[0], y+y_*e, c_[1], *(q*e for q in t), yaw)])
    if nom in CAJAS: t = CAJAS[nom]; COL[s_]['cajas'].append([capa]+[round(q, 3) for q in (x, y+t[1]*e/2, z, t[0]*e, t[1]*e, t[2]*e, yaw)])
    if nom == 'sombrilla':      # el poste es sólido y la lona devuelve el salto, como un toldo
        COL[s_]['cajas'].append([capa]+[round(q, 3) for q in (x, y+1.2*e, z, .08, 2.4*e, .08, 0)]); TOL.append([x, z, y+2.56*e, 2.3*e, 2.3*e, s_])
    est['mobiliario: '+nom] += 1
def rompe(x, y, z, t, clase, giro): ROM[sec(x, z)].append([round(q, 3) for q in (x, y, z, *t)]+[clase, round(giro, 3)])
est = collections.Counter()
CU = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
CI = [(0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),(3,6,2),(3,7,6),(0,4,7),(0,7,3),(1,2,6),(1,6,5)]
def caja(capa, niv, mat, c, t, u, col=(1,1,1), choca=False, ver=True, n=None, sin=()):
    """Caja: centro, tamaño (a lo largo de u, alto, a lo ancho), u = dirección horizontal unitaria."""
    ux, uz = u; s = sec(c[0], c[2]); hx, hy, hz = t[0]/2, t[1]/2, t[2]/2
    if ver:
        vs = [(c[0]+a*hx*ux-d*hz*uz, c[1]+b*hy, c[2]+a*hx*uz+d*hz*ux) for a, b, d in CU]
        ci = CI
        if n is not None:      # pegada a la pared: la cara de atrás no se ve; un panel fino solo enseña el frente
            f = 1 if -uz*n[0]+ux*n[1] > 0 else -1; fr = [t_ for t_ in CI if all(CU[i][2] == f for i in t_)]
            ci = fr if t[2] <= .085 else [t_ for t_ in CI if not all(CU[i][2] == -f for i in t_)]
        elif niv == 'fino': ci = [t_ for t_ in CI if len({CU[i][1] for i in t_}) > 1]
        if sin: ci = [t_ for t_ in ci if not any(all(CU[i][1] == q_ for i in t_) for q_ in sin)]      # caras de arriba (1) o de abajo (-1) que quedan tapadas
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
def cable(capa, a, b, y, mat='hierro', r=.018, choca=True):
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
COMT, COMK = None, []
if len(sys.argv) > 9 and os.path.exists(sys.argv[9]):      # comercios reales de OSM: su sitio y su clase (el nombre no se usa)
    TIPO = {'restaurant':16,'gift':17,'clothes':18,'cafe':2,'ice_cream':11,'bar':14,'pub':14,'shoes':8,'books':4,'art':20,'chocolate':10,'confectionery':21,'perfumery':22,'optician':23,'bank':24,'bag':18,'pharmacy':1,'bakery':0,'convenience':25,'supermarket':25,'greengrocer':6,'stationery':27,'sports':28,'hairdresser':9,'jewelry':26,'fashion_accessories':26,'pottery':13,'florist':3,'furniture':29,'interior_decoration':29,'wine':5,'alcohol':5,'antiques':12}; pt = []
    for e in json.load(open(sys.argv[9]))['elements']:
        k = e['tags'].get('shop') or e['tags'].get('amenity')
        if k in TIPO: pt.append(xz(Point(*plano(e['lat'], e['lon'])))); COMK.append(TIPO[k])
    COMT = STRtree(pt); print('comercios reales', len(pt))
# color real de cada azotea, leído de la foto aérea vertical (mediana de lo que cae dentro de su planta, sin sombras ni plantas)
_OR = np.load(os.environ['ORTO']) if os.environ.get('ORTO') else None; _OI = _OR['im'] if _OR is not None else None; _TC = {}
def color_techo(p, id_):
    if _OI is None: return None
    if id_ in _TC: return _TC[id_]
    x0_, z0_, x1_, z1_ = p.bounds; X_, Z_ = np.meshgrid(np.arange(x0_+.6, x1_, .7), np.arange(z0_+.6, z1_, .7)); q = p.buffer(-.7); q = p if q.is_empty else q; k = shapely.contains_xy(q, X_.ravel(), Z_.ravel()); x, n = X_.ravel()[k], -Z_.ravel()[k]; c = None
    if len(x) > 5:
        e_ = x*COSG+n*SENG; no = -x*SENG+n*COSG; j = ((e_/KX+CLO-float(_OR['lon0']))/float(_OR['dlo'])).astype(int); i = ((float(_OR['lat1'])-(no/KY+CLA))/float(_OR['dla'])).astype(int); ok = (i >= 0) & (j >= 0) & (i < _OI.shape[0]) & (j < _OI.shape[1]); P_ = _OI[i[ok], j[ok]].astype(float)
        if len(P_) > 5:
            lu = P_.mean(1); v_ = P_[(lu > 62) & (lu < 238) & ~((P_[:, 1] > P_[:, 0]*1.02) & (P_[:, 1] > P_[:, 2]*1.08))]; P_ = v_ if len(v_) > 5 else P_; c = np.median(P_, 0)/255.; c = tuple(float(q) for q in np.clip((c**2.2*.62)**(1/1.45), .02, 1))
    _TC[id_] = c; return c
# fachadas de edificios conocidos: su color de verdad (a ojo, de memoria; los demás llevan un tono habitual del Eixample)
FACHADA = {'casa batlló': (.66,.76,.76), 'casa amatller': (.90,.70,.60), 'casa lleó morera': (.90,.85,.74), 'casa enric batlló': (.80,.58,.44), 'casa calvet': (.86,.76,.58), 'casa malagrida': (.86,.81,.72), 'casa pia batlló': (.80,.70,.56), 'casa pich i pon': (.96,.94,.88), 'edifici de la unión y el fénix español': (.88,.85,.78), 'palace hotel barcelona': (.93,.88,.78), 'majestic hotel & spa': (.94,.91,.83), 'movistar': (.83,.81,.76), "edifici històric de la universitat de barcelona": (.86,.77,.62), 'seminari major': (.80,.62,.48), 'teatre coliseum': (.84,.79,.70), 'torre urquinaona': (.46,.44,.43), 'casa elizalde': (.88,.82,.70), 'mandarin oriental': (.93,.91,.86), 'banco español de crédito (banesto)': (.86,.84,.78), 'casa bonet': (.90,.86,.76), 'casa mulleras': (.91,.87,.77), 'cotton house hotel, autograph collection': (.92,.88,.80), 'casa granell': (.84,.72,.58), 'escolàpies llúria': (.78,.60,.46), 'renaissance barcelona hotel': (.70,.70,.70)}
EIX = [(.90,.84,.70),(.88,.80,.64),(.93,.89,.80),(.84,.77,.64),(.87,.74,.58),(.90,.86,.78),(.80,.76,.69),(.86,.68,.54),(.92,.85,.68),(.82,.82,.76),(.89,.79,.70),(.78,.70,.58)]
def tono(v):
    if VIALS:
        nm = (v[5].get('name') or (bl[v[6]][1].get('name') if v[6] >= 0 else '') or '').lower()
        if nm in FACHADA: est['fachadas con su color propio'] += 1; return FACHADA[nm]
        return EIX[(v[6]*7+3 if v[6] >= 0 else v[7]) % len(EIX)]
    return TONOS[v[6]%len(TONOS) if v[6] >= 0 else v[7]%len(TONOS)]
TONOS = [(.93,.86,.72),(.89,.75,.52),(.91,.76,.64),(.86,.78,.64),(.95,.92,.85),(.80,.76,.68),(.77,.79,.70),(.84,.66,.50),(.92,.82,.62)]
PERS = [(.17,.36,.25),(.40,.24,.13),(.22,.34,.32),(.46,.31,.17)]
# --- tejados inclinados
def tejado(v, y):
    p, rh, rs = v[0], v[3], v[4]; mat = 'piedra' if (v[10] and rs == 'pyramidal') or templo(v) else 'teja'
    r = p.minimum_rotated_rectangle; q = np.array(r.exterior.coords)[:4]
    l0, l1 = np.linalg.norm(q[1]-q[0]), np.linalg.norm(q[2]-q[1])
    if l0 < l1: q = np.roll(q, -1, axis=0); l0, l1 = l1, l0
    c = q.mean(0); u = (q[1]-q[0])/l0; w = np.array([-u[1], u[0]]); hl, hw = l0/2, l1/2; F = 60
    if rs == 'gabled_t': u, w, hl, hw, rs = w, -u, hw, hl, 'gabled'
    seg = lambda a, b: LineString([a-(b-a)*0, b])
    if rs == 'gabled':
        cor = [LineString([c-u*F, c+u*F])]; f = lambda P: rh*(1-np.abs((P-c)@w)/hw)
    elif rs == 'hipped':
        cor = [LineString([c-u*F, c+u*F])]+[LineString([k, k+(s*u+t*w)*F]) for k, s, t in ((c-u*hl-w*hw,1,1),(c-u*hl+w*hw,1,-1),(c+u*hl-w*hw,-1,1),(c+u*hl+w*hw,-1,-1))]
        f = lambda P: rh*np.clip(np.minimum(1-np.abs((P-c)@w)/hw, (hl-np.abs((P-c)@u))/hw), 0, 1)
    else:   # pyramidal, dome y otros: abanico al centro
        ce = np.array(p.centroid.coords[0]); ring = np.array(p.exterior.coords)[:-1]; cap = [1.0, .94, .84, .69, .49, .27, .07] if templo(v) else [1.0, 0.0] if rs != 'dome' else [math.cos(a) for a in np.linspace(0, math.pi/2, 6)]
        hs = [rh*k for k in (0, .2, .4, .6, .78, .92, 1)] if templo(v) else [0, rh] if rs != 'dome' else [rh*math.sin(a) for a in np.linspace(0, math.pi/2, 6)]
        s = sec(*ce); ccw = Polygon(ring).exterior.is_ccw; n = len(ring)
        for k in range(len(cap)-1):
            A_, B_ = ce+(ring-ce)*cap[k], ce+(ring-ce)*cap[k+1]
            vs = [(a[0], y+hs[k], a[1]) for a in A_]+[(b[0], y+hs[k+1], b[1]) for b in B_]; tr = []
            for i in range(n):
                j = (i+1)%n; t1 = [(i, n+i, j), (j, n+i, n+j)]; tr += t1 if not ccw else [(a, c_, b) for a, b, c_ in t1]
            # orientación por comprobación directa (hacia fuera)
            a, b, c_ = [np.array(vs[q_]) for q_ in tr[0]]; nn = np.cross(b-a, c_-a)
            if nn @ (a-np.array([ce[0], y, ce[1]])) < 0: tr = [(a, c2, b) for a, b, c2 in tr]
            add((s, 'real', 'base', 'calado' if v[10] and rh > 12 else mat), vs, tr, (.96,.84,.66) if templo(v) else (1,1,1))
        if v[10] and rh > 3:      # aristas con frondas y remate
            for a in ring:
                nd = int(rh/1.15)
                for k in range(nd): f = k/nd; q_ = a+(ce-a)*f; prisma('estimado', 'detalle', 'piedra', (q_[0], y+rh*f, q_[1]), .30*(1-f*.6), .10, .62, 4)
            prisma('estimado', 'detalle', 'piedra', (ce[0], y+rh-1.0, ce[1]), .35, .5, 1.0, 8); prisma('estimado', 'detalle', 'piedra', (ce[0], y+rh, ce[1]), .3, .03, 2.6, 6); caja0('estimado', 'detalle', 'hierro', (ce[0], y+rh+3.0, ce[1]), (.9, .1, .1), (1.0, 0.0)); caja0('estimado', 'detalle', 'hierro', (ce[0], y+rh+3.0, ce[1]), (.1, 1.8, .1), (1.0, 0.0))
        if templo(v):      # la aguja es curva: el choque sigue la curva por tramos
            for k in range(len(cap)-1): choque('real', [((ce+(a-ce)*cap[k+j])[0], y+hs[k+j]-(.3 if k+j == 0 else 0), (ce+(a-ce)*cap[k+j])[1]) for a in ring for j in (0, 1)])
            return lambda P: np.zeros(len(P))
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
        ct_ = color_techo(p, id(v)) if VIALS and mat == 'teja' else None; ct_ = tuple(min(1.0, q_*.95/max(ct_)) for q_ in ct_) if ct_ else (1,1,1)      # el tono de la teja, el de la foto aérea
        add((s, 'real', 'base', mat), [(a[0], y+max(b, 0), a[1]) for a, b in zip(vv, h)], tr, ct_)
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
    if YB is not None: col = (*col[:3], (YB-COTA[0])/COTA[1])      # cota de la planta baja: el sombreador oscurece bajo cada cornisa
    """Paño vertical que mira hacia n."""
    s = sec((a[0]+b[0])/2, (a[1]+b[1])/2); vs = [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1b, b[1]), (a[0], y1a, a[1])]
    nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)]
    add((s, capa, 'base', mat), vs, t, col)
def arco(u, m, y, w, h, n, mat, sal, col, niv='detalle', pan='vitral'):
    """Ventana ojival en relieve: hueco oscuro y dos dovelas."""
    c = (m[0]+n[0]*.02, m[1]+n[1]*.02)
    caja('estimado', niv, pan, (c[0], y+h*.38, c[1]), (w, h*.76, .06), u, (random.random(), random.random(), 1), n=n)
    for s in (-1, 1):
        caja('estimado', niv, mat, (c[0]+u[0]*s*(w/2+.08), y+h*.38, c[1]+u[1]*s*(w/2+.08)), (.16, h*.76, sal), u, col, n=n)
        p = [(s*w/2, h*.76), (s*(w/2+.16), h*.76), (0, h+.16), (0, h)]; sc_ = sec(*c); o = sal/2
        vs = [(m[0]+u[0]*a+n[0]*o, y+b, m[1]+u[1]*a+n[1]*o) for a, b in p]; t = [(0,1,2),(0,2,3)]
        nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0]))
        if nn[0]*n[0]+nn[2]*n[1] < 0: t = [(a_, c_, b_) for a_, b_, c_ in t]
        add((sc_, 'estimado', niv, mat), vs, t, col)
        vs = [(m[0]+u[0]*a+n[0]*.05, y+b, m[1]+u[1]*a+n[1]*.05) for a, b in ((-w/2, h*.76), (w/2, h*.76), (0, h))]
    nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0]))
    add((sec(*c), 'estimado', niv, pan), vs, [(0,1,2)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1)], (1,1,1))
def lib_ropa(v): return not v[9]
PASEO = Polygon(); _np = os.environ.get('PASEO')
_PEJE = unary_union([deforma(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])), 4) for e in E if e['type'] == 'way' and e.get('tags', {}).get('name') == _np and e['tags'].get('highway') in ('living_street', 'pedestrian') and len(e['geometry']) > 1]) if _np else Polygon()
def fachada(v, a, b, u, n, L, y0, yb, top, col, mat, libre):
    """Elementos agarrables de la fachada entre yb (primer punto visible) y top."""
    y = v[8]; m = lambda s, d=0.0: (a[0]+u[0]*s+n[0]*d, a[1]+u[1]*s+n[1]*d)
    _sinf = _np is not None and _PEJE.distance(Point(a)) > 45      # lejos del paseo, balcones sin barrote a barrote: el mapa de La Rambla es muy denso
    caja = lambda *a_, **k_: None if (_sinf and a_[1] == 'fino') else caja0(*a_, n=n if a_[1] != 'fino' else None, **k_)
    monu, cate = v[9], v[10]; k0 = max(1, math.ceil((yb-y+.3)/PLANTA)); ks = [k for k in range(k0, 40) if y+k*PLANTA < top-.8]
    if SOLO_BAJO: ks = []      # solo los comercios y portales: el resto lo pone eixample.py
    H = top-yb
    if id(v) in MODERNOS:       # museo moderno: paños blancos, bandas de vidrio corridas y lamas horizontales (que además se agarran)
        PM = 4.4; nk = max(1, int((top-y)//PM))
        for k in range(nk+1):
            yk = y+k*PM
            if yb-.2 < yk < top-.3: c = m(L/2, .22); caja('estimado', 'detalle', 'blanco', (c[0], yk, c[1]), (L, .16, .46), u, (1,1,1), True)
            if k < nk and L > 5 and yk+3.6 < top and yk+1.0 > yb:
                c = m(L/2, .04); cuadro('estimado', 'detalleuv', 'aparador', (c[0], yk+2.35, c[1]), L-1.2, 3.1, u, n, ((2+4*random.randrange(9)+.5)/40, random.random(), (L-1.2)/3.2))
                for s_ in np.arange(.6, L-.5, 2.4): c = m(s_, .08); caja('estimado', 'detalle', 'blanco', (c[0], yk+2.35, c[1]), (.10, 3.1, .18), u)
        c = m(L/2, .15); caja('estimado', 'detalle', 'blanco', (c[0], top-.11, c[1]), (L+.1, .22, .34), u, (1,1,1), True); est['fachadas del museo'] += 1
        return
    if MODERNO and not monu:    # bloque de pisos: ventanas apaisadas, balcones de losa con baranda maciza y toldos verdes
        nb = max(1, int(L//3.4)); tol = (.13,.34,.20) if v[7] % 3 else (.40,.33,.20)
        c = m(L/2, .10); caja('estimado', 'detalle', 'piedra', (c[0], top-.10, c[1]), (L+.1, .20, .26), u, (1,1,1), True)
        for k in ks:
            yk = y+k*PLANTA
            if yk+2.6 > top: continue
            c = m(L/2, .05); caja('estimado', 'detalle', 'piedra', (c[0], yk-.06, c[1]), (L, .16, .10), u, (.9,.9,.88))
            for i in range(nb):
                s_ = L*(i+.5)/nb
                if i % 2 == 0 and libre > 3 and L > 4:
                    c = m(s_, .55); caja('estimado', 'detalle', 'piedra', (c[0], yk, c[1]), (2.7, .16, 1.1), u, (1,1,1), True); c = m(s_, 1.05); caja('estimado', 'detalle', 'pintada', (c[0], yk+.58, c[1]), (2.7, .96, .07), u, (.72,.70,.66), True); est['balcones'] += 1
                    for q in (-1.32, 1.32): c = m(s_+q, .55); caja('estimado', 'detalle', 'pintada', (c[0], yk+.58, c[1]), (.06, .96, 1.0), u, (.72,.70,.66), True)
                    c = m(s_, .03); cuadro('estimado', 'detalleuv', 'ventana', (c[0], yk+1.18, c[1]), 1.9, 2.1, u, n, (random.random(), random.random(), 1.0))
                    if random.random() < .45: c = m(s_, .12); cuadro('estimado', 'detalleuv', 'tela', (c[0], yk+2.05, c[1]), 2.5, 1.0, u, n, tol, inc=.95); est['toldos'] += 1
                else:
                    c = m(s_, .03); cuadro('estimado', 'detalleuv', 'ventana', (c[0], yk+1.55, c[1]), 1.5, 1.3, u, n, (random.random(), random.random(), .6)); c = m(s_, .10); caja('estimado', 'detalle', 'piedra', (c[0], yk+.85, c[1]), (1.75, .09, .22), u, (1,1,1), True); est['ventanas'] += 1
        return
    for k in ks:   # imposta corrida en cada planta
        c = m(L/2, .11); caja('estimado', 'detalle', 'piedra', (c[0], y+k*PLANTA-.07, c[1]), (L, .14, .24), u, col if not monu else (1,1,1), True); est['impostas'] += 1
    c = m(L/2, .15); caja('estimado', 'detalle', 'piedra', (c[0], top-.11, c[1]), (L+.1, .22, .34), u, (1,1,1), True)
    if cate:       # gótico: contrafuertes con pináculo, ventanales altos, arquería ciega y barandilla calada
        torre = v[2] > 34; nb = max(1, round(L/(3.4 if torre else 6.0))); pas = L/nb
        for y_ in np.arange(yb+3.3, top-1.2, 3.4): c = m(L/2, .09); caja('estimado', 'detalle', 'piedra', (c[0], y_, c[1]), (L, .12, .18), u, (1,1,1), True)
        for i in range(nb+1):
            s = min(max(i*pas, .45), L-.45); an, sa = (.55, .4) if torre else (.95, .85); hh = H*.97 if torre else H*.90
            c = m(s, sa/2); caja('estimado', 'detalle', 'piedra', (c[0], yb+hh/2, c[1]), (an, hh, sa), u, (1,1,1), True); est['contrafuertes'] += 1
            if not torre:
                for f in (.42, .72): c = m(s, sa+.12); caja('estimado', 'detalle', 'piedra', (c[0], yb+hh*f, c[1]), (an+.18, .22, .42), u, (1,1,1), True)
            c = m(s, sa*.5); prisma('estimado', 'detalle', 'piedra', (c[0], yb+hh, c[1]), an*.55, an*.5, 1.6, 4); prisma('estimado', 'detalle', 'piedra', (c[0], yb+hh+1.6, c[1]), an*.62, .03, 3.6, 4)
            for k in range(4):      # frondas del pináculo
                rr = an*.55*(1-k/4.6); q_ = yb+hh+1.9+k*.75; caja0('estimado', 'fino', 'piedra', (c[0], q_, c[1]), (rr*2+.22, .11, .11), u); caja0('estimado', 'fino', 'piedra', (c[0], q_, c[1]), (rr*2+.22, .11, .11), n)
        for i in range(nb):
            s = pas*(i+.5); wv = min(2.1, pas*.40) if not torre else min(1.15, pas*.42)
            if torre: zs = [(top-9.5, 7.0)]+([(yb+H*.35, 5.0)] if H > 24 else [])
            else: zs = [(yb+max(1.2, H*.26), min(9.5, H*.50))] if H > 7 else [(yb+H*.3, H*.45)]
            for z_, hv in zs:
                if z_ < yb+.3 or wv < .5: continue
                arco(u, m(s), z_, wv, hv, n, 'piedra', .42, (1,1,1)); arco(u, m(s, .0), z_, wv+.5, hv+.35, n, 'piedra', .24, (1,1,1)); est['ventanales góticos'] += 1
                for q in ((0,) if wv < 1.4 else (-wv/6, wv/6)): c = m(s+q, .10); caja('estimado', 'detalle', 'piedra', (c[0], z_+hv*.38, c[1]), (.09, hv*.76, .12), u)
                for f in (.36, .74): c = m(s, .10); caja('estimado', 'detalle', 'piedra', (c[0], z_+hv*f, c[1]), (wv, .10, .12), u)
                if not torre: c = m(s, .2); caja('estimado', 'detalle', 'piedra', (c[0], z_-.1, c[1]), (wv+.6, .16, .4), u, (1,1,1), True)
        if H > 7:       # arquería ciega bajo la cornisa
            na = max(1, int(L/.95))
            for i in range(na): c = m(L*(i+.5)/na, .06); caja('estimado', 'fino', 'piedra', (c[0]+u[0]*L/na*.5, top-1.15, c[1]+u[1]*L/na*.5), (.14, 1.0, .14), u); caja('estimado', 'fino', 'piedra', (c[0], top-.62, c[1]), (L/na, .16, .20), u)
        return
    if monu:       # palacio gótico catalán: portal adovelado, ventanas coronelas y galería alta
        cla = 'vitral' if dato(v).get('building') in ('church', 'chapel') or 'capella' in dato(v).get('name', '').lower() else 'vitral_n'; nk = len(ks)
        if yb-y < .8 and L > 4.5:
            for s in (np.arange(L/2, L/2+.1) if L < 16 else np.arange(6, L-4, 13.0)):
                R0, R1, hp = 1.25, 2.15, 1.5; c = m(s, .05); caja('estimado', 'detalle', 'madera_v', (c[0], y0+(hp+R0*.8)/2, c[1]), (R0*2, hp+R0*.8, .10), u, (.7,.5,.36))
                for sg in (-1, 1): c = m(s+sg*(R0+R1)/2, .10); caja('estimado', 'detalle', 'piedra', (c[0], y0+hp/2, c[1]), (R1-R0, hp, .20), u, (1,1,1), True)
                for k in range(13):
                    a0, a1 = math.pi*(k+.06)/13, math.pi*(k+.94)/13; P_ = [(R0, a0), (R1, a0), (R1, a1), (R0, a1)]; vs = [(*(lambda q: (q[0], y0+hp+r_*math.sin(a_), q[1]))(m(s+r_*math.cos(a_), .19)),) for r_, a_ in P_]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); g_ = .86+.14*((k*7)%5)/4; add((sec(vs[0][0], vs[0][2]), 'estimado', 'detalle', 'piedra'), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], (g_, g_, g_))
                est['portales adovelados'] += 1
        for q_, k in enumerate(ks):
            yk = y+k*PLANTA
            if yk+2.9 > top: continue
            ult = q_ == nk-1 and nk > 1; pas = 1.5 if ult else 4.2 if q_ == 0 else 3.3; nv = max(1, int((L-.8)//pas)); c = m(L/2, .10); caja('estimado', 'detalle', 'piedra', (c[0], yk+.62, c[1]), (L, .13, .20), u, (1,1,1), True)
            for i in range(nv):
                s = L*(i+.5)/nv
                if ult: arco(u, m(s), yk+.75, min(1.0, L/nv*.68), 1.75, n, 'piedra', .22, (1,1,1), pan=cla); est['arcos de galería'] += 1
                elif q_ == 0 and L > 4:
                    for g_ in (-.62, 0, .62): arco(u, m(s+g_), yk+.75, .48, 1.95, n, 'piedra', .22, (1,1,1), pan=cla)
                    for g_ in (-.31, .31): c = m(s+g_, .10); prisma('estimado', 'detalle', 'piedra', (c[0], yk+.78, c[1]), .055, .055, 1.4, 6)
                    c = m(s, .12); caja('estimado', 'detalle', 'piedra', (c[0], yk+2.95, c[1]), (2.4, .12, .22), u, (1,1,1), True); est['ventanas coronelas'] += 1
                else:
                    c = m(s, .03); cuadro('estimado', 'detalleuv', 'ventana', (c[0], yk+1.55, c[1]), 1.0, 1.6, u, n, (random.random(), random.random(), .75))
                    for g_ in (-.6, .6): c = m(s+g_, .06); caja('estimado', 'detalle', 'piedra', (c[0], yk+1.55, c[1]), (.2, 1.7, .14), u)
                    c = m(s, .06); caja('estimado', 'detalle', 'piedra', (c[0], yk+2.45, c[1]), (1.4, .22, .16), u)
        return
    nv = max(1, int(L//2.7)); per = PERS[v[7]%4]
    if L > 3:       # bajantes y cables que cruzan la fachada
        c = m(.18, .07); caja('estimado', 'detalle', 'hierro', (c[0], (yb+top)/2, c[1]), (.10, top-yb, .10), u, (1,.8,.6))
        for k in ks[:4]: c = m(L/2, .03); caja('estimado', 'fino', 'hierro', (c[0], y+k*PLANTA-.22-.05*(k%2), c[1]), (L, .025, .03), u)
    ult = max(ks) if ks else 0; tip = (v[6]*3+1) % 7 if v[6] >= 0 else v[7] % 7; pcol = [(.20,.42,.28),(.42,.27,.15),(.72,.60,.38),(.24,.40,.38)][tip % 4]
    corr = L > 4 and libre > 4 and tip % 3 == 0 and 1 in ks and y+PLANTA+2.7 < top
    if corr:       # balcón corrido del principal
        yk = y+PLANTA; c = m(L/2, .36); caja('estimado', 'detalle', 'piedra', (c[0], yk+.02, c[1]), (L-.5, .15, .72), u, (1,1,1), True); c = m(L/2, .68); caja('estimado', 'detalle', 'hierro', (c[0], yk+1.05, c[1]), (L-.5, .05, .09), u); caja('estimado', 'detalle', 'hierro', (c[0], yk+.6, c[1]), (L-.5, .95, .05), u, choca=True, ver=False); est['balcones corridos'] += 1
        for q in np.arange(.35, L-.3, .16): c = m(q, .68); caja('estimado', 'fino', 'hierro', (c[0], yk+.57, c[1]), (.022, .92, .022), u)
        for q in np.arange(.7, L-.3, 1.4): c = m(q, .30); caja('estimado', 'detalle', 'piedra', (c[0], yk-.16, c[1]), (.16, .24, .5), u)
    for i in range(nv):
        s = L*(i+.5)/nv
        for k in ks:
            yk = y+k*PLANTA
            if yk+2.7 > top: continue
            alta = k == ult and len(ks) > 2; bal = not alta and libre > 2.4; d = .46 if libre > 4 else .34; q0 = random.random()
            if corr and k == 1: d = .70
            elif bal:
                c = m(s, d/2); caja('estimado', 'detalle', 'piedra', (c[0], yk+.03, c[1]), (1.42, .10, d), u, (1,1,1), True); est['balcones'] += 1; c = m(s, d-.03)
                caja('estimado', 'detalle', 'hierro', (c[0], yk+1.02, c[1]), (1.42, .04, .08), u); caja('estimado', 'detalle', 'hierro', (c[0], yk+.58, c[1]), (1.42, .95, .05), u, choca=True, ver=False); caja('estimado', 'detalle', 'hierro', (c[0], yk+.16, c[1]), (1.42, .03, .04), u)
                for q in np.linspace(-.68, .68, 11): caja('estimado', 'fino', 'hierro', (c[0]+u[0]*q, yk+.58, c[1]+u[1]*q), (.02, .88, .02), u)
                for q in (-.70, .70): c2 = m(s+q, d/2); caja('estimado', 'detalle', 'hierro', (c2[0], yk+.58, c2[1]), (.03, .95, d), u, choca=True, ver=False); caja('estimado', 'detalle', 'hierro', (c2[0], yk+1.02, c2[1]), (.04, .04, d), u); caja('estimado', 'fino', 'hierro', (c2[0], yk+.58, c2[1]), (.02, .88, .02), u)
            if alta: yv, hv, wv = yk+1.15, 1.05, .82
            elif bal or (corr and k == 1): yv, hv, wv = yk+.08, 2.42, .92
            else: yv, hv, wv = yk+.95, 1.5, .88
            if not (bal or (corr and k == 1)): c = m(s, .12); caja('estimado', 'detalle', 'piedra', (c[0], yv-.05, c[1]), (wv+.34, .10, .24), u, (1,1,1), True); est['ventanas'] += 1
            c = m(s, .03); cuadro('estimado', 'detalleuv', 'ventana', (c[0], yv+hv/2, c[1]), wv, hv, u, n, (random.random(), random.random(), hv/2.2))
            for q in (-wv/2-.07, wv/2+.07): c = m(s+q, .035); caja('estimado', 'detalle', 'piedra', (c[0], yv+hv/2, c[1]), (.14, hv, .09), u)
            c = m(s, .05); caja('estimado', 'detalle', 'piedra', (c[0], yv+hv+.09, c[1]), (wv+.30, .18, .12), u)
            if tip in (1, 4):      # porticones de librillo recogidos
                for q in (-wv/2-.30, wv/2+.30): c = m(s+q, .05); caja('estimado', 'detalle', 'pintada', (c[0], yv+hv/2, c[1]), (.30, hv, .06), u, per)
            elif q0 < .62:         # persiana de cordel, unas bajadas y otras echadas por fuera de la barandilla
                f = random.choice((.35, .55, .8)); c = m(s, .07)
                if bal and f > .5 and random.random() < .6:
                    y1 = yv+hv; y2 = yk+1.04; add((sec(c[0], c[1]), 'estimado', 'detalleuv', 'persianeta'), [(*(lambda q: (q[0], a, q[1]))(m(s+e*wv/2, o)),) for e, a, o in ((-1, y1, .08), (1, y1, .08), (1, y2, d+.03), (-1, y2, d+.03))], [(0,1,2),(0,2,3)], pcol, [(0,0),(1,0),(1,1.5),(0,1.5)]); c = m(s, d+.03); cuadro('estimado', 'detalleuv', 'persianeta', (c[0], y2-.28, c[1]), wv, .56, u, n, pcol, (0, 0, 1, .55))
                else: cuadro('estimado', 'detalleuv', 'persianeta', (c[0], yv+hv-hv*f/2, c[1]), wv, hv*f, u, n, pcol, (0, 0, 1, hv*f))
                c = m(s, .09); caja('estimado', 'detalle', 'pintada', (c[0], yv+hv-.04, c[1]), (wv, .13, .13), u, pcol); est['persianas de cordel'] += 1
            if bal:
                if q0 < .30: c = m(s, d-.02); pon('colgante', c[0], c[1], n, yk+.75, .8, random.choice([(.9,.2,.3),(.95,.5,.75),(.98,.8,.3),(.9,.9,.95)]))
                elif q0 < .50:
                    for g_ in (-.45, .42): c = m(s+g_, d*.6); pon('maceta', c[0], c[1], n, yk+.08, .9, random.choice([(.9,.2,.2),(.95,.7,.2),(.85,.4,.8)]))
                elif q0 > .88: c = m(s, d+.06); pon('ropa', c[0], c[1], n, yk+.98, .8)
            elif q0 < .10: c = m(s+.1, 0); pon('clima', c[0], c[1], n, yv-1.02, .8)
        if yb-y < .8 and top-y > 3:    # planta baja: tienda con escaparate, rótulo y toldo, o portal
            w = min(L/nv-.5, 3.2); ti = (v[7]*3+i*5) % 16; ce = lambda o: m(s, o); near = COMT.query_nearest(Point(ce(1)), max_distance=11) if COMT is not None else []
            if len(near): ti = COMK[near[0]]; est['tiendas con tipo real'] += 1
            for q in ((-L/nv/2+.17, L/nv/2-.17) if i == 0 else (L/nv/2-.17,)): c = m(s+q, .06); caja('estimado', 'detalle', 'montjuic', (c[0], y0+1.5, c[1]), (.42, 3.1, .13), u)
            if w > 1.7 and libre > 3 and random.random() < .06:      # cerrada: persianas pintadas
                np_ = max(1, int(w//1.08)); [pon('persiana', *ce2, n, y0) for q in range(np_) for ce2 in [m(s+(q-(np_-1)/2)*1.08, .02)]]; c = m(s, .06); caja('estimado', 'detalle', 'piedra', (c[0], y0+2.6, c[1]), (w+.2, .3, .24), u, (1,1,1), True); est['tiendas cerradas'] += 1
            elif w > 1.7 and (i+v[7]) % 3 != 2 and libre > 3:
                c = ce(.03); cuadro('estimado', 'detalleuv', 'aparador', (c[0], y0+1.28, c[1]), w, 2.3, u, n, (({0:0,6:0,10:0,21:0,11:0,2:1,5:1,14:1,16:1,25:1,4:3,27:3}.get(ti, 2)+4*random.randrange(9)+.5)/40, random.random(), w/3.2)); c = ce(.06)
                for q in (-w/2, w/2): c2 = m(s+q, .06); caja('estimado', 'detalle', 'pintada', (c2[0], y0+1.35, c2[1]), (.14, 2.7, .14), u, per)
                caja('estimado', 'detalle', 'pintada', (c[0], y0+.12, c[1]), (w, .24, .16), u, per); c = ce(.09); caja('estimado', 'detalle', 'pintada', (c[0], y0+2.74, c[1]), (w+.14, .56, .18), u, per, True)
                c = ce(.19); cuadro('estimado', 'detalleuv', 'rotulo', (c[0], y0+2.74, c[1]), min(w, 2.2), min(w, 2.2)/4, u, n, (1,1,1), ((ti%2)*.5, (ti//2)*.0625, (ti%2)*.5+.5, (ti//2)*.0625+.0625)); est['tiendas'] += 1; neo = (i*7+v[7]) % 5; cl = (1.0, .74, .45)
                for q in np.linspace(-w*.38, w*.38, 4): c2 = m(s+q, .25); emite(c2[0], y0+1.5, c2[1], cl, .30)
                NC = [(1,.16,.2),(.2,.8,1),(1,.7,.2),(1,.2,.7),(.3,1,.6),(1,.42,.12),(.5,.35,1),(1,.8,.5)]
                if ti == 1 or (ti in (2, 14, 16) and neo in (0, 1, 3)):
                    nx = (i*3+v[7]) % 8; al, an, yy, uvn = (1.0, 1.0, y0+3.9, (0, .875, .125, 1)) if ti == 1 else (3.0, .75, y0+5.3, (nx/8, 0, nx/8+.125, .5)); cn = (.25,1,.45) if ti == 1 else NC[nx]; q_ = m(s+w/2+.15, .55 if ti != 1 else .7)
                    for sg in (-1, 1): cuadro('estimado', 'detalleuv', 'neon', (q_[0]+u[0]*sg*.09, yy, q_[1]+u[1]*sg*.09), an, al, n, (u[0]*sg, u[1]*sg), (random.random(), 1, 1), uvn)
                    caja0('estimado', 'detalle', 'hierro', (q_[0], yy, q_[1]), (.15, al+.06, an+.06), u); caja0('estimado', 'detalle', 'hierro', (m(s+w/2+.15, .12)[0], yy+al*.3, m(s+w/2+.15, .12)[1]), (.05, .05, .3), u); emite(q_[0], yy, q_[1], cn, 1.5 if ti != 1 else .9, 2.6 if ti != 1 else 1.6); est['neones'] += 1
                elif ti in (5, 14) and neo == 2 and w > 2: nx = (i+v[7]) % 4; c = m(s, .24); cuadro('estimado', 'detalleuv', 'neon', (c[0], y0+3.42, c[1]), 2.6, .97, u, n, (random.random(), 1, 1), ((nx%2)*.5, .5+(nx//2)*.1875, (nx%2)*.5+.5, .5+(nx//2)*.1875+.1875)); emite(c[0]+n[0]*.3, y0+3.4, c[1]+n[1]*.3, [(1,.25,.32),(1,.68,.2),(.25,.8,1),(1,.2,.5)][nx], 1.2, 2.2); est['neones'] += 1
                tiendas.append((ce(0), n, ti, libre, w, u))
                if (i+v[7]) % 2 == 0 and libre > 4: tc = FIESTA[(v[7]+i) % 5]; c = ce(.2); cuadro('estimado', 'detalleuv', 'toldo', (c[0], y0+2.32, c[1]), w+.2, .42, u, n, tc, (0, 0, w/.36, 1), 1.15); c = m(s, 1.35); cuadro('estimado', 'detalleuv', 'toldo', (c[0], y0+2.02, c[1]), w+.2, .2, u, n, tc, (0, 0, w/.36, .2)); c = m(s, .75); caja('estimado', 'detalle', 'hierro', (c[0], y0+2.28, c[1]), (w+.2, .06, 1.1), u, choca=True, ver=False); est['toldos'] += 1; TOL.append([*m(s, .75), y0+2.31, (w+.2)*abs(u[0])*.9+1.0*abs(u[1]), (w+.2)*abs(u[1])*.9+1.0*abs(u[0]), sec(*m(s, .75))])
            else:
                if L > 5 and random.random() < .14: gx = random.randrange(6); c = m(min(s+1.9, L-1.2), .03); cuadro('estimado', 'detalleuv', 'pintadas', (c[0], y0+1.35, c[1]), 2.3, 1.15, u, n, (1,1,1), ((gx%3)/3, (gx//3)*.45+.05, (gx%3)/3+1/3, (gx//3)*.45+.45)); est['pintadas'] += 1
                w = 1.25; c = ce(.03); caja('estimado', 'detalle', 'madera_v', (c[0], y0+1.2, c[1]), (w, 2.4, .08), u, per); c = ce(.07); caja('estimado', 'detalle', 'piedra', (c[0], y0+2.5, c[1]), (w+.4, .22, .2), u, (1,1,1), True)
                for q in (-w/2-.1, w/2+.1): c2 = m(s+q, .05); caja('estimado', 'detalle', 'piedra', (c2[0], y0+1.2, c2[1]), (.2, 2.4, .14), u)
                for q in (-.28, .28): c2 = m(s+q, .08); caja('estimado', 'fino', 'pintada', (c2[0], y0+1.5, c2[1]), (.4, 1.1, .05), u, tuple(k*1.5 for k in per))
ABE = []; AGU = []
def hueco(v):
    """Edificio por el que se pasa por dentro: plantas huecas, forjados con agujero y cajón para subir, cristales que se rompen."""
    p, y, h = v[0], v[8], v[2]; K = int(round(h/PLANTA)); top = y+h; col = tono(v); c0 = np.array(p.exterior.coords); gmin = float(suelo(c0[:,0], c0[:,1]).min())-.6; per = PERS[v[7]%4]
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
                    c = a+u*(s0+s1)/2-n*.1; caja('real', 'base', 'revoco', (c[0], (y0+y1)/2, c[1]), (s1-s0, y1-y0, .2), u, (*col, (y-COTA[0])/COTA[1]), True, n=n, sin=(1,) if y0 > yk+2 else (1, -1)); c = a+u*(s0+s1)/2-n*.215; cuadro('interior', 'base', 'interior', (c[0], (y0+y1)/2, c[1]), s1-s0, y1-y0, u, -n, (*[(.86,.80,.68),(.62,.72,.70),(.84,.66,.56),(.75,.74,.62)][(v[7]+k)%4], (y-COTA[0])/COTA[1]))
                for s_ in ab:
                    muro(x_, s_-an/2, yk if k else gmin, yk+PLANTA); muro(s_-an/2, s_+an/2, yk+2.42, yk+PLANTA); x_ = s_+an/2
                    if k == 0: muro(s_-an/2, s_+an/2, gmin, y+.02)
                    c = a+u*s_-n*.08; gi = math.atan2(-n[1], n[0]); rompe(c[0], yk+.02, c[1], (.05, 2.4, an), 'cristal', gi); ABE.append([c[0], yk+.02, c[1], n[0], n[1], k]); est['cristales que se rompen'] += 1
                    for q_ in (-an/2, an/2): c2 = a+u*(s_+q_)+n*.03; caja('interior', 'detalle', 'pintada', (c2[0], yk+1.2, c2[1]), (.1, 2.45, .1), u, (.50,.36,.24))
                    c2 = a+u*s_+n*.04; caja('interior', 'detalle', 'pintada', (c2[0], yk+2.46, c2[1]), (an+.2, .1, .14), u, (.50,.36,.24))
                    for q_ in (-an/2-.11, an/2+.11): c2 = a+u*(s_+q_)+n*.05; caja('estimado', 'detalle', 'piedra', (c2[0], yk+1.23, c2[1]), (.2, 2.46, .12), u)
                    c2 = a+u*s_+n*.06; caja('estimado', 'detalle', 'piedra', (c2[0], yk+2.60, c2[1]), (an+.5, .26, .14), u); c2 = a+u*s_+n*.09; caja('estimado', 'detalle', 'piedra', (c2[0], yk+2.62, c2[1]), (.22, .34, .12), u); c2 = a+u*s_+n*.10; caja('estimado', 'detalle', 'piedra', (c2[0], yk+2.77, c2[1]), (an+.62, .07, .22), u)
                    if k:
                        c = a+u*s_+n*.4; caja('estimado', 'detalle', 'piedra', (c[0], yk-.06, c[1]), (an+.5, .14, .8), u, (1,1,1), True); c = a+u*s_+n*.36; caja('estimado', 'detalle', 'piedra', (c[0], yk-.16, c[1]), (an+.36, .06, .66), u)
                        for q_ in (-an/2-.05, an/2+.05):
                            c2 = a+u*(s_+q_)+n*.24; caja('estimado', 'detalle', 'piedra', (c2[0], yk-.27, c2[1]), (.15, .28, .44), u); c2 = a+u*(s_+q_)+n*.14; caja('estimado', 'detalle', 'piedra', (c2[0], yk-.47, c2[1]), (.13, .14, .22), u)
                        for q_ in (-an/2-.2, an/2+.2):
                            c2 = a+u*(s_+q_)+n*.42; caja('estimado', 'detalle', 'hierro', (c2[0], yk+1.0, c2[1]), (.045, .04, .76), u); caja('estimado', 'detalle', 'hierro', (c2[0], yk+.14, c2[1]), (.03, .03, .76), u)
                            for o_ in np.linspace(.08, .76, 6): c3 = a+u*(s_+q_)+n*o_; caja('estimado', 'fino', 'hierro', (c3[0], yk+.55, c3[1]), (.02, .9, .02), u)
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
        if len(out) < 34*FA and all(v[0].distance(o[0]) > 4 for o in out): out.append(v)
    return out
OBR = []
def obra(v):
    """Casa en construcción: estructura de hormigón sin fachada, llena de huecos, tablones, barras y ladrillo a medio poner."""
    p, y, h = v[0], v[8], v[2]; K = max(3, int(round(h/PLANTA))); top = y+K*PLANTA; c0 = np.array(p.exterior.coords); gmin = float(suelo(c0[:,0], c0[:,1]).min())-.6
    q = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; d = q[1]-q[0]; Lx = np.linalg.norm(d); d /= Lx; w = q[3]-q[0]; Lz = np.linalg.norm(w); w /= Lz; dentro = p.buffer(-.35); cua = lambda c, a, b: Polygon([c+d*a+w*b, c-d*a+w*b, c-d*a-w*b, c+d*a-w*b]); HO = 'hormigon'
    def losa_(pp, y0, y1):
        for pz in piezas(pp, .3):
            for q_ in convexos(pz): choque('parkour', [(a[0], yy, a[1]) for a in q_ for yy in (y0, y1)])
            vv, tr = tria(pz); s_ = sec(*vv.mean(0)); add((s_, 'real', 'base', HO), [(a[0], y1, a[1]) for a in vv], tr, (1,1,1)); add((s_, 'real', 'base', HO), [(a[0], y0, a[1]) for a in vv], [(a, c_, b) for a, b, c_ in tr], (.8,.8,.8))
            for r_ in anillos(pz):
                for a, b in zip(r_[:-1], r_[1:]):
                    L = math.dist(a, b)
                    if L > .05: u = (b-a)/L; pared('real', HO, a, b, y0, y1, y1, (u[1], -u[0]), (.92,.92,.92))
    nx, nz = max(2, int(Lx/4.6)+1), max(2, int(Lz/4.6)+1); cols = [q[0]+d*(.5+(Lx-1)*i/(nx-1))+w*(.5+(Lz-1)*k/(nz-1)) for i in range(nx) for k in range(nz)]; cols = [c for c in cols if dentro.contains(Point(c))]
    hu = []; ran = random.Random(v[7])
    for k in range(1, K+1):
        c = cols[ran.randrange(len(cols))]+d*2.2+w*1.6 if cols else q.mean(0); hu.append(c)
    losa_(p, gmin, y+.03)
    for k in range(1, K+1):
        c = hu[k-1]; pp = p.difference(cua(c, 1.5, 1.3))
        if k == K: pp = pp.difference(cua(q.mean(0)+d*Lx*.28, Lx*.22, Lz))       # arriba, medio forjado sin poner
        elif k % 2 == 0: pp = pp.difference(cua(q.mean(0)-d*Lx*.30, Lx*.09, Lz*.36))
        losa_(pp, y+k*PLANTA-.24, y+k*PLANTA)
        if dentro.contains(Point(c)): pon('palet', c[0]-d[0]*1.0, c[1]-d[1]*1.0, w, y+(k-1)*PLANTA+.03); pon('ladrillos', c[0]-d[0]*1.0, c[1]-d[1]*1.0, w, y+(k-1)*PLANTA+.18, 1.0); caja('parkour', 'detalle', 'madera_v', (c[0]+d[0]*.5, y+(k-1)*PLANTA+.55, c[1]+d[1]*.5), (1.1, 1.05, 1.1), d, (1,.85,.6), True)
    for c in cols:
        caja('real', 'base', HO, (c[0], (gmin+top-PLANTA*0)/2, c[1]), (.38, top-gmin, .38), d, (.95,.95,.95), True)
        for a, b in ((-.12,-.12),(.12,-.12),(-.12,.12),(.12,.12)): e_ = c+d*a+w*b; prisma('parkour', 'detalle', 'hierro', (e_[0], top, e_[1]), .012, .012, 1.0, 4, (1.6,.9,.6))
    for k in range(K):
        yk = y+k*PLANTA+.03
        for a, b in [(a, b) for i, a in enumerate(cols) for b in cols[i+1:] if 2.5 < math.dist(a, b) < 6.2 and min(abs((b-a)@d), abs((b-a)@w)) < .4]:      # barras entre pilares: cuelgue a 2,3 m
            if ran.random() < .42: caja('parkour', 'detalle', 'pintada', ((a[0]+b[0])/2, yk+2.35, (a[1]+b[1])/2), (math.dist(a, b), .07, .07), (b-a)/math.dist(a, b), (.95,.62,.08), True); est['barras de obra'] += 1
        for r_ in anillos(p):
            for a, b in zip(r_[:-1], r_[1:]):
                L = math.dist(a, b)
                if L < 2.6: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); nb = tope(((a+b)/2+n*.6)[None])[0]
                if nb > yk+1.5: c = (a+b)/2-n*.1; caja('real', 'base', 'ladrillo', (c[0], yk+PLANTA/2, c[1]), (L, PLANTA, .2), u, (1,1,1), True); continue
                for i in range(max(1, int(L/2.6))):
                    m_ = a+u*(L*(i+.5)/max(1, int(L/2.6)))-n*.14; t = ran.random(); wt = L/max(1, int(L/2.6))
                    if t < .22: caja('parkour', 'detalle', 'ladrillo', (m_[0], yk+.55, m_[1]), (wt*.95, 1.1, .16), u, (1,1,1), True)
                    elif t < .32: caja('parkour', 'detalle', 'ladrillo', (m_[0], yk+1.1, m_[1]), (wt*.55, 2.2, .16), u, (1,1,1), True)
                    elif t < .62 and k:
                        for yy in (.5, 1.0): caja('parkour', 'detalle', 'pintada', (m_[0], yk+yy, m_[1]), (wt, .05, .05), u, (.93,.35,.08), yy > .9)
                    if k and t > .80: e_ = m_+n*1.35; caja('parkour', 'detalle', 'madera_v', (e_[0], yk-.02, e_[1]), (.34, .07, 3.0), u, (1,.9,.7), True); est['tablones al vacío'] += 1
                if k == 1 and L > 5 and nb < y+1: c = (a+b)/2+n*1.1; cuadro('parkour', 'detalleuv', 'tela', (c[0], yk-.4, c[1]), L*.8, .8, u, n, (.95,.45,.08), inc=.6)
        for _ in range(3):
            a = q[0]+d*ran.uniform(1, Lx-1)+w*ran.uniform(1, Lz-1)
            if dentro.buffer(-.6).contains(Point(a)) and math.dist(a, hu[k]) > 2.4 and (k == 0 or math.dist(a, hu[k-1]) > 2.4): nom = ran.choice(('saco', 'cono', 'ladrillos', 'saco', 'cono')); pon(nom, a[0], a[1], w, yk)
    lados = [((a+b)/2, (b-a)/math.dist(a, b), math.dist(a, b)) for a, b in zip(*(lambda c: (c[:-1], c[1:]))(next(anillos(p)))) if math.dist(a, b) > 5]
    for m_, u, L in sorted(lados, key=lambda t: -t[2])[:3]:
        n = np.array([u[1], -u[0]])
        if tope(np.array([m_+n*2, m_+n*4])).max() > y+1: continue
        gy = float(suelo(*(m_+n*2))); frentes.append((m_-u*L/2, m_+u*L/2, u, n, L, gy, 9.0)); c = m_+n*1.6+u*(L/2-1.2); pon('hormigonera', c[0], c[1], n); c = m_+n*2.0-u*(L/2-2.0); pon('barrera', c[0], c[1], n); c = m_+n*2.2+u*.5; pon('foco', c[0], c[1], n, None, .55); emite(c[0], gy+2.0, c[1], (1,.95,.85), 1.4, 1.6)
        for o in (-1.5, -.6, .4): c = m_+n*2.8+u*o; pon('cono', c[0], c[1], n)
        break
    OBR.append([round(float(q.mean(0)[0]), 1), round(y, 2), round(float(q.mean(0)[1]), 1), K, round(top, 2)]); est['casas en construcción'] += 1
import pobles; AB = abribles(); ABI = {id(v) for v in AB}; AOB = []
for v in sorted(base0, key=lambda v: -v[0].area):
    if not pobles.CAR and len(AOB) < (6 if VIALS else 6*FA**.75) and id(v) not in ABI and not v[9] and v[3] == 0 and 9 < v[2] < 26 and 80 < v[0].area < 520 and v[0].area/v[0].convex_hull.area > .72 and zona.buffer(-3).contains(v[0]) and all(v[0].distance(o[0]) > 45 for o in AOB):
        if sum(math.dist(a, b) for a, b in zip(*(lambda c: (c[:-1], c[1:]))(next(anillos(v[0])))) if tope(np.array([(a+b)/2+np.array([(b-a)[1], -(b-a)[0]])/math.dist(a, b)*k for k in (1.2, 4)])).max() < v[8]+1) > 7: AOB.append(v)
for v in AOB: v[2] = max(3, int(round(v[2]/PLANTA)))*PLANTA
bt = STRtree([v[0] for v in base0]); topes = np.array([v[8]+v[2] for v in base0]); AOI = {id(v) for v in AOB}; print('edificios por dentro', len(AB))
PATIOS = None
if VIALS:      # patios de manzana: lo que queda dentro de las casas sin salida ancha a la calle
    _mz = unary_union([v[0] for v in base0]).buffer(3.2, join_style='mitre').buffer(-3.2, join_style='mitre'); _mz = unary_union([Polygon(p.exterior) for p in piezas(_mz, 30)]); PATIOS = _mz.difference(unary_union([v[0].buffer(.02) for v in base0])); shapely.prepare(PATIOS); print('patios de manzana m2', round(PATIOS.area))
SOLO_BAJO = False; import eixample, iconos, pobles; _YO = sys.modules[__name__]
FIESTA = [(.85,.16,.12),(.95,.72,.12),(.12,.42,.62),(.20,.55,.28),(.92,.45,.12)]
COLOR = bool(os.environ.get('COLOR')); CAR = pobles.CAR; pobles.BL = bl; pobles.MAR = MARX.agua.union(MARX.arena) if MARX.hay else None
if CAR:
    for v in base0:
        if id(v) not in ABI and id(v) not in AOI: pobles.teulada(v, color_techo(v[0], id(v)))
    est['tejados de teja por la foto aérea'] = sum(v[3] > 0 for v in base0)
for v in base0+alto_v:
    if id(v) in ABI: hueco(v); continue
    if id(v) in AOI: obra(v); continue
    if dato(v).get('building') == 'triumphal_arch': hitos.arc(v, v[8], caja, prisma, choque, add, sec, suelo, est); continue
    p, b0, h, rh, rs = v[:5]; y = v[8]; top = y+h; alto = b0 > .5; YB = y
    if h > 28 and rh < 90 and 12 < p.area < 700 and not v[10] and id(v) not in MODERNOS and not MODERNO: hitos.franja(p, y+b0, h-b0, caja, est, zona)
    monu = v[9] and not (VIALS and iconos.aspecto(_YO, v, iconos.nombre(_YO, v))); mat = 'blanco' if id(v) in MODERNOS else ('montjuic' if v[7] % 2 else 'mamposteria') if monu and not v[10] else 'piedra' if monu else (('rajola', 'revoco', 'rajola', 'revoco', 'revoco')[v[7] % 5]) if MODERNO else ('esgrafiat' if (v[6]*7+3) % 6 == 0 else 'carreus' if (v[6]*5+1) % 5 < 2 else 'revoco')
    col = (1,.97,.9) if monu else tono(v)
    if id(v) in MODERNOS: col = (1,1,1)
    nom_v = (v[5].get('name') or (bl[v[6]][1].get('name') if v[6] >= 0 else '') or '').lower(); hito_ = False
    if VIALS and (nom_v.startswith(('palau ', 'casa milà', 'ajuntament')) or 'estació del nord' in nom_v): mat, col = 'piedra', (.96,.90,.78)
    if VIALS and (asp_ := iconos.aspecto(_YO, v, nom_v)): mat, col = asp_
    if CAR and not monu and id(v) not in MODERNOS and mat != 'piedra': mat, col = pobles.aspecto(v)
    if iconos.pieza(_YO, v, nom_v, y): continue
    TP = templo(v)
    if TP: mat, col = 'piedra', (.96,.86,.70)
    if TP and rh > 0: c_ = p.centroid.coords[0]; hitos.remate(c_, top+rh, rh, prisma, caja, est, 'jesús' in v[5].get('name', '').lower())
    f = None
    if rh > 0: f = tejado(v, top)
    else:
        vv, tr = tria(p); s = sec(*np.mean(vv, axis=0))
        for t in tr:      # la azotea se reparte por sectores con el centro de cada triángulo
            m_ = vv[list(t)].mean(0); ct_ = None if monu else color_techo(p, id(v)); add((sec(*m_), 'real', 'base', 'losa' if monu else 'terrat' if ct_ else 'azotea'), [(vv[i][0], top, vv[i][1]) for i in t], [(0,1,2)], ct_ or (1,1,1))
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
                if f and rs in ('gabled', 'gabled_t'):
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
                    if TP: hitos.vanos(A_, u, n, l, yv, top, arco, caja, col, est)
                    elif CAR and not monu and id(v) not in MODERNOS and not hito_:      # pueblo o costa: tienda solo si en el mapa hay una pegada a esa fachada
                        PAT_ = PATIOS is not None and PATIOS.contains(Point((A_+B_)/2+n*1.2)); ti_ = not PAT_ and not pobles.ficha(v) and yv-gy < .8 and l > 2.2 and COMT is not None and len(COMT.query(LineString([A_, B_]), predicate='dwithin', distance=6.0)) > 0
                        if ti_: SOLO_BAJO = True; fachada(v, A_, B_, u, n, l, gy, yv, top, col, mat, lib); SOLO_BAJO = False
                        pobles.fachada(_YO, v, A_, B_, u, n, l, gy, yv, top, col, mat, min(lib, 2.5) if PAT_ else lib, bool(ti_))
                    elif VIALS and not monu and id(v) not in MODERNOS and not hito_: PAT_ = PATIOS is not None and PATIOS.contains(Point((A_+B_)/2+n*1.2)); SOLO_BAJO = True; None if PAT_ else fachada(v, A_, B_, u, n, l, gy, yv, top, col, mat, lib); SOLO_BAJO = False; eixample.patio(_YO, v, A_, B_, u, n, l, gy, yv, top, col, mat, lib) if PAT_ else eixample.fachada(_YO, v, A_, B_, u, n, l, gy, yv, top, col, mat, lib, nom_v)
                    else: fachada(v, A_, B_, u, n, l, gy, yv, top, col, mat, lib)
                    if yv-gy < .8 and lib > 4 and not TP: frentes.append((A_, B_, u, n, l, gy, lib))
                if rh == 0 and top-max(yb, cerca if cerca < top-.02 else yb) > 1.2 and l > .8:
                    c = (A_+B_)/2-n*.12; caja('estimado', 'detalle', 'piedra' if monu else 'revoco', (c[0], top+.42, c[1]), (l, .84, .22), u, col, True); caja('estimado', 'detalle', 'piedra', (c[0], top+.88, c[1]), (l+.04, .08, .32), u, (1,1,1), True); est['metros de pretil'] += int(l)
                    if top-yb > 5 and id(v) not in MODERNOS: bordes.append((A_, B_, u, n, l, top))      # sin andamios ni cruces sobre el museo
                if v[10] and h > 14 and l > 2 and rh == 0:
                    c = A_-n*.3; prisma('estimado', 'detalle', 'piedra', (c[0], top, c[1]), .34, .30, 1.6, 4, choca=True); prisma('estimado', 'detalle', 'piedra', (c[0], top+1.6, c[1]), .42, .02, 2.4, 4)
# --- trastos de azotea
for v in base0:
    if v[3] > 0 or v[9] or v[2] < 5 or id(v) in AOI: continue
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
    for _ in range(1 if VIALS else min(4, int(a//40)+1)):
        if q := sitio(.8):
            hh = random.choice((.9, 1.3, 1.8)); caja('estimado', 'detalle', 'ladrillo', (q[0], top+hh/2, q[1]), (.6, hh, .9), u, (1,1,1), True); caja('estimado', 'detalle', 'piedra', (q[0], top+hh+.05, q[1]), (.8, .1, 1.1), u, (1,1,1), True); est['chimeneas'] += 1
# --- suelo, calzadas y bordillos
import palau; OCB = unary_union([v[0] for v in base0]+([palau.esta(sys.modules[__name__])] if palau.esta(sys.modules[__name__]) is not None else [])); hz = zona.buffer(6, join_style='mitre'); MARX.roca = cala.region(sys.modules[__name__]); OC = unary_union([OCB, MARX.agua, MARX.roca, MARX.agua.buffer(2.5).intersection(MARX.roca.buffer(4)).difference(MARX.arena)]) if MARX.hay else OCB; import naciones; _la = naciones.hueco(sys.modules[__name__]) if pobles.CAR == 'costa' else Polygon(); _la = _la if pobles.CAR != 'costa' else unary_union([_la, sal.hueco(sys.modules[__name__])]); OC = OC if _la.is_empty else unary_union([OC, _la]); libre = shapely.set_precision(hz.difference(OC.buffer(-.02)), .01)
calz = []
ANCHO = {'secondary': 6.5, 'residential': 3.0, 'primary': 7, 'tertiary': 4, 'service': 2.2}
for e in E:
    t = e.get('tags', {})
    if e['type'] == 'way' and t.get('highway') in ANCHO and t.get('surface') == 'asphalt':
        calz.append(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(ANCHO[t['highway']], cap_style='flat'))
CZ = unary_union(calz).intersection(libre) if calz else Polygon(); GAU = Polygon()
if VIALS:      # barrio con tráfico: calzadas con sus carriles reales (vials.py)
    import vials
    VI = vials.Vials(sys.modules[__name__]); CZ = VI.calz
    if os.environ.get('SOLO_CALLES'):
        import pickle; _DM = json.load(open(os.environ['VIALS'])); _pt = lambda q: np.array(xz(Point(*plano(q[0], q[1]))).coords[0]); VI.pinta([(_pt(q), q[2]) for q in _DM['pasos']], [_pt(q) for q in _DM['semaforos']]); pickle.dump(dict(cz=CZ, l=VI.lineas, v=[(v['l'], v['w'], v['nom']) for v in VI.vias], oc=OCB, giro=(COSG, SENG), c=(CLA, CLO, KX, KY), libre=libre, tr=json.loads(json.dumps(VI.trafico(), default=float))), open(os.environ['SOLO_CALLES'], 'wb')); sys.exit()
    _g0 = [v['l'] for v in VI.vias if v['nom'] == 'Passeig de Gràcia']; GAU = unary_union(_g0).buffer(31).intersection(libre).difference(CZ) if _g0 else Polygon()      # el panot hexagonal de Gaudí
    if pobles.CAR == 'costa': _pe = [xz(q_).buffer(.5) for e in E if e.get('tags', {}).get('highway') == 'pedestrian' or e.get('tags', {}).get('leisure') == 'park' or e.get('tags', {}).get('place') == 'square' for q_ in polys(e)]; GAU = CZ.buffer(5.5).difference(CZ).difference(unary_union(_pe) if _pe else Polygon()).intersection(libre)      # acera de calle: baldosa rojiza, como en las fotos; el paseo y las plazas, gris
    if pobles.CAR == 'costa':      # la autovía y sus ramales no tienen acera: arcén y tierra, con el color de la foto
        _au = [v['l'].buffer(v['w']/2+7.0) for v in VI.vias if v['h'].split('_')[0] in ('motorway', 'trunk')]; GAU = GAU.difference(unary_union(_au)) if _au else GAU
# ---------------------------------------------------------------- SUBSUELO (añadido, no es dato real): alcantarillas bajo las calles, a un lado del eje
import subsol
from shapely.prepared import prep as _prep
_A = sys.modules[__name__]; _LI = _prep(libre.buffer(-2.6)); _ZB = _prep(zona.buffer(-6)); tierra = lambda x, z: _ZB.contains(Point(x, z)) and _LI.contains(Point(x, z)); lin_s = []
m_ = OC.buffer(2.6) if VIALS else None      # una sola vez: dentro del bucle dejaba la zona parada
for l_, _ in EJES:
    d_ = deforma(l_, 4)
    for g_ in (d_.geoms if hasattr(d_, 'geoms') else [d_]):
        if g_.geom_type != 'LineString' or g_.length < 8: continue
        o_ = g_.parallel_offset(4.5, 'left')
        if VIALS:       # la galería va bajo la acera, para que las bocas no queden en medio de la calzada
            of_ = [g_] if CZ.intersection(g_).length < .15*g_.length else []; of_ += [g_.parallel_offset(k_, l__) for k_ in (4.5, 6.5, 8.5, 10.5, 13, 16) for l__ in ('left', 'right')]
            of_ = [q for q in of_ if not q.is_empty and q.length > .4*g_.length]; o_ = min(of_, key=lambda q: (q.intersection(CZ).length+1.5*q.intersection(m_).length)/q.length) if of_ else o_
        lin_s += [q for q in (o_.geoms if hasattr(o_, 'geoms') else [o_]) if q.geom_type == 'LineString' and q.length > 8]
SUB = subsol.nueva(lin_s, zona, suelo, tierra, unary_union([OC.buffer(2.5), CZ.buffer(.4)]) if VIALS else OC.buffer(2.5), ncol=3, seps=(52, 38) if VIALS else (36, 27), maxcol=round(700*FA**.5), directo=1.45); POZ = SUB.pozos
ACERA = OC.simplify(.5).buffer(3.0, join_style='mitre'); x0, z0, x1, z1 = libre.bounds; CEL = 6.0
# paseo central señalado (La Rambla): su polígono real de OSM lleva pavimento de ondas y doble fila de árboles
if _np:
    PASEO = unary_union([deforma(xz(Polygon([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(0), 4) for e in E if e['type'] == 'way' and e.get('tags', {}).get('name') == _np and e['tags'].get('area') == 'yes' and e['tags'].get('highway') == 'pedestrian']).buffer(0).intersection(libre).intersection(zona)
    _pr = [p for e in E if e['type'] == 'relation' and e.get('tags', {}).get('name') == _np and e['tags'].get('highway') == 'pedestrian' for p in polys(e)]      # la figura compuesta (el paseo entero)
    if _pr: PASEO = unary_union([PASEO]+[deforma(xz(p).buffer(0), 4) for p in _pr]).buffer(0).intersection(libre).intersection(zona)
    if PASEO.area < 3000: PASEO = unary_union([deforma(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])), 4).buffer(6.5, cap_style='flat') for e in E if e['type'] == 'way' and e.get('tags', {}).get('name') == _np and e['tags'].get('highway') in ('living_street', 'pedestrian') and len(e['geometry']) > 1]).buffer(1).buffer(-1).intersection(libre).intersection(zona)      # sin polígono en este tramo: 13 m a lo largo de su eje
    print('paseo m2', round(PASEO.area))
_vp = lambda e: e.get('tags', {}).get('leisure') in ('park', 'garden') or e.get('tags', {}).get('landuse') in ('grass', 'flowerbed', 'village_green') or e.get('tags', {}).get('natural') in (('grassland', 'wood') if pobles.CAR == 'costa' else ('grassland', 'scrub', 'wood'))
_SU = json.load(open(os.environ['VIALS'])).get('suelo_parques', {}) if VIALS else {}      # suelo de cada parque, medido en la foto aérea (arboles_foto.py)
_ve = [p for e in E if _vp(e) and _SU.get(str(e.get('id')), 'cesped') == 'cesped' for p in polys(e)]; VERDE = Polygon()
if _ve:
    _ca = [xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(1.7 if e['tags']['highway'] in ('footway', 'path', 'steps') else 2.6) for e in E if e['type'] == 'way' and 'highway' in e.get('tags', {}) and len(e.get('geometry', [])) > 1]
    _pl = [p for e in E if e.get('tags', {}).get('highway') == 'pedestrian' and (e['tags'].get('area') == 'yes' or e['type'] == 'relation') for p in polys(e)]
    VERDE = unary_union([xz(p).buffer(0) for p in _ve]).difference(unary_union(_ca+[xz(p).buffer(0) for p in _pl])).difference(CZ).difference(PASEO if _np else Polygon()).buffer(-.4).buffer(.4).intersection(libre); shapely.prepare(VERDE); print('césped m2', round(VERDE.area))
TIERRA = MARX.arena      # playa, plazas y senderos de tierra según su superficie en OSM
if VIALS:
    _sv = ('ground', 'compacted', 'fine_gravel', 'gravel', 'dirt', 'earth', 'sand', 'unpaved', 'pebblestone'); _t = [xz(p).buffer(0) for e in E if e.get('tags', {}).get('surface') in _sv and ('highway' in e['tags'] or e['tags'].get('leisure') in ('playground', 'pitch', 'dog_park')) and (e['type'] == 'relation' or e['tags'].get('area') == 'yes' or 'leisure' in e['tags']) for p in polys(e)]
    _t += [xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(1.7 if e['tags']['highway'] in ('footway', 'path', 'steps') else 2.6) for e in E if e['type'] == 'way' and e.get('tags', {}).get('surface') in _sv and 'highway' in e['tags'] and e['tags'].get('area') != 'yes' and len(e.get('geometry', [])) > 1]
    _t += [xz(p).buffer(0).difference(OC.buffer(1.6)).difference(CZ) for e in E if _SU.get(str(e.get('id'))) == 'tierra' and e.get('tags', {}).get('leisure') in ('park', 'garden') for p in polys(e)]
    if _SU and not VERDE.is_empty: VERDE = VERDE.difference(OC.buffer(1.8)); shapely.prepare(VERDE)      # junto a la fachada, acera
    _MO = json.load(open(os.environ['VIALS'])).get('monte', {})      # laderas, solares y huertas: lo que en la foto no es ni calle ni casa
    for _k, _r in _MO.items():
        if not _r: continue
        _m = unary_union([xz(Polygon([plano(la1, lo1), plano(la1, lo2), plano(la2, lo2), plano(la2, lo1)])) for la1, lo1, la2, lo2 in _r]).buffer(1.2).buffer(-1.2).simplify(.8).difference(OC.buffer(1.8)).difference(CZ.buffer(2.6)).difference(PASEO).intersection(libre).buffer(-.6).buffer(.6); _m = unary_union([g for g in piezas(_m, 40)]) if not _m.is_empty else _m
        if CAR == 'costa' and MARX.hay: _m = _m.difference(MARX.agua.buffer(45)).difference(MARX.arena.buffer(1)); _m = unary_union(piezas(_m, 25)) if not _m.is_empty else _m      # junto al mar es roca, no césped
        if COLOR and _k == 'verde': _m = _m.difference(unary_union([xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(2.6) for e in E if e['type'] == 'way' and e.get('tags', {}).get('highway') in ('footway', 'pedestrian', 'path', 'steps', 'cycleway') and len(e.get('geometry', [])) > 1]+[xz(p).buffer(1.0) for e in E if e.get('tags', {}).get('natural') == 'water' for p in polys(e)]+[xz(p).buffer(.3) for p in _pl])).buffer(-.5).buffer(.5); _m = unary_union(piezas(_m, 12))      # bajo las copas hay caminos, escalinatas y plazas: ahí no hay césped
        if COLOR and _k == 'tierra': _m = _m.intersection(unary_union([xz(p).buffer(0) for e in E if e.get('tags', {}).get('leisure') in ('park', 'garden') or e.get('tags', {}).get('natural') == 'wood' for p in polys(e)]+[Polygon()])).buffer(-.5).buffer(.5); _m = unary_union(piezas(_m, 30))      # fuera de los jardines es pavimento claro, no arena
        if _k == 'verde': VERDE = VERDE.union(_m); shapely.prepare(VERDE)
        else: _t.append(_m.difference(VERDE))
        print('monte', _k, round(_m.area))
    if pobles.CAR == 'costa': import costa; _t = _t+[costa.zona_roca(sys.modules[__name__]).intersection(libre)]
    if CAR == 'costa': _t += [xz(p).buffer(0).difference(OC.buffer(1.0)).difference(CZ) for e in E if e.get('tags', {}).get('natural') in ('scrub', 'dune', 'sand', 'heath') for p in polys(e)]      # matorral y dunas: arena y tierra, no césped
    if CAR == 'costa' and (MARX.hay and not MARX.roca.is_empty or not SALR.is_empty):      # sobre los acantilados no hay acera por todas partes: lo que queda a más de 3 m de calles, caminos y casas es tierra
        _cm = [xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).buffer(1.6) for e in E if e['type'] == 'way' and e.get('tags', {}).get('highway') in ('footway', 'pedestrian', 'path', 'steps') and e['tags'].get('surface') not in _sv and len(e.get('geometry', [])) > 1]
        _t.append(libre.difference(unary_union(_cm+[CZ.buffer(3.0), OCB.buffer(2.6)])).buffer(-2.2).buffer(2.2).difference(VERDE))
    import estacion; _pz = estacion.plaza(sys.modules[__name__])
    if _pz is not None: _t = [g_.difference(_pz) for g_ in _t]; VERDE = VERDE.difference(_pz); shapely.prepare(VERDE)
    if _t: TIERRA = unary_union(_t+[TIERRA]).intersection(zona.buffer(8)).buffer(0); print('tierra m2', round(TIERRA.area))
_np0 = [shapely.get_num_coordinates(g_) for g_ in (CZ, GAU, VERDE, TIERRA)]      # las curvas de acera y césped llegan con un punto cada pocos centímetros: con 4 cm de margen se ve igual
CZ, GAU, VERDE, TIERRA = (g_ if g_.is_empty else g_.simplify(.04).buffer(0) for g_ in (CZ, GAU, VERDE, TIERRA)); print('puntos de borde', _np0, '->', [shapely.get_num_coordinates(g_) for g_ in (CZ, GAU, VERDE, TIERRA)])
for g_ in (CZ, GAU, VERDE, TIERRA): shapely.prepare(g_)
_tz = {}
def trozo(n_, g, gx, gz):
    q = (n_, math.floor(gx*CEL/64), math.floor(gz*CEL/64))
    if q not in _tz: _tz[q] = g.intersection(box(q[1]*64-25, q[2]*64-25, q[1]*64+89, q[2]*64+89))
    return _tz[q]
_g = dict(libre=libre, PASEO=PASEO if _np else Polygon(), CZ=CZ, VERDE=VERDE, ACERA=zona.buffer(20) if VIALS else ACERA, GAU=GAU, ARE=TIERRA, HO=SUB.HO if POZ else Polygon()); _CP = CZ.difference(PASEO) if _np else CZ
_CZ5 = CZ.buffer(5.0) if COLOR else None
def casillas():
    """Cuadros del suelo: de 24 o 12 m donde el terreno es un plano (menos de 2 cm de diferencia) y de 6 m donde hay cuesta. Menos triángulos y menos choque, mismo relieve."""
    def plano_(x, z, T): X, Z = np.meshgrid(np.linspace(x, x+T, 6), np.linspace(z, z+T, 6)); X, Z = X.ravel(), Z.ravel(); Y = suelo(X, Z); M_ = np.c_[X-x, Z-z, np.ones(len(X))]; return np.abs(M_@np.linalg.lstsq(M_, Y, rcond=None)[0]-Y).max() < .02
    def baja(x, z, T):
        if T == CEL or plano_(x, z, T): yield x/CEL, z/CEL, T
        else:
            for dx in (0, T/2):
                for dz in (0, T/2): yield from baja(x+dx, z+dz, T/2)
    for gx in range(math.floor(x0/24), math.ceil(x1/24)):
        for gz in range(math.floor(z0/24), math.ceil(z1/24)):
            if libre.intersects(box(gx*24, gz*24, gx*24+24, gz*24+24)): yield from baja(gx*24., gz*24., 24.)
_ncas = collections.Counter()
for gx, gz, TC in list(casillas()):
    if True:
        _ncas[TC] += 1; libre, PASEO, CZ, VERDE, ACERA, GAU, ARE, HO_ = (trozo(k_, g_, gx, gz) for k_, g_ in _g.items())
        c = box(gx*CEL, gz*CEL, gx*CEL+TC, gz*CEL+TC); L = libre.intersection(c)
        if POZ and L.intersects(HO_): L = L.difference(HO_)
        if L.is_empty: continue
        Lp = L.intersection(PASEO) if _np and L.intersects(PASEO) else Polygon(); Lr = L.difference(CZ) if Lp.is_empty else L.difference(CZ).difference(PASEO); Lv = Lr.intersection(VERDE) if L.intersects(VERDE) else Polygon(); Lr = Lr if Lv.is_empty else Lr.difference(VERDE); La = Lr.intersection(ARE) if not ARE.is_empty else Polygon(); Lr = Lr if La.is_empty else Lr.difference(ARE)
        for g, mat, dy in ((Lp, 'pavi' if COLOR else 'ones' if (_np or '').lower() == 'la rambla' else 'panot', 0), (Lv, 'cesped', 0), (La, 'arena', 0), *(((Lr.intersection(ACERA).difference(GAU).intersection(_CZ5), 'panot', 0), (Lr.intersection(ACERA).difference(GAU).difference(_CZ5), 'pavi', 0)) if COLOR else ((Lr.intersection(ACERA).difference(GAU), 'panot', 0),)), (Lr.intersection(GAU), 'vorera' if pobles.CAR == 'costa' else 'gaudi', 0), (Lr.difference(ACERA), 'pavi' if COLOR else 'panot' if MODERNO else 'llamborda', 0), (L.intersection(trozo('CP', _CP, gx, gz)), 'suelo', -.13)):
            for p in piezas(g, .02):
                vv, tr = tria(p); ys = suelo(vv[:,0], vv[:,1])+dy; s = sec(gx*CEL+TC/2, gz*CEL+TC/2); vs = [(a[0], float(q), a[1]) for a, q in zip(vv, ys)]
                if (CAR == 'costa' or COLOR) and mat == 'arena':
                    import color_suelo; g_ = G[(s, 'real', 'base', mat)]; b_ = len(g_[0])//3; g_[0].extend(w_ for v_ in vs for w_ in map(float, v_)); g_[1].extend(i+b_ for t in tr for i in t); g_[2].extend(w_ for k_ in color_suelo.tinte(_YO, vv[:,0], vv[:,1], (.42,.33,.21)) for w_ in (*map(float, k_), 1.0))
                else: add((s, 'real', 'base', mat), vs, tr, (1,1,1))
                COL[s]['suelo'].extend(round(q, 3) for t in tr for i in t for q in vs[i])
                if mat == 'arena':      # faldón en el borde del cuadro: al lado puede haber uno de otro tamaño, que no coincide en altura y dejaba una grieta
                    for a_, b_ in zip(list(p.exterior.coords)[:-1], list(p.exterior.coords)[1:]):
                        if math.dist(a_, b_) < .02 or not any(abs(a_[k_]-o_) < 1e-4 and abs(b_[k_]-o_) < 1e-4 for k_, o_ in ((0, gx*CEL), (0, gx*CEL+TC), (1, gz*CEL), (1, gz*CEL+TC))): continue
                        ya, yb = (float(suelo(*w_))+dy for w_ in (a_, b_)); add((s, 'real', 'base', 'arena'), [(a_[0], ya-.35, a_[1]), (b_[0], yb-.35, b_[1]), (b_[0], yb, b_[1]), (a_[0], ya, a_[1])], [(0,1,2),(0,2,3),(0,2,1),(0,3,2)], (.42,.33,.21))
print('cuadros de suelo', dict(_ncas)); libre, PASEO, CZ, VERDE, ACERA, GAU = (_g[k_] for k_ in ('libre', 'PASEO', 'CZ', 'VERDE', 'ACERA', 'GAU'))
for p in piezas(CZ):
    for r in anillos(p):
        for a, b in zip(r[:-1], r[1:]):
            for q in range(k := max(1, int(math.dist(a, b)/6))):
                A_, B_ = a+(b-a)*q/k, a+(b-a)*(q+1)/k; m_ = (A_+B_)/2
                if math.dist(A_, B_) < .05 or tope(m_[None])[0] > -50 or not hz.buffer(-.1).contains(Point(m_)): continue
                u = (B_-A_)/math.dist(A_, B_); n = np.array([u[1], -u[0]]); ya, yb = (float(suelo(*w)) for w in (A_, B_)); s = sec(*m_)
                vs = [(A_[0], ya-.13, A_[1]), (B_[0], yb-.13, B_[1]), (B_[0], yb, B_[1]), (A_[0], ya, A_[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); t = [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] < 0 else [(0,2,1),(0,3,2)]
                if CAR == 'costa' or VIALS:      # bordillo claro: de hormigón y 15 cm en la costa, de granito y 27 cm en Barcelona, con su cara y su canto de arriba, como en las fotos de las calles
                    _cb = (.70,.68,.63) if CAR else (.68,.665,.635); add((s, 'real', 'base', 'blanco'), vs, t, tuple(w_*.93 for w_ in _cb)); k_ = (.15 if CAR else .27)*(-1 if p.contains(Point(m_+n*.3)) else 1); w4 = [(A_[0], ya+.006, A_[1]), (B_[0], yb+.006, B_[1]), (B_[0]+n[0]*k_, yb+.006, B_[1]+n[1]*k_), (A_[0]+n[0]*k_, ya+.006, A_[1]+n[1]*k_)]; nn = np.cross(np.subtract(w4[1], w4[0]), np.subtract(w4[2], w4[0])); add((s, 'real', 'base', 'blanco'), w4, [(0,1,2),(0,2,3)] if nn[1] > 0 else [(0,2,1),(0,3,2)], _cb)
                else: add((s, 'real', 'base', 'piedra'), vs, t, (.8,.8,.8))
                COL[s]['suelo'].extend(round(w, 3) for q_ in t for i in q_ for w in vs[i])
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
    for sg in (-1, 1):
        c = m_+u*sg*(L/2-1.7)+n*.9; HT = H+7; prisma('estimado', 'detalle', 'piedra', (c[0], gy-.3, c[1]), 1.75, 1.6, HT, 8, choca=True); prisma('estimado', 'detalle', 'piedra', (c[0], gy+HT-.3, c[1]), 1.85, .05, 11, 8)
        for yy in np.arange(gy+3, gy+HT, 3.1): prisma('estimado', 'detalle', 'piedra', (c[0], yy, c[1]), 1.85, 1.95, .22, 8, choca=True)
        for k in range(8):
            a_ = math.pi*(k+.0)/4+math.pi/8; d_ = np.array([math.cos(a_), math.sin(a_)]); q_ = c+d_*1.72; prisma('estimado', 'detalle', 'piedra', (q_[0], gy, q_[1]), .17, .15, HT+.6, 4); prisma('estimado', 'detalle', 'piedra', (q_[0], gy+HT+.6, q_[1]), .22, .02, 1.9, 4)
            a_ += math.pi/8; d_ = np.array([math.cos(a_), math.sin(a_)]); q_ = c+d_*1.52
            for zz in np.arange(gy+4, gy+HT-4, 6.2): arco((-d_[1], d_[0]), tuple(q_), zz, .6, 4.2, d_, 'piedra', .2, (1,1,1))
    for sg in (-1, 1):       # gablete calado sobre la portada
        for k in range(14): f = k/14; c = m_+u*sg*(W_/2+.5)*(1-f)+n*.95; yy = gy+min(10.5, H*.55)*.72+f*(min(10.5, H*.55)*.62+2.2); caja('estimado', 'detalle', 'piedra', (c[0], yy, c[1]), (.62, .52, .36), u, (1,1,1), True, n=None); prisma('estimado', 'fino', 'piedra', (c[0], yy+.2, c[1]), .16, .05, .42, 4)
# --- murallas, muros, vallas y árboles
_oc3 = OC.buffer(.3); shapely.prepare(_oc3)      # una sola vez: en el centro costaba trece minutos
for e in E:
    t = e.get('tags', {}); ba = t.get('barrier')
    if ba in ('city_wall', 'wall', 'retaining_wall', 'fence') and e['type'] == 'way':
        g = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']]))
        hh, w = {'city_wall': (6.4, 1.3), 'wall': (1.8, .3), 'retaining_wall': (1.0, .4), 'fence': (1.1, .08)}[ba]
        g = g.intersection(zona).difference(_oc3)
        for s_ in (g.geoms if hasattr(g, 'geoms') else [g]):
            if s_.geom_type != 'LineString' or s_.length < .8: continue
            c = np.array(s_.coords)
            for a, b in zip(c[:-1], c[1:]):
                L = math.dist(a, b)
                if L < .4: continue
                if ba == 'fence' and CAR:      # barrotes y postes, no un muro macizo; con pilar de hormigón si el mapa lo dice
                    pil = t.get('pole:material') == 'concrete'; hv = num(t.get('height')) or (1.95 if pil else 1.5); hv = min(hv, 3.0); u_ = (b-a)/L; n_ = np.array([u_[1], -u_[0]])
                    for k_ in range(q_ := max(1, round(L/3.0))):
                        A1, B1 = a+(b-a)*k_/q_, a+(b-a)*(k_+1)/q_; m_ = (A1+B1)/2; y = min(float(suelo(*A1)), float(suelo(*B1))); cuadro('real', 'detalleuv', 'valla', (m_[0], y+hv/2, m_[1]), L/q_, hv, u_, n_, (.62,.63,.62) if pil else (.16,.20,.17)); COL[sec(*m_)]['cajas'].append(['real']+[round(float(w_), 3) for w_ in (m_[0], y+hv/2, m_[1], L/q_, hv, .08, math.atan2(-u_[1], u_[0]))])
                        if pil and k_ % 2 == 0: caja('real', 'detalle', 'revoco', (A1[0], y+(hv+.15)/2, A1[1]), (.42, hv+.15, .42), u_, (.80,.76,.68), True)
                        else: caja('real', 'detalle', 'hierro', (A1[0], y+hv/2, A1[1]), (.06, hv, .06), u_, (.7,.7,.7), False)
                    cuenta['tramos de '+ba] += 1; continue
                if ba == 'wall' and CAR == 'costa' and not t.get('height'):      # linde de chalé o patio: murete encalado y reja encima (el sitio es real; el alto y el tipo, los habituales de allí)
                    u_ = (b-a)/L; n_ = np.array([u_[1], -u_[0]]); c_ = ((.95,.94,.90),(.95,.94,.90),(.93,.88,.76),(.90,.80,.62),(.88,.72,.60))[e['id'] % 5]
                    for k_ in range(q_ := max(1, round(L/6.0))):
                        A1, B1 = a+(b-a)*k_/q_, a+(b-a)*(k_+1)/q_; m_ = (A1+B1)/2; y = float(suelo(*m_)); l_ = L/q_
                        caja('real', 'detalle', 'revoco', (m_[0], y+.40, m_[1]), (l_, 1.10, .20), u_, c_, True); caja('real', 'detalle', 'piedra', (m_[0], y+.98, m_[1]), (l_, .06, .28), u_, (1,1,1), False)
                        cuadro('estimado', 'detalleuv', 'valla', (m_[0], y+1.36, m_[1]), l_, .70, u_, n_, (.14,.15,.16)); COL[sec(*m_)]['cajas'].append(['real']+[round(float(w_), 3) for w_ in (m_[0], y+1.36, m_[1], l_, .70, .08, math.atan2(-u_[1], u_[0]))])
                    cuenta['muretes con reja'] += 1; continue
                m_ = (a+b)/2; y = float(suelo(*m_)); caja('real', 'detalle', 'mamposteria' if hh > 1.2 else 'piedra' if w > .1 else 'hierro', (m_[0], y+hh/2-.2, m_[1]), (L, hh+.4, w), (b-a)/L, (1,1,1), True); cuenta['tramos de '+ba] += 1
arb = 0; ARB = []
for e in E:
    if e['type'] == 'node' and e.get('tags', {}).get('natural') == 'tree':
        p = xz(Point(*plano(e['lat'], e['lon'])))
        if zona.contains(p) and tope(np.array([[p.x, p.y]]))[0] < -50:
            y = float(suelo(p.x, p.y)); arb += 1
            if VIALS: ARB.append((p.x, p.y, e['tags'])); continue
            prisma('real', 'detalle', 'madera_v', (p.x, y, p.y), .19, .13, 4.2, 7, choca=True)
            for _ in range(5):
                a = random.uniform(0, 6.28); d = random.uniform(0, 1.1); r = random.uniform(1.1, 1.6); c = (p.x+d*math.cos(a), y+random.uniform(3.6, 4.8), p.y+d*math.sin(a)); prisma('real', 'detalle', 'hoja', c, r*.7, r, r*.7, 7); prisma('real', 'detalle', 'hoja', (c[0], c[1]+r*.7, c[2]), r, r*.35, r*.8, 7)
# --- patios cerrados: ni calles, ni coches, ni cables (son interiores o secretos)
_li = sorted(piezas(zona.buffer(6).difference(OC.buffer(.05)), 3), key=lambda g: -g.area); CERR = unary_union(_li[1:]) if len(_li) > 1 else Polygon(); CERB = CERR.buffer(.5); shapely.prepare(CERR); shapely.prepare(CERB); print('patios cerrados', len(_li)-1, round(CERR.area), 'm2')
frentes[:] = [f for f in frentes if not CERB.contains(Point((f[0]+f[1])/2+f[3]*1.5))]; tiendas[:] = [t_ for t_ in tiendas if not CERB.contains(Point(np.array(t_[0])+np.array(t_[1])*1.5))]
# --- PARQUES de parkour
from shapely.ops import polylabel as _pl
PARK = []; RES = Polygon()
cand2 = []
for v in base0:
    if id(v) not in MODERNOS: continue
    for r in anillos(v[0]):
        for a, b in zip(r[:-1], r[1:]):
            L = math.dist(a, b)
            if L < 9: continue
            u = (b-a)/L; n = np.array([u[1], -u[0]]); m_ = (a+b)/2; lib = next((d for d in range(2, 60, 2) if tope((m_+n*d)[None])[0] > -50), 60); cand2.append((min(lib, 50)+L*.6, v, m_, u, n, L))
_, _v, mpp, upp, npp, _L = max(cand or cand2, key=lambda c: c[0]) if (cand or cand2) else (0, 0, np.zeros(2), np.array([1.,0]), np.array([0,-1.]), 0)
if cand2 and not cand:       # la plaza del museo (añadido de parkour, no es dato real): bordillos largos de granito, escalones y cubos de precisión
    def pz(d_, l_, t, h, giro=None):
        c = mpp+npp*d_+upp*l_
        if tope(np.array([c]))[0] > -50 or not zona.buffer(-4).contains(Point(c)): return
        y_ = float(suelo(*c)); caja('parkour', 'detalle', 'losa', (c[0], y_+h/2, c[1]), (t[0], h, t[1]), tuple(giro if giro is not None else upp), (.92,.92,.90), True); PLZ.append((c[0], c[1], max(t)/2+.6)); est['bloques de la plaza'] += 1
    for d_, l_ in ((9, -9), (9, 9), (15, 0)): pz(d_, l_, (12.0, .55), .45)
    for k in range(3): pz(21+k*.9, -7, (7.0, .9), .3*(k+1))
    for k in range(5): pz(21, 5+k*2.7, (1.2, 1.2), .5+.15*(k % 3))
    pz(30, -2, (16.0, .7), .9); pz(36, 8, (9.0, .55), .45, npp)
    if HITO:      # saltos de gato y precisiones: muros enfrentados a distancias crecientes y muretes finos en serie
        for k, g_ in enumerate((2.6, 3.1, 3.6)): pz(44, -16+k*9, (.4, 4.0), 2.3); pz(44, -16+k*9+g_, (.4, 4.0), 2.0)
        for k in range(7): pz(14+k*2.1+.1*k*k, -20, (2.4, .30), .6+.12*(k % 4))
        for k in range(5): pz(14+k*2.6, 20, (.30, 2.4), .9, None)

VIS0 = Polygon([mpp-upp*12, mpp+upp*12, mpp+upp*24+npp*62, mpp-upp*24+npp*62])
if os.environ.get('SALIDA'):      # la vista del monumento desde la salida, sin parques delante
    _q = [float(k) for k in os.environ['SALIDA'].split(',')]; VIS0 = unary_union([VIS0, LineString([xz(Point(*plano(_q[k], _q[k+1]))).coords[0] for k in (0, 2)]).buffer(9)])
hue = libre.intersection(zona.buffer(-3)).difference(OC.buffer(3)).difference(CZ.buffer(2)).difference(VIS0)
if VIALS:      # con calles reales, solo dentro de parques, jardines, zonas de juego y plazas de verdad, y lejos de los árboles
    _pq = [xz(p).buffer(0) for e in E if e.get('tags', {}).get('leisure') in ('park', 'garden', 'playground', 'pitch', 'fitness_station') or e.get('tags', {}).get('place') == 'square' or (e.get('tags', {}).get('highway') == 'pedestrian' and (e['type'] == 'relation' or e['tags'].get('area') == 'yes')) for p in polys(e)]
    _pq = unary_union(_pq) if _pq else Polygon(); _ar = unary_union([Point(q[0], q[1]).buffer(1.6) for q in ARB]) if ARB else Polygon(); hue = hue.intersection(_pq).difference(_ar).difference(CZ.buffer(4)).difference(PASEO); _fx = unary_union([g_ for e in E if e.get('tags', {}).get('amenity') == 'fountain' or e.get('tags', {}).get('historic') or e.get('tags', {}).get('tourism') == 'artwork' for g_ in ([xz(Point(*plano(e['lat'], e['lon']))).buffer(26)] if e['type'] == 'node' else [xz(q_).buffer(24) for q_ in polys(e)])]) if CAR else Polygon(); hue = hue.difference(_fx)      # nunca encima de una fuente o un monumento
    if CAR: hue = hue.difference(unary_union([xz(q_).buffer(1) for e in E if (e.get('tags', {}).get('name') or '').lower().startswith(('plaza', 'plaça', 'paseo', 'passeig')) for q_ in polys(e)]))
    print('parques y plazas reales m2', round(_pq.area), 'aprovechables', round(hue.area))
import estacion
if estacion.zona(sys.modules[__name__]) is not None: _ez = estacion.zona(sys.modules[__name__]); hue = hue.difference(_ez.buffer(4)); RES = RES.union(_ez)      # el skatepark de la Estación ocupa su sitio
if COLOR:      # el eje monumental se queda como es: los módulos de parkour, apartados
    _ej = [xz(LineString([plano(41.37535, 2.1488), plano(41.3686, 2.1535)])).buffer(75)]+([palau.esta(sys.modules[__name__]).buffer(60)] if palau.esta(sys.modules[__name__]) is not None else []); hue = hue.difference(unary_union(_ej))
for _ in range(4 if VIALS else round(4*FA)):
    gs = piezas(hue.buffer(-.5), 150); best = None
    for g in gs:
        c = np.array(_pl(g, 1).coords[0]); R = g.exterior.distance(Point(c))
        if best is None or R > best[1]: best = (c, R)
    if best is None or best[1] < (6.5 if VIALS else 8.2): break
    c, R = best; hx, hz_ = min(13.0, R*.80), min(9.5, R*.58); PARK.append((c, hx, hz_)); hue = hue.difference(Point(c).buffer(R+26)); RES = RES.union(box(c[0]-hx-1.5, c[1]-hz_-1.5, c[0]+hx+1.5, c[1]+hz_+1.5))
def parque(c, hx, hz_, idx):
    X = (1.0, 0.0); Z = (0.0, 1.0); g_ = lambda a, b: float(suelo(c[0]+a, c[1]+b)); gx, gz = np.meshgrid(np.linspace(-hx, hx, 9), np.linspace(-hz_, hz_, 7)); Y = max(g_(a, b) for a, b in zip(gx.ravel(), gz.ravel()))+.06; lo = min(g_(a, b) for a, b in zip(gx.ravel(), gz.ravel())); CO = [(.36,.62,.74),(.93,.58,.30),(.45,.70,.48),(.80,.42,.46)][idx % 4]
    def bl(a, b, h, sx, sz, col=(1,1,1), mat='hormigon', y0=0.0): caja('parkour', 'detalle', mat, (c[0]+a, Y+y0+h/2, c[1]+b), (sx, h, sz), X, col, True)
    def ba(a0, b0, a1, b1, h, patas=True, r=.03):
        cable('parkour', (c[0]+a0, c[1]+b0), (c[0]+a1, c[1]+b1), Y+h, 'cromo_o', r)
        if patas:
            for a, b in ((a0, b0), (a1, b1)): prisma('parkour', 'detalle', 'cromo_o', (c[0]+a, Y, c[1]+b), .045, .045, h+.03, 8, choca=True)
    caja('parkour', 'detalle', 'caucho', (c[0], (Y+lo-.5)/2, c[1]), (2*hx, Y-lo+.5, 2*hz_), X, CO, True)
    e = min(1.0, hx/12)
    # línea de precisiones que sube, muros, barras, monos, laberinto de vallas y cubo con ventana
    for i, h in enumerate((.45, .8, 1.15, 1.5, 1.85, 2.2)): bl((-hx+1.4+i*2.3*e), -hz_+1.0, h, .75, .75)
    bl(-hx+1.0, 0, 3.4, .35, 6.0*e, (.95,.95,.95)); bl(-hx+3.6*e+.3, 1.2, 2.5, .35, 4.4*e, (.95,.95,.95)); bl(-hx+2.2*e, hz_-1.0, 1.1, 2.2*e, .5)      # pasillo de tic-tac
    for i in range(4): ba(-.8+i*2.5*e, -1.9, -.8+i*2.5*e, .5, 2.55+(i % 2)*.35)      # barras encadenadas
    for b in (1.5, 2.9): ba(-2.4*e, b, 3.0*e, b, .95+.35*(b > 2))      # barandillas de equilibrio
    for i in range(6): ba(4.4*e+i*.75, 2.2, 4.4*e+i*.75, 3.6, 2.45, False, .024)      # escalera de mono
    for b in (2.2, 3.6): ba(4.2*e, b, 4.6*e+4.2, b, 2.5, True, .035)
    for i in range(3): bl(-1.6*e+i*3.0*e, hz_-1.1, .9+.15*i, 1.9*e, .4)      # vallas seguidas
    bx_ = hx-2.0; bl(bx_, hz_-2.4, .75, 2.4, 2.4); bl(bx_, hz_-3.4, 1.25, 2.4, .4, y0=.75+0); bl(bx_, hz_-1.4, 1.25, 2.4, .4, y0=.75); bl(bx_, hz_-2.4, .3, 2.4, 2.4, y0=2.0)      # cubo con ventana
    for sg in (0, 1): bl(hx-1.2-sg*1.6, -hz_+3.0, 1.0+sg*1.0, 1.5, 2.2)
    for k in range(5): caja('parkour', 'detalle', 'pintada', (c[0]-hx+.2, Y+.5+k*.02, c[1]-hz_+1+k*(2*hz_-2)/4), (.05, .05, .05), X, (1,1,1))
    for a, b, gi, wq, hq in ((-hx+1.0-.18, 0, 0, 3.2, 1.6), (-hx+3.6*e+.3+.18, 1.2, 3, 3.0, 1.5)):
        n = (-1.0, 0.0) if a < -hx+1.5 else (1.0, 0.0); cuadro('parkour', 'detalleuv', 'pintadas', (c[0]+a, Y+1.35, c[1]+b), wq, hq, Z, n, (1,1,1), ((gi%3)/3, (gi//3)*.45+.05, (gi%3)/3+1/3, (gi//3)*.45+.45))
    for a, b in ((-hx+.4, -hz_+.4), (hx-.4, -hz_+.4), (hx-.4, hz_-.4), (-hx+.4, hz_-.4)): prisma('parkour', 'detalle', 'hierro', (c[0]+a, Y, c[1]+b), .07, .05, 5.0, 8, choca=True); prisma('parkour', 'detalle', 'farol', (c[0]+a, Y+5.0, c[1]+b), .16, .22, .3, 8); emite(c[0]+a, Y+4.8, c[1]+b, (1,.88,.70), 2.0, 1.8)
    for k in range(4): q = c+np.array([random.uniform(-hx*.6, hx*.6), random.uniform(-hz_*.5, hz_*.2)]); pon('pelota', q[0], q[1], (0, 1), Y+.0) if k < 2 else pon('cono', q[0], q[1], (0, 1), Y)
    for b in (-1, 1) if not VIALS else (): pon('banco', c[0]+b*hx*.4, c[1]+hz_+1.0, (0, 1), g_(b*hx*.4, hz_+1.0))
    est['parques de parkour'] += 1; return [round(float(q), 2) for q in (c[0], Y, c[1], hx, hz_)]
PQ = [parque(*p_, i) for i, p_ in enumerate(PARK)]
# --- PARKOUR: cables, farolas y mástiles
red = []
def ray(o, d, mx, H):
    """Primer edificio en línea recta con altura suficiente: distancia o None."""
    P = np.array(o)+np.outer(np.arange(.1, mx, .1), d); t = tope(P); i = np.where(t > -50)[0]
    return None if not len(i) else ((i[0]+1)*.1, t[i[0]]) if t[i[0]] > H else None
def guirnalda(a, b, y):
    """Banderines de fiesta mayor por encima del cable: solo adorno, no estorban las manos ni la cabeza."""
    if MODERNO: return
    a, b = np.array(a), np.array(b); L = np.linalg.norm(b-a); u = (b-a)/L; n = max(2, int(L/.45)); s_ = sec(*((a+b)/2))
    for k in range(n):
        c = a+u*(k+.5)*L/n; h = 4*.35*((k+.5)/n)*(1-(k+.5)/n); yy = y+.62-h
        vs = [(c[0]-u[0]*.16, yy, c[1]-u[1]*.16), (c[0]+u[0]*.16, yy, c[1]+u[1]*.16), (c[0], yy-.24, c[1])]; add((s_, 'parkour', 'detalle', 'pintada'), vs+vs, [(0,1,2),(3,5,4)], FIESTA[k%5])
def farola(p, y, giro):
    if MODERNO or VIALS:       # báculo de avenida con brazo, y a la altura de siempre las barras para colgarse
        q_ = (p[0]+giro[0]*1.5, p[1]+giro[1]*1.5); emite(q_[0], y+3.2, q_[1], CAL, 1.7); prisma('parkour', 'detalle', 'hierro', (p[0], y, p[1]), .17, .15, .5, 8, choca=True); prisma('parkour', 'detalle', 'hierro', (p[0], y+.5, p[1]), .085, .05, 7.0, 8); COL[sec(*p)]['cajas'].append(['parkour']+[round(q, 3) for q in (p[0], y+1.95, p[1], .13, 2.7, .13, 0)])
        caja('parkour', 'detalle', 'hierro', (p[0]+giro[0]*.85, y+7.45, p[1]+giro[1]*.85), (1.8, .07, .07), giro); caja('parkour', 'detalle', 'farol', (q_[0], y+7.38, q_[1]), (.8, .06, .28), giro)
        for u in (giro, (-giro[1], giro[0])): cable('parkour', (p[0]-u[0]*.95, p[1]-u[1]*.95), (p[0]+u[0]*.95, p[1]+u[1]*.95), y+2.72, r=.035)
        caja('parkour', 'detalle', 'hierro', (p[0], y+3.4, p[1]), (.62, .1, .62), giro, choca=True); est['farolas de pie'] += 1; return
    emite(p[0], y+2.4, p[1], CAL, 1.7); [emite(p[0]+a*.84*giro[0]+b*.84*-giro[1], y+2.42, p[1]+a*.84*giro[1]+b*.84*giro[0], CAL, .02, .85) for a, b in ((1,0),(-1,0),(0,1),(0,-1))]
    P_ = lambda y0, r0, r1, h, n=8, ch=False: prisma('parkour', 'detalle', 'hierro', (p[0], y+y0, p[1]), r0, r1, h, n, choca=ch)
    P_(0, .27, .25, .10, 8, True); P_(.10, .21, .19, .42, 8, True); P_(.52, .23, .21, .05); P_(.57, .17, .11, .22); P_(.79, .14, .13, .04); P_(.83, .085, .06, 1.72); P_(2.55, .10, .09, .05); P_(2.60, .06, .05, .68); P_(3.28, .13, .11, .06)
    COL[sec(*p)]['cajas'].append(['parkour']+[round(q, 3) for q in (p[0], y+1.95, p[1], .13, 2.7, .13, 0)])
    for u in (giro, (-giro[1], giro[0])):
        cable('parkour', (p[0]-u[0]*.95, p[1]-u[1]*.95), (p[0]+u[0]*.95, p[1]+u[1]*.95), y+2.72, r=.035)
        for s in (-1, 1):
            c = (p[0]+u[0]*s*.84, y+2.2, p[1]+u[1]*s*.84); prisma('parkour', 'detalle', 'hierro', (c[0], c[1]-.07, c[2]), .03, .075, .07, 6); prisma('parkour', 'detalle', 'farol', c, .075, .145, .38, 6)
            prisma('parkour', 'detalle', 'hierro', (c[0], c[1]+.38, c[2]), .185, .16, .03, 6); prisma('parkour', 'detalle', 'hierro', (c[0], c[1]+.41, c[2]), .16, .04, .13, 6); prisma('parkour', 'detalle', 'hierro', (c[0], c[1]+.54, c[2]), .022, .012, .09, 5)
            ca = (p[0]+u[0]*s*.42, y+2.52, p[1]+u[1]*s*.42); caja('parkour', 'detalle', 'hierro', ca, (.84, .03, .03), u, n=None)        # tirante bajo el brazo
    caja('parkour', 'detalle', 'piedra', (p[0], y+3.4, p[1]), (.62, .1, .62), giro, choca=True, ver=False); prisma('parkour', 'detalle', 'hierro', (p[0], y+3.34, p[1]), .30, .34, .05, 10); prisma('parkour', 'detalle', 'hierro', (p[0], y+3.39, p[1]), .34, .32, .06, 10); est['farolas de pie'] += 1
hechos = []; nt = 0; fars = []
if VIALS:      # farolas a pie de bordillo cada 30 m y solo en una acera si la calle es estrecha, como en la calle real; los cables y guirnaldas del casco antiguo aquí no pintan nada
    for p in piezas(CZ, 60):
        for r in [p.exterior, *p.interiors]:
            for s_ in np.arange(8, r.length-6, 30.0):
                a, b, m_ = (np.array(r.interpolate(k).coords[0]) for k in (s_-.6, s_+.6, s_)); d = (b-a)/max(math.dist(a, b), 1e-6); w = np.array([-d[1], d[0]]); w = -w if CZ.contains(Point(m_+w*.5)) else w; f_ = m_+w*1.2      # los brazos de colgarse miden 95 cm: que no asomen a la calzada
                if not zona.buffer(-3).contains(Point(f_)) or tope(np.array([f_, f_+w*1.6, f_+d, f_-d])).max() > -50 or any(math.dist(f_, h_) < 24 for h_ in fars) or RES.distance(Point(f_)) < 1.5 or CZ.distance(Point(f_)) < .5: continue
                y = float(suelo(*f_)); fars.append(f_); farola(f_, y, tuple(-w)); red.append((f_, y+2.72, 'barra', d)); red.append((f_, y+3.45, 'pie', d))
for e in ([] if VIALS else E):
    t = e.get('tags', {})
    if e['type'] != 'way' or 'highway' not in t or t.get('area') == 'yes' or 'tunnel' in t or t['highway'] in ('steps', 'cycleway', 'corridor', 'secondary', 'tertiary', 'primary'): continue
    g = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).intersection(zona.buffer(-2))
    for ls in (g.geoms if hasattr(g, 'geoms') else [g]):
        if ls.geom_type != 'LineString' or ls.length < 3: continue
        s = 1.2; k = 0
        while s < ls.length-.6:
            a, b = ls.interpolate(max(s-.4, 0)), ls.interpolate(min(s+.4, ls.length)); m_ = ls.interpolate(s); q = np.array([m_.x, m_.y]); d = np.array([b.x-a.x, b.y-a.y]); d /= max(np.linalg.norm(d), 1e-6); w = np.array([-d[1], d[0]]); s += 3.3
            if RES.contains(Point(q)) or RES.distance(Point(q)) < 2.4 or CERR.contains(Point(q)) or any(math.dist(q, h_) < 2.7 for h_ in hechos) or tope(q[None])[0] > -50 or (altos.area and Point(q).distance(altos) < 1.6): continue
            y = float(suelo(*q)); Y = y+3.1; r1, r2 = ray(q, w, 24, Y+.3), ray(q, -w, 24, Y+.3); hechos.append(q); nt += 1; k += 1
            if r1 and r2 and r1[0]+r2[0] < 34 and r1[0]+r2[0] > 1.6:
                A_, B_ = q+w*(r1[0]+.05), q-w*(r2[0]+.05); M = (A_+B_)/2; cable('parkour', A_, B_, Y); est['cables de calle'] += 1; red.append((M, Y, 'barra', w))
                if k % 8 == 1:    # farol colgado encima del cable (no estorba al balanceo)
                    c = q+w*.0; prisma('parkour', 'detalle', 'hierro', (c[0], Y+.03, c[1]), .02, .02, .28, 5); prisma('parkour', 'detalle', 'farol', (c[0], Y+.3, c[1]), .13, .19, .42, 6); prisma('parkour', 'detalle', 'hierro', (c[0], Y+.72, c[1]), .25, .03, .18, 6); emite(c[0], Y+.5, c[1], CAL, 1.0, 1.1); est['faroles colgados'] += 1
                if k % 2 == 0: guirnalda(A_, B_, Y)
                if min(r1[1], r2[1]) > y+10:   # segundo nivel
                    cable('parkour', A_, B_, y+7.9); est['cables altos'] += 1; red.append((M, y+7.9, 'alta', w))
                if r1[0]+r2[0] > 7.5:       # calle ancha: farolas junto a las dos aceras, alternas
                    lado = w*(r1[0]-2.1) if k % 2 else -w*(r2[0]-2.1); f_ = q+lado
                    if tope(np.array([f_, f_+w, f_-w])).max() < -50 and all(math.dist(f_, h_) > 24 for h_ in fars): fars.append(f_); farola(f_, float(suelo(*f_)), tuple(d)); red.append((f_, float(suelo(*f_))+3.45, 'pie', w))
            else:
                if all(math.dist(q, h_) > 24 for h_ in fars): fars.append(q); farola(q, y, tuple(d)); red.append((q, y+2.72, 'barra', w)); red.append((q, y+3.45, 'pie', w))
                elif k % 4 == 0:        # tramo abierto: guirnalda entre dos postes
                    A_, B_ = q+w*2.2, q-w*2.2
                    if tope(np.array([A_, B_])).max() > -50: continue
                    for c in (A_, B_): prisma('parkour', 'detalle', 'hierro', (c[0], y-.1, c[1]), .07, .05, 3.9, 7, choca=True); prisma('parkour', 'detalle', 'farol', (c[0], y+3.8, c[1]), .12, .18, .3, 7); emite(c[0], y+3.95, c[1], CAL, .6, .9)
                    cable('parkour', A_, B_, Y); guirnalda(A_, B_, Y); est['guirnaldas entre postes'] += 1; red.append((q, Y, 'barra', w))
BD = [shapely.affinity.translate(g, *D[i]) for i, g in enumerate(BR)]; t1 = STRtree(BD); med = []
for m_, w, w0, ids, nom_ in mues:
    if ids[0] == ids[1]: med.append((1.0, w0, w0, nom_, 'misma')); continue
    a, b = m_+w*.01, m_-w*.01; M_ = m_+(D[ids[0]]+D[ids[1]])/2; q = ancho(M_, w, t1, BD)
    if q: med.append((q[0]/w0, w0, q[0], nom_, 'otra'))
es = [m for m in med if m[1] <= 6]; len(es) and print('  calles de hasta 6 m: puntos', len(es), 'ancho %.1f -> %.1f m' % (np.median([m[1] for m in es]), np.median([m[2] for m in es])), 'al triple o más:', sum(m[0] >= 2.95 for m in es), 'mediana x%.2f' % np.median([m[0] for m in es]))
md = np.array([m[0] for m in med]); len(md) and print('CALLES medidas', len(med), 'ancho real mediano %.1f -> %.1f m' % (np.median([m[1] for m in med]), np.median([m[2] for m in med])), 'veces: mín %.2f p10 %.2f mediana %.2f' % (md.min(), np.percentile(md, 10), np.median(md)), 'por debajo de 2.9:', int((md < 2.9).sum())); print('cortas', collections.Counter((m[3], m[4]) for m in med if m[0] < 2.9))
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
            cable('parkour', e1, e2, Y+.0, r=.03)
        nb = 1 if gap <= 3.4 else 1+max(1, math.ceil((gap-2.6)/2.95)); cadena.append((o, top, n, gap, dst, Y, nb))
        for q in range(nb):
            c = o+n*(gap/2 if nb == 1 else 1.3+(gap-2.6)*q/(nb-1)); cable('parkour', c-u*w, c+u*w, Y, r=.035); red.append((c, Y, 'cruce', u))
        est['cruces de azotea con barra'] += 1
# --- GRAN ESCALA: andamios, grúa y ruta
def lejosde(q, L_, d): return all(math.dist(q, o) > d for o in L_)
andas = []
for A_, B_, u, n, l, gy, lib in sorted(frentes, key=lambda f: -f[4]):
    m_ = (A_+B_)/2
    if len(andas) >= 14*FA or l < 7.5 or lib < 7 or not lejosde(m_, andas, 38) or not zona.buffer(-3).contains(Point(m_)): continue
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
# la grúa, en el claro más grande (en un pueblo recreado, ninguna: ahí no hay grúa de verdad)
_cjg, _cbg = caja, cable
if CAR or COLOR: caja = cable = lambda *a_, **k_: None      # ni en Montjuïc, que se copia tal como es
from shapely.ops import polylabel
VISTA = Polygon()
if cand: _, v_, mp_, up_, np_, L_ = max(cand, key=lambda c: c[0]); VISTA = Polygon([mp_-up_*9, mp_+up_*9, mp_+up_*24+np_*75, mp_-up_*24+np_*75])      # delante de la Catedral se ve la Catedral
gr = max(piezas(libre.intersection(zona).difference(VISTA.buffer(6)).difference(RES.buffer(6)).buffer(-1)), key=lambda g: g.area); gc = np.array(polylabel(gr, 1).coords[0]); gy = float(suelo(*gc)); HG = 27.0; cat_ = (lambda g_: g_.centroid if not g_.is_empty else zona.centroid)(unary_union([v[0] for v in base0 if v[10]])); dg = np.array([cat_.x, cat_.y])-gc; dg /= np.linalg.norm(dg); wg = np.array([-dg[1], dg[0]]); AM = (.93,.66,.08)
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
for q in np.arange(4, LB-1, 3.0): c = gc+dg*q; cable('parkour', c-wg*1.1, c+wg*1.1, gy+HG-.45, r=.035); None if CAR or COLOR else red.append((c, gy+HG-.45, 'grua', wg))
caja, cable = _cjg, _cbg
if not (CAR or COLOR): est['grúas'] += 1
OCU = [gc]
# ruta larga que une los sitios míticos por las calles
import heapq
gra = collections.defaultdict(dict)
for l_, _ in EJES:
    c = [tuple(np.round(q, 1)) for q in l_.coords]
    for a, b in zip(c[:-1], c[1:]):
        d = math.dist(a, b); q_ = np.array(a)+np.outer(np.linspace(0, 1, max(3, int(d))), np.array(b)-np.array(a)); q_ = q_+desp(q_); d *= 1+40*(tope(q_).max() > -50 or any(RES.contains(Point(o_)) or CERR.contains(Point(o_)) for o_ in q_)); gra[a][b] = d; gra[b][a] = d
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
def rumbo(b): return np.array([math.sin(b)*COSG-math.cos(b)*SENG, -(math.sin(b)*SENG+math.cos(b)*COSG)])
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
            if RES.contains(Point(p_)) or tope(np.array([p_, p_+w*.6, p_-w*.6, p_+d*.6, p_-d*.6])).max() > -50: continue
            h = min((math.dist(p_, q) for q in obst), default=9)
            if mej is None or min(h, 1.1) > mej[0]+.05: mej = (min(h, 1.1), p_)
        o.append(mej[1] if mej else c)
    return LineString(o).simplify(.12)
RT = shapely.segmentize(aparta(RT), 3.0); print('ruta', round(RT.length), 'm', paradas)
fle = []
for q in ([] if VIALS else np.arange(4, RT.length, 7.0)):
    a, b = (np.array(RT.interpolate(k).coords[0]) for k in (q-.4, q+.4)); d = b-a
    if np.linalg.norm(d) < .1: continue
    d /= np.linalg.norm(d); w = np.array([-d[1], d[0]]); c = (a+b)/2
    if tope(c[None])[0] > -50 or any(math.dist(c, o) < 4 for o in fle): continue
    fle.append(c)
    for sg in (-1, 1):       # flecha pintada en el suelo
        P_ = [c+d*.55, c+d*.25, c+w*sg*.6-d*.35, c+w*sg*.6-d*.05]; vs = [(x[0], float(suelo(*x))+.025, x[1]) for x in P_]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec(*c), 'parkour', 'detalle', 'pintura'), vs, [(0,1,2),(0,2,3)] if nn[1] > 0 else [(0,2,1),(0,3,2)], (.98,.76,.10))
# --- AMBIENTE: la calle amueblada
pas_ = [np.array(q[0]) for q in red if q[2] != 'cruce' and q[2] != 'grua']; PT = shapely.STRtree([Point(q) for q in pas_]); POS = [f for f in fars]
shapely.prepare(VISTA); shapely.prepare(RES); shapely.prepare(RT)
def cabe(q, rr, eje=1.5):
    if not zona.buffer(-1.5).contains(Point(q)) or tope(np.array([q, q+[rr, 0], q-[rr, 0], q+[0, rr], q-[0, rr]])).max() > -50: return False
    if any(math.hypot(q[0]-o[0], q[1]-o[1]) < rr+o[2] for o in OCU2): return False
    if RT.distance(Point(q)) < rr+1.5 or VISTA.contains(Point(q)) or CERR.contains(Point(q)) or RES.distance(Point(q)) < rr+.3: return False        # el carril de la ruta, libre
    return PT.query(Point(q).buffer(rr+eje), predicate='intersects').size == 0
OCU2 = [(c[0], c[1], 3.4) for c in POZ]+PLZ+[(*f, 1.0) for f in fars]+[(gc[0], gc[1], 3.5)]+[(o[0], o[2], 1.0) for o in []]+[(*a, 5.0) for a in andas]+[(a[0]+a[3]*o, a[2]+a[4]*o, 1.5) for a in ABE if a[5] == 0 for o in (1.2, 3.4)]; CZB = CZ.buffer(.8)
def mete(nom, q, rr, n, eje=1.5, **k):
    if not cabe(q, rr, eje) or (not CZ.is_empty and CZB.contains(Point(q))): return False
    OCU2.append((q[0], q[1], rr)); pon(nom, q[0], q[1], n, **k); return True
for g_ in piezas(PASEO, 200):       # doble fila de plátanos cada 7 m (los reales no están todos en OSM) y, entre medias, quioscos y puestos de flores
    r_ = np.array(g_.minimum_rotated_rectangle.exterior.coords); e1, e2 = r_[1]-r_[0], r_[2]-r_[1]; dl = e1 if np.linalg.norm(e1) > np.linalg.norm(e2) else e2; Ll = np.linalg.norm(dl); dl = dl/Ll; wl = np.array([-dl[1], dl[0]]); c0_ = np.array(g_.minimum_rotated_rectangle.centroid.coords[0])
    for k, t_ in enumerate(np.arange(-Ll/2+3, Ll/2-2, 7.0)):
        q_ = c0_+dl*t_; ln = LineString([q_-wl*40, q_+wl*40]).intersection(g_); ln = max(ln.geoms, key=lambda l: l.length) if hasattr(ln, 'geoms') and len(ln.geoms) else ln
        if ln.is_empty or ln.length < 5: continue
        a_, b_ = np.array(ln.coords[0]), np.array(ln.coords[-1]); w_ = (b_-a_)/ln.length
        for p_ in (a_+w_*1.3, b_-w_*1.3): OCU2.append((*p_, .7)); pon('platano', p_[0], p_[1], tuple(dl), e=random.uniform(1.0, 1.2)); est['plátanos del paseo'] += 1
        if k % 3 == 1:
            for p_ in (a_+w_*3.0, b_-w_*3.0): mete(('quiosco', 'flores', 'puesto', 'banco')[(k//3) % 4], p_+dl*3.5, 1.7, tuple(w_), -.6)
A4C = [(.150,.152,.160), (.62,.64,.66), (.05,.13,.42), (.55,.03,.04), (.36,.38,.40), (.86,.86,.84), (.08,.22,.17), (.44,.40,.33)]      # negro, plata, azul, rojo, gris, blanco, verde, arena
# --- el coche a medida (avant.py), en la plaza, delante de la salida y de tres cuartos
def _libre_a4(q, f):
    c = [q+f*o for o in (-1.7, 0, 1.7)]
    return all(zona.buffer(-1.5).contains(Point(k)) and tope(np.array([k, k+[1.3, 0], k-[1.3, 0], k+[0, 1.3], k-[0, 1.3]])).max() <= -50 and not any(math.hypot(k[0]-o[0], k[1]-o[1]) < 1.3+o[2] for o in OCU2) and RT.distance(Point(k)) > 2.4 and not CERR.contains(Point(k)) and RES.distance(Point(k)) > 1.4 and PT.query(Point(k).buffer(1.8), predicate='intersects').size == 0 and (CZ.is_empty or not CZB.contains(Point(k))) for k in c)
A4 = None; _a4o = (mpp, npp, upp)
if os.environ.get('SALIDA'):      # el coche espera junto a donde se empieza, en la acera o la plaza
    _k = [float(k) for k in os.environ['SALIDA'].split(',')]; _p0, _p1 = (np.array(xz(Point(*plano(_k[i], _k[i+1]))).coords[0]) for i in (0, 2)); _n = (_p1-_p0)/max(np.linalg.norm(_p1-_p0), 1e-6); _a4o = (_p0, _n, np.array([-_n[1], _n[0]]))
    _cab = lambda q, f: all(zona.buffer(-1.5).contains(Point(k)) and tope(np.array([k, k+[1.3, 0], k-[1.3, 0], k+[0, 1.3], k-[0, 1.3]])).max() <= -50 and CZ.distance(Point(k)) > 1.2 and not any(math.hypot(k[0]-o[0], k[1]-o[1]) < 1.3+o[2] for o in OCU2) and not MARX.agua.intersects(Point(k).buffer(2)) for k in (q+f*o for o in (-1.7, 0, 1.7))) and abs(float(suelo(*(q+f*2)))-float(suelo(*(q-f*2)))) < .5
    _pr = [(d_, l_) for d_ in np.arange(-24, 40, 2.) for l_ in np.arange(-26, 26.1, 2.) if math.hypot(d_, l_) > 5 and not (abs(l_) < 3 and d_ > 0)]
    for d_, l_ in sorted(_pr, key=lambda k: abs(math.hypot(*k)-11)-(6 if k[0] > 2 else 0)):
        q = _p0+_n*d_+_a4o[2]*l_; f = next((g for w_ in (0, .8, 1.57, 2.36) for g in [_n*math.cos(w_)+_a4o[2]*math.sin(w_)] if _cab(q, g)), None)
        if f is not None: A4 = [q, f]; [OCU2.append((*(q+f*o), 1.4)) for o in (-1.7, 0, 1.7)]; pon('a4', q[0], q[1], f, col=A4C[0]); print('a4 en', q.round(1), 'a', round(math.hypot(d_, l_), 1), 'm de la salida'); break
for d_, l_ in () if A4 else sorted(((d_, l_) for d_ in np.arange(8, 23.1, 1.) for l_ in np.arange(-13, 13.1, 1.) if abs(l_) >= 4), key=lambda k: abs(k[0]-17)+abs(abs(k[1])-5.5)):
    q = mpp+npp*d_+upp*l_; f = npp*math.cos(.75)-upp*math.copysign(math.sin(.75), l_)
    if _libre_a4(q, f): A4 = [q, f]; [OCU2.append((*(q+f*o), 1.4)) for o in (-1.7, 0, 1.7)]; pon('a4', q[0], q[1], f, col=A4C[0]); print('a4 en', q, 'a', d_, l_); break
if A4:      # a su lado, el mismo modelo en otros colores
    lt = np.array([A4[1][1], -A4[1][0]]); fila = lambda g_: [] if VIALS else [o for o in (3.5, 6.4, 9.3, 12.2) if _libre_a4(A4[0]+lt*o*g_, A4[1])]
    LADO_A4 = max((1, -1), key=lambda g_: len(fila(g_))); k_ = 1
    for o in fila(LADO_A4): q = A4[0]+lt*o*LADO_A4; [OCU2.append((*(q+A4[1]*z_), 1.4)) for z_ in (-1.7, 0, 1.7)]; pon('a4b', q[0], q[1], A4[1], col=A4C[k_]); k_ += 1
    print('a4 en fila', k_)
if A4 is None: print('Error: a4 sin sitio')
PARA = [(.93,.90,.82),(.72,.16,.13),(.16,.36,.30),(.95,.75,.35)]
for c, n, ti, lib, w, u in tiendas:
    c = np.array(c); n = np.array(n); u = np.array(u)
    if lib < 5: continue
    ter_ = int(abs(c[0])*7+abs(c[1])*3)
    if VIALS and ti not in (3, 6) and ter_ % 3 == 0: continue      # una terraza o una jardinera menos de cada tres
    if ti == 3: mete('flores', c+n*.75+u*w*.2, .9, n, 0); mete('flores', c+n*.75-u*w*.45, .9, n, 0)
    elif ti == 6: mete('fruta', c+n*.75, .9, n, 0); mete('fruta', c+n*.75+u*1.95, .9, n, 0)
    elif ti in (2, 5, 10, 11, 14, 16):
        pc = PARA[(ti+int(c[0])) % 4]; None if VIALS and ter_ % 3 else mete('pizarra', c+n*.8+u*(w/2+.2), .35, n, 0)      # la pizarra es solo adorno; mesas y jardineras se saltan: no se quitan
        for o in (-1.5, 1.5):
            q = c+n*2.3+u*o
            if mete('mesa', q, 1.05, n, .3, col=(1,1,1)):
                for a in ((0, 3.14) if VIALS else (0, 2.1, 4.2)): g_ = np.array([math.cos(a+o), math.sin(a+o)]); pon('silla', *(q+g_*.68), -g_)
                if o < 0: x = q+u*1.5; pon('sombrilla', x[0], x[1], n, col=pc)
    else: mete(random.choice(('jardinera', 'pizarra', 'jardinera')), c+n*.7+u*(w/2+.1), .5, n, 0)
COLO = [(.86,.87,.88),(.08,.09,.10),(.55,.57,.60),(.62,.08,.07),(.10,.20,.42),(.90,.88,.80),(.18,.30,.24),(.93,.75,.08)]
esq = 0
for A_, B_, u, n, l, gy, lib in sorted(frentes, key=lambda f: -f[4]):
    if lib < 7 or l < 9: continue
    esq += 1
    if VIALS: continue
    if esq % 4 == 0:      # fila de coches aparcados en paralelo
        for q in np.arange(3.0, l-2.4, 5.6):
            nom = random.choices(('turismo', 'ranchera', 'taxi', 'furgoneta', 'coche_tapado', 'a4b'), (4, 3, 2, 1.5, .5, 1))[0]; c = A_+u*q+n*5.4
            if all(cabe(c+u*o, 1.1, .1) for o in (-1.6, 0, 1.6)): [OCU2.append((*(c+u*o), 1.2)) for o in (-1.6, 0, 1.6)]; pon(nom, c[0], c[1], u if random.random() < .8 else -u, col=(.95,.72,.05) if nom == 'taxi' else (1,1,1) if nom == 'coche_tapado' else random.choice(A4C) if nom == 'a4b' else random.choice(COLO)); est['coches'] += 1
    elif esq % 4 == 1:    # motos en batería
        for q in np.arange(2.0, min(l-1, 9), 1.15): mete('moto', A_+u*q+n*3.9, .5, n, .3, col=random.choice(COLO)) if random.random() < .75 else None
    c = A_+u*(l*.5+1.3)+n*2.9; mete(random.choice(('mupi', 'banderola', 'banderola', 'senal')), c, .7, u, .4, col=(random.randrange(8)/8+.03, 1, 1))
    for q in np.arange(random.uniform(1, 6), l, 13): mete('bolsa', A_+u*q+n*.8, .5, n, 0)
for A_, B_, u, n, l, gy, lib in frentes:
    if lib < 6: continue
    for q in ([] if VIALS else np.arange(random.uniform(1, 4), l, 8.5)): mete('platano', A_+u*q+n*4.2, .7, n, .9, e=random.uniform(.85, 1.15), col=(random.uniform(.9, 1.1),)*3)
    for q in ([] if VIALS else np.arange(random.uniform(1, 3), l, 4.6)):
        nom = random.choices(('banco', 'aparcabici', 'jardinera', 'contenedor', 'papelera', 'buzon', 'naranjo'), (5, 3, 4, 2, 4, 1, 4))[0]; c = A_+u*q+n*3.4
        if VIALS and random.random() < .72: continue
        if nom == 'contenedor':
            for k, cc in enumerate(((.95,.80,.12),(.12,.36,.62),(.16,.50,.24))): mete(nom, c+u*k*1.7, .8, n, .6, col=cc)
        elif nom == 'aparcabici':
            if mete(nom, c, 1.0, n, .6): [pon('bici', *(c+u*o), (n+u*.12)/np.linalg.norm(n+u*.12), col=random.choice([(.75,.12,.10),(.12,.30,.55),(.9,.9,.88),(.15,.45,.35)])) for o in (-1.05, -.15, .75) if random.random() < .8]
        else: mete(nom, c, 1.0 if nom in ('banco', 'jardinera') else .5, n if nom != 'banco' else (n if random.random() < .5 else -n), .6)
FPAR = []      # farolas de pared: de pie en calle ancha, de pared solo en la estrecha y separadas
for A_, B_, u, n, l, gy, lib in frentes:
    for q in (np.arange(2.7, l-.5, 10.8) if not VIALS else [l/2] if lib < 7.5 and all(math.dist((A_+B_)/2, o_) > 22 for o_ in FPAR+fars) else []): c = A_+u*q; FPAR.append(np.array(c)); pon('farol_pared', c[0], c[1], n, float(suelo(*(c+n)))+2.35, .82); c = c+n*.42; emite(c[0], gy+3.5, c[1], CAL, .6, 1.0)
    for q in np.arange(random.uniform(2, 60), l, 60): c = A_+u*q+n*.5; nom = 'armario'; mete(nom, c, .4, n, 0) if tope(np.array([c]))[0] < -50 else None
for q in pas_[::11]:
    c = q+np.array([.9, .5]); y = float(suelo(*c)); INST[sec(*c)]['vapor'].append([round(float(w_), 3) for w_ in (c[0], y, c[1], random.random()*6.28, random.uniform(.8, 1.3), 1, 1, 1)]); prisma('ambiente', 'detalle', 'hierro', (c[0], y-.02, c[1]), .34, .34, .035, 12)
from PIL import ImageDraw as _ID, ImageFont as _IF
PC_, PF_ = (2, 32) if FA < 2 else (4, 64); noms = []; ejd = [(deforma(l_, 4), nm) for l_, nm in EJES if nm]; ejt = STRtree([a for a, _ in ejd]); placas = []
for A_, B_, u, n, l, gy, lib in frentes:
    for q in ([1.0, l-1.0] if l > 9 else [l/2]):
        c = A_+u*q; k = int(ejt.nearest(Point(c+n*3))); nm = ejd[k][1]
        if ejd[k][0].distance(Point(c)) > 16: continue
        cn = [(a, b) for a, b, k_ in placas if k_ == nm]
        if any(math.dist(c, a) < 26 for a, _ in cn): continue
        if nm not in noms: noms.append(nm)
        placas.append((c, n, nm)); i_ = noms.index(nm); y_ = float(suelo(*(c+n))); cuadro('estimado', 'detalleuv', 'placa', (c[0]+n[0]*.17, y_+3.42, c[1]+n[1]*.17), 1.5, .47, u, n, (1,1,1), ((i_%PC_)/PC_, (i_//PC_)/PF_, (i_%PC_+1)/PC_, (i_//PC_+1)/PF_)); caja0('estimado', 'detalle', 'piedra', (c[0]+n[0]*.07, y_+3.42, c[1]+n[1]*.07), (1.56, .53, .18), u)
est['placas de calle'] = len(placas); im_ = Image.new('RGB', (512*PC_, 80*PF_), (228, 224, 214)); dr_ = _ID.Draw(im_); fu_ = sys.argv[10] if len(sys.argv) > 10 else None
for i_, nm in enumerate(noms[:PC_*PF_]):
    a, b = nm.split(' ', 1) if ' ' in nm else ('', nm); b = b.replace('de la ', 'DE LA ').replace('dels ', 'DELS ').replace('del ', 'DEL ').replace('de ', 'DE '); x, y_ = (i_%PC_)*512, (i_//PC_)*80; dr_.rectangle((x+3, y_+3, x+508, y_+76), outline=(40, 40, 44), width=2)
    for t_, yy, sz in ((a.upper(), 20, 26), (b.upper(), 52, 42)):
        f = _IF.truetype(fu_, sz) if fu_ else _IF.load_default(sz)
        while f.getlength(t_) > 480: sz -= 2; f = _IF.truetype(fu_, sz) if fu_ else _IF.load_default(sz)
        dr_.text((x+256, y_+yy), t_, font=f, fill=(24, 24, 30), anchor='mm')
im_.save(OUT+'/mapa_placas.png'); print('calles con placa', len(noms), noms[:6])
# semáforos y pasos de cebra donde hay calzada
sem = []; BOCAS_M = []
if VIALS:
    _DM = json.load(open(os.environ['VIALS'])); _pt = lambda q: np.array(xz(Point(*plano(q[0], q[1]))).coords[0]); _PS = [(_pt(q), q[2]) for q in _DM['pasos']]; _SM = [(_pt(q), q[2]) for q in _DM['semaforos']]
    VI.pinta(_PS, [p for p, _ in _SM])
    for p_, k_ in _SM:      # semáforos del inventario, mirando a los coches que llegan
        if any(math.dist(p_, o) < 1.2 for o in sem) or not zona.buffer(-2).contains(Point(p_)) or tope(p_[None])[0] > -50: continue
        if CZ.contains(Point(p_)): b_ = np.array(shapely.shortest_line(CZ.boundary, Point(p_)).coords[0]); v_ = b_-p_; p_ = b_+v_/max(np.linalg.norm(v_), 1e-6)*.7
        if tope(p_[None])[0] > -50 or CZ.contains(Point(p_)): continue
        v_ = min(VI.vias, key=lambda v: v['l'].distance(Point(p_))); t_ = v_['l'].project(Point(p_)); a, b = (np.array(v_['l'].interpolate(min(max(t_+o, 0), v_['l'].length)).coords[0]) for o in (-1, 1)); d = (b-a)/max(math.dist(a, b), 1e-6)
        sem.append(p_); pon('semaforo', p_[0], p_[1], -d); OCU2.append((*p_, .5))
    if _DM.get('arbres'):      # los de parques y plazas, del inventario municipal, si OSM no los tiene ya
        _ta = STRtree([Point(q[0], q[1]) for q in ARB]) if ARB else None
        for q in _DM['arbres']:
            p_ = _pt(q)
            if MARX.hay and (MARX.agua.distance(Point(p_)) < 2.5 or MARX.arena.contains(Point(p_)) or MARX.roca.distance(Point(p_)) < 2): continue      # algas, barcos y rocas: un árbol sobre el agua o la playa solo vale si está en el mapa
            if zona.buffer(-1).contains(Point(p_)) and tope(p_[None])[0] < -50 and (_ta is None or not len(_ta.query(Point(p_).buffer(2.5), predicate='intersects'))): ARB.append((float(p_[0]), float(p_[1]), {'species': q[2], 'foto': 1}))
    _MAT = unary_union([xz(p).buffer(0) for e in E if e.get('tags', {}).get('natural') in ('scrub', 'dune', 'heath') for p in polys(e)]+[Point(9e6, 9e6).buffer(1)]); shapely.prepare(_MAT)
    _PQ = unary_union([xz(p).buffer(0) for e in E if e.get('tags', {}).get('leisure') in ('park', 'garden') or e.get('tags', {}).get('natural') == 'wood' for p in polys(e)]+[Point(9e6, 9e6).buffer(1)]); shapely.prepare(_PQ); _enparque = lambda q: _PQ.contains(Point(q)); _LAG = getattr(sys.modules[__name__], 'LAGO', Polygon())
    if CAR == 'costa': _LAG = unary_union([_LAG, PUMP.buffer(1.0), SALR, ROSA]+[xz(p).buffer(0) for e in E if e.get('tags', {}).get('leisure') in ('pitch', 'swimming_pool', 'track') for p in polys(e)]); shapely.prepare(_LAG)      # ni en pistas, ni en piscinas, ni en la sal
    _FUE = unary_union([xz(p).buffer(.3) for e in E if e.get('tags', {}).get('amenity') == 'fountain' for p in polys(e)]+[Point(9e6, 9e6).buffer(1)]); shapely.prepare(_FUE)      # la foto aérea confunde el agua de las fuentes con copas
    for x_, z_, t in ARB:      # árboles reales, uno a uno
        q_ = np.array([x_, z_])
        if _FUE.contains(Point(q_)) or CZ.contains(Point(q_)) or (MARX.hay and MARX.agua.contains(Point(q_))): continue
        if palau.piedras(sys.modules[__name__]) is not None and palau.piedras(sys.modules[__name__]).contains(Point(q_)): continue      # los cipreses de les Cascades los pone palau.py
        sp = (t.get('species') or t.get('genus') or '').lower(); _pin = 'pinus' in sp or 'cupress' in sp or 'pine' in sp or (CAR == 'costa' and not sp and _enparque(q_) and (int(x_*7)+int(z_*11)) % 5 < 2)
        if CAR == 'costa' and (_LAG.contains(Point(q_)) or naciones.cerca(sys.modules[__name__], x_, z_)): continue
        if CAR == 'costa' and t.get('foto') and not sp and not _enparque(q_) and (_MAT.contains(Point(q_)) or CZ.distance(Point(q_)) > 11 and TIERRA.contains(Point(q_))):      # mancha verde en duna o solar: matorral
            pon('arbusto', x_, z_, (math.cos(x_), math.sin(x_)), e=random.uniform(.8, 1.7), col=(random.uniform(.8, 1.1),)*3); est['arbustos vistos en la foto'] += 1; continue
        _pal = not _pin and any(w_ in sp for w_ in ('phoenix', 'washington', 'chamaerops', 'palm')) or (CAR == 'costa' and not sp and ((MARX.hay and MARX.agua.distance(Point(q_)) < 170) or (int(x_*3)+int(z_*5)) % (6 if _enparque(q_) else 3) == 0)); pon('pino' if _pin else 'palmera' if _pal else 'naranjo' if CAR == 'costa' and not sp and int(x_*7) % 2 and not _enparque(q_) else 'platano', x_, z_, (1, 0), e=random.uniform(.95, 1.3), col=(random.uniform(.88, 1.1),)*3); OCU2.append((x_, z_, .7)); est['árboles vistos en la foto aérea (posición medida, especie estimada)' if t.get('foto') else 'árboles reales'] += 1; est['palmeras'] += int(_pal)
        cuadro_ = [(x_+a*.55, z_+b*.55) for a, b in ((-1,-1),(1,-1),(1,1),(-1,1))]; VI.poli(cuadro_, 'suelo', (.45,.36,.28), .01)
    for q in _DM['bancos']:      # bancos del inventario municipal, de cara a la acera
        p_ = _pt(q)
        if not zona.buffer(-3).contains(Point(p_)) or tope(p_[None])[0] > -50 or CZ.contains(Point(p_)) or any(math.hypot(p_[0]-o[0], p_[1]-o[1]) < .9+o[2]*.6 for o in OCU2): continue
        v_ = np.array(shapely.shortest_line(CZ, Point(p_)).coords); w = v_[1]-v_[0]; w = w/max(np.linalg.norm(w), 1e-6); pon('banco', p_[0], p_[1], w); OCU2.append((*p_, .9)); est['bancos reales'] += 1
    if not GAU.is_empty:
        for v in VI.vias:
            if v['nom'] != 'Passeig de Gràcia' or v['l'].length < 20 or v['n'] < 2: continue
            for t_ in np.arange(14, v['l'].length-8, 45.0):
                a, b, m_ = (np.array(v['l'].interpolate(k).coords[0]) for k in (t_-.5, t_+.5, t_)); d = (b-a)/max(math.dist(a, b), 1e-6); w = np.array([-d[1], d[0]])
                for sg in (1, -1):
                    r_ = next((k for k in np.arange(v['w']/2-1, v['w']/2+5, .25) if not CZ.contains(Point(m_+w*sg*k))), None)
                    if r_ is None: continue
                    q_ = m_+w*sg*(r_+2.1)
                    if CZ.contains(Point(q_)) or CZ.distance(Point(q_)) < 1.3 or tope(q_[None])[0] > -50 or any(math.hypot(q_[0]-o[0], q_[1]-o[1]) < 2.2+o[2] for o in OCU2) or not zona.buffer(-4).contains(Point(q_)): continue
                    pon('fanal_gracia', q_[0], q_[1], -w*sg, capa='real'); OCU2.append((*q_, 2.2)); emite(q_[0]-w[0]*sg*2.1, float(suelo(*q_))+5.6, q_[1]-w[1]*sg*2.1, CAL, 1.7, 1.2); est['farolas-banco de Passeig de Gràcia'] += 1
    for e in E:
        t = e.get('tags', {})
        if e['type'] != 'node' or not (t.get('highway') == 'bus_stop' or t.get('railway') == 'subway_entrance'): continue
        q_ = np.array(xz(Point(*plano(e['lat'], e['lon']))).coords[0]); bus_ = t.get('highway') == 'bus_stop'
        if not zona.buffer(-4).contains(Point(q_)): continue
        b_ = np.array(shapely.shortest_line(CZ.boundary, Point(q_)).coords[0]); v_ = b_-q_; v_ = v_/max(np.linalg.norm(v_), 1e-6); v_ = -v_ if CZ.contains(Point(q_)) else v_
        if bus_: q_ = b_-v_*1.5
        if tope(np.array([q_, q_-v_*1.2])).max() > -50 or CZ.contains(Point(q_)) or any(math.hypot(q_[0]-o[0], q_[1]-o[1]) < 1.6+o[2]*.7 for o in OCU2): continue
        None if bus_ else BOCAS_M.append((np.array(q_), np.array(v_)))
        pon('marquesina' if bus_ else 'boca_metro', q_[0], q_[1], v_, capa='real'); OCU2.append((*q_, 2.4)); est['marquesinas' if bus_ else 'bocas de metro reales'] += 1
    # lo demás de la acera, cada cosa donde está de verdad: OpenStreetMap y el inventario municipal
    def real(nom, q, rr, v=None, dentro=.55, **k):
        q = np.array(q, float); b_ = np.array(shapely.shortest_line(CZ.boundary, Point(q)).coords[0]); w = b_-q; dd = np.linalg.norm(w); w = w/max(dd, 1e-6); w = -w if CZ.contains(Point(q)) else w
        if CZ.contains(Point(q)) or dd < dentro: q = b_-w*dentro
        if not zona.buffer(-2).contains(Point(q)) or tope(np.array([q, q+[rr, 0], q-[rr, 0], q+[0, rr], q-[0, rr]])).max() > -50 or any(math.hypot(q[0]-o[0], q[1]-o[1]) < rr*.8+o[2]*.6 for o in OCU2): return None
        n_ = w if v is None else v; pon(nom, q[0], q[1], n_, capa='real', **k); OCU2.append((*q, rr)); est['real: '+nom] += 1; return q, w
    for q in _DM.get('pilones', []): real('pilona', _pt(q), .12, dentro=.3)
    for q in _DM.get('senyals', []): real('senal', _pt(q), .2, dentro=.4)
    for e in E:
        t = e.get('tags', {})
        if e['type'] != 'node': continue
        k = t.get('amenity') or ('hidrant' if t.get('emergency') == 'fire_hydrant' else None)
        if k not in ('waste_basket', 'recycling', 'waste_disposal', 'drinking_water', 'post_box', 'bicycle_parking', 'bicycle_rental', 'motorcycle_parking', 'hidrant'): continue
        q = np.array(xz(Point(*plano(e['lat'], e['lon']))).coords[0])
        if k == 'waste_basket': real('papelera', q, .3)
        elif k == 'drinking_water': real('font_beure', q, .4)
        elif k == 'post_box': real('buzon', q, .3)
        elif k == 'hidrant': real('hidrant', q, .2)
        elif k in ('recycling', 'waste_disposal'): real('contenedor', q, .85, dentro=.95, col=(.12,.36,.62) if t.get('recycling:paper') == 'yes' else (.95,.80,.12) if t.get('recycling:plastic_packaging') == 'yes' or t.get('recycling:plastic') == 'yes' else (.16,.50,.24) if t.get('recycling:glass_bottles') == 'yes' or t.get('recycling:glass') == 'yes' else (.45,.30,.18) if t.get('recycling:organic') == 'yes' else (.35,.37,.38))
        else:
            n_ = int(num(t.get('capacity')) or 8); b_ = np.array(shapely.shortest_line(CZ.boundary, Point(q)).coords[0]); w = b_-q; w = w/max(np.linalg.norm(w), 1e-6); u_ = np.array([-w[1], w[0]])
            if k == 'bicycle_rental': [real('bicing', q+u_*(i-n_/2)*.78, .36, dentro=1.1) for i in range(min(n_, 26))]
            elif k == 'motorcycle_parking': [real('moto', q+u_*(i-n_/2)*.95, .42, dentro=1.0, col=random.choice(COLO)) for i in range(min(n_, 16)) if random.random() < .85]
            else:
                for i in range(min((n_+1)//2, 8)):
                    if (o_ := real('aparcabici', q+u_*(i-n_/4)*1.25, .5, dentro=.9)) and random.random() < .7: pon('bici', *(o_[0]+u_*.22), o_[1], col=random.choice([(.75,.12,.10),(.12,.30,.55),(.9,.9,.88),(.15,.45,.35)]))
    # escaleras de la calle: un peldaño real cada 17 cm entre la altura de abajo y la de arriba
    for e in E:
        t = e.get('tags', {})
        if e['type'] != 'way' or t.get('highway') != 'steps' or t.get('tunnel') or t.get('indoor') == 'yes' or 'level' in t or (num(t.get('layer')) or 0) != 0: continue
        if e['id'] in palau.LINEAS and palau.piedras(sys.modules[__name__]) is not None: continue
        l_ = xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])).simplify(1.2)
        if l_.length < 1.2 or not zona.buffer(-3).contains(l_) or OC.intersects(l_): continue
        for a, b in zip(map(np.array, l_.coords[:-1]), map(np.array, l_.coords[1:])):      # tramo a tramo: una escalera en zigzag no es una diagonal
            ya, yb = float(suelo(*a)), float(suelo(*b)); H_ = abs(yb-ya)
            if H_ < .5 or math.dist(a, b) < .8: continue
            n_ = max(2, round(H_/.17)); an = num(t.get('width')) or 3.0; lo_, hi_ = (a, b) if ya < yb else (b, a); d = (hi_-lo_)/np.linalg.norm(hi_-lo_); L_ = np.linalg.norm(hi_-lo_); y0_ = min(ya, yb)
            for i in range(n_): c = lo_+d*L_*(i+.5)/n_; y_ = y0_+H_*(i+1)/n_; caja('real', 'detalle', 'piedra', (c[0], y_-.35, c[1]), (an, .7, L_/n_+.02), (-d[1], d[0]), (1,1,1), True)
            est['escaleras reales'] += 1
    est['semáforos reales'] = len(sem); est.update(VI.est)
    for c_, r_ in VI.rot:      # rotonda con fuente: bordillo, césped, vaso de piedra y surtidor
        y = float(suelo(*c_)); R_ = r_+3.3; prisma('real', 'detalle', 'piedra', (c_[0], y-.3, c_[1]), R_, R_, .42, 40, choca=False); prisma('real', 'detalle', 'cesped', (c_[0], y+.1, c_[1]), R_-.35, r_+.9, .35, 40)
        for a in np.arange(0, 6.283, 6.283/28): d = np.array([math.cos(a), math.sin(a)]); p_ = c_+d*(r_+.45); caja('real', 'detalle', 'piedra', (p_[0], y+.45, p_[1]), (6.4*r_/28+.25, 1.0, .5), (-d[1], d[0]), (1,1,1), True)
        prisma('real', 'detalle', 'agua', (c_[0], y+.3, c_[1]), r_+.2, r_+.2, .32, 40)
        for rr, h_ in ((r_*.42, 1.15), (r_*.2, 1.9)): prisma('real', 'detalle', 'piedra', (c_[0], y+.2, c_[1]), rr, rr*.92, h_, 24, choca=True)
        prisma('ambiente', 'detalle', 'agua', (c_[0], y+2.0, c_[1]), .32, .05, 3.4, 8); OCU2.append((*c_, R_+.6)); est['rotondas con fuente'] += 1
if not CZ.is_empty and not VIALS:
    for l_, nm in EJES:
        g = deforma(l_, 4)
        if not CZ.buffer(-1).intersects(g): continue
        for q in np.arange(6, g.length-3, 30):
            a, b = (np.array(g.interpolate(k).coords[0]) for k in (q-.5, q+.5)); d = (b-a)/np.linalg.norm(b-a); w = np.array([-d[1], d[0]]); c = (a+b)/2
            if not CZ.contains(Point(c)) or any(math.dist(c, o) < 26 for o in sem) or not zona.contains(Point(c)): continue
            sem.append(c); W2 = [next((k for k in np.arange(0, 16, .25) if not CZ.contains(Point(c+w*sg*k))), 6) for sg in (1, -1)]
            for sg, k in ((1, W2[0]), (-1, W2[1])):
                p_ = c+w*sg*(k+.6)
                if tope(p_[None])[0] < -50: pon('semaforo', p_[0], p_[1], -w*sg); OCU2.append((*p_, .5))
            for k in np.arange(-W2[1]+.5, W2[0]-.3, 1.0): o = c+w*k; vs = [(*(lambda z: (z[0], float(suelo(*z))-.13+.012, z[1]))(o+w*x_*.25+d*z_*1.5),) for x_, z_ in ((-1,-1),(1,-1),(1,1),(-1,1))]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec(*o), 'ambiente', 'detalle', 'blanco'), vs, [(0,1,2),(0,2,3)] if nn[1] > 0 else [(0,2,1),(0,3,2)], (.85,.85,.83))
            est['pasos de cebra'] += 1
        for q in np.arange(1, g.length-2, 6):
            a, b = (np.array(g.interpolate(k).coords[0]) for k in (q, q+2.6)); 
            if CZ.buffer(-2).contains(Point((a+b)/2)) and all(math.dist(a, o) > 4 for o in sem): w = np.array([-(b-a)[1], (b-a)[0]])/max(math.dist(a, b), .1)*.07; vs = [(z[0], float(suelo(*z))-.13+.012, z[1]) for z in (a-w, b-w, b+w, a+w)]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((sec(*a), 'ambiente', 'detalle', 'blanco'), vs, [(0,1,2),(0,2,3)] if nn[1] > 0 else [(0,2,1),(0,3,2)], (.85,.85,.83))
# esculturas sobre pedestal en las plazas
lug = zona.buffer(-6).difference(CERR).difference(OC.buffer(6)).difference(CZ.buffer(3)).difference(RES.buffer(3)); ESC = []
for nom, esc, hp in (0 if VIALS else int(max(1, round(FA/2.5))))*(('drac', 1.25, .35), ('e_caballo', 13.0, 1.1), ('e_gotica', 1.5, 1.2), ('e_gato', 7.5, .7), ('e_ballena', 2.2, .9), ('e_toro', 5.0, 1.2)):
    ops = [np.array(_pl(g, 1).coords[0]) for g in piezas(lug.difference(unary_union([Point(o).buffer(22) for o in ESC]) if ESC else Polygon()), 20)]; ops = [o for o in ops if cabe(o, 1.6, .4)]
    if not ops: continue
    c = ops[0]; ESC.append(c); y_ = float(suelo(*c)); r_ = 2.6 if nom == 'drac' else 1.25; OCU2.append((*c, r_+.6)); prisma('ambiente', 'detalle', 'piedra', (c[0], y_-.3, c[1]), r_*1.15, r_*1.1, .45, 12, choca=True); prisma('ambiente', 'detalle', 'piedra', (c[0], y_+.15, c[1]), r_, r_*.94, hp, 12, choca=True); pon(nom, c[0], c[1], (0, 1) if random.random() < .5 else (1, 0), y_+.15+hp, esc); est['esculturas'] += 1
# plazas
pl = zona.buffer(-4).difference(CERR).difference(OC.buffer(9)).difference(CZ.buffer(3)); 
for g in ([] if VIALS else piezas(pl, 60)):
    q = np.array(polylabel(g, 1).coords[0]); mete('fuente', q, 2.4, (0, 1), .3); x0, z0, x1, z1 = g.bounds; nq = 0
    for a in np.arange(x0, x1, 5.2):
        for b in np.arange(z0, z1, 5.2):
            q = np.array([a+random.uniform(-.8, .8), b+random.uniform(-.8, .8)])
            if not g.contains(Point(q)): continue
            fila = int(b//5.2) % 4; ang = random.choice(((0, 1), (0, -1)))
            if fila == 0 and random.random() < .3: mete(random.choice(('flores', 'fruta')), q, 1.1, ang, .8)
            elif fila == 0: mete('puesto', q, 1.9, ang, .8, col=random.choice([(.93,.90,.82),(.80,.22,.18),(.22,.42,.55),(.93,.72,.28)]))
            elif fila == 2: mete(random.choices(('palmera', 'naranjo', 'platano'), (2, 3, 3))[0], q, .9, ang, .9, e=random.uniform(.9, 1.1))
            else:
                nom = random.choices(('banco', 'jardinera', 'quiosco', 'naranjo', 'papelera', None), (4, 3, 1, 3, 2, 3))[0]
                if nom: mete(nom, q, 1.9 if nom == 'quiosco' else 1.0, ang, .8)
# --- SITIOS SECRETOS: datos; el acertijo lo lleva bcn_secretos.gd
SECR = {}
if any(v[10] for v in base0):      # los sitios secretos están hechos a medida de la Catedral: en otros barrios no hay (de momento)
    cu = max((v for v in base0 if v[10]), key=lambda v: v[2]); tor = [v for v in base0 if v[10] and v[2] > 34 and v is not cu]; SECR = {}
    uni = unary_union([v[0].buffer(.05) for v in base0 if v[10] or 'capella' in dato(v).get('name', '').lower() or 'canonges' in dato(v).get('name', '').lower()]); pat = [Polygon(r_) for g in piezas(uni) for r_ in g.interiors if 60 < Polygon(r_).area < 900]
    print('patios de la Catedral', [(round(p.area), [round(q) for q in p.centroid.coords[0]]) for p in pat])
    if pat:
        pat = [g for p in pat for g in piezas(p.difference(OC), 40)]; print('patios libres', [(round(p.area), [round(q) for q in p.representative_point().coords[0]]) for p in pat]); cl = max(pat, key=lambda p: p.area/p.convex_hull.area*min(p.area, 320)/320-(.5 if math.dist(p.centroid.coords[0], cu[0].centroid.coords[0]) < 12 else 0)); q = np.array(cl.minimum_rotated_rectangle.exterior.coords)[:4]; ce = np.array(_pl(cl, .5).coords[0]); alr = [v for v in base0 if v[0].distance(cl) < .3]; yr_ = min(v[8]+v[2] for v in alr); ys = float(suelo(*ce)); u = q[1]-q[0]; lu_ = np.linalg.norm(u); u /= lu_; w = q[3]-q[0]; lw = np.linalg.norm(w); w /= lw
        SECR['claustro'] = [*ce, ys, yr_, *u, lu_, lw, *q.mean(0)]; pon('fuente', ce[0], ce[1], (0, 1), ys, 1.1)
        for a, b in ((.3,.3),(-.3,.3),(.3,-.3),(-.3,-.3)): c = q.mean(0)+u*lu_*a+w*lw*b; cl.contains(Point(c).buffer(.8)) and pon(random.choice(('palmera', 'naranjo')), c[0], c[1], (0, 1), float(suelo(*c)))
    az_ = [v for v in base0 if v[3] == 0 and not v[9] and v[2] > 11 and v[0].area > 70 and zona.buffer(-10).contains(v[0]) and id(v) not in AOI and id(v) not in ABI]; dirr = {'mar': rumbo(math.radians(135)), 'montana': rumbo(math.radians(315)), 'ciudad': rumbo(math.radians(45))}; cc_ = np.array(cu[0].centroid.coords[0]); SECR['campanas'] = []
    for nm_, d_ in dirr.items():
        if not az_: break
        v = max(az_, key=lambda v: (np.array(v[0].centroid.coords[0])-cc_)@d_/max(math.dist(v[0].centroid.coords[0], cc_), 1)*3.0-abs(math.dist(v[0].centroid.coords[0], cc_)-85)/140); az_.remove(v); c = np.array(_pl(v[0], .5).coords[0]); y_ = v[8]+v[2]; SECR['campanas'].append([*c, y_, nm_])
        for sg in (-1, 1): caja('ambiente', 'detalle', 'piedra', (c[0]+sg*.95, y_+1.5, c[1]), (.35, 3.0, .5), (1.0, 0.0), (1,1,1), True)
        caja('ambiente', 'detalle', 'piedra', (c[0], y_+3.1, c[1]), (2.6, .35, .7), (1.0, 0.0), (1,1,1), True); pon('campana', c[0], c[1], (0, 1), y_+1.75, 1.6)
    def _pt(k): pass
    gr_ = sorted([v for v in AB if v[2] < 17], key=lambda v: -v[0].area)
    if gr_:
        v = gr_[len(gr_)//2]; a_ = [a for a in ABE if v[0].distance(Point(a[0], a[2])) < .4]; SECR['cambra'] = {'puertas': a_, 'centro': [*v[0].representative_point().coords[0], v[8], v[2]]}; c = np.array(v[0].representative_point().coords[0]); pon('drac', c[0], c[1], (0, 1), v[8]+.03, .62)
        ce = np.array(v[0].centroid.coords[0]); lv = sorted([v2 for v2 in base0 if v2[3] == 0 and v2[2] > 8 and not v2[9] and v2[0].area > 45 and 18 < math.dist(v2[0].centroid.coords[0], ce) < 95 and id(v2) not in AOI], key=lambda v2: math.dist(v2[0].centroid.coords[0], ce)); el = []
        for v2 in lv:
            c = np.array(_pl(v2[0], .5).coords[0])
            if all(math.dist(c, o[:2]) > 22 for o in el): el.append([*c, v2[8]+v2[2]])
            if len(el) == 3: break
        SECR['palancas'] = el
    nod = [p_ for p_ in pas_ if cabe(p_+np.array([0, 0]), 1.0, -.9)]; fel = sitio_r('Sant Felip Neri'); fel = fel+desp(fel[None])[0]; pz_ = [np.array(_pl(g, 1).coords[0]) for g in piezas(zona.buffer(-6).difference(OC.buffer(4)).difference(RES.buffer(4)).difference(unary_union([Point(o).buffer(4.5) for o in ESC]) if ESC else Polygon()), 30)]; pz_.sort(key=lambda o: math.dist(o, fel)); c = pz_[0]; SECR['simon'] = [*c, float(suelo(*c))]
    SECR['aguja'] = [*cc_, cu[8]+cu[2], cu[3], math.sqrt(cu[0].area/math.pi)]
SECR = json.loads(json.dumps(SECR, default=float)); print('secretos', {k: (v if k in ('claustro', 'simon', 'aguja', 'campanas') else len(v)) for k, v in SECR.items()})
# --- FONDO: los edificios reales de alrededor, solo a la vista
FK = ('f', 'f'); nf = 0; tapa_z = unary_union([OC, zona]).buffer(1.5)
class _Tapa:      # lo ya ocupado: se mira solo lo que cae cerca (unirlo todo a cada paso era lentísimo en barrios densos)
    def __init__(s, g): s.g = [g]; shapely.prepare(g); s.b = [g.bounds]
    def toca(s, q): x0, y0, x1, y1 = q.bounds; b = np.array(s.b); return any(s.g[i].intersects(q) for i in np.where((b[:, 0] < x1) & (b[:, 2] > x0) & (b[:, 1] < y1) & (b[:, 3] > y0))[0])
    def pon(s, q):
        if not q.is_empty: s.g.append(q); s.b.append(q.bounds)
tapa_ = _Tapa(tapa_z)
_LEJ = [tuple(v_['pared']) for v_ in pobles.REAL.values()] if CAR == 'costa' else []      # en la costa, los de lejos llevan los colores medidos en las fachadas del barrio, en la misma proporción
def _pared_lejos(a, b, y0, y1, col):
    L = math.dist(a, b)
    if L < .1: return
    u = (b-a)/L; n = np.array([u[1], -u[0]]); vs = [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((FK, 'real', 'base', 'revoco'), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], col)
for e in E:
    t = e.get('tags', {})
    if 'building' not in t: continue
    h = alturas(t)[1]
    if h is None: continue
    for p in polys(e):
        p = xz_r(p).buffer(0)
        if p.is_empty or p.geom_type != 'Polygon' or p.intersects(zona_r) or vista.hay(): continue      # con paisaje real, los edificios de fuera los pone vista.py en su sitio
        c = np.array(p.centroid.coords[0]); y = float(suelo_r(*c)); d = desp(c[None])[0]; f_ = c-np.array(zona_r.centroid.coords[0]); f_ /= np.linalg.norm(f_)
        for k in range(14):       # lo más cerca posible sin pisar la zona jugable ni a otro
            q = shapely.affinity.translate(p, *(d*.8+f_*k*4)).simplify(.5)
            if q.geom_type == 'Polygon' and not tapa_.toca(q): break
        else: continue
        tapa_.pon(q.buffer(-.4))
        nf += 1; col = _LEJ[(e['id']*7919) % len(_LEJ)] if _LEJ else TONOS[e['id'] % 9]; vv, tr = tria(q); ct_ = color_techo(p, e['id']); add((FK, 'real', 'base', 'terrat' if ct_ else 'azotea'), [(a[0], y+h, a[1]) for a in vv], tr, ct_ or (1,1,1))
        if CAR == 'costa' and q.area > 90 and h > 5 and e['id'] % 10 < 8:      # casetón de la escalera (estimado): sin él, la silueta de lejos es una fila de cajas
            m_ = q.representative_point(); kq = shapely.affinity.rotate(box(m_.x-2.1, m_.y-1.6, m_.x+2.1, m_.y+1.6), math.degrees(math.atan2(*(np.subtract(q.exterior.coords[1], q.exterior.coords[0])[::-1]))))
            if q.buffer(-.4).contains(kq):
                v2, t2 = tria(kq); add((FK, 'estimado', 'base', 'azotea'), [(a[0], y+h+2.5, a[1]) for a in v2], t2, (1,1,1))
                for r_ in anillos(kq):
                    for a, b in zip(r_[:-1], r_[1:]): _pared_lejos(np.array(a), np.array(b), y+h-.1, y+h+2.5, tuple(min(1., w_*1.04) for w_ in col))
        for r_ in anillos(q):
            for a, b in zip(r_[:-1], r_[1:]):
                L = math.dist(a, b)
                if L < .1: continue
                u = (b-a)/L; n = np.array([u[1], -u[0]]); vs = [(a[0], y-12, a[1]), (b[0], y-12, b[1]), (b[0], y+h, b[1]), (a[0], y+h, a[1])]; nn = np.cross(np.subtract(vs[1], vs[0]), np.subtract(vs[2], vs[0])); add((FK, 'real', 'base', 'revoco'), vs, [(0,1,2),(0,2,3)] if nn[0]*n[0]+nn[2]*n[1] > 0 else [(0,2,1),(0,3,2)], col)
FONDO_ = vista.monta(_YO, 385*max(1.0, (math.hypot(zona.bounds[2]-zona.bounds[0], zona.bounds[3]-zona.bounds[1])/2+15)/300)) if vista.hay() else None
c = shapely.segmentize(zona.buffer(-.2).exterior, 3.0).coords       # vallas de obra: cierran la calle donde acaba la prueba
for a, b in zip(c[:-1], c[1:]):
    a, b = np.array(a), np.array(b); L = math.dist(a, b); m_ = (a+b)/2
    if L < .4 or tope(np.array([m_, a, b])).max() > -50 or (MARX.hay and MARX.agua.buffer(.5).contains(Point(m_))): continue
    u = (b-a)/L; n = np.array([u[1], -u[0]]); n = n if zona.contains(Point(m_+n*.6)) else -n; y = float(suelo(*m_)); caja0('ambiente', 'detalle', 'pintada', (m_[0], y+1.2, m_[1]), (L+.02, 2.5, .08), u, (.30,.36,.40), True); caja0('ambiente', 'detalle', 'hierro', (a[0], y+1.3, a[1]), (.08, 2.7, .12), u); caja0('ambiente', 'detalle', 'pintada', (m_[0], y+2.48, m_[1]), (L, .10, .14), u, (.85,.30,.08))
    if random.random() < .55: gx = random.randrange(6); cuadro('ambiente', 'detalleuv', 'pintadas', (m_[0]+n[0]*.06, y+1.25, m_[1]+n[1]*.06), min(L, 2.7), 1.35, u, n, (1,1,1), ((gx%3)/3, (gx//3)*.45+.05, (gx%3)/3+1/3, (gx//3)*.45+.45))
    est['vallas de obra'] += 1
_yb = np.array(shapely.segmentize(zona.exterior if zona.geom_type == 'Polygon' else zona.convex_hull.exterior, 6).coords); YFK = min(-9.0, float(suelo(_yb[:,0], _yb[:,1]).min())-1.5, (FONDO_ or 0)-3.0)      # el suelo de alrededor, siempre por debajo de la calle más baja del borde
KH = max(1.0, (math.hypot(zona.bounds[2]-zona.bounds[0], zona.bounds[3]-zona.bounds[1])/2+15)/300); sx, sz = zona.centroid.x, zona.centroid.y; _vv, _tr = tria(Point(sx, sz).buffer(470*KH, 6).difference(zona.buffer(-14))); add((FK, 'real', 'base', 'monte' if VIALS else 'suelo'), [(a[0], YFK, a[1]) for a in _vv], _tr, (.46,.43,.39) if VIALS else (1,1,1))      # con hueco bajo la ciudad: ahí van las alcantarillas; est['edificios de fondo'] = nf
cz_ = np.array([zona.centroid.x, zona.centroid.y]); rumbo = lambda b: np.array([math.sin(b)*COSG-math.cos(b)*SENG, -(math.sin(b)*SENG+math.cos(b)*COSG)]); HZ = json.load(open(sys.argv[11])) if len(sys.argv) > 11 and CAR != 'costa' else None
if HZ:
    EX = 1.45       # realce vertical (el resto, ángulos verdaderos desde la Catedral)
    for capa_, (perf, R_, cl) in enumerate(zip(HZ, (405*KH, 425*KH, 440*KH), ((.33,.40,.36),(.42,.50,.56),(.58,.65,.74)))):
        P_ = np.array(perf); P_ = np.array([P_[(k-1)%360]*.25+P_[k]*.5+P_[(k+1)%360]*.25 for k in range(360)])
        for k in range(360):
            d0_, d1_ = rumbo(math.radians(k)), rumbo(math.radians(k+1)); h0, h1 = P_[k]*R_*EX, P_[(k+1)%360]*R_*EX
            if max(h0, h1) < .4: continue
            a, b = cz_+d0_*R_, cz_+d1_*R_; add((FK, 'real', 'base', 'monte'), [(a[0], min(-10, YFK-4), a[1]), (b[0], min(-10, YFK-4), b[1]), (b[0], 8+h1-(0 if CAR else 14*max(0, 1-h1/8)), b[1]), (a[0], 8+h0-(0 if CAR else 14*max(0, 1-h0/8)), a[1])], [(0,1,2),(0,2,3)], cl)
    def lejano(la_, lo_, fn):      # hito a su rumbo y tamaño aparente verdaderos
        x, y_ = plano(la_, lo_); g = xz_r(Point(x, y_)); v_ = np.array([g.x, g.y])-np.array(zona_r.centroid.coords[0]); R0 = np.linalg.norm(v_)
        if R0 < 900 or (CAR and (la_, lo_) not in ((41.4225, 2.1187), (41.4173, 2.1143))): return      # desde un pueblo de tierra adentro solo asoma Collserola; está aquí mismo: no hace falta dibujarlo en el horizonte
        fn(cz_+v_/R0*398*KH, 398*KH/R0*EX, R0)
    # Sagrada Família, con sus volúmenes de OSM
    sf = json.load(open(sys.argv[12]))['elements'] if len(sys.argv) > 12 else []; ps = []
    for e in sf:
        t = e.get('tags', {}); h = num(t.get('height')) or (num(t.get('building:levels')) or 0)*3.6
        for p in polys(e):
            if h: ps.append((xz_r(p), num(t.get('min_height')) or 0, h, num(t.get('roof:height')) or (h*.35 if h > 60 else 0)))
    if ps:
        o_ = np.array(unary_union([p[0] for p in ps]).centroid.coords[0])
        def sagrada(c, k, R0):
            for p, b0_, h, rh_ in ps:
                q = np.array(p.simplify(.8).exterior.coords)[:-1]; q = c+(q-o_)*k; ce = q.mean(0); f_ = [(b0_, 1.0), (h-rh_, .92 if h > 60 else 1.0), (h, .06 if rh_ else 1.0)]
                for (z0_, e0), (z1_, e1) in zip(f_[:-1], f_[1:]):
                    if z1_ <= z0_: continue
                    A0, A1 = ce+(q-ce)*e0, ce+(q-ce)*e1; m0 = len(q); add((FK, 'real', 'base', 'monte'), [(a[0], 8+z0_*k, a[1]) for a in A0]+[(a[0], 8+z1_*k, a[1]) for a in A1], [t_ for i in range(m0) for t_ in ((i, (i+1)%m0, m0+i), ((i+1)%m0, m0+(i+1)%m0, m0+i))], (.70,.62,.52))
        lejano(41.4036, 2.1744, sagrada); est['Sagrada Família en el horizonte'] = len(ps)
    pr = lambda c, z0_, r0, r1, h, k, cl, n_=8, kh=None: add((FK, 'real', 'base', 'monte'), [(c[0]+r_*k*math.cos(6.2832*i/n_), 8+z_, c[1]+r_*k*math.sin(6.2832*i/n_)) for r_, z_ in ((r0, z0_*(kh or k)), (r1, z0_*(kh or k)+h*k)) for i in range(n_)], [t_ for i in range(n_) for t_ in ((i, (i+1)%n_, n_+i), ((i+1)%n_, n_+(i+1)%n_, n_+i))], cl)
    lejano(41.4225, 2.1187, lambda c, k, R0: (pr(c, 0, 1500, 60, 440, k, (.42,.50,.50), 12), pr(c, 440, 45, 40, 40, k*1.6, (.66,.62,.60), 4, k), pr(c, 500, 14, 12, 30, k*1.6, (.70,.66,.62), 8, k), pr(c, 545, 9, 1, 26, k*1.6, (.70,.66,.62), 8, k)))      # Tibidabo
    lejano(41.4173, 2.1143, lambda c, k, R0: (pr(c, 0, 1300, 30, 402, k, (.42,.50,.50), 12), pr(c, 400, 6, 4, 260, k, (.74,.74,.76)), pr(c, 480, 22, 22, 26, k, (.74,.74,.76))))      # torre de Collserola
    lejano(41.4035, 2.1895, lambda c, k, R0: (pr(c, 0, 17, 18, 95, k, (.46,.42,.56), 12), pr(c, 95, 18, 3, 48, k, (.46,.42,.56), 12)))      # torre Glòries
    lejano(41.3868, 2.1975, lambda c, k, R0: (pr(c, 0, 20, 20, 154, k, (.52,.58,.66), 4))); lejano(41.3873, 2.1965, lambda c, k, R0: pr(c, 0, 20, 20, 154, k, (.48,.54,.60), 4))      # torres del port olímpic
    lejano(41.3683, 2.1901, lambda c, k, R0: pr(c, 0, 34, 14, 99, k, (.55,.64,.74), 4))      # hotel vela
    for a0 in range(60, 176, 4) if not MARX.hay and not CAR else ():      # el mar
        d0_, d1_ = rumbo(math.radians(a0)), rumbo(math.radians(a0+4)); a, b = cz_+d0_*300*KH, cz_+d1_*300*KH; c_, d_ = cz_+d1_*452*KH, cz_+d0_*452*KH; add((FK, 'real', 'base', 'mar'), [(a[0], -6, a[1]), (b[0], -6, b[1]), (c_[0], 7.2, c_[1]), (d_[0], 7.2, d_[1])], [(0,1,2),(0,2,3),(0,2,1),(0,3,2)], (.3,.45,.6))
if MARX.hay: _mar.monta(_YO, MARX)
puentes.monta(_YO)
if CAR == 'costa': import costa; costa.monta(_YO, MARX)
iconos.extra(_YO)
# --- RELLENO: ningún trozo de calle sin algo que usar cerca (relleno.py)
import relleno
_zi = shapely.prepared.prep(zona.buffer(-2.5)); _se = [float(k) for k in os.environ['SALIDA'].split(',')] if os.environ.get('SALIDA') else None; _sal = ([np.array(xz(Point(*plano(_se[0], _se[1]))).coords[0])] if _se else [])+[mpp+npp*k for k in (26, 21, 31)]+([np.array(_ps[:2])] if (_ps := globals().get('SALIDA_')) else [])
_mal = unary_union([OC.buffer(.6), CERR if CERR is not None else Polygon(), RES]); shapely.prepare(_mal)
def _porque(q, r):
    p = Point(q); ch = r < 1.0      # los módulos pequeños pueden ir más cerca del recorrido y en los patios
    return 'zona' if not _zi.contains(p) else 'edificio' if OCB.distance(p) <= r-(.5 if ch else 0) else 'reservado' if RES.distance(p) <= r else 'patio' if not ch and not CERR.is_empty and CERR.distance(p) <= r else 'ruta' if RT.distance(p) <= r+(.35 if ch else 1.3) else 'vista' if not ch and VISTA.distance(p) <= r else 'salida' if any(math.dist(q, c) <= r+3.5 for c in _sal) else 'pozo' if any(math.hypot(q[0]-c[0], q[1]-c[1]) <= r+2.2 for c in POZ) else ''
OCB = OC.buffer(.6); shapely.prepare(OCB); _cabe = lambda q, r: not _porque(q, r)
_t0 = __import__('time').time(); VIALS or print('relleno', relleno.rellena(COL, zona, _cabe, lambda x, z: float(suelo(x, z)), caja, prisma, cable, OC, est, porque=_porque), 'módulos', round(__import__('time').time()-_t0), 's', {k: v for k, v in est.items() if k.startswith('relleno')})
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
Image.fromarray(np.dstack([np.clip((hs-COTA[0])/COTA[1], 0, 1)*255, np.clip((tj+10)/100, 0, 1)*255, (1-ao)*255]).astype(np.uint8)).save(OUT+'/mapa_alto.png')
if CAR == 'costa' or COLOR: import color_suelo; color_suelo.haz(_YO, bx0, bz0, LAD)
if CAR == 'costa': import aceras; aceras.haz(_YO, bx0, bz0, LAD)
_ar = [MARX.arena if MARX.hay else Polygon(), TIERRA if not isinstance(TIERRA, list) else Polygon(), getattr(sys.modules[__name__], 'SALR', Polygon())]      # dónde se dejan huellas: arena, tierra suelta y sal
if CAR == 'costa': _ar[0] = unary_union([_ar[0]]+[xz(p).buffer(0) for e in E if e.get('tags', {}).get('natural') in ('dune', 'sand') or e.get('tags', {}).get('leisure') == 'playground' and e['tags'].get('surface') == 'sand' for p in polys(e)]).difference(MARX.agua if MARX.hay else Polygon())
if any(not g.is_empty for g in _ar):
    _na = 1024; _ca = (np.arange(_na)+.5)/_na*LAD; _xa, _za = np.meshgrid(_ca+bx0, _ca+bz0); _ma = []
    for g in _ar: shapely.prepare(g); _ma.append(shapely.contains_xy(g, _xa.ravel(), _za.ravel()).reshape(_na, _na))
    Image.fromarray((np.dstack(_ma)*255).astype(np.uint8)).save(OUT+'/mapa_arena.png'); ARENA_RED = [round(float(q), 3) for q in (bx0, bz0, LAD)]; print('arena pisable m2', [round(g.area) for g in _ar])
else: ARENA_RED = None
print('luces', len(EMI), 'luz máx', luz.max().round(2), 'media en calle', luz[tj < -9].mean().round(3))
if FA >= 2:
    np.savez_compressed(OUT+'/terreno.npz', h=hs.astype(np.float32), x0=bx0, z0=bz0, lad=LAD); LB, MG = SEC*4, 24.0; LM = LB+2*MG; F2, F1 = 1536, 768; _bs = sorted({(math.floor(a/4), math.floor(b/4)) for a, b in (k[0] for k in G if k[0][0] != 'f')}); em = np.array(EMI, float); _bo = sorted(base0, key=lambda v: v[8]+v[2])
    print('cota de calle', round(float(hs[tj < -9].min()), 1), round(float(hs[tj < -9].max()), 1), 'bloques', len(_bs))
    for bi, bj in _bs:
        X0, Z0 = bi*LB-MG, bj*LB-MG; fo_ = np.zeros((F2, F2, 3)); lu_ = np.zeros((F1, F1, 3)); q_ = em[(em[:,0] > X0-14) & (em[:,0] < X0+LM+14) & (em[:,2] > Z0-14) & (em[:,2] < Z0+LM+14)]
        for im, n_ in ((fo_, F2), (lu_, F1)):
            a, b = np.floor((q_[:,2]-Z0)/LM*n_).astype(int), np.floor((q_[:,0]-X0)/LM*n_).astype(int); ok = (a >= 0) & (b >= 0) & (a < n_) & (b < n_); np.add.at(im, (a[ok], b[ok]), (q_[:,3:6]*q_[:,6:7])[ok])
        px = LM/F1; R_ = int(13/px); gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; d2 = gx_**2+gy_**2; nuc = 5.8/(d2+5.8)**1.35*np.clip(1-np.sqrt(d2)/13, 0, 1); lu_ = np.dstack([difunde(lu_[..., k], nuc) for k in range(3)])
        px = LM/F2; R_ = int(1.6/px); gy_, gx_ = np.mgrid[-R_:R_+1, -R_:R_+1]*px; nuc = np.exp(-(gx_**2+gy_**2)/(2*.30**2)); fo_ = np.dstack([difunde(fo_[..., k], nuc) for k in range(3)])
        Image.fromarray(g8(lu_, LMAX)).save(OUT+f'/b_{bi}_{bj}_luz.png'); Image.fromarray(g8(fo_, FMAX)).save(OUT+f'/b_{bi}_{bj}_focos.png')
        ce_ = (np.arange(F1)+.5)/F1*LM; X_, Z_ = np.meshgrid(ce_+X0, ce_+Z0); h1 = suelo(X_.ravel(), Z_.ravel()).reshape(F1, F1); ti_ = Image.new('F', (F1, F1), -10.0); dr = ImageDraw.Draw(ti_); caja_b = box(X0, Z0, X0+LM, Z0+LM)
        for v in _bo:
            if v[0].intersects(caja_b): dr.polygon([((a-X0)/LM*F1, (b-Z0)/LM*F1) for a, b in v[0].exterior.coords], fill=float(v[8]+v[2]))
        t1 = np.array(ti_); ed = Image.fromarray(((t1 > -9)*255).astype(np.uint8)); ao = .55*np.array(ed.filter(ImageFilter.GaussianBlur(.9/LM*F1)))/255.+.45*np.array(ed.filter(ImageFilter.GaussianBlur(7/LM*F1)))/255.
        Image.fromarray(np.dstack([np.clip((h1-COTA[0])/COTA[1], 0, 1)*255, np.clip((t1+10)/100, 0, 1)*255, (1-ao)*255]).astype(np.uint8)).save(OUT+f'/b_{bi}_{bj}_alto.png')
# --- salida
# ---------------------------------------------------------------- SÚPER TOBOGANES desde las torres más altas (añadido): pasan por encima de tejados y calles y acaban en una piscina en alto
import supertobo
def pilar(capa, mat, a, b, r0, r1, n=8, col=(1,1,1), choca=True, niv='detalle'):
    a, b = np.array(a, float), np.array(b, float); s = sec(*(((a+b)/2)[[0, 2]])); d = (b-a)/np.linalg.norm(b-a); e = np.cross(d, (1,0,0) if abs(d[0]) < .7 else (0,0,1)); e /= np.linalg.norm(e); f = np.cross(d, e); V = []
    for k in range(n): w = 2*math.pi*(k+.5)/n; o = e*math.cos(w)+f*math.sin(w); V += [tuple(a+o*r0), tuple(b+o*r1)]
    tr = []
    for k in range(n): p, q = 2*k, 2*((k+1) % n); tr += [(p, p+1, q), (q, p+1, q+1)]
    tr += [(1, 2*k+1, 2*k+3) for k in range(1, n-1)]+[(0, 2*k+2, 2*k) for k in range(1, n-1)]; v = np.array(V); t = tr[0]; m = np.cross(v[t[1]]-v[t[0]], v[t[2]]-v[t[0]])
    if m@(v[t[0]]-(a+b)/2) < 0: tr = [(x, z, y) for x, y, z in tr]
    add((s, capa, niv, mat), V, tr, col)
    if choca: COL[s]['convexos'].append([capa]+[round(float(q), 3) for p in V for q in p])
S1_ = lambda x, z: float(suelo(x, z)); SUPR = lambda x, z: max(float(tope(np.array([[x, z]]))[0]), S1_(x, z))
SUPF = lambda x, z: (lambda t_, g_: t_ if t_ > g_+1.2 else g_+6.0)(float(tope(np.array([[x, z]]))[0]), S1_(x, z))       # sobre la calle se deja libre la altura de cables, farolas y banderines
OCT = [(np.array((o[0], o[1])), o[2]) for o in OCU2]+[(np.array(c), 3.4) for c in POZ]; ASC = []; TOBS = []; ZC_ = _prep(zona.buffer(-12)); COLT = [(.10,.36,.55),(.55,.30,.08),(.42,.10,.12)]
def ascensor(base, top, d, baja=False):
    b = None
    for r_ in (3, 6, 9, 13, 18, 25, 34, 45):
        for s_ in (0, 5, -5, 10, -10, 18, -18):
            q = np.array(base)+np.array(d)*r_+np.array([-d[1], d[0]])*s_
            if b is None and tierra(*q) and SUPR(*q)-S1_(*q) < 1.2 and all(math.dist(q, o) > w_+2 for o, w_ in OCT): b = q
    if b is None: print('   sin sitio para el ascensor'); return
    OCT.append((b, 3)); OCU2.append((b[0], b[1], 3.0)); y = S1_(*b); ASC.append([round(float(v), 2) for v in ((b[0], y, b[1], top[0], top[1], top[2], d[0], d[1]) if not baja else (top[0], top[1], top[2], b[0], y+.2, b[1], d[0], d[1]))]); caja('parkour', 'detalle', 'cl_luz', (b[0], y+.05, b[1]), (2.3, .10, 2.3), (1, 0), (.15,.45,.5))
    for sx in (-1, 1):
        for sz in (-1, 1): caja('parkour', 'detalle', 'cl_aviso', (b[0]+sx*1.15, y+1.4, b[1]+sz*1.15), (.12, 2.8, .12), (1, 0), (.5,.5,.5), True)
    for sx in (-1, 1): caja('parkour', 'detalle', 'cl_aviso', (b[0]+sx*1.15, y+2.75, b[1]), (.14, .22, 2.4), (1, 0), (.5,.5,.5)); caja('parkour', 'detalle', 'cl_aviso', (b[0], y+2.75, b[1]+sx*1.15), (2.4, .22, .14), (1, 0), (.5,.5,.5))
    caja('parkour', 'detalle', 'cl_luz', (top[0], top[1]-.1, top[2]), (2.3, .10, 2.3), (1, 0), (.15,.45,.5)); est['ascensores'] += 1
_tor = sorted([(float(v[8]+v[2]-S1_(*v[0].centroid.coords[0])), v[0]) for v in base0 if v[8]+v[2]-S1_(*v[0].centroid.coords[0]) > 30 and zona.buffer(-25).contains(v[0].centroid)], key=lambda k: -k[0]); _he = []; _rt = random.Random(4); print('torres candidatas', [round(a) for a, _ in _tor[:8]])
for nt, (a, p) in enumerate(_tor[:8] if os.environ.get('TOBO_CIELO') else []):      # desactivado: un tobogán por el cielo del casco antiguo desentona; la bajada larga va por los colectores
    c = np.array(p.centroid.coords[0])
    if len(TOBS) >= 2 or any(math.dist(c, o) < 60 for o in _he): continue
    b = np.vstack(list(anillos(p))); yt = S1_(*c)+a; Rt = float(np.hypot(*(b-c).T).max())
    top = max(SUPR(c[0]+math.cos(w_)*r_, c[1]+math.sin(w_)*r_) for w_ in np.arange(0, 6.28, .4) for r_ in (Rt*.5, Rt*.9, Rt+4, Rt+10)); top = min(top, yt+14)
    ctx = {'rn': _rt, 'C': c, 'Rt': Rt, 'y0': max(yt, top-.6)+1.0, 'ZC': ZC_, 'torre': _prep(p.buffer(4.2)), 'S1': S1_, 'SUP': SUPF, 'SUPP': SUPR, 'esmar': lambda q: False, 'MAR': -99.0, 'OCU': OCT, 'pilar': pilar, 'meta': (zona.centroid.x, zona.centroid.y), 'pend': .5, 'pend_helice': .62, 'vueltas': (2.25, 2.75, 3.25)}
    r_ = supertobo.haz(_A, ctx, 'Súper tobogán de la torre de %d m' % round(a), COLT[nt % 3], 600)
    if not r_: print('  torre', round(a), 'm: sin recorrido', dict(supertobo.MOT.most_common(5))); continue
    d_, P, res = r_; TOBS.append(d_); _he.append(c); OCT += [(np.array((q[0], q[2])), 5.0) for q in P[::2] if q[1]-S1_(q[0], q[2]) < 8]; print('  SÚPER TOBOGÁN torre', round(a), 'm:', round(res['largo']), 'm, vueltas', res['vueltas'], 'saltos', res['saltos'], 'túneles', res['tuneles'], 'caídas', res['caidas'], 'eses', res.get('eses', 0), 'olas', res.get('olas', 0), 'a piscina en alto' if res['piscina'] else 'a tierra', 'obstáculos', len(d_['obst']), 'anillas', len(d_['anillas']))
    ph = res['phi']; dr = np.array([math.cos(ph), math.sin(ph)]); y0 = ctx['y0']; r0, r1 = max(Rt-9, 2), res['Rh']+supertobo.HW; m_ = c+dr*(r0+r1)/2; caja('parkour', 'detalle', 'cl_tobo', (m_[0], y0-.14, m_[1]), (r1-r0, .28, 6.4), tuple(dr), COLT[nt % 3], True)
    t_ = c+dr*(res['Rh']-supertobo.HW-2.6); ascensor(c+dr*(Rt+1), [float(t_[0]), y0+.2, float(t_[1])], dr)
    if res['piscina']:
        f_ = np.array(P[-1]); df = np.array([math.cos(f_[3]), math.sin(f_[3])]); k_ = np.array([f_[0], f_[2]]); caja('parkour', 'detalle', 'cl_tobo', (k_[0]+df[0]*1.1, f_[1]+.55, k_[1]+df[1]*1.1), (.3, 1.7, supertobo.HW*2+.4), tuple(df), COLT[nt % 3], True)
        ascensor(k_, [float(k_[0]-df[0]*1.5), float(f_[1])+.1, float(k_[1]-df[1]*1.5)], df, True)
import metro
_en = lambda q: deforma(xz(Point(*plano(q['lat'], q['lon']))))
_vm = [(e['tags']['railway'], deforma(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])), 4)) for e in E if e['type'] == 'way' and e.get('tags', {}).get('railway') in ('subway', 'rail') and 'service' not in e['tags'] and len(e.get('geometry', [])) > 1]
_es = [('subway' if e['tags'].get('station') == 'subway' else 'rail', e['tags'].get('name', ''), np.array(_en(e).coords[0])) for e in E if e['type'] == 'node' and e.get('tags', {}).get('railway') == 'station']
_bo = [np.array(_en(e).coords[0]) for e in E if e['type'] == 'node' and e.get('tags', {}).get('railway') == 'subway_entrance']; METRO, _ascm = metro.construye(_A, SUB, suelo, zona, _vm, [q for q in _es if zona.buffer(30).contains(Point(q[2]))], [q for q in _bo if zona.buffer(-6).contains(Point(q))],
    lambda q: bool(tierra(*q)) and all(math.hypot(q[0]-o[0], q[1]-o[1]) > o[2]+1.9 for o in OCU2) and OC.distance(Point(q)) > 3, lambda q: OCU2.append((q[0], q[1], 2.2)))
for q_, v_ in BOCAS_M:      # cada boca de metro real lleva a su estación: placa luminosa delante de la escalera
    es_ = min(METRO, key=lambda m: min(math.dist(q_, (a_[0], a_[2])) for a_ in (m['vias'][0][len(m['vias'][0])//2],))) if METRO else None
    if es_ is None: break
    an_ = next((a_ for n_, a_, f_, _ in _A.ANDENES if n_ == es_['nombre']), None); fr_ = next((f_ for n_, a_, f_, _ in _A.ANDENES if n_ == es_['nombre']), None)
    for s_ in (1, -1):
        p_ = q_+v_*3.4*s_
        if an_ is None or tope(np.array([p_, p_+[.8, 0], p_-[.8, 0], p_+[0, .8], p_-[0, .8]])).max() > -50 or CZ.distance(Point(p_)) < .9: continue
        y_ = float(suelo(*p_)); _ascm.append([float(p_[0]), y_, float(p_[1]), *an_, *fr_]); caja('estimado', 'detalle', 'cl_luz', (p_[0], y_+.04, p_[1]), (1.6, .05, 1.6), (1, 0), (.15, .4, .9)); metro._totem(_A, p_, y_, es_['nombre'], es_['tipo']); est['bocas de metro que funcionan'] += 1; break
_cn = [(xz(LineString([plano(p['lat'], p['lon']) for p in e['geometry']])), e['tags']['name']) for e in E if e['type'] == 'way' and 'highway' in e.get('tags', {}) and e['tags'].get('name') and len(e.get('geometry') or []) > 1]; _ct = STRtree([l for l, _ in _cn]) if _cn else None
SUB.calle_de = lambda q: _cn[int(_ct.nearest(Point(q)))][1] if _ct is not None else ''
SUB.carteles = []; SUB.construye(_A); est['pozos de alcantarilla'] = len(SUB.pozos); est['galerías (m)'] = round(sum(g.length for g in SUB.L)); est['cisternas'] = len(SUB.cis)
sectores = sorted(({k[0] for k in G} | set(COL) | set(INST) | set(ROM))-{('f', 'f')}); arr = {}
for (s, capa, niv, mat), (v, t, c, uv_) in G.items():
    n = f'{s[0]}_{s[1]}|{capa}|{niv}|{mat}'; arr[n+'|v'] = np.frombuffer(v, np.float32).reshape(-1, 3); arr[n+'|t'] = np.frombuffer(t, np.int32).reshape(-1, 3); arr[n+'|c'] = np.frombuffer(c, np.float32).reshape(-1, 4)
    if niv.endswith('uv'): arr[n+'|u'] = np.frombuffer(uv_, np.float32).reshape(-1, 2)
np.savez(OUT+'/malla.npz', **arr)
for s in sectores: COL[s]['piezas'] = INST[s]; COL[s]['rompibles'] = ROM[s]; COL[s]['escaparates'] = [[round(float(c[0]), 2), round(float(suelo(*(np.array(c)+np.array(n)))), 2), round(float(c[1]), 2)] for c, n, *_ in tiendas if sec(*c) == s]; COL[s]['toldos'] = [[round(float(q), 2) for q in t[:5]] for t in TOL if t[5] == s and min(abs(t[3]), abs(t[4])) > .7]; json.dump(COL[s], open(f'{OUT}/s_{s[0]}_{s[1]}.json', 'w'), separators=(',', ':'))
nom = []
for v in V:
    n = v[5].get('name') or (dato(v).get('name') if v[6] >= 0 else None)
    if n and not any(x['nombre'] == n for x in nom): c = (bl[v[6]][0] if v[6] >= 0 else v[0]).centroid; c = Point(*(np.array(c.coords[0])+desp([c.coords[0]])[0])); nom.append({'nombre': n, 'x': round(c.x, 1), 'z': round(c.y, 1), 'y': round(cot.get(v[6] if v[6] >= 0 else ('v', v[7]), 0), 1)})
SALIDA_ = None
if not PASEO.is_empty:      # se empieza en un extremo del paseo, mirando a lo largo
    g_ = max(piezas(PASEO.intersection(zona.buffer(-14)), 50), key=lambda g: g.area); r_ = np.array(g_.minimum_rotated_rectangle.exterior.coords); e1, e2 = r_[1]-r_[0], r_[2]-r_[1]; dl = max((e1, e2), key=np.linalg.norm); Ll = np.linalg.norm(dl); dl = dl/Ll; c0_ = np.array(g_.minimum_rotated_rectangle.centroid.coords[0])
    for t_ in np.arange(Ll/2-6, 0, -2):
        ln = LineString([c0_-dl*t_+np.array([-dl[1], dl[0]])*s_ for s_ in (-40, 40)]).intersection(g_)
        if not ln.is_empty and ln.length > 6:
            q_ = np.array(ln.centroid.coords[0])
            if all(math.hypot(q_[0]-o[0], q_[1]-o[1]) > o[2]+1 for o in OCU2): SALIDA_ = [round(float(q_[0]), 2), round(float(q_[1]), 2), round(float(suelo(*q_)), 2), round(float(dl[0]), 3), round(float(dl[1]), 3)]; break
if os.environ.get('SALIDA'):      # salida elegida: lat,lon de donde se empieza y lat,lon de adonde se mira
    _q = [float(k) for k in os.environ['SALIDA'].split(',')]; _a, _b = (np.array(xz(Point(*plano(_q[k], _q[k+1]))).coords[0]) for k in (0, 2)); _d = (_b-_a)/np.linalg.norm(_b-_a)
    def _buena(q): return zona.buffer(-8).contains(Point(q)) and OC.distance(Point(q)) > 2.2 and (CZ.is_empty or CZ.distance(Point(q)) > .9) and RES.distance(Point(q)) > 1 and all(math.hypot(q[0]-o[0], q[1]-o[1]) > o[2]+.6 for o in OCU2)
    if VIALS and not _buena(_a):      # el punto elegido cae en un edificio, en la calzada o encima de algo: la acera libre más cercana
        _c = [(_a+np.array([math.cos(t), math.sin(t)])*d_) for d_ in np.arange(1, 60, 1.0) for t in np.arange(0, 6.28, max(.12, 1.2/d_))]; _n = next((q for q in _c if _buena(q)), None)
        if _n is not None: print('salida movida', round(math.dist(_n, _a), 1), 'm'); _a = _n
    SALIDA_ = [round(float(_a[0]), 2), round(float(_a[1]), 2), round(float(suelo(*_a)), 2), round(float(_d[0]), 3), round(float(_d[1]), 3)]
man = {**({'arena_red': ARENA_RED} if ARENA_RED else {}), **({'copas': [[t_[0], t_[1], t_[2], t_[4], i_] for q_ in INST.values() for i_, n_ in enumerate(('palmera', 'platano', 'naranjo', 'pino')) for t_ in q_.get(n_, [])]} if CAR or COLOR else {}), **({'caracter': CAR} if CAR else {}), **({'a_mano': costa.SALVO} if CAR == 'costa' else {}), **({'mar': round(MARX.nivel, 3), 'mar_red': MARX.red} if MARX.hay else {}), **({'cota_mapa': list(COTA), 'cruces': [[round(float(q), 2) for q in (*m_, *d_, L_)] for m_, d_, L_, _ in VI.zc]} if VIALS else {}), **({'por_bloque': 4, 'margen_mapa': 24.0} if FA >= 2 else {}), 'zona': [LA0, LO0, LA1, LO1], 'giro_grados': math.degrees(GIRO), 'cota_msnm': Y0, 'sector_m': SEC, 'sectores': [list(s) for s in sectores], 'limites': [round(q, 2) for q in zona.bounds], 'contorno': [[round(a, 2), round(b, 2)] for a, b in zona.exterior.coords], 'datos': dict(cuenta), 'estimado': dict(est), 'arboles': arb, 'saltos_de_azotea_directos': saltos, 'sitios': nom, 'atribucion': '© OpenStreetMap contributors (ODbL) · '+('Relieve y foto aérea: MDT02 y PNOA © Instituto Geográfico Nacional (CC BY 4.0) · Edificios: © Dirección General del Catastro' if CAR == 'costa' else 'Relieve, alturas y foto aérea: © Institut Cartogràfic i Geològic de Catalunya (CC BY 4.0)'+(' · Edificios: © Dirección General del Catastro' if CAR else ' · Inventario: Open Data BCN (CC BY 4.0)') if VIALS else 'Relieve: MDT02 © Instituto Geográfico Nacional (CC BY 4.0)'),
       'ancho_calle': ANCHO_CALLE, 'salida': SALIDA_ or [*[round(float(q), 2) for q in mpp+npp*26], round(float(suelo(*(mpp+npp*26))), 2), round(float(-npp[0]), 3), round(float(-npp[1]), 3)], 'coche': [round(float(q), 2) for q in (*A4[0], *A4[1], LADO_A4)] if A4 else [], 'secretos': SECR, 'parques': PQ, 'obras': OBR, 'tiendas': [[round(float(q), 2) for q in (*c, *n, ti, lib)] for c, n, ti, lib, w, u in tiendas], 'mapa': [round(bx0, 3), round(bz0, 3), round(LAD, 3)], 'ruta': [[round(a, 1), round(float(suelo(a, b)), 1), round(b, 1)] for a, b in RT.coords], 'grua': [round(float(q), 2) for q in (*gc, gy, HG, *dg)], 'aberturas': [[round(float(q), 2) for q in a] for a in ABE], 'agujeros': [[round(float(q), 2) for q in a] for a in AGU], 'abiertos': [[round(v[0].representative_point().x, 1), round(v[8], 2), round(v[0].representative_point().y, 1), round(v[2], 1)] for v in AB], 'vigas': [[round(float(q), 2) for q in (p[0], y, p[1], *n, g_)] for p, y, n, g_ in vigas], 'cadenas': [[round(float(q), 2) for q in (o[0], t_, o[1], *n, g_, d_, Y_, nb_)] for o, t_, n, g_, d_, Y_, nb_ in cadena],
       'red': [[round(float(p[0]), 2), round(float(y), 2), round(float(p[1]), 2), k, round(float(w[0]), 3), round(float(w[1]), 3)] for p, y, k, w in red],
       'azoteas': [[round(v[0].representative_point().x, 2), round(v[8]+v[2], 2), round(v[0].representative_point().y, 2), round(v[0].area, 1), v[7]] for v in base0 if v[3] == 0]}
_r2 = lambda *a: [round(float(q), 2) for q in a]
_cer = lambda q: min(man['sitios'], key=lambda w: math.hypot(w['x']-q[0], w['z']-q[2]))['nombre'] if man.get('sitios') else ''
man.update({'carteles': [[round(v, 2) if isinstance(v, float) else v for v in q] for q in SUB.carteles+_A.ROTULOS], 'toboganes': TOBS+[dict(t, nombre='Atajo %d' % (k+1), destino=_cer(t['salida']) if 'salida' in t else '') for k, t in enumerate(SUB.tob)], 'metro': METRO, 'ascensores': [_r2(*q) for q in _ascm]+ASC+[_r2(*q) for q in SUB.salidas], 'n_ascensores': len(ASC)+len(_ascm), 'pozos': [_r2(c[0], suelo(*c), c[1], SUB.y(*c)) for c in SUB.pozos], 'cisternas': [_r2(*c) for c in SUB.salas], 'tubos': [_r2(p_[0], y_, p_[1], w_[0], w_[1]) for p_, y_, w_ in SUB.barras]})
if VIALS: json.dump(json.loads(json.dumps(VI.trafico(), default=float)), open(OUT+'/trafico.json', 'w'), separators=(',', ':'))
json.dump(json.loads(json.dumps(man, default=float)), open(OUT+'/distrito.json', 'w'), ensure_ascii=False, indent=0)
tr = collections.Counter()
for (s, capa, niv, mat), g in G.items(): tr[(capa, niv)] += len(g[1])//3
json.dump([[round(v[8]+v[2], 2), [[[round(a, 2), round(b, 2)] for a, b in r] for r in anillos(v[0])]] for v in base0], open(OUT+'/huellas.json', 'w'))
print('sectores', len(sectores), 'vol', len(base0), '+', len(alto_v), 'giro', round(man['giro_grados'], 1), 'cota', Y0, 'crudo', A.min(), A.max()); print(dict(cuenta)); print(dict(est), 'arboles', arb, 'saltos', saltos); print('triángulos', dict(tr), sum(tr.values()))
print('choque: cajas', sum(len(c['cajas']) for c in COL.values()), 'convexos', sum(len(c['convexos']) for c in COL.values())); print('restos', restos[:20])
for s in ('Catedral','Bisbe','Sant Felip','Ardiaca'):
    print([x for x in nom if s in x['nombre']][:2])
