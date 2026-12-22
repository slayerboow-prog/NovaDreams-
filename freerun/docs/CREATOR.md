# FREERUN CREATOR — editor de mapas de los jugadores

Modo independiente para construir circuitos de parkour, probarlos con el atleta real y guardarlos.
Menú: **MODOS → FREERUN CREATOR**.

## Estado por fases

| Fase | Contenido | Estado |
|---|---|---|
| A · Arquitectura | Mundo propio lejos de la isla, formato de mapa versionado, catálogo, guardado | ✅ hecho y probado |
| B · Editor y biblioteca | 85 piezas en 11 familias (incluida la cama elástica con rebote real), añadir, seleccionar, mover, girar, escalar, duplicar, copiar/pegar, multiselección, grupos, deshacer/rehacer (120 pasos), cuadrícula, medidas exactas, acabados | ✅ hecho y probado |
| C · Controles móviles | 1 dedo: arrastrar pieza u orbitar; 2 dedos: pellizcar (zoom), girar (vista), desplazar. Paneles por pestañas | ✅ hecho y probado (gestos simulados) |
| D · PROBAR MAPA | Atleta real, cuenta atrás, cronómetro, checkpoints, meta, récord, caídas al agua, plataformas móviles que llevan al atleta, obstáculos que derriban; vuelta al editor con la misma vista y el mismo historial | ✅ hecho y probado |
| E · Guardado | Guardado automático cada 15 s y al salir, copia de seguridad `.bak`, recuperación si el archivo se corrompe | ✅ hecho y probado |
| F · Publicación y comunidad | DESCUBRIR MAPAS, valoraciones, validación en el servidor | ✅ servidor desplegado y probado con peticiones reales |
| G · Competición | Récords online, clasificaciones, fantasmas, retos semanales | ⏳ pendiente; los récords locales por mapa ya funcionan |

## Archivos

- `scripts/creator/creator_catalog.gd` — catálogo de piezas: geometría, acabados permitidos, límites de tamaño y mecanismos.
- `scripts/creator/creator_map.gd` — formato del mapa, migración y **validación** (la misma que aplica el servidor).
- `scripts/creator/creator_store.gd` — guardado en `user://creator/` (`<id>.frmap` en JSON comprimido, copia `.bak` e índice).
- `scripts/creator/creator_world.gd` — construye el mapa (escenario, piezas, mecanismos, zonas funcionales).
- `scripts/creator/creator_editor.gd` — cámara, selección, gestos, deshacer/rehacer y operaciones.
- `scripts/creator/creator_ui.gd` — pantallas: proyectos, editor, biblioteca, ajustes de pieza y de mapa, resultado.
- `scripts/creator/creator_mode.gd` — entrada y salida del modo, PROBAR MAPA y reglas de la carrera.
- `scripts/creator/creator_kit3d.gd` — materiales y primitivas del Creator (hormigón con juntas y taladros, metales, tintes); amplía `WorldKit` sin modificarlo.
- `scripts/creator/creator_stage.gd` — distrito portuario alrededor de la plataforma (sin colisión) y pintura del suelo.
- `scripts/creator/creator_preview.gd` — estudio de una pieza: vista 3D del panel de propiedades y miniaturas.
- `tools/creator_thumbs.tscn` — regenera `assets/ui/creator/*.png` desde las piezas reales (`xvfb-run -a godot --rendering-driver opengl3 res://tools/creator_thumbs.tscn [-- pieza…]` y después `--import`). Lanzarlo al cambiar el aspecto de una pieza.
- `tests/test_creator.gd` — 134 pruebas automáticas.

## Formato del mapa (versión 1)

```json
{ "v": 1, "id": "loc_…", "name": "…", "author": "…", "desc": "", "tags": [], "diff": 2,
  "created": 0, "updated": 0, "next": 12,
  "env": { "sky": "dia|tarde|noche", "ground": "arena_deck|…", "size": 120, "sea": true },
  "objs": [ { "i": 1, "t": "platform", "p": [x, y, z], "r": [rx, ry, rz], "s": [ancho, alto, largo], "m": "material", "g": 0, "c": {} } ] }
```

- `p` es el centro de la base de la pieza; las piezas con dirección (salida, meta, rampas…) miran hacia −Z.
- `kind` es el tipo de nivel, `rules` sus condiciones `{time, falls, stars}` y `est` el tiempo de la vuelta del creador.
- `g` es el grupo (0 = ninguno). `c` guarda los ajustes del mecanismo (recorrido, ciclo, desfase, eje…), el orden del checkpoint o la acción de la zona.
- Al cargar, `migrate()` completa campos de versiones anteriores.

### Límites (comprobados en `validate()`)

| Límite | Valor |
|---|---|
| Piezas | 800 |
| Luces | 24 |
| Mecanismos | 60 |
| Checkpoints | 30 |
| Área | ±150 m; altura de −10 a 80 m |
| Nombre / descripción / etiquetas | 40 / 280 caracteres / 6 |
| Salida y meta | como mucho una de cada; para publicar, obligatorias |

Las piezas, tamaños, materiales y ajustes que no estén en el catálogo se rechazan. Esto evita mapas imposibles o manipulados.

## Rendimiento (medido en las pruebas)

