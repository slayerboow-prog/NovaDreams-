class_name Nitro
extends Node3D
## NITRO: lo que acompaña a la salida disparada (arrancada, o salida del derrape). Rayas de velocidad medio segundo y, durante uno,
## una estela que brilla desde manos y pies y alumbra de verdad el suelo y las paredes por donde pasa. La cámara (CameraRig) lee de
## aquí el empujón (`k`, `d`) y lo que baja en el derrape (`giro`). Todo lo gradúa el ajuste de efectos de cámara.

const EMPUJA := 0.40                     # s de la arrancada en que el pie empuja
const CAMARA := 1.0
const RAYAS := 0.5
const ESTELA := 1.0
const VIVE := 0.42                       # s que tarda en apagarse cada trozo de estela
const AZUL := Color(0.10, 0.48, 1.0)
const ORO := Color(1.0, 0.72, 0.08)
const PUNTAS := ["hl", "hr", "fl", "fr"]

var player: PlayerController
var rig: BodyRig
var t := 9.0
var k := 0.0                             # 0..1: cuánto empuja la cámara
var d := Vector3.ZERO
var giro := 0.0                          # 0..1: plano bajo del cambio de sentido
var lado := 0.0
var color := AZUL
var game_suelo := Callable()             # qué suelo pisa (Suciedad.superficie)
var _n := [0, 0]
var camara: CameraRig
var _giro_n := 0
var _rastro := {}                        # punta -> [[sitio, edad], ...]
var _malla: MeshInstance3D
var _im := ImmediateMesh.new()
var _luces: Array[OmniLight3D] = []
var _rayas: ColorRect
var _pisa := Pisoton.new()
var _calienta := 12                      # fotogramas con las luces y las rayas puestas al cargar: así no hay tirón la primera vez

func setup(p: PlayerController, r: BodyRig) -> void:
	player = p
	rig = r
	top_level = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/estela.gdshader")
	_malla = MeshInstance3D.new()
	_malla.mesh = _im
	_malla.material_override = m
	_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malla.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_malla)
	add_child(_pisa)
	for i in 2:
		var l := OmniLight3D.new()
		l.omni_range = 6.0
		l.omni_attenuation = 1.1
		l.light_specular = 1.6
		l.shadow_enabled = false
		l.light_energy = 0.01
		add_child(l)
		_luces.append(l)
	var capa := CanvasLayer.new()
	capa.layer = 0
	add_child(capa)
	_rayas = ColorRect.new()
	_rayas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rayas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mr := ShaderMaterial.new()
	mr.shader = preload("res://shaders/rayas.gdshader")
	_rayas.material = mr
	capa.add_child(_rayas)

func _dispara(hacia: Vector3, c: Color) -> void:
	t = 0.0
	d = hacia
	color = c
	_rastro.clear()
	if player.poderes.lanza:
		player.momentum = 1.0
	if player.poderes.pisada:
		_hunde()

## El pie que empuja hunde el suelo y levanta chispas (en agua, colchonetas y goma no)
func _hunde() -> void:
	var fx := CameraDirector.fx()
	if fx < 0.05 or player.state != PlayerController.State.GROUND: return
	var a := rig.limb_end("fl")
	var b := rig.limb_end("fr")
	var q := a if a.y < b.y - 0.02 or (absf(a.y - b.y) <= 0.02 and (a - b).dot(d) < 0.0) else b
	var h := player.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.5)
	if h.is_empty() or (h.normal as Vector3).y < 0.8: return
	var s: String = game_suelo.call() if game_suelo.is_valid() else "hormigon"
	if s == "limpia": return
	_pisa.golpe(h.position, h.normal, d, color, Suciedad.SUPERFICIE.get(s, Suciedad.SUPERFICIE.hormigon)[1], clampf(fx, 0.0, 1.0))

var _golpes := 0
func _cae() -> void:
	var q := player.global_position
	var h := player.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.6)
	if h.is_empty(): return
	var s: String = game_suelo.call() if game_suelo.is_valid() else "hormigon"
	_pisa.golpe(h.position, h.normal, player.facing, AZUL, Suciedad.SUPERFICIE.get(s, Suciedad.SUPERFICIE.hormigon)[1], 1.0, 2.1)

func _process(dt: float) -> void:
	if player == null or rig == null: return
	var ar := player.arrancada
	var pi := player.pivote
	if ar.activo and ar.n != int(_n[0]) and ar.t >= EMPUJA + ar.retraso():
		_n[0] = ar.n
		_dispara(ar.d, AZUL)
	elif pi.activo and pi.derrape and pi.n != int(_n[1]) and pi.t >= pi.ts:
		_n[1] = pi.n
		_dispara(pi.d1, ORO)
	if player.poderes.golpes != _golpes:                       # Peso de la Montaña: cae y el suelo cede
		_golpes = player.poderes.golpes
		_cae()
	t = minf(t + dt, 9.0)
	var fx := CameraDirector.fx()
	k = smoothstep(0.0, 0.24, t / CAMARA) * (1.0 - smoothstep(0.34, 1.0, t / CAMARA)) * fx
	var g := 1.0 if pi.activo and pi.derrape and pi.t < pi.ts else 0.0
	if g > 0.0:
		lado = pi.lado
		if pi.n != _giro_n:                                       # la cámara acompaña el giro desde el primer instante
			_giro_n = pi.n
			if fx > 0.05 and camara: camara.acompana_giro(pi.d1, pi.ang, pi.ts)
	giro = lerpf(giro, g * fx, 1.0 - exp(-(9.0 if g > 0.0 else 5.0) * dt))
	_calienta = maxi(_calienta - 1, 0)
	_pinta_rayas(fx)
	_pinta_estela(dt, fx)

