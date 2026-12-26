class_name Escalada
extends RefCounted
## ESCALADA RÁPIDA: agarrar tuberías, cornisas y barandillas y seguir subiendo sin pararse. Cada movimiento es una lista de
## apoyos (a qué mano o pie le toca, dónde y cuándo) y el camino de la cadera; BodyRig pone el cuerpo encima (EscaladaPose).
##   agarre · sube (dominada, codos encima, pie arriba) · alcanza (al siguiente agarre, también en la pared de al lado) ·
##   salva (barandilla: pies en la base y pasa encogido) · pasa (mano y pie a la pared lateral) · salta (a la pared contraria)

const REPOSO := 0.93                   # altura de la cadera de pie
const ANCHO := 0.25                    # separación de cada mano respecto al centro
const ALCANCE := 2.62                  # de los pies al agarre más alto al que se llega estirándose y empujando
var p: PlayerController
var m := {}                            # movimiento en marcha
var t := 0.0
var agarre := {}                       # donde está agarrado o de pie: {e, n, hondo, pared, libre}
var ini := {}                          # lo rellena BodyRig: por dónde iban manos, pies y cadera al empezar
var ultima := 0                        # contador de movimientos (BodyRig sabe que empieza otro)

func _init(jugador: PlayerController) -> void:
	p = jugador

func activa() -> bool:
	return not m.is_empty() and p.state == PlayerController.State.CLIMB_UP

func fase() -> float:
	return clampf(t / maxf(float(m.get("dur", 1.0)), 0.01), 0.0, 1.0)

# ------------------------------------------------------------------ buscar agarres

## El agarre más alto de la pared que hay hacia dir entre dos alturas. {e: arista, n: normal, hondo: fondo de la repisa,
## pared: hay pared (o barrotes) detrás, libre: cabe de pie, fino: grosor si es una barra o valla (0 si no)}
func busca(pie: Vector3, dir: Vector3, y0: float, y1: float, lejos: float) -> Dictionary:
	var d3 := ObstacleSensor.flat(dir).normalized()
	if d3 == Vector3.ZERO:
		return {}
	var antes := INF
	var y := y1
	while y >= y0 - 0.001:
		var o := Vector3(pie.x, pie.y + y, pie.z)
		var h: Dictionary = p.sensor.ray(o, o + d3 * lejos)
		var d := INF
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.5:
			d = ObstacleSensor.flat((h.position as Vector3) - o).length()
		if d < INF and antes > d + 0.045:
			var a := _arista(h, d3)
			if not a.is_empty() and float(a.e.y) >= pie.y + y0 - 0.05:
				return _centra(a)
		antes = d
		y -= 0.05
	return {}

## En un rincón el agarre se aparta de la pared de al lado para que quepan el hombro y la rodilla.
const HUECO := 0.40
func _centra(a: Dictionary) -> Dictionary:
	var n: Vector3 = a.n
	var tg := n.cross(Vector3.UP).normalized()
	var o: Vector3 = (a.e as Vector3) + n * 0.45 - Vector3.UP * 0.5
	var mas: Dictionary = p.sensor.ray(o, o + tg * HUECO)
	var menos: Dictionary = p.sensor.ray(o, o - tg * HUECO)
	if mas.is_empty() == menos.is_empty():
		return a
	var h: Dictionary = menos if mas.is_empty() else mas
	var s := 1.0 if mas.is_empty() else -1.0
	var va := tg * s * (HUECO - o.distance_to(h.position))
	var c: Vector3 = (a.e as Vector3) + va + n * 0.3 - Vector3.UP * 0.02
	var h2: Dictionary = p.sensor.ray(c, c - n * 0.5)
	if h2.is_empty() or absf((h2.normal as Vector3).y) > 0.5:
		return a
	var b := _arista(h2, -n)
	return b if not b.is_empty() and absf(float(b.e.y) - float(a.e.y)) < 0.05 else a

