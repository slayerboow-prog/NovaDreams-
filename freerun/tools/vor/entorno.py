# Ruinas suspendidas y rocas del escenario de VOR (metros, Z arriba). blender -b --python tools/vor/entorno.py -- <proyecto>
import bpy, sys, numpy as np, bmesh
from math import pi, tau
from mathutils import noise, Vector
P = sys.argv[sys.argv.index("--") + 1]; bpy.ops.wm.read_factory_settings(use_empty=True)
R = np.random.default_rng(9); L = []
def nuevo(n): b = bmesh.new(); L.append(n); return b
def caja(b, c, t, giro=0., bis=.06, corte=None):
    x = bmesh.ops.create_cube(b, size=1.)['verts']; ca, sa = np.cos(giro), np.sin(giro)
    ed = list({e for v in x for e in v.link_edges})
    for v in x: v.co = Vector((v.co.x * t[0], v.co.y * t[1], v.co.z * t[2]))
    r = bmesh.ops.bevel(b, geom=ed, offset=min(bis, min(t) * .2), segments=2, affect='EDGES')
    vs = {v for f in r['faces'] for v in f.verts} | set(v for v in x if v.is_valid)
    todo = set()
    pila = list(vs)[:1]
    while pila:
        v = pila.pop()
        if v in todo: continue
        todo.add(v); pila += [e.other_vert(v) for e in v.link_edges]
    for v in todo: v.co = Vector((v.co.x * ca - v.co.y * sa + c[0], v.co.x * sa + v.co.y * ca + c[1], v.co.z + c[2]))
def fin(b, n, sub, amp, esc, plano=None):
    if sub: bmesh.ops.triangulate(b, faces=b.faces); 
    for _ in range(sub): bmesh.ops.subdivide_edges(b, edges=[e for e in b.edges if e.calc_length() > esc], cuts=1, use_grid_fill=False); bmesh.ops.triangulate(b, faces=b.faces)
    b.normal_update(); de = {}
    for v in b.verts:
        p = v.co * .9; h = noise.fractal(p, 1., 2., 4) * amp + max(0, noise.noise(v.co * .45 + Vector((7, 3, 1))) - .28) * amp * 5
        de[v] = v.normal * -abs(h)
    for v, d in de.items(): v.co += d
    m = bpy.data.meshes.new(n); b.to_mesh(m); b.free(); m.polygons.foreach_set("use_smooth", [False] * len(m.polygons)); o = bpy.data.objects.new(n, m); bpy.context.scene.collection.objects.link(o); m.materials.append(bpy.data.materials.get("piedra") or bpy.data.materials.new("piedra"))
def pilar(b, x, y, h, w=1.7, roto=False, giro=0.):
    caja(b, (x, y, .35), (w * 1.7, w * 1.7, .7), giro); caja(b, (x, y, .95), (w * 1.4, w * 1.4, .5), giro)
    z = 1.2; i = 0
    while z < h - .1:
        t = min(R.uniform(1.6, 2.6), h - z); g = giro + R.uniform(-.03, .03)
        caja(b, (x, y, z + t / 2), (w * .72, w * .72, t * .985), g)
        for a in range(4):                                     # estrías
            for k in (-.27, 0, .27):
                ax, ay = (k * w, .37 * w) if a % 2 == 0 else (.37 * w, k * w); s = 1 if a < 2 else -1; ax *= 1 if a % 2 == 0 else s; ay *= s if a % 2 == 0 else 1
                caja(b, (x + ax * np.cos(g) - ay * np.sin(g), y + ax * np.sin(g) + ay * np.cos(g), z + t / 2), (w * .19, w * .1, t * .96) if a % 2 == 0 else (w * .1, w * .19, t * .96), g, .04)
        z += t
    if not roto: caja(b, (x, y, h + .25), (w * 1.05, w * 1.05, .5), giro); caja(b, (x, y, h + .75), (w * 1.45, w * 1.45, .6), giro); return h + 1.05
    return h
def roca(n, t, sub, sem, plano=None, amp=.32):
    b = nuevo(n); bmesh.ops.create_icosphere(b, subdivisions=sub, radius=1.)
    for v in b.verts:
        p = v.co.copy(); d = p + Vector((sem * 3.1, sem * 1.7, sem))
        # caras de fractura: celdas de Voronoi que aplanan
        c = noise.voronoi(d * 1.5)[0]; h = 1 + amp * (noise.fractal(d * 1.3, .9, 2., 5) * .55 + (c[1] - c[0]) * .9 - .35)
        q = p * h
        for k in range(9):
            r = np.random.default_rng(int(sem * 100) + k); nn = r.normal(size=3); nn = Vector(nn / np.linalg.norm(nn)); lim = r.uniform(.62, .9); e = q.dot(nn) - lim
            if e > 0: q -= nn * e * .9
        q = Vector((q.x * t[0], q.y * t[1], q.z * t[2]))
        if plano is not None and q.z > plano: q.z = plano + (q.z - plano) * .10 + noise.fractal(q * .35, 1., 2., 5) * .16
        v.co = q
    m = bpy.data.meshes.new(n); b.to_mesh(m); b.free(); m.polygons.foreach_set("use_smooth", [False] * len(m.polygons)); o = bpy.data.objects.new(n, m); bpy.context.scene.collection.objects.link(o); m.materials.append(bpy.data.materials.get("piedra") or bpy.data.materials.new("piedra"))
roca("roca_0", (1, 1, 1), 4, 1.); roca("roca_1", (1.2, .8, .9), 4, 2.3); roca("roca_2", (.8, .9, 1.3), 4, 4.1)
roca("mirador", (5.6, 4.6, 6.5), 5, 8.4, 0.)
for o in bpy.data.objects: print(o.name, len(o.data.polygons), [round(x, 1) for x in o.dimensions])
bpy.ops.export_scene.gltf(filepath=P + "/assets/vor/rocas.glb", export_format='GLB', export_animations=False)
