class_name SigiloGuion
## Lo que se dicen Máximo y Sebastián en «No hagas ruido», y lo que se les oye a los saqueadores.

const TEXTO := """
@ k_19 | escena | Luces en la calle | llegan los saqueadores
MÁXIMO: Dime que eso es un helicóptero.
SEBASTIÁN: Los helicópteros no aparcan en vertical en un quinto.
MÁXIMO: ¿Cuántos hay?
SEBASTIÁN: Tres naves. No. Cuatro. Están bajando rayos de luz a las azoteas. Buscan algo.
MÁXIMO: Sebas, el cubo sigue brillando.
SEBASTIÁN (tenso): Lo estoy envolviendo en una manta. Lo estoy envolviendo en dos mantas.
SAQUEADOR: Señal localizada. Quinto piso. Entrad y no rompáis nada que se pueda vender.
@ k_20 | radio | Por el patio de luces | empieza el sigilo
SEBASTIÁN: Por la escalera no. Suben por la escalera. Uno se ha parado a mirar un paragüero.
MÁXIMO: Por el patio de luces. Tendederos, tuberías y abajo.
SEBASTIÁN: Es el tendedero de la señora del tercero. Si le tiro las sábanas otra vez, no va a hacer falta que vengan alienígenas a matarme.
MÁXIMO: Calla. Encima de nosotros. No respires.
SEBASTIÁN: …
MÁXIMO: Ya. Ahora sí.
@ k_21 | radio | El rastreador | esconderse de la luz que busca
SEBASTIÁN: Ese aparato rastrea calor. Cuando pasa por algo caliente, pita.
MÁXIMO: ¿Cómo lo sabes?
SEBASTIÁN: Porque ha pitado con la panadería, con un gato y con un señor que fumaba en un balcón.
MÁXIMO: Entonces nos pegamos a lo que ya esté caliente. Los motores de los aires. Las rejillas del metro.
SEBASTIÁN (sonrisa): Eso ha sido muy listo.
MÁXIMO: No pongas esa cara de sorpresa.
@ k_22 | escena | Lo que buscan | escuchando a dos saqueadores
SAQUEADOR: Todo este viaje por un cubo. ¿Seguro que vale tanto?
OTRO SAQUEADOR: Vale más que la nave, que tú y que este planeta entero. Hay quien pagaría un sistema solar por él.
SAQUEADOR: ¿Quién?
OTRO SAQUEADOR: No digas ese nombre en voz alta. Cógelo, lo vendemos y no preguntamos para qué lo quiere.
SEBASTIÁN: Máximo, ¿has oído?
MÁXIMO: He oído que estamos llevando un sistema solar en una mochila de los chinos.
@ k_23 | radio | El otro lado del mapa | camino de las alcantarillas
SEBASTIÁN: Conozco un sitio. La entrada vieja de las alcantarillas, detrás de la estación. Está en la otra punta.
MÁXIMO: ¿Y por qué conoces tú una alcantarilla?
SEBASTIÁN: Me caí dentro con diecinueve años. Prefiero no hablar de eso.
MÁXIMO: Vas a hablar de eso.
SEBASTIÁN: Si salimos vivos.
MÁXIMO: Acabas de darme una razón para salir vivo.
@ k_24 | radio | Casi | a un paso de la reja
MÁXIMO: Tres. Uno mirando hacia aquí y dos de espaldas.
SEBASTIÁN (tenso): No hay por dónde pasar.
MÁXIMO: Por abajo no. ¿Ves la cornisa?
SEBASTIÁN (tenso): Veo una cosa de diez centímetros que tú llamas cornisa.
MÁXIMO: Cuando pase el autobús. El ruido nos tapa. Tres, dos…
SEBASTIÁN (tenso): ¡No cuentes, que me pongo nervioso!
"""

static func texto() -> String:
	return "" if OS.get_environment("FR_SIN_FRASES") == "1" else TEXTO      # las pruebas también la juegan muda
