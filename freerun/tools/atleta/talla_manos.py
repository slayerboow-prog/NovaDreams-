"""Ajusta el tamaño de las manos del atleta (malla y huesos) alrededor de la muñeca, sin tocar el resto.
   python3 tools/atleta/talla_manos.py entrada.glb salida.glb <largo> <ancho>   (factores; el grueso lleva el del ancho)"""
import json, struct, sys
import numpy as np
ent, sal, kl, ka = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
d = bytearray(open(ent, 'rb').read()); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(bytes(d[20:20 + n])); base = 20 + n + 8
C = {5121: 'u1', 5123: 'u2', 5125: '<u4', 5126: '<f4'}; N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def vista(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(C[a['componentType']]); c = N[a['type']]
    st = v.get('byteStride', 0) or t.itemsize * c
    return np.ndarray((a['count'], c), t, d, base + v.get('byteOffset', 0) + a.get('byteOffset', 0), (st, t.itemsize)), a
sk = j['skins'][0]; nom = [j['nodes'][q]['name'] for q in sk['joints']]
ibm, _ = vista(sk['inverseBindMatrices']); M = ibm.reshape(-1, 4, 4).transpose(0, 2, 1).astype(float); W = np.linalg.inv(M)
DEDOS = ('thumb_', 'index_', 'middle_', 'ring_', 'pinky_')
for s in 'lr':
    h = W[nom.index('hand_' + s)][:3, 3].copy()
    ded = [i for i, x in enumerate(nom) if x.startswith(DEDOS) and x.endswith('_' + s)]
    eje = W[nom.index('middle_03_' + s)][:3, 3] - h; eje /= np.linalg.norm(eje)
    A = ka * np.eye(3) + (kl - ka) * np.outer(eje, eje)      # largo a lo largo del dedo corazón, ancho en lo demás
    padre = {c: q for q, x in enumerate(j['nodes']) for c in x.get('children', [])}
    nueva = {i: h + A @ (W[i][:3, 3] - h) for i in ded}; nueva[nom.index('hand_' + s)] = h
    for i in ded:                                   # huesos: cambia la posición, el giro no
        W2 = W[i].copy(); W2[:3, 3] = nueva[i]
        ibm[i] = np.linalg.inv(W2).T.reshape(16).astype('f4')
        nodo = j['nodes'][sk['joints'][i]]; pa = sk['joints'].index(padre[sk['joints'][i]])
        antes = np.linalg.solve(W[pa][:3, :3], W[i][:3, 3] - W[pa][:3, 3])
        assert np.abs(antes - nodo['translation']).max() < 1e-3, (nom[i], antes, nodo['translation'])
        nodo['translation'] = [float(x) for x in np.linalg.solve(W[pa][:3, :3], nueva[i] - nueva[pa])]
    mios = set(ded + [nom.index('hand_' + s)])
    for m in j['meshes']:
        for p in m['primitives']:
            at = p['attributes']
            if 'JOINTS_0' not in at: continue
            v, a = vista(at['POSITION']); J, _ = vista(at['JOINTS_0']); w, aw = vista(at['WEIGHTS_0'])
            w = w.astype(float) / {1: 255., 2: 65535.}.get(w.dtype.itemsize, 1.)
            q = (np.isin(J, list(mios)) * w).sum(1)
            if q.max() <= 0: continue
            v[:] = (v + q[:, None] * ((v - h) @ (A - np.eye(3)).T)).astype('f4')
            a['min'] = [float(x) for x in v.min(0)]; a['max'] = [float(x) for x in v.max(0)]
js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
resto = bytes(d[20 + n:])
open(sal, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(js) + len(resto)) + struct.pack('<I4s', len(js), b'JSON') + js + resto)
