# mapas de sol, luz y focos con compresión visualmente sin pérdida (webp 0.9); las alturas se quedan exactas
A=$1; for f in $A/b_*_sol.png.import $A/b_*_luz.png.import $A/b_*_focos.png.import $A/mapa_sol.png.import $A/mapa_luz.png.import $A/mapa_focos.png.import; do sed -i 's/^compress\/mode=.*/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.9/' $f; done
