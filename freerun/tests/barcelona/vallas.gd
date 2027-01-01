extends Node
## Caer sobre el travesaño de las bocas de alcantarilla: nadie puede quedarse tumbado en el aire encima de él.   -- --lugar= [--sin] (sin la ayuda)
func _ready() -> void:
	RenderingServer.render_loop_enabled = false          # nada que dibujar (va con --fixed-fps)
	var lu := "eix"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	var p: PlayerController = game.player
	var r := BcnRun.entrar(game, lu)
	if "--sin" in OS.get_cmdline_user_args() : r.escalon.resbala = false
	game.router.scripted = func(i: InputIntent, _x: int): i.move = Vector2.ZERO
	var S := PlayerController.State
	var mal := 0
	var n := 0
	var pz: Array = r.distrito.man.pozos
	for j in range(0, mini(pz.size(), 5)):
		var z: Array = pz[j]
		r.distrito.reparte(Vector3(z[0], z[1], z[2]), true)
		for k in 4: await get_tree().physics_frame
		for h: float in [2.0, 5.0, 9.0]:
			for lado in [Vector3(0, 0, 0), Vector3(3, 0, 0)]:
				var a := Vector3(z[0] + 0.6, z[1] + 0.95 + h, z[2] - 1.75)
				var q := PhysicsRayQueryParameters3D.create(a, a + Vector3.DOWN * (h + 0.6), 1)
				var c := p.get_world_3d().direct_space_state.intersect_ray(q)
				if c.is_empty() or c.position.y < z[1] + 0.6 or c.position.y > z[1] + 1.2:
					continue                       # esta boca es de las discretas, sin valla
				var t := sqrt(2.0 * h / 20.0)
				p.set_spawn(Transform3D(Basis.IDENTITY, a - lado * t), Vector3.RIGHT)
				p.respawn()
				p.velocity = lado
				var encima := 0
				var tumb := 0
				var est := {}
				var caido := false
				for k in 240:
					await get_tree().physics_frame
					if not caido and p.state == S.GROUND:            # como si fallara un truco al llegar
						caido = true
						p._crash("prueba")
					var y: float = p.global_position.y - z[1]
					if p.state != S.AIR and y > 0.6 and y < 1.4:
						encima += 1
						est[PlayerController.STATE_NAMES[p.state]] = int(est.get(PlayerController.STATE_NAMES[p.state], 0)) + 1
						if p.state == S.CRASH or p.state == S.ROLL: tumb += 1
				n += 1
				if tumb > 40: mal += 1
				print("VALLA boca ", j, " alto ", h, " vel ", lado, " encima ", encima, " tumbado ", tumb, " ", est, " fin y ", snappedf(p.global_position.y - z[1], 0.01))
	print("VALLAS %s tumbado en el aire %d de %d" % [lu, mal, n])
	get_tree().quit(0 if mal == 0 else 1)
