class_name BcnInteractivo
extends Node3D
## Todo el mobiliario responde al atleta: lo ligero sale rodando, los coches pitan, los toldos rebotan, y lo demás suena,
## tiembla o suelta algo. No toca al personaje: solo mira dónde está.

const CEL := 3.0
## lo que se empuja: [tamaño, kilos, sonido]
const MUEVE := {"silla": [Vector3(0.42, 0.85, 0.45), 4.0, "madera"], "cubo": [Vector3(0.55, 0.9, 0.5), 7.0, "metal"], "papelera": [Vector3(0.4, 0.86, 0.4), 6.0, "metal"],
	"maceta": [Vector3(0.24, 0.35, 0.24), 2.0, "barro"], "pizarra": [Vector3(0.6, 0.98, 0.3), 4.0, "madera"], "cono": [Vector3(0.34, 0.66, 0.34), 1.5, "goma"], "bolsa": [Vector3(0.7, 0.45, 0.6), 3.0, "blando"],
	"pelota": [Vector3(0.22, 0.22, 0.22), 0.45, "goma"], "saco": [Vector3(0.46, 0.18, 0.7), 12.0, "blando"]}
## lo que reacciona en su sitio: [radio, alto, sonido, color de lo que suelta, cuántos, temblor]
const REACCIONA := {"a4": [2.6, 1.6, "claxon", Color(0, 0, 0, 0), 0, 0.012], "a4b": [2.6, 1.6, "claxon", Color(0, 0, 0, 0), 0, 0.012], "turismo": [2.4, 1.6, "claxon", Color(0, 0, 0, 0), 0, 0.012], "ranchera": [2.5, 1.7, "claxon", Color(0, 0, 0, 0), 0, 0.012], "taxi": [2.5, 1.7, "claxon", Color(0, 0, 0, 0), 0, 0.012],
	"furgoneta": [2.7, 2.1, "claxon", Color(0, 0, 0, 0), 0, 0.01], "moto": [1.25, 1.2, "claxon", Color(0, 0, 0, 0), 0, 0.02], "coche_tapado": [2.4, 1.6, "blando", Color(0.6, 0.6, 0.62), 8, 0.02],
	"platano": [0.9, 9.0, "hojas", Color(0.42, 0.45, 0.14), 22, 0.012], "naranjo": [0.9, 3.2, "hojas", Color(0.9, 0.42, 0.05), 12, 0.03], "palmera": [0.8, 9.0, "hojas", Color(0.3, 0.38, 0.14), 8, 0.012], "jardinera": [1.25, 1.2, "hojas", Color(0.85, 0.3, 0.45), 14, 0.02],
	"flores": [1.2, 1.3, "hojas", Color(0.9, 0.3, 0.55), 26, 0.015], "fruta": [1.2, 1.2, "blando", Color(0.9, 0.42, 0.06), 14, 0.015], "puesto": [1.9, 3.0, "madera", Color(0.8, 0.7, 0.4), 12, 0.008], "quiosco": [1.8, 3.6, "papel", Color(0.95, 0.94, 0.9), 22, 0.006],
	"fuente": [1.9, 1.2, "agua", Color(0.75, 0.9, 1.0), 34, 0.0], "banco": [1.45, 1.1, "madera", Color(0, 0, 0, 0), 0, 0.012], "contenedor": [1.0, 1.7, "metal", Color(0, 0, 0, 0), 0, 0.03], "buzon": [0.6, 1.5, "papel", Color(1, 1, 0.96), 9, 0.03],
	"mesa": [0.8, 1.0, "cristalino", Color(0.7, 0.85, 0.8), 6, 0.03], "sombrilla": [1.4, 3.0, "blando", Color(0, 0, 0, 0), 0, 0.03], "ropa": [1.0, 1.0, "blando", Color(0, 0, 0, 0), 0, 0.12], "colgante": [0.8, 0.9, "hojas", Color(0.9, 0.5, 0.6), 8, 0.05], "clima": [0.95, 1.3, "metal", Color(0, 0, 0, 0), 0, 0.03],
	"persiana": [0.8, 2.5, "metal", Color(0, 0, 0, 0), 0, 0.02], "armario": [0.6, 1.3, "chispa", Color(0.6, 0.85, 1.0), 18, 0.02], "aparcabici": [1.45, 1.0, "metal", Color(0, 0, 0, 0), 0, 0.02], "bici": [0.95, 1.1, "timbre", Color(0, 0, 0, 0), 0, 0.06], "farol_pared": [0.7, 1.5, "cristalino", Color(1, 0.8, 0.45), 6, 0.04],
	"mupi": [0.9, 2.8, "metal", Color(0, 0, 0, 0), 0, 0.012], "banderola": [0.6, 4.8, "metal", Color(0, 0, 0, 0), 0, 0.02], "senal": [0.5, 2.8, "metal", Color(0, 0, 0, 0), 0, 0.05], "semaforo": [0.6, 3.8, "clic", Color(0, 0, 0, 0), 0, 0.02], "barrera": [1.1, 1.1, "madera", Color(0, 0, 0, 0), 0, 0.01],
	"hormigonera": [0.9, 1.4, "metal", Color(0.7, 0.68, 0.64), 10, 0.03], "foco": [2.2, 1.4, "clic", Color(0, 0, 0, 0), 0, 0.03], "palet": [0.9, 0.5, "madera", Color(0, 0, 0, 0), 0, 0.02], "ladrillos": [0.9, 1.1, "barro", Color(0.6, 0.28, 0.17), 6, 0.01],
	"drac": [2.2, 2.4, "cristalino", Color(0.1, 0.5, 0.7), 14, 0.0], "e_caballo": [2.4, 4.0, "campanita", Color(0, 0, 0, 0), 0, 0.0], "e_gotica": [2.4, 4.0, "campanita", Color(0, 0, 0, 0), 0, 0.0], "e_gato": [2.4, 3.4, "campanita", Color(0, 0, 0, 0), 0, 0.0], "e_ballena": [2.4, 3.6, "agua", Color(0.75, 0.9, 1.0), 16, 0.0], "e_toro": [2.4, 3.6, "campanita", Color(0, 0, 0, 0), 0, 0.0],
	"escaparate": [1.25, 2.6, "cristal", Color(0.75, 0.9, 1.0), 26, 0.0], "campana": [1.4, 1.6, "campana", Color(0, 0, 0, 0), 0, 0.05], "vapor": [0.8, 1.6, "vapor", Color(0, 0, 0, 0), 0, 0.0]}

