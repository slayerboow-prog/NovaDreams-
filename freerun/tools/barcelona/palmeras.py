"""Palmeras del paseo vistas en la foto aérea (PNOA, 20 cm): copa verdosa deshilachada, de 2 a 4 m de radio, sobre pavimento, fuera de edificios y agua. Las une al inventario.
uso: palmeras.py foto.npz zona [--mide]"""
import sys,json,numpy as np
from PIL import Image,ImageDraw,ImageFilter
from scipy.ndimage import gaussian_filter as G,maximum_filter as MX
S=__import__('os').environ.get('TRABAJO','./'); o=np.load(sys.argv[1]); z=sys.argv[2]; R=o['im'].astype(float); H,W=R.shape[:2]; la1,lo0,dla,dlo=(float(o[k]) for k in('lat1','lon0','dla','dlo')); m=.2
px=lambda p:((p['lon']-lo0)/dlo,(la1-p['lat'])/dla); d=json.load(open(S+f'osm/{z}_l.json'))['elements']; T=lambda e:e.get('tags',{}); ed=Image.new('L',(W,H),0); ag=Image.new('L',(W,H),0); q=ImageDraw.Draw(ed); w=ImageDraw.Draw(ag)
for e in d:
    gs=[e['geometry']] if e['type']=='way' and e.get('geometry') else [k['geometry'] for k in e.get('members',[]) if k.get('geometry') and k.get('role')!='inner']
    for g in gs:
        if ('building' in T(e) or 'building:part' in T(e)) and len(g)>2: q.polygon([px(p) for p in g],fill=255)
        if T(e).get('natural')=='coastline': w.line([px(p) for p in g],fill=255,width=3)
co=np.asarray(ag)>0; from scipy.ndimage import distance_transform_edt as D; dc=D(~co)*m; ed=np.asarray(ed)>0
r,g,b=(R[...,k] for k in range(3)); L=R.mean(2); hoja=((g>r*.985)&(g>b*1.02)&(L<125)&(L>38)&(r>g*.74)).astype(float); fino=np.abs(L-G(L,3)); tex=G(fino,6)
c=G(hoja,7); an=G(hoja,22); s=c*np.clip(tex/11,0,1.4); s[ed]=0; pico=(s==MX(s,size=int(4.6/m)))&(s>.20)&(dc<130)
P=[(la1-y*dla,lo0+x*dlo,float(s[y,x])) for y,x in zip(*np.nonzero(pico)) if dc[y,x]>5]
print('candidatas',len(P)); im=Image.fromarray(o['im']); w=ImageDraw.Draw(im)
for a,k,_ in P: x,y=(k-lo0)/dlo,(la1-a)/dla; w.ellipse((x-14,y-14,x+14,y+14),outline=(255,0,0),width=3)
im.save(S+f'palm_{z}.jpg')
if '--mide' not in sys.argv:
    p=S+f'osm/{z}_municipal.json'; M=json.load(open(p)); cer=lambda a,b:abs(a[0]-b[0])*111200<4.5 and abs(a[1]-b[1])*87700<4.5
    M['arbres']=[t for t in M['arbres'] if not any(cer(t,q_) for q_ in P)]+[[a,k,'Phoenix dactylifera'] for a,k,_ in P]; json.dump(M,open(p,'w'))
