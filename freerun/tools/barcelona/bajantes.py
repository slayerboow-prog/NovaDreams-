"""Un camino a cada azotea: bajantes de fundición con abrazaderas cada 1,6 m, a las que se agarra el atleta. Uno por edificio, en la columna de fachada más despejada
(primero la que da a la calle); si el edificio no asoma a la calle, desde la azotea vecina más baja. Añadido para jugar (capa parkour), no es dato real.
uso: bajantes.py carpeta_de_la_zona calles.pkl terreno.npz huellas.json"""
import sys,json,gzip,math,glob,os,pickle,collections,numpy as np,shapely
from shapely.geometry import Point,LineString,Polygon
from shapely import STRtree
A,PK,TE,HU=sys.argv[1:5]; K=pickle.load(open(PK,'rb')); CZ=K['cz']; shapely.prepare(CZ); T=np.load(TE); H=T['h']; x0,z0,lad=(float(T[k]) for k in('x0','z0','lad')); PASO=1.85
def suelo(x,z):
    u=min(max((x-x0)/lad*H.shape[1]-.5,0),H.shape[1]-1.001); v=min(max((z-z0)/lad*H.shape[0]-.5,0),H.shape[0]-1.001); i,j=int(u),int(v); a,b=u-i,v-j
    return float(H[j,i]*(1-a)*(1-b)+H[j,i+1]*a*(1-b)+H[j+1,i]*(1-a)*b+H[j+1,i+1]*a*b)
D={os.path.basename(f):json.load(open(f)) for f in glob.glob(A+'/s_*_*.json')}; est=collections.Counter()
for d in D.values():
    if 'bajante' in d['piezas']: d['piezas'].pop('bajante'); d['cajas']=[c for c in d['cajas'] if not(c[0]=='parkour' and c[4]==.56 and c[5]==.07 and c[6]<.4)]
man=json.loads(gzip.open(A+'/distrito.json.gz').read()); cont=Polygon([(p[0],p[1]) for p in man['contorno']]).buffer(-1.5); shapely.prepare(cont)
h=json.load(open(HU)); PO=[];AL=[]
for t,an in h:
    try: p=Polygon(an[0],an[1:]) if isinstance(an[0][0],list) else Polygon(an)
    except Exception: continue
    PO.append(p.buffer(0)); AL.append(float(t))
tp=STRtree(PO); so=[];sy=[];ref=[]
for d in D.values():
    for c in d['cajas']:
        if c[0]=='interior' or min(c[4],c[6])<.05 and c[5]<.05: continue
        u=np.array([math.cos(c[7]),-math.sin(c[7])]); w=np.array([-u[1],u[0]]); m=np.array([c[1],c[3]]); so.append(Polygon([m+u*a*c[4]/2+w*b*c[6]/2 for a,b in((-1,-1),(1,-1),(1,1),(-1,1))])); sy.append((c[2]-c[5]/2,c[2]+c[5]/2)); ref.append(c if c[5]<=.62 and c[6]<=.62 and c[4]>=.9 and c[0]!='parkour' else None)      # cornisas: se pasan por encima
    for c in d['convexos']: q=np.array(c[1:]).reshape(-1,3); so.append(shapely.MultiPoint(q[:,[0,2]]).convex_hull); sy.append((q[:,1].min(),q[:,1].max())); ref.append(None)
for d in D.values():
    for r in d['rompibles']: so.append(Point(r[0],r[2]).buffer(max(r[3],.4)/2+.05)); sy.append((r[1],r[1]+max(r[4],1.2))); ref.append(None)
ts=STRtree(so); sy=np.array(sy)
def techo(q,yo):      # la azotea más alta que hay en q (sin contar el propio edificio)
    r=[AL[k] for k in tp.query(Point(q),predicate='intersects') if k!=yo]; return max(r) if r else None
def tapa(q,n,u,d0,d1,an,y0,y1):
    g=Polygon([q+u*a+n*b for a,b in((-an,d0),(an,d0),(an,d1),(-an,d1))]); k=ts.query(g,predicate='intersects'); return sum(max(0,min(sy[i][1],y1)-max(sy[i][0],y0))+.4 for i in k if ref[i] is None and sy[i][1]>y0 and sy[i][0]<y1)
def estorba(q,n,u,base,top):
    """Lo que tapa el camino: delante de la columna, al pie para arrimarse y arriba para poner los pies en la azotea."""
    return tapa(q,n,u,.06,.30,.40,base+.4,top-.3)*.5+tapa(q,n,u,.32,.95,.45,base+.35,top-.25)+tapa(q,n,u,.12,1.45,.36,base+.33,base+2.3)*1.5+tapa(q,n,u,-1.25,-.42,.36,top+1.15,top+2.7)*1.5

def pisa(q,n,base):
    """Lo macizo que ocupa el sitio donde habría que ponerse (zócalos, terrazas, cuerpos salientes): se sale de ahí arriba, no de abajo."""
    for _ in range(3):
        k=[sy[i][1] for i in ts.query(Point(q+n*.55),predicate='intersects') if sy[i][0]<base+.9 and sy[i][1]>base+.5 and ref[i] is None]
        if not k: return base
        base=max(k)
    return base
