# todos los datos abiertos de una zona de la costa. uso: datos_costa.sh zona la0 lo0 la1 lo1
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; z=$1; shift; W=${z}g; mkdir -p $W; P="$S/v/bin/python"; G=$(python3 -c "a=[float(x) for x in '$*'.split()]; print(a[0]-.0012,a[1]-.0018,a[2]+.0012,a[3]+.0018)")
export TRABAJO=$S/ WMS="https://www.ign.es/wms-inspire/pnoa-ma?" CAPA=OI.OrthoimageCoverage
timeout 1500 $P -I py/baja_zona.py $z $* > $W/osm.txt 2>&1 &
timeout 1500 $P -I py/catastro.py osm/${z}_catastro.json $* > $W/cat.txt 2>&1 &
timeout 600 $P py/orto_zona2.py orto_$z.npz $G > $W/orto.txt 2>&1 &
timeout 600 $P py/orto_zona2.py orto_paseo_$z.npz $* .25 > $W/ortop.txt 2>&1 &
timeout 600 $P -I py/mdt_ign2.py $S/mdt_$z.tif $G > $W/mdt.txt 2>&1 &
wait
python3 - $z <<'P'
import json,sys
f='/tmp/claude-0/s/230363906054/scratchpad/osm/%s.json'%sys.argv[1]; d=json.load(open(f)); n=len(d['elements']); d['elements']=[e for e in d['elements'] if not(e['type']=='relation' and ('boundary' in e.get('tags',{}) or len(json.dumps(e))>400000))]; json.dump(d,open(f,'w')); print(n,len(d['elements']))
P
$P -I py/funde_catastro.py $z | tail -1; $P py/alt_catastro.py $z $*; $P -W ignore py/agua_foto.py orto_paseo_$z.npz $z; $P -W ignore py/palmeras.py orto_paseo_$z.npz $z | tail -1; date > $W/datos
