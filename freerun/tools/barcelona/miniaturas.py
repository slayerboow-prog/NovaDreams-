from PIL import Image,ImageEnhance
import sys
S='/tmp/claude-0/s/230363906054/scratchpad/'; T=S+'copia/freerun/assets/ui/thumbs/'
import glob; r=Image.open(sorted(glob.glob(T+'*.jpg'))[0]); print('tamaño de las demás', r.size); W,H=r.size
for n,f in (('gotic','fotos/2_catedral'),('rambla','fotos_rambla/M2_salida'),('fabra','fotos_fabra/M2_salida'),('macba','fotos_macba/M3_plaza'),('forum','fotos/F7_rampas')):
    a=Image.open(S+f+'.png').convert('RGB'); k=max(W/a.width,H/a.height); a=a.resize((int(a.width*k)+1,int(a.height*k)+1),Image.LANCZOS); x=(a.width-W)//2; y=(a.height-H)//2; ImageEnhance.Brightness(a.crop((x,y,x+W,y+H))).enhance(1.12).save(T+f'bcn_{n}.jpg',quality=86)
