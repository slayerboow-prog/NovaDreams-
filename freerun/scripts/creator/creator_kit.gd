class_name CK
## FREERUN CREATOR · kit visual.
## Paneles azul marino translúcidos con borde fino y esquinas redondeadas, amarillo para la
## acción principal, azul eléctrico para la secundaria, tipografía Barlow Condensed y una
## colección de iconos vectoriales (se dibujan a cualquier tamaño, sin texturas).

const NAVY := Color(0.055, 0.085, 0.16, 0.90)       # panel
const NAVY_DEEP := Color(0.035, 0.055, 0.11, 0.96)
const NAVY_SOFT := Color(0.11, 0.16, 0.27, 0.92)    # botón / celda
const NAVY_HI := Color(0.16, 0.23, 0.38, 0.95)      # botón pulsado
const EDGE := Color(0.45, 0.6, 0.9, 0.22)
const YEL := Color("ffc81f")
const BLUE := Color("1f8bff")
const CYAN := Color("27c8ff")
const GREEN := Color("2fd67a")
const RED := Color("ff4d4d")
const ORANGE := Color("ff9a2e")
const WHITE := Color("f4f7ff")
const GREY := Color(0.66, 0.72, 0.84)
const DIM := Color(0.45, 0.52, 0.66)
const AX_X := Color("ff3b3b")
const AX_Y := Color("38e05a")
const AX_Z := Color("2f7dff")

static var _fonts := {}
static var _sb := {}

## Barlow Condensed recta (los títulos grandes van en cursiva con italic()).
static func font(weight := 700) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var path := "res://assets/fonts/BarlowCondensed-%d.woff2" % weight
	var f: Font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	_fonts[weight] = f
	return f

static func italic(weight := 800) -> Font:
	return KitUI.fi(weight)

static func tw(s: String, size: int, weight := 700) -> float:
	return font(weight).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0, weight := 700, shadow := true) -> void:
	var f := font(weight)
	if shadow:
		ci.draw_string(f, pos + Vector2(0, maxf(1.0, size * 0.06)), s, align, width, size, Color(0, 0, 0, 0.5 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

## Texto centrado verticalmente dentro de r.
static func text_in(ci: CanvasItem, r: Rect2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, weight := 700) -> void:
	var f := font(weight)
	var asc := f.get_ascent(size)
	var dsc := f.get_descent(size)
	var y := r.position.y + (r.size.y + asc - dsc) * 0.5
	text(ci, Vector2(r.position.x, y), s, size, col, align, r.size.x, weight)

## Título deportivo en cursiva con contorno.
static func title(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, outline := 0, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := italic(800)
	if outline > 0:
		ci.draw_string_outline(f, pos, s, align, width, size, outline, Color(0.02, 0.03, 0.08, 0.95 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

static func panel(ci: CanvasItem, r: Rect2, k: float, bg := NAVY, edge := EDGE, radius := 12.0, shadow := true) -> void:
	var key := "%s|%s|%d|%s" % [bg, edge, int(radius * k), shadow]
	var sb: StyleBoxFlat = _sb.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = edge
		sb.set_border_width_all(maxi(1, int(1.2 * k)))
		sb.set_corner_radius_all(int(radius * k))
		sb.anti_aliasing = true
		if shadow:
			sb.shadow_color = Color(0, 0, 0, 0.35)
			sb.shadow_size = int(8 * k)
			sb.shadow_offset = Vector2(0, 2 * k)
		_sb[key] = sb
	ci.draw_style_box(sb, r)

## Rectángulo redondeado con degradado vertical (color por vértice)
static func rgrad(ci: CanvasItem, r: Rect2, rad: float, top: Color, bot: Color) -> void:
	rad = clampf(rad, 0.5, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var ctrs := [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad),
		Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)]
	for q in 4:
		for i in 6:
			var a := -PI * 0.5 + q * PI * 0.5 + i * PI * 0.1
			var v: Vector2 = ctrs[q] + Vector2(cos(a), sin(a)) * rad
			pts.append(v)
			cols.append(top.lerp(bot, clampf((v.y - r.position.y) / maxf(r.size.y, 1.0), 0.0, 1.0)))
	# abanico desde el centro: el degradado queda limpio en todo el panel
	var c := r.get_center()
	pts.append(c)
	cols.append(top.lerp(bot, 0.5))
	var idx := PackedInt32Array()
	for i in 24:
		idx.append_array([24, i, (i + 1) % 24])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)

## Panel principal del editor: sombra, degradado azul noche, filo claro arriba y borde metálico
static func glass(ci: CanvasItem, r: Rect2, k: float, radius := 14.0, edge := Color(0.55, 0.68, 0.95, 0.3), alpha := 0.93) -> void:
	panel(ci, r, k, Color(0.01, 0.02, 0.05, 0.25), Color(0, 0, 0, 0), radius, true)
	rgrad(ci, r, radius * k, Color(0.09, 0.135, 0.235, alpha), Color(0.03, 0.05, 0.1, minf(alpha + 0.04, 1.0)))
	panel(ci, r, k, Color(0, 0, 0, 0), edge, radius, false)
	var y := r.position.y + maxf(1.0, 1.4 * k)
	ci.draw_line(Vector2(r.position.x + radius * k, y), Vector2(r.end.x - radius * k, y), Color(0.75, 0.87, 1.0, 0.25), maxf(1.0, k))

## Degradado vertical (cabeceras y viñetas).
static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bot: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))

static func hgrad(ci: CanvasItem, r: Rect2, left: Color, right: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([left, right, right, left]))

static func fmt_t(t) -> String:
	if t == null:
		return "--:--.--"
	return ChallengePark.fmt(float(t))

static func diff_name(d: int) -> String:
	return ["", "FÁCIL", "MEDIO", "DIFÍCIL", "EXPERTO"][clampi(d, 1, 4)]

static func diff_color(d: int) -> Color:
	return [GREEN, GREEN, CYAN, ORANGE, RED][clampi(d, 1, 4)]

## Estrellas de valoración (0-5, admite medias).
static func stars(ci: CanvasItem, pos: Vector2, r: float, value: float, n := 5) -> void:
	for i in n:
		var c := pos + Vector2(i * r * 2.3 + r, 0)
		_star(ci, c, r, Color(1, 1, 1, 0.18))
		var fill := clampf(value - i, 0.0, 1.0)
		if fill > 0.0:
			_star(ci, c, r * (0.55 + 0.45 * fill), YEL)

static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)

