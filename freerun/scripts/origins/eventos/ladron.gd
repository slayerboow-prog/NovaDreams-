class_name Ladron
extends Node3D
## SECUNDARIA «ATRAPAR AL LADRÓN». En mitad de la ciudad alguien grita: le han robado. Sale la secundaria con ACEPTAR o
## DENEGAR. Si se acepta hay que alcanzar al ladrón, que huye corriendo por las calles; al alcanzarlo empieza el combate libre
## y, derrotado, se completa. Cada vez es distinto: el bolso de una señora, un teléfono, una mochila o una tienda.
signal acabada(resultado: String)       # atrapado · escapado · denegada

const CASOS := {
	"bolso": {"grito": "¡Socorro! ¡Mi bolso! ¡Que alguien lo pare!", "titulo": "LE HAN ROBADO EL BOLSO A UNA SEÑORA", "lleva": "bolso", "premio": 40},
	"movil": {"grito": "¡Eh! ¡Mi móvil! ¡Que alguien lo pare!", "titulo": "LE HAN QUITADO EL TELÉFONO DE LA MANO", "lleva": "movil", "premio": 35},
	"mochila": {"grito": "¡Mi mochila! ¡Socorro, que se la lleva!", "titulo": "LE HAN ARRANCADO LA MOCHILA", "lleva": "mochila", "premio": 40},
	"tienda": {"grito": "¡Socorro! ¡Han robado en la tienda! ¡Paradlo!", "titulo": "HAN ENTRADO A ROBAR EN UNA TIENDA", "lleva": "bolso", "premio": 55},
}
const CORRE := 5.6                      # m/s del ladrón (el atleta esprinta más)
const ALCANZA := 2.1
const SE_ESCAPA := 95.0                 # m de ventaja con los que se le pierde
const PLAZO := 75.0                     # s para alcanzarlo
var ev: EventosCiudad
var caso := ""
var estado := ""                        # pregunta · persigue · pelea · fin
var victima: Gente
var ladron: Gente
var rival: Luchador
var _ruta: Array = []
var _k := 0                             # el punto de la ruta al que va
var _sentido := 1
var _t := 0.0
var _decide := 0.0
var _marca: MeshInstance3D

static func lanza(e: EventosCiudad, cual: String, luchador: Luchador) -> Ladron:
	var l := Ladron.new()
	l.ev = e
	l.caso = cual
	l.rival = luchador
	e.add_child(l)
	if not l._empieza():
		l.queue_free()
		return null
	return l

func _punto(i: int) -> Vector3:
	var q: Array = _ruta[posmod(i, _ruta.size())]
	return Vector3(float(q[0]), float(q[1]), float(q[2]))

## El suelo de verdad bajo ese punto (la ruta lleva su cota, pero el bordillo manda)
func _suelo(p: Vector3) -> Vector3:
	var de := p + Vector3.UP * 3.0
	var r := ev.jugador.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 8.0, 1))
	return r.position if not r.is_empty() else p

func _empieza() -> bool:
	_ruta = ev.distrito.man.get("ruta", [])
	if _ruta.size() < 20:
		return false
	var j: Vector3 = ev.jugador.global_position
	# ocurre en la calle, a unos pasos: el punto de la ruta que queda entre 9 y 22 m
	var mejor := -1
	var dm := 1e9
	for i in _ruta.size():
		var d := Vector2(_punto(i).x - j.x, _punto(i).z - j.z).length()
		if d > 9.0 and d < 22.0 and absf(_punto(i).y - j.y) < 4.0 and absf(d - 14.0) < dm:
			dm = absf(d - 14.0)
			mejor = i
	if mejor < 0:
		return false
	# el ladrón huye por la ruta en el sentido que lo aleja de ti
	_sentido = 1 if _punto(mejor + 6).distance_to(j) > _punto(mejor - 6).distance_to(j) else -1
	var c: Dictionary = CASOS[caso]
	var aqui := _suelo(_punto(mejor))
	victima = Gente.crea(self, aqui, ev.azar)
	ladron = Gente.crea(self, _suelo(_punto(mejor + _sentido * 2)), ev.azar, String(c.lleva))
	if victima == null or ladron == null:
		return false
	_k = mejor + _sentido * 4
	victima.mira_a(ladron.global_position)
	victima.gesto("senala", 4.0)
	victima.dice(String(c.grito), 5.0)
	ladron.ve_a(_suelo(_punto(_k)), CORRE)
	_marca = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	_marca.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = DimObra.mota()
	m.albedo_color = Color(1.0, 0.3, 0.2, 0.95)
	m.no_depth_test = true
	m.disable_fog = true
	_marca.material_override = m
	_marca.visible = false
	add_child(_marca)
	estado = "pregunta"
	_decide = 9.0
	ev.pregunta("SECUNDARIA · ATRAPAR AL LADRÓN", String(c.titulo), func(si: bool) -> void: _responde(si))
	return true

