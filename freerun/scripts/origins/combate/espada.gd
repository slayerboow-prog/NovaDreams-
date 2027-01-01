class_name EspadaMaterias
extends Node3D
## LA ESPADA DE LAS DOS MATERIAS (diseño propio): dos hojas que se juntan en la punta, una de materia ancestral (oro) y otra de materia
## oscura (violeta), con una veta de energía en el hueco, y por guarda las alas del emblema de las fusiones. Se forma de luz en la mano
## al atacar y se deshace sola cuando dejas de pelear (para trepar y hacer mortales con las manos libres).
const LARGO := 1.02                        # m de la mano a la punta
const DIR := "res://shaders/espada/"
const VIVE_ARCO := 0.26                    # s que dura el arco de un corte

var rig: BodyRig
var sk: Skeleton3D
var fuera := 0.0                           # 0 guardada · 1 en la mano
var meta := 0.0
var carga := 0.0                           # encendida al cortar
var corta := false                         # mientras corta deja arco
var aire := 0.0                            # 0..1: postura de piernas recogidas para los cortes en el aire
var aire_meta := 0.0
var tonos := [Color(1.0, 0.72, 0.34), Color(0.62, 0.34, 1.0)]
var punta := Vector3.ZERO
var mano := Vector3.ZERO
var _m: MeshInstance3D
var _mat: ShaderMaterial
var _arco: MeshInstance3D
var _amat: ShaderMaterial
var _pts: Array = []                       # [[mano, direccion, edad, recorrido, fuerza], …] del más nuevo al más viejo
var _hm := -1
var _agarre := Transform3D.IDENTITY
var _rec := 0.0
var _mota: CPUParticles3D
var _b := {}

static func pon(game: Node) -> EspadaMaterias:
	var e := EspadaMaterias.new()
	e.rig = game.rig
	e.name = "Espada"
	game.add_child(e)
	return e

func _ready() -> void:
	process_priority = 890                 # después del cuerpo y de PosePoder, antes de FormaPoder
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # va clavada a la mano: si el motor la suaviza, se queda atrás en los cortes
	sk = rig.human.skeleton
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i)] = i
	_hm = int(_b["hand_r"])
	var inv := sk.get_bone_global_rest(_hm).affine_inverse()
	var pt := func(n: String) -> Vector3: return inv * sk.get_bone_global_rest(int(_b[n])).origin
	var ix: Vector3 = pt.call("index_01_r"); var mq: Vector3 = pt.call("pinky_01_r"); var me: Vector3 = pt.call("middle_01_r")
	# el puño cerrado agarra a lo largo de los nudillos; la hoja sale por el lado del índice, algo echada hacia los dedos
	var y := ((ix - mq).normalized() + me.normalized() * 0.28).normalized()
	var z := y.cross(me.normalized()).normalized()          # la palma
	var x := y.cross(z).normalized()
	_agarre = Transform3D(Basis(x, y, z), me * 0.80 + z * _palma_s() * 0.030)
	_mat = ShaderMaterial.new(); _mat.shader = load(DIR + "hoja.gdshader")
	_mat.set_shader_parameter("ruido", FormaPoder.ruido())
	_m = MeshInstance3D.new(); _m.mesh = forja(); _m.material_override = _mat
	_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_m.visible = false
	add_child(_m)
	_amat = ShaderMaterial.new(); _amat.shader = load(DIR + "arco.gdshader"); _amat.render_priority = 3
	_amat.set_shader_parameter("ruido", FormaPoder.ruido())
	_arco = MeshInstance3D.new(); _arco.mesh = ImmediateMesh.new(); _arco.material_override = _amat
	_arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arco.extra_cull_margin = 8.0
	add_child(_arco)
	_mota = CPUParticles3D.new()
	_mota.amount = 46; _mota.lifetime = 0.55; _mota.emitting = false; _mota.local_coords = false
	_mota.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _mota.emission_box_extents = Vector3(0.03, 0.5, 0.03)
	_mota.gravity = Vector3(0, 0.6, 0); _mota.spread = 180.0; _mota.initial_velocity_min = 0.1; _mota.initial_velocity_max = 0.7
	var q := QuadMesh.new(); q.size = Vector2(0.028, 0.028); _mota.mesh = q
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.albedo_texture = DimObra.mota(); sm.albedo_color = Color(1.0, 0.72, 0.34); sm.disable_fog = true
	_mota.material_override = sm; _mota.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mota)

