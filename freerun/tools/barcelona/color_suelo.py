"""Color real del pavimento, de la foto aérea (PNOA, CC BY 4.0), sin coches, sombras, árboles ni tejados: lo tapado se rellena con lo que tiene alrededor. Sale mapa_color.jpg."""
import os, numpy as np, shapely
from PIL import Image
from scipy import ndimage as ndi
def foto(D, x0, z0, lad, N=1280):
    """La foto aérea en la rejilla del mapa: R (color), qué celdas tienen foto, X, Z y metros por celda."""
    f = os.environ.get('ORTO', ''); g = os.path.join(os.path.dirname(f), os.path.basename(f).replace('orto_', 'orto_paseo_')); f = g if os.path.exists(g) else f
    if not f or not os.path.exists(f): return None
    o = np.load(f); im = o['im']; c = (np.arange(N)+.5)/N*lad; X, Z = np.meshgrid(c+x0, c+z0); n = -Z; e = X*D.COSG+n*D.SENG; no = -X*D.SENG+n*D.COSG; px = lad/N
    i = ((float(o['lat1'])-(no/D.KY+D.CLA))/float(o['dla'])).astype(int); j = ((e/D.KX+D.CLO-float(o['lon0']))/float(o['dlo'])).astype(int); den = (i >= 0) & (j >= 0) & (i < im.shape[0]) & (j < im.shape[1]); k = max(1, int(px/(float(o['dla'])*111200))); im = ndi.uniform_filter(im.astype(np.float32), (k, k, 1)); R = np.zeros((N, N, 3), np.float32); R[den] = im[i[den], j[den]]
    return R, den, X, Z, px
def haz(D, x0, z0, lad, N=1280):
    q = foto(D, x0, z0, lad, N)
    if q is None: return
    R, den, X, Z, px = q
    L = R.mean(2); r, v, b = R[..., 0], R[..., 1], R[..., 2]; su = D.libre.difference(D.CZ.buffer(.6)).buffer(-.5); shapely.prepare(su); ok = den & shapely.contains_xy(su, X.ravel(), Z.ravel()).reshape(N, N) & (L > 82) & ~(b > r*1.03) & ~((v > r*1.03) & (v > b*1.08)) & (L < 246)
    ok = ndi.binary_erosion(ok, iterations=1); w = ok.astype(np.float32); s1, s2 = 1.6/px, 9.0/px; a1, a2 = ndi.gaussian_filter(w, s1), ndi.gaussian_filter(w, s2); M = np.dstack([ndi.median_filter(np.where(ok, R[..., q], 0), max(3, int(2.2/px)|1)) for q in range(3)]); M = np.where(M.sum(2, keepdims=True) > 200, M, R)
    f1 = np.dstack([ndi.gaussian_filter(M[..., q]*w, s1) for q in range(3)])/np.maximum(a1, 1e-4)[..., None]; f2 = np.dstack([ndi.gaussian_filter(M[..., q]*w, s2) for q in range(3)])/np.maximum(a2, 1e-4)[..., None]; me = np.median(R[ok], 0) if ok.any() else np.array([170, 160, 150]); q = np.clip(a1*3, 0, 1)[..., None]; q2 = np.clip(a2*20, 0, 1)[..., None]; C = f1*q+(f2*q2+me*(1-q2))*(1-q)
    C = agua(D, C, R, den, X, Z, px)
    Image.fromarray(C.clip(0, 255).astype(np.uint8)).save(D.OUT+'/mapa_color.jpg', quality=90); print('color del suelo: medido en el %.0f %% del pavimento, medio' % (100*ok.sum()/max(1, (shapely.contains_xy(su, X.ravel(), Z.ravel())).sum())), me.round())
def agua(D, C, R, den, X, Z, px):
    """El mar, con el color que tiene en la foto aérea: turquesa sobre la arena, oscuro sobre roca y posidonia. Sin espuma ni destellos."""
    M = getattr(D, 'MARX', None)
    if M is None or not M.hay: return C
    f = lambda p: (shapely.prepare(p), shapely.contains_xy(p, X.ravel(), Z.ravel()).reshape(X.shape))[1]
    zo = f(D.zona.buffer(2)); w0 = f(M.agua.buffer(.4)); ie = ndi.distance_transform_edt(~zo, return_distances=False, return_indices=True); w = np.where(zo, w0, w0[ie[0], ie[1]]); ok = f(M.agua.buffer(-1.5)) & den & ~(R.min(2) > 168)
    if ok.sum() < 200: return C
    s = 3.0/px; a = ndi.gaussian_filter(ok.astype(np.float32), s); G = np.dstack([ndi.gaussian_filter(np.where(ok, R[..., q], 0).astype(np.float32), s) for q in range(3)])/np.maximum(a, 1e-4)[..., None]
    di, ix = ndi.distance_transform_edt(a < .25, return_indices=True); G = G[ix[0], ix[1]]; su = np.dstack([ndi.gaussian_filter(G[..., q], 30/px) for q in range(3)]); k = np.clip(di*px/25, 0, 1)[..., None]; G = G*(1-k)+su*k      # fuera de la foto, el color se funde sin rayas
    print('color del mar: medio', np.median(G[w & (a > .25)], 0).round()); C = C.copy(); C[w] = G[w]; return C
def tinte(D, x, z, base):
    """Color de vértice para que un material de tinte `base` (lineal) salga del color que tiene el suelo en la foto (media de 4 m). El sombreador eleva el color a 1,45."""
    if not hasattr(D, '_SUAVE'):
        f = os.environ.get('ORTO', ''); D._SUAVE = None
        if f and os.path.exists(f): o = np.load(f); m = float(o['dla'])*111200; k = max(1, int(2/m)); im = np.asarray(Image.fromarray(o['im']).resize((o['im'].shape[1]//k, o['im'].shape[0]//k), Image.BOX)).astype(np.float32); D._SUAVE = (np.dstack([ndi.median_filter(im[..., q], 3) for q in range(3)]), float(o['lat1']), float(o['lon0']), float(o['dla'])*o['im'].shape[0]/im.shape[0], float(o['dlo'])*o['im'].shape[1]/im.shape[1])
    if D._SUAVE is None: return np.ones((len(x), 3))
    im, la1, lo0, dla, dlo = D._SUAVE; n = -np.asarray(z, float); x = np.asarray(x, float); e = x*D.COSG+n*D.SENG; no = -x*D.SENG+n*D.COSG; i = np.clip(((la1-(no/D.KY+D.CLA))/dla).astype(int), 0, im.shape[0]-1); j = np.clip(((e/D.KX+D.CLO-lo0)/dlo).astype(int), 0, im.shape[1]-1)
    c = np.clip(im[i, j]/255., .30, .92)**2.2; c[:, 1] = np.minimum(c[:, 1], c[:, 0]*.86); c[:, 2] = np.clip(c[:, 2], c[:, 0]*.42, c[:, 0]*.80)      # arena mojada y algas no la vuelven verde
    return np.clip(c*.52/np.array(base), .25, 1.9)**(1/1.45)
