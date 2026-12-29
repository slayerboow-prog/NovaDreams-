class_name Pisoton
extends Node3D
## El empujón de una salida disparada: el suelo se hunde bajo el pie (grietas con luz dentro), las losas del borde se levantan y saltan
## chispas luminosas hacia atrás. Todo se crea una vez y se reutiliza: sin tirones ni basura.

const RADIO := 1.05
const DURA := 2.2
const LOSAS := 11

var t := 9.0
var _hoyo: MeshInstance3D
var _m: ShaderMaterial
var _losas: MultiMeshInstance3D
var _lm: StandardMaterial3D
var _datos := []                          # por losa: [ángulo, radio, tamaño, inclinación]
var _chispas: CPUParticles3D
var _brasas: CPUParticles3D
var _calienta := 12

func _ready() -> void:
	top_level = true
	_m = ShaderMaterial.new()
	_m.shader = preload("res://shaders/pisoton.gdshader")
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * RADIO * 2.0
	_hoyo = MeshInstance3D.new()
	_hoyo.mesh = q
	_hoyo.material_override = _m
	_hoyo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hoyo)
	_lm = StandardMaterial3D.new()
	_lm.roughness = 0.95
	var pr := PrismMesh.new()
	pr.size = Vector3(1.0, 1.0, 0.22)
	pr.material = _lm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = pr
	mm.instance_count = LOSAS
	_losas = MultiMeshInstance3D.new()
	_losas.multimesh = mm
	add_child(_losas)
	_chispas = _luces(34, 0.75, 0.020, 2.6, 6.2, Vector3(0, -7.5, 0), 38.0)
	_brasas = _luces(18, 1.5, 0.032, 0.5, 1.7, Vector3(0, 0.55, 0), 70.0)
	visible = false

func _luces(n: int, vida: float, tam: float, v0: float, v1: float, g: Vector3, abre: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 0.96
	p.lifetime_randomness = 0.5
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.16
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.gravity = g
	p.spread = abre
	p.damping_min = 0.4; p.damping_max = 1.6
	p.scale_amount_min = 0.5; p.scale_amount_max = 1.6
	var cu := Curve.new()
	cu.add_point(Vector2(0, 1)); cu.add_point(Vector2(0.6, 0.7)); cu.add_point(Vector2(1, 0))
	p.scale_amount_curve = cu
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.28, 0.5, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.width = 32; gt.height = 32
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * tam * 3.2
	qm.material = m
	p.mesh = qm
	add_child(p)
	return p

## `sitio`: punto del suelo donde empuja; `n`: hacia dónde mira ese suelo; `d`: hacia dónde sale el atleta; `suelo`: color del suelo
func golpe(sitio: Vector3, n: Vector3, d: Vector3, c: Color, suelo: Color, fuerza: float, ancho := 1.0) -> void:
	t = 0.0
	visible = true
	_calienta = 0
	var x := d.cross(n)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	global_transform = Transform3D(Basis(x, n, x.cross(n)).orthonormalized(), sitio)
	_hoyo.position = Vector3(0, 0.012, 0)
	_hoyo.scale = Vector3.ONE * lerpf(0.75, 1.0, fuerza) * ancho
	_m.set_shader_parameter("semilla", randf() * 6.0)
	_m.set_shader_parameter("tinte", c)
	_m.set_shader_parameter("suelo", suelo)
	_lm.albedo_color = Color(suelo.r * 0.42, suelo.g * 0.42, suelo.b * 0.44)
	_datos.clear()
	for i in LOSAS:
		_datos.append([(i + randf_range(-0.28, 0.28)) / LOSAS * TAU, randf_range(0.37, 0.47) * _hoyo.scale.x, randf_range(0.10, 0.20), randf_range(0.20, 0.50)])
	for p: CPUParticles3D in [_chispas, _brasas]:
		p.color = c.lerp(Color.WHITE, 0.35)
		p.position = Vector3(0, 0.05, 0)
		p.direction = Vector3(0, 1.0, 0) - global_basis.inverse() * d * (0.85 if p == _chispas else 0.2)
		p.restart()
		p.emitting = true
	_pon()

func _process(dt: float) -> void:
	if _calienta > 0:                     # al cargar se dibuja un momento, invisible, para que la primera vez no haya tirón
		_calienta -= 1
		visible = _calienta > 0
		_m.set_shader_parameter("ver", 0.0)
		return
	if not visible: return
	t += dt
	if t > DURA:
		visible = false
		return
	_pon()

func _pon() -> void:
	var h := smoothstep(0.0, 0.07, t) * (1.0 + 0.12 * sin(minf(t * 22.0, PI)))      # cede de golpe y asienta
	var va := 1.0 - smoothstep(DURA * 0.62, DURA, t)
	_m.set_shader_parameter("hondo", minf(h, 1.12))
	_m.set_shader_parameter("luz", smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.25, 1.35, t)))
	_m.set_shader_parameter("ver", va)
	for i in _datos.size():
		var q: Array = _datos[i]
		var a: float = q[0]
		var sal := smoothstep(0.01, 0.10, t) * va
		var fu := Vector3(cos(a), 0, sin(a))
		var b := Basis(Vector3.UP.cross(fu).normalized(), Vector3.UP, fu)
		b = b.rotated(b.x, PI * 0.5 - float(q[3]) * h)                               # tumbada, con el lado del hoyo levantado
		var tam: float = q[2]
		_losas.multimesh.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(tam, tam, tam)), fu * float(q[1]) + Vector3.UP * (tam * 0.30 * sal - (1.0 - sal) * 0.16)))
