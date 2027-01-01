"""Tipo y color de la acera delante de cada edificio, medido en su foto oficial de fachada (Catastro). 0 = adoquín rosado, 1 = gris, 2 = cemento verde. No se guarda ninguna foto, solo el dato.
uso: aceras_lee.py zona [hoja.jpg]"""
import sys,json,os,glob,numpy as np
from PIL import Image,ImageDraw
S=os.environ.get('TRABAJO','./'); z=sys.argv[1]; R=[]; H=[]
B={}
for e in json.load(open(S+f'osm/{z}_catastro.json'))['elements']:
    r=e.get('tags',{}).get('ref:catastro')
    if r and 'building' in e['tags']: g=e.get('geometry') or e['members'][0]['geometry']; B.setdefault(r.split('.')[-1],(sum(p['lat'] for p in g)/len(g),sum(p['lon'] for p in g)/len(g)))
for f in sorted(glob.glob(S+f'fach_{z}/*.jpg')):
    k=os.path.basename(f)[:-4]
    if k not in B: continue
    a=np.asarray(Image.open(f).convert('RGB').resize((320,240))).astype(float)[150:236]; r,v,b=a[...,0],a[...,1],a[...,2]; l=a.mean(2); ok=(l>45)&(l<240); sat=(a.max(2)-a.min(2))/(a.max(2)+1)
    ve=ok&(v>r*1.035)&(v>b*1.015)&(sat>.045)&(sat<.45)&(l<190); ro=ok&(r>v*1.075)&(r>b*1.06)&(sat<.45)&(v<b*1.25); gr=ok&(sat<.13)
    # la acera es una banda: se mira qué fracción de cada fila ocupa cada color y se queda la mejor banda de 12 filas
    F=lambda m: max(m[i:i+14].mean() for i in range(0,72,4)); fv,fr=F(ve),F(ro); c=2 if fv>.40 and fv>fr*.9 else 0 if fr>.30 else -1
    if c<0: continue
    m={2:ve,0:ro,1:gr}[c]; R.append([round(B[k][0],6),round(B[k][1],6),c,[int(q) for q in np.median(a[m],0)]]); H.append((f,c))
json.dump(R,open(S+f'osm/{z}_aceras.json','w')); n=[sum(r[2]==c for r in R) for c in range(3)]; print(z,len(R),'aceras: rosado',n[0],'gris',n[1],'verde',n[2],'| color',[np.median([r[3] for r in R if r[2]==c],0).round().tolist() if n[c] else None for c in range(3)])
if len(sys.argv)>2:
    im=Image.new('RGB',(1750,1080)); d=ImageDraw.Draw(im); i=0
    for c in range(3):
        L=[f for f,k in H if k==c]; 
        for f in L[::max(1,len(L)//10)][:10]: a=Image.open(f); w,h=a.size; x,y=i%5*350,i//5*180; im.paste(a.crop((0,int(h*.5),w,h)).resize((350,175)),(x,y)); d.text((x+5,y+5),'RGV'[c],fill=(255,255,0),stroke_width=2,stroke_fill=(0,0,0)); i+=1
    im.save(S+sys.argv[2],quality=88)
