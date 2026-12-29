extends Node3D
## La Sala del Salto jugada con el atleta, la física y los mandos reales.
##   godot --headless --fixed-fps 60 res://tests/sala_salto/sala_salto.tscn [-- --solo=parejas,olvida,... --fotos=<dir> --cada=n]
var game: Node
var player: PlayerController
var g: SalaSalto
var arg := {}
var bien := 0
var mal := 0
var total := 0
var _guion := Callable()
var _fotos := 0
var cam: Camera3D

func _init() -> void:
	Settings.trick_controls = 5
	Settings.giro_in_salto = true

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if arg.has("fotos"): DirAccess.make_dir_recursive_absolute(arg.fotos)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	game.start_mode("freerun")
	player = game.player
	game.drop_city()
	if game.crowd: game.crowd.visible = false
	for z in game.find_children("*", "", true, false):
		if z is ZoneAtmosphere: z.process_mode = Node.PROCESS_MODE_DISABLED
	g = SalaSalto.new()
	game.add_child(g)
	g.setup(player)
	game.router.enabled = true
	game.router.scripted = func(i: InputIntent, _n: int):
		i.move = Vector2.ZERO; i.sprint = false; i.jump_held = false; i.tuck = false; i.jump_pressed = false; i.one_foot = false; i.cork_request = false
		if _guion.is_valid(): _guion.call(i)
	if arg.has("vistas"):
		await _vistas()
	else:
		for c in (arg.get("solo", "parejas,olvida,laberinto,esfera,trampas,espigas,cripta,friso,columna,vuelta,guardado") as String).split(","):
			await call("_" + c)
		if _cam_pasos > 0:
			await frames(50)
			ok(_cine_max > 0.95 and game.camera._cine < 0.01 and is_equal_approx(Engine.time_scale, 1.0), "deslizándose, plano de cine a tiempo real, y después vuelve la cámara normal", "%.2f" % _cine_max)
			ok(_cam_mal <= 6, "la cámara cruza las rendijas con el atleta y no lo pierde de vista", "%d rendijas, peor racha %d fotogramas" % [_cam_pasos, _cam_mal])
		print("SALA DEL SALTO %d/%d" % [bien, bien + mal])
	get_tree().quit(1 if mal else 0)

## CÁMARA EN LAS RENDIJAS: desde que se lanza hasta 1 s después, fotogramas seguidos sin ver al atleta (fuera de plano o tapado)
var _cam_t := 0.0
var _cam_n := 0
var _cam_mal := 0
var _cam_pasos := 0
var _cine_max := 0.0
func _physics_process(dt: float) -> void:
	if player == null: return
	if player.state == PlayerController.State.VAULT and String(player.vault.get("kind", "")) == "Rendija":
		if _cam_t <= 0.0: _cam_pasos += 1
		_cam_t = 1.0
	if _cam_t <= 0.0: return
	_cam_t -= dt
	_cine_max = maxf(_cine_max, game.camera._cine)
	var cam := get_viewport().get_camera_3d()
	var ve := false
	# (la cadera de verdad: en un hueco alto el cuerpo va por el hueco, no sobre los pies)
	var puntos := [0.25, 0.8, 1.4].map(func(h): return player.global_position + Vector3.UP * h)
	puntos.append((game.rig.joints["pelvis"] as Node3D).global_position)
	for q: Vector3 in puntos:
		if cam.is_position_in_frustum(q):
			var rq := PhysicsRayQueryParameters3D.create(cam.global_position, q, 1, [player.get_rid()])
			ve = ve or player.get_world_3d().direct_space_state.intersect_ray(rq).is_empty()
	_cam_n = 0 if ve else _cam_n + 1
	_cam_mal = maxi(_cam_mal, _cam_n)

func ok(c: bool, t: String, d := "") -> void:
	if c: bien += 1
	else: mal += 1
	print(("[OK]   " if c else "[FAIL] ") + t + ("  " + d if d else ""))

func frames(n: int) -> void:
	for i in n: await paso()

