# Cofre del tesoro: lo modela y lo cuece a texturas (color, normales, aspereza/metal/oclusión).
#   blender -b --python tools/cofre/modelo.py -- <carpeta freerun> [muestras] [solo_foto]
# Medidas en metros. X = ancho, Y = fondo (delante = -Y), Z = alto. La tapa sale aparte, con el origen en la bisagra.
import bpy, bmesh, sys, math, os, random
from mathutils import Vector, Matrix
A = sys.argv[sys.argv.index('--') + 1:]
RAIZ = A[0]; MU = int(A[1]) if len(A) > 1 else 24
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
W, D, H = 0.92, 0.56, 0.44          # caja
RT = D / 2 + 0.004                  # radio de la tapa (medio cilindro algo aplastado)
APL = 0.86

# ------------------------------------------------------------------ materiales de cocido
def mat(n, f):
    m = bpy.data.materials.new(n); m.use_nodes = True
    t = m.node_tree; b = t.nodes['Principled BSDF']; f(t, b); return m
def nodo(t, k, **p):
    n = t.nodes.new(k)
    for a, v in p.items():
        if a in n.inputs.keys(): n.inputs[a].default_value = v
        else: setattr(n, a, v)
    return n
def rampa(t, ent, ps):
    r = t.nodes.new('ShaderNodeValToRGB'); e = r.color_ramp.elements
    while len(e) < len(ps): e.new(0.5)
    for i, (p, c) in enumerate(ps): e[i].position = p; e[i].color = (*c, 1)
    t.links.new(ent, r.inputs[0]); return r.outputs[0]
def mezcla(t, f, a, b, modo='MIX'):
    m = t.nodes.new('ShaderNodeMix'); m.data_type = 'RGBA'; m.blend_type = modo
    for s, v in ((m.inputs[0], f), (m.inputs[6], a), (m.inputs[7], b)):
        if isinstance(v, bpy.types.NodeSocket): t.links.new(v, s)
        else: s.default_value = v if not isinstance(v, tuple) else (*v, 1)[:4]
    return m.outputs[2]
def mate(t, op, a, b):
    m = t.nodes.new('ShaderNodeMath'); m.operation = op
    for i, v in enumerate((a, b)):
        if isinstance(v, bpy.types.NodeSocket): t.links.new(v, m.inputs[i])
        else: m.inputs[i].default_value = v
    return m.outputs[0]
def cantos(t, r):                   # 1 en los cantos vivos (roce), 0 en lo liso
    b = nodo(t, 'ShaderNodeBevel', samples=8); b.inputs['Radius'].default_value = r
    g = t.nodes.new('ShaderNodeNewGeometry'); d = t.nodes.new('ShaderNodeVectorMath'); d.operation = 'DOT_PRODUCT'
    t.links.new(b.outputs[0], d.inputs[0]); t.links.new(g.outputs['Normal'], d.inputs[1])
    return mate(t, 'SUBTRACT', 1.0, d.outputs['Value'])
def hueco(t, dist):                 # 1 en los rincones (mugre)
    a = nodo(t, 'ShaderNodeAmbientOcclusion', samples=8); a.inputs['Distance'].default_value = dist
    return mate(t, 'SUBTRACT', 1.0, a.outputs['AO'])
