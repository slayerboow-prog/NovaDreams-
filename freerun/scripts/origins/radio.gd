class_name RadioSebas
extends Node
## SEBASTIÁN AL OTRO LADO DE LA RADIO. Reacciona a lo que pasa de verdad en la partida: lo que ya se ha leído y en qué orden, lo que
## se le contestó, lo que se lleva puesto, lo que se acaba de hacer. Cada conversación se oye una sola vez y nunca encima de otra.
## (Textos propuestos, pendientes de que Sebastián los apruebe.)

const T := "TÚ"
const S := "SEBASTIÁN"

## Al leer algo cuando ya se conocía otra cosa: lo relaciona en el momento. [lo que se lee, lo que ya se sabía, lo que se dicen]
const CRUCES := [
	["medidas", "columna", [[S, "«En la habitación del plano. La que después enterraron.»"]]],
	["columna", "medidas", [[S, "«Entonces el del cuaderno bajaba ahí cada mañana a hablar con ella. Y un día le pusieron una montaña encima.»"]]],
	["colosos", "aire", [[S, "«Uno de los que declararon en el Anfiteatro. Ya teníamos su voz. Ahora tenemos sus pies.»"]]],
	["aire", "colosos", [[S, "«Los colosos se miran unos a otros. Ahora sé qué estaban esperando oír.»"]]],
	["escape", "paso", [[S, "«Por la noche arrancada del calendario. Esto es lo que hicieron a la mañana siguiente.»"]]],
	["paso", "escape", [[S, "«Por eso entregaron la Gema. Querían que esa noche no hubiera existido.»"]]],
	["columna", "colosos", [[S, "«Y arriba pusieron a los seis, vigilándose. Ni con ella enterrada se fiaban.»"]]]]

## Lo que pasa mientras se juega. En orden: la primera que se cumple es la que suena.
const MOMENTOS := {
	"hola": [[S, "«Te oigo. Mal, pero te oigo. Tengo la mesa llena de libros que nadie ha abierto en siglos y ninguno se pone de acuerdo con otro.»"],
		[S, "«Tú enséñame lo que veas. Paredes, figuras, cualquier signo. Yo busco aquí. Entre los dos quizá sepamos qué nos están contando.»"]],
	"caida": [[S, "«¿Qué ha sido ese golpe? Dime algo.»"], [T, "«Sigo entero.»"], [S, "«Hazme un favor: que no me acostumbre a preguntarlo.»"]],
	"altura": [[T, "«Desde aquí arriba se ve todo, Sebas.»"], [S, "«Descríbemelo. Llevo años mirando estos sitios en dibujos. Nunca me ha hablado nadie desde dentro de uno.»"]],
	"primer_artefacto": [[T, "«El altar ha respondido, Sebas. He dejado los Precursores y me ha devuelto algo.»"], [S, "«¿Qué es?»"],
		[T, "«Lo que llevaba puesto uno de los seis aquella noche.»"], [S, "«Entonces no es un regalo. Es una prueba. Cuídala como si alguien fuera a venir a pedírtela.»"]],
	"ciudad": [[T, "«Llevo Precursores de El Casco, Sebas. Estaban en los tejados de una ciudad con gente dentro.»"], [S, "«¿Y nadie los había visto?»"],
		[T, "«Nadie mira hacia arriba.»"], [S, "«Ella sí. Los puso donde solo llega alguien que corre.»"]],
	"pruebas": [[S, "«Esas pruebas sobre el mar… He mirado quién paga el premio. No figura nadie.»"], [T, "«Pues pagan en Precursores.»"],
		[S, "«Entonces alguien lleva mucho tiempo buscando a quien sepa superarlas. Y ya te ha visto.»"]],
	"despierta": [[T, "«He vuelto a pagar por lo que ya era mío. Y ha cambiado. Pesa menos.»"], [S, "«La primera vez compraste el objeto. La segunda, has comprado lo que recuerda.»"],
		[T, "«¿Y qué recuerda?»"], [S, "«La noche que falta.»"]],
	"alas": [[S, "«Tu señal se ha quedado quieta en el aire. Eso no puede ser.»"], [T, "«Son las sandalias. No estoy quieto, estoy tardando.»"], [S, "«Y él juró que estaba lejos… Con eso en los pies se puede jurar cualquier cosa.»"]],
	"monte": [[S, "«Se me ha movido el agua del vaso.»"], [T, "«He caído yo, Sebas.»"], [S, "«Estamos en sitios distintos. No me digas que has caído tú.»"]],
	"mitad": [[S, "«Tres sitios ya. He empezado a poner lo que me mandas en la pared, con hilos de uno a otro. ¿Sabes qué es lo raro?»"],
		[T, "«Que encaja.»"], [S, "«Que encaja demasiado bien. La gente que esconde algo no lo deja en fila.»"]],
	"cita_salto": [[S, "«Antes me has dicho que quieres saber quién fue. Yo llevo un rato con otra pregunta: quién quería que lo supiéramos.»"]],
	"cita_verdad": [[S, "«Me has dicho que primero la verdad entera. ¿Y si alguien dejó esto cerrado para protegernos de ella?»"]],
	"quieto": [[S, "«Te has parado.»"], [T, "«Estoy mirando.»"], [S, "«Bien. Alguien lo talló para que lo miraran. A lo mejor eres el primero en hacerle caso.»"]]}

