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
A = [0, 55, 75, 105, 130, 180]
lo = np.interp(ang, A, [-0.13, -0.13, -0.24, -0.28, -0.6, -0.6])
z_ = co[:, 2]
SOFT = np.interp(ang, A, [0.06, 0.06, 0.1, 0.1, 0.1, 0.1])
skin = z_ < lo + SOFT
t_hl = ramp(z_, lo, lo + SOFT)       # 0 piel ... 1 pelo: el nacimiento del pelo se difumina
t_hl[(ang < 50) & (nr[:, 1] < -0.35)] = 0.0   # de frente lo decide el dibujo (abajo)
# mechones finos y oscuros por delante de la piel (flequillo, patillas, mechones de la nuca)
skin &= ~(thin & vox_major(dark, 0.02, 1) & ((co[:, 2] > -0.6) | ((ang > 110) & (co[:, 2] > -0.7))))
# orejas: color piel a los lados, hasta la parte de arriba de la oreja
warm = (c[:, 0] > c[:, 2] * 1.6) & (lum > 0.06)
side = (ang > 60) & (ang < 125)
ear = side & (co[:, 2] > -0.55) & (co[:, 2] < 0.05) & warm & (np.hypot(co[:, 0], co[:, 1] - 0.05) > 0.45)
skin |= vox_major(ear, 0.025, 1, 0.4) & side & (co[:, 2] < 0.05)

# ---- rasgos con el dibujo original: franja de ojos y cejas, y nariz y boca en el centro
front = skin & (nr[:, 1] < -0.2) & (co[:, 1] < -0.2)
ax_ = np.abs(co[:, 0])
# ojos: elipse alrededor de cada ojo (blanco, iris, pestañas), con borde suave
w_eye = np.zeros(n)
for cx in (-0.265, 0.22):
    e = ((co[:, 0] - cx) / 0.13) ** 2 + ((z_ + 0.245) / 0.068) ** 2
    w_eye = np.maximum(w_eye, 1 - ramp(e, 0.7, 1.0))
    # cejas: sólo el trazo negro encima del ojo (no la sombra del flequillo, que es marrón medio)
    # (peso suave según lo oscuro: el trazo negro se queda, la sombra marrón pasa a piel)
    bb = (1 - ramp(np.abs(co[:, 0] - cx), 0.13, 0.17)) * ramp(z_, -0.22, -0.2) * (1 - ramp(z_, -0.13, -0.11))
    w_eye = np.maximum(w_eye, bb * (1 - ramp(lum, 0.03, 0.1)))
# nariz y boca: sólo las líneas oscuras del dibujo (la sombra suave se queda en piel)
w_mouth = ramp(z_, -0.64, -0.6) * (1 - ramp(z_, -0.36, -0.32)) * (1 - ramp(ax_, 0.12, 0.16))
wf = np.where(front, w_eye, 0.0)
feat = wf > 0.0
face_front = front & (z_ > -0.66) & (z_ < -0.13)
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
r_h = np.clip(lum / max(hl, 1e-4), 0.7, 2.4)
out[hair] = hb * r_h[hair, None]
r_s = np.clip(lum / max(sl, 1e-4), 0.88, 1.12)
out[skin] = sb * r_s[skin, None]
# en la cara, sin las sombras pintadas de los mechones (la luz la pone el juego)
r_f = np.clip(lum / max(sl, 1e-4), 0.95, 1.05)
out[face_front] = sb * r_f[face_front, None]
# nacimiento del pelo difuminado: la piel se oscurece hacia el color del pelo
hcol = hb * 0.8
out[skin] = out[skin] * (1 - t_hl[skin, None]) + hcol * t_hl[skin, None]
# rasgos: el dibujo original, pero lo que es "pelo" pintado dentro de la piel de la cara
# (sombra de mechones) se aclara hacia la piel salvo ojos y cejas (oscuros y muy contrastados)
out[feat] = out[feat] * (1 - wf[feat, None]) + c[feat] * wf[feat, None]
ml = front & (w_mouth > 0) & (lum < sl * 0.45)
out[ml] = out[ml] * (1 - w_mouth[ml, None]) + c[ml] * w_mouth[ml, None]
# frente bajo el flequillo, vista de frente: el dibujo original es fiel (se proyectó desde la
# imagen frontal), así que se respeta su reparto pelo/piel, pero recoloreado y sin bloques: cada
# punto mezcla piel y pelo según lo claro que era en el dibujo
fh = (co[:, 1] < -0.25) & (nr[:, 1] < -0.35) & (ax_ < 0.44) & (z_ > -0.14) & (z_ < 0.28)
wfh = ramp(z_, -0.14, -0.1) * (1 - ramp(z_, 0.2, 0.28)) * (1 - ramp(ax_, 0.38, 0.44))
ws = ramp(lum, 0.15, 0.32)[fh]
mix = hb[None, :] * r_h[fh, None] * (1 - ws[:, None]) + sb[None, :] * ws[:, None]
out[fh] = out[fh] * (1 - wfh[fh, None]) + mix * wfh[fh, None]
# ---- pendiente de aro plateado en el lóbulo de cada oreja (como en las imágenes de referencia)
earv = skin & side & (np.hypot(co[:, 0], co[:, 1] - 0.05) > 0.45) & (co[:, 2] > -0.55) & (co[:, 2] < 0.05)
for sg in (-1, 1):
    k = earv & (np.sign(co[:, 0]) == sg)
    if k.sum() < 50:
        continue
    zs = co[k, 2]
    lobe_z = np.percentile(zs, 3)
    low = k & (co[:, 2] < lobe_z + 0.03)
    lobe = co[low].mean(0)
    ring = np.linalg.norm(co - lobe, axis=1) < 0.028
    out[ring] = np.array([0.55, 0.56, 0.6])
    print("earring", sg, lobe.round(3), ring.sum())
C[:, :3] = out
att.data.foreach_set('color', C.ravel())
lab = me.attributes.new("is_skin", 'FLOAT', 'POINT')
lab.data.foreach_set('value', skin.astype(np.float32))
me.update()
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("HEAD COLOR DONE", skin.mean(), feat.sum())
