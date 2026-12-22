"""Comprueba el Templo ampliado: cantidades, sitio, rutas con los límites del atleta, máquina y tiempos."""
import math, sys
from collections import deque, defaultdict, Counter
from templo_datos import *
import maquina_templo as Q
mal = []; no = mal.append
S = {k: [] for k in SEC}; [S[e["sec"]].append(e) for e in EL]
# 1 · cantidades, nombres, y las nueve cosas pedidas en cada sala
C = Counter(e["cl"] for e in EL)
for k, (a, b) in META.items():
    if not a <= C[k] <= b: no("%s: %d fuera de %d-%d" % (CLASE[k], C[k], a, b))
for k, v in Counter(e["nom"] for e in EL).items():
    if v > 1: no("nombre repetido " + k)
for k, v in Counter(e["que"] for e in EL).items():
    if v > 1: no("actividad repetida " + k)
NUEVE = {}
for s in [k for k in SEC if k[0] == "S"]:
    r = {q[1]: q[2] for q in RUTAS if q[0] == s}; g = lambda f: next((e for e in S[s] if f(e)), None)
    NUEVE[s] = [r.get("P"), " y ".join(r[k] for k in ("A1", "A2") if k in r), g(lambda e: "p" in e["m"]), g(lambda e: e["cl"] == "Z" and "!" not in e["m"]), g(lambda e: "a" in e["m"]), g(lambda e: e["cl"] == "K" and "o" in e["m"]), g(lambda e: e["nom"].startswith("Reliquia")), g(lambda e: e["cl"] == "X" and "v" in e["m"]), CONEX.get(s)]
    if not all(NUEVE[s]) or len(r) != 3: no("%s: falta algo de las nueve cosas %s" % (s, NUEVE[s]))
# 2 · cada cosa dentro de su sector; sectores sin cortarse y dentro del edificio
def den(s, x, n, h, g=0.01): return any(b[0]-g <= x <= b[1]+g and b[2]-g <= n <= b[3]+g and b[4]-g <= h <= b[5]+g for b in SEC[s][1])
for e in EL:
    if not den(e["sec"], e["x"], e["n"], e["h"]): no("%s fuera de %s" % (e["id"], e["sec"]))
media = lambda h: 37 if h <= 12 else 30 if h <= 24 else 26 if h <= 34 else 16
cj = [(s, b) for s in SEC if s != "T" for b in SEC[s][1]]
for i, (s, b) in enumerate(cj):
    if max(abs(v) for v in b[:4]) > media(b[5]): no("%s se sale del edificio" % s)
    for q, d in cj[i+1:]:
        if q != s and b[0] < d[1] and d[0] < b[1] and b[2] < d[3] and d[2] < b[3] and b[4] < d[5] and d[4] < b[5]: no("%s corta %s" % (s, q))
CAMARAS = {"Conducto y Raíces": (-17, 17, -104, -72, -22, -18)}
for a, i in enumerate(EL):
    for b in EL[a+1:]:
        if i["sec"] == b["sec"] and math.dist((i["x"], i["n"], i["h"]), (b["x"], b["n"], b["h"])) < 1.5: no("%s encima de %s" % (i["id"], b["id"]))
# 3 · rutas paso a paso
LIM = dict(a=lambda d, h: d <= 14 and abs(h) <= 1, s=lambda d, h: h <= .6 and d <= (3.2 if h > -.5 else 4.1), p=lambda d, h: 1.5 <= d <= 3 and -.6 <= h <= .6, t=lambda d, h: 1.6 <= h <= 2.8 and 1.4 <= d <= 2.1,
           w=lambda d, h: 4.5 <= d <= 8 and -1.5 <= h <= .8, v=lambda d, h: d <= 2 and .3 <= h <= 1.35, c=lambda d, h: -3.6 <= h < 0 and d <= 3.4, b=lambda d, h: d <= 3 and abs(h) <= .4, m=lambda d, h: True)
LIM['x'] = LIM['w']
MOV = dict(x='pared', a="andar", s="salto", p="precisión", t="trepar", w="pared", v="vault", c="caer", b="barra", m="lo lleva el mecanismo")
CAM = []; EXENTAS = []
PLANOS = {'S3': ([-22,-14],[-34,20]), 'T': ([],[-30,30])}
def muro(s, a, b):
    xs, ns = PLANOS.get(s) or ([v for q in SEC[s][1] for v in q[:2]], [v for q in SEC[s][1] for v in q[2:4]])
    return abs(a[1]-b[1]) > abs(a[0]-b[0]) and min([abs(a[0]-v) for v in xs]+[9]) <= 1.3 or abs(a[0]-b[0]) > abs(a[1]-b[1]) and min([abs(a[1]-v) for v in ns]+[9]) <= 1.3
