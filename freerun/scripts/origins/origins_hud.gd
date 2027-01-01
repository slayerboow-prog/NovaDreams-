class_name OriginsHud
extends Control
## ORIGINS · interfaz de la misión: objetivo (arriba, junto a la pausa), marcador del destino, sellos
## encendidos, diálogos, cartel de región, recompensa y fundidos.

const H := preload("res://scripts/ui/hud_estilo.gd")
const NAVY := Color(HudEstilo.NOCHE, 0.72)
const LINE_CPS := 26.0

var run: OriginsRun
var dialogo: Dialogo                       # conversaciones de la campaña (LA RUNA DEL ORIGEN)
var room := -1
var _layer: CanvasLayer
var _title := ""
var _goal := ""
var _obj_t := 0.0
var _lines: Array = []
var _line_t := 0.0
var _flash := ""
var _flash_t := 0.0
var _hint_t := 0.0
var _hint := ""
var _card: Array = []
var _card_t := 0.0
var _fade := 0.0
var _fade_to := 0.0
var _fade_s := 1.0
var _shake := 0.0
var _reward: Array = []
var _rew_t := 0.0
var _room_t := 0.0
var _last_room := -1
var _t := 0.0
var _pre := Vector2i.ZERO                  # Precursores: los que se llevan y los que hay
var _pre_t := 0.0
var _toque: Button

func attach(r: OriginsRun) -> void:
	run = r
	_layer = CanvasLayer.new()
	_layer.layer = 6
	run.game.add_child(_layer)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(self)
	dialogo = Dialogo.new()
	dialogo.ocupado = func() -> bool: return not _lines.is_empty() or (not _card.is_empty() and _card_t < 4.0) or _fade > 0.05
	dialogo.quieto = func() -> bool: return not is_instance_valid(run.game) or run.game.in_menu
	_layer.add_child(dialogo)
	_toque = Button.new()                       # tocar el objetivo abre el Atlas
	_toque.flat = true
	_toque.focus_mode = Control.FOCUS_NONE
	_toque.visible = false
	for e: String in ["normal", "hover", "pressed", "focus"]: _toque.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	_toque.pressed.connect(func() -> void: Atlas.abre(run.game, "diario"))
	_layer.add_child(_toque)

func close() -> void:
	_layer.queue_free()

func objective(t: String, g: String) -> void:
	if t != _title:
		_obj_t = 0.0
	_title = t
	_goal = g

func talk(l: Array) -> void:
	_lines = l.duplicate()
	_line_t = 0.0

## Nadie habla y no hay cartel a medias
func callado() -> bool:
	return _lines.is_empty() and _flash_t <= 0.0

func flash(s: String) -> void:
	_flash = s
	_flash_t = AVISO

func precursor(n: int, de: int) -> void:
	_pre = Vector2i(n, de)
	_pre_t = 4.0

func hint(s: String) -> void:
	_hint = s
	_hint_t = 2.0

func title_card(a: String, b: String) -> void:
	_card = [a, b]
	_card_t = 0.0

func reward(secs: float, falls: int) -> void:
	_reward = [secs, falls]
	_rew_t = 0.0

func fade_to(v: float, secs: float) -> void:
	_fade_to = v
	_fade_s = maxf(secs, 0.01)

func shake(v: float) -> void:
	_shake = maxf(_shake, v * 0.8)

func _process(dt: float) -> void:
	if run == null or not is_instance_valid(run.game):
		return
	visible = not run.game.in_menu
	_t += dt
	_obj_t += dt
	_flash_t = maxf(_flash_t - dt, 0.0)
	_hint_t = maxf(_hint_t - dt, 0.0)
	_pre_t = maxf(_pre_t - dt, 0.0)
	_card_t += dt
	_rew_t += dt
	_room_t += dt
	_fade = move_toward(_fade, _fade_to, dt / _fade_s)
	if room != _last_room:
		_last_room = room
		_room_t = 0.0
	if not _lines.is_empty():
		_line_t += dt
		if _line_t > 1.6 + String(_lines[0][1]).length() / LINE_CPS * 1.35:
			_lines.pop_front()
			_line_t = 0.0
	if _shake > 0.0:
		_shake = maxf(_shake - dt * 0.9, 0.0)
		var c: Camera3D = run.game.camera.cam
		if c:
			c.h_offset = sin(_t * 61.0) * 0.05 * _shake
			c.v_offset = cos(_t * 73.0) * 0.05 * _shake
	queue_redraw()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_N and is_instance_valid(run.game) and not run.game.in_menu and not run.game.paused:
		get_viewport().set_input_as_handled()
		Atlas.abre(run.game)

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

