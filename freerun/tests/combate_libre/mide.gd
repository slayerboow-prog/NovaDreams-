extends Node
## HERRAMIENTA: por dónde pasa la hoja de la espada en cada toma (cuándo corta, hasta dónde llega y hacia qué lado)
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	game.camera.set_process(false)
	for i in 30: await get_tree().process_frame
	var h = game.rig.human
	var sk: Skeleton3D = h.skeleton
	if h.acto == null: h.acto = Actuacion.new()
	var hr := sk.find_bone("hand_r")
	var inv := sk.get_bone_global_rest(hr).affine_inverse()
	for n: String in ["index_01_r", "middle_01_r", "pinky_01_r", "thumb_01_r", "index_02_r"]:
		var b := sk.find_bone(n)
		if b >= 0: print("HUESO ", n, " en la mano: ", (inv * sk.get_bone_global_rest(b).origin).snappedf(0.001))
	var idx := inv * sk.get_bone_global_rest(sk.find_bone("index_01_r")).origin
	var pin := inv * sk.get_bone_global_rest(sk.find_bone("pinky_01_r")).origin
	var eje := (idx - pin).normalized()
	var aqui: Vector3 = game.player.global_position
	var mira := Vector3(0, 0, -1)
	var der := mira.cross(Vector3.UP)
	var tomas := ["sword_regular_a", "sword_regular_b", "sword_regular_c_rm", "sword_regular_combo", "sword_attack_rm", "one_hand_slash_combo", "sword_attack_air_vertical", "sword_dash_rm", "dual_wield_combo", "two_handed_horizontal_swing", "jump_attack"]
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--tomas="): tomas = Array(s.trim_prefix("--tomas=").split(","))
	for toma: String in tomas:
		h.acto.pon(toma, aqui, mira, 0.01, false)
		var ant := Vector3.ZERO
		var tx := ""
		var n := 0
		while not h.acto.acabada() and n < 240:
			await get_tree().process_frame
			n += 1
			var g := sk.global_transform * sk.get_bone_global_pose(hr)
			var p := g.origin + g.basis.orthonormalized() * eje * 0.95
			var v := p.distance_to(ant) * 60.0 if n > 1 else 0.0
			ant = p
			if n % 3 == 0:
				var q := p - aqui; var c: Vector3 = h.acto.sitio_ahora() - aqui
				tx += "\n   t%.2f v%4.1f  punta del %.2f der %.2f alt %.2f · cuerpo %.2f" % [h.acto.t, v, q.dot(mira), q.dot(der), q.y, c.dot(mira)]
		print("TOMA %s dura %.2f%s" % [toma, h.acto.dura(), tx])
	get_tree().quit()
