# NYRA · la cabeza, esculpida con volúmenes que se funden. Centímetros: f adelante, s a su izquierda, u arriba. Se guarda en metros.
import numpy as np,sys
from scipy import ndimage as nd
from skimage import measure
H=float(sys.argv[1]) if len(sys.argv)>1 else .16
def rej(a,b): return np.arange(a,b,H,dtype='f4')
F,S,U=np.meshgrid(rej(-16,17),rej(0,9.5),rej(-26,12),indexing='ij')          # media cabeza; la otra es su espejo
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def elip(c,r,pit=0.,yaw=0.):
    f,s,u=F-c[0],S-c[1],U-c[2]; a=np.radians(pit); f,u=f*np.cos(a)-u*np.sin(a),f*np.sin(a)+u*np.cos(a); b=np.radians(yaw); f,s=f*np.cos(b)+s*np.sin(b),-f*np.sin(b)+s*np.cos(b)
    k0=np.sqrt((f/r[0])**2+(s/r[1])**2+(u/r[2])**2); k1=np.sqrt((f/r[0]**2)**2+(s/r[1]**2)**2+(u/r[2]**2)**2); return k0*(k0-1)/np.maximum(k1,1e-4)
def caps(ps,rs):
    d=np.full(F.shape,99.,'f4')
    for (a,b),(ra,rb) in zip(zip(ps[:-1],ps[1:]),zip(rs[:-1],rs[1:])):
        a=np.array(a);b=np.array(b); v=b-a; t=np.clip(((F-a[0])*v[0]+(S-a[1])*v[1]+(U-a[2])*v[2])/(v@v),0,1); q=np.sqrt((F-a[0]-v[0]*t)**2+(S-a[1]-v[1]*t)**2+(U-a[2]-v[2]*t)**2)-(ra+(rb-ra)*t); d=smin(d,q,.35) if d.min()<90 else q
    return d
sys.path.insert(0,'ny'); import puas
def capl(ps,rs,sx=1.):      # cadena aplastada de lado
    global S; q=S; S=S*sx; d=caps([(a,b*sx,c) for a,b,c in ps],rs); S=q; return d
OJO=np.array([5.1,3.75,.75]); RO=1.95
d=elip((-2.6,0,3.0),(7.4,5.5,5.9),-6)                                                         # cráneo
d=smin(d,capl([(3.2,0,3.9),(5.8,0,1.2),(7.5,0,-1.9),(8.55,0,-3.85)],[3.9,3.35,2.35,1.38],.88),1.8)   # la cara: una cuña que cae hacia el hocico
d=smin(d,caps([(9.1,.75,-2.9),(8.6,1.5,-.4),(7.5,2.9,2.0),(5.4,4.55,3.05),(2.2,5.5,3.5),(-2.5,6.2,4.6)],[.34,.48,.66,.80,.90,1.0]),.55)   # arco de la ceja, que se va a la cresta
d=smin(d,caps([(8.9,0,-1.9),(8.3,0,1.2),(7.1,0,4.2),(5.,0,7.)],[.42,.50,.55,.7]),.7)          # quilla de la frente
d=smin(d,caps([(8.3,1.9,-3.1),(6.2,3.6,-2.15),(3.0,4.95,-1.75),(-.6,5.6,-.9)],[.38,.66,.85,.75]),.7)   # pómulo
for k in range(0,len(puas.L)):                # las hojas grandes levantan la piel donde nacen
    a,b,c,w_,g_,l_,e_=puas.L[k]
    if w_>.9 and a[1]>=0 and a[0]>-3.5: P=puas.bez(*[np.array(q,float) for q in (a,b,c)],np.array([0,.06,.13,.20])); d=smin(d,caps(P.tolist(),[.20*w_,.27*w_,.28*w_,.18*w_]),1.1)
