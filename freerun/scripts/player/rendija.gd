class_name Rendija
extends RefCounted
## RENDIJA: un muro abajo, otro arriba y solo unos 50 cm entre los dos. Corriendo, el atleta lanza los
## pies por delante, se tumba en el aire, pasa estirado y aterriza corriendo al otro lado.
##   · rendija a ras de suelo ..... entra sola al llegar corriendo, como el slide
##   · media altura, muro grueso ... SALTO: pies por delante, tumbado por encima de la piedra
##   · media altura, muro fino ..... SALTO: de cabeza entre los dos muros, manos al suelo y rueda
## Vive dentro del PlayerController: el paso es un «vault» más (State.VAULT, kind "Rendija").

const LUZ_MIN := 0.46            # por menos no cabe el cuerpo tumbado
const LUZ_MAX := 1.15            # con más hueco ya se pasa de otra manera
const ALTO_MAX := 1.2            # canto de abajo: hasta donde sube los pies corriendo
const SALE := 2.1                # m antes del muro en que lanza los pies
const CERCA := 1.15              # más cerca ya no hay sitio para tumbarse
const LEJOS := 3.6               # desde aquí ya se puede pulsar SALTO
const FONDO_MAX := 1.9
const FINO := 0.9                # menos grueso que esto (y con altura) se pasa de cabeza
const FINO_ALTO := 0.5           # m de canto de abajo: con menos no hay caída para meter las manos
const SALE_CAB := 2.5            # m antes del muro en que se tira de cabeza
const MANOS := 0.52              # altura del centro del cuerpo cuando las manos llegan al suelo
const GIRO_FIN := 2.05           # inclinación al apoyar las manos: la rodada sigue desde ahí
const TRAS := 1.95               # m que tarda en ponerse de pie pasado el muro
const GRUESO := 0.17             # del centro del cuerpo tumbado a la espalda

var p: PlayerController
var pedida := 0.0                # SALTO pulsado antes de llegar: sale solo a la distancia buena

func _init(player: PlayerController) -> void:
	p = player

## Rendija delante: {} o {d, n, bajo, alto, fondo, cae}. Alturas en el mundo.
func busca(dir: Vector3, lejos: float) -> Dictionary:
	var s := p.sensor
	var pie := p.global_position
	var hi := s.ray(pie + Vector3.UP * 1.75, pie + Vector3.UP * 1.75 + dir * lejos)
	if hi.is_empty() or absf((hi.normal as Vector3).y) > 0.3:
		return {}
	var n := -ObstacleSensor.flat(hi.normal).normalized()
	if n.dot(dir) < 0.8:
		return {}                          # llega demasiado cruzado
	var d := ObstacleSensor.flat(hi.position - pie).dot(n)
	# de arriba abajo hasta el primer hueco
	var y := -1.0
	for i in 16:
		var h := 1.65 - i * 0.1
		if s.ray(pie + Vector3.UP * h, pie + Vector3.UP * h + n * (d + 0.3)).is_empty():
			y = h
			break
	if y < 0.1:
		return {}
	var c := pie + n * (d + 0.12)
	var arr := s.ray(c + Vector3.UP * y, c + Vector3.UP * (y + 0.3))
	var aba := s.ray(c + Vector3.UP * y, c + Vector3.UP * -0.3)
	if arr.is_empty() or aba.is_empty():
		return {}
	var bajo: float = aba.position.y
	var alto: float = arr.position.y
	var luz := alto - bajo
	if luz < LUZ_MIN or luz > LUZ_MAX or bajo - pie.y > ALTO_MAX or bajo - pie.y < -0.12:
		return {}
	if bajo - pie.y < 0.12 and luz >= PlayerController.SLIDE_CAP_H + 0.06:
		return {}                          # para eso ya está el slide
	var medio := Vector3(pie.x, (bajo + alto) * 0.5, pie.z)
	var fondo := 0.1
	while fondo < FONDO_MAX:
		var q := medio + n * (d + fondo + 0.02)
		if s.ray(q, Vector3(q.x, alto + 0.08, q.z)).is_empty():
			break
		fondo += 0.05
	if fondo >= FONDO_MAX:
		return {}
	# paso libre a todo lo ancho del cuerpo y sitio para levantarse detrás
	var lado := n.cross(Vector3.UP)
	for o: float in [-0.27, 0.0, 0.27]:
		for v: float in [bajo + 0.07, alto - 0.07]:
			var a := Vector3(pie.x, v, pie.z) + lado * o
			if not s.ray(a, a + n * (d + fondo + (1.0 if v > alto - 0.1 else 0.3))).is_empty():
				return {}
	var fin := pie + n * (d + fondo + TRAS)
	fin.y = alto - 0.05
	if not s.ray(medio + n * (d + fondo * 0.5), fin).is_empty():
		return {}
	var cae := s.ground_below(fin, 3.2)
	if cae == -INF or cae - pie.y > 0.4:
		return {}
	return {"d": d, "n": n, "bajo": bajo, "alto": alto, "fondo": fondo, "cae": cae,
		"cabeza": _cabe_rodar(pie, n, d + fondo, bajo, alto, fondo, cae)}

