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
| Juego | Todo bien: 1.022 en cuatro partes, con algunas repetidas |
| Aceptación de trucos | 249 de 249 |
| Creator | 136 de 136 |
| Misión de Ruinas | 36 de 36 |
| Circuito de movimiento (los casos de esa fase) | 31 de 32: al trepar un pie no toca la pared (ya pasaba; fase D) |

## Minimapa

`scripts/ui/minimapa.gd`: redondo, semitransparente y sin borde. Lee el terreno con unos pocos rayos por paso, no
dibuja la escena otra vez. Bajo techo enseña la planta en la que estás. Flecha blanca: atleta. Flecha amarilla:
objetivo (destino marcado, misión o siguiente puerta del recorrido). No sale en partidas competitivas.

## Auditoría de calidad de animación (23-12-2026)

Pasar una prueba automática no cuenta como estar terminada. Causa común del aspecto de «muñeco»: hasta ahora
todo, también las capturas, se aplicaba a unas pocas articulaciones (pelvis, tronco, cuello, hombros, codos,
caderas y rodillas). Clavículas, columna por tramos, muñecas y tobillos se perdían.

**Base** de cada juicio: *Visto* = secuencia filmada en el juego y mirada cuadro a cuadro. *Código* = clasificación
provisional según cómo está hecha; falta filmarla y puede cambiar.

| Animación | Clase | Base | Motivo | Captura candidata |
|---|---|---|---|---|
| Carrera, andar, esprint | 1 Conservar | Código | Ciclo capturado completo | — |
| Mortales con captura (atrás, adelante, webster, chutada, mariposa) | 1 Conservar | Código | Capturados; revisar hombros y muñecas | — |
| Balanceo en barra | 1 Conservar | Código | Capturado | — |
| Voltereta de seguridad y Dive Roll | 2 Pulido | Visto (la voltereta) | Capturadas, pero sin columna ni manos completas | CMU 127_23, 127_24, 128_10, 128_11 |
| Speed vault, deslizamiento, salto de pared | 2 Pulido | Código | Capturados con pocas articulaciones | — |
| Zancadas y salto lateral | 2 Pulido | Visto | Buena silueta; tronco rígido | por buscar |
| Recepciones | 3 Reconstrucción | Visto | Posturas a mano graduadas por altura | por buscar |
| Resto de pasavallas (kong, dash, lazy, thief, turn…) | 3 Reconstrucción | Código | Posturas a mano | por buscar |
| Subir al borde | 3 Reconstrucción | Visto | No se separan pecho, pierna y empuje | por buscar |
| Colgarse y moverse de lado | 4 Captura | Visto | La misma postura durante todo el recorrido | sin candidata gratuita revisada |
| Wall run | 4 Captura | Visto | Postura casi fija; apoyos desiguales | sin candidata gratuita revisada |
| Trepar pared | 4 Captura | Visto | Un pie no llega a la pared | sin candidata gratuita revisada |
| Caída hacia atrás | 4 Captura | Visto | **Aprobada** (23-12-2026) | CMU 141_31 + 88_04 |
| Caída a los lados | 4 Captura | Visto | **Rehecha en dos intensidades, pendiente de aprobación** | CMU 141_33 + 128_11 |
| Caída adelante | 4 Captura | Visto | Posturas a mano | por buscar |
| Truco fallado y tropiezo | 4 Captura | Código | No hay animación propia | CMU 85_07, 104_13 |

### Capturas revisadas antes de usarlas

- **Sirven:** 88_04 (caída real y recuperación en una sola toma), 141_31 (pasos rápidos hacia atrás), 141_33 (pasos de lado), 85_07
  (tropiezo), 127_23/24 y 128_10/11 (carrera, voltereta, carrera), 104_13 (andar a trompicones).
- **Descartadas tras usarlas (primera versión, rechazada):** 90_18, le tiran de una alfombra sobre colchoneta y cae rígido, sin protegerse; 113_08,
  mal capturada (rodilla a 168°, cadera abierta 139°, tobillo girado más de 60°) y además acelerada 1,5×.
- **Descartadas:** 90_12, 90_16 y 90_17 (caen sobre colchoneta alta o se quedan tumbados); 77_17, 139_18, 140_08 y 114_11
  (se levantan desde una superficie elevada: en el suelo quedarían en el aire); 91_59 y 105_59 (tropiezo casi imperceptible).
- **Descartadas para la rodada lateral:** 90_33 y 90_34 son volteretas de frente con las piernas abiertas; 111_21 gira ya tumbado.
  127_23, 127_24 y 128_10 sirven, pero entran más altas o por el otro hombro que 128_11.
- **Descartadas para la caída lateral:** 85_15, que este informe daba por buena, es un paso de breakdance en el suelo y no
  una caída; 143_40 anda de lado cruzando los pies y al caer deja la cadera en un ángulo imposible; 140_03 y 140_04 se levantan de una superficie elevada.
- **Sin licencia para un juego comercial:** LAFAN1 y Bandai Namco (no comercial, sin obras derivadas).

