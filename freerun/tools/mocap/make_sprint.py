#!/usr/bin/env python3
"""Añade un ciclo de ESPRINT de captura real (Mixamo "Sprint") a assets/mocap/locomotion.json.

  python3 tools/mocap/make_sprint.py sprint_clip.json [fotograma_apoyo_izquierdo]

sprint_clip.json sale de mixamo_dump(.gd|_blender.py) + mixamo_to_clip.py. El ciclo (16 fotogramas a
30 fps, el último repite el primero) se remuestrea a 48 fotogramas empezando en el apoyo del pie
izquierdo, como los ciclos de andar y correr. La pelvis (que el clip no trae) se toma de la carrera
en la misma fase. El balanceo vertical (bob) es la altura de la cadera menos su media.
"""
import json, math, sys, os

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
LOCO = os.path.join(ROOT, "assets", "mocap", "locomotion.json")
SAMPLES = 48


def slerp(a, b, t):
    d = sum(x * y for x, y in zip(a, b))
    if d < 0:
        b = [-x for x in b]
        d = -d
    if d > 0.9995:
        r = [x + (y - x) * t for x, y in zip(a, b)]
    else:
        th = math.acos(d)
        s = math.sin(th)
        r = [(math.sin((1 - t) * th) * x + math.sin(t * th) * y) / s for x, y in zip(a, b)]
    n = math.sqrt(sum(x * x for x in r))
    return [round(x / n, 5) for x in r]


def main():
    src = json.load(open(sys.argv[1]))
    start = float(sys.argv[2]) if len(sys.argv) > 2 else 5.5   # en fase con la carrera (cadera izquierda)
    fr = src["frames"]
    n = len(fr) - 1                                  # el último repite el primero
    fps = float(src.get("fps", 30))
    dist = fr[n]["fwd"] - fr[0]["fwd"]
    stride = n / fps
    loco = json.load(open(LOCO))
    run = loco["run"]["frames"]
    hm = sum(f["h"] for f in fr[:n]) / n
    out = []
    for s in range(SAMPLES):
        x = (start + s * n / SAMPLES) % n
        i = int(x)
        t = x - i
        a, b = fr[i], fr[(i + 1) % n if i + 1 < n else 0]
        j = {k: slerp(a["j"][k], b["j"][k], t) for k in a["j"]}
        j["pelvis"] = run[int(s * len(run) / SAMPLES)]["j"]["pelvis"]
        out.append({"j": j, "bob": round((a["h"] + (b["h"] - a["h"]) * t) - hm, 4)})
    loco["sprint"] = {"source": "Mixamo (Adobe), Sprint", "speed": round(dist / stride, 3),
                      "stride_time": round(stride, 4), "frames": out}
    json.dump(loco, open(LOCO, "w"))
    print("esprint: %.2f m/s, zancada %.3f s" % (dist / stride, stride))


if __name__ == "__main__":
    main()
