"""Lleva la salida y el coche de una zona ya generada a un sitio abierto cerca de un lugar con nombre, mirando hacia él. uso: mueve_salida.py zona "nombre" [radio]"""
import sys,json,gzip,math,glob,os,pickle,numpy as np,shapely
from shapely.geometry import Point,Polygon,LineString
S=__import__('os').environ.get('TRABAJO','./'); z,nom=sys.argv[1:3]; RA=float(sys.argv[3]) if len(sys.argv)>3 else 110; A=S+'copia/freerun/assets/barcelona/'+z+'/'
m=json.loads(gzip.open(A+'distrito.json.gz').read()); K=pickle.load(open(S+'topo/%s.pkl'%z,'rb')); OC,CZ=K['oc'],K['cz']; shapely.prepare(OC); shapely.prepare(CZ); q=next(q for q in m['sitios'] if nom in q['nombre']); T=np.array([q['x'],q['z']]); D={f:json.load(open(f)) for f in glob.glob(A+'s_*_*.json')}
te=np.load(S+'salida_%s/terreno.npz'%z); H=te['h']; x0,z0,lad=(float(te[k]) for k in('x0','z0','lad')); suelo=lambda x,y:float(H[min(max(int((y-z0)/lad*H.shape[0]),0),H.shape[0]-1),min(max(int((x-x0)/lad*H.shape[1]),0),H.shape[1]-1)])
o=[]
for d in D.values():
    for c in d['cajas']:
        g=suelo(c[1],c[3])
        if c[2]-c[5]/2<g+2 and c[2]+c[5]/2>g+.25: o.append((c[1],c[3],max(c[4],c[6])/2 if max(c[4],c[6])<12 else .5))
o=np.array(o); co=Polygon([(p[0],p[1]) for p in m['contorno']]).buffer(-75); ob=lambda p:float((np.hypot(o[:,0]-p[0],o[:,1]-p[1])-o[:,2]).min()); mej=None
for x in np.arange(T[0]-RA,T[0]+RA,2.5):
    for y in np.arange(T[1]-RA,T[1]+RA,2.5):
        p=np.array([x,y]); P=Point(p)
        if not co.contains(P): continue
        a=OC.distance(P)
        if a<5 or CZ.distance(P)<1.5: continue
        c=min(a,14)+min(ob(p),4)*1.5-math.dist(p,T)*.05
        if mej is None or c>mej[0]:
            u=(T-p)/max(math.dist(T,p),1e-6)
            for an in(.5,-.5,.9,-.9,1.3,-1.3):      # el coche, a 7 m y de tres cuartos
                v=np.array([u[0]*math.cos(an)-u[1]*math.sin(an),u[0]*math.sin(an)+u[1]*math.cos(an)]); k=p+v*7
                if OC.distance(Point(k))>3 and CZ.distance(Point(k))>2.6 and ob(k)>2.6: mej=(c,p,u,k,v); break
c,p,u,k,v=mej; w=np.array([-v[1],v[0]]); f=w if (w@u)<.0 else -w; print('salida',p.round(1),'a',round(math.dist(p,T)),'m de',q['nombre'],'coche',k.round(1))
for fi,d in D.items():
    if 'a4' in d['piezas']:
        e=d['piezas'].pop('a4')[0]; cs=[c for c in d['cajas'] if math.hypot(c[1]-e[0],c[3]-e[2])<1.6 and 1.2<c[6 if c[4]<c[6] else 4]<4.8 and c[2]-e[1]<2]; d['cajas']=[c for c in d['cajas'] if c not in cs]; y1,g1=suelo(*k),math.atan2(f[0],f[1]); fn=A+'s_%d_%d.json'%(math.floor(k[0]/64),math.floor(k[1]/64)); t=D[fn]; t['piezas']['a4']=[[round(float(n),3) for n in(k[0],y1,k[1],g1,*e[4:])]]
        for c in cs:
            r=(c[1]-e[0],c[3]-e[2]); lz=r[0]*math.sin(e[3])+r[1]*math.cos(e[3]); t['cajas'].append([c[0]]+[round(float(n),3) for n in(k[0]+math.sin(g1)*lz,c[2]-e[1]+y1,k[1]+math.cos(g1)*lz,c[4],c[5],c[6],g1)])
        print('coche movido, cajas',len(cs)); break
for fi,d in D.items(): json.dump(d,open(fi,'w'),separators=(',',':'))
m['salida']=[round(float(n),3) for n in(p[0],p[1],suelo(*p),u[0],u[1])]; m['coche']=[round(float(n),2) for n in(k[0],k[1],f[0],f[1],1)]; tx=json.dumps(m,ensure_ascii=False,separators=(',',':')).encode(); gzip.open(A+'distrito.json.gz','wb').write(tx)
if os.path.exists(A+'distrito.json'): open(A+'distrito.json','wb').write(tx)
