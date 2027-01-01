"""Cámaras a pie de playa. uso: pto_orilla.py zona nivel n -> "x,y,z,x,y,z" """
import sys,json,numpy as np
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/copia/freerun/assets/barcelona/'; z,niv,n=sys.argv[1],float(sys.argv[2]),int(sys.argv[3])
X0,Z0,L=json.load(open(S+z+'/distrito.json'))['mapa']; a=np.asarray(Image.open(S+z+'/mapa_orilla.png')).astype(float); s=(a-128)/8; k=L/1024
P=np.argwhere(np.abs(s+4.5)<.4); rng=np.random.default_rng(3); gy,gx=np.gradient(s); out=0
for i,j in P[rng.permutation(len(P))]:
    g=np.array([gx[i,j],gy[i,j]]); m=np.hypot(*g)
    if m<.5*k/1: continue
    g/=m; t=np.array([-g[1],g[0]]); q=np.array([j,i])+t*(30/k)+g*(7/k); r=q.round().astype(int)
    if not(0<=r[0]<1024 and 0<=r[1]<1024) or abs(s[r[1],r[0]])>12: continue
    x,y=X0+(j+.5)*k,Z0+(i+.5)*k; print('%.1f,%.1f,%.1f,%.1f,%.1f,%.1f'%(x,niv+2.1,y,X0+q[0]*k,niv+.2,Z0+q[1]*k)); out+=1
    if out==n: break
