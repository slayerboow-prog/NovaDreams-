"""Auditoría de parkour de un barrio: qué objetos no son sólidos y qué sitios de la calle no tienen nada que usar cerca.
uso: usables.py carpeta_del_barrio [radio_m]"""
import json, gzip, glob, sys, math, collections, numpy as np
from scipy.spatial import cKDTree
D = sys.argv[1].rstrip('/')+'/'; R = float(sys.argv[2]) if len(sys.argv) > 2 else 8.0
caj, conv, sue, pz = [], [], [], collections.defaultdict(list)
for f in glob.glob(D+'s_*.json.gz'):
    d = json.load(gzip.open(f)); caj += [c[1:] for c in d['cajas']]
    for c in d['convexos']: p = np.array(c[1:]).reshape(-1, 3); conv.append((*p.min(0), *p.max(0)))
    if d['suelo']: sue.append(np.array(d['suelo']).reshape(-1, 3, 3))
    for k, v in d['piezas'].items(): pz[k] += v
caj = np.array(caj); conv = np.array(conv); T = np.concatenate(sue)
def dentro(x, z, y0, y1, m=.12):
    """¿Hay algo sólido en (x, z) entre esas alturas?"""
    i = TC.query_ball_point((x, z), 9.0); c = caj[i]
    if len(c):
        co, si = np.cos(c[:, 6]), np.sin(c[:, 6]); dx, dz = x-c[:, 0], z-c[:, 2]; u = dx*co-dz*si; w = dx*si+dz*co
        if np.any((abs(u) < c[:, 3]/2+m) & (abs(w) < c[:, 5]/2+m) & (c[:, 1]-c[:, 4]/2 < y1) & (c[:, 1]+c[:, 4]/2 > y0)): return True
    return bool(len(conv) and np.any((conv[:, 0]-m < x) & (conv[:, 3]+m > x) & (conv[:, 2]-m < z) & (conv[:, 5]+m > z) & (conv[:, 1] < y1) & (conv[:, 4] > y0)))
TC = cKDTree(caj[:, [0, 2]])
NADA = {'halo', 'vapor', 'foco'}
print('objetos que se atraviesan (sin nada sólido):')
for k, v in sorted(pz.items()):
    if k in NADA: continue
    m = v if len(v) < 300 else v[::len(v)//300]; n = sum(dentro(e[0], e[2], e[1]-.6, e[1]+1.0) for e in m)
    if n < len(m)*.97: print('  %-13s %5d  sólidos %3d %%' % (k, len(v), 100*n/len(m)))
# suelo de calle: puntos cada 4 m sobre triángulos llanos, sin edificio encima
n = np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0]); ar = np.linalg.norm(n, axis=1)/2; ok = (ar > .01) & (abs(n[:, 1])/np.maximum(ar*2, 1e-9) > .8); T = T[ok]
P = {}; rng = np.random.default_rng(1); ar = ar[ok]
w = rng.choice(len(T), size=int(min(ar.sum()*.6, 200000)), p=ar/ar.sum()); a, b = rng.random((2, len(w), 1)); s = a+b > 1; a[s[:, 0]] = 1-a[s[:, 0]]; b[s[:, 0]] = 1-b[s[:, 0]]
Q = T[w, 0]+a*(T[w, 1]-T[w, 0])+b*(T[w, 2]-T[w, 0])
for q in Q:
    c = (int(q[0]//4), int(q[2]//4))
    if q[1] > -9 and c not in P: P[c] = q
P = np.array([q for q in P.values() if not dentro(q[0], q[2], q[1]+.3, q[1]+2.0, 0)])
from shapely.geometry import Polygon, Point
man = json.load(gzip.open(D+'distrito.json.gz')); K = man.get('contorno') or []; K = Polygon([(k[0], k[-1]) for k in K]).buffer(-3) if len(K) > 3 else None
if K is not None and K.area > 100: P = np.array([q for q in P if K.contains(Point(q[0], q[2]))])      # solo lo jugable
# apoyos: cajas y volúmenes con el borde a la altura de un vault, un gato o una barra (0,35 a 4,5 m), y paredes para wall run
A = []
for c in caj:
    A.append((c[0], c[2], c[1]+c[4]/2, c[3]*c[5], max(c[3], c[5])))
A = np.array(A); TA = cKDTree(A[:, :2]); vac = []
for q in P:
    i = TA.query_ball_point((q[0], q[2]), R); h = A[i][:, 2]-q[1] if i else np.array([]); k = int(((h > .35) & (h < 4.5)).sum())
    vac.append(k)
vac = np.array(vac); print('calle: %d puntos cada 4 m · con 0 apoyos a %.0f m: %.1f %% · menos de 3: %.1f %% · mediana %d' % (len(P), R, 100*(vac == 0).mean(), 100*(vac < 3).mean(), np.median(vac)))
if (vac < 3).any():
    V = P[vac < 3]; g = collections.Counter((int(x//32)*32, int(z//32)*32) for x, _, z in V); print('  huecos (celda de 32 m: puntos):', g.most_common(10))
