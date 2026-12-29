#!/usr/bin/env python3
"""Costuras de la camiseta: los dos bordes de una costura llevan la misma marca de profundidad (color azul), y todo el bajo la
lleva entera: es la que evita que el pantalón asome a través de la tela. Uso: costura.py entra.glb sale.glb"""
import sys, json, struct
import numpy as np

b = bytearray(open(sys.argv[1], "rb").read())
n = struct.unpack("<I", b[12:16])[0]
j = json.loads(b[20:20 + n])
base = 28 + n


def vista(i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    t = {5126: "<f4", 5123: "<u2", 5121: "u1"}[a["componentType"]]; c = {"VEC3": 3, "VEC4": 4}[a["type"]]
    o = base + v.get("byteOffset", 0) + a.get("byteOffset", 0); paso = v.get("byteStride", 0) or np.dtype(t).itemsize * c
    return np.ndarray((a["count"], c), t, b, o, (paso, np.dtype(t).itemsize))


for m in j["meshes"]:
    if "camiseta" not in m["name"].lower(): continue
    for p in m["primitives"]:
        A = p["attributes"]
        if "COLOR_0" not in A: continue
        P, C = vista(A["POSITION"]), vista(A["COLOR_0"])
        if C[:, 2].max() == 0: continue
        tope = {"<u2": 65535, "u1": 255}.get(C.dtype.str.replace("|", ""), 1.0) if C.dtype.kind == "u" else 1.0
        if C.dtype.kind == "u": tope = np.iinfo(C.dtype).max
        u = np.clip((1.20 - P[:, 1]) / 0.12, 0, 1); u = u * u * (3 - 2 * u)
        az = np.maximum(C[:, 2].astype(float), u * tope)
        _, g = np.unique(np.round(P, 5), axis=0, return_inverse=True); g = g.ravel()
        mx = np.zeros(g.max() + 1); np.maximum.at(mx, g, az)
        print("costuras igualadas", int((np.abs(mx[g] - C[:, 2]) > 1e-3 * tope).sum()), "de", len(P))
        C[:, 2] = mx[g].astype(C.dtype)
open(sys.argv[2], "wb").write(b)
