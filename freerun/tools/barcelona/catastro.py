"""Edificios del Catastro (INSPIRE, D.G. del Catastro) con las plantas de cada parte, como elementos de OpenStreetMap. uso: catastro.py salida.json la0 lo0 la1 lo1"""
import sys,json,urllib.request,xml.etree.ElementTree as ET,concurrent.futures as cf,time
import numpy as np
from pyproj import Transformer
out=sys.argv[1]; la0,lo0,la1,lo1=map(float,sys.argv[2:6]); EP=25830 if lo0<0 else 25831; T=Transformer.from_crs(4326,EP,always_xy=True); I=Transformer.from_crs(EP,4326,always_xy=True)
xs,ys=T.transform([lo0,lo1,lo0,lo1],[la0,la0,la1,la1]); x0,x1,y0,y1=min(xs),max(xs),min(ys),max(ys); P=400
def pide(a):
    t,x,y=a; u=f'http://ovc.catastro.meh.es/INSPIRE/wfsBU.aspx?service=WFS&version=2.0.0&request=GetFeature&typenames=BU.{t}&srsname=EPSG:{EP}&bbox={x:.0f},{y:.0f},{min(x+P,x1):.0f},{min(y+P,y1):.0f}'
    for k in range(4):
        try: return t,urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'map-tool/1.0'}),timeout=60).read()
        except Exception as e: err=e; time.sleep(2)
    print('falla',a,err); return t,b''
L=[(t,x,y) for t in('BUILDING','BUILDINGPART') for x in np.arange(x0,x1,P) for y in np.arange(y0,y1,P)]
tg=lambda e:e.tag.split('}')[-1]; V={}
with cf.ThreadPoolExecutor(4) as ex:
    for t,r in ex.map(pide,L):
        if not r.startswith(b'<?xml'): continue
        for m in ET.fromstring(r).iter():
            if tg(m) not in('Building','BuildingPart'): continue
            i=[v for k,v in m.attrib.items() if k.endswith('id')][0]; pl=use=anyo=None; an=[]
            for q in m.iter():
                n=tg(q)
                if n=='numberOfFloorsAboveGround' and q.text: pl=int(q.text)
                elif n=='currentUse' and q.text: use=q.text
                elif n=='beginning' and q.text: anyo=q.text[:4]
                elif n in('exterior','interior'):
                    for pp in q.iter():
                        if tg(pp)=='posList':
                            c=np.array(pp.text.split(),float).reshape(-1,2); lo,la=I.transform(c[:,0],c[:,1]); an.append((n,[{'lat':round(float(a),7),'lon':round(float(o),7)} for a,o in zip(la,lo)]))
            V[(t,i)]=(pl,use,anyo,an)
E=[]
for k,((t,i),(pl,use,anyo,an)) in enumerate(V.items()):
    tags={'building' if t=='BUILDING' else 'building:part':'yes','ref:catastro':i}
    if pl: tags['building:levels']=str(pl)
    if anyo and anyo.isdigit(): tags['start_date']=anyo
    if use: tags['uso']=use
    ex=[g for r,g in an if r=='exterior']; inn=[g for r,g in an if r=='interior']
    if len(ex)==1 and not inn: E.append({'type':'way','id':9*10**9+k,'tags':tags,'geometry':ex[0]})
    elif ex: E.append({'type':'relation','id':9*10**9+k,'tags':dict(tags,type='multipolygon'),'members':[{'type':'way','role':'outer' if r=='exterior' else 'inner','geometry':g} for r,g in an]})
json.dump({'elements':E},open(out,'w'))
import collections
print('edificios',sum(1 for k in V if k[0]=='BUILDING'),'partes',sum(1 for k in V if k[0]!='BUILDING'),'plantas',sorted(collections.Counter(v[0] for k,v in V.items() if k[0]!='BUILDING').items(),key=lambda q:q[0] or 0),'usos',collections.Counter(v[1] for v in V.values()).most_common(8))