## De qué lado de la mano queda la palma: hacia donde se doblan los dedos
func _palma_s() -> float: return 1.0

func saca() -> void:
	if meta < 1.0: _mota.emitting = true
	meta = 1.0
func guarda() -> void:
	if meta > 0.0: _mota.emitting = true
	meta = 0.0
	corta = false

func colores(ancestral: bool, oscura: bool) -> void:
	tonos = [Color(1.0, 0.72, 0.34), Color(0.62, 0.34, 1.0)]
	if ancestral and not oscura: tonos = [Color(1.0, 0.78, 0.42), Color(1.0, 0.50, 0.12)]
	elif oscura and not ancestral: tonos = [Color(0.78, 0.52, 1.0), Color(0.42, 0.10, 0.95)]
	for m: ShaderMaterial in [_amat, _mat]:
		m.set_shader_parameter("luz_a", tonos[0]); m.set_shader_parameter("luz_b", tonos[1])

func _gira_h(h: String, eje: Vector3, ang: float) -> void:
	var i := int(_b[h]); var g := sk.get_bone_global_pose(i)
	g.basis = Basis(eje, ang) * g.basis
	sk.set_bone_global_pose(i, g)
func _apunta(h: String, hijo: String, meta_d: Vector3, m: float) -> void:
	var i := int(_b[h]); var g := sk.get_bone_global_pose(i)
	var d := sk.get_bone_global_pose(int(_b[hijo])).origin - g.origin
	if d.length() < 0.01: return
	g.basis = Basis(Quaternion().slerp(Quaternion(d.normalized(), meta_d.normalized()), m)) * g.basis
	sk.set_bone_global_pose(i, g)

func _process(dt: float) -> void:
	fuera = move_toward(fuera, meta, dt / (0.16 if meta > 0.5 else 0.40))
	aire = move_toward(aire, aire_meta, dt / 0.12)
	carga = lerpf(carga, 1.0 if corta else 0.0, 1.0 - exp(-dt * (30.0 if corta else 7.0)))
	if aire > 0.01:                        # en el aire no se pisa: una rodilla al pecho y la otra pierna atrás, como al volar
		var g := sk.get_bone_global_pose(int(_b["pelvis"]))
		var iz := sk.get_bone_global_pose(int(_b["thigh_l"])).origin - sk.get_bone_global_pose(int(_b["thigh_r"])).origin
		var lado := iz.normalized(); var ar := (sk.get_bone_global_pose(int(_b["spine_03"])).origin - g.origin).normalized()
		var del := lado.cross(ar).normalized()
		if del.dot(_frente(g)) < 0.0: del = -del
		_apunta("thigh_l", "calf_l", (del * 0.95 - ar * 0.30 + lado * 0.15), 0.85 * aire); _apunta("calf_l", "foot_l", -ar * 0.90 - del * 0.55, 0.85 * aire)
		_apunta("thigh_r", "calf_r", (-ar * 0.95 - del * 0.25 - lado * 0.20), 0.80 * aire); _apunta("calf_r", "foot_r", -ar * 0.45 - del * 0.95, 0.80 * aire)
	if fuera > 0.01: _cierra_mano(smoothstep(0.0, 0.6, fuera))
	var e := sk.global_transform; var b := e.basis.get_scale().x
	var gm := e * sk.get_bone_global_pose(_hm)
	var t := Transform3D(gm.basis.orthonormalized(), gm.origin) * Transform3D(_agarre.basis, _agarre.origin * b)
	mano = t.origin; punta = t.origin + t.basis.y * LARGO
	_m.visible = fuera > 0.01
	_m.global_transform = t
	_mat.set_shader_parameter("aparece", fuera); _mat.set_shader_parameter("carga", carga)
	_mota.global_transform = Transform3D(t.basis, t.origin + t.basis.y * 0.5)
	if _mota.emitting and absf(fuera - meta) < 0.01: _mota.emitting = false
	_traza(dt, t)

