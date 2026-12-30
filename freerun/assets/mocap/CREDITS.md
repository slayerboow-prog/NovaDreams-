# Capturas de movimiento

`backflip.json`: CMU Graphics Lab Motion Capture Database (http://mocap.cs.cmu.edu), sujeto 88,
toma 01 (backflip). The data used in this project was obtained from mocap.cs.cmu.edu. The database
was created with funding from NSF EIA-0196217. Uso libre, también en productos comerciales.
Convertido al esqueleto del juego con `tools/mocap/cmu_to_clip.py`.

`locomotion.json`: ciclos de andar (`Walk_Loop`), correr (`Jog_Fwd_Loop`) y esprintar (`Sprint_Loop`) de la
Universal Animation Library de Quaternius (https://quaternius.com), licencia CC0 1.0 (dominio público), incluida
en `ual/UAL1_Standard.glb`. Generado con `tools/mocap/make_locomotion_ual.py` (el tronco se endereza a la
inclinación de un corredor real; la velocidad de cada ciclo sale de la versión con desplazamiento de la librería).
Los ciclos anteriores del CMU se pueden regenerar con `tools/mocap/make_locomotion.py`.

`ual/UAL1_Standard.glb`: Universal Animation Library (Standard) de Quaternius, CC0 1.0. Su esqueleto es también el
del protagonista (`assets/characters/hero.glb`, hecho con `tools/hero/`).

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

`cuerpo/caida_atras.json` (caída hacia atrás y levantarse, esqueleto completo): CMU Graphics Lab Motion Capture
Database, sujeto 141 toma 31 y sujeto 88 toma 04. The data used in this project was obtained from mocap.cs.cmu.edu.
The database was created with funding from NSF EIA-0196217. Uso libre, también en productos comerciales (no se pueden
revender las capturas sueltas). Copia en FBX: https://huggingface.co/datasets/gbionics/cmu-fbx (`animations/141_31.fbx`,
`animations/88_04.fbx`). Se genera con `tools/mocap/leefbx.py` (Blender) y `tools/mocap/caida_atras.py`.

`cuerpo/caida_lado_*.json` y `cuerpo/caida_rueda_*.json` (caídas a los lados y levantarse): misma base de datos,
condiciones y agradecimiento; sujeto 141 toma 33 y sujeto 128 toma 11. Se generan con `tools/mocap/caida_rueda.py`.

`cuerpo/rondada_*.json` (rondada): misma base de datos, condiciones y agradecimiento; sujeto 88 toma 05. Se genera con
`tools/mocap/rondada.py`.

`cuerpo/arranca_*.json` (arrancar a correr; sujeto 143 toma 03), `cuerpo/salto_parado.json` (salto desde parado y su
recepción; sujeto 13 toma 19) y `cuerpo/subir_*.json` (tronco y brazos al subir un muro bajo; sujeto 127 toma 33): misma
base de datos, condiciones y agradecimiento. Se generan con `tools/mocap/arranque.py`, `salto_parado.py` y `subir.py`.

`cuerpo/esprint.json` (zancada de carrera en bucle, esqueleto completo): CMU Graphics Lab Motion Capture Database, sujeto 127, toma 06;
mismas condiciones y agradecimiento. Se genera con `tools/mocap/carrera.py`.

## Biblioteca de actuación (`cuerpo/act/`, 295 clips; catálogo en `cuerpo/act/catalogo.json` y `docs/ACTUACION_CATALOGO.md`)

**55 capturas del CMU** (conversaciones de dos actores, gestos, reacciones, tropiezos, levantarse, coger cosas…): CMU
Graphics Lab Motion Capture Database (http://mocap.cs.cmu.edu). The data used in this project was obtained from
mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. Uso libre, también dentro de productos
comerciales; no se pueden revender las capturas, ni convertidas (por eso no se venden como paquete ni contenido aparte).
Cada clip dice su sujeto y toma en su campo `fuente`. Copia en FBX: https://huggingface.co/datasets/gbionics/cmu-fbx.
Se generan con `tools/mocap/leefbx.py` (Blender) y `tools/mocap/actuacion_lote.py`.

**240 animaciones de Mesh2Motion** (https://github.com/Mesh2Motion/mesh2motion-app, carpeta
`static/assets/human/animations`): dominio público, **CC0 1.0** («All 3d models, blend files, rigs, animations — CC0 1.0
Universal», archivo `LICENSE-CC0.MD` del repositorio). Parte de ellas son a su vez la Universal Animation Library de
Quaternius (CC0). No exige atribución; se agradece igualmente. Los `.glb` vienen con compresión meshopt: se quita con
`@gltf-transform` + `meshoptimizer` y se generan con `tools/mocap/actuacion_glb.py` (que usa `glb_a_toma.py` y
`cuerpo_entero.py`). De las 250 del repositorio se dejaron fuera la pose de reposo y las nueve que existen también con
desplazamiento (se conserva esa versión).
