class_name KitShop
extends Control
## TIENDA con el estilo de la hoja: pestañas PERSONAJES · SKINS · EFECTOS · MONEDAS, el atleta a la
## izquierda (vista en directo con la equipación elegida), rejilla de equipaciones y ficha con precio
## y COMPRAR. Se paga con las monedas ganadas jugando (sin dinero real por ahora).

var ui: GameUI
var t := 0.0
var tab := 0
var thumbs := []
var bg: Texture2D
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

const TABS := ["PERSONAJES", "SKINS", "EFECTOS", "MONEDAS", "PASE"]
var pass_page := 0
var pass_cells: Array = []        # [Rect2, tier, premium]
var pass_prev := Rect2()
var pass_next := Rect2()

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	buy_btn = KitUI.Btn.new("COMPRAR", "", true)
	buy_btn.pressed.connect(_buy)
	add_child(buy_btn)
	for i in 8:
		var pth := "res://assets/ui/thumbs/skin%d.jpg" % i
		thumbs.append(load(pth) if ResourceLoader.exists(pth) else null)
	close_btn = KitUI.Btn.new("VOLVER", "chev_l", false)
	close_btn.pressed.connect(close)
	add_child(close_btn)
	visible = false

func open() -> void:
	bg = load("res://assets/ui/modes/origins.jpg") if ResourceLoader.exists("res://assets/ui/modes/origins.jpg") else null
	visible = true
	t = 0.0
	sel = Shop.equipped()
	pass_page = clampi((BattlePass.tier() - 1) / 6, 0, BattlePass.TIERS / 6 - 1) if BattlePass.tier() > 0 else 0
	_make_preview()
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func close() -> void:
	visible = false
	bg = null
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
	preview.size = Vector2i(420, 640)
	preview.transparent_bg = true
	preview.world_3d = get_viewport().world_3d
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_cam = Camera3D.new()
	preview_cam.fov = 32
	# Solo el atleta (capa 20) sobre fondo transparente: se ve la salpicadura azul detrás
	for vi in ui.game.player.find_children("*", "VisualInstance3D", true, false):
		(vi as VisualInstance3D).layers |= 1 << 19
	if ui.game.rig:
		for vi in ui.game.rig.find_children("*", "VisualInstance3D", true, false):
			(vi as VisualInstance3D).layers |= 1 << 19
	preview_cam.cull_mask = 1 << 19
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	preview_cam.environment = env
	preview.add_child(preview_cam)
	add_child(preview)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

## Lienzo de la hoja (834×311) centrado en la pantalla
func _f() -> float:
	return minf(size.y / 311.0, size.x / 834.0)

func _o() -> Vector2:
	var f := _f()
	return Vector2((size.x - 834.0 * f) * 0.5, (size.y - 311.0 * f) * 0.5)

func _layout() -> void:
	var f := _f()
	var o := _o()
	panel = Rect2(o, Vector2(834, 311) * f)
	tab_rects.clear()
	for r in [Rect2(45, 44, 140, 36), Rect2(195, 42, 78, 34), Rect2(285, 38, 92, 34), Rect2(388, 34, 96, 34), Rect2(494, 30, 70, 34)]:
		tab_rects.append(Rect2(o + r.position * f, r.size * f))
	preview_rect = Rect2(o + Vector2(10, 80) * f, Vector2(210, 231) * f)
	tiles.clear()
	var rows := [90.0, 190.0]
	var lst := _skin_list()
	var nc := maxi(4, ceili(lst.size() / 2.0))     # dos filas; con más de ocho, más columnas y algo más estrechas
	var paso := 322.0 / nc
	for i in lst.size():
		var r := Rect2(o + Vector2(228.0 + paso * (i % nc), rows[i / nc]) * f, Vector2(paso - 9.0, 90) * f)
		tiles.append([r, String(lst[i].id)])
	pass_cells.clear()
	for c in 6:
		var tn := pass_page * 6 + c + 1
		var x := 300.0 + c * 86.0
		pass_cells.append([Rect2(o + Vector2(x, 132) * f, Vector2(80, 66) * f), tn, false])
		pass_cells.append([Rect2(o + Vector2(x, 206) * f, Vector2(80, 66) * f), tn, true])
	pass_prev = Rect2(o + Vector2(228, 276) * f, Vector2(60, 30) * f)
	pass_next = Rect2(o + Vector2(760, 276) * f, Vector2(60, 30) * f)
	if buy_btn:
		buy_btn.size = Vector2(190, 46) * f
		buy_btn.font_size = int(26 * f)
		buy_btn.position = o + Vector2(585, 222) * f
		close_btn.size = Vector2(170, 46)
		close_btn.position = Vector2(30, size.y - 80)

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
		preview_cam.global_position = c + fwd.rotated(Vector3.UP, 0.35) * 3.4 + Vector3.UP * 0.15
		preview_cam.look_at(c, Vector3.UP)
	if tab <= 1 and sel != _preview_skin and ui.game and ui.game.rig and ui.game.rig.human:
		_preview_skin = sel
		ui.game.rig.human.apply_outfit(Shop.skin(sel))
		if ui.game.suciedad: ui.game.suciedad.viste(sel)
	_update_buy()
	queue_redraw()

