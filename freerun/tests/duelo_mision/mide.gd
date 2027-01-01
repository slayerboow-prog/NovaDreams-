extends Node
## HERRAMIENTA: mide cada toma de pelea para poder escribir guiones de duelo — en qué segundo llega más lejos el puño o
## el pie (ahí está el golpe, o el momento de soltar lo que se lanza), con qué miembro, a qué distancia y a qué altura.
##   godot --headless --fixed-fps 60 res://tests/duelo_mision/mide.tscn -- --tomas=punch_jab,kick_front
const TOMAS := ["punch_cross", "punch_jab", "fighting_left_jab", "fighting_right_jab", "melee_hook", "kick_front", "kick_side",
	"kick_roundhouse", "kick_spin", "kick_breach", "overhandthrow", "throw_ball", "knife_throw", "spear_throw", "grenade_throw"]

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game: Node = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	game.camera.set_process(false)
	var tomas: Array = TOMAS
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--tomas="): tomas = Array(s.trim_prefix("--tomas=").split(","))
	var r := Luchador.crea(game, "saqueador")
	var aqui: Vector3 = game.player.global_position + Vector3(6, 0, 0)
	var mira := Vector3(0, 0, -1)
	for i in 30: await get_tree().process_frame
	for toma: String in tomas:
		r.planta(aqui, mira)
		for i in 20: await get_tree().process_frame
		if not r.actua(toma, aqui, mira, 0.0, false):
			print("%-22s no está" % toma)
			continue
		var mejor := {"d": -9.0}
		var n := 0
		while n < 60 * 6 and not r.acto.acabada():
			await get_tree().process_frame
			n += 1
			for h: String in ["hand_l", "hand_r", "foot_l", "foot_r"]:
				var p := r.hueso(h) - aqui
				var d := p.dot(mira)
				if d > float(mejor.d):
					mejor = {"d": d, "t": r.acto.t, "h": h, "y": p.y, "l": p.dot(mira.cross(Vector3.UP))}
		# para la ficha: el giro con el que la toma pega de verdad y el alcance (hasta dónde llega + medio cuerpo)
		print("    ficha → \"en\": %.2f, \"alcance\": %.2f, \"giro\": %.1f, \"miembro\": \"%s\"" % [float(mejor.t), Vector2(float(mejor.d), float(mejor.get("l", 0.0))).length() + 0.22, rad_to_deg(atan2(float(mejor.get("l", 0.0)), float(mejor.d))), mejor.h])
		print("%-22s dura %.2f s · llega más lejos a los %.2f s con %s: %.2f m delante, a %.2f m de alto · el cuerpo acaba %.2f m delante" % [toma, r.acto.dura(), float(mejor.t), mejor.h, float(mejor.d), float(mejor.y), (r.sitio() - aqui).dot(mira)])
	get_tree().quit()
