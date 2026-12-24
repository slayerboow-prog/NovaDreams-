class_name AtletaTrepa
extends RefCounted
## SUBIR CORRIENDO UNA PARED DE FRENTE (postura, sobre el esqueleto): dos o tres zancadas con la puntera clavada en el muro,
## la cadera separada para que la pierna empuje, y las manos que buscan arriba, una detrás de otra, apoyando la palma.

const CADERA := 0.44                   # de la cadera a la pared
const PASO := 0.40                     # lo que sube el cuerpo en cada apoyo
const PISA := 0.46                     # a qué distancia por debajo de la cadera se clava el pie
const ALTO := 0.92                     # a qué altura sobre la cadera se apoya cada mano
const BRAZADA := 0.50                  # lo que sube el cuerpo por cada apoyo de una mano
var h: HumanModel
var sk: Skeleton3D
var w := 0.0
var _y := 0.0
var _plan := {}
var _desde := {}
var _primero := 0

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = h.skeleton

func _o(b: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(b)).origin

func aplica(n: Vector3, toca: Vector3, dt: float) -> void:
	var si := n != Vector3.ZERO
	w = move_toward(w, 1.0 if si else 0.0, dt / 0.06)
	if not si:
		_plan.clear(); _desde.clear();
		_y = -INF
		return
	var g := sk.global_transform
	var pel := g * _o("pelvis")
	if _y == -INF:
		_y = pel.y
		_primero = 0 if (g * _o("foot_l")).y > (g * _o("foot_r")).y else 1      # empieza la pierna que viene alta
	h.choque._mueve(n * (CADERA - (pel - toca).dot(n)) * w)
	pel = g * _o("pelvis")
	var u := (pel.y - _y) / PASO
	var der := (-n).cross(Vector3.UP).normalized()
	for sd in ["l", "r"]:
		var par := (0 if sd == "l" else 1) ^ _primero
		var a := floori((u + 0.15 - par) / 2.0) * 2 + par
		var q := (u + 0.15 - a) / 1.15       # 0 clava · 1 suelta
		var lado := der * (0.10 if sd == "r" else -0.10)
		var bola: Vector3
		var cab := 0.35
		if a >= 0 and q <= 1.0:
			if not _plan.has(a): _plan[a] = _sitio(pel, toca, n, 0.0) + lado
			bola = _plan[a]
			cab = lerpf(0.30, 0.75, smoothstep(0.2, 1.0, q))
			_desde[sd] = bola
		else:
			if not _desde.has(sd): _desde[sd] = g * _o("ball_" + sd)
			var t := clampf((q - 1.0) / (2.0 / 1.15 - 1.0), 0.0, 1.0) if a >= 0 else clampf(u / 0.85, 0.0, 1.0)
			bola = (_desde[sd] as Vector3).lerp(_sitio(pel, toca, n, 0.0) + lado, smoothstep(0.0, 1.0, t)) + n * 0.12 * sin(PI * t)
		AtletaEscalera.pisa(h, sd, bola, cab, Vector3.UP, n, w)
	# manos: apoya, el cuerpo sube, suelta y vuelve a buscar arriba
	var inv := g.affine_inverse()
	for sd in ["r", "l"]:
		var c := maxf(pel.y - _y, 0.0) / BRAZADA + (0.0 if sd == "r" else 0.5)
		var k := floorf(c)
		var t := smoothstep(0.62, 1.0, c - k)
		var p := toca + der * (0.19 if sd == "r" else -0.19)
		p.y = _y + (k + t - (0.0 if sd == "r" else 0.5)) * BRAZADA + ALTO - 0.09
		p += n * (0.030 + 0.09 * sin(PI * t))
		var hi := sk.find_bone("hand_" + sd)
		var hb := h._mano_plana(sk.get_bone_global_pose(hi).basis, sd, (inv.basis * Vector3.UP).normalized(), (inv.basis * -n).normalized(), w)
		var de := g * _o("hand_" + sd)
		var codo := (g * _o("upperarm_" + sd)).lerp(p, 0.5) + Vector3.DOWN * 0.25 + der * (0.16 if sd == "r" else -0.16) + n * 0.08
		h.choque._ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, inv * de.lerp(p, w), inv * (g * _o("lowerarm_" + sd)).lerp(codo, w))
		sk.set_bone_global_pose(hi, Transform3D(hb, sk.get_bone_global_pose(hi).origin))
		h.choque._extiende(sd, inv.basis * n, w, 0.0, 0.3 + 0.7 * sin(PI * t))

func _sitio(pel: Vector3, toca: Vector3, n: Vector3, mas: float) -> Vector3:
	var p := pel - Vector3.UP * (PISA + mas)
	return p - n * ((p - toca).dot(n) - 0.012)
