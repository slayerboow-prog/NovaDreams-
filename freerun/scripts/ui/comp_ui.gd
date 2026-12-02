class_name CompUI
extends Control
## Interfaz de PROFECT ARENA (CUP SYSTEM): pantalla competitiva, búsqueda de rival, presentación
## VS, cuenta atrás, marcador en partida, resultados, camino de ligas, recompensas e historial.
## Todo con la identidad de ArenaStyle y con entradas animadas (nada aparece de golpe).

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
	hub.show_screen()
	hub.refresh()
	game.ui.main_menu.visible = false

func close_hub() -> void:
	close_all()
	game.ui.main_menu.visible = game.in_menu
	closed.emit()

func open_rewards() -> void:
	close_all()
	rewards.show_screen()
	rewards.refresh()

func open_history() -> void:
	close_all()
	history.show_screen()
	history.refresh()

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

## Curva de entrada: 0 → 1 entre `delay` y `delay + dur` (ease out)
static func ease_in(t: float, delay: float, dur := 0.35) -> float:
	var k := clampf((t - delay) / dur, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)

static func back_out(k: float) -> float:
	var c1 := 1.70158
	return 1.0 + (c1 + 1.0) * pow(k - 1.0, 3.0) + c1 * pow(k - 1.0, 2.0)

## Datos que se muestran de cada modo
const FACTS := {
	"flip": [["tower", "Torres gemelas de 4 m"], ["target", "Diana de recepción"], ["timer", "3 rondas · 20 s cada una"]],
	"race": [["gates", "Checkpoints obligatorios"], ["route", "Varias rutas posibles"], ["flag", "Gana el tiempo real"]],
	"freestyle": [["timer", "60 segundos exactos"], ["combo", "Combos y variedad"], ["repeat", "Repetir puntúa menos"]],
}
const TAGLINE := {"flip": "LA MEJOR NOTA GANA", "race": "EL PRIMERO EN META GANA", "freestyle": "60 SEGUNDOS · TODO VALE"}

static func venue(mode: String, tier: int) -> String:
	match mode:
		"flip": return ["Playa", "Césped", "Asfalto"][tier]
		"race": return ["Sprint", "Slalom", "Línea alta"][tier]
	return "Foso"


# ------------------------------------------------------------------ botón

