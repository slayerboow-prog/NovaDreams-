class_name RpgHud
extends Control
## HUD del sistema RPG, compacto, arriba a la izquierda (a la derecha del botón MENÚ, sin tapar la
## zona de juego ni los controles): nivel y XP, vida, concentración (FOCUS), resistencia, lesión,
## puntuación EN RIESGO con el multiplicador del combo y avisos de "+XP".

var rpg: RpgSystem
var _toasts := []          # [texto, tiempo]
const W := 230.0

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
	var s := _scale()
	var font := get_theme_default_font()
	var o := Vector2(24.0, 0.0) * s + Vector2(0.0, size.y * 0.47)   # bajo el bloque COMBO de la referencia
	var w := W * s
	var p := SaveData.progress
	var lv := int(p.level)
	var surv := Settings.rpg_survival
	# Nivel + barra de XP (verde, inclinada, con la cifra dentro)
	draw_string_outline(font, o + Vector2(0, 16 * s), "Nivel %d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s), 4, Color(0, 0.02, 0.1, 0.8))
	draw_string(font, o + Vector2(0, 16 * s), "Nivel %d" % lv, HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s), Color.WHITE)
	if int(p.points) > 0:
		draw_string(font, o + Vector2(86 * s, 15 * s), "+%d puntos" % int(p.points), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 0.85, 0.3))
	var xn := Progression.xp_needed(lv)
	var xf := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(xn)
	var xr := Rect2(o + Vector2(0, 22 * s), Vector2(w, 18 * s))
	UiIcons.slant_bar(self, xr, xf, Color(0.2, 0.85, 0.35))
	_center_text(font, xr, "MÁX" if lv >= Progression.MAX_LEVEL else "%d / %d XP" % [int(p.xp), xn], int(12 * s))
	var y := 48.0 * s
	_vital(font, o + Vector2(0, y), "heart", Color(1, 0.25, 0.3), rpg.health, rpg.max_health(), Color(0.95, 0.2, 0.25) if surv else Color(0.95, 0.2, 0.25, 0.35), s)
	y += 24 * s
	var fc := Color(0.2, 0.7, 1.0)
	if rpg.focus_active:
		fc = Color(0.55, 0.95, 1.0)
		draw_rect(Rect2(o + Vector2(-6 * s, y - 3 * s), Vector2(w + 12 * s, 24 * s)), Color(0.3, 0.9, 1.0, 0.16 + 0.1 * sin(Time.get_ticks_msec() * 0.01)))
	_vital(font, o + Vector2(0, y), "gem", Color(0.3, 0.75, 1.0), rpg.focus, rpg.max_focus(), fc, s, "FOCUS" if rpg.focus_active else "")
	y += 24 * s
	_vital(font, o + Vector2(0, y), "bolt", Color(1.0, 0.85, 0.2), rpg.stamina, rpg.max_stamina(), Color(1.0, 0.8, 0.2) if not rpg.exhausted else Color(1, 0.45, 0.2), s, "AGOTADO" if rpg.exhausted else "")
	y += 26 * s
	# Puntuación en riesgo + multiplicador
	var ts := rpg.temp_score()
	var txt := "EN RIESGO %d" % ts
	if rpg.combo.active and rpg.combo.multiplier > 1.01:
		txt += "   x%.1f" % rpg.combo.multiplier
	draw_string_outline(font, o + Vector2(0, y + 10 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), 4, Color(0, 0.02, 0.1, 0.8))
	draw_string(font, o + Vector2(0, y + 10 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * s), Color(1, 0.88, 0.35) if ts > 0 else Color(1, 1, 1, 0.55))
	if rpg.in_safe:
		draw_string(font, o + Vector2(w - 78 * s, y + 10 * s), "ZONA SEGURA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(0.45, 1, 0.6))
	elif rpg.injury > 0.01:
		draw_string(font, o + Vector2(w - 68 * s, y + 10 * s), "LESIÓN %d%%" % int(rpg.injury * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * s), Color(1, 0.55, 0.4))
	# Avisos de XP (suben y se desvanecen a la derecha del panel)
	for i in _toasts.size():
		var t: Array = _toasts[_toasts.size() - 1 - i]
		var a := clampf(1.0 - (float(t[1]) - 1.0) / 0.6, 0.0, 1.0)
		var tp := o + Vector2(w + 18 * s, 34 * s + i * 16 * s - float(t[1]) * 10 * s)
		draw_string_outline(font, tp, String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), 4, Color(0, 0, 0.1, 0.7 * a))
		draw_string(font, tp, String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(0.8, 0.65, 1.0, a))
		if i >= 3:
			break

## Fila de vital: icono + barra inclinada con "actual / máximo" dentro
func _vital(font: Font, at: Vector2, icon: String, icol: Color, v: float, mx: float, col: Color, s: float, tag := "") -> void:
	UiIcons.draw(self, icon, at + Vector2(10 * s, 9 * s), 10 * s, icol)
	var r := Rect2(at + Vector2(26 * s, 0), Vector2(W * s - 26 * s, 18 * s))
	UiIcons.slant_bar(self, r, v / maxf(mx, 1.0), col)
	_center_text(font, r, tag if tag != "" else "%d / %d" % [int(round(v)), int(round(mx))], int(12 * s))

func _center_text(font: Font, r: Rect2, t: String, fs: int) -> void:
	var sz := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := r.position + Vector2((r.size.x - sz.x) * 0.5, r.size.y * 0.5 + fs * 0.36)
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0.02, 0.1, 0.85))
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
