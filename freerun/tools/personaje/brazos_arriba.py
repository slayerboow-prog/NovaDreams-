#!/usr/bin/env python3
"""Forma de «brazos arriba» de la camiseta.

Con el brazo por encima de la cabeza, la malla hace dos bultos (la boca de la manga y el hombro junto al cuello). Aquí se toma la
camiseta en esa postura, se alisa del cuello a la manga y lo que cambia se guarda como dos formas (izquierda y derecha) que el
juego activa según sube cada brazo. Uso: brazos_arriba.py entrada.glb postura.json salida.glb [vista.png]
(postura.json: hueso -> matriz 3x4 de pose por inversa de reposo, sacada del juego colgado de una barra)
"""
import json
import struct
import sys

import numpy as np
import scipy.sparse as sp
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

T = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
C = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normales(p, t):
    n = np.zeros_like(p)
    c = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    for k in range(3):
        np.add.at(n, t[:, k], c)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]


def laplaciano(p, t):
    n = len(p)
    filas, cols, val = [], [], []
    area = np.zeros(n)
    for a, b, c in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        u, v = p[t[:, b]] - p[t[:, a]], p[t[:, c]] - p[t[:, a]]
        cr = np.linalg.norm(np.cross(u, v), axis=1)
        cot = np.clip((u * v).sum(1) / np.maximum(cr, 1e-12), 0.02, 5) / 2
        filas += [t[:, b], t[:, c]]
        cols += [t[:, c], t[:, b]]
        val += [cot, cot]
        np.add.at(area, t[:, a], cr / 6)
    w = sp.csr_matrix((np.concatenate(val), (np.concatenate(filas), np.concatenate(cols))), (n, n))
    return sp.diags(np.asarray(w.sum(1)).ravel()) - w, np.maximum(area, 1e-9)


