# SASTRE: patrones, cortes limpios, ribetes y caída de tela. Lo usan todas las prendas de Nyra.
import bpy,numpy as np,sys,math,json,os
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage as nd
from scipy.spatial import cKDTree
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; rg=np.random.default_rng(5)
Z=np.load('ny/cuerpo2.npz'); HU=json.load(open('ny/huesos2.json'))['huesos']; HN=list(HU); V,F,W=Z['v'].astype(float),Z['f'],Z['w']
def peso(ns): return W[:,[HN.index(n) for n in ns]].sum(1)
BR=[n for n in HN if n.split('_')[0] in('upperarm','lowerarm','hand','index','middle','ring','pinky','thumb')]; brazo=peso(BR); MANO=peso([n for n in BR if n.split('_')[0] not in('upperarm','lowerarm')])
B_=nd.gaussian_filter(rg.random((48,48,48)),.9,mode='wrap'); B_=(B_-B_.mean())/B_.std()
def rui(p,e,o=3): return sum(.5**k*nd.map_coordinates(B_,np.moveaxis((np.asarray(p)+k*7.1)/(e*.5**k)*2,-1,0),order=1,mode='grid-wrap') for k in range(o))
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def tri(f): f=np.asarray(f); return f if f.shape[1]==3 else np.concatenate([f[:,[0,1,2]],f[:,[0,2,3]]])
def nor(v,f):
    a,b,c=v[f[:,0]],v[f[:,1]],v[f[:,2]]; n=np.cross(b-a,c-a); o=np.zeros_like(v); [np.add.at(o,f[:,k],n) for k in range(3)]; return o/np.maximum(np.linalg.norm(o,axis=1),1e-12)[:,None]
def bvh(v,f): return BVHTree.FromPolygons(np.asarray(v,float).tolist(),np.asarray(f).tolist())
def obj(n,v,f):
    me=bpy.data.meshes.new(n); me.from_pydata(np.asarray(v,float).tolist(),[],np.asarray(f).tolist()); me.update(); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); return o
def verts(o): a=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',a); return a.reshape(-1,3)
def mod(o,t,**k): bpy.context.view_layer.objects.active=o; m=o.modifiers.new('m',t); [setattr(m,a,b) for a,b in k.items()]; bpy.ops.object.modifier_apply(modifier='m')
def trozo(mk,niv=2,suave=0):            # un trozo de la piel como patrón, fino
    ok=mk[F].all(1); u=np.unique(F[ok]); i=np.full(len(V),-1); i[u]=np.arange(len(u)); o=obj('t',V[u],i[F[ok]]); w=o.data.attributes.new('br','FLOAT','POINT'); w.data.foreach_set('value',brazo[u].astype('f4')); w=o.data.attributes.new('ma','FLOAT','POINT'); w.data.foreach_set('value',MANO[u].astype('f4'))
    if suave: mod(o,'SMOOTH',factor=.5,iterations=suave)
    mod(o,'SUBSURF',levels=niv,render_levels=niv); v=verts(o); f=np.array([p.vertices[:] for p in o.data.polygons]); X=[]
    for n in ('br','ma'): a=np.empty(len(v),'f4'); o.data.attributes[n].data.foreach_get('value',a); X.append(a)
    bpy.data.objects.remove(o,do_unlink=True); return v,tri(f),np.stack(X,1)
def corta(v,f,c,X=None):                # se queda con c>0 y corta los triángulos por la línea exacta
    Y=np.c_[v,X] if X is not None else v; s=c>0; n=s[f].sum(1); q=[f[n==3]]; E=[]
    for k in (1,2):
        g=f[n==k]; m=s[g] if k==1 else ~s[g]; r=m.argmax(1); g=np.stack([g[np.arange(len(g)),(r+j)%3] for j in range(3)],1); E.append(g)
    a,b=E; par=np.concatenate([a[:,[0,1]],a[:,[0,2]],b[:,[0,1]],b[:,[0,2]]]) if len(a)+len(b) else np.zeros((0,2),int); so=np.sort(par,1); un,iv=np.unique(so,axis=0,return_inverse=True); iv=iv.ravel()+len(v)
    if len(un): t=(c[un[:,0]]/(c[un[:,0]]-c[un[:,1]]))[:,None]; Y=np.concatenate([Y,Y[un[:,0]]*(1-t)+Y[un[:,1]]*t])
    na,nb=len(a),len(b); q+= [np.stack([a[:,0],iv[:na],iv[na:2*na]],1),np.stack([iv[2*na:2*na+nb],b[:,1],b[:,2]],1),np.stack([iv[2*na:2*na+nb],b[:,2],iv[2*na+nb:]],1)]
    f=np.concatenate(q); u=np.unique(f); i=np.full(len(Y),-1); i[u]=np.arange(len(u)); Y=Y[u]; return Y[:,:3],i[f],(Y[:,3:] if X is not None else None)
