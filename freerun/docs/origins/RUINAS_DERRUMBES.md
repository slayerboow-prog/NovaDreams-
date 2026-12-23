# RUINAS OLVIDADAS · FÍSICAS, DESTRUCCIÓN Y ANIMACIÓN

Norma para todo lo que se rompe o se mueve en Origins. **Hoy están hechos el puente y las columnas, y solo en la muestra**; el resto de la tabla es diseño pendiente.

## Cómo cae una estructura

1. **Tensión.** Crujidos secos; con cada uno se abren las juntas, crecen las grietas y cae polvo. Todavía se pisa.
2. **Rotura.** Los tramos se sueltan uno a uno, en un orden fijo.
3. **Impacto.** Golpe, polvo, esquirlas y sacudida según la masa, la velocidad y la distancia.
4. **Reposo.** Cada piedra rebota, rueda y resbala hasta pararse sola. Nunca se bloquea en marcha: solo es suelo firme cuando lleva 40 fotogramas por debajo de 0,05 m/s o el motor la da por dormida. Si otra le cae encima, vuelve a moverse, y también las que se apoyaban en ella.
5. **Segundo fallo.** Si un bloque queda encajado en alto entre dos pilas, cruje, pierde agarre y resbala hasta el suelo.

## Reglas de seguridad

- Lo que se pisa depende del reloj de la rotura, no de la simulación.
- Una piedra grande que alcanza al personaje lo aparta y le quita algo de vida, siempre con aviso antes (polvo, crujido y sombra) y nunca de forma mortal con un solo golpe.
- Una piedra no pasa a ser suelo si el personaje está dentro de ella.
- Bajo cualquier derrumbe tiene que haber una salida a pie.

## Reglas de rendimiento

- La estructura entera se dibuja en pocas mallas; los trozos solo existen mientras se rompe.
- Con todo parado y el jugador a más de 14 m, los restos se funden otra vez en pocas mallas.
- A más de 45 m: menos polvo y sin piedras sueltas.

## Comportamiento de cada elemento

| Elemento | Cómo se mueve | Técnica | Estado |
|---|---|---|---|
| Puente de piedra | Cede tramo a tramo; las pilas vuelcan al final | Física real | **Hecho en la muestra** |
| Columna que hace de puente | Se machaca la base, vuelca despacio y acelera, golpea la otra orilla, bota una vez y el capitel salta | Vuelco calculado por reloj; capitel con física | **Hecha en la muestra** (nº 22) |
| Columna que se parte | Vuelca, se abre por las juntas y los tambores ruedan | Vuelco y física real | **Hecha en la muestra** |
| Muro | Grietas desde un punto; cae por paños y luego por sillares | Física real | Pendiente |
| Escalera | Peldaños en cadena, de abajo arriba | Física real, reloj fijo | Pendiente |
| Plataforma móvil | Arranca y frena con inercia; tiembla antes de fallar | Animación por reloj | Pendiente |
| Roca rodante | Rueda por la pendiente y salta en los baches | Trayectoria grabada de la física, siempre igual | Pendiente |
| Estatua | Pierde brazos y cabeza antes de vencerse | Vuelco preparado y física | Pendiente |
| Cadena | Se tensa, vibra y salta un eslabón; da un latigazo | Articulaciones cerca, animación lejos | Pendiente |
| Puerta monumental | Arranca con un tirón, arrastra polvo y se asienta con un golpe | Animación | Pendiente |
| Mecanismo gigante | Diente a diente; al bloquearse rebota | Animación por reloj | Pendiente |
| Puente colgante | Oscila con las pisadas; se rompe cable a cable | Articulaciones | Pendiente |
| Escombros de gran altura | Aviso con polvo y sombra; caen y se parten | Física real | Pendiente |

## Pruebas obligatorias por destrucción

1. Se rompe entera y en orden. 2. Los trozos no se hunden ni quedan flotando. 3. No hay saltos visuales ni frenazos. 4. El personaje cruza, cae y sale. 5. Dos partidas dan el mismo resultado. 6. Rendimiento medido en un iPhone.

`tests/muestra_ruinas/juego.tscn` con `--solo=derrumbe` y `--solo=seguro --caso=foso|parado` comprueba de la 1 a la 5 en el puente, y `--solo=columna` (con `--bajo` para quedarse donde cae) en las columnas. La 3 se confirma además viendo el vídeo. **La 6 está sin medir.**
