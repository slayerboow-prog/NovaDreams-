# Ruinas Exteriores (bloque 1, segunda entrega)

Explanada al oeste del Foro, 4 m por encima del puente. Se genera con `tools/muestra_ruinas/exteriores.py` (los Colosos, con `coloso.py`) y se juega con `scripts/origins/ruinas_exteriores.gd`.

| Lugar | Qué se hace | Premio (una vez) |
|---|---|---|
| Puerta del Origen | Nueva llegada a la región | – |
| Campamento | Bruno da pistas de la zona | – |
| Campo de Pilares (49) | 11 pilares sin tocar el suelo | Eco de luz: 50 monedas, 80 XP |
| Acueducto y Viga (50) | Del último pilar al canal y, por la viga, al Palacio | – |
| Palacio Caído (37) | Laberinto a pie; la solución está en lo alto de los muros | Fragmento de mapa 1: 100 monedas, 150 XP |
| Escenario de los Mortales (58) | 45 s de acrobacias; repetir puntúa menos | Bronce 250, plata 450, oro 700 puntos |
| 16 obeliscos | Contra el reloj, en la plaza | 75 monedas, 100 XP y récord |
| Colosos y Puerta del Norte | La puerta está atrancada por dentro | – |

La ruta pilares → viga → muros → fragmento no se señala en el mapa.

**Falta del bloque 1:** Ciudad antigua, Mercado, Torre del Vigía con el Disco A y abrir la Puerta del Norte desde la Plaza del Templo.

**Sin medir:** la fluidez en iPhone. La geometría de la región pasa de 24 a 43 MB, y la descarga en web crece en consecuencia.

**Pruebas:** `tests/muestra_ruinas/mision.tscn -- --parte=` llegada, pilares, viga, palacio, laberinto, obeliscos, escenario, puente, peso, reloj, orilla, foso, sillar.

## Corrección: atascos en el puente y objetos que se atravesaban
- **Clavado en llano:** al tocar a la vez el suelo y un cascote, el margen de contacto anulaba el movimiento. `_mover_sin_clavarse` y `_mover_en_aire` repiten el paso con un margen fino.
- **Deslizamiento sin salida:** si queda tumbado bajo una piedra, retrocede por donde entró.
- **Cascotes:** macizos para el personaje en cuanto bajan de 2,5 m/s; si lo cubren, sale hacia arriba. Una piedra que cae a su lado a la misma velocidad ya no lo tira.
- **Subida:** sillares a los dos lados de ambos extremos del puente (los del Foro, marcados con la guía).
- **Colisiones:** fustes redondos, columnas caídas en cualquier ángulo, gradas del Obelisco, colosos, contrafuertes y bordes del foso, muros de contención, árboles y rocas.
- **Móvil:** sombra única, sin resplandor, piezas agrupadas en celdas de 22 m y mallas lejanas más ligeras.
- **Pruebas:** `mision.tscn -- --parte=caida` y `solidez.tscn` (compara lo que se ve con lo que se toca).
- **Sin resolver:** remates altos de muros rotos y cornisas a 7-10 m sin colisión propia; al caer con el puente, un trozo puede tapar la cámara un instante.

## Corrección 2: tropiezos, SALTO que solo giraba y cámara a oscuras entre los escombros
- **Golpes:** los trozos del puente apartan y quitan algo de vida, pero ya no tiran al suelo (`empuja`). Las columnas sí derriban.
- **Losas inclinadas:** entre piedras sueltas se pisa hasta 62° (48° en el resto del juego) y los cantos de hasta 0,5 m se suben corriendo (`_sube_canto`).
- **Encajado en el aire:** si está apoyado y no se mueve, SALTO vuelve a ser un salto y el cuerpo sale (`_apoyo_en_aire`).
- **Enterrado:** si una piedra lo cubre, pasa al hueco libre más cercano a cielo abierto (`_al_hueco`); también si queda encerrado debajo.
- **Cámara:** los cascotes y el tablero que queda encima no la empujan; lo que tape al atleta deja de dibujarse mientras tape (sigue siendo sólido y dando sombra). Con techo bajo, la cámara baja en vez de pegarse a la cabeza.
- **Pruebas:** `mision.tscn -- --parte=escombros [--rapido --tramo=k/n]`, `dentro [--desde=0|1|2]`, `losa` y `caida`.
- **Límites conocidos:** de espaldas a un pilar fijo la cámara puede quedar cerca hasta 1,1 s. Sin comprobar en un iPhone real.
