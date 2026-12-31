class_name GestosCine
extends SkeletonModifier3D
## La interpretación de un actor en una escena de película, encima de la postura que ya traiga: se vuelve hacia quien le
## habla (cintura, pecho y cuello), mueve las manos al hablar, asiente al escuchar, cambia el peso de pierna y puede señalar.
## Solo existe mientras dura la escena: fuera de ella el cuerpo es el de siempre.

var habla := 0.0            # 0..1: está hablando (lo pone el director)
var gira := 0.0             # hacia dónde se vuelve, en radianes (positivo, a su izquierda)
var mano := 0               # con qué gesticula: 0 derecha · 1 izquierda · 2 las dos
var escucha := 0.0          # 0..1: atiende a quien habla
var senala: Variant = null  # punto (en el mundo) que señala con el brazo
var toca: Variant = null    # punto (en el mundo) adonde lleva el puño cerrado: para chocarlo con el de otro
var fase := 0.0             # para que dos actores no se muevan a la vez
var vigor := 1.0            # su manera de ser: cuánto abre los gestos…
var ritmo := 1.0            # …y a qué velocidad los hace
var postura := ""           # lo que hace con las manos cuando no gesticula: "" · "cintura" · "cara" (pensativo)
var niega := 0.0            # 0..1: mueve la cabeza diciendo que no
var _p := 0.0
var _pc := 0.0
var _h := 0.0
var _g := 0.0
var _e := 0.0
var _s := 0.0
var _tc := 0.0
var _t := 0.0
var _b := {}
var _toca_en := Vector3.ZERO

