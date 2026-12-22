class_name PerfPanel
extends Control
## Informe del medidor de rendimiento: los números de la prueba, COPIAR (al portapapeles, para
## enviarlo) y CERRAR. Mientras se mide, una etiqueta arriba indica los segundos que quedan.

const SAVE_PATH := "user://perf_reports.json"
const KEEP := 12

var ui: GameUI
var t := 0.0
var text := ""
var report := {}
var panel := Rect2()
var b_copy: KitUI.Btn
var b_close: KitUI.Btn
var tag: Label

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	b_copy = KitUI.Btn.new("COPIAR", "", true)
	b_copy.pressed.connect(func():
		DisplayServer.clipboard_set(text)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("try{navigator.clipboard.writeText(" + JSON.stringify(text) + ")}catch(e){}", true)
		ui.popup("Informe copiado", KitUI.GREEN))
	add_child(b_copy)
	b_close = KitUI.Btn.new("CERRAR", "", false)
	b_close.pressed.connect(close)
	add_child(b_close)
	visible = false
	tag = Label.new()
	tag.add_theme_font_override("font", KitUI.fi(800))
	tag.add_theme_font_size_override("font_size", 20)
	tag.add_theme_color_override("font_color", KitUI.YEL)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tag.add_theme_constant_override("outline_size", 6)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tag.position.y = 64
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false

## Etiqueta durante la medición (la añade GameUI al HUD).
func set_measuring(on: bool, secs_left := 0.0) -> void:
	tag.visible = on
	if on:
		tag.text = "MIDIENDO RENDIMIENTO · %d s · juega con normalidad" % int(ceil(secs_left))

func show_report(r: Dictionary) -> void:
	report = r
	text = PerfMeter.report_text(r)
	_save(r)
	print(text)
	t = 0.0
	visible = true
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func close() -> void:
	visible = false
	if ui and ui.game and not ui.game.in_menu:
		ui.game.set_paused(false)
		ui.show_pause(false)

## Últimos informes guardados (el más reciente primero).
static func history() -> Array:
	if not FileAccess.file_exists(SAVE_PATH):
		return []
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Array else []

func _save(r: Dictionary) -> void:
	var h := history()
	h.push_front(r)
	while h.size() > KEEP:
		h.pop_back()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(h))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 40, 900.0)
	var ph := minf(size.y - 40, 560.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	if b_copy == null:
		return
	b_copy.size = Vector2(220, 54)
	b_copy.position = Vector2(panel.position.x + 40, panel.end.y - 76)
	b_close.size = Vector2(220, 54)
	b_close.position = Vector2(panel.end.x - 260, panel.end.y - 76)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.6))
	var a := CompUI.ease_in(t, 0.0, 0.25)
	var r := Rect2(panel.position + Vector2(0, 20 * (1.0 - a)), panel.size)
	KitUI.slab(self, r, Color(0.05, 0.04, 0.09, 0.97), 22.0, 5)
	KitUI.txt(self, r.position + Vector2(36, 58), "RENDIMIENTO", 40, Color(KitUI.YEL, a), 7)
	var v := String(report.get("verdict", ""))
	var good := v.begins_with("60")
	KitUI.txt(self, r.position + Vector2(36, 104), v.to_upper(), 30, Color(KitUI.GREEN if good else KitUI.MAG.lightened(0.25), a), 5)
	# Cifras grandes
	var big := [["FPS MEDIOS", "%.0f" % float(report.get("fps_avg", 0))],
		["1 % PEOR", "%.0f" % float(report.get("fps_low1", 0))],
		["TIRONES", str(int(report.get("hitches", 0)))],
		["A 60 FPS", "%.0f %%" % float(report.get("pct_60", 0))]]
	var cw := (r.size.x - 72) / 4.0
	for i in big.size():
		var x := r.position.x + 36 + i * cw
		KitUI.txt(self, Vector2(x, r.position.y + 170), big[i][1], 46, Color(KitUI.WHITE, a), 6)
		KitUI.txt(self, Vector2(x, r.position.y + 196), big[i][0], 16, Color(KitUI.GREY, a), 3)
	# Detalle (líneas del informe a partir de la 7.ª: las de cabecera van arriba en pequeño)
	var lines := text.split("\n")
	var y := r.position.y + 236
	var fs := 14 if r.size.y < 520 else 16
	for i in lines.size():
		if i == 0 or lines[i] == "" or lines[i].begins_with("RESULTADO"):
			continue
		if y > r.end.y - 92:
			break
		KitUI.txt(self, Vector2(r.position.x + 36, y), lines[i], fs, Color(KitUI.WHITE if not lines[i].begins_with("AVISO") else KitUI.YEL, 0.92 * a), 3)
		y += fs + 6
