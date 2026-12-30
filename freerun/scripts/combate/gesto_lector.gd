class_name GestoLector
extends Control
## LECTOR DE GESTOS DEL COMBATE. Lee el dedo en toda la pantalla (o el ratón, o el teclado) mientras el mando normal está
## oculto, y dice qué se ha dibujado: "izq", "der", "arriba", "abajo", "semi" (medio círculo), "circulo" o "toque".
## Deja en pantalla la estela del trazo para que se vea lo que se ha hecho.

signal gesto(tipo: String)

const TOQUE := 0.04                      # trazo que se aleja menos que esto (de alto de pantalla): es un toque
const RECTO := 0.80                      # cuerda / recorrido a partir de la cual es una línea
const GIRO_SEMI := 1.9                   # rad de giro acumulado: de aquí a GIRO_CIRC es medio círculo
const GIRO_CIRC := 4.7

var activo := true
var color := Color(0.55, 0.9, 1.0)
var _dedo := -1
var _pts := PackedVector2Array()
var _estelas := []                        # [puntos, edad, tipo]
var _raton := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Qué dibujo es un trazo (en píxeles; `alto` es el alto de la pantalla). Se puede llamar suelto, sin nodo.
static func clasifica(pts: PackedVector2Array, alto: float) -> String:
	if pts.size() < 2: return "toque"
	var largo := GestureRecognizer.path_length(pts)
	var lejos := 0.0
	for q in pts: lejos = maxf(lejos, q.distance_to(pts[0]))
	if lejos < alto * TOQUE: return "toque"            # el dedo tiembla al pulsar: cuenta lo que se aleja, no lo que recorre
	var rs := GestureRecognizer.resample(pts, 28)
	var giro := 0.0
	var prev := INF
	for i in range(2, rs.size(), 2):         # de dos en dos: el temblor del dedo no suma giro
		var d := rs[i] - rs[i - 2]
		if d.length() < 1e-4: continue
		var h := d.angle()
		if prev != INF: giro += wrapf(h - prev, -PI, PI)
		prev = h
	giro = absf(giro)
	var cuerda := pts[pts.size() - 1] - pts[0]
	var recto := cuerda.length() / largo
	if giro >= GIRO_CIRC or (giro >= 4.0 and recto < 0.3): return "circulo"
	if giro >= GIRO_SEMI and recto < 0.9: return "semi"
	if recto >= RECTO or giro < 1.1:
		if absf(cuerda.x) >= absf(cuerda.y): return "der" if cuerda.x > 0.0 else "izq"
		return "abajo" if cuerda.y > 0.0 else "arriba"
	return "semi"

func _input(ev: InputEvent) -> void:
	if not activo or not is_visible_in_tree(): return
	if ev is InputEventScreenTouch:
		if ev.pressed and _dedo < 0:
			_dedo = ev.index
			_pts = PackedVector2Array([ev.position])
		elif not ev.pressed and ev.index == _dedo:
			_suelta()
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		if ev.index == _dedo: _pts.append(ev.position)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_raton = true
			_pts = PackedVector2Array([ev.position])
		elif _raton:
			_raton = false
			_suelta()
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and _raton:
		_pts.append(ev.position)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var t := ""
		match ev.keycode:
			KEY_LEFT, KEY_A: t = "izq"
			KEY_RIGHT, KEY_D: t = "der"
			KEY_UP, KEY_W: t = "arriba"
			KEY_DOWN, KEY_S: t = "abajo"
			KEY_Q: t = "semi"
			KEY_E: t = "circulo"
			KEY_SPACE: t = "toque"
		if t != "":
			inyecta(t)
			get_viewport().set_input_as_handled()

func _suelta() -> void:
	_dedo = -1
	var t := clasifica(_pts, get_viewport_rect().size.y)
	_estelas.append([_pts.duplicate(), 0.0, t])
	_pts = PackedVector2Array()
	gesto.emit(t)

## Como si el jugador lo hubiera dibujado (teclado y pruebas).
func inyecta(tipo: String) -> void:
	gesto.emit(tipo)

func suelta_dedos() -> void:
	_dedo = -1
	_raton = false
	_pts = PackedVector2Array()

func _process(dt: float) -> void:
	for e: Array in _estelas: e[1] += dt / maxf(Engine.time_scale, 0.05)
	_estelas = _estelas.filter(func(e): return e[1] < 0.45)
	queue_redraw()

func _draw() -> void:
	var g := get_viewport_rect().size.y / 720.0
	for e: Array in _estelas:
		var a := 1.0 - float(e[1]) / 0.45
		_traza(e[0], a, g)
		if e[2] == "toque" and (e[0] as PackedVector2Array).size() > 0:
			draw_arc((e[0] as PackedVector2Array)[0], (18.0 + 46.0 * (1.0 - a)) * g, 0.0, TAU, 28, Color(color, a * 0.8), 4.0 * g, true)
	_traza(_pts, 1.0, g)

func _traza(p: PackedVector2Array, a: float, g: float) -> void:
	if p.size() < 2: return
	draw_polyline(p, Color(color, 0.22 * a), 22.0 * g, true)
	draw_polyline(p, Color(color, 0.55 * a), 10.0 * g, true)
	draw_polyline(p, Color(1, 1, 1, 0.95 * a), 3.5 * g, true)
