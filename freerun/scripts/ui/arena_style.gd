class_name ArenaStyle
extends RefCounted
## Identidad visual de PROFECT ARENA (modo competitivo). Un único lenguaje para todo:
##   · formas CHAFLANADAS (esquinas cortadas en diagonal) e inclinadas, como el deporte de calle
##   · fondo azul noche profundo con haces de luz diagonales y textura de carbono
##   · cada modo con su color (FLIP ámbar, RACE cian eléctrico, BATTLE magenta), el oro para las
##     copas, verde y rojo solo para victoria y derrota
##   · tipografía Barlow Condensed (titulares y números) y Barlow (textos)
## Todo se dibuja con polígonos con degradado por vértice: nítido a cualquier resolución y barato.

# ------------------------------------------------------------------ paleta

const BG := Color("070b16")
const BG2 := Color("0c1324")
const PANEL := Color("0f1729")
const PANEL_HI := Color("18233d")
const LINE := Color(0.55, 0.65, 0.9, 0.18)
const TEXT := Color("f3f6ff")
const MUTED := Color(0.72, 0.77, 0.9, 0.72)
const DIM := Color(0.6, 0.66, 0.8, 0.45)
const GOLD := Color("ffc83d")
const GOLD_D := Color("b8860b")
const WIN := Color("3ef08a")
const LOSS := Color("ff4d5e")
const ME := Color("38e1ff")
const RIVAL := Color("ff5470")
const MODE_COL := {"flip": Color("ff8a2a"), "race": Color("22d3ee"), "freestyle": Color("c35bff")}

static func mode_color(m: String) -> Color:
	return MODE_COL.get(m, GOLD)

# ------------------------------------------------------------------ tipografía

static var _fonts := {}

## kind: "display" (800) · "head" (700) · "label" (600) · "cond" (500) · "body" (Barlow 500) · "bodyb" (600)
static func font(kind := "body") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var path: String = {"display": "BarlowCondensed-800", "head": "BarlowCondensed-700", "label": "BarlowCondensed-600",
		"cond": "BarlowCondensed-500", "body": "Barlow-500", "bodyb": "Barlow-600"}.get(kind, "Barlow-500")
	var f: Font = ThemeDB.fallback_font
	var full := "res://assets/fonts/%s.woff2" % path
	if ResourceLoader.exists(full):
		var ff := load(full) as FontFile
		if ff:
			ff.fallbacks = [ThemeDB.fallback_font]
			f = ff
	_fonts[kind] = f
	return f

static func text_w(s: String, kind: String, size: int) -> float:
	return font(kind).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Texto con sombra suave (no contorno): limpio y legible sobre cualquier fondo
static func text(ci: CanvasItem, pos: Vector2, s: String, kind: String, size: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, shadow := true) -> void:
	var f := font(kind)
	if shadow:
		ci.draw_string(f, pos + Vector2(0, maxf(1.5, size * 0.06)), s, align, width, size, Color(0, 0, 0, 0.55 * col.a))
	ci.draw_string(f, pos, s, align, width, size, col)

## Texto con espaciado entre letras (rótulos pequeños en mayúsculas)
static func caps(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, spacing := 1.6, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := font("label")
	var total := 0.0
	for ch in s:
		total += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing
	total -= spacing
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER and width > 0.0:
		x += (width - total) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and width > 0.0:
		x += width - total
	for ch in s:
		ci.draw_string(f, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + spacing

# ------------------------------------------------------------------ formas

## Rectángulo con dos esquinas cortadas (arriba-derecha y abajo-izquierda): la forma de la marca
static func chamfer(r: Rect2, c: float, all_corners := false) -> PackedVector2Array:
	var p := r.position
	var e := r.end
	if all_corners:
		return PackedVector2Array([p + Vector2(c, 0), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c),
			Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), Vector2(p.x, p.y + c)])
	return PackedVector2Array([p, Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), e, Vector2(p.x + c, e.y), Vector2(p.x, e.y - c)])

