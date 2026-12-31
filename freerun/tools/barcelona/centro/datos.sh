# baja todo lo de una zona: OSM, comercios, relieve, alturas láser y foto aérea. uso: datos.sh nombre la0 lo0 la1 lo1 [paso relieve]
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; N=$1; W=${N}g; mkdir -p $W; M=$(python3 -c "print($2-.0012,$3-.0016,$4+.0012,$5+.0016)")
(timeout 900 v/bin/python -I py/baja_zona.py $N $2 $3 $4 $5 > $W/osm.txt 2>&1; python3 - $N <<'P'
import json,sys
n=sys.argv[1]; S='/tmp/claude-0/s/230363906054/scratchpad/osm/'; K={'building','building:part','leisure','natural','landuse','highway','man_made','amenity','tourism','historic','area','area:highway'}
def vale(e): t=e.get('tags',{}); return not(e['type']=='relation' and (t.get('type') in('boundary','route','route_master','network','public_transport') or 'boundary' in t or not(K&set(t))))
json.dump({'elements':[e for e in json.load(open(S+n+'.json'))['elements'] if vale(e)]},open(S+n+'_l.json','w'))
P
) & (timeout 900 v/bin/python -I py/mdt_zona.py $S/mdt_$N.tif $M ${6:-25} > $W/mdt.txt 2>&1) & (timeout 300 v/bin/python -I py/altura_zona.py alt_$N.npz $M > $W/alt.txt 2>&1; timeout 200 v/bin/python py/orto_zona.py orto_$N.npz $M .4 > $W/orto.txt 2>&1) & wait; echo FIN > $W/datos