func _huesos(sk: Skeleton3D) -> bool:
	if not _b.is_empty():
		return _b.ok
	_b = {"ok": true}
	for l: String in ["l", "r"]:
		for d: String in ["index", "middle", "ring", "pinky", "thumb"]:
			for k in 3:
				var nd := "%s_0%d_%s" % [d, k + 1, l]
				_b[nd] = sk.find_bone(nd)
	for n: String in ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r", "clavicle_l", "clavicle_r", "foot_l", "ball_l", "pelvis"]:
		_b[n] = sk.find_bone(n)
		if int(_b[n]) < 0:
			_b.ok = false
	return _b.ok

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not _huesos(sk):
		return
	var dt := get_process_delta_time()
	_t += dt
	_h = lerpf(_h, habla, 1.0 - exp(-dt * 5.0))
	_g = lerpf(_g, gira, 1.0 - exp(-dt * 3.2))
	_e = lerpf(_e, escucha, 1.0 - exp(-dt * 3.0))
	_s = lerpf(_s, 1.0 if senala != null else 0.0, 1.0 - exp(-dt * 4.0))
	_tc = lerpf(_tc, 1.0 if toca != null else 0.0, 1.0 - exp(-dt * (11.0 if toca != null else 5.0)))
	# los ejes del cuerpo, sacados de la postura: a su derecha, arriba y al frente
	var hd := sk.get_bone_global_pose(int(_b.upperarm_r)).origin
	var hi := sk.get_bone_global_pose(int(_b.upperarm_l)).origin
	var der := hd - hi
	der.y = 0.0
	if der.length() < 0.01:
		return
	der = der.normalized()
	var fr := sk.get_bone_global_pose(int(_b.ball_l)).origin - sk.get_bone_global_pose(int(_b.foot_l)).origin
	fr.y = 0.0
	var frente := Vector3.UP.cross(der)
	if fr.length() > 0.01 and frente.dot(fr) < 0.0:
		frente = -frente
	var t := _t * ritmo + fase
	_p = lerpf(_p, 1.0 if postura == "cintura" and habla < 0.5 else 0.0, 1.0 - exp(-dt * 2.6))
	_pc = lerpf(_pc, 1.0 if postura == "cara" else 0.0, 1.0 - exp(-dt * 2.6))
	var pelvis := sk.get_bone_global_pose(int(_b.pelvis)).origin
	var cabeza := sk.get_bone_global_pose(int(_b.Head)).origin
	# el peso cambia de pierna y el pecho respira: nadie se queda clavado
	_gira(sk, "spine_01", frente, 0.022 * sin(t * 0.55) + 0.012 * sin(t * 1.3))
	_gira(sk, "spine_02", der, 0.018 * sin(t * 0.9 + 1.0) - 0.05 * _h)
	# se vuelve hacia el otro: un poco cada tramo de la espalda, y el cuello
	for q: Array in [["spine_01", 0.16], ["spine_02", 0.18], ["spine_03", 0.22], ["neck_01", 0.2], ["Head", 0.3]]:
		_gira(sk, String(q[0]), Vector3.UP, _g * float(q[1]))
	# escuchando asiente de vez en cuando; hablando, la cabeza acompaña un poco más
	var asiente := maxf(0.0, sin(t * 2.6)) * maxf(0.0, sin(t * 0.37 + 0.8)) * 0.10 * _e
	_gira(sk, "Head", der, asiente + 0.03 * _h * sin(t * 3.1))
	_gira(sk, "Head", frente, 0.04 * _e * sin(t * 0.5 + 2.0))
	_gira(sk, "Head", Vector3.UP, niega * 0.16 * sin(_t * 7.0))
	_levanta(sk, frente)
	# respira: los hombros suben y bajan apenas
	for lado: String in ["r", "l"]:
		_gira(sk, "clavicle_" + lado, frente, (0.018 * sin(t * 1.25) + 0.03 * _h) * (1.0 if lado == "l" else -1.0))
	# las manos: al hablar suben delante del cuerpo y marcan lo que dice
	var hombros := hd.distance_to(hi)
	for lado: String in ["r", "l"]:
		var sg := 1.0 if lado == "r" else -1.0
		var usa := mano == 2 or (mano == 0 and lado == "r") or (mano == 1 and lado == "l")
		var w := _h * (1.0 if usa else 0.28) * clampf(vigor, 0.5, 1.2)
		var hom := sk.get_bone_global_pose(int(_b["upperarm_" + lado])).origin
		var k := t * (2.3 if lado == "r" else 2.05) + (0.0 if lado == "r" else 1.4)
		var golpe := sin(k) * 0.5 + sin(k * 2.3 + 0.7) * 0.25
		var meta := hom + frente * hombros * (0.72 + 0.16 * golpe * vigor) + Vector3.UP * hombros * (-0.62 + 0.24 * vigor * sin(k * 0.6) + 0.10 * golpe) + der * sg * hombros * (0.10 + 0.22 * vigor * sin(k * 0.43 + 1.0))
		var polo := -Vector3.UP * 0.8 + der * sg * 0.7 - frente * 0.3
		if senala != null and usa:
			var a := (sk.global_transform.affine_inverse() * (senala as Vector3)) - hom
			meta = meta.lerp(hom + a.normalized() * hombros * 4.0, _s)        # más lejos de lo que llega: el brazo, estirado
			w = maxf(w, _s)
		if (toca != null or _tc > 0.01) and usa:
			if toca != null:
				_toca_en = sk.global_transform.affine_inverse() * (toca as Vector3)
			meta = meta.lerp(_toca_en, _tc)                                   # el puño va justo a ese punto
			polo = polo.lerp(-Vector3.UP * 1.0 + der * sg * 0.5, _tc)
			w = maxf(w, _tc)
		# las manos en la cintura mientras escucha; o una mano a la barbilla, pensando
		if _p > 0.01 and _s < 0.5:
			var cint := pelvis + der * sg * hombros * 0.52 + Vector3.UP * hombros * 0.22 + frente * hombros * 0.10
			meta = meta.lerp(cint, _p * (1.0 - w))
			polo = polo.lerp(der * sg * 1.0 - frente * 0.9, _p)
			w = maxf(w, _p * 0.95)
		_brazo(sk, lado, meta, w, polo)
		_dedos(sk, lado, w, senala != null and usa, _tc if usa else 0.0)

func _gira(sk: Skeleton3D, hueso: String, eje: Vector3, ang: float) -> void:
	if absf(ang) < 0.0005:
		return
	var i := int(_b[hueso])
	var g := sk.get_bone_global_pose(i)
	g.basis = Basis(eje.normalized(), ang) * g.basis
	sk.set_bone_global_pose(i, g)

