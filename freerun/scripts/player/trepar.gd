class_name Trepar
extends RefCounted
## ESCALADA LIBRE: agarrado a la pared se va a cualquier lado (arriba, abajo, a los lados, en diagonal y doblando esquinas)
## mientras haya donde poner manos y pies. Cada paso mueve una mano y el pie contrario: siempre quedan tres apoyos quietos.
## Los movimientos se escriben como los de Escalada (apoyos + camino de la cadera) y EscaladaPose pone el cuerpo.

const PASO := 0.42                     # lo que avanza el cuerpo en cada paso
const DYNO := 0.80                     # y con SALTO: impulso con las dos piernas
const FUERA := 0.41                    # cadera separada de la pared
const CEL := Vector2(0.27, 0.29)       # separación entre presas
const TRONCO := -0.16                  # cuelga de los brazos con los hombros atrás, sin pegarse a la piedra
const CORNISA := 0.40                  # paso de lado colgado de una cornisa
var p: PlayerController
var z: Escalada
var n := Vector3.ZERO                  # normal de la pared
var pos := {}                          # presa de cada mano y pie: {hl, hr, fl, fr}
var puente := {}                       # en un rincón, pie apoyado en la pared de al lado: {fr/fl: normal de esa pared}
var turno := 1                         # mano que toca mover: 1 derecha, -1 izquierda
var pasos := 0
var presas: TreparPresas

func _init(jugador: PlayerController) -> void:
	p = jugador
	z = jugador.escalada

func activa() -> bool:
	return z.activa() and String(z.m.get("tipo", "")).begins_with("trepa")

# ------------------------------------------------------------------ presas

func _tg() -> Vector3:
	return n.cross(Vector3.UP).normalized()      # hacia la izquierda del atleta

## Presa más cercana a un punto de la pared. Están siempre en el mismo sitio; solo valen donde hay pared de verdad.
func presa(ideal: Vector3, nn: Vector3, lejos := 0.34, evita := Vector3.INF) -> Vector3:
	var tg := nn.cross(Vector3.UP).normalized()
	var i0 := roundi(ideal.dot(tg) / CEL.x)
	var j0 := roundi(ideal.y / CEL.y)
	var lista := []
	for i in range(i0 - 1, i0 + 2):
		for j in range(j0 - 1, j0 + 2):
			var q := sitio(i, j, tg, ideal)
			var d := q.distance_to(ideal)
			if d < lejos and (evita == Vector3.INF or q.distance_to(evita) > 0.15):
				lista.append([d, q])
	lista.sort_custom(func(a, b): return a[0] < b[0])
	for c in lista:
		var h := toca(c[1], nn)
		if not h.is_empty():
			return h.position
	return Vector3.INF

static func sitio(i: int, j: int, tg: Vector3, cerca: Vector3) -> Vector3:
	var r := hash([i, j, roundi(tg.x * 9.0), roundi(tg.z * 9.0)])
	var u := (float(i) + (float(r % 100) / 100.0 - 0.5) * 0.5) * CEL.x
	var v := (float(j) + (float((r / 100) % 100) / 100.0 - 0.5) * 0.4) * CEL.y
	var q := cerca + tg * (u - cerca.dot(tg))
	q.y = v
	return q

func toca(q: Vector3, nn: Vector3) -> Dictionary:
	var h: Dictionary = p.sensor.ray(q + nn * 0.45, q - nn * 0.40)
	if h.is_empty() or absf((h.normal as Vector3).y) > 0.45 or ObstacleSensor.flat(h.normal).normalized().dot(nn) < 0.75:
		return {}
	if h.collider is Node and (h.collider as Node).is_in_group("sin_trepar"):
		return {}
	return h

# ------------------------------------------------------------------ entradas

## Segundo toque de SALTO en el aire delante de algo alto: se agarra al borde si llega y, si no, a la pared.
func agarra_delante() -> bool:
	var w := p.wish_dir()
	var d := w.normalized() if w.length() > 0.3 else p.facing
	var h := p.sensor.probe_front_wall(p.global_position, d, 1.05, 1.15)
	if h.is_empty():
		return false
	var nn := ObstacleSensor.flat(h.normal).normalized()
	if d.dot(-nn) < 0.8:
		return false
	var a := z.busca(p.global_position, -nn, 1.25, 2.75, 1.15)
	if not a.is_empty() and float(a.fino) <= 0.0 and (a.libre or float(a.hondo) >= 0.12):
		z._agarra(a)
		return true
	return empieza(nn, h.position)

