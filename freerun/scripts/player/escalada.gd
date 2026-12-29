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

# ------------------------------------------------------------------ tic tac entre dos paredes

const REB_HUECO := Vector2(1.35, 3.7)      # m entre las dos paredes para poder rebotar
const REB_LEJOS := 0.60                # de la pared a la cadera con la pierna apoyada
const REB_SUBE := 0.62                 # lo que se gana en cada rebote
const REB_ESPERA := 0.40               # s que aguanta la pierna en la pared: si no se vuelve a saltar, cae
const REB_ANTES := 0.20                # s antes de tocar en los que SALTO ya cuenta
var pie_reb := "r"

## Pared lisa que hay hacia d desde un punto (sirve si es casi vertical y no es de las que no se trepan)
func _lisa(o: Vector3, d: Vector3, lejos: float) -> Dictionary:
	var h: Dictionary = p.sensor.ray(o, o + d * lejos)
	if h.is_empty() or absf((h.normal as Vector3).y) > 0.25 or (h.normal as Vector3).dot(-d) < 0.8:
		return {}
	if h.collider is Node and (h.collider as Node).is_in_group("sin_trepar"):
		return {}
	return h

## En el aire hacia una pared cercana con otra enfrente: la recibe con una pierna y una mano.
func rebota() -> bool:
	var v := p.horizontal_velocity()
	if v.length() < 0.8 or p.wall_cooldown > 0.0:
		return false
	var d := v.normalized()
	var o := _cad()
	var h := _lisa(o, d, 0.95)
	if h.is_empty() or _lisa(o - Vector3.UP * 0.35, d, 1.1).is_empty() or _lisa(o + Vector3.UP * 0.7, d, 1.1).is_empty():
		return false
	var n := ObstacleSensor.flat(h.normal).normalized()
	var otra := _lisa(o, n, REB_HUECO.y)
	if otra.is_empty() or (h.position as Vector3).distance_to(otra.position) < REB_HUECO.x:
		return false
	pie_reb = "l" if v.cross(Vector3.UP).dot(n.cross(Vector3.UP)) > 0.0 and pie_reb == "r" else "r"
	_planta(h.position, n, true)
	return true

