#!/usr/bin/env python3
"""Caída de lado FUERTE (derecha; la izquierda es su espejo): lo lanzan y rueda sobre la espalda.
  A  empujón y dos pasos de lado que no bastan .................. CMU 141_33
  B  se vuelca sobre el pie de ese lado buscando el suelo con el hombro .. puente con la velocidad de los dos lados
  C  hombro derecho, espalda en diagonal, cadera izquierda y de pie ...... CMU 128_11, una sola toma sin cortes
Con la palabra `normal` monta la NORMAL: se sienta de lado y rueda solo por la zona lumbar.
Uso: caida_rueda.py carpeta_npz [normal] salida_der.json salida_izq.json"""
import sys, os, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from caida_atras import *
V = lambda n, d: float(os.environ.get(n, d))

def inclina(c, t1, claves):
    """Tronco hacia el lado de la caída (grados a su derecha): la cadera acompaña a medias y la cabeza se resiste."""
    from scipy.interpolate import PchipInterpolator as Pc
    n = len(c["pel"]); t = np.arange(n) / FPS; T = donde(c, 'neck_01') - donde(c, 'pelvis'); y = ce.rumbo(c, 0); de = R.from_euler('y', y).apply([-1., 0, 0]); ad = R.from_euler('y', y).apply([0, 0, 1.])
    k = np.array(claves, float); hay = np.degrees(np.arctan2(T @ de, T[:, 1])); d = (Pc(k[:, 0], k[:, 1])(np.clip(t, 0, k[-1, 0])) - hay) * (1 - s5((t - t1 + .16) / .16))
    aplica_giro(c, np.tile(ad, (n, 1)), gaussian_filter1d(d, 3.), .35)

def tobillos(c, lim=((-28, 42), (-16, 16), (-24, 24))):
    """El pie acompaña a la pierna: nunca más allá de lo que da un tobillo."""
    from articulaciones import partes
    n = len(c["pel"])
    for s in "lr":
        ca_ = c["rot"]['calf_' + s] * R.from_matrix(AT.r0['calf_' + s].T); pi = c["rot"]['foot_' + s] * R.from_matrix(AT.r0['foot_' + s].T); fx, ab, to = partes((ca_.inv() * pi).as_matrix())
        g = [gaussian_filter1d(np.clip(v, *l), 1.5) for v, l in zip((fx, ab, to), lim)]; nuevo = ca_ * R.from_rotvec(np.radians(np.c_[g[0], np.zeros(n), g[1]])) * R.from_rotvec(np.radians(np.c_[np.zeros(n), g[2], np.zeros(n)]))
        d = nuevo * pi.inv()
        for h in ('foot_', 'ball_'): c["rot"][h + s] = d * c["rot"][h + s]

def espejo(c):
    """La misma caída hacia el otro lado: refleja giros (respecto al reposo, que es simétrico), camino y apoyos."""
    S = np.diag([-1., 1, 1]); otro = lambda h: h[:-1] + {'l': 'r', 'r': 'l'}[h[-1]] if h[-2:] in ('_l', '_r') else h; o = dict(c); o["rot"] = {}
    for h in HUESOS: g = otro(h); o["rot"][h] = R.from_matrix(S @ (c["rot"][g].as_matrix() @ AT.r0[g].T) @ S @ AT.r0[h])
    o["pel"] = c["pel"] * [-1, 1, 1]; o["palma"] = c["palma"][:, ::-1].copy(); o["dedos"] = [d[::-1] for d in c["dedos"]]
    return o

