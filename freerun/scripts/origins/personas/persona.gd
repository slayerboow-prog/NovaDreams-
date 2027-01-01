class_name Persona
extends Node3D
## UN PERSONAJE VIVO. Se mueve con gestos reales (los mismos de Actuacion, pasados a su cuerpo), te sigue con el cuello, la cabeza y los
## ojos, parpadea, mueve la boca al hablar, levanta o pega la cresta según lo que siente, y la falda y la capa caen y se balancean.
##   p = Persona.nueva("nyra"); p.haz("idle_listening"); p.mira(jugador, 1.5); p.siente("alerta"); p.habla(3.2)

const DIR := "res://assets/historia/personas/"
const ATLETA := "res://assets/characters/atleta.glb"
## hueso -> el que sigue: hacia dónde apunta, para que un brazo distinto en reposo acabe en la misma postura
const APUNTA := {"upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l", "thigh_l": "calf_l", "calf_l": "foot_l", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r", "thigh_r": "calf_r", "calf_r": "foot_r"}
## cómo lleva la cresta: [levantada, temblor, rapidez]
const ANIMO := {"calma": [0.12, 0.01, 2.0], "atenta": [0.42, 0.015, 5.0], "alerta": [1.0, 0.05, 11.0], "miedo": [-0.55, 0.10, 8.0], "alegre": [0.66, 0.03, 4.0], "triste": [-0.35, 0.0, 1.2], "furia": [1.0, 0.12, 9.0]}
const CUELLO := [["spine_03", 0.10], ["neck_01", 0.24], ["neck_02", 0.26], ["Head", 0.40]]
const ERGUIDA := {"neck_01": 0.30, "Head": 0.40}
const YAW := 1.15
const ABRE := 0.06                          # brazos algo separados: lleva bolsas a los lados

static var _reposo := {}                     # los huesos del atleta, una vez

var quien := ""
var act := Actuacion.new()
var sk: Skeleton3D
var vivo := true                             # false: lejos, sin gestos finos
var _guia: Skeleton3D                        # esqueleto del atleta donde se pone el gesto; de él se copia
var _copia := []                             # [hueso suyo, hueso de la guía, corrección]
var _k := 1.0
var alto := 1.6                              # a qué altura tiene la cabeza, de pie
var _ojo := {}                               # hueso -> índice
var _cresta := []                            # [índice, eje en la cabeza, peso, fase]
var _cab: Variant = null                     # a quién mira: Node3D o Vector3
var _cab_alto := 1.5
var _giro := Vector2.ZERO
var _giro_v := Vector2.ZERO
var _sac := Vector2.ZERO
var _sac_t := 0.0
var _par := 2.0
var _par_t := -1.0
var _animo := "calma"
var _cr := 0.12
var _cr_v := 0.0
var _habla := 0.0
var _boca := 0.0
var _t := 0.0
var _rg := RandomNumberGenerator.new()

static func nueva(id: String) -> Persona:
	var p := Persona.new()
	p.quien = id
	p.name = id.capitalize()
	return p

static func _lee_atleta() -> void:
	if not _reposo.is_empty(): return
	var n: Node = (load(ATLETA) as PackedScene).instantiate()
	var s: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	for i in s.get_bone_count(): _reposo[s.get_bone_name(i)] = [s.get_bone_rest(i), s.get_bone_name(s.get_bone_parent(i)) if s.get_bone_parent(i) >= 0 else ""]
	n.free()

func _ready() -> void:
	_rg.seed = hash(quien)
	_lee_atleta()
	var m: Node3D = (RuinasPaquete.trae(DIR + "%s/%s.glb" % [quien, quien]) as PackedScene).instantiate()
	add_child(m)
	sk = m.find_children("*", "Skeleton3D", true, false)[0]
	_viste(m)
	_guia = Skeleton3D.new()
	for h: String in _reposo:
		var i := _guia.get_bone_count()
		_guia.add_bone(h)
		if _reposo[h][1] != "": _guia.set_bone_parent(i, _guia.find_bone(_reposo[h][1]))
		_guia.set_bone_rest(i, _reposo[h][0])
	_guia.reset_bone_poses()
	_guia.top_level = true
	add_child(_guia)
	alto = sk.get_bone_global_rest(sk.find_bone("Head")).origin.y
	_k = sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y / _guia.get_bone_global_rest(_guia.find_bone("pelvis")).origin.y
	var giro: Dictionary = load("res://scripts/origins/personas/cuerpos/%s.gd" % quien).GIRO if ResourceLoader.exists("res://scripts/origins/personas/cuerpos/%s.gd" % quien) else {}
	for i in sk.get_bone_count():
		var h := sk.get_bone_name(i)
		var j := _guia.find_bone(h)
		if j < 0 or h == "Root": continue
		var a := _guia.get_bone_global_rest(j).basis.orthonormalized()
		var suelta := Basis(giro.get(h, Quaternion.IDENTITY))      # de su postura de reposo a la de los gestos
		var n := suelta * sk.get_bone_global_rest(i).basis.orthonormalized()
		if APUNTA.has(h):
			var da := _guia.get_bone_global_rest(_guia.find_bone(APUNTA[h])).origin - _guia.get_bone_global_rest(j).origin
			var dn := suelta * (sk.get_bone_global_rest(sk.find_bone(APUNTA[h])).origin - sk.get_bone_global_rest(i).origin)
			n = Basis(Quaternion(dn.normalized(), da.normalized())) * n
		_copia.append([i, j, (a.inverse() * n).orthonormalized()])
	for h in ["Head", "jaw", "eye_l", "eye_r", "lid_l", "lid_r", "neck_01", "neck_02", "spine_03", "upperarm_l", "upperarm_r", "cintura", "espalda"]: _ojo[h] = sk.find_bone(h)
	# cada hoja de la cresta se abre hacia fuera del cráneo
	var c := sk.get_bone_global_rest(_ojo.Head)
	for i in sk.get_bone_count():
		if not sk.get_bone_name(i).begins_with("cresta"): continue
		var g := sk.get_bone_global_rest(i)
		var d := g.basis.y.normalized()
		var fuera := (g.origin - (c.origin + Vector3(0, 0.055, 0.035))).normalized()
		_cresta.append([i, (g.basis.inverse() * d.cross(fuera).normalized()).normalized(), _rg.randf_range(0.85, 1.15), _rg.randf() * TAU])
	# los dedos se cierran hacia la palma
	for l: String in ["l", "r"]:
		var o := func(h: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(h + "_" + l)).origin
		if sk.find_bone("ring_01_" + l) < 0: continue
		var palma: Vector3 = (o.call("ring_01") - o.call("index_01")).cross(o.call("middle_01") - o.call("hand")).normalized()
		if palma.x * (1.0 if l == "l" else -1.0) > 0.0: palma = -palma
		for d: String in ["index", "middle", "ring"]:
			for k in 3:
				var i := sk.find_bone("%s_0%d_%s" % [d, k + 1, l])
				var a: Vector3 = o.call("%s_0%d" % [d, k + 1])
				var b: Vector3 = o.call("%s_0%d" % [d, k + 2]) if k < 2 else a * 2.0 - o.call("%s_0%d" % [d, k])
				_dedo.append([i, (sk.get_bone_global_rest(i).basis.orthonormalized().inverse() * (b - a).normalized().cross(palma)).normalized(), 0 if l == "l" else 1, ["index", "middle", "ring"].find(d) * 0.7 + k * 0.25])
	_telas()
	act.pon("idle_subtle", global_position, global_basis.z, 0.01)
	act.w = 1.0
	act.t = _rg.randf() * act.dura()

# ------------------------------------------------ lo que se le pide

func haz(gesto: String, mezcla := 0.5, bucle: Variant = null) -> void:
	if act.id != gesto or act.acabada(): act.pon(gesto, null, null, mezcla, bucle)

func mira(a: Variant, alto := 1.5) -> void:
	_cab = a
	_cab_alto = alto

func siente(a: String) -> void:
	_animo = a

func habla(dura: float) -> void:
	_habla = dura

func calla() -> void:
	_habla = 0.0

func hablando() -> bool:
	return _habla > 0.0

## Anda hasta un punto girando como gira una persona. Devuelve cuánto le falta (m). Se llama cada fotograma.
func camina(a: Vector3, dt: float, gesto := "walk_relaxed") -> float:
	if act.id != gesto: act.pon(gesto, null, null, 0.45)
	var p := act.sitio_ahora()
	var d := Vector3(a.x - p.x, 0, a.z - p.z)
	if d.length() > 0.05: _rumba(d.normalized(), 2.6 * dt)
	return d.length()

## Se vuelve hacia un punto sin moverse del sitio.
func encara(a: Vector3, dt: float, rap := 2.4) -> float:
	var p := act.sitio_ahora()
	var d := Vector3(a.x - p.x, 0, a.z - p.z)
	if d.length() < 0.05: return 0.0
	return _rumba(d.normalized(), rap * dt)

func _rumba(d: Vector3, tope: float) -> float:
	var r := act.rumbo_ahora()
	var y := wrapf(atan2(d.x, d.z) - atan2(r.x, r.z), -PI, PI)
	var aqui := act.sitio_ahora()
	act._rumbo = act._rumbo.rotated(Vector3.UP, clampf(y, -tope, tope))
	act._suelo = aqui - act._base(act._rumbo) * (act._clip.paso(0.0, act.t) * act._esc)      # gira sobre sus pies, no sobre donde empezó a andar
	return absf(y)

## Lo que pisa: se ajusta poco a poco para no dar tirones en los escalones.
func _pisa(dt: float) -> void:
	_pisa_t -= dt
	if _pisa_t <= 0.0 and is_inside_tree():
		_pisa_t = 0.10
		var p := act.sitio_ahora()
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 1.6, 0), 1)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): _suelo_y = (h.position as Vector3).y
	if is_finite(_suelo_y): act._suelo.y = lerpf(act._suelo.y, _suelo_y, 1.0 - exp(-dt * 9.0))

