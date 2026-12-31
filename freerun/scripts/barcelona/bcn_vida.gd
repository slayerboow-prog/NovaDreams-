class_name BcnVida
extends Node3D
## Vida sin gente ni tráfico: bandadas de palomas que echan a volar cuando llega el atleta, gaviotas, hojas que caen y
## las campanas de la Catedral cada tanto.

const BANDADAS := 7
const CADA := 9
var atleta: Node3D
var dis: BcnDistrito
var _mm: MultiMesh
var _p: Array = []                     # {p, a, b, t, d, g, y0}
var _campana: AudioStreamPlayer3D
var _aleteo: AudioStreamPlayer3D
var _tc := 25.0
var _golpes := 0
var _hojas: CPUParticles3D
var _gav: Node3D
var _rng := RandomNumberGenerator.new()

func monta(a: Node3D, d: BcnDistrito, torre: Vector3) -> void:
	atleta = a
	dis = d
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.use_colors = true
	_mm.mesh = d.pieza("paloma")
	_mm.instance_count = BANDADAS * CADA
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 150, 800))
	add_child(mi)
	for i in BANDADAS * CADA:
		_mm.set_instance_color(i, Color.WHITE)
		_p.append({"p": Vector3(0, -80, 0), "t": 1.0, "g": _rng.randf() * TAU, "z": _rng.randf()})
	for i in BANDADAS:
		_posa(i, atleta.global_position, true)
	_campana = _voz(_tono(4.5, func(t: float) -> float:
		var s := 0.0
		for q: Array in [[0.5, 0.45, 0.6], [1.0, 1.0, 0.9], [1.19, 0.6, 1.3], [1.5, 0.45, 1.7], [2.0, 0.7, 2.2], [2.74, 0.3, 3.4], [4.07, 0.16, 5.0]]:
			s += sin(TAU * 196.0 * q[0] * t) * q[1] * exp(-t * q[2])
		return s * 0.22 * minf(t * 400.0, 1.0)), 60.0, -4.0)
	_campana.global_position = torre
	_real(_campana, "campana0")
	_aleteo = _voz(_tono(0.8, func(t: float) -> float: return _rng.randf_range(-1, 1) * maxf(sin(TAU * 13.0 * t), 0.0) ** 3 * exp(-t * 3.0) * 0.5), 9.0, -8.0)
	_real(_aleteo, "aleteo0")
	_hojas = CPUParticles3D.new()
	_hojas.amount = 26
	_hojas.lifetime = 7.0
	_hojas.preprocess = 6.0
	_hojas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_hojas.emission_box_extents = Vector3(16, 1.0, 16)
	_hojas.direction = Vector3(1, -0.3, 0.4)
	_hojas.spread = 25.0
	_hojas.gravity = Vector3(0.25, -0.55, 0.1)
	_hojas.initial_velocity_min = 0.3
	_hojas.initial_velocity_max = 0.9
	_hojas.angular_velocity_min = -160.0
	_hojas.angular_velocity_max = 160.0
	var q := PrismMesh.new()
	q.size = Vector3(0.11, 0.13, 0.004)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.45, 0.16)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	_hojas.mesh = q
	add_child(_hojas)
	_gaviotas(torre)

