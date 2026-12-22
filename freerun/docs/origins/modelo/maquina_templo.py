"""Modelo lógico del Templo de los Siete Sellos.

Recorre TODOS los estados posibles de la máquina y comprueba que siempre se puede terminar,
que ningún mando sobra y qué sellos y reliquias dependen de qué. Uso: python3 maquina_templo.py

Estado: lugar, agua (a qué canal va), eje (altura), anillos (giro), arena, óculo, luz, sellos, reliquias.
"""
from collections import deque, defaultdict
from itertools import count
import sys

AGUA = ["-", "Balanza", "Reloj", "Torre"]          # una sola corriente: alimenta una cosa cada vez
EJE = [-17, 0, 12]
LUZ = ["-", "Garganta", "Vuelo", "Trazo"]
RING = {-17: "Fondo", 0: "Anillo I", 12: "Anillo II"}
S = dict(lugar=0, agua=1, eje=2, giro=3, arena=4, oculo=5, luz=6, sellos=7, rel=8)


def start(lugar="Vestibulo"):
    return (lugar, "-", 0, 0, 1, 0, "-", frozenset(), frozenset())


def moves(st, off=()):
    """Acciones posibles: (nombre, nuevo estado). off = mandos quitados, para ver si hacen falta."""
    p, ag, ej, gi, ar, oc, lu, se, re = st
    out = []

    def go(name, **k):
        v = dict(lugar=p, agua=ag, eje=ej, giro=gi, arena=ar, oculo=oc, luz=lu, sellos=se, rel=re)
        v.update(k)
        n = tuple(v[x] for x in S)
        if n != st:
            out.append((name, n))

    def rel(r):
        go("reliquia " + r, rel=re | {r})

    rings = ("Fondo", "Anillo I", "Anillo II", "Anillo III")
    if p == "Vestibulo":
        go("entrar al Pozo", lugar="Anillo I")
    if p == "Acueducto":
        go("bajar por las cornisas", lugar="Anillo II")
    if p == "Conducto":
        rel("Conducto")
        go("subir al Pozo", lugar="Anillo I")
    # --- moverse por el Pozo
    if p == "Anillo III":
        go("bajar", lugar="Anillo II")
        if lu == "Trazo":
            go("empezar el Trazo", lugar="7 Trazo")
    if p == "Anillo II":
        go("bajar", lugar="Anillo I")
        if gi == 1:
            go("puerta oeste", lugar="5 Vuelo")
        else:
            go("puerta este", lugar="6 Altura")
    if p == "Anillo I":
        go("puerta oeste", lugar="1 Salto")
        go("puerta este", lugar="2 Peso")
        go("salir", lugar="Vestibulo")
        if not ar:
            go("bajar", lugar="Fondo")
    if p == "Fondo":
        go("trepar por las cornisas", lugar="Anillo I")
        go("puerta oeste", lugar="3 Pared")
        go("puerta este", lugar="4 Pendulo")
    # --- mandos del Pozo: llave del agua (tras el sello 1), palanca del Eje (tras el 2), trinquete (tras 3 y 4)
    if p in rings and 1 in se and "agua" not in off:
        for a in AGUA:
            go("agua a " + a, agua=a)
    if p in rings and 2 in se and ag == "Balanza" and "eje" not in off:
        for e in EJE:
            if e == -17 and ar:
                continue
            go("mandar el Eje a %+d" % e, eje=e)
            if p == RING.get(ej):
                go("montar en el Eje a %+d" % e, eje=e, lugar=RING[e])
    if p in rings and {3, 4} <= se and ag == "Reloj" and "anillos" not in off:
        go("girar los anillos", giro=1 - gi)
    # --- salas
    if p == "1 Salto":
        go("volver", lugar="Anillo I")
        go("encender el aljibe", sellos=se | {1}, agua="Balanza" if 1 not in se else ag)
    if p == "2 Peso":
        go("volver", lugar="Anillo I")
        if ag == "Balanza":
            go("vaciar la arena y equilibrar", sellos=se | {2}, arena=0, eje=-17 if ar else ej,
               lugar="Fondo" if ar else p)
        if not ar and ej == 12:
            rel("Balanza")
    if p == "3 Pared":
        go("volver", lugar="Fondo")
        if ej == -17:
            go("paneles bajos", sellos=se | {3})
        if ej == 0:
            go("paneles altos: salir arriba", lugar="Anillo I")
        if lu == "Garganta" and "luz" not in off:
            rel("Garganta")
    if p == "4 Pendulo":
        go("volver", lugar="Fondo")
        if ag == "Reloj":
            go("cruzar montando los pendulos", sellos=se | {4})
        if ag != "Reloj":
            rel("Pesas")
    if p == "5 Vuelo":
        go("volver", lugar="Anillo II")
        if ej != 12:
            go("barras altas", sellos=se | {5}, oculo=1)
        if lu == "Vuelo" and "luz" not in off:
            rel("Vuelo")
    if p == "6 Altura":
        go("volver", lugar="Anillo II")
        if oc and ag == "Torre":
            go("subir con la luz", sellos=se | {6})
        if 6 in se:
            go("salir arriba", lugar="Anillo III")
            if "luz" not in off:
                for l in LUZ[1:]:
                    go("espejos a " + l, luz=l)
    if p == "7 Trazo":
        go("volver", lugar="Anillo III")
        go("trazo con agua en " + ag, sellos=se | {7})
    if len(se) == 7 and p in rings:
        go("bajar al Corazon", lugar="Corazon")
    return out


