#!/usr/bin/env python3
"""El cuerpo de las fusiones en modo dominado y de la súper nova: una figura atlética sin ropa ni rostro, esculpida aquí con piezas de músculo
sobre el esqueleto del atleta (nada descargado).
  python3 tools/formas/cuerpo_energia.py DIR_VOLCADO salida.bin      (DIR_VOLCADO = el de tests/formas/vuelca.gd)
  godot --headless res://tests/formas/cuece.tscn -- --bin=salida.bin --res=res://assets/formas/atleta/cuerpo.res
Por vértice: posición, normal, pesos y seis datos para dibujar la energía: cuatro campos cuyas curvas de nivel recorren los músculos, la distancia al pecho y el surco."""
import sys, json, struct, numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from skimage import measure
import fast_simplification as fs
SRC, SAL = sys.argv[1].rstrip('/') + '/', sys.argv[2]
J = json.load(open(SRC + 'info.json')); H = {k: np.array(v, float) for k, v in J['huesos'].items()}
PASO = .0065
x0, x1, y0, y1, z0, z1 = -.02, .70, -.03, 2.02, -.20, .34
X = np.arange(x0, x1, PASO); Y = np.arange(y0, y1, PASO); Z = np.arange(z0, z1, PASO)
D = np.full((len(X), len(Y), len(Z)), .5, np.float32)
def caja(c, m):
    s = []
    for q, v, k in zip((X, Y, Z), c, m):
        i, j = np.searchsorted(q, [v - k, v + k]); s.append(slice(max(i - 1, 0), min(j + 1, len(q))))
    return tuple(s)
def junta(s, d, k):
    a = D[s]; h = np.clip(.5 + .5 * (a - d) / k, 0, 1); D[s] = a * (1 - h) + d * h - k * h * (1 - h)
def puntos(s): return np.meshgrid(X[s[0]], Y[s[1]], Z[s[2]], indexing='ij', sparse=True)
def elip(c, r, k=.02, gx=0., gz=0., gy=0.):
    c, r = np.array(c, float), np.array(r, float); s = caja(c, np.full(3, r.max() + .05)); x, y, z = puntos(s); x, y, z = x - c[0], y - c[1], z - c[2]
    if gz: x, y = x * np.cos(gz) + y * np.sin(gz), -x * np.sin(gz) + y * np.cos(gz)
    if gx: y, z = y * np.cos(gx) + z * np.sin(gx), -y * np.sin(gx) + z * np.cos(gx)
    if gy: x, z = x * np.cos(gy) + z * np.sin(gy), -x * np.sin(gy) + z * np.cos(gy)
    q = np.sqrt((x / r[0]) ** 2 + (y / r[1]) ** 2 + (z / r[2]) ** 2); g = np.sqrt((x / r[0] ** 2) ** 2 + (y / r[1] ** 2) ** 2 + (z / r[2] ** 2) ** 2)
    junta(s, (q * (q - 1) / np.maximum(g, 1e-4)).astype(np.float32), k)
def huso(a, b, r, k=.014, r0=.25, r1=.25, medio=.45, plano=1., dir=(0, 0, 1)):
    """Músculo: grueso en medio, afinado en los tendones. plano < 1 lo aplasta en la dirección dir."""
    a, b = np.array(a, float), np.array(b, float); s = caja((a + b) / 2, np.abs(b - a) / 2 + r + .05); x, y, z = puntos(s); u = b - a; L = np.linalg.norm(u); u /= L
    px, py, pz = x - a[0], y - a[1], z - a[2]; t = np.clip((px * u[0] + py * u[1] + pz * u[2]) / L, 0, 1)
    v = np.where(t < medio, t / medio * .5, .5 + (t - medio) / (1 - medio) * .5); f = np.sin(np.pi * v)
    rr = r * np.maximum(f ** .75, np.where(t < .5, r0, r1))
    ex, ey, ez = px - u[0] * t * L, py - u[1] * t * L, pz - u[2] * t * L
    n = np.array(dir, float); n -= (n @ u) * u; n /= np.linalg.norm(n); q = ex * n[0] + ey * n[1] + ez * n[2]
    junta(s, (np.sqrt(np.maximum(ex ** 2 + ey ** 2 + ez ** 2 + (1 / plano ** 2 - 1) * q ** 2, 0)) - rr).astype(np.float32), k)
