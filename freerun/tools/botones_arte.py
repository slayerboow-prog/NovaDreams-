# Arte de los botones táctiles (grafito, metal y filo de luz), dibujado por fórmula.
# Cada forma sale en tres capas: _base (cuerpo, sin color), _filo (el filo de luz, en blanco: el juego lo tiñe)
# y _pulsado (el brillo de cuando se toca, también en blanco).
import sys, numpy as np
from PIL import Image, ImageFilter
EXT = 1.3      # la imagen llega hasta 1,3 radios (brillo y sombra)
SS = 3         # se dibuja al triple y se reduce

def malla(n):
    N = n * SS
    v = (np.arange(N) + 0.5) / N * 2.0 * EXT - EXT
    x, y = np.meshgrid(v, v)
    return x, y, N

def ss(a, b, t):
    t = np.clip((t - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)

def cubre(sd, N):        # cobertura suave de una forma (sd < 0 dentro)
    px = 2.0 * EXT / N
    return np.clip(0.5 - sd / px, 0.0, 1.0)

def dif(a, b):
    return np.abs((a - b + np.pi) % (2 * np.pi) - np.pi)

def desenfoca(m, radio, N):
    im = Image.fromarray(np.uint8(np.clip(m, 0, 1) * 255), "L")
    return np.asarray(im.filter(ImageFilter.GaussianBlur(radio * N / (2 * EXT))), dtype=np.float32) / 255.0

class Lienzo:
    def __init__(s, N):
        s.c = np.zeros((N, N, 3), np.float32); s.a = np.zeros((N, N), np.float32)
    def pon(s, col, alfa):          # pinta encima
        col = np.asarray(col, np.float32)
        if col.ndim == 1: col = np.broadcast_to(col, s.c.shape)
        alfa = np.clip(alfa, 0, 1).astype(np.float32)
        oa = alfa + s.a * (1 - alfa)
        s.c = (col * alfa[..., None] + s.c * (s.a * (1 - alfa))[..., None]) / np.maximum(oa, 1e-6)[..., None]
        s.a = oa
    def guarda(s, ruta, n):
        rgba = np.dstack([np.clip(s.c, 0, 1), np.clip(s.a, 0, 1)])
        # premultiplica para reducir sin halos oscuros y deshace luego
        pm = rgba.copy(); pm[..., :3] *= pm[..., 3:4]
        chans = [Image.fromarray(np.uint8(pm[..., k] * 255 + 0.5), "L").resize((n, n), Image.LANCZOS) for k in range(4)]
        o = np.dstack([np.asarray(ch, np.float32) / 255.0 for ch in chans])
        al = np.maximum(o[..., 3:4], 1e-4)
        o[..., :3] = np.where(o[..., 3:4] > 0.002, o[..., :3] / al, 1.0 if "_base" not in ruta else 0.0)
        Image.fromarray(np.uint8(np.clip(o, 0, 1) * 255 + 0.5), "RGBA").save(ruta, optimize=True)

def metal(x, y, rad, t):
    """Aro de metal oscuro: t va de 0 (canto de dentro) a 1 (canto de fuera)."""
    an = np.arctan2(y, x)
    # luces: una ancha arriba a la izquierda, otra más corta arriba a la derecha y un reflejo abajo a la derecha
    m = 0.62 * np.exp(-(dif(an, -2.25) / 0.62) ** 2) + 0.50 * np.exp(-(dif(an, -0.78) / 0.50) ** 2) \
        + 0.30 * np.exp(-(dif(an, 0.62) / 0.30) ** 2) + 0.16 * np.exp(-(dif(an, 2.45) / 0.35) ** 2)
    tubo = 0.55 + 0.45 * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.8           # redondeado
    k = np.clip(0.16 + m, 0, 1) * tubo
    osc = np.array([0.050, 0.053, 0.062]); cla = np.array([0.66, 0.68, 0.72])
    col = osc + (cla - osc) * k[..., None]
    # brillo fino junto al canto de dentro, arriba
    fino = np.exp(-((t - 0.16) / 0.10) ** 2) * np.clip(m * 1.3, 0, 1)
    col = col + (np.array([0.95, 0.96, 1.0]) - col) * (fino * 0.55)[..., None]
    borde = np.maximum(ss(0.86, 1.0, t), ss(0.10, 0.0, t))                 # cantos oscuros
    return col * (1 - 0.72 * borde)[..., None]

def cara(x, y, r_cara, tinte=(0.030, 0.032, 0.040), alto=(0.105, 0.110, 0.128), brillo=0.10):
    v = np.clip(0.5 - 0.5 * y / r_cara, 0, 1)
    col = np.asarray(tinte) + (np.asarray(alto) - np.asarray(tinte)) * (v ** 1.6)[..., None]
    # reflejo de cristal: media luna ancha arriba
    e = (x / (0.86 * r_cara)) ** 2 + ((y + 0.50 * r_cara) / (0.46 * r_cara)) ** 2
    g = np.clip(1 - e, 0, 1) ** 1.5 * brillo
    col = col + (np.array([0.78, 0.84, 1.0]) - col) * g[..., None]
    rad = np.hypot(x, y)
    return col * (1 - 0.55 * ss(0.72 * r_cara, r_cara, rad))[..., None]      # sombra hacia el borde

def sombra(L, sd_fn, x, y, N, fuerza=0.62):
    m = cubre(sd_fn(x, y - 0.07), N)
    L.pon((0, 0, 0), desenfoca(m, 0.075, N) * fuerza)

BLANCO = (1.0, 1.0, 1.0)

def capa_luz(mascara, N, halo=0.55, ancho=(0.035, 0.11), nucleo=1.0):
    """Capa blanca con la luz (la forma nítida y su resplandor)."""
    L = Lienzo(N)
    g = np.clip(desenfoca(mascara, ancho[1], N) * halo * 0.75 + desenfoca(mascara, ancho[0], N) * halo, 0, 1)
    L.pon(BLANCO, g)
    L.pon(BLANCO, mascara * nucleo)
    return L

# ------------------------------------------------------------------ SALTO
def salto(n, dir_):
    x, y, N = malla(n)
    rad = np.hypot(x, y); an = np.arctan2(y, x)
    R_CARA, R_FINO, R_IN = 0.790, 0.806, 0.872
    L = Lienzo(N)
    sombra(L, lambda a, b: np.hypot(a, b) - 1.0, x, y, N)
    L.pon((0.012, 0.012, 0.016), cubre(rad - 1.0, N))                                   # cuerpo negro
    t = (rad - R_IN) / (1.0 - R_IN)
    L.pon(metal(x, y, rad, t), cubre(rad - 1.0, N) * cubre(R_IN - rad, N))             # aro grueso de metal
    L.pon(cara(x, y, R_CARA), cubre(rad - R_CARA, N))                                   # cara negra brillante
    lf = np.exp(-((rad - R_FINO) / 0.0085) ** 2)                                        # aro fino de dentro
    kf = 0.34 + 0.50 * np.exp(-(dif(an, -2.1) / 0.9) ** 2) + 0.26 * np.exp(-(dif(an, -0.7) / 0.6) ** 2)
    L.pon(np.array([0.62, 0.64, 0.69]), lf * np.clip(kf, 0, 1))
    # --- las piezas de oro: dos arcos a los lados, uno abajo y el triángulo de arriba
    def arco_lado(xx):
        a = np.arctan2(y, xx)                       # 0 = a la derecha; positivo hacia abajo
        a0, a1 = -0.37, 0.68                        # de un poco por encima del centro a bien abajo
        u = (a - a0) / (a1 - a0)
        perfil = np.minimum(ss(0.0, 0.10, u) , 1.0) * (1.0 - ss(0.30, 1.0, u)) ** 0.85
        ri = 1.018
        ro = ri + 0.118 * perfil
        dentro = np.minimum(rad - ri, ro - rad)
        dentro = np.minimum(dentro, np.minimum(u, 1 - u) * (a1 - a0) * rad)
        return cubre(-dentro, N) * (xx > 0)
    lados = np.maximum(arco_lado(x), arco_lado(-x))
    ab = (an - np.pi / 2)
    ub = np.abs(ab) / 0.43
    pb = np.clip(1 - ub, 0, 1) ** 0.55
    ri_b, ro_b = 0.968 - 0.036 * pb, 0.968 + 0.030 * pb
    abajo = cubre(-np.minimum(np.minimum(rad - ri_b, ro_b - rad), (0.43 - np.abs(ab)) * rad), N)
    # triángulo: punta arriba
    ty0, ty1, tw = -1.085, -0.905, 0.170
    k = (y - ty0) / (ty1 - ty0)
    tri_sd = np.maximum(np.maximum(-(y - ty0), y - ty1), (np.abs(x) - tw * k) * 0.80)
    tri = cubre(tri_sd, N)
    oro = np.clip(lados + abajo + tri, 0, 1)
    # bajo el oro, blanco: la capa teñida deja ver un poco y el centro de cada pieza sale más claro
    nuc = np.clip(desenfoca(oro, 0.012, N) * 1.25 - 0.25, 0, 1)
    L.pon((0.0, 0.0, 0.0), desenfoca(oro, 0.02, N) * 0.55)                              # surco oscuro alrededor
    L.pon(BLANCO, oro)
    L.guarda(f"{dir_}/salto_base.png", n)
    F = capa_luz(oro, N, halo=0.62, ancho=(0.030, 0.105), nucleo=1.0)
    F.a = np.where(oro > 0.5, np.maximum(F.a * (1.0 - 0.30 * nuc * (0.55 + 0.45 * ss(0.4, -0.9, y))), 0.0), F.a)
    F.guarda(f"{dir_}/salto_filo.png", n)
    # pulsado: todo el contorno se enciende y la cara se tiñe
    P = Lienzo(N)
    aro = np.exp(-((rad - 0.94) / 0.05) ** 2)
    P.pon(BLANCO, np.clip(desenfoca(cubre(np.abs(rad - 1.0) - 0.03, N), 0.10, N) * 0.9, 0, 1))
    P.pon(BLANCO, aro * 0.55)
    P.pon(BLANCO, cubre(rad - R_CARA, N) * (0.05 + 0.16 * ss(0.2, R_CARA, rad)))
    P.guarda(f"{dir_}/salto_pulsado.png", max(n // 2, 64))

# ------------------------------------------------------------------ DISCO CON ARO (botones redondos)
def aro(n, dir_):
    x, y, N = malla(n)
    rad = np.hypot(x, y); an = np.arctan2(y, x)
    R_IN, R_CARA = 0.845, 0.835
    L = Lienzo(N)
    sombra(L, lambda a, b: np.hypot(a, b) - 1.0, x, y, N, 0.55)
    L.pon((0.012, 0.013, 0.018), cubre(rad - 1.0, N))
    t = (rad - R_IN) / (1.0 - R_IN)
    L.pon(metal(x, y, rad, t), cubre(rad - 1.0, N) * cubre(R_IN - rad, N))
    L.pon(cara(x, y, R_CARA, (0.028, 0.034, 0.052), (0.115, 0.130, 0.170), 0.13), cubre(rad - R_CARA, N))
    L.guarda(f"{dir_}/aro_base.png", n)
    # filo: línea de luz por fuera del aro, entera pero más viva abajo
    fuerza = 0.50 + 0.50 * ss(-0.35, 0.95, np.sin(an))
    linea = np.exp(-((rad - 0.972) / 0.020) ** 2) * fuerza
    F = Lienzo(N)
    F.pon(BLANCO, np.clip(desenfoca(linea, 0.075, N) * 0.85, 0, 1) * cubre(0.90 - rad, N) )
    F.pon(BLANCO, np.clip(desenfoca(linea, 0.028, N) * 0.9, 0, 1))
    F.pon(BLANCO, np.clip(linea * 1.05, 0, 1))
    F.guarda(f"{dir_}/aro_filo.png", n)
    P = Lienzo(N)
    P.pon(BLANCO, np.clip(desenfoca(cubre(np.abs(rad - 1.0) - 0.03, N), 0.10, N) * 0.9, 0, 1))
    P.pon(BLANCO, np.exp(-((rad - 0.94) / 0.05) ** 2) * 0.6)
    P.pon(BLANCO, cubre(rad - R_CARA, N) * (0.06 + 0.16 * ss(0.2, R_CARA, rad)))
    P.guarda(f"{dir_}/aro_pulsado.png", max(n // 2, 64))

# ------------------------------------------------------------------ HEXÁGONO (trucos)
def sd_hex(x, y, apot, red):
    # hexágono con lados planos arriba y abajo y puntas a los lados, de esquinas redondeadas
    ax, ay = np.abs(x), np.abs(y)
    h = apot - red
    kx, ky = 0.5, 0.8660254      # normal del lado inclinado (sobre (y, x))
    d = 2.0 * np.minimum(-ky * ax - kx * ay + 0.0, 0.0)   # reflejo
    # forma directa: distancia a las tres bandas
    d1 = ay - h
    d2 = ax * 0.8660254 + ay * 0.5 - h
    dd = np.maximum(d1, d2)
    # redondeo de esquinas: distancia euclídea aproximada fuera de dos bandas a la vez
    ex = np.maximum(d1, 0.0); ey = np.maximum(d2, 0.0)
    fuera = np.sqrt(ex * ex + ey * ey + 2 * ex * ey * 0.5)
    return np.where(dd > 0, fuera, dd) - red

def hexa(n, dir_):
    x, y, N = malla(n)
    rad = np.hypot(x, y); an = np.arctan2(y, x)
    APOT, RED, BIS = 0.905, 0.13, 0.115
    sd = sd_hex(x, y, APOT, RED)
    L = Lienzo(N)
    sombra(L, lambda a, b: sd_hex(a, b, APOT, RED), x, y, N, 0.6)
    L.pon((0.012, 0.013, 0.018), cubre(sd, N))
    t = 1.0 + sd / BIS
    L.pon(metal(x, y, rad, t), cubre(sd, N) * cubre(-sd - BIS, N))
    c = cara(x, y, 0.80, (0.026, 0.028, 0.036), (0.120, 0.126, 0.146), 0.12)
    c = c * (1 - 0.5 * ss(-BIS - 0.16, -BIS, sd))[..., None]
    L.pon(c, cubre(sd + BIS + 0.008, N))
    L.guarda(f"{dir_}/hex_base.png", n)
    # filo: el canto de fuera encendido abajo a la derecha
    fuerza = ss(1.25, 0.30, dif(an, 0.70))
    linea = np.exp(-((sd + 0.026) / 0.021) ** 2) * fuerza
    F = Lienzo(N)
    F.pon(BLANCO, np.clip(desenfoca(linea, 0.085, N) * 0.9, 0, 1) * cubre(-sd - 0.10, N))
    F.pon(BLANCO, np.clip(desenfoca(linea, 0.03, N) * 0.9, 0, 1))
    F.pon(BLANCO, np.clip(linea * 1.05, 0, 1))
    F.guarda(f"{dir_}/hex_filo.png", n)
    P = Lienzo(N)
    P.pon(BLANCO, np.clip(desenfoca(cubre(np.abs(sd) - 0.03, N), 0.10, N) * 0.9, 0, 1))
    P.pon(BLANCO, np.exp(-((sd + 0.05) / 0.045) ** 2) * 0.6)
    P.pon(BLANCO, cubre(sd + BIS, N) * (0.06 + 0.16 * ss(-0.7, -BIS, sd)))
    P.guarda(f"{dir_}/hex_pulsado.png", max(n // 2, 64))

# ------------------------------------------------------------------ POMO de la palanca
def pomo(n, dir_):
    x, y, N = malla(n)
    rad = np.hypot(x, y)
    L = Lienzo(N)
    sombra(L, lambda a, b: np.hypot(a, b) - 1.0, x, y, N, 0.6)
    L.pon((0.012, 0.014, 0.022), cubre(rad - 1.0, N))
    t = (rad - 0.90) / 0.10
    L.pon(metal(x, y, rad, t) * np.array([0.80, 0.90, 1.12]), cubre(rad - 1.0, N) * cubre(0.90 - rad, N))
    # esfera azul: luz arriba a la izquierda
    d = np.hypot(x + 0.26, y + 0.34)
    k = np.clip(1 - d / 1.25, 0, 1) ** 1.7
    col = np.array([0.020, 0.050, 0.150]) + (np.array([0.20, 0.44, 0.92]) - np.array([0.020, 0.050, 0.150])) * k[..., None]
    e = (x / 0.60) ** 2 + ((y + 0.50) / 0.26) ** 2
    col = col + (np.array([0.80, 0.90, 1.0]) - col) * (np.clip(1 - e, 0, 1) ** 1.4 * 0.42)[..., None]
    col = col * (1 - 0.5 * ss(0.66, 0.89, rad))[..., None]
    L.pon(col, cubre(rad - 0.89, N))
    L.guarda(f"{dir_}/pomo_base.png", n)
    P = Lienzo(N)
    P.pon(BLANCO, np.clip(desenfoca(cubre(np.abs(rad - 1.0) - 0.03, N), 0.10, N) * 0.9, 0, 1))
    P.pon(BLANCO, cubre(rad - 0.89, N) * (0.10 + 0.20 * k))
    P.guarda(f"{dir_}/pomo_pulsado.png", max(n // 2, 64))

if __name__ == "__main__":
    d = sys.argv[1]
    salto(512, d); aro(320, d); hexa(320, d); pomo(256, d)
