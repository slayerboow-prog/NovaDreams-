#!/usr/bin/env python3
"""Captura real -> ESQUELETO COMPLETO del atleta (pelvis, 3 vértebras, cuello, cabeza, clavículas, brazos,
manos, piernas, tobillos y punteras). No pasa por las pocas articulaciones del BodyRig.

Fuente: CMU Graphics Lab Motion Capture Database (http://mocap.cs.cmu.edu): se puede copiar, modificar e
incluir en productos comerciales; no se pueden revender las capturas sueltas.

1. leefbx.py (Blender) deja cada toma en un .npz con las matrices de los huesos.
2. Aquí: se calibra la pose en T de la captura con la del atleta, se copian las rotaciones, se montan los
   tramos (con mezcla y ritmo propios), se apoya la malla de verdad en el suelo y se fijan manos y pies.

Uso: cuerpo_entero.py carpeta_npz receta.json salida.json
"""
import json, struct, sys
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp
from scipy.ndimage import gaussian_filter1d

GLB = __file__.rsplit('/', 3)[0] + '/assets/characters/atleta.glb'
Y = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)          # Blender (z arriba) -> glTF (y arriba)
DE = {"pelvis": "hip", "spine_02": "abdomen", "spine_03": "chest", "neck_01": "neck", "Head": "head"}
for s in "lr":
    DE.update({f"clavicle_{s}": s + "Collar", f"upperarm_{s}": s + "Shldr", f"lowerarm_{s}": s + "ForeArm", f"hand_{s}": s + "Hand",
               f"thigh_{s}": s + "Thigh", f"calf_{s}": s + "Shin", f"foot_{s}": s + "Foot"})
HUESOS = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"] + [f"{b}_{s}" for s in "lr" for b in
          ("clavicle", "upperarm", "lowerarm", "hand", "thigh", "calf", "foot", "ball")]

def nrm(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)
def entre(a, b):
    """Giro mínimo que lleva a en b."""
    a, b = nrm(a), nrm(b); c = np.cross(a, b); s = np.linalg.norm(c)
    return np.eye(3) if s < 1e-8 else R.from_rotvec(c / s * np.arctan2(s, a @ b)).as_matrix()