# ================================================================== iconos

## Iconos vectoriales centrados en c, de lado s. Nombres:
## back undo redo copy paste trash save play gamepad rocket move rotate scale height dup multi
## group ungroup grid focus cube gear close plus pencil check star heart heart_o search folder
## clock trophy people user eye camera drop globe flame list layers lock tag chev_l chev_r
## arch plat park obst env func all
static func icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.6, s * 0.11)
	var h := s * 0.5
	match name:
		"back", "chev_l":
			var q := 0.55 if name == "back" else 0.35
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.15, -h * 0.75), c + Vector2(-h * q, 0), c + Vector2(h * 0.15, h * 0.75)]), col, w * 1.2, true)
			if name == "back":
				ci.draw_line(c + Vector2(-h * q, 0), c + Vector2(h * 0.85, 0), col, w * 1.2, true)
		"chev_r":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.15, -h * 0.75), c + Vector2(h * 0.35, 0), c + Vector2(-h * 0.15, h * 0.75)]), col, w * 1.2, true)
		"undo", "redo":
			# arco por arriba y punta hacia abajo en el extremo izquierdo (deshacer) o derecho (rehacer)
			var sg := -1.0 if name == "undo" else 1.0
			var ac := c + Vector2(0, h * 0.3)
			ci.draw_arc(ac, h * 0.65, PI, TAU, 18, col, w * 1.1, true)
			var tip := ac + Vector2(sg * h * 0.65, h * 0.38)
			ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-h * 0.36, -h * 0.4), tip + Vector2(h * 0.36, -h * 0.4)]), col)
		"copy", "dup":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.75, -h * 0.45), Vector2(h * 1.0, h * 1.2)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.3, -h * 0.85), Vector2(h * 1.0, h * 1.2)), col, false, w)
			if name == "dup":
				ci.draw_line(c + Vector2(h * 0.2, -h * 0.5), c + Vector2(h * 0.2, h * 0.0), col, w)
				ci.draw_line(c + Vector2(-h * 0.05, -h * 0.25), c + Vector2(h * 0.45, -h * 0.25), col, w)
		"paste":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.7, -h * 0.65), Vector2(h * 1.4, h * 1.5)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.35, -h * 0.85), Vector2(h * 0.7, h * 0.35)), col)
			ci.draw_line(c + Vector2(-h * 0.35, -h * 0.05), c + Vector2(h * 0.35, -h * 0.05), col, w * 0.8)
			ci.draw_line(c + Vector2(-h * 0.35, h * 0.35), c + Vector2(h * 0.2, h * 0.35), col, w * 0.8)
		"trash":
			ci.draw_line(c + Vector2(-h * 0.8, -h * 0.55), c + Vector2(h * 0.8, -h * 0.55), col, w)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.25, -h * 0.85), Vector2(h * 0.5, h * 0.3)), col, false, w * 0.8)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.4), c + Vector2(-h * 0.45, h * 0.85), c + Vector2(h * 0.45, h * 0.85), c + Vector2(h * 0.6, -h * 0.4)]), col, w, true)
			for xx in [-0.18, 0.18]:
				ci.draw_line(c + Vector2(h * xx, -h * 0.2), c + Vector2(h * xx, h * 0.6), col, w * 0.7)
		"save":
			ci.draw_rect(Rect2(c - Vector2(h * 0.8, h * 0.8), Vector2(h * 1.6, h * 1.6)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.45, -h * 0.8), Vector2(h * 0.9, h * 0.55)), col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.5, h * 0.15), Vector2(h * 1.0, h * 0.65)), col, false, w * 0.8)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.5, -h * 0.75), c + Vector2(h * 0.75, 0), c + Vector2(-h * 0.5, h * 0.75)]), col)
		"gamepad":
			var body := PackedVector2Array([c + Vector2(-h * 0.95, -h * 0.25), c + Vector2(-h * 0.55, -h * 0.55), c + Vector2(h * 0.55, -h * 0.55),
				c + Vector2(h * 0.95, -h * 0.25), c + Vector2(h * 0.85, h * 0.55), c + Vector2(h * 0.45, h * 0.45), c + Vector2(-h * 0.45, h * 0.45), c + Vector2(-h * 0.85, h * 0.55)])
			ci.draw_colored_polygon(body, col)
			var bg := Color(0.05, 0.08, 0.16)
			ci.draw_line(c + Vector2(-h * 0.62, -h * 0.05), c + Vector2(-h * 0.22, -h * 0.05), bg, w)
			ci.draw_line(c + Vector2(-h * 0.42, -h * 0.25), c + Vector2(-h * 0.42, h * 0.15), bg, w)
			ci.draw_circle(c + Vector2(h * 0.35, -h * 0.15), h * 0.1, bg)
			ci.draw_circle(c + Vector2(h * 0.55, h * 0.05), h * 0.1, bg)
		"rocket":
			var pts := PackedVector2Array([c + Vector2(h * 0.75, -h * 0.75), c + Vector2(h * 0.25, h * 0.35), c + Vector2(-h * 0.35, -h * 0.25)])
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(h * 0.8, -h * 0.8), c + Vector2(h * 0.45, h * 0.15), c + Vector2(-h * 0.05, h * 0.3), c + Vector2(-h * 0.3, h * 0.05), c + Vector2(-h * 0.15, -h * 0.45)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.3, -h * 0.25), c + Vector2(-h * 0.75, -h * 0.1), c + Vector2(-h * 0.45, -h * 0.5)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(h * 0.25, h * 0.3), c + Vector2(h * 0.1, h * 0.75), c + Vector2(h * 0.5, h * 0.45)]), col)
			ci.draw_line(c + Vector2(-h * 0.35, h * 0.35), c + Vector2(-h * 0.8, h * 0.8), col, w)
			ci.draw_circle(c + Vector2(h * 0.3, -h * 0.28), h * 0.13, Color(0.05, 0.08, 0.16))
			pts.clear()
		"move":
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ci.draw_line(c, c + d * h * 0.85, col, w)
				var tip: Vector2 = c + d * h * 0.95
				var side := Vector2(-d.y, d.x)
				ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * h * 0.32 + side * h * 0.25, tip - d * h * 0.32 - side * h * 0.25]), col)
		"rotate":
			ci.draw_arc(c, h * 0.68, -PI * 0.15, PI * 1.55, 22, col, w, true)
			var tp := c + Vector2(cos(-PI * 0.15), sin(-PI * 0.15)) * h * 0.68
			ci.draw_colored_polygon(PackedVector2Array([tp + Vector2(-h * 0.05, -h * 0.42), tp + Vector2(h * 0.32, h * 0.08), tp + Vector2(-h * 0.36, h * 0.1)]), col)
		"scale":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.85, -h * 0.05), Vector2(h * 0.9, h * 0.9)), col, false, w)
			ci.draw_line(c + Vector2(-h * 0.1, h * 0.1), c + Vector2(h * 0.8, -h * 0.8), col, w)
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.25, -h * 0.85), c + Vector2(h * 0.85, -h * 0.85), c + Vector2(h * 0.85, -h * 0.25)]), col, w, true)
		"height":
			ci.draw_line(c + Vector2(0, -h * 0.85), c + Vector2(0, h * 0.85), col, w)
			for sg in [-1.0, 1.0]:
				var tp2 := c + Vector2(0, sg * h * 0.95)
				ci.draw_colored_polygon(PackedVector2Array([tp2, tp2 + Vector2(-h * 0.32, -sg * h * 0.36), tp2 + Vector2(h * 0.32, -sg * h * 0.36)]), col)
			ci.draw_line(c + Vector2(-h * 0.8, h * 0.95), c + Vector2(h * 0.8, h * 0.95), col, w * 0.8)
		"multi":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.85, -h * 0.85), Vector2(h * 0.8, h * 0.8)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(h * 0.05, h * 0.05), Vector2(h * 0.8, h * 0.8)), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(h * 0.05, -h * 0.85), Vector2(h * 0.8, h * 0.8)), Color(col, 0.45), false, w * 0.7)
		"cursor":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.9), c + Vector2(h * 0.75, h * 0.2), c + Vector2(h * 0.12, h * 0.28), c + Vector2(-h * 0.6, h * 0.75)]), col)
			ci.draw_line(c + Vector2(h * 0.02, h * 0.2), c + Vector2(h * 0.36, h * 0.88), col, w * 1.8, true)
		"group", "ungroup":
			for o in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
				ci.draw_rect(Rect2(c + o * h - Vector2(h * 0.25, h * 0.25), Vector2(h * 0.5, h * 0.5)), col)
			if name == "group":
				ci.draw_rect(Rect2(c - Vector2(h, h), Vector2(h * 2, h * 2)), col, false, w * 0.7)
		"grid":
			for i in 4:
				var t := -h * 0.85 + i * h * 0.567
				ci.draw_line(c + Vector2(t, -h * 0.85), c + Vector2(t, h * 0.85), col, w * 0.7)
				ci.draw_line(c + Vector2(-h * 0.85, t), c + Vector2(h * 0.85, t), col, w * 0.7)
		"focus":
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var cc := c + Vector2(sx, sy) * h * 0.85
					ci.draw_line(cc, cc - Vector2(sx * h * 0.45, 0), col, w)
					ci.draw_line(cc, cc - Vector2(0, sy * h * 0.45), col, w)
			ci.draw_circle(c, h * 0.2, col)
		"cube", "plat", "all":
			var top := PackedVector2Array([c + Vector2(0, -h * 0.9), c + Vector2(h * 0.85, -h * 0.45), c + Vector2(0, 0), c + Vector2(-h * 0.85, -h * 0.45)])
			if name == "plat":
				top = PackedVector2Array([c + Vector2(0, -h * 0.7), c + Vector2(h * 0.95, -h * 0.25), c + Vector2(0, h * 0.2), c + Vector2(-h * 0.95, -h * 0.25)])
				ci.draw_colored_polygon(top, col)
				ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.95, -h * 0.25), c + Vector2(-h * 0.95, h * 0.1), c + Vector2(0, h * 0.55), c + Vector2(h * 0.95, h * 0.1), c + Vector2(h * 0.95, -h * 0.25)]), col, w, true)
			elif name == "all":
				for o2 in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45)]:
					ci.draw_rect(Rect2(c + o2 * h - Vector2(h * 0.36, h * 0.36), Vector2(h * 0.72, h * 0.72)), col)
			else:
				ci.draw_colored_polygon(top, col)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.85, -h * 0.45), c, c + Vector2(0, h * 0.95), c + Vector2(-h * 0.85, h * 0.5)]), Color(col, 0.7))
				ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(h * 0.85, -h * 0.45), c + Vector2(h * 0.85, h * 0.5), c + Vector2(0, h * 0.95)]), Color(col, 0.45))
		"arch":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.85, -h * 0.2), Vector2(h * 0.6, h * 1.05)), col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.1, -h * 0.85), Vector2(h * 0.95, h * 1.7)), col)
			var bgc := Color(0.05, 0.08, 0.16)
			for yy in [-0.6, -0.25, 0.1]:
				ci.draw_rect(Rect2(c + Vector2(h * 0.08, h * yy), Vector2(h * 0.22, h * 0.2)), bgc)
				ci.draw_rect(Rect2(c + Vector2(h * 0.45, h * yy), Vector2(h * 0.22, h * 0.2)), bgc)
		"ramp":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.95, h * 0.7), c + Vector2(h * 0.9, h * 0.7), c + Vector2(h * 0.9, -h * 0.55)]), col)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(h * 0.25, -h * 0.95), c + Vector2(-h * 0.6, h * 0.12), c + Vector2(-h * 0.04, h * 0.12)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.25, h * 0.95), c + Vector2(h * 0.6, -h * 0.12), c + Vector2(h * 0.04, -h * 0.12)]), col)
		"link":
			ci.draw_circle(c + Vector2(-h * 0.62, h * 0.4), h * 0.3, col)
			ci.draw_circle(c + Vector2(h * 0.62, -h * 0.4), h * 0.3, col)
			ci.draw_line(c + Vector2(-h * 0.5, h * 0.3), c + Vector2(h * 0.5, -h * 0.3), col, w * 1.2, true)
		"park":
			# atleta corriendo
			ci.draw_circle(c + Vector2(h * 0.25, -h * 0.72), h * 0.18, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(h * 0.15, -h * 0.45), c + Vector2(-h * 0.1, h * 0.1), c + Vector2(h * 0.35, h * 0.45), c + Vector2(h * 0.25, h * 0.9)]), col, w * 1.3, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.1, h * 0.1), c + Vector2(-h * 0.45, h * 0.5), c + Vector2(-h * 0.85, h * 0.45)]), col, w * 1.3, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.25), c + Vector2(h * 0.1, -h * 0.35), c + Vector2(h * 0.55, -h * 0.05), c + Vector2(h * 0.85, -h * 0.25)]), col, w * 1.2, true)
		"obst", "gear":
			var n := 8
			var pts2 := PackedVector2Array()
			for i in n * 2:
				var a := TAU * i / (n * 2)
				pts2.append(c + Vector2(cos(a), sin(a)) * (h * 0.92 if i % 2 == 0 else h * 0.7))
			ci.draw_colored_polygon(pts2, col)
			ci.draw_circle(c, h * 0.32, Color(0.05, 0.08, 0.16))
		"env":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 0.95), c + Vector2(h * 0.75, h * 0.35), c + Vector2(-h * 0.75, h * 0.35)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 0.5), c + Vector2(h * 0.9, h * 0.65), c + Vector2(-h * 0.9, h * 0.65)]), col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.12, h * 0.6), Vector2(h * 0.24, h * 0.35)), col)
		"func", "star":
			_star(ci, c, h * 0.95, col)
		"flag":
			ci.draw_line(c + Vector2(-h * 0.6, -h * 0.9), c + Vector2(-h * 0.6, h * 0.95), col, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.9), c + Vector2(h * 0.85, -h * 0.5), c + Vector2(-h * 0.6, -h * 0.05)]), col)
		"close":
			ci.draw_line(c + Vector2(-h * 0.65, -h * 0.65), c + Vector2(h * 0.65, h * 0.65), col, w * 1.3, true)
			ci.draw_line(c + Vector2(h * 0.65, -h * 0.65), c + Vector2(-h * 0.65, h * 0.65), col, w * 1.3, true)
		"plus":
			ci.draw_line(c + Vector2(-h * 0.75, 0), c + Vector2(h * 0.75, 0), col, w * 1.4)
			ci.draw_line(c + Vector2(0, -h * 0.75), c + Vector2(0, h * 0.75), col, w * 1.4)
		"minus":
			ci.draw_line(c + Vector2(-h * 0.75, 0), c + Vector2(h * 0.75, 0), col, w * 1.4)
		"pencil":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(h * 0.55, -h * 0.85), c + Vector2(h * 0.85, -h * 0.55), c + Vector2(-h * 0.45, h * 0.75), c + Vector2(-h * 0.75, h * 0.45)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.75, h * 0.45), c + Vector2(-h * 0.45, h * 0.75), c + Vector2(-h * 0.9, h * 0.9)]), col)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.7, 0), c + Vector2(-h * 0.2, h * 0.5), c + Vector2(h * 0.75, -h * 0.55)]), col, w * 1.5, true)
		"check_c":
			ci.draw_circle(c, h * 0.95, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.45, 0), c + Vector2(-h * 0.1, h * 0.35), c + Vector2(h * 0.5, -h * 0.35)]), Color(0.03, 0.08, 0.06), w * 1.4, true)
		"dot":
			ci.draw_circle(c, h * 0.45, col)
		"heart", "heart_o":
			var hp := PackedVector2Array()
			for i in 33:
				var t2 := TAU * i / 32.0
				var x := 16.0 * pow(sin(t2), 3)
				var y := -(13.0 * cos(t2) - 5.0 * cos(2 * t2) - 2.0 * cos(3 * t2) - cos(4 * t2))
				hp.append(c + Vector2(x, y + 2.0) * h / 17.0)
			if name == "heart":
				ci.draw_colored_polygon(hp, col)
			else:
				ci.draw_polyline(hp, col, w, true)
		"search":
			ci.draw_arc(c + Vector2(-h * 0.15, -h * 0.15), h * 0.55, 0, TAU, 24, col, w * 1.1, true)
			ci.draw_line(c + Vector2(h * 0.25, h * 0.25), c + Vector2(h * 0.85, h * 0.85), col, w * 1.5, true)
		"folder":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.9, -h * 0.65), c + Vector2(-h * 0.25, -h * 0.65), c + Vector2(-h * 0.05, -h * 0.4), c + Vector2(h * 0.9, -h * 0.4),
				c + Vector2(h * 0.9, h * 0.75), c + Vector2(-h * 0.9, h * 0.75)]), col)
		"clock":
			ci.draw_arc(c, h * 0.82, 0, TAU, 28, col, w, true)
			ci.draw_line(c, c + Vector2(0, -h * 0.52), col, w)
			ci.draw_line(c, c + Vector2(h * 0.4, 0), col, w)
		"timer":
			ci.draw_arc(c + Vector2(0, h * 0.1), h * 0.75, 0, TAU, 28, col, w * 1.1, true)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.22, -h * 0.98), Vector2(h * 0.44, h * 0.18)), col)
			ci.draw_line(c + Vector2(0, h * 0.1), c + Vector2(h * 0.3, -h * 0.3), col, w * 1.2)
		"trophy":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.6, -h * 0.85), c + Vector2(h * 0.6, -h * 0.85), c + Vector2(h * 0.45, -h * 0.05), c + Vector2(0, h * 0.25), c + Vector2(-h * 0.45, -h * 0.05)]), col)
			ci.draw_arc(c + Vector2(-h * 0.6, -h * 0.5), h * 0.28, PI * 0.5, PI * 1.5, 10, col, w)
			ci.draw_arc(c + Vector2(h * 0.6, -h * 0.5), h * 0.28, -PI * 0.5, PI * 0.5, 10, col, w)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.1, h * 0.2), Vector2(h * 0.2, h * 0.4)), col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.5, h * 0.6), Vector2(h * 1.0, h * 0.3)), col)
		"people", "user":
			ci.draw_circle(c + Vector2(0, -h * 0.4), h * 0.36, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.75, h * 0.9), c + Vector2(-h * 0.6, h * 0.2), c + Vector2(0, h * 0.02), c + Vector2(h * 0.6, h * 0.2), c + Vector2(h * 0.75, h * 0.9)]), col)
			if name == "people":
				ci.draw_circle(c + Vector2(h * 0.75, -h * 0.25), h * 0.26, Color(col, 0.6))
				ci.draw_circle(c + Vector2(-h * 0.75, -h * 0.25), h * 0.26, Color(col, 0.6))
		"eye":
			ci.draw_arc(c + Vector2(0, h * 0.55), h * 1.0, -PI * 0.82, -PI * 0.18, 16, col, w, true)
			ci.draw_arc(c + Vector2(0, -h * 0.55), h * 1.0, PI * 0.18, PI * 0.82, 16, col, w, true)
			ci.draw_circle(c, h * 0.28, col)
		"camera":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.9, -h * 0.5), Vector2(h * 1.8, h * 1.3)), col)
			ci.draw_rect(Rect2(c + Vector2(-h * 0.35, -h * 0.75), Vector2(h * 0.7, h * 0.3)), col)
			ci.draw_circle(c + Vector2(0, h * 0.15), h * 0.42, Color(0.05, 0.08, 0.16))
			ci.draw_circle(c + Vector2(0, h * 0.15), h * 0.25, col)
		"drop":
			ci.draw_line(c + Vector2(0, -h * 0.9), c + Vector2(0, h * 0.4), col, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, h * 0.55), c + Vector2(-h * 0.38, h * 0.1), c + Vector2(h * 0.38, h * 0.1)]), col)
			ci.draw_line(c + Vector2(-h * 0.85, h * 0.85), c + Vector2(h * 0.85, h * 0.85), col, w * 1.2)
		"globe":
			ci.draw_arc(c, h * 0.85, 0, TAU, 28, col, w, true)
			ci.draw_line(c + Vector2(-h * 0.85, 0), c + Vector2(h * 0.85, 0), col, w * 0.8)
			ci.draw_arc(c, h * 0.85, -PI * 0.5, PI * 0.5, 14, col, w * 0.8, true)
			var pe := PackedVector2Array()
			for i in 15:
				var a2 := -PI * 0.5 + PI * i / 14.0
				pe.append(c + Vector2(cos(a2) * h * 0.38, sin(a2) * h * 0.85))
			ci.draw_polyline(pe, col, w * 0.8, true)
			var pw := PackedVector2Array()
			for p in pe:
				pw.append(Vector2(2 * c.x - p.x, p.y))
			ci.draw_polyline(pw, col, w * 0.8, true)
		"flame":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 0.95), c + Vector2(h * 0.35, -h * 0.35), c + Vector2(h * 0.7, h * 0.1), c + Vector2(h * 0.6, h * 0.6),
				c + Vector2(0, h * 0.95), c + Vector2(-h * 0.6, h * 0.6), c + Vector2(-h * 0.7, h * 0.15), c + Vector2(-h * 0.35, -h * 0.1), c + Vector2(-h * 0.15, -h * 0.45)]), col)
		"list":
			for yy2 in [-0.6, 0.0, 0.6]:
				ci.draw_circle(c + Vector2(-h * 0.7, h * yy2), h * 0.12, col)
				ci.draw_line(c + Vector2(-h * 0.4, h * yy2), c + Vector2(h * 0.85, h * yy2), col, w)
		"bars":
			for i in 4:
				var bh := h * (0.5 + i * 0.4)
				ci.draw_rect(Rect2(c + Vector2(-h * 0.9 + i * h * 0.48, h * 0.9 - bh), Vector2(h * 0.34, bh)), col)
		"tag":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.9, -h * 0.4), c + Vector2(h * 0.4, -h * 0.4), c + Vector2(h * 0.9, 0), c + Vector2(h * 0.4, h * 0.4), c + Vector2(-h * 0.9, h * 0.4)]), col)
			ci.draw_circle(c + Vector2(h * 0.35, 0), h * 0.1, Color(0.05, 0.08, 0.16))
		"lock":
			ci.draw_rect(Rect2(c + Vector2(-h * 0.65, -h * 0.1), Vector2(h * 1.3, h * 1.0)), col)
			ci.draw_arc(c + Vector2(0, -h * 0.15), h * 0.42, PI, TAU, 12, col, w * 1.2)
		"layers":
			for i in 3:
				var yo := -h * 0.55 + i * h * 0.45
				ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.9, yo), c + Vector2(0, yo - h * 0.35), c + Vector2(h * 0.9, yo), c + Vector2(0, yo + h * 0.35), c + Vector2(-h * 0.9, yo)]), col, w * 0.9, true)
		"swap":
			icon(ci, "chev_l", c + Vector2(-h * 0.3, 0), s * 0.7, col)
			icon(ci, "chev_r", c + Vector2(h * 0.3, 0), s * 0.7, col)
		_:
			ci.draw_circle(c, h * 0.4, col)

