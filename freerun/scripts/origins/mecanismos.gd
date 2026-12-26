class_name Mecanismos
extends Node3D
## MECANISMOS de Ruinas: placas que se accionan por peso (piedras y estatuas que se empujan), interruptores con tiempo,
## puertas de losa, palancas y pasarelas que emergen. Las piezas vienen de tools/muestra_ruinas/mecanismos.py (man.mec):
## cada una es un cuerpo de MuestraRuinas.grupo(id) que aquí solo se desplaza o gira.

signal sonido(cual: String, vol: float, tono: float)
signal temblor(fuerza: float)
signal palanca_echada(id: int)
signal aviso(texto: String)

const PASO := 0.55                        # hasta dónde está el atleta de la cara que empuja
const REPOSO := 1.053                     # rad: del lado en que viene hecha la palanca al lado por el que se llega
const RECORRIDO := 0.78                    # rad que baja la palanca
const VUELTAS := 1.25                     # del volante
const HOLGURA := 0.95                     # hueco que se deja siempre detrás: nunca se atasca contra un muro

var plaza: MuestraRuinas
var player: PlayerController
var pz := {}                              # id -> estado de la pieza
var reloj := 0.0
var _empuja := 0.0                        # segundos empujando la misma cara
var _que := -1
var _accion := {}                         # palanca, cadena o rueda que está usando el atleta
var _mats := {}

## La repetición del atleta también enseña cómo se mueven las piezas.
func graba() -> Array:
	var l := []
	for e: Dictionary in pz.values():
		l.append([e.k, e.off])
	return l

func repite(l: Array) -> void:
	var i := 0
	for e: Dictionary in pz.values():
		if i < l.size():
			e.k = l[i][0]
			e.off = l[i][1]
			_poner(e)
		i += 1

func montar(p: MuestraRuinas, j: PlayerController) -> void:
	add_to_group("repetible")
	plaza = p
	player = j
	for m: Dictionary in plaza.man.get("mec", []):
		var e := m.duplicate(true)
		e.p = Vector3(m.p[0], m.p[1], m.p[2])
		e.n = plaza.grupo(int(m.id))
		e.k = 0.0
		e.off = Vector3.ZERO
		e.v = 0.0
		e.kilos = float(m.get("kilos", 0.0))
		e.lado = float(m.get("lado", 0.0))
		pz[int(m.id)] = e
		for mi in (e.n as Node).find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _propio(mi.material_override)
		match String(e.tipo):
			"placa", "reloj":
				e.aro = _aro(e, Color(0.25, 0.75, 1.0) if e.tipo == "reloj" else Color(1.0, 0.78, 0.25))
			"palanca":
				e.eje = Vector3(m.eje[0], m.eje[1], m.eje[2])
				e.dir = Vector3(m.dir[0], m.dir[1], m.dir[2])
				e.caida = -e.dir                       # hacia dónde se inclina la pieza tal como viene hecha
				if String(e.get("estilo", "palanca")) == "palanca":
					e.dir = -e.dir                     # en reposo se inclina hacia la entrada: por ahí se llega y se tira
			"tramo":
				_solido(e.n, false)
	# el circuito: qué abre cada cosa
	_une(301, [300], 0.0)
	_une(311, [310], 7.0)
	for e: Dictionary in pz.values():
		_poner(e)

func _une(id: int, abre: Array, segundos: float) -> void:
	if pz.has(id):
		pz[id].abre = abre
		pz[id].segundos = segundos
		pz[id].hasta = -1.0

## El dibujo de la piedra va pegado a la pieza, no al mundo: al moverse no «resbala».
func _propio(m: Material) -> Material:
	if not m is ShaderMaterial:
		return m
	if not _mats.has(m):
		_mats[m] = m.duplicate()
		_mats[m].set_shader_parameter("fijo", 1.0)
	return _mats[m]

## Aro de luz tallado en la placa: apagado, encendido o vaciándose con el tiempo.
func _aro(e: Dictionary, c: Color) -> ShaderMaterial:
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * float(e.lado) * 0.94
	q.mesh = pm
	q.position = (e.p as Vector3) + Vector3.UP * 0.112
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ruinas/aro.gdshader")
	m.set_shader_parameter("color", c)
	q.material_override = m
	(e.n as Node3D).add_child(q)
	return m

