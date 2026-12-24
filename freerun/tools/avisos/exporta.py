import sys,glob,os; from PIL import Image; import numpy as np
S,O=sys.argv[1:3]
N={'mision':'mision','logro_epico_mortal':'logro_epico','logro_legendario_mortal2':'logro_legendario','logro_raro_longi':'logro_raro','logro_comun_corre':'logro_comun','desafio_oro':'desafio_oro','desafio_plata':'desafio_plata','desafio_bronce':'desafio_bronce','nivel':'nivel','moneda':'moneda','xp':'xp','punto':'punto'}
for a,b in N.items():
    im=Image.open(f'{S}/{a}.png').convert('RGBA'); x=np.asarray(im).astype(float); al=x[...,3:]/255
    # color bajo lo transparente = color del borde: sin cercos oscuros al reducir
    from PIL import ImageFilter
    pm=Image.fromarray(np.uint8(x[...,:3]*al)); g=np.asarray(pm.filter(ImageFilter.GaussianBlur(6))).astype(float); ga=np.asarray(Image.fromarray(np.uint8(al[...,0]*255)).filter(ImageFilter.GaussianBlur(6))).astype(float)[...,None]/255
    rgb=np.where(al>.02,x[...,:3],np.clip(g/np.maximum(ga,.02),0,255)*(ga>.02))
    lado=160*2 if a in('moneda','xp','punto') else 720
    Image.fromarray(np.uint8(np.dstack([rgb,x[...,3]]))).resize((lado,lado),Image.LANCZOS).save(f'{O}/{b}.png',optimize=True)
    n=np.asarray(Image.open(f'{S}/{a}_n_0001.png').convert('RGB')).astype(float)/255; l=np.where(n>.04045,((n+.055)/1.055)**2.4,n/12.92)
    l[al[...,0]<.5]=(.5,.5,1); print(b,[round(float(v),2) for v in l[360,360]],round(float(l.max()),2))
    Image.fromarray(np.uint8(np.clip(l,0,1)*255)).resize((lado//2,lado//2),Image.LANCZOS).save(f'{O}/{b}_r.jpg',quality=88)
