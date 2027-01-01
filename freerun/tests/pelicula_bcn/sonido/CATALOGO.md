# Sonido del tráiler: catálogo, licencias y uso

Aquí está todo lo necesario para ponerle sonido al tráiler de Barcelona: la música (tres opciones), los efectos, el
mezclador y sus comprobaciones. **Nadie ha escuchado nada de esto**: está hecho y comprobado solo con medidas. Antes de
publicar, una persona tiene que oírlo. Hay dos pruebas listas con los eventos reales del montaje v3:
`audio/demo_A_menu.ogg` (canción del menú) y `audio/demo_B_heroic_age.ogg` (música con licencia CC BY).

## Archivos

| Archivo | Para qué |
|---|---|
| `mezcla.py` | Mezclador: `python3 mezcla.py eventos.json salida.wav [--pistas] [--sin-musica]` |
| `comprueba.py` | Medidas de una mezcla hecha con `--pistas`: `python3 comprueba.py eventos.json salida.wav` |
| `analiza_cancion.py` | Mide una canción grabada (tempo, pulsos, compases, energía) y escribe su `ritmo_*.json` |
| `audio/ritmo_menu.json` | Ritmo de la canción del menú y sus dos ventanas (A1 con empalmes, A2 sin ellos) |
| `audio/ritmo_heroic_age.json` | Ritmo de «Heroic Age» y su ventana |
| `audio/musica_cc/` | «Heroic Age» (CC BY 4.0) y `LICENCIA.txt` con el crédito obligatorio |
| `musica.py`, `audio/ritmo.json` | La música propia calculada con fórmulas (rechazada por «de dormir»; sigue disponible) |
| `prepara_muestras.py` | Recorta las grabaciones descargadas y rehace `audio/bsb/` |
| `saca_sfx_juego.gd` / `.tscn` | Saca a WAV los sonidos que el juego calcula en código → `audio/juego/` |
| `eventos_trailer_menu.json`, `eventos_trailer_heroic_age.json` | Las dos pruebas (eventos reales + sonidos nuevos) |
| `eventos_demo.json` | Carrera inventada de 20 s |
| `audio/.gdignore` | Para que Godot no importe estos audios al proyecto |

Solo hace falta `python3` con `numpy` y el programa `ffmpeg`.

## Música: tres opciones

### A) Canción del menú (`assets/music/menu.ogg`) — pedida por el dueño

**Licencia: no consta.** `assets/music/LEEME.md` dice que falta anotar título, autor y licencia. Mientras no se anote,
no hay permiso escrito para usarla en promoción.

Medido: 219,3 s, **100,00 pulsos por minuto exactos** (un pulso cada 0,600 s, compás de 2,400 s), tempo constante de
principio a fin (en los tramos fuertes, el 96–100 % de los golpes cae a menos de 20 ms de la rejilla). Primer tiempo de
compás en 0,947 s. Está hecha para repetirse: el archivo no tiene final propio.

| Compás | Segundo | Qué pasa |
|---|---|---|
| 0 | 0,95 | Golpe de apertura |
| 1–3 | 3,3 | Calma, sin graves |
| 4–7 | 10,5 | Subida |
| 8–15 | 20,1 | Entra el bajo: estrofa |
| 16–19 | 39,3 | Estrofa con más agudos |
| 20–21 | 48,9 | Subidón |
| 22–23 | 53,7 | Sin graves; corte en 57,35 |
| **24–39** | **58,55** | **Pico**: 16 compases, dos frases de 8 casi iguales |
| 40–41 | 96,9 | Cierre sin agudos, golpes sueltos, silencio |
| 42 | 101,75 | Golpe (igual al de apertura, unos 10 dB por debajo del pico) y vuelta a empezar |

Ventanas para un montaje de 70 s (tiempos del montaje; listas completas de pulsos en `audio/ritmo_menu.json`):

| | A1: con dos empalmes (encaja con el montaje actual) | A2: sin tocar la canción |
|---|---|---|
| `musica` | `{"archivo": "../../../assets/music/menu.ogg", "desde": 8.947, "saltos": [[27.347, 36.947], [77.747, 96.947]]}` | `{"archivo": "../../../assets/music/menu.ogg", "desde": 37.747}` |
| Pulsos | 0,4 + 0,6·k | 0,4 + 0,6·k |
| Compases | 1,6 + 2,4·k | 1,6 + 2,4·k |
| Calma y subida | 0 → 11,2 | no hay: empieza en la estrofa |
| Entra el bajo | 11,2 | — |
| Subidón / sin graves / corte | 30,4 / 35,2 / 38,8 | 11,2 / 16,0 / 19,6 |
| **Pico** | **40,0** (dura hasta 59,2) | **20,8** (dura hasta 59,2) |
| **Golpe final** | **64,0** | **64,0** |

