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

## Parc del Fòrum (segundo lugar, en pruebas)

Se entra con `BcnRun.entrar(game, "forum")`. Datos en `assets/barcelona/forum/`; generador en `tools/barcelona/forum.py` (usa `nucleo.py` y `subsol.py`).

- **Real:** huellas de OpenStreetMap; relieve y alturas del modelo láser de 1 m del ICGC (2021-2023), calibrado con error de 6 cm (`calibra_icgc.py`). La placa fotovoltaica sale con su inclinación medida (30°).
- **Estimado:** fachadas, pretiles, barandillas, pilares y colores del pavimento.
- **Parkour añadido:** escenario, contenedores, campos de bloques, jaulas de barras, andamios, rampas para salir del agua.
- **Subsuelo añadido (capa `subsol`):** 8,4 km de galerías, 7 cisternas y 103 bocas con rampa de caracol y placa de salida. No es alcantarillado real.
- **Súper toboganes añadidos (`tools/barcelona/supertobo.py`):** bajan en espiral alrededor de una torre y siguen con curvas peraltadas, túneles, caídas, saltos con rampa, aceleradores, obstáculos y anillas; acaban en una piscina en alto con placa para bajar. Ahora hay dos (887 m desde la torre de 101 m y 900 m desde la de 53 m), más «La Placa» (106 m por la fotovoltaica, al mar) y dos colectores en el subsuelo (418 y 420 m). Se sube con una placa-ascensor al pie de cada torre.
- **Cómo se desliza:** `bcn_tobogan.gd` mantiene el SLIDE del atleta dentro del canal y lo lanza en los saltos; usa `_start_slide`, `_enter_air`, `state_time`, `jump_buffer` y `velocity` del jugador **sin modificar sus archivos**. Convendría que el jugador ofreciera un «deslizamiento largo» propio.
- **Mar:** se nada (estado SWIM del juego); `BcnDistrito` activa el agua solo donde hay mar.

Fuente añadida: Institut Cartogràfic i Geològic de Catalunya, CC BY 4.0 (se cita en pantalla junto a OpenStreetMap).

Pruebas del atleta en la última versión (piloto automático que esquiva con rayos): súper tobogán de 887 m completo en 80,7 s de juego, 0 golpes, sus 4 saltos y 111 de 140 anillas; el de 900 m en 84,5 s, 0 golpes, 2 saltos y 122 de 145; La Placa en 9,4 s sin golpes; colectores completos con 4 y 5 golpes. Entradas al mar 14 de 14; muros 0 dentro de edificios y 0 caídas en 100 carreras; sectores sin huecos en 802 puntos; ascensores 4 de 5 (el de La Placa deja al atleta sobre la pendiente y resbala). Pozos: baja andando 2 de 5 (se atasca a media rampa en los profundos); la placa de salida funciona. Sin probar en iPhone ni con mando real.

## Pase de gráficos (luz y texturas)

- Luz de día con más contraste: sol cálido más fuerte, luz ambiente más baja y fría, menos resplandor y menos niebla.
- Copa de los árboles redibujada a 1024 px (antes 512 con bordes en escalera).
- Cables de calle finos (3,6 cm) y gris grafito en vez de barras negras de 6 cm.
- Panot con el dibujo suavizado según la distancia; fachadas con grano fino de cerca.
- En ordenador se activa suavizado de bordes (MSAA) al entrar al mapa y se devuelve al salir; en móvil no.
- Tejados, césped y hormigón menos quemados por el sol.
- Pendiente: el Fòrum sigue viéndose pálido; no hay prueba en iPhone.

## Segundo pase: realismo

- Sombra de rincones y de calle estrecha sin coste de luces: cada pared y cada suelo mira en el mapa de alturas horneado cuánto cielo le tapan los edificios (salida AO del sombreador).
- Acabado de imagen propio del mapa (`shaders/barcelona/acabado.gdshader`, capa por debajo de la interfaz): nitidez (solo ordenador), viñeta, sombras frías y luces cálidas, grano fino.
- Edificios en los que se entra: marco de piedra con clave, losa moldurada sobre ménsulas y barandilla de hierro a los lados (el frente queda libre para saltar).
- Farolas de pie de estilo fernandino (basa con anillos, fuste afinado, faroles con tapa y remate).
- Panot de 20 cm como el real y ocres menos saturados.
- Coste: el Gòtic pasa de 1,64 a 2,01 millones de triángulos en total (unos 0,15 millones más por vista en las capturas). Sin medir en móvil.

## Alcantarillas: bajada por caída libre

- La rampa de caracol de los pozos se atascaba (1 de 4 con el jugador actual). Ahora el pozo es de caída libre: te tiras por la boca, aros de luz marcan la bajada y `BcnTobogan` frena la caída (colchón de aire) para aterrizar de pie.
- Prueba `pozos` en el Fòrum: bajan 6 de 6 (velocidad máxima 8,3 m/s) y vuelven a la calle por la placa 6 de 6.
- Ascensor de La Placa: deja al atleta en la cabecera del tobogán y empieza a deslizar; la prueba lo cuenta como fallo (4 de 5) porque espera que se quede de pie.
- Taxis y coches aparcados usan el modelo detallado (`avant.py`); la ranchera ya no se coloca. La prueba de interactivos da 25 de 26 (falla «bolsa»; por revisar).

