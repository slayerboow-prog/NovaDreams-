"""Sonidos de Barcelona: recorta, iguala y cierra en bucle grabaciones CC0 (ver CREDITS.md); lo que no hay grabado se sintetiza. -> assets/barcelona/son/*.ogg"""
import subprocess, numpy as np, os, glob, sys
S='/tmp/claude-0/s/230363906054/scratchpad/son/'; O=sys.argv[1]; os.makedirs(O, exist_ok=True); HZ=32000
from scipy.signal import butter, sosfilt
def lee(f): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(HZ),'-f','f32le','-'],capture_output=True).stdout,np.float32).astype(float)
def fil(x,f,t): return sosfilt(butter(3,f,t,fs=HZ,output='sos'),x)
def rms(x): return np.sqrt((x**2).mean())
def bucle(x,seg,f=1.5):      # el final se funde con el principio: no se oye el corte
    n=int(seg*HZ); k=int(f*HZ); 
    if len(x)<n+k: n=len(x)-k
    y=x[:n].copy(); r=np.sqrt(np.linspace(0,1,k)); y[:k]=x[:k]*r+x[n:n+k]*np.sqrt(1-np.linspace(0,1,k)); return y
def guarda(n,x,db=-20,q=3):
    x=x*10**(db/20)/max(rms(x),1e-9); p=np.abs(x).max(); x=x if p<.98 else np.tanh(x/p*1.6)*.95/np.tanh(1.6)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(HZ),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),O+'/'+n+'.ogg'],input=x.astype(np.float32).tobytes()); print(n,round(len(x)/HZ,1),'s',os.path.getsize(O+'/'+n+'.ogg')//1000,'kB')
def tranquilo(x,seg):      # el tramo más parejo de una grabación larga
    n=int(seg*HZ); w=int(.5*HZ); e=np.array([rms(x[i:i+w]) for i in range(0,len(x)-w,w)]); k=n//w; m=min(range(max(1,len(e)-k)),key=lambda i:e[i:i+k].std()/max(e[i:i+k].mean(),1e-6)); return x[m*w:m*w+n]
rn=np.random.default_rng(4); ruido=lambda s: rn.standard_normal(int(s*HZ)); T=lambda s: np.arange(int(s*HZ))/HZ
# aire
guarda('viento_calle',bucle(fil(tranquilo(lee(S+'mas/park_ambience_wind.wav'),24),60,'high'),20),-24)
L=[lee(f) for f in sorted(glob.glob(S+'wind1*/wind*.wav'))]; print('vientos',[round(len(x)/HZ) for x in L],[round(20*np.log10(rms(x)),1) for x in L])
guarda('viento_alto',bucle(L[1],18),-20)
t=T(9.5); x=fil(ruido(9.5),(180,1500),'band')*(1+.35*np.sin(6.2832*t*.63+1)*np.sin(6.2832*t*.21)); guarda('aire_oidos',bucle(x+.35*fil(ruido(9.5),(1800,5200),'band'),8),-18)
# ciudad
c=lee(S+'mas/gatve%20Varniu_2.ogg'); guarda('trafico',bucle(fil(c,900,'low'),min(24,len(c)/HZ-2)),-24)
b=lee(S+'mas/park_ambience_birds.wav'); guarda('pajaros',bucle(fil(tranquilo(b,30),500,'high'),26),-24)
# murmullo de gente: la grabación de voces, en varias capas a distinta altura para que no se entienda ni se reconozca a nadie
v=lee([f for f in glob.glob(S+'crowd*/*.ogg')][0]); print('voces',len(v)/HZ); n=int(17*HZ); m=np.zeros(n)
for k in range(9):
    r=rn.uniform(.78,1.12); w=np.interp(np.arange(0,len(v)-1,r),np.arange(len(v)),v); w=np.tile(w,int(np.ceil(n/len(w)))+1); o=rn.integers(0,len(w)-n); m+=w[o:o+n]*rn.uniform(.5,1)
guarda('gente',bucle(fil(fil(m,1900,'low'),160,'high'),15),-24)
# alcantarilla: caudal lejano, goteo con eco
def eco(x,g=.55,s=2.2): h=rn.standard_normal(int(s*HZ))*np.exp(-T(s)*6.9/s); h=fil(h,2600,'low'); y=np.convolve(x,h)[:len(x)] if len(x)<9000 else np.fft.irfft(np.fft.rfft(x,len(x)+len(h))*np.fft.rfft(h,len(x)+len(h)))[:len(x)]; return x+g*y/max(np.abs(y).max(),1e-9)*np.abs(x).max()
r=lee(S+'mas/park_ambience_river.wav'); guarda('agua',bucle(fil(tranquilo(r,18),1500,'low'),14),-24)
x=np.zeros(int(16*HZ))
for k in range(26): i=rn.integers(0,len(x)-HZ//2); t=T(.09); f=rn.uniform(900,2300); x[i:i+len(t)]+=np.sin(6.2832*(f*t+f*3.2*t*t))*np.exp(-t*55)*rn.uniform(.2,1)
guarda('goteo',bucle(eco(x,1.0,2.6)+.02*fil(ruido(16),220,'low'),14),-27)
t=T(10); guarda('interior',bucle(fil(ruido(10),(70,320),'band')+.25*np.sin(6.2832*100*t)*.2,8),-30)
# mis pasos, por superficie
F=S+'mas/x_Fantozzi-footsteps/Fantozzi-footsteps/flac/'
def paso(x): 
    x=x-x.mean(); k=np.argmax(np.abs(x)>np.abs(x).max()*.12); x=x[max(0,k-int(.004*HZ)):][:int(.34*HZ)]; x[-int(.05*HZ):]*=np.linspace(1,0,min(int(.05*HZ),len(x))) if len(x)>int(.05*HZ) else 1; return x/np.abs(x).max()
P=[paso(lee(f)) for f in sorted(glob.glob(F+'*Stone*'))]; A=[paso(lee(f)) for f in sorted(glob.glob(F+'*Sand*'))]; Q=[paso(lee(f)) for f in sorted(glob.glob(S+'footsteps-0/*.ogg'))]; M=[paso(lee(f)) for f in sorted(glob.glob(S+'mas/x_metal*/*.wav'))[:25:4]]
def pg(n,x,db): subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(HZ),'-ac','1','-i','-','-c:a','libvorbis','-q:a','3',O+'/'+n+'.ogg'],input=(x*10**(db/20)).astype(np.float32).tobytes())
for i,x in enumerate(P[:6]): pg(f'paso_piedra{i}',x,-5)
for i,x in enumerate(A[:4]): pg(f'paso_arena{i}',x,-7)
for i in range(4):
    x=P[i]; t=np.arange(len(x))/HZ; pg(f'paso_teja{i}',np.clip(x*.7+.5*np.sin(6.2832*(1150+170*i)*t)*np.exp(-t*48)+.25*np.sin(6.2832*(2380+210*i)*t)*np.exp(-t*70),-1,1),-6)
    x=M[i]; t=np.arange(len(x))/HZ; pg(f'paso_metal{i}',np.clip(x*.6+.35*np.sin(6.2832*(410+60*i)*t)*np.exp(-t*13)+.2*np.sin(6.2832*(1270+90*i)*t)*np.exp(-t*20),-1,1),-7)
    x=Q[i%len(Q)]; t=np.arange(len(x))/HZ; pg(f'paso_madera{i}',np.clip(x*.6+.7*np.sin(6.2832*(135+14*i)*t)*np.exp(-t*34),-1,1),-6)
    x=np.r_[P[i],np.zeros(int(1.1*HZ))]; pg(f'paso_tunel{i}',np.clip(eco(x,.42,1.2),-1,1),-7)
    t=T(.42); w=fil(ruido(.42),(500,4200),'band')*np.exp(-t*11)*np.minimum(t*90,1); w=w/np.abs(w).max(); y=np.zeros(len(t)); y[:len(P[i])]+=P[i][:len(t)]*.4; pg(f'paso_agua{i}',np.clip(w*.8+y,-1,1),-7)
# roce de ropa y caída
t=T(.28); x=fil(ruido(.28),(900,5200),'band')*np.sin(np.pi*t/.28)**2*(1+.6*np.sin(6.2832*31*t)); pg('ropa',x/np.abs(x).max(),-12)
for i in range(2): t=T(.55); x=.9*np.sin(6.2832*(62-22*t+6*i)*t)*np.exp(-t*13); x[:len(P[i])]+=P[i]*.55; pg(f'cae{i}',np.clip(x,-1,1),-3)
g=[lee(f) for f in sorted(glob.glob(S+'solo-seagull*/Seagull_Ambient_[1235].wav'))]
for i,x in enumerate(g): guarda(f'gaviota{i}',eco(fil(x,300,'high'),.35,1.4)[:int(3.5*HZ)],-22)
print('total kB',sum(os.path.getsize(f) for f in glob.glob(O+'/*.ogg'))//1000,len(glob.glob(O+'/*.ogg')))
