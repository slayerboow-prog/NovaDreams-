class_name FormaPoder
extends Node3D
## LAS DOS FORMAS de ORIGINS (idea de Sebastián): al usar una habilidad escondida el cuerpo se transforma.
##   ANCESTRAL: blanco y oro, muchísimas partículas de luz saliendo del cuerpo y ojos que dejan un rastro dorado.
##   OSCURA: negro, morado y violeta, jirones de nebulosa negra saliendo del cuerpo y ojos que dejan un rastro negro.
## Va por encima del atleta (capa de material): no cambia su modelo, su ropa ni su física.
##   var f := FormaPoder.pon(game); f.transforma(FormaPoder.ANCESTRAL); … f.apaga()
enum { NINGUNA, ANCESTRAL, OSCURA }
const TRAMOS := [["pelvis", "spine_02"], ["spine_02", "neck_01"], ["neck_01", "Head"], ["upperarm_l", "lowerarm_l"], ["lowerarm_l", "hand_l"],
	["upperarm_r", "lowerarm_r"], ["lowerarm_r", "hand_r"], ["thigh_l", "calf_l"], ["calf_l", "foot_l"], ["thigh_r", "calf_r"], ["calf_r", "foot_r"]]
const RASTRO := 0.62                       # s que dura el rastro de los ojos
const ORO := Color(1.0, 0.74, 0.28)
const VIOLETA := Color(0.62, 0.16, 1.0)

static var _ruido_t: ImageTexture
var rig: BodyRig
var sk: Skeleton3D
var forma := NINGUNA
var k := 0.0                               # 0..1 cuánto cuerpo está transformado
var meta := 0.0
var dura := 0.55                           # lo que tarda en cubrirlo
var _mats: Array[ShaderMaterial] = []
var _mallas: Array[MeshInstance3D] = []
var _motas: CPUParticles3D
var _chispas: CPUParticles3D
var _jirones: CPUParticles3D
var _luz: OmniLight3D
var _onda: MeshInstance3D
var _aura: MeshInstance3D
var _onda_t := 9.0
var _ojos: Array = []                      # por ojo: {off, pts: [[pos, edad]], malla}
var _rast_m: ShaderMaterial
var _brillos: Array[MeshInstance3D] = []
var _t := 0.0
var _estela_antes := true
var _rng := RandomNumberGenerator.new()

static func pon(game: Node) -> FormaPoder:
	var f := FormaPoder.new()
	f.name = "FormaPoder"
	f.rig = game.rig
	game.add_child(f)
	return f

static func ruido() -> ImageTexture:
	if _ruido_t == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.016
		fn.fractal_octaves = 4
		var im := fn.get_seamless_image(256, 256)
		im.generate_mipmaps()
		_ruido_t = ImageTexture.create_from_image(im)
	return _ruido_t

func _ready() -> void:
	top_level = true
	process_priority = 900                                 # después de que el cuerpo se haya movido
	sk = rig.human.skeleton
	var sh: Shader = load("res://shaders/formas/cuerpo.gdshader")
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) == "cejas" or mi.mesh == null or String(mi.name).begins_with("@"):
			continue
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("ruido", ruido())
		m.set_shader_parameter("escala_uv", 2.2 if String(mi.name) in ["piel", "pelo"] else 3.0)
		if String(mi.name) == "pelo":
			var om := mi.get_active_material(0) as ShaderMaterial
			if om != null and om.get_shader_parameter("hebras") != null:
				m.set_shader_parameter("hebras", om.get_shader_parameter("hebras"))
				m.set_shader_parameter("con_hebras", 1.0)
		m.set_shader_parameter("delante", {"camiseta": 0.17, "pantalon": 0.05, "pelo": 0.035, "ojos": 0.01}.get(String(mi.name), 0.004))
		m.set_shader_parameter("cubre", 0.74 if String(mi.name) == "piel" else 0.92)
		m.set_shader_parameter("es_ojo", 1.0 if String(mi.name) == "ojos" else 0.0)
		_mats.append(m)
		_mallas.append(mi)
	_motas = _nube(820, 1.35, "mota", 0.062)
	_chispas = _nube(200, 0.6, "mota", 0.034)
	_jirones = _nube(230, 1.05, "jiron", 0.52)
	_luz = OmniLight3D.new()
	_luz.omni_range = 5.5
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	add_child(_luz)
	_onda = MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radial_segments = 40; es.rings = 20
	_onda.mesh = es
	var om2 := ShaderMaterial.new()
	om2.shader = load("res://shaders/formas/onda.gdshader")
	_onda.material_override = om2
	_onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_onda.visible = false
	add_child(_onda)
	_aura = MeshInstance3D.new()
	_aura.mesh = QuadMesh.new()
	_aura.scale = Vector3.ONE * 3.0
	var am := ShaderMaterial.new()
	am.shader = load("res://shaders/formas/mota.gdshader")
	am.set_shader_parameter("con_nucleo", 0.0)
	_aura.material_override = am
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura.visible = false
	add_child(_aura)
	_rast_m = ShaderMaterial.new()
	_rast_m.shader = load("res://shaders/formas/rastro.gdshader")
	var oj := sk.find_child("ojos", true, false) as MeshInstance3D
	var hb := sk.find_bone("Head")
	var c := oj.mesh.get_aabb().get_center() if oj != null else Vector3(0, 1.62, 0.09)
	var ancho := oj.mesh.get_aabb().size.x * 0.5 - 0.016 if oj != null else 0.032
	for lado: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		mi.material_override = _rast_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 50.0
		add_child(mi)
		_ojos.append({"off": sk.get_bone_global_rest(hb).affine_inverse() * (c + Vector3(ancho * lado, 0.0, 0.016)), "pts": [], "malla": mi})
		var br := MeshInstance3D.new()
		var q := QuadMesh.new()
		br.mesh = q
		br.scale = Vector3.ONE * 0.10
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/formas/mota.gdshader")
		br.material_override = bm
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		br.visible = false
		add_child(br)
		_brillos.append(br)
	for n: String in ["hand_l", "hand_r", "foot_l", "foot_r"]:
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		mi.material_override = _rast_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 50.0
		add_child(mi)
		_ojos.append({"hueso": n, "pts": [], "malla": mi})

