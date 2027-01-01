# Control de calidad de los mapas

Ningún mapa se da por terminado ni se propone publicar si no pasa **las dos puertas**. Quien construye el mapa no puede aprobarlo.

## Puerta 1: control automático — `tools/barcelona/calidad.py`
`GODOT=ruta python3 tools/barcelona/calidad.py zona [zona...]` · sale con error si algo suspende. Una prueba que no corre, se corta o no da cifra **suspende**.

| Requisito | Mínimo |
|---|---|
| Alcantarillas: agujeros y caídas fuera del mapa | 0 |
| Atleta suelto al azar: salirse del mapa | 0 |
| Atleta suelto al azar: quedarse atascado | 0 |
| Bordillos en los que se atasca | 0 |
| Tumbado en el aire sobre una valla | 0 |
| Azoteas y tejados que se pueden pisar | todos los probados |
| Fachadas por las que se llega arriba desde la calle | 90 % |
| Botines y ambiente (gente, sonido) | todo |
| Móvil: órdenes de dibujo por imagen (95 % de las vistas) | 320 como mucho |
| Móvil: triángulos por imagen (95 % de las vistas) | 700.000 como mucho |
| Móvil: texturas y mallas en memoria, sin soltar bloques | 500 y 130 MB como mucho |
| Móvil: la memoria crece en la segunda vuelta | no |
| Objetos dentro de la calzada | 0 |
| Coches fuera de la calzada (en la arena, en la acera) | 0 |
| Bancos y semáforos | ni uno más que en los datos reales |
| Capturas del juego para el revisor | 4 o más, recientes |

Los topes de móvil salen de lo que gastan los barrios ya publicados una vez aligerados (`trocea.gd`); **no son una medida de fluidez**: los FPS solo los da un teléfono de verdad y se miden aparte.

Los mínimos no se bajan para que un mapa pase. Si uno está mal puesto, se le dice al usuario y decide él.

## Puerta 2: revisor independiente
Un agente que no ha construido el mapa recibe este documento, el informe de la puerta 1, las capturas y la foto aérea. No recibe la opinión de quien lo hizo. Contesta **APROBADO** o **RECHAZADO** con la lista de fallos, y rechaza si encuentra uno solo de estos:
1. Muros, vallas u objetos donde pasan los coches, o cosas flotando, hundidas, repetidas sin sentido o atravesadas.
2. Calles, plazas, parques, río o costa que no se corresponden con la foto aérea.
3. Solares vacíos donde en la realidad hay edificios, o al revés.
4. Toboganes a la vista por el cielo de la ciudad.
5. Aspecto pobre: texturas estiradas o borrosas, zonas negras o quemadas, tejados o calles sin material.
6. Algo inventado que se presenta como real, o una cifra sin prueba que la respalde.
7. Material privado del usuario (fotos, vídeos, voz, personaje) en el repositorio.

### Listón: un videojuego con un millón de jugadores
Lo pidió el usuario. No basta con que no haya fallos: el revisor compara cada captura con lo que se espera de un juego comercial de mundo abierto y **rechaza** si alguna no se podría enseñar en la página de la tienda. Puntúa de 0 a 10 y hace falta un **8 o más en cada apartado**, no de media:
1. **Parecido:** quien ha vivido allí reconoce el sitio sin leer el nombre (suelo, vegetación, tipo de casas, mobiliario).
2. **Materiales y luz:** nada plano, negro, quemado ni repetido a la vista; las sombras tienen detalle.
3. **Acabado:** ninguna pieza cortada, flotando, sin grosor o atravesada; las uniones entre suelos están resueltas.
4. **Vida:** gente, tráfico y objetos creíbles, en su sitio y en cantidad real.
5. **Lejanía:** el fondo y los edificios lejanos no parecen cajas.
6. **Recorrido:** se ve por dónde trepar, saltar y seguir la línea.

El revisor justifica cada nota con lo que ve y dice qué falta para llegar al 8. La fluidez en un móvil real se mide aparte y también cuenta: sin medirla, el mapa no se da por terminado.

## Después
Lo rechazado se arregla y vuelve a pasar **las dos** puertas enteras. Publicar sigue necesitando el permiso expreso del usuario: aprobar no es publicar. Lo que no se puede medir aquí (fluidez en un iPhone real) se dice siempre.
