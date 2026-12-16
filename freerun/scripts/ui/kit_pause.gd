class_name KitPause
extends Control
## Pausa con el estilo de la hoja: panel de pincelada oscura, corona + EN PAUSA, CONTINUAR en amarillo
## y el resto de opciones en filas. Las herramientas extra (mapa, atleta, repetición...) van en una
## segunda columna de botones pequeños.

var ui: GameUI
var t := 0.0
var rows: Array = []
var extras: Array = []
var panel := Rect2()

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	var items := [["CONTINUAR", "play", func(): ui.resume_requested.emit()],
		["REINICIAR NIVEL", "restart", func(): ui.restart_requested.emit()],
		["OPCIONES", "gear", func(): ui.open_settings()],
		["MENÚ PRINCIPAL", "home", func(): ui.menu_requested.emit()]]
	if not OS.has_feature("web"):
		items.append(["SALIR AL ESCRITORIO", "exit", func(): get_tree().quit()])
	for i in items.size():
		var b := KitUI.Btn.new(items[i][0], items[i][1], i == 0)
		b.pressed.connect(items[i][2])
		add_child(b)
		rows.append(b)
	var ex := [["REAPARECER", "fall", func(): ui.respawn_requested.emit()],
		["MAPA", "map", func(): ui.open_map()],
		["ATLETA", "user", func(): ui.open_athlete()],
		["MOVIMIENTOS", "flip", func(): ui.open_library()],
		["TUTORIAL", "target", func(): ui.start_tutorial()],
		["GESTOS", "combo", func():
			ui.resume_requested.emit()
			Settings.trick_controls = 5
			ui.touch.toggle_training(true)],
		["REPETICIÓN", "history", func():
			ui.resume_requested.emit()
			ui._on_quick_action("replay")]]
	for e in ex:
		var b := KitUI.Btn.new(e[0], e[1], false)
		b.pressed.connect(e[2])
		add_child(b)
		extras.append(b)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or (what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree()):
		t = 0.0
		_layout()

## Lienzo de la hoja (834×311) centrado en la pantalla
func _f() -> float:
	return minf(size.y / 311.0, size.x / 834.0)

func _o() -> Vector2:
	var f := _f()
	return Vector2((size.x - 834.0 * f) * 0.5, (size.y - 311.0 * f) * 0.5)

func _layout() -> void:
	if rows.is_empty():
		return
	var f := _f()
	var o := _o()
	# CONTINUAR en y 98 y el resto cada 35 (filas de la hoja)
	for i in rows.size():
		var b: KitUI.Btn = rows[i]
		var h := (30.0 if i == 0 else 27.0) * f
		b.size = Vector2((300.0 if i == 0 else 270.0) * f, h)
		b.font_size = int((19.0 if i == 0 else 16.5) * f)
		b.position = o + Vector2(130.0 * f, (98.0 + 36.0 * i) * f - h * 0.5)
	panel = Rect2(o + Vector2(100, 22) * f, Vector2(330, 250) * f)
	# herramientas extra: fila de botones pequeños al pie de la pantalla
	var n := extras.size()
	var ew := minf((size.x - 60 - (n - 1) * 6) / n, 150.0)
	for i in n:
		var b: KitUI.Btn = extras[i]
		b.size = Vector2(ew, 32)
		b.font_size = 12
		b.position = Vector2(30 + i * (ew + 6), size.y - 70)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	var f := _f()
	var o := _o()
	# El juego sigue detrás con un velo azul noche (como la ciudad de la hoja)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.22, 0.72))
	ArenaStyle.hgrad(self, PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.6, 0), Vector2(size.x * 0.6, size.y), Vector2(0, size.y)]), Color(0.01, 0.01, 0.06, 0.5), Color(0.01, 0.01, 0.06, 0.0))
	var a := CompUI.ease_in(t, 0.0, 0.25)
	# Gran pincelada oscura detrás de la lista
	KitUI.brush(self, Rect2(o + Vector2(92, 18) * f, Vector2(345, 92) * f), Color(0.02, 0.02, 0.06, 0.94 * a))
	KitUI.brush(self, Rect2(o + Vector2(100, 100) * f, Vector2(330, 165) * f), Color(0.02, 0.02, 0.06, 0.9 * a))
	KitUI.crown(self, o + Vector2(165, 50) * f, 58.0 * f)
	KitUI.txt(self, o + Vector2(212, 66) * f, "EN PAUSA", int(27 * f), KitUI.WHITE, 6)
	_progress(o + Vector2(545, 60) * f, Vector2(210, 140) * f, f, a)
	_hints(o + Vector2(600, 266) * f, f)
	var info := "Versión %s · calidad %s" % [GameUI.VERSION, ["Baja", "Media", "Alta"][clampi(Settings.graphics_preset, 0, 2)]]
	var lr := str(SaveData.records.get("last_reload", ""))
	if lr != "":
		info += "  ·  Última recarga: " + lr.trim_prefix("La página se recargó sola: ")
	ArenaStyle.text(self, Vector2(30, size.y - 18), info, "body", 13, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, size.x - 60, false)

