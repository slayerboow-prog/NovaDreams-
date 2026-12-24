class_name AtletaEscalera
extends RefCounted
## POSTURA AL BAJAR ESCALERAS (sobre el esqueleto, justo antes de la capa de contactos). El pie que apoya se queda clavado en su
## peldaño: llega de puntera, asienta el talón mientras tobillo, rodilla y cadera ceden, y empuja. Entre apoyos el cuerpo
## vuela un poco (saltitos de uno en uno, zancadas de tres en tres) y el otro pie pasa por encima de los cantos.

const LLEGA := 0.22                    # parte de la zancada antes de tener el pie debajo
const SALE := 0.30                     # y después
var h: HumanModel
var sk: Skeleton3D
var w := 0.0
var fase := 0.0                        # medias zancadas, para que los brazos vayan contra las piernas
var _plan := {}                        # número de apoyo -> sitio exacto donde se ha clavado
var _desde := {}                       # lado -> puntera al despegar
var _lat := {"l": 0.09, "r": 0.09}
var _y := 0.0

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = h.skeleton

func aplica(e: Escalera, dt: float) -> void:
	w = move_toward(w, 1.0 if e.act else 0.0, dt / (0.16 if e.act else 0.2))
	if w <= 0.0 or e.apoyos.size() < 2:
		_plan.clear(); _desde.clear()
		return
	var g := sk.global_transform
	var x := e.s()
	var ap: Array = e.apoyos
	var i := clampi(e.tramo(x), 0, ap.size() - 2)
	var largo: float = maxf(float(ap[i + 1][0]) - float(ap[i][0]), 0.1)
	var u := (x - float(ap[i][0])) / largo                  # 0 = cuerpo encima del apoyo i, 1 = encima del siguiente
	fase = i + u + e.primero
	var fuerte := clampf((largo / e.huella - 1.0) / 1.5, 0.0, 1.0)
	var bota := lerpf(0.03, 0.075, fuerte)
	# --- cadera: sigue la escalera, cede tras cada apoyo y vuela entre los dos
	var linea := lerpf(float(ap[i][1]), float(ap[i + 1][1]), clampf(u, 0.0, 1.0))
	var pel := g * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
	var pierna := (_o("thigh_l").distance_to(_o("calf_l")) + _o("calf_l").distance_to(_o("foot_l"))) * g.basis.get_scale().y
	var cad := g * _o("thigh_l")
	var alto_pel := pel.y - cad.y
	var meta := linea + pierna + 0.075 + alto_pel - lerpf(0.012, 0.075, fuerte) - bota * cos(TAU * (u - 0.08))
	_y = meta - pel.y
	h.choque._mueve(Vector3.UP * _y * w)
	# despacio se baja con la espalda erguida; sólo la mirada va a los peldaños
	var eje := (g.basis.orthonormalized().inverse() * Vector3.UP.cross(e.dir)).normalized()
	for q in [["spine_01", -0.15], ["spine_03", -0.07], ["neck_01", 0.12]]:
		var bi := sk.find_bone(q[0])
		var tb := sk.get_bone_global_pose(bi)
		tb.basis = Basis(eje, float(q[1]) * w * (1.0 - fuerte)) * tb.basis
		sk.set_bone_global_pose(bi, tb)
	# --- pies
	var der := e.dir.cross(Vector3.UP)
	var centro := (j_lat(e, der))
	for sd in ["l", "r"]:
		var par := (0 if sd == "l" else 1) ^ e.primero      # apoyos pares o impares
		var a := -1                                        # último apoyo de este pie que ya ha empezado
		for k in range(par, ap.size(), 2):
			if x >= float(ap[k][0]) - LLEGA * _hueco(ap, k, true): a = k
		var lado := centro + der * (float(_lat[sd]) if sd == "r" else -float(_lat[sd]))
		var bola: Vector3                                   # dónde va la puntera
		var cab := 0.0                                      # cabeceo: + = punta abajo
		if a >= 0 and not _plan.has(a): _plan[a] = _sitio(e, ap[a], lado)
		var t0 := float(ap[a][0]) + SALE * _hueco(ap, a, false) if a >= 0 else 0.0
		if a >= 0 and x <= t0:
			var ini := float(ap[a][0]) - LLEGA * _hueco(ap, a, true)
			var q := (x - ini) / maxf(t0 - ini, 0.01)
			bola = _plan[a]
			cab = lerpf(0.5, 0.0, smoothstep(0.0, 0.35, q)) + lerpf(0.0, 0.75, smoothstep(0.5, 1.0, q))
			_desde[sd] = bola
		else:
			var b := a + 2 if a >= 0 else par
			var de: Vector3 = _desde.get(sd, _plan.get(a, lado))
			var fin := x + 1.0
			var va := de
			if b < ap.size():
				fin = float(ap[b][0]) - LLEGA * _hueco(ap, b, true)
				va = _sitio(e, ap[b], lado)
			elif a >= 0: va = de + e.dir * 1.0
			var q := clampf((x - t0) / maxf(fin - t0, 0.05), 0.0, 1.0) if a >= 0 else 1.0
			var m := smoothstep(0.0, 1.0, q)
			bola = de.lerp(va, lerpf(q, m, 0.5))
			bola.y = lerpf(de.y, va.y, q * q * 0.5 + q * 0.5) + sin(PI * q) * lerpf(0.13, 0.24, fuerte)
			cab = lerpf(0.75, 0.15, smoothstep(0.0, 0.45, q)) + 0.35 * smoothstep(0.6, 1.0, q)
		pisa(h, sd, bola, cab, e.dir, Vector3.UP, w)

