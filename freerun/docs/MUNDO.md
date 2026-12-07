# PROFECT FREERUNN — Mundo abierto

Ciudad mediterránea moderna junto a una costa de acantilados de piedra caliza. Un solo mundo
conectado, compacto y denso, pensado para jugarlo: cada banco, muro, tejado y roca es una
oportunidad de parkour. Coordenadas en metros (Godot): **x** este, **z** sur, **y** altura.
El nivel del suelo de la ciudad es y = 0 y el nivel del mar y = −0,5.

## Distribución (vista desde arriba, norte arriba)

```
              x: -150      -110   -45            45        75    100                  300
  z -160  ┌───────────────────────────────────────────────────────────────────────────────┐
          │                      │  DISTRITO INDUSTRIAL           │ PUERTO │              │
          │                      │  contenedores, naves, grúas,   │ muelles│   MAR        │
          │                      │  pasarelas, tuberías, andamios │ barcos │              │
  z  -75  │        ┌─────────────┼────────────────────────────────┼────────┤              │
          │ GIMNASIO│ RESIDENCIAL│  CENTRO URBANO (núcleo de      │ AZOTEAS│ acantilado   │
          │ (indoor)│ casas,     │  pruebas: vaults, wall run,    │ edificios urbano 15-20 m │
          │         │ balcones,  │  azoteas, piscina, plaza,      │ puentes,│ ┌──────────┐ │
          │         │ patios,    │  parque de obstáculos)         │ escaleras│ PLAYA    │ │
          │         │ garajes    │                                │ paseo ──┼─▶ (boya)   │ │
  z   45  │         └────────────┼────────────────────────────────┼─────────┤ └──────────┘ │
          │                      │  PARQUE URBANO (desniveles,    │ COSTA: precipicios,     │
          │                      │  barras, rocas, juegos)        │ calas 1·2·3, cuevas,    │
  z  105  │                      ├────────────────────────────────┤ acantilados 3 → 30 m    │
          │                      │  CASCADAS Y POZAS (interior)   │ (la Punta, 30 m, al sur)│
  z  165  └───────────────────────────────────────────────────────────────────────────────┘
```

## Tres niveles de recorrido

1. **Callejero** (0–1,5 m): bancos, bordillos, jardineras, bolardos, vallas, muretes, cajas.
2. **Intermedio** (1,5–8 m): marquesinas, terrazas, balcones, andamios, contenedores, plataformas.
3. **Elevado** (8–30 m): azoteas, puentes entre edificios, grúas, acantilados y saltos al agua.

Cada nivel se enlaza con los otros por varias rutas (escaleras de emergencia, contenedores
apilados, marquesinas, andamios, senderos excavados en la roca).

## Zonas

| Zona | Rango (x, z) | Contenido |
|---|---|---|
| Centro urbano (núcleo) | x −45..45, z −75..45 | Se conserva tal cual (todas las pruebas de mecánicas). Se abren los muros perimetrales para conectar. |
| Industrial | x −45..75, z −160..−75 | Contenedores apilados, naves con azotea, pasarelas a 5 m, tuberías, andamios, grúa con pasarela a 12 m, muelles de carga. |
| Puerto | x 75..100, z −160..−75 | Muelles, bolardos, barcos amarrados, grúa portuaria, saltos al mar desde el muelle y la grúa. |
| Residencial | x −110..−45, z −75..45 | Casas de 1–4 plantas, balcones accesibles, garajes, patios, escaleras exteriores, muros y vallas. |
| Gimnasio | x −150..−110, z −35..5 | Se conserva (entrenamiento indoor), enlazado por la calle del residencial. |
| Azoteas | x 45..100, z −75..45 | Edificios de 6–24 m con tejados conectados, puentes, escaleras de emergencia, andamios; termina en el acantilado urbano sobre el mar (ruta ciudad → salto al mar). |
| Paseo marítimo y playa | x 45..147, z −22..22 | Paseo desde el centro hasta la playa de la boya (se conserva). |
| Parque urbano | x −45..45, z 45..105 | Terrazas a distintas alturas, muros, barras, rocas, estructuras de juego. |
| Cascadas y pozas | x −40..45, z 105..165 | Terrazas de roca a 0/4/9/15 m con pozas profundas y cascadas entre ellas. |
| Costa y acantilados | x 45..170, z 22..200 | Precipicios con senderos y escalones en la roca, salientes a 3, 5, 8, 10, 15, 20, 25 y 30 m; tres calas distintas (playa y cueva · paredes verticales y arco · cala profunda bajo la Punta). |

