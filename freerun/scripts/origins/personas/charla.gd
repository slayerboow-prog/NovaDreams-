class_name CharlaPersona
extends Node
## UNA CONVERSACIÓN CARA A CARA. Cámara propia que cambia de plano con quien habla, respuestas que se tocan y memoria de lo que se contestó.
## Nada se detiene alrededor: el personaje sigue respirando, mirando y moviéndose. Al acabar se devuelve todo como estaba.

signal acaba
signal contesta(id: String, recuerda: String)

const H := preload("res://scripts/ui/hud_estilo.gd")
const AZUL := Color("5cc4ff")
const CPS := 44.0

var game: Node
var p: Persona
var guion := {}                             # id -> {"d": [[quién, texto, ánimo, gesto]], "op": [[texto, a dónde, qué recuerda]], "sigue": id}
var nombre := ""
var id := ""
var n := 0
var t := 0.0
var _cam := Camera3D.new()
var _capa := CanvasLayer.new()
var _ui := Control.new()
var _zonas := []
var _antes: Callable
var _plano := ""
var _plano_t := 0.0
var _a := 0.0
var _lado := 1.0
var _fin := false
var _baja := 0.0                          # con respuestas en pantalla, la cara sube para que no la tapen
var _hud := []
var _luz := OmniLight3D.new()

static func abre(g: Node, quien: Persona, g_: Dictionary, desde: String, como: String) -> CharlaPersona:
	var c := CharlaPersona.new()
	c.game = g
	c.p = quien
	c.guion = g_
	c.nombre = como
	g.add_child(c)
	c._pon(desde)
	return c

func _ready() -> void:
	_antes = game.router.scripted
	game.router.scripted = _quieta
	game.ui.show_hud(false)
	add_child(_cam)
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_luz.omni_range = 5.0
	_luz.light_energy = 0.55
	_luz.light_color = Color(1.0, 0.93, 0.84)
	_luz.position = Vector3(0.7, 0.5, 0.0)
	_cam.add_child(_luz)
	_capa.layer = 9
	add_child(_capa)
	_capa.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.gui_input.connect(_toca)
	_ui.draw.connect(_dibuja)
	# el lado de la cámara donde no hay nada en medio
	var d := _suyo() - _mio()
	d.y = 0.0
	_lado = 1.0 if _libre(_mio(), _mio() + d.normalized().cross(Vector3.UP) * 1.2) else -1.0

func _quieta(i: InputIntent, _f: int) -> void:
	i.jump_pressed = false
	i.jump_held = false
	i.flick = Vector2.ZERO
	i.sprint = false
	i.action_pressed = false
	i.move = Vector2.ZERO

func _mio() -> Vector3:
	return game.player.global_position + Vector3(0, 1.62, 0)

func _suyo() -> Vector3:
	return p.sitio() + Vector3(0, p.alto, 0)

