extends Node
## PARED DE TABLAS: solo cede con un mortal y la patada; corriendo, saltando o trepando no se pasa. Después el atleta
## sigue corriendo al otro lado.   godot --headless --fixed-fps 60 res://tests/pared/rompe.tscn
var game
var player: PlayerController
var _f := 0
var _sc := Callable()
var moves := []
var _ok := 0
var _n := 0

func check(que: String, bien: bool, nota := "") -> void:
	_n += 1
	if bien: _ok += 1
	print("[%s] Pared: %s %s" % ["OK" if bien else "FAIL", que, "" if bien else "(%s)" % nota])

func _drive(i: InputIntent, _fr: int) -> void:
	if _sc.is_valid(): _sc.call(i, _f)
	_f += 1

## Corre hacia la pared y, en el fotograma `jf`, salta con el gesto `fl` (Vector2.ZERO = salto sin mortal; jf < 0 = solo corre).
func prueba(lejos: float, jf: int, fl: Vector2, parado := false) -> Dictionary:
	var p0 := Vector3(-35, 0.1, 35)
	player.set_spawn(Transform3D(Basis(), p0), Vector3.FORWARD)
	player.respawn()
	player.camera_yaw = 0.0
	var pared := ParedRompible.pon(game, p0 + Vector3(0, -0.1, -lejos), 0.0)
	moves.clear()
	for i in 20: await get_tree().physics_frame
	_f = 0
	_sc = func(i: InputIntent, f: int):
		i.move = Vector2.ZERO if parado else Vector2(0, 1)
		i.jump_pressed = f == jf
		i.jump_held = jf >= 0 and f >= jf and f < jf + 30
		i.flick = fl if (jf >= 0 and f == jf + 2) else Vector2.ZERO
	var r := {"rota": false, "vuelta": 0.0, "pie": 9.0, "v": 0.0, "alto": 0.0, "restos": 0}
	for i in 170:
		await get_tree().physics_frame
		r.alto = maxf(r.alto, player.global_position.y)
		if pared.esta_rota and not r.rota:
			r.rota = true
			r.vuelta = player.patada.vuelta()
			r.pie = absf(game.rig.limb_end("f" + player.patada.lado).z - pared.global_position.z)
			r.v = player.horizontal_velocity().length()
			r.restos = pared._restos.size()
	_sc = Callable()
	r.z = player.global_position.z - pared.global_position.z
	r.moves = moves.duplicate()
	r.estado = player.state
	r.pared = pared
	return r

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	player = game.player
	game.camera.set_process(false)
	Settings.slow_motion = false; Settings.twist_slowmo = false; Settings.takeoff_cam = false; Settings.trick_controls = 0
	Settings.giro_in_salto = false; Settings.parkour_auto = false
	game.router.scripted = _drive
	player.move_performed.connect(func(n, _q, _i): moves.append(n))
	for i in 40: await get_tree().physics_frame
	for c: Array in [["mortal adelante de lejos", 7.5, 30, Vector2(0, 1)], ["mortal adelante de cerca", 7.5, 44, Vector2(0, 1)], ["mortal adelante desde muy lejos", 7.5, 18, Vector2(0, 1)],
			["mortal atrás", 7.5, 30, Vector2(0, -1)], ["mortal lateral", 7.5, 30, Vector2(1, 0)]]:
		var r: Dictionary = await prueba(c[1], c[2], c[3])
		check("%s: la revienta" % c[0], r.rota and "Patada rompemuros" in r.moves, str(r.moves))
		check("%s: da la patada con la vuelta empezada y antes de caer" % c[0], r.vuelta >= 0.4 and r.estado == PlayerController.State.GROUND, "%.2f" % r.vuelta)
		check("%s: el pie llega a las tablas" % c[0], r.pie < 0.3, "%.2f m" % r.pie)
		check("%s: pasa al otro lado y sigue en pie" % c[0], r.z < -1.0 and r.estado == PlayerController.State.GROUND, "z %.2f estado %d" % [r.z, r.estado])
		check("%s: salen tablas sueltas, pocas (móvil)" % c[0], r.restos >= 6 and r.restos <= ParedRompible.RESTOS_MAX, str(r.restos))
		(r.pared as Node).queue_free()
		await get_tree().physics_frame
	var q: Dictionary = await prueba(2.2, 0, Vector2(0, 1), true)
	check("mortal en el sitio a dos pasos: también la revienta", q.rota and q.z < -0.5, "z %.2f %s" % [q.z, str(q.moves)])
	(q.pared as Node).queue_free()
	q = await prueba(7.5, -1, Vector2.ZERO)
	check("corriendo contra ella no cede", not q.rota and q.z > 0.2, "z %.2f" % q.z)
	(q.pared as Node).queue_free()
	q = await prueba(7.5, 30, Vector2.ZERO)
	check("saltando sin mortal no cede, ni se trepa, ni se cuelga del canto", not q.rota and q.z > 0.2 and q.alto < 1.6 and not ("Wall Climb" in q.moves), "z %.2f alto %.2f %s" % [q.z, q.alto, str(q.moves)])
	# rota: se pasa andando; rehecha: vuelve a cerrar
	var pared: ParedRompible = q.pared
	pared.abre()
	for i in 3: await get_tree().physics_frame
	_f = 0
	_sc = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	for i in 120: await get_tree().physics_frame
	check("abierta, se cruza corriendo", player.global_position.z < pared.global_position.z - 1.0, str(player.global_position.z - pared.global_position.z))
	pared.rehace()
	for i in 3: await get_tree().physics_frame
	_sc = func(i: InputIntent, _ff: int): i.move = Vector2(0, -1)
	for i in 160: await get_tree().physics_frame
	_sc = Callable()
	check("rehecha, vuelve a cerrar el paso", player.global_position.z < pared.global_position.z - 0.2, str(player.global_position.z - pared.global_position.z))
	check("la repetición la enseña como estaba", pared.graba() == [false])
	print("%d/%d pruebas de la pared" % [_ok, _n])
	get_tree().quit(0 if _ok == _n else 1)