## Paralelogramo inclinado (botones, chips, barras)
static func skew(r: Rect2, k: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x, r.end.y)])

## Polígono con degradado vertical (arriba → abajo)
static func vgrad(ci: CanvasItem, pts: PackedVector2Array, top: Color, bottom: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for v in pts:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	var cols := PackedColorArray()
	for v in pts:
		cols.append(top.lerp(bottom, clampf((v.y - y0) / maxf(y1 - y0, 0.001), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)

## Polígono con degradado horizontal
static func hgrad(ci: CanvasItem, pts: PackedVector2Array, left: Color, right: Color) -> void:
	var x0 := INF
	var x1 := -INF
	for v in pts:
		x0 = minf(x0, v.x)
		x1 = maxf(x1, v.x)
	var cols := PackedColorArray()
	for v in pts:
		cols.append(left.lerp(right, clampf((v.x - x0) / maxf(x1 - x0, 0.001), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)

static func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 1.5) -> void:
	var c := pts.duplicate()
	c.append(pts[0])
	ci.draw_polyline(c, col, w, true)

static func offset(pts: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in pts:
		o.append(v + d)
	return o

static func shrink(pts: PackedVector2Array, k: float) -> PackedVector2Array:
	var c := Vector2.ZERO
	for v in pts:
		c += v
	c /= pts.size()
	var o := PackedVector2Array()
	for v in pts:
		var d := (v - c)
		o.append(v - d.normalized() * k)
	return o

## Sombra difusa bajo una forma (capas)
static func shadow(ci: CanvasItem, pts: PackedVector2Array, strength := 1.0, dist := 10.0) -> void:
	for k in 4:
		var a := 0.12 * strength * (1.0 - k * 0.22)
		ci.draw_colored_polygon(offset(pts, Vector2(0, dist * (0.4 + k * 0.25))), Color(0, 0, 0, a))

## Panel de la marca: sombra, cuerpo con degradado, brillo arriba, filo interior y franja de acento
static func panel(ci: CanvasItem, r: Rect2, accent: Color, c := 16.0, lit := 1.0, accent_strip := true) -> void:
	var pts := chamfer(r, c)
	shadow(ci, pts, 1.0)
	vgrad(ci, pts, PANEL_HI.lerp(accent.darkened(0.6), 0.18 * lit), PANEL.darkened(0.25))
	# brillo superior suave
	var top := chamfer(Rect2(r.position, Vector2(r.size.x, minf(r.size.y * 0.42, 90.0))), c)
	vgrad(ci, top, Color(1, 1, 1, 0.06 * lit), Color(1, 1, 1, 0.0))
	outline(ci, pts, Color(accent, 0.28 + 0.4 * lit), 1.5)
	outline(ci, shrink(pts, 3.0), Color(1, 1, 1, 0.04), 1.0)
	if accent_strip:
		var s := PackedVector2Array([r.position + Vector2(0, 10), r.position + Vector2(4, 10), Vector2(r.position.x + 4, r.end.y - c - 6), Vector2(r.position.x, r.end.y - c - 10)])
		ci.draw_colored_polygon(s, Color(accent, 0.85 * lit))
		glow_line(ci, r.position + Vector2(2, 14), Vector2(r.position.x + 2, r.end.y - c - 10), accent, 0.35 * lit)

## Línea con halo (varias pasadas anchas y translúcidas)
static func glow_line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, strength := 1.0, w := 2.0) -> void:
	for k in 3:
		ci.draw_line(a, b, Color(col, 0.12 * strength * (3 - k)), w + (2 - k) * 4.0, true)
	ci.draw_line(a, b, Color(col.lightened(0.3), 0.9 * minf(strength * 2.0, 1.0)), w, true)

## Halo radial (círculos concéntricos translúcidos)
static func halo(ci: CanvasItem, c: Vector2, r: float, col: Color, strength := 1.0) -> void:
	for k in 6:
		var f := 1.0 - k / 6.0
		ci.draw_circle(c, r * (0.35 + 0.65 * f), Color(col, 0.05 * strength * (1.0 + k * 0.3)))

## Barra de progreso inclinada con segmentos y brillo
static func progress(ci: CanvasItem, r: Rect2, f: float, col: Color, segments := 0, t := 0.0) -> void:
	var k := r.size.y * 0.6
	var bg := skew(r, k)
	ci.draw_colored_polygon(bg, Color(0, 0, 0, 0.45))
	outline(ci, bg, Color(1, 1, 1, 0.08), 1.0)
	f = clampf(f, 0.0, 1.0)
	if f > 0.002:
		var w := maxf(k * 1.5, r.size.x * f)
		var fill := skew(Rect2(r.position, Vector2(w, r.size.y)), k)
		hgrad(ci, fill, col.darkened(0.25), col.lightened(0.15))
		var sheen := skew(Rect2(r.position, Vector2(w, r.size.y * 0.45)), k * 0.45)
		ci.draw_colored_polygon(sheen, Color(1, 1, 1, 0.18))
		# destello que recorre la barra
		var sx := fmod(t * 0.6, 1.6) - 0.3
		if sx > 0.0 and sx < 1.0 and sx * r.size.x < w:
			var x := r.position.x + sx * r.size.x
			ci.draw_colored_polygon(skew(Rect2(Vector2(x, r.position.y), Vector2(14, r.size.y)), k), Color(1, 1, 1, 0.22))
		ci.draw_circle(Vector2(r.position.x + w - k * 0.5, r.get_center().y), r.size.y * 0.75, Color(col.lightened(0.4), 0.35))
	for s in range(1, segments):
		var x := r.position.x + r.size.x * float(s) / segments
		ci.draw_line(Vector2(x + k * 0.5, r.position.y + 1), Vector2(x - k * 0.5, r.end.y - 1), Color(0, 0, 0, 0.5), 2.0)

# ------------------------------------------------------------------ fondo animado

## Fondo de pantalla de la marca: azul noche, haces diagonales que se mueven despacio, rejilla de
## carbono muy sutil, motas de luz y viñeta. `tint` = color del modo seleccionado.
static func backdrop(ci: CanvasItem, size: Vector2, t: float, tint: Color, alpha := 0.94) -> void:
	var full := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	vgrad(ci, full, Color(BG2, alpha), Color(BG, alpha))
	# luz de color desde arriba a la derecha
	var glow := PackedVector2Array([Vector2(size.x * 0.45, 0), Vector2(size.x, 0), Vector2(size.x, size.y * 0.75)])
	ci.draw_polygon(glow, PackedColorArray([Color(tint, 0.0), Color(tint, 0.16), Color(tint, 0.0)]))
	# haces diagonales
	for k in 5:
		var x := fmod(k * 0.27 + t * 0.012 * (1.0 + k * 0.15), 1.4) - 0.2
		var w := size.x * (0.05 + 0.03 * (k % 3))
		var bx := x * size.x
		var beam := PackedVector2Array([Vector2(bx, 0), Vector2(bx + w, 0), Vector2(bx + w - size.y * 0.55, size.y), Vector2(bx - size.y * 0.55, size.y)])
		ci.draw_colored_polygon(beam, Color(1, 1, 1, 0.012 + 0.008 * (k % 2)))
	# rejilla de carbono
	var step := 46.0
	var gx := 0.0
	while gx < size.x + size.y:
		ci.draw_line(Vector2(gx, 0), Vector2(gx - size.y, size.y), Color(1, 1, 1, 0.012), 1.0)
		gx += step
	# motas
	for k in 26:
		var px := fmod(sin(k * 12.9898) * 43758.5453, 1.0)
		px = absf(px)
		var py := fmod(absf(sin(k * 78.233) * 12345.6789) + t * (0.01 + 0.004 * (k % 5)), 1.0)
		var a := 0.08 + 0.1 * absf(sin(t * 0.8 + k))
		ci.draw_circle(Vector2(px * size.x, (1.0 - py) * size.y), 1.2 + (k % 3) * 0.6, Color(tint.lerp(Color.WHITE, 0.6), a))
	# viñeta
	var vg := 0.5
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.25, 0), Vector2(size.x * 0.25, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(0, 0, 0, vg * 0.5), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, vg * 0.5)]))
	ci.draw_polygon(PackedVector2Array([Vector2(size.x * 0.75, 0), Vector2(size.x, 0), size, Vector2(size.x * 0.75, size.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, vg * 0.5), Color(0, 0, 0, vg * 0.5), Color(0, 0, 0, 0)]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.8), Vector2(size.x, size.y * 0.8), size, Vector2(0, size.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, vg * 0.6), Color(0, 0, 0, vg * 0.6)]))