# ================================================================== botón

## Botón táctil: panel redondeado + icono + texto. Estilos: "nav" (azul marino), "pri" (amarillo),
## "sec" (azul eléctrico), "ghost" (sin fondo), "danger" (rojo al confirmar), "chip" (pastilla).
class B:
	extends Control
	signal pressed
	var label := ""
	var ico := ""
	var style := "nav"
	var on := false                    # activo / seleccionado
	var enabled := true
	var sub := ""                      # texto pequeño bajo el icono (botones de barra)
	var font_size := 16
	var k := 1.0
	var radius := 10.0
	var _down := false
	var _press_t := 0.0
	var _start := Vector2.ZERO

	func _init(t := "", i := "", st := "nav") -> void:
		label = t
		ico = i
		style = st
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _process(dt: float) -> void:
		var target := 1.0 if _down else 0.0
		if absf(_press_t - target) > 0.01:
			_press_t = move_toward(_press_t, target, dt * 9.0)
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if not enabled:
			return
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or e is InputEventScreenTouch:
			if e.pressed:
				_down = true
				_start = e.position
			elif _down:
				_down = false
				if Rect2(Vector2.ZERO, size).grow(8).has_point(e.position):
					pressed.emit()
			accept_event()
			queue_redraw()
		elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _down:
			if e.position.distance_to(_start) > 30.0 * k:
				_down = false                  # se estaba desplazando una lista
				queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sq := 1.0 - 0.04 * _press_t
		draw_set_transform(size * (1.0 - sq) * 0.5, 0.0, Vector2(sq, sq))
		var a := 1.0 if enabled else 0.4
		var bg: Color
		var fg := CK.WHITE
		var edge := Color(1, 1, 1, 0.10)
		match style:
			"pri":
				bg = CK.YEL
				fg = Color(0.06, 0.07, 0.12)
				edge = Color(1, 0.95, 0.6, 0.6)
			"sec":
				bg = CK.BLUE
				edge = Color(0.6, 0.85, 1, 0.5)
			"danger":
				bg = Color(0.75, 0.16, 0.18)
				edge = Color(1, 0.6, 0.6, 0.5)
			"ghost":
				bg = Color(0, 0, 0, 0)
				edge = Color(0, 0, 0, 0)
			"tool":
				bg = CK.BLUE if on else Color(0, 0, 0, 0)
				edge = Color(0.7, 0.9, 1, 0.7) if on else Color(0, 0, 0, 0)
			"chip":
				bg = CK.YEL if on else CK.NAVY_SOFT
				fg = Color(0.06, 0.07, 0.12) if on else CK.WHITE
				edge = Color(1, 1, 1, 0.12)
			_:
				bg = CK.NAVY_HI if on else CK.NAVY_SOFT
				if on:
					edge = Color(CK.YEL, 0.85)
		if _press_t > 0.0 and style != "ghost":
			bg = bg.lightened(0.12 * _press_t)
		if style == "ghost" or (style == "tool" and not on):
			if _press_t > 0.0:
				CK.panel(self, r, k, Color(1, 1, 1, 0.12 * _press_t), Color(0, 0, 0, 0), radius, false)
		else:
			# volumen: degradado, canto inferior oscuro y filo de luz arriba
			var strong := style in ["pri", "sec", "danger", "tool"]
			CK.panel(self, r, k, Color(bg.darkened(0.45), bg.a * a), Color(0, 0, 0, 0), radius, strong and enabled)
			var face := Rect2(r.position, Vector2(r.size.x, r.size.y - (3.0 if strong else 2.0) * k * (1.0 - _press_t)))
			CK.rgrad(self, face, radius * k, Color(bg.lightened(0.2 if strong else 0.07), bg.a * a), Color(bg.darkened(0.12 if strong else 0.2), bg.a * a))
			CK.panel(self, face, k, Color(0, 0, 0, 0), Color(edge, edge.a * a), radius, false)
		if style == "nav" and on:
			fg = CK.YEL
		fg.a *= a
		var fs := font_size
		if sub != "":
			# icono arriba, etiqueta debajo (barra de herramientas)
			var isz := minf(size.y * 0.42, size.x * 0.46)
			CK.icon(self, ico, Vector2(size.x * 0.5, size.y * 0.36), isz, fg)
			var sfs := fs
			while sfs > 8 and CK.tw(sub, sfs, 700) > size.x - 6.0 * k:
				sfs -= 1
			CK.text(self, Vector2(0, size.y * 0.87), sub, sfs, Color(fg, fg.a * 0.95), HORIZONTAL_ALIGNMENT_CENTER, size.x, 700, false)
		elif label == "":
			CK.icon(self, ico, size * 0.5, minf(size.x, size.y) * 0.52, fg)
		else:
			var isz2 := size.y * 0.46
			var tw2 := CK.tw(label, fs, 700)
			var total := tw2 + (isz2 + 8.0 * k if ico != "" else 0.0)
			var x0 := maxf((size.x - total) * 0.5, 8.0 * k)
			if ico != "":
				CK.icon(self, ico, Vector2(x0 + isz2 * 0.5, size.y * 0.5), isz2, fg)
				x0 += isz2 + 8.0 * k
			CK.text_in(self, Rect2(x0, 0, size.x - x0, size.y), label, fs, fg, HORIZONTAL_ALIGNMENT_LEFT)
		draw_set_transform(Vector2.ZERO)

