# NYRA para el juego: mallas ligeras, pesos, huesos añadidos (cuello largo, mandíbula, párpados, ojos, cresta, falda y capa) y láminas horneadas
import bpy,numpy as np,sys,math,json,os,time
sys.path.insert(0,'ny'); from mathutils import Vector,Matrix
from mathutils.kdtree import KDTree
import puas; A=dict(x.split('=') for x in sys.argv[1:]); TAM=int(A.get('tam',1024)); t0=time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; ORI=np.array([0,-.062,1.690])
exec(open('ny/vercuerpo.py').read().split("exec(open('isla/nodos.py')")[0].split("import puas")[1]); exec(open('isla/nodos.py').read()); exec(open('ny/piel.py').read()); exec(open('ny/telas.py').read())
def verts(o): a=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',a); return a.reshape(-1,3)
ALTAS=[]
def dec(o,n):
    h=o.copy(); h.data=o.data.copy(); sc.collection.objects.link(h); h.name='ALTA_'+o.name; ALTAS.append(h)
    k=len(o.data.polygons)
    if k>n: bpy.context.view_layer.objects.active=o; m=o.modifiers.new('d','DECIMATE'); m.ratio=n/k; bpy.ops.object.modifier_apply(modifier='d')
C=dict(np.load('ny/cuerpo2.npz')); J=json.load(open('ny/huesos2.json'))['huesos']; HN=list(J); kd=KDTree(len(C['v'])); [kd.insert(p,i) for i,p in enumerate(C['v'])]; kd.balance()
NOM=lambda n:'Head' if n=='head' else n
# ---------------------------------------------- huesos
HX={}      # nombre: (cabeza, cola, padre)
P3=lambda f,s,u: np.array([s/100,-f/100,u/100])+ORI
n0=np.array(J['neck_01'][0]); HX['neck_02']=(P3(-5.8,0,-9),P3(-5.0,0,-2.5),'neck_01'); HX['jaw']=(P3(-1.2,0,-2.9),P3(8,0,-4.6),'Head')
ojo=dict(np.load('ny/cabeza.npz')); OJ_=ojo['ojo']; RO=float(ojo['ro'])
for s,l in ((1,'l'),(-1,'r')):
    c=P3(OJ_[0],OJ_[1]*s,OJ_[2]); yw=math.radians(40)*s; d=np.array([math.sin(yw),-math.cos(yw),0]); e=np.cross(np.array([0,0,1.]),d); HX['eye_'+l]=(c,c+d*.03,'Head'); HX['lid_'+l]=(c,c+e*.03,'Head')
GR=[i for i,q in enumerate(puas.L) if q[3]>1.3]
for i in GR: a,b,c=[P3(*q) for q in puas.L[i][:3]]; HX[f'cresta_{i:02d}']=(a,a+(b-a)*.5,'Head')
FA=[(.45,'a'),(1.15,'b'),(1.95,'c'),(2.75,'d'),(-2.75,'e'),(-1.95,'f'),(-1.15,'g'),(-.45,'h')]; FZ=[1.02,.80,.56,.32,.06]
rf=lambda z: .135+(1.03-z)*.20
HX['cintura']=(np.array([0,-.025,1.03]),np.array([0,-.025,1.13]),'pelvis'); HX['espalda']=(np.array([0,.03,1.44]),np.array([0,.03,1.54]),'spine_03')      # de aquí cuelgan falda y capa: se mantienen a plomo
for a,n in FA:
    for k in range(4): p=lambda z: np.array([math.sin(a)*rf(z),-.025-math.cos(a)*rf(z),z]); HX[f'falda_{n}{k}']=(p(FZ[k]),p(FZ[k+1]),'cintura' if k==0 else f'falda_{n}{k-1}')
