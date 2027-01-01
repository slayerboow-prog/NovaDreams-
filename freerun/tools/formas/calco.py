#!/usr/bin/env python3
"""La cabeza de la súper nova, calcada trazo a trazo: curvas puestas a mano (en píxeles de un lienzo de 1240 x 1520, con la cara girada GIRO a la
derecha) de las que salen la textura de líneas y las superficies de las plumas. Un solo lado: el otro es su espejo.
  python3 tools/formas/calco.py salida.png"""
import sys, numpy as np
from scipy.interpolate import PchipInterpolator, splprep, splev
from scipy.spatial import cKDTree, Delaunay
AN, AL = 1240, 1520
U0, K, GIRO, YB0, VB = 720., 2400., np.radians(21.5), 1.642, 1343.      # eje de la cabeza, píxeles por metro, giro, y dónde cae la barbilla
CG, SG = np.cos(GIRO), np.sin(GIRO)
# [puntos, ancho (px) al principio, en medio y al final, brillo]
TRAZOS = [
    # mandíbula y cara
    [[(850, 1343), (795, 1325), (735, 1290), (660, 1255), (590, 1215), (565, 1180), (545, 1130), (510, 1105), (440, 1095), (385, 1075), (340, 1060)], 9, 7, 7, .90],
    [[(862, 1343), (872, 1300), (885, 1250), (893, 1200), (893, 1150), (886, 1110)], 9, 6, 2, .55],
    # el destello del ojo: nace en la ceja, se enciende y baja partiendo la cara
    [[(440, 757), (520, 778), (600, 810), (650, 848), (700, 870), (750, 897), (790, 932), (820, 978), (845, 1040), (860, 1108)], 7, 21, 5, 1.25],
    [[(600, 742), (650, 790), (690, 838), (735, 880)], 5, 16, 8, .95],
    [[(440, 757), (410, 750), (416, 780), (440, 802), (466, 842)], 6, 6, 4, .75],
    # el ala de la sien
    [[(112, 148), (103, 205), (103, 245), (120, 300), (122, 330)], 3, 6, 8, .80],
    [[(120, 312), (185, 335), (260, 380), (315, 425), (328, 455), (360, 493), (410, 530), (460, 562), (545, 552)], 8, 8, 6, .85],
    [[(185, 408), (240, 436), (290, 441), (318, 452)], 7, 6, 5, .65],
    [[(120, 328), (185, 405), (215, 470), (240, 530), (270, 595), (310, 640), (390, 670), (480, 700), (540, 735), (590, 764)], 9, 10, 6, 1.0],
    [[(270, 532), (310, 570), (370, 600), (430, 597), (480, 620), (560, 670), (612, 730), (660, 790), (700, 862)], 5, 9, 10, .95],
    [[(560, 680), (640, 712), (690, 745), (703, 790), (728, 842)], 6, 7, 4, .70],
    [[(475, 822), (490, 880), (520, 930), (547, 957), (595, 1010), (640, 1052), (662, 1092)], 6, 7, 3, .80],
    [[(255, 765), (310, 810), (380, 845), (430, 880), (468, 915)], 5, 8, 7, .85],
    [[(182, 788), (230, 815), (290, 860), (350, 885), (420, 900), (468, 915), (522, 937), (547, 957)], 9, 9, 7, .95],
    [[(103, 300), (90, 345), (82, 390), (85, 460), (100, 560), (130, 640), (165, 740), (190, 810), (225, 880), (240, 930), (270, 985), (310, 1035), (340, 1060)], 6, 13, 10, 1.05],
    [[(116, 350), (140, 420), (166, 500), (150, 557), (170, 630), (190, 700), (215, 750), (252, 820)], 5, 7, 6, .75],
    [[(150, 565), (190, 570), (235, 588)], 6, 5, 3, .55], [[(122, 340), (146, 400), (190, 480), (238, 522)], 6, 7, 5, .75],
    [[(228, 882), (270, 910), (320, 940), (360, 1000), (380, 1068)], 9, 8, 6, .80], [[(360, 1000), (400, 1036), (442, 1066)], 5, 5, 3, .50],
    # la pluma alta, que sube desde la ceja por encima del cráneo
    [[(332, 24), (360, 70), (440, 145), (512, 225), (562, 290), (607, 326)], 4, 9, 5, .85],
    [[(360, 74), (395, 160), (430, 215), (460, 285), (520, 350), (560, 400), (572, 430), (612, 472), (645, 520), (670, 548), (676, 592), (730, 665), (760, 730), (777, 792)], 6, 10, 4, 1.0],
    [[(460, 285), (490, 350), (515, 410), (530, 462)], 7, 10, 9, .85], [[(340, 125), (370, 190), (397, 242)], 3, 5, 3, .45], [[(410, 275), (435, 320), (452, 362)], 3, 5, 3, .45],
    # el borde del cráneo, despejado
    [[(670, 548), (720, 560), (790, 585), (850, 622), (905, 668), (945, 740), (968, 820)], 8, 9, 4, .85]]
