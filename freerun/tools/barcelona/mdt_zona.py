"""Relieve de una zona desde el lidar del ICGC (CC BY 4.0), muestreado en una rejilla y guardado como GeoTIFF en grados (lo que lee distrito.py).
uso: mdt_zona.py salida.tif lat0 lon0 lat1 lon1 [paso en m]"""
import urllib.request, urllib.parse, re, sys, numpy as np, concurrent.futures as cf, math
from PIL import Image, TiffImagePlugin
out = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); paso = float(sys.argv[6]) if len(sys.argv) > 6 else 30.0
U = "https://geoserveis.icgc.cat/servei/catalunya/elevacions-territorial/wms?"; L = 'model-elevacions-terreny-catalunya-lidar-1m-2021-2023'
ny = max(4, int((la1-la0)*111070/paso)+1); nx = max(4, int((lo1-lo0)*83400/paso)+1); LA = np.linspace(la1, la0, ny); LO = np.linspace(lo0, lo1, nx)
def q(p):
    la, lo = p; d = 2e-5
    u = U+urllib.parse.urlencode(dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetFeatureInfo', LAYERS=L, QUERY_LAYERS=L, STYLES='', CRS='EPSG:4326', BBOX=f'{la-d},{lo-d},{la+d},{lo+d}', WIDTH=3, HEIGHT=3, FORMAT='image/png', I=1, J=1, INFO_FORMAT='text/plain'))
    for k in range(4):
        try:
            r = urllib.request.urlopen(u, timeout=25).read().decode(); m = re.search(r"value_0 = '([-\d.]+)'", r); return float(m[1]) if m else float('nan')
        except Exception: pass
    return float('nan')
P = [(la, lo) for la in LA for lo in LO]
with cf.ThreadPoolExecutor(4) as x: H = np.array(list(x.map(q, P))).reshape(ny, nx)
H[H < -50] = np.nan      # mar o sin dato
print('puntos', H.size, 'sin dato', int(np.isnan(H).sum()), 'mín', np.nanmin(H).round(2), 'máx', np.nanmax(H).round(2))
if np.isnan(H).any():
    from scipy.interpolate import griddata
    ok = ~np.isnan(H); I, J = np.indices(H.shape); H[~ok] = griddata((I[ok], J[ok]), H[ok], (I[~ok], J[~ok]), method='nearest')
K = 8; im = Image.fromarray(H.astype(np.float32), 'F').resize((nx*K, ny*K), Image.BICUBIC)      # suavizado entre muestras
sx = (lo1-lo0)/(nx*K-K); sy = (la1-la0)/(ny*K-K); ifd = TiffImagePlugin.ImageFileDirectory_v2()
ifd[33550] = (sx, sy, 0.0); ifd.tagtype[33550] = 12; ifd[33922] = (0.0, 0.0, 0.0, lo0-(K/2)*sx, la1+(K/2)*sy, 0.0); ifd.tagtype[33922] = 12; ifd[34737] = 'WGS 84|'
im.save(out, tiffinfo=ifd); print(out, im.size)
