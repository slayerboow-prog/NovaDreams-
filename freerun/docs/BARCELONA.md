# Barcelona · El Gòtic (mapa sobre datos reales)

## Fuentes (hay que citarlas siempre, también dentro del juego)
- Edificios, calles, árboles y murallas: **© OpenStreetMap contributors**, licencia ODbL 1.0 — https://www.openstreetmap.org/copyright
- Relieve: **MDT02 © Instituto Geográfico Nacional de España**, CC BY 4.0 — https://www.ign.es
- Perfil de montañas del horizonte: Terrain Tiles (AWS Open Data; Mapzen/Tilezen y sus fuentes) — https://registry.opendata.aws/terrain-tiles/
- Texturas, cielos y algunos modelos: **Poly Haven**, CC0 — https://polyhaven.com
- Torrevieja (en preparación): plantas y alturas del **Catastro** (INSPIRE), ortofoto **PNOA** y relieve **MDT02** del **IGN** (CC BY 4.0). En las calas son reales la planta de la roca, las alturas y las escaleras; el grano de la roca y la profundidad del mar son estimados.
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
- En ordenador se activa suavizado de bordes (MSAA) al entrar al mapa y se devuelve al salir; en el móvil también (2x), mientras el aparato pueda.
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

## Versión para móvil y botón en el menú

- **Menú**: en «Entrenamiento» hay dos tarjetas nuevas, BARCELONA · EL GÒTIC y BARCELONA · EL FÒRUM (`scripts/ui/kit_menu.gd`, `_barcelona()`).
- **Paquetes aparte**, como Ruinas y VOR: el mapa no va en el juego base. `export_presets.cfg` tiene cuatro preajustes nuevos («Barcelona movil», «Barcelona PC», «Forum movil», «Forum PC») que generan `barcelona_movil.pck`, `barcelona_pc.pck`, `barcelona_forum_movil.pck` y `barcelona_forum_pc.pck`. `RuinasPaquete.traer_extra()` los descarga la primera vez. `tools/barcelona/preajustes.py freerun/` rehace las listas si cambian los sectores.
- **Falta en el flujo de publicación** (`.github/workflows/freerun-android.yml`, fuera de `freerun/`, no lo toca esta sesión): cuatro líneas `--export-pack "Barcelona movil" export/web/barcelona_movil.pck`, etc., igual que las de Ruinas y VOR.
- **Tamaños medidos** (Godot 4.5.1, `--export-pack`): Gòtic móvil 78,4 MB, Gòtic PC 103,1 MB, Fòrum móvil 57,2 MB, Fòrum PC 96,5 MB.
- **Qué cambia en el móvil** (sin perder el estilo): el detalle de cada sector se pide a 52 m y se dibuja hasta 72 m (PC 78 y 140); a partir de ahí entran las ventanas pintadas (`lejos_d`); la Catedral conserva su detalle desde lejos; menos lecturas de textura por píxel en sombras y reflejos (`movil` en los sombreadores); la viñeta es un degradado fijo en vez de leer la pantalla; el cielo es un JPG (`cielo_m.jpg`, se genera con `tools/barcelona/cielo_movil.gd`); texturas comprimidas para la gráfica y las de los modelos CC0 a 512 px; datos de colisión en `.json.gz`. Se mantienen barrotes, molduras, coches detallados y farolas.
- **Carga medida en modo móvil emulado** (PC sin GPU, `--movil` en las pruebas): calle 0,50 M de triángulos y 288 órdenes de dibujo (PC 0,94 M y 620); Catedral 0,64 M y 445 (PC 1,43 M y 954); tienda 0,23 M.
- **Prueba de extremo a extremo**: juego empaquetado sin el mapa + paquete de móvil cargado aparte: el mapa no está antes de cargarlo, se carga, Gòtic muros 64 carreras 0 dentro/0 caídas y Fòrum Atajo 1 completo con salida a la calle. En modo móvil local: sectores 777 puntos sin huecos y los tres atajos del Gòtic completos.
- **Sin probar**: en un iPhone o Android real (velocidad y memoria), el botón del menú pulsado a mano y la descarga real desde la web.
- Aviso aparte para el juego base: con el preajuste «Web», `scripts/fx/pisoton.gd:80` precarga `assets/ruinas/tex/m_boulder_n.png`, que ese preajuste excluye; el paquete así exportado no compila al arrancar.

