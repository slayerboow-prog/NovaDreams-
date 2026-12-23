# PROJECT FREERUN — Estado del proyecto (21-12-2026)

Resumen para revisar qué falta. Datos sacados del propio código del repositorio
(`freerun/`), no de memoria. Donde algo no está verificado, se indica.

---

## 1. Qué es

Juego móvil de **parkour, freerunning y tricking** en 3D, en tercera persona. Se juega sobre todo
en el **navegador del móvil** (iPhone 15 Pro Max del autor) y también se exporta a Android.

- **Web (publicada):** https://slayerboow-prog.github.io/NovaDreams-/
- **Última versión publicada:** 2026.12.18-f. Hay cambios ya hechos y probados, pendientes de publicar
  (rondada, fin de desafíos, distancias de los saltos).
- **Repositorio:** `slayerboow-prog/novadreams-`, carpeta `freerun/` (las carpetas `roblox/` y `pagos/`
  son proyectos aparte).

## 2. Tecnología y construcción

| Parte | Detalle |
|---|---|
| Motor | **Godot 4** (código compatible con 4.4; la integración continua compila con 4.5.1) |
| Renderizador | `gl_compatibility` (WebGL 2 / OpenGL ES 3), elegido por compatibilidad móvil |
| Lenguaje | GDScript. **~44.700 líneas en 89 scripts** |
| Exportación | Web (PWA con service worker), Android (`com.projectfreerun.game`, v0.1.0). Hay un preset de iOS, sin probar |
| Publicación | GitHub Actions: compila y despliega la web en GitHub Pages en cada fusión a `main` |
| Online | **Supabase**: función Edge «cups» (registro, emparejamiento, resultados validados en el servidor) y Realtime (pose del rival 8 veces/s) |
| Guardado | Local: `user://save.cfg` (progreso, récords) y `user://settings.cfg` (ajustes) |
| Pruebas | Batería automática: **963 pruebas** de juego, **249 criterios** de aceptación de trucos, 136 del Creator y 50 del circuito de movimiento (47 pasan; fallan el trepado y las caídas laterales). Se juega con el personaje real y la física real |

### Arquitectura (carpetas de `scripts/`)

| Carpeta | Archivos | Qué hace |
|---|---|---|
| `player/` | 10 | **Núcleo de movimiento** (`player_controller.gd`, 5.500 líneas), control aéreo de trucos (`trick_system.gd`), animación procedural del cuerpo (`body_rig.gd`, 3.500 líneas), habilidades de suelo (rondada, flic-flac, rueda…), encadenamientos, sensores de obstáculos con raycasts, parámetros de movimiento |
| `input/` | 4 | Teclado, mando, ratón y táctil se convierten en una única «intención» por fotograma. Reconocedor de gestos dibujados |
| `ui/` | 21 | Controles táctiles (2.700 líneas), menús con estilo propio dibujado por código, HUD, mapa, tienda, ajustes, logros, resultados, cuenta atrás |
| `level/` | 14 + 6 | Isla y distritos, recorridos diseñados a mano, Parque Extremo (Desafíos), generador procedural de circuitos con validador físico |
| `competitive/` | 8 | Sistema de copas (CUP SYSTEM), modos 1 contra 1, rival con IA, juez, arena competitiva, online |
| `core/` | 15 | Juego, guardado, ajustes, RPG (niveles, atributos, habilidades), logros, pase de temporada, desafíos diarios, tienda, repetición |
| `camera/` | 2 | Cámara en tercera persona y director de cámara cinematográfico |
| `combo/` | 2 | Combos con multiplicador y medidor FLOW |
| `world/` | 3 | Peatones (multitud barata para móvil), NPC cercanos, coleccionables |
| `fx/` | 1 | Efectos de sonido **sintetizados por código** |

**Principio de diseño:** un único controlador de movimiento para todo (jugador, rival y peatones usan
la misma física). Casi todo se **genera por código**: geometría del mundo fusionada por material para
el móvil, interfaz dibujada con primitivas y personaje animado proceduralmente.

### Recursos

- **Personaje:** modelos `.glb` propios (atleta realista y un héroe de estilo anime, generado con
  herramientas propias en `tools/hero*`). La tienda tiñe la ropa.
- **Captura de movimiento:** 28 clips en `assets/mocap`, convertidos a JSON: CMU (backflip, rueda,
  webster), Mixamo (front flip, butterfly, voltereta, speed vault, balanceo en barra, aterrizaje
  fuerte, reposos…) y UAL (locomoción, escalada, deslizamiento). La mayor parte de los trucos se anima
  **de forma procedural**, combinando poses en `body_rig.gd`.
- **Texturas:** ~4,5 MB, generadas con script (`tools/gen_world_textures.py`).
- **Audio:** no hay archivos de audio ni música; solo efectos sintetizados por código.

## 3. Modalidades (menú principal)

