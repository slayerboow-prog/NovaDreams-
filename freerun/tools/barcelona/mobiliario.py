"""Mobiliario de la acera con las cantidades de verdad: fuera lo que se inventaba el generador (cubos, armarios, jardineras, pizarras, vapor, mesas) y dentro las
terrazas con licencia (Open Data BCN, CC BY 4.0), cada una en su dirección y con su número de mesas y sillas. También escribe los carriles ya encajados en la calzada.
uso: mobiliario.py carpeta_de_la_zona calles.pkl terreno.npz terrasses.json"""
import sys,json,gzip,math,glob,os,pickle,random,collections,shutil,numpy as np,shapely
from shapely.geometry import Point,LineString,Polygon
from shapely import STRtree
A,PK,TE,TR=sys.argv[1:5]; random.seed(7); K=pickle.load(open(PK,'rb')); CZ,OC=K['cz'],K['oc']; shapely.prepare(CZ); shapely.prepare(OC); T=np.load(TE); H=T['h']; x0,z0,lad=(float(T[k]) for k in('x0','z0','lad')); C,Sn=K['giro']; CLA,CLO,KX,KY=K['c']
def suelo(x,z):
    u=min(max((x-x0)/lad*H.shape[1]-.5,0),H.shape[1]-1.001); v=min(max((z-z0)/lad*H.shape[0]-.5,0),H.shape[0]-1.001); i,j=int(u),int(v); a,b=u-i,v-j
    return float(H[j,i]*(1-a)*(1-b)+H[j,i+1]*a*(1-b)+H[j+1,i]*(1-a)*b+H[j+1,i+1]*a*b)
def xz(la,lo): e,n=(lo-CLO)*KX,(la-CLA)*KY; return np.array([e*C-n*Sn,-(e*Sn+n*C)])
FUERA={'cubo','armario','jardinera','pizarra','vapor','mesa','silla','sombrilla'}
bk=os.environ.get('BK') or A+'/antes_mob'; os.makedirs(bk,exist_ok=True); D={}; MOL={}; est=collections.Counter()
SAL={(round(q[0],2),round(q[1],2)) for q in json.loads(gzip.open(A+'/distrito.json.gz').read()).get('a_mano',[])}      # sitio medido en la foto: se queda
for f in glob.glob(A+'/s_*_*.json'):
    n=os.path.basename(f)
    if not os.path.exists(bk+'/'+n): shutil.copy(f,bk+'/'+n)
    d=json.load(open(bk+'/'+n)); D[n]=d; q=set()
    for k in FUERA&set(d['piezas']):
        ok=[]
        for p in d['piezas'][k]:
            if (round(p[0],2),round(p[2],2)) in SAL or abs(p[1]-suelo(p[0],p[2]))>1.2 or (k in('mesa','silla') and OC.contains(Point(p[0],p[2]))): ok.append(p); continue
            est['fuera: '+k]+=1; q.add((round(p[0],2),round(p[2],2)))
            if k in('mesa','silla','sombrilla') and k not in MOL:
                c=[c for c in d['cajas'] if abs(c[1]-p[0])<.02 and abs(c[3]-p[2])<.02]
                if c: MOL[k]=([[c_[0],c_[2]-p[1],*c_[4:7],c_[7]-p[3] if k!='sombrilla' else 0] for c_ in c],[[t[2]-p[1],*t[3:]] for t in d['toldos'] if abs(t[0]-p[0])<.02 and abs(t[1]-p[2])<.02])
        d['piezas'][k]=ok
        if not ok: del d['piezas'][k]
    nc=len(d['cajas']); d['cajas']=[c for c in d['cajas'] if c[0]=='interior' or (round(c[1],2),round(c[3],2)) not in q]; est['cajas fuera']+=nc-len(d['cajas']); d['toldos']=[t for t in d['toldos'] if (round(t[0],2),round(t[1],2)) not in q]
print('moldes',{k:v for k,v in MOL.items()})
man=json.loads(gzip.open(A+'/distrito.json.gz').read()); cont=Polygon([(p[0],p[1]) for p in man['contorno']]).buffer(-5)
# lo que ya ocupa sitio a ras de calle
oc=[]
for d in D.values():
    for c in d['cajas']:
        g=suelo(c[1],c[3])
        if c[2]-c[5]/2<g+2.2 and c[2]+c[5]/2>g+.18 and max(c[4],c[6])<14:
            u=np.array([math.cos(c[7]),-math.sin(c[7])]); w=np.array([-u[1],u[0]]); m=np.array([c[1],c[3]]); oc.append(Polygon([m+u*a*c[4]/2+w*b*c[6]/2 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]))
for e in man['aberturas']:
    if float(e[5])==0: oc.append(LineString([(e[0],e[2]),(e[0]+e[3]*3.2,e[2]+e[4]*3.2)]).buffer(.8))
for e in man['pozos']: oc.append(Point(e[0],e[2]).buffer(2.6))
for e in man['ascensores']: oc+= [Point(e[0],e[2]).buffer(3),Point(e[3],e[5]).buffer(3)]
s=man['salida']; oc+=[Point(s[0],s[1]).buffer(4.5),Point(man['coche'][0],man['coche'][1]).buffer(3.4)]
arb=STRtree(oc); mia=[]; bor=CZ.boundary
def pon(k,x,z,yaw,col=(1,1,1)):
    y=suelo(x,z); n='s_%d_%d.json'%(math.floor(x/64),math.floor(z/64))
    if n not in D: return
    d=D[n]; d['piezas'].setdefault(k,[]).append([round(float(q),3) for q in(x,y,z,yaw,1.0,*col)]); B,TO=MOL.get(k,([],[]))
    for b in B: d['cajas'].append([b[0]]+[round(float(q),3) for q in(x,y+b[1],z,b[2],b[3],b[4],yaw+b[5] if k!='sombrilla' else 0)])
    for t in TO: d['toldos'].append([round(float(q),3) for q in(x,z,y+t[0],*t[1:])])
    est['puesto: '+k]+=1
