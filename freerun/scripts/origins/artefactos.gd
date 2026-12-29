class_name Artefactos
extends RefCounted
## ARTEFACTOS DE LOS ANCESTRALES. Se investiga un lugar (muro, escultura, libro, santuario), se aprende qué fue y en el altar se
## entregan Precursores a cambio de su poder. Aquí están el catálogo, los textos y lo que lleva la partida.
## Los poderes solo valen en la aventura; en los demás modos queda lo que se ve (la estela y el suelo que se quiebra).
## (La historia es una propuesta pendiente de que Sebastián la apruebe.)

const CLAVE := "artefactos"
const ORDEN := ["brasa", "talon", "manos", "monte", "bronce", "alas"]

## id -> nombre, precio en Precursores, texto que hay que encontrar, qué hace, cómo se usa
const CAT := {
	"brasa": {"n": "BRASA DEL ORIGEN", "p": 3, "texto": "paso", "que": "Tu arranque deja una estela de luz que alumbra todo por donde pasas.", "uso": "Sale sola al arrancar y al cambiar de sentido."},
	"talon": {"n": "TALÓN DEL TRUENO", "p": 3, "texto": "escape", "que": "El primer paso quiebra el suelo y te lanza a toda velocidad.", "uso": "Sale solo al arrancar corriendo desde parado."},
	"manos": {"n": "MANOS DE PIEDRA", "p": 5, "texto": "medidas", "que": "La pared te reconoce: trepas mucho más rápido.", "uso": "Trepa como siempre."},
	"monte": {"n": "PESO DE LA MONTAÑA", "p": 5, "texto": "columna", "que": "Caes desde muy alto con las manos en tierra, y es el suelo el que cede.", "uso": "Cae de pie desde lo alto."},
	"bronce": {"n": "BRONCE DEL COLOSO", "p": 6, "texto": "colosos", "que": "Tobilleras que te devuelven el paso: saltas casi el doble de alto.", "uso": "Tus saltos normales suben más."},
	"alas": {"n": "SANDALIAS ALADAS", "p": 8, "texto": "aire", "que": "Alas en los tobillos: planeas y llegas mucho más lejos.", "uso": "En el aire, vuelve a pulsar SALTO y mantenlo."}}