def monta(D, A0=22, A1=47, C0=V('C0', 20), C1=V('C1', 62), TB=V('TB', .32), giro=V('GIRO', -112)):
    ri = [[C0, V('R0', 1.0)], [30, V('R1', .9)], [40, V('R2', .7)], [C1, .85]]
    A = ce.tramo(ce.Toma(D + '/141_33.npz'), A0, A1, [[A0, 1.2], [A0 + 4, 1.5], [A1, 1.4]]); C = ce.tramo(ce.Toma(D + '/128_11.npz'), C0, C1, ri); nA = len(A["pel"])
    x = [C0]
    while x[-1] < C1: x.append(x[-1] + .5 * np.interp(x[-1], *zip(*ri)))
    for c in (A, C): ce.suaviza(c, 1.)
    gira(A, -ce.rumbo(A, 0)); v = C["pel"][30] - C["pel"][0]; gira(C, np.radians(giro) - np.arctan2(v[0], v[2]))
    A["pel"][:, 1] += .085 - np.percentile(np.r_[donde(A, 'foot_l')[:, 1], donde(A, 'foot_r')[:, 1]], 12)
    C["pel"][:, 1] += .085 - np.percentile(np.r_[donde(C, 'foot_l')[-14:, 1], donde(C, 'foot_r')[-14:, 1]], 12)
    C["pel"][:, [0, 2]] += (donde(A, 'foot_r')[-1] - donde(C, 'foot_r')[0])[[0, 2]]      # el pie que empuja no se mueve entre las dos capturas
    t = np.arange(nA) / FPS; A["pel"][:, 1] -= .12 * s5((t - .12) / (t[-1] - .12))
    nB = round(TB * FPS); tb = np.arange(1, nB) / FPS; vp = lambda c, i, j: (c["pel"][j] - c["pel"][i]) / ((j - i) / FPS)
    N = nA + nB - 1 + len(C["pel"]); o = {"q": {}, "pel": np.zeros((N, 3))}; o["pel"][:nA] = A["pel"]; o["pel"][nA + nB - 1:] = C["pel"]
    print("cadera A", A["pel"][-1].round(2), vp(A, -5, -1).round(1), "C", C["pel"][0].round(2), vp(C, 0, 4).round(1))
    o["pel"][nA:nA + nB - 1] = herm(A["pel"][-1], vp(A, -5, -1), C["pel"][0], vp(C, 0, 4) * [1, .3, 1], TB, tb)
    w_ = lambda q, i, j: (q[j] * q[i].inv()).as_rotvec() / ((j - i) / FPS)
    for h in HUESOS:
        qa, qc = A["rot"][h], C["rot"][h]; q = np.zeros((N, 4)); q[:nA] = qa.as_quat(); q[nA + nB - 1:] = qc.as_quat(); ka = nA - 6
        q[ka + 1:nA + nB - 1] = curva([(ka / FPS, qa[ka], w_(qa, ka - 4, ka)), ((nA + nB - 1) / FPS, qc[0], w_(qc, 0, 4))])(np.arange(ka + 1, nA + nB - 1) / FPS); o["q"][h] = q
    cierra(o); o["marcas"] = {"A": nA, "C": nA + nB - 1}; o["x"] = np.array(x); return o

