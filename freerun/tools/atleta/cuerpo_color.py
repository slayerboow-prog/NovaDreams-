"""PROJECT FREERUN · color de piel del cuerpo base. Uso: python3 tools/atleta/cuerpo_color.py
Tronco y brazos salen de piel.jpg; piernas y pies, de la piel de MakeHuman (dominio público) llevada al mismo tono."""
import numpy as np
from PIL import Image, ImageFilter
R = 'assets/characters/'; A = np.asarray(Image.open(R + 'atleta/piel.jpg').convert('RGB')).astype('f4'); B_ = Image.open(R + 'athlete_real_skin_diffuse.png').convert('RGB')
B = np.asarray(B_.filter(ImageFilter.GaussianBlur(1.2))).astype('f4'); n = 2048
v, u = np.mgrid[0:n, 0:n] / n
z = (v > .30) & (v < .44) & (u > .20) & (u < .56); M = B[z].mean(0); m = A[z].mean(0); g = B[z].std(0)
from PIL import ImageDraw
import json, struct
b = open(R + 'atleta/cuerpo.glb', 'rb').read(); n_ = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n_]); D = b[28 + n_:]
def acc(i):
    q = J['accessors'][i]; w_ = J['bufferViews'][q['bufferView']]; c = {'SCALAR': 1, 'VEC2': 2}[q['type']]; return np.frombuffer(D, {5126: 'f4', 5125: 'u4'}[q['componentType']], q['count'] * c, w_['byteOffset']).reshape(-1, c)
k = Image.new('L', (n, n)); dr = ImageDraw.Draw(k)
for me in J['meshes'][:3]:
    q = me['primitives'][0]; U = acc(q['attributes']['TEXCOORD_0']) * n
    for t in acc(q['indices']).reshape(-1, 3): dr.polygon([tuple(U[c]) for c in t], fill=255)
K = (np.asarray(k) > 0).astype('f4')
def borra(x, r):
    for e in (0, 1):
        q = np.cumsum(np.pad(x.astype('f8'), [(r + 1, r) if k_ == e else (0, 0) for k_ in (0, 1)], mode='edge'), e); t_ = 2 * r + 1
        x = (np.take(q, range(t_, q.shape[e]), e) - np.take(q, range(0, q.shape[e] - t_), e)) / t_
    return x
den = borra(borra(K, 45), 45) + 1e-4
base = np.stack([borra(borra(B[..., c] * K, 45), 45) / den for c in range(3)], -1)      # claridad media de cada zona: la pierna y el pie quedan iguales
C = m * (1 + (B - base) / np.maximum(base, 8) * .9); C = np.clip(C, m * np.where(v < .862, .87, .6)[..., None], m * 1.2)      # en la pierna, sin la franja oscura del tobillo
C = np.where(K[..., None] > 0, C, m)
w = np.clip((v - .44) / .05, 0, 1); w = (w * w * (3 - 2 * w))[..., None]
O = A * (1 - w) + C * w
for cu in (.3235, .4355):
    f = np.exp(-(((u - cu) ** 2 + (v - .3015) ** 2) / .0125 ** 2)).clip(0, 1)[..., None]; f = np.minimum(f * 1.35, 1); O = O * (1 - .92 * f) + (m * np.array([.90, .80, .77])) * .92 * f
Image.fromarray(O.clip(0, 255).astype('u1')).save(__import__('sys').argv[1], quality=90); print(m, M, g)