BRASAS = [(530, 495, 62, 74, 1.5), (430, 555, 95, 50, .75), (560, 640, 90, 50, .80), (330, 570, 80, 55, .45), (640, 770, 80, 55, .75), (200, 720, 45, 130, .40), (300, 860, 90, 40, .40),
          (760, 965, 90, 55, .75), (560, 880, 70, 45, .30), (130, 380, 35, 70, .45), (470, 330, 45, 110, .55), (360, 960, 60, 60, .30)]      # por dónde va la brasa
# contornos de las dos superficies (lo demás va pintado en la propia cabeza)
ALA = [(112, 146), (122, 290), (187, 331), (262, 376), (320, 422), (364, 489), (412, 526), (462, 558), (560, 560), (640, 620), (700, 740), (735, 842), (716, 884), (712, 960), (706, 1040), (690, 1120), (650, 1185), (600, 1190), (560, 1150), (512, 1109),
       (444, 1094), (385, 1079), (338, 1066), (306, 1039), (266, 989), (234, 933), (219, 883), (184, 813), (159, 743), (124, 643), (94, 563), (79, 462), (76, 390), (85, 343), (97, 300), (97, 244), (104, 204)]
ALTA = [(329, 18), (364, 66), (444, 140), (516, 219), (566, 284), (612, 322), (636, 400), (664, 500), (678, 546), (736, 662), (767, 729), (783, 800), (742, 770), (690, 700), (640, 610), (560, 572), (470, 560), (425, 520), (440, 455), (478, 400), (484, 352), (455, 288), (425, 218), (390, 163), (354, 76)]

def suave(P, n=240):
    P = np.array(P, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]); t = np.linspace(0, d[-1], max(n, int(d[-1])))
    return np.stack([PchipInterpolator(d, P[:, k])(t) for k in (0, 1)], 1) if len(P) < 4 else np.stack(splev(t / d[-1], splprep(P.T, u=d / d[-1], s=len(P) * 2.0)[0]), 1), t / d[-1]
def textura():
    nuc, hal = np.zeros((AL, AN)), np.zeros((AL, AN))
    az = np.random.default_rng(3); todos = []
    for P, a0, a1, a2, br in TRAZOS:                      # cada trazo lleva hilos finos que se separan y vuelven, como en la lámina
        C, u = suave(P); todos.append((C, u, a0, a1, a2, br)); tg = np.gradient(C, axis=0); no = np.stack([-tg[:, 1], tg[:, 0]], 1) / (np.linalg.norm(tg, axis=1)[:, None] + 1e-9)
        for _ in range(3 if len(C) > 300 else 1):
            i0 = az.integers(0, max(len(C) // 3, 1)); i1 = len(C) - az.integers(0, max(len(C) // 3, 1)); C2 = C[i0:i1]; u2 = np.linspace(0, 1, len(C2))
            if len(C2) > 60: todos.append((C2 + no[i0:i1] * (az.choice([-1, 1]) * (6 + 16 * az.random()) * np.sin(np.pi * u2) ** .8 + 3 * np.sin(u2 * 9 + az.random() * 6))[:, None], u2, 2, 3.2, 1.5, br * .42))
    for C, u, a0, a1, a2, br in todos:
        an = PchipInterpolator([0, .55, 1], [a0, a1, a2])(u); M = 75
        x0, x1, y0, y1 = [int(v) for v in (max(C[:, 0].min() - M, 0), min(C[:, 0].max() + M, AN), max(C[:, 1].min() - M, 0), min(C[:, 1].max() + M, AL))]
        yy, xx = np.mgrid[y0:y1, x0:x1]; d, i = cKDTree(C).query(np.stack([xx.ravel(), yy.ravel()], 1), distance_upper_bound=M + 5); ok = np.isfinite(d); i = np.where(ok, i, 0)
        fin = np.interp(u[i], [0, .05, .93, 1], [.35, 1, 1, .15]); w = an[i] * .62
        nuc[y0:y1, x0:x1] = np.maximum(nuc[y0:y1, x0:x1], np.where(ok, np.exp(-(d / w) ** 2) * br * fin, 0).reshape(xx.shape)); g = np.where(ok, np.exp(-d / (w * 3.2 + 5)) * br * fin * .42, 0).reshape(xx.shape)
        hal[y0:y1, x0:x1] = 1 - (1 - np.clip(hal[y0:y1, x0:x1], 0, .98)) * (1 - np.clip(g, 0, .95))
    yy, xx = np.mgrid[0:AL, 0:AN]; fu = np.full((AL, AN), .07)
    for x, y, rx, ry, b in BRASAS: fu += .95 * b * np.exp(-((xx - x) / rx) ** 2 - ((yy - y) / ry) ** 2)
    return nuc, hal, fu
def dentro(Q, P):
    x, y = Q[:, 0], Q[:, 1]; r = np.zeros(len(Q), bool)
    for (ax, ay), (bx, by) in zip(P, np.roll(P, -1, 0)): r ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay + 1e-12) + ax)
    return r
