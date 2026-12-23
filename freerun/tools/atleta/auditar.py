## PROJECT FREERUN · auditoría de geometría de un personaje .glb
##   blender -b --python tools/atleta/auditar.py -- <modelo.glb>
import bpy, bmesh, sys, numpy as np, math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=sys.argv[-1])
D = bpy.context.evaluated_depsgraph_get(); rig = next(o for o in bpy.data.objects if o.type == "ARMATURE"); H = {}
print("AUD %-12s %7s %7s %6s %6s %7s %7s %6s %6s %5s" % ("pieza", "tris", "vert", "libres", "nomani", "degener", "arista", "sinpes", ">4hue", "invert"))
for o in [o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups]:
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-6); L = [e.calc_length() for e in bm.edges]
    W = [[g.weight for g in v.groups if g.weight > 1e-4] for v in o.data.vertices]
    inv = 0; bm.normal_update()
    for f in bm.faces:
        s = sum((v.normal.dot(f.normal) < 0) for v in f.verts); inv += s == len(f.verts)
    print("AUD %-12s %7d %7d %6d %6d %7d %5.1fmm %6d %6d %5d" % (o.name, sum(len(f.verts) - 2 for f in bm.faces), len(bm.verts), sum(e.is_boundary for e in bm.edges), sum(len(e.link_faces) > 2 for e in bm.edges), sum(f.calc_area() < 1e-9 for f in bm.faces), 1000 * np.median(L), sum(not w for w in W), sum(len(w) > 4 for w in W), inv)); H[o.name] = BVHTree.FromBMesh(bm); bm.free()
b = lambda n: rig.matrix_world @ rig.data.bones[n].head_local
def d(a, c): return (b(a) - b(c)).length
N = {x.name for x in rig.data.bones}; cab = "Head" if "Head" in N else "head"
P = np.array([(o.matrix_world @ v.co)[:] for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups for v in o.data.vertices]); alto = np.ptp(P[:, 2])
print("AUD alto %.3f | hombro-hombro %.3f (%.3f) | brazo %.3f antebrazo %.3f | muslo %.3f pantorrilla %.3f | mano %.3f | cuello-cabeza %.3f" % (alto, d("upperarm_l", "upperarm_r"), d("upperarm_l", "upperarm_r") / alto, d("upperarm_l", "lowerarm_l"), d("lowerarm_l", "hand_l"), d("thigh_l", "calf_l"), d("calf_l", "foot_l"), d("hand_l", "middle_03_l"), d("neck_01", cab)))
for h in ("index", "middle", "ring", "pinky", "thumb"): print("AUD dedo", h, [round(1000 * d(f"{h}_0{i}_l", f"{h}_0{i+1}_l"), 1) for i in (1, 2)])