## Caída hacia atrás

![Original, rechazada y corregida](caida_versiones.jpg)

Arriba la original (a mano), en medio la primera captura (**rechazada**) y abajo la corregida.

### Qué fallaba en la versión rechazada

| Origen | Fallo |
|---|---|
| Captura | Caída pasiva sobre colchoneta + otra persona levantándose despacio: dos cuerpos y dos ritmos cosidos |
| Esqueleto de origen | Rodilla, cadera y tobillo fuera de lo humano en 113_08 |
| Retargeting | Copiaba giros sin alinear los ejes de rodilla y codo con los del atleta |
| Ritmo | Acelerada hasta 1,9× |
| Entrada y salida | Caía desde quieto, sin reacción, y acababa parado |

### Cómo es la corregida (2,6 s; a velocidad real salvo la salida, que va más lenta)

| Tiempo | Fase | Origen |
|---|---|---|
| 0–0,6 s | Empujón, pecho atrás, dos pasos para no caer, tronco encogido | 141_31 + reacción de tronco, cabeza y brazos añadida |
| 0,5–1,0 s | Brazos al frente, resbala el talón, cae la cadera | Puente calculado: conserva la velocidad de ambos lados y el pie clavado |
| 1,0–1,4 s | Manos atrás, cadera al suelo, reparto del impacto | 88_04 |
| 1,4–2,0 s | Peso a la mano derecha, giro sobre ella | 88_04 |
| 2,0–2,6 s | De pie y andando; enlaza con la carrera sin parar | 88_04 |

- `tools/mocap/cuerpo_entero.py`: retargeting anatómico; la rodilla y el codo solo doblan por su bisagra.
- `tools/mocap/caida_atras.py`: monta la secuencia, apoya el cuerpo y clava manos y pies.
- `tools/mocap/articulaciones.py`: compara cada articulación con los límites humanos.

### Segunda corrección (manos, piernas, cintura y camiseta)

| Parte | Qué pasaba | Qué se hizo |
|---|---|---|
| Cintura | El tronco iba 30–40° hacia delante al caer: parecía agacharse | Se vence hacia atrás con el empujón y solo se recoge 9° al bajar |
| Piernas | Pisaba en línea (0–7 cm entre pies) | Tobillos a 12–19 cm en los pasos atrás |
| Manos | Dedos rígidos y siempre abiertos; el antebrazo cruzaba el muslo y la camiseta | Los dedos siguen la acción; la mano rodea el muslo y apoya fuera de la cadera |
| Al levantarse | Antebrazo tumbado en el suelo | Pecho más alto y mano más debajo del hombro |
| Hombro | La clavícula subía 45° y parecía dislocado (13 cuadros) | Va con el pecho y acompaña al brazo; `articulaciones.py` avisa si pasa de 25° |
| Salida | Pasitos de 36 cm cada 0,2 s | Dos zancadas de unos 65 cm con ritmo más lento, sin que patine el pie apoyado (`zancada`) |
| Camiseta | El muslo la atravesaba por delante, también corriendo (hasta 9 cm) | Choca con cada muslo por separado (`atleta_camiseta.gd`) y el pantalón tapado va metido (`bajo_camiseta.py`) |

`tools/atleta/asoma.py` mide en el juego cuánto pantalón sale por fuera de la camiseta.

| Comprobación | Resultado |
|---|---|
| Rodillas | 39–141° de flexión, menos de 1° de lado |
| Fuera de rango | Tobillo izquierdo hasta 46° en 13 cuadros, tronco de lado en 5 y cadera izquierda en 1, de 158 |
| Suelo (medido en el juego) | Hunde 1,5 cm como mucho y flota 2,2 cm |
| Pantalón a través de la camiseta | De 189 a 112 muestras. Quedan en la cadera muy doblada (sentado y al girar sobre la mano) |
| Inspección visual | Tres ángulos, más carrera, zancadas y un mortal |
| Rendimiento | Sin medir: la camiseta calcula más que antes |
| Validada en iPhone | No |

## Caídas a los lados

La primera versión (se sentaba y se apoyaba en la mano) **no se aprobó**. Ahora hay dos, según el empujón, y la izquierda
es el espejo exacto de la derecha. `tools/mocap/caida_rueda.py`; la elige `Caidas.clip_de`.

| Caída | Cuándo | Qué hace | Origen |
|---|---|---|---|
| Normal | Empujón de menos de 4 m/s | Dos pasos de lado, la vista y las dos manos van al suelo, cae de costado, rueda tumbado sobre la espalda y sale por el otro costado | 141_33, tres posturas escritas a mano y 128_11 |
| Fuerte | 4 m/s o más | Dos pasos, se vence y rueda entero: hombro, espalda en diagonal, cadera contraria | 141_33 y 128_11 |

En la normal, de 0,5 a 1,6 s no es captura: son tres posturas construidas articulación por articulación.