func _update_buy() -> void:
	var on_skins := tab <= 1
	buy_btn.visible = on_skins
	if not on_skins:
		return
	if tab == 1 and not Shop.owned(sel):
		buy_btn.text = "BLOQUEADA"
		buy_btn.enabled = false
	elif Shop.equipped() == sel and Shop.rota(sel):
		buy_btn.text = "COMPRAR NUEVA"
		buy_btn.enabled = true
	elif Shop.equipped() == sel:
		buy_btn.text = "EQUIPADA"
		buy_btn.enabled = false
	elif Shop.owned(sel):
		buy_btn.text = "EQUIPAR"
		buy_btn.enabled = true
	else:
		buy_btn.text = "COMPRAR"
		buy_btn.enabled = true

func _buy() -> void:
	if Shop.equipped() == sel and Shop.rota(sel):
		var mal := Shop.renueva(sel)
		_preview_skin = ""
		ui.popup("Ropa nueva puesta" if mal == "" else mal, KitUI.YEL if mal == "" else Color(1, 0.55, 0.4))
		return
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
		if (tab_rects[i] as Rect2).has_point(e.position) and tab != i:
			tab = i
			_preview_skin = ""
			if tab > 1 and ui.game:
				ui.game.apply_outfit()
			if tab <= 1:
				sel = Shop.equipped() if (tab == 0) == not bool(Shop.skin(Shop.equipped()).get("pass", false)) else String(_skin_list()[0].id)
			_layout()
			accept_event()
			return
	if tab == 4:
		_pass_input(e.position)
	if tab <= 1:
		for tl in tiles:
			if (tl[0] as Rect2).has_point(e.position):
				sel = String(tl[1])
	accept_event()

