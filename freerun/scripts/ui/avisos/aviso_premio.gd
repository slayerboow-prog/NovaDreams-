class_name AvisoPremio
extends Control
## Ficha de recompensa: pieza 3D, contador y nombre. Los datos llegan hechos: aquí no se paga nada.

var placa: AvisoPlaca
var pieza: AvisoMedalla
var cifra: Label
var total := 0
var _n := 0

## d = {pieza:"moneda"|"xp"|"punto", n:int, nombre:String}
static func nuevo(en: Control, d: Dictionary, r: Rect2) -> AvisoPremio:
	var p := AvisoPremio.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(p)
	p.position = r.position
	p.size = r.size
	p.pivot_offset = r.size * 0.5
	p.total = int(d.n)
	p.placa = AvisoPlaca.nueva(p, Rect2(Vector2.ZERO, r.size), AvisoTema.ORO, Vector4(4, 14, 4, 14))
	p.placa.abre = 0.0
	var h := r.size.y
	p.cifra = AvisoTema.rotulo(p, "", 36, AvisoTema.ORO, Rect2(h * 1.04, 2, r.size.x - h, h * 0.64), HORIZONTAL_ALIGNMENT_LEFT, 800, true)
	var nm := AvisoTema.rotulo(p, String(d.nombre), 15, AvisoTema.HIELO, Rect2(h * 1.06, h * 0.57, r.size.x - h, h * 0.34), HORIZONTAL_ALIGNMENT_LEFT, 600)
	p.cifra.modulate.a = 0.0
	nm.modulate.a = 0.0
	nm.set_meta("sale", true)
	p.pieza = AvisoMedalla.nueva(p, String(d.pieza), Vector2(h * 0.52, h * 0.5), h * 0.86, AvisoTema.ORO)
	p.pieza.visible = false
	return p

func _pon(v: float) -> void:
	var n := int(v)
	if n != _n or cifra.text == "":
		_n = n
		cifra.text = "+" + AvisoTema.miles(n)

func entra(i := 0) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(placa, "abre", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		pieza.visible = true
		pieza.aparece(1.0, 0.42, func():
			AvisoTema.suena(self, "premio", 0.8, 1.0 + 0.12 * i)
			AvisoLuz.chispas(self, pieza.position + pieza.size * 0.5, 9, AvisoTema.ORO, AvisoTema.HIELO, 170.0, 0.6))).set_delay(0.10)
	for l in get_children():
		if l is Label:
			tw.tween_property(l, "modulate:a", 1.0, 0.2).set_delay(0.26)
	tw.tween_method(_pon, 0.0, float(total), 0.75).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(cifra, "scale", Vector2(1.12, 1.12), 0.07).set_delay(1.02)
	tw.tween_property(cifra, "scale", Vector2.ONE, 0.2).set_delay(1.10)
	placa.barrido = -1.0
	tw.tween_property(placa, "barrido", 1.0, 0.6).from(0.0).set_delay(1.0)
	tw.chain().tween_callback(func(): placa.barrido = -1.0)
