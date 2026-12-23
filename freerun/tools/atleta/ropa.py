## PROJECT FREERUN · atleta premium, paso 2: ropa por simulación de tela.
##   blender -b --python tools/atleta/ropa.py -- <trabajo> pantalon|camiseta
## Cada prenda nace del cuerpo con su holgura, se corta por líneas limpias (cintura, bajos, cuello, sisas) y por las
## costuras del patrón, y cae con la simulación de tela: los pliegues son los que hace la tela.
## La malla del juego son los vértices originales; la fina (subdividida) se guarda aparte para hornear el relieve.
import bpy, bmesh, sys, os, math, numpy as np, time
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
W, QUE = sys.argv[-2:]; SAL = os.environ.get("SAL", QUE); t0 = time.time(); E = lambda k, d: float(os.environ.get(k, d))
bpy.ops.wm.open_mainfile(filepath=W + "/cuerpo.blend")
O = bpy.data.objects; body = O["Human"]; rig = O["Human.rig"]
def act(o):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
def st(a, b, x): t = min(1, max(0, (x - a) / (b - a))) if a != b else float(x > a); return t * t * (3 - 2 * t)
def lerp(z, T):
    """Tabla (altura, valor) interpolada."""
    for (a, u), (b, v) in zip(T, T[1:]):
        if z <= b: return u + (v - u) * st(a, b, z) if z > a else u
    return T[-1][1]
H = {n: rig.matrix_world @ rig.data.bones[n].head_local for n in ("pelvis", "thigh_l", "calf_l", "foot_l", "upperarm_l", "neck_01", "spine_03")}
def solo_cuerpo(nombre):
    o = body.copy(); o.data = body.data.copy(); o.name = nombre; bpy.context.collection.objects.link(o); o.parent = None; o.modifiers.clear()
    gi = o.vertex_groups["body"].index; bm = bmesh.new(); bm.from_mesh(o.data); dl = bm.verts.layers.deform.active
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if gi not in v[dl]], context="VERTS"); bm.to_mesh(o.data); bm.free(); return o
col = solo_cuerpo("choque")
def recorta_choque(z0, z1, x1):
    bm = bmesh.new(); bm.from_mesh(col.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not z0 < v.co.z < z1 or abs(v.co.x) > x1], context="VERTS"); bm.to_mesh(col.data); bm.free()
    for o in O:
        if o is not col: o.hide_viewport = True
def cascara(nombre, hol, voxel, suaviza):
    """Cuerpo hinchado hol(p, n) metros, rehecho en malla uniforme y suavizado."""
    o = solo_cuerpo(nombre); me = o.data; me.materials.clear()
    n = np.array([v.normal for v in me.vertices]); P = [v.co.copy() for v in me.vertices]
    for v, p, k in zip(me.vertices, P, n): v.co = p + Vector(k) * hol(p, k)
    act(o); me.remesh_voxel_size = voxel; me.remesh_voxel_adaptivity = 0; bpy.ops.object.voxel_remesh()
    m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = suaviza; bpy.ops.object.modifier_apply(modifier="s"); return o
def cortar(bm, co, no, fuera=True, sel=None):
    g = bm.verts[:] + bm.edges[:] + bm.faces[:] if sel is None else [f for f in bm.faces if sel(f.calc_center_median())]
    if sel is not None: g = list({v for f in g for v in f.verts}) + list({e for f in g for e in f.edges}) + g
    return bmesh.ops.bisect_plane(bm, geom=g, dist=1e-5, plane_co=co, plane_no=no, clear_outer=fuera)
def corte_curvo(bm, f):
    """Corta por la línea f(p) = 0 y quita donde f > 0: se corta con un plano en un espacio en el que la altura es f."""
    L = bm.verts.layers.float_vector.new("orig")
    for v in bm.verts: v[L] = v.co; v.co = Vector((v.co.x, v.co.y, f(v.co)))
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_outer=True)
    for v in bm.verts: v.co = v[L]
    bm.verts.layers.float_vector.remove(L)
def limpia(bm, mayor=1):
    bmesh.ops.dissolve_degenerate(bm, dist=.0012, edges=bm.edges[:])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0022)
    vis, gr = set(), []
    for v in bm.verts:
        if v in vis: continue
        g, p = [], [v]; vis.add(v)
        while p:
            a = p.pop(); g.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in vis: vis.add(b); p.append(b)
        gr.append(g)
    gr.sort(key=len, reverse=True); bmesh.ops.delete(bm, geom=[v for g in gr[mayor:] for v in g], context="VERTS")
