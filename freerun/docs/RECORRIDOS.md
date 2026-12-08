# Recorridos de parkour y acrobacias

Fichas generadas desde scripts/level/courses.gd (`godot --headless -s res://tools/course_sheets.gd`).
Coordenadas del mundo en metros; distancias medidas a lo largo del recorrido entre caras de las piezas.
Cada recorrido lo completa el personaje real en la prueba `t_courses` (tests/course_bot.gd).

| Tipo | Recorridos |
|---|---|
| Parkour urbano | 5 |
| Parkour vertical | 5 |
| Saltos mortales | 5 |
| Acrobacias avanzadas | 5 |
| Parkour + mortales | 3 |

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

Entorno: Zona deportiva · Salida en (-213.5, 250.0) mirando a norte · Longitud 133 m · Ancho 9 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Subida 1 | (-213.5, 0.02, 243.0) | 4.00 × 1.00 × 3.00 | salida 7.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Plataforma 1 m | (-213.5, 0.02, 237.0) | 4.00 × 1.00 × 6.00 | 0.0 m | 2.5 m | Frontflip (salto en carrera) | colchonetas a 3-11 m del borde | Mortal lateral o backflip parado |
| Colchonetas 1 | (-213.5, 0.02, 227.0) | 6.00 × 0.04 × 9.00 | 2.5 m | 1.5 m | Recepción | colchoneta |  |
| Subida 2 | (-213.5, 0.02, 221.0) | 4.00 × 1.20 × 3.00 | 1.5 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Plataforma 1,2 m | (-213.5, 0.02, 215.0) | 4.00 × 1.20 × 6.00 | 0.0 m | 2.0 m | Gainer (mortal atrás en carrera) | colchonetas a 2-10 m del borde | Backflip parado en la plataforma (6 m de fondo) |
| Colchonetas 2 | (-213.5, 0.02, 205.5) | 6.00 × 0.04 × 9.00 | 2.0 m | 7.0 m | Recepción | colchoneta |  |
| 3 · Bloque 0,8 m | (-213.5, 0.02, 192.0) | 3.00 × 0.80 × 4.00 | 7.0 m | 1.5 m | Sideflip | colchonetas laterales y al frente | Aerial o mortal adelante |
| Colchonetas 3 | (-213.5, 0.02, 184.2) | 7.00 × 0.04 × 8.50 | 1.5 m | 1.0 m | Recepción | colchoneta |  |
| Subida 4 | (-213.5, 0.02, 179.0) | 3.50 × 4.00 × 8.00 | 1.0 m | 0.0 m | Subir corriendo | escalones |  |
| 4 · Torre 4 m | (-213.5, 0.02, 169.5) | 4.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Front (doble mortal adelante) | colchonetas grandes 7 × 14 m | Mortal con tirabuzón (Full) o simple con caída larga y rodada |
| Colchonetas 4 | (-213.5, 0.02, 159.0) | 7.00 × 0.04 × 14.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Subida 5 | (-213.5, 0.02, 150.0) | 3.50 × 5.00 × 10.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 5 · Torre 5 m | (-213.5, 0.02, 138.5) | 4.00 × 5.00 × 3.00 | 0.0 m | 2.0 m | Combinación libre (doble con tirabuzón, cork...) | foso de espuma 8 × 14 m | Triple mortal en el foso; caída con rodada |
| Foso de espuma | (-213.5, 0.02, 128.0) | 8.00 × 0.04 × 14.00 | 2.0 m | meta 2.0 m | Recepción libre | foso de espuma (recepción blanda) |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 9 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Callejón del Mercado · Parkour urbano · Fácil

Entre los puestos del mercado: step vault, speed vault, kong, subida y una precisión corta.

