"""PROFECT FREERUNN · protagonista v3: estilo cartoon pintado y limpio con los colores de la referencia maestra.

  python3 tools/athlete/v3_style.py

Repinta las texturas del atleta sobre las mismas UV que la v2 (máscaras de /opt/mh/out/v2:
oclusión horneada y v2_uv.json) y las escribe directamente en assets/characters/ (las que el
glTF importado usa). Diseño propio de PROFECT FREERUNN:
  camiseta de tirantes azul eléctrico, paneles laterales naranjas, ribete y logo P blancos
  pantalón cargo carbón azulado con costuras marcadas y bolsillos con botón naranja
  zapatillas blancas con detalles naranjas y suela azul oscuro
  piel suave pintada (sin poros: luz y sombra amplias, músculos marcados con suavidad)
  pelo castaño con mechones pintados
Sin ruido fino ni tramas: superficies limpias que se leen bien en una pantalla de móvil.
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
MH = "/opt/mh/assets"
V2 = "/opt/mh/out/v2"
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "characters")

# Paleta de la referencia maestra del protagonista: camiseta de tirantes negra con la P blanca,
# cargo negro, zapatillas blancas con negro, pelo castaño y piel morena
BLACK = np.array([0.045, 0.045, 0.055], np.float32)
GREY = np.array([0.2, 0.2, 0.23], np.float32)          # franja lateral y costuras
WHITE = np.array([0.95, 0.95, 0.93], np.float32)
CHAR = np.array([0.06, 0.06, 0.07], np.float32)       # negro del cargo
NAVY = np.array([0.06, 0.09, 0.2], np.float32)


def load(p, size, mode="RGB"):
    im = Image.open(p).convert(mode)
    if im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def save_png(a, name, alpha=None):
    a = np.clip(a, 0, 1)
    if alpha is not None:
        a = np.concatenate([a, alpha[..., None]], -1)
    Image.fromarray((a * 255).astype(np.uint8)).save(os.path.join(OUT, name))


def save_jpg(a, name):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name), quality=92, subsampling=0)


def blur(a, r):
    if a.ndim == 3:
        return np.stack([blur(a[..., c], r) for c in range(a.shape[2])], -1)
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.rfftfreq(a.shape[1])[None, :]
    g = np.exp(-2.0 * (math.pi * r) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape).astype(np.float32)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def uv_mask(faces, n, label):
    m = Image.new("F", (n, n), 0.0)
    dr = ImageDraw.Draw(m)
    for f in faces:
        if f["l"] == label:
            dr.polygon([(u * n, (1 - w) * n) for u, w in f["uv"]], fill=1.0)
    return np.asarray(m, dtype=np.float32)


def flat_normal(n):
    return np.full((n, n, 3), [0.5, 0.5, 1.0], np.float32)


def soften_normal(nrm, k):
    """Normal más plana (pliegues grandes, sin detalle fino)."""
    d = blur(nrm * 2 - 1, 2.0)
    d[..., :2] *= k
    d /= np.linalg.norm(d, axis=-1, keepdims=True) + 1e-6
    return d * 0.5 + 0.5


def painted_ao(name, n, lo):
    """Oclusión ancha y suave (sombra pintada), entre lo y 1."""
    ao = blur(load(f"{V2}/{name}", n, "L"), 3.0)
    return lo + (1 - lo) * smoothstep(0.15, 0.95, ao)


UV = json.load(open(V2 + "/v2_uv.json"))

# ------------------------------------------------------------------ piel
N = 2048
skin = load(V2 + "/skin_diffuse.jpg", N)
base = blur(skin, 9.0)                                          # sin poros ni manchas
lum = base.mean(-1, keepdims=True)
tone = np.array([0.8, 0.5, 0.33], np.float32)                   # moreno cálido (referencia)
shade = np.clip(lum / (lum.mean() + 1e-6), 0.55, 1.25)
col = tone * (0.45 + 0.55 * shade)
curv = blur(load(V2 + "/curv_body.png", N, "L"), 4.0)          # relieve muscular (suave)
col *= (0.86 + 0.28 * smoothstep(0.3, 0.7, curv))[..., None]
# labios y mejillas algo más cálidos (lo que en la original era más rojo)
red = np.clip(base[..., 0] - base[..., 2] * 1.05 - 0.18, 0, 1)[..., None]
col = col * (1 - red) + np.array([0.86, 0.45, 0.4]) * red
# conserva el cuero cabelludo oscuro y ojos/cejas de la v2 donde la original es muy oscura
dark = smoothstep(0.22, 0.12, skin.mean(-1))[..., None]
col = col * (1 - dark) + skin * dark
save_png(col, "athlete_skin_diffuse.png", load(OUT + "/athlete_skin_diffuse.png", N, "RGBA")[..., 3])
save_jpg(flat_normal(1024) * 0.5 + soften_normal(load(V2 + "/skin_normal.jpg", 1024), 0.25) * 0.5, "athlete_skin_normal.jpg")

# ------------------------------------------------------------------ camiseta de tirantes
N = 1024
src = load(OUT + "/athlete_top_diffuse.png", N, "RGBA")
alpha = src[..., 3]
panel = blur(uv_mask(UV["top"], N, "panel"), 1.2)
trim = np.clip((blur(uv_mask(UV["top"], N, "trim"), 1.0) - 0.35) * 2.5, 0, 1)
logo = smoothstep(0.55, 0.8, src[..., :3].mean(-1)) * (1 - trim) * (1 - panel)   # logo P blanco de la v2
ao = painted_ao("ao_top.png", N, 0.62)
yy = np.linspace(1.08, 0.92, N, dtype=np.float32)[:, None, None]                # degradado suave
col = BLACK * yy
col = col * (1 - panel[..., None]) + GREY * panel[..., None]
col = col * (1 - trim[..., None]) + (BLACK * 1.6) * trim[..., None]
col = col * (1 - logo[..., None]) + WHITE * logo[..., None]
col *= ao[..., None]
save_png(col, "athlete_top_diffuse.png", alpha)
save_jpg(soften_normal(load(V2 + "/top_normal.jpg", N), 0.5), "athlete_top_normal.jpg")

# ------------------------------------------------------------------ pantalón cargo
src = load(MH + "/clothes/male_worksuit01/male_worksuit01_diffuse.png", N)
L = src.mean(-1)
seams = np.clip((L - blur(L, 3.0)) * 5.0, 0, 1)                 # costuras del original
alpha = load(OUT + "/athlete_pants_diffuse.png", N, "RGBA")[..., 3]
ao = painted_ao("ao_pants.png", N, 0.55)
col = CHAR * ao[..., None]
col = col * (1 - seams[..., None]) + GREY * seams[..., None]
save_png(col, "athlete_pants_diffuse.png", alpha)
save_jpg(soften_normal(load(V2 + "/pants_normal.jpg", N), 0.6), "athlete_pants_normal.jpg")

# ------------------------------------------------------------------ bolsillos cargo
N = 256
c = tuple(int(v * 255) for v in CHAR * 0.9)
img = Image.new("RGB", (N, N), c)
d = ImageDraw.Draw(img)
for half in (0, 1):
    x0 = half * N // 2
    w = N // 2
    d.rectangle([x0 + 6, 6, x0 + w - 7, N - 7], outline=tuple(int(v * 255) for v in GREY * 1.5), width=2)
    d.rectangle([x0 + 2, int(N * 0.62), x0 + w - 3, N - 3], fill=tuple(int(v * 255) for v in CHAR * 0.75))
    d.line([(x0 + 2, int(N * 0.62)), (x0 + w - 3, int(N * 0.62))], fill=(20, 22, 30), width=3)
    d.ellipse([x0 + w // 2 - 7, int(N * 0.70), x0 + w // 2 + 7, int(N * 0.70) + 14], fill=tuple(int(v * 255) for v in GREY * 2.0))
col = np.asarray(img, np.float32)[::-1] / 255.0
col = col * (0.7 + 0.3 * blur(load(V2 + "/ao_pocket.png", N, "L"), 2.0))[..., None]
save_jpg(col, "athlete_pocket_diffuse.jpg")

# ------------------------------------------------------------------ zapatillas
N = 1024
s = load(MH + "/clothes/shoes05/shoes05_diffuse.png", N)
mx = s.max(-1)
mn = s.min(-1)
sat = (mx - mn) / (mx + 1e-4)
lum = blur(s.mean(-1), 1.5)
green = blur(((s[..., 1] > s[..., 0] * 1.15) & (sat > 0.25)).astype(np.float32), 1.0)[..., None]
dark = blur((s.mean(-1) < 0.42).astype(np.float32), 1.0)[..., None]
col = WHITE * (0.82 + 0.18 * smoothstep(0.3, 0.9, lum))[..., None]
col = col * (1 - dark) + BLACK * dark
col = col * (1 - green) + BLACK * green
col *= painted_ao("ao_shoes.png", N, 0.6)[..., None]
alpha = load(OUT + "/athlete_shoes_diffuse.png", N, "RGBA")[..., 3]
save_png(col, "athlete_shoes_diffuse.png", alpha)

# ------------------------------------------------------------------ pelo
hp = load(MH + "/hair/short02/short02_diffuse.png", 1024, "RGBA")
lum = blur(hp[..., :3].mean(-1), 1.2)
inside = hp[..., 3] > 0.5
ln = (lum - lum[inside].mean()) / (lum[inside].std() + 1e-6)
band = smoothstep(0.2, 1.2, ln)                                  # mechones claros pintados
tone = np.array([0.15, 0.095, 0.06], np.float32)           # castaño chocolate de la referencia
hi = np.array([0.38, 0.25, 0.15], np.float32)
rgb = tone[None, None] * (1 - band[..., None]) + hi * band[..., None]
save_png(rgb, "athlete_hair_diffuse.png", hp[..., 3])
print("v3 style ok")
