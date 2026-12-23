"""Proporción palma/dedos de las manos del atleta (malla y huesos), sin tocar la muñeca ni el resto. Va después de talla_manos.py.
   python3 tools/atleta/dedos.py entrada.glb salida.glb <largo palma> <largo dedos> <grueso dedos> <holgura muñequera>"""
import json, struct, sys
import numpy as np
ent, sal = sys.argv[1:3]; kp, kd, kg, km = map(float, sys.argv[3:7])
d = bytearray(open(ent, 'rb').read()); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(bytes(d[20:20 + n])); base = 20 + n + 8
C = {5121: 'u1', 5123: 'u2', 5125: '<u4', 5126: '<f4'}; N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def vista(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(C[a['componentType']]); c = N[a['type']]
    return np.ndarray((a['count'], c), t, d, base + v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride', 0) or t.itemsize * c, t.itemsize)), a
sk = j['skins'][0]; nom = [j['nodes'][q]['name'] for q in sk['joints']]
ibm, _ = vista(sk['inverseBindMatrices']); W = np.linalg.inv(ibm.reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)); W0 = W.copy()
padre = {c: q for q, x in enumerate(j['nodes']) for c in x.get('children', [])}
P = lambda x: W0[nom.index(x)][:3, 3]
estira = lambda e, l, g: g * np.eye(3) + (l - g) * np.outer(e, e)
mapa = {}                                            # hueso -> (origen, matriz, destino del origen)
for s in 'lr':
    h = P('hand_' + s); e = P('middle_01_' + s) - h; e /= np.linalg.norm(e); A = estira(e, kp, 1.0)
    mapa[nom.index('hand_' + s)] = (h, A, h)
    for f in ('thumb', 'index', 'middle', 'ring', 'pinky'):
        o = P(f'{f}_01_{s}'); u = P(f'{f}_03_{s}') - o; u /= np.linalg.norm(u)
        for i, x in enumerate(nom):
            if x.startswith(f + '_') and x.endswith('_' + s): mapa[i] = (o, estira(u, kd, kg), h + A @ (o - h))
M = lambda i, p: mapa[i][2] + (p - mapa[i][0]) @ mapa[i][1].T
for i in mapa:                                       # huesos: cambia la posición, el giro no
    W[i][:3, 3] = M(i, W0[i][:3, 3])
for i in mapa:
    ibm[i] = np.linalg.inv(W[i]).T.reshape(16).astype('f4')
    if nom[i].startswith('hand_'): continue
    nodo = j['nodes'][sk['joints'][i]]; pa = sk['joints'].index(padre[sk['joints'][i]])
    nodo['translation'] = [float(x) for x in np.linalg.solve(W[pa][:3, :3], W[i][:3, 3] - W[pa][:3, 3])]
piel = [p for m in j['meshes'] if m['name'] == 'piel' for p in m['primitives'] if j['materials'][p['material']]['name'] == 'fr_piel'][0]['attributes']
for m in j['meshes']:
    for p in m['primitives']:
        at = p['attributes']
        if 'JOINTS_0' not in at: continue
        if m['name'] == 'piel' and j['materials'][p['material']]['name'] == 'fr_canale':      # la muñequera se dobla igual que la piel que tapa
            a, b = vista(at['POSITION'])[0], vista(piel['POSITION'])[0]
            q = np.array([((b - x) ** 2).sum(1).argmin() for x in a])
            for k in ('JOINTS_0', 'WEIGHTS_0'):
                x, y = vista(at[k])[0], vista(piel[k])[0]; assert x.dtype == y.dtype; x[:] = y[q]
        v, a = vista(at['POSITION']); J, _ = vista(at['JOINTS_0']); w, _ = vista(at['WEIGHTS_0'])
        w = w.astype(float) / {1: 255., 2: 65535.}.get(w.dtype.itemsize, 1.); v0 = v.astype(float); dv = np.zeros_like(v0)
        for i in mapa:
            q = ((J == i) * w).sum(1)
            if q.max() > 0: dv += q[:, None] * (M(i, v0) - v0)
        if m['name'] == 'piel' and j['materials'][p['material']]['name'] == 'fr_canale':      # muñequera: que la piel no la muerda al doblar la mano
            for s in 'lr':
                c, e2 = P('lowerarm_' + s), P('hand_' + s) - P('lowerarm_' + s); e2 /= np.linalg.norm(e2)
                q = np.sign(v0[:, 0]) == np.sign(c[0]); r = v0 - c; r -= (r @ e2)[:, None] * e2; r -= r[q].mean(0)
                dv[q] = 0; dv[q] += (r * (km - 1))[q]
        if np.abs(dv).max() == 0: continue
        v[:] = (v0 + dv).astype('f4'); a['min'] = [float(x) for x in v.min(0)]; a['max'] = [float(x) for x in v.max(0)]
js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); resto = bytes(d[20 + n:])
open(sal, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(js) + len(resto)) + struct.pack('<I4s', len(js), b'JSON') + js + resto)
