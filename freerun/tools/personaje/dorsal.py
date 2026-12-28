#!/usr/bin/env python3
"""Costado y brazos: el dorsal es del tronco, no del brazo, y el bíceps tiene el vientre en su sitio.

Al levantar los brazos, la tela y la piel del costado seguían a los huesos del hombro y salía un bulto pegado al brazo.
Aquí esa zona (por debajo de la articulación y hacia dentro de la axila) pasa a seguir a la caja torácica. La forma en
reposo apenas cambia: se afina el costado y se reparten los pesos. Uso: dorsal.py entrada.glb salida.glb [fuerza 0..1]
"""
import json
import struct
import sys

import numpy as np

T = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
C = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}
MENOS_DORSAL = 0.8
BRAZO = ("hombro1", "hombro2", "upperarm", "clavicle")


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# Silueta del brazo de un deportista, del hombro (0) al codo (1): radios en metros por delante (bíceps), por detrás (tríceps) y a
# los lados. El vientre del bíceps va a media altura; el modelo traía el bulto casi en el codo y parecía partido.
TRAMO = [0.30, 0.42, 0.50, 0.58, 0.66, 0.74, 0.82, 0.90, 1.00]
DELANTE = [0.058, 0.061, 0.063, 0.063, 0.061, 0.057, 0.052, 0.048, 0.047]
DETRAS = [0.052, 0.053, 0.054, 0.054, 0.051, 0.047, 0.043, 0.039, 0.034]
LADOS = [0.052, 0.054, 0.054, 0.053, 0.050, 0.047, 0.044, 0.043, 0.043]


def biceps(pos, js, w, nom, hueso):
    for sd in "lr":
        u, c, h = (hueso(b + sd) for b in ("upperarm_", "lowerarm_", "hand_"))
        eje, ant = c - u, h - c
        largo = np.linalg.norm(eje)
        eje, ant = eje / largo, ant / np.linalg.norm(ant)
        delante = ant - eje * (ant @ eje)
        delante /= np.linalg.norm(delante)
        r = pos - u
        t = r @ eje / largo
        r = r - np.outer(r @ eje, eje)
        rad = np.maximum(np.linalg.norm(r, axis=1), 1e-6)
        co = (r @ delante) / rad
        meta = np.interp(t, TRAMO, LADOS) * (1 - co ** 2) + np.where(co > 0, np.interp(t, TRAMO, DELANTE), np.interp(t, TRAMO, DETRAS)) * co ** 2
        del_brazo = (np.isin(js, [i for i, x in enumerate(nom) if x in ("upperarm_" + sd, "lowerarm_" + sd, "hombro1_" + sd, "hombro2_" + sd)]) * w).sum(1)
        q = suave(0.36, 0.50, t) * (1 - suave(0.86, 1.02, t)) * suave(0.5, 0.9, del_brazo) * (np.sign(pos[:, 0]) == np.sign(u[0]))
        pos += r * ((meta / rad - 1) * q)[:, None]
        # lo que siempre tapa la manga se encoge: con el brazo en alto no asoma por la tela
        tapa = (1 - suave(0.30, 0.43, t)) * suave(0.5, 0.9, del_brazo) * (np.sign(pos[:, 0]) == np.sign(u[0]))
        pos -= r * (0.6 * tapa)[:, None]


def trapecio(xy, pos, idx, js, w, vueltas=30):
    """Del cuello al hombro los pesos cambian poco a poco: al subir el brazo queda una cuesta seguida y no un escalón."""
    x, y = xy.T
    m = suave(0.085, 0.125, x) * (1 - suave(0.27, 0.33, x)) * suave(1.44, 1.52, y)
    if not (m > 0).any():
        return 0
    _, u = np.unique(np.round(pos * 2e4).astype(int), axis=0, return_inverse=True)
    u = u.ravel()
    n = u.max() + 1
    d, c, mu = np.zeros((n, js.max() + 1)), np.zeros(n), np.zeros(n)
    for q in range(4):
        np.add.at(d, (u, js[:, q]), w[:, q])
    np.add.at(c, u, 1)
    d /= c[:, None]
    mu[u] = m
    t = u[idx.reshape(-1, 3).astype(int)]
    e = np.concatenate([t[:, [a, b]] for a, b in ((0, 1), (1, 2), (2, 0), (1, 0), (2, 1), (0, 2))])
    e = e[mu[e[:, 0]] > 0]
    g = np.maximum(np.bincount(e[:, 0], minlength=n), 1)[:, None]
    for _ in range(vueltas):
        a = np.zeros_like(d)
        np.add.at(a, e[:, 0], d[e[:, 1]])
        d += (a / g - d) * (0.8 * mu)[:, None]
    sel = np.nonzero(mu[u] > 0)[0]
    for i in sel:
        o = np.argsort(-d[u[i]])[:4]
        js[i], w[i] = o, d[u[i]][o] / d[u[i]][o].sum()
    return len(sel)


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
        mats = vista(g["skins"][nd["skin"]]["inverseBindMatrices"])

        def hueso(b, mats=mats, nom=nom):
            return np.linalg.inv(mats[nom.index(b)].reshape(4, 4).T.astype(float))[:3, 3]

        hombro = hueso("upperarm_l")      # las medidas van respecto al hombro de cada personaje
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
            # Sin dorsal: lo que ahora es del tronco y sobresale se mete hacia dentro, para que el costado baje recto desde el brazo
            pv = vista(at["POSITION"])
            if nd["name"] == "piel":
                biceps(pos, js, w, nom, hueso)
            lim = 0.178 + 0.026 * (1 - suave(1.16, 1.42, y))
            fuera = np.maximum(x - lim, 0)
            mete = fuera * MENOS_DORSAL * (1 - suave(1.44, 1.56, y)) * suave(1.14, 1.30, y) * (1 - suave(0.24, 0.33, x))
            pv[:] = pos
            pv[:, 0] = pos[:, 0] - np.sign(pos[:, 0]) * mete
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
            if nd["name"] in ("camiseta", "piel"):
                cambia += trapecio(np.stack([x, y], 1), pos, vista(p["indices"]), js, w)
            if cambia:
                r = np.round(w * esc) if esc > 1 else w
                if esc > 1:
                    r[np.arange(len(r)), r.argmax(1)] += esc - r.sum(1)
                ws[:] = r.astype(ws.dtype)
                print(nd["name"], "vértices cambiados", cambia, "de", len(pos))
    open(sal, "wb").write(f)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 1.0)
