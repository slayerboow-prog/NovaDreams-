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
const DEDOS := {"middle_01_": 0.022, "index_01_": 0.02, "pinky_01_": 0.02, "thumb_02_": 0.017, "thumb_03_": 0.022, "index_02_": 0.016, "index_03_": 0.02,
	"middle_02_": 0.016, "middle_03_": 0.022, "ring_02_": 0.016, "pinky_02_": 0.014, "pinky_03_": 0.018}
const SUAVE := 26.0

var agarre := 0.0            # cuánto pide el movimiento que se agarren las espinillas
var captura := false         # movimiento capturado: se agarra solo si las manos ya van a las espinillas
var cruzados := 0.0          # brazos cruzados al pecho (tirabuzón): si estorban las piernas, las manos suben hacia el pecho
var activo := false
var peso := 0.0              # agarre aplicado (para cerrar los dedos)

var _sk: Skeleton3D
var _b := {}
var _largo := {}
var _corr := {"l": [Vector3.ZERO, Vector3.ZERO], "r": [Vector3.ZERO, Vector3.ZERO]}
var _w := {"l": 0.0, "r": 0.0}
var _vivo := 0.0

func _init(sk: Skeleton3D) -> void:
	_sk = sk
	for n in ["spine_03", "pelvis", "neck_01"]:
		_b[n] = sk.find_bone(n)
	for l in ["l", "r"]:
		for n in ["thigh_", "calf_", "foot_", "upperarm_", "lowerarm_", "hand_", "middle_01_", "index_01_", "pinky_01_", "thumb_02_", "thumb_03_", "index_02_", "index_03_", "middle_02_", "middle_03_", "ring_02_", "pinky_02_", "pinky_03_"]:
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
	var caps := _capsulas()
	var pecho := _sk.get_bone_global_pose(_b["spine_03"])
	var eje := (_sk.get_bone_global_pose(_b["neck_01"]).origin - _sk.get_bone_global_pose(_b["pelvis"]).origin).normalized()
	var ancho := _sk.get_bone_global_pose(_b["upperarm_l"]).origin - _sk.get_bone_global_pose(_b["upperarm_r"]).origin
	ancho = (ancho - eje * ancho.dot(eje)).normalized()
	var frente := ancho.cross(eje)
	var gi := pecho.basis.orthonormalized().inverse()
	peso = 0.0
	for l in ["l", "r"]:
		var fuera := ancho * (1.0 if l == "l" else -1.0)
		var up := _sk.get_bone_global_pose(_b["upperarm_" + l])
		var s := up.origin
		var e0 := _sk.get_bone_global_pose(_b["lowerarm_" + l]).origin
		var w0 := _sk.get_bone_global_pose(_b["hand_" + l]).origin
		var a := s.distance_to(e0)
		var b := e0.distance_to(w0)
		var e := e0
		var w := w0
		# Agarre: la muñeca al costado de la espinilla, los dedos la rodean por delante
		var ca := _sk.get_bone_global_pose(_b["calf_" + l])
		var pie := _sk.get_bone_global_pose(_b["foot_" + l]).origin
		var baja := (pie - ca.origin).normalized()
		var p_fuera := (ca.basis.x * (1.0 if l == "l" else -1.0)).normalized()
		var p_frente := -ca.basis.z.normalized()
		var asa := ca.origin + baja * 0.115 + p_fuera * 0.128 + p_frente * 0.012
		var quiere := agarre
		if captura:
			quiere = 1.0 - smoothstep(0.16, 0.34, w0.distance_to(asa))
		quiere *= 1.0 - smoothstep(0.98, 1.12, s.distance_to(asa) / (a + b))
		if not activo:
			quiere = 0.0
		_w[l] = move_toward(_w[l], quiere, dt * 9.0)
		var q := smoothstep(0.0, 1.0, _w[l])
		peso = maxf(peso, q)
		if q > 0.0:
			var t := w0.lerp(asa, q)
			var polo := (e0 - s).lerp(fuera * 0.75 - frente * 0.75, q)
			var r := _dobla(s, t, a, b, polo)
			e = r[0]
			w = r[1]
		var hacia := (p_frente * 0.93 - p_fuera * 0.3 + baja * 0.22).normalized()
		# Sin tirones: el agarre y la corrección anterior entran y salen en unas centésimas...
		var co: Array = _corr[l]
		var m := 1.0 - exp(-SUAVE * dt)
		var bp := pecho.basis.orthonormalized()
		e = s + (e0 + bp * (co[0] as Vector3).lerp(gi * (e - e0), m) - s).normalized() * a
		w = e + (w0 + bp * (co[1] as Vector3).lerp(gi * (w - w0), m) - e).normalized() * b
		# ...y al final codo, muñeca y dedos se separan de muslos y espinillas lo que haga falta
		if activo:
			var r1 := _separa(caps, l, s, e, w, a, b, fuera, fuera.lerp(eje * 0.8 - frente * 0.6, cruzados).normalized(), (eje * 0.8 - frente * 0.6).normalized())
			e = r1[0]
			w = r1[1]
		if e.distance_to(e0) > 0.0005 or w.distance_to(w0) > 0.0005 or q > 0.0:
			_pon(l, s, e, w)
			if q > 0.0:
				_gira_mano(l, q, hacia, (-p_fuera * 0.93 - p_frente * 0.3).normalized())
		if activo:
			for k in 7:
				var saca := _mano_dentro(caps, l, 0.018 * (1.0 - q), fuera.lerp(eje * 0.8 - frente * 0.6, cruzados).normalized(), (eje * 0.8 - frente * 0.6).normalized())
				if saca.length() < 0.001:
					break
				var mano := _sk.get_bone_global_pose(_b["hand_" + l]).basis
				var r2 := _separa(caps, l, s, e, w + saca, a, b, fuera, fuera, fuera)
				e = r2[0]
				w = r2[1]
				_pon(l, s, e, w)
				_sk.set_bone_global_pose(_b["hand_" + l], Transform3D(mano, _sk.get_bone_global_pose(_b["hand_" + l]).origin))
		co[0] = gi * (e - e0)
		co[1] = gi * (w - w0)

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

## Lo que hay que mover la mano entera para que ningún dedo quede dentro de una pierna.
func _mano_dentro(caps: Array, l: String, aire: float, propia: Vector3, otra: Vector3) -> Vector3:
	var peor := Vector3.ZERO
	for n in DEDOS:
		var p := _sk.get_bone_global_pose(_b[n + l]).origin
		if n.contains("_03_"):            # la yema, no la última articulación
			p += (p - _sk.get_bone_global_pose(_b[n.replace("_03_", "_02_") + l]).origin) * 0.8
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
