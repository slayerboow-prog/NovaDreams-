"""Calma los gestos de diálogo: las capturas de «explicar» y «discutir» son de teatro (brazos muy abiertos, manos por encima
de la cabeza). Aquí cada brazo se acerca a una postura de conversación tranquila (la media de idle_talking), el tronco y la
cabeza se mueven menos y todo se suaviza. Guarda el original en tools/mocap/act_orig/ la primera vez, así se puede repetir sin acumular.

uso: python3 -I tools/mocap/actuacion_calma.py [clip:parte ...]
"""
import json, sys, os
import numpy as np
D = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'mocap', 'cuerpo', 'act')
POR_DEFECTO = {'habla_explica': 0.42, 'discute_a': 0.50, 'discute_b': 0.50, 'senala_y_avisa': 0.55, 'habla_andando_a': 0.6, 'habla_andando_b': 0.6}
BRAZO = ['upperarm', 'lowerarm', 'hand']
TRONCO = ['spine_01', 'spine_02', 'spine_03', 'neck_01', 'Head']

def norm(a): return a / np.linalg.norm(a, axis=-1, keepdims=True)
def media(a):
    a = norm(a); a = a * np.sign(a @ a[0])[:, None]
    return norm(a.mean(0))
def slerp(a, b, t):
    b = b * np.sign((a * b).sum(-1, keepdims=True) + 1e-12)
    d = np.clip((a * b).sum(-1, keepdims=True), -1, 1); th = np.arccos(d)
    s = np.sin(th); s[s < 1e-5] = 1
    r = (np.sin((1 - t) * th) * a + np.sin(t * th) * b) / s
    return norm(np.where(th < 1e-5, a + t * (b - a), r))
def suaviza(a, sig):
    a = a.copy()
    for i in range(1, len(a)):
        if (a[i] * a[i - 1]).sum() < 0: a[i] = -a[i]
    k = np.exp(-0.5 * (np.arange(-int(3 * sig), int(3 * sig) + 1) / sig) ** 2); k /= k.sum()
    p = np.pad(a, ((len(k) // 2, len(k) // 2), (0, 0)), mode='edge')
    return norm(np.stack([np.convolve(p[:, c], k, mode='valid') for c in range(4)], 1))

ref = json.load(open(os.path.join(D, 'idle_talking.json')))
RQ = np.array(ref['q']); RH = ref['huesos']
O = os.path.join(os.path.dirname(__file__), 'act_orig'); os.makedirs(O, exist_ok=True)
pares = dict(x.split(':') for x in sys.argv[1:]) or POR_DEFECTO
for clip, parte in pares.items():
    parte = float(parte); ruta = os.path.join(D, clip + '.json'); d = json.load(open(ruta))
    ro = os.path.join(O, clip + '.json')
    if not os.path.exists(ro): json.dump(d['q'], open(ro, 'w'), separators=(',', ':'))
    q = np.array(json.load(open(ro)), dtype=float); H = d['huesos']
    for k, h in enumerate(H):
        a = norm(q[:, k * 4:k * 4 + 4])
        if h.startswith('clavicle'):
            a = np.repeat(media(RQ[:, RH.index(h) * 4:RH.index(h) * 4 + 4])[None], len(a), 0)
        elif any(h.startswith(b) for b in BRAZO):
            r = media(RQ[:, RH.index(h) * 4:RH.index(h) * 4 + 4])
            a = suaviza(slerp(np.repeat(r[None], len(a), 0), a, parte), 2.5)
        elif h in TRONCO:
            a = suaviza(slerp(np.repeat(media(a)[None], len(a), 0), a, min(1.0, parte + 0.2)), 3.0)
        else:
            continue
        q[:, k * 4:k * 4 + 4] = a
    d['q'] = [[round(float(v), 5) for v in f] for f in q]
    json.dump(d, open(ruta, 'w'), separators=(',', ':'))
    print(clip, parte, len(q))