Entorno: Calle comercial · Salida en (-187.0, -221.0) mirando a norte · Longitud 67 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Murete de la frutería | (-187.0, 0.02, -235.2) | 3.00 × 0.46 × 0.35 | salida 14.0 m | 7.0 m | Step Vault | suelo, a 1.7 m | Saltarlo directo o rodearlo |
| 2 · Banco de piedra | (-187.0, 0.02, -242.5) | 3.50 × 0.90 × 0.35 | 7.0 m | 7.0 m | Speed Vault | suelo, a 2.1 m | Kash; pasar por el lado |
| 3 · Puesto de fruta | (-187.0, 0.02, -250.4) | 3.00 × 1.00 × 1.30 | 7.0 m | 6.0 m | Kong Vault | suelo, pasada la caja | Dive kong; subirse y bajar |
| 4 · Muelle de carga | (-187.0, 0.02, -260.0) | 3.00 × 0.70 × 6.00 | 6.0 m | 2.0 m | Subida (step up) | muelle 3 × 6 m a 0,7 m | Kong up; subir por la rampa lateral |
| 5 · Palé | (-187.0, 0.02, -266.0) | 1.60 × 0.70 × 2.00 | 2.0 m | 7.0 m | Precision Jump (2.0 m) | plataforma 1.6 × 2.0 m | Saltar directo al suelo |
| 6 · Barandilla de la escalera | (-187.0, 0.02, -274.1) | 4.20 × 0.65 × 0.15 | 7.0 m | 32.0 m | Lazy Vault | suelo | Speed vault de frente; precisión encima |
| Ruta alta · cajas | (-183.2, 0.02, -309.1) | 1.50 × 1.00 × 6.00 | 32.0 m | 2.0 m | Subida y precisión de caja en caja | ruta alternativa | Ruta alta: cajas de 1 m a la derecha del puesto |
| Ruta alta · cajas | (-183.2, 0.02, -316.1) | 1.50 × 1.00 × 4.00 | 2.0 m | meta 32.0 m | Precisión (2 m) | ruta alternativa | Ruta alta |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Azoteas del Puerto · Parkour urbano · Difícil

De azotea en azotea a 3 m: saltos entre edificios, kong, pretil, bajada y precisión final.

Entorno: Azoteas · Salida en (-197.0, 250.0) mirando a norte · Longitud 77 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Escalera de incendios | (-197.0, 0.02, 240.0) | 4.00 × 3.00 × 6.00 | salida 10.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Azotea A | (-197.0, 0.02, 229.0) | 3.00 × 3.00 × 10.00 | 0.0 m | 3.0 m | Correr por la azotea | azotea 3 × 10 m |  |
| 2 · Azotea B | (-197.0, 0.02, 218.0) | 3.00 × 3.00 × 6.00 | 3.0 m | 0.0 m | Salto entre edificios (3 m) | azotea B | Precisión parada al borde; bajar por la fachada |
| 3 · Equipo de aire | (-197.0, 3.02, 214.4) | 3.00 × 1.00 × 1.30 | 0.0 m | 0.0 m | Kong Vault | suelo, pasada la caja | Pasarlo por el lado; dash vault |
| Azotea B | (-197.0, 0.02, 211.2) | 3.00 × 3.00 × 5.00 | 0.0 m | 0.0 m |  | azotea B |  |
| 4 · Pretil | (-197.0, 3.02, 208.5) | 3.00 × 0.90 × 0.35 | 0.0 m | 0.0 m | Speed Vault | suelo, a 2.1 m | Step vault |
| Azotea B | (-197.0, 0.02, 206.9) | 3.00 × 3.00 × 3.00 | 0.0 m | 2.0 m |  | azotea B |  |
| 5 · Azotea C (más baja) | (-197.0, 0.02, 199.4) | 3.00 × 1.80 × 8.00 | 2.0 m | 2.6 m | Bajada corriendo (1,2 m) | azotea C a 1,8 m | Mortal adelante a la azotea baja |
| 6 · Viga del cartel | (-197.0, 0.02, 191.6) | 1.60 × 1.80 × 2.40 | 2.6 m | 22.0 m | Precision Jump (2.6 m) | plataforma 1.6 × 2.4 m | Salto largo en carrera; bajar a la calle rodando |
| Ruta técnica · cornisa | (-193.3, 0.02, 162.4) | 1.00 × 3.00 × 12.00 | 22.0 m | meta 18.0 m | Cornisa estrecha (equilibrio) | ruta alternativa | Ruta técnica: cornisa de 1 m a la derecha de la azotea B |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Polígono Industrial · Parkour urbano · Normal

Entre naves y contenedores: thief, kash, double kong, trepada a un contenedor y precisión.

