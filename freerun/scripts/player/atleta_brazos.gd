class_name AtletaBrazos
extends RefCounted
## Los brazos no atraviesan las piernas. Las piernas tienen aquí el grosor real del pantalón, medido en la malla. En cada
## fotograma en el aire el codo y la muñeca se apartan lo justo hacia su lado, sin cambiar el largo del brazo, y cuando el
## atleta va agrupado la mano rodea la espinilla por fuera, justo bajo la rodilla, en vez de quedar dentro de ella.

const HUESOS := ["thigh", "calf"]
## [desde, hasta (0..1 del hueso), radio, hacia atrás] en unidades del modelo
const GROSOR := {"thigh": [0.2, 1.0, 0.116, -0.008], "calf": [0.0, 0.92, 0.099, 0.037]}
const R_BRAZO := 0.062
const R_CODO := 0.056
const R_MUNECA := 0.040
const VUELTAS := 9
## Puntos de la mano que se comprueban uno a uno, con el grosor del dedo
const DEDOS := {"thumb_01_": 0.031, "hand_": 0.029, "ring_01_": 0.017, "middle_01_": 0.018, "index_01_": 0.024, "pinky_01_": 0.016, "thumb_02_": 0.014, "thumb_03_": 0.018, "index_02_": 0.013, "index_03_": 0.016,
	"middle_02_": 0.013, "middle_03_": 0.018, "ring_02_": 0.013, "ring_03_": 0.016, "pinky_02_": 0.011, "pinky_03_": 0.014}
const SUAVE := 26.0
const NUDILLOS := 0.103      # de la muñeca al nudillo del dedo corazón
const RODILLA := Vector3(0.06, 0.129, -0.035)      # muñeca al coger la rodilla: hacia el pie, hacia fuera, hacia delante

var agarre := 0.0            # cuánto pide el movimiento que se agarren las espinillas
var captura := false         # movimiento capturado: se agarra solo si las manos ya van a las espinillas
var coge_rodilla := 0.0           # 1 = coge la rodilla por delante, bajo la rótula (backflip); 0 = la espinilla por fuera
var cruzados := 0.0          # brazos cruzados al pecho (tirabuzón): si estorban las piernas, las manos suben hacia el pecho
var activo := false
var abre := false            # las rodillas suben entre los brazos (palm flip): codos y manos se abren antes hacia fuera
var _ab := 0.0
var peso := 0.0              # agarre aplicado (para cerrar los dedos)

var _sk: Skeleton3D
var _b := {}
var _largo := {}
var _corr := {"l": [Vector3.ZERO, Vector3.ZERO], "r": [Vector3.ZERO, Vector3.ZERO]}
var _w := {"l": 0.0, "r": 0.0}
var _vivo := 0.0
var rodilla := 0.0           # la que está en uso: no cambia de agarre con las manos puestas

func _init(sk: Skeleton3D) -> void:
	_sk = sk
	for n in ["spine_03", "pelvis", "neck_01"]:
		_b[n] = sk.find_bone(n)
	for l in ["l", "r"]:
		for n in ["thigh_", "calf_", "foot_", "upperarm_", "lowerarm_", "hand_", "middle_01_", "index_01_", "pinky_01_", "thumb_01_", "thumb_02_", "thumb_03_", "index_02_", "index_03_", "middle_02_", "middle_03_", "ring_01_", "ring_02_", "ring_03_", "pinky_02_", "pinky_03_"]:
			_b[n + l] = sk.find_bone(n + l)

func _capsulas() -> Array:
	var out := []
	for l in ["l", "r"]:
		for h in HUESOS:
			var g: Array = GROSOR[h]
			var t := _sk.get_bone_global_pose(_b[h + "_" + l])
			var fin := _sk.get_bone_global_pose(_b[("calf_" if h == "thigh" else "foot_") + l]).origin
			var atras := _sk.get_bone_global_pose(_b["calf_" + l]).basis.z.normalized() * float(g[3])
			out.append([t.origin.lerp(fin, g[0]) + atras, t.origin.lerp(fin, g[1]) + atras, g[2]])
	return out

