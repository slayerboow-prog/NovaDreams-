import bpy,sys
D='/tmp/claude-0/s/230363906054/scratchpad/lig'
for n,tri in(('cubo',260),('clima',360),('armario',200)):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{D}/pieza_{n}.glb')
    ob=[o for o in bpy.data.objects if o.type=='MESH']; [o.select_set(True) for o in ob]; bpy.context.view_layer.objects.active=ob[0]
    if len(ob)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; nombre=o.name
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0008); bpy.ops.object.mode_set(mode='OBJECT')
    o.data.calc_loop_triangles(); t0=len(o.data.loop_triangles); d=o.modifiers.new('d','DECIMATE'); d.ratio=tri/t0; d.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.object.shade_smooth_by_angle(angle=.7); o.data.calc_loop_triangles()
    bpy.ops.export_scene.gltf(filepath=f'{D}/n_{n}.glb',export_format='GLB',use_selection=True,export_yup=True,export_vertex_color='ACTIVE' if o.data.color_attributes else 'NONE',export_image_format='AUTO')
    print('LIGERA',n,t0,len(o.data.loop_triangles),nombre,[m.name for m in o.data.materials],[round(v,3) for v in o.dimensions])