func _gaviotas(c: Vector3) -> void:
	_gav = Node3D.new()
	add_child(_gav)
	_gav.global_position = c + Vector3(0, 14, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = _mm.mesh
	mm.instance_count = 7
	for i in 7:
		mm.set_instance_color(i, Color(2.2, 2.2, 2.2))
		var a := TAU * i / 7.0 + _rng.randf() * 0.5
		var r := _rng.randf_range(24.0, 46.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.35) * Basis.from_scale(Vector3.ONE * 3.0), Vector3(cos(a) * r, _rng.randf_range(-8, 8), sin(a) * r)))
		mm.set_instance_custom_data(i, Color(0.45, _rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gav.add_child(mi)

func _voz(s: AudioStreamWAV, cerca: float, db: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.unit_size = cerca
	a.volume_db = db
	a.max_distance = 600.0
	add_child(a)
	return a

func _tono(seg: float, f: Callable) -> AudioStreamWAV:
	var hz := 16000
	var b := PackedByteArray()
	b.resize(int(seg * hz) * 2)
	for i in int(seg * hz):
		b.encode_s16(i * 2, int(clampf(f.call(float(i) / hz), -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = hz
	w.data = b
	return w

## Busca calle o plaza cerca y reparte allí la bandada
func _posa(b: int, c: Vector3, ya := false) -> void:
	var sp := get_world_3d().direct_space_state
	for k in 12:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(12.0, 34.0)
		var q := c + Vector3(cos(a) * r, 0, sin(a) * r)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 30.0, q + Vector3.DOWN * 40.0, 1))
		if h.is_empty() or (h.normal as Vector3).y < 0.9:
			continue
		for i in range(b * CADA, (b + 1) * CADA):
			var d: Dictionary = _p[i]
			var o := Vector3(_rng.randfn(0, 1.0), 0, _rng.randfn(0, 1.0))
			var hh := sp.intersect_ray(PhysicsRayQueryParameters3D.create(h.position + o + Vector3.UP * 1.5, h.position + o + Vector3.DOWN * 1.5, 1))
			d.a = d.p
			d.b = hh.position if not hh.is_empty() else h.position
			d.t = 1.0 if ya else -_rng.randf() * 0.10
			d.d = maxf((d.b as Vector3).distance_to(d.a) / 9.0, 1.6)
			if ya:
				d.p = d.b
		return

func _process(dt: float) -> void:
	if not is_instance_valid(atleta):
		return
	var c := atleta.global_position
	_hojas.global_position = c + Vector3(0, 6.5, 0)
	_hojas.speed_scale = 0.7 + BcnSonido.racha * 1.1          # con la racha que se oye, las hojas corren
	_hojas.gravity = Vector3(0.25 + BcnSonido.racha * 2.2, -0.55, 0.1 + BcnSonido.racha * 0.9)
	_gav.rotate_y(-dt * 0.16)
	for b in BANDADAS:
		var e: Dictionary = _p[b * CADA]
		if e.t >= 1.0:
			var d := (e.p as Vector3).distance_to(c)
			if d < 4.5:
				_aleteo.global_position = e.p
				_aleteo.pitch_scale = _rng.randf_range(0.9, 1.15)
				_aleteo.play()
				_posa(b, c)
			elif d > 60.0:
				_posa(b, c, true)
	for i in _p.size():
		var d: Dictionary = _p[i]
		var vuela := 0.0
		if d.t < 1.0:
			d.t += dt / float(d.d)
			var t := clampf(d.t, 0.0, 1.0)
			var s := t * t * (3.0 - 2.0 * t)
			d.p = (d.a as Vector3).lerp(d.b, s) + Vector3.UP * sin(PI * t) * 7.5
			var v: Vector3 = d.b - d.a
			d.g = atan2(v.x, v.z)
			vuela = 1.0 if d.t > 0.0 and t < 0.98 else 0.0
		elif fmod(Time.get_ticks_msec() * 0.001 + d.z * 9.0, 3.1) < dt:
			d.g += _rng.randf_range(-1.2, 1.2)
			d.p += Vector3(sin(d.g), 0, cos(d.g)) * 0.10
		var pica := maxf(sin(Time.get_ticks_msec() * 0.004 + d.z * 30.0) - 0.6, 0.0) * 1.6 if vuela == 0.0 else 0.0
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, d.g) * Basis(Vector3.RIGHT, pica), d.p))
		_mm.set_instance_custom_data(i, Color(vuela, d.z, 0, 0))
	_tc -= dt
	if _tc <= 0.0:
		_campana.play()
		_golpes += 1
		_tc = 2.4 if _golpes % 4 != 0 else 75.0

## La grabación de verdad, si está (la campana es la de Santa Maria del Pi); si no, se queda la sintética
func _real(a: AudioStreamPlayer3D, n: String) -> void:
	var f := BcnSonido.DIR + n + ".ogg"
	if ResourceLoader.exists(f): a.stream = load(f)
