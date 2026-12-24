# TEMPLO DE LOS SIETE SELLOS

**Diseño ampliado** · Ruinas Olvidadas · PROJECT FREERUN

> **Esto es un plano, no un juego.** No hay nada de este documento construido. Los dibujos enseñan dónde va cada cosa; el acabado es el de la muestra de la plaza, que sigue pendiente de tu visto bueno.

Las siete salas y los cuatro mandos se quedan como estaban. Lo que cambia es la escala: cada sala pasa a tener cuatro alturas, tres rutas y entre 21 y 22 actividades, y los mandos dejan de servir una sola vez.

| Contenido | Pediste | Hay |
|---|---|---|
| Desafío principal | 30–35 | 33 |
| Microdesafíos | 50–60 | 56 |
| Puzle o mecanismo | 20–25 | 23 |
| Habitación secreta | 15–20 | 18 |
| Cofres | 25–30 | 28 |
| Coleccionables | 40–50 | 45 |
| Gran prueba | 4–6 | 5 |
| **Total** |  | **208** |

## 1. Respuesta a tus correcciones

### La octava ruta muda

Tenías razón: el plan no lo explicaba. Queda así.

- **Siete Marcas, siete Trazadores.** Cada una de las siete primeras rutas guarda la Marca de uno de ellos. Cinco abren el Santuario.
- **La octava ruta no da Marca, y es a propósito.** «Los que miran hacia abajo» lleva a un mural con las siete Marcas y un hueco sin firma. Las que ya tienes se encienden; las que te faltan quedan apagadas.
- **Con las siete encendidas, el hueco es para ti.** Pones tu propia Marca, con la forma que elijas, y ese dibujo pasa a ser tu firma en todo el juego.
- **En la progresión:** no cierra nunca el paso. Se puede encontrar antes o después del Santuario. Su premio en la historia es saber que hay otras seis regiones y que tú eres quien las une.

### Mecánicas nuevas, primero con el personaje real

Ninguna entra en el mapa sin pasar antes por una prueba aislada. La sección 9 dice qué tiene que demostrar cada una. Si una falla, se rediseñan los elementos que la usan antes de construirlos.

### Medidas

He comprobado por cálculo las distancias, alturas y saltos de 27 rutas (279 pasos). Falta lo importante: hacerlos en Godot con el personaje. Cada sala se recorre entera antes de darle el acabado, y las medidas que no salgan se corrigen en este mismo plano.

### Ciudad antigua: 64 casas que no se repitan

Reglas para el bloque 1. Un programa las comprobará antes de enseñarte nada:

- **Ocho familias** de edificio: casa de patio, casa-torre, taller con soportal, posada con galería, granero, casa en esquina, casa sobre arco y ruina abierta.
- **Doce edificios únicos**, uno cada pocas calles: baños, horno, casa del relojero, capilla, escuela de escribas, palomar mayor, tintorería, teatro pequeño, casa del puente, cárcel, casa inclinada y mercado cubierto.
- **Nunca dos iguales a la vista.** Entre casas a menos de 40 m cambian al menos cuatro cosas de seis: planta, altura, tejado, huecos, color y desgaste.
- **Seis plazas y nueve callejones con nombre**, cada uno con algo propio que hacer.
- **Tejados con personalidad:** a dos aguas, cuatro aguas, azotea con pretil, cúpula baja, terraza con parra y tejado hundido. Cada tipo se corre de una manera distinta.

### Acantilados y cascadas: más variedad vertical

| Dónde | Qué se añade | Alturas |
|---|---|---|
| Barranco | Dos paredes enfrentadas a 3 m: subida en tic-tac con tres salidas a distinta altura | 0 a +14 |
| Cornisa del Viento | Tres cornisas paralelas; se cambia de una a otra dejándose caer o corriendo por la pared | +9 a +24 |
| Cumbre | Aguja de roca suelta que se rodea en espiral y se deja con un salto a la Atalaya | +18 a +31 |
| Primera cascada | Repisas detrás del agua: subir oculto por la cortina | −18 a −6 |
| Segunda cascada | Troncos encajados en la garganta: barras y precisión sobre el vacío | −14 a −2 |
| Lago | Descenso por cinco pozas, con zambullidas de 3 a 9 m | −6 a −25 |

Entran en los bloques 1 y 2 con la misma condición: primero medidas con el personaje, luego acabado.

## 2. Distribución de las siete salas

El exterior no cambia: 74 × 74 m de base, de −32 a +53. Lo que hago es usar todo su volumen. Las salas se apilan dos a dos alrededor del Pozo, que es por donde se pasa de unas a otras.

![Sección del Templo](img/templo/seccion.jpg)

![Plantas del Templo](img/templo/reparto.jpg)

| Sector | Tamaño y alturas | Idea | Actividades |
|---|---|---|---|
| **Sala del Salto** | 22 × 34 m, de −7 a 11 | Aprender a mirar antes de saltar | 21 |
| **Sala de la Balanza** | 22 × 34 m, de −7 a 11 | Tu cuerpo también pesa | 21 |
| **La Garganta** | 16 × 54 m, de −30 a −9 | La pared es el suelo | 21 |
| **Nave de los Péndulos** | 22 × 54 m, de −30 a −9 | El tiempo se puede montar | 21 |
| **Sala del Vuelo** | 11 × 38 m, de 13 a 33 | Soltarse | 21 |
| **Torre de la Altura** | 11 × 38 m, de 13 a 33 | La luz dibuja el camino | 22 |
| **Galería del Trazo** | 50 × 11 m, de 13 a 33 | Todo, sin pararse | 21 |
| **El Pozo y el Vestíbulo** | 26 × 26 m, de −17 a 34 · 26 × 22 m, de 0 a 11 | El corazón de la máquina | 23 |
| **Cimientos y Taller** | 26 × 22 m, de −30 a −8 · 26 × 22 m, de −30 a −8 | Quien movía todo esto | 20 |
| **Cubiertas y Linterna** | 76 × 76 m, de 12 a 20 · 62 × 62 m, de 18 a 30 | La cima que se ve desde la llegada | 17 |

> **A revisar antes de construir cada sala:** quien juega pide que nos sintamos minúsculos. Dentro del Templo el espacio real no lo limita el edificio de fuera (cada sala se carga aparte), así que las medidas de esta tabla pasan a ser mínimos. La Sala del Salto ya construida tiene las suyas.

Las medidas de las cubiertas incluyen las terrazas exteriores y las cuatro torres de las esquinas.

## 3. La aventura en cinco actos

| Acto | Qué pasa | Qué cambia para el jugador |
|---|---|---|
| **1 · Despertar** | Vestíbulo, Salto y Balanza. Termina con La Arena se Vacía | Aprendes que el edificio nota tu peso. El suelo del Pozo baja 17 m y aparece la mitad enterrada |
| **2 · Contrapesos** | Garganta y Péndulos, en el orden que quieras. Termina subiendo el Eje en marcha | Descubres que las salas dependen de mandos que están fuera de ellas |
| **3 · Luz** | Vuelo y Altura. Termina con Amanece | La luz llena el Pozo y ves de golpe todo lo que no habías podido alcanzar |
| **4 · Las cuatro cuñas** | El Arquitecto frenó la máquina con cuatro cuñas, una en cada sala baja | Vuelves a las cuatro primeras salas, que ya no son las mismas: cada cuña pide **dos mandos a la vez**. Hasta quitar las cuatro no hay Trazo |
| **5 · El Trazo** | Trazo, Corazón y Derrumbe | Todo lo aprendido, seguido, y la salida por el Canal |

El acto 4 es el cambio grande. Obliga a entender la máquina entera en vez de usar cada mando como una llave.

### Dificultad del camino obligatorio

![Curva de dificultad](img/templo/curva.jpg)

Lo obligatorio nunca pasa de 3 sobre 5, salvo las tres últimas grandes pruebas, que llegan a 4. Ningún paso obligatorio exige acrobacias: son caminos más cortos, medallas y cofres de maestría.

| Dificultad | Actividades | Para quién |
|---|---|---|
| 1 | 16 | Cualquiera |
| 2 | 47 | Primera hora de juego |
| 3 | 86 | Quien ya encadena movimientos |
| 4 | 46 | Quien repite hasta que sale |
| 5 | 13 | Maestría |

## 4. Los cuatro mandos

Cada mando toca al menos 6 sectores. La tabla dice qué cambia en cada uno.

#### Agua: una sola corriente, va a un sitio cada vez

| Sector | Agua en la Balanza | Agua en el Reloj | Agua en la Torre |
|---|---|---|---|
| Sala del Salto | Suben las tres columnas pesadas: camino a la galería | — | El aljibe se vacía: aparece el fondo |
| Sala de la Balanza | Platillo cargado: se puede equilibrar | El platillo se vacía y sube: ascensor | — |
| Nave de los Péndulos | — | Los péndulos se mueven | — |
| Sala del Vuelo | — | — | Cortinas de agua: la corriente de aire sube |
| Torre de la Altura | — | — | Ascensor en marcha |
| Galería del Trazo | Camino corto y duro | Camino con péndulos | Camino por las cascadas |
| El Pozo y el Vestíbulo | La palanca del Eje obedece | El trinquete de los anillos obedece | — |
| Cimientos y Taller | La noria se para: se trepa por ella | Giran los engranajes | — |
| Cubiertas y Linterna | — | — | Las gárgolas echan agua: se abre el canalón |

#### Eje: tres alturas

