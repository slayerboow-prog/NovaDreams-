import bpy,numpy as np,sys,time,math
from mathutils import Vector
sys.path.insert(0,'.'); from obra import Obra
A=dict(x.split('=') for x in sys.argv[1:]); RX=int(A.get('rx',1100)); SP=int(A.get('sp',24)); OUT=A.get('out','mapa')
VI='vistas' in A; t0=time.time(); D=np.load('isla.npz'); h=D['h'].astype(float); H,W=h.shape; LAGO=74.
def zt(x,y): i=np.clip(int(round(x)),0,W-1); j=np.clip(int(round(y)),0,H-1); return h[j,i]
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def malla(n,v,f,m=None,suave=False,at=None):
    me=bpy.data.meshes.new(n); v=np.asarray(v,'f4'); f=np.asarray(f,'i4'); k=f.shape[1]
    me.vertices.add(len(v)); me.vertices.foreach_set('co',v.ravel()); me.loops.add(f.size); me.loops.foreach_set('vertex_index',f.ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',np.arange(0,f.size,k,dtype='i4'))
    if suave: me.polygons.foreach_set('use_smooth',np.ones(len(f),bool))
    for a,c in (at or {}).items(): q=me.attributes.new(a,'FLOAT_COLOR','POINT'); q.data.foreach_set('color',np.asarray(c,'f4').ravel())
    me.update(calc_edges=True); me.validate(clean_customdata=False)
    o=bpy.data.objects.new(n,me); sc.collection.objects.link(o)
    if m: me.materials.append(m)
    return o
# ---------------------------------------------------------------- materiales
class N:
    def __init__(s,n): s.m=bpy.data.materials.new(n); s.m.use_nodes=True; s.t=s.m.node_tree; s.t.nodes.clear(); s.o=s.n('ShaderNodeOutputMaterial')
    def n(s,t,**k):
        q=s.t.nodes.new(t)
        for a,b in k.items():
            if hasattr(q,a): setattr(q,a,b)
        return q
    def c(s,a,b): s.t.links.new(a,b)
    def mix(s,f,a,b,modo='MIX'):
        q=s.n('ShaderNodeMix',data_type='RGBA',blend_type=modo)
        for i,x in ((0,f),(6,a),(7,b)):
            if hasattr(x,'links') : s.c(x,q.inputs[i])
            else: q.inputs[i].default_value=x if i==0 else (*x,1)
        return q.outputs[2]
    def mat(s,op,a,b=0.,c=0.,cl=False):
        q=s.n('ShaderNodeMath',operation=op,use_clamp=cl)
        for i,x in enumerate((a,b,c)):
            if hasattr(x,'links'): s.c(x,q.inputs[i])
            else: q.inputs[i].default_value=x
        return q.outputs[0]
    def rampa(s,x,a,b): q=s.n('ShaderNodeMapRange',interpolation_type='SMOOTHSTEP'); s.c(x,q.inputs[0]); q.inputs[1].default_value=a; q.inputs[2].default_value=b; return q.outputs[0]
    def ruido(s,p,e,d=6.,r=.6): q=s.n('ShaderNodeTexNoise'); q.inputs['Scale'].default_value=e; q.inputs['Detail'].default_value=d; q.inputs['Roughness'].default_value=r; s.c(p,q.inputs['Vector']); return q.outputs['Fac'] if 'Fac' in q.outputs else q.outputs[0]
    def foto(s,p,n,e,que='diff',caja=True):
        m=s.n('ShaderNodeMapping'); m.inputs['Scale'].default_value=(1/e,)*3; s.c(p,m.inputs[0]); q=s.n('ShaderNodeTexImage'); q.image=bpy.data.images.load(f'//tex/{n}_{que}.jpg' if 0 else __import__('os').path.abspath(f'tex/{n}_{que}.jpg'),check_existing=True)
        if caja: q.projection='BOX'; q.projection_blend=.25
        if que!='diff': q.image.colorspace_settings.name='Non-Color'
        s.c(m.outputs[0],q.inputs[0]); return q.outputs[0]
def piel(nm,col,rug,bump=None,fb=1.,dist=1.):
    b=nm.n('ShaderNodeBsdfPrincipled'); nm.c(col,b.inputs['Base Color'])
    if hasattr(rug,'links'): nm.c(rug,b.inputs['Roughness'])
    else: b.inputs['Roughness'].default_value=rug
    b.inputs['Specular IOR Level'].default_value=.3
    if bump is not None: q=nm.n('ShaderNodeBump'); q.inputs['Strength'].default_value=fb; q.inputs['Distance'].default_value=dist; nm.c(bump,q.inputs['Height']); nm.c(q.outputs[0],b.inputs['Normal'])
    nm.c(b.outputs[0],nm.o.inputs[0]); return b
def sep(nm,a): q=nm.n('ShaderNodeSeparateColor'); nm.c(a,q.inputs[0]); return q.outputs
T=N('tierra'); g=T.n('ShaderNodeNewGeometry'); P=g.outputs['Position']; at=T.n('ShaderNodeAttribute',attribute_name='zona'); z=sep(T,at.outputs['Color']); z2=sep(T,T.n('ShaderNodeAttribute',attribute_name='zona2').outputs['Color'])
nz=T.n('ShaderNodeSeparateXYZ'); T.c(g.outputs['Normal'],nz.inputs[0]); nz=nz.outputs[2]; grano=T.ruido(P,.05,8.,.65); fino=T.ruido(P,.35,6.,.6)
hierba=T.mix(T.rampa(grano,.35,.68),(.022,.036,.013),(.050,.078,.024) if VI else (.085,.092,.040)); hierba=T.mix(.45,hierba,T.foto(P,'aerial_grass_rock',46),'OVERLAY'); 
roca=T.mix(.80,(.20,.175,.15),T.mix(1.,T.foto(P,'marble_cliff_03',95),(.90,.86,.80),'MULTIPLY')); roca=T.mix(T.mat('MULTIPLY',T.rampa(grano,.42 if VI else .46,.58 if VI else .62),.88 if VI else .80),roca,(.026,.050,.014))
if VI: hs_=T.n('ShaderNodeHueSaturation'); hs_.inputs['Saturation'].default_value=.42; hs_.inputs['Value'].default_value=.86; T.c(roca,hs_.inputs['Color']); roca=T.mix(.9,roca,T.mix(1.,hs_.outputs[0],(.86,.88,.90),'MULTIPLY'))
rojo=T.mix(1.,T.foto(P,'rock_face_03',80),(.80,.43,.33),'MULTIPLY'); arena=T.mix(1.,T.foto(P,'aerial_sand',70),(.98,.66,.43),'MULTIPLY'); arena=T.mix(T.rampa(grano,.55,.75),arena,(.30,.13,.055))
pend=T.mat('ADD',nz,T.mat('MULTIPLY',T.mat('SUBTRACT',fino,.5),.35)); llano=T.rampa(pend,.66,.84)
base=T.mix(llano,roca,hierba); base=T.mix(z2[0],base,T.mix(.5,(.24,.185,.12),T.foto(P,'aerial_rocks_02',30)))          # sendas y suelos pisados
base=T.mix(z[0],base,T.mix(T.mat('MULTIPLY',llano,.35),rojo,(.24,.125,.085))); base=T.mix(T.mat('MULTIPLY',z[1],T.rampa(pend,.55,.75)),base,arena)
base=T.mix(z[2],base,(.045,.050,.040)); base=T.mix(1.,base,T.mix(z2[1],(.34,.33,.34),(1.08,1.08,1.08)),'MULTIPLY')          # mojado junto al agua, y hondonadas a oscuras
piel(T,base,.92,T.mat('ADD',T.mat('MULTIPLY',grano,3.),T.ruido(P,.9,5.,.7)),.55,1.6)
from scipy import ndimage as nd
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
# sendas entre los sitios
S_={'pal':(560,1190),'tem':(1000,985),'anf':(615,835),'rui':(500,560),'lag':(1010,585),'des':(1420,600),'cue':(1480,985)}
sen=np.ones((H,W),bool); rg=np.random.default_rng(5)
def senda(ps,o=26):
    for a,b in zip(ps[:-1],ps[1:]):
        a=np.array(a,float);b=np.array(b,float); n=int(np.hypot(*(b-a))); u=np.linspace(0,1,n); nn=np.array([-(b-a)[1],(b-a)[0]])/max(n,1); k=rg.normal(0,1,4)
        w=sum(k[i]*np.sin(np.pi*(i+1)*u)/(i+1) for i in range(4))*o; p=a+(b-a)*u[:,None]+nn*w[:,None]
        sen[np.clip(p[:,1].astype(int),0,H-1),np.clip(p[:,0].astype(int),0,W-1)]=False
for c in [[(560,1080),(600,960),(640,930)],[(560,1080),(760,1060),(880,1010)],[(600,720),(540,660),(470,600)],[(700,800),(840,740),(980,690),(1040,880)],[(1100,620),(1230,640),(1400,600)],[(470,600),(330,520)],[(560,480),(760,520),(930,560)],[(1420,600),(1500,760),(1490,920)],[(1100,960),(1260,930),(1420,960)],[(330,880),(480,860),(600,960)],[(1000,1060),(1120,1200),(1230,1270)]]: senda(c)
ds=nd.distance_transform_edt(sen); sen=ss(5.5,2.,ds+(D['hum']-.5)*8)
pis=np.zeros((H,W)); yy,xx=np.mgrid[0:H,0:W]
for (cx,cy),r in ((S_['pal'],92),(S_['anf'],100),(S_['rui'],140),(S_['tem'],66)): pis=np.maximum(pis,ss(r,r*.55,np.hypot(xx-cx,yy-cy)+(D['hum']-.5)*150)*.62)
mar=ss(1.5,7.,h); moj=np.maximum(ss(.12,.6,nd.gaussian_filter(D['rio'],3)),1-mar); hond=ss(-7.,5.,h-nd.gaussian_filter(h,16))
agu=(D['lag']<128)&(h<LAGO+1.5); 
zona=np.stack([ss(.16,.42,D['mr']),ss(.25,.6,D['md']),np.clip(moj*.8,0,1),np.ones((H,W))],-1); zona2=np.stack([np.clip(np.maximum(sen,pis)*(D['mr']<.3),0,1),hond,np.zeros((H,W)),np.ones((H,W))],-1)
P_=int(A.get('paso',1)); hh=h[::P_,::P_]; n1,n2=hh.shape; v=np.stack([xx[::P_,::P_],yy[::P_,::P_],hh],-1).reshape(-1,3); i=np.arange(n1*n2).reshape(n1,n2)
f=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); q=hh.reshape(-1); f=f[q[f].max(1)>-14]
malla('tierra',v,f,T.m,True,{'zona':zona[::P_,::P_],'zona2':zona2[::P_,::P_]}); print('tierra',len(f),time.time()-t0)
# ---------------------------------------------------------------- agua
def agua(nm,hondo,claro,es=.06,esp=None):
    m=N(nm); g=m.n('ShaderNodeNewGeometry'); P=g.outputs['Position']; a=sep(m,m.n('ShaderNodeAttribute',attribute_name='orilla').outputs['Color'])
    col=m.mix(a[0],hondo,claro); esw=m.mat('MULTIPLY',m.rampa(m.mat('ADD',a[1],m.mat('MULTIPLY',m.mat('SUBTRACT',m.ruido(P,.09,7.,.7),.5),1.5)),.42,.72),.95); col=m.mix(esw,col,(.80,.86,.86))
    b=piel(m,col,m.mat('ADD',.07,m.mat('MULTIPLY',esw,.5)),m.mat('ADD',m.ruido(P,es,8.,.62),m.mat('MULTIPLY',m.ruido(P,es*5,5.,.6),.25)),.5,1.1); b.inputs['Specular IOR Level'].default_value=.5; return m.m
