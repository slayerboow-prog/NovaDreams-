"""Los dos Colosos: guardianes encapuchados de 14 m esculpidos como volumen (túnica con pliegues, esclavina, capucha hueca, brazos y lanza).
1) python3 coloso.py <crudo.npz>   (numpy y scikit-image)     2) blender -b --python coloso.py -- <crudo.npz> <salida.npz>
Guarda P0 N0 T0 (entero) y P1 N1 T1 (brazo y capucha rotos). Miran a -y; base en z = 0."""
import sys, math, numpy as np
OUT = sys.argv[-1]; H = .085
if '--' in sys.argv:   # aligera la malla y la enseña
    import bpy; from mathutils import Vector
    d = np.load(sys.argv[-2]); r = {}; bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene
    for q in (0, 1):
        me = bpy.data.meshes.new('c'); me.from_pydata(d[f'P{q}'].tolist(), [], d[f'T{q}'].tolist()); me.update(); o = bpy.data.objects.new('c', me); S.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = 16000 / len(me.polygons); bpy.ops.object.convert(target='MESH'); o = bpy.context.view_layer.objects.active; me = o.data; o.select_set(False)
        for f in me.polygons: f.use_smooth = True
        r[f'P{q}'] = np.array([v.co for v in me.vertices], 'f'); r[f'N{q}'] = np.array([v.normal for v in me.vertices], 'f'); r[f'T{q}'] = np.array([f.vertices for f in me.polygons], 'i'); o.location.x = q * 9; print('coloso', q, len(me.polygons))
    np.savez_compressed(OUT, **r); S.render.engine = 'CYCLES'; S.cycles.samples = 16; l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3; l.rotation_euler = (.8, .55, 0); S.collection.objects.link(l); S.world = bpy.data.worlds.new('w'); S.world.color = (.2, .2, .22)
    c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); S.collection.objects.link(c); S.camera = c; c.location = (-3, -25, 4); c.rotation_euler = (Vector((4.5, 0, 7.4)) - c.location).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = 34; S.render.resolution_x = 1000; S.render.resolution_y = 900; S.render.filepath = OUT + '.png'; bpy.ops.render.render(write_still=True); sys.exit()
X, Y, Z = np.meshgrid(np.arange(-3.9, 3.95, H), np.arange(-3.9, 3.6, H), np.arange(-.3, 16.6, H), indexing='ij'); X, Y, Z = (a.astype('f') for a in (X, Y, Z))
def union(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def resta(a, b, k): h = np.clip(.5 - .5 * (a + b) / k, 0, 1); return a * (1 - h) - b * h + k * h * (1 - h)
def ruido(s, f):
    r = np.random.default_rng(s); o = 0
    for i in range(7): d = r.normal(size=3) * f; o = o + np.sin(X * d[0] + Y * d[1] + Z * d[2] + r.random() * 6.3)
    return o / 7
def capsula(a, b, ra, rb):
    a, b = np.array(a), np.array(b); d = b - a; t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / d.dot(d), 0, 1); return np.sqrt((X - a[0] - d[0] * t) ** 2 + (Y - a[1] - d[1] * t) ** 2 + (Z - a[2] - d[2] * t) ** 2) - (ra + (rb - ra) * t), t
def elipse(c, r): q = np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2); return (q - 1) * min(r)
def tela(zs, rs, ex, ey, n, amp, fase, techo, suelo):
    """Paño colgante: perfil por alturas y pliegues de cresta redonda y valle hondo, que no bajan rectos."""
    r = np.interp(Z, zs, rs); th = np.arctan2(X / ex, -Y / ey); w = .55 * np.sin(Z * .45 + fase) + .35 * np.sin(Z * 1.1 + th * 2 + fase * 2)
    u = th * n + w + .8 * np.sin(th * 3 + fase); p = 1 - np.abs(np.sin(u / 2)) ** .8; p2 = np.sin(u * 1.63 + 1.7 + Z * .3); a = np.interp(Z, amp[0], amp[1])
    d = (np.sqrt((X / ex) ** 2 + (Y / ey) ** 2) - r + a * (p * 1.25 - .35) + a * .16 * p2) * min(ex, ey) * .8; return np.maximum(np.maximum(d, Z - techo), suelo - Z)
