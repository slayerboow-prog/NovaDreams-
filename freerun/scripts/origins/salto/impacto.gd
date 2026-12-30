class_name Impacto
extends Node3D
## Caída de superhéroe: el suelo cede. Grietas que se abren en estrella, una onda de choque, cascotes que saltan y polvo.
## Se pone donde ha caído el atleta y se borra solo.

var _t := 0.0
var _onda: MeshInstance3D
var _grietas: MeshInstance3D

## `mat`: de qué es el suelo (los cascotes son de lo mismo). `polvo`: color del polvo. `brilla`: las grietas se encienden (hielo, cristal)
func monta(mat: String, polvo: Color, brilla := false, semilla := 7) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semilla
	# grietas: rayos quebrados que salen del punto de caída, con ramas
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var tinta := Color(0.55, 0.9, 1.0, 1.0) if brilla else Color(0.015, 0.012, 0.01, 0.92)
	for i in 13:
		var a := TAU * i / 13.0 + r.randf_range(-0.2, 0.2)
		_raja(v, c, Vector3.ZERO, a, r.randf_range(2.4, 5.2), 0.075, tinta, r, 2)
	for k in 3:                                                    # anillos rotos alrededor
		var rad := 0.9 + k * 1.1
		var a0 := r.randf() * TAU
		for j in 9:
			if r.randf() < 0.3: continue
			var a1 := a0 + TAU * j / 9.0
			var a2 := a1 + TAU / 9.0 * r.randf_range(0.6, 1.0)
			_tira(v, c, Vector3(cos(a1), 0, sin(a1)) * rad * r.randf_range(0.92, 1.08), Vector3(cos(a2), 0, sin(a2)) * rad * r.randf_range(0.92, 1.08), 0.035, 0.02, tinta)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if brilla:
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_grietas = MeshInstance3D.new()
	_grietas.mesh = m
	_grietas.material_override = mt
	_grietas.position.y = 0.02
	_grietas.scale = Vector3(0.05, 1.0, 0.05)
	_grietas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_grietas)
	# onda de choque
	_onda = MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(1, 1)
	_onda.mesh = pl
	var so := ShaderMaterial.new()
	so.shader = load("res://shaders/salto/onda.gdshader")
	so.set_shader_parameter("color", Color(0.6, 0.9, 1.0) if brilla else Color(1.0, 0.85, 0.6))
	_onda.material_override = so
	_onda.position.y = 0.06
	_onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_onda)
	# cascotes
	var cas := CPUParticles3D.new()
	cas.amount = 30 if Settings.is_mobile() else 54
	cas.lifetime = 1.7
	cas.one_shot = true
	cas.explosiveness = 1.0
	cas.local_coords = false
	cas.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	cas.emission_ring_axis = Vector3.UP
	cas.emission_ring_radius = 1.3
	cas.emission_ring_inner_radius = 0.3
	cas.emission_ring_height = 0.05
	cas.direction = Vector3.UP
	cas.spread = 55.0
	cas.gravity = Vector3(0, -17.0, 0)
	cas.initial_velocity_min = 3.5
	cas.initial_velocity_max = 9.5
	cas.angular_velocity_min = -360.0
	cas.angular_velocity_max = 360.0
	cas.scale_amount_min = 0.35
	cas.scale_amount_max = 1.25
	var caja := BoxMesh.new()
	caja.size = Vector3(0.2, 0.13, 0.17)
	caja.material = DimObra.mat(mat)
	cas.mesh = caja
	cas.position.y = 0.15
	add_child(cas)
	cas.emitting = true
	# polvo: un anillo que se abre a ras de suelo
	var g := Gradient.new()
	g.set_color(0, Color(polvo.r, polvo.g, polvo.b, 0.55)); g.set_color(1, Color(polvo.r, polvo.g, polvo.b, 0.0))
	var po := CPUParticles3D.new()
	po.amount = 26 if Settings.is_mobile() else 44
	po.lifetime = 1.5
	po.one_shot = true
	po.explosiveness = 0.95
	po.local_coords = false
	po.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	po.emission_ring_axis = Vector3.UP
	po.emission_ring_radius = 0.9
	po.emission_ring_inner_radius = 0.2
	po.emission_ring_height = 0.05
	po.direction = Vector3.UP
	po.spread = 86.0
	po.flatness = 0.85
	po.gravity = Vector3(0, 0.5, 0)
	po.initial_velocity_min = 3.0
	po.initial_velocity_max = 8.0
	po.damping_min = 4.0
	po.damping_max = 6.0
	po.scale_amount_min = 0.7
	po.scale_amount_max = 1.6
	po.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var mp := StandardMaterial3D.new()
	mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mp.vertex_color_use_as_albedo = true
	mp.albedo_texture = DimObra.mota()
	mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = mp
	po.mesh = q
	po.position.y = 0.3
	po.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(po)
	po.emitting = true

## Una raja quebrada desde `p` en la dirección `a`, que se afina; de ella salen ramas
func _raja(v: PackedVector3Array, c: PackedColorArray, p: Vector3, a: float, largo: float, ancho: float, tinta: Color, r: RandomNumberGenerator, ramas: int) -> void:
	var n := maxi(int(largo / 0.55), 2)
	for i in n:
		var a2 := a + r.randf_range(-0.42, 0.42)
		var q := p + Vector3(cos(a2), 0, sin(a2)) * (largo / n)
		var w0 := ancho * (1.0 - float(i) / n)
		var w1 := ancho * (1.0 - float(i + 1) / n)
		_tira(v, c, p, q, w0, maxf(w1, 0.006), tinta)
		if ramas > 0 and i > 0 and r.randf() < 0.32:
			_raja(v, c, q, a2 + r.randf_range(0.5, 1.1) * (1.0 if r.randf() < 0.5 else -1.0), largo * r.randf_range(0.25, 0.45), w1 * 0.8, tinta, r, ramas - 1)
		p = q

func _tira(v: PackedVector3Array, c: PackedColorArray, p: Vector3, q: Vector3, w0: float, w1: float, tinta: Color) -> void:
	var l := (q - p).cross(Vector3.UP).normalized()
	v.append_array(PackedVector3Array([p - l * w0, p + l * w0, q + l * w1, p - l * w0, q + l * w1, q - l * w1]))
	for i in 6: c.append(tinta)

func _process(dt: float) -> void:
	_t += dt
	var abre := 1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)          # las grietas corren hacia fuera
	_grietas.scale = Vector3(abre, 1.0, abre)
	var k := clampf(_t / 0.7, 0.0, 1.0)
	_onda.scale = Vector3.ONE * lerpf(1.0, 15.0, 1.0 - pow(1.0 - k, 2.0))
	(_onda.material_override as ShaderMaterial).set_shader_parameter("vida", k)
	_onda.visible = k < 1.0
	if _t > 14.0:
		(_grietas.material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - (_t - 14.0) / 3.0, 0.0, 1.0)
	if _t > 17.0:
		queue_free()
