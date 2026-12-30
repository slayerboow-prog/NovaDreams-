# Rellena la nuca en la malla de piel del modelo (posiciones de reposo), con sus normales.
import json,struct,sys,numpy as np
src,dst,A=sys.argv[1],sys.argv[2],float(sys.argv[3])
f=bytearray(open(src,'rb').read())
jl=struct.unpack('<I',f[12:16])[0]; j=json.loads(f[20:20+jl]); b0=20+jl+8
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def M(p):
    x,y,z=p[:,0],p[:,1],p[:,2]
    return ss(1.63,1.72,y)*(1-ss(1.72,1.80,y))*ss(0.035,-0.020,z)*(1-ss(0.0,0.085,np.abs(x)))
tot=0
for m in j['meshes']:
    if m['name']!='piel': continue
    for p in m['primitives']:
        at=p['attributes']
        def arr(k,n):
            a=j['accessors'][at[k]]; bv=j['bufferViews'][a['bufferView']]
            assert a['componentType']==5126 and 'byteStride' not in bv and 'sparse' not in a
            o=b0+bv.get('byteOffset',0)+a.get('byteOffset',0)
            return np.frombuffer(f,dtype='<f4',count=a['count']*n,offset=o).reshape(-1,n),o,a
        P,po,pa=arr('POSITION',3); N,no,_=arr('NORMAL',3); T,to,_=arr('TANGENT',4)
        P=P.astype(np.float64); m0=M(P)
        if m0.max()<=0: continue
        e=1e-4; g=np.stack([(M(P+np.eye(3)[i]*e)-M(P-np.eye(3)[i]*e))/(2*e) for i in range(3)],1)
        d=np.array([0,0,-A]); N2=N.astype(np.float64)
        N2=N2-g*((N2@d)/(1+g@d))[:,None]; N2/=np.linalg.norm(N2,axis=1)[:,None]
        P2=P+d*m0[:,None]
        T2=T.astype(np.float64).copy(); t=T2[:,:3]-N2*np.sum(T2[:,:3]*N2,1)[:,None]; T2[:,:3]=t/np.linalg.norm(t,axis=1)[:,None]
        s=m0>0; tot+=int(s.sum())
        print('superficie',pa['count'],'tocados',int(s.sum()),'max mm %.1f'%(1000*m0.max()*A),'giro normal max %.1f grados'%np.degrees(np.arccos(np.clip(np.sum(N2*N,1),-1,1))).max())
        P2[~s]=P[~s]; N2[~s]=N[~s]; T2[~s]=T[~s]
        f[po:po+P.size*4]=P2.astype('<f4').tobytes(); f[no:no+N.size*4]=N2.astype('<f4').tobytes(); f[to:to+T.size*4]=T2.astype('<f4').tobytes()
        pa['min']=[float(v) for v in P2.astype('<f4').min(0)]; pa['max']=[float(v) for v in P2.astype('<f4').max(0)]
js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
out=bytearray(f[:12])+struct.pack('<I',len(js))+b'JSON'+js+f[20+jl:]
out[8:12]=struct.pack('<I',len(out)); open(dst,'wb').write(out); print('vertices',tot,'bytes',len(out))