M_mar=agua('mar',(.003,.018,.030),(.012,.125,.140)); M_rio=agua('rio',(.03,.17,.19),(.08,.34,.36),.16)
k=6; E=900; gx=np.arange(-E,W+E+1,k); gy=np.arange(-E,H+E+1,k); X,Y=np.meshgrid(gx,gy); dm=nd.distance_transform_edt(h<=0); hx=np.pad(nd.gaussian_filter(h,2),E,mode='constant',constant_values=-70)[::k,::k][:len(gy),:len(gx)]; dx=np.pad(dm,E,mode='linear_ramp',end_values=999)[::k,::k][:len(gy),:len(gx)]
X=X[:hx.shape[0],:hx.shape[1]];Y=Y[:hx.shape[0],:hx.shape[1]]; n1,n2=hx.shape; i=np.arange(n1*n2).reshape(n1,n2); f=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4)
ori=np.stack([ss(120,4,dx),ss(11,0,dx)*.82,0*dx,0*dx+1],-1); malla('mar',np.stack([X,Y,0*X],-1).reshape(-1,3),f,M_mar,True,{'orilla':ori})
malla('hondo',[[-30000,-30000,-1.],[30000,-30000,-1],[30000,30000,-1],[-30000,30000,-1]],[[0,1,2,3]],M_mar)
def charco(n,mk,zz,m,or0,or1):
    i=np.full((H,W),-1); i[mk]=np.arange(mk.sum()); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); q=q[(q>=0).all(1)]
    malla(n,np.stack([xx[mk],yy[mk],zz[mk]],-1),q,m,True,{'orilla':np.stack([or0[mk],or1[mk],0*or0[mk],0*or0[mk]+1],-1)})