static func _solido(n: Node, si: bool) -> void:
	for c in n.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not si)

func _poner(e: Dictionary) -> void:
	var n: Node3D = e.n
	var k := smoothstep(0.0, 1.0, float(e.k))
	match String(e.tipo):
		"puerta": n.position.y = k * (float(e.alto) - 0.42) + float(e.get("tiembla", 0.0))
		"placa", "reloj": n.position.y = -0.075 * float(e.k)
		"peso": n.position = e.off
		"palanca":
			if e.get("estilo", "") == "cadena":           # baja con el tirón y se queda a medio camino
				n.position.y = -0.55 * sin(minf(float(e.k) * 1.4, 1.0) * PI * 0.5) + 0.2 * smoothstep(0.75, 1.0, float(e.k))
				return
			if e.get("estilo", "") == "rueda":            # vuelta y media de volante
				var g := Basis(e.eje as Vector3, TAU * VUELTAS * float(e.k))
				n.transform = Transform3D(g, (e.p as Vector3) - g * (e.p as Vector3))
				return
			var b := Basis(e.eje as Vector3, -(REPOSO + RECORRIDO * float(e.k)) * signf((e.eje as Vector3).cross(Vector3.UP).dot(e.dir)))      # baja hacia quien tira
			n.transform = Transform3D(b, (e.p as Vector3) - b * (e.p as Vector3))
		"tramo": n.position.y = -5.75 * (1.0 - k)

func centro(e: Dictionary) -> Vector3:
	return (e.p as Vector3) + (e.off as Vector3)

## Kilos (de juego) que hay sobre una placa: el atleta 1, el sillar 2, la estatua 3.
func carga(e: Dictionary) -> float:
	var s := 0.0
	var c: Vector3 = e.p
	var l := float(e.lado) * 0.5
	var pj := plaza.to_local(player.global_position)
	if absf(pj.x - c.x) < l + 0.1 and absf(pj.z - c.z) < l + 0.1 and pj.y > -0.15 and pj.y < 0.35:
		s += 1.0
	for o: Dictionary in pz.values():
		if o.tipo == "peso":
			var d := centro(o) - c
			if maxf(absf(d.x), absf(d.z)) < l:
				s += float(o.kilos)
				if pj.y > 0.35 and pj.y < 3.2 and absf(pj.x - c.x) < 0.8 and absf(pj.z - c.z) < 0.8:
					s += 1.0                   # subido encima de la piedra también pesa
	return s

func abierta(id: int) -> bool:
	return pz.has(id) and float(pz[id].k) > 0.9

func echada(id: int) -> bool:
	return pz.has(id) and bool(pz[id].get("on", false))

const NECESITA := 3.0

