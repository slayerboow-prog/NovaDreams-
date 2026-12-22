# ORIGINS · Documento de diseño del mundo

Versión 1 · 22/12/2026 · Estado: **propuesta, nada construido todavía**.

Cubre las fases 1 a 5 del encargo (auditoría, mundo, mecánicas, misiones y niveles). La construcción
empieza en la fase 6 con una sola región llevada a calidad definitiva.

---

## 0. Auditoría: de qué partimos

### 0.1 El modo Origins actual
Son 8 capítulos sobre zonas de la isla, con 3 contadores cada uno («haz 10 movimientos», «sube 3 m»).
No tiene niveles, mecanismos, templos ni historia. **No sirve de base**: se sustituye.
Se conserva el progreso guardado de quien ya lo haya jugado.

### 0.2 Qué existe y se reutiliza

| Sistema | Qué hace hoy | Uso en Origins |
|---|---|---|
| Atleta (`player_controller`) | Correr, saltos, vaults, wall run, trepar, colgarse, barras, voltereta, slide, nadar, mortales y combos | Sin cambios en su física |
| `ParkourPhysics` | Valida saltos, trepadas, wall run y caídas con márgenes de seguridad | Todo salto de Origins pasa por aquí |
| Piezas del Creator | Plataforma móvil, ascensor, péndulo, aspas, rodillo, cinta, prensa, pinchos, lanzallamas, compuerta, plataforma quebradiza, muelle, acelerador, ventilador | Base de los mecanismos |
| Señales del Creator | Pulsador, sensor, temporizador y combinador que encienden otras piezas | Base de los puzles |
| Desafíos | Puntos de control, caídas, cronómetro, estrellas, anillas, viga, bot de pruebas | Pruebas independientes |
| Progresión | Nivel, atributos, habilidades, monedas, gemas, récords, tienda | Recompensas |

### 0.3 Qué NO existe y hay que crear

| Falta | Consecuencia |
|---|---|
| Agarrarse a algo que se mueve | Ni el colgado ni las barras tienen en cuenta el movimiento del objeto. Imprescindible para barras y cornisas móviles |
| Cuerdas, lianas y tirolinas | Estados nuevos del atleta con su animación |
| Raíles de deslizamiento | Estado nuevo |
| Loops, espirales y cañones | El atleta no puede correr cabeza abajo. Se harán como **trayecto guiado** en el que el jugador mantiene el impulso con el ritmo |
| Hielo y barro | Hoy todos los suelos agarran igual |
| Derrumbes, inundación, bolas rodantes, láseres | Secuencias y peligros nuevos |
| Misiones por fases, personajes, diálogos, llaves, reliquias, zonas que se abren | Sistema nuevo |
| Carga por regiones | Hoy la ciudad entera queda en memoria aunque se juegue en otro sitio |

### 0.4 El riesgo principal: la memoria del iPhone
El juego ya ha llegado a recargarse solo en el iPhone. Un archipiélago de siete regiones grandes no cabe
cargado de una vez. Por eso el mundo se diseña **por regiones**: una con todo el detalle y las demás como
siluetas lejanas, y la ciudad se descarga al entrar en Origins. Sin esto resuelto no se construye nada más.

---

## 1. La idea en una página

**Historia.** Los Trazadores fueron un pueblo que no construía caminos: construía recorridos. Su ciudad
flotaba gracias al **Pulso**, una energía que se mantiene viva con el movimiento. Cuando dejaron de
correr, el Pulso se apagó y el archipiélago empezó a caer. Siglos después, el laboratorio M.I.A.S.M.A.
quiso extraer lo que quedaba y rompió el Portal Supremo. El jugador llega a la Plaza y descubre que,
donde corre, las piedras vuelven a encenderse.

Esto justifica todo lo jugable: los templos son pruebas de paso, los mecanismos se activan moviéndose y
cada región restaurada **cambia de verdad** (vuelve el agua, se levantan puentes, se encienden torres).

