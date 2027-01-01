# Aligera los modelos escaneados (CC0) para el móvil: pocas caras, una textura de 1k, un .glb cada uno
import bpy,sys,os,math
from mathutils import Matrix
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
def carga(f):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.abspath(f)); return [o for o in bpy.data.objects if o.type=='MESH']
def saca(obs,nom):
    for im in bpy.data.images:
        if im.size[0]>1024: im.scale(1024,1024)
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{nom}.glb',use_selection=True,export_format='GLB',export_image_format='JPEG' if nom not in('helecho','mata') else 'AUTO',export_jpeg_quality=82,export_yup=True,export_animations=False); print(nom,sum(len(o.data.polygons) for o in obs),os.path.getsize(f'{OUT}/{nom}.glb')//1024,'KB')
for f,nom,n,cuales in (('mod/coastal_cliff_01/coastal_cliff_01.gltf','farallon',16000,None),('mod/boulder_01/boulder_01.gltf','penasco',4000,1),('mod/namaqualand_cliff_02/namaqualand_cliff_02.gltf','risco',12000,None),('mod/rock_moss_set_01/rock_moss_set_01.gltf','musgo',None,3),('mod/fern_02/fern_02.gltf','helecho',None,4),('mod/shrub_02/shrub_02.gltf','mata',None,2)):
    obs=carga(f)
    if cuales: obs=sorted(obs,key=lambda o:len(o.data.polygons))[:cuales]
    for o in obs:
        o.data=o.data.copy()
        if n and len(o.data.polygons)>n: bpy.context.view_layer.objects.active=o; m=o.modifiers.new('d','DECIMATE'); m.ratio=n/len(o.data.polygons); bpy.ops.object.modifier_apply(modifier='d')
    saca(obs,nom)
