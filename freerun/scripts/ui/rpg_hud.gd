class_name RpgHud
extends Control
## HUD del sistema RPG, arriba en el centro: nivel y XP, vida, concentración (FOCUS), estado y avisos de «+XP».
## La resistencia va en la barra vertical (TrickIndicator).

var rpg: RpgSystem
var _toasts := []          # [texto, tiempo]
const H := preload("res://scripts/ui/hud_estilo.gd")

func setup(r: RpgSystem) -> void:
	rpg = r
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.vitals_changed.connect(queue_redraw)
	r.xp_gained.connect(func(a, why): _toasts.append(["+%d XP%s" % [a, (" · " + why) if why != "" else ""], 0.0]))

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
	var s := clampf(size.y / 720.0, 0.55, 2.4)
	var p := SaveData.progress
	var lv := int(p.level)
	var tope := lv >= Progression.MAX_LEVEL
	# Fila 1: nivel · barra de XP
	var w := 330.0 * s
	var o := Vector2(size.x * 0.5 - w * 0.5, 14.0 * s)
	var fs := int(19 * s)
	var nv := "NV. %d" % lv
	var xf := 1.0 if tope else float(p.xp) / float(Progression.xp_needed(lv))
	H.txt(self, Vector2(o.x - 16 * s - H.mide(nv, fs, 0.06), o.y + 14 * s), nv, fs, H.BLANCO, 0.06)
	H.barra(self, Rect2(o, Vector2(w, 14 * s)), xf, H.BLANCO)
	var xt := "XP" if not tope else "MÁX"
	H.txt(self, Vector2(o.x + w + 24 * s, o.y + 14 * s), xt, fs, H.BLANCO, 0.06)
	if int(p.points) > 0:                       # puntos de atributo por gastar
		H.txt(self, Vector2(o.x + w + 34 * s + H.mide(xt, fs, 0.06), o.y + 14 * s), "+%d" % int(p.points), fs, H.ORO)
	# Fila 2: vida y concentración, finas y sin marco
	var y := o.y + 27.0 * s
	var hw := w * 0.5 - 24.0 * s
	var hf := rpg.health / maxf(rpg.max_health(), 1.0)
	var ff := rpg.focus / maxf(rpg.max_focus(), 1.0)
	var hc := H.ROJO if hf < 0.35 else H.BLANCO
	var fc := H.ORO if rpg.focus_active else H.HIELO
	var ha := 1.0 if Settings.rpg_survival else 0.5
	UiIcons.draw(self, "heart", Vector2(o.x + 1 * s, y + 4.5 * s), 8.5 * s, Color(hc, ha))
	H.barra(self, Rect2(Vector2(o.x + 16 * s, y), Vector2(hw, 9 * s)), hf, hc, ha)
	UiIcons.draw(self, "bolt", Vector2(o.x + hw + 41 * s, y + 4.5 * s), 8.5 * s, fc)
	H.barra(self, Rect2(Vector2(o.x + hw + 55 * s, y), Vector2(hw, 9 * s)), ff, fc)
	var tag := ""
	var tcol := H.BLANCO
	if rpg.in_safe:
		tag = "ZONA SEGURA"
	elif rpg.injury > 0.01:
		tag = "LESIÓN %d%%" % int(rpg.injury * 100); tcol = H.ROJO
	elif rpg.exhausted:
		tag = "AGOTADO"; tcol = H.ROJO
	if tag != "":
		H.centro(self, Vector2(size.x * 0.5, y + 28 * s), tag, int(14 * s), tcol, 0.12, 600)
	# Avisos de XP: suben y se desvanecen junto a la barra
	for i in mini(_toasts.size(), 4):
		var t: Array = _toasts[_toasts.size() - 1 - i]
		var a := clampf(1.0 - (float(t[1]) - 1.0) / 0.6, 0.0, 1.0)
		H.txt(self, Vector2(o.x + w + 30 * s, o.y + (38 + i * 18 - float(t[1]) * 8.0) * s), String(t[0]), int(15 * s), Color(H.ORO, a), 0.03, 600)
