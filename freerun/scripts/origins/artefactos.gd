class_name Artefactos
extends RefCounted
## ARTEFACTOS DE LOS ANCESTRALES. Se investiga un lugar (muro, escultura, libro, santuario), se aprende qué pasó y en el altar se
## entregan Precursores a cambio de lo que llevaba puesto uno de los seis aquella noche. Aquí están el catálogo, los textos y la partida.
## Los poderes solo valen en la aventura; la estela y el suelo que se quiebra se ven siempre y los artefactos los agrandan.
## (La historia es una propuesta pendiente de que Sebastián la apruebe.)

const CLAVE := "artefactos"
const ORDEN := ["brasa", "talon", "manos", "monte", "bronce", "alas"]

## id -> nombre, precio en Precursores, texto que hay que encontrar, qué hace, cómo se usa
const CAT := {
	"brasa": {"n": "BRASA DEL ORIGEN", "p": 3, "texto": "paso", "que": "Era la única luz de aquella noche. Tu arranque deja una estela que alumbra todo.", "uso": "Sale sola al arrancar y al cambiar de sentido.", "p2": 3, "uso2": "Despierto: la estela tarda mucho más en apagarse."},
	"talon": {"n": "TALÓN DEL TRUENO", "p": 3, "texto": "escape", "que": "De quien se fue sin despedirse. Al cambiar de dirección quiebras el suelo y sales lanzado.", "uso": "Sale solo al cambiar de sentido corriendo.", "p2": 3, "uso2": "Despierto: el cambio de sentido empuja todavía más."},
	"manos": {"n": "MANOS DE PIEDRA", "p": 5, "texto": "medidas", "que": "De quien talló los muros y calló lo que sabía. Trepas mucho más rápido.", "uso": "Trepa como siempre.", "p2": 5, "uso2": "Despierto: subes las paredes casi al doble de velocidad."},
	"monte": {"n": "PESO DE LA MONTAÑA", "p": 5, "texto": "columna", "que": "De quien enterró la habitación. Caes desde muy alto y es el suelo el que cede.", "uso": "Cae de pie desde lo alto.", "p2": 5, "uso2": "Despierto: caes de cualquier altura y sigues como si nada."},
	"bronce": {"n": "BRONCE DEL COLOSO", "p": 6, "texto": "colosos", "que": "Fueron sus grilletes, y aprendió a saltar con ellos. Saltas casi el doble de alto.", "uso": "Tus saltos normales suben más.", "p2": 5, "uso2": "Despierto: saltas más del doble de alto."},
	"alas": {"n": "SANDALIAS ALADAS", "p": 8, "texto": "aire", "que": "De quien juró que estaba lejos. Planeas y llegas mucho más allá.", "uso": "En el aire, vuelve a pulsar SALTO y mantenlo.", "p2": 7, "uso2": "Despierto: planeas el doble de tiempo."}}