def madera(t, b):
    co = nodo(t, 'ShaderNodeAttribute', attribute_name='veta'); at = nodo(t, 'ShaderNodeAttribute', attribute_name='tabla')
    mp = t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1.6, 16, 16)
    un = t.nodes.new('ShaderNodeVectorMath'); un.operation = 'ADD'      # cada tabla, su trozo de veta
    t.links.new(co.outputs['Vector'], un.inputs[0]); t.links.new(at.outputs['Vector'], un.inputs[1]); t.links.new(un.outputs[0], mp.inputs[0])
    v = nodo(t, 'ShaderNodeTexNoise', Scale=2.2, Detail=9.0, Roughness=0.62, Distortion=1.4); t.links.new(mp.outputs[0], v.inputs['Vector'])
    mf = t.nodes.new('ShaderNodeMapping'); mf.inputs['Scale'].default_value = (6, 160, 160)
    t.links.new(un.outputs[0], mf.inputs[0])
    fi = nodo(t, 'ShaderNodeTexNoise', Scale=1.6, Detail=5.0, Roughness=0.7); t.links.new(mf.outputs[0], fi.inputs['Vector'])
    c = rampa(t, v.outputs[0], [(0.28, (0.045, 0.020, 0.009)), (0.46, (0.135, 0.060, 0.024)), (0.60, (0.225, 0.108, 0.044)), (0.78, (0.33, 0.175, 0.078))])
    c = mezcla(t, 0.55, c, rampa(t, fi.outputs[0], [(0.36, (0.25, 0.22, 0.2)), (0.62, (1, 1, 1))]), 'MULTIPLY')
    sp = t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(at.outputs['Vector'], sp.inputs[0])
    tono = mate(t, 'ADD', mate(t, 'MULTIPLY', mate(t, 'FRACT', sp.outputs[0], 0), 0.55), 0.68)
    cb = t.nodes.new('ShaderNodeCombineColor')
    for i in range(3): t.links.new(tono, cb.inputs[i])
    c = mezcla(t, 1.0, c, cb.outputs[0], 'MULTIPLY')
    ed = mate(t, 'MULTIPLY', cantos(t, 0.006), 3.2)
    c = mezcla(t, mate(t, 'MULTIPLY', mate(t, 'MINIMUM', ed, 1.0), v.outputs[0]), c, (0.46, 0.29, 0.15))
    su = mate(t, 'MINIMUM', mate(t, 'MULTIPLY', hueco(t, 0.05), 1.25), 0.92)
    c = mezcla(t, su, c, (0.018, 0.011, 0.007))
    t.links.new(c, b.inputs['Base Color'])
    t.links.new(mate(t, 'ADD', mate(t, 'MULTIPLY', fi.outputs[0], 0.35), 0.44), b.inputs['Roughness'])
    bu = nodo(t, 'ShaderNodeBump', Strength=0.55); bu.inputs['Distance'].default_value = 0.0035
    t.links.new(mate(t, 'ADD', v.outputs[0], mate(t, 'MULTIPLY', fi.outputs[0], 0.7)), bu.inputs['Height'])
    be = nodo(t, 'ShaderNodeBevel', samples=8); be.inputs['Radius'].default_value = 0.004
    t.links.new(be.outputs[0], bu.inputs['Normal']); t.links.new(bu.outputs[0], b.inputs['Normal'])
def metal(base, claro, sucio, rug, golpe):
    def f(t, b):
        co = t.nodes.new('ShaderNodeTexCoord')
        n = nodo(t, 'ShaderNodeTexNoise', Scale=9.0, Detail=8.0, Roughness=0.65); t.links.new(co.outputs['Object'], n.inputs['Vector'])
        g = nodo(t, 'ShaderNodeTexVoronoi', Scale=46.0); g.feature = 'SMOOTH_F1'; t.links.new(co.outputs['Object'], g.inputs['Vector'])   # martillado
        c = mezcla(t, rampa(t, n.outputs[0], [(0.35, (0, 0, 0)), (0.68, (1, 1, 1))]), tuple(x * 0.62 for x in base), base)
        ed = mate(t, 'MINIMUM', mate(t, 'MULTIPLY', cantos(t, 0.005), 4.5), 1.0)
        c = mezcla(t, mate(t, 'MULTIPLY', ed, 0.85), c, claro)
        su = mate(t, 'MINIMUM', mate(t, 'MULTIPLY', hueco(t, 0.03), 1.3), 0.9)
        su = mate(t, 'MULTIPLY', su, mate(t, 'ADD', n.outputs[0], 0.45))
        c = mezcla(t, su, c, sucio)
        t.links.new(c, b.inputs['Base Color']); b.inputs['Metallic'].default_value = 1.0
        r = mate(t, 'ADD', mate(t, 'MULTIPLY', n.outputs[0], 0.42), rug)
        r = mate(t, 'ADD', mate(t, 'SUBTRACT', r, mate(t, 'MULTIPLY', ed, 0.16)), mate(t, 'MULTIPLY', su, 0.35))
        t.links.new(r, b.inputs['Roughness'])
        bu = nodo(t, 'ShaderNodeBump', Strength=golpe); bu.inputs['Distance'].default_value = 0.003
        t.links.new(mate(t, 'ADD', g.outputs['Distance'], mate(t, 'MULTIPLY', n.outputs[0], 0.5)), bu.inputs['Height'])
        be = nodo(t, 'ShaderNodeBevel', samples=8); be.inputs['Radius'].default_value = 0.003
        t.links.new(be.outputs[0], bu.inputs['Normal']); t.links.new(bu.outputs[0], b.inputs['Normal'])
    return f
