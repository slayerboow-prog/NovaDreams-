# aligera los modelos de una zona ya montada (una sola vez; la marca es el fichero .ligera)
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; N=$1; A=copia/freerun/assets/barcelona/$N; W=pesop_$N; [ -f ${N}g/ligera ] && [ ${N}g/ligera -nt ${N}g/todo ] && exit 0
rm -rf "${W:?}"; mkdir -p $W/ent $W/sal; cp pesop/project.godot $W/; cp aligera.gd $W/; cp $A/*.scn $W/ent/; timeout 170 xvfb-run -a $(ls godot/Godot*x86_64) --rendering-driver opengl3 --path $W --script res://aligera.gd 2>&1 | grep -E "ALIGERA|MAL|SCRIPT" | sed "s/^/$N /"
[ $(ls $W/sal | wc -l) = $(ls $W/ent | wc -l) ] && cp $W/sal/*.scn $A/ && date > ${N}g/ligera; rm -rf "${W:?}"
