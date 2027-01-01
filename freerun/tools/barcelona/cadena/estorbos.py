"""Qué hay metido en los carriles: cajas de choque y piezas dentro del paso de un coche (2,6 m de ancho, de 0,25 a 3,2 m de alto). uso: estorbos.py zona ..."""
import sys,json,gzip,glob,math,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point,MultiPoint
A='/tmp/claude-0/s/230363906054/scratchpad/copia/freerun/assets/barcelona/'
COCHE={'a4','a4b','taxi','turismo','ranchera','furgoneta','autobus','camion'}
for z in sys.argv[1:]:
    T=json.load(gzip.open(A+z+'/trafico.json.gz')); seg=[];yy=[]
    for c in T:
        for a,b in zip(c['p'][:-1],c['p'][1:]): seg.append(LineString([(a[0],a[2]),(b[0],b[2])]).buffer(1.3,cap_style='flat')); yy.append((a[1]+b[1])/2)
    t=shapely.STRtree(seg); mal=collections.defaultdict(list); nt=0
    for f in glob.glob(A+z+'/s_*.json'):
        d=json.load(open(f)); P=[(k,p[0],p[1],p[2]) for k,v in d['piezas'].items() for p in v]
        def mira(poly,y0,y1,nom):
            for i in t.query(poly,predicate='intersects'):
                if y1>yy[i]+.25 and y0<yy[i]+3.2: mal[nom].append((round(poly.centroid.x,1),round(yy[i],1),round(poly.centroid.y,1))); return
        for c in d['cajas']:
            nt+=1; ca,x,y,zz,L,H,W,g=c[:8]; u=np.array([math.cos(g),-math.sin(g)]); w=np.array([math.sin(g),math.cos(g)]); m=np.array([x,zz])
            poly=Polygon([m+u*a*L/2+w*b*W/2 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))])
            if poly.area<=0: continue
            n=[k for k,px,py,pz in P if math.hypot(px-x,pz-zz)<1.6]
            nom='pieza:'+(n[0]) if n else '%s %.1fx%.1fx%.1f'%(ca,max(L,W),H,min(L,W))
            if n and n[0] in COCHE: nom='COCHE'
            mira(poly,y-H/2,y+H/2,nom)
        for c in d['convexos']:
            q=np.array(c[1:]).reshape(-1,3); mira(MultiPoint(q[:,[0,2]]).convex_hull,q[:,1].min(),q[:,1].max(),'convexo '+c[0])
    print('==',z,'cajas',nt,'km',round(sum(LineString([(p[0],p[2]) for p in c['p']]).length for c in T)/1000,1),'ESTORBOS',sum(map(len,mal.values())))
    for k,v in sorted(mal.items(),key=lambda q:-len(q[1]))[:22]: print('  ',len(v),k,v[:2])
    import pickle,os
    if os.path.exists(f'/tmp/claude-0/s/230363906054/scratchpad/topo/{z}.pkl'):
        cz=pickle.load(open(f'/tmp/claude-0/s/230363906054/scratchpad/topo/{z}.pkl','rb'))['cz']; shapely.prepare(cz); print(' DENTRO DE CALZADA:')
        fu=[(k,round(q[0],1),round(q[2],1)) for f in glob.glob(A+z+'/s_*.json') for k,v in json.load(open(f))['piezas'].items() if k in COCHE for q in v if not cz.contains(Point(q[0],q[2]))]; print(' COCHES FUERA DE LA CALZADA',len(fu),fu[:8])
        for k,v in sorted(mal.items(),key=lambda q:-len(q[1]))[:16]: print('   ',k,sum(cz.contains(Point(p[0],p[2])) for p in v),'de',len(v))
        L=shapely.union_all([LineString([(p[0],p[2]) for p in c['p']]) for c in T]); print('  carril fuera de calzada: %.1f %%'%(100*L.difference(cz).length/L.length))