**Bucle de juego.** Ver algo a lo lejos → buscar cómo llegar → superar el recorrido → entrar → aprender su
mecánica → secuencia final → recompensa que abre otro camino.

**Personajes.**

| Personaje | Dónde | Función |
|---|---|---|
| **Ada**, cartógrafa | Plaza del Origen | Guía. Marca lo descubierto en el mapa |
| **Bruno**, constructor de puentes | Ruinas Olvidadas | Reconstrucciones y atajos |
| **Naia**, trepadora | Bosque y Cumbres | Escalada y rescates |
| **Tao**, corredor del viento | Islas Celestiales | Carreras y velocidad |
| **Iris**, exingeniera de M.I.A.S.M.A. | Laboratorio | Mecanismos y verdad sobre el Portal |
| **El Eco** | Templos | Silueta azul de un Trazador: hace de fantasma y muestra la ruta |

---

## A. Mapa general

![Plano](plano_origins.png)

Medidas en metros. Altura 0 = Plaza del Origen. A sprint el atleta hace 8 m/s: cruzar una región en línea
recta son unos 25 s; por sus recorridos, varios minutos.

| Región | Tamaño | Alturas | Hito visible de lejos | Color |
|---|---|---|---|---|
| 1. Ciudadela del Origen | 200 | −30 a +95 | Torre del Origen con su haz azul | Piedra gris, azul y oro |
| 2. Cumbres Eternas | 200 | 0 a +130 | Pico nevado con observatorio | Blanco y azul hielo |
| 3. Bosque Ancestral | 180 | −45 a +40 | Árbol Madre | Verde y ámbar |
| 4. Islas Celestiales | 8 islotes grandes y otros menores, en 240 | +60 a +150 | Anillos de viento | Blanco, oro y violeta |
| 5. Ruinas Olvidadas | 180 | −40 a +30 | Gran Templo escalonado | Arenisca y rojo |
| 6. Laboratorio M.I.A.S.M.A. | 170 | −55 a +35 | Cristal violeta | Grafito y violeta |
| 7. Portal Supremo | 110 | +10 a +70 | El gran anillo | Oro y azul |

### Los cuatro niveles de altura
- **Inferior:** cuevas, cámaras y trasera de cascadas. Secretos y mazmorras.
- **Intermedio:** plazas, templos y caminos. Misiones y ruta principal.
- **Superior:** torres, puentes altos y tejados. Rutas avanzadas y de velocidad.
- **Extremo:** islotes sueltos y remates. Pruebas legendarias.

**Regla de caída.** Caer de un nivel a otro nunca es solo un castigo: siempre hay un camino de vuelta con algo
que ver. Solo caer al vacío devuelve al último punto de control.

### Conexiones

| Entre | Conexión principal | Alternativa | Se abre con |
|---|---|---|---|
| Ciudadela ↔ Ruinas | Puente roto (se cruza saltando) | Tirolina de vuelta | Abierto |
| Ciudadela ↔ Bosque | Acueducto | Túnel tras la cascada | Abierto |
| Bosque ↔ Ruinas | Raíces gigantes | Cueva del río seco | Aventura de Bruno |
| Bosque ↔ Cumbres | Pared de las lianas | Ascensor de hielo | Fragmento del Bosque |
| Ciudadela ↔ Cumbres | Funicular antiguo | Escalada exterior | Mecanismo de la Torre |
| Cumbres ↔ Celestiales | Salto del cóndor (corriente de aire) | Islotes en cadena | Fragmento de Cumbres |
| Ciudadela ↔ Laboratorio | Viaducto sellado | Conducto de ventilación | Fragmentos de Ruinas y Celestiales |
| Ciudadela ↔ Portal | Escalinata | Desde Celestiales, en caída controlada | Seis fragmentos |

