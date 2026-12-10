## PROFECT FREERUNN · protagonista v2 (Blender 4.2 + MPFB, en segundo plano). Paso 1 de 3.
##   blender -b --python tools/athlete/v2_build.py
## Crea el atleta desde cero con los recursos CC0 de MakeHuman:
##   - cuerpo atlético y proporcionado (macros + modificadores de hombro, brazos, espalda y mandíbula)
##   - esqueleto "game_engine" (los mismos huesos que sigue el BodyRig del juego)
##   - pelo corto despeinado con volumen, cejas pobladas, ojos de alta resolución
##   - camiseta de tirantes (de la camiseta del casualsuit06, sisas profundas), pantalón cargo (del
##     mono de trabajo, cortado por la cintura, con caída en la pernera y bolsillos laterales) y
##     zapatillas deportivas
##   - subdivisión de cuerpo y ropa, oclusión ambiental horneada de cada pieza
##   - datos UV para pintar paneles, ribetes, logotipos y rapado (v2_uv.json)
## Después: v2_textures.py (texturas) y v2_export.py (glTF para Godot).
import bpy, bmesh, os, json, math
import addon_utils
from mathutils import Vector
from mathutils.bvhtree import BVHTree
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService

D = LocationService.get_user_data()
OUT = os.environ.get("ATH_OUT", "/opt/mh/out/v2")
REAL = os.environ.get("ATH_REAL") == "1"   # atleta adulto realista (sin rasgos de adolescente)
os.makedirs(OUT, exist_ok=True)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

# ---------------------------------------------------------------- cuerpo
macro = {"gender": 1.0, "age": 0.3, "muscle": 0.95, "weight": 0.52, "proportions": 0.85, "height": 0.6,
         "cupsize": 0.5, "firmness": 0.5, "race": {"asian": 0.1, "caucasian": 0.75, "african": 0.15}}
if REAL:
    macro.update({"age": 0.5, "muscle": 0.78, "weight": 0.5, "proportions": 0.95, "height": 0.62})
body = HumanService.create_human(macro_detail_dict=macro, feet_on_ground=True, scale=0.1)
TARGETS = {
    # Hombros y brazos definidos (deltoides, bíceps/tríceps, antebrazo), sin exagerar
    # Brazos como la referencia de PROFECT FREERUNN: deltoide en tapa, bíceps y tríceps marcados,
    # antebrazo con volumen (definidos, sin ser un culturista)
    "l-upperarm-shoulder-muscle-incr": 0.95, "r-upperarm-shoulder-muscle-incr": 0.95,
    "l-upperarm-muscle-incr": 1.0, "r-upperarm-muscle-incr": 1.0,
    "l-lowerarm-muscle-incr": 0.8, "r-lowerarm-muscle-incr": 0.8,
    "l-upperarm-fat-decr": 0.6, "r-upperarm-fat-decr": 0.6,
    "l-lowerarm-fat-decr": 0.5, "r-lowerarm-fat-decr": 0.5,
    "measure-upperarm-circ-incr": 0.85,
    "l-lowerarm-scale-horiz-incr": 0.3, "r-lowerarm-scale-horiz-incr": 0.3,
    "l-lowerarm-scale-depth-incr": 0.25, "r-lowerarm-scale-depth-incr": 0.25,
    # Espalda en V, pectoral y dorsal marcados, cintura algo más estrecha
    "torso-vshape-incr": 0.4, "torso-muscle-pectoral-incr": 0.35, "torso-muscle-dorsi-incr": 0.4,
    # Complexión ancha: tronco más ancho y profundo, hombros separados
    "measure-shoulder-dist-incr": 0.6, "measure-waist-circ-decr": 0.08,
    "torso-scale-horiz-incr": 0.3, "torso-scale-depth-incr": 0.22,
    # Piernas que acompañan: muslos y gemelos musculados
    "l-upperleg-muscle-incr": 0.6, "r-upperleg-muscle-incr": 0.6, "measure-thigh-circ-incr": 0.4,
    "l-lowerleg-muscle-incr": 0.45, "r-lowerleg-muscle-incr": 0.45,
    # Cara: mandíbula y mentón más definidos
    # Protagonista adolescente (~16 años, como la referencia): mandíbula suave, mejillas llenas,
    # ojos algo mayores y nariz más pequeña
    "head-square": 0.05,
    # Rostro trabajado: pómulos marcados, mejillas enjutas, nariz recta y fina, cejas algo más
    # bajas (mirada intensa) y cuello de atleta
    "l-cheek-volume-incr": 0.25, "r-cheek-volume-incr": 0.25,
    "nose-point-width-decr": 0.3, "nose-scale-vert-decr": 0.25, "nose-scale-horiz-decr": 0.15, "nose-hump-decr": 0.4,
    "l-eye-scale-incr": 0.35, "r-eye-scale-incr": 0.35,
    "eyebrows-angle-down": 0.1,
    "measure-neck-circ-incr": 0.2,
}
if REAL:
    # Adulto normal: sin ojos agrandados, brazos y tronco algo menos exagerados, mandíbula marcada
    for k in ("l-eye-scale-incr", "r-eye-scale-incr", "l-cheek-volume-incr", "r-cheek-volume-incr", "nose-scale-vert-decr"):
        TARGETS.pop(k, None)
    for k in list(TARGETS):
        if "muscle" in k or "scale" in k or "measure" in k:
            TARGETS[k] *= 0.7
    TARGETS.update({"head-square": 0.3, "chin-prominent-incr": 0.2, "measure-neck-circ-incr": 0.3})
