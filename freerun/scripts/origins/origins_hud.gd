class_name OriginsHud
extends Control
## ORIGINS · interfaz de la misión: objetivo (arriba, junto a la pausa), marcador del destino, sellos
## encendidos, diálogos, cartel de región, recompensa y fundidos.

const NAVY := Color(0.03, 0.055, 0.11, 0.86)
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

func flash(s: String) -> void:
	_flash = s
	_flash_t = 2.6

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

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

func _panel(r: Rect2, col := NAVY, edge := KitUI.YEL) -> void:
	var c := 10.0 * _s()
	var p := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x, r.end.y), r.position + Vector2(0, c)])
	draw_colored_polygon(p, col)
	draw_line(p[5], p[4], edge, 3.0 * _s())

func _draw() -> void:
	if run == null or not is_instance_valid(run.root):
		return
	var s := _s()
	# el arte de la botonera ocupa las esquinas de abajo: todo esto va arriba y en el centro
	var x := 124.0 * s
	var fs := int(20 * s)
	var w := maxf(KitUI.tw(_goal, fs), KitUI.tw(_title, int(15 * s))) + 34.0 * s
	var slide := 1.0 - pow(1.0 - clampf(_obj_t / 0.4, 0.0, 1.0), 3.0)
	var r := Rect2(Vector2(x - (1.0 - slide) * 60.0 * s, 18 * s), Vector2(w, 62 * s))
	_panel(r)
	KitUI.txt(self, r.position + Vector2(17, 23) * s, _title, int(15 * s), KitUI.YEL)
	KitUI.txt(self, r.position + Vector2(17, 49) * s, _goal, fs, KitUI.WHITE)
	if run.inside and not run.temple.escaping:
		for i in 7:
			var c := Vector2(x + 14 * s + i * 27 * s, 98 * s)
			var on: bool = run.temple.seals[i]
			draw_circle(c, 9.5 * s, NAVY)
			draw_arc(c, 9.5 * s, 0, TAU, 22, SealTemple.BLUE if on else Color(1, 1, 1, 0.35), 2.0 * s, true)
			if on:
				draw_circle(c, 5.0 * s, SealTemple.BLUE)
	_draw_marker(s)
	if room >= 0 and _room_t < 4.5 and not run.temple.seals[room]:
		var a := clampf(_room_t * 3.0, 0, 1) * clampf(4.5 - _room_t, 0, 1)
		_center("SALA DEL %s" % SealTemple.NAMES[room], size.y * 0.2, int(34 * s), Color(1, 1, 1, a))
		_center(SealTemple.HINTS[room], size.y * 0.2 + 32 * s, int(19 * s), Color(KitUI.YEL, a))
	if _flash_t > 0.0:
		_center(_flash, size.y * 0.3, int(32 * s), Color(KitUI.YEL, clampf(_flash_t, 0, 1)))
	if _hint_t > 0.0:
		_center(_hint, size.y * 0.64, int(20 * s), Color(1, 1, 1, clampf(_hint_t, 0, 1)))
	if not _lines.is_empty():
		_draw_talk(s)
	if not _card.is_empty() and _card_t < 4.0:
		var a2 := clampf(_card_t * 1.6, 0, 1) * clampf((4.0 - _card_t) * 1.4, 0, 1)
		_center(_card[0], size.y * 0.42, int(64 * s), Color(1, 1, 1, a2))
		_center(_card[1], size.y * 0.42 + 42 * s, int(24 * s), Color(KitUI.YEL, a2))
	if not _reward.is_empty() and _rew_t > 8.0 and _rew_t < 16.0:
		_draw_reward(s)
	if _fade > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.01, _fade))

func _center(t: String, y: float, fs: int, c: Color) -> void:
	KitUI.txt(self, Vector2((size.x - KitUI.tw(t, fs)) * 0.5, y), t, fs, c, int(maxf(fs * 0.16, 3)))

func _draw_talk(s: float) -> void:
	var l: Array = _lines[0]
	var full := String(l[1])
	var fs := int(22 * s)
	var w := maxf(KitUI.tw(full, fs), 220 * s) + 44 * s
	# en el móvil los controles tapan los lados de abajo: el cuadro va centrado y por encima
	var r := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.7), Vector2(w, 70 * s))
	var echo := String(l[0]) == "EL ECO"
	_panel(r, NAVY, SealTemple.BLUE if echo else KitUI.YEL)
	KitUI.txt(self, r.position + Vector2(20, 25) * s, String(l[0]), int(15 * s), SealTemple.BLUE if echo else KitUI.YEL)
	KitUI.txt(self, r.position + Vector2(20, 54) * s, full.left(int(_line_t * LINE_CPS * 1.6)), fs, KitUI.WHITE)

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
	var k := 11.0 * s
	draw_colored_polygon(PackedVector2Array([q + Vector2(0, -k * 1.35), q + Vector2(k * 1.2, 0), q + Vector2(0, k * 1.35), q + Vector2(-k * 1.2, 0)]), Color(0.02, 0.04, 0.09, 0.9))
	draw_colored_polygon(PackedVector2Array([q + Vector2(0, -k), q + Vector2(k * 0.88, 0), q + Vector2(0, k), q + Vector2(-k * 0.88, 0)]), KitUI.YEL)
	var tx := "%d m" % int(d)
	KitUI.txt(self, q + Vector2(-KitUI.tw(tx, int(15 * s)) * 0.5, k * 1.35 + 16 * s), tx, int(15 * s), KitUI.WHITE, int(4 * s))

func _draw_reward(s: float) -> void:
	var a := clampf((_rew_t - 8.0) * 3.0, 0, 1) * clampf(16.0 - _rew_t, 0, 1)
	var r := Rect2(Vector2(size.x * 0.5 - 250 * s, size.y * 0.2), Vector2(500, 214) * s)
	_panel(r, Color(NAVY, 0.94 * a), Color(KitUI.YEL, a))
	_center("RUINAS RESTAURADAS", r.position.y + 44 * s, int(34 * s), Color(1, 1, 1, a))
	_center("Tiempo %s   ·   Caídas %d" % [ChallengePark.fmt(float(_reward[0])), int(_reward[1])], r.position.y + 78 * s, int(18 * s), Color(0.8, 0.88, 1.0, a))
	var y := r.position.y + 114 * s
	for t: String in ["FRAGMENTO DEL PULSO 1/6", "+%d MONEDAS   +%d XP" % [OriginsRun.REWARD_COINS, OriginsRun.REWARD_XP], "EQUIPACIÓN: TRAZADOR"]:
		_center(t, y, int(21 * s), Color(KitUI.YEL, a))
		y += 30 * s
