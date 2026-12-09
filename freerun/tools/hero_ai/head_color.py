## Colorea de forma limpia una cabeza generada (pelo / piel / rasgos de la cara).
## La forma 3D generada es buena, pero la pintura proyectada deja manchas de pelo en la piel y
## trozos de piel en el pelo. Aquí se separa por geometría:
##  - piel: la superficie interior (un rayo desde el vértice hacia el centro de la cabeza o el eje
##    del cuello no choca con nada antes de llegar);
##  - pelo: todo lo que queda por fuera de esa superficie (mechones, flequillo, nuca).
## Después se pinta: pelo castaño con el sombreado original, piel uniforme y, sólo en la zona de
## ojos, cejas y boca, el dibujo original.
## Uso: blender -b --python head_color.py -- painted.blend out.blend
import bpy, sys, time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]
bpy.ops.wm.open_mainfile(filepath=SRC)
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
# fuera trocitos sueltos (salpicaduras del generador)
bpy.context.view_layer.objects.active = ob; ob.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.separate(type='LOOSE'); bpy.ops.object.mode_set(mode='OBJECT')
parts = [o for o in bpy.data.objects if o.type == 'MESH']
big = max(parts, key=lambda o: len(o.data.vertices))
for o in parts:
    if o is not big and len(o.data.vertices) < 1500:
        bpy.data.objects.remove(o, do_unlink=True)
parts = [o for o in bpy.data.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active = big
if len(parts) > 1: bpy.ops.object.join()
ob = big
print("parts kept", len(parts))
me = ob.data
n = len(me.vertices)
co = np.empty(n * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
nr = np.empty(n * 3, np.float32); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)
att = me.attributes['Col']
C = np.empty(n * 4, np.float32); att.data.foreach_get('color', C); C = C.reshape(-1, 4)
c = C[:, :3].copy()
lum = c.mean(1)

# ---- grosor: rayo hacia dentro por la normal; < 0,1 = capa fina (mechón por delante de la
# piel u oreja); la piel y la cúpula del pelo son superficie exterior gruesa
t = time.time()
bvh = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get())
rc = bvh.ray_cast
th = np.full(n, 9.0, np.float32)
for i in range(n):
    p = co[i]; d = nr[i]
    h = rc(Vector((p[0] - d[0] * 0.002, p[1] - d[1] * 0.002, p[2] - d[2] * 0.002)), Vector((-d[0], -d[1], -d[2])), 0.12)
    if h[0] is not None:
        th[i] = h[3]
thin = th < 0.1
print("rays", time.time() - t, "thin", thin.mean())

def vox_major(lbl, s, it=2, thr=0.5):
    k = np.floor((co - co.min(0)) / s).astype(np.int64)
    key = (k[:, 0] * 4096 + k[:, 1]) * 4096 + k[:, 2]
    u, inv = np.unique(key, return_inverse=True)
    for _ in range(it):
        frac = np.bincount(inv, lbl.astype(float), len(u)) / np.bincount(inv, None, len(u))
        lbl = frac[inv] > thr
    return lbl

def ramp(x, a, b):
    return np.clip((x - a) / (b - a), 0.0, 1.0)
