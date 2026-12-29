class_name AtletaMuro
extends RefCounted
## CORRER POR LA PARED (postura, sobre el esqueleto): cada zancada clava la puntera en el muro con la suela contra él, la cadera
## se separa y el tronco cae hacia fuera. Los brazos no bracean: la mano de ese lado va
## deslizándose por la pared (AtletaChoque.recibe) y el otro brazo se queda abierto y quieto, haciendo equilibrio.

const CADERA := 0.40                   # de la cadera a la pared
const BAJO := 0.62                     # lo que quedan los pies por debajo de la cadera
var h: HumanModel
var sk: Skeleton3D
var w := 0.0
var fase := 0.0
var _x := 0.0                          # metros corridos por el muro
var _largo := 1.1
var _plan := {}
var _desde := {}
var _n := Vector3.BACK
var _f := Vector3.FORWARD
var _primero := 0

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = h.skeleton

## `n` = normal del muro (cero si no corre por él); `toca` = un punto del muro; `vel` = velocidad.
func aplica(n: Vector3, toca: Vector3, vel: Vector3, dt: float) -> void:
	var si := n != Vector3.ZERO
	w = move_toward(w, 1.0 if si else 0.0, dt / (0.12 if si else 0.14))
	if w <= 0.0 or not si:
		if not si:
			_x = 0.0; _plan.clear(); _desde.clear()
			_primero = -1
		return                           # al soltarse manda ya la postura del aire
	_n = n
	var ll := vel - n * vel.dot(n)
	var v := maxf(Vector2(ll.x, ll.z).length(), 1.0)
	var g := sk.global_transform
	# subiendo recto no hay marcha hacia los lados: vale la que llevaba o, si acaba de llegar, hacia donde mira el cuerpo
	var fl := Vector3(ll.x, 0, ll.z)
	if fl.length() < 0.15:
		var lado := Vector3.UP.cross(n)
		fl = lado * (1.0 if lado.dot(_f if _f != Vector3.ZERO else g.basis.z) >= 0.0 else -1.0)
	_f = fl.normalized()
	if _primero < 0:                     # empieza con el pie que venga por delante
		_primero = 0 if (g * _o("foot_l") - g * _o("foot_r")).dot(_f) > 0.0 else 1
		_largo = clampf(v * 0.19, 0.7, 1.25)
	_x += v * dt
	var u := _x / _largo - 0.2
	fase = u + _primero
	var pel := g * _o("pelvis")
	h.choque._mueve(n * (CADERA - (pel - toca).dot(n)) * w + Vector3.UP * (0.03 - 0.045 * cos(TAU * (u - 0.05))) * w)
	pel = g * _o("pelvis")
	for sd in ["l", "r"]:
		var par := (0 if sd == "l" else 1) ^ _primero
		var a := floori((u + 0.24 - par) / 2.0) * 2 + par      # último apoyo de este pie
		var q := (u - (a - 0.24)) / 0.52
		var bola: Vector3
		var cab := 0.0
		if a >= 0 and q <= 1.0:
			if not _plan.has(a): _plan[a] = _sitio(a, u, pel, toca, vel, v)
			bola = _plan[a]
			cab = lerpf(0.35, 0.0, smoothstep(0.0, 0.3, q)) + 0.8 * smoothstep(0.45, 1.0, q)
			_desde[sd] = bola
		else:
			if not _desde.has(sd): _desde[sd] = g * _o("ball_" + sd)
			var va := _sitio(a + 2 if a >= 0 else par, u, pel, toca, vel, v)
			var t := clampf((q - 1.0) / (2.0 / 0.52 - 1.0), 0.0, 1.0) if a >= 0 else clampf(_x / _largo / maxf(par - 0.04, 0.1), 0.0, 1.0)
			bola = (_desde[sd] as Vector3).lerp(va, lerpf(t, smoothstep(0.0, 1.0, t), 0.5)) + (n * 0.13 + Vector3.UP * 0.12) * sin(PI * t)
			cab = lerpf(0.8, 0.1, smoothstep(0.0, 0.5, t)) + 0.25 * smoothstep(0.6, 1.0, t)
		AtletaEscalera.pisa(h, sd, bola, cab, _f, (n * 0.86 + Vector3.UP * 0.5).normalized(), w)
	_quieto()

## Pecho, hombros y brazo libre quietos: sólo corren las piernas.
func _quieto() -> void:
	var g := sk.global_transform
	var i := sk.find_bone("spine_03")
	var t := sk.get_bone_global_pose(i)
	var paso := TAU * (_x / _largo - 0.25)      # cede un poco hacia fuera al cargar cada pie y se estira al empujar
	var alto := (Vector3.UP + _n * (0.34 + 0.055 * cos(paso)) + _f * (0.16 + 0.05 * sin(paso)) + Vector3.UP.cross(_n) * 0.03 * cos(paso * 0.5)).normalized()      # de frente a la marcha y volcado hacia fuera
	var fr := (_f - alto * _f.dot(alto)).normalized()
	var recto := (g.basis.orthonormalized().inverse() * Basis(alto.cross(fr), alto, fr)).get_rotation_quaternion() * sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
	t.basis = Basis(t.basis.get_rotation_quaternion().slerp(recto, w)) * Basis.from_scale(t.basis.get_scale())
	sk.set_bone_global_pose(i, t)
	for sd in ["l", "r"]:
		var c := sk.find_bone("clavicle_" + sd)
		sk.set_bone_pose_rotation(c, sk.get_bone_pose_rotation(c).slerp(sk.get_bone_rest(c).basis.get_rotation_quaternion(), w))
	var sd := "l" if (g * _o("upperarm_l") - g * _o("upperarm_r")).dot(_n) > 0.0 else "r"      # el de fuera
	var hom := g * _o("upperarm_" + sd)
	var mano := hom + _n * 0.40 - Vector3.UP * 0.20 + _f * 0.12
	var codo := hom + _n * 0.22 - Vector3.UP * 0.22 - _f * 0.20
	var hb := g * _o("hand_" + sd)
	var ho := sk.find_bone("hand_" + sd)
	h.choque._ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, g.affine_inverse() * hb.lerp(mano, w), g.affine_inverse() * (g * _o("lowerarm_" + sd)).lerp(codo, w))
	sk.set_bone_pose_rotation(ho, sk.get_bone_pose_rotation(ho).slerp(sk.get_bone_rest(ho).basis.get_rotation_quaternion(), w))

func _sitio(k: int, u: float, pel: Vector3, toca: Vector3, vel: Vector3, v: float) -> Vector3:
	var d := (k - u) * _largo
	var p := pel + _f * d + Vector3.UP * (vel.y * d / v - BAJO)
	return p - _n * ((p - toca).dot(_n) - 0.012)

func _o(b: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(b)).origin
