# VOR: modelado por piezas (altura 100 u., mira hacia -Y, Z arriba). Se ejecuta con Blender:
#   blender -b --python tools/vor/modelo.py -- <carpeta del proyecto>
# Salida: assets/vor/vor.glb (cuerpo) y assets/vor/filamentos.bin (cintas de energía, las monta tools/vor/cocer.gd)
import bpy, sys, numpy as np
from math import pi, tau
P = sys.argv[sys.argv.index("--") + 1]
R = np.random.default_rng(417)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
nor = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=P + "/assets/characters/athlete_real.glb")
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
hum = [o for o in bpy.data.objects if o.type == 'MESH' and any(m and m.name.startswith('Human.body') for m in o.data.materials)][0]

# ------------------------------------------------------------------ manos (malla anatómica con pose propia)
BN = [b.name for b in arm.data.bones]
HEAD = {b.name: np.array(b.head_local) for b in arm.data.bones}
TAIL = {b.name: np.array(b.tail_local) for b in arm.data.bones}
gi = {g.index: g.name for g in hum.vertex_groups}
me = hum.data
V0 = np.array([v.co for v in me.vertices])
W = np.zeros((len(V0), len(BN)))
for v in me.vertices:
    for g in v.groups:
        if gi[g.group] in BN: W[v.index, BN.index(gi[g.group])] += g.weight
