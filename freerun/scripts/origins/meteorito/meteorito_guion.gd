class_name MeteoritoGuion
## Lo que se dicen Máximo y Sebastián en «La caída de la tarde»: la carrera a la antena, la charla arriba, el meteorito, el cráter
## y la huida a casa.

const TEXTO := """
@ p_01 | escena | Prólogo | la voz de Sebas sobre la carrera
SEBASTIÁN: Ese que corre por donde no hay calle es Máximo.
@ p_02 | escena | Prólogo | los dos por el terrado
SEBASTIÁN: Lleva ganándome desde marzo. Yo digo que le dejo.
@ p_03 | escena | Prólogo | el de detrás
SEBASTIÁN: Y el de detrás, el de la rodilla que suena, soy yo.
@ p_04 | escena | Prólogo | mirando al cielo
SEBASTIÁN: Tengo un piso de cuarenta metros, una perra negra que manda más que yo y la manía de mirar al cielo.
SEBASTIÁN: Siempre he pensado que ahí arriba tenía que haber algo más.
SEBASTIÁN: Esa tarde dejó de ser una manía.
@ k_01 | escena | Los de siempre | azoteas de Barcelona, última hora de la tarde
SEBASTIÁN (sonrisa): ¡El último en llegar a la antena paga la cena!
MÁXIMO: ¡Llevas pagando la cena desde marzo, Sebas!
SEBASTIÁN: ¡Porque te dejo ganar! ¡Es una inversión a largo plazo!
MÁXIMO: ¿Una inversión en qué?
SEBASTIÁN: ¡En que un día te confíes y te comas una chimenea!
@ k_02 | escena | En marcha | aprendiendo a correr, saltar y pasar obstáculos
SEBASTIÁN: Ojo con el murete, que ayer llovió y resbala.
MÁXIMO: Lo he visto. Lo he visto antes que tú. Lo he visto desde que nací.
SEBASTIÁN: Tengo treinta y dos años, Máximo. A mi edad la gente tiene hipoteca. Yo tengo una rodilla que hace ruido.
MÁXIMO: Suena a bolsa de patatas. Cuando saltas detrás de mí, no necesito mirar para saber dónde estás.
SEBASTIÁN: Es para avisar a los vecinos. Soy considerado.
@ k_03 | escena | La antena | sentados en lo más alto
SEBASTIÁN: ¿Tú crees que vamos a estar haciendo esto con cincuenta años?
MÁXIMO: Tú con bastón. Pero sí.
SEBASTIÁN: Hablo en serio. A veces pienso que tiene que haber algo más. No sé qué. Algo que no quepa en un piso de cuarenta metros.
MÁXIMO: Tienes una terraza.
SEBASTIÁN: Tengo un balcón en el que solo cabe una silla. Y la silla está ocupada por otra silla.
MÁXIMO: Sebas, son las nueve de la noche, hace buena temperatura y hoy pagas tú. ¿Qué más quieres?
@ k_03b | escena | La estrella | mirando al cielo desde la antena
SEBASTIÁN (pensativo): No lo sé. Mira, una estrella fugaz.
MÁXIMO: Pide algo.
SEBASTIÁN: Máximo… las estrellas fugaces pasan. Esa viene.
@ k_04 | escena | El meteorito | la primera carrera de verdad
MÁXIMO: ¡Al suelo!
SEBASTIÁN (sorpresa): ¡Ha caído en la obra! ¡En el solar de detrás del mercado!
MÁXIMO: ¿Estás bien?
SEBASTIÁN: ¡Estoy perfectamente! ¿Adónde vas?
MÁXIMO: ¿Tú adónde crees?
SEBASTIÁN: ¡Podría haber radiación! ¡O gas! ¡O un cráter enorme!
MÁXIMO: ¡Pues eso! ¡Un cráter enorme!
SEBASTIÁN (tenso): ¡Espérame, que la rodilla no ha calentado!
@ k_05 | escena | El cráter | bajando al agujero
MÁXIMO: No quema. El suelo está helado.
SEBASTIÁN: Eso no es una piedra. Las piedras no tienen esquinas.
MÁXIMO: Es un cubo.
SEBASTIÁN (sorpresa): Es un cubo escrito. Por todas partes. Mira, mira esto, los signos están por dentro de la piedra, no por fuera.
MÁXIMO: Debajo hay algo más. Está envuelto en una tela que pesa muchísimo.
SEBASTIÁN: Un libro. Máximo, es un libro. ¿Quién manda un libro desde el cielo?
MÁXIMO: Alguien que quiere que lo leas. O alguien que no quería que lo leyeran allí.
MÁXIMO: Ni se te ocurra.
SEBASTIÁN: Solo esta noche.
MÁXIMO: Sebas.
SEBASTIÁN: Solo para verlo con buena luz.
@ k_06 | escena | A casa | huida por los tejados antes de que llegue la policía
MÁXIMO: Hemos robado un meteorito.
SEBASTIÁN: No es robar. No tiene dueño.
MÁXIMO: ¡Tiene un libro dentro! ¡Las cosas que llevan un libro dentro tienen dueño!
SEBASTIÁN: ¿Pesa mucho? Es que lo llevo yo y no me quejo, para que lo valores.
MÁXIMO: Te está brillando la espalda. Pareces una nevera abierta.
SEBASTIÁN (tenso): ¡Tápame! ¡Ponte detrás de mí y tápame!
"""

static func texto() -> String:
	return "" if OS.get_environment("FR_SIN_FRASES") == "1" else TEXTO      # las pruebas también la juegan muda
