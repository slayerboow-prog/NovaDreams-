class_name Cofre
extends Node3D
## Cofre del tesoro (assets/cofre, hecho con tools/cofre/modelo.py). Origen en el suelo, delante = +Z.
## `abre()` : la tapa da un tirón, se vuelca, sale luz de dentro y saltan monedas.

signal abierto

const MODELO := "res://assets/cofre/cofre.glb"
const HERRAJE := [Color(1.0, 0.76, 0.36), Color(0.86, 0.50, 0.28), Color(0.78, 0.84, 0.90), Color(1.0, 0.74, 0.28)]      # 0 normal, 1 bronce, 2 plata, 3 oro
const TAPA_ABIERTA := -1.95

var tapa: Node3D
var monedas: MeshInstance3D
var luz: OmniLight3D
var esta_abierto := false
var _mm: ShaderMaterial
var _quicio := Vector3.ZERO

static var _hojas := {}                        # clase -> material compartido

static func crea(clase := 0, con_sombra := true) -> Cofre:
	var c := Cofre.new()
	c.name = "Cofre"
	c._monta(clase, con_sombra)
	return c

static func hoja(clase: int) -> ShaderMaterial:
	var w = _hojas.get(clase)
	var m: ShaderMaterial = (w as WeakRef).get_ref() if w else null
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load("res://shaders/cofre.gdshader")
		m.set_shader_parameter("color_t", load("res://assets/cofre/color.jpg"))
		m.set_shader_parameter("normal_t", load("res://assets/cofre/normal.png"))
		m.set_shader_parameter("orm_t", load("res://assets/cofre/orm.jpg"))
		m.set_shader_parameter("herraje", HERRAJE[clase])
		m.set_shader_parameter("tinte", 1.0 if clase in [1, 2] else 0.0)
		_hojas[clase] = weakref(m)
	return m

func _monta(clase: int, con_sombra: bool) -> void:
	var g: Node3D = (load(MODELO) as PackedScene).instantiate()
	add_child(g)
	for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = hoja(clase)
		mi.visibility_range_end = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if con_sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tapa = g.find_child("tapa", true, false)
	_quicio = tapa.position
	add_child(_sombra())
	monedas = g.find_child("monedas", true, false)
	monedas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	monedas.visible = false                   # con la tapa cerrada no se dibujan
	_mm = hoja(clase).duplicate()
	monedas.material_override = _mm

## Sombra de contacto: el cofre pesa, no está pegado encima del suelo
static func _sombra() -> MeshInstance3D:
	var gr := GradientTexture2D.new()
	gr.fill = GradientTexture2D.FILL_RADIAL
	gr.fill_from = Vector2(0.5, 0.5)
	gr.fill_to = Vector2(0.5, 0.0)
	gr.gradient = Gradient.new()
	gr.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gr.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gr
	var q := PlaneMesh.new()
	q.size = Vector2(1.3, 0.95)
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position.y = 0.012
	n.visibility_range_end = 25.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _gira(a: float) -> void:
	tapa.rotation.x = a
	tapa.position = _quicio + Vector3(0, -0.022, 0.014) * clampf(a / TAPA_ABIERTA, 0.0, 1.0)      # abierta descansa sobre el borde: sin rendija

## Ya cogido en otra partida: abierto y sin nada
func vacio() -> void:
	esta_abierto = true
	_gira(TAPA_ABIERTA)
	monedas.visible = false

func abre() -> void:
	if esta_abierto:
		return
	esta_abierto = true
	monedas.visible = true
	luz = OmniLight3D.new()
	luz.light_color = Color(1.0, 0.76, 0.38)
	luz.light_energy = 0.0
	luz.omni_range = 3.2
	luz.position = Vector3(0, 0.62, 0.05)
	add_child(luz)
	var t := create_tween()
	t.tween_method(_gira, 0.0, -0.07, 0.10).set_ease(Tween.EASE_OUT)            # tirón: cede la cerradura
	t.tween_method(_gira, -0.07, -0.03, 0.09)
	t.tween_callback(_salta)
	t.tween_method(_gira, -0.03, TAPA_ABIERTA, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_method(_gira, TAPA_ABIERTA, TAPA_ABIERTA + 0.16, 0.12).set_ease(Tween.EASE_OUT)      # rebota en los goznes
	t.tween_method(_gira, TAPA_ABIERTA + 0.16, TAPA_ABIERTA, 0.14).set_ease(Tween.EASE_IN)
	var l := create_tween()
	l.tween_interval(0.19)
	l.tween_property(luz, "light_energy", 2.0, 0.30)
	l.parallel().tween_method(func(v: float): _mm.set_shader_parameter("brasa", v), 0.0, 0.45, 0.30)
	l.tween_interval(0.6)
	l.tween_property(luz, "light_energy", 0.9, 0.9)
	l.parallel().tween_method(func(v: float): _mm.set_shader_parameter("brasa", v), 0.45, 0.1, 0.9)
	l.tween_callback(func(): abierto.emit())

func _salta() -> void:
	# monedas al aire
	var p := CPUParticles3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.021
	cm.bottom_radius = 0.021
	cm.height = 0.005
	cm.radial_segments = 16
	cm.rings = 0
	var oro := StandardMaterial3D.new()
	oro.albedo_color = Color(1.0, 0.70, 0.22)
	oro.metallic = 0.45
	oro.roughness = 0.25
	oro.emission_enabled = true
	oro.emission = Color(1.0, 0.55, 0.12)
	oro.emission_energy_multiplier = 0.2
	var st := SurfaceTool.new()      # de canto: al girar sobre la vertical se ve cara, canto, cara
	st.append_from(cm, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	st.set_material(oro)
	p.mesh = st.commit()
	p.amount = 34
	p.one_shot = true
	p.explosiveness = 0.86
	p.lifetime = 1.15
	p.position = Vector3(0, 0.46, 0.02)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.28, 0.03, 0.14)
	p.direction = Vector3(0, 1, 0.22)
	p.spread = 24.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.1
	p.gravity = Vector3(0, -9.8, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -900.0
	p.angular_velocity_max = 900.0
	p.angle_max = 360.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.emitting = true
	# polvillo dorado que se queda flotando
	var b := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.vertex_color_use_as_albedo = true
	var gr := GradientTexture2D.new()
	gr.fill = GradientTexture2D.FILL_RADIAL
	gr.fill_from = Vector2(0.5, 0.5)
	gr.fill_to = Vector2(0.5, 0.0)
	gr.width = 32
	gr.height = 32
	gr.gradient = Gradient.new()
	gr.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	bm.albedo_texture = gr
	q.material = bm
	b.mesh = q
	b.amount = 40
	b.one_shot = true
	b.explosiveness = 0.55
	b.lifetime = 2.0
	b.position = Vector3(0, 0.5, 0)
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	b.emission_box_extents = Vector3(0.38, 0.05, 0.2)
	b.direction = Vector3.UP
	b.spread = 30.0
	b.initial_velocity_min = 0.25
	b.initial_velocity_max = 1.1
	b.gravity = Vector3(0, 0.12, 0)
	b.damping_min = 0.4
	b.damping_max = 0.9
	b.scale_amount_min = 0.3
	b.color = Color(1.0, 0.82, 0.45, 0.9)
	var ca := Curve.new()
	ca.add_point(Vector2(0, 0))
	ca.add_point(Vector2(0.15, 1))
	ca.add_point(Vector2(1, 0))
	b.scale_amount_curve = ca
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(b)
	b.emitting = true