## TU PROGRESO: estrellas del modo historia, tiempo de la partida y logros conseguidos
func _progress(p: Vector2, sz: Vector2, f: float, a: float) -> void:
	var poly := ArenaStyle.skew(Rect2(p, sz), 6.0 * f)
	draw_colored_polygon(poly, Color(0.02, 0.03, 0.1, 0.82 * a))
	var pl := poly.duplicate()
	pl.append(poly[0])
	draw_polyline(pl, Color(KitUI.CYAN, 0.55 * a), maxf(1.5, 1.2 * f), true)
	KitUI.txt(self, p + Vector2(20, 28) * f, "TU PROGRESO", int(16 * f), Color(KitUI.YEL, a), 0)
	draw_line(p + Vector2(18, 36) * f, p + Vector2(sz.x / f - 16, 36) * f, Color(1, 1, 1, 0.25 * a), 1.0)
	var st := [0, 0]
	if ui != null and ui.main_menu != null and ui.main_menu.has_method("stars"):
		st = ui.main_menu.stars()
	var tt: float = ui.play_time if ui != null else 0.0
	var vals := ["%d/%d" % [st[0], st[1]], "%02d:%05.2f" % [int(tt / 60.0) % 100, fmod(tt, 60.0)], "%d/%d" % [Achievements.count_done(), Achievements.LIST.size()]]
	for i in 3:
		var c := p + Vector2(34, 62 + 35 * i) * f
		match i:
			0: KitUI.star(self, c, 13.0 * f)
			1: _watch(c, 11.0 * f)
			2: KitUI.icon(self, "trophy", c, 24.0 * f, KitUI.YEL)
		KitUI.txt(self, c + Vector2(26, 8) * f, vals[i], int(20 * f), Color(1, 1, 1, a), 0)

func _watch(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 32, Color.WHITE, maxf(2.0, r * 0.22), true)
	draw_rect(Rect2(c + Vector2(-r * 0.3, -r * 1.5), Vector2(r * 0.6, r * 0.32)), Color.WHITE)
	draw_line(c, c + Vector2(r * 0.45, -r * 0.4), Color.WHITE, maxf(2.0, r * 0.18))
	draw_line(c, c + Vector2(0, -r * 0.6), Color.WHITE, maxf(2.0, r * 0.18))

## Pistas de mando «◉ VOLVER  ✕ SELECCIONAR»
func _hints(p: Vector2, f: float) -> void:
	var fs := int(13 * f)
	var r := Rect2(p, Vector2(212, 30) * f)
	KitUI.brush(self, r, Color(0.01, 0.01, 0.04, 0.85))
	var x := r.position.x + 16.0 * f
	var cy := r.position.y + 15.0 * f
	draw_arc(Vector2(x + 7.0 * f, cy), 7.0 * f, 0, TAU, 24, Color.WHITE, 1.8 * f, true)
	draw_circle(Vector2(x + 7.0 * f, cy), 2.8 * f, Color.WHITE)
	KitUI.txt(self, Vector2(x + 19.0 * f, cy + 5.5 * f), "VOLVER", fs, Color.WHITE)
	var x2 := x + 26.0 * f + KitUI.tw("VOLVER", fs) + 12.0 * f
	draw_line(Vector2(x2, cy - 6 * f), Vector2(x2 + 12 * f, cy + 6 * f), Color.WHITE, 2.2 * f)
	draw_line(Vector2(x2 + 12 * f, cy - 6 * f), Vector2(x2, cy + 6 * f), Color.WHITE, 2.2 * f)
	KitUI.txt(self, Vector2(x2 + 18.0 * f, cy + 5.5 * f), "SELECCIONAR", fs, Color.WHITE)