signal tocado(nombre: String, pos: Vector3)
var jugador: PlayerController
var cuenta := {}                       # nombre -> veces (para las pruebas)
var _rej := {}                         # celda -> [entradas]
var _sec := {}                         # sector -> [entradas]
var _sueltos: Array = []
var _tiembla: Array = []
var _voces: Array[AudioStreamPlayer3D] = []
var _iv := 0
var _vel := 0.0                        # velocidad de hace un instante: al chocar ya es cero
var _tol := {}
static var _son := {}
var _n_id := 0
var _distrito: BcnDistrito
var _frios: Array = []                 # objetos que descansan un momento antes de volver a reaccionar
var _fijos := {}                       # objeto suelto cercano -> cuerpo sólido: se puede saltar, pisar y usar de escalón

func monta(p: PlayerController, d: BcnDistrito) -> void:
	jugador = p
	_distrito = d
	d.puesto.connect(_entra)
	d.quitado.connect(_sale)
	for i in 6:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 7.0
		a.max_distance = 60.0
		add_child(a)
		_voces.append(a)

## Los objetos de un sector recién puesto se apuntan poco a poco (varios cientos de golpe eran un tirón)
var _llegan: Array = []                # [sector, clase, datos de la clase, por cuál va]
func _entra(k: Vector2i, pz: Dictionary) -> void:
	_sec[k] = []
	for n: String in pz:
		if not n.begins_with("_") and (MUEVE.has(n) or REACCIONA.has(n)):
			_n_id += 100000
			_llegan.append([k, n, pz[n], 0, _n_id])
	for e: Array in pz.get("_escaparates", []):
		_apunta({"n": "escaparate", "mm": null, "i": 0, "p": Vector3(e[0], e[1], e[2]), "x": Transform3D(), "e": 1.0, "t": 0.0, "k": k, "c": Color.WHITE})
	_tol[k] = pz["_toldos"]
	_pon_toldos()

func _apunta(o: Dictionary) -> void:
	_sec[o.k].append(o)
	var c := Vector2i(floori(o.p.x / CEL), floori(o.p.z / CEL))
	if not _rej.has(c):
		_rej[c] = []
	_rej[c].append(o)