func paso() -> void:
	await get_tree().physics_frame
	if not arg.has("fotos") or g == null: return
	total += 1
	if total % int(arg.get("cada", "3")): return
	game.ui.visible = arg.has("hud")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [arg.fotos, _fotos], 0.92)
	_fotos += 1

func hacia(i: InputIntent, d: Vector3, corre := true, f := 1.0) -> void:
	d.y = 0
	d = d.normalized()
	var y: float = player.camera_yaw
	i.move = Vector2(d.dot(Vector3(cos(y), 0, -sin(y))), d.dot(Vector3(-sin(y), 0, -cos(y)))) * f
	i.sprint = corre

func pon(p: Vector3, mira: Vector3) -> void:
	_guion = Callable()
	player.set_spawn(Transform3D(Basis(), p + Vector3.UP * 0.1), mira)
	player.respawn()
	player.camera_yaw = atan2(-mira.x, -mira.z)
	game.camera.snap()
	await frames(25)

func anda(p: Vector3, corre := false, mx := 260, cerca := 0.35) -> bool:
	_guion = func(it: InputIntent): hacia(it, p - player.global_position, corre, 1.0 if corre else 0.6)
	for n in mx:
		await paso()
		if Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length() < cerca:
			_guion = Callable()
			return true
	_guion = Callable()
	return false

## De pie en un apoyo: apunta y SALTO, como un jugador
func salta(p: Vector3, mx := 130, tras := 5) -> bool:
	var st := {"n": 0}
	_guion = func(it: InputIntent):
		hacia(it, p - player.global_position, false, 0.5 if st.n < tras else 1.0)
		if st.n == tras: it.jump_pressed = true
		it.jump_held = st.n >= tras and st.n < 24
		if st.n > 30 and player.is_on_floor(): it.move = Vector2.ZERO
		st.n += 1
	for n in mx:
		await paso()
		var q := player.global_position
		if n > 25 and Vector2(q.x - p.x, q.z - p.z).length() < 0.85 and player.is_on_floor() and absf(q.y - p.y) < 0.5:
			_guion = Callable()
			await frames(12)
			return true
	_guion = Callable()
	return false

func _parejas() -> void:
	await pon(Vector3(9.4, 0, 6.5), Vector3.LEFT)
	await anda(Vector3(8.5, 0, 6.5))
	var pasos := 0
	for c: Vector2i in SalaSalto.SOLUCION:
		var espera := 0
		while float(g.cols[c].k) < 0.98 and espera < 150:
			espera += 1
			await paso()
		if not await salta(SalaSalto.sitio(c)): break
		pasos += 1
	ok(pasos == 7, "Las Parejas: la solución se cruza saltando", "%d de 7 · %s" % [pasos, player.global_position])
	await salta(Vector3(-6.0, 0, 8.6))
	await frames(10)
	ok(g.hechos.has("parejas"), "Las Parejas: se llega al otro lado", str(player.global_position))

func _olvida() -> void:
	await pon(Vector3(-9.8, 0, 5.4), Vector3.FORWARD)
	var n := 0
	for e in g.mens:
		if not await salta(Vector3(e.p.x + 0.1, e.p.y - 0.4, e.p.z), 170): break
		n += 1
	ok(n == 7, "La Escalera que Olvida: se sube de ménsula en ménsula", "%d de 7 · %s" % [n, player.global_position])
	await salta(Vector3(-10.0, 5.0, -14.8), 170)
	await anda(Vector3(-9.3, 5, -15.9), false, 160, 0.6)
	await frames(100)
	ok(g.hechos.has("rueda") and float(g.puertas.laberinto.k) > 0.9, "la rueda abre el laberinto", str(player.global_position))

func _c(x: int, y: int) -> Vector3: return SalaSalto.celda(Vector2i(x, y))

func rendija(x: int, y: int, dir: float, alto: bool, mx := 200) -> bool:
	var muro := SalaSalto.celda(Vector2i(x, y)).x + dir * SalaSalto.CEL * 0.5
	var st := {"ya": false}
	var z := _c(x, y).z
	_guion = func(it: InputIntent):
		var q := player.global_position
		hacia(it, Vector3(dir * 2.0, 0, (z - q.z) * 1.2))
		if alto and not st.ya and absf(q.x - muro) < 2.7: it.jump_pressed = true; st.ya = true
	for n in mx:
		await paso()
		if (player.global_position.x - muro) * dir > 1.3 and player.state == PlayerController.State.GROUND:
			_guion = Callable()
			return true
	_guion = Callable()
	return false