for name, w in TARGETS.items():
    p = TargetService.target_full_path(name)
    if p:
        TargetService.load_target(body, p, weight=w)
    print("TARGET", name, bool(p))
rig = HumanService.add_builtin_rig(body, "game_engine")
HumanService.set_character_skin(os.path.join(D, "skins/young_caucasian_male/young_caucasian_male.mhmat"), body, skin_type="GAMEENGINE")

def add(rel, kind):
    p = os.path.join(D, rel)
    return HumanService.add_mhclo_asset(p, body, asset_type=kind, subdiv_levels=0, material_type="GAMEENGINE")
eyes = add("eyes/high-poly/high-poly.mhclo", "Eyes")
add("eyebrows/eyebrow004/eyebrow004.mhclo", "Eyebrows")
add("eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes")
hair = add("hair/short02/short02.mhclo", "Hair")
top = add("clothes/male_casualsuit06/male_casualsuit06.mhclo", "Clothes")
pants = add("clothes/male_worksuit01/male_worksuit01.mhclo", "Clothes")
shoes = add("clothes/shoes05/shoes05.mhclo", "Clothes")
O = bpy.data.objects

def activate(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o

activate(body)
if body.data.shape_keys:
    bpy.ops.object.shape_key_remove(all=True, apply_mix=True)

def bone_head(n):
    return rig.matrix_world @ rig.data.bones[n].head_local
ua = bone_head("upperarm_l")
pelvis = bone_head("pelvis")
knee = bone_head("calf_l")
foot = bone_head("foot_l")
waist_z = pelvis.z + 0.075
print("SHOULDER", ua, "PELVIS", pelvis, "KNEE", knee)

# ---------------------------------------------------------------- camiseta de tirantes
# Del casualsuit06 solo la camiseta (sus islas UV están en la mitad superior) y sisas profundas:
# corte inclinado (hacia arriba y afuera) que deja tirantes de ~4 cm y llega bajo la axila.
CUT_N = []
def armhole_plane(sgn):
    n = Vector((sgn * 0.88, 0.0, 0.47)).normalized()
    p = Vector((sgn * (abs(ua.x) - 0.06), 0.0, ua.z - 0.02))
    return p, n
bm = bmesh.new()
bm.from_mesh(top.data)
uvl = bm.loops.layers.uv.active
bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(l[uvl].uv[1] for l in f.loops) < 0.5], context="FACES")
for sgn in (1, -1):
    p, n = armhole_plane(sgn)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=p, plane_no=n, clear_outer=True)
bm.to_mesh(top.data)
bm.free()

