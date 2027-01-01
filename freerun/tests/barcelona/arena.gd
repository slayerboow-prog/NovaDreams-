extends Node
## La arena se hunde: el atleta anda, corre y salta por la playa y deja huellas; fuera de la arena, ninguna.   -- --lugar=locos --x= --z= --dx= --dz=
var _i := Callable()

func _ready() -> void:
	var v := {"lugar": "locos", "x": "59", "z": "203", "dx": "55.8", "dz": "-83.8"}
	for a in OS.get_cmdline_user_args():
		var q := a.trim_prefix("--").split("=")
		if q.size() == 2: v[q[0]] = q[1]
	RenderingServer.render_loop_enabled = false
	SaveData.reset_progress_for_tests()
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, v.lugar)
	var p: PlayerController = g.player
	var ar: BcnArena = null
	for n in r.root.find_children("*", "", true, false):
		if n is BcnArena: ar = n
	var d := Vector3(float(v.dx), 0, float(v.dz)).normalized()
	var o := Vector3(float(v.x), 30, float(v.z))
	r.distrito.reparte(o, true)
	g.place_player_at(o, d)
	for i in 30: await get_tree().physics_frame
	o = (p.sensor.ray(o + Vector3.UP * 30, o - Vector3.UP * 60).position as Vector3) + Vector3.UP * 0.1
	g.place_player_at(o, d)
	for i in 30: await get_tree().physics_frame
	g.router.scripted = func(i: InputIntent, _x: int): if _i.is_valid(): _i.call(i)
	var antes := ar.huellas
	for m: float in [0.45, 1.0]:
		_i = func(i): i.move = Vector2(0, m)
		for k in 100:
			p.camera_yaw = atan2(-d.x, -d.z)
			await get_tree().physics_frame
	var n := ar.huellas - antes
	var ok := ar.suelo == "arena" and n >= 8 and ObstacleSensor.flat(p.global_position - o).length() > 6.0
	print("ARENA %s [%s] %d huellas en %.1f m, suelo «%s»" % [v.lugar, "OK" if ok else "FAIL", n, ObstacleSensor.flat(p.global_position - o).length(), ar.suelo])
	get_tree().quit(0 if ok else 1)