Los empalmes de A1 quitan 4 y 8 compases enteros, en línea de compás (montaje: 18,4 s y 59,2 s), con un cruce de 30 ms.
El segundo salta de un compás a otro casi idéntico (parecido 0,92); el primero, entre dos parecidos (0,79). Medido
después: la rejilla sigue en su sitio y no hay chasquido. No se ha oído.

### B) «Heroic Age», Kevin MacLeod — licencia clara (CC BY 4.0)

Crédito **obligatorio**, tal cual, en los créditos del vídeo y del juego:

> "Heroic Age" Kevin MacLeod (incompetech.com)
> Licensed under Creative Commons: By Attribution 4.0 License
> http://creativecommons.org/licenses/by/4.0/

CC BY 4.0 permite el uso comercial y modificar, con atribución y diciendo si se ha cambiado (aquí: recortada y mezclada).
El texto y la licencia salen del catálogo del autor (`incompetech.com/music/royalty-free/pieces.json`, ISRC USUAN1100848).

Medido: 97,5 s, orquesta y percusión, **130,0 pulsos por minuto** (0,4615 s; compás de 1,846 s; tres golpes por pulso),
tempo constante, 91 % de los golpes a menos de 20 ms de la rejilla.

| Segundo | Montaje (`desde` 24,655) | Qué pasa |
|---|---|---|
| 0,97 | — | Golpe de apertura y tema, fuerte |
| 26,81 | 2,16 | Golpe y calma que va creciendo |
| **52,66** | **28,0** | **Tramo más fuerte** (36 s) |
| **88,66** | **64,0** | **Último golpe**; se apaga hacia 66,3 |

`"musica": {"archivo": "audio/musica_cc/Heroic_Age.mp3", "desde": 24.655, "fundido_inicial": 2.0, "final": 64.0}`.
Pulsos del montaje: 0,311 + 0,4615·k. La imagen actual no está montada a esta música (su tramo fuerte empieza en 28 s).
La pieza entera (97,5 s) también sirve tal cual para un tráiler más largo.

Otras del mismo autor y licencia, medidas y descartadas: «Five Armies» (156 s; final que se apaga, sin golpe; compás que
cambia), «Clenched Teeth» (91 s; no empieza en calma), «Devastation and Revenge» (185 s; 49 s de calma real, pero sin
final limpio en 70 s), «Achilles» (61 s; corta).

### C) Música propia (`musica.py`)

Sin licencia de terceros, 120 pulsos por minuto, pico en 40 y golpe final en 64. El dueño la rechazó. Se usa con
`"musica": {"entra": 0.0, "pico": 40.0, "final": 64.0}`.

### No usar

`assets/music/accion.ogg` y `web/musica/`: misma situación que la del menú (licencia sin anotar). Los sonidos de
`assets/audio/origins/` marcados «Autor»: su `CREDITS.md` no dice de dónde salen.

## Efectos: fuentes y licencia

BSB = BigSoundBank.com (Joseph Sardin), **CC0 1.0**, https://bigsoundbank.com/licenses.html
(descarga: `https://bigsoundbank.com/UPLOAD/ogg/NNNN.ogg`). No pide atribución; el autor agradece
«Sonidos adicionales: Joseph SARDIN - BigSoundBank.com». «Juego» = sonidos que el propio juego calcula. «Propio» = calculado aquí.

