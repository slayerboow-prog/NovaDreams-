#!/usr/bin/env python3
"""Convierte animaciones de un .glb (p. ej. la Universal Animation Library de Quaternius, CC0)
en clips para el BodyRig del juego, con el mismo formato que cmu_to_clip.py.

Calcula con cinemática directa la posición de cada articulación en cada fotograma (muestreo a
30 fps de los canales de traslación/rotación/escala) y de ahí las rotaciones locales del BodyRig
con la misma función que las capturas del CMU (las posiciones bastan: el convenio de ejes del
archivo de origen no importa).

Uso: gltf_to_clip.py archivo.glb Animacion salida.json [--fps 30] [--list]
"""
import json, math, struct, sys
import numpy as np
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from cmu_to_clip import basis_from, nrm, quat, limb, rx

# Nombres de huesos de cada esqueleto -> puntos que usa el conversor
MAPS = {
    "ue": {"root": "pelvis", "lhip": "thigh_l", "rhip": "thigh_r", "lknee": "calf_l", "rknee": "calf_r",
           "lank": "foot_l", "rank": "foot_r", "chest": "neck_01", "head": "Head", "lsh": "upperarm_l",
           "rsh": "upperarm_r", "lel": "lowerarm_l", "rel": "lowerarm_r", "lwr": "hand_l", "rwr": "hand_r"},
    "rigify": {"root": "DEF-hips", "lhip": "DEF-thigh.L", "rhip": "DEF-thigh.R", "lknee": "DEF-shin.L",
               "rknee": "DEF-shin.R", "lank": "DEF-foot.L", "rank": "DEF-foot.R", "chest": "DEF-neck",
               "head": "DEF-head", "lsh": "DEF-upper_arm.L", "rsh": "DEF-upper_arm.R", "lel": "DEF-forearm.L",
               "rel": "DEF-forearm.R", "lwr": "DEF-hand.L", "rwr": "DEF-hand.R"},
}

def load_glb(path):
    b = open(path, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", b[off:off + 4])[0]
    binary = b[off + 8:off + 8 + bl]
    return j, binary

COMP = {5126: ("f", 4), 5123: ("H", 2), 5125: ("I", 4), 5121: ("B", 1)}
NCOMP = {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}

def accessor(j, binary, i):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    fmt, size = COMP[a["componentType"]]
    n = NCOMP[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", size * n)
    out = np.zeros((a["count"], n))
    for k in range(a["count"]):
        o = start + k * stride
        out[k] = struct.unpack("<" + fmt * n, binary[o:o + size * n])
    return out

def qmat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])

def slerp(a, b, t):
    d = float(np.dot(a, b))
    if d < 0:
        b = -b; d = -d
    if d > 0.9995:
        r = a + (b - a) * t
        return r / np.linalg.norm(r)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)

def sample(times, vals, t, rot):
    if t <= times[0]:
        return vals[0]
    if t >= times[-1]:
        return vals[-1]
    k = int(np.searchsorted(times, t)) - 1
    f = (t - times[k]) / (times[k + 1] - times[k])
    return slerp(vals[k], vals[k + 1], f) if rot else vals[k] + (vals[k + 1] - vals[k]) * f

