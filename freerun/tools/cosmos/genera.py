"""Ruido y sonidos propios de las explosiones cósmicas. Todo sale de números: ni imagen ni audio de nadie.
uso: python genera.py <carpeta de salida>   (necesita numpy, scipy, opencv y ffmpeg)"""
import sys,subprocess,os
import numpy as np, cv2
import scipy.signal as sg, scipy.io.wavfile as wf
D=sys.argv[1]; R=np.random.default_rng(417); N=512
def fbm(f0,oct_,ridge=False):
    o=np.zeros((N,N)); a=1; s=0
    for i in range(oct_):
        n=f0*2**i; g=R.standard_normal((n,n)); g=np.pad(g,3,'wrap'); k=N/n; m=np.float32([[1/k,0,3-.5+.5/k],[0,1/k,3-.5+.5/k]])
        v=cv2.warpAffine(g.astype('f4'),m,(N,N),flags=cv2.INTER_CUBIC|cv2.WARP_INVERSE_MAP); v=1-2*abs(v)*.6 if ridge else v; o+=a*v; s+=a; a*=.55
    return o
def u(x): r=np.argsort(np.argsort(x.ravel()))/x.size; return np.clip((x-np.percentile(x,1))/(np.percentile(x,99)-np.percentile(x,1)),0,1)
from scipy.spatial import cKDTree
P=R.random((900,2))*N; Y,X=np.mgrid[:N,:N]; d,_=cKDTree(np.concatenate([P+[i*N,j*N] for i in(-1,0,1) for j in(-1,0,1)])).query(np.c_[X.ravel(),Y.ravel()],k=2); cel=u((d[:,1]-d[:,0]).reshape(N,N))
# cv2 escribe azul-verde-rojo: R = celdas, G = crestas, B = nube
cv2.imwrite(D+'/ruido.png',(np.dstack([u(fbm(4,6)),u(fbm(6,5,True)),cel])*255).astype('u1'))
# ---- sonido
SR=44100; t=lambda s:np.arange(int(s*SR))/SR
def ru(n,lo,hi): b=sg.butter(2,[lo,hi],'band',fs=SR,output='sos'); return sg.sosfilt(b,R.standard_normal(n))
def cola(x,seg,br,sep=1.0):      # reverberación: ruido que se apaga, más oscuro cuanto más tarda
    n=int(seg*SR); e=np.exp(-6.2*np.arange(n)/n); out=[]
    for c in(0,1):
        h=ru(n,40,br)*e+ru(n,30,br*.25)*np.exp(-3.5*np.arange(n)/n)*.8; h/=np.sqrt((h**2).sum()); out.append(sg.fftconvolve(x,h))
    return np.array(out).T
def guarda(nom,x,pico=.93):
    x=np.tanh(x*1.25/np.percentile(abs(x),99.7))*pico; n=int(.012*SR); x[:n]*=np.linspace(0,1,n)[:,None]; m=int(.35*SR); x[-m:]*=(np.linspace(1,0,m)**2)[:,None]
    wf.write('/tmp/_c.wav',SR,(x*32767).astype('i2')); subprocess.check_call(['ffmpeg','-v','error','-y','-i','/tmp/_c.wav','-c:a','libvorbis','-q:a','6',D+'/'+nom+'.ogg']); print(nom,round(len(x)/SR,2),'s',os.path.getsize(D+'/'+nom+'.ogg')//1024,'KB')
mono=lambda x,w:np.array([x,x]).T*w
# GOLPE: chasquido, sub que cae de 95 a 27 Hz, metal grave que ruge (trailer), segundo latido y escombro de estrellas
def rugido(T,notas,abre,cierra,at):      # sierras desafinadas por un filtro que se abre de golpe y se va cerrando
    out=np.zeros((len(T),2))
    for c in(0,1):
        x=np.zeros(len(T))
        for f0,a in notas:
            for de in(-.011,-.004,.003,.009):
                ph=np.cumsum(f0*(1+de*(1 if c else -1))*(1-.018*np.exp(-T*9)))/SR+R.random(); x+=a*(2*(ph%1)-1)
        b=[sg.sosfilt(sg.butter(2,fc,'low',fs=SR,output='sos'),x) for fc in(140,330,800,2100)]; e=np.exp(-T*cierra)*(1-np.exp(-T*at)); k=3*np.clip(abre*e,0,1); out[:,c]=np.tanh(1.6*sum(np.clip(1-abs(k-i),0,1)*b[i] for i in range(4))/3)*np.exp(-T*.75)*(1-np.exp(-T*at))
    return out
T=t(7.5); f=27+68*np.exp(-T*7); sub=np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-T*.85)*(1-np.exp(-T*300)); f2=24+36*np.exp(-T*4); s2=np.sin(2*np.pi*np.cumsum(f2)/SR)*np.exp(-np.maximum(T-.42,0)*1.3)*(T>.42)*np.minimum((T-.42)*8,1).clip(0)
cr=ru(len(T),900,9000)*np.exp(-T*38); cu=ru(len(T),60,420)*np.exp(-T*3.2); polvo=np.zeros((len(T),2))
for i in range(420):
    p=int(R.exponential(1.2)*SR)+int(.05*SR); L=int(R.uniform(.004,.045)*SR); pa=R.random()
    if p+L<len(T): polvo[p:p+L]+=(np.sin(2*np.pi*R.uniform(600,6200)*np.arange(L)/SR)*np.hanning(L)*np.exp(-p/SR*.6)*R.uniform(.1,.6))[:,None]*[np.sqrt(pa),np.sqrt(1-pa)]
