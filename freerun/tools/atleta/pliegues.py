"""Pliegues de uso sobre la camiseta ya simulada: tirantez en diagonal desde la axila, bolsas en la cintura y arrugas de manga.
   blender -b --python pliegues.py -- <entrada.blend> <salida.blend>
Se modelan en la geometría (malla fina y malla del juego), siempre hacia fuera para no meterse en el cuerpo."""
import bpy, sys, math, numpy as np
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
CEN = np.array([0, -.028])
def liso(r, n=3):      # contorno sin esquinas: solo las ondas largas y con los dos lados iguales
    f = np.fft.rfft(r); f[n + 1:] = 0; return np.fft.irfft(f, len(r))
def contorno(Q, n=72):
    """Radio del contorno convexo de los puntos Q (x, y) visto desde el centro, por ángulo."""
    a = np.arange(n) / n * math.tau; d = np.stack([np.cos(a), np.sin(a)], 1); Q = Q - CEN; h = (Q @ d.T).max(0); D = d @ d.T
    return np.where(D > .05, h[None, :] / np.maximum(D, .05), 9).min(1)
def cae(P):
    """Del pecho y los omóplatos a la cadera en una sola curva; de ahí al bajo, a plomo. Sección ovalada, sin caja."""
    cu = np.array([v[:] for v in V_])[np.array(ok)]; pv = np.array([v.co[:] for v in pa.data.vertices]); C = np.concatenate([cu, pv]); C = C[(C[:, 2] > .88) & (C[:, 2] < 1.02) & (abs(C[:, 0]) < .225)]
    n = 72; ab = contorno(C[:, :2]) + .020; ab = np.maximum(liso(ab), ab - .004)
    z = P[:, 2]; m = (abs(P[:, 0]) < .262); q = P[m & (abs(z - 1.27) < .02)]; ar = liso(contorno(q[:, :2]) - .004)
    e = P[:, :2] - CEN; r = np.linalg.norm(e, axis=1); t = np.mod(np.arctan2(e[:, 1], e[:, 0]) / math.tau * n, n); g = lambda R: np.interp(t, np.arange(n + 1), np.append(R, R[0]))
    u = np.clip((1.27 - z) / (1.27 - .96), 0, 1); u = u * (1.35 - .35 * u) / 1.0; u = np.clip(u, 0, 1); ob = g(ar) * (1 - u) + g(ab) * u
    w = st(1.29, 1.17, z) * m; k = np.where(w > 0, 1 + (ob / np.maximum(r, 1e-4) - 1) * w * .92, 1); P = P.copy(); c = np.exp(-((z - 1.105) / .095) ** 2) * m; P[:, 0] = CEN[0] + e[:, 0] * k * (1 - .055 * c); P[:, 1] = CEN[1] + e[:, 1] * k * (1 - .035 * c); return P      # cintura apenas insinuada
def entalla(P):
    P = P.copy(); sg = np.sign(P[:, 0]); Q = P * np.stack([sg, np.ones(len(P)), np.ones(len(P))], 1)
    r = Q - HO; t = r @ EJ; e = r - t[:, None] * EJ; l = np.linalg.norm(e, axis=1); w = np.maximum(st(.222, .305, Q[:, 0]), st(.07, .19, t) * st(.238, .272, Q[:, 0]))      # manga
    l2 = np.where(l > .052, .052 + .030 * (1 - np.exp(-(l - .052) * .7 / .030)), l); l2 = l + (l2 - l) * w      # boca de unos 40 cm: el brazo mide 31
    Q = Q + e * ((l2 / np.maximum(l, 1e-6)) - 1)[:, None]
    c = np.exp(-((Q[:, 2] - 1.085) / .165) ** 2) * (1 - st(.225, .27, Q[:, 0]))      # cintura
    Q[:, 0] *= 1 - .030 * c; Q[:, 1] = -.030 + (Q[:, 1] + .030) * (1 - .025 * c)
    # la sisa sube: el patrón la dejaba 22 cm por debajo de la axila; una camiseta holgada la lleva a unos 6, en V marcada
    wx = st(.175, .228, Q[:, 0]) * (1 - st(.258, .305, Q[:, 0])); Q[:, 2] += (np.interp(Q[:, 2], [0, .98, 1.215, 1.30, 1.54, 3], [0, .98, 1.385, 1.415, 1.54, 3]) - Q[:, 2]) * wx
    Q[:, 0] *= sg; Q = cae(Q); return Q
