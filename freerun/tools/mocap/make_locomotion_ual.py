#!/usr/bin/env python3
"""Ciclos de locomoción (andar, correr y esprintar) de la Universal Animation Library de Quaternius
(CC0, assets/mocap/ual/UAL1_Standard.glb): Walk_Loop, Jog_Fwd_Loop y Sprint_Loop.

Mismo formato que make_locomotion.py (CMU): 48 fotogramas por zancada empezando en el apoyo del pie
izquierdo, rotaciones de las articulaciones del BodyRig, orientación de la pelvis respecto a la
dirección de carrera y sube-baja del cuerpo en metros. Los ciclos de la librería ya cierran el
bucle; la velocidad de cada uno sale de su versión con desplazamiento (UAL1_Standard_RM.glb), que
no se guarda en el proyecto: se mide aquí y se anota en el json.

Uso: make_locomotion_ual.py UAL1_Standard.glb UAL1_Standard_RM.glb salida.json
"""
import json, math, sys
import numpy as np
sys.path.insert(0, __file__.rsplit("/", 1)[0])
import gltf_to_clip as G
from cmu_to_clip import basis_from, nrm, quat
from make_locomotion import qslerp

SAMPLES = 48
FPS = 60
CLIPS = {"walk": "Walk_Loop", "run": "Jog_Fwd_Loop", "sprint": "Sprint_Loop"}
## Inclinación del tronco hacia delante (grados) que se deja en cada ciclo: la librería va muy
## echada adelante (~26° al trotar, ~40° al esprintar, estilo exagerado); un corredor real va a
## ~7° andando, ~15° trotando y ~20° esprintando. Se endereza la pelvis y se compensan las caderas
## (las piernas quedan igual respecto al suelo).
LEAN = {"walk": 7.0, "run": 15.0, "sprint": 20.0}

def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([aw*bx + ax*bw + ay*bz - az*by, aw*by - ax*bz + ay*bw + az*bx,
                     aw*bz + ax*by - ay*bx + az*bw, aw*bw - ax*bx - ay*by - az*bz])

def qinv(a):
    return np.array([-a[0], -a[1], -a[2], a[3]])

def qaxis(axis, ang):
    s = math.sin(ang / 2)
    return np.array([axis[0] * s, axis[1] * s, axis[2] * s, math.cos(ang / 2)])

def lean_of(q):
    """inclinación adelante (grados) del eje arriba de la pelvis (delante = -z)"""
    x, y, z, w = q
    up = np.array([2*(x*y - w*z), 1 - 2*(x*x + z*z), 2*(y*z + w*x)])
    return math.degrees(math.atan2(-up[2], up[1]))

def sample_points(path, anim):
    """fotogramas del BodyRig y posiciones de las articulaciones de cada fotograma"""
    got = []
    orig = G.clip_from_points
    def grab(pts):
        got.append(pts)
        return orig(pts)
    G.clip_from_points = grab
    try:
        clip = G.convert(path, anim, FPS)
    finally:
        G.clip_from_points = orig
    return clip, got[0]

def pelvis_basis(P3):
    root, chest = P3["root"], P3["chest"]
    left = nrm(P3["lhip"] - P3["rhip"])
    up = nrm(chest - root)
    P = basis_from(up, np.cross(-left, up))
    if np.dot(P[:, 0], -left) < 0:
        P[:, 0] *= -1; P[:, 2] *= -1
    return P

anim_key = {v: k for k, v in CLIPS.items()}

def build(path, path_rm, anim):
    clip, pts = sample_points(path, anim)
    clip_rm, pts_rm = sample_points(path_rm, anim)
    n = len(clip) - 1                       # el último fotograma repite el primero (bucle)
    dur = n / FPS
    d = pts_rm[n]["root"] - pts_rm[0]["root"]
    d[1] = 0.0
    speed = float(np.linalg.norm(d)) / dur
    fwd = nrm(d)
    Y = np.array([0.0, 1.0, 0.0]); Z = -fwd; X = np.cross(Y, Z)
    H = np.column_stack([X, Y, Z])
    # inicio de la zancada: el pie izquierdo más adelantado respecto al derecho (apoyo de talón)
    lead = [float(np.dot(p["lank"] - p["rank"], fwd)) for p in pts[:n]]
    a = int(np.argmax(lead))
    hs = np.array([p["root"][1] for p in pts[:n]])
    hmean = float(hs.mean())
    names = list(clip[0]["j"].keys()) + ["pelvis"]
    raw = []
    for i in range(n):
        k = (a + i) % n
        q = {nm: np.array(clip[k]["j"][nm], float) for nm in clip[k]["j"]}
        q["pelvis"] = np.array(quat(H.T @ pelvis_basis(pts[k])), float)
        raw.append((q, float(pts[k]["root"][1]) - hmean))
    # enderezar: giro C alrededor del eje lateral (x) del marco de carrera
    mean_lean = float(np.mean([lean_of(r[0]["pelvis"]) for r in raw]))
    target = LEAN.get(anim_key[anim], mean_lean)
    C = qaxis([1.0, 0.0, 0.0], math.radians(mean_lean - target))
    if abs(lean_of(qmul(C, raw[0][0]["pelvis"])) - target) > abs(lean_of(qmul(qinv(C), raw[0][0]["pelvis"])) - target):
        C = qinv(C)
    for q, _ in raw:
        p0 = q["pelvis"]
        p1 = qmul(C, p0)
        corr = qmul(qinv(p1), p0)                 # cadera' = pelvis'^-1 · pelvis · cadera
        for sd in ("hip_l", "hip_r"):
            q[sd] = qmul(corr, q[sd])
        q["pelvis"] = p1
    out = []
    for s in range(SAMPLES):
        f = s / SAMPLES * n
        i = int(math.floor(f)); w = f - i
        j = (i + 1) % n
        fr = {nm: [round(float(v), 5) for v in qslerp(raw[i][0][nm], raw[j][0][nm], w)] for nm in names}
        bob = (1 - w) * raw[i][1] + w * raw[j][1]
        out.append({"j": fr, "bob": round(float(bob), 4)})
    return {"source": "Quaternius Universal Animation Library (CC0), " + anim, "speed": round(speed, 3),
            "stride_time": round(dur, 4), "frames": out}

if __name__ == "__main__":
    src, src_rm, dst = sys.argv[1:4]
    data = {}
    for name, anim in CLIPS.items():
        data[name] = build(src, src_rm, anim)
        print(name, anim, "velocidad %.2f m/s, zancada %.2f s" % (data[name]["speed"], data[name]["stride_time"]))
    data["style"] = "ual"            # el juego suaviza el sube-baja (UAL_BOB en body_rig.gd)
    json.dump(data, open(dst, "w"))
