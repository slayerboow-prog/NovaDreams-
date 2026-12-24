class_name AvisoTema
## Identidad de los avisos de Project Freerun: paleta, letras, rarezas, texturas y sonidos.
## Es la única fuente de colores de notificaciones, misiones, logros, desafíos y recompensas.

const NAVY := Color("071329")
const AZUL_HONDO := Color("10264A")
const AZUL := Color("0869E8")
const CIAN := Color("20BFFF")
const ORO := Color("FFC400")
const HIELO := Color("F5F8FF")
const VIOLETA := Color("863DFF")
const VERDE := Color("19D6A0")
const ROJO := Color("FF5368")
const SUAVE := Color("A9BCDD")           # información secundaria (hielo atenuado sobre navy)

const RAREZA := {
	"comun": {"nombre": "COMÚN", "color": HIELO, "luz": Color("7FA4E0")},
	"raro": {"nombre": "RARO", "color": CIAN, "luz": AZUL},
	"epico": {"nombre": "ÉPICO", "color": VIOLETA, "luz": VIOLETA},
	"legendario": {"nombre": "LEGENDARIO", "color": ORO, "luz": ORO},
}
## Papel de cada aviso → color de acento
const PAPEL := {"info": CIAN, "premio": ORO, "exito": VERDE, "alerta": ROJO, "progreso": CIAN}

const DIR := "res://assets/ui/avisos/"
static var _fu := {}

## peso 800/700/600/500 · cursiva = titulares deportivos (Barlow Condensed) · texto = Barlow
static func fuente(peso := 800, cursiva := true, texto := false) -> Font:
	var k := "%d%s%s" % [peso, cursiva, texto]
	if not _fu.has(k):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/%s-%d.woff2" % ["Barlow" if texto else "BarlowCondensed", peso])
		if cursiva:
			f.variation_transform = Transform2D(Vector2(1, 0.17), Vector2(0, 1), Vector2.ZERO)   # inclina a la derecha
		_fu[k] = f
	return _fu[k]

static func material(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/avisos/%s.gdshader" % n)
	return m

static func tex(n: String) -> Texture2D:
	return load(DIR + n + ".png")

static func relieve(n: String) -> Texture2D:
	return load(DIR + n + "_r.jpg")

## Suena por el bus general: obedece al volumen de Ajustes.
static func suena(en: Node, n: String, vol := 1.0, tono := 1.0) -> void:
	if not en.is_inside_tree():
		return
	var a := AudioStreamPlayer.new()
	a.stream = load(DIR + n + ".ogg")
	a.volume_db = linear_to_db(vol)
	a.pitch_scale = tono
	a.finished.connect(a.queue_free)
	en.get_tree().root.add_child(a)
	a.play()

static func miles(n: int) -> String:
	return KitUI.fmt_int(n)

static func rotulo(en: Control, s: String, px: int, col: Color, r: Rect2, al := HORIZONTAL_ALIGNMENT_LEFT, peso := 600, cursiva := false, texto := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", fuente(peso, cursiva, texto))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.01, 0.03, 0.08, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(l)
	l.position = r.position
	l.size = r.size
	return l

static func ancho(s: String, px: int, peso := 800, cursiva := true) -> float:
	return fuente(peso, cursiva).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
