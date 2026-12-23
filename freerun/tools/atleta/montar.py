## PROJECT FREERUN · atleta premium, paso 3: montaje, horneado, pesos, huesos de tela y exportación.
##   blender -b --python tools/atleta/montar.py -- <trabajo> <salida.glb> [sinhorno]
## Lee cuerpo + camiseta.blend + pantalon.blend; añade bolsillos, cuello, zapatillas, pelo, muñequeras y pendientes.
import bpy, bmesh, sys, os, math, random, time, numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
A = sys.argv[sys.argv.index("--") + 1:]; W, SAL = A[:2]; HORNO = "sinhorno" not in A; t0 = time.time()
bpy.ops.wm.open_mainfile(filepath=W + "/camiseta.blend"); O = bpy.data.objects; COL = bpy.context.collection
with bpy.data.libraries.load(W + "/pantalon.blend") as (a, b): b.objects = ["pantalon", "pantalon_lo"]
for o in b.objects: COL.objects.link(o)
body, rig = O["Human"], O["Human.rig"]; MW = rig.matrix_world
rig.data.bones["head"].name = "Head"      # nombre que usan las animaciones del juego
for o in O:
    if o.type == "MESH" and "head" in o.vertex_groups: o.vertex_groups["head"].name = "Head"
def hd(n): return MW @ rig.data.bones[n].head_local
def tl(n): return MW @ rig.data.bones[n].tail_local
def st(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def act(o, *mas):
    bpy.ops.object.select_all(action="DESELECT")
    for x in (o, *mas): x.hide_viewport = False; x.hide_set(False); x.select_set(True)
    bpy.context.view_layer.objects.active = o
def mat(n):
    m = bpy.data.materials.get("fr_" + n) or bpy.data.materials.new("fr_" + n); m.use_nodes = True; return m
def malla(nombre, V, F, UV, material, suave=True):
    me = bpy.data.meshes.new(nombre); me.from_pydata([tuple(v) for v in V], [], F); u = me.uv_layers.new(name="UVMap")
    for l in me.loops: u.data[l.index].uv = UV[l.vertex_index]
    me.polygons.foreach_set("use_smooth", [suave] * len(me.polygons)); me.materials.append(mat(material)); o = bpy.data.objects.new(nombre, me); COL.objects.link(o); return o
def rejilla(P, nu, nv, cierra=False):
    """Caras de una rejilla nv filas x nu columnas (cierra: la última columna enlaza con la primera)."""
    F = []
    for j in range(nv - 1):
        for i in range(nu if cierra else nu - 1): k = (i + 1) % nu; F.append((j * nu + i, j * nu + k, (j + 1) * nu + k, (j + 1) * nu + i))
    return F
def arbol(*obs):
    V, F = [], []
    for o in obs:
        n = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]; F += [[n + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)

# ------------------------------------------------------------------ cuerpo: copia entera para transferir pesos y otra visible
def solo_cuerpo(n):
    o = body.copy(); o.data = body.data.copy(); o.name = n; COL.objects.link(o); o.modifiers.clear(); o.parent = None; gi = o.vertex_groups["body"].index
    bm = bmesh.new(); bm.from_mesh(o.data); dl = bm.verts.layers.deform.active; bmesh.ops.delete(bm, geom=[v for v in bm.verts if gi not in v[dl]], context="VERTS"); bm.to_mesh(o.data); bm.free(); return o
src = solo_cuerpo("fuente"); piel = solo_cuerpo("piel"); PIEL = arbol(src)
HO, CO, MU = hd("upperarm_l"), hd("lowerarm_l"), hd("hand_l"); EJE = (CO - HO).normalized(); MAN = (CO - HO).length * .80
bm = bmesh.new(); bm.from_mesh(piel.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < .985 and abs(v.co.x) < .3 or v.co.z < .8 and abs(v.co.x) < .45 and v.co.y > -.2], context="VERTS"); bm.normal_update()
mv = []
for v in bm.verts:
    t = (Vector((abs(v.co.x), v.co.y, v.co.z)) - HO).dot(EJE); br = st(.2, .26, abs(v.co.x))
    k = .010 * st(1.6, 1.5, v.co.z) * (1 - br) + .004 * br * st(MAN * .95, MAN * .6, t); mv.append((v, v.co - v.normal * k))
for v, c in mv: v.co = c
# manos con el doble de malla: nudillos, yemas y uñas redondos. Los vértices nuevos van a la superficie suavizada.
fino = solo_cuerpo("fino"); act(fino); m = fino.modifiers.new("s", "SUBSURF"); m.levels = 1; bpy.ops.object.modifier_apply(modifier="s"); FINO = arbol(fino)
mano = lambda c: (Vector((abs(c.x), c.y, c.z)) - MU).dot((MU - CO).normalized()) > -.012 and abs(c.x) > .5
r = bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if all(mano(v.co) for v in e.verts)], cuts=1, use_grid_fill=True)
for v in bm.verts:
    if mano(v.co):
        h, *_ = FINO.find_nearest(v.co)
        if h: v.co = h