## id -> dónde está, clase, título, lo que está escrito, página del códice, la conversación por radio (Sebastián está en la Tierra, con sus
## libros; tú le enseñas lo que hallas), lo que puedes contestarle y, si es algo que se le lleva, cómo se llama
const TEXTOS := {
	"paso": {"donde": "Al empezar, en el Campo de Pilares", "clase": "MURO", "t": "LA NOCHE QUE FALTA",
		"dice": ["«Contamos todas las noches desde la primera. Falta una. No se perdió: la arrancamos.»",
			"«Al anochecer éramos siete. Al amanecer, seis, y ninguno supo qué nombre ponerle a lo que había en el suelo.»"],
		"nota": "El disco es un calendario. Cada muesca es una noche, y están todas menos una, picada con tanta fuerza que la losa se rajó. Los Ancestrales habían creado cuanto existe y nunca habían visto acabarse nada. Cuando encontraron a la séptima en el suelo, esperaron a que se levantara. En este muro no hay ningún signo que signifique «muerte». Hay un hueco, y la piedra gastada de tanto pasarle la mano por encima.",
		"charla": [["TÚ", "«Sebas, mira lo que he encontrado. Un calendario entero, y le falta una noche.»"], ["SEBASTIÁN", "«Ese disco lo tengo delante ahora mismo. Página catorce. El que lo copió también se saltó un día, y yo pensaba que era un despiste.»"], ["TÚ", "«No es un despiste. La han arrancado a golpes.»"], ["SEBASTIÁN", "«Entonces no has entrado en un templo. Has entrado en el sitio donde pasó algo.»"]],
		"op": [["¿Siete qué, Sebas?", "«Siete de los que lo hicieron todo. Y lo que estás leyendo es que a uno lo mataron.»"], ["¿Cómo se mata a quien creó el universo?", "«Esa es la segunda pregunta. La primera es quién estaba lo bastante cerca.»"]]},
	"medidas": {"donde": "Entre los muros del Palacio", "clase": "LIBRO", "t": "EL CUADERNO DEL QUE MEDÍA",
		"dice": ["«Primer día. No responde. Le he medido el calor: menos que ayer.»",
			"«Séptimo día. Menos que la piedra. He vuelto a contarle cómo ha ido la mañana, por si acaso.»"],
		"nota": "Uno de los seis medía las cosas: cuánto pesa una montaña, cuánto tarda la luz. Aquella noche hizo lo único que sabía hacer. Apuntó el calor del cuerpo hora a hora, convencido de que en algún momento volvería a subir. No es la letra de alguien que investiga. Es la de alguien que se niega a entender. En las últimas hojas la cifra ya no cambia, y aun así siguió apuntándola.",
		"charla": [["TÚ", "«Es un cuaderno. Alguien le tomaba la temperatura a un muerto, Sebas. Durante días.»"], ["SEBASTIÁN", "«No sabía que estaba muerto. No había pasado nunca.»"], ["TÚ", "«Le contaba cómo le había ido la mañana.»"], ["SEBASTIÁN", "«…Cuando puedas, tráemelo. Necesito ver las horas. Alguien así siempre apunta la hora.»"]],
		"op": [["Te lo llevo. No lo leas de noche.", "«Lo leeré de día. Y luego me pasaré la noche pensando en él.»"], ["Esto no lo escribe un asesino.", "«Lo escribe alguien destrozado. He aprendido a no dar por hecho que sean personas distintas.»"]],
		"trae": "CUADERNO"},
	"colosos": {"donde": "A los pies de los Colosos", "clase": "ESCULTURA", "t": "LOS SEIS",
		"dice": ["«Nos tallamos mirándonos. No es un homenaje. Es para que ninguno vuelva a estar a solas con otro.»",
			"«Al que saltaba más alto le cerramos bronce en los tobillos. Dijo que no había sido. Todos lo dijimos.»"],
		"nota": "Quien ha pasado por aquí ha creído ver reyes. Eran sospechosos. Los seis mandaron tallarse vigilándose unos a otros. De este solo quedan los pies, con dos aros que no son un adorno: son grilletes. Se los pusieron a quien podía entrar por arriba sin tocar una puerta. Los llevó tanto tiempo que aprendió a saltar con ellos, y cuando se los quitaron ya no hubo altura que lo retuviera. Su nombre está picado. Los de los otros cinco, también.",
		"charla": [["TÚ", "«Queda uno de los colosos, Sebas. De los tobillos para abajo.»"], ["SEBASTIÁN", "«En mis libros salen como reyes caídos. Se copiaron unos a otros durante siglos.»"], ["TÚ", "«Los reyes no llevan grilletes.»"], ["SEBASTIÁN", "«¿Abiertos o rotos?»"], ["TÚ", "«Abiertos. Con llave.»"], ["SEBASTIÁN", "«Entonces alguien cambió de opinión. O descubrió que se habían equivocado de tobillos.»"]],
		"op": [["Quiero saber quién fue.", "«Ellos también querían. Mira cómo acabaron.»"], ["¿Y si fue alguien que no está tallado?", "«Eran siete. Seis están en piedra y el otro es el cadáver. No queda nadie más en la habitación.»"]]},
	"aire": {"donde": "En el centro del Anfiteatro", "clase": "SANTUARIO", "t": "LAS SEIS VOCES",
		"dice": ["«Aquí no se actuaba. Aquí se declaraba. Seis voces, una detrás de otra, y el cielo por testigo.»",
			"«El de las sandalias juró que estaba lejos. Nadie le preguntó cuánto tardaba en volver.»"],
		"nota": "El Anfiteatro es un tribunal. Las gradas nunca se llenaron: solo había seis para sentarse, y los seis estaban abajo. Cada uno contó lo que vio, y cada uno señaló a otro. Las declaraciones están completas, sin una duda, sin una palabra tachada. El santuario guarda las sandalias de quien dijo estar lejos. Con ellas en los pies, «lejos» no significa nada.",
		"charla": [["TÚ", "«No es un teatro. Es un juicio. Y no había público.»"], ["SEBASTIÁN", "«¿Quién juzgaba?»"], ["TÚ", "«Nadie. Estaban solo ellos. Se juzgaban entre sí.»"], ["SEBASTIÁN", "«Dime a quién acusa cada uno. Despacio, que lo voy apuntando.»"], ["TÚ", "«A todos los acusan una vez. Justo una.»"], ["SEBASTIÁN", "«…Justo una.»"]],
		"op": [["¿Qué tiene de raro?", "«Que la gente asustada no reparte la culpa a partes iguales. Déjame hacer un dibujo.»"], ["Uno de los seis miente.", "«Ojalá sea solo uno.»"]]},
	"escape": {"donde": "En el Foro, cerca de los Guardianes", "clase": "MURO", "t": "POR QUÉ ENTREGAMOS LA GEMA",
		"dice": ["«La Gema guarda la paz de todo lo que existe. Aquella noche supimos que no guardaba la nuestra.»",
			"«Buscamos una raza que no hubiera estado allí. Se la dimos por eso: eran los únicos de los que no sospechábamos.»"],
		"nota": "La Gema del Universo es una sola y mantiene el equilibrio de todo. Después de aquella noche, ninguno de los seis quiso dormir mientras otro la vigilaba. La entregaron lejos, a un pueblo que no sabía nada, y le encargaron protegerla del mal. Fue una buena decisión. Pero no le contaron de quién tenían miedo. Al pie del muro hay una sola pisada, hundida en la piedra: uno de los seis se marchó antes de que terminara el acuerdo.",
		"charla": [["TÚ", "«Aquí dice por qué entregaron la Gema. No fue un honor, Sebas. Fue miedo.»"], ["SEBASTIÁN", "«A esa raza le pidieron que la protegiera del mal.»"], ["TÚ", "«Y el mal estaba en la mesa, firmando el acuerdo.»"], ["SEBASTIÁN", "«O eso creían ellos. Un pueblo entero lleva todo este tiempo guardando un secreto de familia, y nadie se lo ha dicho.»"]],
		"op": [["Habría que decírselo.", "«Habría que estar seguros. Aquí una verdad a medias ya ha hecho bastante daño.»"], ["Primero, la verdad entera.", "«Entonces sigue buscando. Yo no me voy a mover de esta mesa.»"]]},
	"columna": {"donde": "Junto a la puerta tallada en la roca, al norte", "clase": "PLANO", "t": "LA HABITACIÓN DE ABAJO",
		"dice": ["«No levantamos el Templo para que viniera nadie. Lo levantamos encima.»",
			"«Veintiséis columnas alrededor de una habitación. En la habitación, una luz que no hemos sabido apagar.»"],
		"nota": "El plano lo deja claro: primero fue la habitación y después todo lo demás. Veintiséis columnas que no sostienen nada, solo rodean. En el centro está la sala donde encontraron a la séptima. El más fuerte de los seis le echó media montaña encima con las manos desnudas, y luego construyeron sobre los escombros. Aun así, quien dibujó el plano no quiso olvidarla: están la puerta, las bisagras, hasta el pestillo.",
		"charla": [["TÚ", "«El Templo es una tapa, Sebas. Todo esto lo construyeron encima de una habitación.»"], ["SEBASTIÁN", "«De esa habitación.»"], ["TÚ", "«Está dibujado hasta el pestillo.»"], ["SEBASTIÁN", "«¿De qué lado? No, no me lo digas a ojo. Hazme un calco y tráemelo.»"], ["SEBASTIÁN", "«Y ahora dime la verdad. La luz del centro… ¿está encendida?»"], ["TÚ", "«Sí.»"]],
		"op": [["¿Qué es esa luz?", "«Mírala bien. Es lo mismo que llevas recogiendo todo el camino.»"], ["No pienso quedarme aquí de noche.", "«Ellos tampoco se quedaron. Ninguno de los seis.»"]],
		"trae": "CALCO DEL PLANO"}}