# ------------------------------------------------------------------ iconos

## Copa: cuerpo con degradado dorado, asas, peana de dos niveles y reflejo
static func trophy(ci: CanvasItem, c: Vector2, s: float, col := GOLD) -> void:
	var w := maxf(1.6, s * 0.09)
	ci.draw_arc(c + Vector2(-0.42, -0.28) * s, 0.2 * s, PI * 0.45, PI * 1.55, 14, col.darkened(0.15), w, true)
	ci.draw_arc(c + Vector2(0.42, -0.28) * s, 0.2 * s, -PI * 0.55, PI * 0.55, 14, col.darkened(0.15), w, true)
	var cup := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		cup.append(c + Vector2(-cos(a) * 0.46, -0.55 + sin(a) * 0.62) * s)
	cup.append(c + Vector2(0.46, -0.55) * s)
	vgrad(ci, cup, col.lightened(0.35), col.darkened(0.3))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.3, -0.5) * s, c + Vector2(-0.14, -0.5) * s, c + Vector2(-0.18, -0.05) * s, c + Vector2(-0.27, -0.12) * s]), Color(1, 1, 1, 0.35))
	ci.draw_rect(Rect2(c + Vector2(-0.06, 0.06) * s, Vector2(0.12, 0.2) * s), col.darkened(0.2))
	vgrad(ci, PackedVector2Array([c + Vector2(-0.22, 0.26) * s, c + Vector2(0.22, 0.26) * s, c + Vector2(0.28, 0.36) * s, c + Vector2(-0.28, 0.36) * s]), col, col.darkened(0.3))
	vgrad(ci, PackedVector2Array([c + Vector2(-0.34, 0.36) * s, c + Vector2(0.34, 0.36) * s, c + Vector2(0.34, 0.48) * s, c + Vector2(-0.34, 0.48) * s]), col.darkened(0.15), col.darkened(0.45))

