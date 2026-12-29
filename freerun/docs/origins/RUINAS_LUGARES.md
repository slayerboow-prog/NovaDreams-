# Ruinas Olvidadas · Ningún objeto «porque sí»

Norma permanente, pedida por el director del proyecto. Vale para todo lo que se construya en ORIGINS.

1. **Cada objeto importante vive en un lugar.** Palancas, losas, piedras que se empujan y puertas forman parte de una obra que explica para qué servían. Nunca van sueltos en el suelo.
2. **No se repite la disposición.** Dos lugares no comparten planta, ni objeto principal, ni forma de llegar a él.
3. **Se descubre antes de usarse.** Desde lejos se ve la obra, no el mando. El marcador lleva a la entrada, y al mando solo cuando ya estás dentro.
4. **Se ve qué ha cambiado.** Al accionarlo, algo recorre el escenario: agua, cadenas, una reja que sube.
5. **Escala: minúsculos.** Vale para todos los mapas de Origins. Los escenarios son muy grandes y cada mapa tiene al menos uno gigantesco. Se nota así: el fondo se ve lejos y con bruma, hay piezas que multiplican por diez o más la altura del atleta, siempre queda algo a su tamaño al lado para comparar (una puerta, un peldaño, una huella) y al entrar en un sitio grande se pasa antes por uno estrecho. Un sitio grande no puede quedar vacío: tiene rutas y cosas que mirar en toda su altura.

## Las Tres Aguas (el Foro)

Tres obras llevaban agua al Obelisco. Las tres están secas.

| Lugar | Qué era | Qué se hace | Cómo se llega | Qué cambia |
|---|---|---|---|---|
| **Galería de los Guardianes** | Tres estatuas guardaban el agua del sur. De dos quedan los pies, y una yace partida | Empujar la que sigue en pie (o el sillar del derrumbe) por los carriles hasta la losa | A pie, desde el Foro | Se abre la cámara, corre el agua del sur y sale la pasarela del este |
| **Clepsidra** | Reloj de agua en un ábside: siete marcas, siete segundos | Pisar la losa y correr a la cámara del este; dentro, tirar de una cadena con contrapeso | Contra el reloj | Las marcas se apagan una a una; luego corre el agua del centro |
| **Castillo de Agua** | El arca de la que nacía el canal, en un patio tapiado al otro lado del foso | Girar la rueda que alza la compuerta | La reja está echada: por la brecha de la fachada, los tambores de una columna, un contrafuerte y un salto al arca | Se abre la compuerta, el agua cruza el patio y cae al foso, y se levanta la reja |

![Las Tres Aguas, en el juego](img/tres_aguas.jpg)

Generador: `tools/muestra_ruinas/aguas.py`. Agua y marcas: `scripts/origins/ruinas_agua.gd`. Prueba: `tests/muestra_ruinas/mision.tscn`, partes `peso`, `sillar`, `reloj`, `orilla` y `lugares`.

## Lugares con memoria

Seis piezas que se investigan con AGARRAR y dos altares donde se entregan Precursores. Textos pendientes de aprobación.

| Lugar | Qué era | Dónde | Qué da su historia |
|---|---|---|---|
| **El primer paso** | Losa escrita con el disco de la cuenta | Campo de Pilares | Brasa del Origen |
| **El cuaderno de medidas** | Atril con un cuaderno abierto | Palacio Caído | Manos de Piedra |
| **Los que sostienen** | Pedestal con los pies de bronce de una estatua arrancada | Colosos | Bronce del Coloso |
| **La escuela del aire** | Templete redondo con dos alas de luz | Anfiteatro | Sandalias Aladas |
| **Lo que hace la Gema** | Losa escrita, junto a los Guardianes | Foro | Talón del Trueno |
| **La columna que falta** | Mesa con el plano del Templo y un hueco encendido | Puerta del Tajo | Peso de la Montaña |

Código: `scripts/origins/{artefactos,reliquias,radio}.gd`, `scripts/player/{poderes,adornos}.gd`, `scripts/ui/altar_ui.gd`. Prueba: `tests/artefactos/artefactos.tscn`, partes `sitios`, `historia` y `poderes`.

## Lugares siguientes

Al diseñar la Ciudad antigua, el Mercado, la Torre del Vigía y la Puerta del Norte se añade aquí su fila **antes** de construir, para comprobar que no repite ninguna anterior.
