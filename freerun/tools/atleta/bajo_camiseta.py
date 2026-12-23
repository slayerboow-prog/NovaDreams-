#!/usr/bin/env python3
"""Mete hacia dentro la parte del pantalón que tapa la camiseta, para que al doblar la cadera no la atraviese.
El corte con la parte visible es gradual. Va detrás de montar.py; si el modelo ya lo lleva, no hace nada.
Uso: bajo_camiseta.py assets/characters/atleta.glb [metros]"""
import sys, json, struct, numpy as np
ruta = sys.argv[1]; hondo = float(sys.argv[2]) if len(sys.argv) > 2 else .022; b = bytearray(open(ruta, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); ini = 28 + n
if j['asset'].get('extras', {}).get('bajo_camiseta'): sys.exit('ya estaba hecho')
def vista(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = ini + v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 12); assert a['componentType'] == 5126 and a['type'] == 'VEC3'
    return np.ndarray((a['count'], 3), '<f4', b, o, (st, 4)), a
M = {m['name']: m for m in j['meshes']}; P = lambda x: vista(x['attributes']['POSITION'])[0]
cam = max(M['camiseta']['primitives'], key=lambda p: len(P(p))); C = P(cam); ang = lambda V: np.arctan2(V[:, 0], V[:, 2]); s = np.linspace(-np.pi, np.pi, 25)
bajo = np.array([C[(np.abs((ang(C) - a + np.pi) % (2 * np.pi) - np.pi) < .2) & (np.abs(C[:, 0]) < .24)][:, 1].min() for a in s])      # altura del bajo todo alrededor
for p in M['pantalon']['primitives']:
    V, a = vista(p['attributes']['POSITION']); N, _ = vista(p['attributes']['NORMAL']); x = np.clip((V[:, 1] - np.interp(ang(V), s, bajo) - .005) / .075, 0, 1); w = x * x * (3 - 2 * x)
    # el eje de cada pierna y de la cadera marca el máximo: nunca cruza al otro lado
    V -= N * (w * hondo)[:, None]; a['min'], a['max'] = [float(z) for z in V.min(0)], [float(z) for z in V.max(0)]; print('metidos', int((w > 0).sum()), 'de', len(V), 'bajo', bajo.min().round(3), bajo.max().round(3))
j['asset'].setdefault('extras', {})['bajo_camiseta'] = hondo; t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4); r = b[20 + n:]
open(ruta, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(t) + len(r)) + struct.pack('<I4s', len(t), b'JSON') + t + bytes(r))
