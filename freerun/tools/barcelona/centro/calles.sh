# solo el plano de calles de una zona, sobre la foto aérea. uso: calles.sh nombre la0 lo0 la1 lo1 [lat lon radio]
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; N=$1; mkdir -p salida_calles
SOLO_CALLES=topo/$N.pkl BORD=osm/${N}_bord.json ORTO=orto_$N.npz VIALS=osm/${N}_municipal.json ALT=alt_$N.npz SALIDA=$6,$7,$6,$7 v/bin/python -W ignore -u centro/lanza.py topo/pila_$N.txt tubo/distrito.py osm/${N}_l.json mdt_$N.tif salida_calles $2 $3 $4 $5 1 osm/${N}_comercios.json copia/freerun/assets/fonts/BarlowCondensed-600.woff2 osm/horizonte.json osm/sagrada.json 2>&1 | grep -E "bordillos|calles:|Error"
v/bin/python - $N $6 $7 ${8:-130} <<'P'
import sys,pickle,numpy as np,shapely
from PIL import Image,ImageDraw
n,la,lo,R=sys.argv[1],*map(float,sys.argv[2:5]); d=pickle.load(open(f'topo/{n}.pkl','rb')); o=np.load(f'orto_{n}.npz'); C,Sn=d['giro']; CLA,CLO,KX,KY=d['c']; im=Image.fromarray(o['im']).convert('RGB'); lat1,lon0,dla,dlo=(float(o[k]) for k in('lat1','lon0','dla','dlo'))
E=5; u0,v0=(lo-lon0)/dlo,(lat1-la)/dla; ru,rv=R/KX/dlo,R/KY/dla; im=im.crop((int(u0-ru),int(v0-rv),int(u0+ru),int(v0+rv))); f=1100/im.width; im=im.resize((1100,1100)); T=im.copy(); dr=ImageDraw.Draw(im,'RGBA')
def px(c):
    c=np.asarray(c); e=c[:,0]*C-c[:,1]*Sn; nn=-(c[:,0]*Sn+c[:,1]*C); return [(float((CLO+a/KX-lo)*KX/R*550+550),float((la-CLA-b/KY)*KY/R*550+550)) for a,b in zip(e,nn)]
from shapely.geometry import Point
cen=np.array([((lo-CLO)*KX*C-(la-CLA)*KY*Sn),-((lo-CLO)*KX*Sn+(la-CLA)*KY*C)]); vis=Point(cen).buffer(R*1.5); oc=d['oc'].intersection(vis); cz=d['cz'].intersection(vis); ac=vis.difference(oc).difference(cz)
import shapely.geometry as g
def pinta(P,fill):
    m=Image.new('L',im.size,0); q=ImageDraw.Draw(m)
    for p in getattr(P,'geoms',[P]):
        if p.geom_type!='Polygon': continue
        q.polygon(px(p.exterior.coords),fill=255)
        for r in p.interiors: q.polygon(px(r.coords),fill=0)
    im.paste(Image.new('RGB',im.size,fill[:3]),(0,0),m.point(lambda v:v*fill[3]//255))
pinta(ac,(255,205,60,150)); pinta(cz,(40,110,255,130)); dr=ImageDraw.Draw(im)
for P,co,w in ((oc,(60,200,60),4),(cz,(220,0,0),3)):
    for p in getattr(P,'geoms',[P]):
        if p.geom_type=='Polygon': [dr.line(px(r.coords),fill=co,width=w) for r in [p.exterior,*p.interiors]]
im.save(f'topo/{n}_calles.jpg',quality=88)
P
