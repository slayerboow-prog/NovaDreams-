class_name CompUI
extends Control
## Interfaz del CUP SYSTEM: pantalla competitiva (copas, liga, temporada, 3 modos, recompensas,
## historial), búsqueda de rival, presentación VS, cuenta atrás, marcador en partida y pantalla de
## resultados con las copas ganadas o perdidas. Todo dibujado a mano con el estilo del juego.

signal closed

var game: Node
var hub: Hub
var search: Search
var hud_layer: MatchHud
var result: Result
var rewards: Rewards
var history: History

var sel_mode := "flip"
var sel_tier := 1
var last_opp := {}
var _came_from_game := false

func setup(g: Node) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer = MatchHud.new()
	hud_layer.ui = self
	add_child(hud_layer)
	hub = Hub.new()
	hub.ui = self
	add_child(hub)
	search = Search.new()
	search.ui = self
	add_child(search)
	result = Result.new()
	result.ui = self
	add_child(result)
	rewards = Rewards.new()
	rewards.ui = self
	add_child(rewards)
	history = History.new()
	history.ui = self
	add_child(history)
	close_all()
	hud_layer.visible = false

func close_all() -> void:
	for s in [hub, search, result, rewards, history]:
		s.visible = false

func any_open() -> bool:
	return hub.visible or search.visible or result.visible or rewards.visible or history.visible

func open_hub() -> void:
	close_all()
	hub.visible = true
	hub.refresh()
	game.ui.main_menu.visible = false

func close_hub() -> void:
	close_all()
	game.ui.main_menu.visible = game.in_menu
	closed.emit()

func start_search() -> void:
	close_all()
	search.begin(sel_mode, sel_tier, {})

func rematch() -> void:
	close_all()
	if last_opp.is_empty():
		search.begin(sel_mode, sel_tier, {})
	else:
		var o := last_opp.duplicate()
		o.seed = randi()
		o.erase("match_id")
		search.begin(sel_mode, sel_tier, o)

func launch(opp: Dictionary) -> void:
	last_opp = opp
	close_all()
	game.start_comp(sel_mode, sel_tier, opp)

func update_match(m: GameModes.Base) -> void:
	hud_layer.visible = true
	hud_layer.mode = m
	hud_layer.queue_redraw()

func show_result(m: GameModes.Base, summary: Dictionary, res: Dictionary) -> void:
	result.open(m, summary, res)

func _process(_dt: float) -> void:
	if hud_layer.visible and (game.mode == null or not game.mode.is_comp() or game.in_menu):
		hud_layer.visible = false

# ------------------------------------------------------------------ rival (emparejamiento local)

## Rival de nivel parecido: copas a ±80 de las tuyas (±40 al empezar). Su nivel de juego sale de
## sus copas. (Con el modo online, el servidor empareja con jugadores reales por copas.)
static func make_opponent(my_cups: int, rng: RandomNumberGenerator) -> Dictionary:
	var spread := 40 if my_cups < 100 else 80
	var c := maxi(0, my_cups + rng.randi_range(-spread, spread))
	var name: String = CompData.RIVAL_NAMES[rng.randi() % CompData.RIVAL_NAMES.size()]
	var skill := clampf(CompData.skill_for_cups(c) + rng.randf_range(-0.07, 0.07), 0.1, 0.98)
	var titles := CompData.REWARDS.filter(func(r): return r.type == "title" and int(r.cups) <= c)
	var title: String = titles[rng.randi() % titles.size()].name if not titles.is_empty() else ""
	return {"name": name, "cups": c, "skill": skill, "seed": rng.randi(), "title": title}

# ------------------------------------------------------------------ dibujo común

static func font() -> Font:
	return ThemeDB.fallback_font

static func txt(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0) -> void:
	var f := font()
	if outline > 0:
		ci.draw_string_outline(f, pos, s, align, width, size, outline, Color(0, 0, 0, 0.75 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

static func rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color, border := Color(0, 0, 0, 0), bw := 0, shadow := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.4)
	ci.draw_style_box(sb, r)

## Panel de cristal oscuro con brillo arriba (tarjetas)
static func card(ci: CanvasItem, r: Rect2, accent := Color(1, 1, 1, 0.12), rad := 18.0) -> void:
	rrect(ci, r, rad, Color(0.05, 0.07, 0.13, 0.9), Color(accent, 0.55), 2, 10)
	rrect(ci, Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, minf(r.size.y * 0.45, 70))), rad - 2, Color(1, 1, 1, 0.035))

static func bar(ci: CanvasItem, r: Rect2, f: float, col: Color) -> void:
	rrect(ci, r, r.size.y * 0.5, Color(1, 1, 1, 0.1))
	if f > 0.001:
		var w := maxf(r.size.y, r.size.x * clampf(f, 0.0, 1.0))
		rrect(ci, Rect2(r.position, Vector2(w, r.size.y)), r.size.y * 0.5, col)
		rrect(ci, Rect2(r.position + Vector2(2, 1), Vector2(w - 4, r.size.y * 0.4)), r.size.y * 0.3, Color(1, 1, 1, 0.25))

## Copa (trofeo) dibujada
static func trophy(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var cup := PackedVector2Array([c + Vector2(-0.5, -0.55) * s, c + Vector2(0.5, -0.55) * s, c + Vector2(0.42, -0.1) * s,
		c + Vector2(0.18, 0.12) * s, c + Vector2(-0.18, 0.12) * s, c + Vector2(-0.42, -0.1) * s])
	ci.draw_colored_polygon(cup, col)
	ci.draw_arc(c + Vector2(-0.5, -0.3) * s, 0.2 * s, PI * 0.5, PI * 1.5, 12, col, maxf(2.0, s * 0.09), true)
	ci.draw_arc(c + Vector2(0.5, -0.3) * s, 0.2 * s, -PI * 0.5, PI * 0.5, 12, col, maxf(2.0, s * 0.09), true)
	ci.draw_rect(Rect2(c + Vector2(-0.07, 0.1) * s, Vector2(0.14, 0.25) * s), col)
	ci.draw_rect(Rect2(c + Vector2(-0.3, 0.35) * s, Vector2(0.6, 0.14) * s), col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.32, -0.48) * s, c + Vector2(-0.12, -0.48) * s, c + Vector2(-0.22, -0.12) * s]), Color(1, 1, 1, 0.35))

