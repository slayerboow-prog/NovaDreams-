extends Node
## Cuánto cuesta cada zona en modo móvil: triángulos y órdenes de dibujo por imagen, memoria de vídeo y tiempo de lógica. Necesita ventana (no vale --headless).
## Recorre puntos repartidos por la zona (calle y azotea) mirando a los cuatro lados. No mide FPS: eso solo lo dice un teléfono.
## uso: res://tests/barcelona/rendimiento.tscn -- --movil --lugar=eix [--n=10]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var ar := {}
	for a in OS.get_cmdline_user_args(): ar[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	if ar.has("movil"): Settings._mobile = 1; Settings.graphics_preset = 0
	var z := String(ar.get("lugar", "eix")); var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	if not Settings.is_mobile(): print("RENDIMIENTO ", z, " SIN MEDIR: no está en modo móvil"); get_tree().quit(); return
	var r := BcnRun.entrar(g, z); var d = r.distrito; var p = g.player; g.ui.visible = false
	for i in 60: await get_tree().physics_frame
	var L: Array = d.man.limites; var N := int(ar.get("n", "10")); var cam := Camera3D.new(); cam.far = 1500.0; cam.fov = 72.0; add_child(cam)
	var R := []; var azar := RandomNumberGenerator.new(); azar.seed = 11; var k := 0; var lento := 0.0; var logica := 0.0; var cuantos := 0
	while R.size() < N * 4 and k < N * 30:
		k += 1; var q := Vector3(azar.randf_range(L[0] * 0.85, L[2] * 0.85), 0, azar.randf_range(L[1] * 0.85, L[3] * 0.85)); var y: float = r.gente.alto(q)
		if y == -INF: continue
		q.y = y; d.reparte(q, true); g.place_player_at(q + Vector3.UP * 0.2, Vector3.FORWARD)
		for i in 40:
			var t := Time.get_ticks_usec(); await get_tree().physics_frame
			if i > 20: logica += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0; cuantos += 1
			lento = maxf(lento, (Time.get_ticks_usec() - t) / 1000.0) if i > 20 else lento
		var e := q + Vector3.UP * 2.2
		if R.size() / 4 % 3 == 2:      # uno de cada tres, desde una azotea
			var h: Dictionary = p.sensor.ray(q + Vector3(14, 70, 0), q + Vector3(14, 0.5, 0))
			if not h.is_empty(): e = (h.position as Vector3) + Vector3.UP * 2.2
		cam.make_current(); RenderingServer.render_loop_enabled = true
		for m in 4:
			cam.look_at_from_position(e, e + Vector3.FORWARD.rotated(Vector3.UP, TAU * m / 4.0 + 0.4) + Vector3.DOWN * 0.05)
			for i in 2: await RenderingServer.frame_post_draw
			R.append([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), e.snapped(Vector3.ONE)])
		RenderingServer.render_loop_enabled = false
	var T := R.map(func(x): return x[0]); var C := R.map(func(x): return x[1]); T.sort(); C.sort(); var i95 := int(T.size() * 0.95) - 1
	var peor: Array = R.duplicate(); peor.sort_custom(func(a, b): return a[0] > b[0])
	print("RENDIMIENTO %s vistas %d · triángulos medio %d mil, p95 %d mil, máx %d mil · órdenes medio %d, p95 %d, máx %d · texturas %d MB, mallas %d MB · lógica %.1f ms" % [z, R.size(), T.reduce(func(a, b): return a + b, 0) / T.size() / 1000, T[i95] / 1000, T[-1] / 1000, C.reduce(func(a, b): return a + b, 0) / C.size(), C[i95], C[-1],
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, logica / maxi(1, cuantos)])
	print("RENDIMIENTO peores: ", peor.slice(0, 3)); get_tree().quit()