for s, k, nom, cond, ini, ps in RUTAS:
    p = [ini + ("",)]
    ps = " ".join(w for w in ps.split() if w[0] != "=")
    for i, q in enumerate(ps.split()):
        g, d, h = map(float, q[1:].split(",")); x, n, z = p[-1][:3]; w = (round(x + d*math.sin(math.radians(g)), 2), round(n + d*math.cos(math.radians(g)), 2), round(z + h, 2), q[0]); p.append(w)
        if not LIM[q[0]](d, h): no("%s paso %d %s: %s m, %s" % (nom, i+1, MOV[q[0]], d, h))
        if not den(s, *w[:3], g=0.3): no("%s paso %d se sale: %s" % (nom, i+1, w[:3]))
        if q[0] == "w" and not muro(s, p[-2], w): no("%s paso %d: no hay muro para correr en %s" % (nom, i+1, w[:3]))
        if q[0] == "x": EXENTAS.append((s, p[-2], w))
        if q[0] == "v" and i and ps.split()[i-1][0] == "v": no(nom + ": dos vaults sin carrera")
    CAM.append((s, k, nom, cond, p))
for e in EL:
    if e["sec"][0] == "S" and "!" in e["m"] and e["cl"] == "D" and ANCLA.get(e["id"]) != (e["sec"], "P"): no("%s no está en la ruta principal de su sala" % e["id"])
for q in RUTAS:
    if q[0][0] == "S" and q[1] == "P" and q[5].split()[-1][0] != "=": no("%s no llega a su sello" % q[2])
# 4 · la máquina: la de siempre, más atajos, espejos en cada planta y cuatro cuñas
A = dict(B="Balanza", R="Reloj", T="Torre"); LZ = dict(G="Garganta", V="Vuelo", T="Trazo")
def ok(c, st):
    for q in filter(None, c.split(",")):
        if q[0] == "s": r = int(q[1:]) in st[7]
        elif q == "cu=4": r = len(st[8]) == 4
        else:
            v = {"ag": st[1], "ej": st[2], "gi": st[3], "lu": st[6]}[q[:2]]; w = q.split("=")[1]; w = A[w] if q[:2] == "ag" else LZ[w] if q[:2] == "lu" else int(w); r = (v != w) if "!" in q else v == w
        if not r: return False
    return True
LUG = {"S1":"1 Salto","S2":"2 Peso","S3":"3 Pared","S4":"4 Pendulo","S5":"5 Vuelo","S6":"6 Altura","S7":"7 Trazo","C":"Cimientos","T":"Cubiertas"}
def lugar(e):
    if e["sec"] != "P": return LUG[e["sec"]]
    return "Vestibulo" if e["n"] < -13.5 else "Fondo" if e["h"] < -1 else "Anillo I" if e["h"] < 9 else "Anillo II" if e["h"] < 21 else "Anillo III"
CUN = {e["id"]: e for e in EL if "La Cuña" in e["nom"]}
def mueve(st, off=(), cunas=True):
    p, ag, ej, gi, ar, oc, lu, se, cu = st; L = lambda **k: tuple({**dict(zip(Q.S, st)), **k}[x] for x in Q.S)
    base = (p, ag, ej, gi, ar, oc, lu, se, frozenset())
    for n, t in Q.moves(base, off):
        if n.startswith("reliquia") or (n == "empezar el Trazo" and cunas and len(cu) < 4): continue
        yield n, t[:8] + (cu,)
    for a, b, c, _ in ATAJOS:
        if (p in (a, b)) and int(c[1]) in se: yield "atajo", L(lugar=b if p == a else a)
    if p == "Fondo" or p == "Cimientos": yield "cimientos", L(lugar="Cimientos" if p == "Fondo" else "Fondo")
    if p in ("Vestibulo", "Cubiertas"): yield "fachada", L(lugar="Cubiertas" if p == "Vestibulo" else "Vestibulo")
    if p == "Cubiertas": yield "bajar por el acueducto", L(lugar="Anillo II")
    if p == "Anillo II" : yield "trepar al anillo alto", L(lugar="Anillo III")
    if p.startswith(("Fondo", "Anillo")) and 6 in se and "luz" not in off:
        for l in Q.LUZ[1:]: yield "espejos", L(luz=l)
    if 6 in se:
        for i, e in CUN.items():
            if lugar(e) == p and i not in cu and ok(e["cond"], st): yield "cuña " + i, L(rel=cu | {i})
def recorre(ini, off=(), cunas=True):
    vis = {ini: None}; q = deque([ini]); atras = defaultdict(list)
    while q:
        s = q.popleft()
        for n, t in mueve(s, off, cunas):
            atras[t].append(s)
            if t not in vis: vis[t] = (s, n); q.append(t)
    return vis, atras