def postura(base, giro, atras, vuelco, curva_, cuello, L):
    """Postura escrita por articulaciones. giro/atras/vuelco: hacia dónde mira, cuánto se recuesta y cuánto cae a su derecha (grados).
    L: lado -> (muslo, flexión de rodilla, brazo, antebrazo), direcciones en ejes del cuerpo (x izquierda, y hacia la cabeza, z delante)."""
    rot = {h: m.copy() for h, m in base.items()}; r = lambda e, g: R.from_euler(e, g, degrees=True).as_matrix()
    for h, k in (("spine_01", .3), ("spine_02", .65), ("spine_03", 1.)): rot[h] = r('x', curva_ * k) @ rot[h]
    for h, k in (("neck_01", .5), ("Head", 1.)): rot[h] = r('x', curva_ + cuello * k) @ rot[h]
    for s in "lr":
        mus, rod, bra, ant = L[s]; d = nrm(np.array(mus, float)); eje = nrm(np.cross(np.cross(d, [1., 0, 0]), d)); cal = R.from_rotvec(eje * np.radians(rod)).apply(d)
        for h, sig, v in ((f"thigh_{s}", f"calf_{s}", d), (f"calf_{s}", f"foot_{s}", cal)):
            d0 = nrm(AT.p0[sig] - AT.p0[h]); h0 = nrm(np.cross(np.cross(d0, [1., 0, 0]), d0)); rot[h] = marco(v, eje) @ marco(d0, h0).T @ AT.r0[h]
        rot[f"foot_{s}"] = rot[f"calf_{s}"] @ (base[f"calf_{s}"].T @ base[f"foot_{s}"]); rot[f"ball_{s}"] = rot[f"foot_{s}"] @ (base[f"foot_{s}"].T @ base[f"ball_{s}"]) if f"ball_{s}" in base else None
        if rot[f"ball_{s}"] is None: del rot[f"ball_{s}"]
        rot[f"clavicle_{s}"] = r('x', curva_) @ rot[f"clavicle_{s}"]; pa = r('x', curva_)
        for h, sig, v in ((f"upperarm_{s}", f"lowerarm_{s}", bra), (f"lowerarm_{s}", f"hand_{s}", ant)):
            ha = pa @ rot[h]; u = nrm(ha @ AT.r0[h].T @ nrm(AT.p0[sig] - AT.p0[h])); pa = entre(u, nrm(np.array(v, float))) @ pa; rot[h] = pa @ rot[h]
        rot[f"hand_{s}"] = pa @ rot[f"hand_{s}"]
    Q = r('y', giro) @ r('z', vuelco) @ r('x', -atras); return {h: Q @ m for h, m in rot.items()}