## La mano se cierra alrededor del mango: cada dedo se enrolla desde el nudillo y el pulgar lo cruza por delante
func _cierra_mano(w: float) -> void:
	var gm := sk.get_bone_global_pose(_hm); var rm := sk.get_bone_global_rest(_hm)
	var bm := gm.basis.orthonormalized()
	var y := (bm * _agarre.basis.y).normalized(); var z := (bm * _agarre.basis.z).normalized(); var me := z.cross(y).normalized()
	for d: Array in [["index", 58.0], ["middle", 64.0], ["ring", 68.0], ["pinky", 72.0]]:
		var ac := 0.0
		for j in 3:
			var n := "%s_0%d_r" % [d[0], j + 1]
			if not _b.has(n): continue
			ac += deg_to_rad(float(d[1]) if j == 0 else (88.0 if j == 1 else 52.0))
			var i := int(_b[n]); var g := sk.get_bone_global_pose(i)
			var base := gm.basis * (rm.affine_inverse() * sk.get_bone_global_rest(i)).basis
			g.basis = Basis(g.basis.orthonormalized().get_rotation_quaternion().slerp((Basis(y, ac) * base).orthonormalized().get_rotation_quaternion(), w)).scaled(g.basis.get_scale())
			sk.set_bone_global_pose(i, g)
	if _b.has("thumb_01_r"):
		_apunta("thumb_01_r", "thumb_02_r", me * 0.55 + z * 0.75 + y * 0.30, 0.9 * w)
		_apunta("thumb_02_r", "thumb_03_r", me * 0.70 + z * 0.55 - y * 0.25, 0.9 * w)
		if _b.has("thumb_04_leaf_r"): _apunta("thumb_03_r", "thumb_04_leaf_r", me * 0.45 - z * 0.05 - y * 0.55, 0.8 * w)

func _frente(g: Transform3D) -> Vector3:
	var p := sk.get_bone_global_pose(int(_b["ball_l"])).origin - sk.get_bone_global_pose(int(_b["foot_l"])).origin if _b.has("ball_l") else g.basis.z
	return p.normalized()

## El arco: guarda por dónde ha pasado la hoja y rellena entre fotogramas girando la hoja (a 45 m/s, unir puntos rectos se ve a trozos)
func _traza(dt: float, t: Transform3D) -> void:
	for p: Array in _pts: p[2] += dt / VIVE_ARCO
	while not _pts.is_empty() and float((_pts[-1] as Array)[2]) >= 1.0: _pts.pop_back()
	var d := t.basis.y
	var f := 1.0 if corta and fuera > 0.5 else 0.0
	if _pts.is_empty(): _rec = 0.0
	if f > 0.0 or not _pts.is_empty():
		if not _pts.is_empty():
			var a: Array = _pts[0]
			var da: Vector3 = a[1]; var ang := da.angle_to(d)
			_rec += (punta - ((a[0] as Vector3) + da * LARGO)).length()
			var n := clampi(int(ang / 0.06), 0, 40)
			var rec0 := float(a[3])
			for i in range(1, n + 1):
				var k := float(i) / (n + 1)
				var di := da.slerp(d, k) if ang < 3.0 else d
				_pts.push_front([(a[0] as Vector3).lerp(t.origin, k), di, lerpf(float(a[2]), 0.0, k), lerpf(rec0, _rec, k), lerpf(float(a[4]), f, k)])
		_pts.push_front([t.origin, d, 0.0, _rec, f])
	var im: ImmediateMesh = _arco.mesh
	im.clear_surfaces()
	_arco.global_transform = Transform3D.IDENTITY
	if _pts.size() < 3: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p: Array in _pts:
		var o: Vector3 = p[0]; var di: Vector3 = p[1]
		for v in 2:
			im.surface_set_uv(Vector2(float(p[2]), float(v))); im.surface_set_uv2(Vector2(float(p[3]), 0)); im.surface_set_color(Color(1, 1, 1, float(p[4])))
			im.surface_add_vertex(o + di * (LARGO * (0.16 if v == 0 else 1.06)))
	im.surface_end()