El menú tiene **4 modalidades**, cada una con identidad propia:

1. **HISTORIA.** Mundo abierto con recorridos diseñados pieza a pieza: **23 recorridos** en 5 tipos
   (urbano, vertical, mortales, acrobacias avanzadas, parkour + mortales), con fichas técnicas en
   `docs/RECORRIDOS.md`. Cuenta atrás 3-2-1-¡YA!, cronómetro y panel de NIVEL SUPERADO. Algunos
   recorridos piden nivel y atributos mínimos.
2. **COMPETITIVO (PROFECT ARENA / CUP SYSTEM).**
   - Modos 1 contra 1: **Flip** (batalla de trucos puntuada por un juez), **Race** (carreras:
     Sprint del Parque, Slalom Técnico, Línea Alta) y **Battle**.
   - 3 dificultades (Fácil, Normal, Difícil), escenarios Playa / Césped / Asfalto, copas, ligas,
     temporadas, recompensas estéticas (títulos, emblemas, celebraciones) e historial.
   - El rival usa exactamente la misma física que el jugador. Hay modo online sobre Supabase.
3. **DESAFÍOS (Parque Extremo).** Pruebas de obstáculos sobre el mar, estilo Ninja Warrior /
   Wipeout, con 5 mundos:
   - Islas a la Deriva (plataformas móviles)
   - Los Molinos (obstáculos giratorios)
   - El Desafiador (prueba combinada)
   - Selva de Anillas (balanceo y equilibrio)
   - La Muralla (muros y vigas)

   Tienen baldosas que se hunden, rodillos, péndulos, puntos de control, caídas al agua, estrellas
   por tiempo y caídas, récords, monedas y XP.
4. **ENTRENAMIENTO LIBRE.** Arena FREERUN (circuito fijo de práctica), circuitos **generados
   proceduralmente** y zonas libres (Tricking, Water Tricks, Playa, Gimnasio de parkour, Freestyle).

**Generador procedural de circuitos.** Una biblioteca de obstáculos con metadatos, un planificador de
ruta y un validador físico que comprueba cada salto con los valores reales del personaje. Incluye un
«AI Level Designer» (planificador + crítico + análisis del espacio) y un bot que recorre el circuito
para validarlo. La arena costera rodea los circuitos generados.

## 4. Mundo

Isla ovalada con mar alrededor y **6 distritos**:

| Distrito | Identidad |
|---|---|
| Origins | Hormigón brutalista, muros, la Torre, pilares |
| Neon District | Ciudad vertical nocturna, rótulos, viaducto |
| Skyline | Rascacielos, núcleo de escaleras a 48 m, puentes |
| Urban City | Centro, residencial, industrial, azoteas |
| Mediterranean | Paseo, playa con boya, puerto, calas, acantilados de 3 a 30 m |
| Academy | Gran pabellón de entrenamiento profesional |

También hay una rotonda central con corona, una circunvalación costera, un faro, muelle y barcos, y
peatones. Una prueba automática comprueba que **todo el mapa se puede recorrer haciendo parkour**.
Hay mapa con vista aérea real y marcador de destino estilo GTA, y atmósfera por distrito (cielo,
niebla, luz).

## 5. Movimientos

La biblioteca interna (menú de pausa → Movimientos) lista **124 entradas**: **95 «ok»**, 12 «parcial» y
17 «pendiente». Ojo: algunas marcadas «pendiente» ya existen en el juego (Palm Flip, Dive Roll), así
que esa lista **necesita actualizarse**.

| Categoría | Ejemplos |
|---|---|
| Vaults (13) | Speed, Kong, Double Kong, Kong Up, Kash, Thief, Turn, Reverse, Lazy, Dash… |
| Precisión (8) | Precision Jump, Long Jump, Cat Leap, saltos a vallas y barras |
| Paredes (8) | Wall Run, Tic-Tac, Wall Flip, Palm Flip, Wall Jump |
| Escalada (7) | Agarre de borde, colgarse, subir, saltos desde colgado |
| Barras (10) | Balanceo libre, de barra a barra, Underbar |
| Mortales (13) | Backflip, Frontflip, dobles, triples y cuádruples desde altura |
| Laterales (3) | Sideflip, Aerial |
| Aerials y Websters (4) | Webster, Aerial, Aerial Twist |
| Gainers (5) | Gainer, Kong Gainer, Chutada |
| Corks (5) | Cork, Cork 720 |
| Butterfly y patadas (7) | Butterfly, Patada 360/540/720/900/1080, Tornado |
| Ruedas, rondadas y handsprings | Rondada, Flic-flac, Rueda, Macaco, Paloma |
| Rolls y recepciones (6) | Safety Roll, recepciones perfectas, limpias o malas, caídas |
| Combos (16) | Rondada + flic-flac + mortal, encadenamientos con rebote |