def monta_normal(D, A0=22, A1=int(V('NA1', 44)), C0=V('NC0', 35), C1=V('C1', 62), T1=V('T1', .34), T2=V('T2', .28), T3=V('T3', .30), giro=V('NGIRO', 0)):
    """Caída NORMAL: pasos de lado (141_33), se sienta en la nalga de ese lado, balancea por la zona lumbar recogido y sale con 128_11."""
    ri = [[C0, V('NR0', .7)], [44, .75], [C1, .85]]; A = ce.tramo(ce.Toma(D + '/141_33.npz'), A0, A1, [[A0, 1.2], [A0 + 4, 1.5], [A1, 1.4]]); C = ce.tramo(ce.Toma(D + '/128_11.npz'), C0, C1, ri); x = [C0]; nA = len(A["pel"])
    while x[-1] < C1: x.append(x[-1] + .5 * np.interp(x[-1], *zip(*ri)))
    for c in (A, C): ce.suaviza(c, 1.)
    gira(A, -ce.rumbo(A, 0)); gira(C, np.radians(giro) - ce.rumbo(C, 0))
    A["pel"][:, 1] += .085 - np.percentile(np.r_[donde(A, 'foot_l')[:, 1], donde(A, 'foot_r')[:, 1]], 12); C["pel"][:, 1] += .085 - np.percentile(np.r_[donde(C, 'foot_l')[-14:, 1], donde(C, 'foot_r')[-14:, 1]], 12)
    t = np.arange(nA) / FPS; A["pel"][:, 1] -= .10 * s5((t - .12) / (t[-1] - .12)); b = cuadro(A, 0)[0]
    P1 = postura(b, 34, V('RE1', 40), 24, 26, 10, {"r": ((-.20, -.12, .97), 58, (-.72, -.55, -.12), (-.62, -.68, .30)), "l": ((.24, .16, .95), 92, (.55, -.35, .72), (.10, .10, .95))})
    P2 = postura(b, 18, V('RE2', 98), -4, 40, 18, {"r": ((-.24, .42, .88), 96, (-.78, -.62, -.02), (-.50, -.82, .26)), "l": ((.22, .46, .87), 104, (.40, -.78, .48), (-.10, -.42, .90))})
    a = A["pel"][-1]; p1 = a + [-V('AV', .26), 0, -.12]; p1[1] = .17; p2 = p1 + [-.24, 0, -.02]; p2[1] = .15; C["pel"][:, [0, 2]] += (p2 + [-.17, 0, .04] - C["pel"][0])[[0, 2]]
    t0 = (nA - 1) / FPS; t1, t2, t3 = np.round((np.cumsum([T1, T2, T3]) + t0) * FPS) / FPS; iC = int(round(t3 * FPS)); N = iC + len(C["pel"]); vp = lambda c, i, j: (c["pel"][j] - c["pel"][i]) / ((j - i) / FPS)
    o = {"q": {}, "pel": np.zeros((N, 3))}; o["pel"][:nA] = A["pel"]; o["pel"][iC:] = C["pel"]; tt = np.arange(nA, iC) / FPS
    from scipy.interpolate import CubicHermiteSpline as H
    v1 = (p2 - a) / (t2 - t0) * [1, 0, 1] + [0, -.25, 0]; v2 = (C["pel"][0] - p1) / (t3 - t1) * [1, 0, 1]; o["pel"][nA:iC] = H([t0, t1, t2, t3], [a, p1, p2, C["pel"][0]], [vp(A, -5, -1), v1, v2, vp(C, 0, 4)])(tt)
    # articulación por articulación (respecto al hueso padre): así ninguna pierna se retuerce al pasar de una postura a otra
    pad = {h: AT.N[AT.par[AT.nom[h]]]['name'] for h in HUESOS}; loc = lambda rot, h: rot[h] if h == "pelvis" else rot[pad[h]].inv() * rot[h]
    Ps = [{h: R.from_matrix(m) for h, m in P.items()} for P in (P1, P2)]; w_ = lambda q, i, j: (q[j] * q[i].inv()).as_rotvec() / ((j - i) / FPS); L = {}
    for h in HUESOS:
        qa, qc = loc(A["rot"], h), loc(C["rot"], h); q = np.zeros((N, 4)); q[:nA] = qa.as_quat(); q[iC:] = qc.as_quat(); ka = nA - 5
        q[ka + 1:iC] = curva([(ka / FPS, qa[ka], w_(qa, ka - 4, ka)), (t1, loc(Ps[0], h), None), (t2, loc(Ps[1], h), None), (t3, qc[0], w_(qc, 0, 4))])(np.arange(ka + 1, iC) / FPS); L[h] = R.from_quat(q)
    o["rot"] = {}; del o["q"]
    for h in HUESOS: o["rot"][h] = L[h] if h == "pelvis" else o["rot"][pad[h]] * L[h]
    o["marcas"] = {"A": nA, "golpe": int(t1 * FPS + .5), "C": iC}; o["x"] = np.array(x); return o

def asienta(c, k0, s=2.5):
    """La parte más baja del cuerpo toca el suelo: ni vuela ni se hunde mientras rueda."""
    for _ in range(3):
        T = np.min(list(minimos(c).values()), axis=0); n = len(T); w = s5((np.arange(n) - k0) / 8.); c["pel"][:, 1] -= gaussian_filter1d(T, s) * w
    T = np.min(list(minimos(c).values()), axis=0); c["pel"][:, 1] += cubre(np.maximum(-T, 0), 3, 2.)

def acaba(c, sal, ev_, fuente, de_pie, dedos):
    """Remate común: apoyos de los pies, hombros, camiseta y codos libres, dedos, comprobación y archivo (y su espejo)."""
    n = len(c["pel"])
    for h in HUESOS:
        q = c["rot"][h].as_quat()
        for i in range(1, n):
            if q[i] @ q[i - 1] < 0: q[i] = -q[i]
        c["rot"][h] = R.from_quat(nrm(gaussian_filter1d(q, 1.3, axis=0)))
    c["dedos"] = np.round(np.stack([np.interp(np.arange(n) / FPS, [d[0] for d in dedos], [d[i] for d in dedos]) for i in (1, 2)], 1), 3).tolist(); c.setdefault("palma", np.zeros((n, 2)))
    y = minimos(c); print("pasos", n, "dura", round(n / FPS, 2), "marcas s", {a: round(v / FPS, 2) for a, v in c["marcas"].items()}, "pies", {s: [(round(a / 60, 2), round(b / 60, 2)) for a, b in v] for s, v in ev_.items()})
    print("lo más hundido por parte", {g: (round(float(v.min()), 3), int(v.argmin())) for g, v in y.items()}); T = np.min(list(y.values()), axis=0); print("hueco máx", T.max().round(3), "en", int(T.argmax()))
    for c_, ruta in zip((c, espejo(c)), sal): ce.saca(c_, ruta, {"dedos": c_["dedos"], "rumbo_fin": float(ce.rumbo(c_, n - 1)), "de_pie": round(de_pie / FPS, 3), "fuente": fuente})

