class_name KitSettings
extends Control
## AJUSTES con el estilo de la hoja: pestañas JUEGO · GRÁFICOS · SONIDO · CONTROLES, filas con
## «‹ valor ›», barra amarilla con porcentaje, interruptores amarillos y RESTABLECER / APLICAR.
## Cada fila cambia el ajuste real al momento; APLICAR lo guarda y cierra.

var ui: GameUI
var t := 0.0
var tab := 0
var scroll := 0.0
var max_scroll := 0.0
var panel := Rect2()
var list_rect := Rect2()
var tab_rects: Array = []
var rows: Array = []                 # definición de las filas de la pestaña activa
var row_h := 46.0
var reset_btn: KitUI.Btn
var apply_btn: KitUI.Btn
var close_btn: KitUI.Btn
var _drag_slider := -1
var _drag_scroll := false
var _press_pos := Vector2.ZERO
var _press_scroll := 0.0
var _moved := false

const TABS := ["JUEGO", "GRÁFICOS", "SONIDO", "CONTROLES", "DESARROLLO"]
const SKIP_RESET := ["controls_version", "gfx_auto_mobile", "ui_layout", "ui_flip"]

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	reset_btn = KitUI.Btn.new("RESTABLECER", "", false)
	reset_btn.pressed.connect(_reset)
	add_child(reset_btn)
	apply_btn = KitUI.Btn.new("APLICAR", "", true)
	apply_btn.pressed.connect(func():
		Settings.save_settings()
		visible = false)
	add_child(apply_btn)
	close_btn = KitUI.Btn.new("", "chev_l", false)
	close_btn.pressed.connect(func():
		Settings.save_settings()
		visible = false)
	add_child(close_btn)
	visible = false

func open() -> void:
	visible = true
	t = 0.0
	_set_tab(tab)
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func _set_tab(i: int) -> void:
	tab = i
	scroll = 0.0
	rows = _rows_for(i)
	_layout()

## Filas: [tipo, texto, clave, extra...]
## opt: opciones · bool · range: min, max · fixed: texto · button: callable · backflip
func _rows_for(i: int) -> Array:
	match i:
		0:
			return [["fixed", "Idioma", "", "Español"],
				["range", "Sensibilidad", "camera_sensitivity", 0.3, 2.5],
				["bool", "Invertir eje Y", "invert_camera_y"],
				["bool", "Vibración", "vibration"],
				["bool", "Mostrar FPS", "show_fps"],
				["opt", "Ayuda de rotación", "rotation_assist", ["Pro (sin ayudas)", "Media", "Alta"]],
				["backflip", "Estilo de backflip", "backflip_style"],
				["opt", "Estilo de mortales", "flip_anim_style", ["Clásico (agrupado)", "Capturado (más abierto)", "Variado"]],
				["bool", "Parkour automático con SALTO", "parkour_auto"],
				["bool", "Modo supervivencia (daño y vida)", "rpg_survival"],
				["bool", "Bloquear trucos avanzados", "rpg_skill_locks"],
				["bool", "Cámara de cine en los mortales", "flip_cine"],
				["bool", "Cámara lenta al empezar un mortal", "slow_motion"],
				["bool", "Tiempo lento en tirabuzones", "twist_slowmo"],
				["bool", "Cámara lenta y lateral al despegar", "takeoff_cam"],
				["opt", "Cámara", "camera_mode", ["Híbrida", "Manual", "Automática", "Pro"]],
				["range", "Distancia cámara", "camera_distance", 0.8, 2.0],
				["range", "Altura cámara", "camera_height", 0.4, 2.0],
				["range", "Cámara cinematográfica", "camera_fx", 0.0, 1.5],
				["range", "Rapidez de la cámara", "camera_response", 0.4, 2.0],
				["range", "Giro: sensibilidad", "twist_sensitivity", 0.5, 2.0],
				["range", "Giro: velocidad máxima", "twist_max_speed", 8.0, 22.0],
				["range", "Giro: aceleración", "twist_accel", 40.0, 240.0],
				["range", "Giro: frenada al soltar", "twist_decel", 20.0, 160.0],
				["range", "Giro: asistencia", "twist_assist", 0.0, 1.0]]
		1:
			return [["opt", "Calidad", "graphics_preset", ["Baja", "Media", "Alta"]],
				["bool", "Desenfoque de velocidad", "motion_blur"],
				["bool", "Acabado de cine (nitidez y color)", "acabado"],
				["range", "Cantidad de desenfoque", "motion_blur_amount", 0.0, 1.5],
				["range", "Campo de visión", "camera_fov", 0.85, 1.2],
				["bool", "Mostrar FPS", "show_fps"],
				["button", "Medir rendimiento (60 s)", "", func(): _measure()],
				["button", "Diagnóstico de Barcelona (50 s)", "", func(): _diagnostico()],
				["button", "Ver último informe", "", func(): _last_report()]]
		2:
			var au: Array = [["range", "Volumen general", "master_volume", 0.0, 1.0], ["range", "Música", "music_volume", 0.0, 1.0]]
			if Musica.CREDITO != "":
				au.append(["button", Musica.CREDITO, "", func(): pass])
			return au
		4:                                   # zonas de prueba: no dan progreso ni tocan la historia
			return [["button", "VOR — Cámara de manifestación", "", func():
					Companero.suelta()
					if await RuinasPaquete.traer_extra(ui, "vor", "VOR", "res://assets/vor/vor.glb", true):
						VorPrueba.abrir(ui.game)
					else:
						ui.popup("No se ha podido descargar VOR: prueba otra vez con conexión", KitUI.YEL), "ENTRAR"],
				["button", "MOVIMIENTO — Arrancada y pivotaje", "", func():
					visible = false
					MovPrueba.abrir(ui.game), "ENTRAR"],
				["button", "VISIÓN CÓSMICA — El origen", "", func():
					Estallido.lanza(ui.game, "origen"), "VER"],
				["button", "MI PERSONAJE — archivo privado", "", func():
					if OS.has_feature("web"): MiPersonaje.elige()
					else: ui.popup("Tu personaje se carga desde la versión web", KitUI.YEL), "PUESTO" if MiPersonaje.puesto() else ("NO CARGÓ · ELEGIR" if MiPersonaje.fallo else "ELEGIR")]]
		_:
			return [["opt", "Controles de trucos", "trick_controls", ["Doble joystick", "Solo gestos", "Solo cruceta", "Gestos + cruceta", "Botonera", "SALTO + GIRO"]],
				["range", "Sensibilidad joystick", "gesture_sensitivity", 0.4, 2.0],
				["range", "Tamaño controles", "control_scale", 0.7, 1.4],
				["range", "Opacidad controles", "control_opacity", 0.2, 1.0],
				["bool", "GIRO dentro de SALTO", "giro_in_salto"],
				["bool", "Modo zurdo", "left_handed"],
				["bool", "Encuadre libre de controles", "camera_framing"],
				["bool", "Forzar controles táctiles", "force_touch_ui"],
				["button", "Editar controles", "", func(): _edit_controls()]]

