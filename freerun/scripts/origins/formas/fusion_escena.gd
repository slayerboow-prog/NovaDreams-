class_name FusionEscena
extends Node3D
## EL MOMENTO DE LA FUSIÓN, en la partida y con la cámara del juego (sin giros: lo pidió Sebastián): el mundo se apaga, el cuerpo se
## arquea y se despega del suelo mientras le estalla la luz en el pecho, y al soltarla sale la onda expansiva.
##   var e := FusionEscena.empieza(game, forma, FormaPoder.ANCESTRAL); e.estalla.connect(...); e.fin.connect(...)
signal estalla
signal fin
const ESTALLA := 1.15                      # s reales hasta que revienta
const ACABA := 2.05
const ONDA := 0.70                         # s que tarda la onda en llegar a ALCANCE
const ALCANCE := 13.0                      # m

var t := 0.0
var game: Node
var forma: FormaPoder
var cual := 1
var dominado := false
var centro := Vector3.ZERO
var sk: Skeleton3D
var _b := {}
var _hecho := false
var _pen: MeshInstance3D
var _pm: ShaderMaterial
var _luz: MeshInstance3D
var _lm: ShaderMaterial
var _omni: OmniLight3D
var _motas: CPUParticles3D
var _ond: MeshInstance3D
var _om: ShaderMaterial
var _esf: MeshInstance3D
var _em: ShaderMaterial
var _polvo: CPUParticles3D

static func empieza(g: Node, f: FormaPoder, c: int, dom := false) -> FusionEscena:
	var e := FusionEscena.new()
	e.game = g; e.forma = f; e.cual = c; e.dominado = dom
	e.name = "FusionEscena"
	g.add_child(e)
	return e

static func tonos(c: int) -> Array:
	var oro := Color(1.0, 0.60, 0.18); var vio := Color(0.56, 0.20, 1.0)
	return [oro, oro] if c == FormaPoder.ANCESTRAL else ([vio, vio] if c == FormaPoder.OSCURA else [oro, vio])

func _malla(m: Mesh, sombreador: String, prio: int) -> Array:
	var q := MeshInstance3D.new(); var s := ShaderMaterial.new()
	s.shader = load("res://shaders/formas/%s.gdshader" % sombreador); s.render_priority = prio
	q.mesh = m; q.material_override = s; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.extra_cull_margin = 60.0
	add_child(q)
	return [q, s]

func _ready() -> void:
	process_priority = 885                 # después del cuerpo; FormaPoder (900) ya ve la postura
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sk = game.rig.human.skeleton
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i)] = i
	centro = game.player.global_position
	var c := tonos(cual)
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var a := _malla(q, "penumbra", -60); _pen = a[0]; _pm = a[1]
	_pm.set_shader_parameter("tinte", Vector3(0.022, 0.012, 0.004) if cual == 1 else (Vector3(0.008, 0.003, 0.022) if cual == 2 else Vector3(0.016, 0.006, 0.016)))
	a = _malla(q, "estallido_pecho", 40); _luz = a[0]; _lm = a[1]
	var p := PlaneMesh.new(); p.size = Vector2(2, 2) * ALCANCE
	a = _malla(p, "onda_suelo", 20); _ond = a[0]; _om = a[1]; _ond.visible = false
	for m: ShaderMaterial in [_lm, _om]:
		m.set_shader_parameter("luz_a", c[0]); m.set_shader_parameter("luz_b", c[1]); m.set_shader_parameter("ruido", FormaPoder.ruido())
	var e := SphereMesh.new(); e.radius = 1.0; e.height = 2.0; e.radial_segments = 48; e.rings = 20
	a = _malla(e, "onda", 22); _esf = a[0]; _em = a[1]; _esf.visible = false
	_em.set_shader_parameter("tinte", (c[0] as Color).lerp(c[1], 0.35))
	_omni = OmniLight3D.new(); _omni.light_color = (c[0] as Color).lerp(c[1], 0.3); _omni.omni_range = 11.0; _omni.light_energy = 0.0; _omni.shadow_enabled = false
	add_child(_omni)
	_motas = CPUParticles3D.new(); _motas.amount = 70; _motas.lifetime = 1.3; _motas.preprocess = 0.4; _motas.randomness = 0.6
	_motas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; _motas.emission_sphere_radius = 1.7
	_motas.gravity = Vector3(0, 0.5, 0); _motas.direction = Vector3.UP; _motas.spread = 60.0; _motas.initial_velocity_min = 0.1; _motas.initial_velocity_max = 0.7
	_motas.scale_amount_min = 0.25; _motas.scale_amount_max = 1.0
	var qm := QuadMesh.new(); qm.size = Vector2(0.11, 0.11); _motas.mesh = qm
	var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.albedo_texture = DimObra.mota(); sm.albedo_color = (c[0] as Color).lerp(Color.WHITE, 0.55); sm.disable_fog = true; sm.render_priority = 30
	_motas.material_override = sm; _motas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motas)
	_polvo = _motas.duplicate() as CPUParticles3D
	_polvo.amount = 48; _polvo.one_shot = true; _polvo.emitting = false; _polvo.explosiveness = 1.0; _polvo.lifetime = 0.9; _polvo.preprocess = 0.0
	_polvo.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; _polvo.emission_ring_axis = Vector3.UP; _polvo.emission_ring_radius = 0.9; _polvo.emission_ring_inner_radius = 0.5; _polvo.emission_ring_height = 0.1
	_polvo.radial_accel_min = 20.0; _polvo.radial_accel_max = 46.0; _polvo.damping_min = 3.0; _polvo.damping_max = 6.0; _polvo.gravity = Vector3(0, 1.2, 0)
	_polvo.scale_amount_min = 4.0; _polvo.scale_amount_max = 11.0
	var pm := sm.duplicate() as StandardMaterial3D; pm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX; pm.albedo_color = Color(0.62, 0.56, 0.52, 0.20); pm.render_priority = 10
	_polvo.material_override = pm
	add_child(_polvo)
	_suena("whoosh", 1.0, 0.55)
	_toca("portal_abre", -5.0)

