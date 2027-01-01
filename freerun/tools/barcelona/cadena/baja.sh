# rehace solo los apoyos de las fachadas y los datos cocinados. uso: baja.sh zona
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; z=$1; A=copia/freerun/assets/barcelona/$z; v/bin/python -W ignore tubo/bajantes.py $A topo/$z.pkl salida_$z/terreno.npz copia/freerun/pruebas_bcn/huellas_$z.json | tail -1 | cut -c1-200; v/bin/python -W ignore tubo/despeja.py $A topo/$z.pkl; (cd copia/freerun; timeout 300 $(ls $S/godot/Godot*x86_64) --headless res://tools/barcelona/cocina.tscn -- --lugar=$z 2>&1 | grep -E "sectores|SCRIPT")
v/bin/python estorbos.py $z > est_$z.txt 2>&1
