## Pone la cabeza nueva (head_color.py -> clean.blend) sobre el cuerpo ya montado (hero_ai.glb):
##  1. reduce la cabeza densa y hornea su color por vértice en una textura propia;
##  2. la escala y coloca por la barbilla y la coronilla de la cabeza vieja, centrada en el cuello;
##  3. quita del cuerpo todo lo que queda por encima del cuello y pesa la cabeza a Head/neck_01.
## Uso: blender -b --python head_attach.py -- clean.blend hero_ai.glb out.glb head_tex.png
import bpy, sys, math, numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
HEAD, BODY, OUT, TEX = argv[:4]
FACES = 15000
CUT_Z = 1.445         # el cuerpo se corta en la base del cuello; el cuello es nuevo (tubo liso)
CHIN_Z = 1.472        # barbilla de la cabeza nueva (más abajo y mayor: cuello corto, sin efecto tubo)
TOP_Z = 1.83          # coronilla (puntas del pelo) de la cabeza vieja
NECK_Y = 0.038        # centro del cuello del cuerpo (fondo)

bpy.ops.wm.open_mainfile(filepath=HEAD)
dense = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
dense.name = "HeadDense"
V = np.empty(len(dense.data.vertices) * 3); dense.data.vertices.foreach_get("co", V); V = V.reshape(-1, 3)
top = np.percentile(V[:, 2], 99.9)
chin = -0.771         # barbilla medida en la cabeza densa
s = (TOP_Z - CHIN_Z) / (top - chin)
off = np.array([0.0, 0.0, CHIN_Z - chin * s])
# centro del cuello nuevo (eje medido en el modelo: x 0, y 0.05) sobre el centro del cuello viejo
off[1] = NECK_Y - 0.16 * s           # el cuello de la cabeza densa está en y = 0.16
V = V * s + off
dense.data.vertices.foreach_set("co", V.ravel())
dense.data.update()
print("head scale", s, "top", top)

# copia ligera
low = dense.copy(); low.data = dense.data.copy(); low.name = "HeroHead"
bpy.context.scene.collection.objects.link(low)
bpy.context.view_layer.objects.active = low
mod = low.modifiers.new("dec", 'DECIMATE'); mod.ratio = FACES / max(len(dense.data.polygons), 1)
bpy.ops.object.select_all(action='DESELECT'); low.select_set(True)
bpy.ops.object.modifier_apply(modifier="dec")
# fuera lo que baja por debajo del corte (hombros del busto)
import bmesh
bm = bmesh.new(); bm.from_mesh(low.data)
# por debajo de la barbilla sólo se queda el tubo del cuello (los hombros del busto sobresalían)
# (el busto se abre en hombros justo bajo la barbilla: sólo se queda la cabeza y el arranque del cuello)
def keep(co):
    zh = (co.z - off[2]) / s; xh = co.x / s
    return zh > -0.70 or (zh > -0.82 and abs(xh) < 0.33)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context='VERTS')
bm.to_mesh(low.data); bm.free()
print("low faces", len(low.data.polygons))
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
bpy.ops.object.mode_set(mode='OBJECT')

# horneado del color por vértice de la densa
img = bpy.data.images.new("hero_head_tex", 2048, 2048)
md = bpy.data.materials.new("dense_emit"); md.use_nodes = True
nt = md.node_tree; nt.nodes.clear()
ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(ca.outputs[0], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
dense.data.materials.clear(); dense.data.materials.append(md)
mat = bpy.data.materials.new("hero_head"); mat.use_nodes = True
nt2 = mat.node_tree; bsdf = nt2.nodes["Principled BSDF"]
tx = nt2.nodes.new("ShaderNodeTexImage"); tx.image = img
nt2.links.new(tx.outputs[0], bsdf.inputs["Base Color"]); nt2.nodes.active = tx
low.data.materials.clear(); low.data.materials.append(mat)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1
sc.render.bake.use_selected_to_active = True
sc.render.bake.cage_extrusion = 0.006; sc.render.bake.max_ray_distance = 0.012
sc.render.bake.margin = 8
bpy.ops.object.select_all(action='DESELECT')
dense.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
bpy.ops.object.bake(type='EMIT')
img.filepath_raw = TEX; img.file_format = 'PNG'; img.save()
print("BAKED", TEX)
bpy.data.objects.remove(dense)
for o in list(bpy.context.scene.objects):
    if o is not low:
        bpy.data.objects.remove(o)

# ---- cuerpo montado
bpy.ops.import_scene.gltf(filepath=BODY)
arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
body = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.parent is arm and o is not low][0]
for o in list(bpy.context.scene.objects):
    if o.type == 'MESH' and o not in (body, low):
        bpy.data.objects.remove(o)
