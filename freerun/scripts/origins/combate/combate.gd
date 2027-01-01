class_name Combate
extends Node
## EL COMBATE DEL MODO HISTORIA. Solo existe dentro de una misión de ORIGINS: `empieza` es la única puerta, y se niega
## si quien llama no es una misión de Origins en marcha. Al empezar toma el mando, la cámara y la pantalla; al acabar
## lo devuelve todo como estaba, para seguir corriendo.
##   var c := Combate.empieza(run, rival)                # run: la misión (OriginsRun); rival: un Luchador ya plantado
##   c.fin.connect(func(gana): ...)
## FASE 2: los golpes cuerpo a cuerpo del jugador (GolpesCombate), con su preparación, su impacto y su recuperación,
## contra un rival que aguanta, encaja y cae. El rival todavía no ataca ni se defiende (fases 6 y 9), y aún no hay
## combos (fase 3): no se usa en ninguna misión hasta entonces.
signal fin(gana: bool)
signal golpe_dado(id: String, toca: bool)

static var activo: Combate = null
static var cine: CombateCine = null       # el combate en forma de cinemática interactiva, si hay uno en marcha

var run: OriginsRun
var game: Node
var rival: Luchador
var vida_rival := 100.0
var vida_rival_max := 100.0
var estado := "libre"                    # libre · guardia · ataca · fin
var mando: MandoCombate
var camara: CamaraCombate
var ultimo := {}                         # el último golpe: {id, toca, t, a (m del rival al dar), zona}
var _yo: Actuacion
var _antes := {}                         # lo que había antes de empezar, para devolverlo
var _ficha := {}
var _id := ""
var _dado := false
var _seguido := false                    # ya está en la toma con la que se incorpora
var _dir := Vector3.FORWARD
var _quiere := ""                        # un botón pulsado justo antes de quedar libre: sale en cuanto se pueda
var _quiere_t := 0.0
var _racha := {"puno": 0, "patada": 0}
var _racha_t := 0.0
var _parada_hasta := 0                   # ms: la micro-pausa del impacto
var _rival_encaja := 0.0
var _cae_t := -1.0
var _quieto_t := 0.0
var _mota: MeshInstance3D
var _paso := Vector3.ZERO                # lo que le falta por acercarse (o apartarse) para que el golpe llegue justo
var _paso_dado := 0.0                    # cuánto de ese paso lleva dado (0..1)
var _rumbo_de := Vector3.FORWARD         # hacia dónde miraba al empezar el golpe: gira hasta su rumbo mientras se prepara
var _rumbo_a := Vector3.FORWARD
var _lenta_hasta := 0                    # ms: la cámara lenta de los golpes grandes
var _acusa_t := 9.0                      # s desde que el rival recibió el último golpe: el cuerpo lo acusa
var _acusa := Vector3.ZERO               # hacia dónde lo empuja el golpe
var _acusa_f := 0.0
var _acusa_alto := true
var _gana_t := -1.0
var _mota_t := 9.0

## LA PUERTA. Devuelve null (y no hace nada) si no la abre una misión de Origins en marcha.
static func empieza(r: OriginsRun, contra: Luchador, op := {}) -> Combate:
	if r == null or not is_instance_valid(r.root) or r.game == null or r.game.in_menu:
		push_warning("Combate: solo se puede luchar dentro de una misión de Origins")
		return null
	if is_instance_valid(activo) or is_instance_valid(cine) or contra == null:
		return null
	var c := Combate.new()
	c.run = r
	c.game = r.game
	c.rival = contra
	c.vida_rival_max = float(op.get("vida", 100.0))
	c.vida_rival = c.vida_rival_max
	c.process_priority = 125                 # después de los cuerpos
	r.game.add_child(c)
	activo = c
	c._entra()
	return c

