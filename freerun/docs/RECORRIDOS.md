# Recorridos de parkour y acrobacias

Fichas generadas desde scripts/level/courses.gd (`godot --headless -s res://tools/course_sheets.gd`).
Coordenadas del mundo en metros; distancias medidas a lo largo del recorrido entre caras de las piezas.
Cada recorrido lo completa el personaje real en la prueba `t_courses` (tests/course_bot.gd).

| Tipo | Recorridos |
|---|---|
| Parkour urbano | 1 |
| Parkour vertical | 0 |
| Saltos mortales | 1 |
| Acrobacias avanzadas | 0 |
| Parkour + mortales | 0 |

## Calle del Estuco · Parkour urbano · Normal

Fluidez en la calle: dos vaults, lazy, subida, wall run y precisión sin dejar de correr.

Entorno: Calle urbana · Salida en (-240.0, 252.0) mirando a norte · Longitud 110 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Muro bajo | (-240.0, 0.02, 236.0) | 3.50 × 0.90 × 0.35 | salida 15.8 m | 8.2 m | Speed Vault | calle (pavimento) | Kash o salto directo; por los lados se rodea |
| 2 · Jardinera | (-240.0, 0.02, 227.0) | 3.00 × 1.00 × 1.30 | 8.2 m | 7.8 m | Kong Vault | calle | Dive kong saltando desde más lejos; subirse y saltar |
| 3 · Barandilla en diagonal | (-240.0, 0.02, 218.5) | 4.20 × 0.65 × 0.15 | 7.8 m | 5.4 m | Lazy Vault | calle | Speed vault de frente; precisión sobre la barra |
| 4 · Plataforma | (-240.5, 0.02, 209.0) | 3.00 × 0.70 × 8.00 | 5.4 m | 0.0 m | Subida (step up) | plataforma 3 × 8 m | Kong up; precisión desde la barandilla |
| 5 · Pared de wall run | (-238.4, 0.02, 200.5) | 0.60 × 4.00 × 14.00 | 0.0 m | 10.3 m | Wall Run + Wall Jump | calle, a la izquierda de la pared | Tic-tac; seguir corriendo por la plataforma y saltar |
| 6a · Muro | (-240.8, 0.02, 183.0) | 4.50 × 0.80 × 0.35 | 10.3 m | 5.2 m | Speed Vault | calle | Step vault o kash |
| 6b · Muro | (-240.8, 0.02, 177.5) | 4.50 × 0.80 × 0.35 | 5.2 m | 7.3 m | Speed Vault | calle | Dash vault o salto directo |
| 7a · Escalón | (-240.0, 0.02, 169.0) | 3.00 × 0.60 × 2.00 | 7.3 m | 0.0 m | Subida | escalón 0,6 m | Salto directo al 2.º |
| 7b · Escalón | (-240.0, 0.02, 167.0) | 3.00 × 1.20 × 2.00 | 0.0 m | 0.0 m | Subida | escalón 1,2 m | Kong up desde el suelo |
| 7c · Terraza | (-240.0, 0.02, 161.0) | 3.00 × 1.80 × 10.00 | 0.0 m | 2.6 m | Subida | terraza 3 × 10 m a 1,8 m | Escalada lateral (borde a 1,8 m) |
| 8 · Plataforma de precisión | (-240.0, 0.02, 152.2) | 1.60 × 1.80 × 2.40 | 2.6 m | meta 7.0 m | Precision Jump (2,6 m) | plataforma 1,6 × 2,4 m | Salto largo en carrera (también cae dentro); bajar con mortal o rodando |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Escalera de Mortales · Saltos mortales · Normal

Cinco saltos con el aire justo para cada mortal: adelante, atrás, lateral, doble y libre.

Entorno: Zona deportiva · Salida en (-212.0, 254.0) mirando a norte · Longitud 133 m · Ancho 9 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Subida 1 | (-212.0, 0.02, 247.0) | 4.00 × 1.00 × 3.00 | salida 7.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Plataforma 1 m | (-212.0, 0.02, 241.0) | 4.00 × 1.00 × 6.00 | 0.0 m | 2.5 m | Frontflip (salto en carrera) | colchonetas a 3-11 m del borde | Mortal lateral o backflip parado |
| Colchonetas 1 | (-212.0, 0.02, 231.0) | 6.00 × 0.04 × 9.00 | 2.5 m | 1.5 m | Recepción | colchoneta |  |
| Subida 2 | (-212.0, 0.02, 225.0) | 4.00 × 1.20 × 3.00 | 1.5 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Plataforma 1,2 m | (-212.0, 0.02, 219.0) | 4.00 × 1.20 × 6.00 | 0.0 m | 2.0 m | Gainer (mortal atrás en carrera) | colchonetas a 2-10 m del borde | Backflip parado en la plataforma (6 m de fondo) |
| Colchonetas 2 | (-212.0, 0.02, 209.5) | 6.00 × 0.04 × 9.00 | 2.0 m | 7.0 m | Recepción | colchoneta |  |
| 3 · Bloque 0,8 m | (-212.0, 0.02, 196.0) | 3.00 × 0.80 × 4.00 | 7.0 m | 1.5 m | Sideflip | colchonetas laterales y al frente | Aerial o mortal adelante |
| Colchonetas 3 | (-212.0, 0.02, 188.2) | 7.00 × 0.04 × 8.50 | 1.5 m | 1.0 m | Recepción | colchoneta |  |
| Subida 4 | (-212.0, 0.02, 183.0) | 3.50 × 4.00 × 8.00 | 1.0 m | 0.0 m | Subir corriendo | escalones |  |
| 4 · Torre 4 m | (-212.0, 0.02, 173.5) | 4.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Front (doble mortal adelante) | colchonetas grandes 7 × 14 m | Mortal con tirabuzón (Full) o simple con caída larga y rodada |
| Colchonetas 4 | (-212.0, 0.02, 163.0) | 7.00 × 0.04 × 14.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Subida 5 | (-212.0, 0.02, 154.0) | 3.50 × 5.00 × 10.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 5 · Torre 5 m | (-212.0, 0.02, 142.5) | 4.00 × 5.00 × 3.00 | 0.0 m | 2.0 m | Combinación libre (doble con tirabuzón, cork...) | foso de espuma 8 × 14 m | Triple mortal en el foso; caída con rodada |
| Foso de espuma | (-212.0, 0.02, 132.0) | 8.00 × 0.04 × 14.00 | 2.0 m | meta 2.0 m | Recepción libre | foso de espuma (recepción blanda) |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 9 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

