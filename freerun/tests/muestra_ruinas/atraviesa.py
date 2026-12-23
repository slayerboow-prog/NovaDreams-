"""Cuánto asoman el pantalón y la piel a través de la camiseta en cada instante.
   blender -b --python atraviesa.py -- <carpeta de --solo=medir> <movimientos,…>
Un punto que en reposo va tapado atraviesa si hacia fuera (su normal) no tiene tela y hacia dentro sí, a menos de 7 cm."""
import sys, glob, os, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D, MOV = sys.argv[-2:]
def V(p): return np.fromfile(p, "<f4").reshape(-1, 3)
I = {n: np.fromfile(f"{D}/{n}.idx", "<u4").reshape(-1, 3) for n in ("camiseta", "pantalon", "piel")}
def normales(v, f):
    n = np.zeros_like(v); t = v[f]; q = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    for k in range(3): np.add.at(n, f[:, k], q)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
FI = {n: I[n].tolist() for n in I}; c0 = V(D + "/reposo_camiseta.bin"); A0 = BVHTree.FromPolygons(c0.tolist(), FI["camiseta"]); CUB = {}; SG = {}
def toca(t, p, d, l): return t.ray_cast(p, d, l)
for o in ("pantalon", "piel"):
    v = V(f"{D}/reposo_{o}.bin"); n = normales(v, I[o]); SG[o] = 1 if np.median((n * (v - v.mean(0))).sum(1)) > 0 else -1; n *= SG[o]
    CUB[o] = [i for i in range(0, len(v), 2) if v[i][1] > .8 and toca(A0, Vector(v[i]), Vector(n[i]), .09)[0] and toca(A0, Vector(v[i]), Vector(n[i]), .09)[3] > .002]
for m in MOV.split(","):
    R = []; Z = {"cadera": 0, "tronco": 0, "manga": 0}
    for f in sorted(glob.glob(f"{D}/{m}_*_camiseta.bin")):
        A = BVHTree.FromPolygons(V(f).tolist(), FI["camiseta"]); r = [int(os.path.basename(f).split("_")[1])]
        for o in ("pantalon", "piel"):
            v = V(f.replace("camiseta", o)); n = normales(v, I[o]) * SG[o]; peor = 0; c = 0; v0 = V(f"{D}/reposo_{o}.bin")
            for i in CUB[o]:
                p, d = Vector(v[i]), Vector(n[i]); den = toca(A, p, -d, .07)
                if den[0] and den[3] > .003 and not toca(A, p, d, .25)[0]:
                    c += 1; peor = max(peor, den[3]); Z["manga" if abs(v0[i][0]) > .262 else "cadera" if v0[i][1] < 1.12 else "tronco"] += 1
            r += [100 * c / len(CUB[o]), peor * 1000]
        R.append(r)
    R = np.array(R); print(f"MED {m:8s} media pan {R[:,1].mean():5.2f}% piel {R[:,3].mean():5.2f}% {Z}  peores " + "  ".join("k%02d %.1f%%/%.0f %.1f%%/%.0f" % tuple(x) for x in R[np.argsort(-(R[:, 1] + R[:, 3]))[:4]]), flush=True)
