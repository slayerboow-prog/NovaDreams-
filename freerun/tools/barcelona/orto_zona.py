"""Foto aérea vertical (ICGC, CC BY 4.0) de una zona, para leer de ella el color de cada azotea. uso: orto_zona.py salida.npz la0 lo0 la1 lo1 [m por píxel]"""
import sys, io, urllib.request, urllib.parse, numpy as np
from PIL import Image
out = sys.argv[1]; la0, lo0, la1, lo1 = map(float, sys.argv[2:6]); m = float(sys.argv[6]) if len(sys.argv) > 6 else .4; W, H = int((lo1-lo0)*83400/m), int((la1-la0)*111070/m)
u = 'https://geoserveis.icgc.cat/servei/catalunya/orto-territorial/wms?'+urllib.parse.urlencode(dict(SERVICE='WMS', VERSION='1.3.0', REQUEST='GetMap', LAYERS=__import__('os').environ.get('CAPA', 'ortofoto_10cm_color_2020'), STYLES='', CRS='EPSG:4326', BBOX=f'{la0},{lo0},{la1},{lo1}', WIDTH=W, HEIGHT=H, FORMAT='image/jpeg'))
im = np.array(Image.open(io.BytesIO(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'map-tool/1.0'}), timeout=120).read())).convert('RGB')); np.savez_compressed(out, im=im, lat1=la1, lon0=lo0, dla=(la1-la0)/H, dlo=(lo1-lo0)/W); print(out, im.shape, im.mean((0, 1)).round())