def cono(a, b, ra, rb, k=.02): 
    a, b = np.array(a, float), np.array(b, float); s = caja((a + b) / 2, np.abs(b - a) / 2 + max(ra, rb) + .05); x, y, z = puntos(s); u = b - a; L2 = u @ u
    t = np.clip(((x - a[0]) * u[0] + (y - a[1]) * u[1] + (z - a[2]) * u[2]) / L2, 0, 1)
    junta(s, (np.sqrt((x - a[0] - u[0] * t) ** 2 + (y - a[1] - u[1] * t) ** 2 + (z - a[2] - u[2] * t) ** 2) - (ra + (rb - ra) * t)).astype(np.float32), k)

# ---------- tronco ----------
elip((0, 1.40, -.006), (.172, .215, .108)); elip((0, 1.18, .004), (.138, .17, .088), .05); elip((0, 1.035, 0), (.140, .100, .092), .05)
huso((.185, 1.53, -.030), (.085, 1.12, -.045), .074, .018, .45, .25, .30, .60)                                 # dorsal: la V de la espalda
elip((.088, 1.462, .050), (.100, .082, .050), .02, gz=-.18, gy=.30)                                             # pectoral: placa en abanico del esternón al brazo
for q0, q1, r in (((.014, 1.540, .074), (.225, 1.560, .034), .034), ((.014, 1.490, .088), (.225, 1.540, .036), .038), ((.016, 1.435, .088), (.222, 1.515, .034), .038)): huso(q0, q1, r, .016, .55, .4, .42, .62, (0, 0, 1))
huso((.022, 1.402, .086), (.165, 1.440, .060), .026, .012, .7, .5, .45, .7, (0, 0, 1))                         # canto inferior del pectoral
for y, rx, ry, rz, z in [(1.318, .038, .034, .026, .080), (1.250, .040, .034, .026, .079), (1.184, .039, .033, .025, .076)]: elip((.037, y, z), (rx, ry, rz), .007)
huso((.034, 1.160, .074), (.022, 1.005, .078), .038, .012, .8, .5, .35, .55, (0, 0, 1))                         # abdomen bajo
huso((.128, 1.315, .030), (.118, 1.060, .046), .044, .014, .4, .5, .55, .8, (0, 0, 1))                         # oblicuo
huso((.150, 1.115, .030), (.040, .985, .076), .020, .010, .6, .5)                                              # la línea de la cadera
for i in range(4): huso((.118 + .004 * i, 1.392 - .036 * i, .070 - .005 * i), (.166, 1.368 - .036 * i, .006), .019, .008, .35, .35)   # serrato
cono((.030, 1.625, -.004), (.205, 1.565, -.002), .068, .062, .03); huso((.028, 1.70, -.014), (.215, 1.612, -.004), .050, .024, .7, .45, .35); huso((.046, 1.62, -.064), (.032, 1.28, -.090), .056, .016, .6, .25, .35, .55)   # trapecio
elip((.120, 1.500, -.070), (.090, .080, .036), .028, gz=.5); huso((.075, 1.44, -.088), (.205, 1.51, -.045), .034, .020, .4, .4)      # escápula
huso((.036, 1.36, -.086), (.038, 1.06, -.086), .030, .012, .5, .6)                                             # lumbares
cono((0, 1.58, -.002), (0, 1.77, .028), .064, .058, .035); huso((.054, 1.752, .010), (.016, 1.610, .058), .017, .010, .6, .6)      # cuello
huso((.016, 1.604, .062), (.205, 1.618, .034), .013, .010, .9, .8)                                             # clavícula
elip((.076, 1.000, -.064), (.082, .088, .068), .014, gz=-.15)                                                  # glúteo
# ---------- brazo (sigue a sus articulaciones) ----------
ho, co, mu = H['upperarm_l'], H['lowerarm_l'], H['hand_l']; u = (co - ho) / np.linalg.norm(co - ho); ar = np.array([.74, .67, 0.])
B = lambda t, n, z: ho + (co - ho) * t + ar * n + np.array([0, 0, z])
cono((.155, 1.53, 0), ho, .078, .066, .03)                                                                      # el hombro, unido al tronco
elip(B(.16, .016, 0), (.064, .104, .074), .012, gz=.74); huso(B(-.10, .020, .040), B(.56, .012, .026), .044, .009, .6, .2, .42); huso(B(-.10, .020, -.040), B(.54, .012, -.024), .043, .009, .6, .2, .42)   # deltoides, tres cabezas
cono(B(0, 0, 0), B(1, 0, 0), .044, .039); huso(B(.24, .004, .034), B(1.00, .000, .022), .046, .010, .3, .18, .55); huso(B(.16, -.010, -.028), B(.96, .004, -.018), .052, .012, .45, .2, .45); huso(B(.30, -.030, -.006), B(.92, -.010, -.006), .034, .012, .3, .2, .45)     # bíceps y tríceps
a = (mu - co) / np.linalg.norm(mu - co); la = np.cross(a, [0, 1, 0]); la /= np.linalg.norm(la); up = np.cross(la, a)
F = lambda t, n, l: co + (mu - co) * t + up * n + la * l
cono(F(0, 0, 0), F(1, 0, 0), .039, .027); huso(F(-.20, .012, -.014), F(.86, .008, -.006), .044, .014, .25, .2, .40); huso(F(-.10, -.012, .014), F(.86, -.008, .010), .043, .014, .3, .2, .38); huso(F(0, .006, .028), F(.78, .010, .016), .029, .009, .5, .3, .36)
# ---------- pierna ----------
ca, ro, to, pu = H['thigh_l'], H['calf_l'], H['foot_l'], H['ball_l']
T = lambda t, x, z: ca + (ro - ca) * t + np.array([x, 0, z]); G = lambda t, x, z: ro + (to - ro) * t + np.array([x, 0, z])
cono(T(.02, -.012, 0), T(1, 0, 0), .082, .044, .035); huso(T(.02, .002, .056), T(.92, .000, .044), .060, .011, .5, .25, .42); huso(T(.06, .050, .014), T(.93, .032, .024), .060, .011, .5, .2, .44)
huso(T(.40, -.032, .042), T(.99, -.030, .032), .044, .009, .2, .4, .74); huso(T(.04, .006, -.052), T(.97, .018, -.032), .062, .014, .55, .25, .40); huso(T(.08, -.034, -.046), T(.97, -.026, -.030), .052, .011, .5, .25, .42)
huso(T(-.04, -.054, .004), T(.62, -.040, .000), .050, .016, .6, .2, .35); elip(ro + [0, .010, .040], (.029, .036, .021), .010)
cono(G(0, 0, 0), G(1, 0, 0), .040, .029, .02); huso(G(.02, -.024, -.034), G(.66, -.014, -.030), .052, .009, .4, .2, .36); huso(G(.00, .024, -.032), G(.60, .010, -.030), .049, .009, .4, .2, .36)
huso(G(.08, .012, .018), G(.84, -.006, .010), .029, .009, .5, .4, .35); huso(G(.06, .030, -.006), G(.80, .016, -.010), .028, .009, .5, .3, .35); huso(G(.50, 0, -.036), G(1.02, 0, -.034), .018, .010, .8, .9)
elip(to + [.004, .004, .0], (.036, .032, .038), .012); huso(to + [0, -.040, -.036], pu + [.002, .016, .062], .050, .02, .75, .55, .45, .62, (0, 1, 0)); elip(pu + [0, .014, .030], (.044, .020, .055), .014)
# ---------- cabeza: máscara lisa, con ceja y mentón apuntados ----------
elip((0, 1.866, .030), (.079, .100, .100), .02); elip((0, 1.806, .068), (.064, .088, .068), .03); huso((0, 1.84, .120), (0, 1.716, .116), .036, .03, .8, .5, .4); huso((.014, 1.842, .130), (.076, 1.880, .064), .017, .008, .8, .5); huso((.070, 1.83, .030), (.022, 1.722, .105), .020, .012, .7, .7)