## Insignia de liga: escudo metálico con biselado, gema central, numeral romano, estrellas;
## alas desde Diamante, corona en Leyenda; brillo que pasa por encima
static func badge(ci: CanvasItem, c: Vector2, s: float, cups: int, t := 0.0) -> void:
	var li := CompData.league_index(cups)
	var L: Array = CompData.LEAGUES[li]
	var col: Color = L[2]
	var fam := CompData.league_family(cups)
	var tier := li % 3
	var name: String = L[0]
	var shield_pts := [Vector2(0, -1), Vector2(0.62, -0.84), Vector2(0.8, -0.5), Vector2(0.78, 0.1), Vector2(0.5, 0.6),
		Vector2(0, 0.98), Vector2(-0.5, 0.6), Vector2(-0.78, 0.1), Vector2(-0.8, -0.5), Vector2(-0.62, -0.84)]
	var sh := PackedVector2Array()
	for p in shield_pts:
		sh.append(c + p * s * 0.5)
	halo(ci, c, s * 0.75, col, 1.2 if fam >= 4 else 0.7)
	# alas (Diamante, Maestro, Leyenda)
	if fam >= 4:
		for sd in [-1.0, 1.0]:
			for k in 3:
				var y0 := -0.35 + k * 0.22
				var wing := PackedVector2Array([c + Vector2(sd * 0.62, y0) * s * 0.5, c + Vector2(sd * (1.25 - k * 0.12), y0 - 0.3 + k * 0.05) * s * 0.5,
					c + Vector2(sd * (1.12 - k * 0.12), y0 + 0.02) * s * 0.5, c + Vector2(sd * 0.7, y0 + 0.2) * s * 0.5])
				vgrad(ci, wing, col.lightened(0.45), col.darkened(0.35))
	# borde exterior oscuro + cuerpo metálico con degradado + bisel
	ci.draw_colored_polygon(offset(sh, Vector2(0, s * 0.04)), Color(0, 0, 0, 0.4))
	vgrad(ci, sh, col.lightened(0.25), col.darkened(0.55))
	var inner := shrink(sh, s * 0.07)
	vgrad(ci, inner, col.darkened(0.35), col.darkened(0.7))
	var face := shrink(sh, s * 0.12)
	vgrad(ci, face, col.lerp(Color.WHITE, 0.08).darkened(0.05), col.darkened(0.45))
	# mitad izquierda más clara (luz lateral)
	var half := PackedVector2Array([face[0], face[5]])
	half = PackedVector2Array([face[0], face[9], face[8], face[7], face[6], face[5]])
	ci.draw_colored_polygon(half, Color(1, 1, 1, 0.08))
	outline(ci, sh, col.lightened(0.55), maxf(1.5, s * 0.02))
	# gema
	var g := PackedVector2Array([c + Vector2(0, -0.3) * s, c + Vector2(0.15, -0.1) * s, c + Vector2(0, 0.14) * s, c + Vector2(-0.15, -0.1) * s])
	vgrad(ci, g, Color.WHITE.lerp(col, 0.25), col.darkened(0.2))
	ci.draw_colored_polygon(PackedVector2Array([g[0], g[1], c + Vector2(0, -0.1) * s]), Color(1, 1, 1, 0.3))
	outline(ci, g, Color(1, 1, 1, 0.55), maxf(1.0, s * 0.012))
	# numeral (I, II, III) o estrellas de Maestro/Leyenda
	if fam <= 4:
		var num: String = ["I", "II", "III"][tier]
		text(ci, c + Vector2(-s * 0.5, s * 0.36), num, "display", int(s * 0.17), Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER, s)
	var stars := 0 if fam <= 4 else (3 if fam == 5 else 5)
	for k in stars:
		var x := (float(k) - (stars - 1) * 0.5) * s * 0.14
		star(ci, c + Vector2(x, s * 0.27), s * 0.05, Color(1, 0.95, 0.75))
	# corona (Leyenda)
	if fam == 6:
		var cr := PackedVector2Array([c + Vector2(-0.3, -0.55) * s, c + Vector2(-0.3, -0.78) * s, c + Vector2(-0.15, -0.66) * s,
			c + Vector2(0, -0.86) * s, c + Vector2(0.15, -0.66) * s, c + Vector2(0.3, -0.78) * s, c + Vector2(0.3, -0.55) * s])
		vgrad(ci, cr, GOLD.lightened(0.3), GOLD_D)
	# destello que cruza el escudo
	var sx := fmod(t * 0.35, 2.2) - 0.6
	if sx > -0.4 and sx < 0.4:
		var band := PackedVector2Array([c + Vector2(sx - 0.05, -0.5) * s, c + Vector2(sx + 0.07, -0.5) * s, c + Vector2(sx - 0.15, 0.5) * s, c + Vector2(sx - 0.27, 0.5) * s])
		ci.draw_colored_polygon(band, Color(1, 1, 1, 0.16 * (1.0 - absf(sx) / 0.4)))