func _physics_process(dt: float) -> void:
	if plaza == null or player == null:
		return
	reloj += dt
	player.manos_en = {}
	var quiere := {}
	for e: Dictionary in pz.values():
		if e.tipo == "placa":
			var c := carga(e)
			var antes := float(e.k)
			e.k = move_toward(antes, clampf(c / NECESITA, 0.0, 1.0), dt * 2.2)
			if absf(float(e.k) - antes) > 0.0 and c != float(e.get("ultima", 0.0)):
				sonido.emit("piedra", 0.5, 1.25)
				if c > 0.0 and c < NECESITA:
					aviso.emit("La losa tiembla… hace falta más peso")
			e.ultima = c
			for a in e.abre:
				quiere[a] = maxf(quiere.get(a, 0.0), 1.0 if c >= NECESITA else 0.09 * c)
			(e.aro as ShaderMaterial).set_shader_parameter("luz", 1.0 if c >= NECESITA else 0.25 + 0.2 * c)
		elif e.tipo == "reloj":
			var pisa := carga(e) > 0.0
			if pisa:
				if float(e.hasta) < reloj:
					sonido.emit("piedra", 0.8, 1.1)
				e.hasta = reloj + float(e.segundos)
			var queda := maxf(float(e.hasta) - reloj, 0.0)
			e.queda = queda
			e.k = move_toward(float(e.k), 1.0 if pisa else 0.0, dt * 6.0)
			for a in e.abre:
				quiere[a] = maxf(quiere.get(a, 0.0), 1.0 if queda > 0.0 else 0.0)
			(e.aro as ShaderMaterial).set_shader_parameter("resto", queda / float(e.segundos) if queda > 0.0 else 1.0)
			(e.aro as ShaderMaterial).set_shader_parameter("luz", 1.0 if queda > 0.0 else 0.35)
			if queda > 0.0 and not pisa:           # el tic-tac se acelera al final
				var ritmo := 0.5 if queda > 2.5 else 0.25
				if floori(queda / ritmo) != floori((queda + dt) / ritmo):
					sonido.emit("tic", 0.7, 1.0 if queda > 2.5 else 1.35)
		elif e.tipo == "palanca" and bool(e.get("on", false)):
			if int(_accion.get("id", -1)) == int(e.id):
				continue
			e.k = move_toward(float(e.k), 1.0, dt * (0.42 if e.get("estilo", "") == "rueda" else 1.5))
			if e.get("estilo", "") == "rueda" and float(e.k) < 1.0 and floori(float(e.k) * 9.0) != floori((float(e.k) - dt * 0.42) * 9.0):
				sonido.emit("roce", 0.5, 1.5)
	for e: Dictionary in pz.values():
		if e.get("vuelve", false):                     # la soltó a medias: vuelve sola a su sitio
			e.k = move_toward(float(e.k), 0.0, dt * 1.5)
			e.vuelve = float(e.k) > 0.0 and int(_accion.get("id", -1)) != int(e.id) and not e.get("on", false)
		if e.tipo == "puerta":
			_puerta(e, maxf(quiere.get(int(e.id), 0.0), 1.0 if e.get("fija", false) else 0.0), dt)
		elif e.tipo == "tramo" and e.has("sale"):
			var t := reloj - float(e.sale)
			if t > 0.0 and float(e.k) < 1.0:
				if float(e.k) == 0.0:
					_solido(e.n, true)
				e.k = minf(float(e.k) + dt / 1.5, 1.0)
				if float(e.k) >= 1.0:
					sonido.emit("golpe", 0.9, 0.8)
					temblor.emit(0.35)
	_empujar(dt)
	_palancas(dt)
	for e: Dictionary in pz.values():
		_poner(e)

## La losa sube despacio y cae a plomo, pero nunca encima de nadie.
func _puerta(e: Dictionary, hasta: float, dt: float) -> void:
	var k := float(e.k)
	e.tiembla = 0.0
	if hasta > k:
		if k < 0.02 and hasta > 0.5:
			sonido.emit("piedra", 1.0, 0.7)
		e.k = minf(k + dt / 1.1, hasta)
		e.v = 0.0
		if hasta < 1.0:
			e.tiembla = sin(reloj * 60.0) * 0.004
	elif hasta < k:
		var d := plaza.to_local(player.global_position) - (e.p as Vector3)
		if Vector2(d.x, d.z).length() < 1.35 and d.y < 2.6 and k > 0.1:
			e.v = 0.0
			return
		e.v = float(e.v) + 1.6 * dt
		e.k = maxf(k - float(e.v) * dt, hasta)
		if float(e.k) <= 0.0:
			sonido.emit("golpe", 1.0, 0.7)
			temblor.emit(0.3)

