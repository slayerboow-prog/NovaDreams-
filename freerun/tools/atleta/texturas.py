## PROJECT FREERUN · atleta premium, paso 4: texturas (python3 + OpenCV + SciPy).
##   python3 tools/atleta/texturas.py <trabajo> <assets/characters/atleta> <telas ambientCG> <piel MakeHuman> <normal Aksel> <zapatilla>
## Suma al relieve horneado los dobladillos, costuras fruncidas y pespuntes; pinta piel, pelo, zapatilla y el logotipo.
import sys, os, numpy as np, cv2
from PIL import Image
math_tau = 2 * np.pi
from scipy import ndimage as ndi
W, SAL, TEL, PIEL, AKSEL, ZAPA = sys.argv[1:7]; os.makedirs(SAL, exist_ok=True); rng = np.random.default_rng(3)
def st(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def ruido(n, celdas, oct=4, semilla=0):
    """Ruido suave repetible (mosaico)."""
    r = np.random.default_rng(semilla); s = np.zeros((n, n), np.float32); am = 1
    for k in range(oct):
        c = min(n, celdas * 2 ** k); g = r.standard_normal((c, c)).astype(np.float32); g = np.pad(g, 2, mode="wrap"); q = cv2.resize(g, None, fx=n / c, fy=n / c, interpolation=cv2.INTER_CUBIC); o = int(2 * n / c); s += am * q[o:o + n, o:o + n]; am *= .5
    return s / s.std()
def normal_de(h, px): dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * px / 2; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * px / 2; return -dx, dy   # h y px en metros y px/m; G hacia arriba
def guarda(n, im, q=92):
    im = np.clip(im, 0, 255).astype(np.uint8); cv2.imwrite(f"{SAL}/{n}", im[..., ::-1] if im.ndim == 3 and im.shape[2] == 3 else im, [cv2.IMWRITE_JPEG_QUALITY, q] if n.endswith('jpg') else [])
def lee(f): return cv2.imread(f, cv2.IMREAD_COLOR)[..., ::-1].astype(np.float32)
def cadenas(S, N):
    """Une los segmentos en líneas y devuelve la longitud recorrida al inicio y final de cada uno (en px)."""
    P = np.round(S[:, :4] * 40000).astype(int); ad = {}
    for i, (a, b, c, d) in enumerate(P): ad.setdefault((a, b), []).append((i, 0)); ad.setdefault((c, d), []).append((i, 1))
    L = np.full((len(S), 2), -1.0); lon = np.hypot(S[:, 2] - S[:, 0], S[:, 3] - S[:, 1]) * N
    for i0 in range(len(S)):
        if L[i0, 0] >= 0: continue
        i, e, x = i0, 0, 0.0
        while L[i, 0] < 0:
            L[i, e], L[i, 1 - e] = x, x + lon[i]; x += lon[i]; k = tuple(P[i, 2:] if e == 0 else P[i, :2]); s = [(j, q) for j, q in ad[k] if L[j, 0] < 0]
            if not s: break
            i, e = s[0]
    return L
def prenda(nom, N, orillo, puntos_orillo, puntos_costura, fruncido, grueso=1.0):
    z = np.load(f"{W}/{nom}_uv.npz"); S = z["seg"]; esc = float(z["esc"]); px = N * esc; mm = px / 1000; h = np.zeros((N, N), np.float32); hilo = np.zeros((N, N), np.float32); desg = np.zeros((N, N), np.float32)
    den = np.zeros((N, N), np.uint8); uv = z["uv"]; i = 0
    for n in z["n"]: q = uv[i:i + n]; i += n; cv2.fillConvexPoly(den, np.round(np.c_[q[:, 0] * N, (1 - q[:, 1]) * N]).astype(np.int32), 1)
    for tipo in (0, 1):
        T = S[S[:, 4] == tipo]; L = cadenas(T, N); lin = np.zeros((N, N), bool); arc = np.zeros((N, N), np.float32)
        for (a, b, c, d, *_), (l0, l1) in zip(T, L):
            k = int(max(2, np.hypot(c - a, d - b) * N * 2)); t = np.linspace(0, 1, k); x = np.clip(((a + (c - a) * t) * N).astype(int), 0, N - 1); y = np.clip(((1 - b - (d - b) * t) * N).astype(int), 0, N - 1); lin[y, x] = True; arc[y, x] = l0 + (l1 - l0) * t
        if not lin.any(): continue
        dist, (iy, ix) = ndi.distance_transform_edt(~lin, return_indices=True); s = arc[iy, ix] / px; d = dist / px
        fr = np.interp((s * 260) % 4096, np.arange(4096), ndi.gaussian_filter1d(rng.standard_normal(4096), 1.6, mode="wrap") * 1.8).astype(np.float32)
        if tipo == 0:   # dobladillo: doble capa, canto redondeado y fruncido suave junto al pespunte
            h += .0009 * (1 - st(orillo, orillo + .0016, d)) * st(0, .0015, d) + fruncido * .7 * fr * np.exp(-((d - orillo) / .009) ** 2); pts = puntos_orillo
        else:           # costura: surco, montado de una tela sobre otra y fruncido
            h += -.0011 * np.exp(-(d / .0011) ** 2) + .0005 * (1 - st(.007, .0085, d)) + fruncido * fr * np.exp(-(d / .013) ** 1.3); pts = puntos_costura
        g_ = grueso if tipo == 0 else 1.0
        for p in pts:
            pun = (np.abs(d - p) < .00062 * g_) & (((s / (.0036 * g_)) % 1) < .70) & (den > 0); b = cv2.GaussianBlur(pun.astype(np.float32), (0, 0), .55); hilo = np.maximum(hilo, b); h += .0005 * g_ * b - .0007 * g_ * np.exp(-((d - p) / (.0013 * g_)) ** 2)
        desg = np.maximum(desg, np.exp(-(d / .004) ** 2) * (.6 + .4 * np.clip(fr, -1, 1)))
    B = lee(f"{W}/{nom}_normal.png"); B = cv2.resize(B, (N, N), interpolation=cv2.INTER_CUBIC) / 127.5 - 1; dx, dy = normal_de(cv2.GaussianBlur(h, (0, 0), .5), px); f = 1.35; bz = np.maximum(B[..., 2], .4)
    nn = np.dstack([B[..., 0] / bz * f + dx, B[..., 1] / bz * f + dy, np.ones((N, N))]); nn /= np.linalg.norm(nn, axis=2, keepdims=True); guarda(nom + "_n.png", nn * 127.5 + 127.5)
    ao = cv2.resize(lee(f"{W}/{nom}_ao.png")[..., 0], (N, N), interpolation=cv2.INTER_CUBIC) / 255; ao = cv2.GaussianBlur(np.where(den > 0, ao, 1), (0, 0), 2)
    # curvatura del relieve: la tela se aclara donde roza y se oscurece en los pliegues
    cu = ndi.gaussian_filter(np.gradient(nn[..., 0], axis=1) - np.gradient(nn[..., 1], axis=0), 3.0); cu = np.clip(.5 + .11 * np.tanh(cu * 22) + .2 * desg + .03 * ruido(N, 8, 5, 5), 0, 1); guarda(nom + "_m.png", np.dstack([ao * 255, cu * 255, hilo * 255])); print(nom, "px/m", round(px)); return px
prenda("camiseta", 2048, .024, (.0215, .0150), (.0022,), .00035, 1.5)      # dobladillo de dos agujas: dos pespuntes paralelos a 6 mm
prenda("pantalon", 2048, .022, (.0195, .0025), (.0022, .0085), .0005)
def detalle(a, nom, n=512, gamma=1.0):
    """Trama: RG = normal, B = variación de luz del hilo."""
    q = lee(f"{TEL}/{a}/{a}_1K-JPG_NormalGL.jpg"); c = lee(f"{TEL}/{a}/{a}_1K-JPG_Color.jpg").mean(2); c = c / cv2.GaussianBlur(c, (0, 0), 40); c = cv2.resize(c, (n, n), interpolation=cv2.INTER_AREA); q = cv2.resize(q, (n, n), interpolation=cv2.INTER_AREA); guarda(nom, np.dstack([q[..., 0], q[..., 1], np.clip(128 * (1 + (c - 1) * gamma), 0, 255)]))
detalle("Fabric069", "sarga_d.png", gamma=.55); detalle("Fabric061", "punto_d.png", gamma=.7)
# canalé: acanalado vertical con puntadas
n = 256; x = np.linspace(0, 8 * np.pi * 2, n, endpoint=False); y = np.linspace(0, 24 * np.pi * 2, n, endpoint=False); h = (np.abs(np.sin(x / 2))[None] ** .6 * (1 + .12 * np.sin(y)[:, None])).astype(np.float32); dx, dy = normal_de(h, 1.0); k = 3.2; q = np.dstack([dx * k * 2.2, dy * k, np.ones((n, n))]); q /= np.linalg.norm(q, axis=2, keepdims=True); guarda("canale_d.png", np.dstack([q[..., 0] * 127 + 128, q[..., 1] * 127 + 128, 70 + 75 * h / h.max()]))

# arrugas de postura: crestas horizontales onduladas que aparecen al encoger el tronco o subir los brazos (mosaico)
n = 512; yy, xx = np.mgrid[0:n, 0:n] / n; o1 = ruido(n, 3, 3, 31); o2 = ruido(n, 4, 3, 32); f = np.sin(math_tau * (yy * 7 + .16 * o1 + .10 * np.sin(math_tau * xx))); h = (1 - np.abs(f)) ** 1.6 * np.clip(.55 + .5 * o2, 0, 1.3); h = cv2.GaussianBlur(np.pad(h, 16, mode="wrap").astype(np.float32), (0, 0), 3)[16:-16, 16:-16]; dx, dy = normal_de(h * .010, n / .45); q = np.dstack([dx, dy, np.ones((n, n))]); q /= np.linalg.norm(q, axis=2, keepdims=True); guarda("arrugas_n.png", q * 127.5 + 127.5)

# ------------------------------------------------------------------ piel
N = 2048; z = np.load(W + "/piel_uv.npz"); P = np.zeros((N, N, 3), np.float32); M = np.zeros((N, N), bool); uv, co = z["uv"], z["co"]; i = 0
for n in z["n"]:
    for t in range(1, n - 1):
        I = [i, i + t, i + t + 1]; a, b, c = [np.array([uv[k][0] * N, (1 - uv[k][1]) * N]) for k in I]; x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int); x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1; X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1)); D = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(D) < 1e-9: continue
        u = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / D; v = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / D; w = 1 - u - v; k = (u > -.02) & (v > -.02) & (w > -.02) & (X >= 0) & (Y >= 0) & (X < N) & (Y < N); P[Y[k], X[k]] = u[k, None] * co[I[0]] + v[k, None] * co[I[1]] + w[k, None] * co[I[2]]; M[Y[k], X[k]] = True
    i += n