func _arista(h: Dictionary, d3: Vector3) -> Dictionary:
	var n := ObstacleSensor.flat(h.normal).normalized()
	if n == Vector3.ZERO or d3.dot(-n) < 0.45:
		return {}
	var q: Vector3 = (h.position as Vector3) - n * 0.025
	var tapa: Dictionary = p.sensor.ray(q + Vector3.UP * 0.12, q - Vector3.UP * 0.12)
	if tapa.is_empty() or (tapa.normal as Vector3).y < 0.6:
		return {}
	var e := Vector3(h.position.x, tapa.position.y, h.position.z)
	var tg := n.cross(Vector3.UP)
	# Fondo hasta lo primero que estorba encima (pared o barrotes)
	var hondo := 1.2
	for lado in [-0.1, 0.1]:
		for alto in [0.22, 0.6]:
			var o: Vector3 = e + n * 0.2 + tg * float(lado) + Vector3.UP * float(alto)
			hondo = minf(hondo, p.sensor.bola(o, o - n * 1.4, 0.1) - 0.1)      # radio menos lo que arranca por fuera
	var pared := hondo < 0.62
	# Grosor: valla, barra o muro fino (al otro lado no hay repisa)
	var fino := 0.0
	var k := 0.05
	while k <= 0.5:
		var o2 := e - n * k
		if p.sensor.ray(o2 + Vector3.UP * 0.1, o2 - Vector3.UP * 0.1).is_empty():
			fino = k
			break
		k += 0.05
	var de_pie: Vector3 = e + n * _fuera(hondo, pared)
	var libre: bool = p.sensor.ray(de_pie + Vector3.UP * 0.15, de_pie + Vector3.UP * 1.7).is_empty()
	return {"e": e, "n": n, "hondo": maxf(hondo, 0.0), "pared": pared, "libre": libre, "fino": fino if not pared else 0.0}

## A qué distancia de la arista (hacia fuera) queda la cadera de pie sobre el agarre.
func _fuera(hondo: float, pared: bool) -> float:
	return maxf(-hondo + 0.19, -hondo * 0.5) if pared else -0.40

# ------------------------------------------------------------------ entradas desde el controlador

## Salto en carrera de frente a una pared alta, empujando hacia ella: el primer pie la pisa sin volver a pulsar.
func pisa_muro() -> bool:
	if p.tricks.air_time > 0.45 or p.wall_cooldown > 0.0 or p.velocity.y < -0.5 or p.intent.flick != Vector2.ZERO or p.flip_over_q:
		return false
	var h := p.sensor.probe_front_wall(p.global_position, p.wish_dir(), 0.62, 1.0)
	return not h.is_empty() and p.wish_dir().normalized().dot(-ObstacleSensor.flat(h.normal).normalized()) > 0.95

## Subiendo la pared: engancha una tubería o cornisa que el agarre normal no ve.
func al_vuelo(n: Vector3) -> bool:
	if p.intent.flick != Vector2.ZERO or p.ledge_cooldown > 0.0 or p.wish_dir().dot(-n) < 0.4:
		return false
	var a := busca(p.global_position, -n, 1.5, 2.2, 0.75)
	if a.is_empty() or not a.pared or float(a.hondo) < 0.04:
		return false
	_agarra(a)
	return true

## Colgado, de pie en una cornisa o subiendo la pared, y SALTO: elige el movimiento.
func salto() -> bool:
	var n: Vector3 = agarre.n
	var w := p.wish_dir()
	if w.length() > 0.3 and w.dot(n) > 0.35:
		return salta(w)
	if de_pie():
		return _siguiente(w)
	if agarre.libre:
		_sube(agarre)
		return true
	return _siguiente(w)

func de_pie() -> bool:
	return String(m.get("tipo", "")) == "cornisa"