## Metros del centro del muro a donde las manos llegan al suelo (caída libre desde el hueco)
static func _vuelo(medio: float, cae: float, v: float) -> float:
	return v * sqrt(2.0 * maxf(medio - cae - MANOS, 0.1) / 9.81)

## ¿Muro fino y con altura, y detrás suelo liso para rodar?
func _cabe_rodar(pie: Vector3, n: Vector3, cara: float, bajo: float, alto: float, fondo: float, cae: float) -> bool:
	if fondo > FINO or bajo - pie.y < FINO_ALTO or cae - pie.y > 0.25:
		return false
	var x := cara - fondo * 0.5 + _vuelo((bajo + alto) * 0.5, cae, 6.0)
	var a := pie + n * (cara + 0.1)
	a.y = cae + 0.4
	var b := pie + n * (x + 1.6)
	b.y = cae + 0.4
	if not p.sensor.ray(a, b).is_empty():
		return false
	for e: float in [0.0, 0.8, 1.6]:
		if absf(p.sensor.ground_below(pie + n * (x + e) + Vector3.UP * (cae + 0.5 - pie.y), 1.0) - cae) > 0.2:
			return false
	return true

## Cada fotograma en el suelo. true: ya ha salido hacia la rendija.
func tick(dt: float, spd: float) -> bool:
	pedida = maxf(0.0, pedida - dt)
	if spd < PlayerController.SLIDE_MIN_SPEED or p.intent.move.length() < 0.35:
		return false
	var dir := p.horizontal_velocity() / spd
	var r := busca(dir, SALE_CAB + 0.15)
	if r.is_empty() or float(r.d) > (SALE_CAB if r.cabeza else SALE) or float(r.d) < CERCA:
		return false
	if pedida <= 0.0 and float(r.bajo) - p.global_position.y > 0.12:
		return false                       # a media altura hay que pedirlo
	_sale(r, spd)
	return true

## SALTO corriendo: ¿va hacia una rendija?
func intenta(spd: float) -> bool:
	if spd < PlayerController.SLIDE_MIN_SPEED or p.intent.move.length() < 0.35:
		return false
	var r := busca(p.horizontal_velocity() / spd, LEJOS)
	if r.is_empty() or float(r.d) < CERCA:
		return false
	if float(r.d) > (SALE_CAB if r.cabeza else SALE):
		pedida = 0.6
		return true
	_sale(r, spd)
	return true

func _sale(r: Dictionary, spd: float) -> void:
	pedida = 0.0
	var v := clampf(spd, 4.2, 5.2 if float(r.bajo) - p.global_position.y < 0.12 else 6.6)     # resbalando frena
	var cab: bool = r.cabeza
	var largo: float = r.d + r.fondo + TRAS
	if cab:
		v = maxf(v, 5.0)
		largo = r.d + r.fondo * 0.5 + _vuelo((float(r.bajo) + float(r.alto)) * 0.5, r.cae, v)
	p.vault = {"kind": "Rendija", "p0": p.global_position, "dir": r.n, "length": largo, "duration": largo / v,
		"y0": p.global_position.y, "y1": r.cae + 0.02, "ctrl": 0.0, "exit_speed": v, "mount": false, "jump_queued": false,
		"flick": Vector2.ZERO, "top_y": r.bajo, "alto": r.alto, "front": r.d, "depth": r.fondo, "land_y": r.cae, "gainer": false, "cabeza": cab,
		"kp_target": Vector3.INF}
	p.facing = r.n
	p.tricks.reset("vault", spd)
	p._set_state(PlayerController.State.VAULT)
	p._emit_move("Slot Dive" if cab else "Slot Slide", 1.0, {"height": float(r.bajo) - p.global_position.y})

## Metros del cuerpo respecto a la cara del muro (negativo: aún no ha llegado)
static func _x(v: Dictionary, s: float) -> float:
	return float(v.length) * s - float(v.front)

