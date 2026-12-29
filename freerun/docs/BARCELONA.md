# Barcelona · El Gòtic (mapa sobre datos reales)

## Fuentes (hay que citarlas siempre, también dentro del juego)
- Edificios, calles, árboles y murallas: **© OpenStreetMap contributors**, licencia ODbL 1.0 — https://www.openstreetmap.org/copyright
- Relieve: **MDT02 © Instituto Geográfico Nacional de España**, CC BY 4.0 — https://www.ign.es
- Perfil de montañas del horizonte: Terrain Tiles (AWS Open Data; Mapzen/Tilezen y sus fuentes) — https://registry.opendata.aws/terrain-tiles/
- Texturas, cielos y algunos modelos: **Poly Haven**, CC0 — https://polyhaven.com
La base de datos adaptada (`tools/barcelona/datos` y los ficheros que salen de ella) sigue siendo ODbL.

## Qué es real y qué no
- `real`: plantas, volúmenes, número de pisos, calles, árboles, murallas y desnivel. Las calles se ensanchan a propósito (×3 o más).
- `estimado`: 3,2 m por planta, fachadas, tejados sin dato, tiendas y rótulos.
- `parkour`, `interior`, `ambiente`: añadido para jugar.

## Qué hay para jugar
- 4 casas en construcción, 4 parques de parkour, 25 edificios con interior, cables, farolas, andamios y grúa.
- Las 4 casas en construcción sustituyen a edificios reales en su misma planta.
- Coche a medida (`tools/barcelona/avant.py`): familiar alemán de 2006 sin logotipos ni matrícula, modelado por código a partir de sus medidas. `a4` es el detallado (negro, en la plaza) y `a4b` el ligero, en 8 colores por las calles. Pintura, lunas, pilotos y piezas en `shaders/barcelona/coche_*.gdshader`.
- Interactivo (`bcn_interactivo.gd`): lo ligero se empuja; coches con alarma; toldos que rebotan; el resto suena, tiembla o suelta algo.
- Tienda: el tipo sale del comercio real más cercano de OSM; el nombre no se usa.

## Secretos (¡destripe!) — `bcn_secretos.gd`
1. Claustro de las 13 ocas: campanas del mar, de la montaña y de la ciudad, en ese orden.
2. Cámara del dragón: tres palancas de azotea en 75 s.
3. Escalera de luz a la aguja: repetir la serie de baldosas hasta cinco.
4. Huevo de Pascua: un mortal delante de las ocas.

## Estado
- Fuera de las exportaciones (`export_presets.cfg`) y sin botón en el menú: falta la versión ligera para iPhone.
- Tarde por defecto; noche con `BcnDistrito.noche = true` antes de entrar.

## Piezas
- `tools/barcelona/haz.sh`: rehace el mapa. `scripts/barcelona`: carga por sectores y modo. `tests/barcelona`: pruebas con el atleta.
- Se entra con `BcnRun.entrar(game)`; al salir vuelve la ciudad del juego.

Las fuentes se citan también dentro del mapa, en una línea muy pequeña durante unos segundos al entrar (`BcnRun._cita`).