## Alcantarillas también en el Gòtic

- `distrito.py` usa ahora `subsol.py` (la misma red del Fòrum): 1.313 m de galerías bajo las calles (a 4,5 m del eje, para no chocar con las farolas), 11 bocas de caída libre, 2 colectores para deslizarse (418 y 172 m) y 3 cisternas. Es añadido, no dato real (capa `subsol`).
- Corregido en los dos mapas: entre la pared de la galería y el arranque de la bóveda quedaba una rendija por la que se veía la ciudad; las paredes suben ahora por encima de la bóveda.
- Pruebas (piloto automático): Gòtic pozos 6 de 6 bajan y 6 de 6 vuelven a la calle (antes del cambio de separación, 9 de 9), colectores completos con 7 y 5 golpes, muros 68 carreras 0 dentro/0 caídas, sectores sin huecos, ruta larga completa con los 3 atascos de siempre. Fòrum pozos 6 de 6, muros 100 carreras 0/0, colector 1 completo.

## Atajos subterráneos (sin toboganes por el cielo en el Gòtic)

- Decisión del autor del juego: nada de toboganes a la vista sobre el casco antiguo. El súper tobogán de la torre de la Catedral se probó y se desactivó (`TOBO_CIELO` en `distrito.py` lo vuelve a generar). En el Fòrum siguen los dos de las torres.
- Los colectores son ahora **atajos**: una reja abierta y discreta en la calle (sin vallas) cae al arranque del canal; al llegar al final el juego te saca solo a la calle en el destino (`salida`, `destino` en el manifiesto).
- Recorrido con más cosas (`subsol.tobogan(epico=True)`): aceleradores con galones de luz, tramos de anillas en ese, saltos con rampa sobre tres rejas (solo en recta), luces cada 7 m y agua que corre (antes la tapaba una lámina de agua quieta). En las curvas no se ponen obstáculos.
- `BcnTobogan`: el salto se dispara también si llegas de pie o saltando; si te quedas delante de las rejas sales lanzado; un golpe cerca de la meta ya no anula la llegada.
- Pruebas (piloto automático): Gòtic Atajo 1 (654 m, entrada y salida a 249 m en línea recta) completo en 64,5 s con 3 golpes; Atajo 2 (170 m, 117 m en línea recta) en 15,1 s con 1 golpe; los dos entran por la reja y salen a la calle. Fòrum: colectores de 418 y 420 m completos en 43,8 y 41,4 s (salida a 372 y 415 m de la entrada). A 14 m/s el piloto se iba contra las paredes en las curvas; se deja en 11 m/s.
- Pendiente: el Atajo 1 del Gòtic no es más rápido que ir corriendo (da muchas vueltas siguiendo las calles); haría falta un túnel más directo.

## Sin toboganes a la vista también en el Fòrum

- Las dos espirales de las torres quedan desactivadas (`TOBO_CIELO` las vuelve a generar). El tobogán de La Placa sigue, pero del color del vidrio y en seco: de lejos no se distingue.
- Fòrum: 2 atajos subterráneos de 650 m (con 4 se cruzaban y los obstáculos de uno bloqueaban al otro). No se ponen obstáculos a menos de 9 m de otro canal, y en un cruce manda el canal por el que ya se va.
- Gòtic: 3 atajos elegidos por distancia en línea recta (`directo=1.45`: como mucho un 45 % más largos que la recta): 389, 267 y 154 m. A cambio se pierden las cisternas (0), que quedaban pegadas a los canales.
- Pruebas (piloto automático): Gòtic Atajo 1 a 297 m en 33,3 s, Atajo 2 a 200 m en 23,8 s, Atajo 3 a 115 m en 13,5 s, los tres con 0 golpes; muros 60 carreras 0/0. Fòrum Atajo 1 (325 m en línea recta) en 67,5 s con 4 golpes, Atajo 2 (563 m) en 63,3 s con 1 golpe y 6 saltos; La Placa 9,4 s; pozos 6 de 6; mar 14 de 14; muros 96 carreras 0/0.

## Tercer pase de realismo

- Edificios lejanos: las ventanas pintadas dejan de ser rectángulos negros. Ahora llevan marco, cristal que refleja el cielo, parteluz, persiana a medio bajar de tres colores, sombra bajo el alféizar y, en parte de ellas, balcón con barrotes (todo en `obra.gdshader`, sin geometría nueva).
- Tope de claridad en las fachadas: un revoco claro al sol ya no se quema hasta el blanco y conserva la textura. Sol de 2,3 a 2,15.
- Árboles: la copa es más oscura por dentro y por abajo y el verde es menos chillón (`hoja.gdshader`).
- Suelo usado: tapas de registro de fundición, parches de zanja, chicles, manchas grandes y mugre al pie de las paredes (`suelo.gdshader`). Escaparates: el cristal refleja el cielo y la silueta de las casas de enfrente (`aparador.gdshader`).
