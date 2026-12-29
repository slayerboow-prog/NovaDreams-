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

## Guion que toma una ruta alternativa del generador (def.alt_routes[k]): quita los pasos de la
## sección principal que la ruta rodea y mete los de la ruta en su sitio (sin reordenar el resto:
## el guion no siempre va ordenado por z).
static func with_alt_route(bot: Array, ar: Dictionary) -> Array:
	var out: Array = []
	var put := false
	for q in bot:
		var z := float(q[0])
		if z <= float(ar.from) and not put:
			out.append_array(ar.bot)
			put = true
		if z <= float(ar.from) and z > float(ar.to):
			continue
		out.append(q)
	if not put:
		out.append_array(ar.bot)
	return out

func run_course(id: String, max_frames := int(1.3 * (2700))) -> Dictionary:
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
		"was_air": false, "done": false, "trace": [], "twists": 0, "amp": 0.0, "water": false}
	var steps: Array = c.bot
	# Circuito por tramos: el bot sigue el guion de cada tramo y, pasada la línea de final de uno,
	# gira la cámara hacia el siguiente (como haría el jugador) y sigue con su guion.
	var legs: Array = [c]
	if c.has("circuit"):
		legs = Courses.all().filter(func(k): return k.get("circuit", "") == c.circuit)
		legs.sort_custom(func(a, b): return int(a.leg) < int(b.leg))
	st.c = c
	st.leg = 0
	st.steps = steps
	var frames: int = await t.run(func(i: InputIntent, f: int):
		var l := Courses.to_local(st.c, player.global_position)
		if st.leg < legs.size() - 1 and l.z <= -float(st.c.length) + 1.0 and st.phase == "" and player.state == PlayerController.State.GROUND:
			st.leg += 1
			st.c = legs[st.leg]
			st.steps = st.c.bot
			st.i = 0
			st.lane = float(st.c.bot[0][2]) if not st.c.bot.is_empty() else 0.0
			st.walk = false
			var dn := Courses.dir_of(st.c)
			player.camera_yaw = atan2(-dn.x, -dn.z)
			l = Courses.to_local(st.c, player.global_position)
		st.maxz = minf(st.maxz, l.z)
		st.water = st.water or player.state == PlayerController.State.SWIM
		i.sprint = not st.get("walk", false)
		var fwd := (0.8 if st.get("jog", false) else 0.5) if st.get("walk", false) else 1.0
		# Carril: corrige hacia la x del guion
		var lv := Courses.basis_of(st.c).inverse() * player.velocity
		# tras el salto de pared se amortigua la vuelta al carril (sin pasarse de lado a lado)
		var damp := 0.25 if f < st.get("damp_until", 0) else 0.0
		i.move = Vector2(clampf((st.lane - l.x) * 0.6 - lv.x * damp, -0.5, 0.5), fwd)
		# Recién girada la esquina se centra en el carril antes de seguir (si no, corre contra el costado de lo que
		# viene, p. ej. la escalera maciza): afloja, y si ya está al lado de algo retrocede
		if st.leg > 0 and st.i == 0 and st.phase == "" and player.state == PlayerController.State.GROUND and absf(st.lane - l.x) > 1.0:
			var parado := Vector2(player.velocity.x, player.velocity.z).length() < 0.6
			st.atras = f + 45 if parado and f > st.get("atras", 0) + 60 else st.get("atras", 0)
			i.move = Vector2(0, -0.8) if f < st.atras else Vector2(clampf(st.lane - l.x, -0.7, 0.7), 0.35)
		if f % (10 if OS.has_environment("BOT_TRACE") else 30) == 0:
			st.trace.append("z %.1f x %.1f y %.2f %s" % [l.z, l.x, l.y, PlayerController.STATE_NAMES[player.state]])
		var S := PlayerController.State
		i.stick_twist = true
		i.kong_hold = false
		match st.phase:
			"climb":
				# Salto a la pared: agarra el borde (o trepa) y SALTO otra vez para subir
				i.jump_held = true
				i.move = Vector2(0, 0.8)
				if player.state == S.HANG and player.state_time > 0.2:
					i.jump_pressed = true
				if player.state == S.CLIMB_UP or l.y > st.climb_y0 + 1.0:
					st.climbed = true
				if st.get("climbed", false) and player.state == S.GROUND:
					st.phase = ""
			"bar":
				# Barra: colgarse, balancearse con el joystick adelante y soltar en la subida (lache)
				i.move = Vector2(0, 1) if player.state == S.HANG else Vector2(0, 0.5)
				i.sprint = false
				if player.state == S.HANG:
					st.hung = true
					var ph := float(player.hang.get("phi", 0.0))
					st.amp = maxf(st.amp, absf(ph))
					i.jump_pressed = st.amp > 0.9 and ph > 0.55 and float(player.hang.get("omega", 0.0)) > 0.0
				elif st.get("hung", false) and player.state == S.GROUND:
					st.phase = ""
				elif not st.get("hung", false) and player.state == S.GROUND:
					# salta justo antes de la barra; si se pasó por debajo, vuelve atrás
					var dz: float = l.z - st.bar_z
					if dz < 0.15:
						i.move = Vector2(0, -0.6)
					elif dz < 0.6:
						i.move = Vector2.ZERO        # salto vertical bajo la barra (como el jugador)
						i.jump_pressed = true
						i.jump_held = true
					else:
						i.move = Vector2(0, 0.5)
			"chain":
				# Combinación de suelo con la botonera: cada botón se pulsa a mitad de la habilidad
				# anterior (queda en cola hasta la recepción) y el mortal final igual (ATRÁS); para
				# un doble, otra pulsación de ATRÁS antes de despegar. El joystick suelto.
				i.move = Vector2.ZERO
				i.sprint = false
				var q: Array = st.chain_q
				if player.state == S.AIR:
					st.was_air = true
					st.pitch = maxf(st.pitch, absf(player.tricks.total_pitch))
					i.flip_held = st.pitch < st.target - 0.9
					i.tuck = i.flip_held
				elif st.was_air and player.state in [S.GROUND, S.ROLL, S.CRASH] and q.is_empty():
					st.phase = ""
				elif not q.is_empty() and player.state == S.SKILL and player.skill_serial != st.chain_serial and float(player.skill.s) > 0.5:
					var nx := String(q.pop_front())
					st.chain_serial = player.skill_serial
					if nx.begins_with("flip_") or nx.begins_with("double_"):
						i.flip_press = -2 if nx.ends_with("back") else 2
						st.target = TAU * (2.0 if nx.begins_with("double") else 1.0)
						st.dbl = nx.begins_with("double")
						st.dbl_f = f + 4
					else:
						i.skill_request = nx
				elif st.get("dbl", false) and f == int(st.dbl_f) and player.state == S.SKILL:
					i.flip_press = -2                      # otra vuelta (doble)
					st.dbl = false
			"pat":
				if player.state == S.AIR:
					st.was_air = true
					_twist(i, st)
				elif st.was_air and player.state in [S.GROUND, S.ROLL]:
					st.phase = ""
			"roll":
				# Se deja caer del borde corriendo y pulsa rodar justo antes de tocar el suelo
				if player.state == S.AIR:
					st.was_air = true
					i.action_pressed = player.velocity.y < -1.5
				elif st.was_air:
					st.phase = ""
			"kong":
				if player.state == S.VAULT or f - st.pt > 60:
					st.phase = ""
				else:
					i.kong_hold = true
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
				# Doble: otra pulsación del mismo botón nada más despegar = otra vuelta
				if st.target > TAU and player.state == S.AIR and not st.get("again", false) and st.pitch > 0.1:
					i.flip_press = st.sector
					st.again = true
				if player.state == S.AIR:
					st.was_air = true
					_twist(i, st)
				elif st.was_air:
					st.phase = ""
		if st.i < st.steps.size():
			var s: Array = st.steps[st.i]
			var act: String = s[1]
			if act == "walljump":
				if player.state == S.WALLRUN and player.state_time > 0.42:
					i.jump_pressed = true
					st.damp_until = f + 150
					st.phase = ""
					st.i += 1
				elif st.phase == "" and player.state == S.GROUND and f - st.pt > 20:
					st.i += 1           # se bajó de la pared sin saltar: sigue el guion
			elif st.phase == "" and l.z <= float(s[0]) and (player.state == S.GROUND or act in ["jump", "walk", "jog", "run"] or (act.begins_with("pat:") and st.phase == "")):
				st.lane = float(s[2])
				match act:
					"walk", "jog":
						st.walk = true
						st.jog = act == "jog"
					"jump" when _wants_kong(st.c):
						st.phase = "kong"                      # SALTO mantenido hasta apoyar las manos
						st.pt = f
						i.kong_hold = true
					"jump", "precision":
						i.jump_pressed = true
						i.jump_held = true
						if act == "precision":
							st.walk = false
					"wallrun":
						i.jump_pressed = true
						i.jump_held = true
						st.phase = "wallrun"
					"climb":
						i.jump_pressed = true
						i.jump_held = true
						st.phase = "climb"
						st.climbed = false
						st.climb_y0 = l.y
					"bar":
						st.phase = "bar"
						st.bar_z = float(s[0]) - 0.5
						st.hung = false
						st.amp = 0.0
						st.walk = false
					"run":
						st.walk = false
					"roll":
						st.phase = "roll"
						st.was_air = false
						st.walk = false
					_ when act.begins_with("chain:"):
						# chain:roundoff,bhs,flip_back · la primera habilidad sale ya (en el suelo)
						var ids := act.substr(6).split(",")
						i.skill_request = ids[0]
						st.chain_q = Array(ids).slice(1)
						st.chain_serial = -1
						st.phase = "chain"
						st.was_air = false
						st.pitch = 0.0
						st.target = TAU
						st.dbl = false
					_ when act.begins_with("pat:"):
						# Botón de truco de la botonera (mismo patrón que los botones): pat:id[+giros]
						var parts := act.substr(4).split("+")
						i.pattern = {"id": parts[0], "loops": 1}
						st.twists = int(parts[1]) if parts.size() > 1 else 0
						st.phase = "pat"
						st.was_air = false
					"flip_front", "flip_back", "flip_side", "double_front", "double_back", "flip_front_full", "flip_back_full":
						i.flip_press = {"flip_front": 2, "flip_back": -2, "flip_side": 0, "double_front": 2, "double_back": -2, "flip_front_full": 2, "flip_back_full": -2}[act]
						st.twists = 1 if act.ends_with("_full") else 0
						st.sector = i.flip_press
						if act == "flip_side" and player.state == S.GROUND:
							# como un jugador: SALTO + gesto del mortal (el botón solo, sin SALTO, es un saltito)
							i.jump_pressed = true
							i.jump_held = true
							i.flick = TouchControls.sector_dir(0)
							i.flip_press = 99
						st.again = false
						i.flip_held = true
						i.tuck = true
						st.phase = "flip"
						st.pitch = 0.0
						st.was_air = false
						st.target = TAU * (2.0 if act.begins_with("double") else 1.0)
				st.i += 1
		# El joystick es relativo a la cámara: el guion va en el marco del recorrido
		var mv := Basis(Vector3.UP, deg_to_rad(float(st.c.yaw)) - player.camera_yaw) * Vector3(i.move.x, 0, -i.move.y)
		i.move = Vector2(mv.x, -mv.z)
		if not tracker.last_result.is_empty() and (st.water or not c.get("water", false) or f - st.get("fin", f) > 150):
			st.done = true
		if not tracker.last_result.is_empty() and not st.has("fin"):
			st.fin = f, max_frames,
		func(): return st.done or player.global_position.y < -6.0)
	await t.frames(10)
	Settings.trick_controls = keep_mode
	Settings.parkour_auto = keep_auto
	var quals: Array = t.landings.map(func(r): return r.quality)
	var missing: Array = []
	var expect: Array = []
	for lg in legs:
		for m in lg.expect:
			if not m in expect:
				expect.append(m)
	for m in expect:
		var ok := false
		for alt in String(m).split("|"):
			for got in t.moves:
				if String(got).begins_with(alt):
					ok = true
		if not ok:
			missing.append(m)
	if c.get("water", false) and not st.water:
		missing.append("entrada al agua")
	return {"finished": not tracker.last_result.is_empty(), "time": float(tracker.last_result.get("time", 0.0)),
		"gates": tracker.next_gate if tracker.last_result.is_empty() else c.gates.size(), "leg": st.leg,
		"moves": t.moves.duplicate(), "landings": quals, "water": st.water, "missing": missing, "crash": "crash" in quals,
		"steps_done": st.i, "steps": steps.size(), "reached_z": st.maxz, "frames": frames, "trace": st.trace}

## Tirabuzón en el aire con la botonera: SALTO mantenido en el aire es el joystick GIRO. Se mantiene
## a la derecha hasta completar las vueltas pedidas y se suelta para que frene en el cuarto justo.
func _twist(i: InputIntent, st: Dictionary) -> void:
	var player: PlayerController = t.player
	if st.twists <= 0 or player.tricks.air_time < 0.1:
		return
	var tw := absf(float(player.tricks.total.get("twist", 0.0)))
	if tw < TAU * st.twists - 0.5:
		i.twist = 1.0
		i.twist_held = true
	else:
		st.twists = 0

## Caja delante en un recorrido que pide kong: el jugador mantiene SALTO en vez de tocarlo.
func _wants_kong(c: Dictionary) -> bool:
	if not c.expect.any(func(m): return "Kong" in String(m) and not "Gainer" in String(m) and not "Climb" in String(m)):
		return false
	var p: PlayerController = t.player
	var hv := p.horizontal_velocity()
	if hv.length() < 4.0:
		return false
	var info := p.sensor.probe_vault(p.global_position, hv.normalized(), hv.length(), p.t.vault_max_height, p.t.vault_min_height)
	return not info.is_empty() and not info.mount and float(info.depth) > 0.9
