## PROFECT FREERUNN · protagonista v2. Paso 3 de 3 (Blender): texturas nuevas y glTF para Godot.
##   blender -b --python tools/athlete/v2_export.py
import bpy, os
V2 = os.environ.get("ATH_OUT", "/opt/mh/out/v2")
bpy.ops.wm.open_mainfile(filepath=V2 + "/v2.blend")
O = bpy.data.objects

def img(path, noncolor=False):
    im = bpy.data.images.load(path)
    im.name = os.path.splitext(os.path.basename(path))[0]
    if noncolor:
        im.colorspace_settings.name = "Non-Color"
    return im

def swap(obj, key, path, noncolor=False):
    done = False
    for mat in obj.data.materials:
        for nd in mat.node_tree.nodes:
            if nd.type == "TEX_IMAGE" and nd.image and key in os.path.basename(nd.image.filepath).lower():
                nd.image = img(path, noncolor)
                done = True
    print("SWAP", obj.name, key, done)

swap(O["Human"], "diffuse", V2 + "/skin_diffuse.jpg")
swap(O["Human.male_casualsuit06"], "diffuse", V2 + "/top_diffuse.jpg")
swap(O["Human.male_casualsuit06"], "normal", V2 + "/top_normal.jpg", True)
swap(O["Human.male_worksuit01"], "diffuse", V2 + "/pants_diffuse.jpg")
swap(O["Human.male_worksuit01"], "normal", V2 + "/pants_normal.jpg", True)
swap(O["Human.shoes05"], "diffuse", V2 + "/shoes_diffuse.jpg")
swap(O["Human.short02"], "diffuse", V2 + "/hair_diffuse.png")

# Bolsillos: material de tela con su textura (tapeta, pespunte y botón)
pm = O["Human.cargo_pocket"].data.materials[0]
pm.use_nodes = True
nt = pm.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img(V2 + "/pocket_diffuse.jpg")
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.9

# El juego busca la cabeza como "Head" (mismo nombre que el maniquí UAL)
for o in O:
    if o.type == "ARMATURE" and "head" in o.data.bones:
        o.data.bones["head"].name = "Head"
bpy.ops.object.select_all(action="DESELECT")
for o in O:
    o.select_set(o.type in ("MESH", "ARMATURE"))
bpy.ops.export_scene.gltf(filepath=V2 + "/athlete_v2.glb", export_format="GLB", use_selection=True, export_apply=True,
    export_animations=False, export_image_format="AUTO", export_yup=True)
print("EXPORTED", os.path.getsize(V2 + "/athlete_v2.glb"))
