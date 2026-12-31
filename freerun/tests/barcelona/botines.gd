extends Node
## Botines de un barrio, jugados: andando hacia cada puerta se abre, el cofre paga una sola vez, los vacíos no pagan, y al volver sigue cogido.
## Usar datos limpios (XDG_DATA_HOME).   -- --lugar=rambla [--movil] [--fotos=carpeta]
var ok := 0
var n := 0
var game
var _sc := false

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("BOTIN [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func foto(t: Transform3D, a: Vector3, b: Vector3, f: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 500
	add_child(cam)
	cam.make_current()
	cam.look_at_from_position(t * a, t * b)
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
		if a.begins_with("--fotos="): fo = a.substr(8) + "/b_" + (lu if lu != "" else "centro")
	SaveData.reset_progress_for_tests()
	RenderingServer.render_loop_enabled = false          # solo se dibujan las fotos (con --fixed-fps)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	if "--movil" in OS.get_cmdline_user_args():
		Settings._mobile = 1
		Settings.graphics_preset = 0
	var p: PlayerController = game.player
	Settings.parkour_auto = false
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _f: int): i.move = Vector2(0, 0.6) if _sc else Vector2.ZERO
	var b := r.botines
	check("hay cuartos", b.cuartos.size() >= 6, str(b.cuartos.size()))
	var fotos := 0
	for i in b.cuartos.size():
		var d: Dictionary = b.cuartos[i]
		var t: Transform3D = d.n.global_transform
		r.distrito.reparte(t.origin, true)
		p.set_spawn(Transform3D(Basis(Vector3.UP, d.n.rotation.y), t * Vector3(0, 0.12, 1.9)), -t.basis.z)
		p.respawn()
		p.camera_yaw = d.n.rotation.y
		if fo != "" and d.clase > 0 and fotos < 2:
			game.ui.visible = false; p.visible = false
			b.set_process(false)
			await foto(t, Vector3(0.9, 1.6, 2.1), Vector3(-0.1, 1.0, -0.4), "%s_cerrada%d.png" % [fo, fotos])
			b.set_process(true)
		for k in 20: await get_tree().physics_frame
		var m0 := SaveData.coins
		_sc = true
		for k in 130:
			await get_tree().physics_frame
			p.camera_yaw = d.n.rotation.y
		_sc = false
		var l: Vector3 = t.affine_inverse() * p.global_position
		var pre: int = BcnBotines.PREMIO[d.clase]
		check("%d clase %d: se abre, se entra y paga %d" % [i, d.clase, pre], d.abierta and d.ya and l.z < 0.3 and absf(l.y) < 0.4 and SaveData.coins - m0 >= pre and SaveData.coins - m0 < pre + 40, "z %.1f y %.1f · +%d" % [l.z, l.y, SaveData.coins - m0])
		if fo != "" and d.clase > 0 and fotos < 2:
			d.luz.visible = true; d.luz.scale = Vector3.ONE
			await foto(t, Vector3(0.35, 1.75, 1.5), Vector3(0, 0.5, -1.0), "%s_abierta%d.png" % [fo, fotos])
			fotos += 1
			var e: Array = BcnBotines.sitios(lu)[i][5]
			if e.size() == 5: await foto(Transform3D(Basis(Vector3.UP, atan2(e[3], e[4])), Vector3(e[0], e[1], e[2])), Vector3(-1.0, 0.3, 3.4), Vector3(-0.6, 0, 0), "%s_cruz%d.png" % [fo, fotos])
	r = BcnRun.entrar(game, lu)
	for k in 5: await get_tree().physics_frame
	check("al volver, los cofres siguen cogidos", r.botines.cuartos.all(func(e): return e.ya == (e.clase > 0)))
	print("BOTIN %d/%d %s" % [ok, n, lu])
	get_tree().quit(0 if ok == n else 1)