## Se agarra a la pared donde está (hace falta sitio para las dos manos).
func empieza(nn: Vector3, punto: Vector3) -> bool:
	n = nn
	var c := z._cad()
	c += n * (n.dot(punto - c) + FUERA)
	var s := p.sensor.ground_below(c, 3.0)
	c.y = maxf(c.y, s + 0.98) if s > -INF else c.y
	var q := _cuatro(c)
	if q.is_empty():
		return false
	pos = q
	turno = 1
	pasos = 0
	_agarre()
	z._empieza("trepa", 0.30, [[1.0, c, TRONCO]], {"hr": [[0.0, 0.6, _asa(q.hr), "agarra"]], "hl": [[0.0, 0.85, _asa(q.hl), "agarra"]],
		"fr": [[0.15, 1.0, _pie(q.fr, "fr"), "puntera"]], "fl": [[0.0, 0.9, _pie(q.fl, "fl"), "puntera"]]}, "Climb Hold")
	z.m.mira = -n
	z.m.pn = puente.duplicate()
	return true

func _agarre() -> void:
	if presas == null and p.is_inside_tree():
		presas = TreparPresas.new(self)
		p.add_child(presas)
	if presas:
		presas.refresca()
	z.agarre = {"e": (pos.hr as Vector3).lerp(pos.hl, 0.5), "n": n, "hondo": 0.2, "pared": true, "libre": false, "fino": 0.0}

func _ideal(k: String, c: Vector3) -> Vector3:
	var s := 1.0 if k.ends_with("r") else -1.0
	return c - n * FUERA - _tg() * s * (0.23 if k.begins_with("h") else 0.21) + Vector3.UP * (0.84 if k.begins_with("h") else -0.60)

## Dedos encima de la presa, que asoma unos centímetros.
func _asa(q: Vector3) -> Vector3:
	return q + n * 0.03 + Vector3.UP * 0.012

func _pie(q: Vector3, k := "") -> Vector3:
	return q + (puente.get(k, n) as Vector3) * 0.15

## Las cuatro presas para un cuerpo en c; vacío si no hay dónde agarrarse. Un pie sin presa roza la pared o queda recogido.
func _cuatro(c: Vector3) -> Dictionary:
	var r := {}
	for k in ["hr", "hl"]:
		r[k] = presa(_ideal(k, c), n, 0.34, r.get("hr", Vector3.INF))
		if r[k] == Vector3.INF:
			return {}
	for k in ["fr", "fl"]:
		r[k] = _pisa(k, c)
	return r

func _pisa(k: String, c: Vector3) -> Vector3:
	# Rincón al lado: el pie empuja contra la otra pared, con las piernas abiertas
	puente.erase(k)
	var d := _tg() * (-1.0 if k.ends_with("r") else 1.0)
	var o := c - Vector3.UP * 0.50 - n * 0.12
	var h: Dictionary = p.sensor.ray(o, o + d * 0.72)
	if not h.is_empty() and ObstacleSensor.flat(h.normal).normalized().dot(-d) > 0.8 and (h.position as Vector3).distance_to(o) > 0.30:
		puente[k] = ObstacleSensor.flat(h.normal).normalized()
		return h.position
	var q := presa(_ideal(k, c), n, 0.36)
	return q if q != Vector3.INF else _ideal(k, c) + Vector3.UP * 0.12

# ------------------------------------------------------------------ joystick

## Mando sobre la pared: x hacia la izquierda del atleta (+tg), y arriba.
func mando() -> Vector2:
	var m := p.intent.move
	if m.length() < 0.25:
		return Vector2.ZERO
	var der := Vector3(cos(p.camera_yaw), 0.0, -sin(p.camera_yaw))
	var x := m.x * (signf(der.dot(_tg())) if absf(der.dot(_tg())) > 0.2 else -1.0)
	return Vector2(x, m.y).limit_length(1.0)

## Cada fotograma mientras está en la pared. true = ya ha hecho algo distinto de seguir el movimiento.
func tick(s: float) -> bool:
	if p.intent.flick != Vector2.ZERO:
		z._mortal()
		return true
	if p.intent.action_pressed or p.intent.grab_pressed:
		_suelta()
		return true
	if s < 1.0 and not z.m.has("fijo"):
		return false
	var v := mando()
	if p.jump_buffer > 0.0:
		p.jump_buffer = 0.0
		if v == Vector2.ZERO:
			v = Vector2(0, 1)
		if v.y < -0.7:                             # abajo + SALTO: empuja con las piernas y se va hacia atrás
			p.velocity = n * 4.6 + Vector3.UP * 4.2
			p.facing = n
			p.ledge_cooldown = 0.35
			p._enter_air("ledge")
			p._emit_move("Wall Jump", 1.0, {})
			return true
		if paso(v.normalized(), DYNO) or paso(v.normalized(), PASO):
			return true
	if v != Vector2.ZERO and paso(v.normalized(), PASO):
		return true
	if not z.m.has("fijo"):
		_quieto()
	return true