## Agua

Mar con volúmenes de agua funcionales (profundidad ≥ 8 m bajo los saltos altos), calas, pozas
y la piscina. Entrada reconocida por postura (cabeza, pies, lado/plancha, tras mortales y
giros), salpicadura, ondas, sonido, nado y salida por orillas, rampas y bordes.

## Rendimiento

La geometría se fusiona por zona y material (una malla por trozo de 48 m y material) y cada
trozo tiene un único cuerpo estático con formas simples. Los trozos lejanos se ocultan por
distancia (y la niebla los funde). Sin scripts por objeto decorativo. Colisión precisa en los
obstáculos funcionales y ninguna (o simplificada) en la decoración.

## Saltos al agua (implementados)

Cada saliente lleva una placa morada en el borde. Altura sobre el agua que hay debajo:

| Saliente | Posición (x, y, z) | Altura | Cae en |
|---|---|---|---|
| Muelle | 131, 0.5, −118 | 1 m | Puerto |
| Roca 3 m | 127, 2.5, 51 | 3 m | Mar |
| Roca 5 m · Pináculo 8 m | 114/122, 4.5/7.5, 67.5 | 5 / 8 m | Cala 1 |
| Cala 10 m | 110, 9.5, 96.6 | 10 m | Cala 1 (cueva marina debajo del macizo) |
| Arco 11 m | 138.5, 11, 134 | 11,5 m | Cala 2 |
| Grúa 12 m | 119, 12.6, −134 | 13 m | Puerto |
| Mirador 15 m · Pared 15 m | 138/111.4, 14.5, 117/134 | 15 m | Mar / Cala 2 |
| Azotea 15 m · 18 m | 99, 15/18, −38/−62 | 15,5 / 18,5 m | Mar (acantilado urbano) |
| Acantilado 20 m · Cala 20 m | 126/107.4, 19.5, 146.4/183 | 20 m | Cala 2 / Cala 3 |
| Cornisa 25 m | 138.6, 24.5, 165 | 25 m | Mar |
| La Punta 30 m | 125, 29.5, 193.4 | 30 m | Cala 3 |
| Cascadas | (−15, 15, 156) · (15, 9, 144) · (25, 4, 127) | 6 / 5 / 4 m | Pozas de 5 m |

Mar con 11,5 m de profundidad bajo los saltos altos; pozas de 5 m. Se sale del agua trepando a
un borde (SALTO) o andando por las orillas en pendiente (playa, cala 1, rocas a ras de agua).

## Pruebas automáticas (tests/test_runner.gd · t_open_world)

- Hay salientes de 3, 5, 8, 10, 15, 20, 25 y 30 m.
- Cada saliente es roca firme a su altura y tiene agua con profundidad suficiente para la caída.
- Suelo continuo del centro a todos los distritos (industrial, puerto, residencial, gimnasio,
  azoteas, paseo y playa, parque, sendero de la costa, prado).
- Geometría fusionada (miles de piezas en ~200 mallas).
- Salto real de 30 m desde la Punta: entra en el agua y nada.
- Salida del mar andando por la orilla.

---

# Mundo principal: distritos del norte (scripts/level/districts.gd)

Al norte de la ciudad, cruzando la **Avenida Norte** (bulevar de 25 m, z −190..−165, con
mediana arbolada, farolas, pasos de cebra, coches y arcos de entrada), el mundo crece hasta
z −515 con cuatro zonas nuevas y un punto de encuentro. Se construyen con su propio WorldKit
(trozos de fusión de 96 m) y se suman al grafo de parkour del mundo.

