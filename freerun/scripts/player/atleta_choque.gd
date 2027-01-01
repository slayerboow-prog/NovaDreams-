class_name AtletaChoque
extends RefCounted
## NADA ATRAVIESA NADA. Último paso de la pose: con el contorno real de la malla (AtletaContorno) busca qué
## partes han quedado dentro de un muro, un escalón o un borde, y las saca por la cara por la que entraron.
## Primero se aparta el cuerpo entero (tronco, cabeza, rodillas) y después cada brazo y cada pierna se recolocan
## con su articulación, con la palma abierta sobre la superficie. No toca la física ni la cápsula.

const PIEL := 0.004                    # aire que se deja
const SUELA := 0.008                   # lo que se aplasta la suela en lo que pisa
const CUERPO := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r", "hombro1_l", "hombro1_r", "hombro2_l", "hombro2_r", "upperarm_l", "upperarm_r", "thigh_l", "thigh_r", "calf_l", "calf_r"]
const DEDOS := ["thumb_01_", "thumb_02_", "thumb_03_", "index_01_", "index_02_", "index_03_", "middle_01_", "middle_02_", "middle_03_", "ring_01_", "ring_02_", "ring_03_", "pinky_01_", "pinky_02_", "pinky_03_"]
const APARTA_MAX := 0.4
const PELO := 0.035

var sk: Skeleton3D
var h: HumanModel
var excluye: Array[RID] = []
var centro := Vector3.ZERO             # punto del cuerpo que seguro está fuera (centro de la cápsula)
var suelo := -INF                      # lo que quede por debajo es lo que pisa: ahí la suela puede hundirse un pelo
var manos := Vector2.ZERO              # manos agarradas o apoyadas (izq, der): no se van con el cuerpo
var agarra := false                    # colgado: la mano cierra sobre el borde, no se abre
var activo := true
var pasa := false                      # pasando un obstáculo: el tronco libra por arriba y las piernas se apañan solas
## Llega a una pared sin pulsar nada: {"n": normal, "l"/"r": dónde apoya cada palma (o falta), "sep": lo que hay que apartar el cuerpo}
var recibe := {}
var _rec := {"l": 0.0, "r": 0.0}       # peso de cada mano en la pared
var _rec_p := {}                       # lado -> punto donde ha plantado la palma
var _rec_n := Vector3.BACK
## La mano no cae plana: primero tocan las yemas, luego se apoyan los dedos y al final se asienta la palma (0..1).
var _asienta := {"l": 0.0, "r": 0.0}
var _llega := {"l": false, "r": false}
const YEMAS := 0.32                    # rad que la palma mira a la pared cuando sólo tocan las yemas
var _desliza := Vector3.ZERO           # hacia dónde corre mientras la mano roza una pared de lado
var _rec_w := 0.0                      # inclinación del tronco

var _cajas := []                       # [inversa, base, medios]
var _caras := []                       # convexos y cilindros: [base, inversa, forma, planos]
var _guarda := {}
var _raros := false                    # hay formas que no son cajas: se miran con rayos
var _aparta := Vector3.ZERO
var _sube := Vector3.ZERO
var _codo := {}                        # lado -> hacia dónde se apartó el codo en el fotograma anterior
var _giro_codo := {}                   # lado -> hacia dónde apuntaba el codo (mundo)
var _emp := {}                         # extremidad -> empujón del fotograma anterior (mundo)
var _plano := {}                       # lado -> [peso, normal]
var _pts := {}                         # hueso -> [índice, puntos]
var _q := PhysicsShapeQueryParameters3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = modelo.skeleton
	for b in AtletaContorno.PUNTOS:
		var i := sk.find_bone(b)
		if i < 0: continue
		_pts[b] = [i, AtletaContorno.PUNTOS[b]]
		if b == "Head":                  # el pelo abulta más que el cráneo
			var ps: Array = AtletaContorno.PUNTOS[b]
			var c := Vector3.ZERO
			for v: Vector3 in ps: c += v / ps.size()
			_pts[b] = [i, ps.map(func(v: Vector3): return v + (v - c).normalized() * PELO)]
	# el canto de un peldaño puede colarse entre dos puntos del contorno: espinilla y suela llevan también puntos intermedios
	for q in [["calf_", "foot_"], ["foot_", "ball_"]]:
		for sd in ["l", "r"]:
			var b: String = q[0] + sd
			if not _pts.has(b): continue
			var eje: Vector3 = sk.get_bone_rest(sk.find_bone(q[1] + sd)).origin.normalized()
			if q[0] == "foot_": eje = (sk.get_bone_global_rest(sk.find_bone(b)).basis.inverse() * Vector3.BACK).normalized()      # la suela, no el hueso
			var ps: Array = Array(_pts[b][1])
			var todos := ps.duplicate()
			if q[0] == "foot_" and _pts.has("ball_" + sd):      # la suela sigue hasta la puntera
				for v: Vector3 in _pts["ball_" + sd][1]: todos.append(sk.get_bone_rest(sk.find_bone("ball_" + sd)) * v)
			var mas := []
			for i in ps.size():
				var cerca := INF
				var con := Vector3.ZERO
				for u: Vector3 in todos:      # el vecino que tiene delante, siguiendo el hueso
					var r: Vector3 = u - ps[i]
					var av := r.dot(eje)
					if av > 0.05 and av > r.length() * 0.9 and r.length() < cerca: cerca = r.length(); con = u
				if cerca < INF:
					for k in range(1, ceili(cerca / 0.045)): mas.append((ps[i] as Vector3).lerp(con, k / float(ceili(cerca / 0.045))))
			_pts[b] = [_pts[b][0], ps + mas]
	for b in _pts:                       # esfera que encierra los puntos de cada hueso: si no llega a un sólido, ni se miran
		var ps: Array = _pts[b][1]
		var caja := AABB(ps[0], Vector3.ZERO)
		for v: Vector3 in ps: caja = caja.expand(v)
		var ce := caja.get_center()
		var ra := 0.0
		for v: Vector3 in ps: ra = maxf(ra, v.distance_to(ce))
		_pts[b] = [_pts[b][0], PackedVector3Array(ps), ce, ra]
	var e := SphereShape3D.new()
	e.radius = 1.35
	_q.shape = e
	_q.collision_mask = 1
	_rq.collision_mask = 1