## Botón de paso (− / +): un toque da un paso; mantenido, repite. `tick` por paso, `done` al soltar.
class Hold:
	extends B
	signal tick
	signal done
	var _held := 0.0
	var _was := false

	func _process(dt: float) -> void:
		super._process(dt)
		if _down and not _was:
			_was = true
			_held = -0.38
			tick.emit()
		elif _down:
			_held += dt
			while _held > 0.07:
				_held -= 0.07
				tick.emit()
		elif _was:
			_was = false
			_finish.call_deferred()

	func _gui_input(e: InputEvent) -> void:
		var before := _down
		super._gui_input(e)
		if before and not _down and not _was:
			tick.emit()               # toque más corto que un fotograma
			_finish.call_deferred()

	# diferido: al terminar se rehace el panel, y con él se libera este mismo botón
	func _finish() -> void:
		done.emit()

## Palanca táctil del visor: `value` en −1..1
class Stick:
	extends Control
	var value := Vector2.ZERO
	var k := 1.0
	var _on := false

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			_on = e.pressed
			_aim(e.position)
			accept_event()
		elif _on and (e is InputEventScreenDrag or e is InputEventMouseMotion):
			_aim(e.position)
			accept_event()

	func _aim(p: Vector2) -> void:
		var r := size.x * 0.5
		value = ((p - size * 0.5) / (r * 0.62)).limit_length(1.0) if _on else Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := size.x * 0.5
		draw_circle(c, r, Color(0.03, 0.06, 0.13, 0.55))
		draw_arc(c, r - k, 0, TAU, 48, Color(0.7, 0.85, 1.0, 0.45), 2.0 * k, true)
		for i in 4:
			var d := Vector2.RIGHT.rotated(i * PI * 0.5)
			var n := d.orthogonal()
			var t := c + d * r * 0.84
			draw_colored_polygon(PackedVector2Array([t, t - d * r * 0.14 + n * r * 0.12, t - d * r * 0.14 - n * r * 0.12]), Color(1, 1, 1, 0.75))
		var h := c + value * r * 0.42
		draw_circle(h + Vector2(0, 2 * k), r * 0.42, Color(0, 0, 0, 0.35))
		draw_circle(h, r * 0.42, Color(0.2, 0.28, 0.44, 0.95) if not _on else CK.BLUE)
		draw_arc(h, r * 0.42, 0, TAU, 36, Color(0.85, 0.93, 1.0, 0.7), 1.8 * k, true)