DARK = 0.06
dark = lum < DARK
# ---- piel por zonas (línea del nacimiento del pelo según el ángulo alrededor de la cabeza):
# delante, la frente bajo el flequillo; a los lados, la mejilla bajo la patilla; detrás, la nuca
ang = np.degrees(np.abs(np.arctan2(co[:, 0], -(co[:, 1] - 0.05))))
# por debajo de "lo" siempre piel, por encima de "hi" siempre pelo; entre medias decide el
# color del dibujo (suavizado), así el borde sigue el nacimiento real del pelo y no una recta
A = [0, 50, 75, 105, 130, 180]
z_ = co[:, 2]
# capa interior: distancia al eje comparada con la mínima en su "gajo" (ángulo, altura). La piel
# es la capa de dentro; los mechones que caen por delante de la frente, las sienes o la nuca
# quedan por fuera y son pelo aunque estén por debajo del nacimiento del pelo
r_ax = np.hypot(co[:, 0], co[:, 1] - 0.05)
ab = np.floor((np.degrees(np.arctan2(co[:, 0], -(co[:, 1] - 0.05))) + 180) / 4).astype(np.int64)
zb = np.clip(np.floor((z_ + 1.2) / 0.02), 0, 199).astype(np.int64)
key = ab * 200 + zb
order = np.argsort(key, kind="stable"); ks = key[order]; rs = r_ax[order]
u, st = np.unique(ks, return_index=True)
en = np.append(st[1:], len(ks))
rmin = np.full(100 * 200, 9.0)
for k_, a_, b_ in zip(u, st, en):
    rmin[k_] = np.percentile(rs[a_:b_], 2)
# suavizado entre gajos vecinos (sin escalones de un gajo a otro)
R = rmin.reshape(100, 200)
Rp = np.pad(R, 1, mode="edge")
R2 = np.min(np.stack([Rp[1 + da:101 + da, 1 + dz:201 + dz] for da in (-1, 0, 1) for dz in (-1, 0, 1)]), 0)
rmin = R2.ravel()
dr = r_ax - rmin[key]
def vox_mean(val, s_):
    k = np.floor((co - co.min(0)) / s_).astype(np.int64)
    kk = (k[:, 0] * 4096 + k[:, 1]) * 4096 + k[:, 2]
    u_, inv_ = np.unique(kk, return_inverse=True)
    return (np.bincount(inv_, val, len(u_)) / np.bincount(inv_, None, len(u_)))[inv_]
ne = len(me.edges)
E = np.empty(ne * 2, np.int64); me.edges.foreach_get('vertices', E); E = E.reshape(-1, 2)
deg = np.bincount(E.ravel(), minlength=n).astype(np.float64) + 1.0
def mesh_smooth(val, it):
    # media con los vecinos de la malla (sin la cuadrícula de los vóxeles: bordes suaves)
    v = val.astype(np.float64)
    for _ in range(it):
        acc = v.copy()
        acc += np.bincount(E[:, 0], v[E[:, 1]], n) + np.bincount(E[:, 1], v[E[:, 0]], n)
        v = acc / deg
    return v
