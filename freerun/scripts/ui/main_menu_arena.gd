class_name MainMenuArena
extends Control
## Menú principal con la identidad PROFECT: marca a la izquierda, tarjeta destacada del modo
## competitivo (liga, copas y acceso directo) y, a la derecha, los modos de juego libre.
## La ciudad sigue girando de fondo (el panel es translúcido).

var ui: GameUI
var t := 0.0
var back_btn: CompUI.Btn
var compete: CompUI.Btn
var mode_btns: Array = []
var settings_btn: CompUI.Btn
var hero: Rect2

const MODE_ICONS := {"freerun": "route", "tricking": "combo", "water": "fall", "beach": "flag", "gym": "tower",
	"challenge": "timer", "freestyle": "target"}

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	compete = CompUI.make_btn(self, "COMPETIR", ArenaStyle.GOLD, 28, func(): ui.comp.open_hub(), "primary", "bolt")
	compete.sub = "1 VS 1  ·  COPAS  ·  ONLINE"
	for id in GameModes.LIST:
		var inf := GameModes.info(id)
		var b := CompUI.make_btn(self, String(inf.title).to_upper(), Color("8fb4ff"), 17, func(): ui.mode_selected.emit(id), "ghost", String(MODE_ICONS.get(id, "route")))
		b.tooltip_text = inf.desc
		mode_btns.append(b)
	settings_btn = CompUI.make_btn(self, "AJUSTES", Color("8fb4ff"), 17, func(): ui.open_settings(), "ghost", "history")
	back_btn = CompUI.make_btn(self, "VOLVER AL JUEGO", ArenaStyle.ME, 18, func():
		if ui.game and String(ui.game.last_mode) != "":
			ui.mode_selected.emit(String(ui.game.last_mode)), "accent", "rematch")
	back_btn.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_inside_tree():
			if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
				t = 0.0
			_layout()

func _layout() -> void:
	if compete == null:
		return
	var m := 36.0
	var lw := clampf(size.x * 0.4, 440.0, 560.0)
	hero = Rect2(m, 214, lw, size.y - 214 - m)
	compete.size = Vector2(lw - 48, 74)
	compete.position = Vector2(hero.position.x + 24, hero.end.y - 98)
	var gx := m + lw + 40
	var gw := size.x - gx - m
	var cw := (gw - 14) / 2.0
	var bh := 54.0
	var y0 := 118.0
	for i in mode_btns.size():
		var b: CompUI.Btn = mode_btns[i]
		b.size = Vector2(cw, bh)
		b.position = Vector2(gx + (i % 2) * (cw + 14), y0 + (i / 2) * (bh + 12))
	var i2 := mode_btns.size()
	settings_btn.size = Vector2(cw, bh)
	settings_btn.position = Vector2(gx + (i2 % 2) * (cw + 14), y0 + (i2 / 2) * (bh + 12))
	back_btn.size = Vector2(gw, 58)
	back_btn.position = Vector2(gx, size.y - m - 58)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	ArenaStyle.backdrop(self, size, t, ArenaStyle.GOLD, 0.6)
	var a := CompUI.ease_in(t, 0.0, 0.5)
	var x := 36.0 - 30.0 * (1.0 - a)
	ArenaStyle.caps(self, Vector2(x, 66), "PROFECT", 18, Color(ArenaStyle.MUTED, a), 6.0)
	ArenaStyle.text(self, Vector2(x, 140), "FREERUNN", "display", 82, Color(ArenaStyle.TEXT, a))
	var fw := ArenaStyle.text_w("FREERUNN", "display", 82)
	draw_colored_polygon(ArenaStyle.skew(Rect2(Vector2(x + fw + 14, 84), Vector2(14, 52)), 9), Color(ArenaStyle.GOLD, a))
	ArenaStyle.caps(self, Vector2(x, 174), "PARKOUR  ·  FREERUNNING  ·  TRICKING  ·  WATER TRICKS", 13, Color(ArenaStyle.MUTED, a), 2.0)
	_draw_hero()
	# juego libre
	var gx: float = (mode_btns[0] as Control).position.x if not mode_btns.is_empty() else size.x * 0.5
	var ga := CompUI.ease_in(t, 0.15)
	ArenaStyle.caps(self, Vector2(gx, 92), "JUEGO LIBRE", 13, Color(ArenaStyle.MUTED, ga), 3.0)
	draw_line(Vector2(gx + 120, 87), Vector2(size.x - 36, 87), Color(1, 1, 1, 0.08 * ga), 1)