C = lee(PIEL); lin = (C / 255) ** 2.2; hsv = None
tono = np.array([.84, .75, .70]); lin = lin * tono; g = lin.mean(2, keepdims=True); lin = g + (lin - g) * .98
x, y, zz = P[..., 0], P[..., 1], P[..., 2]; cab = zz > 1.62
d = P - np.array([0, -.018, 1.815]); az = np.abs(np.arctan2(d[..., 0], -d[..., 1])); el = np.arcsin(np.clip(d[..., 2] / (np.linalg.norm(d, axis=2) + 1e-6), -1, 1)); lim = np.interp(az, [0, .5, .80, .95, 1.12, 1.42, 1.62, 1.9, 2.3, 3.15], [.42, .40, .33, .10, -.34, -.34, -.04, -.45, -.80, -.95])
grano = ruido(N, 700, 1, 1); medio = ruido(N, 40, 4, 2); fino = ruido(N, 300, 2, 9)
pelo = np.where(M & cab, np.maximum(st(-.03, .10, el - lim + .02 * medio), .85 * st(1.5, 1.8, az) * st(-.36, .02, el - lim + .03 * medio)), 0) * np.clip(.86 + .12 * grano, .5, 1); pelo = cv2.GaussianBlur(pelo.astype(np.float32), (0, 0), .6)
# sombra de barba: mandíbula, mentón y bigote, muy leve
barba = np.where(M & cab, st(1.752, 1.70, zz) * st(1.625, 1.655, zz) * st(.02, -.05, y), 0) * np.clip(.7 + .3 * grano, 0, 1.3)
lin *= (1 + .022 * fino + .014 * medio)[..., None]; lin *= 1 - barba[..., None] * np.array([.17, .14, .10]); lin = lin * (1 - pelo[..., None] * .93) + np.array([.020, .012, .008]) * pelo[..., None] * .93
ao = cv2.resize(lee(W + "/piel_ao.png")[..., 0], (N, N)) / 255; ao = np.where(M, ao, 1)
rojo = np.where(M & cab, np.exp(-((np.abs(x) - .045) ** 2 + (zz - 1.755) ** 2) / .0006) + np.exp(-(x ** 2 + (zz - 1.752) ** 2) / .0002), 0); lin *= 1 - rojo[..., None] * np.array([.0, .10, .10])
# alrededor de la isla UV se extiende el color para que los mipmaps no saquen bordes
ii = ndi.distance_transform_edt(~M, return_distances=False, return_indices=True); lin = lin[ii[0], ii[1]]; guarda("piel.jpg", np.clip(lin, 0, 1) ** (1 / 2.2) * 255, 93)
A = cv2.resize(lee(AKSEL), (N, N)) / 127.5 - 1; az_ = np.maximum(A[..., 2], .4); br = st(.2, .3, np.abs(x)) * .95
hp = -np.maximum(0, ruido(N, 420, 2, 21) - .4) * .00005 + ruido(N, 1000, 1, 22) * .000008; dx, dy = normal_de(hp.astype(np.float32), 1800); L = ndi.gaussian_filter(C.mean(2), 1.0); L = L - ndi.gaussian_filter(L, 10); lx, ly = normal_de((L * .00001).astype(np.float32), 1800)   # poros + microrelieve sacado de la propia piel
nn = np.dstack([A[..., 0] / az_ * br + dx + lx * 1.5, A[..., 1] / az_ * br + dy + ly * 1.5, np.ones((N, N))]); nn /= np.linalg.norm(nn, axis=2, keepdims=True); guarda("piel_n.jpg", nn * 127.5 + 127.5, 94)
grasa = np.where(M & cab, np.exp(-(x ** 2 / .0012)) * st(-.02, -.10, y), 0); labio = np.where(M & cab, np.exp(-(x / .022) ** 4 - ((zz - 1.722) / .008) ** 4) * (y < -.1), 0)
ru = .56 - .12 * grasa - .16 * labio + .30 * pelo + .05 * np.clip(medio, -1, 1) + .05 * np.clip(fino, -1, 1); fina = np.where(M & cab, st(.062, .080, np.abs(x)) * (y > -.09) * (y < .03) * (zz < 1.83) * (zz > 1.72), 0)
guarda("piel_m.png", cv2.resize(np.dstack([ao * 255, ru * 255, fina * 255]).astype(np.float32), (1024, 1024), interpolation=cv2.INTER_AREA))

