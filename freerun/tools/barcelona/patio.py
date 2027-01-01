"""Pistas deportivas, neumáticos y edificios sueltos de Torrevieja.
Reales: el sitio, la forma y el color de cada pista (OpenStreetMap y foto aérea PNOA). Estimado: líneas, porterías y canastas, que van según el deporte que dice el mapa.
Neumáticos del Salvador Ruso: existen (lo cuenta quien estudió allí); el punto exacto del césped y el número son estimados. CMO: planta real; altura y fachada, estimadas."""
import math, os, json, random, numpy as np
from shapely.geometry import Polygon, Point, LineString, box
NEUM = ((37.984215, -.672640), (37.984235, -.672290))      # de punta a punta, en el césped junto a los juegos de infantil
CMO = ((37.991160, -.685040), (37.990740, -.684650), 7.0)      # muro largo que sobresale del edificio
def dentro(D, la, lo): return D.zona.buffer(-6).contains(D.xz(Point(*D.plano(la, lo))))
def monta(D): pistas(D); neumaticos(D); cmo(D)
def _color(D, la, lo, r=3.0):
    if not hasattr(D, '_ORT'): f = os.environ.get('ORTO', ''); D._ORT = np.load(f) if f and os.path.exists(f) else None
    o = D._ORT
    if o is None: return None
    i, j = int((float(o['lat1'])-la)/float(o['dla'])), int((lo-float(o['lon0']))/float(o['dlo'])); k = max(1, int(r/(float(o['dla'])*111200))); im = D.__dict__.setdefault('_ORTI', o['im']); q = im[max(0, i-k):i+k, max(0, j-k):j+k].reshape(-1, 3)
    return np.median(q, 0)/255. if len(q) else None
def _plano(D, p, mat, col, alto, paso=4.0):
    x0, z0, x1, z1 = p.bounds
    for i in range(math.floor(x0/paso), math.ceil(x1/paso)):
        for j in range(math.floor(z0/paso), math.ceil(z1/paso)):
            for q in D.piezas(p.intersection(box(i*paso, j*paso, (i+1)*paso, (j+1)*paso)), .004):
                vv, tr = D.tria(q); ys = D.suelo(vv[:, 0], vv[:, 1])+alto; vs = [(float(a[0]), float(y), float(a[1])) for a, y in zip(vv, ys)]
                tr = [t if np.cross(np.subtract(vs[t[1]], vs[t[0]]), np.subtract(vs[t[2]], vs[t[0]]))[1] > 0 else (t[0], t[2], t[1]) for t in tr]; D.add((D.sec(q.centroid.x, q.centroid.y), 'real', 'detalle', mat), vs, tr, col)
def pistas(D):
    for e in D.E:
        t = e.get('tags', {})
        if t.get('leisure') != 'pitch' or e['type'] == 'node': continue
        for g in D.polys(e):
            p = D.xz(g).buffer(0); c = p.centroid
            if p.is_empty or p.area < 90 or not D.zona.buffer(-3).contains(p) or p.intersects(D.OCB.buffer(.2)): continue
            sp = t.get('sport', 'multi'); pe = [q for q in e.get('geometry') or next(m['geometry'] for m in e['members'] if m.get('geometry'))]; la, lo = np.mean([q['lat'] for q in pe]), np.mean([q['lon'] for q in pe]); k = _color(D, la, lo); col = tuple(float(w) for w in np.clip(k**2.2*1.15, .02, .8)) if k is not None else (.30, .14, .10)
            hier = t.get('surface') in ('grass', 'artificial_turf'); _plano(D, p, 'cesped' if hier else 'pintada', (1, 1, 1) if hier else col, .012); D.est['pistas deportivas reales'] += 1
            R = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; a, b = R[1]-R[0], R[2]-R[1]; a, b = (a, b) if np.linalg.norm(a) > np.linalg.norm(b) else (b, a); L, A = np.linalg.norm(a), np.linalg.norm(b); u, v = a/L, b/A; o = R.mean(0); L, A = L-1.6, A-1.6
            if L < 9 or sp in ('boules', 'table_tennis', 'skateboard', 'bowls'): continue
            w = lambda x, y: o+u*x+v*y; li = lambda P, an=.07: _plano(D, LineString([w(*q) for q in P]).buffer(an/2, cap_style='flat', join_style='mitre').intersection(p), 'blanco', (.9, .9, .88), .020, 6.0)
            li([(-L/2,-A/2), (L/2,-A/2), (L/2,A/2), (-L/2,A/2), (-L/2,-A/2)]); li([(0,-A/2), (0,A/2)]); arc = lambda x, r, a0, a1: [(x+r*math.cos(q), r*math.sin(q)) for q in np.linspace(a0, a1, 22)]
            if sp == 'tennis' or sp == 'padel':
                for y in (-A*.375, A*.375): li([(-L/2, y), (L/2, y)])
                m = w(0, 0); D.caja0('estimado', 'detalle', 'hierro', (m[0], float(D.suelo(*m))+.5, m[1]), (.04, .95, A), (float(u[0]), float(u[1])), (.5,.5,.5), choca=True); continue
            li(arc(0, min(1.8, A*.14), 0, 2*math.pi))
            for s in (-1, 1):
                fu = (float(u[0]), float(u[1])); xb = s*L/2
                if sp != 'basketball': li(arc(xb, min(6.0, A*.38), math.pi/2 if s > 0 else -math.pi/2, 3*math.pi/2 if s > 0 else math.pi/2))
                if sp != 'basketball':      # portería de 3 x 2
                    for y in (-1.5, 1.5): q = w(xb, y); D.prisma('estimado', 'detalle', 'blanco', (q[0], float(D.suelo(*q)), q[1]), .045, .045, 2.0, 8, (.95,.95,.95), choca=True)
                    q = w(xb, 0); D.caja0('estimado', 'detalle', 'blanco', (q[0], float(D.suelo(*q))+2.0, q[1]), (.09, .09, 3.09), fu, (.95,.95,.95), choca=True); D.est['porterías (según el deporte del mapa)'] += 1
                if sp != 'soccer':      # canasta: poste, brazo, tablero y aro a 3,05 m
                    q = w(xb+s*.7, 0); y = float(D.suelo(*q)); D.prisma('estimado', 'detalle', 'hierro', (q[0], y, q[1]), .09, .08, 3.5, 8, (.45,.47,.50), choca=True)
                    for d, al, t_, mat, co in ((-.55, 3.35, (1.2, .08, .08), 'hierro', (.45,.47,.50)), (-1.15, 3.45, (.05, 1.05, 1.8), 'blanco', (.95,.95,.95))): r = q+u*s*d; D.caja0('estimado', 'detalle', mat, (r[0], y+al, r[1]), t_, fu, co, choca=True)
                    r = q-u*s*1.45
                    for k_ in range(10): an = k_*.628; D.caja0('estimado', 'detalle', 'pintada', (r[0]+.225*math.cos(an), y+3.05, r[1]+.225*math.sin(an)), (.03, .03, .15), (math.cos(an), math.sin(an)), (.55,.12,.03))
                    D.est['canastas (según el deporte del mapa)'] += 1
