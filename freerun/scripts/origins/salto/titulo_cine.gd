class_name TituloCine
extends Control
## Rótulo de película: el lugar arriba, en oro y entre dos rayas; el título grande, en metal y cursiva, sobre una línea de luz;
## y debajo, espaciado, de dónde viene. Entra, se queda y se va solo.

const H := preload("res://scripts/ui/hud_estilo.gd")
const ORO := Color(1.0, 0.76, 0.16)
static var _anchas := {}
static var _bases := {}
const ESTIRA := 1.00                    # el título va más ancho que el corte más ancho de la letra
const TUMBA := 0.13                     # y un punto más tumbado que la cursiva
const SOBRA := 1.5                      # se dibuja más grande y se reduce: al estirarlo no pierde filo

## Saira ancha (la familia del marcador, en su corte expandido): gruesa y en cursiva para el título, recta para el lugar
static func ancha(cursiva: bool, peso: int, anchura: int, aire: int) -> Font:
	var k := "%s_%d_%d_%d" % [cursiva, peso, anchura, aire]
	if _anchas.has(k):
		return _anchas[k]
	var v := FontVariation.new()
	if not _bases.has(cursiva):
		var b0: FontFile = load("res://assets/fonts/Saira-ancha-cursiva.woff2" if cursiva else "res://assets/fonts/Saira-ancha.woff2").duplicate()
		b0.hinting = TextServer.HINTING_NONE                      # sin ajuste a la rejilla: todas las letras sobre la misma línea
		b0.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_bases[cursiva] = b0
	var base: FontFile = _bases[cursiva]
	v.base_font = base
	v.fallbacks = [ThemeDB.fallback_font]
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): peso, ts.name_to_tag("wdth"): anchura}
	v.spacing_glyph = aire
	_anchas[k] = v
	return v
var _arriba := ""
var _titulo := ""
var _abajo := ""
var _t := -1.0
var _dura := 4.4
var _metal: ShaderMaterial
var _grande: Label
var _pieza: Node2D
var _base_t := Transform2D.IDENTITY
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
	# las letras se dibujan rectas, todas sobre la misma línea, y es el rótulo entero el que se estira y se tumba de una pieza
	_pieza = Node2D.new()
	add_child(_pieza)
	_pieza.add_child(_grande)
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
	var fs := int(clampf(h * 0.069, 22.0, 110.0))
	var peso := 790
	var f := ancha(true, peso, 125, int(fs * SOBRA * 0.012))
	# que quepa siempre: en un móvil estrecho, se encoge
	var ancho := f.get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * SOBRA)).x * ESTIRA / SOBRA
	if ancho > size.x * 0.80:
		fs = int(fs * size.x * 0.80 / ancho)
		f = ancha(true, peso, 125, int(fs * SOBRA * 0.012))
	var fg := int(fs * SOBRA)                    # cuerpo con el que se dibuja
	var st := LabelSettings.new()
	st.font = f
	st.font_size = fg
	st.font_color = Color.WHITE
	st.outline_size = maxi(int(fg * 0.035), 1)
	st.outline_color = Color(0.03, 0.04, 0.10, 0.9)
	st.shadow_size = maxi(int(fg * 0.05), 2)
	st.shadow_color = Color(0.0, 0.0, 0.05, 0.55)
	st.shadow_offset = Vector2(fg * 0.03, fg * 0.05)
	_grande.label_settings = st
	_grande.text = _titulo
	var tw := f.get_string_size(_titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, fg).x
	_grande.size = Vector2(tw + fg, fg * 1.3)
	_grande.position = -_grande.size * 0.5
	_base_t = Transform2D(Vector2(ESTIRA / SOBRA, 0), Vector2(-TUMBA / SOBRA, 1.0 / SOBRA), Vector2(size.x * 0.5, h * 0.206))
	_pieza.transform = _base_t
	_metal.set_shader_parameter("medio", _grande.size.x * 0.5)
	_metal.set_shader_parameter("semi", maxf(tw * 0.5, 1.0))
	_ancho = tw * ESTIRA / SOBRA
	_fs = fs
	_metal.set_shader_parameter("alto", fg * 1.3)

func _process(dt: float) -> void:
	if _t < 0.0:
		return
	_t += dt / maxf(Engine.time_scale, 0.05)
	if _t >= _dura:
		_t = -1.0
		visible = false
		return
	var sale := _dura - _t                                    # lo que le queda
	# el título se abre desde el centro con un filo de luz, y se cierra igual al irse
	var abre := _suave(clampf((_t - 0.14) / 0.62, 0.0, 1.0)) * minf(_suave(clampf((sale - 0.12) / 0.5, 0.0, 1.0)), 1.0)
	_metal.set_shader_parameter("abre", abre * 1.14)
	_metal.set_shader_parameter("paso", clampf((_t - 0.62) / 1.3, -1.0, 2.0) if sale > 0.9 else clampf(1.0 - (sale - 0.15) / 0.75, -1.0, 2.0))
	# se asienta: llega un punto más grande y un pelo por debajo de su sitio
	var k := 1.0 - _suave(clampf(_t / 0.85, 0.0, 1.0))
	var crece := 1.0 + 0.07 * k + 0.02 * (1.0 - clampf(sale / 0.6, 0.0, 1.0))
	_pieza.transform = _base_t.scaled_local(Vector2(crece, crece)).translated(Vector2(0, size.y * 0.012 * k))
	_grande.modulate.a = clampf(_t / 0.25, 0.0, 1.0) * clampf(sale / 0.45, 0.0, 1.0)
	queue_redraw()

static func _suave(x: float) -> float:
	return 1.0 - pow(1.0 - x, 3.0)

