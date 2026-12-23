"""Pliegues de uso sobre la camiseta ya simulada: tirantez en diagonal desde la axila, bolsas en la cintura y arrugas de manga.
   blender -b --python pliegues.py -- <entrada.blend> <salida.blend>
Se modelan en la geometría (malla fina y malla del juego), siempre hacia fuera para no meterse en el cuerpo."""
import bpy, sys, numpy as np
A, B = sys.argv[-2:]; bpy.ops.wm.open_mainfile(filepath=A); az = np.random.default_rng(7)
# (x, z) inicio, (x, z) fin, comba, ancho, alto; a la derecha se repiten con otra medida para que no sean gemelos
DEL = [((.205, 1.335), (.045, 1.215), .018, .013, .009), ((.205, 1.315), (.030, 1.115), .030, .016, .011), ((.205, 1.290), (.085, 1.030), .026, .014, .010), ((.208, 1.250), (.135, .980), .014, .013, .008),
       ((.205, 1.085), (.060, 1.040), -.020, .012, .009), ((.210, 1.045), (.030, .990), -.026, .014, .010), ((.212, .995), (.080, .945), -.018, .012, .008), ((.120, 1.180), (.020, 1.150), -.012, .010, .005)]
TRA = [((.205, 1.350), (.060, 1.255), .020, .014, .010), ((.208, 1.320), (.035, 1.150), .030, .016, .012), ((.208, 1.280), (.100, 1.060), .022, .014, .009),
       ((.205, 1.130), (.045, 1.085), -.030, .013, .010), ((.208, 1.085), (.010, 1.035), -.034, .015, .012), ((.210, 1.035), (.010, .985), -.026, .013, .010), ((.200, .980), (.070, .935), -.016, .012, .007)]
F = []
for cara, L in ((-1, DEL), (1, TRA)):
    for s in (1, -1):
        for a, b, c, w, h in L:
            j = az.normal(0, 1, 7); F.append((cara, np.array([s * a[0], a[1] + .012 * j[0]]), np.array([s * (b[0] + .016 * j[1]), b[1] + .016 * j[2]]), c * (1 + .3 * j[3]), w * (1 + .15 * j[4]), h * np.clip(1 + .28 * j[5], .5, 1.5)))
st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
# --- talla: manga solo un poco suelta y cintura entallada (la simulación sale de un patrón más ancho)
rig = bpy.data.objects["Human.rig"]; hd = lambda n: np.array(rig.matrix_world @ rig.data.bones[n].head_local); HO, CO = hd("upperarm_l"), hd("lowerarm_l"); EJ = (CO - HO) / np.linalg.norm(CO - HO)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
hu = bpy.data.objects["Human"]; g = hu.vertex_groups.get("body"); V_ = [v.co.copy() for v in hu.data.vertices]; ok = [g is None or any(x.group == g.index for x in v.groups) for v in hu.data.vertices]
CUE = BVHTree.FromPolygons(V_, [list(f.vertices) for f in hu.data.polygons if all(ok[i] for i in f.vertices)])
W = A.rsplit("/", 1)[0]
with bpy.data.libraries.load(W + "/pantalon.blend") as (q_, d_): d_.objects = ["pantalon_lo"]
pa = d_.objects[0]; PAN = BVHTree.FromPolygons([v.co.copy() for v in pa.data.vertices], [list(f.vertices) for f in pa.data.polygons])
def entalla(P):
    P = P.copy(); sg = np.sign(P[:, 0]); Q = P * np.stack([sg, np.ones(len(P)), np.ones(len(P))], 1)
    r = Q - HO; t = r @ EJ; e = r - t[:, None] * EJ; l = np.linalg.norm(e, axis=1); w = st(.222, .305, Q[:, 0]); k = 1 - (1 - .30) * w      # manga
    l2 = np.where(l > .058, .058 + (l - .058) * k, l); Q = Q + e * ((l2 / np.maximum(l, 1e-6)) - 1)[:, None]
    c = np.exp(-((Q[:, 2] - 1.085) / .165) ** 2) * (1 - st(.225, .27, Q[:, 0]))      # cintura
    Q[:, 0] *= 1 - .030 * c; Q[:, 1] = -.030 + (Q[:, 1] + .030) * (1 - .025 * c)
    # la espalda cae a plomo desde los omóplatos: ni se mete en la cintura ni se abre en el bajo
    at = st(.0, .06, Q[:, 1]); ab = st(1.26, 1.10, Q[:, 2]); esp = .121 * (1 - .55 * st(.13, .235, Q[:, 0])); Q[:, 1] = np.where(Q[:, 1] > esp, Q[:, 1] + (esp + (Q[:, 1] - esp) * .25 - Q[:, 1]) * at * ab, Q[:, 1])
    Q[:, 0] *= 1 - .045 * st(1.02, .88, Q[:, 2]) * (Q[:, 0] < .262)
    Q[:, 0] *= sg; return Q