d=smax(d,-(elip(OJO+np.array([.35,.80,-.05]),(2.55,1.6,1.45),0,-34)),.45)                     # cuenca
d=smax(d,-caps([(7.4,2.55,-.15),(8.7,1.55,-1.9)],[.30,.14]),.45)                              # surco del lagrimal hacia la nariz
B_=puas.boca(F); m=capl([(8.0,0,-5.55),(6.0,0,-5.25),(3.0,0,-4.7),(0.,0,-4.0)],[.80,1.15,1.75,2.6],.80)
m=smin(m,caps([(7.4,1.25,-5.5),(4.0,3.3,-4.7),(1.0,4.6,-3.9),(-1.6,5.1,-2.3),(-2.0,5.2,-.8)],[.42,.58,.72,.72,.5]),.6)       # quijada que sube en gancho
m=smax(m,-caps([(4.2,4.2,-3.9),(1.8,5.3,-3.1),(.0,5.7,-1.9)],[.14,.22,.16]),.35)
sup=smax(d,(B_+.01)-U,.06); inf=smax(m,U-(B_-.01),.06); w=np.clip((F-1.8)/1.4,0,1); ent=smin(d,m,.7); cab=ent*(1-w)+np.minimum(sup,inf)*w; cab=np.minimum(cab,smin(d,m,3.2)+.36)      # por dentro, la boca cerrada: un surco, no un agujero
cab=smin(cab,smax(caps([(9.3,0,-4.75),(8.4,1.35,-4.35),(6.,2.85,-3.45),(3.4,4.1,-2.95)],[.30,.26,.24,.18]),(B_+.01)-U,.05),.25)   # labio de arriba
# cuello largo, fino por delante
n=capl([(-4.2,0,-2.),(-6.6,0,-7.),(-7.5,0,-12.),(-7.3,0,-18.),(-6.,0,-27.)],[4.7,5.0,5.35,6.1,7.4],.96); cab=smin(cab,n,2.2)
az=np.arctan2(S,F+7.); t=np.clip((-U-5.5)/4,0,1)*np.clip((U+26)/6,0,1); tw=.05*(U+12)
cab=cab-t*(.50*np.exp(-((az-(1.00+tw))/.20)**2)+.34*np.exp(-((az-.0)/.26)**2)+.22*np.exp(-((az-(1.75+tw))/.22)**2)-.28*np.exp(-((az-(.55+.6*tw))/.20)**2)-.22*np.exp(-((az-(1.38+tw))/.14)**2))
cab=cab-t*.07*np.clip(np.sin(U*3.0+az*1.5+.6*np.sin(U*.8)),-1,1)*np.exp(-(az/.7)**2)       # anillos finos de la garganta
# párpados: una cáscara alrededor del ojo con la abertura de almendra, rasgada hacia atrás
r=np.sqrt((F-OJO[0])**2+(S-OJO[1])**2+(U-OJO[2])**2); ca=np.abs(r-(RO+.16))-.15; yaw=np.radians(40)
ef=(F-OJO[0])*np.cos(yaw)+(S-OJO[1])*-np.sin(yaw); eu=(U-OJO[2])+.20*ef; fr=(F-OJO[0])*np.sin(yaw)+(S-OJO[1])*np.cos(yaw)
alto=np.where(eu>.0,1.0,.72)*np.clip(1-(ef/1.98)**2,0,1)**.85; ab=np.maximum(np.abs(eu-.05)-alto,-fr)     # dentro de la abertura: negativo
cab=smin(cab,smax(ca,-ab,.10),.42); cab=smax(cab,-(r-(RO+.02)),.05)
# narinas y surcos
cab=smax(cab,-elip((9.15,1.15,-2.95),(.62,.30,.26),50,-34),.16)
for (ps,rs,h) in (([(8.9,.45,-1.6),(8.0,.8,1.6),(6.6,.9,4.6)],[.05,.10,.14],.35),([(4.2,5.1,1.0),(1.2,5.9,1.7),(-3.5,6.4,2.4)],[.12,.16,.16],.35),([(7.6,2.3,1.0),(6.6,3.0,3.3),(4.2,3.3,6.0)],[.06,.10,.12],.3)): cab=smax(cab,-caps(ps,rs),h)
v,f,_,_=measure.marching_cubes(cab,0.,spacing=(H,H,H)); v+=np.array([-16,0,-26]); print('media',len(v),len(f))
# cierra con el espejo, soldando el plano del medio
v[v[:,1]<H*.02,1]=0; k=v*np.array([1,-1,1]); n0=len(v); V=np.concatenate([v,k]); Fc=np.concatenate([f,f[:,::-1]+n0]); K=np.round(V,3); _,ix,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); V=V[ix]; Fc=inv[Fc]; Fc=Fc[(Fc[:,0]!=Fc[:,1])&(Fc[:,1]!=Fc[:,2])&(Fc[:,0]!=Fc[:,2])]
Fc=Fc[~((V[Fc][:,:,1]==0).all(1))]; np.savez('ny/cabeza.npz',v=V.astype('f4'),f=Fc,ojo=OJO,ro=RO); print('cabeza',len(V),len(Fc))
