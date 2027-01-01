# PRENDA 4 · cuero duro y metal: cinturones, hebilla, bolsas, brazales grabados, hombreras con insignia y manos
exec(open('ny/sastre.py').read()); exec(open('ny/r_base.py').read().split("# jubón:")[0].split("# brazo:")[1].join(['#','']))
B=capas(('base',['jubon','corpino_a','corpino_b']),('falda',['falda','faldar_d','faldar_d2','faldar_i','faldon','fajin0','fajin1'])); BB=[bvh(*c) for c in B[1:]]+[BT]      # sin las mangas: si no, el cinturón rodea también las muñecas
def cinto(n,fz,an,dr,mat,A=None,k=(8,420),hueco=None,sobre=BB):     # correa que rodea lo que haya debajo, sin hundirse en los pliegues
    A=np.linspace(0,2*np.pi,k[1],endpoint=False) if A is None else A; cer=abs(A[-1]-A[0])>6.2; Zc=np.array([fz(a) for a in A]); r=np.stack([[radio(a,z+d,sobre) for d in (-an*.45,0,an*.45)] for a,z in zip(A,Zc)]).max(1); m='wrap' if cer else 'nearest'; r=nd.gaussian_filter1d(nd.maximum_filter1d(r,15,mode=m),9,mode=m)+dr
    y=np.linspace(-.5,.5,k[0]); P=np.stack([polar(A,r,Zc+q*an) for q in y]); v,f,U=rejilla(P,3,cer); mete(n,mat,v,f,.0055,b=np.minimum(U[:,0],1-U[:,0])*an if cer else None); return A,r,Zc
A,r,Zc=cinto('cinturon',lambda a:1.048-.006*math.cos(a),.066,.005,'cuero'); ci=lambda a:(np.interp(a%(2*np.pi),A,r),1.048-.006*math.cos(a)); BB.append(bvh(SAL['lig|cinturon|v'],SAL['lig|cinturon|f']))
def caja(n,mat,c,t,R,bis=.006,inf=0.):   # caja de cuero o metal con cantos redondos; inf = lo abombada que está
    q=np.linspace(-1,1,15); P=[];Q=[];k=0
    for ax in range(3):
        for s in (-1,1): g=np.meshgrid(q,q,indexing='ij'); p=np.empty((15,15,3)); p[...,ax]=s; p[...,(ax+1)%3]=g[0]; p[...,(ax+2)%3]=g[1]; i=np.arange(225).reshape(15,15)+k; w=np.stack([i[:-1,:-1],i[1:,:-1],i[1:,1:],i[:-1,1:]],-1).reshape(-1,4); P.append(p.reshape(-1,3)); Q.append(w if s>0 else w[:,::-1]); k+=225
    p=np.concatenate(P); f=tri(np.concatenate(Q)); h=np.array(t)/2; x=p*h; cl=np.clip(x,-(h-bis),h-bis); d=x-cl; L=np.linalg.norm(d,axis=1); x=np.where((L>1e-9)[:,None],cl+d/np.maximum(L,1e-9)[:,None]*np.minimum(bis,np.maximum(L,0))[:,None]*1.0,x); x+=p*np.array([1,1,.6])*inf*np.prod(np.cos(np.clip(np.sort(np.abs(p),1)[:,:2],0,1)*1.35),1)[:,None]; v=x@np.array(R).T+np.array(c); b=np.full(len(v),.2); e=np.sort(np.abs(p)*h,1); SAL[f'{n}|{mat}|v']=v.astype('f4'); SAL[f'{n}|{mat}|f']=f.astype('i4'); SAL[f'{n}|{mat}|b']=(np.sort(h-np.abs(x),1)[:,1]).clip(0,.2).astype('f4')
def marco(a,z=None,inc=0.,gi=0.): s_,c_=math.sin(a),math.cos(a); R=np.array([[c_,s_,0],[s_,-c_,0],[0,0,1.]]).T; R=np.stack([[c_,s_,0],[-s_,c_,0],[0,0,1.]],1); I=np.array([[1,0,0],[0,math.cos(inc),-math.sin(inc)],[0,math.sin(inc),math.cos(inc)]]); G=np.array([[math.cos(gi),0,math.sin(gi)],[0,1,0],[-math.sin(gi),0,math.cos(gi)]]); return R@I@G
def en(a,r,z): return np.array([math.sin(a)*r,float(ejey(z))-math.cos(a)*r,z])
def hebilla(n,a,r,z,w,h,g,gi=0.):
    R=marco(a,gi=gi); c=en(a,r,z)
    for k,(x,y,tx,ty) in enumerate(((0,h/2,w+g,g),(0,-h/2,w+g,g),(-w/2,0,g,h-g),(w/2,0,g,h-g),(w*.02,0,w*.92,g*.55))): caja(f'{n}{k}','laton',c+R@np.array([x,0 if k<4 else -.003,y]),(tx,g*.85,ty),R,g*.28)
