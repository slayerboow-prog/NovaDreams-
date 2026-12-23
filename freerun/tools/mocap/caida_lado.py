#!/usr/bin/env python3
"""Caída de lado completa (derecha; la izquierda es su espejo):
  A  empujón y dos pasos de lado .......................... CMU 141_33 (pasos reales) + reacción del tronco
  B  cede la rodilla de ese lado y la cadera cae por fuera del pie .... puente con la velocidad de los dos lados
  C  cadera y mano derecha al suelo, giro sobre la mano, de pie ............. CMU 88_04, una sola toma sin cortes
Uso: caida_lado.py carpeta_npz salida_der.json salida_izq.json"""
import sys, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from caida_atras import *
import caida_atras as ca
C0 = 268

def inclina(c, t1, claves):
    """Tronco hacia el lado de la caída (grados a su derecha): la cadera acompaña a medias y la cabeza se resiste."""
    from scipy.interpolate import PchipInterpolator as Pc
    n = len(c["pel"]); t = np.arange(n) / FPS; T = donde(c, 'neck_01') - donde(c, 'pelvis'); y = ce.rumbo(c, 0); de = R.from_euler('y', y).apply([-1., 0, 0]); ad = R.from_euler('y', y).apply([0, 0, 1.])
    k = np.array(claves, float); hay = np.degrees(np.arctan2(T @ de, T[:, 1])); d = (Pc(k[:, 0], k[:, 1])(np.clip(t, 0, k[-1, 0])) - hay) * (1 - s5((t - t1 + .16) / .16))
    aplica_giro(c, np.tile(ad, (n, 1)), gaussian_filter1d(d, 3.), .35)

def monta(D, A0=22, A1=47, C1=300, TB=.36, giro=35, fuera=.60):
    ri = [[C0, .45], [271, .5], [279, .6], [285, 1.]]; A = ce.tramo(ce.Toma(D + '/141_33.npz'), A0, A1, [[A0, 1.2], [A0 + 4, 1.5], [A1, 1.4]]); C = ce.tramo(ce.Toma(D + '/88_04.npz'), C0, C1, ri); nA = len(A["pel"])
    x = [C0]
    while x[-1] < C1: x.append(x[-1] + .5 * np.interp(x[-1], *zip(*ri)))
    for c in (A, C): ce.suaviza(c, 1.)
    gira(A, -ce.rumbo(A, 0)); gira(C, np.radians(giro) - ce.rumbo(C, 0)); pA = donde(A, 'foot_l')
    A["pel"][:, 1] += .085 - np.percentile(np.r_[pA[:, 1], donde(A, 'foot_r')[:, 1]], 12)
    C["pel"][:, 1] += .085 - np.percentile(np.r_[donde(C, 'foot_l')[-40:, 1], donde(C, 'foot_r')[-40:, 1]], 12)
    C["pel"][:, [0, 2]] += (A["pel"][-1] + [-fuera, 0, -.06] - C["pel"][0])[[0, 2]]      # la cadera aterriza por fuera del pie derecho
    u = np.arange(len(C["pel"])) / FPS; C["pel"][:, 1] -= (C["pel"][0, 1] - .20) * (1 - s5((u - .10) / .6))
    t = np.arange(nA) / FPS; T1 = t[-1]; A["pel"][:, 1] -= .13 * s5((t - .12) / (T1 - .12))
    nB = round(TB * FPS); tb = np.arange(1, nB) / FPS; vp = lambda c, i, j: (c["pel"][j] - c["pel"][i]) / ((j - i) / FPS)
    N = nA + nB - 1 + len(C["pel"]); o = {"q": {}, "pel": np.zeros((N, 3))}; o["pel"][:nA] = A["pel"]; o["pel"][nA + nB - 1:] = C["pel"]
    o["pel"][nA:nA + nB - 1] = herm(A["pel"][-1], vp(A, -5, -1), C["pel"][0], vp(C, 0, 4) + [-.5, -.8, 0], TB, tb)
    w_ = lambda q, i, j: (q[j] * q[i].inv()).as_rotvec() / ((j - i) / FPS)
    def dirige(h, sig, d):
        G = AT.fk(*cuadro(A, nA - 1)); u = G[AT.nom[sig]][:3, 3] - G[AT.nom[h]][:3, 3]; return R.from_matrix(entre(u, nrm(np.array(d, float)))) * A["rot"][h][nA - 1]
    # el brazo de ese lado baja a buscar el suelo; el otro se levanta para compensar
    alza = {"upperarm_r": ("lowerarm_r", (-.80, -.58, .12)), "lowerarm_r": ("hand_r", (-.62, -.66, .42)), "upperarm_l": ("lowerarm_l", (.90, .02, .34)), "lowerarm_l": ("hand_l", (.55, .48, .68))}
    for h in HUESOS:
        qa, qc = A["rot"][h], C["rot"][h]; b = h[:-2]; e = 6 if b in ("clavicle", "upperarm", "lowerarm", "hand") else 3 if h.startswith(("spine", "neck", "Head")) else 0
        t0, t1 = (nA - 1) / FPS, (nA + nB - 1 + e) / FPS; cl = [(t0, qa[nA - 1], w_(qa, nA - 5, nA - 1)), (t1, qc[e], w_(qc, e, e + 4))]; ini = nA
        if h in alza or b == "hand":
            ka = nA - 16; ini = ka + 1; q1 = dirige(h, *alza[h]) if h in alza else dirige("lowerarm_" + h[-1], *alza["lowerarm_" + h[-1]]) * A["rot"]["lowerarm_" + h[-1]][nA - 1].inv() * qa[nA - 1]
            cl = [(ka / FPS, qa[ka], w_(qa, ka - 4, ka)), (t0 + .08, q1, None), cl[1]]
        q = np.zeros((N, 4)); q[:nA] = qa.as_quat(); q[nA + nB - 1:] = qc.as_quat(); fin = nA + nB - 1 + e; q[ini:fin] = curva(cl)(np.arange(ini, fin) / FPS); o["q"][h] = q
    cierra(o); o["marcas"] = {"A": nA, "C": nA + nB - 1}; o["x"] = np.array(x); return o

