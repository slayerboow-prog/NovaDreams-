#!/usr/bin/env python3
"""Rueda lateral de captura real (CMU Graphics Lab Motion Capture Database, http://mocap.cs.cmu.edu,
sujeto 90, toma 02; uso libre también comercial) para la habilidad «cartwheel».

Cada fotograma guarda en "pitch" el ángulo REAL del cuerpo en el plano de la rueda (vector cadera ->
pecho respecto a la vertical, 0 = de pie, 2π = de pie otra vez). En el juego se busca el fotograma
con el mismo ángulo que lleva la rueda, así brazos y piernas van sincronizados con el giro.

Uso: make_cartwheel.py carpeta_cmu salida.json
"""
import json, sys
import numpy as np
import cmu_to_clip as C

SUBJ, TAKE, A, B, STEP = "90", "90_02", 296, 572, 2
UNIT = 0.0254 / 0.45

folder, dst = sys.argv[1], sys.argv[2]
bones, hier, ro = C.parse_asf(folder + SUBJ + ".asf")
frs = C.parse_amc(folder + TAKE + ".amc")
E0 = [C.fk(bones, hier, ro, fr)[1] for fr in frs[A:B]]
root = np.array([e["root"] for e in E0])
trav = root[-1] - root[0]; trav[1] = 0; trav /= np.linalg.norm(trav)
ang = np.unwrap([np.arctan2(np.dot(e["thorax"] - e["root"], trav), (e["thorax"] - e["root"])[1]) for e in E0])
ang -= ang[0]
ang *= 6.2832 / ang[-1]                     # de pie a de pie exactamente una vuelta
hip = root[:, 1] * UNIT
stand = float(np.median(hip[:10]))
conv = C.convert(folder + SUBJ + ".asf", folder + TAKE + ".amc", A, B)
out = []
for i in range(0, len(conv), STEP):
    f = {"j": conv[i]["j"], "pitch": round(float(ang[i]), 4), "drop": round(max(0.0, stand - hip[i]), 3)}
    out.append(f)
air = [k for k, f in enumerate(out) if 1.2 < f["pitch"] < 5.1]
clip = {"source": "CMU Graphics Lab Motion Capture Database, " + TAKE, "fps": 120 // STEP,
        "takeoff": air[0], "land": air[-1], "frames": out}
json.dump(clip, open(dst, "w"), separators=(",", ":"))
print(len(out), "fotogramas; ángulo", [f["pitch"] for f in out[::10]])