MAD = mat('madera', madera)
HIE = mat('hierro', metal((0.17, 0.165, 0.165), (0.52, 0.50, 0.47), (0.055, 0.026, 0.012), 0.24, 0.5))
ORO = mat('oro', metal((0.90, 0.56, 0.16), (1.0, 0.82, 0.42), (0.16, 0.075, 0.02), 0.10, 0.22))
NEG = mat('negro', lambda t, b: (setattr(b.inputs['Base Color'], 'default_value', (0.01, 0.008, 0.007, 1)), setattr(b.inputs['Roughness'], 'default_value', 0.9)))
MATS = [MAD, HIE, ORO, NEG]

# ------------------------------------------------------------------ piezas
piezas = {'caja': [], 'tapa': [], 'monedas': []}
def alta(bm, gr, m, bisel=0.0, seg=2, eje='x'):
    if bisel > 0:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle() > 0.6]
        bmesh.ops.bevel(bm, geom=es, offset=bisel, segments=seg, profile=0.6, affect='EDGES', clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new('p'); bm.to_mesh(me); bm.free()
    for x in MATS: me.materials.append(x)
    k = MATS.index(m)
    for p in me.polygons: p.material_index = k; p.use_smooth = True
    at = me.attributes.new('tabla', 'FLOAT_VECTOR', 'POINT')
    v = (random.random() * 9, random.random() * 9, random.random() * 9)
    for d in at.data: d.vector = v
    ve = me.attributes.new('veta', 'FLOAT_VECTOR', 'POINT')      # la veta corre a lo largo de la tabla
    for d, q in zip(ve.data, me.vertices): d.vector = (q.co.y, q.co.x, q.co.z) if eje == 'y' else q.co
    o = bpy.data.objects.new('p', me); sc.collection.objects.link(o); piezas[gr].append(o); return o
def bloque(gr, m, c, t, bisel, rot=None, torcer=0.0, div=0):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * t[0], v.co.y * t[1], v.co.z * t[2]))
    if torcer:
        for v in bm.verts: v.co += Vector([random.uniform(-torcer, torcer) for _ in range(3)])
    if rot is not None: bm.transform(rot)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(c)); return alta(bm, gr, m, bisel, eje='y' if t[1] > t[0] else 'x')
def remache(gr, m, c, n, r=0.0115):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=r)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.001], context='VERTS')
    for v in bm.verts: v.co.z *= 0.72
    bm.transform(Vector((0, 0, 1)).rotation_difference(Vector(n)).to_matrix().to_4x4())
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(c)); alta(bm, gr, m)
def arco(gr, m, x0, x1, r0, r1, a0, a1, n, bisel, torcer=0.0):      # sector de la tapa entre dos ángulos (0 = delante, pi = detrás)
    bm = bmesh.new(); ani = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n; fi = []
        for x, r in ((x0, r0), (x1, r0), (x1, r1), (x0, r1)):
            fi.append(bm.verts.new((x, -math.cos(a) * r, math.sin(a) * r * APL)))
        ani.append(fi)
    for i in range(n):
        for k in range(4): bm.faces.new((ani[i][k], ani[i][(k + 1) % 4], ani[i + 1][(k + 1) % 4], ani[i + 1][k]))
    bm.faces.new(ani[0][::-1]); bm.faces.new(ani[-1])
    if torcer:
        d = random.uniform(-torcer, torcer)
        for v in bm.verts: v.co *= 1 + d
    return alta(bm, gr, m, bisel)

