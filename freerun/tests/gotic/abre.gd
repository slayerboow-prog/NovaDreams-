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
	# un encargo entero: ir al vecino, recoger lo que pide y volver
	var en: Dictionary = d.encargos[0]
	var ec: Vector2 = en.sitio
	var lleva := func(q: Vector3) -> void:
		pl.global_position = q
		pl.velocity = Vector3.ZERO
	lleva.call(Vector3(ec.x + 5.0, pl.global_position.y + 40.0, ec.y))
	for i in 60 * 5: await get_tree().physics_frame
	if en.nodo != null:
		lleva.call((en.nodo as Node3D).position + Vector3(0, 0.3, 0))
		for i in 30: await get_tree().physics_frame
		for k: Dictionary in en.cosas:
			lleva.call(Vector3((k.xz as Vector2).x + 5.0, pl.global_position.y + 40.0, (k.xz as Vector2).y))
			for i in 60 * 5: await get_tree().physics_frame
			if k.nodo != null and not k.cogida:
				lleva.call((k.nodo as Node3D).position + Vector3(0, 0.3, 0))
				for i in 30: await get_tree().physics_frame
		lleva.call((en.nodo as Node3D).position + Vector3(0, 0.3, 0))
		for i in 40: await get_tree().physics_frame
	var e_ok: bool = int(en.estado) == 2 and d.encargos_hechos == 1
	print(("[OK]   " if e_ok else "[FAIL] ") + "Un encargo de vecino se pide, se cumple y se entrega  %s: estado %d, %d de %d cosas" % [en.nombre, en.estado, en.llevas, (en.cosas as Array).size()])
	if e_ok: bien += 1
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
	va.call(d.crater + Vector3(2.0, 30.0, 2.0))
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
	BcnDistrito.noche = false
	print("SITIOS ", d.sitios.size(), " ", JSON.stringify(d.sitios).substr(0, 1500))
	print("LLEGADA ", d.llegada)
	if a.has("out"):
		RenderingServer.render_loop_enabled = true
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(String(a.out) + "/gotic.jpg", 0.9)
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)
