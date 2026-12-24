class_name AvisoIcono
extends Control
## Iconos vectoriales propios, en dos planos (cuerpo y brillo). Caja de 1×1 escalada a `lado`.

var que := "objetivo"
var col := AvisoTema.CIAN
var lado := 40.0
var dibuja := 1.0:                       # el trazo del visto bueno se dibuja
	set(v): dibuja = v; queue_redraw()

static func nuevo(en: Control, q: String, c: Color, centro: Vector2, l: float) -> AvisoIcono:
	var i := AvisoIcono.new()
	i.que = q
	i.col = c
	i.lado = l
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(i)
	i.position = centro
	return i

func _pol(p: Array, c: Color) -> void:
	var v := PackedVector2Array()
	for q in p:
		v.append(q * lado)
	draw_colored_polygon(v, c)
	v.append(v[0])
	draw_polyline(v, c, 1.0, true)

func _lin(p: Array, g: float, c: Color) -> void:
	var v := PackedVector2Array()
	for q in p:
		v.append(q * lado)
	draw_polyline(v, c, g * lado, true)

func _draw() -> void:
	var o := col.darkened(0.45)
	var b := col.lerp(Color.WHITE, 0.55)
	match que:
		"rombo":
			_pol([Vector2(0, -0.5), Vector2(0.5, 0), Vector2(0, 0.5), Vector2(-0.5, 0)], o)
			_pol([Vector2(0, -0.34), Vector2(0.34, 0), Vector2(0, 0.34), Vector2(-0.34, 0)], AvisoTema.NAVY)
			if dibuja > 0.0:
				var k := 0.26 * dibuja
				_pol([Vector2(0, -k), Vector2(k, 0), Vector2(0, k), Vector2(-k, 0)], col)
				_pol([Vector2(0, -k), Vector2(k, 0), Vector2(-k, 0)], b)
		"objetivo":                                  # mira con flecha
			for a in 4:
				var w := a * PI * 0.5 + PI * 0.25
				draw_arc(Vector2.ZERO, lado * 0.42, w - 0.52, w + 0.52, 14, col, lado * 0.10, true)
			_pol([Vector2(0, -0.24), Vector2(0.24, 0), Vector2(0, 0.24), Vector2(-0.24, 0)], o)
			_pol([Vector2(0, -0.24), Vector2(0.24, 0), Vector2(-0.24, 0)], b)
		"visto":
			_pol([Vector2(-0.34, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.34), Vector2(0.34, 0.5), Vector2(-0.5, 0.5), Vector2(-0.5, -0.34)], o)
			_pol([Vector2(-0.3, -0.42), Vector2(0.42, -0.42), Vector2(0.42, 0.02), Vector2(-0.42, 0.02), Vector2(-0.42, -0.3)], col)
			var p0 := Vector2(-0.24, 0.02); var p1 := Vector2(-0.05, 0.22); var p2 := Vector2(0.27, -0.2)
			var d := dibuja * 2.0
			_lin([p0, p0.lerp(p1, minf(d, 1.0))] if d <= 1.0 else [p0, p1, p1.lerp(p2, d - 1.0)], 0.14, AvisoTema.HIELO)
		"alerta":                                    # placa de peligro con rayo
			_pol([Vector2(0, -0.5), Vector2(0.52, 0.42), Vector2(0.44, 0.5), Vector2(-0.44, 0.5), Vector2(-0.52, 0.42)], o)
			_pol([Vector2(0, -0.36), Vector2(0.38, 0.38), Vector2(-0.38, 0.38)], col)
			_pol([Vector2(0.07, -0.2), Vector2(-0.14, 0.12), Vector2(0.0, 0.12), Vector2(-0.07, 0.34), Vector2(0.15, 0.03), Vector2(0.01, 0.03)], AvisoTema.HIELO)
		"zona":                                      # montaña con baliza
			_pol([Vector2(-0.5, 0.4), Vector2(-0.14, -0.22), Vector2(0.1, 0.12), Vector2(0.22, -0.04), Vector2(0.5, 0.4)], o)
			_pol([Vector2(-0.5, 0.4), Vector2(-0.14, -0.22), Vector2(-0.06, 0.4)], col)
			_pol([Vector2(0.2, -0.5), Vector2(0.36, -0.34), Vector2(0.2, -0.18), Vector2(0.04, -0.34)], b)
