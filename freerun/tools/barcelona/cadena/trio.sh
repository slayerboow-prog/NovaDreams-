# un barrio entero, de los datos al juego, con las reglas de hoy. uso: trio.sh zona
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; z=$1; G=$(ls $S/godot/Godot*x86_64); A=copia/freerun/assets/barcelona/$z; mkdir -p ${z}g; rm -f ${z}g/{listo,br,busca,post}
sleep $((RANDOM%20)); while [ $(free -m | awk 'NR==2{print $7}') -lt 5500 ]; do sleep 20; done      # sin memoria de sobra no se empieza otra zona
p(){ echo "$(date +%T) $1" >> ${z}g/pasos; }; : > ${z}g/pasos
export BK=$S/bk_mob/$z-$(date +%H%M%S); mkdir -p $BK; p genera; [ -d fach_$z ] && TRABAJO=$S/ v/bin/python -I py/aceras_lee.py $z > ${z}g/aceras.txt 2>&1; if [ -n "$SIGUE" ]; then W=${z}g; rm -f $W/todo; touch $W/ini -d '2020-01-01'; bash monta1.sh $z $W > $W/m1.log 2>&1 && cp salida_$z/trafico.json $A/ && gzip -9 -k -n -f $A/trafico.json && bash monta2.sh $z $W > $W/m2.log 2>&1; echo FIN > $W/todo; bash aligera.sh $z > $W/al.log 2>&1; else bash una.sh $z; fi; [ -s salida_$z/malla.npz ] && [ salida_$z/malla.npz -nt ${z}g/ini ] || { p 'FALLO: no se ha generado'; exit 1; }; case $z in casc|arc2|born2) v/bin/python -W ignore tubo/aceras_bcn.py osm/${z}_l.json $A casco >> ${z}g/aceras.txt 2>&1;; eix|sagrada2|fabra2|pedrera|santpau|mj) v/bin/python -W ignore tubo/aceras_bcn.py osm/${z}_l.json $A >> ${z}g/aceras.txt 2>&1;; esac; v/bin/python -I tubo/orilla.py salida_$z/malla.npz $A >> ${z}g/orilla.txt 2>&1; p calles; bash pkl.sh $z
find $A -maxdepth 1 -name 's_*.json.gz' -delete; p mobiliario; bash post.sh $z > topo/p_$z.txt 2>&1
python3 - $z <<'P'
import json,glob,sys
for f in glob.glob('/tmp/claude-0/s/230363906054/scratchpad/copia/freerun/assets/barcelona/%s/s_*_*.json'%sys.argv[1]):
    d=json.load(open(f)); k=len(d['cajas']); d['cajas']=[c for c in d['cajas'] if min(c[4:7])>.004]
    if len(d['cajas'])!=k: json.dump(d,open(f,'w'),separators=(',',':'))
P
cd copia/freerun; timeout 300 $G --headless res://tools/barcelona/cocina.tscn -- --lugar=$z >/dev/null 2>&1
cd $S; p comprime; bash perd.sh $A; bash br.sh $z >> br.log 2>&1
exec 9> importa.lock; flock 9; cd copia/freerun; p importa; timeout 900 $G --headless --import > $S/imp_$z.txt 2>&1; flock -u 9
p caminos; timeout 900 $G --headless --fixed-fps 60 res://tools/barcelona/busca_caminos.tscn -- --lugar=$z 2>&1 | grep -E 'CAMINOS|SCRIPT' > $S/topo/g_$z.txt
cd $S; p busca; bash busca2.sh $z; cd copia/freerun; timeout 900 $G --path . --headless --fixed-fps 60 --audio-driver Dummy res://tools/barcelona/busca_botines.tscn -- --lugar=$z --out=$S/bo_$z.json > $S/bo_$z.log 2>&1
cd $S; p listo; date > ${z}g/listo
for k in 0 1 2 3; do d=/tmp/claude-0/s/230363906054/scratchpad/imp_$z$k; [ -f "$d/project.godot" ] && rm -rf "$d"; done; rm -rf "/tmp/claude-0/s/230363906054/scratchpad/glb_${z:?}"      # intermedios: se rehacen solos y llenan el disco
