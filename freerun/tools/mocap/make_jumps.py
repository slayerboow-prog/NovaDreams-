#!/usr/bin/env python3
"""Saltos de captura real (CMU Graphics Lab Motion Capture Database, http://mocap.cs.cmu.edu, uso
libre también comercial) para el BodyRig: se recorta cada toma desde poco antes del despegue hasta
poco después del aterrizaje y se marcan los fotogramas de despegue y aterrizaje (pies en el aire).
En el juego la forma del cuerpo sigue el progreso REAL del vuelo (tiempo en el aire / tiempo
total), así encaja con cualquier altura y distancia.

Uso: make_jumps.py carpeta_cmu salida.json
"""
import json, sys
import numpy as np
import cmu_to_clip as C

UNIT = 0.0254 / 0.45
# nombre -> (sujeto, toma, fotogramas antes del despegue, fotogramas tras el aterrizaje)
CLIPS = {
    "run_jump": ("127", "127_25", 24, 30),     # carrera, salto por encima y recepción
    "back_tuck": ("88", "88_05", 36, 40),      # mortal atrás agrupado (tras la rueda): variación del backflip
    "webster": ("85", "85_06", 36, 40),        # «KickFlip»: mortal adelante con patada y piernas abiertas
}
# (90_08 «side flip» se probó y no vale: el actor gira sobre sí mismo a la vez que voltea)
AXIS = {}

def build(folder, subj, take, pre, post, axis="pitch"):
    bones, hier, ro = C.parse_asf(folder + subj + ".asf")
    frs = C.parse_amc(folder + take + ".amc")
    conv = C.convert(folder + subj + ".asf", folder + take + ".amc", axis=axis)
    if conv and conv[-1]["pitch"] < 0:
        for f in conv:
            f["pitch"] = -f["pitch"]
    feet = []
    hip = []
    for fr in frs:
        S, E, M = C.fk(bones, hier, ro, fr)
        feet.append(min(E["ltibia"][1], E["rtibia"][1]) * UNIT)
        hip.append(E["root"][1] * UNIT)
    feet = np.array(feet)
    g = np.percentile(feet, 10)
    air = np.where(feet > g + 0.12)[0]
    # vuelo principal: el tramo continuo más largo con los pies en el aire
    runs = np.split(air, np.where(np.diff(air) > 2)[0] + 1)
    fl = max(runs, key=len)
    take_i, land_i = int(fl[0]), int(fl[-1])
    a = max(0, take_i - pre)
    b = min(len(conv), land_i + post)
    stand = float(np.median(np.array(hip)[:max(take_i - 10, 1)]))
    out = []
    for i in range(a, b):
        f = dict(conv[i])
        f["drop"] = round(max(0.0, stand - hip[i]), 3)
        out.append(f)
    return {"source": "CMU Graphics Lab Motion Capture Database, " + take, "fps": 120,
            "takeoff": take_i - a, "land": land_i - a, "frames": out}

if __name__ == "__main__":
    folder, dst = sys.argv[1], sys.argv[2]
    name = sys.argv[3] if len(sys.argv) > 3 else "run_jump"
    s, t, pre, post = CLIPS[name]
    clip = build(folder, s, t, pre, post, AXIS.get(name, "pitch"))
    json.dump(clip, open(dst, "w"), separators=(",", ":"))
    print(name, len(clip["frames"]), "fotogramas; despegue", clip["takeoff"], "aterrizaje", clip["land"])
