class_name AttributesWindow
extends Control
## Ventana de distribución de puntos durante la partida (estilo RPG de acción): marco azul neón con
## esquinas cortadas, emblema dorado con alas y el nivel, puntos disponibles, pestañas con icono,
## lista compacta de atributos (icono, barra de color y + grande) y ficha del atributo seleccionado con
## el botón MEJORAR. Todo son controles reales (sin texturas).
## Al abrirla en juego se congela la partida (sin abrir el menú de pausa) y al cerrarla todo sigue
## exactamente igual. Usa la misma progresión (SaveData / Progression / Skills).

signal closed

const BG := Color(0.03, 0.06, 0.16, 0.90)
const ROW := Color(0.05, 0.10, 0.22, 0.95)
const ROW_SEL := Color(0.08, 0.20, 0.45, 0.98)
const EDGE := Color(0.25, 0.62, 1.0)
const EDGE_HI := Color(0.45, 0.85, 1.0)
const BLUE := Color(0.10, 0.45, 1.0)
const GOLD := Color(1.0, 0.80, 0.25)
const TXT2 := Color(0.80, 0.86, 1.0, 0.80)

const STAT_UI := {
	"salud":          ["Salud", Color(1.0, 0.22, 0.28), "heart"],
	"concentracion":  ["Concentración", Color(0.2, 0.72, 1.0), "target"],
	"fuerza":         ["Fuerza", Color(1.0, 0.6, 0.15), "up"],
	"giro_volteta":   ["Giro · Voltereta", Color(0.66, 0.42, 1.0), "flip"],
	"giro_tirabuzon": ["Giro · Tirabuzón", Color(0.95, 0.38, 0.9), "twist"],
	"equilibrio":     ["Equilibrio", Color(0.3, 0.95, 0.4), "balance"],
	"aterrizaje":     ["Aterrizaje", Color(0.25, 0.92, 0.95), "wing"],
	"resistencia":    ["Resistencia", Color(1.0, 0.86, 0.15), "bolt"],
	"tecnica":        ["Técnica", Color(0.62, 0.5, 1.0), "star"],
}
const TABS := [["stats", "Atributos", "star"], ["skills", "Habilidades", "run"], ["records", "Récords", "crown"]]

var game: Node
var tab := "stats"
var selected := "salud"
var _sel_skill := ""
var _from_pause := false
var _cam_off := 0.0
var _touch_was := false

var _win: PanelContainer
var _emblem: Emblem
var _pill: PanelContainer
var _pts_lbl: Label
var _tabs: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _close_btn: Button
var _x_btn: Button
var _row_h := 52.0
var _k := 1.0                    # escala de texto (móvil un poco más grande)
var _bold: FontVariation
var _italic: FontVariation

func setup(g: Node, th: Theme) -> void:
	game = g
	theme = th
	name = "AttributesWindow"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP           # la partida no recibe toques mientras está abierta
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	_k = 1.12 if touch else 1.0
	var base: Font = th.default_font if th and th.default_font else ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = base
	_bold.variation_embolden = 0.9
	_italic = FontVariation.new()
	_italic.base_font = base
	_italic.variation_embolden = 1.0
	_italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0.05, 0.12)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: close())
	add_child(dim)
	_win = PanelContainer.new()
	var ws := _cut(BG, EDGE, 3, 22, 0)
	ws.shadow_color = Color(0.2, 0.55, 1.0, 0.45)
	ws.shadow_size = 14
	ws.content_margin_left = 16; ws.content_margin_right = 16
	ws.content_margin_top = 44; ws.content_margin_bottom = 34
	_win.add_theme_stylebox_override("panel", ws)
	_win.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_win.add_child(v)
	# Pestañas con icono
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	v.add_child(_tabs)
	for t in TABS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("tab", t[0])
		b.pressed.connect(func(): _set_tab(t[0]))
		b.add_child(_icon_text(String(t[2]), String(t[1]), 20, Color.WHITE, 26.0, true))
		_tabs.add_child(b)
	# Cuerpo: lista a la izquierda, ficha a la derecha
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var dp := PanelContainer.new()
	var ds := _cut(Color(0.04, 0.08, 0.2, 0.95), Color(EDGE, 0.75), 2, 14, 14)
	dp.add_theme_stylebox_override("panel", ds)
	dp.custom_minimum_size.x = 300
	body.add_child(dp)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	dp.add_child(_detail)
	# Emblema dorado con alas + puntos disponibles, montados sobre el borde superior
	_emblem = Emblem.new()
	_emblem.bold = _italic
	add_child(_emblem)
	_pill = PanelContainer.new()
	var ps := _cut(Color(0.06, 0.05, 0.02, 0.95), GOLD, 2, 12, 6)
	ps.content_margin_left = 22; ps.content_margin_right = 22
	ps.shadow_color = Color(1, 0.75, 0.2, 0.35); ps.shadow_size = 8
	_pill.add_theme_stylebox_override("panel", ps)
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pts_lbl = _lab("Puntos de atributo: 0", 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER, _italic)
	_pill.add_child(_pts_lbl)
	add_child(_pill)
	# X arriba a la derecha y "Cerrar" en la pestaña de abajo
	_x_btn = _btn("", func(): close(), Vector2(46, 42), Color(0.04, 0.08, 0.2), 0)
	_x_btn.name = "Close"
	var xi := IconRect.new(); xi.kind = "x"; xi.col = EDGE_HI
	xi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_x_btn.add_child(xi)
	add_child(_x_btn)
	_close_btn = Button.new()
	_close_btn.name = "CloseBottom"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(230, 50)
	_style_btn(_close_btn, Color(0.04, 0.08, 0.19), EDGE, 14)
	_close_btn.add_child(_icon_text("x", "Cerrar", 20, Color.WHITE, 20.0, true))
	_close_btn.pressed.connect(close)
	add_child(_close_btn)
	visible = false
	SaveData.progress_changed.connect(func(): if visible: refresh())
	get_viewport().size_changed.connect(func(): if visible: _layout())