# ------------------------------------------------------------------ la forja
static var _forjada: ArrayMesh
static func forja() -> ArrayMesh:
	if _forjada != null: return _forjada
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mitad in 2:                                         # las dos hojas
		var s := -1.0 if mitad == 0 else 1.0
		var sec: Array = []
		for i in 41:
			var u := i / 40.0; var y := 0.115 + u * (LARGO - 0.115)
			var fuera_x := (0.052 - 0.012 * u + 0.013 * exp(-pow((u - 0.05) / 0.06, 2.0)) + 0.010 * exp(-pow((u - 0.80) / 0.10, 2.0))) * (1.0 - pow(maxf((u - 0.80) / 0.20, 0.0), 1.6))
			var hueco := 0.0085 * smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.62, 0.78, u)) + 0.0004
			fuera_x = maxf(fuera_x, hueco + 0.0006)
			var gr := 0.0095 * (1.0 - 0.45 * u) * clampf((fuera_x - hueco) / 0.02, 0.05, 1.0)
			var xr := lerpf(hueco, fuera_x, 0.34); var xb := lerpf(hueco, fuera_x, 0.80)
			sec.append([[Vector2(hueco, gr * 0.75), Vector2(xr, gr), Vector2(xb, gr * 0.62), Vector2(fuera_x, 0.0)], y])
		for i in 40:
			for cara in [1.0, -1.0]:
				for k in 3:
					var a: Vector2 = sec[i][0][k]; var b: Vector2 = sec[i][0][k + 1]; var c: Vector2 = sec[i + 1][0][k]; var d: Vector2 = sec[i + 1][0][k + 1]
					var col := Color(1.0 if k == 2 else 0.0, 0.0, 0.0, float(mitad))
					_cuad(st, Vector3(a.x * s, sec[i][1], a.y * cara), Vector3(b.x * s, sec[i][1], b.y * cara), Vector3(c.x * s, sec[i + 1][1], c.y * cara), Vector3(d.x * s, sec[i + 1][1], d.y * cara), col)
			# canto de dentro: por donde corre la energía
			var p0: Vector2 = sec[i][0][0]; var p1: Vector2 = sec[i + 1][0][0]
			_cuad(st, Vector3(p0.x * s, sec[i][1], p0.y), Vector3(p0.x * s, sec[i][1], -p0.y), Vector3(p1.x * s, sec[i + 1][1], p1.y), Vector3(p1.x * s, sec[i + 1][1], -p1.y), Color(0, 0, 1.0, float(mitad)))
		# nervio de oro que recorre cada hoja
		for cara in [1.0, -1.0]:
			for i in range(1, 30):
				var a: Vector2 = sec[i][0][1]; var c: Vector2 = sec[i + 1][0][1]
				var an := 0.0022
				_cuad(st, Vector3((a.x - an) * s, sec[i][1], (a.y + 0.0006) * cara), Vector3((a.x + an) * s, sec[i][1], (a.y + 0.0006) * cara), Vector3((c.x - an) * s, sec[i + 1][1], (c.y + 0.0006) * cara), Vector3((c.x + an) * s, sec[i + 1][1], (c.y + 0.0006) * cara), Color(0.0, 1.0, 0.16, float(mitad)))
		# las alas de la guarda: cinco plumas por lado que se abren hacia fuera y suben abrazando la hoja
		for p in 5:
			var ab := deg_to_rad(8.0 + 19.0 * p); var la := 0.205 - 0.024 * p
			_pluma(st, Vector3(0.016 * s, 0.062 + 0.008 * (4 - p), 0.0), Vector3(cos(ab) * s, sin(ab), 0.0), la, 0.0235 - 0.0020 * p, 0.0085 + 0.0010 * (4 - p), s, float(mitad))
	# la gema del centro, el mango y el pomo
	_torno(st, [[0.030, 0.0], [0.044, 0.016], [0.060, 0.025], [0.080, 0.028], [0.100, 0.024], [0.118, 0.014], [0.130, 0.0]], 14, 0.55, Color(0, 1, 0, 0.5))
	_torno(st, [[0.062, 0.0], [0.070, 0.0145], [0.082, 0.0175], [0.094, 0.0145], [0.102, 0.0]], 12, 1.0, Color(0, 0, 1, 0.5))
	var mg: Array = []
	for i in 26:
		var y := -0.125 + 0.160 * i / 25.0
		mg.append([y, 0.0128 + 0.0022 * absf(sin(i * 1.15)) + 0.0022 * sin(PI * i / 25.0)])
	_torno(st, mg, 12, 0.86, Color(0, 0.10, 0, 0.5))
	_torno(st, [[-0.168, 0.0], [-0.160, 0.010], [-0.148, 0.0185], [-0.136, 0.0175], [-0.128, 0.0125], [-0.122, 0.016], [-0.116, 0.0]], 12, 0.9, Color(0, 1, 0, 0.5))
	st.generate_tangents()
	_forjada = st.commit()
	return _forjada

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, c: Color) -> void:
	st.set_normal(n); st.set_color(c); st.set_uv(Vector2(p.x * 8.0, p.y * 2.0)); st.set_uv2(Vector2(clampf((p.y + 0.17) / (LARGO + 0.17), 0, 1), 0)); st.add_vertex(p)