def orilla(f):
    e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); k,ix,c=np.unique(np.sort(e,1),axis=0,return_index=True,return_counts=True); return e[ix[c==1]]
def borde(v,f,vale=None):               # metros hasta la orilla; `vale` descarta orillas que no se ven
    e=orilla(f); 
    if vale is not None: e=e[vale[e].all(1)]
    if not len(e): return np.full(len(v),.3)
    return cKDTree(np.concatenate([v[e[:,0]]*(1-t)+v[e[:,1]]*t for t in np.linspace(0,1,6)])).query(v)[0]
def fuera(v,f):                          # orienta la tela hacia fuera del cuerpo
    n=nor(v,f); k=rg.choice(len(v),min(400,len(v)),False); t=0
    for i in k: h=BA.find_nearest(Vector(v[i])); t+=np.sign((v[i]-np.array(h[0]))@n[i])
    return f if t>0 else f[:,::-1]
def rejilla(P,k=3,cer=False):            # malla fina desde una rejilla (filas, columnas, 3)
    if cer: P=np.concatenate([P[:,-4:],P,P[:,:5]],1)
    a,b=P.shape[:2]; y=np.linspace(0,a-1,(a-1)*k+1); x=np.linspace(0,b-1,(b-1)*k+1) if not cer else np.linspace(4,b-5,(b-9)*k+1); g=np.meshgrid(y,x,indexing='ij'); Q=np.stack([nd.map_coordinates(P[...,c],g,order=3,mode='nearest') for c in range(3)],-1); na,nb=Q.shape[:2]; i=np.arange(na*nb).reshape(na,nb)
    U=np.stack([g[0]/(a-1),(g[1]-(4 if cer else 0))/((b-9) if cer else (b-1))],-1)
    if cer: i[:,-1]=i[:,0]
    f=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); v=Q.reshape(-1,3); f=tri(f); u=np.unique(f); m=np.full(len(v),-1); m[u]=np.arange(len(u)); return v[u],m[f],U.reshape(-1,2)[u]
def cae(P,fijo,tope,fot=50,masa=.3,ten=15,dob=.6,aire=1.5,auto=False,dist=.006,cer=False,encoge=0.):
    a,b=P.shape[:2]; i=np.arange(a*b).reshape(a,b); j=np.roll(i,-1,1); q=(np.stack([i[:-1],j[:-1],j[1:],i[1:]],-1) if cer else np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1)).reshape(-1,4); o=obj('tela',P.reshape(-1,3),q); cols=[]
    for k,(tv,tf,gr) in enumerate(tope): c=obj(f'tope{k}',tv,tf); (len(tf)>5000) and mod(c,'DECIMATE',ratio=5000/len(tf)); c.modifiers.new('c','COLLISION'); c.collision.thickness_outer=gr; c.collision.cloth_friction=14.; cols.append(c)
    g=o.vertex_groups.new(name='fijo'); [g.add([int(n)],float(w),'REPLACE') for n,w in enumerate(fijo.ravel()) if w>0]
    m=o.modifiers.new('tela','CLOTH'); s=m.settings; s.quality=6; s.mass=masa; s.tension_stiffness=s.compression_stiffness=ten; s.shear_stiffness=ten*.5; s.bending_stiffness=dob; s.air_damping=aire; s.vertex_group_mass='fijo'; s.shrink_min=encoge; cs=m.collision_settings; cs.distance_min=dist; cs.collision_quality=3; cs.use_self_collision=auto; cs.self_distance_min=.006; m.point_cache.frame_end=fot
    for k in range(1,fot+1): sc.frame_set(k)
    d=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); p=np.empty(a*b*3); d.data.vertices.foreach_get('co',p); [bpy.data.objects.remove(x,do_unlink=True) for x in cols+[o]]; sc.frame_set(1); return p.reshape(a,b,3)
