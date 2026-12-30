"""Piezas comunes para reconstruir distritos: proyección, polígonos de OSM, mallas por sector y colisiones."""
import math, collections, random, numpy as np, shapely, mapbox_earcut as earcut
from shapely.geometry import Polygon, LineString, Point, box
from shapely.ops import polygonize, unary_union
SEC = 64.0; CLA = CLO = KX = KY = 0.0; suelo = None
def centra(la0, lo0, la1, lo1):
    global CLA, CLO, KX, KY
    la = math.radians((la0+la1)/2); e2 = 0.00669438; W = 1-e2*math.sin(la)**2; KY = math.pi/180*6378137*(1-e2)/W**1.5; KX = math.pi/180*6378137*math.cos(la)/W**.5; CLA, CLO = (la0+la1)/2, (lo0+lo1)/2
def xz(la, lo): return ((lo-CLO)*KX, -(la-CLA)*KY)
def num(x):
    try: return float(str(x).replace('m','').replace(',', '.').split(';')[0])
    except Exception: return None
def piezas(g, amin=.5):
    if g.is_empty: return []
    return [p for p in (g.geoms if hasattr(g, 'geoms') else [g]) if p.geom_type == 'Polygon' and p.area > amin]
def linea(e): return [xz(p['lat'], p['lon']) for p in e.get('geometry', []) if p]
def polys(e):
    if e['type'] == 'way': g = linea(e); return [Polygon(g).buffer(0)] if len(g) > 3 and g[0] == g[-1] else []
    out, inn = [], []
    for m in e.get('members', []):
        g = [xz(p['lat'], p['lon']) for p in (m.get('geometry') or []) if p]
        if m['type'] == 'way' and len(g) > 1: (inn if m['role'] == 'inner' else out).append(LineString(g))
    f = lambda L: list(polygonize(unary_union(L))) if L else []
    o = unary_union(f(out)) if out else Polygon()
    return piezas(o.difference(unary_union(f(inn))) if inn else o)
def anillos(p):
    """anillos con el exterior en un sentido fijo y los huecos al revés: la normal (uz,-ux) mira siempre hacia fuera"""
    p = shapely.geometry.polygon.orient(p, 1.0); return [np.array(r.coords) for r in [p.exterior, *p.interiors]]
G = collections.defaultdict(lambda: [[], [], [], []]); COL = collections.defaultdict(lambda: {'cajas': [], 'convexos': [], 'suelo': []})
def sec(x, z): return (math.floor(x/SEC), math.floor(z/SEC))
def add(k, vs, tri, col, uv=None):
    g = G[k]; o = len(g[0]); g[3].extend(uv or [(0.0, 0.0)]*len(vs)); g[0].extend(vs); g[1].extend([(a+o, b+o, c+o) for a, b, c in tri]); g[2].extend([(*col, 1.0)[:4]]*len(vs))
EMI = []
def emite(x, y, z, col, i, halo=0.0):
    """Punto de luz: va al mapa horneado (charcos de luz y reflejos) y, si lleva halo, un resplandor."""
    EMI.append((x, y, z, *col, i))
    if halo: INST[sec(x, z)]['halo'].append([round(q, 3) for q in (x, y, z, 0, halo, *col)])
CAL = (1.0, .68, .40)
INST = collections.defaultdict(lambda: collections.defaultdict(list)); ROM = collections.defaultdict(list)
CAJAS = {'mupi': (1.34,2.6,.24), 'semaforo': (.16,3.5,.16), 'banderola': (.12,4.6,.12), 'senal': (.1,2.6,.1), 'barrera': (1.54,.83,.6), 'palet': (1.2,.15,1.0), 'ladrillos': (1.1,.72,.9), 'hormigonera': (.95,1.1,.95), 'e_caballo': (.12,.17,.08), 'e_gotica': (.9,1.7,.9), 'e_gato': (.13,.26,.2), 'e_ballena': (.7,.9,.9), 'e_toro': (.24,.38,.22), 'mesa': (.6,.74,.6), 'banco': (1.9,.47,.5), 'buzon': (.46,1.3,.46), 'quiosco': (2.7,2.46,1.9), 'contenedor': (1.5,1.45,1.0), 'jardinera': (1.5,.54,.5), 'puesto': (2.8,.88,1.3), 'flores': (1.8,.6,.9), 'fruta': (1.8,.75,.9), 'fuente': (2.4,.62,2.4), 'platano': (.36,3.4,.36), 'naranjo': (.9,.62,.9), 'palmera': (.36,7.4,.36), 'aparcabici': (1.9,.8,.75), 'armario': (.52,1.12,.43), }
_c = lambda L, w, hb, H, lu, za: [((0, .55*hb+.05, 0), (w*2, hb*.88, L-.1)), ((0, (hb+H)/2, (lu+za)/2-.05), (w*1.62, H-hb+.02, (lu-za)*.72))]
COCHES = {'a4': [((0, .58, 0), (1.76, .72, 4.5)), ((0, 1.17, -.55), (1.36, .48, 2.55))], 'a4b': [((0, .58, 0), (1.76, .72, 4.5)), ((0, 1.17, -.55), (1.36, .48, 2.55))], 'turismo': _c(4.05, .87, .92, 1.46, .92, -1.1), 'ranchera': _c(4.45, .90, .92, 1.55, 1.05, -1.72), 'taxi': _c(4.45, .89, .92, 1.50, 1.05, -1.25), 'furgoneta': [((0, .55, 0), (1.9, .95, 4.8)), ((0, 1.5, -.55), (1.75, .98, 3.6))], 'moto': [((0, .5, -.05), (.4, .85, 1.7))], 'coche_tapado': [((0, .5, 0), (1.8, .95, 4.4)), ((0, 1.15, -.1), (1.5, .55, 2.2))], 'drac': [((.05, .75, .2), (1.0, .9, 2.6)), ((.12, 1.2, 2.2), (.7, .7, 1.1)), ((.3, .5, -1.9), (.55, .5, 2.0))]}
def pon(nom, x, z, n, y=None, e=1.0, col=(1,1,1), capa='ambiente'):
    """Pieza repetida del mobiliario (props.py): su cara mira hacia n."""
    y = float(suelo(x, z)) if y is None else y; yaw = math.atan2(n[0], n[1]); s_ = sec(x, z); INST[s_][nom].append([round(q, 3) for q in (x, y, z, yaw, e, *col)])
    if nom in COCHES:
        for (x_, y_, z_), t in COCHES[nom]: c_ = (x+math.cos(yaw)*x_*e+math.sin(yaw)*z_*e, z-math.sin(yaw)*x_*e+math.cos(yaw)*z_*e); COL[sec(*c_)]['cajas'].append([capa]+[round(q, 3) for q in (c_[0], y+y_*e, c_[1], *(q*e for q in t), yaw)])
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