func _entra() -> void:
	var p: PlayerController = game.player
	var h = game.rig.human
	if h.acto == null:
		h.acto = Actuacion.new()
	_yo = h.acto
	_antes = {"mando": game.router.scripted, "hud": true}
	game.router.scripted = _maneja
	game.ui.show_hud(false)
	if run.hud != null and is_instance_valid(run.hud._layer):
		_antes.hud = run.hud._layer.visible
		run.hud._layer.visible = false
	game.camera.set_process(false)           # mientras dura, manda la cámara del combate
	camara = CamaraCombate.new()
	camara.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camara.cull_mask = game.camera.cam.cull_mask | Luchador.CAPA
	add_child(camara)
	camara.coloca(p.global_position, rival.sitio())
	camara.make_current()
	mando = MandoCombate.new()
	mando.nombre_rival = rival.nombre if rival.nombre != "" else "RIVAL"
	add_child(mando)
	mando.boton.connect(_boton)
	_mota = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	_mota.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = DimObra.mota()
	m.albedo_color = Color(1.0, 0.9, 0.7, 0.0)
	m.disable_fog = true
	m.no_depth_test = true
	_mota.material_override = m
	_mota.visible = false
	add_child(_mota)
	rival.actua("fighting_idle", null, _al_jugador(), 0.3, true)
	_aparta_a_sebas()
	camara.toma("presenta", 1.5)
	mando.avisa(mando.nombre_rival)
	_guardia()

## Sebas, si viene, se queda a un lado (el que no tapa la cámara), en guardia y sin estorbar. Su turno llega en otra fase.
func _aparta_a_sebas() -> void:
	var s = run.get("sebas")
	if s == null or not is_instance_valid(s) or not is_instance_valid(s.cuerpo):
		return
	if is_instance_valid(s.rotulo):
		_antes["rotulo"] = s.rotulo.visible
		s.rotulo.visible = false
	var r := rival.sitio()
	var sitio := Vector3(r.x, s.cuerpo.global_position.y, r.z) + camara.lado_libre() * 3.4 - _al_jugador() * 0.6
	s.actua("fighting_idle", sitio, r - sitio, 0.35, true)

func _suelta_a_sebas() -> void:
	var s = run.get("sebas") if run != null else null
	if s == null or not is_instance_valid(s):
		return
	if is_instance_valid(s.rotulo):
		s.rotulo.visible = bool(_antes.get("rotulo", true))
	s.acto.para(0.3)

## Acaba el combate y lo devuelve todo: el mando de correr, la cámara de siempre y la pantalla de la misión.
func termina(gana: bool) -> void:
	if estado == "fin" and not is_inside_tree():
		return
	estado = "fin"
	Engine.time_scale = 1.0
	var p: PlayerController = game.player
	_deja_donde_esta()
	_yo.para(0.3)
	if game.router.scripted == Callable(self, "_maneja"):
		game.router.scripted = _antes.get("mando", Callable())
	game.ui.show_hud(true)
	if run != null and run.hud != null and is_instance_valid(run.hud._layer):
		run.hud._layer.visible = bool(_antes.get("hud", true))
	var d := rival.sitio() - p.global_position
	d.y = 0.0
	if d.length() > 0.05:
		p.facing = d.normalized()
		p.camera_yaw = atan2(-p.facing.x, -p.facing.z)
	_suelta_a_sebas()
	game.camera.set_process(true)
	game.camera.cam.make_current()
	game.camera.snap()
	if activo == self:
		activo = null
	fin.emit(gana)
	queue_free()

func _exit_tree() -> void:
	if activo == self:
		activo = null
	Engine.time_scale = 1.0

# ------------------------------------------------------------------ dónde están

func _pie() -> Vector3:
	return _yo.sitio_ahora() if (estado == "ataca" or estado == "guardia" or estado == "gana") and _yo.activa() else game.player.global_position

func _al_rival() -> Vector3:
	var d := rival.sitio() - _pie()
	d.y = 0.0
	return d

func _al_jugador() -> Vector3:
	var d := -_al_rival()
	return d.normalized() if d.length() > 0.05 else Vector3.BACK

func _miembro(n: String) -> Vector3:
	var sk := game.rig.human.skeleton as Skeleton3D
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

# ------------------------------------------------------------------ el mando

## Cada fotograma de física: qué le llega al cuerpo. Suelto, corre con la palanca (respecto a la cámara del combate);
## en guardia o golpeando, no se mueve: el golpe compromete.
func _maneja(i: InputIntent, _f: int) -> void:
	i.jump_pressed = false
	i.jump_held = false
	i.flick = Vector2.ZERO
	i.sprint = false
	i.action_pressed = false
	i.move = Vector2.ZERO
	if estado != "libre" or mando == null:
		return
	var p: PlayerController = game.player
	p.camera_yaw = camara.rumbo()
	var v := mando.lee()
	# no se atraviesa al rival: pegado a él, lo que empuja hacia él no cuenta
	var d := _al_rival()
	if d.length() < 0.62 and v.length() > 0.05:
		var fwd := Vector3(-sin(p.camera_yaw), 0.0, -cos(p.camera_yaw))
		var der := Vector3(cos(p.camera_yaw), 0.0, -sin(p.camera_yaw))
		var w := fwd * v.y + der * v.x
		var hacia := d.normalized()
		var empuja := w.dot(hacia)
		if empuja > 0.0:
			w -= hacia * empuja
			v = Vector2(w.dot(der), w.dot(fwd))
	i.move = v

