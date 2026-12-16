class_name KitShop
extends Control
## TIENDA con el estilo de la hoja: pestañas PERSONAJES · SKINS · EFECTOS · MONEDAS, el atleta a la
## izquierda (vista en directo con la equipación elegida), rejilla de equipaciones y ficha con precio
## y COMPRAR. Se paga con las monedas ganadas jugando (sin dinero real por ahora).

var ui: GameUI
var t := 0.0
var tab := 1
var sel := "urbana"
var panel := Rect2()
var tab_rects: Array = []
var tiles: Array = []              # [Rect2, id]
var buy_btn: KitUI.Btn
var close_btn: KitUI.Btn
var preview: SubViewport
var preview_cam: Camera3D
var preview_rect := Rect2()
var _preview_skin := ""

const TABS := ["PERSONAJES", "SKINS", "EFECTOS", "MONEDAS"]

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	buy_btn = KitUI.Btn.new("COMPRAR", "", true)
	buy_btn.pressed.connect(_buy)
	add_child(buy_btn)
	close_btn = KitUI.Btn.new("", "chev_l", false)
	close_btn.pressed.connect(close)
	add_child(close_btn)
	visible = false

func open() -> void:
	visible = true
	t = 0.0
	sel = Shop.equipped()
	_make_preview()
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func close() -> void:
	visible = false
	_preview_skin = ""
	if ui.game:
		ui.game.apply_outfit()           # vuelve a la equipación puesta (la vista previa la cambia)
	if preview:
		preview.queue_free()
		preview = null