Teletransportes: uno por región, se activa al encontrarlo. El paso entre regiones dura unos segundos de recorrido
(puente, túnel, corriente de aire) y aprovecha ese tramo para cargar la siguiente sin pantalla de carga.
**Por comprobar en el iPhone.**

---

## B. Catálogo de contenido

Primera versión completa. No es un tope: es lo mínimo para considerar una región terminada.

| Por región | Cantidad | Duración |
|---|---|---|
| Misión principal por fases | 1 | 8–12 min |
| Templo o mazmorra | 1 | 6–10 min |
| Aventuras secundarias | 3 | 3–6 min |
| Desafíos repetibles, de tipos distintos | 4 | 30 s–3 min |
| Prueba de maestría | 1 | 1–2 min |
| Descubrimientos y secretos | 5 | — |
| Acontecimiento jugable | 1 | 45–90 s |

### Las diez categorías de nivel y dónde destaca cada una

| Categoría | Región que la enseña | Cómo se reconoce |
|---|---|---|
| Exploración | Bosque | Sin cronómetro, varios caminos |
| Parkour | Ciudadela | Marcas doradas en los bordes |
| Velocidad | Islas Celestiales | Anillos y franjas azules |
| Precisión | Cumbres | Postes con remate blanco |
| Acrobacias | Bosque (claro del Árbol Madre) | Suelo circular y público de luces |
| Escalada | Cumbres y Torre | Presas y cornisas doradas |
| Mecanismos | Ruinas | Placas con símbolo |
| Supervivencia | Laboratorio | Luz violeta que avanza |
| Aventura | Todas (misión principal) | Símbolo de los Trazadores |
| Legendario | Portal | Portada negra y oro |

### Coleccionables: para qué sirve cada uno

| Familia | Cantidad | Finalidad |
|---|---|---|
| Monedas | Marcan la línea buena del recorrido | Tienda |
| Gemas | 1 por desafío superado al máximo | Tienda especial |
| Fragmentos del Pulso | 1 por región | Abren regiones y el Portal |
| Reliquias | 3 por región | Colección en la Plaza, que se va llenando |
| Artefactos | 2 por región | Historia: el Eco enseña un recuerdo |
| Insignias | 1 por maestría | Título y efecto visual |
| Objetos legendarios | 1 por región | Prenda o estela única |

---

## C. Mecánicas

### C.1 Medidas reales del atleta
Calculadas con el validador del juego. Los niveles se diseñan **por debajo** de estos máximos.

| Acción | Máximo de diseño |
|---|---|
| Salto en carrera, al mismo nivel | 3,2 m |
| Salto en carrera, cayendo 1 / 2 / 3 m | 4,1 / 4,8 / 5,3 m |
| Salto de precisión | 1,5 a 3,0 m; subiendo hasta 0,6 m |
| Vault | Obstáculo de 0,3 a 1,35 m |
| Trepar | 1,6 a 2,8 m por cornisa |
| Wall run | Desde 5 m/s; unos 6 m a carrera y 8–9 m a sprint |
| Caída sin rodar / rodando | 3,6 / 7,2 m |
| Barra | A 2,35 m del suelo |

### C.2 Dificultad

| Nivel | Distancia (% del máximo) | Acciones seguidas | Ciclo de mecanismos | Punto de control |
|---|---|---|---|---|
| 1 Introducción | 55 | 2–3 | 5–6 s, uno solo | Cada 15 s |
| 2 Normal | 70 | 4–5 | 4–5 s | Cada 25 s |
| 3 Avanzado | 80 | 6–8 | 3,5–4 s, dos a la vez | Cada 40 s |
| 4 Experto | 90 | 9–12 | 3 s, desfasados | Cada 60 s |
| 5 Legendario | 100 | 13 o más | Todos relacionados | Uno o ninguno |

La distancia crece poco. Lo que sube es la cadena, la lectura del ritmo y el margen de error.

### C.3 Biblioteca de módulos
**L** = listo en el juego · **A** = existe y hay que adaptarlo · **N** = nuevo