def reparte(a,b,suelo_):
    """Apoyos entre a y b con pasos cortos (0,45-0,78 m, colgado) o largos (1,85-2,5 m, de pie); el primero desde el suelo, de 1,4 a 2,4 m."""
    G=b-a
    if G<=(2.45 if suelo_ else .85): return []      # desde una repisa estrecha se sigue colgado: no se alcanzan 2,5 m
    for m in range(0 if suelo_ else 1,6):      # desde una repisa, el primer paso siempre es corto
        for k in range(0,40):
            if suelo_: lo,hi=1.4+m*.45+k*1.85,2.4+m*.78+k*2.1
            else: lo,hi=m*.45+k*1.85,m*.78+k*2.1
            if k+m>0 and lo<=G<=hi:
                f=(G-lo)/max(hi-lo,1e-6); pa=([1.4+f] if suelo_ else [])+[.45+.33*f]*m+[1.85+.25*f]*k; r=[];y=a
                for q_ in pa[:-1]: y+=q_; r.append(y)
                return r
    return [a+G/2]
rut=[]; cort={}; quita=set(); casa=lambda b:['s_%d_%d.json'%(math.floor(b[1]/64)+i_,math.floor(b[3]/64)+j_) for i_ in(0,-1,1) for j_ in(0,-1,1)]
for i,(p,top) in enumerate(zip(PO,AL)):
    if p.is_empty or p.area<12 or not cont.contains(p.representative_point()): continue
    est['edificios']+=1; mejor=None
    for g in getattr(p,'geoms',[p]):
        for a,b in zip(g.exterior.coords[:-1],g.exterior.coords[1:]):
            a,b=np.array(a),np.array(b); L=math.dist(a,b)
            if L<1.1: continue
            u=(b-a)/L; n=np.array([u[1],-u[0]]); n=-n if p.contains(Point((a+b)/2+n*.15)) else n
            for s in np.arange(.5,L-.45,.55) if L>1.6 else [L/2]:
                q=a+u*s; f=q+n*.7
                if not cont.contains(Point(f)): continue
                t=techo(f,i)
                if t is None: base=suelo(*f); calle=1
                elif t<top-1.2: base=t; calle=0
                else: continue
                if CZ.contains(Point(q+n*.4)): continue
                if calle==0:
                    base=pisa(q,n,base)
                    if base>top-1.2: continue
                e=estorba(q,n,u,base,top); c=e*14+(0 if calle else 6)+min(CZ.distance(Point(f)),25)*.12*calle+max(0,1.3-min(s,L-s))*1.6
                if mejor is None or c<mejor[0]: mejor=(c,q,n,u,base,calle,e)
    if mejor is None: est['sin pared libre (azotea a ras de la vecina)']+=1; continue
    c,q,n,u,base,calle,e=mejor; est['desde la calle' if calle else 'desde la azotea de al lado']+=1; est['con algo delante']+=e>0; alto=top-base
    yaw=math.atan2(n[0],n[1]); cor=None; nive=[]; g=Polygon([q+u*a+n*b for a,b in((-.5,-.05),(.5,-.05),(.5,.8),(-.5,.8))])
    for w_ in ts.query(g,predicate='intersects'):      # en la columna, las molduras quedan casi a ras para el choque (se trepa por delante sin enganchar la cabeza); a los lados y a la vista siguen enteras
        b=ref[w_]
        if b is None or not(base+1.0<b[2]<top+.4): continue
        bu=np.array([math.cos(b[7]),-math.sin(b[7])]); 
        if abs(bu@u)<.95: continue
        cb=np.array([b[1],b[3]]); co=(cb+bu*((q-cb)@bu)-q)@n      # lo que vuela justo en la columna, aunque la cornisa no sea paralela
        sale=co+b[6]/2
        if sale<=.09 or id(b) in cort and any(abs((q-p_)@bu)<1.2 for p_ in cort[id(b)]): continue
        cort.setdefault(id(b),[]).append(q)
        t=(q-cb)@bu; L=b[4]; de=co-b[6]/2; nm=next((k_ for k_ in casa(b) if k_ in D and any(x_ is b for x_ in D[k_]['cajas'])),None)
        if nm is None or abs(t)>L/2+.5: continue
        for a0,a1 in((-L/2,min(t-.55,L/2)),(max(t+.55,-L/2),L/2)):
            if a1-a0>.12: m_=cb+bu*(a0+a1)/2; D[nm]['cajas'].append([b[0],round(float(m_[0]),3),b[2],round(float(m_[1]),3),round(float(a1-a0),3),b[5],b[6],b[7]])
        a0,a1=max(t-.55,-L/2),min(t+.55,L/2); m_=cb+bu*(a0+a1)/2; m_=m_+n*((de+.07)/2-co); quita.add(id(b))
        if a1-a0>.1 and .07-de>.04: D[nm]['cajas'].append([b[0],round(float(m_[0]),3),b[2],round(float(m_[1]),3),round(float(a1-a0),3),b[5],round(float(.07-de),3),b[7]])
        est['cornisas recortadas']+=1
    # alturas de los apoyos: las cornisas que ya hay sirven, y entre ellas se ponen abrazaderas a pasos que el atleta alcanza
    N=[]
    for y in sorted(nive):
        if base+1.3<y<top-.6:
            if N and y-N[-1]<.75: N[-1]=y
            else: N.append(y)
    fin=top if cor else top-.10; ys=[] if cor else [fin]; a=base; suelo_=True
    if fin-base<1.3: ys=[]
    else:
        for b_ in N+[fin]:
            ys+=reparte(a,b_,suelo_); a=b_; suelo_=False
    pe=[sy[k][1] for k in ts.query(Polygon([q+u*a+n*b for a,b in((-.2,-.3),(.2,-.3),(.2,-.04),(-.2,-.04))]),predicate='intersects') if sy[k][0]<top+.35 and top+.5<sy[k][1]<top+1.5]      # el peto de la azotea también hay que pasarlo
    if pe: ys+=([] if cor else [fin])+reparte(fin,max(pe),False)
    ys=sorted({round(y,3) for y in ys if y>base+.7}); PT=[(q,y) for y in ys]; q0_=q
    if e>.6:      # terrazas corridas delante: el tubo sube por fuera de ellas hasta la última y de ahí se sigue por la pared
        col=Polygon([q+u*a+n*b for a,b in((-.3,.2),(.3,.2),(.3,2.0),(-.3,2.0))]); ob=[k for k in ts.query(col,predicate='intersects') if sy[k][0]>base+1.9 and sy[k][1]<top-.2 and sy[k][1]-sy[k][0]<1.4]
        if ob:
            vu=lambda k: max((np.array(v)-q)@n for v in (so[k].intersection(col).exterior.coords if so[k].intersection(col).geom_type=='Polygon' else [q]))
            D_=max(vu(k) for k in ob); q2=q+n*(D_+.01); ult=max(sy[k][1] for k in ob); los=max([sy[k][1] for k in ob if min((np.array(v)-q)@n for v in so[k].exterior.coords)<.25 and sy[k][1]-sy[k][0]<.35] or [ult-.95])
            if .35<D_<1.95 and cont.contains(Point(q2+n*.7)) and not CZ.contains(Point(q2+n*.45)) and tapa(q2,n,u,.06,.95,.42,base+.35,ult+1.6)<.05:
                PT=[(q2,round(y,3)) for y in reparte(base,ult,True)+[ult-.06]]+[(q,round(y,3)) for y in (reparte(los,top-.1,True)+[top-.1] if top-los>1.4 else [])]; q0_=q2; est['por fuera de las terrazas']+=1
    rut.append([round(float(v),2) for v in(q0_[0],base,q0_[1],top,n[0],n[1])]+[calle])
    for q,y in PT:
        sa=0.0      # la pared puede salir unos centímetros a esa altura: la abrazadera va por delante
        for k in ts.query(Polygon([q+u*a+n*b for a,b in((-.3,.02),(.3,.02),(.3,.33),(-.3,.33))]),predicate='intersects'):
            if sy[k][0]-.05<y<sy[k][1]+.02:
                t_=max((np.array(v)-q)@n for v in so[k].intersection(Polygon([q+u*a+n*b for a,b in((-.3,-.1),(.3,-.1),(.3,.5),(-.3,.5))])).exterior.coords) if so[k].geom_type=='Polygon' else 0
                if t_<.34: sa=max(sa,t_)
        fo_=.185+min(sa,.2); c_=q+n*fo_/2; nm='s_%d_%d.json'%(math.floor(c_[0]/64),math.floor(c_[1]/64))
        if nm not in D: continue
        D[nm]['piezas'].setdefault('bajante',[]).append([round(float(v),3) for v in(q[0]+n[0]*(fo_-.165),y,q[1]+n[1]*(fo_-.165),yaw,1,1,1,1)]); D[nm]['cajas'].append(['parkour']+[round(float(v),3) for v in(c_[0],y-.035,c_[1],.56,.07,fo_,yaw)]); est['abrazaderas']+=1
for d in D.values(): d['cajas']=[c for c in d['cajas'] if id(c) not in quita]
for n_,d in D.items(): json.dump(d,open(A+'/'+n_,'w'),separators=(',',':'))
man['subidas']=rut; man['estimado'].update({'mobiliario: bajante':est['abrazaderas'],**{'bajantes: '+k:v for k,v in est.items()}}); tx=json.dumps(man,ensure_ascii=False,separators=(',',':'),default=int).encode(); gzip.open(A+'/distrito.json.gz','wb').write(tx)
if os.path.exists(A+'/distrito.json'): open(A+'/distrito.json','wb').write(tx)
print(dict(est))