func _quieto() -> void:
	z.m = {"tipo": "trepa", "dur": 1.0, "cad": [[0.0, z._cad(), 0.12], [1.0, z._cad(), 0.12]], "ex": z.m.ex, "pn": puente.duplicate(), "fijo": true, "mira0": p.facing, "mira": -n}
	z.t = 0.0

func _suelta() -> void:
	p.ledge_cooldown = 0.5
	p.velocity = n * 0.8
	p._enter_air("fall")

# ------------------------------------------------------------------ pasos

func paso(v: Vector2, largo: float) -> bool:
	var c0 := z._cad()
	var tg := _tg()
	var mov := tg * v.x + Vector3.UP * v.y
	# Arriba hay un borde: a él
	if v.y > 0.35:
		var a := z.busca(p.global_position, -n, 1.35, 2.45, 1.0)
		if not a.is_empty() and float(a.fino) <= 0.0 and (a.libre or float(a.hondo) >= 0.12):
			z._alcanza(a)
			z.m.sigue = a.libre
			return true
		if not p.sensor.ray(c0 + n * 0.05, c0 + n * 0.05 + Vector3.UP * (0.95 + largo)).is_empty():
			mov.y = 0.0                              # techo encima
	# Abajo está el suelo: se baja andando
	if v.y < -0.35:
		var s := p.sensor.ground_below(c0, 1.6)
		if s > -INF and p.global_position.y - s < 0.32:
			p.global_position.y = s
			p.velocity = Vector3.ZERO
			z._suelta_suelo()
			return true
	if mov.length() < 0.3:
		return false
	mov = mov.normalized()
	# Rincón: la pared de al lado corta el paso y se sigue por ella
	if absf(v.x) > 0.35:
		var d := tg * signf(v.x)
		var h: Dictionary = p.sensor.ray(c0, c0 + d * (0.36 + largo))
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.3:
			return _dobla(ObstacleSensor.flat(h.normal).normalized(), h.position, d, false)
	var c := c0 + mov * largo
	var q := c - n * FUERA
	var h2 := toca(q + Vector3.UP * 0.3, n)
	if h2.is_empty():
		h2 = toca(q, n)
	if h2.is_empty():
		return absf(v.x) > 0.35 and _esquina(tg * signf(v.x), c0)
	c += n * clampf(n.dot((h2.position as Vector3) - c) + FUERA, -0.25, 0.25)
	return _mueve(c, mov, largo)

