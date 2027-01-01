"""Losa de piedra o panot en cada calle de Barcelona, según la vía de OpenStreetMap (peatonal o de convivencia con pavimento de piedra = losa de pared a pared, como se ve en las fotos de fachada
del casco antiguo; junto a una calzada de asfalto, panot). Sale mapa_acera.png (255 losa, 0 panot). Vale para mapas ya hechos: solo usa su distrito.json.
uso: aceras_bcn.py osm.json carpeta_del_mapa [casco]   (casco: barrio antiguo, todo lo que no es acera de una calzada es losa)"""
import sys, json, math, os, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
E = json.load(open(sys.argv[1]))['elements']; A = sys.argv[2].rstrip('/'); m = json.load(open(A+'/distrito.json')); la0, lo0, la1, lo1 = m['zona']; g = math.radians(m['giro_grados']); a, b = (la0+la1)/2, (lo0+lo1)/2; KX = 111320*math.cos(math.radians(a)); X0, Z0, LAD = m['mapa']; N = 1024
def px(p): e, n = (p['lon']-b)*KX, (p['lat']-a)*111132.; x, z = e*math.cos(g)-n*math.sin(g), -(e*math.sin(g)+n*math.cos(g)); return (x-X0)/LAD*N, (z-Z0)/LAD*N
def pinta(f):
    im = Image.new('L', (N, N), 0); d = ImageDraw.Draw(im)
    for e in E:
        t = e.get('tags', {}); q = e.get('geometry') or []
        if f(t) and len(q) > 1: (d.polygon if t.get('area') == 'yes' and len(q) > 3 else d.line)([px(p) for p in q], fill=255)
    return ndi.distance_transform_edt(np.asarray(im) == 0)*LAD/N
CASCO = 'casco' in sys.argv; PIE = ('pedestrian', 'living_street', 'residential', 'service')+(('footway',) if CASCO else ()); DURO = ('paving_stones', 'sett', 'stone', 'paving_stones:30', 'unhewn_cobblestone', 'cobblestone', 'granite', 'concrete:plates')
losa = pinta(lambda t: t.get('highway') in PIE and t.get('surface') in DURO and 'tunnel' not in t and t.get('footway') not in ('sidewalk', 'crossing') or t.get('highway') in ('pedestrian', 'living_street') and not t.get('surface'))
asf = pinta(lambda t: t.get('highway') in ('residential', 'tertiary', 'secondary', 'primary', 'unclassified', 'trunk') and t.get('surface', 'asphalt') == 'asphalt')
v = (asf > 9) & (losa < 45) | (losa < 9) & (losa < asf) if CASCO else (losa < 12) & (losa < asf*1.1); v = ndi.binary_opening(v, iterations=1); Image.fromarray((v*255).astype(np.uint8)).save(A+'/mapa_acera.png'); print(A.split('/')[-1], 'losa en el %.0f %% del mapa' % (100*v.mean()))