DZ=[1.04,.84,.64,.40]
for k in range(3): HX[f'delantal_{k}']=(np.array([0,-.17-.02*k,DZ[k]]),np.array([0,-.19-.02*k,DZ[k+1]]),'cintura' if k==0 else f'delantal_{k-1}')
CA=[1.45,2.10,2.80,-2.80,-2.10,-1.45]; CZ=[1.40,1.18,.96,.74,.55]; cv_=np.load('ny/r_capa.npz')['lig|capa|v'].astype(float); ca_=np.arctan2(cv_[:,0],-(cv_[:,1]-.006)); cr_=np.hypot(cv_[:,0],cv_[:,1]-.006)
def rcapa(a,z): m=(np.abs((ca_-a+np.pi)%(2*np.pi)-np.pi)<.22)&(np.abs(cv_[:,2]-z)<.05); return float(np.median(cr_[m])) if m.sum()>8 else None
for j,a in enumerate(CA):
    r=None; q=[]
    for z in CZ: r=rcapa(a,z) or (r or .2)+.01; q.append(np.array([math.sin(a)*r,.006-math.cos(a)*r,z]))
    for k in range(4): HX[f'capa_{j}{k}']=(q[k],q[k+1],'espalda' if k==0 else f'capa_{j}{k-1}')
ar=bpy.data.armatures.new('Armature'); ro=bpy.data.objects.new('Armature',ar); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active=ro; bpy.ops.object.mode_set(mode='EDIT')
for n,(h,t,m,p) in J.items():
    b=ar.edit_bones.new(NOM(n)); 
    if n=='head': h=P3(-5.0,0,-2.5); t=P3(-3.5,0,6.)
    if n=='neck_01': t=P3(-5.8,0,-9)
    L=np.linalg.norm(np.array(t)-np.array(h)); b.head=(0,0,0); b.tail=(0,max(L,.01),0); M_=Matrix(m); M_.translation=Vector(h); b.matrix=M_
for n,(h,t,p) in HX.items(): b=ar.edit_bones.new(n); b.head=Vector(h); b.tail=Vector(t)
for n,(h,t,m,p) in J.items():
    if p: ar.edit_bones[NOM(n)].parent=ar.edit_bones[NOM(p)]
for n,(h,t,p) in HX.items(): ar.edit_bones[n].parent=ar.edit_bones[p]
ar.edit_bones['Head'].parent=ar.edit_bones['neck_02']; bpy.ops.object.mode_set(mode='OBJECT'); print('huesos',len(ar.bones))
# ---------------------------------------------- mallas y pesos
def viste(o,w):      # w: {hueso: array}
    s=sum(w.values()); s=np.maximum(s,1e-6)
    for n,a in w.items():
        a=a/s; g=o.vertex_groups.new(name=n); 
        for i in np.flatnonzero(a>.004): g.add([int(i)],float(a[i]),'REPLACE')
    o.parent=ro; m=o.modifiers.new('Armature','ARMATURE'); m.object=ro
def cerca(v):        # los pesos de la piel de debajo
    S=np.zeros((len(v),len(HN)))
    for i,p in enumerate(v):
        q=kd.find_n(p,4); d=np.array([1/(x[2]+.004)**2 for x in q]); S[i]=(d/d.sum())@C['w'][[x[1] for x in q]]
    return {NOM(HN[h]):S[:,h] for h in np.flatnonzero(S.max(0)>.01)}
def cadenas(v,zs,nom,peso):        # reparto a lo largo (altura) entre huesos de una cadena
    k=np.interp(-v[:,2],[-z for z in zs],np.arange(len(zs)))-.5; w={}; m=len(zs)-1
    for i in range(m): w[f'{nom}{i}']=np.clip(1-np.abs(np.clip(k,0,m-1)-i),0,1)*peso
    return w
def faldas(v,raiz=.05):
    a=np.arctan2(v[:,0],-(v[:,1]+.025)); w={}
    an=np.array([x[0] for x in FA]); d=np.abs((a[:,None]-an+np.pi)%(2*np.pi)-np.pi); o=np.argsort(d,1)[:,:2]; d2=np.take_along_axis(d,o,1); p=1-d2/np.maximum(d2.sum(1),1e-6)[:,None]
    for j in range(2):
        for i,(x,n) in enumerate(FA):
            for h,q in cadenas(v,FZ,f'falda_{n}',p[:,j]*(o[:,j]==i)).items(): w[h]=w.get(h,0)+q
    c=ss(1.00,1.045,v[:,2]); w={h:q*(1-c) for h,q in w.items()}; w['pelvis']=c; return w