```
            x: -170          -85             5               100
  z -515  ┌──────────────────────────────────────────────────────┐  macizo norte + rascacielos de fondo
          │   ┌ ACADEMY ┐          PUNTO DE                       │
          │   │ x −140  │          ENCUENTRO  (−30, −470)         │
  z -430  │   └─ −82 ───┘ entrada sur ↓   ↑ calle de Neon         │
  z -425  ├──────────────┬───────────────┬────────────────────────┤
          │   ORIGINS    │ NEON DISTRICT │  SKYLINE               │
          │   hormigón   │ noche, neón,  │  torres 12–48 m,       │  mar
          │   encofrado  │ azoteas 8–20m │  puentes, helipuerto   │
  z -190  ├──────────────┴───────────────┴────────────────────────┤
          │                 AVENIDA NORTE                          │
  z -165  └──────────────────────────────────────────────────────┘  (ciudad, industrial y competitivo al sur)
```

| Distrito | Rango (x, z) | Identidad y contenido |
|---|---|---|
| **Origins** | −170..−85, −425..−190 | Hormigón brutalista encofrado (patrón de tablas, latiguillos, manchas). «Le Mur» de muros medidos (0,46–3,4 m), «La Torre» de 6 cuerpos de 2,2 m para trepar, gran escalinata con barandillas hasta una plataforma a 6 m sobre pilotes con bloques de viviendas (18 y 15 m) y jardín secreto en la azotea, pilares de precisión, anfiteatro, parque de barandillas. Cielo cubierto suave. |
| **Neon District** | −85..5, −425..−190 | Ciudad vertical de noche: calle principal con viaducto de tren a 9 m y estación, manzanas de 8–20 m con callejones de 2,4 m (saltos entre azoteas), escaleras de emergencia, rótulos verticales y de fachada que parpadean, toldos, cables con farolillos, máquinas expendedoras, asfalto mojado con reflejos, puente entre azoteas a 6 m. |
| **Skyline** | 5..100, −425..−190 | Rascacielos de muro cortina (oficinas iluminadas) con base de piedra y aletas; torres de 15–48 m enlazadas por puentes de celosía a 24, 36 y 48 m, helipuerto, escalones de acero, escaleras de emergencia, fuentes, torre del puerto con salto de 30 m al mar. Hora dorada. |
| **Freerunning Academy** | −140..−82, −506..−430 | Nave de 58 × 76 m con lucernarios: 2 fosos de espuma con plataformas de 1,5 · 3 · 4,5 m, 4 camas elásticas, pista de tumbling y zona de mortales sobre colchoneta, barras a 1 · 1,6 · 2,2 m y de balanceo, «Parkour Lab» (calle de vaults medida, escalones, torre de 4,5 m), entreplanta a 4 m. Se llega desde Origins. |
| **Punto de encuentro** | (−30, −470) | Plaza con fuente de dos alturas, bancos, anillo de palmeras y pinos, muretes de calentamiento y plano de distritos. Se llega por la calle principal de Neon. |

La Academia se diseñó en coordenadas locales y se coloca con `ACADEMY_OFS` en la franja norte:
**no pisa el parque competitivo** (x −170..−45, z −165..−80), que se conserva intacto.

## Atmósfera por zona (scripts/level/zone_atmosphere.gd)

Mezcla cielo, sol (color, energía y dirección), luz ambiente, niebla, exposición y saturación
según la distancia del jugador a cada distrito, con 40 m de transición y suavizado temporal
(sin saltos al viajar). Neon: noche morada con relleno azulado. Skyline: hora dorada (sol a
−17°). Origins: cubierto suave. Academia: más luz de relleno. El resto del mundo queda con el
mediodía mediterráneo de siempre. No cambia la activación de niebla ni sombras (presets
gráficos). Al entrar en un distrito aparece su nombre (fuera del competitivo) y suena un
ambiente procedural en bucle de 4 s: zumbido y sintetizador (Neon), viento en altura (Skyline),
ciudad sorda (Origins), tono de nave (Academia).

## Viaje

Pausa › **Viajar a un distrito**: Urban City, Origins, Neon, Skyline, cima de la torre de
Skyline (48 m), Academy, Punto de encuentro y la costa (no disponible en el competitivo).

