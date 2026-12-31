# Sonido del tráiler: catálogo, licencias y uso

Aquí está todo lo necesario para ponerle sonido al tráiler de Barcelona: la música, los efectos, el mezclador y sus
comprobaciones. **Nadie ha escuchado nada de esto**: está hecho y comprobado solo con medidas. Antes de publicar, una
persona tiene que oírlo (hay una prueba lista en `audio/demo_mezcla.ogg` y la música sola en `audio/musica_trailer.ogg`).

## Archivos

| Archivo | Para qué |
|---|---|
| `mezcla.py` | Mezclador: `python3 mezcla.py eventos.json salida.wav [--pistas] [--sin-musica]` |
| `comprueba.py` | Medidas de una mezcla hecha con `--pistas`: `python3 comprueba.py eventos.json salida.wav` |
| `musica.py` | La música, calculada entera con fórmulas. `python3 musica.py` rehace `audio/musica_trailer.ogg` y `audio/ritmo.json` |
| `audio/ritmo.json` | Tempo, pulsos, compases y secciones de la música |
| `prepara_muestras.py` | Recorta las grabaciones descargadas y rehace `audio/bsb/` |
| `saca_sfx_juego.gd` / `.tscn` | Saca a WAV los sonidos que el juego calcula en código → `audio/juego/` |
| `sonido_util.py` | Funciones comunes (leer con ffmpeg, filtros, medidas) |
| `eventos_demo.json` | Carrera inventada de 20 s para probar |
| `audio/.gdignore` | Para que Godot no importe estos audios al proyecto |

Solo hace falta `python3` con `numpy` y el programa `ffmpeg`.

## Fuentes de sonido y licencia

BSB = BigSoundBank.com (Joseph Sardin), **CC0 1.0**, https://bigsoundbank.com/licenses.html. Descarga: `https://bigsoundbank.com/UPLOAD/ogg/NNNN.ogg`.
No pide atribución; el autor agradece la mención «Sonidos adicionales: Joseph SARDIN - BigSoundBank.com».
«Juego» = sonidos que el propio juego calcula en código (son del proyecto). «Propio» = calculado en estos programas.

| Necesidad | Qué se usa | Origen y licencia |
|---|---|---|
| Música | `musica.py` (intro → subida → pico → golpe final, 72 s) | Propio: obra original hecha con fórmulas, sin licencia de terceros |
| Pasos, hormigón | `audio/bsb/pasos_hormigon.wav` (10 pasos) | BSB 1319 «Fast Steps on Concrete» · CC0 |
| Pasos, zapatilla (azotea) | `audio/bsb/pasos_zapatilla.wav` (8) | BSB 0514 «Footsteps, Shoe on Concrete» · CC0 |
| Pasos, grava (parques) | `audio/bsb/pasos_grava.wav` (8) | BSB 0510 «Footsteps on gravels #1» · CC0 |
| Pasos, capa del juego | `audio/juego/fb_step.wav` | Juego: `scripts/fx/feedback.gd` («step») |
| Salto (despegue) | un paso fuerte + `fb_jump.wav` + roce de ropa | BSB 1319/0514 y 1104 · CC0; Juego («jump») |
| Caída | `audio/bsb/cae.wav` (2 de hormigón, 1 de tierra, 1 cuerpo) + `fb_land.wav` + golpe grave | BSB 1835, 1836, 1837, 2452 · CC0; Juego («land»); Propio |
| Manos (muro, barra, valla) | `audio/bsb/mano.wav` (10 palmadas, filtradas) + `fb_slap.wav` | BSB 0597 «Slaps» · CC0; Juego («slap») |
| Roce / deslizar | `audio/bsb/roce.wav` (bucle de escoba sobre hormigón) + `fb_roll.wav` | BSB 0024 «Broom» · CC0; Juego («roll») |
| Giro (silbido y ropa) | soplo calculado + `audio/bsb/giro.wav` + `audio/bsb/ropa.wav` + `fb_whoosh.wav` | Propio; BSB 1795, 1796, 1798, 1799, 1802 y 1104 · CC0; Juego («whoosh») |
| Viento en el aire | `assets/audio/origins/amb_viento.ogg` (ya en el repositorio) | BSB 0146 «Strong Wind #1» · CC0 |
| Ambiente «calle» | `audio/bsb/amb_calle.ogg` (cruce con tráfico, 24 s en bucle) | BSB 0608 «Street and Roads» · CC0 |
| Ambiente «plaza» | `audio/bsb/amb_plaza.ogg` (plaza con terrazas, 24 s en bucle) | BSB 0526 «Pedestrian Place» · CC0 |
| Ambiente «azotea» | `assets/audio/origins/amb_ciudad.ogg` + algo de `amb_viento.ogg` | BSB 0680 «Paris by Night» y 0146 · CC0 |
| Campana y claxon lejanos | `audio/juego/bcn_campana.wav`, `bcn_claxon.wav` | Juego: `scripts/barcelona/bcn_interactivo.gd` |
| Golpe de título | trueno + tambor + platillo, calculados (los mismos instrumentos de la música) | Propio |
| Acento en cortes | soplo y golpe sordo muy suaves, calculados | Propio |