PZ=[]
Z=ojo; zf=Z['f']; zf=zf[(Z['v'][zf][:,:,2]>-23.).any(1)]; zv=Z['v']; q_=zv-zv.mean(0); vol=(np.cross(q_[Z['f'][:,0]],q_[Z['f'][:,1]])*q_[Z['f'][:,2]]).sum(); us=np.unique(zf); ix=np.full(len(zv),-1); ix[us]=np.arange(len(us)); zf=ix[zf]; zv=zv[us]; h=obj('cabeza',M(zv)+ORI,zf if vol>0 else zf[:,::-1],PI); pon_color(h,mascaras(zv)); dec(h,int(A.get('cab',15000))); cc=(verts(h)-ORI)*100; cc=np.stack([-cc[:,1],cc[:,0],cc[:,2]],1); pass; f,s,u=cc.T
bo=puas.boca(f); man=ss(-.5,2.2,f)*ss(.02,-.02,u-bo)*ss(-9.,-7.,u-.25*(f-4)); man*=(f>-1.)
k1=ss(-4.,-9.,u); k2=ss(-11.,-17.,u); viste(h,{'Head':(1-man)*(1-k1),'jaw':man*(1-k1),'neck_02':k1*(1-k2),'neck_01':k2*ss(-25.,-20.,u),'spine_03':k2*(1-ss(-25.,-20.,u))}); PZ.append(h)
V=[];F=[];U=[];I=[];k=0
VH=[];FH=[];UH=[];kh=0
for i in range(len(puas.L)):
    wi=puas.L[i][3]; v,f,uu=puas.malla(i,*((22,14) if wi>1.3 else (14,10) if wi>.9 else (5,4))); V.append(v);F.append(f+k);U.append(uu);I.append(np.full(len(v),i));k+=len(v)
    v,f,uu=puas.malla(i,*((90,48) if wi>.9 else (16,10))); VH.append(v);FH.append(f+kh);UH.append(uu);kh+=len(v)
V,F,U,I=map(np.concatenate,(V,F,U,I)); q=obj('puas',M(V)+ORI,F,PU); me=q.data; l=me.uv_layers.new(name='u'); li=np.empty(len(me.loops),'i4'); me.loops.foreach_get('vertex_index',li); l.data.foreach_set('uv',U[li].astype('f4').ravel())
VH,FH,UH=map(np.concatenate,(VH,FH,UH)); qh=obj('ALTA_puas',M(VH)+ORI,FH,PU); l=qh.data.uv_layers.new(name='u'); li=np.empty(len(qh.data.loops),'i4'); qh.data.loops.foreach_get('vertex_index',li); l.data.foreach_set('uv',UH[li].astype('f4').ravel())
w={}; uz=V[:,2]
for i in range(len(puas.L)):
    mk=(I==i).astype(float)
    if i in GR: w[f'cresta_{i:02d}']=mk
    else: m0=V[I==i][:,2].max(); a=ss(-4,-9,m0); b=ss(-11,-17,m0); w['Head']=w.get('Head',0)+mk*(1-a); w['neck_02']=w.get('neck_02',0)+mk*a*(1-b); w['neck_01']=w.get('neck_01',0)+mk*a*b
