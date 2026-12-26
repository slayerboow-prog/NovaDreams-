"""PROJECT FREERUN · corrección anatómica del atleta (sólo numpy/scipy).
   python anatomia.py <original.glb> <cuerpo_viejo.npz> <cuerpo_nuevo.npz> <salida.glb>
Los dos cuerpos (cuerpo.py y cuerpo_atleta.json, MakeHuman CC0) comparten vértices: cada punto de piel, camiseta y pantalón
sigue la diferencia entre ellos, y los huesos de hombros, brazos y tela van a las articulaciones del cuerpo nuevo.
La cara, el pelo, las manos, las zapatillas, los UV, los pesos y las texturas no se tocan."""
import sys, os, numpy as np
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from glb import Glb
ENT, VI, NU, SAL = sys.argv[1:5]
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
g = Glb(ENT); nd = g.j['nodes']; sk = g.j['skins'][0]; jn = [nd[i]['name'] for i in sk['joints']]
IB = np.array(g.lee(sk['inverseBindMatrices'])).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float); GB = np.linalg.inv(IB); H = {n: GB[i][:3, 3].copy() for i, n in enumerate(jn)}
Z0, Z1 = np.load(VI, allow_pickle=True), np.load(NU, allow_pickle=True); bn = [str(x) for x in Z0['bn']]; ok = Z0['ok']; B0 = dict(zip(bn, Z0['B'].astype(float))); K = H['thigh_l'][1] / Z1['B'][bn.index('thigh_l')][1]
B1 = {n: v * K for n, v in zip(bn, Z1['B'].astype(float))}
esp = ['pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01']; yb = [H[n][1] for n in esp]
def sube(V, B):      # la columna conserva la altura de cada vértebra: las animaciones no cambian
    ya = [B[n][1] for n in esp]; V = V.copy(); y = V[:, 1]
    V[:, 1] = np.where(y < ya[0], y + (yb[0] - ya[0]) * sm(.85, ya[0], y), np.where(y > ya[-1], y + yb[-1] - ya[-1], np.interp(y, ya, yb))); return V
W = Z0['W'] / np.maximum(Z0['W'].sum(1), 1e-6)[:, None]; BR = ('upperarm', 'lowerarm', 'hand', 'thumb', 'index', 'middle', 'ring', 'pinky')
arm = W[:, [i for i, n in enumerate(bn) if n.startswith(BR)]].sum(1); mano = W[:, [i for i, n in enumerate(bn) if n.startswith(BR[2:])]].sum(1); W1 = Z1['W'] / np.maximum(Z1['W'].sum(1), 1e-6)[:, None]
def gira(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); v = np.cross(a, b); c = a @ b; k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + k + k @ k / (1 + c)
# articulaciones nuevas del brazo: hombro del cuerpo nuevo, misma dirección de reposo, longitudes nuevas
J = {}
for l in 'lr':
    s = 1 if l == 'l' else -1; h = sube(B1['upperarm_' + l][None], B1)[0]; a, b, c = [H[n + l] for n in ('upperarm_', 'lowerarm_', 'hand_')]; L = lambda p, q: np.linalg.norm(B1[q + l] - B1[p + l])
    cod = h + (b - a) / np.linalg.norm(b - a) * L('upperarm_', 'lowerarm_'); mun = cod + (c - b) / np.linalg.norm(c - b) * L('lowerarm_', 'hand_')
    J.update({'upperarm_' + l: h, 'lowerarm_' + l: cod, 'hand_' + l: mun}); print(l, 'hombro', H['upperarm_' + l].round(3), h.round(3), 'brazo %.3f>%.3f antebrazo %.3f>%.3f' % (np.linalg.norm(b - a), L('upperarm_', 'lowerarm_'), np.linalg.norm(c - b), L('lowerarm_', 'hand_')))
def brazos(V, Vs, B, W, T):       # cada tramo del brazo va rígido con su hueso
    for l in 'lr':
        s = 1 if l == 'l' else -1; m = arm * (V[:, 0] * s > 0); P = np.zeros_like(V); w = np.zeros(len(V))
        for i, n in enumerate(bn):
            if not n.startswith(BR) or not n.endswith('_' + l) or not W[:, i].any(): continue
            k = 'upperarm_' if n.startswith('upper') else 'lowerarm_' if n.startswith('lower') else 'hand_'; sig = {'upperarm_': 'lowerarm_', 'lowerarm_': 'hand_', 'hand_': None}[k]
            Rm = gira(B[sig + l] - B[k + l], T[sig + l] - T[k + l]) if sig else np.eye(3); P += W[:, i:i + 1] * ((Vs - B[k + l]) @ Rm.T + T[k + l]); w += W[:, i]
        P /= np.maximum(w, 1e-6)[:, None]; V[:] = np.where(m[:, None] > 0, V * (1 - m[:, None]) + P * m[:, None], V)
    return V