Entorno: Polígono industrial · Salida en (-56.0, 173.0) mirando a oeste · Longitud 79 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Barandilla del muelle | (-70.1, 0.02, 173.0) | 4.20 × 0.85 × 0.15 | salida 14.0 m | 7.0 m | Thief Vault | suelo | Speed vault; lazy de lado |
| 2 · Caja de carga | (-77.9, 0.02, 173.0) | 3.00 × 1.00 × 1.60 | 7.0 m | 8.0 m | Kash Vault | suelo, pasada la caja | Kong largo; subirse y saltar |
| 3 · Caja larga | (-87.8, 0.02, 173.0) | 3.00 × 1.00 × 2.00 | 8.0 m | 7.0 m | Double Kong | suelo, pasada la caja | Kong y paso encima |
| 4 · Palés apilados | (-95.9, 0.02, 173.0) | 3.00 × 0.46 × 0.35 | 7.0 m | 7.0 m | Step Vault | suelo, a 1.7 m | Saltarlos |
| 5 · Contenedor | (-106.1, 0.02, 173.0) | 4.00 × 2.60 × 6.00 | 7.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (2.6 m) | Rodear por la rampa de la nave |
| 6 · Contenedor 2 | (-114.1, 0.02, 173.0) | 3.00 × 2.60 × 6.00 | 2.0 m | 44.0 m | Precision Jump (2.0 m) | plataforma 3.0 × 6.0 m | Bajar y subir por la escalera lateral |
| Ruta alta · contenedor lateral | (-167.1, 0.02, 176.8) | 1.60 × 2.60 × 12.00 | 44.0 m | meta 40.0 m | Trepada lateral | ruta alternativa | Ruta alta: otro contenedor a la izquierda |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Paseo Marítimo · Parkour urbano · Normal

Por el paseo hacia el mar: bancos, barandilla, jardinera, wall run en el quiosco y salto al agua desde el muelle.

Entorno: Costa · Salida en (-133.0, -221.0) mirando a norte · Longitud 85 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Banco del paseo | (-133.0, 0.02, -235.2) | 3.50 × 0.90 × 0.35 | salida 14.0 m | 7.0 m | Speed Vault | suelo, a 2.1 m | Kash; saltar al banco y bajar |
| 2 · Barandilla del mirador | (-133.0, 0.02, -242.4) | 4.20 × 0.65 × 0.15 | 7.0 m | 7.0 m | Lazy Vault | suelo | Speed vault de frente |
| 3 · Jardinera | (-133.0, 0.02, -250.1) | 3.00 × 1.00 × 1.30 | 7.0 m | 6.0 m | Kong Vault | suelo, pasada la caja | Saltar a la jardinera |
| 4 · Tarima | (-133.0, 0.02, -260.3) | 3.00 × 0.70 × 7.00 | 6.0 m | 0.0 m | Subida | tarima 3 × 7 m | Kong up |
| 5 · Quiosco | (-131.4, 0.02, -266.8) | 0.60 × 4.00 × 12.00 | 0.0 m | 12.0 m | Wall Run + Wall Jump | suelo, a la izquierda de la pared | Seguir por la tarima y saltar |
| Rampa del muelle | (-133.0, 0.02, -284.8) | 4.00 × 1.60 × 4.00 | 12.0 m | 0.0 m | Subir corriendo | escalones |  |
| 6 · Muelle | (-133.0, 0.02, -295.8) | 4.00 × 1.60 × 14.00 | 0.0 m | meta 1.5 m | Correr por el muelle | muelle de madera a 1,6 m sobre el mar |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Muro de Escalada · Parkour vertical · Fácil

Trepar, subir, colgarse: muro de 2,2 m, segundo muro hasta 4 m, caída a la espuma, barra y muro final.

Entorno: Zona deportiva · Salida en (-203.0, -221.0) mirando a norte · Longitud 62 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Muro 2,2 m | (-203.0, 0.02, -235.0) | 4.00 × 2.20 × 4.00 | salida 12.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (2.2 m) | Escalera lateral |
| 2 · Muro hasta 4 m | (-203.0, 0.02, -239.0) | 4.00 × 4.00 × 4.00 | 0.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (4.0 m) | Bajar y rodear |
| Foso de espuma | (-203.0, 0.02, -248.0) | 8.00 × 0.04 × 10.00 | 2.0 m | 4.0 m | Recepción libre | foso de espuma (recepción blanda) |  |
| 3 · Barra | (-203.0, 2.34, -257.0) | 3.00 × 0.06 × 0.06 | 4.0 m | 6.0 m | Bar Catch + balanceo + Lache | suelo, 2-6 m más allá | Pasar por debajo |
| 4 · Muro final 2,6 m | (-203.0, 0.02, -265.1) | 4.00 × 2.60 × 4.00 | 6.0 m | 15.0 m | Wall Climb + Climb Up | arriba del muro (2.6 m) | Rodear por la derecha |
| Ruta fácil · escalones | (-199.2, 0.02, -283.1) | 1.50 × 1.10 × 2.00 | 15.0 m | 0.0 m | Subida por escalones | ruta alternativa | Ruta fácil: escalones de 1,1 y 2,2 m a la derecha |
| Ruta fácil · escalones | (-199.2, 0.02, -285.1) | 1.50 × 2.20 × 2.00 | 0.0 m | meta 5.0 m | Subida | ruta alternativa | Ruta fácil |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Torre de Andamios · Parkour vertical · Normal