W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
MANO = [i for i, n in enumerate(BN) if n.endswith('_l') and any(k in n for k in ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb'))]
ANTE = BN.index('lowerarm_l')
sel = (W[:, MANO].sum(1) + W[:, ANTE]) > 0.5
idx = -np.ones(len(V0), int); idx[sel] = np.arange(sel.sum())
CARAS = [[int(idx[i]) for i in p.vertices] for p in me.polygons if all(sel[i] for i in p.vertices)]
Vh, Wh = V0[sel], W[sel]
for n in BN:
    if n.endswith('_l') and any(k in n for k in ('index', 'middle', 'ring', 'pinky', 'thumb')) and not 'meta' in n:
        w = Wh[:, BN.index(n)][:, None]; d = nor(TAIL[n] - HEAD[n]); q = Vh - HEAD[n]; Vh = Vh - w * .15 * (q - d * (q @ d)[:, None])
wr = HEAD['hand_l']; F0 = nor(HEAD['middle_01_l'] - wr)
L0 = nor(HEAD['pinky_01_l'] - HEAD['index_01_l'])
P0 = nor(np.cross(F0, L0)); P0 = P0 if P0[2] < 0 else -P0
AX = nor(np.cross(F0, P0))                      # flexionar lleva la yema hacia la palma
ESC = 22.5 / 0.2

def rot(ax, a):
    x, y, z = ax; c, s = np.cos(a), np.sin(a); C = 1 - c
    return np.array([[c+x*x*C, x*y*C-z*s, x*z*C+y*s], [y*x*C+z*s, c+y*y*C, y*z*C-x*s], [z*x*C-y*s, z*y*C+x*s, c+z*z*C]])

def pose(flex, abre, pulgar, dobla=0.):
    """flex: grados por dedo [nudillo, media, punta]; abre: separación lateral; pulgar: [oposición, media, punta]"""
    T = {}
    I4 = np.eye(4)
    for i, n in enumerate(BN): T[n] = I4
    def gira(par, piv, M, largo=None):
        A = np.eye(4); A[:3, :3] = M; A[:3, 3] = piv - M @ piv
        return par @ A
    mano = gira(I4, wr, rot(AX, np.radians(dobla))); T['hand_l'] = mano            # flexión de muñeca
    for d in ('index', 'middle', 'ring', 'pinky'):
        par = mano
        for k in range(3):
            n = "%s_0%d_l" % (d, k + 1); dr = nor(TAIL[n] - HEAD[n])
            ej = nor(AX - dr * (AX @ dr))
            M = rot(ej, np.radians(flex[d][k]))
            if k == 0: M = rot(P0, np.radians(abre[d])) @ M
            # dedos algo más largos que los humanos
            E3 = np.eye(3) + 0.16 * np.outer(dr, dr)
            par = gira(par, HEAD[n], M @ E3) if k == 2 else gira(par, HEAD[n], M)
            T[n] = par
    par = mano
    for k in range(3):
        n = "thumb_0%d_l" % (k + 1); dr = nor(TAIL[n] - HEAD[n])
        ej = nor(np.cross(dr, P0)) if k == 0 else nor(np.cross(dr, nor(P0 + 0.7 * L0)))
        par = gira(par, HEAD[n], rot(ej, np.radians(pulgar[k]))); T[n] = par
    M = np.stack([T[n] for n in BN])
    H = np.c_[Vh, np.ones(len(Vh))]
    return np.einsum('vb,bij,vj->vi', Wh, M, H)[:, :3]

def coloca(V, F, Pn, muneca, espejo):
    F = nor(np.array(F, float)); Pn = np.array(Pn, float); Pn = nor(Pn - F * (F @ Pn))
    A = np.stack([F0, P0, np.cross(F0, P0)], 1); s = -1.0 if espejo else 1.0
    B = np.stack([F, Pn, s * np.cross(F, Pn)], 1)
    q = (V - wr) @ A
    # antebrazo más largo y fino, para que se pierda dentro de la manga
    q = q * ESC
    return q @ B.T + np.array(muneca, float)

AB = dict(index=-6, middle=-1, ring=4, pinky=10)
OPEN = dict(index=[4, 16, 9], middle=[9, 20, 11], ring=[14, 24, 13], pinky=[18, 26, 13])
OPEN2 = dict(index=[7, 18, 10], middle=[12, 22, 12], ring=[17, 26, 14], pinky=[21, 28, 14])
MUN = {-1: (-57., -24., 61.), 1: (60., -18., 57.)}
CODO = {-1: (-34., -5., 53.), 1: (35., -3., 52.)}
HOM = {-1: (-13., 0., 74.), 1: (13., 0., 74.)}
FD = {s: nor(np.array(MUN[s]) - np.array(CODO[s])) for s in (-1, 1)}
PN = {-1: (0.30, -0.42, 1.0), 1: (-0.30, -0.50, 1.0)}

def malla(n, V, C, uv=None, col=None, uv2=None, keys=None, suave=True):
    m = bpy.data.meshes.new(n); m.from_pydata([tuple(p) for p in V], [], C)
    lo = np.zeros(len(m.loops), int); m.loops.foreach_get("vertex_index", lo)
    if uv is not None:
        l = m.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", np.asarray(uv, float)[lo].ravel())
    if uv2 is not None:
        l = m.uv_layers.new(name="UV2"); l.data.foreach_set("uv", np.asarray(uv2, float)[lo].ravel())
    if col is not None:
        a = m.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); a.data.foreach_set("color", np.asarray(col, float).ravel()); m.color_attributes.active_color = a
    m.polygons.foreach_set("use_smooth", [suave] * len(m.polygons)); m.update()
    o = bpy.data.objects.new(n, m); bpy.context.scene.collection.objects.link(o)
    mt = bpy.data.materials.new("vor_" + n); m.materials.append(mt)
    if keys:
        o.shape_key_add(name="Basis")
        for kn, kv in keys.items():
            k = o.shape_key_add(name=kn); k.data.foreach_set("co", np.asarray(kv, float).ravel())
    return o

info = {}
for s in (-1, 1):
    f, ab, pu = (OPEN if s > 0 else OPEN2), AB, ([-12, 6, 5] if s > 0 else [-9, 8, 6])
    cerr = {k: [v[0] + 7, v[1] + 9, v[2] + 6] for k, v in f.items()}
    onda = {k: [v[0] + d, v[1] + d * .8, v[2] + d * .5] for (k, v), d in zip(f.items(), (-12, -4, 5, 12))}
    abre = {k: [v[0] - 16, v[1] - 16, v[2] - 9] for k, v in f.items()}
    g = lambda *a: coloca(pose(*a), FD[s], PN[s], MUN[s], s < 0)
    MU = 3. if s > 0 else 5.
    B = g(f, ab, pu, MU)
    K = dict(cierra=g(cerr, ab, [pu[0] + 6, pu[1] + 5, pu[2]], MU), onda=g({k: [x * .5 + y * .5 for x, y in zip(onda[k], f[k])] for k in f}, ab, [pu[0] - 2, pu[1], pu[2]], MU), abre=g({k: [v[0] - 8, v[1] - 9, v[2] - 5] for k, v in f.items()}, {k: v * 1.4 for k, v in ab.items()}, [pu[0] - 6, pu[1] - 3, pu[2]], MU), dobla=g(f, ab, pu, MU + 12))
    # UV: x a lo largo del brazo hacia los dedos, y alrededor
    q = (B - np.array(MUN[s])) @ np.stack([FD[s], nor(np.array(PN[s])), np.cross(FD[s], nor(np.array(PN[s])))], 1)
    uv = np.c_[np.arctan2(q[:, 2], q[:, 1]) / tau + .5, q[:, 0] / 15.]
    C = CARAS if s > 0 else [c[::-1] for c in CARAS]
    malla("mano_der" if s < 0 else "mano_izq", B, C, uv, np.c_[np.ones(len(B)), np.zeros(len(B)), np.ones(len(B)), np.ones(len(B))], keys=K)
    pal = B[(Wh[:, BN.index('hand_l')] > .6)].mean(0); knu = B[Wh[:, BN.index('middle_01_l')] > .6].mean(0)
    n = nor(np.array(PN[s]) - FD[s] * (FD[s] @ np.array(PN[s])))
    info[s] = dict(palma=pal * .35 + knu * .65, n=n)
    print("mano", s, "largo", np.linalg.norm(B[Wh[:, BN.index('middle_03_l')] > .5] - np.array(MUN[s]), axis=1).max())
for o in list(bpy.data.objects):
    if not o.name.startswith("mano_"): bpy.data.objects.remove(o, do_unlink=True)

# ------------------------------------------------------------------ telas
def ruido1(n, k, sem):                                       # ruido periódico suave en u
    r = np.random.default_rng(sem); a = r.normal(size=k) / np.arange(1, k + 1) ** .5; f = r.uniform(0, tau, k)
    return lambda u: sum(a[i] * np.sin(tau * (i + 1) * u + f[i]) for i in range(k)) / 1.6

def pliegues(u, v, ks, sem, per=True):
    """Crestas redondas y valles marcados que nacen juntos arriba y se abren al bajar (0..1)."""
    r = np.random.default_rng(sem); H = 0; tot = 0
    w = ruido1(0, 4, sem + 1); w2 = ruido1(0, 5, sem + 2)
    U = u + .018 * w(u) * ss(0, .6, v) + .012 * w2(u) * np.sin(v * 5 + 3 * u * tau)
    for i, k in enumerate(ks):
        m = .55 + .45 * np.sin(tau * (u * (2 + i) + r.uniform()) + v * 2.2)
        s = np.abs(np.sin(pi * k * U + r.uniform(0, pi) + (0.5 * np.sin(v * 4 + i * 2 + u * tau * (i + 1))) * ss(0, 1, v)))
        a = 1 / (1 + i * .85); H = H + a * m * (s ** .75); tot += a
    return H / tot

def rejilla(nu, nv, cierra=True):
    u = np.linspace(0, 1, nu + 1); v = np.linspace(0, 1, nv + 1)
    U, Vv = np.meshgrid(u, v); C = []
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i; C.append((a, a + 1, a + nu + 2, a + nu + 1))
    return U.ravel(), Vv.ravel(), C

def interp(z, tab): t = np.array(tab, float); return np.interp(z, t[:, 0], t[:, 1])
def suaviza(tab, n=200):
    t = np.array(tab, float); x = np.linspace(0, 1, n); y = np.interp(x, t[:, 0], t[:, 1])
    k = np.hanning(25); k /= k.sum(); y2 = np.convolve(np.pad(y, 12, mode='reflect', reflect_type='odd'), k, 'valid'); return lambda q: np.interp(q, x, y2)
Zt = lambda v: 82 - 100 * v
Ax = suaviza([(0, 6), (.05, 12), (.12, 17), (.25, 17.5), (.42, 18.5), (.6, 25), (.78, 37), (.9, 49), (1, 64)])
Ay = suaviza([(0, 5), (.05, 7.5), (.12, 10), (.25, 10.8), (.42, 12), (.6, 17), (.78, 26), (.9, 35), (1, 47)])

def tunica(u, v, extra=0., ks=(11, 23, 41), sem=5, amp=1.):
    th = tau * u                                             # u=0 delante
    h = pliegues(u, v, ks, sem)
    a = amp * (0.7 + 3.2 * v + 5.5 * v ** 2)
    r = 1 + 0 * u
    x = np.sin(th) * (Ax(v) + extra); y = -np.cos(th) * (Ay(v) + extra)
    n = nor(np.c_[np.sin(th) / np.maximum(Ax(v), 1), -np.cos(th) / np.maximum(Ay(v), 1), 0 * th])
    lejos = 1 + .10 * ruido1(0, 5, sem + 9)(u) * ss(.45, 1, v)
    p = np.c_[x * lejos, y * lejos, Zt(v)] + n * ((h - .45) * a * 1.5)[:, None]
    p[:, 2] -= 0
    return p, h

def col(h, v, brazo=None, borde=None):
    return np.c_[h, v, np.zeros_like(h) if brazo is None else brazo, np.ones_like(h) if borde is None else borde]

U, Vv, C = rejilla(224, 120); p, h = tunica(U, Vv, 0, sem=5, amp=.8)
malla("tunica", p, C, np.c_[U * 6, Vv * 1.4], col(h, Vv))
# manto exterior abierto por delante
def manto(U, Vv):
    hueco = .045 + .085 * ss(.0, .5, Vv) + .05 * ss(.5, 1, Vv) + .008 * np.sin(Vv * 13)
    u = hueco + (1 - 2 * hueco) * U
    p, h = tunica(u, Vv, 0, ks=(9, 19, 37), sem=23, amp=1.05)
    borde = np.minimum(U, 1 - U)
    ex = 1.6 + 5.5 * Vv ** 1.5
    n = nor(np.c_[np.sin(tau * u), -np.cos(tau * u), 0 * u])
    p = p + n * (ex * ss(0, .02, borde) + 0.4 + 2.2 * np.exp(-((borde - .012) / .012) ** 2) * Vv)[:, None]
    return p, h, borde
U, Vv, C = rejilla(224, 110); p, h, b = manto(U, Vv)
malla("manto", p, C, np.c_[U * 6 + .3, Vv * 1.4], col(h, Vv, None, ss(0, .05, b)))

# mangas: el paño abraza el brazo por arriba y cuelga hasta la base
BOCA = .60                                                     # la bocamanga queda al 60 % del antebrazo
def camino(s, t):
    a, b, c = (np.array(q[s]) for q in (HOM, CODO, MUN)); c = b + (c - b) * BOCA
    t = t[:, None]; q = np.where(t < .5, a + (b - a) * t * 2, b + (c - b) * (t * 2 - 1))
    bz = (1 - t) ** 2 * a + 2 * t * (1 - t) * (2 * b - (a + c) / 2) + t ** 2 * c      # pasa por el codo
    return .55 * q + .45 * bz
def manga(s, U, Vv, extra=0.):
    t = Vv                                                     # Vv: hombro→muñeca ; U: vuelta (0 = arriba)
    c = camino(s, t); d = nor(camino(s, np.minimum(t + .01, 1.01)) - camino(s, t - .01))
    up = np.array([0, 0, 1.]); lat = nor(np.cross(d, up)); arr = nor(np.cross(lat, d))
    th = tau * U; r = 8.4 - 1.4 * ss(0, .5, t) + 1.2 * ss(.8, 1, t)
    cu = np.sin(th); cv = np.cos(th); baja = np.clip(-cv, 0, 1)
    D = 7 + 24 * ss(.05, .75, t) + 22 * ss(.55, 1, t) ** 1.5
    hang = ss(0, 1, baja) ** 1.15
    h = pliegues((t * .9 + .05 + .04 * np.sin(3 * hang)), hang, (9, 17, 33), 40 + s)
    h2 = pliegues(U, t, (7, 15, 27), 60 + s)
    hh = h * hang + h2 * (1 - hang)
    ancho = r * (1 - .52 * hang) + (hh - .45) * (1.2 + 6.0 * hang)
    p = c + lat * (cu * ancho)[:, None] + arr * (np.clip(cv, 0, 1) * r + (hh - .4) * 1.0 * (1 - hang))[:, None]
    vuelo = np.c_[0 * t + s * 1.0, 0 * t + .15, 0 * t] * (7 * hang ** 2 * t)[:, None]
    p = p + np.c_[0 * t, 0 * t, -hang * D * (1 + .12 * np.sin(t * 17 + s) * hang)] - vuelo * .35
    p = p + np.sign(cu)[:, None] * lat * extra
    return p, hh, hang
for s in (-1, 1):
    U, Vv, C = rejilla(120, 130); p, h, g = manga(s, U, Vv)
    malla("manga_der" if s < 0 else "manga_izq", p, C, np.c_[Vv * 3.2 * 1.2, g * 1.2 + (1 - g) * U * .2], col(h, np.maximum(g, .15 * Vv), Vv, 1 - ss(.93, 1, Vv) * .0 - ss(.9, 1, g)))

# esclavina deshilachada sobre los hombros
def esclav(U, Vv, k):
    th = tau * U; s = Vv
    h = pliegues(U, s, (13, 27, 49), 80 + k)
    lx = 3.6 + (24 - 6 * k) * s; ly = 3.6 + (12.5 - 2.5 * k) * s ** .85
    lado = np.abs(np.sin(th))
    z = 88.5 + .8 * k - (14.5 - 2.5 * k) * s ** .82 * (.9 + .1 * lado) - (5.5 - k) * s ** 3 * (1 - lado) + 1.6 * np.sin(s * pi) * lado
    p = np.c_[np.sin(th) * lx, -np.cos(th) * ly, z]
    n = nor(np.c_[np.sin(th) * .7, -np.cos(th) * .8, 0 * th + .7])
    p = p + n * ((h - .4) * (.7 + 4.2 * s))[:, None] + n * (1.6 + .5 * k)
    p[:, 2] += 2.4 * ss(.8, 1, s) * (ruido1(0, 9, 3 + k)(U))
    return p, h
for k in (0, 1):
    U, Vv, C = rejilla(200, 34); p, h = esclav(U, Vv, k)
    malla("esclavina_%d" % k, p, C, np.c_[U * 7 + k * .37, Vv * .55], col(h, Vv, None, 1 - ss(.62, 1., Vv)))

# cabeza: óvalo oscuro sin rostro y velo que cae a los hombros
CAB = np.array([0, -2.6, 100.])
U, Vv, C = rejilla(72, 48); th = tau * U; ph = pi * Vv
rx = 4.0 * np.sin(ph) ** .92 * (1 - .50 * ss(.38, 1, Vv)) * (1 + .06 * np.sin(ph)); ry = 4.9 * np.sin(ph) ** .92 * (1 - .22 * ss(.5, 1, Vv))
cara = np.clip(np.cos(th), 0, 1)
p = np.c_[np.sin(th) * rx, -np.cos(th) * ry * (1 - .10 * cara ** 2 * np.sin(ph)), 7.2 * np.cos(ph)]
p[:, 1] += -1.0 * ss(.5, 1, Vv)
malla("cabeza", p + CAB, C, np.c_[U, Vv], col(0 * U + .5, Vv))
U, Vv, C = rejilla(160, 56)
def velo(U, Vv):
    th = tau * U; v = Vv; h = pliegues(U, v, (11, 23, 43), 120)
    # capucha: abraza la nuca y deja libre la cara
    a = suaviza([(0, .5), (.07, 2.9), (.2, 4.6), (.4, 4.7), (.6, 4.3), (.8, 8.5), (1, 17)])(v)
    b = suaviza([(0, .5), (.07, 3.4), (.2, 5.4), (.4, 5.4), (.6, 4.9), (.8, 6.6), (1, 11)])(v)
    z = suaviza([(0, 8.9), (.08, 8.2), (.22, 4.5), (.42, -3), (.62, -8.5), (.8, -12), (1, -16.5)])(v)
    fr0 = np.minimum(U, 1 - U)                                # la tela solo nace en la nuca; por delante y arriba, hebras sueltas
    frente = np.clip((1 - ss(.10, .30, fr0 - .05 * ss(.5, .9, v))) * (1 - ss(.55, .74, v)) + (1 - ss(.10, .42, v)) * .9, 0, 1)
    p = np.c_[np.sin(th) * a, -np.cos(th) * b + 1.0 - 1.0 * v, z] + CAB
    n = nor(np.c_[np.sin(th), -np.cos(th), .2 + 0 * th]); p = p + n * ((h - .4) * (.35 + 2.0 * v ** 1.5))[:, None]
    return p, h, frente
p, h, fr = velo(U, Vv)
malla("velo", p, C, np.c_[U * 6, Vv * .8], np.c_[h, Vv, 0 * h, 1 - fr])

# jirones de tela que se desprenden y flotan
def tira(p0, dir0, L, an, sem, n=22, sube=.3):
    r = np.random.default_rng(sem); t = np.linspace(0, 1, n); q = [np.array(p0, float)]; d = nor(np.array(dir0, float))
    f = r.uniform(0, tau, 3); ej = nor(r.normal(size=3))
    for i in range(1, n):
        dd = d + .55 * np.array([np.sin(3 * t[i] * 2 + f[0]) * d[1], np.sin(2.6 * t[i] * 2 + f[1]) * .5, np.sin(3.4 * t[i] * 2 + f[2]) * .7 + sube * t[i]])
        q.append(q[-1] + nor(dd) * L / n)
    q = np.array(q); tg = nor(np.gradient(q, axis=0)); la = nor(np.cross(tg, ej)); tw = t * r.uniform(-2, 2)
    no = np.cross(tg, la); la = la * np.cos(tw)[:, None] + no * np.sin(tw)[:, None]
    w = an * (np.sin(np.clip(t * 1.05 + .12, 0, 1) * pi) ** .7 * (1 - t) ** .5 + .02)
    return q, la * w[:, None], t
VV, CC, UU, KK = [], [], [], []
def pon(q, l, t, brazo, sem):
    b = len(VV) and sum(len(x) for x in VV); n = len(q)
    no = nor(np.cross(np.gradient(q, axis=0), l)) * np.linalg.norm(l, axis=1, keepdims=True) * .45
    for x, d in ((-1, 0), (0, 1), (1, 0)): pass
    VV.append(np.stack([q - l, q + no, q + l], 1).reshape(-1, 3))
    for i in range(n - 1):
        for k in (0, 1): CC.append((b + i * 3 + k, b + i * 3 + k + 1, b + i * 3 + k + 4, b + i * 3 + k + 3))
    UU.append(np.stack([np.stack([0 * t + x * .5 + sem * .37, t * .9], 1) for x in (0, .5, 1)], 1).reshape(-1, 2))
    KK.append(np.stack([np.stack([0 * t + hh, t, 0 * t + brazo, 1 - t * .8], 1) for hh in (.2, .9, .2)], 1).reshape(-1, 4))
for i in range(64):                                           # hombros
    u = (i + R.uniform()) / 64; q, _ = esclav(np.array([u]), np.array([.93]), 0); th = tau * u
    pon(*tira(q[0], (np.sin(th) * 1.3, -np.cos(th) * .7, -.35 + R.uniform(-.2, .5)), R.uniform(7, 19), R.uniform(.5, 1.5), i, sube=R.uniform(-.2, .8)), 0, i)
for s in (-1, 1):                                             # mangas y bajos
    for i in range(26):
        v = R.uniform(.25, 1); u = .5 + R.uniform(-.06, .06); q, _, _ = manga(s, np.array([u]), np.array([v]))
        pon(*tira(q[0], (s * R.uniform(.1, 1), R.uniform(-.4, .4), -1), R.uniform(9, 24), R.uniform(.6, 1.7), 100 + i + 50 * s, sube=R.uniform(.2, 1.2)), float(v), i)
for i in range(46):
    u = R.uniform(.1, .9); v = R.uniform(.5, .85); q, _, _ = manto(np.array([u]), np.array([v])); th = tau * u
    pon(*tira(q[0], (np.sin(th), -np.cos(th) * .8, -.7), R.uniform(14, 34), R.uniform(1.0, 2.6), 300 + i, sube=R.uniform(.2, 1.2)), 0, i)
malla("jirones", np.concatenate(VV), CC, np.concatenate(UU), np.concatenate(KK))

# ------------------------------------------------------------------ anillos con relieve (banda biselada, marcas y nodos)
def une(L):
    V, C, n = [], [], 0
    for v, c in L: V.append(v); C += [tuple(i + n for i in q) for q in c]; n += len(v)
    return np.concatenate(V), C
def aro(r, w, g, n=160, a0=0, a1=tau):
    a = np.linspace(a0, a1, n + 1); pf = [(-w, -g * .3), (-w * .6, -g), (w * .6, -g), (w, -g * .3), (w * .5, g), (-w * .5, g)]
    V = np.array([[(r + x) * np.cos(t), y, (r + x) * np.sin(t)] for t in a for x, y in pf]); m = len(pf)
    return V, [(i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k) for i in range(n) for k in range(m)]
def barra(a, b, w, g):
    a, b = np.array(a, float), np.array(b, float); d = nor(b - a); l = np.array([-d[2], 0, d[0]]) * w; y = np.array([0, g, 0])
    V = np.array([a - l - y, a + l - y, a + l + y, a - l + y, b - l - y, b + l - y, b + l + y, b - l + y])
    return V, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
def pol(r, a): return np.array([r * np.cos(a), 0, r * np.sin(a)])
def mueve(m, c): return m[0] + np.array(c), m[1]
def signo(r, a, t, k):
    """Símbolos geométricos abstractos (nada nórdico): polígonos, círculos y cruces."""
    c = pol(r, a); L = []; n = [3, 4, 6, 24, 24, 5][k % 6]
    pts = [c + pol(t, a + tau * i / n) for i in range(n + 1)]
    L += [barra(pts[i], pts[i + 1], t * .07, t * .07) for i in range(n)]
    if k % 3 == 0: L.append(barra(c - pol(t * 1.5, a), c + pol(t * 1.5, a), t * .06, t * .06))
    if k % 3 == 1: L += [mueve(aro(t * .45, t * .07, t * .07, 20), c)]
    if k % 3 == 2: L += [barra(c, pts[i], t * .05, t * .05) for i in range(0, n, max(1, n // 4))]
    return L
def anillo(nom, radios, marcas=(), signos=(), nodos=(), radiales=(), centro=(0, 0, 0)):
    L = [aro(r, w, w, max(64, int(r * 5))) for r, w in radios]
    for r0, r1, n, w in marcas: L += [barra(pol(r0, tau * i / n), pol(r1, tau * i / n), w, w) for i in range(n)]
    for r, n, t in signos: L += sum([signo(r, tau * (i + .5) / n, t, i) for i in range(n)], [])
    for r, a, t in nodos: L += [mueve(aro(t, t * .06, t * .06, 40), pol(r, a)), mueve(aro(t * .66, t * .045, t * .045, 36), pol(r, a)), mueve(aro(t * .3, t * .09, t * .09, 24), pol(r, a))] + [barra(pol(r, a) + pol(t * .3, b), pol(r, a) + pol(t, b), t * .03, t * .03) for b in np.arange(4) * pi / 2]
    for r0, r1, a, w in radiales: L.append(barra(pol(r0, a), pol(r1, a), w, w))
    V, C = une(L); o = malla(nom, V, C, np.c_[np.arctan2(V[:, 2], V[:, 0]) / tau, np.linalg.norm(V, axis=1) / 45], suave=False); o.location = centro; return o
HAL = (0, 9., 96.5)
anillo("anillo_0", [(17, .16), (18.4, .07)], [(17, 18.4, 72, .035)], [(20.2, 12, .9)], centro=HAL)
anillo("anillo_1", [(23.5, .1), (26.5, .2), (27.2, .06)], [(26.5, 27.9, 120, .035)], [(25., 18, .8)], [(26.5, pi * .30, 1.5), (26.5, pi * .79, 1.3), (26.5, pi * 1.4, 1.2)], centro=HAL)
anillo("anillo_2", [(32.5, .1), (35, .24), (36, .07)], [(32.5, 33.4, 48, .05)], [(33.9, 24, .62)], [(35, 0, 3.2), (35, pi, 3.2)], [(17, 41.5, a, .05) for a in np.arange(12) * pi / 6], centro=HAL)
anillo("anillo_3", [(41.5, .16), (43, .09)], [(41.5, 43, 180, .04), (43, 44.6, 36, .07)], [], [(42.2, pi * .17, 1.9), (42.2, pi * .83, 1.9), (42.2, pi * .62, 1.3)], centro=HAL)
PEC = np.array([0, -14.6, 63.])
anillo("pecho_0", [(2.6, .10), (3.3, .05)], [(2.6, 3.3, 24, .035)], centro=PEC)
anillo("pecho_1", [(4.6, .06), (5.6, .13)], [(4.6, 5.6, 36, .03)], [(5.1, 12, .3)], centro=PEC + [0, .25, 0])
anillo("pecho_2", [(7.4, .13), (8.2, .06)], [(7.4, 8.2, 60, .03)], [(6.6, 16, .42)], [(8.2, i * pi / 2, .8) for i in range(4)], centro=PEC + [0, .5, 0])
anillo("pecho_3", [(10.2, .15), (11, .05)], [(10.2, 11, 90, .03)], [(9.3, 20, .4)], [], [(2.6, 11, a, .035) for a in np.arange(8) * pi / 4], centro=PEC + [0, .75, 0])

# ------------------------------------------------------------------ filamentos (cintas que miran a cámara)
F = []                                                        # (puntos, ancho, tipo, vaivén, brazo, brillo)
def fil(q, w, tipo=0, va=1., br=0., lum=1.): F.append((np.asarray(q, float), w, tipo, va, br, lum))
c0 = CAB + np.array([0, 1.0, .8])
for i in range(330):                                          # corona: llamas finas
    a = R.uniform(-.28 * pi, 1.28 * pi); at = R.uniform(-.55, .75); L = R.gamma(4, 1.0) * (1.6 + 1.2 * np.exp(-((a - pi / 2) / .9) ** 2)) + 2.0
    d = np.array([np.cos(a), at, np.sin(a)]); d = nor(d); p0 = c0 + d * np.array([4.6, 5.0, 7.0]); t = np.linspace(0, 1, 20)
    la = nor(np.cross(d, [0, 1, 0]) + R.normal(size=3) * .2); f = R.uniform(0, tau); g = R.uniform(.5, 1.6)
    q = p0 + d * (L * t)[:, None] + la * (g * np.sin(t * R.uniform(3, 6.5) + f) * t ** .8 - g * np.sin(f) * 0)[:, None] * 1.1 + np.array([0, .25, .35]) * (L * t ** 2 * R.uniform(-.2, .6))[:, None]
    fil(q, .05 + R.gamma(1.7, .07), 1, .7, 0, R.uniform(.5, 1.3))
for i in range(190):                                          # cabellera de luz: del cráneo a los hombros
    u = R.uniform(.09, .91); v = np.linspace(R.uniform(.05, .35), R.uniform(.75, 1), 26); q, h, _ = velo(np.clip(u + .02 * np.sin(v * 5 + i), .001, .999), v)
    th = tau * u; n = np.array([np.sin(th), -np.cos(th), .25]); q = q + n * (.35 + 1.2 * (v - v[0]) ** 2 * R.uniform(0, 1.6))[:, None]
    fil(q, R.uniform(.05, .15), 0, .35, 0, R.uniform(.5, 1.3))
for i in range(130):                                          # hombros
    u = R.uniform(0, 1); v = np.linspace(R.uniform(0, .3), 1, 24); q, h = esclav((u + .015 * np.sin(v * 6 + i)) % 1, v, 0)
    th = tau * u; L = R.uniform(4, 22) * (R.uniform() < .6); d = np.array([np.sin(th) * 1.2, -np.cos(th) * .6, -.45 + .9 * R.uniform()])
    q = q + np.array([0, 0, .5]); t = np.linspace(0, 1, 16)[1:]
    q = np.r_[q, q[-1] + d * (L * t)[:, None] + np.array([0, 0, 1]) * (np.sin(t * 5 + i) * L * .12)[:, None]]
    fil(q, R.uniform(.09, .24), 0, .8, 0, R.uniform(.5, 1.2))
for i in range(200):                                          # manto y túnica, siguiendo los pliegues
    v = np.linspace(R.uniform(.04, .4), R.uniform(.7, 1), 44)
    if i % 4 == 0: q, h = tunica(R.uniform(-.09, .09) + .012 * np.sin(v * 6 + i), v, 0, sem=5, amp=.8); n = nor(np.c_[q[:, :2], 0 * v])
    else:
        u = np.clip((R.uniform(0, .35) if i % 2 else 1 - R.uniform(0, .35)) + .012 * np.sin(v * 6 + i), 0, 1); q, h, _ = manto(u, v); n = nor(np.c_[q[:, :2], 0 * v])
    q = q + n * (.5 + 9 * R.uniform(0, 1) ** 3 * ss(.5, 1, v))[:, None]
    fil(q, .05 + R.gamma(1.6, .055) * (2 if i % 13 == 0 else 1), 0, .7, 0, R.uniform(.3, 1.1))
for s in (-1, 1):
    for i in range(85):                                       # mangas
        t0 = R.uniform(.12, .97); k = np.linspace(0, 1, 30); lado = R.choice([-1, 1]); u = .5 + lado * (.5 - k * R.uniform(.30, .49))
        q, h, g = manga(s, u % 1, np.clip(t0 + .06 * np.sin(k * 3 + i) * k, 0, 1), .45)
        q = q + np.array([s * .8, -.3, -.5]) * (R.uniform(0, 14) * ss(.55, 1, k) * (R.uniform() < .5))[:, None]
        fil(q, .04 + R.gamma(1.6, .05), 0, .7, float(t0), R.uniform(.35, 1.1))
    for i in range(26):                                       # a lo largo del brazo hasta la mano
        k = np.linspace(R.uniform(.0, .4), 1, 40); u = R.uniform(-.2, .2) + .1 * np.sin(k * 5 + i); q, h, g = manga(s, u % 1, k, .1)
        fil(q + [0, 0, .35], R.uniform(.09, .24), 0, .4, -1 - k[0], R.uniform(.6, 1.3))
    m = np.array(MUN[s])
    for i in range(16):                                       # vueltas de energía sueltas alrededor del antebrazo
        k = np.linspace(0, 1, 46); c = camino(s, .45 + .5 * k); f = R.uniform(0, tau); r = R.uniform(7, 15) * np.sin(k * pi) ** .5 + 3
        a = f + k * R.uniform(3, 8); q = c + np.c_[np.cos(a) * r * .5, np.cos(a) * r * .7, np.sin(a) * r]
        fil(q, R.uniform(.07, .2), 0, 1.2, .9, R.uniform(.35, .9))
for i in range(60):                                           # corrientes largas que barren la base
    a = R.uniform(-.75 * pi, .75 * pi) ; k = np.linspace(0, 1, 60); r = 16 + 62 * k ** 1.3; z = 34 * (1 - k) ** 1.6 - 6 + 5 * np.sin(k * 7 + i) + R.uniform(-3, 9)
    aa = a + .5 * np.sin(k * R.uniform(2, 4) + i) * R.choice([-1, 1]); fil(np.c_[np.sin(aa) * r * 1.15, -np.cos(aa) * r * .85, z], R.uniform(.05, .22), 0, 2., 0, R.uniform(.2, .7))
k = np.linspace(0, 1, 40)                                     # haz vertical y línea que baja del núcleo
fil(np.c_[0 * k, 0 * k - 2.2, 106.8 + 260 * k], .8, 3, 0, 0, 1.6); fil(np.c_[0 * k, 0 * k - 2.2, 106.8 + 260 * k], .35, 3, 0, 0, 4.)
v = np.linspace(.2, 1, 50); q, h = tunica(0 * v, v, 0, sem=5, amp=.8); fil(q + [0, -1.2, 0], .32, 3, .3, 0, 2.2)
fil(np.c_[0 * k, -12.5 - 3.0 * k, 90 - 25 * k], .22, 3, 0, 0, 1.6); fil(np.c_[0 * k, CAB[1] - 5.2 * np.sin(np.clip(.03 + k * .9, 0, 1) * pi) ** .92, CAB[2] + 7.05 * np.cos((.03 + k * .9) * pi)], .11, 3, 0, 0, .8)
n = [len(f[0]) for f in F]; print("filamentos", len(F), "tramos", sum(n))
with open(P + "/assets/vor/filamentos.bin", "wb") as o:
    o.write(np.array([len(F)], '<i4').tobytes())
    for q, w, tp, va, br, lum in F:
        g = np.c_[q[:, 0], q[:, 2], -q[:, 1]]                 # a ejes de Godot
        o.write(np.array([len(g), tp], '<i4').tobytes()); o.write(np.array([w, va, br, lum], '<f4').tobytes()); o.write(g.astype('<f4').tobytes())
import json
gd = lambda q: [round(float(q[0]), 3), round(float(q[2]), 3), round(float(-q[1]), 3)]
json.dump(dict(nucleo=gd(PEC), cabeza=gd(CAB), halo=gd(HAL), hombro_der=gd(HOM[-1]), codo_der=gd(CODO[-1]), muneca_der=gd(MUN[-1]), hombro_izq=gd(HOM[1]), codo_izq=gd(CODO[1]), muneca_izq=gd(MUN[1]), palma_der=gd(info[-1]['palma']), palma_izq=gd(info[1]['palma'])), open(P + "/assets/vor/puntos.json", "w"))
for o in bpy.data.objects:
    if o.type == 'MESH': print(o.name, len(o.data.vertices), len(o.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath="/tmp/vor.blend") if "--guarda" in sys.argv else None
bpy.ops.export_scene.gltf(filepath=P + "/assets/vor/vor.glb", export_format='GLB', export_apply=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_morph=True, export_morph_normal=True, export_animations=False, export_materials='EXPORT', export_yup=True)
