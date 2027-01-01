extends Node
## Estudio para mirar las formas de cerca, con el encuadre de las láminas (cámara baja y heroica, de noche).
##   --out=DIR --w=720 --h=810 --cada=N (guarda 1 de cada N) --segundos=3 --solo=1b,1d,2b,2d --az=18
var out := "user://f"; var cada := 6; var con_titulo := false; var seg := 3.0; var solo := ["1b", "1d", "2b", "2d"]; var az := 22.0; var dist := 1.72; var alto := 0.34; var mira_y := 0.98; var fov := 60.0
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		match p[0]:
			"out": out = p[1]
			"cada": cada = int(p[1])
			"segundos": seg = float(p[1])
			"solo": solo = Array(p[1].split(","))
			"sebas": HumanModel.modelo = HumanModel.SEBAS
			"titulo": con_titulo = true
			"az": az = float(p[1])
			"dist": dist = float(p[1])
			"alto": alto = float(p[1])
			"mira": mira_y = float(p[1])
			"fov": fov = float(p[1])
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 40: await get_tree().process_frame
	for c in game.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for l in game.find_children("*", "DirectionalLight3D", true, false): (l as Node3D).visible = false
	for n: Node in game.find_children("*", "VisualInstance3D", true, false):        # fuera el mapa: solo el atleta
		if not game.rig.is_ancestor_of(n): (n as Node3D).visible = false
	var we: WorldEnvironment = game.find_children("*", "WorldEnvironment", true, false)[0]
	RenderingServer.render_loop_enabled = false
	var cam := Camera3D.new(); add_child(cam); cam.fov = fov
	var f := FormaPoder.pon(game)
	var po := PosePoder.pon(game)
	var pl: Node3D = game.rig.player
	var san: SantuarioPoder
	for s: String in solo:
		if san != null: san.queue_free()
		san = SantuarioPoder.new(); add_child(san); san.construye(s[0] == "2", s == "2d")
		we.environment = san.entorno
		po.w = 1.0; po.oscura = 1.0 if s[0] == "2" else 0.0
		f.transforma(int(s[0]), s.ends_with("d"))
		if con_titulo: TituloFusion.pon(self, int(s[0]), s.ends_with("d"), 99.0)
		var n := int(seg * 30.0)
		for i in n:
			var sk: Skeleton3D = game.rig.human.skeleton
			var fr := (sk.global_transform.basis * Vector3.BACK); fr.y = 0; fr = fr.normalized()
			var pie := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin; pie.y = minf(sk.global_position.y, pie.y)
			if i == 0:
				san.global_position = pie; san.rotation.y = atan2(fr.x, fr.z) + deg_to_rad(az)
				san.cielo.set_shader_parameter("astro", (-fr.rotated(Vector3.UP, deg_to_rad(az - 24.0)) + Vector3.UP * (0.62 if s == "2b" else 0.72)))
			cam.global_position = pie + fr.rotated(Vector3.UP, deg_to_rad(az + sin(i * 0.02) * 5.0)) * dist + Vector3.UP * alto
			cam.look_at(pie + Vector3.UP * mira_y)
			cam.make_current()
			# solo se dibuja lo que se guarda (y 4 antes): necesita --fixed-fps; quitar si el juego usa partículas de GPU
			RenderingServer.render_loop_enabled = (i % cada) >= cada - 5
			await get_tree().process_frame
			if i % cada == cada - 1:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [out, s, i], 0.94)
		if s == solo[-1]: break
		f.apaga()
		for i in 60: await get_tree().process_frame
	print("FIN ", pl.global_position)
	get_tree().quit()
