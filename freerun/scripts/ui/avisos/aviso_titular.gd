class_name AvisoTitular
extends Control
## Titular con volumen: canto, contorno, degradado metálico y destello. `position` es la línea base.
## Las letras entran una a una: llegan grandes desde la izquierda y clavan.

const ORO := [Color("FFF3B8"), Color("FFC400"), Color("B86E00")]
const HIELO := [Color("FFFFFF"), Color("F5F8FF"), Color("86AEE6")]
const CIAN := [Color("E8FAFF"), Color("4CCBFF"), Color("0869E8")]
const VIOLETA := [Color("F3E9FF"), Color("B98AFF"), Color("6A22E0")]

var texto := "":
	set(v): texto = v; _mide()
var px := 60
var alinea := 0.0                       # 0 izquierda · 0.5 centro · 1 derecha
var letras := 1.0:
	set(v): letras = v; queue_redraw()
var golpe := 0.0:                       # estirón del impacto
	set(v): golpe = v; queue_redraw()
var barrido := -1.0:
	set(v): barrido = v; (material as ShaderMaterial).set_shader_parameter("barrido", v)
var canto := 5.0
var _x := PackedFloat32Array()
var ancho := 0.0

static func nuevo(en: Control, s: String, tam: int, pos: Vector2, al := 0.5, estilo := HIELO) -> AvisoTitular:
	var t := AvisoTitular.new()
	t.px = tam
	t.alinea = al
	t.canto = tam * 0.055
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := AvisoTema.material("titular")
	t.material = m
	t.texto = s
	t.tinte(estilo)
	m.set_shader_parameter("y0", -tam * 0.71)
	m.set_shader_parameter("y1", 0.0)
	en.add_child(t)
	t.position = pos
	return t

func tinte(e: Array) -> void:
	var m := material as ShaderMaterial
	m.set_shader_parameter("alto", e[0]); m.set_shader_parameter("medio", e[1]); m.set_shader_parameter("bajo", e[2])

func _mide() -> void:
	_x.clear()
	for i in texto.length() + 1:
		_x.append(AvisoTema.ancho(texto.left(i), px))
	ancho = _x[texto.length()]
	if material:
		(material as ShaderMaterial).set_shader_parameter("ancho", ancho)
	queue_redraw()

func _draw() -> void:
	var f := AvisoTema.fuente(800, true)
	var n := texto.length()
	var x0 := -ancho * alinea
	var osc := Color(0.02, 0.06, 0.15)
	var bor := int(maxf(px * 0.11, 3.0))
	var listo := letras >= 1.0 and absf(golpe) < 0.001
	if listo:
		draw_set_transform(Vector2(0, canto + 2.0))
		draw_string_outline(f, Vector2(x0, 0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, px, bor + 3, Color(0.0, 0.01, 0.04, 0.55))
		for k in [1.0, 0.5]:
			draw_set_transform(Vector2(0, canto * k))
			draw_string_outline(f, Vector2(x0, 0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, px, bor, osc.lerp(Color(0.03, 0.2, 0.5), 1.0 - k))
		draw_set_transform(Vector2.ZERO)
		draw_string_outline(f, Vector2(x0, 0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, px, bor, osc)
		draw_string(f, Vector2(x0, 0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		return
	for capa in 2:
		for i in n:
			var u := clampf((letras * (n * 0.045 + 1.0) - i * 0.045) , 0.0, 1.0)
			if u <= 0.0 or texto[i] == " ":
				continue
			var e := 1.0 - pow(1.0 - u, 4.0)
			var k := lerpf(1.9, 1.0, e) * (1.0 + golpe)
			var cx := (x0 + (_x[i] + _x[i + 1]) * 0.5) * (1.0 + golpe)
			var w := _x[i + 1] - _x[i]
			var o := Vector2(cx - w * 0.5 * k - (1.0 - e) * px * 1.1, (k - 1.0) * px * 0.36)
			draw_set_transform(o, 0.0, Vector2(k, k))
			var a := smoothstep(0.0, 0.45, u)
			if capa == 0:
				draw_char_outline(f, Vector2(0, canto), texto[i], px, bor, Color(osc, a))
				draw_char_outline(f, Vector2.ZERO, texto[i], px, bor, Color(osc, a))
			else:
				draw_char(f, Vector2.ZERO, texto[i], px, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