w_in = mesh_smooth(1 - ramp(dr, 0.03, 0.06), 25)     # 1 = capa de piel, 0 = mechón por fuera
inner = w_in > 0.5
lo = np.interp(ang, A, [0.1, 0.1, -0.18, -0.2, -0.56, -0.56])
SOFT = np.interp(ang, A, [0.05, 0.05, 0.08, 0.08, 0.08, 0.08])
t_hl = ramp(z_, lo - SOFT, lo)       # 0 piel ... 1 pelo: el nacimiento del pelo se difumina
warm = (c[:, 0] > c[:, 2] * 1.6) & (lum > 0.06)
side = (ang > 60) & (ang < 125)
# orejas (posición medida en el modelo): piel entera
ear_e = ((np.abs(co[:, 0]) - 0.5) / 0.14) ** 2 + ((co[:, 1] - 0.11) / 0.085) ** 2 + ((z_ + 0.3) / 0.16) ** 2
ear = (ear_e < 1.0) & side
ear = ear & (warm | (r_ax - rmin[key] > 0.03))
face_core = (ang < 55) & (z_ < -0.28) & (z_ > -0.72) & (co[:, 1] < -0.1)
neck = (z_ < -0.7) | ((z_ < -0.5) & (ang > 55) & (ang < 140))
skin = (z_ < lo) & (inner | face_core | neck) | ear
# mechones finos y oscuros por delante de la piel (flequillo, patillas, mechones de la nuca)
# cualquier capa fina por encima de la boca es un mechón (también los que vienen pintados color
# piel en el dibujo): fuera la nariz y las orejas, que también son finas
nose = (np.abs(co[:, 0]) < 0.09) & (z_ < -0.27) & (z_ > -0.52) & (co[:, 1] < -0.55)
# delante (flequillo) vale cualquier capa fina; a los lados y detrás sólo si queda por fuera de
# la piel o el dibujo ya es oscuro (si no, la piel bajo el pelo se llenaba de manchas)
strand = vox_major(thin, 0.015, 1) & (z_ > -0.6) & ~ear & ~nose
strand &= (ang < 50) | (w_in < 0.35)
strand_w = np.clip(mesh_smooth(strand.astype(float), 4) * 1.6, 0, 1)
print("strand", strand.sum())
skin &= ~strand
# peso continuo de piel (0..1) para que el borde pelo/piel no haga escalones
# por debajo del nacimiento del pelo todo es piel salvo los mechones finos que cuelgan por fuera
# (los bultos de mandíbula y sienes quedaban "por fuera" del gajo y salían como manchas de pelo)
thin_v = vox_major(thin, 0.015, 1)
low_side = (ang >= 50) & (z_ < np.minimum(lo, -0.38))     # mandíbula, bajo la oreja y nuca
base = ramp(w_in, 0.3, 0.7) * (1 - t_hl)
solid = (1 - t_hl) * np.where(thin_v, ramp(w_in, 0.3, 0.7), 1.0)
# sienes y patillas: la capa interior muy suavizada, para que el borde salga en una pieza y no a manchas
temple = (ang >= 50) & (ang < 135) & ~low_side
w_in2 = mesh_smooth(w_in, 80)
base = np.where(temple, ramp(w_in2, 0.4, 0.6) * (1 - t_hl), base)
sk_w = np.where(face_core | neck | ear, 1.0, np.where(low_side, solid, base))
sk_w = np.maximum(sk_w, ear.astype(float))
sk_w[strand] = 0.0
sk_w = np.clip(mesh_smooth(sk_w, 30), 0, 1)
# el suavizado no puede devolver piel a los mechones; los restos débiles de piel en el pelo fuera
sk_w = ramp(sk_w, 0.25, 0.75) * (1 - strand_w)
skin = sk_w > 0.02
# ---- rasgos con el dibujo original: franja de ojos y cejas, y nariz y boca en el centro
front = skin & (nr[:, 1] < -0.2) & (co[:, 1] < -0.2)
ax_ = np.abs(co[:, 0])
# ojos: elipse alrededor de cada ojo (blanco, iris, pestañas), con borde suave
w_eye = np.zeros(n)
w_brow = np.zeros(n)
for cx in (-0.265, 0.22):
    e = ((co[:, 0] - cx) / 0.13) ** 2 + ((z_ + 0.245) / 0.068) ** 2
    w_eye = np.maximum(w_eye, 1 - ramp(e, 0.7, 1.0))
    # cejas: sólo el trazo negro encima del ojo (no la sombra del flequillo, que es marrón medio)
    # (peso suave según lo oscuro: el trazo negro se queda, la sombra marrón pasa a piel)
    bb = (1 - ramp(np.abs(co[:, 0] - cx), 0.13, 0.17)) * ramp(z_, -0.22, -0.2) * (1 - ramp(z_, -0.13, -0.11))
    # ceja dibujada: trazo grueso y recto, más bajo junto a la nariz (gesto serio, como el dibujo)
    sg = np.sign(cx)
    t = (co[:, 0] - cx) * sg                      # >0 hacia fuera, <0 hacia la nariz
    zc = -0.162 + 0.12 * np.clip(t, -0.13, 0.15) - 0.6 * np.clip(t, -0.13, 0.15) ** 2
    half = 0.024 - 0.07 * np.clip(t - 0.05, 0, 0.1)    # se afina hacia fuera
    db = np.abs(z_ - zc) / np.maximum(half, 0.008)
    along = (1 - ramp(t, 0.12, 0.15)) * ramp(t, -0.14, -0.11)
    w_brow = np.maximum(w_brow, (1 - ramp(db, 0.75, 1.0)) * along)
