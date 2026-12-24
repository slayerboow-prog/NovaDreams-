class_name AvisoMedalla
extends TextureRect
## Emblema con relieve: gira en 3D, destella y la luz lo recorre en reposo.

var mat: ShaderMaterial
var giro := 0.0:
	set(v): giro = v; mat.set_shader_parameter("giro", wrapf(v, -PI, PI))
var barrido := -1.0:
	set(v): barrido = v; mat.set_shader_parameter("barrido", v)
var destello := 0.0:
	set(v): destello = v; mat.set_shader_parameter("destello", v)
var _t := 0.0

static func nueva(en: Control, n: String, centro: Vector2, lado: float, aura := AvisoTema.CIAN) -> AvisoMedalla:
	var m := AvisoMedalla.new()
	m.mat = AvisoTema.material("medalla")
	m.material = m.mat
	m.texture = AvisoTema.tex(n)
	m.mat.set_shader_parameter("relieve", AvisoTema.relieve(n))
	m.mat.set_shader_parameter("aura", aura)
	m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	m.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(m)
	m.size = Vector2(lado, lado)
	m.pivot_offset = m.size * 0.5
	m.position = centro - m.size * 0.5
	return m

func _process(dt: float) -> void:
	_t += dt
	mat.set_shader_parameter("reposo", _t)

## Aparece: viene de lejos girando, clava con destello blanco. `golpea` se llama en el impacto.
func aparece(vueltas: float, dur: float, golpea: Callable) -> void:
	scale = Vector2(0.05, 0.05)
	modulate.a = 0.0
	giro = -TAU * vueltas
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, dur * 0.25)
	tw.tween_property(self, "scale", Vector2(1.22, 1.22), dur * 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "giro", 0.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(self, "scale", Vector2(0.95, 0.95), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		destello = 0.85
		golpea.call())
	tw.chain().tween_property(self, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "destello", 0.0, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func brilla(dur := 0.9) -> void:
	barrido = 0.0
	var tw := create_tween()
	tw.tween_property(self, "barrido", 1.0, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): barrido = -1.0)
