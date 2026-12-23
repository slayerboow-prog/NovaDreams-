"""PROJECT FREERUN · atleta premium, paso final: huesos de reparto del hombro.
Uso: python3 tools/atleta/hombro.py assets/characters/atleta.glb   (sobre el .glb que exporta montar.py)
Con un solo hueso, al subir el brazo la carne y la manga se estrangulan en la articulación. Se añaden dos huesos por hombro
(hombro1 y hombro2, en el mismo punto que upperarm), que en el juego llevan 1/3 y 2/3 del giro, y la zona de paso entre el
tronco y el brazo se reparte entre ellos. No toca geometría, costuras ni texturas."""
import json, struct, sys
import numpy as np
f = sys.argv[1]; b = open(f, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; J = json.loads(b[20:20 + n]); m = struct.unpack("<I", b[20 + n:24 + n])[0]; B = bytearray(b[28 + n:28 + n + m]); M = np.frombuffer(B, np.uint8)
N = J["nodes"]; SK = J["skins"][0]; nom = {x["name"]: i for i, x in enumerate(N)}
if "hombro1_l" in nom: sys.exit("ya tiene los huesos del hombro")
TIPO = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
def vista(i, k):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; assert "byteStride" not in v
    return np.frombuffer(M, TIPO[a["componentType"]], a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
IB = vista(SK["inverseBindMatrices"], 16).copy(); jo = SK["joints"]; de = {N[i]["name"]: k for k, i in enumerate(jo)}; nuevos = {}
for l in "lr":
    u = N[nom["upperarm_" + l]]
    for k in "12":
        x = {c: u[c] for c in ("translation", "rotation", "scale") if c in u}; x["name"] = f"hombro{k}_{l}"; N.append(x); N[nom["clavicle_" + l]]["children"].append(len(N) - 1)
        nuevos[k + l] = len(jo); jo.append(len(N) - 1); IB = np.vstack([IB, IB[de["upperarm_" + l]]])
def cuelga(i): return [N[i]["name"]] + [q for h in N[i].get("children", []) for q in cuelga(h)]      # el brazo entero, hasta los dedos
hechos = 0
for me in J["meshes"]:
    for p in me["primitives"]:
        A = p["attributes"]; ji, wi = vista(A["JOINTS_0"], 4), vista(A["WEIGHTS_0"], 4)
        for l in "lr":
            brazo = [de[q] for q in cuelga(nom["upperarm_" + l]) if q in de]
            es = np.isin(ji, brazo) & (wi > 0); t = (wi * es).sum(1) / np.maximum(wi.sum(1), 1e-9)
            for v in np.nonzero((t > .004) & (t < .996))[0]:
                w = {}
                for q, x, e in zip(ji[v], wi[v], es[v]): w[(int(q), bool(e))] = w.get((int(q), bool(e)), 0) + float(x)
                s = t[v] * 3; tramo = min(int(s), 2); r = s - tramo; ba, br = 1 - t[v], t[v]; o = {}
                def pon(cual, peso):
                    if cual == 0: [o.__setitem__(q, o.get(q, 0) + x / ba * peso) for (q, e), x in w.items() if not e]
                    elif cual == 3: [o.__setitem__(q, o.get(q, 0) + x / br * peso) for (q, e), x in w.items() if e]
                    else: o[nuevos[f"{cual}{l}"]] = peso
                pon(tramo, 1 - r); pon(tramo + 1, r); z = sorted(o.items(), key=lambda q: -q[1])[:4]; tt = sum(x for _, x in z)
                ji[v] = [q for q, _ in z] + [0] * (4 - len(z)); wi[v] = [x / tt for _, x in z] + [0] * (4 - len(z)); hechos += 1
B = bytearray(bytes(B)); B += b"\0" * (-len(B) % 4)
J["bufferViews"].append({"buffer": 0, "byteOffset": len(B), "byteLength": IB.size * 4}); B += IB.astype(np.float32).tobytes()
J["accessors"].append({"bufferView": len(J["bufferViews"]) - 1, "componentType": 5126, "count": len(IB), "type": "MAT4"}); SK["inverseBindMatrices"] = len(J["accessors"]) - 1; J["buffers"][0]["byteLength"] = len(B)
t = json.dumps(J, separators=(",", ":"), ensure_ascii=False).encode(); t += b" " * (-len(t) % 4)
open(f, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(B)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(B), 0x004E4942) + B)
print("HOMBRO", hechos, "vértices repartidos,", len(jo), "huesos")
