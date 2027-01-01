class_name BotonesCombate
extends CanvasLayer
## LOS BOTONES DEL COMBATE LIBRE (opción A de Sebastián): ATACAR, ESQUIVAR y FUSIÓN, al lado de los mortales. Solo salen en Origins
## y con enemigos cerca. No tocan ni mueven ningún botón del juego: se colocan en el hueco que dejan. Teclado: J, K y L.
signal boton(nombre: String)
const SITIOS := {"atacar": [Vector2(-351, -94), 64.0], "esquivar": [Vector2(-479, -17), 46.0], "fusion": [Vector2(-479, -136), 46.0]}      # desde SALTO
const TONOS := {"atacar": Color(1.0, 0.69, 0.24), "esquivar": Color(0.35, 0.75, 1.0), "fusion": Color(0.67, 0.35, 1.0)}
const LETRA := "res://assets/fonts/BarlowCondensed-800.woff2"

var visto := 0.0                           # 0..1: entran y salen suaves
var quiere := false
var energia := 0.0                         # 0..1: lo que falta para la fusión
var fusionado := false
var con_fusion := true                     # false: todavía no la has descubierto en la historia, y el botón no sale
var vida := 1.0
var vida_lenta := 1.0
var enemigos: Array = []                   # [{p: Vector3, vida, nombre, aviso}] los pone el combate
var combo := 0
var contra := 0.0                          # > 0: es el momento de contraatacar (ATACAR se enciende)
var _combo_t := 9.0
var _letrero := ""
var _letrero_t := 9.0
var _letrero_c := Color.WHITE
var _rojo := 0.0
var _pulsa := {"atacar": 9.0, "esquivar": 9.0, "fusion": 9.0}
var _tactil: Control
var _pint: Control
var _f: Font
var _t := 0.0
var _emblema: Texture2D

static func pon(padre: Node, game: Node) -> BotonesCombate:
	var b := BotonesCombate.new()
	b.layer = 9
	for n: Node in game.find_children("*", "Control", true, false):
		if n.get_script() != null and String((n.get_script() as Script).resource_path).ends_with("touch_controls.gd"): b._tactil = n
	padre.add_child(b)
	return b

func _ready() -> void:
	_f = load(LETRA)
	_emblema = load("res://assets/formas/emblema/emblema.png")
	_pint = Control.new()
	_pint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pint.draw.connect(_dibuja)
	add_child(_pint)

func _esc() -> float:
	return float(_tactil._s()) if is_instance_valid(_tactil) else _pint.size.y / 720.0

func centro(n: String) -> Vector2:
	var s := _esc()
	var v: Vector2 = SITIOS[n][0] * s
	if Settings.left_handed: v.x = -v.x
	if is_instance_valid(_tactil):
		if _tactil.giro_separate(): v.x += (180.0 if Settings.left_handed else -180.0) * s      # con el joystick GIRO aparte, al otro lado
		return _tactil.get_global_transform_with_canvas() * (_tactil._jump_center() + v)
	return _pint.size - Vector2(118, 108) * s + v

func radio(n: String) -> float:
	return float(SITIOS[n][1]) * _esc()

func _input(e: InputEvent) -> void:
	if visto < 0.5: return
	if e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed:
		for n: String in SITIOS:
			if n == "fusion" and not con_fusion: continue
			if (e as InputEventScreenTouch).position.distance_to(centro(n)) < radio(n) * 1.12:
				pulsa(n)
				get_viewport().set_input_as_handled()
				return
	elif e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		var n: String = {KEY_J: "atacar", KEY_K: "esquivar", KEY_L: "fusion"}.get((e as InputEventKey).keycode, "")
		if n != "" and (n != "fusion" or con_fusion): pulsa(n)

func pulsa(n: String) -> void:
	_pulsa[n] = 0.0
	boton.emit(n)

func golpeado() -> void: _rojo = 1.0
func letrero(tx: String, c: Color) -> void:
	_letrero = tx; _letrero_c = c; _letrero_t = 0.0
func suma_combo() -> void:
	combo += 1; _combo_t = 0.0

func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	_t += real
	visto = move_toward(visto, 1.0 if quiere else 0.0, real / 0.25)
	for n: String in _pulsa: _pulsa[n] += real
	_letrero_t += real; _combo_t += real
	if _combo_t > 2.4: combo = 0
	_rojo = move_toward(_rojo, 0.0, real * 2.2)
	vida_lenta = lerpf(vida_lenta, vida, 1.0 - exp(-real * 3.0))
	_pint.visible = visto > 0.01
	if _pint.visible: _pint.queue_redraw()

