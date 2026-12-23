# RUINAS OLVIDADAS · DECISIONES ANTES DEL BLOQUE 1

**PROJECT FREERUN** · Puente, entrada norte y listón visual

> **Qué hay aquí.** Las capturas del puente y de la plaza son del motor del juego, con el personaje real donde aparece. El plano y las distancias de la entrada norte son cálculos sobre la maqueta. El bloque 1 no está empezado y no se ha publicado nada.

## Decidido el 23 de diciembre de 2026

- **Puerta del Norte:** se abre desde dentro, con un torno en la Plaza del Templo.
- **Puente:** 30 m.
- **Golpes:** la piedra aparta al personaje y le quita vida.
- **Publicación:** la zona construida entra en el juego (ORIGINS → Ruinas Olvidadas), con el personaje nuevo.

### Qué hay ya en el juego

Llegada, puente que se hunde, foso con cuatro salidas por sillares, Foro y tres mecanismos:

| Mecanismo | Cómo funciona | Qué abre |
|---|---|---|
| El peso | Una placa necesita peso 3. Estatua 3, sillar 2, personaje 1: vale la estatua o el sillar con el personaje encima | La cámara norte; su palanca saca la pasarela del foso |
| El tiempo | Un interruptor de suelo da 7 segundos, con aro que se vacía y tic-tac | La cámara este; su palanca abre las dos puertas para siempre |
| La otra orilla | Se llega por la pasarela | Con las tres palancas, el Obelisco se enciende |

Código: `scripts/origins/ruinas_run.gd` y `mecanismos.gd`. Geometría: `tools/muestra_ruinas/`. Prueba completa: `tests/muestra_ruinas/mision.tscn`.

En la web la región se descarga al entrar (50 MB). Faltan el Palacio Caído, el Anfiteatro, el Canal, la Ciudad antigua, la Torre del Vigía y la Puerta del Norte.

## Propuesta original

| Decisión | Mi recomendación | Por qué |
|---|---|---|
| Largo del puente | **30 m**, un punto medio | La carrera dura el doble que con 14 m y no obliga a mover ningún lugar |
| Entrada por el norte | **Una puerta que se abre desde dentro** | La primera vez lleva al puente; después es un atajo que te has ganado |

## 1. El puente: 14 o 46 metros

He construido los dos con el acabado aprobado y el personaje real los ha cruzado en carrera. El puente se hunde detrás, medio segundo después de pisar cada tramo.

![Al llegar](img/decisiones/puente_llegada.jpg)

![En plena carrera](img/decisiones/puente_carrera.jpg)

![Desde el foso](img/decisiones/puente_lateral.jpg)

![Desde el aire](img/decisiones/puente_aerea.jpg)

![Después de cruzar](img/decisiones/puente_despues.jpg)

| | 14 m | 30 m | 46 m |
|---|---|---|---|
| Tiempo cruzando en carrera | 1,75 s | 3,75 s | 5,75 s |
| Tramos que se hunden | 4 | 8 | 12 |
| Lo que se siente | Termina antes de que te des cuenta | Da tiempo a ver que se hunde y a correr | Una huida larga; en línea recta puede hacerse repetitiva |
| Terreno que hay que excavar | Nada | Unos 4.700 m³ | Unos 11.300 m³ |
| Lugares que toca | Ninguno | Ninguno | El borde del Anfiteatro |
| Otros cambios | Ninguno | Acortar el camino de llegada y subir 2,5 m la orilla oeste | Lo mismo, desviar el camino y mover o recortar el Anfiteatro |

**Recomiendo 30 m.** Con 14 m, el primer gran momento de la región dura menos de dos segundos. Con 46 m impresiona más, pero el foso se come el sitio del Anfiteatro. No me habías pedido los 30 m: los he añadido para que puedas compararlos.

![Mi propuesta, 30 m](img/decisiones/puente_30.jpg)

La muestra es una carrera recta. En el juego llevará saltos: losas que ya faltan, un pretil caído y un tramo que cede antes de tiempo. El recorrido se diseña con el largo que elijas.

## 2. La entrada por el norte

![Plano de la entrada norte](img/decisiones/plano_norte.jpg)