mw = body.matrix_world
bm = bmesh.new(); bm.from_mesh(body.data)
inv = mw.inverted()
cut_local = [v for v in bm.verts if (mw @ v.co).z > CUT_Z]
bmesh.ops.delete(bm, geom=cut_local, context='VERTS')
bm.to_mesh(body.data); bm.free()
print("body cut", len(cut_local))

# ---- cuello nuevo: tubo liso de piel desde la base del cuello del cuerpo hasta dentro de la cabeza
# (el cuello viejo llevaba pintada la mandíbula de la cabeza vieja y no casaba con la nueva)
def neck_ring(z):
    t = (z - 1.425) / (1.505 - 1.425); t = min(max(t, 0.0), 1.0); e = t * t * (3 - 2 * t)
    rx = 0.088 + (0.052 - 0.088) * e
    ry = 0.102 + (0.062 - 0.102) * e
    cy = NECK_Y + (0.03 - NECK_Y) * e
    return rx, ry, cy
nb = bmesh.new()
SEG, RINGS = 28, 14
rows = []
for r in range(RINGS + 1):
    z = 1.425 + (1.505 - 1.425) * r / RINGS
    rx, ry, cy = neck_ring(z)
    rows.append([nb.verts.new((math.cos(2 * math.pi * k / SEG) * rx, cy + math.sin(2 * math.pi * k / SEG) * ry, z)) for k in range(SEG)])
for r in range(RINGS):
    for k in range(SEG):
        a, b2 = rows[r][k], rows[r][(k + 1) % SEG]
        c2, d2 = rows[r + 1][(k + 1) % SEG], rows[r + 1][k]
        nb.faces.new((a, b2, c2, d2))
bmesh.ops.recalc_face_normals(nb, faces=nb.faces)
nm = bpy.data.meshes.new("Neck"); nb.to_mesh(nm); nb.free()
for pl in nm.polygons: pl.use_smooth = True
neck = bpy.data.objects.new("HeroNeck", nm); bpy.context.scene.collection.objects.link(neck)
mneck = bpy.data.materials.new("body_skin_neck")
mneck.use_nodes = True
mneck.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.70, 0.36, 0.21, 1)
nm.materials.append(mneck)
gs = neck.vertex_groups.new(name="spine_03"); gnk = neck.vertex_groups.new(name="neck_01"); ghd = neck.vertex_groups.new(name="Head")
hz0 = (arm.matrix_world @ arm.data.bones["Head"].head_local).z
for v in nm.vertices:
    z = v.co.z
    if z < 1.46:
        w = (z - 1.425) / 0.035; gs.add([v.index], 1 - w, 'REPLACE'); gnk.add([v.index], w, 'REPLACE')
    elif z < hz0 - 0.02:
        gnk.add([v.index], 1.0, 'REPLACE')
    else:
        w = min((z - (hz0 - 0.02)) / 0.04, 1.0); gnk.add([v.index], 1 - w, 'REPLACE'); ghd.add([v.index], w, 'REPLACE')
neck.parent = arm
neck.matrix_parent_inverse = arm.matrix_world.inverted()   # vértices ya en coordenadas del mundo
amn = neck.modifiers.new("Armature", 'ARMATURE'); amn.object = arm

# cabeza: hija del esqueleto con pesos Head / neck_01
low.matrix_world = arm.matrix_world.inverted() @ low.matrix_world if False else low.matrix_world
hz = (arm.matrix_world @ arm.data.bones["Head"].head_local).z
nz = (arm.matrix_world @ arm.data.bones["neck_01"].head_local).z
gh = low.vertex_groups.new(name="Head"); gn = low.vertex_groups.new(name="neck_01")
for v in low.data.vertices:
    z = (low.matrix_world @ v.co).z
    w = min(max((z - (hz - 0.06)) / 0.06, 0.0), 1.0)
    if w > 0: gh.add([v.index], w, 'REPLACE')
    if w < 1: gn.add([v.index], 1.0 - w, 'REPLACE')
mw_l = low.matrix_world.copy()
low.parent = arm
low.matrix_world = mw_l
am = low.modifiers.new("Armature", 'ARMATURE'); am.object = arm
print("weighted head; Head z", hz, "neck z", nz)

bpy.ops.object.select_all(action='DESELECT')
arm.select_set(True); body.select_set(True); low.select_set(True); neck.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_format='GLB', export_animations=False,
                          export_skins=True, export_apply=False, export_image_format='JPEG', export_jpeg_quality=92)
print("EXPORTED", OUT)
