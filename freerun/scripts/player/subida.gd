class_name Subida
extends RefCounted
## SUBIR UN MURO BAJO ANDANDO O CORRIENDO (de un palmo a la rodilla), sin pulsar nada y sin saltar: sube un pie, carga el peso en él,
## la pierna de atrás empuja de puntera, la de arriba se estira y trae al otro pie. Esto lleva el cuerpo; las piernas, AtletaSubida.
## Las distancias `x` se miden sobre la marcha, con 0 en el canto del muro.

const PIE := 0.2                       # la puntera del primer pie, a esta distancia del canto (el talón queda dentro)
var p: PlayerController
var act := false
var canto := Vector3.ZERO              # canto a la altura del suelo de abajo
var dir := Vector3.FORWARD
var alto := 0.0
var x := 0.0
var x0 := 0.0
var v := 0.0
var primero := 0                       # pie que sube antes: 0 izquierdo, 1 derecho
var x_apoya := 0.0                     # cuerpo cuando el primer pie toca arriba
var x_sube := 0.0                      # empieza a ganar altura
var x_arriba := 0.0                    # el cuerpo ya está a la altura de arriba
var x_suelta := 0.0                    # la puntera de atrás deja el suelo
var x_fin := 0.0                       # el segundo pie toca
var seg := 0.0                         # dónde pisa el segundo pie
var _sigue := 1.0

func _init(jugador: PlayerController) -> void:
	p = jugador

func empieza(borde: Vector3, w: Vector3, h: float, spd: float, sube_der: bool) -> void:
	act = true
	dir = w
	alto = h
	canto = Vector3(borde.x, p.global_position.y, borde.z)
	x0 = minf((p.global_position - canto).dot(w), -0.05)
	x = x0
	primero = 1 if sube_der else 0
	v = clampf(spd, 1.15, 5.2)
	x_apoya = maxf(-0.1 - 0.05 * v, x0 + 0.08)
	x_sube = maxf(x_apoya - 0.05 * v * h / 0.5, x0)
	x_arriba = 0.2 + 0.05 * v
	x_suelta = lerpf(x_apoya, x_arriba, 0.2)
	_sigue = 1.0
	_segundo(true)
	p._emit_move("Step Up", 1.0, {"difficulty": 0.05})

## Dónde cae el segundo pie: un paso más allá si sigue andando y hay sitio; junto al primero si se para.
func _segundo(anda: bool) -> void:
	seg = PIE
	if anda:
		var paso := 0.38 + 0.09 * v
		while paso > 0.1:
			var q := canto + dir * (PIE + paso)
			var h := p.sensor.ray(q + Vector3.UP * (alto + 0.3), q + Vector3.UP * (alto - 0.08))
			if not h.is_empty() and (h.normal as Vector3).y > 0.85:
				seg = PIE + paso
				break
			paso -= 0.12
	x_fin = maxf(seg - 0.1 - 0.04 * v, x_arriba + 0.02)

## Altura del cuerpo en `x`: sube según la pierna de arriba se estira.
func y_en(q: float) -> float:
	return alto * smoothstep(x_sube, x_arriba, q)

func tick(dt: float) -> void:
	var pide := p.intent.move.length()
	var w := p.wish_dir()
	w.y = 0.0
	if pide > 0.3 and w.normalized().dot(dir) < -0.2 and x < x_apoya:      # se arrepiente antes de pisar: se queda abajo
		act = false
		return
	# El cuerpo pasa más despacio mientras la pierna levanta el peso, y nunca antes de que al pie le dé tiempo a subir
	var tope := v
	var agil := smoothstep(1.6, 3.2, v)      # andando, el paso de siempre; corriendo, sin frenarse
	if x < x_apoya:
		tope = minf(v, maxf((x_apoya - x0) / lerpf(0.24, 0.17, agil), 0.45))
	elif x < x_arriba:
		tope = minf(v, lerpf(v, 0.72 * v, alto / 0.5))
		tope = minf(tope, (x_arriba - x_sube) / (lerpf(0.16, 0.10, agil) + lerpf(0.3, 0.2, agil) * alto))      # la subida dura lo que tarda una pierna de verdad
	var va := move_toward(p.horizontal_velocity().dot(dir), tope, 16.0 * dt) if x > x0 else minf(v, maxf(tope, 0.45))
	va = maxf(va, 0.35)
	x += va * dt
	if x < x_suelta and pide < 0.2 and _sigue > 0.0:
		_sigue = 0.0
		_segundo(false)
	var g := p.global_position
	var lat := g - canto
	lat -= dir * lat.dot(dir)
	lat.y = 0.0
	p.global_position = canto + lat + dir * x + Vector3.UP * y_en(x)
	p.velocity = dir * va
	p._turn_facing(dir, 9.0, dt)
	if x >= x_fin:
		act = false
		p.velocity = dir * (maxf(va, minf(v, 5.2) * 0.85) if pide > 0.2 else 0.3)

## Botón en plena subida: el paso se corta con el cuerpo ya apoyado arriba (el modelo termina de llegar en unas décimas).
func corta() -> void:
	if not act:
		return
	act = false
	if x > x_sube + 0.02:
		p.canto_vis = clampf(p.canto_vis + alto - y_en(x), 0.0, 0.6)
		p.global_position += dir * maxf(-0.1 - x, 0.0)
		p.global_position.y = canto.y + alto