def goma(D, c, y, u, tumbado, col=(.035, .035, .038)):
    """Neumático de camión: anillo de caucho con su banda de rodadura."""
    V, T = [], []; n, m = 18, 8; R, r = .40, .15; u3 = np.array([u[0], 0, u[1]]); up = np.array([0, 1., 0]); la = np.array([-u[1], 0, u[0]]); e1, e2, e3 = (u3, la, up) if tumbado else (u3, up, la); o = np.array([c[0], y+(.15 if tumbado else .18), c[1]])
    for i in range(n):
        q = 2*math.pi*i/n
        for j in range(m): k = 2*math.pi*j/m; rr = R+r*(1.0 if i % 2 or math.cos(k) < .6 else .90)*math.cos(k); V.append(tuple(float(w) for w in o+(e1*math.cos(q)+e2*math.sin(q))*rr+e3*r*1.05*math.sin(k)))
    for i in range(n):
        for j in range(m):
            a, b, d, f = i*m+j, ((i+1) % n)*m+j, ((i+1) % n)*m+(j+1) % m, i*m+(j+1) % m; ce = o+(e1*math.cos(2*math.pi*(i+.5)/n)+e2*math.sin(2*math.pi*(i+.5)/n))*R; nn = np.cross(np.subtract(V[b], V[a]), np.subtract(V[d], V[a])); s = np.dot(nn, np.subtract(V[a], ce)) > 0; T += [(a, b, d), (a, d, f)] if s else [(a, d, b), (a, f, d)]
    D.add((D.sec(*c), 'estimado', 'detalle', 'pintada'), V, T, col)
def neumaticos(D):
    if not all(dentro(D, *p) for p in NEUM): return
    a, b = (np.array(D.xz(Point(*D.plano(*p))).coords[0]) for p in NEUM); L = np.linalg.norm(b-a); u = (b-a)/L; v = np.array([-u[1], u[0]]); n = int(L/1.9); rn = random.Random(5)
    for i in range(n):
        for fila in (0, 1):
            c = a+u*(1.9*i+.95*fila)+v*(fila*2.1+rn.uniform(-.15, .15))
            if D.OCB.distance(Point(c)) < 1.0: continue
            y = float(D.suelo(*c)); s = D.sec(*c)
            if fila == 0:      # tumbados: cama elástica
                col = ((.035,.035,.038), (.10,.20,.42), (.42,.08,.06), (.45,.34,.06))[i % 4]; goma(D, c, y, u, True, col); D.COL[s]['cajas'].append(['estimado']+[round(float(q), 3) for q in (c[0], y+.14, c[1], .95, .28, .95, 0)]); D.TOL.append([round(float(c[0]), 3), round(float(c[1]), 3), y+.34, 1.05, 1.05, s]); D.est['neumáticos que rebotan (número y punto estimados)'] += 1
            else: goma(D, c, y, u, False); D.COL[s]['cajas'].append(['estimado']+[round(float(q), 3) for q in (c[0], y+.34, c[1], .85, .68, .30, math.atan2(-u[1], u[0]))]); D.est['neumáticos clavados (estimados)'] += 1
def cmo(D):
    a, b, h = CMO
    if not (dentro(D, *a) and dentro(D, *b)): return
    a, b = (np.array(D.xz(Point(*D.plano(*p))).coords[0]) for p in (a, b)); L = np.linalg.norm(b-a); u = (b-a)/L; n = int(L/6)
    for i in range(n): c = a+u*L*(i+.5)/n; y = float(D.suelo(*c)); D.caja0('estimado', 'detalle', 'revoco', (c[0], y+h/2-.3, c[1]), (L/n+.02, h+.6, .6), (float(u[0]), float(u[1])), (.80,.79,.76), choca=True)
    D.est['muro del CMO (planta real, altura estimada)'] += 1
