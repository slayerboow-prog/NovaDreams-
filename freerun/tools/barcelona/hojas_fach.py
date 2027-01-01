"""Hojas de contacto para mirar fachadas: 20 por hoja, de más cerca a más lejos de un punto. uso: hojas_fach.py zona lat lon desde hasta salida"""
import sys,json,math,os
from PIL import Image,ImageDraw,ImageFont
S=os.environ['TRABAJO']; z,la,lo,a,b,o=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5]),sys.argv[6]
B=[e for e in json.load(open(S+f'osm/{z}_catastro.json'))['elements'] if 'building' in e['tags']]; g=lambda e:e.get('geometry') or e['members'][0]['geometry']
B.sort(key=lambda e:min(math.hypot((p['lat']-la)*111,(p['lon']-lo)*88) for p in g(e))); R=[]; YA={l.split('|')[0] for l in open(S+f'fichas/{z}.txt')}
for e in B:
    r=e['tags']['ref:catastro'].split('.')[-1]
    if r[:7] not in YA and r not in R and os.path.exists(S+f'fach_{z}/{r}.jpg'): R.append(r)
P=json.load(open(S+f'osm/{z}_l.json'))['elements']; pl={e['tags']['ref:catastro'].split('.')[-1]:e['tags'].get('building:levels') for e in P if 'building' in e.get('tags',{}) and 'ref:catastro' in e['tags']}
R=R[a:b]; im=Image.new('RGB',(5*400,((len(R)+4)//5)*300)); d=ImageDraw.Draw(im); f=ImageFont.load_default(20)
for i,r in enumerate(R): x,y=(i%5)*400,(i//5)*300; im.paste(Image.open(S+f'fach_{z}/{r}.jpg').resize((400,300)),(x,y)); d.rectangle((x,y,x+230,y+24),fill=(0,0,0)); d.text((x+4,y+1),f'{a+i} {r[:7]} p{pl.get(r)}',font=f,fill=(255,255,0))
im.save(o,quality=88); print(R)