func espera_lanza(i: int) -> void:
	while true:
		var t := fposmod(g.reloj + float(g.lanzas[i].fase), SalaSalto.L_CICLO)
		if t < 0.25: return
		await paso()

func _laberinto() -> void:
	g._hecho("rueda")
	await pon(Vector3(_c(6, 0).x, -7, 2.5), Vector3.FORWARD)
	await frames(80)
	ok(await anda(_c(6, 0)), "se entra al laberinto", str(player.global_position))
	await anda(_c(7, 0) + Vector3(0.3, 0, 0))
	ok(await rendija(4, 0, -1.0, false), "rendija a ras de suelo", str(player.global_position))
	await anda(_c(0, 0)); await anda(_c(0, 1))
	await anda(g.firmas[0].p)
	await frames(8)
	ok(g.firmas[0].on, "primera firma")
	# las losas falsas se pasan corriendo; luego la rendija alta hacia el este
	await anda(_c(0, 2) + Vector3(-0.3, 0, 0))
	ok(await rendija(3, 2, 1.0, true, 260) and player.global_position.y > -7.3, "losa falsa corriendo y rendija a 80 cm con SALTO", str(player.global_position))
	await anda(_c(6, 2) + Vector3(0.6, 0, 0), true, 200, 0.5)
	await anda(g.firmas[1].p)
	await frames(8)
	ok(g.firmas[1].on and player.global_position.y > -7.3, "segunda firma, sin caer al pozo", str(player.global_position))
	await frames(80)
	ok(float(g.puertas.corredor.k) > 0.9, "con dos firmas se abre el corredor de la esfera")

func _esfera() -> void:
	for i in 2: g.firmas[i].on = true
	await pon(_c(3, 2), Vector3.FORWARD)
	await frames(80)
	await anda(_c(3, 3)); await anda(g.firmas[2].p, false, 260, 0.5)
	await frames(4)
	ok(g.firmas[2].on, "tercera firma: la esfera echa a rodar", "%s placa %s" % [player.global_position, g.firmas[2].p])
	ok(await rendija(6, 3, 1.0, false, 300), "se huye corriendo y se pasa por la rendija", str(player.global_position))
	ok(player.state != PlayerController.State.CRASH and not g.hechos.has("pillado"), "la esfera no lo alcanza")
	await frames(90)
	ok(bool(g.bola.stay), "la esfera se queda contra el muro")
	await anda(_c(7, 4) + Vector3(0.3, 0, 0))
	ok(await rendija(5, 4, -1.0, true, 260), "última rendija, a 90 cm", str(player.global_position))
	await anda(_c(3, 4)); await anda(_c(3, 5))
	await espera_lanza(2)
	await anda(_c(1, 5) + Vector3(0.9, 0, 0), true, 200, 0.6)
	ok(player.state != PlayerController.State.CRASH, "las lanzas se pasan a su tiempo", str(player.global_position))
	await salta(_c(1, 5) + Vector3.UP * 0.4, 120)
	await frames(470)
	ok(player.global_position.y > 4.6, "la losa sube a la galería", str(player.global_position))
	await anda(Vector3(-4, 5, -15.6)); await anda(Vector3(2, 5, -15.6), true); await anda(Vector3(6, 5, -15.6), true)
	await anda(Vector3(7.4, 5, -15.5), false, 260, 0.4)
	await frames(90)
	ok(g.hechos.has("sello"), "Sello 1", str(player.global_position))

