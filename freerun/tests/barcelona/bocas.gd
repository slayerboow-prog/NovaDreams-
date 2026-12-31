extends Node
## La vuelta a todos los barrios en metro: andar hasta la boca, que salga el plano, elegir, y aparecer delante de la boca de allí.
##   -- [--movil] [--fotos=carpeta]
var ok := 0
var n := 0
var game
var p: PlayerController
var _anda := false

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("BOCAS [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func foto(f: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(f)
	RenderingServer.render_loop_enabled = false

func entra(r: BcnRun, i: int) -> void:
	var b := r.bocas.bocas[i]
	r.bocas.fuera(i)
	for k in 20: await get_tree().physics_frame
	p.set_spawn(Transform3D(Basis(Vector3.UP, b.rotation.y), b.global_transform * Vector3(0, 0.15, 2.6)), -b.global_basis.z)
	p.respawn()
	_anda = true
	for k in 240:
		if r.bocas.plano: break
		p.camera_yaw = b.rotation.y
		await get_tree().physics_frame
	_anda = false

func _ready() -> void:
	var fo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fotos="): fo = a.substr(8)
	SaveData.reset_progress_for_tests()
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.render_loop_enabled = false          # solo se dibujan las fotos (con --fixed-fps)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	for k in 5: await get_tree().process_frame
	if "--movil" in OS.get_cmdline_user_args():
		Settings._mobile = 1
		Settings.graphics_preset = 0
	p = game.player
	Settings.parkour_auto = false
	var r := BcnRun.entrar(game, "")
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _f: int): i.move = Vector2(0, 0.6) if _anda else Vector2.ZERO
	check("aviso al llegar", r.bocas.bocas.size() == 2)
	r.bocas.anuncia()
	if fo != "":
		for z in 2:
			var b := r.bocas.bocas[z]
			r.distrito.reparte(b.global_position, true)
			var cam := Camera3D.new(); cam.fov = 65; cam.far = 600; add_child(cam); cam.make_current()
			cam.look_at_from_position(b.global_transform * Vector3(-3.4, 2.0, 7.0), b.global_transform * Vector3(0, 1.5, -0.8))
			await foto(fo + "/boca%d.png" % z)
			cam.queue_free()
		game.camera.cam.make_current()
	# volver sin elegir: a la calle, y no se abre otra vez solo
	await entra(r, 0)
	check("al entrar sale el plano y el juego se para", r.bocas.plano != null and get_tree().paused)
	if fo != "" and r.bocas.plano:
		for k in 20: await get_tree().process_frame
		await foto(fo + "/plano.png")
	for k in 20: await get_tree().process_frame
	(r.bocas.plano._botones[-1] as Button).pressed.emit()
	for k in 60: await get_tree().physics_frame
	check("volver: en la calle, sin plano y jugando", r.bocas.plano == null and not get_tree().paused and r.bocas.dentro(p.global_position) < 0 and p.is_on_floor())
	var l := BcnTapiados.BARRIOS
	var desde := 0                               # --desde=N --hasta=M: la vuelta en tramos, para probarlos a la vez
	var hasta := l.size()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--desde="): desde = int(a.substr(8))
		if a.begins_with("--hasta="): hasta = int(a.substr(8))
	if desde > 0:
		r = BcnRun.entrar(game, l[desde])
		game.camera.set_process(false)
	for i in range(desde, hasta):
		var va: String = l[(i + 1) % l.size()]
		await entra(r, 1)                    # la segunda boca: entrar y volver
		check("%s: la boca lejana también abre" % BcnBocas.NOMBRES[l[i]], r.bocas.plano != null)
		if r.bocas.plano:
			for k in 20: await get_tree().process_frame
			r.bocas.plano.cierra()
			for k in 30: await get_tree().physics_frame
		await entra(r, 0)
		var pl := r.bocas.plano
		if pl == null:
			check("de «%s» sale el plano" % l[i], false, str(r.bocas.bocas[0].to_local(p.global_position)))
			break
		for k in 20: await get_tree().process_frame
		var bt: Button = pl._botones.filter(func(q): return q.has_meta("barrio") and q.get_meta("barrio") == va)[0]
		var aqui: Button = pl._botones.filter(func(q): return q.has_meta("barrio") and q.get_meta("barrio") == l[i])[0]
		var quieto := aqui.disabled and not bt.disabled
		bt.pressed.emit()
		for k in 4: await get_tree().process_frame
		while is_instance_valid(BcnCarga.viva): await get_tree().process_frame
		for k in 90: await get_tree().physics_frame
		r = OriginsRun.active
		var q := r.bocas.bocas[0].to_local(p.global_position)
		check("%s -> %s" % [BcnBocas.NOMBRES[l[i]], BcnBocas.NOMBRES[va]], quieto and BcnDistrito.lugar == BcnDistrito.DIR + (va + "/" if va != "" else "") and q.length() < 3.5 and q.z > 0.3 and p.is_on_floor() and not get_tree().paused and game.router.enabled and r.bocas.plano == null, "en la boca %s" % str(q.snappedf(0.1)))
	print("BOCAS %d/%d" % [ok, n])
	get_tree().quit(0 if ok == n else 1)
