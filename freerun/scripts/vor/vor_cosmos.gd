class_name VorCosmos
extends Node3D
## VOR en el espacio profundo. No hay suelo, ni base, ni planetas: solo él, que no se acaba por abajo,
## y una persona a su tamaño real sobre una roca a la deriva. El jugador está en el origen y mira hacia -Z.

const ESCALA := 60.0                     # VOR mide 100 unidades: seis kilómetros
const OJO := Vector3(3.0, 12.0, 80.0)     # el jugador, en unidades de VOR 

var vor: Vor
var reloj := 0.0
var _mats: Array[ShaderMaterial] = []
var _cielo: ShaderMaterial
var _lente: ColorRect
var figura: MeshInstance3D
const FIGURA := Vector3(0.6, 0, -2.6)
var _sol: DirectionalLight3D
var _flotan: Array = []                  # [nodo, posición, semilla, amplitud]
var _piedra := {}

func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.004, 0.004, 0.010)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.82
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	we.environment = e
	add_child(we)
	_sol = DirectionalLight3D.new()
	_sol.light_color = Color(1.0, 0.76, 0.50)
	_sol.light_energy = 1.0
	_sol.shadow_enabled = true
	_sol.directional_shadow_max_distance = 90.0
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sol)
	vor = (load("res://scenes/vor/vor.tscn") as PackedScene).instantiate()
	vor.scale = Vector3.ONE * ESCALA
	vor.position = -OJO * ESCALA
	add_child(vor)
	_sol.look_at_from_position(vor.position + Vector3(900, 95, 0) * Vector3(1, ESCALA, 1), Vector3.ZERO)
	_hace_cielo()
	_hace_galaxias()
	_hace_rocas()
	var cl := CanvasLayer.new()
	cl.layer = -10                       # por debajo de cualquier interfaz
	add_child(cl)
	_lente = ColorRect.new()
	_lente.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/vor/lente.gdshader")
	_lente.material = lm
	_lente.visible = false
	cl.add_child(_lente)

func _m(sh: String) -> ShaderMaterial:
	var a := ShaderMaterial.new()
	a.shader = load("res://shaders/vor/%s.gdshader" % sh)
	_mats.append(a)
	return a

## De unidades de VOR (su propio espacio) a metros del escenario.
func a_mundo(v: Vector3) -> Vector3:
	return (v - OJO) * ESCALA

func _hace_cielo() -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 24000.0
	s.height = 48000.0
	s.radial_segments = 48
	s.rings = 24
	m.mesh = s
	_cielo = _m("cielo")
	_cielo.render_priority = -100
	_cielo.set_shader_parameter("panorama", load("res://assets/vor/cielo.jpg"))
	m.material_override = _cielo
	m.extra_cull_margin = 16000.0
	add_child(m)

func _hace_galaxias() -> void:
	# [centro en unidades de VOR, diámetro, giro, celda, fuerza]
	# galaxias enteras, menores que su mano o que su cabeza: es él quien da la medida
	var l := [[Vector3(-76, 92, -30), 34.0, Vector3(-62, 18, 12), Vector2(0, 0), 1.0], [Vector3(84, 84, -34), 38.0, Vector3(-50, -30, -22), Vector2(1, 0), 1.0],
		[Vector3(66, 128, -50), 30.0, Vector3(-66, -10, 42), Vector2(0, 1), 1.2], [Vector3(-62, 138, -60), 24.0, Vector3(-55, 30, -30), Vector2(1, 1), 1.0],
		[Vector3(-96, 40, -20), 26.0, Vector3(-40, 40, 50), Vector2(1, 0), 0.9], [Vector3(104, 34, -20), 22.0, Vector3(-60, 10, -40), Vector2(0, 0), 1.0]]
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 16:                             # y muchas más, lejanas
		var an := r.randf_range(-1.5, 1.5) + (PI if i > 10 else 0.0)
		l.append([Vector3(sin(an) * 330.0, r.randf_range(-130, 300), -cos(an) * 330.0), r.randf_range(12, 34), Vector3(r.randf_range(-75, -20), rad_to_deg(-an) + r.randf_range(-30, 30), r.randf_range(-60, 60)), Vector2(i % 2, (i / 2) % 2), r.randf_range(0.5, 0.9)])
	for g in l:
		var m := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		q.orientation = PlaneMesh.FACE_Z
		m.mesh = q
		m.position = a_mundo(g[0])
		m.rotation_degrees = g[2]
		m.scale = Vector3.ONE * float(g[1]) * ESCALA
		var a := _m("galaxia")
		a.render_priority = -90
		a.set_shader_parameter("atlas", load("res://assets/vor/galaxias.jpg"))
		a.set_shader_parameter("celda", g[3])
		a.set_shader_parameter("fuerza", g[4])
		m.material_override = a
		add_child(m)

