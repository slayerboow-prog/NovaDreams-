extends Node
## La nitidez en el móvil solo baja si acelera. Se finge el reloj del juego: con ventana de 2532x1170 (xvfb-run … --resolution 2532x1170)
func _ready() -> void:
	var g = load("res://scenes/main.tscn").instantiate(); add_child(g)
	for i in 5: await get_tree().process_frame
	g.set_process(false); RenderingServer.render_loop_enabled = false
	var ok := 0
	for caso in [["procesador", 2, 12.0, 12.0], ["gráfica", 2, 12.0, 24.0], ["procesador en Baja", 0, 12.0, 12.0], ["nada, y va sobrado", 2, 60.0, 60.0], ["nada hasta 2 megapíxeles", 2, 60.0, 60.0]]:
		Settings._mobile = 1; Settings.graphics_preset = caso[1]; g.mp_modo = 1.3; g.apply_graphics()
		g._res_play_t = 0.0; g._res_cpu = false; g._res_prueba = 0.0; g._res_t = 0.0; g.mp_sobra = 0.0
		var top: float = g.res_top(); var vp := get_viewport(); vp.scaling_3d_scale = top
		for k in 40:
			var fps: float = caso[2] if vp.scaling_3d_scale > top - 0.02 else caso[3]
			if caso[0] == "nada hasta 2 megapíxeles" and vp.scaling_3d_scale > 0.83: fps = 45.0
			for q in 95: g._fps_avg = fps; g._tick_resolution(1.0 / fps if fps > 30.0 else 1.0 / 60.0)
		var fin := vp.scaling_3d_scale
		var bien: bool = is_equal_approx(fin, top)
		if caso[0] == "gráfica": bien = fin < top - 0.05
		elif caso[0] == "nada, y va sobrado": bien = fin > top + 0.15
		elif caso[0] == "nada hasta 2 megapíxeles": bien = fin > top + 0.05 and fin <= 0.83
		ok += int(bien); print("NITIDEZ [", "OK" if bien else "FAIL", "] atasco en ", caso[0], ": de ", snappedf(top, 0.01), " a ", snappedf(fin, 0.01))
	print("NITIDEZ ", ok, "/5"); get_tree().quit(0 if ok == 5 else 1)
