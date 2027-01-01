class_name MandoCombate
extends CanvasLayer
## EL MANDO Y LA PANTALLA DEL COMBATE. Solo existe mientras dura un combate: la palanca (medio lado izquierdo de la
## pantalla), los botones de PUÑO y PATADA (abajo a la derecha), y las dos barras de vida. Con teclado: WASD, J y K.
signal boton(nombre: String)

var palanca := Vector2.ZERO             # x derecha, y adelante
var vida_yo := 1.0
var vida_rival := 1.0
var nombre_rival := "RIVAL"
var golpe := ""                         # el nombre del último golpe que ha dado, un instante
var _golpe_t := 9.0
var chispa := Vector2.ZERO
var _chispa_t := 9.0
var _blanco := 0.0
var _pint: Control
var _dedo_palanca := -1
var _origen := Vector2.ZERO
var _pulsa := {"puno": 0.0, "patada": 0.0}
var forzada: Variant = null             # las pruebas mandan la palanca por aquí
## MODO CINEMÁTICA: sin palanca ni botones de golpe. Solo aparece UN botón, cuando toca y con lo que hay que hacer
## (ESQUIVAR, CONTRAATACAR…), con un aro que se cierra: el tiempo que queda para pulsarlo.
var cine := false
var pide := ""                          # lo que dice el botón ahora ("" = no hay nada que pulsar)
var pide_resto := 1.0                   # 1 → 0: el tiempo que queda
var pide_tono := Color(1.0, 0.82, 0.3)
var vidas := -1                         # en cinemática, las vidas del jugador (≥ 0: se pintan en vez de la barra)
var vidas_max := 3
var _rojo := 0.0
var _late := 0.0
var lento := 0.0                        # 0..1: el tiempo va despacio (líneas de velocidad en los bordes)
var cuenta_pulsa := ""                  # en el forcejeo: "5 / 9"
var seguidos := 0                       # golpes encadenados sin recibir: se ve arriba
var _lento_ya := 0.0

func _ready() -> void:
	layer = 8
	_pint = Control.new()
	_pint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pint.draw.connect(_dibuja)
	add_child(_pint)

func _g() -> float:
	return _pint.get_viewport_rect().size.y / 720.0

func _centro(n: String) -> Vector2:
	var tam := _pint.get_viewport_rect().size
	var g := _g()
	return tam - Vector2(250, 120) * g if n == "puno" else tam - Vector2(118, 214) * g

func _radio() -> float:
	return 62.0 * _g()

func avisa(nombre: String) -> void:
	golpe = nombre
	_golpe_t = 0.0

func impacto(en_pantalla: Vector2, fuerza: float) -> void:
	chispa = en_pantalla
	_chispa_t = 0.0
	_blanco = maxf(_blanco, fuerza * 0.35)

func inyecta(n: String) -> void:
	if _pulsa.has(n):
		_pulsa[n] = 1.0
	_late = 1.0
	boton.emit(n)

func duele() -> void:
	_rojo = 1.0

func _toca(pos: Vector2, dedo: int, baja: bool) -> void:
	var tam := _pint.get_viewport_rect().size
	if cine:
		if baja:
			inyecta("accion")                # toda la pantalla vale: no hay que acertar a un botón pequeño con el golpe encima
		return
	if baja:
		for n: String in ["puno", "patada"]:
			if pos.distance_to(_centro(n)) < _radio() * 1.25:
				inyecta(n)
				return
		if pos.x < tam.x * 0.5 and _dedo_palanca == -1:
			_dedo_palanca = dedo
			_origen = pos
			palanca = Vector2.ZERO
	elif dedo == _dedo_palanca:
		_dedo_palanca = -1
		palanca = Vector2.ZERO

