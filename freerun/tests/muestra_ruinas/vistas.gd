extends Node3D
## Vistas fijas para ajustar el acabado (sin personaje). -- --data=<dir> --out=<dir> [--v=1,2]
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else ""
	var m := MuestraRuinas.new()
	add_child(m)
	m.optimo = a.has("optimo")
	m.build(a.data)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if a.has("optimo") else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun)
	m.ambiente(we.environment, sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60
	cam.make_current()
	var V := {"1": [Vector3(3.6, 2.4, 13.6), Vector3(-1.2, 2.6, -4)], "2": [Vector3(-3.0, 1.7, 1.2), Vector3(-7.4, 2.6, -3.2)], "3": [Vector3(-2.5, 1.7, 3.2), Vector3(6.5, 1.8, 0.2)], "4": [Vector3(-10, 1.2, 10.5), Vector3(2, -0.6, 8.5)], "5": [Vector3(-13, 12, 17), Vector3(2, 1.5, -5)], "6": [Vector3(-1.5, 1.7, -4.4), Vector3(0.5, 4.2, -14)]}
	var l := float(m.man.get("largo", 0))
	if l > 0:                                      # comparación del puente
		V = {"1": [Vector3(-l - 9, 2.6, 1.6), Vector3(0, 1.6, 0)], "2": [Vector3(-l * 0.5 + 4, -1.0, 13.0), Vector3(-l * 0.5 - 1, -2.0, 0)], "3": [Vector3(-l * 0.5 - 6 - l * 0.35, 11 + l * 0.22, 22 + l * 0.35), Vector3(-l * 0.5 + 4, -1, 0)], "4": [Vector3(-l - 1, 3.0, -17), Vector3(8, 1, 6)], "5": [Vector3(-l * 0.5, -4.2, -9), Vector3(-l * 0.5 + 7, -1.0, 1)], "6": [Vector3(4, 2.0, 5), Vector3(20, 6, -1)]}
	for k in (a.get("v", "1,2,3,4,5,6") as String).split(","):
		cam.look_at_from_position(V[k][0], V[k][1])
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/v%s.jpg" % [a.out, k], 0.92)
		print("vista ", k, " triángulos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("tris ", m.tris, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
