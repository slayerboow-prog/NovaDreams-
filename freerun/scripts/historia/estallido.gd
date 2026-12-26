class_name Estallido
extends CanvasLayer
## LA RUNA DEL ORIGEN · explosiones cósmicas para cinemáticas: visiones de los fragmentos y nacimiento de VÖR.
## Todo se dibuja en el momento (shaders/cosmos.gdshader) y suena con audio propio (tools/cosmos/genera.py).
##   var e := Estallido.lanza(self, "paso");  await e.terminado

signal terminado
signal corte(n: int)          # empieza el plano n (para sincronizar cámara, texto o vibración)

const SHADER := preload("res://shaders/cosmos.gdshader")
const DIR := "res://assets/historia/cosmos/"
## Paletas: fondo, tinta, luz, núcleo
const ORO := [Color("120501"), Color("a04206"), Color("ff9210"), Color("ffe9b0")]
const ASCUA := [Color("0c0204"), Color("8c1c0c"), Color("f07828"), Color("ffe6b8")]
const TURQUESA := [Color("1c0c04"), Color("18c4b0"), Color("ff7a08"), Color("ffecb0")]
const VIOLETA := [Color("06030f"), Color("51309a"), Color("5f82ea"), Color("f2f0ff")]
const TINTA := [Color("07050d"), Color("b01868"), Color("e08ad8"), Color("ffeef0")]
const SELVA := [Color("0a1206"), Color("4a7a18"), Color("d8c040"), Color("fbffd8")]
const HIELO := [Color("020a10"), Color("0c6c8c"), Color("4ce0dc"), Color("f0ffff")]
## Plano: [tipo, paleta, segundos, radio inicial, radio final, zoom inicial, zoom final, centro, golpe (0..1)]
const TOMAS := {
	"paso": [[0, ORO, 2.6, .4, .4, 1.0, 1.35, Vector2.ZERO, 0.0], [1, ORO, 2.0, .15, 1.5, 1.0, 1.1, Vector2.ZERO, 1.0], [2, TURQUESA, 3.4, .12, 1.05, 1.15, .95, Vector2.ZERO, .8]],
	"memoria": [[4, VIOLETA, 2.6, .30, .36, 1.0, 1.3, Vector2.ZERO, 0.0], [3, TINTA, 2.6, .10, .95, 1.1, .9, Vector2(.15, 0), 1.0], [3, TINTA, 2.6, 1.15, 1.55, 1.5, 1.35, Vector2(.95, -.1), .5]],
	"calculo": [[2, HIELO, 2.6, .12, .4, 1.0, 1.2, Vector2.ZERO, 0.0], [4, HIELO, 2.0, .12, .95, 1.2, 1.0, Vector2.ZERO, 1.0], [2, HIELO, 3.0, .3, 1.2, 1.2, 1.0, Vector2(-.2, .1), .7]],
	"aliento": [[0, SELVA, 2.6, .4, .4, 1.2, 1.0, Vector2.ZERO, 0.0], [1, SELVA, 2.4, .12, 1.3, 1.0, 1.15, Vector2.ZERO, 1.0], [0, ORO, 2.8, .4, .4, 1.6, 1.2, Vector2(.3, .1), .5]],
	"voz": [[4, VIOLETA, 2.6, .22, .3, 1.0, 1.4, Vector2.ZERO, 0.0], [5, ASCUA, 2.6, .4, 1.6, 1.0, 1.1, Vector2.ZERO, 1.0], [5, TINTA, 2.6, 1.2, 1.9, 1.2, 1.35, Vector2(-.5, .25), .6]],
	# El origen: lo que VÖR enseña al completarse la Runa
	"origen": [
		[0, ORO, 3.0, .4, .4, 1.0, 1.5, Vector2.ZERO, 0.0], [1, ORO, 1.7, .10, 1.4, 1.0, 1.1, Vector2.ZERO, 1.0],
		[2, TURQUESA, 2.4, .10, 1.0, 1.15, .95, Vector2.ZERO, .8], [4, VIOLETA, 2.2, .20, .5, 1.3, 1.0, Vector2.ZERO, .5],
		[3, TINTA, 2.4, .10, 1.0, 1.1, .9, Vector2.ZERO, 1.0], [3, TINTA, 1.8, 1.2, 1.6, 1.6, 1.4, Vector2(1.0, -.15), .4],
		[5, ASCUA, 4.4, .35, 2.0, 1.0, 1.15, Vector2(-.35, .15), 1.0]],
}

var _rect: ColorRect
var _m: ShaderMaterial
var _tomas: Array
var _n := -1
var _t := 0.0
var _fin := false
var _sube := false
var _pausa := false            # la secuencia ha parado el juego y lo devuelve al acabar
var _salta := -1.0             # tocar la pantalla (pasado un segundo) la termina con un fundido
var eventos := []             # lo que ha sonado: [segundo, sonido, dB, tono, desde] (montaje de vídeo y pruebas)
var _reloj := 0.0
var manual := false           # las pruebas lo llevan fotograma a fotograma con avanza()