func _trampas() -> void:
	await pon(_c(6, 1), Vector3.LEFT)
	var golpe := false
	for i in 260:
		await paso()
		golpe = golpe or player.state == PlayerController.State.CRASH
	ok(golpe, "quien se para sobre las lanzas se lleva el golpe")
	await pon(_c(4, 2) + Vector3(0.5, 0, 0), Vector3.RIGHT)
	await anda(_c(5, 2))
	await frames(120)
	ok(player.global_position.y < -8.8, "quien se para en la losa falsa cae al pozo", str(player.global_position))
	var st := {"n": 0}
	_guion = func(it: InputIntent):
		hacia(it, Vector3(-1, 0, 0.55 if player.global_position.y < -9.0 else 0.0), false)
		if st.n % 50 == 10: it.jump_pressed = true
		it.jump_held = st.n % 50 > 9 and st.n % 50 < 26
		st.n += 1
	var sale := false
	for i in 600:
		await paso()
		if player.global_position.y > -7.2 and player.is_on_floor():
			sale = true; break
	_guion = Callable()
	ok(sale, "del pozo se sale trepando", str(player.global_position))

func _espigas() -> void:
	await pon(Vector3(10.2, 0, 13.0), Vector3.LEFT)
	var st := {"v": 0, "aire": false, "suelo": 0, "sale": false, "vuela": 0}
	_guion = func(it: InputIntent):
		var q := player.global_position
		var meta: Vector3 = g.espigas[clampi(st.v - (1 if st.aire else 0), 0, 4)].p if st.v < 5 or st.aire and st.v == 5 else Vector3(-8.2, 0, 13.2)
		if st.v < 6 or st.aire: hacia(it, meta - q, false)
		var en: bool = player.state == PlayerController.State.AIR
		if en and not st.aire: st.v += 1
		st.vuela = st.vuela + 1 if en else 0
		if not en and st.aire: st.suelo = 0
		st.aire = en; st.suelo += 1
		if st.v == 0 and not st.sale and q.x < 8.6: st.sale = true; it.jump_pressed = true
		if st.v == 1 and en and not player.one_foot_q and st.vuela == 8: it.one_foot = true
		if not en and st.v >= 1 and st.v < 6 and st.suelo == 14: it.jump_pressed = true
	for i in 700:
		await paso()
		if player.global_position.y < -1.0 or player.global_position.x < -7.4 and player.is_on_floor(): break
	_guion = Callable()
	ok(g.hechos.has("espigas"), "Las Espigas: cinco apoyos, un pie en cada uno", "salto %d · racha %d · %s" % [st.v, g._racha, player.global_position])
	await pon(Vector3(-8.7, 0, 13.6), Vector3.LEFT)
	_guion = func(it: InputIntent):
		it.jump_pressed = not st.has("k"); it.cork_request = it.jump_pressed; st.k = true
	await frames(120)
	_guion = Callable()
	ok(g.hechos.has("cork"), "La losa del cork despierta con un cork", str(player.last_landing.get("trick", {})).left(80))
	await pon(Vector3(-10.0, 0, 13.4), Vector3.LEFT)
	await anda(Vector3(-10.0, 0, 12.9)); await frames(20)
	ok(g.hechos.has("K01") and g.hechos.has("K03"), "los dos cofres ganados se abren", str(g.hechos.keys()))

## La base sin columna, la rendija a ras de arena y la mano del cantero; y se vuelve a salir
func _cripta() -> void:
	await pon(Vector3(4.35, -7, 11.5), Vector3.BACK)
	_guion = func(it: InputIntent): hacia(it, Vector3((4.35 - player.global_position.x) * 1.2, 0, 2.0))
	for n in 220:
		await paso()
		if player.global_position.z > 18.6 and player.state == PlayerController.State.GROUND: break
	_guion = Callable()
	ok(player.global_position.z > 18.4 and player.global_position.y < -6.5, "la rendija de la cripta se pasa corriendo", str(player.global_position))
	await anda(g.piezas["R13"].p + Vector3(0, 0, -0.1), false, 260, 0.6)
	await frames(10)
	ok(g.hechos.has("R13"), "reliquia 13 y la voz del cantero", str(player.global_position))
	await anda(Vector3(4.35, -7, 23.0), false, 260, 0.4)
	_guion = func(it: InputIntent): hacia(it, Vector3((4.35 - player.global_position.x) * 1.2, 0, -2.0))
	for n in 220:
		await paso()
		if player.global_position.z < 15.0 and player.state == PlayerController.State.GROUND: break
	_guion = Callable()
	ok(player.global_position.z < 15.4, "y se sale por donde se entró", str(player.global_position))