# ------------------------------------------------------------------ abrir / cerrar

func open(t := "") -> void:
	if t == "daily":
		t = "records"
	if t != "":
		tab = t
	_from_pause = game.paused
	if not game.paused:
		game.paused = true                 # congela la partida sin enseñar el menú de pausa
		get_tree().paused = true
	visible = true
	# Se ocultan los controles táctiles para dejar ver al atleta (el panel de vida sigue a la vista)
	var tc: Control = game.ui.touch if game.ui else null
	_touch_was = tc != null and tc.visible
	if tc:
		tc.visible = false
	_layout()
	_frame_player(true)
	refresh()
	get_parent().move_child(self, get_parent().get_child_count() - 1)

func close() -> void:
	if not visible:
		return
	visible = false
	_frame_player(false)
	if game.ui and game.ui.touch and _touch_was:
		game.ui.touch.visible = true
	if not _from_pause and game.paused:
		game.paused = false
		get_tree().paused = false
	closed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE, KEY_C, KEY_TAB]:
		close()
		get_viewport().set_input_as_handled()

func _layout() -> void:
	var vs := get_viewport_rect().size
	var w := clampf(vs.x * 0.66, minf(vs.x - 24.0, 780.0), 1060.0)
	var top := 104.0                      # sitio para el emblema
	var bottom := 30.0                    # sitio para la pestaña "Cerrar"
	var h := minf(vs.y - top - bottom, 640.0)
	_win.position = Vector2(vs.x - w - 18.0, top + maxf((vs.y - top - bottom - h) * 0.5, 0.0))
	_win.size = Vector2(w, h)
	_win.custom_minimum_size = Vector2(w, h)
	var cx := _win.position.x + w * 0.5
	_emblem.size = Vector2(minf(w * 0.7, 600.0), 112.0)
	_emblem.position = Vector2(cx - _emblem.size.x * 0.5, maxf(_win.position.y - 100.0, 2.0))
	_pill.reset_size()
	_pill.position = Vector2(cx - _pill.size.x * 0.5, _win.position.y + 2.0)
	_x_btn.position = _win.position + Vector2(w - 62.0, 12.0)
	_close_btn.position = Vector2(cx - 115.0, _win.position.y + h - 24.0)
	# Altura de fila para que los 9 atributos quepan sin desplazar
	_row_h = clampf((h - 44.0 - 34.0 - 56.0) / 9.0 - 4.0, 42.0, 62.0)

