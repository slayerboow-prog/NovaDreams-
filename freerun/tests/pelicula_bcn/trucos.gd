extends Node
## Ensayo de los trucos del acróbata en una plaza de Barcelona: qué sale de cada acto y si se clava.
var game: Node
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var run := BcnRun.entrar(game)
	var pl: PlayerController = game.player
	Settings.slow_motion = false
	game.camera.set_process(false)
	for i in 60 * 10: await get_tree().physics_frame
	var ab: Array = run.distrito.man.abiertos
	ab.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) > float(b[3]))
	var p0 := Vector3(float(ab[0][0]), float(ab[0][1]), float(ab[0][2]))
	print("plaza ", p0, " r ", ab[0][3])
	SaveData.progress.unlock_all = true
	# hacia dónde hay más sitio libre para correr
	var esp := pl.get_world_3d().direct_space_state
	var mejor := Vector3.FORWARD
	var largo := 0.0
	for k in 24:
		var dir := Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0))
		var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p0 + Vector3.UP * 1.0, p0 + Vector3.UP * 1.0 + dir * 60.0, 1))
		var l := 60.0 if r.is_empty() else p0.distance_to(r.position)
		var r2 := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p0 + Vector3.UP * 1.0, p0 + Vector3.UP * 1.0 - dir * 60.0, 1))
		l = minf(l, 30.0) + minf(60.0 if r2.is_empty() else p0.distance_to(r2.position), 12.0)
		if l > largo:
			largo = l
			mejor = dir
	print("rumbo ", mejor, " libre ", largo)
	var a := Acrobata.new(pl)
	game.router.scripted = a.mando
	var series := [["corre:0.9", "webster", "corre:0.3"], ["corre:0.9", "gainer", "corre:0.3"], ["corre:0.9", "lateral", "corre:0.3"], ["quieto:0.3", "atras", "quieto:0.3"], ["quieto:0.3", "adelante", "quieto:0.3"],
		["quieto:0.3", "doble_atras", "quieto:0.3"], ["corre:0.5", "cadena:roundoff,bhs,flip_back", "quieto:0.3"], ["corre:0.5", "cadena:roundoff,bhs,bhs,double_back", "quieto:0.3"], ["corre:0.8", "cork", "corre:0.3"], ["corre:0.8", "mariposa", "corre:0.3"],
		["quieto:0.2", "rueda", "quieto:0.2"], ["quieto:0.2", "macaco", "quieto:0.2"], ["corre:0.5", "cadena:cartwheel,flip_back", "quieto:0.3"], ["corre:0.5", "cadena:macaco,bhs,flip_back", "quieto:0.3"]]
	for s: Array in series:
		pl.set_spawn(Transform3D(Basis(), p0 + Vector3(0, 0.4, 0) - mejor * 8.0), mejor)
		pl.respawn()
		for i in 20: await get_tree().physics_frame
		a.hechos.clear()
		var c0 := a.caidas
		a.rumbo = mejor
		a.haz(s)
		var f := 0
		var z0 := pl.global_position
		while not a.libre() and f < 60 * 12:
			await get_tree().physics_frame
			f += 1
		print("%s → %s  | %.1f s, %.1f m, caídas %d, estado %s" % [str(s[1]), str(a.hechos), f / 60.0, z0.distance_to(pl.global_position), a.caidas - c0, PlayerController.State.keys()[pl.state]])
	get_tree().quit()
