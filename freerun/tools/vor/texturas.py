# Texturas de VOR. python3 tools/vor/texturas.py <proyecto>   (todo procedural)
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
O = sys.argv[1] + "/assets/vor/"
rng = np.random.default_rng(417)
def fbm(h, w, base, oct=6, g=.55, per=True, seed=0, ridge=False):
    r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); a = 1; tot = 0
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    for o in range(oct):
        ny, nx = max(2, int(base * 2 ** o * h / w)) if h != w else base * 2 ** o, base * 2 ** o
        if nx > w: break
        n = r.normal(size=(ny, nx)).astype(np.float32)
        v = map_coordinates(n, [y * ny / h, x * nx / w], order=3 if o < 3 else 1, mode='grid-wrap')
        if ridge: v = 1 - 2 * np.abs(v) / 1.2
        out += v * a; tot += a * a; a *= g
    return out / tot ** .5
sig = lambda x: 1 / (1 + np.exp(-x)); sv = lambda a, n, q=88: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(O + n, quality=q)
# --- ruido sobre la esfera
def f3(p, k, oct, g, seed):
    r = np.random.default_rng(seed); o = 0; a = 1; t = 0
    for i in range(oct):
        v = r.normal(size=(64, 64, 64)).astype(np.float32); o = o + a * map_coordinates(v, [(p[..., j] * k * 2 ** i + 7 * i) for j in range(3)], order=1 if i > 2 else 3, mode='grid-wrap'); t += a * a; a *= g
    return o / t ** .5
def esfera(H, W):
    th = np.linspace(0, np.pi, H)[:, None]; ph = np.linspace(0, 2 * np.pi, W, endpoint=False)[None]
    return np.stack([np.sin(th) * np.sin(ph), np.cos(th) * np.ones_like(ph), -np.sin(th) * np.cos(ph)], -1).astype(np.float32), th, ph
# --- galaxias (atlas 2x2 de 1024): dorada, azul-violeta, azul pálida, remolino
def galaxia(n, brazos, tw, core, c1, c2, seed, esp=.55):
    y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1; r = np.hypot(x, y) + 1e-6; a = np.arctan2(y, x)
    t = fbm(n, n, 4, 7, .62, seed=seed); l = np.log(r + .035)
    # ruido estirado a lo largo de los brazos
    A = (a + tw * l) / (2 * np.pi) * brazos; ns = map_coordinates(fbm(1024, 1024, 8, 7, .6, seed=seed + 1), [(A % 1) * 1024, ((l * .34) % 1) * 1024], order=1, mode='grid-wrap')
    s = .5 + .5 * np.cos(brazos * (a + tw * l) + t * .8); arm = s ** 2.2 * (1 + .55 * ns) + .12 * (1 + t * .5)
    polvo = np.clip(ns * .9 + .2, 0, 1) * (.5 + .5 * np.cos(brazos * (a + tw * l) + 1.2)) ** 3
    e = np.exp(-r / .42) * 1.7 * np.clip(arm, 0, None) * (1 - .75 * polvo); e *= np.clip((1 - r) * 3.2, 0, 1) ** 1.5
    k = np.exp(-(r / .07) ** 1.1) * 1.7 + np.exp(-r / .13) * .35
    q = np.clip(r * 1.7 + .12 * t, 0, 1)[..., None]; col = np.array(c1) * (1 - q) + np.array(c2) * q
    im = e[..., None] * col * 1.5 + k[..., None] * np.array(core)
    st = np.random.default_rng(seed + 3).uniform(size=(n, n)); est = gaussian_filter((st > .9988) * rng.uniform(.3, 1, (n, n)), .75) * 7 * np.clip(e * 2.5, 0, 1)
    return np.clip(1 - np.exp(-(im + est[..., None] * .8) * 1.35), 0, 1)