static func existe(id: String) -> bool:
	return TOMAS.has(id)

static func dura(id: String) -> float:
	var s := 0.0
	for x in TOMAS[id]: s += x[2]
	return s

## para: el juego se detiene mientras dura
static func lanza(padre: Node, id: String, para := false, capa := 60) -> Estallido:
	var e := Estallido.new()
	e._pausa = para and not padre.get_tree().paused
	e._tomas = TOMAS[id]
	e.layer = capa
	padre.add_child(e)
	return e

func _exit_tree() -> void:
	if _pausa:
		get_tree().paused = false

func _input(ev: InputEvent) -> void:
	var toca: bool = (ev is InputEventScreenTouch or ev is InputEventMouseButton or ev is InputEventKey or ev is InputEventJoypadButton) and ev.is_pressed()
	if toca and _reloj > 1.0 and _salta < 0.0:
		_salta = 0.0
	get_viewport().set_input_as_handled()

func _ready() -> void:
	if _pausa:
		get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_m = ShaderMaterial.new()
	_m.shader = SHADER
	_m.set_shader_parameter("ruido", load(DIR + "ruido.png"))
	_rect = ColorRect.new()
	_rect.material = _m
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rect)
	_suena("aliento", -5.0)
	_plano(0)

func _process(dt: float) -> void:
	if not manual:
		avanza(dt)

func _suena(cual: String, db := 0.0, tono := 1.0) -> AudioStreamPlayer:
	eventos.append([_reloj, cual, db, tono, 0.0])
	var a := AudioStreamPlayer.new()
	a.stream = load(DIR + cual + ".ogg")
	a.volume_db = db
	a.pitch_scale = tono
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()
	return a

func _plano(i: int) -> void:
	_n = i
	_t = 0.0
	var x: Array = _tomas[i]
	_m.set_shader_parameter("tipo", x[0])
	for k in 4:
		_m.set_shader_parameter("c%d" % k, x[1][k])
	_m.set_shader_parameter("semilla", fmod(i * 0.371 + x[0] * 0.137, 1.0))
	_m.set_shader_parameter("centro", x[7])
	if x[8] > 0.0:
		_suena("golpe", linear_to_db(x[8]) - 1.0, [1.0, .88, 1.08, .94][i % 4])
	_sube = false
	corte.emit(i)
	_pinta()

func avanza(dt: float) -> void:
	if _fin:
		return
	_t += dt
	_reloj += dt
	var x: Array = _tomas[_n]
	# el aire se comprime antes de un golpe fuerte
	if not _sube and _n + 1 < _tomas.size() and _tomas[_n + 1][8] >= .8 and x[2] - _t <= 2.6:
		_sube = true
		var a := _suena("subida", -7.0)
		if x[2] < 2.6:
			a.seek(2.6 - x[2])
			eventos[-1][4] = 2.6 - x[2]
	if _salta >= 0.0:
		_salta += dt
		for a in get_children():
			if a is AudioStreamPlayer: a.volume_db -= dt * 90.0
	if _t >= x[2] or _salta > .4:
		if _n + 1 >= _tomas.size() or _salta > .4:
			_fin = true
			terminado.emit()
			queue_free()
			return
		_plano(_n + 1)
	else:
		_pinta()

func _pinta() -> void:
	var x: Array = _tomas[_n]
	var k: float = clampf(_t / x[2], 0.0, 1.0)
	var sale := 1.0 - pow(1.0 - k, 2.6)              # el frente sale disparado y se frena
	_m.set_shader_parameter("t", _t)
	_m.set_shader_parameter("R", lerpf(x[3], x[4], sale))
	_m.set_shader_parameter("zoom", lerpf(x[5], x[6], k))
	var v := _rect.get_viewport_rect().size
	_m.set_shader_parameter("aspecto", v.x / maxf(v.y, 1.0))
	var d: float = x[8] * exp(-_t * 5.0)             # destello del golpe
	var fuerte: bool = _n + 1 < _tomas.size() and _tomas[_n + 1][8] >= .8
	if fuerte:
		d = maxf(d, pow(smoothstep(x[2] - .55, x[2], _t), 2.0) * .85)
	_m.set_shader_parameter("destello", d)
	var luz := 1.0
	if _n == 0: luz = smoothstep(0.0, .9, _t)
	if _n == _tomas.size() - 1: luz *= 1.0 - smoothstep(x[2] - 1.1, x[2] - .05, _t)
	if _salta >= 0.0: luz *= clampf(1.0 - _salta / .38, 0.0, 1.0)
	_m.set_shader_parameter("luz", luz)
