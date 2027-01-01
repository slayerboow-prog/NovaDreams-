"""Sombra del sol y cielo visible, calculados de antemano (el sol de la ciudad no se mueve): mapa_sol.png
R: cuánto sol llega al suelo · G: hasta qué altura sobre el suelo llega la sombra (0-51 m), para paredes y objetos · B: cielo visible
uso: sombras.py carpeta_del_barrio huellas.json"""
import os, sys, json, gzip, glob, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
A, HU = sys.argv[1].rstrip('/')+'/', sys.argv[2]; N = 1536; SOL = np.array((.368, .743, .559) if __import__('os').environ.get('CARACTER') == 'costa' else (.652, .44, -.758)); SOL /= np.linalg.norm(SOL)
m = json.load(gzip.open(A+'distrito.json.gz')); x0, z0, LAD = m['mapa']; BQ = [int(q) for q in sys.argv[3].split(',')] if len(sys.argv) > 3 else None
if BQ:      # ciudad grande: un bloque de 256 m con 24 de margen, calculado con 150 m más alrededor (las sombras de fuera también caen dentro)
    LB, MG, CX = m['sector_m']*m['por_bloque'], m['margen_mapa'], 150.0; T_ = np.load(sys.argv[4]); mapa0 = (x0, z0, LAD); x0, z0, LAD = BQ[0]*LB-MG-CX, BQ[1]*LB-MG-CX, LB+2*(MG+CX); N = round(1536*LAD/(LB+2*MG))
px = LAD/N; h = SOL[[0, 2]]; tg = SOL[1]/np.hypot(*h); h /= np.hypot(*h)
if BQ:
    from scipy.ndimage import map_coordinates
    nt = T_['h'].shape[0]; q_ = (np.arange(N)+.5)*px; f_ = lambda v, o: (v-float(o))/float(T_['lad'])*nt-.5; I_, J_ = np.meshgrid(f_(q_+z0, T_['z0']), f_(q_+x0, T_['x0']), indexing='ij'); G = map_coordinates(T_['h'], [I_, J_], order=1, mode='nearest').astype(np.float32)
else: al = Image.open(A+'mapa_alto.png').convert('RGB'); G = np.array(al.getchannel(0).convert('F').resize((N, N), Image.BICUBIC))/255*m.get('cota_mapa', (-12, 24))[1]+m.get('cota_mapa', (-12, 24))[0]
im = Image.new('F', (N, N), -99.0); dr = ImageDraw.Draw(im); P = lambda x, z: ((x-x0)/px, (z-z0)/px); L = []
for y, r in json.load(open(HU)): L.append((y, [P(*c) for c in r[0]], [[P(*c) for c in q] for q in r[1:]]))
arb = []
_fs = glob.glob(A+'s_*.json.gz')
if BQ: _k = lambda f: [int(v) for v in os.path.basename(f)[2:-8].split('_')]; _S = m['sector_m']; _fs = [f for f in _fs if (_k(f)[0]+1)*_S > x0 and _k(f)[0]*_S < x0+LAD and (_k(f)[1]+1)*_S > z0 and _k(f)[1]*_S < z0+LAD]
for f in _fs:
    d = json.load(gzip.open(f))
    for q in d['cajas']:
        _, x, y, z, a, b, c, g = q
        i, j = int((z-z0)/px), int((x-x0)/px)
        if min(a, c) < .25 or not (0 <= i < N and 0 <= j < N) or y-b/2 > G[i, j]+2.4 or y+b/2 < G[i, j]+.35: continue
        co, s = math.cos(g), math.sin(g); L.append((y+b/2, [P(x+u*co*a/2+w*s*c/2, z-u*s*a/2+w*co*c/2) for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))], []))
    for n, alt, ra in (('platano', 6.0, 3.0), ('palmera', 7.6, 2.0), ('naranjo', 2.2, 1.0), ('pino', 6.4, 2.6)): arb += [(e[0], e[2], alt*e[4], ra*e[4]) for e in d['piezas'].get(n, [])]
for y, r, hu in sorted(L, key=lambda q: q[0]):
    if len(r) > 2: dr.polygon(r, fill=float(y))
H = np.maximum(np.array(im), G)
def mueve(M, k):      # valor de M a k píxeles hacia el sol
    dx, dz = int(round(h[0]*k)), int(round(h[1]*k)); o = np.full_like(M, -99.0); a, b = slice(max(0, -dz), min(N, N-dz)), slice(max(0, -dx), min(N, N-dx)); o[a, b] = M[slice(a.start+dz, a.stop+dz), slice(b.start+dx, b.stop+dx)]; return o
S = np.maximum(mueve(H, 1)-tg*px, mueve(H, 2)-tg*px*2); k = 2      # doblando: en cada vuelta se mira el doble de lejos
while k*px*tg < 175 and k < N: S = np.maximum(S, mueve(S, k)-tg*px*k); k *= 2
sol = np.clip((G+.10-S)/.30+.5, 0, 1)
# copas de los árboles: elipses alargadas por el sol bajo, con claros
co = Image.new('L', (N, N), 0); dc = ImageDraw.Draw(co); rn = np.random.default_rng(5)
for x, z, alt, ra in arb:
    for _ in range(26):
        a, r = rn.uniform(0, 6.28), ra*math.sqrt(rn.uniform(0, 1)); y = alt+rn.uniform(-.35, .35)*ra; q = np.array((x+math.cos(a)*r, z+math.sin(a)*r))-h*y/tg; e = ra*rn.uniform(.22, .40); t = [(q+h*math.cos(w)*e*1.7+np.array((-h[1], h[0]))*math.sin(w)*e) for w in np.arange(0, 6.28, .7)]; dc.polygon([P(*c) for c in t], fill=255)
sol = np.minimum(sol, 1-.86*np.array(co)/255.)
b = lambda M, r: np.array(Image.fromarray((np.clip(M, 0, 1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r/px)))/255.
sol = b(sol, .16); alt = np.clip(S-G, 0, 51)/51
v = np.zeros((N, N))
for w in np.arange(0, 6.28, math.pi/4):
    h = np.array((math.cos(w), math.sin(w))); an = np.zeros((N, N))
    for t in (1.2, 3, 7, 15, 28): an = np.maximum(an, (mueve(H, max(1, t/px))-G)/t)
    v += 1/np.sqrt(1+np.maximum(an, 0)**2)/8      # parte del cielo que queda sobre el horizonte en esa dirección
v = b(v, .5)
o_ = Image.fromarray(np.dstack([sol*255, alt*255, v*255]).round().astype(np.uint8))
if BQ: c_ = round(CX/px); o_ = o_.crop((c_, c_, N-c_, N-c_)).resize((1536, 1536), Image.BILINEAR)
o_.save(A+('b_%d_%d_sol.png' % tuple(BQ) if BQ else 'mapa_sol.png'), optimize=True); print(A.split('/')[-2], 'px', round(px, 2), 'm · suelo al sol', round(float(sol[(im_ := np.array(im)) < -90].mean()), 2))