D[:] = nd.gaussian_filter(D, .55)
if len(sys.argv) > 3:                                     # vista de escultor: delante, lado y espalda en gris
    from PIL import Image
    C = D[max(np.searchsorted(X, 0), 0):]; C = np.concatenate([C[:0:-1], C], 0); gr = np.gradient(C)
    def vista(eje, inv):
        q = np.flip(C, eje) if inv else C; h = (q < 0).argmax(eje); ok = (q < 0).any(eje); h2 = C.shape[eje] - 1 - h if inv else h
        n = np.stack([np.take_along_axis(a, np.expand_dims(h2, eje), eje).squeeze(eje) for a in gr], -1); n /= np.linalg.norm(n, axis=-1)[..., None] + 1e-9
        v_ = np.zeros(3); v_[eje] = 1 if inv else -1; l = v_ * .55 + np.array([-.45 if eje != 0 else 0, .65, .25 if eje == 0 else 0]); l /= np.linalg.norm(l)
        g_ = np.where(ok, 30 + 215 * np.clip(n @ l, 0, 1) ** 1.1, 12); 
        return (np.rot90(g_) if eje == 2 else np.flipud(g_)).astype(np.uint8)
    A = [vista(2, True), vista(0, True), np.fliplr(vista(2, False))]; h = max(a.shape[0] for a in A)
    im = Image.fromarray(np.concatenate(A, 1)); im.resize((im.width * 3, im.height * 3), Image.BICUBIC).save(sys.argv[3]); 
    if len(sys.argv) > 4: sys.exit()