| Comprobación | Normal | Fuerte |
|---|---|---|
| Duración | 2,8 s | 2,7 s |
| Fuera de rango humano | Caderas y rodillas dentro. Leve: tobillo izquierdo (−38° en 4 cuadros y girado 42° en 4) y tronco de lado 38° en 8 | Caderas y rodillas dentro. Leve: tobillos (−38°, 5 y 10 cuadros; girado 42° en 4) y tronco de lado 38° en 8 |
| Suelo (medido en el juego) | Hunde 1,6 cm, flota 4,1 cm como mucho | Hunde 1,5 cm, flota 4,5 cm como mucho |
| Pantalón a través de la camiseta (muestras cada 5) | 119 (antes 211) | 101 (antes 162) |
| Inspección visual | Frente y costado, los dos lados | Frente y costado, los dos lados |
| Rendimiento | Sin medir | Sin medir |
| Validada en iPhone | No | No |

La caída hacia atrás aprobada da 143 (antes 160) con la misma medida.

**Errores corregidos por el camino**

- Al incorporarse, la pierna de atrás salía despedida hacia fuera con la rodilla en el aire (visto por el usuario; cadera a 108°):
  ahora el pie queda clavado de puntera, la rodilla pasa por delante de la cadera y da un solo paso (`recoge_atras`).
- En la fuerte, la pierna derecha giraba 71° sobre sí misma y los pies se cruzaban: limitado a unos 45° (`torsion`) y pies separados.
- El pantalón asomaba por la ingle: la parte siempre tapada va 3 cm más adentro (`tools/atleta/ingle.py`).
- La normal se quedaba sentada en el suelo y miraba al frente al caer (visto por el usuario): ahora mira y busca el suelo con las palmas.
- Pierna derecha retorcida hasta 154° en la primera rodada normal: se unían dos capturas con las piernas cruzadas al revés.
- La captura recoge los pies con dos pasitos al levantarse: ahora el delantero queda clavado y solo el otro da un paso.
- El bajo de la camiseta se quedaba doblado hacia arriba al ponerse de pie: resbala por el muslo (`_desdobla` en
  `atleta_camiseta.gd`). Con la cadera a más de 90° queda pellizcada (`PLIEGUE`). Afecta a todos los movimientos.

El kip-up queda solo para la caída hacia atrás.

## Pantalón y pelo (petición del usuario, 23-12-2026)

| | Pantalón | Pelo |
|---|---|---|
| Qué es | 16 puntos de tela, 4 alrededor de cada muslo y de cada pantorrilla (`atleta_pernera.gd`) | Dos muelles y el retraso al girar la cabeza; el sombreador mueve cada mechón según su largo (`atleta_vaiven.gd`) |
| Responde a | Peso, inercia, aire, temblor con la velocidad, suelo. Tirante en la rodilla y suelto detrás | Peso (boca abajo se levanta), inercia y aire |
| Medido | Hasta 5,8 cm corriendo y 6,0 cm en el mortal; nunca más de 1 cm hacia la pierna | Hasta 2,2 cm en las puntas |
| Quieto | 0,8 mm por paso | 0,9 mm por paso |
| Rendimiento en iPhone | Sin medir | Sin medir. El pelo pasa de 24.772 a 41.276 triángulos |

**Pelo con claros:** eran dos cosas, un brillo gris en banda que parecía cuero cabelludo y una zona sin mechones detrás de la oreja
(el generador situaba la oreja 4 cm más atrás). Ahora hay más mechones, con el mismo largo, y nacen del remolino (`tools/atleta/pelo.py`,
`pelo_glb.py`).

**Calidad del pelo (rehecho el 23-12-2026):** aquel pelo tenía cantidad, pero parecía de escamas. Cambios:

| Qué fallaba | Ahora |
|---|---|
| Cada tarjeta ancha iba de raíz oscura a punta clara: se leían plumas | Cintas de 3 a 10 mm que nacen repartidas y se juntan en 330 mechones; el tono depende de lo hondo que está cada punto |
| Motas sueltas alrededor de la silueta | La textura (`pelo_tex.py`) acaba vacía en la punta y no se repite |
| Mancha negra a la sombra en Ruinas | El pelo responde más a la luz ambiente (`sombra_viva`) y el sol se compensa |
| De lejos se veía moteado | El contraste entre mechones baja con la distancia |
| Borde recto en la nuca y tras la oreja | Largo degradado y nacimiento irregular |

De 41.276 a 48.514 triángulos. El vaivén es el mismo y pasa el caso `tela`. Rendimiento en iPhone sin medir. Falta la opinión del usuario.

**Fallo antiguo encontrado al medir la tela:** en reposo la rodilla saltaba unos 3° en cada fotograma, porque el pie se subía al rozar el
suelo y se volvía a bajar a ciegas. Corregido en `_tobillos` (`human_model.gd`).

## Mortales, tirabuzones y dive roll

