#!/usr/bin/env python3
"""El cuerpo de las fusiones en modo dominado y de la súper nova: EL DEL PERSONAJE (sus propias mallas: camiseta, pantalón, zapatillas y piel),
aligerado y con los datos para dibujar la energía. Aparte, la cabeza especial de la súper nova, esculpida aquí (máscara y plumas).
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

cono((0, 1.60, -.004), (0, 1.79, .006), .054, .044, .035); huso((.050, 1.755, .006), (.016, 1.640, .050), .014, .010, .6, .6)      # cuello
ca, ro, to, pu = H['thigh_l'], H['calf_l'], H['foot_l'], H['ball_l']
# ---------- cabeza: máscara lisa, ovalada, que se afila hasta el mentón ----------
from scipy.interpolate import PchipInterpolator as PC
SEC = np.array([  # altura, medio ancho, frente, nuca: casco cerrado, mandíbula recta y barbilla en pico
    (1.644, .0015, .100, .095), (1.657, .010, .1060, .080), (1.680, .0235, .1140, .056), (1.704, .0400, .1210, .027), (1.728, .0565, .1260, .001), (1.750, .0680, .1300, -.020), (1.776, .0710, .1300, -.038),
    (1.802, .0705, .1295, -.062), (1.832, .0715, .1270, -.088), (1.862, .0745, .1215, -.102), (1.895, .0745, .1100, -.105), (1.925, .0685, .0930, -.097), (1.950, .0550, .0690, -.078), (1.968, .0360, .0390, -.052), (1.978, .0100, .0060, -.022)])
VIS = np.array([(.0085, 1.8440), (.0600, 1.8800), (.0660, 1.8300), (.0430, 1.7340), (.0085, 1.6740)])      # un lado de la visera, visto de frente
def poli(x_, y_, Q):                                      # distancia con signo a un polígono (dentro, negativa)
    d_ = np.full(np.broadcast(x_, y_).shape, 9.); dn = np.zeros(d_.shape, bool)
    for (ax, ay), (bx, by) in zip(Q, np.roll(Q, -1, 0)):
        ex, ey = bx - ax, by - ay; t_ = np.clip(((x_ - ax) * ex + (y_ - ay) * ey) / (ex * ex + ey * ey), 0, 1); d_ = np.minimum(d_, np.hypot(x_ - ax - t_ * ex, y_ - ay - t_ * ey))
        dn ^= ((ay > y_) != (by > y_)) & (x_ < (bx - ax) * (y_ - ay) / (by - ay + 1e-12) + ax)
    return np.where(dn, -d_, d_)
sc = caja((0, 1.815, .02), (.10, .20, .16)); xs, ys, zs = puntos(sc); yc = np.clip(ys, SEC[0, 0], SEC[-1, 0])
an_, fr_, nu_ = [np.maximum(PC(SEC[:, 0], SEC[:, k_])(yc), -1) for k_ in (1, 2, 3)]; cz = nu_ + .46 * (fr_ - nu_); dz = np.where(zs > cz, fr_ - cz, cz - nu_); px_ = np.where(zs > cz, 1.80, 2.1)
q_ = ((np.abs(xs) / an_) ** px_ + (np.abs(zs - cz) / np.maximum(dz, 1e-4)) ** px_) ** (1 / px_); d_h = (q_ - 1) * np.minimum(an_, dz) * .9 + np.abs(ys - yc)
dv = poli(np.abs(xs), ys, VIS); del_ = np.clip((zs - .035) / .02, 0, 1)
d_h = d_h + np.interp(ys, [1.68, 1.76], [.0018, .0048]) * np.clip(.5 - dv / .004, 0, 1) * del_                                                   # la visera, hundida
d_h = d_h - .0085 * np.clip(1 - np.abs(xs) / .0100, 0, 1) * np.clip((zs - cz) / .03, 0, 1)                  # la cresta nasal: de la coronilla a la barbilla
DH = np.full_like(D, .5); DH[sc] = np.broadcast_to(d_h, D[sc].shape)
junta(sc, np.broadcast_to(d_h, D[sc].shape).astype(np.float32), .006)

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
EN = J['enlaces']; ix = {h: i for i, h in enumerate(EN)}
def normales(V, f):
    N = np.zeros_like(V); c = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]])
    for i in range(3): np.add.at(N, f[:, i], c)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
def limpia(V, f):
    us = np.unique(f); m = np.full(len(V), -1); m[us] = np.arange(len(us)); return V[us], m[f], us
# ---------- el personaje: sus mallas, con menos triángulos pero con sus mismos huesos (también los de la tela) ----------
lee = lambda m_, e_, t_, k_: np.fromfile(SRC + m_ + e_, t_).reshape(-1, k_)
PZ = []; CAB = None
for m_, tri in (('camiseta_0', 13000), ('pantalon_0', 13000), ('zapatillas_0', 5000), ('piel_0', 16000)):
    v0 = lee(m_, '.v', '<f4', 3).astype(float); n0 = lee(m_, '.n', '<f4', 3).astype(float); i0 = lee(m_, '.i', '<i4', 3)[:, ::-1]; b0 = lee(m_, '.b', '<i4', 4); w0 = lee(m_, '.w', '<f4', 4)
    g, inv = np.unique(np.round(v0, 5), axis=0, return_inverse=True); inv = inv.reshape(-1); F0 = inv[i0]; F0 = F0[(F0[:, 0] != F0[:, 1]) & (F0[:, 1] != F0[:, 2]) & (F0[:, 0] != F0[:, 2])]
    trozos = [(F0, tri)]
    if m_ == 'piel_0':
        c_ = g[F0].mean(1); es_cab = (c_[:, 1] > 1.685) & (np.abs(c_[:, 0]) < .15); trozos = [(F0[~es_cab], 11000), (F0[es_cab], 5000)]
    t0 = cKDTree(v0); dd, ii = t0.query(v0, 40); pe = np.exp(-(dd / .014) ** 2); hueco = (((v0[ii] * pe[..., None]).sum(1) / pe.sum(1)[:, None] - v0) * n0).sum(1); hueco = hueco[ii[:, :8]].mean(1)
    for q_, (F1, k_) in enumerate(trozos):
        V1, F1, _ = limpia(g, F1)
        if len(F1) > k_: V1, F1 = fs.simplify(V1.astype(np.float32), F1.astype(np.int32), target_count=k_); V1 = V1.astype(float)
        V1, F1, _ = limpia(V1, F1); _, ce = t0.query(V1); pieza = dict(V=V1, f=F1, N=normales(V1, F1), O=b0[ce], W=w0[ce], h=hueco[ce], mano=np.zeros(len(V1)))
        if np.mean((pieza['N'] * n0[ce]).sum(1)) < 0: pieza['f'] = F1[:, ::-1]; pieza['N'] *= -1
        h_ = pieza['h']; qs = np.percentile(h_, [5, 50, 80, 98.5]); pieza['h'] = np.where(h_ > qs[1], np.clip((h_ - qs[2]) / (qs[3] - qs[2]), 0, 1), np.clip((h_ - qs[1]) / (qs[1] - qs[0] + 1e-9), -1, 0))
        if m_ == 'piel_0' and q_ == 0:
            for l in 'lr': pieza['mano'] = np.maximum(pieza['mano'], np.clip(((V1 - H['hand_' + l]) @ ((H['hand_' + l] - H['lowerarm_' + l]) / np.linalg.norm(H['hand_' + l] - H['lowerarm_' + l])) + .01) / .03, 0, 1) * (V1[:, 0] * (1 if l == 'l' else -1) > 0))
        if m_ == 'piel_0' and q_ == 1: CAB = pieza
        else: PZ.append(pieza)
def une(P):
    n_ = np.cumsum([0] + [len(x['V']) for x in P]); return [np.concatenate([x[k] for x in P]) for k in ('V', 'N', 'O', 'W', 'h', 'mano')] + [np.concatenate([x['f'] + n_[i] for i, x in enumerate(P)])]
Cc = np.concatenate([D[max(np.searchsorted(X, 0), 0) + 1:][::-1], D[max(np.searchsorted(X, 0), 0):]], 0); cx = len(D) - max(np.searchsorted(X, 0), 0) - 1
# ---------- cabeza de la súper nova ----------
jy = np.searchsorted(Y, 1.60); ix0 = cx - 24; Cs = Cc[ix0:cx + 25, jy:, :]; Cz = nd.zoom(Cs, 2, order=3); esc_ = (np.array(Cs.shape) - 1) * PASO / (np.array(Cz.shape) - 1)      # la cabeza, al doble de detalle
v, f, _, _ = measure.marching_cubes(Cz, 0, spacing=tuple(esc_)); VC = v + [-24 * PASO, Y[jy], z0]
VC, f, _ = limpia(VC, f[(VC[f][:, :, 1] > 1.66).all(1)]); VC, f = fs.simplify(VC.astype(np.float32), f.astype(np.int32), target_count=min(18000, len(f) - 1)); VC = VC.astype(float); NC = normales(VC, f)
if np.mean((NC * (VC - [0, VC[:, 1].mean(), .03])).sum(1)) < 0: f = f[:, ::-1]; NC = -NC
def filo(P, Q, r):                                       # cuánto cae cada vértice sobre una línea quebrada
    Q = np.array(Q, float); d_ = np.full(len(P), 9.)
    for a_, b_ in zip(Q[:-1], Q[1:]): u_ = b_ - a_; t_ = np.clip((P - a_) @ u_ / (u_ @ u_), 0, 1); d_ = np.minimum(d_, np.linalg.norm(P - a_ - t_[:, None] * u_, axis=1))
    return d_
AB = np.abs(VC) * [1, 0, 0] + VC * [0, 1, 1]; SUP = cKDTree(AB)
def posa(Q): return AB[SUP.query(np.array(Q, float))[1]]
q0 = curva_ = posa([(.069, 1.812, -.040), (.066, 1.748, -.002), (.050, 1.724, .050), (.029, 1.692, .100), (.003, 1.649, .150)])
hm = np.exp(-(filo(AB, q0, 1) / .0042) ** 2)              # el filo de la mandíbula, encendido hasta la barbilla
hm = np.maximum(hm, np.exp(-(VC[:, 0] / .0030) ** 2) * (VC[:, 2] > .085) * np.interp(VC[:, 1], [1.64, 1.66, 1.84, 1.90, 1.93], [1, 1, 1, .5, 0]))      # la línea que parte la cara, de la ceja a la barbilla
ce = posa([(.006, 1.842, .126), (.030, 1.858, .110), (.056, 1.880, .074)]); hm = np.maximum(hm, .75 * np.exp(-(filo(AB, ce, 1) / .0034) ** 2))
NOV = dict(V=VC, N=NC, f=f, O=np.tile([ix['Head'], ix['neck_01'], 0, 0], (len(VC), 1)), h=hm*1.0, mano=np.zeros(len(VC))); z_ = np.clip((VC[:, 1] - 1.69) / .06, 0, 1); NOV['W'] = np.stack([z_, 1 - z_, 0 * z_, 0 * z_], 1)
# campos: cos del ángulo alrededor de cada miembro, girando a lo largo; mezclados entre miembros para que no haya cortes
SEG = [(H['pelvis'] - [0, .12, 0], H['neck_01'], .15, 0)] + [(H['neck_01'], H['Head'] + [0, .16, 0], .08, 1.2)]
for l, s in (('l', 1), ('r', -1)):
    SEG += [(H['upperarm_' + l], H['lowerarm_' + l], .05, .9 * s), (H['lowerarm_' + l], H['hand_' + l], .04, 2.1 * s), (H['hand_' + l], H['hand_' + l] + (H['hand_' + l] - H['lowerarm_' + l]) * .7, .04, 3.0 * s), (H['thigh_' + l], H['calf_' + l], .08, .4 * s), (H['calf_' + l], H['foot_' + l], .05, 1.6 * s)]
def datos(V, O, W, h, mano):
    F4 = np.zeros((len(V), 4)); SW = np.zeros(len(V)); ds = []
    for A_, B_, r, fa in SEG:
        u = B_ - A_; L = np.linalg.norm(u); tt = np.clip((V - A_) @ u / L ** 2, 0, 1); ds.append(np.linalg.norm(V - A_ - tt[:, None] * u, axis=1) / r)
    ds = np.array(ds); pe = np.exp(-(ds - ds.min(0)) * 5.0)
    for (A_, B_, r, fa), w_ in zip(SEG, pe):
        u = (B_ - A_); L = np.linalg.norm(u); u = u / L; fz_ = np.array([0, 0, 1.]); fz_ -= (fz_ @ u) * u; fz_ /= np.linalg.norm(fz_); s_ = np.cross(u, fz_)
        e = V - A_; al_ = e @ u; e = e - al_[:, None] * u; an = np.arctan2(e @ s_, e @ fz_); rr = np.linalg.norm(e, axis=1); g_ = np.clip(rr / r, .0, 1.)
        for i, (tw, de) in enumerate(((3.2, 0.), (-4.6, 1.1), (8.5, 2.3), (-1.4, 4.0))): F4[:, i] += w_ * g_ * np.cos(an + tw * al_ + fa + de)
        SW += w_
    F4 /= SW[:, None]
    fase = np.abs(V[:, 1] - 1.40); nom = np.array(EN)[O]
    for l in 'lr':
        es = np.char.endswith(nom.astype(str), '_' + l) & np.isin(np.char.partition(nom.astype(str), '_')[..., 0], ['upperarm', 'lowerarm', 'hand', 'thumb', 'index', 'middle', 'ring', 'pinky'])
        w_ = (W * es).sum(1); fase = fase * (1 - w_) + (.24 + np.linalg.norm(V - H['upperarm_' + l], axis=1)) * w_
    return F4, np.stack([fase / 1.6, h * .5 + .5, mano, V[:, 1] / 2], 1)
# ---------- trazos colocados a mano sobre la anatomía (como en la lámina) ----------
gD = np.gradient(Cc, PASO); ses = np.random.default_rng(5)
PV, PN, PO, PW, _, _, _ = une(PZ); t = cKDTree(PV)
def a_piel(P, alto):
    """Lleva cada punto a la superficie de la ropa o la piel del personaje y lo separa `alto` metros"""
    P = P.copy()
    for _ in range(5):
        dd_, ii_ = t.query(P, 10); w_ = 1 / (dd_ + .004) ** 2; w_ /= w_.sum(1)[:, None]; n_ = (PN[ii_] * w_[..., None]).sum(1); n_ /= np.linalg.norm(n_, axis=1)[:, None] + 1e-9; c_ = (PV[ii_] * w_[..., None]).sum(1); P = P - n_ * ((P - c_) * n_).sum(1)[:, None]
    return P + n_ * np.asarray(alto)[:, None]
def curva(Q, n=44):
    Q = np.array(Q, float); d_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1) ** .5)]); t_ = np.linspace(0, d_[-1], n); R = np.zeros((n, 3))
    E = np.concatenate([[2 * Q[0] - Q[1]], Q, [2 * Q[-1] - Q[-2]]]); de = np.concatenate([[d_[0] - (d_[1] - d_[0])], d_, [d_[-1] + d_[-1] - d_[-2]]])
    for j in range(n):
        i_ = min(np.searchsorted(d_, t_[j], 'right') - 1, len(Q) - 2); p_ = E[i_:i_ + 4]; u_ = de[i_:i_ + 4]; x_ = t_[j]      # Catmull-Rom con paso variable
        A1 = [((u_[k + 1] - x_) * p_[k] + (x_ - u_[k]) * p_[k + 1]) / (u_[k + 1] - u_[k]) for k in range(3)]
        B1 = [((u_[k + 2] - x_) * A1[k] + (x_ - u_[k]) * A1[k + 1]) / (u_[k + 2] - u_[k]) for k in range(2)]; R[j] = ((u_[2] - x_) * B1[0] + (x_ - u_[1]) * B1[1]) / (u_[2] - u_[1])
    return R
E_, K_, W_ = H['upperarm_l'], H['lowerarm_l'], H['hand_l']
def br(t_, an, r):                                       # punto alrededor del brazo: 0..1 hombro-codo, 1..2 codo-muñeca
    A_, B_ = (E_, K_) if t_ <= 1 else (K_, W_); f_ = t_ if t_ <= 1 else t_ - 1; u_ = (B_ - A_) / np.linalg.norm(B_ - A_); z_ = np.array([0, 0, 1.]); z_ = z_ - (z_ @ u_) * u_; z_ /= np.linalg.norm(z_); x_ = np.cross(u_, z_); return A_ + (B_ - A_) * f_ + (z_ * np.cos(an) + x_ * np.sin(an)) * r
def pi_(t_, an, r):                                      # alrededor de la pierna: 0..1 cadera-rodilla, 1..2 rodilla-tobillo
    A_, B_ = (ca, ro) if t_ <= 1 else (ro, to); f_ = t_ if t_ <= 1 else t_ - 1; return A_ + (B_ - A_) * f_ + np.array([np.sin(an), 0, np.cos(an)]) * r
h_ = E_ - np.array([.251, 1.568, .022])                  # si el hombro está en otro sitio, los lazos van con él
S_ = lambda x, y, z: tuple(np.array([x, y, z]) + h_)
# [puntos, grosor (m), despegue (m), brillo, violeta]
DOS = [  # en los dos lados
    [[(.052, 1.700, -.020), (.110, 1.660, .010), S_(.200, 1.645, .020), S_(.290, 1.620, .030), S_(.345, 1.540, .050), S_(.325, 1.455, .070), (.225, 1.455, .070)], .0066, .034, 1.05, 0],       # lazo grande del hombro
    [[(.030, 1.690, -.050), (.100, 1.690, -.030), S_(.210, 1.680, .000), S_(.320, 1.635, .015), S_(.385, 1.530, .040), S_(.350, 1.430, .060), (.215, 1.400, .060)], .0052, .046, .95, 0],
    [[(.090, 1.660, -.040), S_(.190, 1.640, -.040), S_(.280, 1.590, -.030), S_(.322, 1.500, .000), S_(.290, 1.440, .050), (.205, 1.420, .070)], .0044, .020, .85, 1],
    [[(.070, 1.665, .020), S_(.170, 1.640, .045), S_(.262, 1.605, .065), S_(.312, 1.530, .078), S_(.285, 1.462, .080), (.205, 1.440, .078)],   .0050, .018, .95, 0],
    [[(.095, 1.630, .045), S_(.190, 1.612, .060), S_(.250, 1.560, .080), S_(.262, 1.490, .085), (.200, 1.425, .078)], .0036, .004, .8, 0],
    [[(.024, 1.500, .100), (.080, 1.492, .105), (.140, 1.455, .098), (.172, 1.395, .078), (.158, 1.325, .070), (.112, 1.262, .084), (.074, 1.215, .090)], .0068, .012, 1.1, 0],              # arco del pectoral que baja al costado
    [[(.016, 1.540, .092), (.070, 1.530, .096), (.140, 1.500, .092), (.190, 1.440, .070), (.182, 1.350, .055), (.150, 1.240, .060)], .0044, .010, .9, 0],
    [[(.010, 1.470, .104), (.060, 1.462, .108), (.115, 1.425, .104), (.140, 1.365, .085), (.120, 1.300, .080)], .0034, .006, .8, 0],
    [[(.150, 1.500, .085), (.100, 1.440, .108), (.055, 1.395, .105), (.020, 1.385, .100)], .0034, .003, .7, 0],                                                                          # canto inferior del pecho
    [[(.215, 1.490, .030), (.196, 1.400, .035), (.168, 1.290, .040), (.104, 1.170, .050), (.120, 1.070, .055), (.100, 1.000, .085), (.060, .955, .085)], .0030, .005, .28, 0],               # costado hasta la cadera
    [[(.195, 1.460, -.040), (.175, 1.330, -.030), (.100, 1.170, -.015), (.126, 1.050, .010), (.190, .930, .040)], .0028, .005, .28, 1],                                                  # dorsal
    [[(.030, 1.330, .095), (.072, 1.300, .092), (.050, 1.262, .096), (.084, 1.226, .088)], .0018, .003, .55, 0], [[(.022, 1.240, .095), (.060, 1.205, .090), (.030, 1.165, .090), (.070, 1.120, .084)], .0018, .003, .5, 0],   # zigzag del abdomen
    [[(.050, 1.740, .030), (.040, 1.680, .050), (.030, 1.625, .060), (.012, 1.590, .068)], .0026, .003, .8, 0], [[(.030, 1.735, .050), (.026, 1.670, .060), (.020, 1.610, .065)], .0016, .002, .6, 0],      # tendones del cuello
    [[(.030, 1.690, -.060), (.050, 1.590, -.090), (.120, 1.510, -.110), (.190, 1.470, -.080), (.170, 1.380, -.085), (.080, 1.260, -.100), (.030, 1.120, -.095)], .0052, .005, .9, 0],          # espalda
    [[(.020, 1.560, -.095), (.090, 1.420, -.110), (.120, 1.280, -.085), (.060, 1.100, -.090), (.110, .985, -.130), (.150, .900, -.070)], .0040, .005, .8, 1],
    [[br(.02, 2.2, .08), br(.25, 1.2, .07), br(.55, .4, .06), br(.85, -.5, .055), br(1.10, -1.3, .06), br(1.45, -2.2, .05), br(1.85, -3.0, .04)], .0046, .005, .95, 0],                      # brazo, en espiral
    [[br(.20, -1.0, .07), br(.50, -.2, .06), br(.80, .7, .055), br(1.08, 1.3, .055), br(1.40, 2.0, .05), br(1.95, 2.9, .035)], .0036, .004, .8, 1],
    [[br(.35, 2.6, .07), br(.70, 3.1, .06), br(1.05, 3.9, .055), br(1.55, 4.6, .05), br(1.98, 5.4, .035)], .0030, .004, .75, 0],
    [[(.060, 1.060, .090), (.120, 1.020, .090), pi_(.12, 1.1, .11), pi_(.35, .7, .10), pi_(.60, .0, .09), pi_(.85, -.7, .07), pi_(1.10, -1.5, .06), pi_(1.40, -2.4, .06), pi_(1.85, -3.4, .05)], .0082, .016, 1.0, 0],       # muslo y gemelo, en espiral
    [[pi_(.02, 2.2, .11), pi_(.25, 1.7, .11), pi_(.50, 1.1, .10), pi_(.78, .4, .08), pi_(1.05, -.3, .06), pi_(1.35, -1.1, .06), pi_(1.9, -2.0, .045)], .0062, .012, .85, 1],
    [[pi_(.10, -.5, .10), pi_(.35, -.1, .10), pi_(.62, .5, .09), pi_(.90, 1.2, .065), pi_(1.20, 2.0, .065), pi_(1.60, 2.9, .05), pi_(1.98, 3.6, .04)], .0066, .014, .9, 0],
    [[pi_(.05, 3.4, .11), pi_(.35, 3.0, .10), pi_(.70, 2.5, .08), pi_(1.10, 3.0, .07), pi_(1.55, 3.5, .055), pi_(1.95, 3.9, .04)], .0038, .005, .8, 0],]
UNO = [  # el trazo que cruza el pecho de hombro a costado, y los dos lazos que envuelven el torso
    [[(.240, 1.590, -.010), (.150, 1.640, .020), (.070, 1.612, .068), (-.020, 1.565, .092), (-.100, 1.520, .102), (-.168, 1.455, .088), (-.196, 1.370, .050), (-.160, 1.240, .050)], .0078, .008, 1.15, 0],
    [[(-.230, 1.590, .000), (-.140, 1.632, .030), (-.060, 1.598, .075), (.030, 1.548, .096), (.110, 1.500, .100), (.180, 1.440, .078), (.200, 1.350, .030)], .0046, .005, .9, 0],
    [[(-.190, 1.330, .010), (-.130, 1.262, .070), (-.040, 1.225, .096), (.060, 1.170, .092), (.135, 1.100, .055), (.150, 1.030, -.010)], .0054, .008, 1.0, 1],
    [[(.165, 1.150, -.010), (.100, 1.085, .070), (.010, 1.040, .092), (-.080, .990, .092), (-.160, .920, .060)], .0048, .007, .95, 0]]
if h_[0] < -.02:                                          # Sebas: hombros algo más juntos
    for q_ in DOS[:3]: pass
TV, TN, TU, TC, TF = [], [], [], [], []
def trazo(Q, an, al, br_, vi_, azar):
    n_ = len(Q); u_ = np.linspace(0, 1, n_); P = a_piel(Q, .011 + al * np.sin(np.pi * u_) ** 1.5); P = nd.gaussian_filter1d(P, 1.2, axis=0, mode='nearest'); tg = np.gradient(P, axis=0); tg /= np.linalg.norm(tg, axis=1)[:, None] + 1e-9
    b0 = sum(len(x_) for x_ in TV)
    for v_ in (0, 1): pass
    V_ = np.repeat(P, 2, 0); TV.append(V_); TN.append(np.repeat(tg, 2, 0)); TU.append(np.stack([np.repeat(u_, 2), np.tile([0., 1.], n_)], 1)); TC.append(np.tile([azar, an * 100, vi_, min(br_ / 1.5, 1)], (2 * n_, 1)))
    i_ = np.arange(n_ - 1) * 2 + b0; TF.append(np.stack([i_, i_ + 1, i_ + 2, i_ + 2, i_ + 1, i_ + 3], 1).reshape(-1, 3))
def familia(Q, an, al, br_, vi_, hijos=3):
    hijos = int(hijos * 1.7)
    R = curva(Q); trazo(R, an, al, br_, vi_, ses.random())
    for k_ in range(hijos):                               # cada trazo lleva hilos finos que se separan y vuelven
        n_ = len(R); i0, i1 = sorted(ses.integers(0, n_, 2)); 
        if i1 - i0 < 14: i0, i1 = max(0, i0 - 10), min(n_, i0 + 22)
        q_ = R[i0:i1].copy(); w_ = np.sin(np.pi * np.linspace(0, 1, len(q_))); q_ += (ses.normal(size=3) * .012)[None] * w_[:, None] + (ses.normal(size=3) * .006)[None]
        trazo(q_, an * .32, al * 1.6, br_ * .75, vi_ if ses.random() < .7 else 1 - vi_, ses.random())
for q_ in DOS:
    familia(q_[0], q_[1], min(q_[2], .009), *q_[3:], hijos=2 if q_[1] < .003 else 5); familia(np.array(q_[0]) * [-1, 1, 1], q_[1], min(q_[2], .009), *q_[3:], hijos=2 if q_[1] < .003 else 5)
for q_ in UNO: familia(q_[0], *q_[1:], hijos=5)
TV, TN, TU, TC, TF = [np.concatenate(x_) for x_ in (TV, TN, TU, TC, TF)]
M = np.zeros((len(PV), len(EN)), np.float32)
for q_ in range(4): np.add.at(M, (np.arange(len(PV)), PO[:, q_]), PW[:, q_])
_, it = t.query(TV, 6); TM = M[it].mean(1); TO = np.argsort(-TM, 1)[:, :4]; TW = np.take_along_axis(TM, TO, 1); TW /= TW.sum(1)[:, None]
# ---------- láminas de la cabeza: pétalos afilados que nacen en la mandíbula y la sien y suben hacia atrás ----------
LAM = [[(.014, 1.858, .130), (.062, 1.905, .092), (.094, 1.950, -.010), (.106, 2.065, -.165), .030],      # la ceja del casco: nace en la cresta y se echa atrás
       [(.068, 1.846, .050), (.092, 1.868, .000), (.112, 1.905, -.090), (.124, 1.995, -.215), .040],      # las aletas del costado, de arriba abajo
       [(.068, 1.806, .034), (.092, 1.816, -.014), (.112, 1.846, -.095), (.126, 1.925, -.205), .037],
       [(.062, 1.762, .016), (.080, 1.762, -.026), (.100, 1.788, -.090), (.112, 1.860, -.175), .029],
       [(.068, 1.888, .012), (.092, 1.945, -.030), (.102, 2.015, -.095), (.090, 2.135, -.190), .032],      # las dos altas
       [(.020, 1.962, -.006), (.036, 2.012, -.060), (.046, 2.050, -.125), (.034, 2.150, -.225), .032]]
LV, LN, LU, LC, LF = [], [], [], [], []; NS, NW = 30, 7
for j_, (p0, p1, p2, p3, an) in enumerate(LAM):
    for sg in (1, -1):
        u_ = np.linspace(0, 1, NS)[:, None]; P0, P1, P2, P3 = [np.array(x_) * [sg, 1, 1] for x_ in (p0, p1, p2, p3)]
        C0 = (1 - u_) ** 3 * P0 + 3 * (1 - u_) ** 2 * u_ * P1 + 3 * (1 - u_) * u_ ** 2 * P2 + u_ ** 3 * P3; tg = np.gradient(C0, axis=0); tg /= np.linalg.norm(tg, axis=1)[:, None]
        fu = C0 - np.array([0, 1.86, .0]); fu[:, 1] *= .25; fu /= np.linalg.norm(fu, axis=1)[:, None]; fu = fu + np.array([sg * .35, 0, 0]); fu -= (fu * tg).sum(1)[:, None] * tg; fu /= np.linalg.norm(fu, axis=1)[:, None]; la_ = np.cross(tg, fu)
        C0 = C0 + np.array([sg, 0, 0]) * (.016 * np.sin(2 * np.pi * u_[:, 0] + j_ * 1.3) * u_[:, 0])[:, None] + np.array([0, 0, 1.]) * (.014 * np.sin(2.6 * np.pi * u_[:, 0] + j_) * u_[:, 0])[:, None]      # ondea como una lengua de fuego
        an_ = an * np.interp(u_[:, 0], [0, .07, .20, .36, .55, .76, 1], [.06, .52, 1, .92, .52, .20, 0])
        b0 = sum(len(x_) for x_ in LV)
        for i_ in range(NS):
            for k_ in range(NW):
                s_ = (k_ / (NW - 1) - .5) * 2; LV.append((C0[i_] + la_[i_] * an_[i_] * s_ - fu[i_] * an_[i_] * .38 * s_ * s_)[None]); n_ = fu[i_] + la_[i_] * .70 * s_; LN.append((n_ / np.linalg.norm(n_))[None]); LU.append([[u_[i_, 0], k_ / (NW - 1)]]); LC.append([[(j_ * .137 + (sg > 0) * .31) % 1, .5, 0, 1]])
        for i_ in range(NS - 1):
            for k_ in range(NW - 1): q_ = b0 + i_ * NW + k_; LF += [[[q_, q_ + 1, q_ + NW]], [[q_ + NW, q_ + 1, q_ + NW + 1]]]
LV, LN, LU, LC, LF = [np.concatenate(x_).astype(float) for x_ in (LV, LN, LU, LC, LF)]; LF = LF.astype(int)
for cap in range(3):                                      # pegadas al casco: lo que quedaría dentro se saca a la superficie, cada pluma un poco por encima de la anterior
    q_ = np.stack([LV[:, 0] / PASO + cx, (LV[:, 1] - y0) / PASO, (LV[:, 2] - z0) / PASO]); d_ = nd.map_coordinates(Cc, q_, order=1, mode='nearest'); g_ = np.stack([nd.map_coordinates(x_, q_, order=1, mode='nearest') for x_ in gD], 1); g_ /= np.linalg.norm(g_, axis=1)[:, None] + 1e-9
    quiere = .004 + .010 * LU[:, 0] + .0022 * np.round((LC[:, 0] * 7.3) % 1 * 5); LV += g_ * np.maximum(quiere - d_, 0)[:, None] * .9
LO = np.tile([ix['Head'], 0, 0, 0], (len(LV), 1)); LW = np.tile([1., 0, 0, 0], (len(LV), 1))
print('trazos', len(TV), 'láminas', len(LV))
def manda(o_, V_, N_, U_, C_, W4, O4, F_):
    o_.write(struct.pack('<ii', len(V_), len(F_)))
    for a_ in (V_, N_, U_, C_, W4): o_.write(np.asarray(a_).astype('<f4').tobytes())
    o_.write(O4.astype('<i4').tobytes()); o_.write(F_.astype('<i4').tobytes())
def manda4(o_, P):
    F4_, C_ = datos(P['V'], P['O'], P['W'], P['h'], P['mano'])
    if P is NOV: F4_ = np.concatenate([P['V'], np.where(nd.map_coordinates(DH, [(np.abs(P['V'][:, 0]) - x0) / PASO, (P['V'][:, 1] - y0) / PASO, (P['V'][:, 2] - z0) / PASO], order=1) < .007, 9., 6.)[:, None]], 1)      # el casco se dibuja por píxel con su sitio en reposo
    o_.write(struct.pack('<ii', len(P['V']), len(P['f'])))
    for a_ in (P['V'], P['N'], F4_, C_, P['W']): o_.write(np.asarray(a_).astype('<f4').tobytes())
    o_.write(P['O'].astype('<i4').tobytes()); o_.write(P['f'][:, ::-1].astype('<i4').tobytes())
V_, N_, O_, W_2, h2, m2, f2 = une(PZ); CUE = dict(V=V_, N=N_, O=O_, W=W_2, h=h2, mano=m2, f=f2)
print('cuerpo', len(V_), len(f2), 'cabeza', len(CAB['f']), 'nova', len(NOV['f']))
with open(SAL, 'wb') as o_:                               # cuerpo · trazos · cabeza de siempre · máscara · plumas
    manda4(o_, CUE); manda(o_, TV, TN, TU, TC, TW, TO, TF); manda4(o_, CAB); manda4(o_, NOV); manda(o_, LV, LN, LU, LC, LW, LO, LF)