v, f, _, _ = measure.marching_cubes(D[max(np.searchsorted(X, 0) - 3, 0):], 0, spacing=(PASO,) * 3)
V = v + [X[max(np.searchsorted(X, 0) - 3, 0)], y0, z0]
# mitad izquierda + espejo
def corta(V, F):
    k = (V[F][:, :, 0] > -PASO * .6).all(1); return F[k]
f = corta(V, f); V[:, 0] = np.where(V[:, 0] < PASO * .55, 0, V[:, 0]); us = np.unique(f); m = np.full(len(V), -1); m[us] = np.arange(len(us)); V = V[us]; f = m[f]
n = len(V); esp = np.arange(n) + n; eje = V[:, 0] == 0; esp[eje] = np.where(eje)[0]
V = np.concatenate([V, V * [-1, 1, 1]]); f = np.concatenate([f, esp[f][:, ::-1]]); us = np.unique(f); m = np.full(len(V), -1); m[us] = np.arange(len(us)); V = V[us]; f = m[f]
f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
print('bruto', len(V), len(f))
V, f = fs.simplify(V.astype(np.float32), f.astype(np.int32), target_count=30000); V = V.astype(float)
# manos: las del atleta, con sus dedos
pv = np.fromfile(SRC + 'piel_0.v', '<f4').reshape(-1, 3).astype(float); pi = np.fromfile(SRC + 'piel_0.i', '<i4').reshape(-1, 3)
d = [(pv - H['hand_' + l]) @ ((H['hand_' + l] - H['lowerarm_' + l]) / np.linalg.norm(H['hand_' + l] - H['lowerarm_' + l])) for l in 'lr']
en = ((d[0] > -.030) & (pv[:, 0] > .3)) | ((d[1] > -.030) & (pv[:, 0] < -.3)); hf = pi[en[pi].all(1)]
g, inv = np.unique(np.round(pv, 5), axis=0, return_inverse=True); hf = inv.reshape(-1)[hf]; us = np.unique(hf); m = np.full(len(g), -1); m[us] = np.arange(len(us)); hv, hf = g[us], m[hf]
hv, hf = fs.simplify(hv.astype(np.float32), hf.astype(np.int32), target_count=min(len(hf), 9000)); nb = len(V)
cr = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]); ce = V[f].mean(1); tr = (np.abs(ce[:, 0]) < .1) & (ce[:, 1] > 1.1) & (ce[:, 1] < 1.5)
if np.sum(cr[tr][:, 2] * np.sign(ce[tr][:, 2])) < 0: f = f[:, ::-1]                 # todas las caras hacia fuera
f = np.concatenate([f, hf[:, ::-1] + nb]); V = np.concatenate([V, hv.astype(float)])      # en Godot las caras van al revés
# normales
def normales(V, f):
    N = np.zeros_like(V); c = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]])
    for i in range(3): np.add.at(N, f[:, i], c)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
