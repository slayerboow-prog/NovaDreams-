"""Versión ligera de las piezas pesadas, para verlas de lejos: pieza_<n>_l.glb. uso: ligeras.py carpeta"""
import bpy, sys
D = sys.argv[1]
for n, tri, sale in (('a4b', 3600, 'a4b_l'), ('taxi', 3600, 'taxi_l'), ('farol_pared', 560, 'farol_pared_l')):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{D}/pieza_{n}.glb')
    ob = [o for o in bpy.data.objects if o.type == 'MESH']; bpy.ops.object.select_all(action='DESELECT')
    for o in ob: o.select_set(True)
    bpy.context.view_layer.objects.active = ob[0]
    if len(ob) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0008); bpy.ops.object.mode_set(mode='OBJECT')
    o.data.calc_loop_triangles(); t0 = len(o.data.loop_triangles); d = o.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, tri/t0); d.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.object.shade_smooth_by_angle(angle=.7) if hasattr(bpy.ops.object, 'shade_smooth_by_angle') else None
    o.data.calc_loop_triangles(); bpy.ops.export_scene.gltf(filepath=f'{D}/pieza_{sale}.glb', export_format='GLB', use_selection=True, export_yup=True, export_image_format='NONE', export_vertex_color='ACTIVE' if o.data.color_attributes else 'NONE')
    print('LIGERA', n, t0, '->', len(o.data.loop_triangles), 'materiales', [m.name for m in o.data.materials])