**Sistemas de trucos:**
- Ejes de giro independientes (mortal, lateral, tirabuzón y giro). La forma del cuerpo se ajusta sola:
  1 tirabuzón encogido, más de 1 estirado, cork con su postura propia.
- Encadenamientos con transferencia de rebote.
- Recepción perfecta, limpia o mala, con daño por caída.
- Ventanas de enlace para combos.
- Límites físicos realistas: como mucho 2 mortales de suelo a suelo; los mortales normales caen a
  1,85 m como mucho desde cualquier altura.

## 6. Controles (móvil)

- Varios esquemas: doble joystick (por defecto), botonera, botonera por páginas y modo gestos
  (dibujar trazos en el joystick).
- Joystick de movimiento y, abajo a la derecha, SALTO con cinco trucos alrededor y un botón pequeño (⇄)
  que los cambia por otros cinco (tres juegos). Los vaults salen solos con SALTO según el obstáculo y
  la velocidad; mantenido, Kong. Detalle en `docs/CONTROLES_Y_PARKOUR.md`.
- Editor de controles: mover botones y elegir qué movimiento lleva cada hueco.
- Ajustes de sensibilidad, zurdos, cámara lenta en tirabuzones y cámara de despegue.

## 7. Progresión y economía

- **RPG:** niveles y XP, **9 atributos** (salud, concentración, fuerza, giro de mortal, giro de
  tirabuzón, equilibrio, aterrizaje, resistencia, técnica) y ventana de reparto de puntos.
- Salud, lesiones, game over, zonas seguras, curación, resistencia (sprint) y concentración (Focus Mode).
- Árbol de habilidades que se desbloquean por nivel y atributos.
- Coleccionables, desafíos diarios (3 al día) y logros con premio en monedas.
- Pase de temporada de 30 niveles.
- Tienda **sin dinero real**: equipaciones de color pagadas con monedas, con pestañas de personajes,
  skins, efectos y monedas.
- Récords y repetición de los últimos segundos.

## 8. Cámara y efectos

- Cámara en tercera persona con director cinematográfico: estados por acción, cámara de despegue,
  control en espacios estrechos y recentrado con doble toque.
- Efectos de partículas (meta, salpicaduras) y rótulos de trucos con estilo propio.
- Indicador en directo del truco: nombre, vueltas y fase.
- Ajustes de gráficos por calidad.

## 9. Problemas conocidos y pendientes (lo que sé que falta)

**Calidad y rendimiento**
- **FPS en el móvil:** el autor quiere 60 fps estables en calidad alta en su iPhone y aún **no se
  consigue**. El juego va mejor en PC que en el móvil.
- **Animaciones de parkour y escalada** (vaults, subir muros, colgarse) mejorables: el autor las pide
  más naturales.
- **Calidad visual de los escenarios:** se pide acabado «AAA» en la Arena FREERUN (réplica de una
  imagen de referencia, tarea abierta) y en los Desafíos (segunda fase de refinamiento abierta).

**Contenido y funciones**
- **Audio:** efectos sintetizados. El sistema de música está hecho; faltan los dos archivos de audio.
- **Movimientos pendientes o parciales:**
  - Pendientes: Gate Vault, Stride, Wall Spin, Cat Leap 180, Barrel Roll, Back Roll, Barani,
    Layout/Pike, Master Scoot, Axe Kick/Frisbee, Side Handspring, One Arm Round-off, Gumbi,
    360 Kong/Screwdriver, Palm Spin/Cast Gainer.
  - Parciales: Wall Full, Back 1.5/Double Full/Full In, Arabian, Rudi, Wall Sideflip, Aerial Twist,
    Double Aerial, Cork 540/1080, 720-1080 de patada, BHS Twist, Triple Cork.
- **Ajustes, Online, Tienda, Logros y pantallas de fin:** hechos en parte; tarea abierta para terminarlos.
- **iOS nativo:** hay preset de exportación, pero no se ha probado; hoy se juega en el navegador.
- **Online:** implementado sobre Supabase (emparejamiento por copas y pose del rival en tiempo real),
  pero no se ha probado con muchos jugadores reales a la vez.

**Producción**
- No hay tutorial guiado completo para jugadores nuevos (hay biblioteca de movimientos y avisos).
- Sin monetización real (decisión del autor: la tienda usa solo monedas del juego).
- Sin analíticas de uso ni sistema de reporte de errores desde el móvil.

## 10. Forma de trabajar

- Cada cambio se prueba con la batería automática antes de publicar. Las pruebas juegan con el
  personaje real (por ejemplo: «el mortal desde un muro de 3 m cae a ≤1,95 m», «REPETIR y MENÚ
  PRINCIPAL responden al toque»).
- La versión se ve en el menú de pausa (`const VERSION` en `scripts/ui/game_ui.gd`).
- Se publica en la web solo cuando el autor lo autoriza.