func _mueve(c: Vector3, mov: Vector3, largo: float) -> bool:
	var dyno := largo > PASO + 0.01
	# De lado empieza la mano que va delante; subiendo, la que está más baja
	var lado := -mov.dot(_tg())
	var de_lado := absf(lado) > 0.75
	if absf(lado) > 0.45 and (pasos == 0 or de_lado):      # de lado abre siempre la mano de delante y la otra la sigue: nunca se cruzan
		turno = 1 if lado > 0.0 else -1
	var a := "r" if turno > 0 else "l"
	var b := "l" if turno > 0 else "r"
	var ex := {}
	var nue := pos.duplicate()
	var ade := mov * (0.0 if dyno else PASO * 0.5)
	var evita: Vector3 = pos["h" + b]
	var ha := presa(_ideal("h" + a, c + ade), n, 0.36, evita)
	if ha == Vector3.INF or ha.distance_to(_hombro(a, c)) > 0.70:
		ha = presa(_ideal("h" + a, c), n, 0.36, evita)
	if ha == Vector3.INF:
		return false
	nue["h" + a] = ha
	nue["f" + b] = _pisa("f" + b, c + ade * (0.0 if de_lado else 0.8))
	# La otra mano (y el otro pie) se quedan donde están si aún llegan; si no, pasan también
	var pisa_a: Vector3 = pos["f" + a]
	var otra_mano: bool = dyno or de_lado or evita.distance_to(_hombro(b, c)) > 0.68 or evita.y < c.y + 0.52
	var otro_pie: bool = dyno or de_lado or absf(pisa_a.y - c.y + 0.60) > 0.36 or absf((pisa_a - c).dot(_tg())) > (0.80 if puente.has("f" + a) else 0.46)
	if otra_mano:
		var hb := presa(_ideal("h" + b, c), n, 0.36, ha)
		if hb == Vector3.INF:
			return false
		nue["h" + b] = hb
	if otro_pie:
		nue["f" + a] = _pisa("f" + a, c)
	var c0 := z._cad()
	# Primero sube el pie (rodilla arriba y afuera), el peso pasa a él y la pierna empuja mientras la mano alcanza
	var up := Vector3.UP
	var dur := 0.48
	var peso := _tg() * (0.05 if b == "l" else -0.05)
	var cad := [[0.22, c0 + peso - up * 0.02, TRONCO - 0.03], [0.66, c0.lerp(c, 0.70) + peso * 0.6 - n * 0.02, TRONCO + 0.03], [1.0, c, TRONCO]]
	if de_lado: cad[0][1] = c0 + mov * PASO * 0.30 - up * 0.02
	if dyno:
		# Se recoge en rana con las rodillas abiertas, explota estirándose entero, atrapa con las manos y recoge los pies
		dur = 0.92
		cad = [[0.34, c0 - mov * 0.17 + n * 0.05, 0.02], [0.60, c0.lerp(c, 0.92) + n * 0.10, 0.04], [0.76, c - up * 0.05 + n * 0.05, TRONCO], [1.0, c, TRONCO]]
		ex = {"h" + a: [[0.42, 0.63, _asa(nue["h" + a]), "agarra"]], "h" + b: [[0.45, 0.68, _asa(nue["h" + b]), "agarra"]],
			"f" + b: [[0.52, 0.66, _tg() * (0.10 if b == "l" else -0.10) + n * 0.06 - up * 0.80, "aire"], [0.68, 0.92, _pie(nue["f" + b], "f" + b), "puntera"]], "f" + a: [[0.52, 0.66, _tg() * (0.10 if a == "l" else -0.10) + n * 0.10 - up * 0.76, "aire"], [0.74, 1.0, _pie(nue["f" + a], "f" + a), "puntera"]]}
	elif de_lado:                                    # mano y pie de delante, pasa el cuerpo, y la mano y el pie de detrás
		dur = 0.54
		ex = {"h" + a: [[0.06, 0.50, _asa(nue["h" + a]), "agarra"]], "f" + a: [[0.10, 0.52, _pie(nue["f" + a], "f" + a), "puntera"]],
			"h" + b: [[0.54, 0.96, _asa(nue["h" + b]), "agarra"]], "f" + b: [[0.54, 0.98, _pie(nue["f" + b], "f" + b), "puntera"]]}
	else:
		ex = {"h" + a: [[0.26, 0.80, _asa(nue["h" + a]), "agarra"]], "f" + b: [[0.0, 0.44, _pie(nue["f" + b], "f" + b), "puntera"]],
			"h" + b: [[0.0, 0.0, _asa(pos["h" + b]), "agarra"]], "f" + a: [[0.0, 0.0, _pie(pos["f" + a], "f" + a), "puntera"]]}
		if otra_mano:
			ex["h" + b].append([0.62, 1.0, _asa(nue["h" + b]), "agarra"])
		if otro_pie:
			ex["f" + a].append([0.52, 0.96, _pie(nue["f" + a], "f" + a), "puntera"])
	pos = nue
	turno = -turno
	pasos += 1
	_agarre()
	z._empieza("trepa", dur, cad, ex, "Climb Dyno" if dyno else "")
	z.m.mira = -n
	z.m.pn = puente.duplicate()
	z.m.ladea = 0.0 if dyno else (1.0 if a == "r" else -1.0) * (0.13 - 0.05 * absf(lado))      # el tronco se inclina hacia el brazo que alcanza
	return true

func _hombro(k: String, c: Vector3) -> Vector3:
	return c + Vector3.UP * 0.46 - _tg() * (0.19 if k == "r" else -0.19)

## Esquina hacia fuera: la pared se acaba y sigue por la cara de al lado.
func _esquina(d: Vector3, c0: Vector3) -> bool:
	for k in [0.35, 0.55, 0.75]:
		var o: Vector3 = c0 - n * (FUERA + 0.32) + d * (float(k) + 0.75) + Vector3.UP * 0.25
		var h: Dictionary = p.sensor.ray(o, o - d * 1.2)
		if h.is_empty() or absf((h.normal as Vector3).y) > 0.3 or ObstacleSensor.flat(h.normal).normalized().dot(d) < 0.6:
			continue
		return _dobla(ObstacleSensor.flat(h.normal).normalized(), h.position, d, true)
	return false