# ------------------------------------------------------------------ pelo: 4 mechones con hebras que se juntan en la punta
H, Wd, K = 1024, 256, 3; at = np.zeros((H, Wd * 4, 3), np.float32)
for m in range(4):
    a = np.zeros((H, Wd), np.float32); lu = np.zeros((H, Wd), np.float32); r = np.random.default_rng(50 + m); nm = [110, 95, 125, 80][m]; grupos = r.uniform(.2, .8, 3 + m % 2)
    for k in range(nm):
        x0 = r.uniform(.04, .96); g = grupos[np.argmin(np.abs(grupos - x0))]; xf = g + (x0 - g) * r.uniform(.15, .75); fin = r.uniform(.55, 1.0); t = np.linspace(0, 1, 60); xx = x0 + (xf - x0) * t ** 1.6 + .02 * np.sin(t * r.uniform(2, 6) + r.uniform(0, 6)); yy = t * fin; lz = r.uniform(.35, 1.0); g0 = r.uniform(2.6, 5.2)
        capa = np.zeros((H, Wd), np.uint8)
        for q in range(59): cv2.line(capa, (int(xx[q] * Wd * 16), int(yy[q] * H * 16)), (int(xx[q + 1] * Wd * 16), int(yy[q + 1] * H * 16)), 255, max(1, int(round(g0 * (1 - t[q] ** 2.2) + .8))), cv2.LINE_AA, 4)
        c = capa / 255; lu = lu * (1 - c) + lz * c; a = np.maximum(a, c)
    f = np.linspace(0, 1, H)[:, None]; a = np.maximum(a, (1 - st(.0, .30, f)) * (np.abs(np.linspace(-1, 1, Wd))[None] < .9)); lu *= .92 + .16 * np.random.default_rng(m).random((1, Wd)); at[:, m * Wd:(m + 1) * Wd] = np.dstack([lu, a, np.broadcast_to(1 - f, (H, Wd))])