## Empujar: pegado a una cara y con el joystick hacia ella, la pieza avanza en recto con su peso.
func _empujar(dt: float) -> void:
	var w := player.wish_dir()
	var pj := plaza.to_local(player.global_position)
	var hay := -1
	var dir := Vector3.ZERO
	if _accion.is_empty() and player.state == PlayerController.State.GROUND and w.length() > 0.25 and player.jump_load <= 0.0:
		for e: Dictionary in pz.values():
			if e.tipo != "peso":
				continue
			var d := centro(e) - pj
			var ex := absf(d.x) > absf(d.z)
			var a := Vector3(signf(d.x), 0, 0) if ex else Vector3(0, 0, signf(d.z))
			var lejos := absf(d.x) if ex else absf(d.z)
			var lado := absf(d.z) if ex else absf(d.x)
			if lejos < float(e.lado) * 0.5 + PASO and lado < float(e.lado) * 0.5 + 0.05 and absf(d.y) < 0.3 and w.normalized().dot(a) > 0.72:
				hay = int(e.id)
				dir = a
	for e: Dictionary in pz.values():
		if e.tipo == "peso" and int(e.id) != hay:
			e.v = 0.0
	if hay < 0:
		_empuja = 0.0
		_que = -1
		return
	var e: Dictionary = pz[hay]
	_empuja = _empuja + dt if _que == hay else 0.0
	_que = hay
	var cara := centro(e)
	var lat := dir.cross(Vector3.UP)
	var alto := 1.12 if e.nombre == "estatua" else 0.92
	var firme := smoothstep(0.0, 0.25, _empuja)
	# manos a la altura del hombro del atleta, no del centro de la pieza
	var des := 0.0 if e.nombre == "estatua" else clampf((pj - cara).dot(lat), -0.35, 0.35)
	player.manos_en = {"hl": plaza.to_global(cara + _piel(e, dir, lat, des - 0.17, alto)), "hr": plaza.to_global(cara + _piel(e, dir, lat, des + 0.17, alto)),
		"w": firme, "inclina": 0.66 if e.nombre == "estatua" else 0.56, "baja": 0.17 if e.nombre == "estatua" else 0.22, "n": plaza.global_basis * -dir,
		"avance": (e.off as Vector3).dot(dir), "base": float(e.lado) * 0.5 - minf(-_piel(e, dir, lat, des - 0.17, alto).dot(dir), -_piel(e, dir, lat, des + 0.17, alto).dot(dir))}
	if _empuja < 0.28:
		return
	var tope := (0.95 if e.nombre == "estatua" else 1.25) * clampf(w.length(), 0.4, 1.0)
	e.v = move_toward(float(e.v), tope, dt * 1.4)
	var paso := dir * float(e.v) * dt
	if not _cabe(e, paso, dir):
		if float(e.v) > 0.3:
			sonido.emit("golpe", 0.5, 1.2)
		e.v = 0.0
		return
	e.off = (e.off as Vector3) + paso
	player.stick_t = 0.1                      # el atleta va al paso de la piedra
	player.stick_cap = float(e.v) + 0.3
	if floori(reloj / 0.42) != floori((reloj - dt) / 0.42):
		sonido.emit("roce", 0.55, 0.85 if e.nombre == "estatua" else 1.05)

## Punto de la piedra de verdad (no de su caja) donde se apoya una mano, respecto al centro de la pieza.
func _piel(e: Dictionary, dir: Vector3, lat: Vector3, x: float, y: float) -> Vector3:
	if not e.has("piel"):
		var v := PackedVector3Array()
		for mi: MeshInstance3D in (e.n as Node).find_children("*", "MeshInstance3D", true, false):
			var t := plaza.global_transform.affine_inverse() * mi.global_transform
			for p in mi.mesh.get_faces():
				var q := t * p - centro(e)
				if q.y > 0.6 and q.y < 1.4:
					v.append(q)
		e.piel = v
	var c := "%s %.2f %.2f" % [dir, x, y]
	if not e.has(c):
		var fuera := 0.0
		for q: Vector3 in e.piel:
			if absf(q.y - y) < 0.1 and absf(q.dot(lat) - x) < 0.07:
				fuera = maxf(fuera, -q.dot(dir))
		e[c] = fuera if fuera > 0.0 else float(e.lado) * 0.5
	return lat * x + Vector3.UP * y - dir * float(e[c])

## ¿Cabe la pieza un paso más allá, con suelo debajo y sitio para rodearla?
func _cabe(e: Dictionary, paso: Vector3, dir: Vector3) -> bool:
	var esp := get_world_3d().direct_space_state
	var l := float(e.lado)
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(l - 0.06, 0.7, l - 0.06) + dir.abs() * HOLGURA
	q.shape = b
	q.exclude = [player.get_rid(), (e.n as AnimatableBody3D).get_rid()]
	q.collision_mask = 1
	var c := centro(e) + paso
	q.transform = plaza.global_transform * Transform3D(Basis(), c + dir * HOLGURA * 0.5 + Vector3.UP * 0.55)
	if not esp.intersect_shape(q, 1).is_empty():
		return false
	var lat := dir.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		var p := plaza.to_global(c + dir * (l * 0.5 + 0.7) + lat * s * l * 0.4 + Vector3.UP * 0.5)
		var r := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 0.8, 1, q.exclude)
		if esp.intersect_ray(r).is_empty():
			return false
	return true

func cerca_de_palanca() -> int:
	var pj := plaza.to_local(player.global_position)
	for e: Dictionary in pz.values():
		if e.tipo == "palanca" and not e.get("on", false):
			var d := (e.p as Vector3) - pj
			if Vector2(d.x, d.z).length() < 1.6 and absf(d.y) < 1.3:
				return int(e.id)
	return -1