def polo(rot, G, s, meta, hacia, w):
    """Gira el muslo sobre la línea cadera-pie para que la rodilla apunte `hacia` (peso w)."""
    a, b = f'thigh_{s}', f'calf_{s}'; u = nrm(meta - G[AT.nom[a]][:3, 3]); d0 = nrm(AT.p0[b] - AT.p0[a]); h0 = nrm(np.cross(d0, np.array([0, 0, -1.]))); f0 = -nrm(np.cross(h0, d0))
    act = nrm(G[AT.nom[b]][:3, 3] - G[AT.nom[a]][:3, 3]); p = entre(act, u) @ rot[a] @ AT.r0[a].T @ f0; p = nrm(p - u * (p @ u)); q = nrm(hacia - u * (hacia @ u))
    an = np.arctan2(np.cross(p, q) @ u, p @ q); rot[a] = R.from_rotvec(u * an * w).as_matrix() @ rot[a]
def tobillos(c, lim=((-28, 42), (-16, 16), (-24, 24))):
    """El pie acompaña a la pierna: nunca más allá de lo que da un tobillo."""
    from articulaciones import partes
    n = len(c["pel"])
    for s in "lr":
        ca_ = c["rot"]['calf_' + s] * R.from_matrix(AT.r0['calf_' + s].T); pi = c["rot"]['foot_' + s] * R.from_matrix(AT.r0['foot_' + s].T); fx, ab, to = partes((ca_.inv() * pi).as_matrix())
        g = [gaussian_filter1d(np.clip(v, *l), 1.5) for v, l in zip((fx, ab, to), lim)]; nuevo = ca_ * R.from_rotvec(np.radians(np.c_[g[0], np.zeros(n), g[1]])) * R.from_rotvec(np.radians(np.c_[np.zeros(n), g[2], np.zeros(n)]))
        d = nuevo * pi.inv()
        for h in ('foot_', 'ball_'): c["rot"][h + s] = d * c["rot"][h + s]

