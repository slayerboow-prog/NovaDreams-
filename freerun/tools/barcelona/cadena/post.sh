# tras cambiar el mobiliario de una zona: datos de sector, sombras y red de peatones. uso: post.sh zona
S=/tmp/claude-0/s/230363906054/scratchpad; case "$1" in torre|cura|apa|zorra|salto|nac|drag|locos|mata|acq|zenia|europa|mosca|capitan|siesta|salinas|azul|campo|mil|altos|torretas|laguna|balcones|esta) export CARACTER=costa;; esac; cd $S; N=$1; export N; W=${N}g; rm -f $W/post; A=copia/freerun/assets/barcelona/$N; G=$(ls $S/godot/Godot*x86_64)
[ "$2" = ya ] || bash mob.sh $N
(cd copia/freerun; timeout 600 $G --headless res://tools/barcelona/cocina.tscn -- --lugar=$N 2>&1 | grep -E "sectores|SCRIPT" )
ls $A/b_*_luz.png | sed -E 's/.*b_(-?[0-9]+)_(-?[0-9]+)_luz.png/\1,\2/' | xargs -P2 -I{} sh -c 'v/bin/python -W ignore tubo/sombras.py copia/freerun/assets/barcelona/$N copia/freerun/pruebas_bcn/huellas_$N.json {} salida_$N/terreno.npz 2>&1 | tail -1' | tail -1
v/bin/python -W ignore tubo/sombras.py copia/freerun/assets/barcelona/$N copia/freerun/pruebas_bcn/huellas_$N.json | tail -1
date > $W/post