func aplica(dt: float) -> void:
	if not activo or not sk.is_inside_tree():
		return
	_space = sk.get_world_3d().direct_space_state
	_mira()
	if _cajas.is_empty() and _caras.is_empty() and not _raros and recibe.is_empty() and _rec_w <= 0.0:
		if h.inercia: h.inercia.aplica(h.jugador, h.en_vuelta, h.pisando, dt)
		_aparta = Vector3.ZERO; _sube = Vector3.ZERO; _emp.clear(); _plano.clear()
		return
	var g := sk.global_transform
	var antes := {}
	for sd in ["l", "r"]: antes[sd] = g * _o("hand_" + sd)
	if h.inercia == null: h.inercia = AtletaInercia.new(h)
	h.inercia.aplica(h.jugador, h.en_vuelta, h.pisando, dt)
	_apoya_pared(dt)                     # primero se inclina; después se comprueba que nada entra
	_cuerpo(dt)
	# si una pierna no llega a librar el borde por sí sola, sube el cuerpo lo que falte
	var falta := Vector3.ZERO
	for sd in ["l", "r"]:
		var q := _pierna(sd, dt)
		if q.length() > falta.length(): falta = q
	_sube = _sube.move_toward(Vector3.ZERO, 0.8 * dt)
	if falta.length() > 0.006 or _sube.length() > 0.001:
		_sube = (_sube + falta).limit_length(0.25)
		_mueve(_sube)
		for vez in 3:
			falta = Vector3.ZERO
			for sd in ["l", "r"]:
				var q := _pierna(sd, 0.0)
				if q.length() > falta.length(): falta = q
			if falta.length() < 0.006: break
			_sube = (_sube + falta).limit_length(0.3)
			_mueve(falta)
	# si al librar la pared se han movido las piernas, los brazos vuelven a apartarse de ellas
	if h.brazos and ((_emp.fl as Vector3).length() > 0.01 or (_emp.fr as Vector3).length() > 0.01) and maxf(manos.x, manos.y) < 0.4 and maxf(_rec.l, _rec.r) <= 0.0:
		h.brazos.aplica(0.0)
	var faltan := 0.0
	for sd in ["l", "r"]:
		var w := manos.x if sd == "l" else manos.y
		var q := _brazo(sd, dt, (antes[sd] as Vector3) - g * _o("hand_" + sd) if w > 0.4 else Vector3.ZERO)
		if q.y > faltan: faltan = q.y
	# girando ya en el aire, la mano que acaba de soltar la pared no cruza por las piernas que se encogen
	if h.brazos and h.en_vuelta and recibe.is_empty() and maxf(_rec.l, _rec.r) > 0.0:
		h.brazos.aplica(0.0)
	if faltan > 0.006:                   # el brazo ya no da más de sí: sube el cuerpo entero
		_sube = (_sube + Vector3.UP * faltan).limit_length(0.25)
		_mueve(Vector3.UP * faltan)
		for sd in ["l", "r"]:
			_pierna(sd, 0.0)
			_brazo(sd, 0.0, Vector3.DOWN * faltan if (manos.x if sd == "l" else manos.y) > 0.4 else Vector3.ZERO)

