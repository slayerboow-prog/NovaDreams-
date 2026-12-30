class_name KitUI
extends RefCounted
## Estilo visual de los menús (hoja de referencia del usuario): pinceladas negras rasgadas,
## amarillo, azul eléctrico y magenta, y tipografía deportiva condensada en cursiva.
## Solo funciones de dibujo y controles reutilizables (botón de fila y tarjeta inclinada).

const YEL := Color("f5b928")
const CYAN := Color("27c8ff")
const MAG := Color("d43cff")
const INK := Color(0.035, 0.035, 0.05)
const WHITE := Color("f4f6ff")
const GREY := Color(0.72, 0.74, 0.8)
const GREEN := Color("3ef08a")

static var _brush: Texture2D
static var _glow: Texture2D

## Letra de los menús: la de los rótulos de las misiones (Saira, ver TituloCine). Los títulos van en cursiva y metal
## (KitUI.Rotulo); todo lo demás, recto, como el marcador. Este corte ocupa lo que ocupaba la letra anterior.
static func fi(weight := 800) -> Font:
	return TituloCine.ancha(false, mini(weight, 760), 75, 0)

## Título de una pantalla (Ajustes, Logros…): el mismo rótulo de metal, como hijo de quien lo dibuja. Se llama desde _draw
static func titulo(ci: Control, pos: Vector2, s: String, cuerpo: int, ancho := 600.0) -> Rotulo:
	var r := ci.get_node_or_null("Titulo") as Rotulo
	if r == null:
		r = Rotulo.new()
		r.name = "Titulo"
		ci.add_child(r)
	r.pon(s, cuerpo, ancho, false)
	r.position = pos
	return r

static func tw(s: String, size: int, weight := 800) -> float:
	return fi(weight).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Texto con contorno negro opcional (como los rótulos de la hoja)
static func txt(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, outline := 0,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, weight := 800) -> void:
	var f := fi(weight)
	if outline > 0:
		ci.draw_string_outline(f, pos, s, align, width, size, outline, Color(0, 0, 0, 0.92 * col.a))
	else:
		ci.draw_string(f, pos + Vector2(0, maxf(1.5, size * 0.06)), s, align, width, size, Color(0, 0, 0, 0.55 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

static func brush_tex() -> Texture2D:
	if _brush == null:
		_brush = load("res://assets/ui/hud_brush.png")
	return _brush

static func glow_tex() -> Texture2D:
	if _glow == null:
		_glow = load("res://assets/ui/hud_brush_glow.png")
	return _glow

## Fondo liso y translúcido detrás de un texto o un botón (estilo minimalista: sin pinceladas ni brillos)
static func brush(ci: CanvasItem, r: Rect2, col: Color, glow := false) -> void:
	if not glow:
		ci.draw_rect(r, Color(col, col.a * (0.62 if col.get_luminance() < 0.1 else 1.0)))

## Bloque inclinado de bordes limpios (paneles grandes)
static func slab(ci: CanvasItem, r: Rect2, col: Color, k := 22.0, seed_ := 1) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 14
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in n + 1:                                    # borde de arriba
		var x := lerpf(r.position.x + k, r.end.x + 4.0, float(i) / n)
		pts.append(Vector2(x, r.position.y + 0.0))
	for i in 6:                                        # lado derecho mordido
		var y := lerpf(r.position.y, r.end.y, float(i + 1) / 7.0)
		pts.append(Vector2(lerpf(r.end.x + 4.0, r.end.x - k, float(i + 1) / 7.0) + 0.0, y))
	for i in n + 1:                                    # borde de abajo
		var x := lerpf(r.end.x - k, r.position.x - 4.0, float(i) / n)
		pts.append(Vector2(x, r.end.y + 0.0))
	for i in 6:
		var y := lerpf(r.end.y, r.position.y, float(i + 1) / 7.0)
		pts.append(Vector2(lerpf(r.position.x - 4.0, r.position.x + k, float(i + 1) / 7.0) + 0.0, y))
	ArenaStyle.shadow(ci, pts, 0.9, 10.0)
	ci.draw_colored_polygon(pts, col)
	return pts

## Fondo de pantalla: deja ver la ciudad con viñeta morada y oscurecida a la izquierda
static func backdrop(ci: CanvasItem, size: Vector2, left := 0.75) -> void:
	var w := size.x
	ArenaStyle.hgrad(ci, PackedVector2Array([Vector2.ZERO, Vector2(w * 0.55, 0), Vector2(w * 0.55, size.y), Vector2(0, size.y)]),
		Color(0.02, 0.01, 0.06, left), Color(0.02, 0.01, 0.06, 0.15))
	ArenaStyle.vgrad(ci, PackedVector2Array([Vector2(0, size.y * 0.6), Vector2(w, size.y * 0.6), size, Vector2(0, size.y)]),
		Color(0.12, 0.02, 0.2, 0.0), Color(0.12, 0.02, 0.2, 0.6))
	ArenaStyle.vgrad(ci, PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, 170), Vector2(0, 170)]),
		Color(0.04, 0.02, 0.12, 0.85), Color(0.04, 0.02, 0.12, 0.0))