func _arrastra(pos: Vector2, dedo: int) -> void:
	if dedo != _dedo_palanca:
		return
	var v := (pos - _origen) / (70.0 * _g())
	if v.length() > 1.0:
		v = v.normalized()
	palanca = Vector2(v.x, -v.y)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_toca(e.position, e.index, e.pressed)
	elif e is InputEventScreenDrag:
		_arrastra(e.position, e.index)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		_toca(e.position, 99, e.pressed)
	elif e is InputEventMouseMotion and _dedo_palanca == 99:
		_arrastra(e.position, 99)
	elif e is InputEventKey and e.pressed and not e.echo:
		if cine:
			if e.physical_keycode == KEY_J or e.physical_keycode == KEY_SPACE or e.physical_keycode == KEY_K: inyecta("accion")
		elif e.physical_keycode == KEY_J: inyecta("puno")
		elif e.physical_keycode == KEY_K: inyecta("patada")

## La palanca que manda ahora: la de las pruebas, la táctil o el teclado
func lee() -> Vector2:
	if forzada != null:
		return forzada
	if _dedo_palanca != -1:
		return palanca
	var v := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	return v.normalized() if v.length() > 1.0 else v

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	_golpe_t += real
	_chispa_t += real
	_blanco = move_toward(_blanco, 0.0, real * 5.0)
	_rojo = move_toward(_rojo, 0.0, real * 1.8)
	_late = move_toward(_late, 0.0, real * 6.0)
	_lento_ya = move_toward(_lento_ya, lento, real * 6.0)
	for n: String in _pulsa:
		_pulsa[n] = move_toward(float(_pulsa[n]), 0.0, real * 5.0)
	_pint.queue_redraw()