## Sólidos que hay alrededor.
func _mira() -> void:
	_cajas.clear()
	_caras.clear()
	_raros = false
	_q.transform = Transform3D(Basis(), sk.global_transform * _o("pelvis"))     # la cadera de verdad: saltando obstáculos el cuerpo va lejos de la cápsula
	_q.exclude = excluye
	_rq.exclude = excluye
	for r in _space.intersect_shape(_q, 24):
		var c := r.collider as CollisionObject3D
		if c == null: continue
		var ow := c.shape_find_owner(int(r.shape))
		var forma: Shape3D = null
		for i in c.shape_owner_get_shape_count(ow):
			if c.shape_owner_get_shape_index(ow, i) == int(r.shape): forma = c.shape_owner_get_shape(ow, i)
		if forma is BoxShape3D:
			var t := c.global_transform * c.shape_owner_get_transform(ow)
			var m: Vector3 = (forma as BoxShape3D).size * 0.5 * t.basis.get_scale()
			t.basis = t.basis.orthonormalized()
			var piso: bool = t.origin.y + absf(t.basis.x.y) * m.x + absf(t.basis.y.y) * m.y + absf(t.basis.z.y) * m.z <= suelo + 0.03
			_cajas.append([t.affine_inverse(), t.basis, m, (0.008 if h.escalera and h.escalera.w > 0.0 else SUELA) if piso else 0.0])
		elif forma is CylinderShape3D or forma is ConvexPolygonShape3D:
			var t2 := c.global_transform * c.shape_owner_get_transform(ow)
			var pls := _planos(forma)
			if pls.is_empty(): _raros = true
			else:
				var es := t2.basis.get_scale()
				_caras.append([t2, t2.affine_inverse(), forma, pls, minf(es.x, minf(es.y, es.z))])
		else:
			_raros = true

## Caras de una forma convexa (o de un cilindro: tapa y 16 lados): [normal, distancia]. Se calculan una vez.
func _planos(f: Shape3D) -> Array:
	if _guarda.has(f): return _guarda[f]
	var out := []
	if f is CylinderShape3D:
		out = [Plane(Vector3.UP, f.height * 0.5), Plane(Vector3.DOWN, f.height * 0.5)]
		for i in 16: out.append(Plane(Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0), f.radius))
	else:
		var v: PackedVector3Array = (f as ConvexPolygonShape3D).points
		if v.size() > 26: _raros = true
		else:
			for i in v.size():
				for j in range(i + 1, v.size()):
					for k in range(j + 1, v.size()):
						var pl := Plane(v[i], v[j], v[k])
						if pl.normal.length() < 0.5: continue
						var mas := 0
						var menos := 0
						for q in v:
							var dq := pl.distance_to(q)
							if dq > 0.001: mas += 1
							elif dq < -0.001: menos += 1
						if mas > 0 and menos > 0: continue
						if mas > 0: pl = -pl
						var ya := false
						for o: Plane in out:
							if o.is_equal_approx(pl): ya = true
						if not ya: out.append(pl)
	_guarda[f] = out
	return out

func _saca_caras(caras: Array, p: Vector3, ref: Vector3, solo_lados: bool) -> Vector3:
	var peor := Vector3.ZERO
	for c in caras:
		var l: Vector3 = (c[1] as Transform3D) * p
		var lr: Vector3 = (c[1] as Transform3D) * ref
		var mejor := INF
		var sale := Vector3.ZERO
		for pl: Plane in c[3]:
			var d := -pl.distance_to(l)
			if d <= 0.0:
				mejor = INF
				sale = Vector3.ZERO
				break
			var n := ((c[0] as Transform3D).basis * pl.normal).normalized()
			if n.y < -0.5 or (solo_lados and n.y > 0.5): continue
			var pena := d + (1.0 if pl.distance_to(lr) < 0.02 else 0.0)
			if n.y > 0.5: d = maxf(d - SUELA, 0.0)
			if pena < mejor:
				mejor = pena
				sale = n * (d + PIEL) if d > 0.0 else Vector3.ZERO
		if sale.length() > peor.length(): peor = sale
	return peor

## Lo que hay que mover `p` para sacarlo del todo (cero si está fuera). `ref` = de dónde viene la extremidad.
func _saca(cajas: Array, caras: Array, p: Vector3, ref: Vector3, solo_lados := false) -> Vector3:
	var peor := _saca_caras(caras, p, ref, solo_lados) if not caras.is_empty() else Vector3.ZERO
	for c in cajas:
		if solo_lados and float(c[3]) > 0.0: continue      # el suelo no aparta de lado: una rodilla apoyada deslizaba el cuerpo 40 cm
		var l: Vector3 = (c[0] as Transform3D) * p
		var m: Vector3 = c[2]
		if absf(l.x) >= m.x or absf(l.y) >= m.y or absf(l.z) >= m.z: continue
		var lr: Vector3 = (c[0] as Transform3D) * ref
		var mejor := INF
		var sale := Vector3.ZERO
		for k in 3:
			var eje: Vector3 = (c[1] as Basis)[k]
			for s in [1.0, -1.0]:
				var n: Vector3 = eje * s
				if n.y < -0.5 or (solo_lados and n.y > 0.5): continue
				var d: float = m[k] - s * l[k]
				if lr[k] * s < m[k] - 0.02: d += 1.0            # por ahí no ha entrado: sólo si no hay otra
				if n.y > 0.5: d = maxf(d - float(c[3]), 0.0)
				if d < mejor:
					mejor = d
					sale = n * (fmod(d, 1.0) + PIEL) if float(c[3]) == 0.0 or n.y <= 0.5 or d > 0.0 else Vector3.ZERO
		if sale.length() > peor.length(): peor = sale
	return peor

