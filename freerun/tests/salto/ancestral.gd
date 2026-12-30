extends Node3D
## El Ancestral, solo, para mirarlo.   -- --out=<dir> --pose=N
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.04, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.45, 0.6)
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.6, 0.7, 0)
	sol.light_color = Color(1.0, 0.85, 0.65)
	sol.light_energy = 1.6
	add_child(sol)
	var t := Time.get_ticks_msec()
	var an := Ancestral.crea(int(a.get("pose", "0")))
	add_child(an)
	print("ANCESTRAL ms ", Time.get_ticks_msec() - t, " tris ", Ancestral._hechos[int(a.get("pose", "0"))].tris)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 50
	var vistas := {"frente": [Vector3(0, 4.5, 21), Vector3(0, 6.2, 0)], "abajo": [Vector3(3, 0.6, 12), Vector3(0, 7.5, 0)], "lado": [Vector3(15, 7, 13), Vector3(0, 6.5, 0)], "cara": [Vector3(1.5, 8.2, 6.5), Vector3(0, 8.6, 0)], "mano": [Vector3(-3.5, 9.2, 6.5), Vector3(-5.6, 8.2, 2.0)]}
	for k: String in vistas:
		cam.look_at_from_position(vistas[k][0], vistas[k][1])
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(String(a.get("out", "user://")) + "/anc_%s_%s.jpg" % [a.get("pose", "0"), k], 0.9)
	get_tree().quit()