## Más barrios: La Rambla, Fabra i Puig y el MACBA

- `BcnRun.entrar(game, donde)` con `donde` = "" (Gòtic), `rambla`, `fabra`, `macba` o `forum`. Cada barrio está en `assets/barcelona/<barrio>/`; los tres nuevos en `.scn` (más ligeros). Se generan con `tools/barcelona/haz_zona.sh` (descarga con `baja_zona.py`, relieve con `mdt_zona.py`, alturas láser con `altura_zona.py`).
- **Real**: planta de calles y edificios (OpenStreetMap, ODbL), relieve y, en Fabra i Puig, alturas láser (ICGC, CC BY 4.0). La anchura de las calles está ampliada en La Rambla y el MACBA.
- **Inventado**: los muros de gato y las precisiones de la plaza del Hipercor de Fabra i Puig (falta una referencia del sitio real), fachadas, mobiliario y profundidad e interiores del metro.

## Metro y trenes — `bcn_metro.gd`

- Trazados y estaciones de OpenStreetMap. Se baja en ascensor, se entra andando, se viaja dentro o en el techo y se salta de vagón en vagón. Al final del trayecto, La Rambla y Fabra i Puig están unidas entre sí. En el Fòrum, tranvía T4 en la calle.
- Mientras hay metro, `BcnRun` baja `kill_y` del atleta a −60 y lo devuelve al salir (sin tocar `scripts/player`).
- Pruebas (piloto automático): L1 y Rodalies en Fabra i Puig, baja, entra, viaja 194 y 481 m, 2 de 2 saltos entre vagones y salto de tren a tren. Liceu: 1 de 2 saltos por el techo (el trayecto acaba a 40 m). T4 del Fòrum: entra, viaja 282 m, 2 de 2 saltos por el techo; **no** llega de un tranvía al otro.
- Muros sin atravesar nada: MACBA 56 carreras, Fabra i Puig 52, La Rambla 40.

## Menú: solo Barcelona en Entrenamiento y letra única

- `KitMenu.TRAIN` ofrece solo los cinco barrios. Los demás mundos siguen en el juego, sin tarjeta.
- Letra única (Saira, la de los rótulos de las misiones): títulos en cursiva y metal (`KitUI.Rotulo`), el resto recto. Estilo minimalista: fondos lisos, filos finos y oro como único acento. De FREERUN CREATOR se conserva solo el rótulo grafiti pintado; el resto de sus letras también cambia.
- Fotos de las pantallas: `tests/barcelona/letras.tscn`; pulsar las cinco tarjetas: `tests/barcelona/menu.tscn`.

## Paquetes para la web (reparto actual; sustituye a los de móvil/PC por barrio)

- GitHub Pages admite 1 GB por web y la publicada ya ocupa unos 290 MB: con un paquete de móvil y otro de PC por barrio salían 1.029 MB y no cabía. La geometría es la misma en los dos, así que ahora hay un paquete común (texturas y piezas) por tipo de aparato y uno solo por barrio: **362 MB** en total.
- Medidos: `barcelona_comun_movil` 31,6 MB, `barcelona_comun_pc` 50,5, `barcelona_gotic` 47,2, `barcelona_rambla` 98,8, `barcelona_fabra` 44,7, `barcelona_macba` 63,0, `barcelona_forum` 26,1.
- `BcnRun.trae()` baja el común (una vez) y el del barrio; `suelta_paquetes()` borra de la memoria del navegador los barrios que ya no se usan.
- `tools/barcelona/preajustes.py freerun` rehace los siete preajustes («Barcelona comun movil», «Barcelona comun PC», «Barcelona Gotic», «Barcelona Rambla», «Barcelona Fabra i Puig», «Barcelona MACBA», «Barcelona Forum»). El flujo de publicación necesita un `--export-pack` por cada uno.
- Sin probar en un teléfono real.
- Publicado en la 2026.12.30-d. Con los ficheros publicados, e imitando un iPhone en Chromium (`tools/barcelona/prueba_web_movil.js`), se entra y se juega en el Fòrum y La Rambla. Esa prueba descubrió que en el móvil faltaba el cielo en los reflejos de coches, mar y placas (buscaban `cielo.hdr`, que solo va en el paquete de PC): corregido con `BcnDistrito.cielo()`, y comprobado en el Gòtic y Fabra i Puig.

