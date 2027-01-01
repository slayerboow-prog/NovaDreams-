extends Node
## COMBATE LIBRE, jugado de verdad dentro de una misión de Origins: corre hacia ellos, entra a espada, encadena, salta y corta en el aire,
## corta saliendo de un mortal, esquiva cuando avisan, se fusiona y los derrota. Comprueba que pegan de uno en uno y que todo vuelve a su sitio.
##   godot --headless --fixed-fps 60 res://tests/combate_libre/juega.tscn           (con pantalla: -- --video=carpeta --desde=N --hasta=N)
var game
var c: CombateLibre
var pl: PlayerController
var _ok := 0
var _mal := 0
var _n := 0
var _video := ""
var _desde := 0
var _cada := 1
var _hasta := 99999
var _mueve := Vector2.ZERO
var _salta := false
var _mortal := -1
var _cuenta := {}
var _antes := {}
var _peor := 0.0
var _peor_tx := ""
var _suelo0 := -999.0
var _hundido := 0
var _visto := 0
var _total := 0

func check(q: String, b: bool, n := "") -> void:
	if b: _ok += 1
	else: _mal += 1
	print(("[OK]   " if b else "[FAIL] ") + q + ("  " + n if n != "" else ""))

func _mando(i: InputIntent, _f: int) -> void:
	i.move = _mueve
	i.sprint = _mueve.length() > 0.9
	if _salta: i.jump_pressed = true; i.jump_held = true; _salta = false
	if _mortal >= 0: i.flip_press = _mortal; _mortal = -1

func _paso() -> void:
	_n += 1
	if _video != "" and _n >= _desde and _n <= _hasta and (_n - _desde) % _cada == 0:
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [_video, _n], 0.93)
		RenderingServer.render_loop_enabled = false
	else: await get_tree().process_frame
	if is_instance_valid(c):
		_cuenta["max_ataques"] = maxi(int(_cuenta.get("max_ataques", 0)), c.ellos.filter(func(e) -> bool: return e.estado == "ataca").size())
		# ¿se teletransporta alguien? la cadera no puede saltar de golpe entre dos fotogramas
		var ps := {"yo": c._miembro("pelvis")}
		for i in c.ellos.size(): ps["e%d" % i] = c.ellos[i].l.hueso("pelvis")
		for k: String in ps:
			if _antes.has(k):
				var d: float = (ps[k] as Vector3).distance_to(_antes[k])
				if k == "yo" and (c._id == "entrada" or c.estado in ["finta", "amago"]): d *= 0.55      # lanzarse es lanzarse
				if k == "yo" and c._id == "picado": d *= 0.7      # y caer en picado, caer
				if k != "yo" and c.ellos[int(k.substr(1))].estado in ["muerto", "tumbado", "aire"]: d *= 0.8      # despedidos por un remate
				if d > 0.25 and OS.has_environment("LOG"): print("TIRON %s f%d %.2f %s" % [k, _n, d, "" if k == "yo" else c.ellos[int(k.substr(1))].estado + " " + c.ellos[int(k.substr(1))].l.acto.id + " t%.2f" % c.ellos[int(k.substr(1))].l.acto.t])
				if d > _peor:
					_peor = d; _peor_tx = "%s f%d %s/%s" % [k, _n, c.estado, c._id] + ("" if k == "yo" else " " + c.ellos[int(k.substr(1))].estado)
		_antes = ps
		if c.estado != "fin" and pl.global_position.y < _suelo0 - 0.25: _hundido += 1
		if OS.has_environment("LOG") and c._id == "picado" and c.estado == "ataca": print("   p%d t%.3f pie %.2f cad %.2f ts %.2f" % [_n, c._yo.t, pl.global_position.y - _suelo0, (ps.yo as Vector3).y - _suelo0, Engine.time_scale])
		if c.estado != "fin" and c.foco != null and c.foco.estado != "muerto" and c._lejos(c._pos(), c.foco.l.sitio()) < 9.0:
			_total += 1
			var ca: Camera3D = game.camera.cam
			var q: Vector3 = c.foco.l.sitio() + Vector3.UP
			if not ca.is_position_behind(q) and get_viewport().get_visible_rect().has_point(ca.unproject_position(q)): _visto += 1
			elif OS.has_environment("LOG"): print("FUERA f%d %s %s %.1fm err %.2f tuya %.1f v %.1f" % [_n, c.estado, c.foco.estado, c._lejos(c._pos(), c.foco.l.sitio()), angle_difference(float(game.camera.yaw), atan2(-c._hacia(c._pos(), c.foco.l.sitio()).x, -c._hacia(c._pos(), c.foco.l.sitio()).z)), c._cam_tuya, c._cam_v])
		if _n % 30 == 0 and OS.has_environment("LOG"): print("f%d %s %s vida %.0f alto %.2f · %s" % [_n, c.estado, c._id, c.vida, pl.global_position.y - c._suelo_bajo(pl.global_position), str(c.ellos.map(func(e): return "%s %.0f %.1fm" % [e.estado, e.vida, c._lejos(c._pos(), e.l.sitio())]))])