func _rayo(p: Vector3, ref: Vector3, solo_lados := false) -> Vector3:
	if not _raros: return Vector3.ZERO
	_rq.from = ref
	_rq.to = p
	var r := _space.intersect_ray(_rq)
	if r.is_empty(): return Vector3.ZERO
	var n: Vector3 = r.normal
	if n.y < -0.5 or (solo_lados and n.y > 0.5) or float(r.position.y) <= suelo + 0.03 and n.y > 0.5: return Vector3.ZERO
	return n * (maxf(((r.position as Vector3) - p).dot(n), 0.0) + PIEL)

func _o(b: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(b)).origin

## El empujón más grande que pide un grupo de huesos.
func _peor(huesos: Array, ref: Vector3, mas := Vector3.ZERO, solo_lados := false) -> Vector3:
	var g := sk.global_transform
	var esc := g.basis.get_scale().y * 1.35      # margen de sobra para los huesos engrosados
	var out := Vector3.ZERO
	for b in huesos:
		if not _pts.has(b): continue
		var t: Transform3D = g * sk.get_bone_global_pose(_pts[b][0])
		var ce: Vector3 = t * (_pts[b][2] as Vector3) + mas
		var ra: float = float(_pts[b][3]) * esc + 0.001
		var cajas := []
		for c in _cajas:
			var l: Vector3 = (c[0] as Transform3D) * ce
			var m: Vector3 = c[2]
			if absf(l.x) < m.x + ra and absf(l.y) < m.y + ra and absf(l.z) < m.z + ra: cajas.append(c)
		var caras := []
		for c in _caras:
			var l: Vector3 = (c[1] as Transform3D) * ce
			var rl: float = ra / maxf(float(c[4]), 0.001)
			var llega := true
			for pl: Plane in c[3]:
				if pl.distance_to(l) >= rl:
					llega = false
					break
			if llega: caras.append(c)
		if not cajas.is_empty() or not caras.is_empty():
			for v: Vector3 in _pts[b][1]:
				var e := _saca(cajas, caras, t * v + mas, ref, solo_lados)
				if e.length_squared() > out.length_squared(): out = e
		if _raros:
			var e2 := _rayo(t * (_pts[b][1] as PackedVector3Array)[0] + mas, ref, solo_lados)
			if e2.length_squared() > out.length_squared(): out = e2
	return out

func _cuerpo(dt: float) -> void:
	var d := _aparta
	if recibe.is_empty(): d = d.move_toward(Vector3.ZERO, 0.9 * dt)
	else:
		var nr: Vector3 = recibe.n
		var sep: float = recibe.sep
		var va := d.dot(nr)
		d = d.move_toward(nr * va, 0.9 * dt) + nr * (move_toward(va, sep, 12.0 * dt) - va)
	for i in 4:
		var e := _peor(CUERPO.slice(0, 14) if pasa else CUERPO, centro, d, not pasa)
		if e == Vector3.ZERO: break
		d += e
	_aparta = d.limit_length(APARTA_MAX)
	if _aparta.length() > 0.0005:
		_mueve(_aparta)

func _mueve(v: Vector3) -> void:
	var pi := sk.find_bone("pelvis")
	var t := sk.get_bone_global_pose(pi)
	t.origin += sk.global_transform.affine_inverse().basis * v
	sk.set_bone_global_pose(pi, t)

## Cuánto tiene que abrirse cada mano (izquierda, derecha) porque apoya plana en algo.
func abre() -> Vector2:
	return Vector2(maxf(_rec.l, (_plano.get("l", [0.0]) as Array)[0]), maxf(_rec.r, (_plano.get("r", [0.0]) as Array)[0]))

## Recibe la pared con las palmas: el tronco se inclina un poco hacia ella y los brazos lo sostienen.
func _apoya_pared(dt: float) -> void:
	for sd in ["l", "r"]:
		var si := recibe.has(sd) and (manos.x if sd == "l" else manos.y) < 0.4
		if si:
			_rec_n = recibe.n
			if recibe.has("desliza"): _rec_p[sd] = recibe[sd]      # la palma va rozando, no se planta
			elif _rec[sd] < 0.75 or not _rec_p.has(sd) or (_rec_p[sd] as Vector3).distance_to(recibe[sd]) > 0.22: 
				_rec_p[sd] = recibe[sd] if not _rec_p.has(sd) or _rec[sd] < 0.05 else (_rec_p[sd] as Vector3).move_toward(recibe[sd], 3.0 * dt)
		_rec[sd] = move_toward(float(_rec[sd]), 1.0 if si else 0.0, dt * (10.0 if si else 3.5))
	if not recibe.is_empty(): _desliza = recibe.get("desliza", Vector3.ZERO)
	_brazo_libre(dt)
	_rec_w = move_toward(_rec_w, float(recibe.get("inclina", 0.0)), dt * 3.0)
	if _rec_w > 0.001:
		var inv := sk.global_transform.basis.orthonormalized().inverse()
		var eje := (inv * Vector3.UP.cross(-_rec_n)).normalized()
		for q in [["spine_01", 0.17], ["neck_01", -0.12]]:
			var i := sk.find_bone(q[0])
			var t := sk.get_bone_global_pose(i)
			t.basis = Basis(eje, float(q[1]) * _rec_w) * t.basis
			sk.set_bone_global_pose(i, t)