# ================================================================== lista con desplazamiento

## Zona recortada con desplazamiento vertical por arrastre (dedo o rueda). Los hijos van dentro de
## `content`; `content_h` es el alto total. Un arrastre corto sigue siendo un toque para los botones.
class Scroll:
	extends Control
	var content: Control
	var content_h := 0.0
	var off := 0.0
	var _drag := false
	var _y0 := 0.0
	var _vel := 0.0
	var _id := -1

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		content = Control.new()
		content.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(content)

	func max_off() -> float:
		return maxf(content_h - size.y, 0.0)

	func scroll_to(v: float) -> void:
		off = clampf(v, 0.0, max_off())
		content.position.y = -off
		queue_redraw()

	func _process(dt: float) -> void:
		if not _drag and absf(_vel) > 1.0:
			scroll_to(off + _vel * dt)
			_vel = lerpf(_vel, 0.0, 1.0 - exp(-dt * 5.0))

	## Recibe también los eventos que pasan por los botones hijos (se llama desde _input).
	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		var gp := get_global_rect()
		if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT):
			if e.pressed and gp.has_point(e.position):
				_drag = true
				_y0 = e.position.y
				_vel = 0.0
				_id = e.index if e is InputEventScreenTouch else -2
			elif not e.pressed and _drag:
				_drag = false
		elif e is InputEventScreenDrag or e is InputEventMouseMotion:
			if _drag and (e is InputEventMouseMotion or e.index == _id):
				var dy: float = e.relative.y
				if absf(e.position.y - _y0) > 12.0:
					scroll_to(off - dy)
					_vel = -dy / maxf(get_process_delta_time(), 0.008)
		elif e is InputEventMouseButton and e.pressed and gp.has_point(e.position):
			if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				scroll_to(off + 60.0)
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
				scroll_to(off - 60.0)

	func _draw() -> void:
		if max_off() > 0.0:
			var h := size.y * size.y / content_h
			var y := (size.y - h) * off / max_off()
			draw_rect(Rect2(size.x - 3, y, 3, h), Color(1, 1, 1, 0.25))

