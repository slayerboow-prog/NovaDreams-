class_name PosePoder
extends Node
## La postura de las láminas: piernas abiertas y firmes, pecho abierto, brazos separados y dedos en tensión.
## Se suma a la animación del atleta después de que esta se haya calculado; con w = 0 no toca nada.
var rig: BodyRig
var w := 0.0
var oscura := 0.0                          # 0 cabeza alta · 1 mirada desde abajo
var nova := 0.0                            # 0 firme en el suelo · 1 levita, piernas juntas, brazos abiertos y palmas arriba
var _t := 0.0
var _b := {}

static func pon(game: Node) -> PosePoder:
	var p := PosePoder.new()
	p.rig = game.rig
	p.name = "PosePoder"
	game.add_child(p)
	return p

func _ready() -> void:
	process_priority = 880                                 # después del cuerpo, antes de FormaPoder
	var sk := rig.human.skeleton
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i)] = i

func _apunta(sk: Skeleton3D, hueso: String, hijo: String, meta: Vector3, m: float) -> void:
	var i := int(_b[hueso])
	var g := sk.get_bone_global_pose(i)
	var d := sk.get_bone_global_pose(int(_b[hijo])).origin - g.origin
	if d.length() < 0.01: return
	g.basis = Basis(Quaternion().slerp(Quaternion(d.normalized(), meta.normalized()), m)) * g.basis
	sk.set_bone_global_pose(i, g)

func _gira(sk: Skeleton3D, hueso: String, eje: Vector3, ang: float) -> void:
	var i := int(_b[hueso])
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(eje, ang) * g.basis
	sk.set_bone_global_pose(i, g)

## Gira la mano sobre el antebrazo hasta que la palma mira arriba
func _palma(sk: Skeleton3D, l: String, s: float) -> void:
	var im := int(_b["hand_" + l])
	var g := sk.get_bone_global_pose(im)
	var eje := (sk.get_bone_global_pose(int(_b["middle_01_" + l])).origin - g.origin).normalized()
	var anc := sk.get_bone_global_pose(int(_b["index_01_" + l])).origin - sk.get_bone_global_pose(int(_b["pinky_01_" + l])).origin
	var palma := eje.cross(anc).normalized() * s
	var meta := (Vector3.UP - eje * eje.y).normalized()
	palma = (palma - eje * palma.dot(eje)).normalized()
	g.basis = Basis(eje, palma.signed_angle_to(meta, eje) * nova * w) * g.basis
	sk.set_bone_global_pose(im, g)

func _process(dt: float) -> void:
	_t += dt
	if w < 0.001: return
	var sk := rig.human.skeleton
	var res := sin(_t * 1.7)
	if nova > 0.001:
		var ip := int(_b.pelvis)
		var gp := sk.get_bone_global_pose(ip)
		gp.origin.y += (0.46 + 0.035 * sin(_t * 1.3)) * nova * w
		gp.basis = Basis(Vector3.UP, 0.26 * nova * w) * Basis(Vector3.BACK, 0.10 * nova * w) * gp.basis       # la cadera gira a un lado…
		sk.set_bone_global_pose(ip, gp)
		for q: Array in [["spine_01", -0.13, -0.06], ["spine_02", -0.13, -0.06], ["spine_03", -0.10, -0.04]]:       # …y el pecho al contrario: el cuerpo hace una S
			_gira(sk, q[0], Vector3.UP, q[1] * nova * w)
			_gira(sk, q[0], Vector3.BACK, q[2] * nova * w)
	# en el espacio del esqueleto: +X izquierda, +Y arriba, +Z delante
	_gira(sk, "spine_02", Vector3.RIGHT, (-0.07 - 0.015 * res + 0.06 * oscura) * w)
	_gira(sk, "spine_03", Vector3.RIGHT, (-0.08 + 0.05 * oscura) * w)
	for l: String in ["l", "r"]:
		var s := 1.0 if l == "l" else -1.0
		var ad := 0.10 if l == "l" else -0.04                   # un pie algo por delante del otro
		var suelo := sk.get_bone_global_pose(int(_b["foot_" + l]))
		_apunta(sk, "thigh_" + l, "calf_" + l, Vector3(0.19 * s, -1.0, 0.12 + ad).lerp(Vector3(0.07, -1.0, 0.30) if s > 0.0 else Vector3(-0.07, -1.0, 0.0), nova), w)
		_apunta(sk, "calf_" + l, "foot_" + l, Vector3(0.15 * s, -1.0, -0.10 + ad).lerp(Vector3(0.0, -1.0, -0.36) if s > 0.0 else Vector3(0.0, -1.0, -0.24), nova), w)
		var f := sk.get_bone_global_pose(int(_b["foot_" + l]))
		f.basis = Basis(Vector3.RIGHT, 1.10 * nova * w) * Basis(Vector3.UP, 0.22 * s * w * (1.0 - nova)) * suelo.basis      # al levitar, los pies en punta
		sk.set_bone_global_pose(int(_b["foot_" + l]), f)
		_apunta(sk, "upperarm_" + l, "lowerarm_" + l, Vector3((0.62 + 0.02 * res) * s, -1.0, -0.10).lerp(Vector3((0.72 + 0.03 * res) * s, -1.0, -0.06) if s > 0.0 else Vector3(-0.92, -0.86, 0.02), nova), w)
		_apunta(sk, "lowerarm_" + l, "hand_" + l, Vector3(0.42 * s, -1.0, 0.52 + 0.03 * res).lerp(Vector3(0.95, -0.34 + 0.03 * res, 0.58) if s > 0.0 else Vector3(-1.0, 0.02 + 0.03 * res, 0.52), nova), w)
		_apunta(sk, "hand_" + l, "middle_01_" + l, Vector3(0.34 * s, -1.0, 0.62).lerp(Vector3(1.0 * s, 0.02, 0.55), nova), w * 0.8)
		if nova > 0.001: _palma(sk, l, s)
		var nud := (sk.get_bone_global_pose(int(_b["pinky_01_" + l])).origin - sk.get_bone_global_pose(int(_b["index_01_" + l])).origin).normalized()
		var n := 0
		for d: String in ["index", "middle", "ring", "pinky"]:   # la mano abierta con los dedos en garra
			for q in 3:
				if _b.has("%s_0%d_%s" % [d, q + 1, l]):
					var c: float = [-0.10, 0.34, 0.30][q] + 0.05 * sin(_t * 2.3 + n)
					_gira(sk, "%s_0%d_%s" % [d, q + 1, l], nud, c * s * w)
			n += 1
	_gira(sk, "neck_01", Vector3.RIGHT, lerpf(-0.06, 0.05, oscura) * w)
	_gira(sk, "Head", Vector3.RIGHT, lerpf(lerpf(-0.14, 0.20, oscura), 0.06, nova) * w)
	_gira(sk, "Head", Vector3.UP, lerpf(-0.25, -0.20, oscura) * w)