static func punto(v: Dictionary, s: float) -> Vector3:
	var x := _x(v, s)
	var q: Vector3 = v.p0 + v.dir * (float(v.length) * s)
	if v.get("cabeza", false):
		q.y = lerpf(v.y0, v.y1, smoothstep(float(v.depth) + 0.3, float(v.length) - float(v.front), x))
		return q
	# los pies tocan el suelo de detrás a un paso del muro
	q.y = lerpf(v.y0, v.y1, smoothstep(float(v.depth) + 0.2, float(v.depth) + 0.95, x))
	return q

## DE CABEZA. Se lanza con una pierna, pasa estirado como una flecha (brazos por delante, piernas juntas) y cae con las
## manos buscando el suelo y la barbilla al pecho. El centro del cuerpo sigue una caída libre con lo alto en mitad del
## muro, y el cuerpo se inclina lo justo para que la parte que está cruzando vaya siempre por el medio del hueco.
## Rellena `t` y devuelve [inclinación hacia delante, cuánto baja el centro, cuánto ofrece ya el hombro].
static func pose_cabeza(v: Dictionary, s: float, t: Dictionary, com: float) -> Array:
	var medio := (float(v.top_y) + float(v.alto)) * 0.5
	var x := _x(v, s) - float(v.depth) * 0.5          # desde el centro del muro
	var x0 := -float(v.front) - float(v.depth) * 0.5
	var x1 := float(v.length) + x0
	var vel := float(v.length) / float(v.duration)
	var y := medio - 9.81 * x * x / (2.0 * vel * vel)
	if x < 0.0:
		var u := 1.0 - x / x0
		y = lerpf(float(v.y0) + com, medio, 1.0 - (1.0 - u) * (1.0 - u))
	var cruza := PI * 0.5 + asin(clampf((medio - y) / (maxf(absf(x), 0.4) * (1.0 if x >= 0.0 else -1.0)), -0.6, 0.6))
	var a := smoothstep(x0, -1.05, x)                  # 0 corriendo · 1 tumbado, antes de que lleguen las manos
	var b := smoothstep(0.85, x1, x)                    # ya fuera: las manos buscan el suelo
	var ang := lerpf(lerpf(0.2, cruza, a), GIRO_FIN, b)
	var imp := 1.0 - smoothstep(x0 + 0.1, -1.2, x)     # impulso: una pierna empuja y la otra sube
	var izq: float = 1.0 if float(v.get("lado", 1.0)) > 0.0 else 0.0
	var br := lerpf(1.5, 2.92, smoothstep(x0, x0 + 0.9, x))
	br = lerpf(br, 2.3, b)
	t["shoulder_l"] = Vector3(br, 0, -0.06 - 0.2 * b)
	t["shoulder_r"] = Vector3(br, 0, 0.06 + 0.2 * b)
	var co := lerpf(0.8, 0.1, smoothstep(x0, x0 + 0.9, x)) + 0.65 * b
	t["elbow_l"] = Vector3(co, 0, 0)
	t["elbow_r"] = Vector3(co + 0.05, 0, 0)
	t["hip_l"] = Vector3(lerpf(-0.04, lerpf(-0.35, 0.95, izq), imp) + 0.75 * b, 0, -0.03)
	t["hip_r"] = Vector3(lerpf(-0.02, lerpf(0.95, -0.35, izq), imp) + 0.9 * b, 0, 0.03)
	t["knee_l"] = Vector3(lerpf(-0.05, lerpf(-0.1, -1.3, izq), imp) - 0.7 * b, 0, 0)
	t["knee_r"] = Vector3(lerpf(-0.07, lerpf(-1.3, -0.1, izq), imp) - 0.85 * b, 0, 0)
	# no es una tabla: pecho arriba al entrar, un puente suave en mitad del hueco y redondo al llegar
	var arco := smoothstep(-1.7, -0.9, x) * (1.0 - smoothstep(-0.55, 0.15, x))
	var puente := smoothstep(-0.2, 0.75, x) * (1.0 - b)
	for h in ["hip_l", "hip_r"]:
		t[h].x += -0.2 * arco + 0.2 * puente
	t["knee_l"].x -= 0.16 * arco
	t["knee_r"].x -= 0.24 * arco
	t["spine"] = Vector3(0.22 * arco - 0.2 * puente - 0.95 * b - 0.12 * imp, 0, 0)
	t["neck"] = Vector3(0.12 * a * (1.0 - b) + 0.25 * arco - 1.0 * b, 0.35 * b, 0.5 * b)
	return [ang, com - (y - punto(v, s).y), b, 1.0 - imp]