static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, col)

## Emblema de cada modo: hexágono con degradado del color del modo y pictograma propio
static func mode_emblem(ci: CanvasItem, mode: String, c: Vector2, s: float, t := 0.0, lit := 1.0) -> void:
	var col := mode_color(mode)
	var hexp := PackedVector2Array()
	for k in 6:
		var a := PI / 6.0 + k * TAU / 6.0
		hexp.append(c + Vector2(cos(a), sin(a)) * s * 0.5)
	halo(ci, c, s * 0.8, col, 0.9 * lit)
	ci.draw_colored_polygon(offset(hexp, Vector2(0, s * 0.05)), Color(0, 0, 0, 0.45))
	vgrad(ci, hexp, col.lightened(0.2), col.darkened(0.55))
	vgrad(ci, shrink(hexp, s * 0.06), col.darkened(0.25), col.darkened(0.75))
	outline(ci, hexp, Color(col.lightened(0.5), 0.9), maxf(1.5, s * 0.025))
	var w := Color(1, 1, 1, 0.96)
	match mode:
		"flip":
			# atleta agrupado girando con el arco de rotación
			ci.draw_arc(c, s * 0.3, -PI * 0.2 + t, PI * 1.25 + t, 28, Color(1, 1, 1, 0.35), maxf(2.0, s * 0.04), true)
			var tip := c + Vector2(cos(PI * 1.25 + t), sin(PI * 1.25 + t)) * s * 0.3
			ci.draw_circle(tip, s * 0.035, Color(1, 1, 1, 0.6))
			Neon.athlete(ci, "tuck", c + Vector2(-0.02, 0.03) * s, s * 0.27, w, -0.5)
		"race":
			Neon.athlete(ci, "run", c + Vector2(s * 0.05, 0), s * 0.26, w)
			for k in 3:
				var y := -s * 0.1 + k * s * 0.1
				ci.draw_line(c + Vector2(-s * 0.36, y), c + Vector2(-s * 0.2 - k * s * 0.03, y), Color(1, 1, 1, 0.5), maxf(2.0, s * 0.035), true)
		_:
			Neon.athlete(ci, "star", c, s * 0.24, w)
			for k in 8:
				var a := k * TAU / 8.0 + t * 0.3
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.33, c + Vector2(cos(a), sin(a)) * s * 0.4, Color(1, 1, 1, 0.45), maxf(1.5, s * 0.025), true)