## Desde el colgado normal, empujando hacia la pared: misma dominada rápida.
func desde_colgado() -> bool:
	if not p.hang.has("esc"):
		if p.wish_dir().dot(-(p.hang.normal as Vector3)) < 0.5:
			return false
		var a := busca(p.global_position, -(p.hang.normal as Vector3), 1.7, 2.4, 0.8)
		if a.is_empty() or not a.libre or float(a.fino) > 0.0:
			return false
		agarre = a
		_sube(a)
		return true
	agarre = p.hang.esc
	return salto()

func _siguiente(w: Vector3) -> bool:
	var pie := p.global_position
	var n: Vector3 = agarre.n
	var tg := n.cross(Vector3.UP).normalized()
	var dirs := [-n]
	# La pared de al lado también vale: primero hacia donde empuja el joystick
	var s := 1.0 if w.dot(tg) >= 0.0 else -1.0
	if absf(w.dot(tg)) > 0.4:
		dirs = [tg * s, -n, -tg * s]
	else:
		dirs = [-n, tg * s, -tg * s]
	var y0 := 0.75 if de_pie() else 2.35
	var y1 := ALCANCE if de_pie() else 2.95
	for d: Vector3 in dirs:
		var a := busca(pie, d, y0, y1, 0.8 if d == -n else 1.15)
		if a.is_empty() or (a.e as Vector3).distance_to(agarre.e) < 0.3:
			continue
		if float(a.e.y) - pie.y < 1.4:
			if float(a.fino) > 0.0:
				_salva(a)
			elif a.libre:
				_sube(a)
			else:
				continue
		else:
			_alcanza(a)
		return true
	return false

## Pared lateral mientras sube la de frente: mano y pie a ella, y de ahí a la contraria.
func pared_lateral(n: Vector3) -> bool:
	var w := p.wish_dir()
	var tg := n.cross(Vector3.UP).normalized()
	if absf(w.dot(tg)) < 0.55:
		return false
	var d := tg * signf(w.dot(tg))
	var o := p.global_position + Vector3.UP * 1.3
	var h: Dictionary = p.sensor.ray(o, o + d * 1.5)
	if h.is_empty() or absf((h.normal as Vector3).y) > 0.3:
		return false
	_pasa(h, n)
	return true

## Salto a un agarre que está enfrente o al lado (dando la vuelta en el aire).
func salta(dir: Vector3) -> bool:
	var a := _enfrente(dir)
	if a.is_empty():
		return false
	_salta(a)
	return true

func _enfrente(dir: Vector3) -> Dictionary:
	var d := ObstacleSensor.flat(dir).normalized()
	for giro in [0.0, 0.3, -0.3, 0.6, -0.6]:
		var a := busca(p.global_position + d * 0.5, d.rotated(Vector3.UP, float(giro)), 1.1, 3.0, 3.4)
		if not a.is_empty() and (agarre.is_empty() or (a.e as Vector3).distance_to(agarre.e) > 0.9):
			return a
	return {}

# ------------------------------------------------------------------ movimientos

func _cad() -> Vector3:
	return p.global_position + Vector3.UP * REPOSO

func _empieza(tipo: String, dur: float, cad: Array, ex: Dictionary, nombre := "") -> void:
	var c0 := _cad()
	cad.push_front([0.0, c0, 0.0])
	m = {"tipo": tipo, "dur": dur, "cad": cad, "ex": ex, "mira0": p.facing, "mira": p.facing}
	t = 0.0
	ultima += 1
	ini = {}
	p.climb = {"esc": true, "from": p.global_position, "to": p.global_position, "duration": dur, "top_y": p.global_position.y, "normal": agarre.get("n", -p.facing)}
	p.velocity = Vector3.ZERO
	p.jump_buffer = 0.0
	p.tricks.reset("ledge", 0.0)
	p._set_state(PlayerController.State.CLIMB_UP)
	if nombre != "":
		p._emit_move(nombre, 1.0, {})

## Mano o pie: [cuándo se despega, cuándo llega, punto, cómo]. Cómo: agarra, palma, puntera (pie en pared), planta (pie encima), aire (respecto a la cadera)
func _mano(e: Vector3, n: Vector3, s: float) -> Vector3:
	return e - n.cross(Vector3.UP) * s * ANCHO - n * 0.04 + Vector3.UP * 0.033