func _mat_piedra(lej: float) -> ShaderMaterial:
	if not _piedra.has(lej):
		var a := _m("piedra")
		a.set_shader_parameter("ta", load("res://assets/vor/roca_c.jpg"))
		a.set_shader_parameter("na", load("res://assets/vor/roca_n.jpg"))
		a.set_shader_parameter("lejania", lej)
		_piedra[lej] = a
	return _piedra[lej]

func _hace_rocas() -> void:
	var g: Node3D = (load("res://assets/vor/rocas.glb") as PackedScene).instantiate()
	var k := {}
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		k[String(m.name)] = m.mesh
	g.free()
	var pon := func(n: String, p: Vector3, rot: Vector3, e: float, lej: float, flota: float) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = k[n]
		m.position = p
		m.rotation_degrees = rot
		m.scale = Vector3.ONE * e
		m.material_override = _mat_piedra(lej)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lej == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		if flota > 0.0:
			_flotan.append([m, p, _flotan.size() * 1.7, flota])
		return m
	# una roca a la deriva: debajo no hay nada
	pon.call("mirador", Vector3(0, 0, 0), Vector3.ZERO, 1.0, 0.0, 0.0)
	# quien mira, a su tamaño real, de pie en el borde de la roca
	var fg: Node3D = (load("res://assets/vor/figura.glb") as PackedScene).instantiate()
	figura = MeshInstance3D.new()
	figura.mesh = (fg.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	fg.free()
	figura.material_override = _m("figura")
	var alto := -9.0
	for v in (k["mirador"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		if Vector2(v.x - FIGURA.x, v.z - FIGURA.z).length() < 0.6:
			alto = maxf(alto, v.y)
	figura.position = Vector3(FIGURA.x, alto - 0.03, FIGURA.z)
	figura.rotation.y = PI - 0.15
	add_child(figura)
	# asteroides y cascotes
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 60:
		var z := -60.0 * pow(1.085, i)
		var x := (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(0.45, 1.5) * absf(z)
		var y := r.randf_range(-0.7, 1.0) * absf(z)
		var lej: float = [0.12, 0.32, 0.52, 0.62][clampi(int(log(absf(z) / 40.0) / 1.2), 0, 3)]
		var m: MeshInstance3D = pon.call("roca_%d" % (i % 3), Vector3(x, y, z), Vector3(r.randf() * 360, r.randf() * 360, 0), absf(z) * r.randf_range(0.002, 0.012), lej, absf(z) * 0.01)
		m.set_meta("gira", r.randf_range(-0.05, 0.05))

func _process(dt: float) -> void:
	reloj += dt
	var t := vor.t_aparece
	for a in _mats:
		a.set_shader_parameter("reloj", reloj)
	for f in _flotan:
		var n: Node3D = f[0]
		n.position = (f[1] as Vector3) + Vector3(0, sin(reloj * 0.25 + float(f[2])) * float(f[3]), 0)
		if n.has_meta("gira"):
			n.rotate_y(float(n.get_meta("gira")) * dt)
	# el espacio se dobla antes de que haya nada que ver
	var dis := 0.0
	if t >= 0.0:
		dis = smoothstep(0.0, 3.0, t) * (1.0 - smoothstep(12.5, 17.0, t))
	_lente.visible = dis > 0.01
	var cam := get_viewport().get_camera_3d()
	if _lente.visible and cam:
		var lm := _lente.material as ShaderMaterial
		var tam := get_viewport().get_visible_rect().size
		var c := vor.global_transform * Vor.NUCLEO
		lm.set_shader_parameter("fuerza", dis if not cam.is_position_behind(c) else 0.0)
		lm.set_shader_parameter("centro", cam.unproject_position(c) / tam)
		lm.set_shader_parameter("aspecto", tam.x / tam.y)
		lm.set_shader_parameter("radio", clampf(75.0 * ESCALA / maxf(cam.global_position.distance_to(c), 1.0) / (2.0 * tan(deg_to_rad(cam.fov * 0.5))), 0.3, 1.2))
		lm.set_shader_parameter("reloj", reloj)
	_cielo.set_shader_parameter("curva", 0.05 + 0.30 * dis)
	if cam:
		_cielo.set_shader_parameter("hacia", (vor.global_transform * Vor.CABEZA - cam.global_position).normalized())
	# la luz del lugar es la suya: sin VOR, penumbra
	var hay := 1.0 if t < 0.0 else smoothstep(8.0, 16.0, t)
	var chispa := 0.0 if t < 0.0 else smoothstep(11.2, 11.7, t) * (1.0 - smoothstep(11.7, 14.5, t))
	_sol.light_energy = (0.05 + 0.75 * hay + 1.2 * chispa) * vor.energia
