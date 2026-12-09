## Monta el modelo pintado (paint.py) en el esqueleto UAL del juego:
##  1. copia ligera de la malla con UV y la textura horneada desde el color por vértice de la densa;
##  2. la escala y centra sobre el maniquí UAL;
##  3. baja los brazos del esqueleto hasta los de la malla (está con los brazos caídos), pesa con
##     pesos automáticos en esa pose y vuelve a la pose T de reposo del juego, de modo que el
##     esqueleto queda idéntico al del maniquí y la malla, en pose T.
## Uso: blender -b --python rig.py -- painted.blend UAL1_Standard.glb out.glb tex.png
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
PAINTED, UAL, OUT, TEX = argv[:4]
FACES = int(argv[4]) if len(argv) > 4 else 40000

bpy.ops.wm.open_mainfile(filepath=PAINTED)
dense = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
dense.name = "Dense"

# ---- maniquí UAL: altura y esqueleto
bpy.ops.import_scene.gltf(filepath=UAL)
arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
ual_meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o is not dense]
zs = [(o.matrix_world @ v.co).z for o in ual_meshes for v in o.data.vertices]
ual_h = max(zs) - min(zs)
ual_z0 = min(zs)
for o in ual_meshes:
    bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
arm.animation_data_clear()
arm.matrix_world = Matrix.Identity(4) @ arm.matrix_world
print("UAL height", ual_h, "z0", ual_z0)

def bone_head(name):
    return arm.matrix_world @ arm.data.bones[name].head_local

# ---- escala y centrado de la malla densa
V = np.array([v.co[:] for v in dense.data.vertices])
mn, mx = V.min(0), V.max(0)
s = ual_h / (mx[2] - mn[2])
pel = bone_head("pelvis")
off = Vector((pel.x - (mn[0] + mx[0]) / 2 * s, pel.y - (mn[1] + mx[1]) / 2 * s, ual_z0 - mn[2] * s))
for v in dense.data.vertices:
    v.co = Vector(v.co) * s + off
dense.data.update()
print("scale", s)

# ---- copia ligera con UV
low = dense.copy(); low.data = dense.data.copy(); low.name = "Hero"
bpy.context.scene.collection.objects.link(low)
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = low; low.select_set(True)
dm = low.modifiers.new("dec", 'DECIMATE'); dm.ratio = min(1.0, FACES / max(1, len(low.data.polygons)))
bpy.ops.object.modifier_apply(modifier="dec")
for p in low.data.polygons:
    p.use_smooth = True
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
bpy.ops.object.mode_set(mode='OBJECT')
for a in list(low.data.color_attributes):
    low.data.color_attributes.remove(a)

# ---- horneado: color por vértice de la densa -> textura de la ligera
img = bpy.data.images.new("hero_tex", 2048, 2048)
mat_d = bpy.data.materials.new("bake_src"); mat_d.use_nodes = True
nt = mat_d.node_tree; nt.nodes.clear()
ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(ca.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
dense.data.materials.clear(); dense.data.materials.append(mat_d)
mat = bpy.data.materials.new("hero_skin_suit"); mat.use_nodes = True
nt2 = mat.node_tree; bsdf = nt2.nodes["Principled BSDF"]
tx = nt2.nodes.new("ShaderNodeTexImage"); tx.image = img
nt2.links.new(tx.outputs[0], bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value = 0.75
nt2.nodes.active = tx
low.data.materials.clear(); low.data.materials.append(mat)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1
sc.render.bake.use_selected_to_active = True
sc.render.bake.cage_extrusion = 0.02; sc.render.bake.max_ray_distance = 0.05
sc.render.bake.margin = 8
bpy.ops.object.select_all(action='DESELECT')
dense.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
bpy.ops.object.bake(type='EMIT')
img.filepath_raw = TEX; img.file_format = 'PNG'; img.save()
print("BAKED", TEX)
bpy.data.objects.remove(dense)

# ---- brazos del esqueleto a la altura de los de la malla
LV = np.array([v.co[:] for v in low.data.vertices])
store = {}
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
for eb in arm.data.edit_bones:
    store[eb.name] = (eb.head.copy(), eb.tail.copy(), eb.roll)
bpy.ops.object.mode_set(mode='OBJECT')

def arm_dir(side):
    sh = bone_head("upperarm_" + side)
    sg = 1 if sh.x > 0 else -1
    # puntos del brazo: más fuera que el hombro y entre la cadera y el hombro
    m = (LV[:, 0] * sg > abs(sh.x) + 0.06) & (LV[:, 2] < sh.z - 0.05) & (LV[:, 2] > sh.z - 0.75)
    P = LV[m]
    c = P.mean(0)
    d = Vector(c) - sh
    return d.normalized(), len(P)

rots = {}
bpy.ops.object.mode_set(mode='POSE')
for side in ("l", "r"):
    target, n = arm_dir(side)
    pb = arm.pose.bones["upperarm_" + side]
    b = arm.data.bones["upperarm_" + side]
    cur = (b.tail_local - b.head_local).normalized()
    q_world = cur.rotation_difference(target)
    # al espacio local del hueso
    R = b.matrix_local.to_3x3()
    q_local = (R.inverted() @ q_world.to_matrix() @ R).to_quaternion()
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = q_local
    rots[side] = q_local
    print("arm", side, "points", n, "angle", math.degrees(cur.angle(target)))
bpy.context.view_layer.update()
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode='OBJECT')

# ---- pesos automáticos en la pose de los brazos caídos
bpy.ops.object.select_all(action='DESELECT')
low.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print("groups", len(low.vertex_groups))

# ---- de vuelta a la pose T: deshacer el giro y aplicar la deformación a la malla
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
for side, q in rots.items():
    pb = arm.pose.bones["upperarm_" + side]; pb.rotation_quaternion = q.inverted()
bpy.ops.object.mode_set(mode='OBJECT')
bpy.context.view_layer.update()
bpy.context.view_layer.objects.active = low
mod = [m for m in low.modifiers if m.type == 'ARMATURE'][0]
bpy.ops.object.modifier_apply(modifier=mod.name)
# esqueleto exactamente como el original
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='POSE')
for pb in arm.pose.bones:
    pb.rotation_quaternion = Quaternion(); pb.location = Vector(); pb.scale = Vector((1, 1, 1))
bpy.ops.object.mode_set(mode='EDIT')
for eb in arm.data.edit_bones:
    h, t, r = store[eb.name]; eb.head = h; eb.tail = t; eb.roll = r
bpy.ops.object.mode_set(mode='OBJECT')
m = low.modifiers.new("arm", 'ARMATURE'); m.object = arm
low.parent = arm; low.matrix_parent_inverse = arm.matrix_world.inverted()

for o in list(bpy.data.objects):
    if o.type == 'MESH' and o is not low:
        bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=False, export_skins=True, export_apply=False)
print("EXPORTED", OUT)
if "--render" in sys.argv:
    sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)) + "/../hero")
    from render_util import setup_render
    setup_render(OUT[:-4], target=(0, 0, 0.95), dist=3.4, views=((0, 'front'), (35, 'tq'), (90, 'side'), (180, 'back')), res=(500, 700), lens=45)
