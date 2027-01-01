class_name DimMirador
extends Dimension
## EL MIRADOR: la cornisa por la que se llega a las Ruinas, con la isla entera delante. El paisaje y la piedra vienen pintados con
## la misma luz (tools/isla): aquí solo se levantan, se les pone colisión, viento, agua que corre y niebla.

const DE := "res://assets/historia/mirador/"
var fin := Vector3.ZERO                       # la puerta a las Ruinas
var _niebla: Array = []
var _h: Dictionary

func levanta() -> void:
	titulo = "LAS RUINAS OLVIDADAS"
	meta = "Llega a la puerta"
	suelo = -3.0
	caida = -9.0
	abre_a = -1.0
	_h = JSON.parse_string(FileAccess.get_file_as_string(DE + "mirador.json"))
	var dat := FileAccess.get_file_as_bytes(DE + "mirador.bin").decompress(int(_h.bytes), FileAccess.COMPRESSION_DEFLATE)
	o = DimObra.new(self)
	var ruido: Texture2D = load(DimObra.RUIDO)
	for k: String in ["roca", "obra", "hiedra"]:
		var me := _malla(dat, k)
		var mi := MeshInstance3D.new()
		mi.name = k.capitalize()
		mi.mesh = me
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mirador/%s.gdshader" % ("hiedra" if k == "hiedra" else "horneado"))
		m.set_shader_parameter("ruido", ruido)
		if k != "hiedra":
			m.set_shader_parameter("lamina", load(DE + "mirador_%s.jpg" % k))
			m.set_shader_parameter("detalle", load(DimObra.TEX + ("m_cliff_c.jpg" if k == "roca" else "plaster_c.jpg")))
			m.set_shader_parameter("escala", 0.30 if k == "roca" else 0.55)
			m.set_shader_parameter("fuerza", 0.50 if k == "roca" else 0.80)
		mi.material_override = m
		add_child(mi)
		tris += me.surface_get_array_index_len(0) / 3
		if k == "roca":
			var cs := ConcavePolygonShape3D.new()
			cs.set_faces(me.get_faces())
			o.forma(Vector3.ZERO, cs, Transform3D(), false)
	for c: Array in _h.cajas:
		var t := Vector3(c[3], c[5], c[4])
		o.forma(Vector3(c[0], c[2], -c[1]), CiudadObra._box(t), Transform3D(Basis(Vector3.UP, c[6]), Vector3(c[0], c[2], -c[1])))
	var pie: Array = (_h.ruta as Array).map(func(q: Array) -> Vector3: return Vector3(q[0], q[2], -q[1]))
	fin = pie.back()
	var va := (fin - (pie[3] as Vector3)) * Vector3(1, 0, 1)
	controles = [[Vector3(0.9, 0.3, 1.2), Vector3.FORWARD], [pie[3] + Vector3.UP * 0.15, va.normalized()], [pie[5] + Vector3.UP * 0.3, va.normalized()]]
	ruta = [Vector2(1.3, -5.0)]
	for q: Vector3 in pie: ruta.append(Vector2(q.x, q.z))
	_plantas(dat)
	_estandarte()
	_nieblas(ruido)
	_luz()

func _malla(dat: PackedByteArray, k: String) -> ArrayMesh:
	var lee := func(n: String, porv: int) -> PackedFloat32Array:
		var d: Array = _h.mallas[n]
		return dat.slice(int(d[0]), int(d[0]) + int(d[1]) * porv * 4).to_float32_array()
	var v3 := func(f: PackedFloat32Array) -> PackedVector3Array: return f.to_byte_array().to_vector3_array()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v3.call(lee.call(k + "_v", 3))
	if _h.mallas.has(k + "_n"): arr[Mesh.ARRAY_NORMAL] = v3.call(lee.call(k + "_n", 3))
	if _h.mallas.has(k + "_uv"): arr[Mesh.ARRAY_TEX_UV] = (lee.call(k + "_uv", 2) as PackedFloat32Array).to_byte_array().to_vector2_array()
	else:
		var dc: Array = _h.mallas[k + "_c"]
		var co := PackedColorArray()
		co.resize(int(dc[1]))
		for i in int(dc[1]): co[i] = Color8(dat[int(dc[0]) + i * 4], dat[int(dc[0]) + i * 4 + 1], dat[int(dc[0]) + i * 4 + 2])
		arr[Mesh.ARRAY_COLOR] = co
	var di: Array = _h.mallas[k + "_i"]
	arr[Mesh.ARRAY_INDEX] = dat.slice(int(di[0]), int(di[0]) + int(di[1]) * 4).to_int32_array()
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return me