func _apunta_algunos(hasta: int) -> void:
	while not _llegan.is_empty():
		var a: Array = _llegan[0]
		var z: Dictionary = a[2]
		var li: PackedFloat32Array = z.l
		var i: int = a[3]
		while i * 8 < li.size():
			var j := i * 8
			var p := Vector3(li[j], li[j + 1], li[j + 2])
			_apunta({"n": a[1], "mm": z.mm, "i": i, "p": p, "x": Transform3D(Basis(Vector3.UP, li[j + 3]).scaled(Vector3.ONE * li[j + 4]), p - z.base), "id": a[4] + i,
				"base": z.base, "e": li[j + 4], "t": 0.0, "k": a[0], "c": Color(li[j + 5], li[j + 6], li[j + 7])})
			i += 1
			if i & 7 == 0 and Time.get_ticks_usec() > hasta:
				a[3] = i
				return
		_llegan.pop_front()

func _sale(k: Vector2i) -> void:
	_llegan = _llegan.filter(func(a): return a[0] != k)
	for o in _sec.get(k, []):
		var c := Vector2i(floori(o.p.x / CEL), floori(o.p.z / CEL))
		if _rej.has(c):
			_rej[c].erase(o)
		o.t = -1.0
	_sec.erase(k)
	_tol.erase(k)
	_pon_toldos()
	_sueltos = _sueltos.filter(func(s): return is_instance_valid(s.b) and _suelta_si(s, k))
	_tiembla = _tiembla.filter(func(o): return o.k != k)

func _suelta_si(s: Dictionary, k: Vector2i) -> bool:
	if s.o.k == k:
		s.b.queue_free()
		return false
	return true

## Los toldos son camas elásticas del propio juego (mismo formato)
func _pon_toldos() -> void:
	var l := []
	for k in _tol:
		for t: Array in _tol[k]:
			l.append({"rect": Rect2(t[0] - t[3] * 0.5, t[1] - t[4] * 0.5, t[3], t[4]), "y": float(t[2]), "node": self, "rest_y": 0.0})
	jugador.trampolines = l

func _physics_process(dt: float) -> void:
	if not is_instance_valid(jugador):
		return
	if not _llegan.is_empty():
		_apunta_algunos(Time.get_ticks_usec() + 700)
	position.y = 0.0                       # (la cama elástica mueve su nodo: aquí no hay lona que hundir)
	var p := jugador.global_position
	_vel = maxf(jugador.velocity.length(), _vel - dt * 14.0)
	var c := Vector2i(floori(p.x / CEL), floori(p.z / CEL))
	var cerca := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for o in _rej.get(c + Vector2i(dx, dz), []):
				if o.t > 0.0:
					continue
				var d: Vector3 = p - o.p
				var h := Vector2(d.x, d.z).length()
				if MUEVE.has(o.n):
					var m: Array = MUEVE[o.n]
					if o.n != "pelota":
						cerca[_solido(o, m)] = true
					if h < 0.50 + maxf(m[0].x, m[0].z) * 0.5 and d.y < m[0].y * o.e - 0.12 and d.y > -1.7:
						if _vel > EMPUJON or o.n == "pelota":
							_quita(_id(o))
							_empuja(o, m, d)
				else:
					var r: Array = REACCIONA[o.n]
					if h < r[0] * maxf(o.e if o.e < 3.0 else 1.0, 0.8) and d.y < r[1] + 0.3 and d.y > -1.9 and (_vel > (3.5 if o.n == "escaparate" else 1.2) or jugador.state == PlayerController.State.HANG):
						_reacciona(o, r)
	for i in _fijos.keys():
		if not cerca.has(i):
			_quita(i)
	for o in _frios.duplicate():               # solo los que acaban de reaccionar
		o.t -= dt
		if o.t <= 0.0:
			_frios.erase(o)
	for s in _sueltos.duplicate():
		s.t -= dt
		if s.t <= 0.0 and s.b.global_position.distance_to(p) > 9.0:
			s.b.queue_free()
			_sueltos.erase(s)
			s.o.mm.set_instance_transform(s.o.i, s.o.x)
			s.o.t = 0.0
	for o in _tiembla.duplicate():
		o.tt -= dt
		var a: float = maxf(o.tt, 0.0) * o.am
		var x: Transform3D = o.x
		x.basis = x.basis * Basis(Vector3.RIGHT, sin(o.tt * 46.0) * a) * Basis(Vector3.FORWARD, cos(o.tt * 39.0) * a)
		_distrito.mueve(o.n, o.mm, o.i, x if o.tt > 0.0 else o.x)
		if o.tt <= 0.0:
			_tiembla.erase(o)

## A menos de esta velocidad (m/s) el objeto aguanta; más deprisa, sale despedido
const EMPUJON := 3.0
func _id(o: Dictionary) -> int:
	return int(o.id)

