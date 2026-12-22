# Muestra de acabado · Ruinas Olvidadas (nivel 2)

Plaza de la ciudad antigua con el acabado propuesto, dentro del juego real. No es el bloque 1 ni forma parte del
juego publicado: la escena vive en `tests/` (excluida de la exportación).

1. `descargar.py` baja texturas, plantas y objetos escaneados de Poly Haven (en la carpeta desde la que se ejecuta; el cielo es `kloofendal_48d_partly_cloudy_puresky` 2K, guardado como `sky.hdr`).
2. `blender -b --python cartas.py -- <mod> <cards> <celdas>` convierte las plantas en cartas de hojas.
3. `texturas.py <descargas> <cards> <plaza>/tex` empaqueta las texturas.
4. `blender -b --factory-startup --python escena.py -- <mod> <sky.hdr> <plaza> 48` construye la plaza y hornea la luz del cielo.
5. `godot res://tests/muestra_ruinas/juego.tscn -- --data=<plaza> --out=<capturas> --solo=puente,carrera,mortal,valla,hud,video`

Los datos generados (unos 60 MB) no se guardan en el repositorio.

Créditos: texturas, plantas, rocas, objetos y cielo de Poly Haven (polyhaven.com), licencia CC0.
