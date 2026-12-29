#!/usr/bin/env python3
"""Pantalón cargo de pernera recta: cae del glúteo y del muslo hasta el tobillo sin marcar la pantorrilla, con glúteos y la pieza
de la entrepierna metida por dentro.

Uso: pantalon.py entrada.glb salida.glb
"""
import json
import struct
import sys

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

from brazos_arriba import C, T, normales, suave

# altura · centro x · medio ancho · z de detrás · z de delante (m, pierna izquierda en reposo)
CORTE = np.array([
    [0.74, 0.130, 0.106, -0.082, 0.158],
    [0.62, 0.150, 0.095, -0.086, 0.146],
    [0.50, 0.172, 0.087, -0.087, 0.130],
    [0.38, 0.188, 0.081, -0.085, 0.108],
    [0.26, 0.200, 0.076, -0.079, 0.092],
    [0.16, 0.209, 0.073, -0.070, 0.086],
    [0.08, 0.214, 0.072, -0.062, 0.092]])[::-1]


def main(ent, sal):
    f = bytearray(open(ent, "rb").read())
    n = struct.unpack("<I", f[12:16])[0]
    g = json.loads(bytes(f[20:20 + n]))

    def vista(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t, c = np.dtype(T[a["componentType"]]), C[a["type"]]
        return np.ndarray((a["count"], c), t, f, 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * c, t.itemsize))

    nd = next(x for x in g["nodes"] if x.get("name") == "pantalon")
    p = g["meshes"][nd["mesh"]]["primitives"][0]
    pos = vista(p["attributes"]["POSITION"])
    P0 = pos.astype(float)
    I = vista(p["indices"]).reshape(-1, 3).astype(int)
    _, pr, w = np.unique(np.round(P0 * 2e4).astype(int), axis=0, return_index=True, return_inverse=True)
    w = w.ravel()
    e = w[I]
    e = np.concatenate([e[:, [0, 1]], e[:, [1, 2]], e[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    G = csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(pr), len(pr)))
    G.data[:] = 1
    gr = np.maximum(np.asarray(G.sum(1)).ravel(), 1)[:, None]
    nc, com = connected_components(G, False)
    U = P0[pr]
    tam = np.bincount(com)
    cuerpo = com == tam.argmax()
    ingle = np.zeros(len(U), bool)
    for c in range(nc):
        m = com == c
        if c != tam.argmax() and U[m, 0].min() < 0 < U[m, 0].max():
            ingle |= m
    d = np.zeros_like(U)
    for lado in (1, -1):
        x, y, z = U[:, 0] * lado, U[:, 1], U[:, 2]
        q = cuerpo & (x > -0.005) & (y < 0.80)
        cx = np.interp(y, CORTE[:, 0], CORTE[:, 1])
        an_ = np.interp(y, CORTE[:, 0], CORTE[:, 2])
        zb, zf = np.interp(y, CORTE[:, 0], CORTE[:, 3]), np.interp(y, CORTE[:, 0], CORTE[:, 4])
        cz, pr_ = (zb + zf) / 2, (zf - zb) / 2
        an, r = np.arctan2(z - cz, x - cx), np.hypot(x - cx, z - cz)
        # sección redondeada, algo cuadrada como la tela de sarga
        s = (abs(np.cos(an) / an_) ** 2.3 + abs(np.sin(an) / pr_) ** 2.3) ** (-1 / 2.3)
        # lo que la malla tiene de pliegue propio se conserva en parte: es tela, no un tubo
        ny, na = 90, 60
        iy, ia = np.clip((y / 0.80 * ny).astype(int), 0, ny - 1), ((an + np.pi) / (2 * np.pi) * na).astype(int) % na
        A, K = np.zeros((ny, na)), np.zeros((ny, na))
        np.add.at(A, (iy[q], ia[q]), r[q])
        np.add.at(K, (iy[q], ia[q]), 1)
        gf = lambda M: gaussian_filter(M, (3.5, 3), mode=("nearest", "wrap"))
        liso = (gf(A) / np.maximum(gf(K), 1e-6))[iy, ia]
        fino = np.clip(r - liso, -0.010, 0.010) * 0.45
        # pliegues que hace la tela al apoyarse en la zapatilla y detrás de la rodilla
        fino += 0.0040 * np.sin((y + 0.018 * np.cos(an - 0.6)) * 2 * np.pi / 0.052) * np.exp(-((y - 0.165) / 0.045) ** 2) * (0.6 + 0.4 * np.cos(an - 1.2))
        fino += 0.0030 * np.sin((y + 0.02 * np.cos(an)) * 2 * np.pi / 0.065) * np.exp(-((y - 0.50) / 0.055) ** 2) * suave(0.0, 0.9, -np.sin(an))
        k = (1 - suave(0.60, 0.76, y)) * q
        nr = (s + fino - r) * k
        d[:, 0] += lado * np.cos(an) * nr
        d[:, 2] += np.sin(an) * nr
    # glúteos: dos volúmenes redondos que caen en la pernera
    x, y, z = abs(U[:, 0]), U[:, 1], U[:, 2]
    glu = 0.042 * np.exp(-((x - 0.078) / 0.062) ** 2 - ((y - 0.865) / np.where(y > 0.865, 0.062, 0.115)) ** 2) * (1 - suave(-0.055, 0.02, z))
    d[:, 2] -= glu * cuerpo
    # cadera: baja en curva hasta el bolsillo, sin escalón
    # el borde de fuera de cada altura se lleva a una curva continua de la cintura al bolsillo
    al = np.linspace(0.70, 1.08, 77)
    hay = np.array([x[cuerpo & (abs(y - a) < 0.008)].max() for a in al])
    curva = np.interp(al, [0.70, 0.78, 0.84, 0.90, 0.95, 1.00, 1.04, 1.08], [0.236, 0.238, 0.230, 0.209, 0.183, 0.163, 0.152, 0.146])
    falta = gaussian_filter(np.maximum(curva - hay, 0), 2.0)
    zm = 0.035
    costado = suave(0.25, 0.95, x / np.interp(y, al, hay)) 
    d[:, 0] += np.sign(U[:, 0]) * np.interp(y, al, falta, left=0) * costado * cuerpo
    for _ in range(12):
        l = (G @ d) / gr
        d = np.where((cuerpo & (y > 0.10))[:, None], 0.5 * d + 0.5 * l, d)
    # entre las dos perneras la malla tiene un hueco y lo cierra una pieza aparte: se le da la superficie del propio pantalón
    # (a ras en el centro, metida bajo las perneras por los bordes) para que se vea una sola tela
    V_ = U + d
    ambos = lambda M: np.concatenate([M, M * [-1, 1, 1]])
    lib = cuerpo & (x > 0.035) & (x < 0.13) & (y > 0.72) & (y < 1.08)
    guia = ambos(V_[lib])
    raras = {}
    for s_ in (-1, 1):          # detrás, delante
        gl = guia[s_ * (guia[:, 2] - 0.035) > 0]
        qi = np.flatnonzero(ingle & (s_ * (z - 0.035) > 0))
        dist = ((U[qi][:, None, :2] - gl[None, :, :2]) / [0.045, 0.014]) ** 2
        pe = np.exp(-dist.sum(2) / 2) + 1e-12
        niv = (gl[:, 2] * s_ * pe).sum(1) / pe.sum(1)      # altura media de la tela a ese nivel, de lado a lado
        meta = niv - 0.007 * np.exp(-(x[qi] / 0.014) ** 2) + 0.002 - 0.030 * suave(0.045, 0.078, x[qi])
        k = suave(0.795, 0.86, y[qi]) * suave(0.0, 0.03, s_ * (z[qi] - 0.035))
        d[qi, 2] += s_ * (meta - s_ * z[qi]) * k - 0.0
        raras.update(zip(qi, k))
    # bolsillos: van con la tela que tienen debajo
    ci = np.flatnonzero(cuerpo)
    ar = cKDTree(U[ci])
    for c in range(nc):
        m = com == c
        if c == tam.argmax() or ingle[m].any():
            continue
        dist, j = ar.query(U[m], 40)
        pe = np.exp(-(dist / 0.045) ** 2) + 1e-9
        d[m] = (d[ci[j]] * pe[:, :, None]).sum(1) / pe.sum(1)[:, None]
    # el trasero y la bragueta son una sola pieza de tela: en el centro tiran las dos piernas por igual, sin abrirse
    nom = [g["nodes"][j]["name"] for j in g["skins"][nd["skin"]]["joints"]]
    par = np.array([nom.index(b[:-2] + ("_r" if b.endswith("_l") else "_l")) if b.endswith(("_l", "_r")) else i for i, b in enumerate(nom)])
    J, W = vista(p["attributes"]["JOINTS_0"]), vista(p["attributes"]["WEIGHTS_0"])
    M = np.zeros((len(J), len(nom)))
    tope = W[0].sum()
    np.add.at(M, (np.arange(len(J))[:, None], J.astype(int)), W / W.sum(1, keepdims=True).astype(float))
    ce = 0.5 * (1 - suave(0.0, 0.085, abs(P0[:, 0]))) * suave(0.80, 0.86, P0[:, 1])
    M = M * (1 - ce)[:, None] + M[:, par] * ce[:, None]
    orden = np.argsort(-M, 1)[:, :4]
    v4 = np.take_along_axis(M, orden, 1)
    v4 /= v4.sum(1, keepdims=True)
    q = ce > 1e-4
    J[q] = orden[q]
    if W.dtype.kind == "f":
        W[q] = v4[q]
    else:
        en = np.floor(v4 * float(tope)).astype(int)
        en[:, 0] += int(tope) - en.sum(1)
        W[q] = en[q]
    # la pieza del centro se mueve con la tela de al lado
    qv = np.flatnonzero(ingle[w])
    cv = np.flatnonzero(cuerpo[w] & (abs(P0[:, 0]) > 0.03) & (P0[:, 1] > 0.70))
    M0 = np.zeros((len(J), len(nom)))
    np.add.at(M0, (np.arange(len(J))[:, None], J.astype(int)), W / W.sum(1, keepdims=True).astype(float))
    LL = P0[cv] * [1, 1, 1]
    for i in qv:
        lado = 1 if P0[i, 0] >= 0 else -1
        di = ((LL - P0[i]) / [0.05, 0.02, 0.03]) ** 2
        pe = np.exp(-di.sum(1) / 2) * (LL[:, 0] * lado > 0) + 1e-15
        fila = pe @ M0[cv] / pe.sum()
        ce_ = 0.5 * (1 - suave(0.0, 0.085, abs(P0[i, 0])))
        fila = fila * (1 - ce_) + fila[par] * ce_
        o_ = np.argsort(-fila)[:4]
        v_ = fila[o_] / fila[o_].sum()
        J[i] = o_
        if W.dtype.kind == "f":
            W[i] = v_
        else:
            en = np.floor(v_ * float(tope)).astype(int)
            en[0] += int(tope) - en.sum()
            W[i] = en
    P = P0 + d[w]
    pos[:] = P
    V = P[pr]
    nn = normales(V, w[I])
    for _ in range(2):
        nn = nn + 0.6 * (G @ nn) / gr
    # la luz de la pieza del centro es la de la tela que la rodea
    lb = np.flatnonzero(lib)
    ga, gn = ambos(V[lb]), ambos(nn[lb])
    for i, k in raras.items():
        pe = np.exp(-(((ga - V[i]) / [0.05, 0.02, 0.03]) ** 2).sum(1) / 2)
        if pe.sum() > 1e-6:
            m_ = (gn * pe[:, None]).sum(0)
            nn[i] = nn[i] / max(np.linalg.norm(nn[i]), 1e-9) * (1 - k) + m_ / max(np.linalg.norm(m_), 1e-9) * k
    nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
    no = vista(p["attributes"]["NORMAL"])
    signo = np.sign((nn[w] * no).sum(1).mean())
    no[:] = nn[w] * signo
    # la pieza del centro coge su trozo de tela de una zona limpia de la pernera, al mismo tamaño: mismo tono y misma sarga
    uv, ta = vista(p["attributes"]["TEXCOORD_0"]), vista(p["attributes"]["TANGENT"])
    q = ingle[w]
    m_ = cuerpo[w] & (ta[:, 0] > 0.5) & (no[:, 2] > 0.5)
    sg = np.sign(np.median(ta[m_, 3])) if m_.any() else 1.0
    uv[q, 0] = 0.55 + P0[q, 0] * 0.675
    uv[q, 1] = 0.655 - (P0[q, 1] - 0.87) * 0.675
    ta[q] = np.stack([np.ones(q.sum()), np.zeros(q.sum()), np.zeros(q.sum()), np.where(no[q, 2] > 0, sg, -sg)], 1)
    ac = g["accessors"][p["attributes"]["POSITION"]]
    print("movido cm: medio %.1f máx %.1f · signo %d · piezas %d" % (100 * np.linalg.norm(d, axis=1).mean(), 100 * np.linalg.norm(d, axis=1).max(), signo, nc))
    # las carnes que se ven por los rotos no pueden salir de la pernera
    for x_ in g["nodes"]:
        if x_.get("name") != "carne":
            continue
        for q_ in g["meshes"][x_["mesh"]]["primitives"]:
            c_ = vista(q_["attributes"]["POSITION"])
            Q = c_.astype(float)
            baja = Q[:, 1] < 0.9
            if not baja.any() or Q[baja, 1].min() > 0.85:
                continue
            dist, j = cKDTree(V[cuerpo]).query(Q)
            nv = (nn * signo)[cuerpo][j]
            fuera = ((Q - V[cuerpo][j]) * nv).sum(1)
            mete = np.where(baja, np.clip(fuera + 0.010, 0, 0.05), 0)
            c_[:] = Q - nv * mete[:, None]
            print("carne metida", int((mete > 0).sum()), "de", len(Q))
    ac["min"], ac["max"] = np.float32(pos.min(0)).tolist(), np.float32(pos.max(0)).tolist()
    t = json.dumps(g, separators=(",", ":"), ensure_ascii=False).encode()
    t += b" " * (-len(t) % 4)
    resto = bytes(f[20 + n:])
    open(sal, "wb").write(struct.pack("<4sII", b"glTF", 2, 20 + len(t) + len(resto)) + struct.pack("<I4s", len(t), b"JSON") + t + resto)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