# ---------------------------------------------------------------- pantalón cargo
bm = bmesh.new()
bm.from_mesh(pants.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > waist_z], context="FACES")
bm.verts.ensure_lookup_table()
# Caída: la pernera se abre algo por debajo de la rodilla (pantalón holgado, no pitillo)
bm.normal_update()
for v in bm.verts:
    t = min(max((knee.z + 0.12 - v.co.z) / 0.35, 0.0), 1.0)
    if t > 0.0 and v.co.z > foot.z - 0.02:
        v.co += v.normal * 0.011 * t * t * (3 - 2 * t)
bm.to_mesh(pants.data)
bm.free()

# Bolsillos cargo: se copian las caras laterales del muslo (heredan los pesos del esqueleto),
# se separan un poco hacia fuera y se les da grosor; UV propio (proyección lateral, derecho).
activate(pants)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="DESELECT")
bpy.ops.object.mode_set(mode="OBJECT")
lo_z, hi_z = knee.z + 0.07, pelvis.z - 0.16
# centro del muslo (de delante atrás) a cada altura, para centrar el bolsillo en el lateral
def leg_mid_y(z, side):
    ys = [v.co.y for v in pants.data.vertices if abs(v.co.z - z) < 0.025 and v.co.x * side > 0.03]
    return (min(ys) + max(ys)) * 0.5 if ys else knee.y
mids = {}
for poly in pants.data.polygons:
    c = poly.center
    nx = poly.normal.x
    side = 1 if c.x > 0 else -1
    key = (side, round(c.z, 2))
    if key not in mids:
        mids[key] = leg_mid_y(c.z, side)
    poly.select = lo_z < c.z < hi_z and abs(nx) > 0.6 and nx * c.x > 0 and abs(c.y - mids[key]) < 0.06
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.duplicate()
bpy.ops.mesh.separate(type="SELECTED")
bpy.ops.object.mode_set(mode="OBJECT")
pocket = [o for o in bpy.context.selected_objects if o != pants][0]
pocket.name = "Human.cargo_pocket"
bm = bmesh.new()
bm.from_mesh(pocket.data)
bm.normal_update()
for v in bm.verts:
    v.co += v.normal * 0.005
uvp = bm.loops.layers.uv.active
ymin = min(v.co.y for v in bm.verts)
ymax = max(v.co.y for v in bm.verts)
for f in bm.faces:
    for l in f.loops:
        co = l.vert.co
        side = 1 if co.x > 0 else -1
        u = (co.y - ymin) / max(ymax - ymin, 0.01)
        if side > 0:
            u = 1.0 - u
        l[uvp].uv = (u * 0.5 + (0.5 if side > 0 else 0.0), (co.z - lo_z) / (hi_z - lo_z))
bm.to_mesh(pocket.data)
bm.free()
m = pocket.modifiers.new("Solid", "SOLIDIFY")
m.thickness = 0.005
m.offset = -1.0
activate(pocket)
bpy.ops.object.modifier_move_to_index(modifier="Solid", index=0)
bpy.ops.object.modifier_apply(modifier="Solid")
pm = bpy.data.materials.new("cargo_pocket")
pm.use_nodes = True
pocket.data.materials.clear()
pocket.data.materials.append(pm)
print("POCKET faces", len(pocket.data.polygons))

# ---------------------------------------------------------------- piel visible
def plane_out(v, sgn):
    p, n = armhole_plane(sgn)
    return (v - p).dot(n)
for gname, vg in [(g.name, g) for g in body.vertex_groups]:
    if not gname.startswith("Delete."):
        continue
    rm = []
    for v in body.data.vertices:
        co = v.co
        if "worksuit" in gname and co.z > waist_z - 0.02:
            rm.append(v.index)                       # el mono ya no cubre el tronco ni los brazos
        elif "casualsuit" in gname and co.z > waist_z - 0.1 and plane_out(co, 1 if co.x > 0 else -1) > -0.045:
            rm.append(v.index)                       # brazos y hombros al aire (sisas)
    if rm:
        vg.remove(rm)
    print("DELETE GROUP", gname, "freed", len(rm))