bpy.data.objects.remove(fino)
bm.to_mesh(piel.data); bm.free(); piel.data.materials.clear(); piel.data.materials.append(mat("piel")); piel.data.polygons.foreach_set("material_index", [0] * len(piel.data.polygons)); piel.data.polygons.foreach_set("use_smooth", [True] * len(piel.data.polygons))

# ------------------------------------------------------------------ pantalón: bolsillos cargo con tapeta
pan, pan_lo, cam, cam_lo = O["pantalon"], O["pantalon_lo"], O["camiseta"], O["camiseta_lo"]; ESC = pan["esc"]
def parche(nombre, base, lado, z0, z1, ang, ancho, alza, uv0, nu=15, nv=15, borde=.022, corte=.0, redondo=.0):
    """Pieza cosida sobre la pernera: rejilla proyectada sobre la tela, abombada alza metros y pegada por el borde."""
    a, b = hd("thigh_l"), hd("calf_l"); R = np.zeros((nv, nu)); D = {}
    for j in range(nv):
        for i in range(nu):
            u, v = i / (nu - 1), j / (nv - 1); u = .5 + (u - .5) * (1 - redondo * (1 - v) ** 6); z = z1 + (z0 - z1) * v - corte * (abs(u - .5) * 2) ** 1.0 * v * -1
            t = (z - a.z) / (b.z - a.z); c = a.lerp(b, t); c = Vector((c.x * lado, c.y, z)); an = ang + (u - .5) * ancho / .115; d = Vector((math.cos(an) * lado, math.sin(an), 0))
            h, n, *_ = base.ray_cast(c + d * .35, -d); R[j, i] = (h - c).dot(d) if h else .11; D[j, i] = (c, d, u, v)
    S = R.copy()
    for _ in range(12): Q = np.pad(S, 1, mode="edge"); S = np.maximum((Q[:-2, 1:-1] + Q[2:, 1:-1] + Q[1:-1, :-2] + Q[1:-1, 2:]) / 4, R - .002)
    V, UV = [], []
    for j in range(nv):
        for i in range(nu):
            c, d, u, v = D[j, i]; dx = min(i, nu - 1 - i) / (nu - 1) * ancho; dz = min(j, nv - 1 - j) / (nv - 1) * abs(z1 - z0); e = min(dx, dz); k = min(1, e / borde) ** .5
            r = R[j, i] - .003 if e == 0 else max(S[j, i], R[j, i]) + .0035 + alza * k + .0025 * noise.noise(Vector((u * 5 + lado * 9, v * 5, ang * 7))) * k; V.append(c + d * r); UV.append((uv0[0] + (i / (nu - 1) - .5) * ancho * ESC, uv0[1] - v * abs(z1 - z0) * ESC))
    F = [f if lado < 0 else f[::-1] for f in rejilla(V, nu, nv)]; return malla(nombre, V, F, UV, "pantalon")
ex = []; vtop = max(l.uv[1] for l in pan_lo.data.uv_layers.active.data) + .02
base = arbol(pan)
for s, u in ((1, .12), (-1, .37)):
    x = parche("bol", base, s, .595, .80, .06, .185, .010, (u, vtop + .012 + .205 * ESC)); base2 = arbol(pan, x)
    y = parche("tap", base2, s, .742, .815, .06, .197, .007, (u + .5, vtop + .012 + .08 * ESC), nv=8, borde=.012); ex += [x, y]
for o in (pan, pan_lo, cam, cam_lo):
    o.data.materials.clear(); o.data.materials.append(mat("pantalon" if "pan" in o.name else "camiseta")); o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons)); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
def une(o, xs):
    cp = []
    for x in xs: c = x.copy(); c.data = x.data.copy(); COL.objects.link(c); cp.append(c)
    act(o, *cp); bpy.ops.object.join(); return o
une(pan_lo, ex); une(pan, ex)
for x in ex: bpy.data.objects.remove(x)

# ------------------------------------------------------------------ horneado: relieve de los pliegues finos y oclusión
sc = bpy.context.scene
def exporta_bordes(o, f):
    """Bordes y costuras en UV (para pintar dobladillos y pespuntes): segmentos con su tipo."""
    bm = bmesh.new(); bm.from_mesh(o.data); L = bm.loops.layers.uv.active; S = []
    for e in bm.edges:
        if e.is_boundary or e.seam:
            for l in e.link_loops: a, b = l[L].uv, l.link_loop_next[L].uv; S.append((a.x, a.y, b.x, b.y, 0 if e.is_boundary else 1, l.vert.co.x, l.vert.co.y, l.vert.co.z))
    P = [(l[L].uv.x, l[L].uv.y) for f in bm.faces for l in f.loops]; N = [len(f.loops) for f in bm.faces]; C = [tuple(l.vert.co) for f in bm.faces for l in f.loops]
    np.savez(f, seg=np.array(S), uv=np.array(P), n=np.array(N), co=np.array(C), esc=o.get("esc", 1)); bm.free()
