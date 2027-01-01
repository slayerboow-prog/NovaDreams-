# La isla de las Ruinas Olvidadas: alturas, erosión y zonas. 2000 x 1500 m, 1 m por celda. Norte = +y
import numpy as np, sys
from numba import njit
from scipy import ndimage as nd
W,H=2000,1500
rng=np.random.default_rng(71)
def ruido(esc,sem,oct=5,gan=.5):
    r=np.zeros((H,W)); a=1.;t=0
    g=np.random.default_rng(sem)
    for o in range(oct):
        e=esc/2**o
        nx,ny=int(W/e)+5,int(H/e)+5
        q=g.random((ny,nx))
        yy,xx=np.mgrid[0:H,0:W]
        r+=a*nd.map_coordinates(q,[yy/e+1,xx/e+1],order=3 if e>6 else 1,mode='nearest'); t+=a; a*=gan
    return r/t
yy,xx=np.mgrid[0:H,0:W].astype(float)
wx=(ruido(260,1,5)-.5)*260; wy=(ruido(260,2,5)-.5)*260
X=xx+wx; Y=yy+wy
def elip(cx,cy,rx,ry,g=0):
    c,s=np.cos(g),np.sin(g); u=(X-cx)*c+(Y-cy)*s; v=-(X-cx)*s+(Y-cy)*c
    return (1-np.sqrt((u/rx)**2+(v/ry)**2))*min(rx,ry)
d=-1e9*np.ones((H,W))
for e in [(620,900,560,420,.15),(1020,860,560,470,0),(1400,820,470,400,-.2),(560,560,430,260,.1),(1040,500,430,270,0),(1480,520,400,240,.15),(1250,300,330,130,-.1),(820,300,230,110,.3)]:
    d=np.logaddexp(d/45,elip(*e)/45)*45
for cx,cy,r in [(905,190,85),(985,330,50),(300,330,80),(1660,300,70),(760,330,60),(1250,380,45)]:           # calas que se comen el sur
    d=np.minimum(d,np.sqrt((X-cx)**2+(Y-cy)**2)-r)
ero=ruido(90,5,5); gr=ruido(170,77,5)
d=d-np.clip(ruido(120,78,6)-.47,0,1)*330*np.exp(-np.clip(d,0,None)/130)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
Xs=xx+wx*.75; Ys=yy+wy*.75
def gau(cx,cy,r,P=1): return np.exp(-(((Xs-cx)**2+(Ys-cy)**2)/r**2)**P)
borde=d+(ero-.5)*70
alc=.45+1.15*ss(.36,.64,gr); h=-60+ss(-60,-4,borde)*55+ss(-4,16,borde)*(20+44*alc)+ss(20,40,borde+(ruido(50,6,4)-.5)*60)*26*alc+ss(44,70,borde+(ruido(60,66,4)-.5)*80)*20+ss(70,330,d)*26
med=ruido(330,8,6)
h+=ss(30,220,d)*((med-.5)*190+(ruido(150,7,4)-.5)*60)
# terrazas de roca: la meseta sube a escalones
def terraza(v,p,k): q=v/p; f=np.floor(q); t=q-f; return (f+ss(.5-k,.5+k,t))*p
tz=terraza(h+(ruido(70,9,4)-.5)*18,30,.16); m=ss(30,140,d); h=h*(1-m*.78)+tz*m*.78
# el monte del Templo
T=(1000,985); rT=np.hypot(xx-T[0],(yy-T[1])*1.08)+(ruido(120,11,5)-.5)*70
mt=np.clip(1-rT/330,0,1)
hT=100+terraza(mt**1.15*235+(ruido(46,12,4)-.5)*14,30,.12)
h=np.maximum(h,hT*(mt>0)+h*(mt<=0)); h=np.where(rT<74,np.maximum(h,0)*0+np.minimum(hT.max(),306)*ss(80,62,rT)+h*(1-ss(80,62,rT)),h)
# Palacio Caído, en su risco
def meseta(h,cx,cy,r,alt,b=26): k=ss(r+b,r,np.hypot(xx-cx,yy-cy)+(ruido(85,int(cx),4)-.5)*92); return h*(1-k)+(alt+(h-alt)*.06)*k
h=meseta(h,560,1190,112,176,30); h=meseta(h,615,835,118,112); h=meseta(h,500,560,150,104,40)
# sierra roja al noreste y al este
rid=1-np.abs(ruido(210,21,6,.52)*2-1); rid=np.clip((rid-.52)/.48,0,1)
mr=np.clip(gau(1480,985,265)+gau(1700,760,180)*.8+gau(1640,330,120)*.6+gau(1560,1120,150)*.5,0,1)*ss(10,80,d)
h+=mr*(rid**1.25*215+18)
# desierto
md=ss(.30,.62,gau(1430,610,300,1.4)*1.0)*(1-ss(.35,.7,mr)); dun=ruido(60,31,3)
alt_d=92+(dun-.5)*13+np.sin(xx*.05+yy*.021+ruido(160,32,3)*14)*1.6
h=h*(1-md)+(alt_d)*md
# lago y su río al mar; por delante la tierra baja, para que se vea
ab=ss(210,90,np.hypot((xx-1000)*1.05,(yy-455)*1.25)+(ruido(70,43,4)-.5)*90); h=h*(1-ab)+np.minimum(h,62+(ruido(40,44,4)-.5)*22)*ab
lag=np.hypot((xx+wx*.3-1010)*.80,(yy+wy*.3-575)*1.12)+(ruido(60,41,3)-.5)*30
LAGO=74.
h=np.where(lag<150,h*ss(95,150,lag)+(LAGO-16*ss(95,30,lag))*(1-ss(95,150,lag)),h)
def rio(h,pts,w,prof):
    p=np.array(pts,float); u=np.linspace(0,1,1400); k=np.linspace(0,1,len(p))
    from scipy.interpolate import CubicSpline
    q=np.stack([CubicSpline(k,p[:,i])(u) for i in range(3)],1)
    m=np.full((H,W),1e9); z=np.zeros((H,W)); im=np.ones((H,W),bool); zz=np.zeros((H,W))
    ix=np.clip(q[:,0].astype(int),0,W-1); iy=np.clip(q[:,1].astype(int),0,H-1); im[iy,ix]=False; zz[iy,ix]=q[:,2]
    dd,(ay,ax)=nd.distance_transform_edt(im,return_indices=True); z=nd.gaussian_filter(zz[ay,ax],2)
    f=ss(w*2.6,w*.8,dd); return np.minimum(h,h*(1-f)+(z-prof)*f),dd,z