A0 = Z0['V'].astype(float); A1 = Z1['V'].astype(float) * K
V0 = brazos(sube(A0, B0), A0, B0, W, H); V1 = brazos(sube(A1, B1), A1, B1, W1, J); DV = V1 - V0
for l in 'lr':      # la mano es la suya: sólo viaja con la muñeca
    m = (V0[:, 0] * (1 if l == 'l' else -1) > 0) * sm(.0, .6, mano); DV = DV * (1 - m[:, None]) + np.outer(m, J['hand_' + l] - H['hand_' + l])
DV *= (sm(.09, .20, V0[:, 1]))[:, None]
DV *= 1 - (sm(yb[-1] + .005, yb[-1] + .06, V0[:, 1]) * (abs(V0[:, 0]) < .13))[:, None]        # cuello arriba y cabeza: intactos
DV *= 1 - sm(.35, .9, W[:, [i for i, n in enumerate(bn) if n.lower() == 'head']].sum(1))[:, None]
CA = {False: ok & (arm < .5), True: ok & (arm >= .5)}; AR = {k: (cKDTree(V0[m]), DV[m]) for k, m in CA.items()}
def campo(P, wa, k, r):
    out = 0
    for q, w in ((False, 1 - wa), (True, wa)):
        t, d = AR[q]; di, i = t.query(P, k); e = 1 / (di + r) ** 2; e /= e.sum(1)[:, None]; out = out + (d[i] * e[..., None]).sum(1) * w[:, None]
    return out
def normales(P, tr):
    _, inv = np.unique(np.round(P0 * 1e5).astype(np.int64), axis=0, return_inverse=True); inv = inv.ravel(); fn = np.cross(P[tr[:, 1]] - P[tr[:, 0]], P[tr[:, 2]] - P[tr[:, 0]]); N = np.zeros((inv.max() + 1, 3))
    for c in range(3): np.add.at(N, inv[tr[:, c]], fn)
    N = N[inv]; return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-15)
esb = np.array([n.startswith(BR) or n.startswith(('hombro', 'tela_m')) for n in jn])
AJ = dict(piel=(8, .002, 1.), camiseta=(40, .012, 1.), pantalon=(40, .012, .8), pelo=None, cejas=None, ojos=None, zapatillas=None)
# ---- definición muscular: vientres y surcos por ángulo alrededor del hueso (0° = cara anterior, +90° = lado del pulgar)
# (ángulo, ancho°, desde, hasta, mm)   + vientre · − surco
BRAZO = [(0, 38, .30, .92, 3.2), (62, 11, .30, .92, -2.6), (-62, 11, .25, .95, -2.8), (128, 30, .15, .72, 2.6), (-138, 28, .20, .80, 2.4), (176, 11, .42, .88, -2.6), (92, 16, .55, 1.0, 1.2)]
ANTEB = [(58, 24, -.05, .50, 3.4), (22, 9, .04, .62, -2.6), (100, 9, .05, .58, -2.2), (138, 22, .06, .55, 2.6), (170, 8, .08, .70, -2.0), (-150, 9, .06, .80, -2.2), (-52, 34, .04, .50, 3.0), (-12, 8, .12, .60, -1.4), (6, 4, .70, .95, 1.1), (-14, 4, .72, .95, .9), (-5, 4, .72, .95, -.9)]
FUERZA = 1.7
def musculo(P, we, jo):
    Q = P.copy(); uni = lambda v: v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)
    for l in 'lr':
        h, c, m = J['upperarm_' + l], J['lowerarm_' + l], J['hand_' + l]; u = uni(c - h); f = uni(m - c); ant = uni(f - u * (f @ u)); pul = H['thumb_01_' + l] - H['hand_' + l]
        for tabla, A, B, e, hs in ((BRAZO, h, c, u, ('upperarm',)), (ANTEB, c, m, f, ('lowerarm',))):
            w = (we * np.array([n.startswith(hs) and n.endswith('_' + l) for n in jn])[jo]).sum(1); w0 = (we * np.array([n.startswith(('upperarm', 'lowerarm')) and n.endswith('_' + l) for n in jn])[jo]).sum(1)
            k = np.nonzero(w > .02)[0]; L = np.linalg.norm(B - A); v = P[k] - A; t = v @ e / L; r = v - np.outer(v @ e, e); a0 = uni(ant - e * (ant @ e)); lat = np.cross(a0, e); lat = lat * np.sign(lat @ (pul - e * (pul @ e)) or 1)
            fi = np.degrees(np.arctan2(r @ lat, r @ a0)); d = np.zeros(len(k))
            for g0, an, t0, t1, mm in tabla: d += mm * 1e-3 * np.exp(-.5 * (((fi - g0 + 180) % 360 - 180) / an * 1.6) ** 2) * sm(t0 - .10, t0 + .12, t) * (1 - sm(t1 - .14, t1 + .06, t))
            SUR[k] += d * sm(.0, .6, w[k]) * sm(.5, .95, w0[k]); Q[k] += uni(r) * (d * FUERZA * sm(.0, .6, w[k]) * sm(.5, .95, w0[k]))[:, None]
    # cuello: esternocleidomastoideo (de detrás de la oreja al esternón) y el hueco que lo separa de la tráquea
    for s in (1, -1):
        a, b = np.array([s * .066, H['Head'][1] - .035, .012]), np.array([s * .014, H['neck_01'][1] - .018, .072]); e = b - a; t = np.clip((P - a) @ e / (e @ e), 0, 1); dl = P - (a + np.outer(t, e)); di = np.linalg.norm(dl, axis=1); fr = uni(P * [1, 0, 1] - [0, 0, .015]); ven = sm(.02, .25, t) * (1 - sm(.85, 1., t)); cu = (P[:, 1] < a[1] + .01) & (P[:, 1] > b[1] - .03)
        Q += fr * (2.2e-3 * np.exp(-(di / .011) ** 2) - 1.5e-3 * np.exp(-((di - .021) / .008) ** 2))[:, None] * (ven * cu)[:, None]
    return Q