def pliegue(u,v,k,sem=0.,afila=2.2):      # lomos redondos y valles estrechos, como la tela de verdad. Devuelve 0..1
    w=u*k+.9*np.sin(v*2.1+sem)+.5*np.sin(v*5.3+u*k*.37+sem*2); return 1-np.abs(np.sin(w*np.pi))**(1/afila)*-1-1 if False else np.abs(np.sin(w*np.pi))**(1/afila)
BA=bvh(V,tri(F)); BT=bvh(V,tri(F[(brazo[F]<.35).all(1)]))
ejey=lambda z: np.interp(z,[0,.5,.95,1.1,1.3,1.5],[-.02,-.02,-.025,-.03,-.02,0.])
def radio(a,z,t=None,si=.10):
    o=Vector((0,float(ejey(z)),z)); d=Vector((math.sin(a),-math.cos(a),0)); m=0.
    for b in (t or [BT]):
        h=b.ray_cast(o+d*1.,-d,1.); m=max(m,Vector((h[0].x,h[0].y-o.y,0)).length if h[0] else 0.)
    return m or si
def polar(a,r,z): return np.stack([np.sin(a)*r,ejey(z)-np.cos(a)*r,z+0*a],-1)
ang=lambda v: np.arctan2(v[:,0],-(v[:,1]-ejey(v[:,2])))
SAL={}
def mete(n,mat,v,f,g=.004,b=None,rib=None,alza=None,baja=True,orienta=True,X=None):
    """Guarda la prenda: pieza fina (con canto redondeado y ribete en relieve) y pieza ligera de una capa. rib=(ancho, material, alto)"""
    if orienta: f=fuera(v,f)
    b=borde(v,f) if b is None else b; n_=nor(v,f); h=g*np.sqrt(np.clip(1-(1-np.clip(b/.0035,0,1))**2,0,1))+(alza if alza is not None else 0.); A=v+n_*h[:,None]; e=orilla(f); k=len(v); u=np.unique(e); m=np.full(k,-1); m[u]=np.arange(len(u)); C=v[u]-n_[u]*.001; w=np.concatenate([np.stack([e[:,1],e[:,0],m[e[:,0]]+k],1),np.stack([e[:,1],m[e[:,0]]+k,m[e[:,1]]+k],1)])
    SAL[f'{n}|{mat}|v']=np.concatenate([A,C]).astype('f4'); SAL[f'{n}|{mat}|f']=np.concatenate([f,w]).astype('i4'); SAL[f'{n}|{mat}|b']=np.concatenate([b,b[u]*0]).astype('f4')
    if rib:
        an,mr,al=rib; rv,rf,rx=corta(A,f,an-b,np.c_[b,n_]); rb=rx[:,0]; t=np.minimum(rb,an-rb); R=rv+rx[:,1:]*(al*np.sqrt(np.clip(1-(1-np.clip(t/.003,0,1))**2,0,1))+.0002)[:,None]; SAL[f'{n}_rib|{mr}|v']=R.astype('f4'); SAL[f'{n}_rib|{mr}|f']=rf.astype('i4'); SAL[f'{n}_rib|{mr}|b']=t.astype('f4')
    if baja: SAL[f'lig|{n}|v']=(v+n_*(g+(alza*.5 if alza is not None else 0.)).reshape(-1,1) if alza is not None else v+n_*g).astype('f4'); SAL[f'lig|{n}|f']=f.astype('i4')
    print(n,len(f),flush=True)
def guarda(parte): np.savez(f'ny/r_{parte}.npz',**SAL); print('GUARDA',parte,sum(len(x) for k,x in SAL.items() if k.endswith('f')))
def capas(*ps):                          # las prendas ya hechas, como tope o como cuerpo sobre el que medir
    L=[]
    for p,ns in ps:
        R=np.load(f'ny/r_{p}.npz'); L+=[(R[f'lig|{n}|v'],R[f'lig|{n}|f']) for n in ns]
    return L