r0,z0=ci(.10); hebilla('heb',.10,r0+.0095,z0,.074,.088,.0115)
for k,a in enumerate(list(np.arange(.62,6.0,.36))): r1,z1=ci(a); R=marco(a); [caja(f'rem{k}{s}','laton',en(a,r1+.0062,z1+s*.021),(.0075,.005,.0075),R,.0024) for s in (-1,1)]
for k,a in enumerate((.42,-.55,1.9,-2.1)): r1,z1=ci(a); caja(f'trab{k}','cuero2',en(a,r1+.004,z1),(.020,.012,.080),marco(a),.004)
# segunda correa, cruzada desde la hebilla a la cadera derecha, y la que lleva la bolsa
A2=np.linspace(.30,-2.3,170); fz2=lambda a: float(np.interp(-a,[-.30,.1,.6,1.1,1.6,2.3],[1.03,.995,.935,.885,.895,1.0])); A2,r2,z2=cinto('cinta2',fz2,.040,.010,'cuero',A2,(6,170)); i=70; hebilla('hebb',A2[i],r2[i]+.008,z2[i],.044,.056,.0085,gi=.30)
A3=np.linspace(.55,2.75,140); fz3=lambda a: float(np.interp(a,[.55,1.2,1.7,2.75],[1.02,.955,.945,1.03])); cinto('cinta3',fz3,.032,.010,'cuero2',A3,(6,140))
# bolsas: una grande de excavadora a su izquierda, dos chicas
def bolsa(n,a,z,t,r,gi=0.,rico=True):
    R=marco(a,inc=-.05,gi=gi); c=en(a,r+t[1]/2,z); caja(n,'cuero',c,t,R,.013,.012); w,g,h=t; L=lambda x,y,q:c+R@np.array([x,y,q])
    caja(n+'_tapa','cuero2',L(0,-.006,h*.24),(w*1.05,g*1.06,h*.56),R,.012,.010); caja(n+'_canto','ribete',L(0,-.006,-h*.045),(w*1.07,g*1.09,.010),R,.003)
    for s in ((-.27,.27) if rico else (0,)): caja(f'{n}_c{s}','cuero',L(w*s,-g*.56-.004,-h*.02),(.020,.007,h*.86),R,.0026); caja(f'{n}_h{s}','laton',L(w*s,-g*.56-.010,-h*.10),(.029,.007,.024),R,.0024)
    if rico: [caja(f'{n}_e{i}{j}','laton',L(i*w*.47,-g*.45,j*h*.44),(.022,.020,.022),R,.005) for i in (-1,1) for j in (-1,)]
bolsa('bolsa',2.02,.915,(.130,.075,.170),radio(2.02,.93,BB)+.004,.03); bolsa('bolsa2',1.28,.965,(.072,.040,.092),radio(1.28,.96,BB)+.003,-.03,False); bolsa('bolsa3',-2.45,.965,(.105,.060,.110),radio(-2.45,.97,BB)+.004,.0,False)
# brazales: del codo a la muñeca, en pico, con canto dorado, líneas grabadas y tres correas
JU=bvh(SAL.get('x',B[0][0]),B[0][1])
for l in 'lr':
    a,b,c=eje(l); so=1. if l=='l' else -1.; d=c-b; L=np.linalg.norm(d); d/=L; e1=np.array([so,0,0.]); e1-=d*(e1@d); e1/=np.linalg.norm(e1); e2=np.cross(d,e1); 
    if e2[1]>0: e2=-e2
    ph=np.linspace(0,2*np.pi,72,endpoint=False); S=np.linspace(.02,1.02,40); Rr=np.array([[ (lambda h: h[3] if h[0] is not None else .035)(JU.ray_cast(Vector(b+d*L*s),Vector(e1*math.cos(p)+e2*math.sin(p)),.12)) for p in ph] for s in S]); Rr=nd.gaussian_filter(nd.maximum_filter(Rr,(5,5),mode=('nearest','wrap')),(2.,2.5),mode=('nearest','wrap'))
    def tubo(dr): return np.stack([b+d*L*s+(e1[None]*np.cos(ph)[:,None]+e2[None]*np.sin(ph)[:,None])*(Rr[i]+dr)[:,None] for i,s in enumerate(S)])
    v,f,U=rejilla(tubo(.005),4,True); s=S[0]+U[:,0]*(S[-1]-S[0]); fi=U[:,1]*2*np.pi; cu_=(s-(.40-.30*np.clip(np.cos(fi),-1,1)**3*(np.cos(fi)>0)))*L; c_=np.minimum(cu_,(.95-s)*L); v,f,x=corta(v,f,c_,np.c_[s,fi]); s,fi=x.T; b_=borde(v,f); fi=np.angle(np.exp(1j*fi)); g=.0022*(np.exp(-((b_-.021)/.0013)**2)+np.exp(-((b_-.027)/.0013)**2))*(np.abs(fi)<1.6)+.003*np.exp(-(fi/.10)**2)*ss(.02,.04,b_); mete('brazal_'+l,'cuero_az',v,f,.005,b=b_,alza=g,rib=(.011,'laton',.0026))
    for k,t in enumerate((.47,.64,.82)): v,f,U=rejilla(tubo(.0140),4,True); s=S[0]+U[:,0]*(S[-1]-S[0]); z_=(s-t)*L+.006*np.cos(U[:,1]*2*np.pi); m=.0085-np.abs(z_); fi=np.angle(np.exp(1j*U[:,1]*2*np.pi)); v,f,_=corta(v,f,np.minimum(m,(np.abs(fi)-.62)*.04)); mete(f'correa{k}_{l}','cuero2',v,f,.003)
    v,f,U=rejilla(tubo(.006),4,True); s=S[0]+U[:,0]*(S[-1]-S[0]); v,f,_=corta(v,f,.010-np.abs((s-.985)*L)); mete('puno_'+l,'ribete',v,f,.005)