func _texto(tx: String, p: Vector2, tam: float, c: Color, centrado := true) -> void:
	var an := _f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam)).x
	var q := p - Vector2(an * 0.5 if centrado else 0.0, 0)
	_pint.draw_string_outline(_f, q, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam), int(tam * 0.22), Color(0, 0, 0, 0.75 * c.a))
	_pint.draw_string(_f, q, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam), c)

func _barra(r: Rect2, v: float, lenta: float, c: Color, a: float) -> void:
	_pint.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.62 * a))
	_pint.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lenta, 0, 1), r.size.y)), Color(1, 1, 1, 0.55 * a))
	_pint.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), Color(c, a))
	_pint.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y * 0.35)), Color(1, 1, 1, 0.18 * a))

func _dibuja() -> void:
	var s := _esc(); var a := visto
	var tam := _pint.size
	if _rojo > 0.01:                                         # te han dado: los bordes, en rojo
		var g := 120.0 * s * _rojo
		for q: Array in [[Rect2(0, 0, tam.x, g), 0], [Rect2(0, tam.y - g, tam.x, g), 1]]:
			var r: Rect2 = q[0]; var c0 := Color(0.9, 0.05, 0.02, 0.5 * _rojo); var c1 := Color(0.9, 0.05, 0.02, 0.0)
			var ar: PackedColorArray = [c0, c0, c1, c1] if q[1] == 0 else [c1, c1, c0, c0]
			_pint.draw_polygon([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)], ar)
	# tu vida, abajo en el centro
	var bw := 330.0 * s
	_barra(Rect2(tam.x * 0.5 - bw * 0.5, tam.y - 40.0 * s, bw, 12.0 * s), vida, vida_lenta, Color(0.35, 0.92, 0.5) if vida > 0.3 else Color(1.0, 0.35, 0.25), a)
	# las de ellos, sobre su cabeza
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		for e: Dictionary in enemigos:
			if float(e.vida) <= 0.0 or cam.is_position_behind(e.p): continue
			var p := cam.unproject_position(e.p)
			var w := 92.0 * s
			_barra(Rect2(p.x - w * 0.5, p.y, w, 7.0 * s), e.vida, e.get("lenta", e.vida), Color(1.0, 0.36, 0.26), a)
			if float(e.get("aviso", 0.0)) > 0.0:             # va a pegar: un rombo que se cierra sobre él
				var k := float(e.aviso); var ra := (13.0 + 26.0 * k) * s; var c := p - Vector2(0, 30.0 * s)
				var pu: PackedVector2Array = [c + Vector2(0, -ra), c + Vector2(ra, 0), c + Vector2(0, ra), c + Vector2(-ra, 0), c + Vector2(0, -ra)]
				_pint.draw_polyline(pu, Color(1.0, 0.25, 0.15, a), 3.5 * s, true)
				_pint.draw_colored_polygon([c + Vector2(0, -11 * s), c + Vector2(11 * s, 0), c + Vector2(0, 11 * s), c + Vector2(-11 * s, 0)], Color(1.0, 0.3, 0.2, a))
	if combo > 1 and _combo_t < 2.4:
		var ka := a * smoothstep(2.4, 1.8, _combo_t); var gr := 1.0 + 0.45 * exp(-_combo_t * 10.0)
		_texto("%d" % combo, Vector2(tam.x * 0.80, tam.y * 0.36), 74.0 * s * gr, Color(1.0, 0.82, 0.38, ka))
		_texto("GOLPES", Vector2(tam.x * 0.80, tam.y * 0.36 + 28.0 * s), 24.0 * s, Color(1, 1, 1, ka))
	if _letrero_t < 1.1:
		_texto(_letrero, Vector2(tam.x * 0.5, tam.y * 0.24), 50.0 * s * (1.0 + 0.35 * exp(-_letrero_t * 11.0)), Color(_letrero_c, a * smoothstep(1.1, 0.7, _letrero_t)))
	for n: String in SITIOS:
		if n == "fusion" and not con_fusion: continue
		var c := centro(n); var r := radio(n) * (1.0 - 0.10 * exp(-float(_pulsa[n]) * 9.0)); var tono: Color = TONOS[n]
		var lleno := energia >= 1.0 or fusionado
		if n == "fusion" and not lleno: tono = tono.lerp(Color(0.45, 0.45, 0.5), 0.55)
		for i in 4: _pint.draw_circle(c, r * (1.04 + 0.05 * i), Color(tono, a * 0.10))
		_pint.draw_circle(c, r, Color(0.055, 0.06, 0.08, 0.90 * a))
		_pint.draw_circle(c + Vector2(0, -r * 0.18), r * 0.78, Color(1, 1, 1, 0.035 * a))
		if n == "atacar" and contra > 0.0:
			var on := fmod(_t * 2.2, 1.0)
			_pint.draw_circle(c, r, Color(1.0, 0.72, 0.25, 0.42 * contra * a))
			_pint.draw_arc(c, r * (1.0 + 0.42 * on), 0, TAU, 56, Color(1.0, 0.88, 0.55, (1.0 - on) * contra * a), r * 0.09, true)
		if n == "fusion" and not lleno:
			_pint.draw_arc(c, r * 0.965, 0, TAU, 48, Color(tono, 0.35 * a), r * 0.07, true)
			_pint.draw_arc(c, r * 0.965, -PI * 0.5, -PI * 0.5 + TAU * energia, 48, Color(TONOS[n], a), r * 0.07, true)
		else:
			_pint.draw_arc(c, r * 0.965, 0, TAU, 56, Color(tono, a * (0.75 + 0.25 * sin(_t * 5.0) if n == "fusion" else 1.0)), r * 0.07, true)
		var bl := Color(1, 1, 1, a * (1.0 if n != "fusion" or lleno else 0.5))
		match n:
			"atacar":
				# la espada, en diagonal: hoja partida, guarda de alas y pomo
				var tr := Transform2D(PI * 0.25, c + Vector2(0.02, -0.16) * r)
				var q := func(x: float, y: float) -> Vector2: return tr * (Vector2(x, y) * r)
				for m in [-1.0, 1.0]:
					_pint.draw_colored_polygon([q.call(0.016 * m, 0.16), q.call(0.095 * m, 0.16), q.call(0.080 * m, -0.50), q.call(0.016 * m, -0.68)], bl)
					_pint.draw_colored_polygon([q.call(0.0, 0.17), q.call(0.14 * m, 0.13), q.call(0.30 * m, -0.02), q.call(0.25 * m, 0.17), q.call(0.12 * m, 0.25), q.call(0.0, 0.25)], Color(1.0, 0.82, 0.46, bl.a))
				_pint.draw_line(q.call(0.0, 0.25), q.call(0.0, 0.48), bl, r * 0.075, true)
				_pint.draw_circle(q.call(0.0, 0.52), r * 0.055, Color(1.0, 0.82, 0.46, bl.a))
			"esquivar":
				for k in 2:
					var o := Vector2(-0.06 + 0.30 * k, -0.18) * r
					_pint.draw_polyline([c + o + Vector2(0.10, -0.30) * r, c + o + Vector2(-0.18, 0) * r, c + o + Vector2(0.10, 0.30) * r], bl, r * 0.13, true)
			"fusion":
				var l := r * 1.30
				_pint.draw_texture_rect_region(_emblema, Rect2(c - Vector2(l * 0.5, l * 0.58), Vector2(l * 0.5, l)), Rect2(0, 0, 256, 512), Color(1.0, 0.83, 0.5, bl.a))
				_pint.draw_texture_rect_region(_emblema, Rect2(c - Vector2(0, l * 0.58), Vector2(l * 0.5, l)), Rect2(256, 0, 256, 512), Color(0.78, 0.5, 1.0, bl.a))
		_texto({"atacar": "ATACAR" if contra <= 0.0 else "CONTRA", "esquivar": "ESQUIVAR", "fusion": "FUSIÓN"}[n], c + Vector2(0, r * 0.66), r * 0.34, bl)

var _cajas := {}
func _caja(c: Color, r: float) -> StyleBoxFlat:
	var k := "%d" % int(r)
	if not _cajas.has(k):
		var b := StyleBoxFlat.new(); b.set_corner_radius_all(int(r)); _cajas[k] = b
	(_cajas[k] as StyleBoxFlat).bg_color = c
	return _cajas[k]
