extends Node3D
## La muestra de acabado dentro del juego de verdad: personaje, cámara, física y controles reales.
##   -- --data=<dir> --out=<dir> [--solo=carrera,valla...]   (con --write-movie graba el recorrido)
var game: Node
var player: PlayerController
var ruinas: MuestraRuinas
var arg := {}
var _script: Callable
var _f := 0
var n_shot := 0

func _init() -> void:
	Settings.trick_controls = 5
	Settings.giro_in_salto = true

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Settings.motion_blur = arg.has("write") or arg.get("solo", "") == "video"
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	game.start_mode("freerun")
	player = game.player
	game.drop_city()
	if game.crowd:
		game.crowd.visible = false
	var m := MuestraRuinas.new()
	ruinas = m
	game.add_child(m)
	m.optimo = arg.has("optimo")
	m.build(arg.data)
	var e := Environment.new()
	game.env.environment = e
	game.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	m.ambiente(e, game.sun)
	for z in game.find_children("*", "", true, false):
		if z is ZoneAtmosphere:
			z.process_mode = Node.PROCESS_MODE_DISABLED
	CameraRig.far_dist = 400.0
	game.router.enabled = true
	game.router.scripted = _drive
	var solo: String = arg.get("solo", "puente,carrera,valla,mortal,calle")
	for k in solo.split(","):
		await call("_" + k)
	print("tris ", m.tris, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitivas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " texturas MB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576)
	get_tree().quit()

func _drive(i: InputIntent, _frame: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_held = false
	i.tuck = false
	if _script.is_valid():
		_script.call(i, _f)
	_f += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func until(c: Callable, mx: int) -> bool:
	for i in mx:
		if c.call():
			return true
		await get_tree().physics_frame
	return false

func place(p: Vector3, d: Vector3) -> void:
	_script = Callable()
	player.set_spawn(Transform3D(Basis(), p), d)
	player.respawn()
	game.camera.snap()
	await frames(20)
	_f = 0

func shot(n: String) -> void:
	game.ui.visible = arg.has("hud")
	if not arg.has("out"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/j_%s.jpg" % [arg.out, n], 0.94)
	print(n, " pos ", player.global_position, " estado ", player.state)

func _puente() -> void:
	await place(Vector3(1.2, 0.35, 13.6), Vector3.FORWARD)
	await frames(40)
	await shot("puente")

func _carrera() -> void:
	await place(Vector3(1.0, 0.35, 11.5), Vector3.FORWARD)
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
	await until(func(): return player.global_position.z < 1.5, 240)
	await shot("carrera")
	await until(func(): return player.global_position.z < -5.0, 240)
	await shot("arco")
	_script = Callable()

func _valla() -> void:
	await place(Vector3(-3.95, 0.1, 0.6), Vector3.FORWARD)
	var st := {"p": false}
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
		i.jump_pressed = not st.p and player.global_position.z < -4.7
		st.p = st.p or i.jump_pressed
	await until(func(): return player.state == PlayerController.State.VAULT and player.vault_progress() > 0.5, 260)
	var c := Camera3D.new()                       # cámara lateral de comprobación
	add_child(c)
	c.fov = 58
	c.look_at_from_position(Vector3(-0.6, 1.75, -4.4), Vector3(-4.3, 1.05, -7.4))
	c.make_current()
	await shot("valla")
	game.camera.cam.make_current()
	await frames(20)

func _mortal() -> void:
	await place(Vector3(1.6, 0.1, -1.0), Vector3(1, 0, -0.35).normalized())
	_script = func(i: InputIntent, k: int):
		i.jump_pressed = k == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if k == 3 else Vector2.ZERO
		i.tuck = k > 3 and k < 12
	await until(func(): return player.tricks.total_pitch > 2.6, 120)
	await shot("mortal")
	await frames(40)

## Cruce del puente de entrada: cada vano cede 0,5 s después de pisarlo. Montaje para comparar largos, no la mecánica final.
func _cruce() -> void:
	var l := float(ruinas.man.largo)
	game.ui.visible = false
	await place(Vector3(-l - 13, 0.1, 0.3), Vector3.RIGHT)
	print("inicio fotograma ", Engine.get_frames_drawn())
	await frames(24)
	if arg.has("out"):
		await shot("llegada")
	var v: Array = ruinas.man.vanos
	var t := {"a": -1, "b": -1, "n": 0}
	var cola := []
	_script = func(i: InputIntent, k: int):
		var x := player.global_position.x
		i.move = hacia(Vector3(9, 0, 3.5) if x > -1.0 else Vector3(x + 6, 0, 0))
		i.sprint = true
		if x > -l and t.a < 0: t.a = k
		if arg.has("traza") and k % 12 == 0: print("cruce traza ", k, " ", player.global_position.snappedf(0.01), " v ", snappedf(player.velocity.length(), 0.1), " e ", player.state)
		if x > 0 and t.b < 0: t.b = k
		if t.n < v.size() and x > float(v[t.n][1]):
			cola.append([k + 30, t.n])
			t.n += 1
		while not cola.is_empty() and k >= int(cola[0][0]):
			ruinas.caer(cola.pop_front()[1])
	if arg.has("lado"):                       # para el vídeo: cámara que acompaña desde el foso
		var c := Camera3D.new()
		add_child(c)
		c.fov = 58
		c.make_current()
		for i in int(60.0 * (l + 13.0) / 8.0 + 330.0):
			var x := clampf(player.global_position.x, -l, 0.0) - 3.0
			c.look_at_from_position(Vector3(x + 1.0, 1.4, 12.0), Vector3(x, -1.2, 0))
			await get_tree().physics_frame
		_script = Callable()
		return
	await until(func(): return player.global_position.x > -l * 0.42, 1500)
	if arg.has("out"):
		await shot("mitad")
		var c := Camera3D.new()
		add_child(c)
		c.fov = 55
		var x := player.global_position.x
		c.look_at_from_position(Vector3(x + 3.5, -0.6, 10.5), Vector3(x - 1.5, -0.9, 0))
		c.make_current()
		await shot("lateral")
		game.camera.cam.make_current()
	await until(func(): return player.global_position.x > 5.0, 1500)
	print("largo ", l, " cruce ", (int(t.b) - int(t.a)) / 60.0, " s, llega a y ", player.global_position.y)
	_script = Callable()
	await frames(75)
	if arg.has("out"):
		var c := Camera3D.new()
		add_child(c)
		c.fov = 60
		c.look_at_from_position(Vector3(-l * 0.5 + 2, 7, 15), Vector3(-l * 0.5 + 1, -2, 0))
		c.make_current()
		await shot("despues")
		game.camera.cam.make_current()

func _hud() -> void:
	arg["hud"] = "1"
	await place(Vector3(0.6, 0.1, 2.5), Vector3(-0.25, 0, -1).normalized())
	await frames(420)                             # los avisos de zona del juego ya se han ido
	await shot("hud")

func _calle() -> void:
	await place(Vector3(-0.4, 0.1, -13.2), Vector3.BACK)
	await frames(20)
	await shot("calle")

## Rumbo a un punto del mundo, en ejes de la cámara (como lo daría el joystick)
func hacia(p: Vector3) -> Vector2:
	var d := (p - player.global_position) * Vector3(1, 0, 1)
	var b: Basis = game.camera.cam.global_transform.basis
	var fw := (-b.z * Vector3(1, 0, 1)).normalized()
	var rt := (b.x * Vector3(1, 0, 1)).normalized()
	return Vector2(d.dot(rt), d.dot(fw)).normalized()

func _video() -> void:
	game.ui.visible = false
	await place(Vector3(1.2, 0.1, 16.5), Vector3.FORWARD)
	print("inicio fotograma ", Engine.get_frames_drawn())
	await frames(20)
	var st := {"p": false}
	_script = func(i: InputIntent, _k: int):
		var q := player.global_position
		i.move = hacia(Vector3(1.2, 0, 4.0) if q.z > 5.5 else Vector3(-4.2, 0, 0.6 if q.z > 1.6 else -12.0))
		i.sprint = true
		i.jump_pressed = not st.p and q.z < -4.7
		st.p = st.p or i.jump_pressed
	await until(func(): return player.global_position.z < -8.4, 600)
	print("valla: ", player.global_position)
	_script = Callable()
	await frames(20)
	await _mortal()
	await frames(20)
	await place(Vector3(-0.5, 0.1, -5.0), Vector3.FORWARD)
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
	await until(func(): return player.global_position.z < -22.5, 500)
	print("escalera: ", player.global_position)
	_script = Callable()
	await frames(40)
