## PROFECT FREERUNN · protagonista: pelo de punta como la referencia (paso 1b, tras v2_build.py).
##   blender -b --python tools/athlete/v2_spiky.py
## Empuja hacia fuera las capas del pelo (short02 y sus capas) en ~30 mechones afilados repartidos por la
## parte de arriba y de atrás de la cabeza: cada mechón es un pico suave (más largo arriba, corto
## en la nuca y las sienes), con un giro hacia atrás como el peinado despeinado de la referencia.
import bpy, math, os
from mathutils import Vector
V2 = "/opt/mh/out/v2"
bpy.ops.wm.open_mainfile(filepath=V2 + "/v2.blend")
O = bpy.data.objects
rig = next(o for o in O if o.type == "ARMATURE")
hb = rig.data.bones["head"]
c = rig.matrix_world @ (hb.head_local * 0.35 + hb.tail_local * 0.65)   # centro del cráneo
N_TUFT = int(os.environ.get("HAIR_N", "28"))
tufts = []
ga = math.pi * (3 - math.sqrt(5))
for i in range(N_TUFT * 2):
    y = 1 - (i + 0.5) / (N_TUFT * 2) * 2           # esfera de Fibonacci, solo la mitad superior
    if y < 0.05:
        continue
    r = math.sqrt(1 - y * y)
    th = ga * i
    d = Vector((math.cos(th) * r, math.sin(th) * r, y))
    if d.y < -0.55 and d.z < 0.55:                  # nada sobre la frente baja (y- = delante)
        continue
    tufts.append(d.normalized())
print("TUFTS", len(tufts))
SPREAD = float(os.environ.get("HAIR_SPREAD", "0.28"))
K = float(os.environ.get("HAIR_K", "0.022"))
POW = float(os.environ.get("HAIR_POW", "1.6"))
for o in O:
    if o.type != "MESH" or not o.name.startswith("Human.short02"):
        continue
    mw = o.matrix_world
    inv = mw.inverted()
    n = 0
    for v in o.data.vertices:
        p = mw @ v.co
        d = p - c
        if d.length < 1e-4:
            continue
        dn = d.normalized()
        w = 0.0
        for t in tufts:
            a = dn.angle(t)
            w = max(w, math.exp(-(a / SPREAD) ** 2))
        up = max(0.0, min(1.0, (dn.z + 0.15) / 0.8))      # más largo arriba, corto en nuca y sienes
        k = K * (w ** POW) * up                         # mechón corto y despeinado
        if k <= 1e-4:
            continue
        back = Vector((0, 0.35, 0.15)) * k                # caída hacia atrás (y+ = detrás)
        v.co = inv @ (p + dn * k + back)
        n += 1
    print("SPIKY", o.name, n)
bpy.ops.wm.save_as_mainfile(filepath=V2 + "/v2.blend")