def hornea(hi, lo, nombre, tam=2048, obst=()):
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; m = lo.data.materials[0]; nt = m.node_tree; im = {}
    for o in O: o.hide_render = o not in (hi, lo, *obst)
    for tipo in ("NORMAL", "AO"):
        i = bpy.data.images.new(nombre + tipo, tam if tipo == "NORMAL" else tam // 2, tam if tipo == "NORMAL" else tam // 2, float_buffer=False); i.colorspace_settings.name = "Non-Color"; n = nt.nodes.new("ShaderNodeTexImage"); n.image = i; nt.nodes.active = n
        sc.cycles.samples = 1 if tipo == "NORMAL" else 24; act(hi); lo.select_set(True); bpy.context.view_layer.objects.active = lo
        if tipo == "AO": sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.light_settings.distance = .09
        bpy.ops.object.bake(type=tipo, use_selected_to_active=True, cage_extrusion=.004, max_ray_distance=.012, margin=12, normal_space="TANGENT")
        i.filepath_raw = f"{W}/{nombre}_{tipo.lower()}.png"; i.file_format = "PNG"; i.save(); nt.nodes.remove(n); print("horno", nombre, tipo, round(time.time() - t0, 1), flush=True)
for o in (pan_lo, cam_lo): act(o); m = o.modifiers.new("tri", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier="tri")
exporta_bordes(pan_lo, W + "/pantalon_uv.npz"); exporta_bordes(cam_lo, W + "/camiseta_uv.npz")
if HORNO: hornea(pan, pan_lo, "pantalon"); hornea(cam, cam_lo, "camiseta", obst=(piel,))
exporta_bordes(piel, W + "/piel_uv.npz")
if HORNO:   # sombra de contacto de la ropa sobre la piel
    for o in O: o.hide_render = o not in (piel, cam_lo, pan_lo)
    nt = mat("piel").node_tree; i = bpy.data.images.new("pielAO", 1024, 1024); i.colorspace_settings.name = "Non-Color"; n = nt.nodes.new("ShaderNodeTexImage"); n.image = i; nt.nodes.active = n; sc.cycles.samples = 32; act(piel); bpy.ops.object.bake(type="AO", margin=8); i.filepath_raw = W + "/piel_ao.png"; i.file_format = "PNG"; i.save(); nt.nodes.remove(n)
bpy.data.objects.remove(pan); bpy.data.objects.remove(cam)
def dobla(o, grueso=.004):
    """Vuelta interior en todos los bordes: la prenda tiene canto y no se ve como papel."""
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update(); L = bm.loops.layers.uv.active; bo = [e for e in bm.edges if e.is_boundary]; inn = {}
    for e in bo:
        f = e.link_faces[0]
        for l in f.loops:
            if l.vert in e.verts:
                for l2 in (l.link_loop_next, l.link_loop_prev):
                    if not any(l2.vert in q.verts for q in bo): inn[l.vert] = (l2.vert.co - l2.vert.normal * grueso, l2[L].uv.copy())
    nv = {}; nor = {v: v.normal.copy() for e in bo for v in e.verts}
    for v in nor:
        c, u = inn.get(v, (v.co - nor[v] * grueso, None)); nv[v] = (bm.verts.new(c), u)
    for e in bo:
        l = e.link_loops[0]; a, b = l.vert, l.link_loop_next.vert; ua, ub = l[L].uv.copy(), l.link_loop_next[L].uv.copy(); f = bm.faces.new((b, a, nv[a][0], nv[b][0])); f.smooth = True
        for q, u in zip(f.loops, (ub, ua, nv[a][1] or ua, nv[b][1] or ub)): q[L].uv = u
    bm.to_mesh(o.data); bm.free()

# ------------------------------------------------------------------ cuello de canalé de la camiseta
def bucle(o, filtro):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update(); es = [e for e in bm.edges if e.is_boundary and all(filtro(v.co) for v in e.verts)]; ve = {}
    for e in es:
        for v in e.verts: ve.setdefault(v, []).append(e.other_vert(v))
    p = [next(iter(ve))]; 
    while True:
        n = [x for x in ve[p[-1]] if len(p) < 2 or x is not p[-2]]
        if not n or n[0] is p[0]: break
        p.append(n[0])
    r = [v.co.copy() for v in p]; bm.free(); return r
P = bucle(cam_lo, lambda c: c.z > 1.5 and abs(c.x) < .2); 
if sum((a.x * b.y - b.x * a.y) for a, b in zip(P, P[1:] + P[:1])) < 0: P.reverse()
def remuestrea(P, n):
    q = P + [P[0]]; d = [0]
    for a, b in zip(q, q[1:]): d.append(d[-1] + (b - a).length)
    r = []; j = 0
    for i in range(n):
        x = d[-1] * i / n
        while d[j + 1] < x: j += 1
        r.append(q[j].lerp(q[j + 1], (x - d[j]) / max(1e-9, d[j + 1] - d[j])))
    return r, d[-1]
P, lon = remuestrea(P, 64)
for _ in range(10): P = [(P[i - 1] + P[(i + 1) % 64] + P[i] * 2) / 4 for i in range(64)]
ce = sum(P, Vector()) / 64; V, UV, sec = [], [], [(-.007, .0035), (-.004, .006), (.004, .0058), (.012, .0045), (.0165, .001), (.012, -.003), (.002, -.004)]
for j, (h, g) in enumerate(sec):
    for i, p in enumerate(P):
        tg = (P[(i + 1) % 64] - P[i - 1]).normalized(); f = Vector((p.x - ce.x, p.y - ce.y, 0)).normalized(); fuera = (f + Vector((0, 0, .8))).normalized(); fuera = (fuera - tg * fuera.dot(tg)).normalized(); sube = fuera.cross(tg) * -1
        if sube.z < 0: sube = -sube
        sube = (sube + Vector((0, 0, .35))).normalized(); V.append(p + sube * h * 1.25 + fuera * g); UV.append((i / 64 * lon, j * .006))
cuello = malla("cuello", V, rejilla(V, 64, len(sec), True), UV, "canale")
for p in cuello.data.polygons:   # costura de la UV en el cierre
    if max(cuello.data.loops[l].vertex_index % 64 for l in p.loop_indices) == 63 and min(cuello.data.loops[l].vertex_index % 64 for l in p.loop_indices) == 0:
        for l in p.loop_indices:
            if cuello.data.loops[l].vertex_index % 64 == 0: cuello.data.uv_layers[0].data[l].uv.x += lon
# puño de canalé del jogger: recoge el bajo sobre la zapatilla
punos = []
for s in (1, -1):
    B = bucle(pan_lo, lambda c: c.z < .2 and c.x * s > 0); B, lo_ = remuestrea(B, 48)
    if sum(a.x * b.y - b.x * a.y for a, b in zip(B, B[1:] + B[:1])) < 0: B.reverse()
    for _ in range(14): B = [(B[i - 1] + B[(i + 1) % 48] + B[i] * 2) / 4 for i in range(48)]
    c0 = sum(B, Vector()) / 48; V, UV = [], []; SE = [(.012, .000, 1.0), (.010, .0045, 1.0), (.000, .0060, .97), (-.014, .0055, .93), (-.028, .0045, .91), (-.034, .0015, .91), (-.030, -.002, .91)]
    for j, (h, g, k) in enumerate(SE):
        for i, p in enumerate(B): d = Vector((p.x - c0.x, p.y - c0.y, 0)); V.append(Vector((c0.x, c0.y, p.z * .5 + c0.z * .5 + h)) + d * k + d.normalized() * g); UV.append((i / 48 * lo_, j * .008))
    q = malla("puno", V, rejilla(V, 48, len(SE), True), UV, "canale"); punos.append(q)
    for p in q.data.polygons:
        ix = [q.data.loops[l].vertex_index % 48 for l in p.loop_indices]
        if max(ix) == 47 and min(ix) == 0:
            for l in p.loop_indices:
                if q.data.loops[l].vertex_index % 48 == 0: q.data.uv_layers[0].data[l].uv.x += lo_
dobla(pan_lo); dobla(cam_lo)

# ------------------------------------------------------------------ zapatillas
def zapatilla():
    ya = set(O); bpy.ops.import_scene.gltf(filepath=W + "/../shoe/shoe.glb"); ob = [o for o in O if o not in ya]; z = next(o for o in ob if o.type == "MESH"); M = z.matrix_world.copy(); z.parent = None; z.data.transform(M); z.matrix_world = Matrix()
    for o in ob:
        if o is not z: bpy.data.objects.remove(o)
    print("UV zapatilla", [(u.name, u.active_render, round(sum(abs(l.uv.x) for l in u.data), 1)) for u in z.data.uv_layers])
    z.data.uv_layers.active_index = 0; z.data.uv_layers[0].active_render = True
    act(z); m = z.modifiers.new("d", "DECIMATE"); m.ratio = .55; bpy.ops.object.modifier_apply(modifier="d")
    e = 1.05; z.data.transform(Matrix.Translation((.2125, -.088, -.016)) @ Matrix.Rotation(-math.pi / 2, 4, "Z") @ Matrix.Diagonal((e, e * 1.03, e, 1))); z.name = "zapa_l"; z.data.materials.clear(); z.data.materials.append(mat("zapatilla")); z.data.polygons.foreach_set("material_index", [0] * len(z.data.polygons))
    r = z.copy(); r.data = z.data.copy(); r.name = "zapa_r"; COL.objects.link(r); r.data.transform(Matrix.Diagonal((-1, 1, 1, 1))); r.data.flip_normals(); return z, r
zl, zr = zapatilla()

# calcetines: tubo que sigue el tobillo entre la zapatilla y el bajo del pantalón
def calcetin(s):
    a, b = hd("calf_l"), hd("foot_l"); V, UV = [], []; zs = [.055, .08, .105, .13, .155, .18, .2]; n = 24
    for j, z in enumerate(zs):
        c = a.lerp(b, min(1, (z - a.z) / (b.z - a.z))); c = Vector((c.x, c.y + (.012 if z < .1 else 0), z))
        for i in range(n): d = Vector((math.cos(i / n * math.tau), math.sin(i / n * math.tau), 0)); h, *_ = PIEL.ray_cast(c + d * .13, -d); r = min(.055, (h - c).dot(d)) + .003 if h else .045; q = c + d * r; V.append(Vector((q.x * s, q.y, q.z))); UV.append((i / n * .26, z))
    F = rejilla(V, n, len(zs), True); return malla("calcetin", V, F if s > 0 else [q[::-1] for q in F], UV, "canale")
calc = [calcetin(1), calcetin(-1)]
ZT = arbol(zl, calc[0])
for v in pan_lo.data.vertices:
    if v.co.z < .24:
        s = 1 if v.co.x > 0 else -1; a, b = hd("calf_l"), hd("foot_l"); c = a.lerp(b, min(1, (v.co.z - a.z) / (b.z - a.z))); c = Vector((c.x, c.y, v.co.z)); q = Vector((v.co.x * s, v.co.y, v.co.z)); d = q - c; r = d.length; d.normalize(); h, *_ = ZT.ray_cast(c + d * .25, -d)
        if h:
            m = (h - c).dot(d) + .008
            if r < m < .17: q = c + d * m; v.co = Vector((q.x * s, q.y, q.z))
# por dentro de la camiseta el pantalón va pegado al cuerpo: así no asoma al moverse
for v in pan_lo.data.vertices:
    k = st(.925, .985, v.co.z)
    if k > 0:
        h, n, *_ = PIEL.find_nearest(v.co)
        if h: v.co = v.co.lerp(h + n * .003, k * .85)
# ------------------------------------------------------------------ muñequeras y pendientes
def pulsera(s):
    a, b = CO.lerp(MU, .80), CO.lerp(MU, .985); e = (b - a).normalized(); x = e.orthogonal().normalized(); y = e.cross(x); V, UV = [], []; pf = [(0, -.001), (.02, .0045), (.12, .0065), (.5, .0068), (.88, .0065), (.98, .0045), (1, -.001)]; n = 28; f = lambda v: Vector((v.x * s, v.y, v.z))
    for j, (t, g) in enumerate(pf):
        c = a.lerp(b, t)
        for i in range(n): d = x * math.cos(i / n * math.tau) + y * math.sin(i / n * math.tau); h, *_ = PIEL.ray_cast(c + d * .12, -d); V.append(f(c + d * ((h - c).dot(d) + g))); UV.append((i / n * .21, t * .05))
    F = rejilla(V, n, len(pf), True); return malla("banda", V, F if s > 0 else [q[::-1] for q in F], UV, "canale")
bandas = [pulsera(1), pulsera(-1)]
def pendiente(s):
    ve = [v.co for v in src.data.vertices if v.co.x * s > .078 and 1.70 < v.co.z < 1.86 and -.09 < v.co.y < .06]; lob = min((c for c in ve if c.x * s > max(q.x * s for q in ve) - .02), key=lambda c: c.z); V, UV = [], []; R, r = .0075, .0013; c = lob + Vector((s * .001, 0, -.0025))
    for j in range(8):
        for i in range(16): a, b = i / 16 * math.tau, j / 8 * math.tau; q = R + r * math.cos(b); V.append(c + Vector((r * math.sin(b), math.cos(a) * q, math.sin(a) * q))); UV.append((0, 0))
    F = [(j * 16 + i, j * 16 + (i + 1) % 16, (j + 1) % 8 * 16 + (i + 1) % 16, (j + 1) % 8 * 16 + i) for j in range(8) for i in range(16)]; print("lobulo", tuple(round(q, 3) for q in lob)); return malla("aro", V, F, UV, "metal")
aros = [pendiente(1), pendiente(-1)]

# ------------------------------------------------------------------ pelo: casquete + mechones en tarjetas
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pelo.py")).read())
pelo = hacer_pelo(src, PIEL, malla)

# ------------------------------------------------------------------ ojos, cejas y pestañas
otros = []
for n, m in (("Human.high-poly", "ojos"), ("Human.eyebrow012", "cejas"), ("Human.eyelashes01", "pestanas")):
    o = O[n]
    for mo in list(o.modifiers): o.modifiers.remove(mo)
    M = o.matrix_world.copy(); o.parent = None; o.matrix_world = M; o.data.materials.clear(); o.data.materials.append(mat(m)); o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons)); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons)); otros.append(o)

