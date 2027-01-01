# Junta las láminas de Nyra y las lleva al juego
from PIL import Image
import sys,os,shutil,numpy as np
from scipy import ndimage as nd
D='/home/user/NovaDreams-/freerun/assets/historia/personas/nyra/'; T={'piel':2048,'cresta':1024,'ropa':2048,'baja':2048}
for q,t in T.items():
    hu=np.asarray(Image.open(f'ny/nyra_{q}_c.png').convert('RGB')).max(2)<4; ix=nd.distance_transform_edt(hu,return_distances=False,return_indices=True); print(q,'sin pintar %.1f%%'%(hu.mean()*100))      # donde el rayo no dio, lo de al lado
    f=lambda k,m: Image.fromarray(np.asarray(Image.open(f'ny/nyra_{q}_{k}.png').convert(m))[tuple(ix)]).resize((t,t),Image.LANCZOS)
    f('c','RGB').save(D+q+'_c.jpg',quality=92,subsampling=0); f('n','RGB').save(D+q+'_n.png',optimize=True); z=f('m','L') if os.path.exists(f'ny/nyra_{q}_m.png') else Image.new('L',(t,t)); Image.merge('RGB',(f('a','L'),f('r','L'),z)).save(D+q+'_orm.jpg',quality=90,subsampling=0)
shutil.copy('ny/nyra.glb',D+'nyra.glb'); print(*[(x,os.path.getsize(D+x)//1024) for x in sorted(os.listdir(D))])
