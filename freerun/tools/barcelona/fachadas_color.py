"""Color y rasgos de cada fachada, medidos en su foto oficial (Catastro). Guarda solo números, no fotos. uso: fachadas_color.py zona [--hoja]
pared = color que más ocupa en el centro de la foto sin cielo, suelo, cristal ni sombra; segundo = el siguiente que se le parece poco (franjas, antepechos)."""
import sys,os,json,glob,numpy as np
from PIL import Image,ImageDraw
from scipy.cluster.vq import kmeans2
S=os.environ.get('TRABAJO','./'); z=sys.argv[1]; R={}
def lab(c):
    c=np.asarray(c,float)/255; c=np.where(c>.04045,((c+.055)/1.055)**2.4,c/12.92); m=c@np.array([[.4124,.2126,.0193],[.3576,.7152,.1192],[.1805,.0722,.9505]])/np.array([.9505,1,1.089]); f=np.where(m>.008856,np.cbrt(m),7.787*m+16/116)
    return np.stack([116*f[...,1]-16,500*(f[...,0]-f[...,1]),200*(f[...,1]-f[...,2])],-1)
for f in sorted(glob.glob(S+f'fach_{z}/*.jpg')):
    a=np.asarray(Image.open(f).resize((160,120))).astype(float); H,W=a.shape[:2]; Y,X=np.mgrid[:H,:W]; r,g,b=a[...,0],a[...,1],a[...,2]; L=a.mean(2)
    cielo=(b>r*1.12)&(L>95)|(L>238); conj=np.zeros((H,W),bool)
    for x in range(W):      # el cielo baja desde arriba hasta la primera cosa que no lo es
        y=0
        while y<H and (cielo[y,x] or (abs(r[y,x]-b[y,x])<14 and L[y,x]>205)): conj[y,x]=True; y+=1
    k=~conj&(Y<H*.72)&(Y>H*.10)&(np.abs(X-W/2)<W*.33)&(L>58)&(L<236)&~((g>r*1.06)&(g>b*1.06))
    if k.sum()<400: continue
    P=a[k]; q=lab(P); pe=np.exp(-((X[k]-W/2)/(W*.24))**2); c,l=kmeans2(q,6,seed=2,minit='++'); pp=np.array([pe[l==i].sum()*(1.0 if c[i][0]>42 else .35) for i in range(6)]); o=np.argsort(-pp); med=lambda i:np.median(P[l==i],0)
    i=o[0]; j=next((n for n in o[1:] if np.linalg.norm(c[n]-c[i])>17 and pp[n]>.10*pp.sum()),None)
    def limpia(v):      # las fotos llevan un tinte azulado y mucho contraste: se compensa y se lleva a la claridad de un revoco a la luz del día
        v=np.asarray(v)*np.array([1.07,1.0,.88]); v[2]=min(v[2],(v[0]+v[1])/2*1.0) if v[0]>v[1]*.93 else v[2]; v[0]=max(v[0],v[1]*.93) if v[2]<=v[1]*1.12 else v[0]; m=v.max(); v=v/m*min(250,max(m*1.22,110)); return [round(float(t)/255,3) for t in v]
    ho=np.abs(np.diff(L,axis=0))[int(H*.1):int(H*.7),int(W*.25):int(W*.75)].mean(1); R[os.path.basename(f)[:-4]]={'pared':limpia(med(i)),'segundo':limpia(med(j)) if j is not None else None,'cuota':round(float(pp[i]/pp.sum()),2),'ladrillo':bool(c[i][1]>11 and c[i][2]>13 and c[i][0]<66)}
json.dump(R,open(S+f'osm/{z}_fachadas.json','w')); print(z,'fachadas medidas',len(R),'con segundo color',sum(v['segundo'] is not None for v in R.values()),'ladrillo',sum(v['ladrillo'] for v in R.values()))
if '--hoja' in sys.argv:
    F=[S+f'fach_{z}/{k}.jpg' for k in list(R)[:40]]; im=Image.new('RGB',(8*230,5*200)); d=ImageDraw.Draw(im)
    for n,f in enumerate(F):
        x,y=(n%8)*230,(n//8)*200; v=R[os.path.basename(f)[:-4]]; im.paste(Image.open(f).resize((230,165)),(x,y)); t=lambda c:tuple(int(q*255) for q in c); d.rectangle((x,y+165,x+150,y+200),fill=t(v['pared'])); d.rectangle((x+150,y+165,x+230,y+200),fill=t(v['segundo'] or v['pared']))
    im.save(S+f'hoja_{z}.jpg')