activate(body)
for mo in list(body.modifiers):
    if mo.type == "MASK":
        bpy.ops.object.modifier_apply(modifier=mo.name)

# ---------------------------------------------------------------- subdivisión
for o in (body, top, pants):
    activate(o)
    s = o.modifiers.new("Subdiv", "SUBSURF")
    s.levels = 1
    s.render_levels = 1
    s.uv_smooth = "PRESERVE_BOUNDARIES"
    bpy.ops.object.modifier_move_to_index(modifier="Subdiv", index=0)
    bpy.ops.object.modifier_apply(modifier="Subdiv")
    print("SUBDIV", o.name, len(o.data.vertices))

# ---------------------------------------------------------------- pelo con volumen
# Dos capas más de mechones (algo mayores y giradas) sobre la original: más volumen y densidad,
# como el pelo de tarjetas de los juegos. Conservan los pesos del esqueleto.
hb0 = rig.data.bones["head"]
hcw = rig.matrix_world @ ((hb0.head_local + hb0.tail_local) * 0.5)
from mathutils import Matrix
for k, (sc, rz) in enumerate([(1.035, 0.05), (1.07, -0.06)]):
    h2 = hair.copy()
    h2.data = hair.data.copy()
    h2.name = f"Human.short02_layer{k + 1}"
    bpy.context.collection.objects.link(h2)
    inv = h2.matrix_world.inverted()
    xf = Matrix.Translation(hcw) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Scale(sc, 4) @ Matrix.Translation(-hcw)
    for v in h2.data.vertices:
        v.co = inv @ (xf @ (h2.matrix_world @ v.co))
    print("HAIR LAYER", h2.name)

# ---------------------------------------------------------------- datos UV para las texturas
dg = bpy.context.evaluated_depsgraph_get()
def faces_uv(obj, keep):
    uv = obj.data.uv_layers.active.data
    mw = obj.matrix_world
    out = []
    for p in obj.data.polygons:
        ws = [mw @ obj.data.vertices[i].co for i in p.vertices]
        lab = keep(p, ws)
        if lab:
            out.append({"l": lab, "uv": [[uv[li].uv[0], uv[li].uv[1]] for li in p.loop_indices], "p": [[w.x, w.y, w.z] for w in ws]})
    return out

# Bordes de la camiseta (sisas y cuello): ribete
bmt = bmesh.new()
bmt.from_mesh(top.data)
edge_pts = [ (top.matrix_world @ v.co) for e in bmt.edges if len(e.link_faces) == 1 for v in e.verts if (top.matrix_world @ v.co).z > ua.z - 0.25]
bmt.free()
etree = BVHTree.FromPolygons([tuple(p) for p in edge_pts], [(i, i, i) for i in range(len(edge_pts))]) if edge_pts else None
def top_label(p, ws):
    c = sum(ws, Vector()) / len(ws)
    if etree is not None:
        hit = etree.find_nearest(c)
        if hit[0] is not None and hit[3] < 0.009:
            return "trim"
    n = top.matrix_world.to_3x3() @ p.normal
    if abs(n.x) > 0.85 and c.z < ua.z - 0.1:
        return "panel"                                   # paneles laterales (solo el costado)
    return ""

def uv_at(obj, origin, direction):
    tree = BVHTree.FromObject(obj, dg)
    loc, nrm, idx, dist = tree.ray_cast(origin, direction)
    if loc is None:
        return None
    poly = obj.data.polygons[idx]
    uv = obj.data.uv_layers.active.data
    # interpolación por el triángulo más cercano del polígono
    vs = [obj.matrix_world @ obj.data.vertices[i].co for i in poly.vertices]
    uvs = [Vector(uv[li].uv) for li in poly.loop_indices]
    from mathutils.geometry import barycentric_transform
    best = None
    for k in range(1, len(vs) - 1):
        r = barycentric_transform(loc, vs[0], vs[k], vs[k + 1], uvs[0].to_3d(), uvs[k].to_3d(), uvs[k + 1].to_3d())
        best = r.xy
        break
    return [best.x, best.y]