| Sector | Eje a −17 | Eje a 0 | Eje a +12 |
|---|---|---|---|
| Sala del Salto | — | — | El arco del fondo queda al alcance |
| Sala de la Balanza | — | — | El brazo se inclina: rampa a la galería alta |
| La Garganta | Paneles bajos | Paneles altos | — |
| Nave de los Péndulos | — | Las cadenas quedan tensas: se puede ir de viga en viga | — |
| Sala del Vuelo | Barras altas | Barras altas | Barras bajas: camino pegado al suelo |
| El Pozo y el Vestíbulo | Puente en el fondo | Puente en el primer anillo | Puente en el segundo anillo |
| Cimientos y Taller | — | El Taller se abre | Queda libre el hueco bajo el Eje |
| Cubiertas y Linterna | La cúpula queda cerrada | — | El Eje levanta la cúpula: se entra por debajo |

#### Anillos: dos posiciones

| Sector | Anillo hacia Altura | Anillo hacia Vuelo |
|---|---|---|
| Sala del Salto | — | La galería alta da al Pozo |
| Sala de la Balanza | La galería alta da al Pozo | — |
| Nave de los Péndulos | — | El contrapeso del anillo baja: queda una viga nueva |
| Sala del Vuelo | — | Puente a la Sala del Vuelo |
| Torre de la Altura | Puente a la Torre | — |
| Cubiertas y Linterna | Escalera del este | Escalera del oeste |

#### Luz: tres destinos

| Sector | Luz en la Garganta | Luz en Vuelo | Luz en el Trazo |
|---|---|---|---|
| Sala del Salto | — | Por el óculo cae un rayo sobre el suelo de arena | — |
| La Garganta | Pasarela de piedra bajo el rayo | — | — |
| Sala del Vuelo | — | La barra que faltaba | — |
| Torre de la Altura | — | — | La torre queda a oscuras: se ven las marcas pintadas |
| Galería del Trazo | — | — | Se enciende el camino |
| Cimientos y Taller | Un reflejo enciende los relieves del aljibe | — | — |
| Cubiertas y Linterna | — | — | La Linterna brilla y enseña su puerta |

### Lo que solo se consigue combinando mandos

![Combinaciones de mandos](img/templo/mandos.jpg)

14 actividades piden dos mandos o más, 4 piden tres y una pide los cuatro. Seis cofres solo salen así.

**La Cámara del Origen.** Los mandos tienen 54 posiciones posibles y solo una la abre. No hay que probarlas: cada mando tiene su símbolo escondido en una sala (1, 3, 5 y 6) y «Los Cuatro Punteros» enseña cómo leerlos. Dentro está quién fue el Arquitecto y por qué frenó su propia máquina.

**Un cambio respecto al diseño anterior:** los espejos se podían girar solo en lo alto de la Torre. Con tantas combinaciones sería un paseo continuo, así que tras el sello 6 hay un mando de luz en cada planta del Pozo, como los otros tres.

### Comprobado con un programa

| Pregunta | Resultado |
|---|---|
| ¿Puede el jugador quedarse atascado? | No. 19.590 estados posibles y desde todos se puede terminar |
| ¿Sobra algún mando? | No. Quitando cualquiera de los cuatro, no se acaba |
| ¿Se alcanzan las 54 posiciones? | Sí, todas |
| ¿Hay alguna actividad imposible? | No. Las 208 tienen al menos un estado en el que se llega a su sitio |
| ¿Cuántas decisiones tiene el camino más corto? | 51; antes eran 31 |

## 5. Las salas, una a una

Cada lámina enseña los cuatro niveles y el alzado. Los cuadros blancos son los apoyos de cada ruta y las franjas marrones, los muros por los que se corre. El número de cada marca es el del catálogo que va debajo.

### Sala 1 · Sala del Salto

> **Construida y conectada al mapa.** Se entra por el **Tajo de los Canteros**, una fachada tallada en la roca al norte del Foro, en el eje del Obelisco. No está publicada ni medida en un iPhone.
>
> | Estado | Elementos |
> |---|---|
> | Hecho y recorrido por el personaje en las pruebas | D01 Parejas · D02 Escalera que Olvida · Sello 1 · X01 Cripta (reliquia 13 y voz 1) · X02 Palomar (moneda 2) · M02 Columna Sola (moneda 1) · M04 Friso · paso de vuelta a la entrada · partida guardada |
> | Hecho de otra forma | D03: el sello se abre con tres firmas repartidas por un laberinto con lanzas, hoja, rendijas de 50 cm y una esfera que persigue |
> | Añadido | Las Espigas (cinco apoyos, un pie en cada uno) · La Losa del Cork · cuatro cofres con otro reparto que el de las tablas |
> | Pendiente aquí | D04 Veintiséis de Veintiséis y su cofre de maestría · microdesafíos M01, M03, M05 y M06 |
> | Pendiente de otras salas | Z01 Dibujo del Rayo (sello 5) · Z02 Cuña (sello 6) · galería hacia el Pozo · arco a la Chimenea |
>
> La cripta y el fondo se alcanzan sin el nivel de agua Torre, que todavía no existe.

*Aprender a mirar antes de saltar.* Veintiséis columnas de arenisca gastadas por los pies, sobre un aljibe de arena. Luz a rayas desde los óculos.

