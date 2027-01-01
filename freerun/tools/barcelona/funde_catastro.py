"""Mapa abierto + Catastro: la planta y las alturas de cada edificio, del Catastro; nombre, tipo y forma del tejado, de OpenStreetMap. Escribe osm/<z>_l.json y alt_<z>.npz
(altura por plantas, para el láser que aquí no hay). uso: funde_catastro.py zona"""
import sys,json,numpy as np,collections
from shapely.geometry import Polygon
from shapely.ops import unary_union
from shapely import STRtree
from PIL import Image,ImageDraw
S=__import__('os').environ.get('TRABAJO','./'); z=sys.argv[1]; K=None; PL=3.1
d=json.load(open(S+f'osm/{z}.json'))['elements']; K=(111320*np.cos(np.radians(np.mean([e['lat'] for e in d if 'lat' in e][:4000]))),111000.); cat=json.load(open(S+f'osm/{z}_catastro.json'))['elements']; T=lambda e:e.get('tags',{})
def pol(e):
    P=lambda g:Polygon([(p['lon']*K[0],p['lat']*K[1]) for p in g]).buffer(0)
    if e['type']=='way': return P(e['geometry']) if len(e.get('geometry') or [])>3 else Polygon()
    o=[P(m['geometry']) for m in e.get('members',[]) if m.get('role')!='inner' and len(m.get('geometry') or [])>3]; i=[P(m['geometry']) for m in e.get('members',[]) if m.get('role')=='inner' and len(m.get('geometry') or [])>3]
    return unary_union(o).difference(unary_union(i)) if o else Polygon()
es=lambda e:'building' in T(e) or 'building:part' in T(e)
B=[e for e in cat if 'building' in T(e)]; PB=[pol(e) for e in B]; A=STRtree(PB); pt=[e for e in cat if 'building:part' in T(e) and T(e).get('building:levels')]
c=collections.Counter(); quita=set(); PT=[pol(e) for e in pt]; TP=STRtree(PT)
for k,e in enumerate(B):                                   # plantas del edificio: las de su parte más extendida
    v=collections.Counter()
    for j in TP.query(PB[k]):
        a=PT[j].intersection(PB[k]).area
        if a>1: v[int(T(pt[j])['building:levels'])]+=a
    if v: e['tags']['building:levels']=str(v.most_common(1)[0][0])
for n,e in enumerate(d):
    if not es(e): continue
    p=pol(e)
    if p.is_empty: continue
    m=[(PB[j].intersection(p).area,j) for j in A.query(p)]; s=sum(a for a,_ in m)
    if s>.5*p.area:
        a,j=max(m); t={k:v for k,v in T(e).items() if k not in('building:levels','height','building:part','source')}
        if a>.5*PB[j].area and 'building' in t: B[j]['tags'].update({k:v for k,v in t.items() if not(k=='building' and v=='yes')})
        elif 'name' in t: c['con nombre conservados']+=1; continue
        quita.add(n); c['osm sustituidos']+=1
    else: c['solo en osm']+=1
IG=[k for k,e in enumerate(B) if T(e).get('amenity')=='place_of_worship' and T(e).get('building')=='church']      # una nave de iglesia tiene una planta, pero no 3 metros
fuera=set()
for k in IG:
    B[k]['tags'].update({'height':B[k]['tags'].get('height','12'),'roof:shape':B[k]['tags'].get('roof:shape','flat')}); B[k]['tags'].pop('building:levels',None); fuera|={int(j) for j in TP.query(PB[k]) if PT[j].intersection(PB[k]).area>.5*PT[j].area}
for n,e in enumerate(d):
    if T(e).get('building:part')=='tower' and 'height' not in T(e): e['tags'].update({'height':'27','roof:height':'5'}); e['tags'].pop('building:levels',None); quita.discard(n); c['campanarios (altura estimada)']+=1
pt=[e for j,e in enumerate(pt) if j not in fuera]
E=[e for n,e in enumerate(d) if n not in quita]+B+pt; K2={'building','building:part','leisure','natural','landuse','highway','man_made','amenity','tourism','historic','area','area:highway','barrier','railway','waterway','sport'}
def vale(e): t=T(e); return not(e['type']=='relation' and (t.get('type') in('boundary','route','route_master','network','public_transport') or 'boundary' in t or not(K2&set(t))))
json.dump({'elements':[e for e in E if vale(e)]},open(S+f'osm/{z}_l.json','w'))
if '--laser' in sys.argv: print(dict(c),'catastro',len(B),'partes',len(pt)); sys.exit()      # donde hay láser, las alturas las da él
o=np.load(S+f'orto_{z}.npz'); H,W=o['im'].shape[:2]; la1,lo0,dla,dlo=(float(o[k]) for k in('lat1','lon0','dla','dlo')); h=Image.new('F',(W//2,H//2),0); q=ImageDraw.Draw(h)
for e in sorted(pt,key=lambda e:int(T(e)['building:levels'])):
    for g in ([e['geometry']] if e['type']=='way' else [m['geometry'] for m in e['members'] if m['role']=='outer']): q.polygon([((p['lon']-lo0)/dlo/2,(la1-p['lat'])/dla/2) for p in g],fill=int(T(e)['building:levels'])*PL+.6)
np.savez(S+f'alt_{z}.npz',h=np.asarray(h).astype(np.float32),lat1=la1,lon0=lo0,dla=dla*2,dlo=dlo*2)
print(dict(c),'catastro',len(B),'partes',len(pt),'plantas máx',max(int(T(e)['building:levels']) for e in pt))