func _planta(q: Vector3, n: Vector3, llega: bool) -> void:
	var up := Vector3.UP
	var tg := n.cross(up).normalized()               # derecha del atleta mirando a la pared = -tg
	var pi := pie_reb
	var sp := 1.0 if pi == "r" else -1.0
	var cad := q + n * REB_LEJOS
	var base := Vector3(cad.x, _cad().y, cad.z)
	var b := Vector3(q.x, base.y, q.z)               # punto de la pared a la altura de la cadera
	agarre = {"e": b + up * 1.0, "n": n, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	var lib := "l" if pi == "r" else "r"
	var t0 := 0.22 if llega else 0.05
	_empieza("planta", REB_ESPERA, [[0.35, base + n * 0.02 - up * 0.05, 0.15], [1.0, base - n * 0.04 - up * 0.12, 0.2]], {
		"f" + pi: [[0.0, t0, b - tg * sp * 0.09 - up * 0.36 + n * 0.11, "puntera"]],
		"f" + lib: [[0.0, 0.4, Vector3(-sp * 0.13, -0.66, 0.06), "cuerpo"]],
		"h" + lib: [[0.0, t0 + 0.08, b + tg * sp * 0.20 + up * 0.58 + n * 0.03, "palma"]],
		"h" + pi: [[0.0, 0.45, Vector3(sp * 0.34, 0.34, 0.10), "cuerpo"]]}, "Tic Tac" if llega else "")
	m.mira = -n

## Empuja, media vuelta en el aire y a la pared contraria con la otra pierna, más arriba.
func _cruza() -> void:
	var n: Vector3 = agarre.n
	var up := Vector3.UP
	var tg := n.cross(up).normalized()
	var w := p.wish_dir()
	var alto := _enfrente(n)
	if not alto.is_empty() and float(alto.e.y) - p.global_position.y > 1.5 and bool(alto.libre):
		_salta(alto)                                  # hay un borde al que llegar: se cuelga de él
		return
	var c0 := _cad()
	var lado := tg * clampf(w.dot(tg), -1.0, 1.0) * 0.7      # con el joystick de lado se avanza por el callejón
	var o := c0 + up * REB_SUBE + lado
	var h := _lisa(o, n, REB_HUECO.y)
	if h.is_empty() or not p.sensor.ray(c0, o + up * 0.95).is_empty():
		p.velocity = n * 2.6 + up * 4.4
		p.facing = n
		p.wall_cooldown = 0.25
		p._enter_air("wall")
		p.tricks.takeoff_detail = "tictac"
		return
	var nn := ObstacleSensor.flat(h.normal).normalized()
	var de := pie_reb
	pie_reb = "l" if de == "r" else "r"
	var pi := pie_reb
	var sp := 1.0 if pi == "r" else -1.0
	var tn := nn.cross(up).normalized()
	var b: Vector3 = h.position
	var c1 := b + nn * REB_LEJOS
	var vuelo := clampf(ObstacleSensor.flat(c1 - c0).length() / 4.4, 0.24, 0.52)
	var dur := 0.13 + vuelo
	var sa := 0.13 / dur
	var arco := minf(9.81 * vuelo * vuelo / 8.0, 0.32)
	agarre = {"e": b + up * 1.0, "n": nn, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	_empieza("cruza", dur, [[sa, c0 + n * 0.16 + up * 0.10, 0.05], [(sa + 1.0) * 0.5, c0.lerp(c1, 0.5) + up * (0.05 + arco), 0.0], [1.0, c1, 0.15]], {
		"f" + de: [[sa + 0.06, 0.62, Vector3(-sp * 0.13, -0.62, -0.06), "cuerpo"]],
		"f" + pi: [[0.02, 0.45, Vector3(sp * 0.13, -0.52, 0.18), "cuerpo"], [0.55, 1.0, b - tn * sp * 0.09 - up * 0.36 + nn * 0.11, "puntera"]],
		"h" + de: [[0.05, sa + 0.22, Vector3(-sp * 0.40, 0.52, 0.22), "cuerpo"], [0.62, 1.0, b + tn * sp * 0.20 + up * 0.58 + nn * 0.03, "palma"]],
		"h" + pi: [[0.05, sa + 0.22, Vector3(sp * 0.46, 0.42, 0.12), "cuerpo"]]}, "Tic Tac")
	m.mira = -nn
	m.giro = 1.0 if de == "l" else -1.0              # abre la rodilla libre: la pierna que empuja queda por fuera
	m.gira = [sa * 0.5, 0.80]
	m.llega = b

## Cada fotograma del rebote. SALTO vale desde un poco antes de tocar; si se pulsa mucho antes o tarde, cae.
func _tick_rebote(s: float) -> void:
	var pulsa := p.jump_buffer > 0.0
	p.jump_buffer = 0.0
	if String(m.tipo) == "cruza":
		if pulsa:
			if (1.0 - s) * float(m.dur) <= REB_ANTES:
				m.otra = true
			else:
				m.pronto = true
		if s >= 1.0:
			var otra: bool = m.get("otra", false) and not m.get("pronto", false)
			var mal: bool = m.get("pronto", false)
			_planta(m.llega, agarre.n, false)
			m.otra = otra
			m.mal = mal
		return
	if p.intent.flick != Vector2.ZERO:
		_mortal()
		return
	if pulsa and not m.get("mal", false):
		m.otra = true
	if m.get("otra", false) and t > 0.09:
		_cruza()
	elif s >= 1.0:
		p.velocity = (agarre.n as Vector3) * 0.7
		p.wall_cooldown = 0.5
		p.ledge_cooldown = 0.3
		p._enter_air("fall")

# ------------------------------------------------------------------ giro contra el muro y verjas

const GIRO_RAP := 2.8                  # m/s: con menos carrera no hay giro en el muro

## WALL SPIN: rondada o rueda junto a un muro. Las palmas van a la pared y el cuerpo da la vuelta entera alrededor de ellas.
func giro_muro() -> bool:
	var v := p.horizontal_velocity()
	if v.length() < GIRO_RAP or p.wall_cooldown > 0.0:
		return false
	var d := v.normalized()
	var o := _cad()
	for a: float in [0.0, 0.7, -0.7, 1.35, -1.35]:
		var h := _lisa(o, d.rotated(Vector3.UP, a), 1.25)
		if h.is_empty():
			continue
		var n := ObstacleSensor.flat(h.normal).normalized()
		var tg := d - n * d.dot(n)
		if tg.length() < 0.35 or d.dot(n) > 0.1:
			continue                                 # de frente o alejándose: no es un giro
		tg = tg.normalized()
		var b: Vector3 = h.position
		b = b + tg * maxf(tg.dot(o - b), 0.0)
		var fin := o + tg * 1.7
		if _lisa(o + Vector3.UP * 0.7, -n, 1.6).is_empty() or _lisa(fin, -n, 1.9).is_empty() or not p.sensor.ray(o, fin + tg * 0.4).is_empty():
			continue                                 # muro bajo, que se acaba, o algo en medio
		if not p.sensor.ray(o, o + tg * 0.85 + Vector3.UP * 1.35).is_empty():
			continue
		_giro(b, n, tg, v.length())
		return true
	return false

func _giro(b: Vector3, n: Vector3, tg: Vector3, rap: float) -> void:
	var up := Vector3.UP
	var c0 := _cad()
	var z := 0.60                                  # de la pared a la cadera
	var q := Vector3(b.x, c0.y, b.z)
	var ma := q + tg * 0.85                          # donde se apoyan las manos
	var der := (-n).cross(up).normalized()
	var s := signf(der.dot(tg))                      # hacia qué lado del cuerpo va
	var baja := "r" if s > 0.0 else "l"              # mano de delante: abajo, dedos al suelo · la otra, arriba
	var alta := "l" if s > 0.0 else "r"
	agarre = {"e": ma + up, "n": n, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	var dur := clampf(1.02 - (rap - 3.0) * 0.04, 0.84, 1.02)
	_empieza("giro", dur, [[0.18, q + tg * 0.32 + n * z - up * 0.06, 0.25], [0.50, ma + n * (z + 0.03) + up * 0.42, 0.10], [0.80, ma + tg * 0.62 + n * (z + 0.05) + up * 0.12, 0.1], [1.0, ma + tg * 0.95 + n * (z + 0.08) - up * 0.10, 0.15]], {
		"h" + baja: [[0.02, 0.22, ma - tg * 0.02 + up * 0.02 + n * 0.03, "palma"], [0.66, 0.84, Vector3(s * 0.40, 0.36, 0.20), "rueda"], [0.86, 1.0, Vector3(s * 0.27, -0.02, 0.20), "rueda"]],
		"h" + alta: [[0.06, 0.32, ma - tg * 0.10 + up * 0.50 + n * 0.03, "palma"], [0.58, 0.80, Vector3(-s * 0.40, 0.40, 0.20), "rueda"], [0.82, 1.0, Vector3(-s * 0.26, 0.06, 0.26), "rueda"]],
		"f" + alta: [[0.10, 0.34, Vector3(-s * 0.42, -0.66, -0.12), "rueda"], [0.40, 0.62, Vector3(-s * 0.30, -0.58, 0.04), "rueda"], [0.70, 0.98, Vector3(-s * 0.10, -0.86, 0.06), "rueda"]],
		"f" + baja: [[0.20, 0.42, Vector3(s * 0.26, -0.56, -0.06), "rueda"], [0.44, 0.66, Vector3(s * 0.34, -0.62, 0.0), "rueda"], [0.72, 1.0, Vector3(s * 0.12, -0.84, 0.10), "rueda"]]}, "Wall Spin")
	m.mira = -n
	m.gira = [0.0, 0.22]
	m.vuelta = s
	m.sale = tg * clampf(rap * 0.85, 2.6, 5.5)

## Vuelta del cuerpo alrededor del eje que mira a la pared (rad).
func vuelta(s: float) -> float:
	return float(m.vuelta) * TAU * smoothstep(0.0, 1.0, clampf((s - 0.10) / 0.82, 0.0, 1.0)) if m.has("vuelta") else 0.0

const VERJA := Vector2(1.05, 1.5)       # altura de las verjas y barandillas que se pasan doblándose encima
const VERJA_FINA := 0.22

## GATE VAULT: el vientre se dobla sobre la verja, las piernas pasan estiradas por encima y cae mirando a ella, agarrado.
func verja(info: Dictionary, dir: Vector3) -> bool:
	var h: float = info.height
	if h < VERJA.x or h > VERJA.y or float(info.depth) > VERJA_FINA or absf(float(info.land_y) - p.global_position.y) > 0.5:
		return false
	var up := Vector3.UP
	var n := -dir
	var tg := n.cross(up).normalized()               # hacia la derecha de quien llega: -tg
	var e := p.global_position + dir * (float(info.dist) + float(info.depth) * 0.5)
	e.y = info.top_y
	var suelo: float = info.land_y
	agarre = {"e": e, "n": n, "hondo": float(info.depth), "pared": false, "libre": false, "fino": maxf(float(info.depth), 0.04)}
	var pa := func(x: float, lado: float, alto: float) -> Vector3: return e + n * x + tg * lado + up * alto
	var piso := func(x: float, lado: float) -> Vector3: return Vector3(e.x, suelo, e.z) + n * x + tg * lado + up * 0.09
	_empieza("verja", 1.18, [[0.18, pa.call(0.40, 0.0, -0.08), 0.35], [0.38, pa.call(0.12, 0.0, 0.20), 1.35], [0.60, pa.call(-0.06, 0.0, 0.27), 1.52], [0.80, pa.call(-0.38, 0.0, 0.00), 0.70], [1.0, Vector3(e.x, suelo + REPOSO - 0.08, e.z) - n * 0.50, 0.2]], {
		"hr": [[0.0, 0.16, pa.call(0.0, -0.20, 0.03), "agarra"], [0.44, 0.64, pa.call(0.0, 0.28, 0.03), "agarra"]],
		"hl": [[0.0, 0.18, pa.call(0.0, 0.16, 0.03), "agarra"], [0.66, 0.84, pa.call(0.0, -0.26, 0.03), "agarra"]],
		"fr": [[0.12, 0.34, Vector3(0.12, -0.84, -0.12), "tronco"], [0.40, 0.58, Vector3(0.16, -0.83, -0.16), "tronco"], [0.62, 0.80, Vector3(0.12, -0.66, 0.42), "tronco"], [0.80, 0.94, piso.call(-0.52, 0.11), "planta"]],
		"fl": [[0.16, 0.38, Vector3(-0.12, -0.80, -0.10), "tronco"], [0.42, 0.62, Vector3(-0.14, -0.78, -0.20), "tronco"], [0.66, 0.84, Vector3(-0.12, -0.64, 0.46), "tronco"], [0.84, 0.98, piso.call(-0.58, -0.11), "planta"]]}, "Gate Vault")
	m.mira = n
	m.giro = -1.0
	m.gira = [0.34, 0.80]
	return true

## Verja (o valla de barrotes, o malla) hacia d: tiene cuerpo por debajo del pasamanos. Los barrotes finos se buscan
## con varios rayos juntos, porque uno solo pasa entre ellos. {dist, height, top_y, depth, land_y, mount}
func mira_verja(d: Vector3, lejos: float, alto: Vector2) -> Dictionary:
	var pie := p.global_position
	var up := Vector3.UP
	var der := d.cross(up).normalized()
	var dist := INF
	for y: float in [0.45, 0.80]:
		for x: float in [0.0, 0.03, -0.03, 0.06, -0.06, 0.09, -0.09]:
			var o := pie + up * y + der * x
			var h: Dictionary = p.sensor.ray(o, o + d * lejos)
			if not h.is_empty() and absf((h.normal as Vector3).y) < 0.35:
				dist = minf(dist, (h.position - o).dot(d))
	if dist == INF:
		return {}
	var arriba := up * (alto.y + 0.25)
	var top := -INF
	var a := -1.0
	var b := -1.0
	var k := dist - 0.06
	while k < dist + 0.50:
		var q := pie + d * k
		var h: Dictionary = p.sensor.ray(q + arriba, q + up * 0.2)
		if not h.is_empty() and (h.normal as Vector3).y > 0.7:
			if a < 0.0: a = k
			b = k
			top = maxf(top, h.position.y)
		k += 0.02
	if a < 0.0 or b - a > VERJA_FINA or top - pie.y < alto.x or top - pie.y > alto.y:
		return {}
	var cima := Vector3(pie.x, top + 0.75, pie.z)
	if not p.sensor.ray(cima, cima + d * (b + 0.8)).is_empty():
		return {}
	var l := pie + d * (b + 0.7)
	var s: Dictionary = p.sensor.ray(Vector3(l.x, top + 0.3, l.z), Vector3(l.x, pie.y - 2.5, l.z))
	return {"dist": a, "height": top - pie.y, "top_y": top, "depth": b - a, "land_y": s.position.y if not s.is_empty() else -INF, "mount": false}

## Una barra con barrotes debajo no sirve para balancearse: las piernas los atravesarían.
func con_barrotes(barra: Vector3, d: Vector3) -> bool:
	var f := ObstacleSensor.flat(d).normalized()
	var der := f.cross(Vector3.UP).normalized()
	for x: float in [0.0, 0.03, -0.03, 0.06, -0.06, 0.09, -0.09]:
		var o := barra - Vector3.UP * 0.45 - f * 0.35 + der * x
		if not p.sensor.ray(o, o + f * 0.7).is_empty():
			return true
	return false

## SALTO parado o andando, ya junto a una verja (no una barra suelta: esa es para subirse encima).
func verja_cerca() -> bool:
	if p.horizontal_velocity().length() > PlayerController.AUTO_SLOW:
		return false
	var d := p.wish_dir()
	d = d.normalized() if d.length() > 0.3 else ObstacleSensor.flat(p.facing).normalized()
	var info := mira_verja(d, 1.35, VERJA)
	return not info.is_empty() and verja(info, d)

const ALTA := Vector2(1.45, 2.45)      # verjas que se pasan pisando el muro de al lado
## TIC TAC SOBRE LA VERJA: corriendo hacia una verja alta con un muro al lado, pisa el muro y pasa encogido por encima.
func sobre_verja(spd: float) -> bool:
	if spd < 3.0:
		return false
	var d := p.horizontal_velocity().normalized()
	var pie := p.global_position
	var up := Vector3.UP
	var info := mira_verja(d, 2.1, ALTA)
	if info.is_empty() or pie.y - float(info.land_y) > 1.0:
		return false
	var dist: float = info.dist
	var top: float = info.top_y
	var der := d.cross(up).normalized()
	var alto := pie.y + clampf(top - pie.y - 0.50, 1.20, 1.70)      # altura de la cadera al pisar el muro
	for s: float in [1.0, -1.0]:
		var o := pie + d * maxf(dist - 0.88, 0.30)
		o.y = alto
		var h := _lisa(o, der * s, 1.25)
		if h.is_empty() or _lisa(o + up * 0.3, der * s, 1.35).is_empty():
			continue
		_sobre(info, d, der, s, h)
		return true
	return false

func _sobre(info: Dictionary, d: Vector3, der: Vector3, s: float, h: Dictionary) -> void:
	var up := Vector3.UP
	var c0 := _cad()
	var q: Vector3 = h.position
	var n := ObstacleSensor.flat(h.normal).normalized()
	var top: float = info.top_y
	var e := p.global_position + d * (float(info.dist) + float(info.depth) * 0.5)
	var cerca := clampf(n.dot(c0 - q), 0.54, 0.66)
	var enc := q + n * (cerca + 0.10)                   # línea por la que pasa: algo separado del muro
	enc += d * d.dot(e - enc)
	var pi := "r" if s > 0.0 else "l"               # pisa la pierna del lado del muro
	var ot := "l" if s > 0.0 else "r"
	agarre = {"e": q + up, "n": n, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	var ce := Vector3(enc.x, top + 0.64, enc.z)
	var sb := (q + n * (cerca + 0.08)).lerp(ce, 0.42)   # primero sube, luego avanza: las piernas no se meten en la verja
	_empieza("sobre", 1.02, [[0.36, q + n * cerca, 0.15], [0.48, q + n * (cerca + 0.04) + d * 0.10 + up * 0.26, 0.10], [0.62, Vector3(sb.x, lerpf(q.y, ce.y, 0.86), sb.z), 0.22], [0.80, ce, 0.30], [1.0, ce + d * 0.72 - up * 0.12, 0.25]], {
		"f" + pi: [[0.08, 0.32, q - up * 0.42 + d * 0.04 + n * 0.11, "puntera"], [0.50, 0.70, Vector3(s * 0.12, -0.36, 0.30), "cuerpo"], [0.88, 1.0, Vector3(s * 0.12, -0.62, 0.28), "cuerpo"]],
		"f" + ot: [[0.10, 0.34, Vector3(-s * 0.12, -0.52, 0.24), "cuerpo"], [0.46, 0.66, Vector3(-s * 0.13, -0.36, 0.32), "cuerpo"], [0.87, 1.0, Vector3(-s * 0.13, -0.66, 0.16), "cuerpo"]],
		"h" + pi: [[0.04, 0.30, Vector3(s * 0.34, 0.62, 0.34), "cuerpo"], [0.42, 0.70, Vector3(s * 0.46, 0.78, 0.22), "cuerpo"], [0.78, 1.0, Vector3(s * 0.50, 0.44, 0.24), "cuerpo"]],
		"h" + ot: [[0.04, 0.30, Vector3(-s * 0.44, 0.50, 0.26), "cuerpo"], [0.42, 0.70, Vector3(-s * 0.58, 0.72, 0.14), "cuerpo"], [0.78, 1.0, Vector3(-s * 0.52, 0.40, 0.26), "cuerpo"]]}, "Tic Tac Over")
	m.mira = d
	m.sale = d * 3.3 - up * 1.3

## TIC TAC suelto (un muro o un poste): planta el pie de ese lado, la rodilla cede, empuja y sale con `sale`.
func tictac(q: Vector3, n: Vector3, d: Vector3, sale: Vector3) -> void:
	var up := Vector3.UP
	var c0 := _cad()
	var s := -1.0 if n.dot(p.facing.cross(up)) > 0.0 else 1.0        # 1: la pared queda a la derecha
	var pi := "r" if s > 0.0 else "l"
	var ot := "l" if s > 0.0 else "r"
	var b := Vector3(q.x, c0.y, q.z)
	var c1 := b + n * 0.50 - d * 0.06 + up * 0.05
	agarre = {"e": b + up, "n": n, "hondo": 0.0, "pared": true, "libre": false, "fino": 0.0}
	_empieza("tictac", 0.27, [[0.50, c1, 0.10], [1.0, c1 + n * 0.16 + d * 0.20 + up * 0.17, 0.05]], {
		"f" + pi: [[0.0, 0.30, b + d * 0.02 - up * 0.40 + n * 0.11, "puntera"]],
		"f" + ot: [[0.0, 0.55, Vector3(-s * 0.12, -0.62, 0.10), "cuerpo"], [0.6, 1.0, Vector3(-s * 0.12, -0.42, 0.30), "cuerpo"]],
		"h" + pi: [[0.0, 0.6, Vector3(s * 0.36, 0.34, 0.10), "cuerpo"], [0.6, 1.0, Vector3(s * 0.40, 0.44, 0.24), "cuerpo"]],
		"h" + ot: [[0.0, 0.6, Vector3(-s * 0.34, 0.36, 0.30), "cuerpo"], [0.6, 1.0, Vector3(-s * 0.42, 0.40, 0.14), "cuerpo"]]}, "Tic Tac")
	m.mira = d
	m.sale = sale

# ------------------------------------------------------------------ movimientos

func _cad() -> Vector3:
	return p.global_position + Vector3.UP * REPOSO

func _empieza(tipo: String, dur: float, cad: Array, ex: Dictionary, nombre := "") -> void:
	var c0 := _cad()
	if tipo in ["trepa", "agarra", "sube", "alcanza", "repisa"]:      # los que van por el aire duran lo que dura su parábola
		dur /= p.poderes.trepa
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
		"hr": [[0.0, 0.64, _mano(e, n, 1.0), "agarra"]], "hl": [[0.0, 0.8, _mano(e, n, -1.0), "agarra"]],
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
	if tipo in ["planta", "cruza"]:
		_tick_rebote(s)
		return
	# SALTO pulsado antes de acabar: se guarda y el siguiente movimiento sale sin pausa
	if p.jump_buffer > 0.0 and s > 0.35:
		m.otra = true
		p.trepar.n = agarre.get("n", p.trepar.n)
		m.otra_v = p.trepar.mando()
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
	if sigue and tipo in ["lado", "agarra", "alcanza", "salta"]:      # SALTO con el joystick a un lado: sigue lanzándose sin pararse
		p.trepar.n = agarre.n
		var v := p.trepar.mando()
		if p.trepar.salto_borde(v if v != Vector2.ZERO else m.get("otra_v", v)):
			return
	match tipo:
		"repisa":
			_cornisa()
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
		"tictac":
			p.velocity = m.sale
			p.facing = ObstacleSensor.flat(m.sale).normalized()
			p.wall_cooldown = 0.25
			p._enter_air("wall")
			p.tricks.takeoff_detail = "tictac"
		"sobre":
			p.velocity = m.sale
			p.wall_cooldown = 0.4
			p.ledge_cooldown = 0.5
			p._enter_air("vault")
		"giro":
			p.velocity = (m.sale as Vector3) - Vector3.UP * 0.6
			p.facing = (m.sale as Vector3).normalized()
			p.wall_cooldown = 0.35
			p.ledge_cooldown = 0.35
			p._enter_air("vault")
		"verja":
			p.velocity = -(agarre.n as Vector3) * 0.4
			p.ledge_cooldown = 0.5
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
		return
	p.trepar.n = n
	var v := p.trepar.mando()
	if v != Vector2.ZERO and t > 0.12:
		p.trepar.repisa(v.normalized())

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