## Las mismas matas que dieron sombra al hornear la luz, en su mismo sitio
func _plantas(dat: PackedByteArray) -> void:
	for k: String in _h.plantas:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DE + k + ".jpg")
		m.albedo_color = Color(0.72, 0.78, 0.66) if k == "helecho" else Color(0.46, 0.54, 0.40)      # la hoja escaneada, al sol de aquí, se pasaba de clara
		m.roughness = 0.75
		m.metallic_specular = 0.25
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var n := 0
		while _h.mallas.has("%s%d_v" % [k, n]): n += 1
		for i in n:
			var ps: Array = (_h.plantas[k] as Array).filter(func(p: Array) -> bool: return int(p[5]) % n == i)
			if ps.is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _malla(dat, "%s%d" % [k, i])
			mm.instance_count = ps.size()
			for j in ps.size():
				var p: Array = ps[j]
				mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, p[4]).scaled(Vector3.ONE * float(p[3])), Vector3(p[0], p[2], -p[1])))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			tris += mm.mesh.surface_get_array_index_len(0) / 3 * ps.size()

func _estandarte() -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.orientation = PlaneMesh.FACE_Z
	q.size = Vector2(1.55, 3.5)
	q.subdivide_depth = 20; q.subdivide_width = 3
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mirador/estandarte.gdshader")
	m.set_shader_parameter("signo", load("res://assets/tienda/camiseta_alas/logo.png"))
	m.set_shader_parameter("ruido", load(DimObra.RUIDO))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(-7.6, 3.75, -2.75)
	mi.rotation.y = 0.29
	add_child(mi)

func _nieblas(ruido: Texture2D) -> void:
	var rg := RandomNumberGenerator.new(); rg.seed = 5
	for d: Array in [[Vector3(-16, -9, -34), 60.0, 16.0, 0.75], [Vector3(24, -11, -46), 76.0, 18.0, 0.80], [Vector3(4, -7.5, -22), 40.0, 10.0, 0.55], [Vector3(30, -7.0, -16), 34.0, 9.0, 0.60], [Vector3(14, -6.0, 3), 24.0, 8.0, 0.55], [Vector3(-30, -4, -60), 80.0, 18.0, 0.5], [Vector3(60, -5, -60), 90.0, 20.0, 0.5]]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(d[1], d[2])
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mirador/niebla.gdshader")
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("semilla", rg.randf() * 5.0)
		m.set_shader_parameter("fuerza", d[3])
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = d[0]
		add_child(mi)
		_niebla.append(mi)

func _luz() -> void:
	ambiente({}, Color(0.56, 0.66, 0.82), 0.85, Color(0.5, 0.56, 0.66), 0.0)
	var cs := ShaderMaterial.new()
	cs.shader = load("res://shaders/mirador/cielo.gdshader")
	cs.set_shader_parameter("frente", load(DE + "frente.jpg"))
	cs.set_shader_parameter("vuelta", load(DE + "vuelta.jpg"))
	cs.set_shader_parameter("aguas", load(DE + "aguas.png"))
	cs.set_shader_parameter("ruido", load(DimObra.RUIDO))
	env.sky.sky_material = cs
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY          # los reflejos, una vez; el agua y el haz se mueven solo en pantalla
	env.fog_enabled = false
	env.glow_enabled = false                                 # el resplandor ya viene en la pintura
	var s: Array = _h.sol
	sol(Vector3(s[0], s[2], -s[1]), Color(1.0, 0.86, 0.70), 2.1)
	soles[0].shadow_opacity = 1.0

## La llegada: se baja desde el arco, se ve la isla entera y la cámara se queda detrás del atleta
const LLEGA := 7.0
var _t := LLEGA - 2.5 if bool(SaltoRun.hecho_de(MiradorRun.REG_M).get("done", false)) else 0.0      # quien ya ha estado ve solo el final
func _llegada(dt: float, run: SaltoRun) -> void:
	_t += dt
	var x := clampf(_t / LLEGA, 0.0, 1.0)
	var k := x * x * (3.0 - 2.0 * x)
	var ojo := Vector3(-2.2, 4.9, 7.0).lerp(Vector3(2.1, 2.05, 5.9), k)
	var mira := Vector3(-1.6, 10.5, -40.0).lerp(Vector3(-1.9, 9.4, -40.0), k)
	run.camara_plano(position + ojo, position + mira, lerpf(70.0, 62.0, k))
	if _t >= LLEGA: run.camara_fuera()

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	if _t < LLEGA:
		_llegada(dt, run)
		if run.player.speed() > 1.0 and _t > 1.5: _t = LLEGA; run.camara_fuera()      # quien quiera correr, corre
	# aquí se viene a mirar: si no se toca la cámara, baja y enseña la isla en vez del suelo
	var ca: CameraRig = run.game.camera
	if ca.manual_timer > 0.8 or run.run_t < 2.0: ca.pitch = lerpf(ca.pitch, 0.04, 1.0 - exp(-7.0 * dt))
	var c: Vector3 = run.game.camera.global_position - position
	for n: MeshInstance3D in _niebla: n.rotation.y = atan2(c.x - n.position.x, c.z - n.position.z)
	if Vector2(p.x - fin.x, p.z - fin.z).length() < 1.6 and absf(p.y - fin.y) < 2.0 and run._fin_t < 0.0: run._fin_t = 1.99      # sin rótulos: se cruza y ya se está dentro

func marca() -> Variant:
	return position + fin + Vector3.UP * 1.6

func piloto(p: Vector3) -> Vector2:
	for q: Vector2 in ruta:
		if q.y < p.z - 0.5: return q                 # el camino va siempre hacia el Templo
	return ruta.back()