chest_z = ua.z - 0.14
logos = {
    "front": [uv_at(top, Vector((0.075, -1.0, chest_z)), Vector((0, 1, 0))), uv_at(top, Vector((0.075, -1.0, chest_z + 0.05)), Vector((0, 1, 0))),
              uv_at(top, Vector((0.105, -1.0, chest_z)), Vector((0, 1, 0)))],
    "back": [uv_at(top, Vector((0.0, 1.0, chest_z - 0.03)), Vector((0, -1, 0))), uv_at(top, Vector((0.0, 1.0, chest_z + 0.02)), Vector((0, -1, 0))),
             uv_at(top, Vector((-0.03, 1.0, chest_z - 0.03)), Vector((0, -1, 0)))],   # (de espaldas, la derecha es -x)
}
ez = sum((eyes.matrix_world @ v.co).z for v in eyes.data.vertices) / len(eyes.data.vertices)
hb = rig.data.bones["head"]
hc = rig.matrix_world @ ((hb.head_local + hb.tail_local) * 0.5)
def scalp_label(p, ws):
    return "s" if max(w.z for w in ws) > ez - 0.12 else ""
json.dump({"top": faces_uv(top, top_label), "logos": logos, "ez": ez, "hc": [hc.x, hc.y, hc.z],
           "scalp": faces_uv(body, scalp_label)}, open(OUT + "/v2_uv.json", "w"))
print("LOGOS", logos)

# ---------------------------------------------------------------- oclusión ambiental
scn = bpy.context.scene
scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = 40
scn.render.bake.margin = 8
occluders = [body, top, pants, pocket, shoes, eyes, hair]
for o in O:
    o.hide_render = o not in occluders
# Curvatura de la piel (pointiness): surcos entre músculos más oscuros, relieves con luz
mat = body.data.materials[0]
tmp = bpy.data.materials.new("curv_tmp")
tmp.use_nodes = True
tn = tmp.node_tree
for n in list(tn.nodes):
    tn.nodes.remove(n)
geo = tn.nodes.new("ShaderNodeNewGeometry")
emi = tn.nodes.new("ShaderNodeEmission")
outn = tn.nodes.new("ShaderNodeOutputMaterial")
tn.links.new(geo.outputs["Pointiness"], emi.inputs["Color"])
tn.links.new(emi.outputs["Emission"], outn.inputs["Surface"])
cimg = bpy.data.images.new("curv_body", 2048, 2048, alpha=False, float_buffer=True)
ti = tn.nodes.new("ShaderNodeTexImage")
ti.image = cimg
tn.nodes.active = ti
body.data.materials[0] = tmp
activate(body)
bpy.ops.object.bake(type="EMIT")
scn.render.image_settings.file_format = "PNG"
scn.render.image_settings.color_mode = "BW"
scn.render.image_settings.color_depth = "16"
cimg.save_render(OUT + "/curv_body.png", scene=scn)
body.data.materials[0] = mat
print("BAKED curvature")
for obj, name, size in [(body, "ao_body", 2048), (top, "ao_top", 1024), (pants, "ao_pants", 1024), (shoes, "ao_shoes", 1024), (pocket, "ao_pocket", 256)]:
    img = bpy.data.images.new(name, size, size, alpha=False)
    mat = obj.data.materials[0]
    mat.use_nodes = True
    nd = mat.node_tree.nodes.new("ShaderNodeTexImage")
    nd.image = img
    mat.node_tree.nodes.active = nd
    activate(obj)
    hide_hair = obj is not hair
    hair.hide_render = obj is not body       # el pelo solo hace sombra en la cabeza
    bpy.ops.object.bake(type="AO")
    img.filepath_raw = f"{OUT}/{name}.png"
    img.file_format = "PNG"
    img.save()
    mat.node_tree.nodes.remove(nd)
    print("BAKED", name)
for o in O:
    o.hide_render = False
for o in O:
    if o.type == "MESH":
        print("OBJ", o.name, len(o.data.vertices), [m.name for m in o.data.materials])
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/v2.blend")
print("DONE")
