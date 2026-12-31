"""pieza_bajante.glb: 2,5 m de tubo de fundición y su abrazadera ancha, a la que se agarra el atleta. Origen: arriba de la abrazadera, en la pared; +Z hacia fuera. uso: pieza_bajante.py salida.glb"""
import sys,json,struct,math
V=[];N=[];C=[];I=[]
def quad(p,n,c):
    k=len(V); V.extend(p); N.extend([n]*4); C.extend([c]*4); I.extend([k,k+1,k+2,k,k+2,k+3])
def caja(c,t,col):
    for ax in range(3):
        for s in(1,-1):
            n=[0,0,0]; n[ax]=s; a,b=[(ax+1)%3,(ax+2)%3]; P=[]
            for i,j in((-1,-1),(1,-1),(1,1),(-1,1)):
                q=[0,0,0]; q[ax]=c[ax]+s*t[ax]/2; q[a]=c[a]+i*t[a]/2; q[b]=c[b]+j*t[b]/2; P.append(q)
            quad(P if s>0 else P[::-1],n,col)
FE=(.085,.09,.10); R=8
for i in range(R):
    a,b=(2*math.pi*(i+o)/R for o in(0,1)); p=lambda g,y,r=.05:[r*math.sin(g),y,.09+r*math.cos(g)]; m=(a+b)/2
    quad([p(a,-2.5),p(b,-2.5),p(b,0),p(a,0)],[math.sin(m),0,math.cos(m)],FE)
    quad([p(a,-.11,.066),p(b,-.11,.066),p(b,.01,.066),p(a,.01,.066)],[math.sin(m),0,math.cos(m)],(.13,.135,.15))
caja((0,-.03,.085),(.56,.055,.13),(.14,.145,.16))
for x in(-.24,.24): caja((x,-.075,.03),(.05,.10,.05),FE)
f=lambda L,k:struct.pack('<%df'%(len(L)*k),*[v for q in L for v in q]); B=[f(V,3),f(N,3),struct.pack('<%dH'%(len(C)*4),*[int(v*65535) for q in C for v in(*q,1)]),struct.pack('<%dH'%len(I),*I)]
off=0;bv=[];buf=b''
for i,b in enumerate(B): b+=b'\0'*(-len(b)%4); bv.append(dict(buffer=0,byteOffset=len(buf),byteLength=len(b),target=34963 if i==3 else 34962)); buf+=b
j=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name='prop_x')],materials=[dict(name='prop',pbrMetallicRoughness=dict(baseColorFactor=[.8,.8,.8,1],metallicFactor=0,roughnessFactor=.5))],
 meshes=[dict(name='bajante',primitives=[dict(attributes=dict(POSITION=0,NORMAL=1,COLOR_0=2),indices=3,material=0)])],
 accessors=[dict(bufferView=0,componentType=5126,count=len(V),type='VEC3',min=[min(q[k] for q in V) for k in range(3)],max=[max(q[k] for q in V) for k in range(3)]),dict(bufferView=1,componentType=5126,count=len(N),type='VEC3'),dict(bufferView=2,componentType=5123,normalized=True,count=len(C),type='VEC4'),dict(bufferView=3,componentType=5123,count=len(I),type='SCALAR')],bufferViews=bv,buffers=[dict(byteLength=len(buf))])
t=json.dumps(j).encode(); t+=b' '*(-len(t)%4); open(sys.argv[1],'wb').write(struct.pack('<III',0x46546C67,2,28+len(t)+len(buf))+struct.pack('<II',len(t),0x4E4F534A)+t+struct.pack('<II',len(buf),0x004E4942)+buf); print(len(V),'vértices')