def cuello(P, I):      # pliegues sueltos de la malla del cuello, entre la barba y la camiseta
    k = np.unique(np.round(P0 * 1e5).astype(np.int64), axis=0, return_inverse=True)[1].ravel(); n = k.max() + 1; X = np.zeros((n, 3)); X[k] = P; e = np.unique(np.sort(np.r_[k[I[:, [0, 1]]], k[I[:, [1, 2]]], k[I[:, [2, 0]]]], 1), axis=0); e = e[e[:, 0] != e[:, 1]]; g_ = np.bincount(e.ravel(), minlength=n)
    m = sm(1.655, 1.68, X[:, 1]) * (1 - sm(1.755, 1.775, X[:, 1])) * (1 - sm(.045, .07, X[:, 2])) * (abs(X[:, 0]) < .12); X1 = X.copy()
    for _ in range(40):
        for la in (.5, -.52): X1 = X1 + la * m[:, None] * (np.stack([np.bincount(e[:, 0], X1[e[:, 1], c], n) + np.bincount(e[:, 1], X1[e[:, 0], c], n) for c in range(3)], 1) / np.maximum(g_, 1)[:, None] - X1)
    return X1[k], m[k]
def libra(P, wa):      # la ropa nunca queda por dentro de la piel ya esculpida
    for _ in range(3):
        d, i = PT.query(P, 8); e = 1 / (d + .003) ** 2; e /= e.sum(1)[:, None]; q = (PP[i] * e[..., None]).sum(1); m = (PN[i] * e[..., None]).sum(1); m /= np.linalg.norm(m, axis=1)[:, None] + 1e-9; h = ((P - q) * m).sum(1); P = P + m * (np.maximum(.0095 - h, 0) * (d[:, 0] < .05) * np.clip(wa * 3, 0, 1))[:, None]
    return P
def talle(P, wa):      # el bajo de la camiseta, ceñido y sin vuelo de falda
    k = sm(1.32, 1.02, P[:, 1]) * (1 - wa); Q = P.copy(); Q[:, 0] *= 1 - .115 * k; Q[:, 2] = .02 + (Q[:, 2] - .02) * (1 - .05 * k); return Q
CU = V1[ok]; TC = cKDTree(CU)
def hombro(P, wa):     # la tela del hombro y la manga cae sobre el deltoides en vez de quedarse hueca
    d, i = TC.query(P, 6); e = 1 / (d + .004) ** 2; e /= e.sum(1)[:, None]; q = (CU[i] * e[..., None]).sum(1); v = P - q; g_ = np.linalg.norm(v, axis=1); k = np.clip(wa * 1.6, 0, 1) + (1 - np.clip(wa * 1.6, 0, 1)) * sm(1.46, 1.54, P[:, 1]) * sm(.07, .13, abs(P[:, 0]))
    t = np.where(g_ > .010, .010 + (g_ - .010) * .42, g_); return P + v / (g_[:, None] + 1e-9) * ((t - g_) * k)[:, None]