| Qué fallaba | Antes | Ahora |
|---|---|---|
| El mortal acababa y caía estático | 0,08 a 0,33 s parado antes del suelo | 0,02 s como mucho, en 27 casos |
| El tirabuzón se paraba antes de caer | Terminaba con el 76 % del vuelo | Sigue hasta tocar el suelo mientras se mantiene GIRO |
| Vueltas a distinta velocidad | De 16 a 41 rad/s en un mismo salto | La misma en todas, con menos de un 15 % de variación y un tope de 23,5 rad/s |
| Mortal desde muy alto | Terminaba arriba y bajaba de pie | Ocupa todo el vuelo, con el cuerpo estirado, porque gira más despacio |

- **Vueltas que caben:** se deciden al inclinar GIRO. Parado salen 2, corriendo o tras una rondada 3 y desde 3 m 4.
- **Al soltar GIRO** acaba en el medio tirabuzón que toca, repartido en lo que queda de vuelo, así que ahí sí va más despacio.
- **Otro mortal en pleno tirabuzón:** con GIRO inclinado el tirabuzón sigue; al soltarlo se clava y el resto va agrupado.
- **Botones retirados:** CORK, PIRU, DOBLE MORTAL y DIVE ROLL. Salen con GIRO, con dos toques en su mortal o solos.
- **Dive roll automático** (`_cae_rodando`): al caer de un salto a la carrera o de un desnivel de 1,2 a 2,6 m yendo deprisa. Desde más alto
  primero apoya los pies y luego rueda. No sale si se suelta el joystick, se vuelve a pulsar SALTO, se apunta a un sitio concreto o no hay
  4 m libres delante.
- **Pruebas:** casos `giros` y `dive_auto` de `tests/movimiento/circuito.gd`. Sin probar en iPhone.

## Brazos y piernas en los mortales

Fallo señalado por el usuario: las manos atravesaban las piernas. Medido sobre la malla en 38 vuelos (atrás, adelante, lateral, webster,
gainer, chutada, dobles, palm, wall flip, rondada, flic, rueda, tirabuzones, desde 8 m; clásicos y capturados).

| | Antes | Ahora |
|---|---|---|
| Mortales agrupados | De 25 a 79 fotogramas por salto con el antebrazo dentro, hasta 13 cm | Ninguno por encima de 1,2 cm; máximo 0,5 cm |

- **Causa:** la mano apuntaba al hueso de la espinilla, sin contar el grosor de la pierna ni del pantalón.
- **Arreglo** (`scripts/player/atleta_brazos.gd`): la mano rodea la espinilla por fuera, bajo la rodilla, y codo, muñeca y dedos se apartan de
  muslos y espinillas sin cambiar el largo del brazo. Coste medido en Linux: 0,25 ms por fotograma, solo en el aire.
- **Parche blanco en la entrepierna:** la tela muy doblada cogía el sol del lado contrario. Corregido en `atleta_tela.gdshader`.
- **Límite:** se comprueban las piernas en reposo de tela; el vuelo del pantalón se juzga en imagen. Sin probar en iPhone.
- **Prueba:** caso `manos` de `tests/movimiento/circuito.gd`.

## Salto en carrera: una sola pasada

Pedido del usuario: los pies pasan de atrás a delante una vez y los dos quedan por delante para recibir.

| | Antes | Ahora |
|---|---|---|
| Cruces de piernas en llano | 2 | La de atrás pasa una vez y se junta con la otra |
| Al caer | Pies 0,49 m por delante | Pies de 0,42 a 0,50 m por delante, con menos de 2 cm entre ellos |
| Velocidad máxima del pie | 0,20 m por fotograma | 0,12 m por fotograma |

- **Causa:** el pedaleo iba por reloj y seguía mientras durase el vuelo. Ahora sigue el avance del salto; en uno alto las piernas esperan recogidas.
- No cambian la distancia, la altura ni los controles. El dive roll automático sigue entrando al caer esprintando sin mantener SALTO.
- **Prueba:** caso `salto_carrera` de `tests/movimiento/circuito.gd`. Sin probar en iPhone.

## Recepción del salto en carrera y voltereta de hombro

Referencia: foto de un salto de precisión enviada por el usuario, con las piernas más arriba y adelante y los brazos algo más altos.

- **Recepción:** las dos piernas se lanzan al frente, los brazos bajan juntos y quedan estirados atrás, casi horizontales, y el tronco va sobre
  las piernas. Al tocar, los pies van 0,52 m por delante (0,41 m cayendo desde 3 m).
- **Voltereta:** entra en diagonal por el hombro derecho, no recta por la nuca. Al apoyar, ese hombro va de 0,25 a 0,32 m más bajo que el otro; la
  barbilla va metida y la cabeza vuelta al lado contrario, sin tocar el suelo (mínimo 0,04 m). Vale para el dive roll, el roll corriendo y el de seguridad.
- No cambian el recorrido, la duración ni los controles.
- **Pruebas:** casos `salto_carrera` y `hombro` de `tests/movimiento/circuito.gd`. Sin probar en iPhone.

### Cuerpo con curva en el dive roll (corrección del usuario, 23-12-2026)

