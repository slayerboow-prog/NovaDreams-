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
	var gm = rpg.game.get("mode")
	if gm != null and gm.get("hide_hud_timer") == true:    # FREERUN CREATOR: su panel ocupa este sitio
		return
	var s := _scale() * 1.15
	var font := get_theme_default_font()
	# Bloque compacto arriba al centro (la referencia deja esa zona libre): nivel + XP en la
	# primera fila, vida y concentración en la segunda. La resistencia va en la barra vertical.
	var w := 330.0 * s
	var o := Vector2(size.x * 0.5 - w * 0.5, 6.0 * s)
	var p := SaveData.progress
	var lv := int(p.level)
	var surv := Settings.rpg_survival
	# Fila 1: NV + corona + barra de XP (marco con brillo azul, relleno verde)
	var lt := "NV %d" % lv
	KitUI.txt(self, o + Vector2(0, 22 * s), lt, int(25 * s), Color.WHITE, 5)
	var lw := KitUI.tw(lt, int(25 * s))
	KitUI.crown(self, o + Vector2(lw + 20 * s, 13 * s), 24.0 * s)
	var xn := Progression.xp_needed(lv)
	var xf := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(xn)
	var xr := Rect2(o + Vector2(lw + 40 * s, 3 * s), Vector2(w - lw - 40 * s, 21 * s))
	_glow_bar(xr, xf, Color(0.25, 0.9, 0.35), "MÁX" if lv >= Progression.MAX_LEVEL else "%d / %d XP" % [int(p.xp), xn], s, Color(0.3, 0.6, 1.0))
	if int(p.points) > 0:
		KitUI.txt(self, xr.end + Vector2(6 * s, -2 * s), "+%d" % int(p.points), int(21 * s), KitUI.YEL, 4)
	# Fila 2: panel inclinado con vida (rojo, corazón) y concentración (azul, rayo)
	var y := 30.0 * s
	var pr := Rect2(o + Vector2(-6 * s, y), Vector2(w + 12 * s, 34 * s))
	var pp := ArenaStyle.skew(pr, 10.0 * s)
	draw_colored_polygon(pp, Color(0.02, 0.03, 0.08, 0.78))
	ArenaStyle.outline(self, pp, Color(0.35, 0.6, 1.0, 0.55), maxf(1.0, 1.5 * s))
	var hw := w * 0.5 - 4.0 * s
	var hr := Rect2(o + Vector2(4 * s, y + 6 * s), Vector2(hw - 4 * s, 22 * s))
	_glow_bar(hr, rpg.health / maxf(rpg.max_health(), 1.0), Color(0.95, 0.15, 0.2) if surv else Color(0.6, 0.2, 0.25),
		"%d / %d" % [int(round(rpg.health)), int(round(rpg.max_health()))], s, Color(1, 0.3, 0.35))
	UiIcons.draw(self, "heart", hr.position + Vector2(-1 * s, 11 * s), 12 * s, Color(1, 0.2, 0.28))
	var fc := Color(0.15, 0.6, 1.0)
	if rpg.focus_active:
		fc = Color(0.45, 0.9, 1.0)
	var fr := Rect2(o + Vector2(hw + 14 * s, y + 6 * s), Vector2(hw - 6 * s, 22 * s))
	_glow_bar(fr, rpg.focus / maxf(rpg.max_focus(), 1.0), fc,
		"FOCUS" if rpg.focus_active else "%d / %d" % [int(round(rpg.focus)), int(round(rpg.max_focus()))], s, Color(0.4, 0.8, 1.0))
	UiIcons.draw(self, "bolt", fr.position + Vector2(-1 * s, 11 * s), 12 * s, Color(0.45, 0.85, 1.0))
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

## Barra inclinada de la hoja: marco con brillo, fondo oscuro, relleno en degradado con reflejo
## arriba y cifra en letra gruesa centrada.
func _glow_bar(r: Rect2, frac: float, col: Color, txt: String, s: float, rim: Color) -> void:
	var k := r.size.y * 0.45
	var outer := ArenaStyle.skew(r.grow(2.0 * s), k)
	draw_colored_polygon(ArenaStyle.skew(r.grow(4.0 * s), k), Color(rim, 0.22))          # halo
	draw_colored_polygon(outer, Color(0.01, 0.02, 0.06, 0.92))
	ArenaStyle.outline(self, outer, Color(rim.lightened(0.3), 0.9), maxf(1.0, 1.6 * s))
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.0:
		var fr := Rect2(r.position, Vector2(maxf(r.size.x * f, k * 1.2), r.size.y))
		var fp := ArenaStyle.skew(fr, k)
		ArenaStyle.vgrad(self, fp, col.lightened(0.3), col.darkened(0.35))
		var hl := ArenaStyle.skew(Rect2(fr.position + Vector2(k * 0.3, r.size.y * 0.12), Vector2(fr.size.x - k * 0.5, r.size.y * 0.26)), k * 0.3)
		draw_colored_polygon(hl, Color(1, 1, 1, 0.28))
	var fs := int(r.size.y * 0.62)
	KitUI.txt(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.36), txt, fs, Color.WHITE, 4,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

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