## Pose del paso. Rellena `t` y devuelve [inclinación, cuánto baja el centro del cuerpo].
static func pose(v: Dictionary, s: float, t: Dictionary, com: float) -> Array:
	var x := _x(v, s)
	var f: float = v.front
	var hondo: float = v.depth
	if float(v.top_y) - float(v.y0) < 0.12:              # a ras de suelo: resbalando, como el slide
		var u := clampf((x - hondo - 0.6) / (TRAS - 0.6), 0.0, 1.0)
		return Deslizo.pose(t, clampf((x + f) / (f - 0.7), 0.0, 1.0), u, maxf(x - hondo - 0.6, 0.0), 1.02, float(v.get("lado", 1.0)), com, smoothstep(-1.0, 0.05, x))
	var pie := punto(v, s).y
	# 0 de pie · 1 tumbado: los pies llegan al muro (0,9 m por delante del centro) ya tumbado
	var a := smoothstep(-f, -0.82, x)
	var b := smoothstep(hondo + 0.45, hondo + 1.6, x)
	var w := a * (1.0 - b)
	var y_t: float = minf(float(v.top_y) + GRUESO + 0.01, (float(v.top_y) + float(v.alto)) * 0.5)
	if float(v.top_y) - float(v.y0) < 0.12:
		y_t = float(v.top_y) + GRUESO - 0.03   # a ras de suelo: la espalda resbala por la piedra
	# los pies suben antes que el tronco: cadera doblada a media entrada
	var dobla := sin(PI * a) * (0.75 if x < 0.0 else 0.0)
	# al salir cae agachado sobre un pie, el tronco sube encima y la otra rodilla ya va a la zancada
	var baja := smoothstep(hondo - 0.05, hondo + 1.0, x) * (1.0 - smoothstep(hondo + 1.1, hondo + TRAS, x))
	var sigue := smoothstep(hondo + 1.05, hondo + TRAS, x)
	var paso := 0.35 * (1.0 - a)
	var hl := 0.1 + dobla + paso + 0.6 * baja - 0.2 * sigue
	var kl := -0.08 - 0.75 * dobla - 1.15 * baja - 0.15 * sigue
	t["hip_l"] = Vector3(hl, 0.0, -0.05)
	t["knee_l"] = Vector3(kl, 0.0, 0.0)
	t["hip_r"] = Vector3(0.05 + dobla * 0.85 - paso + 0.4 * baja + 0.75 * sigue, 0.0, 0.05)
	t["knee_r"] = Vector3(-0.12 - 0.9 * dobla - 1.4 * baja - 1.0 * sigue, 0.0, 0.0)
	t["spine"] = Vector3(0.02 * w - 0.3 * baja - 0.15 * sigue, 0.0, 0.0)
	t["neck"] = Vector3(0.12 * a * (1.0 - smoothstep(hondo + 0.8, hondo + 1.1, x)) + 0.1 * baja, 0.0, 0.0)
	# brazos: ayudan a lanzarse, pasan pegados a los costados y al salir se abren para equilibrar
	var lanza := sin(PI * a) * (1.0 if x < 0.0 else 0.0)
	var fuera := smoothstep(hondo + 0.45, hondo + 1.0, x)
	var hombro := lerpf(0.5, -0.05 if float(v.top_y) - float(v.y0) < 0.12 else -0.22, a) + 1.0 * lanza
	t["shoulder_l"] = Vector3(hombro + fuera * (0.75 + 0.35 * sigue), 0.0, -0.1 - 0.3 * baja)
	t["shoulder_r"] = Vector3(hombro + fuera * (0.65 - 0.95 * sigue), 0.0, 0.1 + 0.3 * baja)
	t["elbow_l"] = Vector3(lerpf(0.5, 0.18, a) + 0.75 * fuera, 0.0, 0.0)
	t["elbow_r"] = Vector3(lerpf(0.5, 0.18, a) + 0.7 * fuera, 0.0, 0.0)
	var ang := w * (PI * 0.5 - 0.03)
	# altura: tumbado, la del hueco; al salir, la que deja el pie de delante en el suelo
	var pisa := pie + 0.09 + 0.44 * cos(ang + hl) + 0.44 * cos(ang + hl + kl)
	var y := lerpf(pie + com, y_t, a) if x < hondo else lerpf(y_t, pisa, smoothstep(hondo + 0.35, hondo + 1.15, x))
	return [Basis(Vector3.RIGHT, ang), com - (y - pie)]
