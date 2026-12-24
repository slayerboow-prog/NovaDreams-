class_name AvisoMision
extends Control
## Panel de misión activa: arriba a la izquierda, entre la pausa y las barras, sin tapar el marcador.

const W := 442.0
const H := 96.0
var placa: AvisoPlaca
var barra: AvisoBarra
var titulo: Label
var meta: Label
var cuenta: Label
var _sec: Array = []
var _q: Control
var _de := 1

## d = {mision, objetivo, van, de, secundarios:[[texto, hecho]]}
static func nuevo(en: Control, d: Dictionary) -> AvisoMision:
	var m := AvisoMision.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(m)
	m.position = Vector2(126, 12)
	m.placa = AvisoPlaca.nueva(m, Rect2(0, 0, W, H), AvisoTema.CIAN, Vector4(4, 18, 4, 18), 6.0)
	m.placa.abre = 0.0
	m._q = m.placa.dentro()
	AvisoIcono.nuevo(m._q, "objetivo", AvisoTema.CIAN, Vector2(38, 36), 36)
	m.titulo = AvisoTema.rotulo(m._q, String(d.mision), 15, AvisoTema.ORO, Rect2(66, 7, 270, 20), HORIZONTAL_ALIGNMENT_LEFT, 700)
	m.meta = AvisoTema.rotulo(m._q, String(d.objetivo), 23, AvisoTema.HIELO, Rect2(66, 25, 300, 28), HORIZONTAL_ALIGNMENT_LEFT, 700, true)
	m.cuenta = AvisoTema.rotulo(m._q, "", 30, AvisoTema.HIELO, Rect2(W - 92, 12, 76, 38), HORIZONTAL_ALIGNMENT_RIGHT, 800, true)
	m.cuenta.pivot_offset = Vector2(50, 19)
	m.barra = AvisoBarra.nueva(m._q, Rect2(66, 56, W - 82, 9), AvisoTema.CIAN, int(d.de))
	m._de = int(d.de)
	var x := 74.0
	for s in d.secundarios:
		var i := AvisoIcono.nuevo(m._q, "rombo", AvisoTema.VERDE if s[1] else AvisoTema.SUAVE, Vector2(x, 80), 14)
		i.dibuja = 1.0 if s[1] else 0.0
		var l := AvisoTema.rotulo(m._q, String(s[0]), 14, AvisoTema.SUAVE, Rect2(x + 13, 70, 180, 19), HORIZONTAL_ALIGNMENT_LEFT, 500, false, true)
		m._sec.append([i, l])
		x += 178.0
	m._cuenta(int(d.van))
	m._q.modulate.a = 0.0
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m.placa, "abre", 1.0, 0.40).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(m._q, "modulate:a", 1.0, 0.25).set_delay(0.18)
	tw.tween_callback(m.barra.sube.bind(float(d.van) / float(d.de), 0.5)).set_delay(0.3)
	return m

func _cuenta(n: int) -> void:
	cuenta.text = "%d/%d" % [n, _de]

## Avanza el objetivo: la barra se llena, el contador golpea y la placa se enciende.
func avanza(van: int) -> void:
	AvisoTema.suena(self, "objetivo", 0.6, 1.12)
	barra.sube(float(van) / _de, 0.55)
	var tw := create_tween().set_parallel()
	tw.tween_property(placa, "barrido", 1.0, 0.8).from(0.0)
	tw.tween_property(placa, "halo", 1.0, 0.15)
	tw.tween_property(placa, "halo", 0.35, 0.8).set_delay(0.2)
	tw.tween_callback(_cuenta.bind(van)).set_delay(0.5)
	tw.tween_property(cuenta, "scale", Vector2(1.35, 1.35), 0.08).set_delay(0.46)
	tw.tween_property(cuenta, "scale", Vector2.ONE, 0.3).set_delay(0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): placa.barrido = -1.0)

func secundario(i: int) -> void:
	var ic: AvisoIcono = _sec[i][0]
	var l: Label = _sec[i][1]
	ic.col = AvisoTema.VERDE
	var tw := create_tween().set_parallel()
	tw.tween_property(ic, "dibuja", 1.0, 0.25)
	tw.tween_property(ic, "scale", Vector2(1.7, 1.7), 0.1)
	tw.tween_property(ic, "scale", Vector2.ONE, 0.3).set_delay(0.12)
	tw.tween_property(l, "theme_override_colors/font_color", AvisoTema.VERDE, 0.3)

func cierra() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(_q, "modulate:a", 0.0, 0.15)
	tw.tween_property(placa, "abre", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)
