class_name Zancada
extends RefCounted
## SALTOS A UNA PIERNA. Vive dentro del PlayerController (no es otro controlador): decide cuándo un
## SALTO es a una pierna, con cuál se empuja y hacia dónde, y qué pasa al caer sobre la otra.
##
## Con los controles de siempre:
##   · SALTO justo al caer de otro salto, corriendo ........ zancada (stride): empuja la pierna que
##     acaba de recibir y se cae con la contraria. Corta o larga según la velocidad.
##   · SALTO corriendo ante una serie de apoyos separados .. zancada de apoyo en apoyo.
##   · SALTO corriendo con el joystick cruzado a un lado ... salto diagonal o lateral: empuja la
##     pierna de fuera (para ir a la derecha, la izquierda).
##   · Caer y soltar el joystick ........................... se queda sobre una pierna y se equilibra.
## El primer salto (parado o corriendo) no cambia.

const VENTANA := 0.32            # s tras caer para encadenar (el dedo puede llegar algo antes o después)
const VENTANA_APOYO := 0.6       # en un apoyo estrecho hay más margen: se clava y se vuelve a empujar
const CONTACTO := 0.13           # s de apoyo empujando (un triplista: 0,11-0,15 s)
const VEL_MIN := 3.0
const VEL_LARGA := 5.6           # desde aquí la zancada es larga
const LAT := 0.61                # rad (35°): joystick cruzado
const LAT_MAX := 2.1             # rad (120°): más atrás ya es darse la vuelta

var p: PlayerController
var pierna := 1                  # la que empuja: 1 derecha, -1 izquierda
var tipo := ""                   # corta | larga | lateral | diagonal
var lado := 0.0                  # hacia dónde va respecto a la carrera (rad; + izquierda)
var cadena := 0                  # zancadas seguidas
var ventana := 0.0
var cargando := false
var guardada := 0.0              # velocidad con la que se llegó a un apoyo estrecho (sale con ella)
var guard_dir := Vector3.ZERO
var destino := Vector3.INF
var dir_salida := Vector3.ZERO
var apoyo := Vector3.INF         # dónde está plantado el pie (lo usa el cuerpo para no deslizarlo)
## Recepción a una pierna en curso: {"p": pierna que recibe, "t", "f": fuerza 0..1, "quieto"}
var cae := {}

func _init(player: PlayerController) -> void:
	p = player

func corta() -> void:
	ventana = 0.0
	cargando = false
	cae = {}
	cadena = 0
	guardada = 0.0

func tick(dt: float) -> void:
	ventana = maxf(0.0, ventana - dt)
	if ventana <= 0.0 and not cargando and p.air_kind != "stride":
		cadena = 0
	if not cae.is_empty():
		cae.t += dt
		if p.state != PlayerController.State.GROUND or cae.t > (1.25 if cae.quieto else 0.42):
			cae = {}
		elif cae.quieto and p.intent.move.length() > 0.25 and cae.t > 0.12:
			cae.quieto = false             # echa a andar: baja la otra pierna y sigue
			cae.t = 0.2

## Pierna que está apoyada en la carrera ahora mismo (la que puede empujar).
func _de_apoyo() -> int:
	return int(p.pierna_apoyo.call()) if p.pierna_apoyo.is_valid() else -pierna