# caja: tablones horizontales delante y detrás, verticales no; esquinas en inglete tapadas por cantoneras
Z0 = 0.045; g = 0.028; NT = 4; ht = H / NT
for i in range(NT):
    z = Z0 + ht * (i + 0.5)
    for s in (-1, 1):
        bloque('caja', MAD, (0, s * (D / 2 - g / 2), z), (W - 0.004, g, ht - 0.003), 0.0045, torcer=0.0014)
        bloque('caja', MAD, (s * (W / 2 - g / 2), 0, z), (g, D - 2 * g, ht - 0.003), 0.0045, torcer=0.0012)
bloque('caja', MAD, (0, 0, Z0 + 0.012), (W - 2 * g, D - 2 * g, 0.022), 0.0)
# zócalo y patas
for s in (-1, 1):
    bloque('caja', MAD, (0, s * (D / 2 + 0.010), Z0 + 0.012), (W + 0.05, 0.030, 0.062), 0.007, torcer=0.001)
    bloque('caja', MAD, (s * (W / 2 + 0.010), 0, Z0 + 0.012), (0.030, D + 0.005, 0.062), 0.007, torcer=0.001)
    for q in (-1, 1): bloque('caja', HIE, (s * (W / 2 - 0.035), q * (D / 2 - 0.035), 0.012), (0.105, 0.105, 0.026), 0.006)
# marco de la boca (hierro) y cantoneras
e = 0.006; Zb = Z0 + H
for s in (-1, 1):
    bloque('caja', HIE, (0, s * (D / 2 + e / 2), Zb - 0.026), (W + 0.012, e + 0.002, 0.05), 0.0022)
    bloque('caja', HIE, (s * (W / 2 + e / 2), 0, Zb - 0.026), (e + 0.002, D + 0.012, 0.05), 0.0022)
    for q in (-1, 1):
        zc = Z0 + H / 2; hc = H - 0.006
        bloque('caja', HIE, (s * (W / 2 - 0.026), q * (D / 2 + e / 2 + 0.001), zc), (0.066, e + 0.003, hc), 0.0022)
        bloque('caja', HIE, (s * (W / 2 + e / 2 + 0.001), q * (D / 2 - 0.026), zc), (e + 0.003, 0.066, hc), 0.0022)
        for zr in (0.10, 0.20, 0.30, 0.395):
            remache('caja', ORO, (s * (W / 2 - 0.026), q * (D / 2 + e + 0.002), Z0 + zr), (0, q, 0))
            remache('caja', ORO, (s * (W / 2 + e + 0.002), q * (D / 2 - 0.026), Z0 + zr), (s, 0, 0))
# flejes verticales
XF = (-0.235, 0.235); wf = 0.062
for x in XF:
    for s in (-1, 1):
        bloque('caja', HIE, (x, s * (D / 2 + e / 2 + 0.001), Z0 + H / 2), (wf, e + 0.003, H - 0.006), 0.0022)
        for zr in (0.085, 0.17, 0.255, 0.34): remache('caja', ORO, (x, s * (D / 2 + e + 0.002), Z0 + zr), (0, s, 0))