def aparta(P, d=.013):
    """La tela cuelga del pecho y de los omóplatos sin calcarlos."""
    P = P.copy()
    Dm = d * (1 - .85 * st(1.44, 1.56, P[:, 2]) * st(.22, .10, abs(P[:, 0])))      # el escote lo sujeta el cuello
    for i, q in enumerate(P):
        d = Dm[i]; h, n, *_ = CUE.find_nearest(Vector(q), .06)
        if h is not None and (Vector(q) - h).dot(n) < d: P[i] = np.array(h + n * d)
        if q[2] < 1.09:      # y por fuera del pantalón
            h, n, *_ = PAN.find_nearest(Vector(P[i]), .06)
            if h is not None and (Vector(P[i]) - h).dot(n) < .007: P[i] = np.array(h + n * .007)
    return P
# caída del algodón grueso: columnas largas que nacen en el pecho o el omóplato y se abren hasta el bajo
# (x arriba, z donde nace, x en el bajo, anchura abajo, altura abajo)
COL = {-1: [(-.150, 1.30, -.172, .030, .0085), (-.088, 1.27, -.098, .024, .0065), (-.020, 1.16, -.012, .034, .0045), (.070, 1.29, .078, .026, .0080), (.140, 1.25, .160, .028, .0070)],
       1: [(-.140, 1.33, -.158, .030, .0070), (-.062, 1.20, -.066, .036, .0040), (.052, 1.24, .060, .034, .0045), (.146, 1.31, .165, .028, .0075)]}
def columnas(P, my):
    x, y, z = P.T; h = np.zeros(len(P))
    for cara, L in COL.items():
        for x0, z0, x1, w, k in L:
            T = np.clip((z0 - z) / (z0 - .87), 0, 1); e = x - (x0 + (x1 - x0) * T + .006 * np.sin(T * 4 + x0 * 40)); w_ = w * (.55 + .45 * T)
            a = w_ * np.where(e * x0 > 0, 1.3, .8)      # una ladera más tendida que la otra
            h += 1.6 * k * (np.exp(-(e / a) ** 2) - .30 * np.exp(-((np.abs(e) - 1.9 * w_) / w_) ** 2)) * st(.0, .75, T) * st(-.02, .05, cara * (y - my))
    return h * st(.235, .205, abs(x))
def alto(P):
    x, y, z = P.T; h = np.zeros(len(P)); u = np.stack([x, z], 1); my = np.median(y[abs(x) < .1])
    for cara, a, b, c, w, k in F:
        d = b - a; l = np.linalg.norm(d); d = d / l; n = np.array([-d[1], d[0]]); q = u - a; t = q @ d / l; T = np.clip(t, 0, 1); e = q @ n - c * np.sin(np.pi * T) * np.sign(a[0]) * np.sign(n[0] or 1)
        e = np.hypot(e, (t - T) * l) * np.sign(e); w_ = w * (1.0 + .6 * T)      # nace estrecho en la costura y se abre
        perfil = np.exp(-(e / np.where(e > 0, w_ * .75, w_ * 1.35)) ** 2) - .35 * np.exp(-((e - 2.0 * w_) / w_) ** 2)      # cresta con una cara más viva y su valle
        h += .72 * k * (.55 if cara < 0 else .30) * st(1.12, 1.22, z) * perfil * st(-.08, .42, T) * st(1.0, .45, T) * st(.0, .05, cara * (y - my) + .03)
    h *= st(.262, .235, abs(x))      # las del torso no pasan a la manga
    m = abs(x) > .235; s = abs(x) - .235; f = np.arctan2(z - (1.42 - .9 * s), y - my)
    for i, (z0, inc, w, k) in enumerate([(.030, .030, .011, .008), (.062, -.026, .012, .009), (.098, .034, .011, .007)]):
        for sg in (1, -1): e = s - z0 - .006 * sg - inc * np.sin(f + .7 * i + .5 * sg); h += .5 * (np.sign(x) == sg) * m * k * np.exp(-(e / w) ** 2) * (.45 + .55 * np.sin(f * 1.0 + 1.9 * i + sg) ** 2)
    return h * st(1.50, 1.42, z) + columnas(P, my)