func _draw() -> void:
	if _t < 0.0:
		return
	var w := size.x
	var h := size.y
	var sale := _dura - _t
	var solo := _titulo == ""
	# --- el lugar, en oro: las letras llegan muy separadas y se juntan; las dos rayas salen de él hacia los lados
	var a := clampf((_t - 0.05) / 0.4, 0.0, 1.0) * clampf(sale / 0.5, 0.0, 1.0)
	var ka := 1.0 - _suave(clampf((_t - 0.05) / 0.75, 0.0, 1.0)) + 0.5 * (1.0 - _suave(clampf(sale / 0.5, 0.0, 1.0)))
	var fa := int(clampf(h * (0.044 if solo else 0.036), 13.0, 60.0))
	var la := ancha(false, 700, 108, 0)
	var aire := fa * (0.30 + 0.55 * ka)
	var anchos := PackedFloat32Array()
	var ta := -aire
	for i in _arriba.length():
		var cw := la.get_string_size(_arriba[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fa).x
		anchos.append(cw)
		ta += cw + aire
	var ya := h * (0.20 if solo else 0.166)
	var x := (w - ta) * 0.5
	for i in _arriba.length():
		draw_string(la, Vector2(x, ya), _arriba[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fa, Color(ORO, a))
		x += anchos[i] + aire
	var raya := w * 0.088 * _suave(clampf((_t - 0.18) / 0.6, 0.0, 1.0)) * clampf(sale / 0.45, 0.0, 1.0)
	var gr := maxf(h * 0.0026, 1.5)
	for sg: float in [-1.0, 1.0]:
		var x0 := w * 0.5 + sg * (ta * 0.5 + fa * 0.75)
		var x1 := x0 + sg * raya
		draw_line(Vector2(x0, ya - fa * 0.36), Vector2(x1, ya - fa * 0.36), Color(ORO, a * 0.95), gr)
		if _t < 0.95 and raya > 1.0:                                  # la punta de cada raya brilla mientras avanza
			var b := 1.0 - clampf((_t - 0.18) / 0.75, 0.0, 1.0)
			draw_circle(Vector2(x1, ya - fa * 0.36), gr * 2.6, Color(1.0, 0.92, 0.6, a * b * 0.55))
			draw_circle(Vector2(x1, ya - fa * 0.36), gr * 1.2, Color(1.0, 0.98, 0.9, a * b))
	if solo:
		return
	# --- la línea de luz bajo el título: nace de un destello en el centro, corre hacia los lados y al final se recoge
	var al := clampf(_t / 0.12, 0.0, 1.0) * clampf(sale / 0.3, 0.0, 1.0)
	var corre := _suave(clampf(_t / 0.55, 0.0, 1.0)) * _suave(clampf(sale / 0.55, 0.0, 1.0))
	var yl := h * 0.206 + _fs * 0.64
	var media := maxf(_ancho * 0.56, w * 0.2) * corre
	for i in 28:
		var u0 := i / 28.0
		var u1 := (i + 1) / 28.0
		var k := pow(1.0 - u0, 1.2)
		for sg: float in [-1.0, 1.0]:
			var p0 := Vector2(w * 0.5 + sg * media * u0, yl)
			var p1 := Vector2(w * 0.5 + sg * media * u1, yl)
			draw_line(p0, p1, Color(0.25, 0.50, 1.0, al * k * 0.45), maxf(h * 0.0085, 3.0))     # el resplandor azul
			draw_line(p0, p1, Color(0.70, 0.86, 1.0, al * k), maxf(h * 0.0030, 1.5))           # y el filo claro
	# dos chispas recorren la línea: hacia fuera al entrar, hacia dentro al salir
	var ch := clampf(_t / 0.7, 0.0, 1.0) if sale > 0.7 else clampf(sale / 0.7, 0.0, 1.0)
	if ch < 1.0:
		var bc := sin(ch * PI)
		for sg: float in [-1.0, 1.0]:
			var pc := Vector2(w * 0.5 + sg * maxf(_ancho * 0.56, w * 0.2) * _suave(ch), yl)
			draw_set_transform(pc, 0.0, Vector2(5.0, 1.0))
			draw_circle(Vector2.ZERO, h * 0.006, Color(0.55, 0.78, 1.0, al * bc * 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_circle(pc, h * 0.0042, Color(0.95, 0.98, 1.0, al * bc))
	# el destello del centro: estalla al nacer, se queda latiendo muy despacio y da un último pulso al irse
	var golpe := 1.0 + 2.4 * exp(-pow((_t - 0.16) / 0.15, 2.0)) + 1.3 * exp(-pow((sale - 0.32) / 0.14, 2.0)) + 0.06 * sin(_t * 2.4)
	for i in 9:
		var k := 1.0 - i / 9.0
		draw_set_transform(Vector2(w * 0.5, yl), 0.0, Vector2((7.0 - i * 0.6) * (0.6 + 0.4 * golpe), 1.0))
		draw_circle(Vector2.ZERO, h * 0.024 * k * sqrt(golpe), Color(0.40, 0.66, 1.0, al * 0.10))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if golpe > 1.4:                                                  # en el estallido, dos rayos finos en cruz
		var rg := h * 0.05 * (golpe - 1.0)
		draw_line(Vector2(w * 0.5, yl - rg), Vector2(w * 0.5, yl + rg), Color(0.80, 0.92, 1.0, al * 0.55), maxf(h * 0.0018, 1.0))
	draw_circle(Vector2(w * 0.5, yl), h * 0.012 * sqrt(golpe), Color(0.60, 0.80, 1.0, al * 0.55))
	draw_circle(Vector2(w * 0.5, yl), h * 0.0065 * sqrt(golpe), Color(0.95, 0.98, 1.0, al))
