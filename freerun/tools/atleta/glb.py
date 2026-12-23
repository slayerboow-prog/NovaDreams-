"""Leer y reescribir piezas de un .glb sin volver a pasar el modelo por Blender (sólo numpy)."""
import json, struct, numpy as np
TIPO = {5126: '<f4', 5123: '<u2', 5121: 'u1', 5125: '<u4'}; COMP = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
class Glb:
    def __init__(s, ruta):
        b = open(ruta, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; s.j = json.loads(b[20:20 + n]); s.d = b[28 + n:]; s.nuevo = {}
    def lee(s, i):
        if i in s.nuevo: return s.nuevo[i]
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); T = np.dtype(TIPO[a['componentType']]); c = COMP[a['type']]; w = T.itemsize * c; st = v.get('byteStride', w)
        return np.frombuffer(np.lib.stride_tricks.as_strided(np.frombuffer(s.d, 'u1', offset=o, count=st * (a['count'] - 1) + w), (a['count'], w), (st, 1)).tobytes(), T).reshape(-1, c)
    def malla(s, n): return next(m for m in s.j['meshes'] if m['name'] == n)
    def mete(s, arr, tipo, minmax=False, norm=False):
        arr = np.ascontiguousarray(arr); arr = arr.reshape(len(arr), -1); a = {'bufferView': 0, 'componentType': {'f4': 5126, 'u2': 5123, 'u1': 5121, 'u4': 5125}[arr.dtype.str[1:]], 'count': len(arr), 'type': tipo}
        if norm: a['normalized'] = True
        if minmax: a['min'], a['max'] = arr.min(0).tolist(), arr.max(0).tolist()
        s.j['accessors'].append(a); i = len(s.j['accessors']) - 1; s.nuevo[i] = arr; return i
    def guarda(s, ruta):
        """Reescribe sólo lo que se usa, con las vistas compactas."""
        j = s.j; usos = []
        for m in j['meshes']:
            for p in m['primitives']: usos += [(p['attributes'], k) for k in p['attributes']] + ([(p, 'indices')] if 'indices' in p else []) + [(t, k) for t in p.get('targets', []) for k in t]
        for k in j.get('skins', []): usos.append((k, 'inverseBindMatrices'))
        for a in j.get('animations', []): usos += [(x, k) for x in a['samplers'] for k in ('input', 'output')]
        ind = {id(p): 1 for m in j['meshes'] for p in m['primitives']}; acc, vis, out, mapa = [], [], bytearray(), {}
        def bloque(b, **k):
            out.extend(b'\0' * (-len(out) % 4)); vis.append(dict(buffer=0, byteOffset=len(out), byteLength=len(b), **k)); out.extend(b); return len(vis) - 1
        for d, k in usos:
            i = d[k]
            if i not in mapa:
                a = dict(j['accessors'][i]); a.pop('byteOffset', None); x = s.lee(i); w = x.dtype.itemsize * x.shape[1]; b = x.tobytes(); ex = {'target': 34963 if k == 'indices' else 34962} if k != 'inverseBindMatrices' else {}
                if w % 4 and k != 'indices': y = np.zeros((len(x), w + -w % 4), 'u1'); y[:, :w] = np.frombuffer(b, 'u1').reshape(len(x), w); b = y.tobytes(); ex['byteStride'] = y.shape[1]
                a['bufferView'] = bloque(b, **ex); mapa[i] = len(acc); acc.append(a)
            d[k] = mapa[i]
        for im in j.get('images', []):
            if 'bufferView' in im: v = j['bufferViews'][im['bufferView']]; im['bufferView'] = bloque(s.d[v.get('byteOffset', 0):][:v['byteLength']])
        j['accessors'], j['bufferViews'] = acc, vis; out.extend(b'\0' * (-len(out) % 4)); j['buffers'] = [{'byteLength': len(out)}]
        t = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); t += b' ' * (-len(t) % 4)
        open(ruta, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(out)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(out), b'BIN\0') + bytes(out))
