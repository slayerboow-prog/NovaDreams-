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