R=[]
for pts,w in [([(1010,520,74),(1000,470,73),(960,425,72),(930,380,70),(915,330,69)],9),([(1000,890,150),(1055,800,128),(1070,720,102),(1035,650,78)],6),([(930,940,172),(850,820,126),(880,700,100),(950,620,76)],5),([(780,1120,122),(700,1030,118),(760,930,112),(840,820,110)],4)]:
    h,dd,z=rio(h,pts,w,3.2); R.append((dd,z,w))
@njit(cache=True)
def gotas(h,n,sem,dur):
    np.random.seed(sem); H,W=h.shape
    for _ in range(n):
        x=np.random.random()*(W-3)+1; y=np.random.random()*(H-3)+1; dx=dy=0.; v=1.; a=1.; s=0.
        for k in range(70):
            i=int(x);j=int(y);u=x-i;w=y-j
            if h[j,i]<2: break
            h00=h[j,i];h10=h[j,i+1];h01=h[j+1,i];h11=h[j+1,i+1]
            gx=(h10-h00)*(1-w)+(h11-h01)*w; gy=(h01-h00)*(1-u)+(h11-h10)*u
            z=h00*(1-u)*(1-w)+h10*u*(1-w)+h01*(1-u)*w+h11*u*w
            dx=dx*.1-gx*.9; dy=dy*.1-gy*.9; l=(dx*dx+dy*dy)**.5
            if l<1e-5: break
            dx/=l;dy/=l; x+=dx;y+=dy
            if x<1 or y<1 or x>W-3 or y>H-3: break
            i2=int(x);j2=int(y);u2=x-i2;w2=y-j2
            z2=h[j2,i2]*(1-u2)*(1-w2)+h[j2,i2+1]*u2*(1-w2)+h[j2+1,i2]*(1-u2)*w2+h[j2+1,i2+1]*u2*w2
            dz=z2-z; cap=max(-dz,.01)*v*a*5
            if s>cap or dz>0:
                q=min(dz,s) if dz>0 else (s-cap)*.3
                s-=q; h[j,i]+=q*(1-u)*(1-w);h[j,i+1]+=q*u*(1-w);h[j+1,i]+=q*(1-u)*w;h[j+1,i+1]+=q*u*w
            else:
                q=min((cap-s)*.3*dur[j,i],-dz)
                for b in range(-1,3):
                    for c in range(-1,3):
                        if 0<=j+b<H and 0<=i+c<W: h[j+b,i+c]-=q/16
                s+=q
            v=max(v*v-dz*4,0.)**.5; a*=.985
dur=(.35+.9*mr+.25*ruido(80,51,4))*(1-.9*md)
llano=np.zeros((H,W)); 
for cx,cy,r in [(560,1190,118),(615,835,124),(500,560,155),(1000,985,70)]: llano=np.maximum(llano,ss(r+20,r-10,np.hypot(xx-cx,yy-cy)))
h=h.astype(np.float64); h0=h.copy(); gotas(h,420000,3,dur*(1-llano)); 
# estratos en la roca: la pared se marca en bandas
gy,gx=np.gradient(h); pen=np.hypot(gx,gy); roca=ss(.8,1.7,nd.gaussian_filter(pen,1.2))
band=np.sin(h*.62+ruido(120,61,3)*9)*.5+np.sin(h*.23+ruido(90,62,3)*7)*.8
h+=roca*(band*1.5+(ruido(9,63,3)-.5)*7)*(h>1)
gy,gx=np.gradient(h); pen=np.hypot(gx,gy)
riov=np.zeros((H,W)); riz=np.zeros((H,W))
for dd,z,w in R: q=ss(w*1.25,w*.7,dd); riz=np.where(q>riov,z,riz); riov=np.maximum(riov,q)
np.savez_compressed('isla.npz',h=h.astype('f4'),pen=pen.astype('f4'),d=d.astype('f4'),mr=mr.astype('f4'),md=md.astype('f4'),lag=lag.astype('f4'),rio=riov.astype('f4'),riz=riz.astype('f4'),llano=llano.astype('f4'),hum=ruido(140,71,5).astype('f4'))
# vistazo
from PIL import Image
L=np.clip((-gx*.6+gy*.5)*.35+.55,0,1); c=np.stack([L*.55,L*.6,L*.45],-1); c[mr>.3]*=[1.5,.8,.6]; c[md>.4]*=[1.6,1.2,.8]; c[pen>1]*=.9; c[h<0]=[.05,.2,.3]; c[(lag<118)&(h<LAGO)]=[.1,.5,.5]; c[riov>.5]=[.3,.6,.7]
Image.fromarray((np.clip(c[::-1],0,1)*255).astype('uint8')).resize((1200,900)).save('ver.jpg'); print(h.min(),h.max(),pen.mean())