func aplica(dt: float) -> void:
	if not activo and _vivo <= 0.0:
		return
	_vivo = 0.25 if activo else _vivo - dt
	if coge_rodilla > rodilla or maxf(_w.l, _w.r) <= 0.0:
		rodilla = coge_rodilla
	var caps := _capsulas()
	var caps0 := caps
	var pecho := _sk.get_bone_global_pose(_b["spine_03"])
	var eje := (_sk.get_bone_global_pose(_b["neck_01"]).origin - _sk.get_bone_global_pose(_b["pelvis"]).origin).normalized()
	var ancho := _sk.get_bone_global_pose(_b["upperarm_l"]).origin - _sk.get_bone_global_pose(_b["upperarm_r"]).origin
	ancho = (ancho - eje * ancho.dot(eje)).normalized()
	var frente := ancho.cross(eje)
	var gi := pecho.basis.orthonormalized().inverse()
	peso = 0.0
	_ab = move_toward(_ab, 1.0 if abre and activo else 0.0, dt * (16.0 if abre else 4.0))
	for l in ["l", "r"]:
		_sk.set_bone_pose_rotation(_b["thumb_01_" + l], _sk.get_bone_rest(_b["thumb_01_" + l]).basis.get_rotation_quaternion())
		var fuera := ancho * (1.0 if l == "l" else -1.0)
		if _ab > 0.0:                    # doblada del todo, la rodilla abulta más que la pierna estirada
			caps = caps0.map(func(c: Array) -> Array: return [c[0], c[1], float(c[2]) + 0.050 * _ab * (1.0 - 0.75 * smoothstep(0.0, 1.0, float(_w[l])))])
		var up := _sk.get_bone_global_pose(_b["upperarm_" + l])
		var s := up.origin
		var e0 := _sk.get_bone_global_pose(_b["lowerarm_" + l]).origin
		var w0 := _sk.get_bone_global_pose(_b["hand_" + l]).origin
		var a := s.distance_to(e0)
		var b := e0.distance_to(w0)
		var e := e0
		var w := w0
		# Agarre: la mano encima de la espinilla, justo bajo la rodilla, con los dedos cruzándola hacia dentro
		var ca := _sk.get_bone_global_pose(_b["calf_" + l])
		var pie := _sk.get_bone_global_pose(_b["foot_" + l]).origin
		var baja := (pie - ca.origin).normalized()
		var p_fuera := (ca.basis.x * (1.0 if l == "l" else -1.0)).normalized()
		var p_frente := -ca.basis.z.normalized()
		var asa := ca.origin + baja * 0.13 + p_fuera * 0.112 + p_frente * 0.055
		asa = asa.lerp(ca.origin + baja * RODILLA.x + p_fuera * RODILLA.y + p_frente * RODILLA.z, rodilla)
		var quiere := agarre
		if captura:
			quiere = 1.0 - smoothstep(0.16, 0.34, w0.distance_to(asa))
		quiere *= 1.0 - smoothstep(0.98, 1.12, s.distance_to(asa) / (a + b))
		if not activo:
			quiere = 0.0
		_w[l] = move_toward(_w[l], quiere, dt * 9.0)
		var q := smoothstep(0.0, 1.0, _w[l])
		peso = maxf(peso, q)
		if _ab > 0.0:
			e += fuera * 0.13 * _ab * (1.0 - q)
			w += fuera * 0.17 * _ab * (1.0 - q)
			e = s + (e - s).normalized() * a
			w = e + (w - e).normalized() * b
		if q > 0.0:
			var t := w.lerp(asa, q)
			var polo := (e0 - s).lerp((fuera * 0.75 - frente * 0.75).lerp(fuera * 0.55 - eje * 0.85 - frente * 0.5, rodilla), q)
			var r := _dobla(s, t, a, b, polo)
			e = r[0]
			w = r[1]
		var hacia := (-p_fuera * 0.95 + p_frente * 0.05 + baja * 0.2).lerp(p_frente * 0.8 - p_fuera * 0.55 + baja * 0.05, rodilla).normalized()
		var palma := (-p_frente * 0.93 - p_fuera * 0.3).lerp(-p_fuera * 0.85 - p_frente * 0.5, rodilla).normalized()
		# Sin tirones: el agarre y la corrección anterior entran y salen en unas centésimas...
		var co: Array = _corr[l]
		var m := 1.0 - exp(-SUAVE * dt)
		var bp := pecho.basis.orthonormalized()
		if dt > 0.0: e = s + (e0 + bp * (co[0] as Vector3).lerp(gi * (e - e0), m) - s).normalized() * a
		if dt > 0.0: w = e + (w0 + bp * (co[1] as Vector3).lerp(gi * (w - w0), m) - e).normalized() * b
		# ...y al final codo, muñeca y dedos se separan de muslos y espinillas lo que haga falta
		if activo or q > 0.0:
			var r1 := _separa(caps, l, s, e, w, a, b, fuera, fuera.lerp(eje * 0.8 - frente * 0.6, cruzados).normalized(), (eje * 0.8 - frente * 0.6).normalized())
			e = r1[0]
			w = r1[1]
		if e.distance_to(e0) > 0.0005 or w.distance_to(w0) > 0.0005 or q > 0.0:
			_pon(l, s, e, w)
			if q > 0.0:
				if rodilla > 0.0:
					var ab := _abraza(ca, baja, p_fuera, p_frente, w)
					hacia = hacia.lerp(ab[0], rodilla).normalized()
					palma = palma.lerp(ab[1], rodilla).normalized()
				_gira_mano(l, q, hacia, palma)
				if activo or q > 0.0:
					_amolda(caps, l, q)
		if activo or q > 0.0:
			for k in 12:
				var saca := _mano_dentro(caps, l, q > 0.9, lerpf(0.018, 0.036, rodilla) * (1.0 - q), fuera.lerp(eje * 0.8 - frente * 0.6, cruzados).lerp(p_frente * (1.0 - 0.7 * rodilla) + p_fuera * (0.35 + 0.65 * rodilla), q).normalized(), (eje * 0.8 - frente * 0.6).lerp(p_frente + p_fuera, q).normalized())
				if saca.length() < 0.001:
					break
				var mano := _sk.get_bone_global_pose(_b["hand_" + l]).basis
				var r2 := _separa(caps, l, s, e, w + saca, a, b, fuera, fuera.lerp(p_frente + p_fuera * 0.35, q).normalized(), fuera)
				e = r2[0]
				w = r2[1]
				_pon(l, s, e, w)
				_sk.set_bone_global_pose(_b["hand_" + l], Transform3D(mano, _sk.get_bone_global_pose(_b["hand_" + l]).origin))
			if q > 0.0:
				_amolda(caps, l, q)
			# Si algún dedo sigue dentro después de abrirse, sale la mano entera
			for k in (4 if q > 0.0 and rodilla > 0.0 else 0):
				var falta := _mano_dentro(caps, l, false, 0.012 * (1.0 - q), p_frente * 0.4 + p_fuera, p_frente + p_fuera)
				if falta.length() < 0.01:
					break
				var mano := _sk.get_bone_global_pose(_b["hand_" + l]).basis
				var r3 := _separa(caps, l, s, e, w + falta, a, b, fuera, p_frente * 0.5 + p_fuera, fuera)
				e = r3[0]
				w = r3[1]
				_pon(l, s, e, w)
				_sk.set_bone_global_pose(_b["hand_" + l], Transform3D(mano, _sk.get_bone_global_pose(_b["hand_" + l]).origin))
			if q > 0.0 and rodilla > 0.0:
				_amolda(caps, l, q, 0.0)      # y ya solo pueden abrirse
				_envuelve(caps, l, q * rodilla)
		if dt > 0.0:
			co[0] = gi * (e - e0)
			co[1] = gi * (w - w0)