## AGARRAR: el atleta se coloca delante, agarra la pieza con las dos manos y hace fuerza con el cuerpo. SALTAR lo suelta.
func _palancas(dt: float) -> void:
	var id := cerca_de_palanca()
	if _accion.is_empty():
		if id >= 0 and player.state == PlayerController.State.GROUND and player.rail.is_empty() and (player.usa_buffer > 0.0 or player.grab_buffer > 0.0 or player.intent.grab_pressed or player.intent.usar):
			player.grab_buffer = 0.0
			player.usa_buffer = 0.0
			_accion = _sitio(pz[id])
		else:
			return
	var e: Dictionary = pz[_accion.id]
	var es: String = _accion.estilo
	if player.state != PlayerController.State.GROUND or player.stun > 0.0 or player.jump_load > 0.0:
		_suelta()
		return
	_accion.t = float(_accion.t) + dt
	var pj := player.global_position
	var falta: Vector3 = (_accion.sitio as Vector3) - pj
	falta.y = 0.0
	if _accion.va:                                    # camina hasta su sitio, rodeando la bancada si hace falta
		var paso := _paso(e, falta)
		var d := paso.length()
		var m := player.intent.move
		if float(_accion.t) > 3.0 or (float(_accion.t) > 0.4 and m.length() > 0.5 and _quiere(m).dot(falta.normalized()) < -0.4):
			_suelta()
			return
		if falta.length() > 0.06:
			player.guia = paso / maxf(d, 0.001) * clampf(d * 2.0, 0.22, 0.85)
			return
		player.guia = Vector3.ZERO
		var g := player.facing.signed_angle_to(_accion.mira, Vector3.UP)
		player.facing = player.facing.rotated(Vector3.UP, clampf(g, -dt * 9.0, dt * 9.0)).normalized()
		if absf(g) > 0.12 or player.horizontal_velocity().length() > 0.35:
			return
		_accion.va = false
		_accion.t = 0.0
	player.guia = Vector3.ZERO
	player.facing = player.facing.slerp(_accion.mira, 1.0 - exp(-12.0 * dt)).normalized()
	player.global_position += falta * (1.0 - exp(-8.0 * dt))
	var t: float = _accion.t
	var s := AgarreMec.fuerza(es, t)
	if not e.get("on", false):
		if s > 0.0:
			if not _accion.get("suena", false):
				_accion.suena = true
				sonido.emit("roce", 0.7, 0.9)
			if es == "rueda" and floori(s * 9.0) != floori(float(_accion.get("s", 0.0)) * 9.0):
				sonido.emit("roce", 0.5, 1.5)
		if s >= (0.97 if es == "palanca" else 0.8):
			echar(int(e.id))
			if es == "palanca":
				temblor.emit(0.12)
	_accion.s = s
	if s < 1.0:
		e.k = AgarreMec.pieza(es, s)
	elif es != "cadena" or t > float(AgarreMec.TIEMPOS.cadena[0]) + float(AgarreMec.TIEMPOS.cadena[1]) + 0.2:
		e.k = move_toward(float(e.k), 1.0, dt * 1.2)      # la cadena vuelve a subir cuando la ha soltado
	_poner(e)
	if t >= AgarreMec.dura(es):
		_suelta()
		return
	var c := AgarreMec.cuerpo(es, t, _accion.sitio, _accion.mira)
	player.manos_en = {"cuerpo": c, "agarre": _agarre(e, es, c)}

func _suelta() -> void:
	if not _accion.is_empty():
		var e: Dictionary = pz[_accion.id]
		if not e.get("on", false):
			e.vuelve = true
	_accion = {}
	player.guia = Vector3.INF

func _quiere(m: Vector2) -> Vector3:
	return Vector3(cos(player.camera_yaw), 0, -sin(player.camera_yaw)) * m.x + Vector3(-sin(player.camera_yaw), 0, -cos(player.camera_yaw)) * m.y