func _dibuja() -> void:
	var c := _pint
	var tam := c.get_viewport_rect().size
	var g := _g()
	if _rojo > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.8, 0.05, 0.03, 0.3 * _rojo))
	if _blanco > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, tam), Color(1, 1, 1, 0.2 * _blanco))
	if cine and _lento_ya > 0.01:                      # el tiempo se frena: los bordes se oscurecen y se estiran en líneas
		var cen := tam * 0.5
		for j in 42:
			var an := float(j) / 42.0 * TAU + sin(float(j) * 12.9898) * 0.2
			var v := Vector2.from_angle(an)
			var r0 := tam.length() * (0.36 + 0.1 * fposmod(float(j) * 0.618 + Time.get_ticks_msec() * 0.0006, 1.0))
			c.draw_line(cen + v * r0, cen + v * tam.length() * 0.62, Color(1, 1, 1, 0.07 * _lento_ya), (2.0 + float(j % 3)) * g, true)
	if cine:                                           # franjas de cine
		c.draw_rect(Rect2(0, 0, tam.x, 40 * g), Color(0, 0, 0, 0.88))
		c.draw_rect(Rect2(0, tam.y - 40 * g, tam.x, 40 * g), Color(0, 0, 0, 0.88))
	# el golpe: estrella de líneas en el punto de contacto
	if _chispa_t < 0.2:
		var a := 1.0 - _chispa_t / 0.2
		for j in 9:
			var v := Vector2.from_angle(j * TAU / 9.0 + 0.3)
			c.draw_line(chispa + v * (14.0 + 70.0 * (1.0 - a)) * g, chispa + v * (50.0 + 130.0 * (1.0 - a)) * g, Color(1.0, 0.93, 0.7, a), 4.0 * g * a + 1.0, true)
	# las vidas
	var f := HudEstilo.recta(int(15 * g), 0.12, 700)
	var ancho := 250.0 * g
	var y0 := 34.0 if cine else 0.0
	c.draw_string(f, Vector2(34, 52 + y0) * g, "MÁXIMO", HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * g), Color(1, 1, 1, 0.9))
	if vidas >= 0:
		for j in vidas_max:
			c.draw_rect(Rect2(Vector2(34 + j * 46, 62 + y0) * g, Vector2(38, 9) * g), Color(0.35, 0.9, 1.0) if j < vidas else Color(1, 1, 1, 0.16))
	else:
		c.draw_rect(Rect2(34 * g, (62 + y0) * g, ancho, 9 * g), Color(1, 1, 1, 0.16))
		c.draw_rect(Rect2(34 * g, (62 + y0) * g, ancho * clampf(vida_yo, 0.0, 1.0), 9 * g), Color(0.35, 0.9, 1.0))
	var x0 := tam.x - 34 * g - ancho
	c.draw_string(f, Vector2(x0, (52 + y0) * g), nombre_rival, HORIZONTAL_ALIGNMENT_RIGHT, ancho, int(15 * g), Color(1, 1, 1, 0.9))
	c.draw_rect(Rect2(x0, (62 + y0) * g, ancho, 9 * g), Color(1, 1, 1, 0.16))
	var q := clampf(vida_rival, 0.0, 1.0)
	c.draw_rect(Rect2(x0 + ancho * (1.0 - q), (62 + y0) * g, ancho * q, 9 * g), Color(1.0, 0.36, 0.22))
	# el nombre del golpe que ha entrado
	if _golpe_t < 0.9 and golpe != "":
		var a := clampf(_golpe_t / 0.06, 0.0, 1.0) * (1.0 - smoothstep(0.55, 0.9, _golpe_t))
		var fa := HudEstilo.recta(int(24 * g), 0.14, 800)
		c.draw_string(fa, Vector2(0, (128 + y0) * g), golpe, HORIZONTAL_ALIGNMENT_CENTER, tam.x, int(24 * g), Color(1, 1, 1, a))
	if cine:
		# el botón de la cinemática: grande, a la derecha, con el aro del tiempo que queda
		if pide != "":
			var o := Vector2(tam.x * 0.78, tam.y * 0.60)
			var r0 := (78.0 + 9.0 * _late) * g
			c.draw_circle(o, r0 + 15 * g, Color(0.02, 0.04, 0.08, 0.62))
			c.draw_arc(o, r0 + 15 * g, 0.0, TAU, 64, Color(1, 1, 1, 0.16), 5.0 * g, true)
			c.draw_arc(o, r0 + 15 * g, -PI * 0.5, -PI * 0.5 + TAU * clampf(pide_resto, 0.0, 1.0), 64, pide_tono, 6.0 * g, true)
			c.draw_circle(o, r0 * 0.86, Color(pide_tono.r, pide_tono.g, pide_tono.b, 0.2 + 0.2 * _late))
			var fp := HudEstilo.recta(int(19 * g), 0.1, 800)
			c.draw_string(fp, o + Vector2(-r0 * 1.4, 7 * g), pide, HORIZONTAL_ALIGNMENT_CENTER, r0 * 2.8, int(19 * g), Color(1, 1, 1))
			if cuenta_pulsa != "":
				c.draw_string(fp, o + Vector2(-r0 * 1.4, 34 * g), cuenta_pulsa, HORIZONTAL_ALIGNMENT_CENTER, r0 * 2.8, int(16 * g), Color(1, 1, 1, 0.85))
		if seguidos >= 2:
			var fs := HudEstilo.recta(int(20 * g), 0.12, 800)
			c.draw_string(fs, Vector2(34 * g, (112 + y0) * g), "x%d SEGUIDOS" % seguidos, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * g), Color(1.0, 0.85, 0.3))
		return
	# la palanca, donde se apoyó el dedo
	if _dedo_palanca != -1:
		c.draw_arc(_origen, 70.0 * g, 0.0, TAU, 48, Color(1, 1, 1, 0.28), 2.5 * g, true)
		c.draw_circle(_origen + Vector2(palanca.x, -palanca.y) * 70.0 * g, 26.0 * g, Color(1, 1, 1, 0.34))
	# los dos botones
	var fb := HudEstilo.recta(int(15 * g), 0.12, 800)
	for n: String in ["puno", "patada"]:
		var o := _centro(n)
		var p := float(_pulsa[n])
		var col := Color(0.55, 0.9, 1.0) if n == "puno" else Color(1.0, 0.82, 0.3)
		var r := _radio() * (1.0 - 0.08 * p)
		c.draw_circle(o, r, Color(0.02, 0.04, 0.08, 0.5 + 0.25 * p))
		c.draw_arc(o, r, 0.0, TAU, 56, Color(col.r, col.g, col.b, 0.75 + 0.25 * p), (3.0 + 3.0 * p) * g, true)
		c.draw_string(fb, o + Vector2(-r, 6 * g), "PUÑO" if n == "puno" else "PATADA", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(15 * g), Color(1, 1, 1, 0.95))