# dónde caen los logotipos en la UV (human_model.gd los usa)
for nom_, x_, sg in (("pecho", .085, -1), ("espalda", 0, 1)):
    zq = 1.40 if sg < 0 else 1.36; ls = [(abs(cam_lo.data.vertices[l.vertex_index].co.x - x_) + abs(cam_lo.data.vertices[l.vertex_index].co.z - zq), tuple(cam_lo.data.uv_layers[0].uv[l.index].vector)) for l in cam_lo.data.loops if cam_lo.data.vertices[l.vertex_index].co.y * sg > .03]; print("LOGO", nom_, min(ls)[1])
# ------------------------------------------------------------------ huesos de tela
act(rig); bpy.ops.object.mode_set(mode="EDIT"); EB = rig.data.edit_bones; IW = MW.inverted(); TELA = {}
def hueso(n, a, b, padre): e = EB.new(n); e.head = IW @ Vector(a); e.tail = IW @ Vector(b); e.parent = EB[padre]; e.use_connect = False; TELA[n] = (Vector(a), Vector(b)); return n
CT = arbol(cam_lo); PT = arbol(pan_lo)
def sup(tr, c, d, r): h, *_ = tr.ray_cast(c + d * r, -d); return h if h else c + d * r * .5
BAJO = []
for k in range(8):
    a = k / 8 * math.tau; d = Vector((math.cos(a), math.sin(a), 0)); q = [sup(CT, Vector((0, 0, z)), d, .5) for z in (1.17, 1.03, .875)]; BAJO.append((a, hueso(f"tela_c{k}_a", q[0], q[1], "pelvis"), hueso(f"tela_c{k}_b", q[1], q[2], "pelvis")))