## Corona (marca del juego)
static func crown(ci: CanvasItem, c: Vector2, s: float, col := YEL) -> void:
	var h := s * 0.62
	var pts := PackedVector2Array([c + Vector2(-s * 0.5, h * 0.5), c + Vector2(-s * 0.56, -h * 0.45), c + Vector2(-s * 0.24, -h * 0.05),
		c + Vector2(0, -h * 0.62), c + Vector2(s * 0.24, -h * 0.05), c + Vector2(s * 0.56, -h * 0.45), c + Vector2(s * 0.5, h * 0.5)])
	var out := PackedVector2Array()
	for p in pts:
		out.append(c + (p - c) * 1.16)
	ci.draw_colored_polygon(out, INK)
	ci.draw_colored_polygon(pts, col)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.5, h * 0.36), Vector2(s, h * 0.18)), col.darkened(0.25))
	for k in [-0.56, 0.0, 0.56]:
		ci.draw_circle(c + Vector2(s * k, -h * (0.62 if k == 0.0 else 0.45) - s * 0.06), s * 0.07, col)

static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, Color("b87a00"))
	ci.draw_circle(c + Vector2(-r * 0.06, -r * 0.06), r * 0.86, Color("ffcc2e"))
	ci.draw_circle(c, r * 0.58, Color("e8a400"))
	ArenaStyle.star(ci, c, r * 0.42, Color("fff1a6"))

static func star(ci: CanvasItem, c: Vector2, r: float, col := YEL) -> void:
	ArenaStyle.star(ci, c + Vector2(0, r * 0.12), r * 1.12, Color(0, 0, 0, 0.7))
	ArenaStyle.star(ci, c, r, col)

