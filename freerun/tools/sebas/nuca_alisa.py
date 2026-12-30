# Alisa la forma de la nuca (crestas de músculo) en la malla de piel y prepara la máscara en UV para suavizar relieve y pintura.
import json,struct,sys,numpy as np,cv2
src,dst,out=sys.argv[1],sys.argv[2],sys.argv[3]
f=bytearray(open(src,'rb').read())
jl=struct.unpack('<I',f[12:16])[0]; j=json.loads(f[20:20+jl]); b0=20+jl+8
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def M(p):   # nuca y lados del cuello por detrás, sin orejas ni garganta
    x,y,z=p[:,0],p[:,1],p[:,2]
    return ss(1.635,1.665,y)*(1-ss(1.755,1.81,y))*ss(0.030,-0.005,z)*(1-ss(0.062,0.074,np.abs(x)))
CT={5126:('<f4',4),5123:('<u2',2),5125:('<u4',4),5121:('u1',1)}
def arr(ai,n):
    a=j['accessors'][ai]; bv=j['bufferViews'][a['bufferView']]; dt,sz=CT[a['componentType']]
    assert 'byteStride' not in bv and 'sparse' not in a
    o=b0+bv.get('byteOffset',0)+a.get('byteOffset',0)
    return np.frombuffer(f,dtype=dt,count=a['count']*n,offset=o).reshape(-1,n),o,a
prims=[]
for m in j['meshes']:
    if m['name']!='piel': continue
    for p in m['primitives']:
        at=p['attributes']; P,po,pa=arr(at['POSITION'],3)
        if M(P.astype(np.float64)).max()<=0: continue
        N,no,_=arr(at['NORMAL'],3); T,to,_=arr(at['TANGENT'],4); U,_,_=arr(at['TEXCOORD_0'],2); I,_,_=arr(p['indices'],1)
        prims.append(dict(P=P.astype(np.float64),po=po,pa=pa,N=N.astype(np.float64),no=no,T=T.astype(np.float64),to=to,U=U.astype(np.float64),I=I.reshape(-1,3).astype(np.int64)))
# soldar por posición entre superficies
allP=np.concatenate([q['P'] for q in prims]); off=np.cumsum([0]+[len(q['P']) for q in prims])
key=np.round(allP*20000).astype(np.int64); _,inv=np.unique(key,axis=0,return_inverse=True); inv=inv.ravel(); nw=inv.max()+1
W=np.zeros((nw,3)); cnt=np.zeros(nw); np.add.at(W,inv,allP); np.add.at(cnt,inv,1); W/=cnt[:,None]
F=np.concatenate([inv[q['I']+off[i]] for i,q in enumerate(prims)])
F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
m=M(W); act=np.where(m>0)[0]
E_=np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E_=np.concatenate([E_,E_[:,::-1]]); E_=np.unique(E_,axis=0)
E_=E_[m[E_[:,0]]>0]
def fn(V):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); o=np.zeros_like(V)
    for k in range(3): np.add.at(o,F[:,k],n)
    return o/np.maximum(np.linalg.norm(o,axis=1),1e-12)[:,None]
eu=np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1); ue,ce=np.unique(eu,axis=0,return_counts=True)
borde=np.zeros(nw,bool); borde[ue[ce==1].ravel()]=True; print('vertices de borde en la zona',int((borde&(m>0)).sum()))
for _ in range(2):   # y un anillo alrededor, para que el borde no tire
    b2=borde.copy(); b2[E_[borde[E_[:,1]],0]]=True; borde=b2
m=m*(~borde)
n0=fn(W); V=W.copy(); deg=np.zeros(nw); np.add.at(deg,E_[:,0],1); deg=np.maximum(deg,1)
ITS=int(sys.argv[4]) if len(sys.argv)>4 else 70
for it in range(ITS):   # Taubin: alisa sin encoger el cuello
    for lam in ((0.55,-0.57) if len(sys.argv)<6 else (0.5,)):
        L=np.zeros_like(V); np.add.at(L,E_[:,0],V[E_[:,1]]); L=L/deg[:,None]-V
        V+=lam*L*m[:,None]*(deg>1)[:,None]