def aparta(P, d=.013):
    """La tela cuelga del pecho y de los omóplatos sin calcarlos."""
    P = P.copy()
    for i, q in enumerate(P):
        if q[2] > 1.53 and abs(q[0]) < .14: continue      # el escote lo sujeta el cuello
        h, n, *_ = CUE.find_nearest(Vector(q), .06)
        if h is not None and (Vector(q) - h).dot(n) < d: P[i] = np.array(h + n * d)
        if q[2] < 1.09:      # y por fuera del pantalón
            h, n, *_ = PAN.find_nearest(Vector(P[i]), .06)
            if h is not None and (Vector(P[i]) - h).dot(n) < .007: P[i] = np.array(h + n * .007)
    return P
def alto(P):
    x, y, z = P.T; h = np.zeros(len(P)); u = np.stack([x, z], 1); my = np.median(y[abs(x) < .1])
    for cara, a, b, c, w, k in F:
        d = b - a; l = np.linalg.norm(d); d = d / l; n = np.array([-d[1], d[0]]); q = u - a; t = q @ d / l; T = np.clip(t, 0, 1); e = q @ n - c * np.sin(np.pi * T) * np.sign(a[0]) * np.sign(n[0] or 1)
        e = np.hypot(e, (t - T) * l) * np.sign(e); w_ = w * (1.0 + .6 * T)      # nace estrecho en la costura y se abre
        perfil = np.exp(-(e / np.where(e > 0, w_ * .75, w_ * 1.35)) ** 2) - .35 * np.exp(-((e - 2.0 * w_) / w_) ** 2)      # cresta con una cara más viva y su valle
        h += .72 * k * perfil * st(-.08, .42, T) * st(1.0, .45, T) * st(.0, .05, cara * (y - my) + .03)
    h *= st(.262, .235, abs(x))      # las del torso no pasan a la manga
    m = abs(x) > .235; s = abs(x) - .235; f = np.arctan2(z - (1.42 - .9 * s), y - my)
    for i, (z0, inc, w, k) in enumerate([(.030, .030, .011, .008), (.062, -.026, .012, .009), (.098, .034, .011, .007)]):
        for sg in (1, -1): e = s - z0 - .006 * sg - inc * np.sin(f + .7 * i + .5 * sg); h += (np.sign(x) == sg) * m * k * np.exp(-(e / w) ** 2) * (.45 + .55 * np.sin(f * 1.0 + 1.9 * i + sg) ** 2)
    h *= np.where(y > my, .55 + .45 * st(.98, 1.12, z), 1)      # atrás, el bajo queda limpio
    return h * st(.858, .90, z) * st(1.50, 1.42, z)
o = bpy.data.objects["camiseta"]; lo = bpy.data.objects["camiseta_lo"]; me = o.data
for u in (o, lo):
    me = u.data; P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3); N = np.empty(P.size); me.vertices.foreach_get("normal", N); N = N.reshape(-1, 3)
    E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2); g = np.bincount(E.ravel(), minlength=len(P))[:, None]
    EB = E[np.bincount([l.edge_index for l in me.loops], minlength=len(E)) < 2]; lib = np.zeros(len(P), bool); lib[EB.ravel()] = True; gb = np.maximum(np.bincount(EB.ravel(), minlength=len(P)), 1)[:, None]
    m = (st(.875, .92, P[:, 2]) * ~lib)[:, None]      # la tela blanda deja un rizado fino que parece pana: se plancha sin tocar los pliegues grandes
    def alisa(P, n, m):
        for _ in range(n):
            S = np.zeros_like(P); np.add.at(S, E[:, 0], P[E[:, 1]]); np.add.at(S, E[:, 1], P[E[:, 0]]); P = P + (S / g - P) * .5 * m
            B_ = np.zeros_like(P); np.add.at(B_, EB[:, 0], P[EB[:, 1]]); np.add.at(B_, EB[:, 1], P[EB[:, 0]]); P[lib] += ((B_ / gb - P) * .5)[lib]      # los bordes se alisan a lo largo
        return P
    fina = u is o; P = alisa(P, 14 if fina else 4, m); P = entalla(P)
    ax = np.exp(-(((abs(P[:, 0]) - .245) / .055) ** 2 + ((P[:, 2] - 1.30) / .085) ** 2))[:, None] * ~lib[:, None]      # la sisa, sin picos
    P = alisa(P, 60 if fina else 16, ax)
    for _ in range(3): P = alisa(aparta(P), 8 if fina else 2, m)
    P = aparta(P, .006); me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)
    H = alto(P); me.vertices.foreach_set("co", (P + N * np.maximum(H, -.002)[:, None]).ravel()); me.update(); print("PLIEGUES", u.name, len(P), "máx mm", round(H.max() * 1000, 1))
bpy.ops.wm.save_as_mainfile(filepath=B)