# asas laterales: dos soportes y un aro que cuelga
for s in (-1, 1):
    xs = s * (W / 2 + 0.004)
    bloque('caja', HIE, (xs, 0, Z0 + 0.27), (0.010, 0.20, 0.060), 0.0035)
    for q in (-1, 1):
        remache('caja', ORO, (xs + s * 0.005, q * 0.086, Z0 + 0.27), (s, 0, 0), 0.010)
        bloque('caja', HIE, (xs + s * 0.017, q * 0.058, Z0 + 0.27), (0.030, 0.022, 0.030), 0.006)
    bm = bmesh.new(); N = 18; M = 8; ani = []
    for i in range(N + 1):
        a = math.pi * i / N; c = Vector((xs + s * (0.022 + 0.010 * math.sin(a)), math.cos(a) * 0.058, Z0 + 0.27 - math.sin(a) * 0.082))
        ta = Vector((s * 0.010 * math.cos(a), -math.sin(a) * 0.058, -math.cos(a) * 0.082)).normalized()
        u = Vector((1, 0, 0)); u = (u - ta * u.dot(ta)).normalized(); w = ta.cross(u); r = 0.0085 + 0.0035 * math.sin(a) ** 2
        ani.append([bm.verts.new(c + (u * math.cos(b) + w * math.sin(b)) * r) for b in [2 * math.pi * k / M for k in range(M)]])
    for i in range(N):
        for k in range(M): bm.faces.new((ani[i][k], ani[i][(k + 1) % M], ani[i + 1][(k + 1) % M], ani[i + 1][k]))
    alta(bm, 'caja', HIE)
# cerradura: placa recortada, escudo dorado y ojo
def placa(gr, m, pts, y0, y1, z, bisel):
    bm = bmesh.new(); a = [bm.verts.new((x, y0, z + h)) for x, h in pts]; b = [bm.verts.new((x, y1, z + h)) for x, h in pts]
    bm.faces.new(a); bm.faces.new(b[::-1]); n = len(pts)
    for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    return alta(bm, gr, m, bisel)
yf = -D / 2 - e
def escudo(k):
    p = [(-0.075, 0.075), (-0.060, 0.092), (0.060, 0.092), (0.075, 0.075), (0.075, -0.02), (0.058, -0.062), (0.026, -0.088), (0, -0.108), (-0.026, -0.088), (-0.058, -0.062), (-0.075, -0.02)]
    return [(x * k, (h + 0.008) * k - 0.008) for x, h in p]
placa('caja', HIE, escudo(1.12), yf + 0.004, yf - 0.010, Zb - 0.125, 0.003)
placa('caja', ORO, escudo(0.90), yf - 0.008, yf - 0.017, Zb - 0.125, 0.0035)
placa('caja', HIE, escudo(0.60), yf - 0.015, yf - 0.021, Zb - 0.125, 0.002)
oj = [(math.cos(a) * 0.0125, 0.012 + math.sin(a) * 0.0125) for a in [math.radians(d) for d in range(-60, 241, 25)]] + [(-0.0125, -0.036), (0.0125, -0.036)]
placa('caja', NEG, oj, yf - 0.018, yf - 0.0225, Zb - 0.130, 0.0)
for x, h in ((-0.052, 0.066), (0.052, 0.066), (0, -0.080)): remache('caja', ORO, (x, yf - 0.018, Zb - 0.125 + h), (0, -1, 0), 0.008)

# tapa: duelas curvas, testeros, flejes que siguen a los de abajo y aldaba. Se modela con la boca en z=0 y se sube
ND = 9; gr = 0.024
for i in range(ND):
    a0 = math.pi * i / ND + 0.0022; a1 = math.pi * (i + 1) / ND - 0.0022
    arco('tapa', MAD, -W / 2 + 0.002, W / 2 - 0.002, RT - gr, RT, a0, a1, 3, 0.004, 0.004)
for s in (-1, 1):       # testeros: tablas recortadas a media luna
    for k in range(3):
        z0 = 0.245 * k / 3 + 0.0015; z1 = 0.245 * (k + 1) / 3 - 0.0015; n = 5; R = RT - gr - 0.001
        def y(z): return math.sqrt(max(0.0, 1 - (z / (R * APL)) ** 2)) * R
        z1 = min(z1, R * APL - 0.002)
        co = [(-y(z0 + (z1 - z0) * i / n), z0 + (z1 - z0) * i / n) for i in range(n + 1)]; co += [(-a, b) for a, b in co[::-1]]
        bm = bmesh.new(); xa = s * (W / 2 - 0.004); xb = s * (W / 2 - 0.026)
        a = [bm.verts.new((xa, q, h)) for q, h in co]; b = [bm.verts.new((xb, q, h)) for q, h in co]
        bm.faces.new(a); bm.faces.new(b[::-1])
        for i in range(len(co)): bm.faces.new((a[i], b[i], b[(i + 1) % len(co)], a[(i + 1) % len(co)]))
        alta(bm, 'tapa', MAD, 0.003, eje='y')
