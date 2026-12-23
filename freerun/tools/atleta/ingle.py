#!/usr/bin/env python3
"""Hunde un poco la ingle del pantalón, siempre tapada por la camiseta, para que al flexionar la cadera no asome por ella.
Se pasa una vez después de montar.py: ingle.py assets/characters/atleta.glb [metros]"""
import sys, json, struct, numpy as np
ruta = sys.argv[1]; hondo = float(sys.argv[2]) if len(sys.argv) > 2 else .03
b = bytearray(open(ruta, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); ini = 28 + n
m = next(m for m in j['meshes'] if m['name'] == 'pantalon')
if m.get('extras', {}).get('ingle'): sys.exit('ya estaba hecho')
s5 = lambda x: (lambda t: t * t * t * (t * (6 * t - 15) + 10))(np.clip(x, 0, 1))
for i in {p['attributes']['POSITION'] for p in m['primitives']}:
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = ini + v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 12)
    P = np.array([struct.unpack_from('<3f', b, o + k * st) for k in range(a['count'])]); y = P[:, 1]
    w = s5((y - .84) / .05) * (1 - s5((y - .97) / .05)) * s5((P[:, 2] - .01) / .06); P[:, 2] -= hondo * w; P[:, 0] *= 1 - .12 * w * s5((abs(P[:, 0]) - .08) / .06)
    for k in np.flatnonzero(w > 0): struct.pack_into('<3f', b, o + k * st, *P[k])
    a['min'], a['max'] = np.float32(P.min(0)).tolist(), np.float32(P.max(0)).tolist(); print('puntos hundidos', int((w > .01).sum()), 'de', len(P))
m.setdefault('extras', {})['ingle'] = hondo; t = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); t += b' ' * (-len(t) % 4); d = bytes(b[20 + n:])
open(ruta, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(t) + len(d)) + struct.pack('<I4s', len(t), b'JSON') + t + d)