## Iconos pequeños de línea (datos de las tarjetas, botones)
static func icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.6, s * 0.11)
	match name:
		"timer":
			ci.draw_arc(c + Vector2(0, s * 0.05), s * 0.4, 0, TAU, 24, col, w, true)
			ci.draw_line(c + Vector2(0, s * 0.05), c + Vector2(0, -s * 0.2), col, w, true)
			ci.draw_line(c + Vector2(0, s * 0.05), c + Vector2(s * 0.15, s * 0.12), col, w, true)
			ci.draw_line(c + Vector2(-s * 0.12, -s * 0.48), c + Vector2(s * 0.12, -s * 0.48), col, w, true)
		"target":
			ci.draw_arc(c, s * 0.42, 0, TAU, 24, col, w, true)
			ci.draw_arc(c, s * 0.22, 0, TAU, 18, col, w, true)
			ci.draw_circle(c, s * 0.07, col)
		"tower":
			ci.draw_rect(Rect2(c + Vector2(-0.18, -0.45) * s, Vector2(0.36, 0.9) * s), col, false, w)
			ci.draw_line(c + Vector2(0.18, -0.45) * s, c + Vector2(0.45, -0.2) * s, col, w, true)
		"flag":
			ci.draw_line(c + Vector2(-0.3, 0.5) * s, c + Vector2(-0.3, -0.5) * s, col, w, true)
			for k in 2:
				for j in 3:
					if (k + j) % 2 == 0:
						ci.draw_rect(Rect2(c + Vector2(-0.3 + j * 0.22, -0.5 + k * 0.2) * s, Vector2(0.22, 0.2) * s), col)
		"gates":
			for k in 3:
				var x := (-0.36 + k * 0.36) * s
				ci.draw_line(c + Vector2(x - s * 0.1, s * 0.4), c + Vector2(x - s * 0.1, -s * 0.2), col, w, true)
				ci.draw_line(c + Vector2(x + s * 0.1, s * 0.4), c + Vector2(x + s * 0.1, -s * 0.2), col, w, true)
				ci.draw_line(c + Vector2(x - s * 0.12, -s * 0.2), c + Vector2(x + s * 0.12, -s * 0.2), col, w, true)
		"route":
			var pts := PackedVector2Array([c + Vector2(-0.45, 0.35) * s, c + Vector2(-0.1, 0.0) * s, c + Vector2(0.15, 0.25) * s, c + Vector2(0.45, -0.35) * s])
			ci.draw_polyline(pts, col, w, true)
			ci.draw_circle(pts[0], s * 0.08, col)
			ci.draw_circle(pts[3], s * 0.08, col)
		"combo":
			for k in 3:
				ci.draw_colored_polygon(skew(Rect2(c + Vector2((-0.45 + k * 0.3) * s, -0.3 * s), Vector2(0.22, 0.6) * s), s * 0.12), Color(col, 0.5 + k * 0.25))
		"repeat":
			ci.draw_arc(c, s * 0.35, 0.3, PI * 1.7, 20, col, w, true)
			ci.draw_line(c + Vector2(0.33, -0.12) * s, c + Vector2(0.33, 0.12) * s, col, w)
			ci.draw_line(c + Vector2(-0.42, 0.42) * s, c + Vector2(0.42, -0.42) * s, LOSS, w, true)
		"fall":
			ci.draw_line(c + Vector2(-0.4, 0.4) * s, c + Vector2(0.4, 0.4) * s, col, w, true)
			Neon.athlete(ci, "dive", c + Vector2(0, -0.05) * s, s * 0.35, col)
		"rewards":
			ci.draw_rect(Rect2(c + Vector2(-0.4, -0.1) * s, Vector2(0.8, 0.55) * s), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-0.46, -0.3) * s, Vector2(0.92, 0.2) * s), col, false, w)
			ci.draw_line(c + Vector2(0, -0.3) * s, c + Vector2(0, 0.45) * s, col, w)
			ci.draw_arc(c + Vector2(-0.14, -0.38) * s, s * 0.12, PI * 0.9, PI * 2.0, 10, col, w, true)
			ci.draw_arc(c + Vector2(0.14, -0.38) * s, s * 0.12, PI * 1.0, PI * 2.1, 10, col, w, true)
		"history":
			ci.draw_arc(c, s * 0.42, 0, TAU, 24, col, w, true)
			ci.draw_line(c, c + Vector2(0, -0.26) * s, col, w, true)
			ci.draw_line(c, c + Vector2(0.2, 0.08) * s, col, w, true)
		"back":
			ci.draw_line(c + Vector2(0.3, 0) * s, c + Vector2(-0.3, 0) * s, col, w, true)
			ci.draw_line(c + Vector2(-0.3, 0) * s, c + Vector2(-0.08, -0.24) * s, col, w, true)
			ci.draw_line(c + Vector2(-0.3, 0) * s, c + Vector2(-0.08, 0.24) * s, col, w, true)
		"rematch":
			ci.draw_arc(c, s * 0.35, -PI * 0.8, PI * 0.6, 20, col, w, true)
			var tip := c + Vector2(cos(PI * 0.6), sin(PI * 0.6)) * s * 0.35
			ci.draw_line(tip, tip + Vector2(-0.2, -0.04) * s, col, w, true)
			ci.draw_line(tip, tip + Vector2(0.02, -0.2) * s, col, w, true)
		"home":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.4, 0.0) * s, c + Vector2(0, -0.38) * s, c + Vector2(0.4, 0.0) * s]), col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-0.28, 0.0) * s, Vector2(0.56, 0.4) * s), col, false, w)
		"lock":
			ci.draw_rect(Rect2(c + Vector2(-0.3, -0.05) * s, Vector2(0.6, 0.48) * s), col)
			ci.draw_arc(c + Vector2(0, -0.08) * s, s * 0.2, PI, TAU, 12, col, w, true)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.35, 0.0) * s, c + Vector2(-0.1, 0.25) * s, c + Vector2(0.38, -0.3) * s]), col, w * 1.2, true)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.1, -0.5) * s, c + Vector2(-0.3, 0.08) * s, c + Vector2(-0.02, 0.08) * s,
				c + Vector2(-0.12, 0.5) * s, c + Vector2(0.3, -0.1) * s, c + Vector2(0.02, -0.1) * s]), col)
		"globe":
			ci.draw_arc(c, s * 0.42, 0, TAU, 24, col, w, true)
			ci.draw_line(c + Vector2(-0.42, 0) * s, c + Vector2(0.42, 0) * s, col, w * 0.7)
			ci.draw_arc(c, s * 0.42, -PI * 0.5, PI * 0.5, 12, col, w * 0.7)
			draw_ellipse_arc(ci, c, Vector2(0.18, 0.42) * s, col, w * 0.7)
		_:
			ci.draw_circle(c, s * 0.2, col)

