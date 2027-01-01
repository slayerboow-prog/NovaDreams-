"""Qué acera hay en cada sitio, según la foto oficial de fachada más cercana (aceras_lee.py): adoquín rosado en espiga o cemento verde. Sale mapa_acera.png (0 rosado, 255 verde)."""
import os, json, numpy as np
from PIL import Image
from scipy.spatial import cKDTree
def haz(D, x0, z0, lad, N=640):
    f = os.environ.get('FACH', '').replace('_fachadas', '_aceras')
    if not f or not os.path.exists(f): return
    L = json.load(open(f))
    if len(L) < 5: return
    from shapely.geometry import Point
    P = np.array([(lambda p: (p.x, p.y))(D.xz(Point(*D.plano(q[0], q[1])))) for q in L]); ve = np.array([q[2] == 2 for q in L]); t = cKDTree(P)
    ok = np.array([not v or sum(ve[j] for j in t.query_ball_point(P[i], 75)) > 1 for i, v in enumerate(ve)])      # un verde solo suele ser un coche o una planta
    P, ve = P[ok], ve[ok]; t = cKDTree(P); c = (np.arange(N)+.5)/N*lad; X, Z = np.meshgrid(c+x0, c+z0); d, i = t.query(np.c_[X.ravel(), Z.ravel()], k=min(5, len(P))); w = 1/(d+6); v = ((ve[i]*2.8*w).sum(1) > ((~ve[i])*w).sum(1)) & (d[:, 0] < 90)
    Image.fromarray((v.reshape(N, N)*255).astype(np.uint8)).save(D.OUT+'/mapa_acera.png'); D.est['aceras leídas en las fotos de fachada'] += len(P); print('aceras: fotos', len(P), 'verdes', int(ve.sum()), 'mapa verde %.1f %%' % (100*v.mean()))
