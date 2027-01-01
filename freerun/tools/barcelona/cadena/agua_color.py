"""Pone el color real del mar en un mapa ya generado. agua_color.py zona la0 lo0 la1 lo1"""
import sys,os,types,json,numpy as np
S='/tmp/claude-0/s/230363906054/scratchpad/'; z,*b=sys.argv[1:6]; sys.path.insert(0,S+'tubo'); os.environ.update(CARACTER='costa',SIN_LASER='1',ORTO=S+f'orto_{z}.npz',ALT=S+f'alt_{z}.npz',VIALS=S+f'osm/{z}_municipal.json',BORD=S+f'osm/{z}_bord.json',FICHAS=S+'fichas/torre.txt')
sys.argv=['d',S+f'osm/{z}_l.json',S+f'mdt_{z}.tif',S+'salida_zz',*b,'1',S+f'osm/{z}_comercios.json',S+'copia/freerun/assets/fonts/BarlowCondensed-600.woff2',S+'osm/horizonte.json',S+'osm/sagrada.json']
L=open(S+'tubo/distrito.py').read().split('\n'); k=next(i for i,l in enumerate(L) if l.startswith('import mar as _mar')); m=types.ModuleType('dd'); sys.modules['dd']=m; m.__dict__['__name__']='dd'; exec(compile('\n'.join(L[:k+1]),'d','exec'),m.__dict__)
import color_suelo; from PIL import Image
man=json.load(open(S+f'copia/freerun/assets/barcelona/{z}/distrito.json')); f=S+f'copia/freerun/assets/barcelona/{z}/mapa_color.jpg'; C=np.asarray(Image.open(f)).astype(np.float32); N=C.shape[0]
R,den,X,Z,px=color_suelo.foto(m,*man['mapa'],N); C=color_suelo.agua(m,C,R,den,X,Z,px); Image.fromarray(C.clip(0,255).astype(np.uint8)).save(f,quality=90)