## Rendimiento

- Una malla por trozo de 96 m y material en los distritos (~226 mallas para ~6 600 piezas);
  ocultación por distancia a 300 m.
- Materiales planos, de cristal y emisivos sin sombra proyectada (suelos, neones, cristal).
- Rótulos de texto con distancia de visibilidad; fondo de rascacielos sin colisión.
- Medido con el renderizador (software, 1280 × 720): 1 100–1 450 llamadas de dibujo según la
  vista, del mismo orden que la parte antigua del mapa (1 100–1 500). Los FPS de esa máquina
  no son representativos de un móvil: queda pendiente medir en un dispositivo real.

## Pruebas automáticas (t_districts)

- Las 6 apariciones (Origins, Neon, Skyline, cima, Academy, encuentro) sobre suelo firme.
- Suelo continuo de la ciudad a cada distrito, a la Academia y al punto de encuentro.
- Se entra corriendo desde la avenida a Origins, Neon y Skyline sin trabarse.
- Geometría de distritos fusionada (< 260 mallas).
- La Academia no se solapa con el parque competitivo.
- Cama elástica: corriendo hacia ella lanza (~1,7 m, como la boya).
- Mortal desde la plataforma de 4,5 m al foso de espuma sin recepción dura.
- Atmósfera: Neon de noche, Skyline con sol bajo, la ciudad sin cambios; transición suave.
- Ambiente sonoro en bucle; viaje desde la pausa.
- `t_open_world` sigue comprobando que **todas** las superficies pisables del mapa (incluidos
  los distritos) se alcanzan desde el suelo con los movimientos del atleta.

# Entorno interactivo

Todo lo que se ve a la altura del juego tiene colisión y se usa con los movimientos de siempre
(vaults, kong, wall run, tic tac, subidas, agarres, barras, precisiones): barandillas y
pasamanos, rótulos de neón, balcones y sus barandillas de cristal, aletas de los rascacielos,
carteles de azotea (wall run), cables entre azoteas de Neon (barras a 6 m), barandillas de
puentes y del viaducto, celosías bajo los puentes, techos de coche, postes, colchonetas de la
academia. Sin colisión quedan solo la pintura del suelo, las luminarias, los cubos de espuma,
el agua de la fuente, las cubiertas a más de 9 m y el fondo lejano. El grafo de parkour sigue
comprobando que cada superficie pisable se alcanza (2 164 superficies).

## Trucos del entorno (salen solos, sin botón)

| Truco | Cuándo | Puntos |
|---|---|---|
| **Rail Balance** | Andar 2 m seguidos sobre un murete o barandilla estrecha. Brazos en cruz que corrigen el equilibrio. | 200 × 1,1 |
| **Rail Precision** | Salto clavado sobre una barandilla o barra (apoyo < 12 cm, medido en el punto de contacto): saltar estando encima y volver a caer en ella. Caer en una viga de 30 cm sigue siendo Precision Jump. | 320 × 1,5 |
| **Roof Gap** | Salto de un apoyo alto a otro por encima de un vacío de 2,5 m o más (entre azoteas, sobre una calle). Dificultad según distancia y caída. | 300 × 1,4 |
| **Pole Spin** (giro en farola) | Corriendo hacia una farola o poste fino (≤ 0,26 m), SALTO: lo agarra con la mano del lado del poste, da una vuelta completa con los pies despegados y sale corriendo en la dirección en que venía. Necesita el círculo de 0,55 m libre y suelo a nivel. Las farolas del paseo y de la plaza de la boya tienen brazo y luminaria. | 260 × 1,3 |

## Gráficos

- Resplandor (bloom) del neón: umbral alto de día (solo brilla lo muy luminoso) y bajo de noche
  en Neon; desactivado en el preset bajo.
- Copas de árbol que se mecen con el viento (rachas y temblor de hojas en el shader, sin CPU).
- Sombra de contacto a ras de calle en el pie de muros, bancos y obstáculos.
- Coronaciones y azoteas de hormigón envejecido (manchas de humedad).

Prueba automática: `t_env_tricks`.