## Iconos de línea (blancos sobre las pinceladas)
static func icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.12)
	match name:
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.32, -s * 0.42), c + Vector2(s * 0.42, 0), c + Vector2(-s * 0.32, s * 0.42)]), col)
		"gear":
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(c + d * s * 0.28, c + d * s * 0.48, col, s * 0.16)
			Neon.ring(ci, c, s * 0.3, w * 1.4, col)
			ci.draw_circle(c, s * 0.1, col)
		"cart":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.36), c + Vector2(-s * 0.32, -s * 0.36), c + Vector2(-s * 0.18, s * 0.18),
				c + Vector2(s * 0.38, s * 0.18), c + Vector2(s * 0.48, -s * 0.22), c + Vector2(-s * 0.26, -s * 0.22)]), col, w, true)
			ci.draw_circle(c + Vector2(-s * 0.12, s * 0.38), s * 0.09, col)
			ci.draw_circle(c + Vector2(s * 0.3, s * 0.38), s * 0.09, col)
		"trophy":
			ArenaStyle.trophy(ci, c, s * 0.95, col)
		"exit":
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.05, -s * 0.46), c + Vector2(-s * 0.4, -s * 0.46), c + Vector2(-s * 0.4, s * 0.46), c + Vector2(s * 0.05, s * 0.46)]), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.12, 0), c + Vector2(s * 0.48, 0), col, w, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.28, -s * 0.2), c + Vector2(s * 0.48, 0), c + Vector2(s * 0.28, s * 0.2)]), col, w, true)
		"restart":
			ci.draw_arc(c, s * 0.36, -PI * 0.35, PI * 1.45, 18, col, w, true)
			var tip := c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s * 0.36
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.2, -s * 0.06), tip + Vector2(s * 0.08, -s * 0.2), tip + Vector2(s * 0.06, s * 0.12)]), col)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.02), c + Vector2(0, -s * 0.48), c + Vector2(s * 0.5, -s * 0.02)]), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.04), Vector2(s * 0.68, s * 0.48)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.09, s * 0.16), Vector2(s * 0.18, s * 0.28)), INK)
		"search":
			Neon.ring(ci, c + Vector2(-s * 0.08, -s * 0.08), s * 0.3, w * 1.2, col)
			ci.draw_line(c + Vector2(s * 0.14, s * 0.14), c + Vector2(s * 0.46, s * 0.46), col, w * 1.5, true)
		"friends":
			ci.draw_circle(c + Vector2(-s * 0.16, -s * 0.2), s * 0.16, col)
			ci.draw_circle(c + Vector2(s * 0.22, -s * 0.16), s * 0.13, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.48, s * 0.42), c + Vector2(-s * 0.38, s * 0.04), c + Vector2(s * 0.06, s * 0.04), c + Vector2(s * 0.16, s * 0.42)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.2, s * 0.36), c + Vector2(s * 0.12, s * 0.06), c + Vector2(s * 0.42, s * 0.06), c + Vector2(s * 0.5, s * 0.36)]), col)
		"chev_l":
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.18, -s * 0.4), c + Vector2(-s * 0.2, 0), c + Vector2(s * 0.18, s * 0.4)]), col, w * 1.3, true)
		"chev_r":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.18, -s * 0.4), c + Vector2(s * 0.2, 0), c + Vector2(-s * 0.18, s * 0.4)]), col, w * 1.3, true)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.4), Vector2(s * 0.22, s * 0.8)), col)
			ci.draw_rect(Rect2(c + Vector2(s * 0.1, -s * 0.4), Vector2(s * 0.22, s * 0.8)), col)
		"map":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.46, -s * 0.3), c + Vector2(-s * 0.16, -s * 0.42), c + Vector2(s * 0.16, -s * 0.3),
				c + Vector2(s * 0.46, -s * 0.42), c + Vector2(s * 0.46, s * 0.3), c + Vector2(s * 0.16, s * 0.42), c + Vector2(-s * 0.16, s * 0.3),
				c + Vector2(-s * 0.46, s * 0.42), c + Vector2(-s * 0.46, -s * 0.3)]), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.16, -s * 0.42), c + Vector2(-s * 0.16, s * 0.3), col, w * 0.7)
			ci.draw_line(c + Vector2(s * 0.16, -s * 0.3), c + Vector2(s * 0.16, s * 0.42), col, w * 0.7)
		"user":
			ci.draw_circle(c + Vector2(0, -s * 0.2), s * 0.2, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, s * 0.46), c + Vector2(-s * 0.3, s * 0.06), c + Vector2(s * 0.3, s * 0.06), c + Vector2(s * 0.4, s * 0.46)]), col)
		"crown":
			crown(ci, c, s, col)
		_:
			ArenaStyle.icon(ci, name, c, s, col)