def piernas(c):
    """Pie derecho: clavado mientras la cadera cae por fuera; se recoge cuando el peso ya está en la mano. Pie izquierdo: se arrastra detrás."""
    c["y0"] = ce.rumbo(c, 0); a, b = c["marcas"]["A"] - 1, c["marcas"]["C"]; n = len(c["pel"]); x = np.arange(n); abre(c); ad = R.from_euler('y', c["y0"]).apply([0, 0, 1.])
    for s in "lr":      # en los pasos la rodilla mira hacia delante, no hacia dentro
        P = donde_q(c, 'foot_' + s)
        for k in range(a + 1):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; polo(rot, AT.fk(rot, c["pel"][k]), s, P[k], ad, .75); ik(rot, AT.fk(rot, c["pel"][k]), f'thigh_{s}', f'calf_{s}', f'foot_{s}', P[k]); pon_k(c, k, rot, (f'thigh_{s}', f'calf_{s}'))
    for s, k0, k1, alto in (("r", b + 4, b + 38, .05), ("l", a + 2, b + 4, .07)):
        P = donde_q(c, 'foot_' + s); w = s5((x - k0) / (k1 - k0)); T = P[a] * (1 - w[:, None]) + P * w[:, None]; T[:, 1] += alto * 4 * w * (1 - w); q0 = R.from_quat(c["q"]['foot_' + s][a])
        for k in range(a + 1, k1 + 1):
            rot = {h: R.from_quat(c["q"][h][k]).as_matrix() for h in HUESOS}; G = AT.fk(rot, c["pel"][k])
            if s == "r": polo(rot, G, s, T[k], np.array([-.38, .38, 1.]), max(.75, s5((k - a - 6) / (b - a - 6.))) * (1 - s5((k - k0 + 3) / (k1 - k0 + 3.)))); G = AT.fk(rot, c["pel"][k])
            elif k < a + 10: polo(rot, G, s, T[k], ad, .75 * (1 - s5((k - a) / 10.))); G = AT.fk(rot, c["pel"][k])
            ik(rot, G, f'thigh_{s}', f'calf_{s}', f'foot_{s}', T[k]); pon_k(c, k, rot, (f'thigh_{s}', f'calf_{s}'))
            for h in ('foot_', 'ball_'):
                g0, g1 = R.from_quat(c["q"][h + s][a]), R.from_quat(c["q"][h + s][k]); c["q"][h + s][k] = (g0 * R.from_rotvec((g0.inv() * g1).as_rotvec() * w[k])).as_quat()
    cierra(c)

def espejo(c):
    """La misma caída hacia el otro lado: refleja giros (respecto al reposo, que es simétrico), camino y apoyos."""
    S = np.diag([-1., 1, 1]); otro = lambda h: h[:-1] + {'l': 'r', 'r': 'l'}[h[-1]] if h[-2:] in ('_l', '_r') else h; o = dict(c); o["rot"] = {}
    for h in HUESOS: g = otro(h); o["rot"][h] = R.from_matrix(S @ (c["rot"][g].as_matrix() @ AT.r0[g].T) @ S @ AT.r0[h])
    o["pel"] = c["pel"] * [-1, 1, 1]; o["palma"] = c["palma"][:, ::-1].copy(); o["dedos"] = [d[::-1] for d in c["dedos"]]
    return o