at = cv2.resize(at, (512, 512), interpolation=cv2.INTER_AREA); guarda("pelo.png", at * 255)

# ------------------------------------------------------------------ zapatilla: blanco / gris / negro con acento cobre
c = lee(ZAPA + "/im4.jpg") / 255; mx, mn = c.max(2), c.min(2); sat = np.where(mx > .02, (mx - mn) / (mx + 1e-4), 0); r = st(.35, .6, sat) * (c[..., 0] > c[..., 2]); s = c.shape[0]; yy, xx = np.mgrid[0:s, 0:s] / s; logo = (xx > .24) & (xx < .345) & (yy > .24) & (yy < .40)
g = c.mean(2, keepdims=True); c2 = c * (1 - r[..., None]) + np.where(logo[..., None], g * .12, np.array([.62, .30, .14]) * (mx[..., None] / .9)) * r[..., None]; az_z = lee(ZAPA + "/im1.jpg") / 255; malla_ = (az_z[..., 2] - az_z[..., 0] > .25) & (r < .2) & (g[..., 0] < .5); c2 = np.where(malla_[..., None], c2 * 1.55 + .05, c2); c2 *= (1 + .04 * cv2.resize(ruido(512, 10, 5, 4), (s, s)))[..., None]; guarda("zapatilla.jpg", cv2.resize(np.clip(c2, 0, .93), (1024, 1024), interpolation=cv2.INTER_AREA) * 255)
guarda("zapatilla_n.jpg", cv2.resize(lee(ZAPA + "/im2.jpg"), (1024, 1024), interpolation=cv2.INTER_AREA), 94); guarda("zapatilla_m.jpg", cv2.resize(lee(ZAPA + "/im0.jpg"), (1024, 1024), interpolation=cv2.INTER_AREA))

