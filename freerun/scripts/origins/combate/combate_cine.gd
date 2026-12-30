class_name CombateCine
extends Node
## EL COMBATE DE ORIGINS: UNA CINEMÁTICA INTERACTIVA. No hay turnos ni se maneja al personaje: la pelea corre como una
## escena de película y, en sus momentos, aparece un botón con lo que toca hacer y un tiempo para pulsarlo.
##   · el rival ataca → justo antes del impacto, ESQUIVAR. Si no se pulsa, el golpe entra y se pierde una vida.
##   · esquivado → antes de acabar la finta, CONTRAATACAR. Si se pulsa, el golpe es tuyo.
##   · tras tu golpe, a veces, OTRO GOLPE para encadenar; y a veces el rival ataca dos veces seguidas.
##   · sin vida, el rival se tambalea → REMATAR.
## Cada momento tiene su plano: por encima del hombro cuando viene el golpe, abierto y bajo en la finta, corte de lado
## en el impacto, la cámara girando alrededor en la giratoria y en el remate, y el plano del héroe al ganar.
## Solo se abre desde una misión de Origins (la misma puerta que Combate).
##   var c := CombateCine.empieza(run, rival)          # c.fin(gana)
signal fin(gana: bool)
signal momento(que: String)              # esquiva · golpe_recibido · contra · golpe_dado · remate · perdido

const AVISO := 0.32                      # s de la toma del rival, antes del impacto, en que aparece ESQUIVAR
const LENTO := 0.26                      # a cuánto va el tiempo mientras se decide (no se para: la escena sigue)
## Con qué ataca el rival y cómo se le esquiva (a un lado, hacia atrás o rodando por debajo)
const ATAQUES := [["jab", "lado"], ["directo", "lado"], ["jab_der", "lado"], ["frontal", "lado"], ["circular", "rueda"], ["lateral", "atras"],
	["empuje", "lado"], ["barrido", "atras"], ["giratoria", "rueda"], ["martillo", "atras"],
	["zarpazo", "atras"], ["mazazo", "lado"], ["embestida", "lado"], ["reves", "rueda"], ["carga", "lado"], ["lanza", "lado"]]
const CONTRAS := ["directo", "frontal", "circular", "lateral", "jab_izq", "jab", "barrido"]
const SEGUNDOS := ["empuje", "martillo", "giratoria", "directo", "circular"]
## Los planos de cada momento: se va cambiando, nunca el mismo dos veces seguidas
const PLANOS := {
	"amenaza": ["hombro", "hombro_rival", "bajo_jugador", "lateral"],
	"esquiva": ["esquiva", "cenital", "esquiva_frente"],
	"golpe": ["impacto", "detras_rival", "puno", "lateral"],
}

var run: OriginsRun
var game: Node
var rival: Luchador
var vida_rival := 100.0
var vida_rival_max := 100.0
var vidas := 3
var fase := ""
var mando: MandoCombate
var camara: CamaraCombate
var azar := RandomNumberGenerator.new()
var cuenta := {"esquivas": 0, "recibidos": 0, "contras": 0, "golpes": 0, "planos": {}}
var _yo: Actuacion
var _antes := {}
var _eje := Vector3.FORWARD              # del jugador al rival
var _reloj := 0.0                        # s reales en la fase
var _plazo := 0.0
var _ataque := {}                        # la ficha con la que ataca el rival
var _como := "lado"
var _mio := {}                           # la ficha de mi golpe
var _dado := false
var _paso := Vector3.ZERO
var _paso_dado := 1.0
var _rumbo_de := Vector3.FORWARD
var _rumbo_a := Vector3.FORWARD
var _seguidos := 0                       # golpes míos encadenados en este intercambio
var _dobla := false                      # el rival va a atacar otra vez nada más esquivar
var _lado := 1.0
var _ultimo_ataque := ""
var _ultima_contra := ""
var _parada_hasta := 0
var _lenta_hasta := 0
var _acusa_t := 9.0
var _acusa := Vector3.ZERO
var _acusa_f := 0.0
var _acusa_alto := true
var _pulsado := false
var _ultimo_plano := {}
var _mazo: Array = []                    # los ataques del rival que le quedan por hacer
var _racha_rival := 0                    # ataques del rival seguidos, sin que le hayas contestado
var _vuela: MeshInstance3D               # lo que tira el rival
var _v := {}