prl=LAGO-h; charco('lago',(D['lag']<175)&(prl>-3),np.full((H,W),LAGO),M_rio,ss(14,1,prl),ss(1.8,0,prl)*.9)
gy_,gx_=np.gradient(D['riz']); charco('rio',(D['rio']>.25)&(D['riz']>70)&(yy>520),D['riz']-.6,M_rio,np.full((H,W),.7),ss(.18,.8,np.hypot(gx_,gy_)*1.))
# cascadas: láminas que siguen la pared hacia abajo
C=N('cascada'); uv=C.n('ShaderNodeAttribute',attribute_name='orilla'); a=sep(C,uv.outputs['Color']); cv=C.n('ShaderNodeCombineXYZ'); C.c(C.mat('MULTIPLY',a[0],9.),cv.inputs[0]); C.c(C.mat('MULTIPLY',a[1],1.1),cv.inputs[1]); C.c(a[2],cv.inputs[2])
al=C.rampa(C.mat('ADD',C.ruido(cv.outputs[0],1.9,7.,.7),C.mat('MULTIPLY',C.mat('SUBTRACT',1.,C.mat('ABSOLUTE',C.mat('SUBTRACT',C.mat('MULTIPLY',a[0],2.),1.))),.34)),.50 if VI else .46,.80 if VI else .72)
bs=C.n('ShaderNodeBsdfDiffuse'); bs.inputs[0].default_value=(.88,.94,.97,1); em=C.n('ShaderNodeEmission'); em.inputs[0].default_value=(.70,.84,.95,1); em.inputs[1].default_value=.30; ad=C.n('ShaderNodeAddShader'); C.c(bs.outputs[0],ad.inputs[0]); C.c(em.outputs[0],ad.inputs[1]); tr=C.n('ShaderNodeBsdfTransparent'); mx=C.n('ShaderNodeMixShader'); C.c(al,mx.inputs[0]); C.c(tr.outputs[0],mx.inputs[1]); C.c(ad.outputs[0],mx.inputs[2]); C.c(mx.outputs[0],C.o.inputs[0])
hs=nd.gaussian_filter(h,5); GY,GX=np.gradient(hs); CV,CF,CC=[],[],[]; nc=0; PIES=[]
def cascada(x,y,w,cae=None):
    global nc
    p=np.array([x,y],float)
    for _ in range(90):
        g=np.array([GX[int(p[1]),int(p[0])],GY[int(p[1]),int(p[0])]]); 
        if np.hypot(*g)>1.25: break
        p-=g/max(np.hypot(*g),1e-3)*1.
        if not(5<p[0]<W-5 and 5<p[1]<H-5): return
    g=np.array([GX[int(p[1]),int(p[0])],GY[int(p[1]),int(p[0])]]); u=-g/max(np.hypot(*g),1e-3); p-=u*7; z0=zt(*p)+.8; l=np.array([-u[1],u[0]]); q=p.copy(); z=z0; fila=[]; s=0.; zf=cae if cae is not None else 0.
    vz=.5
    while z>zf and len(fila)<160:
        fila.append((q.copy(),z,s)); paso=2.; q2=q+u*max(.25,1.5/vz); vz+=.35; z=max(min(z-paso*(1 if len(fila)>3 else .25),z),zf-.5); 
        while zt(*q2)+1.2>z and np.hypot(*(q2-q))<9: q2=q2+u*.6
        if np.hypot(*(q2-q))>=9 and zt(*q2)+1>z: break
        q=q2; s+=paso
    if len(fila)<5: return
    for (q,z,s) in fila:
        for t in range(7): r=t/6-.5; ww=w*(1+.45*s/80); CV.append([q[0]+l[0]*r*ww,q[1]+l[1]*r*ww,z]); CC.append([t/6,s/30,(x%37)*1.,1])
    n=len(fila); i=np.arange(n*7).reshape(n,7)+nc; CF.append(np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4)); nc+=n*7; PIES.append([*fila[-1][0],fila[-1][1],w])