def maquina():
    V, B = {}, defaultdict(list)
    for e in ("Vestibulo", "Acueducto", "Conducto"):
        v, b = recorre(Q.start(e)); V.update(v)
        for k, l in b.items(): B[k] += l
    fin = [s for s in V if s[0] == "Corazon"]; bien = set(fin); q = deque(fin)
    while q:
        for b in B[q.popleft()]:
            if b not in bien: bien.add(b); q.append(b)
    print("Estados de la máquina: %d · sin salida: %d" % (len(V), len(V) - len(bien)))
    if len(V) != len(bien): no("hay estados sin salida: %s" % next(s for s in V if s not in bien).__repr__())
    for m in ("agua", "eje", "anillos", "luz"):
        v, _ = recorre(Q.start(), (m,))
        if any(s[0] == "Corazon" for s in v): no("sin el mando %s también se termina" % m)
    print("Quitando cualquiera de los cuatro mandos, el Templo no se acaba")
    pp = defaultdict(set); [pp[s[0]].add(s) for s in V]
    for e in EL:
        if e["cl"] == "F" and e["id"] == "F5": continue
        if not any(ok(e["cond"], s) and (lugar(e) != "Fondo" or not s[4] or "s2" in e["cond"]) for s in pp[lugar(e)]): no("%s %s: no se alcanza en ningún estado (%s en %s)" % (e["id"], e["nom"], e["cond"], lugar(e)))
    al = {(s[1], s[2], s[3], s[6]) for s in V if 6 in s[7] and "-" not in (s[1], s[6])}; print("Combinaciones de los cuatro mandos alcanzables: %d de 54" % len(al))
    if len(al) != 54: no("no se alcanzan las 54")
    f = next(s for s in V if s[0] == "Corazon"); r = []; s = f
    v, _ = recorre(Q.start()); s = next(x for x in v if x[0] == "Corazon")
    while v[s]: s, n = v[s]; r.append(n)
    print("Camino más corto: %d decisiones" % len(r)); return len(V), len(r)
combo = lambda e: len({q[:2] for q in e["cond"].split(",") if q[:2] in ("ag", "ej", "gi", "lu")})
# 5 · dificultad: lo obligatorio nunca pide nivel experto ni acrobacias
for e in EL:
    if "!" in e["m"] and (e["dif"] > (4 if e["cl"] == "F" else 3) or "acro" in e["mec"]): no("%s obligatorio demasiado difícil" % e["id"])
    if any(m not in MEC for m in e["mec"]): no("%s mecánica desconocida" % e["id"])
    if e["cl"] != "R" and e["cl"] != "M" and not e["pista"]: no("%s sin pista" % e["id"])
for m, d in MANDO.items():
    if any(s not in SEC for s in d): no(m)
# 6 · tiempos. Segundos sin fallos × intentos esperados por dificultad. Los puzles llevan aparte pensar
INT = {1: 1.2, 2: 1.6, 3: 2.3, 4: 3.4, 5: 5}
PENSAR = {1: 30, 2: 60, 3: 90, 4: 150}
def dura(e):
    if e["cl"] == "Z": return (e["t"] + PENSAR[e["dif"]]) / 60
    if e["cl"] == "R": return (e["t"] * INT[e["dif"]] + 5) / 60
    if e["cl"] == "X": return (e["t"] * INT[e["dif"]] * .6 + 60) / 60
    if e["cl"] == "K": return (e["t"] * INT[e["dif"]] + 15) / 60
    return e["t"] * INT[e["dif"]] / 60
# mirar, orientarse e ir de un sitio a otro, por sector (min): llegar por primera vez y volver con otra combinación
VER = dict(S1=(5,3), S2=(5,3), S3=(4,3), S4=(5,3), S5=(4,2), S6=(4,2), S7=(3,1), P=(6,5), C=(5,2), T=(4,2))
FR = dict(D=.6, M=.75, Z=.5, X=.35, K=.5, R=.5, F=1)   # parte de lo opcional que haría alguien en su primera partida
def tiempos(k=1.0):
    """k: cuánto más o menos que lo previsto se tarda en todo lo jugado"""
    h = defaultdict(float); p = defaultdict(float); t = defaultdict(float)
    for e in EL:
        d = dura(e) * k; o = "!" in e["m"]; t[e["cl"]] += d; h[e["cl"]] += d if o else 0; p[e["cl"]] += d if o else d * FR[e["cl"]]
    a = sum(v[0] for v in VER.values()); b = sum(v[1] for v in VER.values()); h["ver"] = a * .6 + b * .6; p["ver"] = a + b * .8; t["ver"] = a + b * 1.6
    return h, p, t
if __name__ == "__main__":
    print("Contenido:", " · ".join("%s %d" % (CLASE[k], C[k]) for k in META), "· total", len(EL))
    print("Rutas: %d, %d pasos dentro de los límites" % (len(CAM), sum(len(c[4]) - 1 for c in CAM)))
    maquina(); print("Con dos mandos o más: %d · con tres: %d · con cuatro: %d" % tuple(sum(combo(e) >= i for e in EL) for i in (2, 3, 4)))
    print("Cofres que piden 2 o 3 mandos:", [e["nom"] for e in EL if e["cl"] == "K" and combo(e) > 1])
    for k in (.7, 1, 1.35): print("tiempo ×%.2f  historia %.0f · primera %.0f · todo %.0f min" % ((k,) + tuple(sum(v.values()) for v in tiempos(k))))
    print({k: round(v) for k, v in tiempos()[1].items()}); print("dificultad", sorted(Counter(e["dif"] for e in EL).items())); print("mecánicas", Counter(MEC[m][1] for m in {x for e in EL for x in e["mec"]}))
    [print("  !", m) for m in mal]; print("FALLO: %d" % len(mal) if mal else "CORRECTO"); sys.exit(bool(mal))