PARA=[(.93,.90,.82),(.72,.16,.13),(.16,.36,.30),(.95,.75,.35)]; pide=0; vis=set()
for la,lo,nm,ns,ti,dire in json.load(open(TR)):
    p=xz(la,lo)
    if not cont.contains(Point(p)) or (round(la,6),round(lo,6),nm) in vis or nm<1: continue
    vis.add((round(la,6),round(lo,6),nm)); est['terrazas']+=1; pide+=nm; b=np.array(shapely.shortest_line(bor,Point(p)).coords[0]); t=bor.project(Point(b)) if bor.geom_type=='LineString' else 0
    w=b-p; w=w/max(np.linalg.norm(w),1e-6); u=np.array([-w[1],w[0]]); col=random.choice(PARA); ca=[]
    for i in range(-14,15):
        for j in range(-9,10):
            q=p+u*i*1.75+w*j*1.75; dd=math.dist(q,p)
            if dd<25: ca.append((dd+ .15*abs(i),q[0],q[1]))
    pu=0; ch=min(4,max(2,round(ns/max(nm,1))))
    for _,x,z in sorted(ca):
        if pu>=nm: break
        P=Point(x,z)
        if not cont.contains(P) or CZ.distance(P)<1.15 or OC.distance(P)<2.0 or any(math.hypot(x-a,z-b_)<1.7 for a,b_ in mia) or len(arb.query(P.buffer(1.05),predicate='intersects')): continue
        mia.append((x,z)); yaw=math.atan2(w[0],w[1]); pon('mesa',x,z,yaw); pu+=1
        for a in range(ch): g=yaw+a*2*math.pi/ch; pon('silla',x+math.sin(g)*.68,z+math.cos(g)*.68,g+math.pi)
        if pu%3==1: v=np.array([x,z])+u*.875; pon('sombrilla',v[0],v[1],yaw,col)
print('terrazas',est['terrazas'],'mesas con licencia',pide,'puestas',est['puesto: mesa'])
for n,d in D.items(): json.dump(d,open(A+'/'+n,'w'),separators=(',',':'))
# carriles limpios: acaban antes del borde del mapa y se quita el que aún roce algo sólido (2,2 m de paso, de 0,3 a 3 m de alto)
if K.get('tr'):
    TT=K['tr']; bo=Polygon([(p[0],p[1]) for p in man['contorno']]).buffer(-6); so=[];sy=[]
    for d in D.values():
        for c in d['cajas']:
            if c[0]=='interior' or min(c[4],c[6])>30: continue
            u=np.array([math.cos(c[7]),-math.sin(c[7])]); w=np.array([-u[1],u[0]]); m=np.array([c[1],c[3]]); so.append(Polygon([m+u*a*c[4]/2+w*b*c[6]/2 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))])); sy.append((c[2]-c[5]/2,c[2]+c[5]/2))
        for c in d['convexos']: q=np.array(c[1:]).reshape(-1,3); so.append(shapely.MultiPoint(q[:,[0,2]]).convex_hull); sy.append((q[:,1].min(),q[:,1].max()))
    ts=STRtree(so); vale=[]
    for c in TT:
        P=c['p']; i0=0
        while P and not bo.contains(Point(P[0][0],P[0][2])): P=P[1:]; i0+=1
        while P and not bo.contains(Point(P[-1][0],P[-1][2])): P=P[:-1]
        ok=len(P)>1
        if ok:
            c['para']=[round(q-i0*4,1) for q in c['para'] if q-i0*4>0]; c['p']=P
            for a,b in zip(P[:-1],P[1:]):
                g=LineString([(a[0],a[2]),(b[0],b[2])]).buffer(1.1,cap_style='flat'); y=(a[1]+b[1])/2
                if any(sy[k][1]>y+.3 and sy[k][0]<y+3 for k in ts.query(g,predicate='intersects')): ok=False; est['carriles quitados']+=1; break
        vale.append(ok)
    nu={i:j for j,i in enumerate(i for i,v in enumerate(vale) if v)}; K['tr']=[dict(c,sig=[nu[j] for j in c['sig'] if j in nu]) for i,c in enumerate(TT) if vale[i]]
    print('carriles',len(TT),'->',len(K['tr']),'sin salida',sum(not c['sig'] for c in K['tr']),'km',round(sum(LineString([(p[0],p[2]) for p in c['p']]).length for c in K['tr'])/1000,1))
if K.get('tr'): gzip.open(A+'/trafico.json.gz','wb').write(json.dumps(K['tr'],separators=(',',':')).encode())
man['estimado'].update({k:v for k,v in est.items() if k.startswith('puesto') or k=='terrazas'}); tx=json.dumps(man,ensure_ascii=False,separators=(',',':'),default=int).encode(); gzip.open(A+'/distrito.json.gz','wb').write(tx)
if os.path.exists(A+'/distrito.json'): json.dump(man,open(A+'/distrito.json','w'),ensure_ascii=False,separators=(',',':'))
print(dict(est))