def explore(starts, off=()):
    par = {s: None for s in starts}
    q = deque(starts)
    back = defaultdict(list)
    while q:
        s = q.popleft()
        for n, t in moves(s, off):
            back[t].append(s)
            if t not in par:
                par[t] = (s, n)
                q.append(t)
    return par, back


def path(par, s):
    r = []
    while par[s]:
        s, n = par[s]
        r.append(n)
    return r[::-1]


if __name__ == "__main__":
    ok = True
    entradas = ["Vestibulo", "Acueducto", "Conducto"]
    par, back = explore([start(e) for e in entradas])
    fin = [s for s in par if s[0] == "Corazon"]
    good, q = set(fin), deque(fin)
    while q:
        for b in back[q.popleft()]:
            if b not in good:
                good.add(b)
                q.append(b)
    print("Estados posibles:", len(par))
    print("Estados sin salida:", len(par) - len(good))
    ok &= len(par) == len(good) and bool(fin)
    for e in entradas:
        p2, _ = explore([start(e)])
        best = next(s for s in p2 if s[0] == "Corazon")
        r = path(p2, best)
        print("\nCamino mas corto desde %s (%d decisiones):" % (e, len(r)))
        print("  " + " > ".join(r))
    print("\nSin este mando no se termina:")
    for m in ("agua", "eje", "anillos", "luz"):
        p2, _ = explore([start()], (m,))
        t = any(s[0] == "Corazon" for s in p2)
        print("  %-8s %s" % (m, "NO HACE FALTA" if t else "correcto"))
        ok &= not t
    rel = set().union(*(s[8] for s in par))
    full = [s for s in fin if len(s[8]) == len(rel)]
    print("\nReliquias alcanzables antes del final:", sorted(rel), "| todas en una partida:", bool(full))
    ok &= bool(full)
    # ordenes distintos en que se pueden ganar los sellos
    lst = defaultdict(set)
    for s in par:
        for _, t in moves(s):
            d = t[7] - s[7]
            if d:
                lst[s[7]].add(next(iter(d)))
    def orders(x):
        return [[]] if len(x) == 7 else [[k] + o for k in sorted(lst[x]) for o in orders(x | {k})]
    os_ = orders(frozenset())
    print("Ordenes posibles de los sellos:", [" ".join(map(str, o)) for o in os_])
    print("\n" + ("CORRECTO" if ok else "FALLO"))
    sys.exit(0 if ok else 1)