## Contador de monedas (esquina superior derecha)
static func coin_chip(ci: CanvasItem, right: Vector2, coins: int, h := 42.0) -> Rect2:
	# Monedas + gemas + «+» sobre un fondo liso
	var k := h / 42.0
	var fs := int(26 * k)
	var s := fmt_int(coins)
	var g := fmt_int(int(SaveData.get("gems")) if SaveData.get("gems") != null else 0)
	var w := tw(s, fs) + tw(g, fs) + 150.0 * k
	var r := Rect2(right - Vector2(w, 0), Vector2(w, h))
	brush(ci, r.grow(6 * k), Color(INK, 0.7))
	coin(ci, r.position + Vector2(22, 21) * k, 15 * k)
	txt(ci, r.position + Vector2(44 * k, 31 * k), s, fs, WHITE)
	var gx := r.position.x + 58 * k + tw(s, fs)
	gem(ci, Vector2(gx + 14 * k, r.position.y + 21 * k), 14 * k)
	txt(ci, Vector2(gx + 34 * k, r.position.y + 31 * k), g, fs, WHITE)
	var c := Vector2(r.end.x - 18 * k, r.position.y + 21 * k)          # «+» fino
	ci.draw_line(c - Vector2(8, 0) * k, c + Vector2(8, 0) * k, YEL, maxf(2.0 * k, 1.0))
	ci.draw_line(c - Vector2(0, 8) * k, c + Vector2(0, 8) * k, YEL, maxf(2.0 * k, 1.0))
	return r

## Gema morada (moneda premium)
static func gem(ci: CanvasItem, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-r, -r * 0.35), c + Vector2(-r * 0.5, -r * 0.85), c + Vector2(r * 0.5, -r * 0.85), c + Vector2(r, -r * 0.35), c + Vector2(0, r)])
	ci.draw_colored_polygon(pts, Color("a43cff"))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.85), c + Vector2(r * 0.5, -r * 0.85), c + Vector2(r * 0.25, -r * 0.35), c + Vector2(-r * 0.25, -r * 0.35)]), Color("e9a8ff"))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.35), c + Vector2(-r * 0.25, -r * 0.35), c + Vector2(0, r)]), Color("d07bff"))

## Fondo ilustrado a pantalla completa (recorte de la hoja): cubre la pantalla anclado a la izquierda
static func art_bg(ci: CanvasItem, size: Vector2, tex: Texture2D, anchor_x := 0.0) -> void:
	if tex == null:
		backdrop(ci, size)
		return
	var ts := tex.get_size()
	var sc := maxf(size.y / ts.y, size.x / ts.x)
	var w := ts.x * sc
	var h := ts.y * sc
	ci.draw_texture_rect(tex, Rect2(Vector2((size.x - w) * anchor_x, (size.y - h) * 0.5), Vector2(w, h)), false)