## El brazo lleva la mano a `meta` (hombro, codo y muñeca), mezclado `w` con la postura que traía
func _brazo(sk: Skeleton3D, lado: String, meta: Vector3, w: float, polo: Vector3) -> void:
	if w < 0.01:
		return
	var iu := int(_b["upperarm_" + lado])
	var il := int(_b["lowerarm_" + lado])
	var ih := int(_b["hand_" + lado])
	var gu := sk.get_bone_global_pose(iu)
	var hom := gu.origin
	var codo := sk.get_bone_global_pose(il).origin
	var mun := sk.get_bone_global_pose(ih).origin
	var l1 := hom.distance_to(codo)
	var l2 := codo.distance_to(mun)
	if l1 < 0.01 or l2 < 0.01:
		return
	var d := meta - hom
	var largo := clampf(d.length(), 0.05, (l1 + l2) * 0.985)
	d = d.normalized()
	var ca := clampf((l1 * l1 + largo * largo - l2 * l2) / (2.0 * l1 * largo), -1.0, 1.0)
	var lat := polo - d * polo.dot(d)
	lat = lat.normalized() if lat.length() > 0.001 else Vector3.DOWN
	var codo2 := hom + d * (l1 * ca) + lat * (l1 * sqrt(1.0 - ca * ca))
	var mun2 := hom + d * largo
	var q1 := Quaternion().slerp(Quaternion((codo - hom).normalized(), (codo2 - hom).normalized()), w)
	gu.basis = Basis(q1) * gu.basis
	sk.set_bone_global_pose(iu, gu)
	var gl := sk.get_bone_global_pose(il)
	var mun3 := sk.get_bone_global_pose(ih).origin
	var q2 := Quaternion().slerp(Quaternion((mun3 - gl.origin).normalized(), (mun2 - gl.origin).normalized()), w)
	gl.basis = Basis(q2) * gl.basis
	sk.set_bone_global_pose(il, gl)

## Los dedos: sueltos y un poco recogidos en reposo, abiertos al gesticular; al señalar, el índice recto y los demás cerrados
func _dedos(sk: Skeleton3D, lado: String, abre: float, apunta: bool, puno := 0.0) -> void:
	var i1 := int(_b["index_01_" + lado])
	var p1 := int(_b["pinky_01_" + lado])
	var pg := int(_b["thumb_02_" + lado])
	if i1 < 0 or p1 < 0 or pg < 0:
		return
	var nudillos := sk.get_bone_global_pose(p1).origin - sk.get_bone_global_pose(i1).origin
	if nudillos.length() < 0.001:
		return
	nudillos = nudillos.normalized()
	# hacia dónde se cierran: hacia el pulgar
	var i2 := int(_b["index_02_" + lado])
	var dedo := sk.get_bone_global_pose(i2).origin - sk.get_bone_global_pose(i1).origin
	var palma := sk.get_bone_global_pose(pg).origin - sk.get_bone_global_pose(i1).origin
	var sentido := 1.0 if dedo.rotated(nudillos, 0.3).dot(palma) > dedo.rotated(nudillos, -0.3).dot(palma) else -1.0
	var n := 0
	for d: String in ["index", "middle", "ring", "pinky"]:
		n += 1
		var cierra := lerpf(0.26, 0.07 + 0.05 * sin(_t * 2.1 + n), clampf(abre, 0.0, 1.0)) + 0.03 * n
		if apunta:
			cierra = lerpf(cierra, 0.02 if d == "index" else 0.45, _s)
		cierra = lerpf(cierra, 0.52, puno)                                   # el puño, cerrado
		for k in 3:
			var ib := int(_b["%s_0%d_%s" % [d, k + 1, lado]])
			if ib < 0:
				continue
			var g := sk.get_bone_global_pose(ib)
			g.basis = Basis(nudillos, sentido * cierra * (0.8 if k == 0 else 1.0)) * g.basis
			sk.set_bone_global_pose(ib, g)

## Si la cabeza viene agachada (la postura de reposo la trae así), la levanta hasta mirar casi al frente
func _levanta(sk: Skeleton3D, frente: Vector3) -> void:
	var i := int(_b.Head)
	var g := sk.get_bone_global_pose(i)
	var mira := (g.basis * sk.get_bone_global_rest(i).basis.inverse()) * frente
	if mira.length() < 0.01:
		return
	mira = mira.normalized()
	var baja := asin(clampf(-mira.y, -1.0, 1.0))
	if baja < 0.10:
		return
	var llano := Vector3(mira.x, 0.0, mira.z)
	if llano.length() < 0.05:
		llano = frente
	var meta := (llano.normalized() * cos(0.05) + Vector3.DOWN * sin(0.05)).normalized()
	g.basis = Basis(Quaternion(mira, meta)) * g.basis
	sk.set_bone_global_pose(i, g)
