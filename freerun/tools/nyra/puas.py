# La cresta: hojas esculpidas que nacen en la ceja y el cráneo y barren hacia atrás. Cada una: raíz, control, punta (cm), ancho, grosor, cuánto mira al lado (0 arriba, 1 afuera) y espolones [(sitio, lado, cuánto)].
import numpy as np
def boca(f): return np.interp(f,[-2.,0.,1.6,2.8,4.2,6.,7.8,9.2,10.5],[-2.1,-2.5,-3.05,-3.25,-3.3,-3.75,-4.55,-5.0,-5.25])
def bez(a,b,c,t): t=t[:,None]; return (1-t)**2*a+2*t*(1-t)*b+t*t*c
def pua(a,b,c,an,gr,n=26,m=14,lado=.5,esp=(),sem=0):
    a,b,c=[np.array(q,float) for q in(a,b,c)]; t=np.linspace(0,1,n); P=bez(a,b,c,t); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; sg=1. if a[1]>=-1e-6 else -1.
    fuera=np.array([0,lado*sg if abs(a[1])>.3 else 0,1.-lado*.85 if abs(a[1])>.3 else 1.]); N=fuera-T*(T@fuera)[:,None]; N/=np.linalg.norm(N,axis=1)[:,None]; B=np.cross(T,N)*sg      # B: borde de arriba en las del lado
    w=an*np.interp(t,[0,.04,.14,.34,.55,.74,.88,.96,1],[.35,.62,.90,1,.90,.64,.34,.14,.015]); g=gr*np.interp(t,[0,.05,.2,.5,.8,.95,1],[.5,.85,1,.80,.45,.2,.02]); on=.05*np.sin(t*17+sem)+.04*np.sin(t*31+sem*2.1)
    wa=w*(1+on); wb=w*(1+.05*np.sin(t*14+sem*1.7)); sa=np.zeros(n); sb=np.zeros(n)
    for (t0,ld,k) in esp:                 # espolón: el borde crece poco a poco y se corta de golpe, echado hacia la punta
        x=np.where(t<=t0,np.clip((t-(t0-.24))/.24,0,1)**2.2,np.clip(1-(t-t0)/.035,0,1)); d=an*k*x
        if ld>0: wa=wa+d; sa+=d*1.9
        else: wb=wb+d; sb+=d*1.9
    ph=np.linspace(0,2*np.pi,m,endpoint=False); V=[]; cs,sn=np.cos(ph),np.sin(ph); x=np.sign(cs)*np.abs(cs)**.9; ar=sn>=0
    for i in range(n):
        y=np.abs(x); lomo=.42*np.exp(-(x/.20)**2)+.20*np.exp(-((y-.62)/.13)**2)-.16*np.exp(-((y-.38)/.13)**2)+.10; e=np.sqrt(np.clip(1-y**2.4,0,1)); alto=np.where(ar,e*(.42+lomo*1.25),-e*(.30-.22*np.exp(-(x/.5)**2)))
        W=np.where(x>=0,wa[i],wb[i])*x; D=np.where(x>=0,sa[i],sb[i])*np.clip(y-.45,0,1)**1.3
        V.append(P[i]+B[i]*W[:,None]+N[i]*(alto*g[i]-.16*an*x*x*g[i]/max(gr,1e-6))[:,None]+T[i]*D[:,None])
    V=np.concatenate(V); i=np.arange(n*m).reshape(n,m); j=np.roll(i,-1,1); F=np.stack([i[:-1],i[1:],j[1:],j[:-1]],-1).reshape(-1,4); F=F if sg>0 else F; uv=np.stack([np.repeat(t,m),np.tile(np.arange(m)/m,n)],1); return V,F,uv
