# LAS MANOS · de reptil: tres dedos largos y pulgar, nudillos salientes, placas en el dorso, membrana corta y garras curvas
exec(open('ny/sastre.py').read()); from skimage import measure
H=lambda n: np.array(HU[n+'_l'][0]); T=lambda n: np.array(HU[n+'_l'][1]); G=.0011
w=H('hand'); base=[H(d+'_01') for d in ('index','middle','ring')]; ade=base[1]-w; ade/=np.linalg.norm(ade); lat=base[0]-base[2]; lat-=ade*(lat@ade); lat/=np.linalg.norm(lat); dor=np.cross(ade,lat); dor=dor if dor[0]>0 else -dor      # dorso: hacia fuera
D={}
for d in ('index','middle','ring','thumb'): a=[H(f'{d}_0{k}') for k in (1,2,3)]; p=a[2]+(T(d+'_03')-a[2])/np.linalg.norm(T(d+'_03')-a[2])*(.031 if d!='thumb' else .027); D[d]=a+[p]
todo=np.concatenate([np.array(x) for x in D.values()]+[w[None]-ade*.055]); lo=todo.min(0)-.022; hi=todo.max(0)+.022; X=np.stack(np.meshgrid(*[np.arange(a,b,G,dtype='f4') for a,b in zip(lo,hi)],indexing='ij'),-1)
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def seg(a,b,ra,rb,ap=1.):      # cápsula, aplastable en la dirección del dorso
    v=b-a; t=np.clip((X-a)@v/(v@v),0,1); q=X-a-t[...,None]*v; 
    if ap!=1.: q=q+((q@dor)*(ap-1))[...,None]*dor
    return np.linalg.norm(q,axis=-1)-(ra+(rb-ra)*t)
def bola(c,r): return np.linalg.norm(X-c,axis=-1)-r
m=seg(w-ade*.055,w,.0245,.0215,1.12)
for d,r in (('index',.0125),('middle',.0130),('ring',.0120)): m=smin(m,seg(w+ade*.004,D[d][0],.0165,r,1.30),.010)
m=smin(m,seg(w+ade*.010,D['thumb'][0]*.5+D['thumb'][1]*.5,.0150,.0112),.012)
for a,b in (('index','middle'),('middle','ring')): m=smin(m,seg(D[a][0]*.55+D[a][1]*.45,D[b][0]*.55+D[b][1]*.45,.0035,.0035),.010)      # membrana
RA={'index':(.0098,.0080,.0070,.0058),'middle':(.0102,.0084,.0073,.0060),'ring':(.0095,.0078,.0068,.0056),'thumb':(.0112,.0092,.0078,.0062)}
for d,P in D.items():
    r=RA[d]; f=seg(P[0],P[1],r[0]*.92,r[1]*.86)
    for k in (1,2): f=smin(f,seg(P[k],P[k+1],r[k]*.86,r[k+1]*.90),.004)
    for k in (0,1,2): f=smin(f,bola(P[k]+dor*(.0032 if k else .0045),r[k]*(.90 if k else .95)),.005)      # nudillos
    f=smin(f,bola(P[3]-dor*.0015,r[3]*1.02),.004); m=smin(m,f,.0055 if d!='thumb' else .009)
    if d!='thumb': m=smin(m,seg(w+ade*.018+dor*.014+lat*(.010 if d=='index' else 0 if d=='middle' else -.010),P[0]+dor*.0085,.0030,.0042),.006)      # tendones
# placas del dorso de los dedos y de la mano
for d,P in D.items():
    for k in range(3):
        v=P[k+1]-P[k]; L=np.linalg.norm(v); v/=L; do=dor-v*(dor@v); do/=np.linalg.norm(do); q=X-P[k]; s=q@v; h=q-s[...,None]*v; R=np.linalg.norm(h,axis=-1)+1e-6; cara=np.clip((h@do)/R,0,1); c=s/.0068; c=c-np.floor(c); m=m-np.where((s>0)&(s<L),.00115*np.clip(cara-.15,0,1)**.6*np.sqrt(np.clip(1-((c-.40)/.62)**2,0,1)),0)
v,f,_,_=measure.marching_cubes(m,0.,spacing=(G,)*3); v=v+lo; f=f[:,::-1]; n=nor(v,f); f=f if ((v-v.mean(0))*n).sum(1).mean()>0 else f[:,::-1]; n=nor(v,f); s=(v-w)@ade; v,f,_=corta(v,f,s+.040); n=nor(v,f); s=(v-w)@ade
# escamas grandes en el dorso de la mano
q=np.c_[v@ade,v@lat]/.0088; q[:,1]+=.5*(np.floor(q[:,0])%2); e=np.abs(q-np.floor(q)-.5); dr=np.clip(n@dor,0,1); mano=ss(.075,.055,s)*ss(-.03,-.01,s); v=v+n*(.0009*mano*ss(.25,.6,dr)*np.sqrt(np.clip(1-(np.maximum(e[:,0],e[:,1])/.5)**4,0,1)))[:,None]
pun=np.stack([x[3] for x in D.values()]); dp=np.min(np.linalg.norm(v[:,None]-pun[None],axis=2),1); ban=.5+.5*np.sin(s*210+3*np.sin(v@lat*90)); os_=np.clip(ss(.10,.75,dr)*(.55+.45*ban)*.85+ss(.050,.018,dp)*.9,0,1); zc=np.stack([os_,np.zeros(len(v)),np.zeros(len(v)),np.ones(len(v))],1)
MV=[v,v*np.array([-1,1,1])]; MF=[f,f[:,::-1]+len(v)]; SAL['manos|piel|v']=np.concatenate(MV).astype('f4'); SAL['manos|piel|f']=np.concatenate(MF).astype('i4'); SAL['manos|piel|z']=np.concatenate([zc,zc]).astype('f4')
# garras
for d,P in D.items():
    v1=P[3]-P[2]; v1/=np.linalg.norm(v1); do=dor-v1*(dor@v1); do/=np.linalg.norm(do); si=np.cross(v1,do); L=.030 if d!='thumb' else .027; r0=RA[d][3]*.80; t=np.linspace(0,1,26); a=np.linspace(0,2*np.pi,22,endpoint=False); C=P[3]+v1*(t[:,None]*L-.004)+do*(.0030*np.sin(t*1.6)-.0135*t**2.2)[:,None]; Tg=np.gradient(C,axis=0); Tg/=np.linalg.norm(Tg,axis=1)[:,None]; N_=np.cross(si,Tg); r=r0*(1-t**1.5)**.8+.0003; V_=np.concatenate([C[i]+(si[None]*np.cos(a)[:,None]*.72+N_[i][None]*np.sin(a)[:,None]*(1.1+.15*np.sin(a))[:,None])*r[i] for i in range(26)]); i=np.arange(26*22).reshape(26,22); j=np.roll(i,-1,1); q=tri(np.stack([i[:-1],i[1:],j[1:],j[:-1]],-1).reshape(-1,4)); n=nor(V_,q); q=q if ((V_-np.repeat(C,22,0))*n).sum(1).mean()>0 else q[:,::-1]
    for l,sg in (('l',1),('r',-1)): SAL[f'garra_{d}_{l}|garra|v']=(V_*np.array([sg,1,1])).astype('f4'); SAL[f'garra_{d}_{l}|garra|f']=(q if sg>0 else q[:,::-1]).astype('i4'); SAL[f'garra_{d}_{l}|garra|b']=np.full(len(V_),.2,'f4')
print('mano',len(f)); guarda('manos')
