# Barcelona · El Gòtic (mapa sobre datos reales)

## Fuentes (hay que citarlas siempre, también dentro del juego)
- Edificios, calles, árboles y murallas: **© OpenStreetMap contributors**, licencia ODbL 1.0 — https://www.openstreetmap.org/copyright
- Relieve: **MDT02 © Instituto Geográfico Nacional de España**, CC BY 4.0 — https://www.ign.es
- Texturas, cielo y algunos modelos: **Poly Haven**, CC0 — https://polyhaven.com
La base de datos adaptada (`tools/barcelona/datos` y los ficheros que salen de ella) sigue siendo ODbL.

## Qué es real y qué no
- `real`: plantas, volúmenes, número de pisos, calles, árboles, murallas y desnivel. Las calles se ensanchan a propósito (×3 o más).
- `estimado`: 3,2 m por planta, fachadas, tejados sin dato, tiendas y rótulos.
- `parkour`, `interior`, `ambiente`: añadido para jugar.

## Piezas
- `tools/barcelona/haz.sh`: rehace el mapa. `scripts/barcelona`: carga por sectores y modo. `tests/barcelona`: pruebas con el atleta.
- Se entra con `BcnRun.entrar(game)`; al salir vuelve la ciudad del juego.
