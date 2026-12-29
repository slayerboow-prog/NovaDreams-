#!/usr/bin/env python3
"""Camiseta de corte recto: del pecho al bajo el costado cae en línea, sin cintura metida ni bajo acampanado.
Uso: recta.py entra.glb sale.glb [cuánto 0-1]"""
import sys, json, struct
import numpy as np

b = bytearray(open(sys.argv[1], "rb").read()); K = float(sys.argv[3]) if len(sys.argv) > 3 else 0.75
n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); base = 28 + n


def vista(i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; c = {"VEC2": 2, "VEC3": 3}[a["type"]]
    return np.ndarray((a["count"], c), "<f4", b, base + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", 0) or 4 * c, 4))


ALTO, BAJO = 1.27, 0.885
for x in j["nodes"]:
    if x.get("name") != "camiseta" or "mesh" not in x: continue
    A = j["meshes"][x["mesh"]]["primitives"][0]["attributes"]; P = vista(A["POSITION"]); U = vista(A["TEXCOORD_0"])
    cuerpo = (U[:, 1] > 0.70) & (P[:, 1] < 1.33) & (np.abs(P[:, 0]) < 0.24)
    cz = 0.03; an = np.arctan2(P[:, 0], P[:, 2] - cz); R = np.hypot(P[:, 0], P[:, 2] - cz)
    def radio(y, a):      # radio de la prenda a esa altura y en esa dirección
        w = np.exp(-((P[cuerpo, 1] - y) / 0.015) ** 2) * np.exp(-((np.angle(np.exp(1j * (an[cuerpo] - a)))) / 0.14) ** 2) + 1e-12
        return (w * R[cuerpo]).sum() / w.sum()
    A0 = np.linspace(-np.pi, np.pi, 73); arr = np.array([radio(ALTO, a) for a in A0]); aba = np.array([radio(BAJO + 0.03, a) for a in A0])
    lado = np.abs(np.sin(A0)) ** 1.5
    # el bajo, a los lados, no más ancho que lo que pide la cadera; el pecho manda
    meta_b = aba - np.maximum(aba - arr * 0.99, 0) * 0.45 * lado
    t = np.clip((ALTO - P[:, 1]) / (ALTO - BAJO), 0, 1.1)
    ra, rb, r0 = (np.interp(an, A0, v) for v in (arr, meta_b, aba))
    recta = ra + (rb - ra) * t
    s = np.clip((ALTO + 0.04 - P[:, 1]) / 0.10, 0, 1); s = s * s * (3 - 2 * s)
    falta = np.maximum(recta - R, 0) * K * np.interp(an, A0, 0.35 + 0.65 * lado)
    u = np.clip((1.02 - P[:, 1]) / 0.12, 0, 1)
    d = np.where(cuerpo, s * falta - u * np.maximum(r0 - rb, 0), 0)
    print("fuera máx cm %.1f  dentro máx cm %.1f" % (100 * d.max(), -100 * d.min()))
    f = 1 + d / np.maximum(R, 1e-4)
    P[:, 0] *= f; P[:, 2] = cz + (P[:, 2] - cz) * f
open(sys.argv[2], "wb").write(b)