func _limpia(run: SaltoRun) -> void:
	if is_instance_valid(run.sebas): run.sebas.escondido = true      # aquí no se prueba a Sebas: que no tape
	for n: Node in game.find_children("*", "Label", true, false):
		if String((n as Label).text).begins_with("PUNTO DE"): (n as Label).visible = false

func espera(s: float) -> void:
	var n := int(s * 60.0)
	for i in n: await _paso()

func _hacia(q: Vector3, fuerza := 1.0) -> void:
	var d := q - pl.global_position; d.y = 0.0; d = d.normalized()
	var y: float = pl.camera_yaw
	_mueve = Vector2(d.dot(Vector3(cos(y), 0, -sin(y))), d.dot(Vector3(-sin(y), 0, -cos(y)))) * fuerza

func _cerca() -> CombateLibre.Enemigo:
	var m: CombateLibre.Enemigo = null
	for e in c.ellos:
		if e.estado != "muerto" and (m == null or c._lejos(c._pos(), e.l.sitio()) < c._lejos(c._pos(), m.l.sitio())): m = e
	return m

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("="); a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_video = String(a.get("video", "")); _desde = int(a.get("desde", 0)); _cada = int(a.get("cada", 1)); _hasta = int(a.get("hasta", 99999))
	SaveData.reset_progress_for_tests()
	if _video != "": Settings.force_touch_ui = true
	RenderingServer.render_loop_enabled = false              # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	check("Fuera de Origins no arranca", CombateLibre.empieza(null, []) == null)
	Prologo.sin_presentacion = true
	var run: SaltoRun = SigiloRun.entrar(game)
	var bz := run.act as DimBarrio
	pl = game.player
	var tope := 0
	while (run.pelicula.activa or tope < 30) and tope < 3600:
		tope += 1
		await get_tree().physics_frame
	bz.fase = 5
	var centro := _claro(bz)
	var eje := _eje
	pl.global_position = centro
	pl.velocity = Vector3.ZERO
	for i in 30: await get_tree().physics_frame
	var v: Array = [Luchador.crea(game, "saqueador"), Luchador.crea(game, "soldado"), Luchador.crea(game, "saqueador")]
	(v[0] as Luchador).planta(centro + eje * 7.0, -eje)
	(v[1] as Luchador).planta(centro + eje * 8.0 + eje.cross(Vector3.UP) * 2.2, -eje)
	(v[2] as Luchador).planta(centro + eje * 8.6 - eje.cross(Vector3.UP) * 2.0, -eje)
	game.camera.yaw = atan2(-eje.x, -eje.z) if "yaw" in game.camera else 0.0
	for i in 10: await get_tree().process_frame
	var antes: Callable = game.router.scripted
	game.router.scripted = _mando
	_suelo0 = pl.global_position.y
	c = CombateLibre.empieza(run, v, {"vida": float(a.get("vida", 130.0))})
	check("En una misión arranca", c != null)
	var golpes := {}
	c.golpe_dado.connect(func(id: String, _q: int) -> void: golpes[id] = int(golpes.get(id, 0)) + 1)
	var tecp := {}
	c.tecnica.connect(func(q: String) -> void: tecp[q] = int(tecp.get(q, 0)) + 1)
	var esq := [0, 0]
	c.esquivado.connect(func(p: bool) -> void: esq[0] += 1; esq[1] += 1 if p else 0)
	var res := []
	c.fin.connect(func(g: bool) -> void: res.append(g))
	if _video != "":                                         # el vídeo, como en el móvil: mandos táctiles y sin la charla de esa misión
		_limpia.call_deferred(run)
	await espera(0.5)
	check("Salen los botones y la cámara sigue siendo la del juego", c.botones.visto > 0.9 and get_viewport().get_camera_3d() == game.camera.cam)
	if a.has("fusion"):                                      # solo el momento de la fusión, rodeado
		c.cual_forma = int(a.fusion)
		c.energia = 1.0
		await espera(1.2)
		_desde = _n if _video != "" else 0
		c.pide("fusion"); await espera(3.2)
		print("vidas tras la onda ", c.ellos.map(func(e): return "%s %.0f %.1f m" % [e.estado, e.vida, c._lejos(c._pos(), e.l.sitio())]))
		get_tree().quit()
		return
	# 1 · corre hacia ellos y entra deslizándose
	while c._lejos(c._pos(), _cerca().l.sitio()) > 4.6 and _n < 400: _hacia(_cerca().l.sitio()); await _paso()
	_mueve = Vector2.ZERO
	c.pide("atacar")
	while c.estado == "amago": await _paso()
	check("Dash recto hacia el enemigo y llega pegado a él", tecp.has("dash") and c._lejos(c._pos(), _cerca().l.sitio()) < 2.0, "%s a %.2f m" % [str(tecp), c._lejos(c._pos(), _cerca().l.sitio())])
	# 2 · la cadena entera, pulsando seguido
	for i in 16:
		c.pide("atacar"); await espera(0.16)
	await espera(0.5)
	print("golpes en el suelo: ", golpes)
	check("La entrada y la cadena tocan", (golpes.has("dash") or golpes.has("entrada")) and golpes.size() >= 3, str(golpes))
	# 3 · salto y combo en el aire
	await _acerca(1.8)
	_salta = true
	await espera(0.36)
	for i in 9:
		if not is_instance_valid(c): break
		c.pide("atacar"); await espera(0.15)
	await espera(0.9)
	check("El combo del aire toca", golpes.has("aire1") or golpes.has("aire2"), str(golpes))
	check("El picado remata", golpes.has("picado"), str(golpes))
	# 4 · cuando avisan: parada y contraataque, finta a la espalda y contraataque, y esquiva a un lado
	var tec := {}
	c.tecnica.connect(func(q: String) -> void: tec[q] = int(tec.get(q, 0)) + 1)
	var t0 := _n
	var k := 0
	var espalda := -9.0
	var intentos := 0
	while is_instance_valid(c) and c.vivos() > 0 and _n - t0 < 60 * 30 and k < 3:
		var q = c._ataca
		if q != null and q.estado == "ataca" and not q.dado and q.aviso < 0.40 and q.aviso > 0.0 and c.estado == "libre":
			if k == 0: _mueve = Vector2.ZERO
			elif k == 1: _hacia(q.l.sitio())
			else: _hacia(c._pos() + c._hacia(c._pos(), q.l.sitio()).cross(Vector3.UP) * 3.0)
			await _paso()
			c.pide("esquivar"); await _paso(); _mueve = Vector2.ZERO
			await espera(0.42 if k == 0 else 0.1)
			while c.estado == "finta": await _paso()
			if k == 1: espalda = q.l.acto.rumbo_ahora().dot(c._hacia(q.l.sitio(), c._pos()))
			c.pide("atacar"); await espera(0.45)
			if k == 0:
				for i in 7: c.pide("atacar"); await espera(0.15)
			await espera(0.5)
			if k == 0: intentos += 1
			if k != 0 or tec.has("parada") or intentos >= 5: k += 1      # parar es cuestión de ocasión: si el golpe no llega a venir, se espera al siguiente
		await _paso()
	check("Parada con la espada y contraataque hacia arriba", tec.has("parada") and tec.has("contra_parada"), "%s en %d intentos" % [str(tec), intentos])
	check("Finta: acaba a su espalda y contraataca", tec.has("finta") and tec.has("contra_finta") and espalda < -0.2, "%s espalda %.2f" % [str(tec), espalda])
	check("La esquiva de lado a tiempo es perfecta", esq[1] >= 2, str(esq))
	# 4a · finta en zigzag: de lejos, atacar con la palanca a un lado
	if c.vivos() > 0:
		var t4 := _n                                         # se aparta para tener carrera
		while c.vivos() > 0 and (c.estado != "libre" or c._lejos(c._pos(), _cerca().l.sitio()) < 3.6) and _n - t4 < 240:
			_hacia(c._pos() - c._hacia(c._pos(), _cerca().l.sitio()) * 4.0)
			await _paso()
		if c.vivos() > 0:
			_hacia(c._pos() + c._hacia(c._pos(), _cerca().l.sitio()).cross(Vector3.UP) * 3.0)
			await _paso()
			c.pide("atacar"); await _paso(); _mueve = Vector2.ZERO
			while c.estado == "amago": await _paso()
			check("Con la palanca a un lado, entra con una finta en zigzag", tecp.has("amago") and c._lejos(c._pos(), _cerca().l.sitio()) < 2.2, str(tecp))
			await espera(0.5)
	# 4b · corte, corte, pausa… y al aire
	if c.vivos() > 0:
		await _acerca(1.8)
		c.pide("atacar"); await espera(0.15); c.pide("atacar"); await espera(0.95)
		if c.estado == "libre": c.pide("atacar")
		await espera(0.5)
		print("técnicas ", tec)
	# 5 · mortal y corte saliendo de él
	if c.vivos() > 0:
		await _acerca(4.0)
		if c.vivos() > 0: _hacia(_cerca().l.sitio())
		await espera(0.15)
		_mortal = int(a.get("mortal", 1)); await espera(0.50)
		_mueve = Vector2.ZERO
		print("saliendo del mortal: estado del cuerpo ", pl.state, " mortal «", pl.tricks.style, "»")
		c.pide("atacar"); await espera(1.3)
	# 6 · fusión y a por los que queden
	c.energia = 1.0
	c.pide("fusion"); await espera(2.4)
	check("Se fusiona en plena pelea", c.fusion_t > 0.0)
	t0 = _n
	while is_instance_valid(c) and c.estado != "fin" and _n - t0 < 60 * 30:
		if c.vivos() > 0:
			if c.estado == "libre" and c._lejos(c._pos(), _cerca().l.sitio()) > 4.5: _hacia(_cerca().l.sitio())
			else:
				_mueve = Vector2.ZERO
				if _n % 9 == 0: c.pide("atacar")
		else: _mueve = Vector2.ZERO
		await _paso()
	check("Los derrota a todos", res == [true], str(res))
	await espera(1.5)
	check("Nunca pegan dos a la vez", int(_cuenta.get("max_ataques", 0)) == 1, str(_cuenta))
	check("El rival está en pantalla casi siempre", _visto > _total * 0.90, "%d %% de la pelea" % int(100.0 * _visto / maxf(_total, 1)))
	check("Nunca se hunde en el suelo", _hundido == 0, str(_hundido))
	check("Nadie da tirones: lo más que se mueve una cadera en un fotograma es %.2f m" % _peor, _peor < 0.34, _peor_tx)
	check("Al acabar vuelve todo: mando, tiempo, sin combate ni espada", game.router.scripted == Callable(self, "_mando") and Engine.time_scale == 1.0 and CombateLibre.activo == null and game.get_node_or_null("Espada") == null)
	var p0 := pl.global_position
	# hacia donde haya sitio: la pelea acaba en cualquier parte, a veces de cara a una pared
	var sp := pl.get_world_3d().direct_space_state; var mejor := Vector3.FORWARD; var ml := -1.0
	for q in 16:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * q / 16.0)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p0 + Vector3.UP * 0.6, p0 + Vector3.UP * 0.6 + d * 14.0, 1, [pl.get_rid()]))
		var l := 14.0 if h.is_empty() else (p0 + Vector3.UP * 0.6).distance_to(h.position)
		if l > ml: ml = l; mejor = d
	var de_cara := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p0 + Vector3.UP * 0.6, p0 + Vector3.UP * 0.6 + Vector3(-sin(pl.camera_yaw), 0, -cos(pl.camera_yaw)) * 2.0, 1, [pl.get_rid()]))
	print("de cara a la cámara había pared: ", not de_cara.is_empty(), " · estado ", pl.state)
	for q in 60: _hacia(p0 + mejor * 12.0); await _paso()
	_mueve = Vector2.ZERO
	check("Y se vuelve a correr", pl.global_position.distance_to(p0) > 2.0, "%.1f m" % pl.global_position.distance_to(p0))
	game.router.scripted = antes
	print("golpes ", golpes, " · esquivas ", esq, " · fotogramas ", _n)
	print("bien, %d · mal, %d" % [_ok, _mal])
	get_tree().quit(1 if _mal > 0 else 0)