| Evento | De qué está hecho | Origen y licencia |
|---|---|---|
| `paso` | 10 pasos de hormigón, 8 de zapatilla, 8 de grava + capa del juego | BSB 1319, 0514, 0510 · CC0; Juego («step») |
| `salto` | paso fuerte + ropa + capa del juego | BSB 1319/0514, 1104 · CC0; Juego («jump») |
| `cae` | caída grabada (hormigón, tierra, cuerpo) + golpe grave + capa del juego | BSB 1835, 1836, 1837, 2452 · CC0; Propio; Juego («land») |
| `mano` | palmadas filtradas + capa del juego | BSB 0597 · CC0; Juego («slap») |
| `desliza_*` | escoba sobre hormigón en bucle + capa del juego | BSB 0024 · CC0; Juego («roll») |
| `giro` | soplo calculado + silbidos de cuerda y vara + ropa + capa del juego | Propio; BSB 1795, 1796, 1798, 1799, 1802, 1104 · CC0; Juego («whoosh») |
| `aire_*` | viento grabado | BSB 0146 · CC0 (ya en `assets/audio/origins/amb_viento.ogg`) |
| `ambiente_*` | calle: cruce con tráfico; plaza: terrazas; azotea: ciudad lejana + viento | BSB 0608, 0526, 0680, 0146 · CC0 |
| **`suelo_roto`** | golpe sordo + hielo que cruje bajado de tono + piedras sueltas que caen + polvo (ruido) | Propio; BSB 2205, 2206, 2207 «Cracking ice», 1022 «Fall of Stone» · CC0 |
| **`derrumbe`** | retumbo grave largo + crujidos + muchas piedras + polvo | Propio; BSB 2205–2207, 1022 · CC0 |
| **`chispa`** | arco de soldadura grabado (0,2–0,4 s) + chasquidos agudos calculados | BSB 0952 «Short welds» · CC0; Propio |
| **`rayo`** | chasquido seco con zumbido que cae (calculado) + arco + trueno grabado, más bajo | Propio; BSB 0952, 3114 «Thunder #3» · CC0 |
| `riser` | ruido que sube de tono y volumen; **acaba** en su instante | Propio |
| `subdrop` | caída de graves desde su instante | Propio |
| `golpe`, `impacto_cine` | trueno + tambor + platillo calculados | Propio |
| `stinger` | acento metálico corto y brillante | Propio |
| `pajaros` | golondrinas en ciudad (3 tramos de 3 s) | BSB 3572 «Barn Swallows in the City #1» · CC0 |
| `hojas` | pisadas en hojas secas + capa del juego | BSB 2889 · CC0; Juego |
| `agua` | chapuzón grande o pequeño + capa del juego | BSB 1519, 1529 · CC0; Juego («splash») |
| `metal` | barra de acero que cae + capa del juego | BSB 1771, 0235 · CC0; Juego |
| `madera` | golpes en suelo de madera, rama que se parte + capa del juego | BSB 0165, 1300 · CC0; Juego |
| `campana`, `claxon` | los del juego, a lo lejos | Juego (`bcn_interactivo.gd`) |
| acento de corte | soplo y golpe sordo muy suaves | Propio |

`freerun/assets/audio/juego/` (la carpeta de sonidos de la otra ventana) no existía cuando se hizo esto; no se ha usado.

## eventos.json

```json
{"dura": 70.0,
 "musica": {"archivo": "audio/musica_cc/Heroic_Age.mp3", "desde": 24.655},
 "cortes": [4.0, 8.0],
 "eventos": [[10.2, "paso", 6.5], [40.0, "suelo_roto", 1.0], [40.0, "riser", 3.0]]}
```

Tiempos en segundos sobre el montaje final. Se admiten comentarios `//` al final de una línea.

| Evento | Valor | Qué suena |
|---|---|---|
| `paso` | velocidad 0–9 m/s | Un paso justo en ese instante. 4.º dato opcional: `"hormigon"`, `"zapatilla"`, `"grava"`; si no, sale del ambiente |
| `salto` | — | Despegue |
| `cae` | velocidad de caída 0–14 m/s | Caída; desde 6 m/s se añade el cuerpo |
| `mano` | fuerza 0,2–1 | Mano contra muro, barra u obstáculo |
| `desliza_ini` / `desliza_fin` | fuerza | Roce continuo |
| `aire_ini` / `aire_fin` | — | Viento que crece con el tiempo en el aire y se corta al caer |
| `giro` | 1 o 2 | Soplo de giro; su punto fuerte llega 0,12 s después |
| `ambiente_ini` / `ambiente_fin` | `"calle"`, `"azotea"`, `"plaza"`, `"parque"` | Fondo de ciudad. Dos tramos seguidos del mismo sitio se funden en uno |
| `silencio_ini` / `silencio_fin` | — | Cámara lenta: la música baja mucho y pierde agudos; queda un fondo grave |
| `suelo_roto`, `derrumbe` | tamaño 0–1 | El golpe cae en su instante; los cascotes siguen 1–3 s |
| `chispa`, `rayo` | fuerza 0–1 | Cortos y agudos, en su instante |
| `riser` | segundos de subida | Acaba en su instante |
| `subdrop`, `golpe`, `impacto_cine`, `stinger` | fuerza | En su instante |
| `pajaros`, `hojas`, `agua`, `metal`, `madera`, `campana`, `claxon` | fuerza | Detalles de entorno |

