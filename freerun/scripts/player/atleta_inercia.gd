class_name AtletaInercia
extends RefCounted
## EL CUERPO PESA: la postura puede pedir que la cadera cambie de sitio de golpe (clava las manos en un obstáculo, las suelta,
## aterriza agachado). Una cadera no se teletransporta: lo que pase de una velocidad humana se reparte en los pasos siguientes.
## Se mide contra lo que se mueve el jugador: ir a su velocidad o quedarse sujeto por las manos es normal.

const SUELTA := 2.6                    # m/s que la cadera puede moverse además de lo que se mueve el jugador
const TIEMPO := 0.085                  # en cuánto se recupera lo que falta (s)
const LEJOS := 0.45                    # lo más que se queda atrás (m)
var h: HumanModel
var sk: Skeleton3D
var falta := Vector3.ZERO              # de donde pide la postura a donde está la cadera
var _cad := Vector3.INF
var _jug := Vector3.ZERO

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = h.skeleton

func _w(b: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin

## `jug` = posición del jugador · `libre` = da vueltas en el aire: no se toca · `pies` = los pies pisan y se quedan donde están.
func aplica(jug: Vector3, libre: bool, pies: bool, dt: float) -> void:
	if dt <= 0.0: return
	var p := _w("pelvis")
	var mueve := p - _cad
	var va := jug - _jug
	var salto := _cad == Vector3.INF or dt > 0.1 or va.length() > 1.0
	_cad = p
	_jug = jug
	if salto:
		falta = Vector3.ZERO
		return
	if not libre:
		var sobra := mueve - Geometry3D.get_closest_point_to_segment(mueve, Vector3.ZERO, va)
		var l := sobra.length()
		if l > SUELTA * dt: falta -= sobra * (1.0 - SUELTA * dt / l)
	falta = falta.limit_length(LEJOS) * exp(-dt / (TIEMPO if not libre else TIEMPO * 0.6))
	if falta.length() < 0.002: return
	var pie := {}
	for sd in ["l", "r"]: pie[sd] = [_w("foot_" + sd), _w("calf_" + sd), sk.get_bone_global_pose(sk.find_bone("foot_" + sd)).basis]
	h.choque._mueve(falta)
	if not pies: return
	var inv := sk.global_transform.affine_inverse()
	for sd in ["l", "r"]:
		h.choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, inv * (pie[sd][0] as Vector3), inv * ((pie[sd][1] as Vector3) + falta * 0.5))
		var f := sk.find_bone("foot_" + sd)
		sk.set_bone_global_pose(f, Transform3D(pie[sd][2], sk.get_bone_global_pose(f).origin))
