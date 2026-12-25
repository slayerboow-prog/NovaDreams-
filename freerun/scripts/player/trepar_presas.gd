class_name TreparPresas
extends MultiMeshInstance3D
## Presas de piedra que asoman en la pared alrededor del atleta mientras escala: las manos y los pies se apoyan justo en ellas.

const RADIO := 1.7
const TOPE := 160
var t: Trepar
var _hay := {}                         # clave -> {tr, k, vivo}

func _init(trepar: Trepar) -> void:
	t = trepar
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = _piedra()
	multimesh.instance_count = TOPE
	multimesh.visible_instance_count = 0
	visible = false

## Sillar que sobresale: canto de arriba plano para los dedos, aristas gastadas y la base metida en la pared.
static func _piedra() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var filas := []
	var xs := [-0.125, -0.112, -0.05, 0.02, 0.108, 0.122]
	for i in 6:
		var x: float = xs[i]
		var orilla := i == 0 or i == 5
		var s := (0.030 if orilla else 0.060) + r.randf_range(-0.005, 0.005)
		var alto := (0.085 if orilla else 0.112) + r.randf_range(-0.007, 0.007)
		var y0 := -0.012 if orilla else 0.0
		filas.append([Vector3(x, y0, -0.06), Vector3(x, y0, s - 0.012), Vector3(x, y0 - 0.013, s), Vector3(x, -alto + 0.014, s - 0.004), Vector3(x, -alto, s - 0.018), Vector3(x, -alto, -0.06)])
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		for v: Vector3 in [a, b, c]:
			st.set_smooth_group(-1)
			st.add_vertex(v)
	for i in 5:
		for j in 5:
			tri.call(filas[i][j], filas[i + 1][j], filas[i + 1][j + 1])
			tri.call(filas[i][j], filas[i + 1][j + 1], filas[i][j + 1])
	for j in range(1, 5):                             # costados
		tri.call(filas[0][0], filas[0][j], filas[0][j + 1])
		tri.call(filas[5][0], filas[5][j + 1], filas[5][j])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.74, 0.69, 0.60)
	m.roughness = 0.95
	var tex := "res://assets/ruinas/tex/trim_c.jpg"
	if ResourceLoader.exists(tex):                    # la piedra de las ruinas viaja en su propio paquete
		m.albedo_texture = load(tex)
		m.albedo_color = Color(1.0, 0.97, 0.92)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
	st.set_material(m)
	return st.commit()

## Busca las presas que hay cerca del cuerpo en la pared en la que está.
func refresca() -> void:
	for q in _hay.values():
		q.vivo = false
	var n := t.n
	var tg := n.cross(Vector3.UP).normalized()
	var c := t.z._cad() - n * Trepar.FUERA + Vector3.UP * 0.2
	var i0 := roundi(c.dot(tg) / Trepar.CEL.x)
	var j0 := roundi(c.y / Trepar.CEL.y)
	for i in range(i0 - 5, i0 + 6):
		for j in range(j0 - 6, j0 + 7):
			var s := Trepar.sitio(i, j, tg, c)
			if s.distance_to(c) > RADIO:
				continue
			# No se ven todas: las que usa ahora y, sueltas, algunas por delante
			var usa := false
			for v: Vector3 in t.pos.values():
				usa = usa or (Vector2((v - s).dot(tg), v.y - s.y).length() < 0.03)
			if not usa and hash([j, i, 7]) % 100 > 26:
				continue
			var k := [i, j, roundi(tg.x * 9.0), roundi(tg.z * 9.0), roundi(c.dot(n) * 2.0)]
			if _hay.has(k):
				_hay[k].vivo = true
				continue
			var h := t.toca(s, n)
			if h.is_empty() or _hay.size() >= TOPE:
				continue
			var r := hash(k)
			var nh: Vector3 = ObstacleSensor.flat(h.normal).normalized()
			var b := Basis(nh.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, nh).rotated(nh, (float(r % 50) / 50.0 - 0.5) * 0.10)
			var luz := 0.86 + float((r / 50) % 30) / 100.0
			_hay[k] = {"tr": Transform3D(b * Basis.from_scale(Vector3(0.8 + float(r % 37) / 60.0, 0.85 + float(r % 23) / 60.0, 0.95)), h.position), "k": 0.0, "vivo": true, "c": Color(luz, luz, luz * 0.98)}

func _process(dt: float) -> void:
	var on := t.activa()
	if not on:
		for q in _hay.values():
			q.vivo = false
	if _hay.is_empty():
		visible = false
		return
	visible = true
	var i := 0
	for k in _hay.keys():
		var q: Dictionary = _hay[k]
		q.k = move_toward(float(q.k), 1.0 if q.vivo else 0.0, dt * (5.0 if q.vivo else 2.0))
		if q.k <= 0.0 and not q.vivo:
			_hay.erase(k)
			continue
		if i < TOPE:
			var tr: Transform3D = q.tr
			multimesh.set_instance_transform(i, Transform3D(tr.basis, tr.origin - tr.basis.z.normalized() * 0.07 * (1.0 - smoothstep(0.0, 1.0, q.k))))
			multimesh.set_instance_color(i, q.c)
			i += 1
	multimesh.visible_instance_count = i