Iba «como un palo»: tronco, cadera y rodillas en línea durante todo el vuelo, y las piernas tiesas al rodar. Ahora se arquea al lanzarse
(pecho arriba, piernas sueltas), pasa como un puente con la cadera alta y llega ya redondo; rueda con las rodillas recogidas, una algo más
que la otra, y los pies estirados. Vale para el dive roll, el roll corriendo y el de seguridad. Recorrido y duración, iguales.

## Salto de precisión parado (petición del usuario, 23-12-2026)

Rehecho fase a fase a partir del vídeo de referencia del usuario. Código en `scripts/player/salto_precision.gd`; sustituye a las poses anteriores.

| Fase | Referencia | Juego (medido) |
|---|---|---|
| Carga | Brazos atrás por encima del hombro, tronco doblado, rodillas a fondo | Brazos a -125°, 0,35 s (antes 0,07 s) |
| Despegue | Los brazos barren adelante y arriba; cuerpo en línea recta inclinada | Brazos a 137° |
| Vuelo | Talones atrás; rodillas al pecho mientras bajan los brazos | Rodilla a 115° |
| Llegada | Piernas al frente, brazos atrás | Pies 0,58 m por delante, brazos a -34° |
| Recepción | Cede, brazos delante, se levanta sobre los pies clavados | Los pies se mueven unos 0,1 m en total |

- La carga de la referencia dura unos dos segundos de vídeo; en el juego se comprime a 0,35 s para que el salto responda. Un mortal pedido durante la carga no la espera.
- El tipo de salto se decide al pulsar SALTO: soltar el joystick durante la carga ya no lo convierte en un salto normal. Durante la carga no se pasa del borde.
- No cambian distancias, altura ni botones. Los saltos de valla a valla y al soltar una barra usan el mismo vuelo, sin la carga.
- El salto fuerte en carrera conserva la postura de la foto del usuario (apartado anterior).
- **Pies estirados (foto del usuario):** en el salto de precisión y en el de carrera el tobillo ya no va en ángulo recto. Se estira al
  empujar (unos 45°) y al buscar el apoyo (hasta 60°), de modo que el pie sigue la línea de la pierna; toca con la punta y después asienta el talón.
- **Prueba:** caso `precision` de `tests/movimiento/circuito.gd`. Sin probar en iPhone.

## Hombros y espalda (correcciones del usuario, 23-12-2026)

**Hombro estrangulado con los brazos en alto.** Todo el giro del brazo se doblaba en un punto: la carne y la manga se quedaban al 23-49 % de su
distancia a la articulación y asomaba piel. `tools/atleta/hombro.py` añade al modelo dos huesos de reparto por hombro (1/3 y 2/3 del giro) y
`HumanModel._reparte_hombros` los mueve, siempre por delante, para que al pasar la vertical no salten de lado. Ahora 87-97 % en siete posturas
(caso `brazos` del circuito). Es el paso final después de `montar.py`: si se vuelve a exportar el modelo, hay que lanzarlo otra vez.

**Joroba antes de saltar.** Los 45° de inclinación los hacía la columna. `SaltoPrecision.bisagra` pasa el 72 % a la cadera; las piernas no cambian.
Vale para carga, vuelo y recepción del salto de precisión y para el vuelo del salto en carrera.

## Agarre, palancas, empuje y pies (correcciones del usuario, 23-12-2026)

- **Mortales agrupados:** las palmas abrazan la espinilla por fuera, bajo la rodilla. Cada dedo se cierra por su nudillo hasta tocar la pierna
  (`AtletaBrazos._amolda`), sin que un dedo empuje a toda la mano. Las piernas van más juntas.
- **Palanca, cadena y torno:** el cuerpo se coloca, agarra y trabaja con el peso (`AgarreMec`); los pies no se cruzan ni los brazos se doblan solos.
- **Empujar piedras:** las manos van a la superficie real de la piedra, el cuerpo entero se inclina y los pies quedan atrás.
- **Repetición:** guarda y reproduce los huesos exactos, así que se ve lo mismo que en directo.
- **Pies:** siguen extendidos en saltos y rodadas, pero menos («déjalos un pelín rectos»).

## Dos rodadas y salto de cabeza en arco (petición del usuario, 23-12-2026)

| Rodada | Cuándo sale | Qué toca primero |
|---|---|---|
| De amortiguar (`Safety Roll`) | Sola, al caer de un salto a la carrera o de un desnivel yendo deprisa | Los pies; ceden las piernas y rueda por el hombro (0,74 s) |
| De cabeza (`Dive Roll`) | Al pedir el dive: SALTO mantenido corriendo y soltar | Las manos; rueda por la espalda |

- El dive ya no es rasante: sube unos 0,8 m con el pecho por delante, arriba va horizontal y al bajar baja la cabeza.
- Con un obstáculo de hasta 0,95 m delante calcula el impulso para pasarlo por encima y rueda al otro lado (`_dive_sobre`). Si es más alto,
  más largo o está demasiado cerca, apoya las manos: kong.
