class_name AttributesWindow
extends Control
## Ventana de distribución de puntos durante la partida (estilo RPG): lista compacta de atributos con
## su barra y un botón + grande, ficha del atributo seleccionado (qué hace ahora y qué da el siguiente
## nivel) y botón MEJORAR. Pestañas: ATRIBUTOS · HABILIDADES · RÉCORDS.
## Al abrirla en juego se congela la partida (sin abrir el menú de pausa) y al cerrarla todo sigue
## exactamente igual. Usa la misma progresión (SaveData / Progression / Skills).

signal closed

const BG := Color(0.035, 0.06, 0.15, 0.86)
const ROW := Color(0.07, 0.11, 0.24, 0.92)
const ROW_SEL := Color(0.10, 0.20, 0.42, 0.96)
const EDGE := Color(0.25, 0.6, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const TXT2 := Color(0.78, 0.84, 1.0, 0.75)

const STAT_UI := {
	"salud":          ["Salud", Color(1.0, 0.3, 0.35), "heart"],
	"concentracion":  ["Concentración", Color(0.25, 0.75, 1.0), "target"],
	"fuerza":         ["Fuerza", Color(1.0, 0.62, 0.2), "up"],
	"giro_volteta":   ["Giro · Voltereta", Color(0.72, 0.45, 1.0), "flip"],
	"giro_tirabuzon": ["Giro · Tirabuzón", Color(0.95, 0.4, 0.9), "twist"],
	"equilibrio":     ["Equilibrio", Color(0.35, 0.95, 0.45), "balance"],
	"aterrizaje":     ["Aterrizaje", Color(0.3, 0.95, 0.9), "land"],
	"resistencia":    ["Resistencia", Color(1.0, 0.88, 0.25), "bolt"],
	"tecnica":        ["Técnica", Color(0.65, 0.55, 1.0), "star"],
}

var game: Node
var ui_theme: Theme
var tab := "stats"
var selected := "salud"
var _sel_skill := ""
var _from_pause := false
var _cam_off := 0.0
var _touch_was := false

var _win: PanelContainer
var _pts_lbl: Label
var _lvl_lbl: Label
var _xp_lbl: Label
var _xp_bar: Control
var _tabs: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _row_h := 56.0
var _k := 1.0                    # escala de texto (móvil un poco más grande)

func setup(g: Node, th: Theme) -> void:
	game = g
	ui_theme = th
	theme = th
	name = "AttributesWindow"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP           # la partida no recibe toques mientras está abierta
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	_k = 1.15 if touch else 1.0
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.18)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: close())
	add_child(dim)
	_win = PanelContainer.new()
	_win.add_theme_stylebox_override("panel", _box(BG, EDGE, 2, 16, 14))
	_win.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_win.add_child(v)
	# Cabecera compacta: nivel + XP · puntos disponibles · cerrar
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	_lvl_lbl = _lab("NV 1", 22, Color(0.8, 0.7, 1.0))
	head.add_child(_lvl_lbl)
	var xpv := VBoxContainer.new()
	xpv.add_theme_constant_override("separation", 2)
	xpv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(xpv)
	_xp_bar = _bar(Vector2(220, 10), 0.0, Color(0.6, 0.45, 1.0))
	xpv.add_child(_xp_bar)
	_xp_lbl = _lab("", 12, TXT2)
	xpv.add_child(_xp_lbl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _box(Color(0.12, 0.09, 0.02, 0.9), GOLD, 2, 18, 6))
	_pts_lbl = _lab("Puntos: 0", 20, GOLD)
	pill.add_child(_pts_lbl)
	head.add_child(pill)
	var x := _btn("✕", func(): close(), Vector2(52, 46), Color(0.1, 0.14, 0.3), 24)
	x.name = "Close"
	head.add_child(x)
	# Pestañas
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	for t in [["stats", "Atributos"], ["skills", "Habilidades"], ["records", "Récords y desafíos"]]:
		var b := _btn(t[1], func(): _set_tab(t[0]), Vector2(0, 44), ROW, 17)
		b.set_meta("tab", t[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(b)
	# Cuerpo: lista a la izquierda, ficha a la derecha
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 5)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", _box(Color(0.05, 0.09, 0.2, 0.92), Color(EDGE, 0.6), 1, 12, 14))
	dp.custom_minimum_size.x = 320
	body.add_child(dp)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	dp.add_child(_detail)
	visible = false
	SaveData.progress_changed.connect(func(): if visible: refresh())
	get_viewport().size_changed.connect(_layout)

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
	# Se ocultan los controles táctiles y el panel de vida para dejar ver al atleta
	var tc: Control = game.ui.touch if game.ui else null
	_touch_was = tc != null and tc.visible
	if tc:
		tc.visible = false
	_layout()
	_frame_player(true)
	if game.ui and game.ui.rpg_hud:
		game.ui.rpg_hud.queue_redraw()
	refresh()
	get_parent().move_child(self, get_parent().get_child_count() - 1)

func close() -> void:
	if not visible:
		return
	visible = false
	_frame_player(false)
	if game.ui and game.ui.touch and _touch_was:
		game.ui.touch.visible = true
	if game.ui and game.ui.rpg_hud:
		game.ui.rpg_hud.queue_redraw()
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
	var w := clampf(vs.x - 300.0, minf(vs.x - 24.0, 900.0), 1060.0)
	var h := minf(vs.y - 20.0, 660.0)
	_win.position = Vector2(vs.x - w - 16.0, (vs.y - h) * 0.5)
	_win.size = Vector2(w, h)
	_win.custom_minimum_size = Vector2(w, h)
	# Altura de fila para que los 9 atributos quepan sin desplazar
	_row_h = clampf((h - 150.0) / 9.0 - 5.0, 44.0, 60.0)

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
	var frac := (free_w * 0.58) / vs.x                       # dónde queremos al atleta (0..1)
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
	var lv := int(p.level)
	_lvl_lbl.text = "NIVEL %d" % lv
	var frac := 1.0 if lv >= Progression.MAX_LEVEL else float(p.xp) / float(Progression.xp_needed(lv))
	_set_bar(_xp_bar, frac)
	_xp_lbl.text = "MÁX" if lv >= Progression.MAX_LEVEL else "%d / %d XP" % [int(p.xp), Progression.xp_needed(lv)]
	_pts_lbl.text = "Puntos de atributo: %d" % int(p.points)
	for b in _tabs.get_children():
		var on: bool = b.get_meta("tab") == tab
		b.add_theme_stylebox_override("normal", _box(Color(0.12, 0.3, 0.75, 0.95) if on else ROW, EDGE if on else Color(EDGE, 0.25), 2 if on else 1, 10, 6))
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
	var row := Button.new()
	row.name = "Row_" + k
	row.custom_minimum_size = Vector2(0, _row_h)
	row.focus_mode = Control.FOCUS_NONE
	var sel := k == selected
	row.add_theme_stylebox_override("normal", _box(ROW_SEL if sel else ROW, (u[1] as Color) if sel else Color(EDGE, 0.3), 2 if sel else 1, 10, 0))
	row.add_theme_stylebox_override("hover", _box(ROW_SEL, Color(EDGE, 0.7), 1, 10, 0))
	row.add_theme_stylebox_override("pressed", _box(ROW_SEL, EDGE, 2, 10, 0))
	row.pressed.connect(func(): selected = k; refresh())
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8; hb.offset_right = -8
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)
	var ic := StatIcon.new()
	ic.kind = String(u[2]); ic.col = u[1]
	ic.custom_minimum_size = Vector2(_row_h - 10.0, _row_h - 10.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(tv)
	tv.add_child(_lab(String(u[0]), 18))
	var desc := _lab(Progression.stat_info(k), 12, TXT2)
	desc.clip_text = true
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(desc)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(bv)
	var nl := _lab("Nivel %d / %d" % [v, mx], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	bv.add_child(nl)
	bv.add_child(_bar(Vector2(170, 9), float(v) / float(mx), u[1]))
	var can := Progression.can_raise(p, k)
	var plus := _btn("+" if v < mx else "MÁX", func(): _raise(k), Vector2(_row_h - 4.0, _row_h - 8.0),
		Color(0.12, 0.42, 1.0) if can else Color(0.12, 0.15, 0.26), 30 if v < mx else 13)
	plus.name = "Plus_" + k
	plus.disabled = not can
	plus.tooltip_text = "Cuesta %d punto%s" % [Progression.cost(v), "" if Progression.cost(v) == 1 else "s"]
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
	var ic := StatIcon.new()
	ic.kind = String(u[2]); ic.col = u[1]; ic.glow = true
	ic.custom_minimum_size = Vector2(0, 92)
	_detail.add_child(ic)
	_detail.add_child(_lab(String(u[0]), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var d := _lab(Progression.stat_info(k), 15, TXT2, HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(d)
	_detail.add_child(_sep())
	_detail.add_child(_lab("Ahora (nivel %d)" % v, 13, TXT2, HORIZONTAL_ALIGNMENT_CENTER))
	var now := _lab(effect_text(k, v), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(now)
	if v < mx:
		_detail.add_child(_lab("Siguiente nivel", 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
		var nx := _lab(effect_text(k, v + 1), 15, Color(0.75, 1.0, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
		nx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(nx)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(fill)
	var c := Progression.cost(v)
	var can := Progression.can_raise(p, k)
	var up := _btn("MÁXIMO" if v >= mx else "▲ MEJORAR  ·  %d punto%s" % [c, "" if c == 1 else "s"], func(): _raise(k), Vector2(0, 58),
		Color(0.12, 0.42, 1.0) if can else Color(0.12, 0.15, 0.26), 19)
	up.name = "Upgrade"
	up.disabled = not can
	_detail.add_child(up)
	var rs := _btn("Repartir de nuevo", func(): SaveData.reset_stat_points(); refresh(), Vector2(0, 40), Color(0.08, 0.1, 0.2), 14)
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
		_list.add_child(_lab("Desbloqueos desactivados en Ajustes: tienes todos los movimientos", 15, GOLD))
	var branch := ""
	for id in Skills.ORDER:
		var d: Array = Skills.TREE[id]
		if String(d[1]) != branch:
			branch = String(d[1])
			_list.add_child(_lab(branch.to_upper(), 15, Color(0.55, 0.8, 1.0)))
		var ok := Skills.unlocked(p, id)
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 44)
		row.focus_mode = Control.FOCUS_NONE
		var sel: bool = id == _sel_skill
		row.add_theme_stylebox_override("normal", _box(ROW_SEL if sel else ROW, EDGE if sel else Color(EDGE, 0.25), 2 if sel else 1, 10, 0))
		row.add_theme_stylebox_override("hover", _box(ROW_SEL, Color(EDGE, 0.7), 1, 10, 0))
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
		var nm := _lab(String(d[0]), 17, Color.WHITE if ok else Color(1, 1, 1, 0.6))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm)
		hb.add_child(_lab("Nivel %d" % int(d[2]), 13, TXT2))
		_list.add_child(row)
	var d2: Array = Skills.TREE[_sel_skill]
	var ok2 := Skills.unlocked(p, _sel_skill)
	_detail.add_child(_lab(String(d2[1]).to_upper(), 13, Color(0.55, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER))
	_detail.add_child(_lab(String(d2[0]), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	var ds := _lab(String(d2[5]), 15, TXT2, HORIZONTAL_ALIGNMENT_CENTER)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(ds)
	_detail.add_child(_sep())
	var req := ["Nivel %d" % int(d2[2])]
	for sk in (d2[3] as Dictionary):
		req.append("%s %d" % [String(STAT_UI[sk][0]), int(d2[3][sk])])
	if String(d2[4]) != "":
		req.append(String(Skills.TREE[String(d2[4])][0]))
	_detail.add_child(_lab("Requisitos", 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var rq := _lab(" · ".join(req), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	rq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(rq)
	var st := _lab("DESBLOQUEADA" if ok2 else Skills.missing(p, _sel_skill), 16, Color(0.45, 1, 0.6) if ok2 else Color(1, 0.7, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(st)

func _fill_records(p: Dictionary) -> void:
	_list.add_child(_lab("DESAFÍOS DE HOY  ·  %s" % Challenges.today(), 15, Color(0.55, 0.8, 1.0)))
	for c in Challenges.ensure(p):
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _box(ROW, Color(EDGE, 0.25), 1, 10, 8))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var nm := _lab(("✓ " if c.done else "") + Challenges.text(c), 16, Color(0.45, 1, 0.6) if c.done else Color.WHITE)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm)
		hb.add_child(_bar(Vector2(140, 9), float(c.n) / maxf(float(c.target), 1.0), GOLD))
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
	_list.add_child(_lab("RÉCORDS", 15, Color(0.55, 0.8, 1.0)))
	for l in lines:
		var hb := HBoxContainer.new()
		var a := _lab(l[0], 15, TXT2)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(a)
		hb.add_child(_lab(l[1], 15))
		_list.add_child(hb)
	_detail.add_child(_lab("Coleccionables", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	if col:
		for e in [["fragment", "Fragmentos azules", Color(0.3, 0.7, 1.0), 10], ["crystal", "Cristales dorados", GOLD, 50], ["core", "Núcleos morados", Color(0.75, 0.35, 1.0), 150]]:
			_detail.add_child(_lab("%s  (%d XP)" % [e[1], e[3]], 15, e[2]))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			hb.add_child(_bar(Vector2(190, 10), float(col.taken_count(e[0])) / maxf(float(col.total(e[0])), 1.0), e[2]))
			hb.add_child(_lab("%d / %d" % [col.taken_count(e[0]), col.total(e[0])], 14))
			_detail.add_child(hb)
	_detail.add_child(_sep())
	var info := _lab("Más XP: trucos, combos, recepciones perfectas, recorridos, zonas nuevas y desafíos. Clasificaciones online: todavía no.", 13, TXT2)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(info)

# ------------------------------------------------------------------ piezas

func _box(bg: Color, border: Color, bw: int, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if bw >= 2:
		sb.shadow_color = Color(border, 0.25)
		sb.shadow_size = 6
	return sb

func _lab(t: String, size: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", int(size * _k))
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _btn(t: String, cb: Callable, sz: Vector2, bg: Color, fs: int) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(fs * _k))
	b.add_theme_stylebox_override("normal", _box(bg, Color(EDGE, 0.8), 2, 10, 6))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.15), EDGE, 2, 10, 6))
	b.add_theme_stylebox_override("pressed", _box(bg.lightened(0.3), Color.WHITE, 2, 10, 6))
	b.add_theme_stylebox_override("disabled", _box(Color(0.08, 0.1, 0.18, 0.9), Color(EDGE, 0.2), 1, 10, 6))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.pressed.connect(cb)
	return b

func _sep() -> Control:
	var s := ColorRect.new()
	s.color = Color(EDGE, 0.35)
	s.custom_minimum_size = Vector2(0, 2)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

func _bar(sz: Vector2, frac: float, col: Color) -> Control:
	var bg := Panel.new()
	bg.custom_minimum_size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, int(sz.y * 0.5), 0))
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", _box(col, Color(0, 0, 0, 0), 0, int(sz.y * 0.5), 0))
	fill.size = Vector2(sz.x * clampf(frac, 0.0, 1.0), sz.y)
	fill.visible = frac > 0.0
	bg.add_child(fill)
	return bg

func _set_bar(bar: Control, frac: float) -> void:
	var fill: Control = bar.get_node("Fill")
	fill.size = Vector2(bar.custom_minimum_size.x * clampf(frac, 0.0, 1.0), bar.custom_minimum_size.y)
	fill.visible = frac > 0.0

## Iconos vectoriales dibujados (sin texturas ni emojis: se ven igual en todos los dispositivos)
class StatIcon extends Control:
	var kind := "heart"
	var col := Color.WHITE
	var glow := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := size * 0.5
		if glow:
			for i in 4:
				draw_circle(c, r * (1.0 - i * 0.12), Color(col, 0.05 + i * 0.03))
			r *= 0.7
		var w := maxf(r * 0.16, 2.0)
		match kind:
			"heart":
				draw_circle(c + Vector2(-r * 0.36, -r * 0.18), r * 0.42, col)
				draw_circle(c + Vector2(r * 0.36, -r * 0.18), r * 0.42, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.77, -r * 0.05), c + Vector2(r * 0.77, -r * 0.05), c + Vector2(0, r * 0.8)]), col)
			"target":
				draw_arc(c, r * 0.72, 0, TAU, 32, col, w)
				draw_arc(c, r * 0.36, 0, TAU, 24, col, w)
				draw_line(c + Vector2(-r, 0), c + Vector2(-r * 0.5, 0), col, w)
				draw_line(c + Vector2(r, 0), c + Vector2(r * 0.5, 0), col, w)
				draw_line(c + Vector2(0, -r), c + Vector2(0, -r * 0.5), col, w)
				draw_line(c + Vector2(0, r), c + Vector2(0, r * 0.5), col, w)
				draw_circle(c, r * 0.12, col)
			"up":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.7, -r * 0.1), c + Vector2(r * 0.28, -r * 0.1),
					c + Vector2(r * 0.28, r * 0.8), c + Vector2(-r * 0.28, r * 0.8), c + Vector2(-r * 0.28, -r * 0.1), c + Vector2(-r * 0.7, -r * 0.1)]), col)
			"flip":
				draw_arc(c, r * 0.65, deg_to_rad(-60), deg_to_rad(250), 32, col, w * 1.3)
				var tip := c + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * r * 0.65
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.3, -r * 0.12), tip + Vector2(r * 0.22, -r * 0.3), tip + Vector2(r * 0.12, r * 0.25)]), col)
			"twist":
				for i in 3:
					var y := c.y - r * 0.6 + i * r * 0.55
					draw_arc(Vector2(c.x, y), r * 0.6, deg_to_rad(200), deg_to_rad(340), 16, col, w)
					draw_arc(Vector2(c.x, y + r * 0.1), r * 0.6, deg_to_rad(20), deg_to_rad(160), 16, Color(col, 0.55), w)
				draw_line(c + Vector2(0, -r * 0.9), c + Vector2(0, r * 0.9), col, w * 0.8)
			"balance":
				draw_line(c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.75), col, w)
				draw_line(c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(r * 0.8, -r * 0.45), col, w)
				draw_line(c + Vector2(-r * 0.4, r * 0.75), c + Vector2(r * 0.4, r * 0.75), col, w)
				for sx in [-1.0, 1.0]:
					var a := c + Vector2(sx * r * 0.62, -r * 0.45)
					draw_colored_polygon(PackedVector2Array([a + Vector2(-r * 0.32, r * 0.5), a + Vector2(r * 0.32, r * 0.5), a + Vector2(0, r * 0.68)]), col)
					draw_line(a, a + Vector2(-r * 0.3, r * 0.5), col, w * 0.6)
					draw_line(a, a + Vector2(r * 0.3, r * 0.5), col, w * 0.6)
			"land":
				draw_line(c + Vector2(-r * 0.85, r * 0.7), c + Vector2(r * 0.85, r * 0.7), col, w * 1.3)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.45), c + Vector2(r * 0.55, -r * 0.1), c + Vector2(r * 0.22, -r * 0.1),
					c + Vector2(r * 0.22, -r * 0.85), c + Vector2(-r * 0.22, -r * 0.85), c + Vector2(-r * 0.22, -r * 0.1), c + Vector2(-r * 0.55, -r * 0.1)]), col)
			"bolt":
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, -r * 0.9), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.05, r * 0.1),
					c + Vector2(-r * 0.25, r * 0.9), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)]), col)
			"star":
				var pts := PackedVector2Array()
				for i in 10:
					var a := -PI / 2.0 + i * PI / 5.0
					pts.append(c + Vector2(cos(a), sin(a)) * (r * 0.9 if i % 2 == 0 else r * 0.4))
				draw_colored_polygon(pts, col)
