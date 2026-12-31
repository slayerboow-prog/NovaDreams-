# zona grande con calles reales, de los datos al juego. uso: SALIDA=lat,lon,lat,lon zona.sh nombre la0 lo0 la1 lo1   (los datos ya bajados con datos.sh)
S=/tmp/claude-0/s/230363906054/scratchpad; cd $S; N=$1; W=${N}g; mkdir -p $W salida_$N; rm -f $W/todo salida_$N/malla.npz; date > $W/ini
python3 py/municipal.py $N $2 $3 $4 $5 > $W/mun.txt
[ -s osm/${N}_bord.json ] || v/bin/python py/bordillos.py osm/${N}_bord.json $(python3 -c "print($2-.0002,$3-.0003,$4+.0002,$5+.0003)") > $W/bord.txt
BORD=osm/${N}_bord.json ORTO=orto_$N.npz VIALS=osm/${N}_municipal.json ALT=alt_$N.npz v/bin/python -W ignore -u centro/lanza.py $W/pila.txt tubo/distrito.py osm/${N}_l.json mdt_$N.tif salida_$N $2 $3 $4 $5 1 osm/${N}_comercios.json copia/freerun/assets/fonts/BarlowCondensed-600.woff2 osm/horizonte.json osm/sagrada.json > $W/gen.log 2>&1; date > $W/fin
A=copia/freerun/assets/barcelona/$N
[ -s salida_$N/malla.npz ] && bash monta1.sh $N $W > $W/m1.log 2>&1 && cp salida_$N/trafico.json $A/ && gzip -9 -k -n -f $A/trafico.json && bash monta2.sh $N $W > $W/m2.log 2>&1; echo FIN > $W/todo
