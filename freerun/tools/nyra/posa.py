# El cuerpo con los brazos caídos: la ropa se corta y se deja caer en la postura en la que más se va a ver.
import numpy as np,json,math
Z=dict(np.load('ny/cuerpo.npz')); J=json.load(open('ny/huesos.json')); H=J['huesos']; HN=list(H); v=Z['v'].astype(float); W=Z['w']
def rot(e,g): e=np.array(e,float); e/=np.linalg.norm(e); K=np.array([[0,-e[2],e[1]],[e[2],0,-e[0]],[-e[1],e[0],0]]); return np.eye(3)+math.sin(g)*K+(1-math.cos(g))*K@K
T={h:np.eye(4) for h in HN}
def gira(raiz,R,c):      # el hueso y todo lo que cuelga de él
    M=np.eye(4); M[:3,:3]=R; M[:3,3]=c-R@c; hijos={raiz}
    for h in HN:
        if H[h][3] in hijos: hijos.add(h)
    for h in hijos: T[h]=M@T[h]
def pos(h): return (T[h]@np.append(H[h][0],1))[:3]
for s,l in ((1,'l'),(-1,'r')):
    a,b=pos('upperarm_'+l),pos('lowerarm_'+l); d=b-a; d/=np.linalg.norm(d); m=np.array([s*math.sin(math.radians(15)),.02,-math.cos(math.radians(15))]); m/=np.linalg.norm(m); e=np.cross(d,m); gira('upperarm_'+l,rot(e,math.asin(np.linalg.norm(e))),a)
    b,c=pos('lowerarm_'+l),pos('hand_'+l); d=c-b; d/=np.linalg.norm(d); m=np.array([s*math.sin(math.radians(9)),-.26,-1.]); m/=np.linalg.norm(m); e=np.cross(d,m); gira('lowerarm_'+l,rot(e,math.asin(np.linalg.norm(e))),b)
    # dedos recogidos, en reposo
    i,r,w_,m_=pos('index_01_'+l),pos('ring_01_'+l),pos('hand_'+l),pos('middle_01_'+l); n=np.cross(r-i,m_-w_); n/=np.linalg.norm(n); n=n if n[0]*s<0 else -n
    for d_ in ('index','middle','ring','pinky'):
        for k,g in ((1,14),(2,24),(3,16)):
            a=pos(f'{d_}_0{k}_{l}'); b=(T[f'{d_}_0{k}_{l}']@np.append(H[f'{d_}_0{k}_{l}'][1],1))[:3]; d=b-a; d/=np.linalg.norm(d); gira(f'{d_}_0{k}_{l}',rot(np.cross(d,n),math.radians(g)),a)
A=np.stack([T[h] for h in HN]); w=W/np.maximum(W.sum(1),1e-6)[:,None]; vh=np.c_[v,np.ones(len(v))]; nv=np.einsum('nk,kij,nj->ni',w,A,vh)[:,:3]; nv[W.sum(1)<1e-4]=v[W.sum(1)<1e-4]; Z['v']=nv.astype('f4'); np.savez('ny/cuerpo2.npz',**Z)
for h in HN:
    M=T[h]; H[h][0]=list((M@np.append(H[h][0],1))[:3]); H[h][1]=list((M@np.append(H[h][1],1))[:3]); H[h][2]=(M@np.array(H[h][2])).tolist()
json.dump(J,open('ny/huesos2.json','w')); print({h:np.round(H[h][0],3).tolist() for h in ('upperarm_l','lowerarm_l','hand_l','middle_03_l')})
