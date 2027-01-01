extends Node
## LA GENTE Y LOS SUCESOS DE LA CIUDAD (Barcelona de Origins): los turistas que hacen fotos y dan propina por los
## mortales, y la secundaria «atrapar al ladrón» (grito, aceptar o denegar, persecución, combate y premio).
##   godot --headless --fixed-fps 60 res://tests/eventos/ciudad.tscn        (… -- --fotos=<carpeta> con pantalla)
var game
var _ok := 0
var _mal := 0

func check(que: String, bien: bool, nota := "") -> void:
	if bien: _ok += 1
	else: _mal += 1
	print(("[OK]   " if bien else "[FAIL] ") + que + ("  " + nota if nota != "" else ""))

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var fotos := String(a.get("fotos", ""))
	var desde := int(a.get("desde", 0))
	var hasta := int(a.get("hasta", 99999))
	var video := String(a.get("video", ""))          # graba la pelea con el ladrón, fotograma a fotograma (con --solo=ladron va directo)
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	if video != "": Settings.force_touch_ui = true
	if fotos != "" or video != "":
		RenderingServer.render_loop_enabled = false      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
	var ojo := Camera3D.new()
	add_child(ojo)
	var foto := func(nombre: String, de: Variant = null, a_que: Variant = null) -> void:
		if fotos == "": return
		var antes := get_viewport().get_camera_3d()
		if de != null:
			ojo.look_at_from_position(de, a_que, Vector3.UP)
			ojo.fov = 52.0
			ojo.make_current()
		RenderingServer.render_loop_enabled = true
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [fotos, nombre], 0.9)
		RenderingServer.render_loop_enabled = false
		if de != null and antes != null: antes.make_current()
	var run := BcnRun.entrar(game)
	var pl: PlayerController = game.player
	Settings.slow_motion = false
	for i in 60 * 12: await get_tree().physics_frame
	var ev := EventosCiudad.monta(run, run.distrito)
	check("La ciudad de Origins tiene su gente", ev != null and ev.turistas != null and ev.turistas.sitios.size() >= 6, "%d sitios turísticos" % (ev.turistas.sitios.size() if ev != null else 0))
	if ev == null:
		get_tree().quit(1)
		return
	var al_suelo := func(x: float, y: float, z: float) -> void:      # reaparece ahí, de pie (un simple cambio de sitio lo dejaría colgado de lo que tuviera cogido)
		pl.set_spawn(Transform3D(Basis(), Vector3(x, y + 0.4, z)), Vector3.FORWARD)
		pl.respawn()
	if a.has("solo"): ev.azar.seed = 5                # siempre la misma pelea: así se puede grabar por trozos
	# --- TURISTAS
	var solo: bool = a.has("solo")
	var st: Dictionary = ev.turistas.sitios[0]
	var plaza: Vector3 = st.p                         # ya es la plaza donde se ponen
	al_suelo.call(plaza.x + 5.0, plaza.y + 1.0, plaza.z + 2.0)
	var tope := 0
	while ev.turistas.grupo.is_empty() and tope < 60 * 20 and not solo:
		tope += 1
		await get_tree().physics_frame
	for i in (60 * 3 if not solo else 1): await get_tree().physics_frame
	var hay := ev.turistas.grupo.size()
	check("En un sitio turístico aparece un grupo de turistas con cámara", hay == 3, "%d en «%s», a %.0f m" % [hay, st.nombre, ev.turistas.centro().distance_to(pl.global_position) if hay > 0 else -1.0])
	if hay > 0:
		var c := ev.turistas.centro()
		check("Están en la calle, no en un tejado", absf(c.y - plaza.y) < 1.8, "a %.1f m de la cota de la plaza" % absf(c.y - plaza.y))
		pl.global_position = c + Vector3(4.5, 0.4, 0.0)
		pl.velocity = Vector3.ZERO
		for i in 40: await get_tree().physics_frame
		var m0: int = SaveData.coins
		var truco := {"quality": "clean", "trick": {"name": "mortal"}, "hard": false}
		ev.turistas._ha_caido({"quality": "clean", "trick": {}, "hard": false})
		check("Un salto sin truco no les llama la atención", ev.turistas.fotos == 0)
		ev.turistas._ha_caido(truco)
		for i in 20: await get_tree().process_frame
		await foto.call("turistas_foto", pl.global_position + Vector3(2.5, 1.7, 3.5), ev.turistas.centro() + Vector3.UP * 1.2)
		check("Con un mortal cerca, te sacan fotos (aún sin dinero)", ev.turistas.fotos == 1 and SaveData.coins == m0, "fotos %d, monedas +%d" % [ev.turistas.fotos, SaveData.coins - m0])
		ev.turistas._ha_caido(truco)
		ev.turistas._ha_caido(truco)
		check("Si sigues, te dan dinero", SaveData.coins - m0 == Turistas.PROPINA * 2, "+%d" % (SaveData.coins - m0))
		ev.turistas._ha_caido(truco)
		ev.turistas._ha_caido(truco)
		for i in 30: await get_tree().process_frame
		await foto.call("turistas_super", pl.global_position + Vector3(2.5, 1.7, 3.5), ev.turistas.centro() + Vector3.UP * 1.2)
		check("Con un súper combo te dan mucho más y lo celebran", SaveData.coins - m0 == Turistas.PROPINA * 3 + Turistas.SUPER, "+%d en total con 5 seguidos" % (SaveData.coins - m0))
		var m1: int = SaveData.coins
		ev.turistas._ha_caido({"quality": "crash", "trick": {"name": "mortal"}, "hard": true})
		check("Si te caes, se corta la racha y no pagan", ev.turistas.racha == 0 and SaveData.coins == m1)
		check("Escuchan al atleta de verdad (sus caídas y sus combos)", pl.landed.is_connected(ev.turistas._ha_caido) and game.combo.combo_banked.is_connected(ev.turistas._combo))
	else:
		for falta in 7:
			check("Comprobación de turistas %d de 7, sin hacer: no hay grupo" % (falta + 1), false)
	# --- EL LADRÓN
	var ruta: Array = run.distrito.man.ruta
	var rp: Array = ruta[120]
	al_suelo.call(float(rp[0]), float(rp[1]), float(rp[2]))
	for i in 60 * 7: await get_tree().physics_frame
	var m2: int = SaveData.coins
	var ok_robo := ev.roba("bolso")
	check("Hay un robo en la calle, cerca", ok_robo and is_instance_valid(ev.ladron) and ev.ladron.distancia() > 6.0 and ev.ladron.distancia() < 30.0, "a %.0f m · atleta en %s (%s), el punto de la ruta en %s · ladrón pendiente: %s" % [ev.ladron.distancia() if is_instance_valid(ev.ladron) else -1.0, pl.global_position, PlayerController.STATE_NAMES[pl.state], rp, is_instance_valid(ev.ladron)])
	if ok_robo:
		var l := ev.ladron
		check("Alguien grita y sale la secundaria con aceptar o denegar", not ev._preg.is_empty() and l.estado == "pregunta" and l.victima._rotulo.visible, "«%s»" % l.victima._rotulo.text)
		for i in 20: await get_tree().process_frame
		await foto.call("ladron_pregunta")
		await foto.call("ladron_grito", l.victima.global_position + (pl.global_position - l.victima.global_position).normalized() * 3.2 + Vector3.UP * 1.6, l.victima.global_position.lerp(l.ladron.global_position, 0.4) + Vector3.UP * 1.2)
		var d0 := l.distancia()
		for i in 60 * 2: await get_tree().physics_frame
		check("El ladrón huye corriendo por la calle", l.distancia() > d0 + 5.0 and l.ladron.velocidad() > 4.0, "de %.0f a %.0f m en 2 s" % [d0, l.distancia()])
		ev.responde(true)
		check("Al aceptar empieza la persecución", l.estado == "persigue" and ev._preg.is_empty())
		for i in 30: await get_tree().process_frame
		await foto.call("ladron_persecucion", l.ladron.global_position + Vector3(2.6, 1.5, 2.6), l.ladron.global_position + Vector3.UP * 1.1)
		# lo alcanzas
		pl.global_position = l.ladron.global_position - Vector3(0.9, -0.1, 0.0)
		pl.velocity = Vector3.ZERO
		var t2 := 0
		while not is_instance_valid(CombateLibre.activo) and t2 < 120:
			t2 += 1
			await get_tree().physics_frame
		var c := CombateLibre.activo
		check("Al alcanzarlo empieza el combate libre a espada contra él", c != null and l.estado == "pelea" and ev.rival.visible and ev.rival.nombre == "LADRÓN" and c.ellos.size() == 1)
		if c != null:
			for i in 40: await get_tree().process_frame
			check("Con la cámara del juego, los botones de atacar y esquivar, y sin fusión (aún no descubierta)", get_viewport().get_camera_3d() == game.camera.cam and c.botones.visto > 0.9 and not c.botones.con_fusion and not c.pide("fusion"))
			await foto.call("ladron_combate")
			# se pelea de verdad: palanca hacia él, atacar seguido, y parar cuando avisa
			var mando_antes: Callable = game.router.scripted
			var tec := {}
			var aparta := [70, 0]
			var ult := [0]
			c.tecnica.connect(func(n: String) -> void: tec[n] = true)
			game.router.scripted = func(i: InputIntent, _f: int) -> void:
				i.move = Vector2.ZERO
				if is_instance_valid(c) and c.vivos() > 0:
					var d := c._hacia(pl.global_position, c.ellos[0].l.sitio())
					var lj := c._lejos(c._pos(), c.ellos[0].l.sitio())
					if (aparta[0] > 0 or c.ellos[0].estado in ["tumbado", "levanta"]) and lj < 5.0: d = -d                             # se aparta un poco para volver a entrar lanzado
					elif lj > 2.7 and lj <= 7.0 and aparta[1] % 2 == 1: d = d.cross(Vector3.UP)      # una vez recto, otra en zigzag
					elif lj <= 7.0: return
					i.move = Vector2(d.dot(Vector3(cos(pl.camera_yaw), 0, -sin(pl.camera_yaw))), d.dot(Vector3(-sin(pl.camera_yaw), 0, -cos(pl.camera_yaw))))
			var t3 := 0.0
			var n3 := 0
			while is_instance_valid(c) and c.estado != "fin" and t3 < 90.0:
				if video != "" and n3 >= desde and n3 <= hasta:
					RenderingServer.render_loop_enabled = true
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [video, n3], 0.93)
					RenderingServer.render_loop_enabled = false
				else: await get_tree().process_frame
				n3 += 1
				t3 += get_process_delta_time() / maxf(Engine.time_scale, 0.05)
				if not is_instance_valid(c): break
				var q = c._ataca
				if q != null and q.estado == "ataca" and not q.dado and q.aviso < 0.35 and c.estado == "libre": c.pide("esquivar")
				elif c._contra > 0.0: c.pide("atacar")
				elif aparta[0] > 0 or c.vivos() > 0 and c.ellos[0].estado in ["tumbado", "levanta"]: aparta[0] = maxi(aparta[0] - 1, 0)
				elif c._id == "remate" and c.estado == "ataca": pass      # tras el remate no se aporrea el botón: se deja respirar
				elif n3 % 10 == 0 and c.vivos() > 0 and q == null: c.pide("atacar")
				if c._id == "remate" and c.estado == "libre" and ult[0] != c._sello:
					ult[0] = c._sello; aparta[0] = 60; aparta[1] += 1
				if n3 == 150: await foto.call("ladron_combate_2")
			game.router.scripted = mando_antes
			for i in 60: await get_tree().process_frame
			check("Derrotado, la secundaria se completa y da su premio", ev.resultados == ["atrapado"] and SaveData.coins - m2 == int(Ladron.CASOS.bolso.premio), "%s, +%d monedas, en %.0f s, técnicas %s" % [ev.resultados, SaveData.coins - m2, t3, tec.keys()])
			check("Después se sigue corriendo como siempre", CombateLibre.activo == null and get_viewport().get_camera_3d() == game.camera.cam and game.ui.hud.visible and Engine.time_scale == 1.0 and game.get_node_or_null("Espada") == null)
	if solo:
		print("%d bien, %d mal" % [_ok, _mal])
		get_tree().quit()
		return
	for i in 60 * 7: await get_tree().physics_frame
	# --- otra vez: es distinto, y se puede denegar
	rp = ruta[300]
	al_suelo.call(float(rp[0]), float(rp[1]), float(rp[2]))
	for i in 60 * 7: await get_tree().physics_frame
	var m3: int = SaveData.coins
	var otro := ev.roba()
	check("El siguiente robo es distinto del anterior", otro and ev.ultimo_caso != "bolso", ev.ultimo_caso)
	if otro:
		ev.responde(false)
		for i in 30: await get_tree().physics_frame
		check("Si se deniega, no hay persecución ni combate ni premio", ev.resultados.back() == "denegada" and CombateLibre.activo == null and SaveData.coins == m3)
	for i in 60 * 15: await get_tree().physics_frame
	# --- si se le deja ir, se escapa
	rp = ruta[mini(450, ruta.size() - 20)]
	al_suelo.call(float(rp[0]), float(rp[1]), float(rp[2]))
	for i in 60 * 7: await get_tree().physics_frame
	if ev.roba("tienda"):
		ev.responde(true)
		pl.global_position += Vector3(150.0, 60.0, 0.0)
		for i in 60 * 2: await get_tree().physics_frame
		check("Si se le deja demasiada ventaja, se escapa", ev.resultados.back() == "escapado", str(ev.resultados))
	else:
		check("Si se le deja demasiada ventaja, se escapa", false, "no hubo robo")
	print("%d bien, %d mal" % [_ok, _mal])
	get_tree().quit(0 if _mal == 0 else 1)
