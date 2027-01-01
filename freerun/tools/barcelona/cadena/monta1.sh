N=$1; W=$2
# de lo generado a lo que lee el juego: glb (4 a la vez) -> scn, mapas de sol, datos cocinados, bases unidas
set -e; S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; P=$S/copia/freerun; A=$P/assets/barcelona/$N; mkdir -p $A glb_$N
G=$(ls godot/Godot*x86_64); G=$S/$G; date
N=$N W=$W v/bin/python - <<'P'
import json, os; N, W = os.environ['N'], os.environ['W']
m=json.load(open('/tmp/claude-0/s/230363906054/scratchpad/salida_'+N+'/distrito.json')); k=['%d_%d'%tuple(q) for q in m['sectores']]+['f_f']
for i in range(4): open('/tmp/claude-0/s/230363906054/scratchpad/'+W+'/sec%d'%i,'w').write(','.join(k[i::4]))
P
rm -f $S/glb_$N/*.glb; for i in 0 1 2 3; do v/bin/python tubo/a_glb.py salida_$N/malla.npz glb_$N $(cat $W/sec$i) > $W/glb$i.log 2>&1 & done; wait; grep -h "exportados\|Error" $W/glb?.log; date
rm -f $A/*; cp salida_$N/s_*.json salida_$N/distrito.json salida_$N/mapa_*.png $A/; [ -f salida_$N/mapa_color.jpg ] && cp salida_$N/mapa_color.jpg $A/; for q in salida_$N/b_*.png; do [ -f $q ] && cp $q $A/; done; ls $A/*.json | xargs -P4 -I{} sh -c 'gzip -9 -n -c "{}" > "{}.gz"'; cp salida_$N/huellas.json $P/pruebas_bcn/huellas_$N.json
for i in 0 1 2 3; do M=$S/imp_$N$i; rm -rf "${M:?}"; mkdir -p $M; for k in $(tr ',' ' ' < $W/sec$i); do for t in base det; do [ -f glb_$N/s_${k}_$t.glb ] && mv glb_$N/s_${k}_$t.glb $M/; done; done; printf '[application]\nconfig/name="p"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > $M/project.godot; (cd $M; HOME=$M timeout 900 $G --headless --import > $S/$W/imp$i.log 2>&1; for g in *.glb; do b=${g%.glb}; cp .godot/imported/$g-*.scn $A/$b.scn; done) & done; wait
date; ls $A/*.scn | wc -l; du -sh $A
