"""Ajusta el tamaño de las manos del atleta (malla y huesos) alrededor de la muñeca, sin tocar el resto.
   python3 tools/atleta/talla_manos.py entrada.glb salida.glb 0.87"""
import json, struct, sys
import numpy as np
ent, sal, k = sys.argv[1], sys.argv[2], float(sys.argv[3])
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
    for i in ded:                                   # huesos: la posición se acerca a la muñeca, el giro no cambia
        W2 = W[i].copy(); W2[:3, 3] = h + (W2[:3, 3] - h) * k
        ibm[i] = np.linalg.inv(W2).T.reshape(16).astype('f4')
        nodo = j['nodes'][sk['joints'][i]]; nodo['translation'] = [float(x) * k for x in nodo['translation']]
    mios = set(ded + [nom.index('hand_' + s)])
    for m in j['meshes']:
        for p in m['primitives']:
            at = p['attributes']
            if 'JOINTS_0' not in at: continue
            v, a = vista(at['POSITION']); J, _ = vista(at['JOINTS_0']); w, aw = vista(at['WEIGHTS_0'])
            w = w.astype(float) / {1: 255., 2: 65535.}.get(w.dtype.itemsize, 1.)
            q = (np.isin(J, list(mios)) * w).sum(1)
            if q.max() <= 0: continue
            v[:] = (v + q[:, None] * (k - 1.0) * (v - h)).astype('f4')
            a['min'] = [float(x) for x in v.min(0)]; a['max'] = [float(x) for x in v.max(0)]
js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
resto = bytes(d[20 + n:])
open(sal, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(js) + len(resto)) + struct.pack('<I4s', len(js), b'JSON') + js + resto)
