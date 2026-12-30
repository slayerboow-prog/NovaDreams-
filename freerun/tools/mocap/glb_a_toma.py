#!/usr/bin/env python3
"""Una animación de un .glb con el esqueleto UAL (Quaternius / Mesh2Motion, CC0) -> toma .npz como las de leefbx.py,
para pasarla por cuerpo_entero.py igual que una captura: matrices globales de cada hueso a 30 cuadros/s, con la pose
de reposo en el cuadro 0. Uso: glb_a_toma.py entrada.glb salida.npz [animación] [--anda]
--anda: la animación camina sin moverse del sitio; se le da el avance que piden los pies apoyados.
(Los .glb de Mesh2Motion van con compresión meshopt: quitarla antes, ver assets/mocap/CREDITS.md.)"""
import json, struct, sys
import numpy as np
from scipy.spatial.transform import Rotation as R

A = {"pelvis": "hip", "spine_02": "abdomen", "spine_03": "chest", "neck_01": "neck", "head": "head", "Head": "head"}
for s in "lr":
    A.update({f"clavicle_{s}": s + "Collar", f"upperarm_{s}": s + "Shldr", f"lowerarm_{s}": s + "ForeArm", f"hand_{s}": s + "Hand",
              f"thigh_{s}": s + "Thigh", f"calf_{s}": s + "Shin", f"foot_{s}": s + "Foot"})
Y = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)          # Blender (z arriba) -> glTF (y arriba)

def lee(ruta):
    b = open(ruta, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]

def acc(j, bin_, k):
    a = j['accessors'][k]; v = j['bufferViews'][a['bufferView']]
    T = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5126: np.float32, 5125: np.uint32}[a['componentType']]
    C = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0) or C * T().nbytes
    raw = np.frombuffer(bin_, np.uint8, st * (a['count'] - 1) + C * T().nbytes, o)
    x = np.stack([np.frombuffer(raw[i * st:i * st + C * T().nbytes].tobytes(), T) for i in range(a['count'])]).astype(float)
    if a.get('normalized'): x = np.maximum(x / {np.int8: 127., np.uint8: 255., np.int16: 32767., np.uint16: 65535.}[T], -1.)
    return x

def animaciones(ruta):
    return [a.get('name', '') for a in lee(ruta)[0].get('animations', [])]

def toma(ruta, anim=None, anda=False, fps=30.):
    j, bin_ = lee(ruta); N = j['nodes']
    an = j['animations'][0] if anim is None else next(a for a in j['animations'] if a.get('name') == anim)
    par = {c: i for i, x in enumerate(N) for c in x.get('children', [])}
    canal = {}; fin = 0.
    for c in an['channels']:
        s = an['samplers'][c['sampler']]; t = acc(j, bin_, s['input'])[:, 0]; v = acc(j, bin_, s['output'])
        if s.get('interpolation') == 'CUBICSPLINE': v = v.reshape(len(t), 3, -1)[:, 1]
        canal[(c['target']['node'], c['target']['path'])] = (t, v, s.get('interpolation', 'LINEAR')); fin = max(fin, t[-1])
    T = np.arange(0, fin + 1e-6, 1. / fps); F = len(T) + 1                      # cuadro 0 = reposo
    def muestra(i, que, base):
        if (i, que) not in canal: return np.repeat(np.array(base, float)[None], len(T), 0)
        t, v, modo = canal[(i, que)]
        if len(t) == 1: return np.repeat(v[:1], len(T), 0)
        if modo == 'STEP': return v[np.clip(np.searchsorted(t, T, 'right') - 1, 0, len(t) - 1)]
        if que == 'rotation':
            for k in range(1, len(v)):
                if v[k] @ v[k - 1] < 0: v[k] = -v[k]
        x = np.stack([np.interp(T, t, v[:, c]) for c in range(v.shape[1])], 1)
        return x / np.linalg.norm(x, axis=1, keepdims=True) if que == 'rotation' else x
    G = {}
    def glob(i):
        if i in G: return G[i]
        x = N[i]; L = np.zeros((F, 4, 4)); L[:, 3, 3] = 1
        r0 = x.get('rotation', [0, 0, 0, 1]); p0 = x.get('translation', [0, 0, 0]); s0 = x.get('scale', [1, 1, 1])
        if 'matrix' in x: m = np.array(x['matrix'], float).reshape(4, 4).T; L[:] = m
        else:
            L[0, :3, :3] = R.from_quat(r0).as_matrix() * np.array(s0); L[0, :3, 3] = p0
            L[1:, :3, :3] = R.from_quat(muestra(i, 'rotation', r0)).as_matrix() * np.array(s0); L[1:, :3, 3] = muestra(i, 'translation', p0)
        G[i] = L if i not in par else glob(par[i]) @ L
        return G[i]
    nom = {}
    for i, x in enumerate(N):
        if x.get('name') in A and A[x['name']] not in nom: nom[A[x['name']]] = i
    falta = set(A.values()) - set(nom)
    if falta: raise SystemExit(f"{ruta}: faltan huesos {sorted(falta)}")
    ns = sorted(nom); M = np.stack([glob(nom[b]) for b in ns], 1)                  # F x huesos x 4 x 4, glTF
    M[:, :, :3, :3] /= np.linalg.norm(M[:, :, :3, :3], axis=2, keepdims=True)
    if anda:      # el pie apoyado (el más bajo) no debe resbalar: lo que retrocede es lo que avanza el cuerpo
        pies = np.stack([M[1:, ns.index(s + 'Foot'), :3, 3] for s in "lr"], 1); v = np.gradient(pies, axis=0) * fps
        bajo = pies[:, :, 1].argmin(1); va = v[np.arange(len(bajo)), bajo][:, [0, 2]]
        quieto = np.abs(v[np.arange(len(bajo)), bajo][:, 1]) < .25
        vel = -np.median(va[quieto], axis=0) if quieto.sum() > 4 else np.zeros(2)
        M[1:, :, 0, 3] += (vel[0] * (T - T[0]))[:, None]; M[1:, :, 2, 3] += (vel[1] * (T - T[0]))[:, None]
    B = M.copy(); B[:, :, :3, :3] = Y.T @ M[:, :, :3, :3]; B[:, :, :3, 3] = M[:, :, :3, 3] @ Y      # a Blender, como leefbx.py
    return ns, B, float(fin)

if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    ns, M, fin = toma(a[0], a[2] if len(a) > 2 else None, '--anda' in sys.argv)
    np.savez_compressed(a[1], n=np.array(ns), M=M.astype(np.float32)); print(a[1], M.shape, round(fin, 2), 's')