static func _cuad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-12: n = (b - d).cross(c - d)
	n = n.normalized()
	var cen := (a + b + c + d) * 0.25
	if n.z * cen.z < 0.0: n = -n
	for p: Vector3 in [a, b, c, b, d, c]: _v(st, p, n, col)
static func _pluma(st: SurfaceTool, o: Vector3, d: Vector3, largo: float, ancho: float, grueso: float, s: float, mitad: float) -> void:
	var fl: Array = []
	for i in 11:
		var u := i / 10.0
		var dir := d.rotated(Vector3.BACK, s * 0.95 * u * u)         # se curva hacia la hoja
		var p := o + (d * 0.55 + dir * 0.45) * largo * u
		var la := Vector3.BACK.cross(dir).normalized()
		var w := ancho * (0.55 + 0.9 * u) * pow(1.0 - u, 0.55) * 1.15
		fl.append([p, la * w, grueso * (1.0 - 0.75 * u)])
	for i in 10:
		for cara in [1.0, -1.0]:
			var z0 := Vector3(0, 0, float(fl[i][2]) * cara); var z1 := Vector3(0, 0, float(fl[i + 1][2]) * cara)
			_cuad(st, fl[i][0] + z0, fl[i][0] + fl[i][1], fl[i + 1][0] + z1, fl[i + 1][0] + fl[i + 1][1], Color(0, 1, 0, mitad))
			_cuad(st, fl[i][0] - fl[i][1], fl[i][0] + z0, fl[i + 1][0] - fl[i + 1][1], fl[i + 1][0] + z1, Color(0, 0.75, 0, mitad))
static func _torno(st: SurfaceTool, perfil: Array, n: int, plano: float, col: Color) -> void:
	for i in perfil.size() - 1:
		for k in n:
			var a0 := TAU * k / n; var a1 := TAU * (k + 1) / n
			var q := func(j: int, a: float) -> Vector3: return Vector3(cos(a) * float(perfil[j][1]), float(perfil[j][0]), sin(a) * float(perfil[j][1]) * plano)
			var p: Array = [q.call(i, a0), q.call(i, a1), q.call(i + 1, a0), q.call(i + 1, a1)]
			var nn: Array = []
			for v: Vector3 in p: nn.append(Vector3(v.x, 0, v.z / plano).normalized() if Vector2(v.x, v.z).length() > 1e-5 else Vector3(0, signf(float(i) - 2.0) , 0))
			for j in [0, 1, 2, 1, 3, 2]: _v(st, p[j], nn[j], col)