def tela(o, pin, crece, quad=9, masa=.3, tension=12, flex=.4, cuadros=70, dist=.003, propia=True, gravedad=1.0, choques=(col,), reposo=None):
    for c in choques:
        if "Collision" not in c.modifiers:
            c.modifiers.new("Collision", "COLLISION"); c.collision.thickness_outer = dist; c.collision.cloth_friction = 12
    if "pin" in o.vertex_groups: o.vertex_groups.remove(o.vertex_groups["pin"])
    g = o.vertex_groups.new(name="pin")
    for v in o.data.vertices:
        k = pin(v.co)
        if k > 0: g.add([v.index], k, "REPLACE")
    m = o.modifiers.new("Cloth", "CLOTH"); s = m.settings; s.quality = int(os.environ.get("QUAD", quad)); s.mass = masa; s.air_damping = 2
    s.tension_stiffness = s.compression_stiffness = tension; s.shear_stiffness = tension * .4; s.bending_stiffness = flex
    s.tension_damping = s.compression_damping = 8; s.shear_damping = 5; s.bending_damping = .6
    s.vertex_group_mass = "pin"; s.pin_stiffness = 1; s.shrink_min = -crece
    if reposo:   # patrón más largo o más ancho que el hueco: empieza estirado y las partes sujetas viajan a su sitio
        me = o.data; fin = [v.co.copy() for v in me.vertices]
        for v in me.vertices: v.co = reposo(v.co)
        o.shape_key_add(name="Base"); k = o.shape_key_add(name="puesta")
        for d, c in zip(k.data, fin): d.co = c
        for f, x in ((1, 0), (int(cuadros * .55), 1)): k.value = x; k.keyframe_insert("value", frame=f)
    s.effector_weights.gravity = gravedad
    k = m.collision_settings; k.distance_min = dist; k.collision_quality = 3; k.use_self_collision = propia and not os.environ.get("NOSELF"); k.self_distance_min = .003; k.self_friction = 5
    m.point_cache.frame_end = cuadros; sc = bpy.context.scene; sc.frame_end = cuadros
    for f in range(1, cuadros + 1):
        sc.frame_set(f)
        if f in (1, 5, 10, 20, 40, cuadros): z_ = [v.co for v in o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices]; zm = min(c.z for c in z_); fr = [c for c in z_ if c.y < -.12 and abs(c.x) < .12]; print('BAJO', f, 'delante %.3f detrás %.3f y %.3f' % (min(c.z for c in fr), min(c.z for c in z_ if c.y > .08 and abs(c.x) < .12), min(c.y for c in z_ if c.z < 1.0)), flush=True) if QUE == 'camiseta' else None
        if f in (2, 4, 8, 16, 32): print("  cuadro", f, round(time.time() - t0, 1), flush=True)
    act(o); ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); q = np.empty(len(ev.vertices) * 3); ev.vertices.foreach_get("co", q)
    if o.data.shape_keys: o.shape_key_clear()
    o.modifiers.remove(m); o.data.vertices.foreach_set("co", q); o.data.update(); print("tela", o.name, len(o.data.vertices), round(time.time() - t0, 1), "s", flush=True)
def subdivide(o, n):
    """Subdivide conservando los vértices originales al principio (la malla del juego sale de ellos)."""
    lo = o.copy(); lo.data = o.data.copy(); lo.name = o.name + "_lo"; bpy.context.collection.objects.link(lo); lo.hide_viewport = True
    act(o); m = o.modifiers.new("d", "SUBSURF"); m.subdivision_type = "CATMULL_CLARK"; m.levels = n; m.uv_smooth = "PRESERVE_BOUNDARIES"; bpy.ops.object.modifier_apply(modifier="d")

def dobladillo(o, anillos, veces):
    """Sin picos en los bordes: relajación a lo largo del borde y de su vecindad."""
    bm = bmesh.new(); bm.from_mesh(o.data); an = [{v for e in bm.edges if e.is_boundary for v in e.verts if v.co.z < 1.5}]
    for _ in range(anillos - 1): an.append({e.other_vert(v) for v in an[-1] for e in v.link_edges} - set().union(*an))
    for _ in range(veces):
        nu = {}
        for k, ring in enumerate(an):
            for v in ring:
                ve = [e.other_vert(v).co for e in v.link_edges if (e.is_boundary if k == 0 else True)]; nu[v] = v.co.lerp(sum(ve, Vector()) / len(ve), .5 * (1 - k / anillos))
        for v, c in nu.items(): v.co = c
    bm.to_mesh(o.data); bm.free()