func j_lat(e: Escalera, der: Vector3) -> Vector3:
	return e.borde + e.dir * e.s() + der * (e.j.global_position - e.borde).dot(der)

func _sitio(e: Escalera, ap: Array, lado: Vector3) -> Vector3:
	var p := lado + e.dir * (float(ap[0]) - e.s() + 0.03)
	p.y = float(ap[1])
	return p

func _hueco(ap: Array, k: int, antes: bool) -> float:
	if antes: return float(ap[k][0]) - float(ap[k - 1][0]) if k > 0 else 0.6
	return float(ap[k + 1][0]) - float(ap[k][0]) if k + 1 < ap.size() else 0.6

func _o(b: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(b)).origin

## Lleva la puntera a `bola` con el pie cabeceado `cab` y la rodilla por delante. `arr` = hacia dónde mira el empeine.
static func pisa(h: HumanModel, sd: String, bola: Vector3, cab: float, f: Vector3, arr: Vector3, w: float) -> void:
	var sk := h.skeleton
	var g := sk.global_transform
	var inv := g.affine_inverse()
	var esc := g.basis.get_scale().y
	var fi := sk.find_bone("foot_" + sd)
	var bi := sk.find_bone("ball_" + sd)
	var rf := sk.get_bone_global_rest(fi)
	var rb := sk.get_bone_global_rest(bi)
	# el pie de reposo mira a +Z del modelo con la suela en y = 0: se gira a la marcha y se cabecea por la puntera
	var lat := arr.cross(f)
	if lat.length() < 0.05: return       # sin marcha o suela de cara a ella: no hay postura que calcular
	lat = lat.normalized()
	var gira := Basis(lat, arr, f)
	var r := Basis(lat, cab) * gira
	var tob := bola + r * ((rf.origin - Vector3(rb.origin.x, 0.0, rb.origin.z)) * esc)
	var fp := sk.get_bone_global_pose(fi)
	var va := (g * fp.origin).lerp(tob, w)
	var cad := g * sk.get_bone_global_pose(sk.find_bone("thigh_" + sd)).origin
	var rod := cad.lerp(va, 0.5) + f * 0.4 + lat * (0.05 if sd == "l" else -0.05) + (arr - Vector3.UP) * 0.12
	h.choque._ik("thigh_" + sd, "calf_" + sd, "foot_" + sd, inv * va, (inv * rod).lerp(sk.get_bone_global_pose(sk.find_bone("calf_" + sd)).origin, 1.0 - w))
	var gb := (g.basis.orthonormalized().inverse() * r * rf.basis.orthonormalized()).get_rotation_quaternion()
	var b := fp.basis.get_rotation_quaternion().slerp(gb, w)
	sk.set_bone_global_pose(fi, Transform3D(Basis(b) * Basis.from_scale(fp.basis.get_scale()), sk.get_bone_global_pose(fi).origin))