def convert(path, anim_name, fps=30):
    j, binary = load_glb(path)
    names = [n.get("name", "") for n in j["nodes"]]
    mp = MAPS["ue"] if "pelvis" in names else MAPS["rigify"]
    parent = {}
    for i, n in enumerate(j["nodes"]):
        for c in n.get("children", []):
            parent[c] = i
    rest = []
    for n in j["nodes"]:
        rest.append({"t": np.array(n.get("translation", [0, 0, 0]), float), "r": np.array(n.get("rotation", [0, 0, 0, 1]), float),
                     "s": np.array(n.get("scale", [1, 1, 1]), float)})
    anim = next(a for a in j["animations"] if a["name"] == anim_name)
    chans = {}
    dur = 0.0
    for ch in anim["channels"]:
        s = anim["samplers"][ch["sampler"]]
        tm = accessor(j, binary, s["input"])[:, 0]
        vv = accessor(j, binary, s["output"])
        chans[(ch["target"]["node"], ch["target"]["path"])] = (tm, vv)
        dur = max(dur, float(tm[-1]))
    idx = {k: names.index(v) for k, v in mp.items()}
    pts = []
    nfr = int(dur * fps) + 1
    for f in range(nfr):
        t = f / fps
        local = {}
        for i in range(len(j["nodes"])):
            tr = rest[i]["t"]; ro = rest[i]["r"]; sc = rest[i]["s"]
            if (i, "translation") in chans:
                tr = sample(*chans[(i, "translation")], t, False)
            if (i, "rotation") in chans:
                ro = sample(*chans[(i, "rotation")], t, True)
            if (i, "scale") in chans:
                sc = sample(*chans[(i, "scale")], t, False)
            M = np.eye(4)
            M[:3, :3] = qmat(ro) * sc
            M[:3, 3] = tr
            local[i] = M
        world = {}
        def W(i):
            if i in world:
                return world[i]
            m = local[i] if i not in parent else W(parent[i]) @ local[i]
            world[i] = m
            return m
        P3 = {k: W(i)[:3, 3].copy() for k, i in idx.items()}
        pts.append(P3)
    return clip_from_points(pts)

def clip_from_points(pts):
    """Fotogramas del BodyRig a partir de las posiciones de las articulaciones (dicts con root,
    lhip, rhip, lknee, rknee, lank, rank, chest, head, lsh, rsh, lel, rel, lwr, rwr)."""
    out = []
    prevP = None
    cum = 0.0
    for P3 in pts:
        root, chest, head = P3["root"], P3["chest"], P3["head"]
        left = nrm(P3["lhip"] - P3["rhip"])
        P = basis_from(chest - root, np.cross(-left, nrm(chest - root)))
        if np.dot(P[:, 0], -left) < 0:
            P[:, 0] *= -1; P[:, 2] *= -1
        sright = nrm(P3["rsh"] - P3["lsh"])
        Sy = nrm(chest - root)
        Sb = basis_from(Sy, np.cross(sright, Sy))
        if np.dot(Sb[:, 0], sright) < 0:
            Sb[:, 0] *= -1; Sb[:, 2] *= -1
        Nb = basis_from(head - chest, Sb[:, 2])
        jj = {"spine": quat(P.T @ Sb), "neck": quat(Sb.T @ Nb)}
        for sd in ("l", "r"):
            sb, ea = limb(Sb, P3[sd + "sh"], P3[sd + "el"], P3[sd + "wr"], -1.0)
            jj["shoulder_" + sd] = quat(sb)
            jj["elbow_" + sd] = quat(rx(ea))
            hb, ka = limb(P, P3[sd + "hip"], P3[sd + "knee"], P3[sd + "ank"], 1.0)
            jj["hip_" + sd] = quat(hb)
            jj["knee_" + sd] = quat(rx(-ka))
        if prevP is not None:
            dR = prevP.T @ P
            cum += math.atan2(dR[2, 1], dR[1, 1])
        prevP = P
        feet = min(P3["lank"][1], P3["rank"][1])
        # avance horizontal de la pelvis (para clips con desplazamiento: escalada, voltereta)
        out.append({"pitch": round(cum, 4), "h": round(float(root[1]), 4), "feet": round(float(feet), 4),
                    "fwd": round(float(root[2]), 4), "side": round(float(root[0]), 4), "j": jj})
    return out

if __name__ == "__main__":
    a = sys.argv[1:]
    if "--list" in a:
        j, _ = load_glb(a[0])
        print([x["name"] for x in j["animations"]])
        sys.exit()
    fps = int(a[a.index("--fps") + 1]) if "--fps" in a else 30
    clip = convert(a[0], a[1], fps)
    json.dump({"source": "Quaternius Universal Animation Library (CC0), " + a[1], "fps": fps, "frames": clip}, open(a[2], "w"))
    print(len(clip), "fotogramas", "h0=%.3f" % clip[0]["h"], "fwd: %.2f -> %.2f" % (clip[0]["fwd"], clip[-1]["fwd"]))