| Familia | Módulos |
|---|---|
| Desplazamiento | Muro de wall run L · trepada L · barra L · barandilla L · viga L · columna L · pasamanos A · rampa L · túnel L · red A · cuerda y liana N · tirolina N |
| Mecánicos | Péndulo L · plataforma móvil L · ascensor L · aspa L · rodillo L · prensa L · compuerta L · cinta L · puente extensible A · columna telescópica A · plataforma giratoria N · barra móvil N · engranaje N |
| Velocidad | Muelle L · acelerador L · ventilador L · anillo propulsor A · curva peraltada A · corriente de viento A · raíl N · loop, espiral y cañón guiados N |
| Precisión | Poste L · pasarela L · plataforma que desaparece L · diana de aterrizaje A |
| Peligro | Pinchos L · fuego L · suelo que se hunde L · rayo de energía A · muro que se cierra A · bola rodante N · roca que cae N |
| Ambiente | Cascada A · agua L · viento A · hielo y barro N · tronco y raíz A · derrumbe N · inundación N |

Cada módulo se define una vez con su función y toma el aspecto de la región. Una plataforma móvil es una losa
con contrapesos en Ruinas, un tronco colgado en el Bosque y una cápsula sobre raíl en el Laboratorio.
**Nada se mueve sin que se vea qué lo mueve.**

### C.4 Reglas para combinar
1. **Enseñar, complicar, mezclar, sorprender.** Cada mecánica aparece primero sin peligro, luego con riesgo, luego
   con otra y al final de una forma inesperada.
2. **La salida de un obstáculo es la entrada del siguiente.** Se diseña la velocidad y la dirección con que se llega.
3. **Máximo tres mecánicas a la vez**, y solo una nueva por nivel.
4. **Nunca dos veces la misma secuencia de tres módulos** en una región. Lo comprueba una prueba automática.
5. **Descanso tras cada pico**: una vista, un secreto o un diálogo corto.
6. **Se ve antes de saltar**: desde cada apoyo se distingue el siguiente en la pantalla del móvil.

### C.5 Relaciones entre módulos

| Combinación | Qué ocurre |
|---|---|
| Placa + compuerta con tiempo | Abrir y llegar antes de que cierre |
| Péndulo + wall run | El péndulo tapa la pared a ratos: hay que entrar a tiempo |
| Barra móvil + prensa | La barra solo se alcanza con la prensa arriba |
| Agua + ventilador | El agua sube y convierte el fondo en plataforma |
| Bola rodante + suelo quebradizo | La bola abre el atajo que tú no podías abrir |
| Viento + salto | Alarga el salto a favor y lo acorta en contra |

---

## D. Misiones

### D.1 Cómo funcionan
Una misión es una lista de **fases**, y cada fase tiene objetivos que el juego comprueba solo.

- **Objetivos:** llegar, activar, recoger, encadenar sin tocar el suelo, escapar a tiempo, hacer un movimiento
  concreto, aterrizar en diana, hablar, descubrir.
- **Al terminar una fase** puede cambiar el mundo: abrir, derrumbar, inundar, encender, mover la cámara o hablar un personaje.
- **Guardado** al cerrar cada fase: salir no obliga a repetirlo todo.
- **Orientación:** un haz de luz del Pulso sobre el destino, sin flecha permanente. El mapa solo muestra lo descubierto.

### D.2 Las siete misiones principales