**Lo que he encontrado.** El plano ya tiene un camino por el norte: sale de la llegada, pasa entre los Colosos y acaba en la Plaza del Templo. Es el más corto, 144 m, así que muchos jugadores irían por ahí y se perderían la caída del puente y el Foro.

**No rompe la historia.** El Templo no se abre por llegar a él: hacen falta los tres rayos. El problema es de orden y de ritmo.

| Opción | Primera visita | Después | Valoración |
|---|---|---|---|
| A · Abierta desde el principio | Se puede saltar el puente y el Foro | Igual | La más libre, pero debilita el comienzo |
| **B · Se abre desde dentro** | La puerta se ve cerrada y el puente es el camino más corto | Atajo entre la llegada y el Templo | **La que recomiendo** |
| C · Se abre al acabar el Templo | Igual que B | Atajo muy tardío | Llega cuando ya casi no hace falta |

### Cómo sería la opción B

1. **Se ve al llegar.** Una muralla une los dos Colosos con el flanco del Templo. En medio está la **Puerta del Norte**, atrancada por dentro.
2. **El camino te lleva al puente.** Con la puerta cerrada, la ruta más corta al Templo mide 190 m y pasa por el puente y el Foro.
3. **Se abre desde la Plaza del Templo.** Un torno levanta la tranca. La puerta queda abierta para siempre y devuelve la vuelta corta que se perdió al caer el puente.
4. **Tiene una ruta sin marcar.** Quien domine el movimiento podrá pasar por encima, usando el pedestal y el brazo roto de un Coloso. Se adelanta la vista, no el Templo.
5. **Tiene motivo.** Los habitantes la cerraron cuando el río se secó. Bruno cuenta que nadie la ha abierto desde entonces.

**No es un cierre total, y conviene saberlo.** El cálculo muestra que se puede rodear por el sur, porque la región es abierta. Con el puente ya caído, ese rodeo hasta el Templo mide 219 m. La puerta orienta, no encierra.

**Falta comprobar.** El cálculo usa el terreno y los pasos principales, no los edificios. La muralla y la ruta por encima no están construidas ni probadas con el personaje.

## 3. El listón visual

La plaza aprobada es la referencia oficial. Tus seis condiciones quedan convertidas en comprobaciones, y una zona no se da por terminada si falla una.

| Tu condición | Cómo se comprueba en cada zona |
|---|---|
| Ninguna región por debajo de la referencia | Captura junto a la plaza, a la misma distancia de cámara, y tu visto bueno |
| Arquitectura, vegetación y elementos propios | Ficha de cada zona con sus edificios, plantas y piezas. Ningún edificio se copia entero |
| Buen rendimiento en iPhone | Piezas ligeras para lejos, dibujar solo lo que se ve y medición en tu móvil |
| Probar con escenario y personaje reales | Recorrido completo con el personaje dentro del juego |
| Conservar el detalle al optimizar | Capturas de antes y después desde el mismo punto |
| Recorridos, secretos y cofres integrados desde el principio | Se colocan en el plano de cada edificio antes de levantarlo |

## 4. Primera prueba de optimización

He aplicado a la plaza dos técnicas. La primera la divide en trozos, para no dibujar los que quedan fuera de la vista. La segunda usa versiones ligeras de piedras y hojas cuando están lejos.

![Antes y después](img/decisiones/optimizacion.jpg)

| En la plaza, con el personaje | Antes | Optimizada |
|---|---|---|
| Triángulos por imagen | 1.727.889 | 969.912 (−44 %) |
| Órdenes de dibujo por imagen | 89 | 411 |
| Memoria de texturas | 236 MB | 236 MB |

- **Se conserva:** los modelos de cerca y los materiales son los mismos. En las capturas cambian un poco las hojas lejanas y algunas sombras.
- **Empeora:** al dividir la plaza en trozos suben las órdenes de dibujo. Hay que buscar el tamaño de trozo que mejor equilibre las dos cosas.
- **Queda por hacer:** la memoria de texturas no ha bajado.
- **No lo sé todavía:** cuántas imágenes por segundo da en tu iPhone. Solo se puede medir en tu móvil, y para eso habría que publicar una página de prueba. No lo haré sin tu permiso.