func _responde(si: bool) -> void:
	if estado != "pregunta":
		return
	if si:
		estado = "persigue"
		_t = 0.0
		_marca.visible = true
		ev.avisa("ATRAPA AL LADRÓN", "Alcánzalo antes de que se pierda", Color(1.0, 0.5, 0.35))
	else:
		_acaba("denegada")

func distancia() -> float:
	return ladron.global_position.distance_to(ev.jugador.global_position) if is_instance_valid(ladron) else 0.0

func _process(dt: float) -> void:
	if estado == "" or estado == "fin":
		return
	if is_instance_valid(victima):
		victima.vive(dt)
	if estado == "pelea":
		return
	# el ladrón, por la ruta
	if is_instance_valid(ladron):
		if ladron.destino == null:
			_k += _sentido
			ladron.ve_a(_suelo(_punto(_k)), CORRE)
		ladron.vive(dt)
		_marca.global_position = ladron.global_position + Vector3.UP * 2.4
	var d := distancia()
	if estado == "pregunta":
		_decide -= dt
		if _decide <= 0.0 or d > SE_ESCAPA:
			ev.cierra_pregunta()
			_acaba("denegada")
		return
	_t += dt
	ev.sigue("LADRÓN · %d m" % int(d), clampf(1.0 - _t / PLAZO, 0.0, 1.0))
	if d < ALCANZA and absf(ladron.global_position.y - ev.jugador.global_position.y) < 1.6:
		_alcanzado()
	elif d > SE_ESCAPA or _t > PLAZO:
		_acaba("escapado")

## Lo has alcanzado: se revuelve, y empieza el combate
func _alcanzado() -> void:
	estado = "pelea"
	_marca.visible = false
	ev.sigue("", 0.0)
	var j: Vector3 = ev.jugador.global_position
	var aqui := ladron.global_position
	var a_ti := j - aqui
	a_ti.y = 0.0
	ladron.visible = false
	rival.nombre = "LADRÓN"
	rival.planta(Vector3(aqui.x, j.y, aqui.z), a_ti.normalized() if a_ti.length() > 0.05 else Vector3.BACK)
	ev.calla()
	# combate libre a espada, con la cámara y los mandos de siempre. Sin fusión: se descubre más adelante en la historia
	var c := CombateLibre.empieza(ev.run, [rival], {"vida": 130.0, "fusion": false, "huye": 32.0, "semilla": ev.azar.randi() % 1000})
	if c == null:
		_acaba("escapado")
		return
	c.fin.connect(func(gana: bool) -> void: _acaba("atrapado" if gana else "escapado"))

func _acaba(como: String) -> void:
	if estado == "fin":
		return
	estado = "fin"
	ev.sigue("", 0.0)
	if is_instance_valid(_marca):
		_marca.visible = false
	match como:
		"atrapado":
			var premio := int(CASOS[caso].premio)
			SaveData.add_coins(premio)
			Memoria.suma("ladron.atrapados")
			ev.avisa("LADRÓN ATRAPADO", "+%d MONEDAS" % premio, Color(1.0, 0.85, 0.3))
			if is_instance_valid(victima):
				victima.gesto("arriba", 3.0)
				victima.dice("¡Gracias!", 3.0)
		"escapado":
			Memoria.suma("ladron.escapados")
			ev.avisa("SE HA ESCAPADO", "Otra vez será", Color(0.8, 0.84, 0.91))
	acabada.emit(como)
	# se van de escena al rato (y el ladrón, si no se le persigue, sigue corriendo hasta perderse)
	var t := get_tree().create_timer(6.0 if como != "denegada" else 14.0)
	t.timeout.connect(func() -> void:
		if is_instance_valid(rival) and como == "atrapado":
			rival.visible = false
		queue_free())
	if como == "denegada":
		estado = "se_va"

## Denegada: el ladrón sigue corriendo hasta que se le pierde de vista
func _physics_process(dt: float) -> void:
	if estado != "se_va" or not is_instance_valid(ladron):
		return
	if ladron.destino == null:
		_k += _sentido
		ladron.ve_a(_suelo(_punto(_k)), CORRE)
	ladron.vive(dt)
	if is_instance_valid(victima):
		victima.vive(dt)
