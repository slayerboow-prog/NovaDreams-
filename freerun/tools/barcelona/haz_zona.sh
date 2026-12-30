# uso: haz_zona.sh nombre lat0 lon0 lat1 lon1 ancho      -> assets/barcelona/<nombre>
set -e; S=/tmp/claude-0/s/230363906054/scratchpad; P=$S/copia/freerun; cd $S; N=$1; A=$P/assets/barcelona/$N; mkdir -p salida_$N glb_$N "$A"
v/bin/python tubo/distrito.py osm/$N.json mdt_$N.tif salida_$N $2 $3 $4 $5 $6 osm/${N}_comercios.json copia/freerun/assets/fonts/BarlowCondensed-600.woff2 osm/horizonte.json osm/sagrada.json > $N.log 2>&1 || (tail -6 $N.log | cut -c1-300; exit 1)
rm -f "${S:?}"/glb_$N/*.glb; v/bin/python tubo/a_glb.py salida_$N/malla.npz glb_$N 2>&1 | grep -E "exportados|Error"
rm -f "${A:?}"/*.glb "${A:?}"/*.json "${A:?}"/*.gz; rm -f "${A:?}"/*.scn "${A:?}"/*.glb.import; T=$P/_paso_$N; mkdir -p "$T"; cp glb_$N/*.glb "$T"/; cp salida_$N/s_*.json salida_$N/distrito.json salida_$N/mapa_*.png "$A"/
for f in "$A"/*.json; do gzip -9 -n -c "$f" > "$f.gz"; done; cp salida_$N/huellas.json $P/pruebas_bcn/huellas_$N.json
# solo se importa lo nuevo, en un proyecto mínimo aparte: varias zonas a la vez no se pisan
M=$S/imp_$N; rm -rf "${M:?}"; mkdir -p $M; mv "$T"/*.glb $M/; rmdir "$T"; printf '[application]\nconfig/name="p"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > $M/project.godot
(cd $M; timeout 100 $S/godot/Godot*x86_64 --headless --import > $S/imp_$N.log 2>&1); for g in $M/*.glb; do b=$(basename $g .glb); f=$(ls $M/.godot/imported/$b.glb-*.scn); cp "$f" "$A/$b.scn"; done; echo "$N: $(ls "$A"/*.scn | wc -l) modelos, $(du -sh "$A" | cut -f1)"
