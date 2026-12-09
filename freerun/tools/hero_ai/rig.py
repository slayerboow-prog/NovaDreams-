## Monta el modelo pintado (paint.py) en el esqueleto UAL del juego:
##  1. copia ligera de la malla con UV y la textura horneada desde el color por vértice de la densa;
##  2. la escala y centra sobre el maniquí UAL;
##  3. baja los brazos del esqueleto hasta los de la malla (está con los brazos caídos) y pesa
##     con pesos automáticos en esa pose, que queda como reposo.
## Uso: blender -b --python rig.py -- painted.blend UAL1_Standard.glb out.glb tex.png
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
PAINTED, UAL, OUT, TEX = argv[:4]
FACES = int(argv[4]) if len(argv) > 4 else 40000

bpy.ops.wm.open_mainfile(filepath=PAINTED)
dense = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
dense.name = "Dense"

# ---- maniquí UAL: altura y esqueleto
bpy.ops.import_scene.gltf(filepath=UAL)
arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
ual_meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o is not dense]
body_meshes = [o for o in ual_meshes if o.name.startswith('Mannequin')] or ual_meshes   # (el glb trae también una esfera)
zs = [(o.matrix_world @ v.co).z for o in body_meshes for v in o.data.vertices]
ual_h = max(zs) - min(zs)
ual_z0 = min(zs)
for o in ual_meshes:
    bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
arm.animation_data_clear()
arm.matrix_world = Matrix.Identity(4) @ arm.matrix_world
print("UAL height", ual_h, "z0", ual_z0)

def bone_head(name):
    return arm.matrix_world @ arm.data.bones[name].head_local

# ---- escala y centrado de la malla densa
V = np.array([v.co[:] for v in dense.data.vertices])
mn, mx = V.min(0), V.max(0)
s = ual_h / (mx[2] - mn[2])
pel = bone_head("pelvis")
off = Vector((pel.x - (mn[0] + mx[0]) / 2 * s, pel.y - (mn[1] + mx[1]) / 2 * s, ual_z0 - mn[2] * s))
for v in dense.data.vertices:
    v.co = Vector(v.co) * s + off
dense.data.update()
print("scale", s)

