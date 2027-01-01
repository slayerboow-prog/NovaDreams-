"""Deja en el repositorio lo que el juego necesita saber de las zonas de Torrevieja aprobadas: bocas (paradas de autobús), botines y miniaturas. uso: junta_tor.py zona[:captura] ..."""
import json,sys,os
from PIL import Image
S='/tmp/claude-0/s/230363906054/scratchpad/'; R='/home/user/NovaDreams-/freerun/'; C=S+'copia/freerun/'
B=json.load(open(R+'assets/barcelona/bocas.json')); O=json.load(open(R+'assets/barcelona/botines.json')); K=json.load(open(C+'assets/barcelona/botines.json'))
for a in sys.argv[1:]:
    z,_,n=a.partition(':'); b=json.load(open(S+f'boca_{z}.json')); b=b if isinstance(b,list) else b[z]; B[z]=[q[:4] for q in b]; O[z]=K[z]
    f=S+f'capturas/{z}_{n or 1}.jpg'; d=R+f'assets/ui/thumbs/bcn_{z}.jpg'
    if os.path.exists(f) and (n or not os.path.exists(d)): im=Image.open(f); h=im.height; w=int(h*440/550); x=(im.width-w)//2; im.crop((x,0,x+w,h)).resize((440,550),Image.LANCZOS).save(d,quality=86)
    print(z,len(B[z]),'bocas',len(O[z]),'botines')
json.dump(B,open(R+'assets/barcelona/bocas.json','w'),separators=(',',':')); json.dump(O,open(R+'assets/barcelona/botines.json','w'),separators=(',',':'))
for f in('bocas.json','botines.json'): open(C+'assets/barcelona/'+f+'.n','w').write(open(R+'assets/barcelona/'+f).read()) if f=='bocas.json' else None
if os.path.exists(C+'assets/barcelona/bocas.json.n'): os.replace(C+'assets/barcelona/bocas.json.n',C+'assets/barcelona/bocas.json')
