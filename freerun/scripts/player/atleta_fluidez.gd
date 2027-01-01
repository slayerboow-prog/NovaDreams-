class_name AtletaFluidez
extends RefCounted
## NADA CAMBIA DE POSTURA DE GOLPE: arrancar, saltar, agarrarse, girar o caer rodando enlazan posturas muy distintas. Cuando
## una articulación pega un salto que no traía (ni ella ni su velocidad), el cuerpo sigue un instante con el movimiento que
## llevaba y se incorpora al nuevo en una curva suave. Mientras no hay saltos no toca nada: ni retrasa ni ablanda el movimiento.

const TIEMPO := 0.17                   # s en incorporarse al movimiento nuevo
const SALTO := 21.0                    # rad/s de cambio de velocidad en un solo paso que un cuerpo no hace
const MAS := 1.9                       # rad: lo más que se queda atrás una articulación
const HUESOS := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r",
	"upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

## Cada brazo y cada pierna van enteros: si la rodilla salta, cadera y tobillo la acompañan (sueltos, el pie daría un latigazo)
const CADENA := ["t", "l", "r", "pl", "pr"]

var sk: Skeleton3D
var _grupo: Array[String] = []
var prisa := 1.0                       # al flexionar para un mortal las piernas llegan antes: retrasadas, los pies se hundían y no se veía la flexión
var saltos := 0                        # cuántos ha suavizado (pruebas)
var _b := PackedInt32Array()
var _q1: Array[Quaternion] = []        # lo que pedía la postura en el paso anterior
var _v1: Array[Quaternion] = []        # y lo que giraba por paso
var _sal: Array[Quaternion] = []       # lo que se dibujó
var _vel: Array[Quaternion] = []       # lo que giraba por paso lo dibujado
var _des: Array[Quaternion] = []       # lo que falta para llegar a la postura
var _t := PackedFloat32Array()
var _n := 0
var _jug := Vector3.ZERO

func _init(s: Skeleton3D) -> void:
	sk = s
	for n: String in HUESOS:
		var i := sk.find_bone(n)
		if i < 0: continue
		_b.append(i)
		_grupo.append("t" if n[-2] != "_" else ("p" if n.begins_with("t") or n.begins_with("calf") or n.begins_with("f") else "") + n[-1])
		_q1.append(Quaternion.IDENTITY); _v1.append(Quaternion.IDENTITY); _sal.append(Quaternion.IDENTITY); _vel.append(Quaternion.IDENTITY); _des.append(Quaternion.IDENTITY)
		_t.append(TIEMPO)

## `libre` = da vueltas en el aire o cae: ahí el cuerpo gira así de rápido de verdad y no se toca.
## `fijas` = cadenas apoyadas en algo (mano en un agarre, pie clavado): ahí manda el apoyo, no se retrasan.
func aplica(jug: Vector3, libre: bool, dt: float, fijas := {}) -> void:
	if dt <= 0.0: return
	if dt > 0.1 or jug.distance_to(_jug) > 1.2: _n = 0
	_jug = jug
	var g := sk.global_basis.get_rotation_quaternion()
	var pa := sk.get_bone_parent(_b[0])          # la cadera cuelga de un hueso raíz girado: sin él, un cambio de rumbo del jugador parecía un salto del cuerpo
	if pa >= 0: g = g * sk.get_bone_global_pose(pa).basis.get_rotation_quaternion()
	var n := _b.size()
	var salta := PackedInt32Array(); salta.resize(CADENA.size())
	for k in n:
		var q := sk.get_bone_pose_rotation(_b[k]).normalized()
		if k == 0: q = g * q                       # la cadera, en el mundo: el cuerpo puede cambiar de rumbo por debajo
		var pide := _corto(q * _q1[k].inverse())
		if _n >= 2 and not libre and pide.get_angle() > 0.16 and _corto(pide * _v1[k].inverse()).get_angle() > SALTO * dt:
			if not fijas.has(_grupo[k]): salta[CADENA.find(_grupo[k])] = 1        # cambia de golpe la velocidad y además recorre un buen trozo en un paso
		_v1[k] = pide if _n >= 1 else Quaternion.IDENTITY
		_q1[k] = q
	for k in n:
		var q := _q1[k]
		var s := q
		if _n >= 2 and not libre:
			if salta[CADENA.find(_grupo[k])] == 1:
				var d := _corto(Quaternion.IDENTITY.slerp(_vel[k], 0.9) * _sal[k] * q.inverse())
				var a := d.get_angle()
				if a > MAS: d = Quaternion.IDENTITY.slerp(d, MAS / a)
				_des[k] = d; _t[k] = 0.0; saltos += 1
			if _t[k] < TIEMPO:
				s = (Quaternion.IDENTITY.slerp(_des[k], 1.0 - smoothstep(0.0, TIEMPO, _t[k])) * q).normalized()
				_t[k] += dt * (3.0 if fijas.has(_grupo[k]) else prisa)
				sk.set_bone_pose_rotation(_b[k], g.inverse() * s if k == 0 else s)
		else:
			_t[k] = TIEMPO
		if _n >= 1: _vel[k] = _corto(s * _sal[k].inverse())
		_sal[k] = s
	_n = mini(_n + 1, 2)

func _corto(q: Quaternion) -> Quaternion:
	return (-q if q.w < 0.0 else q).normalized()