Sacados del juego y **sin usar** todavía (por si hacen falta): `fb_bail`, `fb_splash`, `zona_skyline`, `zona_origins`,
`zona_neon` (`scripts/level/zone_atmosphere.gd`), `bcn_metal`, `bcn_madera`, `bcn_goma`, `bcn_hojas`, `bcn_piedra`.

### Lo que NO se ha usado, y por qué

- `assets/music/accion.ogg`, `menu.ogg` y sus copias en `web/musica/`: su `LEEME.md` dice que falta anotar título, autor y
  licencia. Sin licencia clara no pueden ir en un tráiler público. Por eso la música es propia.
- Los sonidos de `assets/audio/origins/` marcados «Autor» (portal, aterriza, título, tensión…): los aportó el autor del
  proyecto, pero su `CREDITS.md` no dice de dónde salen. Si el autor confirma que son suyos, `titulo.ogg` y `cine_grave.ogg`
  servirían para el título. De esa carpeta solo se usan los dos ambientes que sí constan como CC0 (BSB 0680 y 0146).
- Nada de pago ni generado con IA.

## eventos.json

```json
{"dura": 68.0,
 "musica": {"entra": 0.0, "pico": 40.0, "final": 64.0},
 "cortes": [4.0, 8.0, 12.0],
 "eventos": [[10.2, "paso", 6.5], [12.0, "salto", 0], [12.9, "cae", 9.0]]}
```

Tiempos en segundos sobre el montaje final. Se admiten comentarios `//` al final de una línea.

| Evento | Valor | Qué suena |
|---|---|---|
| `paso` | velocidad 0–9 m/s | Un paso (el golpe cae justo en ese instante). 4.º dato opcional: `"hormigon"`, `"zapatilla"` o `"grava"`; si no, sale del ambiente |
| `salto` | — | Despegue |
| `cae` | velocidad de caída 0–14 m/s | Caída; desde 6 m/s se añade el cuerpo. 4.º dato opcional: suelo |
| `mano` | fuerza 0,2–1 (opcional) | Mano contra muro, barra u obstáculo |
| `desliza_ini` / `desliza_fin` | fuerza (opcional) | Roce continuo |
| `aire_ini` / `aire_fin` | — | Viento que crece con el tiempo en el aire (lleno a 1,5 s) y se corta al caer |
| `giro` | 1 o 2 | Soplo de giro; su punto fuerte llega 0,12 s después (y otro 0,3 s más tarde si es doble) |
| `ambiente_ini` / `ambiente_fin` | `"calle"`, `"azotea"`, `"plaza"` (o `"parque"`: plaza con pasos de grava) | Fondo de ciudad. Un `ambiente_ini` nuevo cierra el anterior |
| `golpe` | fuerza (opcional) | Golpe grande de título. Si coincide con el final de la música, solo lo refuerza |
| `silencio_ini` / `silencio_fin` | — | Cámara lenta: la música baja y se apaga de agudos, queda un fondo grave |
| `campana`, `claxon` | fuerza (opcional) | Detalles de ciudad a lo lejos, con los sonidos del juego |

