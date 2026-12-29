#!/usr/bin/env python3
"""Camiseta con caída de algodón: cuelga recta desde el pecho y los omóplatos en vez de seguir cada músculo, y la manga lleva aire.

Uso: suelta.py entrada.glb salida.glb [holgura en metros]
"""
import json
import struct
import sys

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.sparse import csr_matrix

from brazos_arriba import C, T, normales, suave


MUSCULO = 1.0
LARGO = 0.045        # m que se alarga por abajo
CINTURA = 0.012      # m que entra cada lado en la cintura
ESPALDA = 0.022      # m que gana cada lado


def main(ent, sal, aire=0.012):
    f = bytearray(open(ent, "rb").read())
    n = struct.unpack("<I", f[12:16])[0]
    g = json.loads(bytes(f[20:20 + n]))

    def vista(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t, c = np.dtype(T[a["componentType"]]), C[a["type"]]
        return np.ndarray((a["count"], c), t, f, 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * c, t.itemsize))

    nd = next(x for x in g["nodes"] if x.get("name") == "camiseta")
    sk = g["skins"][nd["skin"]]
    nom = [g["nodes"][j]["name"] for j in sk["joints"]]
    mats = vista(sk["inverseBindMatrices"])
    rep = lambda b: np.linalg.inv(mats[nom.index(b)].reshape(4, 4).T.astype(float))[:3, 3]
    h, c = rep("upperarm_l"), rep("lowerarm_l")
    prims = g["meshes"][nd["mesh"]]["primitives"]
    pos = [vista(p["attributes"]["POSITION"]) for p in prims]
    P = np.concatenate(pos).astype(float)
    y = P[:, 1] - h[1] + 1.568
    ap = np.stack([abs(P[:, 0]), P[:, 1], P[:, 2]], 1)
    eje = c - h
    largo = np.linalg.norm(eje)
    eje = eje / largo
    t = (ap - h) @ eje / largo
    rb = ap - h - np.outer((ap - h) @ eje, eje)
    # peso de manga: lo que mueve el brazo
    J = np.concatenate([vista(p["attributes"]["JOINTS_0"]) for p in prims]).astype(int)
    W = np.concatenate([vista(p["attributes"]["WEIGHTS_0"]) for p in prims]).astype(float)
    brazo = [i for i, x in enumerate(nom) if x.startswith(("upperarm", "hombro", "manga"))]
    m = (np.isin(J, brazo) * W).sum(1) / W.sum(1)
    manga = suave(0.35, 0.9, m) * suave(0.12, 0.45, t)
    # tronco: radio por ángulo y altura; hacia abajo la tela no vuelve a meterse
    tro = (m < 0.3) & (y < 1.50)
    zc = np.median(P[tro, 2])
    an, r = np.arctan2(P[:, 2] - zc, P[:, 0]), np.hypot(P[:, 0], P[:, 2] - zc)
    na, ny = 72, 60
    y1, y0 = 1.46, y[tro].min()
    ia = ((an + np.pi) / (2 * np.pi) * na).astype(int) % na
    iy = np.clip(((y1 - y) / (y1 - y0) * (ny - 1)).round().astype(int), 0, ny - 1)
    s, k = np.zeros((ny, na)), np.zeros((ny, na))
    q = tro & (y < y1 + 0.01)
    np.add.at(s, (iy[q], ia[q]), r[q])
    np.add.at(k, (iy[q], ia[q]), 1)
    s, k = gaussian_filter(s, (1, 1.2), mode=("nearest", "wrap")), gaussian_filter(k, (1, 1.2), mode=("nearest", "wrap"))
    R = s / np.maximum(k, 1e-6)
    cae = np.maximum.accumulate(R, axis=0)
    angs = (np.arange(na) + 0.5) / na * 2 * np.pi - np.pi
    lado = abs(np.cos(angs)) ** 4                # en los costados menos: ahí cuelga el brazo
    baja = np.linspace(0, 1, ny)[:, None]
    nuevo = R + (cae - R) * (0.85 - 0.45 * lado) + aire * suave(0.0, 0.35, baja) * (1.35 - 0.7 * lado)
    tope = aire * (1.7 - 1.35 * lado)               # suelta, no una campana
    dif = gaussian_filter(tope * np.tanh((nuevo - R) / tope), (3, 2), mode=("nearest", "wrap"))
    # lectura bilineal
    fy, fa = np.clip((y1 - y) / (y1 - y0) * (ny - 1), 0, ny - 1.001), ((an + np.pi) / (2 * np.pi) * na - 0.5) % na
    y_, a_ = fy.astype(int), fa.astype(int) % na
    u, v = fy - y_, fa - np.floor(fa)
    d = (dif[y_, a_] * (1 - u) + dif[y_ + 1, a_] * u) * (1 - v) + (dif[y_, (a_ + 1) % na] * (1 - u) + dif[y_ + 1, (a_ + 1) % na] * u) * v
    # bultos y pliegues de la propia malla: se alisan (el dobladillo conserva su grosor)
    Rl = gaussian_filter(R, (3.0, 2.2), mode=("nearest", "wrap"))
    lisa = (Rl[y_, a_] * (1 - u) + Rl[y_ + 1, a_] * u) * (1 - v) + (Rl[y_, (a_ + 1) % na] * (1 - u) + Rl[y_ + 1, (a_ + 1) % na] * u) * v
    d += (lisa - r) * 0.85 * suave(y0 + 0.02, y0 + 0.07, y) * (1 - suave(0.010, 0.025, abs(lisa - r)))
    d *= (1 - suave(0.1, 0.6, m)) * (1 - suave(1.40, 1.50, y))
    # sin escalones entre un punto y el de al lado
    corte = np.cumsum([0] + [len(x) for x in pos])
    I = np.concatenate([vista(p["indices"]).reshape(-1, 3).astype(int) + corte[i] for i, p in enumerate(prims)])
    _, pr0, w0 = np.unique(np.round(P * 2e4).astype(int), axis=0, return_index=True, return_inverse=True)
    w0 = w0.ravel()
    e = w0[I]
    e = np.concatenate([e[:, [0, 1]], e[:, [1, 2]], e[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    G = csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(pr0), len(pr0)))
    gr = np.maximum(np.asarray(G.sum(1)).ravel(), 1)
    dd = d[pr0]
    for _ in range(25):
        dd = 0.4 * dd + 0.6 * (G @ dd) / gr
    d = dd[w0]
    # espalda un pelín más ancha: de los hombros a las costillas, en una sola curva
    P[:, 0] += np.sign(P[:, 0]) * ESPALDA * (suave(1.10, 1.43, y) * (1 - 0.75 * suave(1.46, 1.56, y))) * suave(0.06, 0.16, abs(P[:, 0])) * (1 - suave(0.3, 0.9, m) * suave(0.0, 0.35, t))
    P[:, 0] += np.cos(an) * d
    P[:, 2] += np.sin(an) * d
    # Musculatura bajo la tela. x lateral, y altura (la articulación del hombro está a 1,568): columna, trapecios, omóplatos,
    # dorsales y lumbares por detrás; pectorales, esternón y abdomen por delante. En metros hacia fuera.
    ax = abs(P[:, 0])
    gx = lambda x0, y0_, sx, sy, giro=0.0: np.exp(-(((ax - x0) * np.cos(giro) + (y - y0_) * np.sin(giro)) / sx) ** 2 - ((-(ax - x0) * np.sin(giro) + (y - y0_) * np.cos(giro)) / sy) ** 2)
    franja = lambda a_, b_, c_, d_: suave(a_, b_, y) * (1 - suave(c_, d_, y))
    atras = MUSCULO * (
        - 0.0105 * np.exp(-(ax / 0.030) ** 2) * franja(1.02, 1.14, 1.50, 1.60)            # surco de la columna
        + 0.0070 * np.exp(-((ax - 0.055) / 0.026) ** 2) * franja(1.00, 1.08, 1.22, 1.36)     # lumbares: dos columnas
        + 0.0120 * gx(0.098, 1.445, 0.038, 0.075, 0.30)                                      # omóplato
        - 0.0060 * gx(0.130, 1.375, 0.030, 0.022, -0.5)                                      # hueco bajo el omóplato
        + 0.0130 * gx(0.140, 1.300, 0.042, 0.090, -0.28)                                     # dorsal ancho, hacia la cintura
        + 0.0080 * gx(0.050, 1.560, 0.045, 0.050)                                            # trapecio
        - 0.0110 * np.exp(-((y - 1.13) / 0.085) ** 2))                                       # hueco lumbar: la espalda no baja recta
    alante = MUSCULO * (
        0.0110 * gx(0.082, 1.405, 0.055, 0.050, 0.25)                                        # pectoral
        - 0.0060 * np.exp(-(ax / 0.024) ** 2) * franja(1.33, 1.38, 1.47, 1.53)             # esternón
        - 0.0060 * np.exp(-((y - 1.325) / 0.022) ** 2) * suave(0.0, 0.05, ax)                # sombra bajo el pecho
        - 0.0050 * np.exp(-((y - 1.16) / 0.09) ** 2))
    cara = np.clip((P[:, 2] - zc) / 0.07, -1, 1)
    libre = 1 - suave(0.25, 0.8, m)
    P[:, 2] += (np.where(cara > 0, alante, 0) * suave(0.1, 0.8, cara) - np.where(cara < 0, atras, 0) * suave(0.1, 0.8, -cara)) * libre
    # contorno atlético: cintura recogida y costados en V
    P[:, 0] -= np.sign(P[:, 0]) * CINTURA * np.where(y > 1.13, np.exp(-((y - 1.13) / 0.11) ** 2), 1.0 - 1.9 * suave(0.0, 0.17, 1.13 - y)) * suave(0.05, 0.15, ax) * libre
    # más larga: se estira de la cintura para abajo
    P[:, 1] -= LARGO * np.clip((1.20 - y) / (1.20 - y.min()), 0, 1) * libre
    # Manga lisa: un tubo que cae recto del hombro a la boca, sin pliegues ni globo; más abierta por debajo
    ej = eje
    f1 = np.cross(ej, [0, 0, 1.0])
    f1 /= np.linalg.norm(f1)
    f2 = np.cross(ej, f1)
    rm, am = np.linalg.norm(rb, axis=1), np.arctan2(rb @ f2, rb @ f1)
    es_m = (m > 0.6) & (t > 0.10) & (rm < 0.14)
    boca = t[es_m].max()
    base = lambda an, tt: np.stack([np.ones_like(an), np.cos(an), np.sin(an), np.cos(2 * an), np.sin(2 * an), tt, tt * np.cos(an), tt * np.sin(an)], 1)
    # se ajusta al hombro y a media manga (donde aún no hay globo) y de ahí sigue recto
    q = es_m & (t < boca * 0.55)
    coef = np.linalg.lstsq(base(am[q], t[q]), rm[q], rcond=None)[0]
    npiel = next(x for x in g["nodes"] if x.get("name") == "piel")
    Q = np.concatenate([vista(p["attributes"]["POSITION"]) for p in g["meshes"][npiel["mesh"]]["primitives"]]).astype(float)
    Q[:, 0] = abs(Q[:, 0])
    tq = (Q - h) @ eje / largo
    qb = Q - h - np.outer((Q - h) @ eje, eje)
    rq, aq = np.linalg.norm(qb, axis=1), np.arctan2(qb @ f2, qb @ f1)
    c2 = (tq > boca - 0.12) & (tq < boca + 0.06) & (rq < 0.10)
    piel = np.linalg.lstsq(base(aq[c2], tq[c2]), rq[c2], rcond=None)[0]
    fin = base(am, np.full_like(am, boca)) @ piel + aire * 1.15      # en la boca: el brazo y el aire
    ini = base(am, np.full_like(am, boca * 0.30)) @ coef
    k_ = suave(0.0, 1.0, (t / boca - 0.30) / 0.70) * 0.5 + np.clip((t / boca - 0.30) / 0.70, 0, 1) * 0.5
    liso = np.where(t < boca * 0.30, base(am, t) @ coef, ini + (fin - ini) * k_)
    # el dobladillo (dos capas) conserva su grosor
    orilla = suave(boca - 0.10, boca - 0.02, t)
    capa = np.clip(rm - (base(am, t) @ np.linalg.lstsq(base(am[es_m & (t > boca - 0.10)], t[es_m & (t > boca - 0.10)]), rm[es_m & (t > boca - 0.10)], rcond=None)[0]), -0.004, 0.002)
    liso += orilla * capa
    ens = (liso - rm) * suave(0.45, 0.9, m) * suave(0.10, 0.35, t) * (rm < 0.16)
    rn = rb / np.maximum(rm, 1e-6)[:, None]
    P += rn * ens[:, None] * np.stack([np.sign(P[:, 0]), np.ones(len(P)), np.ones(len(P))], 1)
    print("manga: boca t %.2f radio hombro cm %.1f boca %.1f" % (boca, 100 * coef[0], 100 * np.median(fin)))
    print("holgura cm: delante %.1f detrás %.1f costado %.1f manga %.1f" % tuple(100 * x for x in (
        dif[int(ny * .7), na * 3 // 4], dif[int(ny * .7), na // 4], dif[int(ny * .7), 0], ens.max())))
    o = 0
    for p, a in zip(prims, pos):
        a[:] = P[o:o + len(a)]
        ac = g["accessors"][p["attributes"]["POSITION"]]
        no = vista(p["attributes"]["NORMAL"])
        # normales de la forma nueva (uniendo costuras)
        _, pr, w = np.unique(np.round(np.array(a, float) * 2e4).astype(int), axis=0, return_index=True, return_inverse=True)
        tr = w.ravel()[vista(p["indices"]).reshape(-1, 3).astype(int)]
        nn = normales(np.array(a, float)[pr], tr)[w.ravel()]
        bien = np.linalg.norm(nn, axis=1) > 0.5
        no[bien] = nn[bien]
        o += len(a)
    open(sal, "wb").write(f)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 0.012)