## Sagrada Família y Arc de Triomf, y nada de calle vacía

- **Barrios nuevos** (siete en total): `sagrada_f` y `arc`. Se empieza delante del monumento (variable `SALIDA` de `distrito.py`).
  - Real: plantas y alturas de OSM (la torre de Jesús, 170 m; el Arc, 29 m), calles, parques y relieve. Estimado (`hitos.py`): ventanales, nervios, curva de las agujas, pináculos, dovelas y friso.
  - Añadido para parkour: hiladas salientes cada 2 m para trepar por el Arc, las torres y los edificios de más de 28 m.
- **Objetos sueltos** (sillas, papeleras, cubos, pizarras, conos, sacos, bolsas, macetas): sólidos cuando el atleta está cerca, sirven de escalón y se saltan; si choca a más de 3 m/s salen despedidos. Sombrillas: poste sólido y lona que devuelve el salto.
- **Relleno** (`relleno.py`): busca cada punto de calle con menos de 4 apoyos (bordes de 0,35 a 4,5 m) a 8 m y pone el módulo que quepa: muretes en serie, muros de gato, mesa escalonada, barras encadenadas, banco con barandilla, precisiones, cubo o valla. Al final escribe qué huecos quedan y por qué. `usables.py <carpeta>` lo mide desde fuera.
  - Fòrum: los puntos con menos de 3 apoyos pasan del 70,8 % al 8 %. Dentro de cada barrio quedan entre 0 y 12 puntos sin apoyo; en el Fòrum, además, el agua, las vías del tranvía y algún terraplén.
- **Césped** en parques y jardines reales de OSM, sin sus caminos.
- Pruebas (piloto automático): objetos sueltos, sostienen al atleta en 60 de 66 intentos; módulos del Arc, 8 de 10 saltados y 3 de 4 barras agarradas; escalada, Arc hasta 14,5 m y Sagrada Família 9,2 m; muros, Sagrada Família 48 carreras 0/0 y Arc 56 carreras con 1 roce de 19 cm en una esquina (repetido 5 veces: el atleta siempre sale).
- Regenerados y vueltos a probar: muros Gòtic 48, La Rambla 36, MACBA 48, Fabra i Puig 44 y Fòrum 80 carreras, todas 0/0; módulos del Fòrum 24 de 24 saltados y 23 de 24 barras agarradas; metro de Fabra i Puig completo; Atajo 1 del Gòtic completo. Metro de la Sagrada Família: entra y viaja 57 m; por el techo salta 1 de 2 vagones.
- Paquetes: Arc 77,6 MB, Sagrada Família 105,3 MB; total de Barcelona 550 MB (con lo demás publicado, por debajo del límite de 1 GB, pero sin sitio para mucho más).
- Montjuïc: rehecho con las calles reales y sus monumentos hechos a mano (`iconos.py`); ver «Zonas nuevas».

## Rendimiento (sin bajar los gráficos)

Medido en un ordenador sin tarjeta gráfica, en modo móvil; **no hay medidas de un iPhone**.

- **Tirones al avanzar**: los datos de cada sector van preparados en `s_x_z.bin` (los escribe `tools/barcelona/cocina.tscn`; hay que pasarla después de regenerar un barrio) y la colisión se monta a ratitos, sin pasar de `PLAZO` por paso. Montar un sector: de 10–30 ms de golpe (máx. 90) a pasos de 1,2 ms de media (máx. 2,5). El mobiliario y sus objetos, también repartidos.
- **Trabajo continuo del mapa**: vigilar los objetos sueltos, de 612 a unos 10 microsegundos por paso; repartir sectores, de 6.300 a unos 130 (la consulta al disco la quitó la sesión principal). Paseo de 7.734 pasos por el Gòtic: 0,12 ms de media, 8 pasos por encima de 4 ms.
- **Coches y faroles de pared**: cada coche son 36.600 triángulos y se dibujaba entero hasta 110 m. Ahora de lejos se usa `pieza_<n>_l.glb` (3.500; `tools/barcelona/ligeras.py`) y la completa solo cerca (`CERCA` en `bcn_distrito.gd`: 15 m en el móvil, 32 m en el ordenador).
- **Sombreadores a medida**: `_fija()` escribe como constantes los interruptores de cada material; la imagen es la misma.
- Dibujado (dibujo por programa, 844×390): plaza de la Catedral 228 → 170 ms, 120 → 99 y calle 189 → 161. Diferencia de imagen: 0,54 % de los píxeles en la plaza (los coches lejanos) y 0,02 % o menos en las otras dos vistas.
- `tests/barcelona/dibuja.tscn` mide el dibujado y qué parte pesa (`--ablacion`); `atleta.tscn --t=coste`, el trabajo por paso.

