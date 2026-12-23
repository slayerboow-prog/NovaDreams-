class_name Escalera
extends RefCounted
## BAJAR ESCALERAS PISANDO PELDAÑOS. Vive dentro del PlayerController: encuentra la escalera que hay delante, elige los
## peldaños que se pisan y pone el ritmo. Joystick suave: de uno en uno, con saltitos alternando los pies. A tope: de tres
## en tres, una pierna cada vez, frenando lo que haga falta. La postura (pies, rodillas y tobillos) la pone AtletaEscalera.

const FUERTE := 0.75                   # joystick a partir del que va a zancadas
const T_UNO := 0.22                    # s entre apoyos, de uno en uno
const T_TRES := 0.28                   # s entre apoyos, de tres en tres
const FRENO := 11.0                    # m/s² al llegar corriendo
const BAJA_MAX := 0.72                 # más caída que esta en un solo apoyo ya no lo aguanta una pierna

var j: PlayerController
var act := false
var borde := Vector3.ZERO              # canto del primer peldaño (altura de arriba)
var dir := Vector3.FORWARD             # hacia abajo
var huella := 0.3
var alto := 0.17
var n := 0                             # peldaños que baja (0 = aún no se sabe)
var fijo := false                      # los datos vienen de la escalera del mundo (no hace falta mirar)
var apoyos := []                       # [distancia, altura, peldaño] en orden; el pie se alterna
var primero := 0                       # pie del apoyo 0: 0 izquierdo, 1 derecho
var de_tres := false
var _mira_en := 0

func _init(jugador: PlayerController) -> void:
	j = jugador

func s() -> float:
	return (j.global_position - borde).dot(dir)

func suelta() -> void:
	act = false

## Cada paso de física en el suelo. Devuelve la velocidad máxima (INF = sin límite).
func tick(vel: Vector3, fuerza: float) -> float:
	var v := vel.length()
	if not act:
		if fuerza < 0.1 or v < 0.3: return INF
		_mira_en -= 1
		if _mira_en > 0: return INF
		_mira_en = 4
		if not _busca(vel / v): return INF
	if v > 0.4 and vel.dot(dir) / v < 0.7 or fuerza < 0.1 and v < 0.3:
		act = false                        # se ha dado la vuelta, va de lado o se ha parado
		return INF
	de_tres = fuerza > FUERTE
	var x := s()
	while apoyos.size() < 3 or float(apoyos[-3][0]) < x:
		if not _otro(): break
	if x > float(apoyos[-1][0]) or absf(j.global_position.y - (borde.y - alto * clampf(x / huella + 1.0, 0.0, 99.0))) > alto * 2.0 + 0.4:
		act = false
		return INF
	var i := tramo(x)
	var largo: float = float(apoyos[i + 1][0]) - float(apoyos[i][0]) if i >= 0 and i + 1 < apoyos.size() else (huella * (salto() if de_tres else 1))
	var ritmo := maxf(largo, huella) / (T_TRES if largo > huella * 1.5 else T_UNO)
	return sqrt(ritmo * ritmo + 2.0 * FRENO * maxf(-x - 0.3, 0.0))

## Peldaños que baja cada apoyo a tope.
func salto() -> int:
	for k in [3, 2]:
		if alto * k <= BAJA_MAX: return k
	return 1

## Índice del último apoyo que ya ha quedado atrás.
func tramo(x: float) -> int:
	var i := -1
	for k in apoyos.size():
		if float(apoyos[k][0]) <= x: i = k
	return i

func _otro() -> bool:
	var u: Array = apoyos[-1]
	if n > 0 and int(u[2]) >= n:            # ya está abajo: un paso más para enlazar con la carrera
		if apoyos.size() > 1 and int(apoyos[-2][2]) >= n: return false
		apoyos.append([float(u[0]) + 0.7, u[1], n])
		return true
	var k := int(u[2]) + (salto() if de_tres else 1)
	if n > 0: k = mini(k, n)
	if not fijo:
		for q in range(int(u[2]) + 1, k + 1):
			var y := _suelo((q - 0.5) * huella)
			if absf(y - (borde.y - q * alto)) > alto * 0.5:      # ahí ya no hay otro peldaño: la escalera acaba en el anterior
				n = q - 1
				k = n
				break
		if k <= int(u[2]): return _otro() if n > 0 else false
	apoyos.append([(k - 0.5) * huella, borde.y - k * alto, k])
	return true

