# PRENDA 1 · lo que va pegado: calzas, botas altas, jubón de cuero y el corpiño de lino cruzado
exec(open('ny/sastre.py').read())
# brazo: coordenadas a lo largo y alrededor
def eje(lado):
    a,b,c=[np.array(HU[h+'_'+lado][0]) for h in ('upperarm','lowerarm','hand')]; return a,b,c
def brazo_sf(v,lado):
    a,b,c=eje(lado); d1=b-a; L1=np.linalg.norm(d1); d1/=L1; d2=c-b; L2=np.linalg.norm(d2); d2/=L2; s1=(v-a)@d1; s2=(v-b)@d2; s=np.where(s2>0,L1+s2,np.minimum(s1,L1)); D=np.where((s2>0)[:,None],d2,d1); O=np.where((s2>0)[:,None],b,a); q=v-O; q=q-D*(q*D).sum(1)[:,None]; fu=np.array([1. if lado=='l' else -1.,0,0]); fr=np.array([0,-1.,0]); return s,np.arctan2(q@fr,q@fu),L1,L2
# jubón: torso y mangas de cuero fino, con costillas en punta hacia el codo
v,f,x=trozo((V[:,2]>.96)&(V[:,2]<1.555)&(MANO<.9)|((brazo>.3)&(MANO<.9)),2); n=nor(v,f); h=np.full(len(v),.008)
for l in 'lr':
    so=1 if l=='l' else -1; m=(v[:,0]*so>0)&(x[:,0]>.15); s,fi,L1,L2=brazo_sf(v,l); k=(s+.016*np.cos(fi))/.036; p=k-np.floor(k); cost=np.where(p<.86,np.sqrt(np.clip(1-((p-.43)/.47)**2,0,1)),.15); lat=np.exp(-((np.abs(fi)-1.35)/.07)**2); ab=ss(.03,.08,s)*ss(L1+L2+.0,L1+L2-.02,s); pl=.0035*pliegue(s/.05+fi*.25,fi,1.,1.)*np.exp(-((s-L1)/.045)**2)
    h=np.where(m,.0075+ab*(.0040*cost*(1-.6*np.exp(-((s-L1)/.04)**2))-.0030*lat)+pl*ss(.5,2.2,np.abs(fi)),h)
t=x[:,0]<.3; a=ang(v); qz=np.abs(np.sin((v[:,2]*26+a*2.6)*1.6))*np.abs(np.sin((v[:,2]*26-a*2.6)*1.6)); h=np.where(t,.008+.0016*qz**.35,h); v=v+n*h[:,None]; c=np.minimum((.55-x[:,1])*.2,np.where(t,v[:,2]-.985,1.)); v,f,_=corta(v,f,c); mete('jubon','manga',v,f,.001,orienta=True)
# calzas
v,f,x=trozo((V[:,2]<1.04)&(V[:,2]>.30)&(brazo<.2),2); n=nor(v,f); z=v[:,2]; r=np.exp(-((z-.50)/.07)**2)+.6*np.exp(-((z-.90)/.05)**2); v=v+n*(.006+.005*r*pliegue(z*26+.5*np.sin(ang(v)*3),ang(v),1.,.4)+.0012*rui(v,.05))[:,None]; mete('calzas','manga',*corta(v,f,z-.33)[:2],.001)
# botas altas: caña con pico, correas y suela
bz=peso(['foot_l','ball_l','foot_r','ball_r','calf_l','calf_r']); v,f,x=trozo((bz>.5)&(V[:,2]<.50),2,12); n=nor(v,f); z=v[:,2]; xc=np.where(v[:,0]>0,1,-1)*np.interp(z,[0,.075,.515],[.178,.176,.145]); yc=np.interp(z,[0,.075,.515],[-.02,-.021,-.05]); fr=np.cos(np.arctan2(v[:,0]-xc,-(v[:,1]-yc)))
h=.014+.004*np.exp(-((z-.13)/.05)**2)*pliegue(z*34+fr*.6,fr,1.)+.005*ss(.030,.022,z); v=v+n*h[:,None]; v[:,2]=np.maximum(v[:,2],.003); c=.405+.045*fr-v[:,2]; v,f,x=corta(v,f,c,np.c_[c]); b=np.where(v[:,2]>.2,borde(v,f,v[:,2]>.2),.2); mete('botas','cuero2',v,f,.002,b=b,rib=(.014,'ribete',.0022))
for k,(z0,an) in enumerate(((.10,.024),(.20,.022),(.30,.022))): n=nor(v,f); cv,cf,_=corta(v+n*.0025,f,an/2-np.abs(v[:,2]-z0-.02*np.cos(np.arctan2(v[:,0]-np.interp(v[:,2],[0,.5],[.178,.145])*np.sign(v[:,0]),-(v[:,1]+.03))))); mete(f'cinchabota{k}','cuero',cv,cf,.0035)
# corpiño de lino: el patrón es el torso ahuecado, sin marcar el cuerpo
v,f,x=trozo((V[:,2]>.86)&(V[:,2]<1.56)&(brazo<.72),1,0); o=obj('c',v,f); v0=v; mod(o,'SMOOTH',factor=.5,iterations=160); v=verts(o); n=nor(v,f); q=v+n*.02
for k,p in enumerate(q):
    h=BA.find_nearest(Vector(p)); dd=(Vector(p)-h[0]).dot(h[1])
    if dd<.0165: q[k]=np.array(h[0]+h[1]*.0165)