func _solido(o: Dictionary, m: Array) -> int:
	var i := _id(o)
	if not _fijos.has(i):
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = (m[0] as Vector3) * float(o.e)
		cs.shape = bx
		cs.position.y = bx.size.y * 0.5
		b.add_child(cs)
		add_child(b)
		b.global_transform = Transform3D((o.x.basis as Basis).orthonormalized(), o.p)
		_fijos[i] = b
	return i

func _quita(i: int) -> void:
	if _fijos.has(i):
		_fijos[i].queue_free()
		_fijos.erase(i)

func _empuja(o: Dictionary, m: Array, d: Vector3) -> void:
	o.t = 999.0
	cuenta[o.n] = int(cuenta.get(o.n, 0)) + 1
	var b := RigidBody3D.new()
	b.collision_layer = 8                 # el atleta (máscara 1) no tropieza con ellos: los aparta
	b.collision_mask = 1 | 8
	b.mass = m[1]
	b.angular_damp = 0.8
	var cs := CollisionShape3D.new()
	if o.n == "pelota":
		var e := SphereShape3D.new()
		e.radius = 0.11
		cs.shape = e
		var pm := PhysicsMaterial.new()
		pm.bounce = 0.72
		b.physics_material_override = pm
	else:
		var bx := BoxShape3D.new()
		bx.size = (m[0] as Vector3) * float(o.e)
		cs.shape = bx
	cs.position.y = m[0].y * o.e * 0.5
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = o.mm.mesh
	mi.scale = Vector3.ONE * o.e
	b.add_child(mi)
	add_child(b)
	b.global_transform = Transform3D((o.x.basis as Basis).orthonormalized(), o.p + Vector3.UP * 0.03)
	var v := jugador.velocity
	var hv := Vector3(v.x, 0, v.z)
	var dir := (hv.normalized() * 1.0 - Vector3(d.x, 0, d.z).normalized() * 0.55).normalized()
	b.linear_velocity = dir * (hv.length() * (0.95 if m[1] < 5.0 else 0.65) + 0.8) + Vector3.UP * (1.2 + hv.length() * 0.16)
	b.angular_velocity = dir.cross(Vector3.DOWN) * (2.0 + hv.length() * 0.5)
	(o.mm as MultiMesh).set_instance_transform(o.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), o.x.origin))
	_sueltos.append({"b": b, "o": o, "t": 22.0})
	_suena(m[2], o.p, clampf(hv.length() / 7.0, 0.35, 1.0))
	tocado.emit(o.n, o.p)

func _reacciona(o: Dictionary, r: Array) -> void:
	o.t = 6.5 if r[2] == "claxon" else 3.0
	_frios.append(o)
	cuenta[o.n] = int(cuenta.get(o.n, 0)) + 1
	if r[2] == "claxon":                 # solo salta la alarma si se le sube encima o choca
		if o.n != "moto" and jugador.global_position.y < o.p.y + 0.55 and Vector2(jugador.global_position.x - o.p.x, jugador.global_position.z - o.p.z).length() > 1.7:
			o.t = 0.4
			cuenta[o.n] -= 1
			return
		_alarma(o)
	_suena(r[2], o.p + Vector3.UP, 0.9)
	if r[4] > 0:
		_suelta(o.p + Vector3.UP * minf(r[1] * (0.62 if r[1] > 5.0 else 0.6), 5.2), r[3], r[4], r[2])
	if r[5] > 0.0 and o.mm != null:
		o.am = r[5]
		o.tt = 0.7
		if not o in _tiembla:
			_tiembla.append(o)
	tocado.emit(o.n, o.p)

func _alarma(o: Dictionary) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.08)
	l.omni_range = 7.0
	l.light_energy = 0.0
	add_child(l)
	l.global_position = o.p + Vector3.UP * 1.0
	var t := l.create_tween()
	for i in 8:
		t.tween_property(l, "light_energy", 3.0, 0.05)
		t.tween_property(l, "light_energy", 0.0, 0.05).set_delay(0.3)
		t.tween_interval(0.3)
	t.tween_callback(l.queue_free)

func _suelta(p: Vector3, c: Color, n: int, cl: String) -> void:
	var s := CPUParticles3D.new()
	s.one_shot = true
	s.explosiveness = 0.9
	s.amount = n
	s.lifetime = 2.4 if cl in ["hojas", "papel"] else 1.1
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	s.emission_sphere_radius = 0.5 if cl != "hojas" else 1.0
	s.direction = Vector3.UP
	s.spread = 75.0
	s.initial_velocity_min = 0.8
	s.initial_velocity_max = 3.4
	s.gravity = Vector3(0.3, -1.6 if cl in ["hojas", "papel"] else -9.0, 0.1)
	s.angular_velocity_min = -320.0
	s.angular_velocity_max = 320.0
	var m := QuadMesh.new()
	m.size = Vector2(0.10, 0.13) if cl != "papel" else Vector2(0.21, 0.29)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if cl in ["agua", "chispa"]:
		m.size = Vector2(0.05, 0.05)
		mt.emission_enabled = true
		mt.emission = c * (0.4 if cl == "agua" else 2.0)
	m.material = mt
	s.mesh = m
	add_child(s)
	s.global_position = p
	s.emitting = true
	s.finished.connect(s.queue_free)

