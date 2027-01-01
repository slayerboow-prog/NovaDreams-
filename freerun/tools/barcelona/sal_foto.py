"""Sal, agua rosa e islas del pump track, leídas en la foto aérea (PNOA) y el relieve del IGN. uso: sal_foto.py zona foto.npz relieve.tif  ->  osm/<zona>_sal.json"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter as G,median_filter as M,label,binary_closing as BC,binary_opening as BO
from shapely.geometry import box
from shapely.ops import unary_union
S=os.environ.get('TRABAJO','./'); z=sys.argv[1]; o=np.load(sys.argv[2]); paso=.4 if z=='siesta' else 2.0; m0=float(o['dla'])*111200; k=max(1,int(round(paso/m0))); R=np.asarray(Image.fromarray(o['im']).resize((o['im'].shape[1]//k,o['im'].shape[0]//k),Image.BOX)).astype(float)
H,W=R.shape[:2]; dla,dlo=float(o['dla'])*o['im'].shape[0]/H,float(o['dlo'])*o['im'].shape[1]/W; la1,lo0=float(o['lat1']),float(o['lon0']); m=dla*111200; r,g,b=(G(R[...,i],.6) for i in range(3)); L=(r+g+b)/3; sa=np.maximum(np.maximum(r,g),b)-np.minimum(np.minimum(r,g),b)
def poli(q,mn,simp=.9):
    lb,n=label(q); t=np.bincount(lb.ravel()); q=np.isin(lb,[i for i in range(1,n+1) if t[i]*m*m>mn]); F=[]
    for y in range(H):
        x=np.flatnonzero(np.diff(np.r_[0,q[y].astype(np.int8),0])); F+=[box(a,y,c,y+1) for a,c in zip(x[::2],x[1::2])]
    u=unary_union(F).simplify(simp) if F else box(0,0,0,0); gr=lambda c:[[round(la1-y*dla,7),round(lo0+x*dlo,7)] for x,y in c]
    return [[gr(e.coords) for e in (p.exterior,*p.interiors)] for p in getattr(u,'geoms',[u]) if p.area*m*m>mn],int(q.sum()*m*m),q
D={}
if z=='siesta':
    P=[(38.0131-y/.8136*.2/111070,-.6948+x/.8136*.2/83400) for x,y in ((48,775),(150,683),(418,1248),(300,1262))]; im=Image.new('L',(W,H),0); ImageDraw.Draw(im).polygon([((lo-lo0)/dlo,(la1-la)/dla) for la,lo in P],fill=1); den=np.asarray(im)>0
    v=(g>r*1.03)&(g>b*1.10)&(L>95)&den; D['islas'],a1,q1=poli(BO(BC(v,iterations=2),iterations=1),6); D['pista']=[[[list(p) for p in P+P[:1]]]]; print('islas m2',a1,len(D['islas'])); ver=q1
else:
    T=Image.open(sys.argv[3]); A=np.array(T); s=T.tag_v2[33550]; t=T.tag_v2[33922]; ii=np.clip(((t[4]-(la1-(np.arange(H)+.5)*dla))/s[1]).astype(int),0,A.shape[0]-1); jj=np.clip(((lo0+(np.arange(W)+.5)*dlo-t[3])/s[0]).astype(int),0,A.shape[1]-1); Z=A[np.ix_(ii,jj)]
    sal=(L>196)&(sa<34)&(Z<30); sal=BO(BC(sal,iterations=2),iterations=2); ros=(r>g*1.05)&(r>b*1.02)&(Z<-1.35)&~sal; ros=BO(BC(ros,iterations=2),iterations=2)
    lb,n=label(sal); tam=np.bincount(lb.ravel()); sal=np.isin(lb,[i for i in range(1,n+1) if tam[i]*m*m>2500]); D['rosa'],a1,q1=poli(ros,900); D['sal'],a2,q2=poli(sal,2500); print('rosa m2',a1,'sal m2',a2); ver=q2
json.dump(D,open(S+f'osm/{z}_sal.json','w')); q=R.copy(); q[ver]=q[ver]*.4+np.array([255,0,0])*.6
if z!='siesta': q[q1]=q[q1]*.5+np.array([0,90,255])*.5
Image.fromarray(q.astype(np.uint8)).save(S+f'sal_{z}.jpg')