func _mueve_mundo() -> Vector3:
	var v := mando.lee()
	var y := camara.rumbo()
	return Vector3(-sin(y), 0.0, -cos(y)) * v.y + Vector3(cos(y), 0.0, -sin(y)) * v.x

func _boton(n: String) -> void:
	if estado == "fin" or estado == "gana":
		return
	if estado == "ataca":
		# aún no puede: si falta poco, se guarda y sale al quedar libre
		if _yo.t >= float(_ficha.libre) - 0.3:
			_quiere = n
			_quiere_t = 0.35
		return
	var id := GolpesCombate.elige(n, GolpesCombate.hacia_donde(_mueve_mundo(), _al_rival()), int(_racha[n]))
	if id != "":
		_racha[n] = int(_racha[n]) + 1
		_racha_t = 1.2
		pide(id)

## Lanza ese golpe (por aquí pasan los botones y las pruebas)
func pide(id: String) -> bool:
	if estado == "fin" or estado == "gana" or estado == "ataca" or not GolpesCombate.FICHAS.has(id):
		return false
	_deja_donde_esta()
	var f: Dictionary = GolpesCombate.FICHAS[id]
	var p: PlayerController = game.player
	var a := p.global_position
	var d := _al_rival()
	var dist := d.length()
	_dir = p.facing
	_paso = Vector3.ZERO
	# a tiro: se encara al rival y, mientras prepara el golpe, da el paso que falte (o sobre) para llegar justo
	if dist < float(f.alcance) + 1.1 and dist > 0.05:
		_dir = d / dist
		_paso = (rival.sitio() - _dir * float(f.alcance)) - a
		_paso.y = 0.0
		if _paso.length() > 1.1:
			_paso = _paso.normalized() * 1.1
	p.velocity = Vector3.ZERO
	_rumbo_a = _dir.rotated(Vector3.UP, deg_to_rad(float(f.get("giro", 0.0))))
	_rumbo_de = _yo.rumbo_ahora() if _yo.activa() else p.facing
	var blando: bool = "_suelo" in _yo and "_rumbo" in _yo
	_yo.pon(String(f.clip), a if blando else a + _paso, _rumbo_de if blando else _rumbo_a, 0.2, false)
	_paso_dado = 0.0 if blando else 1.0
	if id == "giratoria":
		camara.toma("gira", float(f.en) + 0.45)          # la cámara gira con la patada
	_ficha = f
	_id = id
	_dado = false
	_seguido = false
	estado = "ataca"
	return true

## El cuerpo de verdad (el que choca y corre) va adonde ha quedado la figura tras el golpe, si el camino está libre
func _deja_donde_esta() -> void:
	if not _yo.activa() or (estado != "ataca" and estado != "guardia" and estado != "gana"):
		return
	var p: PlayerController = game.player
	var s := _yo.sitio_ahora()
	var de := p.global_position + Vector3.UP * 0.9
	var a := Vector3(s.x, de.y, s.z)
	if de.distance_to(a) > 0.02:
		var r: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, a, 1))
		if r.is_empty():
			p.global_position = Vector3(s.x, p.global_position.y, s.z)
	p.velocity = Vector3.ZERO
	var d := _al_rival()
	if d.length() > 0.05 and d.length() < 4.0:
		p.facing = d.normalized()

func _guardia() -> void:
	var p: PlayerController = game.player
	var d := _al_rival()
	_yo.pon("fighting_idle", p.global_position, d.normalized() if d.length() > 0.05 else p.facing, 0.32, true)
	estado = "guardia"

# ------------------------------------------------------------------ cada fotograma