# ------------------------------------------------------------------ patrones: despiece en paneles y UV al hilo
def paneles(o, planos, alto):
    """planos: [(punto, normal, filtro)]. Corta, marca costuras y desdobla cada panel al hilo (la V sigue la vertical)."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    for co, no, sel in planos: cortar(bm, co, no, False, sel)
    limpia(bm); bm.edges.ensure_lookup_table()
    def lado(c): return tuple((c - Vector(co)).dot(Vector(no)) > 0 if sel is None or sel(c) else False for co, no, sel in planos)
    tr = bm.faces.layers.int.new("panel"); bm.faces.ensure_lookup_table(); ll = {f: lado(f.calc_center_median()) for f in bm.faces}; ids = {}
    for f in bm.faces: f[tr] = ids.setdefault(ll[f], len(ids))
    for e in bm.edges: e.seam = len(e.link_faces) == 2 and ll[e.link_faces[0]] != ll[e.link_faces[1]]
    bm.to_mesh(o.data); bm.free(); me = o.data
    if not me.uv_layers: me.uv_layers.new(name="UVMap")
    act(o); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=.01); bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2); co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    lv = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); pa = np.empty(len(me.polygons), int); me.attributes["panel"].data.foreach_get("value", pa); lt = np.concatenate([[p.index] * p.loop_total for p in me.polygons]); lp = pa[lt]
    ed = np.array([e.vertices[:] for e in me.edges]); CJ = []
    for k in range(len(ids)):   # escala real, al hilo y sin espejo
        q = lp == k; U = uv[q] - uv[q].mean(0); P = co[lv[q]]; z = P[:, 2] - P[:, 2].mean()
        a = math.atan2(*(U * z[:, None]).sum(0)); R = np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]]); U = U @ R
        if (U[:, 1] * z).sum() < 0: U = -U
        U *= math.sqrt((P[:, 2].var()) / (U[:, 1].var() + 1e-12)); 
        ar3 = sum(p.area for p in me.polygons if pa[p.index] == k); CJ.append((k, q, U, ar3))
    # escala por superficie y reparto en columnas
    x = m = .012; mx = 0; tot = []
    for k, q, U, ar in sorted(CJ, key=lambda c: -np.ptp(c[2][:, 1])):
        F = {}; ii = np.nonzero(q)[0]; tt = lt[ii]; A2 = 0
        for p in np.unique(tt)[::7]: s = U[tt == p]; A2 += abs(np.dot(s[:, 0], np.roll(s[:, 1], -1)) - np.dot(s[:, 1], np.roll(s[:, 0], -1))) / 2
        A3 = sum(me.polygons[int(p)].area for p in np.unique(tt)[::7]); U = U * math.sqrt(A3 / A2); U -= U.min(0); tot.append((k, ii, U))
    def filas(L):   # reparto en estantes de ancho L
        P, x, y, h = [], m, m, 0
        for k, ii, U in tot:
            w, a = U.max(0)
            if x + w + m > L and x > m: x = m; y += h + m; h = 0
            P.append((x, y)); x += w + m; h = max(h, a)
        return P, y + h + m, max(p[0] + U[:, 0].max() + m for p, (*_, U) in zip(P, tot))
    ancho = min((max(filas(L)[1:]), L) for L in np.arange(.5, 3, .02) if L > max(U[:, 0].max() for *_, U in tot) + 2 * m)[1]; P, alto_, an_ = filas(ancho); esc = 1 / max(alto_, an_)
    for (k, ii, U), p in zip(tot, P): uv[ii] = (U + p) * esc
    me.uv_layers.active.data.foreach_set("uv", uv.ravel()); o["esc"] = esc; print("paneles", len(ids), "escala uv/m", round(esc, 3), "ancho", round(ancho, 2), flush=True)

def tubo(nombre, anillos):
    """Sólido cerrado a partir de anillos de puntos."""
    me = bpy.data.meshes.new(nombre); n = len(anillos[0]); V = [p for r in anillos for p in r]; m = len(anillos)
    F = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(m - 1) for i in range(n)] + [tuple(range(n))[::-1], tuple(range((m - 1) * n, m * n))]
    me.from_pydata(V, [], F); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free(); q = bpy.data.objects.new(nombre, me); bpy.context.collection.objects.link(q); return q
def oval(a, b, e=2.5, n=48):   # superelipse: delantero y espalda planos, costados redondos
    return [(a * math.copysign(abs(math.cos(t)) ** (2 / e), math.cos(t)), b * math.copysign(abs(math.sin(t)) ** (2 / e), math.sin(t))) for t in (i / n * math.tau for i in range(n))]
if QUE == "pantalon":
    CIN, BAJO = 1.085, .082; fx = H["foot_l"].x; TZ = H["thigh_l"].z
    # Perneras rectas de patrón: siguen el eje de la pierna, no su músculo. Arriba, cadera pegada con holgura de asiento.
    Q = np.array([v.co[:] for v in col.data.vertices]); ZS = np.arange(.06, .90, .03); SEC = []
    for z in ZS:
        q = Q[(abs(Q[:, 2] - z) < .03) & (Q[:, 0] > .008) & (Q[:, 0] < .36)]
        if z < .11: q = q[abs(q[:, 1] - H["foot_l"].y) < .07]
        lo_, hi_ = q[:, :2].min(0), q[:, :2].max(0); SEC.append((*((lo_ + hi_) / 2), *((hi_ - lo_) / 2)))
    SEC = np.array(SEC); from_ = SEC.copy()
    for _ in range(6): SEC[1:-1] = (SEC[:-2] + 2 * SEC[1:-1] + SEC[2:]) / 4
    def boca(z): return lerp(z, [(.08, .066), (.20, .080), (.40, .092), (.55, .096), (.75, .100), (.90, .104)])
    piezas = []
    for s_ in (1, -1):
        an = []
        for z, (cx, cy, a_, b_) in zip(ZS, SEC): r = boca(z); A, B_ = max(r * .96, a_ + .007), max(r * 1.06, b_ + .007); an.append([Vector(((cx + x) * s_, cy + y, z)) for x, y in oval(A, B_, 2.2, 40)])
        piezas.append(tubo("pernera", an))
    cad = solo_cuerpo("cadera"); me = cad.data; n_ = [v.normal.copy() for v in me.vertices]
    for v, k in zip(me.vertices, n_): v.co = v.co + k * (lerp(v.co.z, [(.70, .006), (.92, .012), (1.04, .010), (1.1, .006)]) + .014 * max(0, k.y) * st(1.06, .97, v.co.z))
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.delete(bm, geom=[v for v in bm.verts if abs(v.co.x) > .30 and v.co.z > .9 or abs(v.co.x) > .4], context="VERTS")
    for co, no in (((0, 0, .72), (0, 0, -1)), ((0, 0, 1.15), (0, 0, 1))): cortar(bm, co, no); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    limpia(bm); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0); bmesh.ops.triangulate(bm, faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    act(cad); [p.select_set(True) for p in piezas]; bpy.ops.object.join(); o = cad; o.name = "pantalon"; o.data.materials.clear()
    o.data.remesh_voxel_size = .0135; o.data.remesh_voxel_adaptivity = 0; bpy.ops.object.voxel_remesh(); m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 12; bpy.ops.object.modifier_apply(modifier="s")
    arb = BVHTree.FromObject(col, bpy.context.evaluated_depsgraph_get())
    for v in o.data.vertices:
        h, n, *_ = arb.find_nearest(v.co)
        if h and (v.co - h).dot(n) < .005: v.co = h + n * .005
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 1.0 and abs(v.co.x) > .3], context="VERTS")
    cortar(bm, (0, 0, CIN), (0, -.10, 1)); cortar(bm, (0, 0, BAJO), (0, 0, -1)); limpia(bm); bm.to_mesh(o.data); bm.free()
    # costuras: tiro (x = 0) y laterales/entrepierna (plano que sigue el eje de la pierna)
    a, b = H["thigh_l"], H["foot_l"]; ej = (Vector((0, b.y, b.z)) - Vector((0, a.y + .01, a.z))).normalized(); no = Vector((0, -ej.z, ej.y))
    paneles(o, [((0, 0, 0), (1, 0, 0), None), ((0, a.y + .01, a.z), no, None)], 1)
    recorta_choque(.115, 1.2, .4); o.hide_viewport = False
    def pin(c): return max(st(CIN - .055, CIN - .03, c.z), 1 - st(BAJO + .012, BAJO + .03, c.z))
    # primero la caída general con la malla gruesa; luego, con la fina, las arrugas pequeñas
    LAR, ANC = E("LAR", 1.0), E("ANC", 1.0)
    def rep(c):
        z = c.z - .055 * st(.40, .10, c.z) - .010 * st(.64, .54, c.z);   # el largo de más se recoge sobre la zapatilla y tras la rodilla
        k = 1 + (ANC - 1) * st(1.05, .9, c.z); ex = (lerp(c.z, [(.08, fx), (.553, H["calf_l"].x), (1.04, .09)])) * (1 if c.x > 0 else -1)
        return Vector((ex + (c.x - ex) * k, c.y * k, z))
    tela(o, pin, 0, quad=7, tension=E("TEN", 40), flex=E("FLEX", 32), masa=E("MAS", .08), gravedad=E("GRA", .3), cuadros=60, reposo=rep)
    o["n0"] = len(o.data.vertices); subdivide(o, 1); act(o); m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 6; bpy.ops.object.modifier_apply(modifier="s"); tela(o, pin, .002, quad=5, tension=E("TEN", 40), flex=E("FLEX", 32) * .3, masa=.05, gravedad=E("GRA", .3) * .5, cuadros=18, propia=False)
else:   # camiseta ancha de manga corta
    with bpy.data.libraries.load(W + "/pantalon.blend") as (a, b): b.objects = ["pantalon"]
    pan = b.objects[0]; bpy.context.collection.objects.link(pan)
    bm = bmesh.new(); bm.from_mesh(pan.data); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < .80], context="VERTS"); bm.to_mesh(pan.data); bm.free()
    act(pan); m = pan.modifiers.new('d', 'DECIMATE'); m.ratio = .12; bpy.ops.object.modifier_apply(modifier='d')
    HEM = .862; HO, CO = H["upperarm_l"], rig.matrix_world @ rig.data.bones["lowerarm_l"].head_local; EJE = (CO - HO).normalized(); MAN = (CO - HO).length * .80
    def brazo(p):   # cuánto se ha avanzado por el brazo desde el hombro
        return (Vector((abs(p.x), p.y, p.z)) - HO).dot(EJE)
    # La prenda no se saca del cuerpo: se levanta con medidas de patrón (contorno 120 cm, hombro caído, manga de 24 cm
    # de ancho) y sólo el canesú, donde la tela descansa, sigue la forma de los hombros.
    # altura, medio ancho, delantero, espalda: por delante y por detrás la tela baja a plomo; la cintura entalla por los lados
    TORSO = [(.81, .234, .176, .124), (.95, .228, .177, .124), (1.10, .208, .176, .121), (1.22, .214, .176, .121), (1.36, .242, .180, .122), (1.44, .230, .172, .110), (1.50, .200, .144, .080), (1.54, .15, .112, .048)]
    piezas = [tubo("torso", [[Vector((x, y + (e_ - d_) / 2, z)) for x, y in oval(a, (d_ + e_) / 2)] for z, a, d_, e_ in TORSO])]
    CAE = (Vector((0, 0, -1)) - EJE * -EJE.z).normalized(); LAT = EJE.cross(CAE)
    for s in (1, -1):
        an = []
        for t in np.linspace(-.05, MAN + .05, 9):
            k = st(-.05, MAN, t); r1, r2 = .076 + .028 * k, .070 + .046 * k; c = HO + EJE * t + CAE * (.006 + .034 * k); an.append([Vector(((c + LAT * x + CAE * y).x * s, (c + LAT * x + CAE * y).y, (c + LAT * x + CAE * y).z)) for x, y in oval(r1, r2, 2.1, 32)])
        piezas.append(tubo("manga", an))
    can = solo_cuerpo("canesu"); me = can.data; n_ = [v.normal.copy() for v in me.vertices]
    for v, k in zip(me.vertices, n_): v.co = v.co + k * lerp(v.co.z, [(1.40, .016), (1.5, .012), (1.6, .006), (1.66, .004)])
    bm = bmesh.new(); bm.from_mesh(me)
    for co, no in (((0, 0, 1.36), (0, 0, -1)), ((0, 0, 1.70), (0, 0, 1)), ((.36, 0, 1.5), (1, 0, 0)), ((-.36, 0, 1.5), (-1, 0, 0))): cortar(bm, co, no); bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(bm, faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
    act(can); [p.select_set(True) for p in piezas]; bpy.ops.object.join(); o = can; o.name = "camiseta"; o.data.materials.clear()
    o.data.remesh_voxel_size = .0125; o.data.remesh_voxel_adaptivity = 0; bpy.ops.object.voxel_remesh(); m = o.modifiers.new("s", "SMOOTH"); m.factor = .5; m.iterations = 26; bpy.ops.object.modifier_apply(modifier="s")
    arb = BVHTree.FromObject(col, bpy.context.evaluated_depsgraph_get())   # ningún punto dentro del cuerpo
    for v in o.data.vertices:
        h, n, *_ = arb.find_nearest(v.co)
        if h and (v.co - h).dot(n) < .006: v.co = h + n * .006
    bm = bmesh.new(); bm.from_mesh(o.data)
    for s in (1, -1): cortar(bm, (s * (HO.x + EJE.x * MAN), HO.y, HO.z + EJE.z * MAN), (s * EJE.x, EJE.y, EJE.z), True, lambda c, s=s: c.x * s > .26 and c.z > 1.1 or c.x * s > .42)
    def cuello(p):   # escote redondo: un cilindro que sigue el cuello, inclinado hacia delante
        if p.z < 1.42: return -1
        y = p.y + .012 + (p.z - 1.6) * (.35 if p.y < 0 else 0); k = 1 - math.hypot(p.x / .094, y / (.1 if y < 0 else .075)); return k if y < 0 else min(k, (p.z - 1.584 - .05 * (p.x / .09) ** 4) * 12)
    corte_curvo(bm, cuello); cortar(bm, (0, 0, HEM), (0, .05, -1)); limpia(bm); bm.to_mesh(o.data); bm.free()
    # patrón: delantero y espalda, y las mangas pegadas por la sisa
    paneles(o, [((0, -.012, 1.5), (0, 1, 0), None)] + [((s * .262, 0, 1.53), (s, 0, .1), lambda c, s=s: c.x * s > 0 and c.z > 1.27) for s in (1, -1)], 1)
    recorta_choque(.80, 1.75, .5); o.hide_viewport = pan.hide_viewport = False
    def pin(c): return st(1.50, 1.58, c.z) * (1 - st(.15, .2, abs(c.x)))
    LAR, ANC = E("LAR", 1.0), E("ANC", 1.0)
    def rep(c): k = 1 + (ANC - 1) * st(1.45, 1.3, c.z) * (abs(c.x) < .26); return Vector((c.x * k, c.y * k, c.z if c.z > 1.45 or abs(c.x) > .3 else 1.45 - (1.45 - c.z) * LAR))
    tela(o, pin, .01, quad=7, tension=E("TEN", 40), flex=E("FLEX", 20), masa=.08, gravedad=E("GRA", .6), cuadros=60, reposo=rep, propia=False, choques=(col, pan), dist=.0025)
    act(o); m = o.modifiers.new("s", "CORRECTIVE_SMOOTH"); m.smooth_type = "LENGTH_WEIGHTED"; m.factor = .5; m.iterations = int(E("LISO", 2)); m.use_only_smooth = True; bpy.ops.object.modifier_apply(modifier="s")
    dobladillo(o, 4, 14)
    o["n0"] = len(o.data.vertices); subdivide(o, 1); tela(o, pin, .004, quad=5, tension=E("TEN", 40), flex=E("FLEX", 20) * .15, masa=.05, gravedad=.2, cuadros=12, propia=False, choques=(col, pan), dist=.0025); dobladillo(o, 7, 14)
bpy.ops.object.select_all(action="DESELECT")
lo = O[o.name + "_lo"]; lo.hide_viewport = False
for v, w in zip(lo.data.vertices, o.data.vertices): v.co = w.co   # la ligera toma la forma final
for x in list(O):
    if x is not o and x is not lo and x.name not in ("Human", "Human.rig", "Human.high-poly", "Human.eyebrow012", "Human.eyelashes01"): bpy.data.objects.remove(x)
bpy.ops.wm.save_as_mainfile(filepath=f"{W}/{SAL}.blend"); print("FIN", round(time.time() - t0, 1))
