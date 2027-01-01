extends Node
## quién gasta las órdenes de dibujo en las vistas caras: se esconde cada grupo y se mira cuánto baja
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	Settings._mobile = 1; Settings.graphics_preset = 0
	var z := OS.get_cmdline_user_args()[0]; var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, z); var d = r.distrito; g.ui.visible = false
	for i in 60: await get_tree().physics_frame
	var L: Array = d.man.limites; var cam := Camera3D.new(); cam.far = 1500.0; cam.fov = 72.0; add_child(cam); var azar := RandomNumberGenerator.new(); azar.seed = 11; var R := []; var k := 0
	while R.size() < 36 and k < 300:
		k += 1; var q := Vector3(azar.randf_range(L[0] * 0.85, L[2] * 0.85), 0, azar.randf_range(L[1] * 0.85, L[3] * 0.85)); var y: float = r.gente.alto(q)
		if y == -INF: continue
		q.y = y; d.reparte(q, true); g.place_player_at(q + Vector3.UP * 0.2, Vector3.FORWARD)
		for i in 40: await get_tree().physics_frame
		var e := q + Vector3.UP * 2.2
		if R.size() / 4 % 3 == 2:
			var h: Dictionary = g.player.sensor.ray(q + Vector3(14, 70, 0), q + Vector3(14, 0.5, 0))
			if not h.is_empty(): e = (h.position as Vector3) + Vector3.UP * 2.2
		cam.make_current(); RenderingServer.render_loop_enabled = true
		for m in 4:
			cam.look_at_from_position(e, e + Vector3.FORWARD.rotated(Vector3.UP, TAU * m / 4.0 + 0.4) + Vector3.DOWN * 0.05)
			for i in 2: await RenderingServer.frame_post_draw
			var c := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); R.append(c)
			if c > 285:
				var T := {}
				for n: Node in [g.player, r.trafico, r.gente, r.vida, r.bocas, r.botines, r.interactivo]:
					if n == null or not "visible" in n: continue
					n.visible = false
					for i in 2: await RenderingServer.frame_post_draw
					T[str(n.name) + " " + str(n.get_script().get_global_name()) if n.get_script() else n.name] = c - RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); n.visible = true
				var H := {}
				for n in d.get_children():
					if "visible" in n and n.visible:
						var q2 := "sector" if String(n.name).begins_with("s_") else String(n.name).rstrip("0123456789-_@").left(14) + ":" + n.get_class()
						H.get_or_add(q2, []).append(n)
				for q3 in H:
					for n in H[q3]: n.visible = false
					for i in 2: await RenderingServer.frame_post_draw
					var b: int = c - RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
					if b > 3: T[q3 + " x" + str(H[q3].size())] = b
					for n in H[q3]: n.visible = true
				print("GASTO ", e.snapped(Vector3.ONE), " ", c, " ", T)
		RenderingServer.render_loop_enabled = false
	print("GASTO ", R); get_tree().quit()