static func draw_ellipse_arc(ci: CanvasItem, c: Vector2, r: Vector2, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_polyline(pts, col, w, true)

## Icono de recompensa en medallón
static func reward_icon(ci: CanvasItem, type: String, c: Vector2, s: float, col: Color) -> void:
	match type:
		"title":
			var r := Rect2(c - Vector2(s * 0.5, s * 0.16), Vector2(s, s * 0.32))
			vgrad(ci, skew(r, s * 0.12), col.lightened(0.2), col.darkened(0.3))
			for k in 3:
				ci.draw_line(c + Vector2(-0.28 + k * 0.2, 0) * s, c + Vector2(-0.16 + k * 0.2, 0) * s, Color(0, 0, 0, 0.45), maxf(2.0, s * 0.05))
		"emblem":
			var sh := PackedVector2Array()
			for p in [Vector2(0, -1), Vector2(0.78, -0.72), Vector2(0.78, 0.05), Vector2(0, 0.95), Vector2(-0.78, 0.05), Vector2(-0.78, -0.72)]:
				sh.append(c + p * s * 0.45)
			vgrad(ci, sh, col.lightened(0.3), col.darkened(0.4))
			star(ci, c, s * 0.14, Color(1, 1, 1, 0.85))
		"fx":
			for k in 4:
				ci.draw_arc(c + Vector2(-s * 0.18 + k * s * 0.1, 0), s * (0.16 + k * 0.08), -0.9, 0.9, 12, Color(col.lightened(0.2), 1.0 - k * 0.2), maxf(2.0, s * 0.06), true)
		"celebration":
			Neon.athlete(ci, "star", c, s * 0.36, col.lightened(0.2))
		"skin":
			var shirt := PackedVector2Array([c + Vector2(-0.45, -0.35) * s, c + Vector2(-0.18, -0.45) * s, c + Vector2(0.18, -0.45) * s,
				c + Vector2(0.45, -0.35) * s, c + Vector2(0.32, -0.08) * s, c + Vector2(0.26, 0.45) * s, c + Vector2(-0.26, 0.45) * s, c + Vector2(-0.32, -0.08) * s])
			vgrad(ci, shirt, col.lightened(0.2), col.darkened(0.4))
		_:
			trophy(ci, c, s * 0.8, col)
