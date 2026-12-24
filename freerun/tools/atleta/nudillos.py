"""Nudillos, tendones y arrugas de los dedos: relieve en la malla y detalle en las texturas de la piel. Va después de dedos.py.
   python3 tools/atleta/nudillos.py entrada.glb salida.glb carpeta_texturas_entrada carpeta_texturas_salida"""
import json, struct, sys
import numpy as np
from PIL import Image
ent, sal, te, ts = sys.argv[1:5]
d = bytearray(open(ent, 'rb').read()); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(bytes(d[20:20 + n])); base = 20 + n + 8
C = {5121: 'u1', 5123: 'u2', 5125: '<u4', 5126: '<f4'}; K = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def vista(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(C[a['componentType']]); c = K[a['type']]
    return np.ndarray((a['count'], c), t, d, base + v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride', 0) or t.itemsize * c, t.itemsize)), a
sk = j['skins'][0]; nom = [j['nodes'][q]['name'] for q in sk['joints']]; ibm, _ = vista(sk['inverseBindMatrices'])
W = np.linalg.inv(ibm.reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)); P = {x: W[i][:3, 3] for i, x in enumerate(nom)}
ATRAS = 7.0                                           # mm que el nudillo queda por detrás del arranque del dedo
MM = 1.112e-3                                         # un milímetro real en unidades del modelo
u = lambda v: v / np.linalg.norm(v)
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
prim = [p for m in j['meshes'] if m['name'] == 'piel' for p in m['primitives'] if j['materials'][p['material']]['name'] == 'fr_piel'][0]; at = prim['attributes']
V, aV = vista(at['POSITION']); Nn, _ = vista(at['NORMAL']); Tn, _ = vista(at['TANGENT']); UV, _ = vista(at['TEXCOORD_0']); I = vista(prim['indices'])[0].reshape(-1, 3).astype(int)
art = {}                                              # articulaciones: centro, eje del dedo, dorso, lado, tipo, tamaño
ten = {}
for s in 'lr':
    h = P['hand_' + s]; lado = u(P['index_01_' + s] - P['pinky_01_' + s]); D = -u(np.cross(P['middle_01_' + s] - h, lado)) * (1 if s == 'l' else -1)
    art[s] = []; ten[s] = []
    for f, g in (('index', 1.0), ('middle', 1.12), ('ring', .92), ('pinky', .8), ('thumb', 1.0)):
        q = [P[f'{f}_0{i}_{s}'] for i in (1, 2, 3)]; e = u(q[2] - q[1]); dd = D if f != 'thumb' else u(D + .8 * lado); dd = u(dd - e * (dd @ e))
        e1 = u(q[1] - h) if f != 'thumb' else u(q[1] - q[0]); d1 = u(D - e1 * (D @ e1)) if f != 'thumb' else dd
        l = np.cross(e, d1)
        art[s] += [(q[0] if f != 'thumb' else q[1], e1, d1, u(np.cross(e1, d1)), 'mcp', g), (q[1] if f != 'thumb' else q[2], e, dd, u(np.cross(e, dd)), 'pip', g)]
        if f != 'thumb': art[s].append((q[2], e, dd, u(np.cross(e, dd)), 'dip', g)); ten[s].append((h, q[0], g))
def curva(q):                                         # suaviza los codos de una línea
    q = np.array(q, float)
    for _ in range(3): q = np.concatenate([q[:1], np.stack([q[:-1] * .75 + q[1:] * .25, q[:-1] * .25 + q[1:] * .75], 1).reshape(-1, 2), q[-1:]])
    return q
VENAS = [curva(q) for q in ([(10, 14), (30, 17), (48, 10), (66, 13), (84, 11)], [(48, 10), (60, 2), (74, -1), (88, 1)], [(14, -8), (34, -4), (50, -11), (68, -9), (84, -11)], [(34, -4), (46, 3), (60, 2)], [(50, -11), (62, -19), (78, -22)])]      # mm: hacia los dedos, hacia el índice
def zona(p, nn, s):                                  # relieve grande, arrugas finas y rojez (todo en el dorso)
    H = np.zeros(len(p)); F = np.zeros(len(p)); R = np.zeros(len(p)); O = np.zeros(len(p)); A = np.zeros(len(p))
    for f, (c, e, dd, l, k, g) in enumerate(art[s]):
        f = int(f >= 12)                              # el pulgar va el último
        r = (p - c) / MM; a = r @ e; b = r @ l; cara = sm(.05, .6, nn @ dd) * (np.abs(r @ dd) < 22)
        if k == 'mcp':
            a = a + ATRAS * (f != 1)
            H += cara * g * (5.2 * np.exp(-a * a / 105 - b * b / 58) - 2.0 * np.exp(-(a - 3) ** 2 / 110 - (np.abs(b) - 11) ** 2 / 14)); A += cara * 1.5 * np.exp(-(a - 4) ** 2 / 90 - (np.abs(b) - 10.5) ** 2 / 9); R += cara * .75 * np.exp(-a * a / 110 - b * b / 80)
            w = cara * np.exp(-b * b / 50); lin = [(-4.6, .7), (-1.6, 1.0), (1.4, 1.0), (4.4, .7)]; x = a + .05 * b * b * np.sign(a) * .4
        elif k == 'pip':
            H += cara * g * 1.9 * np.exp(-a * a / 50 - b * b / 55); R += cara * np.exp(-a * a / 40 - b * b / 60)
            w = cara * np.exp(-b * b / 45); lin = [(-4.2, .7), (-2.1, 1.0), (0, 1.1), (2.0, 1.0), (4.0, .6)]; x = a * (1 + .012 * b * b)
        else:
            H += cara * g * .6 * np.exp(-a * a / 22 - b * b / 40); R += cara * .6 * np.exp(-a * a / 22 - b * b / 45)
            w = cara * np.exp(-b * b / 34); lin = [(-1.5, .7), (.3, .9), (2.0, .6)]; x = a * (1 + .01 * b * b)
        x = x + .35 * np.sin(b * .9 + g * 9) ; q = sum(m * np.exp(-(x - o) ** 2 / .32) for o, m in lin) * w
        F -= (.34 if k != 'mcp' else .26) * q; O += (1 if k != 'mcp' else .65) * q
    D = art[s][0][2]
    for h, q, g in ten[s]:                            # tendones: de la muñeca a cada nudillo
        e = q - h; L = np.linalg.norm(e); e = e / L; t = (p - h) @ e / L; l = u(np.cross(e, D)); b = ((p - h) @ l) / MM
        H += sm(.1, .6, nn @ D) * 1.0 * g * np.exp(-b * b / 7) * sm(.35, .6, t) * (1 - sm(.86, 1.0, t))
    q = [P[f'{f}_01_{s}'] for f in ('index', 'middle', 'ring', 'pinky')]; h = P['hand_' + s]; ex = u(q[1] - h); ey = np.cross(ex, D); ey = u(ey) * np.sign(ey @ (q[0] - q[3]))
    X = (p - h) @ ex / MM; Y = (p - h) @ ey / MM; lomo = sm(.35, .8, nn @ D) * sm(8, 22, X)
    for v in VENAS:                                   # venas: líneas suaves entre los tendones
        v = np.array(v, float); m = np.full(len(p), 1e9)
        for a, b in zip(v[:-1], v[1:]):
            t = np.clip(((X - a[0]) * (b - a)[0] + (Y - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1); m = np.minimum(m, np.hypot(X - a[0] - t * (b - a)[0], Y - a[1] - t * (b - a)[1]))
        H += lomo * .85 * np.exp(-m * m / 5.5); A += lomo * np.exp(-m * m / 6.5)
    return H, F, R, O, A
def grad(p, nn, s, i):                                # pendiente (por milímetro) a lo largo de la piel
    q = .25 * MM; G = np.stack([(zona(p + np.eye(3)[k] * q, nn, s)[i] - zona(p - np.eye(3)[k] * q, nn, s)[i]) / .5 for k in range(3)], 1)
    return G - nn * (G * nn).sum(1)[:, None]
V0 = V.astype(float).copy(); N0 = Nn.astype(float).copy(); cerca = {}
im = {k: np.asarray(Image.open(f'{te}/{k}').convert('RGB')).astype(float) for k in ('piel.jpg', 'piel_n.jpg')}; print({k: v.shape for k, v in im.items()})
for s in 'lr':
    m = np.linalg.norm(V0 - P['middle_01_' + s], axis=1) < .135; p, nn = V0[m], N0[m]
    H = zona(p, nn, s)[0]; V[m] = (p + nn * (H * MM)[:, None]).astype('f4'); q = nn - grad(p, nn, s, 0); Nn[m] = (q / np.linalg.norm(q, axis=1)[:, None]).astype('f4'); print(s, 'vértices', m.sum(), 'relieve mm', H.min().round(2), H.max().round(2))
    t = I[m[I].all(1)]
    for k, img in im.items():
        hh, ww = img.shape[:2]; xs, ys, Q, NN, TT = [], [], [], [], []
        for tr in t:
            c = UV[tr] * (ww, hh) - .5; lo = np.floor(c.min(0) - .6).astype(int); hi = np.ceil(c.max(0) + .6).astype(int)
            X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); X = X.ravel(); Y = Y.ravel()
            (x0, y0), (x1, y1), (x2, y2) = c; de = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(de) < 1e-9: continue
            A = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / de; B = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / de; w = np.stack([A, B, 1 - A - B], 1); ok = w.min(1) > -.12
            if ok.any(): w = w[ok]; xs.append(X[ok]); ys.append(Y[ok]); Q.append(w @ V0[tr]); NN.append(w @ N0[tr]); TT.append(w @ Tn[tr].astype(float))
        X = np.concatenate(xs) % ww; Y = np.concatenate(ys) % hh; Q = np.concatenate(Q); NN = np.concatenate(NN); NN /= np.linalg.norm(NN, axis=1)[:, None]; TT = np.concatenate(TT)
        _, un = np.unique(Y * ww + X, return_index=True); X, Y, Q, NN, TT = X[un], Y[un], Q[un], NN[un], TT[un]; print(k, s, len(X), 'texeles')
        if k == 'piel.jpg':
            _, _, R, O, A = zona(Q, NN, s); f = 1 - R[:, None] * np.array([.03, .13, .13]) - np.clip(O, 0, 1.2)[:, None] * np.array([.13, .22, .24]) - A[:, None] * np.array([.075, .025, .0]); img[Y, X] *= f
        else:
            g = -grad(Q, NN, s, 1); tx = TT[:, :3]; bt = np.cross(NN, tx) * np.sign(TT[:, 3:4]); z = img[Y, X] / 127.5 - 1; z[:, 0] += (g * tx).sum(1); z[:, 1] += (g * bt).sum(1); z /= np.linalg.norm(z, axis=1)[:, None]; img[Y, X] = (z + 1) * 127.5
for k, img in im.items(): Image.fromarray(np.clip(img + .5, 0, 255).astype('u1')).save(f'{ts}/{k}', quality=93, subsampling=0)
aV['min'] = [float(x) for x in V.min(0)]; aV['max'] = [float(x) for x in V.max(0)]
js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); resto = bytes(d[20 + n:])
open(sal, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(js) + len(resto)) + struct.pack('<I4s', len(js), b'JSON') + js + resto)
