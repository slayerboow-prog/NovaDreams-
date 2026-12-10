class_name RpgHud
extends Control
## HUD del sistema RPG, compacto, arriba a la izquierda (a la derecha del botón MENÚ, sin tapar la
## zona de juego ni los controles): nivel y XP, vida, concentración (FOCUS), resistencia, lesión,
## puntuación EN RIESGO con el multiplicador del combo y avisos de "+XP".

var rpg: RpgSystem
var _toasts := []          # [texto, tiempo]
const W := 240.0

func setup(r: RpgSystem) -> void:
	rpg = r
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.vitals_changed.connect(queue_redraw)
	r.xp_gained.connect(func(a, why): _toasts.append(["+%d XP%s" % [a, (" · " + why) if why != "" else ""], 0.0]))

func _scale() -> float:
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	return clampf(size.y / 720.0, 0.8, 1.6) * (1.1 if touch else 1.0)

func _process(dt: float) -> void:
	if rpg != null and rpg.game.ui != null and rpg.game.ui.touch != null:
		var fl := ("ON %d%%" % int(100.0 * rpg.focus / rpg.max_focus())) if rpg.focus_active else ("%d%%" % int(100.0 * rpg.focus / rpg.max_focus()))
		if fl != rpg.game.ui.touch.focus_label:
			rpg.game.ui.touch.focus_label = fl
			rpg.game.ui.touch.queue_redraw()
	if rpg != null and (rpg.focus_active or rpg.exhausted or rpg._go_t >= 0.0):
		queue_redraw()
	if _toasts.is_empty():
		return
	for t in _toasts:
		t[1] += dt / maxf(Engine.time_scale, 0.01)
	_toasts = _toasts.filter(func(t): return t[1] < 1.6)
	queue_redraw()

func _draw() -> void:
	if rpg == null or not is_visible_in_tree() or rpg.game.in_menu:
		return
	if rpg.game.ui and rpg.game.ui.athlete_panel and rpg.game.ui.athlete_panel.visible:
		return
	var s := _scale()
	var font := get_theme_default_font()
	var o := Vector2(100.0, 92.0) * s
	var w := W * s
	var p := SaveData.progress
	var lv := int(p.level)
	# Fondo
	draw_rect(Rect2(o - Vector2(8, 6) * s, Vector2(w + 16 * s, 116 * s)), Color(0.04, 0.03, 0.09, 0.55))
	# Nivel + XP
	draw_string(font, o + Vector2(0, 12 * s), "NV %d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), Color(0.8, 0.65, 1.0))
	var xf := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(Progression.xp_needed(lv))
	_bar(Rect2(o + Vector2(44 * s, 5 * s), Vector2(w - 44 * s, 6 * s)), xf, Color(0.75, 0.55, 1.0))
	if int(p.points) > 0:
		draw_string(font, o + Vector2(w - 44 * s, 0), "+%d pts" % int(p.points), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(1, 0.85, 0.3))
	var y := 22.0 * s
	var surv := Settings.rpg_survival
	# Vida
	_row(font, o + Vector2(0, y), "VIDA", rpg.health / rpg.max_health(), Color(1.0, 0.3, 0.3) if surv else Color(1, 0.3, 0.3, 0.35), s)
	y += 18 * s
	# Concentración / Focus
	var fc := Color(0.35, 0.9, 1.0)
	if rpg.focus_active:
		fc = Color(0.6, 1.0, 1.0)
		draw_rect(Rect2(o + Vector2(-6 * s, y - 3 * s), Vector2(w + 12 * s, 16 * s)), Color(0.3, 0.9, 1.0, 0.18 + 0.1 * sin(Time.get_ticks_msec() * 0.01)))
	_row(font, o + Vector2(0, y), "FOCUS" if rpg.focus_active else "CONC.", rpg.focus / rpg.max_focus(), fc, s)
	y += 18 * s
	# Resistencia
	_row(font, o + Vector2(0, y), "RESIST.", rpg.stamina / rpg.max_stamina(), Color(1.0, 0.8, 0.3) if not rpg.exhausted else Color(1, 0.45, 0.2), s)
	y += 20 * s
	# Puntuación en riesgo + multiplicador
	var ts := rpg.temp_score()
	var txt := "EN RIESGO %d" % ts
	if rpg.combo.active and rpg.combo.multiplier > 1.01:
		txt += "   ×%.1f" % rpg.combo.multiplier
	draw_string(font, o + Vector2(0, y + 8 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1, 0.88, 0.35) if ts > 0 else Color(1, 1, 1, 0.5))
	if rpg.in_safe:
		draw_string(font, o + Vector2(w - 70 * s, y + 8 * s), "ZONA SEGURA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), Color(0.45, 1, 0.6))
	elif rpg.injury > 0.01:
		draw_string(font, o + Vector2(w - 58 * s, y + 8 * s), "LESIÓN %d%%" % int(rpg.injury * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), Color(1, 0.55, 0.4))
	# Avisos de XP (suben y se desvanecen a la derecha del panel)
	for i in _toasts.size():
		var t: Array = _toasts[_toasts.size() - 1 - i]
		var a := clampf(1.0 - (float(t[1]) - 1.0) / 0.6, 0.0, 1.0)
		draw_string(font, o + Vector2(w + 18 * s, 14 * s + i * 15 * s - float(t[1]) * 10 * s), String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(0.8, 0.65, 1.0, a))
		if i >= 3:
			break

func _row(font: Font, at: Vector2, label: String, frac: float, col: Color, s: float) -> void:
	draw_string(font, at + Vector2(0, 9 * s), label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * s), Color(1, 1, 1, 0.85))
	_bar(Rect2(at + Vector2(58 * s, 2 * s), Vector2(W * s - 58 * s, 9 * s)), frac, col)

func _bar(r: Rect2, frac: float, col: Color) -> void:
	draw_rect(r, Color(1, 1, 1, 0.12))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
