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
const VENTANA_UN_PIE := 1.0      # con UN PIE activo: hasta que baja el segundo pie
const VENTANA_APOYO := 0.6       # en un apoyo estrecho hay más margen: se clava y se vuelve a empujar
const CONTACTO := 0.13           # s de apoyo empujando (un triplista: 0,11-0,15 s)
const VEL_MIN := 3.0
const VEL_LARGA := 5.6           # desde aquí la zancada es larga
const LAT := 0.61                # rad (35°): joystick cruzado
const LAT_MAX := 2.1             # rad (120°): más atrás ya es darse la vuelta

var p: PlayerController
var pierna := 1                  # la que empuja: 1 derecha, -1 izquierda
var tipo := ""                   # corta | larga | lateral | diagonal | longi (batida a un pie y dos pies en una valla)
var amplitud := 0.5              # 0 paso corto · 1 zancada al límite: sale de los metros que hay hasta el apoyo
var valla := {}                  # la valla a la que va la longi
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
		if p.state == PlayerController.State.GROUND and p.one_foot_q and cae.t > VENTANA_UN_PIE and not cargando:
			p.one_foot_q = false           # no ha encadenado: apoya los dos pies
		if p.state != PlayerController.State.GROUND or cae.t > (1.25 if cae.quieto else 0.42):
			cae = {}
		elif cae.quieto and p.intent.move.length() > 0.25 and cae.t > (VENTANA_UN_PIE if p.one_foot_q else 0.12):
			cae.quieto = false             # echa a andar: baja la otra pierna y sigue
			cae.t = 0.2

## Pierna que está apoyada en la carrera ahora mismo (la que puede empujar).
func _de_apoyo() -> int:
	return int(p.pierna_apoyo.call()) if p.pierna_apoyo.is_valid() else -pierna

## Con UN PIE activo en un apoyo pequeño: sigue plantado en esa pierna (el joystick solo apunta el siguiente salto) hasta que baja el otro pie.
func plantado() -> bool:
	return p.one_foot_q and not cargando and bool(cae.get("quieto", false)) and float(cae.t) <= VENTANA_UN_PIE

## Mortal o cork desde un apoyo pequeño a un pie: sale con la carrera que traía, hacia donde apunta el joystick.
func devuelve_inercia() -> void:
	var w := p.wish_dir()
	if p.one_foot_q and ventana > 0.0 and guardada > 1.0 and p.speed() < 1.5 and w.length() > 0.35 and w.normalized().dot(guard_dir) > 0.3:
		var v := w.normalized() * minf(guardada, 3.6)
		p.velocity.x = v.x
		p.velocity.z = v.z
	guardada = 0.0

## Corriendo hacia una SERIE de apoyos pequeños separados: se cruzan de zancada en zancada, no clavando los dos pies en cada uno
func hay_serie(spd: float) -> bool:
	if spd < VEL_MIN or p.intent.move.length() < 0.35:
		return false
	var w := p.wish_dir().normalized()
	var d1 := apoyo_en(p.global_position, w, 1.3, 4.6)
	return not d1.is_empty() and bool(d1.hueco) and float(d1.fondo) <= 1.5 and not apoyo_en(d1.pos, w, 1.2, 4.6).is_empty()

## Mira si este SALTO es a una pierna. Devuelve true si se lo queda.
func intenta(spd: float) -> bool:
	if p.stun > 0.0 or p.chain.active() or p.precision_t > 0.0 or not p.rail.is_empty() or p.intent.move.length() < 0.35:
		return false
	var hv := p.horizontal_velocity()
	var wish := p.wish_dir().normalized()
	var v := maxf(spd, guardada if ventana > 0.0 else 0.0)
	if p.one_foot_q and ventana > 0.0:
		v = maxf(v, 4.0)                     # de pie en pie: la pierna que recibe vuelve a empujar aunque se llegara despacio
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
	if p.one_foot_q and _longi(wish, v, seguida, d1):
		return true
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
	if destino != Vector3.INF and float(d1.fondo) < 1.0:
		destino -= wish * minf(0.13, float(d1.fondo) * 0.25)     # la pierna llega por delante: el pie pisa el centro, no el borde
	if destino != Vector3.INF:
		dir_salida = ObstacleSensor.flat(destino - p.global_position).normalized()
	_planta(v)
	return true

var pierna_que_recibio := 0

## Corriendo hacia una valla (con o sin UN PIE).
func longi(dir: Vector3, v: float) -> bool:
	return _longi(dir, v, false, {})