def figura(roto):
    f = tela([0, .5, 3, 6, 8.5, 10.2, 11.2, 11.9], [2.75, 2.62, 2.2, 1.95, 1.9, 1.85, 1.6, .9], 1.08, .92, 15, ([0, 4, 9, 12], [.42, .36, .2, .1]), .4, 11.9, 0)
    f = union(f, tela([8.6, 9.2, 10.6, 11.5, 12.2], [2.5, 2.36, 2.02, 1.5, .85], 1.13, .95, 11, ([8.6, 10.5, 12], [.24, .16, .04]), 2.1, 12.3, 8.7 + .22 * np.cos(np.arctan2(X, -Y) * 2)), .1)
    for s in (-1, 1):
        cortado = roto and s > 0; el = (2.42 * s, -.75, 8.7); ma = (.42 * s, -2.42, 9.35 if s < 0 else 8.35)
        a, _ = capsula((1.75 * s, .05, 11.0), el, .78, .74); f = union(f, a, .35)
        if cortado: continue
        b, t = capsula(el, (ma[0] + .55 * s, ma[1] + .28, ma[2]), .7, .62); caida = np.clip(-(Z - (el[2] + (ma[2] - el[2]) * t)), 0, 2); b = b - .42 * t * np.exp(-((caida - .7) / .6) ** 2) + .07 * np.sin(t * 16 + caida * 3 + s)   # manga ancha, con arrugas
        f = union(f, b, .22); m, _ = capsula((ma[0] + .6 * s, ma[1] + .3, ma[2]), (ma[0] + .12 * s, ma[1], ma[2]), .3, .34); f = union(f, m, .06)
        for k in range(4): q, _ = capsula((ma[0] + .1 * s, ma[1] - .1, ma[2] - .27 + k * .18), (ma[0] - .5 * s, ma[1] - .27, ma[2] - .27 + k * .18), .115, .1); f = union(f, q, .03)
    cap = union(elipse((0, .12, 13.15), (1.12, 1.28, 1.62)), elipse((0, .5, 14.2), (.55, .75, .85)), .5); cap = cap + .05 * np.sin(np.arctan2(X, Z - 12.9) * 9) * np.clip(1 - (Y + 1.1) / 1.6, 0, 1)
    f = union(f, cap, .18); f = resta(f, elipse((0, -1.05, 12.95), (.7, 1.3, 1.05)), .1)
    f = union(f, elipse((0, .02, 12.7), (.42, .5, .7)), .08)   # el rostro, apenas insinuado en la sombra
    c = union(tela([.2, .8, 8], [.0, .0, .0], 1, 1, 1, ([0, 1], [0, 0]), 0, .1, 0), np.maximum(np.abs(Z - 7.55) - .17, np.abs(np.sqrt((X / 1.08) ** 2 + (Y / .92) ** 2) - 1.92) - .2), .05); f = union(f, c, .08)   # cinturón
    for u in (-1, 1): q, _ = capsula((.95 * u, -2.2, .28), (1.05 * u, -2.95, .2), .42, .34); f = union(f, q, .1)
    if roto:   # falta el antebrazo derecho y un lado de la capucha; rotura rugosa
        rug = .22 * ruido(4, 2.2) + .1 * ruido(9, 5); f = np.maximum(f, .62 * X + .3 * Y + .72 * (Z - 13.55) - .35 + rug); f = np.maximum(f, -(elipse((2.5, -1.5, 8.2), (1.0, 1.2, 1.1)) + rug))
    f = f + .035 * ruido(1, 1.1) + .016 * ruido(2, 3.3)
    return np.maximum(f, -Z)
from skimage import measure
r = {}
for q in (0, 1): P, T, _, _ = measure.marching_cubes(figura(q), 0, spacing=(H, H, H)); r[f'P{q}'] = P + [X[0, 0, 0], Y[0, 0, 0], Z[0, 0, 0]]; r[f'T{q}'] = T
np.savez(OUT, **r); print({k: v.shape for k, v in r.items()})
