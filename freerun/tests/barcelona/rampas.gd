extends Node
## Corre en línea recta de un punto a otro y dice cuánto sube y si llega. Sirve para rampas (sin saltar) y para bloques escalonados (--salta).
## uso: res://tests/barcelona/rampas.tscn -- --lugar=acq --t=x,z,x,z;x,z,x,z [--salta]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var ar := {}
	for a in OS.get_cmdline_user_args(): ar[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, ar.get("lugar", "acq")); var p = g.player; var bien := 0; var L: PackedStringArray = String(ar.get("t", "")).split(";")
	for s in L:
		var q := s.split(","); var a := Vector3(float(q[0]), 0, float(q[1])); var b := Vector3(float(q[2]), 0, float(q[3])); var d := (b - a).normalized()
		r.distrito.reparte(a, true); g.place_player_at(a + Vector3.UP * 40, d)
		for i in 30: await get_tree().physics_frame
		var h: Dictionary = p.sensor.ray(a + Vector3.UP * 30, a + Vector3.DOWN * 40)
		if h.is_empty(): print("RAMPA sin suelo en ", a); continue
		g.place_player_at((h.position as Vector3) + Vector3.UP * 0.15, d)
		for i in 40: await get_tree().physics_frame
		var y0: float = p.global_position.y; var mx := y0; var cerca := INF; var t := 0; var fin := -1
		Input.action_press("move_forward"); Input.action_press("sprint") if InputMap.has_action("sprint") else null
		while t < 600 and fin < 0:
			p.camera_yaw = atan2(-d.x, -d.z)
			if ar.has("salta"):
				if t % 26 == 0: Input.action_press("jump")
				elif t % 26 == 8: Input.action_release("jump")
			await get_tree().physics_frame
			t += 1; mx = maxf(mx, p.global_position.y); cerca = minf(cerca, Vector2(p.global_position.x - b.x, p.global_position.z - b.z).length())
			if cerca < 1.0 or (p.global_position - a).dot(d) > (b - a).length(): fin = t
		for n in ["move_forward", "sprint", "jump"]:
			if InputMap.has_action(n): Input.action_release(n)
		bien += int(fin > 0)
		print("RAMPA %s sube %.2f m · %s · acaba a %.1f m del final" % [s, mx - y0, "llega en %.1f s" % (fin / 60.0) if fin > 0 else "NO LLEGA", cerca])
	print("RAMPAS %d/%d %s" % [bien, L.size(), ar.get("lugar", "acq")]); get_tree().quit()