viste(q,{n:x for n,x in w.items() if np.max(x)>0}); CRE=q
OJS=[]
for s,l in ((1,'l'),(-1,'r')):
    c,t,_=HX['eye_'+l]; bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=14,radius=RO/100); e=bpy.context.object; e.name='ojo_'+l; R=Vector(t-c).to_track_quat('Z','Y').to_matrix(); v=verts(e); e.data.polygons.foreach_set('use_smooth',[True]*len(e.data.polygons))
    at=e.data.uv_layers.active; uv=np.empty(len(e.data.loops)*2,'f4'); li=np.empty(len(e.data.loops),'i4'); e.data.loops.foreach_get('vertex_index',li); vv=v[li]/(RO/100); an=np.arccos(np.clip(vv[:,2],-1,1)); r=an/np.pi; az=np.arctan2(vv[:,1],vv[:,0]); at.data.foreach_set('uv',np.stack([.5+r*.5*np.cos(az),.5+r*.5*np.sin(az)],1).astype('f4').ravel())
    e.data.vertices.foreach_set('co',(v@np.array(R).T+c).astype('f4').ravel()); e.data.materials.clear(); em=bpy.data.materials.get('fr_nyra_ojo') or bpy.data.materials.new('fr_nyra_ojo'); e.data.materials.append(em); viste(e,{'eye_'+l:np.ones(len(v))}); OJS.append(e)
    # párpado: media cáscara que vive escondida sobre el ojo y baja al cerrarse
    n1,n2=18,7; P=[]
    for i in range(n2):
        for j in range(n1): th=math.radians(8+82*i/(n2-1)); ph=math.radians(-88+176*j/(n1-1)); r=(RO+.07)/100; d=np.array([0,0,1.])*math.sin(th)+ (np.array(Vector(t-c).normalized())*math.cos(ph)+np.cross(np.array([0,0,1.]),np.array(Vector(t-c).normalized()))*math.sin(ph))*math.cos(th); P.append(c+d*r)
    g=np.arange(n1*n2).reshape(n2,n1); o=obj('parpado_'+l,np.array(P),np.stack([g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]],-1).reshape(-1,4),PI); pon_color(o,np.tile([.85,0,0,1.],(len(P),1))); viste(o,{'lid_'+l:np.ones(len(P))}); PZ.append(o)
R={}
for q_ in ('base','falda','capa','cosas','manos'): z_=np.load(f'ny/r_{q_}.npz'); R.update({k:z_[k] for k in z_})
pres={'falda':7000,'capa':6000,'corpino_a':2600,'corpino_b':2200,'jubon':5600,'calzas':1500,'botas':2600,'faldar_d':900,'faldar_d2':800,'faldar_i':700,'faldon':1100,'fajin0':320,'fajin1':360,'cinturon':1500,'cinta2':560,'cinta3':420,'manos':7600,'cuello_a':2600,'cuello_b':3200,'brazal_l':1100,'brazal_r':1100}
def cuantos(n): return pres.get(n) or next((c for p,c in (('hombrera',560),('correa',170),('puno',220),('cinchabota',260),('bolsa',150),('heb',56),('rem',16),('trab',44),('marco',80),('garra',90),('luz',60)) if n.startswith(p)),300)
def capas_(v):
    a=np.arctan2(v[:,0],-(v[:,1]-.006)); w={}; an=np.array(CA); d=np.abs((a[:,None]-an+np.pi)%(2*np.pi)-np.pi); o=np.argsort(d,1)[:,:2]; d2=np.take_along_axis(d,o,1); d2[:,1]=np.where(np.abs(a)<1.45,9.,d2[:,1]); p=1-d2/np.maximum(d2.sum(1),1e-6)[:,None]
    for j in range(2):
        for i in range(len(CA)):
            for h,q in cadenas(v,CZ,f'capa_{i}',p[:,j]*(o[:,j]==i)).items(): w[h]=w.get(h,0)+q
    c=ss(1.30,1.43,v[:,2]); w={h:q*(1-c) for h,q in w.items()}
    for h,q in cerca(v).items(): w[h]=w.get(h,0)+q*c
    return w