func _toca(n: String, db: float) -> void:
	var a := AudioStreamPlayer.new()
	a.stream = load("res://assets/audio/origins/%s.ogg" % n); a.volume_db = db
	game.add_child(a); a.play(); a.finished.connect(a.queue_free)

func _suena(n: String, v: float, tono: float) -> void:
	var fb := game.get_node_or_null("Feedback")
	if fb != null: fb.play(n, v, tono)

## Hasta dónde ha llegado la onda (m); -1 antes de salir
func radio() -> float:
	return -1.0 if t < ESTALLA else ALCANCE * 0.94 * _sale()
func _sale() -> float:
	var x := clampf((t - ESTALLA) / ONDA, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 2.2)

static func _s(a: float, b: float, x: float) -> float: return smoothstep(a, b, x)

func _process(dt: float) -> void:
	t += dt / maxf(Engine.time_scale, 0.02)
	_motas.speed_scale = 1.0 / maxf(Engine.time_scale, 0.05); _polvo.speed_scale = _motas.speed_scale
	var sube := _s(0.0, 0.55, t) * (1.0 - _s(ESTALLA + 0.10, ESTALLA + 0.55, t))
	var golpe := exp(-(t - ESTALLA) * 9.0) if t >= ESTALLA else 0.0
	_postura(sube, golpe)
	var g := sk.global_transform
	var pecho := (g * sk.get_bone_global_pose(int(_b["spine_03"]))).origin
	centro = Vector3(pecho.x, game.player.global_position.y, pecho.z)
	_motas.global_position = pecho
	_pen.global_position = pecho           # la capa es de pantalla entera, pero si está lejos el motor la descarta
	# la oscuridad: entra con el arqueo y se va barrida por la onda
	var osc := _s(0.0, 0.40, t) * (1.0 - _s(ESTALLA + 0.02, ESTALLA + 0.60, t))
	_pm.set_shader_parameter("fuerza", osc)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var tam := get_viewport().get_visible_rect().size
		var ca := cam.unproject_position((g * sk.get_bone_global_pose(int(_b["head"] if _b.has("head") else _b["Head"]))).origin + Vector3.UP * 0.15)
		var cb := cam.unproject_position(centro)
		_pm.set_shader_parameter("a", ca / tam); _pm.set_shader_parameter("b", cb / tam)
		_pm.set_shader_parameter("radio", absf(cb.y - ca.y) / tam.y * 0.42)
	# la luz del pecho
	var nace := _s(0.12, ESTALLA, t)
	var f := nace * nace * (1.0 - _s(ESTALLA + 0.04, ESTALLA + 0.45, t)) * (0.92 + 0.08 * sin(t * 47.0))
	_luz.global_position = pecho
	_lm.set_shader_parameter("fuerza", f); _lm.set_shader_parameter("reloj", t)
	_lm.set_shader_parameter("abre", _s(ESTALLA - 0.12, ESTALLA, t))
	_lm.set_shader_parameter("tam", 0.5 + 2.1 * nace + 2.6 * _s(ESTALLA - 0.06, ESTALLA + 0.16, t))
	_omni.global_position = pecho + Vector3.UP * 0.2
	_omni.light_energy = 3.2 * nace + 9.0 * golpe if t < ESTALLA + 0.8 else 0.0
	if t >= ESTALLA - 0.06 and not _hecho:
		_hecho = true
		if is_instance_valid(forma): forma.transforma(cual, dominado)
		_ond.visible = true; _esf.visible = true
		_ond.global_position = _piso() + Vector3.UP * 0.06; _polvo.global_position = _ond.global_position
		_polvo.emitting = true
		_motas.emitting = false
		_toca("choque", -2.0)
		_suena("land", 1.0, 0.6); _suena("slap", 1.0, 0.5)
		estalla.emit()
	if _hecho:
		var x := _sale()
		_om.set_shader_parameter("avance", x); _om.set_shader_parameter("fuerza", 1.0 - _s(ESTALLA + 0.25, ACABA - 0.05, t))
		_esf.global_position = pecho; _esf.scale = Vector3.ONE * maxf(0.3 + ALCANCE * 0.80 * x, 0.1)
		_em.set_shader_parameter("vida", 1.0 - x); _esf.visible = x < 0.98
		_esf.transparency = x
	if t >= ACABA:
		fin.emit()
		queue_free()

