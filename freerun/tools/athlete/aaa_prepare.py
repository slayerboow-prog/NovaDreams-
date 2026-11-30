## Paso 1 del atleta AAA (Blender 4.2, en segundo plano):
##   - fija los shape keys y aplica las máscaras (cuerpo bajo la ropa fuera)
##   - quita el pelo de mechones (el rapado se pinta en la piel)
##   - subdivide cuerpo y ropa (silueta suave; los pesos del esqueleto se interpolan)
##   - vuelca UV + altura de cada vértice de la cabeza para pintar el rapado (scalp.json)
##   - hornea la oclusión ambiental del cuerpo (axilas, orejas, dedos, cuello bajo la camiseta)
import bpy, json, math, os
OUT = "/opt/mh/out"
bpy.ops.wm.open_mainfile(filepath=OUT + "/athlete2.blend")
O = bpy.data.objects
body, suit, shoes, rig = O["Human"], O["Human.male_casualsuit06"], O["Human.shoes06"], O["Human.rig"]
eyes = O["Human.high-poly"]
for n in ["Human.short02"]:
    if n in O:
        bpy.data.objects.remove(O[n], do_unlink=True)

def activate(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o

activate(body)
if body.data.shape_keys:
    bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
for m in list(body.modifiers):
    if m.type == "MASK":
        bpy.ops.object.modifier_apply(modifier=m.name)
for o in (body, suit):
    activate(o)
    m = o.modifiers.new("Subdiv", "SUBSURF")
    m.levels = 1
    m.render_levels = 1
    m.uv_smooth = "PRESERVE_BOUNDARIES"
    bpy.ops.object.modifier_move_to_index(modifier="Subdiv", index=0)
    bpy.ops.object.modifier_apply(modifier="Subdiv")
    print("SUBDIV", o.name, len(o.data.vertices))

# Altura de los ojos (para la línea del pelo)
ez = sum((eyes.matrix_world @ v.co).z for v in eyes.data.vertices) / len(eyes.data.vertices)
ey = sum((eyes.matrix_world @ v.co).y for v in eyes.data.vertices) / len(eyes.data.vertices)
hb = rig.data.bones["head"]
hc = rig.matrix_world @ ((hb.head_local + hb.tail_local) * 0.5)
print("EYES z", ez, "y", ey, "head c", hc)
mw = body.matrix_world
uv = body.data.uv_layers.active.data
tris = []
for p in body.data.polygons:
    ws = [mw @ body.data.vertices[i].co for i in p.vertices]
    if max(w.z for w in ws) < ez - 0.12:
        continue
    tris.append({"uv": [[uv[li].uv[0], uv[li].uv[1]] for li in p.loop_indices],
                 "p": [[w.x, w.y, w.z] for w in ws]})
json.dump({"ez": ez, "ey": ey, "hc": [hc.x, hc.y, hc.z], "faces": tris}, open(OUT + "/scalp.json", "w"))
print("SCALP faces", len(tris))

# Oclusión ambiental del cuerpo (Cycles, CPU)
scn = bpy.context.scene
scn.render.engine = "CYCLES"
scn.cycles.device = "CPU"
scn.cycles.samples = 48
img = bpy.data.images.new("body_ao", 2048, 2048, alpha=False)
mat = body.data.materials[0]
nt = mat.node_tree
node = nt.nodes.new("ShaderNodeTexImage")
node.image = img
nt.nodes.active = node
for o in O:
    o.hide_render = not (o in (body, suit, shoes, eyes))
activate(body)
scn.render.bake.margin = 8
bpy.ops.object.bake(type="AO")
img.filepath_raw = OUT + "/body_ao.png"
img.file_format = "PNG"
img.save()
nt.nodes.remove(node)
for o in O:
    o.hide_render = False
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/athlete3.blend")
print("DONE")
