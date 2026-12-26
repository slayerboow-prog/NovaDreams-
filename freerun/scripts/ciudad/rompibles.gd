class_name Rompibles
extends Node3D
## Cristales, cajas de cartón y botellas: no paran al atleta, saltan en pedazos al pasar y vuelven al cabo de un rato.

const VUELVE := 45.0
const COLOR := {"cristal": Color(0.55, 0.85, 0.95, 0.30), "carton": Color(0.42, 0.29, 0.17), "botella": Color(0.10, 0.34, 0.20, 0.75)}
const TROZOS := {"cristal": 46, "carton": 12, "botella": 14}

signal roto(clase: String, pos: Vector3)
var player: PlayerController
var _lista: Array = []                 # {p, t, c, m, x, r}
var _malla := {}

func monta(pl: PlayerController, l: Array) -> void:
	player = pl
	for e: Array in l:
		var c: String = e[2]
		if not _malla.has(c):
			_malla[c] = _hace(c)
		var mi := MeshInstance3D.new()
		mi.mesh = _malla[c]
		mi.transform = Transform3D(Basis(Vector3.UP, e[3]) * Basis.from_scale(e[1]), e[0] + Vector3.UP * e[1].y * 0.5)
		mi.visibility_range_end = {"cristal": 48.0, "carton": 40.0, "botella": 18.0}[c]
		if c != "carton":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_lista.append({"p": mi.position, "t": e[1], "c": c, "m": mi, "x": mi.transform, "r": 0.0})

func _mat(c: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = COLOR[c]
	m.roughness = 0.9 if c == "carton" else 0.05
	m.metallic_specular = 0.3 if c == "carton" else 0.9
	if c != "carton":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _hace(c: String) -> Mesh:
	var me := ArrayMesh.new()
	if c == "botella":
		var pe := [[0.0, -0.5], [0.42, -0.5], [0.46, -0.44], [0.46, 0.08], [0.36, 0.20], [0.17, 0.30], [0.15, 0.46], [0.19, 0.47], [0.19, 0.5], [0.0, 0.5]]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in pe.size() - 1:
			for k in 10:
				var a := TAU * k / 10; var b := TAU * (k + 1) / 10
				var q := [Vector3(cos(a) * pe[i][0], pe[i][1], sin(a) * pe[i][0]), Vector3(cos(b) * pe[i][0], pe[i][1], sin(b) * pe[i][0]),
					Vector3(cos(b) * pe[i + 1][0], pe[i + 1][1], sin(b) * pe[i + 1][0]), Vector3(cos(a) * pe[i + 1][0], pe[i + 1][1], sin(a) * pe[i + 1][0])]
				for j in [0, 2, 1, 0, 3, 2]:
					st.add_vertex(q[j])
		st.generate_normals()
		me = st.commit()
		me.surface_set_material(0, _mat(c))
		return me
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pz := [[Vector3.ZERO, Vector3.ONE, Color.WHITE]]
	if c == "carton":                       # solapas y precinto
		pz += [[Vector3(0, 0.505, 0), Vector3(1.01, 0.012, 0.14), Color(1.5, 1.7, 1.9)], [Vector3.ZERO, Vector3(1.012, 0.2, 0.15), Color(1.5, 1.7, 1.9)], [Vector3(0, 0.503, 0), Vector3(0.012, 0.012, 1.0), Color(0.4, 0.35, 0.3)]]
	for d: Array in pz:
		var k := BoxMesh.new()
		k.size = d[1]
		var a := k.get_mesh_arrays()
		for i: int in a[Mesh.ARRAY_INDEX]:
			st.set_color(d[2])
			st.set_normal(a[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + d[0])
	me = st.commit()
	var m := _mat(c)
	m.vertex_color_use_as_albedo = true
	me.surface_set_material(0, m)
	return me

func _physics_process(dt: float) -> void:
	if player == null:
		return
	var pc := player.global_position + Vector3.UP * 0.9
	var v := player.velocity
	for e in _lista:
		if e.r > 0.0:
			e.r -= dt
			if e.r <= 0.0:
				if pc.distance_to(e.p) < 6.0:
					e.r = 4.0                       # no aparece delante de sus narices
				else:
					(e.m as MeshInstance3D).visible = true
			continue
		var d: Vector3 = pc - e.p
		if absf(d.x) > 1.6 or absf(d.z) > 1.6 or absf(d.y) > 2.4:
			continue
		var l: Vector3 = (e.x as Transform3D).basis.orthonormalized().inverse() * d
		if absf(l.x) < e.t.x * 0.5 + 0.34 and absf(l.z) < e.t.z * 0.5 + 0.34 and absf(l.y) < e.t.y * 0.5 + 0.88:
			_rompe(e, v)

func _rompe(e: Dictionary, v: Vector3) -> void:
	e.r = VUELVE
	(e.m as MeshInstance3D).visible = false
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 0.96
	ps.amount = TROZOS[e.c]
	ps.lifetime = 1.6
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = e.t * 0.5
	ps.direction = (v + Vector3.UP * 0.8).normalized() if v.length() > 0.5 else Vector3.UP
	ps.spread = 42.0
	ps.initial_velocity_min = v.length() * 0.35 + 0.6
	ps.initial_velocity_max = v.length() * 0.95 + 1.8
	ps.gravity = Vector3(0, -12.0, 0)
	ps.angular_velocity_min = -500.0
	ps.angular_velocity_max = 500.0
	ps.particle_flag_rotate_y = false
	ps.scale_amount_min = 0.35
	ps.scale_amount_max = 1.3
	var m: Mesh
	if e.c == "carton":
		var b := BoxMesh.new()
		b.size = Vector3(0.24, 0.012, 0.17)
		m = b
	else:
		var p := PrismMesh.new()
		p.size = Vector3(0.13, 0.17, 0.008) if e.c == "cristal" else Vector3(0.045, 0.06, 0.008)
		m = p
	var mt := _mat(e.c)
	if e.c == "cristal":
		mt.albedo_color.a = 0.55
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mt) if m is ArrayMesh else m.set("material", mt)
	ps.mesh = m
	add_child(ps)
	ps.global_position = e.p
	ps.emitting = true
	ps.finished.connect(ps.queue_free)
	roto.emit(e.c, e.p)
