"""Islas del lago del Parque de las Naciones (el mapa de Europa), leídas en la foto aérea dentro del contorno de OpenStreetMap. uso: lago_foto.py foto.npz zona id_del_lago"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter as G,label,binary_opening as BO,binary_closing as BC
from shapely.geometry import box,Polygon
from shapely.ops import unary_union
S=os.environ.get('TRABAJO','./'); o=np.load(sys.argv[1]); z=sys.argv[2]; R=o['im'].astype(float); H,W=R.shape[:2]; la1,lo0,dla,dlo=(float(o[k]) for k in('lat1','lon0','dla','dlo')); m=dla*111200
g=next(e for e in json.load(open(S+f'osm/{z}_l.json'))['elements'] if e['id']==int(sys.argv[3]))['geometry']; L=[((p['lon']-lo0)/dlo,(la1-p['lat'])/dla) for p in g]; im=Image.new('L',(W,H),0); ImageDraw.Draw(im).polygon(L,fill=1); den=np.asarray(im)>0
r,gg,b=(G(R[...,i],1.5) for i in range(3)); t=(r>gg*1.012)&(r-b>9)&(r>112)&den; t=BO(BC(t,iterations=3),iterations=2)
gb=Image.new('L',(W,H),0); d=ImageDraw.Draw(gb)
for p in ([(633,318),(646,316),(652,335),(660,352),(654,368),(640,366),(634,350),(624,344),(622,334),(632,332)],): d.polygon(p,fill=1)      # Gran Bretaña: cubierta de palmeras, a mano sobre la foto
t|=np.asarray(gb)>0; lb,n=label(t); c=np.bincount(lb.ravel()); t=np.isin(lb,[i for i in range(1,n+1) if c[i]*m*m>9]); F=[]
for y in range(H):
    x=np.flatnonzero(np.diff(np.r_[0,t[y].astype(np.int8),0])); F+=[box(a,y,e,y+1) for a,e in zip(x[::2],x[1::2])]
u=unary_union(F).buffer(1).buffer(-1).simplify(.8); gr=lambda q:[[round(la1-y*dla,7),round(lo0+x*dlo,7)] for x,y in q]
json.dump({'lago':gr(L),'islas':[gr(p.exterior.coords) for p in getattr(u,'geoms',[u])]},open(S+f'osm/{z}_lago.json','w')); print('islas',len(getattr(u,'geoms',[u])),'m2',int(t.sum()*m*m),'lago m2',int(den.sum()*m*m))
q=R.copy(); q[t]=q[t]*.5+np.array([255,0,0])*.5; e=den&~(np.roll(den,2,0)&np.roll(den,2,1)&np.roll(den,-2,0)&np.roll(den,-2,1)); q[e]=(255,255,0); Image.fromarray(q.astype(np.uint8)).crop((400,150,1050,560)).save(S+'isla.jpg')
