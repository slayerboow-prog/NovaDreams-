#!/usr/bin/env python3
"""ESPRINT con el cuerpo entero: una zancada completa (dos pasos) de CMU 127_06 (Run), a ritmo estable.
Se toma la zancada, se promedia con su reflejo medio ciclo después (paso izquierdo = paso derecho) y así cierra sin salto.
El avance se quita: lo anda el jugador. Fotograma 0 = pisa el pie izquierdo.
Uso: carrera.py carpeta_npz salida.json [grados que se inclina además] [toma desde hasta]
"""
import sys
import numpy as np
from scipy.spatial.transform import Rotation as R
sys.path.insert(0, __file__.rsplit('/', 1)[0])
import cuerpo_entero as ce
from caida_rueda import espejo
AT = ce.AT
N = 48
RODILLA, TALON, ESPINILLA = .46, .55, .34      # rad que sube más la rodilla y que se recoge más el talón en el aire; la espinilla de delante, vertical
BRAZOS, ATRAS = 1.2, .10      # brazada × y rad que se lleva hacia atrás

def donde(c, h): return np.array([AT.fk(*ce.cuadro(c, k))[AT.nom[h]][:3, 3] for k in range(len(c["pel"]))])

if __name__ == "__main__":
    TOMA, DE, HA = (sys.argv[4], float(sys.argv[5]), float(sys.argv[6])) if len(sys.argv) > 6 else ('127_06', 18., 42.); t = ce.Toma(f'{sys.argv[1]}/{TOMA}.npz'); mas = np.radians(float(sys.argv[3]) if len(sys.argv) > 3 else 0)
    c = ce.tramo(t, DE, HA, [[DE, .5], [HA, .5]])                 # 4 cuadros por cada uno de la toma (120 por segundo)
    a, b = c["pel"][0], c["pel"][-1]; g = R.from_euler('y', -np.arctan2(b[0] - a[0], b[2] - a[2]))
    c = {"rot": {h: g * v for h, v in c["rot"].items()}, "pel": g.apply(c["pel"])}; ce.suaviza(c, 2.0); ce.cabeza(c, .4)
    L, D = donde(c, "foot_l"), donde(c, "foot_r"); d = (L - D)[:, 2]; n = len(d); vel = np.polyfit(np.arange(n), c["pel"][:, 2], 1)[0]
    # medio ciclo: el retraso con el que la postura reflejada se parece más
    c["palma"] = np.zeros((n, 2)); c["dedos"] = [[.4, .4]] * n; e = espejo(c)
    err = {m: np.mean([(c["rot"][h][m:].inv() * e["rot"][h][:n - m]).magnitude().mean() for h in ce.HUESOS]) for m in range(28, 48)}
    M = min(err, key=err.get); print("cuadros", n, "medio ciclo", M, "parecido %.1f°" % np.degrees(err[M]), "cadencia %.2f pasos/s" % (120 / M), "v %.2f" % (vel * 120))
    P = 2 * M; ini = n - P - 1 if n > P else 0; x = ini + np.linspace(0, P, N, endpoint=False)
    def en(q, x): return ce.Slerp(np.arange(n), q)(np.clip(x, 0, n - 1))
    o = {"rot": {}, "pel": None}; pos = c["pel"] - np.outer(np.arange(n), [0, 0, vel]); pe = e["pel"] - np.outer(np.arange(n), [0, 0, vel])
    def pp(p, x): return np.array([np.interp(x, np.arange(n), p[:, k]) for k in range(3)]).T
    # cada instante del ciclo puede salir de la toma o de su reflejo desplazado; se mezclan según lo lejos que estén de los bordes
    u = np.arange(N) / N * P + ini
    cand = [(c, pos, 0), (c, pos, -P), (c, pos, P), (e, pe, -M), (e, pe, M)]
    W = []; Q = {h: [] for h in ce.HUESOS}; Z = []
    for q, p, s in cand:
        y = u + s; W.append(np.clip(np.minimum(y, n - 1 - y) / 8., 0, 1)); Z.append(pp(p - p.mean(0) * [1, 0, 1], y))
        for h in ce.HUESOS: Q[h].append(en(q["rot"][h], y))
    W = np.array(W) + 1e-9; W /= W.sum(0)
    for h in ce.HUESOS: o["rot"][h] = R.concatenate([R.concatenate([Q[h][k][i] for k in range(len(cand))]).mean(W[:, i]) for i in range(N)])
    o["pel"] = np.einsum('ki,kij->ij', W, np.array(Z)); o["pel"][:, 2] -= o["pel"][:, 2].mean()
    o["palma"] = np.zeros((N, 2)); o["dedos"] = [[.4, .4]] * N
    # brazada más amplia: solo adelante-atrás (hacia los lados, la de la toma) y con el codo pasando más atrás de la espalda
    tr = o["rot"]["spine_03"] * R.from_matrix(AT.r0["spine_03"].T)
    for s in "lr":
        q = tr.inv() * o["rot"]["upperarm_" + s]; m = q.mean(); v = (q * m.inv()).as_rotvec() * [BRAZOS, .85, .85]
        d = tr * R.from_rotvec(np.array([ATRAS, 0, 0])) * R.from_rotvec(v) * m * o["rot"]["upperarm_" + s].inv()
        for h in ("upperarm", "lowerarm", "hand"): o["rot"][f"{h}_{s}"] = d * o["rot"][f"{h}_{s}"]
    # inclinación extra desde la cadera; los pies se quedan en su sitio
    if mas:
        meta = {s: donde(o, "foot_" + s) for s in "lr"}
        for k in range(N):
            rot, p = ce.cuadro(o, k); G = R.from_rotvec([mas, 0, 0]).as_matrix()
            for h in ce.HUESOS:
                if not any(z in h for z in ("thigh", "calf", "foot", "ball")): rot[h] = G @ rot[h]
            for h, f in (("neck_01", -.1), ("Head", -.1)): rot[h] = R.from_rotvec([-mas * f, 0, 0]).as_matrix() @ rot[h]
            for s in "lr":
                fin = rot["foot_" + s].copy(); ce.ik(rot, AT.fk(rot, p), "thigh_" + s, "calf_" + s, "foot_" + s, meta[s][k]); rot["foot_" + s] = fin
            for h in ce.HUESOS: o["rot"].setdefault("_" + h, []).append(rot[h])
        for h in ce.HUESOS: o["rot"][h] = R.from_matrix(np.array(o["rot"].pop("_" + h)))
    lo = ce.bajo(o); o["pel"][:, 1] -= np.sort(lo)[2]; lo = ce.bajo(o)
    # apoyo de cada pie: puntera baja y yendo hacia atrás
    B = {s: donde(o, "ball_" + s) for s in "lr"}; ap = {}
    for s in "lr":
        v = -np.gradient(np.r_[B[s][-3:, 2], B[s][:, 2], B[s][:3, 2]])[3:-3]; q = (B[s][:, 1] < B[s][:, 1].min() + .05) & (v > 0); ap[s] = q
    k0 = next(k for k in range(N) if ap["l"][k] and not ap["l"][k - 1])
    for h in ce.HUESOS: o["rot"][h] = o["rot"][h][np.roll(np.arange(N), -k0)]
    o["pel"] = np.roll(o["pel"], -k0, 0); ap = {s: np.roll(ap[s], -k0) for s in "lr"}; B = {s: np.roll(B[s], -k0, 0) for s in "lr"}
    zan = vel * P; print("zancada %.2f m" % zan, "apoyos", {s: np.where(ap[s])[0].tolist() for s in "lr"}, "suelo", lo.round(2)[::4])
    T = donde(o, "neck_01") - donde(o, "pelvis"); print("tronco %.0f°" % np.degrees(np.arctan2(T[:, 2], T[:, 1]).mean()), "bota %.1f cm" % (np.ptp(o["pel"][:, 1]) * 100))
    print("z puntera izq", B["l"][:, 2].round(2)[::3])
    # de carrera a esprint: solo la pierna que va por el aire. Sube más la rodilla al pasar delante y recoge más el talón; donde pisa y
    # donde despega queda igual que en la toma, así que el pie de apoyo no cambia
    eje = np.array([1., 0, 0])
    for s in "lr":
        q = np.where(ap[s])[0]; i0 = 0 if s == "l" else int(q.min()); dur = int(ap[s].sum())
        for k in range(N):
            u = ((k - i0) % N - dur) / (N - dur)                       # 0 despega … 1 vuelve a pisar
            if not 0 < u < 1: continue
            sube = np.sin(np.pi * u ** 1.25) ** 1.5; rec = np.sin(np.pi * min(u / .8, 1)); vert = np.sin(np.pi * np.clip((u - .4) / .6, 0, 1)) ** 1.3
            m = R.from_rotvec(-eje * RODILLA * sube); c_ = R.from_rotvec(eje * (TALON * rec + ESPINILLA * vert - .35 * RODILLA * sube))
            for h in ("thigh", "calf", "foot", "ball"):
                g = m if h == "thigh" else c_; v = o["rot"][f"{h}_{s}"]; qs = v.as_quat(); qs[k] = (g * v[k]).as_quat(); o["rot"][f"{h}_{s}"] = R.from_quat(qs)
    # cierra: el último cuadro repite el primero
    for h in ce.HUESOS: o["rot"][h] = R.concatenate([o["rot"][h], o["rot"][h][0:1]])
    o["pel"] = np.r_[o["pel"], o["pel"][:1]]; o["palma"] = np.zeros((N + 1, 2)); o["dedos"] = [[.4, .4]] * (N + 1)
    # `saca` quitaría como camino el vaivén de la cadera: aquí el camino es cero
    real = ce.gaussian_filter1d; ce.gaussian_filter1d = lambda v, *a, **k: np.zeros_like(v); ce.saca(o, sys.argv[2], {"dedos": o["dedos"], "rumbo_fin": 0., "zancada": round(float(zan), 3),
        "apoyo": {s: [int(np.where(ap[s])[0].min()) if s == "l" else int(np.where(ap[s])[0].min()), int(ap[s].sum())] for s in "lr"}, "fuente": f"CMU mocap {TOMA}, mocap.cs.cmu.edu"}); ce.gaussian_filter1d = real
    d = ce.json.load(open(sys.argv[2])); x = np.array(d["pelvis"]); x[:, [0, 2]] -= x[:-1, [0, 2]].mean(0); d["pelvis"] = np.round(x, 4).tolist(); ce.json.dump(d, open(sys.argv[2], 'w'), separators=(',', ':'))
