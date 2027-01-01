extends Node
## El Atlas, la Memoria, el diario, el códice y los viajes entre mundos.
##   godot --headless --fixed-fps 60 res://tests/universo/atlas.tscn        (-- --fotos=<carpeta>: las pantallas, con imagen)

var game: Node
var bien := 0
var mal := 0

func check(n: String, ok: bool, q := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + q)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var fotos := String(a.get("fotos", ""))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	if fotos != "": RenderingServer.render_loop_enabled = false        # (pide --fixed-fps 60)
	Settings.slow_motion = false
	# --- partida nueva: no se destripa nada
	check("Al empezar solo se conocen la Tierra y las Ruinas", Universo.conocidos() == ["tierra", "ruinas"], str(Universo.conocidos()))
	check("De lo escondido no sale ni el hueco", not "cascada" in Universo.regiones("ruinas") and not Universo.cuentas("ruinas").any(func(c: Array) -> bool: return "agua" in String(c[0]).to_lower() and "Detrás" in String(c[0])))
	check("El diario abre con el primer capítulo y nada más", Diario.entradas().size() == 1 and Diario.actual().titulo == "LA CAÍDA DE LA TARDE", str(Diario.entradas().map(func(e: Dictionary) -> String: return e.titulo)))
	check("El códice empieza vacío", Codice.secciones().is_empty() and Codice.piezas().is_empty())
	# --- desde el menú
	Atlas.abre(game)
	await get_tree().process_frame
	check("Se abre desde el menú y se cierra sin dejar nada parado", Atlas.abierto != null and not game.ui.visible)
	Atlas.abierto.haz("cierra")
	for i in 2: await get_tree().process_frame
	check("…y el menú vuelve", Atlas.abierto == null and game.ui.visible and not get_tree().paused)
	# --- la memoria
	Memoria.apunta("prueba"); Memoria.suma("ladron.atrapados"); Memoria.suma("ladron.atrapados")
	check("La memoria recuerda, cuenta y sabe desde cuándo", Memoria.sabe("prueba") and not Memoria.sabe("otra") and Memoria.cuantos("ladron.atrapados") == 2 and Memoria.desde("prueba") >= 0 and Memoria.desde("otra") == -1)
	check("Un sitio se apunta una sola vez", Memoria.pisa("x", "AQUÍ", Vector3.ONE) and not Memoria.pisa("x", "AQUÍ", Vector3.ZERO) and Memoria.sitios("x")["AQUÍ"] == [1.0, 1.0, 1.0])
	SaveData.records[Memoria.CLAVE] = {"hechos": "roto", "sitios": 3}
	check("Una partida estropeada no la tumba", Memoria.cuantos("prueba") == 0 and Memoria.sitios("x").is_empty() and Memoria.suma("ladron.atrapados") == 1)
	check("Lo del ladrón pasa al diario", Diario.entradas().any(func(e: Dictionary) -> bool: return e.id == "ladron" and e.hecha))
	# --- en las Ruinas
	SaveData.records[RuinasRun.CLAVE] = {"done": true, "palancas": [304, 314, 330]}
	var r := RuinasRun.entrar(game)
	for i in 30: await get_tree().physics_frame
	for q: Array in [RuinasExteriores.PUNTOS[1], RuinasExteriores.PUNTOS[2]]:
		game.player.global_position = q[1]; game.player.velocity = Vector3.ZERO
		for i in 40: await get_tree().physics_frame
	check("Los sitios con nombre se apuntan al pisarlos", Memoria.sitios("ruinas").has("PALACIO CAÍDO") and Memoria.sitios("ruinas").has("ANFITEATRO"), str(Memoria.sitios("ruinas").keys()))
	check("Y pasan al códice", Codice.secciones().size() == 1 and Codice.secciones()[0][0] == "LUGARES")
	for k: String in ["paso", "medidas", "colosos"]: Artefactos.lee(k)
	check("Un texto leído entra en el códice con lo que dice", Codice.documentos().size() == 3 and Codice.documentos()[0].texto != "" and Codice.documentos()[0].cita != "")
	r.hud._toque.pressed.emit()
	await get_tree().process_frame
	var at := Atlas.abierto
	check("Tocar el objetivo abre el diario y para la partida", at != null and at.pag == "diario" and get_tree().paused and not r.hud.visible)
	for p: Array in Atlas.PAG:                          # cada página se dibuja y sus zonas se pueden tocar con el dedo
		at.haz("pag" + String(p[0]))
		for i in 3: await get_tree().process_frame
		if fotos != "":
			await _foto(fotos, p[0])
	if fotos != "":
		at.haz("paguniverso"); at.haz("mundoruinas"); at.haz("mapa")
		for i in 30: await get_tree().process_frame
		await _foto(fotos, "mapa")
		at.haz("lugartemplo"); at._mira = Vector2(0.5, 0.3); at.haz("mas")
		for i in 50: await get_tree().process_frame
		await _foto(fotos, "mapa_cerca")
		SaveData.records[SaltoRun.REG] = {"done": true}
		SaveData.records[GoticRun.REG_G] = {"done": true}
		at.haz("cierra"); await get_tree().process_frame
		at = Atlas.abre(game); await get_tree().process_frame
		at.haz("mundohielo")
		await _foto(fotos, "universo4")
		get_tree().quit()
		return
	at.haz("paguniverso"); at.haz("mundoruinas"); at.haz("mapa")
	for i in 3: await get_tree().process_frame
	# de una vez o arrastrando (en pantallas cuadradas las fichas tapan más): a todos se llega
	var faltan: Array = []
	for k: String in Universo.MAPA.ruinas:
		var hay := false
		for c: Vector2 in [Vector2(0.5, 0.0), Universo.MAPA.ruinas[k].en, Vector2(1.0, 0.0)]:
			at._mira = c
			for i in 2: await get_tree().process_frame
			hay = hay or at._zonas.any(func(z: Array) -> bool: return z[1] == "lugar" + k)
		if not hay: faltan.append(k)
	at._mira = Vector2(0.5, 0.0)
	for i in 2: await get_tree().process_frame
	check("El mapa de las Ruinas llena la pantalla y enseña todos sus lugares", at._lam.visible and at._lam.size == at.size and faltan.is_empty(), "%s %s" % [at.size, faltan])
	check("Cada sitio del juego cae en su dibujo", at._a_mapa(Vector2(-83, -66)).distance_to(Universo.MAPA.ruinas.palacio.en) < 0.02 and at._a_mapa(Vector2(-58, -26)).distance_to(Universo.MAPA.ruinas.anfiteatro.en) < 0.02, str(at._a_mapa(Vector2(20, 0))))
	check("Solo está pisado lo que se ha pisado", Universo.pisado("ruinas", "palacio") and not Universo.pisado("ruinas", "foro") and not Universo.pisado("ruinas", "templo"))
	for i in 8: at.haz("mas")
	for i in 60: await get_tree().process_frame
	at._mira = Vector2(9, 9)
	for i in 3: await get_tree().process_frame
	var ven := at._ventana()
	check("Se acerca y nunca se sale del dibujo", at._zoom > 3.0 and at._mira.x + ven.x * 0.5 <= 1.001 and at._mira.y + ven.y * 0.5 <= 1.001, "%s %s" % [at._mira, ven])
	at.haz("vuelve")
	await get_tree().process_frame
	var u := at._u()
	var chicas: Array = at._zonas.filter(func(z: Array) -> bool: return minf((z[0] as Rect2).size.x, (z[0] as Rect2).size.y) < 38.0 * u)
	check("Todo lo que se toca cabe bajo un dedo", chicas.is_empty(), str(chicas))
	at.haz("cierra")
	for i in 3: await get_tree().process_frame
	check("Al cerrarlo la partida sigue como estaba", Atlas.abierto == null and not get_tree().paused and not game.paused and r.hud.visible and game.ui.visible)
	game.ui.open_map()
	await get_tree().process_frame
	check("En las Ruinas, el botón de mapa abre el Atlas", Atlas.abierto != null)
	if Atlas.abierto: Atlas.abierto.haz("cierra")
	await get_tree().process_frame
	check("No deja viajar adonde ya se está", Universo.pega("ruinas") != "" and not await Universo.viaja(game, "ruinas"))
	# --- ir y volver: lo que se deja se suelta entero
	var obj := []
	var mem := []
	var sueltos := []
	for v in 4:
		await Universo.viaja(game, "tierra")
		for i in 20: await get_tree().physics_frame
		var en_bcn := OriginsRun.active is BcnRun
		await Universo.viaja(game, "ruinas")
		for i in 20: await get_tree().physics_frame
		# se llega por el mirador; allí el mapa ya dice que se está en las Ruinas
		var por_mirador := OriginsRun.active is MiradorRun and Universo.pega("ruinas") != ""
		if por_mirador: game.player.global_position = (OriginsRun.active as MiradorRun).act.marca() + Vector3.DOWN * 1.2
		for i in 240:
			if OriginsRun.active is RuinasRun: break
			await get_tree().physics_frame
		for i in 20: await get_tree().physics_frame
		if v == 0: check("Al viajar a las Ruinas se llega por el mirador, y por la puerta se entra", por_mirador and OriginsRun.active is RuinasRun)
		obj.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		mem.append(int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
		sueltos.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
		if v == 0: check("Se viaja de las Ruinas a Barcelona y se vuelve", en_bcn and OriginsRun.active is RuinasRun and Memoria.cuantos("viaje.tierra") == 1)
	check("Cuatro idas y vueltas no dejan nada detrás", absi(obj[3] - obj[1]) <= 12 and mem[3] - mem[1] <= 12, "nodos %s · memoria %s MB" % [obj, mem])
	check("Ni van quedando piezas sueltas sin dueño", sueltos[3] - sueltos[1] <= 4, str(sueltos))
	print("bien, %d · mal, %d" % [bien, mal])
	get_tree().quit()

func _foto(a: String, n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/atlas_%s.png" % [a, n])
	RenderingServer.render_loop_enabled = false
