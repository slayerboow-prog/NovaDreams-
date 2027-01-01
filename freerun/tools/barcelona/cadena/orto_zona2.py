"""Foto aérea vertical (ICGC, CC BY 4.0) de una zona, para leer de ella el color de cada azotea. uso: orto_zona.py salida.npz la0 lo0 la1 lo1 [m por píxel]"""
import sys, io, urllib.request, urllib.parse, numpy as np
from PIL import Image
out = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); m = float(sys.argv[6]) if len(sys.argv) > 6 else .4; W, H = int((lo1-lo0)*83400/m), int((la1-la0)*111070/m)
def trozo(a0, o0, a1, o1, w, h):      # el servidor no da más de unos 4000 píxeles por lado: se pide por trozos y se cose
    u = ''+__import__('os').environ.get('WMS','https://geoserveis.icgc.cat/servei/catalunya/orto-territorial/wms?')+''+urllib.parse.urlencode(dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetMap', LAYERS=__import__('os').environ.get('CAPA', 'ortofoto_10cm_color_2020'), STYLES='', CRS='EPSG:4326', BBOX=f'{a0},{o0},{a1},{o1}', WIDTH=w, HEIGHT=h, FORMAT='image/jpeg'))
    for k in range(4):
        try: return np.array(Image.open(io.BytesIO(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'map-tool/1.0'}), timeout=120).read())).convert('RGB'))
        except Exception as e: err = e
    raise err
T = 2000; dla, dlo = (la1-la0)/H, (lo1-lo0)/W; im = np.zeros((H, W, 3), np.uint8)
for y in range(0, H, T):
    for x in range(0, W, T):
        h, w = min(T, H-y), min(T, W-x); im[y:y+h, x:x+w] = trozo(la1-(y+h)*dla, lo0+x*dlo, la1-y*dla, lo0+(x+w)*dlo, w, h)
np.savez_compressed(out, im=im, lat1=la1, lon0=lo0, dla=dla, dlo=dlo); print(out, im.shape, im.mean((0, 1)).round())