# ---- mejillas: las vistas laterales dejan mechones oscuros pintados sobre la piel de los lados
# de la cara. Entre la barbilla y los ojos, en la mitad delantera de la cabeza, lo oscuro de los
# lados pasa a color piel (ojos y cejas miran al frente y no se tocan).
hz = bone_head("Head").z
ca_ = dense.data.color_attributes["Col"]
Cc = np.zeros(len(dense.data.vertices) * 4, dtype=np.float32); ca_.data.foreach_get("color", Cc); Cc = Cc.reshape(-1, 4)
DVn = np.array([v.co[:] for v in dense.data.vertices]); Nn = np.array([v.normal[:] for v in dense.data.vertices])
head = (DVn[:, 2] > hz - 0.2) & (DVn[:, 2] < hz + 0.05)
hy = DVn[head, 1].mean() if head.any() else 0.0
lum = Cc[:, :3] @ np.array([0.3, 0.55, 0.15])
face = head & (Nn[:, 1] < -0.85) & (lum > 0.25)
if face.sum() > 20:
    skin = np.median(Cc[face, :3], 0)
    cheek = head & (DVn[:, 1] < hy) & (np.abs(Nn[:, 0]) > 0.45) & (Nn[:, 1] < 0.25) & (lum < 0.12)
    VW = next((a[8:] for a in sys.argv if a.startswith("--views=")), "")
    if VW:
        # Debajo de los ojos y fuera del centro de la cara solo hay piel: lo oscuro ahí es la
        # línea de contorno del dibujo, que la vista de frente pinta en las mejillas al girar.
        im0 = bpy.data.images.load(f"{VW}/front_rgba.png"); W0, H0 = im0.size
        Ci = np.array(im0.pixels[:], dtype=np.float32).reshape(H0, W0, 4)[::-1]
        Ai = Ci[:, :, 3] > 0.5; ys0, xs0 = np.nonzero(Ai); ix0, ix1, iy0, iy1 = xs0.min(), xs0.max(), ys0.min(), ys0.max()
        ski = (Ci[:, :, 0] > 0.55) & (Ci[:, :, 0] - Ci[:, :, 2] > 0.25) & (Ci[:, :, 1] > Ci[:, :, 2]) & Ai
        cn = ski.sum(1)
        ft = next(y for y in range(iy0, iy1) if cn[y] > 30)
        fb = next((y for y in range(ft + 20, iy1) if cn[y] < 5), ft + 150)
        dmn0, dmx0 = DVn.min(0), DVn.max(0)
        zof = lambda y: dmx0[2] - (y - iy0) / (iy1 - iy0) * (dmx0[2] - dmn0[2])
        xof = lambda x: dmn0[0] + (x - ix0) / (ix1 - ix0) * (dmx0[0] - dmn0[0])
        md = [y for y in range(ft + (fb - ft) // 4, ft + 3 * (fb - ft) // 4) if cn[y] > 4]
        fx0 = xof(np.median([np.nonzero(ski[y])[0].min() for y in md])); fx1 = xof(np.median([np.nonzero(ski[y])[0].max() for y in md]))
        fcx, fhw = (fx0 + fx1) / 2, (fx1 - fx0) / 2
        zt0, zb0 = zof(ft), zof(fb)
        zeye = zt0 - 0.45 * (zt0 - zb0)
        low = (DVn[:, 2] > zb0) & (DVn[:, 2] < zeye) & (np.abs(DVn[:, 0] - fcx) > 0.42 * fhw) & (np.abs(DVn[:, 0] - fcx) < 1.15 * fhw) \
            & (DVn[:, 1] < hy) & (lum < 0.2)
        cheek |= low
        print("outline fix", int(low.sum()))
    Cc[cheek, :3] = skin
    ca_.data.foreach_set("color", Cc.ravel())
    print("cheek fix", int(cheek.sum()), "skin", skin)

# ---- brazos y costados: la proyección del dibujo deja en los brazos las líneas de contorno y
# el hueco brazo-cuerpo (rayas y manchas negras) y en los costados de la camiseta el fondo blanco.
# Brazo = lo que queda fuera del tronco en cada corte horizontal (con los brazos bajados hay hueco
# entre brazo y cuerpo). En el brazo: piel limpia (salvo la muñequera, banda oscura en el antebrazo);
# en los costados del tronco a la altura de la camiseta: lo blanco pasa a negro camiseta.
Cc = np.zeros(len(dense.data.vertices) * 4, dtype=np.float32); ca_.data.foreach_get("color", Cc); Cc = Cc.reshape(-1, 4)
lum = Cc[:, :3] @ np.array([0.3, 0.55, 0.15])
pelx = bone_head("pelvis").x
sh_z = min(bone_head("upperarm_l").z, bone_head("upperarm_r").z)
hip_z = bone_head("pelvis").z
armm = np.zeros(len(DVn), dtype=bool)
BIN = 0.01
# En cada corte horizontal (de abajo arriba) se buscan los tramos ocupados en x. Si hay 3 o más
# (brazo, tronco o piernas, brazo), el primero y el último, si son estrechos, son los brazos.
# Más arriba, donde el brazo ya toca el tronco (axila), se sigue el brazo por continuidad: su
# mitad exterior (la que se ve) es brazo.
last = {-1: None, 1: None}
for z0 in np.arange(hip_z - 0.65, sh_z + 0.02, 0.015):
    sl = (DVn[:, 2] >= z0) & (DVn[:, 2] < z0 + 0.015)
    if sl.sum() < 10:
        continue
    idx = np.nonzero(sl)[0]
    xs = DVn[idx, 0]
    bins = np.floor((xs - pelx) / BIN).astype(int)
    occ = sorted(set(bins.tolist()))
    runs = []
    for b_ in occ:
        if runs and b_ - runs[-1][1] <= 2:
            runs[-1][1] = b_
        else:
            runs.append([b_, b_])
    for side, run in ((-1, runs[0]), (1, runs[-1])):
        wid = (run[1] - run[0] + 1) * BIN
        if len(runs) >= 3 and wid < 0.14:
            m_ = (bins >= run[0]) & (bins <= run[1])
            armm[idx[m_]] = True
            last[side] = ((run[0] + run[1] + 1) * 0.5 * BIN + pelx, wid * 0.5)
        elif last[side] is not None and z0 > hip_z:
            c_, r_ = last[side]
            m_ = side * (xs - c_) > -0.35 * r_
            armm[idx[m_]] = True
armm0 = armm.copy()
# piel y líneas marrones del dibujo (tono cálido); la tela del pantalón es negra o gris neutra
warm = (Cc[:, 0] > 0.035) & (Cc[:, 0] > Cc[:, 2] * 1.35)
# El puño toca el muslo: ahí los tramos se juntan y la pasada anterior no lo marcaba, así que la
# palma se pintaba con la tela negra del pantalón. Se baja desde el antebrazo siguiendo su centro
# (x, y) y se marca lo que queda dentro de su radio.
for side in (-1, 1):
    cen = None; zmerge = None; added = 0
    for z0 in np.arange(hip_z + 0.1, hip_z - 0.75, -0.015):
        if zmerge is not None and z0 < zmerge - 0.32:      # puño y dedos
            break
        sl = (DVn[:, 2] >= z0) & (DVn[:, 2] < z0 + 0.015) & (np.sign(DVn[:, 0] - pelx) == side)
        idx = np.nonzero(sl)[0]
        if len(idx) == 0:
            continue
        am = armm0[idx]
        if am.sum() >= 8 and zmerge is None:
            P = DVn[idx[am], :2]; c = P.mean(0)
            r = min(0.07, float(np.percentile(np.linalg.norm(P - c, axis=1), 90)))
            cen = (c, r)
        elif cen is not None:
            if zmerge is None:
                zmerge = z0
            c, r = cen
            d = np.linalg.norm(DVn[idx, :2] - c, axis=1)
            # dentro del radio del puño, y algo más allá lo que no es tela negra (dedos con líneas
            # del dibujo o grises del muslo)
            # Por debajo de la muñeca, solo lo que no es tela negra (la piel y los dedos); el núcleo
            # del puño entero. Cuando ya casi no queda piel en el corte, el puño ha terminado.
            cand = d < 0.14
            lit = cand & warm[idx]
            if z0 < zmerge - 0.08 and lit.sum() < 15:
                break
            m_ = (d < r * 1.1) | lit
            armm[idx[m_]] = True; added += int(m_.sum())
    # Dedos curvados que quedan fuera del radio: se crece desde lo ya marcado por vóxeles de 1,5 cm,
    # solo sobre lo que no es tela negra, dentro de la zona del puño.
    if zmerge is not None:
        zone = (np.sign(DVn[:, 0] - pelx) == side) & (DVn[:, 2] < zmerge + 0.03) & (DVn[:, 2] > zmerge - 0.32)
        zi_ = np.nonzero(zone)[0]
        key = np.floor(DVn[zi_] / 0.015).astype(np.int64)
        kid = (key[:, 0] + 1000) * 4000000 + (key[:, 1] + 1000) * 2000 + (key[:, 2] + 1000)
        litz = warm[zi_]
        for _ in range(5):
            occ = np.unique(kid[armm[zi_]])
            offs = np.array([dx * 4000000 + dy * 2000 + dz for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)])
            dil = np.unique((occ[:, None] + offs[None, :]).ravel())
            new = np.isin(kid, dil) & litz & ~armm[zi_]
            if not new.any():
                break
            armm[zi_[new]] = True; added += int(new.sum())
        # líneas del dibujo y puntas sueltas dentro de la mano: un vértice sin marcar cuyo vóxel
        # (y vecinos) es mayoritariamente mano pasa a mano
        for _ in range(2):
            mk_ = armm[zi_]
            uk, inv = np.unique(kid, return_inverse=True)
            tot = np.bincount(inv); mar = np.bincount(inv, weights=mk_.astype(float))
            frac = dict(zip(uk.tolist(), (mar / np.maximum(tot, 1)).tolist()))
            offs6 = [0, 4000000, -4000000, 2000, -2000, 1, -1]
            nb = np.array([np.mean([frac.get(k + o, 0.0) for o in offs6]) for k in uk])
            fill = (nb[inv] > 0.55) & ~mk_
            armm[zi_[fill]] = True; added += int(fill.sum())
    print("fist pass", side, "merge z", zmerge, "added", added)
print("arm vertices", int(armm.sum()))
if __import__("os").environ.get("RIG_DUMP"):
    np.savez(__import__("os").environ["RIG_DUMP"], V=DVn, C=Cc, A=armm, A0=armm0, pelx=pelx, hip=hip_z)
    if __import__("os").environ.get("RIG_DUMP_ONLY"): sys.exit(0)
if armm.any() and face.sum() > 20:
    askin = skin * 0.97
    for side in (-1, 1):
        a_ = armm & (np.sign(DVn[:, 0] - pelx) == side)
        if not a_.any():
            continue
        a0 = armm0 & (np.sign(DVn[:, 0] - pelx) == side)
        za, zb_ = (DVn[a0, 2].min(), DVn[a0, 2].max()) if a0.any() else (DVn[a_, 2].min(), DVn[a_, 2].max())
        L = zb_ - za
        # muñequera: banda oscura entre el 12 % y el 35 % de la altura del brazo (antebrazo bajo)
        band = (a0 if a0.any() else a_) & (DVn[:, 2] > za + 0.12 * L) & (DVn[:, 2] < za + 0.35 * L)
        dark_band = band & (lum < 0.1)
        keep = np.zeros_like(a_)
        if dark_band.sum() > 0.35 * max(1, band.sum()):
            zz = DVn[dark_band, 2]; zlo, zhi = np.percentile(zz, 15), np.percentile(zz, 85)
            if zhi - zlo < 0.09:
                keep = a_ & (DVn[:, 2] > zlo) & (DVn[:, 2] < zhi)
                Cc[keep, :3] = np.array([0.02, 0.02, 0.022])
                print("wristband side", side, zlo, zhi)
        fix = a_ & ~keep
        Cc[fix, :3] = askin
    shirt = (~armm) & (DVn[:, 2] > hip_z + 0.05) & (DVn[:, 2] < sh_z - 0.02)
    sdark = shirt & (lum < 0.08)
    if sdark.sum() > 50:
        sc_ = np.median(Cc[sdark, :3], 0)
        side_w = shirt & (np.abs(DVn[:, 0] - pelx) > 0.11) & (lum > 0.35) & (np.abs(Nn[:, 0]) > 0.35)
        # costados bajo la axila: la camiseta de tirantes los cubre enteros (ahí la proyección
        # mezclaba piel del brazo y contorno del dibujo)
        side_w |= shirt & (DVn[:, 2] < sh_z - 0.12) & (np.abs(Nn[:, 0]) > 0.45) & (np.abs(DVn[:, 0] - pelx) > 0.08)
        Cc[side_w, :3] = sc_
        print("shirt side fix", int(side_w.sum()))
    ca_.data.foreach_set("color", Cc.ravel())
# máscara para que la proyección del dibujo no vuelva a pintar los brazos
mk = dense.data.color_attributes.new("ArmMask", 'FLOAT_COLOR', 'POINT')
M = np.zeros((len(DVn), 4), dtype=np.float32); M[:, 3] = 1.0; M[armm, :3] = 1.0
mk.data.foreach_set("color", M.ravel())
dense.data.color_attributes.active_color = ca_

# ---- copia ligera con UV
low = dense.copy(); low.data = dense.data.copy(); low.name = "Hero"
bpy.context.scene.collection.objects.link(low)
bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = low; low.select_set(True)
dm = low.modifiers.new("dec", 'DECIMATE'); dm.ratio = min(1.0, FACES / max(1, len(low.data.polygons)))
bpy.ops.object.modifier_apply(modifier="dec")
for p in low.data.polygons:
    p.use_smooth = True
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
bpy.ops.object.mode_set(mode='OBJECT')
for nm_ca in [a.name for a in low.data.color_attributes]:
    low.data.color_attributes.remove(low.data.color_attributes[nm_ca])

# ---- horneado: color por vértice de la densa -> textura de la ligera
img = bpy.data.images.new("hero_tex", 4096, 4096)
mat_d = bpy.data.materials.new("bake_src"); mat_d.use_nodes = True
nt = mat_d.node_tree; nt.nodes.clear()
ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
col_out = ca.outputs[0]
# Frente y espalda: la imagen de referencia proyectada a resolución completa (el color por
# vértice solo tiene la resolución de la malla: ojos y pelo salían borrosos). Pesa según lo
# de frente que mire cada punto; los costados siguen con el color por vértice (con oclusión).
VIEWS = next((a[8:] for a in sys.argv if a.startswith("--views=")), "")
zb = zt = None
if VIEWS:
    DV = np.array([v.co[:] for v in dense.data.vertices]); dmn, dmx = DV.min(0), DV.max(0)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    tc = nt.nodes.new("ShaderNodeTexCoord"); sx = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sx.inputs[0])
    sn = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Normal"], sn.inputs[0])
    def lin(inp, a_, b_):
        m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = 'MULTIPLY_ADD'
        nt.links.new(inp, m1.inputs[0]); m1.inputs[1].default_value = a_; m1.inputs[2].default_value = b_
        return m1.outputs[0]
    for name, sg, ny in (("front", 1, -1), ("back", -1, 1)):
        im = bpy.data.images.load(f"{VIEWS}/{name}_rgba.png")
        W, H = im.size
        A = np.array(im.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1][:, :, 3] > 0.5
        ys, xs = np.nonzero(A); x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
        # u: +X (frente) o -X (espalda) a la derecha de la imagen; v: arriba = z máx
        hmin = dmn[0] if sg > 0 else -dmx[0]; hw = dmx[0] - dmn[0]
        ku = sg * (x1 - x0) / hw / W; bu = (x0 - hmin * (x1 - x0) / hw) / W
        kv = (y1 - y0) / (dmx[2] - dmn[2]) / H; bv = 1.0 - (y0 + dmx[2] * (y1 - y0) / (dmx[2] - dmn[2])) / H
        cmb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(lin(sx.outputs[0], ku, bu), cmb.inputs[0]); nt.links.new(lin(sx.outputs[2], kv, bv), cmb.inputs[1])
        tx_ = nt.nodes.new("ShaderNodeTexImage"); tx_.image = im; tx_.interpolation = 'Cubic'; tx_.extension = 'CLIP'
        nt.links.new(cmb.outputs[0], tx_.inputs[0])
        # peso: normal hacia la cámara (0,45 -> 0,85) * alfa^4
        f = lin(sn.outputs[1], float(ny), 0.0)
        # solo lo que mira de frente: en los lados, la línea de contorno del dibujo se estiraba sobre la mejilla
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs[1].default_value = 0.5; mr.inputs[2].default_value = 0.85
        nt.links.new(f, mr.inputs[0])
        pw = nt.nodes.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = 4.0
        nt.links.new(tx_.outputs["Alpha"], pw.inputs[0])
        wsrc = mr.outputs[0]
        if name == "front":
            # Interior de la cara (ojos, nariz, boca) siempre del dibujo, aunque esté algo girado;
            # el contorno del dibujo (línea negra de la mandíbula) queda fuera y no se estira.
            hz_ = bone_head("Head").z
            Cim = np.array(im.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1]
            sk = (Cim[:, :, 0] > 0.55) & (Cim[:, :, 0] - Cim[:, :, 2] > 0.25) & (Cim[:, :, 1] > Cim[:, :, 2]) & A
            # filas de la cara en el dibujo: desde la primera fila con bastante piel hasta el cuello
            cnt = sk.sum(1)
            ftop = next(y for y in range(y0, y1) if cnt[y] > 30)
            fbot = next((y for y in range(ftop + 20, y1) if cnt[y] < 5), ftop + 150)
            mid = range(ftop + (fbot - ftop) // 4, ftop + 3 * (fbot - ftop) // 4)
            xs_ = [(np.nonzero(sk[y])[0].min(), np.nonzero(sk[y])[0].max()) for y in mid if cnt[y] > 4]
            zt = dmx[2] - (ftop - y0) / (y1 - y0) * (dmx[2] - dmn[2])
            zb = dmx[2] - (fbot - y0) / (y1 - y0) * (dmx[2] - dmn[2])
            print("face rows", ftop, fbot, "z", zb, zt)
            if xs_:
                px0 = np.median([c[0] for c in xs_]); px1 = np.median([c[1] for c in xs_])
                X0 = dmn[0] + (px0 - x0) / (x1 - x0) * hw; X1 = dmn[0] + (px1 - x0) / (x1 - x0) * hw
                cx = (X0 + X1) / 2; hwf = (X1 - X0) / 2
                print("face x", X0, X1)
                d = lin(sx.outputs[0], 1.0 / hwf, -cx / hwf)
                ab = nt.nodes.new("ShaderNodeMath"); ab.operation = 'ABSOLUTE'; nt.links.new(d, ab.inputs[0])
                ix = nt.nodes.new("ShaderNodeMapRange"); ix.inputs[1].default_value = 0.8; ix.inputs[2].default_value = 0.62
                nt.links.new(ab.outputs[0], ix.inputs[0])
                iz = nt.nodes.new("ShaderNodeMapRange"); iz.interpolation_type = 'SMOOTHSTEP'
                iz.inputs[1].default_value = zb + 0.01; iz.inputs[2].default_value = zb + 0.04
                nt.links.new(sx.outputs[2], iz.inputs[0])
                iz2 = nt.nodes.new("ShaderNodeMapRange"); iz2.inputs[1].default_value = zt + 0.03; iz2.inputs[2].default_value = zt
                nt.links.new(sx.outputs[2], iz2.inputs[0])
                inn = nt.nodes.new("ShaderNodeMapRange"); inn.inputs[1].default_value = 0.15; inn.inputs[2].default_value = 0.4
                nt.links.new(f, inn.inputs[0])
                m1 = nt.nodes.new("ShaderNodeMath"); m1.operation = 'MULTIPLY'; nt.links.new(ix.outputs[0], m1.inputs[0]); nt.links.new(iz.outputs[0], m1.inputs[1])
                m2 = nt.nodes.new("ShaderNodeMath"); m2.operation = 'MULTIPLY'; nt.links.new(m1.outputs[0], m2.inputs[0]); nt.links.new(iz2.outputs[0], m2.inputs[1])
                m3 = nt.nodes.new("ShaderNodeMath"); m3.operation = 'MULTIPLY'; nt.links.new(m2.outputs[0], m3.inputs[0]); nt.links.new(inn.outputs[0], m3.inputs[1])
                mxw = nt.nodes.new("ShaderNodeMath"); mxw.operation = 'MAXIMUM'; nt.links.new(mr.outputs[0], mxw.inputs[0]); nt.links.new(m3.outputs[0], mxw.inputs[1])
                wsrc = mxw.outputs[0]
        am = nt.nodes.new("ShaderNodeVertexColor"); am.layer_name = "ArmMask"
        nm_ = nt.nodes.new("ShaderNodeMath"); nm_.operation = 'SUBTRACT'; nm_.inputs[0].default_value = 1.0
        nt.links.new(am.outputs[0], nm_.inputs[1])
        w0 = nt.nodes.new("ShaderNodeMath"); w0.operation = 'MULTIPLY'
        nt.links.new(wsrc, w0.inputs[0]); nt.links.new(nm_.outputs[0], w0.inputs[1])
        wt = nt.nodes.new("ShaderNodeMath"); wt.operation = 'MULTIPLY'
        nt.links.new(w0.outputs[0], wt.inputs[0]); nt.links.new(pw.outputs[0], wt.inputs[1])
        mx_ = nt.nodes.new("ShaderNodeMix"); mx_.data_type = 'RGBA'
        nt.links.new(wt.outputs[0], mx_.inputs[0]); nt.links.new(col_out, mx_.inputs[6]); nt.links.new(tx_.outputs[0], mx_.inputs[7])
        col_out = mx_.outputs[2]
HEAD = next((a[7:] for a in sys.argv if a.startswith("--head=")), "")
if HEAD and VIEWS:
    # Cabeza con las vistas de detalle (frente, perfil y nuca): más resolución y el perfil real de
    # la cara y del pelo. Cada vista se encaja por la coronilla y la barbilla (anchors.json, en
    # píxeles de la vista) y, en horizontal, por el ancho de la cara/orejas o nariz-nuca entre la
    # altura de los ojos y la barbilla.
    import json
    anc = json.load(open(f"{HEAD}/anchors.json"))
    ztop = dmx[2]; zch = zb
    # línea de los ojos en el dibujo de cuerpo entero: filas con blanco de ojo dentro de la cara
    imf = bpy.data.images.load(f"{VIEWS}/front_rgba.png"); Wf, Hf = imf.size
    Cf = np.array(imf.pixels[:], dtype=np.float32).reshape(Hf, Wf, 4)[::-1]
    Af = Cf[:, :, 3] > 0.5; ysf, xsf = np.nonzero(Af); fy0, fy1 = ysf.min(), ysf.max()
    wh = (Cf[:, :, :3].min(2) > 0.8) & Af
    rows = [y for y in range(int(fy0 + (fy1 - fy0) * 0.08), int(fy0 + (fy1 - fy0) * 0.25)) if wh[y].sum() >= 2]
    ey = np.median(rows) if rows else fy0 + 0.14 * (fy1 - fy0)
    zey = dmx[2] - (ey - fy0) / (fy1 - fy0) * (dmx[2] - dmn[2])
    print("eye row", ey, "z", zey, "chin z", zch)
    band = (DV[:, 2] > zch) & (DV[:, 2] < zey)
    mx0, mx1 = DV[band, 0].min(), DV[band, 0].max()
    my0, my1 = DV[band, 1].min(), DV[band, 1].max()
    def rgba(name):
        im = bpy.data.images.load(f"{HEAD}/{name}_rgba.png"); W, H = im.size
        return im, W, H, np.array(im.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1][:, :, 3] > 0.5
    def proj(name, top, k, haxis, h0, h1, p0, p1):
        # v (píxel) = top + (ztop - z) * k ; u (píxel) lineal en el eje haxis: h0 -> p0, h1 -> p1
        # (top: píxel que corresponde a ztop, aunque caiga fuera de la vista)
        im, W, H, _ = rgba(name)
        ku = (p1 - p0) / (h1 - h0) / W; bu = (p0 - h0 * (p1 - p0) / (h1 - h0)) / W
        kv = k / H; bv = 1.0 - (top + ztop * k) / H
        cmb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(lin(sx.outputs[haxis], ku, bu), cmb.inputs[0]); nt.links.new(lin(sx.outputs[2], kv, bv), cmb.inputs[1])
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; t.interpolation = 'Cubic'; t.extension = 'CLIP'
        nt.links.new(cmb.outputs[0], t.inputs[0])
        return t
    def rows_extent(name, r0, r1):
        _, W, H, A = rgba(name)
        xs = [np.nonzero(A[y])[0] for y in range(int(r0), int(r1)) if A[y].any()]
        return np.median([x.min() for x in xs]), np.median([x.max() for x in xs])
    # encaje vertical por los ojos y la barbilla (las vistas de detalle tienen otra proporción de pelo)
    kf = (anc["front"]["chin"] - anc["front"]["eye"]) / (zey - zch)
    ks = (anc["side"]["chin"] - anc["side"]["eye"]) / (zey - zch)
    topf = anc["front"]["eye"] - (ztop - zey) * kf
    tops = anc["side"]["eye"] - (ztop - zey) * ks
    rf = (anc["front"]["eye"], anc["front"]["chin"])
    rs = (anc["side"]["eye"], anc["side"]["chin"])
    fx0, fx1 = rows_extent("front", *rf)
    sx0, sx1 = rows_extent("side", *rs)          # perfil mirando a la derecha: nuca -> nariz
    bx0, bx1 = rows_extent("back", *rs)
    print("head front", fx0, fx1, "side", sx0, sx1, "back", bx0, bx1)
    tf = proj("front", topf, kf, 0, mx0, mx1, fx0, fx1)
    ts = proj("side", tops, ks, 1, my1, my0, sx0, sx1)
    tb = proj("back", tops, ks, 0, mx1, mx0, bx0, bx1)
    def mul(a_, b_):
        m = nt.nodes.new("ShaderNodeMath"); m.operation = 'MULTIPLY'; nt.links.new(a_, m.inputs[0]); nt.links.new(b_, m.inputs[1]); return m.outputs[0]
    def addf(a_, b_):
        m = nt.nodes.new("ShaderNodeMath"); m.operation = 'ADD'; nt.links.new(a_, m.inputs[0]); nt.links.new(b_, m.inputs[1]); return m.outputs[0]
    def powc(a_, e, sgn=1.0, absolute=False):
        x = lin(a_, sgn, 0.0)
        if absolute:
            ab_ = nt.nodes.new("ShaderNodeMath"); ab_.operation = 'ABSOLUTE'; nt.links.new(x, ab_.inputs[0]); x = ab_.outputs[0]
        mxn = nt.nodes.new("ShaderNodeMath"); mxn.operation = 'MAXIMUM'; nt.links.new(x, mxn.inputs[0]); mxn.inputs[1].default_value = 0.0
        pw_ = nt.nodes.new("ShaderNodeMath"); pw_.operation = 'POWER'; nt.links.new(mxn.outputs[0], pw_.inputs[0]); pw_.inputs[1].default_value = e
        return pw_.outputs[0]
    def a4(t):
        pw_ = nt.nodes.new("ShaderNodeMath"); pw_.operation = 'POWER'; nt.links.new(t.outputs["Alpha"], pw_.inputs[0]); pw_.inputs[1].default_value = 4.0
        return pw_.outputs[0]
    wf = mul(powc(sn.outputs[1], 3.0, -1.0), a4(tf))
    ws = mul(powc(sn.outputs[0], 3.0, 1.0, True), a4(ts))
    wb = mul(powc(sn.outputs[1], 3.0, 1.0), a4(tb))
    wsum = addf(addf(wf, ws), wb)
    def vscale(c, w):
        v = nt.nodes.new("ShaderNodeVectorMath"); v.operation = 'SCALE'; nt.links.new(c, v.inputs[0]); nt.links.new(w, v.inputs["Scale"]); return v.outputs[0]
    def vadd(a_, b_):
        v = nt.nodes.new("ShaderNodeVectorMath"); v.operation = 'ADD'; nt.links.new(a_, v.inputs[0]); nt.links.new(b_, v.inputs[1]); return v.outputs[0]
    acc = vadd(vadd(vscale(tf.outputs[0], wf), vscale(ts.outputs[0], ws)), vscale(tb.outputs[0], wb))
    inv = nt.nodes.new("ShaderNodeMath"); inv.operation = 'DIVIDE'; inv.inputs[0].default_value = 1.0
    mxs = nt.nodes.new("ShaderNodeMath"); mxs.operation = 'MAXIMUM'; nt.links.new(wsum, mxs.inputs[0]); mxs.inputs[1].default_value = 1e-4
    nt.links.new(mxs.outputs[0], inv.inputs[1])
    hc = vscale(acc, inv.outputs[0])
    # cuánto manda la cabeza: por altura (desde el cuello) y por lo bien cubierto que esté el punto
    hz_m = nt.nodes.new("ShaderNodeMapRange"); hz_m.inputs[1].default_value = zch - 0.01; hz_m.inputs[2].default_value = zch + 0.02
    nt.links.new(sx.outputs[2], hz_m.inputs[0])
    cov = nt.nodes.new("ShaderNodeMapRange"); cov.inputs[1].default_value = 0.0; cov.inputs[2].default_value = 0.25
    nt.links.new(wsum, cov.inputs[0])
    hm = mul(hz_m.outputs[0], cov.outputs[0])
    mxh = nt.nodes.new("ShaderNodeMix"); mxh.data_type = 'RGBA'
    nt.links.new(hm, mxh.inputs[0]); nt.links.new(col_out, mxh.inputs[6]); nt.links.new(hc, mxh.inputs[7])
    col_out = mxh.outputs[2]
nt.links.new(col_out, em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
dense.data.materials.clear(); dense.data.materials.append(mat_d)
mat = bpy.data.materials.new("hero_skin_suit"); mat.use_nodes = True
nt2 = mat.node_tree; bsdf = nt2.nodes["Principled BSDF"]
tx = nt2.nodes.new("ShaderNodeTexImage"); tx.image = img
nt2.links.new(tx.outputs[0], bsdf.inputs["Base Color"]); bsdf.inputs["Roughness"].default_value = 0.75
nt2.nodes.active = tx
low.data.materials.clear(); low.data.materials.append(mat)
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1
sc.render.bake.use_selected_to_active = True
sc.render.bake.cage_extrusion = 0.02; sc.render.bake.max_ray_distance = 0.05
sc.render.bake.margin = 8
bpy.ops.object.select_all(action='DESELECT')
dense.select_set(True); low.select_set(True); bpy.context.view_layer.objects.active = low
bpy.ops.object.bake(type='EMIT')
# Pelo: en el juego, con sombreado cartoon, el castaño oscuro de la referencia se veía negro.
# Aclara los tonos marrones oscuros (no toca la ropa negra, que es gris neutro).
P = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
r, g, bl = P[:, 0], P[:, 1], P[:, 2]
mxc = np.maximum(np.maximum(r, g), bl); mnc = np.minimum(np.minimum(r, g), bl)
sat = (mxc - mnc) / np.maximum(mxc, 1e-4)
hair = (r > g) & (g >= bl * 0.9) & (sat > 0.3) & (mxc < 0.22) & (mxc > 0.03)
P[hair, :3] = np.minimum(P[hair, :3] * 1.4, 1.0)
img.pixels.foreach_set(P.ravel())
print("hair texels", int(hair.sum()))
img.filepath_raw = TEX; img.file_format = 'PNG'; img.save()
print("BAKED", TEX)
bpy.data.objects.remove(dense)

# ---- brazos del esqueleto a la altura de los de la malla
LV = np.array([v.co[:] for v in low.data.vertices])
store = {}
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
for eb in arm.data.edit_bones:
    store[eb.name] = (eb.head.copy(), eb.tail.copy(), eb.roll)
bpy.ops.object.mode_set(mode='OBJECT')

def arm_dir(side):
    sh = bone_head("upperarm_" + side)
    sg = 1 if sh.x > 0 else -1
    # puntos del brazo: más fuera que el hombro y entre la cadera y el hombro
    m = (LV[:, 0] * sg > abs(sh.x) + 0.06) & (LV[:, 2] < sh.z - 0.05) & (LV[:, 2] > sh.z - 0.75)
    P = LV[m]
    c = P.mean(0)
    d = Vector(c) - sh
    return d.normalized(), len(P)

rots = {}
bpy.ops.object.mode_set(mode='POSE')
for side in ("l", "r"):
    target, n = arm_dir(side)
    pb = arm.pose.bones["upperarm_" + side]
    b = arm.data.bones["upperarm_" + side]
    cur = (b.tail_local - b.head_local).normalized()
    q_world = cur.rotation_difference(target)
    # al espacio local del hueso
    R = b.matrix_local.to_3x3()
    q_local = (R.inverted() @ q_world.to_matrix() @ R).to_quaternion()
    pb.rotation_mode = 'QUATERNION'; pb.rotation_quaternion = q_local
    rots[side] = q_local
    print("arm", side, "points", n, "angle", math.degrees(cur.angle(target)))
bpy.context.view_layer.update()
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode='OBJECT')

# ---- pesos automáticos en la pose de los brazos caídos
bpy.ops.object.select_all(action='DESELECT')
low.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
print("groups", len(low.vertex_groups))

# ---- La mano de la malla generada quedó pegada al muslo: esos vértices tenían peso de brazo Y
# de pierna, y al mover el brazo la piel se estiraba como una barra de la mano a la cadera.
# Cada vértice va entero con el brazo o con el cuerpo (el mayor) y se quitan las caras que unen
# un vértice del brazo con uno de la pierna/cadera.
import bmesh
gname = {g.index: g.name for g in low.vertex_groups}
def chain(n):
    if any(k in n for k in ("upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")):
        return "arm_l" if n.endswith("_l") else "arm_r"
    if any(k in n for k in ("thigh", "calf", "pelvis", "spine_01")):
        return "leg"
    return "other"
# ---- Dorsales: los pesos automáticos daban peso de brazo a la espalda y al pecho, por dentro de
# la línea del hombro. Al levantar los brazos la espalda se estiraba hacia los lados (dorsales
# enormes y la P de la camiseta deformada). Dentro del hombro el peso del brazo se desvanece y
# pasa a la columna.
sh_x = (abs(bone_head("upperarm_l").x) + abs(bone_head("upperarm_r").x)) * 0.5
spine_g = low.vertex_groups.get("spine_03") or low.vertex_groups.new(name="spine_03")
mw = low.matrix_world
lat_fixed = 0
for v in low.data.vertices:
    p = mw @ v.co
    if p.z > sh_z + 0.06 or p.z < sh_z - 0.5:
        continue
    ax = abs(p.x)
    f = min(1.0, max(0.0, (ax - (sh_x - 0.09)) / 0.1))   # 0 dentro del torso, 1 en el hombro
    f = f * f * (3 - 2 * f)
    if f >= 0.999:
        continue
    moved = 0.0
    for ge in list(v.groups):
        n = gname[ge.group]
        if chain(n).startswith("arm") and ("upperarm" in n or "lowerarm" in n):
            nw = ge.weight * f
            moved += ge.weight - nw
            low.vertex_groups[ge.group].add([v.index], nw, 'REPLACE')
    if moved > 0.01:
        spine_g.add([v.index], moved, 'ADD')
        lat_fixed += 1
print("lat weights moved to spine", lat_fixed)

# ---- Brazos y hombros más finos: la malla generada exageraba deltoides y tríceps. Cada vértice
# del brazo se acerca al eje del hueso (brazo 0.82, antebrazo 0.9), en proporción a su peso de brazo.
def _seg_closest(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return a + ab * t, t
mwi = mw.inverted()
slim = 0
for side in ("l", "r"):
    sa = bone_head("upperarm_" + side); el = bone_head("lowerarm_" + side); ha = bone_head("hand_" + side)
    for v in low.data.vertices:
        wu = wl = 0.0
        for ge in v.groups:
            n = gname[ge.group]
            if n == "upperarm_" + side: wu += ge.weight
            elif n == "lowerarm_" + side: wl += ge.weight
        w = min(1.0, wu + wl)
        if w < 0.05:
            continue
        p = mw @ v.co
        c1, t1 = _seg_closest(p, sa, el); c2, t2 = _seg_closest(p, el, ha)
        if (p - c1).length <= (p - c2).length:
            c, k = c1, 0.82
        else:
            c, k = c2, 0.90
        f = 1.0 - (1.0 - k) * w
        v.co = mwi @ (c + (p - c) * f)
        slim += 1
print("arm verts slimmed", slim)
vert_chain = {}
fixed = 0
for v in low.data.vertices:
    acc = {}
    for ge in v.groups:
        c = chain(gname[ge.group]); acc[c] = acc.get(c, 0.0) + ge.weight
    arm_w = max(acc.get("arm_l", 0.0), acc.get("arm_r", 0.0))
    leg_w = acc.get("leg", 0.0)
    armc = "arm_l" if acc.get("arm_l", 0.0) >= acc.get("arm_r", 0.0) else "arm_r"
    if arm_w > 0.15 and leg_w > 0.15:
        # Los vértices del puente son tela del pantalón pegada a la mano: van con la pierna salvo
        # que sean claramente de la mano. Si iban con la mano quedaban jirones negros colgando.
        keep = armc if arm_w >= 0.8 else "leg"
        for ge in list(v.groups):
            c = chain(gname[ge.group])
            if (keep == "leg" and c.startswith("arm")) or (keep.startswith("arm") and c == "leg"):
                low.vertex_groups[ge.group].remove([v.index])
        fixed += 1
        vert_chain[v.index] = keep
    else:
        vert_chain[v.index] = armc if arm_w > 0.5 else ("leg" if leg_w > 0.5 else "other")
bm = bmesh.new(); bm.from_mesh(low.data)
bad = [f for f in bm.faces if any(vert_chain[v.index].startswith("arm") for v in f.verts) and any(vert_chain[v.index] == "leg" for v in f.verts)]
bmesh.ops.delete(bm, geom=bad, context='FACES_ONLY')
# Trozos sueltos que quedan tras cortar el puente (jirones): se borran las islas pequeñas.
bm.verts.ensure_lookup_table()
seen = set(); small = []
for v0 in bm.verts:
    if v0.index in seen:
        continue
    comp = []; stack = [v0]; seen.add(v0.index)
    while stack:
        v = stack.pop(); comp.append(v)
        for e in v.link_edges:
            o = e.other_vert(v)
            if o.index not in seen:
                seen.add(o.index); stack.append(o)
    if len(comp) < 400:
        small.extend(comp)
bmesh.ops.delete(bm, geom=small, context='VERTS')
bm.to_mesh(low.data); bm.free()
print("arm/leg weights split", fixed, "bridge faces removed", len(bad), "loose verts removed", len(small))

# La malla se queda con los brazos caídos y el esqueleto con esa pose como reposo: el juego
# calibra cada hueso con su dirección de reposo, así que no hace falta la pose T (forzarla
# estiraba la piel del costado, pegada al brazo).
low.parent = arm; low.matrix_parent_inverse = arm.matrix_world.inverted()

for o in list(bpy.data.objects):
    if o.type == 'MESH' and o is not low:
        bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animations=False, export_skins=True, export_apply=False, export_image_format='JPEG', export_jpeg_quality=92)
print("EXPORTED", OUT)
if "--render" in sys.argv:
    sys.path.insert(0, __import__("os").path.dirname(__import__("os").path.abspath(__file__)) + "/../hero")
    from render_util import setup_render
    setup_render(OUT[:-4], target=(0, 0, 0.92), dist=3.6, views=((0, 'front'), (35, 'tq'), (90, 'side'), (180, 'back')), res=(500, 700), lens=45)
