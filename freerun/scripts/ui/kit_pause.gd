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
var art: Texture2D = load("res://assets/ui/thumbs/pause_art.jpg") if ResourceLoader.exists("res://assets/ui/thumbs/pause_art.jpg") else null

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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

func _layout() -> void:
	if rows.is_empty():
		return
	var pw := minf(size.x - 60, 980.0)
	var ph := minf(size.y - 50, 560.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	var bh := clampf(ph * 0.095, 42.0, 54.0)
	var y := panel.position.y + 112
	for i in rows.size():
		var b: KitUI.Btn = rows[i]
		b.size = Vector2(pw * 0.44, bh * (1.12 if i == 0 else 1.0))
		b.position = Vector2(panel.position.x + 40, y)
		y += b.size.y + 10
	# herramientas extra: fila de botones pequeños al pie del panel
	var n := extras.size()
	var ew := (pw - 80 - (n - 1) * 6) / n
	for i in n:
		var b: KitUI.Btn = extras[i]
		b.size = Vector2(ew, 34)
		b.font_size = 13
		b.position = Vector2(panel.position.x + 40 + i * (ew + 6), panel.end.y - 74)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.55))
	var a := CompUI.ease_in(t, 0.0, 0.25)
	var r := Rect2(panel.position + Vector2(0, 20 * (1.0 - a)), panel.size)
	KitUI.slab(self, r, Color(0.06, 0.06, 0.08, 0.96), 26.0, 7)
	# salpicadura gris y atleta en blanco y negro a la derecha (como la hoja)
	var ar := Rect2(r.position.x + r.size.x * 0.52, r.position.y + 14, r.size.x * 0.46, r.size.y - 100)
	KitUI.brush(self, ar.grow(20), Color(0.85, 0.86, 0.9, 0.16))
	if art:
		var ts := art.get_size()
		var sc := minf(ar.size.x / ts.x, ar.size.y / ts.y)
		var dsz := ts * sc
		draw_texture_rect(art, Rect2(ar.position + (ar.size - dsz) * 0.5, dsz), false, Color(1, 1, 1, a))
	KitUI.crown(self, r.position + Vector2(62, 62), 46)
	KitUI.txt(self, r.position + Vector2(98, 80), "EN PAUSA", 48, KitUI.WHITE, 7)
	var info := "Versión %s · calidad %s" % [GameUI.VERSION, ["Baja", "Media", "Alta"][clampi(Settings.graphics_preset, 0, 2)]]
	var lr := str(SaveData.records.get("last_reload", ""))
	if lr != "":
		info += "  ·  Última recarga: " + lr.trim_prefix("La página se recargó sola: ")
	ArenaStyle.text(self, Vector2(r.position.x + 40, r.end.y - 18), info, "body", 13, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80, false)
