# Generador procedural de circuitos

Diseña recorridos de parkour, freerunning y tricking por semilla: primero planifica la ruta,
después coloca las piezas con las distancias medidas con el personaje real, valida cada maniobra
con las físicas del juego y mide el flujo. Nunca cambia las físicas: si algo no cumple, cambia el
circuito.

## Archivos

| Archivo | Qué hace |
|---|---|
| `scripts/level/procgen/obstacle_library.gd` | Biblioteca de obstáculos con metadatos (medidas, maniobras compatibles, apoyo, recepción, carrera previa, despegue, velocidad de entrada y salida, espacio libre, aterrizaje, entornos, dificultad) y los entornos (materiales por función, recepción, pesos de cada familia). |
| `scripts/level/procgen/parkour_physics.gd` | Validador físico. Usa MoveTuning, TrickSystem, ChainSystem, SkillLibrary y PlayerController.DISABLED_SKILLS. Comprueba geometría, física, ejecución, recepción y enlace: vaults, subidas, trepadas, wall run, saltos entre azoteas, precisiones, caídas e impacto, mortales (tiempo de vuelo frente al giro, regla de 2 mortales de suelo a suelo, impacto y alcance de la recepción) y cadenas de tricking. |
| `scripts/level/procgen/procedural_course_generator.gd` | Planificador de ruta, catálogo de secciones, construcción con CourseLane, rutas alternativas, reintentos con subsemillas y métricas de flujo. |
| `scripts/level/procgen/proc_course_host.gd` | Construye el circuito en marcha sobre el mar del este de la isla (x 195-260, sin edificios, rocas ni carreteras) y lo registra: cronómetro y tramos (CourseTracker), espuma y escaleras del jugador, bot de pruebas. Al generar otro, quita el anterior. |

Modificados:

- `scripts/level/courses.gd`: `Courses.generated` y `by_id`, para encontrar el circuito generado.
- `scripts/ui/kit_menu.gd`: Desafíos → «Circuito generado» → Fácil / Normal / Difícil / Experto.
- `tests/test_runner.gd`: `t_procgen`.

Los 23 recorridos manuales, Courses, CourseLane, CourseDesigns, WorldBuilder, WorldKit, los
controles y las físicas no cambian.

## Uso

```gdscript
var g := ProceduralCourseGenerator.generate(seed, {"env": "urbano", "diff": 1, "modules": 8, "density": 0.6, "branches": true})
# g.ok, g.def (formato Courses), g.report (plan, comprobaciones, métricas, firma)
ProcCourseHost.spawn(game, seed, opts)     # construye y registra en el juego
```

- `env`: urbano, industrial, gym, playa, costa o mixto.
- `diff`: 0 Fácil, 1 Normal, 2 Difícil, 3 Experto.
- `modules`: número de secciones, que fija la longitud.
- `density`: de 0 a 1; reduce la holgura de carrera entre secciones. Es independiente de la dificultad.

## Secciones

| Familia | Secciones |
|---|---|
| Vaults | step, speed |
| Barandillas | lazy (diagonal), thief (recta) |
| Kong | kong, kash, double kong |
| Precisión | subida a una plataforma, precisión a un bloque y bajada |
| Vertical | trepada de 2,2-2,6 m y bajada; kong up a un bloque de 1,3 m; barra con lache |
| Wall run | subida a una tarima, wall run y wall jump |
| Azoteas | escalera a 3 m, salto entre edificios de 3 m y bajada |
| Mortales | adelante, atrás y lateral desde 0,8-1 m; full y front full desde 2,6-3 m; doble desde 4 m (solo Experto) |
| Tricking en llano | aerial, webster, gainer, sideflip y cork, separados unos 8,5 m |
| Truco de pared | palm flip y wall flip |
| Combinación de suelo (gimnasio, playa, mixto) | en colchonetas de 14 m: rondada → mortal atrás (Fácil), rondada → flic-flac → mortal atrás (Normal), con dos flic-flacs (Difícil), rondada → flic-flac → doble mortal atrás (Experto). Se valida con ChainSystem (técnicas habilitadas y enlaces). Después no puede ir un wall run, y se dejan 5 m para darse la vuelta |
| Final al mar (solo playa y costa, siempre la última) | escalera a un muelle de madera de 12-16 m sobre el mar; desde la punta, salto (Fácil), mortal adelante o atrás desde 1,6 m (Normal) o doble mortal atrás desde 3 m (Difícil y Experto). Al construirlo se comprueba que la caída es agua de verdad |

Todas las secciones empiezan y acaban en el suelo del recorrido. Usan las piezas y distancias de
CourseLane, que ya están calibradas con los 23 recorridos manuales.

## Planificación