## Calidad y fluidez en el móvil

- **Sombras calculadas de antemano** (`tools/barcelona/sombras.py` → `mapa_sol.png` de cada barrio): el sol de la tarde no se mueve, así que la sombra de los edificios y el cielo que ve cada punto se guardan en una imagen. En el móvil (y en calidad Baja) sustituyen a las sombras del motor, que allí iban apagadas. Hay que rehacerlas al regenerar un barrio.
- **Nitidez**: Barcelona se dibuja en el móvil a 1,05 megapíxeles con bordes suavizados (`Game.mp_modo`), en vez de 0,55 sin suavizar. Si el aparato no llega, baja solo: primero la resolución hasta la de siempre, luego el suavizado y, por último, 30 imágenes por segundo estables.
- **Sombra del atleta** (`BcnSombra`): mancha suave a sus pies, orientada con el sol; con las sombras del motor apagadas parecía flotar.
- **Pantalla de carga** (`BcnCarga`): levanta el barrio, lee los sectores de alrededor (14 sectores o 70 MB como mucho en el móvil) y dibuja una vez cada material y cada pieza, para que se preparen antes de jugar. `BcnDistrito` recuerda los últimos sectores visitados.
- Prueba: `tests/barcelona/carga.tscn -- --lugar=rambla --movil [--directo]` compara los tirones del primer paseo con y sin la pantalla de carga. Los milisegundos son de un ordenador sin tarjeta gráfica: sirven para comparar, no dicen cómo va en un iPhone.

## Cámaras tapiadas (paredes de madera que se rompen con mortal y patada)

- 79 sitios posibles, todos a más de 25 m de la salida, y tres casetas cada vez, **sorteadas** al entrar en el barrio (`BcnTapiados`, sitios en `assets/barcelona/tapiados.json`). Están **añadidas para jugar**: no son edificios reales. La puerta es una `ParedRompible`: solo cede con un mortal y la patada.
- Dentro hay una pieza de trencadís (100 monedas; con las 21, 500 más) y, pintado en la pared, hacia dónde y a cuántos metros queda la siguiente. Se guarda cuántas piezas se tienen de cada barrio (hasta tres); con las tres, cada caseta da 20 monedas.
- Los sitios los busca `tools/barcelona/busca_tapiados.tscn -- --abierto --lugar=…`: suelo llano, fuera de la calzada y a más de 7 m del borde, sin tapar tiendas, portales, pozos ni vías, con paso alrededor y 7 m de carrera. Hay que repetirlo si se regenera un barrio.
- Prueba jugada: `tests/barcelona/tapiados.tscn -- --lugar=rambla --movil` (con `XDG_DATA_HOME` limpio): corriendo no se pasa, con mortal y patada se rompe, se entra, se coge la pieza y al volver salen otras. Juega todos los sitios posibles.

## Por qué iba a 15 imágenes por segundo en el iPhone (30-h) y qué se ha cambiado

Contado en el navegador imitando un iPhone (`tools/barcelona/mide_web.js`), Arc de Triomf. Son órdenes de dibujo por imagen; **no hay medida de un iPhone real**.

| | 30-h | ahora |
|---|---|---|
| Ciudad y atleta | unas 408 | unas 160 |
| Mandos e interfaz | 195 | unas 57, y los mandos aparte como mucho 20 veces por segundo |