func _nube(cuantas: int, vida: float, sombreado: String, tam: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = cuantas
	c.lifetime = vida
	c.lifetime_randomness = 0.45
	c.emitting = false
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	c.direction = Vector3.UP
	c.spread = 70.0
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	c.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/formas/%s.gdshader" % sombreado)
	if sombreado == "jiron":
		m.set_shader_parameter("ruido", ruido())
	c.material_override = m
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.scale_amount_min = tam * 0.45
	c.scale_amount_max = tam * 1.25
	var cu := Curve.new()
	var g := Gradient.new()
	if sombreado == "jiron":
		c.gravity = Vector3(0, 0.5, 0)
		c.initial_velocity_min = 0.15; c.initial_velocity_max = 0.7
		cu.add_point(Vector2(0, 0.35)); cu.add_point(Vector2(1, 1.25))
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	else:
		c.gravity = Vector3(0, 1.1, 0)
		c.initial_velocity_min = 0.2; c.initial_velocity_max = 1.1
		cu.add_point(Vector2(0, 0.2)); cu.add_point(Vector2(0.15, 1.0)); cu.add_point(Vector2(1, 0.0))
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	c.scale_amount_curve = cu
	c.color_ramp = g
	add_child(c)
	return c

func transforma(cual: int) -> void:
	if rig.player != null and forma == NINGUNA:
		_estela_antes = rig.player.poderes.estela
		rig.player.poderes.estela = false              # las estelas del combo son de otro color: mientras dura, las pone la forma
	forma = cual
	meta = 1.0
	k = 0.0
	var osc := 1.0 if cual == OSCURA else 0.0
	var col := VIOLETA if cual == OSCURA else ORO
	for i in _mallas.size():
		_mats[i].set_shader_parameter("oscura", osc)
		_mallas[i].material_overlay = _mats[i]
	_rast_m.set_shader_parameter("oscura", osc)
	(_motas.material_override as ShaderMaterial).set_shader_parameter("tinte", col)
	(_motas.material_override as ShaderMaterial).set_shader_parameter("fuerza", 2.6 if cual == ANCESTRAL else 1.6)
	(_chispas.material_override as ShaderMaterial).set_shader_parameter("tinte", col)
	_motas.emitting = cual == ANCESTRAL
	_chispas.emitting = true
	_jirones.emitting = cual == OSCURA
	_luz.light_color = col
	(_onda.material_override as ShaderMaterial).set_shader_parameter("tinte", col)
	_onda_t = 0.0
	for b in _brillos:
		(b.material_override as ShaderMaterial).set_shader_parameter("tinte", col)
		(b.material_override as ShaderMaterial).set_shader_parameter("fuerza", 2.4 if cual == ANCESTRAL else 1.5)

func apaga() -> void:
	meta = 0.0
	_motas.emitting = false; _chispas.emitting = false; _jirones.emitting = false

func activa() -> bool:
	return forma != NINGUNA

func _hueso(n: String) -> Vector3:
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin

func _process(dt: float) -> void:
	if forma == NINGUNA:
		return
	_t += dt
	k = move_toward(k, meta, dt / dura)
	if meta <= 0.0 and k <= 0.0 and _ojos.all(func(o: Dictionary) -> bool: return (o.pts as Array).is_empty()):
		for mi in _mallas: mi.material_overlay = null
		for b in _brillos: b.visible = false
		_luz.light_energy = 0.0
		_aura.visible = false
		rig.player.poderes.estela = _estela_antes
		forma = NINGUNA
		return
	var pecho := _hueso("spine_03")
	var pulso := 0.5 + 0.5 * sin(_t * 5.2)
	for m in _mats:
		m.set_shader_parameter("k", k)
		m.set_shader_parameter("pulso", pulso)
		m.set_shader_parameter("pecho", pecho)
	# partículas: nacen por todo el cuerpo, a lo largo de cada miembro
	var pts: PackedVector3Array = []
	var extremos: Array = []
	for tr: Array in TRAMOS:
		extremos.append([_hueso(tr[0]), _hueso(tr[1])])
	for i in 66:
		var e: Array = extremos[i % extremos.size()]
		var r := 0.13 if i % extremos.size() < 2 else 0.07
		pts.append((e[0] as Vector3).lerp(e[1], _rng.randf()) + Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r)) - pecho)
	for c: CPUParticles3D in [_motas, _chispas, _jirones]:
		c.global_position = pecho
		c.emission_points = pts
	_luz.global_position = pecho + Vector3.UP * 0.1
	var golpe := exp(-_onda_t * 6.0)
	_luz.light_energy = k * (0.55 + 0.15 * pulso if forma == ANCESTRAL else 0.9) + golpe * (4.0 if forma == ANCESTRAL else 7.0)
	_aura.visible = true
	_aura.global_position = _hueso("pelvis") + Vector3.UP * 0.1
	(_aura.material_override as ShaderMaterial).set_shader_parameter("tinte", ORO if forma == ANCESTRAL else VIOLETA)
	(_aura.material_override as ShaderMaterial).set_shader_parameter("fuerza", k * ((0.26 + 0.06 * pulso) if forma == ANCESTRAL else 0.13) + golpe * 0.5)
	_onda_t += dt
	_onda.visible = _onda_t < 0.6
	if _onda.visible:
		_onda.global_position = pecho
		_onda.scale = Vector3.ONE * (0.4 + 7.0 * (1.0 - exp(-_onda_t * 4.2)))
		(_onda.material_override as ShaderMaterial).set_shader_parameter("vida", pow(1.0 - _onda_t / 0.6, 2.0))
	_rastros(dt)

