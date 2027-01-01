class_name SantuarioPoder
extends Node3D
## El lugar escondido donde se consigue una forma: una roca en alto, columnas rotas y un arco, bajo una nebulosa.
## Solo decorado (sin colisión propia): se coloca con el centro a la altura de los pies.
const T := "res://assets/ruinas/tex/"
var oscura := 0.0
var agujero := 0.0
var cielo: ShaderMaterial
var entorno: Environment
var _r := RandomNumberGenerator.new()
var _im: Image

func construye(osc: bool, con_agujero := false, nova := false) -> void:
	oscura = 1.0 if osc else 0.0
	agujero = 1.0 if con_agujero else 0.0
	_r.seed = 21
	var roca := _piedra("m_cliff", Color(0.36, 0.30, 0.27) if not osc else Color(0.22, 0.20, 0.27), 0.55)
	var sillar := _piedra("plaster", Color(0.34, 0.285, 0.25) if not osc else Color(0.21, 0.19, 0.26), 0.30)
	_monte(roca)
	for c: Array in [[-5.2, -7.0, 6.8, 0.62, 0.05], [-8.6, -11.5, 10.5, 0.8, -0.04], [6.2, -9.0, 8.4, 0.7, -0.06], [9.6, -13.0, 12.5, 0.95, 0.03], [3.6, -15.0, 5.2, 0.6, 0.10], [-3.0, -17.0, 7.4, 0.7, -0.08], [12.5, -7.5, 5.6, 0.8, 0.12], [-11.5, -6.0, 7.6, 0.8, 0.02]]:
		_columna(Vector3(c[0], -3.2, c[1]), c[2] + 2.0, c[3], c[4], sillar)
	_arco(Vector3(-7.0, 3.6, -9.2), 3.6, sillar)
	_arco(Vector3(8.0, 5.4, -11.0), 3.0, sillar)
	for i in 30:
		var a := _r.randf() * TAU
		var m := MeshInstance3D.new()
		m.mesh = _pedrusco(_r.randf_range(0.5, 2.8)); m.material_override = roca
		m.position = Vector3(cos(a) * _r.randf_range(4.0, 20.0), _r.randf_range(-3.6, -2.0), sin(a) * _r.randf_range(4.0, 20.0))
		add_child(m)
	if nova:
		for c: Array in [[-10.0, 2.6, -13.0, 4.6], [11.0, 4.2, -14.0, 5.0], [-6.5, 6.8, -22.0, 4.2], [7.5, 0.2, -18.0, 4.0], [15.0, 8.0, -24.0, 5.5]]: _isla(Vector3(c[0], c[1], c[2]), c[3], roca, sillar)
	entorno = Environment.new()
	cielo = ShaderMaterial.new(); cielo.shader = load("res://shaders/formas/cielo_poder.gdshader")
	cielo.set_shader_parameter("ruido", FormaPoder.ruido())
	cielo.set_shader_parameter("nova", 1.0 if nova else 0.0)
	cielo.set_shader_parameter("oscura", oscura); cielo.set_shader_parameter("agujero", agujero)
	var sk := Sky.new(); sk.sky_material = cielo; sk.process_mode = Sky.PROCESS_MODE_QUALITY; sk.radiance_size = Sky.RADIANCE_SIZE_64
	entorno.sky = sk
	entorno.background_mode = Environment.BG_SKY
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.55, 0.52, 0.72) if not osc else Color(0.46, 0.38, 0.72)
	entorno.ambient_light_energy = 0.30
	entorno.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	entorno.fog_enabled = true; entorno.fog_density = 0.016; entorno.fog_light_energy = 1.0
	entorno.fog_light_color = Color(0.30, 0.28, 0.46) if not osc else Color(0.12, 0.07, 0.27); entorno.fog_sky_affect = 0.0
	if nova:
		entorno.fog_light_color = Color(0.26, 0.15, 0.26); entorno.ambient_light_color = Color(0.62, 0.44, 0.60)
	entorno.glow_enabled = true; entorno.glow_intensity = 0.62 if nova else 0.78; entorno.glow_bloom = 0.04; entorno.glow_hdr_threshold = 0.95
	for l: Array in [[Vector3(-0.72, -0.55, 0.30), 1.05, Color(1.0, 0.80, 0.58) if not osc else Color(0.66, 0.42, 1.0)], [Vector3(0.62, -0.42, -0.60), 0.75, Color(0.72, 0.76, 1.0) if not osc else Color(0.55, 0.50, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.light_energy = l[1]; d.light_color = l[2]; d.shadow_enabled = l[1] > 0.5
		add_child(d)
		d.look_at_from_position(Vector3.ZERO, l[0])

func _piedra(n: String, c: Color, escala: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = RuinasPaquete.trae(T + n + "_c.jpg"); m.albedo_color = c
	if ResourceLoader.exists(T + n + "_n.png"):
		m.normal_enabled = true; m.normal_texture = RuinasPaquete.trae(T + n + "_n.png"); m.normal_scale = 1.6
	m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * escala
	m.roughness = 0.92
	return m

func _h(x: float, z: float) -> float:
	var im := _im
	var r := Vector2(x, z).length()
	var t := smoothstep(0.55, 6.0, r)
	var n := im.get_pixel(posmod(int(x * 21.0 + 400.0), 256), posmod(int(z * 21.0 + 400.0), 256)).r - 0.5
	var n2 := im.get_pixel(posmod(int(x * 67.0 + 90.0), 256), posmod(int(z * 67.0 + 30.0), 256)).r - 0.5
	return -3.6 * t + (n * 2.6 + absf(n2) * -0.55) * smoothstep(1.15, 2.8, r) * 0.55 - 0.02

func _monte(mat: Material) -> void:
	_im = FormaPoder.ruido().get_image()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	const N := 64
	const L := 9.0
	var v: PackedVector3Array = []
	for j in N + 1:
		for i in N + 1:
			var x := (i / float(N) - 0.5) * 2.0; var z := (j / float(N) - 0.5) * 2.0
			x = signf(x) * pow(absf(x), 1.5) * L; z = signf(z) * pow(absf(z), 1.5) * L      # más detalle bajo los pies
			v.append(Vector3(x, _h(x, z), z))
	for j in N:
		for i in N:
			var q := j * (N + 1) + i
			for k: int in [q, q + 1, q + N + 1, q + 1, q + N + 2, q + N + 1]: st.add_vertex(v[k])
	st.generate_normals()
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = mat
	add_child(m)

func _pedrusco(t: float) -> Mesh:
	var s := SphereMesh.new(); s.radial_segments = 9; s.rings = 6; s.radius = 0.5; s.height = 1.0
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var q := _r.randf() * 90.0
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i: int in a[Mesh.ARRAY_INDEX]:
		var p := v[i].snappedf(0.001)
		st.add_vertex(v[i] * t * (0.7 + 0.5 * fmod(absf(sin(p.dot(Vector3(12.9, 78.2, 37.7)) + q) * 437.5), 1.0)))
	st.generate_normals()
	return st.commit()

func _columna(p: Vector3, alto: float, r: float, inclina: float, mat: Material) -> void:
	var g := Node3D.new(); g.position = p; g.rotation = Vector3(inclina * 0.6, _r.randf() * TAU, inclina); add_child(g)
	var y := 0.0
	while y < alto:                                            # tambores apilados, alguno corrido; el último roto
		var h := minf(_r.randf_range(1.1, 1.7), alto - y + 0.3)
		var c := CylinderMesh.new(); c.radial_segments = 14; c.rings = 1; c.height = h - 0.03
		c.bottom_radius = r * (1.0 - y * 0.012); c.top_radius = r * (1.0 - (y + h) * 0.012)
		var m := MeshInstance3D.new(); m.mesh = c; m.material_override = mat
		m.position = Vector3(_r.randf_range(-0.05, 0.05), y + h * 0.5, _r.randf_range(-0.05, 0.05)); m.rotation.y = _r.randf()
		g.add_child(m)
		y += h
	for q: Array in [[0.3, 1.34], [alto * 0.62, 1.16]]:
		var b := MeshInstance3D.new(); var bm := CylinderMesh.new(); bm.radial_segments = 14; bm.height = 0.34; bm.top_radius = r * q[1]; bm.bottom_radius = r * q[1]
		b.mesh = bm; b.material_override = mat; b.position.y = q[0]; g.add_child(b)
	var t := MeshInstance3D.new(); t.mesh = _pedrusco(r * 2.1); t.material_override = mat; t.position.y = y; g.add_child(t)

## Isla de roca flotante con ruinas encima y una cascada que cae
func _isla(p: Vector3, t: float, roca: Material, sillar: Material) -> void:
	var g := Node3D.new(); g.position = p; add_child(g)
	for i in 3:
		var m := MeshInstance3D.new(); m.mesh = _pedrusco(t * (1.0 - i * 0.24)); m.material_override = roca
		m.scale = Vector3(1.0, 0.62 + i * 0.2, 1.0); m.position = Vector3(_r.randf_range(-0.4, 0.4), -t * 0.30 * i, 0); g.add_child(m)
	for i in 3:
		_columna(p + Vector3((i - 1) * t * 0.24, t * 0.16, t * 0.10), _r.randf_range(0.9, 2.2), 0.26, _r.randf_range(-0.05, 0.05), sillar)
	_arco(p + Vector3(t * 0.05, t * 0.30, -t * 0.1), t * 0.24, sillar)
	var c := MeshInstance3D.new(); var q := PlaneMesh.new(); q.orientation = PlaneMesh.FACE_Z; q.size = Vector2(t * 0.15, t * 1.5)
	c.mesh = q; var m2 := ShaderMaterial.new(); m2.shader = load("res://shaders/formas/cascada.gdshader"); m2.set_shader_parameter("ruido", FormaPoder.ruido())
	c.material_override = m2; c.position = Vector3(t * 0.16 * signf(-p.x), -t * 0.62, t * 0.50); g.add_child(c)

func _arco(p: Vector3, r: float, mat: Material) -> void:
	var g := Node3D.new(); g.position = p; g.rotation.y = 0.35 * signf(-p.x); add_child(g)
	for i in 9:
		if i == 6: break                                        # roto
		var a := PI * (0.02 + i / 10.0)
		var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.95, r * 0.335, 1.1)
		m.mesh = b; m.material_override = mat
		m.position = Vector3(-cos(a) * r, sin(a) * r, 0); m.rotation.z = -a
		g.add_child(m)
