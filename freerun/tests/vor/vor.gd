extends Node
## VOR · la zona de pruebas entera, abierta desde Ajustes → DESARROLLO dentro del juego real.
##   godot --headless --fixed-fps 60 --path . res://tests/vor/vor.tscn [-- --fotos=<dir>]
var bien := 0
var mal := 0

func ok(c: bool, t: String, d := "") -> void:
	bien += int(c)
	mal += int(not c)
	print("[%s] %s%s" % ["OK" if c else "FAIL", t, "" if c else "  → " + d])

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _foto(dir: String, n: String) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(dir + "/" + n + ".jpg", 0.9)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="):
			dir = a.trim_prefix("--fotos=")
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(6)
	var ks := game.ui.settings_panel as KitSettings
	ks.open()
	ks.tab = KitSettings.TABS.find("DESARROLLO")
	ok(ks.tab >= 0, "Ajustes tiene la pestaña DESARROLLO")
	ks.rows = ks._rows_for(ks.tab)
	ks._layout()
	ks.queue_redraw()
	await frames(3)
	await _foto(dir, "ajustes")
	ok(ks.tab_rects.size() == KitSettings.TABS.size(), "hay un botón por pestaña", str(ks.tab_rects.size()))
	ok(ks.tab_rects[-1].end.x <= ks.panel.end.x, "las pestañas caben en el panel")
	ok(ks._rows_for(3).size() > 3 and String(ks._rows_for(3)[-1][1]) == "Editar controles", "CONTROLES sigue igual")
	ok(ks.rows.size() == 1 and String(ks.rows[0][1]).begins_with("VOR"), "la fila de VOR está")
	var pausa := get_tree().paused
	var guardado := var_to_str(SaveData.records)
	(ks.rows[0][3] as Callable).call()
	await frames(3)
	var p: VorPrueba = null
	for n in get_tree().root.get_children():
		if n is VorPrueba:
			p = n
	ok(p != null, "se abre la cámara de manifestación")
	if p == null:
		_fin()
		return
	ok(get_tree().paused, "el juego queda detenido detrás")
	ok(p._vp.own_world_3d, "VOR vive en su propio mundo")
	var v := p.cosmos.vor
	for i in VorPrueba.VISTAS.size():
		p.pon_vista(i, true)
		await frames(40 if i == 0 else 8)
		ok(p.cam.global_position.is_finite() and p.cam.global_position.distance_to(p._mira) > 1.0, "vista " + String(VorPrueba.VISTAS[i][0]))
		await _foto(dir, "vista_%d" % i)
	var d0 := p.cam.global_position.distance_to(p._mira)
	p.acerca(0.5)
	await frames(60)
	ok(p.cam.global_position.distance_to(p._mira) < d0 * 0.7, "el zoom acerca")
	var y0 := p.cam.global_position.y
	p.alza += 30.0
	await frames(60)
	ok(p.cam.global_position.y > y0 + 200.0, "se cambia de altura")
	var x0 := p.cam.global_position
	p._mueve(Vector2(0.3, 0))
	await frames(60)
	ok(p.cam.global_position.distance_to(x0) > 500.0, "gira alrededor")
	# manifestación: de vacío a cuerpo entero, sin saltos
	p.pon_vista(0, true)
	p.reproduce_aparicion()
	await frames(5)
	ok(v.t_aparece >= 0.0, "empieza la manifestación")
	var avisado := [false]
	v.manifestado.connect(func(): avisado[0] = true)
	Engine.time_scale = 6.0
	var i := 0
	while v.t_aparece >= 0.0 and i < 2000:
		await frames(1)
		i += 1
	ok(avisado[0], "la manifestación termina y avisa")
	var a0 := v.palma("der")
	p.reproduce_gesto()
	var lejos := 0.0
	i = 0
	while v.t_gesto >= 0.0 and i < 2000:
		await frames(1)
		lejos = maxf(lejos, v.palma("der").distance_to(a0))
		i += 1
	Engine.time_scale = 1.0
	ok(lejos > 300.0, "la mano recorre cientos de metros", "%.0f m" % lejos)
	var alto := v.global_transform.basis.get_scale().y * 107.0
	ok(alto > 5000.0, "mide más de 5 km", "%.0f m" % alto)
	p.cerrar()
	await frames(3)
	ok(get_tree().paused == pausa and not get_viewport().disable_3d, "al salir todo queda como estaba")
	ok(not is_instance_valid(p), "no queda nada en memoria")
	ok(var_to_str(SaveData.records) == guardado, "no toca el progreso")
	_fin()

func _fin() -> void:
	print("VOR: %d/%d" % [bien, bien + mal])
	get_tree().quit(1 if mal else 0)