func _pinta_rayas(fx: float) -> void:
	if not player.poderes.estela and _calienta == 0:
		_rayas.visible = false
		return
	var f := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(RAYAS * 0.55, RAYAS, t)) * fx
	_rayas.visible = f > 0.01 or _calienta > 0
	if _rayas.visible:
		var m := _rayas.material as ShaderMaterial
		m.set_shader_parameter("fuerza", f)
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("tinte", color.lerp(Color.WHITE, 0.6))

func _pinta_estela(dt: float, fx: float) -> void:
	for c: String in _rastro:
		var a: Array = _rastro[c]
		for q: Array in a: q[1] = float(q[1]) + dt
		while not a.is_empty() and float(a[0][1]) > VIVE: a.pop_front()
	var sale := player.poderes.estela and t < ESTELA * player.poderes.brasa and fx > 0.05 and player.velocity.length() > 1.2 and not player.state in [PlayerController.State.CRASH, PlayerController.State.SWIM]
	if sale:
		for c: String in PUNTAS + ["pe"]:
			if not _rastro.has(c): _rastro[c] = []
			var p := _punta(c)
			(_rastro[c] as Array).append([p, 0.0])
	_im.clear_surfaces()
	var viva := false
	for c: String in _rastro: viva = viva or (_rastro[c] as Array).size() > 2
	var brilla := (1.0 - smoothstep(ESTELA * 0.7 * player.poderes.brasa, ESTELA * player.poderes.brasa + VIVE * 0.8, t)) * minf(fx, 1.2)
	for i in 2:
		var l := _luces[i]
		l.visible = (viva and brilla > 0.01) or _calienta > 0
		if not (viva and l.visible): continue
		var pe: Array = _rastro.pe          # una va con el cuerpo; la otra, medio metro atrás por donde ha pasado
		var q: Vector3 = pe[pe.size() - 1][0] if i == 0 else pe[pe.size() / 3][0]
		l.global_position = Vector3(q.x, player.global_position.y + 0.55, q.z) - d * 0.35
		l.light_color = color
		l.light_energy = (3.4 if i == 0 else 2.2) * brilla
	if not viva: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ojo := cam.global_position
	for c: String in PUNTAS:
		_cinta(_rastro.get(c, []), 0.055 if c.begins_with("h") else 0.045, ojo, 0.95 * brilla, 1.0, false)
	_cinta(_rastro.get("pe", []), 0.30, ojo, 0.30 * brilla, 0.0, false)
	_cinta(_rastro.get("pe", []), 0.75, ojo, 0.42 * brilla, 0.0, true)      # el resplandor sobre el suelo

## De dónde nace cada estela: de la mano y del pie que se ven (la malla), no del esqueleto de cálculo
const HUESO := {"hl": "hand_l", "hr": "hand_r", "fl": "foot_l", "fr": "foot_r"}
func _punta(c: String) -> Vector3:
	if c == "pe": return (rig.joints.spine as Node3D).global_position
	var sk: Skeleton3D = rig.human.skeleton if rig.human else null
	var i := sk.find_bone(HUESO[c]) if sk else -1
	return (sk.global_transform * sk.get_bone_global_pose(i)).origin if i >= 0 else rig.limb_end(c)

## La misma línea, curva: tres puntos entre cada dos fotogramas (Catmull-Rom)
func _curva(a: Array) -> Array:
	var r := []
	for i in a.size() - 1:
		var p0: Vector3 = a[maxi(i - 1, 0)][0]
		var p1: Vector3 = a[i][0]
		var p2: Vector3 = a[i + 1][0]
		var p3: Vector3 = a[mini(i + 2, a.size() - 1)][0]
		for j in 3:
			var u := j / 3.0
			r.append([p1.cubic_interpolate(p2, p0, p3, u), lerpf(float(a[i][1]), float(a[i + 1][1]), u)])
	r.append(a[a.size() - 1])
	return r

func _cinta(a: Array, ancho: float, ojo: Vector3, alfa: float, nucleo: float, suelo: bool) -> void:
	if a.size() < 3: return
	a = _curva(a)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in a.size():
		var p: Vector3 = a[i][0]
		var tg := (a[mini(i + 1, a.size() - 1)][0] as Vector3) - (a[maxi(i - 1, 0)][0] as Vector3)
		if tg.length() < 0.001: tg = d
		var n := Vector3.UP if suelo else ojo - p
		if suelo: p.y = player.global_position.y + 0.025
		var la := tg.cross(n).normalized()
		var v := 1.0 - float(a[i][1]) / VIVE
		var punta := minf(float(a.size() - 1 - i) / 9.0, 1.0) if suelo else 1.0
		var w := ancho * (1.0 if suelo else lerpf(0.25, 1.0, v))
		for s in 2:
			_im.surface_set_color(Color(color, alfa * v * v * punta))
			_im.surface_set_uv(Vector2(0.0, float(s)))
			_im.surface_set_uv2(Vector2(nucleo, 0.0))
			_im.surface_add_vertex(p + la * w * (1.0 if s == 0 else -1.0))
	_im.surface_end()
