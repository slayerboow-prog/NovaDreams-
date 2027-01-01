class_name RuinasVerde
extends Node3D
## La hierba, los helechos y la niebla de las Ruinas. Los sitios están elegidos de antemano (tools/muestra_ruinas/siembra): nunca encima
## de una losa ni delante de un texto, una palanca o una pieza. No tiene colisión.

const LEJOS := 42.0
const CELDA := 21.0

func montar() -> void:
	var r: Resource = RuinasPaquete.trae("res://assets/ruinas/hierba.res")
	var movil := Settings.is_mobile()
	var ruido: Texture2D = RuinasPaquete.trae("res://assets/ruinas/tex/ruido.png")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ruinas/hierba.gdshader")
	m.set_shader_parameter("ruido", ruido)
	m.set_shader_parameter("lejos", LEJOS * (0.62 if movil else 1.0))
	_siembra(r.get_meta("hierba"), [_mata(1), _mata(2)], func(_i: int) -> Material: return m, LEJOS * (0.62 if movil else 1.0) + CELDA * 0.75, 2 if movil else 1, true)
	var ml: Array = r.get_meta("mallas")
	var mats := {}
	for k: String in ["helecho", "mata"]:
		var s := StandardMaterial3D.new()
		s.albedo_texture = RuinasPaquete.trae("res://assets/historia/mirador/%s.jpg" % k)
		s.albedo_color = Color(1.0, 1.06, 0.84) if k == "helecho" else Color(0.66, 0.76, 0.54)
		s.roughness = 0.8
		s.metallic_specular = 0.2
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats[k] = s
	_siembra(r.get_meta("mata"), ml.map(func(q: Array) -> Mesh: return q[0]), func(i: int) -> Material: return mats[ml[i][1]], 46.0 if movil else 70.0, 1, false)
	_nieblas(ruido)

## Reparte los puntos por celdas y tipos: cada celda es un solo dibujo y las que quedan lejos no se dibujan
func _siembra(p: PackedFloat32Array, mallas: Array, mat: Callable, hasta: float, salta: int, tonos: bool) -> void:
	var cel := {}
	for i in range(0, p.size() / 5, salta):
		var k := Vector3i(floori(p[i * 5] / CELDA), floori(p[i * 5 + 2] / CELDA), i / salta % mallas.size())
		if not cel.has(k): cel[k] = PackedInt32Array()
		cel[k].append(i * 5)
	for k: Vector3i in cel:
		var ix: PackedInt32Array = cel[k]
		var c := Vector3((k.x + 0.5) * CELDA, 0.0, (k.y + 0.5) * CELDA)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = tonos
		mm.mesh = mallas[k.z]
		mm.instance_count = ix.size()
		for j in ix.size():
			var q := ix[j]
			mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, p[q + 4]).scaled(Vector3.ONE * p[q + 3]), Vector3(p[q], p[q + 1] - 0.02, p[q + 2]) - c))
			if tonos: mm.set_instance_custom_data(j, Color(fposmod(p[q] * 7.31 + p[q + 2] * 3.17, 1.0), clampf(sin(p[q] * 0.13) * cos(p[q + 2] * 0.11) * 1.4 - 0.35, 0.0, 0.8), 0, 0))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = mat.call(k.z)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = hasta
		n.position = c
		add_child(n)

## Una mata: briznas de un solo triángulo, abiertas hacia fuera. UV.x es la altura en la brizna
func _mata(sem: int) -> ArrayMesh:
	var rg := RandomNumberGenerator.new(); rg.seed = sem
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 34:
		var a := rg.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * sqrt(rg.randf()) * 0.62
		var g := Vector3(cos(a + rg.randf_range(-1, 1)), 0, sin(a + rg.randf_range(-1, 1)))
		var al := rg.randf_range(0.12, 0.34)
		var an := Vector3(-g.z, 0, g.x) * rg.randf_range(0.011, 0.020)
		for t: Array in [[o - an, 0.0], [o + an, 0.0], [o + g * al * rg.randf_range(0.25, 0.65) + Vector3.UP * al, 1.0]]:
			s.set_normal(g); s.set_uv(Vector2(t[1], 0)); s.add_vertex(t[0])
	return s.commit()

## Jirones de niebla al pie de los riscos: separan los planos, como en el mirador
func _nieblas(ruido: Texture2D) -> void:
	for d: Array in [[Vector3(-105, 9, -96), 90.0, 15.0], [Vector3(-40, 10, -104), 100.0, 17.0], [Vector3(30, 9, -92), 90.0, 15.0], [Vector3(88, 8, -40), 80.0, 14.0], [Vector3(-150, 9, -60), 80.0, 14.0], [Vector3(-60, 7, 62), 110.0, 14.0], [Vector3(40, 7, 62), 100.0, 14.0]]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(d[1], d[2])
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/mirador/niebla.gdshader")
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("semilla", (d[0] as Vector3).x * 0.037)
		m.set_shader_parameter("fuerza", 0.55)
		m.set_shader_parameter("exposicion", MuestraRuinas.EXPO)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = d[0]
		mi.rotation.y = atan2(-20.0 - (d[0] as Vector3).x, -20.0 - (d[0] as Vector3).z)
		add_child(mi)