for x, w in ((XF[0], wf), (XF[1], wf), (-W / 2 + 0.030, 0.072), (W / 2 - 0.030, 0.072)):
    arco('tapa', HIE, x - w / 2, x + w / 2, RT - 0.003, RT + e + 0.002, 0.0, math.pi, 20, 0.002)
    for k in range(1, 8):
        a = math.pi * k / 8; r = RT + e + 0.001
        remache('tapa', ORO, (x, -math.cos(a) * r, math.sin(a) * r * APL), Vector((0, -math.cos(a) * APL, math.sin(a))).normalized())
for s in (-1, 1):       # canto del testero
    arco('tapa', HIE, s * W / 2 - 0.006, s * W / 2 + 0.006, RT - 0.052, RT + 0.004, 0.0, math.pi, 20, 0.002)
    for k in range(1, 6):
        a = math.pi * k / 6; r = RT - 0.026
        remache('tapa', ORO, (s * (W / 2 + 0.006), -math.cos(a) * r, math.sin(a) * r * APL), (s, 0, 0), 0.0095)
    bloque('tapa', HIE, (0, s * (RT + e / 2), 0.021), (W + 0.012, e + 0.002, 0.040), 0.0022)
    bloque('tapa', HIE, (s * (W / 2 + 0.003), 0, 0.021), (e + 0.002, D + 0.010, 0.040), 0.0022)
    # bisagras detrás
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.013, radius2=0.013, depth=0.075)
    bm.transform(Matrix.Rotation(math.pi / 2, 4, 'Y')); bmesh.ops.translate(bm, verts=bm.verts, vec=(XF[0] * s, RT + 0.016, 0.0)); alta(bm, 'tapa', HIE, 0.002)
# aldaba: baja de la tapa sobre la cerradura
bloque('tapa', HIE, (0, -RT - e - 0.004, 0.045), (0.074, 0.012, 0.100), 0.0035)
bloque('tapa', ORO, (0, -RT - e - 0.0105, 0.046), (0.044, 0.007, 0.066), 0.003)
bloque('tapa', HIE, (0, -RT - e - 0.017, -0.030), (0.052, 0.013, 0.075), 0.004)
remache('tapa', ORO, (0, -RT - e - 0.0235, -0.045), (0, -1, 0), 0.012)
for h in (0.020, 0.072): remache('tapa', ORO, (0, -RT - e - 0.0135, h), (0, -1, 0), 0.009)

# monedas: montón que asoma del cofre
def moneda(c, n, r):
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=r, radius2=r, depth=0.006)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.normal_update()
    ab = [f for f in bm.faces if len(f.verts) > 4 and f.normal.z < 0]; bmesh.ops.delete(bm, geom=ab, context='FACES_ONLY')      # la de abajo no se ve
    ca = [f for f in bm.faces if len(f.verts) > 4]
    bmesh.ops.inset_individual(bm, faces=ca, thickness=r * 0.16, depth=-0.0014)
    bm.transform(Vector((0, 0, 1)).rotation_difference(Vector(n).normalized()).to_matrix().to_4x4()); bmesh.ops.translate(bm, verts=bm.verts, vec=Vector(c)); alta(bm, 'monedas', ORO)
def alto(x, y): return Zb - 0.105 + 0.115 * math.exp(-((x / 0.27) ** 2 + (y / 0.17) ** 2)) + 0.012 * math.sin(x * 23) * math.cos(y * 31)
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=22, y_segments=14, size=0.5)
for v in bm.verts:
    v.co = Vector((v.co.x * (W - 2 * g - 0.004), v.co.y * (D - 2 * g - 0.004), 0)); v.co.z = alto(v.co.x, v.co.y) - 0.012