o = bpy.data.objects["camiseta"]; lo = bpy.data.objects["camiseta_lo"]; me = o.data
for u in (o, lo):
    me = u.data; P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", P); P = P.reshape(-1, 3); N = np.empty(P.size); me.vertices.foreach_get("normal", N); N = N.reshape(-1, 3)
    E = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2); g = np.bincount(E.ravel(), minlength=len(P))[:, None]
    EB = E[np.bincount([l.edge_index for l in me.loops], minlength=len(E)) < 2]; lib = np.zeros(len(P), bool); lib[EB.ravel()] = True; gb = np.maximum(np.bincount(EB.ravel(), minlength=len(P)), 1)[:, None]
    m = (st(.875, .92, P[:, 2]) * ~lib)[:, None]      # la tela blanda deja un rizado fino que parece pana: se plancha sin tocar los pliegues grandes
    def alisa(P, n, m, orla=True):
        for _ in range(n):
            S = np.zeros_like(P); np.add.at(S, E[:, 0], P[E[:, 1]]); np.add.at(S, E[:, 1], P[E[:, 0]]); P = P + (S / g - P) * .5 * m
            if not orla: continue
            B_ = np.zeros_like(P); np.add.at(B_, EB[:, 0], P[EB[:, 1]]); np.add.at(B_, EB[:, 1], P[EB[:, 0]]); P[lib] += ((B_ / gb - P) * .5)[lib]      # los bordes se alisan a lo largo
        return P
    P0 = P.copy(); fina = u is o; P = alisa(P, 14 if fina else 4, m); P = entalla(P)
    ax = np.exp(-(((abs(P[:, 0]) - .245) / .055) ** 2 + ((P[:, 2] - 1.33) / .11) ** 2))[:, None] * ~lib[:, None]      # la sisa, sin picos
    P = alisa(P, 60 if fina else 16, ax)
    for _ in range(3): P = alisa(aparta(P), 8 if fina else 2, m)
    P = aparta(P, .006); P = alisa(P, 10 if fina else 3, np.maximum(.25 + .75 * st(.93, .87, P[:, 2]), 1.0 * (ax[:, 0] > .15))[:, None] * ~lib[:, None]); P = alisa(P, 30 if fina else 8, ax); me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)
    tor = (st(1.36, 1.24, P[:, 2]) * (abs(P[:, 0]) < .23 + .04 * st(1.20, 1.12, P[:, 2])) * ~lib)[:, None]; P = alisa(P, 90 if fina else 24, tor); me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)      # fuera los fruncidos horizontales
    for _ in range(12):      # picos sueltos de la sisa
        S = np.zeros_like(P); np.add.at(S, E[:, 0], P[E[:, 1]]); np.add.at(S, E[:, 1], P[E[:, 0]]); D = S / g - P; q = np.linalg.norm(D, axis=1); P = P + D * (.8 * st(.0006, .0016, q) * ~lib)[:, None]
    P = alisa(P, 12 if fina else 3, ax); me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)
    # bajo la manga: tela tensa de la axila al borde, sin panza ni costura rugosa
    X = np.abs(P[:, 0]); jz = HO[2] + (X - HO[0]) * EJ[2] / EJ[0]; bajo = st(.205, .235, X) * st(.02, -.03, P[:, 2] - jz) * st(1.26, 1.33, P[:, 2])
    P = alisa(P, 110 if fina else 30, (np.maximum(bajo, ax[:, 0] * .6) * ~lib)[:, None], False); me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)
    for i in np.nonzero(bajo > .05)[0]:      # y siempre por fuera del cuerpo
        h, n, *_ = CUE.find_nearest(Vector(P[i]), .05)
        if h is not None and (Vector(P[i]) - h).dot(n) < .005: P[i] = np.array(h + n * .005)
    P = alisa(P, 6 if fina else 2, (bajo * ~lib)[:, None], False); me.vertices.foreach_set('co', P.ravel()); me.update()
    # el escote vuelve a su contorno: el alisado de bordes lo encogía y lo subía por el cuello
    ES = P0[lib & (P0[:, 2] > 1.5)]; dd = np.full(len(P), 9.0); c_ = np.nonzero(P0[:, 2] > 1.48)[0]; dd[c_] = np.linalg.norm(P0[c_][:, None] - ES[None], axis=2).min(1)
    we = (1 - st(.004, .05, dd))[:, None]; P = P + (P0 - P) * we; me.vertices.foreach_set('co', P.ravel()); me.update(); me.vertices.foreach_get('normal', N := np.empty(P.size)); N = N.reshape(-1, 3)
    H = alto(P); me.vertices.foreach_set("co", (P + N * np.maximum(H, -.004)[:, None]).ravel()); me.update(); print("PLIEGUES", u.name, len(P), "máx mm", round(H.max() * 1000, 1))
bpy.ops.wm.save_as_mainfile(filepath=B)