func _friso() -> void:
	await pon(Vector3(8.6, 0, 13.2), Vector3(-0.3, 0, 1))
	var st := {"n": 0, "min": 99.0, "saltos": 0, "quieto": 0, "x": 99.0, "cuelga": 0}
	_guion = func(it: InputIntent):
		var q := player.global_position
		st.n += 1
		if player.state == PlayerController.State.HANG:
			st.cuelga += 1
			it.move = Vector2.ZERO
			hacia(it, Vector3.LEFT, false)
			st.quieto = st.quieto + 1 if absf(q.x - st.x) < 0.004 else 0
			st.x = q.x
			if st.quieto > 12: it.jump_pressed = true; st.quieto = 0; st.saltos += 1
			it.jump_held = st.quieto < 3
		elif st.cuelga == 0:
			hacia(it, Vector3(7.0, 0, 17.0) - q, true)
			if q.z > 14.35 and not st.has("j"): it.jump_pressed = true; st.j = true
			it.jump_held = true
		elif player.state == PlayerController.State.CLIMB_UP and q.y > 2.3 and q.x > -0.3: hacia(it, Vector3.LEFT, false)      # de pie en la repisa: por ella hasta el hueco
		else: hacia(it, Vector3(-1.8, 0, 19.0) - q, false)
	for i in 1100:
		await paso()
		var q := player.global_position
		if st.cuelga > 0: st.min = minf(st.min, q.y)
		if arg.has("traza") and i % 15 == 0: print("F %d %s %s" % [i, q, PlayerController.STATE_NAMES[player.state]])
		if player.is_on_floor() and q.z > 17.6 or q.y < -4.0: break
	ok(player.global_position.z > 17.4 and player.global_position.y > 2.4, "el friso se cruza colgado hasta el Palomar", "%s · colgado %d · saltos %d" % [player.global_position, st.cuelga, st.saltos])
	_guion = Callable()
	await anda(g.piezas["M2"].p + Vector3(-0.6, 0, 0), false, 260, 0.35)
	await frames(10)
	ok(g.hechos.has("M2"), "moneda 2, en el banco del Palomar", str(player.global_position))

func _columna() -> void:
	await pon(Vector3(9.55, 0, 4.2), Vector3.FORWARD)
	await anda(Vector3(9.55, 0, 3.45), false, 90, 0.15)
	var llega := await salta(Vector3(9.55, 0, 0.5))
	ok(llega and g.hechos.has("M1"), "La Columna Sola: precisión y moneda 1", str(player.global_position))
	await frames(20)
	if arg.has("traza"): _traza()
	for t in ([int(arg.tras)] if arg.has("tras") else [0, 3, 6, 9]):           # pulse cuando pulse durante la media vuelta
		await pon(Vector3(9.55, 0, 0.5), Vector3.FORWARD)
		ok(await salta(Vector3(9.55, 0, 3.7), 130, t), "y se vuelve de un salto (SALTO %d fotogramas después del joystick)" % t, str(player.global_position))

func _traza() -> void:
	for i in 100:
		await get_tree().physics_frame
		if i % 5 == 0: print("T %d %s %s v%s" % [i, player.global_position, PlayerController.STATE_NAMES[player.state], player.velocity])

func _vuelta() -> void:
	ok(float(g.puertas.vuelta.k) < 0.05 or g.hechos.has("sello"), "el paso de vuelta está cerrado hasta tener el Sello")
	g._hecho("sello")
	await pon(Vector3(9.4, 5, -14.6), Vector3.RIGHT)
	await frames(90)
	await anda(Vector3(13.8, 5, -15.2), false, 260, 0.5)
	await anda(Vector3(13.8, 5, -12.0), true, 260, 0.7)
	await anda(Vector3(13.8, 0, 3.4), true, 300, 0.7)
	await anda(Vector3(14.2, 0, 6.4), false, 260, 0.6)
	ok(absf(player.global_position.y) < 0.3 and player.global_position.z > 5.2, "por el paso se baja corriendo a la puerta", str(player.global_position))
	var n := 0
	for id in SalaSalto.SECRETOS: if g.hechos.has(id): n += 1
	ok(g.secretos() == n, "cuenta de secretos", "%d de 9" % n)