func _panel(r: Rect2, a := 1.0) -> void:
	H.panel(self, r, _s(), a, false, 0.78)

func _draw() -> void:
	if run == null or not is_instance_valid(run.root):
		return
	var s := _s()
	# el arte de la botonera ocupa las esquinas de abajo: todo esto va arriba y en el centro
	var x := 134.0 * s
	var fs := int(18 * s)
	while H.mide(_goal, fs, 0.0, 600, false) > size.x * 0.5 - 455.0 * s and fs > int(13 * s):
		fs -= 1                                 # un objetivo largo no llega a la barra de nivel
	var w := maxf(H.mide(_goal, fs, 0.0, 600, false), H.mide(_title, int(16 * s), 0.08, 700, false)) + 84.0 * s
	var slide := 1.0 - pow(1.0 - clampf(_obj_t / 0.4, 0.0, 1.0), 3.0)
	var r := Rect2(Vector2(x - (1.0 - slide) * 60.0 * s, 12 * s), Vector2(w, 58 * s))
	_panel(r, slide)
	_toque.position = r.position; _toque.size = r.size; _toque.visible = _fade < 0.5
	H.rombo(self, r.position + Vector2(28, 29) * s, 15.0 * s, H.ORO, slide)
	H.txt(self, r.position + Vector2(54, 23) * s, _title, int(16 * s), Color(H.ORO, slide), 0.08, 700, false)
	H.txt(self, r.position + Vector2(54, 46) * s, _goal, fs, Color(H.BLANCO, slide), 0.0, 600, false)
	if run.inside and not run.temple.escaping:     # sellos encendidos, bajo el objetivo y encima de la puntuación
		for i in 7:
			var c := Vector2(r.end.x + (16 + i * 24) * s, r.position.y + 29 * s)
			var on: bool = run.temple.seals[i]
			var q := 9.0 * s
			var p := PackedVector2Array([c + Vector2(0, -q), c + Vector2(q, 0), c + Vector2(0, q), c + Vector2(-q, 0)])
			draw_colored_polygon(p, SealTemple.BLUE if on else Color(H.NOCHE, 0.7))
			H.contorno(self, p, SealTemple.BLUE.lightened(0.4) if on else H.LINEA, maxf(1.4 * s, 1.0))
	_draw_marker(s)
	if room >= 0 and _room_t < 4.5 and not run.temple.seals[room]:
		var a := clampf(_room_t * 3.0, 0, 1) * clampf(4.5 - _room_t, 0, 1)
		_center("SALA DEL %s" % SealTemple.NAMES[room], size.y * 0.2, int(34 * s), Color(1, 1, 1, a))
		_center(SealTemple.HINTS[room], size.y * 0.2 + 32 * s, int(19 * s), Color(H.ORO, a))
	if _pre_t > 0.0:
		_draw_precursor(s)
	if _flash_t > 0.0:
		_draw_aviso(s)
	if _hint_t > 0.0:
		_center(_hint, size.y * 0.64, int(20 * s), Color(1, 1, 1, clampf(_hint_t, 0, 1)))
	if not _lines.is_empty():
		_draw_talk(s)
	if not _card.is_empty() and _card_t < 4.0:
		var a2 := clampf(_card_t * 1.6, 0, 1) * clampf((4.0 - _card_t) * 1.4, 0, 1)
		_center(_card[0], size.y * 0.42, int(64 * s), Color(1, 1, 1, a2))
		_center(_card[1], size.y * 0.42 + 42 * s, int(24 * s), Color(H.ORO, a2))
	if not _reward.is_empty() and _rew_t > 8.0 and _rew_t < 16.0:
		_draw_reward(s)
	if _fade > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.01, _fade))