# ================================================================== botón dibujado a medida

## Zona táctil con el mismo comportamiento que B (toque, anulación al desplazar, animación de
## pulsado) pero que se pinta con `painter.call(self, pulsado 0..1)`: tarjetas, miniaturas, celdas.
class Card:
	extends B
	var painter: Callable
	var data = null

	func _draw() -> void:
		var sq := 1.0 - 0.03 * _press_t
		draw_set_transform(size * (1.0 - sq) * 0.5, 0.0, Vector2(sq, sq))
		if painter.is_valid():
			painter.call(self, _press_t)
		draw_set_transform(Vector2.ZERO)

## Imagen recortada para llenar r (como «cover» en CSS), con esquinas en el color de fondo.
static func cover_tex(ci: CanvasItem, tex: Texture2D, r: Rect2) -> void:
	if tex == null:
		return
	var ts := Vector2(tex.get_width(), tex.get_height())
	var s := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var src_size := r.size / s
	var src := Rect2((ts - src_size) * 0.5, src_size)
	ci.draw_texture_rect_region(tex, r, src)

## Imagen entera dentro de r, centrada.
static func fit_tex(ci: CanvasItem, tex: Texture2D, r: Rect2, mod := Color.WHITE) -> void:
	if tex == null:
		return
	var ts := Vector2(tex.get_width(), tex.get_height())
	var s := minf(r.size.x / ts.x, r.size.y / ts.y)
	ci.draw_texture_rect(tex, Rect2(r.position + (r.size - ts * s) * 0.5, ts * s), false, mod)