func _piso() -> Vector3:
	var p: Vector3 = game.player.global_position
	var r: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 6.0, 1, [game.player.get_rid()]))
	return r.position if not r.is_empty() else p

# ------------------------------------------------------------------ la postura: pecho al cielo, cabeza atrás, brazos y piernas sueltos
func _gira(h: String, eje: Vector3, ang: float) -> void:
	if not _b.has(h): return
	var i := int(_b[h]); var g := sk.get_bone_global_pose(i)
	g.basis = Basis(eje, ang) * g.basis
	sk.set_bone_global_pose(i, g)
func _apunta(h: String, hijo: String, meta: Vector3, m: float) -> void:
	var i := int(_b[h]); var g := sk.get_bone_global_pose(i)
	var d := sk.get_bone_global_pose(int(_b[hijo])).origin - g.origin
	if d.length() < 0.01: return
	g.basis = Basis(Quaternion().slerp(Quaternion(d.normalized(), meta.normalized()), m)) * g.basis
	sk.set_bone_global_pose(i, g)
func _postura(w: float, golpe: float) -> void:
	if w < 0.001: return
	var ip := int(_b["pelvis"]); var g := sk.get_bone_global_pose(ip)
	var iz := sk.get_bone_global_pose(int(_b["thigh_l"])).origin - sk.get_bone_global_pose(int(_b["thigh_r"])).origin; iz.y = 0.0
	var l := iz.normalized(); var ar := Vector3.UP; var de := l.cross(ar).normalized()
	g.origin += ar * (0.34 * w + 0.03 * sin(t * 5.0) * w)
	g.basis = Basis(l, -0.30 * w) * g.basis
	sk.set_bone_global_pose(ip, g)
	var mas := 1.0 + 0.35 * golpe
	for h: Array in [["spine_01", 0.13], ["spine_02", 0.17], ["spine_03", 0.20], ["neck_01", 0.20], ["head", 0.34], ["Head", 0.34]]: _gira(h[0], l, -float(h[1]) * w * mas)
	for s: Array in [["l", 1.0], ["r", -1.0]]:
		var q := float(s[1]); var n: String = s[0]
		_apunta("upperarm_" + n, "lowerarm_" + n, l * q * (0.80 + 0.3 * golpe) - de * 0.62 - ar * (0.30 - 0.5 * golpe), w * 0.92)
		_apunta("lowerarm_" + n, "hand_" + n, l * q * 0.55 - de * 0.25 - ar * (0.62 - 0.6 * golpe), w * 0.88)
	_apunta("thigh_l", "calf_l", de * 0.50 - ar * 0.86 + l * 0.12, w * 0.9); _apunta("calf_l", "foot_l", -ar * 0.80 - de * 0.60, w * 0.9)
	_apunta("thigh_r", "calf_r", de * 0.10 - ar * 0.98 - l * 0.14, w * 0.9); _apunta("calf_r", "foot_r", -ar * 0.50 - de * 0.86, w * 0.9)
	for n: String in ["l", "r"]:
		if _b.has("ball_" + n): _apunta("foot_" + n, "ball_" + n, -ar * 0.85 + de * 0.30, w * 0.8)
