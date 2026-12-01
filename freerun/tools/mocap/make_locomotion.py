#!/usr/bin/env python3
"""Ciclos de locomoción (andar y correr) a partir de capturas reales del CMU Graphics Lab Motion
Capture Database (http://mocap.cs.cmu.edu, uso libre también comercial).

De cada toma se recorta una zancada completa (apoyo del pie izquierdo → siguiente apoyo del pie
izquierdo), se remuestrea a N fotogramas y se cierra el bucle (la pequeña diferencia entre el
primer y el último fotograma se reparte a lo largo del ciclo, sin saltos al repetirse). Además de
las articulaciones del BodyRig (cmu_to_clip.py) se guarda la orientación de la pelvis respecto a la
dirección de carrera (giro de cadera, balanceo e inclinación) y el sube-baja del cuerpo en metros.

Uso: make_locomotion.py carpeta_cmu salida.json
"""
import json, math, sys
import numpy as np
import cmu_to_clip as C

UNIT = 0.0254 / 0.45                     # unidades CMU (pulgadas / 0,45) -> metros
SAMPLES = 48

# toma, sujeto, apoyos izquierdos (inicio y fin de la zancada) — revisados a mano en las capturas
CLIPS = {
    "walk": ("35", "35_01", 20, 153),
    "run": ("09", "09_01", 2, 87),
}

def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([aw*bx + ax*bw + ay*bz - az*by, aw*by - ax*bz + ay*bw + az*bx,
                     aw*bz + ax*by - ay*bx + az*bw, aw*bw - ax*bx - ay*by - az*bz])

def qinv(a):
    return np.array([-a[0], -a[1], -a[2], a[3]])

def qslerp(a, b, t):
    a = np.array(a, float); b = np.array(b, float)
    d = float(np.dot(a, b))
    if d < 0:
        b = -b; d = -d
    if d > 0.9995:
        r = a + t * (b - a)
        return r / np.linalg.norm(r)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)

def pelvis_basis(E):
    root = E["root"]
    left = C.nrm(E["lhipjoint"] - E["rhipjoint"])
    up = C.nrm(E["thorax"] - root)
    P = C.basis_from(up, np.cross(-left, up))
    if np.dot(P[:, 0], -left) < 0:
        P[:, 0] *= -1; P[:, 2] *= -1
    return P

def build(folder, subj, take, a, b):
    bones, hier, ro = C.parse_asf(folder + subj + ".asf")
    frs = C.parse_amc(folder + take + ".amc")
    conv = C.convert(folder + subj + ".asf", folder + take + ".amc")
    roots = []
    pel = []
    for fr in frs:
        S, E, M = C.fk(bones, hier, ro, fr)
        roots.append(E["root"].copy())
        pel.append(pelvis_basis(E))
    roots = np.array(roots)
    # Dirección de carrera media en la zancada (horizontal)
    fwd = roots[b] - roots[a]
    fwd[1] = 0
    fwd = C.nrm(fwd)
    Y = np.array([0.0, 1.0, 0.0])
    Z = -fwd
    X = np.cross(Y, Z)
    H = np.column_stack([X, Y, Z])
    speed = float(np.linalg.norm((roots[b] - roots[a])[[0, 2]]) * UNIT / ((b - a) / 120.0))
    hs = np.array([roots[i][1] for i in range(a, b + 1)]) * UNIT
    hmean = float(hs.mean())
    joints = list(conv[0]["j"].keys())
    raw = []
    for i in range(a, b + 1):
        q = {k: np.array(conv[i]["j"][k], float) for k in joints}
        q["pelvis"] = np.array(C.quat(H.T @ pel[i]), float)
        raw.append((q, roots[i][1] * UNIT - hmean))
    names = joints + ["pelvis"]
    n = len(raw) - 1
    out = []
    for s in range(SAMPLES):
        f = s / SAMPLES * n
        i = int(math.floor(f)); w = f - i
        j = min(i + 1, n)
        fr = {}
        for k in names:
            qa, qb = raw[i][0][k], raw[j][0][k]
            q = qslerp(qa, qb, w)
            # cierre del bucle: reparte la diferencia último→primero a lo largo del ciclo
            d = qmul(qinv(raw[n][0][k]), raw[0][0][k])
            if d[3] < 0:
                d = -d
            corr = qslerp(np.array([0, 0, 0, 1.0]), d, s / SAMPLES)
            q = qmul(q, corr)
            fr[k] = [round(float(v), 5) for v in q]
        bob = (1 - w) * raw[i][1] + w * raw[j][1]
        bob -= (raw[n][1] - raw[0][1]) * (s / SAMPLES)
        out.append({"j": fr, "bob": round(float(bob), 4)})
    stride = (b - a) / 120.0
    return {"source": "CMU Graphics Lab Motion Capture Database, toma " + take, "speed": round(speed, 3),
            "stride_time": round(stride, 4), "frames": out}

if __name__ == "__main__":
    folder, dst = sys.argv[1], sys.argv[2]
    if not folder.endswith("/"):
        folder += "/"
    data = {}
    for name, (subj, take, a, b) in CLIPS.items():
        data[name] = build(folder, subj, take, a, b)
        print(name, take, "velocidad %.2f m/s, zancada %.2f s" % (data[name]["speed"], data[name]["stride_time"]))
    json.dump(data, open(dst, "w"))