## Dónde se pone y hacia dónde mira. La cadena se coge por cualquiera de los dos lados; la palanca, por el que está inclinada.
func _sitio(e: Dictionary) -> Dictionary:
	var es: String = e.get("estilo", "palanca")
	var d: Vector3 = e.dir
	var pj := plaza.to_local(player.global_position)
	if es == "cadena" and d.dot(pj - (e.p as Vector3)) > 0.0:
		d = -d
	var q := (e.p as Vector3) - d * float(AgarreMec.SITIO[es])
	q.y = pj.y
	return {"id": int(e.id), "estilo": es, "va": true, "t": 0.0, "sitio": plaza.to_global(q), "mira": (plaza.global_basis * d).normalized()}

## Siguiente punto del camino a su sitio: si la bancada queda en medio, la rodea por el lado más cercano.
func _paso(e: Dictionary, falta: Vector3) -> Vector3:
	if _accion.estilo != "palanca":
		return falta
	var d: Vector3 = _accion.mira
	var l := d.cross(Vector3.UP)
	var r := player.global_position - plaza.to_global(e.p)
	var a := r.dot(d)
	var b := r.dot(l)
	if a < -0.88:
		return falta
	var sg := -1.0 if b < 0.0 else 1.0
	var q := Vector2(-1.0, 0.86 * sg) if absf(b) > 0.76 else Vector2(a, 0.86 * sg)
	return d * (q.x - a) + l * (q.y - b)

## Dónde está ahora mismo el agarre de cada mano, sobre la pieza que se mueve.
func _agarre(e: Dictionary, es: String, c: Dictionary) -> Dictionary:
	var w: float = c.manos
	var mira: Vector3 = _accion.mira
	var der := mira.cross(Vector3.UP).normalized()
	var out := {}
	var p := Vector3.ZERO
	if es == "palanca":
		p = plaza.to_global((e.n as Node3D).transform * ((e.p as Vector3) + (Vector3.UP * 0.86 + (e.caida as Vector3) * 0.5) * 1.18))
	elif es == "cadena":
		p = plaza.to_global((e.p as Vector3) + Vector3(0, 1.1 + (e.n as Node3D).position.y, 0))
	else:
		p = plaza.to_global((e.p as Vector3) - (e.dir as Vector3) * 0.1)
		var giro := TAU * VUELTAS * float(e.k)
		var tramo := deg_to_rad(100.0)                 # lo que acompaña cada mano antes de soltar y volver a coger
		for i in 2:
			var ciclo := fposmod(giro / (tramo / 0.65) + 0.33 + 0.5 * i, 1.0)
			var suelta := clampf((ciclo - 0.65) / 0.35, 0.0, 1.0)
			var an := deg_to_rad(14.0) * (1.0 if i == 1 else -1.0) + lerpf(-0.5, 0.5, minf(ciclo / 0.65, 1.0) - smoothstep(0.0, 1.0, suelta)) * tramo + (PI if i == 0 else 0.0)
			var rad := der * cos(an) + Vector3.UP * sin(an)
			out[["l", "r"][i]] = {"p": p + rad * 0.43 - mira * 0.09 * sin(suelta * PI), "dentro": -rad, "w": w, "libre": suelta > 0.0}
		return out
	for i in 2:
		out[["l", "r"][i]] = {"p": p + der * (0.105 if es == "palanca" else 0.17) * (-1.0 if i == 0 else 1.0), "eje": der, "w": w}
	return out

## Echa la palanca (sin más: lo usan también la partida guardada y las pruebas).
func echar(id: int, callado := false) -> void:
	var e: Dictionary = pz[id]
	if e.get("on", false):
		return
	e.on = true
	if callado:
		e.k = 1.0
	else:
		sonido.emit("piedra", 0.9, 1.0)
	match id:
		304:
			pz[300].fija = true
			for i in 6:
				if pz.has(320 + i):
					pz[320 + i].sale = reloj + (0.0 if callado else 0.9 + i * 0.42)
		314:
			pz[310].fija = true
			pz[312].fija = true
		330:
			for i in [331, 332]:
				if pz.has(i):
					pz[i].fija = true
	palanca_echada.emit(id)

## Las piedras vuelven a su sitio (REINICIAR), salvo la que ya está haciendo su trabajo.
func recolocar() -> void:
	for e: Dictionary in pz.values():
		if e.tipo == "peso":
			var d := centro(e) - (pz[301].p as Vector3)
			if maxf(absf(d.x), absf(d.z)) > float(pz[301].lado) * 0.5:
				e.off = Vector3.ZERO
				e.v = 0.0