## Mano que roza: dedos juntos hacia delante y pulgar recogido (sin salirse del plano de la pared).
func _junta(sd: String, n: Vector3, dd: Vector3, w: float, abierta := 0.0) -> void:
	# ángulo con el dedo corazón: mano normal y mano estirada
	var pulgar := 1.0
	for f in [["thumb_01_", 0.42, 0.82], ["middle_01_", 0.0, 0.0], ["index_01_", 0.05, 0.14], ["ring_01_", -0.03, -0.03], ["pinky_01_", -0.08, -0.19]]:
		var i := sk.find_bone(String(f[0]) + sd)
		var t := sk.get_bone_global_pose(i)
		var v := sk.get_bone_global_pose(sk.find_bone(String(f[0]).left(-3) + "03_" + sd)).origin - t.origin
		v = (v - n * v.dot(n)).normalized()
		var a := dd.signed_angle_to(v, n)
		if f[0] == "thumb_01_": pulgar = signf(a)
		t.basis = Basis(n, (pulgar * lerpf(f[1], f[2], abierta) - a) * w) * t.basis
		sk.set_bone_global_pose(i, t)

## Con una mano en la pared, el otro brazo equilibra: el hombro no se va hacia atrás más de lo que da (unos 45°).
var _libre := {"l": 0.0, "r": 0.0}
func _brazo_libre(dt: float) -> void:
	for sd in ["l", "r"]:
		var otro := "r" if sd == "l" else "l"
		_libre[sd] = move_toward(float(_libre[sd]), 1.0 if recibe.has("desliza") and recibe.has(otro) else 0.0, dt * 6.0)
		if float(_libre[sd]) <= 0.0 or (h.muro and h.muro.w > 0.3): continue      # por la pared lo coloca AtletaMuro
		var g := sk.global_transform
		var v := (g * _o("lowerarm_" + sd) - g * _o("upperarm_" + sd)).normalized()
		var atras := -v.dot(_desliza)
		var pasa := asin(clampf(atras, -1.0, 1.0)) - 0.62
		if pasa <= 0.0: continue
		var eje := v.cross(_desliza + Vector3.DOWN * 0.8)
		if eje.length() < 0.01: continue
		var i := sk.find_bone("upperarm_" + sd)
		var t := sk.get_bone_global_pose(i)
		t.basis = Basis((g.basis.orthonormalized().inverse() * eje).normalized(), pasa * 0.85 * float(_libre[sd])) * t.basis
		sk.set_bone_global_pose(i, t)

## Cuánto se ha metido un brazo en las piernas al apartarse de una pared (se corrige hacia fuera).
func _en_pierna(sd: String) -> float:
	var ma := _o("hand_" + sd)
	var pts := [ma, _o("middle_02_" + sd), _o("lowerarm_" + sd).lerp(ma, 0.6)]
	var esc := sk.global_transform.basis.get_scale().y
	var peor := 0.0
	for l in ["l", "r"]:
		for t in [["thigh_", "calf_", 0.085], ["calf_", "foot_", 0.065]]:
			var a := _o(t[0] + l)
			var b := _o(t[1] + l)
			for p: Vector3 in pts:
				peor = maxf(peor, float(t[2]) + 0.045 - p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) * esc)
	return peor

## Mano plana en una superficie: el pulgar y los dedos se tumban sobre ella en vez de clavarse (`n` = normal, espacio del esqueleto).
## Dedos sobre la pared: nunca doblados hacia atrás. Con `flex` = 1 sólo tocan las yemas (dedos en arco, nudillos hacia fuera) y
## con 0 van planos. `palma` = lo que la palma mira todavía a la pared.
const ARCO := [0.34, 0.46, 0.26]       # flexión de cada articulación al llegar (nudillo, media, punta)
const POSA := [0.17, 0.21, 0.09]       # y ya apoyada: base de la palma y yemas en la pared, nudillos levantados
const CUENCO := 0.10                   # rad que se levantan los nudillos con la mano apoyada
func _arco(k: int, flex: float) -> float:
	return lerpf(POSA[k], ARCO[k], flex)

