import json,urllib.request,os,concurrent.futures as cf,subprocess
T="white_sandstone_bricks_03 yellow_stone_wall sandstone_blocks_04 medieval_blocks_05 sandstone_cracks clay_roof_tiles_02 cliff_side dry_ground_rocks weathered_brown_planks clay_plaster worn_plaster_wall rock_face_03".split()
M="island_tree_01 island_tree_02 searsia_lucida searsia_burchellii grass_medium_01 shrub_01 fern_02 namaqualand_cliff_02 mountainside namaqualand_boulder_03 namaqualand_boulders_01 ceramic_vase_02 planter_pot_clay potted_plant_02 wicker_basket_01 wooden_bucket_01 wine_barrel_01 wooden_lantern_01 periwinkle_plant".split()
def js(n): return json.loads(subprocess.check_output(['curl','-sf','https://api.polyhaven.com/files/'+n]))
def get(j):
    u,p=j
    if os.path.exists(p) and os.path.getsize(p): return
    os.makedirs(os.path.dirname(p),exist_ok=True); subprocess.check_call(['curl','-sf','-m','200','-o',p,u])
jobs=[]
for n in T:
    f=js(n); 
    for k,s in(('Diffuse','diff'),('nor_gl','nor'),('Rough','rough'),('AO','ao'),('Displacement','disp')):
        if k in f: jobs.append((f[k]['1k']['jpg']['url'],f'tex/{n}_{s}.jpg'))
for n in M:
    g=js(n)['gltf']['1k']['gltf']; jobs.append((g['url'],f'mod/{n}/{n}.gltf'))
    for r,i in g['include'].items(): jobs.append((i['url'],f'mod/{n}/{r}'))
with cf.ThreadPoolExecutor(12) as e: list(e.map(get,jobs))
print(len(jobs))
