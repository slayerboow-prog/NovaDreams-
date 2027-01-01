# turno de control: coge cualquier zona construida que no tenga control al día. uso: final2.sh zona...   (se pueden lanzar dos a la vez)
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; A=copia/freerun/assets/barcelona
while :; do z=; queda=; for k in "$@"; do [ -f ${k}g/final ] && [ ${k}g/final -nt ${k}g/listo ] && [ -f ${k}g/listo ] && continue; queda=1; [ -f ${k}g/listo ] || continue; mkdir ${k}g/cogida 2>/dev/null || continue; z=$k; break; done
[ -n "$queda" ] || break; [ -n "$z" ] || { sleep 20; continue; }; d=$(date +%s); rm -f ${z}g/final
v/bin/python -I tubo/orilla.py salida_$z/malla.npz $A/$z > ${z}g/orilla.txt 2>&1; bash baja.sh $z > baja_$z.log 2>&1
(exec 9> importa.lock; flock 9; cd copia/freerun; timeout 900 $(ls $S/godot/Godot*x86_64) --headless --import > $S/imp_f_$z.txt 2>&1)
[ -f ${z}g/junta ] && [ ${z}g/junta -nt ${z}g/listo ] || { bash junta.sh $z > junta_$z.log 2>&1 && date > ${z}g/junta; }
v/bin/python py/mete_bot.py $z > /dev/null 2>&1; bash capauto.sh $z > cap_$z.log 2>&1; rm -f cal_$z.txt; bash cal2.sh $z
date > ${z}g/final; rmdir ${z}g/cogida; echo "$(date +%T) $(( $(date +%s)-d ))s $(grep == cal_$z.txt) | $(grep MAL cal_$z.txt | sed 's/  MAL *//' | tr '\n' ';')" >> final.txt; done; echo "$(date +%T) TURNO ACABADO" >> final.txt