Otros campos opcionales: `"semilla"` (cambia las variaciones al azar; la misma semilla da siempre la misma mezcla),
`"nivel_ambiente_db"`, y dentro de `musica`, `"nivel_db"` (por defecto −3).

`cortes`: no se acentúan todos; como mucho uno cada 3,5 s, nunca junto a un `golpe` ni dentro de un `silencio`.

## Música y ritmo

`audio/ritmo.json` describe la pista tal cual (`entra` = 0): **120 pulsos por minuto, un pulso cada 0,5 s, un compás cada 2 s**
(a 30 o 60 imágenes por segundo, todos los pulsos caen en imagen exacta).

| Segundo | Qué pasa |
|---|---|
| 0 | Intro: colchón, notas de cristal |
| 8 | Entra el latido |
| 16 | Subida: bajo y cuerdas que crecen, bombo en los tiempos 1 y 3 |
| 28 | Bombo en todos los pulsos |
| 32 | Redoble de caja que se acelera, ruido que sube |
| 39,89 | Un instante de vacío |
| **40** | **Pico**: todo |
| 48 | Entra la melodía |
| 56 | Cierre (acordes que piden final) |
| **64** | **Golpe final**; resonancia hasta 72 |

Con otros tiempos, `mezcla.py` vuelve a calcular la música: el pico cae exacto donde se pida (el tempo se ajusta entre
106 y 134) y el golpe final solo puede caer en un compás; si no coincide con lo pedido, avisa y dice dónde cae.
La rejilla real, ya en tiempos del montaje, sale en `salida.informe.json` → `ritmo`.

## Cómo mezcla

- Los pasos varían solos: 8–10 grabaciones por suelo sin repetir las dos últimas, tono ±6 %, volumen ±1,5 dB, pies alternos.
- Los efectos suben hasta 4,5 dB cuando la música va fuerte; la música baja hasta 3 dB mientras hay efectos.
- Salida: estéreo, 48 kHz, 16 bits, duración exacta, −14 LUFS, pico real ≤ −1 dBTP (medido con `ffmpeg ebur128`).
- Al pasar a AAC u OGG el pico real sube unas décimas: conviene medir otra vez el vídeo final.

## Medidas de la prueba (`eventos_demo.json`, 20 s)

- 2 canales, 48 000 Hz, 16 bits, 960 000 muestras = 20,000 s. −14,1 LUFS, rango 7,0 LU, pico real −1,3 dBTP, ninguna muestra al tope.
- Limitador: 4,9 dB como máximo, en el segundo 16 (caída fuerte + golpe de título + golpe final de la música a la vez).
- Los 36 golpes (27 pasos, 2 saltos, 2 caídas, 2 manos, 2 giros, 1 golpe) dejan energía clara en su instante;
  desfase ≤ 2,5 ms (giros: 15–28 ms después de su punto, por la forma del soplo).
- Efectos frente a música en 1–6 kHz (mediana): pasos +5,0 dB, saltos +1,2, caídas +0,1, manos +2,3, giros +10,7.
  5 de 27 pasos quedan por debajo de la música en esa banda (durante el redoble): se oirán menos.
- Cámara lenta: la mezcla baja de −14,7 a −22,7 dB y vuelve a −11,2 dB.
- Control: con 6 eventos falsos añadidos (uno de cada tipo, donde no suena nada), `comprueba.py` señala los 6.

## Límites conocidos

- Sin escuchar no se puede saber si la música emociona, si suena barata, ni si los timbres encajan con la imagen. La música
  es síntesis sencilla (sierras, ruido filtrado, reverb calculada): no suena a orquesta grabada.
- Los ambientes son grabaciones hechas en Francia (plaza de Chartres, París de noche; el cruce no indica lugar), no en Barcelona; en la plaza hay murmullo en francés.
- No hay grabaciones de roce de zapatilla en muro ni de mano en barra metálica: se imitan con escoba sobre hormigón y palmadas filtradas.
- Los «whoosh» grabados son golpes de aire graves y muy cortos (25–95 ms); el soplo largo del giro es calculado.
- Los sonidos del juego son muy cortos y de 22 kHz; van como capa baja debajo de las grabaciones.
- No se tiene en cuenta la distancia ni la posición de la cámara: todos los efectos suenan igual de cerca.