func _extiende(sd: String, n: Vector3, w: float, palma := 0.0, flex := 0.0) -> void:
	n = n.normalized()
	for f in ["index_", "middle_", "ring_", "pinky_"]:
		var mira := palma
		for k in 3:
			mira += _arco(k, flex)
			var i := sk.find_bone("%s0%d_%s" % [f, k + 1, sd])
			var t := sk.get_bone_global_pose(i)
			var v: Vector3
			if k < 2: v = sk.get_bone_global_pose(sk.find_bone("%s0%d_%s" % [f, k + 2, sd])).origin - t.origin
			else:
				var ri := sk.get_bone_global_rest(i)
				v = t.basis.orthonormalized() * (ri.basis.orthonormalized().inverse() * (ri.origin - sk.get_bone_global_rest(sk.find_bone("%s02_%s" % [f, sd])).origin))
			var eje := v.cross(n)
			if eje.length() < 0.0001: continue
			var a := asin(clampf(v.normalized().dot(n), -1.0, 1.0))      # negativo: apunta hacia dentro
			t.basis = Basis(eje.normalized(), clampf(0.02 - mira - a, -1.2, 1.2) * w) * t.basis
			sk.set_bone_global_pose(i, t)
	for f in ["thumb_01_", "thumb_02_"]:       # el pulgar tampoco se queda en el aire
		var i := sk.find_bone(f + sd)
		var t := sk.get_bone_global_pose(i)
		var v := sk.get_bone_global_pose(sk.find_bone("thumb_03_" + sd)).origin - t.origin
		var a := asin(clampf(v.normalized().dot(n), -1.0, 1.0))
		var quiere := (0.08 if f == "thumb_01_" else -0.06) - 0.5 * flex
		var eje := v.cross(n)
		if (a < quiere or f == "thumb_01_") and eje.length() > 0.001:
			t.basis = Basis(eje.normalized(), clampf(quiere - a, -0.8, 0.8) * w) * t.basis
			sk.set_bone_global_pose(i, t)

