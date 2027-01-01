"""Franja de roca natural entre el paseo y el mar, vista en la foto aérea: ocre junto a la costa; la losa es gris. uso: roca.py foto.npz zona"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt as D,gaussian_filter as G,binary_closing as BC,binary_opening as BO,label
S=os.environ.get('TRABAJO','./'); o=np.load(sys.argv[1]); z=sys.argv[2]; k=2; R=o['im'][::k,::k].astype(float); H,W=R.shape[:2]; la1,lo0=float(o['lat1']),float(o['lon0']); dla,dlo=float(o['dla'])*k,float(o['dlo'])*k; m=dla*111200
px=lambda p:((p['lon']-lo0)/dlo,(la1-p['lat'])/dla); co=Image.new('L',(W,H),0); no=Image.new('L',(W,H),0); w,q=ImageDraw.Draw(co),ImageDraw.Draw(no); T=lambda e:e.get('tags',{})
for e in json.load(open(S+f'osm/{z}_l.json'))['elements']:
    gs=[e['geometry']] if e['type']=='way' and e.get('geometry') else [v['geometry'] for v in e.get('members',[]) if v.get('geometry') and v.get('role')!='inner']
    for g in gs:
        if T(e).get('natural')=='coastline': w.line([px(p) for p in g],fill=255,width=2)
        if (T(e).get('natural')=='beach' or 'building' in T(e) or 'building:part' in T(e)) and len(g)>2: q.polygon([px(p) for p in g],fill=255)
d=D(np.asarray(co)==0)*m; r,g,b=(G(R[...,i],1.0/m) for i in range(3)); L=(r+g+b)/3
oc=(r>b*1.13)&(L>88)&(r>g*1.015)&(d<32)&(np.asarray(no)==0); oc=BO(BC(oc,iterations=int(1.6/m)),iterations=int(1.0/m)); lb,n=label(oc); t=np.bincount(lb.ravel()); mn=np.full(n+1,1e9); np.minimum.at(mn,lb.ravel(),d.ravel()); ok=(t*m*m>40)&(mn<5); ok[0]=False; oc=ok[lb]
B=int(round(2/m)); hb,wb=H//B,W//B; c=oc[:hb*B,:wb*B].reshape(hb,B,wb,B).mean((1,3))>.5; Q=[]
for y in range(hb):
    x=0
    while x<wb:
        if c[y,x]:
            x1=x
            while x1<wb and c[y,x1]: x1+=1
            Q.append([la1-y*B*dla,lo0+x*B*dlo,la1-(y+1)*B*dla,lo0+x1*B*dlo]); x=x1
        else: x+=1
json.dump(Q,open(S+f'osm/{z}_roca.json','w')); print(z,'roca m2',int(c.sum()*(B*m)**2)); im=R.copy(); im[oc]=im[oc]*.5+np.array([255,0,0])*.5; Image.fromarray(im.astype(np.uint8)).save(S+f'roca_{z}.jpg')