## Medidor de rendimiento: se cierra la pausa, se juega 60 s y sale el informe.
func _measure() -> void:
	if ui.game == null or ui.game.in_menu:
		ui.popup("Empieza a jugar y mide desde la pausa", KitUI.YEL)
		return
	Settings.save_settings()
	visible = false
	ui.game.set_paused(false)
	ui.show_pause(false)
	ui.game.start_perf_measure()

## Apaga cosas una a una y mide: dice qué es lo que frena en ESTE aparato
func _diagnostico() -> void:
	if ui.game == null or ui.game.in_menu or not (OriginsRun.active is BcnRun):
		ui.popup("Entra en Barcelona y lánzalo desde la pausa", KitUI.YEL)
		return
	Settings.save_settings()
	visible = false
	ui.game.set_paused(false)
	ui.show_pause(false)
	BcnDiagnostico.lanza(ui.game)

func _last_report() -> void:
	var h := PerfPanel.history()
	if h.is_empty():
		ui.popup("Aún no hay informes: usa «Medir rendimiento»", KitUI.YEL)
		return
	visible = false
	ui.perf_panel.show_report(h[0])

func _edit_controls() -> void:
	Settings.save_settings()
	visible = false
	if ui.game:
		ui.game.set_paused(false)
		ui.show_pause(false)
	ui.touch.visible = true
	ui.touch.start_edit()

