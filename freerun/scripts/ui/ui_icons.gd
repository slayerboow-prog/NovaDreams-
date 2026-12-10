class_name UiIcons
## Iconos vectoriales dibujados con primitivas (sin texturas ni emojis: se ven igual en todos los
## dispositivos). Los usan la ventana de atributos y el HUD RPG.

static func draw(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.16, 2.0)
	match kind:
		"heart":
			var hi := col.lightened(0.35)
			ci.draw_circle(c + Vector2(-r * 0.36, -r * 0.18), r * 0.42, col)
			ci.draw_circle(c + Vector2(r * 0.36, -r * 0.18), r * 0.42, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.77, -r * 0.05), c + Vector2(r * 0.77, -r * 0.05), c + Vector2(0, r * 0.8)]), col)
			ci.draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.13, Color(hi, 0.8))
		"target":
			ci.draw_arc(c, r * 0.72, 0, TAU, 32, col, w)
			ci.draw_arc(c, r * 0.36, 0, TAU, 24, col, w)
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				ci.draw_line(c + d * r, c + d * r * 0.5, col, w)
			ci.draw_circle(c, r * 0.12, col)
		"gem":
			var top := PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.2), c + Vector2(-r * 0.4, -r * 0.7), c + Vector2(r * 0.4, -r * 0.7), c + Vector2(r * 0.8, -r * 0.2)])
			ci.draw_colored_polygon(top, col.lightened(0.3))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.2), c + Vector2(r * 0.8, -r * 0.2), c + Vector2(0, r * 0.85)]), col)
			ci.draw_line(c + Vector2(-r * 0.25, -r * 0.2), c + Vector2(0, r * 0.85), Color(1, 1, 1, 0.35), 1.5)
			ci.draw_line(c + Vector2(r * 0.25, -r * 0.2), c + Vector2(0, r * 0.85), Color(0, 0, 0, 0.25), 1.5)
		"up", "arrow":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.7, -r * 0.1), c + Vector2(r * 0.28, -r * 0.1),
				c + Vector2(r * 0.28, r * 0.8), c + Vector2(-r * 0.28, r * 0.8), c + Vector2(-r * 0.28, -r * 0.1), c + Vector2(-r * 0.7, -r * 0.1)]), col)
		"flip":
			ci.draw_arc(c, r * 0.62, deg_to_rad(-60), deg_to_rad(250), 32, col, w * 1.4)
			var tip := c + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * r * 0.62
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.32, -r * 0.14), tip + Vector2(r * 0.24, -r * 0.32), tip + Vector2(r * 0.14, r * 0.28)]), col)
		"twist":
			for i in 3:
				var y := c.y - r * 0.6 + i * r * 0.55
				ci.draw_arc(Vector2(c.x, y), r * 0.6, deg_to_rad(200), deg_to_rad(340), 16, col, w)
				ci.draw_arc(Vector2(c.x, y + r * 0.1), r * 0.6, deg_to_rad(20), deg_to_rad(160), 16, Color(col, 0.55), w)
			ci.draw_line(c + Vector2(0, -r * 0.9), c + Vector2(0, r * 0.9), col, w * 0.8)
		"balance":
			ci.draw_line(c + Vector2(0, -r * 0.7), c + Vector2(0, r * 0.75), col, w)
			ci.draw_line(c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(r * 0.8, -r * 0.45), col, w)
			ci.draw_line(c + Vector2(-r * 0.4, r * 0.75), c + Vector2(r * 0.4, r * 0.75), col, w)
			for sx in [-1.0, 1.0]:
				var a := c + Vector2(sx * r * 0.62, -r * 0.45)
				ci.draw_colored_polygon(PackedVector2Array([a + Vector2(-r * 0.32, r * 0.5), a + Vector2(r * 0.32, r * 0.5), a + Vector2(0, r * 0.68)]), col)
				ci.draw_line(a, a + Vector2(-r * 0.3, r * 0.5), col, w * 0.6)
				ci.draw_line(a, a + Vector2(r * 0.3, r * 0.5), col, w * 0.6)
		"land", "wing":
			# Ala (aterrizaje): plumas en abanico
			for i in 5:
				var a := deg_to_rad(-150.0 + i * 22.0)
				var p0 := c + Vector2(r * 0.55, r * 0.55)
				var p1 := p0 + Vector2(cos(a), sin(a)) * r * (1.25 - i * 0.12)
				var n := Vector2(cos(a), sin(a)).orthogonal() * r * 0.14
				ci.draw_colored_polygon(PackedVector2Array([p0 + n, p1, p0 - n]), col.lerp(Color.WHITE, i * 0.08))
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, -r * 0.9), c + Vector2(-r * 0.55, r * 0.1), c + Vector2(-r * 0.05, r * 0.1),
				c + Vector2(-r * 0.25, r * 0.9), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)]), col)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r * 0.92 if i % 2 == 0 else r * 0.4))
			ci.draw_colored_polygon(pts, col)
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, r * 0.5), c + Vector2(-r * 0.85, -r * 0.45), c + Vector2(-r * 0.4, 0),
				c + Vector2(0, -r * 0.65), c + Vector2(r * 0.4, 0), c + Vector2(r * 0.85, -r * 0.45), c + Vector2(r * 0.8, r * 0.5)]), col)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.8, r * 0.58), Vector2(r * 1.6, r * 0.2)), col)
		"run":
			ci.draw_circle(c + Vector2(r * 0.25, -r * 0.65), r * 0.17, col)
			var lw := w * 1.2
			ci.draw_line(c + Vector2(r * 0.12, -r * 0.4), c + Vector2(-r * 0.1, r * 0.15), col, lw)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.15), c + Vector2(r * 0.3, r * 0.4), c + Vector2(r * 0.2, r * 0.85)]), col, lw)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.15), c + Vector2(-r * 0.35, r * 0.5), c + Vector2(-r * 0.8, r * 0.55)]), col, lw)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.2), c + Vector2(-r * 0.15, -r * 0.35), c + Vector2(r * 0.1, -r * 0.3), c + Vector2(r * 0.5, -r * 0.05)]), col, lw)
		"x":
			ci.draw_line(c + Vector2(-r * 0.6, -r * 0.6), c + Vector2(r * 0.6, r * 0.6), col, w * 1.3)
			ci.draw_line(c + Vector2(r * 0.6, -r * 0.6), c + Vector2(-r * 0.6, r * 0.6), col, w * 1.3)
		"plus":
			ci.draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.13), Vector2(r * 1.2, r * 0.26)), col)
			ci.draw_rect(Rect2(c - Vector2(r * 0.13, r * 0.6), Vector2(r * 0.26, r * 1.2)), col)

## Barra inclinada (paralelogramo) con relleno, como las del HUD de los juegos de acción
static func slant_bar(ci: CanvasItem, r: Rect2, frac: float, col: Color, skew := 0.0) -> void:
	var k := r.size.y * 0.5 if skew == 0.0 else skew
	var bg := PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(r.size.x, 0), r.position + Vector2(r.size.x - k, r.size.y), r.position + Vector2(0, r.size.y)])
	ci.draw_colored_polygon(bg, Color(0.02, 0.04, 0.1, 0.75))
	var fw := maxf(r.size.x * clampf(frac, 0.0, 1.0), 0.0)
	if fw > k * 1.5:
		var fill := PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(fw, 0), r.position + Vector2(fw - k, r.size.y), r.position + Vector2(0, r.size.y)])
		ci.draw_colored_polygon(fill, col)
		var hi := PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(fw, 0), r.position + Vector2(fw - k * 0.4, r.size.y * 0.4), r.position + Vector2(k * 0.6, r.size.y * 0.4)])
		ci.draw_colored_polygon(hi, Color(1, 1, 1, 0.22))
	bg.append(bg[0])
	ci.draw_polyline(bg, Color(0.55, 0.75, 1.0, 0.45), 1.0)