Andamios: 2,4, 4,8 y 7,2 m trepando, precisión entre torres y bajada nivel a nivel.

Entorno: Obra industrial · Salida en (-174.0, -108.0) mirando a norte · Longitud 53 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Andamio 2,4 m | (-174.0, 0.02, -121.5) | 4.00 × 2.40 × 3.00 | salida 12.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (2.4 m) | Escalera de mano lateral |
| 2 · Andamio 4,8 m | (-174.0, 0.02, -124.5) | 4.00 × 4.80 × 3.00 | 0.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (4.8 m) | Escalera de mano lateral |
| 3 · Andamio 7,2 m | (-174.0, 0.02, -128.0) | 4.00 × 7.20 × 4.00 | 0.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (7.2 m) | Escalera de mano lateral |
| 4 · Torre 2 | (-174.0, 0.02, -133.5) | 1.60 × 7.20 × 3.00 | 2.0 m | 1.5 m | Precision Jump (2.0 m) | plataforma 1.6 × 3.0 m | Bajar y volver a subir |
| 5 · Nivel 4,8 | (-174.0, 0.02, -138.0) | 3.00 × 4.80 × 3.00 | 1.5 m | 1.5 m | Bajada (2,4 m) | plataforma 4,8 m |  |
| 6 · Nivel 2,4 | (-174.0, 0.02, -142.5) | 3.00 × 2.40 × 3.00 | 1.5 m | meta 15.0 m | Bajada (2,4 m) | plataforma 2,4 m |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Barras del Parque · Parkour vertical · Normal

Balanceo puro: tres barras con lache, kong up y muro de 2,8 m.

Entorno: Parque deportivo · Salida en (-56.0, 192.0) mirando a oeste · Longitud 63 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Barra | (-68.0, 2.34, 192.0) | 3.00 × 0.06 × 0.06 | salida 12.0 m | 6.0 m | Bar Catch + balanceo + Lache | suelo, 2-6 m más allá | Pasar por debajo |
| 2 · Barra | (-74.1, 2.34, 192.0) | 3.00 × 0.06 × 0.06 | 6.0 m | 6.0 m | Bar Catch + balanceo + Lache | suelo, 2-6 m más allá | Pasar por debajo |
| 3 · Barra | (-80.1, 2.34, 192.0) | 3.00 × 0.06 × 0.06 | 6.0 m | 7.0 m | Bar Catch + balanceo + Lache | suelo, 2-6 m más allá | Pasar por debajo |
| 4 · Bloque | (-88.7, 0.02, 192.0) | 3.00 × 1.30 × 3.00 | 7.0 m | 8.0 m | Kong Up | bloque a 1,3 m | Trepar |
| 5 · Muro 2,8 m | (-100.2, 0.02, 192.0) | 4.00 × 2.80 × 4.00 | 8.0 m | meta 15.0 m | Wall Climb + Climb Up | arriba del muro (2.8 m) | Rodear |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Fachada del Hotel · Parkour vertical · Difícil

Por la fachada: trepar a 2,6, 5,2 y 7,8 m, wall run en la terraza y bajada por las terrazas.

Entorno: Azoteas · Salida en (-410.0, -124.0) mirando a norte · Longitud 65 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Planta 1 (2,6 m) | (-410.0, 0.02, -139.0) | 4.00 × 2.60 × 6.00 | salida 12.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (2.6 m) | Escalera de servicio |
| 2 · Planta 2 (5,2 m) | (-410.0, 0.02, -148.0) | 4.00 × 5.20 × 12.00 | 0.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (5.2 m) | Escalera de servicio |
| 3 · Azotea (7,8 m) | (-410.0, 0.02, -156.5) | 4.00 × 7.80 × 5.00 | 0.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (7.8 m) | Bajar por la terraza |
| 4 · Terraza 5,2 | (-410.0, 0.02, -163.0) | 3.00 × 5.20 × 4.00 | 2.0 m | 2.0 m | Bajada (2,6 m) | terraza |  |
| 5 · Terraza 2,6 | (-410.0, 0.02, -169.0) | 3.00 × 2.60 × 4.00 | 2.0 m | meta 16.0 m | Bajada (2,6 m) | terraza |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Acantilado · Parkour vertical · Difícil

Roca a roca hasta 7,5 m sobre la arena y salto al mar desde la punta del acantilado.