- Kong viniendo de cabeza: el cuerpo ya no se pone de pie en el aire antes de apoyar; las piernas siguen recogidas hasta pasar el borde.
- Casos `rodadas` y `dive_auto` del circuito.

## Hombros con la forma de una persona (corrección del usuario, 23-12-2026)

El hombro se quedaba abajo y a lo ancho, y el brazo parecía salir de fuera y doblarse como un codo («parecen dislocados»). Causa: la clavícula
subía solo 18° y no avanzaba. Ahora, en `HumanModel._relax_clavicle`, sube hasta unos 34°, avanza cuando el brazo va hacia delante, se retrae
cuando va hacia atrás y la cabeza del húmero se recoge hacia el cuello.

- Las manos apoyadas no se mueven aunque suba el hombro (`_manos_fijas`). Agarrado a las espinillas se usa el hombro bajo, con el que se ajustó el agarre.
- La caída hacia atrás aprobada viene de captura de cuerpo entero y pone sus propias clavículas.
- `tools/atleta/oculta_piel.py`: quita la piel que la camiseta tapa siempre y que asomaba junto al cuello. Va después de `hombro.py`.
- La rodada de pies pide más sitio y se acorta si hay un obstáculo delante: al hacerla más larga, el robot no llegaba a pasar el siguiente
  en dos circuitos urbanos. Lo encontró la batería del juego.

## Salto de precisión: sacar pecho (corrección del usuario, 23-12-2026)

La espalda iba algo redondeada con los brazos atrás y recta al empujar. `SaltoPrecision.pecho` la abre (unos 24° con los brazos atrás, 27° al
despegar), con el cuerpo en arco y la mirada al frente, y la recoge al subir las rodillas. El impulso real y la distancia del salto no cambian.

## Backflip: agarre como en la foto (corrección del usuario, 23-12-2026)

Referencia: foto de un atleta real agrupado. Backflip, gainer y chutada cogen ahora la rodilla justo bajo la rótula, con los codos doblados hacia la
cadera, talones al glúteo, espalda larga y cabeza en línea. El resto de mortales conserva su agarre.

- La mano se orienta según dónde queda la muñeca (`AtletaBrazos._abraza`): nudillos por delante y palma contra la pierna.
- Las yemas se calculan con la última falange de verdad (`_yema`); antes se suponían rectas y podían entrar unos 2 cm en el pantalón.
- El corrector sigue activo mientras la mano se suelta, y el tipo de agarre no cambia con las manos puestas.
- Los dedos se cierran hacia la palma, falange a falange, hasta tocar (`_envuelve`), con el pulgar pegado a los demás.
- El mortal de pared mantiene el agarre anterior: solo toca las piernas dos fotogramas.
- Camiseta: muy agrupado se abomba en la cintura (`HONDO`, `CINTURA`, `agrupa`) para que el pantalón no asome por delante.
- Caso `manos`: 58 de 58 en los 38 mortales y enlaces. Pendiente: la espalda se curva de más al preparar y al recibir.

## Baterías: referencia única

Última pasada: 23-12-2026, en Linux sin pantalla. No sustituye a la prueba en iPhone.

| Batería | Qué comprueba | Escena | Resultado |
|---|---|---|---|
| Juego | Todo el juego con el personaje y la física reales | `tests/test_runner.tscn` | Todo bien: 1.022 en cuatro partes, con algunas repetidas |
| Trucos | Criterios de aceptación de trucos | `tests/acceptance_tricks.tscn` | 249 de 249 |
| Creator | Editor de mapas | `tests/test_creator.tscn` | 136 de 136 |
| Movimiento | Contactos medidos sobre la malla | `tests/movimiento/circuito.tscn` | 188 de 189, con hombros y espalda corregidos; el fallo es el del trepado, ya conocido |
| Ruinas | Cinco recorridos jugados por un robot | misiones de Ruinas | 36 de 36 |

Todas se lanzaron con el salto de precisión nuevo, los pies estirados, el dive roll curvado y las escaleras macizas. El corredor automático de Urban Playground ahora se centra tras cada esquina: antes cortaba y se metía dentro de la escalera.

Aviso pendiente: «Parque deriva: el bot llega a la META» falla si se lanza su grupo aislado y pasa en la batería completa; depende de qué pruebas van antes. Sin resolver.

**Escaleras huecas (fallo anterior, corregido):** se veían macizas, pero solo chocaba la rampa de arriba; entrando de lado se atravesaban y el
atleta quedaba atascado debajo. Lo destapó el recorrido Urban Playground. Ahora son una cuña maciza con la misma pendiente.

**Fallo abierto, anterior a este cambio:** en el trepado, pies y manos no tocan la pared.

## Fuerza: empujar, palanca, cofre y portón

Referencia: la imagen del hombre que empuja la roca. Los juegos de aventuras de PS2 sirven solo para estudiar el reparto del peso;
todas las posturas son propias (no se extrae ninguna animación de otro juego).

- **Empujar**: tronco en línea con la pierna trasera estirada, la delantera doblada bajo el cuerpo, codos doblados, palmas en la piedra
  y vista al frente. Zancadas alternas contadas desde lo que avanza la pieza, así el pie apoyado no se mueve. Al soltar se incorpora sin tirón.
