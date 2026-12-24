class_name Deslizo
extends RefCounted
## DESLIZARSE como en la referencia del usuario: se frena sobre el pie de delante, la otra pierna se dobla
## debajo y resbala sobre la espinilla y la cadera; la de delante va casi estirada, una mano roza el suelo
## detrás y el otro brazo sube para equilibrar. Se levanta sin parar, pasando por encima del pie de delante.
## Vale para el slide bajo una viga (tronco más o menos erguido, según el hueco) y para la rendija a ras de suelo.

const M := 0.44                  # muslo = espinilla
const TOB := 0.09                # tobillo sobre el suelo
const CORTA := 0.41              # cadera-tobillo con la rodilla a 124º
const PIE := 0.80                # m que va el pie de delante por delante de la cadera

static func inclina(luz: float) -> float:
	return clampf(acos(clampf((luz - 0.42) / 0.86, -1.0, 1.0)) + 0.22, 0.7, 1.3)

## e: 0 corriendo → 1 abajo · u: 0 abajo → 1 de pie · dx: m recorridos desde que empieza a levantarse
## tumba: 0 sentado sobre la espinilla → 1 tumbado del todo, para la rendija de 50 cm
## lado: +1 si la pierna doblada es la derecha. Devuelve [inclinación, cuánto baja la cadera].
static func pose(t: Dictionary, e: float, u: float, dx: float, luz: float, lado: float, com: float, tumba := 0.0) -> Array:
	var f := "r" if lado > 0.0 else "l"                      # la doblada, y la mano que roza
	var d := "l" if lado > 0.0 else "r"                      # la de delante, y el brazo que sube
	var bajo := tumba                                        # 1: rendija, todo pegado al suelo
	var a := smoothstep(0.0, 1.0, e)
	var sube := smoothstep(0.0, 1.0, u)
	var ang := lerpf(inclina(luz), 1.55, bajo) * smoothstep(0.1, 1.0, e)
	ang = lerpf(ang, -0.16, smoothstep(0.0, 0.8, u))
	var h := lerpf(lerpf(0.9, lerpf(0.17, 0.175, bajo), a), 0.88, smoothstep(0.05, 1.0, u))
	# pierna de delante: el pie busca el suelo delante, resbala y al levantarse se queda clavado
	var px := lerpf(0.3, PIE, smoothstep(0.0, 0.8, e)) if u <= 0.0 else maxf(PIE - dx, -0.5)
	var py := TOB + 0.1 * sin(PI * clampf(e / 0.6, 0.0, 1.0)) * (1.0 if u <= 0.0 else 0.0) + 0.14 * smoothstep(-0.3, -0.5, px)
	h = maxf(h, py + sqrt(maxf(CORTA * CORTA - px * px, 0.0)))      # al pasar por encima, la rodilla no se dobla de más
	var giro := -lado * 0.3 * a * (1.0 - bajo) * (1.0 - sube) # el tronco cae hacia la mano que roza
	# en la rendija pasa algo de lado, sobre la cadera de la pierna doblada
	var tilt := Basis(Vector3.RIGHT, ang) * Basis(Vector3.UP, -lado * 0.2 * bajo * (1.0 - smoothstep(0.0, 0.5, u)))
	var inv := tilt.inverse()
	var v := Vector2(px, py - h)                             # adelante, arriba
	var l := clampf(v.length(), 0.3, 2.0 * M - 0.004)
	var medio := acos(l / (2.0 * M))
	var pierna := atan2(v.x, -v.y)
	t["hip_" + d] = _local(inv, Basis(Vector3.UP, lado * 0.06 * (1.0 - smoothstep(0.0, 0.1, u))) * Basis(Vector3.RIGHT, pierna + medio))
	t["knee_" + d] = Vector3(-2.0 * medio, 0.0, 0.0)
	t["ankle_" + d] = Vector3(0.12 * a * (1.0 - sube), 0.0, 0.0)
	# pierna doblada: rodilla al suelo por fuera y la espinilla cruzada debajo de la otra
	var cae := clampf((h - 0.092) / M, -0.2, 0.75)
	var eje := Vector3(lado * 0.5, 0.0, -0.86).normalized() * sqrt(1.0 - cae * cae) + Vector3.DOWN * cae
	var dentro := Vector3(-lado * 0.86, 0.0, -0.5)
	dentro = (dentro - eje * dentro.dot(eje)).normalized()
	var fin := Basis((-eje).cross(dentro), -eje, dentro)
	var ini := Basis(Vector3.RIGHT, -0.3)
	var salir := Basis(Vector3.RIGHT, 0.85)
	var pl := smoothstep(0.15, 1.0, e)
	var pata := Basis(Quaternion(ini).slerp(Quaternion(fin), pl).slerp(Quaternion(salir), smoothstep(0.1, 0.9, u)))
	t["hip_" + f] = _local(inv, pata)
	t["knee_" + f] = Vector3(lerpf(lerpf(-1.25, -2.25, pl), -1.5, sube), 0.0, 0.0)
	t["ankle_" + f] = Vector3(-0.5 * pl * (1.0 - sube), 0.0, 0.0)
	# tronco: enrollado lo justo para mirar adelante; nunca doblado
	var sp := Vector3(lerpf(-0.22, 0.0, bajo) * a - 0.08 * sube, 0.0, giro)
	t["spine"] = sp
	t["neck"] = Vector3(lerpf(-0.3, -0.28, bajo) * a * (1.0 - sube), 0.0, -giro * 0.6)
	var hombro := (tilt * Basis.from_euler(sp)).inverse()
	# mano que roza: del hombro al suelo, por detrás y por fuera
	var yh := h + (tilt * Basis.from_euler(sp) * Vector3(lado * 0.19, 0.47, 0.0)).y
	var by := clampf((yh - lerpf(0.1, 0.092, bajo)) / 0.52, 0.05, 0.94)
	var bd := Vector3(lado * lerpf(0.45, 1.0, bajo), 0.0, lerpf(1.0, 0.1, bajo)).normalized() * sqrt(1.0 - by * by) + Vector3.DOWN * by
	var roza := smoothstep(0.25, 1.0, e) * (1.0 - smoothstep(0.1, 0.8, u))
	t["shoulder_" + f] = _mezcla(_brazo(hombro, Vector3(lado * 0.2, -0.85, lerpf(-0.3, 0.6, sube)), lado), _brazo(hombro, bd, lado), roza)
	t["elbow_" + f] = Vector3(lerpf(1.1, 0.3, roza), 0.0, 0.0)
	# el otro sube y se abre delante; en la rendija protege la cara con el antebrazo
	# y nunca más alto que el hueco por el que pasa
	var yo := h + (tilt * Basis.from_euler(sp) * Vector3(-lado * 0.19, 0.47, 0.0)).y
	var alza := Vector3(-lado * 0.75, clampf((luz - 0.22 - yo) / 0.55, -0.6, 0.42), -0.55)
	var abre := smoothstep(0.1, 0.9, e) * (1.0 - smoothstep(0.05, 0.85, u))
	t["shoulder_" + d] = _mezcla(_brazo(hombro, Vector3(-lado * 0.2, -0.85, lerpf(0.4, -0.5, sube)), -lado), _brazo(hombro, alza, -lado), abre)
	t["elbow_" + d] = Vector3(lerpf(1.2, 0.7, abre), 0.0, 0.0)
	var cubre := smoothstep(0.0, 0.6, bajo) * (1.0 - smoothstep(0.0, 0.5, u))
	if cubre > 0.0:
		var g := _alcanza(Vector3(lado * 0.15, 0.2, -0.17), Vector3(-lado * 0.87, 0.35, 0.7))
		t["shoulder_" + d] = _mezcla(t["shoulder_" + d], g[0], cubre)
		t["elbow_" + d] = Vector3(lerpf(float(t["elbow_" + d].x), float(g[1]), cubre), 0.0, 0.0)
	return [tilt, com - h]