- **Pasada de profundidad** (`project.godot`, `driver/depth_prepass/enable` en `mobile`, `web_ios` y `web_android`): Godot dibujaba todo dos veces. La quita solo en Apple, pero Safari esconde la marca de la gráfica. Afecta a todo el juego.
- **Lejanía unida** (`j_base.scn`, `tools/barcelona/junta_bases.tscn`): una malla por material para todo el barrio (La Rambla, de 569 a 23). Hay que repetirlo si se regenera un barrio, y después `preajustes.py`.
- **Mandos táctiles en una imagen** (`HudCache`): solo se repintan cuando cambian.
- **Filtros a pantalla completa** (desenfoque de velocidad y nitidez de la cámara): apagados en Barcelona en el móvil. Leían 3 megapíxeles y el desenfoque dejaba dobles imágenes al correr.
- **Sin cálculo de ocultación** en el móvil: con la lejanía unida no compensa.
- **La nitidez solo baja si sirve de algo**: se prueba un escalón y, si no va un 8 % más rápido, se devuelve (`Game._tick_resolution`).
- **Y sube si el aparato va sobrado**: cada 6 s a 60 imágenes por segundo gana 0,35 megapíxeles, hasta 2,6; al primer escalón que le cuesta, vuelve al anterior. Prueba: `tests/barcelona/nitidez.tscn`, en una ventana del tamaño del móvil.
- **Congelones**: la pantalla de carga lee todo el barrio que quepa en 150 MB; antes, 14 sectores.

## Botines tras las puertas

- 70 cuartos cerrados (`BcnBotines`, `botines.json`), diez por barrio: siete con cofre (40, 80 o 200 monedas) y tres vacíos. Están dentro de los edificios en los que se entra; en el Fòrum, contra muros al aire libre. **Añadidos para jugar.**
- La puerta se abre al llegar a ella. Una cruz de tiza en la fachada marca la entrada de los edificios con cofre; el de oro está en la planta más alta de los elegidos. Lo cogido se guarda.
- Los sitios los busca `tools/barcelona/busca_botines.tscn -- --lugar=…`. Prueba jugada: `tests/barcelona/botines.tscn -- --lugar=rambla --movil`.

## Bocas de metro: los siete barrios, conectados

- Dos por barrio (`BcnBocas`, `bocas.json`), una cerca de la salida. Son pabellones **añadidos para jugar**, no las bocas reales. Al entrar sale el plano (`BcnPlano`), se elige barrio y se aparece delante de la boca de allí. En la web se descarga el barrio elegido (entre 30 y 105 MB).
- Los trenes de La Rambla y Fabra i Puig siguen viajando entre sí.
- Los sitios los busca `tools/barcelona/busca_tapiados.tscn -- --bocas --lugar=…`. Prueba: `tests/barcelona/bocas.tscn -- --movil`, la vuelta a los siete barrios.

## Peatones y sonido

- `BcnGente`: diez personas inventadas (`tools/barcelona/gente.py`: MakeHuman CC0 + animaciones CC0 de Quaternius), dibujadas con MultiMesh y huesos en textura. Andan por
  `gente.bin` (lo calcula `tools/barcelona/busca_caminos.tscn`), charlan, se sientan, se apartan y miran los trucos. No tienen choque. En el móvil salen 14-26; en el ordenador, 24-64.
- `BcnSonido`: capas en bucle según el sitio (calle, azotea, interior, subsuelo), aire en los oídos según la velocidad y pasos según el suelo. Grabaciones CC0 en
  `assets/barcelona/son` (`tools/barcelona/sonidos.py`). Sin efectos de audio: en la web no los hay.
- Red de seguridad en `BcnDistrito`: quien se sale del mundo o se queda encajado en el aire vuelve al último sitio firme.
- Pruebas: `ambiente`, `barras`, `pasarelas`, `cloacas`, `suelto`, `tejados` y `diagnostico` en `tests/barcelona`.

## El centro entero (en preparación, sin activar)

Raval, Rambla y Gòtic en un solo mapa de 1,6 x 1,5 km de juego, por bloques de 256 m (`BcnBloques`). Se genera con `tools/barcelona/centro/`. Los modelos (unos 540 MB)
no están en el repositorio.

## Eixample (en preparación, sin activar)

