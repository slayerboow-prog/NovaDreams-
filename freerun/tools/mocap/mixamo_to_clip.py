#!/usr/bin/env python3
"""Convierte una animación de Mixamo (FBX) en un clip para el BodyRig.

Paso 1 (Godot): godot --headless --script tools/mocap/mixamo_dump.gd -- res://ruta/anim.fbx pos.json
  vuelca las posiciones de los huesos a 30 fps.
Paso 2: mixamo_to_clip.py pos.json salida.json  → mismo formato que cmu_to_clip / gltf_to_clip.
"""
import json, sys
import numpy as np
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from gltf_to_clip import clip_from_points

M = {"root": "Hips", "lhip": "LeftUpLeg", "rhip": "RightUpLeg", "lknee": "LeftLeg", "rknee": "RightLeg",
     "lank": "LeftFoot", "rank": "RightFoot", "chest": "Neck", "head": "Head", "lsh": "LeftArm", "rsh": "RightArm",
     "lel": "LeftForeArm", "rel": "RightForeArm", "lwr": "LeftHand", "rwr": "RightHand"}

def convert(pos_path):
    d = json.load(open(pos_path))
    pref = next((b[:-4] for b in d["bones"] if b.endswith("Hips")), "mixamorig_")
    pts = []
    for fr in d["frames"]:
        pts.append({k: np.array(fr[pref + v], float) for k, v in M.items()})
    return clip_from_points(pts), d

if __name__ == "__main__":
    clip, d = convert(sys.argv[1])
    json.dump({"source": "Mixamo (Adobe), " + sys.argv[1].split("/")[-1], "fps": int(d["fps"]), "frames": clip,
               "takeoff": 0, "land": len(clip) - 1}, open(sys.argv[2], "w"))
    print(len(clip), "fotogramas; giro total %.2f rad; cadera %.2f→%.2f m" % (clip[-1]["pitch"], clip[0]["h"], max(f["h"] for f in clip)))