N = 1024
g = [galaxia(N, 2, 3.6, (1, .86, .6), (1, .62, .25), (.75, .30, .08), 31), galaxia(N, 2, 2.6, (.95, .85, 1), (.72, .35, 1), (.12, .42, 1.), 51), galaxia(N, 2, 3.2, (1, .93, .8), (.65, .72, 1), (.25, .38, .9), 71), galaxia(N, 3, 2.2, (1, .8, .95), (.9, .45, .8), (.35, .2, .75), 91)]
sv(np.concatenate([np.concatenate(g[:2], 1), np.concatenate(g[2:], 1)], 0), "galaxias.jpg", 90)
# --- cielo: nebulosas en panorama (sin polos deformados: ruido 3D)
H, Wd = 1024, 2048; th = np.linspace(0, np.pi, H)[:, None]; ph = np.linspace(0, 2 * np.pi, Wd, endpoint=False)[None]
D = np.stack([np.sin(th) * np.sin(ph), np.cos(th) * np.ones_like(ph), -np.sin(th) * np.cos(ph)], -1).astype(np.float32)
q = np.stack([f3(D, 2.2, 3, .55, s) for s in (1, 2, 3)], -1); E = D + q * .16
n = f3(E, 3.0, 7, .60, 11); m = f3(E + .3, 1.6, 5, .55, 12); fil = 1 - np.abs(f3(E, 2.6, 6, .58, 13)) * 1.5
fil = np.clip(fil, 0, 1) ** 3.2; pol = np.clip(f3(E, 4.5, 6, .62, 14) * .6 + .3, 0, 1)
az = np.clip(D[..., 0] * .9 + .35 + m * .35, 0, 1); calor = np.clip(.34 + m * .45, 0, 1) ** 1.6      # azul y violeta; el oro, en vetas sueltas
base = np.array([.010, .012, .028]); im = base + 0 * D
nv = np.clip(n * .55 + .25 + m * .3, 0, 2) ** 1.7 * (1 - .75 * pol)
im = im + nv[..., None] * (az[..., None] * np.array([.07, .13, .36]) + (1 - az[..., None]) * np.array([.17, .09, .06])) * 1.0
im = im + (np.clip(m * .7 + .1, 0, 1.5) * np.clip(n + .4, 0, 2) * az)[..., None] * np.array([.17, .06, .30]) * .8
im = im + (fil * np.clip(m + .5, 0, 1.6))[..., None] * (calor[..., None] * np.array([1., .56, .22]) + (1 - calor[..., None]) * np.array([.22, .30, .62])) * .42
im = im + (calor ** 1.5 * np.clip(.55 + n * .35, 0, 2) * (1 - .6 * pol))[..., None] * np.array([.62, .34, .13]) * .85
st = np.random.default_rng(3).uniform(size=(H, Wd)) > 1 - .0045 * np.maximum(np.sin(th), .05); s2 = gaussian_filter(st * np.random.default_rng(4).pareto(2.2, (H, Wd)), .6)[..., None]
im = im + s2 * np.array([.9, .92, 1.]) * .25
sv(1 - np.exp(-im * 1.5), "cielo.jpg", 92)
# hebras: ruido muy estirado en v (R: finas, G: anchas, B: ruido isótropo)
def heb(nx, ny, seed):
    r = np.random.default_rng(seed); y, x = np.mgrid[0:512, 0:512].astype(np.float32); o = 0; a = 1
    wx = fbm(512, 512, 2, 3, .5, seed=seed + 9) * 13
    for i in range(3):
        v = r.normal(size=(ny * 2 ** i, nx * 2 ** i)); o = o + a * map_coordinates(v, [y * ny * 2 ** i / 512, (x + wx) * nx * 2 ** i / 512], order=3 if i < 2 else 1, mode='grid-wrap'); a *= .6
    return 1 - np.clip(np.abs(o) / 1.15, 0, 1)
b = fbm(512, 512, 6, 6, .6, seed=77); sv(np.dstack([heb(30, 3, 1), heb(9, 2, 2), np.clip(b * .22 + .5, 0, 1)]), "hebras.png")