## Emblema de liga: escudo con el color de la liga, estrellas y la inicial
static func badge(ci: CanvasItem, c: Vector2, s: float, cups: int) -> void:
	var li := CompData.league_index(cups)
	var L: Array = CompData.LEAGUES[li]
	var col: Color = L[2]
	var stars: int = L[3]
	var sh := PackedVector2Array()
	for p in [Vector2(0, -1), Vector2(0.78, -0.72), Vector2(0.78, 0.05), Vector2(0.45, 0.62), Vector2(0, 0.95),
			Vector2(-0.45, 0.62), Vector2(-0.78, 0.05), Vector2(-0.78, -0.72)]:
		sh.append(c + p * s * 0.5)
	var glow := sh.duplicate()
	ci.draw_colored_polygon(PackedVector2Array(Array(glow).map(func(v): return c + (v - c) * 1.12)), Color(col, 0.22))
	ci.draw_colored_polygon(sh, col.darkened(0.55))
	var inner := PackedVector2Array(Array(sh).map(func(v): return c + (v - c) * 0.84))
	ci.draw_colored_polygon(inner, col.darkened(0.12))
	var top := PackedVector2Array([inner[7], inner[0], inner[1], c + Vector2(0.65, -0.2) * s * 0.5, c + Vector2(-0.65, -0.2) * s * 0.5])
	ci.draw_colored_polygon(top, Color(1, 1, 1, 0.16))
	var closed := sh.duplicate()
	closed.append(sh[0])
	ci.draw_polyline(closed, col.lightened(0.45), maxf(2.0, s * 0.035), true)
	var name: String = L[0]
	txt(ci, c + Vector2(-s * 0.5, s * 0.13), name.substr(0, 1), int(s * 0.42), Color(1, 1, 1, 0.95), HORIZONTAL_ALIGNMENT_CENTER, s, int(maxf(3, s * 0.04)))
	for k in stars:
		var x := (float(k) - (stars - 1) * 0.5) * s * 0.17
		_star(ci, c + Vector2(x, -s * 0.3), s * 0.065, Color(1, 0.95, 0.75))

static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)

static func mode_icon(ci: CanvasItem, mode: String, c: Vector2, s: float, col: Color) -> void:
	match mode:
		"flip":
			Neon.athlete(ci, "tuck", c, s * 0.42, col, -0.6)
			Neon.spin_arc(ci, c, s * 0.62, PI * 0.9, PI * 2.1, col, s * 0.12)
		"race":
			Neon.athlete(ci, "run", c + Vector2(s * 0.1, 0), s * 0.5, col)
			for k in 3:
				var y := -s * 0.18 + k * s * 0.18
				ci.draw_line(c + Vector2(-s * 0.85, y), c + Vector2(-s * 0.42 - k * s * 0.06, y), Color(col, 0.6), maxf(2.0, s * 0.06), true)
		_:
			Neon.athlete(ci, "star", c, s * 0.45, col)
			for k in 6:
				var a := k * TAU / 6.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.62, c + Vector2(cos(a), sin(a)) * s * 0.78, Color(col, 0.7), maxf(2.0, s * 0.05), true)

static func reward_icon(ci: CanvasItem, type: String, c: Vector2, s: float, col: Color) -> void:
	match type:
		"title":
			rrect(ci, Rect2(c - Vector2(s * 0.55, s * 0.2), Vector2(s * 1.1, s * 0.4)), s * 0.1, col)
			ci.draw_line(c + Vector2(-s * 0.35, 0), c + Vector2(s * 0.35, 0), Color(0, 0, 0, 0.5), maxf(2.0, s * 0.06))
		"emblem":
			var sh := PackedVector2Array()
			for p in [Vector2(0, -1), Vector2(0.78, -0.72), Vector2(0.78, 0.05), Vector2(0, 0.95), Vector2(-0.78, 0.05), Vector2(-0.78, -0.72)]:
				sh.append(c + p * s * 0.5)
			ci.draw_colored_polygon(sh, col)
		"fx":
			for k in 4:
				ci.draw_arc(c + Vector2(-s * 0.2 + k * s * 0.12, 0), s * (0.2 + k * 0.08), -0.9, 0.9, 10, Color(col, 1.0 - k * 0.2), maxf(2.0, s * 0.06), true)
		"celebration":
			Neon.athlete(ci, "star", c, s * 0.4, col)
		"skin":
			var shirt := PackedVector2Array([c + Vector2(-0.5, -0.4) * s, c + Vector2(-0.2, -0.5) * s, c + Vector2(0.2, -0.5) * s,
				c + Vector2(0.5, -0.4) * s, c + Vector2(0.35, -0.1) * s, c + Vector2(0.28, 0.5) * s, c + Vector2(-0.28, 0.5) * s, c + Vector2(-0.35, -0.1) * s])
			ci.draw_colored_polygon(shirt, col)
		_:
			trophy(ci, c, s * 0.8, col)


# ------------------------------------------------------------------ botón

class Btn:
	extends Control
	signal pressed
	var text := ""
	var sub := ""
	var col := Color(0.25, 0.65, 1.0)
	var font_size := 22
	var down := false
	var enabled := true
	var selected := false

	func _init(t := "", c := Color(0.25, 0.65, 1.0), fs := 22) -> void:
		text = t
		col = c
		font_size = fs
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if not enabled:
			return
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
			if e.pressed:
				down = true
			elif down:
				down = false
				if Rect2(Vector2.ZERO, size).has_point(e.position):
					pressed.emit()
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var c := col if enabled else Color(0.35, 0.38, 0.45)
		Neon.panel_button(self, Rect2(Vector2.ZERO, size), minf(size.y * 0.32, 18.0), c, down)
		if selected:
			CompUI.rrect(self, Rect2(Vector2(-3, -3), size + Vector2(6, 6)), minf(size.y * 0.32, 18.0) + 3, Color(0, 0, 0, 0), Color(1, 1, 1, 0.9), 3)
		var y := size.y * 0.5 + font_size * 0.36 - (font_size * 0.38 if sub != "" else 0.0) + (2.0 if down else 0.0)
		CompUI.txt(self, Vector2(0, y), text, font_size, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
		if sub != "":
			CompUI.txt(self, Vector2(0, y + font_size * 0.95), sub, int(font_size * 0.62), Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x, 3)


static func make_btn(parent: Control, t: String, c: Color, fs: int, cb: Callable) -> Btn:
	var b := Btn.new(t, c, fs)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


# ------------------------------------------------------------------ pantalla base

class Screen:
	extends Control
	var ui: CompUI
	var t := 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
			if is_inside_tree() and visible:
				layout()
				queue_redraw()

	func layout() -> void:
		pass

	func _process(dt: float) -> void:
		if visible:
			t += dt
			tick(dt)

	func tick(_dt: float) -> void:
		pass

	func backdrop() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07, 0.86))
		# brillo de color arriba y abajo
		for k in 8:
			var a := 0.05 * (1.0 - k / 8.0)
			draw_rect(Rect2(0, k * 14, size.x, 14), Color(0.25, 0.4, 1.0, a))
			draw_rect(Rect2(0, size.y - (k + 1) * 14, size.x, 14), Color(1.0, 0.5, 0.2, a * 0.6))


# ------------------------------------------------------------------ HUB competitivo