Calles a tamaño real generadas por `tools/barcelona/vials.py`: anchura y número de carriles, carril bus, flechas, carril bici, medianas, islas y rotonda de OpenStreetMap;
pasos de peatones (tacos o cebra), semáforos, bancos y bolardos del inventario municipal (Open Data BCN, CC BY 4.0, por su API); alturas y relieve láser y color de las
azoteas de la foto aérea (ICGC, CC BY 4.0). Los colores de fachada NO vienen de ningún dato: los de edificios conocidos están puestos a mano y el resto son tonos habituales.
`BcnTrafico` mueve coches y autobuses por esos carriles (`trafico.json.gz`).

## Zonas nuevas (en preparación, sin activar)

Se generan con `tools/barcelona/centro/zona.sh` (colas en `cola2.sh`, `cola3.sh`, `cola6.sh`): Montjuïc, Barceloneta y Port Vell, Park Güell, La Pedrera, Ripollet, Sabadell, Born y Palau de la Música, Sant Pau, Fabra i Puig, Cerdanyola, Montcada, Tibidabo, Búnkers del Carmel, Castell de Montjuïc, zona olímpica y CosmoCaixa.

- `mar.py`: mar, dársenas, playas, muelles y pantalanes de OSM. Lo añadido (no real): rampas de varada, veleros, sombrillas y espuma.
- `iconos.py`: Torres Venecianes, Les Arenes, Palau Nacional (cúpulas), Font Màgica, Quatre Columnes, monumento de Plaça d'Espanya, Colom, Torre de Sant Sebastià, Torre del Rellotge, azotea de La Pedrera, pabellones, banco, dragón y sala hipóstila del Park Güell. Planta y altura, de los datos; la forma fina es interpretación propia y los salientes para trepar van en la capa «parkour».
- Los modelos no están en el repositorio (pesan demasiado) ni en el menú.

### Aceras, calzadas y bordillos

- `bordillos.py` baja la línea oficial de cada bordillo, mediana e isleta (ICGC, topografia territorial, CC BY 4.0). La calle va de fachada a fachada: entre bordillos, calzada; del bordillo a la fachada, acera.
- Donde el mapa oficial no dibuja bordillo (calles tipo del Eixample) la acera se deduce del ancho real entre fachadas: un cuarto a cada lado, hasta 5 m. Es una estimación, no un dato.
- Doble comprobación obligatoria antes de dar por buena una zona: `centro/calles.sh` dibuja el plano sobre la foto aérea y `revisa_calles.py` mide coincidencia con el bordillo oficial y fachadas sin acera (Eixample 0,0 %, Sant Pau 0,3 %, Cerdanyola 1,1 %).
- Farolas: de pie, separadas al menos 24 m; de pared, solo en calle estrecha.

### Peso: menos cosas repetidas

- Farolas: ver arriba. Terrazas en uno de cada dos bares y con dos sillas por mesa; macetas en uno de cada tres comercios.
- Patios de manzana con fachada sencilla (`eixample.patio`), y del tercer piso para arriba marcos de ventana planos. La fachada de la calle no cambia hasta el tercero.
- Medido en el mismo trozo de Passeig de Gràcia: 2,24 → 1,53 millones de triángulos (−32 %); por imagen, en dos puntos, −17 % y −18 %. En iPhone, sin medir. `pesa.py <zona>` dice qué pesa.

### Lo que sirve para parkour no se quita

Regla del usuario: casetas, balcones, cornisas, tendederos, barras y demás agarres se quedan. Se aligeran farolas, chimeneas (una por azotea), mesas, jardineras, coches y adornos que no se tocan. `agarres.py salida_a salida_b` compara los agarres de dos generaciones.

### Se carga por donde se pasa

- `BcnDistrito.reparte` pide el detalle hacia donde corre el atleta (`ADELANTO`) y suelta lo de atrás. `plantas()`: desde la calle no se dibuja el subsuelo ni al revés, salvo cerca de un hueco.
- `tests/barcelona/carga.tscn -- <zona>`: en un trozo de 62 sectores, 12 con detalle a la vez y ningún paso sin suelo ni detalle. Calle 1,05 → 0,80 M triángulos; subsuelo 0,84 → 0,27 M.

### Alcantarillas