func _dobla(nn: Vector3, punto: Vector3, d: Vector3, fuera: bool) -> bool:
	var n0 := n
	var c0 := z._cad()
	n = nn
	var c := punto + nn * FUERA
	c.y = c0.y
	if not fuera:
		c += n0 * maxf(0.0, 0.34 - n0.dot(c - c0) - FUERA)
	var q := _cuatro(c)
	if q.is_empty() or not p.sensor.ray(c0, c0.lerp(c, 0.5) + (n0 * 0.25 if fuera else Vector3.ZERO)).is_empty():
		n = n0
		return false
	pos = q
	# La mano y el pie del lado de la esquina pasan primero; luego el cuerpo y los otros dos
	var a := "r" if d.dot(p.facing.cross(Vector3.UP)) > 0.0 else "l"
	var b := "l" if a == "r" else "r"
	_agarre()
	z._empieza("trepa", 0.78, [[0.26, c0 + d * (0.28 if fuera else 0.10) + (n0 * 0.05 if fuera else Vector3.ZERO), 0.1],
		[0.60, c0.lerp(c, 0.55) + ((n0 + nn) * 0.16 if fuera else (n0 + nn) * 0.04), TRONCO], [1.0, c, TRONCO]], {
		"h" + a: [[0.12, 0.50, _asa(q["h" + a]), "agarra"]], "f" + a: [[0.24, 0.62, _pie(q["f" + a], "f" + a), "puntera"]],
		"h" + b: [[0.50, 0.86, _asa(q["h" + b]), "agarra"]], "f" + b: [[0.58, 1.0, _pie(q["f" + b], "f" + b), "puntera"]]}, "Corner Climb")
	z.m.mira = -nn
	if fuera: z.m.fuera = (n0 + nn).normalized()
	z.m.pn = puente.duplicate()
	z.m.gira = [0.22, 0.88]
	pasos = 0
	return true

# ------------------------------------------------------------------ de la cornisa

## Colgado de un borde y joystick abajo: baja por la pared si la hay.
func baja_de_borde(nn: Vector3, y: float) -> bool:
	n = nn
	var c := z._cad()
	c.y = y - 1.12
	var h: Dictionary = p.sensor.ray(c + Vector3.UP * 0.4, c + Vector3.UP * 0.4 - n * 0.9)
	var s := p.sensor.ground_below(c, 2.0)
	if h.is_empty() or (s > -INF and c.y - s < 1.0):
		return false
	return empieza(nn, h.position)

## Colgado de una cornisa que no deja subirse y joystick arriba: sigue por la pared de encima.
func sigue_arriba(nn: Vector3, y: float) -> bool:
	n = nn
	# Otra cornisa al alcance del brazo (la imposta encima del dintel): la mano va a ella
	var alto := y - p.global_position.y
	var a := z.busca(p.global_position, -n, alto + 0.28, alto + 1.15, 1.0)
	if not a.is_empty() and float(a.fino) <= 0.0 and float(a.hondo) >= 0.12:
		z.agarre = p.hang.esc if p.hang.has("esc") else {"e": Vector3(p.global_position.x, y, p.global_position.z) - n * 0.4, "n": n, "hondo": 0.2, "pared": true, "libre": false, "fino": 0.0}
		z._alcanza(a)
		z.m.sigue = a.libre
		return true
	var c := z._cad()
	c.y = y - 0.30
	var o := c + Vector3.UP * 0.74
	var h: Dictionary = p.sensor.ray(o, o - n * 1.2)
	if h.is_empty() or not p.sensor.ray(c, o + Vector3.UP * 0.35).is_empty():
		return false
	c += n * (n.dot((h.position as Vector3) - c) + FUERA)
	var q := _cuatro(c)
	if q.is_empty():
		return false
	pos = q
	pasos = 0
	_agarre()
	z._empieza("trepa", 0.72, [[0.45, z._cad().lerp(c, 0.5) + n * 0.08, 0.15], [1.0, c, TRONCO]], {"hr": [[0.05, 0.42, _asa(q.hr), "agarra"]], "hl": [[0.40, 0.76, _asa(q.hl), "agarra"]],
		"fl": [[0.10, 0.60, _pie(q.fl, "fl"), "puntera"]], "fr": [[0.50, 1.0, _pie(q.fr, "fr"), "puntera"]]}, "Speed Climb")
	z.m.mira = -n
	z.m.pn = puente.duplicate()
	return true