N = normales(V, f)
# surco entre músculos: cuánto se hunde respecto a sus vecinos
t = cKDTree(V); dd, ii = t.query(V, 14)
Cc = np.concatenate([D[max(np.searchsorted(X, 0), 0) + 1:][::-1], D[max(np.searchsorted(X, 0), 0):]], 0); cx = len(D) - max(np.searchsorted(X, 0), 0) - 1
def lap(sg): return Cc - nd.gaussian_filter(Cc, sg)
q = np.stack([V[:, 0] / PASO + cx, (V[:, 1] - y0) / PASO, (V[:, 2] - z0) / PASO])
surco = nd.map_coordinates(lap(1.5), q, order=1, mode='nearest') * 1.3 + nd.map_coordinates(lap(3.2), q, order=1, mode='nearest') * .55      # sobre la escultura, no sobre los triángulos
es_mano = np.arange(len(V)) >= nb
q = np.percentile(surco[~es_mano], [4, 50, 76, 99]); surco = np.where(surco > q[1], np.clip((surco - q[2]) / (q[3] - q[2]), 0, 1), np.clip((surco - q[1]) / (q[1] - q[0]), -1, 0)); surco[es_mano] = 0
# pesos: los de la ropa y la piel del atleta; los huesos de la tela se suman al hueso del que cuelgan
EN = J['enlaces']; pad = J['padres']
def real(h):
    while h.startswith('tela_') or h.startswith('hombro'): h = pad[h]
    return h
ix = {h: i for i, h in enumerate(EN)}; rem = np.array([ix[real(h)] for h in EN])
PV, PB, PW = [], [], []
for m_ in ('piel_0', 'camiseta_0', 'pantalon_0'):
    q = np.fromfile(SRC + m_ + '.v', '<f4').reshape(-1, 3); b = np.fromfile(SRC + m_ + '.b', '<i4').reshape(-1, 4); w = np.fromfile(SRC + m_ + '.w', '<f4').reshape(-1, 4)
    if m_ == 'camiseta_0': k = np.ones(len(q), bool)
    else: k = np.ones(len(q), bool)
    PV.append(q[k]); PB.append(rem[b[k]]); PW.append(w[k])
PV, PB, PW = np.concatenate(PV), np.concatenate(PB), np.concatenate(PW)
dd, ii = cKDTree(PV).query(V, 24); ww = 1 / (dd + .004) ** 2; M = np.zeros((len(V), len(EN)))
for j in range(24):
    for q in range(4): np.add.at(M, (np.arange(len(V)), PB[ii[:, j], q]), ww[:, j] * PW[ii[:, j], q])