## Vista del atleta: una cámara aparte que mira al jugador en el mismo mundo
func _make_preview() -> void:
	if preview or ui.game == null or ui.game.player == null:
		return
	preview = SubViewport.new()
	preview.size = Vector2i(360, 540)
	preview.transparent_bg = false
	preview.world_3d = get_viewport().world_3d
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_cam = Camera3D.new()
	preview_cam.fov = 32
	preview.add_child(preview_cam)
	add_child(preview)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 40, 1100.0)
	var ph := minf(size.y - 30, 600.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	tab_rects.clear()
	var tw := 150.0
	for i in 4:
		tab_rects.append(Rect2(panel.position.x + 40 + i * (tw + 10), panel.position.y + 92, tw, 40))
	preview_rect = Rect2(panel.position.x + 36, panel.position.y + 150, pw * 0.24, ph - 190)
	var gx := preview_rect.end.x + 24
	var gw := pw * 0.44
	var cols := 4
	var tsz := minf((gw - (cols - 1) * 12) / cols, (ph - 200) / 2.0 - 8)
	tiles.clear()
	for i in Shop.SKINS.size():
		var r := Rect2(gx + (i % cols) * (tsz + 12), panel.position.y + 158 + (i / cols) * (tsz * 1.12 + 14), tsz, tsz * 1.12)
		tiles.append([r, String(Shop.SKINS[i].id)])
	if buy_btn:
		buy_btn.size = Vector2(pw * 0.22, 54)
		buy_btn.position = Vector2(panel.end.x - pw * 0.22 - 40, panel.end.y - 90)
		close_btn.size = Vector2(54, 46)
		close_btn.position = Vector2(panel.end.x - 84, panel.position.y + 24)

func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	if preview_cam and ui.game and ui.game.player:
		var pl: Node3D = ui.game.player
		var fwd := -pl.global_transform.basis.z
		fwd.y = 0
		fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
		var c := pl.global_position + Vector3.UP * 0.95
		preview_cam.global_position = c + fwd.rotated(Vector3.UP, 0.35) * 4.2 + Vector3.UP * 0.25
		preview_cam.look_at(c, Vector3.UP)
	if tab == 1 and sel != _preview_skin and ui.game and ui.game.rig and ui.game.rig.human:
		_preview_skin = sel
		ui.game.rig.human.apply_outfit(Shop.skin(sel))
	_update_buy()
	queue_redraw()

func _update_buy() -> void:
	var on_skins := tab == 1
	buy_btn.visible = on_skins
	if not on_skins:
		return
	if Shop.equipped() == sel:
		buy_btn.text = "EQUIPADA"
		buy_btn.enabled = false
	elif Shop.owned(sel):
		buy_btn.text = "EQUIPAR"
		buy_btn.enabled = true
	else:
		buy_btn.text = "COMPRAR"
		buy_btn.enabled = true

func _buy() -> void:
	if Shop.owned(sel):
		Shop.equip(sel)
		ui.popup("Equipación puesta: " + String(Shop.skin(sel).name), KitUI.YEL)
		return
	var err := Shop.buy(sel)
	if err != "":
		ui.popup(err, Color(1, 0.55, 0.4))
		return
	Shop.equip(sel)
	ui.popup("¡Comprada! " + String(Shop.skin(sel).name), KitUI.YEL)

func _gui_input(e: InputEvent) -> void:
	var press: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed)
	if not press:
		return
	for i in tab_rects.size():
		if (tab_rects[i] as Rect2).has_point(e.position):
			tab = i
			if tab != 1 and ui.game:
				ui.game.apply_outfit()
				_preview_skin = ""
	if tab == 1:
		for tl in tiles:
			if (tl[0] as Rect2).has_point(e.position):
				sel = String(tl[1])
	accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.6))
	var r := panel
	KitUI.slab(self, r, Color(0.05, 0.05, 0.07, 0.97), 22.0, 5)
	KitUI.icon(self, "cart", r.position + Vector2(64, 54), 44, KitUI.CYAN)
	KitUI.txt(self, r.position + Vector2(100, 72), "TIENDA", 48, KitUI.CYAN, 7)
	KitUI.coin_chip(self, Vector2(r.end.x - 110, r.position.y + 28), SaveData.coins)
	for i in tab_rects.size():
		var tr: Rect2 = tab_rects[i]
		var on := i == tab
		KitUI.brush(self, tr.grow_individual(4, 2, 8, 2), KitUI.YEL if on else Color(0.14, 0.14, 0.17))
		KitUI.txt(self, Vector2(tr.position.x, tr.position.y + 28), TABS[i], 20, KitUI.INK if on else KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	# atleta en directo
	var pr := preview_rect
	ArenaStyle.vgrad(self, PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y)]), Color(0.1, 0.1, 0.16), Color(0.03, 0.03, 0.05))
	if preview:
		var tex := preview.get_texture()
		var ts := Vector2(preview.size)
		var sc := maxf(pr.size.x / ts.x, pr.size.y / ts.y)
		var src := Rect2((ts - pr.size / sc) * 0.5, pr.size / sc)
		draw_texture_rect_region(tex, pr, src)
	ArenaStyle.outline(self, PackedVector2Array([pr.position, Vector2(pr.end.x, pr.position.y), pr.end, Vector2(pr.position.x, pr.end.y), pr.position]), Color(KitUI.CYAN, 0.5), 2.0)
	match tab:
		0:
			_note("ATLETA FREERUNN", "Por ahora hay un atleta. Cambia su ropa en SKINS.")
		1:
			_draw_skins()
		2:
			_note("EFECTOS", "Próximamente: estelas y destellos para tus mortales.")
		3:
			_note("MONEDAS", "Ganas monedas jugando: combos, circuitos y logros.\nPacks de monedas: próximamente.")

func _note(title: String, body: String) -> void:
	var x := preview_rect.end.x + 30
	KitUI.txt(self, Vector2(x, preview_rect.position.y + 40), title, 34, KitUI.WHITE, 6)
	var y := preview_rect.position.y + 86
	for ln in body.split("\n"):
		ArenaStyle.text(self, Vector2(x, y), ln, "body", 18, Color(1, 1, 1, 0.8))
		y += 28