Entorno: Costa · Salida en (-79.0, -221.0) mirando a norte · Longitud 82 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Roca 2,5 m | (-79.0, 0.02, -263.0) | 4.00 × 2.50 × 4.00 | salida 40.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (2.5 m) | Rodear por la arena |
| 2 · Roca 5 m | (-79.0, 0.02, -267.0) | 4.00 × 5.00 × 4.00 | 0.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (5.0 m) | Rodear |
| 3 · Roca suelta | (-79.0, 0.02, -272.5) | 3.00 × 5.00 × 3.00 | 2.0 m | 0.0 m | Precision Jump (2.0 m) | plataforma 3.0 × 3.0 m | Bajar y trepar de nuevo |
| 4 · Punta 7,5 m | (-79.0, 0.02, -276.0) | 4.00 × 7.50 × 4.00 | 0.0 m | 0.0 m | Wall Climb + Climb Up | arriba del muro (7.5 m) | Saltar al mar desde 5 m |
| 5 · Punta del acantilado | (-79.0, 0.02, -289.0) | 3.00 × 7.50 × 22.00 | 0.0 m | meta 1.5 m | Correr hasta la punta | roca a 7,5 m sobre el mar |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Foso de Espuma · Saltos mortales · Fácil

Primeros mortales: adelante, atrás y lateral desde 1 m con caída en espuma.

Entorno: Zona deportiva · Salida en (-169.0, -221.0) mirando a norte · Longitud 64 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Subida 1 | (-169.0, 0.02, -227.0) | 4.00 × 1.00 × 3.00 | salida 6.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Plataforma 1 m | (-169.0, 0.02, -232.0) | 3.00 × 1.00 × 4.00 | 0.0 m | 2.5 m | Frontflip | foso de espuma | Mortal lateral |
| Foso de espuma | (-169.0, 0.02, -240.0) | 8.00 × 0.04 × 7.00 | 2.5 m | 3.0 m | Recepción libre | foso de espuma (recepción blanda) |  |
| Subida 2 | (-169.0, 0.02, -246.5) | 4.00 × 1.00 × 3.00 | 3.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Plataforma 1 m | (-169.0, 0.02, -251.5) | 3.00 × 1.00 × 4.00 | 0.0 m | 2.0 m | Backflip / gainer | foso de espuma | Backflip parado |
| Foso de espuma | (-169.0, 0.02, -259.0) | 8.00 × 0.04 × 7.00 | 2.0 m | 3.0 m | Recepción libre | foso de espuma (recepción blanda) |  |
| 3 · Bloque 0,8 m | (-169.0, 0.02, -267.5) | 3.00 × 0.80 × 4.00 | 3.0 m | 1.5 m | Sideflip | foso de espuma | Aerial |
| Foso de espuma | (-169.0, 0.02, -274.5) | 8.00 × 0.04 × 7.00 | 1.5 m | meta 5.0 m | Recepción libre | foso de espuma (recepción blanda) |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Dunas de la Playa · Saltos mortales · Normal

Pasarelas de madera entre las dunas: frontflip y gainer a la arena, aerial y webster en la arena lisa.

Entorno: Costa · Salida en (-115.0, -221.0) mirando a norte · Longitud 66 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Pasarela 1 | (-115.0, 0.02, -227.0) | 4.00 × 1.20 × 3.00 | salida 6.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Mirador 1,2 m | (-115.0, 0.02, -232.0) | 3.00 × 1.20 × 4.00 | 0.0 m | 2.5 m | Frontflip | arena | Backflip parado |
| Colchonetas | (-115.0, 0.02, -240.0) | 7.00 × 0.04 × 7.00 | 2.5 m | 3.0 m | Recepción | colchoneta |  |
| Pasarela 2 | (-115.0, 0.02, -246.5) | 4.00 × 1.20 × 3.00 | 3.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Mirador 1,2 m | (-115.0, 0.02, -251.5) | 3.00 × 1.20 × 4.00 | 0.0 m | 2.0 m | Gainer | arena | Backflip parado |
| Colchonetas | (-115.0, 0.02, -259.0) | 7.00 × 0.04 × 7.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| 3 · Arena lisa (aerial y webster) | (-115.0, 0.02, -272.5) | 7.00 × 0.04 × 16.00 | 2.0 m | meta 5.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Plataformas del Puerto · Saltos mortales · Difícil

Contenedores de 2,6, 4 y 5,2 m: mortal atrás con tirabuzón, doble adelante y doble atrás.

