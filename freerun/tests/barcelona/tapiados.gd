extends Node
## Cámaras tapiadas de un barrio, jugadas: corriendo no se pasa; con mortal y patada se rompe, se entra y se coge la pieza; al volver a
## entrar en el barrio siguen abiertas. Usar datos limpios (XDG_DATA_HOME).   -- --lugar=rambla [--movil] [--fotos=carpeta]
var game
var p: PlayerController
var _f := 0
var _sc := Callable()
var ok := 0
var n := 0

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("TAPIADAS [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func _drive(i: InputIntent, _fr: int) -> void:
	if _sc.is_valid(): _sc.call(i, _f)
	_f += 1

func corre(r: BcnRun, i: int, jf: int, seg: int) -> Vector3:
	var c: Node3D = r.tapiados.paredes[i].get_parent()
	var o := c.global_transform * Vector3(0, 0.15, 7.0)
	r.distrito.reparte(o, true)
	p.set_spawn(Transform3D(Basis(Vector3.UP, c.rotation.y), o), -c.global_basis.z)
	p.respawn()
	p.camera_yaw = c.rotation.y
	for k in 25: await get_tree().physics_frame
	_f = 0
	_sc = func(e: InputIntent, f: int):
		e.move = Vector2(0, 1)
		e.jump_pressed = f == jf
		e.jump_held = jf >= 0 and f >= jf and f < jf + 30
		e.flick = Vector2(0, 1) if (jf >= 0 and f == jf + 2) else Vector2.ZERO
	for k in seg:
		await get_tree().physics_frame
		p.camera_yaw = c.rotation.y
	_sc = Callable()
	return c.to_local(p.global_position)

func foto(r: BcnRun, i: int, dentro: bool, f: String) -> void:
	var c: Node3D = r.tapiados.paredes[i].get_parent()
	var cam := Camera3D.new()
	cam.fov = 65
	cam.far = 700
	add_child(cam)
	cam.make_current()
	if dentro: cam.look_at_from_position(c.global_transform * Vector3(-1.0, 1.9, 1.6), c.global_transform * Vector3(0.6, 1.2, -3.6))
	else: cam.look_at_from_position(c.global_transform * Vector3(-3.2, 2.0, 7.5), c.global_transform * Vector3(0, 1.8, 0))
	RenderingServer.render_loop_enabled = true
	for k in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(f)
	RenderingServer.render_loop_enabled = false
	cam.queue_free()

func _ready() -> void:
	var lu := ""
	var fo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--fotos="): fo = a.substr(8)
	SaveData.reset_progress_for_tests()
	RenderingServer.render_loop_enabled = false          # solo se dibujan las fotos (con --fixed-fps)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	if "--movil" in OS.get_cmdline_user_args():
		Settings._mobile = 1
		Settings.graphics_preset = 0
	p = game.player
	Settings.slow_motion = false; Settings.twist_slowmo = false; Settings.takeoff_cam = false; Settings.trick_controls = 0
	Settings.giro_in_salto = false; Settings.parkour_auto = false
	BcnTapiados.todas = true          # todos los sitios posibles, uno a uno
	var r := BcnRun.entrar(game, lu)
	game.router.scripted = _drive
	game.camera.set_process(false)
	var t := r.tapiados
	check("hay cámaras", t.paredes.size() >= 3, str(t.paredes.size()))
	var m0 := SaveData.coins
	for i in t.paredes.size():
		if fo != "" and i < 12:
			r.distrito.reparte(t.paredes[i].global_position, true)
			game.ui.visible = false
			p.visible = false
			await foto(r, i, false, "%s/%s%d.png" % [fo, lu if lu != "" else "centro", i])
		var q := await corre(r, i, -1, 150)
		check("%d corriendo no se pasa" % i, not t.paredes[i].esta_rota and q.z > 0.1, "z %.1f" % q.z)
		q = await corre(r, i, 24, 170)
		check("%d mortal con patada: se rompe" % i, t.paredes[i].esta_rota, "z %.1f" % q.z)
		check("%d entra y coge la pieza" % i, bool(t.piezas[i].ya) and q.z < -1.0 and absf(q.x) < 2.5 and absf(q.y) < 0.6, str(q.snappedf(0.1)))
		if fo != "" and i == 0:
			t.piezas[0].n.visible = true
			t.piezas[0].n.scale = Vector3.ONE
			await foto(r, i, true, "%s/%s_dentro.png" % [fo, lu if lu != "" else "centro"])
	check("ninguna cerca de la salida", BcnTapiados.sitios(lu).size() == t.paredes.size() and t.paredes.all(func(w): return w.global_position.distance_to(r.salida[0]) > 25.0))
	check("premio en monedas", SaveData.coins >= m0 + BcnTapiados.PREMIO * BcnTapiados.A_LA_VEZ + BcnTapiados.PREMIO_REPETIDO * (t.paredes.size() - BcnTapiados.A_LA_VEZ), "%d" % (SaveData.coins - m0))
	check("las piezas del barrio, guardadas y sin pasarse", BcnTapiados.cogidas() == BcnTapiados.A_LA_VEZ, str(BcnTapiados.cogidas()))
	BcnTapiados.todas = false
	var vistos := {}
	for k in 4:
		BcnTapiados.semilla = k
		r = BcnRun.entrar(game, lu)
		for q in 3: await get_tree().physics_frame
		var ps: Array = r.tapiados.paredes.map(func(w): return str((w.get_parent() as Node3D).position.snappedf(1.0)))
		if ps.size() != mini(BcnTapiados.sitios(lu).size(), BcnTapiados.A_LA_VEZ): vistos["mal"] = 1
		ps.sort()
		vistos[str(ps)] = 1
	check("cada vez salen en sitios distintos y cerradas", vistos.size() >= 2 and not vistos.has("mal") and r.tapiados.paredes.all(func(w): return not w.esta_rota), str(vistos.size()))
	print("TAPIADAS %d/%d %s" % [ok, n, lu])
	get_tree().quit(0 if ok == n else 1)