`musica` con canción grabada: `archivo`, `desde`, `saltos` (opcional), `nivel_db` (0), `fundido_inicial` (0,03 s),
`fundido_final` (1,5 s), `entra` (0) y `final` (opcional: si la canción ya da un golpe ahí, el `golpe` solo lo refuerza).
No se estira nunca. Otros campos: `"semilla"`, `"nivel_ambiente_db"`.

`cortes`: como mucho un acento cada 3,5 s, nunca junto a un `golpe` ni dentro de un `silencio`.

## Cómo mezcla

- Pasos: 8–10 grabaciones por suelo sin repetir las dos últimas, tono ±6 %, volumen ±1,5 dB, pies alternos.
- Los efectos suben hasta 6 dB cuando la música va cargada entre 1 y 6 kHz; la música baja hasta 3 dB mientras hay efectos.
- La canción grabada se lleva siempre al mismo nivel de partida (su tramo fuerte a −13,5 dB) antes de mezclar.
- Salida: estéreo, 48 kHz, 16 bits, duración exacta, −14 LUFS, pico real ≤ −1,1 dBTP (medido con `ffmpeg ebur128`).
- Al comprimir a AAC u OGG el pico real sube (aquí, hasta 2,7 dB con OGG muy comprimido): hay que medir otra vez el vídeo final.

## Medidas de las pruebas (eventos reales del montaje v3 + sonidos nuevos, 70 s)

| | A: canción del menú (A1) | B: «Heroic Age» |
|---|---|---|
| Formato | 2 canales, 48 kHz, 16 bits, 70,000 s | igual |
| Sonoridad / rango | −14,0 LUFS / 9,5 LU | −14,1 LUFS / 8,3 LU |
| Pico real | −1,2 dBTP | −1,2 dBTP |
| Limitador, máximo | 2,9 dB en 40,0 s | 5,6 dB en 40,0 s |
| Pasos sobre la música (1–6 kHz, mediana) | +3,3 dB (5 de 66 tapados) | +7,3 dB (0 tapados) |
| Caídas | −0,7 dB (10 de 16 tapadas en esa banda) | +7,1 dB (1 de 16) |
| Giros / chispas | +4,7 / +3,0 dB | +9,2 / +7,7 dB |
| Suelo roto / rayo | +4,1 / +9,2 dB | +12,2 / +14,3 dB |
| Correlación izquierda/derecha | 0,68 | 0,26 (música muy abierta: en un altavoz solo pierde cuerpo) |
| Eventos de golpe sin energía clara | 4 de 169 | 4 de 169 |

- El máximo del limitador cae donde coinciden `suelo_roto` + `subdrop` + final del `riser` (40,0 s).
- Los eventos señalados: dos pasos justo tras el `suelo_roto` de 58,7 s (los tapan sus cascotes), un salto pegado a una
  mano (55,1 s) y, según la prueba, el rayo de dentro de la cámara lenta o una mano junto al golpe de 40 s.
- Control: con 12 eventos falsos de los tipos nuevos donde no suena nada, `comprueba.py` señala los 12.
- El aviso «ambiente sin sonido» en tramos de 1–2,5 s era un fallo de `comprueba.py` (medía una ventana vacía), no de
  la mezcla: esos fondos están entre −22 y −27 dB. Corregido.
- El archivo de eventos real trae cuatro `aire_fin` sin `aire_ini` (18,20; 27,35; 31,93; 38,37 s): se avisan y no se usan.

## Límites conocidos

- Sin escuchar no se puede saber si la música emociona, si los empalmes de A1 se notan, ni si los timbres encajan con la imagen.
- El «golpe final» de la canción del menú es moderado (unos 10 dB por debajo de su pico): el peso lo pone el `golpe` de la mezcla.
- En la subida y la estrofa de la canción del menú los golpes más marcados van 30–40 ms por delante de la rejilla (un fotograma a 30 i/s).
- Chispas, rayos y suelo roto son montajes de grabaciones afines (soldadura, trueno, hielo, piedras) y síntesis, no grabaciones del hecho real.
- Los ambientes están grabados en Francia (plaza de Chartres, París de noche; el cruce no indica lugar); en la plaza hay murmullo en francés.
- No hay grabaciones de roce de zapatilla en muro ni de mano en barra metálica: se imitan con escoba sobre hormigón y palmadas filtradas.
- Los sonidos del juego son muy cortos y de 22 kHz; van como capa baja debajo de las grabaciones.
- No se tiene en cuenta la distancia ni la posición de la cámara: todos los efectos suenan igual de cerca.
