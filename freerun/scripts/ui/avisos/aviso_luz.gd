class_name AvisoLuz
extends ColorRect
## Haces, núcleo y onda de choque detrás del emblema, y las chispas del impacto.

var mat: ShaderMaterial
var fuerza := 0.0:
	set(v): fuerza = v; mat.set_shader_parameter("haces", v)
var nucleo := 0.0:
	set(v): nucleo = v; mat.set_shader_parameter("nucleo", v)
var onda := -1.0:
	set(v): onda = v; mat.set_shader_parameter("onda", v)
var _t := 0.0
static var _chispa: Texture2D

static func nueva(en: Control, centro: Vector2, radio: float, c: Color, c2: Color) -> AvisoLuz:
	var l := AvisoLuz.new()
	l.mat = AvisoTema.material("rayos")
	l.material = l.mat
	l.mat.set_shader_parameter("color", c)
	l.mat.set_shader_parameter("color2", c2)
	l.fuerza = 0.0
	l.nucleo = 0.0
	l.onda = -1.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(l)
	l.size = Vector2(radio, radio) * 2.0
	l.position = centro - l.size * 0.5
	return l

func _process(dt: float) -> void:
	_t += dt
	mat.set_shader_parameter("t", _t)

func estalla(dur := 0.9) -> void:
	onda = 0.0
	nucleo = 1.8
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "onda", 1.0, dur).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "nucleo", 0.85, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "fuerza", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func(): onda = -1.0)

static func _tex() -> Texture2D:
	if _chispa == null:
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var q := Vector2(absf(x - 15.5), absf(y - 15.5)) / 15.5
				var r := q.x + q.y                                    # rombo: la firma del juego
				var a := clampf((0.62 - r) * 9.0, 0.0, 1.0) + 0.45 * pow(clampf(1.0 - q.length(), 0.0, 1.0), 2.5)
				im.set_pixel(x, y, Color(1, 1, 1, minf(a, 1.0)))
		_chispa = ImageTexture.create_from_image(im)
	return _chispa

static func chispas(en: Control, centro: Vector2, n: int, c: Color, c2: Color, fuerza_ := 520.0, vida := 1.1) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _tex()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	p.position = centro
	p.amount = n
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 0.96
	p.spread = 180.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 60.0
	p.initial_velocity_min = fuerza_ * 0.25
	p.initial_velocity_max = fuerza_
	p.damping_min = fuerza_ * 0.75
	p.damping_max = fuerza_ * 1.1
	p.gravity = Vector2(0, 130)
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.scale_amount_min = 0.18
	p.scale_amount_max = 0.72
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1)); cu.add_point(Vector2(0.55, 0.8)); cu.add_point(Vector2(1, 0))
	p.scale_amount_curve = cu
	var g := Gradient.new()
	g.colors = PackedColorArray([c, c2])
	p.color_initial_ramp = g
	en.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p