## LONGI: batida con la pierna que ha recibido y los dos pies a la valla de delante.
func _longi(dir: Vector3, v: float, seguida: bool, d1: Dictionary) -> bool:
	var f := p._find_rail(p.global_position, dir, 1.7, 4.8, -1.3, 1.2)
	if f.is_empty():
		return false
	if (f.to as Vector3).y < p.global_position.y - 0.7:
		# El canto de un cascote muy por debajo no es la valla que se busca si detrás hay un apoyo a su altura
		var e := p.sensor.find_landing_edge(p.global_position, dir, 0.7, 4.8, 1.25, 0.6)
		if not e.is_empty() and not e.has("blocked"):
			return false
	var d := ObstacleSensor.flat((f.to as Vector3) - p.global_position)
	if not d1.is_empty() and ObstacleSensor.flat((d1.pos as Vector3) - p.global_position).length() < d.length() - 0.6:
		return false                       # antes hay otro apoyo: se pisa ese
	if _hop(f, v).is_empty():
		return false
	tipo = "longi"
	valla = f
	pierna = pierna_que_recibio if seguida and pierna_que_recibio != 0 else _de_apoyo()
	lado = 0.0
	dir_salida = d.normalized()
	destino = f.to
	_planta(v)
	return true

## Parábola de la longi hasta la valla: sube al menos 0,6 m (da tiempo a recogerse y sacar las piernas). {} si no se llega.
func _hop(f: Dictionary, v: float) -> Dictionary:
	var to: Vector3 = f.to
	var g := p._air_gravity_base()
	var d := ObstacleSensor.flat(to - p.global_position).length()
	var dy := to.y - p.global_position.y
	var vy := sqrt(2.0 * g * (maxf(dy, 0.0) + 0.6))
	var tt := 0.0
	while true:
		tt = (vy + sqrt(maxf(vy * vy - 2.0 * g * dy, 0.0))) / g
		if d / tt <= clampf(v, 4.2, 6.4):
			break
		vy += 0.08
		if vy > 5.2:
			return {}
	var ax: Vector3 = (f.r as Dictionary).axis
	var into := ax.cross(Vector3.UP).normalized()
	if into.dot(to - p.global_position) < 0.0:
		into = -into
	return {"to": to, "rail": f.r, "vy": vy, "dur": tt, "g": g, "face": into, "longi": true}
var _v := 0.0

## SUBIDA AUTOMÁTICA: andando o corriendo contra algo bajo (de un palmo a la rodilla) con sitio encima para el pie, lo
## sube con una pierna sin pulsar nada y sigue. Lo más alto pide SALTO; lo fino (vallas) no se pisa.
const SOLO_MIN := 0.13
const SOLO_MAX := 0.5
func sube_solo(spd: float) -> bool:
	if p.jump_buffer > 0.0 or p.vault_buffer > 0.0 or p.flick_timer > 0.0 or p.cork_buffer > 0.0 or p.dive_buffer > 0.0 or p.escalera.act \
			or p.chain.active() or p.pivote.activo or p.intent.kong_hold or p.intent.jump_held or p.intent.move.length() < 0.3 or not p.rail.is_empty():
		return false
	var w := p.wish_dir()
	w.y = 0.0
	if w.length() < 0.1:
		return false
	w = w.normalized()
	if p.horizontal_velocity().dot(w) < -0.3:
		return false
	var o := p.global_position + Vector3.UP * (SOLO_MIN - 0.03)
	# corriendo, a lo que es un pasavallas se le deja sitio para SALTO: solo se sube al llegar de verdad
	var alcance := 0.5 + 0.09 * spd
	if spd > 3.5:
		var o2 := p.global_position + Vector3.UP * 0.3
		if not p.sensor.ray(o2, o2 + w * alcance).is_empty():
			alcance = 0.42 + 0.035 * spd
	var f := p.sensor.ray(o, o + w * alcance)
	if f.is_empty() or absf((f.normal as Vector3).y) > 0.35 or (f.normal as Vector3).dot(w) > -0.55:
		return false                       # nada delante, una rampa, o se va rozando de lado
	var a := _apoyo_solo(f.position, w)
	if a == Vector3.INF:
		return false
	p.subida.empieza(f.position, w, a.y - p.global_position.y, spd, _de_apoyo() < 0)      # sube la que no está cargando el peso
	return true

