"""Paso 2 del atleta AAA (Python del sistema: numpy + Pillow).

Genera a 2048 px:
  skin_diffuse   piel con la oclusión ambiental horneada y el rapado pintado en el cuero cabelludo
  skin_normal    relieve fino de la piel (poros y microrelieve)
  skin_rough     rugosidad de la piel (algo más brillante en frente, nariz y pómulos)
  suit_diffuse   tela gris antracita con el tejido real de la prenda, franja y logo blancos
  suit_normal    pliegues de la prenda + trama del tejido
Entrada: /opt/mh (recursos CC0 de MakeHuman) y /opt/mh/out (paso 1 en Blender).
"""
import json, math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

MH = "/opt/mh"
OUT = MH + "/out"
DST = sys.argv[1] if len(sys.argv) > 1 else OUT
N = 2048
rng = np.random.default_rng(7)

def load(p, size=N, mode="RGB"):
    im = Image.open(p).convert(mode)
    if im.size != (size, size):
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0

def save(a, name, q=90, size=N):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    if size != N:
        im = im.resize((size, size), Image.LANCZOS)
    im.save(f"{DST}/{name}.jpg", quality=q, subsampling=0)

def blur(a, r):
    """Desenfoque gaussiano (sigma r, en píxeles) por FFT; la textura es periódica (bordes UV)."""
    if a.ndim == 3:
        return np.stack([blur(a[..., c], r) for c in range(a.shape[2])], -1)
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    g = np.exp(-2.0 * (math.pi * r) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape).astype(np.float32)

def noise(sigma, amp=1.0):
    n = rng.standard_normal((N, N)).astype(np.float32)
    n = blur(n, sigma) if sigma > 0 else n
    return n / (n.std() + 1e-6) * amp

def normal_from_height(h, strength):
    gy, gx = np.gradient(h)
    nx, ny = -gx * strength, gy * strength
    nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5], -1)

def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

# ------------------------------------------------------------------ piel
skin = load(MH + "/tex/skin_diffuse.png")
ao = load(OUT + "/body_ao.png", mode="L")
ao = blur(ao, 1.2)
skin *= (1.0 - 0.72 * (1.0 - ao))[..., None]          # contacto: axilas, orejas, dedos, cuello

# Rapado: máscara del cuero cabelludo en el espacio UV
sc = json.load(open(OUT + "/scalp.json"))
ez, ey = sc["ez"], sc["ey"]
cx, cy, cz = sc["hc"]
def hair_w(p):
    x, y, z = p
    phi = math.atan2(abs(x), -(y - cy))                  # 0 = delante (Blender: -Y), pi = nuca
    # altura de la línea del pelo respecto a los ojos según el ángulo alrededor de la cabeza
    pts = [(0.0, 0.068), (0.6, 0.058), (1.0, 0.03), (1.4, -0.008), (1.9, -0.035), (2.4, -0.065), (math.pi, -0.09)]
    for (a0, h0), (a1, h1) in zip(pts, pts[1:]):
        if phi <= a1:
            hl = h0 + (h1 - h0) * (phi - a0) / (a1 - a0)
            break
    soft = 0.012 if phi < 0.8 else 0.028                  # degradado (fade) en laterales y nuca
    w = min(max((z - (ez + hl)) / soft + 0.5, 0.0), 1.0)
    if abs(x) > 0.075 and ez - 0.06 < z < ez + 0.02:
        w = 0.0                                          # orejas (sobresalen del cráneo)
    return w
mask = Image.new("F", (N, N), 0.0)
dr = ImageDraw.Draw(mask)
for f in sc["faces"]:
    w = sum(hair_w(p) for p in f["p"]) / len(f["p"])
    if w <= 0.0:
        continue
    poly = [(u * N, (1.0 - v) * N) for u, v in f["uv"]]
    dr.polygon(poly, fill=float(w))
m = blur(np.asarray(mask, dtype=np.float32), 5.0)
# Línea del pelo natural: irregular (ruido) y difuminada, sin escalones de los polígonos
m = np.clip((m - 0.5) * 1.6 + 0.5 + noise(2.5, 0.08) * (m > 0.05), 0, 1)
# Pelo rapado: puntitos de pelo corto (mucha densidad), raíz oscura y algo de piel entre ellos
strands = np.clip(noise(0.6) * 0.5 + 0.5, 0, 1)
dens = smoothstep(0.0, 0.6, m) * (0.78 + 0.22 * strands)
hair_col = np.array([0.075, 0.058, 0.048], np.float32) * (0.75 + 0.5 * strands[..., None])
skin = skin * (1 - dens[..., None]) + hair_col * dens[..., None]
save(skin, "skin_diffuse", 92)

# Relieve de la piel: poros (finos) + microrelieve (medio) + pelo rapado
h = noise(0.0, 0.35) + noise(0.9, 0.9) + noise(3.0, 0.6) + noise(10.0, 0.4)
pores = np.clip(-noise(1.1), 0, None)                    # pequeños hoyitos
h -= pores * 0.8
h += strands * m * 1.5
save(normal_from_height(h, 0.22), "skin_normal", 92)
r = 0.56 + noise(6.0, 0.035) + noise(1.0, 0.02) + pores * 0.04 + m * 0.18
save(np.repeat(np.clip(r, 0.3, 0.9)[..., None], 3, -1), "skin_rough", 90, 512)

# ------------------------------------------------------------------ ropa
src = load(MH + "/assets/clothes/male_casualsuit06/male_casualsuit06_diffuse.png")
L = src.mean(-1)
L = (L - L.mean()) / (L.std() + 1e-6)
cao = load(MH + "/assets/clothes/male_casualsuit06/male_casualsuit06_ao.png", mode="L")
white = load("/home/user/NovaDreams-/freerun/assets/characters/athlete_suit_diffuse.png", mode="L")
wm = smoothstep(0.35, 0.6, blur(white, 0.8))                 # franja y logo (del montaje anterior)
weave = noise(0.5, 1.0)
fabric = 0.19 + 0.032 * np.clip(L, -1.2, 2.5) + 0.018 * weave
fabric[N // 4:] += 0.035                                     # jogger (mitad inferior del UV): algo más claro
col = np.stack([fabric * 0.97, fabric * 0.98, fabric * 1.04], -1)
col = col * (1 - wm[..., None]) + np.array([0.86, 0.86, 0.85], np.float32) * wm[..., None]
col *= (0.55 + 0.45 * cao)[..., None]
save(col, "suit_diffuse", 92, 1024)
nrm = load(MH + "/assets/clothes/male_casualsuit06/male_casualsuit06_normal.png")
# Trama del tejido (punto de algodón): ondas finas cruzadas + ruido
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
th = 0.5 * np.sin(xx * 1.9) * np.sin(yy * 1.9) + 0.4 * noise(0.7)
tn = normal_from_height(th, 0.35) * 2 - 1
bn = nrm * 2 - 1
out = bn + np.concatenate([tn[..., :2], np.zeros_like(tn[..., 2:])], -1) * 0.6
out /= np.linalg.norm(out, axis=-1, keepdims=True) + 1e-6
save(out * 0.5 + 0.5, "suit_normal", 92, 1024)
print("textures ok ->", DST)