n1=fn(V); d=np.linalg.norm(V-W,axis=1)
k=d.argmax(); print('max en',W[k],'m',m[k]); h=np.histogram(1000*d[act],[0,0.5,1,2,3,5,10])[0]; print('hist mm',h)
print('soldados',nw,'activos',len(act),'mov max mm %.2f p95 %.2f'%(1000*d.max(),1000*np.percentile(d[act],95)))
# grosor: radio medio en rodajas, antes y después
for yy in (1.68,1.70,1.72,1.74):
    s2=(np.abs(W[:,1]-yy)<0.006)&(W[:,2]<0.0)&(m>0); print('     ancho antes %.4f despues %.4f'%(W[s2,0].max()-W[s2,0].min(),V[s2,0].max()-V[s2,0].min()))
    s=(np.abs(W[:,1]-yy)<0.006)&(np.abs(W[:,0])<0.012)&(W[:,2]<0); print('  y=%.2f nuca centro z antes %.4f despues %.4f'%(yy,W[s,2].min(),V[s,2].min()))
for i,q in enumerate(prims):
    w=inv[off[i]:off[i+1]]; mm=m[w]; s=mm>0
    P2=q['P'].copy(); P2[s]=V[w][s]
    # la normal: gira lo que giró la superficie alisada (conserva los cortes de UV)
    N2=q['N'].copy(); a=n0[w]; b=n1[w]
    r=N2+(b-a); r/=np.linalg.norm(r,axis=1)[:,None]; N2[s]=r[s]
    T2=q['T'].copy(); t=T2[:,:3]-N2*np.sum(T2[:,:3]*N2,1)[:,None]; t/=np.linalg.norm(t,axis=1)[:,None]; T2[s,:3]=t[s]
    f[q['po']:q['po']+P2.size*4]=P2.astype('<f4').tobytes(); f[q['no']:q['no']+N2.size*4]=N2.astype('<f4').tobytes(); f[q['to']:q['to']+T2.size*4]=T2.astype('<f4').tobytes()
    q['pa']['min']=[float(v) for v in P2.astype('<f4').min(0)]; q['pa']['max']=[float(v) for v in P2.astype('<f4').max(0)]
js=json.dumps(j,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
o=bytearray(f[:12])+struct.pack('<I',len(js))+b'JSON'+js+f[20+jl:]; o[8:12]=struct.pack('<I',len(o)); open(dst,'wb').write(o)
x_,y_,z_=W[:,0],W[:,1],W[:,2]; m=ss(1.60,1.635,y_)*(1-ss(1.79,1.84,y_))*ss(0.030,-0.005,z_)*(1-ss(0.062,0.074,np.abs(x_)))
# máscara en UV (4096) y densidad de texel
R=4096; mk=np.zeros((R,R),np.float32); cob=np.zeros((R,R),np.uint8); dens=[]
for i,q in enumerate(prims):
    w=inv[off[i]:off[i+1]]; mm=m[w]; uv=q['U']*R
    tri=q['I']
    sel=tri[(mm[tri]>0).any(1)]
    for t in sel:
        cv2.fillConvexPoly(mk,np.round(uv[t]).astype(np.int32),float(mm[t].mean()))
    e3=np.linalg.norm(q['P'][sel[:,0]]-q['P'][sel[:,1]],axis=1); eu=np.linalg.norm(uv[sel[:,0]]-uv[sel[:,1]],axis=1); dens.append(np.median(eu/np.maximum(e3,1e-9)))
    print('  superficie',i,'tri en zona',len(sel),'uv x %.3f..%.3f y %.3f..%.3f'%(q['U'][np.unique(sel),0].min(),q['U'][np.unique(sel),0].max(),q['U'][np.unique(sel),1].min(),q['U'][np.unique(sel),1].max()))
print('texels por metro',dens)
cv2.imwrite(out,np.clip(mk*255,0,255).astype(np.uint8))
