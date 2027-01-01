# Pone aire entre el ojo y lo lejano (lo que no es cielo) y quita el frío a la piedra
import OpenEXR,numpy as np,sys
from PIL import Image
for N,o in zip(sys.argv[1::2],sys.argv[2::2]):
    f=OpenEXR.File(N+'.exr'); ch={k:x for p in f.parts for k,x in p.channels.items()}; z=[c.pixels for k,c in ch.items() if 'Depth' in k][0]; z=z.reshape(z.shape[:2]); im=np.asarray(Image.open(N+'.png').convert('RGB')).astype('f4')/255; m=(z<5e4)[...,None]; k=(1-np.exp(-np.minimum(z,3000)/1500))[...,None]
    L=im.mean(-1,keepdims=True); a=im*np.array([1.06,1.01,.93])+.035; a=a*(1-k*.55)+np.array([.70,.77,.86])*k*.55; im=np.where(m,a,im); Image.fromarray((np.clip(im,0,1)*255).astype('u1')).save(o,quality=94)
