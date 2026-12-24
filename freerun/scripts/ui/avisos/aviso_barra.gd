class_name AvisoBarra
extends ColorRect

var mat: ShaderMaterial
var valor := 0.0:
	set(v): valor = v; mat.set_shader_parameter("valor", v)
var pulso := 0.0:
	set(v): pulso = v; mat.set_shader_parameter("pulso", v)
var _t := 0.0

static func nueva(en: Control, r: Rect2, c: Color, tramos := 20) -> AvisoBarra:
	var b := AvisoBarra.new()
	b.mat = AvisoTema.material("barra")
	b.material = b.mat
	b.mat.set_shader_parameter("color", c)
	b.mat.set_shader_parameter("tramos", float(tramos))
	b.mat.set_shader_parameter("tam", r.size)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.valor = 0.0
	en.add_child(b)
	b.position = r.position
	b.size = r.size
	return b

func previo(v: float) -> void:
	mat.set_shader_parameter("previo", v)

func _process(dt: float) -> void:
	_t += dt
	mat.set_shader_parameter("t", _t)

func sube(v: float, dur := 0.6) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "valor", v, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "pulso", 1.0, 0.06)
	tw.tween_property(self, "pulso", 0.0, 0.45)
	return tw
