class_name ApoyoLateral
extends RefCounted
## MORTAL LATERAL DESDE UN APOYO: con un escalón, un muro bajo, una piedra o un neumático delante, el atleta no salta al lado
## sin más: planta encima el pie de delante, sube el cuerpo estirando esa pierna y sale de ahí con el sideflip, de una sola batida.

const MIN_H := 0.14
const MAX_H := 0.8
const MAX_H_FRENTE := 1.12              # a la carrera y de frente se sube el pie hasta la cadera
const LEJOS := 0.36                     # s de carrera que el mortal pedido puede esperar a que el muro quede a un paso
var p: PlayerController
var activo := false
var t := 0.0
var dur := 0.3
var desde := Vector3.ZERO
var punto := Vector3.ZERO               # donde se planta el pie
var dir := Vector3.FORWARD
var vel := 3.0
var pierna := 1.0                       # +1 derecha, −1 izquierda (la de delante)
var tipo := "run"
var frente := false                     # de frente: pie en el muro y mortal adelante / webster, el cuerpo siempre mirando hacia donde corre
var espera := 0.0                       # pedido desde algo más lejos: sigue corriendo y lo hace al llegar

func _init(pl: PlayerController) -> void:
	p = pl

func avance() -> float:
	return clampf(t / dur, 0.0, 1.0)

## Momento en que el pie baja al apoyo: cuanto más alto, más cerca tiene que estar el cuerpo para llegar con la rodilla doblada.
func pisa() -> float:
	var queda := lerpf(0.42, 0.3, alto_u())
	return clampf(1.0 - queda / maxf(ObstacleSensor.flat(punto - desde).length(), 0.1), 0.4, 0.66)

## 0 = apoyo bajo (hasta 0,35 m) · 1 = de 0,65 m o más.
func alto_u() -> float:
	return clampf((punto.y - desde.y - 0.35) / 0.3, 0.0, 1.0)

## Peso del pie sobre el apoyo: pisa cuando el cuerpo ya está cerca (la rodilla llega doblada, no estirada) y no se suelta hasta despegar.
func peso() -> float:
	return smoothstep(pisa(), pisa() + 0.17, avance())

## Busca un apoyo bajo delante, en la dirección del mortal.
func intenta(d: Vector3, spd: float, k: String, de_frente := false) -> bool:
	var maxh := MAX_H_FRENTE if de_frente else MAX_H
	var ojo := maxh + 0.45
	if d == Vector3.ZERO or p.is_on_wall() and spd < 0.5 and p.last_wall_normal != Vector3.ZERO:
		return false
	var o := p.global_position
	var hasta := 0.75 + clampf(spd, 0.0, 6.0) * 0.34
	var borde := -1.0
	var alto := 0.0
	var fondo := 0.0
	var x := 0.3
	var busca := hasta + (spd * LEJOS if de_frente and espera <= 0.0 else 0.0)
	while x <= busca + 0.5:
		var q := o + d * x
		var h := p.sensor.ray(q + Vector3.UP * ojo, q + Vector3.UP * 0.06)
		var y := float(h.position.y) - o.y if not h.is_empty() and (h.normal as Vector3).y > 0.6 else -1.0
		if borde < 0.0:
			if y > maxh: return false              # un muro de verdad: ahí no se pisa
			if y >= (0.3 if de_frente else MIN_H) and x <= busca:
				borde = x
				alto = y
		elif y >= MIN_H and y <= maxh:
			alto = maxf(alto, y) if x - borde < 0.3 else alto
			fondo = x - borde
		else:
			break
		x += 0.06
	if borde < 0.0:
		return false
	if de_frente and borde > hasta:
		espera = LEJOS + 0.1
		frente = true
		return true
	var a := o + d * (borde + clampf(fondo * 0.5, 0.05, 0.2))
	var arriba := p.sensor.ray(a + Vector3.UP * ojo, a + Vector3.UP * 0.06)
	if arriba.is_empty():
		return false
	alto = float(arriba.position.y) - o.y
	if not p.sensor.ray(o + Vector3.UP * (alto + 0.9), a + d * 0.9 + Vector3.UP * (alto + 0.9)).is_empty():
		return false                         # detrás hay una pared: ahí no cabe
	desde = o
	punto = arriba.position
	dir = d
	vel = clampf(maxf(spd, 2.7), 2.7, PlayerController.FLIP_HS)
	dur = clampf(ObstacleSensor.flat(punto - o).length() / maxf(spd, 2.9), 0.3, 0.50)
	pierna = 1.0 if p.side_target.cross(Vector3.UP).dot(d) > 0.0 else -1.0     # la que queda hacia donde va
	frente = de_frente
	espera = 0.0
	carrera = spd
	if frente:
		vel = clampf(spd * 0.82, 3.2, 5.2)       # parte de la carrera se vuelve altura y giro
		dur = clampf(ObstacleSensor.flat(punto - o).length() / (spd * 0.9), 0.24, 0.55)
		pierna = 1.0
	tipo = k
	t = 0.0
	activo = true
	p.arrancada.suelta()                      # si aún estaba saliendo, el apoyo manda sobre esos pasos
	p.pivote.suelta()
	return true

var carrera := 0.0
## Pedido con el muro aún a unas zancadas: la carrera sigue y el paso sale solo al llegar.
func llega(dt: float, spd: float) -> bool:
	if espera <= 0.0: return false
	espera -= dt
	if spd < 3.0 or p.intent.move.length() < 0.2:
		espera = 0.0
		p.jump_buffer = maxf(p.jump_buffer, 0.12)      # soltó el joystick o frenó: el mortal pedido sale igual, sin pisar el muro (antes no hacía nada)
		p.flick_timer = maxf(p.flick_timer, 0.2)
		return false
	p.flick_timer = maxf(p.flick_timer, 0.2)
	var d := p.horizontal_velocity().normalized()
	var queda := espera
	if intenta(d, spd, "run", true):
		if activo: tick(dt)
		return activo
	espera = queda
	return false

func tick(dt: float) -> void:
	t += dt
	p.flick_timer = maxf(p.flick_timer, 0.2)      # el mortal pedido espera a que el pie empuje
	var u := avance()
	var ant := p.global_position
	var q := desde.lerp(punto, u)
	q.y = lerpf(desde.y, punto.y, smoothstep(lerpf(0.42, 0.25, alto_u()), 1.0, u))
	if frente:                                  # la pierna que pisa empuja cada vez más deprisa: al soltarse ya sube a la velocidad del mortal
		var u0 := 0.22
		var k := clampf((u - u0) / (1.0 - u0), 0.0, 1.0)
		var h := punto.y - desde.y
		var m := minf(PlayerController.MORTAL_VY * dur * (1.0 - u0), h * 2.6)
		q.y = desde.y + h * (3.0 - 2.0 * k) * k * k + m * (k * k * k - k * k)
	p.global_position = q
	p.velocity = (q - ant) / dt
	if not frente: p.facing = p.facing.slerp(p.side_target, clampf(dt / maxf(dur - t + dt, dt), 0.0, 1.0)).normalized()
	if u >= 1.0:
		activo = false
		p.global_position = punto + Vector3.UP * 0.02
		p.velocity = dir * vel
		p._takeoff(tipo)
		if frente:
			p.velocity.x = dir.x * vel
			p.velocity.z = dir.z * vel
			p.global_position -= p.velocity * dt      # el despegue ya avanza lo suyo en este mismo fotograma
			p.flip_over_hs = vel
			p.empuje.desde_pie(punto, dir, carrera)