Entorno: Puerto industrial · Salida en (-227.0, 250.0) mirando a norte · Longitud 103 m · Ancho 9 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Escalera 1 | (-227.0, 0.02, 242.0) | 4.00 × 2.60 × 5.50 | salida 8.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Contenedor 2,6 m | (-227.0, 0.02, 233.5) | 3.00 × 2.60 × 6.00 | 0.0 m | 2.0 m | Mortal atrás con tirabuzón (Full) | colchonetas | Backflip simple |
| Colchonetas | (-227.0, 0.02, 223.5) | 7.00 × 0.04 × 10.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Escalera 2 | (-227.0, 0.02, 216.5) | 4.00 × 4.00 × 8.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Contenedores 4 m | (-227.0, 0.02, 207.0) | 3.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Front | colchonetas grandes | Front full |
| Colchonetas | (-227.0, 0.02, 196.5) | 7.00 × 0.04 × 14.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Escalera 3 | (-227.0, 0.02, 187.5) | 4.00 × 5.20 × 10.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 3 · Torre 5,2 m | (-227.0, 0.02, 176.0) | 3.00 × 5.20 × 3.00 | 0.0 m | 2.0 m | Double Back | foso de espuma | Doble con tirabuzón |
| Foso de espuma | (-227.0, 0.02, 165.5) | 8.00 × 0.04 × 14.00 | 2.0 m | meta 10.0 m | Recepción libre | foso de espuma (recepción blanda) |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 9 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Tejados en Mortal · Saltos mortales · Difícil

Tejados de 3, 4 y 2 m: mortal adelante con tirabuzón, doble atrás y cork.

Entorno: Azoteas · Salida en (-385.0, 135.0) mirando a oeste · Longitud 69 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Escalera 1 | (-393.0, 0.02, 135.0) | 4.00 × 3.00 × 6.00 | salida 8.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Tejado 3 m | (-401.0, 0.02, 135.0) | 3.00 × 3.00 × 4.00 | 0.0 m | 2.0 m | Front Full (adelante con tirabuzón) | colchonetas | Frontflip |
| Colchonetas | (-410.0, 0.02, 135.0) | 7.00 × 0.04 × 10.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Escalera 2 | (-417.0, 0.02, 135.0) | 4.00 × 4.00 × 8.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Tejado 4 m | (-426.5, 0.02, 135.0) | 3.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Back | colchonetas grandes | Backflip |
| Colchonetas | (-436.0, 0.02, 135.0) | 7.00 × 0.04 × 12.00 | 2.0 m | meta 10.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Pared de Palm · Acrobacias avanzadas · Normal

Acrobacias de pared: palm flip, wall flip y, en las colchonetas, webster y gainer.

Entorno: Zona deportiva · Salida en (-56.0, 211.0) mirando a oeste · Longitud 64 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Colchonetas | (-69.0, 0.02, 211.0) | 7.00 × 0.04 × 6.00 | salida 10.0 m | 0.0 m | Recepción | colchoneta |  |
| 1 · Pared de palm (3 m) | (-72.5, 0.02, 211.0) | 1.60 × 3.00 × 1.00 | 0.0 m | 4.0 m | Palm Flip | colchonetas delante de la pared | Wall flip; tic-tac por el lado |
| Colchonetas | (-80.0, 0.02, 211.0) | 7.00 × 0.04 × 6.00 | 4.0 m | 0.0 m | Recepción | colchoneta |  |
| 2 · Pared de wall flip (3 m) | (-83.5, 0.02, 211.0) | 1.60 × 3.00 × 1.00 | 0.0 m | 4.0 m | Wall Flip | colchonetas delante de la pared | Palm flip |
| 3 · Pista (webster y gainer) | (-98.0, 0.02, 211.0) | 7.00 × 0.04 × 20.00 | 4.0 m | meta 10.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Pista de Tricking · Acrobacias avanzadas · Fácil

Tricking en llano: aerial, webster, gainer, cork y mortal lateral sobre colchonetas.

Entorno: Zona deportiva · Salida en (-151.0, -221.0) mirando a norte · Longitud 66 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Pista de colchonetas | (-151.0, 0.02, -254.0) | 7.00 × 0.04 × 50.00 | salida 8.0 m | meta 6.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Pasarela de Giros · Acrobacias avanzadas · Normal

Tirabuzones: back full y front full desde 2,5 m y cork en llano.

Entorno: Azoteas · Salida en (-426.0, -124.0) mirando a norte · Longitud 78 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Subida 1 | (-426.0, 0.02, -132.0) | 4.00 × 2.50 × 5.00 | salida 8.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Pasarela 2,5 m | (-426.0, 0.02, -139.0) | 3.00 × 2.50 × 4.00 | 0.0 m | 2.0 m | Back Full | colchonetas | Backflip |
| Colchonetas | (-426.0, 0.02, -148.0) | 7.00 × 0.04 × 10.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Subida 2 | (-426.0, 0.02, -155.0) | 4.00 × 2.50 × 5.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Pasarela 2,5 m | (-426.0, 0.02, -162.0) | 3.00 × 2.50 × 4.00 | 0.0 m | 2.0 m | Front Full | colchonetas | Frontflip |
| Colchonetas | (-426.0, 0.02, -171.0) | 7.00 × 0.04 × 10.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| 3 · Colchonetas (cork) | (-426.0, 0.02, -184.0) | 7.00 × 0.04 × 12.00 | 2.0 m | meta 10.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Muelle de Mortales · Acrobacias avanzadas · Difícil

