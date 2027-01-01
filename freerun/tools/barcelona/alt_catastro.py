"""Mapa de alturas a partir de las plantas del Catastro (3,1 m por planta), para las zonas sin láser. uso: alt_catastro.py zona la0 lo0 la1 lo1"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
S=os.environ.get('TRABAJO','./'); z=sys.argv[1]; la0,lo0,la1,lo1=map(float,sys.argv[2:6]); la0-=.0012; lo0-=.0016; la1+=.0012; lo1+=.0016; dla,dlo=.8/111132.,.8/87600.; H,W=int((la1-la0)/dla),int((lo1-lo0)/dlo); im=Image.new('F',(W,H),0); d=ImageDraw.Draw(im); L=[]
E=json.load(open(S+f'osm/{z}_catastro.json')); E=E['elements'] if isinstance(E,dict) else E
for e in E:
    t=e.get('tags',{}); n=t.get('building:levels') or t.get('building:part:levels')
    if n is None: continue
    for g in ([e['geometry']] if e.get('geometry') else [m['geometry'] for m in e.get('members',[]) if m.get('role')!='inner' and m.get('geometry')]): L.append((float(n),g))
for n,g in sorted(L,key=lambda q:q[0]): d.polygon([((p['lon']-lo0)/dlo,(la1-p['lat'])/dla) for p in g],fill=n*3.1)
h=np.asarray(im).astype(np.float32); np.savez_compressed(S+f'alt_{z}.npz',h=h,lat1=la1,lon0=lo0,dla=dla,dlo=dlo); print(z,h.shape,len(L),float(h.max()))