## Aviso del centro (CAÍDA LIMPIA…): letra recta, gruesa y espaciada, en oro. Entra con un golpe (llega grande y se asienta)
## mientras un trazo de luz lo cruza por debajo; se va subiendo un poco, con las letras abriéndose.
const AVISO := 2.6
func _draw_aviso(s: float) -> void:
	var t := AVISO - _flash_t                              # lo que lleva
	var entra := 1.0 - pow(1.0 - clampf(t / 0.28, 0.0, 1.0), 3.0)
	var sale := clampf(_flash_t / 0.45, 0.0, 1.0)
	var a := clampf(t / 0.10, 0.0, 1.0) * sale
	var fa := int(30 * s)
	var aire := 0.10 + 0.16 * (1.0 - sale)
	var ancho := H.mide_recta(_flash, fa, aire)
	var c := Vector2(size.x * 0.5, size.y * 0.3 - (1.0 - sale) * 10.0 * s)
	var k := lerpf(1.45, 1.0, entra)
	# un trazo de luz cruza bajo las letras al llegar
	var paso := clampf(t / 0.5, 0.0, 1.0)
	if paso < 1.0:
		var m := ancho * 0.75
		var x := lerpf(-m, m, paso)
		var b := sin(paso * PI) * a
		for i in 6:
			var u := i / 6.0
			draw_line(c + Vector2(x - m * 0.5 * (1.0 - u), 12 * s), c + Vector2(x - m * 0.5 * (1.0 - u) + m * 0.085, 12 * s), Color(1.0, 0.86, 0.45, b * u * 0.8), maxf(2.0 * s, 1.0))
		draw_circle(c + Vector2(x, 12 * s), 3.2 * s, Color(1.0, 0.97, 0.85, b))
	draw_line(c + Vector2(-ancho * 0.5 * entra, 12 * s), c + Vector2(ancho * 0.5 * entra, 12 * s), Color(H.ORO, 0.45 * a), maxf(1.2 * s, 1.0))
	draw_set_transform(c, 0.0, Vector2(k, k))
	H.txt_recta(self, Vector2(-ancho * 0.5, 0), _flash, fa, Color(H.ORO.lerp(Color.WHITE, 0.6 * (1.0 - entra)), a), aire)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _center(t: String, y: float, fs: int, c: Color) -> void:
	H.centro(self, Vector2(size.x * 0.5, y), t, fs, c, 0.03)

## Al coger un Precursor: el cristal en su aro y la cuenta, arriba en el centro
func _draw_precursor(s: float) -> void:
	var a := clampf((4.0 - _pre_t) * 6.0, 0, 1) * clampf(_pre_t * 2.0, 0, 1)
	var t := str(_pre.x)                      # los que se llevan para entregar
	var w := maxf(H.mide(t, int(26 * s), 0.03), H.mide(Precursores.NOMBRES, int(14 * s), 0.05)) + 92.0 * s
	var r := Rect2(Vector2((size.x - w) * 0.5, 132 * s), Vector2(w, 60 * s))
	_panel(r, a)
	var c := r.position + Vector2(36, 30) * s
	var late := 1.0 + 0.35 * clampf(_pre_t - 3.6, 0, 0.4) / 0.4
	draw_arc(c, 18.0 * s * late, 0, TAU, 32, Color(H.ORO, a), 3.0 * s, true)
	var q := Vector2(7, 13) * s * late
	draw_colored_polygon(PackedVector2Array([c - Vector2(0, q.y), c + Vector2(q.x, 0), c + Vector2(0, q.y), c - Vector2(q.x, 0)]), Color(SealTemple.BLUE.lightened(0.25), a))
	H.txt(self, r.position + Vector2(68, 22) * s, Precursores.NOMBRES, int(14 * s), Color(H.ORO, a), 0.05)
	H.txt(self, r.position + Vector2(68, 49) * s, t, int(26 * s), Color(H.BLANCO, a), 0.03)