def malla(P, paso=11.):
    """Triangula el contorno por dentro, con el borde suave"""
    P = np.array(P, float); B = []
    for a, b in zip(P, np.roll(P, -1, 0)): n = max(int(np.linalg.norm(b - a) / paso), 1); B += [a + (b - a) * k / n for k in range(n)]
    B = np.array(B); f = .25
    for _ in range(3):
        sig, ant = np.roll(B, -1, 0) - B, B - np.roll(B, 1, 0); ang = np.abs(sig[:, 0] * ant[:, 1] - sig[:, 1] * ant[:, 0]) / (np.linalg.norm(sig, axis=1) * np.linalg.norm(ant, axis=1) + 1e-9)
        B = np.where((ang > .8)[:, None], B, B * (1 - 2 * f) + f * (np.roll(B, 1, 0) + np.roll(B, -1, 0)))      # el borde se alisa menos en las puntas
    x0, y0 = B.min(0); x1, y1 = B.max(0); gx, gy = np.meshgrid(np.arange(x0, x1, paso), np.arange(y0, y1, paso * .87)); gx[1::2] += paso / 2; G = np.stack([gx.ravel(), gy.ravel()], 1)
    G = G[dentro(G, B)]; G = G[cKDTree(B).query(G)[0] > paso * .55]; V = np.concatenate([B, G]); F = Delaunay(V).simplices; F = F[dentro(V[F].mean(1), B)]
    return V, F
def a_lienzo(x, y, z): return U0 + K * (-x * CG + z * SG), VB - (y - YB0) * K      # del espacio de la cabeza (lado bueno) al lienzo
def al_ala(V):
    """Dónde cae cada punto del ala: sale de la sien y se abre hacia atrás, más cuanto más arriba"""
    U = (U0 - V[:, 0]) / K; y = YB0 + (VB - V[:, 1]) / K; b0 = np.interp(y, [1.75, 1.86, 2.0], [-.045, -.060, -.030]); b1 = np.interp(y, [1.75, 1.88, 2.02, 2.15], [.115, .155, .225, .270]); a0 = .076; m = (b1 - b0) / .130
    a = (U - SG * b0 + SG * a0 * m) / (CG + SG * m); return np.stack([a, y, -(b0 + (a - a0) * m)], 1)
def a_lo_alto(V):
    U = (U0 - V[:, 0]) / K; y = YB0 + (VB - V[:, 1]) / K; a = np.interp(V[:, 1], [20, 300, 560, 800], [.110, .078, .044, .020]) + .62 * (U - np.interp(V[:, 1], [20, 300, 560, 800], [.160, .090, .050, -.024])); return np.stack([a, y, -(U - a * CG) / SG], 1)
if __name__ == '__main__':
    from PIL import Image
    n, h, f = textura(); im = np.stack([np.clip(n / 1.3, 0, 1), np.clip(h, 0, 1), np.clip(f / 2, 0, 1)], -1)
    Image.fromarray((im * 255).astype(np.uint8)).resize((1024, 1256), Image.LANCZOS).save(sys.argv[1])
    if len(sys.argv) > 2:                                 # vista de comprobación, en colores
        oro, cal = np.array([.80, .33, .06]), np.array([1., .80, .50]); c = np.array([.03, .012, .006]) + oro * (f[..., None] * .42 + h[..., None] * .62) + cal * n[..., None]
        m = np.zeros((AL, AN), bool); yy, xx = np.mgrid[0:AL, 0:AN]; Q = np.stack([xx.ravel(), yy.ravel()], 1)
        for P in (ALA, ALTA): m |= dentro(Q, np.array(P, float)).reshape(AL, AN)
        c = np.where(m[..., None], c, c * .75); Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(sys.argv[2])
