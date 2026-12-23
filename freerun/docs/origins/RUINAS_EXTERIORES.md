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
