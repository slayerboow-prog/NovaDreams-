#!/usr/bin/env bash
# Construye la VERSIÓN DE PRUEBAS para la web (dirección aparte; la estable no se toca).
# Se diferencia de la estable en tres cosas: se llama "Freerun PRUEBAS", la versión de la pausa
# dice PRUEBAS + commit, y no se conecta al servidor online.
# Trabaja sobre una copia: cambia export_presets.cfg y project.godot, no la ejecutes en el repositorio.
#   GODOT=<binario> tools/pruebas_web.sh <commit> <carpeta de salida>
set -euo pipefail
SHA="$1"; OUT="$(mkdir -p "$2" && cd "$2" && pwd)"
cd "$(dirname "$0")/.."
python3 - "$SHA" <<'P'
import re, sys
def cambia(p, a, b, n=1):
    s = open(p, encoding="utf-8").read()
    s2, k = re.subn(a, b, s, count=n, flags=re.S)
    if k != n: sys.exit("pruebas_web: no se encontró %s en %s" % (a, p))
    open(p, "w", encoding="utf-8").write(s2)
cambia("scripts/ui/game_ui.gd", r'const VERSION := "[^"]*"', 'const VERSION := "PRUEBAS %s"' % sys.argv[1][:7])
cambia("project.godot", r'config/name="[^"]*"', 'config/name="Freerun PRUEBAS"')
cambia("export_presets.cfg", r'(name="Web".*?custom_features=")[^"]*"', r'\1pruebas"')
P
timeout 900 "$GODOT" --headless --import
timeout 600 "$GODOT" --headless --export-release "Web" "$OUT/index.html"
timeout 300 "$GODOT" --headless --export-pack "Web PC" "$OUT/index_pc.pck"
timeout 300 "$GODOT" --headless --export-pack "Ruinas comun" "$OUT/ruinas.pck"
timeout 300 "$GODOT" --headless --export-pack "Ruinas tex movil" "$OUT/ruinas_tex_movil.pck"
timeout 300 "$GODOT" --headless --export-pack "Ruinas tex PC" "$OUT/ruinas_tex_pc.pck"
timeout 300 "$GODOT" --headless --export-pack "VOR" "$OUT/vor.pck"
test -s "$OUT/index.wasm" && test -s "$OUT/ruinas.pck" && test -s "$OUT/ruinas_tex_movil.pck" && test -s "$OUT/ruinas_tex_pc.pck" && test -s "$OUT/vor.pck"
python3 tools/web_ligera.py "$OUT"
python3 tools/patch_pwa.py "$OUT/index.service.worker.js"