var _pisa_t := 0.0
var _suelo_y := INF

func sitio() -> Vector3:
	return act.sitio_ahora()

func cara() -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(_ojo.Head).origin

# ------------------------------------------------ cada fotograma

func _process(dt: float) -> void:
	_t += dt
	act.avanza(dt)
	_pisa(dt)
	var r := act.rumbo_ahora()
	global_transform = Transform3D(Basis(Vector3.UP, atan2(r.x, r.z)), act.sitio_ahora())
	_guia.global_transform = Transform3D(sk.global_basis.scaled(Vector3.ONE * _k), sk.global_position)
	act.aplica(_guia)
	var inv := sk.global_transform.affine_inverse() * _guia.global_transform
	for h: String in ["neck_02", "cintura", "espalda"]:      # los que no mueve el gesto vuelven a su sitio: si no, los giros se irían sumando
		sk.set_bone_pose_rotation(_ojo[h], sk.get_bone_rest(_ojo[h]).basis.get_rotation_quaternion())
	var hecho := {}
	for q: Array in _copia:                # de padre a hijo: la orientación del gesto, en sus huesos
		var i: int = q[0]
		var b: Basis = (_guia.get_bone_global_pose(q[1]).basis.orthonormalized() * (q[2] as Basis)).orthonormalized()
		var p := sk.get_bone_parent(i)
		var pb: Basis = hecho.get(p, sk.get_bone_global_pose(p).basis.orthonormalized())
		hecho[i] = b
		var suyo := (pb.inverse() * b).get_rotation_quaternion()
		if ERGUIDA.has(sk.get_bone_name(i)):      # el cuello largo no se dobla como el nuestro: conserva su porte
			suyo = sk.get_bone_rest(i).basis.get_rotation_quaternion().slerp(suyo, ERGUIDA[sk.get_bone_name(i)])
			hecho[i] = pb * Basis(suyo)
		sk.set_bone_pose_rotation(i, suyo)
		if sk.get_bone_name(i) == "pelvis": sk.set_bone_pose_position(i, sk.get_bone_global_pose(p).affine_inverse() * (inv * _guia.get_bone_global_pose(q[1]).origin))
	for l: Array in [["upperarm_l", 1.0], ["upperarm_r", -1.0]]: _gira(_ojo[l[0]], Basis(Vector3(0, 0, 1), ABRE * l[1]))
	for l: Array in [["cintura", 0.85], ["espalda", 0.7]]:      # lo que cuelga, cuelga a plomo aunque la cadera o la espalda se inclinen
		var i: int = _ojo[l[0]]
		var b := sk.get_bone_global_pose(i).basis.orthonormalized() * sk.get_bone_global_rest(i).basis.orthonormalized().inverse()
		_gira(i, Basis(Quaternion.IDENTITY.slerp(Quaternion(b.y, Vector3.UP), l[1])))
	_mirada(dt)
	if vivo: _rostro(dt)