## Camino de un pie por encima de la barandilla: atrás, arriba, por encima y al otro lado.
func _encima(e: Vector3, n: Vector3, lado: Vector3) -> Array:
	var up := Vector3.UP
	return [e + lado + n * 0.36 - up * 0.24, e + lado + n * 0.24 + up * 0.08, e + lado + up * 0.19, e + lado - n * 0.32 - up * 0.02]

func _pared(e: Vector3, n: Vector3, s: float, baja: float, ancho := 0.1) -> Vector3:
	return e - n.cross(Vector3.UP) * s * ancho + n * 0.15 - Vector3.UP * baja

## Colgado: brazos doblados, un pie alto apoyado con la rodilla arriba y la otra pierna estirada empujando abajo.
func _agarra(a: Dictionary) -> void:
	agarre = a
	var e: Vector3 = a.e
	var n: Vector3 = a.n
	_empieza("agarra", 0.24, [[1.0, e + n * 0.5 - Vector3.UP * 0.80, 0.1]], {
		"hr": [[0.0, 0.55, _mano(e, n, 1.0), "agarra"]], "hl": [[0.0, 0.8, _mano(e, n, -1.0), "agarra"]],
		"fr": [[0.1, 1.0, _pared(e, n, 1.0, 1.0), "puntera"]], "fl": [[0.0, 1.0, _pared(e, n, -1.0, 1.42), "puntera"]]}, "Cat Leap")
	m.mira = -n

## Dominada sin parar: rodilla arriba, codos por encima, pecho sobre el borde, empuje y pie a la repisa.
func _sube(a: Dictionary) -> void:
	agarre = a
	var e: Vector3 = a.e
	var n: Vector3 = a.n
	var tg := n.cross(Vector3.UP).normalized()
	var fu := _fuera(a.hondo, a.pared)
	var arriba := Vector3.UP
	var bajo := (e.y - _cad().y) < 0.35          # ya está casi a la altura: no hace falta la dominada
	var cad := [[0.30, e + n * 0.47 - arriba * 0.42, 0.15], [0.52, e + n * 0.45 + arriba * 0.02, 0.48],
		[0.74, e + n * (maxf(fu, 0.0) * 0.5 + 0.20) + arriba * 0.38, 0.75 if not a.pared else 0.30], [1.0, e + n * fu + arriba * (REPOSO - 0.05), 0.12]]
	if bajo:
		cad = [[0.35, e + n * 0.42 + arriba * 0.12, 0.42], [0.70, e + n * (fu * 0.5 + 0.10) + arriba * 0.45, 0.6 if not a.pared else 0.25], [1.0, e + n * fu + arriba * (REPOSO - 0.05), 0.12]]
	var pisa := n * (minf(fu, 0.0) + (0.0 if a.pared else 0.05)) if not a.pared else -n * minf(float(a.hondo) * 0.5, 0.12)
	var sube := {"hl": [[0.0, 0.10, _mano(e, n, -1.0), "agarra"]], "hr": [[0.0, 0.10, _mano(e, n, 1.0), "agarra"]],
		"fr": [[0.0, 0.18, _pared(e, n, 1.0, 0.86, 0.14), "puntera"], [0.46, 0.68, e - tg * 0.13 + pisa + arriba * 0.05, "planta"]],
		"fl": [[0.10, 0.36, _pared(e, n, -1.0, 1.05), "puntera"], [0.40, 0.66, tg * 0.13 + n * 0.12 - arriba * 0.74, "aire"], [0.66, 0.98, e + tg * 0.12 + pisa + arriba * 0.05, "planta"]]}
	if a.pared:
		var pasamanos := busca(e + n * 0.3, -n, 0.75, 1.3, 1.0)
		var cara := e - n * float(a.hondo)       # de pie en la cornisa: palmas en la pared, a la altura del pecho
		sube.hr.append([0.57, 0.92, cara - tg * 0.24 + arriba * 1.20 + n * 0.03, "palma"] if pasamanos.is_empty() else [0.57, 0.90, _mano(pasamanos.e, n, 1.0), "agarra"])
		sube.hl.append([0.64, 1.0, cara + tg * 0.26 + arriba * 1.14 + n * 0.03, "palma"] if pasamanos.is_empty() else [0.64, 0.98, _mano(pasamanos.e, n, -1.0), "agarra"])
	else:
		sube.hr.append([0.66, 1.0, -tg * 0.26 - n * 0.20 + arriba * 0.12, "aire"])
		sube.hl.append([0.60, 1.0, tg * 0.26 - n * 0.30 + arriba * 0.24, "aire"])
	_empieza("sube", 0.62 if bajo else 0.86, cad, sube, "Climb Up")
	m.mira = -n