func _draw_hero() -> void:
	var a := CompUI.ease_in(t, 0.1, 0.5)
	var r := Rect2(hero.position + Vector2(0, 30 * (1.0 - a)), hero.size)
	var pts := ArenaStyle.chamfer(r, 24)
	ArenaStyle.shadow(self, pts, a, 14)
	ArenaStyle.vgrad(self, pts, Color(ArenaStyle.PANEL_HI.lerp(ArenaStyle.GOLD.darkened(0.7), 0.25), 0.94 * a), Color(ArenaStyle.BG, 0.94 * a))
	# franjas diagonales doradas en la cabecera
	var hh := 120.0
	var hp := PackedVector2Array([r.position, Vector2(r.end.x - 24, r.position.y), Vector2(r.end.x, r.position.y + 24), Vector2(r.end.x, r.position.y + hh), Vector2(r.position.x, r.position.y + hh)])
	ArenaStyle.vgrad(self, hp, Color(ArenaStyle.GOLD, 0.28 * a), Color(ArenaStyle.GOLD, 0.0))
	var sx := 0.0
	while sx < r.size.x + hh:
		var stripe := PackedVector2Array([r.position + Vector2(sx, 0), r.position + Vector2(sx + 12, 0), r.position + Vector2(sx + 12 - hh, hh), r.position + Vector2(sx - hh, hh)])
		for poly in Geometry2D.intersect_polygons(stripe, hp):
			draw_colored_polygon(poly, Color(1, 1, 1, 0.035 * a))
		sx += 30
	ArenaStyle.outline(self, pts, Color(ArenaStyle.GOLD, 0.55 * a), 2.0)
	ArenaStyle.caps(self, r.position + Vector2(28, 40), "MODO COMPETITIVO", 12, Color(ArenaStyle.GOLD, a), 3.0)
	ArenaStyle.text(self, r.position + Vector2(28, 92), "PROFECT ARENA", "display", 48, Color(ArenaStyle.TEXT, a))
	for k in 3:
		ArenaStyle.mode_emblem(self, CompData.MODES[k], r.position + Vector2(r.size.x - 150 + k * 46, 64), 40, t, 0.5)
	# liga y copas
	var by := r.position.y + 168
	ArenaStyle.badge(self, Vector2(r.position.x + 82, by + 30), 104, Cups.cups, t)
	var col := CompData.league_color(Cups.cups)
	ArenaStyle.text(self, Vector2(r.position.x + 150, by + 10), Cups.league_name(), "display", 30, col.lightened(0.35))
	ArenaStyle.trophy(self, Vector2(r.position.x + 166, by + 44), 28)
	ArenaStyle.text(self, Vector2(r.position.x + 188, by + 62), str(Cups.cups), "display", 42, ArenaStyle.TEXT)
	var pr := CompData.league_progress(Cups.cups)
	var bar := Rect2(r.position.x + 150, by + 80, r.size.x - 180, 10)
	if bar.end.y < compete.position.y - 30:
		ArenaStyle.progress(self, bar, float(pr[0]), col, 0, t)
		var nxt := "LIGA MÁXIMA" if String(pr[2]) == "" else "%d PARA %s" % [int(pr[1]), String(pr[2])]
		ArenaStyle.caps(self, Vector2(bar.position.x, bar.end.y + 20), nxt, 11, ArenaStyle.MUTED, 1.4)
	var lines := [["bolt", "Flip Challenge · Race · Freestyle Battle"], ["rewards", "Ligas, temporadas y recompensas"], ["globe", "Rivales online con copas parecidas"]]
	var ly := by + 132
	for k in lines.size():
		var yy := ly + k * 30
		if yy > compete.position.y - 14:
			break
		ArenaStyle.icon(self, String(lines[k][0]), Vector2(r.position.x + 40, yy - 6), 16, ArenaStyle.GOLD)
		ArenaStyle.text(self, Vector2(r.position.x + 62, yy), String(lines[k][1]), "body", 15, Color(ArenaStyle.TEXT, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