- **Palanca**: planta los pies, se cuelga con los brazos largos, la arranca con las piernas y remata echándose encima (1,45 s de fuerza).
- **Cofre** y **portón**: movimientos nuevos (`AgarreMec`), probados con piezas sencillas. Todavía no hay cofres ni portones que se
  levanten a mano en ningún mapa: falta la mecánica y el modelo.
- **Pie plantado**: conserva su rumbo y, si sube el talón, gira sobre la puntera (`pie_rumbo`, `_pies_en`).
- Pruebas: `circuito --solo=fuerza`, `mision --parte=manos`, `mision --parte=peso --cerca=1`. En el sillar el codo baja de 80° cuatro
  fotogramas al recibir el peso. El límite de codo de esa prueba pasa de 90° a 80° porque la referencia empuja con los brazos doblados.
- La prueba del mortal «brazos y piernas siguen a la animación» falló con el nuevo agarre del backflip: ahora mide aparte los momentos en
  que la mano coge la rodilla (ahí manda la rodilla).
- Sin probar en iPhone.

### Dive roll: piernas estiradas en el vuelo

Las piernas van largas y juntas desde el impulso hasta que las manos buscan el suelo, y se recogen al rodar. La regla que impide bloquear
la rodilla en el aire (17–26°) se relaja sólo en la plancha: ahora 10° como mucho. Se mide en `circuito --solo=rodadas`.

### Kong de cabeza: las manos buscan el muro y apoyan antes

Antes los brazos seguían al frente hasta que el pecho estaba encima del muro. Ahora `_busca_borde` localiza el borde durante el vuelo y los brazos
bajan hacia él desde unos 2 m; las manos apoyan con los hombros todavía a unos 0,3 m por detrás del borde, los hombros pasan girando sobre los brazos y
se empuja sin tirón (cadera ≤ 0,07 m por fotograma). La espalda va más larga al recoger las piernas y el paso dura 0,66 s (antes 0,72).
Se mide en `circuito --solo=rodadas`.

### Kong según las fotos de referencia (normal y de cabeza)

Cuatro momentos: vuelo estirado con los brazos al frente y abajo; manos más abiertas que los hombros y rodillas pasando entre los brazos; empuje junto
a la cadera; brazos lanzados atrás con las rodillas en el pecho hasta preparar la caída. En el kong normal el apoyo sale ahora de por dónde va el cuerpo
(`_kong_normal`): antes la cadera se quedaba clavada contra las manos entre el 30 y el 65 % del paso y luego salía disparada.
Los kongs dobles, largos y con mortal conservan sus apoyos propios. Se mide en `circuito --solo=kong` (muros de 1, 1,1 y 1,3 m).

### Kong: más altura, brazos rectos y cajas largas (tras ver el vídeo)

- **Altura:** al cruzar el muro las rodillas pasaban a 8 cm y los pies lo rozaban. La cadera sube antes, el tronco llega horizontal y el empuje de los brazos lanza el cuerpo hacia arriba: rodillas a ~19 cm y tobillos a ~29 cm (kong normal); 20 y 24 cm (de cabeza); 12 y 19 cm (doble).
- **Brazos:** al bajar a apoyar, las dos manos se iban hasta ~20 cm hacia el mismo lado (se mezclaban los giros de dos posturas). Ahora van por el camino recto (`_baja_mano`): desvío máximo de 4 cm.
- **Cajas largas y doble kong:** misma salida con los brazos atrás y las piernas encogidas; las manos ya no se arrastran por la tapa.
- **Fallo que detectó la batería y ya no está:** en cajas largas los dedos no miraban al frente al llegar.
- Pruebas nuevas en `--solo=kong`: aire bajo las piernas, brazos rectos, manos sin resbalar. Pendiente: iPhone y visto bueno.

### Kong: pecho arriba y brazos a la par · kong con mortal atrás (imágenes de referencia)

- **Tras empujar iba de cabeza:** el tronco volaba a ~106° de la vertical casi hasta caer. Ahora se levanta con el empuje y vuela a ~49°.
- **Brazos al lanzarse:** venían del braceo de la carrera, hasta 57 cm uno más alto que otro. `_empareja_brazos` los iguala en unas décimas: menos de 10 cm pasados 0,08 s.
- **Bote quitado:** la cadera bajaba 13 cm y volvía a subir 34 tras soltar, porque el cuerpo se pegaba al muro y luego se soltaba. Ahora es un solo arco.
- **Kong con mortal atrás:** antes el giro empezaba con las piernas a mitad del obstáculo; se tumbaba 34 cm después del cajón y quedaba cabeza abajo a 1,1 m. Ahora el giro nace del empuje (`kong_flip_s`), que va hacia arriba (2,3 m/s) y frena la carrera (3,3 m/s): boca arriba encima del cajón, cabeza abajo a 40-70 cm del borde y caída de pie.
- Pruebas nuevas: `--solo=gainer` (12 comprobaciones) y en `--solo=kong` altura de los brazos, tronco y arco. Pendiente: iPhone y visto bueno.
- **Corregido después (lo encontró la batería):** en el kong con mortal la cadera subía 82 cm al soltar, cuando el empuje da 27, y daba un vaivén si se pedía con las manos ya apoyadas. Ahora sube 34-37 cm en una parábola. La prueba «el cuerpo no se eleva solo» compara con lo que da la velocidad real del empuje (v²/2g + 12 cm); el código anterior la suspende.

