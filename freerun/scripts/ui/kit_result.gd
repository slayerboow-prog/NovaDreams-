class_name KitResult
extends Control
## Pantallas de fin con el estilo de la hoja:
##  · ¡NIVEL SUPERADO! (al terminar un circuito): nombre, +puntos, +monedas, estrellas, CONTINUAR
##    (seguir jugando donde estás) y MENÚ PRINCIPAL.
##  · PARTIDA TERMINADA (game over): puntuación final, tiempo, combo máximo, NUEVO RÉCORD,
##    REINTENTAR y MENÚ PRINCIPAL.

var ui: GameUI
var t := 0.0
var kind := "level"
var data := {}
var panel := Rect2()
var b1: KitUI.Btn
var b2: KitUI.Btn
var art_level: Texture2D
var art_over: Texture2D

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/thumbs/levelup.jpg"):
		art_level = load("res://assets/ui/thumbs/levelup.jpg")
	if ResourceLoader.exists("res://assets/ui/thumbs/gameover.jpg"):
		art_over = load("res://assets/ui/thumbs/gameover.jpg")
	b1 = KitUI.Btn.new("CONTINUAR", "", true)
	b1.pressed.connect(_b1)
	add_child(b1)
	b2 = KitUI.Btn.new("MENÚ PRINCIPAL", "", false)
	b2.pressed.connect(func():
		visible = false
		ui.menu_requested.emit())
	add_child(b2)
	visible = false

## kind "level": {name, points, coins, stars, record} · kind "over": {score, time, combo, record}
func show_result(k: String, d: Dictionary) -> void:
	kind = k
	data = d
	t = 0.0
	visible = true
	b1.text = "CONTINUAR" if k == "level" else "REINTENTAR"
	if d.get("retry") is Callable:
		b1.text = "REPETIR"                  # desafíos: vuelve a empezar la prueba
	b2.visible = true
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func _b1() -> void:
	visible = false                      # tras el game over el atleta ya reaparece solo
	var r = data.get("retry")
	if r is Callable and (r as Callable).is_valid():
		(r as Callable).call()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 60, 760.0)
	var ph := minf(size.y - 60, 440.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	if b1 == null:
		return
	if kind == "level":
		b1.size = Vector2(260, 58)
		b1.position = Vector2(panel.position.x + 50, panel.end.y - 84)
		b2.size = Vector2(300, 58)
		b2.position = Vector2(panel.position.x + 330, panel.end.y - 84)
	else:
		b1.size = Vector2(250, 54)
		b1.position = Vector2(panel.position.x + 50, panel.end.y - 80)
		b2.size = Vector2(280, 54)
		b2.position = Vector2(panel.end.x - 330, panel.end.y - 80)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.55))
	var a := CompUI.ease_in(t, 0.0, 0.3)
	var r := Rect2(panel.position + Vector2(0, 24 * (1.0 - a)), panel.size)
	var art := art_level if kind == "level" else art_over
	KitUI.slab(self, r, Color(0.05, 0.04, 0.09, 0.97), 24.0, 9 if kind == "level" else 13)
	if art:
		var ar := Rect2(r.position.x + r.size.x * (0.5 if kind == "level" else 0.76), r.position.y + 10, r.size.x * (0.48 if kind == "level" else 0.22), r.size.y - 20)
		var ts := art.get_size()
		var sc := maxf(ar.size.x / ts.x, ar.size.y / ts.y)
		var src := Rect2((ts - ar.size / sc) * 0.5, ar.size / sc)
		draw_texture_rect_region(art, ar, src, Color(1, 1, 1, 0.95 * a))
	if kind == "level":
		_draw_level(r, a)
	else:
		_draw_over(r, a)

func _draw_level(r: Rect2, a: float) -> void:
	KitUI.crown(self, r.position + Vector2(r.size.x * 0.3, 44), 52, Color(KitUI.YEL, a))
	KitUI.txt(self, r.position + Vector2(40, 118), "¡NIVEL SUPERADO!", 60, Color(KitUI.YEL, a), 9)
	KitUI.txt(self, r.position + Vector2(90, 168), String(data.get("name", "")).to_upper(), 36, Color(KitUI.YEL, a), 6)
	var y := r.position.y + 222
	var x := r.position.x + 70
	KitUI.star(self, Vector2(x, y - 9), 14)
	KitUI.txt(self, Vector2(x + 24, y), "+%s Puntos" % KitUI.fmt_int(int(data.get("points", 0))), 28, Color(KitUI.WHITE, a), 5)
	y += 44
	KitUI.coin(self, Vector2(x, y - 9), 14)
	KitUI.txt(self, Vector2(x + 24, y), "+%s Monedas" % KitUI.fmt_int(int(data.get("coins", 0))), 28, Color(KitUI.WHITE, a), 5)
	y += 44
	var st := int(data.get("stars", 0))
	for k in 3:
		KitUI.star(self, Vector2(x + k * 30, y - 9), 13, KitUI.YEL if k < st else Color(0.3, 0.3, 0.35))
	KitUI.txt(self, Vector2(x + 96, y), "Tiempo %s" % String(data.get("time_txt", "")), 24, Color(KitUI.WHITE, a), 5)
	if bool(data.get("record", false)):
		KitUI.txt(self, Vector2(x + 300, y), "¡RÉCORD!", 26, Color(KitUI.MAG.lightened(0.2), a), 5)

func _draw_over(r: Rect2, a: float) -> void:
	KitUI.icon(self, "chev_r", r.position + Vector2(48, 58), 34, KitUI.MAG)
	KitUI.txt(self, r.position + Vector2(70, 76), "PARTIDA TERMINADA", 50, Color(KitUI.WHITE, a), 8)
	var x := r.position.x + 60
	KitUI.txt(self, Vector2(x, r.position.y + 140), "PUNTUACIÓN FINAL", 26, Color(KitUI.WHITE, a), 5)
	KitUI.txt(self, Vector2(x + 10, r.position.y + 190), KitUI.fmt_int(int(data.get("score", 0))), 50, Color(KitUI.WHITE, a), 7)
	if bool(data.get("record", false)):
		var rr := Rect2(x + 300, r.position.y + 150, 230, 44)
		KitUI.brush(self, rr, Color(KitUI.MAG, a))
		KitUI.txt(self, rr.position + Vector2(18, 33), "NUEVO RÉCORD", 28, Color(KitUI.YEL, a), 5)
	KitUI.txt(self, Vector2(x, r.position.y + 250), "TIEMPO", 26, Color(KitUI.WHITE, a), 5)
	KitUI.txt(self, Vector2(x + 300, r.position.y + 250), String(data.get("time_txt", "")), 34, Color(KitUI.WHITE, a), 5)
	KitUI.txt(self, Vector2(x, r.position.y + 296), "COMBO MÁXIMO", 26, Color(KitUI.WHITE, a), 5)
	KitUI.txt(self, Vector2(x + 300, r.position.y + 296), KitUI.fmt_int(int(data.get("combo", 0))), 34, Color(KitUI.WHITE, a), 5)
