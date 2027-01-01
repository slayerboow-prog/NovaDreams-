# Revelado: niebla de altura y nubes en volumen alrededor de la isla (con la profundidad del render), brillo y color
import numpy as np,sys,json,os
os.environ['OPENCV_IO_ENABLE_OPENEXR']='1'
import OpenEXR
from scipy import ndimage as nd
from PIL import Image
N=sys.argv[1]; f=OpenEXR.File(N+'.exr'); ch=f.parts[0].channels if len(f.parts)==1 else {k:v for p in f.parts for k,v in p.channels.items()}
def cap(t):
    for k,c in ch.items():
        if t(k): return c.pixels
im=cap(lambda k:k.endswith('Combined') or k.endswith('Combined.RGBA') or k in('RGBA','RGB')); z=cap(lambda k:'Depth' in k or k.endswith('.Z'))
im=im[...,:3].astype('f4'); z=z.reshape(im.shape[:2]).astype('f4'); H,W=z.shape; C=json.load(open('cam.json')); M=np.array(C['m'])
u=(np.arange(W)+.5)/W-.5; v=.5-(np.arange(H)+.5)/H; U,V=np.meshgrid(u*C['sw'],v*C['sw']*H/W); d=np.stack([U,V,np.full_like(U,-C['lens'])],-1); dl=np.linalg.norm(d,axis=-1,keepdims=True); R=(d/dl)@M[:3,:3].T; o=M[:3,3]; t=z*(dl[...,0]/C['lens']) if 0 else z
P=o+R*np.minimum(t,9e3)[...,None]
rg=np.random.default_rng(4); B=rg.random((64,64,64)).astype('f4'); B=nd.gaussian_filter(B,.8,mode='wrap'); B=(B-B.min())/(B.max()-B.min())
def rr(p,e): q=np.moveaxis(p/e,-1,0); return nd.map_coordinates(B,q,order=1,mode='grid-wrap')
def fbm(p): return rr(p,30.)*.46+rr(p+77,13.)*.27+rr(p+31,6.)*.15+rr(p+9,2.8)*.08+rr(p+5,1.3)*.04
k=max(W//640,1); Rs=R[::k,::k]; ts=t[::k,::k]; acc=np.zeros(ts.shape+(3,),'f4'); tr=np.ones(ts.shape,'f4'); S=np.array([-.86,.06,.44]); S/=np.linalg.norm(S)
ztop,zbot=250.,4.; ta=(ztop-o[2])/np.minimum(Rs[...,2],-1e-3); tb=(zbot-o[2])/np.minimum(Rs[...,2],-1e-3); ns=64; ji=rg.random(ts.shape)
for i in range(ns):
    tt=ta+(tb-ta)*(i+ji)/ns; p=o+Rs*tt[...,None]; r=np.hypot((p[...,0]-1000)/1010,(p[...,1]-745)/660); lo=np.clip((r-.98)/.44,0,1); lo=lo*lo*(3-2*lo); al=np.clip((p[...,2]-zbot)/40,0,1)*np.clip((ztop*(.35+.65*lo)-p[...,2])/60,0,1)
    cb=rr(p*np.array([1,1,0])+[0,0,40],190.)*.30-.15; de=np.clip(fbm(p/np.array([1,1,.7]))-.57+.13*lo+cb*lo,0,1)*8.*al*(.02+lo); 
    L=1.
    for dq,pq in ((26,1.1),(64,1.3)): q=p+S*dq; L=L*np.exp(-np.clip(fbm(q/np.array([1,1,.7]))-.57+.13*lo+cb*lo,0,1)*8.*pq*np.clip((ztop-q[...,2])/120,0,1)); c=np.stack([.10+1.20*L,.145+.98*L,.25+.74*L],-1)*.60
    paso=(tb-ta)/ns/30.; a=1-np.exp(-de*paso); a=np.where(tt<ts,a,0); acc+=c*(tr*a)[...,None]; tr*=1-a
amp=lambda q:np.stack([nd.zoom(q[...,i],(H/q.shape[0],W/q.shape[1]),order=1) for i in range(q.shape[-1])],-1) if q.ndim==3 else nd.zoom(q,(H/q.shape[0],W/q.shape[1]),order=1)
acc=nd.gaussian_filter(acc,(1.1,1.1,0)); tr=nd.gaussian_filter(tr,1.1)
ni=1-np.exp(-np.clip(np.linalg.norm(P-o,axis=-1)-1500,0,None)*.00030*np.exp(-np.clip(P[...,2],0,400)/210)); im=im*(1-ni[...,None])+np.array([.27,.37,.53])*ni[...,None]*.75
e_=W/1672
for x,y,zz,w in np.load('pies.npy'):                         # bruma al pie de cada cascada
    pc=(np.array([x,y,zz+5])-o)@M[:3,:3]; 
    if pc[2]>=0: continue
    sx=(pc[0]/-pc[2]*C['lens']/C['sw']+.5)*W; sy=(.5-pc[1]/-pc[2]*C['lens']/C['sw']*W/H)*H; s=w*2.0*C['lens']/C['sw']*W/-pc[2]; x0,x1,y0,y1=[int(q) for q in (max(sx-4*s,0),min(sx+4*s,W),max(sy-4*s,0),min(sy+4*s,H))]
    if x1<=x0 or y1<=y0: continue
    yy,xx=np.mgrid[y0:y1,x0:x1]; tx=rr(np.stack([xx/e_*.9,yy/e_*1.3,np.full(xx.shape,x)],-1),9.); g=np.clip(np.exp(-(((xx-sx)/(s*.75))**2+((yy-sy+s*.15)/(s*.50))**2)*.8)*np.clip(tx*2.-.55,0,1),0,1)*.42; im[y0:y1,x0:x1]=im[y0:y1,x0:x1]*(1-g[...,None])+np.array([.62,.72,.80])*g[...,None]
im=im*amp(tr)[...,None]+amp(acc)
# el haz del Templo
pc=(np.array([1000,985,300])-o)@M[:3,:3]; sx=(pc[0]/-pc[2]*C['lens']/C['sw']+.5)*W; sy=(.5-pc[1]/-pc[2]*C['lens']/C['sw']*W/H)*H; yy,xx=np.mgrid[0:H,0:W]; e=W/1672; hz=(np.exp(-((xx-sx)/(1.7*e))**2)*3.2+np.exp(-np.abs(xx-sx)/(7*e))*.50+np.exp(-np.abs(xx-sx)/(30*e))*.10)*np.clip((sy-yy)/(30*e)+.9,0,1); im+=hz[...,None]*np.array([1.,.56,.24])
lum=np.clip(im-1.1,0,7); im+=sum(nd.gaussian_filter(lum,(s*e,s*e,0))*p for s,p in ((3,.30),(11,.20),(34,.14)))
im*=float(sys.argv[2]) if len(sys.argv)>2 else 1.15
a=(im*(2.51*im+.03))/(im*(2.43*im+.59)+.14); a=np.clip(a,0,1)**(1/2.2)
L=a.mean(-1,keepdims=True); a=L+(a-L)*.98; a=a+(np.array([-.012,0.,.022])*(1-L)+np.array([.022,.006,-.02])*L); a=np.clip(a,0,1); a=a*a*(3-2*a)*.62+a*.38; a=a+(a-nd.gaussian_filter(a,(1.3,1.3,0)))*.45
vg=1-.34*np.clip(np.hypot((xx/W-.5)*1.15,(yy/H-.5))*1.45-.35,0,1)**1.4; a*=vg[...,None]
Image.fromarray((np.clip(a,0,1)*255).astype('uint8')).save(N+'.png'); print(W,H)