func _draw_skins() -> void:
	for tl in tiles:
		var tr: Rect2 = tl[0]
		var sk := Shop.skin(String(tl[1]))
		var on := String(tl[1]) == sel
		draw_rect(tr, Color(0.1, 0.1, 0.13))
		ArenaStyle.vgrad(self, PackedVector2Array([tr.position, Vector2(tr.end.x, tr.position.y), tr.end, Vector2(tr.position.x, tr.end.y)]), Color(0.16, 0.16, 0.22), Color(0.06, 0.06, 0.08))
		_hoodie(tr.get_center() + Vector2(0, -tr.size.y * 0.04), tr.size.x * 0.36, sk)
		if Shop.equipped() == String(sk.id):
			KitUI.txt(self, Vector2(tr.position.x, tr.end.y - 8), "PUESTA", 14, KitUI.GREEN, 3, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		elif Shop.owned(String(sk.id)):
			KitUI.txt(self, Vector2(tr.position.x, tr.end.y - 8), "TUYA", 14, KitUI.WHITE, 3, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
		else:
			KitUI.coin(self, Vector2(tr.position.x + 16, tr.end.y - 14), 8)
			KitUI.txt(self, Vector2(tr.position.x + 28, tr.end.y - 7), KitUI.fmt_int(int(sk.price)), 16, KitUI.WHITE, 3)
		var bc := KitUI.YEL if on else Color(1, 1, 1, 0.18)
		ArenaStyle.outline(self, PackedVector2Array([tr.position, Vector2(tr.end.x, tr.position.y), tr.end, Vector2(tr.position.x, tr.end.y), tr.position]), bc, 3.0 if on else 1.5)
	# ficha de la equipación elegida
	var sk := Shop.skin(sel)
	var x := panel.end.x - panel.size.x * 0.22 - 40
	var w := panel.size.x * 0.22
	var y := panel.position.y + 170
	var nr := Rect2(x - 6, y - 34, w + 12, 46)
	KitUI.brush(self, nr, Color(0.14, 0.14, 0.17))
	KitUI.txt(self, Vector2(x + 8, y), String(sk.name), 26, KitUI.WHITE, 0)
	var lines := _wrap(String(sk.desc), 18, w)
	y += 40
	for ln in lines:
		ArenaStyle.text(self, Vector2(x + 4, y), ln, "body", 16, Color(1, 1, 1, 0.78))
		y += 24
	if not Shop.owned(sel):
		var pr := Rect2(x, buy_btn.position.y - 70, w, 50)
		KitUI.brush(self, pr, Color(0.14, 0.14, 0.17))
		KitUI.coin(self, pr.position + Vector2(36, 25), 16)
		KitUI.txt(self, pr.position + Vector2(62, 36), KitUI.fmt_int(int(sk.price)), 32, KitUI.WHITE)

func _wrap(s: String, fs: int, w: float) -> Array:
	var out := []
	var cur := ""
	for word in s.split(" "):
		var nxt := (cur + " " + word).strip_edges()
		if ArenaStyle.text_w(nxt, "body", fs) > w and cur != "":
			out.append(cur)
			cur = word
		else:
			cur = nxt
	if cur != "":
		out.append(cur)
	return out

## Sudadera con capucha dibujada con el color de la equipación
func _hoodie(c: Vector2, s: float, sk: Dictionary) -> void:
	var top: Color = (sk.top as Color) * Color(0.55, 0.55, 0.6)
	var bot: Color = (sk.bottom as Color) * Color(0.4, 0.4, 0.45)
	top.a = 1.0
	bot.a = 1.0
	var body := PackedVector2Array([c + Vector2(-s * 0.55, -s * 0.55), c + Vector2(s * 0.55, -s * 0.55), c + Vector2(s * 0.95, s * 0.35),
		c + Vector2(s * 0.7, s * 0.45), c + Vector2(s * 0.55, s * 0.05), c + Vector2(s * 0.55, s * 0.75), c + Vector2(-s * 0.55, s * 0.75),
		c + Vector2(-s * 0.55, s * 0.05), c + Vector2(-s * 0.7, s * 0.45), c + Vector2(-s * 0.95, s * 0.35)])
	draw_colored_polygon(body, top)
	draw_rect(Rect2(c + Vector2(-s * 0.55, s * 0.75), Vector2(s * 1.1, s * 0.35)), bot)
	draw_circle(c + Vector2(0, -s * 0.78), s * 0.32, top.darkened(0.15))
	draw_circle(c + Vector2(0, -s * 0.72), s * 0.2, Color(0.08, 0.08, 0.1))
	KitUI.crown(self, c + Vector2(0, -s * 0.12), s * 0.42, Color(1, 1, 1, 0.85))