func _reset() -> void:
	var d: Node = Settings.get_script().new()
	for key in Settings._keys():
		if key in SKIP_RESET:
			continue
		Settings.set(key, d.get(key))
	d.free()
	Settings.apply_audio()
	Settings.changed.emit()
	ui.popup("Ajustes restablecidos", KitUI.YEL)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 40, 820.0)
	var ph := minf(size.y - 30, 640.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	tab_rects.clear()
	var tw := (pw - 80 - (TABS.size() - 1) * 10) / TABS.size()
	for i in TABS.size():
		tab_rects.append(Rect2(panel.position.x + 40 + i * (tw + 10), panel.position.y + 96, tw, 44))
	list_rect = Rect2(panel.position.x + 40, panel.position.y + 156, pw - 80, ph - 156 - 90)
	max_scroll = maxf(0.0, rows.size() * row_h - list_rect.size.y)
	scroll = clampf(scroll, 0.0, max_scroll)
	if reset_btn:
		reset_btn.size = Vector2(230, 50)
		reset_btn.position = Vector2(panel.position.x + 60, panel.end.y - 72)
		apply_btn.size = Vector2(230, 54)
		apply_btn.position = Vector2(panel.end.x - 290, panel.end.y - 74)
		close_btn.size = Vector2(54, 46)
		close_btn.position = Vector2(panel.end.x - 84, panel.position.y + 30)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

# ------------------------------------------------------------------ entrada

func _row_at(p: Vector2) -> int:
	if not list_rect.has_point(p):
		return -1
	var i := int((p.y - list_rect.position.y + scroll) / row_h)
	return i if i >= 0 and i < rows.size() else -1

func _ctrl_rect(i: int) -> Rect2:
	var y := list_rect.position.y + i * row_h - scroll
	var cx := list_rect.position.x + list_rect.size.x * 0.5
	return Rect2(cx, y + 4, list_rect.size.x * 0.5, row_h - 8)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		scroll = clampf(scroll + (-row_h if e.button_index == MOUSE_BUTTON_WHEEL_UP else row_h), 0.0, max_scroll)
		accept_event()
		return
	var pressed_ev: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch
	if pressed_ev:
		if e.pressed:
			_press_pos = e.position
			_press_scroll = scroll
			_moved = false
			for i in tab_rects.size():
				if (tab_rects[i] as Rect2).has_point(e.position):
					_set_tab(i)
					accept_event()
					return
			var r := _row_at(e.position)
			if r >= 0 and rows[r][0] == "range" and _ctrl_rect(r).has_point(e.position):
				_drag_slider = r
				_slide(r, e.position.x)
			elif list_rect.has_point(e.position):
				_drag_scroll = true
		else:
			if _drag_scroll and not _moved:
				var r := _row_at(e.position)
				if r >= 0:
					_tap_row(r, e.position)
			_drag_slider = -1
			_drag_scroll = false
		accept_event()
	elif e is InputEventMouseMotion or e is InputEventScreenDrag:
		if _drag_slider >= 0:
			_slide(_drag_slider, e.position.x)
		elif _drag_scroll:
			if absf(e.position.y - _press_pos.y) > 8:
				_moved = true
			scroll = clampf(_press_scroll - (e.position.y - _press_pos.y), 0.0, max_scroll)
		accept_event()

func _slide(i: int, x: float) -> void:
	var row: Array = rows[i]
	var bar := _bar_rect(i)
	var f := clampf((x - bar.position.x) / bar.size.x, 0.0, 1.0)
	var v := lerpf(float(row[3]), float(row[4]), f)
	Settings.set(String(row[2]), v)
	if String(row[2]) == "master_volume":
		Settings.apply_audio()

func _bar_rect(i: int) -> Rect2:
	var c := _ctrl_rect(i)
	return Rect2(c.position.x + 10, c.get_center().y - 7, c.size.x - 90, 14)

func _tap_row(i: int, p: Vector2) -> void:
	var row: Array = rows[i]
	var c := _ctrl_rect(i)
	var left := p.x < c.get_center().x
	var key := String(row[2])
	match String(row[0]):
		"bool":
			Settings.set(key, not bool(Settings.get(key)))
		"opt":
			var n: int = (row[3] as Array).size()
			Settings.set(key, posmod(int(Settings.get(key)) + (-1 if left else 1), n))
		"backflip":
			var nv := 1 - int(Settings.backflip_style)
			if nv == 1 and not Settings.backflip_real_unlocked():
				ui.popup("Te faltan %d backflips para desbloquearlo" % (Settings.BACKFLIP_REAL_UNLOCK - Settings.backflips_done()), Color(1, 0.7, 0.4))
			else:
				Settings.backflip_style = nv
		"button":
			(row[3] as Callable).call()
	if key == "graphics_preset" or key == "motion_blur" or key == "acabado":
		Settings.changed.emit()

# ------------------------------------------------------------------ dibujo

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.6))
	var a := CompUI.ease_in(t, 0.0, 0.25)
	var r := panel
	KitUI.slab(self, r, Color(0.05, 0.05, 0.07, 0.97), 24.0, 11)
	KitUI.icon(self, "gear", r.position + Vector2(66, 58), 44, KitUI.WHITE)
	KitUI.titulo(self, r.position + Vector2(104, 32), "AJUSTES", 42)
	for i in tab_rects.size():
		var tr: Rect2 = tab_rects[i]
		var sel := i == tab
		KitUI.brush(self, tr.grow_individual(4, 2, 8, 2), KitUI.YEL if sel else Color(0.14, 0.14, 0.17))
		KitUI.txt(self, Vector2(tr.position.x, tr.position.y + 31), TABS[i], 22, KitUI.INK if sel else KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	# filas (recortadas al área de la lista)
	for i in rows.size():
		var y := list_rect.position.y + i * row_h - scroll
		if y + row_h < list_rect.position.y - 1 or y > list_rect.end.y + 1:
			continue
		var fade := 1.0
		if y < list_rect.position.y:
			fade = clampf(1.0 - (list_rect.position.y - y) / row_h, 0.0, 1.0)
		elif y + row_h > list_rect.end.y:
			fade = clampf((list_rect.end.y - y) / row_h, 0.0, 1.0)
		_draw_row(i, y, fade * a)
	if max_scroll > 0.0:
		var sb := Rect2(list_rect.end.x + 12, list_rect.position.y, 4, list_rect.size.y)
		draw_rect(sb, Color(1, 1, 1, 0.12))
		var hh := sb.size.y * list_rect.size.y / (list_rect.size.y + max_scroll)
		draw_rect(Rect2(sb.position.x, sb.position.y + (sb.size.y - hh) * scroll / max_scroll, 4, hh), KitUI.YEL)

func _draw_row(i: int, y: float, a: float) -> void:
	var row: Array = rows[i]
	var x := list_rect.position.x
	if i % 2 == 0:
		draw_rect(Rect2(x, y + 2, list_rect.size.x, row_h - 4), Color(1, 1, 1, 0.035 * a))
	KitUI.txt(self, Vector2(x + 14, y + row_h * 0.5 + 9), String(row[1]), 24, Color(KitUI.WHITE, a), 0, HORIZONTAL_ALIGNMENT_LEFT, list_rect.size.x * 0.5 - 20, 600)
	var c := _ctrl_rect(i)
	var cy := c.get_center().y
	var key := String(row[2])
	match String(row[0]):
		"fixed":
			_arrows(c, String(row[3]), a, false)
		"opt":
			var opts: Array = row[3]
			_arrows(c, String(opts[clampi(int(Settings.get(key)), 0, opts.size() - 1)]), a, true)
		"backflip":
			var nm := "Captura real" if Settings.backflip_style == 1 else ("Clásico" if Settings.backflip_real_unlocked() else "Clásico (real bloqueado)")
			_arrows(c, nm, a, true)
		"bool":
			var on := bool(Settings.get(key))
			_arrows(Rect2(c.position, Vector2(c.size.x - 70, c.size.y)), "Sí" if on else "No", a, true)
			var pr := Rect2(c.end.x - 60, cy - 13, 52, 26)
			draw_rect(pr, Color(KitUI.YEL if on else Color(0.3, 0.3, 0.34), a))
			draw_circle(Vector2(pr.end.x - 13 if on else pr.position.x + 13, cy), 10, Color(KitUI.INK if on else KitUI.WHITE, a))
		"range":
			var mn := float(row[3])
			var mx := float(row[4])
			var f := clampf((float(Settings.get(key)) - mn) / (mx - mn), 0.0, 1.0)
			var bar := _bar_rect(i)
			KitUI.brush(self, bar.grow_individual(2, 4, 6, 4), Color(0.22, 0.22, 0.26, a))
			KitUI.brush(self, Rect2(bar.position - Vector2(2, 4), Vector2(maxf(bar.size.x * f, 6.0) + 6, bar.size.y + 8)), Color(KitUI.YEL, a))
			draw_circle(Vector2(bar.position.x + bar.size.x * f, cy), 11, Color(KitUI.WHITE, a))
			KitUI.txt(self, Vector2(bar.end.x + 14, cy + 9), "%d%%" % roundi(f * 100.0), 24, Color(KitUI.YEL, a))
		"button":
			var br := Rect2(c.position.x + 10, c.position.y + 2, c.size.x - 20, c.size.y - 4)
			KitUI.brush(self, br, Color(KitUI.CYAN, a))
			KitUI.txt(self, Vector2(br.position.x, cy + 8), String(row[4]) if row.size() > 4 else "ABRIR EDITOR", 22, Color(KitUI.INK, a), 0, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)

func _arrows(c: Rect2, val: String, a: float, live: bool) -> void:
	var cy := c.get_center().y
	var col := Color(KitUI.WHITE, a * (1.0 if live else 0.35))
	KitUI.icon(self, "chev_l", Vector2(c.position.x + 16, cy), 22, col)
	KitUI.icon(self, "chev_r", Vector2(c.end.x - 16, cy), 22, col)
	KitUI.txt(self, Vector2(c.position.x + 32, cy + 8), val, 22, Color(KitUI.WHITE, a), 0, HORIZONTAL_ALIGNMENT_CENTER, c.size.x - 64, 600)
