## Vistas de comprobación de una cabeza generada (antes de montarla en el cuerpo): frontal,
## perfil izquierdo, perfil derecho, tres cuartos, trasera y primer plano de la cara, con color y
## también en arcilla gris (para ver la geometría: relieve de la cara, flequillo, mechones).
## Uso: blender -b --python head_check.py -- painted.blend out_prefix
import bpy, sys, math
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]
bpy.ops.wm.open_mainfile(filepath=SRC)
ob = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
V = np.array([ob.matrix_world @ v.co for v in ob.data.vertices])
mn, mx = V.min(0), V.max(0)
ctr = Vector(((mn + mx) / 2).tolist())
size = float((mx - mn).max())

col = bpy.data.materials.new("col"); col.use_nodes = True
nt = col.node_tree; b = nt.nodes["Principled BSDF"]
vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
nt.links.new(vc.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.8
clay = bpy.data.materials.new("clay"); clay.use_nodes = True
clay.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.6, 0.6, 0.62, 1)

scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.device = 'CPU'; scn.cycles.use_denoising = True
scn.render.resolution_x = scn.render.resolution_y = 640
w = bpy.data.worlds.new("w"); scn.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.55, 0.6, 0.68, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.9
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN')); scn.collection.objects.link(sun)
sun.data.energy = 3; sun.rotation_euler = (math.radians(55), 0, math.radians(25))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.data.lens = 85

views = [(0, "frontal", 1.0, 0.0), (90, "perfil_izq", 1.0, 0.0), (-90, "perfil_der", 1.0, 0.0),
         (35, "tres_cuartos", 1.0, 0.0), (180, "trasera", 1.0, 0.0), (12, "cara", 0.5, -0.12)]
for mat, tag in ((col, "color"), (clay, "arcilla")):
    ob.data.materials.clear(); ob.data.materials.append(mat)
    for ang, name, zoom, dz in views:
        a = math.radians(ang)
        d = size * 3.4 * zoom
        t = ctr + Vector((0, 0, dz * size))
        cam.location = t + Vector((math.sin(a) * d, -math.cos(a) * d, 0.05 * size))
        cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler()
        scn.render.filepath = f"{OUT}_{tag}_{name}.png"
        bpy.ops.render.render(write_still=True)
print("CHECK DONE")