## Gira un hueso alrededor de un eje del cuerpo entero (no del suyo).
func _gira(i: int, r: Basis) -> void:
	var pb := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	sk.set_bone_pose_rotation(i, (pb.inverse() * r * pb * Basis(sk.get_bone_pose_rotation(i))).get_rotation_quaternion())

func _mirada(dt: float) -> void:
	var meta := Vector2.ZERO
	var c := cara()
	if _cab != null and not (_cab is Node3D and not is_instance_valid(_cab)):
		var p: Vector3 = (_cab as Node3D).global_position + Vector3(0, _cab_alto, 0) if _cab is Node3D else _cab
		var d := sk.global_basis.orthonormalized().inverse() * (p - c)
		var frente := sk.get_bone_global_pose(_ojo.spine_03).basis * (sk.get_bone_global_rest(_ojo.spine_03).basis.inverse() * Vector3(0, 0, 1))
		var y := wrapf(atan2(d.x, d.z) - atan2(frente.x, frente.z), -PI, PI)
		if absf(y) < 2.2: meta = Vector2(clampf(y, -YAW, YAW), clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.22, 0.45))
	# un muelle sin rebote: la cabeza arranca y frena como una cabeza
	var w := 6.0
	_giro_v += ((meta - _giro) * w * w - _giro_v * 2.0 * w) * minf(dt, 0.033)
	_giro += _giro_v * minf(dt, 0.033)
	if _habla > 0.0: _giro += Vector2(sin(_t * 1.9) * 0.10, sin(_t * 2.7 + 1.0) * 0.16) * dt
	for q: Array in CUELLO:
		var lado := sk.get_bone_global_pose(_ojo[q[0]]).basis.orthonormalized() * sk.get_bone_global_rest(_ojo[q[0]]).basis.orthonormalized().inverse() * Vector3(1, 0, 0)
		_gira(_ojo[q[0]], Basis(Vector3.UP, _giro.x * q[1]) * Basis(Vector3(lado.x, 0, lado.z).normalized(), -_giro.y * q[1]))