## Se entra de nuevo con la partida guardada: todo como quedó y sin repetir premios
func _guardado() -> void:
	var m := {}
	for q in ["parejas", "rueda", "firma1", "firma2", "firma3", "huida", "sello", "K01", "espigas", "cork", "M1", "M2", "R13"]: m[q] = true
	var o := SalaSalto.new()
	o.position = Vector3(40, 0, 0)
	game.add_child(o)
	o.setup(player)
	var oye := []
	o.logro.connect(func(id): oye.append(id))
	o.recuerda(m)
	await frames(120)
	ok(float(o.puertas.laberinto.k) > 0.95 and float(o.puertas.sello.k) > 0.95 and float(o.puertas.vuelta.k) > 0.95, "guardado: las tres puertas siguen abiertas", "%.2f %.2f %.2f" % [o.puertas.laberinto.k, o.puertas.sello.k, o.puertas.vuelta.k])
	ok(o.firmas[0].on and o.firmas[1].on and o.firmas[2].on and bool(o.bola.stay) and not (o.piezas["M1"].n as Node3D).visible, "guardado: firmas, esfera y monedas como quedaron")
	ok(oye.is_empty() and o.cofres["K01"].on and not o.cofres["K02"].on, "guardado: no se repite ningún premio", str(oye))
	var p := SalaSalto.new()                 # a medias: la esfera empezada no cuenta
	p.position = Vector3(80, 0, 0)
	game.add_child(p)
	p.setup(player)
	p.recuerda({"rueda": true, "firma1": true, "firma2": true, "firma3": true})
	ok(not p.firmas[2].on and p.firmas[1].on, "guardado: la huida de la esfera se repite si no se acabó")
	o.queue_free(); p.queue_free()

func _vistas() -> void:
	cam = Camera3D.new(); add_child(cam); cam.fov = 70; game.ui.visible = false
	DirAccess.make_dir_recursive_absolute(arg.vistas)
	var v := [[Vector3(10, 2.2, 6.5), Vector3(-6, 0.5, 2)], [Vector3(-9.5, 7.2, -15.5), Vector3(5, -7, 0)], [Vector3(0, 10, 3), Vector3(0, -7, -8.6)],
		[SalaSalto.celda(Vector2i(6, 0)) + Vector3(0, 1.7, 0), SalaSalto.celda(Vector2i(3, 0)) + Vector3.UP * 0.8], [SalaSalto.celda(Vector2i(5, 3)) + Vector3(0, 1.7, 0), SalaSalto.celda(Vector2i(0, 3)) + Vector3.UP * 1.8], [Vector3(9.8, 2.4, 14.4), Vector3(-9, 0, 12.6)],
		[Vector3(6, 2.5, 8), Vector3(-1, 2.0, 17)], [Vector3(6, -4.6, 9.5), Vector3(4.6, -6.6, 17)], [Vector3(5.6, -4.9, 19.2), Vector3(2.0, -6.2, 25)], [Vector3(-1.0, 4.6, 17.6), Vector3(-2.4, 3.3, 21.5)], [Vector3(-2, 7.0, -14.6), Vector3(11, 5.8, -15.4)], [Vector3(13.85, 6.6, -13), Vector3(13.85, 2.5, 0)], [Vector3(12.8, 1.9, 6.5), Vector3(17, 1.6, 6.5)], [Vector3(8.6, 1.8, 8.0), Vector3(9.5, -1.0, -1)]]
	for i in v.size():
		cam.global_position = v[i][0]; cam.look_at(v[i][1]); cam.make_current()
		for n in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/v%d.jpg" % [arg.vistas, i], 0.93)
	print("VISTAS ", v.size())