func suena(n: String, p: Vector3, vol := 1.0, tono := 1.0) -> void:
	_suena(n, p, vol, tono)

func _suena(n: String, p: Vector3, vol: float, tono := 1.0) -> void:
	var a := _voces[_iv]
	_iv = (_iv + 1) % _voces.size()
	a.stream = sonido(n)
	a.global_position = p
	a.volume_db = linear_to_db(clampf(vol, 0.05, 1.0)) - 4.0
	a.pitch_scale = tono * randf_range(0.93, 1.08)
	a.play()

## Sonidos calculados: [segundos, frecuencias, caída, ruido, caída del ruido]
const TONO := {"madera": [0.22, [180.0, 410.0], 26.0, 0.5, 40.0], "metal": [0.6, [520.0, 1270.0, 2310.0, 3420.0], 8.0, 0.35, 30.0], "barro": [0.25, [760.0, 1390.0], 24.0, 0.5, 34.0], "goma": [0.18, [130.0, 210.0], 24.0, 0.15, 50.0], "blando": [0.25, [90.0], 24.0, 0.45, 18.0],
	"hojas": [0.6, [], 1.0, 0.45, 6.0], "papel": [0.5, [], 1.0, 0.55, 8.0], "agua": [0.8, [], 1.0, 0.5, 5.0], "cristalino": [0.7, [2100.0, 3170.0, 4630.0], 9.0, 0.1, 60.0], "chispa": [0.35, [120.0, 3900.0], 12.0, 0.6, 12.0], "timbre": [0.8, [2350.0, 3140.0], 6.0, 0.0, 1.0],
	"clic": [0.08, [1900.0], 60.0, 0.4, 90.0], "campanita": [1.4, [880.0, 1320.0, 2210.0], 3.2, 0.0, 1.0], "cristal": [0.9, [2600.0, 3900.0, 5300.0], 7.0, 0.6, 9.0], "campana": [3.6, [98.0, 196.0, 233.0, 294.0, 392.0, 537.0], 1.1, 0.0, 1.0], "vapor": [0.7, [], 1.0, 0.4, 4.0], "oca": [0.38, [430.0, 860.0, 1290.0, 1720.0], 5.0, 0.12, 9.0], "piedra": [1.6, [46.0, 71.0], 1.6, 0.6, 1.8], "premio": [1.6, [523.0, 659.0, 784.0, 1047.0], 2.2, 0.0, 1.0], "mal": [0.45, [150.0, 159.0], 6.0, 0.1, 9.0]}
static func sonido(n: String) -> AudioStreamWAV:
	if _son.has(n):
		return _son[n]
	var hz := 16000
	var b := PackedByteArray()
	var rn := RandomNumberGenerator.new()
	rn.seed = hash(n)
	var seg: float = 2.8 if n == "claxon" else TONO[n][0]
	b.resize(int(seg * hz) * 2)
	var lp := 0.0
	for i in int(seg * hz):
		var t := float(i) / hz
		var s := 0.0
		if n == "claxon":
			s = (signf(sin(TAU * 415.0 * t)) + signf(sin(TAU * 523.0 * t))) * 0.16 * (1.0 if fmod(t, 0.7) < 0.36 else 0.0)
			lp += (s - lp) * 0.4
			s = lp
		else:
			var d: Array = TONO[n]
			for q in d[1].size():
				var arp: float = q * 0.09 if n == "premio" else 0.0
				if t >= arp:
					s += sin(TAU * d[1][q] * (t - arp) * (1.0 - 0.18 * t if n == "oca" else 1.0)) * exp(-(t - arp) * d[2]) * 0.5 / sqrt(float(d[1].size()))
			lp += (rn.randf_range(-1, 1) - lp) * (0.35 if n in ["agua", "blando", "piedra"] else 0.8)
			s += lp * d[3] * exp(-t * d[4])
			s *= minf(t * 300.0, 1.0)
		b.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 28000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = hz
	w.data = b
	_son[n] = w
	return w
