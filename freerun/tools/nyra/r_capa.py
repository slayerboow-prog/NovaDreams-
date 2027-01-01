# PRENDA 3 · capa de paño oscuro sobre los hombros y el cuello envuelto
exec(open('ny/sastre.py').read())
cu=capas(('base',['jubon','corpino_a','corpino_b'])); tope=[(V+nor(V,tri(F))*(.010+.014*np.clip(peso([n for n in BR if n.startswith('lowerarm')]),0,1))[:,None],tri(F[(MANO[F]<.9).all(1)|(brazo[F]<.5).all(1)]),.008)]+[(v,f,.007) for v,f in cu[1:]]
na,nz=150,78; A=np.linspace(1.20,2*np.pi-1.20,na); P=np.zeros((nz,na,3))
for i,u in enumerate(np.linspace(0,1,nz)):
    l=u*1.06; r=.088+.80*l; z=1.560-.60*l; P[i]=np.stack([np.sin(A)*r*1.02,.006-np.cos(A)*r,z+0*A+.006*np.sin(A*11)*u],-1)
fj=np.zeros((nz,na)); fj[:2]=1; P=cae(P,fj,tope,74,.40,22,1.3,1.0,dist=.008); np.save('ny/_capa.npy',P); v,f,U=rejilla(P,2); u,w=U.T; aa=w*2-1; f=f if nor(v,f)[:,2][v[:,2]>1.47].mean()>0 else f[:,::-1]
n=nor(v,f); v=v+n*(.0020*rui(v,.07)+.0012*pliegue(w*26+rui(v,.25),u*4,1.)*u)[:,None]; c=np.minimum.reduce([w*3.0*(.1+u),(1-w)*3.0*(.1+u),(.93-.47*np.abs(aa)**2.6-.018*np.abs(np.sin(w*19))-u)*1.0]); v,f,x=corta(v,f,c,np.c_[u]); mete('capa','pano',v,f,.0035,b=borde(v,f,x[:,0]>.03),rib=(.036,'ribete',.0030),orienta=False)
# cuello: dos vueltas de paño, la de dentro más alta, con pliegues que corren alrededor
def cuello(n,per,mat,k,am,sem,fr,nz=70,na=220):
    per=np.array(per); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(per,axis=0),axis=1))]; s=np.linspace(0,d[-1],nz); pr=np.stack([nd.gaussian_filter1d(np.interp(s,d,per[:,j]),2.5,mode='nearest') for j in range(2)],1); T=np.gradient(pr,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; N=np.stack([T[:,1],-T[:,0]],1); a=np.linspace(0,2*np.pi,na,endpoint=False); u=np.linspace(0,1,nz)[:,None]; fol=np.abs(np.sin(np.pi*(u*k+.60*np.sin(a+sem)+.16*np.sin(2*a+sem*2)+.05*np.sin(5*a+sem))))**.6+.30*np.abs(np.sin(np.pi*(u*k*2.1+.9*np.sin(a+sem+.6)+.10*np.sin(3*a))))**.7; am_=am*(.55+.45*np.sin(2*a+sem))*np.sin(np.clip(u*1.02,0,1)*np.pi)**.4
    r=pr[:,:1]+(-N[:,:1]*-1)*fol*am_; z=pr[:,1:]+N[:,1:]*fol*am_; de=(.5+.5*np.cos(a))**2; z=z-fr*de*(1-.55*u)+.008*np.sin(a*2+sem); r=r*(1+.10*np.abs(np.sin(a))*(1-u)); P=np.stack([np.sin(a)*r,.004-np.cos(a)*r*(.96+.10*de*(1-u)),z],-1); return P
def mide(P): return P
for n,per,mat,k,am,sem,fr in (('cuello_b',[(.158,1.492),(.140,1.512),(.126,1.532),(.117,1.546),(.109,1.549),(.100,1.535)],'ocre',2.0,.011,.4,.070),('cuello_a',[(.128,1.522),(.116,1.546),(.109,1.572),(.104,1.583),(.097,1.578),(.091,1.545)],'pano_cl',2.0,.009,2.1,.085)):
    P=cuello(n,per,mat,k,am,sem,fr); v,f,U=rejilla(P,2,True); f=f if nor(v,f)[:,2][U[:,0]<.3].mean()>0 else f[:,::-1]
    if n=='cuello_b':
        T_=[bvh(SAL['lig|capa|v'],SAL['lig|capa|f'])]+[bvh(*c) for c in cu]; lo=U[:,0]<.62
        for i in np.flatnonzero(lo):
            p=Vector(v[i])
            for t in T_:
                h=t.ray_cast(p+Vector((0,0,.25)),Vector((0,0,-1)),.40)
                if h[0] is not None and h[0].z+.008>p.z: p.z=h[0].z+.008
            v[i]=p
        for _ in range(0): pass
    v=v+nor(v,f)*(.0016*rui(v,.05))[:,None]; mete(n,mat,v,f,.004,b=borde(v,f),orienta=False)
guarda('capa')
