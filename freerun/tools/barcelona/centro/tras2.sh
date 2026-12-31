S=/tmp/claude-0/s/230363906054/scratchpad; cd $S/copia/freerun; G=$(ls $S/godot/Godot*x86_64); A=assets/barcelona/centro; date
timeout 900 $G --headless res://tools/barcelona/cocina.tscn -- --lugar=centro 2>&1 | grep -E "sectores|SCRIPT|at:" | head -4
timeout 900 $G --headless res://tools/barcelona/junta_bases.tscn -- --lugar=centro 2>&1 | grep -E "BASES|SCRIPT|at:" | head -4; ls $A/j_*.scn | wc -l; date
ls $A/b_*_luz.png | sed -E 's/.*b_(-?[0-9]+)_(-?[0-9]+)_luz.png/\1,\2/' | (cd $S; xargs -P3 -I{} sh -c 'v/bin/python -W ignore tubo/sombras.py copia/freerun/assets/barcelona/centro copia/freerun/pruebas_bcn/huellas_centro.json {} salida_centro/terreno.npz 2>&1 | tail -1') | tail -3
cd $S; v/bin/python -W ignore tubo/sombras.py copia/freerun/assets/barcelona/centro copia/freerun/pruebas_bcn/huellas_centro.json | tail -1; date
cd $S/copia/freerun; timeout 900 $G --headless --import 2>&1 | grep -E "SCRIPT ERROR|Parse" | head -3; timeout 900 $G --headless --fixed-fps 60 res://tools/barcelona/busca_caminos.tscn -- --lugar=centro 2>&1 | grep -E "CAMINOS|SCRIPT|at:" | head -4
du -sh $A; for e in scn bin png gz; do echo "$e $(find $A -name "*.$e" -printf '%s\n' | awk '{s+=$1}END{printf "%.0f MB",s/1e6}')"; done; find $A -name "*_det.scn" -printf '%s\n' | sort -n | tail -1; date