## id -> dónde está, clase, título, lo que está escrito, página del códice, la conversación por radio (Sebastián está en la Tierra, con sus
## libros; tú le enseñas lo que hallas), lo que puedes contestarle y, si es algo que se le lleva, cómo se llama
const TEXTOS := {
	"paso": {"donde": "Al empezar, en el Campo de Pilares", "clase": "MURO", "t": "EL PRIMER PASO",
		"dice": ["«Antes de todo no había oscuridad. Había quietud, que es peor: la oscuridad, al menos, espera.»",
			"«Uno de nosotros dio un paso. Todavía no ha terminado de darlo. Vosotros lo llamáis universo.»"],
		"nota": "Los Ancestrales no hablan de una explosión ni de un milagro. Hablan de un paso. En su escritura, «existir» y «avanzar» son el mismo signo, y no hay ninguno que signifique «parar»: donde debería estar, la piedra se queda lisa. Lo que se mueve deja rastro, y ese rastro tarda en apagarse. A eso lo llaman luz.",
		"charla": [["TÚ", "«Sebas, mira lo que he encontrado. Un muro entero escrito, y ni un solo dios tallado.»"], ["SEBASTIÁN", "«Espera. Ese disco lo tengo delante ahora mismo. Página catorce. Yo pensaba que era un calendario.»"], ["SEBASTIÁN", "«Quien lo copió dejó una nota al margen: “no cuenta los días que pasan, cuenta lo que falta”.»"]],
		"op": [["¿Lo que falta para qué?", "«No lo pone. La frase se corta ahí. Y la tinta de esa última palabra está corrida, como si le temblara la mano.»"], ["¿Quién lo copió?", "«Nadie quiso firmarlo. En un libro así, eso no es un olvido. Es una advertencia.»"]]},
	"medidas": {"donde": "Entre los muros del Palacio", "clase": "LIBRO", "t": "EL CUADERNO DE MEDIDAS",
		"dice": ["«Medida primera: nada sube sin que algo baje. Segunda: nada se mueve gratis. Tercera: la cuenta siempre cierra.»",
			"«Medida cuarta, tachada: la cuenta no cierra. Falta muy poco. Falta siempre lo mismo.»"],
		"nota": "Es el cuaderno de una sola mano, y no estaba hecho para enseñarse. Quien lo escribió medía el impulso de cada cosa: cuánto cuesta subir una piedra, cuánto devuelve al caer. Durante páginas y páginas todo cuadra. Al final hay una resta que no da cero, repetida hasta gastar la hoja. En los muros del Templo se lee que la cuenta es perfecta. El cuaderno dice lo contrario, y está escrito antes.",
		"charla": [["TÚ", "«Un cuaderno, Sebas. Escrito a mano y con rabia. Hay una línea tachada hasta romper la hoja.»"], ["SEBASTIÁN", "«¿La cuarta? Dime que es la cuarta.»"], ["TÚ", "«La cuarta.»"], ["SEBASTIÁN", "«En mi libro esa página está arrancada. Llevo semanas preguntándome quién se llevó una hoja y dejó las otras. Cuando puedas, tráemelo. Necesito ver la letra.»"]],
		"op": [["Te lo llevo. No lo abras a solas.", "«Tarde para eso. Llevo noches sin cerrar el otro.»"], ["¿Y si la arrancaron para protegernos?", "«Entonces alguien decidió por nosotros. Eso me quita más el sueño que la cuenta.»"]],
		"trae": "CUADERNO"},
	"colosos": {"donde": "A los pies de los Colosos", "clase": "ESCULTURA", "t": "LOS QUE SOSTIENEN",
		"dice": ["«No son reyes ni dioses. Son contrapesos.»",
			"«Aquí alguien saltó más alto que nadie. Hubo que levantar todo esto para que el mundo no se inclinara.»"],
		"nota": "Todos los que han pasado por aquí creyeron que los colosos eran retratos. Son una corrección. Si nada sube sin que algo baje, un salto descomunal deja el mundo desnivelado, y los Ancestrales lo equilibraron con piedra. En la base hay grabada una sola medida: la de ese salto. No pone quién lo dio. El nombre está picado a golpes de cincel.",
		"charla": [["TÚ", "«Quedan dos pies de bronce. Lo demás lo arrancaron, y picaron el nombre letra por letra.»"], ["SEBASTIÁN", "«En mis libros salen como reyes caídos. Todos se copiaron unos a otros. Si eran contrapesos, llevamos siglos arrodillándonos ante una balanza.»"], ["SEBASTIÁN", "«Y otra cosa. Nadie se toma tanto trabajo en borrar a un muerto.»"]],
		"op": [["¿Crees que sigue vivo?", "«Creo que ellos lo creían. Con eso basta para coger un cincel.»"], ["Quizá se avergonzaban de él.", "«O de lo que le hicieron. La culpa también borra nombres. Mejor que el odio, incluso.»"]]},
	"aire": {"donde": "En el centro del Anfiteatro", "clase": "SANTUARIO", "t": "LA ESCUELA DEL AIRE",
		"dice": ["«Aquí no se enseñaba a volar. Se enseñaba a deberle tiempo a la caída.»",
			"«Todo el que salta pide prestado. Devuélvelo despacio.»"],
		"nota": "Las gradas no miran a un escenario: miran al vacío que hay encima. Se sentaban a contar cuánto tardaba cada aprendiz en caer, y el mejor no era el que llegaba más lejos, sino el que caía sin gastar de más. Cosían alas de bronce a las sandalias. No levantaban a nadie. Solo convencían al aire de tener un poco de paciencia.",
		"charla": [["TÚ", "«No es un teatro. Es una escuela. Enseñaban a caer.»"], ["SEBASTIÁN", "«…Entonces no son edades.»"], ["TÚ", "«¿El qué?»"], ["SEBASTIÁN", "«Tengo una lista de nombres con un número al lado. Los números son pequeñísimos. Creí que era un registro de niños muertos. Son tiempos de caída.»"], ["SEBASTIÁN", "«El último nombre no tiene número.»"]],
		"op": [["¿No lo apuntaron?", "«Apuntaban hasta el polvo. Si no hay número, es que no lo hubo.»"], ["Entonces no llegó a caer.", "«He leído esa línea cien veces y no me había atrevido a decirlo en voz alta.»"]]},
	"escape": {"donde": "En el Foro, cerca de los Guardianes", "clase": "MURO", "t": "LO QUE HACE LA GEMA",
		"dice": ["«La Gema no da fuerza. Reparte la que hay, golpe a golpe, como la pieza que deja avanzar un reloj sin dejarlo correr.»",
			"«Quítala, y todo lo que tenía que ocurrir ocurrirá a la vez.»"],
		"nota": "En un reloj hay una pieza diminuta que frena la cuerda y la suelta diente a diente. Sin ella, la cuerda se vaciaría de golpe. Eso es la Gema: no hay otra, y no es un arma ni un tesoro. Mientras late, hay un antes y un después, y las cosas se equilibran. Si alguien la usara para sí, no ganaría poder. Le quitaría el turno a todo lo demás.",
		"charla": [["TÚ", "«Habla de la Gema, Sebas. Y no dice que dé poder.»"], ["SEBASTIÁN", "«Era lo que me temía. Todos los que escribieron sobre ella la llaman arma. Ninguno la había visto.»"], ["SEBASTIÁN", "«No es la espada. Es el freno. Y al que quita un freno nunca lo ves venir, porque al principio parece que todo va mejor.»"]],
		"op": [["¿Y si quien la busca no lo sabe?", "«Entonces es peligroso. Si lo sabe y la busca igual, prefiero no terminar la frase.»"], ["Alguien la está guardando.", "«Eso quiero pensar. Pero en ningún libro dice que se lo preguntaran.»"]]},
	"columna": {"donde": "Junto a la puerta tallada en la roca, al norte", "clase": "PLANO", "t": "LA COLUMNA QUE FALTA",
		"dice": ["«Veintisiete columnas en el plano. Veintiséis en la piedra. No es un error de cálculo.»",
			"«La última no se talla. La última llega corriendo.»"],
		"nota": "El Templo no debería sostenerse. Le falta una columna, justo la que carga con todo, y aun así lleva en pie más de lo que nadie ha sabido contar. En el plano, ese hueco no lleva medida, sino un signo que aparece también en los Precursores: el que corre delante. Construyeron un edificio entero alrededor de alguien que todavía no había llegado.",
		"charla": [["TÚ", "«He encontrado el plano del Templo. Falta una columna, y el hueco está medido.»"], ["SEBASTIÁN", "«Cópiame la medida exacta. Con decimales si hace falta.»"], ["TÚ", "«No es redonda, Sebas. Es más ancha arriba que abajo. Como unos hombros.»"], ["SEBASTIÁN", "«…Hazme un calco y tráemelo. Y no te quedes de pie dentro del hueco. No me preguntes por qué.»"]],
		"op": [["¿Por qué?", "«Porque el resto de columnas también tenían un hueco, antes de tener una columna.»"], ["Tranquilo. Ya me he apartado.", "«Bien. Apunta también cuánto tardaste en apartarte. Hay sitios que se entran sin darse uno cuenta.»"]],
		"trae": "CALCO DEL PLANO"}}