def dedos(v):      # cada trozo de mano, con su falange
    w={}
    for l,so in (('l',1),('r',-1)):
        lado=v[:,0]*so>0; S={}
        H=lambda n: np.array(J[n+'_'+l][0]); T=lambda n: np.array(J[n+'_'+l][1])
        def seg(a,b): d=b-a; t=np.clip((v-a)@d/(d@d),0,1); return np.linalg.norm(v-a-t[:,None]*d,axis=1)
        S['hand_'+l]=np.minimum.reduce([seg(H('hand'),H(f'{d}_01')) for d in ('index','middle','ring')])
        for d in ('index','middle','ring','thumb'):
            for k in (1,2,3): a=H(f'{d}_0{k}'); b=H(f'{d}_0{k+1}') if k<3 else a+(T(f'{d}_03')-a)*2.2; S[f'{d}_0{k}_{l}']=seg(a,b)
        for h,d in S.items(): w[h]=lado/(d+.0022)**5
    return w
ROPA=[]; LUZ=[]; mt={}
for k in R:
    if k.startswith('lig|') or not k.endswith('|v') or not len(R[k]): continue
    n,m,_=k.split('|')
    if m not in mt: mt[m]=piel_brazo() if m=='piel' else TELAS[m]()
    o=obj(n,R[k],R[f'{n}|{m}|f'],mt[m])
    if f'{n}|{m}|b' in R: at=o.data.attributes.new('borde','FLOAT','POINT'); at.data.foreach_set('value',R[f'{n}|{m}|b'].astype('f4'))
    if m=='piel': pon_color(o,R[f'{n}|{m}|z'])
    if n.endswith('_rib'): o.name='ALTA_'+n; ALTAS.append(o); continue
    if f'lig|{n}|v' in R:
        o.name='ALTA_'+n; ALTAS.append(o); o=obj(n,R[f'lig|{n}|v'],R[f'lig|{n}|f'],mt[m]); dec(o,cuantos(n)); bpy.data.objects.remove(ALTAS.pop(),do_unlink=True)
    elif m=='luz': bpy.context.view_layer.update()
    else: dec(o,cuantos(n))
    v=verts(o); (LUZ if m=='luz' else ROPA).append(o); uno=np.ones(len(v)); la='l' if v[:,0].mean()>0 else 'r'
    if n.startswith('falda') : w=faldas(v)
    elif n.startswith(('faldon','fajin')): c=ss(.98,1.04,v[:,2]); w={h:q*(1-c) for h,q in cadenas(v,DZ,'delantal_',1.).items()}; w['pelvis']=c
    elif n=='capa': w=capas_(v)
    elif n.startswith(('hombrera','marco','luz')): w={'upperarm_'+la:uno*.5,'clavicle_'+la:uno*.3,'spine_03':uno*.2}
    elif n=='cuello_a': w={'spine_03':uno*.45,'neck_01':uno*.55}
    elif n=='cuello_b': x=np.clip(v[:,0]/.18,-1,1); w={'spine_03':uno*.80,'clavicle_l':.20*np.clip(x,0,1),'clavicle_r':.20*np.clip(-x,0,1)}
    elif n.startswith(('cinturon','heb','rem','trab')) and not n.startswith('hebb'): w={'pelvis':uno*.5,'spine_01':uno*.5}
    elif n.startswith(('cinta','hebb','bolsa')): w={'pelvis':uno}
    elif n.startswith(('manos','garra')): w=dedos(v)
    elif n.startswith(('brazal','puno','correa')): w={'lowerarm_'+la:uno}
    else: w=cerca(v)
    viste(o,w)
def une(obs,n): 
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active=obs[0]; bpy.ops.object.join(); o=bpy.context.view_layer.objects.active; o.name=n; o.data.name=n; return o
PL=une(PZ,'nyra_piel'); PP=CRE; PP.name='nyra_cresta'; BAJO=('falda','faldon','fajin','capa','jubon','calzas','botas','cinchabota'); es_b=lambda o: o.name.replace('ALTA_','').startswith(BAJO); b_=[o for o in ROPA if es_b(o)]; a_=[o for o in ROPA if not es_b(o)]; RB=une(b_,'nyra_baja'); RO_=une(a_,'nyra_ropa'); print('triángulos',[(o.name,sum(len(p.vertices)-2 for p in o.data.polygons)) for o in (PL,PP,RO_,RB)],time.time()-t0,flush=True)
# ---------------------------------------------- horno
sc.render.engine='CYCLES'; sc.cycles.samples=int(A.get('sp',6)); sc.cycles.use_denoising=False; w=bpy.data.worlds.new('w'); sc.world=w
def desp(o):
    me=o.data; x=me.uv_layers.new(name='horno'); me.uv_layers.active=x; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=1.25,island_margin=.0025,area_weight=.3); bpy.ops.object.mode_set(mode='OBJECT')