Aerial en la arena, gainer desde el embarcadero y doble mortal atrás al mar desde la punta del muelle.

Entorno: Costa · Salida en (-97.0, -221.0) mirando a norte · Longitud 82 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Arena (aerial) | (-97.0, 0.02, -240.0) | 7.00 × 0.04 × 10.00 | salida 14.0 m | 2.0 m | Recepción | colchoneta |  |
| Embarcadero | (-97.0, 0.02, -247.0) | 4.00 × 1.20 × 3.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 1 · Embarcadero 1,2 m | (-97.0, 0.02, -252.5) | 3.00 × 1.20 × 5.00 | 0.0 m | 2.0 m | Gainer | arena | Backflip |
| Colchonetas | (-97.0, 0.02, -261.0) | 7.00 × 0.04 × 8.00 | 2.0 m | 2.0 m | Recepción | colchoneta |  |
| Muelle | (-97.0, 0.02, -267.0) | 4.00 × 3.00 × 6.00 | 2.0 m | 0.0 m | Subir corriendo | escalones |  |
| 2 · Muelle a 3 m | (-97.0, 0.02, -286.5) | 3.00 × 3.00 × 27.00 | 0.0 m | meta 1.5 m | Double Back al mar | mar | Mortal simple al mar |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Nave de Combos · Acrobacias avanzadas · Difícil

En la nave: wall flip en un contenedor, palm flip y cork desde 2,6 m.

Entorno: Nave industrial · Salida en (-385.0, 155.0) mirando a oeste · Longitud 62 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| Colchonetas | (-396.0, 0.02, 155.0) | 7.00 × 0.04 × 6.00 | salida 8.0 m | 0.0 m | Recepción | colchoneta |  |
| 1 · Contenedor de pie (wall flip) | (-399.5, 0.02, 155.0) | 1.60 × 3.00 × 1.00 | 0.0 m | 4.0 m | Wall Flip | colchonetas delante de la pared | Palm flip |
| Colchonetas | (-407.0, 0.02, 155.0) | 7.00 × 0.04 × 6.00 | 4.0 m | 0.0 m | Recepción | colchoneta |  |
| 2 · Pared (palm flip) | (-410.5, 0.02, 155.0) | 1.60 × 3.00 × 1.00 | 0.0 m | 4.0 m | Palm Flip | colchonetas delante de la pared | Wall flip |
| Escalera | (-415.0, 0.02, 155.0) | 4.00 × 2.60 × 5.00 | 4.0 m | 0.0 m | Subir corriendo | escalones |  |
| 3 · Contenedor 2,6 m | (-421.5, 0.02, 155.0) | 3.00 × 2.60 × 3.00 | 0.0 m | 2.0 m | Cork | colchonetas | Backflip |
| Colchonetas | (-430.0, 0.02, 155.0) | 7.00 × 0.04 × 10.00 | 2.0 m | meta 10.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Ruta de la Corona · Parkour + mortales · Normal

Parkour y mortales en la misma línea: speed, kong, frontflip, wall run y gainer.

Entorno: Calle · Salida en (-46.5, 155.0) mirando a oeste · Longitud 84 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Murete | (-57.7, 0.02, 155.0) | 3.50 × 0.90 × 0.35 | salida 11.0 m | 6.0 m | Speed Vault | suelo, a 2.1 m | Kash |
| 2 · Jardinera | (-64.5, 0.02, 155.0) | 3.00 × 1.00 × 1.30 | 6.0 m | 4.0 m | Kong Vault | suelo, pasada la caja | Dive kong |
| Escalinata | (-69.2, 0.02, 155.0) | 4.00 × 1.00 × 3.00 | 4.0 m | 0.0 m | Subir corriendo | escalones |  |
| 3 · Plataforma 1 m | (-74.2, 0.02, 155.0) | 3.00 × 1.00 × 4.00 | 0.0 m | 2.5 m | Frontflip | colchonetas | Bajar rodando |
| Colchonetas | (-82.2, 0.02, 155.0) | 7.00 × 0.04 × 7.00 | 2.5 m | 2.0 m | Recepción | colchoneta |  |
| 4 · Tarima | (-90.7, 0.02, 155.0) | 3.00 × 0.70 × 6.00 | 2.0 m | 0.0 m | Subida | tarima | Kong up |
| 5 · Medianera | (-96.7, 0.02, 153.4) | 0.60 × 4.00 × 12.00 | 0.0 m | 10.0 m | Wall Run + Wall Jump | suelo, a la izquierda de la pared | Seguir por la tarima |
| Escalinata 2 | (-112.7, 0.02, 155.0) | 4.00 × 1.20 × 3.00 | 10.0 m | 0.0 m | Subir corriendo | escalones |  |
| 6 · Plataforma 1,2 m | (-117.7, 0.02, 155.0) | 3.00 × 1.20 × 4.00 | 0.0 m | 2.0 m | Gainer | colchonetas | Backflip parado |
| Colchonetas | (-124.7, 0.02, 155.0) | 7.00 × 0.04 × 6.00 | 2.0 m | meta 1.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Puerto Abierto · Parkour + mortales · Difícil