for c in [(x,y,w) for x,y,w in [(300, 900, 17), (250, 760, 15), (330, 620, 16), (420, 395, 17), (560, 345, 13), (660, 385, 19), (860, 350, 16), (925, 345, 26), (1075, 360, 17), (1180, 340, 15), (1420, 300, 11), (1000, 905, 15), (930, 930, 13), (1085, 905, 12), (1120, 960, 10), (860, 960, 12), (990, 800, 17), (845, 800, 16), (1060, 700, 16), (900, 640, 14), (700, 930, 12), (430, 1010, 14), (700, 1180, 13), (380, 1160, 15), (760, 660, 13), (620, 700, 10), (1160, 560, 12), (840, 470, 13),(1000,500,24),(1060,505,15), (1130, 470, 13), (200, 820, 12), (480, 370, 12), (760, 400, 13), (1260, 420, 12), (500, 1060, 12), (560, 1060, 13), (1000, 1060, 10), (960, 720, 12), (1120, 820, 12), (780, 780, 11), (300, 1000, 13), (240, 680, 11), (1010, 430, 12), (1330, 330, 10), (600, 430, 11), (350, 480, 11)]]: cascada(*c)
rc=np.random.default_rng(12)
for a in np.linspace(2.5,5.4,30):
    for rr in (96,150,215,285,345):
        if rc.random()<(.55 if VI else .30): cascada(1000+np.cos(a)*rr,985+np.sin(a)*rr*.93,rc.uniform(5,12))
if VI:                                                     # las que se ven de frente desde el mirador
    for a in np.linspace(3.55,4.85,24):
        for rr in (80,118,160,205,250,300,350):
            if rc.random()<.42: cascada(1000+np.cos(a)*rr,985+np.sin(a)*rr*.93,rc.uniform(6,14))
malla('cascadas',CV,np.concatenate(CF),C.m,True,{'orilla':CC}); np.save('pies.npy',np.array(PIES)); np.savez('caidas.npz',v=np.array(CV,'f4'),f=np.concatenate(CF),c=np.array(CC,'f4')); print('cascadas',len(PIES))
if 'solo_agua' in A: sys.exit()
# ---------------------------------------------------------------- lo construido
O=Obra(11); R=O.r
def suelto(cx,cy,r0,r1,n,a=(8,17),hh=(9,36),ang=None):
    for _ in range(n):
        t=R.uniform(0,2*np.pi); r=R.uniform(r0,r1); x,y=cx+np.cos(t)*r,cy+np.sin(t)*r
        if not(0<x<W and 0<y<H) or h[int(y),int(x)]<20 or abs(GX[int(y),int(x)])+abs(GY[int(y),int(x)])>1. or D['rio'][int(y),int(x)]>.1 or (D['lag'][int(y),int(x)]<175 and h[int(y),int(x)]<LAGO+4): continue
        k=R.random(); z=zt(x,y); g=R.uniform(0,1.57) if ang is None else ang
        if k<.55: O.torre(x,y,z,R.uniform(*a),R.uniform(*hh),g)
        elif k<.85:
            l=R.uniform(18,46); O.muro((x-np.cos(g)*l/2,y-np.sin(g)*l/2),(x+np.cos(g)*l/2,y+np.sin(g)*l/2),z,R.uniform(7,17),zf=zt)
        else:
            for i in range(5): O.columna(x+np.cos(g)*i*6,y+np.sin(g)*i*6,zt(x+np.cos(g)*i*6,y+np.sin(g)*i*6),R.uniform(8,15))
def corro(cx,cy,r,z,hh,n,g=3.,roto=.3,a0=0,a1=2*np.pi,zf=None,ry=1.):
    a=np.linspace(a0,a1,n+1)
    for i in range(n): O.muro((cx+np.cos(a[i])*r,cy+np.sin(a[i])*r*ry),(cx+np.cos(a[i+1])*r,cy+np.sin(a[i+1])*r*ry),z,hh,g,roto,True,zf)
# Palacio Caído
cx,cy=S_['pal']; z=zt(cx,cy)
corro(cx,cy,58,z,38,26,4.5,.12); corro(cx,cy,55,z+2,46,26,3.,.45); corro(cx,cy,34,z,26,16,3.,.4); O.cil((cx,cy,z-2),54,16,40); O.cil((cx,cy,z+12),30,9,30)
for i in range(26): a=i*2*np.pi/26; O.columna(cx+np.cos(a)*63,cy+np.sin(a)*63,z,30,2.)
for i in range(9): a=i*2*np.pi/9+.2; O.torre(cx+np.cos(a)*84,cy+np.sin(a)*80,zt(cx+np.cos(a)*84,cy+np.sin(a)*80),19,R.uniform(26,62),a)
corro(cx,cy,104,z,15,30,3.,.5,zf=zt); suelto(cx,cy,95,210,26)
# Templo Ancestral
cx,cy=S_['tem']; z=zt(cx,cy)
for r,hh in ((62,20),(50,30),(38,42)): corro(cx,cy,r,z,hh,int(r/3),4.,.15)
O.cil((cx,cy,z-2),60,12,44); O.cil((cx,cy,z+8),46,14,40); O.cil((cx,cy,z+20),33,12,36)
for i in range(14): a=i*2*np.pi/14; r=38 if i%2 else 27; O.torre(cx+np.cos(a)*r,cy+np.sin(a)*r,z+20,16 if i%2 else 18,R.uniform(52,84) if i%2 else R.uniform(88,138),a)
for a in (1.9,2.6,.5,1.25): O.torre(cx+np.cos(a)*44,cy+np.sin(a)*44,z+10,24,R.uniform(95,150),a)
for i in range(20): a=i*2*np.pi/20; O.torre(cx+np.cos(a)*60,cy+np.sin(a)*60,z,14,R.uniform(26,58),a)
for r in (88,112,140,170,205,245,290,330):
    n=int(r/5.); a=np.linspace(0,2*np.pi,n+1)
    for i in range(n):
        if R.random()<(.20 if r<180 else .45): continue
        p=(cx+np.cos(a[i])*r,cy+np.sin(a[i])*r*.93); q=(cx+np.cos(a[i+1])*r,cy+np.sin(a[i+1])*r*.93); O.muro(p,q,0,R.uniform(9,19),3.,.3,True,zt)
        if R.random()<.5: O.torre(*p,zt(*p),R.uniform(11,20),R.uniform(20,58),a[i])