## Lo que Sebastián descifra en la Tierra uniendo hallazgos: qué hace falta, en qué página del códice queda, la llamada y el resumen.
## Lo que hay que llevarle («trae») solo cuenta cuando se ha salido de las Ruinas con ello.
const INFORMES := {
	"letra": {"pide": ["medidas"], "pag": "medidas",
		"dice": [["SEBASTIÁN", "«Tengo tu cuaderno abierto. Lo que te dije: apuntaba la hora de todo. A ella la encontraron al amanecer. ¿Sabes de cuándo es la primera medida?»"],
			["TÚ", "«Dímelo.»"], ["SEBASTIÁN", "«De plena noche. Alguien le tomó el calor al cuerpo horas antes de que nadie lo encontrara.»"]],
		"nota": "La primera medida es anterior al hallazgo. O el que medía estaba en la habitación cuando pasó, o alguien escribió esa línea por él. He mirado el trazo con lupa. No me quedo tranquilo con ninguna de las dos."},
	"nombre": {"pide": ["colosos", "aire"], "pag": "aire",
		"dice": [["SEBASTIÁN", "«Ya he hecho el dibujo. He puesto a los seis en la mesa y he tirado un hilo de cada uno hasta el que acusa.»"],
			["TÚ", "«¿Y qué sale?»"], ["SEBASTIÁN", "«Un círculo. Cerrado, perfecto, sin que sobre nadie. Seis personas aterrorizadas no mienten en círculo.»"],
			["TÚ", "«Se pusieron de acuerdo.»"], ["SEBASTIÁN", "«O alguien les repartió los papeles.»"]],
		"nota": "Cada uno acusa a otro y todos quedan acusados una sola vez. Un círculo así no se improvisa. Las seis declaraciones se pensaron juntas, y quien las pensó quería que ninguno saliera inocente."},
	"hueco": {"pide": ["columna"], "pag": "columna",
		"dice": [["SEBASTIÁN", "«He puesto tu calco contra la ventana, a contraluz. El pestillo está por dentro.»"],
			["TÚ", "«Repítemelo.»"], ["SEBASTIÁN", "«La habitación estaba cerrada por dentro. Y dentro solo la encontraron a ella.»"]],
		"nota": "Una puerta, un pestillo, y el pestillo por dentro. Nadie salió de esa habitación después de aquella noche. Los seis lo vieron y ninguno lo dijo en su declaración."},
	"resta": {"pide": ["paso", "medidas", "colosos", "aire", "escape", "columna"], "pag": "paso",
		"dice": [["SEBASTIÁN", "«Siéntate un momento. He comparado las seis declaraciones trazo a trazo. Son de la misma mano.»"],
			["TÚ", "«Uno de los seis las escribió todas.»"], ["SEBASTIÁN", "«Eso pensé. Hasta que di con esa letra en una página anterior a aquella noche. No es de ninguno de los seis.»"],
			["TÚ", "«Sebas…»"], ["SEBASTIÁN", "«Es de la séptima. La muerta escribió las seis declaraciones.»"],
			["TÚ", "«Nadie se toma tanto trabajo para esconder algo.»"], ["SEBASTIÁN", "«No. Se lo toma para que un día lo encuentren. Abajo hay una línea que no acusa a nadie: “Vendrán dos. Uno correrá y el otro leerá”.»"]],
		"nota": "La séptima escribió su propio crimen. No sé si murió aquella noche. Sé que quiso que los otros seis lo creyeran y que desconfiaran entre sí para siempre. Y sé que dejó un rastro para que dos desconocidos lo siguieran. Antes de dar un paso más, tendríamos que preguntarnos qué sigue cerrado gracias a esa mentira."}}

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