sm2 = sm; sm = lambda a, b, x: sm2(a, b, x) if a < b else 1 - sm2(b, a, x)
for n, a in AJ.items():
    if a is None: continue
    for q in g.malla(n)['primitives']:
        at = q['attributes']; P0 = np.array(g.lee(at['POSITION'])).astype(float); jo = g.lee(at['JOINTS_0']).astype(int); we = np.array(g.lee(at['WEIGHTS_0'])).astype(float); we /= {1.: 1.}.get(1., 1.) * np.maximum(we.sum(1), 1e-9)[:, None]
        wa = (we * esb[jo]).sum(1); D = campo(P0, wa, a[0], a[1]) * a[2]; P = P0 + D
        if n == 'piel': SUR = np.zeros(len(P)); P, mcu = cuello(P, g.lee(q['indices']).reshape(-1, 3).astype(int)); P = musculo(P, we, jo)
        if n == 'camiseta': P = libra(hombro(talle(P, wa), wa), wa)
        tr = g.lee(q['indices']).reshape(-1, 3).astype(int); Na, Nb = normales(P0, tr), normales(P, tr); N = np.array(g.lee(at['NORMAL'])).astype(float)
        v = np.cross(Na, Nb); c = np.einsum('ni,ni->n', Na, Nb)[:, None]; f = (c > -.5); M = N * c + np.cross(v, N) + v * (np.einsum('ni,ni->n', v, N)[:, None] / np.maximum(1 + c, .1)); N = np.where(f, M, N); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
        if n == 'piel': N = N * (1 - mcu[:, None]) + Nb * mcu[:, None]; N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
        if n == 'piel' and 'COLOR_0' in at:      # el surco entre músculos se oscurece un poco (COLOR.r); COLOR.a sigue siendo el rostro
            PP, PN, PT = P, N, cKDTree(P); c4 = np.array(g.lee(at['COLOR_0'])).astype('f4'); c4[:, 0] = np.clip(1 + SUR * 1e3 * np.where(SUR < 0, .19, .03), .55, 1.1); at['COLOR_0'] = g.mete(c4, 'VEC4')
        at['POSITION'] = g.mete(P.astype('f4'), 'VEC3', True); at['NORMAL'] = g.mete(N.astype('f4'), 'VEC3'); print(n, len(P), 'mueve máx %.1f mm media %.1f' % (np.linalg.norm(P - P0, axis=1).max() * 1e3, np.linalg.norm(P - P0, axis=1).mean() * 1e3), 'ancho', np.ptp(P[:, 0]).round(3))
# ---- huesos
GN = GB.copy(); padre = {c: i for i, x in enumerate(nd) for c in x.get('children', [])}; ix = {n: i for i, n in enumerate(jn)}
def nuevo(n):
    p = H[n]
    for l in 'lr':
        if not n.endswith('_' + l): continue
        if n.startswith(('upperarm', 'hombro')): return J['upperarm_' + l] + p - H['upperarm_' + l]
        if n.startswith('lowerarm'): return J['lowerarm_' + l] + p - H['lowerarm_' + l]
        if n.startswith(BR[2:]): return J['hand_' + l] + p - H['hand_' + l]
        if n.startswith('tela_m'): return p + campo(p[None], np.ones(1), 40, .012)[0]
    if n.startswith('tela_c') and n[-1] in 'ab': return talle(p[None] + campo(p[None], np.zeros(1), 40, .012), np.zeros(1))[0]
    return p
for n in jn: GN[ix[n]][:3, 3] = nuevo(n)
for n in jn:
    i = ix[n]; no = sk['joints'][i]; pa = padre.get(no); 
    if pa is None or nd[pa]['name'] not in ix: continue
    k = ix[nd[pa]['name']]; d = (np.linalg.inv(GN[k]) @ GN[i])[:3, 3] - (np.linalg.inv(GB[k]) @ GB[i])[:3, 3]
    if abs(d).max() > 1e-7: nd[no]['translation'] = (np.array(nd[no].get('translation', [0, 0, 0]), float) + d).tolist()
sk['inverseBindMatrices'] = g.mete(np.linalg.inv(GN).transpose(0, 2, 1).reshape(-1, 16).astype('f4'), 'MAT4'); g.guarda(SAL); print('guardado', SAL)