| # | Misión | Región | Mecánica principal | Momento culminante | Qué cambia después |
|---|---|---|---|---|---|
| 1 | El corazón de la Ciudadela | Ciudadela | Plataformas móviles | Subir por dentro de la torre mientras se enciende | Haz azul encendido y funicular en marcha |
| 2 | El Templo de los Siete Sellos | Ruinas | Placas y puertas con tiempo | Huida con el templo derrumbándose | Vuelve el río y se levanta el puente |
| 3 | La raíz que respira | Bosque | Lianas y agua que sube | Subir por el Árbol Madre por delante de la inundación | El Bosque florece y se abre la pared de lianas |
| 4 | El observatorio helado | Cumbres | Hielo y escalada | Avalancha a la espalda | Se despeja el cielo y se ven todas las islas |
| 5 | Donde nace el viento | Celestiales | Corrientes y velocidad | Carrera entre islotes que se desprenden | Los anillos de viento quedan activos |
| 6 | Protocolo M.I.A.S.M.A. | Laboratorio | Gravedad y rayos de energía | Fuga con el reactor cerrando sectores | Se apaga el violeta y se enciende la escalinata del Portal |
| 7 | El último trazo | Portal | Todas | Recorrido que se construye bajo los pies | Final y modo legendario |

### D.3 Misión 2 en detalle: EL TEMPLO DE LOS SIETE SELLOS
> **Sustituido por [RUINAS_OLVIDADAS.md](RUINAS_OLVIDADAS.md)**, el diseño detallado y ampliado de la región. Lo de abajo queda como idea original.

Es la primera que se construiría. Duración prevista: 10–12 min. Dificultad 2 → 4.

**Por qué se activa.** Bruno no puede reparar el puente: la piedra que lo sostenía se movía con el agua, y el agua se
detuvo cuando se cerró el Templo.

**Fase 1 · Descubrimiento (1–2 min).** Se llega cruzando el puente roto: saltos de 2,0 a 2,6 m con trozos que ceden
al pisarlos. El Templo se ve desde el primer momento, pero la puerta está enterrada. Tres inscripciones enseñan la regla:
*cada sello responde a un movimiento*.

**Fase 2 · Acceso (1–2 min).** Dos formas de entrar:
- Fachada: tres cornisas de 2,4 m, wall run de 6 m y barra.
- Grieta lateral escondida tras un tapiz, por un túnel bajo: slide y vaults. Lleva además a una reliquia.

**Fase 3 · Los sellos (4–5 min).** Una sala central con siete puertas; se hacen en el orden que se quiera dentro de cada grupo.

| Sello | Sala | Qué enseña o exige | Dif. |
|---|---|---|---|
| 1 Salto | Columnas sobre arena | Precisión de 1,8 a 2,4 m | 2 |
| 2 Peso | Placas y compuertas | Pisar la placa y llegar en 6 s | 2 |
| 3 Pared | Galería inclinada | Wall run doble entre pinchos | 3 |
| 4 Péndulo | Nave de las hachas | Cruzar una viga entre tres péndulos | 3 |
| 5 Vuelo | Pozo de barras | Tres barras a distinta altura y caída con voltereta | 3 |
| 6 Altura | Sala vertical | 18 m de subida con losas en contrapeso | 3 |
| 7 Trazo | Todas las anteriores | 10 acciones sin tocar el suelo | 4 |

Cada sello enciende un canal de luz en el suelo de la sala central: el progreso se ve, no se lee.
Tres salas tienen ruta avanzada y dos esconden reliquia.

**Fase 4 · Cámara principal (1 min).** El Fragmento está en un pedestal. Calma, música baja y el recuerdo del Eco.

**Fase 5 · El derrumbe (70–90 s).** Al cogerlo, el Templo cede. Mismo edificio, **camino nuevo**: el suelo de la sala central
cae y obliga a salir por arriba. Columnas que se tumban y hacen de puente, losas que duran un segundo y una bola que
abre el muro. Tres puntos de control. El derrumbe espera al jugador si se retrasa mucho, para que haya tensión sin injusticia.

**Fase 6 · Recompensa.** Vuelve el agua: el río seco se llena, la cascada tapa la entrada antigua y abre la Cueva del río.
Bruno levanta el puente. Fragmento del Pulso, 400 monedas y la capa del Trazador.

**Motivo para volver.** Contrarreloj del derrumbe, tres reliquias y ruta sin caídas.