# nariz y boca: sólo las líneas oscuras del dibujo (la sombra suave se queda en piel)
w_mouth = ramp(z_, -0.64, -0.6) * (1 - ramp(z_, -0.36, -0.32)) * (1 - ramp(ax_, 0.12, 0.16))
wf = np.where(front, w_eye, 0.0) * (1 - strand_w)
feat = wf > 0.0
face_front = front & (z_ > -0.66) & (z_ < 0.05) & inner & (strand_w < 0.5)
cheek = front & (z_ > -0.56) & (z_ < -0.42) & (ax_ > 0.18) & (ax_ < 0.34)
print("feat", feat.sum(), "cheek", cheek.sum())

# ---- colores base
hair = ~skin
hb = np.median(c[hair & (lum < np.percentile(lum[hair], 80))], 0)
sk_ref = cheek & warm & (lum > np.percentile(lum[cheek & warm], 40))
sb = np.median(c[sk_ref], 0)
hl = np.median(lum[hair]); sl = np.median(lum[sk_ref])
hb = np.array([0.060, 0.031, 0.022])    # castaño (lineal), el sombreado sale del dibujo original
print("hair base", hb, "skin base", sb)

out = c.copy()
# luz del pelo: sólo variación suave (sin las manchas claras del dibujo)
r_h = np.clip(mesh_smooth(np.minimum(lum, hl * 1.6), 12) / max(hl, 1e-4), 0.75, 1.35)
out[hair] = hb * r_h[hair, None]
r_s = np.clip(lum / max(sl, 1e-4), 0.88, 1.12)
out[skin] = sb * r_s[skin, None]
# en la cara, sin las sombras pintadas de los mechones (la luz la pone el juego)
r_f = np.clip(lum / max(sl, 1e-4), 0.95, 1.05)
out[face_front] = sb * r_f[face_front, None]
# mezcla suave pelo/piel en el borde
hair_col = hb * r_h[:, None]
bw = skin & (sk_w < 0.999)
out[bw] = hair_col[bw] * (1 - sk_w[bw, None]) + out[bw] * sk_w[bw, None]
# nacimiento del pelo difuminado: la piel se oscurece hacia el color del pelo
hcol = hb * 0.8

# rasgos: el dibujo original, pero lo que es "pelo" pintado dentro de la piel de la cara
# (sombra de mechones) se aclara hacia la piel salvo ojos y cejas (oscuros y muy contrastados)
out[feat] = out[feat] * (1 - wf[feat, None]) + c[feat] * wf[feat, None]
wb = np.where(front, w_brow, 0.0) * (1 - strand_w)
bm = wb > 0
out[bm] = out[bm] * (1 - wb[bm, None]) + np.array([0.022, 0.012, 0.009]) * wb[bm, None]
ml = front & (w_mouth > 0) & (lum < sl * 0.45)
out[ml] = out[ml] * (1 - w_mouth[ml, None]) + c[ml] * w_mouth[ml, None]
# ---- pendiente de aro plateado en el lóbulo de cada oreja (como en las imágenes de referencia)
earv = ear
for sg in (-1, 1):
    k = earv & (np.sign(co[:, 0]) == sg)
    if k.sum() < 50:
        continue
    zs = co[k, 2]
    lobe_z = np.percentile(zs, 3)
    low = k & (co[:, 2] < lobe_z + 0.03)
    lobe = co[low].mean(0)
    ring = np.linalg.norm(co - lobe, axis=1) < 0.034
    out[ring] = np.array([0.75, 0.76, 0.8])
    print("earring", sg, lobe.round(3), ring.sum())
C[:, :3] = out
att.data.foreach_set('color', C.ravel())
lab = me.attributes.new("is_skin", 'FLOAT', 'POINT')
lab.data.foreach_set('value', skin.astype(np.float32))
me.update()
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("HEAD COLOR DONE", skin.mean(), feat.sum())