MANGA, PERN = [], []
for s, l in ((1, "l"), (-1, "r")):
    f = lambda v: Vector((v.x * s, v.y, v.z)); X = EJE.orthogonal().normalized(); Y = EJE.cross(X)
    for k in range(4): d = X * math.cos(k * math.pi / 2) + Y * math.sin(k * math.pi / 2); p0, p1 = [HO + EJE * MAN * t + d * .095 for t in (.30, .98)]; MANGA.append((s, d, hueso(f"tela_m{k}_{l}", f(p0), f(p1), "upperarm_" + l)))
    for hu, z0, z1 in (("thigh", .92, .62), ("calf", .50, .20)):
        a, b = (hd("thigh_l"), hd("calf_l")) if hu == "thigh" else (hd("calf_l"), hd("foot_l"))
        for k in range(4):
            d = Vector((math.cos(k * math.pi / 2), math.sin(k * math.pi / 2), 0)); q = [a.lerp(b, (z - a.z) / (b.z - a.z)) + d * .09 for z in (z0, z1)]; PERN.append((s, hu, d, hueso(f"tela_{hu[0]}{k}_{l}", f(q[0]), f(q[1]), f"{hu}_{l}")))
bpy.ops.object.mode_set(mode="OBJECT")

# ------------------------------------------------------------------ pesos
HB = [b.name for b in rig.data.bones if not b.name.startswith("tela_")]
def pesos(o, fn):
    """fn(co, {hueso: peso}) -> pesos; se transfieren del cuerpo y se limitan a 4."""
    act(o); o.vertex_groups.clear()
    for n in HB: o.vertex_groups.new(name=n)
    m = o.modifiers.new("t", "DATA_TRANSFER"); m.object = src; m.use_vert_data = True; m.data_types_verts = {"VGROUP_WEIGHTS"}; m.vert_mapping = "POLYINTERP_NEAREST"; m.layers_vgroup_select_src = "ALL"; m.layers_vgroup_select_dst = "NAME"; bpy.ops.object.modifier_apply(modifier="t")
    nm = {g.index: g.name for g in o.vertex_groups}; HBs = set(HB); We = [{nm[g.group]: g.weight for g in v.groups if nm[g.group] in HBs and g.weight > 1e-4} for v in o.data.vertices]
    ed = [[] for _ in We]
    for e in o.data.edges: a, b = e.vertices; ed[a].append(b); ed[b].append(a)
    for _ in range(getattr(pesos, "suave", 0)):
        N = []
        for i, w in enumerate(We):
            q = {k: v * .5 for k, v in w.items()}
            for j in ed[i]:
                for k, v in We[j].items(): q[k] = q.get(k, 0) + v * .5 / len(ed[i])
            N.append(q if ed[i] else w)
        We = N
    o.vertex_groups.clear(); G = {}
    for v, w in zip(o.data.vertices, We):
        w = fn(v.co, dict(w)); w = sorted(w.items(), key=lambda k: -k[1]); q = w[4][1] if len(w) > 4 else 0; w = [(k, x - q) for k, x in w[:4] if x > q] or w[:4]; t = sum(x for _, x in w) or 1
        for k, x in w:
            if k not in G: G[k] = o.vertex_groups.new(name=k)
            G[k].add([v.index], x / t, "REPLACE")
    o.parent = rig; m = o.modifiers.new("rig", "ARMATURE"); m.object = rig