## La mano rodea la rodilla desde donde haya quedado la muñeca (el muslo la aparta): nudillos sobre la pierna, por delante, y
## la palma contra ella. Devuelve hacia dónde apuntan los dedos y hacia dónde mira la palma.
func _abraza(ca: Transform3D, baja: Vector3, p_fuera: Vector3, p_frente: Vector3, w: Vector3) -> Array:
	var c := ca.origin - p_frente * float(GROSOR.calf[3])
	var v := w - c
	var x := v.dot(p_fuera)
	var y := v.dot(p_frente)
	var rw := maxf(Vector2(x, y).length(), 0.05)
	var r: float = float(GROSOR.calf[2]) + 0.03
	var d := acos(clampf((rw * rw + r * r - NUDILLOS * NUDILLOS) / (2.0 * rw * r), -1.0, 1.0))
	var a := atan2(y, x) + d
	var k := (p_fuera * cos(a) + p_frente * sin(a)) * r
	return [(k - p_fuera * x - p_frente * y + baja * 0.03).normalized(), -(p_fuera * cos(a - d * 0.15) + p_frente * sin(a - d * 0.15))]

## Hueco entre la palma y la pierna que agarra (la peor de las dos manos), para las pruebas.
func hueco() -> float:
	var caps := _capsulas()
	var peor := 0.0
	for l in ["l", "r"]:
		var p := (_sk.get_bone_global_pose(_b["middle_01_" + l]).origin + _sk.get_bone_global_pose(_b["pinky_01_" + l]).origin) * 0.5
		var d := INF
		for i in caps.size():
			if (i < 2) == (l == "l"):
				d = minf(d, p.distance_to(Geometry3D.get_closest_point_to_segment(p, caps[i][0], caps[i][1])) - float(caps[i][2]) - 0.022)
		peor = maxf(peor, d)
	return peor

