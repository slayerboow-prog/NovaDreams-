## Cambia sólo el pelo de atleta.glb (el resto del modelo queda igual):  blender -b --python pelo_glb.py -- assets/characters/atleta.glb [salida.glb]
import sys, os, math, random, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
AQUI = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, AQUI); from glb import Glb
a = sys.argv[sys.argv.index("--") + 1:]; g = Glb(a[0]); exec(open(os.path.join(AQUI, "pelo.py")).read())
p = max(g.malla("piel")["primitives"], key=lambda q: g.j["accessors"][q["attributes"]["POSITION"]]["count"]); P = g.lee(p["attributes"]["POSITION"]); I = g.lee(p["indices"]).reshape(-1, 3); I = I[(P[I][:, :, 1] > 1.55).all(1)]
PIEL = BVHTree.FromPolygons([Vector((x, -z, y)) for x, y, z in P.tolist()], I.tolist())
V, F, UV, K, N = pelo_datos(PIEL); gl = lambda L: np.array([(v.x, v.z, -v.y) for v in L], np.float32)
V, N, UV, K = gl(V), gl(N), np.array(UV, np.float32), np.array(K, np.float32); UV[:, 1] = 1 - UV[:, 1]; T = np.array([t for f in F for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))], np.uint32)
# tangente: a lo ancho del mechón; la binormal queda a lo largo de la hebra
e1, e2 = V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]; d1, d2 = UV[T[:, 1]] - UV[T[:, 0]], UV[T[:, 2]] - UV[T[:, 0]]; dt = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; r = np.where(abs(dt) > 1e-12, 1 / np.where(dt == 0, 1, dt), 0)[:, None]
tu, tv = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * r, (e2 * d1[:, :1] - e1 * d2[:, :1]) * r; A, B = np.zeros_like(V), np.zeros_like(V)
for c in range(3): np.add.at(A, T[:, c], tu); np.add.at(B, T[:, c], tv)
A -= N * (A * N).sum(1, keepdims=True); L = np.linalg.norm(A, axis=1, keepdims=True); A = np.where(L > 1e-9, A / np.maximum(L, 1e-9), np.cross(N, [0, 1, .01])); A /= np.linalg.norm(A, axis=1, keepdims=True); w = np.where((np.cross(N, A) * B).sum(1) < 0, -1., 1.)
sk = next(n for n in g.j["nodes"] if "skin" in n and g.j["meshes"][n["mesh"]]["name"] == "pelo")["skin"]; cab = [g.j["nodes"][i]["name"] for i in g.j["skins"][sk]["joints"]].index("Head"); J = np.zeros((len(V), 4), np.uint8); J[:, 0] = cab; W = np.zeros((len(V), 4), np.float32); W[:, 0] = 1
q = g.malla("pelo")["primitives"]; del q[1:]; f4 = lambda x: np.asarray(x, np.float32)
q[0]["attributes"] = dict(POSITION=g.mete(f4(V), "VEC3", True), NORMAL=g.mete(f4(N), "VEC3"), TEXCOORD_0=g.mete(UV, "VEC2"), TANGENT=g.mete(f4(np.c_[A, w]), "VEC4"), COLOR_0=g.mete((np.clip(K, 0, 1) * 255 + .5).astype(np.uint8), "VEC4", norm=True), JOINTS_0=g.mete(J, "VEC4"), WEIGHTS_0=g.mete(W, "VEC4"))
q[0]["indices"] = g.mete(T.reshape(-1, 1), "SCALAR"); g.guarda(a[-1]); print("PELO vértices", len(V), "triángulos", len(T))
