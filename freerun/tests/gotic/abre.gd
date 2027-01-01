extends Node
## Entra en El Gòtic abierto como misión y comprueba que se carga, que hay suelo y que se puede andar.   -- --out=<dir>
func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = false          # sin tarjeta gráfica: solo se dibuja la foto del final (pide --fixed-fps 60)
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run := GoticRun.entrar(game)
	var d := run.act as DimGotic
	var pl: PlayerController = game.player
	var p0 := pl.global_position
	game.router.scripted = func(i: InputIntent, _f: int) -> void: i.move = Vector2(0, 1); i.sprint = true
	for i in 60 * 14: await get_tree().physics_frame
	if run.pelicula.activa: run.pelicula.salta()
	for i in 60 * 10: await get_tree().physics_frame
	var bien := 0
	var mal := 0
	for q: Array in [["El barrio se carga por sectores", d.distrito.sectores.size() > 4, str(d.distrito.sectores.size())], ["Hay suelo: no se cae", pl.global_position.y > d.caida and run.falls == 0, str(pl.global_position)], ["Se puede andar por él", pl.global_position.distance_to(p0) > 8.0, "%.1f m" % pl.global_position.distance_to(p0)], ["Sebas viene", is_instance_valid(run.sebas), ""]]:
		print(("[OK]   " if q[1] else "[FAIL] ") + q[0] + "  " + q[2])
		if q[1]: bien += 1
		else: mal += 1
	# las apuestas: se cumplen al llegar a cada sitio, en cualquier orden (aquí se le lleva de un salto: lo que se prueba
	# es que la misión las cuenta, no el camino, que aún no lo recorre ningún piloto)
	game.router.scripted = func(i: InputIntent, _f: int) -> void: i.move = Vector2.ZERO
	var orden := [2, 0, 1]
	for k: int in orden:
		if k < d.objetivos.size():
			var o: Dictionary = d.objetivos[k]
			pl.global_position = (o.p as Vector3) + Vector3(2.0, 30.0, 2.0)
			pl.velocity = Vector3.ZERO
			for i in 60 * 6: await get_tree().physics_frame
	for q2: Array in [["Hay tres apuestas en sitios reales del barrio", d.objetivos.size() == 3, str(d.objetivos.map(func(x): return x.nombre))], ["Se cumplen en cualquier orden y la misión las cuenta", d.hechos == 3 and run.cumplidos == 3 and d.acto == 2, "%d hechas, acto %d" % [d.hechos, d.acto]]]:
		print(("[OK]   " if q2[1] else "[FAIL] ") + q2[0] + "  " + q2[2])
		if q2[1]: bien += 1
		else: mal += 1
	# un Precursor: al acercarse se posa en lo más alto de su sitio, y al tocarlo se coge
	var pq: Dictionary = d.precursores[0]
	pl.global_position = Vector3((pq.xz as Vector2).x + 6.0, pl.global_position.y + 40.0, (pq.xz as Vector2).y)
	pl.velocity = Vector3.ZERO
	for i in 60 * 5: await get_tree().physics_frame
	var puesto: bool = pq.puesto
	if puesto and not pq.cogido:
		pl.global_position = (pq.nodo as Node3D).position + Vector3(0, 0.3, 0)
		pl.velocity = Vector3.ZERO
		for i in 30: await get_tree().physics_frame
	print(("[OK]   " if puesto and d.cogidos >= 1 and run.secretos >= 1 else "[FAIL] ") + "Los Precursores se posan al acercarse y se cogen  %d de %d" % [d.cogidos, d.precursores.size()])
	if puesto and d.cogidos >= 1: bien += 1
	else: mal += 1
	# la caseta de obra: cerrada con tablas junto a la grúa; al romperlas, el Precursor de dentro se coge
	var antes: int = d.cogidos
	var c_ok := false
	var c_nota := "no ha cabido cerca de la grúa"
	if d.caseta != null:
		var dentro: Dictionary = d.precursores[d.precursores.size() - 1]
		var pn := (dentro.nodo as Node3D).position
		var fuera := d.caseta.global_position + (d.caseta.global_position - pn).normalized() * 3.0
		pl.global_position = Vector3(fuera.x, d.caseta.global_position.y + 0.2, fuera.z)
		pl.velocity = Vector3.ZERO
		for i in 40: await get_tree().physics_frame
		var cerrada: bool = not d.caseta.esta_rota and d.cogidos == antes
		var hacia := (pn - d.caseta.global_position)
		hacia.y = 0.0
		d.caseta.rompe(hacia.normalized(), d.caseta.global_position + Vector3.UP * 1.2, 6.0)
		pl.global_position = pn + Vector3(0, -0.9, 0)
		pl.velocity = Vector3.ZERO
		for i in 40: await get_tree().physics_frame
		c_ok = cerrada and d.caseta.esta_rota and d.cogidos == antes + 1
		c_nota = "cerrada al llegar: %s, rota: %s, Precursores %d → %d, a %.1f m de la grúa" % [cerrada, d.caseta.esta_rota, antes, d.cogidos, Vector2(d.caseta.global_position.x - d.torre.x, d.caseta.global_position.z - d.torre.z).length()]
	print(("[OK]   " if c_ok else "[FAIL] ") + "La caseta de obra está cerrada con tablas y, rotas, se coge el Precursor de dentro  " + c_nota)
	if c_ok: bien += 1
	else: mal += 1
	# la grúa: sobre el brazo, mientras gira, quien juega va con él y no se cae
	pl.global_position = d.brazo.to_global(Vector3(0, 0.15, -14.0))
	pl.velocity = Vector3.ZERO
	var giro0 := d.brazo.rotation.y
	var giro := 0.0                                   # lo más que se ha apartado (va y vuelve: no vale mirar solo el final)
	for i in 60 * 5:
		await get_tree().physics_frame
		giro = maxf(giro, absf(d.brazo.rotation.y - giro0))
	var lb := d.brazo.to_local(pl.global_position)
	var g_ok := absf(lb.x) < 0.9 and absf(lb.y) < 0.6 and giro > 0.05
	print(("[OK]   " if g_ok else "[FAIL] ") + "El brazo de la grúa gira y se lleva a quien corre por él  giró %.2f rad, a %.2f m del eje" % [giro, absf(lb.x)])
	if g_ok: bien += 1
	else: mal += 1
	# los miradores: se buscan tejados altos por todo el barrio; en uno, se toca el dron y sale la escena con el mortal
	var hay := 0
	var uno: Dictionary = {}
	for m: Dictionary in d.miradores:
		pl.global_position = Vector3((m.xz as Vector2).x + 4.0, d.llegada.y + 60.0, (m.xz as Vector2).y)
		pl.velocity = Vector3.ZERO
		for i in 20: await get_tree().physics_frame
		if m.puesto:
			hay += 1
			if uno.is_empty(): uno = m
	var aire := false
	if not uno.is_empty():
		pl.global_position = (uno.nodo as Node3D).position + Vector3(0.6, -1.3, 0.6)
		pl.velocity = Vector3.ZERO
		var tm := 0
		while (not run.pelicula.rodadas.has("mirador") or run.pelicula.activa) and tm < 60 * 40:
			tm += 1
			aire = aire or (run.pelicula.activa and pl.state == PlayerController.State.AIR)
			await get_tree().physics_frame
	var m_ok: bool = hay >= 8 and run.pelicula.rodadas.get("mirador", 0) == 3 and not run.pelicula.activa and aire
	print(("[OK]   " if m_ok else "[FAIL] ") + "Hay miradores con dron en tejados altos y al tocar uno sale la escena, con salto  %d miradores de %d candidatos, en el aire: %s" % [hay, d.miradores.size(), aire])
	if m_ok: bien += 1
	else: mal += 1
	# el resto de la misión, de un salto a cada sitio: arriba del andamio, el cráter y de vuelta a casa
	var va := func(q: Vector3) -> void:
		pl.global_position = q
		pl.velocity = Vector3.ZERO
	va.call(Vector3(d.torre.x - 1.2, d.alto_torre + 1.0, d.torre.z - 1.2))
	for i in 60 * 3: await get_tree().physics_frame
	var en3 := d.acto >= 3
	var tope := 0
	while run.pelicula.activa and tope < 60 * 200:
		tope += 1
		await get_tree().physics_frame
	var noche := BcnDistrito.noche and d.acto == 4
	va.call(d.crater + Vector3(2.0, 1.5, 2.0))          # a pie de plaza
	tope = 0
	while d.acto < 6 and tope < 60 * 200:
		tope += 1
		await get_tree().physics_frame
	var en6 := d.acto == 6
	va.call(d.casa + Vector3(1.0, 1.0, 1.0))
	tope = 0
	while not run._hecho and tope < 60 * 120:
		tope += 1
		await get_tree().physics_frame
	for q3: Array in [["Arriba del andamio empieza la escena de la antena", en3, "acto %d" % d.acto], ["Tras la escena cae el meteorito y se hace de noche", noche, ""], ["En el cráter se encuentra el cubo y empieza la huida", en6, ""], ["Al llegar a casa la misión se completa y se guarda", run._hecho and bool(SaltoRun.hecho_de(GoticRun.REG_G).get("done", false)), str(run.pelicula.rodadas)]]:
		print(("[OK]   " if q3[1] else "[FAIL] ") + q3[0] + "  " + q3[2])
		if q3[1]: bien += 1
		else: mal += 1
	print("SITIOS ", d.sitios.size(), " ", JSON.stringify(d.sitios).substr(0, 1500))
	print("LLEGADA ", d.llegada)
	# hecho el capítulo, la ciudad queda libre: su gente, sus sucesos y el capítulo 2 esperando bajo la luz
	tope = 0
	while d.eventos == null and tope < 60 * 30:
		tope += 1
		await get_tree().physics_frame
	var ev: EventosCiudad = d.eventos
	var cap: CapitulosCiudad = ev.capitulos if ev else null
	var libre: bool = d.acto == 8 and ev != null and is_instance_valid(ev.turistas) and cap != null and int(cap.cap.n) == 2 and not run.pelicula.activa and run._mc.is_empty() and OriginsRun.active == run
	print(("[OK]   " if libre else "[FAIL] ") + "Hecho el capítulo no se sale: ciudad libre, con su gente y el capítulo 2 esperando  acto %d" % d.acto)
	if libre: bien += 1
	else: mal += 1
	if cap != null:
		# recién llegado a casa la marca está delante: no pregunta hasta que uno se ha alejado y vuelve
		for i in 90: await get_tree().physics_frame
		var callada: bool = not cap.preguntando and ev._preg.is_empty()
		va.call(cap.sitio + Vector3(16.0, 1.0, 0.0))
		for i in 30: await get_tree().physics_frame
		va.call(cap.sitio + Vector3(0.6, 0.6, 0.0))
		for i in 60: await get_tree().physics_frame
		var pregunta: bool = cap.preguntando and String(ev._preg.get("titulo", "")).begins_with("CAPÍTULO 2")
		ev.responde(false)
		for i in 20: await get_tree().physics_frame
		var no: bool = OriginsRun.active == run and ev._preg.is_empty()
		va.call(cap.sitio + Vector3(16.0, 1.0, 0.0))
		for i in 60 * 13: await get_tree().physics_frame      # tras un «no», deja un rato en paz
		va.call(cap.sitio + Vector3(0.6, 0.6, 0.0))
		for i in 60: await get_tree().physics_frame
		var otra: bool = cap.preguntando
		ev.responde(true)
		for i in 240: await get_tree().physics_frame
		var r2 := OriginsRun.active
		var empieza: bool = r2 != run and r2 is SaltoRun and (r2 as SaltoRun)._nombre() == "EL SALTO ENTRE UNIVERSOS"
		for q4: Array in [["La marca del capítulo no pregunta hasta que uno se aleja y vuelve", callada], ["Al llegar a la luz pregunta si empezar el capítulo 2", pregunta], ["Diciendo que no, se sigue en la ciudad", no and otra], ["Diciendo que sí, empieza «El salto entre universos»", empieza]]:
			print(("[OK]   " if q4[1] else "[FAIL] ") + q4[0])
			if q4[1]: bien += 1
			else: mal += 1
	else:
		print("[FAIL] Las 4 comprobaciones del capítulo 2 no se han podido hacer: no ha aparecido")
		mal += 4
	BcnDistrito.noche = false
	if a.has("out"):
		RenderingServer.render_loop_enabled = true
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(String(a.out) + "/gotic.jpg", 0.9)
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)
