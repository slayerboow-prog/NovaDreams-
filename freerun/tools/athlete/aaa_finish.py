## Paso 3 del atleta AAA (Blender): texturas de 2048 nuevas y exportación a glTF para Godot.
import bpy, os
OUT = "/opt/mh/out"
T = OUT + "/tex3"
bpy.ops.wm.open_mainfile(filepath=OUT + "/athlete3.blend")
O = bpy.data.objects
def swap(obj, key, path, colorspace=None):
    for mat in obj.data.materials:
        for nd in mat.node_tree.nodes:
            if nd.type == "TEX_IMAGE" and nd.image and key in os.path.basename(nd.image.filepath).lower():
                im = bpy.data.images.load(path)
                if colorspace:
                    im.colorspace_settings.name = colorspace
                im.name = os.path.basename(path).split(".")[0]
                nd.image = im
                print("SWAP", obj.name, key, "->", path)
swap(O["Human"], "diffuse", T + "/skin_diffuse.jpg")
swap(O["Human.male_casualsuit06"], "diffuse", T + "/suit_diffuse.jpg")
swap(O["Human.male_casualsuit06"], "normal", T + "/suit_normal.jpg", "Non-Color")
bpy.ops.object.select_all(action="DESELECT")
for o in O:
    o.select_set(o.type in ("MESH", "ARMATURE"))
bpy.ops.export_scene.gltf(filepath=OUT + "/athlete_aaa.glb", export_format="GLB", use_selection=True, export_apply=True,
    export_animations=False, export_image_format="JPEG", export_jpeg_quality=90, export_yup=True)
print("EXPORTED", os.path.getsize(OUT + "/athlete_aaa.glb"))