func _draw_talk(s: float) -> void:
	var l: Array = _lines[0]
	var full := String(l[1])
	var fs := int(21 * s)
	# La frase se parte en renglones cortos y el cuadro crece hacia arriba: con los controles táctiles en pantalla solo
	# queda libre el centro de abajo (a la izquierda está la palanca; a la derecha, los botones), y ahí cabe poco de ancho
	var tactil: bool = run.game.ui.touch.visible
	var ancho := minf(size.x * (0.44 if tactil else 0.56), 820.0 * s)
	var renglones := _parte(full, fs, ancho - 52 * s)
	var w := 52 * s
	for r0: String in renglones:
		w = maxf(w, H.mide(r0, fs, 0.0, 600, false) + 52 * s)
	w = maxf(w, 240 * s)
	var alto := (40 + 27 * renglones.size() + 12) * s
	var cx := size.x * (0.465 if tactil else 0.5)
	var r := Rect2(Vector2(cx - w * 0.5, size.y * 0.82 - alto), Vector2(w, alto))
	_panel(r)
	var echo := String(l[0]) in ["EL ECO", Precursores.VOZ]
	H.txt(self, r.position + Vector2(26, 26) * s, String(l[0]), int(17 * s), SealTemple.BLUE.lightened(0.3) if echo else H.ORO, 0.04)
	var quedan := int(_line_t * LINE_CPS * 1.6)                 # se va escribiendo, renglón a renglón
	var y := 54.0
	for r0: String in renglones:
		if quedan <= 0:
			break
		H.txt(self, r.position + Vector2(26, y) * s, r0.left(quedan), fs, H.BLANCO, 0.0, 600, false)
		quedan -= r0.length() + 1
		y += 27.0

## Parte un texto en renglones que no pasen de `ancho` píxeles, sin cortar palabras
func _parte(t: String, fs: int, ancho: float) -> Array:
	var out: Array = []
	var linea := ""
	for palabra: String in t.split(" ", false):
		var prueba := palabra if linea == "" else linea + " " + palabra
		if linea != "" and H.mide(prueba, fs, 0.0, 600, false) > ancho:
			out.append(linea)
			linea = palabra
		else:
			linea = prueba
	if linea != "":
		out.append(linea)
	return out

func _draw_marker(s: float) -> void:
	var m = run.marker()
	if m == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p: Vector3 = m
	var d := p.distance_to(run.player.global_position)
	if d < 4.0:
		return
	var q := Vector2.ZERO
	if cam.is_position_behind(p):
		var lx := cam.to_local(p).x
		q = Vector2(size.x - 60 * s if lx > 0.0 else 60 * s, size.y * 0.42)
	else:
		q = cam.unproject_position(p)
	q = q.clamp(Vector2(60 * s, 130 * s), Vector2(size.x - 60 * s, size.y * 0.62))
	if run.game.ui.touch.visible and q.y > size.y * 0.32:      # no se mete entre los botones ni bajo la palanca
		q.x = clampf(q.x, 300 * s, size.x - 500 * s)
	H.rombo(self, q, 17.0 * s)
	H.centro(self, q + Vector2(0, 38) * s, H.metros(d), int(18 * s), H.BLANCO)

func _draw_reward(s: float) -> void:
	var a := clampf((_rew_t - 8.0) * 3.0, 0, 1) * clampf(16.0 - _rew_t, 0, 1)
	var r := Rect2(Vector2(size.x * 0.5 - 250 * s, size.y * 0.2), Vector2(500, 214) * s)
	_panel(r, a)
	_center("RUINAS RESTAURADAS", r.position.y + 44 * s, int(34 * s), Color(1, 1, 1, a))
	_center("Tiempo %s   ·   Caídas %d" % [ChallengePark.fmt(float(_reward[0])), int(_reward[1])], r.position.y + 78 * s, int(18 * s), Color(0.8, 0.88, 1.0, a))
	var y := r.position.y + 114 * s
	for t: String in ["FRAGMENTO DEL PULSO 1/6", "+%d MONEDAS   +%d XP" % [OriginsRun.REWARD_COINS, OriginsRun.REWARD_XP], "EQUIPACIÓN: ARENISCA"]:
		_center(t, y, int(21 * s), Color(H.ORO, a))
		y += 30 * s
