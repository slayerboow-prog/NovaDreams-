"""Árboles y suelo de los parques que el mapa no tiene, medidos: copas = verde en la foto aérea y de 2,5 a 28 m de alto en el láser (ICGC, CC BY 4.0), fuera de los edificios.
Los apunta en el inventario de la zona. uso: arboles_foto.py zona [--mide] (compara con los árboles que sí están en OpenStreetMap)"""
import sys, json, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
S=__import__('os').environ.get('TRABAJO','./'); z=sys.argv[1]; o=np.load(S+f'orto_{z}.npz'); a=np.load(S+f'alt_{z}.npz'); la1,lo0=float(o['lat1']),float(o['lon0']); H,W=o['im'].shape[:2]; dla,dlo=float(o['dla']),float(o['dlo']); MY,MX=111200,83300
SL=bool(__import__('os').environ.get('SIN_LASER'))      # fuera de Cataluña no hay láser: copas solo por color y sombra
mh,mw=int(H*dla*MY/.5),int(W*dlo*MX/.5)      # rejilla de medio metro
R=np.asarray(Image.fromarray(o['im']).resize((mw,mh),Image.BOX)).astype(float); h=np.asarray(Image.fromarray(a['h']).resize((mw,mh),Image.BILINEAR)); px=lambda la,lo:((lo-lo0)*MX/.5,(la1-la)*MY/.5)
d=json.load(open(S+f'osm/{z}_l.json')); d=d.get('elements',d); T=lambda e:e.get('tags',{}); ed=Image.new('L',(mw,mh),0); q=ImageDraw.Draw(ed)
def anillos(e): return [e['geometry']] if e['type']=='way' and e.get('geometry') else [m['geometry'] for m in e.get('members',[]) if m.get('geometry') and m.get('role')!='inner']
for e in d:
    if 'building' in T(e) or 'building:part' in T(e):
        for g in anillos(e):
            if len(g)>2: q.polygon([px(p['lat'],p['lon']) for p in g],fill=255)
ed=np.asarray(ed.filter(ImageFilter.MaxFilter(5)))>0; s=R.sum(2)+1; verde=(R[...,1]/s>.352)&(2*R[...,1]-R[...,0]-R[...,2]>6); copa=(R[...,1]>R[...,0]*.90)&(R[...,1]>R[...,2]*1.05)&(s<430)&((h>2.2)&(h<28)|SL)&~ed
c=np.asarray(Image.fromarray((copa*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))).astype(float)/255; hs=np.asarray(Image.fromarray((np.where(copa,h,0)*9).clip(0,255).astype(np.uint8)).filter(ImageFilter.BoxBlur(2))).astype(float)/9; v=c*2+hs*.12
if SL:                                   # verde de verdad: ni mar (sin rojo), ni sombra (azulada), ni roca
    r0,g0,b0=(R[...,k] for k in range(3)); copa=(g0>r0*.97)&(g0>b0*float(__import__('os').environ.get('VB','1.13')))&(r0>g0*.72)&(s>95)&(s<400)&~ed
    c=np.asarray(Image.fromarray((copa*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6))).astype(float)/255; hs=np.where(c>.2,4.5,0.); v=c*2
    co=Image.new('L',(mw,mh),0); w=ImageDraw.Draw(co)      # la orilla tiene algas y rocas verdosas: a menos de 6 m de la costa, solo lo que esté en el mapa
    for e in d:
        if T(e).get('natural') in('coastline','water') or T(e).get('man_made') in('pier','breakwater','quay'):
            for g in anillos(e): w.line([px(p['lat'],p['lon']) for p in g],fill=255,width=24)
    c=np.where(np.asarray(co)>0,0,c)
ys,xs=np.nonzero((c>(.38 if SL else .45))&(hs>1.6)); L=[]; oc=np.zeros((mh,mw),bool)
for i in np.argsort(-v[ys,xs]):      # de la copa más clara a la menos, sin repetir dentro de la misma copa (5,5 a 10 m según su altura)
    y,x=ys[i],xs[i]
    if oc[y,x]: continue
    L.append((la1-y*.5/MY,lo0+x*.5/MX,float(h[y,x]))); rr=int(2*max(5.5,min(.85*float(hs[y,x])+1.5,10))); y0,y1,x0,x1=max(y-rr,0),y+rr+1,max(x-rr,0),x+rr+1; g=np.ogrid[y0:min(y1,mh),x0:min(x1,mw)]; oc[y0:y1,x0:x1]|=(g[0]-y)**2+(g[1]-x)**2<rr*rr