func _libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [game.player.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func linea() -> Array:
	return guion[id].d[n] if n < (guion[id].d as Array).size() else []

func opciones() -> Array:
	return guion[id].get("op", []) if n >= (guion[id].d as Array).size() - 1 and _dicho() else []

func _dicho() -> bool:
	return linea().is_empty() or t * CPS >= String(linea()[1]).length()

func _pon(que: String) -> void:
	id = que
	n = 0
	_empieza()

func _empieza() -> void:
	t = 0.0
	var l := linea()
	if l.is_empty(): return
	if l[0] != "TÚ":
		p.habla(String(l[1]).length() / CPS)
		if l.size() > 2 and l[2] != "": p.siente(l[2])
		if l.size() > 3 and l[3] != "": p.haz(l[3], 0.45)
	else: p.calla()
	# plano: quien habla, de cerca; al abrir, los dos; y nunca dos veces seguidas el mismo
	var nuevo := "dos" if _plano == "" else ("ella" if l[0] != "TÚ" and _plano != "ella" else ("cerca" if l[0] != "TÚ" else "tu"))
	if nuevo != _plano:
		_plano = nuevo
		_plano_t = 0.0

func elige(i: int) -> void:
	var o := opciones()
	if i < 0 or i >= o.size(): return
	contesta.emit(id, String(o[i][2]) if o[i].size() > 2 else "")
	_pon(o[i][1])

func sigue() -> void:
	if _fin: return
	if not _dicho():
		t = 999.0
		p.calla()
		return
	if not opciones().is_empty(): return
	if n + 1 < (guion[id].d as Array).size():
		n += 1
		_empieza()
	elif guion[id].has("sigue"): _pon(guion[id].sigue)
	else: cierra()

func cierra() -> void:
	if _fin: return
	_fin = true
	p.calla()
	if is_instance_valid(game):
		game.router.scripted = _antes
		game.ui.show_hud(true)
		game.camera.cam.make_current()
		game.camera.snap()
	acaba.emit()
	queue_free()

func _process(dt: float) -> void:
	if _fin: return
	t += dt
	_plano_t += dt
	_a = minf(_a + dt * 3.0, 1.0)
	_baja = lerpf(_baja, 0.045 * opciones().size(), 1.0 - exp(-dt * 5.0))
	_enfoca()
	if not _cam.current: _cam.make_current()
	_ui.queue_redraw()

## Cuatro planos, con un acercamiento muy lento. Si algo se mete en medio, la cámara se adelanta hasta quedar libre.
func _enfoca() -> void:
	var a := _mio()
	var b := _suyo()
	var d := (b - a) * Vector3(1, 0, 1)
	d = d.normalized() if d.length() > 0.05 else Vector3.FORWARD
	var l := d.cross(Vector3.UP) * _lado
	var k := smoothstep(0.0, 9.0, _plano_t) * 0.16
	var pos := a
	var mira := b
	var fov := 34.0
	match _plano:
		"dos":                               # por encima del hombro
			pos = a - d * (1.25 - k) + l * 0.62 + Vector3(0, 0.16, 0)
			mira = b + Vector3(0, -0.10, 0) - l * 0.10
			fov = 40.0
		"ella":
			pos = b - d * (1.45 - k) + l * 0.62 + Vector3(0, -0.02, 0)
			mira = p.cara().lerp(b, 0.4) + Vector3(0, 0.02, 0) + l * 0.06
		"cerca":                             # del otro lado, más bajo: la cresta contra el cielo
			pos = b - d * (1.15 - k) + l * 0.95 + Vector3(0, -0.30, 0)
			mira = p.cara().lerp(b, 0.4) + Vector3(0, 0.06, 0)
			fov = 32.0
		"tu":
			pos = a + d * (1.30 - k) + l * 0.75 + Vector3(0, 0.02, 0)
			mira = a + Vector3(0, -0.04, 0)
	var q := PhysicsRayQueryParameters3D.create(mira, pos, 1)
	q.exclude = [game.player.get_rid()]
	var h := p.get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty(): pos = (h.position as Vector3).lerp(mira, 0.12)
	_cam.fov = fov
	_cam.look_at_from_position(pos, mira - Vector3(0, 0.06 + _baja, 0))

# ------------------------------------------------ pantalla

func _toca(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	for z: Array in _zonas:
		if (z[0] as Rect2).grow(6).has_point(e.position):
			elige(z[1])
			return
	sigue()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo): return
	match e.keycode:
		KEY_1, KEY_2, KEY_3: elige(e.keycode - KEY_1)
		KEY_SPACE, KEY_ENTER, KEY_E: sigue()
		_: return
	get_viewport().set_input_as_handled()

func _dibuja() -> void:
	_zonas.clear()
	var z := _ui.size
	var s := clampf(minf(z.y / 720.0, z.x / 1280.0), 0.4, 3.0)
	var b := 58.0 * s * _a                    # bandas de cine
	_ui.draw_rect(Rect2(0, 0, z.x, b), Color.BLACK)
	_ui.draw_rect(Rect2(0, z.y - b, z.x, b), Color.BLACK)
	var l := linea()
	if l.is_empty(): return
	var an := minf(860.0 * s, z.x - 120.0 * s)
	var x := (z.x - an) * 0.5
	var fs := int(29 * s)
	var op := opciones()
	var y := z.y - b - 128.0 * s
	if not op.is_empty(): y = z.y - b - (100.0 + 62.0 * op.size()) * s
	var g := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.62)])
	_ui.draw_polygon(PackedVector2Array([Vector2(0, y - 90 * s), Vector2(z.x, y - 90 * s), Vector2(z.x, z.y - b), Vector2(0, z.y - b)]), g)
	var suyo: bool = l[0] != "TÚ"
	H.txt(_ui, Vector2(x, y), nombre if suyo else "TÚ", int(20 * s), AZUL if suyo else H.ORO, 0.10)
	var f := H.letra(fs, 0.0, 600, false)
	var tp := TextParagraph.new()
	tp.add_string(l[1], f, fs)
	tp.width = an
	var van := 0
	var yy := y + 12.0 * s
	for i in tp.get_line_count():
		var r := tp.get_line_range(i)
		var li := String(l[1]).substr(r.x, r.y - r.x).strip_edges(false, true).left(maxi(int(t * CPS) - van, 0))
		van += r.y - r.x
		if li != "":
			_ui.draw_string_outline(f, Vector2(x, yy + f.get_ascent(fs)), li, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.14)), Color(0.01, 0.02, 0.05, 0.6))
			_ui.draw_string(f, Vector2(x, yy + f.get_ascent(fs)), li, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, H.BLANCO)
		yy += tp.get_line_size(i).y + fs * 0.10
	for i in op.size():
		var r := Rect2(x, z.y - b - (10.0 + 62.0 * (op.size() - i)) * s, an, 54.0 * s)
		_ui.draw_colored_polygon(H.tumbado(r, 0.2), Color(H.NOCHE.lightened(0.04), 0.90))
		H.contorno(_ui, H.tumbado(r, 0.2), Color(H.ORO, 0.75), 2.0 * s)
		H.txt(_ui, r.position + Vector2(34, 36) * s, op[i][0], int(23 * s), H.BLANCO, 0.0, 700, false)
		_zonas.append([r, i])
	if op.is_empty() and _dicho(): H.rombo(_ui, Vector2(x + an, yy - 8 * s), (6.0 + sin(t * 4.0)) * s, H.ORO)
