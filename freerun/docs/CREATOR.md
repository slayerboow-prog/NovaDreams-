# FREERUN CREATOR — editor de mapas de los jugadores

Modo independiente para construir circuitos de parkour, probarlos con el atleta real y guardarlos.
Menú: **MODOS → FREERUN CREATOR**.

## Estado por fases

| Fase | Contenido | Estado |
|---|---|---|
| A · Arquitectura | Mundo propio lejos de la isla, formato de mapa versionado, catálogo, guardado | ✅ hecho y probado |
| B · Editor y biblioteca | 71 piezas en 6 categorías (incluida la cama elástica con rebote real), añadir, seleccionar, mover, girar, escalar, duplicar, copiar/pegar, multiselección, grupos, deshacer/rehacer (120 pasos), cuadrícula, medidas exactas, acabados | ✅ hecho y probado |
| C · Controles móviles | 1 dedo: arrastrar pieza u orbitar; 2 dedos: pellizcar (zoom), girar (vista), desplazar. Paneles por pestañas | ✅ hecho y probado (gestos simulados) |
| D · PROBAR MAPA | Atleta real, cuenta atrás, cronómetro, checkpoints, meta, récord, caídas al agua, plataformas móviles que llevan al atleta, obstáculos que derriban; vuelta al editor con la misma vista y el mismo historial | ✅ hecho y probado |
| E · Guardado | Guardado automático cada 15 s y al salir, copia de seguridad `.bak`, recuperación si el archivo se corrompe | ✅ hecho y probado |
| F · Publicación y comunidad | DESCUBRIR MAPAS, valoraciones, validación en el servidor | ✅ servidor desplegado y probado con peticiones reales |
| G · Competición | Récords online, clasificaciones, fantasmas, retos semanales | ⏳ pendiente; los récords locales por mapa ya funcionan |

## Archivos

- `scripts/creator/creator_catalog.gd` — catálogo de piezas: geometría, acabados permitidos, límites de tamaño y mecanismos.
- `scripts/creator/creator_map.gd` — formato del mapa, migración y **validación** (la misma que tendrá que aplicar el servidor).
- `scripts/creator/creator_store.gd` — guardado en `user://creator/` (`<id>.frmap` en JSON comprimido, copia `.bak` e índice).
- `scripts/creator/creator_world.gd` — construye el mapa (escenario, piezas, mecanismos, zonas funcionales).
- `scripts/creator/creator_editor.gd` — cámara, selección, gestos, deshacer/rehacer y operaciones.
- `scripts/creator/creator_ui.gd` — pantallas: proyectos, editor, biblioteca, ajustes de pieza y de mapa, resultado.
- `scripts/creator/creator_mode.gd` — entrada y salida del modo, PROBAR MAPA y reglas de la carrera.
- `assets/ui/creator/*.png` — miniaturas de la biblioteca, renderizadas desde las piezas reales.
- `tests/test_creator.gd` — 69 pruebas automáticas.

## Formato del mapa (versión 1)

```json
{ "v": 1, "id": "loc_…", "name": "…", "author": "…", "desc": "", "tags": [], "diff": 2,
  "created": 0, "updated": 0, "next": 12,
  "env": { "sky": "dia|tarde|noche", "ground": "arena_deck|…", "size": 120, "sea": true },
  "objs": [ { "i": 1, "t": "platform", "p": [x, y, z], "r": [rx, ry, rz], "s": [ancho, alto, largo], "m": "material", "g": 0, "c": {} } ] }
```

- `p` es el centro de la base de la pieza; las piezas con dirección (salida, meta, rampas…) miran hacia −Z.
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

Mapa de 600 piezas: se abre en el editor en ~0,2 s. En PROBAR MAPA se construye en ~0,3 s y las mallas fijas se fusionan en **20 llamadas de dibujo**. Los mecanismos siguen siendo nodos aparte porque se mueven.

## Lo que falta para la Fase F (publicar online)

Hace falta un servidor; no se simula.
1. Tabla `creator_maps` en Supabase: id, autor, nombre, json comprimido, versión, estado (borrador / publicado / retirado), fecha, número de partidas y valoración media.
2. Acciones nuevas en la función `cups`: `map_publish` (repite `validate(strict)` en el servidor y aplica un límite por jugador), `map_list` (filtros: recientes, mejor valorados, dificultad), `map_get`, `map_rate`, `map_report`.
3. Récords por mapa en el servidor (`map_score`) para las clasificaciones y los fantasmas de la Fase G.

## Interfaz (rediseño visual)

Pantallas, todas con el kit `CK` (`scripts/creator/creator_kit.gd`): paneles azul marino
translúcidos, amarillo para la acción principal, azul eléctrico para la secundaria, tipografía
Barlow Condensed e iconos vectoriales propios.

| Pantalla | Qué tiene |
|---|---|
| Portada | menú lateral de modalidades, escenario 3D real («Parque de muestra», `creator_showcase.gd`) con el atleta, ENTRAR y DESCUBRIR MAPAS |
| Mis mapas | filtros TODOS / PUBLICADOS / LISTOS / BORRADORES, tarjetas con portada real (se generan solas si faltan), EDITAR / duplicar / borrar, CREAR NUEVO |
| Editor | barra superior (volver, nombre → ajustes del mapa, estado de guardado, deshacer, rehacer, copiar, pegar, eliminar, GUARDAR, PROBAR MAPA, PUBLICAR); biblioteca con categorías y miniaturas 3D renderizadas de cada pieza; propiedades (posición, rotación, tamaño por eje, material, mecanismo); barra de herramientas; gizmo 3D con flechas por eje, anillo de giro y cubos de escala |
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