static func fmt_int(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## Cabecera de pantalla «» TÍTULO »» con el icono a la izquierda
static func header(ci: CanvasItem, pos: Vector2, title: String, size := 40, ico := "chevrons") -> void:
	if ico == "chevrons":
		for k in 2:
			var x := pos.x + k * 13.0
			ci.draw_polyline(PackedVector2Array([Vector2(x, pos.y - size * 0.62), Vector2(x + 11, pos.y - size * 0.36), Vector2(x, pos.y - size * 0.1)]), YEL, 4.0, true)
		txt(ci, pos + Vector2(36, 0), title, size, WHITE, 6)
		var e := pos.x + 46 + tw(title, size)
		for k in 2:
			var x := e + k * 13.0
			ci.draw_polyline(PackedVector2Array([Vector2(x, pos.y - size * 0.62), Vector2(x + 11, pos.y - size * 0.36), Vector2(x, pos.y - size * 0.1)]), YEL, 4.0, true)
	else:
		icon(ci, ico, pos + Vector2(20, -size * 0.38), size * 0.8, YEL)
		txt(ci, pos + Vector2(48, 0), title, size, WHITE, 6)


## Botón de fila de menú: pincelada negra con icono y texto; el principal (o el que tiene el foco) va en amarillo.
class Btn:
	extends Control
	signal pressed
	var text := ""
	var icon := ""
	var primary := false
	var accent := YEL
	var tag := ""                 # etiqueta a la derecha (p. ej. PRÓXIMAMENTE)
	var font_size := 0
	var hover := false
	var down := false
	var enabled := true
	var t := 0.0

	func _init(t_ := "", ico := "", prim := false) -> void:
		text = t_
		icon = ico
		primary = prim
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		mouse_entered.connect(func():
			hover = true
			queue_redraw())
		mouse_exited.connect(func():
			hover = false
			down = false
			queue_redraw())

	func _process(dt: float) -> void:
		if primary and is_visible_in_tree():
			t += dt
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
					pressed.emit()
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var lit := primary or hover or down
		var r := Rect2(Vector2.ZERO, size)
		if down:
			r = r.grow(-2)
		var fs := font_size if font_size > 0 else int(size.y * 0.56)
		# minimalista: fondo liso, filo fino y el oro como único acento; se rellena al tocarlo
		var lleno := down or (hover and primary)
		draw_rect(r, accent if lleno else Color(KitUI.INK, 0.62 if primary else 0.40))
		if primary:
			draw_rect(r.grow(-0.75), accent, false, 1.5)
		else:
			draw_line(Vector2(r.position.x, r.end.y - 0.5), Vector2(r.end.x, r.end.y - 0.5), accent if lit else Color(1, 1, 1, 0.22), 1.0)
		var fg := KitUI.INK if lleno else (accent if lit else (KitUI.WHITE if enabled else Color(KitUI.GREY, 0.5)))
		var x := 18.0
		if icon != "":
			KitUI.icon(self, icon, Vector2(x + size.y * 0.32, size.y * 0.5), size.y * 0.56, fg)
			x += size.y * 0.78
		# el corte más ancho de la letra que quepa en el botón
		var f := KitUI.fi()
		if KitUI.tw(text, fs) > size.x - x - 14.0:
			fs = maxi(int(fs * (size.x - x - 14.0) / KitUI.tw(text, fs)), 8)
		var hueco := size.x - x - 22.0 - (KitUI.tw(tag, 15) + 24.0 if tag != "" else 0.0)
		for corte: int in [112, 100, 88]:
			var fa := TituloCine.ancha(false, 600, corte, int(fs * 0.06))
			if fa.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= hueco:
				f = fa
				break
		var pt := Vector2(x, size.y * 0.5 + fs * 0.36)
		draw_string(f, pt + Vector2(0, maxf(1.5, fs * 0.06)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.45 * fg.a if not lleno else 0.0))
		draw_string(f, pt, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
		if tag != "":
			var tw_ := KitUI.tw(tag, 15) + 18
			var tr := Rect2(size.x - tw_ - 12, size.y * 0.5 - 12, tw_, 24)
			KitUI.brush(self, tr, KitUI.MAG)
			KitUI.txt(self, tr.position + Vector2(9, 18), tag, 15, KitUI.WHITE, 0)


## Rótulo de los menús, igual que el de las misiones: el lugar arriba, en oro y espaciado; el título ancho, en cursiva y metal,
## sobre una línea de luz. Se encoge solo hasta caber en `ancho`.
class Rotulo:
	extends Control
	const ESTRECHO := 104               # si a lo ancho saldría muy pequeño, un corte algo más estrecho
	var lugar := ""
	var lineas: PackedStringArray = []
	var fs := 40
	var ancho := 200.0
	var centrado := true
	var apagado := false
	var alto := 0.0
	var _labels: Array[Label] = []
	var _mide: Array[float] = []
	var _clave := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## «CAP. 1\nTÍTULO», «BARCELONA\nLA RAMBLA» u «ORIGINS · THE BEGINNING»: lo primero es el lugar; lo demás, el título
	func pon(titulo: String, cuerpo: int, ancho_: float, centro := true, gris := false) -> void:
		var k := "%s|%d|%d|%s|%s" % [titulo, cuerpo, int(ancho_), centro, gris]
		if k == _clave:
			return
		_clave = k
		ancho = ancho_
		centrado = centro
		apagado = gris
		lugar = ""
		lineas = titulo.to_upper().split("\n")
		if lineas.size() == 1 and titulo.contains(" · "):
			lineas = titulo.to_upper().split(" · ")
			lugar = lineas[0]
			lineas.remove_at(0)
		elif lineas.size() > 1 and (lineas[0] == "BARCELONA" or lineas[0].begins_with("CAP.")):
			lugar = lineas[0]
			lineas.remove_at(0)
		var corte := 125
		fs = _cabe(cuerpo, corte)
		if fs < int(cuerpo * 0.62):
			corte = ESTRECHO
			fs = _cabe(cuerpo, corte)
		for l in _labels:
			l.queue_free()
		_labels.clear()
		_mide.clear()
		var f := TituloCine.ancha(true, 790, corte, int(fs * 0.012))
		var y := lugar_alto()
		for ln in lineas:
			var w := f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var st := LabelSettings.new()
			st.font = f
			st.font_size = fs
			st.font_color = Color.WHITE if not gris else Color(0.62, 0.64, 0.70)
			st.outline_size = maxi(int(fs * 0.06), 2)
			st.outline_color = Color(0.03, 0.04, 0.10, 0.6)
			st.shadow_size = maxi(int(fs * 0.10), 2)
			st.shadow_color = Color(0.0, 0.0, 0.05, 0.55)
			st.shadow_offset = Vector2(fs * 0.03, fs * 0.05)
			var l := Label.new()
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.label_settings = st
			l.text = ln
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.size = Vector2(w + fs, fs * 1.3)
			var h := l.get_minimum_size().y
			l.position = Vector2((ancho - w - fs) * 0.5 if centro else -fs * 0.5, y + fs * 0.5 - maxf(h, fs * 1.3) * 0.5)
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/salto/titulo.gdshader")
			m.set_shader_parameter("alto", maxf(h, fs * 1.3))
			m.set_shader_parameter("medio", (w + fs) * 0.5)
			m.set_shader_parameter("semi", maxf(w, 1.0))
			l.material = m
			add_child(l)
			_labels.append(l)
			_mide.append(w)
			y += fs * 1.02
		alto = y + fs * 0.30
		size = Vector2(ancho, alto)
		queue_redraw()

	func ancho_titulo() -> float:
		return _mide.max() if not _mide.is_empty() else 0.0

	func _cabe(cuerpo: int, corte: int) -> int:
		var f := TituloCine.ancha(true, 790, corte, 0)
		var w := 1.0
		for ln in lineas:
			w = maxf(w, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 1.02)
		return maxi(mini(cuerpo, int(ancho / w * 100.0)), 10)

	func _lugar_fs() -> int:
		return maxi(int(fs * 0.52), 13)

	func lugar_alto() -> float:
		return _lugar_fs() * 1.35 if lugar != "" else 0.0

	func _draw() -> void:
		var oro := TituloCine.ORO if not apagado else Color(0.62, 0.58, 0.45)
		if lugar != "":
			var fa := _lugar_fs()
			var la := TituloCine.ancha(false, 700, 108, int(fa * 0.30))
			var ta := la.get_string_size(lugar, HORIZONTAL_ALIGNMENT_LEFT, -1, fa).x - fa * 0.30
			var x := (ancho - ta) * 0.5 if centrado else 0.0
			draw_string_outline(la, Vector2(x, fa * 0.95), lugar, HORIZONTAL_ALIGNMENT_LEFT, -1, fa, maxi(int(fa * 0.22), 3), Color(0.03, 0.04, 0.10, 0.85))
			draw_string(la, Vector2(x, fa * 0.95), lugar, HORIZONTAL_ALIGNMENT_LEFT, -1, fa, oro)
			var raya := minf((ancho - ta) * 0.5 - fa * 0.9, fa * 2.6)       # las dos rayas a los lados, si caben
			if centrado and raya > fa * 0.5:
				for sg: float in [-1.0, 1.0]:
					var x0 := ancho * 0.5 + sg * (ta * 0.5 + fa * 0.6)
					draw_line(Vector2(x0, fa * 0.60), Vector2(x0 + sg * raya, fa * 0.60), oro, 1.6)
		if apagado or _mide.is_empty():
			return
		var w: float = _mide.max()
		var cx := ancho * 0.5 if centrado else w * 0.5
		var yl := alto - fs * 0.10
		for i in 14:                                                 # una línea de luz muy fina
			var k := pow(1.0 - i / 14.0, 1.2)
			for sg: float in [-1.0, 1.0]:
				draw_line(Vector2(cx + sg * w * 0.54 * i / 14.0, yl), Vector2(cx + sg * w * 0.54 * (i + 1) / 14.0, yl), Color(0.70, 0.86, 1.0, k * 0.9), 1.4)


## Tarjeta (modos y mundos): ilustración, filo fino, título en dos líneas y pie opcional.
class Card:
	extends Control
	signal pressed
	var title := ""
	var foot := ""                 # p. ej. «★ 0/60»
	var col := YEL
	var art := ""                  # dibujo de respaldo si no hay imagen
	var tex: Texture2D
	var locked := false
	var lock_text := "PRÓXIMAMENTE"
	var hover := false
	var down := false
	var t := 0.0
	var skew := 26.0
	var rotulo: Rotulo
	var art_top := false           # el arte ocupa solo la parte de arriba (miniaturas de la hoja)

	func _init(t_ := "", c := YEL, a := "") -> void:
		title = t_
		col = c
		art = a
		rotulo = Rotulo.new()
		add_child(rotulo)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func():
			hover = true)
		mouse_exited.connect(func():
			hover = false
			down = false)

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			t += dt
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
			if e.pressed:
				down = true
			elif down:
				down = false
				if Rect2(Vector2.ZERO, size).has_point(e.position):
					pressed.emit()
			accept_event()

	func _pts(r: Rect2) -> PackedVector2Array:
		return PackedVector2Array([r.position + Vector2(skew, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x, r.end.y)])

	func _draw() -> void:
		skew = 0.0
		var lift := -4.0 if hover and not locked else 0.0
		var r := Rect2(Vector2(0, lift), size)
		if down:
			r = r.grow(-3)
		var inner := _pts(r)
		draw_colored_polygon(inner, KitUI.INK)
		if tex:
			var uv := PackedVector2Array()
			var ts := tex.get_size()
			var asp := r.size.x / r.size.y
			var ua := minf(1.0, asp * ts.y / ts.x)      # recorte centrado que respeta la proporción
			var u0 := 0.5 - ua * 0.5
			var va := minf(1.0, ts.x / asp / ts.y)
			var v0 := 0.5 - va * 0.5
			for p in inner:
				var q := (p - r.position) / r.size
				uv.append(Vector2(u0 + q.x * ua, v0 + q.y * va))
			draw_colored_polygon(inner, Color(1, 1, 1) if not locked else Color(0.45, 0.45, 0.5), uv, tex)
		else:
			_draw_art(r, inner)
		# oscurecido abajo para el título
		var low := PackedVector2Array([Vector2(r.position.x + skew * 0.45, r.position.y + r.size.y * 0.55), Vector2(r.end.x - skew * 0.55, r.position.y + r.size.y * 0.55), inner[2], inner[3]])
		ArenaStyle.vgrad(self, low, Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.85))
		rotulo.pon(title, int(clampf(r.size.x * 0.17, 20.0, 46.0)), r.size.x * 0.90 - skew * 0.5, true, locked)
		rotulo.position = Vector2(r.position.x + r.size.x * 0.05, r.end.y - 14.0 - rotulo.alto - (36.0 if foot != "" else 0.0))
		draw_rect(r, TituloCine.ORO if hover and not locked else Color(1, 1, 1, 0.38), false, 2.0 if hover and not locked else 1.0)      # un filo fino, igual en todas
		if foot != "":
			var ff := mini(22, int(22.0 * (r.size.x - skew - 44.0) / maxf(KitUI.tw(foot, 22), 1.0)))      # que no se salga de la tarjeta
			var fw := KitUI.tw(foot, ff) + 40
			var fr := Rect2(r.position.x + (r.size.x - fw) * 0.5 - 6, r.end.y - 44, fw, 30)
			KitUI.star(self, fr.position + Vector2(16, 15), 10)
			KitUI.txt(self, fr.position + Vector2(32, 23), foot, ff, KitUI.WHITE)
		if locked:
			ArenaStyle.icon(self, "lock", r.get_center() + Vector2(0, -r.size.y * 0.12), 46, KitUI.WHITE)
			var lw := KitUI.tw(lock_text, 18) + 40
			var lr := Rect2(r.get_center() + Vector2(-lw * 0.5, -r.size.y * 0.12 + 34), Vector2(lw, 28))
			KitUI.txt(self, lr.position + Vector2(20, 21), lock_text, 18, KitUI.YEL)

	## Dibujo sencillo cuando no hay captura: cielo degradado, silueta y emblema
	func _draw_art(r: Rect2, inner: PackedVector2Array) -> void:
		var top := col.darkened(0.35)
		var bot := Color(0.06, 0.03, 0.12)
		match art:
			"mountain":
				top = Color("6aa8ff"); bot = Color("1a2140")
			"beach":
				top = Color("ffb36b"); bot = Color("1c6fa8")
			"industrial":
				top = Color("ffae5a"); bot = Color("3a2a2a")
			"city":
				top = Color("7d6bff"); bot = Color("1a1440")
		ArenaStyle.vgrad(self, inner, top, bot)
		var base := r.position.y + r.size.y * 0.7
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(art)
		match art:
			"mountain":
				var m := PackedVector2Array([Vector2(r.position.x, base), Vector2(r.position.x + r.size.x * 0.3, r.position.y + r.size.y * 0.3),
					Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.45), Vector2(r.position.x + r.size.x * 0.72, r.position.y + r.size.y * 0.22),
					Vector2(r.end.x, base)])
				for poly in Geometry2D.intersect_polygons(m, inner):
					draw_colored_polygon(poly, Color("dfe8ff"))
			"beach":
				ArenaStyle.halo(self, r.position + Vector2(r.size.x * 0.6, r.size.y * 0.32), r.size.x * 0.25, Color(1, 0.9, 0.5), 0.9)
				var sea := PackedVector2Array([Vector2(r.position.x, base - 20), Vector2(r.end.x, base - 26), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)])
				for poly in Geometry2D.intersect_polygons(sea, inner):
					draw_colored_polygon(poly, Color("1f8fc0"))
			"city", "industrial", "story", "free":
				var x := r.position.x
				while x < r.end.x:
					var bw := rng.randf_range(16, 34)
					var bh := rng.randf_range(r.size.y * 0.18, r.size.y * 0.5)
					var b := PackedVector2Array([Vector2(x, base), Vector2(x, base - bh), Vector2(x + bw, base - bh), Vector2(x + bw, base)])
					for poly in Geometry2D.intersect_polygons(b, inner):
						draw_colored_polygon(poly, Color(0.05, 0.04, 0.12, 0.85))
					x += bw + rng.randf_range(2, 8)
		var ico: String = {"story": "route", "free": "flip", "challenge": "timer", "online": "globe", "tricking": "flip", "water": "fall",
			"gym": "tower", "freestyle": "target", "circuit": "flag"}.get(art, "")
		if ico != "":
			ArenaStyle.halo(self, r.get_center() + Vector2(0, -r.size.y * 0.12), r.size.x * 0.42, col, 0.8)
			ArenaStyle.icon(self, ico, r.get_center() + Vector2(0, -r.size.y * 0.12), r.size.x * 0.42, KitUI.WHITE)