func _brazo(sd: String, dt: float, vuelve: Vector3) -> Vector3:
	var g := sk.global_transform
	var inv := g.affine_inverse()
	var hi := sk.find_bone("hand_" + sd)
	var hb := sk.get_bone_global_pose(hi).basis
	var mano := ["hand_" + sd]
	for f in DEDOS: mano.append(f + sd)
	var ref := centro
	var d: Vector3 = (_emp.get("h" + sd, Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, (2.5 if h.calma <= 0.0 else 0.35) * dt)
	var pl: Array = _plano.get(sd, [0.0, Vector3.UP])
	var rw := smoothstep(0.0, 1.0, float(_rec[sd]))
	if rw > 0.0:                         # la muñeca va a donde deja la palma plana en el punto elegido
		var arriba := (Vector3.UP - _rec_n * Vector3.UP.dot(_rec_n)).normalized()
		var lado := arriba.cross(_rec_n) * (1.0 if sd == "l" else -1.0)
		var dd := (arriba + lado * -0.15).normalized()
		if _desliza != Vector3.ZERO: dd = (arriba * 0.22 + _desliza).normalized()      # los dedos siguen la línea del antebrazo
		var vivo: bool = recibe.has(sd)
		_asienta[sd] = move_toward(float(_asienta[sd]), 1.0 if vivo and _llega[sd] else 0.0, dt * ((3.6 if _desliza == Vector3.ZERO else 5.0) if vivo else 7.0))
		var ap: float = _asienta[sd]
		var a_palma := lerpf(YEMAS, -CUENCO, smoothstep(0.0, 0.85, ap))
		var flex := (1.0 - smoothstep(0.1, 1.0, ap)) * (1.0 + 0.5 * (1.0 - rw))      # viene curvada y se abre al acercarse; al irse, lo último que suelta son las yemas
		var d_palma := dd * cos(a_palma) - _rec_n * sin(a_palma)
		var dedo := Vector3.ZERO             # del nudillo a la yema, con los dedos en arco
		var mira := a_palma
		for k in 3:
			mira += _arco(k, flex)
			dedo += (dd * cos(mira) - _rec_n * sin(mira)) * [0.040, 0.026, 0.024][k]
		hb = h._mano_plana(hb, sd, (inv.basis * d_palma).normalized(), (inv.basis * -(_rec_n * cos(a_palma) + dd * sin(a_palma))).normalized(), rw)
		sk.set_bone_global_pose(hi, Transform3D(hb, sk.get_bone_global_pose(hi).origin))
		_extiende(sd, inv.basis * _rec_n, rw, a_palma, flex)
		_junta(sd, (inv.basis * _rec_n).normalized(), (inv.basis * dd).normalized(), rw, 0.0 if _desliza != Vector3.ZERO else 1.0)
		var muñeca := (_rec_p[sd] as Vector3) + dd * 0.10 - dedo - d_palma * 0.09 + _rec_n * 0.020      # las yemas no se mueven del sitio mientras baja la palma
		if _desliza != Vector3.ZERO:      # codo por detrás del cuerpo: la muñeca queda a la altura del costado, apenas por delante del hombro
			var r := muñeca - g * _o("upperarm_" + sd)
			var mu: float = h.muro.w if h.muro else 0.0      # corriendo por la pared, la mano algo más adelantada y alta
			muñeca += _desliza * (lerpf(0.09, 0.17, mu) - r.dot(_desliza)) + arriba * (lerpf(-0.17, -0.06, mu) - r.dot(arriba))
		vuelve = vuelve.lerp(muñeca - g * _o("hand_" + sd), rw)
	var toca := _peor(mano, ref, vuelve) if rw < 0.3 else Vector3.ZERO
	# palma abierta contra la superficie: los dedos dejan de apuntar hacia dentro
	var quiere := 0.0
	if toca != Vector3.ZERO and not agarra:
		pl[1] = (pl[1] as Vector3).lerp(toca.normalized(), 0.35).normalized() if pl[0] > 0.05 and (pl[1] as Vector3).dot(toca) > -0.5 * toca.length() else toca.normalized()
		quiere = smoothstep(0.02, 0.10, toca.length())
	pl[0] = move_toward(float(pl[0]), quiere, dt * (14.0 if quiere > float(pl[0]) else 5.0))
	_plano[sd] = pl
	if float(pl[0]) > 0.01 and rw < 0.3:
		var n: Vector3 = pl[1]
		var dedos := (g.basis * (hb * sk.get_bone_rest(sk.find_bone("middle_01_" + sd)).origin)).normalized()
		var tang := dedos - n * dedos.dot(n)
		if absf(n.y) < 0.5: tang = tang * 0.5 + Vector3.UP * 0.9
		tang -= n * tang.dot(n)
		if tang.length() < 0.02: tang = n.cross(fuera_mano(sd))
		tang = tang.normalized()
		hb = h._mano_plana(hb, sd, (inv.basis * tang).normalized(), (inv.basis * -n).normalized(), float(pl[0]))
	var codo: Vector3 = (_codo.get(sd, Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, 0.6 * dt) if h.calma > 0.0 else Vector3.ZERO
	var suelto: bool = rw <= 0.0 and (manos.x if sd == "l" else manos.y) < 0.4 and (h.brazos == null or h.brazos.peso <= 0.0) and not agarra and maxf((_emp.fl as Vector3).length(), (_emp.fr as Vector3).length()) > 0.005
	var fuera_h := (g * _o("upperarm_" + sd) - g * _o("upperarm_" + ("r" if sd == "l" else "l"))).normalized()
	var base := g * _o("hand_" + sd) + vuelve
	var el0 := g * _o("lowerarm_" + sd) + vuelve * 0.5      # si la mano se queda plantada, el codo conserva su plano
	if rw > 0.0:                         # codos abajo y algo abiertos, nunca pegados al cuerpo
		var hom := g * _o("upperarm_" + sd)
		var fuera := Vector3.UP.cross(_rec_n) * (-1.0 if sd == "l" else 1.0)
		if _desliza != Vector3.ZERO: fuera = -_desliza * 3.2 - _rec_n * 0.3 + Vector3.UP * 0.4      # rozando de lado: el codo queda detrás del cuerpo, casi a la altura de la mano
		el0 = el0.lerp(hom.lerp(base, 0.5) + (Vector3.DOWN * 0.8 + fuera * 0.55) * 0.3, rw)
	var movido := codo != Vector3.ZERO or vuelve.length() > 0.002 or float(pl[0]) > 0.01 or d.length() > 0.001
	if not movido and toca == Vector3.ZERO and _peor(["lowerarm_" + sd], ref) == Vector3.ZERO and (not suelto or _en_pierna(sd) < 0.01):
		_emp["h" + sd] = Vector3.ZERO
		return Vector3.ZERO
	var e := Vector3.ZERO
	for i in 8:
		_ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, inv * (base + d), inv * (el0 + codo))
		sk.set_bone_global_pose(hi, Transform3D(hb, sk.get_bone_global_pose(hi).origin))
		e = _peor(mano, ref)
		var c := _peor(["lowerarm_" + sd, "upperarm_" + sd], ref)
		if c.length() < 0.008: c = Vector3.ZERO
		if suelto: e += fuera_h * _en_pierna(sd)
		if e == Vector3.ZERO and c == Vector3.ZERO: break
		d += e
		codo += c * 2.0
		codo -= fuera_h * minf(codo.dot(fuera_h), 0.0)      # el codo se aparta hacia fuera o hacia arriba, nunca hacia el pecho
		if e == Vector3.ZERO: d += c * (0.5 if i < 4 else 1.0)
	_emp["h" + sd] = d.limit_length(0.6)
	_codo[sd] = codo.limit_length(0.5)
	if rw > 0.0: _llega[sd] = rw > 0.9 and (g * _o("hand_" + sd)).distance_to(base) < 0.035
	return e

## En una caída el codo no salta de un lado a otro del brazo: gira alrededor de la línea hombro–mano a velocidad humana.
## La mano no se mueve de donde está.
const GIRO_CODO := 7.0                 # rad/s
var _giro_va := {}                     # lo que giraba cada codo en el paso anterior: frena antes de volver, no rebota
func calma_codos(dt: float) -> void:
	if h.calma <= 0.0:
		_giro_codo.clear()
		_giro_va.clear()
		return
	var g := sk.global_transform
	var inv := g.affine_inverse()
	for sd in ["l", "r"]:
		var hom := g * _o("upperarm_" + sd)
		var man := g * _o("hand_" + sd)
		var eje := (man - hom).normalized()
		var v := g * _o("lowerarm_" + sd) - hom
		v -= eje * v.dot(eje)
		if v.length() < 0.01: continue
		var dir := v.normalized()
		if _giro_codo.has(sd) and dt > 0.0:
			var ant: Vector3 = _giro_codo[sd]
			ant -= eje * ant.dot(eje)
			if ant.length() > 0.2:
				ant = ant.normalized()
				var a := ant.signed_angle_to(dir, eje)
				var tope := GIRO_CODO * dt
				var va: float = _giro_va.get(sd, 0.0)
				var b := move_toward(va, clampf(a * 0.5, -tope, tope), 3.0 * dt)
				_giro_va[sd] = b
				if absf(a - b) > 0.0001:
					dir = ant.rotated(eje, b)
					var hb := sk.get_bone_global_pose(sk.find_bone("hand_" + sd)).basis
					_ik("upperarm_" + sd, "lowerarm_" + sd, "hand_" + sd, inv * man, inv * (hom + eje * 0.1 + dir * 0.3))
					var hi := sk.find_bone("hand_" + sd)
					sk.set_bone_global_pose(hi, Transform3D(hb, sk.get_bone_global_pose(hi).origin))
		_giro_codo[sd] = dir

## Devuelve lo que no ha podido sacar.
var posada := ""                     # pierna arrodillada en el suelo: ya está donde debe, y plegada del todo el suelo la haría girar
func _pierna(sd: String, dt: float) -> Vector3:
	if sd == posada:
		_emp["f" + sd] = Vector3.ZERO
		return Vector3.ZERO
	var g := sk.global_transform
	var inv := g.affine_inverse()
	var fi := sk.find_bone("foot_" + sd)
	var fb := sk.get_bone_global_pose(fi).basis
	var pie := ["foot_" + sd, "ball_" + sd]
	var d: Vector3 = (_emp.get("f" + sd, Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, 2.0 * dt)
	var base := g * _o("foot_" + sd)
	var ro0 := g * _o("calf_" + sd)
	var rod := Vector3.ZERO
	var c := Vector3.ZERO
	if d.length() < 0.001 and _peor(pie, centro) == Vector3.ZERO and _peor(["calf_" + sd], centro) == Vector3.ZERO:
		_emp["f" + sd] = Vector3.ZERO
		return Vector3.ZERO
	var e := Vector3.ZERO
	for i in 8:
		_ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, inv * (base + d), inv * (ro0 + rod))
		sk.set_bone_global_pose(fi, Transform3D(fb, sk.get_bone_global_pose(fi).origin))
		e = _peor(pie, centro)
		c = _peor(["calf_" + sd, "thigh_" + sd], centro)
		if e == Vector3.ZERO and c == Vector3.ZERO: break
		d += e if i < 4 else Vector3.UP * e.length() * 1.3      # encajado entre dos caras (canto y contrahuella): sale hacia arriba
		rod += c
		if e == Vector3.ZERO: d += c * 0.5
	_emp["f" + sd] = d.limit_length(0.6)
	return e if e != Vector3.ZERO or c.length() < 0.012 else c      # tampoco la espinilla

## Dos huesos: `a` y `b` giran lo justo para que `c` llegue a `t`, con la articulación hacia `codo` (espacio del esqueleto).
## Del hombro contrario al de este lado (para apoyar la mano cuando los dedos caen justo en la normal).
func fuera_mano(sd: String) -> Vector3:
	var v := sk.global_transform.basis * (_o("upperarm_" + sd) - _o("upperarm_" + ("r" if sd == "l" else "l")))
	return v.normalized()

func _ik(a: String, b: String, c: String, t: Vector3, codo: Vector3) -> void:
	var ai := sk.find_bone(a)
	var bi := sk.find_bone(b)
	var ci := sk.find_bone(c)
	var ta := sk.get_bone_global_pose(ai)
	var pb := sk.get_bone_global_pose(bi).origin
	var pc := sk.get_bone_global_pose(ci).origin
	var la := ta.origin.distance_to(pb)
	var lb := pb.distance_to(pc)
	var v := t - ta.origin
	if v.length() < 0.02 or la < 0.01 or lb < 0.01: return
	var dir := v.normalized()
	var l := clampf(v.length(), absf(la - lb) + 0.02, (la + lb) * 0.998)
	var pn := codo - ta.origin
	pn -= dir * pn.dot(dir)
	if pn.length() < 0.003:
		pn = pb - ta.origin
		pn -= dir * pn.dot(dir)
	if pn.length() < 0.0005: return
	pn = pn.normalized()
	var ca := clampf((la * la + l * l - lb * lb) / (2.0 * la * l), -1.0, 1.0)
	var nb := ta.origin + dir * la * ca + pn * la * sqrt(1.0 - ca * ca)
	sk.set_bone_global_pose(ai, Transform3D(Basis(Quaternion((pb - ta.origin).normalized(), (nb - ta.origin).normalized())) * ta.basis, ta.origin))
	var tb := sk.get_bone_global_pose(bi)
	var pc2 := sk.get_bone_global_pose(ci).origin
	sk.set_bone_global_pose(bi, Transform3D(Basis(Quaternion((pc2 - tb.origin).normalized(), (ta.origin + dir * l - tb.origin).normalized())) * tb.basis, tb.origin))