- `suburbio.py`: obstáculos cada ~6 m, carteles con flecha y metros a la salida y al metro, escalerillas a la acera (también para bajar) y puerta al andén. `metro.py`: poste con rombo en cada boca, y las bocas reales de OSM llevan a su estación.
- En toboganes y bajo tierra no hay plano de cine al deslizarse (`BcnTobogan._process` pone a cero `CameraRig._cine`; estaría mejor un interruptor en la cámara).
- `tests/barcelona/suburbio.tscn -- <zona> 0|1|2|fotos` y `cloacas.tscn -- --lugar=<zona>`.

### Cantidades de verdad en la acera (`mobiliario.py`)

- Se quita lo que el generador se inventaba (cubos, armarios, jardineras, pizarras, vapor, mesas) y se ponen las terrazas con licencia, cada una en su dirección y con su número de mesas y sillas: *Terrasses de comerços vigents* (2.º semestre de 2019, Open Data BCN, CC BY 4.0). Semáforos, bancos, pilones, señales, árboles, bicis y papeleras ya salían del inventario municipal y de OpenStreetMap.
- Sigue siendo invención: farolas (cada 24 m), obras, andamios, casetas y lo que lleva la capa `parkour`.
- Los carriles siguen la calzada de verdad: antes entre un 22 % y un 33 % del recorrido se subía a la acera. `estorbos.py <zona>` cuenta lo que hay en el paso de un coche.

### Bordillos

- `BcnEscalon` sube al atleta en bordillos, peldaños y resaltos de hasta 31 cm. El jugador no tiene «subir escalón»: estaría mejor en su propio controlador, para todos los mapas. Prueba: `bordillos.tscn` (con `--sin` se compara sin la ayuda).

### Un camino a cada azotea (`bajantes.py`)

- Cada edificio tiene una bajante con abrazaderas a pasos que el atleta alcanza: de 1,85 a 2,5 m de pie, de 0,45 a 0,78 colgado. En esa columna la cornisa se recorta a 30 cm. Es añadido (capa `parkour`), no dato real.
- Prueba: `azoteas.tscn -- --lugar=<zona> --parte=pisar|trepar`.

### Sonido

- `BcnSonido` pone coches, trenes, manos (piedra o metal), roce, caída, cristal, terraza, obra y cotorras donde pasan. Grabaciones CC0 o de dominio público, varias hechas en la propia Barcelona (`assets/barcelona/son/CREDITS.md`). Prueba: `oido.tscn`.

### Paquetes de la web por bloques (`empaqueta.gd`)

- Los seis barrios grandes no tienen preajuste: `empaqueta.gd` hace un paquete principal y uno por bloque de 256 m, que `BcnBloques` baja jugando. El detalle va en `.scn.br`.


## Ripollet, Cerdanyola y Montcada (2026.12.31-b)
- Son la parte central de cada pueblo, no el término entero: Ripollet va de 41.4945 a 41.5005 N y de 2.1535 a 2.1615 E.
- **Real:** planta y altura de los edificios (OpenStreetMap y láser del ICGC), calles y desniveles, y los bancos, semáforos, pilones y hileras de árboles que figuran en OpenStreetMap.
- **Medido:** aquí no hay inventario municipal de árboles; `arboles_foto.py` los saca de la foto aérea y el láser, junto con el tipo de suelo (tierra, hierba, pavimento). Se le escapan algunos.
- **Inventado:** el dibujo de las fachadas, sus colores y los rótulos, con el estilo del generador. También los elementos de parkour, puestos solo en parques y plazas reales.
- `mueve_salida.py` pone la salida en una plaza abierta; `junta_barrios.py` rehace bocas, tapiados y botines de todos los barrios.
- Comprobado jugando: ambiente, alcantarillas, botines, bocas de metro de los diez barrios. Trepando desde la calle se llega arriba en 7 de 11 fachadas probadas en Ripollet, 13 de 16 en Cerdanyola y 18 de 20 en Montcada.

## Fachadas medidas (Torrevieja y Ripollet, en preparación, sin publicar)
- El Catastro tiene un servicio libre con una foto de la fachada de casi cada edificio. `fachadas_baja.py` las baja de una en una y `fachadas_color.py` mide el color de la pared y el segundo color; el juego usa esos números en cada edificio.
- **Las fotos no se suben al proyecto ni se pegan en las paredes:** salen personas y matrículas. Solo se guardan los colores.
- Las fotos tienen años: un edificio pintado o derribado después saldrá como estaba entonces.
- No se usa Google Street View: sus condiciones no permiten sacar de ahí modelos o mapas.
- Sigue siendo estimado: el dibujo exacto de ventanas, balcones y rótulos de cada fachada.