# la gran escalinata, del sur a la puerta
for i in range(60):
    u=i/59; y=cy-300+u*240; O.caja((cx+14,y,max(zt(cx+14,y),100+u*160)-2),(18,5,7))
# Anfiteatro
cx,cy=S_['anf']; z=zt(cx,cy)
for k in range(9): r=40+k*5.2; O.aro((cx,cy,z-3+k*2.9),r,3.,1.6+k*1.3,((1,0,0),(0,.8,0)),n=70)
for r,hh,z0 in ((88,13,0),(88,12,13),(88,11,25)): corro(cx,cy,r,z+z0,hh,44,4.,.10 if z0<20 else .5,*((0,2*np.pi) if z0<13 else ((.5,5.6) if z0<20 else (1.,4.4))),ry=.8)
for i in range(44): a=i*2*np.pi/44; O.caja((cx+np.cos(a)*92,cy+np.sin(a)*74,z+14),(4,3,30 if .5<a<5.6 else 14),a)
suelto(cx,cy,110,190,16,(7,13),(7,20))
# Ruinas Antiguas: una ciudad en cuadrícula
cx,cy=S_['rui']
for i in range(-5,6):
    for j in range(-5,6):
        x=cx+i*31+R.uniform(-5,5)+j*6; y=cy+j*29+R.uniform(-5,5)
        if np.hypot(i,j)>5.3 or R.random()<.16 or h[int(y),int(x)]<20: continue
        c=1-np.hypot(i,j)/6.5
        if R.random()<.62: O.torre(x,y,zt(x,y),R.uniform(13,22),R.uniform(12,24)+c*R.uniform(8,44),.2)
        else:
            w=R.uniform(18,26)
            for a,b in (((-1,-1),(1,-1)),((1,-1),(1,1)),((1,1),(-1,1)),((-1,1),(-1,-1))): O.muro((x+a[0]*w/2,y+a[1]*w/2),(x+b[0]*w/2,y+b[1]*w/2),0,R.uniform(8,20),2.4,.4,True,zt)
suelto(cx,cy,170,260,20)
# restos por toda la isla, puentes y acueductos
for c,r,n in (((330,880),90,13),((780,640),80,10),((1200,1080),110,16),((1180,720),90,12),((800,1000),80,10),((1120,470),70,9),((1000,1270),90,10),((720,500),60,6),((330,720),60,7),((1230,470),70,6),((880,1130),70,7)): suelto(*c,0,r,n)
for c,r,n in (((420,1000),80,11),((250,800),70,8),((560,340),80,9),((880,500),60,8),((1160,620),60,7),((1280,880),70,9),((1040,1180),80,9),((720,880),70,9),((300,560),70,7),((640,1010),60,7),((1080,760),60,8),((930,790),60,8)): suelto(*c,0,r,n,(9,18),(10,44))
O.puente((660,1130),(905,1030),172,zt,24); O.puente((1085,905),(1235,760),150,zt,22); O.puente((690,760),(880,670),112,zt,22); O.puente((1110,1010),(1330,1020),168,zt,26); O.puente((560,700),(530,770),118,zt,18)
for cx,cy,r in ((1385,655,52),(1455,560,70)):                       # desierto: cosos medio enterrados
    z=zt(cx,cy)
    for k in range(6): O.aro((cx,cy,z-2+k*3.2),r-15+k*4.2,2.4,1.9,((1,0,0),(0,.92,0)),.3 if k>3 else 0,5.3 if k>3 else 2*np.pi,60)
    corro(cx,cy,r+9,z,17,34,3.,.5,ry=.92)
    for i in range(20): a=i*2*np.pi/20; O.caja((cx+np.cos(a)*(r+11),cy+np.sin(a)*(r+11)*.92,z+9),(5,3,R.uniform(12,28)),a)
suelto(1420,600,95,190,12,(8,14),(6,20))
ca,sa=np.cos(.16),np.sin(.16); ej=((ca,0,sa),(0,1,0)); cz=zt(*S_['tem'])+118
O.aro((1000,985,cz),172,9.,2.2,ej,-2.2,3.35,150); O.aro((1000,985,cz+2.6),180,1.2,2.4,ej,-2.2,3.35,150); O.aro((1000,985,cz+2.6),164,1.2,2.4,ej,-2.2,3.35,150)
for i in range(30): a=-2.2+5.5*i/29; O.aro((1000,985,cz-2.6),172,8.,1.6,ej,a,a+.03,1)
ce=(1275,1325,118); O.aro(ce,128,8.5,10,((.94,-.34,0),(0,0,1)),-.25,np.pi*1.02,70); O.aro(ce,116,2.,7,((.94,-.34,0),(0,0,1)),0.,np.pi,70)      # el gran aro partido
for i in range(14): a=i/13*np.pi; O.caja((ce[0]+np.cos(a)*.94*128,ce[1]-np.cos(a)*.34*128,ce[2]+np.sin(a)*128),(20,26,7),-.34)
M=N('obra'); g=M.n('ShaderNodeNewGeometry'); P=g.outputs['Position']; nz=M.n('ShaderNodeSeparateXYZ'); M.c(g.outputs['Normal'],nz.inputs[0]); gr=M.ruido(P,.13,8.,.7); pz=M.n('ShaderNodeSeparateXYZ'); M.c(P,pz.inputs[0])
pie=M.mix(.72,(.40,.335,.255),M.mix(1.,M.foto(P,'white_sandstone_blocks_02',16),(1.0,.86,.68),'MULTIPLY')); pie=M.mix(M.rampa(gr,.44,.72),pie,(.155,.125,.092)); mus=M.mat('MULTIPLY',M.rampa(nz.outputs[2],.2,.8),M.rampa(gr,.44,.58)); mus=M.mat('MAXIMUM',mus,M.mat('MULTIPLY',M.rampa(M.ruido(P,.06,7.,.72),.55,.63),.85)); des=M.rampa(pz.outputs[0],1290.,1370.)
pie=M.mix(.9 if VI else 0.,pie,M.mix(1.,pie,(.56,.64,.76),'MULTIPLY')); pie=M.mix(M.mat('MULTIPLY',mus,M.mat('SUBTRACT',1.,des)),pie,(.028,.054,.015) if VI else (.050,.075,.020)); pie=M.mix(M.mat('MULTIPLY',des,.5),pie,(.42,.22,.12)); piel(M,pie,.9,gr,.7,.9)
v,f=O.datos(); malla('obra',v,f,M.m); print('obra',len(f),time.time()-t0)
# ---------------------------------------------------------------- bosque
def blob(sem,n=3):
    r=np.random.default_rng(sem); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=1); b=bpy.context.object; v=np.zeros(len(b.data.vertices)*3); b.data.vertices.foreach_get('co',v); v=v.reshape(-1,3); fs=np.array([p.vertices[:] for p in b.data.polygons]); bpy.data.objects.remove(b)
    V,F=[],[]; k=0
    for i in range(7):
        c=np.array([*r.normal(0,.42,2),r.uniform(.55,1.35)]) if i else np.array([0,0,1.]); e=r.uniform(.36,.62)
        w=v*e*(1+.34*(np.sin(v[:,[0]]*9+i)*np.sin(v[:,[1]]*8+i*2)*np.sin(v[:,[2]]*9))+r.normal(0,.10,(len(v),1))); w[:,2]*=.8; V.append(w+c); F.append(fs+k); k+=len(v)
    return np.concatenate(V),np.concatenate(F)
