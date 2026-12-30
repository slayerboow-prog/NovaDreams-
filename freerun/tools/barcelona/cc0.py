"""Baja materiales CC0 de Poly Haven y los deja en dos texturas por material: color (con su sombra de rincón) y relieve+rugosidad."""
import sys,json,io,os,urllib.request,concurrent.futures as cf,numpy as np
from PIL import Image
out,tmp=sys.argv[1:3]; UA={'User-Agent':'asset-fetch/0.1'}
def get(u):
    f=tmp+'/'+u.split('/')[-1]
    if not os.path.exists(f): open(f,'wb').write(urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=60).read())
    return f
M={'adoquin':('cobblestone_floor_08',1024),'revoco':('painted_plaster_wall',1024),'montjuic':('large_sandstone_blocks_01',1024),'ladrillo':('church_bricks_03',512),'piedra':('sandstone_blocks_08',1024),'silleria':('medieval_blocks_05',1024),'teja':('clay_roof_tiles_02',512),'azotea':('terracotta_floor_tiles',512),'asfalto':('asphalt_02',512),'corteza':('bark_platanus',512),'losa':('concrete_pavement',512),'hormigon':('concrete_wall_006',512)}
def uno(k):
    n,s=M[k]; j=json.loads(urllib.request.urlopen(urllib.request.Request('https://api.polyhaven.com/files/'+n,headers=UA),timeout=40).read())
    b=lambda q: j[q]['1k']['jpg']['url']; I=lambda q: Image.open(get(b(q))).convert('RGB').resize((s,s),Image.LANCZOS)
    d=np.array(I('Diffuse')).astype(float); no=np.array(I('nor_gl')); 
    if 'arm' in j: a=np.array(I('arm')); ao,ro=a[...,0]/255.,a[...,1]
    else: ro=np.array(I('Rough'))[...,0]; ao=np.array(I('AO'))[...,0]/255. if 'AO' in j else np.ones(ro.shape)
    d*=(.45+.55*ao)[...,None]; Image.fromarray(d.clip(0,255).astype(np.uint8)).save(f'{out}/{k}_c.jpg',quality=88); Image.fromarray(np.dstack([no[...,0],no[...,1],ro])).save(f'{out}/{k}_n.png'); return k,n,d.mean((0,1)).round()
for r in cf.ThreadPoolExecutor(5).map(uno,M): print(*r)
j=json.loads(urllib.request.urlopen(urllib.request.Request('https://api.polyhaven.com/files/kloppenheim_06_puresky',headers=UA),timeout=40).read()); f=get(j['hdri']['2k']['hdr']['url']); open(out+'/cielo.hdr','wb').write(open(f,'rb').read()); print('cielo',os.path.getsize(f))
for m in ('street_lamp_02','exterior_aircon_unit','utility_box_01','metal_trash_can','rollershutter_door','horse_statue_01','gothic_statue','concrete_cat_statue','bronze_whale_statue','bull_head','concrete_road_barrier','cement_bag','football','flood_lights','covered_car'):
    j=json.loads(urllib.request.urlopen(urllib.request.Request('https://api.polyhaven.com/files/'+m,headers=UA),timeout=40).read()); g=j['gltf']['1k']['gltf']; d=tmp+'/../m/'+m; os.makedirs(d+'/textures',exist_ok=True); L=[(g['url'],m+'.gltf')]+[(v['url'],k) for k,v in g['include'].items()]
    for u,k in L:
        q=d+'/'+k; assert '..' not in k
        os.makedirs(os.path.dirname(q),exist_ok=True)
        if not os.path.exists(q): open(q,'wb').write(urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=60).read())
    G=json.load(open(d+'/'+m+'.gltf')); print(m,[ (x.get('name')) for x in G['meshes']],'tri',sum(G['accessors'][p['indices']]['count']//3 for x in G['meshes'] for p in x['primitives']),[ (t['name']) for t in G['materials']])
