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
	var s := _scale() * 0.9
	var font := get_theme_default_font()
	# Bloque compacto arriba al centro (la referencia deja esa zona libre): nivel + XP en la
	# primera fila, vida y concentración en la segunda. La resistencia va en la barra vertical.
	var w := 300.0 * s
	var o := Vector2(size.x * 0.5 - w * 0.5, 8.0 * s)
	var p := SaveData.progress
	var lv := int(p.level)
	var surv := Settings.rpg_survival
	var lt := "NV %d" % lv
	KitUI.txt(self, o + Vector2(0, 17 * s), lt, int(20 * s), Color.WHITE, 4)
	var lw := KitUI.tw(lt, int(20 * s)) + 10.0 * s
	var xn := Progression.xp_needed(lv)
	var xf := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(xn)
	var xr := Rect2(o + Vector2(lw, 3 * s), Vector2(w - lw, 16 * s))
	UiIcons.slant_bar(self, xr, xf, Color(0.2, 0.85, 0.35))
	_center_text(font, xr, "MÁX" if lv >= Progression.MAX_LEVEL else "%d / %d XP" % [int(p.xp), xn], int(11 * s))
	if int(p.points) > 0:
		KitUI.txt(self, o + Vector2(w + 8 * s, 17 * s), "+%d" % int(p.points), int(16 * s), Color(1, 0.85, 0.3), 3)
	var y := 24.0 * s
	var hw := w * 0.5 - 4.0 * s
	_vital2(font, Rect2(o + Vector2(0, y), Vector2(hw, 16 * s)), "heart", Color(1, 0.25, 0.3), rpg.health, rpg.max_health(), Color(0.95, 0.2, 0.25) if surv else Color(0.95, 0.2, 0.25, 0.35), s, "")
	var fc := Color(0.2, 0.7, 1.0)
	if rpg.focus_active:
		fc = Color(0.55, 0.95, 1.0)
	_vital2(font, Rect2(o + Vector2(hw + 8 * s, y), Vector2(hw, 16 * s)), "gem", Color(0.3, 0.75, 1.0), rpg.focus, rpg.max_focus(), fc, s, "FOCUS" if rpg.focus_active else "")
	var tag := ""
	var tcol := Color.WHITE
	if rpg.in_safe:
		tag = "ZONA SEGURA"; tcol = Color(0.45, 1, 0.6)
	elif rpg.injury > 0.01:
		tag = "LESIÓN %d%%" % int(rpg.injury * 100); tcol = Color(1, 0.55, 0.4)
	elif rpg.exhausted:
		tag = "AGOTADO"; tcol = Color(1, 0.5, 0.25)
	if tag != "":
		KitUI.txt(self, o + Vector2(w + 8 * s, 38 * s), tag, int(13 * s), tcol, 3)
	# Avisos de XP (suben y se desvanecen a la derecha del bloque)
	for i in _toasts.size():
		var t: Array = _toasts[_toasts.size() - 1 - i]
		var a := clampf(1.0 - (float(t[1]) - 1.0) / 0.6, 0.0, 1.0)
		var tp := o + Vector2(w + 70 * s, 18 * s + i * 16 * s - float(t[1]) * 10 * s)
		draw_string_outline(font, tp, String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), 4, Color(0, 0, 0.1, 0.7 * a))
		draw_string(font, tp, String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * s), Color(0.8, 0.65, 1.0, a))
		if i >= 3:
			break

func _vital2(font: Font, r: Rect2, icon: String, icol: Color, v: float, mx: float, col: Color, s: float, tag: String) -> void:
	UiIcons.draw(self, icon, r.position + Vector2(8 * s, r.size.y * 0.5), 8 * s, icol)
	var br := Rect2(r.position + Vector2(20 * s, 0), Vector2(r.size.x - 20 * s, r.size.y))
	UiIcons.slant_bar(self, br, v / maxf(mx, 1.0), col)
	_center_text(font, br, tag if tag != "" else "%d / %d" % [int(round(v)), int(round(mx))], int(11 * s))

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
