extends Node
const ABS_ := false          # alturas absolutas
func _ready() -> void:
	var a0_ := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false      # solo se dibujan las fotos (con --fixed-fps)
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, a0_[2] if a0_.size() > 2 else "eix"); g.ui.visible = false; g.player.visible = false
	var m := r.distrito.man; var a := OS.get_cmdline_user_args(); var cual := a[0]
	var cam := Camera3D.new(); cam.fov = 62; cam.far = 3000; add_child(cam); cam.make_current()
	var e: Vector3; var t: Vector3
	if cual.contains(","):
		var q := cual.split(","); e = Vector3(float(q[0]), float(q[1]), float(q[2])); t = Vector3(float(q[3]), float(q[4]), float(q[5]))
	else:
		for q in m.sitios:
			if cual.to_lower() in String(q.nombre).to_lower(): t = Vector3(q.x, q.y + 9, q.z); break
		var me := Vector3.INF
		for k in 6000:
			var an := randf() * TAU; var d := randf_range(26, 42); var q := t + Vector3(cos(an) * d, 0, sin(an) * d); var y := r.gente.alto(q)
			if y == -INF: continue
			q.y = y
			if not g.player.sensor.ray(q + Vector3.UP * 3, t.lerp(q + Vector3.UP * 3, 0.45)).is_empty(): continue
			me = q; break
		e = me + Vector3.UP * 2.6
	var su := r.gente.alto(e)
	if su == -INF and cual.contains(","):      # en la calzada no hay red de peatones: se busca el suelo con un rayo
		r.distrito.reparte(e, true); g.place_player_at(Vector3(e.x, 90, e.z), Vector3.FORWARD)
		for i in 90: await get_tree().physics_frame
		var h: Dictionary = g.player.sensor.ray(Vector3(e.x, 80, e.z), Vector3(e.x, -60, e.z)); if not h.is_empty(): su = (h.get("position", h.get("pos", Vector3.ZERO)) as Vector3).y
	if su != -INF and ABS_ and cual.contains(","): e.y += su; t.y += su
	r.distrito.reparte(e, true); g.place_player_at(Vector3(e.x, (su if su != -INF else 0.0) + 0.3, e.z), (t - e).normalized())
	for i in 200: await get_tree().physics_frame
	print("EIX ", cual, " ojo ", e, " coches ", r.trafico.V.size() if r.trafico else -1, " gente ", r.gente.L.size())
	cam.look_at_from_position(e, t)
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	print("EIX DIBUJA ", a[1], " triangulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " llamadas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_viewport().get_texture().get_image().save_jpg("/tmp/claude-0/s/230363906054/scratchpad/ei_%s.jpg" % a[1], 0.9)
	get_tree().quit()