func _suelo(x: float) -> float:
	var p := borde + dir * x + dir.cross(Vector3.UP) * (j.global_position - borde).dot(dir.cross(Vector3.UP))
	p.y = j.global_position.y
	return j.sensor.ray(p + Vector3.UP * 0.4, p + Vector3.DOWN * 4.0).get("position", Vector3.DOWN * 999.0).y

func _busca(f: Vector3) -> bool:
	if not _del_mundo(f) and not _con_rayos(f): return false
	apoyos.clear()
	var x := s()
	var k := maxi(0, ceili(x / huella))
	if n > 0 and k >= n: return false
	# el último pie de arriba (o el peldaño donde está) y uno anterior, para que el otro venga de atrás
	var a := -0.12 if k == 0 else (k - 0.5) * huella
	apoyos = [[a - 0.6, borde.y - k * alto, k], [a, borde.y - k * alto, k]]
	primero = 1 if primero == 0 else 0
	act = true
	return true

func _del_mundo(f: Vector3) -> bool:
	for r in j.stair_runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		if a.y > b.y: var q := a; a = b; b = q
		var u := Vector3(a.x - b.x, 0, a.z - b.z)
		var largo := u.length()
		if largo < 0.8 or b.y - a.y < 0.4: continue
		u /= largo
		if f.dot(u) < 0.8: continue
		var c := maxi(int(round((b.y - a.y) / 0.25)), 1)       # los mismos peldaños que se ven (WorldKit.stairs)
		var h := largo / c
		var o := b + u * h
		var rel := j.global_position - o
		if absf(rel.dot(u.cross(Vector3.UP))) > float(r[2]) * 0.5 + 0.1 or c < 3: continue
		var x := rel.dot(u)
		if x < -3.2 or x > largo - h * 2.0: continue
		if absf(j.global_position.y - (b.y - (b.y - a.y) * clampf(x / largo, 0.0, 1.0))) > 0.5: continue
		borde = o; dir = u; huella = h; alto = (b.y - a.y) / c; n = c; fijo = true
		return true
	return false

func _con_rayos(f: Vector3) -> bool:
	var p := j.global_position
	var y := func(d: float) -> float:
		var q := p + f * d
		return j.sensor.ray(q + Vector3.UP * 0.4, q + Vector3.DOWN * 2.6).get("position", Vector3.DOWN * 999.0).y
	var y2: float = y.call(2.2)
	var y3: float = y.call(3.0)
	if y2 > p.y + 0.02 or y3 > minf(y2, p.y) - 0.14 or y3 < p.y - 2.6: return false
	var cantos := []
	var antes: float = y.call(0.0)
	for i in range(1, 66):
		var a: float = y.call(i * 0.06)
		if a < antes - 0.07:
			if antes - a > 0.32: break                      # eso es un borde, no un peldaño
			var lo := (i - 1) * 0.06
			var hi := i * 0.06
			for k in 3:
				var m := (lo + hi) * 0.5
				if float(y.call(m)) < antes - 0.05: hi = m
				else: lo = m
			cantos.append([hi, antes, antes - a])
		elif absf(a - antes) > 0.03: break                  # rampa o algo que sube
		antes = a
	if cantos.size() < 3: return false
	var h: float = (float(cantos[-1][0]) - float(cantos[0][0])) / (cantos.size() - 1)
	var b: float = (float(cantos[0][1]) - float(cantos[-1][1])) / (cantos.size() - 1)
	if h < 0.2 or h > 0.6: return false
	for i in cantos.size():
		if absf(float(cantos[i][0]) - float(cantos[0][0]) - h * i) > h * 0.25 or absf(float(cantos[i][2]) - b) > b * 0.25: return false
	# dirección exacta: perpendicular al canto
	dir = f
	var o: Vector3 = p + f * float(cantos[0][0])
	var g: Dictionary = j.sensor.ray(o + f * 0.15 + Vector3.UP * (float(cantos[0][1]) - p.y - b * 0.5), o - f * 0.3 + Vector3.UP * (float(cantos[0][1]) - p.y - b * 0.5))
	if not g.is_empty() and absf((g.normal as Vector3).y) < 0.2 and (g.normal as Vector3).dot(f) > 0.7:
		dir = Vector3(g.normal.x, 0, g.normal.z).normalized()
	huella = h * f.dot(dir); alto = b; n = 0; fijo = false
	borde = Vector3(o.x, float(cantos[0][1]), o.z)
	return true