## Mira si este SALTO es a una pierna. Devuelve true si se lo queda.
func intenta(spd: float) -> bool:
	if p.stun > 0.0 or p.chain.active() or p.precision_t > 0.0 or not p.rail.is_empty() or p.intent.move.length() < 0.35:
		return false
	var hv := p.horizontal_velocity()
	var wish := p.wish_dir().normalized()
	var v := maxf(spd, guardada if ventana > 0.0 else 0.0)
	if v < VEL_MIN:
		return false
	var rumbo := hv.normalized() if spd > 1.0 else (guard_dir if guard_dir != Vector3.ZERO else p.facing)
	var ang := rumbo.signed_angle_to(wish, Vector3.UP)
	if absf(ang) > LAT and absf(ang) < LAT_MAX and spd >= VEL_MIN:
		return _lateral(rumbo, ang, spd)
	if absf(ang) > LAT:
		return false
	var seguida := ventana > 0.0
	var d1 := apoyo_en(p.global_position, wish, 1.3, 4.6)
	var cerca := not d1.is_empty() and ObstacleSensor.flat((d1.pos as Vector3) - p.global_position).length() < 1.9
	if not d1.is_empty() and not d1.hueco and (cerca or float(d1.fondo) > 1.5 or apoyo_en(d1.pos, wish, 1.2, 4.6).is_empty()):
		return false                       # un cajón suelto, o ya a distancia de pasavallas, se pasa o se sube: no se pisa de zancada
	if not seguida:
		# Primer salto: solo es zancada si delante hay una SERIE de apoyos pequeños con hueco
		if d1.is_empty() or float(d1.fondo) > 1.5 or apoyo_en(d1.pos, wish, 1.2, 4.6).is_empty():
			return false
	elif d1.is_empty() and not _libre(wish, 4.2 if v >= VEL_LARGA else 2.6):
		return false                       # hay algo delante: que decidan pasavallas, barra o pared
	tipo = "larga" if v >= VEL_LARGA else "corta"
	pierna = pierna_que_recibio if seguida and pierna_que_recibio != 0 else _de_apoyo()
	lado = 0.0
	dir_salida = wish
	destino = d1.pos if not d1.is_empty() else Vector3.INF
	if destino != Vector3.INF:
		dir_salida = ObstacleSensor.flat(destino - p.global_position).normalized()
	_planta(v)
	return true

var pierna_que_recibio := 0
var _v := 0.0

func _lateral(rumbo: Vector3, ang: float, spd: float) -> bool:
	var d := rumbo.rotated(Vector3.UP, ang)
	var a := apoyo_en(p.global_position, d, 1.0, 3.6)
	if a.is_empty() and not _libre(d, 2.4):
		return false
	tipo = "lateral" if absf(ang) > 1.05 else "diagonal"
	lado = ang
	pierna = 1 if ang > 0.0 else -1        # a la izquierda empuja la derecha, y al revés
	# la carrera no desaparece: el salto sale entre lo que llevaba y lo que pide el joystick
	dir_salida = rumbo.rotated(Vector3.UP, ang * (0.86 if tipo == "lateral" else 0.92)).normalized()
	destino = a.pos if not a.is_empty() else Vector3.INF
	if destino != Vector3.INF:
		dir_salida = ObstacleSensor.flat(destino - p.global_position).normalized()
	_planta(spd)
	return true

func _planta(v: float) -> void:
	_v = v
	cargando = true
	cae = {}
	ventana = 0.0
	p.jump_flip = "jump"
	p.jump_load = CONTACTO if tipo != "lateral" else CONTACTO + 0.03
	p.jump_load_total = p.jump_load
	p.jump_load_kind = "stride"
	apoyo = Vector3.INF
	_entra = p.horizontal_velocity().normalized() * v if p.speed() > 1.0 else dir_salida * v
	# en un apoyo corto el cuerpo pasa por encima del pie sin salirse del borde
	var sitio := p._room_ahead(_entra.normalized())
	if sitio < 1.2:
		_entra = _entra.normalized() * minf(v, maxf(sitio - 0.12, 0.05) / p.jump_load)

var _entra := Vector3.ZERO
## Mientras empuja: la carrera sigue y, en los laterales, el cuerpo ya se va hacia el lado del salto.
func lleva() -> void:
	var a := clampf(1.0 - p.jump_load / maxf(p.jump_load_total, 0.01), 0.0, 1.0)
	var h := _entra
	if lado != 0.0:
		h = _entra.lerp(dir_salida * _entra.length() * 0.6, a * a)
	p.velocity.x = h.x
	p.velocity.z = h.z