Contenedor, precisión, doble atrás a la espuma y salto al mar desde el muelle.

Entorno: Puerto · Salida en (-61.0, -221.0) mirando a norte · Longitud 61 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Contenedor 2,6 m | (-61.0, 0.02, -233.5) | 4.00 × 2.60 × 5.00 | salida 10.0 m | 2.0 m | Wall Climb + Climb Up | arriba del muro (2.6 m) | Escalera lateral |
| 2 · Contenedor 2 | (-61.0, 0.02, -240.0) | 3.00 × 2.60 × 4.00 | 2.0 m | 0.0 m | Precision Jump (2.0 m) | plataforma 3.0 × 4.0 m | Bajar y trepar |
| Escalera | (-61.0, 2.62, -242.0) | 4.00 × 1.40 × 3.00 | 0.0 m | 0.0 m | Subir corriendo | escalones |  |
| 3 · Torre de la grúa 4 m | (-61.0, 0.02, -246.5) | 3.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Back | foso de espuma | Mortal simple |
| Foso de espuma | (-61.0, 0.02, -254.5) | 8.00 × 0.04 × 9.00 | 2.0 m | 1.0 m | Recepción libre | foso de espuma (recepción blanda) |  |
| Muelle | (-61.0, 0.02, -260.0) | 4.00 × 1.60 × 3.00 | 1.0 m | 0.0 m | Subir corriendo | escalones |  |
| 4 · Muelle | (-61.0, 0.02, -271.0) | 3.00 × 1.60 × 16.00 | 0.0 m | meta 1.5 m | Salto al mar | mar |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

## Circuito Libre · Parkour + mortales · Difícil

Todo junto: barra con lache, kong up, precisión, palm flip y doble mortal adelante.

Entorno: Zona deportiva · Salida en (-390.0, -142.0) mirando a norte · Longitud 81 m · Ancho 10 m

| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |
|---|---|---|---|---|---|---|---|
| 1 · Barra | (-390.0, 2.34, -154.0) | 3.00 × 0.06 × 0.06 | salida 12.0 m | 7.0 m | Bar Catch + balanceo + Lache | suelo, 2-6 m más allá | Por debajo |
| 2 · Bloque 1,3 m | (-390.0, 0.02, -163.1) | 3.00 × 1.30 × 4.00 | 7.0 m | 2.4 m | Kong Up | bloque | Trepar |
| 3 · Poste | (-390.0, 0.02, -168.5) | 1.60 × 1.30 × 2.00 | 2.4 m | 4.0 m | Precision Jump (2.4 m) | plataforma 1.6 × 2.0 m | Bajar |
| Colchonetas | (-390.0, 0.02, -176.5) | 7.00 × 0.04 × 6.00 | 4.0 m | 0.0 m | Recepción | colchoneta |  |
| 4 · Pared (palm flip) | (-390.0, 0.02, -180.0) | 1.60 × 3.00 × 1.00 | 0.0 m | 4.0 m | Palm Flip | colchonetas delante de la pared | Wall flip |
| Escalera | (-390.0, 0.02, -184.5) | 4.00 × 4.00 × 8.00 | 4.0 m | 0.0 m | Subir corriendo | escalones |  |
| 5 · Torre 4 m | (-390.0, 0.02, -194.0) | 3.00 × 4.00 × 3.00 | 0.0 m | 2.0 m | Double Front | colchonetas grandes | Front full |
| Colchonetas | (-390.0, 0.02, -204.5) | 7.00 × 0.04 × 14.00 | 2.0 m | meta 10.0 m | Recepción | colchoneta |  |

Colisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.
Espacio libre: carril de 10 m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.