class Btn:
	extends Control
	signal pressed
	var text := ""
	var sub := ""
	var icon := ""
	var col := Color(0.25, 0.65, 1.0)
	var style := "primary"                 # primary · accent · ghost
	var font_size := 22
	var sub_size := 0
	var down := false
	var hover := false
	var enabled := true
	var selected := false
	var t := 0.0
	var _press_t := 1.0

	func _init(t_ := "", c := Color(0.25, 0.65, 1.0), fs := 22, st := "accent") -> void:
		text = t_
		col = c
		font_size = fs
		style = st
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			hover = true
			queue_redraw())
		mouse_exited.connect(func():
			hover = false
			down = false
			queue_redraw())

	func _process(dt: float) -> void:
		if not is_visible_in_tree():
			return
		t += dt
		_press_t = minf(_press_t + dt * 5.0, 1.0)
		if style == "primary" or _press_t < 1.0 or selected:
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if not enabled:
			return
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
			if e.pressed:
				down = true
			elif down:
				down = false
				if Rect2(Vector2.ZERO, size).has_point(e.position):
					_press_t = 0.0
					pressed.emit()
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var sc := 0.965 if down else (1.0 - 0.03 * sin(_press_t * PI))
		draw_set_transform(size * 0.5 * (1.0 - sc), 0.0, Vector2.ONE * sc)
		var r := Rect2(Vector2.ZERO, size)
		var k := minf(size.y * 0.32, 18.0)
		var pts := ArenaStyle.skew(r, k)
		var c := col if enabled else Color(0.35, 0.38, 0.46)
		ArenaStyle.shadow(self, pts, 0.8, 6.0)
		match style:
			"primary":
				ArenaStyle.vgrad(self, pts, c.lightened(0.28), c.darkened(0.28))
				ArenaStyle.vgrad(self, ArenaStyle.skew(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.48)), k * 0.48), Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.04))
				# destello que barre el botón cada pocos segundos
				var sx := fmod(t * 0.45, 2.4) - 0.4
				if sx > 0.0 and sx < 1.0:
					var x := sx * size.x
					var band := ArenaStyle.skew(Rect2(Vector2(x, 0), Vector2(size.y * 0.5, size.y)), size.y * 0.6)
					var clipped := Geometry2D.intersect_polygons(band, pts)
					for poly in clipped:
						draw_colored_polygon(poly, Color(1, 1, 1, 0.22))
				ArenaStyle.outline(self, pts, Color(1, 1, 1, 0.55), 1.5)
			"accent":
				var lit := 1.0 if (selected or hover) else 0.0
				ArenaStyle.vgrad(self, pts, c.darkened(0.25 - 0.2 * lit), c.darkened(0.6))
				ArenaStyle.vgrad(self, ArenaStyle.skew(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), k * 0.5), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0))
				ArenaStyle.outline(self, pts, Color(c.lightened(0.4), 0.6 + 0.4 * lit), 1.5 + lit)
			_:
				var lit2 := 1.0 if hover else 0.0
				ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI, 0.92), Color(ArenaStyle.PANEL, 0.92))
				ArenaStyle.outline(self, pts, Color(c, 0.45 + 0.4 * lit2), 1.5)
		if selected:
			var g := ArenaStyle.skew(r.grow(3), k + 1)
			ArenaStyle.outline(self, g, Color(1, 1, 1, 0.75 + 0.25 * sin(t * 5.0)), 2.5)
		var tc := ArenaStyle.TEXT if style != "primary" else Color("1b1205")
		var x0 := 0.0
		var tw := ArenaStyle.text_w(text, "head", font_size)
		if icon != "":
			var isz := font_size * 0.95
			var total := isz + 10 + tw
			var ix := (size.x - total) * 0.5 + isz * 0.5
			ArenaStyle.icon(self, icon, Vector2(ix, size.y * 0.5 - (font_size * 0.32 if sub != "" else 0.0)), isz, tc if style == "primary" else col.lightened(0.35))
			x0 = isz + 10
		var y := size.y * 0.5 + font_size * 0.34 - (font_size * 0.36 if sub != "" else 0.0)
		ArenaStyle.text(self, Vector2(x0 * 0.5, y), text, "head", font_size, tc, HORIZONTAL_ALIGNMENT_CENTER, size.x, style != "primary")
		if sub != "":
			var sc2 := Color(tc, 0.8) if style == "primary" else ArenaStyle.MUTED
			var ss := sub_size if sub_size > 0 else int(font_size * 0.6)
			ArenaStyle.text(self, Vector2(0, y + font_size * 0.6 + ss * 0.85), sub, "label", ss, sc2, HORIZONTAL_ALIGNMENT_CENTER, size.x, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func make_btn(parent: Control, t: String, c: Color, fs: int, cb: Callable, st := "accent", ic := "") -> Btn:
	var b := Btn.new(t, c, fs, st)
	b.icon = ic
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

	func show_screen() -> void:
		t = 0.0
		visible = true
		layout()
		queue_redraw()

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
			queue_redraw()

	func tick(_dt: float) -> void:
		pass

	func tint() -> Color:
		return ArenaStyle.mode_color(ui.sel_mode) if ui else ArenaStyle.GOLD

	## Cabecera común: marca PROFECT ARENA + título de la pantalla
	func header(title: String) -> void:
		var a := CompUI.ease_in(t, 0.0, 0.4)
		var x := 28.0 - 30.0 * (1.0 - a)
		ArenaStyle.caps(self, Vector2(x, 38), "PROFECT", 14, Color(ArenaStyle.MUTED, a), 4.0)
		ArenaStyle.text(self, Vector2(x, 74), "ARENA", "display", 38, Color(ArenaStyle.TEXT, a))
		var aw := ArenaStyle.text_w("ARENA", "display", 38)
		var bar := ArenaStyle.skew(Rect2(Vector2(x + aw + 12, 50), Vector2(10, 24)), 6)
		draw_colored_polygon(bar, Color(tint(), a))
		ArenaStyle.text(self, Vector2(x + aw + 32, 74), title, "head", 26, Color(ArenaStyle.TEXT, 0.85 * a))

	func place_back(b: Control) -> void:
		b.size = Vector2(132, 48)
		b.position = Vector2(size.x - 28 - 132, 26)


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
	var prof: Rect2
	var season_r: Rect2
	var _sel_anim := {}                     # modo -> 0..1 (resalte animado de la tarjeta elegida)
	var _shown_cups := 0.0

	func _ready() -> void:
		play = CompUI.make_btn(self, "COMPETIR", ArenaStyle.GOLD, 32, func(): ui.start_search(), "primary", "bolt")
		b_rewards = CompUI.make_btn(self, "RECOMPENSAS", ArenaStyle.GOLD, 19, func(): ui.open_rewards(), "ghost", "rewards")
		b_history = CompUI.make_btn(self, "HISTORIAL", Color("8fb4ff"), 19, func(): ui.open_history(), "ghost", "history")
		b_back = CompUI.make_btn(self, "VOLVER", Color("8fb4ff"), 18, func(): ui.close_hub(), "ghost", "back")
		for m in CompData.MODES:
			var mb := CompUI.make_btn(self, "", Color(0, 0, 0, 0), 1, func():
				ui.sel_mode = m
				refresh(), "ghost")
			mb.modulate.a = 0.0                # zona táctil invisible sobre la tarjeta
			mode_btns[m] = mb
			_sel_anim[m] = 0.0
			for k in 3:
				var tk: int = k
				var tb := CompUI.make_btn(self, CompData.TIERS[k].name, CompData.TIERS[k].color, 17, func():
					ui.sel_mode = m
					ui.sel_tier = tk
					refresh(), "accent")
				tier_btns.append([m, k, tb])

	func show_screen() -> void:
		super.show_screen()
		_shown_cups = maxf(0.0, Cups.cups - 120.0)

	func refresh() -> void:
		layout()
		for e in tier_btns:
			var tb: Btn = e[2]
			var td: Dictionary = CompData.TIERS[e[1]]
			tb.selected = e[0] == ui.sel_mode and e[1] == ui.sel_tier
			tb.sub = "+%d / −%d" % [int(td.win), int(td.loss)]
			tb.modulate.a = 1.0 if e[0] == ui.sel_mode else 0.7
			tb.queue_redraw()
		var mi: Dictionary = CompData.MODE_INFO[ui.sel_mode]
		var td2: Dictionary = CompData.TIERS[ui.sel_tier]
		play.sub = "%s  ·  %s  ·  %s" % [mi.title, td2.name, CompUI.venue(ui.sel_mode, ui.sel_tier).to_upper()]
		play.queue_redraw()

	func layout() -> void:
		if play == null:
			return
		var m := 28.0
		var top := 104.0
		var bottom := size.y - 112.0
		var lw := clampf(size.x * 0.28, 336.0, 410.0)
		prof = Rect2(m, top, lw, 300)
		season_r = Rect2(m, top + 314, lw, bottom - (top + 314))
		var bx := m + lw + 20.0
		var bw := size.x - bx - m
		var gap := 16.0
		var cw := (bw - 2 * gap) / 3.0
		cards.clear()
		for i in 3:
			var r := Rect2(bx + i * (cw + gap), top, cw, bottom - top)
			cards.append(r)
			var mode: String = CompData.MODES[i]
			var mb: Btn = mode_btns[mode]
			mb.position = r.position
			mb.size = Vector2(r.size.x, r.size.y - 96)
			for e in tier_btns:
				if e[0] == mode:
					var tb: Btn = e[2]
					var tw := (cw - 28.0) / 3.0 - 4.0
					tb.position = Vector2(r.position.x + 14 + int(e[1]) * (tw + 6.0), r.end.y - 80)
					tb.size = Vector2(tw, 64)
					tb.font_size = 18 if tw > 84 else 16
					tb.sub_size = 14 if tw > 84 else 13
		play.size = Vector2(minf(420.0, bw * 0.45), 72)
		play.position = Vector2(size.x - m - play.size.x, size.y - 22 - 72)
		b_rewards.size = Vector2(206, 56)
		b_rewards.position = Vector2(m, size.y - 22 - 64)
		b_history.size = Vector2(186, 56)
		b_history.position = Vector2(m + 218, size.y - 22 - 64)
		place_back(b_back)

	func tick(dt: float) -> void:
		for mo in _sel_anim:
			_sel_anim[mo] = move_toward(float(_sel_anim[mo]), 1.0 if mo == ui.sel_mode else 0.0, dt * 5.0)
		_shown_cups = move_toward(_shown_cups, float(Cups.cups), 120.0 * dt * 1.6)

	func _draw() -> void:
		ArenaStyle.backdrop(self, size, t, tint())
		header("CUP SYSTEM")
		_draw_status_pill()
		_draw_profile()
		_draw_season()
		for i in 3:
			_draw_mode_card(i)

	func _draw_status_pill() -> void:
		var txt := ""
		var col := ArenaStyle.WIN
		if Online.connected:
			txt = "ONLINE  ·  %s" % String(Online.profile.get("name", Cups.player_name))
		elif Online.busy:
			txt = "CONECTANDO…"
			col = ArenaStyle.GOLD
		else:
			txt = "SIN CONEXIÓN  ·  RIVALES DEL JUEGO"
			col = Color("ff9f43")
		var w := ArenaStyle.text_w(txt, "label", 15) + 58
		var r := Rect2(size.x - 28 - 132 - 16 - w, 30, w, 40)
		var pts := ArenaStyle.skew(r, 12)
		ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI, 0.9), Color(ArenaStyle.PANEL, 0.9))
		ArenaStyle.outline(self, pts, Color(col, 0.45), 1.5)
		var dc := r.position + Vector2(26, 20)
		draw_circle(dc, 9 + 3 * absf(sin(t * 2.0)), Color(col, 0.18))
		ArenaStyle.icon(self, "globe", dc, 16, col)
		ArenaStyle.text(self, r.position + Vector2(42, 26), txt, "label", 15, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, false)

	func _draw_profile() -> void:
		var a := CompUI.ease_in(t, 0.05)
		var r := Rect2(prof.position - Vector2(30 * (1.0 - a), 0), prof.size)
		var col := CompData.league_color(Cups.cups)
		ArenaStyle.panel(self, r, col, 18)
		ArenaStyle.badge(self, r.position + Vector2(84, 108), 138, Cups.cups, t)
		var x := r.position.x + 168
		ArenaStyle.text(self, Vector2(x, r.position.y + 40), Cups.player_name, "bodyb", 16, ArenaStyle.MUTED)
		var title := Cups.equipped_title()
		if title != "":
			ArenaStyle.text(self, Vector2(x, r.position.y + 62), title, "cond", 15, Color(ArenaStyle.GOLD, 0.85), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 180, false)
		ArenaStyle.text(self, Vector2(x, r.position.y + 100), Cups.league_name(), "display", 32, col.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 176)
		ArenaStyle.trophy(self, Vector2(x + 18, r.position.y + 136), 34)
		ArenaStyle.text(self, Vector2(x + 44, r.position.y + 156), str(int(round(_shown_cups))), "display", 50, ArenaStyle.TEXT)
		var pr := CompData.league_progress(Cups.cups)
		var br := Rect2(r.position.x + 22, r.position.y + 196, r.size.x - 44, 14)
		ArenaStyle.progress(self, br, float(pr[0]) * CompUI.ease_in(t, 0.3, 0.8), col, 0, t)
		var nxt := "LIGA MÁXIMA" if String(pr[2]) == "" else "%d COPAS PARA %s" % [int(pr[1]), String(pr[2])]
		ArenaStyle.caps(self, Vector2(br.position.x, br.end.y + 22), nxt, 13, ArenaStyle.TEXT, 1.2)
		ArenaStyle.caps(self, Vector2(br.position.x, br.end.y + 22), "RÉCORD %d" % Cups.best_cups, 13, ArenaStyle.MUTED, 1.2, HORIZONTAL_ALIGNMENT_RIGHT, br.size.x)
		var stats := [["VICTORIAS", str(Cups.wins()), ArenaStyle.WIN], ["DERROTAS", str(Cups.losses()), ArenaStyle.LOSS],
			["EMPATES", str(Cups.draws()), Color("c9d3ee")], ["% VICT.", "%d" % int(round(Cups.win_rate() * 100)), ArenaStyle.ME],
			["RACHA", ("+%d" % Cups.streak) if Cups.streak > 0 else str(Cups.streak), ArenaStyle.GOLD]]
		var sw := (r.size.x - 44 - 4 * 6) / stats.size()
		for k in stats.size():
			var tr := Rect2(r.position.x + 22 + k * (sw + 6), r.position.y + 238, sw, 50)
			var tp := ArenaStyle.chamfer(tr, 8)
			draw_colored_polygon(tp, Color(0, 0, 0, 0.32))
			ArenaStyle.outline(self, tp, Color(stats[k][2], 0.25), 1.0)
			ArenaStyle.text(self, Vector2(tr.position.x, tr.position.y + 28), String(stats[k][1]), "display", 25, stats[k][2], HORIZONTAL_ALIGNMENT_CENTER, sw)
			ArenaStyle.caps(self, Vector2(tr.position.x, tr.position.y + 44), String(stats[k][0]), 9, ArenaStyle.DIM, 0.8, HORIZONTAL_ALIGNMENT_CENTER, sw)

	func _draw_season() -> void:
		var a := CompUI.ease_in(t, 0.12)
		var r := Rect2(season_r.position - Vector2(30 * (1.0 - a), 0), season_r.size)
		var pc := Color("a970ff")
		ArenaStyle.panel(self, r, pc, 16)
		ArenaStyle.caps(self, r.position + Vector2(22, 30), "TEMPORADA", 12, ArenaStyle.MUTED, 2.0)
		ArenaStyle.text(self, r.position + Vector2(22, 68), "T%d" % Cups.season, "display", 40, ArenaStyle.TEXT)
		# anillo de días restantes
		var rc := r.position + Vector2(r.size.x - 58, 54)
		var f := Cups.season_progress()
		draw_arc(rc, 30, 0, TAU, 40, Color(1, 1, 1, 0.08), 6, true)
		draw_arc(rc, 30, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - f) * CompUI.ease_in(t, 0.3, 0.8), 40, pc, 6, true)
		ArenaStyle.text(self, rc + Vector2(-30, 8), str(ceili(Cups.season_days_left())), "display", 24, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 60)
		ArenaStyle.caps(self, rc + Vector2(-30, 48), "DÍAS", 10, ArenaStyle.DIM, 1.5, HORIZONTAL_ALIGNMENT_CENTER, 60)
		# camino de familias de liga con la posición actual
		var ty := r.position.y + 112
		var x0 := r.position.x + 30
		var x1 := r.end.x - 30
		draw_line(Vector2(x0, ty), Vector2(x1, ty), Color(1, 1, 1, 0.12), 3)
		var fam := CompData.league_family(Cups.season_best)
		var cur := CompData.league_family(Cups.cups)
		for k in 7:
			var x := lerpf(x0, x1, k / 6.0)
			var fc: Color = CompData.LEAGUES[mini(k * 3, 16)][2]
			if k <= cur and k > 0:
				draw_line(Vector2(lerpf(x0, x1, (k - 1) / 6.0), ty), Vector2(x, ty), Color(fc, 0.9), 3)
			draw_circle(Vector2(x, ty), 8 if k == cur else 6, Color(fc, 1.0 if k <= fam else 0.3))
			if k == cur:
				draw_arc(Vector2(x, ty), 12 + 2 * sin(t * 4.0), 0, TAU, 24, Color(fc, 0.6), 2, true)
		if r.size.y > 150:
			var fcol: Color = CompData.LEAGUES[mini(fam * 3, 16)][2]
			ArenaStyle.reward_icon(self, "emblem", r.position + Vector2(44, r.size.y - 40), 42, fcol)
			ArenaStyle.caps(self, r.position + Vector2(78, r.size.y - 48), "PREMIO DE TEMPORADA", 11, ArenaStyle.DIM, 1.4)
			ArenaStyle.text(self, r.position + Vector2(78, r.size.y - 24), "Emblema %s · T%d" % [CompData.FAMILIES[fam], Cups.season], "head", 19, ArenaStyle.TEXT)

	func _draw_mode_card(i: int) -> void:
		var r0: Rect2 = cards[i]
		var mode: String = CompData.MODES[i]
		var mi: Dictionary = CompData.MODE_INFO[mode]
		var col := ArenaStyle.mode_color(mode)
		var sa := float(_sel_anim[mode])
		var a := CompUI.ease_in(t, 0.1 + i * 0.07, 0.45)
		var r := Rect2(r0.position + Vector2(0, 40 * (1.0 - a) - 6 * sa), r0.size)
		var c := 20.0
		var pts := ArenaStyle.chamfer(r, c)
		ArenaStyle.shadow(self, pts, 1.0 + sa * 0.6, 10 + 6 * sa)
		if sa > 0.01:
			ArenaStyle.halo(self, r.get_center(), r.size.y * 0.5, col, 0.35 * sa)
		ArenaStyle.vgrad(self, pts, ArenaStyle.PANEL_HI.lerp(col.darkened(0.55), 0.25 + 0.2 * sa), ArenaStyle.PANEL.darkened(0.3))
		# cabecera con el color del modo y franjas diagonales
		var hh := minf(190.0, r.size.y * 0.36)
		var hr := Rect2(r.position, Vector2(r.size.x, hh))
		var hp := PackedVector2Array([hr.position, Vector2(hr.end.x - c, hr.position.y), Vector2(hr.end.x, hr.position.y + c), hr.end, Vector2(hr.position.x, hr.end.y)])
		ArenaStyle.vgrad(self, hp, Color(col, 0.55 + 0.25 * sa), Color(col.darkened(0.6), 0.25))
		var sx := 0.0
		while sx < hr.size.x + hh:
			var stripe := PackedVector2Array([hr.position + Vector2(sx, 0), hr.position + Vector2(sx + 14, 0),
				hr.position + Vector2(sx + 14 - hh, hh), hr.position + Vector2(sx - hh, hh)])
			for poly in Geometry2D.intersect_polygons(stripe, hp):
				draw_colored_polygon(poly, Color(1, 1, 1, 0.045))
			sx += 34
		draw_line(hr.position + Vector2(0, hh), hr.position + Vector2(hr.size.x, hh), Color(col.lightened(0.3), 0.6), 2)
		ArenaStyle.mode_emblem(self, mode, hr.position + Vector2(hr.size.x * 0.5, hh * 0.5 + 2), minf(116.0, hh * 0.62) * (1.0 + 0.04 * sa * sin(t * 3.0)), t * (1.0 + sa), 0.6 + 0.4 * sa)
		ArenaStyle.caps(self, hr.position + Vector2(16, 26), "MODO %d" % (i + 1), 11, Color(1, 1, 1, 0.7), 2.0)
		var fs := 32 if r.size.x > 280 else 28
		var ty := r.position.y + hh + 42
		ArenaStyle.text(self, Vector2(r.position.x, ty), String(mi.title), "display", fs, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		ArenaStyle.caps(self, Vector2(r.position.x, ty + 24), String(CompUI.TAGLINE[mode]), 12, col.lightened(0.35), 2.0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var facts: Array = CompUI.FACTS[mode]
		var fy0 := ty + 60
		for k in facts.size():
			var fy := fy0 + k * 32
			var ic := Vector2(r.position.x + 32, fy - 5)
			draw_circle(ic, 13, Color(col, 0.14))
			ArenaStyle.icon(self, String(facts[k][0]), ic, 16, col.lightened(0.3))
			ArenaStyle.text(self, Vector2(r.position.x + 54, fy + 1), String(facts[k][1]), "body", 15, Color(ArenaStyle.TEXT, 0.9), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 64, false)
		var st: Dictionary = Cups.stats.get(mode, {})
		var rec := "%dV  %dD  %dE" % [int(st.get("w", 0)), int(st.get("l", 0)), int(st.get("d", 0))]
		var ly := r.end.y - 96
		if ly - (fy0 + facts.size() * 32) > 0:
			draw_line(Vector2(r.position.x + 18, ly - 22), Vector2(r.end.x - 18, ly - 22), Color(1, 1, 1, 0.07), 1)
			ArenaStyle.caps(self, Vector2(r.position.x + 18, ly - 4), rec, 12, ArenaStyle.MUTED, 1.5)
			var best := float(st.get("best", 0.0))
			if best > 0.0:
				var bs := ("%.1f" % best) if mode == "flip" else (CompModes.Race.fmt(best) if mode == "race" else str(int(best)))
				ArenaStyle.caps(self, Vector2(r.position.x + 18, ly - 4), "MEJOR " + bs, 12, ArenaStyle.GOLD, 1.5, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 36)
		ArenaStyle.outline(self, pts, Color(col, 0.25 + 0.65 * sa), 1.5 + 1.5 * sa)
		if sa > 0.01:
			# punto de luz que recorre el borde de la tarjeta elegida
			var p := _perimeter_point(pts, fmod(t * 0.22, 1.0))
			ArenaStyle.halo(self, p, 22, col.lightened(0.4), sa)
			draw_circle(p, 3, Color(1, 1, 1, 0.9 * sa))

	func _perimeter_point(pts: PackedVector2Array, f: float) -> Vector2:
		var total := 0.0
		for k in pts.size():
			total += pts[k].distance_to(pts[(k + 1) % pts.size()])
		var d := f * total
		for k in pts.size():
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			var l := a.distance_to(b)
			if d <= l:
				return a.lerp(b, d / maxf(l, 0.001))
			d -= l
		return pts[0]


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
	const VS_TIME := 3.6
	var online_try := false
	var status_line := ""
	var start_at := 0.0                     # partida online: hora del servidor (ms) a la que empieza
	var token := 0
	const ONLINE_WAIT := 15.0
	const TIPS := ["En el asfalto una caída cuesta 2,5 puntos: arriesga solo si lo tienes.",
		"En carrera, los checkpoints van en orden: un atajo que se salta uno no cuenta.",
		"En la batalla, cada repetición del mismo truco vale menos. Varía.",
		"Caer en el centro de la diana suma hasta 1,5 puntos de precisión.",
		"Ganar a un rival con más copas da más copas.",
		"Salir de una partida empezada cuenta como derrota."]

	func _ready() -> void:
		cancel = CompUI.make_btn(self, "CANCELAR", ArenaStyle.LOSS, 18, func():
			token += 1
			if online_try and Online.connected:
				Online.cancel_queue()
			visible = false
			ui.open_hub(), "ghost", "back")

	func tint() -> Color:
		return ArenaStyle.mode_color(mode)

	func begin(m: String, ti: int, preset: Dictionary) -> void:
		mode = m
		tier = ti
		rng.randomize()
		opp = preset if not bool(preset.get("online", false)) else {}
		stage = 0
		vs_t = 0.0
		start_at = 0.0
		token += 1
		online_try = Online.connected and opp.is_empty()
		found_at = 9999.0 if online_try else (rng.randf_range(1.8, 3.6) if opp.is_empty() else 0.8)
		status_line = "Buscando jugadores online…" if online_try else ""
		show_screen()
		cancel.visible = true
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
			status_line = "Buscando jugadores online  ·  copas ±%d" % int(d.get("window", 60))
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
			cancel.size = Vector2(210, 54)
			cancel.position = Vector2(size.x * 0.5 - 105, size.y - 96)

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

	func _draw() -> void:
		if stage == 0:
			_draw_searching()
		else:
			_draw_vs()

	func _draw_searching() -> void:
		var col := tint()
		ArenaStyle.backdrop(self, size, t, col)
		header("EMPAREJAMIENTO")
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var mi: Dictionary = CompData.MODE_INFO[mode]
		# radar: anillos, barrido y puntos que aparecen
		var R := minf(170.0, size.y * 0.24)
		for k in 4:
			var rr := R * (0.38 + k * 0.207)
			draw_arc(c, rr, 0, TAU, 64, Color(col, 0.12 + 0.04 * (3 - k)), 1.5, true)
		var sweep := t * 2.2
		for k in 18:
			var a0 := sweep - k * 0.045
			var pts := PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * R, c + Vector2(cos(a0 - 0.05), sin(a0 - 0.05)) * R])
			draw_colored_polygon(pts, Color(col, 0.16 * (1.0 - k / 18.0)))
		ArenaStyle.glow_line(self, c, c + Vector2(cos(sweep), sin(sweep)) * R, col, 0.8, 2.0)
		for k in 7:
			var ang := fmod(k * 2.39996, TAU)
			var dist := R * (0.45 + fmod(k * 0.21, 0.5))
			var since := fmod(sweep - ang + TAU * 4.0, TAU)
			var fade := clampf(1.0 - since / 2.5, 0.0, 1.0)
			if fade > 0.0:
				var p := c + Vector2(cos(ang), sin(ang)) * dist
				draw_circle(p, 4.0 + 3.0 * fade, Color(col.lightened(0.4), 0.8 * fade))
				draw_arc(p, 8.0 + 10.0 * (1.0 - fade), 0, TAU, 16, Color(col, 0.5 * fade), 1.5, true)
		ArenaStyle.badge(self, c, R * 0.52, Cups.cups, t)
		var a := CompUI.ease_in(t, 0.1)
		ArenaStyle.text(self, Vector2(0, c.y - R - 50), "BUSCANDO RIVAL", "display", 50, Color(ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var dots := ".".repeat(1 + int(t * 2.5) % 3)
		ArenaStyle.caps(self, Vector2(0, c.y - R - 20), "%s  ·  %s  ·  %s%s" % [String(mi.title), CompData.TIERS[tier].name, CompUI.venue(mode, tier).to_upper(), dots], 14, col.lightened(0.3), 2.0, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		# chip con tiempo y rango de copas
		var info := "%d:%02d   ·   COPAS %d ± %d" % [int(t) / 60, int(t) % 60, Cups.cups, 40 if Cups.cups < 100 else 80]
		var iw := ArenaStyle.text_w(info, "head", 20) + 48
		var ir := Rect2(size.x * 0.5 - iw * 0.5, c.y + R + 18, iw, 40)
		var ip := ArenaStyle.skew(ir, 12)
		ArenaStyle.vgrad(self, ip, Color(ArenaStyle.PANEL_HI, 0.92), Color(ArenaStyle.PANEL, 0.92))
		ArenaStyle.outline(self, ip, Color(col, 0.4), 1.5)
		ArenaStyle.text(self, Vector2(ir.position.x, ir.position.y + 28), info, "head", 20, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, iw, false)
		if status_line != "":
			ArenaStyle.text(self, Vector2(0, ir.end.y + 26), status_line, "label", 16, ArenaStyle.ME, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var tip: String = TIPS[int(t / 4.0) % TIPS.size()]
		ArenaStyle.caps(self, Vector2(28, size.y - 52), "CONSEJO", 11, col.lightened(0.3), 2.5)
		ArenaStyle.text(self, Vector2(28, size.y - 30), tip, "body", 15, ArenaStyle.MUTED, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5 - 160, false)

	func _draw_vs() -> void:
		var col := tint()
		var full := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		ArenaStyle.vgrad(self, full, Color(ArenaStyle.BG2, 0.97), Color(ArenaStyle.BG, 0.97))
		var k := CompUI.ease_in(vs_t, 0.0, 0.45)
		var mid := size.x * 0.5
		var sk := size.y * 0.18
		var off := size.x * 0.5 * (1.0 - k)
		# mitades: tú (cian) y rival (rojo), entran desde los lados
		var lpoly := PackedVector2Array([Vector2(-off, 0), Vector2(mid + sk - off, 0), Vector2(mid - sk - off, size.y), Vector2(-off, size.y)])
		var rpoly := PackedVector2Array([Vector2(mid + sk + off, 0), Vector2(size.x + off, 0), Vector2(size.x + off, size.y), Vector2(mid - sk + off, size.y)])
		ArenaStyle.hgrad(self, lpoly, Color(ArenaStyle.ME, 0.03), Color(ArenaStyle.ME, 0.24))
		ArenaStyle.hgrad(self, rpoly, Color(ArenaStyle.RIVAL, 0.24), Color(ArenaStyle.RIVAL, 0.03))
		var gx := 0.0
		while gx < size.x + size.y:
			draw_line(Vector2(gx, 0), Vector2(gx - size.y, size.y), Color(1, 1, 1, 0.015), 1.0)
			gx += 40.0
		var flash := maxf(0.0, 1.0 - (vs_t - 0.4) * 2.0)
		ArenaStyle.glow_line(self, Vector2(mid + sk, 0), Vector2(mid - sk, size.y), Color.WHITE, 0.6 + flash, 3.0)
		var mi: Dictionary = CompData.MODE_INFO[mode]
		var lx := lerpf(-400.0, 0.0, CompUI.ease_in(vs_t, 0.1, 0.5))
		var rx := lerpf(400.0, 0.0, CompUI.ease_in(vs_t, 0.18, 0.5))
		var cy := size.y * 0.5
		_side(Vector2(size.x * 0.25 + lx, cy), Cups.player_name, Cups.cups, Cups.equipped_title(), ArenaStyle.ME, "TÚ")
		_side(Vector2(size.x * 0.75 + rx, cy), String(opp.name), int(opp.cups), String(opp.get("title", "")), ArenaStyle.RIVAL, "RIVAL")
		# VS con golpe
		var vk := CompUI.ease_in(vs_t, 0.35, 0.3)
		if vk > 0.0:
			var vs_s := 1.0 + 1.2 * (1.0 - CompUI.back_out(vk))
			var vc := Vector2(mid, cy - 10)
			for j in 12:
				var ang := j * TAU / 12.0 + vs_t * 0.4
				var l1 := 90.0 + 70.0 * flash
				draw_line(vc + Vector2(cos(ang), sin(ang)) * 70.0, vc + Vector2(cos(ang), sin(ang)) * l1, Color(1, 1, 1, 0.22 * vk), 3, true)
			ArenaStyle.halo(self, vc, 90, col, vk)
			draw_set_transform(vc * (1.0 - vs_s), 0.0, Vector2.ONE * vs_s)
			ArenaStyle.text(self, Vector2(mid - 150, vc.y + 36), "VS", "display", 104, Color(ArenaStyle.TEXT, vk), HORIZONTAL_ALIGNMENT_CENTER, 300)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# cabecera: modo y lugar
		var ta := CompUI.ease_in(vs_t, 0.2)
		var chip := "%s  ·  %s  ·  %s" % [String(mi.title), CompData.TIERS[tier].name, CompUI.venue(mode, tier).to_upper()]
		var cw := ArenaStyle.text_w(chip, "head", 22) + 90
		var cr := Rect2(mid - cw * 0.5, 28 - 20 * (1.0 - ta), cw, 50)
		var cp := ArenaStyle.skew(cr, 14)
		ArenaStyle.shadow(self, cp, ta)
		ArenaStyle.vgrad(self, cp, Color(col, 0.9 * ta), Color(col.darkened(0.5), 0.9 * ta))
		ArenaStyle.mode_emblem(self, mode, cr.position + Vector2(40, 25), 40, vs_t, 0.4)
		ArenaStyle.text(self, Vector2(cr.position.x + 60, cr.position.y + 34), chip, "head", 22, Color(ArenaStyle.TEXT, ta), HORIZONTAL_ALIGNMENT_CENTER, cw - 76)
		# copas en juego
		var win := Cups.delta_for("win", tier, Cups.cups, int(opp.cups))
		var loss := Cups.delta_for("loss", tier, Cups.cups, int(opp.cups))
		var ba := CompUI.ease_in(vs_t, 0.6)
		var bw := 560.0
		var br := Rect2(mid - bw * 0.5, size.y - 120 + 20 * (1.0 - ba), bw, 58)
		var bp := ArenaStyle.chamfer(br, 14)
		ArenaStyle.shadow(self, bp, ba)
		ArenaStyle.vgrad(self, bp, Color(ArenaStyle.PANEL_HI, 0.95 * ba), Color(ArenaStyle.PANEL, 0.95 * ba))
		ArenaStyle.outline(self, bp, Color(ArenaStyle.GOLD, 0.4 * ba), 1.5)
		ArenaStyle.trophy(self, br.position + Vector2(34, 29), 30)
		ArenaStyle.caps(self, br.position + Vector2(62, 25), "EN JUEGO", 11, Color(ArenaStyle.MUTED, ba), 2.0)
		ArenaStyle.text(self, br.position + Vector2(62, 47), "VICTORIA", "label", 17, Color(ArenaStyle.TEXT, ba))
		ArenaStyle.text(self, br.position + Vector2(142, 48), "%+d" % win, "display", 28, Color(ArenaStyle.WIN, ba))
		ArenaStyle.text(self, br.position + Vector2(262, 47), "DERROTA", "label", 17, Color(ArenaStyle.TEXT, ba))
		ArenaStyle.text(self, br.position + Vector2(338, 48), "%d" % loss, "display", 28, Color(ArenaStyle.LOSS, ba))
		var left := VS_TIME - vs_t
		if start_at > 0.0:
			left = (start_at - Online.server_now_ms()) / 1000.0
		draw_line(br.position + Vector2(bw - 110, 12), br.position + Vector2(bw - 110, 46), Color(1, 1, 1, 0.1 * ba), 1)
		ArenaStyle.caps(self, br.position + Vector2(bw - 100, 25), "EMPIEZA", 10, Color(ArenaStyle.MUTED, ba), 1.5)
		ArenaStyle.text(self, br.position + Vector2(0, 49), "%d" % maxi(ceili(left), 0), "display", 32, Color(ArenaStyle.TEXT, ba), HORIZONTAL_ALIGNMENT_RIGHT, bw - 24)
		var kind := "JUGADOR ONLINE" if bool(opp.get("online", false)) else ("RIVAL DEL JUEGO  ·  COPAS VALIDADAS EN EL SERVIDOR" if opp.has("match_id") else "RIVAL DEL JUEGO")
		ArenaStyle.caps(self, Vector2(0, size.y - 36), kind, 12, Color(ArenaStyle.ME if bool(opp.get("online", false)) else ArenaStyle.DIM, ba), 2.0, HORIZONTAL_ALIGNMENT_CENTER, size.x)

	func _side(c: Vector2, name: String, cups: int, title: String, col: Color, who: String) -> void:
		var bc := c + Vector2(0, -78)
		ArenaStyle.halo(self, bc, 150, col, 0.5)
		ArenaStyle.badge(self, bc, 140, cups, vs_t)
		ArenaStyle.caps(self, c + Vector2(-200, 30), who, 13, col.lightened(0.3), 4.0, HORIZONTAL_ALIGNMENT_CENTER, 400)
		ArenaStyle.text(self, c + Vector2(-260, 78), name, "display", 48, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 520)
		if title != "":
			ArenaStyle.text(self, c + Vector2(-200, 102), title, "cond", 17, Color(ArenaStyle.GOLD, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 400, false)
		var lg := CompData.league_name(cups)
		var lc := CompData.league_color(cups)
		var lw := ArenaStyle.text_w(lg, "head", 19) + ArenaStyle.text_w(str(cups), "display", 24) + 92
		var lr := Rect2(c.x - lw * 0.5, c.y + 116, lw, 40)
		var lp := ArenaStyle.skew(lr, 12)
		draw_colored_polygon(lp, Color(0, 0, 0, 0.4))
		ArenaStyle.outline(self, lp, Color(lc, 0.5), 1.5)
		ArenaStyle.text(self, lr.position + Vector2(22, 28), lg, "head", 19, lc.lightened(0.3))
		var tx := lr.position.x + 22 + ArenaStyle.text_w(lg, "head", 19) + 26
		ArenaStyle.trophy(self, Vector2(tx, lr.position.y + 20), 20)
		ArenaStyle.text(self, Vector2(tx + 16, lr.position.y + 29), str(cups), "display", 24, ArenaStyle.TEXT)


# ------------------------------------------------------------------ marcador en partida

class MatchHud:
	extends Control
	var ui: CompUI
	var mode: GameModes.Base
	var _last_cd := -1
	var _cd_t := 0.0
	var t := 0.0
	var _shown_l := ""
	var _bump_l := 0.0
	var _shown_r := ""
	var _bump_r := 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_cd_t += dt
		t += dt
		_bump_l = maxf(0.0, _bump_l - dt * 3.0)
		_bump_r = maxf(0.0, _bump_r - dt * 3.0)

	func _draw() -> void:
		if mode == null or not is_instance_valid(mode.game):
			return
		var m := mode as CompModes.CompBase
		var h: Dictionary = m.hud()
		var col := ArenaStyle.mode_color(m.id)
		var left := String(h.get("left", ""))
		var right := String(h.get("right", ""))
		if left != _shown_l:
			_shown_l = left
			_bump_l = 1.0
		if right != _shown_r:
			_shown_r = right
			_bump_r = 1.0
		var cx := size.x * 0.5
		var y0 := 10.0
		var cw := 156.0
		var sw := 230.0
		var hgt := 62.0
		var lr := Rect2(cx - cw * 0.5 - sw + 8, y0 + 4, sw, hgt - 8)
		var rr := Rect2(cx + cw * 0.5 - 8, y0 + 4, sw, hgt - 8)
		var lp := ArenaStyle.skew(lr, 18)
		var rp := PackedVector2Array([rr.position, Vector2(rr.end.x - 18, rr.position.y), rr.end, Vector2(rr.position.x + 18, rr.end.y)])
		ArenaStyle.shadow(self, lp, 0.7, 5)
		ArenaStyle.shadow(self, rp, 0.7, 5)
		ArenaStyle.hgrad(self, lp, Color(ArenaStyle.BG, 0.55), Color(ArenaStyle.ME.darkened(0.45), 0.92))
		ArenaStyle.hgrad(self, rp, Color(ArenaStyle.RIVAL.darkened(0.45), 0.92), Color(ArenaStyle.BG, 0.55))
		ArenaStyle.glow_line(self, lp[3] + Vector2(18, 0), lp[2], ArenaStyle.ME, 0.6, 2)
		ArenaStyle.glow_line(self, rp[3], rp[2] - Vector2(18, 0), ArenaStyle.RIVAL, 0.6, 2)
		ArenaStyle.caps(self, Vector2(lr.position.x + 28, lr.position.y + 19), "TÚ", 11, ArenaStyle.ME.lightened(0.3), 2.0)
		var on := String(m.opp.get("name", "RIVAL")).to_upper()
		ArenaStyle.caps(self, Vector2(rr.position.x, rr.position.y + 19), on, 11, ArenaStyle.RIVAL.lightened(0.3), 1.2, HORIZONTAL_ALIGNMENT_RIGHT, sw - 28)
		_score(left, Vector2(lr.end.x - 22, lr.position.y + 45), 1.0 + 0.25 * _bump_l, true)
		_score(right, Vector2(rr.position.x + 22, rr.position.y + 45), 1.0 + 0.25 * _bump_r, false)
		var cr := Rect2(cx - cw * 0.5, y0, cw, hgt)
		var cp := ArenaStyle.chamfer(cr, 12, true)
		ArenaStyle.shadow(self, cp, 1.0, 6)
		ArenaStyle.vgrad(self, cp, Color(ArenaStyle.PANEL_HI, 0.97), Color(ArenaStyle.BG, 0.97))
		ArenaStyle.outline(self, cp, Color(col, 0.6), 1.5)
		ArenaStyle.glow_line(self, Vector2(cr.position.x + 18, cr.end.y), Vector2(cr.end.x - 18, cr.end.y), col, 0.7, 2.5)
		ArenaStyle.text(self, Vector2(cr.position.x, cr.position.y + 37), String(h.get("center", "")), "display", 34, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, cw)
		ArenaStyle.caps(self, Vector2(cr.position.x, cr.position.y + 54), String(h.get("sub", "")), 10, ArenaStyle.MUTED, 1.2, HORIZONTAL_ALIGNMENT_CENTER, cw)
		var y1 := y0 + hgt + 10
		match m.id:
			"race": _race_extra(m as CompModes.Race, h, y1)
			"flip": _flip_extra(h, y1, col)
			"freestyle": _fs_extra(h, y1, cx, cw, sw)
		_countdown(m, col)

	func _score(s: String, anchor: Vector2, scale_: float, right_align: bool) -> void:
		var fs := 34
		var w := ArenaStyle.text_w(s, "display", fs)
		var pos := anchor - Vector2(w if right_align else 0.0, 0)
		var piv := pos + Vector2(w * 0.5, -fs * 0.35)
		draw_set_transform(piv * (1.0 - scale_), 0.0, Vector2.ONE * scale_)
		ArenaStyle.text(self, pos, s, "display", fs, ArenaStyle.TEXT)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _race_extra(m: CompModes.Race, h: Dictionary, y: float) -> void:
		var w := 520.0
		var r := Rect2(size.x * 0.5 - w * 0.5, y + 6, w, 10)
		draw_rect(Rect2(r.position - Vector2(0, 1), r.size + Vector2(0, 2)), Color(0, 0, 0, 0.45))
		var n := m.gates.size()
		for k in n + 1:
			var x := r.position.x + r.size.x * float(k) / n
			draw_line(Vector2(x, r.position.y - 2), Vector2(x, r.end.y + 2), Color(1, 1, 1, 0.35 if k < n else 0.9), 2)
		var pm := clampf(float(h.get("prog_me", 0.0)), 0.0, 1.0)
		var po := clampf(float(h.get("prog_opp", 0.0)), 0.0, 1.0)
		draw_rect(Rect2(r.position, Vector2(r.size.x * pm, r.size.y * 0.5)), Color(ArenaStyle.ME, 0.85))
		draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x * po, r.size.y * 0.5)), Color(ArenaStyle.RIVAL, 0.85))
		_marker(Vector2(r.position.x + r.size.x * pm, r.position.y - 3), ArenaStyle.ME, true)
		_marker(Vector2(r.position.x + r.size.x * po, r.end.y + 3), ArenaStyle.RIVAL, false)
		if m.my_next < n and m.my_time <= 0.0 and m.phase == "play":
			_gate_compass(m.gates[m.my_next], m, Vector2(size.x * 0.5, y + 46))

	func _marker(p: Vector2, col: Color, up: bool) -> void:
		var d := -1.0 if up else 1.0
		var tri := PackedVector2Array([p, p + Vector2(-7, 11 * d), p + Vector2(7, 11 * d)])
		draw_colored_polygon(tri, col)
		ArenaStyle.outline(self, tri, Color(1, 1, 1, 0.8), 1.0)

	## Brújula del siguiente checkpoint bajo el marcador (flecha girada hacia él desde la cámara)
	## y, si se ve en pantalla, un rombo con la distancia encima del arco
	func _gate_compass(g: Vector3, m: CompModes.Race, at: Vector2) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var p3: Vector3 = (m.game.player as PlayerController).global_position
		var wp := g + Vector3.UP * 1.6
		var dist := p3.distance_to(wp)
		var fwd := -cam.global_transform.basis.z
		fwd.y = 0.0
		var to := wp - p3
		to.y = 0.0
		var ang := 0.0
		if fwd.length() > 0.01 and to.length() > 0.01:
			ang = fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)
		var r := Rect2(at - Vector2(78, 18), Vector2(156, 36))
		var pts := ArenaStyle.skew(r, 10)
		draw_colored_polygon(pts, Color(0, 0, 0, 0.5))
		ArenaStyle.outline(self, pts, Color(ArenaStyle.WIN, 0.5), 1.2)
		var ac := r.position + Vector2(28, 18)
		var rot := -ang
		var arrow := PackedVector2Array([Vector2(0, -12), Vector2(9, 9), Vector2(0, 4), Vector2(-9, 9)])
		var ar := PackedVector2Array()
		for v in arrow:
			ar.append(ac + v.rotated(rot))
		draw_colored_polygon(ar, ArenaStyle.WIN)
		ArenaStyle.caps(self, r.position + Vector2(50, 15), "CP %d" % (m.my_next + 1), 10, ArenaStyle.MUTED, 1.5)
		ArenaStyle.text(self, r.position + Vector2(50, 31), "%d m" % int(dist), "head", 17, ArenaStyle.TEXT)
		if not cam.is_position_behind(wp):
			var sp := cam.unproject_position(wp)
			if Rect2(Vector2(60, 140), size - Vector2(120, 240)).has_point(sp):
				var dm := PackedVector2Array([sp + Vector2(0, -12), sp + Vector2(9, 0), sp + Vector2(0, 12), sp + Vector2(-9, 0)])
				ArenaStyle.halo(self, sp, 22, ArenaStyle.WIN, 0.5 + 0.3 * sin(t * 5.0))
				draw_colored_polygon(dm, Color(ArenaStyle.WIN, 0.9))
				ArenaStyle.outline(self, dm, Color(1, 1, 1, 0.9), 1.5)

	func _flip_extra(h: Dictionary, y: float, col: Color) -> void:
		var n := int(h.get("rounds", 3))
		var rm: Array = h.get("rounds_me", [])
		var ro: Array = h.get("rounds_opp", [])
		var w := 112.0
		for k in n:
			var x := size.x * 0.5 + (k - (n - 1) * 0.5) * (w + 10) - w * 0.5
			var r := Rect2(x, y, w, 30)
			var pts := ArenaStyle.skew(r, 10)
			var cur := k == rm.size()
			draw_colored_polygon(pts, Color(0, 0, 0, 0.5))
			ArenaStyle.outline(self, pts, Color(col if cur else Color.WHITE, 0.9 if cur else 0.18), 1.5 if cur else 1.0)
			if k < rm.size() and k < ro.size():
				var a := float(rm[k])
				var b := float(ro[k])
				ArenaStyle.text(self, Vector2(x + 12, y + 22), "%.1f" % a, "head", 17, ArenaStyle.ME if a >= b else ArenaStyle.DIM, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5)
				ArenaStyle.text(self, Vector2(x + w * 0.5, y + 22), "%.1f" % b, "head", 17, ArenaStyle.RIVAL if b >= a else ArenaStyle.DIM, HORIZONTAL_ALIGNMENT_RIGHT, w * 0.5 - 12)
				draw_line(Vector2(x + w * 0.5 + 3, y + 7), Vector2(x + w * 0.5 - 3, y + 23), Color(1, 1, 1, 0.3), 1.5)
			else:
				ArenaStyle.caps(self, Vector2(x, y + 21), "RONDA %d" % (k + 1), 11, Color(1, 1, 1, 0.75 if cur else 0.4), 1.5, HORIZONTAL_ALIGNMENT_CENTER, w)

	func _fs_extra(h: Dictionary, y: float, cx: float, cw: float, sw: float) -> void:
		var fm: Array = h.get("feed_me", [])
		var fo: Array = h.get("feed_opp", [])
		for k in mini(fm.size(), 3):
			var e: Array = fm[k]
			var pts := int(e[1])
			var r := Rect2(cx - cw * 0.5 - sw + 20 + k * 6, y + k * 30, sw - 20, 26)
			draw_colored_polygon(ArenaStyle.skew(r, 9), Color(0, 0, 0, 0.5 - k * 0.12))
			var c := ArenaStyle.WIN if pts > 0 else ArenaStyle.LOSS
			draw_colored_polygon(ArenaStyle.skew(Rect2(r.position, Vector2(6, r.size.y)), 4), c)
			ArenaStyle.text(self, r.position + Vector2(16, 19), MoveNames.es(String(e[0])), "label", 15, Color(ArenaStyle.TEXT, 1.0 - k * 0.25), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 74, false)
			ArenaStyle.text(self, r.position + Vector2(0, 19), "%+d" % pts, "head", 16, Color(c, 1.0 - k * 0.25), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, false)
		for k in mini(fo.size(), 3):
			var e: Array = fo[k]
			var pts := int(e[1])
			var r := Rect2(cx + cw * 0.5 - k * 6, y + k * 30, sw - 20, 26)
			draw_colored_polygon(ArenaStyle.skew(r, 9), Color(0, 0, 0, 0.5 - k * 0.12))
			draw_colored_polygon(ArenaStyle.skew(Rect2(Vector2(r.end.x - 6, r.position.y), Vector2(6, r.size.y)), 4), ArenaStyle.RIVAL)
			ArenaStyle.text(self, r.position + Vector2(14, 19), "%+d" % pts, "head", 16, Color(ArenaStyle.RIVAL.lightened(0.2), 1.0 - k * 0.25), HORIZONTAL_ALIGNMENT_LEFT, 60, false)
			ArenaStyle.text(self, r.position + Vector2(0, 19), MoveNames.es(String(e[0])), "label", 15, Color(ArenaStyle.TEXT, 1.0 - k * 0.25), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18, false)

	func _countdown(m: CompModes.CompBase, col: Color) -> void:
		var cd := m.countdown_value()
		var c := Vector2(size.x * 0.5, size.y * 0.44)
		if m.phase == "countdown" and cd > 0:
			if cd != _last_cd:
				_last_cd = cd
				_cd_t = 0.0
			var k := clampf(_cd_t, 0.0, 1.0)
			var s := 1.0 + 0.8 * pow(1.0 - minf(k * 2.5, 1.0), 2.0)
			var a := clampf(1.3 - k, 0.0, 1.0)
			draw_arc(c, 90 + 160 * k, 0, TAU, 64, Color(col, 0.6 * (1.0 - k)), 6 * (1.0 - k) + 1, true)
			ArenaStyle.halo(self, c, 120, col, 0.6 * a)
			draw_set_transform(c * (1.0 - s), 0.0, Vector2.ONE * s)
			ArenaStyle.text(self, c + Vector2(-150, 62), str(cd), "display", 176, Color(ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, 300)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var vn := m.venue_name().to_upper()
			var vw := ArenaStyle.text_w(vn, "head", 22) + 60
			var vr := Rect2(c.x - vw * 0.5, c.y + 112, vw, 42)
			var vp := ArenaStyle.skew(vr, 12)
			ArenaStyle.shadow(self, vp)
			ArenaStyle.vgrad(self, vp, Color(col, 0.9), Color(col.darkened(0.5), 0.9))
			ArenaStyle.text(self, Vector2(vr.position.x, vr.position.y + 30), vn, "head", 22, ArenaStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, vw)
		elif m.phase == "play" and m.phase_t < 0.9:
			var k2 := m.phase_t / 0.9
			var s2 := 1.0 + 0.5 * pow(1.0 - minf(k2 * 3.0, 1.0), 2.0)
			for j in 16:
				var ang := j * TAU / 16.0
				var l0 := 80.0 + 200.0 * k2
				draw_line(c + Vector2(cos(ang), sin(ang)) * l0, c + Vector2(cos(ang), sin(ang)) * (l0 + 60), Color(ArenaStyle.GOLD, 0.6 * (1.0 - k2)), 4, true)
			draw_set_transform(c * (1.0 - s2), 0.0, Vector2.ONE * s2)
			ArenaStyle.text(self, c + Vector2(-200, 50), "¡YA!", "display", 140, Color(ArenaStyle.GOLD, 1.0 - k2 * k2), HORIZONTAL_ALIGNMENT_CENTER, 400)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
		b_rematch = CompUI.make_btn(self, "REVANCHA", ArenaStyle.GOLD, 24, func():
			if not res.get("pending", false):
				ui.rematch(), "primary", "rematch")
		b_hub = CompUI.make_btn(self, "COMPETITIVO", Color("8fb4ff"), 18, func():
			ui.game.show_menu()
			ui.open_hub(), "ghost", "home")
		b_menu = CompUI.make_btn(self, "SALIR", Color("8fb4ff"), 18, func():
			visible = false
			ui.game.show_menu(), "ghost", "back")

	func tint() -> Color:
		return ArenaStyle.mode_color(mode.id) if mode else ArenaStyle.GOLD

	func open(m: GameModes.Base, s: Dictionary, r: Dictionary) -> void:
		mode = m
		summary = s
		res = r
		shown_cups = float(r.get("before", Cups.cups))
		confetti.clear()
		if String((m as CompModes.CompBase).result) == "win":
			var rng := RandomNumberGenerator.new()
			for k in 140:
				confetti.append({"x": rng.randf(), "y": rng.randf_range(-0.6, -0.02), "vy": rng.randf_range(0.12, 0.3),
					"sw": rng.randf_range(1.0, 3.0), "ph": rng.randf() * TAU, "rot": rng.randf() * TAU, "vr": rng.randf_range(-6.0, 6.0),
					"w": rng.randf_range(6.0, 11.0), "col": [ArenaStyle.GOLD, ArenaStyle.ME, tint(), Color.WHITE, ArenaStyle.WIN][k % 5]})
		show_screen()

	func set_res(r: Dictionary) -> void:
		res = r
		shown_cups = float(r.get("before", Cups.cups))
		t = minf(t, 1.1)

	func layout() -> void:
		if b_rematch == null:
			return
		var y := size.y - 88.0
		b_rematch.size = Vector2(280, 64)
		b_rematch.position = Vector2(size.x * 0.5 - 140, y)
		b_hub.size = Vector2(214, 52)
		b_hub.position = Vector2(b_rematch.position.x - 230, y + 6)
		b_menu.size = Vector2(170, 52)
		b_menu.position = Vector2(b_rematch.position.x + b_rematch.size.x + 16, y + 6)

	func tick(dt: float) -> void:
		var target := float(res.get("after", Cups.cups))
		if t > 1.3:
			var span := maxf(absf(target - float(res.get("before", target))), 1.0)
			shown_cups = move_toward(shown_cups, target, span * dt * 1.2)
		for c in confetti:
			c.y += float(c.vy) * dt
			c.ph += float(c.sw) * dt
			c.rot += float(c.vr) * dt

	func _draw() -> void:
		var m := mode as CompModes.CompBase
		if m == null:
			return
		var r := String(m.result)
		var hc: Color = {"win": ArenaStyle.GOLD, "loss": ArenaStyle.LOSS, "draw": Color("c9d3ee"), "no_contest": Color("9aa6c4")}.get(r, Color.WHITE)
		ArenaStyle.backdrop(self, size, t, hc, 0.9)
		# franja diagonal que entra con el resultado
		var bk := CompUI.ease_in(t, 0.0, 0.5)
		var by := 26.0
		var bx := (size.x + 160) * (1.0 - bk)
		var band := PackedVector2Array([Vector2(-80 + bx, by), Vector2(size.x + 80, by), Vector2(size.x + 40, by + 100), Vector2(-120 + bx, by + 100)])
		ArenaStyle.hgrad(self, band, Color(hc, 0.0), Color(hc, 0.3))
		ArenaStyle.glow_line(self, band[0], band[1], hc, 0.5 * bk, 1.5)
		ArenaStyle.glow_line(self, band[3], band[2], hc, 0.5 * bk, 1.5)
		var head: String = {"win": "VICTORIA", "loss": "DERROTA", "draw": "EMPATE", "no_contest": "SIN RESULTADO"}.get(r, r)
		var k := CompUI.ease_in(t, 0.15, 0.4)
		if k > 0.0:
			var s := 1.0 + 0.6 * (1.0 - CompUI.back_out(k))
			var hp := Vector2(size.x * 0.5, by + 52)
			ArenaStyle.halo(self, hp, 170, hc, 0.6 * k)
			draw_set_transform(hp * (1.0 - s), 0.0, Vector2.ONE * s)
			ArenaStyle.text(self, Vector2(0, by + 84), head, "display", 92, Color(hc.lightened(0.15), k), HORIZONTAL_ALIGNMENT_CENTER, size.x)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var mi: Dictionary = CompData.MODE_INFO[m.id]
		var sub := "%s  ·  %s  ·  %s" % [String(mi.title), m.tier_name(), m.venue_name().to_upper()]
		if m.end_reason != "":
			sub += "  ·  " + m.end_reason.to_upper()
		ArenaStyle.caps(self, Vector2(0, by + 118), sub, 12, Color(ArenaStyle.MUTED, k), 1.8, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		var cw := minf(size.x * 0.3, 380.0)
		var cy := 168.0
		var ch := 232.0
		var la := CompUI.ease_in(t, 0.35)
		var ra := CompUI.ease_in(t, 0.45)
		_side(Rect2(size.x * 0.5 - cw - 56 - 40 * (1.0 - la), cy, cw, ch), "TÚ", Cups.player_name, m.my_score, ArenaStyle.ME, m, true, la)
		_side(Rect2(size.x * 0.5 + 56 + 40 * (1.0 - ra), cy, cw, ch), "RIVAL", String(m.opp.get("name", "")), m.opp_score, ArenaStyle.RIVAL, m, false, ra)
		ArenaStyle.text(self, Vector2(size.x * 0.5 - 60, cy + 132), "VS", "display", 40, Color(1, 1, 1, 0.28 * la), HORIZONTAL_ALIGNMENT_CENTER, 120)
		_cups_block(Vector2(size.x * 0.5, cy + ch + 18), r)
		for c in confetti:
			var p := Vector2(float(c.x) * size.x + sin(float(c.ph)) * 18.0, float(c.y) * size.y)
			if p.y > -12 and p.y < size.y + 12:
				var w := float(c.w)
				var hgt := w * 0.45 * absf(cos(float(c.ph) * 1.7))
				draw_set_transform(p, float(c.rot), Vector2.ONE)
				draw_rect(Rect2(-w * 0.5, -hgt * 0.5, w, maxf(hgt, 1.0)), c.col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _cups_block(top: Vector2, r: String) -> void:
		var a := CompUI.ease_in(t, 0.7)
		var w := 640.0
		var rect := Rect2(top.x - w * 0.5, top.y + 20 * (1.0 - a), w, 124)
		var pts := ArenaStyle.chamfer(rect, 18)
		ArenaStyle.shadow(self, pts, a)
		ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI, 0.95 * a), Color(ArenaStyle.PANEL, 0.95 * a))
		ArenaStyle.outline(self, pts, Color(ArenaStyle.GOLD, 0.35 * a), 1.5)
		if res.get("pending", false):
			var dots := ".".repeat(1 + int(t * 3.0) % 3)
			for j in 3:
				var ang := t * 4.0 + j * 2.1
				draw_circle(rect.position + Vector2(54, 62) + Vector2(cos(ang), sin(ang)) * 16, 4, Color(ArenaStyle.GOLD, 0.4 + 0.2 * j))
			ArenaStyle.text(self, rect.position + Vector2(96, 58), "VALIDANDO EN EL SERVIDOR" + dots, "head", 24, Color(ArenaStyle.TEXT, a))
			ArenaStyle.text(self, rect.position + Vector2(96, 86), "Las copas online las decide el servidor tras comprobar los dos marcadores", "body", 14, Color(ArenaStyle.MUTED, a), HORIZONTAL_ALIGNMENT_LEFT, w - 120, false)
			return
		if not res.get("valid", false):
			var msg := "No cambian las copas" if r == "no_contest" else "Resultado no válido (%s): no cambian las copas" % String(res.get("error", ""))
			ArenaStyle.text(self, Vector2(rect.position.x, rect.position.y + 70), msg, "head", 22, Color(ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, w)
			return
		var d := int(res.delta)
		var cur := int(round(shown_cups))
		var bc := rect.position + Vector2(70, 62)
		var promo: bool = res.get("promoted", false)
		if promo and t > 2.0:
			for j in 12:
				var ang := j * TAU / 12.0 + t * 0.6
				draw_line(bc + Vector2(cos(ang), sin(ang)) * 52, bc + Vector2(cos(ang), sin(ang)) * 84, Color(ArenaStyle.GOLD, 0.35), 4, true)
		ArenaStyle.badge(self, bc, 92, cur, t)
		ArenaStyle.trophy(self, rect.position + Vector2(158, 52), 40)
		ArenaStyle.text(self, rect.position + Vector2(186, 74), str(cur), "display", 58, Color(ArenaStyle.TEXT, a))
		var dc := ArenaStyle.WIN if d > 0 else (ArenaStyle.LOSS if d < 0 else Color("c9d3ee"))
		var dtext := "%+d" % d
		var dw := ArenaStyle.text_w(dtext, "display", 34) + 40
		var dr := Rect2(rect.position.x + 330, rect.position.y + 24, dw, 48)
		var dp := ArenaStyle.skew(dr, 12)
		ArenaStyle.vgrad(self, dp, Color(dc, 0.9 * a), Color(dc.darkened(0.45), 0.9 * a))
		ArenaStyle.text(self, Vector2(dr.position.x, dr.position.y + 38), dtext, "display", 34, Color("0b0f19"), HORIZONTAL_ALIGNMENT_CENTER, dw, false)
		ArenaStyle.caps(self, Vector2(dr.end.x + 12, dr.position.y + 32), "COPAS", 14, Color(ArenaStyle.MUTED, a), 2.0)
		var pr := CompData.league_progress(cur)
		var lc := CompData.league_color(cur)
		var bar := Rect2(rect.position.x + 158, rect.position.y + 94, w - 190, 12)
		ArenaStyle.progress(self, bar, float(pr[0]), lc, 0, t)
		var line := CompData.league_name(cur)
		if promo:
			line = "¡ASCENSO A %s!" % CompData.league_name(int(res.after))
		elif res.get("demoted", false):
			line = "BAJAS A %s" % CompData.league_name(int(res.after))
		ArenaStyle.caps(self, Vector2(bar.position.x, bar.position.y - 6), line, 12, ArenaStyle.GOLD if promo else lc.lightened(0.3), 1.5)
		var nxt := "" if String(pr[2]) == "" else "%d PARA %s" % [int(pr[1]), String(pr[2])]
		ArenaStyle.caps(self, Vector2(bar.position.x, bar.position.y - 6), nxt, 11, ArenaStyle.DIM, 1.2, HORIZONTAL_ALIGNMENT_RIGHT, bar.size.x)
		var chips: Array = []
		for id in res.get("unlocked", []):
			chips.append(["DESBLOQUEADO: " + String(CompData.reward(String(id)).get("name", id)).to_upper(), Color("a970ff")])
		if int(res.get("streak", 0)) >= 3:
			chips.append(["RACHA DE %d VICTORIAS" % int(res.streak), ArenaStyle.GOLD])
		if String(mode.get("result")) == "win":
			var cel := String(CompData.reward(String(Cups.equipped.get("celebration", ""))).get("name", ""))
			if cel != "":
				chips.append(["CELEBRACIÓN: " + cel.to_upper(), ArenaStyle.ME])
		var total := 0.0
		for ch in chips:
			total += ArenaStyle.text_w(String(ch[0]), "label", 14) + 44
		var cx := top.x - total * 0.5
		for ch in chips:
			var cwid := ArenaStyle.text_w(String(ch[0]), "label", 14) + 34
			var crr := Rect2(cx, rect.end.y + 10, cwid, 28)
			var cp := ArenaStyle.skew(crr, 9)
			draw_colored_polygon(cp, Color(ch[1], 0.18 * a))
			ArenaStyle.outline(self, cp, Color(ch[1], 0.6 * a), 1.2)
			ArenaStyle.text(self, Vector2(crr.position.x, crr.position.y + 20), String(ch[0]), "label", 14, Color(ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, cwid, false)
			cx += cwid + 10

	func _side(r: Rect2, who: String, name: String, score: float, col: Color, m: CompModes.CompBase, me: bool, a: float) -> void:
		var won := (String(m.result) == "win") == me and String(m.result) in ["win", "loss"]
		var pts := ArenaStyle.chamfer(r, 18)
		ArenaStyle.shadow(self, pts, a)
		ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI.lerp(col.darkened(0.6), 0.3), 0.96 * a), Color(ArenaStyle.PANEL.darkened(0.2), 0.96 * a))
		var strip := ArenaStyle.chamfer(Rect2(r.position, Vector2(r.size.x, 40)), 18)
		ArenaStyle.hgrad(self, strip, Color(col, 0.55 * a), Color(col, 0.05 * a))
		ArenaStyle.caps(self, r.position + Vector2(18, 26), who, 13, Color(ArenaStyle.TEXT, a), 3.0)
		if won:
			ArenaStyle.outline(self, pts, Color(ArenaStyle.GOLD, 0.9 * a), 2.5)
			var wr := Rect2(r.end.x - 124, r.position.y + 8, 104, 26)
			var wp := ArenaStyle.skew(wr, 8)
			ArenaStyle.vgrad(self, wp, Color(ArenaStyle.GOLD, a), Color(ArenaStyle.GOLD_D, a))
			ArenaStyle.caps(self, Vector2(wr.position.x, wr.position.y + 19), "GANADOR", 12, Color(Color("1b1205"), a), 2.0, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x)
		else:
			ArenaStyle.outline(self, pts, Color(col, 0.3 * a), 1.5)
		ArenaStyle.text(self, r.position + Vector2(0, 72), name, "head", 24, Color(ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var big := ""
		var lines: Array = []
		match m.id:
			"race":
				var rc := m as CompModes.Race
				big = CompModes.Race.fmt(score) if score > 0.0 else "SIN META"
				var nxt: int = rc.my_next if me else rc.opp_next
				lines.append("Checkpoints %d / %d" % [mini(nxt, rc.gates.size()), rc.gates.size()])
			"flip":
				var fl := m as CompModes.Flip
				big = "%.1f" % score
				var rounds: Array = fl.my_rounds if me else fl.opp_rounds
				for k in rounds.size():
					var e: Dictionary = rounds[k]
					lines.append("R%d  %s  ·  %s  ·  %.1f" % [k + 1, MoveNames.es(String(e.get("name", ""))), CompModes.Flip._qname(String(e.get("quality", ""))), float(e.score)])
			_:
				var bt := m as CompModes.Battle
				var j: CompJudge.Freestyle = bt.judge_me if me else bt.judge_opp
				big = str(int(score))
				lines.append("%d trucos  ·  %d distintos  ·  %d caídas" % [j.tricks_landed, j.variety(), j.falls])
				if not j.best.is_empty():
					lines.append("Mejor: %s (+%d)" % [MoveNames.es(String(j.best.name)), int(j.best.points)])
		ArenaStyle.text(self, r.position + Vector2(0, 138), big, "display", 62, Color(ArenaStyle.GOLD if won else ArenaStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		draw_line(r.position + Vector2(24, 158), Vector2(r.end.x - 24, r.position.y + 158), Color(1, 1, 1, 0.08 * a), 1)
		for k in lines.size():
			ArenaStyle.text(self, r.position + Vector2(16, 182 + k * 19), String(lines[k]), "body", 13, Color(ArenaStyle.MUTED, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 32, false)


# ------------------------------------------------------------------ recompensas y camino de ligas

class Rewards:
	extends Screen
	var tiles: Array = []                  # [Rect2, reward]
	var b_back: Btn
	var track: Rect2

	func _ready() -> void:
		b_back = CompUI.make_btn(self, "VOLVER", Color("8fb4ff"), 18, func(): ui.open_hub(), "ghost", "back")

	func tint() -> Color:
		return Color("a970ff")

	func refresh() -> void:
		layout()

	func layout() -> void:
		if b_back == null:
			return
		place_back(b_back)
		track = Rect2(28, 100, size.x - 56, 128)
		tiles.clear()
		var cols := 5
		var m := 28.0
		var gw := (size.x - 2 * m - (cols - 1) * 12.0) / cols
		var gh := (size.y - 244 - 24 - 3 * 10.0) / 4.0
		for i in CompData.REWARDS.size():
			var r := Rect2(m + (i % cols) * (gw + 12.0), 244 + (i / cols) * (gh + 10.0), gw, gh)
			tiles.append([r, CompData.REWARDS[i]])

	func _gui_input(e: InputEvent) -> void:
		var up: bool = (e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and not e.pressed)
		if up:
			for tl in tiles:
				if (tl[0] as Rect2).has_point(e.position):
					var rw: Dictionary = tl[1]
					if Cups.is_unlocked(rw.id):
						Cups.equip(rw.id)
					accept_event()
					return

	func _draw() -> void:
		ArenaStyle.backdrop(self, size, t, tint())
		header("RECOMPENSAS")
		_draw_track()
		for i in tiles.size():
			_draw_tile(i)

	## Camino de ligas: las 17 ligas en una línea con la posición actual
	func _draw_track() -> void:
		var a := CompUI.ease_in(t, 0.05)
		var r := track
		ArenaStyle.panel(self, r, Color("a970ff"), 16, 0.8)
		ArenaStyle.caps(self, r.position + Vector2(22, 28), "CAMINO DE LIGAS", 12, ArenaStyle.MUTED, 2.5)
		ArenaStyle.caps(self, r.position + Vector2(0, 28), "RÉCORD %d COPAS" % Cups.best_cups, 12, ArenaStyle.GOLD, 2.0, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 22)
		var x0 := r.position.x + 44
		var x1 := r.end.x - 44
		var y := r.position.y + 76
		var n := CompData.LEAGUES.size()
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, 0.1), 4)
		var cur := CompData.league_index(Cups.cups)
		var best := CompData.league_index(Cups.best_cups)
		var fill := lerpf(x0, x1, float(cur) / (n - 1) * a)
		ArenaStyle.glow_line(self, Vector2(x0, y), Vector2(fill, y), CompData.league_color(Cups.cups), 0.6, 3)
		for k in n:
			var x := lerpf(x0, x1, float(k) / (n - 1))
			var L: Array = CompData.LEAGUES[k]
			var col: Color = L[2]
			if k == cur:
				continue
			var dm := PackedVector2Array([Vector2(x, y - 8), Vector2(x + 8, y), Vector2(x, y + 8), Vector2(x - 8, y)])
			draw_colored_polygon(dm, Color(col, 1.0 if k <= best else 0.28))
			if k % 3 == 0 or k >= 15:
				ArenaStyle.caps(self, Vector2(x - 50, y + 36), String(L[0]).split(" ")[0], 10, Color(col, 0.9 if k <= best else 0.4), 1.5, HORIZONTAL_ALIGNMENT_CENTER, 100)
		var cx := lerpf(x0, x1, float(cur) / (n - 1))
		ArenaStyle.badge(self, Vector2(cx, y), 50, Cups.cups, t)
		ArenaStyle.caps(self, Vector2(cx - 60, y + 42), "TÚ", 11, ArenaStyle.TEXT, 2.0, HORIZONTAL_ALIGNMENT_CENTER, 120)

	func _draw_tile(i: int) -> void:
		var r: Rect2 = tiles[i][0]
		var rw: Dictionary = tiles[i][1]
		var a := CompUI.ease_in(t, 0.15 + i * 0.02, 0.3)
		r.position.y += 16 * (1.0 - a)
		var un := Cups.is_unlocked(rw.id)
		var eq := String(Cups.equipped.get(rw.type, "")) == String(rw.id)
		var col := CompData.league_color(int(rw.cups))
		var pts := ArenaStyle.chamfer(r, 12)
		ArenaStyle.shadow(self, pts, 0.7 * a, 6)
		ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI.lerp(col.darkened(0.55), 0.35 if un else 0.0), 0.95 * a), Color(ArenaStyle.PANEL.darkened(0.2), 0.95 * a))
		ArenaStyle.outline(self, pts, Color(ArenaStyle.GOLD if eq else col, (0.9 if eq else (0.4 if un else 0.12)) * a), 2.5 if eq else 1.2)
		var mc := r.position + Vector2(r.size.y * 0.5, r.size.y * 0.5)
		var mr := r.size.y * 0.34
		draw_circle(mc, mr, Color(0, 0, 0, 0.35))
		draw_arc(mc, mr, 0, TAU, 32, Color(col, 0.5 if un else 0.15), 2, true)
		ArenaStyle.reward_icon(self, String(rw.type), mc, mr * 1.25, col if un else Color(0.35, 0.38, 0.46))
		if not un:
			ArenaStyle.icon(self, "lock", mc + Vector2(mr * 0.75, mr * 0.65), 16, Color(1, 1, 1, 0.7))
		var tx := r.position.x + r.size.y + 2
		var tw := r.size.x - r.size.y - 10
		ArenaStyle.caps(self, Vector2(tx, r.position.y + 22), String(CompData.REWARD_TYPE_NAMES.get(rw.type, "")).to_upper(), 10, Color(col.lightened(0.3), 0.9 if un else 0.45), 1.5)
		ArenaStyle.text(self, Vector2(tx, r.position.y + 44), String(rw.name), "head", 17, Color(ArenaStyle.TEXT, 1.0 if un else 0.5), HORIZONTAL_ALIGNMENT_LEFT, tw)
		var py := r.end.y - 12
		if eq:
			ArenaStyle.icon(self, "check", Vector2(tx + 7, py - 4), 14, ArenaStyle.GOLD)
			ArenaStyle.caps(self, Vector2(tx + 18, py), "EQUIPADO", 11, ArenaStyle.GOLD, 1.5)
		elif un:
			ArenaStyle.caps(self, Vector2(tx, py), "TOCA PARA EQUIPAR", 10, ArenaStyle.WIN, 1.0)
		else:
			var f := clampf(float(Cups.best_cups) / maxf(float(rw.cups), 1.0), 0.0, 1.0)
			ArenaStyle.progress(self, Rect2(tx, py - 8, tw * 0.55, 7), f, col)
			ArenaStyle.caps(self, Vector2(tx + tw * 0.55 + 8, py), "%d" % int(rw.cups), 11, ArenaStyle.DIM, 1.0)


# ------------------------------------------------------------------ historial

class History:
	extends Screen
	var b_back: Btn

	func _ready() -> void:
		b_back = CompUI.make_btn(self, "VOLVER", Color("8fb4ff"), 18, func(): ui.open_hub(), "ghost", "back")

	func tint() -> Color:
		return Color("8fb4ff")

	func refresh() -> void:
		layout()

	func layout() -> void:
		if b_back:
			place_back(b_back)

	func _draw() -> void:
		ArenaStyle.backdrop(self, size, t, tint())
		header("HISTORIAL")
		var sr := Rect2(28, 100, size.x - 56, 76)
		ArenaStyle.panel(self, sr, Color("8fb4ff"), 14, 0.7)
		var items := [["PARTIDAS", str(Cups.matches_played()), ArenaStyle.TEXT], ["VICTORIAS", str(Cups.wins()), ArenaStyle.WIN],
			["DERROTAS", str(Cups.losses()), ArenaStyle.LOSS], ["EMPATES", str(Cups.draws()), Color("c9d3ee")],
			["% VICTORIAS", "%d%%" % int(round(Cups.win_rate() * 100)), ArenaStyle.ME], ["RÉCORD", str(Cups.best_cups), ArenaStyle.GOLD]]
		var iw := (sr.size.x - 40) / items.size()
		for k in items.size():
			var x := sr.position.x + 20 + k * iw
			ArenaStyle.text(self, Vector2(x, sr.position.y + 42), String(items[k][1]), "display", 30, items[k][2], HORIZONTAL_ALIGNMENT_CENTER, iw)
			ArenaStyle.caps(self, Vector2(x, sr.position.y + 62), String(items[k][0]), 10, ArenaStyle.DIM, 1.5, HORIZONTAL_ALIGNMENT_CENTER, iw)
		if Cups.history.is_empty():
			ArenaStyle.text(self, Vector2(0, size.y * 0.55), "Aún no has jugado ninguna partida competitiva", "head", 24, ArenaStyle.MUTED, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			return
		var y := 192.0
		var rows := mini(Cups.history.size(), int((size.y - y - 16) / 52))
		for i in rows:
			var h: Dictionary = Cups.history[i]
			var a := CompUI.ease_in(t, 0.1 + i * 0.04, 0.3)
			var r := Rect2(28 + 30 * (1.0 - a), y, size.x - 56, 44)
			var res := String(h.result)
			var col: Color = {"win": ArenaStyle.WIN, "loss": ArenaStyle.LOSS}.get(res, Color("c9d3ee"))
			var pts := ArenaStyle.chamfer(r, 10)
			ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI, 0.92 * a), Color(ArenaStyle.PANEL, 0.92 * a))
			draw_colored_polygon(ArenaStyle.skew(Rect2(r.position, Vector2(8, r.size.y)), 4), Color(col, a))
			var label: String = {"win": "VICTORIA", "loss": "DERROTA", "draw": "EMPATE"}.get(res, res)
			if h.get("abandon", false):
				label = "ABANDONO"
			ArenaStyle.text(self, r.position + Vector2(24, 30), label, "head", 19, Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, 120)
			ArenaStyle.mode_emblem(self, String(h.mode), r.position + Vector2(168, 22), 30, 0.0, 0.0)
			var mi: Dictionary = CompData.MODE_INFO.get(String(h.mode), {"title": h.mode})
			ArenaStyle.text(self, r.position + Vector2(192, 29), "%s · %s" % [String(mi.get("title", "")), CompData.TIERS[clampi(int(h.tier), 0, 2)].name], "label", 16, Color(ArenaStyle.TEXT, a))
			if h.get("online", false):
				ArenaStyle.icon(self, "globe", r.position + Vector2(r.size.x * 0.42 - 16, 22), 14, Color(ArenaStyle.ME, a))
			ArenaStyle.text(self, r.position + Vector2(r.size.x * 0.42, 29), "vs %s" % String(h.opp), "body", 15, Color(ArenaStyle.MUTED, a), HORIZONTAL_ALIGNMENT_LEFT, 200, false)
			var sc := ""
			if String(h.mode) == "race":
				sc = "%s – %s" % [CompModes.Race.fmt(float(h.my)) if float(h.my) > 0 else "—", CompModes.Race.fmt(float(h.opp_score)) if float(h.opp_score) > 0 else "—"]
			elif String(h.mode) == "flip":
				sc = "%.1f – %.1f" % [float(h.my), float(h.opp_score)]
			else:
				sc = "%d – %d" % [int(h.my), int(h.opp_score)]
			ArenaStyle.text(self, r.position + Vector2(r.size.x * 0.62, 30), sc, "head", 19, Color(ArenaStyle.TEXT, a))
			var dtext := "%+d" % int(h.delta)
			var dr := Rect2(r.end.x - 172, r.position.y + 8, 64, 28)
			draw_colored_polygon(ArenaStyle.skew(dr, 8), Color(col, 0.22 * a))
			ArenaStyle.text(self, Vector2(dr.position.x, dr.position.y + 22), dtext, "head", 19, Color(col, a), HORIZONTAL_ALIGNMENT_CENTER, dr.size.x, false)
			ArenaStyle.trophy(self, Vector2(r.end.x - 86, r.position.y + 22), 18)
			ArenaStyle.text(self, Vector2(r.end.x - 72, r.position.y + 30), str(int(h.cups)), "head", 19, Color(ArenaStyle.TEXT, a))
			y += 52