## Desplaza el encuadre (sin mover la cámara ni al jugador) para que el atleta quede en el hueco
## libre a la izquierda de la ventana, visible detrás mientras repartes puntos
func _frame_player(on: bool) -> void:
	var rig = game.get("camera")
	if rig == null or rig.cam == null:
		return
	var cam: Camera3D = rig.cam
	if not on:
		cam.h_offset -= _cam_off
		_cam_off = 0.0
		return
	var vs := get_viewport_rect().size
	var free_w := _win.position.x
	if free_w < 120.0:
		return
	var frac := (free_w * 0.55) / vs.x                       # dónde queremos al atleta (0..1)
	var dist := cam.global_position.distance_to(game.player.global_position + Vector3.UP)
	var half_w := dist * tan(deg_to_rad(cam.fov) * 0.5) * (vs.x / vs.y)
	_cam_off = (0.5 - frac) * 2.0 * half_w
	cam.h_offset += _cam_off

func _set_tab(t: String) -> void:
	tab = t
	refresh()

# ------------------------------------------------------------------ contenido

func refresh() -> void:
	var p: Dictionary = SaveData.progress
	var pts := int(p.points)
	_emblem.level = int(p.level)
	_emblem.title = "¡SUBES DE NIVEL!" if pts > 0 else "ATLETA"
	_emblem.queue_redraw()
	_pts_lbl.text = "Puntos de atributo:  %d" % pts
	_pill.reset_size()
	if visible:
		_pill.position.x = _win.position.x + _win.size.x * 0.5 - _pill.size.x * 0.5
	for b in _tabs.get_children():
		var on: bool = b.get_meta("tab") == tab
		_style_btn(b, Color(0.08, 0.36, 0.95) if on else Color(0.04, 0.08, 0.2, 0.95), EDGE_HI if on else Color(EDGE, 0.45), 12)
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	match tab:
		"stats":
			_fill_stats(p)
		"skills":
			_fill_skills(p)
		_:
			_fill_records(p)

func _fill_stats(p: Dictionary) -> void:
	for k in Progression.STATS:
		_list.add_child(_stat_row(p, k))
	_fill_stat_detail(p, selected)

