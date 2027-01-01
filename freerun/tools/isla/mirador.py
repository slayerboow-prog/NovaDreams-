# El mirador: la cornisa desde la que se ve la isla entera. Se modela aquí, se ilumina con el mismo cielo y el mismo sol que el
# paisaje y se hornea: en el juego llega con la luz puesta.  x derecha · y hacia el Templo · z arriba · el ojo del paisaje en (0,0,2.6)
import bpy,numpy as np,sys,math,os,json,time
from mathutils import Vector,Matrix
from scipy import ndimage as nd
A=dict(x.split('=') for x in sys.argv[1:]); OUT=A.get('out','mirador'); TAM=int(A.get('tam',2048)); SP=int(A.get('sp',24)); t0=time.time()
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; rg=np.random.default_rng(7)
B_=nd.gaussian_filter(rg.random((64,64,64)).astype('f4'),.8,mode='wrap'); B_=(B_-B_.mean())/B_.std()
def rui(p,e,o=4,r=.5):
    s=0.;a=1.
    for k in range(o): s=s+a*nd.map_coordinates(B_,np.moveaxis((p+k*17.3)/e*2.,-1,0),order=1,mode='grid-wrap'); a*=r; e/=2.03
    return s
def obj(n,v,f):
    m=bpy.data.meshes.new(n); m.from_pydata(np.asarray(v).tolist(),[],[list(map(int,q)) for q in f]); m.update(); o=bpy.data.objects.new(n,m); sc.collection.objects.link(o); return o