func _draw() -> void:
	var f := _f()
	var o := _o()
	KitUI.art_bg(self, size, bg, 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.12, 0.3))
	# Salpicadura azul detrás del atleta
	KitUI.brush(self, Rect2(o + Vector2(-20, 110) * f, Vector2(250, 190) * f), Color(0.1, 0.45, 1.0, 0.85), true)
	KitUI.brush(self, Rect2(o + Vector2(0, 150) * f, Vector2(210, 120) * f), Color(0.05, 0.25, 0.85, 0.9))
	KitUI.brush(self, Rect2(o + Vector2(30, 120) * f, Vector2(160, 60) * f), Color(0.3, 0.8, 1.0, 0.35), true)
	# atleta en directo (fondo transparente sobre la salpicadura), por debajo de las pestañas
	var pr := preview_rect
	if preview:
		var tex := preview.get_texture()
		var ts := Vector2(preview.size)
		var sc := pr.size.y * 1.12 / ts.y
		var dsz := ts * sc
		draw_texture_rect(tex, Rect2(Vector2(pr.get_center().x - dsz.x * 0.5, pr.end.y - dsz.y * 0.96), dsz), false)
	# Cabecera «» TIENDA «» y fila de pestañas
	KitUI.brush(self, Rect2(o + Vector2(30, 6) * f, Vector2(170, 40) * f), Color(0.01, 0.01, 0.04, 0.92))
	_chev(o + Vector2(45, 30) * f, f, false)
	KitUI.txt(self, o + Vector2(75, 36) * f, "TIENDA", int(25 * f), KitUI.WHITE, 5)
	_chev(o + Vector2(75, 30) * f + Vector2(KitUI.tw("TIENDA", int(25 * f)) + 10.0 * f, 0), f, true)
	KitUI.brush(self, Rect2(o + Vector2(40, 30) * f, Vector2(530, 54) * f), Color(0.01, 0.01, 0.05, 0.85))
	for i in tab_rects.size():
		var tr: Rect2 = tab_rects[i]
		var on := i == tab
		if on:
			KitUI.brush(self, tr, KitUI.YEL)
		KitUI.txt(self, Vector2(tr.position.x, tr.position.y + tr.size.y * 0.72), TABS[i], int((17 if on else 16) * f), KitUI.INK if on else KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	KitUI.coin_chip(self, Vector2(size.x - 24, 22), SaveData.coins, 46.0)
	match tab:
		0:
			_draw_skins(f, o)
		1:
			_draw_skins(f, o)
		2:
			_note("EFECTOS", "Próximamente: estelas y destellos para tus mortales.", f, o)
		3:
			_note("MONEDAS", "Ganas monedas jugando: combos, circuitos, logros y el PASE. Packs de monedas y gemas: próximamente.", f, o)
		4:
			_draw_pass(f, o)

func _chev(p: Vector2, f: float, flip: bool) -> void:
	for k in 2:
		var x := p.x + k * 8.0 * f
		var pts := PackedVector2Array([Vector2(x, p.y - 10 * f), Vector2(x + 7 * f, p.y - 2 * f), Vector2(x, p.y + 6 * f)])
		if flip:
			pts = PackedVector2Array([Vector2(x + 7 * f, p.y - 10 * f), Vector2(x, p.y - 2 * f), Vector2(x + 7 * f, p.y + 6 * f)])
		draw_polyline(pts, KitUI.YEL, 3.2 * f, true)

func _info_panel(f: float, o: Vector2) -> Rect2:
	var r := Rect2(o + Vector2(560, 72) * f, Vector2(250, 215) * f)
	var poly := ArenaStyle.skew(r, 10.0 * f)
	draw_colored_polygon(poly, Color(0.02, 0.02, 0.07, 0.88))
	var pl := poly.duplicate()
	pl.append(poly[0])
	draw_polyline(pl, Color(KitUI.MAG, 0.7), maxf(1.5, 1.2 * f), true)
	return r

func _note(title: String, body: String, f: float, o: Vector2) -> void:
	var r := _info_panel(f, o)
	KitUI.txt(self, r.position + Vector2(30, 42) * f, title, int(22 * f), KitUI.WHITE, 0)
	var y := r.position.y + 72.0 * f
	for ln in _wrap(body, int(14 * f), r.size.x - 60.0 * f):
		KitUI.txt(self, Vector2(r.position.x + 30.0 * f, y), ln, int(14 * f), Color(1, 1, 1, 0.9), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		y += 19.0 * f

func _draw_skins(f: float, o: Vector2) -> void:
	# panel oscuro de la rejilla
	var gr := Rect2(o + Vector2(215, 78) * f, Vector2(340, 214) * f)
	var gp := ArenaStyle.skew(gr, 8.0 * f)
	draw_colored_polygon(gp, Color(0.02, 0.02, 0.08, 0.7))
	var bcols := [Color("ffb020"), Color("ff8a2a"), KitUI.CYAN, Color("3a9bff"), KitUI.MAG, Color("b05cff"), KitUI.MAG, Color("8a6cff")]
	for i in tiles.size():
		var tl: Array = tiles[i]
		var tr: Rect2 = tl[0]
		var sk := Shop.skin(String(tl[1]))
		var on := String(tl[1]) == sel
		var bc: Color = KitUI.YEL if on else bcols[i % bcols.size()]
		draw_rect(tr.grow(5.0 * f), Color(bc, 0.18 if not on else 0.35))
		draw_rect(tr.grow(2.0 * f), bc)
		var th = thumbs[int(sk.thumb)] if sk.has("thumb") and int(sk.thumb) < thumbs.size() else null
		if th:
			draw_texture_rect(th, tr, false)
		else:
			draw_rect(tr, Color(0.1, 0.1, 0.13))
			_hoodie(tr.get_center(), tr.size.x * 0.36, sk)
		var tag := ""
		if Shop.equipped() == String(sk.id):
			tag = "PUESTA"
		elif Shop.owned(String(sk.id)):
			tag = "TUYA"
		if tag != "":
			var lr := Rect2(Vector2(tr.position.x, tr.end.y - 14.0 * f), Vector2(tr.size.x, 14.0 * f))
			draw_rect(lr, Color(0, 0, 0, 0.6))
			KitUI.txt(self, Vector2(tr.position.x, tr.end.y - 3.0 * f), tag, int(10 * f), KitUI.GREEN if tag == "PUESTA" else KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)
	# ficha de la equipación elegida
	var sk := Shop.skin(sel)
	var r := _info_panel(f, o)
	KitUI.txt(self, r.position + Vector2(36, 48) * f, String(sk.name), int(22 * f), KitUI.WHITE, 0)
	var y := r.position.y + 72.0 * f
	for ln in _wrap(String(sk.desc), int(15 * f), r.size.x - 70.0 * f):
		KitUI.txt(self, Vector2(r.position.x + 36.0 * f, y), ln, int(15 * f), KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		y += 19.0 * f
	var rota := Shop.rota(sel)
	if rota:
		var v := Shop.desgaste(sel)
		KitUI.txt(self, Vector2(r.position.x + 36.0 * f, o.y + 168.0 * f), "ROTA · camiseta %d %% · pantalón %d %%" % [int(v.x * 100), int(v.y * 100)], int(12 * f), Color(1, 0.55, 0.4), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	var pr := Rect2(o + Vector2(585, 178) * f, Vector2(190, 36) * f)
	KitUI.brush(self, pr, Color(0.01, 0.01, 0.04, 0.95))
	if bool(sk.get("pass", false)) and not (rota and Shop.equipped() == sel):
		var lab := "TUYA" if Shop.owned(String(sk.id)) else ("PASE PREMIUM" if bool(sk.get("premium", false)) else "PASE DE TEMPORADA")
		KitUI.txt(self, Vector2(pr.position.x, pr.get_center().y + 7.0 * f), lab, int(17 * f), KitUI.YEL, 0, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
		return
	var nueva := rota and Shop.equipped() == sel
	var price: String = KitUI.fmt_int(Shop.precio_nueva(sel)) if nueva else "MISIÓN" if sk.has("quest") else "GRATIS" if int(sk.price) == 0 else KitUI.fmt_int(int(sk.price))
	var pw := KitUI.tw(price, int(22 * f))
	var cx := pr.get_center().x - (pw + 30.0 * f) * 0.5
	if int(sk.get("price", 0)) > 0 or nueva:
		KitUI.coin(self, Vector2(cx + 10.0 * f, pr.get_center().y), 11.0 * f)
	KitUI.txt(self, Vector2(cx + 28.0 * f, pr.get_center().y + 8.0 * f), price, int(22 * f), KitUI.WHITE, 0)

func _wrap(s: String, fs: int, w: float) -> Array:
	var out := []
	var cur := ""
	for word in s.split(" "):
		var nxt := (cur + " " + word).strip_edges()
		if KitUI.tw(nxt, fs, 600) > w and cur != "":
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

func _skin_list() -> Array:
	return BattlePass.PASS_SKINS if tab == 1 else Shop.SKINS

# ------------------------------------------------------------------ pase de temporada

func _pass_input(pos: Vector2) -> void:
	if pass_prev.has_point(pos) and pass_page > 0:
		pass_page -= 1
		_layout()
		return
	if pass_next.has_point(pos) and pass_page < BattlePass.TIERS / 6 - 1:
		pass_page += 1
		_layout()
		return
	for c in pass_cells:
		if (c[0] as Rect2).has_point(pos):
			var tn := int(c[1])
			var prem := bool(c[2])
			var err := BattlePass.claim(tn, prem)
			if err == "":
				ui.popup("¡Cobrado! " + BattlePass.reward_text(BattlePass.reward(tn, prem)), KitUI.YEL)
			else:
				ui.popup(err, Color(1, 0.55, 0.4))
			return

func _draw_pass(f: float, o: Vector2) -> void:
	var area := Rect2(o + Vector2(220, 78) * f, Vector2(606, 230) * f)
	draw_colored_polygon(ArenaStyle.skew(area, 8.0 * f), Color(0.02, 0.02, 0.08, 0.78))
	var tier := BattlePass.tier()
	KitUI.txt(self, o + Vector2(234, 100) * f, BattlePass.SEASON_NAME, int(17 * f), KitUI.WHITE, 0)
	var lvl := "NIVEL %d / %d" % [tier, BattlePass.TIERS]
	KitUI.txt(self, o + Vector2(810, 100) * f - Vector2(KitUI.tw(lvl, int(17 * f)), 0), lvl, int(17 * f), KitUI.YEL, 0)
	# barra de progreso de la temporada (y del nivel actual)
	var bar := Rect2(o + Vector2(234, 108) * f, Vector2(576, 9) * f)
	draw_rect(bar, Color(1, 1, 1, 0.12))
	var tot := (float(tier) + (BattlePass.tier_frac() if tier < BattlePass.TIERS else 0.0)) / BattlePass.TIERS
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * tot, bar.size.y)), KitUI.CYAN)
	if tier < BattlePass.TIERS:
		var nx := "%d / %d XP para el nivel %d" % [BattlePass.xp() % BattlePass.XP_PER_TIER, BattlePass.XP_PER_TIER, tier + 1]
		KitUI.txt(self, o + Vector2(234, 128) * f, nx, int(11 * f), Color(1, 1, 1, 0.75), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	KitUI.txt(self, o + Vector2(232, 172) * f, "GRATIS", int(13 * f), KitUI.WHITE, 0)
	KitUI.txt(self, o + Vector2(232, 246) * f, "PREMIUM", int(13 * f), KitUI.MAG, 0)
	if not BattlePass.premium():
		KitUI.txt(self, o + Vector2(232, 262) * f, "próximamente", int(10 * f), Color(1, 1, 1, 0.6), 0, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	for c in pass_cells:
		var r: Rect2 = c[0]
		var tn := int(c[1])
		var prem := bool(c[2])
		var rw := BattlePass.reward(tn, prem)
		var got := BattlePass.claimed(tn, prem)
		var ready := BattlePass.can_claim(tn, prem)
		var locked := tn > tier or (prem and not BattlePass.premium())
		var bc: Color = KitUI.YEL if ready else (KitUI.GREEN if got else (KitUI.MAG if prem else KitUI.CYAN))
		if ready:
			draw_rect(r.grow(4.0 * f), Color(KitUI.YEL, 0.25 + 0.2 * sin(tn * 0.7 + t * 5.0)))
		draw_rect(r, Color(0.06, 0.06, 0.12, 0.95))
		draw_rect(r, Color(bc, 0.9 if not locked else 0.4), false, maxf(1.5, 1.6 * f))
		var cc := r.get_center() - Vector2(0, 8.0 * f)
		match String(rw.kind):
			"coins":
				KitUI.coin(self, cc, 12.0 * f)
			"gems":
				KitUI.gem(self, cc, 12.0 * f)
			_:
				_hoodie(cc + Vector2(0, 4.0 * f), 15.0 * f, BattlePass.skin(String(rw.id)))
		var lab := KitUI.fmt_int(int(rw.n)) if rw.has("n") else "SKIN"
		KitUI.txt(self, Vector2(r.position.x, r.end.y - 16.0 * f), lab, int(12 * f), KitUI.WHITE, 0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		KitUI.txt(self, Vector2(r.position.x, r.end.y - 3.0 * f), "HECHO" if got else ("COBRAR" if ready else str(tn)), int(10 * f), bc, 0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if locked and not got:
			draw_rect(r, Color(0, 0, 0, 0.4))
	# páginas
	var p0 := pass_page * 6 + 1
	var pg := "NIVELES %d–%d" % [p0, p0 + 5]
	KitUI.txt(self, o + Vector2(524, 297) * f - Vector2(KitUI.tw(pg, int(13 * f)) * 0.5, 0), pg, int(13 * f), KitUI.WHITE, 0)
	if pass_page > 0:
		_chev(pass_prev.get_center() + Vector2(-8, 4) * f, f, true)
	if pass_page < BattlePass.TIERS / 6 - 1:
		_chev(pass_next.get_center() + Vector2(-8, 4) * f, f, false)
