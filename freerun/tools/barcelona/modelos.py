"""Modelos CC0 aligerados para el móvil: une, reduce triángulos, texturas a 512 y exporta como pieza_*.glb"""
import bpy, sys, os
src, out = sys.argv[1:3]
L = {'farol_pared': ('street_lamp_02', None, 1500), 'clima': ('exterior_aircon_unit', ['exterior_aircon_unit_rusted'], 700), 'armario': ('utility_box_01', None, 500), 'cubo': ('metal_trash_can', ['Cylinder.003','Cylinder.002','Cylinder','Cylinder.001'], 900), 'persiana': ('rollershutter_door', ['Plane.002'], 300), 'e_caballo': ('horse_statue_01', None, 2600), 'e_gotica': ('gothic_statue', None, 2600), 'e_gato': ('concrete_cat_statue', None, 1800), 'e_ballena': ('bronze_whale_statue', None, 1800), 'e_toro': ('bull_head', None, 1800), 'barrera': ('concrete_road_barrier', None, 500), 'saco': ('cement_bag', None, 400), 'pelota': ('football', ['Football_01_inflated'], 400), 'foco': ('flood_lights', None, 900), 'coche_tapado': ('covered_car', None, 2600)}
for n, (m, solo, tri) in L.items():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{src}/{m}/{m}.gltf')
    ob = [o for o in bpy.data.objects if o.type == 'MESH']; el = [o for o in ob if solo is None or o.data.name in solo or o.name in solo] or ob[:1]
    for o in ob:
        if o not in el: bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in el: o.select_set(True); o.parent = None if o.parent is None else o.parent
    bpy.context.view_layer.objects.active = el[0]; bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM'); bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if o.data.shape_keys: o.shape_key_clear()
    n0 = len(o.data.polygons); o.data.calc_loop_triangles(); t0 = len(o.data.loop_triangles); d = o.modifiers.new('d', 'DECIMATE'); d.ratio = min(1, tri/t0); bpy.ops.object.modifier_apply(modifier='d')
    c = [v.co for v in o.data.vertices]; mn = [min(v[i] for v in c) for i in range(3)]; mx = [max(v[i] for v in c) for i in range(3)]
    for v in o.data.vertices: v.co.x -= (mn[0]+mx[0])/2; v.co.z -= mn[2]; v.co.y -= mx[1] if n in ('farol_pared', 'clima', 'persiana') else (mn[1]+mx[1])/2      # la espalda, en la pared
    for im in bpy.data.images:
        if im.size[0] > 512: im.scale(512, 512)
    o.data.calc_loop_triangles(); bpy.ops.export_scene.gltf(filepath=f'{out}/pieza_{n}.glb', export_format='GLB', use_selection=True, export_yup=True, export_image_format='JPEG', export_jpeg_quality=82)
    print('MODELO', n, 'tri', t0, '->', len(o.data.loop_triangles), 'medidas', [round(mx[i]-mn[i], 2) for i in range(3)], 'MB', round(os.path.getsize(f'{out}/pieza_{n}.glb')/1e6, 2), [m.name for m in o.data.materials])
