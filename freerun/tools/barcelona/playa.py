"""Sombrillas de cada playa, vistas en la foto aérea: manchas de 1,5 a 3 m que no son del color de la arena. Son las del día de la foto. uso: playa.py foto.npz zona tope"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter as G,label,center_of_mass,median_filter as M,binary_opening as BO
S=os.environ.get('TRABAJO','./'); o=np.load(sys.argv[1]); z=sys.argv[2]; tope=int(sys.argv[3]) if len(sys.argv)>3 else 400; R=o['im'].astype(float); H,W=R.shape[:2]; la1,lo0,dla,dlo=(float(o[k]) for k in('lat1','lon0','dla','dlo')); m=dla*111200
d=json.load(open(S+f'osm/{z}_l.json'))['elements']; ar=Image.new('L',(W,H),0); w=ImageDraw.Draw(ar); px=lambda p:((p['lon']-lo0)/dlo,(la1-p['lat'])/dla)
for e in d:
    if e.get('tags',{}).get('natural')=='beach':
        for g in ([e['geometry']] if e['type']=='way' else [k['geometry'] for k in e.get('members',[]) if k.get('geometry') and k.get('role')!='inner']): w.polygon([px(p) for p in g],fill=255)
ar=np.asarray(ar)>0; fo=np.stack([M(R[::4,::4,k],size=max(5,int(7/m/4))) for k in range(3)],-1); fo=np.asarray(Image.fromarray(fo.astype(np.uint8)).resize((W,H),Image.BILINEAR)).astype(float)
seca=((fo[...,0]>fo[...,2]*1.05)&(fo.mean(2)>120))|((fo[...,0]>fo[...,2]*.985)&(fo.mean(2)>165)); D=np.abs(R-fo); dif=G(D.max(2)+.6*np.abs((R-R.mean(2,keepdims=True))-(fo-fo.mean(2,keepdims=True))).sum(2),.8/m*.5); k=(dif>38)&ar&seca; k=BO(k,iterations=max(1,int(.35/m))); L,n=label(k); P=[]
for i,(y,x) in enumerate(center_of_mass(k,L,range(1,n+1)),1):
    yy,xx=np.nonzero(L==i) if n<6000 else (np.array([y]),np.array([x])); a=len(yy)*m*m
    if not 1.1<a<14: continue
    c=np.median(R[yy,xx],0); P.append([la1-y*dla,lo0+x*dlo,[round(float(q)/255,2) for q in c],a])
P.sort(key=lambda q:-q[3]); print(z,'manchas',n,'sombrillas',len(P)); P=P[:tope]; im=Image.fromarray(o['im']); w=ImageDraw.Draw(im)
for a,b,c,_ in P: x,y=(b-lo0)/dlo,(la1-a)/dla; w.ellipse((x-6,y-6,x+6,y+6),outline=(255,0,0),width=2)
im.save(S+f'playa_{z}.jpg'); json.dump([[round(a,6),round(b,6),c] for a,b,c,_ in P],open(S+f'osm/{z}_sombrillas.json','w'))