alta(bm, 'monedas', ORO)
for _ in range(215):
    x = random.uniform(-0.41, 0.41); y = random.uniform(-0.225, 0.225)
    if random.random() < 0.2: x *= 0.6; y *= 0.6
    moneda((x, y, alto(x, y) + random.uniform(-0.006, 0.006)), (random.gauss(x * 0.9, 0.22), random.gauss(y * 1.2, 0.22), 1), random.uniform(0.024, 0.029))

def junta(n):
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in piezas[n]: o.select_set(True)
    bpy.context.view_layer.objects.active = piezas[n][0]; bpy.ops.object.join()
    o = bpy.context.object; o.name = n; o.data.name = n; return o
OB = {n: junta(n) for n in piezas}
OB['tapa'].data.transform(Matrix.Translation((0, 0, Zb + 0.003)))
for n, o in OB.items(): print('TRI', n, sum(len(p.vertices) - 2 for p in o.data.polygons))

# ------------------------------------------------------------------ desplegado y cocido
sc.render.engine = 'CYCLES'; sc.cycles.samples = MU; sc.cycles.device = 'CPU'
for o in bpy.context.selected_objects: o.select_set(False)
for o in OB.values(): o.select_set(True)
bpy.context.view_layer.objects.active = OB['caja']
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0015, area_weight=0.0)
bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=0.002, rotate=True)
bpy.ops.object.mode_set(mode='OBJECT')
if 'solo_malla' in A: sys.exit()
T = 2048
def cuece(n, tipo, **k):
    im = bpy.data.images.new(n, T, T, float_buffer=False); im.colorspace_settings.name = 'sRGB' if n == 'c' else 'Non-Color'
    for m in MATS:
        q = m.node_tree.nodes.get('coc') or m.node_tree.nodes.new('ShaderNodeTexImage'); q.name = 'coc'; q.image = im; m.node_tree.nodes.active = q
    bpy.ops.object.bake(type=tipo, margin=6, use_clear=True, **k)
    im.filepath_raw = os.path.join(RAIZ, 'assets/cofre', n + '.png'); im.file_format = 'PNG'; im.save(); print('COCIDO', n)
hides = OB['tapa']
cuece('n', 'NORMAL')
cuece('r', 'ROUGHNESS')
cuece('ao', 'AO')
# color y metal: como emisión (el difuso de un metal sale negro)
for modo in ('c', 'm'):
    for m in MATS:
        t = m.node_tree; b = t.nodes['Principled BSDF']; s = t.nodes['Material Output'].inputs[0]
        em = t.nodes.get('emi') or t.nodes.new('ShaderNodeEmission'); em.name = 'emi'
        for l in list(em.inputs[0].links): t.links.remove(l)
        if modo == 'c':
            l = b.inputs['Base Color'].links
            if l: t.links.new(l[0].from_socket, em.inputs[0])
            else: em.inputs[0].default_value = b.inputs['Base Color'].default_value
        else: v = b.inputs['Metallic'].default_value; em.inputs[0].default_value = (v, v, v, 1)
        t.links.new(em.outputs[0], s)
    cuece(modo, 'EMIT')
# un solo material al exportar (las texturas las pone el juego)
fin = bpy.data.materials.new('cofre')
for n, o in OB.items():
    o.data.materials.clear(); o.data.materials.append(fin)
    for p in o.data.polygons: p.material_index = 0
    o.data.attributes.remove(o.data.attributes['tabla']); o.data.attributes.remove(o.data.attributes['veta'])
P = Vector((0, RT + 0.016, Zb + 0.003))
OB['tapa'].data.transform(Matrix.Translation(-P)); OB['tapa'].location = P
bpy.ops.export_scene.gltf(filepath=os.path.join(RAIZ, 'assets/cofre/cofre.glb'), export_format='GLB', export_materials='NONE', use_selection=True, export_tangents=False, export_yup=True)
print('LISTO')