func _stat_row(p: Dictionary, k: String) -> Control:
	var v := int(p.stats.get(k, 0))
	var mx := Progression.stat_max(k)
	var u: Array = STAT_UI[k]
	var col: Color = u[1]
	var row := Button.new()
	row.name = "Row_" + k
	row.custom_minimum_size = Vector2(0, _row_h)
	row.focus_mode = Control.FOCUS_NONE
	var sel := k == selected
	row.add_theme_stylebox_override("normal", _cut(ROW_SEL if sel else ROW, EDGE_HI if sel else Color(EDGE, 0.35), 2 if sel else 1, 10, 0))
	row.add_theme_stylebox_override("hover", _cut(ROW_SEL, Color(EDGE_HI, 0.8), 1, 10, 0))
	row.add_theme_stylebox_override("pressed", _cut(ROW_SEL, EDGE_HI, 2, 10, 0))
	row.pressed.connect(func(): selected = k; refresh())
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10; hb.offset_right = -6
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)
	var ic := IconRect.new()
	ic.kind = String(u[2]); ic.col = col
	ic.custom_minimum_size = Vector2(_row_h - 8.0, _row_h - 8.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(tv)
	tv.add_child(_lab(String(u[0]), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, _bold))
	var desc := _lab(Progression.stat_info(k), 13, TXT2)
	desc.clip_text = true
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(desc)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(bv)
	bv.add_child(_lab("Nivel: %d / %d" % [v, mx], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, _bold))
	var bar := BarRect.new()
	bar.frac = float(v) / float(mx); bar.col = col
	bar.custom_minimum_size = Vector2(160, 9)
	bv.add_child(bar)
	var can := Progression.can_raise(p, k)
	var plus := Button.new()
	plus.name = "Plus_" + k
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(_row_h - 6.0, _row_h - 10.0)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_btn(plus, BLUE if can else Color(0.08, 0.12, 0.25), EDGE_HI if can else Color(EDGE, 0.3), 8)
	plus.disabled = not can
	plus.tooltip_text = "Cuesta %d punto%s" % [Progression.cost(v), "" if Progression.cost(v) == 1 else "s"]
	plus.pressed.connect(func(): _raise(k))
	if v < mx:
		var pi := IconRect.new(); pi.kind = "plus"; pi.col = Color.WHITE if can else Color(1, 1, 1, 0.35); pi.scale_r = 0.42
		pi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		plus.add_child(pi)
	else:
		plus.text = "MÁX"
		plus.add_theme_font_size_override("font_size", int(12 * _k))
	hb.add_child(plus)
	return row

func _raise(k: String) -> void:
	selected = k
	var v := int(SaveData.progress.stats.get(k, 0))
	if SaveData.spend_point(k):
		var fb := game.get_node_or_null("Feedback")
		if fb:
			fb.play("levelup", 0.5, 1.4)
	elif game.ui:
		game.ui.popup("Ya está al máximo" if v >= Progression.stat_max(k) else "Te faltan puntos: sube de nivel", Color(1, 0.7, 0.4))
	refresh()

func _fill_stat_detail(p: Dictionary, k: String) -> void:
	var v := int(p.stats.get(k, 0))
	var mx := Progression.stat_max(k)
	var u: Array = STAT_UI[k]
	var ic := IconRect.new()
	ic.kind = String(u[2]); ic.col = u[1]; ic.glow = true
	ic.custom_minimum_size = Vector2(0, 104)
	_detail.add_child(ic)
	_detail.add_child(_lab(String(u[0]), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _italic))
	_detail.add_child(_gold_line())
	var d := _lab(Progression.stat_info(k), 15, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(d)
	var now := _lab("Ahora (nivel %d): %s" % [v, effect_text(k, v)], 13, TXT2, HORIZONTAL_ALIGNMENT_CENTER)
	now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(now)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _cut(Color(0.03, 0.07, 0.17, 0.95), Color(EDGE, 0.5), 1, 8, 10))
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 2)
	box.add_child(bvb)
	bvb.add_child(_lab("Siguiente nivel:" if v < mx else "Nivel máximo", 17, GOLD, HORIZONTAL_ALIGNMENT_CENTER, _italic))
	var nx := _lab(effect_text(k, v + 1) if v < mx else effect_text(k, v), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	nx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bvb.add_child(nx)
	_detail.add_child(box)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(fill)
	var c := Progression.cost(v)
	var can := Progression.can_raise(p, k)
	var up := Button.new()
	up.name = "Upgrade"
	up.focus_mode = Control.FOCUS_NONE
	up.custom_minimum_size = Vector2(0, 72)
	_style_btn(up, BLUE if can else Color(0.08, 0.12, 0.25), EDGE_HI if can else Color(EDGE, 0.3), 14)
	up.disabled = not can
	up.pressed.connect(func(): _raise(k))
	_detail.add_child(up)
	var uv := VBoxContainer.new()
	uv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	uv.alignment = BoxContainer.ALIGNMENT_CENTER
	uv.add_theme_constant_override("separation", 0)
	uv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	up.add_child(uv)
	var a1 := _icon_text("up", "Mejorar" if v < mx else "Máximo", 24, Color.WHITE if can else Color(1, 1, 1, 0.45), 26.0, true, Color(0.35, 1.0, 0.4))
	a1.set_anchors_preset(Control.PRESET_TOP_LEFT)
	a1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a1.custom_minimum_size.y = 34
	uv.add_child(a1)
	if v < mx:
		var a2 := _icon_text("gem", "%d punto%s" % [c, "" if c == 1 else "s"], 18, GOLD if can else Color(1, 1, 1, 0.4), 20.0, true, Color(0.75, 0.4, 1.0))
		a2.set_anchors_preset(Control.PRESET_TOP_LEFT)
		a2.custom_minimum_size.y = 26
		uv.add_child(a2)
	var rs := _btn("Repartir de nuevo", func(): SaveData.reset_stat_points(); refresh(), Vector2(0, 36), Color(0.04, 0.07, 0.17), 14)
	rs.name = "Reset"
	_detail.add_child(rs)

## Lo que da un atributo en un nivel concreto (mismas fórmulas que Progression)
static func effect_text(k: String, v: int) -> String:
	var f := float(v)
	match k:
		"salud": return "Vida máxima %d" % int(100 + 12 * v)
		"concentracion": return "Concentración %d · recarga +%d %% · precisión +%d %%" % [int(100 + 10 * v), int(8 * v), int(2 * v)]
		"fuerza": return "Impulso de salto +%.1f %% · carrera al saltar +%d %% · barras +%d %%" % [1.2 * f, int(4 * v), int(6 * v)]
		"giro_volteta": return "Velocidad de mortal +%.1f %%" % (3.5 * f)
		"giro_tirabuzon": return "Velocidad de tirabuzón +%.1f %%" % (3.5 * f)
		"equilibrio": return "Margen para posarte en vallas +%d %% · menos balanceo" % int(5 * v)
		"aterrizaje": return "Daño por caídas −%d %% · margen de recepción +%d %%" % [int(5 * v), int(3 * v)]
		"resistencia": return "Resistencia %d · recuperación +%d %%" % [int(100 + 10 * v), int(6 * v)]
		"tecnica": return "Puntos de combo +%.1f %% · tiempo para enlazar +%d %%" % [2.5 * f, int(4 * v)]
	return ""

func _fill_skills(p: Dictionary) -> void:
	if _sel_skill == "":
		_sel_skill = Skills.ORDER[0]
	if not Settings.rpg_skill_locks:
		_list.add_child(_lab("Ahora mismo todo está desbloqueado (para probar). Esto es lo que pedirá cada uno:", 14, GOLD))
	var branch := ""
	for id in Skills.ORDER:
		var d: Array = Skills.TREE[id]
		if String(d[1]) != branch:
			branch = String(d[1])
			_list.add_child(_lab(branch.to_upper(), 15, EDGE_HI, HORIZONTAL_ALIGNMENT_LEFT, _bold))
		var ok := Skills.unlocked(p, id) or not (Settings.rpg_skill_locks or Skills.DOMINIO.has(id))
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 44)
		row.focus_mode = Control.FOCUS_NONE
		var sel: bool = id == _sel_skill
		row.add_theme_stylebox_override("normal", _cut(ROW_SEL if sel else ROW, EDGE_HI if sel else Color(EDGE, 0.3), 2 if sel else 1, 10, 0))
		row.add_theme_stylebox_override("hover", _cut(ROW_SEL, Color(EDGE_HI, 0.8), 1, 10, 0))
		row.pressed.connect(func(): _sel_skill = id; refresh())
		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 12; hb.offset_right = -12
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var mark := _lab("✓" if ok else "✗", 20, Color(0.45, 1, 0.6) if ok else Color(1, 0.45, 0.45))
		mark.custom_minimum_size.x = 24
		hb.add_child(mark)
		var nm := _lab(String(d[0]), 17, Color.WHITE if ok else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, _bold)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm)
		hb.add_child(_lab("Nivel %d" % int(d[2]), 13, TXT2))
		_list.add_child(row)
	var d2: Array = Skills.TREE[_sel_skill]
	var ok2 := Skills.unlocked(p, _sel_skill) or not (Settings.rpg_skill_locks or Skills.DOMINIO.has(_sel_skill))
	var ic := IconRect.new()
	ic.kind = "run" if String(d2[1]) == "Parkour" else ("twist" if String(d2[1]) == "Tirabuzón" else "flip")
	ic.col = EDGE_HI; ic.glow = true
	ic.custom_minimum_size = Vector2(0, 90)
	_detail.add_child(ic)
	_detail.add_child(_lab(String(d2[0]), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _italic))
	_detail.add_child(_gold_line())
	var ds := _lab(String(d2[5]), 15, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(ds)
	var req := ["Nivel %d" % int(d2[2])]
	for sk in (d2[3] as Dictionary):
		req.append("%s %d" % [String(STAT_UI[sk][0]), int(d2[3][sk])])
	if String(d2[4]) != "":
		req.append(String(Skills.TREE[String(d2[4])][0]))
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _cut(Color(0.03, 0.07, 0.17, 0.95), Color(EDGE, 0.5), 1, 8, 10))
	var bvb := VBoxContainer.new()
	box.add_child(bvb)
	bvb.add_child(_lab("Requisitos:", 17, GOLD, HORIZONTAL_ALIGNMENT_CENTER, _italic))
	var rq := _lab(" · ".join(req), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	rq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bvb.add_child(rq)
	_detail.add_child(box)
	var st := _lab("DESBLOQUEADA" if ok2 else Skills.missing(p, _sel_skill), 17, Color(0.45, 1, 0.6) if ok2 else Color(1, 0.7, 0.45), HORIZONTAL_ALIGNMENT_CENTER, _bold)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(st)

func _fill_records(p: Dictionary) -> void:
	_list.add_child(_lab("DESAFÍOS DE HOY  ·  %s" % Challenges.today(), 15, EDGE_HI, HORIZONTAL_ALIGNMENT_LEFT, _bold))
	for c in Challenges.ensure(p):
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _cut(ROW, Color(EDGE, 0.3), 1, 10, 8))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var nm := _lab(("✓ " if c.done else "") + Challenges.text(c), 16, Color(0.45, 1, 0.6) if c.done else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, _bold)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm)
		var bar := BarRect.new()
		bar.frac = float(c.n) / maxf(float(c.target), 1.0); bar.col = GOLD
		bar.custom_minimum_size = Vector2(120, 9)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(bar)
		hb.add_child(_lab("%d/%d · +%d XP" % [int(c.n), int(c.target), int(c.xp)], 13, TXT2))
		_list.add_child(row)
	var st: Dictionary = SaveData.stats
	var col: Node = game.rpg.collectibles if game and game.get("rpg") else null
	var lines := [
		["Puntuación guardada", str(int(SaveData.get_record("saved_score", 0)))],
		["Mejor combo", str(int(SaveData.get_record("freerun_best_combo", 0)))],
		["Experiencia total", str(int(p.get("total_xp", 0)))],
		["Mayor caída superada", "%.1f m" % float(SaveData.get_record("max_drop", 0.0))],
		["Más tiempo en el aire", "%.2f s" % float(SaveData.get_record("max_air", 0.0))],
		["Mortales", str(int(st.get("flips_total", 0)))],
		["Recepciones perfectas", str(int(st.get("perfect_landings", 0)))],
		["Recorridos terminados", str(int(st.get("courses_done", 0)))],
		["Zonas descubiertas", str(int(st.get("discovered", 0)))],
		["Desafíos completados", str(int(st.get("daily_done", 0)))],
		["Game over", str(int(st.get("game_overs", 0)))],
	]
	_list.add_child(_lab("RÉCORDS", 15, EDGE_HI, HORIZONTAL_ALIGNMENT_LEFT, _bold))
	for l in lines:
		var hb := HBoxContainer.new()
		var a := _lab(l[0], 15, TXT2)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(a)
		hb.add_child(_lab(l[1], 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, _bold))
		_list.add_child(hb)
	var ic := IconRect.new()
	ic.kind = "gem"; ic.col = Color(0.75, 0.4, 1.0); ic.glow = true
	ic.custom_minimum_size = Vector2(0, 84)
	_detail.add_child(ic)
	_detail.add_child(_lab("Coleccionables", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, _italic))
	_detail.add_child(_gold_line())
	if col:
		for e in [["fragment", "Fragmentos azules", Color(0.3, 0.7, 1.0), 10], ["crystal", "Cristales dorados", GOLD, 50], ["core", "Núcleos morados", Color(0.75, 0.35, 1.0), 150]]:
			_detail.add_child(_lab("%s  ·  %d XP" % [e[1], e[3]], 15, e[2], HORIZONTAL_ALIGNMENT_LEFT, _bold))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			var bar := BarRect.new()
			bar.frac = float(col.taken_count(e[0])) / maxf(float(col.total(e[0])), 1.0); bar.col = e[2]
			bar.custom_minimum_size = Vector2(180, 10)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(bar)
			hb.add_child(_lab("%d / %d" % [col.taken_count(e[0]), col.total(e[0])], 14))
			_detail.add_child(hb)
	var info := _lab("Más XP: trucos, combos, recepciones perfectas, recorridos, zonas nuevas y desafíos. Clasificaciones online: todavía no.", 13, TXT2)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(info)

