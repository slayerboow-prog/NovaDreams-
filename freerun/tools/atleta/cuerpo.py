## PROJECT FREERUN · atleta premium, paso 1: cuerpo (Blender 4.2 + MPFB).
##   blender -b --python tools/atleta/cuerpo.py -- <carpeta de trabajo>
## Mismo cuerpo base y mismo esqueleto que athlete_real (las animaciones y la física no cambian), entero, sin ropa.
import bpy, bmesh, os, sys, math
import addon_utils
from mathutils import Vector
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService
from bl_ext.user_default.mpfb.services.locationservice import LocationService

D = LocationService.get_user_data()
OUT = sys.argv[-1]
REAL = True   # atleta adulto realista (sin rasgos de adolescente)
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
    "l-upperleg-muscle-incr": 0.2, "r-upperleg-muscle-incr": 0.2, "measure-thigh-circ-decr": 0.25,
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
    "measure-neck-circ-incr": 0.2,
}
if REAL:
    # Adulto normal: sin ojos agrandados, brazos y tronco algo menos exagerados, mandíbula marcada
    for k in ("l-eye-scale-incr", "r-eye-scale-incr", "l-cheek-volume-incr", "r-cheek-volume-incr", "nose-scale-vert-decr"):
        TARGETS.pop(k, None)
    for k in list(TARGETS):
        if "muscle" in k or "scale" in k or "measure" in k:
            TARGETS[k] *= 0.7
    for k in list(TARGETS):      # deportista de parkour: fibroso, sin brazos ni hombros de culturista
        if "arm" in k: TARGETS[k] *= 0.6
    # manos: dedos más largos, finos y separados
    for l in "lr": TARGETS.update({l + "-hand-fingers-length-incr": .55, l + "-hand-fingers-diameter-decr": .45, l + "-hand-fingers-distance-incr": .30, l + "-hand-scale-incr": .10})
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
add("eyebrows/eyebrow012/eyebrow012.mhclo", "Eyebrows")
add("eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes")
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
for mo in list(body.modifiers):
    if mo.type in ("MASK", "SUBSURF"):
        body.modifiers.remove(mo)
for o in O:
    if o.type == "MESH":
        print("OBJ", o.name, len(o.data.vertices), [g.name for g in o.vertex_groups if "elper" in g.name or "elete" in g.name or g.name == "body"][:12], tuple(o.location))
print("HUESOS", {n: tuple(round(c, 3) for c in bone_head(n)) for n in ("pelvis", "thigh_l", "calf_l", "foot_l", "ball_l", "spine_01", "spine_03", "neck_01", "head", "upperarm_l", "lowerarm_l", "hand_l")})
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/cuerpo.blend")
