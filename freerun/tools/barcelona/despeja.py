"""Último repaso de la calzada, con la misma vara que el control de calidad (estorbos.py): 2,6 m de paso y de 0,25 a 3,2 m de alto.
Un árbol, señal o tendedero que invade el carril se quita; si lo que corta el paso es un muro o una valla de verdad, por ahí no entran coches y se quita el carril.
uso: despeja.py carpeta_de_la_zona [calles.pkl]"""
import sys, os, json, gzip, glob, math, collections, numpy as np, shapely
from shapely.geometry import Polygon, LineString, MultiPoint, Point
A = sys.argv[1].rstrip('/'); T = json.load(gzip.open(A+'/trafico.json.gz')); SOBRA = {'cubo': .05, 'armario': .3}; COCHE = {'a4', 'a4b', 'taxi', 'turismo', 'ranchera', 'furgoneta', 'autobus', 'camion'}; seg, yy, de = [], [], []
for i, c in enumerate(T):
    for a, b in zip(c['p'][:-1], c['p'][1:]): seg.append(LineString([(a[0], a[2]), (b[0], b[2])]).buffer(1.35, cap_style='flat')); yy.append((a[1]+b[1])/2); de.append(i)
POZ = json.loads(gzip.open(A+'/distrito.json.gz').read()).get('pozos', []) if os.path.exists(A+'/distrito.json.gz') else []
CZ = __import__('pickle').load(open(sys.argv[2], 'rb'))['cz'] if len(sys.argv) > 2 else None; shapely.prepare(CZ) if CZ is not None else None
t = shapely.STRtree(seg); fuera = set(); q_ = collections.Counter()
def corta(poly, y0, y1): return {de[i] for i in t.query(poly, predicate='intersects') if y1 > yy[i]+.25 and y0 < yy[i]+3.2}
for f in glob.glob(A+'/s_*.json'):
    d = json.load(open(f)); P = [(k, p) for k, v in d['piezas'].items() for p in v]; malas = {i for i, (k, p) in enumerate(P) if k != 'bajante' and any(math.hypot(p[0]-o[0], p[2]-o[2]) < 2.9 and abs(p[1]-o[1]) < 1.5 for o in POZ)}; cajas = []
    if CZ is not None: malas |= {i for i, (k, p) in enumerate(P) if k in COCHE and not CZ.contains(Point(p[0], p[2]))}      # un coche, siempre sobre la calzada: ni en la arena ni en la acera
    # cubos y armarios eléctricos: se ponían cada 21 m de fachada, muchos más que en la calle real. Quedan siempre los mismos, los que diga su posición
    so = {i for i, (k, p) in enumerate(P) if k in SOBRA and (int(abs(p[0])*100)*7919+int(abs(p[2])*100)*104729) % 1000 >= SOBRA[k]*1000}
    if so:
        q_.update('de más: '+P[i][0] for i in so); d['cajas'] = [c for c in d['cajas'] if c[0] == 'subsol' or not any(math.hypot(P[i][1][0]-c[1], P[i][1][2]-c[3]) < .25 and c[2]-c[5]/2 < P[i][1][1]+.3 and .5 < c[5] < 1.4 and max(c[4], c[6]) < 1.2 for i in so)]
        for i in so: d['piezas'][P[i][0]].remove(P[i][1])
        d['piezas'] = {k: v for k, v in d['piezas'].items() if v}; json.dump(d, open(f, 'w'), separators=(',', ':')); P = [(k, p) for k, v in d['piezas'].items() for p in v]; malas = {i for i, (k, p) in enumerate(P) if k != 'bajante' and any(math.hypot(p[0]-o[0], p[2]-o[2]) < 2.9 and abs(p[1]-o[1]) < 1.5 for o in POZ)} | ({i for i, (k, p) in enumerate(P) if k in COCHE and not CZ.contains(Point(p[0], p[2]))} if CZ is not None else set())
    # nada pegado a la valla de una alcantarilla: entre ella y un árbol se queda uno encajado
    for c in d['cajas']:
        x, y, z, L, H, W, g = c[1:8]; u = np.array([math.cos(g), -math.sin(g)]); w = np.array([-u[1], u[0]]); m = np.array([x, z]); po = Polygon([m+u*a*L/2+w*b*W/2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]); k = corta(po, y-H/2, y+H/2) if po.area > 0 else ()
        if k:
            n = [i for i, (nom, p) in enumerate(P) if math.hypot(p[0]-x, p[2]-z) < 1.0 and max(L, W) < 4]
            if n: malas.add(n[0])
            else: fuera |= k; q_['carriles cortados por algo fijo'] += 1
    for c in d['convexos']:
        v = np.array(c[1:]).reshape(-1, 3); k = corta(MultiPoint(v[:, [0, 2]]).convex_hull, v[:, 1].min(), v[:, 1].max())
        if k: fuera |= k
    if malas:
        M = [P[i] for i in malas]; q_.update('quitado: '+k for k, _ in M); d['cajas'] = [c for c in d['cajas'] if c[0] == 'subsol' or not any(math.hypot(p[0]-c[1], p[2]-c[3]) < 1.0 and max(c[4], c[6]) < 4 for _, p in M)]
        for k, p in M: d['piezas'][k].remove(p)
        d['piezas'] = {k: v for k, v in d['piezas'].items() if v}; json.dump(d, open(f, 'w'), separators=(',', ':'))
nu = {i: j for j, i in enumerate(i for i in range(len(T)) if i not in fuera)}; T2 = [dict(c, sig=[nu[j] for j in c['sig'] if j in nu]) for i, c in enumerate(T) if i in nu]
gzip.open(A+'/trafico.json.gz', 'wb').write(json.dumps(T2, separators=(',', ':')).encode()); print('despeja', A.split('/')[-1], 'carriles', len(T), '->', len(T2), dict(q_))