## Lo que Sebastián descifra en la Tierra uniendo hallazgos: qué hace falta, en qué página del códice queda, la llamada y el resumen.
## Lo que hay que llevarle («trae») solo cuenta cuando se ha salido de las Ruinas con ello.
const INFORMES := {
	"letra": {"pide": ["medidas"], "pag": "medidas",
		"dice": [["SEBASTIÁN", "«¿Me oyes? He puesto tu cuaderno junto a mi libro. Es la misma letra. No parecida: la misma, hasta en cómo levanta la mano al acabar.»"],
			["TÚ", "«Tu libro es de la Tierra, Sebas.»"], ["SEBASTIÁN", "«Y el cuaderno no. Así que una de las dos cosas que dábamos por ciertas es mentira.»"]],
		"nota": "La letra del cuaderno y la del libro que tengo en casa son de la misma mano. O el libro no nació aquí, o quien lo escribió estuvo aquí. Sigo mirando el papel."},
	"nombre": {"pide": ["colosos", "aire"], "pag": "aire",
		"dice": [["SEBASTIÁN", "«He contado los golpes de cincel del coloso. Once signos. ¿Sabes cuántos tiene el último nombre de la lista de la escuela?»"],
			["TÚ", "«El que no tiene tiempo de caída.»"], ["SEBASTIÁN", "«Once. Al que no cayó y al que borraron les corresponde el mismo hueco. Aún no puedo probar que sea el mismo. Tampoco puedo dormir.»"]],
		"nota": "Once signos picados en la base del coloso. Once signos en el último nombre de la escuela, el que no lleva número. Puede ser casualidad. Ellos no parecían creer en ellas."},
	"hueco": {"pide": ["columna"], "pag": "columna",
		"dice": [["SEBASTIÁN", "«He dibujado el hueco del plano a tamaño real, en el suelo de mi salón. Cabe una persona. Una sola, de pie, con los brazos abiertos.»"],
			["TÚ", "«¿Una puerta?»"], ["SEBASTIÁN", "«Las puertas son para pasar. Esto es para quedarse.»"]],
		"nota": "El hueco no está pensado para que alguien lo cruce, sino para que alguien lo ocupe. Los brazos quedan a la altura exacta en que descargan las otras columnas."},
	"resta": {"pide": ["paso", "medidas", "colosos", "aire", "escape", "columna"], "pag": "paso",
		"dice": [["SEBASTIÁN", "«Siéntate un momento. La resta que no da cero, el salto de los colosos y la carga de la columna que falta. Es el mismo número. Las tres veces.»"],
			["TÚ", "«La medida cuarta.»"], ["SEBASTIÁN", "«No les faltaba piedra ni les fallaba la cuenta. Les faltaba alguien. Lo sabían, y en vez de esperarlo, construyeron todo esto para aguantar hasta que llegara.»"],
			["TÚ", "«El que corre delante.»"], ["SEBASTIÁN", "«Y ahora dime qué hacemos tú y yo siguiendo sus huellas.»"]],
		"nota": "La medida cuarta no es un error: es una persona. Todo el Templo es la forma de sostener su ausencia. No sé quién es. No sé si corría hacia aquí o si huía. Sé que las huellas van en nuestra dirección."}}

