"""Lo que comparten las escenas de muestra: modelos escaneados, vegetación, luz horneada y exportación."""
import bpy, sys, os, math, json, time, numpy as np, bmesh
from mathutils import Vector, Matrix, noise
import geo as G
from geo import R, hexa
poly = G.poly; t0 = time.time(); MOD = ''
def anillo(cx, cy, z, r0, r1, h, n, k=(0, .4, None, .2), mat='trim'):
    for i in range(n): a0, a1 = i / n * math.tau, (i + .97) / n * math.tau; f = lambda r, a, zz: (cx + r * math.cos(a), cy + r * math.sin(a), zz); hexa([f(r0, a0, z), f(r1, a0, z), f(r1, a1, z), f(r0, a1, z), f(r0, a0, z + h), f(r1, a0, z + h), f(r1, a1, z + h), f(r0, a1, z + h)], .025, mat, k, .008)
def model(name, pat, ratio, places, tag, tint=0, smooth=True, cut=None):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{MOD}/{name}/{name}.gltf'); new = [o for o in bpy.data.objects if o not in before]; ms = [o for o in new if o.type == 'MESH' and pat in o.name]
    bpy.ops.object.select_all(action='DESELECT')
    for o in ms: o.select_set(True)
    bpy.context.view_layer.objects.active = ms[0]
    if len(ms) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if cut is not None:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index not in cut], context='FACES'); bm.to_mesh(o.data); bm.free()
    if ratio < 1: m = o.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    else: me = o.data
    me.calc_loop_triangles(); n = len(me.loop_triangles); lt = np.empty(n * 3, 'i'); me.loop_triangles.foreach_get('loops', lt); lv = np.empty(len(me.loops), 'i'); me.loops.foreach_get('vertex_index', lv); co = np.empty(len(me.vertices) * 3, 'f'); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); uv = np.empty(len(me.loops) * 2, 'f'); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); nr = np.empty(len(me.loops) * 3, 'f'); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3)
    key = np.concatenate([co[lv].round(4), uv.round(4), nr.round(1)], 1); _, fi, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); T = inv[lt].reshape(-1, 3); P0, N0, U0 = co[lv][fi], nr[fi], uv[fi]; U0 = np.stack([U0[:, 0], 1 - U0[:, 1]], 1)
    for (x, y, z, s, a, *e) in places:
        sc = np.array(s if hasattr(s, '__len__') else (s, s, s), 'f'); M3 = np.array(Matrix.Rotation(a, 3, 'Z') @ (Matrix.Rotation(e[0], 3, 'X') if e else Matrix.Identity(3))); P = (P0 * sc) @ M3.T + np.array([x, y, z]); G.casco(P) if tag in ('m_boulder', 'm_vase') else None; N = (N0 / sc); N /= np.linalg.norm(N, axis=1)[:, None]; G.add(tag, P, N @ M3.T, U0, T, [(0, .1, R.random(), 0)] * len(P))
    for q in [q for q in bpy.data.objects if q not in before]: bpy.data.objects.remove(q)
    print(tag, n, 'x', len(places), flush=True)
# ---------- cartas de vegetación: P, N, UV, sombra propia y balanceo
VEG = dict(P=[], N=[], UV=[], T=[], K=[]); vn = 0
def card(c, x, y, cell, nfun, k, sway=(0, 1)):
    global vn
    c, x, y = (np.array(v, float) for v in (c, x, y)); u0, v0 = cell % 4 / 4, cell // 4 / 4; e = .004
    for i, (a, b) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))): p = c + x * a / 2 + y * b / 2; VEG['P'].append(p); VEG['N'].append(nfun(p)); VEG['UV'].append((u0 + (a + 1) / 2 * (.25 - 2 * e) + e, v0 + (1 - b) / 2 * (.25 - 2 * e) + e)); VEG['K'].append((*k(p), sway[0] if b < 0 else sway[1]))
    VEG['T'] += [(vn, vn + 1, vn + 2), (vn, vn + 2, vn + 3)]; vn += 4
