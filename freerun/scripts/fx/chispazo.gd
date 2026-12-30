extends Node3D
## CHISPAZO: un destello pequeño, chispas finas y burbujas de luz donde se apoya una mano o un pie. No toca el suelo: nada se rompe.
## Dos a la vez como mucho (la mano en el muro y el pie al caer).

const BURBUJAS := 46
const CHISPAS := 34
const DURA := 0.9

var _p := []                              # {n, bur, chi, des, luz, t}
var _cual := 0
var _calienta := 12                       # se dibuja un momento al cargar para que la primera vez no haya tirón

func _ready() -> void:
	top_level = true
	for i in 2:
		var n := Node3D.new()
		add_child(n)
		var b := _muchos(n, "burbujas", BURBUJAS)
		var c := _muchos(n, "chispa", CHISPAS)
		var d := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 1.5
		d.mesh = q
		d.material_override = _mat("destello")
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(d)
		var l := OmniLight3D.new()
		l.omni_range = 2.6
		l.shadow_enabled = false
		l.light_energy = 0.0
		n.add_child(l)
		_p.append({"n": n, "bur": b, "chi": c, "des": d, "luz": l, "t": 9.0})

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m

func _muchos(en: Node3D, sh: String, cuantas: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = cuantas
	var x := MultiMeshInstance3D.new()
	x.multimesh = mm
	x.material_override = _mat(sh)
	x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	x.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	en.add_child(x)
	return x

## `sale`: hacia dónde va el atleta (las chispas saltan al contrario)
func salta(sitio: Vector3, sale: Vector3, color: Color, fuerza: float) -> void:
	if fuerza < 0.05: return
	var e: Dictionary = _p[_cual]
	_cual = (_cual + 1) % _p.size()
	e.t = 0.0
	_calienta = 0
	var atras := -Vector3(sale.x, 0.0, sale.z).normalized()
	if atras.length() < 0.5: atras = Vector3.BACK
	(e.n as Node3D).global_transform = Transform3D(Basis(Vector3.UP.cross(atras).normalized(), Vector3.UP, atras), sitio + Vector3.UP * 0.02)
	for i in BURBUJAS:
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(0.5, 2.6), randf_range(0.6, 4.2), sin(a) * randf_range(0.5, 2.0) + randf_range(0.0, 3.4)) * lerpf(0.7, 1.0, fuerza)
		_pon(e.bur, i, v, randf_range(0.28, 0.78), Color(randf_range(0.0, 0.07), randf(), randf()))
	for i in CHISPAS:
		var az := randfn(0.0, 0.7)
		var el := absf(randfn(0.4, 0.3))
		var v := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * randf_range(1.8, 6.0) * lerpf(0.7, 1.0, fuerza)
		_pon(e.chi, i, v, randf_range(0.18, 0.48), Color(randf_range(0.0, 0.05), randf() * 0.35, 0.0))
	(e.bur.material_override as ShaderMaterial).set_shader_parameter("tinte", color)
	(e.des.material_override as ShaderMaterial).set_shader_parameter("semilla", randf() * 9.0)
	(e.luz as OmniLight3D).light_color = color.lerp(Color.WHITE, 0.4)
	_dibuja(e)

func _pon(m: MultiMeshInstance3D, i: int, v: Vector3, vida: float, c: Color) -> void:
	m.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	m.multimesh.set_instance_custom_data(i, Color(v.x, v.y, v.z, vida))
	m.multimesh.set_instance_color(i, c)

func _process(dt: float) -> void:
	if _calienta > 0:
		_calienta -= 1
		for e in _p: e.n.visible = _calienta > 0
		return
	for e in _p:
		if e.t < DURA:
			e.t += dt
			_dibuja(e)

func _dibuja(e: Dictionary) -> void:
	var s: float = e.t
	e.n.visible = s < DURA
	(e.bur.material_override as ShaderMaterial).set_shader_parameter("t", s)
	(e.chi.material_override as ShaderMaterial).set_shader_parameter("t", s)
	(e.des.material_override as ShaderMaterial).set_shader_parameter("u", clampf(s / 0.16, 0.0, 1.0))
	e.des.visible = s < 0.16
	e.luz.light_energy = 1.6 * exp(-s * 11.0)
