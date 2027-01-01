"""Pone el sombrillas de la foto en un mapa ya generado. agua_color.py zona la0 lo0 la1 lo1"""
import sys,os,types,json,numpy as np
S='/tmp/claude-0/s/230363906054/scratchpad/'; z,*b=sys.argv[1:6]; sys.path.insert(0,S+'tubo'); os.environ.update(CARACTER='costa',SIN_LASER='1',ORTO=S+f'orto_{z}.npz',ALT=S+f'alt_{z}.npz',VIALS=S+f'osm/{z}_municipal.json',BORD=S+f'osm/{z}_bord.json',FACH=S+f'osm/{z}_fachadas.json',FICHAS=S+'fichas/torre.txt')
sys.argv=['d',S+f'osm/{z}_l.json',S+f'mdt_{z}.tif',S+'salida_zz',*b,'1',S+f'osm/{z}_comercios.json',S+'copia/freerun/assets/fonts/BarlowCondensed-600.woff2',S+'osm/horizonte.json',S+'osm/sagrada.json']
L=open(S+'tubo/distrito.py').read().split('\n'); k=next(i for i,l in enumerate(L) if l.startswith('import mar as _mar')); m=types.ModuleType('dd'); sys.modules['dd']=m; m.__dict__['__name__']='dd'; exec(compile('\n'.join(L[:k+1]),'d','exec'),m.__dict__)
# sustituye las sombrillas de un mapa ya hecho por las que se ven en la foto (osm/zona_sombrillas.json)
import glob,math,random
from shapely.geometry import Point
A=S+f'copia/freerun/assets/barcelona/{z}/'; T=np.load(S+f'salida_{z}/terreno.npz'); H=T['h']; x0,z0,lad=(float(T[k]) for k in('x0','z0','lad'))
def suelo(x,y):
    u=min(max((x-x0)/lad*H.shape[1]-.5,0),H.shape[1]-1.001); v=min(max((y-z0)/lad*H.shape[0]-.5,0),H.shape[0]-1.001); i,j=int(u),int(v); a,b=u-i,v-j; return float(H[j,i]*(1-a)*(1-b)+H[j,i+1]*a*(1-b)+H[j+1,i]*(1-a)*b+H[j+1,i+1]*a*b)
D={os.path.basename(f):json.load(open(f)) for f in glob.glob(A+'s_*_*.json')}; fu=set(); oc=[]
L=json.load(open(S+f'osm/{z}_sombrillas.json')); V=json.load(open(S+f'osm/{z}_sombrillas_v1.json')); viejas=[m.xz(Point(*m.plano(q[0],q[1]))) for q in V]; cerca=lambda x,y: any(abs(p.x-x)<.06 and abs(p.y-y)<.06 for p in viejas); q_=0
for d in D.values():
    P=d['piezas'].get('sombrilla',[]); n=[p for p in P if cerca(p[0],p[2])]; q_+=len(n)
    for p in n: d['cajas']=[c for c in d['cajas'] if not(abs(c[1]-p[0])<.02 and abs(c[3]-p[2])<.02 and c[4]==.08)]; d['toldos']=[t for t in d['toldos'] if not(abs(t[0]-p[0])<.03 and abs(t[2]-p[2])<.03 or abs(t[0]-p[0])<.03 and abs(t[1]-p[2])<.03)]; P.remove(p)
M=m.MARX; rn=random.Random(8); k=0
for la,lo,c in L:
    p=m.xz(Point(*m.plano(la,lo))); n=f's_{math.floor(p.x/64)}_{math.floor(p.y/64)}.json'
    if n not in D or not m.zona.buffer(-3).contains(p) or M.agua.contains(p) or not M.arena.buffer(1).contains(p) or any(math.dist((p.x,p.y),o)<1.9 for o in oc): continue
    if any(math.hypot(b[1]-p.x,b[3]-p.y)<1.0 for b in D[n]['cajas']): continue
    w=max(c); c=[min(1.0,v/max(w,.05)*.92) for v in c] if max(c)-min(c)>.10 else list(rn.choice([(.95,.93,.88),(.80,.70,.50),(.25,.45,.75),(.86,.25,.20),(.95,.80,.25),(.20,.28,.50)])); y=suelo(p.x,p.y); e=.92; oc.append((p.x,p.y)); k+=1
    D[n]['piezas'].setdefault('sombrilla',[]).append([round(float(v),3) for v in(p.x,y,p.y,(la*9e4)%6.28,e,*c)]); D[n]['cajas'].append(['ambiente']+[round(float(v),3) for v in(p.x,y+1.2*e,p.y,.08,2.4*e,.08,0)]); D[n]['toldos'].append([round(float(v),2) for v in(p.x,p.y,y+2.56*e,2.3*e,2.3*e)])
for n,d in D.items(): json.dump(d,open(A+n,'w'),separators=(',',':'))
print(z,'quitadas',q_,'puestas',k)