static func empieza(r: OriginsRun, contra: Luchador, op := {}) -> CombateCine:
	if r == null or not is_instance_valid(r.root) or r.game == null or r.game.in_menu:
		push_warning("CombateCine: solo se puede luchar dentro de una misión de Origins")
		return null
	if is_instance_valid(Combate.activo) or is_instance_valid(Combate.cine) or contra == null:
		return null
	var c := CombateCine.new()
	c.run = r
	c.game = r.game
	c.rival = contra
	c.vida_rival_max = float(op.get("vida", 100.0))
	c.vida_rival = c.vida_rival_max
	c.vidas = int(op.get("vidas", 3))
	if op.has("semilla"): c.azar.seed = int(op.semilla)
	else: c.azar.randomize()
	c.process_priority = 125
	r.game.add_child(c)
	Combate.cine = c
	c._entra()
	return c

func _entra() -> void:
	var p: PlayerController = game.player
	var h = game.rig.human
	if h.acto == null:
		h.acto = Actuacion.new()
	_yo = h.acto
	_antes = {"mando": game.router.scripted, "hud": true}
	game.router.scripted = _quieto
	p.velocity = Vector3.ZERO
	game.ui.show_hud(false)
	if run.hud != null and is_instance_valid(run.hud._layer):
		_antes.hud = run.hud._layer.visible
		run.hud._layer.visible = false
	game.camera.set_process(false)
	var d := rival.sitio() - p.global_position
	d.y = 0.0
	_eje = d.normalized() if d.length() > 0.05 else p.facing
	camara = CamaraCombate.new()
	camara.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camara.cull_mask = game.camera.cam.cull_mask | Luchador.CAPA
	add_child(camara)
	camara.coloca(p.global_position, rival.sitio())
	camara.make_current()
	mando = MandoCombate.new()
	mando.cine = true
	mando.vidas = vidas
	mando.vidas_max = vidas
	mando.nombre_rival = rival.nombre if rival.nombre != "" else "RIVAL"
	add_child(mando)
	mando.boton.connect(func(_n: String) -> void: _pulsado = true)
	var s = run.get("sebas")
	if s != null and is_instance_valid(s) and is_instance_valid(s.cuerpo):
		if is_instance_valid(s.rotulo):
			_antes["rotulo"] = s.rotulo.visible
			s.rotulo.visible = false
		var r := rival.sitio()
		var sitio := Vector3(r.x, s.cuerpo.global_position.y, r.z) + camara.lado_libre() * 3.6
		s.actua("fighting_idle", sitio, r - sitio, 0.35, true)
	_yo.pon("fighting_idle", p.global_position, _eje, 0.3, true)
	rival.actua("fighting_idle", p.global_position + _eje * 1.55, -_eje, 0.35, true)
	_plano("presenta", 1.2)
	mando.avisa(mando.nombre_rival)
	_a("presenta", 1.2)

func _quieto(i: InputIntent, _f: int) -> void:
	i.move = Vector2.ZERO
	i.jump_pressed = false
	i.jump_held = false
	i.flick = Vector2.ZERO
	i.sprint = false
	i.action_pressed = false

func _a(f: String, plazo := 0.0) -> void:
	fase = f
	_reloj = 0.0
	_plazo = plazo
	_pulsado = false

func _plano(cual: String, dura: float) -> void:
	camara.toma(cual, dura, _eje)
	cuenta.planos[cual] = int(cuenta.planos.get(cual, 0)) + 1

## Un plano de ese momento, distinto del último que se usó para él
func _plano_de(momento_: String, dura: float) -> void:
	var l: Array = PLANOS[momento_]
	var cual: String = l[azar.randi() % l.size()]
	if cual == String(_ultimo_plano.get(momento_, "")):
		cual = l[(l.find(cual) + 1 + azar.randi() % (l.size() - 1)) % l.size()]
	_ultimo_plano[momento_] = cual
	_plano(cual, dura)

func _pie() -> Vector3:
	return _yo.sitio_ahora()

func _pide(que: String, resto: float, tono := Color(1.0, 0.82, 0.3)) -> void:
	mando.pide = que
	mando.pide_resto = resto
	mando.pide_tono = tono

func _suena(n: String, vol: float, tono: float) -> void:
	var fb := game.get_node_or_null("Feedback")
	if fb != null:
		fb.play(n, vol, tono)

## Lo que se está pidiendo ahora ("" si nada): las pruebas lo leen
func pide() -> String:
	return mando.pide if mando != null else ""

