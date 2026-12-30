class_name HudEstilo
extends RefCounted
## Estilo del marcador de partida: cifras blancas grandes en cursiva, rótulos pequeños con aire entre letras, amarillo
## solo para lo que importa, líneas finas inclinadas y paneles azul noche que se apagan hacia un lado.

const BLANCO := Color("f6f8fc")
const GRIS := Color(0.80, 0.84, 0.91)
const ORO := Color("ffc62e")
const HIELO := Color("8fd0ff")
const ROJO := Color("ff4d55")
const NOCHE := Color(0.075, 0.105, 0.17)
const LINEA := Color(0.86, 0.90, 0.97, 0.46)
const INCLINA := 0.36                      # cuánto se tumban los paneles por unidad de alto

static var _f := {}

## Letra del marcador. aire: espacio entre letras respecto al tamaño (los rótulos llevan más).
static func letra(fs: int, aire := 0.0, peso := 700, cursiva := true) -> Font:
	var e := roundi(fs * aire)
	var k := peso * 1000 + e * 2 + int(cursiva)
	if _f.has(k):
		return _f[k]
	var v := FontVariation.new()
	v.base_font = load("res://assets/fonts/SairaSemiCondensed-%d.woff2" % peso)
	v.fallbacks = [ThemeDB.fallback_font]
	if cursiva:
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
	v.spacing_glyph = e
	_f[k] = v
	return v

## Letra recta y gruesa (Saira, la familia del título): cifras de la puntuación y avisos de partida. Sin inclinar.
static var _rectas := {}
static func recta(fs: int, aire := 0.0, peso := 700, anchura := 100) -> Font:
	var e := roundi(fs * aire)
	var k := peso * 100000 + anchura * 100 + e
	if _rectas.has(k):
		return _rectas[k]
	var v := FontVariation.new()
	v.base_font = load("res://assets/fonts/Saira-ancha.woff2")
	v.fallbacks = [ThemeDB.fallback_font]
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): peso, ts.name_to_tag("wdth"): anchura}
	v.spacing_glyph = e
	_rectas[k] = v
	return v

static func mide_recta(t: String, fs: int, aire := 0.0) -> float:
	return recta(fs, aire).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

static func txt_recta(ci: CanvasItem, p: Vector2, t: String, fs: int, col: Color, aire := 0.0) -> void:
	var f := recta(fs, aire)
	ci.draw_string_outline(f, p + Vector2(0, fs * 0.05), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.16)), Color(0.02, 0.03, 0.07, 0.42 * col.a))
	ci.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

static func mide(t: String, fs: int, aire := 0.0, peso := 700, cursiva := true) -> float:
	return letra(fs, aire, peso, cursiva).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## Texto con una sombra suave debajo: se lee sobre cielo claro sin contornos gruesos.
static func txt(ci: CanvasItem, p: Vector2, t: String, fs: int, col: Color, aire := 0.0, peso := 700, cursiva := true) -> void:
	var f := letra(fs, aire, peso, cursiva)
	ci.draw_string_outline(f, p + Vector2(0, fs * 0.04), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.14)), Color(0.03, 0.05, 0.1, 0.34 * col.a))
	ci.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

static func centro(ci: CanvasItem, p: Vector2, t: String, fs: int, col: Color, aire := 0.0, peso := 700, cursiva := true) -> void:
	txt(ci, p - Vector2(mide(t, fs, aire, peso, cursiva) * 0.5, 0), t, fs, col, aire, peso, cursiva)

static func rotulo(ci: CanvasItem, p: Vector2, t: String, fs: int, col := BLANCO) -> void:
	txt(ci, p, t, fs, col, 0.10, 600)

