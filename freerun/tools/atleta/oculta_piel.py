"""PROJECT FREERUN · atleta premium, después de hombro.py: quita la piel del tronco alto que la camiseta tapa siempre.
Uso: python3 tools/atleta/oculta_piel.py assets/characters/atleta.glb
Con los brazos en alto esa piel asomaba en puntos junto al cuello. Solo quita triángulos por debajo o por fuera del canalé;
los vértices se quedan, y también la piel de los brazos y la barriga, que sí pueden verse."""
import json, struct, sys
import numpy as np
f = sys.argv[1]; b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); B = bytearray(b[28 + n:]); M = np.frombuffer(B, np.uint8)
T = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}
def vista(i, k):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]
    return np.frombuffer(M, T[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
pr = {(m["name"], J["materials"][p["material"]]["name"]): p for m in J["meshes"] for p in m["primitives"]}
P = vista(pr["piel", "fr_piel"]["attributes"]["POSITION"], 3); C = vista(pr["camiseta", "fr_canale"]["attributes"]["POSITION"], 3)
ang = lambda q: np.arctan2(q[:, 0], q[:, 2] - .015)
ac = ang(C); bajo = np.array([C[np.abs(np.angle(np.exp(1j * (ac - a)))) < .15][:, 1].min() for a in ang(P)])      # borde inferior del canalé en esa dirección
rad = lambda q: np.hypot(q[:, 0], q[:, 2] - .015)
rc = rad(C); fuera = np.array([rc[np.abs(np.angle(np.exp(1j * (ac - a)))) < .15].max() for a in ang(P)])          # y borde exterior (trapecio, a la altura del cuello)
tapado = (np.abs(P[:, 0]) < .19) & (P[:, 1] > 1.32) & ((P[:, 1] < bajo - .015) | (rad(P) > fuera + .004) & (P[:, 1] < np.where((np.abs(P[:, 0]) > .07) | (P[:, 2] < 0), 1.72, 1.6)))
i = pr["piel", "fr_piel"]["indices"]; I = vista(i, 1).reshape(-1, 3); q = I[~tapado[I].any(1)].copy(); print("PIEL", len(I), "->", len(q), "triángulos")
I.ravel()[:q.size] = q.ravel(); J["accessors"][i]["count"] = int(q.size)
t = json.dumps(J, separators=(",", ":"), ensure_ascii=False).encode(); t += b" " * (-len(t) % 4)
open(f, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(B)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(B), 0x004E4942) + B)
