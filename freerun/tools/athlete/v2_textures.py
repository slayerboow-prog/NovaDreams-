"""PROFECT FREERUNN · protagonista v2. Paso 2 de 3 (Python del sistema: numpy + Pillow).

  python3 tools/athlete/v2_textures.py

Pinta las texturas PBR del atleta a partir de los recursos CC0 de MakeHuman (/opt/mh) y de lo
horneado en Blender (/opt/mh/out/v2): oclusión ambiental y datos UV (v2_uv.json).
  skin_*   piel (2048) con oclusión, cuero cabelludo oscuro bajo el pelo, poros y brillo
  top_*    camiseta de tirantes negra: paneles laterales grises, ribete blanco, logo P (1024)
  pants_*  pantalón cargo negro con costuras y pliegues del original (1024)
  pocket   bolsillos cargo: tapeta, pespunte y botón de presión (256)
  shoes    zapatillas blancas y negras (1024)
  hair     pelo castaño oscuro (conserva el alfa de los mechones)
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

MH = "/opt/mh/assets"
V2 = os.environ.get("ATH_OUT", "/opt/mh/out/v2")
rng = np.random.default_rng(11)

def load(p, size, mode="RGB"):
    im = Image.open(p).convert(mode)
    if im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0

def save(a, name, q=92):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f"{V2}/{name}.jpg", quality=q, subsampling=0)

def blur(a, r):
    if a.ndim == 3:
        return np.stack([blur(a[..., c], r) for c in range(a.shape[2])], -1)
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.rfftfreq(a.shape[1])[None, :]
    g = np.exp(-2.0 * (math.pi * r) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape).astype(np.float32)

def noise(n, sigma, amp=1.0):
    x = rng.standard_normal((n, n)).astype(np.float32)
    x = blur(x, sigma) if sigma > 0 else x
    return x / (x.std() + 1e-6) * amp

def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def normal_from_height(h, k):
    gy, gx = np.gradient(h)
    nx, ny, nz = -gx * k, gy * k, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / l, ny / l, nz / l], -1) * 0.5 + 0.5

def combine_normals(base, detail, w):
    b = base * 2 - 1
    d = detail * 2 - 1
    o = b + np.concatenate([d[..., :2] * w, np.zeros_like(d[..., 2:])], -1)
    return o / (np.linalg.norm(o, axis=-1, keepdims=True) + 1e-6) * 0.5 + 0.5

def uv_mask(faces, n, label, value_fn=None):
    m = Image.new("F", (n, n), 0.0)
    dr = ImageDraw.Draw(m)
    for f in faces:
        if f["l"] != label:
            continue
        v = value_fn(f) if value_fn else 1.0
        if v > 0:
            dr.polygon([(u * n, (1 - w) * n) for u, w in f["uv"]], fill=float(v))
    return np.asarray(m, dtype=np.float32)

def weave_normal(n, period, k):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    h = 0.5 * np.sin(xx * 2 * math.pi / period) * np.sin(yy * 2 * math.pi / period) + 0.35 * noise(n, 0.6)
    return normal_from_height(h, k)

UV = json.load(open(V2 + "/v2_uv.json"))

# ------------------------------------------------------------------ piel
N = 2048
skin = load(MH + "/skins/young_caucasian_male/young_lightskinned_male_diffuse.png", N)
skin = skin * np.array([1.0, 0.9, 0.8], np.float32) ** 0.9          # algo de bronceado (deportista al aire libre)
ao = blur(load(V2 + "/ao_body.png", N, "L"), 1.0)
skin *= (1.0 - 0.7 * (1.0 - ao))[..., None]
# Definición muscular: la curvatura horneada (pointiness) oscurece los surcos entre músculos
# (deltoides, bíceps, tríceps, antebrazo, pectoral) y aclara los relieves, como en la referencia
cim = Image.open(V2 + "/curv_body.png")
cv = np.asarray(cim, np.float32)
cv = (cv / 65535.0) if cv.max() > 255 else (cv / 255.0)
if cv.ndim == 3:
    cv = cv.mean(-1)
if cv.shape[0] != N:
    cv = np.asarray(Image.fromarray(cv).resize((N, N), Image.BILINEAR), np.float32)
cv_band = blur(cv, 2.5) - blur(cv, 22.0)                  # forma de los músculos (no el ruido de la malla)
cv_band /= (np.abs(cv_band).mean() * 2.5 + 1e-6)
skin *= np.clip(1.0 + 0.26 * cv_band, 0.7, 1.16)[..., None]
# Cuero cabelludo oscuro bajo el pelo (entre los mechones no se ve piel clara)
ez = UV["ez"]
cy = UV["hc"][1]
def scalp_w(f):
    w = 0.0
    for x, y, z in f["p"]:
        phi = math.atan2(abs(x), -(y - cy))
        hl = np.interp(phi, [0.0, 0.6, 1.0, 1.4, 1.9, 2.4, math.pi], [0.07, 0.06, 0.035, 0.0, -0.03, -0.06, -0.085])
        ear = abs(x) > 0.075 and ez - 0.06 < z < ez + 0.02
        w += 0.0 if ear else float(np.clip((z - (ez + hl)) / 0.02 + 0.5, 0, 1))
    return w / len(f["p"])
sm = np.clip(blur(uv_mask(UV["scalp"], N, "s", scalp_w), 4.0), 0, 1)
hair_tone = np.array([0.09, 0.065, 0.05], np.float32) * (0.8 + 0.4 * np.clip(noise(N, 0.6) * 0.5 + 0.5, 0, 1))[..., None]
skin = skin * (1 - sm[..., None] * 0.9) + hair_tone * sm[..., None] * 0.9
save(skin, "skin_diffuse")
pores = np.clip(-noise(N, 1.1), 0, None)
h = noise(N, 0, 0.3) + noise(N, 0.9, 0.9) + noise(N, 3.0, 0.6) + noise(N, 10.0, 0.4) - pores * 0.8
save(normal_from_height(h, 0.22), "skin_normal")
r = np.clip(0.55 + noise(N, 6.0, 0.035) + pores * 0.04 + sm * 0.2, 0.3, 0.9)
Image.fromarray((r * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).convert("RGB").save(V2 + "/skin_rough.jpg", quality=90)

# ------------------------------------------------------------------ camiseta de tirantes
N = 1024
src = load(MH + "/clothes/male_casualsuit06/male_casualsuit06_diffuse.png", N).mean(-1)
fab = src > 0.08
src = (src - src[fab].mean()) / (src[fab].std() + 1e-6)
ao = blur(load(V2 + "/ao_top.png", N, "L"), 0.8)
weave = noise(N, 0.5)
black = 0.13 + 0.025 * np.clip(src, -2, 2) + 0.012 * weave
panel = blur(uv_mask(UV["top"], N, "panel"), 1.5)
trim = np.clip((blur(uv_mask(UV["top"], N, "trim"), 1.2) - 0.35) * 2.5, 0, 1)   # ribete fino y nítido
v = black * (1 - panel) + (0.36 + 0.02 * weave) * panel
v = v * (1 - trim) + 0.88 * trim
col = np.stack([v * 0.98, v * 0.99, v * 1.03], -1)
# Logo P blanco (pecho y espalda): P en cursiva con un corte diagonal, como el de la marca
def draw_logo(img, pts, size_m):
    if pts is None or any(p is None for p in pts):
        return
    c, up, right = [np.array(p, np.float32) for p in pts]
    vu = (up - c)                              # 5 cm hacia arriba en UV
    vr = (right - c)                           # 3 cm hacia el lado en UV
    s = size_m / 0.05                          # tamaño del logo en unidades de vu
    L = 512
    logo = Image.new("L", (L, L), 0)
    d = ImageDraw.Draw(logo)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 470)
    except OSError:
        font = ImageFont.load_default()
    d.text((L * 0.5, L * 0.52), "P", fill=255, font=font, anchor="mm")
    logo = logo.transform((L, L), Image.AFFINE, (1, 0.28, -L * 0.14, 0, 1, 0), Image.BICUBIC)   # cursiva
    d = ImageDraw.Draw(logo)
    d.line([(L * 0.18, L * 0.95), (L * 0.95, L * 0.18)], fill=0, width=int(L * 0.07))       # corte
    la = np.asarray(logo, np.float32) / 255.0
    # Coloca el logo en el espacio UV de la prenda (orientado según la superficie)
    H, W = img.shape[:2]
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    uvx = (xs + 0.5) / W
    uvy = 1.0 - (ys + 0.5) / H
    dx = uvx - c[0]
    dy = uvy - c[1]
    # resuelve d = a*vr_n + b*vu_n (vr_n: 3 cm → normalizado a 5 cm)
    vr5 = vr * (0.05 / 0.03)
    det = vr5[0] * vu[1] - vr5[1] * vu[0]
    a = (dx * vu[1] - dy * vu[0]) / det
    b = (vr5[0] * dy - vr5[1] * dx) / det
    px = (a / s * 0.5 + 0.5) * (L - 1)
    py = (0.5 - b / s * 0.5) * (L - 1)
    ok = (px >= 0) & (px < L - 1) & (py >= 0) & (py < L - 1)
    out = np.zeros_like(uvx)
    out[ok] = la[py[ok].astype(int), px[ok].astype(int)]
    out = blur(out, 0.6)
    img[...] = img * (1 - out[..., None]) + 0.92 * out[..., None]
draw_logo(col, UV["logos"]["front"], 0.075)
draw_logo(col, UV["logos"]["back"], 0.17)
col *= (0.5 + 0.5 * ao)[..., None]
save(col, "top_diffuse")
nrm = load(MH + "/clothes/male_casualsuit06/male_casualsuit06_normal.png", N)
save(combine_normals(nrm, weave_normal(N, 3.1, 0.35), 0.55), "top_normal")

# ------------------------------------------------------------------ pantalón cargo
src = load(MH + "/clothes/male_worksuit01/male_worksuit01_diffuse.png", N)
L = src.mean(-1)
seams = np.clip((L - blur(L, 3.0)) * 4.0, 0, 1)        # pespuntes y costuras del original (más claros)
fab = L > 0.08
L = (L - L[fab].mean()) / (L[fab].std() + 1e-6)          # contraste de la tela (sin el fondo negro)
ao = blur(load(V2 + "/ao_pants.png", N, "L"), 0.8)
v = 0.125 + 0.018 * np.clip(L, -2, 2) + 0.012 * noise(N, 0.5) + 0.05 * seams
col = np.stack([v * 0.98, v * 0.99, v * 1.02], -1) * (0.5 + 0.5 * ao)[..., None]
save(col, "pants_diffuse")
nrm = load(MH + "/clothes/male_worksuit01/male_worksuit01_normal.png", N)
save(combine_normals(nrm, weave_normal(N, 2.6, 0.4), 0.5), "pants_normal")

# ------------------------------------------------------------------ bolsillos cargo
N = 256
img = Image.new("RGB", (N, N), (33, 33, 35))
d = ImageDraw.Draw(img)
for half in (0, 1):
    x0 = half * N // 2
    w = N // 2
    d.rectangle([x0 + 6, 6, x0 + w - 7, N - 7], outline=(62, 62, 64), width=2)          # pespunte
    d.rectangle([x0 + 2, int(N * 0.62), x0 + w - 3, N - 3], fill=(28, 28, 30))           # tapeta (arriba)
    d.line([(x0 + 2, int(N * 0.62)), (x0 + w - 3, int(N * 0.62))], fill=(14, 14, 15), width=3)
    d.ellipse([x0 + w // 2 - 6, int(N * 0.70), x0 + w // 2 + 6, int(N * 0.70) + 12], fill=(70, 70, 72))   # botón
col = np.asarray(img, np.float32)[::-1] / 255.0          # (v hacia arriba en el UV del bolsillo)
col = col * (0.6 + 0.4 * blur(load(V2 + "/ao_pocket.png", N, "L"), 0.8))[..., None]
save(col, "pocket_diffuse")

# ------------------------------------------------------------------ zapatillas
N = 1024
s = load(MH + "/clothes/shoes05/shoes05_diffuse.png", N)
mx = s.max(-1)
mn = s.min(-1)
sat = (mx - mn) / (mx + 1e-4)
lum = s.mean(-1)
green = (s[..., 1] > s[..., 0] * 1.15) & (sat > 0.25)
out = np.repeat(lum[..., None], 3, -1)                    # sin color: blanco, grises y negros
out[green] = 0.06                                          # detalles verdes → negro
dark = lum < 0.42
out[dark] *= 0.45                                          # paneles grises → negro
out *= (0.55 + 0.45 * blur(load(V2 + "/ao_shoes.png", N, "L"), 0.8))[..., None]
save(out, "shoes_diffuse")

# ------------------------------------------------------------------ pelo
hp = Image.open(MH + "/hair/short02/short02_diffuse.png").convert("RGBA")
hp = hp.resize((1024, 1024), Image.LANCZOS)
a = np.asarray(hp).astype(np.float32) / 255.0
lum = a[..., :3].mean(-1, keepdims=True)
inside = a[..., 3] > 0.5
ln = (lum - lum[inside].mean()) / (lum[inside].std() + 1e-6)     # detalle de los mechones
tone = np.array([0.21, 0.135, 0.085], np.float32)          # castaño oscuro
rgb = tone * np.clip(1.0 + 0.45 * ln, 0.35, 2.2)            # mechones claros y oscuros, no un bloque
Image.fromarray((np.concatenate([np.clip(rgb, 0, 1), a[..., 3:]], -1) * 255).astype(np.uint8)).save(V2 + "/hair_diffuse.png")
print("v2 textures ok")