var _dedo := []                              # [hueso, eje de cierre, mano, fase]
var _puno := Vector2(0.3, 0.3)

func _rostro(dt: float) -> void:
	var pu := act._clip.dedos(act.t, Vector2(0.3, 0.3)) if act._clip else Vector2(0.3, 0.3)
	if _habla > 0.0: pu = pu.lerp(Vector2(0.08, 0.08), 0.5)      # al explicar, las manos se abren
	_puno = _puno.lerp(pu, 1.0 - exp(-dt * 7.0))
	for q: Array in _dedo:
		var g := (_puno[q[2]] - 0.3) * 1.0 + 0.07 * sin(_t * 1.1 + q[3] * 2.0) + (0.10 * sin(_t * 3.7 + q[3] * 3.0) if _habla > 0.0 else 0.0)
		sk.set_bone_pose_rotation(q[0], sk.get_bone_rest(q[0]).basis.get_rotation_quaternion() * Quaternion(q[1], g))
	# ojos: saltan de un punto a otro, no se deslizan
	_sac_t -= dt
	if _sac_t <= 0.0:
		_sac_t = _rg.randf_range(0.5, 2.6)
		_sac = Vector2(_rg.randf_range(-0.10, 0.10), _rg.randf_range(-0.05, 0.05)) * (0.5 if _habla > 0.0 else 1.0)
		if _rg.randf() < 0.25 and _par_t < 0.0: _par_t = 0.0      # muchas veces se parpadea al cambiar la mirada
	_par -= dt
	if _par <= 0.0:
		_par = _rg.randf_range(2.2, 5.5)
		_par_t = 0.0
	var cierra := 0.0
	if _par_t >= 0.0:
		_par_t += dt
		cierra = clampf(_par_t / 0.07, 0, 1) * clampf((0.24 - _par_t) / 0.13, 0, 1)
		if _par_t > 0.24: _par_t = -1.0
	for s in ["l", "r"]:
		var b := sk.get_bone_rest(_ojo["eye_" + s]).basis.orthonormalized()
		sk.set_bone_pose_rotation(_ojo["eye_" + s], (_en_padre(_ojo["eye_" + s], Basis(Vector3.UP, _sac.x) * Basis(Vector3.RIGHT, -_sac.y)) * b).get_rotation_quaternion())
		var l: int = _ojo["lid_" + s]
		sk.set_bone_pose_rotation(l, (sk.get_bone_rest(l).basis.orthonormalized() * Basis(Vector3.UP, cierra * PARPADO * (1.0 if s == "l" else -1.0))).get_rotation_quaternion())
	# boca: sílabas
	_habla = maxf(_habla - dt, 0.0)
	var ab := 0.0
	if _habla > 0.0: ab = clampf(0.5 + 0.55 * sin(_t * 23.0 + 2.0 * sin(_t * 5.3)) + 0.30 * sin(_t * 9.1), 0.0, 1.0) * clampf(0.75 + 0.6 * sin(_t * 2.3), 0.25, 1.0)
	_boca = lerpf(_boca, ab, 1.0 - exp(-dt * 26.0))
	sk.set_bone_pose_rotation(_ojo.jaw, (_en_padre(_ojo.jaw, Basis(Vector3.RIGHT, _boca * 0.20)) * sk.get_bone_rest(_ojo.jaw).basis.orthonormalized()).get_rotation_quaternion())
	# cresta
	var a: Array = ANIMO[_animo]
	var r: float = a[2]
	_cr_v += ((float(a[0]) + (0.10 * sin(_t * 3.1) if _habla > 0.0 else 0.0) - _cr) * r * r - _cr_v * 1.3 * r) * minf(dt, 0.033)
	_cr += _cr_v * minf(dt, 0.033)
	for q: Array in _cresta:
		var g := (_cr * 0.50 + 0.022 * sin(_t * 1.3 + q[3]) + float(a[1]) * sin(_t * 31.0 + q[3])) * float(q[2])
		sk.set_bone_pose_rotation(q[0], sk.get_bone_rest(q[0]).basis.get_rotation_quaternion() * Quaternion(q[1], g))

