#!/usr/bin/env python3
"""El dorsal es del tronco, no del brazo: reparte de nuevo los pesos bajo la axila.

Al levantar los brazos, la tela y la piel del costado seguían a los huesos del hombro y salía un bulto pegado al brazo.
Aquí esa zona (por debajo de la articulación y hacia dentro de la axila) pasa a seguir a la caja torácica. La forma en
reposo no cambia: solo los pesos. Uso: dorsal.py entrada.glb salida.glb [fuerza 0..1]
"""
import json
import struct
import sys

import numpy as np

T = {5121: "u1", 5123: "<u2", 5126: "<f4"}
C = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}
BRAZO = ("hombro1", "hombro2", "upperarm", "clavicle")


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def main(ent, sal, fuerza=1.0):
    f = bytearray(open(ent, "rb").read())
    n = struct.unpack("<I", f[12:16])[0]
    g = json.loads(bytes(f[20:20 + n]))
    base = 28 + n

    def vista(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = np.dtype(T[a["componentType"]])
        c = C[a["type"]]
        o = base + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        paso = v.get("byteStride") or t.itemsize * c
        return np.ndarray((a["count"], c), t, f, o, (paso, t.itemsize))

    for nd in g["nodes"]:
        if "mesh" not in nd or "skin" not in nd or nd.get("name") not in ("camiseta", "piel", "cuerpo"):
            continue
        nom = [g["nodes"][j]["name"] for j in g["skins"][nd["skin"]]["joints"]]
        torax = nom.index("spine_03")
        ib = vista(g["skins"][nd["skin"]]["inverseBindMatrices"])[nom.index("upperarm_l")].reshape(4, 4)
        hombro = np.linalg.inv(ib.T.astype(float))[:3, 3]      # las medidas van respecto al hombro de cada personaje
        brazo = [i for i, x in enumerate(nom) if x.startswith(BRAZO)]
        for p in g["meshes"][nd["mesh"]]["primitives"]:
            at = p["attributes"]
            pos = np.array(vista(at["POSITION"]), float)
            js, ws = vista(at["JOINTS_0"]), vista(at["WEIGHTS_0"])
            esc = 1.0 if ws.dtype.kind == "f" else float(np.iinfo(ws.dtype).max)
            w = np.array(ws, float) / esc
            x, y = abs(pos[:, 0]) - hombro[0] + 0.251, pos[:, 1] - hombro[1] + 1.568
            # cuánto pasa al tórax: todo por debajo de la axila y nada en la hombrera; se apaga al entrar en la manga
            k = fuerza * (1 - suave(1.45, 1.61, y)) * (1 - suave(0.23, 0.36, x)) * suave(1.2, 1.3, y)
            cambia = 0
            for i in np.nonzero(k > 0.01)[0]:
                es = np.isin(js[i], brazo) & (w[i] > 0)
                q = (w[i] * es).sum() * k[i]
                if q <= 0.002:
                    continue
                w[i][es] *= 1 - k[i]
                h = np.nonzero((js[i] == torax) & (w[i] > 0))[0]
                h = h[0] if len(h) else int(np.argmin(w[i]))
                if js[i][h] != torax:
                    w[i][h] = 0
                    js[i][h] = torax
                w[i][h] += q
                w[i] /= w[i].sum()
                cambia += 1
            if cambia:
                r = np.round(w * esc) if esc > 1 else w
                if esc > 1:
                    r[np.arange(len(r)), r.argmax(1)] += esc - r.sum(1)
                ws[:] = r.astype(ws.dtype)
                print(nd["name"], "vértices cambiados", cambia, "de", len(pos))
    open(sal, "wb").write(f)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 1.0)
