# Movimiento y animaciones · Auditoría y fases

Medido con el atleta real en `tests/movimiento/circuito.tscn` (física a 60 pasos/s). Que un movimiento
esté en la biblioteca no cuenta como terminado: aquí se separa lo que hace la mecánica de lo que se ve.

**Mec.** mecánica · **Anim.** animación propia · **Mocap** captura real · **Trans.** entrada y salida · **Pruebas** automáticas.
Sí / A medias / No.

## Ya existen y funcionan (no se rehacen)

| Movimiento | Mec. | Anim. | Mocap | Trans. | Pruebas |
|---|---|---|---|---|---|
| Salto parado y corriendo, salto de longitud | Sí | Sí | Sí (carrera) | Sí | Sí |
| Salto de precisión y a barandilla | Sí | Sí, procedural | No | Sí | Sí |
| Pasavallas (speed, kong, dash, lazy, thief, turn…) | Sí | Sí | Sí en speed vault | Sí | Sí |
| Voltereta de seguridad (Safety Roll) | Sí | Sí | Sí | A medias: flota un poco sobre el suelo | Sí |
| Dive Roll | Sí | Sí | Sí | Sí | Sí |
| Tic tac, salto desde pared | Sí | Sí | Sí (salto de pared) | Sí | Sí |
| Caer a una pierna con el botón 1 PIE, para enlazar trucos | Sí | Sí | No | Sí | Sí |
| Balanceo en barra y lache | Sí | Sí | Sí | Sí | Sí |

## Existen, pero les falta calidad

| Movimiento | Mec. | Anim. | Mocap | Trans. | Pruebas | Qué se ha medido | Fase |
|---|---|---|---|---|---|---|---|
| Recepciones por altura | Sí | A medias | Solo la dura | A medias | Sí | Hasta 3 m usan la misma postura graduada; subir a un escalón se resuelve como Kong Up, sin recepción arriba | C |
| Caídas y levantarse | A medias | A medias | Una caída en el aire | No | Sí | Todo accidente acaba en la misma caída de espaldas y se levanta en 0,4 s | C |
| Wall run | Sí | A medias | No | No | Sí | De 69 pasos, un pie toca la pared en 54-61 y el otro solo en 15-16; no hay animación de salida | D |
| Trepar pared | Sí | A medias | No | A medias | Sí | De 14 pasos, un pie no llega a tocar la pared: flota | D |
| Colgarse y moverse de lado | Sí | A medias | No | A medias | Sí | Las manos quedan a 3 cm o menos del borde, pero recorre 2,9 m sin cambiar de postura ni balancearse | E |
| Subir al borde (mantle, climb up) | Sí | A medias | A medias | A medias | Sí | Aparece casi de pie arriba; no se ven pecho, pierna y empuje por separado | E |

## Nuevos de verdad

| Movimiento | Estado | Fase |
|---|---|---|
| Zancada corta y larga, encadenadas, alternando pierna | **Hecho** | B |
| Zancadas de bloque en bloque | **Hecho** | B |
| Salto lateral y diagonal a una pierna | **Hecho** | B |
| Impulso a una pierna justo tras recibir | **Hecho** | B |
| Recepción a una pierna sin botón, tras una zancada, y recuperar el equilibrio | **Hecho** | B |
| Recepción subiendo, a nivel y bajando, a uno o dos pies | Pendiente | C |
| Caídas hacia delante, atrás y a cada lado, con manos, descontrolada, levantarse | Pendiente | C |
| Wall run ascendente | Pendiente | D |
| Cat Leap 180, Gate Vault, Wall Spin, Barrel Roll, Back Roll, salto desde colgado con preparación | Pendiente | F |

La biblioteca del juego daba por pendientes Dive Roll y Palm Flip, que ya existían y tienen pruebas: corregido.

## Fase B: saltos a una pierna

Sin botones nuevos, y el primer salto (parado o corriendo) no cambia.

| Movimiento | Cómo se hace |
|---|---|
| Zancada | Corriendo, SALTO otra vez justo al caer. Empuja la pierna que recibió. Desde 5,6 m/s es larga |
| Zancadas entre bloques | SALTO corriendo hacia una serie de apoyos pequeños |
| Lateral o diagonal | Corriendo, joystick a un lado o en diagonal + SALTO. Empuja la pierna de fuera |
| Recepción a una pierna | Soltar el joystick durante la zancada |

- `scripts/player/zancada.gd`: decide si el salto es a una pierna, cuál empuja y adónde cae. Vive dentro del controlador de siempre.
- `scripts/player/unilateral.gd`: posturas de impulso, vuelo, recepción y equilibrio (procedurales; no hay capturas de esto).
- La carrera capturada se reutiliza: al caer, la fase se coloca en el pie que acaba de recibir.

![Zancadas, bloques, lateral y equilibrio](fase_b.jpg)

Si delante hay un obstáculo a distancia de pasavallas, SALTO sigue haciendo el pasavallas: la zancada nunca se lo quita.

### Pruebas (23-12-2026)

| Batería | Resultado |
|---|---|
| Juego | 963 de 963 |
| Aceptación de trucos | 249 de 249 |
| Creator | 136 de 136 |
| Misión de Ruinas | 36 de 36 |
| Circuito de movimiento | 31 de 32: al trepar un pie no toca la pared (ya pasaba; fase D) |

## Minimapa

`scripts/ui/minimapa.gd`: redondo, semitransparente y sin borde. Lee el terreno con unos pocos rayos por paso, no
dibuja la escena otra vez. Bajo techo enseña la planta en la que estás. Flecha blanca: atleta. Flecha amarilla:
objetivo (destino marcado, misión o siguiente puerta del recorrido). No sale en partidas competitivas.