fz=(q[:,1]<ejey(q[:,2]))&(np.abs(q[:,0])<.19)&(q[:,2]<1.385); from scipy.interpolate import griddata
gx=np.linspace(-.19,.19,39); gz=np.linspace(.9,1.46,113); MG=tuple(np.meshgrid(gx,gz,indexing='ij')); Yg=griddata(q[fz][:,[0,2]],q[fz][:,1],MG,method='linear'); Yn=griddata(q[fz][:,[0,2]],q[fz][:,1],MG,method='nearest'); Yg=np.where(np.isnan(Yg),Yn,Yg); H_=Yg.copy()
for k in range(len(gz)-2,-1,-1): H_[:,k]=np.minimum(Yg[:,k],H_[:,k+1]+.0020)
H_=nd.gaussian_filter(nd.minimum_filter1d(H_,9,axis=0),(4.,5.)); cz=np.clip((1.38-gz)/.09,0,1)*ss(1.07,1.23,gz); bx=np.clip((.18-np.abs(gx))/.06,0,1); H_=Yg+(H_-Yg)*cz*bx[:,None]; q[fz,1]=np.minimum(q[fz,1],nd.map_coordinates(H_,[(q[fz,0]+.19)/.01,(q[fz,2]-.9)/.005],order=1,mode='nearest'))
o.data.vertices.foreach_set('co',q.astype('f4').ravel()); w=o.data.attributes.new('br','FLOAT','POINT'); w.data.foreach_set('value',x[:,0].astype('f4')); mod(o,'SMOOTH',factor=.5,iterations=18); mod(o,'SUBSURF',levels=1,render_levels=1); q=verts(o); br=np.empty(len(q),'f4'); o.data.attributes['br'].data.foreach_get('value',br); f=tri(np.array([p.vertices[:] for p in o.data.polygons])); bpy.data.objects.remove(o,do_unlink=True)
cin_=.022*np.exp(-((q[:,2]-1.075)/.075)**2)*np.clip(np.abs(q[:,0])/.10,0,1); q[:,0]-=np.sign(q[:,0])*cin_; q[:,1]-=(q[:,1]-ejey(q[:,2]))*.06*np.exp(-((q[:,2]-1.075)/.06)**2); n=nor(q,f); a=ang(q); z=q[:,2]
# arrugas: recogido en el cinturón, tirantes del hombro a la cadera contraria y algo de holgura sobre las caderas
def arruga(sg): d=(a*sg*.55+(z-1.25)*3.4); e=(a*sg*.9-(z-1.25)*2.0); cin=np.exp(-np.clip(z-1.085,0,1)/.075)*np.exp(-np.clip(1.02-z,0,1)/.06); return .0060*pliegue(a*7.5+.4*np.sin(z*30),z*9,1.,.7+sg)*cin+.0030*(np.abs(np.sin(np.pi*(d*2.1+.35*np.sin(e*1.3+sg))))**.55)*ss(1.05,1.20,z)*ss(1.50,1.34,z)+.0016*rui(q,.16,2)
bajo=.020*ss(1.03,.94,z)
E_=lambda z: np.interp(z,[.86,.95,1.06,1.16,1.26,1.36,1.44,1.50,1.56],[.62,.55,.42,.22,-.04,-.36,-.68,-1.05,-1.5]); man=(.40-br)*.12
for nm,sg,dr in (('corpino_b',-1,.0),('corpino_a',1,.0085)):      # primero la hoja de dentro
    v=q+n*(dr+arruga(sg)+bajo)[:,None]; lim=(E_(z)-a*sg)*.13; hem=z-(.905+.020*np.cos(a*3+sg)-.03*np.exp(-((a*sg-.3)/.35)**2)); c=np.minimum.reduce([lim,man,hem,1.515+.02*np.abs(np.sin(a))-z]); c=np.where(a*sg<-2.85,np.minimum(c,(a*sg+3.14)*.13),c); mete(nm,'lino',*corta(v,f,c)[:2],.0035,rib=(.020,'ribete',.0026))
guarda('base')