## De lado por la cornisa: la mano de delante busca el borde, el cuerpo pasa por debajo y la otra la sigue; los pies andan por la
## pared cruzándose por detrás. Dobla esquinas hacia dentro y hacia fuera.
func cornisa(a: Dictionary, sentido: float) -> bool:
	var e: Vector3 = a.e
	n = a.n
	var tg := _tg()
	var d := tg * signf(sentido)
	var pie := Vector3(e.x, e.y - 1.75, e.z) + n * 0.5
	var medio := pie + Vector3.UP * 1.2
	var h: Dictionary = p.sensor.ray(medio, medio + d * (CORNISA + 0.34))
	var b := {}
	var giro := false
	if not h.is_empty():                             # rincón
		b = z.busca(pie, d, 1.35, 2.15, 1.1)
		giro = true
	else:
		b = z.busca(pie + d * CORNISA, -n, 1.35, 2.15, 0.9)
		if not b.is_empty() and p.sensor.ray(b.e + d * 0.22 + n * 0.2 - Vector3.UP * 0.06, b.e + d * 0.22 - n * 0.2 - Vector3.UP * 0.06).is_empty():
			b = {}                                    # a la mano de delante le falta borde: esquina
		if b.is_empty():
			b = z.busca(pie + d * 0.95 - n * 0.86, -d, 1.35, 2.15, 1.3)
			giro = true
	if b.is_empty() or float(b.fino) > 0.0 and giro:
		return false
	var e2: Vector3 = b.e
	var n2: Vector3 = b.n
	if giro and n2.dot(n) > 0.7:
		return false
	var c0 := z._cad()
	var c := e2 + n2 * 0.5 - Vector3.UP * 0.80
	var k := "r" if d.dot(p.facing.cross(Vector3.UP)) > 0.0 else "l"      # la que va delante
	var o := "l" if k == "r" else "r"
	var sk := 1.0 if k == "r" else -1.0
	z.agarre = b
	if giro:
		var fuera := n2.dot(d) > 0.0
		z._empieza("lado", 0.86, [[0.28, c0 + d * (0.30 if fuera else 0.12) + n * (0.05 if fuera else 0.0), 0.1], [0.58, c0.lerp(c, 0.60) + (n + n2) * (0.16 if fuera else 0.03), 0.08], [1.0, c, 0.1]], {
			"h" + k: [[0.14, 0.52, z._mano(e2, n2, sk), "agarra"]], "f" + k: [[0.26, 0.64, z._pared(e2, n2, sk, 1.05), "puntera"]],
			"h" + o: [[0.54, 0.88, z._mano(e2, n2, -sk), "agarra"]], "f" + o: [[0.58, 1.0, z._pared(e2, n2, -sk, 1.30), "puntera"]]}, "Corner Shimmy")
		z.m.gira = [0.22, 0.88]
		if fuera: z.m.fuera = (n + n2).normalized()
	else:
		var cruza: bool = pasos % 2 == 1               # un paso abre las piernas y el siguiente las junta
		z._empieza("lado", 0.50, [[0.22, c0 + d * 0.05 - Vector3.UP * 0.015, 0.1], [0.62, c0.lerp(c, 0.66) - Vector3.UP * 0.03, 0.12], [1.0, c, 0.1]], {
			"h" + k: [[0.02, 0.42, z._mano(e2, n2, sk), "agarra"]], "h" + o: [[0.50, 0.92, z._mano(e2, n2, -sk), "agarra"]],
			"f" + k: [[0.10, 0.52, z._pared(e2, n2, sk, 1.02 if cruza else 1.10, 0.18), "puntera"]],
			"f" + o: [[0.46, 0.96, z._pared(e2, n2, -sk, 1.36 if cruza else 1.28, 0.10), "puntera"]]}, "Shimmy" if pasos == 0 else "")
	z.m.mira = -n2
	z.m.sent = signf(sentido)
	pasos += 1
	return true

## Al acabar un paso de cornisa, ¿sigue? Devuelve false si se queda colgado.
func sigue_cornisa() -> bool:
	n = z.agarre.n
	var v := mando()
	if absf(v.x) > 0.35 and absf(v.x) > absf(v.y) * 0.8:
		return cornisa(z.agarre, v.x)
	pasos = 0
	return false
