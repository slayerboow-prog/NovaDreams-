"""Ángulos de cada articulación del atleta en ejes anatómicos, contra los límites de un cuerpo humano.
Uso: articulaciones.py clip.json"""
import sys, json, numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce

# articulación: (padre, hijo, (flexión mín, máx), (abrir mín, máx), (torsión mín, máx))
LIM = {"rodilla": ("calf", "thigh", (-5, 155), (-12, 12), (-35, 35)), "cadera": ("thigh", "pelvis", (-135, 30), (-35, 65), (-50, 50)),
       "tobillo": ("foot", "calf", (-35, 55), (-30, 30), (-35, 35)), "codo": ("lowerarm", "upperarm", None, None, None), "muneca": ("hand", "lowerarm", None, None, None)}

def anat(rot, h):
    """Giro del hueso respecto a su pose de reposo, en ejes del mundo (x lateral, y arriba, z delante)."""
    r = np.asarray(rot[h]) if not isinstance(rot[h], R) else rot[h].as_matrix()
    return r @ ce.AT.r0[h].T

def partes(M):
    """giro -> (flexión x, abrir z, torsión y): primero torsión del hueso, luego balanceo."""
    q = R.from_matrix(M).as_quat(); q = q * np.sign(q[:, 3:4] + 1e-12); tw = np.c_[np.zeros(len(q)), q[:, 1], np.zeros(len(q)), q[:, 3]]; tw /= np.linalg.norm(tw, axis=1, keepdims=True) + 1e-9
    T = R.from_quat(tw); sw = (R.from_quat(q) * T.inv()).as_rotvec(degrees=True); return sw[:, 0], sw[:, 2], np.degrees(2 * np.arctan2(tw[:, 1], tw[:, 3]))

def base(h, s):
    """Ejes del hueso en reposo: bisagra (x), hueso hacia arriba (y), delante (z)."""
    sig = {"calf": "foot", "thigh": "calf"}[h]; d = ce.AT.p0[f"{sig}_{s}"] - ce.AT.p0[f"{h}_{s}"]; m = ce.marco(d, np.cross(ce.nrm(d), np.array([0, 0, -1.])))
    y = -m[:, 0]; x = m[:, 1]; return np.stack([x, y, np.cross(x, y)], -1)

def mide(rot):
    A = {h: anat(rot, h) for h in ce.HUESOS}; rel = lambda p, h: np.einsum('kji,kjl->kil', A[p], A[h]); o = {}
    for s in "lr":
        for n, (h, p, *_r) in LIM.items(): o[n + "_" + s] = partes(rel(p if p == "pelvis" else f"{p}_{s}", f"{h}_{s}"))
    for s in "lr":      # la rodilla, en los ejes de su propia bisagra
        Bm, Bp = base("thigh", s), base("calf", s); o["rodilla_" + s] = partes(np.einsum('ji,kjl,lm->kim', Bm, rel(f"thigh_{s}", f"calf_{s}"), Bp))
    for s in "lr": o["clavicula_" + s] = partes(rel("spine_03", f"clavicle_{s}"))      # va con el pecho: más de 25° es un hombro dislocado
    for n in list(o):      # en la derecha, abrir y torcer van al revés: mismos límites que la izquierda
        if n.endswith("_r"): o[n] = (o[n][0], -o[n][1], -o[n][2])
    o["cuello"] = partes(rel("spine_03", "neck_01")); o["cabeza_cuello"] = partes(rel("neck_01", "Head")); o["cabeza_pecho"] = partes(rel("spine_03", "Head")); o["pecho_pelvis"] = partes(rel("pelvis", "spine_03"))
    return o

LIMT = {"clavicula_l": ((-25, 25), (-25, 25), (-25, 25)), "clavicula_r": ((-25, 25), (-25, 25), (-25, 25)), "cuello": ((-35, 35), (-25, 25), (-40, 40)), "cabeza_cuello": ((-30, 30), (-22, 22), (-45, 45)), "cabeza_pecho": ((-55, 50), (-40, 40), (-75, 75)), "pecho_pelvis": ((-35, 75), (-35, 35), (-45, 45))}
def informe(rot, tit="", ver=True):
    o = mide(rot); fuera = {}
    if ver: print(f"== {tit}   (flexión | abrir | torsión: mín..máx, *n = cuadros fuera de rango humano)")
    for n, v in o.items():
        l = LIMT.get(n) or LIM[n[:-2]][2:]; t = []; c = np.zeros(len(v[0]), bool)
        for x, m in zip(v, l):
            b = 0
            if m:
                q = (x < m[0]) | (x > m[1]); b = int(q.sum()); c |= q
            t.append(f"{x.min():6.0f}..{x.max():4.0f}{'*%d' % b if b else '':5s}")
        fuera[n] = c
        if ver: print(f"{n:14s}", " | ".join(t))
    return o, fuera

def de_json(p):
    d = json.load(open(p)); n = len(d["pelvis"]); H = d["huesos"]; q = np.array(d["q"]).reshape(n, -1, 4); raiz = ce.nrm(ce.AT.G0[ce.AT.nom['Root']][:3, :3].T).T; rot = {}
    for i, h in enumerate(H):
        pa = ce.AT.N[ce.AT.par[ce.AT.nom[h]]]['name']; P = np.tile(raiz, (n, 1, 1)) if h == 'pelvis' else rot[pa]; rot[h] = P @ R.from_quat(q[:, i]).as_matrix()
    return d, rot

if __name__ == "__main__":
    for p in sys.argv[1:]: informe(de_json(p)[1], p.split('/')[-1])