ru_=rugido(T,((36.7,1),(55,.7),(73.4,.8),(110,.45),(146.8,.25)),1.0,.9,60)
sale=ru(len(T),200,5200)*np.exp(-((T-.10)/.35)**2)*.8                 # la onda que pasa por encima
seca=1.25*sub+.6*cu+.55*cr+.35*sale; w=cola(np.tanh(seca)*.45+ru_.mean(1)*1.0+polvo.mean(1)*.25+cr*.3,5.0,1700)[:len(T)]
guarda('golpe',mono(np.tanh(2.0*sub)*.85+.55*s2+.75*cu+.30*cr+.14*sale,1)+1.25*ru_+.11*polvo+.80*w/np.percentile(abs(w),99.5))
# SUBIDA: aire y metal que se comprimen hacia el golpe (acaba en seco)
T=t(2.6); k=T/T[-1]; e=k**3.2; f=55*2**(2.2*k**2); x=sum(np.sign(np.sin(2*np.pi*np.cumsum(f*m)/SR))*a for m,a in((1,.5),(1.007,.4),(1.5,.25),(2.01,.2))); x=sg.sosfilt(sg.butter(2,900,'low',fs=SR,output='sos'),x)
air=ru(len(T),300,7000)*k**4*1.6; tr=1-.45*(np.sin(2*np.pi*np.cumsum(5+22*k)/SR)>0)*k; y=(x*1.0*e+air*.28)*tr; w=cola(y[::-1]*.4,1.4,3000)[:len(T)][::-1]; guarda('subida',np.r_[mono(y,1)+.5*w/np.percentile(abs(w),99.5)*e[:,None],np.zeros((int(.36*SR),2))])
# ALIENTO: acorde grave que respira por debajo de la escena
T=t(9); e=np.sin(np.pi*T/T[-1])**1.2; L=0;Rr=0
for f0,a in((36.7,1),(55,.8),(73.4,.6),(110,.35),(130.8,.22),(220,.10)):
    for de in(-.35,.0,.4):
        L=L+a*np.sin(2*np.pi*(f0+de)*T+R.random()*6)*(1+.5*np.sin(2*np.pi*(.11+.07*R.random())*T)); Rr=Rr+a*np.sin(2*np.pi*(f0-de*1.2)*T+R.random()*6)
# coro de aire por encima: quintas con vibrato, muy lejos
co=sum(np.sin(2*np.pi*f0*T+.9*np.sin(2*np.pi*(4.6+.3*i)*T)+i)*a for i,(f0,a) in enumerate(((293.7,.16),(440,.13),(587.3,.08),(880,.03))))*np.sin(np.pi*T/T[-1])**2; L=L+co; Rr=Rr+np.roll(co,1300)
vi=ru(len(T),180,1100)*.5*np.sin(np.pi*T/T[-1])**3; x=np.array([L+vi,Rr+np.roll(vi,900)]).T*e[:,None]; w=cola(x[:,0]*.3,3,1500)[:len(T)]; guarda('aliento',np.tanh(x*.9)*.8+w/np.percentile(abs(w),99.5)*.6,.7)
