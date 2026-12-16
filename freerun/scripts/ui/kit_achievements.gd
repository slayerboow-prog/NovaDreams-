class_name KitAchievements
extends Control
## LOGROS con el estilo de la hoja: progreso total, lista con barra y contador por logro, marca
## verde al completarlo, trofeo a la derecha y RECLAMAR RECOMPENSA (cobra las monedas).

var ui: GameUI
var t := 0.0
var panel := Rect2()
var list_rect := Rect2()
var scroll := 0.0
var max_scroll := 0.0
var row_h := 66.0
var claim_btn: KitUI.Btn
var close_btn: KitUI.Btn
var trophy: Texture2D
var _press_y := 0.0
var _press_scroll := 0.0
var _dragging := false

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/thumbs/trophy.jpg"):
		trophy = load("res://assets/ui/thumbs/trophy.jpg")
	claim_btn = KitUI.Btn.new("RECLAMAR RECOMPENSA", "", true)
	claim_btn.pressed.connect(func():
		var n := Achievements.claim_all()
		ui.popup("+%s monedas" % KitUI.fmt_int(n) if n > 0 else "No hay recompensas pendientes", KitUI.YEL))
	add_child(claim_btn)
	close_btn = KitUI.Btn.new("", "chev_l", false)
	close_btn.pressed.connect(func(): visible = false)
	add_child(close_btn)
	visible = false

func open() -> void:
	visible = true
	t = 0.0
	scroll = 0.0
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 40, 1000.0)
	var ph := minf(size.y - 30, 600.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	list_rect = Rect2(panel.position.x + 36, panel.position.y + 150, pw * 0.6, ph - 180)
	max_scroll = maxf(0.0, Achievements.LIST.size() * row_h - list_rect.size.y)
	if claim_btn:
		claim_btn.size = Vector2(pw * 0.3, 56)
		claim_btn.position = Vector2(panel.end.x - pw * 0.3 - 34, panel.end.y - 90)
		close_btn.size = Vector2(54, 46)
		close_btn.position = Vector2(panel.end.x - 84, panel.position.y + 24)

func _process(dt: float) -> void:
	if visible:
		t += dt
		var pending := false
		for a in Achievements.LIST:
			if Achievements.done(a) and not Achievements.claimed(a):
				pending = true
		claim_btn.enabled = pending
		claim_btn.primary = pending
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		scroll = clampf(scroll + (-row_h if e.button_index == MOUSE_BUTTON_WHEEL_UP else row_h), 0.0, max_scroll)
	elif (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
		_dragging = e.pressed and list_rect.has_point(e.position)
		_press_y = e.position.y
		_press_scroll = scroll
	elif (e is InputEventMouseMotion or e is InputEventScreenDrag) and _dragging:
		scroll = clampf(_press_scroll - (e.position.y - _press_y), 0.0, max_scroll)
	accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.6))
	var r := panel
	KitUI.slab(self, r, Color(0.05, 0.05, 0.07, 0.97), 22.0, 3)
	KitUI.icon(self, "trophy", r.position + Vector2(62, 54), 44, KitUI.YEL)
	KitUI.txt(self, r.position + Vector2(98, 72), "LOGROS", 48, KitUI.WHITE, 7)
	var n := Achievements.count_done()
	var tot := Achievements.LIST.size()
	KitUI.icon(self, "trophy", r.position + Vector2(52, 116), 26, KitUI.YEL)
	KitUI.txt(self, r.position + Vector2(76, 126), "%d / %d" % [n, tot], 26, KitUI.WHITE)
	var bar := Rect2(r.position.x + 170, r.position.y + 106, list_rect.size.x - 150, 16)
	draw_rect(bar, Color(0.2, 0.2, 0.24))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * n / maxf(tot, 1), bar.size.y)), KitUI.YEL)
	for i in tot:
		var y := list_rect.position.y + i * row_h - scroll
		if y + row_h < list_rect.position.y or y > list_rect.end.y - 4:
			continue
		_row(Achievements.LIST[i], y)
	# trofeo
	var tr := Rect2(r.position.x + r.size.x * 0.66, r.position.y + 100, r.size.x * 0.3, r.size.y - 210)
	KitUI.brush(self, tr.grow(24), Color(1, 0.75, 0.2, 0.12 + 0.05 * sin(t * 2.0)), true)
	if trophy:
		var ts := trophy.get_size()
		var sc := minf(tr.size.x / ts.x, tr.size.y / ts.y)
		var d := ts * sc
		draw_texture_rect(trophy, Rect2(tr.position + (tr.size - d) * 0.5, d), false)
	else:
		ArenaStyle.trophy(self, tr.get_center(), tr.size.x * 0.6)

func _row(a: Dictionary, y: float) -> void:
	var x := list_rect.position.x
	var w := list_rect.size.x
	var rr := Rect2(x, y + 3, w, row_h - 6)
	draw_rect(rr, Color(1, 1, 1, 0.05))
	var ib := Rect2(x + 6, y + 9, row_h - 18, row_h - 18)
	draw_rect(ib, Color(0.12, 0.12, 0.16))
	ArenaStyle.icon(self, String(a.icon), ib.get_center(), ib.size.x * 0.6, KitUI.YEL)
	var v := Achievements.value(a)
	var g := int(a.goal)
	var done := v >= g
	KitUI.txt(self, Vector2(ib.end.x + 12, y + 28), String(a.name), 22, KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	ArenaStyle.text(self, Vector2(ib.end.x + 12, y + 50), String(a.desc), "body", 14, Color(1, 1, 1, 0.65))
	var right := rr.end.x - 12
	if done:
		var ok := Rect2(right - 30, y + row_h * 0.5 - 14, 28, 28)
		draw_rect(ok, KitUI.GREEN if not Achievements.claimed(a) else Color(0.25, 0.6, 0.4))
		draw_polyline(PackedVector2Array([ok.position + Vector2(6, 14), ok.position + Vector2(12, 20), ok.position + Vector2(22, 8)]), KitUI.INK, 3.5, true)
		var s := "%s / %s" % [KitUI.fmt_int(g), KitUI.fmt_int(g)]
		KitUI.txt(self, Vector2(right - 44 - KitUI.tw(s, 22), y + row_h * 0.5 + 8), s, 22, KitUI.GREEN)
	else:
		var s := "%s / %s" % [KitUI.fmt_int(v), KitUI.fmt_int(g)]
		KitUI.txt(self, Vector2(right - KitUI.tw(s, 18), y + 26), s, 18, KitUI.WHITE)
		var b := Rect2(right - 150, y + 38, 150, 8)
		draw_rect(b, Color(0.22, 0.22, 0.26))
		draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(float(v) / g, 0.0, 1.0), b.size.y)), KitUI.YEL)
	KitUI.coin(self, Vector2(right - (200 if not done else 230), y + row_h * 0.5), 9)
	KitUI.txt(self, Vector2(right - (188 if not done else 218), y + row_h * 0.5 + 7), str(int(a.reward)), 16, KitUI.YEL)
