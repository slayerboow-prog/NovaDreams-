"""Alturas láser (ICGC, CC BY 4.0) sobre el suelo de una zona, 1 m por píxel -> npz (h, lat1, lon0, paso_lat, paso_lon). uso: altura_zona.py salida.npz la0 lo0 la1 lo1"""
import sys, re, io, urllib.request, urllib.parse, numpy as np, concurrent.futures as cf
from PIL import Image
out = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); W, H = int((lo1-lo0)*83400), int((la1-la0)*111070); L = 'model-alcaries-catalunya-lidar-1m-2021-2023'
U = "https://geoserveis.icgc.cat/servei/catalunya/elevacions-territorial/wms?"; B = dict(SERVICE='WMS', VERSION='1.3.0', LAYERS=L, STYLES='', CRS='EPSG:4326', BBOX=f'{la0},{lo0},{la1},{lo1}', WIDTH=W, HEIGHT=H)
def pide(u):
    for k in range(5):
        try: return urllib.request.urlopen(u, timeout=60).read()
        except Exception as e: err = e
    raise err
im = Image.open(io.BytesIO(pide(U+urllib.parse.urlencode(dict(B, REQUEST='GetMap', FORMAT='image/tiff'))))); a = np.array(im.convert('RGB'))[..., 0].astype(float)
rn = np.random.default_rng(1); gr = np.hypot(*np.gradient(a)); P = []
for t in np.linspace(3, a.max()-2, 16):
    c = np.argwhere((abs(a-t) < 5) & (gr < 2) & (a < 254))
    if len(c): P.append(c[rn.integers(len(c))])
def q(p):
    r = pide(U+urllib.parse.urlencode(dict(B, REQUEST='GetFeatureInfo', QUERY_LAYERS=L, FORMAT='image/png', I=int(p[1]), J=int(p[0]), INFO_FORMAT='text/plain'))).decode(); m = re.search(r"value_0 = '([-\d.]+)'", r); return a[p[0], p[1]], float(m[1]) if m else np.nan
with cf.ThreadPoolExecutor(6) as x: R = np.array(list(x.map(q, P)))
R = R[~np.isnan(R[:, 1])]; k = np.polyfit(R[:, 0], R[:, 1], 1); e = np.abs(np.polyval(k, R[:, 0])-R[:, 1]); h = np.maximum(np.polyval(k, a), 0)
np.savez(out, h=h.astype(np.float32), lat1=la1, lon0=lo0, dla=(la1-la0)/H, dlo=(lo1-lo0)/W); print(out, a.shape, 'calibración', k.round(4), 'residuo máx', e.max().round(2), 'puntos', len(R), 'saturados', int((a >= 255).sum()))