### D.4 Misión 1 en detalle: EL CORAZÓN DE LA CIUDADELA
Duración 8–10 min. Dificultad 1 → 3. Es la que enseña el juego.

1. **La Plaza.** Ada pide revisar la Torre. El primer trayecto enseña vault, precisión y wall run sin peligro.
2. **Entrada alternativa.** La puerta principal está bloqueada; se entra por el acueducto superior.
3. **Escalada exterior.** 35 m en espiral, con dos descansos con vistas a las otras regiones.
4. **Cámaras mecánicas.** Tres mecanismos en tres alas: engranajes, contrapesos y ascensores.
5. **El pozo.** Plataformas móviles que se encienden según se sube.
6. **El núcleo.** Restaurar la energía con una cadena de cinco movimientos.
7. **Consecuencia.** El haz se enciende y se ve desde todo el archipiélago. Arranca el funicular.

### D.5 Templos y mazmorras

| Región | Mazmorra | Mecánica propia | Ritmo |
|---|---|---|---|
| Ciudadela | Los Archivos sumergidos | Subir y bajar el nivel del agua | Puzle tranquilo |
| Cumbres | La Mina del eco | Oscuridad y luz que dura poco | Tenso |
| Bosque | El Santuario hueco | Raíces que crecen al hacer acrobacias | Creativo |
| Celestiales | La Cámara del viento | Columnas de aire que cambian de sentido | Rápido y vertical |
| Ruinas | Las Catacumbas del río | Se abre al volver el agua; corriente | Exploración |
| Laboratorio | Sector Cero | Gravedad reducida por salas | Raro y sorprendente |
| Portal | El Reverso | Salas de otras regiones transformadas | Examen final |

### D.6 Aventuras secundarias

| Región | Aventuras |
|---|---|
| Ciudadela | *Relojes parados*: devolver la hora a tres torres · *El tejado de Ada*: recuperar mapas volados por los tejados · *La puerta sin plaza*: entrada oculta |
| Cumbres | *La expedición perdida*: seguir banderas hasta un refugio · *Campanas de hielo*: tocarlas en orden sin parar · *El nido*: cima sin cuerda |
| Bosque | *Semillas de luz*: llevarlas antes de que se apaguen · *El guardián dormido*: cruzar una criatura de piedra que respira · *Río arriba*: seguir el agua a su origen |
| Celestiales | *La carrera de Tao* · *La isla a la deriva*: abordarla en marcha · *Correo del viento*: entregas por corrientes |
| Ruinas | *El puente de Bruno*: colocar tres piedras · *La ciudad bajo la arena* · *Reliquia robada*: persecución por tejados |
| Laboratorio | *El diario de Iris* · *Contención*: cerrar fugas contra el tiempo · *Prototipo 7*: seguir a un dron |
| Portal | *Ecos*: carreras contra los siete Trazadores |

### D.7 Desafíos y maestrías

| Región | Cuatro desafíos | Maestría |
|---|---|---|
| Ciudadela | Circuito de tejados · Contrarreloj del acueducto · Torre exprés · Precisión de la Plaza | Cadena de 12 sin parar |
| Cumbres | Pared norte · Descenso helado · Postes del abismo · Supervivencia en la ventisca | Subir la pared sin soltarse |
| Bosque | Acrobacias en el claro · Ruta de lianas · Troncos rodantes · Carrera de copas | Ruta sin tocar el suelo |
| Celestiales | Anillos de viento · Gran espiral · Aterrizajes en diana · Slalom aéreo | Diez aterrizajes perfectos |
| Ruinas | Derrumbe contrarreloj · Placas en cadena · Bola rodante · Tejados de arenisca | Los siete sellos sin fallar |
| Laboratorio | Rayos · Gravedad cero · Cintas y prensas · Huida violeta | Sector sin alarmas |
| Portal | Cuatro pruebas legendarias rotativas | El trazo perfecto |