## Paralelogramo tumbado (como la barra de XP)
static func tumbado(r: Rect2, k := INCLINA) -> PackedVector2Array:
	var d := r.size.y * k
	return PackedVector2Array([r.position + Vector2(d, 0), Vector2(r.end.x + d, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

static func contorno(ci: CanvasItem, p: PackedVector2Array, col: Color, g: float) -> void:
	var q := p.duplicate()
	q.append(p[0])
	ci.draw_polyline(q, col, g, true)

## Panel con la esquina de arriba a la izquierda cortada, que se apaga hacia la derecha (o al revés con espejo).
## Lleva línea fina arriba y abajo; la de abajo empieza fuerte y se pierde.
static func panel(ci: CanvasItem, r: Rect2, s: float, a := 1.0, espejo := false, fuerza := 0.66) -> void:
	var c := minf(15.0 * s, r.size.y * 0.4)
	var p := PackedVector2Array([r.position + Vector2(c * 0.8, 0), Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + c)])
	var fin := 0.10
	var tono := func(v: float) -> Color: return Color(NOCHE, a * lerpf(fuerza, fin, smoothstep(0.35, 1.0, v)))
	if espejo:
		p = PackedVector2Array([r.position, Vector2(r.end.x - c * 0.8, r.position.y), Vector2(r.end.x, r.position.y + c), r.end, Vector2(r.position.x, r.end.y)])
	var cols := PackedColorArray()
	for q in p:
		var v := (q.x - r.position.x) / r.size.x
		cols.append(tono.call(1.0 - v if espejo else v))
	ci.draw_polygon(p, cols)
	var g := maxf(1.2 * s, 1.0)
	var L := Color(LINEA, LINEA.a * a)
	var nada := Color(LINEA, 0.0)
	if espejo:
		ci.draw_polyline_colors(PackedVector2Array([p[0], p[1], p[2], p[3]]), PackedColorArray([nada, L, L, L]), g, true)
		ci.draw_polyline_colors(PackedVector2Array([p[3], p[4]]), PackedColorArray([L, nada]), g, true)
	else:
		ci.draw_polyline_colors(PackedVector2Array([p[1], p[0], p[4], p[3]]), PackedColorArray([nada, L, L, L]), g, true)
		ci.draw_polyline_colors(PackedVector2Array([p[3], p[2]]), PackedColorArray([L, nada]), g, true)

## Línea fina que se pierde hacia el final
static func raya(ci: CanvasItem, a: Vector2, b: Vector2, g: float, col := LINEA) -> void:
	ci.draw_polyline_colors(PackedVector2Array([a, a.lerp(b, 0.5), b]), PackedColorArray([col, col, Color(col, 0.0)]), g, true)

## Barra tumbada: fondo azul apagado y relleno liso
static func barra(ci: CanvasItem, r: Rect2, f: float, col: Color, a := 1.0) -> void:
	ci.draw_colored_polygon(tumbado(r, 0.75), Color(0.10, 0.16, 0.30, 0.86 * a))
	f = clampf(f, 0.0, 1.0)
	if f > 0.004:
		ci.draw_colored_polygon(tumbado(Rect2(r.position, Vector2(maxf(r.size.x * f, 1.0), r.size.y)), 0.75), Color(col, col.a * a))

## Rombo del objetivo: dos contornos y el centro macizo
static func rombo(ci: CanvasItem, c: Vector2, r: float, col := ORO, a := 1.0) -> void:
	var p := func(k: float) -> PackedVector2Array: return PackedVector2Array([c + Vector2(0, -k), c + Vector2(k, 0), c + Vector2(0, k), c + Vector2(-k, 0)])
	ci.draw_colored_polygon(p.call(r), Color(NOCHE, 0.72 * a))
	contorno(ci, p.call(r), Color(col, a), maxf(r * 0.12, 1.0))
	ci.draw_colored_polygon(p.call(r * 0.48), Color(col, a))

static func flecha(ci: CanvasItem, c: Vector2, r: float, abajo: bool, col: Color) -> void:
	var y := r * 0.6 * (1.0 if abajo else -1.0)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -y), c + Vector2(r * 0.7, -y), c + Vector2(0, y)]), col)

static func miles(n: int) -> String:
	var t := str(absi(n))
	var i := t.length() - 3
	while i > 0:
		t = t.insert(i, ".")
		i -= 3
	return ("-" if n < 0 else "") + t

static func metros(m: float) -> String:
	return "%d m" % roundi(m) if m < 1000.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")