- Pesos por entorno, por ejemplo: más mortales y tricking en el gimnasio y la playa, más trepadas y precisiones en la costa, más kong y vertical en la zona industrial.
- La dificultad filtra las secciones y empuja hacia las de su nivel.
- Penalizaciones de repetición: nunca la misma sección dos veces seguidas, misma familia ×0,3, par ya usado ×0,3 y uso global 1/(1+1,5·n).
- Carrera entre secciones: el máximo entre la carrera que pide la técnica y la que hace falta para llegar a la velocidad de entrada (desde la velocidad de salida de la anterior), más una holgura según la densidad.
- Rutas alternativas: junto a un vault, barandilla o kong, a veces (≈ 1 de cada 4 circuitos) hay una ruta alta a la derecha: bloque de 1 m al que se sube, precisión de 1,8 m al segundo bloque y vuelta al carril. Va al lado del obstáculo, con la carrera previa alargada a 8,5 m para poder desviarse, nunca tras una caída (azotea, mortal, trucos) ni antes de una pared o barra, y nunca dos seguidas. Su guion para el bot queda en `def.alt_routes`.
- Tramos marcados en el suelo cada dos secciones.

## Métricas de flujo (por circuito)

Duración, tiempo activo y muerto, porcentaje activo, número de interacciones, hueco medio y máximo
entre interacciones, huecos de más de 2 s, cadenas (interacciones a menos de 1,5 s) y decisiones.
Si el hueco máximo pasa de 3 s, o falla alguna comprobación, se repite con otra subsemilla.

## Dificultad, nivel y estadísticas del atleta

Las dificultades de los circuitos generados se desbloquean con el nivel del atleta y sus
estadísticas (`Progression.COURSE_REQ`). El atleta inicial termina tranquilo un circuito Fácil;
para los demás hay que subir de nivel y repartir puntos:

| Dificultad | Secciones | Nivel | Resistencia | Fuerza | Equilibrio | Aterrizaje | Giro volteta | Giro tirabuzón | Salud | Puntos |
|---|---|---|---|---|---|---|---|---|---|---|
| Fácil   | 6  | 1  | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0  |
| Normal  | 8  | 4  | 2 | 1 | 1 | 1 | – | – | – | 5 (nivel 4 da 6)   |
| Difícil | 10 | 8  | 4 | 2 | 2 | 2 | 2 | – | 1 | 13 (nivel 8 da 14) |
| Experto | 12 | 14 | 6 | 3 | 3 | 3 | 4 | 3 | 2 | 26 (nivel 14 da 26) |

- En el menú las dificultades sin cumplir salen con candado y al tocarlas se ve lo que falta.
- Dentro de un circuito (cronómetro en marcha) la resistencia se gasta a la mitad
  (`RpgSystem.COURSE_DRAIN_MULT`), solo con el modo supervivencia activo.
- El generador simula la resistencia del recorrido con la del atleta mínimo de esa dificultad
  (`Progression.course_stamina`) y exige terminar con al menos un 10 % (`stamina.finish`); si no,
  reintenta con un plan más corto.

## Pruebas (`t_procgen`)

- 600 circuitos (6 entornos × 4 dificultades × 25 semillas) pasan el validador. Hueco medio 0,92 s y máximo 2,22 s.
- 600 firmas estructurales distintas de 600.
- Misma semilla da el mismo circuito; otra semilla da otro.
- Solo aparecen secciones de su entorno y dificultad.
- Playa y costa siempre acaban con el final al mar, y ningún otro entorno lo tiene.
- El personaje real (CourseBot, con la botonera de serie) completa circuitos urbano Normal, gimnasio Normal, costa Normal, playa Fácil y playa Experto (con caída al agua), y mixto Experto con doble mortal.
- La combinación de suelo la hace el bot como un jugador con la botonera: cada botón (FLIC-FLAC, ATRÁS) se pulsa a mitad de la habilidad anterior y queda en cola. Se comprueba en gimnasio Normal y Experto (doble), y antes se probó en las 4 dificultades de gimnasio y playa (8 de 8 sin caídas).
- Tras un wall run no puede ir ni un mortal desde plataforma ni la combinación: el personaje cae rodando y fuera del carril, y el bot se estrelló dos veces. Además se deja al menos 7 m de carrera antes de la siguiente sección para volver al carril. Sin ese margen, el bot falló un mortal.

## Limitaciones conocidas

- Las métricas de flujo son un modelo (aceleración y duración de cada técnica), no una medida del juego. El bot sí recorre de verdad una muestra.
- El bot recorre la ruta principal y, en las pruebas, también rutas altas (`CourseBot.with_alt_route`). Solo prueba la primera ruta alta de cada circuito.