const PARPADO := 1.35

## Un giro dado en los ejes del cuerpo en reposo, visto desde el padre del hueso.
func _en_padre(i: int, r: Basis) -> Basis:
	var p := sk.get_bone_global_rest(sk.get_bone_parent(i)).basis.orthonormalized()
	return p.inverse() * r * p

# ------------------------------------------------ telas y materiales

func _telas() -> void:
	var s := SpringBoneSimulator3D.new()
	s.name = "Telas"
	sk.add_child(s)
	var cad := []
	for n in "abcdefgh": cad.append(["falda_%s0" % n, "falda_%s3" % n, 3.0, 0.3, 0.2, 0.045])
	cad.append(["delantal_0", "delantal_2", 2.4, 0.3, 0.3, 0.025])
	for j in 6: cad.append(["capa_%d0" % j, "capa_%d3" % j, 1.6, 0.3, 0.3, 0.03])
	s.setting_count = cad.size()
	for i in cad.size():
		var q: Array = cad[i]
		s.set_root_bone_name(i, q[0])
		s.set_end_bone_name(i, q[1])
		s.set_extend_end_bone(i, true)
		s.set_end_bone_length(i, 0.25)
		s.set_stiffness(i, q[2])
		s.set_drag(i, q[3])
		s.set_gravity(i, q[4])
		s.set_radius(i, q[5])
		s.set_enable_all_child_collisions(i, true)
	for c: Array in [["thigh_l", "calf_l", 0.088], ["thigh_r", "calf_r", 0.088], ["calf_l", "foot_l", 0.062], ["calf_r", "foot_r", 0.062], ["spine_01", "spine_03", 0.115]]:
		var k := SpringBoneCollisionCapsule3D.new()
		s.add_child(k)
		k.bone_name = c[0]
		var a := sk.get_bone_global_rest(sk.find_bone(c[0]))
		var d := a.affine_inverse() * sk.get_bone_global_rest(sk.find_bone(c[1])).origin
		k.radius = c[2]
		k.height = d.length() + 2.0 * float(c[2])
		k.position_offset = d * 0.5
		k.rotation_offset = Quaternion(Vector3.UP, d.normalized())
	var suelo := SpringBoneCollisionPlane3D.new()
	s.add_child(suelo)
	suelo.position = Vector3(0, 0.012, 0)

func _viste(m: Node) -> void:
	for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		x.extra_cull_margin = 0.6
		for i in x.mesh.get_surface_count():
			var n := String(x.mesh.surface_get_material(i).resource_name).trim_prefix("fr_%s_" % quien)
			x.set_surface_override_material(i, _material(n))

func _tex(f: String) -> Texture2D:
	return RuinasPaquete.trae(DIR + "%s/%s" % [quien, f])      # el fichero descargado se borra en cuanto la región está en pie

func _material(n: String) -> Material:
	if n in ["ojo", "luz"]:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/personas/%s.gdshader" % n)
		return o
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/personas/%s.gdshader" % ("tela" if n in ["ropa", "baja"] else "piel"))
	s.set_shader_parameter("color", _tex(n + "_c.jpg"))
	s.set_shader_parameter("relieve", _tex(n + "_n.png"))
	s.set_shader_parameter("orm", _tex(n + "_orm.jpg"))
	return s