func termina(gana: bool) -> void:
	if fase == "fin":
		return
	fase = "fin"
	Engine.time_scale = 1.0
	var p: PlayerController = game.player
	var s := _yo.sitio_ahora()
	var de := p.global_position + Vector3.UP * 0.9
	if p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, Vector3(s.x, de.y, s.z), 1)).is_empty():
		p.global_position = Vector3(s.x, p.global_position.y, s.z)
	p.velocity = Vector3.ZERO
	_yo.para(0.3)
	if game.router.scripted == Callable(self, "_quieto"):
		game.router.scripted = _antes.get("mando", Callable())
	game.ui.show_hud(true)
	if run != null and run.hud != null and is_instance_valid(run.hud._layer):
		run.hud._layer.visible = bool(_antes.get("hud", true))
	var sb = run.get("sebas") if run != null else null
	if sb != null and is_instance_valid(sb):
		if is_instance_valid(sb.rotulo):
			sb.rotulo.visible = bool(_antes.get("rotulo", true))
		sb.acto.para(0.3)
	var d := rival.sitio() - p.global_position
	d.y = 0.0
	if d.length() > 0.05:
		p.facing = d.normalized()
		p.camera_yaw = atan2(-p.facing.x, -p.facing.z)
	game.camera.set_process(true)
	game.camera.cam.make_current()
	game.camera.snap()
	if Combate.cine == self:
		Combate.cine = null
	fin.emit(gana)
	queue_free()

func _exit_tree() -> void:
	if Combate.cine == self:
		Combate.cine = null
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ la escena

## El rival se lanza. Entra con un corte de cámara, y con el corte se coloca donde su puño o su pie acabará justo en el
## jugador (de cerca, o desde lejos si carga o tira algo). No hay espera: la toma ya trae su propia preparación.
func _ataca_el_rival() -> void:
	Engine.time_scale = 1.0
	_pide("", 0.0)
	# de una baraja: no repite ningún ataque hasta haberlos hecho todos
	if _mazo.is_empty():
		_mazo = ATAQUES.duplicate()
		for k in range(_mazo.size() - 1, 0, -1):
			var r := azar.randi() % (k + 1)
			var tmp: Array = _mazo[k]
			_mazo[k] = _mazo[r]
			_mazo[r] = tmp
		if String((_mazo.back() as Array)[0]) == _ultimo_ataque:
			_mazo.push_front(_mazo.pop_back())
	var q: Array = _mazo.pop_back()
	_ultimo_ataque = String(q[0])
	_ataque = GolpesCombate.DEL_RIVAL[q[0]] if GolpesCombate.DEL_RIVAL.has(q[0]) else GolpesCombate.FICHAS[q[0]]
	_como = String(q[1])
	_racha_rival += 1
	var a := _pie()
	var d := rival.sitio() - a
	d.y = 0.0
	if d.length() > 0.05:
		_eje = d.normalized()
	# si detrás del rival no hay sitio para arrancar desde lejos, se queda con un golpe de cerca
	if _ataque.has("lejos"):
		var hasta := a + _eje * (float(_ataque.alcance) + 0.5) + Vector3.UP * 0.9
		if not game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.9, hasta, 1)).is_empty():
			_ataque = GolpesCombate.FICHAS["directo"]
			_como = "lado"
	if not _yo.id.begins_with("fighting_idle") or _yo.acabada():
		_yo.pon("fighting_idle", a, _eje, 0.22, true)
	rival.actua(String(_ataque.clip), a + _eje * float(_ataque.alcance), (-_eje).rotated(Vector3.UP, deg_to_rad(float(_ataque.get("giro", 0.0)))), 0.1, false)
	if _ataque.has("lejos"):
		_plano("lejos", float(_ataque.en) + 0.2)
	else:
		_plano_de("amenaza", float(_ataque.en) + 0.25)
	if _ataque.has("suelta"):
		_coge()
	_a("amenaza")

func _esquiva() -> void:
	Engine.time_scale = 1.0
	cuenta.esquivas += 1
	_pide("", 0.0)
	_lado = -_lado
	var toma := "dodge_back_rm"
	var hacia := _eje
	match _como:
		"lado":
			toma = "dodge_left_rm" if _lado < 0.0 else "dodge_right_rm"
		"rueda":          # rueda por su lado, hacia delante: sale a su espalda
			toma = "roll_rm"
			hacia = (_eje + _eje.cross(Vector3.UP) * 0.55 * _lado).normalized()
	_yo.pon(toma, null, hacia, 0.08, false)
	_plano_de("esquiva", 0.9)
	_suena("jump", 0.7, 1.25)
	mando.avisa("ESQUIVADO")
	momento.emit("esquiva")
	# muchas veces no se da por vencido y vuelve a atacar nada más fallar (hasta tres seguidos)
	_dobla = _racha_rival < 3 and azar.randf() < 0.45
	_a("finta")