## Mueve codo y muñeca, con el hombro fijo y el largo del brazo intacto, hasta que ningún tramo toca las piernas.
func _separa(caps: Array, l: String, s: Vector3, e: Vector3, w: Vector3, a: float, b: float, codo: Vector3, propia: Vector3, otra: Vector3) -> Array:
	for k in VUELTAS:
		var libre := true
		for i in caps.size():
			var c: Array = caps[i]
			var mia := (i < 2) == (l == "l")
			var h := _empuje(s.lerp(e, 0.3), e, R_BRAZO, R_CODO, c, codo)
			if h[0] != Vector3.ZERO:
				libre = false
				e += (h[0] as Vector3) / (0.35 + 0.65 * float(h[1]))
			h = _empuje(e, w, R_CODO, R_MUNECA, c, propia if mia else otra)
			if h[0] != Vector3.ZERO:
				libre = false
				var f: float = h[1]
				var m := (1.0 - f) * (1.0 - f) + f * f
				e += (h[0] as Vector3) * (1.0 - f) / m
				w += (h[0] as Vector3) * f / m
		e = s + (e - s).normalized() * a
		w = e + (w - e).normalized() * b
		if libre:
			break
	return [e, w]

## Punta del dedo, siguiendo la última falange (que va doblada respecto a la anterior).
func _yema(n: String, l: String) -> Vector3:
	var b3: int = _b[n + "_03_" + l]
	var t := _sk.get_bone_global_pose(b3)
	return t * (_sk.get_bone_rest(b3).origin * 0.9)

## Lo que hay que mover la mano entera para que ningún dedo quede dentro de una pierna.
func _mano_dentro(caps: Array, l: String, amoldada: bool, aire: float, propia: Vector3, otra: Vector3) -> Vector3:
	var peor := Vector3.ZERO
	for n in DEDOS:
		if amoldada and not (n.contains("_01_") or n in ["hand_", "thumb_02_"]):      # los dedos ya se han abierto lo justo ellos solos
			continue
		var p := _sk.get_bone_global_pose(_b[n + l]).origin
		if n.contains("_03_"):            # la yema, no la última articulación
			p = _yema(n.left(-4), l)
		for i in caps.size():
			var h := _empuje(p, p, DEDOS[n] + aire, DEDOS[n] + aire, caps[i], propia if (i < 2) == (l == "l") else otra)
			if (h[0] as Vector3).length() > peor.length():
				peor = h[0]
	return peor

