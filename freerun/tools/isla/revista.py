# Revelado de un paisaje: aire entre los planos, niebla que se agarra al valle y a las cascadas, sol, brillo y color de cine
import OpenEXR,numpy as np,sys,json
from scipy import ndimage as nd
from PIL import Image
N=sys.argv[1]; ex=float(sys.argv[2]) if len(sys.argv)>2 else 1.; NI=float(sys.argv[3]) if len(sys.argv)>3 else 1.
f=OpenEXR.File(N+'.exr'); ch={k:v for p in f.parts for k,v in p.channels.items()}; im=[c.pixels for k,c in ch.items() if 'ombined' in k or k in('RGBA','RGB')][0][...,:3].astype('f4'); z=[c.pixels for k,c in ch.items() if 'Depth' in k][0].reshape(im.shape[:2]).astype('f4'); H,W=z.shape
C=json.load(open(f'cam_{N}.json')); PN=C.get('pan'); PAN=bool(PN); M=np.array(C['m']); o=M[:3,3]
if PAN:
    lo=PN[0]+(np.arange(W)+.5)/W*(PN[1]-PN[0]); la=PN[3]-(np.arange(H)+.5)/H*(PN[3]-PN[2]); LO,LA=np.meshgrid(lo,la); d=np.stack([np.sin(LO)*np.cos(LA),np.sin(LA),-np.cos(LO)*np.cos(LA)],-1); t=z
else:
    u=(np.arange(W)+.5)/W-.5; v=.5-(np.arange(H)+.5)/H; U,V=np.meshgrid(u*C['sw'],v*C['sw']*H/W); d=np.stack([U,V,np.full_like(U,-C['lens'])],-1); dl=np.linalg.norm(d,axis=-1,keepdims=True); d=d/dl; t=z*(dl[...,0]/C['lens'])
R=d@M[:3,:3].T; ci=z>5e4; t=np.where(ci,9e3,t); P=o+R*np.minimum(t,9e3)[...,None]
S=np.array(C['sol']); S/=np.linalg.norm(S); mu=np.clip(R@S,-1,1); cal=np.array([1.,.74,.47]); fri=np.array([.34,.50,.80])
rg=np.random.default_rng(4); B=nd.gaussian_filter(rg.random((64,64,64)).astype('f4'),.8,mode='wrap'); B=(B-B.min())/(B.max()-B.min())
def rr(p,e): return nd.map_coordinates(B,np.moveaxis(p/e,-1,0),order=1,mode='grid-wrap')
def fbm(p): return rr(p,26.)*.48+rr(p+77,11.)*.27+rr(p+31,5.)*.16+rr(p+9,2.3)*.09
k=max(W//800,1); Rs=R[::k,::k]; ts=np.where(ci,2600,t)[::k,::k]; ms=mu[::k,::k]; acc=np.zeros(ts.shape+(3,),'f4'); tr=np.ones(ts.shape,'f4'); ns=70; ji=rg.random(ts.shape); PI=np.load('pies.npy'); PI=PI[np.hypot(PI[:,0]-1000,PI[:,1]-900)<620]
MI=np.zeros((75,100),'f4')                                                    # dónde caen cascadas: ahí la niebla es más densa
for x,y,zz,w in PI: MI[int(np.clip(y/20,0,74)),int(np.clip(x/20,0,99))]+=w/9
MI=nd.gaussian_filter(MI,2.2)*9; hT=nd.gaussian_filter(np.load('isla.npz')['h'],14)[::20,::20]
for i in range(ns):
    a_=8.*(1700/8.)**((i+ji)/ns); b_=8.*(1700/8.)**((i+1+ji)/ns); p=o+Rs*a_[...,None]; q=[np.clip(p[...,1]/20,0,74),np.clip(p[...,0]/20,0,99)]; su=np.maximum(nd.map_coordinates(hT,q,order=1),0); m=np.clip(nd.map_coordinates(MI,q,order=1),0,2.2)
    al=np.clip(p[...,2]-su+6,0,400); de=(np.exp(-al/(20+16*m))*(.0019+.0062*m)*np.clip(fbm(p*np.array([1,1,1.5]))*4.8-1.85,0,2.2)*(1+1.5*np.exp(-((a_-170)/110)**2))+.00034*np.exp(-np.clip(p[...,2],0,900)/300))*np.clip((a_-25)/90,0,1)
    a=1-np.exp(-de*NI*(b_-a_)); a=np.where(a_<ts,a,0); fa=.55+1.5*np.clip(ms,0,1)**5+.35*np.clip(al/70,0,1); c=(fri*.50+cal*.42*fa[...,None]); acc+=c*(tr*a)[...,None]; tr*=1-a
amp=lambda q:np.stack([nd.zoom(q[...,i],(H/q.shape[0],W/q.shape[1]),order=1) for i in range(3)],-1) if q.ndim==3 else nd.zoom(q,(H/q.shape[0],W/q.shape[1]),order=1)
acc=nd.gaussian_filter(acc,(1.,1.,0)); tr=nd.gaussian_filter(tr,1.); im=np.where(ci[...,None],im*1.0,im); im=im*amp(tr)[...,None]+amp(acc)
# haz del Templo
T=np.array([1000,985,420.]); c=T-o; az=np.arctan2(R[...,0],R[...,1]); az0=np.arctan2(c[0],c[1]); da=(az-az0+np.pi)%(2*np.pi)-np.pi; di=np.hypot(c[0],c[1]); hh=o[2]+R[...,2]/np.maximum(np.hypot(R[...,0],R[...,1]),1e-3)*di; de=np.abs(np.sin(da))*di; vi=np.clip((hh-395)/60,0,1)*(np.cos(da)>0)*(t>di*.7); im+=((np.exp(-(de/1.6)**2)*5.+np.exp(-de/6.)*.7+np.exp(-de/34.)*.16)*vi)[...,None]*np.array([1.,.62,.28])
im*=ex; e=W/1672*(np.radians(74)/(PN[1]-PN[0]) if PAN else 1); lum=np.clip(im-1.2,0,6); im+=sum(nd.gaussian_filter(lum,(s*e,s*e,0))*p for s,p in ((3,.22),(12,.13),(44,.10)))
a=(im*(2.51*im+.03))/(im*(2.43*im+.59)+.14); a=np.clip(a,0,1)**(1/2.2); L=a.mean(-1,keepdims=True); a=L+(a-L)*1.16; a=a+np.array([-.018,.0,.026])*(1-L)*1.1+np.array([.026,.008,-.024])*L; a=np.clip(a,0,1); a=a*a*(3-2*a)*.62+a*.38; a=a+(a-nd.gaussian_filter(a,(1.2,1.2,0)))*.4
if not PAN: yy,xx=np.mgrid[0:H,0:W]; a*=(1-.30*np.clip(np.hypot((xx/W-.5)*1.15,(yy/H-.5))*1.45-.4,0,1)**1.4)[...,None]
Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(N+'.png'); print(W,H)
