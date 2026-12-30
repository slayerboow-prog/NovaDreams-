extends Node
## Lo que ve el jugador en movimiento: carrera real con la cámara del juego, tamaño de iPhone. -- --lugar=x --out=dir [--escala=0.43]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # solo se dibujan las fotos (con --fixed-fps)
	var lu := ""; var out := ""; var es := 0.0; var N := 6
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--lugar="): lu = q.substr(8)
		if q.begins_with("--out="): out = q.substr(6)
		if q.begins_with("--escala="): es = float(q.substr(9))
		if q.begins_with("--n="): N = int(q.substr(4))
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	Settings._mobile = 1; Settings.graphics_preset = int(OS.get_environment("CAL")) if OS.has_environment("CAL") else 0
	var r := BcnRun.entrar(g, lu); g.set_process(false)
	for i in 60: await get_tree().physics_frame
	g.router.scripted = func(i: InputIntent, _f: int): i.move = Vector2(0, 1)
	for i in 50: await get_tree().physics_frame
	if es > 0.0: get_viewport().scaling_3d_scale = es; get_viewport().msaa_3d = 0
	print("MUEVE escala ", get_viewport().scaling_3d_scale, " msaa ", get_viewport().msaa_3d)
	g.ui.visible = false
	for k in N:
		RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; if k == 0: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/m%d.png" % k); RenderingServer.render_loop_enabled = false
	get_tree().quit()