### D.8 Rutas de cada gran circuito
Principal (señalizada), avanzada (más corta y precisa), secreta (con reliquia) y de velocidad (sin cortes). Se cruzan al menos
en dos puntos, para poder cambiar sobre la marcha. Una ruta avanzada debe ahorrar tiempo de verdad: se mide con el bot.

---

## E. Progresión

- **Orden:** Ciudadela → Ruinas y Bosque (a elegir) → Cumbres → Celestiales → Laboratorio → Portal.
- **Lo que abre caminos es del mundo**, no una pantalla: el agua, un puente, el viento.
- **Los movimientos del atleta no se bloquean.** Quien ya domina el juego puede usarlos todos desde el principio.
- **Motivos para volver:** el agua, el viento y el hielo cambian regiones ya visitadas y descubren entradas nuevas.
- **Porcentaje por región:** misión 30 %, mazmorra 20 %, aventuras 20 %, desafíos 15 %, reliquias y secretos 15 %.
- **Mapa:** la imagen de referencia pasa a ser el mapa de Origins, con nieblas sobre lo no descubierto y el porcentaje real.

---

## F. Plan de construcción

### F.1 Orden

| Paso | Contenido | Se da por bueno cuando… |
|---|---|---|
| 0 | Descargar la ciudad al entrar en Origins y cargar una región | La memoria en Origins no supera la de jugar en la ciudad; el iPhone no se recarga en 10 min |
| 1 | Misiones por fases, guardado, objetivos y consecuencias | Una misión de prueba se empieza, se deja a medias y se termina |
| 2 | Módulos nuevos para Ruinas: agarre a objetos móviles, losa con contrapeso, columna que cae, bola, derrumbe | Cada uno, solo y combinado, superado por el bot |
| 3 | **Ruinas Olvidadas con calidad definitiva** y el Templo de los Siete Sellos entero | Probado de principio a fin y aprobado por ti |
| 4 | Resto de Ruinas: aventuras, desafíos, secretos | Región al 100 % alcanzable |
| 5 | Ciudadela, Bosque, Cumbres, Celestiales, Laboratorio, Portal | Una a una, cada una aprobada antes de la siguiente |
| 6 | Mapa, colección en la Plaza, legendarias | — |

**Por qué Ruinas primero.** Es la que más aprovecha lo que ya funciona (placas, compuertas, péndulos, pinchos, suelos que
ceden), incluye templo, acontecimiento y cambio del mundo, y su arenisca pesa menos para el móvil que un bosque o una torre de 95 m.

### F.2 Límites técnicos de cada región
Objetivos de partida, **pendientes de medir en el iPhone**:
- Una región con detalle y las demás como siluetas.
- Piezas fijas fusionadas por zonas; solo se mueve lo que está cerca.
- Máximo 12 mecanismos activos a la vez alrededor del jugador.
- Interiores separados: dentro de un templo no se dibuja el exterior.

### F.3 Cómo se comprueba
1. **Validador:** ningún salto, trepada o wall run por encima de la tabla C.1 según su dificultad.
2. **Bot con el atleta real:** completa cada ruta y mide su tiempo.
3. **Misiones:** inicio, cada fase, abandono y reanudación, final, recompensa única y desbloqueo.
4. **Sin callejones:** desde cualquier apoyo se puede seguir o volver.
5. **Variedad:** ninguna secuencia de tres módulos repetida en la región.
6. **Capturas** aérea, lateral y de jugador, revisadas antes de enseñarlas.
7. **iPhone:** lo pruebas tú. Sin eso, la región queda como «pendiente de validación en dispositivo».

### F.4 Qué no se promete
- Las piezas son geometría propia del juego: se busca la composición, el color y la riqueza de la imagen, no el detalle de
  una ilustración.
- Voces: los personajes hablan con texto.
- Loops y espirales serán trayectos guiados.
- «Muchas horas» llega sumando regiones terminadas, no con la primera.
