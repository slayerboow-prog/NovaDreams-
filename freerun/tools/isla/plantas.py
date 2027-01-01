# Las matas escaneadas (CC0) con la mitad de caras, para el juego: mallas a pelo y una foto pequeña de la hoja por especie
import bpy,numpy as np,os
from mathutils import Matrix
Z={}
for k,ra in (('helecho',.55),('mata',.42)):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=os.path.abspath(f'juego/{k}.glb')); ob=sorted([o for o in bpy.data.objects if o.type=='MESH'],key=lambda o:o.name)
    for i,o in enumerate(ob):
        bpy.context.view_layer.objects.active=o; o.select_set(True); bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); m=o.modifiers.new('d','DECIMATE'); m.ratio=ra; bpy.ops.object.modifier_apply(modifier='d'); me=o.data; me.calc_loop_triangles(); n=len(me.loop_triangles); li=np.empty(n*3,'i4'); me.loop_triangles.foreach_get('loops',li); vi=np.empty(n*3,'i4'); me.loop_triangles.foreach_get('vertices',vi)
        v=np.empty(len(me.vertices)*3,'f4'); me.vertices.foreach_get('co',v); v=v.reshape(-1,3); v-=np.array([v[:,0].mean(),v[:,1].mean(),v[:,2].min()]); no=np.empty(len(me.loops)*3,'f4'); me.corner_normals.foreach_get('vector',no); u=np.empty(len(me.loops)*2,'f4'); me.uv_layers[0].data.foreach_get('uv',u)
        K=np.round(np.concatenate([v[vi],no.reshape(-1,3)[li],u.reshape(-1,2)[li]],1),3); _,ix,inv=np.unique(K[:,[0,1,2,6,7]],axis=0,return_index=True,return_inverse=True); K=np.concatenate([v[vi],no.reshape(-1,3)[li],u.reshape(-1,2)[li]],1)[ix]; Z[f'{k}{i}_v']=K[:,:3]; Z[f'{k}{i}_n']=K[:,3:6]; Z[f'{k}{i}_uv']=K[:,6:]; Z[f'{k}{i}_i']=inv.ravel(); print(k,i,n,len(K))
    im=[q for q in bpy.data.images if 'diff' in q.name][0]; im.scale(512,512); im.file_format='PNG'; im.filepath_raw=os.path.abspath(f'pl_{k}.png'); im.save(); print(im.channels,[m.node_tree.nodes[0].name for m in bpy.data.materials])
np.savez('plantas.npz',**Z)