func _me_dan() -> void:
	Engine.time_scale = 1.0
	_pide("", 0.0)
	vidas -= 1
	mando.vidas = vidas
	cuenta.recibidos += 1
	_yo.pon("hit_head" if float(_ataque.fuerza) < 0.6 else "hit_chest", null, _eje, 0.05, false)
	_plano("impacto", 0.8)
	camara.sacude(1.0)
	mando.duele()
	mando.avisa("GOLPE RECIBIDO")
	_suena("land", 1.0, 0.8)
	_suena("slap", 1.0, 0.7)
	momento.emit("golpe_recibido")
	if is_instance_valid(_vuela):
		_vuela.queue_free()
	_a("dolor", 0.55)

## Mi golpe: se encara, da el paso que falte mientras lo prepara y pega
func _golpeo(id: String, toma_de_camara := "") -> void:
	Engine.time_scale = 1.0
	_pide("", 0.0)
	_mio = GolpesCombate.FICHAS[id]
	var a := _pie()
	var d := rival.sitio() - a
	d.y = 0.0
	var dist := d.length()
	if dist > 0.05:
		_eje = d / dist
	_paso = (rival.sitio() - _eje * float(_mio.alcance)) - a
	_paso.y = 0.0
	# si ha quedado lejos (rodó, o el rival cargó), entra con el corte de cámara a un paso largo del golpe
	if _paso.length() > 1.3:
		a += _paso - _paso.normalized() * 1.3
		_paso = _paso.normalized() * 1.3
	_rumbo_a = _eje.rotated(Vector3.UP, deg_to_rad(float(_mio.get("giro", 0.0))))
	_rumbo_de = _eje if dist > 2.2 else _yo.rumbo_ahora()
	_yo.pon(String(_mio.clip), a, _rumbo_de, 0.14, false)
	_paso_dado = 0.0
	_dado = false
	_racha_rival = 0
	rival.actua("fighting_idle", null, -_eje, 0.2, true)
	if id == "giratoria":
		_plano("gira", float(_mio.en) + 0.5)
	elif toma_de_camara != "":
		_plano(toma_de_camara, float(_mio.en) + 0.25)
	else:
		_plano_de("golpe", float(_mio.en) + 0.45)
	_a("golpea")

func _impacto() -> void:
	var f := float(_mio.fuerza)
	var punto := rival.hueso("Head") if String(_mio.encaja) == "hit_head" else rival.hueso("spine_03")
	vida_rival = maxf(vida_rival - float(_mio.dano) * 0.8, 0.0)
	cuenta.golpes += 1
	var s := rival.sitio()
	var hasta := s + _eje * float(_mio.empuje)
	if not game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3.UP * 0.9, hasta + _eje * 0.4 + Vector3.UP * 0.9, 1)).is_empty():
		hasta = s
	rival.actua(String(_mio.encaja), hasta, -_eje, 0.09, false)
	_acusa_t = 0.0
	_acusa = _eje
	_acusa_f = f
	_acusa_alto = String(_mio.encaja) == "hit_head"
	Engine.time_scale = 0.06
	_parada_hasta = Time.get_ticks_msec() + int(55.0 + 80.0 * f)
	_lenta_hasta = Time.get_ticks_msec() + int(260.0 + 340.0 * f)
	camara.sacude(f)
	mando.avisa(String(_mio.nombre))
	mando.impacto(camara.unproject_position(punto), f)
	_suena("slap", 0.7 + 0.3 * f, 0.9 - 0.25 * f)
	if f > 0.5:
		_suena("land", f, 1.1)
	momento.emit("golpe_dado")