func _process(dt: float) -> void:
	if estado == "fin":
		return
	# la micro-pausa del impacto dura un tiempo real, no de juego
	var ahora := Time.get_ticks_msec()
	if _parada_hasta > 0 and ahora >= _parada_hasta:
		_parada_hasta = 0
		Engine.time_scale = 0.28 if ahora < _lenta_hasta else 1.0
	if _parada_hasta == 0 and _lenta_hasta > 0 and ahora >= _lenta_hasta:
		_lenta_hasta = 0
		Engine.time_scale = 1.0
	var real := dt / maxf(Engine.time_scale, 0.05)
	_racha_t -= dt
	if _racha_t <= 0.0:
		_racha = {"puno": 0, "patada": 0}
	_quiere_t -= dt
	match estado:
		"ataca":
			var t := _yo.t
			if _paso_dado < 1.0:
				var hasta := clampf(t / maxf(float(_ficha.en) * 0.8, 0.12), 0.0, 1.0)
				hasta = hasta * hasta * (3.0 - 2.0 * hasta)
				_yo._suelo += _paso * (hasta - _paso_dado)
				_paso_dado = hasta
				var g := clampf(t / maxf(float(_ficha.en) * 0.55, 0.1), 0.0, 1.0)
				_yo._rumbo = _rumbo_de.slerp(_rumbo_a, g * g * (3.0 - 2.0 * g)).normalized() if _rumbo_de.dot(_rumbo_a) > -0.98 else _rumbo_a
			if not _dado and t >= float(_ficha.en):
				_dado = true
				_comprueba(t)
			if _ficha.has("sigue") and not _seguido and _yo.acabada():
				_seguido = true
				_yo.pon(String(_ficha.sigue), null, null, 0.08, false)
			var libre := float(_ficha.libre)
			var ya := (t >= libre or _yo.acabada()) if not _ficha.has("sigue") else (_seguido and (_yo.acabada() or float(ClipDura.de(_ficha)) + _yo.t >= libre))
			if ya:
				_deja_donde_esta()
				estado = "libre"
				if _quiere != "" and _quiere_t > 0.0:
					var n := _quiere
					_quiere = ""
					_boton(n)
				if estado == "libre":
					_guardia() if mando.lee().length() < 0.2 else _yo.para(0.16)
		"guardia":
			if mando.lee().length() > 0.2:
				_deja_donde_esta()
				_yo.para(0.16)
				estado = "libre"
		"libre":
			_quieto_t = _quieto_t + dt if mando.lee().length() < 0.2 and game.player.velocity.length() < 0.6 else 0.0
			if _quieto_t > 0.22:
				_quieto_t = 0.0
				_guardia()
	_vive_rival(dt)
	camara.sigue(_pie(), rival.sitio(), real)
	mando.vida_rival = vida_rival / vida_rival_max
	_mota_t += real
	if _mota.visible:
		var a := 1.0 - _mota_t / 0.14
		_mota.visible = a > 0.0
		(_mota.material_override as StandardMaterial3D).albedo_color.a = maxf(a, 0.0)
		_mota.scale = Vector3.ONE * (0.6 + 1.6 * (1.0 - a))

## ¿Toca? En el instante del golpe, el puño o el pie tiene que estar encima del cuerpo del rival
func _comprueba(t: float) -> void:
	var m := _miembro(String(_ficha.miembro))
	var r := rival.sitio()
	var a := Vector2(m.x - r.x, m.z - r.z).length()
	var alto := m.y - r.y
	var toca := a < 0.46 and alto > -0.1 and alto < 2.0 and _cae_t < 0.0
	var rel := m - _yo.sitio_ahora()
	ultimo = {"id": _id, "toca": toca, "t": t, "a": a, "zona": "cabeza" if alto > 1.35 else ("pecho" if alto > 0.75 else "bajo"),
		"delante": rel.dot(_dir), "lado": rel.dot(_dir.cross(Vector3.UP)), "alto": alto, "sep": Vector2(r.x - _yo.sitio_ahora().x, r.z - _yo.sitio_ahora().z).length()}
	if toca:
		_encaja(m)
	golpe_dado.emit(_id, toca)