def reparte(w, f, cand):
    """Pasa la fracción f a los huesos de tela candidatos [(cercanía, hueso)] (los 2 más cercanos)."""
    if f <= .01: return w
    c = sorted(cand, reverse=True)[:2]; t = sum(x for x, _ in c) or 1; w = dict(sorted(w.items(), key=lambda k: -k[1])[:2]); s = sum(w.values()) or 1; w = {k: v / s * (1 - f) for k, v in w.items()}
    for x, n in c: w[n] = w.get(n, 0) + f * x / t
    return w
def no(w, *ini): return {k: v for k, v in w.items() if not k.startswith(ini)} or {"pelvis": 1}
def w_cam(c, w):
    s = 1 if c.x > 0 else -1; w = no(w, "lowerarm", "hand", "calf", "index", "middle", "ring", "pinky", "thumb", "upperarm_" + ("r" if s > 0 else "l")); q = Vector((abs(c.x), c.y, c.z)); t = (q - HO).dot(EJE)
    if abs(c.x) > .262 and c.z > 1.15: r = q - HO - EJE * t; r.normalize(); return reparte(w, .75 * st(.42 * MAN, MAN, t), [(max(0, r.dot(d)) ** 2, n) for ss, d, n in MANGA if ss == s])
    if c.z < 1.46:      # el paso de una vértebra a otra, gradual con la altura (el del cuerpo salta en el esternón)
        k = st(1.46, 1.40, c.z); t = sum(v for n, v in w.items() if n.startswith("spine") or n == "pelvis"); a3, a1 = st(1.14, 1.42, c.z), st(1.24, 1.02, c.z) * (1 - st(1.14, 1.42, c.z))
        n3 = {"spine_03": a3 * t, "spine_01": a1 * t, "spine_02": (1 - a3 - a1) * t}; w = mez(w, {**{n: v for n, v in w.items() if not (n.startswith("spine") or n == "pelvis")}, **n3}, k)
    f = st(1.44, 1.10, c.z); b = st(1.11, .97, c.z); a = math.atan2(c.y, c.x); pr = [(max(0, math.cos(a - k) - math.cos(math.pi / 4) + 1e-4), na, nb) for k, na, nb in BAJO]
    return reparte(w, f, [(p, nb if b > .5 else na) for p, na, nb in pr]) if b in (0, 1) else mez(reparte(w, f, [(p, na) for p, na, nb in pr]), reparte(w, f, [(p, nb) for p, na, nb in pr]), b)