L=[]
def par(a,b,c,an,gr,lado=.6,esp=()): L.append((a,b,c,an,gr,lado,tuple(esp))); L.append(((a[0],-a[1],a[2]),(b[0],-b[1],b[2]),(c[0],-c[1],c[2]),an,gr,lado,tuple(esp)))
def uno(a,b,c,an,gr,esp=()): L.append((a,b,c,an,gr,0.,tuple(esp)))
# las grandes, de abajo arriba: cada una sale de la ceja o de la frente
par((3.6,4.7,2.7),(-10.,8.8,8.6),(-29.,12.0,2.2),2.55,1.35,.95,[(.60,-1,.30)])
par((2.6,4.5,4.6),(-10.,7.6,12.0),(-27.5,10.2,9.4),2.45,1.30,.85,[(.66,1,.55)])
par((3.0,3.6,6.0),(-9.,5.8,15.4),(-26.,7.6,16.2),2.35,1.25,.72,[(.68,-1,.60)])
par((3.8,2.3,7.2),(-6.5,3.7,16.6),(-20.5,4.8,21.6),2.10,1.15,.55,[(.64,-1,.65),(.44,1,.25)])
uno((5.0,0,7.6),(-2.,0,16.4),(-13.5,0,23.0),1.70,1.10,[(.58,1,.4),(.58,-1,.4)])
# segunda capa, por debajo, que cierra la nuca
par((-3.0,5.6,1.2),(-10.,8.2,3.2),(-20.5,9.2,-1.2),1.75,.95,.95,[(.6,-1,.4)])
par((-4.4,5.0,4.0),(-12.,7.4,7.6),(-23.,8.4,6.0),2.0,1.0,.9,[(.62,1,.4)])
par((-4.6,4.0,6.2),(-12.,5.6,11.2),(-22.5,6.4,11.2),1.95,1.0,.75,[(.65,-1,.5)])
par((-4.6,2.2,7.8),(-11.,3.2,13.6),(-20.5,3.6,15.0),1.80,.95,.5)
uno((-5.0,0,8.2),(-11.,0,13.6),(-19.,0,14.6),1.70,.95)
par((-7.2,3.4,3.0),(-13.,4.6,4.4),(-21.,5.0,2.4),1.70,.9,.8); par((-7.6,1.6,4.8),(-13.5,2.2,7.4),(-21.,2.5,7.2),1.70,.9,.5); par((-8.2,1.4,1.0),(-13.,2.0,1.2),(-19.,2.2,-1.8),1.55,.85,.5); par((-7.2,3.6,-.8),(-11.5,4.8,-1.8),(-17.,5.2,-5.6),1.40,.80,.85)
# las cortas de la frente: escalones sobre la línea alta del perfil
uno((7.6,0,4.4),(5.0,0,10.2),(-2.2,0,16.2),1.0,.70); uno((8.5,0,1.8),(7.8,0,6.0),(3.8,0,11.0),.80,.55)
par((7.0,1.5,4.6),(4.0,2.5,9.8),(-3.4,3.2,15.0),1.05,.70,.45); par((6.4,2.9,4.1),(2.6,4.5,8.2),(-5.,5.3,10.2),1.05,.65,.7); par((5.4,4.0,3.2),(1.6,5.8,5.4),(-5.,6.8,6.2),.95,.60,.9)
# la oreja: dos plumas pequeñas detrás de la mejilla
par((.6,5.5,-.4),(-3.5,7.2,.0),(-9.5,8.4,-1.6),.95,.55,1.); par((-.4,5.3,-1.6),(-3.6,6.6,-2.2),(-8.,7.4,-4.4),.75,.45,1.)
# plumón de la nuca y del cuello: oscuro, apretado, en capas
rg=np.random.default_rng(3)
for z in np.linspace(-.5,-22.,22):
    for s in (0,1.4,2.8,4.1) if z>-16 else (0,1.8,3.6):
        x0=np.interp(z,[-22,-16,-9,-3,1],[-12.4,-12.6,-12.0,-10.9,-10.4]); s1=s+rg.normal(0,.12) if s else 0; a=(x0+s*s*.13+.9,s1,z+rg.normal(0,.25)); q=rg.uniform(3.2,5.4); b=(a[0]-q*.34,s1*1.22,a[2]-q*.30); c=(a[0]-q*.50,s1*1.30,a[2]-q*.98)
        (par if s else lambda p,q_,r,w,g,l:uno(p,q_,r,w,g))(a,b,c,.72,.30,.7)
def malla(i,n,m):
    a,b,c,w,g,l,e=L[i]; v,f,u=pua(a,b,c,w,g,n,m,l,e,i//2*1.3); q=v-v.mean(0); t=np.concatenate([f[:,[0,1,2]],f[:,[0,2,3]]]); vol=(np.cross(q[t[:,0]],q[t[:,1]])*q[t[:,2]]).sum(); return v,(f[:,::-1] if vol<0 else f),u      # las caras, hacia fuera
# OJO: el espacio (f,s,u) pasa al de Blender (s,-f,u), que conserva la mano
def todas():
    V=[];F=[];U=[];I=[];k=0
    for i in range(len(L)): v,f,u=malla(i,*((64,26) if L[i][3]>.9 else (16,10))); V.append(v);F.append(f+k);U.append(u);I.append(np.full(len(v),i));k+=len(v)
    return np.concatenate(V),np.concatenate(F),np.concatenate(U),np.concatenate(I)