static func partida() -> Dictionary:
	var s = SaveData.records.get(CLAVE)
	return s if s is Dictionary else {}

static func _pon(k: String, v: Variant) -> void:
	var s := partida().duplicate(true)
	s[k] = v
	SaveData.records[CLAVE] = s
	SaveData.save()

static func tiene(id: String) -> bool:
	return id in (partida().get("tiene", []) as Array)

static func leido(id: String) -> bool:
	return id in (partida().get("textos", []) as Array)

static func hallados() -> int:
	return (RuinasRun.hecho().get("precursores", []) as Array).size()

## Precursores que quedan por entregar: los hallados menos lo que han costado los artefactos que se tienen
static func saldo() -> int:
	var n := hallados()
	for id: String in partida().get("tiene", []):
		n -= int((CAT.get(id, {}) as Dictionary).get("p", 0))
	return maxi(n, 0)

static func lee(id: String) -> bool:
	if not TEXTOS.has(id) or leido(id):
		return false
	_pon("textos", (partida().get("textos", []) as Array) + [id])
	return true

## Lo que se lleva encima para Sebastián
static func lleva() -> Array:
	var t: Array = partida().get("traido", [])
	return TEXTOS.keys().filter(func(k: String) -> bool: return TEXTOS[k].has("trae") and leido(k) and not k in t)

## Al salir de las Ruinas, lo que se llevaba queda en su mesa
static func trae() -> void:
	var l := lleva()
	if not l.is_empty():
		_pon("traido", (partida().get("traido", []) as Array) + l)

static func contado(inf: String) -> bool:
	return inf in (partida().get("informes", []) as Array)

## Siguiente llamada de Sebastián: "" si no tiene nada nuevo
static func informe() -> String:
	var t: Array = partida().get("traido", [])
	for k: String in INFORMES:
		if not contado(k) and (INFORMES[k].pide as Array).all(func(x: String) -> bool: return leido(x) and (not TEXTOS[x].has("trae") or x in t)):
			return k
	return ""

static func cuenta(inf: String) -> void:
	_pon("informes", (partida().get("informes", []) as Array) + [inf])

static func contesta(id: String, op: int) -> void:
	var d := (partida().get("dicho", {}) as Dictionary).duplicate()
	d[id] = op
	_pon("dicho", d)

## Por qué no se puede conseguir todavía: "" si se puede
static func pega(id: String) -> String:
	if tiene(id):
		return "ya es tuyo"
	if not leido(CAT[id].texto):
		return "historia"
	if saldo() < int(CAT[id].p):
		return "precursores"
	return ""

static func entrega(id: String) -> bool:
	if not CAT.has(id) or pega(id) != "":
		return false
	_pon("tiene", (partida().get("tiene", []) as Array) + [id])
	return true

## Pone al atleta lo que tiene. `aventura`: con sus poderes; si no, solo lo que se ve.
static func aplica(p: PlayerController, aventura: bool) -> void:
	var q := p.poderes
	q.estela = tiene("brasa")
	q.pisada = tiene("talon")
	q.lanza = aventura and tiene("talon")
	q.trepa = 1.4 if aventura and tiene("manos") else 1.0
	q.caida = aventura and tiene("monte")
	q.salto = 1.38 if aventura and tiene("bronce") else 1.0
	q.alas = aventura and tiene("alas")