def main(ent, pose, sal, vista_png=None, cenida="si"):
    f = open(ent, "rb").read()
    n = struct.unpack("<I", f[12:16])[0]
    g = json.loads(f[20:20 + n])
    binario = bytearray(f[28 + n:])
    pose = json.load(open(pose))

    def lee(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = np.dtype(T[a["componentType"]])
        c = C[a["type"]]
        return np.array(np.ndarray((a["count"], c), t, bytes(binario), v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or t.itemsize * c, t.itemsize)))

    nd = next(x for x in g["nodes"] if x.get("name") == "camiseta")
    piel = g["skins"][nd["skin"]]
    nom = [g["nodes"][j]["name"] for j in piel["joints"]]
    mats = lee(piel["inverseBindMatrices"])
    rep = lambda b: np.linalg.inv(mats[nom.index(b)].reshape(4, 4).T.astype(float))[:3, 3]
    hombro, codo = rep("upperarm_l"), rep("lowerarm_l")
    M = np.zeros((len(nom), 3, 4))
    for i, b in enumerate(nom):
        M[i] = np.array(pose[b]).reshape(3, 4) if b in pose else np.eye(4)[:3]
    prims = g["meshes"][nd["mesh"]]["primitives"]
    P, J, W, I, corte = [], [], [], [], [0]
    for p in prims:
        at = p["attributes"]
        P.append(lee(at["POSITION"]).astype(float))
        J.append(lee(at["JOINTS_0"]).astype(int))
        W.append(lee(at["WEIGHTS_0"]).astype(float))
        I.append(lee(p["indices"]).reshape(-1, 3).astype(int) + corte[-1])
        corte.append(corte[-1] + len(P[-1]))
    P, J, W, I = (np.concatenate(x) for x in (P, J, W, I))
    W /= W.sum(1)[:, None]
    # los dos lados de cada costura son el mismo punto
    _, pri, u = np.unique(np.round(P * 2e4).astype(int), axis=0, return_index=True, return_inverse=True)
    u = u.ravel()
    p0, t = P[pri], u[I]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    mez = np.einsum("nk,nkab->nab", W[pri], M[J[pri]])
    q0 = np.einsum("nab,nb->na", mez[:, :, :3], p0) + mez[:, :, 3]
    antes = q0.copy()
    # zona que se alisa: del borde del cuello a dos dedos de la boca de la manga
    x, y = abs(p0[:, 0]), p0[:, 1] - hombro[1] + 1.568
    eje = codo - hombro
    largo = np.linalg.norm(eje)
    esp = p0 * [1, 1, 1]
    esp[:, 0] = x
    a = (esp - hombro) @ (eje / largo) / largo
    # (la cadera de una camiseta ancha también queda por fuera del hombro, pero lejos del eje del brazo)
    en_manga = (x > hombro[0] - 0.01) & (np.linalg.norm(esp - hombro - np.outer(a * largo, eje / largo), axis=1) < 0.13)
    boca = a[en_manga].max()
    prof = np.where(en_manga, boca - a, 1.0) * largo           # metros hasta la boca de la manga
    libre = (x > hombro[0] - CUELLO) & (y > BAJO) & (prof > BOCA)
    L, area = laplaciano(p0, t)
    A = L.T @ sp.diags(1 / area) @ L + TENSO * L
    li, fi = np.nonzero(libre)[0], np.nonzero(~libre)[0]
    # La boca de la manga se ciñe a la piel en todo su contorno (abierta, hacía un pico hacia la cabeza)
    np_ = next(z for z in g["nodes"] if z.get("name") == "piel")
    pp, pn, p_reposo = [], [], []
    for p in g["meshes"][np_["mesh"]]["primitives"]:
        at = p["attributes"]
        a0, j0, w0 = lee(at["POSITION"]).astype(float), lee(at["JOINTS_0"]).astype(int), lee(at["WEIGHTS_0"]).astype(float)
        mz = np.einsum("nk,nkab->nab", w0 / w0.sum(1)[:, None], M[j0])
        pp.append(np.einsum("nab,nb->na", mz[:, :, :3], a0) + mz[:, :, 3])
        no = np.einsum("nab,nb->na", mz[:, :, :3], lee(at["NORMAL"]).astype(float))
        p_reposo.append(a0)
        pn.append(no / np.linalg.norm(no, axis=1)[:, None])
    pp, pn = np.concatenate(pp), np.concatenate(pn)
    p_reposo = np.concatenate(p_reposo)
    oculta = np.zeros(len(pp), bool)
    pon = lambda b, v: M[nom.index(b)][:, :3] @ v + M[nom.index(b)][:, 3]
    for ls, lado in (("l", 1), ("r", -1)):
        h, c = pon("upperarm_" + ls, hombro * [lado, 1, 1]), pon("lowerarm_" + ls, codo * [lado, 1, 1])
        z = (c - h) / np.linalg.norm(c - h)
        e1 = np.cross(z, [0, 0, 1.0])
        e1 /= np.linalg.norm(e1)
        e2 = np.cross(z, e1)

        def cil(v):
            r = v - h
            return r @ z, np.arctan2(r @ e2, r @ e1), np.hypot(r @ e1, r @ e2)

        ci = np.nonzero(en_manga & (prof <= BOCA) & (np.sign(p0[:, 0]) == lado))[0]
        tc, ac, rc = cil(q0[ci])
        ts, ans, rs = cil(pp)
        base = lambda an, tt: np.stack([np.ones_like(an), np.cos(an), np.sin(an), np.cos(2 * an), np.sin(2 * an), tt, tt * np.cos(an), tt * np.sin(an)], 1)
        cerca = (ts > tc.min() - 0.02) & (ts < tc.max() + 0.03) & (rs < 0.10)
        coef = np.linalg.lstsq(base(ans[cerca], ts[cerca] - tc.mean()), rs[cerca], rcond=None)[0]
        piel_r = base(ac, tc - tc.mean()) @ coef
        sobra = rc - piel_r
        nuevo = piel_r + 0.008 + np.clip((sobra - np.percentile(sobra, 5)) * 0.1, 0, 0.004)      # un dedo de aire: es una camiseta, no una malla
        # la piel que tapa la manga hasta con el brazo en alto no se dibuja (asomaba por la tela)
        borde = np.array([np.sort(tc[np.argsort(abs(np.angle(np.exp(1j * (ac - an)))))[:12]])[0] if ok else 0 for an, ok in zip(ans, (rs < 0.13) & (abs(p_reposo[:, 0]) > hombro[0] - 0.02))])
        oculta |= (rs < 0.13) & (np.sign(p_reposo[:, 0]) == lado) & (abs(p_reposo[:, 0]) > hombro[0] - 0.02) & (ts < borde - 0.003)
        if cenida == "si":      # una manga ancha y larga se queda con su vuelo
            q0[ci] += ((np.cos(ac) * (nuevo - rc))[:, None] * e1 + (np.sin(ac) * (nuevo - rc))[:, None] * e2)
        print("manga", ls, "sobraba mm", np.round(1000 * np.percentile(sobra, [5, 50, 95]), 1))
    # y la del escote que queda por fuera del ribete del cuello
    rib = P[corte[1]:]
    rib = rib[rib[:, 1] > hombro[1] - 0.12]
    if len(rib) and len(prims) > 1:
        cz = rib[:, 2].mean()
        ar, rr = np.arctan2(rib[:, 2] - cz, rib[:, 0]), np.hypot(rib[:, 0], rib[:, 2] - cz)
        cand = np.nonzero((abs(p_reposo[:, 0]) < hombro[0]) & (p_reposo[:, 1] < rib[:, 1].max()) & (p_reposo[:, 1] > rib[:, 1].min() - 0.15))[0]
        for i in cand:
            z = np.argsort(abs(np.angle(np.exp(1j * (ar - np.arctan2(p_reposo[i, 2] - cz, p_reposo[i, 0]))))))[:20]
            oculta[i] = np.hypot(p_reposo[i, 0], p_reposo[i, 2] - cz) > rr[z].min() + 0.006 and p_reposo[i, 1] < rib[z, 1].max()
    arb, pn = cKDTree(pp[~oculta]), pn[~oculta]
    pp = pp[~oculta]
    fac = splu(A[li][:, li].tocsc())
    q = q0.copy()
    q[li] = fac.solve(-(A[li][:, fi] @ q0[fi]))
    # El trapecio tira hacia arriba: del cuello a la manga sube en cuesta (sin esto queda una U)
    for lado in (1, -1):
        sl = np.sign(p0[:, 0]) == lado
        cu = q0[sl & (x > hombro[0] - CUELLO - 0.012) & (x < hombro[0] - CUELLO)]
        cu = cu[cu[:, 1].argmax()]
        bo = q0[sl & en_manga & (prof < BOCA)]
        bo = bo[(abs(bo[:, 0])).argmin()]
        for vez in range(4):
            for tr in (0.25, 0.45, 0.65):
                pto = cu + (bo - cu) * tr
                arriba = sl & libre & (normales(q, t)[:, 1] > 0.1)
                c = np.nonzero(arriba)[0]
                c = c[np.argsort(abs(q[c, 0] - pto[0]))[:60]]
                c = c[q[c, 1].argmax()]
                falta = (pto[1] - HUNDE * 4 * tr * (1 - tr)) - q[c, 1]
                fu = np.exp(-((q[li] - q[c]) ** 2).sum(1) / (2 * ANCHO ** 2)) * sl[li] * area[li]
                res = fac.solve(fu)
                q[li, 1] += res * falta / res[np.nonzero(li == c)[0][0]] * 0.6
    # La piel hace de tope: donde asoma, la tela pasa por encima y el resto se reparte sin arrugas
    peso = np.zeros(len(li))
    meta = np.zeros((len(li), 3))
    empuje = A[li][:, li].tocsc() @ q[li]
    for vez in range(6):
        d, k = arb.query(q[li], k=6)
        no = pn[k].mean(1)
        no /= np.linalg.norm(no, axis=1)[:, None]
        hond = ((q[li] - pp[k].mean(1)) * no).sum(1)
        mal = (d[:, 0] < 0.04) & (hond < 0.006)
        meta[mal] = q[li[mal]] + no[mal] * (0.008 - hond[mal])[:, None]
        peso[mal] = 3e4 * area[li[mal]] / area[li].mean()
        q[li] = splu((A[li][:, li] + sp.diags(peso)).tocsc()).solve(empuje + peso[:, None] * meta)
    print("piel que asomaba", int((peso > 0).sum()), "queda", int(mal.sum()))
    if cenida == "si":
        # con el brazo en alto el dorsal se abre: la V se ensancha bajo la axila y se afina hacia la cintura
        g_ = (DORSAL * suave(1.16, 1.45, y) * (1 - 0.8 * suave(1.47, 1.58, y)) - 0.014 * np.exp(-((y - 1.12) / 0.10) ** 2)) * suave(0.05, 0.16, x)
        g_ *= 1 - suave(-0.15, 0.25, a) * en_manga
        ab = np.stack([np.sign(p0[:, 0]) * g_, 0 * g_, 0 * g_], 1)
        # se funde con la manga: ni pico ni escalón en la axila
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        ve = sp.csr_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (len(p0), len(p0)))
        gr = np.maximum(np.asarray(ve.sum(1)).ravel(), 1)[:, None]
        for _ in range(140):
            ab = 0.4 * ab + 0.6 * (ve @ ab) / gr
        # la axila, además, se alisa en la propia postura
        ax = suave(1.30, 1.38, y) * (1 - suave(1.46, 1.52, y)) * suave(0.11, 0.15, x) * (prof > 0.05)
        q = q + ab
        for _ in range(60):
            q = q + (ax * 0.6)[:, None] * ((ve @ q) / gr - q)
    print("puntos alisados", len(li), "cambio medio mm %.1f máximo %.1f" % (1000 * np.linalg.norm(q - antes, axis=1)[li].mean(), 1000 * np.linalg.norm(q - antes, axis=1).max()))
    if vista_png:
        dibuja([antes, q], t, vista_png)
    inv = np.linalg.inv(mez[:, :, :3])
    dp = np.einsum("nab,nb->na", inv, q - antes)
    n0, n1 = normales(antes, t), normales(q, t)
    # la normal cambia lo mismo que en la postura, llevada al reposo
    dn = np.einsum("nba,nb->na", mez[:, :, :3], n1 - n0)
    toca = np.linalg.norm(dn, axis=1) * (np.linalg.norm(q - antes, axis=1) > 1e-6) > 0
    dn[~toca] = 0
    nombres = ["brazo_arriba_l", "brazo_arriba_r"]
    for k, p in enumerate(prims):
        p["targets"] = []
        s = u[corte[k]:corte[k + 1]]
        for lado in (1, -1):
            mio = (np.sign(p0[s, 0]) == lado)[:, None]
            obj = {}
            for clave, d in (("POSITION", dp), ("NORMAL", dn)):
                v = (d[s] * mio).astype("<f4")
                while len(binario) % 4:
                    binario.append(0)
                g["bufferViews"].append({"buffer": 0, "byteOffset": len(binario), "byteLength": v.nbytes})
                binario += v.tobytes()
                g["accessors"].append({"bufferView": len(g["bufferViews"]) - 1, "componentType": 5126, "count": len(v), "type": "VEC3",
                                       "min": v.min(0).tolist(), "max": v.max(0).tolist()})
                obj[clave] = len(g["accessors"]) - 1
            p["targets"].append(obj)
    o0 = quita = 0
    for p in g["meshes"][np_["mesh"]]["primitives"]:
        ia = g["accessors"][p["indices"]]
        tr = lee(p["indices"]).reshape(-1, 3)
        oc = oculta[o0:o0 + g["accessors"][p["attributes"]["POSITION"]]["count"]]
        o0 += len(oc)
        tr = tr[~oc[tr].all(1)] if not oc[tr].all() else tr[:1]
        # los triángulos a medias siguen, con la punta tapada metida hacia dentro
        va = g["accessors"][p["attributes"]["POSITION"]]
        vv = g["bufferViews"][va["bufferView"]]
        for i in np.unique(tr[oc[tr]]).tolist():
            r0 = p_reposo[o0 - len(oc) + i].copy()
            if abs(r0[0]) > hombro[0] - 0.02:
                sg = np.array([np.sign(r0[0]), 1, 1])
                cen = hombro * sg + eje * sg / largo * ((r0 - hombro * sg) @ (eje * sg / largo))
                r0 = cen + (r0 - cen) * 0.62
            else:
                nn = lee(p["attributes"]["NORMAL"])[i]
                r0 = r0 - nn * 0.012
            struct.pack_into("<3f", binario, vv.get("byteOffset", 0) + va.get("byteOffset", 0) + i * (vv.get("byteStride") or 12), *r0)
        quita += ia["count"] // 3 - len(tr)
        v = g["bufferViews"][ia["bufferView"]]
        o = v.get("byteOffset", 0) + ia.get("byteOffset", 0)
        ia["count"] = tr.size
        ia.pop("min", None)
        ia.pop("max", None)
        binario[o:o + tr.nbytes] = tr.tobytes()
    print("triángulos de piel tapados que se quitan", quita)
    me = g["meshes"][nd["mesh"]]
    me["weights"] = [0, 0]
    me.setdefault("extras", {})["targetNames"] = nombres
    while len(binario) % 4:
        binario.append(0)
    g["buffers"][0]["byteLength"] = len(binario)
    js = json.dumps(g, separators=(",", ":"), ensure_ascii=False).encode()
    js += b" " * (-len(js) % 4)
    open(sal, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(binario)) + struct.pack("<I4s", len(js), b"JSON") + js
                          + struct.pack("<I4s", len(binario), b"BIN\0") + bytes(binario))