# ------------------------------------------------------------------ piezas

## Caja con las esquinas cortadas en diagonal (estilo ciencia ficción)
func _cut(bg: Color, border: Color, bw: int, cut: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(cut)
	sb.corner_detail = 1
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	if bw >= 2:
		sb.shadow_color = Color(border, 0.3)
		sb.shadow_size = 5
	return sb

func _style_btn(b: Button, bg: Color, border: Color, cut: int) -> void:
	b.add_theme_stylebox_override("normal", _cut(bg, border, 2, cut, 4))
	b.add_theme_stylebox_override("hover", _cut(bg.lightened(0.12), EDGE_HI, 2, cut, 4))
	b.add_theme_stylebox_override("pressed", _cut(bg.lightened(0.28), Color.WHITE, 2, cut, 4))
	b.add_theme_stylebox_override("disabled", _cut(bg, border, 1, cut, 4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _lab(t: String, size: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", int(size * _k))
	l.add_theme_color_override("font_color", col)
	if font:
		l.add_theme_font_override("font", font)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _btn(t: String, cb: Callable, sz: Vector2, bg: Color, fs: int) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	if fs > 0:
		b.add_theme_font_size_override("font_size", int(fs * _k))
	_style_btn(b, bg, Color(EDGE, 0.8), 10)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.pressed.connect(cb)
	return b

## Icono + texto centrados (para pestañas y botones)
func _icon_text(kind: String, text: String, fs: int, col: Color, icon_px: float, italic := false, icon_col := Color(-1, 0, 0)) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := IconRect.new()
	ic.kind = kind
	ic.col = col if icon_col.r < 0.0 else icon_col
	ic.custom_minimum_size = Vector2(icon_px, icon_px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	hb.add_child(_lab(text, fs, col, HORIZONTAL_ALIGNMENT_LEFT, _italic if italic else _bold))
	return hb

func _gold_line() -> Control:
	var s := ColorRect.new()
	s.color = Color(GOLD, 0.7)
	s.custom_minimum_size = Vector2(0, 2)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

## Icono vectorial dentro de un control
class IconRect extends Control:
	var kind := "heart"
	var col := Color.WHITE
	var glow := false
	var scale_r := 0.5
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := minf(size.x, size.y) * scale_r
		var c := size * 0.5
		if glow:
			for i in 5:
				Neon.disc(self, c, r * (1.0 - i * 0.1), Color(col, 0.04 + i * 0.025))
			r *= 0.68
		UiIcons.draw(self, kind, c, r, col)

## Barra con relleno de color y brillo
class BarRect extends Control:
	var frac := 0.0
	var col := Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.0, 0.02, 0.08, 0.9))
		var fw := size.x * clampf(frac, 0.0, 1.0)
		if fw > 0.0:
			draw_rect(Rect2(0, 0, fw, size.y), col)
			draw_rect(Rect2(0, 0, fw, size.y * 0.4), Color(1, 1, 1, 0.25))
			draw_rect(Rect2(fw - 2.0, -1.0, 3.0, size.y + 2.0), Color(1, 1, 1, 0.7))
		draw_rect(r, Color(0.5, 0.7, 1.0, 0.25), false, 1.0)

## Emblema dorado con alas y el número de nivel, con el título encima
class Emblem extends Control:
	var level := 1
	var title := "ATLETA"
	var bold: Font
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.66)
		var r := 34.0
		var gold := Color(1.0, 0.78, 0.25)
		var gold2 := Color(1.0, 0.92, 0.55)
		# Alas: plumas en abanico a cada lado
		for sx in [-1.0, 1.0]:
			for i in 6:
				var a := deg_to_rad(-12.0 - i * 13.0)
				var dir: Vector2 = Vector2(cos(a) * sx, sin(a))
				var p0 := c + Vector2(sx * r * 0.7, -4.0 + i * 3.0)
				var ln := 118.0 - i * 13.0
				var p1 := p0 + dir * ln
				var n: Vector2 = dir.orthogonal() * (16.0 - i * 1.2) * sx
				var cc := gold.lerp(gold2, float(i) / 6.0)
				draw_colored_polygon(PackedVector2Array([p0 + n, p1, p0 - n * 0.6]), Color(cc, 0.95 - i * 0.07))
		# Rayos de luz detrás
		for i in 12:
			var a := TAU * i / 12.0
			draw_line(c, c + Vector2(cos(a), sin(a)) * r * 1.6, Color(1, 0.85, 0.4, 0.18), 3.0)
		Neon.disc(self, c, r + 8.0, Color(1, 0.8, 0.3, 0.25))
		Neon.disc(self, c, r + 3.0, gold)
		Neon.disc(self, c, r - 2.0, Color(0.35, 0.18, 0.02))
		Neon.disc(self, c, r - 6.0, Color(0.12, 0.06, 0.02))
		Neon.ring(self, c, r - 6.0, 2.0, gold2)
		var f: Font = bold if bold else ThemeDB.fallback_font
		var ls := 40 if level < 10 else (34 if level < 100 else 26)
		var lt := str(level)
		var tw := f.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls)
		draw_string_outline(f, c + Vector2(-tw.x * 0.5, ls * 0.36), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, 6, Color(0.25, 0.1, 0.0))
		draw_string(f, c + Vector2(-tw.x * 0.5, ls * 0.36), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, ls, gold2)
		var ts := 28
		var ttw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts)
		var tp := Vector2(size.x * 0.5 - ttw.x * 0.5, 26.0)
		draw_string_outline(f, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, 8, Color(0.2, 0.08, 0.0))
		draw_string(f, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, gold2)
