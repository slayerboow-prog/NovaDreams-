#!/usr/bin/env python3
"""Mide si el pantalón sale por fuera de la camiseta en el juego de verdad.
Uso: circuito … --solo=comparar --previa=no --huesos=/ruta/h.bin ; asoma.py /ruta/h.bin [cada]"""
import sys, numpy as np
sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/mocap'); import cuerpo_entero as ce
def piezas(glb=ce.GLB):
    import json, struct
    b = open(glb, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]; out = {}
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        T = {5126: '<f4', 5123: '<u2', 5121: 'u1', 5125: '<u4'}[a['componentType']]; C = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]; w = np.dtype(T).itemsize * C; st = v.get('byteStride', w)
        r = np.lib.stride_tricks.as_strided(np.frombuffer(d, 'u1', offset=o, count=st * (a['count'] - 1) + w), (a['count'], w), (st, 1)); return np.frombuffer(r.tobytes(), T).reshape(-1, C)
    for x in j['nodes']:
        if 'mesh' not in x or 'skin' not in x: continue
        m = j['meshes'][x['mesh']]; sk = j['skins'][x['skin']]; ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); js = [j['nodes'][k]['name'] for k in sk['joints']]
        for p in m['primitives']:
            A = p['attributes']; J = [acc(A['JOINTS_0'])]; W = [acc(A['WEIGHTS_0'])]
            if 'JOINTS_1' in A: J.append(acc(A['JOINTS_1'])); W.append(acc(A['WEIGHTS_1']))
            W = np.hstack(W).astype(float); esc = W.sum(1, keepdims=True)
            if m['name'] in out and len(out[m['name']]['P']) > j['accessors'][A['POSITION']]['count']: continue      # se queda la pieza grande, no los ribetes
            out[m['name']] = dict(js=js, ib=ib, P=acc(A['POSITION']).astype(float), J=np.hstack(J).astype(int), W=W / esc, F=acc(p['indices']).reshape(-1, 3).astype(int), uv=acc(A['TEXCOORD_0']) if 'TEXCOORD_0' in A else None, col=acc(A['COLOR_0']).astype(float) if 'COLOR_0' in A else None)
    return out
def posa(p, G):
    M = np.array([G[k] for k in p['js']]) @ p['ib']; return np.einsum('vk,vkij,vj->vi', p['W'], M[p['J']], np.c_[p['P'], np.ones(len(p['P']))])[:, :3]
def lee(ruta):
    nb = open(ruta + '.txt').read().split('\n')[:-1]; a = np.fromfile(ruta, '<f4'); a = a[:len(a) // (1 + 12 * len(nb)) * (1 + 12 * len(nb))].reshape(-1, 1 + 12 * len(nb)); q = a[:, 1:].reshape(len(a), -1, 4, 3)
    G = np.zeros((len(a), len(nb), 4, 4)); G[..., :3, :] = q.transpose(0, 1, 3, 2); G[..., 3, 3] = 1; return a[:, 0], nb, G
def cruza(O, D, A, B, C):
    """Primer y último corte de cada rayo O + t·D con los triángulos (t; inf / -inf si no hay)."""
    e1, e2 = B - A, C - A; lo = np.full(len(O), np.inf); hi = np.full(len(O), -np.inf)
    for k in range(len(O)):
        h = np.cross(D[k], e2); a = (e1 * h).sum(1); ok = np.abs(a) > 1e-12; f = np.where(ok, 1 / np.where(ok, a, 1), 0); s = O[k] - A; u = f * (s * h).sum(1); q = np.cross(s, e1); v = f * (q @ D[k]); t = f * (e2 * q).sum(1)
        t = t[ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .15)]
        if len(t): lo[k], hi[k] = t.min(), t.max()
    return lo, hi
if __name__ == '__main__':
    T, nb, GG = lee(sys.argv[1]); P = piezas(); cada = int(sys.argv[2]) if len(sys.argv) > 2 else 8; AT = ce.AT; R0 = {b: AT.G0[i] for b, i in AT.nom.items()}; t, p = P['camiseta'], P['pantalon']
    X = posa(p, R0); hem = np.percentile(posa(t, R0)[:, 1], .5); sel = np.flatnonzero((X[:, 1] > hem + .01) & (X[:, 1] < 1.06))[::5]; p = dict(p, P=p['P'][sel], J=p['J'][sel], W=p['W'][sel]); X = X[sel]
    c = AT.p0['thigh_l']; w = np.clip((X[:, 1] - .84) / .12, 0, 1); eje = np.c_[np.sign(X[:, 0]) * abs(c[0]) * (1 - w), X[:, 1], np.full(len(X), c[2])]; o = dict(p, P=eje); tot = 0      # centro de la pierna (abajo) o de la cadera (arriba)
    print('bajo en reposo', hem.round(3), 'muestras', len(sel))
    for k in range(0, len(T), cada):
        G = dict(zip(nb, GG[k])); V = posa(t, G); Q = posa(p, G); O = posa(o, G); F = V[t['F']]; lo, hi = cruza(O, Q - O, F[:, 0], F[:, 1], F[:, 2]); b = (hi < 1) & np.isfinite(lo); d = (1 - hi) * np.linalg.norm(Q - O, axis=1); b &= d > .002; tot += b.sum()
        if b.any(): print('t %6.2f  asoman %3d  máx %.1f cm · delante %d detrás %d izq %d der %d' % (T[k], b.sum(), 100 * d[b].max(), (X[b][:, 2] > .05).sum(), (X[b][:, 2] < -.02).sum(), (X[b][:, 0] > 0).sum(), (X[b][:, 0] < 0).sum()))
    print('TOTAL', tot)
