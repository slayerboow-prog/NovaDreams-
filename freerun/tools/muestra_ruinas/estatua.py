"""Estatua de los Ancestrales, tallada a partir del cuerpo y la ropa del atleta del juego.
blender -b --python estatua.py -- <atleta.glb> <salida.npz>"""
import bpy, sys, math, numpy as np
from mathutils import Matrix, Vector
GLB, OUT = sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=GLB)
ar = next(o for o in bpy.data.objects if o.type == 'ARMATURE'); PB = ar.pose.bones
def gira(n, eje, g):   # giro en ejes del mundo alrededor de la cabeza del hueso
    b = PB[n]; bpy.context.view_layer.update(); W = ar.matrix_world @ b.matrix; p = W.translation; b.matrix = ar.matrix_world.inverted() @ (Matrix.Translation(p) @ Matrix.Rotation(math.radians(g), 4, eje) @ Matrix.Translation(-p) @ W); bpy.context.view_layer.update()
# firme, brazos cruzados sobre el pecho como un guardián; una pierna algo adelantada
sx = 1 if (ar.matrix_world @ PB['hand_l'].matrix).translation.x > 0 else -1
fy = -1 if (ar.matrix_world @ PB['ball_l'].matrix).translation.y < (ar.matrix_world @ PB['foot_l'].matrix).translation.y else 1
def apunta(n, hijo, d):
    b = PB[n]; bpy.context.view_layer.update(); W = ar.matrix_world; a = (W @ b.matrix).translation; c = (W @ PB[hijo].matrix).translation; q = (c - a).normalized().rotation_difference(Vector(d).normalized()); M = W @ b.matrix; b.matrix = W.inverted() @ (Matrix.Translation(a) @ q.to_matrix().to_4x4() @ Matrix.Translation(-a) @ M); bpy.context.view_layer.update()
for s, k in (('l', sx), ('r', -sx)):
    apunta('upperarm_' + s, 'lowerarm_' + s, (.30 * k, .30 * fy, -1)); apunta('lowerarm_' + s, 'hand_' + s, (-.92 * k, .42 * fy, .36 if s == 'l' else .16)); apunta('hand_' + s, 'middle_01_' + s, (-1 * k, -.05 * fy, .15))
gira('Head', 'X', 8 * -fy)
dg = bpy.context.evaluated_depsgraph_get(); obs = []
for o in [o for o in bpy.data.objects if o.type == 'MESH' and o.name in ('piel', 'camiseta', 'pantalon', 'zapatillas', 'pelo')]:
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); q = bpy.data.objects.new('e_' + o.name, me); q.matrix_world = o.matrix_world; bpy.context.collection.objects.link(q)
    if o.name in ('camiseta', 'pantalon'): m = q.modifiers.new('s', 'SOLIDIFY'); m.thickness = .03; m.offset = -1
    if o.name == 'pelo': m = q.modifiers.new('s', 'SOLIDIFY'); m.thickness = .02
    obs.append(q)
bpy.ops.object.select_all(action='DESELECT')
for q in obs:
    bpy.context.view_layer.objects.active = q; q.select_set(True)
    for m in list(q.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
m = o.modifiers.new('r', 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = .011; m = o.modifiers.new('l', 'SMOOTH'); m.factor = .5; m.iterations = 4
bpy.ops.object.convert(target='MESH'); o = bpy.context.view_layer.objects.active
# solo la cáscara de fuera
import bmesh; bm = bmesh.new(); bm.from_mesh(o.data); visto = set(); islas = []
for f in bm.faces:
    if f in visto: continue
    pila = [f]; visto.add(f); isla = []
    while pila:
        g = pila.pop(); isla.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h not in visto: visto.add(h); pila.append(h)
    islas.append(isla)
islas.sort(key=len); bmesh.ops.delete(bm, geom=[f for i in islas[:-1] for f in i], context='FACES'); bm.to_mesh(o.data); bm.free(); print('islas', len(islas))
n = len(o.data.polygons) * 2; m = o.modifiers.new('d', 'DECIMATE'); m.ratio = 9000 / n; bpy.ops.object.convert(target='MESH'); o = bpy.context.view_layer.objects.active; me = o.data
me.calc_loop_triangles(); P = np.array([v.co for v in me.vertices]); N = np.array([v.normal for v in me.vertices]); T = np.array([t.vertices for t in me.loop_triangles])
P[:, 2] -= P[:, 2].min(); P[:, :2] -= (P[:, :2].max(0) + P[:, :2].min(0)) / 2
if fy > 0: P[:, :2] *= -1; N[:, :2] *= -1   # mira a -y
print('estatua', P.shape, T.shape, P.min(0), P.max(0)); np.savez_compressed(OUT, P=P.astype('f'), N=N.astype('f'), T=T.astype('i'))
S = bpy.context.scene; S.render.engine = 'CYCLES'; S.cycles.samples = 12; l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3; l.rotation_euler = (-.8 * fy, .5, 0); S.collection.objects.link(l); S.world = bpy.data.worlds.new('w'); S.world.color = (.25, .25, .25); S.render.resolution_x = 500; S.render.resolution_y = 700
for q in list(bpy.data.objects):
    if q not in (o, l): bpy.data.objects.remove(q)
c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); S.collection.objects.link(c); S.camera = c
z0 = o.bound_box[0][2]; me.transform(Matrix.Translation((0, 0, 0))); cx = sum(v[0] for v in o.bound_box) / 8; cy = sum(v[1] for v in o.bound_box) / 8
for i, an in enumerate((0, 50)):
    a = math.radians(an); c.location = (cx + 4.6 * math.sin(a) * 1, cy + fy * 4.6 * math.cos(a), z0 + 1); c.rotation_euler = (math.pi / 2, 0, math.pi - a if fy > 0 else a); S.render.filepath = OUT + '_%d.png' % i; bpy.ops.render.render(write_still=True)