L=N('hoja'); oi=L.n('ShaderNodeObjectInfo'); g=L.n('ShaderNodeNewGeometry'); c=L.mix(oi.outputs['Random'],(.012,.026,.009),(.050,.066,.022)); c=L.mix(L.rampa(L.ruido(g.outputs['Position'],.9,4.,.7),.4,.7),c,(.070,.078,.028)); piel(L,c,.85)
col=bpy.data.collections.new('arboles')
for i in range(4): v,f=blob(i); o=malla(f'arb{i}',v,f,L.m); sc.collection.objects.unlink(o); col.objects.link(o)
if VI:
    for o in list(col.objects): col.objects.unlink(o)
    for m_,al in (('island_tree_02',1.),('tree_small_02',1.),('island_tree_01',1.),('shrub_02',2.2)):
        ya=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=__import__('os').path.abspath(f'mod/{m_}/{m_}.gltf')); nu=[o for o in bpy.data.objects if o not in ya and o.type=='MESH']
        bpy.ops.object.select_all(action='DESELECT')
        for o in nu: o.select_set(True)
        bpy.context.view_layer.objects.active=nu[0]
        if len(nu)>1: bpy.ops.object.join()
        o=bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); hz_=max(o.dimensions.z,.1); o.data.transform(__import__('mathutils').Matrix.Scale(2.1*al/hz_*(.55 if 'shrub' in m_ else 1),4)); print(m_,len(o.data.polygons),o.dimensions[:])
        for c in list(o.users_collection): c.objects.unlink(o)
        col.objects.link(o)
n=int(A.get('arb',210000 if VI else 150000)); px=rg.uniform(4,W-5,n*6); py=rg.uniform(4,H-5,n*6); I=(py.astype(int),px.astype(int)); pen=np.hypot(GX,GY)
den=ss(.43,.60,D['hum'])*.95+.10; oc=np.zeros((H,W),bool); ob=np.concatenate(O.v); q=(ob[:,0]>0)&(ob[:,0]<W-1)&(ob[:,1]>0)&(ob[:,1]<H-1); oc[ob[q,1].astype(int),ob[q,0].astype(int)]=True; oc=nd.binary_dilation(oc,iterations=3)
ok=(h[I]>24)&(pen[I]<(2.2 if VI else 1.05))&(D['mr'][I]<.16)&(D['md'][I]<.25)&(D['rio'][I]<.1)&(sen[I]<.3)&~oc[I]&~((D['lag'][I]<150)&(h[I]<LAGO+2))&(rg.random(n*6)<den[I]*(1-pis[I]*.9)); px,py=px[ok][:n],py[ok][:n]; pz=h[py.astype(int),px.astype(int)]
if VI:
    ov,of=O.datos(); tr_=ov[of[:,[0,1,2]]]; nn_=np.cross(tr_[:,1]-tr_[:,0],ov[of[:,3]]-tr_[:,0]); ar=np.linalg.norm(nn_,axis=1); arr=(nn_[:,2]>.8*ar)&(ar>6)
    fa=np.flatnonzero(arr); fa=rg.choice(fa,int(A.get('matas',170000)),p=ar[fa]/ar[fa].sum()); u_,v_=rg.random(len(fa)),rg.random(len(fa)); Q=ov[of[fa]]; pq=Q[:,0]+(Q[:,1]-Q[:,0])*u_[:,None]+(Q[:,3]-Q[:,0])*v_[:,None]
    px=np.concatenate([px,pq[:,0]]); py=np.concatenate([py,pq[:,1]]); pz=np.concatenate([pz,pq[:,2]+.5]); print('matas',len(fa))
if VI:
    ojo_=[float(q) for q in A['vistas'].split(';')[0].split(',')]; le=np.hypot(px-ojo_[0],py-ojo_[1])>42; fa=fa[le[len(px)-len(fa):]]; px,py,pz=px[le],py[le],pz[le]
