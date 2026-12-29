#!/bin/bash
# Reconstruye el distrito desde OpenStreetMap. Uso: tools/barcelona/haz.sh [ancho de calle, 3 = triple] (desde freerun/)
# Hace falta Python 3.13 con: pip install shapely scipy numpy pillow mapbox_earcut bpy==5.2.6
set -e; T=tools/barcelona; O=$(mktemp -d); PY=${PYTHON:-python3}
gzip -dc $T/datos/gotic_osm.json.gz > $O/osm.json
$PY $T/distrito.py $O/osm.json $T/datos/gotic_mdt02.tif $O/salida 41.3828 2.1748 41.3848 2.1776 ${1:-3}
$PY $T/props.py $O/salida/props.npz
$PY $T/a_glb.py $O/salida/malla.npz $O/salida/glb; $PY $T/a_glb.py $O/salida/props.npz $O/salida/glb
cp $O/salida/glb/*.glb $O/salida/mapa_*.png $O/salida/*.json assets/barcelona/; mv assets/barcelona/huellas.json tests/barcelona/
