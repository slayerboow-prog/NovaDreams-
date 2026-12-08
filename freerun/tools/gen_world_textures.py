#!/usr/bin/env python3
"""Genera las texturas del mundo de PROFECT FREERUNN (assets/textures/world/*.png).

Todas son repetibles sin costuras (ruido periódico por FFT y trazos que dan la vuelta al borde)
y se generan aquí, sin descargar nada. Dos tipos:
  · color (césped, arena, roca, tierra): el terreno y el material de césped las usan tal cual.
  · detalle (gris, media 0,5): el shader de superficie multiplica el color del material por
    ellas (×2), así cada material conserva su color y gana grano, poros, vetas y desgaste.
Cada textura lleva el sombreado de su relieve horneado (cavidades más oscuras).

Uso: python3 tools/gen_world_textures.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "world")
rng = np.random.default_rng(20261208)


def pnoise(n=N, beta=2.0, lo=1.0, hi=None, seed=None):
    """Ruido periódico 0..1 con espectro 1/f^beta entre las frecuencias lo..hi (ciclos por tile)."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((n, n))
    f = np.fft.fft2(w)
    fx = np.fft.fftfreq(n) * n
    k = np.sqrt(fx[None, :] ** 2 + fx[:, None] ** 2)
    k[0, 0] = 1.0
    filt = 1.0 / k ** (beta * 0.5)
    filt[k < lo] = 0.0
    if hi is not None:
        filt *= np.exp(-((k / hi) ** 2))
    out = np.real(np.fft.ifft2(f * filt))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def voronoi_edges(cells, width, warp=0.0, seed=None):
    """Bordes de celdas de Voronoi periódicas (1 en la grieta, 0 fuera), con deformación por ruido."""
    r = np.random.default_rng(seed) if seed is not None else rng
    pts = r.random((cells, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    if warp > 0.0:
        xx = xx + (pnoise(beta=2.5, lo=1, hi=20, seed=(seed or 0) + 1) - 0.5) * warp
        yy = yy + (pnoise(beta=2.5, lo=1, hi=20, seed=(seed or 0) + 2) - 0.5) * warp
    f1 = np.full((N, N), 1e9)
    f2 = np.full((N, N), 1e9)
    for px, py in pts:
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d = np.hypot(xx - px - ox, yy - py - oy)
                f2 = np.where(d < f1, f1, np.minimum(f2, d))
                f1 = np.minimum(f1, d)
    return np.clip(1.0 - (f2 - f1) / width, 0.0, 1.0)


def shade(h, strength=2.0):
    """Luz rasante horneada a partir de una altura periódica (relieve visible sin mapa de normales)."""
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    return np.clip(1.0 + (-dx * 0.7 - dy * 0.7) * strength * N / 64.0, 0.55, 1.45)


def norm_detail(g, contrast=1.0):
    """Gris con media 0,5 (para multiplicar ×2 en el shader)."""
    g = g - g.mean()
    g = g / max(np.abs(g).max(), 1e-9) * 0.5 * contrast
    return np.clip(0.5 + g, 0.0, 1.0)


def save(name, arr):
    os.makedirs(OUT, exist_ok=True)
    a = np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8)
    mode = "L" if a.ndim == 2 else "RGB"
    Image.fromarray(a, mode).save(os.path.join(OUT, name + ".png"), optimize=True)
    print("ok", name)


def wrap_lines(draw_fn, img):
    """Dibuja con desplazamientos ±N para que los trazos del borde den la vuelta."""
    d = ImageDraw.Draw(img)
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            draw_fn(d, ox, oy)


# ------------------------------------------------------------------ color

def grass():
    # Base: manchas de tono (seco / fresco) + tierra que asoma
    macro = pnoise(beta=3.0, lo=1, hi=8)
    mid = pnoise(beta=2.0, lo=4, hi=60)
    base = np.zeros((N, N, 3))
    fresh = np.array([0.26, 0.42, 0.14])
    dry = np.array([0.45, 0.48, 0.22])
    soil = np.array([0.33, 0.27, 0.18])
    t = np.clip(macro * 0.8 + mid * 0.4 - 0.2, 0, 1)[..., None]
    base = fresh * (1 - t) + dry * t
    dirt = np.clip((pnoise(beta=2.5, lo=2, hi=30) - 0.72) * 5.0, 0, 1)[..., None]
    base = base * (1 - dirt * 0.6) + soil * dirt * 0.6
    # Briznas: miles de trazos inclinados (claros arriba, huecos oscuros entre ellos), agrupados
    # en matas; dos pasadas: briznas largas de fondo y cortas por encima
    blades = Image.new("L", (N, N), 38)
    clump = pnoise(beta=2.0, lo=6, hi=40, seed=5)
    for count, l0, l1, wid in ((7000, 14, 30, 2), (9000, 7, 16, 1)):
        pts = rng.random((count, 2)) * N
        ang = rng.normal(-np.pi / 2, 0.5, count)
        ln = rng.uniform(l0, l1, count)
        val = rng.integers(90, 255, count)

        def draw(d, ox, oy, pts=pts, ang=ang, ln=ln, val=val, wid=wid):
            for (x, y), a, l, v in zip(pts, ang, ln, val):
                c = clump[int(y) % N, int(x) % N]
                v = int(v * (0.55 + 0.6 * c))
                x2, y2 = x + np.cos(a) * l, y + np.sin(a) * l
                xm, ym = (x + x2) * 0.5, (y + y2) * 0.5
                d.line([(x + ox, y + oy), (xm + ox, ym + oy)], fill=int(v * 0.6), width=wid)
                d.line([(xm + ox, ym + oy), (x2 + ox, y2 + oy)], fill=v, width=max(wid - 1, 1))
        wrap_lines(draw, blades)
    b = np.asarray(blades.filter(ImageFilter.GaussianBlur(0.5)), dtype=np.float64) / 255.0
    col = base * (0.35 + 1.05 * b[..., None])
    # Tréboles / flores sueltas
    flowers = (pnoise(beta=0.5, lo=40) > 0.93).astype(np.float64)
    col = col * (1 - flowers[..., None] * 0.5) + np.array([0.86, 0.84, 0.62]) * flowers[..., None] * 0.5
    col *= shade(b * 0.03 + mid * 0.02, 1.0)[..., None]
    save("grass", col)


def sand():
    ripples = np.sin((np.arange(N)[None, :] / N * 14 + pnoise(beta=3, lo=1, hi=6) * 2.2) * 2 * np.pi) * 0.5 + 0.5
    grain = pnoise(beta=0.2, lo=60)
    macro = pnoise(beta=3.0, lo=1, hi=8)
    a = np.array([0.88, 0.79, 0.60])
    b = np.array([0.76, 0.66, 0.49])
    t = np.clip(macro * 0.7 + ripples * 0.25, 0, 1)[..., None]
    col = a * (1 - t) + b * t
    col *= (0.9 + 0.2 * grain)[..., None]
    shells = (pnoise(beta=0.3, lo=50) > 0.965)
    col[shells] = col[shells] * 0.5 + np.array([0.95, 0.92, 0.86]) * 0.5
    col *= shade(ripples * 0.02 + grain * 0.004, 1.0)[..., None]
    save("sand", col)


def rock():
    h = pnoise(beta=2.6, lo=2, hi=120)
    crack = voronoi_edges(22, 3.0, warp=60.0, seed=21) * (0.5 + 0.5 * pnoise(beta=2, lo=2, hi=20, seed=22))
    strata = np.sin((np.arange(N)[:, None] / N * 9 + h * 1.5) * 2 * np.pi) * 0.5 + 0.5
    a = np.array([0.60, 0.56, 0.50])
    b = np.array([0.44, 0.41, 0.37])
    t = np.clip(h * 0.7 + strata * 0.3, 0, 1)[..., None]
    col = a * (1 - t) + b * t
    lichen = np.clip((pnoise(beta=2.0, lo=4, hi=50) - 0.7) * 4.0, 0, 1)[..., None]
    col = col * (1 - lichen * 0.4) + np.array([0.55, 0.58, 0.40]) * lichen * 0.4
    col *= (1.0 - crack * 0.45)[..., None]
    col *= (0.9 + 0.2 * pnoise(beta=0.3, lo=60))[..., None]
    col *= shade(h * 0.06 - crack * 0.01, 1.3)[..., None]
    save("rock", col)


def dirt():
    h = pnoise(beta=2.2, lo=2, hi=90)
    pebbles = np.clip((pnoise(beta=0.6, lo=30) - 0.82) * 6.0, 0, 1)
    a = np.array([0.45, 0.37, 0.27])
    b = np.array([0.34, 0.27, 0.19])
    col = a * (1 - h[..., None]) + b * h[..., None]
    col = col * (1 - pebbles[..., None] * 0.5) + np.array([0.62, 0.58, 0.52]) * pebbles[..., None] * 0.5
    col *= shade(h * 0.03 + pebbles * 0.01, 1.2)[..., None]
    save("dirt", col)


# ------------------------------------------------------------------ detalle (gris)

def asphalt():
    grain = pnoise(beta=0.0, lo=80)
    stones = np.clip((pnoise(beta=0.4, lo=40) - 0.6) * 3.0, 0, 1)
    patches = pnoise(beta=3.0, lo=1, hi=6)
    crack = voronoi_edges(14, 2.2, warp=40.0, seed=11) * np.clip((pnoise(beta=3, lo=1, hi=5, seed=12) - 0.6) * 5.0, 0, 1)
    g = 0.5 + (grain - 0.5) * 0.35 + stones * 0.35 + (patches - 0.5) * 0.25 - crack * 0.5
    g *= shade(stones * 0.01 + grain * 0.003, 1.0)
    save("asphalt", norm_detail(g, 0.9))


def concrete():
    pores = (pnoise(beta=0.2, lo=70) > 0.86).astype(np.float64)
    stains = pnoise(beta=3.0, lo=1, hi=8)
    fine = pnoise(beta=1.0, lo=20, hi=200)
    drips = pnoise(beta=2.0, lo=1, hi=40, seed=7)
    drips = np.repeat(drips[:1, :], N, 0) * 0.5 + drips * 0.1        # regueros verticales
    g = 0.5 + (stains - 0.5) * 0.4 + (fine - 0.5) * 0.25 - pores * 0.35 - (drips - 0.3) * 0.15
    save("concrete", norm_detail(g, 0.7))


def plaster():
    # Estuco / pintura: grano de llana suave y manchas de humedad muy leves
    trowel = pnoise(beta=1.6, lo=6, hi=120)
    stains = pnoise(beta=3.0, lo=1, hi=6)
    g = 0.5 + (trowel - 0.5) * 0.35 + (stains - 0.5) * 0.3
    g *= shade(trowel * 0.01, 1.0)
    save("plaster", norm_detail(g, 0.5))


def wood():
    y = np.arange(N)[:, None] / N
    warp = pnoise(beta=3.0, lo=1, hi=10) * 0.08
    rings = np.sin((y * 28.0 + warp * 20.0 + pnoise(beta=2, lo=2, hi=30) * 0.6) * 2 * np.pi) * 0.5 + 0.5
    fibers = pnoise(beta=1.0, lo=10, hi=300)
    fibers = np.repeat(np.mean(fibers, axis=1, keepdims=True), N, 1) * 0.6 + fibers * 0.4
    knots = np.clip((pnoise(beta=1.0, lo=6, hi=30) - 0.85) * 6, 0, 1)
    g = 0.5 + (rings - 0.5) * 0.35 + (fibers - 0.5) * 0.4 - knots * 0.5
    save("wood", norm_detail(g.T, 0.8))          # vetas a lo largo de x


def brick():
    grain = pnoise(beta=0.5, lo=40)
    chips = (pnoise(beta=0.6, lo=30) > 0.9).astype(np.float64)
    soot = pnoise(beta=3.0, lo=1, hi=6)
    g = 0.5 + (grain - 0.5) * 0.35 - chips * 0.3 + (soot - 0.5) * 0.3
    save("brick", norm_detail(g, 0.7))


def metal():
    x = pnoise(beta=1.0, lo=4, hi=400)
    brushed = np.repeat(np.mean(x, axis=0, keepdims=True), N, 0) * 0.7 + x * 0.3
    scratches = Image.new("L", (N, N), 128)
    segs = rng.random((260, 4))

    def draw(d, ox, oy):
        for x0, y0, a, l in segs:
            aa = a * np.pi
            p0 = (x0 * N + ox, y0 * N + oy)
            p1 = (p0[0] + np.cos(aa) * l * 90, p0[1] + np.sin(aa) * l * 90)
            d.line([p0, p1], fill=200 if l > 0.5 else 60, width=1)
    wrap_lines(draw, scratches)
    s = np.asarray(scratches, dtype=np.float64) / 255.0
    dirt = pnoise(beta=3.0, lo=1, hi=8)
    g = 0.5 + (brushed - 0.5) * 0.5 + (s - 0.5) * 0.25 + (dirt - 0.5) * 0.3
    save("metal", norm_detail(g, 0.6))


def stone():
    # Losas y adoquines: grano de piedra con motas (las juntas las dibuja el shader)
    speck = pnoise(beta=0.1, lo=90)
    vein = voronoi_edges(10, 1.5, warp=80.0, seed=31) * 0.6
    worn = pnoise(beta=3.0, lo=1, hi=8)
    g = 0.5 + (speck - 0.5) * 0.4 + (worn - 0.5) * 0.35 - vein * 0.2
    save("stone", norm_detail(g, 0.75))


def fabric():
    x = np.arange(N)
    weave = (np.sin(x[None, :] / N * 2 * np.pi * 128) * np.sin(x[:, None] / N * 2 * np.pi * 128)) * 0.5 + 0.5
    g = 0.5 + (weave - 0.5) * 0.3 + (pnoise(beta=3.0, lo=1, hi=6) - 0.5) * 0.3
    save("fabric", norm_detail(g, 0.5))


def leaves():
    # Follaje de copas: hojas pequeñas superpuestas (detalle con huecos oscuros)
    img = Image.new("L", (N, N), 90)
    pts = rng.random((2600, 2)) * N
    rad = rng.uniform(3, 8, 2600)
    val = rng.integers(110, 240, 2600)

    def draw(d, ox, oy):
        for (x, y), r, v in zip(pts, rad, val):
            d.ellipse([x - r + ox, y - r * 0.6 + oy, x + r + ox, y + r * 0.6 + oy], fill=int(v))
    wrap_lines(draw, img)
    g = np.asarray(img.filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float64) / 255.0
    save("leaves", norm_detail(g, 0.9))


if __name__ == "__main__":
    for fn in (grass, sand, rock, dirt, asphalt, concrete, plaster, wood, brick, metal, stone, fabric, leaves):
        fn()