m=bpy.data.meshes.new('pts'); m.vertices.add(len(px)); m.vertices.foreach_set('co',np.stack([px,py,pz-.6],1).astype('f4').ravel()); es=m.attributes.new('es','FLOAT','POINT'); es.data.foreach_set('value',(rg.lognormal(1.05,.38,len(px))*(np.r_[np.ones(len(px)-len(fa)),np.full(len(fa),.42)] if VI else 1.)).astype('f4')); bo=bpy.data.objects.new('bosque',m); sc.collection.objects.link(bo)
gn=bpy.data.node_groups.new('siembra','GeometryNodeTree'); gn.interface.new_socket('G',in_out='INPUT',socket_type='NodeSocketGeometry'); gn.interface.new_socket('G',in_out='OUTPUT',socket_type='NodeSocketGeometry'); nn=gn.nodes; gi=nn.new('NodeGroupInput'); go=nn.new('NodeGroupOutput'); ip=nn.new('GeometryNodeInstanceOnPoints'); ci=nn.new('GeometryNodeCollectionInfo'); ci.inputs[0].default_value=col; ci.inputs['Separate Children'].default_value=True; ci.inputs['Reset Children'].default_value=True; na=nn.new('GeometryNodeInputNamedAttribute'); na.data_type='FLOAT'; na.inputs[0].default_value='es'; rv=nn.new('FunctionNodeRandomValue'); rv.data_type='FLOAT_VECTOR'; rv.inputs[1].default_value=(0.12 if VI else 0,0.12 if VI else 0,6.28)
lk=gn.links.new; lk(gi.outputs[0],ip.inputs['Points']); lk(ci.outputs[0],ip.inputs['Instance']); ip.inputs['Pick Instance'].default_value=True; lk(na.outputs[0],ip.inputs['Scale']); lk(rv.outputs[0],ip.inputs['Rotation']); lk(ip.outputs[0],go.inputs[0]); bo.modifiers.new('s','NODES').node_group=gn; print('árboles',len(px),time.time()-t0)
# rocas que flotan junto al aro, farallones en el mar y los cristales de las Cuevas
def piedra(c,t,sem,abajo=False):
    r=np.random.default_rng(sem); bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5,radius=1); b=bpy.context.object; v=np.zeros(len(b.data.vertices)*3); b.data.vertices.foreach_get('co',v); v=v.reshape(-1,3); fs=np.array([p.vertices[:] for p in b.data.polygons]); bpy.data.objects.remove(b); k=r.normal(0,1,(24,3))*np.linspace(1.5,9,24)[:,None]; am=.34/np.linspace(1.,7,24)
    e=sum(a*np.sin(v@w+r.uniform(0,6)) for a,w in zip(am,k)); v=v*(1+e[:,None]*.8); 
    if abajo: v[:,2]=np.where(v[:,2]>0,v[:,2]*.28,v[:,2]*1.5); q=np.clip(1+v[:,2]*.42,.12,1); v[:,0]*=q; v[:,1]*=q
    return v*np.array(t)+np.array(c),fs
PV,PF=[],[]; k=0
for i,(c,t) in enumerate([((1420,1260,330),(30,26,40)),((1500,1180,262),(18,17,27)),((1560,1290,385),(40,34,56)),((1150,1330,300),(20,18,28)),((1640,1200,330),(15,13,22)),((1350,1390,390),(22,20,30)),((860,1330,330),(15,14,20)),((760,1250,430),(26,22,34)),((1130,800,470),(34,30,48)),((1210,700,420),(17,16,26)),((820,900,500),(13,12,20)),((900,1130,520),(18,16,27)),((1060,700,380),(12,11,18))]): v,f=piedra(c,t,i+40,True); PV.append(v);PF.append(f+k);k+=len(v)
malla('flota',np.concatenate(PV),np.concatenate(PF),T.m,True,{'zona':np.tile([0,0,0,1.],(k,1)),'zona2':np.tile([0,1.,0,1],(k,1))})
PV,PF=[],[]; k=0
for i in range(46):
    a=rg.uniform(0,2*np.pi); x,y=1000+np.cos(a)*rg.uniform(780,1020),740+np.sin(a)*rg.uniform(560,760); 
    if 0<x<W and 0<y<H and h[int(y),int(x)]>-8: continue
    e=rg.lognormal(2.5,.6); v,f=piedra((x,y,-2),(e,e*rg.uniform(.7,1.3),e*rg.uniform(.8,2.)),i+90); PV.append(v);PF.append(f+k);k+=len(v)
