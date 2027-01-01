extends Node
## Cruzar bordillos: desde un carril cualquiera, andando o corriendo recto hacia la acera, sin saltar. Atasco = quedarse parado sin pared ni objeto a la altura
## de la rodilla.   -- --lugar= [--n=40] [--sin] (sin la ayuda, para comparar)
func _ready() -> void:
	RenderingServer.render_loop_enabled = false          # nada que dibujar (va con --fixed-fps)
	var lu := ""
	var cu := 40
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--n="): cu = int(a.substr(4))
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	var p: PlayerController = game.player
	var r := BcnRun.entrar(game, lu)
	if "--sin" in OS.get_cmdline_user_args(): r.escalon.set_physics_process(false)
	var v := [Vector2.ZERO]
	game.router.scripted = func(i: InputIntent, _x: int): i.move = v[0]
	var T: Array = BcnDistrito._json(BcnDistrito.lugar + "trafico.json")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for g: String in OS.get_cmdline_user_args():
		if g.begins_with("--semilla="): rng.seed = int(g.substr(10))
	var cruza := 0
	var atasco := 0
	var pared := 0
	var donde := []
	for n in cu:
		var c: Dictionary = T[rng.randi() % T.size()]
		var i: int = rng.randi() % (c.p.size() - 1)
		var a := Vector3(c.p[i][0], c.p[i][1], c.p[i][2])
		var b := Vector3(c.p[i + 1][0], c.p[i + 1][1], c.p[i + 1][2])
		var d := ObstacleSensor.flat(b - a).normalized().rotated(Vector3.UP, (PI / 2.0 if n % 2 == 0 else -PI / 2.0) + rng.randf_range(-0.7, 0.7))
		r.distrito.reparte(a, true)
		p.set_spawn(Transform3D(Basis.IDENTITY, a + Vector3.UP * 0.2), d)
		p.respawn()
		v[0] = Vector2.ZERO
		for k in 30: await get_tree().physics_frame
		var y0 := p.global_position.y
		v[0] = Vector2(0, 0.45 if n % 4 < 2 else 1.0)
		var quieto := 0
		var ant := p.global_position
		for k in 420:
			p.camera_yaw = atan2(-d.x, -d.z)
			await get_tree().physics_frame
			quieto = quieto + 1 if ObstacleSensor.flat(p.global_position - ant).length() < 0.004 else 0
			ant = p.global_position
			if quieto > 25: break
			if p.global_position.distance_to(a) > 16.0: break
		var q := p.global_position
		var h := {}
		for y: float in [0.36, 0.6, 1.0, 1.5]:
			for g: float in [0.0, 0.3, -0.3]:
				if h.is_empty(): h = p.sensor.ray(q + Vector3.UP * y, q + Vector3.UP * y + d.rotated(Vector3.UP, g) * 0.75)
		if quieto <= 25: cruza += 1
		elif not h.is_empty(): pared += 1
		else:
			atasco += 1
			donde.append([q.snappedf(0.1), snappedf(q.y - y0, 0.01), PlayerController.STATE_NAMES[p.state], d.snappedf(0.01), range(p.get_slide_collision_count()).map(func(w): return [p.get_slide_collision(w).get_normal().snappedf(0.01), (p.get_slide_collision(w).get_position() - q).snappedf(0.01), str((p.get_slide_collision(w).get_collider() as Node).name)])])
	print("BORDILLOS %s: %d pasan, %d acaban en algo alto, %d ATASCADOS, subidas %d " % [lu, cruza, pared, atasco, r.escalon.subidos], donde.slice(0, 5))
	get_tree().quit()
