class_name RadioSebas
extends Node
## SEBASTIÁN AL OTRO LADO DE LA RADIO. Reacciona a lo que pasa de verdad en la partida: lo que ya se ha leído y en qué orden, lo que
## se le contestó, lo que se lleva puesto, lo que se acaba de hacer. Cada conversación se oye una sola vez y nunca encima de otra.
## (Textos propuestos, pendientes de que Sebastián los apruebe.)

const T := "TÚ"
const S := "SEBASTIÁN"

## Al leer algo cuando ya se conocía otra cosa: lo relaciona en el momento. [lo que se lee, lo que ya se sabía, lo que se dicen]
const CRUCES := [
	["medidas", "columna", [[S, "«El calco del plano y este cuaderno usan la misma unidad. No la mide una regla. La mide un paso.»"]]],
	["columna", "medidas", [[S, "«Falta siempre lo mismo… Era eso. No falta una cantidad. Falta una columna.»"]]],
	["colosos", "aire", [[S, "«Un salto que obligó a levantar todo eso. Y en la escuela, un alumno sin tiempo de caída. No me gusta hacia dónde va esto.»"]]],
	["aire", "colosos", [[S, "«Los colosos se alzaron por un solo salto. Creo que acabas de encontrar dónde aprendió a darlo.»"]]],
	["escape", "paso", [[S, "«Primero un paso que no termina. Ahora una pieza que impide que termine de golpe. Es la misma historia contada por los dos extremos.»"]]],
	["paso", "escape", [[S, "«Entonces la Gema no sostiene el universo. Sostiene el paso, para que no acabe de caer.»"]]],
	["columna", "colosos", [[S, "«Contrapesos por un lado, una columna de menos por el otro. Alguien pasó la vida equilibrando la ausencia de otro.»"]]]]

## Lo que pasa mientras se juega. En orden: la primera que se cumple es la que suena.
const MOMENTOS := {
	"hola": [[S, "«Te oigo. Mal, pero te oigo. Tengo la mesa llena de libros que nadie ha abierto en siglos y ninguno se pone de acuerdo con otro.»"],
		[S, "«Tú enséñame lo que veas. Paredes, figuras, cualquier signo. Yo busco aquí. Entre los dos quizá sepamos qué nos están contando.»"]],
	"caida": [[S, "«¿Qué ha sido ese golpe? Dime algo.»"], [T, "«Sigo entero.»"], [S, "«Hazme un favor: que no me acostumbre a preguntarlo.»"]],
	"altura": [[T, "«Desde aquí arriba se ve todo, Sebas.»"], [S, "«Descríbemelo. Llevo años mirando estos sitios en dibujos. Nunca me ha hablado nadie desde dentro de uno.»"]],
	"primer_artefacto": [[T, "«He dejado las huellas en el altar. Y ahora la llevo puesta.»"], [S, "«¿Qué notas?»"],
		[T, "«Que no la estreno. Que alguien la llevó antes y le quedaba igual.»"], [S, "«…Voy a apuntar eso con la hora exacta.»"]],
	"alas": [[S, "«Tu señal se ha quedado quieta en el aire. Eso no puede ser.»"], [T, "«No estoy quieto. Estoy tardando.»"], [S, "«Deberle tiempo a la caída. Funciona de verdad.»"]],
	"monte": [[S, "«Se me ha movido el agua del vaso.»"], [T, "«He caído yo, Sebas.»"], [S, "«Estamos en sitios distintos. No me digas que has caído tú.»"]],
	"mitad": [[S, "«Tres sitios ya. He empezado a poner lo que me mandas en la pared, con hilos de uno a otro. ¿Sabes qué es lo raro?»"],
		[T, "«Que encaja.»"], [S, "«Que encaja demasiado bien. La gente que esconde algo no lo deja en fila.»"]],
	"cita_salto": [[S, "«Antes me has dicho que el próximo salto importa. Llevo un rato dándole vueltas. ¿Y si a él también se lo dijeron?»"]],
	"cita_verdad": [[S, "«Me has contestado que primero la verdad. He buscado esa palabra en mis libros. La usan una sola vez. Está junto al nombre que borraron.»"]],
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
			for l: Array in c[2]: ch.insert(ch.size() - 1, l)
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
