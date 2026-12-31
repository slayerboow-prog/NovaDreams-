# de lo generado a lo que lee el juego: glb (4 a la vez) -> scn, mapas de sol, datos cocinados, bases unidas
set -e; S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; P=$S/copia/freerun; A=$P/assets/barcelona/centro; mkdir -p $A glb_centro
G=$(ls godot/Godot*x86_64); G=$S/$G; date
v/bin/python - <<'P'
import json
m=json.load(open('/tmp/claude-0/s/230363906054/scratchpad/salida_centro/distrito.json')); k=['%d_%d'%tuple(q) for q in m['sectores']]+['f_f']
for i in range(4): open('/tmp/claude-0/s/230363906054/scratchpad/centro/sec%d'%i,'w').write(','.join(k[i::4]))
P
rm -f $S/glb_centro/*.glb; for i in 0 1 2 3; do v/bin/python tubo/a_glb.py salida_centro/malla.npz glb_centro $(cat centro/sec$i) > centro/glb$i.log 2>&1 & done; wait; grep -h "exportados\|Error" centro/glb?.log; date
rm -f $A/*; cp salida_centro/s_*.json salida_centro/distrito.json salida_centro/mapa_*.png salida_centro/b_*.png $A/; ls $A/*.json | xargs -P4 -I{} sh -c 'gzip -9 -n -c "{}" > "{}.gz"'; cp salida_centro/huellas.json $P/pruebas_bcn/huellas_centro.json
for i in 0 1 2 3; do M=$S/imp_centro$i; rm -rf "${M:?}"; mkdir -p $M; for k in $(tr ',' ' ' < centro/sec$i); do for t in base det; do [ -f glb_centro/s_${k}_$t.glb ] && mv glb_centro/s_${k}_$t.glb $M/; done; done; printf '[application]\nconfig/name="p"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > $M/project.godot; (cd $M; HOME=$M timeout 900 $G --headless --import > $S/centro/imp$i.log 2>&1; for g in *.glb; do b=${g%.glb}; cp .godot/imported/$g-*.scn $A/$b.scn; done) & done; wait
date; ls $A/*.scn | wc -l; du -sh $A