Mapa de 600 piezas en el ordenador de pruebas (sin tarjeta gráfica; no son cifras de móvil): entrar en el Creator y abrir el editor 0,9–1,0 s (unos 0,4 s son el escenario, que se construye una vez y se reutiliza), PROBAR MAPA 0,3–0,4 s y 58 llamadas de dibujo fijas tras fusionar. Las piezas iguales se copian compartiendo malla. Los mecanismos siguen aparte porque se mueven.

## Interfaz (rediseño visual)

Pantallas, todas con el kit `CK` (`scripts/creator/creator_kit.gd`): paneles azul marino
translúcidos, amarillo para la acción principal, azul eléctrico para la secundaria, tipografía
Barlow Condensed e iconos vectoriales propios.

| Pantalla | Qué tiene |
|---|---|
| Portada | menú lateral de modalidades, escenario 3D real («Parque de muestra», `creator_showcase.gd`) con el atleta, ENTRAR y DESCUBRIR MAPAS |
| Mis mapas | filtros TODOS / PUBLICADOS / LISTOS / BORRADORES, tarjetas con portada real (se generan solas si faltan), EDITAR / duplicar / borrar, CREAR NUEVO (explanada vacía o parque de ejemplo) |
| Editor | grupos flotantes sobre la escena (sin barra negra); biblioteca plegable con categorías y fotos de las piezas reales; propiedades con vista 3D, posición / rotación / medidas con − y + (mantener = repetir, un solo deshacer) y teclado numérico, material, 12 colores (`c.col`) y ajustes del mecanismo; herramientas SELECCIÓN, MOVER, ROTAR, ESCALAR, ALTURA, DUPLICAR, AGRUPAR, ELIMINAR y cuadrícula; palanca para recorrer el mapa. En pantallas 16:9 solo se abre un panel lateral a la vez |
| Probar mapa | cronómetro y récord, checkpoints, VOLVER AL EDITOR; resultado con REPETIR / EDITOR / PUBLICAR |
| Publicar | portada (NUEVA PORTADA), comprobaciones, nombre, descripción, dificultad, etiquetas, PÚBLICO y PERMITIR COPIAS |
| Descubrir | orden (populares, recientes, mejor valorados, más jugados, favoritos), búsqueda, tarjetas con portada, autor, valoración y partidas, ficha con JUGAR / CLASIFICACIÓN / COPIAR Y EDITAR |
| Clasificación | GLOBAL / ESTA SEMANA / MIS TIEMPOS y la posición propia |

Escenario: la plataforma de construcción está rodeada de un fondo costero sin colisión
(`ArenaBuilder.creator_backdrop`): paseo con palmeras, ciudad de estuco, torres, puerto con grúas
y contenedores, faro, barcos, montañas y nubes.

Servidor de mapas desplegado en Supabase (22/12/2026): migración `20261222_creator_maps.sql` y
función `creator`. Probado de punta a punta con un perfil de prueba (borrado después): publicar,
listar, descargar, rechazo de un tiempo imposible, récord y clasificación, no poder valorar el
propio mapa y retirar. No hay clasificación de amigos (el juego no tiene sistema de amigos).

El acabado de las piezas (guías, bastidores, tirantes, herrajes) está en `CreatorCatalog._detail()`:
es solo dibujo, sin colisión, para que los mapas ya creados se jueguen exactamente igual.

## Hacia un creador de niveles completo (auditoría del 22/12/2026)

**Ya existía:** editor 3D con cuadrícula o libre, transformaciones, grupos, selección múltiple, copiar y pegar, deshacer, autoguardado, 71 piezas, 7 mecanismos, prueba con cronómetro, publicación verificada, Descubrir, valoraciones, favoritos y clasificaciones.

**Faltaba:** relación entre piezas, propulsores, trampas, puertas, coleccionables, vistas, probar a mitad de recorrido, tipo de nivel y condiciones, comentarios, seguir a creadores, perfiles, filtros y una guía de primeros pasos.

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Señales entre piezas, 14 piezas con comportamiento, 11 familias, vista aérea y del jugador, probar desde aquí | Hecha |
| 2 | Tipo de nivel, tiempo máximo, caídas, estrellas y tiempo estimado | Hecha |
| 3 | Comunidad: comentarios, seguir, perfiles, estadísticas y filtros (cambia el servidor) | Pendiente |
| 4 | Más terreno y superficies, guía de primeros pasos, animaciones de la interfaz | Pendiente |
| 5 | Ambientes nuevos y rendimiento en móvil real | Pendiente |

### Señales

- Emisores: pulsador, sensor, temporizador, combinador, estrella y checkpoint. `c.out` guarda los ids de las piezas que encienden (máximo 8).
- Una pieza sin conexiones funciona sola. Conectada, funciona mientras le llega alguna señal; con `c.inv = 1`, al revés.
- `CreatorLogic` avanza un eslabón por paso de física: las cadenas funcionan y un bucle no bloquea el juego.
- Las piezas con comportamiento están en `creator_parts.gd` (ficha y geometría) y `creator_logic.gd` (lo que hacen).
- Empezar o repetir una partida pone todas las señales a cero.

### Probar desde aquí

Empieza en la pieza elegida. No guarda récord ni da el mapa por completado: para publicar hay que hacerlo desde la salida.