malla('islotes',np.concatenate(PV),np.concatenate(PF),T.m,True,{'zona':np.tile([0,0,0,1.],(k,1)),'zona2':np.tile([0,1.,0,1],(k,1))})
def brillo(n,c,f): m=N(n); e=m.n('ShaderNodeEmission'); e.inputs[0].default_value=(*c,1); e.inputs[1].default_value=f; m.c(e.outputs[0],m.o.inputs[0]); return m.m
V=Obra(3); cx,cy=S_['cue']
for i in range(70): a=V.r.uniform(0,6.28); r=V.r.uniform(4,72); x,y=cx+np.cos(a)*r,cy+np.sin(a)*r; hh=V.r.uniform(7,30)*(1-r/110); V.caja((x,y,zt(x,y)+hh*.3),(hh*.2,hh*.2,hh),a,.05,V.r.uniform(-.5,.5))
v,f=V.datos(); malla('cristal',v,f,brillo('cristal',(.42,.08,1.),7.))
V=Obra(4); z=zt(*S_['tem']); V.cil((S_['tem'][0],S_['tem'][1]-34,z+33),8,1.,24); V.aro((S_['tem'][0],S_['tem'][1],z+33.4),29,.9,.6,((1,0,0),(0,1,0))); V.aro((S_['tem'][0],S_['tem'][1],z+1.2),68,.7,.7,((1,0,0),(0,1,0))); v,f=V.datos(); malla('fuego',v,f,brillo('oro',(1.,.50,.14),9.))
def foco(p,c,e,r): l=bpy.data.lights.new('f','POINT'); l.color=c; l.energy=e; l.shadow_soft_size=r; o=bpy.data.objects.new('f',l); o.location=p; sc.collection.objects.link(o)
foco((1000,925,z+46),(1.,.55,.20),1.5e5,9); foco((1000,985,z+150),(1.,.60,.24),2.2e5,6); foco((cx,cy,zt(cx,cy)+30),(.5,.14,1.),1.6e6,10); foco((cx-30,cy-50,zt(cx-30,cy-50)+22),(.55,.16,1.),7e5,8)
# ---------------------------------------------------------------- luz y cámara
sol=bpy.data.lights.new('sol','SUN'); sol.energy=5.4; sol.angle=.012; sol.color=(1.,.76,.52); so=bpy.data.objects.new('sol',sol); so.rotation_euler=Vector((-.86,.06,.44)).to_track_quat('Z','Y').to_euler(); sc.collection.objects.link(so)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; bg=[q for q in w.node_tree.nodes if q.type=='BACKGROUND'][0]; bg.inputs[0].default_value=(.17,.28,.52,1); bg.inputs[1].default_value=.80
cam=bpy.data.cameras.new('c'); cam.lens=43; cam.clip_end=9e4; co=bpy.data.objects.new('c',cam); co.location=(1010,-1090,1240); co.rotation_euler=(Vector((1000,735,60))-co.location).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(co); sc.camera=co
sc.render.engine='CYCLES'; cy_=sc.cycles; cy_.device='CPU'; cy_.samples=SP; cy_.use_adaptive_sampling=True; cy_.adaptive_threshold=.03; cy_.max_bounces=5; cy_.diffuse_bounces=2; cy_.glossy_bounces=2; cy_.transparent_max_bounces=10; cy_.use_denoising=True; cy_.caustics_reflective=False; cy_.caustics_refractive=False
sc.render.resolution_x=RX; sc.render.resolution_y=RX*9//16; sc.render.use_persistent_data=False; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.view_settings.exposure=.5
vl=sc.view_layers[0]; vl.use_pass_z=True
im=sc.render.image_settings; 
try: im.media_type='MULTI_LAYER_IMAGE'
except Exception: pass
im.file_format='OPEN_EXR_MULTILAYER'; im.color_depth='16'; sc.render.filepath=__import__('os').path.abspath(OUT+'.exr')
import json; from bpy_extras.object_utils import world_to_camera_view as wc
bpy.context.view_layer.update(); json.dump({k:[round(wc(sc,co,Vector((x,y,zt(x,y)+10)))[i],4) for i in range(2)] for k,(x,y) in S_.items()},open('sitios.json','w')); M_=co.matrix_world; json.dump({'m':[list(r) for r in M_],'lens':cam.lens,'sw':cam.sensor_width},open('cam.json','w'))
if 'vistas' in A:
    sc.render.resolution_x=RX; sc.render.resolution_y=RX*9//16; cam.lens=26
    wn=w.node_tree; et=wn.nodes.new('ShaderNodeTexEnvironment'); et.image=bpy.data.images.load(__import__('os').path.abspath(A.get('cielo','cielo2.hdr'))); mp=wn.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1,-1,1); tc=wn.nodes.new('ShaderNodeTexCoord'); wn.links.new(tc.outputs['Generated'],mp.inputs[0]); wn.links.new(mp.outputs[0],et.inputs[0]); wn.links.new(et.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=float(A.get('luz',1.)); sc.view_settings.exposure=0.
    # el sol entra por la derecha; el cielo va en espejo y gira con la vista para que las nubes grandes queden detrás del Templo
    lado=float(A.get('lado',88)); ele=math.radians(float(A.get('ele',24)))
    for i,l in enumerate(A['vistas'].split(';')):
        x,y,al,tx,ty,tz=[float(q) for q in l.split(',')]; va=math.atan2(ty-y,tx-x); sa_=va-math.radians(lado); ds=Vector((math.cos(sa_)*math.cos(ele),math.sin(sa_)*math.cos(ele),math.sin(ele)))
        mp.inputs['Rotation'].default_value=(0,0,va+math.radians(131.4-float(A.get('nubes',54)))); so.rotation_euler=ds.to_track_quat('Z','Y').to_euler(); sol.energy=float(A.get('sol',5.5)); sol.color=(1.,.86,.70); cam.lens=float(A.get('lente',24)); zz=max(zt(x,y),2)+al; co.location=(x,y,zz); co.rotation_euler=(Vector((tx,ty,tz))-co.location).to_track_quat('-Z','Y').to_euler(); cam.clip_start=.3
        if 'gsol' in A:                                 # el sol lo pone el propio cielo escaneado, en el rumbo que se le diga (para casar con las sombras de las Ruinas)
            gs=math.radians(float(A['gsol'])); mp.inputs['Scale'].default_value=(1,1,1); mp.inputs['Rotation'].default_value=(0,0,math.radians(325.8)-gs); sol.energy=0.; ds=Vector((math.cos(gs)*math.cos(ele),math.sin(gs)*math.cos(ele),math.sin(ele)))
        PN=None
        if 'pan' in A:                                  # trozo de esfera: lon0,lon1,lat0,lat1 en grados, mirando al horizonte
            PN=[math.radians(float(q)) for q in A['pan'].split(',')]; cam.type='PANO'; cam.panorama_type='EQUIRECTANGULAR'; cam.longitude_min,cam.longitude_max,cam.latitude_min,cam.latitude_max=PN
            co.rotation_euler=(math.pi/2,0,va-math.pi/2); sc.render.resolution_y=int(round(RX*(PN[3]-PN[2])/(PN[1]-PN[0])))
        sc.render.filepath=__import__('os').path.abspath(f'{OUT}{i}.exr'); bpy.context.view_layer.update(); json.dump({'m':[list(r) for r in co.matrix_world],'lens':cam.lens,'sw':cam.sensor_width,'sol':list(ds),'pan':PN},open(f'cam_{OUT}{i}.json','w')); bpy.ops.render.render(write_still=True); print('VISTA',i,zz,time.time()-t0)
    sys.exit()
print('a render',time.time()-t0); bpy.ops.render.render(write_still=True); print('LISTO',time.time()-t0)