## De pie en la cornisa o colgado: estira un brazo, luego el otro, empuja con la pierna y el pie va a la pared del agarre nuevo.
func _alcanza(a: Dictionary) -> void:
	var e: Vector3 = a.e
	var n: Vector3 = a.n
	var desde := agarre
	var tg := n.cross(Vector3.UP).normalized()
	var cruza := n.dot(desde.n) < 0.7
	# primero la mano del lado del agarre
	var prim := "r" if p.facing.cross(Vector3.UP).dot(e - _cad()) >= 0.0 else "l"
	var seg := "l" if prim == "r" else "r"
	var sp := 1.0 if prim == "r" else -1.0
	var colg := e + n * 0.46 - Vector3.UP * 0.78
	var c0 := _cad()
	var ex := {"h" + prim: [[0.05, 0.42, _mano(e, n, sp), "agarra"]], "h" + seg: [[0.30, 0.80, _mano(e, n, -sp), "agarra"]],
		"f" + prim: [[0.30, 0.66, _pared(e, n, sp, 0.98, 0.12), "puntera"]], "f" + seg: [[0.62, 1.0, _pared(e, n, -sp, 1.32), "puntera"]]}
	agarre = a
	_empieza("alcanza", 0.62 if cruza else 0.5, [[0.18, c0 - Vector3.UP * 0.07 + n * 0.02, 0.05], [0.55, c0.lerp(colg, 0.5) + n * 0.05 + Vector3.UP * 0.06, 0.0], [1.0, colg, 0.12]], ex, "Speed Climb")
	m.mira = -n
	m.sigue = p.wish_dir().length() > 0.3

## Barandilla: manos en el pasamanos, un pie en la base, sube y pasa encogido al otro lado.
func _salva(a: Dictionary) -> void:
	var e: Vector3 = a.e
	var n: Vector3 = a.n
	var tg := n.cross(Vector3.UP).normalized()
	var up := Vector3.UP
	var otro := e - n * (float(a.fino) + 0.55)
	var hay: Dictionary = p.sensor.ray(otro + up * 0.3, otro - up * 2.4)
	var caida: float = float(hay.position.y) if not hay.is_empty() else e.y - 1.2
	var c0 := _cad()
	var base: float = p.global_position.y
	agarre = a
	var medio := lerpf(base, e.y, 0.45)
	_empieza("salva", 0.92, [[0.22, Vector3(c0.x, lerpf(c0.y, e.y, 0.3), c0.z) + n * 0.03, 0.25], [0.46, e + n * 0.22 + up * 0.26, 0.70],
		[0.60, e - n * 0.01 + up * 0.58, 0.85], [0.72, e - n * 0.22 + up * 0.56, 0.75], [0.86, e - n * 0.44 + up * 0.22, 0.42], [1.0, Vector3(otro.x, maxf(caida + REPOSO - 0.12, e.y - 0.4), otro.z), 0.15]], {
		"hr": [[0.0, 0.14, _mano(e, n, 1.0), "agarra"], [0.50, 0.78, -tg * 0.30 - n * 0.30 + up * 0.10, "aire"], [0.78, 1.0, -tg * 0.30 - n * 0.16 + up * 0.10, "aire"]],
		"hl": [[0.04, 0.20, _mano(e, n, -1.0), "agarra"], [0.53, 0.82, tg * 0.32 - n * 0.26 + up * 0.12, "aire"], [0.82, 1.0, tg * 0.30 - n * 0.10 + up * 0.10, "aire"]],
		"fr": [[0.10, 0.28, Vector3(e.x, medio, e.z) + n * 0.12 - tg * 0.12, "puntera"], [0.32, 0.70, _encima(e, n, -tg * 0.13), "paso"], [0.70, 1.0, -tg * 0.10 - n * 0.16 - up * 0.80, "aire"]],
		"fl": [[0.26, 0.74, _encima(e, n, tg * 0.13), "paso"], [0.74, 1.0, tg * 0.12 + n * 0.02 - up * 0.80, "aire"]]}, "Rail Vault")
	m.mira = -n
	m.suelo = caida