rv = lambda: Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized()
unit = lambda v: v / (np.linalg.norm(v) + 1e-9)
mid = None
def arboles(TREE, ratio=.09, cerca=lambda x, y: abs(x) < 16 and y < 6):
    global mid
    model('island_tree_01', '', ratio, [(x, y, z - .16 * s, s, a) for x, y, z, s, a in TREE], 'm_trunk', cut=(0,))
    # centros de copa del árbol real
    bpy.ops.import_scene.gltf(filepath=f'{MOD}/island_tree_01/island_tree_01.gltf'); o = next(o for o in bpy.data.objects if o.type == 'MESH' and 'island' in o.name); mi = np.empty(len(o.data.polygons), 'i'); o.data.polygons.foreach_get('material_index', mi); ce = np.empty(len(mi) * 3, 'f'); o.data.polygons.foreach_get('center', ce); ce = ce.reshape(-1, 3)[mi == 1]; ce = ce[np.random.default_rng(3).choice(len(ce), 9000, False)]; bpy.data.objects.remove(o)
    cen = [ce[0]]; dd = np.linalg.norm(ce - ce[0], axis=1)
    for _ in range(210): i = dd.argmax(); cen.append(ce[i]); dd = np.minimum(dd, np.linalg.norm(ce - ce[i], axis=1))
    cen = np.array(cen); mid = np.array([*cen[:, :2].mean(0), 3.0])
    for x, y, z, s, a in TREE:
        G.cono(x, y, z - .3, z + 1.7 * s, .3 * s, .2 * s, 8); M3 = np.array(Matrix.Rotation(a, 3, 'Z')); base = np.array([x, y, z]); m = M3 @ mid * s + base; tv = R.random()
        for c in cen:
            c = M3 @ c * s + base
            for _ in range(4 if cerca(x, y) else 2):
                d = np.array(rv()); d[2] *= .6; ux = unit(np.cross(d, rv())); uy = unit(np.cross(d, ux)); uy = uy if uy[2] > 0 else -uy; w = R.uniform(.5, .85) * s
                nf = lambda p: unit((p - m) * np.array([1, 1, 1.15]) + np.array([0, 0, .35 * s])); card(c + d * .12, ux * w, uy * w, R.choice((0, 1, 2, 2, 3)), nf, lambda p: (min(1, .28 + .72 * (np.linalg.norm((p - m) / np.array([1, 1, .85])) / (2.5 * s)) ** 1.4) * (.8 + .2 * max(-1, min(1, (p[2] - m[2]) / (1.6 * s)))), tv), (.6, 1))
up = lambda p: np.array([0, 0, 1.])
def planta(x, y, z, h, cell, n=3, w=None, tone=None, lean=.12):
    tv = R.random() if tone is None else tone; a = R.random() * 3
    for i in range(n): b = a + i * math.pi / n; d = np.array([math.cos(b), math.sin(b), 0]); card((x + R.uniform(-.03, .03), y, z + h * .49), d * (w or h), np.array([R.uniform(-lean, lean), R.uniform(-lean, lean), 1]) * h, cell, lambda p: unit(np.array([(p[0] - x) * .6, (p[1] - y) * .6, .8 * h])), lambda p: (.45 + .55 * min(1, max(0, (p[2] - z) / h)), tv), (0, 1))
def mata(x, y, z, h, cells=(4, 5, 6), n=5):
    for _ in range(n): planta(x + R.gauss(0, h * .22), y + R.gauss(0, h * .22), z - .05, h * R.uniform(.7, 1.1), R.choice(cells), 3)
inside = lambda x, y: any(abs((x - c[0]) * math.cos(c[6]) + (y - c[1]) * math.sin(c[6])) < c[3] / 2 - .02 and abs(-(x - c[0]) * math.sin(c[6]) + (y - c[1]) * math.cos(c[6])) < c[4] / 2 - .02 and c[2] + c[5] / 2 > .05 for c in G.COL) or any(math.hypot(x - c[0], y - c[1]) < c[2] for c in G.CIR)
def hiedra(o, du, dv, n, pts, s=.42):
    """Hiedra: crece desde varios puntos y se aclara hacia los bordes."""
    o, du, dv, n = (np.array(v, float) for v in (o, du, dv, n))
    for u, v, r, q in pts:
        for _ in range(q):
            a, t = R.random() * math.tau, R.random() ** .6 * r; uu, vv = u + math.cos(a) * t, v + math.sin(a) * t * 1.35
            if vv < .02: continue
            p = o + du * uu + dv * vv + n * R.uniform(.05, .16); b = R.uniform(-.9, .9) + math.pi; w = s * R.uniform(.7, 1.3); x = du * math.cos(b) + dv * math.sin(b); y = -du * math.sin(b) + dv * math.cos(b); y = y + n * .25; tv = R.random()
            card(p, x * w, y * w, R.choice((12, 13)), lambda p: unit(n + np.array([0, 0, .5]) + np.array(rv()) * .25), lambda p: (R.uniform(.55, 1), tv), (.3, .5))