func _process(dt: float) -> void:
	if fase == "" or fase == "fin":
		return
	var ahora := Time.get_ticks_msec()
	if _parada_hasta > 0 and ahora >= _parada_hasta:
		_parada_hasta = 0
		Engine.time_scale = 0.28 if ahora < _lenta_hasta else 1.0
	if _parada_hasta == 0 and _lenta_hasta > 0 and ahora >= _lenta_hasta:
		_lenta_hasta = 0
		if fase != "amenaza" and fase != "pide_contra" and fase != "pide_otro" and fase != "pide_remate":
			Engine.time_scale = 1.0
	var real := dt / maxf(Engine.time_scale, 0.05)
	_reloj += real
	var pulsa := _pulsado
	_pulsado = false
	match fase:
		"presenta":
			if _reloj >= _plazo:
				_ataca_el_rival()
		"amenaza":           # viene el golpe: justo antes de que llegue, ESQUIVAR
			var t := rival.acto.t
			var en := float(_ataque.en)
			if t >= en - AVISO:
				Engine.time_scale = LENTO
				_pide("ESQUIVAR", clampf((en - t) / AVISO, 0.0, 1.0))
				if pulsa:
					_esquiva()
					return
			if t >= en:
				_me_dan()
		"finta":             # antes de acabar la finta: CONTRAATACAR (o el rival repite, sin dejar respirar)
			if _yo.t >= (0.36 if _como != "rueda" else 0.95):
				if _dobla:
					_ataca_el_rival()
				else:
					Engine.time_scale = 0.45
					_a("pide_contra", 0.8)
		"pide_contra":
			_pide("CONTRAATACAR", 1.0 - _reloj / _plazo, Color(0.55, 0.9, 1.0))
			if pulsa:
				cuenta.contras += 1
				_seguidos = 0
				var id: String = CONTRAS[azar.randi() % CONTRAS.size()]
				if id == _ultima_contra:
					id = CONTRAS[(CONTRAS.find(id) + 1) % CONTRAS.size()]
				_ultima_contra = id
				momento.emit("contra")
				_golpeo(id)
			elif _reloj >= _plazo:               # se le pasa: el rival aprovecha y vuelve a atacar
				_ataca_el_rival()
		"golpea":
			var t := _yo.t
			if _paso_dado < 1.0 and "_suelo" in _yo and "_rumbo" in _yo:
				var hasta := clampf(t / maxf(float(_mio.en) * 0.8, 0.12), 0.0, 1.0)
				hasta = hasta * hasta * (3.0 - 2.0 * hasta)
				_yo._suelo += _paso * (hasta - _paso_dado)
				_paso_dado = hasta
				var g := clampf(t / maxf(float(_mio.en) * 0.55, 0.1), 0.0, 1.0)
				_yo._rumbo = _rumbo_de.slerp(_rumbo_a, g * g * (3.0 - 2.0 * g)).normalized() if _rumbo_de.dot(_rumbo_a) > -0.98 else _rumbo_a
			if not _dado and t >= float(_mio.en):
				_dado = true
				_impacto()
			if _dado and (t >= float(_mio.en) + 0.2 or _yo.acabada()):       # nada de esperar a que recoja el golpe
				if vida_rival <= 0.0:
					rival.actua("dizzy", null, -_eje, 0.25, true)
					_plano("bajo", 1.8)
					Engine.time_scale = 0.4
					_a("pide_remate", 1.7)
				elif _seguidos < 2 and azar.randf() < 0.6:
					Engine.time_scale = 0.45
					_a("pide_otro", 0.65)
				else:
					_ataca_el_rival()
		"pide_otro":         # encadenar otro golpe, más fuerte
			_pide("OTRO GOLPE", 1.0 - _reloj / _plazo, Color(0.55, 0.9, 1.0))
			if pulsa:
				_seguidos += 1
				_golpeo(SEGUNDOS[azar.randi() % SEGUNDOS.size()])
			elif _reloj >= _plazo:
				_ataca_el_rival()
		"pide_remate":
			_pide("REMATAR", 1.0 - _reloj / _plazo, Color(1.0, 0.4, 0.3))
			if pulsa:
				_pide("", 0.0)
				Engine.time_scale = 1.0
				_golpeo("giratoria")
				fase = "remata"
			elif _reloj >= _plazo:           # se le escapa: el rival se rehace un poco
				Engine.time_scale = 1.0
				_pide("", 0.0)
				vida_rival = vida_rival_max * 0.25
				_ataca_el_rival()
		"remata":
			var t := _yo.t
			if _paso_dado < 1.0 and "_suelo" in _yo and "_rumbo" in _yo:
				var hasta := clampf(t / (float(_mio.en) * 0.8), 0.0, 1.0)
				_yo._suelo += _paso * (hasta - _paso_dado)
				_paso_dado = hasta
				_yo._rumbo = _rumbo_de.slerp(_rumbo_a, clampf(t / (float(_mio.en) * 0.55), 0.0, 1.0)).normalized() if _rumbo_de.dot(_rumbo_a) > -0.98 else _rumbo_a
			if not _dado and t >= float(_mio.en):
				_dado = true
				rival.actua("hit_knockback_rm", null, -_eje, 0.05, false)
				Engine.time_scale = 0.06
				_parada_hasta = Time.get_ticks_msec() + 150
				_lenta_hasta = Time.get_ticks_msec() + 1500
				camara.sacude(1.0)
				_plano("gira", 2.0)
				mando.avisa("¡DERRIBADO!")
				mando.impacto(camara.unproject_position(rival.hueso("Head")), 1.0)
				_suena("slap", 1.0, 0.6)
				_suena("land", 1.0, 0.9)
				momento.emit("remate")
			if _dado and _reloj > float(_mio.en) + 2.3:
				_yo.pon("victory", null, null, 0.3, false)
				_plano("heroe", 1.8)
				mando.avisa("VICTORIA")
				_a("gana", 1.8)
		"gana":
			if _reloj >= _plazo:
				termina(true)
		"dolor":
			if _reloj >= _plazo:
				if vidas <= 0:
					_yo.pon("tired_kneeling", null, null, 0.3, true)
					mando.avisa("DERROTADO")
					momento.emit("perdido")
					_a("pierde", 1.6)
				else:
					_ataca_el_rival()
		"pierde":
			if _reloj >= _plazo:
				termina(false)
	if fase == "fin":
		return
	_acusa_golpe(dt)
	_mueve_lo_que_vuela()
	camara.sigue(_pie(), rival.sitio(), real)
	mando.vida_rival = vida_rival / vida_rival_max