## De la pared de frente a la lateral: las palmas y un pie llegan a ella ganando altura; enseguida empuja hacia la contraria.
func _pasa(h: Dictionary, n0: Vector3) -> void:
	var n := ObstacleSensor.flat(h.normal).normalized()
	var tg := n.cross(Vector3.UP).normalized()
	var up := Vector3.UP
	var q: Vector3 = (h.position as Vector3)
	q += n0 * 0.16                               # separado del rincón: caben los dos brazos
	q.y = p.global_position.y + 0.45
	agarre = {"e": q + up * 1.9, "n": n, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	_empieza("pasa", 0.40, [[0.5, q.lerp(_cad(), 0.45) + up * 0.62 + n * 0.1, 0.05], [1.0, q + n * 0.48 + up * REPOSO, 0.1]], {
		"hr": [[0.0, 0.34, Vector3(0.24, 0.52, 0.32), "cuerpo"], [0.34, 0.74, q - tg * 0.20 + up * 1.46 + n * 0.03, "palma"]],
		"hl": [[0.0, 0.36, Vector3(-0.26, 0.60, 0.30), "cuerpo"], [0.36, 0.80, q + tg * 0.20 + up * 1.58 + n * 0.03, "palma"]],
		"fr": [[0.15, 0.80, q - tg * 0.10 + up * 0.52 + n * 0.12, "puntera"]], "fl": [[0.40, 1.0, q + tg * 0.12 + up * 0.18 + n * 0.12, "puntera"]]}, "Tic Tac")
	m.mira = -n

## Empuje con la pierna, media vuelta en el aire mirando al agarre y llegada con las dos manos y los pies por delante.
func _salta(a: Dictionary) -> void:
	var de := agarre
	var e: Vector3 = a.e
	var n: Vector3 = a.n
	var n0: Vector3 = de.get("n", -p.facing)
	var tg0 := n0.cross(Vector3.UP).normalized()
	var tg := n.cross(Vector3.UP).normalized()
	var up := Vector3.UP
	var c0 := _cad()
	var colg := e + n * 0.55 - up * 0.80
	var dist := ObstacleSensor.flat(colg - c0).length()
	var dur := 0.30 + clampf(dist / 4.6, 0.32, 0.8)
	var vuelo := dur - 0.30                       # la parábola que hace un cuerpo en ese tiempo
	var sa := 0.30 / dur * 0.6
	var medio := c0.lerp(colg, 0.5) + up * minf(9.81 * vuelo * vuelo / 8.0, 0.55)
	var giro := signf(n0.cross(-n).y + 0.001)
	var pi := "r" if giro > 0.0 else "l"          # empuja la pierna de fuera del giro; la otra abre el paso
	var otra := "l" if pi == "r" else "r"
	var sp := 1.0 if pi == "r" else -1.0
	agarre = a
	_empieza("salta", dur, [[sa, c0 + n0 * 0.10 - up * 0.10, 0.1], [(sa + 0.86) * 0.5, medio, 0.05], [0.86, colg + up * 0.05, -0.05], [1.0, colg, 0.1]], {
		"h" + otra: [[sa * 0.6, sa + 0.16, Vector3(-sp * 0.46, 0.50, 0.20), "cuerpo"], [0.52, 0.88, _mano(e, n, -sp), "agarra"]],
		"h" + pi: [[sa * 0.8, sa + 0.20, Vector3(sp * 0.50, 0.40, 0.06), "cuerpo"], [0.62, 0.92, _mano(e, n, sp), "agarra"]],
		"f" + pi: [[sa + 0.12, 0.60, -tg * sp * 0.12 + n * 0.18 - up * 0.72, "aire"], [0.70, 1.0, _pared(e, n, sp, 1.36), "puntera"]],
		"f" + otra: [[0.02, sa + 0.12, -n * 0.40 - up * 0.42 + tg0 * 0.02, "aire"], [0.62, 0.90, _pared(e, n, -sp, 1.05), "puntera"]]}, "Cat Leap 180")
	m.mira = -n
	m.giro = giro
	m.gira = [sa * 0.4, 0.74]

# ------------------------------------------------------------------ avance

func tick(dt: float) -> void:
	t += dt
	var s := fase()
	var c := cadera(s)
	p.global_position = c[0] - Vector3.UP * REPOSO
	p.velocity = Vector3.ZERO
	var g: Array = m.get("gira", [0.1, 0.8])
	var k := smoothstep(float(g[0]), float(g[1]), s)
	var a0 := atan2(-(m.mira0 as Vector3).x, -(m.mira0 as Vector3).z)
	var a1 := atan2(-(m.mira as Vector3).x, -(m.mira as Vector3).z)
	var da := wrapf(a1 - a0, -PI, PI)
	if absf(da) > 2.6 and m.has("giro") and signf(da) != float(m.giro):
		da += TAU * float(m.giro)
	p.facing = Vector3.FORWARD.rotated(Vector3.UP, a0 + da * k)
	var tipo: String = m.tipo
	if tipo == "cornisa":
		_en_cornisa()
		return
	if tipo == "trepa":
		p.trepar.tick(s)
		return
	# SALTO pulsado antes de acabar: se guarda y el siguiente movimiento sale sin pausa
	if p.jump_buffer > 0.0 and s > 0.35:
		m.otra = true
		p.jump_buffer = 0.0
	if p.intent.flick != Vector2.ZERO and tipo in ["agarra", "sube"] and s < 0.6:
		_mortal()
		return
	if s >= 1.0:
		_acaba(tipo)

func _mortal() -> void:
	var n: Vector3 = agarre.n
	p.velocity = n * 2.6 + Vector3.UP * 6.2
	p.ledge_cooldown = 0.45
	p._enter_air("ledge")
	p.tricks.takeoff_kind = "wall"
	p.tricks.apply_flick(p.intent.flick)

func _acaba(tipo: String) -> void:
	var sigue: bool = m.get("otra", false)
	match tipo:
		"lado":
			if sigue:
				p.jump_buffer = 0.1
				_cuelga()
			elif not p.trepar.sigue_cornisa():
				_cuelga()
		"agarra", "alcanza", "salta":
			if (sigue or m.get("sigue", false)) and agarre.libre and float(agarre.fino) <= 0.0:
				_sube(agarre)
			elif sigue and _siguiente(p.wish_dir()):
				pass
			else:
				_cuelga()
		"sube":
			if agarre.pared:
				if sigue and _siguiente_de_pie():
					return
				_cornisa()
			else:
				p.velocity = -(agarre.n as Vector3) * (3.6 if p.wish_dir().length() > 0.3 else 0.8)
				_suelta_suelo()
		"salva":
			p.velocity = -(agarre.n as Vector3) * (3.4 if p.wish_dir().length() > 0.3 else 1.5)
			if p.global_position.y - float(m.suelo) < 0.3:
				_suelta_suelo()
			else:
				p.velocity.y = -1.0
				p.ledge_cooldown = 0.5
				p._enter_air("vault")
		"pasa":
			var a := _enfrente(agarre.n)
			if not a.is_empty():
				_salta(a)
				return
			p.velocity = (agarre.n as Vector3) * 2.6 + Vector3.UP * 4.4      # nada enfrente: sale empujando
			p.facing = agarre.n
			p.ledge_cooldown = 0.3
			p._enter_air("wall")
			p.tricks.takeoff_detail = "tictac"

func _suelta_suelo() -> void:
	p.climb = {}
	p._set_state(PlayerController.State.GROUND)

func _cuelga() -> void:
	var e: Vector3 = agarre.e
	var n: Vector3 = agarre.n
	p.hang = {"top_y": e.y, "normal": n, "wall_point": e, "can_stand": agarre.libre, "esc": agarre}
	p.global_position = Vector3(e.x, e.y - PlayerController.HANG_REACH, e.z) + n * (PlayerController.CAPSULE_RADIUS + 0.05)
	p.facing = -n
	p._set_state(PlayerController.State.HANG)

func _cornisa() -> void:
	m = {"tipo": "cornisa", "dur": 1.0, "cad": [[0.0, _cad(), 0.12], [1.0, _cad(), 0.12]], "ex": m.ex, "fijo": true, "mira0": p.facing, "mira": p.facing}
	t = 0.0

func _siguiente_de_pie() -> bool:
	var antes := m
	m = {"tipo": "cornisa"}
	if _siguiente(p.wish_dir()):
		return true
	m = antes
	return false

func _en_cornisa() -> void:
	var n: Vector3 = agarre.n
	if p.intent.flick != Vector2.ZERO:
		_mortal()
		return
	if p.jump_buffer > 0.0:
		p.jump_buffer = 0.0
		if salto():
			return
		var w := p.wish_dir()
		p.velocity = (n * 4.2 + Vector3.UP * 4.6) if w.dot(n) > 0.35 else (w * 1.2 + Vector3.UP * 5.6)
		if w.dot(n) > 0.35:
			p.facing = n
		p.ledge_cooldown = 0.2
		p._enter_air("ledge")
		return
	if p.intent.action_pressed or p.intent.grab_pressed:
		p.ledge_cooldown = 0.5
		p.velocity = n * 1.0
		p._enter_air("fall")

## Cadera e inclinación del tronco en un instante: curva suave que pasa por los puntos.
func cadera(s: float) -> Array:
	var k: Array = m.cad
	var i := 0
	while i < k.size() - 2 and s > float(k[i + 1][0]):
		i += 1
	var a: Array = k[i]
	var b: Array = k[i + 1]
	var pre: Array = k[maxi(i - 1, 0)]
	var pos: Array = k[mini(i + 2, k.size() - 1)]
	var dt := maxf(float(b[0]) - float(a[0]), 0.001)
	var u := clampf((s - float(a[0])) / dt, 0.0, 1.0)
	var va := ((b[1] as Vector3) - (pre[1] as Vector3)) / maxf(float(b[0]) - float(pre[0]), 0.001) if i > 0 else Vector3.ZERO
	var vb := ((pos[1] as Vector3) - (a[1] as Vector3)) / maxf(float(pos[0]) - float(a[0]), 0.001) if i + 2 < k.size() else Vector3.ZERO
	var u2 := u * u
	var u3 := u2 * u
	var q: Vector3 = (a[1] as Vector3) * (2.0 * u3 - 3.0 * u2 + 1.0) + va * dt * (u3 - 2.0 * u2 + u) + (b[1] as Vector3) * (3.0 * u2 - 2.0 * u3) + vb * dt * (u3 - u2)
	return [q, lerpf(float(a[2]), float(b[2]), smoothstep(0.0, 1.0, u))]