## 28-12-2026 · Rondada, barra y caídas
- **Rondada rehecha con una captura real** (CMU 88_05: una persona entra corriendo, hace la rondada y sale en mortal atrás). El cuerpo pasa inclinado y haciendo curva, no por la vertical; el brazo llega estirado a la primera mano (175°) y el codo cede después; la segunda mano se apoya más adelante y los dos pies bajan juntos mirando hacia atrás. Dura 0,71 s. La anterior, dibujada a mano, forzaba los codos.
- **Suelta de la barra:** las piernas se recogen y se estiran al llegar; la velocidad al soltar compensa el punto del arco en que se suelta.
- **Caídas:** las piernas llegan recogidas y buscan el suelo poco a poco.
- **Pruebas ajustadas:** «Parado» no mide mientras se sacude el polvo (ese gesto sí mueve un pie). «Tras recibir» exige brazos abiertos pero no en T, como se pidió para el equilibrio (antes exigía más de 0,8 rad).
- Pendiente: visto bueno viendo el vídeo e iPhone.

### 28/12/2026 · Arrancada, salto parado, escalón, barra y carrera

- **Arrancar:** captura real (CMU 143_03) con los pies anclados donde estaban hasta que se levantan.
- **Salto desde parado:** captura real (CMU 13_19): se sienta con los brazos atrás, los lanza, vuela y se hunde al recibir. La carga pasa a 0,15 s.
- **Subir un muro bajo con un pie:** tronco y brazos de una captura real (CMU 127_33); las piernas las sigue colocando el juego y el paso es más rápido.
- **Soltarse de la barra sin truco:** cae a dos pies, con las piernas debajo del cuerpo (antes las echaba delante como en un salto de longitud).
- **Agarre de la barra:** manos a la anchura de los hombros.
- **Carrera, a velocidad de crucero:** los hombros se inclinan 15° (antes 4), el tronco se mece 7° a los lados y el cuerpo sube y baja 11 cm; el codo se abre y se cierra (60–88°). Los hombros siguen girando más que en las tomas reales (38° frente a 13–22).
- **Mancha negra del pantalón:** era la sombra pintada en la textura, medida con las piernas juntas.
- **Web:** la página reutiliza los números de los objetos gráficos (`tools/web_ligera.py`); antes las listas crecían sin fin.
- **Kong:** la mano de carrera pisaba la palma los primeros fotogramas del apoyo; ahora manda la palma.
- **Segundo toque de SALTO durante la carga:** ya no se pierde, vale en cuanto despega.
- **Pruebas ajustadas:** la batida con triple tirabuzón admite la pierna 6 cm más baja (medido igual en el código anterior), el sideflip con botón cae a 62° (igual que antes; el límite pasa de 60 a 65) y los umbrales de velocidad del pivote siguen la arrancada real.
- **Barra como en gimnasia** (ficha «Nivel 3 – Barras asimétricas» que envió el usuario): manos a la anchura de los hombros, codos a los
  lados y algo atrás, piernas juntas y extendidas, cabeza neutra; apoyo recto con los pies detrás; vuelta atrás con el cuerpo recto y
  ahuecado (antes carpado); impulso atrás de verdad (piernas delante, atrás y arriba hasta la horizontal). Movimiento nuevo: **Subida de
  estómago** (`Pullover`), colgado casi quieto con joystick atrás + VAULT.
- Pendiente: visto bueno viendo el vídeo, y confirmar en el iPhone que ya no se recarga.
- **Más movimientos de barra (28/12):** corte de pierna al frente y atrás (joystick ←/→ apoyado), vuelta al frente a caballo (↑), vertical sobre la barra
  (impulso + VAULT) y salida de plantillas (impulso + SALTO). Prueba permanente `t_barra_gimnasia`: el pie pasa por encima de la barra, las manos no se separan más de
  14 cm, la vertical queda recta y la salida cae de pie.
- **Estilo parkour en las barras:** el usuario no lo quiere olímpico. Cada pierna va por su cuenta, rodillas sueltas, una llega tarde a la patada, tijera en la vertical y
  golpe de rodilla al subir; los movimientos duran menos y se encadenan antes.
- **Dorsales:** la tela y la piel bajo la axila siguen al tórax y no al hombro (`tools/personaje/dorsal.py` sobre `atleta.glb`), y con el brazo por encima de la cabeza el
  deltoides se recoge (`HOMBRO_RECOGE`). En reposo la forma no cambia: solo se tocaron los pesos.