# ------------------------------------------------------------------ lo que tira el rival

## Aparece en su mano: una esquirla de luz violeta
func _coge() -> void:
	if is_instance_valid(_vuela):
		_vuela.queue_free()
	_vuela = MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.26, 0.11, 0.13)
	_vuela.mesh = caja
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.12, 0.32)
	mat.emission_enabled = true
	mat.emission = Color(0.62, 0.36, 1.0)
	mat.emission_energy_multiplier = 2.6
	_vuela.material_override = mat
	_vuela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	halo.mesh = q
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.albedo_texture = DimObra.mota()
	hm.albedo_color = Color(0.62, 0.36, 1.0, 0.75)
	hm.disable_fog = true
	halo.material_override = hm
	_vuela.add_child(halo)
	add_child(_vuela)
	_vuela.global_position = rival.hueso("hand_r")
	_v = {"suelta": float(_ataque.suelta), "en": float(_ataque.en), "suelto": false, "p0": Vector3.ZERO, "meta": Vector3.ZERO}

func _mueve_lo_que_vuela() -> void:
	if not is_instance_valid(_vuela):
		return
	var t := rival.acto.t
	if not _v.suelto:
		_vuela.global_position = rival.hueso("hand_r")
		if t < float(_v.suelta) or rival.acto.id != "throw_ball":
			return
		_v.suelto = true
		_v.p0 = _vuela.global_position
		_v.meta = _pie() + Vector3.UP * 1.25
	if rival.acto.id != "throw_ball":
		_v.en = -1.0                                 # el rival ya está en otra cosa: sigue de largo y se pierde
	var u := (t - float(_v.suelta)) / maxf(float(_v.en) - float(_v.suelta), 0.05) if float(_v.en) > 0.0 else 9.0
	var p0: Vector3 = _v.p0
	var meta: Vector3 = _v.meta
	_vuela.global_position = p0 + (meta - p0) * minf(u, 2.6) + Vector3.UP * sin(PI * clampf(u, 0.0, 1.0)) * 0.14
	_vuela.rotation += Vector3(0.31, 0.47, 0.19)
	if u > 2.6:
		_vuela.queue_free()

func _acusa_golpe(dt: float) -> void:
	_acusa_t += dt
	if _acusa_t > 0.42:
		return
	var sk := rival.rig.human.skeleton as Skeleton3D
	if sk == null:
		return
	var u := _acusa_t / 0.42
	var cuanto := sin(minf(u * 3.2, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.3, 1.0, u)) * (0.25 + 0.45 * _acusa_f)
	var eje := (sk.global_transform.basis.inverse() * Vector3.UP.cross(_acusa).normalized()).normalized()
	for q: Array in ([["Head", 1.0], ["spine_03", 0.45]] if _acusa_alto else [["spine_03", 0.9], ["Head", 0.35]]):
		var b := sk.find_bone(String(q[0]))
		if b < 0:
			continue
		var gp := sk.get_bone_global_pose(b)
		gp.basis = Basis(eje, cuanto * float(q[1])) * gp.basis
		sk.set_bone_global_pose(b, gp)
