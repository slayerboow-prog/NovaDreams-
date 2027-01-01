import numpy as np
class Obra:
    def __init__(s,sem=1): s.v=[];s.f=[];s.n=0;s.r=np.random.default_rng(sem)
    def caja(s,c,t,g=0.,k=1.,inc=0.):
        x,y,z=np.array(t)/2; p=np.array([[-x,-y,-z],[x,-y,-z],[x,y,-z],[-x,y,-z],[-x*k,-y*k,z],[x*k,-y*k,z],[x*k,y*k,z],[-x*k,y*k,z]])
        if inc: a=inc; p=np.stack([p[:,0]*np.cos(a)+p[:,2]*np.sin(a),p[:,1],-p[:,0]*np.sin(a)+p[:,2]*np.cos(a)],1)
        co,si=np.cos(g),np.sin(g); q=np.stack([p[:,0]*co-p[:,1]*si,p[:,0]*si+p[:,1]*co,p[:,2]],1)+np.array(c)
        s.v.append(q); s.f.append(np.array([[3,2,1,0],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]])+s.n); s.n+=8
    def cil(s,c,r,h,n=14,k=1.):
        a=np.arange(n)*2*np.pi/n; b=np.stack([np.cos(a)*r+c[0],np.sin(a)*r+c[1],np.full(n,c[2])],1); t=np.stack([np.cos(a)*r*k+c[0],np.sin(a)*r*k+c[1],np.full(n,c[2]+h)],1)
        s.v+= [b,t,np.array([[c[0],c[1],c[2]+h]])]; i=np.arange(n); j=(i+1)%n
        s.f.append(np.stack([i,j,j+n,i+n],1)+s.n); s.f.append(np.stack([i+n,j+n,np.full(n,2*n),np.full(n,2*n)],1)+s.n); s.n+=2*n+1
    def columna(s,x,y,z,h,r=1.3):
        r_=s.r; h*=r_.uniform(.45,1.) if r_.random()<.45 else 1.
        s.caja((x,y,z+.4),(r*3,r*3,.9)); s.cil((x,y,z),r,h,10,.86)
        if r_.random()<.7: s.caja((x,y,z+h+.4),(r*3,r*3,1.))
    def muro(s,a,b,z,h,g=2.4,roto=.35,vanos=True,zf=None):
        a=np.array(a,float);b=np.array(b,float); l=np.hypot(*(b-a)); n=max(int(l/5.5),1); an=np.arctan2(*(b-a)[::-1]); hh=h
        for i in range(n):
            p=a+(b-a)*(i+.5)/n; zz=zf(*p) if zf else z
            if s.r.random()<roto*.35: hh=h*s.r.uniform(.15,.5); 
            else: hh=hh*.45+h*s.r.uniform(.75,1.05)*.55
            w=l/n
            if vanos and hh>7 and i%2==0:
                for q in (-1,1): s.caja((p[0]+np.cos(an)*q*w*.36,p[1]+np.sin(an)*q*w*.36,zz+hh/2-1),(w*.3,g,hh+2),an)
                s.caja((p[0],p[1],zz+hh*.82),(w*.5,g,hh*.36),an); s.caja((p[0],p[1],zz+hh*.06),(w*.5,g,hh*.16),an)
            else: s.caja((p[0],p[1],zz+hh/2-1),(w*1.02,g,hh+2),an)
            if hh>h*.8: s.caja((p[0],p[1],zz+hh),(w*1.04,g*1.5,.9),an); 
            if hh>h*.9 and s.r.random()<.6: s.caja((p[0],p[1],zz+hh+1.1),(w*.4,g,1.8),an)
    def torre(s,x,y,z,a,h,g=0.,cap=True):
        zz=z-4; e=a; pl=max(int(h/11),1)
        for i in range(pl):
            hh=h/pl; 
            for q in range(4):
                an=g+q*np.pi/2; dx,dy=np.cos(an),np.sin(an); w=e*.5
                if i==pl-1 and s.r.random()<.35: continue
                hq=hh*(s.r.uniform(.5,1.) if i==pl-1 else 1.)
                cx,cy=x+dx*w,y+dy*w
                for t in (-1,1): s.caja((cx-dy*t*w*.68,cy+dx*t*w*.68,zz+hq/2),(1.6,w*.66,hq),an)
                s.caja((cx,cy,zz+hq*.86),(1.5,w*1.3,hq*.28),an); s.caja((cx,cy,zz+hq*.1),(1.5,w*1.3,hq*.2),an)
                for t in (-1,1): s.caja((cx-dy*t*w,cy+dx*t*w,zz+hq/2),(2.4,2.4,hq+.6),an)
            s.caja((x,y,zz+hh),(e*1.12,e*1.12,1.1),g)
            zz+=hh; e*=s.r.uniform(.80,.95)
        if cap and s.r.random()<.4: s.caja((x,y,zz+1.5),(e*.7,e*.7,3.5),g,.3)
    def arco(s,a,b,z0,z1,g=4.,n=11):  # arco de medio punto entre a y b, apoyado en z0 con la clave en z1
        a=np.array(a,float);b=np.array(b,float); l=np.hypot(*(b-a)); an=np.arctan2(*(b-a)[::-1]); R=l/2; c=(a+b)/2
        for i in range(n):
            t=np.pi*(i+.5)/n; x=-np.cos(t)*R; zz=z0+np.sin(t)*(z1-z0)
            p=c+(b-a)/l*x; s.caja((p[0],p[1],zz),(np.pi*R/n*1.25,g,3.2),an,1.,0.)
    def puente(s,a,b,z,zf,luz=22.,g=7.):
        a=np.array(a,float);b=np.array(b,float); l=np.hypot(*(b-a)); n=max(int(l/luz),1); an=np.arctan2(*(b-a)[::-1]); u=(b-a)/l
        for i in range(n+1):
            p=a+(b-a)*i/n; zt=zf(*p); s.caja((p[0],p[1],(z+zt)/2-2),(5.,g+1,max(z-zt+4,2)),an)
        for i in range(n):
            if 0<i<n-1 and s.r.random()<.12: continue
            p=a+(b-a)*(i+.5)/n; w=l/n
            s.caja((p[0],p[1],z+1),(w*1.01,g,2.6),an)
            for t in np.linspace(-.42,.42,7): s.caja((p[0]+u[0]*t*w,p[1]+u[1]*t*w,z-.5-(1-np.sqrt(max(1-(t/.46)**2,0)))*w*.34),(w*.15,g*.9,2.+ (1-np.sqrt(max(1-(t/.46)**2,0)))*w*.5),an)
            for q in (-1,1): s.caja((p[0]-u[1]*q*g*.46,p[1]+u[0]*q*g*.46,z+2.9),(w,.9,1.6),an)
    def aro(s,c,R,g,f,ej,a0=0.,a1=2*np.pi,n=60):      # anillo de piedra en un plano (ej: dos vectores)
        u,w=np.array(ej[0],float),np.array(ej[1],float); nn=np.cross(u,w)
        for i in range(n):
            t0=a0+(a1-a0)*i/n;t1=a0+(a1-a0)*(i+1.04)/n; P=[]
            for t in (t0,t1):
                d=np.cos(t)*u+np.sin(t)*w
                for rr,m in ((R-g,-f),(R-g,f),(R+g,f),(R+g,-f)): P.append(np.array(c)+d*rr+nn*m)
            s.v.append(np.array(P)); s.f.append(np.array([[0,1,2,3],[7,6,5,4],[0,4,5,1],[1,5,6,2],[2,6,7,3],[3,7,4,0]])+s.n); s.n+=8
    def datos(s): return np.concatenate(s.v),np.concatenate(s.f)