OS=[(e['lat'],e['lon']) for e in d if e['type']=='node' and T(e).get('natural')=='tree']; D=lambda p,q:math.hypot((p[0]-q[0])*MY,(p[1]-q[1])*MX)
if OS: print(z,'OSM',len(OS),'con copa detectada a menos de 4 m: %.0f %%'%(100*np.mean([min(D(t,q_) for q_ in L)<4 for t in OS])), 'dentro de la máscara: %.0f %%'%(100*np.mean([bool(c[min(int(px(*t)[1]),mh-1),min(int(px(*t)[0]),mw-1)]>.3) if 0<=px(*t)[1]<mh and 0<=px(*t)[0]<mw else False for t in OS])))
SU={}
for e in d:
    if T(e).get('leisure') in('park','garden'):
        m=Image.new('L',(mw,mh),0); w=ImageDraw.Draw(m)
        for g in anillos(e):
            if len(g)>2: w.polygon([px(p['lat'],p['lon']) for p in g],fill=255)
        k=(np.asarray(m)>0)&(h<1.0)&~ed&(c<.2)
        if k.sum()<60: continue
        r=R[k]; ve=verde[k].mean(); cl=(r.mean(1)>(112 if SL else 125))&(r[:,0]>r[:,2]*(1.09 if SL else 1.16)); SU[str(e['id'])]='cesped' if ve>.45 else 'tierra' if cl.mean()>.35 else 'duro'
import collections; print(z,'árboles medidos',len(L),'parques',dict(collections.Counter(SU.values())))
# suelo sin asfaltar fuera de los parques: casillas de 2 m, unidas por filas
B=4; hb,wb=mh//B,mw//B; blo=lambda m:m[:hb*B,:wb*B].reshape(hb,B,wb,B).mean((1,3)); tapa=np.asarray(Image.fromarray((ed*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7)))>0; r_,g_,b_=(R[...,k] for k in range(3)); vg=((g_>r_*.96)&(g_>b_*1.06))|((g_>r_*.89)&(g_>b_*1.05)&(R.mean(2)<118))|copa; ti=(r_>b_*1.17)&(r_<g_*1.22)&(R.mean(2)>85)&~vg&(h<2); MO={}
for nom,m in (('verde',vg),('tierra',ti)):
    f=(blo((m&~tapa).astype(float))>.5); f=np.asarray(Image.fromarray((f*255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5)))>127; L_=[]
    for y in range(hb):
        x=0
        while x<wb:
            if f[y,x]:
                x1=x
                while x1<wb and f[y,x1]: x1+=1
                if x1-x>=3: L_.append([la1-y*B*.5/MY,lo0+x*B*.5/MX,la1-(y+1)*B*.5/MY,lo0+x1*B*.5/MX])
                x=x1
            else: x+=1
    MO[nom]=L_
print(z,'monte m2',{k:round(sum((q_[0]-q_[2])*MY*(q_[3]-q_[1])*MX for q_ in v_)) for k,v_ in MO.items()})
if '--mide' not in sys.argv:
    p=S+f'osm/{z}_municipal.json'; M=json.load(open(p)); ya=OS+[(q_[0],q_[1]) for q_ in M['arbres']]; n=0
    for t in L:
        if all(D(t,q_)>4 for q_ in ya): M['arbres'].append([t[0],t[1],'']); n+=1
    M['suelo_parques']=SU; M['monte']=MO; json.dump(M,open(p,'w')); print('añadidos',n)
im=Image.fromarray(R.astype(np.uint8)); w=ImageDraw.Draw(im)
for t in L: x,y=px(t[0],t[1]); w.ellipse((x-3,y-3,x+3,y+3),outline=(255,0,0))
im.save(S+f'arb_{z}.jpg')