def mez(a, b, t): return {k: a.get(k, 0) * (1 - t) + b.get(k, 0) * t for k in {*a, *b}}
def w_pan(c, w):
    s = 1 if c.x > 0 else -1; ot = "_r" if s > 0 else "_l"; k = st(.0, .035, abs(c.x)) if c.z < .98 else 0; w = no(w, "hand", "lowerarm", "index", "middle", "ring", "pinky", "thumb", "ball"); w = {n: v * (1 - k if n.endswith(ot) else 1) for n, v in w.items()} or w
    if c.z < .2: l = "foot_l" if s > 0 else "foot_r"; k = .6 * st(.18, .09, c.z); w = {n: v * (1 - k) for n, v in w.items() if n != l}; w[l] = k * sum(w.values()) / max(.01, 1 - k)
    hu, z0, z1 = ("thigh", .92, .58) if c.z > .54 else ("calf", .50, .13); u = (z0 - c.z) / (z0 - z1); f = .55 * max(0, math.sin(math.pi * min(1, max(0, u)))) ** .8
    a, b = (hd("thigh_l"), hd("calf_l")) if hu == "thigh" else (hd("calf_l"), hd("foot_l")); e = a.lerp(b, (c.z - a.z) / (b.z - a.z)); d = Vector((abs(c.x) - e.x, c.y - e.y, 0)); r = d.normalized()
    return reparte(w, f, [(max(0, r.dot(dd)) ** 2, n) for ss, h, dd, n in PERN if ss == s and h == hu])
CAB = {n for n in ("Head",)}
pesos(piel, lambda c, w: w); pesos.suave = 6; pesos(cam_lo, w_cam); pesos(pan_lo, w_pan); pesos.suave = 3; pesos(cuello, lambda c, w: no(w, "Head")); pesos.suave = 0
for o, l in ((zl, "l"), (zr, "r")): pesos(o, lambda c, w, l=l: (lambda k: {"ball_" + l: k, "foot_" + l: 1 - k})(st(-.115, -.185, c.y)))
for o, l in zip(punos, "lr"): pesos(o, lambda c, w, l=l: (lambda k: {"calf_" + l: k, "foot_" + l: 1 - k})(st(.06, .15, c.z)))
for o, l in zip(calc, "lr"): pesos(o, lambda c, w, l=l: (lambda k: {"calf_" + l: k, "foot_" + l: 1 - k})(st(.07, .13, c.z)))
for o, l in zip(bandas, "lr"): pesos(o, lambda c, w, l=l: {"lowerarm_" + l: .75, "hand_" + l: .25})
for o in (*aros, pelo, *otros): pesos(o, lambda c, w: {"Head": 1})

# ------------------------------------------------------------------ exportación
for o in list(O):
    if o not in (piel, cam_lo, pan_lo, cuello, zl, zr, *bandas, *aros, *calc, *punos, pelo, *otros, rig): bpy.data.objects.remove(o)
for o in O:
    if o.type == "MESH":
        while len(o.data.uv_layers) > 1: o.data.uv_layers.remove(next(u for u in o.data.uv_layers if not u.active_render))
        o.data.uv_layers[0].name = "UVMap"
# color de vértice de la camiseta: R abdomen (arrugas al encoger), G axila y hombro (arrugas al subir el brazo), B bajo
for o in (cam_lo, cuello):
    ca = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        c = v.co; q = Vector((abs(c.x), c.y, c.z)); ax = math.exp(-((q - HO - Vector((-.02, 0, -.05))).length / .11) ** 2); ca.data[v.index].color = (st(.93, 1.06, c.z) * st(1.36, 1.22, c.z) * (abs(c.x) < .262) * st(.03, -.05, c.y), ax, st(1.04, .95, c.z), 1) if o is cam_lo else (0, 0, 0, 1)