class Hub:
	extends Screen
	var cards: Array[Rect2] = []
	var tier_btns := []                     # [modo, tier, Btn]
	var mode_btns := {}
	var play: Btn
	var b_rewards: Btn
	var b_history: Btn
	var b_back: Btn
	var left: Rect2
	var season_r: Rect2

	func _ready() -> void:
		play = CompUI.make_btn(self, "COMPETIR", Neon.GOLD.darkened(0.05), 30, func(): ui.start_search())
		b_rewards = CompUI.make_btn(self, "RECOMPENSAS", Neon.PURPLE, 18, func():
			ui.close_all()
			ui.rewards.visible = true
			ui.rewards.refresh())
		b_history = CompUI.make_btn(self, "HISTORIAL", Neon.BLUE, 18, func():
			ui.close_all()
			ui.history.visible = true
			ui.history.refresh())
		b_back = CompUI.make_btn(self, "VOLVER", Color(0.4, 0.45, 0.55), 18, func(): ui.close_hub())
		for m in CompData.MODES:
			var mb := CompUI.make_btn(self, "", Color(0, 0, 0, 0), 1, func():
				ui.sel_mode = m
				refresh())
			mb.modulate.a = 0.0                # zona táctil invisible sobre la tarjeta
			mode_btns[m] = mb
			for k in 3:
				var tk: int = k
				var tb := CompUI.make_btn(self, CompData.TIERS[k].name, CompData.TIERS[k].color.darkened(0.15), 15, func():
					ui.sel_mode = m
					ui.sel_tier = tk
					refresh())
				tier_btns.append([m, k, tb])

	func refresh() -> void:
		layout()
		for e in tier_btns:
			var tb: Btn = e[2]
			var t: Dictionary = CompData.TIERS[e[1]]
			tb.selected = e[0] == ui.sel_mode and e[1] == ui.sel_tier
			tb.sub = "+%d / −%d" % [int(t.win), int(t.loss)]
			tb.queue_redraw()
		var mi: Dictionary = CompData.MODE_INFO[ui.sel_mode]
		play.sub = "%s · %s" % [mi.short, CompData.TIERS[ui.sel_tier].name]
		play.queue_redraw()
		queue_redraw()

	func layout() -> void:
		if play == null:
			return
		var m := 22.0
		var top := 92.0
		var lw := clampf(size.x * 0.29, 330.0, 420.0)
		left = Rect2(m, top, lw, size.y - top - m)
		season_r = Rect2(m, top + 300, lw, 150)
		var bx := m + lw + 18.0
		var bw := size.x - bx - m
		var cw := (bw - 2 * 14.0) / 3.0
		var ch := size.y - top - m - 96.0
		cards.clear()
		for i in 3:
			var r := Rect2(bx + i * (cw + 14.0), top, cw, ch)
			cards.append(r)
			var mode: String = CompData.MODES[i]
			var mb: Btn = mode_btns[mode]
			mb.position = r.position
			mb.size = Vector2(r.size.x, r.size.y - 76)
			for e in tier_btns:
				if e[0] == mode:
					var tb: Btn = e[2]
					var tw := (cw - 24.0 - 2 * 6.0) / 3.0
					tb.position = Vector2(r.position.x + 12 + int(e[1]) * (tw + 6.0), r.end.y - 66)
					tb.size = Vector2(tw, 54)
		play.position = Vector2(bx + bw - 330, size.y - m - 80)
		play.size = Vector2(330, 80)
		var sb := Vector2(150, 54)
		b_rewards.position = Vector2(bx, size.y - m - 66)
		b_rewards.size = sb + Vector2(20, 0)
		b_history.position = Vector2(bx + 182, size.y - m - 66)
		b_history.size = sb
		b_back.position = Vector2(size.x - m - 120, 22)
		b_back.size = Vector2(120, 50)
		left.size.y = 286

	func _draw() -> void:
		backdrop()
		CompUI.txt(self, Vector2(24, 44), "PROFECT FREERUNN", 16, Color(1, 1, 1, 0.55))
		CompUI.txt(self, Vector2(24, 78), "COMPETITIVO · CUP SYSTEM", 32, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var online := "ONLINE · %s" % Online.profile.get("name", "") if Online.connected else ("CONECTANDO…" if Online.busy else "SIN CONEXIÓN · RIVALES DEL JUEGO")
		var pw := 300.0
		CompUI.rrect(self, Rect2(size.x - 22 - 120 - 16 - pw, 30, pw, 36), 18, Color(0.1, 0.13, 0.2, 0.9), Color(Neon.CYAN, 0.5), 2)
		draw_circle(Vector2(size.x - 22 - 120 - 16 - pw + 20, 48), 6, Neon.GREEN if Online.connected else Color(1, 0.6, 0.3))
		CompUI.txt(self, Vector2(size.x - 22 - 120 - 16 - pw + 34, 55), online, 15, Color(1, 1, 1, 0.85))
		_draw_profile()
		_draw_season()
		for i in 3:
			_draw_mode_card(i)

	func _draw_profile() -> void:
		var r := left
		var col := CompData.league_color(Cups.cups)
		CompUI.card(self, r, col)
		CompUI.badge(self, r.position + Vector2(78, 92), 118, Cups.cups)
		var x := r.position.x + 150
		CompUI.txt(self, Vector2(x, r.position.y + 42), Cups.player_name, 17, Color(1, 1, 1, 0.7))
		CompUI.txt(self, Vector2(x, r.position.y + 72), Cups.league_name(), 26, col.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		CompUI.trophy(self, Vector2(x + 18, r.position.y + 112), 30, Neon.GOLD)
		CompUI.txt(self, Vector2(x + 42, r.position.y + 126), str(Cups.cups), 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var pr := CompData.league_progress(Cups.cups)
		var br := Rect2(r.position.x + 20, r.position.y + 168, r.size.x - 40, 14)
		CompUI.bar(self, br, float(pr[0]), col)
		var nxt := "Liga máxima" if String(pr[2]) == "" else "Faltan %d copas para %s" % [int(pr[1]), String(pr[2])]
		CompUI.txt(self, Vector2(br.position.x, br.end.y + 22), nxt, 15, Color(1, 1, 1, 0.75))
		CompUI.txt(self, Vector2(br.position.x, br.end.y + 22), "Récord %d" % Cups.best_cups, 15, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, br.size.x)
		var title := Cups.equipped_title()
		var sy := r.position.y + 236
		var stats := [["V", str(Cups.wins()), Neon.GREEN], ["D", str(Cups.losses()), Color(1, 0.4, 0.35)],
			["E", str(Cups.draws()), Color(0.8, 0.85, 0.95)], ["%", "%d" % int(round(Cups.win_rate() * 100)), Neon.CYAN],
			["RACHA", ("+%d" % Cups.streak) if Cups.streak > 0 else str(Cups.streak), Neon.GOLD]]
		var sw := (r.size.x - 40) / stats.size()
		for k in stats.size():
			var sx: float = r.position.x + 20 + k * sw
			CompUI.txt(self, Vector2(sx, sy), String(stats[k][1]), 24, stats[k][2], HORIZONTAL_ALIGNMENT_CENTER, sw, 3)
			CompUI.txt(self, Vector2(sx, sy + 20), String(stats[k][0]), 13, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, sw)
		if title != "":
			CompUI.txt(self, Vector2(r.position.x + 150, r.position.y + 150), "«%s»" % title, 14, Color(1, 0.9, 0.6, 0.85))

	func _draw_season() -> void:
		var r := season_r
		CompUI.card(self, r, Neon.PURPLE)
		CompUI.txt(self, r.position + Vector2(20, 36), "TEMPORADA %d" % Cups.season, 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		CompUI.txt(self, r.position + Vector2(20, 36), "quedan %d días" % ceili(Cups.season_days_left()), 15, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 40)
		CompUI.bar(self, Rect2(r.position + Vector2(20, 52), Vector2(r.size.x - 40, 10)), Cups.season_progress(), Neon.PURPLE)
		var fam := CompData.league_family(Cups.season_best)
		CompUI.txt(self, r.position + Vector2(20, 90), "Mejor esta temporada: %d copas" % Cups.season_best, 15, Color(1, 1, 1, 0.8))
		CompUI.txt(self, r.position + Vector2(20, 116), "Premio de fin de temporada: Emblema %s" % CompData.FAMILIES[fam], 15, Color(1, 0.88, 0.55))
		CompUI.txt(self, r.position + Vector2(20, 138), "Al empezar la siguiente, las copas por encima de 500 bajan a la mitad", 12, Color(1, 1, 1, 0.5))

	func _draw_mode_card(i: int) -> void:
		var r: Rect2 = cards[i]
		var mode: String = CompData.MODES[i]
		var mi: Dictionary = CompData.MODE_INFO[mode]
		var col: Color = mi.color
		var sel := mode == ui.sel_mode
		CompUI.card(self, r, col if sel else Color(1, 1, 1, 0.15))
		if sel:
			CompUI.rrect(self, r.grow(4), 22, Color(0, 0, 0, 0), Color(col, 0.9), 3)
		# franja de color con el icono
		CompUI.rrect(self, Rect2(r.position + Vector2(10, 10), Vector2(r.size.x - 20, 120)), 14, Color(col, 0.18))
		var pulse := 1.0 + (0.04 * sin(t * 3.0) if sel else 0.0)
		CompUI.mode_icon(self, mode, r.position + Vector2(r.size.x * 0.5, 70), 82 * pulse, col.lightened(0.2))
		CompUI.txt(self, r.position + Vector2(0, 166), mi.title, 22 if r.size.x > 250 else 19, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)
		_wrap(String(mi.desc), r.position + Vector2(16, 196), r.size.x - 32, 14, Color(1, 1, 1, 0.75))
		var venue := ""
		match mode:
			"flip": venue = "Playa · Césped · Asfalto"
			"race": venue = "Sprint · Slalom · Línea alta"
			_: venue = "Foso de freestyle · 60 s"
		CompUI.txt(self, r.position + Vector2(0, r.size.y - 112), venue, 14, col.lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var st: Dictionary = Cups.stats.get(mode, {})
		var rec := "%dV · %dD · %dE" % [int(st.get("w", 0)), int(st.get("l", 0)), int(st.get("d", 0))]
		CompUI.txt(self, r.position + Vector2(0, r.size.y - 88), rec, 14, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

	func _wrap(s: String, pos: Vector2, w: float, fs: int, col: Color) -> void:
		var words := s.split(" ")
		var line := ""
		var y := pos.y
		for wd in words:
			var test := (line + " " + wd).strip_edges()
			if CompUI.font().get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w and line != "":
				CompUI.txt(self, Vector2(pos.x, y), line, fs, col, HORIZONTAL_ALIGNMENT_CENTER, w)
				y += fs * 1.35
				line = wd
			else:
				line = test
		if line != "":
			CompUI.txt(self, Vector2(pos.x, y), line, fs, col, HORIZONTAL_ALIGNMENT_CENTER, w)

	func tick(_dt: float) -> void:
		queue_redraw()


# ------------------------------------------------------------------ búsqueda de rival y VS

class Search:
	extends Screen
	var mode := "flip"
	var tier := 1
	var opp := {}
	var found_at := 2.0
	var stage := 0                          # 0 buscando · 1 VS
	var vs_t := 0.0
	var cancel: Btn
	var rng := RandomNumberGenerator.new()
	const VS_TIME := 3.0

	func _ready() -> void:
		cancel = CompUI.make_btn(self, "CANCELAR", Color(0.5, 0.3, 0.32), 18, func():
			token += 1
			if online_try and Online.connected:
				Online.cancel_queue()
			visible = false
			ui.open_hub())

	var online_try := false
	var status_line := ""
	var start_at := 0.0                     # partida online: hora del servidor (ms) a la que empieza
	var token := 0
	const ONLINE_WAIT := 15.0

	func begin(m: String, ti: int, preset: Dictionary) -> void:
		mode = m
		tier = ti
		rng.randomize()
		opp = preset if not bool(preset.get("online", false)) else {}
		stage = 0
		t = 0.0
		vs_t = 0.0
		start_at = 0.0
		token += 1
		online_try = Online.connected and opp.is_empty()
		found_at = 9999.0 if online_try else (rng.randf_range(1.6, 3.6) if opp.is_empty() else 0.6)
		status_line = "Buscando jugadores online…" if online_try else ""
		visible = true
		cancel.visible = true
		layout()
		if online_try:
			_online_search(token)
		elif Online.connected:
			_register_bot(token)

	## Busca un jugador real; si no hay en 15 s, juega contra un rival del juego (registrado igual
	## en el servidor para que las copas sean las de tu perfil online)
	func _online_search(tk: int) -> void:
		while tk == token and visible and stage == 0 and t < ONLINE_WAIT:
			var d: Dictionary = await Online.queue(mode, tier)
			if tk != token or not visible:
				return
			if String(d.get("status", "")) == "matched":
				_take_match(d)
				return
			if d.has("error"):
				status_line = "Sin conexión con el servidor"
				push_warning("Online: búsqueda fallida: %s" % str(d.error))
				break
			status_line = "Buscando jugadores online… (copas ±%d)" % int(d.get("window", 60))
			await get_tree().create_timer(1.5).timeout
		if tk != token or not visible or stage != 0:
			return
		var dc: Dictionary = await Online.cancel_queue()
		if tk != token or not visible:
			return
		if String(dc.get("status", "")) == "matched":
			_take_match(dc)
			return
		status_line = "No hay rivales online ahora: rival del juego"
		opp = CompUI.make_opponent(Cups.cups, rng)
		await _register_bot(tk)
		found_at = t

	func _take_match(d: Dictionary) -> void:
		var mm: Dictionary = d.match
		var o: Dictionary = mm.get("opponent", {}) if typeof(mm.get("opponent")) == TYPE_DICTIONARY else {}
		opp = {"name": String(o.get("name", "RIVAL")), "cups": int(o.get("cups", 0)), "title": String(o.get("title", "")),
			"online": true, "match_id": String(mm.id), "seed": int(mm.seed), "skill": 0.5, "side": int(mm.get("side", 0))}
		start_at = float(mm.start_at)
		found_at = t

	func _register_bot(tk: int) -> void:
		if opp.is_empty():
			opp = CompUI.make_opponent(Cups.cups, rng)
		var d: Dictionary = await Online.bot_match(mode, tier, int(opp.cups))
		if tk != token:
			return
		if d.has("match"):
			opp["match_id"] = String(d.match.id)
			opp["cups"] = int(d.get("opp_cups", opp.cups))
			opp["skill"] = clampf(CompData.skill_for_cups(int(opp.cups)) + rng.randf_range(-0.07, 0.07), 0.1, 0.98)

	func layout() -> void:
		if cancel:
			cancel.size = Vector2(200, 54)
			cancel.position = Vector2(size.x * 0.5 - 100, size.y - 100)

	func tick(dt: float) -> void:
		if stage == 0 and t >= found_at:
			if opp.is_empty():
				opp = CompUI.make_opponent(Cups.cups, rng)
			stage = 1
			vs_t = 0.0
			cancel.visible = false
		elif stage == 1:
			vs_t += dt
			var ready := vs_t >= VS_TIME
			if start_at > 0.0:
				ready = Online.server_now_ms() >= start_at or vs_t > 12.0   # los dos empiezan a la vez
			if ready:
				visible = false
				cancel.visible = true
				ui.launch(opp)
		queue_redraw()

	func _draw() -> void:
		backdrop()
		var c := size * 0.5
		var mi: Dictionary = CompData.MODE_INFO[mode]
		var tierd: Dictionary = CompData.TIERS[tier]
		if stage == 0:
			CompUI.txt(self, Vector2(0, c.y - 150), "BUSCANDO RIVAL", 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 6)
			CompUI.txt(self, Vector2(0, c.y - 112), "%s · %s · copas parecidas a las tuyas (%d ± %d)" % [mi.title, tierd.name, Cups.cups, 40 if Cups.cups < 100 else 80],
				17, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			for k in 3:
				var rr := 46.0 + k * 26.0
				draw_arc(c + Vector2(0, 10), rr, t * (2.2 - k * 0.5), t * (2.2 - k * 0.5) + PI * 1.2, 40, Color(mi.color, 0.85 - k * 0.22), 6.0 - k, true)
			CompUI.mode_icon(self, mode, c + Vector2(0, 10), 52, mi.color)
			CompUI.txt(self, Vector2(0, c.y + 150), "%d:%02d" % [int(t) / 60, int(t) % 60], 26, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
			if status_line != "":
				CompUI.txt(self, Vector2(0, c.y + 182), status_line, 16, Neon.CYAN, HORIZONTAL_ALIGNMENT_CENTER, size.x, 3)
			return
		# --- VS
		var k := clampf(vs_t / 0.35, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var lx := lerpf(-size.x * 0.5, 0.0, e)
		var rx := lerpf(size.x * 0.5, 0.0, e)
		CompUI.txt(self, Vector2(0, 70), "¡RIVAL ENCONTRADO!", 30, Neon.GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x, 5)
		CompUI.txt(self, Vector2(0, 100), "%s · %s" % [mi.title, tierd.name], 18, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		_side(Rect2(lx + size.x * 0.06, c.y - 150, size.x * 0.36, 300), Cups.player_name, Cups.cups, Cups.equipped_title(), Neon.CYAN, true)
		_side(Rect2(rx + size.x * 0.58, c.y - 150, size.x * 0.36, 300), String(opp.name), int(opp.cups), String(opp.get("title", "")), Color(1, 0.4, 0.38), false)
		var vs_s := 1.0 + 0.25 * maxf(0.0, 1.0 - (vs_t - 0.3) * 4.0)
		CompUI.txt(self, Vector2(0, c.y + 24), "VS", int(84 * vs_s), Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 8)
		var win := Cups.delta_for("win", tier, Cups.cups, int(opp.cups))
		var loss := Cups.delta_for("loss", tier, Cups.cups, int(opp.cups))
		CompUI.txt(self, Vector2(0, c.y + 190), "EN JUEGO:  victoria %+d  ·  derrota %d copas" % [win, loss], 20, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
		var left := VS_TIME - vs_t
		if start_at > 0.0:
			left = (start_at - Online.server_now_ms()) / 1000.0
		var kind := "JUGADOR ONLINE" if bool(opp.get("online", false)) else ("RIVAL DEL JUEGO · copas validadas en el servidor" if opp.has("match_id") else "RIVAL DEL JUEGO")
		CompUI.txt(self, Vector2(0, size.y - 66), kind, 15, Neon.CYAN if bool(opp.get("online", false)) else Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		CompUI.txt(self, Vector2(0, size.y - 40), "Empieza en %d…" % maxi(ceili(left), 0), 18, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, size.x)

	func _side(r: Rect2, name: String, cups: int, title: String, col: Color, me: bool) -> void:
		CompUI.card(self, r, col)
		CompUI.badge(self, r.position + Vector2(r.size.x * 0.5, 84), 110, cups)
		CompUI.txt(self, r.position + Vector2(0, 176), name, 26, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
		if title != "":
			CompUI.txt(self, r.position + Vector2(0, 200), "«%s»" % title, 14, Color(1, 0.9, 0.6, 0.85), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		CompUI.txt(self, r.position + Vector2(0, 236), CompData.league_name(cups), 18, CompData.league_color(cups).lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 3)
		CompUI.trophy(self, r.position + Vector2(r.size.x * 0.5 - 40, 272), 22, Neon.GOLD)
		CompUI.txt(self, r.position + Vector2(r.size.x * 0.5 - 22, 282), str(cups), 26, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		CompUI.txt(self, r.position + Vector2(14, 28), "TÚ" if me else "RIVAL", 14, Color(col, 0.9))


# ------------------------------------------------------------------ marcador en partida

class MatchHud:
	extends Control
	var ui: CompUI
	var mode: GameModes.Base
	var _last_cd := -1
	var _cd_t := 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_cd_t += dt

	func _draw() -> void:
		if mode == null or not is_instance_valid(mode.game):
			return
		var m := mode as CompModes.CompBase
		var h: Dictionary = m.hud()
		var w := 560.0
		var x0 := size.x * 0.5 - w * 0.5
		var y0 := 8.0
		var mi: Dictionary = CompData.MODE_INFO[m.id]
		# marcador: TÚ | tiempo | RIVAL
		CompUI.rrect(self, Rect2(x0, y0, w, 64), 16, Color(0.04, 0.06, 0.12, 0.82), Color(mi.color, 0.6), 2, 6)
		CompUI.rrect(self, Rect2(x0 + 4, y0 + 4, 190, 56), 12, Color(Neon.CYAN, 0.16))
		CompUI.rrect(self, Rect2(x0 + w - 194, y0 + 4, 190, 56), 12, Color(1, 0.35, 0.35, 0.16))
		CompUI.txt(self, Vector2(x0 + 14, y0 + 24), "TÚ", 13, Color(Neon.CYAN, 0.95))
		CompUI.txt(self, Vector2(x0 + 14, y0 + 54), String(h.get("left", "")), 28, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, 176, 4)
		var on := String(m.opp.get("name", "RIVAL"))
		CompUI.txt(self, Vector2(x0 + w - 184, y0 + 24), on, 13, Color(1, 0.55, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, 170)
		CompUI.txt(self, Vector2(x0 + w - 184, y0 + 54), String(h.get("right", "")), 28, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT, 170, 4)
		CompUI.txt(self, Vector2(x0 + 194, y0 + 36), String(h.get("center", "")), 26, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, w - 388, 4)
		CompUI.txt(self, Vector2(x0 + 194, y0 + 56), String(h.get("sub", "")), 13, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, w - 388)
		var y1 := y0 + 72
		match m.id:
			"race":
				CompUI.bar(self, Rect2(x0 + 10, y1, w - 20, 8), float(h.get("prog_me", 0.0)), Neon.CYAN)
				CompUI.bar(self, Rect2(x0 + 10, y1 + 12, w - 20, 8), float(h.get("prog_opp", 0.0)), Color(1, 0.4, 0.38))
			"flip":
				var n := int(h.get("rounds", 3))
				var rm: Array = h.get("rounds_me", [])
				var ro: Array = h.get("rounds_opp", [])
				for k in n:
					var cx := x0 + w * 0.5 + (k - (n - 1) * 0.5) * 92.0
					var done := k < rm.size()
					CompUI.rrect(self, Rect2(cx - 42, y1, 84, 26), 13, Color(0.04, 0.06, 0.12, 0.75), Color(1, 1, 1, 0.25), 1)
					if done:
						var a := float(rm[k])
						var b := float(ro[k])
						CompUI.txt(self, Vector2(cx - 42, y1 + 19), "%.1f" % a, 14, Neon.CYAN if a >= b else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 42)
						CompUI.txt(self, Vector2(cx, y1 + 19), "%.1f" % b, 14, Color(1, 0.5, 0.45) if b >= a else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 42)
					else:
						CompUI.txt(self, Vector2(cx - 42, y1 + 19), "R%d" % (k + 1), 14, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 84)
			"freestyle":
				var fm: Array = h.get("feed_me", [])
				var fo: Array = h.get("feed_opp", [])
				for k in mini(fm.size(), 3):
					var e: Array = fm[k]
					CompUI.txt(self, Vector2(x0, y1 + 18 + k * 18), "%s %+d" % [MoveNames.es(String(e[0])), int(e[1])], 14,
						Color(0.6, 1, 0.8, 1.0 - k * 0.28) if int(e[1]) > 0 else Color(1, 0.5, 0.45, 1.0 - k * 0.28), HORIZONTAL_ALIGNMENT_LEFT, w * 0.5, 3)
				for k in mini(fo.size(), 3):
					var e: Array = fo[k]
					CompUI.txt(self, Vector2(x0 + w * 0.5, y1 + 18 + k * 18), "%s %+d" % [MoveNames.es(String(e[0])), int(e[1])], 14,
						Color(1, 0.65, 0.6, 1.0 - k * 0.28), HORIZONTAL_ALIGNMENT_RIGHT, w * 0.5, 3)
		# cuenta atrás
		var cd := m.countdown_value()
		if m.phase == "countdown" and cd > 0:
			if cd != _last_cd:
				_last_cd = cd
				_cd_t = 0.0
			var s := 1.0 + 0.6 * maxf(0.0, 1.0 - _cd_t * 3.0)
			CompUI.txt(self, Vector2(0, size.y * 0.5 + 40 * s), str(cd), int(130 * s), Color(1, 1, 1, clampf(1.2 - _cd_t, 0.3, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
			CompUI.txt(self, Vector2(0, size.y * 0.5 + 100), m.venue_name(), 22, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
		elif m.phase == "play" and m.phase_t < 0.8:
			var s2 := 1.0 + 0.4 * (1.0 - m.phase_t / 0.8)
			CompUI.txt(self, Vector2(0, size.y * 0.5 + 40), "¡YA!", int(110 * s2), Color(Neon.GOLD, 1.0 - m.phase_t / 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x, 10)
			_last_cd = -1


# ------------------------------------------------------------------ resultados

class Result:
	extends Screen
	var mode: GameModes.Base
	var summary := {}
	var res := {}
	var b_rematch: Btn
	var b_hub: Btn
	var b_menu: Btn
	var shown_cups := 0.0
	var confetti: Array = []

	func _ready() -> void:
		b_rematch = CompUI.make_btn(self, "REVANCHA", Neon.GOLD.darkened(0.05), 22, func():
			if not res.get("pending", false):
				ui.rematch())
		b_hub = CompUI.make_btn(self, "COMPETITIVO", Neon.BLUE, 18, func():
			ui.game.show_menu()
			ui.open_hub())
		b_menu = CompUI.make_btn(self, "MENÚ", Color(0.4, 0.45, 0.55), 18, func():
			visible = false
			ui.game.show_menu())

	func open(m: GameModes.Base, s: Dictionary, r: Dictionary) -> void:
		mode = m
		summary = s
		res = r
		t = 0.0
		shown_cups = float(r.get("before", Cups.cups))
		confetti.clear()
		var won: bool = String((m as CompModes.CompBase).result) == "win"
		if won:
			var rng := RandomNumberGenerator.new()
			for k in 90:
				confetti.append([rng.randf(), rng.randf_range(-0.3, 0.0), rng.randf_range(0.15, 0.35), rng.randf() * TAU,
					[Neon.GOLD, Neon.CYAN, Neon.PURPLE, Color(1, 0.4, 0.4), Neon.GREEN][k % 5]])
		visible = true
		layout()

	func set_res(r: Dictionary) -> void:
		res = r
		shown_cups = float(r.get("before", Cups.cups))
		t = minf(t, 0.9)

	func layout() -> void:
		if b_rematch == null:
			return
		var bw := 220.0
		var y := size.y - 92.0
		b_rematch.size = Vector2(bw + 30, 66)
		b_rematch.position = Vector2(size.x * 0.5 - (bw + 30) * 0.5, y)
		b_hub.size = Vector2(bw - 30, 56)
		b_hub.position = Vector2(b_rematch.position.x - bw + 10, y + 5)
		b_menu.size = Vector2(bw - 60, 56)
		b_menu.position = Vector2(b_rematch.position.x + bw + 50, y + 5)

	func tick(dt: float) -> void:
		var target := float(res.get("after", Cups.cups))
		if t > 0.9:
			shown_cups = move_toward(shown_cups, target, maxf(absf(target - float(res.get("before", target))), 1.0) * dt * 1.4)
		for c in confetti:
			c[1] += c[2] * dt
			c[3] += dt * 4.0
		queue_redraw()

	func _draw() -> void:
		backdrop()
		var m := mode as CompModes.CompBase
		if m == null:
			return
		var r := String(m.result)
		var head: String = {"win": "VICTORIA", "loss": "DERROTA", "draw": "EMPATE", "no_contest": "SIN RESULTADO"}.get(r, r)
		var hc: Color = {"win": Neon.GOLD, "loss": Color(1, 0.38, 0.35), "draw": Color(0.8, 0.88, 1.0), "no_contest": Color(0.7, 0.75, 0.85)}.get(r, Color.WHITE)
		var k := clampf(t / 0.4, 0.0, 1.0)
		var s := 1.0 + 0.5 * (1.0 - k)
		CompUI.txt(self, Vector2(0, 92), head, int(70 * s), Color(hc, k), HORIZONTAL_ALIGNMENT_CENTER, size.x, 9)
		var mi: Dictionary = CompData.MODE_INFO[m.id]
		var sub := "%s · %s · %s" % [mi.title, m.tier_name(), m.venue_name()]
		if m.end_reason != "":
			sub += "  ·  " + m.end_reason
		CompUI.txt(self, Vector2(0, 124), sub, 17, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		# marcador final
		var cw := minf(size.x * 0.3, 360.0)
		var cy := 150.0
		var lr := Rect2(size.x * 0.5 - cw - 70, cy, cw, 230)
		var rr := Rect2(size.x * 0.5 + 70, cy, cw, 230)
		_side(lr, "TÚ", Cups.player_name, m.my_score, Neon.CYAN, m, true)
		_side(rr, "RIVAL", String(m.opp.get("name", "")), m.opp_score, Color(1, 0.4, 0.38), m, false)
		CompUI.txt(self, Vector2(0, cy + 128), "–", 48, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, size.x, 5)
		# copas
		var y := cy + 262
		if res.get("pending", false):
			var dots := ".".repeat(1 + int(t * 3.0) % 3)
			CompUI.txt(self, Vector2(0, y + 24), "Validando el resultado en el servidor" + dots, 22, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
			CompUI.txt(self, Vector2(0, y + 52), "Las copas online las decide el servidor tras comprobar los dos marcadores", 14, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		elif res.get("valid", false):
			var d := int(res.delta)
			CompUI.trophy(self, Vector2(size.x * 0.5 - 150, y + 6), 44, Neon.GOLD)
			CompUI.txt(self, Vector2(size.x * 0.5 - 118, y + 24), str(int(round(shown_cups))), 46, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
			var dc := Neon.GREEN if d > 0 else (Color(1, 0.4, 0.35) if d < 0 else Color(1, 1, 1, 0.8))
			CompUI.txt(self, Vector2(size.x * 0.5 + 30, y + 22), "%+d COPAS" % d, 32, dc, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
			CompUI.badge(self, Vector2(size.x * 0.5 - 250, y + 6), 64, int(round(shown_cups)))
			var lg := CompData.league_name(int(res.after))
			var line := lg
			if res.get("promoted", false):
				line = "¡ASCENSO A %s!" % lg
			elif res.get("demoted", false):
				line = "Bajas a %s" % lg
			CompUI.txt(self, Vector2(0, y + 62), line, 22 if res.get("promoted", false) else 18,
				Neon.GOLD if res.get("promoted", false) else CompData.league_color(int(res.after)).lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
			var un: Array = res.get("unlocked", [])
			if not un.is_empty():
				var names := un.map(func(id): return String(CompData.reward(id).get("name", id)))
				CompUI.txt(self, Vector2(0, y + 88), "DESBLOQUEADO: " + ", ".join(names), 17, Neon.PURPLE.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER, size.x, 3)
			elif int(res.get("streak", 0)) >= 3:
				CompUI.txt(self, Vector2(0, y + 88), "¡RACHA DE %d VICTORIAS!" % int(res.streak), 17, Neon.GOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x, 3)
		elif r == "no_contest":
			CompUI.txt(self, Vector2(0, y + 20), "No cambian las copas", 22, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
		else:
			CompUI.txt(self, Vector2(0, y + 20), "Resultado no válido (%s): no cambian las copas" % String(res.get("error", "")), 18, Color(1, 0.6, 0.4), HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)
		if r == "win":
			var cel := String(CompData.reward(String(Cups.equipped.get("celebration", ""))).get("name", ""))
			if cel != "":
				CompUI.txt(self, Vector2(0, size.y - 104), "Celebración: %s" % cel, 14, Color(1, 0.9, 0.6, 0.8), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		for c in confetti:
			var p := Vector2(float(c[0]) * size.x, float(c[1]) * size.y)
			if p.y > -10 and p.y < size.y:
				var v := Vector2(cos(float(c[3])), sin(float(c[3]))) * 7.0
				draw_line(p - v, p + v, c[4], 4.0)

	func _side(r: Rect2, who: String, name: String, score: float, col: Color, m: CompModes.CompBase, me: bool) -> void:
		var win := (String(m.result) == "win") == me and String(m.result) != "draw"
		CompUI.card(self, r, col if win else Color(1, 1, 1, 0.15))
		CompUI.txt(self, r.position + Vector2(16, 28), who, 14, Color(col, 0.95))
		CompUI.txt(self, r.position + Vector2(0, 62), name, 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)
		var big := ""
		var lines: Array = []
		match m.id:
			"race":
				var rc := m as CompModes.Race
				big = CompModes.Race.fmt(score) if score > 0.0 else "SIN META"
				var nxt: int = rc.my_next if me else rc.opp_next
				lines.append("Checkpoints %d/%d" % [mini(nxt, rc.gates.size()), rc.gates.size()])
			"flip":
				var fl := m as CompModes.Flip
				big = "%.1f" % score
				var rounds: Array = fl.my_rounds if me else fl.opp_rounds
				for k in rounds.size():
					var e: Dictionary = rounds[k]
					lines.append("R%d  %s · %s  %.1f" % [k + 1, MoveNames.es(String(e.get("name", ""))), CompModes.Flip._qname(String(e.get("quality", ""))), float(e.score)])
			_:
				var bt := m as CompModes.Battle
				var j: CompJudge.Freestyle = bt.judge_me if me else bt.judge_opp
				big = str(int(score))
				lines.append("Trucos %d · distintos %d · caídas %d" % [j.tricks_landed, j.variety(), j.falls])
				if not j.best.is_empty():
					lines.append("Mejor: %s (+%d)" % [MoveNames.es(String(j.best.name)), int(j.best.points)])
		CompUI.txt(self, r.position + Vector2(0, 122), big, 44, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
		for k in lines.size():
			CompUI.txt(self, r.position + Vector2(12, 156 + k * 22), String(lines[k]), 14, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 24)


# ------------------------------------------------------------------ recompensas

class Rewards:
	extends Screen
	var tiles: Array = []                  # [Rect2, reward]
	var b_back: Btn
	var scroll := 0.0

	func _ready() -> void:
		b_back = CompUI.make_btn(self, "VOLVER", Color(0.4, 0.45, 0.55), 18, func(): ui.open_hub())

	func refresh() -> void:
		layout()
		queue_redraw()

	func layout() -> void:
		if b_back == null:
			return
		b_back.position = Vector2(size.x - 22 - 120, 22)
		b_back.size = Vector2(120, 50)
		tiles.clear()
		var cols := 5
		var m := 22.0
		var gw := (size.x - 2 * m - (cols - 1) * 12.0) / cols
		var gh := 112.0
		for i in CompData.REWARDS.size():
			var r := Rect2(m + (i % cols) * (gw + 12.0), 96 + (i / cols) * (gh + 10.0), gw, gh)
			tiles.append([r, CompData.REWARDS[i]])

	func _gui_input(e: InputEvent) -> void:
		var pressed_up: bool = (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and not e.pressed)
		if pressed_up:
			for tl in tiles:
				if (tl[0] as Rect2).has_point(e.position):
					var rw: Dictionary = tl[1]
					if Cups.is_unlocked(rw.id):
						Cups.equip(rw.id)
						queue_redraw()
					accept_event()
					return

	func _draw() -> void:
		backdrop()
		CompUI.txt(self, Vector2(24, 64), "RECOMPENSAS", 32, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		CompUI.txt(self, Vector2(260, 62), "Solo estéticas · se desbloquean con tu récord de copas · toca para equipar", 15, Color(1, 1, 1, 0.65))
		for tl in tiles:
			var r: Rect2 = tl[0]
			var rw: Dictionary = tl[1]
			var un := Cups.is_unlocked(rw.id)
			var eq := String(Cups.equipped.get(rw.type, "")) == String(rw.id)
			var col := CompData.league_color(int(rw.cups))
			CompUI.card(self, r, col if un else Color(1, 1, 1, 0.1), 14)
			if eq:
				CompUI.rrect(self, r.grow(3), 17, Color(0, 0, 0, 0), Neon.GOLD, 3)
			CompUI.reward_icon(self, String(rw.type), r.position + Vector2(40, r.size.y * 0.5), 42, col if un else Color(0.4, 0.42, 0.48))
			CompUI.txt(self, r.position + Vector2(76, 34), String(CompData.REWARD_TYPE_NAMES.get(rw.type, "")).to_upper(), 12, Color(1, 1, 1, 0.55))
			CompUI.txt(self, r.position + Vector2(76, 58), String(rw.name), 16, Color(1, 1, 1) if un else Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 84, 3)
			var st := "EQUIPADO" if eq else ("EQUIPAR" if un else "%d copas" % int(rw.cups))
			CompUI.txt(self, r.position + Vector2(76, 86), st, 13, Neon.GOLD if eq else (Neon.GREEN if un else Color(1, 1, 1, 0.45)))


# ------------------------------------------------------------------ historial

class History:
	extends Screen
	var b_back: Btn

	func _ready() -> void:
		b_back = CompUI.make_btn(self, "VOLVER", Color(0.4, 0.45, 0.55), 18, func(): ui.open_hub())

	func refresh() -> void:
		layout()
		queue_redraw()

	func layout() -> void:
		if b_back:
			b_back.position = Vector2(size.x - 22 - 120, 22)
			b_back.size = Vector2(120, 50)

	func _draw() -> void:
		backdrop()
		CompUI.txt(self, Vector2(24, 64), "HISTORIAL", 32, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		if Cups.history.is_empty():
			CompUI.txt(self, Vector2(0, size.y * 0.5), "Aún no has jugado ninguna partida competitiva", 22, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			return
		var y := 100.0
		for i in mini(Cups.history.size(), int((size.y - 120) / 50)):
			var h: Dictionary = Cups.history[i]
			var r := Rect2(22, y, size.x - 44, 44)
			var res := String(h.result)
			var col: Color = {"win": Neon.GREEN, "loss": Color(1, 0.4, 0.35)}.get(res, Color(0.8, 0.85, 0.95))
			CompUI.rrect(self, r, 12, Color(0.05, 0.07, 0.13, 0.88), Color(col, 0.5), 2)
			var mi: Dictionary = CompData.MODE_INFO.get(String(h.mode), {"short": h.mode})
			var label: String = {"win": "VICTORIA", "loss": "DERROTA", "draw": "EMPATE"}.get(res, res)
			if h.get("abandon", false):
				label = "ABANDONO"
			CompUI.txt(self, r.position + Vector2(16, 29), label, 17, col, HORIZONTAL_ALIGNMENT_LEFT, 130, 3)
			CompUI.txt(self, r.position + Vector2(150, 29), "%s · %s" % [mi.short, CompData.TIERS[clampi(int(h.tier), 0, 2)].name], 16, Color(1, 1, 1, 0.85))
			CompUI.txt(self, r.position + Vector2(360, 29), "vs %s (%d)" % [String(h.opp), int(h.opp_cups)], 16, Color(1, 1, 1, 0.75))
			var sc := ""
			if String(h.mode) == "race":
				sc = "%s – %s" % [CompModes.Race.fmt(float(h.my)) if float(h.my) > 0 else "—", CompModes.Race.fmt(float(h.opp_score)) if float(h.opp_score) > 0 else "—"]
			elif String(h.mode) == "flip":
				sc = "%.1f – %.1f" % [float(h.my), float(h.opp_score)]
			else:
				sc = "%d – %d" % [int(h.my), int(h.opp_score)]
			CompUI.txt(self, r.position + Vector2(640, 29), sc, 16, Color(1, 1, 1, 0.85))
			CompUI.txt(self, r.position + Vector2(0, 29), "%+d  →  %d" % [int(h.delta), int(h.cups)], 17, col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 16, 3)
			y += 50
