# Figura humana de escala (de espaldas, a contraluz) sobre el mirador.  blender -b --python tools/vor/figura.py -- $PWD
import bpy, sys, math
from mathutils import Matrix
P = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=P + "/assets/characters/athlete_real.glb")
arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
for lado, s in (("l", 1), ("r", -1)):
    for hueso, g, eje in (("upperarm_", 27 * s, 'Y'), ("lowerarm_", 24, 'X')):
        b = arm.pose.bones[hueso + lado]; bpy.context.view_layer.update()
        m = arm.matrix_world @ b.matrix; c = Matrix.Translation(m.translation)
        b.matrix = arm.matrix_world.inverted() @ c @ Matrix.Rotation(math.radians(g), 4, eje) @ c.inverted() @ m
bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); piezas = []
for o in list(bpy.data.objects):
    if o.type != 'MESH' or not any(k in o.name for k in ("body", "Human.short02", "suit", "shoes")) and o.name != "Human": continue
    if "layer" in o.name: continue
    m = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); m.transform(o.matrix_world); n = bpy.data.objects.new("f", m); bpy.context.scene.collection.objects.link(n); piezas.append(n)
for o in list(bpy.data.objects):
    if o not in piezas: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT')
for o in piezas: o.select_set(True)
bpy.context.view_layer.objects.active = piezas[0]; bpy.ops.object.join(); o = bpy.context.object
d = o.modifiers.new("d", 'DECIMATE'); d.ratio = 5000 / len(o.data.polygons); bpy.ops.object.modifier_apply(modifier="d")
z = min(v.co.z for v in o.data.vertices); h = max(v.co.z for v in o.data.vertices) - z
for v in o.data.vertices: v.co.z -= z; v.co *= 1.76 / h
o.data.materials.clear(); o.data.uv_layers.remove(o.data.uv_layers[0]) if o.data.uv_layers else None
o.name = o.data.name = "figura"; print("figura", len(o.data.polygons), [round(x, 2) for x in o.dimensions])
bpy.ops.export_scene.gltf(filepath=P + "/assets/vor/figura.glb", export_format='GLB', export_animations=False)
