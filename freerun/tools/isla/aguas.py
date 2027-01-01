# Lámina de las aguas: dónde se ve caer agua desde el mirador (para que corra en el juego)
import numpy as np,json,OpenEXR,sys
NOM=sys.argv[1]; DEST=sys.argv[2]
from PIL import Image
from scipy import ndimage as nd
Z=np.load('caidas.npz'); C=json.load(open(f'cam_{NOM}.json')); PN=C['pan']; M=np.array(C['m']); o=M[:3,3]; v=(Z['v']-o)@M[:3,:3]      # a ejes de cámara
f=OpenEXR.File(NOM+'.exr'); ch={k:x for p in f.parts for k,x in p.channels.items()}; z=[c.pixels for k,c in ch.items() if 'Depth' in k][0]; z=z.reshape(z.shape[:2])[::2,::2]; H,W=z.shape
im=np.zeros((H,W),'f4'); q=v[Z['f']]; N=14; s=np.linspace(0,1,N)
for a in s:
    for b in s:
        p=(q[:,0]*(1-a)+q[:,1]*a)*(1-b)+(q[:,3]*(1-a)+q[:,2]*a)*b; d=np.linalg.norm(p,axis=1); lo=np.arctan2(p[:,0],-p[:,2]); la=np.arcsin(p[:,1]/d); x=((lo-PN[0])/(PN[1]-PN[0])*W).astype(int); y=((PN[3]-la)/(PN[3]-PN[2])*H).astype(int); k=(x>=0)&(x<W)&(y>=0)&(y<H); x,y,d=x[k],y[k],d[k]; k=d<z[y,x]*1.012+2; im[y[k],x[k]]=1
src=np.asarray(Image.open(NOM+'.png').convert('RGB').resize((W,H))).astype('f4')/255; cl=np.clip((src.min(-1)-.52)/.2,0,1)
im=nd.gaussian_filter(nd.binary_closing(im>0,iterations=1).astype('f4'),.8)*cl; Image.fromarray((im*255).astype('u1')).save(DEST); print('agua',(im>.3).mean())
