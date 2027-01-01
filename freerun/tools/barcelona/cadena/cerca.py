"""Qué hay alrededor de un punto: cerca.py zona x y z [radio]"""
import json,glob,math,sys
z=sys.argv[1]; x,y,zz=map(float,sys.argv[2:5]); r=float(sys.argv[5]) if len(sys.argv)>5 else 1.2
A='/tmp/claude-0/s/230363906054/scratchpad/copia/freerun/assets/barcelona/%s/'%z
for f in glob.glob(A+'s_*_*.json'):
    i,j=map(int,f.rsplit('/s_',1)[1][:-5].split('_'))
    if abs(i*64+32-x)>110 or abs(j*64+32-zz)>110: continue
    d=json.load(open(f))
    for c in d['cajas']:
        u=(math.cos(c[7]),-math.sin(c[7])); dx,dz=x-c[1],zz-c[3]; a=abs(dx*u[0]+dz*u[1])-c[4]/2; b=abs(-dx*u[1]+dz*u[0])-c[6]/2
        if max(a,b)<r and c[2]-c[5]/2<y+2.5 and c[2]+c[5]/2>y-2: print('caja',c[0],'y %.2f..%.2f'%(c[2]-c[5]/2,c[2]+c[5]/2),'tam',c[4:7],'a %.2f'%max(a,b,0))
    for c in d['convexos']:
        q=[c[k:k+3] for k in range(1,len(c),3)]
        X,Y,Z=zip(*q)
        if min(X)-r<x<max(X)+r and min(Z)-r<zz<max(Z)+r and min(Y)<y+2.5 and max(Y)>y-2: print('cx',c[0],'y %.2f..%.2f'%(min(Y),max(Y)),'x %.1f..%.1f z %.1f..%.1f'%(min(X),max(X),min(Z),max(Z)))
    for n,P in d['piezas'].items():
        for p in P:
            if math.hypot(p[0]-x,p[2]-zz)<r+1.5: print('pieza',n,p[:4])
