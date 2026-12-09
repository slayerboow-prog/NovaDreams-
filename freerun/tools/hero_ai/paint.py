## Pinta el modelo 3D generado (forma de Hunyuan3D-2mv a partir de las imágenes de referencia) con
## los colores de esas mismas imágenes: proyección ortográfica de frente, espalda y los dos lados,
## con prueba de oclusión por rayos y mezcla según la normal. Guarda el color por vértice.
## Uso: blender -b --python paint.py -- shape.glb views_dir out.blend
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
SHAPE, VIEWS, OUT = argv[0], argv[1], argv[2]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SHAPE)
ob = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = ob
ob.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
# Más vértices = más detalle de color (ojos, logo): una subdivisión plana, sin cambiar la forma
sub = ob.modifiers.new("sub", 'SUBSURF'); sub.subdivision_type = 'SIMPLE'; sub.levels = 1
bpy.ops.object.modifier_apply(modifier="sub")
me = ob.data
print("verts", len(me.vertices), flush=True)


def load(name):
    img = bpy.data.images.load(f"{VIEWS}/{name}_rgba.png")
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]   # fila 0 = arriba
    return a


def bbox(a):
    m = a[:, :, 3] > 0.5
    ys, xs = np.nonzero(m)
    return xs.min(), xs.max(), ys.min(), ys.max()


V = np.array([v.co[:] for v in me.vertices])
mn, mx = V.min(0), V.max(0)
print("bbox", mn, mx)

views = {}
for name in ("front", "side", "back"):
    a = load(name)
    views[name] = (a, bbox(a))


def sample(a, u, v):
    h, w = a.shape[:2]
    x = np.clip(u, 0, w - 1.001); y = np.clip(v, 0, h - 1.001)
    x0 = x.astype(int); y0 = y.astype(int); fx = (x - x0)[:, None]; fy = (y - y0)[:, None]
    c = (a[y0, x0] * (1 - fx) * (1 - fy) + a[y0, x0 + 1] * fx * (1 - fy)
         + a[y0 + 1, x0] * (1 - fx) * fy + a[y0 + 1, x0 + 1] * fx * fy)
    return c


def project(name, horiz, flip):
    """horiz: eje del modelo que va a la derecha de la imagen (+X, -X, -Y o +Y)"""
    a, (x0, x1, y0, y1) = views[name]
    ax, sg = horiz
    hv = V[:, ax] * sg
    hmin = (mn[ax] if sg > 0 else -mx[ax]); hmax = (mx[ax] if sg > 0 else -mn[ax])
    u = x0 + (hv - hmin) / (hmax - hmin) * (x1 - x0)
    v = y0 + (mx[2] - V[:, 2]) / (mx[2] - mn[2]) * (y1 - y0)
    if flip:
        u = a.shape[1] - 1 - u
        a = a[:, ::-1]
    return sample(a, u, v)


bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
tree = BVHTree.FromBMesh(bm)
N = np.array([v.normal[:] for v in bm.verts])
#           vista   eje derecha   dirección hacia la cámara   espejo
CAMS = [("front", (0, 1), Vector((0, -1, 0)), False),
        ("back", (0, -1), Vector((0, 1, 0)), False),
        ("side", (1, -1), Vector((-1, 0, 0)), False),     # lado derecho del personaje (-X)
        ("side", (1, 1), Vector((1, 0, 0)), True)]        # lado izquierdo: la misma vista en espejo
acc = np.zeros((len(V), 3)); wsum = np.zeros(len(V))
for name, horiz, d, flip in CAMS:
    col = project(name, horiz, flip)
    facing = np.clip(N @ np.array(d[:]), 0, 1)
    vis = np.zeros(len(V))
    for i, p in enumerate(V):
        if facing[i] <= 0.02:
            continue
        o = Vector(p) + d * 0.004
        hit = tree.ray_cast(o, d, 5.0)
        vis[i] = 0.0 if hit[0] is not None else 1.0
    w = (facing ** 2.5) * vis * col[:, 3] ** 4 * (1.6 if name in ("front", "back") else 1.0)
    # Borde del recorte: el cielo azul del fondo se cuela en el pelo. El personaje no tiene
    # ningún color azul claro, así que esos píxeles no cuentan.
    blue = (col[:, 2] > 0.3) & (col[:, 2] > col[:, 0] + 0.1) & (col[:, 2] > col[:, 1] + 0.03)
    w[blue] = 0.0
    acc += col[:, :3] * w[:, None]; wsum += w
    print("view", name, flip, "visible", int(vis.sum()), flush=True)

# vértices sin ninguna vista: color de sus vecinos (varias pasadas)
C = np.where(wsum[:, None] > 1e-4, acc / np.maximum(wsum, 1e-4)[:, None], np.nan)
adj = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
for _ in range(40):
    miss = np.isnan(C[:, 0])
    if not miss.any():
        break
    for i in np.nonzero(miss)[0]:
        nb = [C[j] for j in adj[i] if not np.isnan(C[j, 0])]
        if nb:
            C[i] = np.mean(nb, 0)
C = np.nan_to_num(C, nan=0.1)
bm.free()

# Las imágenes están en sRGB y el atributo de color es lineal: sin convertir, el negro sale gris
C = np.clip(C, 0.0, 1.0)
C = np.where(C <= 0.04045, C / 12.92, ((C + 0.055) / 1.055) ** 2.4)
attr = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
cols = np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32)
attr.data.foreach_set("color", cols.ravel())
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("PAINTED", OUT)