var run: RuinasRun
var espera := 6.0
var _quieto := 0.0
var _caida := false
var _cola: Array = []

func montar(r: RuinasRun) -> void:
	run = r
	run.player.landed.connect(_cae)

func _cae(l: Dictionary) -> void:
	_caida = _caida or String(l.get("quality", "")) == "crash" or float(l.get("impact", 0.0)) > 12.0

static func dicho(id: String) -> bool:
	return id in (Artefactos.partida().get("radio", []) as Array)

static func marca(id: String) -> void:
	Artefactos._pon("radio", (Artefactos.partida().get("radio", []) as Array) + [id])

## Conversación de un hallazgo tal y como toca ahora: la suya, más lo que lo une a lo que ya se sabía
static func charla(id: String) -> Array:
	var ch: Array = (Artefactos.TEXTOS[id].charla as Array).duplicate()
	for c: Array in CRUCES:
		if c[0] == id and _antes(c[1], id):
			for k in (c[2] as Array).size(): ch.insert(1 + k, c[2][k])      # justo tras decirle lo que se ha encontrado
			break
	return ch

static func _antes(a: String, b: String) -> bool:
	var t: Array = Artefactos.partida().get("textos", [])
	return a in t and (not b in t or t.find(a) < t.find(b))

func _toca(id: String) -> bool:
	var p := run.player
	var n: int = (Artefactos.partida().get("textos", []) as Array).size()
	var d: Dictionary = Artefactos.partida().get("dicho", {})
	match id:
		"hola": return true
		"caida": return _caida
		"altura": return p.state == PlayerController.State.GROUND and p.global_position.y > 12.0 and _quieto > 1.0
		"primer_artefacto": return not (Artefactos.partida().get("tiene", []) as Array).is_empty()
		"ciudad": return Tesoro.de_casco() > 0
		"pruebas": return Artefactos.fuera().any(func(k: String) -> bool: return k.begins_with("prueba_"))
		"despierta": return not (Artefactos.partida().get("despierto", []) as Array).is_empty()
		"alas": return p.poderes.planeos > 0
		"monte": return p.poderes.golpes > 0
		"mitad": return n >= 3
		"cita_salto": return n >= 4 and int(d.get("colosos", -1)) == 0
		"cita_verdad": return n >= 5 and int(d.get("escape", -1)) == 1
		"quieto": return _quieto > 14.0
	return false

func _physics_process(dt: float) -> void:
	if run == null or run.game.in_menu or run._busy or run.game.paused:
		return
	var p := run.player
	_quieto = _quieto + dt if p.state == PlayerController.State.GROUND and p.horizontal_velocity().length() < 0.2 else 0.0
	espera -= dt
	if espera > 0.0 or not run.hud.callado() or not p.state in [PlayerController.State.GROUND, PlayerController.State.HANG]:
		return
	espera = 1.0
	var i := Artefactos.informe()
	if i != "" and dicho("hola"):
		Artefactos.cuenta(i)
		_llama(Artefactos.INFORMES[i].dice)
		return
	for id: String in MOMENTOS:
		if not dicho(id) and _toca(id):
			marca(id)
			_llama(MOMENTOS[id])
			break
	_caida = false

func _llama(l: Array) -> void:
	espera = 32.0
	run._sfx("chime", 0.35, 1.5)
	run.hud.talk(l)
