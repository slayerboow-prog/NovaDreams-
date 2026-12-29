"""MÚSCULOS DE LA CARA. Pasa las unidades de expresión de MakeHuman (CC0, esculpidas a mano) a las medidas de la cara del atleta.
Cada celda del atlas es un músculo del lado izquierdo (el derecho se lee en espejo). Filas: músculos 0-7 y 8-15, y dentro de cada una
arriba = cara y labio de arriba, abajo = labio de abajo y mentón.   python3 tools/cara/musculos.py <datos de MPFB> <salida.png> """
import gzip, sys, numpy as np
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image
M, SALE = sys.argv[1:3]
W, H = 96, 160
X = .08; Y0, Y1 = 1.64, 1.90
LR = lambda n: ["eyebrows-left-" + n, "eyebrows-right-" + n]
MUS = [("corrugador", LR("down"), 1.0), ("frontal_dentro", LR("inner-up"), 1.0), ("frontal_fuera", LR("extern-up"), 1.0), ("frontal", LR("up"), 1.0),
       ("procer", ["nose-compression"], 2.6), ("nasal", ["nose-left-elevation", "nose-right-elevation"], 1.0), ("ala", ["nose-left-dilatation", "nose-right-dilatation"], 2.0),
       ("orbicular", ["eye-left-slit", "eye-right-slit"], 1.0),
       ("elevador_labio", ["mouth-elevation"], 1.0), ("cigomatico", ["mouth-corner-puller"], 1.0), ("risorio", ["mouth-retraction"], 1.0),
       ("depresor_comisura", ["mouth-depression"], 1.0), ("depresor_labio", ["mouth-depression-retraction"], 1.0), ("orbicular_boca", ["mouth-pursing"], 1.0),
       ("borde", ["mouth-compression"], 1.0), ("platisma", ["neck-platysma"], 1.0)]
v = []; g = None; cuerpo = set()
for l in open(M + "/3dobjs/base.obj"):
    a = l.split()
    if not a: continue
    if a[0] == "v": v.append([float(x) for x in a[1:4]])
    elif a[0] == "g": g = a[1]
    elif a[0] == "f" and g == "body": cuerpo.update(int(x.split("/")[0]) - 1 for x in a[1:])
v = np.array(v); c = np.array(sorted(cuerpo)); b = v[c]
def lee(n):
    d = np.zeros_like(v)
    for l in gzip.open(M + "/targets/expression/units/caucasian/%s.target.gz" % n, "rt"):
        a = l.split()
        if len(a) == 4 and a[0].isdigit(): d[int(a[0])] = [float(x) for x in a[1:]]
    return d[c]
# medidas emparejadas: altura (mentón, boca, ala de la nariz, ojo, ceja, frente) y anchura
YM = [5.60, 6.20, 6.605, 6.885, 7.310, 7.475, 8.10]; YN = [1.655, 1.712, 1.752, 1.789, 1.8192, 1.8310, 1.89]
fr = (b[:, 1] > 5.5) & (b[:, 1] < 8.3) & (b[:, 2] > .55) & (abs(b[:, 0]) < 1.0)
t = cKDTree(b[fr][:, :2]); z = b[fr][:, 2]
buenos = np.array([z[i] > z[t.query_ball_point(p, .05)].max() - .06 for i, p in enumerate(b[fr][:, :2])])      # sólo la superficie, nada de dentro
I = np.where(fr)[0][buenos]
q = np.stack([b[I, 0] / 11.0, np.interp(b[I, 1], YM, YN)], 1)
gx, gy = np.meshgrid((np.arange(W) + .5) / W * X, Y1 - (np.arange(H) + .5) / H * (Y1 - Y0))
sale = np.zeros((4 * H, 8 * W, 3)); fm = []
for k, (nom, ts, f) in enumerate(MUS):
    d = sum(lee(n) for n in ts)[I] * .1 * .92 * f
    pr = []
    for lab in (0, 1):
        lado = q[:, 1] > 1.7515 if lab == 0 else q[:, 1] < 1.7525
        s = lado if k >= 8 else np.ones(len(q), bool)
        li = LinearNDInterpolator(q[s], d[s]); ne = NearestNDInterpolator(q[s], d[s])
        e = li(gx, gy); m = np.isnan(e[..., 0]); e[m] = ne(gx, gy)[m]
        for a in range(3): e[..., a] = gaussian_filter(e[..., a], 1.6, mode="nearest")
        borde = np.clip((X - gx) / .012, 0, 1) * np.clip((gy - Y0) / .02, 0, 1) * np.clip((Y1 - gy) / .02, 0, 1)
        e *= borde[..., None]
        if nom != "orbicular":      # el párpado lo mueve el ojo: aquí casi no se toca
            o = np.exp(-(np.maximum(abs(gx - .0275) - .008, 0) / .006) ** 2 - ((gy - 1.8185) / .0065) ** 2); e *= (1 - .8 * o)[..., None]
        else: e *= (1.0 / (1.0 + np.exp((gy - 1.8165) / .0008)))[..., None]
        pr.append(e)
    m = max(abs(x).max() for x in pr) + 1e-6; fm.append(m)
    f0, co = divmod(k, 8)
    for lab in (0, 1): sale[(2 * f0 + lab) * H:(2 * f0 + lab + 1) * H, co * W:(co + 1) * W] = pr[lab] / m
    j = np.unravel_index(np.linalg.norm(pr[0], axis=2).argmax(), gx.shape); print("%-18s %.1f mm en (%.3f, %.3f)" % (nom, m * 1e3, gx[j], gy[j]))
Image.fromarray(np.clip(np.round(sale * 127 + 128), 1, 255).astype(np.uint8)).save(SALE)
print("const float MMAX[16] = {%s};" % ", ".join("%.5f" % x for x in fm))