def apoyos(c, libre0, libre1, y=None):
    """Cuándo está plantado cada pie, fuera del tramo en que rueda."""
    n = len(c["pel"]); k = np.arange(n); y = minimos(c); ev = {}
    for s in "lr":
        v = np.linalg.norm(np.gradient(gaussian_filter1d(donde(c, 'foot_' + s), 1.5, axis=0), axis=0)[:, [0, 2]], axis=1) * FPS
        ev[s] = tramos_q((v < np.where(k > libre1, 1.0, .75)) & (y['pie_' + s] < np.where(k > libre1, .06, .07)) & ((k < libre0) | (k > libre1)), 5)
    return ev

def de_pie(c, F):
    """La toma recoge los dos pies con dos pasitos al levantarse. Aquí el pie delantero se queda donde pisó, el cuerpo avanza sobre él y solo el de atrás da un paso."""
    n = len(c["pel"]); P = donde(c, 'foot_r'); k = np.arange(n); k0 = F(42.5); d = (P[F(45)] - P[n - 1]) * [.7, 0, .7]; c["pel"] += d * s5((k - F(46)) / (F(61) - F(46)))[:, None]
    print("pie delantero plantado desde", round(k0 / FPS, 2), "avanza", d.round(2)); return k0, n - 1

if __name__ == "__main__":
    D, *sal = sys.argv[1:]; base = sal[0] == 'normal'; sal = sal[-2:]; c = monta_normal(D) if base else monta(D); m = c["marcas"]; n = len(c["pel"]); F = lambda f: int(m["C"] + np.searchsorted(c['x'], f)); lib = m["golpe"] - 2 if base else m["C"] + 3
    if not base: inclina(c, m["A"] / FPS + .02, [(0, 0), (.12, 9), (.28, 6), (m["A"] / FPS, V("LAD", 36))])
    asienta(c, m["A"] - 14); ev = apoyos(c, lib, F(40))
    ev['r'] = [e for e in ev['r'] if e[0] < lib] + [de_pie(c, F)]
    if base: ev['l'] = [e for e in ev['l'] if e[1] < 12 or e[0] > lib] + [(m['A'] - 8, m['golpe'] - 2)]; ev['l'].sort()      # el pie de fuera aguanta mientras se sienta
    pies(c, ev); tobillos(c); kk = np.arange(n); lat = R.from_euler('y', ce.rumbo(c, n - 1)).apply([1., 0, 0]); pies(c, ev, {'l': lat * (.10 * s5((kk - F(51)) / 12.))[:, None], 'r': np.zeros((n, 3))}); asienta(c, 8); pies(c, ev)
    T = np.min(list(minimos(c).values()), axis=0); c["pel"][:, 1] += cubre(np.maximum(-T, 0), 3, 2.)
    escapula(c); separa(c); manos_fuera(c); munecas(c); t0 = m["C"] / FPS
    acaba(c, sal, ev, "CMU mocap 141_33 y 128_11, mocap.cs.cmu.edu", F(54), [(0, .42, .46), (t0 - .3, .2, .15), (t0 + .1, .3, .12), (F(38) / 60, .4, .4), (n / 60, .46, .46)])