static func _local(inv: Basis, b: Basis) -> Vector3:
	return MocapClip.canonical_euler((inv * b).orthonormalized().get_euler())

## Brazo que apunta a `q` (en el mundo del cuerpo) con el codo hacia atrás y hacia abajo
static func _brazo(inv: Basis, q: Vector3, fuera: float) -> Vector3:
	var y := -q.normalized()
	var z := Vector3(fuera * 0.35, -0.4, 0.85)
	z = (z - y * z.dot(y)).normalized()
	return _local(inv, Basis(y.cross(z), y, z))

## Brazo cuya mano llega a `q` (desde el hombro, en el marco del tronco) con el codo hacia `codo`: [hombro, flexión]
static func _alcanza(q: Vector3, codo: Vector3) -> Array:
	const B := 0.28
	const A := 0.26
	var l := clampf(q.length(), 0.12, B + A - 0.01)
	var n := q.normalized()
	var fuera := (codo - n * codo.dot(n)).normalized()
	var c := (B * B + l * l - A * A) / (2.0 * B * l)
	var u := n * c + fuera * sqrt(maxf(1.0 - c * c, 0.0))
	var ante := (n * l - u * B).normalized()
	var z := -(ante - u * ante.dot(u)).normalized()
	return [MocapClip.canonical_euler(Basis((-u).cross(z), -u, z).orthonormalized().get_euler()), acos(clampf(u.dot(ante), -1.0, 1.0))]

static func _mezcla(a: Vector3, b: Vector3, w: float) -> Vector3:
	return MocapClip.canonical_euler(Basis(Quaternion(Basis.from_euler(a)).slerp(Quaternion(Basis.from_euler(b)), w)).get_euler())
