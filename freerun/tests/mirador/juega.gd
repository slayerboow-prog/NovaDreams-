extends Node
## El mirador, de la cornisa a la puerta con el atleta de verdad.
##   godot --headless --fixed-fps 60 res://tests/mirador/juega.tscn   (-- --fotos=<carpeta> · --video=<carpeta> --de= --a=, con imagen)
var game: Node
var pl: PlayerController
var run: SaltoRun
var d: DimMirador
var bien := 0
var mal := 0
var _f := 0
var _salto := 0
var _espera := false

func check(n: String, ok: bool, q := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + q)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	Prologo.sin_presentacion = true
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	run = MiradorRun.entrar(game)
	pl = game.player
	d = run.act as DimMirador
	Settings.parkour_auto = true
	Settings.slow_motion = false
	print("triángulos %d" % d.tris)
	if a.has("fotos") or a.has("video"): RenderingServer.render_loop_enabled = false        # (pide --fixed-fps 60)
	game.router.scripted = func(i: InputIntent, _x: int) -> void: i.move = Vector2.ZERO; pl.camera_yaw = 0.0
	for i in (4 if a.has("video") else 40): await get_tree().physics_frame
	check("Se llega de pie sobre la cornisa", pl.state == PlayerController.State.GROUND and absf(pl.global_position.y - d.position.y) < 0.6, str(pl.global_position - d.position))
	check("Delante está la isla entera", run.game.env.environment == d.env and d.env.sky.sky_material.get_shader_parameter("frente") != null)
	if a.has("limpia"):
		for c in game.find_children("*", "CanvasLayer", true, false):
			if not game.camera.is_ancestor_of(c): (c as CanvasLayer).visible = false
	if a.has("fotos"):
		for k: Array in [[2, "abre"], [350, "llegada"], [60, "juego"]]:
			for i in int(k[0]): await get_tree().physics_frame
			await _foto(String(a.fotos), k[1])
		for k: Array in [["cornisa", Vector3(0.9, 0.7, -4.6), 0.0], ["puente", d.controles[1][0], -0.24], ["puerta", d.controles[2][0], -0.24]]:
			pl.teleport(d.position + k[1], 0.0) if pl.has_method("teleport") else pl.set_global_position(d.position + k[1])
			game.router.scripted = func(i: InputIntent, _x: int) -> void: i.move = Vector2.ZERO; pl.camera_yaw = k[2]
			game.camera.yaw = k[2]
			for i in 50: await get_tree().physics_frame
			await _foto(String(a.fotos), k[0])
		get_tree().quit()
		return
	_espera = a.has("video")
	var monedas: int = SaveData.coins
	game.router.scripted = _maneja
	while _f < 60 * 60 and not run._hecho and is_instance_valid(d):
		monedas = SaveData.coins                          # las de los saltos del camino, hasta el paso de antes de la puerta
		await get_tree().physics_frame
		_f += 1
		if a.has("video") and _f > int(a.get("a", 1 << 30)): break
		if a.has("log") and _f % 20 == 0: print("  f%d %s %s" % [_f, (pl.global_position - d.position).snapped(Vector3.ONE * 0.1), PlayerController.State.keys()[pl.state]])
		if a.has("video") and _f >= int(a.get("de", 0)) and _f <= int(a.get("a", 1 << 30)) and _f % int(a.get("cada", 1)) == 0:
			await _foto(String(a.video), "f_%05d" % _f)
	if a.has("video"): print("fotogramas ", _f); get_tree().quit(); return
	check("Se cruza hasta la puerta sin caerse", run._hecho and run.falls == 0, "%.0f s de juego · caídas %d" % [_f / 60.0, run.falls])
	var tras := SaveData.coins
	game.router.scripted = Callable()                  # el piloto ya ha llegado
	for i in 200: await get_tree().physics_frame
	check("Por la puerta se entra en las Ruinas", OriginsRun.active is RuinasRun)
	check("…y se puede seguir jugando", game.router.enabled and pl.state == PlayerController.State.GROUND and not get_tree().paused, PlayerController.State.keys()[pl.state])
	check("La puerta no regala nada", tras == monedas, "%d → %d" % [monedas, tras])
	# la tarjeta del menú lleva al mismo sitio, y quien ya ha estado no espera la bajada entera
	(game.ui.find_children("*", "KitMenu", true, false)[0]._ruins_cb() as Callable).call()
	for i in 240:
		if OriginsRun.active is MiradorRun: break
		await get_tree().physics_frame
	check("Desde el menú también se llega por aquí, con la bajada corta", OriginsRun.active is MiradorRun and ((OriginsRun.active as MiradorRun).act as DimMirador)._t > 4.0)
	print("bien, %d · mal, %d" % [bien, mal])
	get_tree().quit()

func _foto(en: String, n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in (1 if n.begins_with("f_") else 4): await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [en, n], 0.94)
	RenderingServer.render_loop_enabled = false

func _hay_suelo(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 1.1, 1, [pl.get_rid()])
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _maneja(i: InputIntent, _x: int) -> void:
	pl.camera_yaw = 0.0
	i.sprint = true
	i.jump_pressed = false
	i.jump_held = _salto > 0
	_salto = maxi(_salto - 1, 0)
	if run._busy: return
	if _espera and d._t < DimMirador.LLEGA + 0.6: d._t += 1.0 / 120.0 if d._t >= DimMirador.LLEGA else 0.0; i.sprint = false; return      # en el vídeo, la llegada entera
	var p := pl.global_position - d.position
	var q := d.piloto(p)
	var v := (q - Vector2(p.x, p.z)).normalized()
	i.move = Vector2(v.x, -v.y)
	if pl.state == PlayerController.State.GROUND and not _hay_suelo(pl.global_position + Vector3(v.x, 0, v.y) * 0.9):
		i.jump_pressed = true
		_salto = 14