![Sala del Salto](img/templo/s1.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | Las Parejas |
| Dos rutas alternativas | El Fondo del Aljibe y La Viga de los Canteros |
| Prueba de precisión | M02 · La Columna Sola. Precisión de 3 m a un capitel de 40 cm |
| Mecanismo secundario | Z01 · El Dibujo del Rayo. La arena está más clara donde da el sol |
| Zona elevada | M04 · El Friso. Avanzar colgado por 9 m de friso con dos huecos |
| Cofre escondido | K02 · Cofre de la base 27. La base que no tiene columna |
| Reliquia | R01 · Reliquia 13 · La mano del cantero. La pared tiene una huella que no es tuya |
| Secreto que se ve en la arquitectura | X01 · La Cripta del Cantero. Se cuentan 26 columnas arriba y 27 bases en el fondo |
| Conexión que cambia | Con el anillo hacia Vuelo, su galería alta sale directa al Pozo. Con el Eje a +12 se alcanza el arco que lleva a la Chimenea |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D01 ● | **Las Parejas.** Doce columnas unidas de dos en dos: al pisar una, su pareja sube. Se cruza leyendo qué columna te hará falta después | — | 1 | 1,4 | Llegar a la galería baja | Cada pareja lleva el mismo dibujo en el capitel |
| D02 ● | **La Escalera que Olvida.** Siete columnas que bajan 40 cm cada vez que las pisas. Repetir camino te deja sin él | — | 2 | 1,6 | Abre la rueda del aljibe | El borde de cada columna está gastado según lo que baja |
| D03 ● | **El Dibujo del Cantero.** Tres líneas pintadas sobre las mismas columnas. Hay que recorrer la que no se cruza a sí misma | — | 2 | 2,1 | Sello 1 · Salto | El cantero firmó solo una de las tres |
| D04 | **Veintiséis de Veintiséis.** Pisar todas las columnas de la sala una sola vez y salir por donde entraste | — | 4 | 6,8 | Cofre de maestría del Salto | Una columna del friso está tallada con las 26 marcas |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z01 | **El Dibujo del Rayo.** Un rayo cae sobre la arena. Rastrillarla con los pies siguiendo su borde descubre una trampilla | Luz Vuelo + tras el sello 5 | 3 | 3,0 | Abre la cripta del cantero | La arena está más clara donde da el sol |
| Z02 ● | **La Cuña del Salto.** Freno del Arquitecto. Vaciar el aljibe deja ver la cuña, pero el arco solo se alcanza con el Eje arriba | Agua Torre + Eje +12 + tras el sello 6 | 3 | 3,5 | Cuña 1 de 4 | Un eje de bronce cruza la sala y no gira |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X01 | **La Cripta del Cantero.** Tumba con el primer plano del Templo, dibujado por quien talló las columnas | Agua Torre | 2 | 2,0 | Voz 1 y el primer secreto de la obra | Se cuentan 26 columnas arriba y 27 bases en el fondo |
| X02 | **El Palomar del Sello.** Cuarto tras la cornisa donde guardaban los sellos de barro | — | 3 | 2,1 | Moneda y vista de toda la sala | Plumas en una cornisa sin ventana |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K01 | **Cofre de la galería.** Abrir el primer cofre del Templo, a la vista desde la puerta | — | 1 | 0,6 | 60 monedas y un tinte arena | Brilla desde la entrada |
| K02 | **Cofre de la base 27.** Llegar al fondo del aljibe y contar las bases | Agua Torre | 3 | 1,8 | Fragmento de estela dorada | La base que no tiene columna |
| K03 | **Cofre de maestría del Salto.** Superar Veintiséis de Veintiséis | — | 4 | 0,5 | Zapatillas del Cantero | Se ve tras una reja |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M01 | **Dos y Dos.** Precisión de ida y vuelta entre dos columnas iguales | — | 1 | Calienta para Las Parejas |
| M02 | **La Columna Sola.** Precisión de 3 m a un capitel de 40 cm | — | 3 | Pasa por encima de la moneda 1 |
| M03 | **Kong sobre la Tapa.** Kong largo por encima de un sarcófago de 1,2 m y caída a un capitel | — | 2 | Lleva al Fondo del Aljibe |
| M04 | **El Friso.** Avanzar colgado por 9 m de friso con dos huecos | — | 2 | Lleva a la cornisa del rincón noroeste |
| M05 | **La Vuelta del Cantero.** Wallrun, tic-tac y agarre en una esquina | — | 3 | Atajo a la galería alta |
| M06 | **Caer Bien.** Caída de 6 m rodando entre dos columnas | — | 2 | Vuelta rápida al suelo de la sala |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R01 | **Reliquia 13 · La mano del cantero.** Molde de una mano, en el hueco más alto de la pared oeste | — | 3 | Mural 5 |
| R02 | **Voz 1 · Quien talló.** En la cripta del cantero | Agua Torre | 2 | Historia del Templo |
| R03 | **Moneda 1 · El salto.** En el aire, junto a La Columna Sola | — | 3 | Colección de monedas |
| R04 | **Moneda 2 · El barro.** En el Palomar del Sello | — | 3 | Colección de monedas |

### Sala 2 · Sala de la Balanza

*Tu cuerpo también pesa.* Una balanza de bronce de 16 m que ocupa la sala entera, con cadenas como troncos y platillos donde cabe una casa.

![Sala de la Balanza](img/templo/s2.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | El Brazo |
| Dos rutas alternativas | Los Sacos y Por Debajo de las Cadenas |
| Prueba de precisión | M08 · Sobre el Fiel. Tres precisiones por los clavos de bronce de 50 cm del eje de la balanza |
| Mecanismo secundario | Z03 · Los Pesos del Mercado. Cada pesa lleva grabado el pan que valía |
| Zona elevada | M09 · La Cadena Tensa. Cruzar 7 m colgado bajo la cadena mayor |
| Cofre escondido | K05 · Cofre del palco. Un agujero para mirar |
| Reliquia | R05 · Reliquia 9 · El platillo de oro. Se ve, pero queda alta |
| Secreto que se ve en la arquitectura | X03 · El Cuarto del Contable. Hay tres poleas en el techo y solo dos cuerdas |
| Conexión que cambia | Con el anillo hacia Altura, su galería alta sale al Pozo. Con el Reloj en marcha, el platillo hace de ascensor hacia la Cadena Mayor |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D05 ● | **El Fiel.** Cargar el platillo con agua y repartir arena y tu propio peso hasta que el brazo de 16 m quede a nivel | Agua Balanza | 2 | 2,9 | El brazo se convierte en puente | El suelo tiene grabada la sombra del brazo nivelado |
| D06 ● | **Correr contra el Brazo.** El brazo cede hacia donde estás: hay que cruzarlo antes de que toque fondo, con dos muretes por medio | Agua Balanza | 2 | 1,2 | Llegar al platillo del este | El polvo resbala hacia el lado que baja |
| D07 ● | **Los Tres Cestos.** Tres cestos cuelgan de una misma cuerda. Lo que sube uno lo bajan los otros dos: hay que elegir en cuál saltar | — | 3 | 3,4 | Sello 2 · Peso y la palanca del Eje | Las poleas tienen uno, dos y tres surcos |
| D08 | **Sin Romper el Equilibrio.** Cruzar la sala por arriba sin que el brazo se incline más de cuatro grados | Agua Balanza | 4 | 4,2 | Cofre de maestría de la Balanza | Una campanilla suena cuando te pasas |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z03 | **Los Pesos del Mercado.** Cinco pesas de forma distinta. Colocar tres para que un cofre suba exactamente un metro | — | 2 | 2,8 | Levanta el cofre del foso | Cada pesa lleva grabado el pan que valía |
| Z04 ● | **La Cuña de la Balanza.** Freno del Arquitecto. Con el Eje arriba el brazo es rampa; con el anillo hacia Vuelo su cadena se afloja | Eje +12 + Anillo Vuelo + tras el sello 6 | 3 | 3,5 | Cuña 2 de 4 | Una cadena tensa que no sostiene nada |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X03 | **El Cuarto del Contable.** Miles de marcas en la pared: cada persona que entró fue pesada | Agua Reloj | 3 | 2,6 | Voz 2 | Hay tres poleas en el techo y solo dos cuerdas |
| X04 | **El Palco Tapiado.** Un palco cerrado desde el que se vigilaba la balanza | Eje +12 | 2 | 1,7 | Cofre del palco | El friso se interrumpe un metro |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K04 | **Cofre del foso.** Resolver Los Pesos del Mercado | — | 2 | 0,7 | 80 monedas | Cuelga de una cadena |
| K05 | **Cofre del palco.** Entrar en el Palco Tapiado | Eje +12 | 3 | 1,0 | Muñequeras de bronce | Un agujero para mirar |
| K06 | **Cofre de maestría de la Balanza.** Superar Sin Romper el Equilibrio | Agua Balanza | 4 | 0,5 | Gesto «Equilibrio» | En el otro extremo del fiel |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M07 | **Muretes de Plomo.** Tres vallas seguidas de alturas distintas: pasavallas, kong y kong inverso | — | 2 | Coge velocidad para el brazo |
| M08 | **Sobre el Fiel.** Tres precisiones por los clavos de bronce de 50 cm del eje de la balanza | — | 3 | Lleva a la hornacina de la reliquia 9 |
| M09 | **La Cadena Tensa.** Cruzar 7 m colgado bajo la cadena mayor | — | 3 | Lleva al palco del Contable |
| M10 | **El Contrapeso Hueco.** Pasar deslizándose por dentro de una pesa que oscila poco | — | 2 | Sale al foso de los platillos |
| M11 | **Tic-tac de los Sacos.** Subir entre dos pilas de sacos separadas 1,6 m | — | 2 | Atajo a la galería |
| M12 | **Doble Kong en el Palco.** Dos barandas separadas 2,4 m: se pasan con un solo doble kong | — | 4 | Medalla del palco |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R05 | **Reliquia 9 · El platillo de oro.** Hornacina de la Balanza: solo con el Eje arriba | Eje +12 | 3 | Mural 3 |
| R06 | **Voz 2 · Quien contaba.** En el cuarto del Contable | Agua Reloj | 3 | Historia del Templo |
| R07 | **Moneda 3 · La pesa.** Bajo el brazo, cuando se inclina | Agua Balanza | 2 | Colección de monedas |
| R08 | **Moneda 4 · El pan.** Encima de la Cadena Tensa | — | 3 | Colección de monedas |

### Sala 3 · La Garganta

*La pared es el suelo.* Un cañón de piedra negra de 54 m, estrecho y altísimo. Paneles de bronce que asoman y se esconden en las paredes.

![La Garganta](img/templo/s3.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | Los Paneles Bajos |
| Dos rutas alternativas | Los Paneles Altos y El Lecho Seco |
| Prueba de precisión | M14 · El Clavo. Salir de la pared a un perno de 45 cm |
| Mecanismo secundario | Z05 · El Coro de Piedra. La melodía suena sola cada poco rato |
| Zona elevada | M16 · El Balcón Negro. Wallclimb de 2,8 m desde una carrera corta |
| Cofre escondido | K08 · Cofre bajo el rayo. Un panel que solo brilla con el rayo |
| Reliquia | R09 · Reliquia 11 · El relieve sin acabar. Un relieve sin acabar |
| Secreto que se ve en la arquitectura | X05 · La Habitación sin Suelo. Hay un umbral tallado en mitad de la pared |
| Conexión que cambia | Con el Eje abajo se sale por el fondo; con el Eje a 0, por el primer anillo; con luz, por la Chimenea hacia el Salto |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D09 ● | **La Garganta Respira.** Los paneles salen y entran de dos en dos. Cuatro carreras por la pared siguiendo su compás | Eje −17 | 2 | 1,6 | Llegar al rellano del eco | Se oye el aire antes de que asome cada panel |
| D10 ● | **Pared contra Pared.** El cañón se estrecha a tres metros: se sube con tic-tac de lado a lado, 8 m | Eje −17 | 3 | 1,5 | Salida al nivel alto | Dos hileras de huellas, una en cada pared |
| D11 ● | **El Panel que Vuelve.** El último panel regresa a su hueco contigo dentro. Hay que quedarse, no saltar | Eje −17 | 3 | 1,7 | Sello 3 · Pared | El único panel sin marcas de pies en el borde |
| D12 | **Un Solo Aliento.** Recorrer los 54 m del cañón sin tocar ninguna repisa de descanso | Eje 0 | 5 | 2,9 | Cofre de maestría de la Garganta | Una línea de latón sin interrupciones a la altura de la cadera |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z05 | **El Coro de Piedra.** Cuatro bocas en el muro soplan notas. Taparlas con el cuerpo en el orden de la melodía que canta la Garganta | — | 3 | 3,5 | Baja la reja del lecho seco | La melodía suena sola cada poco rato |
| Z06 ● | **La Cuña de la Garganta.** Freno del Arquitecto. Los paneles altos llevan hasta media pared; el resto solo existe bajo la luz | Eje 0 + Luz Garganta + tras el sello 6 | 3 | 3,5 | Cuña 3 de 4 | Un panel que lleva siglos a medio salir |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X05 | **La Habitación sin Suelo.** Una cámara con la puerta en el techo de la de abajo. Se entra corriendo por la pared | — | 4 | 3,0 | Voz 3 | Hay un umbral tallado en mitad de la pared |
| X06 | **El Eco Guardado.** Hueco redondo donde lo que suena se repite tres veces | Luz Garganta | 3 | 2,4 | Media melodía del Órgano | El eco vuelve desde un lado que es pared |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K07 | **Cofre del lecho.** Bajar al lecho seco | — | 2 | 0,8 | 70 monedas | Asoma entre los cantos |
| K08 | **Cofre bajo el rayo.** Combinar luz y paneles altos | Eje 0 + Luz Garganta | 4 | 3,6 | Cinta de luz para el brazo | Un panel que solo brilla con el rayo |
| K09 | **Cofre de maestría de la Garganta.** Superar Un Solo Aliento | Eje 0 | 5 | 0,7 | Estela de bronce | Al final de la línea de latón |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M13 | **La Primera Carrera.** Wallrun de 6 m sobre una red | — | 1 | Aprender el gesto sin riesgo |
| M14 | **El Clavo.** Salir de la pared a un perno de 45 cm | — | 4 | Pasa por la moneda 5 |
| M15 | **El Lecho de Cantos.** Seis piedras redondas en el fondo del cañón | — | 1 | Lleva a la voz de la Garganta |
| M16 | **El Balcón Negro.** Wallclimb de 2,8 m desde una carrera corta | — | 3 | Subir a la zona alta del oeste |
| M17 | **Bajada en Zigzag.** Bajar 10 m rebotando de pared a pared | — | 3 | Atajo al lecho seco |
| M18 | **Side entre Paredes.** Cruzar el estrecho con un side flip de pared a repisa | — | 4 | Atajo de un solo salto al rellano del eco |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R09 | **Reliquia 11 · El relieve sin acabar.** Al final de la pasarela de luz | Luz Garganta | 3 | Mural 4 |
| R10 | **Voz 3 · Quien cayó.** En la Habitación sin Suelo | — | 4 | Historia del Templo |
| R11 | **Moneda 5 · El aire.** Junto a El Clavo | — | 4 | Colección de monedas |
| R12 | **Moneda 6 · El latón.** Entre dos paneles altos | Eje 0 | 3 | Colección de monedas |

### Sala 4 · Nave de los Péndulos

*El tiempo se puede montar.* Una nave de catedral puesta del revés: del techo cuelgan cinco pesas de 9,4 m, y el suelo está muy abajo.

![Nave de los Péndulos](img/templo/s4.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | A Lomos de las Pesas |
| Dos rutas alternativas | De Viga en Viga y Entre las Pesas Paradas |
| Prueba de precisión | M20 · El Tope. Bajarse de la pesa a una ménsula de 50 cm |
| Mecanismo secundario | Z07 · El Reloj Parado. Las sombras forman una esfera en el suelo |
| Zona elevada | M21 · La Viga Maestra. Equilibrio de 12 m a 17 m de altura con dos vigas que cruzar por encima |
| Cofre escondido | K11 · Cofre de los telares. Suena a hueco |
| Reliquia | R13 · Reliquia 10 · La cuerda del reloj. Cadenas que suenan abajo |
| Secreto que se ve en la arquitectura | X07 · El Cuarto del Aprendiz. Cuatro pesas gastaron el suelo y la quinta no |
| Conexión que cambia | Parada, comunica por abajo con los Cimientos. En marcha, la pesa central lleva a la Balanza |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D13 ● | **La Primera Pesa.** Subirse a un péndulo en marcha, esperar en lo alto y bajarse en la repisa de enfrente | Agua Reloj | 2 | 1,1 | Entrar en la nave | La repisa está gastada solo en el lado donde llega la pesa |
| D14 ● | **El Desfase.** Dos péndulos que no van a la vez. Solo coinciden cada cuatro vaivenes | Agua Reloj | 3 | 2,7 | Llegar a la viga maestra | Cada uno golpea una nota; juntas forman un acorde |
| D15 ● | **El Corazón del Reloj.** Tres hojas que se esquivan y una pesa que se monta, en una sola tirada de 40 m | Agua Reloj | 3 | 2,3 | Sello 4 · Péndulo | Un reloj de pared parado marca el orden de las hojas |
| D16 | **Los Cinco Vaivenes.** Montar las cinco pesas seguidas sin pisar piedra | Agua Reloj | 5 | 5,0 | Cofre de maestría de los Péndulos | Las cinco pesas llevan una huella cada una |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z07 | **El Reloj Parado.** Poner las agujas de un reloj a la hora que marcan las sombras de las pesas | Agua no Reloj | 3 | 3,5 | Abre el cuarto del aprendiz | Las sombras forman una esfera en el suelo |
| Z08 ● | **La Cuña del Reloj.** Freno del Arquitecto. Con el anillo hacia Vuelo baja un contrapeso: sirve de escalón, pero solo pasa por delante con las pesas en marcha | Agua Reloj + Anillo Vuelo + tras el sello 6 | 3 | 3,5 | Cuña 4 de 4 | Una pesa que golpea algo que no debería estar ahí |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X07 | **El Cuarto del Aprendiz.** La cama de quien daba cuerda al reloj, con un calendario de rayas | Agua no Reloj | 2 | 2,0 | Voz 4 | Cuatro pesas gastaron el suelo y la quinta no |
| X08 | **Los Telares de Cadenas.** Sala donde se tejían las cadenas, llena de barras y tensores | Eje 0 | 3 | 2,8 | Cofre de los telares | Cadenas que entran en la pared y no salen |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K10 | **Cofre entre las sombras.** Cruzar por abajo con las pesas paradas | Agua no Reloj | 2 | 0,9 | 70 monedas | Se ve desde arriba, entre las pesas |
| K11 | **Cofre de los telares.** Abrir los Telares de Cadenas | Eje 0 | 3 | 1,0 | Cinturón de cadena | Suena a hueco |
| K12 | **Cofre de maestría de los Péndulos.** Superar Los Cinco Vaivenes | Agua Reloj | 5 | 0,7 | Gesto «Relojero» | Encima de la quinta pesa |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M19 | **Bajo la Hoja.** Pasar deslizándose bajo una hoja lenta | — | 2 | Lleva a la escalera del relojero |
| M20 | **El Tope.** Bajarse de la pesa a una ménsula de 50 cm | Agua Reloj | 4 | Pasa por la moneda 7 |
| M21 | **La Viga Maestra.** Equilibrio de 12 m a 17 m de altura con dos vigas que cruzar por encima | — | 3 | Camino a los telares de cadenas |
| M22 | **Los Cepos.** Precisión entre los topes del suelo mientras pasan las sombras de las pesas | Agua Reloj | 3 | Llegar al pie de la pesa quinta |
| M23 | **Colgado de la Pesa.** Balanceo desde el borde inferior de una pesa parada | Agua no Reloj | 3 | Alcanza la repisa del aprendiz |
| M24 | **La Rampa de Virutas.** Carrera, kong y mortal hacia delante para salvar un foso de 4 m con caída | — | 3 | Atajo desde la entrada al fondo |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R13 | **Reliquia 10 · La cuerda del reloj.** Entre las pesas, con la nave parada | Agua no Reloj | 3 | Mural 4 |
| R14 | **Voz 4 · Quien esperaba.** En el cuarto del Aprendiz | Agua no Reloj | 2 | Historia del Templo |
| R15 | **Moneda 7 · La pesa quinta.** Junto a El Tope | Agua Reloj | 4 | Colección de monedas |
| R16 | **Moneda 8 · La viga.** En el extremo de la Viga Maestra | — | 3 | Colección de monedas |

### Sala 5 · Sala del Vuelo

*Soltarse.* Un pozo de luz con estandartes azules, barras de bronce colgadas de cadenas y golondrinas.

![Sala del Vuelo](img/templo/s5.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | Seis Barras |
| Dos rutas alternativas | La Corriente y A Ras de Suelo |
| Prueba de precisión | M26 · El Alféizar. Soltarse de la barra y caer en un alféizar de 40 cm |
| Mecanismo secundario | Z09 · Los Colores del Viento. Cada manga tiene el color de una ventana |
| Zona elevada | M27 · El Travesaño del Óculo. Dar la vuelta al óculo colgado de las manos |
| Cofre escondido | K14 · Cofre de los Tres Vientos. Una puerta sin camino |
| Reliquia | R17 · Reliquia 12 · La pluma de bronce. Falta una barra |
| Secreto que se ve en la arquitectura | X09 · El Nido Vacío. Las golondrinas entran por un sitio y salen por otro |
| Conexión que cambia | Su puente existe solo con el anillo hacia Vuelo. Después, la Ventana Azul y el Hueco de las Golondrinas la unen con el Trazo y el Salto |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D17 ● | **Lo que Baja al Agarrarlo.** Al colgarte de una barra, esa baja y la siguiente sube. Hay que soltarse en el momento justo | Eje no +12 | 2 | 1,5 | Llegar al nido alto | Las cadenas de cada barra pasan por la polea de la siguiente |
| D18 ● | **La Barra que Espera.** Barras sueltas y estandartes por los que se corre: tres maneras de cruzar el mismo vacío de 14 m | Eje no +12 | 3 | 1,9 | Subir a la planta del óculo | Los estandartes rasgados señalan por dónde se corrió |
| D19 ● | **El Óculo.** Cuatro contrapesos cierran el óculo. Hay que colgarse de cada uno en el orden en que chirría | Eje no +12 | 3 | 3,8 | Sello 5 · Vuelo y la luz entra en la Torre | El más oxidado suena primero |
| D20 | **Mortal con Destino.** Seis barras seguidas saliendo de cada una con un mortal distinto | Eje no +12 | 5 | 3,8 | Cofre de maestría del Vuelo | Un mosaico enseña seis figuras del revés |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z09 | **Los Colores del Viento.** Orientar cuatro mangas de tela para que la corriente suba por un solo sitio | Agua Torre | 3 | 3,3 | Corriente hasta el nido vacío | Cada manga tiene el color de una ventana |
| Z10 | **La Polea Loca.** Una barra sin pareja gira en vacío. Buscar qué cadena le falta y engancharla | Eje no +12 | 3 | 3,2 | Séptima barra: camino al alero | Un gancho vacío en la polea del techo |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X09 | **El Nido Vacío.** Cámara bajo el tejado donde anidan las golondrinas, llena de objetos perdidos | Agua Torre | 3 | 2,4 | Voz 5 | Las golondrinas entran por un sitio y salen por otro |
| X10 | **La Cámara de los Tres Vientos.** Solo se llega con la corriente en marcha, las barras altas y la barra de luz puesta | Agua Torre + Eje −17 + Luz Vuelo | 4 | 5,1 | Cofre de los Tres Vientos | Un mural con agua, columna y sol, y una puerta sin camino |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K13 | **Cofre de la lona.** Dejarse caer donde nadie cae | — | 1 | 0,6 | 60 monedas | Un bulto bajo la lona |
| K14 | **Cofre de los Tres Vientos.** Entrar en la Cámara de los Tres Vientos | Agua Torre + Eje −17 + Luz Vuelo | 4 | 1,4 | Capa corta de golondrina | Una puerta sin camino |
| K15 | **Cofre de maestría del Vuelo.** Superar Mortal con Destino | Eje no +12 | 5 | 0,7 | Estela de plumas | Cuelga sobre el óculo |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M25 | **Primer Balanceo.** Dos barras sobre una lona | — | 1 | Aprender el gesto sin riesgo |
| M26 | **El Alféizar.** Soltarse de la barra y caer en un alféizar de 40 cm | — | 4 | Pasa por la moneda 9 |
| M27 | **El Travesaño del Óculo.** Dar la vuelta al óculo colgado de las manos | — | 4 | Llega al nido vacío |
| M28 | **Estandarte Corrido.** Wallrun de 8 m a sprint por un estandarte tenso | — | 3 | Atajo al ala sur |
| M29 | **Vuelta y Media.** Barra, giro en el aire y agarre de la barra que queda a tu espalda | — | 4 | Volver atrás sin bajar al suelo |
| M30 | **Plancha y Fuera.** Plancha en un muro bajo con mortal atrás a la terraza inferior | — | 3 | Bajada rápida |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R17 | **Reliquia 12 · La pluma de bronce.** Tras la barra que solo existe con luz | Luz Vuelo | 4 | Mural 4 |
| R18 | **Voz 5 · Quien volaba.** En el Nido Vacío | Agua Torre | 3 | Historia del Templo |
| R19 | **Moneda 9 · La golondrina.** Junto a El Alféizar | — | 4 | Colección de monedas |
| R20 | **Moneda 10 · La lona.** En el rincón que solo se alcanza con las barras bajas | Eje +12 | 2 | Colección de monedas |

### Sala 6 · Torre de la Altura

*La luz dibuja el camino.* Una torre a oscuras con tres espejos. Donde da el rayo, la piedra saca cornisas.

![Torre de la Altura](img/templo/s6.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | Las Cornisas de Luz |
| Dos rutas alternativas | El Ascensor por Fuera y Contra la Luz |
| Prueba de precisión | M32 · La Repisa de Luz. Precisión a una piedra que solo está mientras la alumbras |
| Mecanismo secundario | Z11 · La Lente Partida. Un arco de colores en la pared equivocada |
| Zona elevada | M33 · El Alero del Alba. Volada sobre el vacío: colgarse de 1,2 m de alero y subir |
| Cofre escondido | K17 · Cofre de la sala que falta. Entre dos plantas |
| Reliquia | R21 · Reliquia 14 · El ojo del espejo. Un destello que se mueve |
| Secreto que se ve en la arquitectura | X11 · La Sala que Falta. Por fuera hay cinco ventanas; por dentro, cuatro |
| Conexión que cambia | Su puente existe solo con el anillo hacia Altura. Después baja a la Balanza y sale a las terrazas |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D21 ● | **Donde Da la Luz.** Al girar el primer espejo salen unas cornisas y se esconden otras. Hay que dejar puesto el camino antes de subir | — | 2 | 2,1 | Llegar al segundo espejo | Las cornisas guardadas dejan una rendija oscura |
| D22 ● | **La Sombra del Pilar.** Tu propio cuerpo tapa el rayo: si te paras en medio, desaparece la piedra que ibas a pisar | — | 3 | 2,3 | Llegar al tercer espejo | Se ve tu sombra crecer sobre la pared |
| D23 ● | **Tres Espejos.** Llevar un rayo por tres rebotes hasta la lente, moviéndose por las cornisas que cada giro deja | — | 3 | 5,0 | Sello 6 · Altura y los espejos | La lente está empañada menos en el punto exacto |
| D24 | **Solo Manos.** Subir los 20 m de la Torre sin apoyar los pies en ninguna cornisa | Luz Trazo | 5 | 5,8 | Cofre de maestría de la Altura | A oscuras se ven marcas de tiza blanca |

#### Gran prueba

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| F3 ● | **Amanece.** Fin del tercer acto. La luz entra en la Torre y el Eco sale a correr delante de ella: hay que seguirlo cornisa a cornisa mientras el rayo apaga las de atrás | tras el sello 6 | 4 | 6,8 | Los espejos quedan en tus manos | El Eco deja luz donde pisa |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z11 | **La Lente Partida.** Tres trozos de cristal en tres alturas. Montados, el rayo se divide en dos | Agua Torre | 3 | 3,8 | Dos cornisas a la vez: atajo de la Torre | Un arco de colores en la pared equivocada |
| Z12 | **El Mapa de Sombras.** Girar los espejos hasta que las sombras de tres estatuas dibujen el perfil del Templo | — | 4 | 4,7 | Enseña dónde está la sala que falta | El suelo tiene un perfil con un hueco |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X11 | **La Sala que Falta.** Habitación entera entre dos plantas, amueblada, sin puerta | Luz Trazo | 3 | 2,6 | Voz 6 | Por fuera hay cinco ventanas; por dentro, cuatro |
| X12 | **El Pasadizo de los Espejeros.** Corredor de mantenimiento detrás de los espejos | Agua Torre | 2 | 1,8 | Atajo entre los tres espejos | Un espejo refleja una puerta que no está |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K16 | **Cofre del segundo espejo.** Dejar una cornisa puesta para la vuelta | — | 2 | 1,1 | 80 monedas | Está donde da la sombra |
| K17 | **Cofre de la sala que falta.** Entrar en la Sala que Falta | Luz Trazo | 3 | 1,0 | Gafas de espejero | Entre dos plantas |
| K18 | **Cofre de maestría de la Altura.** Superar Solo Manos | Luz Trazo | 5 | 0,7 | Guantes de tiza | Junto a la lente |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M31 | **Tres Agarres.** Trepar tres cornisas fijas con descanso | — | 1 | Aprender el ritmo de la Torre |
| M32 | **La Repisa de Luz.** Precisión a una piedra que solo está mientras la alumbras | — | 3 | Pasa por la moneda 11 |
| M33 | **El Alero del Alba.** Volada sobre el vacío: colgarse de 1,2 m de alero y subir | — | 4 | Mirador de la Torre |
| M34 | **La Rendija.** Subir 5 m entre dos muros a un metro, con tic-tac cortos | — | 3 | Une el segundo y el tercer espejo |
| M35 | **Caída a Tres Tiempos.** Dejarse caer y agarrarse tres veces | — | 2 | Volver al primer espejo sin repetir la subida |
| M36 | **Kong al Vacío.** Kong en el pretil y agarre a la cornisa de enfrente | — | 4 | Se salta el segundo espejo |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R21 | **Reliquia 14 · El ojo del espejo.** En la viga más alta, donde rebota el último rayo | — | 4 | Mural 5 |
| R22 | **Voz 6 · Quien dibujaba.** En la Sala que Falta | Luz Trazo | 3 | Historia del Templo |
| R23 | **Moneda 11 · El rayo.** Junto a La Repisa de Luz | — | 3 | Colección de monedas |
| R24 | **Moneda 12 · El reverso.** En el Pasadizo de los Espejeros | Agua Torre | 2 | Colección de monedas |

### Sala 7 · Galería del Trazo

*Todo, sin pararse.* Un anillo de mármol blanco y oro, roto en tramos, por donde corre el Eco.

![Galería del Trazo](img/templo/s7.jpg)

| Lo que pediste en cada sala | Aquí |
|---|---|
| Recorrido principal | El Camino Corto |
| Dos rutas alternativas | El Camino de las Pesas y El Camino del Agua |
| Prueba de precisión | M38 · Cinco Capiteles. Cinco precisiones de 2,8 m sin parar entre ellas |
| Mecanismo secundario | Z13 · Doce Huellas. El Eco siempre tropieza en el mismo sitio |
| Zona elevada | M39 · El Hombro de Mármol. Subir por una estatua del Trazador hasta el hombro |
| Cofre escondido | K20 · Cofre de los Tres Hilos. Tres surcos en el suelo |
| Reliquia | R25 · Reliquia 15 · El primer paso. Una huella mira al revés |
| Secreto que se ve en la arquitectura | X13 · La Cámara del Eco. Todas las estatuas miran a la misma pared |
| Conexión que cambia | Tres entradas distintas según dónde esté el agua; la salida es siempre el Eje, que baja al Corazón |

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D25 ● | **Ensayo General.** El Eco enseña cada tramo una vez, despacio. Hay que repetirlo antes de que se borre | Luz Trazo | 2 | 2,1 | Aprender las doce acciones del Trazo | Su estela tarda en apagarse |
| D26 ● | **El Relevo.** El Eco corre por arriba y tú por abajo. Cada uno pisa la losa que abre el camino del otro | Luz Trazo | 3 | 2,9 | Abre la puerta del Trazo | Tus losas son azules y las suyas doradas |
| D27 | **Tres Caminos, un Final.** Completar el Trazo por el camino corto, el de las pesas y el del agua, uno detrás de otro | Luz Trazo | 5 | 16,7 | Cofre de maestría del Trazo | El suelo dibuja una trenza de tres hilos |

#### Gran prueba

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| F4 ● | **El Trazo.** Prueba final de los siete sellos. Noventa metros que mezclan todo lo aprendido, por el camino que hayas elegido con el agua | Luz Trazo + sin las 4 cuñas | 4 | 6,2 | Sello 7 · Trazo | El suelo se enciende delante del Eco |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z13 | **Doce Huellas.** Ordenar doce losas para que el Eco pueda terminar su carrera | Luz Trazo | 3 | 3,8 | El Eco abre su cámara | El Eco siempre tropieza en el mismo sitio |
| Z14 | **La Trenza.** Tres canales de agua, tres colores de luz: hacer que lleguen juntos a la misma fuente | Agua Torre + Luz Trazo | 4 | 4,7 | Abre la cámara de los tres hilos | El dibujo del suelo se trenza y se separa |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X13 | **La Cámara del Eco.** El sitio donde el Eco se detiene cuando nadie mira | Luz Trazo + tras el sello 7 | 3 | 2,8 | Voz 7: quién fue el Eco | Todas las estatuas miran a la misma pared |
| X14 | **La Cámara de los Tres Hilos.** Agua, luz y anillo a la vez | Agua Torre + Luz Trazo + Anillo Altura | 4 | 4,4 | Cofre de los Tres Hilos | La fuente tiene tres caños |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K19 | **Cofre del desvío.** Salirse del camino del Eco en la mitad | — | 3 | 1,0 | 90 monedas | El Eco mira hacia allí |
| K20 | **Cofre de los Tres Hilos.** Entrar en la Cámara de los Tres Hilos | Agua Torre + Luz Trazo + Anillo Altura | 4 | 1,4 | Cinta de tres colores | Tres surcos en el suelo |
| K21 | **Cofre de maestría del Trazo.** Superar Tres Caminos, un Final | tras el sello 7 | 5 | 0,7 | Traje «Tres Hilos» | Donde se juntan los tres caminos |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M37 | **Tres en Línea.** Vault, salto y pared: tres acciones en línea | — | 1 | Entrar en el Trazo con velocidad |
| M38 | **Cinco Capiteles.** Cinco precisiones de 2,8 m sin parar entre ellas | — | 4 | Pasa por la moneda 13 |
| M39 | **El Hombro de Mármol.** Subir por una estatua del Trazador hasta el hombro | — | 3 | Cámara de la voz |
| M40 | **Rondada en el Borde.** Rondada y mortal atrás para bajar a la galería inferior | — | 4 | Bajada con más puntos de estilo |
| M41 | **Macaco del Arco.** Macaco para pasar un arco de 1,1 m sin perder la línea | — | 3 | Mantiene viva la cadena |
| M42 | **La Curva Imposible.** Dos wallruns en esquina unidos por un tic-tac | — | 5 | Atajo que ahorra medio anillo |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R25 | **Reliquia 15 · El primer paso.** Huella del primer Trazador, fuera del camino del Eco | — | 4 | Mural 5 |
| R26 | **Voz 7 · Quien corre delante.** En la Cámara del Eco | tras el sello 7 | 3 | Historia del Templo |
| R27 | **Moneda 13 · El mármol.** Junto a Cinco Capiteles | — | 4 | Colección de monedas |
| R28 | **Moneda 14 · El hombro.** Detrás de la estatua del Trazador | — | 3 | Colección de monedas |

### El Pozo y el Vestíbulo

*El corazón de la máquina.* Pozo de 26 × 26 m y 51 de alto con el Eje en medio, tres anillos dentados y los canales del agua a la vista.

![El Pozo y el Vestíbulo](img/templo/p.jpg)

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D28 ● | **Las Seis Losas del Vestíbulo.** Pisar cuatro símbolos en el orden del techo; dos sobran | — | 1 | 1,2 | Abre el Pozo | El techo se ve entero solo desde la puerta |
| D29 ● | **Las Tres Palancas.** Bajar tres palancas a tres alturas antes de que vuelva la primera, con el Eje en marcha | Agua Balanza | 3 | 2,7 | El Eje obedece desde todas las plantas | Cada palanca zumba en su nota mientras aguanta |
| D30 | **Los Anillos en Marcha.** Dar la vuelta al Pozo pasando de un anillo a otro mientras giran en sentidos contrarios | Agua Reloj | 4 | 4,5 | Atajo entre las dos alas altas | Los dientes gastados señalan dónde se cruzan |

#### Gran prueba

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| F1 ● | **La Arena se Vacía.** Fin del primer acto. El suelo del Pozo se hunde 17 m contigo encima: hay que pisar los salientes en orden para que siga bajando y esquivar lo que la arena sostenía | tras el sello 2 | 3 | 5,8 | El Pozo entero queda abierto | Cada saliente suena más grave |
| F2 ● | **El Despertar de las Pesas.** Fin del segundo acto. Con todas las cadenas en marcha, subir 29 m por el Eje mientras el edificio arranca | Agua Balanza + tras el sello 3 + tras el sello 4 | 3 | 5,8 | El anillo alto y la entrada al Vuelo | Las tres notas de las palancas suenan juntas |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z15 | **Una Sola Corriente.** Aprender con una maqueta de la fuente que el agua solo va a un sitio cada vez | tras el sello 1 | 1 | 1,5 | Enseña la Llave del Agua | La maqueta es idéntica al Pozo |
| Z16 | **El Trinquete.** El anillo gira media vuelta cada vez. Hay que montar antes el puente que quieres dejar | Agua Reloj + tras el sello 3 + tras el sello 4 | 2 | 2,3 | Gobernar los anillos | Una flecha en la corona dentada |
| Z17 | **El Suelo que Fue Techo.** Con la arena fuera, el fondo enseña un plano del Templo. Hay que colocarse donde está cada mando | tras el sello 2 | 2 | 2,5 | Abre la hornacina del fondo | El plano está dibujado del revés |
| Z18 | **Los Cuatro Punteros.** Cuatro agujas de bronce enseñan el estado de los mandos. Alguien dejó marcada una posición con cuatro muescas | tras el sello 6 | 3 | 3,2 | Pista mayor de la Cámara del Origen | Las muescas solo se leen a contraluz |

#### Habitación secreta

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X15 | **La Cámara del Origen.** Una única posición de los cuatro mandos, de 54, saca a la vez cuatro tramos de escalera | Agua Balanza + Eje +12 + Anillo Vuelo + Luz Garganta | 4 | 7,1 | Traje y estela del Arquitecto, y el final verdadero de su historia | Cuatro muescas en los punteros, cuatro símbolos en las salas 1, 3, 5 y 6 |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K22 | **Cofre de la hornacina.** Resolver El Suelo que Fue Techo | tras el sello 2 | 2 | 0,7 | 80 monedas | En el plano hay un cuadrado de más |
| K23 | **Cofre del anillo.** Con agua en la Balanza y el anillo hacia Altura queda una muesca a la altura justa | Agua Balanza + Anillo Altura | 4 | 3,6 | Broche dentado | Falta un diente en la corona |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M43 | **Borde del Pozo.** Cinco precisiones por el brocal, sin caída peligrosa | — | 1 | Ver el Pozo entero al llegar |
| M44 | **Los Clavos del Muro.** Bajar 7 m por clavos en zigzag | — | 2 | Atajo al fondo |
| M45 | **El Diente.** Precisión a un diente del anillo | — | 3 | Pasar de anillo con el trinquete parado |
| M46 | **Los Aros.** Seis aros colgados: balanceo y giro en el aire | tras el sello 5 | 5 | Medalla de los Aros |
| M47 | **El Techo del Vestíbulo.** Trepar a las vigas y ver el dibujo del techo al revés | — | 2 | Enseña las dos losas que sobran |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R29 | **Moneda 15 · El brocal.** En una cornisa del primer anillo | — | 1 | Colección de monedas |
| R30 | **Moneda 16 · El fondo.** A media bajada de Los Clavos del Muro | — | 2 | Colección de monedas |
| R31 | **Moneda 17 · La corona.** Entre dos dientes, con el anillo girado hacia Vuelo | Anillo Vuelo | 3 | Colección de monedas |
| R32 | **Plano 1 · La entrada.** En la mesa volcada del Vestíbulo | — | 1 | Una página de la Mesa del Arquitecto |
| R33 | **Plano 2 · Las losas.** Sobre las vigas del techo | — | 2 | Una página de la Mesa del Arquitecto |
| R34 | **Plano 3 · Los anillos.** En la garita del tercer anillo | — | 2 | Una página de la Mesa del Arquitecto |

### Cimientos y Taller

*Quien movía todo esto.* Engranajes de seis metros, aljibes con arcos y el taller donde se dibujó todo.

![Cimientos y Taller](img/templo/c.jpg)

#### Desafíos principales

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D31 ● | **La Escalera de Engranajes.** Subir por seis ruedas que giran, cada una más pequeña y más rápida | Agua Reloj | 3 | 2,7 | Llegar a la sala de los frenos | La grasa brilla en los dientes que se pisan |
| D32 | **El Aljibe Gemelo.** Dos aljibes unidos: el agua que sacas de uno sube en el otro. Hay que cruzar por los dos | — | 3 | 4,2 | Entrada al Conducto | Las marcas de agua de los muros no están a la misma altura |

#### Gran prueba

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| F5 ● | **El Corazón y el Derrumbe.** Bajar viendo todo lo que has cambiado, coger el Fragmento y subir 63 m con el agua detrás, hasta deslizarse por el Canal | tras el sello 7 | 4 | 14,7 | Fragmento del Pulso y el agua de toda la región | El suelo tiembla antes de cada tramo |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z19 | **Los Frenos.** Cuatro cepos sujetan la rueda mayor. Cada cuña que quitas arriba suelta uno abajo | tras el sello 6 | 2 | 2,5 | Se ve cuánto falta para el Trazo | Cada cepo lleva el símbolo de una sala |
| Z20 | **El Sifón.** Llevar el agua de un aljibe al otro por encima del muro, sin bombas | — | 3 | 3,8 | Vacía el Conducto | Un tubo que sube y vuelve a bajar |
| Z21 | **La Mesa del Arquitecto.** Una maqueta del Templo con piezas que faltan. Al ponerlas, se mueve como la de verdad | Eje 0 | 3 | 4,0 | Enseña qué combinación abre cada cofre | Los huecos tienen la forma de lo que has encontrado |

#### Habitaciones secretas

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X16 | **La Capilla del Agua Quieta.** Un nicho bajo el nivel del aljibe | — | 3 | 2,6 | Moneda y plano | El agua refleja una luz que no está arriba |
| X17 | **El Hueco bajo el Eje.** Donde descansa la columna cuando está arriba | Eje +12 | 3 | 3,1 | Cofre bajo el Eje | El Eje deja un cerco de polvo al subir |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K24 | **Cofre de la grasa.** Meter la mano donde giran las ruedas, con la noria parada | Agua no Reloj | 2 | 0,9 | 70 monedas | Un hueco limpio en una rueda sucia |
| K25 | **Cofre bajo el Eje.** Entrar en el Hueco bajo el Eje y salir trepando por la noria, que tiene que estar parada | Agua Balanza + Eje +12 | 3 | 1,8 | Hebilla del Eje | El cerco de polvo |
| K26 | **Cofre del Taller.** Terminar la Mesa del Arquitecto | Eje 0 | 3 | 0,8 | Compás del Arquitecto: enseña cuántos cofres faltan por sala | Está bajo la maqueta |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M48 | **Rueda Pequeña.** Andar sobre un engranaje sin que te descabalgue | Agua Reloj | 2 | Aprender el gesto |
| M49 | **Pilares Ahogados.** Precisión sobre pilares que el agua tapa y destapa | — | 3 | Cruzar el aljibe sin bajar |
| M50 | **El Altillo del Taller.** Mesa, armario y viga: subir por los muebles | — | 1 | Llega a los planos colgados |
| M51 | **Entre Dos Ruedas.** Saltar de una rueda a otra que gira al revés | Agua Reloj | 4 | Atajo a los frenos |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R35 | **Reliquia 8 · La llave del Conducto.** En la boca del Conducto | — | 3 | Mural 3 |
| R36 | **Plano 4 · La rueda mayor.** Pegado a un engranaje: hay que pararlo para leerlo | Agua no Reloj | 2 | Una página de la Mesa del Arquitecto |
| R37 | **Plano 5 · Los aljibes.** En lo alto de un pilar | — | 3 | Una página de la Mesa del Arquitecto |
| R38 | **Plano 6 · El Eje.** Bajo un banco del Taller | Eje 0 | 1 | Una página de la Mesa del Arquitecto |
| R39 | **Plano 7 · Los espejos.** Colgado de la viga del Taller | Eje 0 | 2 | Una página de la Mesa del Arquitecto |

### Cubiertas y Linterna

*La cima que se ve desde la llegada.* Terrazas al aire libre, viento, cúpula dorada y toda la región debajo.

![Cubiertas y Linterna](img/templo/t.jpg)

#### Desafío principal

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| D33 | **La Fachada del Mediodía.** Subir por fuera 24 m entre columnas, molduras y estandartes, con viento | — | 4 | 4,0 | Entrar en el Templo por la segunda terraza | Desde la escalinata se ven los huecos entre molduras |

#### Puzles y mecanismos

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| Z22 | **Las Veletas de Bronce.** Tres veletas mandan el viento a tres torres | — | 3 | 3,3 | Abre la escalera del suroeste | Los cascabeles de cada torre suenan distinto |
| Z23 | **El Órgano de Lluvia.** Con agua en las gárgolas, tapar canalones para tocar la melodía de la Garganta | Agua Torre | 4 | 4,7 | Abre el canalón hasta el foso | Es la misma melodía, más lenta |

#### Habitación secreta

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| X18 | **La Sala del Arquitecto.** Bajo la cubierta dorada, sin puerta por dentro | — | 4 | 4,4 | Los planos completos: modo Maestría | Una ventana que no corresponde a ninguna sala |

#### Cofres

| N.º | Qué se hace | Estado de los mandos | Dif. | Min | Premio | Pista |
|---|---|---|---|---|---|---|
| K27 | **Cofre de las veletas.** Resolver Las Veletas de Bronce | — | 3 | 1,0 | 90 monedas | En la torre que no suena |
| K28 | **Cofre de la Linterna.** La luz enseña la puerta y el Eje, arriba del todo, levanta la cúpula | Luz Trazo + Eje +12 + tras el sello 6 | 4 | 3,6 | Farol del Alba | La puerta solo se ve encendida |

#### Microdesafíos

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| M52 | **Pretiles del Este.** Cuatro pretiles seguidos con pasavallas | — | 2 | Recorrer la terraza deprisa |
| M53 | **De Gárgola en Gárgola.** Cuatro precisiones de 2,7 m sobre gárgolas | — | 4 | Lleva al canalón |
| M54 | **Las Costillas.** Subir por las costillas de la cúpula | — | 4 | Llegar al pie de la Linterna |
| M55 | **Terraza de los Trucos.** Losas que reconocen seis trucos: front, back, side, macaco, hook y TD Raíz | — | 4 | Medalla de estilo del Templo |
| M56 | **Viento a Favor.** Salto de 5 m que solo sale cuando sopla la racha | — | 4 | Pasa a la torre del suroeste |

#### Coleccionables

| N.º | Qué es | Estado | Dif. | Para qué sirve |
|---|---|---|---|---|
| R40 | **Moneda 18 · La torre.** En la torre del noreste | — | 3 | Colección de monedas |
| R41 | **Moneda 19 · La gárgola.** En la boca de una gárgola, solo sin agua | Agua no Torre | 3 | Colección de monedas |
| R42 | **Moneda 20 · La cima.** En lo más alto | — | 5 | Colección de monedas |
| R43 | **Plano 8 · Las terrazas.** Tras una celosía | — | 2 | Una página de la Mesa del Arquitecto |
| R44 | **Plano 9 · La cúpula.** Entre dos costillas | — | 3 | Una página de la Mesa del Arquitecto |
| R45 | **Plano 10 · El viento.** En la torre del sureste, sujeto por una piedra | — | 2 | Una página de la Mesa del Arquitecto |

● obligatorio para terminar la historia. **Dif.** es la dificultad, de 1 a 5. **Min** es la duración estimada con los fallos normales de una primera vez.

### Conexiones que se abren jugando

| Une | Atajo | Se abre |
|---|---|---|
| Garganta ↔ Salto | La Chimenea: un tiro vertical con cornisas que une la Garganta con el Salto | Tras el sello 3 |
| Péndulos ↔ Balanza | La Cadena Mayor: la pesa del centro sube hasta la Balanza | Tras el sello 4 |
| Vuelo ↔ Salto | El Hueco de las Golondrinas: caída por tramos del Vuelo al Salto, con repisas para volver | Tras el sello 5 |
| Vuelo ↔ Pozo, anillo alto | La Ventana Azul: del Vuelo al anillo alto | Tras el sello 5 |
| Altura ↔ Balanza | El Tiro del Ascensor: baja hasta la galería de la Balanza | Tras el sello 6 |
| Altura ↔ Cubiertas | La Puerta del Alba: de la Torre a la segunda terraza | Tras el sello 6 |
| Cimientos ↔ Vestíbulo | El Montacargas del Taller: de los cimientos al Vestíbulo | Tras el sello 2 |

## 6. Secretos y recompensas

![Plano de secretos y recompensas](img/templo/secretos.jpg)

| Recompensa | Cuántas | Para qué sirve |
|---|---|---|
| Reliquias | 8 | Cada tres completan un mural. Las cinco que ya había, más tres nuevas: la región pasa de 12 a 15 y de cuatro murales a cinco |
| Monedas antiguas | 20 | Cada una lleva un grabado de quien vivió aquí. Con las 20, el juego dorado de tintes |
| Planos del Arquitecto | 10 | Son las piezas que faltan en su mesa. La mesa enseña qué combinación abre cada cofre |
| Voces de los Trazadores | 7 | Una por sala. Juntas cuentan qué pasó |
| Cofres a la vista | 11 | Monedas del juego |
| Cofres escondidos | 10 | Ropa y accesorios que no se venden |
| Cofres de maestría | 7 | Uno por sala, tras su prueba más difícil |
| Habitaciones secretas | 18 | Historia, cofres y la Cámara del Origen |
| Atajos | 7 | Volver a cualquier sala sin repetir el camino |

**Terminar no es descubrirlo todo.** Al acabar la historia, el Compás del Arquitecto dice cuántas cosas faltan por sala, nunca dónde. La máquina sigue funcionando para volver.

**Dos premios cambian de sitio en el plan de niveles:** el hueco del estandarte (n.º 93) y Los Aros (n.º 113) daban reliquias que ya estaban en los Péndulos y en el Vuelo. Ahora dan otra cosa.

## 7. Cuánto dura

|  | Tu objetivo | Solo la historia | Primera partida normal | Todo al 100 % |
|---|---|---|---|---|
| Exploración y descubrimiento | 60 min | 43 min | 66 min | 87 min |
| Parkour y desafíos físicos | 90 min | 52 min | 111 min | 143 min |
| Puzles y mecanismos | 60 min | 14 min | 46 min | 78 min |
| Secretos y recompensas | 45 min | 0 min | 46 min | 108 min |
| Grandes pruebas y desenlace | 45 min | 39 min | 39 min | 39 min |
| **Total** | **5:00** | **2:28** | **5:08** | **7:35** |

**No está demostrado.** Es una cuenta mía: tiempo sin fallos por los intentos que espero en cada dificultad, más el tiempo de pensar y de mirar. Si me equivoco en un 30 % hacia cualquier lado, la primera partida va de **3:56 a 6:33**.

**Lo que tienes que saber antes de aprobarlo:** quien vaya directo al final, sin buscar nada, tardará unas **2:28** (entre 1:56 y 3:04). Las cinco horas salen de quien explora como un jugador normal: hace seis de cada diez desafíos opcionales, tres de cada cuatro microdesafíos y un tercio de los secretos.

No recomiendo cerrar puertas para obligar a llegar a cinco horas: sería el relleno que no quieres. Si prefieres una historia más larga, lo honrado es convertir en obligatorios algunos desafíos que ya están aquí.

**Cómo se corrige.** La primera sala terminada se cronometra con personas que no la conozcan. Con ese dato se recalculan todas las demás antes de construirlas. Este objetivo sustituye a los 40–50 minutos del diseño anterior.

## 8. Los enfrentamientos

El juego no tiene combate y no propongo añadirlo: sería otro juego entero. Los cinco enfrentamientos son contra el edificio y contra el Eco, que compite contigo con tus mismos movimientos.

|  | Prueba | Contra qué |
|---|---|---|
| F1 | **La Arena se Vacía.** Fin del primer acto. El suelo del Pozo se hunde 17 m contigo encima: hay que pisar los salientes en orden para que siga bajando y esquivar lo que la arena sostenía | El suelo que se va |
| F2 | **El Despertar de las Pesas.** Fin del segundo acto. Con todas las cadenas en marcha, subir 29 m por el Eje mientras el edificio arranca | La máquina que arranca |
| F3 | **Amanece.** Fin del tercer acto. La luz entra en la Torre y el Eco sale a correr delante de ella: hay que seguirlo cornisa a cornisa mientras el rayo apaga las de atrás | El Eco y la sombra |
| F4 | **El Trazo.** Prueba final de los siete sellos. Noventa metros que mezclan todo lo aprendido, por el camino que hayas elegido con el agua | Todo lo aprendido |
| F5 | **El Corazón y el Derrumbe.** Bajar viendo todo lo que has cambiado, coger el Fragmento y subir 63 m con el agua detrás, hasta deslizarse por el Canal | El agua que sube |

## 9. Qué funciona ya y qué hay que crear

De las 28 mecánicas del Templo, 9 funcionan en el juego, 6 están empezadas y sin probar aquí, y 13 hay que crearlas. Contando por actividades: 91 usan solo lo que ya funciona, 28 dependen de algo empezado y 89 necesitan algo nuevo.

| Mecánica | Situación | La usan | Qué tiene que demostrar con el personaje real |
|---|---|---|---|
| La corriente única, con sus tres destinos | Por crear | 22 | Cambiar de destino, guardar la partida, volver y que todo siga igual |
| El Eje: columna de 29 m que sube y baja | Por crear | 17 | Subir y bajar 29 m con el personaje encima, sin temblor ni caídas |
| Anillos que cambian de puerta | Por crear | 11 | Girar con el personaje encima y a medio salto |
| Espejos y piedras que salen con la luz | Por crear | 27 | Que la piedra salga solo donde llega el rayo y avise antes de esconderse |
| Columnas por parejas | Por crear | 5 | Subir y bajar con saltos seguidos en las doce |
| Balanza que nota tu peso | Por crear | 11 | Equilibrarla andando y que no oscile sola |
| Paneles que siguen al Eje | Prueba aislada hecha, falta unirlos al Eje | 6 | Correr por un panel que se está moviendo: **demostrado** |
| Barras con contrapeso | Por crear | 5 | Agarrar, bajar y soltarse sin perder el agarre |
| Arena que baja y sube | Por crear | 2 | Bajar con el suelo sin hundirse ni flotar |
| Agua que sube de nivel | Por crear | 7 | Nadar, salir y trepar mientras sube el nivel |
| Deslizarse por un canal | Por crear | 1 | Deslizarse 60 m sin engancharse |
| Empujar y llevar piezas | Por crear | 5 | Empujar, soltar y no poder encerrarse |
| Pistas de sonido con posición | Por crear | 5 | Encontrar de dónde viene un sonido solo con el altavoz del móvil |
| Losas que se pisan en orden | Empezada, sin probar | 8 | Pisar cinco en orden, fallar y que se reinicie sola |
| Pasarelas y repisas que salen del muro | Empezada, sin probar | 1 | Salir con el personaje encima y al lado sin atravesarlo |
| Péndulos que se montan | Empezada, sin probar | 13 | Montarse, viajar tres vaivenes y bajarse 20 veces seguidas sin resbalar |
| El Eco: rival que corre delante | Empezada, sin probar | 9 | Seguirlo 30 segundos sin que se atasque |
| Losas que reconocen un truco | Empezada, sin probar | 1 | Reconocer seis trucos y no confundirlos |
| Discos y engranajes que giran contigo encima | Empezada, sin probar | 4 | Andar y saltar encima mientras gira |
| Salto, precisión y caída con rodada | Funciona ya | 51 | Ya se usa en el juego; se comprueba en su sitio |
| Trepar, colgarse y avanzar de lado | Funciona ya | 46 | Ya se usa en el juego; se comprueba en su sitio |
| Wallrun, wallclimb y tic-tac | Funciona ya | 24 | Ya se usa en el juego; se comprueba en su sitio |
| Kong, doble kong, kong inverso y pasavallas | Funciona ya | 13 | Ya se usa en el juego; se comprueba en su sitio |
| Barras: balanceo y vuelo | Funciona ya | 15 | Ya se usa en el juego; se comprueba en su sitio |
| Mortales, rondada, macaco, hook y TD Raíz | Funciona ya | 9 | Ya se usa en el juego; se comprueba en su sitio |
| Plataforma móvil y ascensor | Funciona ya | 3 | Ya se usa en el juego; se comprueba en su sitio |
| Corriente de aire que empuja | Funciona ya | 8 | Ya se usa en el juego; se comprueba en su sitio |
| Nadar y zambullirse | Funciona ya | 1 | Ya se usa en el juego; se comprueba en su sitio |

### Prueba aislada de La Garganta

Está en `scripts/origins/garganta.gd` y se juega entera en `tests/garganta/garganta.tscn`. **No está en el mapa.**

| Tramo | Qué se hace | Medido con el atleta |
|---|---|---|
| Primera carrera | Un panel quieto sobre un hueco de 6,8 m | Corriendo por la pared gana 7,3 m; en el salto más largo de estas pruebas, 4,4 m |
| La Garganta respira | Dos paneles enfrentados salen 3 s y se esconden; se enlazan con un salto de pared, 11,6 m | Cruza con el segundo panel ya retirándose |
| La Frase | Una estela con tres signos; en cada hueco, dos paneles y solo uno dice la verdad | El correcto se enciende. El falso cede y se cae al cauce |
| Vuelta | Bloques caídos en el cauce | Se vuelve al pilar del que se salió |

Pendiente: acabado final de la piedra, sonido, unirla al Eje y medir en el iPhone.

## 10. Problemas que veo venir

| Riesgo | Por qué | Qué haré |
|---|---|---|
| **Rendimiento en el iPhone** | La muestra de la plaza tiene unos 650.000 triángulos y no la he medido en tu móvil. Diez sectores así no caben a la vez | Solo se cargan el Pozo y la sala en la que estás; las puertas tapan la carga. Medir en tu iPhone con la primera sala, antes de hacer la segunda |
| **Muchas cosas en movimiento** | Eje, anillos, péndulos, agua y engranajes a la vez en el Pozo | Lo que no se ve no se calcula. Tope de piezas móviles por sala, fijado con la primera medición |
| **Tamaño de la descarga** | Siete identidades distintas pesan más que una | Las mismas piedras y bronces para todas; cambian luz, color, forma y desgaste |
| **La cámara en sitios estrechos** | En la muestra ya se acercaba demasiado al pasar una valla. La Garganta y la Chimenea son más estrechas | Probar la cámara en la Garganta antes de decorarla |
| **Perderse** | Cuatro mandos y 54 posiciones pueden agobiar | Los punteros del Pozo enseñan siempre el estado, y desde cada mando se ve lo que mueve. Si alguien pasa mucho rato parado, el Eco mira hacia la salida |
| **Ir y venir** | El acto 4 obliga a volver a cuatro salas | Siete atajos, mandos repetidos en cada planta y rutas distintas a la vuelta |
| **Partida guardada** | Son muchas cosas que recordar | Guardar al coger cada cosa y al mover cada mando. Se prueba cerrando el juego en mitad de una sala |
| **Saltos en el móvil** | La precisión con el dedo cuesta más que en un cálculo | Lo obligatorio usa apoyos de 1,3 m o más. Los de 40–50 cm son siempre opcionales |
| **Es mucho trabajo** | 208 actividades y 13 mecánicas nuevas | Entregas pequeñas, cada una terminada y jugable, con tu revisión en medio |

## 11. Cómo lo construiría, cuando lo apruebes

| Entrega | Qué recibes | No se sigue si… |
|---|---|---|
| **1 · Pruebas sueltas** | Vídeos del personaje real usando la corriente de agua, el Eje, las columnas por parejas, la balanza y la arena | alguna no resulta natural o divertida |
| **2 · Vestíbulo y Sala del Salto** | La sala completa, jugable y **con el acabado final**, no en bloques | no va fluida en tu iPhone, o las medidas y la duración no cuadran |
| **3 · Pozo y Balanza** | Primer acto entero, con La Arena se Vacía | se puede romper o perder la partida guardada |
| **4 · Garganta y Péndulos** | Segundo acto y Cimientos | la cámara molesta |
| **5 · Vuelo y Altura** | Tercer acto y luz | alguien se pierde más de unos minutos |
| **6 · Cuñas, Trazo y Derrumbe** | Historia completa de principio a fin | la primera partida queda lejos del objetivo |
| **7 · Secretos y maestría** | El 100 %, Cubiertas y Linterna | — |

Las entregas intermedias de trabajo en bloques son herramientas mías. No te las presentaré como acabado.

## 12. Qué está comprobado y qué no

**Comprobado por programa sobre estos datos** (`modelo/comprobar_templo.py`):

- Las cantidades pedidas, sin nombres ni actividades repetidas.
- Las nueve cosas que pediste están en cada una de las siete salas.
- Todo cabe dentro del edificio, cada cosa en su sector y sin cortarse entre salas.
- Los 279 pasos de las rutas caben en los límites medidos del personaje, y cada carrera por la pared tiene su pared.
- Las siete rutas principales pasan por sus desafíos obligatorios y acaban en su sello.
- La máquina no deja atascado a nadie y todo se puede alcanzar.

**Sin comprobar:** que sea divertido, la duración, los saltos con el personaje real, el rendimiento, la cámara y los recorridos de los microdesafíos, que solo tienen su sitio y sus movimientos. Los desafíos opcionales y los puzles tampoco tienen aún su trazado pieza a pieza.