# la piel que la camiseta tapa siempre no va al juego: ni se dibuja ni puede asomar por la axila
def tapada(c): return c.z < 1.445 and abs(c.x) < .215 or c.z < 1.50 and .13 < abs(c.x) < .275
bm = bmesh.new(); bm.from_mesh(piel.data); q = [f for f in bm.faces if all(tapada(v.co) for v in f.verts)]; print("PIEL TAPADA", len(q), "de", len(bm.faces)); bmesh.ops.delete(bm, geom=q, context="FACES"); bm.to_mesh(piel.data); bm.free()
act(cam_lo, cuello); bpy.ops.object.join(); act(zl, zr, *calc, *punos); bpy.ops.object.join(); act(otros[1], otros[2]); bpy.ops.object.join(); act(cam_lo); m = cam_lo.modifiers.new('tri', 'TRIANGULATE'); bpy.ops.object.modifier_move_to_index(modifier='tri', index=0); bpy.ops.object.modifier_apply(modifier='tri'); act(pan_lo); m = pan_lo.modifiers.new('tri', 'TRIANGULATE'); bpy.ops.object.modifier_move_to_index(modifier='tri', index=0); bpy.ops.object.modifier_apply(modifier='tri'); act(piel); m = piel.modifiers.new('tri', 'TRIANGULATE'); bpy.ops.object.modifier_move_to_index(modifier='tri', index=0); bpy.ops.object.modifier_apply(modifier='tri'); act(piel, *bandas, *aros); bpy.ops.object.join()
tot = 0
for o, n in ((piel, "piel"), (cam_lo, "camiseta"), (pan_lo, "pantalon"), (zl, "zapatillas"), (pelo, "pelo"), (otros[0], "ojos"), (otros[1], "cejas")):
    o.name = o.data.name = n; o.data.calc_loop_triangles(); tot += len(o.data.loop_triangles); print("MALLA", n, len(o.data.loop_triangles), [m.name for m in o.data.materials])
    for u in list(o.data.uv_layers)[1:]: o.data.uv_layers.remove(u)
    for a in list(o.data.attributes):
        if a.name == "panel": o.data.attributes.remove(a)
# altura: el juego escala el modelo para que la cadera quede a 0,95 m; las piernas ya casan con el esqueleto de movimiento,
# así que lo que falta hasta la altura pedida lo pone el tronco (los brazos suben enteros, sin estirarse)
ALTURA, CADERA = 1.76, .95
esc_ = CADERA / rig.data.bones["pelvis"].head_local.z; MAS = ALTURA / esc_ - max(v.co.z for v in piel.data.vertices)
def talla(c):
    x = abs(c.x); b = max(st(.245, .30, x) * st(1.15, 1.25, c.z), st(.40, .46, x)); t = min(1, max(0, (c.z - 1.10) / .50)); return MAS * (t + (1 - t) * b)
for o in (piel, cam_lo, pan_lo, zl, pelo, otros[0], otros[1]):
    for v in o.data.vertices: v.co.z += talla(v.co)
act(rig); bpy.ops.object.mode_set(mode="EDIT"); mv = {b.name: (talla(b.head), talla(b.tail)) for b in rig.data.edit_bones}; pos = {b.name: (b.head.copy(), b.tail.copy(), b.roll) for b in rig.data.edit_bones}
for b in rig.data.edit_bones: b.use_connect = False
for b in rig.data.edit_bones: h_, t_, r_ = pos[b.name]; b.head = h_ + Vector((0, 0, mv[b.name][0])); b.tail = t_ + Vector((0, 0, mv[b.name][1])); b.roll = r_
bpy.ops.object.mode_set(mode="OBJECT"); print("ALTURA", round(max(v.co.z for v in piel.data.vertices) * esc_, 3), "tronco +", round(MAS * esc_ * 100, 1), "cm")
print("TRIANGULOS", tot, "HUESOS", len(rig.data.bones)); bpy.ops.wm.save_as_mainfile(filepath=W + "/montado.blend")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=SAL, export_format="GLB", use_selection=True, export_apply=False, export_animations=False, export_skins=True, export_tangents=True, export_materials="EXPORT", export_image_format="NONE", export_yup=True, export_influence_nb=4, export_attributes=False, export_vertex_color="ACTIVE")
print("FIN", round(time.time() - t0, 1))

# la zapatilla original trae variantes de material (extensión que Godot no lee): se quita del archivo
import json, struct
b = open(SAL, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); resto = b[20 + n:]
for k in ("extensionsRequired", "extensionsUsed"): j[k] = [e for e in j.get(k, []) if e != "KHR_materials_variants"]; j[k] or j.pop(k)
for m in j["materials"]:
    if not m["name"].startswith("fr_"): m["name"] = "fr_zapatilla"
j.get("extensions", {}).pop("KHR_materials_variants", None)
for m in j["meshes"]:
    for p in m["primitives"]: p.get("extensions", {}).pop("KHR_materials_variants", None)
q = json.dumps(j, separators=(",", ":")).encode(); q += b" " * (-len(q) % 4); open(SAL, "wb").write(b[:8] + struct.pack("<I", 20 + len(q) + len(resto)) + struct.pack("<I", len(q)) + b"JSON" + q + resto)