func _encaja(punto: Vector3) -> void:
	var f := float(_ficha.fuerza)
	vida_rival = maxf(vida_rival - float(_ficha.dano), 0.0)
	var lejos := -_al_jugador()
	var s := rival.sitio()
	# el empujón, si detrás no hay pared
	var hasta := s + lejos * float(_ficha.empuje)
	var r: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3.UP * 0.9, hasta + lejos * 0.4 + Vector3.UP * 0.9, 1))
	if not r.is_empty():
		hasta = s
	if vida_rival <= 0.0:
		rival.actua("hit_knockback_rm", s, _al_jugador(), 0.05, false)
		_cae_t = 0.0
	else:
		rival.actua(String(_ficha.encaja), hasta, _al_jugador(), 0.09, false)
		_rival_encaja = 0.0
	# el cuerpo del rival acusa el golpe: la cabeza o el tronco ceden hacia donde va
	_acusa_t = 0.0
	_acusa = lejos
	_acusa_f = f
	_acusa_alto = punto.y - s.y > 1.3
	# que se note: micro-pausa, sacudida, destello en el punto de contacto, sonido
	Engine.time_scale = 0.06
	_parada_hasta = Time.get_ticks_msec() + int(45.0 + 75.0 * f)
	if vida_rival <= 0.0:                                # el remate: a cámara lenta, con la cámara girando alrededor
		_lenta_hasta = Time.get_ticks_msec() + 1500
		camara.toma("gira", 1.9)
	elif f >= 0.9 and not camara.en_toma():              # golpe grande: corte de lado y un instante lento
		_lenta_hasta = Time.get_ticks_msec() + 420
		camara.toma("impacto", 0.8)
	camara.sacude(f)
	mando.avisa(String(_ficha.nombre))
	mando.impacto(camara.unproject_position(punto), f)
	_mota.global_position = punto
	_mota.visible = true
	_mota_t = 0.0
	var fb := game.get_node_or_null("Feedback")
	if fb != null:
		fb.play("slap", 0.7 + 0.3 * f, 0.9 - 0.25 * f)
		if f > 0.5:
			fb.play("land", f, 1.1)

## El rival (fase 2): aguanta en guardia, se encara, encaja y, sin vida, cae
func _vive_rival(dt: float) -> void:
	if _cae_t >= 0.0:
		_cae_t += dt
		if _gana_t < 0.0 and _cae_t > 1.5 and estado != "ataca":
			_gana_t = 0.0
			_deja_donde_esta()
			estado = "gana"
			_yo.pon("victory", game.player.global_position, _al_rival().normalized() if _al_rival().length() > 0.05 else game.player.facing, 0.3, false)
			camara.toma("heroe", 1.7)
			mando.avisa("VICTORIA")
		if _gana_t >= 0.0:
			_gana_t += dt
			if _gana_t > 1.7:
				termina(true)
		elif _cae_t > 4.0:
			termina(true)
		return
	_acusa_golpe(dt)
	var id := rival.acto.id
	if id != "fighting_idle":
		_rival_encaja += dt
		if rival.acto.acabada() or _rival_encaja > 1.2:
			rival.actua("fighting_idle", null, _al_jugador(), 0.25, true)
	elif rival.acto.rumbo_ahora().dot(_al_jugador()) < 0.94:
		rival.actua("fighting_idle", null, _al_jugador(), 0.3, true)

## Unos instantes después del golpe, el cuerpo del rival cede: la cabeza (golpe alto) o el tronco (golpe al cuerpo) se van
## hacia donde empuja el golpe y vuelven. Se suma a la toma con la que lo encaja, que sola apenas se nota.
func _acusa_golpe(dt: float) -> void:
	_acusa_t += dt
	if _acusa_t > 0.42:
		return
	var sk := rival.rig.human.skeleton as Skeleton3D
	if sk == null:
		return
	var u := _acusa_t / 0.42
	var cuanto := sin(minf(u * 3.2, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.3, 1.0, u)) * (0.25 + 0.45 * _acusa_f)
	var eje_m := Vector3.UP.cross(_acusa).normalized()                # girar sobre este eje inclina hacia donde va el golpe
	var eje := (sk.global_transform.basis.inverse() * eje_m).normalized()
	for q: Array in ([["Head", 1.0], ["spine_03", 0.45]] if _acusa_alto else [["spine_03", 0.9], ["Head", 0.35]]):
		var b := sk.find_bone(String(q[0]))
		if b < 0:
			continue
		var gp := sk.get_bone_global_pose(b)
		gp.basis = Basis(eje, cuanto * float(q[1])) * gp.basis
		sk.set_bone_global_pose(b, gp)

## Cuánto dura la toma principal de una ficha (para saber cuándo se queda libre tras la de incorporarse)
class ClipDura:
	static func de(f: Dictionary) -> float:
		var c := ClipCuerpo.carga(Actuacion.DIR + String(f.clip))
		return c.dur if c != null else 0.0