## Montjuïc a medida (en curso, sin publicar)
- `palau.py`: Palau Nacional entero. Reales: planta (OpenStreetMap) y sitio y altura de cuerpos, torres y cúpulas (láser ICGC, CC BY 4.0). Estimado: reparto de ventanas, columnas y adornos, mirando fotos libres de Wikimedia Commons (no se guardan en el repositorio). También los estanques y cascadas.
- `fira.py`: palacios de la Exposición de 1929 y monumento de Plaça d'Espanya, con el mismo criterio.
- `vista.py`: lo que se ve alrededor de la zona, a su sitio y tamaño: relieve (IGN), color (foto aérea ICGC), copas (láser) y edificios de fuera (OpenStreetMap). No se pisa. Se activa con la variable `VISTA`.
- `COLOR=1`: pavimento con el color de la foto aérea.
- El cielo de día estaba girado media vuelta respecto a la luz: corregido en `bcn_run.gd` para todos los mapas.

## Torrevieja · Los Locos: primera revisión independiente (1-1-2027)
Puerta 1: pasa. Puerta 2: **rechazado** (notas de 4 a 7; hace falta un 8 en todo). Pendiente, por orden: orilla y arena con detalle, lejanía sin cajas repetidas, color de cubiertas de la foto aérea, modelos de coche, toldos con grosor, más gente y bañistas, comprobar los muros de piedra, comercios y terrazas. Ya corregido: coches fuera de la calzada, lunas celestes.

### Los Locos: segunda revisión independiente
Puerta 1: pasa, muy justa en móvil (319 de 320 órdenes, 698 de 700 mil triángulos). Puerta 2: **rechazado** (notas de 4 a 7). Ya corregido desde la primera: aceras leídas en las fotos de fachada, bordillo, arena y huellas, color de tejados, toldos, muretes con reja, sombrillas. Pendiente, por orden: aligerar; banda gris del horizonte; final de la playa tras el espigón; orilla (espuma, arena mojada, transparencia); chalés con teja, celosía y balaustrada; fachadas repetidas de lejos; edificio hueco; coches; gente en bañador y toallas; sombras demasiado oscuras.

### Aceras de Barcelona, revisadas con las fotos de fachada del Catastro
Muestra mirada: 70 fotos en casco antiguo, Eixample, Sagrada Família, Fabra i Puig y Plaça d'Espanya, y 60 o más en Arc de Triomf (solo para mirar; no se guardan en el proyecto).
- Panot gris claro y cálido, no azulado. De día el suelo va seco.
- Callejones del casco: losa de piedra de pared a pared (`aceras_bcn.py`, según el pavimento de OpenStreetMap). El tamaño de la losa, 62 x 40 cm, es estimado.
- Passeig de Gràcia: hexágono de Gaudí en gris neutro. Alcorque cuadrado de tierra. Bordillo de granito claro de 27 cm (sale al regenerar cada barrio).
- Ripollet: el Catastro no da ninguna foto de fachada válida (160 pedidas); su acera sigue sin comprobar.

## Publicación 2027.01.01-a

- **Faltaban archivos en la web desde antes de esta versión**: `bocas.json` (bocas de metro) y `botines.json` no iban en ningún paquete, así que en el navegador no había ni metro entre barrios ni cofres. En local sí, porque allí el archivo está suelto. Ya van en `barcelona_comun_*`, y la publicación se para si faltan.
- Regla: lo que lee el juego con `FileAccess` o por nombre hay que añadirlo a `export_presets.cfg` (o a `preajustes.py`) y probarlo con la web exportada, no solo en local.
- Torrevieja no va en esta versión: ningún mapa suyo ha pasado las dos puertas de `CALIDAD_MAPAS.md`.
- Atascos conocidos en bordillos, iguales que en la versión anterior: Sagrada Família 1 de 40 y Cerdanyola 2 de 40. En el centro, 1 de 40 (sin comparar).