def limpia(o):
    me=o.data; [me.uv_layers.remove(me.uv_layers[n]) for n in [l.name for l in me.uv_layers] if n!='horno']; [me.color_attributes.remove(me.color_attributes[n]) for n in [c.name for c in me.color_attributes]]
    if me.attributes.get('borde'): me.attributes.remove(me.attributes['borde'])
    m=bpy.data.materials.new('fr_'+o.name); me.materials.clear(); me.materials.append(m); me.polygons.foreach_set('material_index',[0]*len(me.polygons))
AL={}
def junta(n,obs):
    bpy.ops.object.select_all(action='DESELECT'); [x.select_set(True) for x in obs]; bpy.context.view_layer.objects.active=obs[0]; bpy.ops.object.join(); x=bpy.context.view_layer.objects.active; x.name=n; x.parent=None; return x
es_piel=[x for x in ALTAS if x.data.materials and x.data.materials[0].name=='piel']; junta('ALTA_piel',es_piel); resto=[x for x in ALTAS if x not in es_piel]; bb=[x for x in resto if es_b(x)]; aa=[x for x in resto if not es_b(x)]; junta('ALTA_baja',bb); junta('ALTA_ropa',aa); qh.name='ALTA_cresta'
desp(PL); desp(PP); desp(RO_); desp(RB); bpy.ops.wm.save_as_mainfile(filepath=os.getcwd()+'/ny/horno.blend'); [bpy.data.objects.remove(bpy.data.objects[x],do_unlink=True) for x in ('ALTA_piel','ALTA_ropa','ALTA_baja','ALTA_cresta')]; [limpia(o) for o in (PL,PP,RO_,RB)]
# Nyra mide dos metros y es esbelta: se estira y se estrecha del cuello para abajo; la cabeza conserva su tamaño. Va después del horno: las láminas valen igual.
def talla(p):
    p=np.array(p,float).reshape(-1,3); k=1-ss(1.46,1.60,p[:,2]); q=p.copy(); q[:,0]*=1-.14*k; q[:,1]=(p[:,1]+.02)*(1-.09*k)-.02; q[:,2]=p[:,2]+.125*np.minimum(p[:,2],1.53); return q
OJO=une(OJS,'nyra_ojos'); LZ=une(LUZ,'nyra_luz');  LZ.data.materials.clear(); LZ.data.materials.append(bpy.data.materials.new('fr_nyra_luz'))
for o in (PL,PP,RO_,RB,OJO,LZ): o.data.vertices.foreach_set('co',talla(verts(o)).astype('f4').ravel()); o.data.update()
bpy.ops.object.select_all(action='DESELECT'); ro.select_set(True); bpy.context.view_layer.objects.active=ro; bpy.ops.object.mode_set(mode='EDIT')
for b in ar.edit_bones: M_=b.matrix.copy(); M_.translation=Vector(talla(b.head)[0]); L_=b.length; b.matrix=M_; b.length=L_
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in (ro,PL,PP,RO_,RB,OJO,LZ)]; bpy.context.view_layer.objects.active=ro
bpy.ops.export_scene.gltf(filepath=os.getcwd()+'/ny/nyra.glb',export_format='GLB',use_selection=True,export_yup=True,export_animations=False,export_skins=True,export_materials='PLACEHOLDER' if False else 'EXPORT',export_image_format='NONE',export_tangents=True,export_def_bones=False,export_influence_nb=4); print('GLB',os.path.getsize('ny/nyra.glb')//1024,'KB',time.time()-t0)