## Fin del apoyo: la pierna se estira y el cuerpo sale. Arcos de un atleta: 0,25-0,45 m de subida.
func sale() -> void:
	cargando = false
	p.jump_load = 0.0
	var vy := 2.25
	var hs := clampf(_v * 0.94, 3.2, 6.8)
	match tipo:
		"larga": vy = 2.85
		"lateral":
			vy = 2.75
			hs = clampf(_v * 0.55, 2.4, 3.8)
		"diagonal":
			vy = 2.75
			hs = clampf(_v * 0.78, 3.0, 5.2)
	p.jump_target = Vector3.INF
	if destino != Vector3.INF:
		var dist := ObstacleSensor.flat(destino - p.global_position).length()
		var b := p._ballistic(dist, destino.y - p.global_position.y, vy)
		var tope := 6.8 if tipo in ["corta", "larga"] else 5.2
		if float(b[1]) <= tope and float(b[0]) <= 4.6:
			vy = float(b[0])
			hs = float(b[1])
			p.jump_target = destino
	p.velocity = dir_salida * hs + Vector3.UP * vy
	p.jump_hs = hs
	# de lado, el tronco sigue mirando casi hacia donde corría
	p.facing = dir_salida.rotated(Vector3.UP, -lado * 0.55) if lado != 0.0 else dir_salida
	cadena += 1
	guardada = 0.0
	p._enter_air("stride")
	p._emit_move({"larga": "Long Stride", "corta": "Stride", "lateral": "One-Leg Side Jump", "diagonal": "One-Leg Diagonal Jump"}[tipo],
		1.0, {"difficulty": 0.2 + 0.05 * mini(cadena, 6), "chain": cadena > 1})
	p.move_and_slide()

## ¿Se cae a una pierna? Desde alto no: los dos pies.
func a_una(impacto: float) -> bool:
	return p.air_kind == "stride" and impacto < 6.4

## Cualquier recepción limpia corriendo deja un momento para empujar con una pierna.
func recibe(impacto: float, vel: Vector3, una: bool, estrecho: bool) -> void:
	ventana = VENTANA_APOYO if estrecho else VENTANA
	guardada = vel.length() if estrecho else 0.0
	guard_dir = vel.normalized() if vel.length() > 0.5 else p.facing
	pierna_que_recibio = -pierna if una else 0
	apoyo = Vector3.INF
	if una:
		cae = {"p": -pierna, "t": 0.0, "f": clampf(impacto / 6.0, 0.35, 1.0),
			"quieto": estrecho or p.intent.move.length() < 0.25}

## Camino despejado a la altura de rodilla y pecho.
func _libre(dir: Vector3, dist: float) -> bool:
	for h in [0.45, 1.1]:
		var o := p.global_position + Vector3.UP * float(h)
		if not p.sensor.ray(o, o + dir * dist).is_empty():
			return false
	return true

## Siguiente apoyo en `dir`: superficie a la que se llega con un hueco (o un escalón) de por medio.
## {"pos": centro a lo largo de la marcha, "fondo"} o {}.
func apoyo_en(desde: Vector3, dir: Vector3, dmin: float, dmax: float) -> Dictionary:
	var y0 := desde.y
	var hueco := false
	var d := 0.3
	while d <= dmax:
		var q := desde + dir * d
		var h := p.sensor.ray(Vector3(q.x, y0 + 1.5, q.z), Vector3(q.x, y0 - 1.3, q.z))
		var y := float(h.position.y) if not h.is_empty() else -INF
		if y < y0 - 0.3:
			hueco = true
		elif (hueco or y > y0 + 0.22) and y <= y0 + 0.75 and (h.normal as Vector3).y > 0.8:
			if d < dmin - 0.5:
				return {}                  # el hueco es tan corto que se pasa andando
			var fondo := 0.0
			while fondo < 1.6:
				var k := q + dir * (fondo + 0.1)
				var h2 := p.sensor.ray(Vector3(k.x, y + 0.3, k.z), Vector3(k.x, y - 0.12, k.z))
				if h2.is_empty() or absf(float(h2.position.y) - y) > 0.08:
					break
				fondo += 0.1
			if fondo < 0.2:
				return {}
			# en un apoyo largo se cae cerca del borde; en uno corto, en el centro
			var c := q + dir * minf(fondo * 0.5, 0.4)
			c.y = y
			if not p.sensor.ray(c + Vector3.UP * 0.15, c + Vector3.UP * 1.7).is_empty():
				return {}
			return {"pos": c, "fondo": fondo, "hueco": hueco}
		elif y > y0 + 0.75:
			return {}
		d += 0.12
	return {}
