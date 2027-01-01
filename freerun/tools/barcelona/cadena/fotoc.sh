# foto.sh zona nombre "x,y,z,tx,ty,tz|sitio"  (varias a la vez desde fuera)
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; timeout 172 xvfb-run -a $(ls godot/Godot*x86_64) --path copia/freerun --rendering-driver opengl3 --audio-driver Dummy --resolution ${RES:-960x540} --fixed-fps 60 res://pruebas_bcn/cal.tscn -- "$3" $2 $1 2>&1 | grep -E "^EIX|SCRIPT ERROR|SHADER ERR" | cut -c1-150
