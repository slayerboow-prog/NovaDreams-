# Del horno al juego: revela las láminas igual que el paisaje y guarda las mallas en binario
import numpy as np,sys,json
from PIL import Image
from scipy import ndimage as nd
IN,DEST=sys.argv[1],sys.argv[2]; ex=float(sys.argv[3]) if len(sys.argv)>3 else 1.
def revela(im):
    im=np.maximum(im,0)*ex; im=im*(1+2.3*np.exp(-im.mean(-1,keepdims=True)/.06)); a=(im*(2.51*im+.03))/(im*(2.43*im+.59)+.14); a=np.clip(a,0,1)**(1/2.2); L=a.mean(-1,keepdims=True); a=L+(a-L)*1.16; a=a+np.array([-.018,.0,.026])*(1-L)*1.1+np.array([.026,.008,-.024])*L; a=np.clip(a,0,1); return np.clip(a*a*(3-2*a)*.62+a*.38,0,1)
for n in ('roca','obra'):
    a=np.load(f'{IN}_{n}.npy').astype('f4'); al=a[...,3:]>.5; im=a[...,:3]
    im=nd.median_filter(im,(3,3,1))*.5+im*.5                                     # el grano del horno
    im=revela(im); im=im+(im-nd.gaussian_filter(im,(1.2,1.2,0)))*.5; Image.fromarray((np.clip(im,0,1)*255).astype('u1')).save(f'{DEST}/mirador_{n}.jpg',quality=90); print(n,im.mean((0,1)))
Z=dict(np.load(f'{IN}_mallas.npz')); g=lambda v:np.stack([v[:,0],v[:,2],-v[:,1]],1).astype('f4'); cab={}; dat=b''
def mete(k,a):
    global dat
    cab[k]=[len(dat),len(a)]; dat+=a.tobytes()
for n in ('roca','obra','hiedra'):
    # sin normales (las saca el sombreado): los vértices que solo se distinguían en eso se juntan
    k2='_uv' if n+'_uv' in Z else '_c'; K=np.round(np.concatenate([Z[n+'_v'],Z[n+k2]],1),4); _,ix,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); Z[n+'_v'],Z[n+k2],Z[n+'_i']=Z[n+'_v'][ix],Z[n+k2][ix],inv[Z[n+'_i']]
    mete(n+'_v',g(Z[n+'_v'])); i=Z[n+'_i'].reshape(-1,3)[:,[0,2,1]].astype('i4').ravel(); mete(n+'_i',i)
    if n+'_uv' in Z: u=Z[n+'_uv'].copy(); u[:,1]=1-u[:,1]; mete(n+'_uv',u.astype('f4'))
    else: c=revela(Z[n+'_c'].astype('f4')*5.); mete(n+'_c',(np.clip(np.c_[c,np.ones(len(c))],0,1)*255).astype('u1'))
    print(n,len(i)//3,'triángulos',len(Z[n+'_v']),'vértices')
P=np.load('plantas.npz')
for n in sorted({k.split('_')[0] for k in P}):
    mete(n+'_v',g(P[n+'_v'])); mete(n+'_n',g(P[n+'_n'])); mete(n+'_i',P[n+'_i'].reshape(-1,3)[:,[0,2,1]].astype('i4').ravel()); u=P[n+'_uv'].copy(); u[:,1]=1-u[:,1]; mete(n+'_uv',u.astype('f4'))
for k in ('helecho','mata'): Image.open(f'pl_{k}.png').convert('RGB').save(f'{DEST}/{k}.jpg',quality=88)
import zlib; z=zlib.compress(dat,9); open(f'{DEST}/mirador.bin','wb').write(z); J=json.load(open(f'{IN}.json')); J['mallas']=cab; J['bytes']=len(dat); print('comprimido',len(z)//1024,'KB'); json.dump(J,open(f'{DEST}/mirador.json','w'))
print(len(dat)//1024,'KB')