## Portada sustituta: degradado azul con rejilla en perspectiva e icono.
static func placeholder(ci: CanvasItem, r: Rect2, k: float, ico := "cube") -> void:
	vgrad(ci, r, Color(0.10, 0.18, 0.34), Color(0.03, 0.06, 0.13))
	var hz := r.position.y + r.size.y * 0.55
	for i in 9:
		var x := r.position.x + r.size.x * (i / 8.0)
		ci.draw_line(Vector2(r.get_center().x + (x - r.get_center().x) * 0.25, hz), Vector2(x, r.end.y), Color(0.3, 0.55, 1.0, 0.16), 1.0)
	for j in 5:
		var t := pow(j / 4.0, 1.8)
		var y := hz + (r.end.y - hz) * t
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.3, 0.55, 1.0, 0.16), 1.0)
	icon(ci, ico, r.get_center() - Vector2(0, r.size.y * 0.08), minf(r.size.x, r.size.y) * 0.3, Color(1, 1, 1, 0.35))

## Etiqueta tipo pastilla (estado, dificultad).
static func badge(ci: CanvasItem, pos: Vector2, s: String, size: int, bg: Color, fg := Color(0.05, 0.06, 0.1), k := 1.0) -> float:
	var w := tw(s, size, 800) + 14.0 * k
	var h := size * 1.55
	panel(ci, Rect2(pos, Vector2(w, h)), k, bg, Color(0, 0, 0, 0), h * 0.5 / k, false)
	ci.draw_string(font(800), pos + Vector2(7.0 * k, h * 0.5 + size * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fg)
	return w

## Texto recortado con «…» si no cabe en w.
static func clip(s: String, size: int, w: float, weight := 700) -> String:
	if tw(s, size, weight) <= w:
		return s
	var out := s
	while out.length() > 1 and tw(out + "…", size, weight) > w:
		out = out.left(out.length() - 1)
	return out + "…"

static func ago(unix: int) -> String:
	var d := int(Time.get_unix_time_from_system()) - unix
	if unix <= 0:
		return "—"
	if d < 60:
		return "hace un momento"
	if d < 3600:
		return "hace %d min" % (d / 60)
	if d < 86400:
		return "hace %d h" % (d / 3600)
	if d < 86400 * 30:
		return "hace %d días" % (d / 86400) if d >= 172800 else "ayer"
	var dt := Time.get_datetime_dict_from_unix_time(unix)
	return "%02d/%02d/%d" % [dt.day, dt.month, dt.year]