if __name__ == "__main__":
    D, *sal = sys.argv[1:]; c = monta(D); m = c["marcas"]; n = len(c["pel"]); c0 = m["C"]; F = lambda f: int(c0 + np.searchsorted(c['x'], f)); tA, tC = m["A"] / FPS, c0 / FPS
    inclina(c, tC + .12, [(0, 0), (.12, 9), (.28, 5), (tA, 15), ((tA + tC) / 2, 30), (tC, 42), (tC + .12, 44)]); yergue(c, F(270) / 60, F(284) / 60, 24.); piernas(c); tobillos(c)
    lo = minimos(c)['cuerpo']; c["pel"][:, 1] += cubre(np.maximum(-lo, 0), 5, 3.)
    gap = minimos(c)['cuerpo']; k = np.arange(n); c["pel"][:, 1] -= gaussian_filter1d(np.where((k >= c0 - 2) & (k <= c0 + 10), np.clip(gap, 0, .2), 0), 3.)      # la cadera llega de verdad al suelo
    w = s5((k - F(284)) / 14.); c["pel"][:, 1] = c["pel"][:, 1] * (1 - w) + gaussian_filter1d(c["pel"][:, 1], 7.) * w
    P = {s: donde(c, 'foot_' + s) for s in "lr"}; y = minimos(c); ev = {}
    for s in "lr":
        v = np.linalg.norm(np.gradient(gaussian_filter1d(P[s], 1.5, axis=0), axis=0)[:, [0, 2]], axis=1) * FPS; ev[s] = tramos_q((v < np.where(k > F(286), 1.3, .75)) & (y['pie_' + s] < np.where(k > F(286), .11, .07)), 5)
    ev["l"] = sorted([e for e in ev["l"] if e[1] < c0 - 6 or e[0] > F(272)] + [(c0 - 1, F(271))])      # el otro pie apoya de planta para repartir el golpe
    pies(c, ev); T = np.min(list(minimos(c).values()), axis=0); c["pel"][:, 1] -= gaussian_filter1d(np.where((k > F(283)) | (k < m["A"]), np.maximum(T, 0), 0), 2.5); pies(c, ev); tobillos(c); pies(c, ev)
    gap = minimos(c)['cuerpo']; c["pel"][:, 1] -= gaussian_filter1d(np.where((np.arange(n) >= c0 - 1) & (np.arange(n) <= c0 + 12), np.clip(gap - .01, 0, .07), 0), 3.); pies(c, ev)
    n = zancada(c, F(283) + 2)
    escapula(c); separa(c); manos(c, [("r", c0 - 12, c0 + 1, F(280), F(283.5))], {('r', c0 + 1): .35}); esquiva(c); manos_fuera(c); munecas(c); manos_fuera(c)
    for h in HUESOS:
        q = c["rot"][h].as_quat()
        for i in range(1, n):
            if q[i] @ q[i - 1] < 0: q[i] = -q[i]
        c["rot"][h] = R.from_quat(nrm(gaussian_filter1d(q, 1.3, axis=0)))
    # dedos (izquierda, derecha): la mano que busca el suelo se abre y apoya plana; la otra queda suelta
    from scipy.interpolate import PchipInterpolator as Pc
    D_ = [(0, .42, .46), (.18, .30, .34), (tA, .16, .14), (tC, .24, .03), (F(272) / 60, .36, .02), (F(281) / 60, .44, .10), (F(287) / 60, .46, .40), (n / 60 + 1, .46, .48)]
    c["dedos"] = np.round(Pc([d[0] for d in D_], [d[1:] for d in D_])(np.arange(n) / 60), 3).tolist()
    y = minimos(c); print("pasos", n, "dura", round(n / FPS, 2), "marcas s", {a: round(v / FPS, 2) for a, v in m.items()}, "pies", {s: [(round(a / 60, 2), round(b / 60, 2)) for a, b in v] for s, v in ev.items()})
    print("lo más hundido por parte", {g: (round(float(v.min()), 3), int(v.argmin())) for g, v in y.items()}); T = np.min(list(y.values()), axis=0); print("hueco máx", T.max().round(3), "en", int(T.argmax()))
    for c_, ruta in zip((c, espejo(c)), sal):
        ce.saca(c_, ruta, {"dedos": c_["dedos"], "rumbo_fin": float(ce.rumbo(c_, n - 1)), "de_pie": round(F(289) / FPS, 3), "fuente": "CMU mocap 141_33 y 88_04, mocap.cs.cmu.edu"})
