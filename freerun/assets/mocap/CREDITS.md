# Capturas de movimiento

`backflip.json`: CMU Graphics Lab Motion Capture Database (http://mocap.cs.cmu.edu), sujeto 88,
toma 01 (backflip). The data used in this project was obtained from mocap.cs.cmu.edu. The database
was created with funding from NSF EIA-0196217. Uso libre, también en productos comerciales.
Convertido al esqueleto del juego con `tools/mocap/cmu_to_clip.py`.

`locomotion.json`: ciclos de andar (sujeto 35, toma 01) y correr (sujeto 9, toma 01) del CMU Graphics
Lab Motion Capture Database (http://mocap.cs.cmu.edu). The data used in this project was obtained from
mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. Uso libre, también en
productos comerciales. Generado con `tools/mocap/make_locomotion.py`. El ciclo `sprint` es la animación
"Sprint" de Mixamo (Adobe, https://www.mixamo.com), descargada por el autor del juego, volcada con
`tools/mocap/mixamo_dump_blender.py` y añadida con `tools/mocap/make_sprint.py` (pelvis del ciclo de correr).

`run_jump.json`: carrera, salto por encima de un obstáculo y recepción (sujeto 127, toma 25) del CMU
Graphics Lab Motion Capture Database (http://mocap.cs.cmu.edu). The data used in this project was
obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. Uso libre,
también en productos comerciales. Generado con `tools/mocap/make_jumps.py`.

`ual_climb.json` (subida a un borde): animación `ClimbUp_1m_RM` de la Universal Animation Library 2,
de Quaternius
(https://quaternius.com), licencia CC0 1.0 (dominio público). Convertida al esqueleto del juego con
`tools/mocap/gltf_to_clip.py`. En el juego se mezcla con la pose propia siguiendo la fase de la subida.

`ual_slide.json` (slide por debajo de vigas bajas): animaciones `Slide_Start`, `Slide_Loop` y `Slide_Exit` de la
Universal Animation Library 2, de Quaternius (https://quaternius.com), licencia CC0 1.0 (dominio público).
Convertidas con `tools/mocap/gltf_to_clip.py` y unidas con `tools/mocap/make_slide.py`.

`mixamo_*.json`: animaciones de Mixamo (Adobe, https://www.mixamo.com), descargadas por el autor del
juego con su cuenta y convertidas al esqueleto del atleta con `tools/mocap/mixamo_dump.gd` y
`tools/mocap/mixamo_to_clip.py` (solo rotaciones de las articulaciones; los archivos FBX originales
no se incluyen en el proyecto). Uso en el juego según las condiciones de Mixamo.
`mixamo_speed_vault.json` (de "Jumping_2") es el pasavallas y `mixamo_butterfly.json` (de "Jumping_3") el giro
horizontal de la patada 360 en estilo capturado.

`cmu_back_tuck.json` (backflip agrupado, variación del backflip real; sujeto 88, toma 05) y `cmu_webster.json`
(«KickFlip»: mortal adelante con patada, usado en el webster; sujeto 85, toma 06): CMU Graphics Lab Motion
Capture Database (http://mocap.cs.cmu.edu). The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217. Uso libre, también en productos comerciales.
Generados con `tools/mocap/make_jumps.py`.

`cmu_cartwheel.json` (rueda lateral; sujeto 90, toma 02): CMU Graphics Lab Motion Capture Database
(http://mocap.cs.cmu.edu). The data used in this project was obtained from mocap.cs.cmu.edu. The database was
created with funding from NSF EIA-0196217. Uso libre, también en productos comerciales. Generado con
`tools/mocap/make_cartwheel.py` (cada fotograma lleva el ángulo real del cuerpo en la rueda).