CUELLO = 0.10      # m desde la articulación del hombro hacia el cuello
BAJO = 1.40
DORSAL = 0.040     # m que se abre cada dorsal con los brazos en alto
BOCA = 0.012
TENSO = 60.0
HUNDE = 0.012      # m que se hunde la cuesta a medio camino
ANCHO = 0.04


def dibuja(formas, t, sale):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.collections import PolyCollection
    fig, ax = plt.subplots(2, len(formas), figsize=(12, 11))
    for j, q in enumerate(formas):
        n = np.cross(q[t[:, 1]] - q[t[:, 0]], q[t[:, 2]] - q[t[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
        for i, s in enumerate((1, -1)):
            z = s * q[t].mean(1)[:, 2]
            ve = s * n[:, 2] > 0
            o = np.argsort(z[ve])
            luz = np.clip(0.25 + 0.6 * (n[ve] @ (np.array([0.35 * s, 0.6, 0.7 * s]))), 0.05, 1)[o]
            ax[i][j].add_collection(PolyCollection((q[t][ve][o][:, :, :2]) * [s, 1], facecolors=np.stack([luz * .5, luz * .6, luz], 1), edgecolors="none"))
            ax[i][j].set_xlim(-0.45, 0.45)
            ax[i][j].set_ylim(q[:, 1].max() - 0.62, q[:, 1].max() + 0.02)
            ax[i][j].set_aspect("equal")
            ax[i][j].axis("off")
    fig.tight_layout(pad=0)
    fig.savefig(sale, dpi=75)


if __name__ == "__main__":
    main(*sys.argv[1:])