# ------------------------------------------------------------------ logotipo: P angular (blanco sobre transparente, un canal)
q = np.zeros((2048, 2048), np.uint8); I = lambda *p: np.array([[int(a * 20.48), int(b * 20.48)] for a, b in p], np.int32); sk = lambda *p: I(*[(a + (50 - b) * .22, b) for a, b in p])
cv2.fillPoly(q, [sk((22, 14), (74, 14), (84, 24), (84, 48), (70, 62), (43, 62), (40, 50), (62, 50), (68, 44), (68, 32), (63, 27), (18, 27))], 255, cv2.LINE_AA); cv2.fillPoly(q, [sk((22, 35), (52, 35), (49, 45), (38, 45), (34, 88), (18, 88), (22, 45), (14, 45))], 255, cv2.LINE_AA)
guarda("logo.png", cv2.resize(q, (512, 512), interpolation=cv2.INTER_AREA)); 
# cejas y pestañas: mismo dibujo, con cuerpo suficiente para verse como pelo y no como una raya
for org, nom, f in (("eyebrows/eyebrow012/eyebrow012.png", "cejas.png", 1.5), ("eyelashes/eyelashes01/eyelashes01.png", "pestanas.png", 1.2)):
    im = Image.open("/opt/mh/assets/" + org).convert("RGBA"); al = np.asarray(im)[..., 3] / 255; al = np.clip(al * f, 0, 1); im = Image.fromarray(np.dstack([np.full(al.shape + (3,), 255), al * 255]).astype(np.uint8)).resize((512, 512), Image.LANCZOS); im.save(SAL + "/" + nom)
print("listo")
