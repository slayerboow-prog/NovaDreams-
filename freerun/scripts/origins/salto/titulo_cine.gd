class_name TituloCine
extends Control
## Rótulo de película: el lugar arriba, en oro y entre dos rayas; el título grande, en metal y cursiva, sobre una línea de luz;
## y debajo, espaciado, de dónde viene. Entra, se queda y se va solo.

const H := preload("res://scripts/ui/hud_estilo.gd")
const ORO := Color(1.0, 0.76, 0.16)
static var _anchas := {}

## Saira ancha (la familia del marcador, en su corte expandido): gruesa y en cursiva para el título, recta para el lugar
static func ancha(cursiva: bool, peso: int, anchura: int, aire: int) -> Font:
	var k := "%s_%d_%d_%d" % [cursiva, peso, anchura, aire]
	if _anchas.has(k):
		return _anchas[k]
	var v := FontVariation.new()
	v.base_font = load("res://assets/fonts/Saira-ancha-cursiva.woff2" if cursiva else "res://assets/fonts/Saira-ancha.woff2")
	v.fallbacks = [ThemeDB.fallback_font]
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): peso, ts.name_to_tag("wdth"): anchura}
	v.spacing_glyph = aire
	if cursiva:
		v.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.07, 1), Vector2.ZERO)      # un punto más tumbada
	_anchas[k] = v
	return v
var _arriba := ""
var _titulo := ""
var _abajo := ""
var _t := -1.0
var _dura := 4.4
var _metal: ShaderMaterial
var _grande: Label
var _ancho := 0.0
var _fs := 60

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metal = ShaderMaterial.new()
	_metal.shader = load("res://shaders/salto/titulo.gdshader")
	_grande = Label.new()
	_grande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grande.material = _metal
	_grande.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_grande)
	visible = false

## Rótulo completo. Con `titulo` vacío sale solo el nombre del lugar, pequeño (al entrar en cada mundo)
func muestra(arriba: String, titulo := "", abajo := "", dura := 4.4) -> void:
	if titulo == "" and _titulo != "" and _t >= 0.0 and _t < _dura - 0.8:
		_arriba = arriba                       # el rótulo grande sigue en pantalla: solo cambia el lugar
		return
	_arriba = arriba
	_titulo = titulo
	_abajo = abajo
	_dura = dura if titulo != "" else 3.0
	_t = 0.0
	visible = true
	_grande.visible = titulo != ""
	_coloca()

func _coloca() -> void:
	var h := size.y
	var fs := int(clampf(h * 0.083, 26.0, 120.0))
	var f := ancha(true, 900, 104, 0)
	# que quepa siempre: en un móvil estrecho, se encoge
	var ancho := f.get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if ancho > size.x * 0.80:
		fs = int(fs * size.x * 0.80 / ancho)
	var st := LabelSettings.new()
	st.font = f
	st.font_size = fs
	st.font_color = Color.WHITE
	st.outline_size = maxi(int(fs * 0.035), 1)
	st.outline_color = Color(0.03, 0.04, 0.10, 0.9)
	st.shadow_size = maxi(int(fs * 0.05), 2)
	st.shadow_color = Color(0.0, 0.0, 0.05, 0.55)
	st.shadow_offset = Vector2(fs * 0.03, fs * 0.05)
	_grande.label_settings = st
	_grande.text = _titulo
	_grande.size = Vector2(size.x, fs * 1.3)
	_grande.position = Vector2(0, h * 0.206 - fs * 0.65)
	_grande.pivot_offset = _grande.size * 0.5
	_ancho = f.get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_fs = fs
	_metal.set_shader_parameter("alto", fs * 1.3)