## Los recogidos en las Ruinas más los de fuera (Tesoro: la ciudad y las misiones secundarias)
static func hallados() -> int:
	return (RuinasRun.hecho().get("precursores", []) as Array).size() + fuera().size()

static func fuera() -> Array:
	return partida().get("fuera", [])

## Suma a la bolsa los de esa lista que aún no se tenían; devuelve cuántos
static func gana(l: Array) -> int:
	var n := l.filter(func(k: String) -> bool: return not k in fuera())
	if not n.is_empty():
		_pon("fuera", fuera() + n)
	return n.size()

## Artefacto despierto: entregado por segunda vez, más fuerte
static func despierto(id: String) -> bool:
	return id in (partida().get("despierto", []) as Array)

## Lo que pide ahora el altar por ese artefacto
static func precio(id: String) -> int:
	return int(CAT[id].p2 if tiene(id) else CAT[id].p)

## Precursores que quedan por entregar: los hallados menos lo que han costado los artefactos que se tienen
static func saldo() -> int:
	var n := hallados()
	for id: String in partida().get("tiene", []):
		n -= int((CAT.get(id, {}) as Dictionary).get("p", 0))
	for id: String in partida().get("despierto", []):
		n -= int((CAT.get(id, {}) as Dictionary).get("p2", 0))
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
	if despierto(id):
		return "ya es tuyo"
	if not leido(CAT[id].texto):
		return "historia"
	if saldo() < precio(id):
		return "precursores"
	return ""