var _eje := Vector3(-1, 0, 0)
## Un sitio despejado y llano para pelear: el que más hueco tenga alrededor
func _claro(bz: Node3D) -> Vector3:
	var sp := pl.get_world_3d().direct_space_state
	var mejor := bz.position + Vector3(0.65, -4.5, -178.1); var mp := -1.0
	var b := bz.position
	for iz in 46:
		for ix in 9:
			var p := b + Vector3(-16.0 + 4.0 * ix, 0, -4.0 * iz - 2.0)
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 30.0, p + Vector3.DOWN * 30.0, 1))
			if r.is_empty() or (r.normal as Vector3).y < 0.99: continue
			var q: Vector3 = r.position
			var me := 99.0; var suma := 0.0; var y0 := q.y; var malo := false
			for k in 12:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0)
				var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 0.7, q + Vector3.UP * 0.7 + d * 16.0, 1))
				var l := 16.0 if h.is_empty() else (q + Vector3.UP * 0.7).distance_to(h.position)
				me = minf(me, l); suma += l
				var f := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + d * 6.0 + Vector3.UP * 0.6, q + d * 6.0 + Vector3.DOWN * 0.6, 1))
				if f.is_empty() or absf((f.position as Vector3).y - y0) > 0.25: malo = true
			var n := me * 3.0 + suma / 12.0 - (30.0 if malo else 0.0)
			if n > mp: mp = n; mejor = q
	var ml := -1.0
	for k in 24:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 24.0)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(mejor + Vector3.UP * 0.7, mejor + Vector3.UP * 0.7 + d * 24.0, 1))
		var l := 24.0 if h.is_empty() else (mejor + Vector3.UP * 0.7).distance_to(h.position)
		if l > ml: ml = l; _eje = d
	print("sitio de la pelea ", mejor - b, " hueco ", mp, " largo ", ml)
	return mejor - _eje * 2.0

func _acerca(d: float) -> void:
	var t0 := _n
	while c.vivos() > 0 and c.estado != "fin" and _n - t0 < 240:
		if c.estado == "libre" and c._lejos(c._pos(), _cerca().l.sitio()) <= d and pl.state == PlayerController.State.GROUND: break
		_hacia(_cerca().l.sitio(), 0.8)
		await _paso()
	_mueve = Vector2.ZERO