func _process(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt / maxf(Engine.time_scale, 0.05)
	if _t >= _dura:
		_t = -1.0
		visible = false
		return
	_grande.modulate.a = _alfa()
	_metal.set_shader_parameter("paso", clampf((_t - 0.5) / 1.4, -1.0, 2.0))
	queue_redraw()

## Aparece y se va fundiéndose, sin moverse: el rótulo está quieto, como en un cartel
func _alfa() -> float:
	return clampf(_t / 0.4, 0.0, 1.0) * clampf((_dura - _t) / 0.6, 0.0, 1.0)

func _draw() -> void:
	if _t < 0.0:
		return
	var w := size.x
	var h := size.y
	var a := _alfa()
	var solo := _titulo == ""
	# el lugar, en oro y muy espaciado, entre dos rayas finas
	var fa := int(clampf(h * (0.044 if solo else 0.036), 13.0, 60.0))
	var la := ancha(false, 700, 108, int(fa * 0.30))
	var ta := la.get_string_size(_arriba, HORIZONTAL_ALIGNMENT_LEFT, -1, fa).x - fa * 0.30
	var ya := h * (0.20 if solo else 0.166)
	draw_string(la, Vector2((w - ta) * 0.5, ya), _arriba, HORIZONTAL_ALIGNMENT_LEFT, -1, fa, Color(ORO, a))
	var raya := w * 0.088
	for s: float in [-1.0, 1.0]:
		var x0 := w * 0.5 + s * (ta * 0.5 + fa * 0.75)
		draw_line(Vector2(x0, ya - fa * 0.36), Vector2(x0 + s * raya, ya - fa * 0.36), Color(ORO, a * 0.95), maxf(h * 0.0026, 1.5))
	if solo:
		return
	# la línea de luz bajo el título: de lado a lado, afinándose, con el destello en el centro
	var yl := h * 0.206 + _fs * 0.64
	var media := maxf(_ancho * 0.56, w * 0.2)
	for i in 28:
		var u0 := i / 28.0
		var u1 := (i + 1) / 28.0
		var k := pow(1.0 - u0, 1.2)
		for s: float in [-1.0, 1.0]:
			var p0 := Vector2(w * 0.5 + s * media * u0, yl)
			var p1 := Vector2(w * 0.5 + s * media * u1, yl)
			draw_line(p0, p1, Color(0.25, 0.50, 1.0, a * k * 0.45), maxf(h * 0.0085, 3.0))      # el resplandor azul
			draw_line(p0, p1, Color(0.70, 0.86, 1.0, a * k), maxf(h * 0.0030, 1.5))            # y el filo claro
	for i in 9:                                                   # el destello del centro: halo alargado
		var k := 1.0 - i / 9.0
		draw_set_transform(Vector2(w * 0.5, yl), 0.0, Vector2(7.0 - i * 0.6, 1.0))
		draw_circle(Vector2.ZERO, h * 0.024 * k, Color(0.40, 0.66, 1.0, a * 0.10))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_circle(Vector2(w * 0.5, yl), h * 0.012, Color(0.60, 0.80, 1.0, a * 0.55))
	draw_circle(Vector2(w * 0.5, yl), h * 0.0065, Color(0.95, 0.98, 1.0, a))
	if _abajo == "":
		return
	var fb := int(clampf(h * 0.028, 11.0, 44.0))
	var lb := ancha(false, 500, 105, int(fb * 0.5))
	var tb := lb.get_string_size(_abajo, HORIZONTAL_ALIGNMENT_LEFT, -1, fb).x - fb * 0.5
	var yb := yl + fb * 2.0
	draw_string(lb, Vector2((w - tb) * 0.5, yb), _abajo, HORIZONTAL_ALIGNMENT_LEFT, -1, fb, Color(0.88, 0.92, 1.0, a * 0.95))
	for s: float in [-1.0, 1.0]:
		var x0 := w * 0.5 + s * (tb * 0.5 + fb * 1.0)
		draw_line(Vector2(x0, yb - fb * 0.33), Vector2(x0 + s * raya, yb - fb * 0.33), Color(0.88, 0.92, 1.0, a * 0.6), maxf(h * 0.002, 1.0))