def verts(o): a=np.zeros(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',a); return a.reshape(-1,3)
def pon(o,v): o.data.vertices.foreach_set('co',v.astype('f4').ravel()); o.data.update()
def mod(o,t,**k):
    bpy.context.view_layer.objects.active=o; m=o.modifiers.new('m',t); [setattr(m,a,b) for a,b in k.items()]; bpy.ops.object.modifier_apply(modifier='m')
def une(obs,n):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[0]; bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name=n; return o
# ------------------------------------------------ roca: peñas que se funden, se rompen y se alisan por arriba
# el camino se dibuja hacia la derecha (x > 8.6) y luego se gira entero: sale de la punta de la cornisa hacia el Templo
GA=math.radians(76); GC,GS=math.cos(GA),math.sin(GA); ORI=np.array([8.2,2.5]); DES=np.array([1.9,9.7]); DZ=-2.
def gira(v):
    v=np.array(v,float); k=v[...,0]>8.6; d=v[...,:2]-ORI; n=np.stack([d[...,0]*GC-d[...,1]*GS+DES[0],d[...,0]*GS+d[...,1]*GC+DES[1]],-1); v[...,:2]=np.where(k[...,None],n,v[...,:2])
    if v.shape[-1]>2: v[...,2]=v[...,2]+np.where(k,DZ,0.)
    return v
# [cx,cy,rx,ry,cima,hondo,abre]  abre: cuánto se ensancha hacia abajo
PENAS=[(0,-2.5,8.,7.2,0.,20,1.35),(1.3,4.6,2.9,3.2,.42,16,1.7),(.9,2.2,5.2,4.2,.05,18,1.4),(-8,0,4.5,7,.15,20,1.3),(-3,-15,17,5.6,8.5,30,1.05),(-13,-6,6,7,5.5,28,1.1),(8.5,-14,7,6,5.,26,1.1),(-12.5,5,2.6,3.2,2.4,20,1.2),
 (10.5,2.5,2.1,1.9,.35,22,1.4),(15.1,4.3,1.9,1.9,.85,22,1.5),(19.3,5.5,1.9,1.9,1.35,22,1.4),(24.,6.4,2.1,2.,-.4,20,1.5),(34.6,6.2,2.2,2.1,-.4,20,1.5),(44,3.4,7.,6.,1.2,22,1.3),(53.5,-3.5,6,7,3.6,28,1.1),(44,-7,7,3.5,1.9,26,1.1)]
def pena(c):
    cx,cy,rx,ry,top,ho,ab=c; n=40; a=np.linspace(0,2*np.pi,n,endpoint=False); rs=1+.16*rui(np.stack([np.cos(a)*1.5+cx,np.sin(a)*1.5+cy,0*a],1),2.4,3)
    V=[];F=[]; niv=[(0.,.0),(0.,.6),(.0,.90),(.10,1.0),(.45,1.06),(.75,1.0+.5*(ab-1)),(1.,ab)]
    for (d,k) in niv: V.append(np.stack([cx+np.cos(a)*rx*rs*max(k,.02),cy+np.sin(a)*ry*rs*max(k,.02),np.full(n,top-d*ho)],1))
    i=np.arange(n); j=(i+1)%n
    for l in range(len(niv)-1): F+=np.stack([i+l*n,i+(l+1)*n,j+(l+1)*n,j+l*n],1).tolist()
    F.append((i[::-1]+(len(niv)-1)*n).tolist()); F.append(i.tolist()); V=np.concatenate(V); G_=gira(np.array([[cx,cy,0.]])); k=cx>8.6; d=V[:,:2]-ORI; V=np.c_[d[:,0]*GC-d[:,1]*GS+DES[0],d[:,0]*GS+d[:,1]*GC+DES[1],V[:,2]+DZ] if k else V; return obj('p',V,F)
R=une([pena(c) for c in PENAS],'roca'); mod(R,'REMESH',mode='VOXEL',voxel_size=float(A.get('vox',.16)))
v=verts(R); nn=np.zeros(len(v)*3); R.data.vertices.foreach_get('normal',nn); nn=nn.reshape(-1,3)
top=np.full(len(v),-99.)
for cx,cy,rx,ry,t,ho,ab in PENAS:
    if cx>8.6: d=v[:,:2]-DES; lx,ly,t=d[:,0]*GC+d[:,1]*GS+ORI[0],-d[:,0]*GS+d[:,1]*GC+ORI[1],t+DZ
    else: lx,ly=v[:,0],v[:,1]
    top=np.where(np.hypot((lx-cx)/rx,(ly-cy)/ry)<1.12,np.maximum(top,t),top)
piso=np.clip((v[:,2]-top+.9)/.7,0,1)*np.clip(nn[:,2]*1.6,0,1); est=rui(v*np.array([.25,.25,1.6]),3.2,3); gr=rui(v,5.,4); fi=rui(v,1.1,4); gri=np.abs(rui(v*np.array([1,1,.45]),3.6,3))
d=(1-piso)*(gr*.30+est*.34+fi*.12-np.exp(-(gri/.16)**2)*.38)+piso*(fi*.030+gr*.030); v=v+nn*d[:,None]; v=v[:] ; pon(R,v)
mod(R,'DECIMATE',ratio=min(1.,float(A.get('caras',78000))/max(len(R.data.polygons)*2,1))); print('roca',len(R.data.polygons),time.time()-t0)
from mathutils.bvhtree import BVHTree
BV=BVHTree.FromObject(R,bpy.context.evaluated_depsgraph_get())
def suelo(x,y,d=0.): X,Y=gira(np.array([[x,y]]))[0]; h=BV.ray_cast(Vector((X,Y,20)),Vector((0,0,-1))); return h[0].z-(DZ if x>8.6 else 0.) if h[0] else d
# ------------------------------------------------ piedra labrada, bloque a bloque
BL=[]; CAJAS=[]
def blo(c,t,g=0.,choca=False,inc=(0,0),tap=1.,mella=.05):
    x,y,z=np.array(t)/2; p=np.array([[-x,-y,-z],[x,-y,-z],[x,y,-z],[-x,y,-z],[-x*tap,-y*tap,z],[x*tap,-y*tap,z],[x*tap,y*tap,z],[-x*tap,y*tap,z]])+rg.normal(0,mella*.35,(8,3))*min(1,min(t)*1.5)
    M=Matrix.Rotation(g,3,'Z')@Matrix.Rotation(inc[0],3,'X')@Matrix.Rotation(inc[1],3,'Y'); q=p@np.array(M).T+np.array(c); BL.append(q)
    if choca: CAJAS.append([*map(float,c),*map(float,t),float(g)])
def tambor(c,r,h,n=12,g=0.):
    a=np.arange(n)*2*np.pi/n+g; o=rg.normal(0,.02,2); TB.append((np.stack([np.cos(a)*r+c[0]+o[0],np.sin(a)*r+c[1]+o[1]],1),c[2],h,r))
TB=[]
def columna(x,y,z,r,h,cap=True,choca=True):
    blo((x,y,z+.16),(r*2.9,r*2.9,.36)); blo((x,y,z+.42),(r*2.5,r*2.5,.2)); q=z+.5
    while q<z+h-.02: hh=min(rg.uniform(.7,1.05),z+h-q); tambor((x,y,q),r*(1-.10*(q-z)/h),hh-.015,14,rg.uniform(0,.4)); q+=hh
    if cap: blo((x,y,q+.13),(r*2.5,r*2.5,.28)); blo((x,y,q+.38),(r*3.1,r*3.1,.24))
    if choca: CAJAS.append([x,y,z+h/2,r*1.9,r*1.9,h,0.])
    return q+(.5 if cap else 0)
def muro(a,b,z,h,g=.8,roto=.0,hil=.52,choca=True):
    a=np.array(a,float); b=np.array(b,float); L=np.hypot(*(b-a)); an=math.atan2(*(b-a)[::-1]); u=(b-a)/L; f=0
    while f*hil<h:
        x=-.5*(f%2)*.9
        while x<L:
            w=rg.uniform(.75,1.25); x0=max(x,0); x1=min(x+w,L); x+=w
            lim=h*(1-roto*(.5+.5*rui(np.array([[x0*.6+a[0],a[1],3.]]),2.,2)[0]))
            if x1-x0<.15 or f*hil>lim: continue
            m=a+u*(x0+x1)/2; blo((m[0]+rg.normal(0,.012),m[1]+rg.normal(0,.012),z+f*hil+hil/2),(x1-x0-.02,g*rg.uniform(.94,1.05),hil-.015),an)
        f+=1
    if choca: m=(a+b)/2; CAJAS.append([m[0],m[1],z+h*(1-roto*.5)/2,L,g,h*(1-roto*.5),an])
def arco(c,r,g,an,n=13,e=.75,a0=0.,a1=math.pi):
    for i in range(n):
        a=a0+(a1-a0)*(i+.5)/n; w=(a1-a0)/n*(r+e/2)-.02; u=np.array([math.cos(an),math.sin(an)]); k=math.cos(a)*(r+e/2); M=(c[0]+u[0]*k,c[1]+u[1]*k,c[2]+math.sin(a)*(r+e/2)); blo(M,(e*(1.18 if i==n//2 else 1.),g,w),an,False,(0,-a),1.,.03)
# la puerta rota de la izquierda: dos pilares, arco, cornisa y un muro que sigue hacia atrás
z=suelo(-6.2,3.4)-.1
for (x,y) in ((-5.6,4.1),(-9.6,2.9)):
    zz=suelo(x,y)-.25
    for k in range(5): blo((x,y,zz+.35+k*.86),(1.35-.03*k,1.35-.03*k,.84),.29+rg.normal(0,.02),False)
    CAJAS.append([x,y,zz+2.2,1.35,1.35,4.4,.29]); blo((x,y,zz+4.5),(1.75,1.75,.34),.29)
arco((-7.6,3.5,z+4.55),1.35,1.1,.29,11,.72)
for i in range(7): blo((-10.3+i*.98,2.7+i*.285,z+7.0+rg.normal(0,.02)),(.96,1.5,.72),.29); 
for i in range(7):
    if i in(4,): continue
    blo((-10.3+i*.98,2.7+i*.285,z+7.55),(.97,1.9,.38),.29)
for i,h in ((0,.9),(1,1.5),(2,.7),(5,.6)): blo((-10.2+i*.98,2.75+i*.285,z+7.74+h/2),(.9,1.2,h),.29+rg.normal(0,.06))
muro((-10.2,2.2),(-10.8,-6.5),suelo(-10.4,-2)-.4,5.6,1.,.55)
for (x,y,h,c) in ((-7.3,-1.4,5.6,True),(-7.9,-5.4,3.1,False),(6.6,-5.6,4.2,False),(6.9,-1.6,1.5,False)): columna(x,y,suelo(x,y)-.1,.46,h,c)
for i in range(5): blo((-8.4+i*.10,-4.9+i*.92,suelo(-7.3,-1.4)+6.35),(1.1,.9,.6),rg.normal(0,.03)) if i<4 else None
# por donde se llega: un portal de piedra en la pared del fondo
z=suelo(1.,-7.6)-.1
for s in (-1,1):
    for k in range(5): blo((1.2+s*1.95,-8.7,z+.4+k*.8),(1.1,1.5,.78),rg.normal(0,.015))
blo((1.2,-8.7,z+4.35),(5.6,1.6,.75)); blo((1.2,-8.7,z+4.95),(4.6,1.5,.45)); blo((1.2,-9.3,z+2.),(3.,.4,4.)); CAJAS.append([1.2,-8.9,z+2.5,5.,1.2,5.,0.])
for i in range(3): blo((1.2,-7.6+i*.42,z+.34-i*.13),(3.6,.5,.24),0.,False)
# losas del suelo, medio perdidas
for i in range(-4,5):
    for j in range(-6,6):
        x,y=.8+i*1.12+rg.normal(0,.05),-1.6+j*1.1+rg.normal(0,.05)
        if rg.random()<.45+.06*abs(i) or y>2.6: continue
        h=suelo(x,y,-9.); 
        if h>-.3 and h<.35: blo((x,y,h-.02),(1.06,1.04,.13),rg.normal(0,.05),False,tuple(rg.normal(0,.02,2)),.96)
# el acueducto roto
def tramo(x0,x1,y,zt):
    n=int((x1-x0)/1.0)
    for i in range(n):
        for s in (-1,0,1): blo((x0+(i+.5)*(x1-x0)/n,y+s*1.02,zt-.22+rg.normal(0,.012)),((x1-x0)/n-.02,1.0,.46),0.)
        for s in (-1,1):
            if rg.random()<.6: blo((x0+(i+.5)*(x1-x0)/n,y+s*1.45,zt+.16),((x1-x0)/n-.04,.34,.36),0.)
    CAJAS.append([(x0+x1)/2,y,zt-.5,x1-x0,3.1,1.,0.])
def pila(x,y,zt,zb,a=2.4):
    q=zt
    while q>zb: q-=.7; blo((x,y,q+.35),(a+rg.normal(0,.03),2.9,.68),rg.normal(0,.01))
    blo((x,y,zt-.1),(a+.5,3.3,.3))
pila(24.,6.2,.9,-9); pila(34.6,6.2,.9,-9); tramo(21.7,28.,6.2,1.55); tramo(31.3,37.,6.2,1.55)
arco((28.9,6.2,-1.9),3.3,2.8,0.,15,.8,1.95,math.pi); arco((29.7,6.2,-1.9),3.3,2.8,0.,15,.8,0.,1.15); arco((19.4,6.2,-1.9),3.1,2.8,0.,13,.8,0.,1.0)
# la otra orilla: la puerta a las Ruinas
z=suelo(45.5,2.)-.1
for s in (-1,1): columna(46.2,2.+s*2.3,z,.5,4.4)
for i in range(6): blo((46.2,-1.4+i*1.16,z+5.35),(1.3,1.12,.7),0.)
for i in range(6):
    if i!=1: blo((46.2,-1.4+i*1.16,z+5.9),(1.7,1.13,.36),0.)
muro((47.4,-.6),(47.4,-5.5),suelo(47,-3)-.4,4.4,1.,.5); muro((47.4,4.8),(47.2,8.6),suelo(46.5,6.5)-.5,3.6,1.,.6)
for (x,y,h) in ((40.5,-1.2,2.2),(41.,7.4,3.4)): columna(x,y,suelo(x,y)-.1,.42,h,False)
# sillares caídos
for (x,y,r,n) in ((-5.2,-2.5,2.6,13),(5.6,-3.6,1.8,8),(43,.2,3.2,12),(-4.5,5.2,1.,4),(12,2.6,.9,2),(24,6.2,.4,0)):
    for _ in range(n):
        a=rg.uniform(0,6.28); q=rg.random()**.6*r; X,Y=x+np.cos(a)*q,y+np.sin(a)*q; h=suelo(X,Y,-9)
        if h<-.5: continue
        t=rg.uniform(.28,.72,3)*np.array([1.35,1.,.75]); blo((X,Y,h+t[2]*.32),t,rg.uniform(0,3.1),False,tuple(rg.normal(0,.22,2)),.95)
def giro_de(q):                                            # una pieza gira entera, por donde tiene el centro
    q=np.array(q,float)
    if q[:,0].mean()<=8.6: return q
    d=q[:,:2]-ORI; return np.c_[d[:,0]*GC-d[:,1]*GS+DES[0],d[:,0]*GS+d[:,1]*GC+DES[1],q[:,2]+DZ]
for c in CAJAS:
    if c[0]>8.6: c[0],c[1],c[2]=map(float,gira(np.array([c[:3]]))[0]); c[6]+=GA
V=[];F=[];k=0
for q in BL: V.append(giro_de(q)); F+=[[a+k for a in f] for f in ([3,2,1,0],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7])]; k+=8
for (q,zz,h,r) in TB:
    n=len(q); V.append(giro_de(np.concatenate([np.c_[q,np.full(n,zz)],np.c_[q,np.full(n,zz+h)]]))); i=np.arange(n); F+=[[a+k,(a+1)%n+k,(a+1)%n+n+k,a+n+k] for a in i]; F.append((i[::-1]+k).tolist()); F.append((i+n+k).tolist()); k+=2*n
O=obj('obra',np.concatenate(V),F); mod(O,'BEVEL',width=.045,segments=1,limit_method='ANGLE'); print('obra',len(O.data.polygons),time.time()-t0)
# peñas escaneadas sueltas
def trae(f):
    ya=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.abspath(f)); n=[o for o in bpy.data.objects if o not in ya and o.type=='MESH']; bpy.ops.object.select_all(action='DESELECT')
    for o in n: o.select_set(True); bpy.context.view_layer.objects.active=o
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    for o in n: c=verts(o); c-=np.array([c[:,0].mean(),c[:,1].mean(),c[:,2].min()]); pon(o,c)
    return n
mus=trae('juego/musgo.glb'); SUE=[]
for (x,y,e,i) in ((-4.9,-.8,.62,0),(4.9,2.3,.50,1),(5.9,.6,.42,2),(-3.4,4.6,.8,2),(-5.,6.2,1.2,1),(5.9,-7.2,1.5,0),(-2.6,-8.,1.6,1),(40.2,5.,1.,0),(42,-3.,1.3,1),(5.4,-9.,1.1,2)):
    o=mus[i%len(mus)].copy(); o.data=o.data.copy(); sc.collection.objects.link(o); mod(o,'DECIMATE',ratio=min(1,1400/len(o.data.polygons)) ); o.scale=(e,)*3; o.rotation_euler=(0,0,rg.uniform(0,6)); o.location=gira(np.array([[x,y,suelo(x,y)-.18*e]]))[0]; SUE.append(o)
for o in mus: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in SUE]; bpy.context.view_layer.objects.active=SUE[0]; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
# ------------------------------------------------ materiales (los mismos que la isla, de cerca)
exec(open('nodos.py').read())
def piedra(nom,fot,fot2,e1,e2,tin,musgo,sat_):
    T=N(nom); g=T.n('ShaderNodeNewGeometry'); P=g.outputs['Position']; nz=T.n('ShaderNodeSeparateXYZ'); T.c(g.outputs['Normal'],nz.inputs[0]); nz=nz.outputs[2]
    gr=T.ruido(P,.35,8.,.65); fi=T.ruido(P,2.2,6.,.65); b=T.mix(T.rampa(gr,.42,.60),T.foto(P,fot,e1),T.foto(P,fot2,e2)); hs=T.n('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value=sat_; T.c(b,hs.inputs['Color']); b=T.mix(1.,hs.outputs[0],tin,'MULTIPLY')
    b=T.mix(T.mat('MULTIPLY',T.rampa(T.ruido(P,.8,8.,.7),.52,.72),.55),b,(.055,.050,.042))
    ao=T.n('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.55; ao.samples=6; hue=T.mat('SUBTRACT',1.,ao.outputs['AO'])
    mu=T.rampa(T.mat('ADD',T.mat('ADD',T.mat('MULTIPLY',nz,.34),T.mat('MULTIPLY',hue,.55)),T.mat('MULTIPLY',gr,1.)),musgo,musgo+.16); verde=T.mix(T.rampa(fi,.35,.65),(.020,.036,.010),(.070,.095,.026)); b=T.mix(T.mat('MULTIPLY',mu,T.rampa(fi,.30,.62)),b,verde)
    b=T.mix(T.rampa(hue,.72,1.15),b,(.018,.016,.013)); alt=T.mat('ADD',T.mat('MULTIPLY',fi,.5),T.mat('MULTIPLY',sep(T,T.foto(P,fot,e1))[1],.9)); piel(T,b,.95,alt,.8,.07); return T.m
M1=piedra('mroca','cliff_side','aerial_rocks_02',5.5,4.,(1.25,1.22,1.16),.86,.24); M2=piedra('mobra','rabdentse_ruins_wall','medieval_wall_02',3.6,3.1,(1.80,1.68,1.50),.90,.42)
for o,m in ((R,M1),(O,M2)): o.data.materials.clear(); o.data.materials.append(m)
for p in R.data.polygons: p.use_smooth=True
for o in SUE:                                             # las peñas sueltas, del mismo color que la roca
    for m in o.data.materials:
        t=m.node_tree; b=[q for q in t.nodes if q.type=='BSDF_PRINCIPLED'][0]; i=b.inputs['Base Color']
        if i.is_linked and i.links[0].from_node.type!='HUE_SAT': h=t.nodes.new('ShaderNodeHueSaturation'); h.inputs['Saturation'].default_value=.42; a=i.links[0].from_socket; t.links.new(a,h.inputs['Color']); t.links.new(h.outputs[0],i)
# ------------------------------------------------ plantas: se colocan aquí (dan sombra al horno) y en el juego se ponen las mismas
PL={'helecho':[],'mata':[]}
def planta(k,x,y,e): h=suelo(x,y,-99); PL[k].append([x,y,h-.03,e,float(rg.uniform(0,6.28)),int(rg.integers(0,4))]) if h>-6 else None
for (x,y,r,n) in ((-5.6,1.2,1.8,15),(-3.6,5.4,1.2,9),(-6.,-3.6,1.8,10),(4.6,2.2,1.1,8),(6.3,-3.8,1.,6),(-4.2,-7.6,1.3,6),(-9.,5.6,1.6,8),(41,-2.,1.6,9),(43,7.6,1.8,9),(48,2.,1.,5),(11.6,2.,.9,3),(19.8,5.2,1.,3)):
    for _ in range(n): a=rg.uniform(0,6.28); q=rg.random()**.5*r; planta('helecho' if rg.random()<.68 else 'mata',x+np.cos(a)*q,y+np.sin(a)*q,rg.uniform(1.1,2.3))
COL={}
for k in PL:
    for q in PL[k]: q[:3]=map(float,gira(np.array([q[:3]]))[0])
    c=trae(f'juego/{k}.glb'); c=sorted(c,key=lambda o:o.name); COL[k]=c
    for q in PL[k]: o=c[q[5]%len(c)].copy(); sc.collection.objects.link(o); o.location=q[:3]; o.scale=(q[3],)*3; o.rotation_euler=(0,0,q[4]); o.name='pl'
    for o in c: o.location=(0,0,-500)
# enredaderas: tallos que cuelgan de la cornisa y se abren en hojas
HV,HF=[],[]; kh=0
def hoja(p,t,g,i):
    global kh
    L=np.array([[0,0,0],[.36,.28,.05],[.30,.75,.0],[0,1.05,-.1],[-.30,.75,0],[-.36,.28,.05]])*t; M=np.array(Matrix.Rotation(g,3,'Z')@Matrix.Rotation(-1.9+i,3,'X')); HV.append(L@M.T+p); HF.extend([[kh,kh+1,kh+2,kh+3],[kh,kh+3,kh+4,kh+5]]); kh+=6
TV=[]
def cuelga(p,l,n=1):
    for _ in range(n):
        q=np.array(p,float)+rg.normal(0,.10,3)*np.array([1.6,1.,.3]); u=rg.uniform(0,6.28); d=0.
        while d<l*1.:
            q=q+np.array([math.cos(u+d*2.1)*.025,math.sin(u+d*1.7)*.02,-.085]); d+=.085
            for _k in range(2): hoja(q+rg.normal(0,.05,3),rg.uniform(.085,.17)*(1-.45*d/l),rg.uniform(0,6.28),rg.normal(0,.5))
zc=suelo(-6.2,3.4)-.1
for x in np.linspace(-10.4,-3.9,46): y=2.7+(x+10.3)*.29; cuelga((x,y-.85,zc+7.6),rg.uniform(.5,3.4)*(1.25 if x>-5.2 or x<-9 else .8),2)
for s in np.linspace(0,1,16): cuelga((-10.25-.6*s+.5,2.2-8.7*s,zc+rg.uniform(3.2,5.)),rg.uniform(.6,2.4),2)
for x in np.linspace(-1.3,3.7,18): cuelga((x,-7.95,suelo(1.,-7.)+4.9),rg.uniform(.4,1.5),2)
for y in np.linspace(-1.9,4.9,18): cuelga((45.4,y,suelo(45.5,2.)+5.9),rg.uniform(.4,1.8),2)
for x in np.r_[np.linspace(21.8,28,22),np.linspace(31.3,37,20)]: cuelga((x,4.6,1.45),rg.uniform(.4,2.6),2)
HV=[giro_de(q) for q in HV]; E_=obj('hiedra',np.concatenate(HV),HF); Lh=N('hiedra'); g_=Lh.n('ShaderNodeNewGeometry'); c_=Lh.mix(Lh.rampa(Lh.ruido(g_.outputs['Position'],3.,3.,.6),.3,.7),(.030,.058,.014),(.095,.135,.032)); piel(Lh,c_,.7); E_.data.materials.append(Lh.m); print('hiedra',len(HF),time.time()-t0)
# ------------------------------------------------ luz: la de la isla
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; wn=w.node_tree; bg=[q for q in wn.nodes if q.type=='BACKGROUND'][0]; et=wn.nodes.new('ShaderNodeTexEnvironment'); et.image=bpy.data.images.load(os.path.abspath('cielo2.hdr')); mp=wn.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,-1,1); mp.inputs['Rotation'].default_value=(0,0,math.radians(90+131.4-54)); tc=wn.nodes.new('ShaderNodeTexCoord'); wn.links.new(tc.outputs['Generated'],mp.inputs[0]); wn.links.new(mp.outputs[0],et.inputs[0]); wn.links.new(et.outputs[0],bg.inputs[0])
ds=Vector((math.cos(math.radians(-20))*math.cos(math.radians(24)),math.sin(math.radians(-20))*math.cos(math.radians(24)),math.sin(math.radians(24)))); sol=bpy.data.lights.new('sol','SUN'); sol.energy=5.5; sol.angle=.012; sol.color=(1.,.86,.70); so=bpy.data.objects.new('sol',sol); so.rotation_euler=ds.to_track_quat('Z','Y').to_euler(); sc.collection.objects.link(so)
fo=obj('valle',[[-900,-900,-40],[900,-900,-40],[900,900,-40],[-900,900,-40]],[[0,1,2,3]]); mf=N('valle'); piel(mf,mf.mix(0.,(.10,.13,.09),(.10,.13,.09)),.9); fo.data.materials.append(mf.m)
sc.render.engine='CYCLES'; cy=sc.cycles; cy.device='CPU'; cy.samples=SP; cy.use_denoising=True; cy.max_bounces=4; cy.diffuse_bounces=3; cy.use_adaptive_sampling=True
json.dump({'cajas':CAJAS,'plantas':PL,'sol':list(ds),'ruta':gira(np.array([(10.5,2.5,.4),(15.1,4.3,.9),(19.3,5.5,1.4),(24.,6.2,1.6),(33.,6.2,1.6),(40.,4.6,1.3),(45.8,2.,1.3)])).tolist()},open(f'{OUT}.json','w'))
if 'foto' in A:
    cam=bpy.data.cameras.new('c'); cam.lens=24; cam.clip_end=5000; co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; sc.render.resolution_x=int(A.get('rx',960)); sc.render.resolution_y=sc.render.resolution_x*9//16; sc.view_settings.view_transform='AgX'; sc.render.film_transparent=False
    for i,l in enumerate(A['foto'].split(';')): q=[float(x) for x in l.split(',')]; co.location=q[:3]; co.rotation_euler=(Vector(q[3:])-co.location).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=os.path.abspath(f'{OUT}_f{i}.png'); bpy.ops.render.render(write_still=True)
    print('FOTOS',time.time()-t0); sys.exit()
exec(open('horno.py').read())
