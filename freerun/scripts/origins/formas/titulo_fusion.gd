class_name TituloFusion
extends CanvasLayer
## «MODO ANCESTRAL» / «MODO MATERIA OSCURA» con el emblema de las fusiones, como en la lámina: entra con la transformación y se va solo.
##   TituloFusion.pon(nodo, FormaPoder.ANCESTRAL, dominado)
const LETRA := "res://assets/fonts/Saira-ancha-cursiva.woff2"
var t := 0.0
var dura := 3.2
var _em: ShaderMaterial
var _g: Control
var _l1: Label
var _l2: Label
var _raiz: Control

static func pon(padre: Node, cual: int, dominado := false, segundos := 3.2) -> TituloFusion:
	var q := TituloFusion.new()
	q.dura = segundos
	q.layer = 60
	padre.add_child(q)
	q._monta(cual, dominado)
	return q

func _monta(cual: int, dominado: bool) -> void:
	var osc := cual == FormaPoder.OSCURA
	var nova := cual == FormaPoder.NOVA
	var vp := get_viewport().get_visible_rect().size
	var u := minf(vp.x / 1280.0, vp.y / 720.0)
	u = vp.x / 720.0 if vp.y > vp.x else u * 0.80
	_raiz = Control.new(); _raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.position = Vector2(46.0 * u if vp.x > vp.y else vp.x * 0.5, 92.0 * u)
	var e := TextureRect.new(); e.texture = load("res://assets/formas/emblema/emblema.png")
	e.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; e.size = Vector2.ONE * 168.0 * u
	_em = ShaderMaterial.new(); _em.shader = load("res://shaders/formas/emblema.gdshader")
	_em.set_shader_parameter("ruido", FormaPoder.ruido()); _em.set_shader_parameter("oscura", 1.0 if osc else 0.0); _em.set_shader_parameter("nova", 1.0 if nova else 0.0); _em.set_shader_parameter("k", 0.0)
	e.material = _em; e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(e)
	var claro := Color(1.0, 0.965, 0.87) if not osc else Color(0.83, 0.50, 1.0)
	var halo := Color(1.0, 0.55, 0.14) if not osc else Color(0.50, 0.12, 1.0)
	_l1 = _letras("FASE" if nova else ("MODO DOMINADO" if dominado else "MODO"), 25.0 * u, 3.0 * u, claro, halo)
	_l2 = _letras("SÚPER NOVA" if nova else ("ANCESTRAL" if not osc else "MATERIA OSCURA"), 52.0 * u, 1.6 * u, claro, halo)
	var an := e.size.x + 4.0 * u + _l2.get_minimum_size().x
	if vp.x > vp.y: an = 0.0                               # en horizontal, arriba a la izquierda: no tapa al personaje
	e.position = Vector2(-an * 0.5 - 14.0 * u, -e.size.y * 0.5)
	_l2.position = Vector2(-an * 0.5 + e.size.x + 4.0 * u, -24.0 * u)
	_l1.position = Vector2(_l2.position.x + 8.0 * u, -46.0 * u)

## En plena partida: centrado y por debajo del marcador, que arriba a la izquierda ya hay cosas
func en_juego() -> void:
	var vp := get_viewport().get_visible_rect().size
	var an := _l2.position.x + _l2.get_minimum_size().x
	_raiz.position = Vector2(vp.x * 0.60 - an * 0.5, vp.y * 0.205)

func _letras(tx: String, tam: float, aire: float, c: Color, halo: Color) -> Label:
	var fv := FontVariation.new(); fv.base_font = load(LETRA); fv.spacing_glyph = int(aire); fv.variation_embolden = 0.55
	var l: Label
	for i in 4:                                            # tres halos cada vez más finos y la letra encima
		var q := Label.new(); q.text = tx
		q.add_theme_font_override("font", fv); q.add_theme_font_size_override("font_size", int(tam))
		q.add_theme_color_override("font_color", c if i == 0 else Color(halo, 0.0))
		if i > 0:
			q.add_theme_constant_override("outline_size", int(tam * [0, 0.16, 0.34, 0.62][i]))
			q.add_theme_color_override("font_outline_color", Color(halo, [0, 0.34, 0.16, 0.08][i]))
			q.show_behind_parent = true
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i == 0: l = q; _raiz.add_child(q)
		else: l.add_child(q)
	return l

func _process(dt: float) -> void:
	t += dt
	_em.set_shader_parameter("k", clampf(t / 0.55, 0.0, 1.0))
	var sale := smoothstep(dura, dura - 0.5, t)
	var a1 := smoothstep(0.25, 0.60, t) * sale; var a2 := smoothstep(0.35, 0.80, t) * sale
	_l1.modulate.a = a1; _l2.modulate.a = a2
	_em.set_shader_parameter("vis", sale)
	_raiz.scale = Vector2.ONE * (1.0 + 0.10 * exp(-t * 6.0))
	if t >= dura: queue_free()
