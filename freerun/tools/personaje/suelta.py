#!/usr/bin/env python3
"""Camiseta con caída de algodón: cuelga recta desde el pecho y los omóplatos en vez de seguir cada músculo, y la manga lleva aire.

Uso: suelta.py entrada.glb salida.glb [holgura en metros]
"""
import json
import struct
import sys

import numpy as np
from scipy.ndimage import gaussian_filter

from brazos_arriba import C, T, normales, suave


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
    tope = aire * (2.0 - 0.7 * lado)               # suelta, no una campana
    dif = gaussian_filter(tope * np.tanh((nuevo - R) / tope), (3, 2), mode=("nearest", "wrap"))
    # lectura bilineal
    fy, fa = np.clip((y1 - y) / (y1 - y0) * (ny - 1), 0, ny - 1.001), ((an + np.pi) / (2 * np.pi) * na - 0.5) % na
    y_, a_ = fy.astype(int), fa.astype(int) % na
    u, v = fy - y_, fa - np.floor(fa)
    d = (dif[y_, a_] * (1 - u) + dif[y_ + 1, a_] * u) * (1 - v) + (dif[y_, (a_ + 1) % na] * (1 - u) + dif[y_ + 1, (a_ + 1) % na] * u) * v
    d *= (1 - suave(0.1, 0.6, m)) * (1 - suave(1.40, 1.50, y))
    P[:, 0] += np.cos(an) * d
    P[:, 2] += np.sin(an) * d
    ens = 1.0 * aire * manga * suave(0.1, 0.6, t)
    rn = rb / np.maximum(np.linalg.norm(rb, axis=1), 1e-6)[:, None]
    P += rn * ens[:, None] * np.stack([np.sign(P[:, 0]), np.ones(len(P)), np.ones(len(P))], 1)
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
