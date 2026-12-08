class_name CourseBot
extends RefCounted
## Recorre un recorrido de parkour con el personaje real, a través del mismo InputIntent que los
## controles táctiles (botonera de serie: SALTO con parkour automático y botones de mortal), y
## devuelve lo que pasó: tramos superados, meta, movimientos, recepciones y dónde se quedó.
##
## El guion de cada recorrido está en sus datos (Courses: c.bot): [z local, acción, carril x].
## Acciones: jump (SALTO), precision (SALTO andando hasta el borde), wallrun (SALTO mantenido
## junto a la pared), walljump (SALTO durante el wall run), flip_front / flip_back / flip_side
## (botón de mortal en el borde), double_front / double_back (mortal mantenido hasta dos vueltas).

var t: Node                     # tests/test_runner.gd (place, run, player, moves, landings)
var log_lines: Array = []

func _init(runner: Node) -> void:
	t = runner

func run_course(id: String, max_frames := 2400) -> Dictionary:
	var c: Dictionary = Courses.by_id(id)
	var info: Dictionary = {}
	for ci in t.game.level_info.courses:
		if ci.id == id:
			info = ci
	var player: PlayerController = t.player
	var keep_mode := Settings.trick_controls
	var keep_auto := Settings.parkour_auto
	Settings.trick_controls = 5
	Settings.parkour_auto = true
	var dir: Vector3 = Courses.dir_of(c)
	await t.place(Courses.to_world(c, Vector3(float(c.bot[0][2]), Courses.FLOOR_Y + 0.1, 3.0)), dir)
	var tracker: CourseTracker = t.game.course_tracker
	tracker.last_result = {}
	var st := {"i": 0, "lane": float(c.bot[0][2]), "phase": "", "pt": 0, "maxz": 0.0, "pitch": 0.0, "target": 0.0,
		"was_air": false, "done": false, "trace": []}
	var steps: Array = c.bot
	var frames: int = await t.run(func(i: InputIntent, f: int):
		var l := Courses.to_local(c, player.global_position)
		st.maxz = minf(st.maxz, l.z)
		i.sprint = not st.get("walk", false)
		var fwd := 0.5 if st.get("walk", false) else 1.0
		# Carril: corrige hacia la x del guion
		i.move = Vector2(clampf((st.lane - l.x) * 0.6, -0.5, 0.5), fwd)
		if f % 30 == 0:
			st.trace.append("z %.1f x %.1f y %.2f %s" % [l.z, l.x, l.y, PlayerController.STATE_NAMES[player.state]])
		var S := PlayerController.State
		match st.phase:
			"wallrun":
				i.jump_held = true
				if player.state == S.WALLRUN:
					st.phase = "on_wall"
					st.pt = f
			"on_wall":
				i.jump_held = true
				if player.state != S.WALLRUN:
					st.phase = ""
			"flip":
				# Agrupado hasta completar las vueltas pedidas; abre para caer
				st.pitch = maxf(st.pitch, absf(player.tricks.total_pitch))
				i.flip_held = player.state == S.AIR and st.pitch < st.target - 0.9
				i.tuck = i.flip_held
				# Doble: otra pulsación del mismo botón en el aire = otra vuelta
				if st.target > TAU and player.state == S.AIR and not st.get("again", false) and st.pitch > TAU * 0.45:
					i.flip_press = st.sector
					st.again = true
				if player.state == S.AIR:
					st.was_air = true
				elif st.was_air:
					st.phase = ""
		if st.i < steps.size():
			var s: Array = steps[st.i]
			var act: String = s[1]
			if act == "walljump":
				if player.state == S.WALLRUN and player.state_time > 0.42:
					i.jump_pressed = true
					st.phase = ""
					st.i += 1
				elif st.phase == "" and player.state == S.GROUND and f - st.pt > 20:
					st.i += 1           # se bajó de la pared sin saltar: sigue el guion
			elif l.z <= float(s[0]) and (player.state == S.GROUND or act == "jump" or act == "walk"):
				st.lane = float(s[2])
				match act:
					"walk":
						st.walk = true
					"jump", "precision":
						i.jump_pressed = true
						i.jump_held = true
						if act == "precision":
							st.walk = false
					"wallrun":
						i.jump_pressed = true
						i.jump_held = true
						st.phase = "wallrun"
					"flip_front", "flip_back", "flip_side", "double_front", "double_back":
						i.flip_press = {"flip_front": 2, "flip_back": -2, "flip_side": 0, "double_front": 2, "double_back": -2}[act]
						st.sector = i.flip_press
						st.again = false
						i.flip_held = true
						i.tuck = true
						st.phase = "flip"
						st.pitch = 0.0
						st.was_air = false
						st.target = TAU * (2.0 if act.begins_with("double") else 1.0)
				st.i += 1
		if not tracker.last_result.is_empty():
			st.done = true, max_frames,
		func(): return st.done or player.global_position.y < -6.0)
	await t.frames(10)
	Settings.trick_controls = keep_mode
	Settings.parkour_auto = keep_auto
	var quals: Array = t.landings.map(func(r): return r.quality)
	var missing: Array = []
	for m in c.expect:
		var ok := false
		for alt in String(m).split("|"):
			for got in t.moves:
				if String(got).begins_with(alt):
					ok = true
		if not ok:
			missing.append(m)
	return {"finished": not tracker.last_result.is_empty(), "time": float(tracker.last_result.get("time", 0.0)),
		"gates": tracker.next_gate if tracker.last_result.is_empty() else c.gates.size(),
		"moves": t.moves.duplicate(), "landings": quals, "missing": missing, "crash": "crash" in quals,
		"steps_done": st.i, "steps": steps.size(), "reached_z": st.maxz, "frames": frames, "trace": st.trace}