func _rastros(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))
	for j in _ojos.size():
		var o: Dictionary = _ojos[j]
		var ojo := o.has("off")
		var p: Vector3 = head * (o.off as Vector3) if ojo else _hueso(o.hueso)
		if ojo:
			_brillos[j].visible = k > 0.6
			_brillos[j].global_position = p
		var ps: Array = o.pts
		for q: Array in ps: q[1] += dt if ojo else dt * 1.9      # manos y pies, más corto: mandan los ojos
		while not ps.is_empty() and float(ps[-1][1]) > RASTRO: ps.pop_back()
		if k > 0.6 and meta > 0.0 and (ps.is_empty() or (ps[0][0] as Vector3).distance_to(p) > 0.02): ps.push_front([p, 0.0])
		var im := (o.malla as MeshInstance3D).mesh as ImmediateMesh
		im.clear_surfaces()
		if ps.size() < 3 or cam == null:
			continue
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := (ps.size() - 1) * 3                        # curva suave que pasa por todos los puntos
		for i in n + 1:
			var x := i / 3.0
			var j0 := mini(int(x), ps.size() - 2)
			var fr := x - j0
			var q0: Vector3 = ps[maxi(j0 - 1, 0)][0]
			var q1: Vector3 = ps[j0][0]
			var q2: Vector3 = ps[j0 + 1][0]
			var q3: Vector3 = ps[mini(j0 + 2, ps.size() - 1)][0]
			var c := q1.cubic_interpolate(q2, q0, q3, fr)
			var tg := q1.cubic_interpolate(q2, q0, q3, minf(fr + 0.05, 1.05)) - q1.cubic_interpolate(q2, q0, q3, fr - 0.05)
			var u := clampf(lerpf(float(ps[j0][1]), float(ps[j0 + 1][1]), fr) / RASTRO, 0.0, 1.0)
			var lado := tg.cross(cam.global_position - c).normalized()
			var an := (0.030 if forma == ANCESTRAL else 0.042) * (1.0 if ojo else 0.95) * (1.0 - u * 0.8) * smoothstep(0.0, 0.06, u + 0.02)
			var col := Color(1, 1, 1, pow(1.0 - u, 1.3))
			im.surface_set_color(col); im.surface_set_uv(Vector2(u, 0.0)); im.surface_add_vertex(c + lado * an)
			im.surface_set_color(col); im.surface_set_uv(Vector2(u, 1.0)); im.surface_add_vertex(c - lado * an)
		im.surface_end()