def hornear(SKY, OUT, SMP, TREE, WAT, extra={}, SUN_AZ=math.radians(222)):
    # ---------- a mallas de Blender para hornear la luz
    objs = {}; cat = {}
    for k, m in G.M.items():
        c = {q: np.concatenate(m[q]) for q in ('P', 'N', 'UV', 'T', 'K')}; cat[k] = c; me = bpy.data.meshes.new(k); me.vertices.add(len(c['P'])); me.vertices.foreach_set('co', c['P'].ravel()); n = len(c['T']); me.loops.add(n * 3); me.loops.foreach_set('vertex_index', c['T'].ravel()); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(n) * 3); me.polygons.foreach_set('use_smooth', np.ones(n, bool)); me.update(calc_edges=True); me.normals_split_custom_set_from_vertices(c['N'].tolist()); o = bpy.data.objects.new(k, me); bpy.context.collection.objects.link(o); objs[k] = o; me.color_attributes.new('luz', 'FLOAT_COLOR', 'POINT')
    # vegetación: solo tapa luz (elipsoides en las copas)
    for x, y, z, s, a in TREE:
        M3 = np.array(Matrix.Rotation(a, 3, 'Z')); m = M3 @ mid * s + np.array([x, y, z]); bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=m, scale=(1.7 * s, 1.7 * s, 1.1 * s)); bpy.context.object.name = 'copa'
    ALB = dict(wall=(.62, .5, .36), rubble=(.45, .34, .23), trim=(.66, .54, .4), floor=(.58, .47, .35), ground=(.4, .3, .18), roof=(.5, .2, .1), wood=(.25, .16, .1), blue=(.08, .2, .35), cloth=(.05, .2, .5), dark=(.02, .02, .02), iron=(.05, .05, .05), under=(.2, .1, .06), m_cliff=(.45, .22, .13))
    for k, o in list(objs.items()) + [('copa', o) for o in bpy.data.objects if o.name.startswith('copa')]:
        m = bpy.data.materials.new(k); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*ALB.get(k.split('#')[0], (.12, .16, .06) if k == 'copa' else (.35, .25, .17)), 1); b.inputs['Roughness'].default_value = 1; b.inputs['Specular IOR Level'].default_value = 0; o.data.materials.append(m)
    S = bpy.context.scene; S.render.engine = 'CYCLES'; S.cycles.samples = SMP; S.cycles.max_bounces = 4; S.cycles.diffuse_bounces = 3; S.cycles.device = 'CPU'
    wd = bpy.data.worlds.new('w'); S.world = wd; wd.use_nodes = True; nt = wd.node_tree; bg = nt.nodes['Background']; env = nt.nodes.new('ShaderNodeTexEnvironment'); env.image = bpy.data.images.load(SKY); w, h = env.image.size; px = np.empty(w * h * 4, 'f'); env.image.pixels.foreach_get(px); px = px.reshape(h, w, 4); lum = px[..., :3].mean(2); iy, ix = np.unravel_index(lum.argmax(), lum.shape); el = ((iy + .5) / h - .5) * math.pi; az = math.pi - (ix + .5) / w * math.tau   # az: ángulo desde +x en Blender (centro = -y)
    az = -((ix + .5) / w - .5) * math.tau; px[..., :3] = np.minimum(px[..., :3], 3.0); im = bpy.data.images.new('cielo', w, h, float_buffer=True, alpha=False); im.pixels.foreach_set(px.ravel()); env.image = im
    mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value[2] = math.pi + az - SUN_AZ; tc = nt.nodes.new('ShaderNodeTexCoord'); nt.links.new(tc.outputs['Generated'], mp.inputs[0]); nt.links.new(mp.outputs[0], env.inputs[0]); nt.links.new(env.outputs[0], bg.inputs[0])
    sd = Vector((math.cos(SUN_AZ) * math.cos(el), math.sin(SUN_AZ) * math.cos(el), math.sin(el))); sl = bpy.data.lights.new('sol', 'SUN'); sl.energy = 4.2; sl.color = (1, .86, .68); sl.angle = .01; so = bpy.data.objects.new('sol', sl); bpy.context.collection.objects.link(so); so.rotation_euler = sd.to_track_quat('Z', 'Y').to_euler()
    S.render.bake.target = 'VERTEX_COLORS'; S.render.bake.use_pass_color = False; bake = {k: np.zeros((len(o.data.vertices), 4), 'f') for k, o in objs.items()}
    # sondas: un triangulito por vértice, despegado de la cara y metido hacia dentro, para que lo tapado por otra piedra no ennegrezca la cara entera
    PP, NN = [], []
    for k, c in cat.items():
        P, N, T = c['P'], c['N'], c['T']; ce = P[T].mean(1); ac = np.zeros_like(P); nc = np.zeros(len(P)); np.add.at(ac, T.ravel(), np.repeat(ce, 3, 0)); np.add.at(nc, T.ravel(), 1); d = ac / np.maximum(nc, 1)[:, None] - P; l = np.linalg.norm(d, axis=1) + 1e-6
        PP.append(P + N * .02 + d * (np.minimum(l * .45, .16) / l)[:, None]); NN.append(N)
    PP, NN = np.concatenate(PP), np.concatenate(NN); t1 = np.cross(NN, np.where(np.abs(NN[:, 2:]) < .9, [[0, 0, 1.]], [[1., 0, 0]])); t1 /= np.linalg.norm(t1, axis=1)[:, None] + 1e-9; t2 = np.cross(NN, t1); r = .004; n = len(PP)
    co = np.stack([PP + t1 * r, PP - t1 * r * .5 + t2 * r * .87, PP - t1 * r * .5 - t2 * r * .87], 1).reshape(-1, 3); me = bpy.data.meshes.new('sonda'); me.vertices.add(n * 3); me.vertices.foreach_set('co', co.astype('f').ravel()); me.loops.add(n * 3); me.loops.foreach_set('vertex_index', np.arange(n * 3, dtype='i')); me.polygons.add(n); me.polygons.foreach_set('loop_start', np.arange(n) * 3); me.update(calc_edges=True); me.color_attributes.new('luz', 'FLOAT_COLOR', 'POINT')
    so_ = bpy.data.objects.new('sonda', me); bpy.context.collection.objects.link(so_); so_.data.materials.append(bpy.data.materials['trim'])
    for q in ('visible_diffuse', 'visible_glossy', 'visible_shadow', 'visible_transmission', 'visible_camera'): setattr(so_, q, False)
    bpy.ops.object.select_all(action='DESELECT'); so_.select_set(True); bpy.context.view_layer.objects.active = so_; S.cycles.samples = max(2, SMP // 3)
    for paso, sky_on in (('cielo', 1), ('rebote', 0)):
        bg.inputs[1].default_value = 1.0 * sky_on; so.hide_render = bool(sky_on); S.render.bake.use_pass_direct = bool(sky_on); S.render.bake.use_pass_indirect = True; bpy.ops.object.bake(type='DIFFUSE')
        a = np.empty(n * 12, 'f'); me.color_attributes['luz'].data.foreach_get('color', a); a = a.reshape(n, 3, 4).mean(1); i0 = 0
        for k in cat: m = len(cat[k]['P']); bake[k] += a[i0:i0 + m]; i0 += m
        print('luz', paso, round(time.time() - t0, 1), flush=True)
    for k, c in cat.items():   # lo que aún queda enterrado toma luz de sus vecinos de cara
        T = c['T']
        for _ in range(3):
            B = bake[k]; mx = np.zeros_like(B)
            for i in range(3):
                for j in (1, 2): np.maximum.at(mx, T[:, i], B[T[:, (i + j) % 3]])
            lo = B[:, :3].mean(1) < .3 * mx[:, :3].mean(1); B[lo] = mx[lo] * .5
    for k in cat:   # el interior de las piedras no recibe luz hasta que se rompen: se le da la de la calle
        if '#' in k: bake[k][:, :3] = np.maximum(bake[k][:, :3], (.115, .115, .125) if k.split('#')[0] in ('core', 'rubble', 'ground') else (.05, .05, .055))
        if k.startswith('core#20'): bake[k][:, :3] = (.34, .33, .31)   # juntas de tambor: al caer quedan al aire libre
    # ---------- exportar (ejes de Godot: x, z, -y)
    os.makedirs(OUT, exist_ok=True); blob = open(OUT + '/plaza.bin', 'wb'); man = dict(mats=[], col=[[round(float(v), 4) for v in c] for c in G.COL], macizos=[[[round(x, 3), round(z, 3), round(-y, 3)] for x, y, z in m] for m in G.MAC], sun=[sd.x, sd.z, -sd.y], sky_az=az, sun_az=SUN_AZ, sun_el=el, water=WAT, **extra)
    sw = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1).astype('<f4')
    def dump(name, P, N, UV, T, C, K):
        q = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype('u1'); e = dict(name=name, nv=len(P), nt=len(T))
        for key, d in (('P', sw(P)), ('N', sw(N)), ('UV', UV.astype('<f4')), ('T', T[:, ::-1].astype('<i4')), ('C', q(C)), ('K', q(K))): e[key] = [blob.tell(), d.nbytes]; blob.write(d.tobytes())
        man['mats'].append(e)
    for k, c in cat.items(): dump(k, c['P'], c['N'], c['UV'], c['T'], np.sqrt(np.clip(bake[k], 0, 4) / 4), c['K'])
    V = {k: np.array(v) for k, v in VEG.items()}; K = V['K']; dump('veg', V['P'], V['N'], V['UV'], V['T'], np.stack([K[:, 0]] * 3 + [K[:, 0] * 0 + 1], 1), np.stack([K[:, 2], K[:, 0], K[:, 1], K[:, 0] * 0], 1))
    blob.close(); json.dump(man, open(OUT + '/plaza.json', 'w')); print('TOTAL triángulos', sum(m['nt'] for m in man['mats']), {m['name']: m['nt'] for m in man['mats']}, 'sol', [round(v, 2) for v in man['sun']], round(time.time() - t0, 1))
