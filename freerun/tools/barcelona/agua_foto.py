"""Límite real entre la roca y el mar, leído en la foto aérea (PNOA) junto a la línea de costa de OpenStreetMap: pozas, entrantes e islotes.
uso: agua_foto.py foto.npz zona   ->  osm/<zona>_agua.json (polígonos en grados: banda revisada y agua dentro de ella)"""
import sys,os,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt as D,gaussian_filter as G,binary_closing as BC,binary_opening as BO,label
from shapely.geometry import Polygon,box
from shapely.ops import unary_union
S=os.environ.get('TRABAJO','./'); o=np.load(sys.argv[1]); z=sys.argv[2]; k=2; R=o['im'][::k,::k].astype(float); H,W=R.shape[:2]; la1,lo0=float(o['lat1']),float(o['lon0']); dla,dlo=float(o['dla'])*k,float(o['dlo'])*k; m=dla*111200; BANDA=34.
px=lambda p:((p['lon']-lo0)/dlo,(la1-p['lat'])/dla); co=Image.new('L',(W,H),0); w=ImageDraw.Draw(co); ed=Image.new('L',(W,H),0); q=ImageDraw.Draw(ed)
for e in json.load(open(S+f'osm/{z}_l.json'))['elements']:
    t=e.get('tags',{}); g=e.get('geometry')
    if not g: continue
    if t.get('natural')=='coastline': w.line([px(p) for p in g],fill=255,width=2)
    if ('building' in t or t.get('leisure')=='swimming_pool') and len(g)>2: q.polygon([px(p) for p in g],fill=255)
d=D(np.asarray(co)==0)*m; r,g,b=(G(R[...,i],.5/m) for i in range(3)); L=(r+g+b)/3
azul=(b>r*1.10)&(g>r*1.04)&(np.asarray(ed)==0); lb,n=label(BO(BC(azul,iterations=2),iterations=1)); t=np.bincount(lb.ravel()); mar=np.isin(lb,[i for i in range(1,n+1) if t[i]*m*m>25]); lejos=mar&(d<BANDA)
# del lado del mar (según el mapa), con reflejos u oscuro, es agua salvo que se vea roca: ocre, seca o con algas
lb,n=label(np.asarray(co)==0); t=np.bincount(lb.ravel(),weights=mar.ravel().astype(float)); t[0]=0; lado=lb==t.argmax(); r2,g2,b2=(G(R[...,i],1.3/m) for i in range(3)); L2=(r2+g2+b2)/3
roca=((r2>b2*1.06)|(g2>b2*1.10)&(r2>b2*.98))&(L2>52); roca=BO(roca,iterations=max(1,int(.8/m))); mar|=lado&~roca&(d<BANDA)
esp=(L>172)&(abs(r-b)<22)&(D(~mar)*m<7); mar=BC(mar|esp,iterations=int(1/m)); lb,n=label(mar); t=np.bincount(lb.ravel()); mar=np.isin(lb,[i for i in range(1,n+1) if t[i]*m*m>25])&(d<BANDA)
pl=Image.new('L',(W,H),0); qp=ImageDraw.Draw(pl)      # charcos y arena mojada de una playa no son mar: dentro de ella solo cuenta el agua unida al mar
for e in json.load(open(S+f'osm/{z}_l.json'))['elements']:
    if e.get('tags',{}).get('natural') in('beach','sand'):
        for g in ([e['geometry']] if e.get('geometry') else [v['geometry'] for v in e.get('members',[]) if v.get('geometry') and v.get('role')!='inner']):
            if len(g)>2: qp.polygon([px(p) for p in g],fill=255)
lb,n=label(mar); gm=np.bincount(lb.ravel()); gm[0]=0; mar&=(lb==gm.argmax())|(np.asarray(pl)==0)
tie=~mar&(d<BANDA); lb,n=label(tie); t=np.bincount(lb.ravel()); mar|=np.isin(lb,[i for i in range(1,n+1) if t[i]*m*m<9]); ban=d<BANDA
def poli(M):      # tiras de píxel unidas: exacto y sin bibliotecas de imagen
    F=[]
    for y in range(H):
        x=np.flatnonzero(np.diff(np.r_[0,M[y].astype(np.int8),0]))
        F+= [box(a,y,c,y+1) for a,c in zip(x[::2],x[1::2])]
    u=unary_union(F).simplify(.9); return [p for p in getattr(u,'geoms',[u]) if p.area*m*m>6]
gr=lambda p:[[[round(la1-y*dla,7),round(lo0+x*dlo,7)] for x,y in r_.coords] for r_ in (p.exterior,*p.interiors)]
json.dump({'agua':[gr(p) for p in poli(mar)],'banda':[gr(p) for p in poli(ban)]},open(S+f'osm/{z}_agua.json','w')); print(z,'agua en la banda m2',int(mar.sum()*m*m),'de',int(ban.sum()*m*m))
im=R.copy(); im[mar]=im[mar]*.6+np.array([0,60,255])*.4; e=ban&~(np.roll(ban,1,0)&np.roll(ban,1,1)&np.roll(ban,-1,0)); im[e]=(255,0,0); Image.fromarray(im.astype(np.uint8)).save(S+f'agua_{z}.jpg')