static func entrega(id: String) -> bool:
	if not CAT.has(id) or pega(id) != "":
		return false
	var k := "despierto" if tiene(id) else "tiene"
	_pon(k, (partida().get(k, []) as Array) + [id])
	return true

## Pone al atleta lo que tiene. `aventura`: solo lo que ha conseguido. La estela y el suelo que se quiebra salen siempre, en versión básica.
static func aplica(p: PlayerController, aventura: bool) -> void:
	var q := p.poderes
	q.estela = true                              # el nitro básico sale siempre; la Brasa lo hace durar y el Talón abre más el suelo y lanza
	q.brasa = 2.5 if despierto("brasa") else (1.6 if aventura and tiene("brasa") else 1.0)
	q.pisada = true
	q.huella = 1.5 if aventura and tiene("talon") else 1.0
	q.lanza = aventura and tiene("talon")
	q.empuje = 1.42 if despierto("talon") else 1.28
	q.trepa = (1.8 if despierto("manos") else 1.4) if aventura and tiene("manos") else 1.0
	q.caida = aventura and tiene("monte")
	q.blanda = 0.3 if despierto("monte") else 0.55
	q.salto = (1.52 if despierto("bronce") else 1.38) if aventura and tiene("bronce") else 1.0
	q.alas = aventura and tiene("alas")
	q.vuela = 5.2 if despierto("alas") else 2.6