class Atleta:
    def __init__(self):
        b = open(GLB, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]
        j = json.loads(b[20:20 + n]); bin_ = b[28 + n:]; N = j['nodes']
        par = {c: i for i, x in enumerate(N) for c in x.get('children', [])}
        def loc(i):
            x = N[i]; m = np.eye(4)
            m[:3, :3] = R.from_quat(x.get('rotation', [0, 0, 0, 1])).as_matrix() * np.array(x.get('scale', [1, 1, 1])); m[:3, 3] = x.get('translation', [0, 0, 0]); return m
        self.nom = {x.get('name'): i for i, x in enumerate(N)}; self.par = par; self.L = {i: loc(i) for i in range(len(N))}
        self.N = N
        def acc(k):
            a = j['accessors'][k]; v = j['bufferViews'][a['bufferView']]
            T = {5121: np.uint8, 5123: np.uint16, 5126: np.float32, 5125: np.uint32}[a['componentType']]; C = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
            o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0)
            if st and st != C * T().nbytes:
                r = np.lib.stride_tricks.as_strided(np.frombuffer(bin_, np.uint8, offset=o, count=st * (a['count'] - 1) + C * T().nbytes), (a['count'], C * T().nbytes), (st, 1)); return np.frombuffer(r.tobytes(), T).reshape(-1, C)
            return np.frombuffer(bin_, T, a['count'] * C, o).reshape(-1, C)
        self.piel = []
        for i, x in enumerate(N):
            if 'mesh' not in x or 'skin' not in x: continue
            m = j['meshes'][x['mesh']]
            if m['name'] not in ('piel', 'pantalon', 'zapatillas', 'pelo', 'camiseta'): continue
            sk = j['skins'][x['skin']]; ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
            for p in m['primitives']:
                A = p['attributes']; P = acc(A['POSITION']); J = [acc(A['JOINTS_0'])]; W = [acc(A['WEIGHTS_0'])]
                if 'JOINTS_1' in A: J.append(acc(A['JOINTS_1'])); W.append(acc(A['WEIGHTS_1']))
                J = np.hstack(J); W = np.hstack(W).astype(float); W = W / W.sum(1, keepdims=True); paso = max(1, len(P) // 2500)
                tela = np.array(['tela' in N[k]['name'] for k in sk['joints']]); suelta = (tela[J] * W).sum(1) > .3
                sel = [k for k in range(0, len(P), paso) if not suelta[k]]
                if sel: self.piel.append((m['name'], sk['joints'], ib, np.c_[P[sel], np.ones(len(sel))].astype(float), J[sel], W[sel]))
        self.orden = []
        def baja(i):
            self.orden.append(i); [baja(c) for c in N[i].get('children', [])]
        raiz = [i for i in range(len(N)) if i not in par]; [baja(i) for i in raiz]
        self.G0 = self.fk({}, None)
        self.r0 = {b: nrm(self.G0[self.nom[b]][:3, :3].T).T for b in HUESOS}; self.p0 = {b: self.G0[self.nom[b]][:3, 3] for b in HUESOS}
    def fk(self, rot, pel):
        """rot: hueso -> giro global; pel: posición global de la pelvis."""
        G = {}
        for i in self.orden:
            m = self.L[i]; p = self.par.get(i); g = m if p is None else G[p] @ m; b = self.N[i].get('name')
            if b in rot:
                g = g.copy(); g[:3, :3] = rot[b]
                if b == 'pelvis' and pel is not None: g[:3, 3] = pel
            G[i] = g
        return G
    def malla(self, G, solo=None):
        S = []
        for nm, js, ib, P, J, W in self.piel:
            if solo and nm not in solo: continue
            M = np.array([G[k] for k in js]) @ ib; S.append(np.einsum('vk,vkij,vj->vi', W, M[J], P)[:, :3])
        return np.vstack(S)

AT = Atleta()

def marco(d, h):
    """Base ortonormal con el hueso en el primer eje y la bisagra en el segundo."""
    d = nrm(d); h = nrm(h - d * (h * d).sum(-1, keepdims=True)); return np.stack([d, h, np.cross(d, h)], -1)

def reparte(a, b, t): return (a * R.from_rotvec((a.inv() * b).as_rotvec() * t))

class Toma:
    """Una captura llevada al esqueleto del atleta por anatomía, no copiando giros:
    - muslo y pantorrilla (brazo y antebrazo): dirección real del hueso + eje real de la rodilla (codo) de la toma,
      alineado con la bisagra del atleta. Así una rodilla solo puede doblarse como una rodilla.
    - pie: plano cuando la persona de la toma lo tenía plantado; cabeza: recta cuando estaba de pie."""
    def __init__(self, ruta):
        d = np.load(ruta); n = list(d['n']); M = d['M'].astype(float); q = n.index
        g = lambda b: Y @ nrm(M[:, q(b), :3, :3].transpose(0, 2, 1)).transpose(0, 2, 1)
        pos = lambda b: (M[:, q(b), :3, 3] @ Y.T)
        lar = np.median(np.linalg.norm(pos('lThigh') - pos('lShin'), axis=1) + np.linalg.norm(pos('lShin') - pos('lFoot'), axis=1))
        k = (np.linalg.norm(AT.p0['thigh_l'] - AT.p0['calf_l']) + np.linalg.norm(AT.p0['calf_l'] - AT.p0['foot_l'])) / lar
        P = {b: pos(b) * k for b in n}
        izq = P['lThigh'][0] - P['rThigh'][0]; giro = entre(np.array([izq[0], 0, izq[2]]), np.array([1., 0, 0]))      # la pose en T mira a +z
        self.P = P = {b: v @ giro.T for b, v in P.items()}
        D = {b: giro @ g(b) @ (giro @ g(b)[0]).T for b in n}          # giro de cada hueso desde la pose en T
        self.rot = {b: D[DE[b]] @ AT.r0[b] for b in ("pelvis", "spine_02", "spine_03", "clavicle_l", "clavicle_r")}
        self.rot['spine_01'] = reparte(R.from_matrix(D['hip']), R.from_matrix(D['abdomen']), .5).as_matrix() @ AT.r0['spine_01']
        self.bisagra = {}
        for s in "lr":
            for a, b, c, atras in (("thigh", "calf", "foot", -1.), ("upperarm", "lowerarm", "hand", 1.)):
                a, b, c = (f"{x}_{s}" for x in (a, b, c)); A, B, C = (P[DE[x]] for x in (a, b, c)); da, db = nrm(B - A), nrm(C - B)
                cr = np.cross(da, db); sen = np.linalg.norm(cr, axis=1); ok = sen > .35                                     # flexión > 20 grados
                if ok.sum() < 3: ok = sen >= np.sort(sen)[-max(3, len(sen) // 10)]      # tomas de pie y quietas: nunca dobla tanto; valen sus cuadros más doblados
                loc = np.einsum('kji,kj->ki', D[DE[a]], cr / (sen[:, None] + 1e-9)); eje = nrm(np.average(loc[ok], axis=0, weights=sen[ok]))      # el codo y la rodilla de la toma solo tienen un eje
                w = D[DE[a]] @ eje; self.bisagra[a] = float(np.degrees(np.arccos(np.clip((loc[ok] @ eje), -1, 1))).max())
                for h, dd, h2 in ((a, da, b), (b, db, c)):
                    d0 = AT.p0[h2] - AT.p0[h]; self.rot[h] = marco(dd, w) @ marco(d0, np.cross(nrm(d0), np.array([0, 0, atras]))).T @ AT.r0[h]
        alto = P['hip'][:, 1]; pie = alto > np.percentile(alto[1:], 60) * .95; pie[0] = False
        def nivela(X, cua):
            """Quita la inclinación media que tenía el hueso en los cuadros de referencia (deja su rumbo)."""
            u = nrm(np.mean(X[cua].transpose(0, 2, 1) @ np.array([0, 1., 0]), axis=0)); return X @ entre(np.array([0, 1., 0]), u)
        for s in "lr":
            f = P[s + 'Foot']; v = np.linalg.norm(np.gradient(f, axis=0), axis=1); v[0] = 9; f_ = f[:, 1] + v * 4; f_[0] = 9
            X = nivela(D[s + 'Foot'], np.argsort(f_)[:max(12, len(f) // 12)]); self.rot[f'foot_{s}'] = X @ AT.r0[f'foot_{s}']
            self.rot[f'ball_{s}'] = X @ AT.r0[f'ball_{s}']
            self.rot[f'hand_{s}'] = D[s + 'Hand'] @ entre(AT.p0[f'hand_{s}'] - AT.p0[f'lowerarm_{s}'], P[s + 'Hand'][0] - P[s + 'ForeArm'][0]) @ AT.r0[f'hand_{s}']
        tronco = D['chest']; X = D['head']; rel = tronco.transpose(0, 2, 1) @ X; er = nrm(P['neck'] - P['hip'])[:, 1] > .93; er[0] = False; er &= np.linalg.norm(np.gradient(P['hip'], axis=0), axis=1) * 30 < .7
        m = R.from_matrix(rel[er & pie] if (er & pie).any() else rel[1:]).mean().as_matrix(); self.cab = tronco @ (rel @ m.T)
        self.rot['Head'] = self.cab @ AT.r0['Head']
        self.rot['neck_01'] = reparte(R.from_matrix(tronco), R.from_matrix(self.cab), .45).as_matrix() @ AT.r0['neck_01']
        medio = (P['lThigh'] + P['rThigh']) / 2; off = (AT.p0['thigh_l'] + AT.p0['thigh_r']) / 2 - AT.p0['pelvis']
        self.pel = medio - (self.rot['pelvis'] @ AT.r0['pelvis'].T) @ off

def tramo(t, a, b, ritmo, fps=60.):
    """Fotogramas a..b a otro ritmo: `ritmo` = [[fotograma, velocidad], ...] interpolado."""
    x = [a]; rf, rv = zip(*ritmo)
    while x[-1] < b: x.append(x[-1] + 30. / fps * np.interp(x[-1], rf, rv))
    x = np.clip(np.array(x), a, b); i = np.arange(len(t.pel))
    rot = {}
    for h in HUESOS:
        v = R.from_matrix(t.rot[h]); rot[h] = Slerp(i, v)(x)
    from scipy.interpolate import CubicSpline
    return {"rot": rot, "pel": CubicSpline(i, t.pel)(x)}

def rumbo(c, k):
    """Hacia dónde mira la pelvis (o, tumbado, hacia los pies)."""
    f = c["rot"]["pelvis"][k].as_matrix() @ AT.r0['pelvis'].T
    v = f @ np.array([0, 0, 1.]); u = f @ np.array([0, 1., 0])
    d = v if abs(v[1]) < .7 else (-u if v[1] > 0 else u)
    return np.arctan2(d[0], d[2])

def une(c1, c2, m, gira=True):
    """Mezcla el final de c1 con el principio de c2 durante m pasos."""
    n1 = len(c1["pel"]); k = n1 - m
    if gira:
        g = R.from_euler('y', rumbo(c1, n1 - 1 - m // 2) - rumbo(c2, m // 2))
        c2 = {"rot": {h: g * v for h, v in c2["rot"].items()}, "pel": g.apply(c2["pel"])}
    d = c1["pel"][n1 - 1 - m // 2] - c2["pel"][m // 2]; c2["pel"] = c2["pel"] + d
    w = np.linspace(0, 1, m); w = w * w * w * (w * (w * 6 - 15) + 10); o = {"rot": {}}
    for h in HUESOS:
        a, b = c1["rot"][h][k:], c2["rot"][h][:m]
        o["rot"][h] = R.concatenate([c1["rot"][h][:k], a * R.from_rotvec((a.inv() * b).as_rotvec() * w[:, None]), c2["rot"][h][m:]])
    o["pel"] = np.vstack([c1["pel"][:k], c1["pel"][k:] * (1 - w[:, None]) + c2["pel"][:m] * w[:, None], c2["pel"][m:]])
    return o

def cuadro(c, k): return {h: c["rot"][h][k].as_matrix() for h in HUESOS}, c["pel"][k]

def bajo(c):
    return np.array([AT.malla(AT.fk(*cuadro(c, k)))[:, 1].min() for k in range(len(c["pel"]))])

def apoya(c, suave=3.):
    """La parte más baja de la malla descansa en y=0."""
    lo = bajo(c)
    s = gaussian_filter1d(lo, suave); s = np.minimum(s, lo + .012)
    c["pel"] = c["pel"].copy(); c["pel"][:, 1] -= s; return lo

def ik(rot, G, a, b, c, meta):
    """Dos huesos: lleva el extremo c a `meta` sin cambiar el plano del codo/rodilla."""
    pa, pb, pc = (G[AT.nom[x]][:3, 3] for x in (a, b, c)); l1, l2 = np.linalg.norm(pb - pa), np.linalg.norm(pc - pb)
    v = meta - pa; d = np.clip(np.linalg.norm(v), .05, (l1 + l2) * .999); u = nrm(v)
    pol = (pb - pa) - u * ((pb - pa) @ u)
    if np.linalg.norm(pol) < 1e-4: return
    pol = nrm(pol); x = (l1 * l1 - l2 * l2 + d * d) / (2 * d); nb = pa + u * x + pol * np.sqrt(max(l1 * l1 - x * x, 0))
    rot[a] = entre(pb - pa, nb - pa) @ rot[a]; rot[b] = entre(pc - pb, pa + u * d - nb) @ rot[b]

def fija(c, alto_pie=.13, alto_mano=.09, vel=.45, largo=7, funde=6):
    """Pie o mano que ya estaba casi quieto en el suelo: se clava (nada de patinar)."""
    n = len(c["pel"]); G = [AT.fk(*cuadro(c, k)) for k in range(n)]; info = {}; meta = {}
    for ex, a, b, h, al in [(e, *x) for e in "lr" for x in ((f"thigh_{e}", f"calf_{e}", f"foot_{e}", alto_pie), (f"upperarm_{e}", f"lowerarm_{e}", f"hand_{e}", alto_mano))]:
        P = np.array([g[AT.nom[h]][:3, 3] for g in G]); v = np.linalg.norm(np.gradient(gaussian_filter1d(P, 2, axis=0), axis=0), axis=1) * 60
        q = (v < vel) & (P[:, 1] < al); w = np.zeros(n); T = P.copy(); k = 0; tr = []
        while k < n:
            if q[k]:
                e = k
                while e + 1 < n and (q[e + 1] or (e + 3 < n and q[e + 3])): e += 1
                if e - k >= largo:
                    T[k:e + 1] = np.median(P[k:e + 1], axis=0) * np.array([1, 0, 1]) + P[k:e + 1] * np.array([0, 1, 0]); w[k:e + 1] = 1; tr.append((k, e))
                k = e + 1
            else: k += 1
        for (i0, e0) in tr:      # entra y sale en 6 pasos
            for z in range(1, funde + 1):
                if i0 - z >= 0 and w[i0 - z] == 0: T[i0 - z] = P[i0 - z] + (T[i0] - P[i0]) * (1 - z / (funde + 1)); w[i0 - z] = 1
                if e0 + z < n and w[e0 + z] == 0: T[e0 + z] = P[e0 + z] + (T[e0] - P[e0]) * (1 - z / (funde + 1)); w[e0 + z] = 1
        info[h] = tr; meta[h] = (a, b, T, w)
    for k in range(n):
        rot, p = cuadro(c, k)
        for h, (a, b, T, w) in meta.items():
            if w[k] > 0:
                fin = rot[h].copy(); ik(rot, AT.fk(rot, p), a, b, h, T[k]); rot[h] = fin
        for h in HUESOS: c["rot"].setdefault("_" + h, []).append(rot[h])
    for h in HUESOS: c["rot"][h] = R.from_matrix(np.array(c["rot"].pop("_" + h)))
    return info

def _s(x): x = np.clip(x, 0, 1); return x * x * x * (x * (x * 6 - 15) + 10)

def cabeza(c, w):
    """La cinta de la cabeza de la captura viene girada: la cabeza acompaña al tronco una parte."""
    q = c["rot"]["Head"]; tr = c["rot"]["spine_03"] * R.from_matrix(AT.r0["spine_03"].T @ AT.r0["Head"])
    c["rot"]["Head"] = q * R.from_rotvec((q.inv() * tr).as_rotvec() * w)
    q = c["rot"]["neck_01"]; me = c["rot"]["Head"] * R.from_matrix(AT.r0["Head"].T @ AT.r0["neck_01"]); tr = c["rot"]["spine_03"] * R.from_matrix(AT.r0["spine_03"].T @ AT.r0["neck_01"])
    c["rot"]["neck_01"] = tr * R.from_rotvec((tr.inv() * me).as_rotvec() * .5)

def palma(rot, G, s, abre, hacia=None):
    """Mano plana en el suelo, con los dedos hacia donde ya apuntaban (o hacia fuera del cuerpo)."""
    P = {x: G[AT.nom[f'{x}_01_{s}']][:3, 3] for x in ('middle', 'index', 'pinky')}; h = G[AT.nom['hand_' + s]][:3, 3]
    f = P['middle'] - h; n = np.cross(f, P['index'] - P['pinky']) * (1 if s == 'l' else -1); m0 = np.column_stack([nrm(f), nrm(n - f * (n @ f) / (f @ f)), np.zeros(3)]); m0[:, 2] = np.cross(m0[:, 0], m0[:, 1])
    a = f * np.array([1, 0, 1]); b = (h - G[AT.nom['lowerarm_' + s]][:3, 3]) * np.array([1, 0, 1]); a = nrm(nrm(a) + (nrm(b) if np.linalg.norm(b) > .05 else 0) * abre)
    if hacia is not None: a = nrm(np.array(hacia, float))
    a = nrm(a + np.array([0, -.04, 0])); y = np.array([0, -1., 0]); y = nrm(y - a * (y @ a)); m1 = np.column_stack([a, y, np.cross(a, y)])
    return m1 @ m0.T @ rot['hand_' + s]

def manos(c, ev):
    """Apoyos de manos: [lado, llega, desde, hasta, suelta] en segundos. La mano llega, se clava y despega."""
    n = len(c["pel"]); out = np.zeros((n, 2))
    for e in ev:
        s, t0, t1, t2, t3 = e[:5]; k0, k1, k2, k3 = (min(n - 1, round(t * 60)) for t in (t0, t1, t2, t3)); mueve = np.array(e[5]) if len(e) > 5 else np.zeros(2)
        km = (k1 + k2) // 2; G = AT.fk(*cuadro(c, k1 if len(e) == 6 else km)); g = G[AT.nom['middle_01_' + s]][:3, 3] * .5 + G[AT.nom['hand_' + s]][:3, 3] * .5
        rk, pk = cuadro(c, km); fijo = palma(rk, AT.fk(rk, pk), s, 1.5, e[6] if len(e) > 6 else None)
        f = rumbo(c, k1); F = R.from_euler('y', f).as_matrix(); g = g + F @ np.array([mueve[0], 0, mueve[1]])
        for k in range(k0, k3 + 1):
            w = _s((k - k0) / max(k1 - k0, 1)) if k < k1 else 1. if k <= k2 else 1 - _s((k - k2) / max(k3 - k2, 1))
            rot, p = cuadro(c, k); G = AT.fk(rot, p); q0 = R.from_matrix(rot['hand_' + s]); h = G[AT.nom['hand_' + s]][:3, 3]
            pl = fijo; eje = pl @ rot['hand_' + s].T @ (G[AT.nom['middle_01_' + s]][:3, 3] - h)
            meta = g - eje * np.array([.5, 0, .5]); meta[1] = .064
            ik(rot, G, f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}', h + (meta - h) * w)
            q1 = R.from_matrix(fijo); rot['hand_' + s] = (q0 * R.from_rotvec((q0.inv() * q1).as_rotvec() * w)).as_matrix()
            for h_ in (f'upperarm_{s}', f'lowerarm_{s}', f'hand_{s}'):
                v = c["rot"][h_].as_quat(); v[k] = R.from_matrix(rot[h_]).as_quat(); c["rot"][h_] = R.from_quat(v)
            out[k, 'lr'.index(s)] = max(out[k, 'lr'.index(s)], w)
    c["palma"] = out
    for s in "lr":      # funde las entradas y salidas de los apoyos
        for h in ("upperarm", "lowerarm", "hand"):
            q = c["rot"][f"{h}_{s}"].as_quat()
            for k in range(1, n):
                if q[k] @ q[k - 1] < 0: q[k] = -q[k]
            c["rot"][f"{h}_{s}"] = R.from_quat(nrm(gaussian_filter1d(q, 2.2, axis=0)))

def suaviza(c, s):
    for h in HUESOS:
        q = c["rot"][h].as_quat()
        for k in range(1, len(q)):
            if q[k] @ q[k - 1] < 0: q[k] = -q[k]
        c["rot"][h] = R.from_quat(nrm(gaussian_filter1d(q, s, axis=0)))
    c["pel"] = gaussian_filter1d(c["pel"], s, axis=0)

def saca(c, ruta, extra):
    """Giros locales respecto al padre + camino (cadera en planta) aparte, para que lo ande el jugador."""
    n = len(c["pel"]); cam = gaussian_filter1d(c["pel"][:, [0, 2]], 5, axis=0); cam -= cam[0]
    pad = {h: AT.N[AT.par[AT.nom[h]]]['name'] for h in HUESOS}; raiz = nrm(AT.G0[AT.nom['Root']][:3, :3].T).T
    q = []
    for h in HUESOS:
        P = R.from_matrix(raiz) if h == 'pelvis' else c["rot"][pad[h]]; v = (P.inv() * c["rot"][h]).as_quat()
        for k in range(1, n):
            if v[k] @ v[k - 1] < 0: v[k] = -v[k]
        q.append(v)
    q = np.array(q).transpose(1, 0, 2)
    p = c["pel"].copy(); p[:, 0] -= cam[:, 0] + c["pel"][0, 0]; p[:, 2] -= cam[:, 1] + c["pel"][0, 2]
    json.dump({"fps": 60, "huesos": HUESOS, "q": np.round(q.reshape(n, -1), 4).tolist(), "pelvis": np.round(p, 4).tolist(), "palma": np.round(c["palma"], 2).tolist(), "camino": np.round(cam, 4).tolist(), **extra}, open(ruta, 'w'), separators=(',', ':'))

if __name__ == "__main__":
    dirn, rec, sal = sys.argv[1:4]; rec = json.load(open(rec)); c = None
    for t in rec["tramos"]:
        x = tramo(Toma(f"{dirn}/{t['toma']}.npz"), t["de"], t["a"], t.get("ritmo", [[0, 1]]))
        if c is None:
            g = R.from_euler('y', -rumbo(x, 0)); c = {"rot": {h: g * v for h, v in x["rot"].items()}, "pel": g.apply(x["pel"])}
        else:
            apoya(c); apoya(x); c = une(c, x, t["mezcla"])
    suaviza(c, rec.get("suave", 1.2)); cabeza(c, rec.get("cabeza", 0.)); lo = apoya(c); manos(c, rec.get("manos", [])); lo = apoya(c); inf = fija(c); lo2 = apoya(c, 2.); manos(c, rec.get("manos", [])); lo3 = bajo(c); print("al final, punto más bajo por cuadro", lo3.min().round(3), lo3.max().round(3), "flota >3 cm:", int((lo3 > .03).sum()), "hundido >3 cm:", int((lo3 < -.03).sum()))
    n = len(c["pel"]); print("pasos", n, "dura", round(n / 60, 2), "corrige altura", lo.min().round(3), lo.max().round(3), "tras fijar", lo2.min().round(3), lo2.max().round(3))
    print("apoyos", {k: [(round(a / 60, 2), round(b / 60, 2)) for a, b in v] for k, v in inf.items()})
    v = {h: float(np.degrees(np.linalg.norm((c["rot"][h][:-1].inv() * c["rot"][h][1:]).as_rotvec(), axis=1).max() * 60)) for h in HUESOS}
    print("giro máx °/s", sorted(((round(x), h) for h, x in v.items()), reverse=True)[:5], "rumbo final", round(float(np.degrees(rumbo(c, n - 1)))))
    saca(c, sal, {"rumbo_fin": float(rumbo(c, n - 1)), "fuente": rec["fuente"], **rec.get("datos", {})})