M /= M.sum(1)[:, None]
_, vi = t.query(V, 14); es_mano = np.arange(len(V)) >= len(V) - len(hv)
for _ in range(3): M2 = M[vi].mean(1); M[~es_mano] = M2[~es_mano]
pie = V[:, 1] < .11                                       # los pies, de una pieza con su tobillo y su punta
for l, s in (('l', 1), ('r', -1)):
    k = pie & (V[:, 0] * s > 0); z = np.clip((V[k, 2] - .09) / .07, 0, 1); M[k] = 0; M[k, ix['foot_' + l]] = 1 - z; M[k, ix['ball_' + l]] = z
cabz = V[:, 1] > 1.80; M[cabz] = 0; M[cabz, ix['Head']] = 1
o = np.argsort(-M, 1)[:, :4]; W = np.take_along_axis(M, o, 1); W /= W.sum(1)[:, None]
# campos: cos del ángulo alrededor de cada miembro, girando a lo largo; mezclados entre miembros para que no haya cortes
SEG = [(H['pelvis'] - [0, .12, 0], H['neck_01'], .15, 0)] + [(H['neck_01'], H['Head'] + [0, .16, 0], .08, 1.2)]
for l, s in (('l', 1), ('r', -1)):
    SEG += [(H['upperarm_' + l], H['lowerarm_' + l], .05, .9 * s), (H['lowerarm_' + l], H['hand_' + l], .04, 2.1 * s), (H['hand_' + l], H['hand_' + l] + (H['hand_' + l] - H['lowerarm_' + l]) * .7, .04, 3.0 * s), (H['thigh_' + l], H['calf_' + l], .08, .4 * s), (H['calf_' + l], H['foot_' + l], .05, 1.6 * s)]
F4 = np.zeros((len(V), 4)); SW = np.zeros(len(V)); ds = []
for A_, B_, r, fa in SEG:
    u = B_ - A_; L = np.linalg.norm(u); tt = np.clip((V - A_) @ u / L ** 2, 0, 1); ds.append(np.linalg.norm(V - A_ - tt[:, None] * u, axis=1) / r)
ds = np.array(ds); pe = np.exp(-(ds - ds.min(0)) * 5.0)
for (A_, B_, r, fa), w_ in zip(SEG, pe):
    u = (B_ - A_); L = np.linalg.norm(u); u = u / L; fz_ = np.array([0, 0, 1.]); fz_ -= (fz_ @ u) * u; fz_ /= np.linalg.norm(fz_); s_ = np.cross(u, fz_)
    e = V - A_; h = e @ u; e = e - h[:, None] * u; an = np.arctan2(e @ s_, e @ fz_); rr = np.linalg.norm(e, axis=1); g_ = np.clip(rr / r, .0, 1.)
    for i, (tw, de) in enumerate(((3.2, 0.), (-4.6, 1.1), (8.5, 2.3), (-1.4, 4.0))): F4[:, i] += w_ * g_ * np.cos(an + tw * h + fa + de)
    SW += w_
F4 /= SW[:, None]
# distancia al pecho siguiendo el cuerpo
fase = np.abs(V[:, 1] - 1.40)
for l, s in (('l', 1), ('r', -1)):
    w_ = M[:, [ix[h] for h in EN if h.endswith('_' + l) and h.startswith(('upperarm', 'lowerarm', 'hand', 'thumb', 'index', 'middle', 'ring', 'pinky'))]].sum(1)
    p = .24 + np.linalg.norm(V - H['upperarm_' + l], axis=1); fase = fase * (1 - w_) + p * w_
surco = np.where(es_mano, surco * .6, surco)
print('final', len(V), len(f), 'surco', np.percentile(surco, [5, 50, 95]).round(2))
with open(SAL, 'wb') as o_:
    o_.write(struct.pack('<ii', len(V), len(f)))
    for a_ in (V, N, F4, np.stack([fase / 1.6, surco * .5 + .5, es_mano * 1., V[:, 1] / 2], 1), W): o_.write(a_.astype('<f4').tobytes())
    o_.write(o.astype('<i4').tobytes()); o_.write(f[:, ::-1].astype('<i4').tobytes())