## Codo y muñeca de un brazo de dos huesos que llega a t doblando hacia polo.
func _dobla(s: Vector3, t: Vector3, a: float, b: float, polo: Vector3) -> Array:
	var v := t - s
	var dir := v.normalized()
	var d := clampf(v.length(), absf(a - b) + 0.02, (a + b) * 0.995)
	var pn := (polo - dir * polo.dot(dir)).normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	return [s + dir * a * ca + pn * a * sqrt(1.0 - ca * ca), s + dir * d]

## Lo que hay que mover el segmento p-q para sacarlo de la cápsula, y en qué punto del segmento (0..1).
func _empuje(p: Vector3, q: Vector3, rp: float, rq: float, c: Array, fuera: Vector3) -> Array:
	var r := PackedVector3Array([p, Geometry3D.get_closest_point_to_segment(p, c[0], c[1])]) if p == q else Geometry3D.get_closest_points_between_segments(p, q, c[0], c[1])
	var f := clampf((r[0] - p).length() / maxf((q - p).length(), 0.001), 0.0, 1.0)
	var n := r[0] - r[1]
	var falta: float = float(c[2]) + lerpf(rp, rq, f) - n.length()
	if falta <= 0.0:
		return [Vector3.ZERO, f]
	# Muy dentro la dirección deja de ser fiable: manda el lado de ese brazo
	var ej: Vector3 = ((c[1] as Vector3) - (c[0] as Vector3)).normalized()
	var lado := (fuera - ej * fuera.dot(ej)).normalized()
	var hondo := clampf(falta / 0.09, 0.0, 1.0)
	var dir := (n.normalized() * (1.0 - hondo * 0.8) + lado * hondo).normalized()
	return [dir * falta, f]

func _pon(l: String, s: Vector3, e: Vector3, w: Vector3) -> void:
	var up := _sk.get_bone_global_pose(_b["upperarm_" + l])
	var el := _sk.get_bone_global_pose(_b["lowerarm_" + l]).origin
	_sk.set_bone_global_pose(_b["upperarm_" + l], Transform3D(Basis(Quaternion((el - s).normalized(), (e - s).normalized())) * up.basis, s))
	var lo := _sk.get_bone_global_pose(_b["lowerarm_" + l])
	var wr := _sk.get_bone_global_pose(_b["hand_" + l]).origin
	_sk.set_bone_global_pose(_b["lowerarm_" + l], Transform3D(Basis(Quaternion((wr - lo.origin).normalized(), (w - lo.origin).normalized())) * lo.basis, lo.origin))

## Cada dedo se abre o se cierra por su nudillo hasta que la yema descansa en la pierna, sin mover la mano.
func _amolda(caps: Array, l: String, q: float, cierra := 0.35) -> void:
	for n in ["index", "middle", "ring", "pinky", "thumb"]:
		for vez in 5:
			var b1 := _sk.get_bone_global_pose(_b[n + "_01_" + l])
			var b2 := _sk.get_bone_global_pose(_b[n + "_02_" + l]).origin
			var b3 := _sk.get_bone_global_pose(_b[n + "_03_" + l]).origin
			var menos := INF
			var gira := Quaternion.IDENTITY
			for p: Vector3 in [b2, b3, _yema(n, l)]:
				for i in caps.size():
					var c: Array = caps[i]
					var v := p - Geometry3D.get_closest_point_to_segment(p, c[0], c[1])
					var h := v.length() - float(c[2]) - 0.022
					if h < menos and (h < 0.0 or (i < 2) == (l == "l")):
						menos = h
						var d := p - b1.origin
						var eje := d.cross(v)
						if eje.length() > 0.00001:
							gira = Quaternion(eje.normalized(), clampf(-h / d.length(), -cierra * q, 0.8))      # abrirse para no entrar, siempre del todo
			_sk.set_bone_global_pose(_b[n + "_01_" + l], Transform3D(Basis(gira) * b1.basis, b1.origin))

