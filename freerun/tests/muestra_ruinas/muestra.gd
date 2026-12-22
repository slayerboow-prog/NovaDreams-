class_name MuestraRuinas
extends Node3D
## MUESTRA DE ACABADO (nivel 2) de Ruinas Olvidadas: una plaza de la ciudad antigua. No forma parte del juego:
## vive en tests/, que no se exporta. Los datos los genera tools/muestra_ruinas.

const RAMPAS := [[1.2, 14.5, 13.35, 0.2, 3.4], [1.2, 4.9, 6.05, 0.2, 3.4], [-0.5, -15.5, -21.2, 3.25, 4.2]]
const DIR := "res://tests/muestra_ruinas/"
var man := {}
var dir := ""
var tris := 0
var sun_dir := Vector3.UP

func tex(f: String, mip := true) -> ImageTexture:
	var im := Image.load_from_file(dir + "/tex/" + f)
	if mip:
		im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func build(d: String) -> void:
	dir = d
	man = JSON.parse_string(FileAccess.get_file_as_string(d + "/plaza.json"))
	sun_dir = Vector3(man.sun[0], man.sun[1], man.sun[2])
	var f := FileAccess.open(d + "/plaza.bin", FileAccess.READ)
	var ruido := tex("ruido.png")
	var sh: Shader = load(DIR + "piedra.gdshader")
	# nombre: textura, tinte, gris, variación, relieve
	var D := {
		"wall": ["brick", Vector3(1.2, 1.02, 0.79), 0.35, 0.0, 1.0], "rubble": ["rubble", Vector3(1.18, 0.95, 0.68), 0.2, 0.0, 1.2],
		"trim": ["trim", Vector3(0.95, 0.88, 0.76), 0.4, 0.34, 0.8], "floor": ["trim", Vector3(0.95, 0.86, 0.72), 0.45, 0.42, 0.9],
		"ground": ["ground", Vector3(1.25, 1.06, 0.8), 0.2, 0.0, 1.0], "roof": ["roof", Vector3(1.55, 1.15, 0.92), 0.15, 0.75, 0.5],
		"under": ["roof", Vector3(0.5, 0.4, 0.35), 0.0, 0.0, 0.5], "wood": ["wood", Vector3(0.82, 0.70, 0.56), 0.35, 0.6, 1.0],
		"blue": ["wood", Vector3(0.42, 1.0, 1.35), 0.75, 0.5, 1.0], "iron": ["wood", Vector3(0.22, 0.2, 0.2), 0.8, 0.0, 0.5],
		"m_cliff": ["m_cliff", Vector3(1.75, 0.98, 0.62), 0.25, 0.0, 1.3], "m_vase": ["m_vase", Vector3(0.62, 0.42, 0.28), 0.3, 0.3, 1.0], "m_boulder": ["m_boulder", Vector3(1.1, 0.95, 0.78), 0.2, 0.0, 1.0],
	}
	for e in man.mats:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var rd := func(k: String) -> PackedByteArray:
			f.seek(int(e[k][0]))
			return f.get_buffer(int(e[k][1]))
		arr[Mesh.ARRAY_VERTEX] = vecs(rd.call("P"), 3)
		arr[Mesh.ARRAY_NORMAL] = vecs(rd.call("N"), 3)
		arr[Mesh.ARRAY_TEX_UV] = vecs(rd.call("UV"), 2)
		arr[Mesh.ARRAY_INDEX] = rd.call("T").to_int32_array()
		var cb: PackedByteArray = rd.call("C")
		var kb: PackedByteArray = rd.call("K")
		var col := PackedColorArray()
		var u2 := PackedVector2Array()
		col.resize(int(e.nv))
		u2.resize(int(e.nv))
		for i in int(e.nv):                     # máscaras: UV2.x = tono (entero) + revoco, UV2.y = suciedad, COLOR.a = musgo
			var q := i * 4
			col[i] = Color8(cb[q], cb[q + 1], cb[q + 2], kb[q + 3])
			u2[i] = Vector2(kb[q + 2] / 8 + kb[q] / 255.0 * 0.98, kb[q + 1] / 255.0)
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_TEX_UV2] = u2
		var n: String = e.name
		if n != "veg":
			arr[Mesh.ARRAY_TANGENT] = tangents(arr)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = am
		tris += int(e.nt)
		add_child(mi)
		var m := ShaderMaterial.new()
		if n == "veg":
			m.shader = load(DIR + "hoja.gdshader")
			m.set_shader_parameter("tex", tex("veg.png"))
		elif n == "cloth":
			m.shader = load(DIR + "tela.gdshader")
			m.set_shader_parameter("ruido", ruido)
		elif n == "dark":
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.albedo_color = Color(0.022, 0.017, 0.013)
			mi.material_override = sm
			continue
		else:
			var s: Array = D.get(n, [n, Vector3.ONE, 0.0, 0.0, 1.0])
			m.shader = sh
			m.set_shader_parameter("ta", tex(s[0] + "_c.jpg"))
			m.set_shader_parameter("na", tex(s[0] + "_n.png"))
			m.set_shader_parameter("tinte", s[1])
			m.set_shader_parameter("gris", s[2])
			m.set_shader_parameter("vari", s[3])
			m.set_shader_parameter("bump", s[4])
			m.set_shader_parameter("ruido", ruido)
			m.set_shader_parameter("agua_y", global_position.y + float(man.water))
			m.set_shader_parameter("suave", {"trim": 0.45, "floor": 0.4, "roof": 0.15, "wall": 0.15}.get(n, 0.0))
			if n == "wall":
				m.set_shader_parameter("capa", 1.0)
				m.set_shader_parameter("tb", tex("plaster_c.jpg"))
				m.set_shader_parameter("nb", tex("plaster_n.png"))
		if n in ["m_cliff", "iron", "ground", "floor"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = m
	_agua(ruido)
	_colision()

## Bytes crudos a PackedVector2/3Array sin recorrerlos: se les pone la cabecera de Variant.
func vecs(b: PackedByteArray, n: int) -> Variant:
	var h := PackedByteArray()
	h.resize(8)
	h.encode_u32(0, TYPE_PACKED_VECTOR3_ARRAY if n == 3 else TYPE_PACKED_VECTOR2_ARRAY)
	h.encode_u32(4, b.size() / (4 * n))
	h.append_array(b)
	return bytes_to_var(h)

func tangents(arr: Array) -> PackedFloat32Array:
	var st := SurfaceTool.new()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		a2[k] = arr[k]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
	st.create_from(am, 0)
	st.generate_tangents()
	return st.commit_to_arrays()[Mesh.ARRAY_TANGENT]

func _agua(ruido: Texture2D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := float(man.water)
	var xs := range(-50, 51)
	var zs := [6.55, 6.8, 7.1, 7.6, 8.4, 9.7, 11.0, 11.8, 12.3, 12.6, 12.85]
	for x in xs:
		for z in zs:
			var d: float = minf(z - 6.55, 12.85 - z) / 3.2
			var esp := 0.0
			for cx in [-13.6, 13.5]:
				esp = maxf(esp, 1.0 - Vector2(x - cx, (z - 7.0) * 0.9).length() / 2.2)
			st.set_color(Color(d, maxf(esp, 0.0), 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, y, z))
	var w := zs.size()
	for i in xs.size() - 1:
		for j in w - 1:
			var a := i * w + j
			for k in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "agua.gdshader")
	m.set_shader_parameter("ondas", tex("ondas.png"))
	m.set_shader_parameter("ruido", ruido)
	mi.material_override = m
	add_child(mi)
	# caños que caen al canal desde las bocas del muelle
	for cx in [-13.6, 13.5]:
		var s2 := SurfaceTool.new()
		s2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 9:
			var t := i / 8.0
			for u in 2:
				s2.set_uv(Vector2(u, t))
				s2.set_normal(Vector3(0, 0.3, 1).normalized())
				s2.add_vertex(Vector3(cx + (u - 0.5) * (1.45 - 0.15 * t), lerpf(-1.05, y - 0.02, t * t), 6.55 + 0.75 * t))
		for i in 8:
			for k in [0, 1, 2, 2, 1, 3]:
				s2.add_index(i * 2 + k)
		var c := MeshInstance3D.new()
		c.mesh = s2.commit()
		var cm := ShaderMaterial.new()
		cm.shader = load(DIR + "chorro.gdshader")
		cm.set_shader_parameter("ruido", ruido)
		c.material_override = cm
		add_child(c)

func _colision() -> void:
	var b := StaticBody3D.new()
	add_child(b)
	for c in man.col:
		if RAMPAS.any(func(r): return absf(c[0] - r[0]) < 0.3 and c[3] <= r[4] + 0.3 and -c[1] > minf(r[1], r[2]) - 0.3 and -c[1] < maxf(r[1], r[2]) + 0.3):
			continue              # los peldaños los sustituye la rampa
		var s := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(absf(c[3]), absf(c[5]), absf(c[4]))
		s.shape = bx
		s.position = Vector3(c[0], c[2], -c[1])
		s.rotation.y = c[6]
		b.add_child(s)
	# rampas invisibles en los escalones: (x, z del pie, z de arriba, alto, ancho)
	for r in RAMPAS:
		var cs := CollisionShape3D.new()
		var cp := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for sx in [-0.5, 0.5]:
			pts.append_array([Vector3(r[0] + sx * r[4], 0, r[1]), Vector3(r[0] + sx * r[4], 0, r[2]), Vector3(r[0] + sx * r[4], r[3], r[2])])
		cp.points = pts
		cs.shape = cp
		b.add_child(cs)

## Cielo escaneado, sol y tono. La luz indirecta ya va horneada con este mismo cielo.
func ambiente(e: Environment, sun: DirectionalLight3D) -> void:
	var sky := Sky.new()
	var pm := ShaderMaterial.new()
	var s := Shader.new()
	s.code = "shader_type sky;\nuniform sampler2D t : filter_linear, repeat_enable;\nuniform float g = 0.0;\nvoid sky() { vec2 u = SKY_COORDS; vec3 c = texture(t, vec2(u.x + g, min(u.y, 0.497))).rgb; c = min(c, vec3(6.0)); float h = 1.0 - smoothstep(0.0, 0.16, EYEDIR.y); c = pow(c, vec3(0.78)) * vec3(1.0, 1.12, 1.12); c = mix(c, vec3(dot(c, vec3(0.2, 0.7, 0.1))), 0.12); COLOR = mix(c, vec3(0.72, 0.78, 0.82), max(h * 0.5, 1.0 - smoothstep(-0.03, 0.03, EYEDIR.y))); }"
	pm.shader = s
	var im := Image.load_from_file(dir + "/tex/cielo.exr") if FileAccess.file_exists(dir + "/tex/cielo.exr") else Image.load_from_file(dir + "/tex/cielo.hdr")
	pm.set_shader_parameter("t", ImageTexture.create_from_image(im))
	pm.set_shader_parameter("g", 0.5 - float(man.sky_az) / TAU - (0.5 + atan2(sun_dir.x, -sun_dir.z) / TAU))
	sky.sky_material = pm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 1.0
	e.ambient_light_energy = 1.1
	e.background_energy_multiplier = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.tonemap_exposure = 0.92
	e.fog_enabled = true
	e.fog_light_color = Color(0.72, 0.76, 0.78)
	e.fog_density = 0.0022
	e.fog_aerial_perspective = 0.3
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.35
	e.glow_hdr_threshold = 1.3
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.03
	e.adjustment_saturation = 1.0
	sun.look_at_from_position(sun_dir * 50.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.89, 0.74)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48.0
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 1.4
	sun.shadow_bias = 0.09
