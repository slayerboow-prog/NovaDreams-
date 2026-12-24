"""Recorta los retratos de un personaje de su hoja de diseño (la hoja NO se guarda en el proyecto).
   python3 -I tools/historia/retratos.py <hoja.png> <carpeta de salida>
Solo recorta, amplía y enmascara: no redibuja ni un rasgo."""
import sys
import cv2
import numpy as np

hoja = cv2.imread(sys.argv[1])
sal = sys.argv[2]
ALTO, REL, INC = 448, 0.92, 0.125          # alto, ancho/alto e inclinación de la ficha (la misma de la hoja)
# nombre: esquina superior izquierda de la ficha en la hoja y alto que ocupa
FICHAS = {"principal": (462, 6, 560), "serio": (1033, 19, 298), "sonrisa": (1345, 19, 298), "abatido": (1048, 334, 286),
    "sorpresa": (1361, 334, 286), "tenso": (995, 638, 281), "pensativo": (1346, 638, 281)}

def ficha(x, y, h):
    s = 4                                   # sobremuestreo del borde
    an = int(round(ALTO * (REL + INC)))
    e = h / ALTO
    M = np.float32([[e, 0, x - INC * h], [0, e, y]])
    im = cv2.warpAffine(hoja, M, (an, ALTO), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
    if e < 1:                               # al ampliar se pierde filo: se devuelve un poco
        im = cv2.addWeighted(im, 1.45, cv2.GaussianBlur(im, (0, 0), 1.3), -0.45, 0)
    p = np.float32([[INC * ALTO, 0], [an, 0], [REL * ALTO, ALTO], [0, ALTO]]) * s
    m = np.zeros((ALTO * s, an * s), np.uint8)
    cv2.fillPoly(m, [p.astype(np.int32)], 255)
    return np.dstack([im, cv2.resize(m, (an, ALTO), interpolation=cv2.INTER_AREA)])

for n, (x, y, h) in FICHAS.items():
    cv2.imwrite(f"{sal}/{n}.png", ficha(x, y, h))

# CUERPO ENTERO: contorno marcado a mano (al doble de tamaño) y el borde exacto lo busca GrabCut en una banda estrecha
CUERPO = (0, 81, 380, 860)
FUERA = [(388, 58), (410, 40), (450, 35), (500, 48), (528, 80), (538, 120), (532, 160), (536, 185), (525, 210), (502, 215), (494, 250), (486, 305),
    (505, 325), (545, 350), (585, 390), (600, 440), (607, 560), (596, 575), (608, 650), (630, 710), (640, 800), (655, 878), (670, 885), (671, 915),
    (662, 925), (680, 975), (668, 1030), (640, 1048), (605, 1040), (592, 1022), (612, 1000), (612, 935), (600, 912), (600, 890), (585, 850), (583, 1010),
    (590, 1060), (580, 1130), (560, 1195), (550, 1195), (540, 1290), (520, 1380), (495, 1480), (488, 1545), (470, 1580), (472, 1612), (500, 1645), (560, 1675),
    (580, 1700), (575, 1717), (430, 1712), (330, 1700), (328, 1665), (352, 1625), (350, 1590), (336, 1560), (342, 1520), (360, 1480), (358, 1420), (375, 1330),
    (388, 1250), (402, 1200), (392, 1110), (390, 1100), (360, 1190), (310, 1310), (275, 1410), (245, 1500), (240, 1560), (212, 1580), (218, 1625), (215, 1660),
    (230, 1690), (228, 1712), (95, 1710), (85, 1680), (98, 1610), (105, 1560), (92, 1520), (105, 1490), (122, 1440), (130, 1370), (160, 1260), (190, 1180),
    (208, 1150), (180, 1140), (175, 1110), (195, 990), (215, 965), (218, 948), (190, 925), (182, 880), (188, 850), (180, 830), (185, 790), (160, 720),
    (132, 620), (135, 580), (155, 470), (146, 450), (175, 390), (185, 340), (235, 295), (280, 275), (330, 272), (375, 262), (385, 240), (376, 190), (374, 155), (388, 120), (385, 75)]
x, y, w, h = CUERPO
im = cv2.resize(hoja[y:y + h, x:x + w], None, fx=2, fy=2, interpolation=cv2.INTER_LANCZOS4)
base = np.zeros(im.shape[:2], np.uint8)
cv2.fillPoly(base, [np.array(FUERA, np.int32)], 1)
k = lambda r: cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))
dentro, amplio = cv2.erode(base, k(9)), cv2.dilate(base, k(8))
m = np.where(dentro > 0, cv2.GC_FGD, np.where(amplio == 0, cv2.GC_BGD, np.where(base > 0, cv2.GC_PR_FGD, cv2.GC_PR_BGD))).astype(np.uint8)
# por tramos: el fondo cambia mucho de arriba abajo
for a in range(0, im.shape[0], 215):
    r = slice(max(a - 60, 0), min(a + 275, im.shape[0]))
    t = m[r].copy()
    cv2.grabCut(im[r], t, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    c = slice(a, min(a + 215, im.shape[0]))
    base[c] = np.isin(t, (cv2.GC_FGD, cv2.GC_PR_FGD))[a - r.start:a - r.start + c.stop - c.start]
base = cv2.morphologyEx(cv2.morphologyEx(base, cv2.MORPH_OPEN, k(2)), cv2.MORPH_CLOSE, k(3))
_, et, st, _ = cv2.connectedComponentsWithStats(base)
base = (et == 1 + np.argmax(st[1:, 4])).astype(np.uint8)
a = np.clip((cv2.GaussianBlur(base.astype(np.float32), (0, 0), 2.2) - 0.5) * 2.4 + 0.32, 0, 1)
# el color del borde se toma de dentro, para que no quede halo del paisaje
firme = cv2.erode(base, k(3)).astype(np.float32)[..., None]
f = im.astype(np.float32)
rel = cv2.GaussianBlur(f * firme, (0, 0), 3) / np.maximum(cv2.GaussianBlur(firme, (0, 0), 3)[..., None], 1e-3)
f = np.where((firme == 0) & (cv2.dilate(base, k(4))[..., None] > 0), rel, f)
sale = np.dstack([np.clip(f, 0, 255), a * 255]).astype(np.uint8)[24:, 72:696]
cv2.imwrite(f"{sal}/cuerpo.png", sale)
