class_name KitOnline
extends Control
## MODO ONLINE con el estilo de la hoja: globo a la derecha y filas BUSCAR PARTIDA (en amarillo),
## SALA PRIVADA, AMIGOS, CLASIFICACIONES, HISTORIAL y CONFIGURACIÓN ONLINE. Lo que aún no existe
## lleva la etiqueta PRÓXIMAMENTE. Abajo, el estado real de la conexión.

var ui: GameUI
var t := 0.0
var panel := Rect2()
var rows: Array = []
var close_btn: KitUI.Btn
var globe: Texture2D
const SOON := ["SALA PRIVADA", "AMIGOS", "CLASIFICACIONES"]

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists("res://assets/ui/thumbs/globe.jpg"):
		globe = load("res://assets/ui/thumbs/globe.jpg")
	var items := [["BUSCAR PARTIDA", "search", func(): _go(func(): ui.comp.open_hub())],
		["SALA PRIVADA", "lock", func(): ui.popup("Salas privadas: próximamente", KitUI.YEL)],
		["AMIGOS", "friends", func(): ui.popup("Amigos: próximamente", KitUI.YEL)],
		["CLASIFICACIONES", "trophy", func(): ui.popup("Clasificaciones: próximamente", KitUI.YEL)],
		["HISTORIAL DE PARTIDAS", "history", func(): _go(func(): ui.comp.open_history())],
		["RECOMPENSAS DE LIGA", "rewards", func(): _go(func(): ui.comp.open_rewards())],
		["CONFIGURACIÓN ONLINE", "gear", func(): _go(func(): ui.comp.open_hub())]]
	for i in items.size():
		var b := KitUI.Btn.new(items[i][0], items[i][1], i == 0)
		b.pressed.connect(items[i][2])
		if String(items[i][0]) in SOON:
			b.tag = "PRÓXIMAMENTE"
		add_child(b)
		rows.append(b)
	close_btn = KitUI.Btn.new("", "chev_l", false)
	close_btn.pressed.connect(func(): visible = false)
	add_child(close_btn)
	visible = false

func _go(cb: Callable) -> void:
	visible = false
	cb.call()

func open() -> void:
	visible = true
	t = 0.0
	if not Online.connected:
		Online.connect_now()
	_layout()
	var p := get_parent()
	if p:
		p.move_child(self, p.get_child_count() - 1)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()

func _layout() -> void:
	var pw := minf(size.x - 40, 900.0)
	var ph := minf(size.y - 30, 600.0)
	panel = Rect2((size.x - pw) * 0.5, (size.y - ph) * 0.5, pw, ph)
	var y := panel.position.y + 110
	var bh := clampf((ph - 190) / rows.size() - 8, 40.0, 54.0)
	for i in rows.size():
		var b: KitUI.Btn = rows[i]
		b.size = Vector2(pw * 0.5, bh)
		b.position = Vector2(panel.position.x + 40, y)
		b.font_size = int(bh * 0.46)
		y += bh + 8
	if close_btn:
		close_btn.size = Vector2(54, 46)
		close_btn.position = Vector2(panel.end.x - 84, panel.position.y + 24)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.06, 0.6))
	var r := panel
	KitUI.slab(self, r, Color(0.03, 0.05, 0.12, 0.97), 22.0, 21)
	var gr := Rect2(r.position.x + r.size.x * 0.56, r.position.y + 70, r.size.x * 0.4, r.size.y - 150)
	ArenaStyle.halo(self, gr.get_center(), gr.size.x * 0.6, KitUI.CYAN, 0.5 + 0.1 * sin(t * 2.0))
	if globe:
		var ts := globe.get_size()
		var sc := minf(gr.size.x / ts.x, gr.size.y / ts.y)
		var d := ts * sc
		draw_texture_rect(globe, Rect2(gr.position + (gr.size - d) * 0.5, d), false)
	KitUI.icon(self, "globe", r.position + Vector2(64, 56), 46, KitUI.CYAN)
	KitUI.txt(self, r.position + Vector2(100, 74), "MODO ONLINE", 48, KitUI.WHITE, 7)
	var on: bool = Online.connected
	var sy := r.end.y - 40
	draw_circle(Vector2(r.position.x + 52, sy - 7), 7, KitUI.GREEN if on else Color(0.5, 0.5, 0.55))
	KitUI.txt(self, Vector2(r.position.x + 68, sy), "SERVIDOR: CONECTADO" if on else "SERVIDOR: SIN CONEXIÓN", 20, KitUI.WHITE, 4)
