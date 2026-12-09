#!/usr/bin/env python3
"""Une Slide_Start + Slide_Loop + Slide_Exit (Quaternius Universal Animation Library 2, CC0) en un
solo clip para el slide del juego: assets/mocap/ual_slide.json.

Cada parte se convierte antes con gltf_to_clip.py. El giro de la pelvis (`pitch`) de cada parte es
acumulado desde su primer fotograma, así que aquí se encadena para que sea continuo. `drop` es lo
que baja la cadera respecto a de pie, a la escala del atleta (como en cmu_to_clip.py).
`takeoff` marca el primer fotograma del bucle y `land` el primero de la salida.

Uso: make_slide.py start.json loop.json exit.json salida.json
"""
import json, sys

COM = 0.95

def main(a):
    parts = [json.load(open(p))["frames"] for p in a[:3]]
    hs = parts[0][0]["h"]                       # cadera de pie (primer fotograma del inicio)
    out = []
    base = 0.0
    marks = []
    for k, fr in enumerate(parts):
        if k == 1:
            fr = fr[:-1]                        # el bucle cierra en su primer fotograma
        marks.append(len(out))
        p0 = fr[0]["pitch"]
        for f in fr:
            out.append({"pitch": round(base + f["pitch"] - p0, 4),
                        "drop": round(max(0.0, (hs - f["h"]) / hs * COM), 3), "j": f["j"]})
        base = out[-1]["pitch"]
    json.dump({"source": "Quaternius Universal Animation Library 2 (CC0): Slide_Start, Slide_Loop, Slide_Exit",
               "fps": 30, "takeoff": marks[1], "land": marks[2], "frames": out}, open(a[3], "w"))
    print(len(out), "fotogramas; bucle", marks[1], "salida", marks[2],
          "giro máx %.0f°" % (max(f["pitch"] for f in out) * 57.3), "bajada máx %.2f" % max(f["drop"] for f in out))

if __name__ == "__main__":
    main(sys.argv[1:])
