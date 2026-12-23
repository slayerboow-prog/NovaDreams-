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
const HOLGURA := 0.95                     # hueco que se deja siempre detrás: nunca se atasca contra un muro

var plaza: MuestraRuinas
var player: PlayerController
var pz := {}                              # id -> estado de la pieza
var reloj := 0.0
var _empuja := 0.0                        # segundos empujando la misma cara
var _que := -1
var _mano := 0.0                          # segundos que dura el gesto de la palanca
var _tira := -1
var _dura := 0.95
var _mats := {}

func montar(p: MuestraRuinas, j: PlayerController) -> void:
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
				var g := Basis(e.eje as Vector3, TAU * 1.5 * k)
				n.transform = Transform3D(g, (e.p as Vector3) - g * (e.p as Vector3))
				return
			var b := Basis(e.eje as Vector3, 1.05 * k * signf((e.eje as Vector3).cross(Vector3.UP).dot(e.dir)))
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
			e.k = move_toward(float(e.k), 1.0, dt * (0.42 if e.get("estilo", "") == "rueda" else 1.5))
			if e.get("estilo", "") == "rueda" and float(e.k) < 1.0 and floori(float(e.k) * 9.0) != floori((float(e.k) - dt * 0.42) * 9.0):
				sonido.emit("roce", 0.5, 1.5)
	for e: Dictionary in pz.values():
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
	if player.state == PlayerController.State.GROUND and w.length() > 0.25 and player.jump_load <= 0.0:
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
	var cara := centro(e) - dir * (0.27 if e.nombre == "estatua" else float(e.lado) * 0.5)
	var lat := dir.cross(Vector3.UP)
	var alto := 1.32 if e.nombre == "estatua" else 0.86
	var firme := smoothstep(0.0, 0.25, _empuja)
	# manos a la altura del hombro del atleta, no del centro de la pieza
	var c2 := cara + lat * clampf((pj - cara).dot(lat), -0.35, 0.35)
	player.manos_en = {"hl": plaza.to_global(c2 - lat * 0.2 + Vector3.UP * alto), "hr": plaza.to_global(c2 + lat * 0.2 + Vector3.UP * alto), "w": firme, "inclina": 0.42, "n": -dir}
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

func _palancas(dt: float) -> void:
	var id := cerca_de_palanca()
	if id >= 0 and player.state == PlayerController.State.GROUND and (player.grab_buffer > 0.0 or player.intent.grab_pressed):
		player.grab_buffer = 0.0
		echar(id)
		_tira = id
		_mano = 0.95
		_dura = 2.3 if pz[id].get("estilo", "") == "rueda" else 0.95
		_mano = _dura
	if _mano > 0.0:
		_mano -= dt
		var e: Dictionary = pz[_tira]
		var punta := (e.n as Node3D).transform * ((e.p as Vector3) + (Vector3.UP * 0.86 - (e.dir as Vector3) * 0.5) * 1.18)
		if e.get("estilo", "") == "cadena":
			punta = (e.p as Vector3) + Vector3(0, 1.1 + (e.n as Node3D).position.y, 0)
		elif e.get("estilo", "") == "rueda":
			punta = (e.p as Vector3) + (e.eje as Vector3) * 0.1
		var d := punta - plaza.to_local(player.global_position)
		d.y = 0.0
		if d.length() < 1.3 and player.state == PlayerController.State.GROUND:
			player.facing = player.facing.slerp(d.normalized(), 0.2).normalized() if d.length() > 0.1 and player.facing.dot(d) > 0.0 else player.facing
			var l: Vector3 = e.eje
			if d.cross(Vector3.UP).dot(l) < 0.0:
				l = -l
			player.manos_en = {"hl": plaza.to_global(punta - l * 0.1), "hr": plaza.to_global(punta + l * 0.1), "w": smoothstep(0.0, 0.2, _dura - _mano) * smoothstep(0.0, 0.25, _mano), "inclina": 0.2, "n": -d.normalized()}
			if e.get("estilo", "") == "rueda":            # las manos van con el aro y sueltan para volver a coger
				var g := sin(reloj * 5.0) * 0.55
				var r := Vector3(0, sin(g), 0) + Vector3(0, 0, cos(g))
				player.manos_en.hl = plaza.to_global(punta - r * 0.42)
				player.manos_en.hr = plaza.to_global(punta + r * 0.42)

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