func _apoyo_solo(canto: Vector3, w: Vector3) -> Vector3:
	var y0 := p.global_position.y
	var q := canto + w * 0.06
	var h := p.sensor.ray(Vector3(q.x, y0 + 1.0, q.z), Vector3(q.x, y0 + SOLO_MIN * 0.8, q.z))
	if h.is_empty() or (h.normal as Vector3).y < 0.9:
		return Vector3.INF
	var y := float(h.position.y)
	if y - y0 > SOLO_MAX or y - y0 < SOLO_MIN:
		return Vector3.INF
	for k in [0.15, 0.3]:                  # el pie entero, y que no sea una valla
		var c := canto + w * float(k)
		var h2 := p.sensor.ray(Vector3(c.x, y + 0.3, c.z), Vector3(c.x, y - 0.08, c.z))
		if h2.is_empty() or absf(float(h2.position.y) - y) > 0.06:
			return Vector3.INF
	var pos := canto + w * 0.24
	pos.y = y
	# sitio para el cuerpo arriba y durante la subida
	if not p.sensor.ray(pos + Vector3.UP * 0.1, pos + Vector3.UP * 1.75).is_empty():
		return Vector3.INF
	for alto in [0.35, 1.3]:
		var de := Vector3(p.global_position.x, y + float(alto), p.global_position.z)
		if not p.sensor.ray(de, Vector3(pos.x, de.y, pos.z) + w * 0.3).is_empty():
			return Vector3.INF
	return pos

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
	if tipo == "longi":
		var h := _hop(valla, _v)
		if not h.is_empty():
			amplitud = 1.0
			p.hop_q = h
			p._launch_hop()
			p.air_kind = "long"
			cadena += 1
			guardada = 0.0
			p._emit_move("Long Jump", 1.0, {"difficulty": 0.6, "chain": cadena > 1})
			return
		tipo = "larga"
	# Lo que abre las piernas y lo que sube depende de la distancia: 1,4 m es un paso, 4,2 m es ir al límite
	var lejos := ObstacleSensor.flat(destino - p.global_position).length() if destino != Vector3.INF else (3.4 if tipo == "larga" else 2.3)
	amplitud = smoothstep(1.2, 4.2, lejos)
	var vy := lerpf(2.0, 3.1, amplitud)
	var hs := clampf(_v * 0.94, 3.2, 6.8)
	match tipo:
		"larga": vy = maxf(vy, 2.85) if destino == Vector3.INF else vy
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
		var techo := clampf(_v * 1.05, 4.6, tope)         # sin llegar rápido no se sale disparado: se salta algo más alto
		while float(b[1]) > techo and vy < 4.6:
			vy += 0.1
			b = p._ballistic(dist, destino.y - p.global_position.y, vy)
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

## Apoyo pequeño al que llega saliendo del gato (a la altura de las manos o más abajo). INF si no hay.
func apoyo_tras_gato(dir: Vector3) -> Vector3:
	var mejor := Vector3.INF
	for baja in [0.0, 0.4, 0.8]:
		var a := apoyo_en(p.global_position + Vector3.DOWN * float(baja), dir, 1.0, 3.8)
		if not a.is_empty() and a.hueco and (mejor == Vector3.INF or p.global_position.distance_to(a.pos) < p.global_position.distance_to(mejor)):
			mejor = a.pos                  # el más cercano: no se salta ninguno
	return mejor

## ¿Se cae a una pierna? Desde alto no: los dos pies.
## Acaba de pasar un muro de lado y sigue corriendo: baja una pierna y luego la otra, no las dos a la vez.
func de_pasavallas() -> bool:
	return String(p.vault.get("kind", "")) in ["Speed Vault", "Dash Vault", "Lazy Vault", "Kong Vault", "Reverse Vault"] and not p.vault.get("mount", false) and not p.tricks.active and p.horizontal_velocity().length() > 1.0 and p.intent.move.length() > 0.25

func a_una(impacto: float) -> bool:
	if not p.one_foot_q and p.air_kind == "vault" and de_pasavallas() and impacto < 6.4:
		pierna = -cerca_del_muro()
		return true
	if p.air_kind in ["vault", "precision"]:
		return p.one_foot_q and impacto < 6.4      # gato (kong) o precisión con UN PIE: sigue la cadena
	return p.air_kind == "stride" and impacto < 6.4

## La pierna que queda del lado del muro que se acaba de pasar: es la que baja y pisa primero; la otra llega estirada por delante.
func cerca_del_muro() -> int:
	if String(p.vault.get("kind", "")) == "Reverse Vault":
		return -1 if float(p.vault.get("lado", 1.0)) > 0.0 else 1
	return 1                                 # batió con la izquierda: recibe la derecha y la carrera sigue

## Cae en dos pisadas, una delante de la otra y cada una en su línea.
func pasa(pie: int, impacto: float) -> void:
	pierna = -pie
	pierna_que_recibio = pie
	cae = {"p": pie, "t": 0.0, "f": clampf(impacto / 6.0, 0.35, 1.0), "quieto": false, "paso": true}

## Se quita UN PIE en pleno vuelo de una zancada: longi, junta las piernas y clava los dos pies.
func a_dos() -> void:
	if p.state == PlayerController.State.AIR and p.air_kind == "stride" and not p.tricks.active:
		p.air_kind = "long"

## Cualquier recepción limpia corriendo deja un momento para empujar con una pierna.
func recibe(impacto: float, vel: Vector3, una: bool, estrecho: bool) -> void:
	ventana = VENTANA_APOYO if estrecho else VENTANA
	if una and p.one_foot_q:
		ventana = VENTANA_UN_PIE
	guardada = vel.length() if estrecho else 0.0
	guard_dir = vel.normalized() if vel.length() > 0.5 else p.facing
	pierna_que_recibio = -pierna if una else 0
	apoyo = Vector3.INF
	if una:
		cae = {"p": -pierna, "t": 0.0, "f": clampf(impacto / 6.0, 0.35, 1.0),
			"quieto": estrecho or p.intent.move.length() < 0.25}
		if not cae.quieto and p.air_kind == "vault" and String(p.vault.get("kind", "")) == "Reverse Vault": cae["paso"] = true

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