# hombreras sobre la capa: dos láminas de contorno afilado, canto dorado y la insignia
CP=capas(('capa',['capa'])); OB=[bvh(*CP[0]),JU]; VB=capas(('base',['jubon']))
for l in 'lr':
    so=1. if l=='l' else -1.; a=eje(l)[0]; c=a+np.array([-so*.020,.004,-.022]); ez=np.array([so*.86,-.24,.46]); ez/=np.linalg.norm(ez); ab=np.array([so*.35,0,-1.]); ab-=ez*(ab@ez); ab/=np.linalg.norm(ab); la=np.cross(ez,ab)
    th=np.linspace(0,1.45,34); ph=np.linspace(0,2*np.pi,84,endpoint=False); D=np.stack([[ez*math.cos(t)+(ab*math.cos(p)+la*math.sin(p))*math.sin(t) for p in ph] for t in th]); R_=np.zeros(D.shape[:2])
    for i in range(len(th)):
        for j in range(len(ph)):
            q=Vector(D[i,j]); m=.05
            for t in OB: h=t.ray_cast(Vector(c)+q*.34,-q,.33); m=max(m,.34-h[3]) if h[0] is not None else m
            R_[i,j]=m
    R_[0]=R_[0].mean(); R_=nd.gaussian_filter(nd.maximum_filter(R_,(5,7),mode=('nearest','wrap')),(3.,4.),mode=('nearest','wrap')); R_[0]=R_[0].mean()
    for k,(dr,de,esc) in enumerate(((.006,.30,1.),(.0135,-.02,.80))):       # lámina de abajo y lámina de arriba
        v,f,U=rejilla(c+D*(R_+dr)[...,None],4,True); q=v-c; x_=q@ab; y_=q@la; x_=(x_-de*.11); y=np.abs(y_); rad=.098*esc; lim=np.minimum.reduce([rad*.98-x_*1.0-y*.62,rad*.80-y-np.maximum(x_,0)*.10,x_+rad*.78-y*.25,(q@ez)-.02]); v,f,_=corta(v,f,lim); b_=borde(v,f); g=-.0016*(np.exp(-((b_-.019)/.0012)**2))+.0020*np.exp(-((b_-.026)/.002)**2); mete(f'hombrera{k}_{l}','placa',v,f,.005,b=b_,alza=g,rib=(.0085,'laton',.0024),orienta=False) if nor(v,f).dot(ez).mean()>0 else mete(f'hombrera{k}_{l}','placa',v,f[:,::-1],.005,b=b_,alza=g,rib=(.0085,'laton',.0024),orienta=False)
    p=c+ez*(R_[0,0]+.020); q_=Vector(ez).to_track_quat('Z','Y').to_matrix()
    for r,g_,m_,nm,dz in ((.027,.009,'laton','marco',0),(.0205,.012,'luz','luz',.0015)): bpy.ops.mesh.primitive_cylinder_add(vertices=6,radius=r,depth=g_); e=bpy.context.object; mod(e,'BEVEL',width=.0022,segments=3); e.data.calc_loop_triangles(); v=verts(e)@np.array(q_).T+p+ez*dz; SAL[f'{nm}_{l}|{m_}|v']=v.astype('f4'); SAL[f'{nm}_{l}|{m_}|f']=np.array([t.vertices[:] for t in e.data.loop_triangles],'i4'); SAL[f'{nm}_{l}|{m_}|b']=np.full(len(v),.2,'f4')
# manos
guarda('cosas')
