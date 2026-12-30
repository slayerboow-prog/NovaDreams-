"""Sombra del sol y cielo visible, calculados de antemano (el sol de la ciudad no se mueve): mapa_sol.png
R: cuánto sol llega al suelo · G: hasta qué altura sobre el suelo llega la sombra (0-51 m), para paredes y objetos · B: cielo visible
uso: sombras.py carpeta_del_barrio huellas.json"""
import sys, json, gzip, glob, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
A, HU = sys.argv[1].rstrip('/')+'/', sys.argv[2]; N = 1536; SOL = np.array((.652, .44, -.758)); SOL /= np.linalg.norm(SOL)
m = json.load(gzip.open(A+'distrito.json.gz')); x0, z0, LAD = m['mapa']; px = LAD/N; h = SOL[[0, 2]]; tg = SOL[1]/np.hypot(*h); h /= np.hypot(*h)
al = Image.open(A+'mapa_alto.png').convert('RGB'); G = np.array(al.getchannel(0).convert('F').resize((N, N), Image.BICUBIC))/255*24-12
im = Image.new('F', (N, N), -99.0); dr = ImageDraw.Draw(im); P = lambda x, z: ((x-x0)/px, (z-z0)/px); L = []
for y, r in json.load(open(HU)): L.append((y, [P(*c) for c in r[0]], [[P(*c) for c in q] for q in r[1:]]))
arb = []
for f in glob.glob(A+'s_*.json.gz'):
    d = json.load(gzip.open(f))
    for q in d['cajas']:
        _, x, y, z, a, b, c, g = q
        i, j = int((z-z0)/px), int((x-x0)/px)
        if min(a, c) < .25 or not (0 <= i < N and 0 <= j < N) or y-b/2 > G[i, j]+2.4 or y+b/2 < G[i, j]+.35: continue
        co, s = math.cos(g), math.sin(g); L.append((y+b/2, [P(x+u*co*a/2+w*s*c/2, z-u*s*a/2+w*co*c/2) for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))], []))
    for n, alt, ra in (('platano', 6.0, 3.0), ('palmera', 7.6, 2.0), ('naranjo', 2.2, 1.0)): arb += [(e[0], e[2], alt*e[4], ra*e[4]) for e in d['piezas'].get(n, [])]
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
Image.fromarray(np.dstack([sol*255, alt*255, v*255]).round().astype(np.uint8)).save(A+'mapa_sol.png', optimize=True); print(A.split('/')[-2], 'px', round(px, 2), 'm · suelo al sol', round(float(sol[(im_ := np.array(im)) < -90].mean()), 2))
