#!/usr/bin/env python3
"""Auditoría del catálogo de movimientos (scripts/core/move_library.gd).

Cruza cada entrada del catálogo con los movimientos que el controlador REAL del personaje
emitió (señal move_performed) durante las dos baterías de pruebas:
    tests/test_runner.gd       -> línea «MOVES_SEEN {...}»
    tests/acceptance_tricks.gd -> línea «MOVES_SEEN {...}»
y escribe docs/AUDITORIA_MOVIMIENTOS.md con el estado de cada movimiento según el
documento maestro:
    IMPLEMENTADO Y VALIDADO (pruebas)   estado "ok" y ejecutado por el personaje en las pruebas
    IMPLEMENTADO CON LIMITACIONES       estado "parcial" (comparte postura con su familia)
    IMPLEMENTADO SIN PRUEBA PROPIA      estado "ok" pero ningún nombre suyo salió en las pruebas
    NO IMPLEMENTADO                     estado "pendiente" y no se ejecuta
    DISCREPANCIA                        marcado "pendiente" pero el personaje sí lo ejecuta
Todos quedan además PENDIENTES DE VALIDACIÓN EN DISPOSITIVO (nivel 5) hasta que se prueben
en el iPhone.

Uso: python3 tools/move_audit.py <full.log> <acc.log> [salida.md]
"""
import json
import re
import sys
import unicodedata

LIB = "scripts/core/move_library.gd"

# Nombres que emite el juego para entradas del catálogo cuyo nombre no coincide literalmente
# (comprobado en el código: player_controller.gd, trick_system.gd, skill_library.gd).
ALIASES = {
    "Step Vault / Safety Vault": ["Step Vault", "Safety Vault"],
    "Kong Vault / Monkey / Cat Pass": ["Kong Vault"],
    "Reverse Vault / 360 Vault": ["Reverse Vault", "360 Vault"],
    "Precision Jump": ["Precision Jump", "Precision Landing", "Rail Precision"],
}


def norm(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", " ", s).strip()


def candidates(name):
    if name in ALIASES:
        return ALIASES[name]
    base = re.sub(r"\(.*?\)", "", name)
    parts = re.split(r"\s*/\s*|\s*·\s*|\s+y\s+", base)
    return [p.strip() for p in parts if p.strip()]


def seen_from(path):
    out = {}
    try:
        for line in open(path, encoding="utf-8", errors="ignore"):
            if line.startswith("MOVES_SEEN "):
                for k, v in json.loads(line[len("MOVES_SEEN "):]).items():
                    out[k] = out.get(k, 0) + int(v)
    except FileNotFoundError:
        pass
    return out


def main():
    full, acc = sys.argv[1], sys.argv[2]
    dst = sys.argv[3] if len(sys.argv) > 3 else "docs/AUDITORIA_MOVIMIENTOS.md"
    seen = seen_from(full)
    for k, v in seen_from(acc).items():
        seen[k] = seen.get(k, 0) + v
    nseen = {norm(k): k for k in seen}
    src = open(LIB, encoding="utf-8").read()
    moves = re.findall(r'\{"name": "([^"]+)", "cat": "([^"]+)", "lvl": (\d), "input": "([^"]*)", "status": "(\w+)"(?:, "note": "([^"]*)")?', src)
    rows = []
    for name, cat, lvl, inp, status, note in moves:
        hits = []
        for c in candidates(name):
            nc = norm(c)
            for ns, orig in nseen.items():
                if ns == nc or ns.startswith(nc + " ") or (len(nc) > 5 and nc in ns):
                    if orig not in hits:
                        hits.append(orig)
        n = sum(seen[h] for h in hits)
        if status == "ok":
            st = "IMPLEMENTADO Y VALIDADO (pruebas)" if n else "IMPLEMENTADO SIN PRUEBA PROPIA"
        elif status == "parcial":
            st = "IMPLEMENTADO CON LIMITACIONES"
        else:
            st = "DISCREPANCIA: se ejecuta" if n else "NO IMPLEMENTADO"
        rows.append((cat, name, status, st, n, hits, note))
    cats = []
    for r in rows:
        if r[0] not in cats:
            cats.append(r[0])
    count = {}
    for r in rows:
        count[r[3]] = count.get(r[3], 0) + 1
    L = ["# Auditoría de movimientos", "",
         "Generada por `tools/move_audit.py` a partir de las dos baterías de pruebas automáticas.",
         "«Ejecutado» = el controlador real del personaje emitió ese movimiento durante las pruebas",
         "(física, entradas y trayectoria reales; las pruebas comprueban además su resultado).", "",
         "**Ningún movimiento está validado en dispositivo**: todos siguen *pendientes de validación",
         "en el iPhone* (nivel 5 del catálogo) hasta que el jugador los confirme.", "",
         "## Resumen", ""]
    for k in ["IMPLEMENTADO Y VALIDADO (pruebas)", "IMPLEMENTADO SIN PRUEBA PROPIA", "IMPLEMENTADO CON LIMITACIONES",
              "DISCREPANCIA: se ejecuta", "NO IMPLEMENTADO"]:
        L.append(f"- {k}: **{count.get(k, 0)}**")
    L += ["", f"Movimientos distintos que el personaje ejecutó en las pruebas: {len(seen)}", ""]
    for c in cats:
        L += [f"## {c}", "", "| Movimiento | Catálogo | Estado auditado | Veces en pruebas | Nombres emitidos |", "|---|---|---|---|---|"]
        for r in rows:
            if r[0] != c:
                continue
            L.append(f"| {r[1]} | {r[2]} | {r[3]} | {r[4]} | {', '.join(r[5][:4])}{' …' if len(r[5]) > 4 else ''} |")
        L.append("")
    L += ["## Movimientos emitidos en las pruebas (todos)", "", ", ".join(f"{k} ({v})" for k, v in sorted(seen.items(), key=lambda x: -x[1])), ""]
    open(dst, "w", encoding="utf-8").write("\n".join(L))
    print("\n".join(L[:20]))


if __name__ == "__main__":
    main()