## Los dedos se cierran sobre la rodilla, falange a falange y solo hacia la palma, y paran justo al tocar.
func _envuelve(caps: Array, l: String, q: float) -> void:
	var h := _sk.get_bone_global_pose(_b["hand_" + l]).basis
	var dm := _sk.get_bone_rest(_b["middle_01_" + l]).origin
	var pal := (h * dm.cross(_sk.get_bone_rest(_b["index_01_" + l]).origin - _sk.get_bone_rest(_b["pinky_01_" + l]).origin) * (1.0 if l == "l" else -1.0)).normalized()
	for n: String in ["index", "middle", "ring", "pinky"]:
		var i2: int = _b[n + "_02_" + l]
		var i3: int = _b[n + "_03_" + l]
		var d := _sk.get_bone_global_pose(i3).origin - _sk.get_bone_global_pose(i2).origin
		var eje := d.cross(pal).normalized()
		for k in 9:
			var a2 := _sk.get_bone_pose_rotation(i2)
			var a3 := _sk.get_bone_pose_rotation(i3)
			for i: int in [i2, i3]:
				var t := _sk.get_bone_global_pose(i)
				_sk.set_bone_global_pose(i, Transform3D(Basis(eje, 0.13 * q) * t.basis, t.origin))
			var toca := false
			for p: Vector3 in [_sk.get_bone_global_pose(i3).origin, _yema(n, l)]:
				for c: Array in caps:
					if p.distance_to(Geometry3D.get_closest_point_to_segment(p, c[0], c[1])) < float(c[2]) + 0.015:
						toca = true
			if toca:
				_sk.set_bone_pose_rotation(i2, a2)
				_sk.set_bone_pose_rotation(i3, a3)
				break

## La mano rodea la espinilla: dedos por delante y palma contra ella.
func _gira_mano(l: String, q: float, hacia: Vector3, palma: Vector3) -> void:
	var h := _sk.get_bone_global_pose(_b["hand_" + l])
	var dm := _sk.get_bone_rest(_b["middle_01_" + l]).origin
	var di := _sk.get_bone_rest(_b["index_01_" + l]).origin
	var dp := _sk.get_bone_rest(_b["pinky_01_" + l]).origin
	var f := (h.basis * dm).normalized()
	var pal := (h.basis * (dm.cross(di - dp) * (1.0 if l == "l" else -1.0)))
	pal = (pal - f * pal.dot(f)).normalized()
	var p2 := (palma - hacia * palma.dot(hacia)).normalized()
	var de := Basis(f, pal, f.cross(pal))
	var a := Basis(hacia, p2, hacia.cross(p2))
	var giro := Quaternion.IDENTITY.slerp((a * de.inverse()).get_rotation_quaternion(), q)
	_sk.set_bone_global_pose(_b["hand_" + l], Transform3D(Basis(giro) * h.basis, h.origin))
	# El pulgar se tumba junto a los demás dedos: apuntando a la palma separaba toda la mano de la pierna
	var t1 := _sk.get_bone_global_pose(_b["thumb_01_" + l])
	var d := _sk.get_bone_global_pose(_b["thumb_03_" + l]).origin - t1.origin
	var plano := (d - p2 * d.dot(p2)).normalized().lerp(hacia, 0.65 * rodilla)      # en la rodilla, pegado a los demás dedos
	_sk.set_bone_global_pose(_b["thumb_01_" + l], Transform3D(Basis(Quaternion.IDENTITY.slerp(Quaternion(d.normalized(), plano.normalized()), q)) * t1.basis, t1.origin))
