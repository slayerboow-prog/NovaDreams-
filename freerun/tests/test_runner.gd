extends Node
## Pruebas automáticas de gameplay. Ejecutar:
##   godot --headless --fixed-fps 60 res://tests/test_runner.tscn
## Un bot controla al personaje a través del mismo InputIntent que usan los controles
## reales, en el escenario real, y comprueba que cada mecánica funciona.

var game: Node
var player: PlayerController
var moves: Array[String] = []
var moves_seen := {}               # nombre de movimiento → veces (auditoría del catálogo)
var landings: Array = []
var bails: Array = []
var waters: Array = []
var results: Array = []
var _script: Callable
var _f := 0

## La batería entera ya no cabe en un solo proceso en los 20 minutos del servidor: se reparte en
## cuatro a la vez, por tramos seguidos de la lista de _run_all. Se ejecutan TODAS las pruebas.
const TRAMOS := [0.0, 0.3, 0.6, 0.8, 1.0]

func _tanda() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tanda="):
			return int(a.trim_prefix("tanda="))
	return -1

func _reparte() -> void:
	var casa := OS.get_environment("XDG_DATA_HOME")
	var base := OS.get_user_data_dir()
	var pids: Array[int] = []
	var logs: Array[String] = []
	for i in TRAMOS.size() - 1:
		var dir := base.path_join("tanda%d" % i)      # cada una con sus partidas guardadas
		DirAccess.make_dir_recursive_absolute(dir)
		OS.set_environment("XDG_DATA_HOME", dir)
		logs.append(dir.path_join("salida.log"))
		pids.append(OS.create_process("/bin/sh", ["-c", "exec \"$0\" --headless --fixed-fps 60 res://tests/test_runner.tscn -- tanda=%d > \"$1\" 2>&1" % i, OS.get_executable_path(), logs[i]]))
	OS.set_environment("XDG_DATA_HOME", casa)
	while pids.any(func(q): return OS.is_process_running(q)):
		OS.delay_msec(500)
		await get_tree().process_frame
	var bien := 0
	var total := 0
	var rota := false
	for i in logs.size():
		var t := FileAccess.get_file_as_string(logs[i])
		print("\n======== TANDA %d ========\n%s" % [i, t])
		var m := RegEx.create_from_string("(?m)^(\\d+)/(\\d+) pruebas de la tanda").search(t)
		if m == null:
			rota = true
			print("  FAIL Tanda %d: no llegó al final" % i)
			continue
		bien += int(m.get_string(1))
		total += int(m.get_string(2))
	print("%d/%d pruebas superadas" % [bien, total])
	get_tree().quit(1 if rota or bien < total or total == 0 else 0)

## Las pruebas de una tanda, en el orden en que están escritas en _run_all.
func _run_tanda(n: int) -> void:
	Settings.giro_in_salto = false
	Settings.parkour_auto = false
	var src: String = (get_script() as GDScript).source_code
	src = src.substr(src.find("\nfunc _run_all()"))
	src = src.substr(0, src.find("\nfunc ", 10))
	var hallo := RegEx.create_from_string("(?m)^\\t(await )?(t_\\w+)\\(\\)").search_all(src)
	var con_await := hallo.filter(func(m): return m.get_string(1) != "").size()
	var k := 0
	for m in hallo:
		if k >= int(con_await * TRAMOS[n]) and (k < int(con_await * TRAMOS[n + 1]) or n == TRAMOS.size() - 2):
			await call(m.get_string(2))
		if m.get_string(1) != "":
			k += 1

func _ready() -> void:
	var tanda := _tanda()
	if tanda < 0 and scene_file_path == "res://tests/test_runner.tscn" and OS.get_name() == "Linux":
		await _reparte()
		return
	SaveData.reset_progress_for_tests()     # atleta de nivel 1 sin atributos: el comportamiento base
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	player = game.player
	game.camera.set_process(false)
	player.camera_yaw = 0.0
	game.router.scripted = _drive
	Settings.trick_controls = 0             # las pruebas de doble joystick lo necesitan; la botonera se prueba aparte
	Settings.slow_motion = false            # la cámara lenta se prueba aparte (cambia el tiempo de física)
	Settings.twist_slowmo = false
	Settings.takeoff_cam = false
	player.move_performed.connect(func(n, _q, _i): moves.append(n))
	player.move_performed.connect(func(n, _q, _i): moves_seen[n] = int(moves_seen.get(n, 0)) + 1)
	player.landed.connect(func(r): landings.append(r))
	player.bailed.connect(func(r): bails.append(r))
	player.entered_water.connect(func(r): waters.append(r))
	if tanda >= 0:
		await _run_tanda(tanda)
	else:
		await _run_all()
	var failed := 0
	print("\n================ RESULTADOS ================")
	for r in results:
		print(("  OK   " if r[1] else "  FAIL ") + r[0] + ("" if r[1] else "   -> " + r[2]))
		if not r[1]:
			failed += 1
	print("MOVES_SEEN " + JSON.stringify(moves_seen))
	print("%d/%d pruebas %s" % [results.size() - failed, results.size(), "de la tanda" if tanda >= 0 else "superadas"])
	get_tree().quit(1 if failed > 0 else 0)

func _drive(intent: InputIntent, _frame: int) -> void:
	intent.move = Vector2.ZERO
	intent.sprint = false
	intent.jump_held = false
	intent.tuck = false
	intent.action_held = false
	intent.rot = Vector2.ZERO             # como el táctil: soltar el joystick lo devuelve al centro
	intent.twist = 0.0
	intent.twist_held = false
	intent.stick_twist = false            # cada prueba de doble joystick lo activa explícitamente
	if _script.is_valid():
		_script.call(intent, _f)
	_f += 1

func check(name: String, ok: bool, detail := "") -> void:
	results.append([name, ok, detail])
	print(("[OK]   " if ok else "[FAIL] ") + name + ("" if ok else "  " + detail))

func place(pos: Vector3, facing: Vector3, assist := 2) -> void:
	Settings.rotation_assist = assist
	_script = Callable()
	game.router.intent.kong_hold = false
	game.ui.touch.flip_page = 0            # siempre desde el primer juego de cinco trucos
	player.set_spawn(Transform3D(Basis(), pos), facing)
	player.respawn()
	player.inercia_libre = false           # las pruebas de forma del ATRÁS corriendo lo activan (sin el objeto de Origins, cae)
	player.camera_yaw = atan2(-facing.x, -facing.z)
	moves.clear(); landings.clear(); bails.clear(); waters.clear()
	await frames(20)
	moves.clear(); landings.clear()

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Ejecuta un guion de entrada hasta que cond() sea cierta o pasen max_frames.
func run(script: Callable, max_frames: int, cond := Callable()) -> int:
	_f = 0
	_script = script
	for i in max_frames:
		await get_tree().physics_frame
		if cond.is_valid() and player.jump_load <= 0.0 and cond.call():      # flexionando para saltar, el movimiento aún no ha empezado
			_script = Callable()
			return i
	_script = Callable()
	return max_frames

func S(): return PlayerController.State

# ------------------------------------------------------------------ pruebas

func _run_all() -> void:
	Settings.giro_in_salto = false         # casi todas usan el joystick GIRO aparte (t_giro_in_salto prueba la opción)
	Settings.parkour_auto = false          # las pruebas antiguas usan botones y gestos (t_parkour_auto prueba el automático)
	await t_parkour_auto()
	await t_manda_el_frente()
	await t_locomotion()
	await t_sprint_mocap()
	await t_slide()
	await t_rendija()
	await t_slide_lane()
	await t_precise_move()
	await t_jump()
	await t_backflip()
	await t_frontflip_cork()
	await t_tuck_grab()
	await t_skin_body()
	await t_twist_wrap()
	await t_ground_flick_buffer()
	await t_overrotation_crash()
	await t_speed_vault()
	await t_kong_vault()
	await t_suciedad()
	await t_musica()
	t_memoria_web()
	await t_kong_hands()
	await t_no_magic_after_vault()
	await t_flip_distance()
	await t_wall_run()
	await t_ledge_climb()
	await t_drop_hard_vs_roll()
	await t_reference_landings()
	await t_precision()
	await t_water()
	await t_touch()
	await t_dual_stick()
	await t_new_controls()
	await t_wheel_twist()
	await t_axe()
	await t_twist_halves()
	await t_touch_ghost_finger()
	await t_roundoff_queue()
	await t_twist_fit()
	await t_tirabuzon_atras()
	await t_batida_tirabuzon()
	await t_dobles_encadenados()
	await t_mortal_en_su_centro()
	await t_park_result_touch()
	await t_drop_distances()
	await t_perf_meter()
	await t_plain_flip_tucked()
	await t_chain_piru()
	await t_twist_shape()
	await t_sideflip_air()
	await t_cartwheel_mocap()
	await t_wheel_no_twist()
	await t_touch_layout()
	await t_ring_buttons()
	await t_salto_giro_sticks()
	await t_gesture_patterns()
	await t_human_model()
	await t_wrist_reset()
	await t_candado()
	await t_kong_recepcion()
	await t_rodillas()
	await t_vuelta_inercia()
	await t_pasada()
	await t_rodar_pisa()
	await t_giro_camara()
	t_cara_musculos()
	await t_air_control()
	await t_ritmo_mortales()
	await t_lateral_apoyo()
	await t_levanta_pies()
	await t_mortal_columnas()
	await t_one_foot_replay_cameras()
	await t_twist_layout_tuck()
	await t_chutada()
	await t_chutada_diagonal()
	await t_salto_arrows()
	await t_plancha()
	await t_cuerpo_vivo()
	await t_colgado_vivo()
	await t_parado_vivo()
	await t_ya_saltado()
	await t_sale_de_prueba()
	await t_mortal_avance()
	await t_doble_dominado()
	await t_pulso_giro()
	await t_sube_pies()
	await t_mortal_con_salto()
	await t_poste_barra()
	await t_agarres_de_verdad()
	await t_gesture_layout()
	t_movil()
	t_encargos()
	t_suelta_guiones()
	await t_heroe_rodilla()
	await t_cuerpo_base()
	await t_twist_zones()
	await t_chutada_walls()
	await t_double_presses()
	await t_parkour_move_stick()
	await t_vault_gestures()
	await t_parkour_gesture_shapes()
	await t_precision_long_jump()
	await t_kong_precision()
	await t_auto_quality_mobile()
	await t_beach_buoy()
	await t_open_world()
	await t_districts()
	await t_env_tricks()
	await t_feel_fixes()
	await t_run_arms()
	await t_idle_alive()
	await t_control_editor()
	await t_giro_in_salto()
	await t_competitive()
	await t_elastic_body()
	await t_mixamo_clips()
	await t_park()
	await t_slow_motion()
	await t_edge_and_takeoff()
	await t_smooth_visual()
	await t_bar_hang_swing()
	await t_bar_moves()
	await t_barra_gimnasia()
	await t_bar_release()
	await t_rail_precision_land()
	await t_rail_and_bar_side()
	await t_rail_more()
	await t_flick_tuck_after_twist()
	await t_flip_wall_to_wall()
	await t_post_precision()
	t_safe_save()
	await t_progression()
	await t_rpg()
	await t_battle_pass()
	await t_course_countdown()
	await t_cinematic_camera()
	await t_city_bar()
	await t_stair_assist()
	await t_crowd()
	await t_world_map()
	await t_map_interactive()
	await t_map_real_touch()
	await t_map_modes()
	await t_trampolines()
	await t_air_giro_queue()
	await t_air_giro_double()
	await t_dive()
	await t_stick_and_flip_over()
	await t_slots()
	await t_camera_narrow()
	await t_neon_props()
	await t_dive_hold_touch()
	await t_no_clipping()
	await t_air_flip_button()
	await t_multi_flips()
	await t_one_foot_chain()
	await t_perfect_bonus()
	await t_no_runaway_flips()
	await t_kong_gainer_plancha()
	await t_gym()
	await t_air_twist_control()
	await t_hang_thin_wall()
	await t_flip_rules()
	await t_flip_over_fence()
	await t_double_shape()
	await t_knee_probe()
	await t_hang_no_clip()
	await t_mocap_backflip()
	await t_mocap_cmu_flips()
	await t_landing_feel()
	await t_new_tricks()
	await t_gestures()
	await t_ground_skills()
	await t_chains()
	await t_cork_piru()
	await t_vault_variants()
	await t_vault_hands()
	await t_combo_logic()
	await t_flow()
	await t_camera_spring_hitch()
	await t_camera()
	await t_spanish_names()
	await t_glyphs()
	await t_respawn_repeat()
	await t_modes()
	await t_courses()
	await t_procgen()
	t_level_designer()
	await t_modalities()
	await t_origins()
	await t_challenge_park()

func t_locomotion() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"max": 0.0, "early": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		if f == 40: st.early = player.speed()
		st.max = maxf(st.max, player.speed()), 130)
	check("Carrera: velocidad acumulada (a 0,65 s ya sale lanzado y aún no es sprint completo)", st.early > 3.4 and st.early < player.t.sprint_speed * 0.98, "vel 0,65 s %.2f" % st.early)
	check("Carrera: alcanza sprint corriendo recto", st.max > player.t.sprint_speed * 0.95 and player.momentum > 0.95, "vel max %.2f momentum %.2f" % [st.max, player.momentum])
	check("Carrera: sigue en el suelo", player.state == PlayerController.State.GROUND, PlayerController.STATE_NAMES[player.state])
	await run(func(i, f): i.move = Vector2(0, 0.6), 40)
	check("Carrera: desacelera a trote", player.speed() < player.t.run_speed * 1.05 and player.speed() > 2.2, "vel %.2f" % player.speed())
	var f0 := player.facing
	await run(func(i, f): i.move = Vector2(1, 0), 40)
	check("Giro: cambia orientación", f0.angle_to(player.facing) > 1.0, "ángulo %.2f" % f0.angle_to(player.facing))
	await run(func(i, f): pass, 40)
	check("Frenado: se detiene", player.speed() < 0.2, "vel %.2f" % player.speed())
	check("Frenado: pierde la carrera acumulada", player.momentum < 0.3, "momentum %.2f" % player.momentum)
	# Desde parado hacia atrás: gira sobre sí mismo antes de acelerar (no sale disparado de espaldas)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var pv := {"spd": 0.0, "ang": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, -1)
		if f == 7:
			pv.spd = player.speed(); pv.ang = player.facing.angle_to(Vector3.BACK), 55)
	check("Giro sobre sí mismo: primero se orienta y luego acelera", pv.spd < 2.0 and player.facing.angle_to(Vector3.BACK) < 0.3 and player.speed() > 3.2,
		"a 0,12 s vel %.2f ang %.2f · final vel %.2f" % [pv.spd, pv.ang, player.speed()])

## Esprint de captura real (Mixamo "Sprint"): a velocidad de sprint la pose de carrera es la del
## esprint capturado (rodillas altas), y al trote no entra.
## SLIDE: corriendo hacia una viga baja (paso libre por debajo de ~1 m) se desliza solo por debajo,
## pasa al otro lado y se levanta corriendo; con una barra alta o una caja no se desliza.
func _slide_beam(bottom: float, size := Vector3(2.4, 0.3, 0.3), y_center := -1.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = size
	col.shape = bs
	b.add_child(col)
	b.position = Vector3(-35, y_center if y_center >= 0.0 else bottom + size.y * 0.5, 26)
	game.add_child(b)
	return b

func t_slide() -> void:
	check("Slide: captura cargada", game.rig.slide_clip != null and game.rig.slide_clip.frame_count() > 60, "")
	var beam := _slide_beam(1.02)
	await frames(2)
	await place(Vector3(-35, 0.1, 36), Vector3.FORWARD)
	var st := {"slid": false, "low": 9.0, "h": 9.0, "manos": 0, "pie": Vector3.INF, "corre": 0.0, "roza": 9.0}
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		if player.state == PlayerController.State.GROUND and not st.slid and game.rig.human.choque and not game.rig.human.choque.recibe.is_empty(): st.manos += 1
		if player.state == PlayerController.State.SLIDE:
			_munecas_malla(st)
			var sk2: Skeleton3D = game.rig.human.skeleton
			for b in sk2.get_bone_count():
				var qb: Vector3 = (sk2.global_transform * sk2.get_bone_global_pose(b)).origin
				if absf(qb.z - beam.global_position.z) < 0.15: st.roza = minf(st.roza, 1.02 - qb.y)
			# la cabeza entera (coronilla y cara), también contra el canto del muro al entrar y al salir
			var ca: Transform3D = sk2.global_transform * sk2.get_bone_global_pose(sk2.find_bone("Head"))
			for w: float in [0.02, 0.12]:
				var qc := ca * Vector3(0, w, 0)
				if absf(qc.z - beam.global_position.z) < 0.15 + 0.11: st.roza = minf(st.roza, 1.02 - 0.11 - qc.y)
		if player.state == PlayerController.State.SLIDE and player.slide_exit_t >= 0.0 and player.global_position.distance_to(player.slide_exit_p) < 0.95:      # mientras pisa; luego despega
			var sk: Skeleton3D = game.rig.human.skeleton
			var q: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + ("l" if game.rig._desliza > 0.0 else "r")))).origin
			if st.pie == Vector3.INF and player.state_time - player.slide_exit_t > 0.03: st.pie = q
			elif st.pie != Vector3.INF: st.corre = maxf(st.corre, Vector2(q.x - st.pie.x, q.z - st.pie.z).length())
		if player.state == PlayerController.State.SLIDE:
			st.slid = true
			st.h = minf(st.h, player._cap.height)
			st.low = minf(st.low, game.rig.get_node("Hips").global_position.y - player.global_position.y if game.rig.has_node("Hips") else 0.0), 200,
		func(): return player.global_position.z < 22.0 and player.state == PlayerController.State.GROUND)
	check("Slide: entra solo corriendo hacia la viga baja y pasa por debajo", st.slid and "Slide" in moves and player.global_position.z < 23.0,
		"z %.2f %s %s" % [player.global_position.z, moves, PlayerController.STATE_NAMES[player.state]])
	check("Slide: cápsula baja debajo (%.2f m) y de pie al salir (%.2f m)" % [st.h, player._cap.height],
		st.h <= 1.0 and is_equal_approx(player._cap.height, PlayerController.CAPSULE_HEIGHT), "")
	check("Slide: llega corriendo normal, sin adelantar las manos como contra una pared (%d fotogramas)" % st.manos, st.manos == 0, "")
	check("Slide: ni la mano levantada ni la cabeza tocan la viga (%.0f cm)" % (st.roza * 100.0), st.roza > 0.02 and st.roza < 2.0, "")
	check("Slide: se levanta sobre el pie de delante, que no resbala (%.0f cm)" % (st.corre * 100.0), st.corre < 0.06, "")
	check("Slide: las muñecas no se doblan más de lo humano (%.0f°) y la mano roza el suelo con la palma" % st.dobla, st.dobla < 60.0 and st.get("roza_n", 0) > 5 and st.palma < -0.2 and st.palma_s / st.roza_n < -0.5, str(st))
	check("Slide: sale corriendo (%.1f m/s)" % player.speed(), player.speed() > 3.0 and player.state == PlayerController.State.GROUND, "")
	beam.queue_free()
	# Barra alta (pasa de pie) y caja (se salta, no se desliza): no hay slide
	for cfg in [[2.0, Vector3(2.4, 0.3, 0.3), -1.0], [0.0, Vector3(2.4, 1.0, 0.6), 0.5]]:
		var o := _slide_beam(cfg[0], cfg[1], cfg[2])
		await frames(2)
		await place(Vector3(-35, 0.1, 36), Vector3.FORWARD)
		var s2 := {"slid": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			s2.slid = s2.slid or player.state == PlayerController.State.SLIDE, 110)
		check("Slide: no se desliza %s" % ("bajo una barra alta" if cfg[0] > 1.5 else "contra una caja"), not s2.slid, "")
		o.queue_free()
	await frames(2)

## Lo que se dobla cada muñeca en la malla (grados, 0 = recta) y la palma de la mano más baja
func _munecas_malla(st: Dictionary) -> void:
	var sk: Skeleton3D = game.rig.human.skeleton
	for sd in ["l", "r"]:
		var h := sk.get_bone_global_pose(sk.find_bone("hand_" + sd))
		var a := h.origin - sk.get_bone_global_pose(sk.find_bone("lowerarm_" + sd)).origin
		var b := sk.get_bone_global_pose(sk.find_bone("middle_01_" + sd)).origin - h.origin
		st.dobla = maxf(st.get("dobla", 0.0), rad_to_deg(a.angle_to(b)))
		if (sk.global_transform * h.origin).y < 0.13:
			st.roza_n = st.get("roza_n", 0) + 1
			var pn: float = (sk.global_transform.basis.orthonormalized() * game.rig.human._palma(h.basis, sd)).y
			st.palma = maxf(st.get("palma", -1.0), pn)                # el peor fotograma: nunca de dorso
			st.palma_s = st.get("palma_s", 0.0) + pn

## RENDIJA: muro abajo, muro arriba y 50 cm entre los dos.
func t_rendija() -> void:
	for cfg: Array in [[0.0, false, "a ras de suelo, sola", 1.6], [0.8, true, "gruesa a 80 cm, con SALTO", 1.6], [1.1, true, "gruesa a 1,1 m, con SALTO", 1.6],
			[0.8, true, "fina a 80 cm, de cabeza", 0.45], [1.1, true, "fina a 1,1 m, de cabeza", 0.45], [0.8, false, "a 80 cm sin pedirlo", 0.45]]:
		var bajo: float = cfg[0]
		var gr: float = cfg[3]
		var fina := bajo > 0.0 and gr < 0.9
		moves.clear()
		var muros := [_slide_beam(bajo + 0.5, Vector3(2.4, 1.6, gr))]
		if bajo > 0.0:
			muros.append(_slide_beam(0.0, Vector3(2.4, bajo, gr), bajo * 0.5))
		await frames(2)
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var st := {"ya": false, "abajo": 9.0, "arriba": 9.0, "gira": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			if cfg[1] and not st.ya and player.global_position.z < 28.6:
				i.jump_pressed = true; st.ya = true
			if player.state != PlayerController.State.VAULT:
				return
			_munecas_malla(st)
			var sk = game.rig.human.skeleton
			for b in sk.get_bone_count():
				var q: Vector3 = (sk.global_transform * sk.get_bone_global_pose(b)).origin
				if absf(q.z - 26.0) < gr * 0.5 and sk.get_bone_name(b) != "Root":      # la raíz no mueve piel
					st.abajo = minf(st.abajo, q.y - bajo)
					st.arriba = minf(st.arriba, bajo + 0.5 - q.y - (0.11 if sk.get_bone_name(b).to_lower() == "head" else 0.04 if "arm" in sk.get_bone_name(b) else 0.0)), 230,
			func(): return player.global_position.z < (19.5 if fina else 21.9))
		var pasa := player.global_position.z < 23.5 and ("Slot Dive" if fina else "Slot Slide") in moves and (not fina or "Dive Roll" in moves)
		if String(cfg[2]).ends_with("sin pedirlo"):
			check("Rendija %s: no pasa sola" % cfg[2], not pasa, "")
		else:
			check("Rendija de 50 cm %s: pasa y sale corriendo (%.1f m/s)" % [cfg[2], player.speed()], pasa and player.state == PlayerController.State.GROUND and player.speed() > 4.0,
				"z %.2f %s" % [player.global_position.z, moves])
			check("Rendija de 50 cm %s: las muñecas no se doblan más de lo humano (%.0f°)" % [cfg[2], st.dobla], st.dobla < (85.0 if fina else 60.0) and (bajo > 0.0 or st.get("roza_n", 0) > 5), str(st))
			check("Rendija de 50 cm %s: ni manos ni cabeza ni ropa tocan los muros (%.0f y %.0f cm)" % [cfg[2], st.abajo * 100.0, st.arriba * 100.0], st.abajo > (0.02 if bajo > 0.0 else 0.0) and st.arriba > 0.015, "")
		for m in muros:
			m.queue_free()
	await frames(2)

## Calle de SLIDE de la Academia: corriendo recto pasa por debajo de las tres vigas deslizándose.
func t_slide_lane() -> void:
	var sl: Dictionary = game.level_info.get("slide_lane", {})
	check("Slide: calle de la Academia construida", not sl.is_empty(), "")
	if sl.is_empty():
		return
	var a: Vector3 = sl.start
	var b: Vector3 = sl.end
	var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var total := Vector2(b.x - a.x, b.z - a.z).length()
	await place(a, dir)
	var st := {"n": 0, "was": false}
	var past := func() -> float: return Vector3(player.global_position.x - a.x, 0, player.global_position.z - a.z).dot(dir)
	await run(func(i, f):
		var y := player.camera_yaw
		i.move = Vector2(dir.dot(Vector3(cos(y), 0, -sin(y))), dir.dot(Vector3(-sin(y), 0, -cos(y))))
		i.sprint = true
		var now := player.state == PlayerController.State.SLIDE
		if now and not st.was: st.n += 1
		st.was = now, 400,
		func(): return past.call() > total and player.state == PlayerController.State.GROUND)
	st.n = moves.count("Slide")
	check("Slide: pasa las 3 vigas de la Academia deslizándose (%d slides)" % st.n,
		st.n == 3 and past.call() > total - 0.5, "avanza %.1f/%.1f %s" % [past.call(), total, moves])

func t_sprint_mocap() -> void:
	var rig: BodyRig = game.rig
	check("Esprint capturado cargado", rig.loco.has("sprint") and float(rig.loco.sprint.speed) > 5.5, str(rig.loco.keys()))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"mix": 0.0, "knee": 0.0, "trot_mix": 1.0}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		if f > 60:
			st.mix = maxf(st.mix, rig.last_sprint_mix)
			st.knee = maxf(st.knee, maxf((rig.pose.hip_l as Vector3).x, (rig.pose.hip_r as Vector3).x)), 110)
	await run(func(i, f):
		i.move = Vector2(0, 0.45)
		if f > 50: st.trot_mix = minf(st.trot_mix, rig.last_sprint_mix), 80)
	check("Esprint: a toda velocidad manda la captura (peso %.2f) con rodillas altas (cadera %.0f°)" % [st.mix, rad_to_deg(st.knee)], st.mix > 0.3 and st.knee > 0.9, "")
	check("Esprint: al trote no entra (peso %.2f)" % st.trot_mix, st.trot_mix < 0.05, "")

func t_jump() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var y0 := player.global_position.y
	var st := {"peak": y0, "left": false}
	var n := await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		st.peak = maxf(st.peak, player.global_position.y)
		st.left = st.left or player.state == PlayerController.State.AIR, 120,
		func(): return st.left and player.state == PlayerController.State.GROUND)
	var peak: float = st.peak
	var left: bool = st.left
	check("Salto: despega y aterriza", left and player.state == PlayerController.State.GROUND, "estado %s" % PlayerController.STATE_NAMES[player.state])
	check("Salto en el sitio: altura realista ~0,4-0,85 m (gravedad real)", peak - y0 > 0.4 and peak - y0 < 0.85, "altura %.2f" % (peak - y0))
	check("Salto: aterrizaje registrado limpio", landings.size() > 0 and landings[-1].quality == "perfect", str(landings))
	check("Salto en el sitio: tiempo de vuelo realista (~0,6 s con gravedad real)", n > 30 and n < 60, "frames %d" % n)
	# Tope de 1,6 m: aunque un impulso pida mucho más (enlaces, bonus, carga...), no sube más
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var cap := {"y0": player.global_position.y, "peak": player.global_position.y, "kick": false}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.jump_held = true
		if player.state == PlayerController.State.AIR and not cap.kick:
			player.velocity.y = 15.0; cap.kick = true
		cap.peak = maxf(cap.peak, player.global_position.y), 200,
		func(): return cap.kick and player.state == PlayerController.State.GROUND)
	check("Gravedad real (%.2f m/s²) y ningún salto sube más de 1,6 m (%.2f m con un impulso de 15 m/s)" % [player.t.gravity, cap.peak - cap.y0],
		absf(player.t.gravity - 9.81) < 0.01 and cap.peak - cap.y0 <= 1.66 and cap.peak - cap.y0 > 1.4, "")

func t_backflip() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if f == 3 else Vector2.ZERO
		i.tuck = f >= 3 and f < 10, 120,
		func(): return player.state == PlayerController.State.GROUND and _f > 16)
	check("Backflip: reconocido", "Backflip" in moves, str(moves))
	check("Backflip: aterrizaje no fallido", landings.size() > 0 and landings[-1].quality != "crash", str(landings.map(func(l): return l.quality)))
	# Desde carrera = Gainer
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	player.inercia_libre = true
	await run(func(i, f):
		i.move = Vector2(0, 1)
		i.jump_pressed = f == 30
		i.jump_held = f >= 30
		i.flick = Vector2(0, -1) if f == 33 else Vector2.ZERO, 140,
		func(): return _f > 40 and player.state == PlayerController.State.GROUND)
	check("Gainer: backflip en carrera", "Gainer" in moves, str(moves))

func t_frontflip_cork() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(0, 1) if f == 2 else Vector2.ZERO, 120,
		func(): return player.state == PlayerController.State.GROUND and _f > 16)
	check("Frontflip: reconocido", "Frontflip" in moves, str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		i.jump_pressed = f == 30
		i.jump_held = f >= 30
		i.flick = Vector2(0.7, -0.7) if f == 32 else Vector2.ZERO
		i.tuck = f >= 32 and f < 40, 160,
		func(): return _f > 40 and player.state == PlayerController.State.GROUND)
	check("Cork: backflip + tirabuzón (gesto diagonal)", "Cork" in moves, str(moves) + " " + str(landings.map(func(l): return [l.quality, int(l.error)])))
	# Mortal lateral
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(1, 0) if f == 2 else Vector2.ZERO, 120,
		func(): return player.state == PlayerController.State.GROUND and _f > 16)
	check("Sideflip: reconocido", "Sideflip" in moves, str(moves))

func t_ground_flick_buffer() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f): i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO, 30)
	check("Gesto en suelo sin salto: no salta (es cámara)", player.state == PlayerController.State.GROUND and moves.is_empty(),
		PlayerController.STATE_NAMES[player.state])
	await run(func(i, f):
		i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.jump_pressed = f == 8
		i.jump_held = f >= 8, 120,
		func(): return _f > 24 and player.state == PlayerController.State.GROUND)
	check("Gesto y salto en <0,25 s: backflip desde el despegue", "Backflip" in moves, str(moves))
	var fb: Feedback = game.get_node("Feedback")
	check("Audio: efectos sintetizados", fb.sounds.size() >= 9 and fb.sounds.step.data.size() > 1000, str(fb.sounds.keys()))

func t_overrotation_crash() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD, 0)  # modo Pro
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if f == 2 else Vector2.ZERO
		i.tuck = f >= 2, 200,
		func(): return player.state == PlayerController.State.CRASH or (player.state == PlayerController.State.GROUND and _f > 16))
	check("Pro: girar de más penaliza (forzado o caída)", landings.size() > 0 and landings[-1].quality in ["sloppy", "crash"],
		"estado %s, landings %s" % [PlayerController.STATE_NAMES[player.state], str(landings.map(func(l): return [l.quality, int(l.error)]))])
	await run(func(i, f): pass, 120, func(): return player.state == PlayerController.State.GROUND)
	check("Caída: se levanta y recupera control", player.state == PlayerController.State.GROUND, PlayerController.STATE_NAMES[player.state])
	# Pro: soltar a tiempo = aterrizaje correcto
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD, 0)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if f == 2 else Vector2.ZERO
		i.tuck = f >= 2 and player.tricks.total_pitch < deg_to_rad(250), 200,
		func(): return player.state == PlayerController.State.CRASH or (player.state == PlayerController.State.GROUND and _f > 16))
	check("Pro: abrir a tiempo aterriza el backflip", "Backflip" in moves, str(moves) + str(landings.map(func(l): return [l.quality, int(l.error)])))

func _run_at_obstacle(start: Vector3, stick: float, sprint: bool, jump_z: float) -> void:
	await place(start, Vector3.FORWARD)
	var st := {"pressed": false}
	await run(func(i, f):
		i.move = Vector2(0, stick); i.sprint = sprint
		i.jump_pressed = not st.pressed and player.global_position.z <= jump_z
		st.pressed = st.pressed or i.jump_pressed, 200,
		func(): return st.pressed and _f > 16 and player.state == PlayerController.State.GROUND)

## El kong se pide como en el juego: SALTO mantenido mientras se llega corriendo (a tope, pulsar SALTO da pasavallas o reverso).
func _kong_at_obstacle(start: Vector3, stick: float, sprint: bool) -> void:
	await place(start, Vector3.FORWARD)
	var st := {"v": false}
	await run(func(i, f):
		i.move = Vector2(0, stick); i.sprint = sprint
		st.v = st.v or player.state == PlayerController.State.VAULT
		i.kong_hold = f > 8 and not st.v, 200,
		func(): return st.v and _f > 16 and player.state == PlayerController.State.GROUND)

func t_speed_vault() -> void:
	await _run_at_obstacle(Vector3(0, 0.1, 2), 0.8, false, -4.85)
	check("Speed Vault: reconocido", "Speed Vault" in moves or "Step Vault" in moves, str(moves))
	check("Speed Vault: supera el muro", player.global_position.z < -6.5, "z %.2f" % player.global_position.z)
	check("Speed Vault: conserva velocidad", player.speed() > 4.5, "vel %.2f" % player.speed())

## Kong: cada mano en su lado (la izquierda nunca pasa a la derecha) y, en el apoyo, los dedos
## miran hacia delante, no hacia la otra mano. Se hace tras un Speed Vault para que una muñeca
## doblada de un apoyo anterior no se arrastre al kong.
## Sin «salto mágico»: pulsar SALTO otra vez mientras se pasa una caja no lanza al atleta por los
## aires al soltarla (antes salía un salto completo a casi 8 m/s y parecía que volaba).
func t_no_magic_after_vault() -> void:
	var old := Settings.parkour_auto
	Settings.parkour_auto = true
	var b := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(0.9, 0.9, 0.9)
	col.shape = bs
	b.add_child(col)
	b.position = Vector3(-35, 0.45, 22)
	game.add_child(b)
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var st := {"p": 0, "t": 0.0, "vault": false, "maxy_after": 0.0, "out": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		var press := false
		if st.p == 0 and player.global_position.z <= 23.9:
			press = true; st.p = 1
		elif st.p == 1:
			st.t += 1.0 / 60.0
			if st.t > 0.45:
				press = true; st.p = 2
		i.jump_pressed = press
		if player.state == PlayerController.State.VAULT:
			st.vault = true
		elif st.vault:
			st.out = true
			st.maxy_after = maxf(st.maxy_after, player.global_position.y), 200,
		func(): return st.out and player.state == PlayerController.State.GROUND)
	b.queue_free()
	Settings.parkour_auto = old
	check("Vault: pasa la caja", st.vault and player.global_position.z < 21.0, "z %.2f" % player.global_position.z)
	check("Vault: SALTO en el apoyo no hace volar al salir", st.maxy_after < 0.7, "altura tras la caja %.2f m" % st.maxy_after)

func t_kong_hands() -> void:
	await _run_at_obstacle(Vector3(0, 0.1, 2), 0.8, false, -4.85)
	var st := {"pressed": false, "gap": 9.0, "fwd": 9.0, "n": 0}
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		st.pressed = st.pressed or player.state == PlayerController.State.VAULT
		i.kong_hold = f > 8 and not st.pressed
		if player.state == PlayerController.State.VAULT:
			var sk: Skeleton3D = game.rig.human.skeleton
			var bp := func(n: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin
			var right := player.facing.cross(Vector3.UP).normalized()
			st.gap = minf(st.gap, ((bp.call("hand_r") - bp.call("hand_l")) as Vector3).dot(right))
			var hl := float(game.rig.contact_w.get("hl", 0.0))
			if hl > 0.05 and hl <= 0.9:           # llegando a la caja (a tope el kong es más corto: se mide por el apoyo, no por el reloj)
				st["llega"] = minf(st.get("llega", 9.0), ((bp.call("middle_01_l") - bp.call("hand_l")) as Vector3).normalized().dot(player.facing))
			if float(game.rig.contact_w.get("hl", 0.0)) > 0.9:      # las manos pisan la caja
				st.n += 1
				for sd in ["l", "r"]:
					var d: Vector3 = ((bp.call("middle_01_" + sd) - bp.call("hand_" + sd)) as Vector3).normalized()
					st.fwd = minf(st.fwd, d.dot(player.facing)), 200,
		func(): return st.pressed and _f > 16 and player.state == PlayerController.State.GROUND)
	check("Kong: cada mano en su lado, sin cruzarse (separación mín %.2f m)" % st.gap, "Kong Vault" in moves and st.gap > 0.2, str(moves))
	check("Kong: en el apoyo los dedos miran al frente (mín %.2f)" % st.fwd, st.n >= 3 and st.fwd > 0.8 and st.get("llega", 0.0) > 0.2, "frames %d, llegando %.2f" % [st.n, st.get("llega", 0.0)])

func t_suciedad() -> void:
	var su: Suciedad = game.suciedad
	su.limpiar()
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	await frames(20)
	var niveles := []
	for k in 3:                                         # voltereta tras voltereta en la arena
		su.manchar("arena")
		niveles.append(su.nivel())
	check("Suciedad: tres volteretas en la arena → niveles 1, 2 y 3", niveles == [1, 2, 3], str(niveles))
	su.manchar("arena")
	check("Suciedad: no pasa del nivel 3", su.nivel() == 3 and su.cantidad <= 3.0, str(su.cantidad))
	su.limpiar()
	su.manchar("limpia")
	check("Suciedad: las colchonetas no manchan", su.nivel() == 0)
	su.manchar("hormigon")
	var horm := su.cantidad
	check("Suciedad: el hormigón mancha menos que la arena", horm > 0.0 and horm < 1.0, "%.2f" % horm)
	# Voltereta de verdad en el suelo de la ciudad
	su.limpiar()
	player._start_roll(false)
	await frames(3)
	check("Suciedad: una voltereta real mancha la ropa", su.nivel() >= 1, "%s %.2f" % [su.superficie(), su.cantidad])
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	su.cantidad = 2.0
	su.quieto = 0.0
	var ini := -1
	var fin := -1
	for k in 600:
		await frames(1)
		if ini < 0 and su.sacude >= 0.0: ini = k
		if ini >= 0 and su.cantidad <= 0.0:
			fin = k
			break
	check("Suciedad: 3 s quieto y empieza a sacudirse", ini >= 170 and ini <= 230, "fotograma %d" % ini)
	check("Suciedad: al terminar de sacudirse queda limpio", fin > ini and su.nivel() == 0, "fotograma %d" % fin)
	su.limpiar()
	su.cantidad = 2.0
	su.quieto = 2.95
	await frames(20)
	var sac: bool = su.sacude >= 0.0
	await run(func(i, f): i.move = Vector2(0, 1.0), 30, func(): return false)
	check("Suciedad: si se mueve a medias, deja de sacudirse y sigue sucio", sac and su.sacude < 0.0 and su.nivel() == 2, "%s %d" % [sac, su.nivel()])
	su.limpiar()

## Safari en iPhone cierra la pestaña si la página gasta demasiada memoria: que no vuelvan los derroches ya quitados.
func t_memoria_web() -> void:
	var laminas := {}
	for l: Label3D in game.find_children("*", "Label3D", true, false):
		laminas[[l.font, l.font_size]] = true
		if l.outline_size > 0:
			laminas[[l.font, l.font_size, l.outline_size]] = true
	check("Memoria: los rótulos 3D comparten láminas de letras", laminas.size() <= 10, str(laminas.size()))
	var c := ConfigFile.new()
	c.load("res://export_presets.cfg")
	var pre := {}
	for i in 12:
		if c.has_section("preset.%d" % i):
			pre[c.get_value("preset.%d" % i, "name")] = "preset.%d" % i
	for par in [["Web", false, true], ["Web PC", true, false]]:
		var q: String = pre.get(par[0], "")
		check("Memoria: el paquete «%s» lleva las texturas de un solo tipo y sin la música" % par[0], q != "" \
			and c.get_value(q + ".options", "vram_texture_compression/for_desktop") == par[1] \
			and c.get_value(q + ".options", "vram_texture_compression/for_mobile") == par[2] \
			and "assets/music/*" in String(c.get_value(q, "exclude_filter")), q)
	for n in ["menu", "accion"]:
		check("Memoria: la canción «%s» va junto a la página" % n, FileAccess.file_exists("res://web/musica/%s.mp3" % n))
	check("Memoria: esas canciones no entran además en el juego", FileAccess.file_exists("res://web/.gdignore"))

func t_musica() -> void:
	var m := Musica.new()
	game.add_child(m)
	m.setup(game)
	var menu0: bool = game.in_menu
	game.in_menu = true
	check("Música: en el menú suena la del menú", m.toca()[0] == "menu", str(m.toca()))
	game.in_menu = false
	check("Música: en el mundo libre no suena la de acción", m.toca()[0] == "", str(m.toca()))
	check("Música: hay canción en el juego", not m.pistas.is_empty(), str(m.pistas.keys()))
	if m.pistas.size() == 1:
		var unica: String = m.pistas.keys()[0]
		check("Música: la canción sirve para el menú y para la acción", m.pista("menu") == unica and m.pista("accion") == unica and m.pista("") == "", unica)
		check("Música: la canción se repite al acabar", m.pistas[unica].stream.get("loop") == true)
	for n in ["menu", "accion"]:
		if m.pistas.has(n): continue
		var w := AudioStreamGenerator.new()
		m.poner(n, w)
	game.in_menu = true
	for k in 120: m._process(1.0 / 60.0)
	check("Música: el fundido llega al volumen del menú", m.vol.menu > 0.7 and m.vol.accion == 0.0, str(m.vol))
	game.in_menu = menu0
	# la segunda canción suena de verdad en los modos, y al volver al menú se cruza con la suya
	if Musica.ruta("accion") != "":
		check("Música: el menú y la acción tienen canciones distintas, y se repiten", Musica.ruta("menu") != Musica.ruta("accion") and m.pistas.accion.stream.get("loop") == true and m.pistas.menu.stream.get("loop") == true)
		var pk := ChallengePark.start(game, "deriva")
		pk.running = true
		for k in 120: m._process(1.0 / 60.0)
		check("Música: en Desafíos suena la de acción", m.vol.accion > 0.95 and m.vol.menu == 0.0, str(m.vol))
		ChallengePark.clear(game)
		game.start_comp("race", 0, {"name": "Prueba", "cups": 0, "skill": 0.4, "seed": 5})
		for k in 120: m._process(1.0 / 60.0)
		check("Música: en Competitivo suena la de acción", m.vol.accion > 0.95 and m.vol.menu == 0.0, str(m.vol))
		game.start_mode("freerun")
		for k in 120: m._process(1.0 / 60.0)
		check("Música: al volver al mundo libre se apaga", m.vol.accion == 0.0, str(m.vol))
		game.in_menu = menu0
	m.queue_free()

func t_kong_vault() -> void:
	await _kong_at_obstacle(Vector3(0, 0.1, -8), 1.0, true)
	check("Kong Vault: reconocido", "Kong Vault" in moves, str(moves))
	check("Kong Vault: supera la caja", player.global_position.z < -15.0, "z %.2f" % player.global_position.z)
	check("Kong Vault: conserva sprint", player.speed() > player.t.sprint_speed * 0.8, "vel %.2f" % player.speed())
	check("Kong Vault: pasa el obstáculo (no se sube encima)", "Kong Vault" in moves and player.global_position.y < 0.3, "y %.2f %s" % [player.global_position.y, moves])
	# Obstáculo muy largo (solo para la prueba): el kong termina de pie encima
	var long_box := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(2.0, 1.0, 4.0)
	col.shape = bs
	long_box.add_child(col)
	long_box.position = Vector3(-35, 0.5, 20)
	game.add_child(long_box)
	await frames(2)
	for mode in ["suelo", "plancha"]:
		await place(Vector3(-35, 0.1, 32), Vector3.FORWARD)
		var lb := {"p": false, "air": false, "kind": ""}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			i.jump_pressed = not lb.p and player.global_position.z <= (22.9 if mode == "suelo" else 25.0)
			lb.p = lb.p or i.jump_pressed
			if player.state == PlayerController.State.VAULT:
				lb.kind = player.vault.kind
			lb.air = lb.air or player.state != PlayerController.State.GROUND
			i.jump_held = true, 200,
			func(): return lb.air and player.state == PlayerController.State.GROUND and player.land_timer > 0.1 or (lb.kind != "" and player.state == PlayerController.State.GROUND and _f > 60))
		check("Obstáculo muy largo (%s): queda de pie encima" % mode, (lb.kind == "Kong Up" or (mode == "plancha" and "Precision Jump" in moves)) and player.global_position.y > 0.9,
			"%s y %.2f %s" % [lb.kind, player.global_position.y, moves])
	long_box.queue_free()
	await frames(2)
	# Kong → mortal atrás antes de caer: ATRÁS durante el kong = empuje de brazos y mortal
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	var kb := {"p": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		kb.p = kb.p or player.state == PlayerController.State.VAULT
		i.kong_hold = f > 8 and not kb.p
		i.flick = Vector2(0, -1) if player.state == PlayerController.State.VAULT and player.state_time > 0.1 and player.state_time < 0.13 else Vector2.ZERO
		i.tuck = player.state == PlayerController.State.AIR and absf(player.tricks.total_pitch) < 4.5; i.jump_held = i.tuck, 240,
		func(): return kb.p and _f > 30 and player.state == PlayerController.State.GROUND)
	check("Kong → mortal atrás antes de caer", "Kong Vault" in moves and moves.size() >= 2 and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"],
		"%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Dive Kong: saltar lejos del obstáculo; las manos llegan si la distancia y la altura dan
	var dives: Array[float] = []
	for jz in [-10.3, -8.8]:          # la salida desde parado gana velocidad poco a poco
		await place(Vector3(0, 0.1, -7.0), Vector3.FORWARD)
		var dk := {"p": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			if not dk.p and player.global_position.z <= jz:
				i.giro = {"id": "dive_kong", "side": 1}        # joystick GIRO: diagonal arriba
				dk.p = true
			dk.air = dk.get("air", false) or player.state != PlayerController.State.GROUND
			i.jump_held = true, 240,
			func(): return dk.get("air", false) and player.state == PlayerController.State.GROUND)
		check("Dive Kong: salta lejos del obstáculo, llega y pasa (%.1f m del muro)" % player.last_dive_kong,
			"Dive Kong" in moves and player.global_position.z < -15.0 and player.last_dive_kong > 2.0, "%s z %.2f d %.2f" % [moves, player.global_position.z, player.last_dive_kong])
		dives.append(player.last_dive_kong)
	check("Dive Kong: saltar desde más lejos = kong más largo (%.1f m → %.1f m)" % [dives[0], dives[1]], dives[1] > dives[0] + 1.0, str(dives))
	# Demasiado lejos: no llega (no hay kong; choca o cae antes del obstáculo)
	await place(Vector3(0, 0.1, -6.2), Vector3.FORWARD)
	var far := {"p": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if not far.p or player.state != PlayerController.State.GROUND else Vector2.ZERO
		i.sprint = true
		if not far.p and player.global_position.z <= -6.45:
			i.giro = {"id": "dive_kong", "side": 1}
			far.p = true
		i.jump_held = true, 200,
		func(): return far.p and _f > 30 and player.state != PlayerController.State.AIR)
	check("Dive Kong demasiado lejos: el personaje no llega", not ("Dive Kong" in moves) and not ("Kong Vault" in moves) and player.global_position.z > -15.0, "%s z %.2f" % [moves, player.global_position.z])

func t_wall_run() -> void:
	await place(Vector3(11.0, 0.1, 3), Vector3.FORWARD)
	var st := {"wr": false, "jumped": false}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		i.jump_held = f >= 45
		var on_wall := player.state == PlayerController.State.WALLRUN
		st.wr = st.wr or on_wall
		var kick: bool = on_wall and player.state_time > 0.35 and not st.jumped
		st.jumped = st.jumped or kick
		i.jump_pressed = f == 45 or kick, 220,
		func(): return st.jumped and player.state == PlayerController.State.GROUND)
	check("Wall Run: engancha a la pared", "Wall Run" in moves and st.wr, str(moves))
	check("Wall Run: salto de pared", "Wall Jump" in moves, str(moves))
	check("Wall Run: enlaza a la pared opuesta", moves.count("Wall Run") >= 2, str(moves))

func t_ledge_climb() -> void:
	await place(Vector3(0, 0.1, -34.5), Vector3.FORWARD)
	var st := {"climbed": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.8)
		i.jump_pressed = (f == 18) or (player.state == PlayerController.State.HANG and player.state_time > 0.2 and not st.climbed)
		i.jump_held = true
		st.climbed = st.climbed or player.state == PlayerController.State.CLIMB_UP, 260,
		func(): return st.climbed and player.state == PlayerController.State.GROUND)
	var grabbed := "Ledge Grab" in moves or "Cat Leap" in moves or "Wall Climb" in moves
	check("Borde: se agarra o trepa", grabbed, str(moves))
	check("Borde: Climb Up", "Climb Up" in moves or "Mantle" in moves, str(moves))
	check("Borde: termina encima (y≈3)", player.global_position.y > 2.9, "y %.2f" % player.global_position.y)

func t_drop_hard_vs_roll() -> void:
	# Desde la torre de 5,6 m sin pulsar nada: rueda solo (Safety Roll), sin recepción dura
	await place(Vector3(-24.25, 5.75, -10.5), Vector3.FORWARD)
	await run(func(i, f): i.move = Vector2(0, 0.5), 200,
		func(): return landings.size() > 0)
	await frames(2)
	check("Caída 5,6 m: rueda sola (Safety Roll) y sin recepción dura", "Safety Roll" in moves and not ("Hard Landing" in moves),
		str(moves) + str(landings.map(func(l): return [l.quality, l.impact])))
	await place(Vector3(-24.25, 5.75, -10.5), Vector3.FORWARD)
	await run(func(i, f):
		i.move = Vector2(0, 0.5)
		i.action_pressed = player.state == PlayerController.State.AIR and player.global_position.y < 1.2 and player.velocity.y < 0, 200,
		func(): return landings.size() > 0)
	await frames(2)
	check("Caída 5,6 m rodando: Safety Roll", "Safety Roll" in moves and not ("Hard Landing" in moves), str(moves))
	check("Safety Roll: conserva movimiento", player.state == PlayerController.State.ROLL or player.speed() > 2.0, "%s %.2f" % [PlayerController.STATE_NAMES[player.state], player.speed()])

func t_precision() -> void:
	await place(Vector3(0, 3.1, -44.5), Vector3.FORWARD)
	var st := {"jumped": false}
	await run(func(i, f):
		# andando (~2,2 m/s) hasta el borde y empujando adelante hasta despegar (SALTO + adelante = precisión)
		i.move = Vector2(0, 0.5) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.jump_pressed = not st.jumped and player.global_position.z <= -45.95
		st.jumped = st.jumped or i.jump_pressed
		st.air = st.get("air", false) or player.state == PlayerController.State.AIR
		i.jump_held = st.jumped, 200,
		func(): return st.get("air", false) and player.state != PlayerController.State.AIR)
	check("Precisión: aterriza en la viga", player.global_position.y > 2.6 and absf(player.global_position.z + 49.6) < 0.3,
		"pos %s" % str(player.global_position))
	check("Precisión: Precision Jump reconocido", "Precision Jump" in moves, str(moves))

func t_water() -> void:
	game.start_mode("water")
	player.camera_yaw = PI
	await place(Vector3(22, 3.1, 8.8), Vector3.BACK)
	var st := {"jumped": false}
	await run(func(i, f):
		i.move = Vector2.ZERO if st.jumped else Vector2(0, 0.7)
		i.jump_pressed = not st.jumped and player.global_position.z >= 11.0
		st.jumped = st.jumped or i.jump_pressed
		i.jump_held = st.jumped
		var go: bool = st.jumped and player.state == PlayerController.State.AIR and player.tricks.flicks == 0 and player.state_time > 0.05
		i.flick = Vector2(0, 1) if go else Vector2.ZERO, 240,
		func(): return waters.size() > 0)
	check("Agua: entra en la piscina", waters.size() > 0, "pos %s" % str(player.global_position))
	if waters.size() > 0:
		check("Agua: valora la entrada", waters[0].has("quality") and waters[0].trick.get("name", "") != "",
			str(waters[0]))
	game.start_mode("freerun")
	game.camera.set_process(false)

func t_touch() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 1                     # modo gestos (la zona libre lanza trucos en el aire)
	touch.visible = true
	touch.size = Vector2(1280, 720)
	var jc := touch._jump_center()
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = jc; ev.pressed = true
	touch._on_touch(ev)
	var fr := touch.collect()
	check("Táctil: botón de salto", fr.jump_pressed and fr.jump_held, "")
	ev.pressed = false
	touch._on_touch(ev)
	# Swipe rápido hacia abajo en la zona de gestos = backflip
	var g := InputEventScreenTouch.new()
	g.index = 1; g.position = Vector2(900, 250); g.pressed = true
	touch._on_touch(g)
	var d := InputEventScreenDrag.new()
	d.index = 1; d.position = Vector2(902, 340); d.relative = Vector2(2, 90)
	touch._on_drag(d)
	fr = touch.collect()
	check("Táctil: swipe abajo = backflip", fr.flick.y < -0.9 and fr.tuck, "flick %s tuck %s" % [fr.flick, fr.tuck])
	var d2 := InputEventScreenDrag.new()
	d2.index = 1; d2.position = Vector2(990, 345); d2.relative = Vector2(88, 5)
	touch._on_drag(d2)
	fr = touch.collect()
	check("Táctil: segundo gesto lateral = tirabuzón", fr.flick.x > 0.9, "flick %s" % fr.flick)
	g.pressed = false
	touch._on_touch(g)
	check("Táctil: soltar dedo = abrir (sin tuck)", not touch.collect().tuck, "")
	# Joystick
	var j := InputEventScreenTouch.new()
	j.index = 2; j.position = Vector2(200, 500); j.pressed = true
	touch._on_touch(j)
	var jd := InputEventScreenDrag.new()
	jd.index = 2; jd.position = Vector2(200, 400); jd.relative = Vector2(0, -100)
	touch._on_drag(jd)
	fr = touch.collect()
	check("Táctil: joystick adelante", fr.move.y > 0.9, "move %s" % fr.move)
	j.pressed = false
	touch._on_touch(j)
	# Arrastre lento = cámara
	var c := InputEventScreenTouch.new()
	c.index = 3; c.position = Vector2(800, 300); c.pressed = true
	touch._on_touch(c)
	touch._time += 0.3
	var cd := InputEventScreenDrag.new()
	cd.index = 3; cd.position = Vector2(830, 300); cd.relative = Vector2(30, 0)
	touch._on_drag(cd)
	fr = touch.collect()
	check("Táctil: arrastre lento = cámara", fr.camera_delta.x > 0.0 and fr.flick == Vector2.ZERO, "cam %s" % fr.camera_delta)
	c.pressed = false
	touch._on_touch(c)
	touch.visible = false
	Settings.trick_controls = old_mode

## Botonera de serie (modo 5): tocar SALTO = salto; mantenerlo pulsado sin dibujar = DIVE (y al
## soltar no salta otra vez). El botón DIVE ya no está en la barra.
func t_dive_hold_touch() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	touch.visible = true
	touch.size = Vector2(1560, 720)
	touch.rebuild_moves()
	check("Controles: sin barra de botones morados; 5 trucos a la vista alrededor de SALTO",
		touch.get("skill_bar") == null and range(TouchControls.FLIP_BTNS.size()).filter(func(i): return touch.flip_shown(i)).size() == 5, "")
	var jc := touch._jump_center()
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = jc; ev.pressed = true
	# Toque corto
	touch._on_touch(ev)
	touch._time += 0.1
	touch._gesture_rest_checks()
	ev.pressed = false
	touch._on_touch(ev)
	var fr := touch.collect()
	check("SALTO tocado = salto (sin dive)", fr.jump_pressed and String(fr.pattern.get("id", "")) != "dive", "%s %s" % [fr.jump_pressed, fr.pattern])
	check("SALTO tocado = con una pierna", fr.jump_pies == 1, str(fr.jump_pies))
	# Mantenido 0,6 s (o 1,2 s) = a pies juntos · 1,7 s (más de 1,5) = se prepara y se tira de cabeza solo al soltar
	for caso in [[0.6, 2], [1.2, 2], [1.7, 0]]:
		ev.pressed = true
		touch._on_touch(ev)
		var antes := false
		var prep := false
		for k in int(float(caso[0]) * 60.0):
			touch._time += 1.0 / 60.0
			touch._gesture_rest_checks()
			var f2 := touch.collect()
			antes = antes or f2.jump_pressed or not f2.pattern.is_empty()
			prep = prep or f2.kong_hold
		ev.pressed = false
		touch._on_touch(ev)
		var after := touch.collect()
		var dive := String(after.pattern.get("id", "")) == "dive"
		if caso[1] == 2:
			check("SALTO mantenido %.1f s = salto a pies juntos al soltar" % caso[0], not antes and after.jump_pressed and after.jump_pies == 2 and not dive and not prep, "%s %s %s" % [antes, after.jump_pies, dive])
		else:
			check("SALTO mantenido 1,7 s = se prepara y se tira de cabeza al soltar, no antes", not antes and prep and dive and not after.jump_pressed, "antes %s · al soltar %s" % [antes, dive])
	touch.visible = false
	Settings.trick_controls = old_mode
	touch.rebuild_moves()

## Doble joystick: los dos pulgares a la vez, joystick derecho analógico, AGRUPAR y GIRO.
func t_dual_stick() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 0
	touch.visible = true
	touch.size = Vector2(1560, 720)
	touch.collect()
	var tch := func(idx: int, pos: Vector2, pressed: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = idx; e.position = pos; e.pressed = pressed
		touch._on_touch(e)
	var drg := func(idx: int, pos: Vector2) -> void:
		var e := InputEventScreenDrag.new()
		e.index = idx; e.position = pos; e.relative = Vector2(8, 8)
		touch._on_drag(e)
	var rc := touch._rot_center()
	var trav := touch._rot_travel()
	# Pulgar izquierdo corre, pulgar derecho inclina hacia abajo a la vez
	tch.call(0, Vector2(200, 520), true)
	drg.call(0, Vector2(200, 420))
	tch.call(1, rc, true)
	var fr := touch.collect()
	check("Doble joystick: tocar el joystick derecho no lanza truco", fr.flick == Vector2.ZERO and fr.rot == Vector2.ZERO, "flick %s" % fr.flick)
	drg.call(1, rc + Vector2(0, trav * 0.4))
	fr = touch.collect()
	var partial := fr.rot.y < -0.3 and fr.rot.y > -0.5 and fr.flick == Vector2.ZERO
	drg.call(1, rc + Vector2(0, trav))
	fr = touch.collect()
	check("Joystick GIRO: analógico y nunca lanza un mortal (solo aviso de suelo)", partial and fr.flick == Vector2.ZERO and fr.rot_flick.y < -0.9 and fr.rot.y < -0.95, "rot %s flick %s rot_flick %s" % [fr.rot, fr.flick, fr.rot_flick])
	check("Doble joystick: multitáctil (mover y rotar a la vez)", fr.move.y > 0.9 and fr.rot.length() > 0.9, "move %s rot %s" % [fr.move, fr.rot])
	# Mantener inclinado no repite el truco; deslizar a un lado sí (tirabuzón)
	drg.call(1, rc + Vector2(0, trav * 1.02))
	fr = touch.collect()
	var no_repeat := fr.flick == Vector2.ZERO
	drg.call(1, rc + Vector2(trav, 0))
	touch._time += 0.1
	drg.call(1, rc + Vector2(trav * 1.01, 0))
	fr = touch.collect()
	check("Joystick GIRO: mantener no repite; cambiar de dirección avisa (suelo)", no_repeat and fr.rot_flick.x > 0.9 and fr.flick == Vector2.ZERO, "rot_flick %s" % fr.rot_flick)
	# Volver al centro e inclinar otra vez = otra vuelta
	drg.call(1, rc + Vector2(0, trav * 0.1))
	drg.call(1, rc + Vector2(0, trav))
	fr = touch.collect()
	check("Joystick GIRO: volver a inclinar avisa otra vez", fr.rot_flick.y < -0.9, "rot_flick %s" % fr.rot_flick)
	tch.call(1, rc + Vector2(0, trav), false)
	fr = touch.collect()
	check("Doble joystick: soltar = vuelve al centro (abrir)", fr.rot == Vector2.ZERO and fr.move.y > 0.9, "rot %s" % fr.rot)
	# Toque sin inclinar = GIRO
	tch.call(1, rc, true)
	tch.call(1, rc, false)
	fr = touch.collect()
	check("Doble joystick: toque = GIRO", fr.kick and fr.flick == Vector2.ZERO, "")
	# Pulgar izquierdo corriendo + VAULT + joystick derecho a la vez; AGARRAR mantenido
	tch.call(2, touch._vault_center(), true)
	tch.call(1, rc, true)
	drg.call(1, rc + Vector2(0, -trav))
	fr = touch.collect()
	check("Botones: VAULT + joystick derecho + correr a la vez", fr.vault_pressed and fr.rot.y > 0.9 and fr.move.y > 0.9, "vault %s rot %s move %s" % [fr.vault_pressed, fr.rot, fr.move])
	tch.call(2, touch._vault_center(), false)
	tch.call(5, touch._grab_center(), true)
	fr = touch.collect()
	check("Botones: AGARRAR (pulsar y mantener) a la vez que el joystick derecho", fr.grab_pressed and fr.grab_held and fr.rot.y > 0.9, "")
	tch.call(5, touch._grab_center(), false)
	tch.call(1, rc, false)
	tch.call(0, Vector2(200, 420), false)
	tch.call(6, touch._action_center(), true)
	fr = touch.collect()
	check("Botones: RODAR", fr.action_pressed, "")
	tch.call(6, touch._action_center(), false)
	# Rueda SALTO / MORTALES: centro = SALTO; zonas = salto + mortal; mantener = agrupado
	var jc := touch._jump_center()
	var jr := touch._jump_radius()
	tch.call(7, jc, true)
	fr = touch.collect()
	check("Rueda: centro = SALTO sin mortal", fr.jump_pressed and fr.flick == Vector2.ZERO, "")
	tch.call(7, jc, false)
	var wheel_ok := true
	for w in [[Vector2(0, jr * 0.7), Vector2(0, -1)], [Vector2(0, -jr * 0.7), Vector2(0, 1)], [Vector2(jr * 0.7, 0), Vector2(1, 0)], [Vector2(-jr * 0.7, 0), Vector2(-1, 0)]]:
		tch.call(8, jc + w[0], true)
		fr = touch.collect()
		wheel_ok = wheel_ok and fr.jump_pressed and fr.flick.distance_to(w[1]) < 0.05 and fr.tuck
		fr = touch.collect()
		wheel_ok = wheel_ok and fr.tuck and fr.jump_held      # mantener = agrupado
		tch.call(8, jc + w[0], false)
		fr = touch.collect()
		wheel_ok = wheel_ok and not fr.tuck                  # soltar = abrirse
	check("Rueda: ATRÁS/ADELANTE/LATERAL saltan con su mortal, mantener agrupa, soltar abre", wheel_ok, "")
	touch.air_mode = true
	tch.call(8, jc + Vector2(0, jr * 0.7), true)
	fr = touch.collect()
	touch.air_mode = false
	tch.call(8, jc + Vector2(0, jr * 0.7), false)
	touch.collect()
	check("Rueda: en el aire suma el mortal sin volver a saltar", fr.flick.y < -0.9 and not fr.jump_pressed, "")
	# Zona libre en modo joystick = solo cámara (ni rápido ni en el aire lanza trucos)
	touch.air_mode = true
	tch.call(3, Vector2(820, 250), true)
	drg.call(3, Vector2(900, 330))
	fr = touch.collect()
	touch.air_mode = false
	check("Doble joystick: arrastrar fuera de los controles = cámara, nunca truco", fr.flick == Vector2.ZERO and fr.camera_delta.length() > 0.0, "cam %s flick %s" % [fr.camera_delta, fr.flick])
	tch.call(3, Vector2(900, 330), false)
	touch.collect()
	touch.visible = false
	Settings.trick_controls = old_mode
	# En el juego: joystick derecho controla la intensidad (más inclinado = gira más rápido)
	var rates := []
	for amount in [0.0, 1.0]:
		await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
		await run(func(i, f):
			i.jump_pressed = f == 0
			i.jump_held = f < 3
			i.flick = Vector2(0, -1) if f == 6 else Vector2.ZERO
			i.rot = Vector2(0, -amount) if f >= 6 else Vector2.ZERO, 32)      # flexiona 0,24 s antes de salir
		rates.append(absf(player.tricks.pitch_rate))
	check("Doble joystick: inclinar a fondo gira más rápido que soltar (hasta el límite humano)", rates[1] > rates[0] * 1.08, "%.1f vs %.1f rad/s" % [rates[1], rates[0]])
	# Tirar en contra frena
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = f < 3
		i.flick = Vector2(0, -1) if f == 6 else Vector2.ZERO
		i.rot = Vector2(0, 1) if f >= 9 else Vector2.ZERO, 32)
	check("Doble joystick: tirar en contra frena el giro", absf(player.tricks.pitch_rate) < rates[0], "%.1f rad/s" % absf(player.tricks.pitch_rate))
	await run(func(i, f): i.rot = Vector2.ZERO, 90, func(): return player.state != PlayerController.State.AIR)

## Soltar GIRO a mitad de tirabuzón: para en medios tirabuzones exactos (½, 1, 1½, 2...), nunca en
## ¾ o 1¼ (un toque corto sigue siendo el ¼ del Hyper, ver t_wheel_twist)
## Tirabuzones: con 1 tirabuzón (piru) va agrupado al 20 % con las piernas juntas; con más de 1 se estira
## (90 %) con las piernas juntas. Nada de rodillas abiertas como en el backflip.
func t_twist_shape() -> void:
	var old_mode := Settings.trick_controls
	var old_touch := Settings.force_touch_ui
	Settings.trick_controls = 0
	Settings.force_touch_ui = false
	var rig: BodyRig = game.rig
	var res := []
	for hold in [26, 46]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var st := {"tk": [], "kn": [], "tw": 0.0}
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0
			i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f < 8
			i.jump_held = f < 8
			i.twist = 1.0 if f >= 8 and f < 8 + hold else 0.0
			if f == 0: i.rot = Vector2.ZERO
			if player.state == PlayerController.State.AIR and player.tricks.air_time > 0.3 and not player.tricks.settled.get("twist", false):
				var j: Dictionary = rig.joints
				if hold < 40 or absf(float(player.tricks.total.twist)) > TAU * 1.1:
					st.tk.append(player.tricks.tuck_amount)
				st.kn.append((j.knee_l as Node3D).global_position.distance_to((j.knee_r as Node3D).global_position))
			if player.state == PlayerController.State.AIR:
				st.tw = absf(float(player.tricks.total.twist)), 150,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		var tk: Array = st.tk; var kn: Array = st.kn
		tk.sort(); kn.sort()
		res.append([st.tw / TAU, tk[tk.size() / 2] if tk.size() > 0 else -1.0, kn[kn.size() / 2] if kn.size() > 0 else 9.0])
	var one: Array = res[0]; var more: Array = res[1]
	check("Tirabuzón: 1 giro al 50 %% agrupado (%.1f tb, %.2f) y más de 1 al 20 %% (%.1f tb, %.2f), rodillas juntas (%.2f / %.2f m)" % [one[0], one[1], more[0], more[1], one[2], more[2]],
		absf(float(one[1]) - 0.5) < 0.1 and float(more[0]) > 1.2 and absf(float(more[1]) - 0.2) < 0.1 and float(one[2]) < 0.24 and float(more[2]) < 0.24, "")
	Settings.trick_controls = old_mode
	Settings.force_touch_ui = old_touch

## Front con tirabuzón (GIRO) y después el botón PIRU en el aire: el 2.º mortal lleva un
## tirabuzón completo DENTRO del giro (con forma de piru), no un mortal agrupado y luego girar de pie.
func t_chain_piru() -> void:
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var st := {"stage": 0, "p0": 0.0, "t0": 0.0, "shape": 0, "late": 0.0, "ok_in": false}
	await run(func(i, f):
		var tr: TrickSystem = player.tricks
		i.jump_pressed = f == 0
		i.jump_held = f < 10
		if not st.has("b") and player.state == PlayerController.State.AIR:
			player.velocity.y = 11.0             # vuelo alto (como desde una plataforma)
			st.b = true
		if f == 2:
			i.pattern = {"id": "front", "ok": true, "kind": "pattern", "side": 1}
		if f >= 6 and f < 34:
			i.twist = 1.0
		if st.stage == 0 and f > 30 and tr.settled.get("twist", false):
			i.flick = Vector2(0, 1)
			i.kick = true
			st.stage = 1
		elif st.stage == 1 and player.state == PlayerController.State.AIR:
			st.p0 = absf(tr.total.pitch); st.t0 = absf(tr.total.twist); st.stage = 2
		elif st.stage == 2 and player.state == PlayerController.State.AIR:
			if tr.twist_shape():
				st.shape += 1
			if tr.settled.get("pitch", false) and not tr.settled.get("twist", false):
				st.late = maxf(st.late, 1.0)
			if absf(tr.total.twist) - st.t0 > TAU * 0.9:
				st.ok_in = true, 260,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Front con tirabuzón + PIRU en el aire: tirabuzón completo dentro del 2.º mortal, con forma de piru (%d fotogramas)" % st.shape,
		st.ok_in and st.late == 0.0 and st.shape >= 10, str(st))

## Backflip / frontflip sin tirabuzón con un toque (sin mantener nada): sale agrupado igualmente.
func t_plain_flip_tucked() -> void:
	for id in ["back", "front"]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var st := {"tk": 0.0}
		await run(func(i, f):
			i.jump_pressed = f == 0
			if f == 2:
				i.pattern = {"id": id, "ok": true, "kind": "pattern", "side": 1}
			if player.state == PlayerController.State.AIR and player.tricks.shape_tuck and game.rig.last_phase == "agrupado":
				st.tk += 1.0, 150,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		check("Mortal %s de un toque, sin tirabuzón: el cuerpo va agrupado (%d fotogramas)" % [id, int(st.tk)], st.tk >= 10.0, "")

## Un dedo en el joystick cuyo «soltar» se pierde (pantalla encima / controles ocultos) no
## puede bloquear el joystick: los toques siguientes deben mover, no girar la cámara.
func t_touch_ghost_finger() -> void:
	var touch: TouchControls = game.ui.touch
	var was_visible := touch.visible
	touch.visible = true
	touch.size = Vector2(1280, 720)
	touch.release_fingers()
	var at := touch._joy_idle()
	var down := InputEventScreenTouch.new()
	down.index = 3; down.position = at; down.pressed = true
	touch._on_touch(down)
	check("joystick: primer toque = mover", touch._has_role("move"), str(touch._fingers))
	touch.visible = false                       # se abre un resultado/menú con el dedo apoyado
	var up := InputEventScreenTouch.new()
	up.index = 3; up.position = at; up.pressed = false
	touch._input(up)                            # el soltar llega con los controles ocultos
	touch.visible = true
	var again := InputEventScreenTouch.new()
	again.index = 0; again.position = at + Vector2(6, 4); again.pressed = true
	touch._on_touch(again)
	check("joystick: tras ocultarse con el dedo apoyado, el toque nuevo mueve",
		String(touch._fingers.get(0, {}).get("role", "")) == "move", str(touch._fingers))
	# Fantasma de verdad (sin ocultarse): otro índice sigue «apoyado» y el toque nuevo manda igual
	touch.release_fingers()
	touch._on_touch(down)
	var nw := InputEventScreenTouch.new()
	nw.index = 5; nw.position = at; nw.pressed = true
	touch._on_touch(nw)
	check("joystick: un dedo fantasma no bloquea el joystick",
		String(touch._fingers.get(5, {}).get("role", "")) == "move" and not touch._fingers.has(3), str(touch._fingers))
	touch.release_fingers()
	touch.visible = was_visible

## GIRO mantenido en un mortal: las vueltas enteras que caben en el vuelo, sin cortarse en 1½ con
## aire de sobra. Con rondada, nunca menos que parado, y a tope caben 3. Soltar GIRO sigue mandando.
## Mortal atrás con tirabuzón: con uno sale estirado, va encogido al tumbarse y se abre al final; con más de uno, piernas estiradas.
func t_tirabuzon_atras() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var rig: BodyRig = game.rig
	for caso in [[0.0, 0.45, 1], [1.0, 0.45, 2]]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player.inercia_libre = caso[0] > 0.0
		var st := {"sale": 0.0, "bola": 0.0, "fin": 9.0, "cuello": 0.0, "tw": 0.0, "n": 0}
		var t0 := 80 if caso[0] > 0.0 else 4
		await run(func(i, f):
			i.move = Vector2(0, caso[0]); i.sprint = caso[0] > 0.0
			if f == t0: i.flip_press = -2
			if player.state != PlayerController.State.AIR or not player.tricks.active:
				return
			st.n += 1
			if st.n >= 3:
				i.twist = caso[1]; i.twist_held = true; i.stick_twist = true
			var v: float = absf(player.tricks.total_pitch) / TAU
			var u: float = absf(player.tricks.total_twist) / TAU
			var rod: float = -minf((rig.pose.knee_l as Vector3).x, (rig.pose.knee_r as Vector3).x)
			st.tw = u
			if v > 0.08 and v < 0.11: st.sale = maxf(st.sale, rod if caso[0] == 0.0 else -(rig.pose.knee_l as Vector3).x)     # en carrera la otra va doblada: patea
			if v > 0.27 and v < 0.7: st.bola = maxf(st.bola, rod)
			if u > caso[2] - 0.12 * caso[2] and player.time_to_ground() > 0.06: st.fin = minf(st.fin, rod)
			st.cuello = maxf(st.cuello, absf((rig.pose.neck as Vector3).y)), 260,
			func(): return _f > t0 + 20 and player.state == PlayerController.State.GROUND)
		var ok: bool = absf(st.tw - caso[2]) < 0.1 and st.cuello > 0.6 and st.sale < 0.85 and (st.bola > 1.4 if caso[2] == 1 else st.bola < 0.75) and st.fin < 0.62      # el vuelo dura un 6 % menos: el salto se bajó a petición del usuario
		check("Tirabuzón atrás de %d: forma del cuerpo y cabeza" % (360 * int(caso[2])), ok, str(st))
	Settings.trick_controls = old

## Todos los mortales giran sobre su centro de gravedad: subiendo solo sube y bajando solo baja (antes, boca abajo, el cuerpo
## se hundía hasta 40 cm a mitad del giro).
func t_mortal_en_su_centro() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var rig: BodyRig = game.rig
	var peor := 0.0
	var mal := []
	for c in [[0, 2, 0.0], [0, -2, 0.0], [0, -2, 0.45], [0, 0, 0.45], [0, 4, 1.0], [1, 2, 0.0], [1, -2, 0.0], [1, -2, 1.0], [1, 0, 0.0], [1, 4, 1.0]]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player.inercia_libre = c[0] > 0
		var st := {"ant": INF, "mal": 0.0, "n": 0}
		var t0: int = 45 if c[0] > 0 else 4
		await run(func(i, f):
			i.move = Vector2(0, c[0]); i.sprint = c[0] > 0
			if f == t0: i.flip_press = c[1]
			if c[2] > 0.0 and f >= t0: i.twist = c[2]; i.twist_held = true; i.stick_twist = true
			var tr := player.tricks
			if player.state != PlayerController.State.AIR or not tr.active:
				return
			var ax := "pitch" if tr.dir.pitch != 0 else "roll"
			var v: float = absf(tr.total[ax]) / (TAU * maxf(tr.goal[ax], 1))
			var y: float = rig.masa().y
			if v > 0.04 and v < 0.95:
				st.n += 1
				if st.ant != INF and absf(player.velocity.y) > 0.4:
					st.mal += maxf((st.ant - y) * signf(player.velocity.y), 0.0)
				st.ant = y, 200,
			func(): return _f > t0 + 20 and player.state == PlayerController.State.GROUND)
		peor = maxf(peor, st.mal)
		if st.mal > 0.02 or st.n < 15: mal.append([c, snappedf(st.mal, 0.001), st.n])
	check("Los mortales giran sobre su centro de gravedad y no se hunden a mitad", mal.is_empty(), "peor %.1f cm %s" % [peor * 100.0, mal])
	Settings.trick_controls = old

## Batida del triple en carrera: GIRO inclinado ya antes de despegar. La pierna libre patea alta con la rodilla doblada, la de
## apoyo se estira, el cuerpo no salta de vuelta al despegar y el mortal va por delante del tirabuzón. Según lo que vuele caben dos o
## tres tirabuzones; con tres la pierna que patea queda unos centímetros más baja (medido igual antes de cambiar la arrancada).
func t_batida_tirabuzon() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	player.one_foot_q = true                               # con UN PIE: es la única batida con patada de un mortal atrás
	var st := {"patea": 0.0, "rod_patea": 0.0, "apoyo": 9.0, "salto_giro": 0.0, "mortal_a_media": -1.0, "u": 0.0, "desvio": 0.0, "pie_min": 9.0, "pie_sube": -9.0, "pie_cae": 0.0, "hunde": 0.0, "alto": -9.0}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		if f == 45: i.flip_press = -2
		if f >= 45: i.twist = 1.0; i.twist_held = true; i.stick_twist = true
		if player.state != PlayerController.State.AIR or not player.tricks.active:
			return
		var v: float = absf(player.tricks.total_pitch) / TAU
		var u: float = absf(player.tricks.total_twist) / TAU
		st.salto_giro = maxf(st.salto_giro, u - st.u)
		st.u = u
		if st.mortal_a_media < 0.0 and u >= 0.5: st.mortal_a_media = v
		var eje: Vector3 = player.tricks.basis.y          # visto de frente, el cuerpo va sobre la diagonal de un cuadrado (45°)
		if v > 0.13 and v < 0.6 and Vector2(eje.x, eje.y).length() > 0.4:
			st.desvio = maxf(st.desvio, absf(rad_to_deg(atan2(absf(eje.y), absf(eje.x))) - 45.0))
		if v > 0.1 and v < 0.8:                            # su centro de gravedad sigue la parábola: no se hunde a mitad
			var cg := rig.masa().y - rig.global_position.y
			st.alto = maxf(st.alto, cg)
			st.hunde = maxf(st.hunde, st.alto - cg)
		if v > 0.1 and v < 0.42:                           # ni con el tronco tumbado: la cadera no deja caer las piernas
			var py: float = ((rig.joints.knee_r as Node3D).global_transform * Vector3(0, -0.42, 0)).y
			st.pie_sube = maxf(st.pie_sube, py)
			st.pie_cae = maxf(st.pie_cae, st.pie_sube - py)
		if v > 0.13 and v < 0.5:                           # la pierna que patea ya no vuelve a bajar
			st.pie_min = minf(st.pie_min, ((rig.joints.knee_r as Node3D).global_transform * Vector3(0, -0.42, 0)).y - rig.pivot.global_position.y)
		if v < 0.2:
			if (rig.pose.hip_r as Vector3).x > st.patea:
				st.patea = (rig.pose.hip_r as Vector3).x; st.rod_patea = -(rig.pose.knee_r as Vector3).x
			st.apoyo = minf(st.apoyo, -(rig.pose.knee_l as Vector3).x), 260,
		func(): return _f > 65 and player.state == PlayerController.State.GROUND)
	check("Batida del doble: patada alta, apoyo estirado y mortal por delante", st.patea > 1.6 and st.rod_patea > 0.5 and st.apoyo < 0.22 \
		and st.salto_giro < 0.09 and st.mortal_a_media > 0.3 and st.u > 1.9 and st.desvio < 10.0 and st.pie_min > (0.35 if st.u < 2.5 else 0.28) and st.pie_cae < (0.15 if st.u < 2.5 else 0.16) and st.hunde < 0.03, str(st))
	player.one_foot_q = false
	Settings.trick_controls = old

## Dobles tirabuzones encadenados (vídeo de referencia del usuario): giran a un ritmo que se distingue, acaban antes del suelo,
## se abren con el tronco hacia él y un brazo atrás cargado, y ese impulso da para repetir el doble.
func t_dobles_encadenados() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var rig: BodyRig = game.rig
	for corre in [0.0, 1.0]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player.inercia_libre = corre > 0.0
		landings.clear()
		var st := {"ritmo": 0.0, "u": 0.0, "hecho": -1.0, "inclina": 0.0, "atras": 9.0, "piernas": 0.0, "vuelos": 0, "aire": false, "pedido": false}
		var t0 := 62 if corre > 0.0 else 4
		await run(func(i, f):
			i.move = Vector2(0, corre); i.sprint = corre > 0.0
			if f == t0: i.flip_press = -2
			if f >= t0: i.twist = 0.62 if corre > 0.0 else 0.8; i.twist_held = true; i.stick_twist = true
			var en: bool = player.state == PlayerController.State.AIR and player.tricks.active
			if en and not st.aire:
				st.vuelos += 1; st.u = 0.0
			st.aire = en
			if not en: return
			var tt := player.time_to_ground()
			var u: float = absf(player.tricks.total_twist) / TAU
			if st.vuelos == 1: st.ritmo = maxf(st.ritmo, (u - st.u) * 60.0)
			st.u = u
			if st.vuelos == 1 and absf(player.tricks.total_pitch) < 0.3 * TAU:      # sin UN PIE salta con las dos piernas a la vez, sin patada
				st.piernas = maxf(st.piernas, absf((rig.pose.hip_l as Vector3).x - (rig.pose.hip_r as Vector3).x))
			if st.vuelos == 1 and player.velocity.y < 0.0:
				if u > 1.97 and st.hecho < 0.0: st.hecho = tt
				if tt < 0.07:
					st.inclina = maxf(st.inclina, rig._inclina)
					st.atras = minf(st.atras, minf((rig.pose.shoulder_l as Vector3).x, (rig.pose.shoulder_r as Vector3).x))
				if tt < 0.05 and not st.pedido:
					st.pedido = true; i.flip_press = -2, 330,
			func(): return landings.size() >= 2)
		var bien: bool = landings.size() >= 2 and landings[0].quality in ["perfect", "clean"] and landings[1].quality in ["perfect", "clean"]
		check("Dobles encadenados (%s): a la vista, se abre antes del suelo y repite" % ("con carrera" if corre > 0.0 else "parado"),
			bien and st.vuelos == 2 and st.ritmo < 3.4 and st.hecho > 0.055 and st.inclina > 0.35 and st.atras < -0.5 and st.piernas < 0.45 and st.u > 1.9, str(st) + str(landings.map(func(l): return l.quality)))
	Settings.trick_controls = old

func t_twist_fit() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var got := {}
	for lin in ["parado", "rondada", "soltar"]:
		for delay in ([2, 5, 8, 11] if lin != "soltar" else [2]):
			for mag in ([1.0, 0.7] if lin != "soltar" else [1.0]):
				await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
				if lin == "rondada":
					player._start_skill("roundoff", 1)
				landings.clear()
				var st := {"p": false, "air": 0, "tw": 0.0, "off": false}
				await run(func(i, f):
					var go: bool = (player.state == PlayerController.State.SKILL and player.skill.get("linked", false)) if lin == "rondada" else f == 4
					if not st.p and go:
						st.p = true; i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
					if st.p and player.state == PlayerController.State.AIR and player.tricks.active:
						st.air += 1
						st.tw = absf(float(player.tricks.total.twist)) / TAU
						st.off = st.off or (lin == "soltar" and st.tw > 0.8)
						if st.air >= delay and not st.off:
							i.twist = mag; i.twist_held = true; i.stick_twist = true, 260,
					func(): return st.air > 5 and player.state != PlayerController.State.AIR)
				got["%s %d %.1f" % [lin, delay, mag]] = [snappedf(st.tw, 0.01), landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]]
	var bad := []
	for k: String in got:
		var v: Array = got[k]
		# (parado y pulsando tarde solo cabe una y media)
		if not v[1] or v[0] < 0.9 or (k.begins_with("rondada") and absf(v[0] - roundf(v[0])) > 0.02):
			bad.append([k, v])
		if k.begins_with("rondada") and (v[0] < 2.0 or v[0] < got[k.replace("rondada", "parado")][0]):
			bad.append([k, v, "menos que parado"])
	check("Rondada + GIRO mantenido: vueltas enteras, bien caído y nunca menos que parado", bad.is_empty(), str(bad))
	check("GIRO mantenido a tope: 2 tirabuzones parado y 3 con rondada", got["parado 2 1.0"][0] == 2.0 and absf(got["rondada 2 1.0"][0] - 3.0) < 0.03, str(got))
	check("GIRO soltado a la vuelta: se queda en 1", absf(got["soltar 2 1.0"][0] - 1.0) < 0.1, str(got["soltar 2 1.0"]))
	Settings.trick_controls = old

## Rondada + chutada / piru / piruetas: lo pulsado durante la rondada sale en el rebote (antes
## caducaba), y las piruetas en vertical arrancan ya en el despegue y caben 3 vueltas.
func t_roundoff_queue() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	for mode in ["chutada", "piru", "spins"]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player._start_skill("roundoff", 1)
		moves.clear()
		var st := {"pressed": false, "air": 0, "tw": 0.0, "tw0": -1}
		await run(func(i, f):
			if not st.pressed and player.state == PlayerController.State.SKILL and player.skill.s > 0.3:
				st.pressed = true
				match mode:
					"chutada": i.pattern = {"id": "chutada", "ok": true, "kind": "pattern", "side": 1}
					"piru":
						i.jump_pressed = true; i.jump_held = true; i.flick = Vector2(0, -1); i.kick = true
					"spins": i.kick = true
			if mode == "spins" and st.pressed:
				i.twist = 1.0; i.stick_twist = true
			if player.state == PlayerController.State.AIR:
				st.air += 1
				var tw := absf(float(player.tricks.total.twist)) / TAU
				if st.tw0 < 0 and tw > 0.05:
					st.tw0 = st.air
				st.tw = maxf(st.tw, tw), 300,
			func(): return st.air > 5 and player.state != PlayerController.State.AIR)
		match mode:
			"chutada":
				check("Rondada › CHUTADA pulsada durante la rondada sale en el rebote (%s)" % str(moves), moves.has("Chutada"), str(moves))
			"piru":
				check("Rondada › PIRU pulsada durante la rondada: mortal con tirabuzón completo (%s, %.2f)" % [str(moves), st.tw],
					moves.has("Piru") and st.tw >= 0.95, str(moves))
			"spins":
				check("Rondada › GIRO mantenido: piruetas desde el despegue (f%d) y caben 3 (%.2f)" % [st.tw0, st.tw],
					st.tw0 >= 0 and st.tw0 <= 3 and st.tw >= 2.95, str(moves))
	Settings.trick_controls = old

## Fin de un desafío en el móvil: los botones del panel (REPETIR / MENÚ PRINCIPAL) reciben el
## toque (antes se lo quedaban los controles táctiles y no se podía volver al menú).
func t_park_result_touch() -> void:
	var touch: TouchControls = game.ui.touch
	var tv := touch.visible
	var pk := ChallengePark.start(game, "deriva")
	await frames(5)
	touch.visible = true
	pk._finish()
	await frames(3)
	var rp: KitResult = game.ui.result_panel
	var rep_ok := rp.visible and rp.b1.text == "REPETIR"
	# REPETIR: vuelve a la salida con el tiempo a cero
	pk.time = 12.0
	var tap := func(pos: Vector2):
		for pr in [true, false]:
			var ev := InputEventScreenTouch.new()
			ev.index = 0; ev.position = pos; ev.pressed = pr
			get_viewport().push_input(ev, true)
			await frames(2)
	await tap.call(rp.b1.get_global_rect().get_center())
	var restarted := not rp.visible and pk.time < 1.0 and not pk.done
	pk._finish()
	await frames(3)
	await tap.call(rp.b2.get_global_rect().get_center())
	await frames(5)
	check("Desafío terminado: REPETIR (%s) y MENÚ PRINCIPAL responden al toque (menú %s)" % [restarted, game.in_menu],
		rep_ok and restarted and game.in_menu, "")
	game.start_mode("freerun")
	game.router.scripted = _drive
	await frames(5)
	touch.visible = tv

## Medidor de rendimiento: las estadísticas son exactas con tiempos conocidos, la medición real
## termina, el informe sale con sus cifras, se guarda y CERRAR vuelve al juego.
func t_perf_meter() -> void:
	var ms := PackedFloat32Array()
	for i in 98:
		ms.append(16.0)
	ms.append(40.0)
	ms.append(60.0)
	var st := PerfMeter.summarize(ms)
	var exact: bool = st.frames == 100 and absf(st.fps_avg - 1000.0 * 100 / (98 * 16.0 + 100.0)) < 0.01 \
		and absf(st.fps_min - 1000.0 / 60.0) < 0.01 and absf(st.fps_low1 - 1000.0 / 60.0) < 0.01 \
		and st.hitches == 2 and st.big_hitches == 1 and absf(st.pct_60 - 98.0) < 0.01 and st.ms_p50 == 16.0
	var m := PerfMeter.new()
	m.start({}, 1.0)
	m.hold()
	var paused_ok: bool = not m.tick(5000.0) and m.dts.is_empty()          # una pausa no es un fotograma
	var pp: PerfPanel = game.ui.perf_panel
	game.start_perf_measure(1.5)
	var t0 := Time.get_ticks_msec()
	while game.perf.active and Time.get_ticks_msec() - t0 < 20000:
		await frames(1)
	await frames(2)
	var r := pp.report
	var shown: bool = pp.visible and int(r.get("frames", 0)) > 10 and float(r.get("fps_avg", 0)) > 0.0 \
		and r.has("draw_calls_avg") and r.has("primitives_max") and pp.text.contains("FPS medios")   # (sin GPU en las pruebas: 0 llamadas)
	var saved: bool = not PerfPanel.history().is_empty() and int(PerfPanel.history()[0].get("frames", 0)) == int(r.get("frames", -1))
	print("  PERF ", pp.text.replace("\n", " | "))
	pp.close()
	await frames(2)
	check("Medidor de rendimiento: cálculo exacto (%s), pausa ignorada (%s), informe (%s), guardado (%s), vuelve al juego (%s)" % [exact, paused_ok, shown, saved, not game.get_tree().paused],
		exact and paused_ok and shown and saved and not pp.visible and not game.get_tree().paused, "")
	game.router.scripted = _drive

## Desde lo alto de un muro (2 y 3 m) se llega más lejos que en llano porque la caída dura más (misma velocidad
## de despegue), sin que nada salga lanzado.
func t_drop_distances() -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	c.shape = bs; b.add_child(c); game.add_child(b)
	var res := []
	var ok := true
	for h in [2.0, 3.0]:
		bs.size = Vector3(4, h, 4)
		b.global_position = Vector3(-35, h * 0.5, 40)
		await frames(2)
		for tr in [["back", Vector2(0, -1), 2.95], ["front", Vector2(0, 1), 2.95], ["salto", Vector2.ZERO, 6.5]]:
			moves.clear()
			var landed := {"p": Vector3.INF, "t0": Vector3.INF}
			await place(Vector3(-35, h + 0.1, 41.2), Vector3.FORWARD)
			await run(func(i, f):
				i.move = Vector2(0, 0.6 if tr[0] != "salto" else 1.0)
				if landed.t0 == Vector3.INF and player.global_position.z <= 38.3:
					i.jump_pressed = true; i.jump_held = true
					if tr[1] != Vector2.ZERO: i.flick = tr[1]
				if landed.t0 == Vector3.INF and player.state == PlayerController.State.AIR:
					landed.t0 = player.global_position
				if landed.t0 != Vector3.INF and landed.p == Vector3.INF and player.global_position.y < 0.3 \
						and player.state != PlayerController.State.AIR:
					landed.p = player.global_position, 300,
				func(): return landed.p != Vector3.INF)
			var d := -1.0
			if landed.p != Vector3.INF:
				d = Vector2(landed.p.x - landed.t0.x, landed.p.z - landed.t0.z).length()
			res.append("%.0fm %s %.2f" % [h, tr[0], d])
			if d < 0.0 or d > float(tr[2]):
				ok = false
	b.queue_free()
	check("Desde un muro de 2-3 m: la caída alarga el vuelo lo que dice la física, sin salir lanzado (%s)" % ", ".join(res), ok, "")

func t_twist_halves() -> void:
	var old_mode := Settings.trick_controls
	var old_touch := Settings.force_touch_ui
	Settings.trick_controls = 0
	Settings.force_touch_ui = false
	var outs := []
	for hold in [16, 20, 24, 30, 34, 40]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var st := {"tw": 0.0}
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0
			i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f < 25
			i.jump_held = f < 25
			i.twist = 1.0 if f >= 10 and f < 10 + hold else 0.0
			if f == 0: i.rot = Vector2.ZERO
			if player.state == PlayerController.State.AIR:
				st.tw = absf(float(player.tricks.total.twist)), 150,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		outs.append(st.tw / TAU)
	var ok := true
	for v in outs:
		var halves: float = v * 2.0
		if absf(halves - roundf(halves)) > 0.03 or v < 0.4:
			ok = false
	check("GIRO: al soltarlo para en medios tirabuzones exactos (%s)" % str(outs.map(func(x): return snappedf(x, 0.01))), ok, "")
	Settings.trick_controls = old_mode
	Settings.force_touch_ui = old_touch

## Rueda de mortales + joystick GIRO (doble joystick): un solo joystick para los giros de
## todos los mortales, en cuartos de vuelta; cork; sideflip de lado en carrera.
## AXE: caído a una pierna de un giro y medio, WEBSTER no salta a pies juntos: la pierna libre patea atrás y lanza el mortal
## adelante, siga pulsado antes de caer o ya en el suelo, por los dos lados; y de ahí encadena la rondada.
func t_axe() -> void:
	for caso in [[1.0, false], [-1.0, true]]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player.inercia_libre = true
		var antes: bool = caso[1]
		var st := {"ids": [], "web": false, "ron": false, "front": false, "lado": 0, "pie": Vector3.INF, "resb": 0.0, "libre": 9.0}
		await run(func(i, f):
			i.move = Vector2(0, 1)
			i.flip_press = -2 if f == 50 else 99
			i.stick_twist = true
			var aire: bool = player.state == PlayerController.State.AIR and player.tricks.active
			i.twist = float(caso[0]) if aire and st.ids.is_empty() and absf(player.tricks.total.twist) < TAU * 1.2 else 0.0
			var id := String(player.skill.get("id", "")) if player.state == PlayerController.State.SKILL else ""
			if id != "" and (st.ids.is_empty() or st.ids[-1] != id): st.ids.append(id)
			var pide: bool = (aire and player.velocity.y < 0.0 and player.time_to_ground() < 0.12 and player.tricks.uno_y_medio() != 0) if antes else (id == "patada_delante" and float(player.skill.s) > 0.1)
			if pide and not st.web:
				st.web = true
				player._apply_pattern({"id": "webster"})
			if id == "axe":
				var za := int(player.skill.side) > 0
				st.libre = minf(st.libre, game.rig.limb_end("fl" if za else "fr").y - game.rig.limb_end("fr" if za else "fl").y)
				if player.skill.get("planta") != null:
					if st.pie == Vector3.INF: st.pie = player.skill.planta
					st.resb = maxf(st.resb, (player.skill.planta as Vector3).distance_to(st.pie))
				if not st.ron:
					st.ron = true
					player._apply_giro({"id": "rondada", "side": 1})
			if aire and player.axe_lado != 0:
				st.front = player.tricks.style == "front"
				st.lado = player.axe_lado, 330,
			func(): return st.ids.size() >= 3 and player.state == PlayerController.State.GROUND)
		player.inercia_libre = false
		var n := "derecha" if caso[0] > 0.0 else "izquierda"
		check("AXE (%s): patada a una pierna → axe → webster → rondada" % n, st.ids == ["patada_delante", "axe", "roundoff"] and st.front, "%s front=%s" % [st.ids, st.front])
		check("AXE (%s): el pie de apoyo no resbala" % n, st.pie != Vector3.INF and st.resb < 0.01, "%.3f m" % st.resb)
		check("AXE (%s): todo a un pie, la que patea no toca el suelo" % n, st.libre > 0.1 and st.libre < 9.0, "%.3f m" % st.libre)
		lados_axe.append(st.lado)
	check("AXE: patea la pierna libre de cada lado", lados_axe.size() == 2 and lados_axe[0] == -lados_axe[1] and lados_axe[0] != 0, str(lados_axe))
var lados_axe := []

func t_wheel_twist() -> void:
	# Mortal atrás parado + GIRO durante distintos tiempos → ¼ (Hyper), ½, 1 vuelta
	var res := {}
	for hold in [5, 13, 26]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0
			i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f < 25
			i.jump_held = f < 25
			i.twist = 1.0 if f >= 14 and f < 14 + hold else 0.0
			if f == 0: i.rot = Vector2.ZERO, 150,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		res[hold] = moves.duplicate()
	check("GIRO: un toque corto = ¼ de giro (Hyper)", "Backflip Hyper" in res[5], str(res[5]))
	check("GIRO: algo más = medio giro (Back Half)", "Back Half" in res[13], str(res[13]))
	check("GIRO: mantenerlo = tirabuzón completo (Piru)", "Piru" in res[26], str(res[26]))
	# El mismo joystick gira cualquier mortal: adelante y lateral
	for fl in [[Vector2(0, 1), "Front Full"], [Vector2(1, 0), "Sideflip Twist"]]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var flv: Vector2 = fl[0]
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0
			i.flick = flv if f == 0 else Vector2.ZERO
			i.tuck = f < 25; i.jump_held = f < 25
			i.twist = -1.0 if f >= 12 and f < 38 else 0.0, 150,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		check("GIRO: también en %s" % fl[1], fl[1] in moves, str(moves))
	# Cork: mortal atrás corriendo + vuelta completa de GIRO; Cork 720 con dos vueltas
	for c in [[26, "Piru"], [52, "Piru 540|Piru 720"]]:       # (con un salto real en carrera: 540 o 720)
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		player.inercia_libre = true
		var hold: int = c[0]
		var st := {"t0": -1}
		await run(func(i, f):
			i.stick_twist = true
			i.move = Vector2(0, 1)
			var go: bool = f == 50
			i.jump_pressed = go
			i.flick = Vector2(0, -1) if go else Vector2.ZERO
			if go: st.t0 = f
			var since: int = f - st.t0 if st.t0 >= 0 else -1
			i.tuck = since >= 0 and since < 30; i.jump_held = i.tuck
			i.twist = 1.0 if since >= 10 and since < 10 + hold else 0.0
			if since > 20: i.move = Vector2.ZERO, 220,
			func(): return st.t0 >= 0 and _f > st.t0 + 10 and player.state in [PlayerController.State.GROUND, PlayerController.State.ROLL, PlayerController.State.CRASH])
		var names: Array = String(c[1]).split("|")
		check("Rueda ATRÁS corriendo + GIRO (suelto) = %s" % c[1].replace("|", " o "), moves.any(func(m): return names.any(func(nm): return String(m) == nm or String(m).begins_with(nm + " "))), str(moves))
	# Cork y rondada ya no se confunden: GIRO inclinado antes de saltar no hace rondada
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	player.inercia_libre = true
	await run(func(i, f):
		i.stick_twist = true
		i.move = Vector2(0, 1)
		i.rot = Vector2(0.7, -0.7) if f >= 40 else Vector2.ZERO
		i.rot_flick = Vector2(0.7, -0.7) if f == 40 else Vector2.ZERO
		i.twist = i.rot.x
		i.jump_pressed = f == 46
		i.flick = Vector2(0, -1) if f == 46 else Vector2.ZERO
		i.tuck = f >= 46 and f < 76; i.jump_held = i.tuck
		if f > 92: i.rot = Vector2.ZERO; i.twist = 0.0, 220,
		func(): return _f > 60 and player.state in [PlayerController.State.GROUND, PlayerController.State.ROLL, PlayerController.State.CRASH])
	check("GIRO inclinado justo antes de ATRÁS: sale el piru, no la rondada", not "Round-off" in moves and moves.any(func(m): return m.begins_with("Piru")), str(moves))
	# Sideflip corriendo: se pone de lado antes de despegar y avanza girando, mirando al lado
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var sd := {"face": Vector3.ZERO, "vel": Vector3.ZERO, "z0": 0.0, "load_turned": false}
	await run(func(i, f):
		i.stick_twist = true
		i.move = Vector2(0, 1)
		i.jump_pressed = f == 50
		i.flick = Vector2(-1, 0) if f == 50 else Vector2.ZERO
		i.tuck = f >= 50 and f < 80; i.jump_held = i.tuck
		if player.jump_load > 0.0 and player.facing.angle_to(Vector3.FORWARD) > 0.6:
			sd.load_turned = true
		if f == 50: sd.z0 = player.global_position.z
		if player.state == PlayerController.State.AIR and player.tricks.air_time > 0.3 and sd.face == Vector3.ZERO:
			sd.face = player.facing; sd.vel = player.horizontal_velocity()
		if f > 60: i.move = Vector2(0, 0.3), 200,
		func(): return _f > 60 and player.state != PlayerController.State.AIR and sd.face != Vector3.ZERO)
	var side_ang := rad_to_deg(sd.face.angle_to(Vector3.FORWARD))
	check("Sideflip en carrera: gira el cuerpo de lado ya en la flexión previa", sd.load_turned, "")
	check("Sideflip en carrera: en el aire de perfil (~82°) y avanza hacia delante", side_ang > 60.0 and side_ang < 95.0 and sd.vel.z < -2.0,
		"mira %.0f° · vel %s" % [side_ang, sd.vel])
	check("Sideflip en carrera: reconocido y su eje es la carrera (avanza)", "Sideflip" in moves and player.global_position.z < sd.z0 - 2.0, "%s dz %.1f" % [moves, player.global_position.z - sd.z0])
	# Sideflip parado: también se pone de lado y gira hacia delante (como un mortal adelante de lado)
	for fl in [Vector2(-1, 0), Vector2(1, 0)]:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		var sp := {"face": Vector3.ZERO, "head": 0.0, "x0": player.global_position.x}
		await run(func(i, f):
			i.jump_pressed = f == 20
			i.flick = fl if f == 20 else Vector2.ZERO
			i.tuck = f >= 20 and f < 50; i.jump_held = i.tuck
			if player.state == PlayerController.State.AIR:
				var sk: Skeleton3D = game.rig.human.skeleton
				var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(_head_bone(sk)).origin
				var pp: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
				if absf(player.tricks.total_roll) > 1.2 and sp.face == Vector3.ZERO:
					sp.face = player.facing; sp.head = (hp - pp).z, 200,
			func(): return _f > 30 and player.state != PlayerController.State.AIR and sp.face != Vector3.ZERO)
		var ang := rad_to_deg(sp.face.angle_to(Vector3.FORWARD))
		check("Sideflip parado (%s): de lado (%.0f°), la cabeza va hacia delante y no se desplaza al lado" % ["izq." if fl.x < 0 else "der.", ang],
			"Sideflip" in moves and ang > 60.0 and ang < 95.0 and sp.head < -0.2 and absf(player.global_position.x - sp.x0) < 0.3,
			"%s cabeza %.2f dx %.2f" % [moves, sp.head, player.global_position.x - sp.x0])
	# Sideflip hacia donde se dirige al personaje: mirando al frente, joystick a la derecha = avanza a la derecha
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var sj := {"p0": Vector3.ZERO, "face": Vector3.ZERO, "head": Vector3.ZERO}
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.RIGHT
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y)))) if f >= 20 and f < 40 else Vector2.ZERO
		i.jump_pressed = f == 20
		i.flick = Vector2(-1, 0) if f == 20 else Vector2.ZERO
		i.tuck = f >= 20 and f < 50; i.jump_held = i.tuck
		if f == 20: sj.p0 = player.global_position
		if player.state == PlayerController.State.AIR and absf(player.tricks.total_roll) > 1.2 and sj.face == Vector3.ZERO:
			var sk: Skeleton3D = game.rig.human.skeleton
			sj.face = player.facing
			sj.head = sk.global_transform * sk.get_bone_global_pose(_head_bone(sk)).origin - sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin, 200,
		func(): return _f > 30 and player.state != PlayerController.State.AIR and sj.face != Vector3.ZERO)
	var dj: Vector3 = player.global_position - sj.p0
	check("Sideflip con el joystick a la derecha: gira y avanza hacia la derecha (de lado, cabeza delante)",
		"Sideflip" in moves and dj.x > 1.0 and absf(dj.z) < 0.6 and rad_to_deg(sj.face.angle_to(Vector3.RIGHT)) < 95.0 and rad_to_deg(sj.face.angle_to(Vector3.RIGHT)) > 60.0 and sj.head.x > 0.2,
		"%s desplaz (%.2f, %.2f) mira %s cabeza %s" % [moves, dj.x, dj.z, sj.face, sj.head])

## Sideflip pedido ya en el aire (SALTO y luego el botón SIDE FLIP, como se juega en el móvil):
## el cuerpo se pone de lado enseguida y el mortal avanza hacia delante, como un mortal adelante de
## lado, hacia donde se dirige al personaje (corriendo recto = recto; joystick a la derecha = derecha).
func _head_bone(sk: Skeleton3D) -> int:
	var b := sk.find_bone("head")
	return b if b >= 0 else sk.find_bone("Head")

func t_sideflip_air() -> void:
	# El último dato: true = con el botón SIDE FLIP real (flip_press y controles del móvil); false = con la rueda
	var ctrl := Settings.trick_controls
	for cfg in [[Vector2(-1, 0), Vector3.FORWARD, false], [Vector2(1, 0), Vector3.FORWARD, false], [Vector2(-1, 0), Vector3.RIGHT, false],
			[Vector2(-1, 0), Vector3.FORWARD, true], [Vector2(1, 0), Vector3.FORWARD, true]]:
		var boton: bool = cfg[2]
		Settings.trick_controls = 5 if boton else ctrl
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		var wd: Vector3 = cfg[1]
		var sa := {"p0": Vector3.ZERO, "face": Vector3.ZERO, "head": Vector3.ZERO, "air_f": -1}
		await run(func(i, f):
			var y := player.camera_yaw
			var mv := wd if f < 75 else Vector3.ZERO
			i.move = Vector2(mv.dot(Vector3(cos(y), 0, -sin(y))), mv.dot(Vector3(-sin(y), 0, -cos(y))))
			if wd == Vector3.RIGHT and f < 40: i.move = Vector2(0, 1)          # corre recto y gira el joystick en el aire
			i.jump_pressed = f == 40
			if player.state == PlayerController.State.AIR and sa.air_f < 0: sa.air_f = f
			var fl: bool = sa.air_f >= 0 and f == sa.air_f + 3
			i.flick = cfg[0] if fl and not boton else Vector2.ZERO
			i.flip_press = (0 if cfg[0].x > 0 else 4) if fl and boton else 99
			if fl: sa.p0 = player.global_position
			if player.state == PlayerController.State.AIR and absf(player.tricks.total_roll) > 1.2 and sa.face == Vector3.ZERO:
				var sk: Skeleton3D = game.rig.human.skeleton
				sa.face = player.facing
				sa.head = sk.global_transform * sk.get_bone_global_pose(_head_bone(sk)).origin - sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin, 240,
			func(): return sa.air_f >= 0 and _f > sa.air_f + 10 and player.state != PlayerController.State.AIR)
		var dir: Vector3 = Vector3.FORWARD if wd == Vector3.FORWARD else (Vector3.FORWARD + Vector3.RIGHT).normalized()
		var d: Vector3 = player.global_position - sa.p0
		d.y = 0.0
		var side_ang := rad_to_deg(sa.face.angle_to(d.normalized())) if d.length() > 0.3 else 0.0
		var head_fwd: float = Vector3(sa.head.x, 0, sa.head.z).dot(d.normalized()) if d.length() > 0.3 else 0.0
		var cae := rad_to_deg(player.facing.angle_to(d.normalized())) if d.length() > 0.3 else 180.0
		if boton:
			check("Sideflip con el botón SIDE FLIP (%s): cae mirando hacia delante (%.0f°)" % ["izq." if cfg[0].x < 0 else "der.", cae], cae < 65.0, "%.0f" % cae)
		check("Sideflip en el aire (%s%s%s): de lado (%.0f° respecto al avance), cabeza hacia delante (%.2f), avanza %.1f m" % [
			"botón " if boton else "", "izq." if cfg[0].x < 0 else "der.", ", joystick a la derecha" if wd == Vector3.RIGHT else "", side_ang, head_fwd, d.length()],
			"Sideflip" in moves and side_ang > 60.0 and side_ang < 95.0 and head_fwd > 0.2 and d.length() > 0.9
			and (wd == Vector3.FORWARD or d.x > 0.8), "%s desplaz %s" % [moves, d])
	Settings.trick_controls = ctrl

## Controles definitivos: VAULT, AGARRAR, tricking de suelo con el joystick derecho, Kip-up.
func t_new_controls() -> void:
	# VAULT (sin SALTO) supera el obstáculo
	await place(Vector3(0, 0.1, 2), Vector3.FORWARD)
	var st := {"p": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.8)
		i.vault_pressed = not st.p and player.global_position.z <= -4.85
		st.p = st.p or i.vault_pressed, 200,
		func(): return st.p and _f > 16 and player.state == PlayerController.State.GROUND)
	check("VAULT: botón propio supera el obstáculo", ("Speed Vault" in moves or "Step Vault" in moves) and player.global_position.z < -6.5, "%s z %.2f" % [moves, player.global_position.z])
	# VAULT + joystick derecho lateral = Reverse Vault
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	st.p = false
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		i.rot = Vector2(1, 0) if player.global_position.z <= -12.0 else Vector2.ZERO
		i.vault_pressed = not st.p and player.global_position.z <= -12.9
		st.p = st.p or i.vault_pressed, 200,
		func(): return st.p and _f > 16 and player.state == PlayerController.State.GROUND)
	check("VAULT + joystick derecho →: Reverse Vault", "Reverse Vault" in moves, str(moves))
	# AGARRAR junto a una pared alta = trepar; colgado del borde, AGARRAR = SOLTAR
	await place(Vector3(0, 0.1, -34.5), Vector3.FORWARD)
	var hung := {"v": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.8) if not hung.v else Vector2.ZERO
		i.grab_pressed = not hung.get("p", false) and player.global_position.z <= -37.2
		hung.p = hung.get("p", false) or i.grab_pressed
		hung.v = hung.v or player.state == PlayerController.State.HANG, 160,
		func(): return hung.v)
	var grabbed := player.state == PlayerController.State.HANG and "Wall Climb" in moves
	await run(func(i, f): i.grab_pressed = f == 20, 40)
	check("AGARRAR: trepa la pared, se agarra al borde y AGARRAR otra vez lo suelta", grabbed and player.state != PlayerController.State.HANG, "%s %s" % [moves, PlayerController.STATE_NAMES[player.state]])
	# Tricking de suelo: ver t_ground_skills (habilidades con apoyo real y enlaces)
	# Sin SALTO y sin mantener el joystick (gesto suelto) no hay movimiento de suelo
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f): i.flick = Vector2(1, 0) if f == 0 else Vector2.ZERO, 40)
	check("Suelo: un gesto suelto no dispara la rueda (hay que inclinar el joystick)", moves.is_empty() and player.state == PlayerController.State.GROUND, str(moves))
	# Kong Vault → Frontflip: VAULT a sprint y joystick derecho ↑ durante el vault
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	st.p = false
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		st.p = st.p or player.state == PlayerController.State.VAULT
		i.kong_hold = f > 8 and not st.p                     # el kong, manteniendo SALTO
		i.flick = Vector2(0, 1) if player.state == PlayerController.State.VAULT and player.state_time > 0.1 and player.state_time < 0.13 else Vector2.ZERO, 220,
		func(): return st.p and _f > 30 and player.state == PlayerController.State.GROUND)
	check("Combo Kong Vault → Frontflip (Kong Front)", "Kong Vault" in moves and "Kong Front" in moves, str(moves))
	# Wall Run → Wall Flip: en la pared, joystick derecho ↓
	await place(Vector3(11.0, 0.1, 6.5), Vector3.FORWARD)
	var wst := {"done": false, "s": false}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		i.jump_pressed = not wst.s and player.global_position.z <= 1.2      # ya lanzado, al llegar a la pared (por sitio, no por tiempo)
		wst.s = wst.s or i.jump_pressed
		i.jump_held = wst.s
		var go: bool = player.state == PlayerController.State.WALLRUN and player.state_time > 0.3 and not wst.done
		i.flick = Vector2(0, -1) if go else Vector2.ZERO
		wst.done = wst.done or go, 240,
		func(): return wst.done and player.state == PlayerController.State.GROUND)
	check("Combo Wall Run → Wall Flip (joystick ↓ en la pared)", "Wall Run" in moves and ("Wall Flip" in moves or "Wall Gainer" in moves), str(moves))
	# Kip-up tras una caída
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD, 0)
	await run(func(i, f):
		i.jump_pressed = f == 0; i.jump_held = true
		i.flick = Vector2(0, 1) if f == 2 else Vector2.ZERO
		i.tuck = false, 200, func(): return player.state == PlayerController.State.CRASH)   # (mortal adelante sin agruparse: cae mal)
	var crashed := player.state == PlayerController.State.CRASH
	await run(func(i, f): i.jump_pressed = f == 25, 120, func(): return "Kip-up" in moves)
	check("Kip-up: SALTO tras una caída levanta al personaje", crashed and "Kip-up" in moves, "%s %s" % [crashed, moves])
	await run(func(i, f): pass, 90, func(): return player.state == PlayerController.State.GROUND)

func t_combo_logic() -> void:
	var a := ComboSystem.new()
	for m in ["Speed Vault", "Wall Run", "Kong Vault", "Tic Tac", "Precision Jump"]:
		a.add_move(m)
	var va := a.bank()
	var b := ComboSystem.new()
	for k in 5:
		b.add_move("Speed Vault")
	var vb := b.bank()
	check("Combo: variedad puntúa mucho más que repetir", va > vb * 4, "variado %d vs repetido %d" % [va, vb])
	var c := ComboSystem.new()
	c.add_move("Kong Vault")
	c.add_move("Backflip", 1.25, {"difficulty": 1.0})
	var before := c.current_value()
	c.bail()
	check("Combo: caída pierde el combo", c.total_score == 0 and before > 0, "")
	var d := ComboSystem.new()
	d.add_move("Wall Run")
	d.tick(0.5, true, 8.0)
	check("Combo: se mantiene en el aire", d.active, "")
	d.tick(3.0, false, 0.0)
	check("Combo: se cierra al quedarse parado", not d.active and d.total_score > 0, "")
	# Integración: un combo real del juego suma puntos
	var g: ComboSystem = game.combo
	g.reset_all()
	await _run_at_obstacle(Vector3(0, 0.1, 2), 0.8, false, -4.85)
	await run(func(i, f): pass, 160, func(): return not g.active)
	check("Combo en juego: el vault suma puntos al cerrarse", g.total_score > 0, "total %d" % g.total_score)

func t_flow() -> void:
	var fl := FlowSystem.new()
	for m in ["Speed Vault", "Wall Run", "Kong Vault", "Backflip", "Precision Jump"]:
		fl.on_move(m, 1.0, {"difficulty": 1.2})
		fl.on_land("clean", m == "Backflip", false)
	var varied := fl.value
	var sp := FlowSystem.new()
	for k in 8:
		sp.on_move("Backflip", 1.0, {"difficulty": 1.0})
		sp.on_land("clean", true, false)
	check("Flow: una línea variada sube mucho más que repetir el mismo mortal", varied > 55.0 and sp.value < 25.0, "variado %.0f · spam %.0f" % [varied, sp.value])
	var env := FlowSystem.new().on_move("Kong Vault", 1.0, {})
	var flat := FlowSystem.new().on_move("Sideflip", 1.0, {"difficulty": 1.0})
	check("Flow: aprovechar el entorno suma más que un truco en plano de dificultad parecida", env > flat, "kong %.1f · sideflip %.1f" % [env, flat])
	var c := FlowSystem.new()
	c.value = 80.0
	c.on_land("sloppy", true, false)
	var after_sloppy := c.value
	c.on_land("crash", true, false)
	check("Flow: forzado resta y caída lo pierde casi todo", after_sloppy < 70.0 and c.value < 15.0, "forzado %.0f · caída %.0f" % [after_sloppy, c.value])
	var d := FlowSystem.new()
	d.value = 70.0
	for k in 60: d.tick(1.0 / 60.0, true)
	var moving := d.value
	for k in 120: d.tick(1.0 / 60.0, false)
	check("Flow: se mantiene en movimiento y se apaga parado", moving > 68.0 and d.value < 50.0, "1 s moviéndose %.1f · 2 s parado %.1f" % [moving, d.value])
	var b := FlowSystem.new()
	b.value = 100.0
	check("Flow: extra pequeño y solo por encima de 60", b.boost() == 1.0 and FlowSystem.new().boost() == 0.0, "")
	# En juego: con flow lleno el sprint es algo más rápido, nunca exagerado
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"max": 0.0}
	await run(func(i, f):
		player.flow_boost = 1.0
		i.move = Vector2(0, 1); i.sprint = true
		if f > 45: st.max = maxf(st.max, player.speed()), 120)      # pasado el empujón de salida: aquí se mide la carrera
	player.flow_boost = 0.0
	check("Flow en juego: sprint +6 % como máximo", st.max > player.t.sprint_speed * 1.03 and st.max < player.t.sprint_speed * 1.08, "vel %.2f" % st.max)
	# El juego conecta el flow: un vault real lo sube
	game.flow.reset()
	await _run_at_obstacle(Vector3(0, 0.1, 2), 0.8, false, -4.85)
	check("Flow en juego: el vault real lo sube y aparece en el HUD", game.flow.value > 5.0 and game.ui.flow_label.text.begins_with("FLOW"), "flow %.1f · %s" % [game.flow.value, game.ui.flow_label.text])

func t_spanish_names() -> void:
	var missing := []
	for pn in 4:
		for rn in 3:
			for sn in 3:
				for th in 7:
					for back in [true, false]:
						for mv in [true, false]:
							for wall in [true, false]:
								for st in ["", "cork", "aerial", "kick", "cartwheel", "roundoff", "bhs"]:
									for kind in ["", "vault", "ledge"]:
										var n: String = TrickSystem.trick_name(pn, rn, sn, th, back, mv, wall, st, kind, "Kong Vault" if kind == "vault" else "")
										# «Cork» se queda en inglés a propósito (así lo llaman los atletas)
										if n != "" and MoveNames.es(n) == n and not n.begins_with("Cork") and not n in missing:
											missing.append(n)
	for n in ["Speed Vault", "Lazy Vault", "Step Vault", "Kong Vault", "Dash Vault", "Wall Run", "Tic Tac", "Cat Leap",
			"Ledge Grab", "Precision Jump", "Safety Roll", "Roll", "Wall Jump", "Wall Climb", "Climb Up", "Mantle", "Step Up"]:
		if MoveNames.es(n) == n:
			missing.append(n)
	check("Nombres en español: todos los trucos y movimientos tienen traducción", missing.is_empty(), str(missing))
	check("Nombres en español: ejemplos", MoveNames.es("Backflip") == "Mortal atrás" and MoveNames.es("Round-off") == "Rondada" and MoveNames.es("Back Handspring") == "Flic-flac", "")

func t_camera_spring_hitch() -> void:
	# Fotogramas lentos (carga de un mapa, p. ej. al entrar en FREERUN CREATOR) justo después de
	# aterrizar: el muelle del rebote de la cámara no puede divergir (antes acababa en el infinito)
	var d: CameraDirector = game.camera.director
	d._on_landed({"impact": 12.0})
	var ok := true
	for i in 30:
		d.update(0.4, func(_s): return 1.0)
		ok = ok and d.shake_offset().is_finite() and absf(d.shake_offset().y) < 1.0
	for i in 60:
		d.update(1.0 / 60.0, func(_s): return 1.0)
	await get_tree().process_frame
	check("Cámara: fotogramas lentos tras aterrizar no disparan el rebote (sigue finito y < 1 m)", ok and game.camera.cam.global_position.is_finite(), str(d.shake_offset()))

func t_camera() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 0
	touch.visible = true
	touch.size = Vector2(1560, 720)
	touch.collect()
	var tch := func(idx: int, pos: Vector2, pressed: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = idx; e.position = pos; e.pressed = pressed
		touch._on_touch(e)
	var drg := func(idx: int, pos: Vector2, rel: Vector2) -> void:
		var e := InputEventScreenDrag.new()
		e.index = idx; e.position = pos; e.relative = rel
		touch._on_drag(e)
	var hp := touch.camera_hint_pos()
	var free_spot := true
	for k in touch.zones():
		var r: float = touch.hit_radii()[k]
		if hp.distance_to(touch.zones()[k]) < r + 30.0:
			free_spot = false
	check("Cámara táctil: la indicación está en zona libre (no encima de botones)", free_spot and not touch._is_move_side(hp), "pos %s" % hp)
	# Correr con el pulgar izquierdo y girar la cámara con otro dedo a la vez
	tch.call(0, Vector2(200, 560), true)
	drg.call(0, Vector2(200, 460), Vector2(0, -100))
	tch.call(1, hp, true)
	drg.call(1, hp + Vector2(60, 0), Vector2(60, 0))
	var fr := touch.collect()
	check("Cámara táctil: arrastrar en zona libre gira la cámara mientras se corre", fr.camera_delta.x > 0.2 and fr.move.y > 0.9 and fr.flick == Vector2.ZERO, "cam %s move %s" % [fr.camera_delta, fr.move])
	tch.call(1, hp + Vector2(60, 0), false)
	tch.call(0, Vector2(200, 460), false)
	# Franja superior izquierda: también cámara (no arranca el joystick de movimiento)
	tch.call(2, Vector2(250, 80), true)
	drg.call(2, Vector2(300, 80), Vector2(50, 0))
	fr = touch.collect()
	check("Cámara táctil: franja superior izquierda = cámara", fr.camera_delta.x > 0.1 and fr.move == Vector2.ZERO, "cam %s move %s" % [fr.camera_delta, fr.move])
	tch.call(2, Vector2(300, 80), false)
	# Con el joystick ya agarrado, otro dedo en la mitad izquierda gira la cámara (no roba el joystick)
	tch.call(4, Vector2(200, 560), true)
	drg.call(4, Vector2(200, 460), Vector2(0, -100))
	tch.call(5, Vector2(420, 420), true)
	drg.call(5, Vector2(490, 420), Vector2(70, 0))
	fr = touch.collect()
	check("Cámara táctil: segundo dedo en la zona del joystick = cámara (el joystick sigue moviendo)", fr.camera_delta.x > 0.2 and fr.move.y > 0.9, "cam %s move %s" % [fr.camera_delta, fr.move])
	tch.call(5, Vector2(490, 420), false)
	tch.call(4, Vector2(200, 460), false)
	touch.collect()
	# Mover y girar la cámara a la vez con "relative" corrupto (el navegador lo calcula respecto
	# al otro dedo): la cámara solo gira lo que se mueve su dedo, sin saltos
	tch.call(6, Vector2(200, 560), true)
	tch.call(7, hp, true)
	var camx := 0.0
	for k in 12:
		drg.call(6, Vector2(200 + (k % 2) * 40, 500 - k * 5), Vector2(-300, 250))      # dedo de mover
		drg.call(7, hp + Vector2(5 * (k + 1), 0), Vector2(400, -300))                   # cámara: 5 px por evento
		var fr2 := touch.collect()
		camx += fr2.camera_delta.x
	var want := 60.0 * 0.006 * Settings.camera_sensitivity
	check("Cámara táctil: moviendo y girando a la vez no da saltos (gira %.3f, esperado %.3f)" % [camx, want], absf(camx - want) < 0.01, "")
	tch.call(7, hp + Vector2(60, 0), false)
	tch.call(6, Vector2(240, 445), false)
	touch.collect()
	touch._time += 1.0
	tch.call(3, hp, true); tch.call(3, hp, false)
	touch._time += 0.15
	tch.call(3, hp + Vector2(10, 5), true); tch.call(3, hp, false)
	fr = touch.collect()
	check("Cámara táctil: doble toque = recentrar", fr.camera_recenter, "")
	touch.collect()
	Settings.trick_controls = old_mode
	touch.visible = false
	# Comportamiento de la cámara en juego
	var cam: CameraRig = game.camera
	game.router.take_camera()
	# Varios pasos de física sin fotograma entre medias (móvil con FPS bajos): nada se pierde
	await run(func(i, f): i.camera_delta = Vector2(0.1, 0) if f < 3 else Vector2.ZERO, 6)
	var acc: Dictionary = game.router.take_camera()
	check("Cámara: no pierde arrastres aunque la física dé varios pasos por fotograma", absf(acc.delta.x - 0.3) < 0.001, "acumulado %s (esperado 0.3)" % acc.delta)
	cam.set_process(true)
	# carrera larga hacia −Z por el pasillo libre del parque de barras (x −30), sin chocar con nada
	await place(Vector3(-30.5, 0.1, 35), Vector3.FORWARD)
	cam.snap()
	var behind := cam.yaw
	# El atleta corre siempre hacia el mismo punto del mundo (−Z), gire como gire la cámara.
	var north := func(i, f):
		var y := player.camera_yaw
		i.move = Vector2(sin(y), cos(y))
	await run(func(i, f): if f < 10: i.camera_delta = Vector2(0.15, 0), 20)
	var turned := absf(angle_difference(cam.yaw, behind))
	Settings.camera_mode = 0
	await run(north, 60)
	var held := absf(angle_difference(cam.yaw, behind))
	check("Cámara híbrida: el giro manual se respeta al correr (no lucha contra el jugador)", turned > 1.2 and held > 1.0, "girada %.2f · tras 1 s corriendo %.2f" % [turned, held])
	await run(north, 300)
	var kept := absf(angle_difference(cam.yaw, behind))
	check("Cámara híbrida: un giro grande del jugador se respeta (no da la vuelta sola)", kept > 1.0, "desvío %.2f" % kept)
	# Desvío pequeño (~0,4 rad): sí lo corrige suavemente al correr (de vuelta en la salida: más allá hay un paso bajo)
	await place(Vector3(-30.5, 0.1, 6), Vector3.FORWARD)
	await run(func(i, f): i.camera_recenter = f == 0, 60)
	await run(func(i, f): if f < 3: i.camera_delta = Vector2(0.13, 0), 6)
	await run(north, 420)
	var follow := absf(angle_difference(cam.yaw, behind))
	check("Cámara híbrida: corrige sola los desvíos pequeños al correr", follow < 0.2, "desvío %.2f" % follow)
	await run(func(i, f): if f < 10: i.camera_delta = Vector2(0.15, 0), 20)
	await run(func(i, f): i.camera_recenter = f == 0, 40)
	var rec := absf(angle_difference(cam.yaw, atan2(-player.facing.x, -player.facing.z)))
	check("Cámara: recentrar la coloca detrás del atleta", rec < 0.1, "desvío %.2f" % rec)
	Settings.camera_mode = 1
	await run(func(i, f): if f < 10: i.camera_delta = Vector2(0.15, 0), 20)
	var m0 := cam.yaw
	await run(north, 240)
	check("Cámara manual: no se realinea sola", absf(angle_difference(cam.yaw, m0)) < 0.05 and absf(angle_difference(m0, behind)) > 1.0, "cambio %.3f" % absf(angle_difference(cam.yaw, m0)))
	Settings.camera_mode = 0
	var old_h := Settings.camera_height
	Settings.camera_height = 1.5
	await run(func(i, f): pass, 120)
	var high_y := cam.cam.global_position.y - player.global_position.y
	Settings.camera_height = 0.7
	await run(func(i, f): pass, 160)
	var low_y := cam.cam.global_position.y - player.global_position.y
	Settings.camera_height = old_h
	check("Cámara: la altura se puede ajustar", high_y > low_y + 0.6, "alta %.2f · baja %.2f" % [high_y, low_y])
	# Mirando hacia arriba al máximo en llano: la cámara no baja al suelo ni se acerca al atleta
	await place(Vector3(-30, 0.1, 30), Vector3.FORWARD)
	cam.snap()
	var gd := {"min_d": 99.0, "min_y": 99.0}
	await run(func(i, f):
		i.camera_delta = Vector2(0, -0.2) if f < 10 else Vector2.ZERO
		if f > 20:
			gd.min_d = minf(gd.min_d, cam.cam.global_position.distance_to(player.global_position + Vector3.UP * 1.1))
			gd.min_y = minf(gd.min_y, cam.cam.global_position.y - player.global_position.y), 90)
	check("Cámara: mirando arriba en llano no baja al suelo ni se pega (%.2f m de alto, %.2f m del atleta)" % [gd.min_y, gd.min_d], gd.min_y > 0.8 and gd.min_d > CameraRig.PRO_LEN * 0.9, "")
	# Arrastre casi horizontal: gira sin cambiar la inclinación
	var p0 := cam.pitch
	await run(func(i, f): i.camera_delta = Vector2(0.1, 0.03) if f < 5 else Vector2.ZERO, 8)
	check("Cámara: arrastrar en horizontal (algo torcido) no inclina la cámara", absf(cam.pitch - p0) < 0.01, "cambio %.3f" % absf(cam.pitch - p0))
	cam.set_process(false)
	player.camera_yaw = 0.0

func t_respawn_repeat() -> void:
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	await run(func(i, f): i.move = Vector2(0, 1), 50)
	var moved := player.global_position.distance_to(Vector3(0, 0, 6)) > 2.0
	await run(func(i, f): i.respawn_pressed = f == 0, 5)
	check("Repetir: reaparece en la salida", moved and player.global_position.distance_to(Vector3(0, 0.1, 6)) < 0.3,
		"pos %s" % str(player.global_position))
	await frames(20)
	await _run_at_obstacle(Vector3(0, 0.1, 2), 0.8, false, -4.85)
	check("Repetir: el recorrido vuelve a funcionar", "Speed Vault" in moves or "Step Vault" in moves, str(moves))

func t_modes() -> void:
	for id in GameModes.LIST:
		game.start_mode(id)
		await frames(10)
		check("Modo %s: arranca" % id, game.mode != null and game.mode.id == id and game.mode.status_text() != "", "")
	game.start_mode("challenge")
	game.camera.set_process(false)
	var ch = game.mode
	player.global_position = ch.checkpoints[0] - Vector3.UP * 0.9
	player.velocity = Vector3(0, 0, -3)
	await frames(3)
	check("Challenge: detecta checkpoint", ch.next >= 1, "next %d" % ch.next)

## Distribución táctil: botones grandes, sin solapes entre zonas y dentro de pantalla
## (iPhone 19,5:9, Android 16:9 y tablet 4:3, con tamaño normal y máximo).
func t_touch_layout() -> void:
	var touch: TouchControls = game.ui.touch
	var old_scale := Settings.control_scale
	var problems: Array[String] = []
	# Direcciones principales anchas (±30°), diagonales estrechas
	for pair in [[25.0, 0], [-28.0, 0], [35.0, 1], [62.0, 2], [118.0, 2], [125.0, 3], [178.0, 4], [-155.0, 4], [-140.0, -3], [-95.0, -2], [-50.0, -1]]:
		var v := Vector2.from_angle(deg_to_rad(pair[0]))
		if TouchControls.sector_of(v) != pair[1]:
			problems.append("sector %d° -> %d (esperado %d)" % [int(pair[0]), TouchControls.sector_of(v), pair[1]])
	var old_mode := Settings.trick_controls
	for combo in [[0, Vector2(1560, 720)], [0, Vector2(1280, 720)], [0, Vector2(960, 720)], [3, Vector2(1560, 720)], [3, Vector2(1280, 720)], [3, Vector2(960, 720)],
			[4, Vector2(1560, 720)], [4, Vector2(1542, 720)], [4, Vector2(1280, 720)], [4, Vector2(960, 720)]]:
		Settings.trick_controls = combo[0]
		var sz: Vector2 = combo[1]
		for sc in [1.0, 1.4]:
			Settings.control_scale = sc
			touch.size = sz
			var hr := touch.hit_radii()
			var zones := touch.zones()
			if touch.stick_enabled():
				zones["joy"] = touch._joy_idle()
				hr["joy"] = TouchControls.JOY_R * touch._s()
			var names := zones.keys()
			for i in names.size():
				var c: Vector2 = zones[names[i]]
				var r: float = hr[names[i]]
				if c.x - r < -4 or c.y - r < -4 or c.x + r > sz.x + 4 or c.y + r > sz.y + 4:
					problems.append("%s fuera %s x%.1f" % [names[i], sz, sc])
				for j in range(i + 1, names.size()):
					var c2: Vector2 = zones[names[j]]
					if c.distance_to(c2) < r + hr[names[j]]:
						problems.append("%s/%s solapan %s x%.1f modo %d" % [names[i], names[j], sz, sc, combo[0]])
	Settings.control_scale = 1.0
	touch.size = Vector2(1560, 720)
	Settings.trick_controls = 3
	var big: bool = touch._jump_radius() >= 120.0 and touch._pad_radius() >= 140.0
	Settings.trick_controls = 0
	var big_stick: bool = touch._jump_radius() >= 100.0 and touch._rot_radius() >= 135.0 and touch._small_radius() >= 60.0 \
		and touch.zones().size() == 5
	Settings.trick_controls = old_mode
	Settings.control_scale = old_scale
	check("Táctil: zonas sin solapes y dentro de pantalla (doble joystick y cruceta)", problems.is_empty(), str(problems))
	check("Táctil: SALTO y cruceta grandes (>=1/3 y >=2/5 de la altura)", big, "")
	check("Táctil: solo 2 joysticks + SALTO, VAULT, AGARRAR y RODAR, todos grandes", big_stick, str(touch.zones().keys()))

## Sensación de aterrizaje: perfecto conserva el impulso, torcido lo pierde y tropieza.
func t_landing_feel() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f): i.move = Vector2(0, 1.0), 70)
	var v0 := player.speed()
	await run(func(i, f):
		i.move = Vector2(0, 1.0)
		i.jump_pressed = f == 0
		i.jump_held = true, 120,
		func(): return _f > 6 and player.state == PlayerController.State.GROUND)
	var q: String = landings[-1].quality if landings.size() > 0 else "none"
	var flex := player.land_impact
	await run(func(i, f): i.move = Vector2(0, 1.0), 18)         # recupera la carrera enseguida (sin tropezar)
	check("Aterrizaje limpio: conserva la carrera", q in ["perfect", "clean"] and player.speed() > v0 * 0.85 and player.stun <= 0.0,
		"%s %.1f -> %.1f" % [q, v0, player.speed()])
	check("Aterrizaje: flexión de recepción visible", flex > 0.2, "%.2f" % flex)
	# Anticipación: el salto pasa por la flexión antes de despegar
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"load": false}
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		st.load = st.load or player.jump_load > 0.0, 30,
		func(): return player.state == PlayerController.State.AIR)
	check("Salto con flexión previa (anticipación) y despegue", st.load and player.state == PlayerController.State.AIR, "")

## Trucos nuevos: patadas giratorias (SALTO otra vez en el aire / botón GIRO),
## mortales con tirabuzón completo y nombres según el despegue.
func t_new_tricks() -> void:
	# 360 Kick parado: salto y segundo toque de SALTO en el aire
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0 or f == 9
		i.jump_held = f < 2 or (f >= 9 and f < 11), 120,
		func(): return _f > 12 and player.state == PlayerController.State.GROUND)
	var q: String = landings[-1].quality if landings.size() > 0 else "none"
	check("360 Kick: segundo toque de SALTO en el aire", "360 Kick" in moves and q in ["perfect", "clean"], str(moves) + " " + q)
	# 540: dos toques en el aire
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0 or f == 10 or f == 16
		i.jump_held = f < 9, 120,           # (salto completo: con gravedad real, un saltito no da para 540)
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	q = landings[-1].quality if landings.size() > 0 else "none"
	check("540 Kick: dos toques en el aire (aterriza de espaldas)", "540 Kick" in moves and q in ["perfect", "clean"], str(moves) + " " + q)
	# Back Full: backflip + botón GIRO durante el mortal
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if f == 2 else Vector2.ZERO
		i.kick = f == 8, 120,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	q = landings[-1].quality if landings.size() > 0 else "none"
	check("Piru: mortal atrás + GIRO = tirabuzón completo", "Piru" in moves and q in ["perfect", "clean"], str(moves) + " " + q)
	# Nombres según despegue y tirabuzones (tabla de trucos)
	var TS := TrickSystem
	var cases := [
		[TS.trick_name(1, 0, 0, 0, true, false, true, "back", "wall", "wallclimb"), "Wall Flip"],
		[TS.trick_name(1, 0, 0, 0, true, true, false, "back", "vault", "Kong Vault"), "Kong Gainer"],
		[TS.trick_name(1, 0, 0, 0, false, true, false, "front", "vault", "Dash Vault"), "Dash Bomb"],
		[TS.trick_name(1, 0, 0, 2, true, true, false, "back"), "Piru"],
		[TS.trick_name(2, 0, 0, 2, true, false, false, "back"), "Full In"],
		[TS.trick_name(1, 0, 0, 4, true, false, false, "back"), "Piru 720"],
		[TS.trick_name(1, 0, 0, 1, false, false, false, "front"), "Arabian"],
		[TS.trick_name(1, 0, 0, 2, false, false, false, "front"), "Front Full"],
		[TS.trick_name(0, 1, 0, 1, false, true, false, "side"), "Sideflip Half"],
		[TS.trick_name(0, 0, 1, 2, false, true, false, "butterfly"), "Butterfly Twist"],
		[TS.trick_name(0, 0, 0, 4, false, true, false, "kick"), "Cheat 720"],
		[TS.trick_name(2, 0, 0, 4, true, true, false, "cork"), "Double Cork"],
	]
	var bad := cases.filter(func(c): return c[0] != c[1])
	check("Tabla de trucos: nombres de flips, twists, kicks y despegues", bad.is_empty(), str(bad))

## Variantes de vault elegidas con gesto justo antes de saltar.
func t_vault_variants() -> void:
	# VAULT + joystick derecho en diagonal: paso de ladrón (↗) y paso con giro (↙)
	for v in [[Vector2(0.7, 0.7), "Thief Vault"], [Vector2(-0.7, -0.7), "Turn Vault"]]:
		await place(Vector3(0, 0.1, 2), Vector3.FORWARD)
		var st := {"pressed": false, "peak": -INF, "vault_t": 0.0}
		var rv: Vector2 = v[0]
		var keep_running: bool = v[1] == "Thief Vault"
		await run(func(i, f):
			# En el paso con giro el jugador suelta el joystick al acabar (queda de cara al obstáculo)
			i.move = Vector2(0, 0.8) if keep_running or st.vault_t == 0.0 or player.state == PlayerController.State.VAULT else Vector2.ZERO
			var go: bool = not st.pressed and player.global_position.z <= -4.85
			i.rot = rv if player.global_position.z <= -4.0 and not st.pressed else Vector2.ZERO
			i.vault_pressed = go
			st.pressed = st.pressed or go
			if player.state == PlayerController.State.VAULT:
				st.peak = maxf(st.peak, player.global_position.y)
				st.vault_t += 1.0 / 60.0, 200,
			func(): return st.pressed and player.state == PlayerController.State.GROUND and player.state_time > 0.15)
		var nm: String = v[1]
		check("%s: VAULT + joystick derecho en diagonal, lo supera" % nm, nm in moves and player.global_position.z < -6.0, "%s z %.2f" % [str(moves), player.global_position.z])
		if nm == "Thief Vault":
			check("Thief Vault: trayectoria rasante y conserva la carrera", st.peak < 1.25 and player.speed() > 3.5, "pico %.2f vel %.2f" % [st.peak, player.speed()])
		else:
			var to_wall := player.facing.dot(Vector3.BACK)
			check("Turn Vault: más lento, cae frenado y mirando al obstáculo", st.vault_t > 0.45 and player.speed() < 1.0 and to_wall > 0.9,
				"duración %.2f vel %.2f mira %.2f" % [st.vault_t, player.speed(), to_wall])
	# Thief en caja profunda no es viable: hace la técnica normal
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	var st2 := {"pressed": false}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		var go: bool = not st2.pressed and player.global_position.z <= -12.9
		i.rot = Vector2(0.7, 0.7) if player.global_position.z <= -12.0 and not st2.pressed else Vector2.ZERO
		i.vault_pressed = go
		st2.pressed = st2.pressed or go, 200,
		func(): return st2.pressed and player.state == PlayerController.State.GROUND and player.global_position.z < -15.0)
	# a tope solo salen los dos pasos que conservan el impulso (pasavallas y reverso): el kong, solo manteniendo SALTO
	check("Thief Vault: no se fuerza en un obstáculo profundo (a tope sale el reverso, nunca un kong solo)", not "Thief Vault" in moves and not "Kong Vault" in moves and "Reverse Vault" in moves, str(moves))
	for v in [[Vector2(1, 0), "Reverse Vault", Vector3(0, 0.1, 2), 0.8, false, -4.85, -6.5],
			[Vector2(0, 1), "", Vector3(0, 0.1, -8), 1.0, true, -12.9, -15.0],
			[Vector2(0, -1), "", Vector3(0, 0.1, -8), 1.0, true, -12.9, -15.0]]:
		await place(v[2], Vector3.FORWARD)
		var st := {"pressed": false}
		var jz: float = v[5]
		var stick: float = v[3]
		var spr: bool = v[4]
		var fl: Vector2 = v[0]
		await run(func(i, f):
			i.move = Vector2(0, stick); i.sprint = spr
			var go: bool = not st.pressed and player.global_position.z <= jz
			i.flick = fl if go else Vector2.ZERO
			i.jump_pressed = go
			st.pressed = st.pressed or go, 200,
			func(): return st.pressed and player.state == PlayerController.State.GROUND and player.global_position.z < v[6])
		if v[1] == "":      # a tope un gesto + salto ya no saca kongs (doble kong, kash): pasa el obstáculo con lo que conserva el impulso
			var kongs := moves.filter(func(m): return "Kong" in String(m) or "Kash" in String(m))
			check("A tope, gesto %s + salto: supera el obstáculo sin kong automático" % str(fl), kongs.is_empty() and player.global_position.z < v[6], "%s z %.2f" % [str(moves), player.global_position.z])
			continue
		check("%s: gesto + salto ante el obstáculo, lo supera" % v[1], v[1] in moves and player.global_position.z < v[6], "%s z %.2f" % [str(moves), player.global_position.z])

# ------------------------------------------------------------------ habilidades de suelo

## Intérprete de gestos: flick, mantener, diagonal, arco, cambio de dirección, doble, soltar.
func t_gestures() -> void:
	var feed := func(g: GestureInterpreter, seq: Array) -> Array:
		var evs := []
		for v in seq:
			var e: Dictionary = g.update(v, 1.0 / 60.0, true)
			if not e.is_empty():
				evs.append(e)
		return evs
	var rep := func(v: Vector2, n: int) -> Array:
		var a := []
		for k in n: a.append(v)
		return a
	var g := GestureInterpreter.new()
	var e: Array = feed.call(g, rep.call(Vector2(0, -1), 10) + rep.call(Vector2.ZERO, 10))
	check("Gestos: flick rápido ↓", e.size() == 1 and e[0].type == "flick" and e[0].sector == -2, str(e))
	g = GestureInterpreter.new()
	e = feed.call(g, rep.call(Vector2(0.7, 0.7), 10) + rep.call(Vector2.ZERO, 10))
	check("Gestos: diagonal ↗ reconocida", e.size() == 1 and e[0].sector == 1, str(e))
	g = GestureInterpreter.new()
	e = feed.call(g, rep.call(Vector2(0, 1), 40) + rep.call(Vector2.ZERO, 10))
	check("Gestos: dirección mantenida (hold) y liberación (release)", e.size() == 2 and e[0].type == "hold" and e[1].type == "release", str(e))
	g = GestureInterpreter.new()
	var arc := []
	for k in 16: arc.append(Vector2.from_angle(lerpf(0.0, PI, k / 15.0)))
	e = feed.call(g, arc + rep.call(Vector2.ZERO, 10))
	check("Gestos: arco por arriba antihorario", e.size() == 1 and e[0].type == "arc" and e[0].through == "top" and e[0].dir == 1, str(e))
	g = GestureInterpreter.new()
	arc = []
	for k in 16: arc.append(Vector2.from_angle(lerpf(PI, TAU, k / 15.0)))
	e = feed.call(g, arc + rep.call(Vector2.ZERO, 10))
	check("Gestos: arco por abajo", e.size() == 1 and e[0].type == "arc" and e[0].through == "bottom", str(e))
	g = GestureInterpreter.new()
	e = feed.call(g, rep.call(Vector2(-1, 0), 6) + [Vector2.ZERO] + rep.call(Vector2(1, 0), 6) + rep.call(Vector2.ZERO, 10))
	check("Gestos: cambio de dirección ← → (no dos flicks)", e.size() == 1 and e[0].type == "change" and e[0].to == 0, str(e))
	g = GestureInterpreter.new()
	e = feed.call(g, rep.call(Vector2(0, -1), 6) + rep.call(Vector2.ZERO, 8) + rep.call(Vector2(0, -1), 6) + rep.call(Vector2.ZERO, 10))
	check("Gestos: secuencia de dos flicks iguales = doble", e.size() == 2 and e[1].type == "double" and g.sequence().size() == 2, str(e))
	g = GestureInterpreter.new()
	e = []
	for k in 20:
		var ev: Dictionary = g.update(Vector2(0, -1) if k < 10 else Vector2.ZERO, 1.0 / 60.0, false)
		if not ev.is_empty(): e.append(ev)
	check("Gestos: un gesto que empieza en el aire no cuenta al aterrizar", e.is_empty(), str(e))

## Ejecuta una habilidad con su gesto y mide lo que se ve: apoyo real de manos (la mano queda
## clavada en el suelo), nada atraviesa el suelo, fases, desplazamiento y orientación final.
func skill_probe(gesture: Array, pre_run := 0) -> Dictionary:
	var rig: BodyRig = game.rig
	var r := {"ids": [], "phases": {}, "hand_frames": 0, "hand_drift": 0.0, "hand_gap": 0.0, "min_limb": 99.0,
		"start": player.global_position, "facing0": player.facing, "max_com": 0.0, "power": {}, "t0": -1, "dur": 0}
	await run(func(i, f):
		if f < pre_run or (pre_run > 0 and r.t0 < 0 and player.state == PlayerController.State.GROUND):
			i.move = Vector2(0, 1); i.sprint = true      # sigue corriendo mientras hace el gesto
		var k: int = f - pre_run
		match String(gesture[0]):
			"flick": i.rot = gesture[1] if k >= 0 and k < 10 else Vector2.ZERO
			"hold": i.rot = gesture[1] if k >= 0 and k < int(gesture[2]) else Vector2.ZERO
			"arc":
				if k >= 0 and k <= 15: i.rot = Vector2.from_angle(lerpf(gesture[1], gesture[2], k / 15.0))
			"change":
				if k >= 0 and k < 5: i.rot = gesture[1]
				elif k >= 6 and k < 11: i.rot = gesture[2]
			"roll":
				i.rot = gesture[1] if k >= 0 and k < 6 else Vector2.ZERO
				i.action_pressed = k == 2
		if player.state == PlayerController.State.SKILL:
			if r.t0 < 0: r.t0 = f
			r.dur = f - r.t0
			var id: String = player.skill.id
			if not r.ids.has(id): r.ids.append(id)
			r.phases[rig.last_phase] = true
			r.max_com = maxf(r.max_com, rig.pivot.position.y)
			if r.power.is_empty(): r.power = player.skill.power
			for c in ["hl", "hr"]:
				if rig.contact_w[c] >= 0.99 and rig.plants.has(c):
					r.hand_frames += 1
					var end := rig.limb_end(c)
					r.hand_drift = maxf(r.hand_drift, (end - (rig.plants[c] as Vector3)).length())
		for c in ["hl", "hr", "fl", "fr"]:
			var lim := rig.limb_end(c).y - rig.ground_y
			r.min_limb = minf(r.min_limb, lim), 320 + pre_run,
		func(): return r.t0 >= 0 and player.state == PlayerController.State.GROUND and _f > r.t0 + 5)
	r.end = player.global_position
	r.facing1 = player.facing
	return r

func t_ground_skills() -> void:
	# [nombre, gesto, carrera, desplazamiento esperado ("back","fwd","side","any"), mira atrás al final, apoyos de mano]
	var cases := [
		["Round-off", ["flick", Vector2(0.7, -0.7)], 50, "fwd", true, true],
		["Back Handspring", ["flick", Vector2(0, -1)], 0, "back", false, true],
		["Cartwheel", ["flick", Vector2(1, 0)], 0, "side", false, true],
	]
	for c in cases:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var r: Dictionary = await skill_probe(c[1], c[2])
		var name: String = c[0]
		var tag := "Habilidad %s: " % name
		check(tag + "se ejecuta y se reconoce", name in moves, "%s ids %s" % [moves, r.ids])
		var d: Vector3 = r.end - r.start
		var f0: Vector3 = r.facing0
		var ok_dir := true
		match String(c[3]):
			"back": ok_dir = d.dot(f0) < -0.5
			"fwd": ok_dir = d.dot(f0) > 0.5
			"side": ok_dir = absf(d.dot(f0.cross(Vector3.UP))) > 0.5
		check(tag + "desplazamiento coherente (%s)" % c[3], ok_dir, "d %s" % d)
		if c[4]:
			check(tag + "sale mirando atrás (media vuelta)", (r.facing1 as Vector3).dot(f0) < -0.7, "%.2f" % (r.facing1 as Vector3).dot(f0))
		if c[5]:
			check(tag + "apoyo real de manos (mano clavada en el suelo, deriva < 8 cm)", r.hand_frames > 4 and r.hand_drift < 0.08,
				"frames %d deriva %.3f" % [r.hand_frames, r.hand_drift])
		check(tag + "manos y pies nunca atraviesan el suelo", r.min_limb > -0.02, "mín %.3f" % r.min_limb)
		check(tag + "fases visibles (%d)" % r.phases.size(), r.phases.size() >= 4, str(r.phases.keys()))
		check(tag + "termina de pie con control", player.state == PlayerController.State.GROUND, PlayerController.STATE_NAMES[player.state])
	# Flic-flac ≠ backflip: el backflip no apoya las manos
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var bf := {"hands": 0}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f < 12; i.jump_held = f < 12
		if game.rig.contact_w.hl > 0.5 or game.rig.contact_w.hr > 0.5: bf.hands += 1, 120,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Backflip sin apoyo de manos (el flic-flac sí apoya)", "Backflip" in moves and bf.hands == 0, "%s manos %d" % [moves, bf.hands])
	# Potencia: la rondada con carrera transforma la velocidad en recepción y rebote
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var fast: Dictionary = await skill_probe(["flick", Vector2(0.7, -0.7)], 60)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var slow: Dictionary = await skill_probe(["flick", Vector2(0.7, -0.7)], 0)
	check("Potencia: rondada con carrera conserva más velocidad y rebote que parado",
		float(fast.power.exit_speed) > float(slow.power.exit_speed) + 1.0 and float(fast.power.rebound_vy) > float(slow.power.rebound_vy),
		"carrera %.2f m/s %.2f vy · parado %.2f m/s %.2f vy" % [fast.power.exit_speed, fast.power.rebound_vy, slow.power.exit_speed, slow.power.rebound_vy])
	check("Potencia: sin multiplicadores absurdos (rebote ≤ 3,2 m/s, salida ≤ sprint)",
		float(fast.power.rebound_vy) <= 3.2 and float(fast.power.exit_speed) <= player.t.sprint_speed, str(fast.power))
	# Kip-up desde el suelo con el joystick ↑ tras una caída
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD, 0)
	await run(func(i, f):
		i.jump_pressed = f == 0; i.jump_held = true
		i.flick = Vector2(0, 1) if f == 2 else Vector2.ZERO
		i.tuck = false, 200, func(): return player.state == PlayerController.State.CRASH)   # (mortal adelante sin agruparse: cae mal)
	var kh := {"hands": 0}
	await run(func(i, f):
		i.rot = Vector2(0, 1) if f >= 25 and f < 33 else Vector2.ZERO
		if game.rig.contact_w.hl > 0.9: kh.hands += 1, 140, func(): return "Kip-up" in moves and player.state == PlayerController.State.GROUND)
	check("Kip-up: joystick ↑ tumbado, apoyo de manos junto a la cabeza y de pie", "Kip-up" in moves and kh.hands > 4, "%s manos %d" % [moves, kh.hands])

## Enlaces con el joystick derecho y la rueda. Pasos:
##   [disparo, acción...]  disparo: "now" · "mid" (mitad de la habilidad) · "link" (ventana abierta)
##   acciones: ["flick", dir] ["hold", dir, n] ["arc", a0, a1] ["jump", dir, giro, doble]
func chain_run(steps: Array, pre_run := 0) -> Dictionary:
	var st := {"i": 0, "t0": -1, "peaks": [], "peak": -99.0, "air": false, "y0": player.global_position.y, "done_f": -1, "last_serial": -1, "last_chain": -1}
	await run(func(i, f):
		i.stick_twist = true
		if f < pre_run:
			i.move = Vector2(0, 1); i.sprint = true
			return
		if player.state == PlayerController.State.SKILL:
			st.started = true
		if pre_run > 0 and not st.get("started", false) and player.state == PlayerController.State.GROUND:
			i.move = Vector2(0, 1); i.sprint = true      # sigue corriendo hasta que sale la primera habilidad
		if player.state == PlayerController.State.AIR:
			st.air = true
			st.peak = maxf(st.peak, player.global_position.y - st.y0)
		elif st.air:
			st.air = false
			st.peaks.append(st.peak)
			st.peak = -99.0
		if st.i >= steps.size():
			return
		var step: Array = steps[st.i]
		if st.t0 < 0:
			var go := false
			match String(step[0]):
				"now": go = true
				"mid": go = player.state == PlayerController.State.SKILL and float(player.skill.s) > 0.45 and player.skill_serial != st.last_serial
				"link": go = (player.chain.active() and player.chain.serial != st.last_chain and int(player.chain.link.get("skill_serial", -1)) != st.last_serial) or (player.state == PlayerController.State.SKILL and player.skill.get("linked", false) and player.skill_serial != st.last_serial)
			if go:
				st.t0 = f
				st.trig_serial = player.skill_serial
				st.trig_chain = player.chain.serial
		if st.t0 < 0:
			return
		var k: int = f - st.t0
		var a: Array = step[1]
		var finished := false
		match String(a[0]):
			"flick":
				i.rot = a[1] if k < 8 else Vector2.ZERO
				finished = k >= 8
			"hold":
				i.rot = a[1] if k < int(a[2]) else Vector2.ZERO
				finished = k >= int(a[2])
			"arc":
				i.rot = Vector2.from_angle(lerpf(a[1], a[2], minf(k / 15.0, 1.0)))
				finished = k >= 16
			"twist":
				i.twist = float(a[1]) if k >= int(a[3]) and k < int(a[3]) + int(a[2]) else 0.0
				finished = k > 6 and player.state != PlayerController.State.AIR
			"jump":
				if k == 0: st.flew = false
				if player.state == PlayerController.State.AIR: st.flew = true
				i.jump_pressed = k == 0
				i.flick = a[1] if k == 0 else Vector2.ZERO
				var need := TAU * (2.0 if a.size() > 3 and a[3] else 1.0) - deg_to_rad(110)
				var tr := player.tricks
				var rot_now := maxf(absf(tr.total_pitch), maxf(absf(tr.total_roll), absf(tr.total_spin)))
				i.tuck = k < 70 and rot_now < need and (k < 12 or (a.size() > 3 and a[3]))
				i.jump_held = i.tuck
				if a.size() > 3 and a[3] and k == 16:
					i.flick = a[1]              # otra vuelta (zona de la rueda otra vez)
				var tf: int = a[2] if a.size() > 2 else 0
				i.twist = signf(tf) if tf != 0 and k >= 8 and k < 8 + absi(tf) else 0.0
				finished = k > 6 and st.get("flew", false) and player.state != PlayerController.State.AIR
		if finished:
			st.last_serial = st.trig_serial
			st.last_chain = st.trig_chain
			st.i += 1
			st.t0 = -1
			if st.i >= steps.size(): st.done_f = f, 700 + pre_run,
		func(): return st.done_f >= 0 and _f > st.done_f + 12 and player.state in [PlayerController.State.GROUND, PlayerController.State.ROLL, PlayerController.State.CRASH])
	return st

func t_chains() -> void:
	var D := Vector2(0, -1)
	var RO := Vector2(0.7, -0.7)
	var cases := [
		["Rondada → Backflip", [["now", ["flick", RO]], ["link", ["jump", D]]], 55, ["Round-off", "@back"]],
		["Rondada → Flic-flac → Backflip", [["now", ["flick", RO]], ["mid", ["flick", D]], ["link", ["jump", D]]], 55, ["Round-off", "Back Handspring", "@back"]],
		["Rondada → Flic-flac → Double Backflip", [["now", ["flick", RO]], ["mid", ["flick", D]], ["link", ["jump", D, 0, true]]], 55, ["Round-off", "Back Handspring", "@double"]],
		["Rondada → Flic-flac → Flic-flac → Double Backflip", [["now", ["flick", RO]], ["mid", ["flick", D]], ["mid", ["flick", D]], ["link", ["jump", D, 0, true]]], 55, ["Round-off", "Back Handspring", "Back Handspring", "@double"]],
		["Rondada → Flic-flac → Cork", [["now", ["flick", RO]], ["mid", ["flick", D]], ["link", ["jump", D, 26]]], 55, ["Round-off", "Back Handspring", "Cork"]],
		["Rondada → Flic-flac → Double Cork", [["now", ["flick", RO]], ["mid", ["flick", D]], ["link", ["jump", D, 26, true]]], 55, ["Round-off", "Back Handspring", "Double Cork"]],
		["Aerial → Aerial", [["now", ["flick", Vector2(-0.7, 0.7)]], ["link", ["flick", Vector2(-0.7, 0.7)]]], 0, ["Aerial", "Aerial"]],
		["Rueda → Backflip", [["now", ["flick", Vector2(1, 0)]], ["link", ["jump", D]]], 0, ["Cartwheel", "@back"]],
	]
	for c in cases:
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		var st: Dictionary = await chain_run(c[1], c[2])
		_check_chain(c[0], c[3], st)
	# Rebote: la rondada da más altura al backflip que un backflip parado (sin multiplicar a lo loco)
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var plain: Dictionary = await chain_run([["now", ["jump", D]]], 0)
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var comb: Dictionary = await chain_run([["now", ["flick", RO]], ["link", ["jump", D]]], 55)
	var hp: float = plain.peaks[0] if plain.peaks.size() > 0 else 0.0
	var hc: float = comb.peaks[-1] if comb.peaks.size() > 0 else 0.0
	check("Transferencia: rondada → backflip sube más (%.2f m vs %.2f m) y menos de 2,6×" % [hc, hp], hc > hp * 1.15 and hc < hp * 2.6, "")
	# Timing: enlazar tarde rebota menos que en el momento de la recepción
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var tm := {"vy_early": 0.0}
	await run(func(i, f):
		i.rot = RO if f < 8 else Vector2.ZERO, 200, func(): return player.chain.active())
	var early: Dictionary = player.chain.link.duplicate()
	early.time = early.window
	var cs := ChainSystem.new()
	cs.link = early.duplicate()
	var e1 := cs.consume("flip_back")
	cs.link = early.duplicate(); cs.link.time = 0.05
	var e2 := cs.consume("flip_back")
	check("Timing de recepción: enlazar al momento rebota más que tarde", float(e1.get("rebound_vy", 0)) > float(e2.get("rebound_vy", 0)) * 1.3,
		"%.2f vs %.2f" % [e1.get("rebound_vy", 0), e2.get("rebound_vy", 0)])
	check("Transición incoherente no hereda potencia (rondada → paloma)", ChainSystem.new().consume("fhs").is_empty() and not ChainSystem.allowed("roundoff", "fhs"), "")

func _check_chain(name: String, expect: Array, st: Dictionary) -> void:
	var idx := 0
	for m in moves:
		if idx < expect.size():
			var e: String = expect[idx]
			var ok: bool = m == e or (e == "@back" and m in ["Backflip", "Gainer"]) \
				or (e == "@double" and m in ["Double Backflip", "Double Gainer"]) \
				or (e == "@btwist" and m.begins_with("Butterfly Twist"))
			if ok: idx += 1
	var clean := landings.all(func(l): return l.quality in ["perfect", "clean"])
	check("Enlace %s: se ejecuta en orden" % name, idx == expect.size(), str(moves))
	check("Enlace %s: recepciones limpias y termina de pie" % name, clean and player.state in [PlayerController.State.GROUND, PlayerController.State.ROLL],
		"%s %s" % [landings.map(func(l): return l.quality), PlayerController.STATE_NAMES[player.state]])

## Doble joystick: la rueda de SALTO solo hace saltos y mortales; los giros son del joystick GIRO.
func t_wheel_no_twist() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var tw := {"max": 0.0}
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0 or f == 20            # centro de SALTO otra vez en el aire
		i.flick = Vector2(0, -1) if f == 0 else (Vector2(1, 0) if f == 16 else Vector2.ZERO)   # zona LATERAL en el mortal
		i.tuck = f < 24; i.jump_held = i.tuck
		tw.max = maxf(tw.max, absf(player.tricks.total_twist)), 150,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Rueda: en el aire no añade tirabuzón ni giro (solo el joystick GIRO gira)", "Backflip" in moves and tw.max < 0.05, "%s giro %.2f" % [moves, tw.max])
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0 or f == 10
		i.flick = Vector2.ZERO
		i.jump_held = f < 14, 120, func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Rueda: el centro pulsado otra vez en el aire no hace patada giratoria", moves.is_empty(), str(moves))

## Vaults: las manos se apoyan de verdad sobre el obstáculo (se clavan en la superficie).
func t_vault_hands() -> void:
	var rig: BodyRig = game.rig
	for c in [["Kong Vault", Vector3(0, 0.1, -8), -12.9, 1.0, true], ["Speed Vault", Vector3(0, 0.1, 2), -4.85, 0.8, false]]:
		await place(c[1], Vector3.FORWARD)
		var r := {"p": false, "frames": 0, "drift": 0.0, "below": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, c[3]); i.sprint = c[4]
			if c[0] == "Kong Vault":                      # el kong, manteniendo SALTO
				r.p = r.p or player.state == PlayerController.State.VAULT
				i.kong_hold = f > 8 and not r.p
			else:
				i.vault_pressed = not r.p and player.global_position.z <= c[2]
				r.p = r.p or i.vault_pressed
			if player.state == PlayerController.State.VAULT:
				var top: float = player.vault.top_y
				for h in ["hl", "hr"]:
					if rig.contact_w[h] >= 0.99 and rig.plants.has(h):
						r.frames += 1
						var e := rig.limb_end(h)
						r.drift = maxf(r.drift, (e - (rig.plants[h] as Vector3)).length())
						r.below = minf(r.below, e.y - (top + BodyRig.HAND_R)), 220,
			func(): return r.p and _f > 16 and player.state == PlayerController.State.GROUND)
		check("%s: manos apoyadas sobre el obstáculo (deriva < 8 cm, %d fotogramas)" % [c[0], r.frames],
			c[0] in moves and r.frames >= 3 and r.drift < 0.08 and r.below > -0.03, "%s deriva %.3f bajo %.3f" % [moves, r.drift, r.below])

## Botonera (esquema por defecto): SALTO grande y arco de 3/4 de círculo con un botón por
## movimiento, abajo a la derecha; joystick de movimiento y joystick GIRO. Toques reales.
func t_ring_buttons() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 4
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	touch.ring_page = 0
	var n := touch.ring_buttons().size()
	# Geometría: arco de 270° alrededor del SALTO, abajo a la derecha
	var jc := touch._jump_center()
	var first := touch.ring_button_center(0)
	var last := touch.ring_button_center(n - 1)
	var top := touch.ring_button_center(n / 2)
	check("Botonera: SALTO abajo a la derecha y %d botones en 3/4 de círculo (con CAMBIAR)" % n,
		jc.x > touch.size.x * 0.7 and jc.y > touch.size.y * 0.55 and first.x < jc.x and first.y > jc.y and last.x > jc.x and last.y > jc.y and top.y < jc.y - 100,
		"salto %s primero %s último %s" % [jc, first, last])
	# Accesos rápidos neón: a la izquierda, sin pisar joystick, rueda ni fila de parkour
	var s := touch._s()
	var qok := true
	var qinfo := ""
	var others: Array = [[touch._joy_idle(), TouchControls.JOY_R * s], [jc, touch._jump_radius()],
		[touch._park_center(0), TouchControls.PARK_R * s], [touch._rot_center(), 60.0 * s]]
	for i in n:
		others.append([touch.ring_button_center(i), touch.ring_button_radius()])
	for qi in TouchControls.QUICK.size():
		var qc := touch.quick_center(qi)
		if qc.x > touch.size.x * 0.35 or qc.y < 0 or qc.y > touch.size.y:
			qok = false; qinfo += "fuera %d %s; " % [qi, qc]
		for o in others:
			if qc.distance_to(o[0]) < 32.0 * s + float(o[1]):
				qok = false; qinfo += "solapa %d con %s; " % [qi, o[0]]
		if touch.quick_at(qc) != qi:
			qok = false; qinfo += "no detecta %d; " % qi
	check("Botonera neón: %d accesos rápidos a la izquierda sin solapar controles" % TouchControls.QUICK.size(), qok, qinfo)
	var got: Array[String] = []
	var cb := func(id: String) -> void: got.append(id)
	touch.quick_action.connect(cb)
	var qe := InputEventScreenTouch.new()
	qe.index = 6
	var ri := TouchControls.QUICK.map(func(q): return q[2]).find("respawn")
	qe.position = touch.quick_center(ri)
	qe.pressed = true
	touch._on_touch(qe)
	qe.pressed = false
	touch._on_touch(qe)
	touch.quick_action.disconnect(cb)
	check("Botonera neón: tocar REAPARECER emite su acción", got == ["respawn"], str(got))
	var press := func(idx: int, on: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = 5
		e.position = touch.ring_button_center(idx)
		e.pressed = on
		touch._on_touch(e)
	var find := func(label: String) -> int:
		# Busca el botón en la página actual; si no está, gira la rueda a su página
		for k in 2:
			var btns: Array = touch.ring_buttons()
			for i in btns.size():
				if String(btns[i][0]).replace("\n", " ") == label:
					return i
			touch.ring_page = maxi(TouchControls.page_of(label), 0)
		return -1
	game.router.scripted = Callable()            # entrada real: el táctil
	for c in [["ATRÁS", "Backflip"], ["ADELANTE", "Frontflip"], ["LATERAL DER.", "Sideflip"],
			["RONDADA", "Round-off"], ["FLIC-FLAC", "Back Handspring"], ["RUEDA", "Cartwheel"]]:
		var bi: int = find.call(c[0])
		player.set_spawn(Transform3D(Basis(), Vector3(-35, 0.1, 35)), Vector3.FORWARD)
		player.respawn()
		player.camera_yaw = 0.0
		await frames(20)
		moves.clear(); landings.clear()
		press.call(bi, true)
		var held := 0
		for k in 220:
			await get_tree().physics_frame
			var tr := player.tricks
			var need := TAU * (2.0 if c[1].begins_with("Double") else 1.0) - deg_to_rad(100)
			if held == 0 and (k > 40 or maxf(absf(tr.total_pitch), absf(tr.total_roll)) > need):
				press.call(bi, false)                  # suelta el botón: se abre y aterriza
				held = 1
			if k > 30 and player.state == PlayerController.State.GROUND:
				break
		if held == 0:
			press.call(bi, false)
		await frames(10)
		check("Botonera: botón %s = %s" % [c[0].replace("\n", " "), c[1]], c[1] in moves and landings.all(func(l): return l.quality in ["perfect", "clean"]),
			"%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Mantener el botón del mortal = sigue agrupado y girando (doble o lo que permita la altura)
	for c in [["ATRÁS", "Double Backflip", 0], ["ATRÁS", "Double Backflip", 1]]:
		player.set_spawn(Transform3D(Basis(), Vector3(-35, 0.1, 35)), Vector3.FORWARD)
		player.respawn()
		await frames(20)
		moves.clear(); landings.clear()
		var bi2: int = find.call(c[0])
		press.call(bi2, true)
		var rel := false
		for k in 240:
			await get_tree().physics_frame
			# caso 0: suelta tras la segunda vuelta · caso 1: no suelta nunca (se abre solo si no hay altura)
			if c[2] == 0 and not rel and absf(player.tricks.total_pitch) > TAU * 2.0 - deg_to_rad(100):
				press.call(bi2, false); rel = true
			if k > 30 and player.state == PlayerController.State.GROUND:
				break
		if not rel:
			press.call(bi2, false)
		await frames(10)
		var ok_land: bool = landings.size() > 0 and landings.all(func(l): return l.quality in ["perfect", "clean"])
		# En suelo plano la altura de un mortal real no da para dos vueltas: sale un mortal limpio
		# (los dobles salen con rebote de rondada/flic-flac o desde alturas)
		check("Botonera: mantener ATRÁS %s = gira lo que permite la altura y aterriza limpio" % ["y soltar" if c[2] == 0 else "sin soltar nunca"],
			moves.any(func(m): return m.contains("Backflip")) and ok_land, "%s %s" % [moves, landings.map(func(l): return [l.quality, int(l.error)])])
	# Enlace con botones: RONDADA → FLIC-FLAC (pulsado durante la rondada) → ATRÁS (en la recepción)
	player.set_spawn(Transform3D(Basis(), Vector3(-35, 0.1, 40)), Vector3.FORWARD)
	player.respawn()
	await frames(20)
	moves.clear(); landings.clear()
	var st := {"step": 0}
	for k in 400:
		if st.step == 0:
			press.call(find.call("RONDADA"), true); press.call(find.call("RONDADA"), false); st.step = 1
		elif st.step == 1 and player.state == PlayerController.State.SKILL and player.skill.id == "roundoff" and player.skill.s > 0.5:
			press.call(find.call("FLIC-FLAC"), true); press.call(find.call("FLIC-FLAC"), false); st.step = 2
		elif st.step == 2 and player.state == PlayerController.State.SKILL and player.skill.id == "bhs" and player.skill.get("linked", false):
			press.call(find.call("ATRÁS"), true); st.step = 3; st.t = k
		elif st.step == 3 and k - int(st.t) > 14:
			press.call(find.call("ATRÁS"), false); st.step = 4
		await get_tree().physics_frame
		if st.step == 4 and player.state == PlayerController.State.GROUND and k > 60:
			break
	check("Botonera: enlace RONDADA → FLIC-FLAC → ATRÁS con botones", moves.size() >= 3 and moves[0] == "Round-off" and moves[1] == "Back Handspring" and moves[2] in ["Backflip", "Gainer"], str(moves))
	# Páginas de la rueda: CAMBIAR (tocar = siguiente; deslizar arriba/abajo) y botones nuevos
	touch.ring_page = 0
	var cam: int = find.call("CAMBIAR")
	var cam_pos0 := touch.ring_button_center(cam)
	press.call(cam, true); press.call(cam, false)
	var p1 := touch.ring_page
	var cam2 := touch.ring_buttons().size() - 1
	check("Botonera: CAMBIAR queda en el mismo sitio en todas las páginas", touch.ring_button_center(cam2).distance_to(cam_pos0) < 1.0 and touch.ring_page == 1,
		"%s %s" % [touch.ring_button_center(cam2), cam_pos0])
	var e2 := InputEventScreenTouch.new(); e2.index = 6; e2.position = touch.ring_button_center(cam2); e2.pressed = true
	touch._on_touch(e2)
	var dr := InputEventScreenDrag.new(); dr.index = 6; dr.position = e2.position + Vector2(0, 80); dr.relative = Vector2(0, 80)
	touch._on_drag(dr)
	e2.pressed = false; e2.position = dr.position
	touch._on_touch(e2)
	check("Botonera: CAMBIAR gira la rueda (tocar = siguiente, deslizar abajo = anterior)", p1 == 1 and touch.ring_page == 0, "tras tocar %d, tras deslizar %d" % [p1, touch.ring_page])
	for c in [[0, "PATADA 360", "360 Kick"]]:
		touch.ring_page = c[0]
		player.set_spawn(Transform3D(Basis(), Vector3(-35, 0.1, 35)), Vector3.FORWARD)
		player.respawn()
		await frames(20)
		moves.clear(); landings.clear()
		var bi3: int = find.call(c[1])
		press.call(bi3, true)
		var rel3 := false
		for k in 260:
			await get_tree().physics_frame
			if not rel3 and (k > 30 or maxf(absf(player.tricks.total_pitch), absf(player.tricks.total_spin)) > TAU - deg_to_rad(100)):
				press.call(bi3, false); rel3 = true
			if k > 40 and player.state == PlayerController.State.GROUND and not moves.is_empty():
				break
		if not rel3:
			press.call(bi3, false)
		await frames(10)
		check("Botonera página %s: botón %s = %s" % [TouchControls.RING_PAGES[c[0]].name, c[1], c[2]], c[2] in moves, str(moves))
	touch.ring_page = 0
	touch.size = touch.get_viewport_rect().size
	game.router.scripted = _drive
	Settings.trick_controls = old_mode
	Settings.force_touch_ui = false

## La fuente del juego (la misma en el navegador del iPhone) debe tener todos los caracteres
## que se dibujan: botones, tutorial y biblioteca (sin cuadrados en lugar de flechas).
func t_glyphs() -> void:
	var font := ThemeDB.fallback_font
	var texts: Array[String] = []
	for lbl in TouchControls.all_ring_labels():
		texts.append(String(lbl))
	for st in GameUI.TUTORIAL:
		texts.append(MoveNames.safe(String(st[0])))
	var lib := MoveNames.safe(MoveLibrary.bbcode())
	var rx := RegEx.new()
	rx.compile("\\\\[[^\\\\]]*\\\\]")
	texts.append(rx.sub(lib, "", true))
	var missing := {}
	for t in texts:
		for i in t.length():
			var c := t.unicode_at(i)
			if c > 32 and c != 10 and not font.has_char(c):
				missing[String.chr(c)] = true
	check("Textos: la fuente tiene todos los caracteres (sin cuadrados en el móvil)", missing.is_empty(), str(missing.keys()))

## PIRU (mortal atrás + tirabuzón suelto) · CORK (botón CORK: salta en cork al momento o lo empieza en el aire,
## o el mismo giro dentro de un combo) · ST (caer a un pie y enlazar otro cork).
func t_cork_piru() -> void:
	# Piru: ATRÁS + una vuelta de GIRO, suelto
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f < 14; i.jump_held = i.tuck
		i.twist = 1.0 if f >= 10 and f < 36 else 0.0, 160,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Piru: mortal atrás con tirabuzón de 360 suelto = PIRU", "Piru" in moves, str(moves))
	# Cork con el botón CORK: salta en cork al momento
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.cork_request = f == 0
		i.tuck = f < 10; i.jump_held = i.tuck, 160,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Cork: el botón CORK salta en cork al momento (sin pasos previos)", "Cork" in moves and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"],
		"%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Cork quieto por fases: carga + patada (un apoyo) → despegue vertical → inversión →
	# tirabuzón con piernas juntas y brazos cerrados → apertura bajando la pierna de patada
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var y0 := player.global_position.y
	var ck := {"swing": false, "kick": 0.0, "early_twist": 0.0, "wrap": 0.0, "legs_gap": 9.0, "peak": 0.0, "pitch_at_twist": -1.0, "abre": false}
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.cork_request = f == 0
		if player.state == PlayerController.State.SKILL and player.skill.id == "cork_swing":
			ck.swing = true
		if player.state == PlayerController.State.AIR and player.tricks.style == "cork":
			var tr := player.tricks
			ck.peak = maxf(ck.peak, player.global_position.y - y0)
			var tw := absf(float(tr.total.twist))
			var pg := absf(float(tr.total.pitch))
			if pg < deg_to_rad(45.0):
				ck.early_twist = maxf(ck.early_twist, tw)
				ck.kick = maxf(ck.kick, (rig.pose.hip_r as Vector3).x)
			if ck.pitch_at_twist < 0.0 and tw > 0.05:
				ck.pitch_at_twist = rad_to_deg(pg)
			if tw > deg_to_rad(90.0) and tw < deg_to_rad(270.0):
				ck.wrap = maxf(ck.wrap, rig._wrap_s)
				ck.legs_gap = minf(ck.legs_gap, absf((rig.pose.hip_l as Vector3).x - (rig.pose.hip_r as Vector3).x))
				ck["knee"] = absf((rig.pose.knee_l as Vector3).x)
			if tr.all_settled() and absf((rig.pose.hip_l as Vector3).x - (rig.pose.hip_r as Vector3).x) < 0.2 and (rig.pose.hip_l as Vector3).x > 0.2 and (rig.pose.knee_l as Vector3).x > -0.5:
				ck.abre = true, 200,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	check("Cork quieto: carga y patada de la pierna de atrás antes de despegar (un solo apoyo)", ck.swing and ck.kick > 1.0, str(ck))
	check("Cork quieto: primero se invierte y luego gira (tirabuzón a partir de ~30°, sin perder medio mortal en la patada)", ck.early_twist < 0.15 and ck.pitch_at_twist > 25.0, str(ck))
	check("Cork quieto: gira encogido con las piernas juntas y brazos cerrados al pecho",
		ck.wrap > 0.6 and ck.legs_gap < 0.2 and float(ck.get("knee", 0.0)) > 1.4, str(ck))
	check("Cork quieto: abre estirando las dos piernas algo por delante y recibe limpio", ck.abre and "Cork" in moves and landings[-1].quality in ["perfect", "clean"],
		"%s %s %s" % [ck, moves, landings.map(func(l): return l.quality)])
	# Cork desde una altura: cayendo del borde, CORK empieza el cork en ese punto
	await place(Vector3(-24.25, 5.75, -10.5), Vector3.FORWARD)
	var hc := {"pressed": false, "y": 0.0}
	await run(func(i, f):
		i.stick_twist = true
		i.move = Vector2(0, 0.5) if not hc.pressed else Vector2.ZERO
		if not hc.pressed and player.state == PlayerController.State.AIR and player.global_position.y < 5.3:
			i.cork_request = true
			hc.pressed = true
			hc.y = player.global_position.y, 240,
		func(): return hc.pressed and player.state != PlayerController.State.AIR)
	check("Cork desde una altura: se decide en el aire, en el punto que quieras (%.1f m)" % hc.y,
		"Cork" in moves, "%s %s" % [moves, landings.map(func(l): return [l.quality, int(l.error)])])
	# ST: CORK pulsado durante el cork = cae a un pie; el siguiente cork lo enlaza el jugador
	# (CORK + SALTO en la recepción). Nada se encadena solo.
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var st := {"pressed": false}
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.cork_request = f == 0
		if not st.pressed and player.state == PlayerController.State.AIR and player.tricks.air_time > 0.3:
			i.cork_request = true
			st.pressed = true
		if "ST" in moves and not st.get("solo", false):
			st.solo = true
			st.skill = player.skill.get("id", "") if player.state == PlayerController.State.SKILL else ""
			st.moves_at_st = moves.size()
		# Sin tocar nada tras el ST: no debe salir otro cork solo
		if st.get("solo", false) and not st.get("waited", false):
			st.wait = int(st.get("wait", 0)) + 1
			if st.wait > 20:
				st.waited = true
				st.alone = moves.count("Cork") == 1
		# Ahora el jugador enlaza otro cork a mano: CORK + SALTO en la ventana de la recepción
		if st.get("waited", false) and not st.get("linked", false):
			st.linked = true
			i.cork_request = true; i.jump_pressed = true; i.flick = Vector2(0, -1)
		, 520,
		func(): return st.get("linked", false) and moves.count("Cork") >= 2 and player.state == PlayerController.State.GROUND)
	check("ST: cae a un pie (One-Foot) y no lanza otro cork solo", st.get("alone", false) and st.get("skill", "") == "one_foot_cork",
		"%s %s" % [moves, st])
	var order_ok := moves.size() >= 3 and moves[0] == "Cork" and moves[1] == "ST" and moves.count("Cork") >= 2
	check("ST: el siguiente cork se enlaza a mano (Cork › ST › Cork)", order_ok and landings.all(func(l): return l.quality in ["perfect", "clean"]),
		"%s %s" % [moves, landings.map(func(l): return l.quality)])

## Botonera: SALTO es un joystick de mortales básicos (deslizar ↑ adelante · ← → lateral ·
## ↓ atrás) y el joystick GIRO en el suelo hace ↑ rondada · ↓ flic-flac · ← → rueda ·
## semicírculo desde abajo = scoot · desde arriba = macaco.
func t_salto_giro_sticks() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	check("Modo gestos: sin rueda de botones de movimientos (todo con SALTO y GIRO)", touch.ring_buttons().is_empty(), str(touch.ring_buttons().size()))
	game.router.scripted = Callable()            # entrada real: el táctil
	# Botones de mortal: 1.ª pulsación = mortal directo (agrupado) y se abre solo al completarlo
	var tapb := func(i: int, idx := 11) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = touch.flip_button_center(i); e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	var tapj := func() -> void:
		var e := InputEventScreenTouch.new(); e.index = 14; e.position = touch._jump_center(); e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	for bc in [[0, "Backflip"], [1, "Frontflip"], [2, "Sideflip"]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		var st := {"stage": 0, "tucked": false}
		tapj.call()                                              # SALTO
		for k in 240:
			await get_tree().physics_frame
			var tp: float = maxf(absf(player.tricks.total_pitch), absf(player.tricks.total_roll))
			if st.stage == 0 and player.state == PlayerController.State.AIR:
				tapb.call(int(bc[0])); st.stage = 1                       # en el aire: mortal directo
			elif st.stage == 1 and tp > 0.3:
				st.tucked = player.mad_stage == 2
				st.stage = 3
			if k > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty():
				break
		check("SALTO + botón %s: mortal directo agrupado que se abre solo = %s limpio" % [TouchControls.FLIP_BTNS[bc[0]][0], bc[1]], bc[1] in moves and st.tucked
			and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"] and st.stage == 3,
			"%s %s etapa %d agrupado %s" % [moves, landings.map(func(l): return l.quality), st.stage, st.tucked])
	# Sin SALTO: el botón de mortal basta para despegar, girar entero y caer de pie
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	tapb.call(0)
	var peak := {"y": 0.0}
	for k in 120:
		await get_tree().physics_frame
		peak.y = maxf(peak.y, player.global_position.y)
		if k > 10 and landings.size() > 0:
			break
	check("Botón de mortal solo: despega (%.2f m), completa la vuelta y cae limpio" % peak.y, peak.y > 0.42 and landings.size() > 0
		and landings[-1].quality in ["perfect", "clean"], "%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Impulso en SALTO: mantenerlo antes de soltar = salto más alto
	var hgt := []
	for hold in [0.0, 0.3]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var jc0 := touch._jump_center()
		var je := InputEventScreenTouch.new(); je.index = 13; je.position = jc0; je.pressed = true
		touch._on_touch(je)
		touch._time += hold
		je.pressed = false; touch._on_touch(je)
		var top := {"y": 0.0}
		for k in 90:
			await get_tree().physics_frame
			top.y = maxf(top.y, player.global_position.y)
		hgt.append(top.y)
	check("SALTO: mantenerlo antes de soltar da impulso (%.2f m frente a %.2f m)" % [hgt[1], hgt[0]], hgt[1] > hgt[0] + 0.1, str(hgt))
	# Botón ATRÁS + morado inclinado a la derecha en el aire = Piru (tirabuzón)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	tapj.call()
	var pst := {"stage": 0}
	await frames(1)
	var te := InputEventScreenTouch.new(); te.index = 12
	for k in 240:
		await get_tree().physics_frame
		if pst.stage == 0 and player.state == PlayerController.State.AIR and player.tricks.air_time > 0.06:
			pst.stage = 1
			tapb.call(0)
			touch.air_mode = true
			var rcc := touch._rot_center()
			te.position = rcc; te.pressed = true; touch._on_touch(te)
			# (inclinación suave = zona GIRO: un tirabuzón dentro del mortal)
			var td := InputEventScreenDrag.new(); td.index = 12; td.position = rcc + Vector2(45, 0); touch._on_drag(td)
		elif pst.stage == 1 and absf(float(player.tricks.total.twist)) > TAU - 0.4:
			te.pressed = false; touch._on_touch(te); pst.stage = 2
		if k > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty():
			break
	if pst.stage == 1:
		te.pressed = false; touch._on_touch(te)
	touch.air_mode = false
	check("Botón ATRÁS + morado inclinado en el aire = Piru", "Piru" in moves, "%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Tricking de suelo desactivado por ahora: el morado no lo ejecuta
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	touch.air_mode = false
	moves.clear()
	var rcd := touch._rot_center()
	var gpd := []
	for q in GestureRecognizer.resample(GestureRecognizer.giro_preview("g_macaco"), 40):
		gpd.append(rcd + Vector2(q.x, -q.y) * touch._rot_radius() * 0.8)
	var gde := InputEventScreenTouch.new(); gde.index = 9; gde.position = gpd[0]; gde.pressed = true
	touch._on_touch(gde)
	for k in range(1, gpd.size()):
		var gdd := InputEventScreenDrag.new(); gdd.index = 9; gdd.position = gpd[k]; touch._on_drag(gdd)
	gde.pressed = false; gde.position = gpd[gpd.size() - 1]; touch._on_touch(gde)
	for k in 90:
		await get_tree().physics_frame
	check("Tricking de suelo desactivado: el macaco dibujado no se ejecuta", not ("Macaco" in moves) and player.state != PlayerController.State.SKILL, str(moves))
	touch.salto_page = 0
	touch.salto_page = 0
	game.router.scripted = _drive
	# Joystick GIRO en el suelo
	for g in [["arriba", [Vector2(0, 1)], "Round-off"], ["abajo", [Vector2(0, -1)], "Back Handspring"], ["lado", [Vector2(1, 0)], "Cartwheel"],
			]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear()
		var path: Array = g[1]
		await run(func(i, f):
			i.stick_twist = true
			var idx: int = int(f) / 3
			i.rot = path[idx] if idx < path.size() else Vector2.ZERO, 160,
			func(): return _f > 20 and g[2] in moves)
		check("GIRO %s = %s" % [g[0], g[2]], g[2] in moves, str(moves))
	Settings.trick_controls = old_mode

## Backflip de captura real (CMU): versión desbloqueable; por defecto se usa el clásico.
func t_mocap_backflip() -> void:
	var rig: BodyRig = game.rig
	check("Captura real del backflip cargada (%d fotogramas)" % (rig.mocap["back"].frame_count() if rig.mocap.has("back") else 0), rig.mocap.has("back"), "")
	var old_stats: int = int(SaveData.stats.get("move_Backflip", 0))
	var old_gainer: int = int(SaveData.stats.get("move_Gainer", 0))
	SaveData.stats["move_Gainer"] = 0          # los gainers también cuentan para desbloquear
	var old_style := Settings.backflip_style
	for case in [["bloqueado: sale el clásico", 0, 1], ["desbloqueado y elegido: sale la captura real", 999, 1], ["desbloqueado pero clásico elegido", 999, 0]]:
		SaveData.stats["move_Backflip"] = int(case[1])
		Settings.backflip_style = int(case[2])
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var used := {"v": false}
		await run(func(i, f):
			i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f > 3 and f < 26; i.jump_held = i.tuck
			used.v = used.v or rig.mocap_active == "back", 140,
			func(): return _f > 20 and player.state == PlayerController.State.GROUND and landings.size() > 0)
		var want: bool = int(case[1]) >= Settings.BACKFLIP_REAL_UNLOCK and int(case[2]) == 1
		check("Backflip %s" % case[0], used.v == want and "Backflip" in moves and landings[-1].quality in ["perfect", "clean"],
			"captura %s %s %s" % [used.v, moves, landings.map(func(l): return l.quality)])
	SaveData.stats["move_Backflip"] = old_stats
	SaveData.stats["move_Gainer"] = old_gainer
	Settings.backflip_style = old_style

## Capturas nuevas del CMU: webster (85_06) con el estilo «capturado» y backflip agrupado (88_05)
## como variación del backflip real; los dos acaban en recepción limpia.
func t_mocap_cmu_flips() -> void:
	var rig: BodyRig = game.rig
	check("Capturas CMU del webster y del backflip agrupado cargadas", rig.mocap.has("webster") and rig.mocap.has("back_tuck"), str(rig.mocap.keys()))
	var old_style := Settings.flip_anim_style
	var old_bstyle := Settings.backflip_style
	var old_stats: int = int(SaveData.stats.get("move_Backflip", 0))
	SaveData.stats["move_Backflip"] = 999
	Settings.backflip_style = 1
	# [nombre, gesto, fotogramas de carrera, estilo de animación, backflip agrupado, captura esperada, movimiento]
	for case in [["webster", Vector2(0, 1), 90, 1, false, "webster", "Webster"], ["webster clásico", Vector2(0, 1), 90, 0, false, "", "Webster"],
			["backflip agrupado", Vector2(0, -1), 0, 1, true, "back_tuck", "Backflip"]]:
		Settings.flip_anim_style = int(case[3])
		await place(Vector3(-35, 0.1, 45), Vector3.FORWARD)
		player.camera_yaw = 0.0
		var used := {"clip": false, "web": false}
		var mk: String = case[5]
		var rf: int = case[2]
		await run(func(i, f):
			i.move = Vector2(0, 1) if f < rf else Vector2.ZERO
			i.sprint = f < rf
			i.jump_pressed = f == rf
			i.flick = case[1] if f == rf else Vector2.ZERO
			i.tuck = f > rf + 3 and f < rf + 26
			i.jump_held = i.tuck
			if player.state == PlayerController.State.AIR and player.tricks.air_time > 0.02:
				rig._back_alt = bool(case[4])
				used.web = used.web or rig.mocap_active == "webster"
				var c: MocapClip = rig._mocap_for_kind(rig.mocap_active) if rig.mocap_active in ["back", "webster"] else null
				if mk != "" and c != null and c == rig.mocap[mk]:
					used.clip = true, rf + 200,
			func(): return _f > rf + 20 and player.state == PlayerController.State.GROUND and landings.size() > 0)
		var want := mk != ""
		var got: bool = used.clip if want else used.web
		check("Mortal %s: %s la captura y recepción limpia" % [case[0], "usa" if want else "no usa"],
			got == want and case[6] in moves and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"],
			"captura %s %s %s" % [got, moves, landings.map(func(l): return l.quality)])
	Settings.flip_anim_style = old_style
	Settings.backflip_style = old_bstyle
	SaveData.stats["move_Backflip"] = old_stats

## Botón 1 PIE (recepción a un pie y combos a un pie), repetición con cámara libre y cámaras.
func t_one_foot_replay_cameras() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	# Mortal atrás + 1 PIE en el aire: cae a un pie; en la ventana, otro mortal atrás enlazado
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"stage": 0, "one": false, "linked": false}
	await run(func(i, f):
		i.stick_twist = true
		if st.stage == 0:
			i.jump_pressed = true; i.flick = Vector2(0, -1); i.tuck = true; i.jump_held = true
			st.stage = 1
		elif st.stage == 1:
			i.tuck = player.tricks.air_time < 0.35; i.jump_held = i.tuck
			if player.state == PlayerController.State.AIR and player.tricks.air_time > 0.2:
				i.one_foot = true
				st.stage = 2
		elif st.stage == 2:
			if player.state == PlayerController.State.SKILL and player.skill.get("id", "") == "one_foot":
				st.one = true
				if player.skill.get("linked", false):
					i.jump_pressed = true; i.flick = Vector2(0, -1); i.tuck = true; i.jump_held = true
					st.stage = 3
		else:
			i.tuck = player.tricks.air_time < 0.35; i.jump_held = i.tuck
		st.linked = st.linked or (st.stage == 3 and player.state == PlayerController.State.AIR and player.tricks.linked), 300,
		func(): return st.stage == 3 and _f > 60 and player.state == PlayerController.State.GROUND and moves.count("Backflip") + moves.count("Gainer") >= 2)
	check("Botón 1 PIE: cae a un pie y enlaza otro mortal sin apoyar el otro pie", st.one and "One-Foot Landing" in moves and st.linked
		and moves.count("Backflip") + moves.count("Gainer") >= 2, "%s %s" % [moves, landings.map(func(l): return l.quality)])
	player.one_foot_q = false                     # 1 PIE es un interruptor: se apaga para las demás pruebas
	# Repetición: reproduce lo grabado y al salir el atleta vuelve a su sitio
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck, 120,
		func(): return _f > 30 and player.state == PlayerController.State.GROUND)
	var live := player.global_position
	var rp: Replay = game.replay
	var started := rp.start()
	# (salta al último 1,2 s grabado, donde está el mortal: no depende de las pruebas anteriores)
	rp.seek(maxf(0.0, (rp.duration() - 1.2) / maxf(rp.duration(), 0.01)))
	var ys := []
	for k in 50:
		await get_tree().process_frame
		ys.append(player.global_position.y)
	var moved: bool = ys.max() - ys.min() > 0.3
	var views_ok := true
	for v in 4:
		rp.view = v
		await get_tree().process_frame
		views_ok = views_ok and get_viewport().get_camera_3d() == rp.cam
	rp.view = 0
	rp.orbit(Vector2(60, 20))
	game.stop_replay()
	await frames(3)
	check("Repetición: reproduce el mortal grabado con cámara libre, POV, dron y seguir, y al salir todo vuelve", started and moved and views_ok
		and player.global_position.distance_to(live) < 0.05 and not rp.playing and player.is_physics_processing(), "start %s mov %s vistas %s" % [started, moved, views_ok])
	# Cámaras de juego: normal, POV (en la cabeza, delante de la cara) y dron (alto)
	var cr: CameraRig = game.camera
	var cam_proc := cr.is_processing()
	cr.set_process(true)                         # (las pruebas la tienen parada; en el juego siempre corre)
	cr.set_view(1)
	await frames(3)
	await get_tree().process_frame
	var head := (game.rig.joints["neck"] as Node3D).global_position
	var pov_ok: bool = get_viewport().get_camera_3d() == cr.alt_cam and cr.alt_cam.global_position.distance_to(head) < 0.45
	cr.set_view(2)
	for k in 90:
		await get_tree().process_frame
	var dron_ok: bool = cr.alt_cam.global_position.y > player.global_position.y + 4.0
	cr.set_view(0)
	await get_tree().process_frame
	cr.set_process(cam_proc)
	check("Cámaras de juego: POV en la cabeza y dron por encima (%.1f m)" % (cr.alt_cam.global_position.y - player.global_position.y), pov_ok and dron_ok and get_viewport().get_camera_3d() == cr.cam, "pov %s dron %s" % [pov_ok, dron_ok])
	check("Eliminados hook y raiz (no hay habilidad ni gesto)", not SkillLibrary.SKILLS.has("hook") and not SkillLibrary.SKILLS.has("raiz")
		and not GestureRecognizer.GIRO_TEMPLATES.has("hook"), "")
	Settings.trick_controls = old_mode

## Ritmo entre mortales: a tiempo encadena; pronto, altura sin giro; tarde, giro sin altura; ninguno de los dos cae de pie. Con
## inercia el movimiento sale entero igualmente. Ya recuperado, mortal normal.
func t_ritmo_mortales() -> void:
	for c in [["un instante antes de tocar", -0.06, 0.0, true], ["durante la amortiguación", 0.1, 0.0, true], ["pronto", -0.22, 0.0, false],
			["tarde", 0.32, 0.0, false], ["pronto con inercia", -0.22, 1.0, false], ["ya recuperado", 0.6, 0.0, true]]:
		await place(Vector3(-35, 0.1, 44), Vector3.FORWARD)
		var st := {"pide": 0, "t": 0.0, "n": 0, "giro": 0.0, "alto": 0.0, "primero": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, float(c[2]))
			var en := player.state == PlayerController.State.AIR
			if st.pide == 0 and f == (40 if float(c[2]) > 0.0 else 3):
				i.flip_press = 2; st.pide = 1
			elif st.pide == 1 and landings.size() == 0 and float(c[1]) < 0.0 and en and player.velocity.y < 0.0 and player.time_to_ground() <= -float(c[1]):
				i.flip_press = 2; st.pide = 2
			elif st.pide == 1 and landings.size() == 1 and not en and float(c[1]) > 0.0 and player.land_timer >= float(c[1]):
				i.flip_press = 2; st.pide = 2
			if en and landings.size() == 0: st.primero = maxf(st.primero, player.global_position.y)
			if en and landings.size() == 1:
				st.giro = maxf(st.giro, absf(player.tricks.total_pitch)); st.alto = maxf(st.alto, player.global_position.y),
			260, func(): return landings.size() >= 2)
		var bien: bool = landings.size() >= 2 and landings[1].quality in ["perfect", "clean"]
		var ok: bool = landings.size() >= 2 and bien == bool(c[3])
		if c[0] == "pronto": ok = ok and st.giro < 1.6 and st.alto > st.primero - 0.02
		if c[0] == "tarde": ok = ok and st.giro > 4.0 and st.alto < st.primero - 0.1
		if c[0] == "pronto con inercia": ok = ok and st.giro > 4.0
		check("Ritmo de mortales, %s: %s (giro %d°, altura %.2f frente a %.2f m)" % [c[0], "cae de pie" if bien else "no cae de pie", rad_to_deg(st.giro), st.alto, st.primero], ok,
			"%s" % [landings.map(func(l): return l.quality)])
		await run(func(_i, _f): pass, 10)

func _bloque(c: Vector3, forma: Shape3D, b := Basis()) -> StaticBody3D:
	var s := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = forma
	s.add_child(cs)
	add_child(s)
	s.global_transform = Transform3D(b, c)
	return s

## SIDE FLIP con un escalón o un muro bajo delante: planta el pie encima y despega de ahí.
func t_lateral_apoyo() -> void:
	# A media carrera, de lado; a tope el mismo gesto sale hacia delante (Webster), que no pierde la carrera
	for c in [[0.2, 0.8], [0.4, 0.8], [0.65, 0.8], [0.4, 1.0], [0.65, 1.0]]:
		var h: float = c[0]
		var tope: bool = c[1] > 0.9
		var forma := BoxShape3D.new()
		forma.size = Vector3(2.0, h, 0.5)
		var b := _bloque(Vector3(-35, h * 0.5, 38), forma)
		await place(Vector3(-35, 0.1, 43.2), Vector3.FORWARD)
		var st := {"pide": false, "apoyo": false, "pie": 9.0, "giro": 0.0, "rod": 9.0, "vuelta": 0.0}
		await run(func(i, _f):
			i.move = Vector2(0, c[1])
			if not st.pide and player.global_position.z < (39.9 if tope else 39.45):
				i.flip_press = 0; st.pide = true
			i.jump_held = st.pide                     # a un obstáculo, solo con SALTO
			st.giro = maxf(st.giro, absf(player.tricks.total_roll))
			st.vuelta = maxf(st.vuelta, absf(float(player.tricks.total.pitch)))
			if player.apoyo_lat.activo:
				st.apoyo = true
				var pie: String = "fr" if player.apoyo_lat.pierna > 0.0 else "fl"
				if st.rod > 8.0 and player.apoyo_lat.peso() > 0.9:
					st.rod = -game.rig.joints["knee_" + pie.substr(1)].rotation.x
				if player.apoyo_lat.avance() > 0.6:
					st.pie = minf(st.pie, game.rig.limb_end(pie).distance_to(player.apoyo_lat.punto)),
			200, func(): return landings.size() >= 1)
		check("%s desde un apoyo de %.2f m: pisa encima (pie a %.0f cm) y cae limpio al otro lado" % ["Mortal de frente a tope" if tope else "Sideflip", h, st.pie * 100.0], st.apoyo and st.pie < 0.16
			and landings.size() > 0 and landings[0].quality in ["perfect", "clean"] and player.global_position.z < 37.8 and (st.vuelta if tope else absf(st.giro)) > 6.0 and ("Webster" if tope else "Sideflip") in String(player.last_landing.get("trick", {}).get("name", "")), "%s %s" % [landings.map(func(l): return [l.quality, l.trick]), [st.giro, player.last_landing.get("trick")]])
		check("Al pisar el apoyo de %.2f m la rodilla llega doblada (%d°) para impulsar" % [h, rad_to_deg(st.rod)], st.rod > 0.6 and st.rod < 2.4)
		b.queue_free()
		await get_tree().physics_frame

## Al levantarse por la rodilla: el pie de delante pisa entero y quieto; el de atrás, con la media planta y el talón arriba.
func t_levanta_pies() -> void:
	await place(Vector3(-35, 0.1, 44), Vector3.FORWARD)
	var st := {"pide": 0, "del": [], "atr": [], "talon": [], "xz": [], "tipo": "", "codo": {}, "vaiven": 0, "salto": 0.0}
	var sk: Skeleton3D = game.rig.human.skeleton
	await run(func(i, f):
		if st.pide == 0 and f == 3: i.flip_press = -2; st.pide = 1
		elif st.pide == 1 and landings.size() == 1 and player.is_on_floor() and player.land_timer >= 0.32: i.flip_press = -2; st.pide = 2
		if player.state == PlayerController.State.CRASH:
			st.tipo = player.caida.tipo
			for sd in ["l", "r"]:         # codos: ni saltos ni idas y venidas
				var c: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("lowerarm_" + sd)).origin - player.global_position
				var m: Array = st.codo.get(sd, [c, Vector3.ZERO])
				var v: Vector3 = c - m[0]
				if v.length() > 0.015 and (m[1] as Vector3).length() > 0.015 and v.dot(m[1]) < -0.2 * v.length() * (m[1] as Vector3).length(): st.vaiven += 1
				st.salto = maxf(st.salto, v.length())
				st.codo[sd] = [c, v]
			var q := player.caida_t - (player.caida_dur - Caidas.ALZA_ROD)
			if q > 0.24 and q < 0.38:
				var d := "r" if float(player.caida.lado) > 0.0 else "l"
				var pos := func(h: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)).origin
				var a := "l" if d == "r" else "r"
				var g := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
				st.del.append((pos.call("foot_" + d) as Vector3).y - g); st.xz.append(pos.call("foot_" + d))
				st.atr.append((pos.call("ball_" + a) as Vector3).y - g); st.talon.append((pos.call("foot_" + a) as Vector3).y - g),
		400, func(): return st.pide == 2 and st.del.size() > 0 and player.state == PlayerController.State.GROUND)
	var n: int = st.del.size()
	var res := 0.0
	for v in st.xz: res = maxf(res, ObstacleSensor.flat(v - st.xz[0]).length())
	check("Levantarse (%s): pie de delante plantado entero (tobillo a %.1f cm, resbala %.1f cm) y el de atrás con media planta (dedos a %.1f cm, tobillo a %.1f cm)" % [st.tipo,
		(st.del.max() if n else 9.0) * 100.0, res * 100.0, (st.atr.max() if n else 9.0) * 100.0, (st.talon.min() if n else 0.0) * 100.0],
		n >= 5 and st.del.max() < 0.12 and res < 0.03 and st.atr.max() < 0.06 and st.talon.min() > 0.11)
	check("En la caída los codos no van y vienen (%d vaivenes, lo más rápido %.1f cm en un fotograma)" % [st.vaiven, st.salto * 100.0], n >= 5 and st.vaiven == 0 and st.salto < 0.12)

## Mortal pedido en pleno salto de una columna a otra (de pie, más alta, más baja o tumbada): gira entero y cae encima.
func t_mortal_columnas() -> void:
	var o := Vector3(-35, 0, 36)
	for c in [["igual", 1.6, false], ["más alta", 2.1, false], ["más baja", 1.0, false], ["tumbada", 0.92, true]]:
		var f0 := CylinderShape3D.new(); f0.radius = 0.46; f0.height = 1.6
		var a := _bloque(o + Vector3(0, 0.8, 0), f0)
		var f1 := CylinderShape3D.new(); f1.radius = 0.46; f1.height = 3.0 if c[2] else float(c[1])
		var b := _bloque(o + Vector3(0, (0.46 if c[2] else float(c[1]) * 0.5), -2.1), f1, Basis(Vector3.BACK, PI * 0.5) if c[2] else Basis())
		for cuando: int in [0, 10]:
			await place(o + Vector3(0, 1.65, 0), Vector3.FORWARD)
			var st := {"giro": 0.0}
			await run(func(i, f):
				i.move = Vector2(0, 0.6) if f < 14 else Vector2.ZERO
				i.jump_pressed = f == 4
				if f == 4 + cuando: i.flip_press = 2
				st.giro = maxf(st.giro, absf(player.tricks.total_pitch)), 150, func(): return landings.size() >= 1)
			var d := ObstacleSensor.flat(player.global_position - b.global_position)
			check("Mortal hacia columna %s, pulsado a %d fotogramas: vuelta de %d° y encima (%.2f m del centro)" % [c[0], cuando, rad_to_deg(st.giro), absf(d.z)],
				st.giro > 6.0 and absf(d.z) < 0.4 and player.global_position.y > float(c[1]) - 0.12, "%s %s" % [player.global_position, landings.map(func(l): return l.quality)])
		a.queue_free(); b.queue_free()
		await get_tree().physics_frame

## Control en el aire durante los mortales: en el sitio sin joystick, o llevándolo con el joystick.
func t_air_control() -> void:
	for cc in [["sin joystick: cae casi en el mismo sitio", Vector2.ZERO, 0.0, 0.6], ["joystick adelante: avanza en el aire", Vector2(0, 1), 0.25, 0.7],
			["joystick atrás: retrocede en el aire", Vector2(0, -1), -0.7, -0.25]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var p0 := player.global_position
		var mv: Vector2 = cc[1]
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f > 3 and f < 26; i.jump_held = i.tuck
			if player.state == PlayerController.State.AIR:
				i.move = mv, 160,
			func(): return _f > 20 and player.state == PlayerController.State.GROUND and landings.size() > 0)
		var d := player.global_position - p0
		var fwd := -d.z                           # mira hacia -z
		var lat := absf(d.x)
		var ok: bool = "Backflip" in moves or "Gainer" in moves
		if float(cc[2]) == 0.0:
			ok = ok and Vector2(d.x, d.z).length() < float(cc[3])
		elif float(cc[2]) > 0.0:
			ok = ok and fwd > float(cc[2])
		else:
			ok = ok and fwd < float(cc[3])
		check("Mortal atrás %s (%.2f m adelante, %.2f m lateral)" % [cc[0], fwd, lat], ok and landings[-1].quality in ["perfect", "clean"], "%s %s" % [moves, landings.map(func(l): return l.quality)])

## Atleta realista: el modelo carga y sus huesos siguen a las articulaciones (mismas animaciones).
## CANDADO: las animaciones aprobadas no se mueven aunque se toque otra cosa (tests/candado/).
func t_candado() -> void:
	await Candado.new(self).pasa()

## La muñeca doblada por un apoyo (kong, vault, palm) vuelve recta cuando el apoyo termina
func t_wrist_reset() -> void:
	var rig: BodyRig = game.rig
	if rig.human == null:
		return
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f): pass, 20)
	var sk := rig.human.skeleton
	var bend := func(sd: String) -> float:
		var la := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + sd))
		var ha := sk.get_bone_global_pose(sk.find_bone("hand_" + sd))
		var hd: Vector3 = (sk.get_bone_global_pose(sk.find_bone("middle_01_" + sd)).origin - ha.origin).normalized()
		return rad_to_deg((ha.origin - la.origin).normalized().angle_to(hd))
	var b0: float = bend.call("l")
	# Un fotograma de apoyo con la muñeca muy doblada (como en un kong)
	(rig.wrists["l"] as Node3D).basis = Basis(Vector3.RIGHT, 1.3)
	rig.human.fluidez = null            # el gesto se mide en un solo fotograma, sin la entrada suave de las transiciones
	rig.human.sync()
	var b1: float = bend.call("l")
	await run(func(i, f): pass, 10)
	var b2: float = bend.call("l")
	check("Muñecas: tras un apoyo la mano vuelve recta (reposo %.0f°, apoyo %.0f°, después %.0f°)" % [b0, b1, b2],
		b1 > b0 + 25.0 and absf(b2 - b0) < 4.0, "")

func t_human_model() -> void:
	var rig: BodyRig = game.rig
	check("Atleta realista cargado (malla con esqueleto)", rig.human != null and rig.human.skeleton != null and rig.human.skeleton.get_bone_count() > 40, "")
	if rig.human == null:
		return
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var worst := {"l": 1.0, "r": 1.0, "agarre": 1.0}
	var sk := rig.human.skeleton
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 2 and f < 25; i.jump_held = i.tuck
		for pr in [["shoulder_l", "elbow_l", "upperarm_l", "lowerarm_l"], ["hip_r", "knee_r", "thigh_r", "calf_r"]]:
			var a: Vector3 = (rig.joints[pr[0]] as Node3D).global_position
			var b: Vector3 = (rig.joints[pr[1]] as Node3D).global_position
			var ba := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(pr[2]))).origin
			var bb := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(pr[3]))).origin
			var que: String = pr[0].right(1)
			if que == "l" and rig.human.brazos.coge_rodilla > 0.0:
				que = "agarre"
			worst[que] = minf(worst[que], (b - a).normalized().dot((bb - ba).normalized())), 120,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	# El brazo se aparta de la pierna (AtletaBrazos): sigue a la animación, pero no la calca. Mientras coge la rodilla en el
	# mortal atrás manda la rodilla (lo mide el caso «manos» del circuito): aquí solo que no se vaya a otro lado
	check("Atleta realista: brazos y piernas siguen a la animación durante un mortal (pierna %.3f, brazo %.3f, cogiendo la rodilla %.3f)" % [worst.r, worst.l, worst.agarre], worst.r > 0.97 and worst.l > 0.8 and worst.agarre > 0.6, "")

## Trazo de ejemplo de un gesto (GestureRecognizer.preview_points) en píxeles de pantalla.
func _gpts(id: String, center: Vector2, r: float, mirror := false, n := 40) -> Array:
	var out := []
	for q in GestureRecognizer.resample(GestureRecognizer.preview_points(id), n):
		out.append(center + Vector2(-q.x if mirror else q.x, -q.y) * r)
	return out

## Círculos dibujados con el dedo (d = +1 horario en pantalla), algo ovalados y temblorosos.
func _circle_pts(center: Vector2, r: float, turns: float, d: int, squash := 1.0, wobble := 0.0) -> Array:
	var out := []
	var n := int(36 * turns)
	for i in n + 1:
		var a := -PI * 0.5 + float(d) * TAU * float(i) / 36.0
		var rr := r * (1.0 + wobble * sin(float(i) * 1.7))
		out.append(center + Vector2(cos(a) * rr, sin(a) * rr * squash))
	return out

## Dibuja un trazo con un dedo (pulsar, arrastrar por los puntos y, si release, soltar).
func _draw_on(touch: TouchControls, idx: int, pts: Array, release := true) -> void:
	var e := InputEventScreenTouch.new(); e.index = idx; e.position = pts[0]; e.pressed = true
	touch._on_touch(e)
	for k in range(1, pts.size()):
		var d := InputEventScreenDrag.new(); d.index = idx; d.position = pts[k]; d.relative = pts[k] - pts[k - 1]
		touch._on_drag(d)
	if release:
		e.pressed = false; e.position = pts[pts.size() - 1]
		touch._on_touch(e)

func _loop_events(pts: Array) -> Array:
	var lc := GestureRecognizer.LoopCounter.new(110.0)
	for p in pts:
		lc.feed(p)
	return lc.events

## Sistema de gestos de los tres joysticks: reconocimiento de patrones (dorado), círculos
## (morado), contexto físico, multitáctil y práctica de gestos.
func t_gesture_patterns() -> void:
	# --- Reconocedor: trazos imperfectos (escala, proporción, giro y temblor distintos) ---
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	var expect := {"front": "front", "back": "back", "side_l": "side", "side_r": "side", "cork": "cork", "cork720": "cork720",
		"aerial_twist": "aerial_twist", "gainer": "gainer"}
	for id in GestureRecognizer.TEMPLATES.keys():
		expect[id] = GestureRecognizer.TEMPLATE_ALIAS.get(id, id)
	expect.erase("roll")                 # rodar ya no es un gesto: es automático al caer desde alto
	var worst := {"id": "", "rate": 1.0}
	var tot := {"ok": 0, "n": 0}
	for id in expect.keys():
		var ok := 0
		for n in 30:
			var sc := rng.randf_range(0.8, 1.25); var ax := rng.randf_range(0.85, 1.15); var rot := deg_to_rad(rng.randf_range(-8, 8))
			var mirror := n % 2 == 1
			var wob := Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))
			var scr := PackedVector2Array()
			var k := 0
			for q in GestureRecognizer.resample(GestureRecognizer.preview_points(id), rng.randi_range(25, 60)):
				var v := Vector2((-q.x if mirror else q.x) * ax, q.y).rotated(rot) * sc + wob * sin(float(k) * 0.4)
				k += 1
				scr.append(Vector2(600, 400) + Vector2(v.x, -v.y) * 95.0)
			if String(GestureRecognizer.recognize_salto(scr, 95.0, {}).id) == expect[id]:
				ok += 1
		tot.ok += ok; tot.n += 30
		if ok / 30.0 < worst.rate:
			worst = {"id": id, "rate": ok / 30.0}
	check("Joystick dorado: %d/%d trazos imperfectos bien reconocidos (peor: %s %d%%)" % [tot.ok, tot.n, worst.id, int(worst.rate * 100.0)],
		tot.ok >= tot.n * 0.95 and worst.rate >= 0.8, "")
	var tiny := PackedVector2Array([Vector2(600, 400), Vector2(604, 402), Vector2(601, 405), Vector2(603, 401)])
	check("Joystick dorado: un toque o un temblor = salto (no acrobacia)", GestureRecognizer.recognize_salto(tiny, 95.0).id == "tap", "")
	var circ := GestureRecognizer.recognize_salto(PackedVector2Array(_circle_pts(Vector2(600, 400), 60, 1.0, 1)), 95.0)
	check("Joystick dorado: un círculo solo = CAT LEAP (no es ningún mortal)", circ.id == "cat_leap", str(circ))
	# Garabatos al azar (movimientos accidentales): pocos deben pasar por un patrón
	var hits := 0
	for n in 60:
		var scr := PackedVector2Array([Vector2(600, 400)])
		var dirv := Vector2.RIGHT.rotated(rng.randf() * TAU)
		for k in 14:
			dirv = dirv.rotated(rng.randf_range(-1.6, 1.6))
			scr.append(scr[scr.size() - 1] + dirv * rng.randf_range(10, 30))
		var r := GestureRecognizer.recognize_salto(scr, 95.0)
		if r.kind in ["pattern", "parkour"]:
			hits += 1
	check("Garabatos al azar: %d de 60 se toman por un patrón complejo" % hits, hits <= 15, "")
	# --- Joystick morado: círculos = tirabuzones ---
	var c0 := Vector2(800, 450)
	check("Morado: círculo horario = tirabuzón derecho", _loop_events(_circle_pts(c0, 55, 1.05, 1)) == [1], str(_loop_events(_circle_pts(c0, 55, 1.05, 1))))
	check("Morado: círculo antihorario = tirabuzón izquierdo", _loop_events(_circle_pts(c0, 55, 1.05, -1)) == [-1], "")
	check("Morado: dos círculos = doble tirabuzón", _loop_events(_circle_pts(c0, 50, 2.05, 1)) == [1, 1], str(_loop_events(_circle_pts(c0, 50, 2.05, 1))))
	check("Morado: tres círculos = triple tirabuzón", _loop_events(_circle_pts(c0, 45, 3.05, -1)) == [-1, -1, -1], str(_loop_events(_circle_pts(c0, 45, 3.05, -1))))
	var combo := _circle_pts(c0, 50, 1.0, 1) + _circle_pts(c0, 50, 1.05, -1)
	check("Morado: círculo horario y otro antihorario = combinado", _loop_events(combo) == [1, -1], str(_loop_events(combo)))
	check("Morado: círculo imperfecto (ovalado y tembloroso) también cuenta", _loop_events(_circle_pts(c0, 60, 1.05, 1, 0.6, 0.12)) == [1], "")
	check("Morado: tres cuartos de círculo no cuentan", _loop_events(_circle_pts(c0, 55, 0.75, 1)).is_empty(), "")
	var jit := []
	for k in 40:
		jit.append(c0 + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4)))
	check("Morado: un temblor del dedo no es un tirabuzón", _loop_events(jit).is_empty(), str(_loop_events(jit)))
	var gname := GestureRecognizer.twist_name([1, -1])
	check("Morado: nombre del combinado", gname == "TIRABUZÓN COMBINADO", gname)
	# Tirabuzón combinado en el sistema de acrobacias: una vuelta a un lado y otra al otro
	var ts := TrickSystem.new()
	ts.reset("stand", 0.0)
	var a1 := ts.add_twist_turn(1, 3.0, player.t)
	var a2 := ts.add_twist_turn(-1, 3.0, player.t)
	var flipped := {"v": false}
	for k in 300:
		ts.step(1.0 / 60.0, 0.0, 3.0 - k / 60.0, 1.0, player.t)
		flipped.v = flipped.v or (ts.dir.twist == -1)
	var ev := ts.evaluate()
	check("Tirabuzón combinado: gira a un lado, cambia de sentido y suma dos vueltas", a1 and a2 and flipped.v and int(ev.get("twist_halves", 0)) == 4 and String(ev.get("name", "")).contains("Combinado"), str(ev))
	ts.reset("stand", 0.0)
	var fits := 0
	for k in 5:
		if ts.add_twist_turn(1, 0.6, player.t):
			fits += 1
	check("Tirabuzones: solo se aceptan las vueltas que caben en el tiempo de vuelo (%d de 5 en 0,6 s)" % fits, fits >= 1 and fits < 5, "")

	# --- Patrones ejecutados por el atleta (mismas mecánicas que los botones) ---
	var mode_before := Settings.trick_controls
	Settings.trick_controls = 5
	for pc in [[{"id": "cork", "loops": 1, "twist": 1}, ["Cork"]], [{"id": "cork720", "loops": 2, "twist": 1}, ["Cork 720"]],
			[{"id": "aerial_twist", "loops": 1, "twist": 1}, ["Aerial Twist"]], [{"id": "webster"}, ["Webster", "Frontflip"]],
			[{"id": "gainer", "loops": 1}, ["Gainer", "Backflip"]], [{"id": "aerial"}, ["Aerial"]]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var pat: Dictionary = pc[0]
		await run(func(i, f):
			i.stick_twist = true
			if f == 0:
				i.pattern = pat, 240,
			func(): return _f > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty())
		var hit := false
		for m in pc[1]:
			hit = hit or m in moves
		check("Patrón %s = %s" % [String(pat.id).to_upper(), pc[1][0]], hit and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"],
			"%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Círculo en el suelo = salto con giro de 360; durante un mortal = tirabuzón añadido
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		if f == 0:
			i.twist_loops.append(1), 160,
		func(): return _f > 45 and player.state == PlayerController.State.GROUND)
	check("Círculo morado en el suelo = giro de 360 en el aire", "360 Kick" in moves, str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		if f == 14:
			i.twist_loops.append(1), 200,
		func(): return _f > 30 and player.state == PlayerController.State.GROUND)
	check("Mortal atrás + círculo morado = Piru (tirabuzón completo) y aterriza", "Piru" in moves and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"],
		"%s %s" % [moves, landings.map(func(l): return l.quality)])
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		if f == 8:
			i.twist_loops.append_array([1, 1, 1]), 200,
		func(): return _f > 30 and player.state == PlayerController.State.GROUND)
	check("Tres círculos en un mortal en el suelo: hace los que caben y no se estrella", landings.size() > 0 and landings[-1].quality != "crash",
		"%s %s" % [moves, landings.map(func(l): return l.quality)])
	# Parkour: patrones con obstáculo / pared
	var park := func(start: Vector3, stick: float, sprint: bool, pat: Dictionary, at_z: float) -> void:
		await place(start, Vector3.FORWARD)
		var st := {"p": false, "f": 0}
		await run(func(i, f):
			i.move = Vector2(0, stick); i.sprint = sprint
			if not st.p and player.global_position.z <= at_z:
				i.pattern = pat
				st.p = true
				st.f = f, 300,
			func(): return st.p and _f > st.f + 70 and player.state in [PlayerController.State.GROUND, PlayerController.State.HANG])
	await park.call(Vector3(0, 0.1, -8), 1.0, true, {"id": "kong"}, -11.0)
	var hands_kong: Array = player.vault.get("hands", [])
	check("Patrón KONG (dos arcos) con obstáculo = Kong Vault", "Kong Vault" in moves, str(moves))
	check("Kong en un muro ancho: las manos apoyan en el centro o hacia el final (no al principio)",
		hands_kong.size() == 2 and float(hands_kong[0][3]) >= 0.5, str(hands_kong))
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	var ku := {"p": false, "top": -INF, "done": false}
	await run(func(i, f):
		if ku.done:
			return                              # ya encima: se queda quieto
		i.move = Vector2(0, 1.0); i.sprint = true
		if not ku.p and player.global_position.z <= -11.0:
			i.pattern = {"id": "kong_up"}
			ku.p = true
		if ku.p and player.state == PlayerController.State.GROUND and "Kong Up" in moves:
			ku.top = player.global_position.y
			ku.done = true, 300,
		func(): return ku.done and _f > 40)
	check("Botón KONG UP: kong para subirse al obstáculo y quedar de pie encima, sin pasarlo (y=%.2f)" % float(ku.top),
		"Kong Up" in moves and float(ku.top) > 0.8, str(moves))
	await park.call(Vector3(0, 0.1, -8), 1.0, true, {"id": "double_kong"}, -11.0)
	var hands_dk: Array = player.vault.get("hands", [])
	var dk_spots := []
	for h in hands_dk:
		if not float(h[3]) in dk_spots:
			dk_spots.append(float(h[3]))
	check("Doble kong en un muro ancho: un apoyo al principio y otro cerca del final (%s)" % str(dk_spots),
		"Double Kong" in moves and dk_spots.size() == 2 and dk_spots.min() <= 0.2 and dk_spots.max() >= 0.8, str(moves))
	await park.call(Vector3(0, 0.1, 2), 0.8, false, {"id": "vault"}, -4.0)
	check("Patrón VAULT (U invertida) con obstáculo = vault", moves.any(func(m): return String(m).ends_with("Vault")), str(moves))
	await park.call(Vector3(0, 0.1, -34.5), 0.8, false, {"id": "climb"}, -34.0)
	check("Patrón ESCALADA junto a la pared = Wall Climb", "Wall Climb" in moves, str(moves))
	await park.call(Vector3(0, 0.1, -34.5), 0.8, false, {"id": "palm", "loops": 1}, -34.0)
	check("Patrón PALM FLIP junto a la pared = manos a la pared y mortal atrás", "Palm Flip" in moves and not ("Wall Climb" in moves), str(moves))
	await park.call(Vector3(0, 0.1, 2), 0.8, false, {"id": "speed"}, -4.0)
	check("Patrón PASAVALLAS con obstáculo = Speed Vault", "Speed Vault" in moves, str(moves))
	await park.call(Vector3(0, 0.1, 2), 0.5, false, {"id": "kong"}, -4.6)
	check("Botón KONG yendo despacio (donde por defecto sale pasavallas) = siempre Kong Vault", "Kong Vault" in moves and not ("Speed Vault" in moves), str(moves))
	await park.call(Vector3(0, 0.1, 2), 0.8, false, {"id": "reverse"}, -4.0)
	check("Patrón REVERSO con obstáculo = Reverse Vault", "Reverse Vault" in moves, str(moves))
	await park.call(Vector3(0, 0.1, -34.5), 0.8, false, {"id": "wall_flip"}, -34.0)
	check("Patrón WALL FLIP junto a la pared = trepa y mortal atrás desde la pared", "Wall Climb" in moves and ("Wall Flip" in moves or "Wall Gainer" in moves), str(moves))
	await park.call(Vector3(11.0, 0.1, 3), 1.0, true, {"id": "wall_run"}, 1.0)
	check("Patrón WALL RUN con pared al lado = Wall Run", "Wall Run" in moves, str(moves))
	await park.call(Vector3(0, 0.1, -32.0), 0.9, false, {"id": "cat_leap"}, -35.0)   # (a ~3 m de la pared: alcance real)
	check("Patrón CAT LEAP hacia la pared = se agarra", "Cat Leap" in moves or "Ledge Grab" in moves or "Wall Climb" in moves, str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var pv := {"v": 9.0}
	await run(func(i, f):
		i.move = Vector2(0, 0.7)
		if f == 25:
			i.pattern = {"id": "precision"}, 200,
		func(): return landings.size() > 0 and _f > 30)
	pv.v = player.speed()
	check("Patrón PRECISIÓN = salta y clava la recepción (%.1f m/s al caer)" % pv.v, "Precision Jump" in moves and pv.v < 1.0, str(moves))
	await place(Vector3(-35, 2.9, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.move = Vector2(0, 0.6)
		if f == 3:
			i.pattern = {"id": "roll"}, 160,
		func(): return landings.size() > 0 and _f > 40)
	check("Patrón RODAR en el aire = voltereta al aterrizar", "Safety Roll" in moves or "Roll" in moves, str(moves))
	# Contexto: sin obstáculo ni pared, el patrón de parkour no se ejecuta y dice por qué
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var ctx := player.gesture_context()
	var vres := GestureRecognizer.recognize_salto(PackedVector2Array(_gpts("vault", Vector2(600, 400), 90)), 95.0, {"ctx": ctx})
	check("Sin obstáculo delante, la U invertida no hace un vault (y explica el motivo)", vres.id != "vault" or (not vres.ok and vres.reason != ""), str(vres))
	var wres := GestureRecognizer.recognize_salto(PackedVector2Array(_gpts("climb", Vector2(600, 400), 90)), 95.0, {"ctx": ctx})
	check("Sin pared, el zigzag de escalada no se ejecuta (motivo: %s)" % wres.get("reason", ""), not wres.ok, str(wres))

	# --- Táctil real: los tres joysticks ---
	var touch: TouchControls = game.ui.touch
	var old_mode := mode_before
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	touch.salto_page = 0
	game.router.scripted = Callable()
	var jc := touch._jump_center()
	var jr := touch._jump_radius()
	var rc := touch._rot_center()
	check("Joystick morado a la izquierda del dorado (deja sitio a AGARRAR debajo)", absf(rc.y - jc.y) < 160.0 and rc.x < jc.x, "%s %s" % [rc, jc])
	for tc in [["cork", "Cork"], ["webster", "Webster"], ["aerial", "Aerial"]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear()
		touch.air_mode = false
		jc = touch._jump_center(); jr = touch._jump_radius()
		_draw_on(touch, 7, _gpts(tc[0], jc, jr * 0.9))
		for k in 240:
			await get_tree().physics_frame
			if k > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty():
				break
		# Modo gestos: cada movimiento se hace de una sola manera. El aerial ya no existe, el cork
		# es CHUTADA + GIRO y el webster va en su botón: dibujarlos no hace nada
		check("Táctil: dibujar %s en el joystick dorado no lo hace (botón propio o eliminado)" % tc[0].to_upper(),
			not (tc[1] in moves) and not ("Frontflip" in moves), str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	rc = touch._rot_center()
	_draw_on(touch, 8, _circle_pts(rc + Vector2(0, -20), 45, 1.08, 1))
	for k in 150:
		await get_tree().physics_frame
		if k > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty():
			break
	check("Táctil: círculo en el joystick morado (suelo) = giro de 360", "360 Kick" in moves, str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	rc = touch._rot_center()
	_draw_on(touch, 8, [rc, rc + Vector2(0, -40), rc + Vector2(0, -90)])
	for k in 60:
		await get_tree().physics_frame
	var line_moves := moves.duplicate()
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	touch._ground_move("roundoff")
	for k in 120:
		await get_tree().physics_frame
		if "Round-off" in moves:
			break
	check("Táctil: la línea del morado ya no hace la rondada; el botón RONDADA sí",
		not ("Round-off" in line_moves) and "Round-off" in moves, "%s / %s" % [line_moves, moves])
	# Multitáctil: correr, mortal y tirabuzón a la vez, cada dedo en su joystick
	game.router.enabled = false
	touch.collect()
	jc = touch._jump_center(); jr = touch._jump_radius(); rc = touch._rot_center()
	var mv0 := touch._joy_idle()
	var em := InputEventScreenTouch.new(); em.index = 1; em.position = mv0; em.pressed = true
	touch._on_touch(em)
	var dm := InputEventScreenDrag.new(); dm.index = 1; dm.position = mv0 + Vector2(0, -90); dm.relative = Vector2(0, -90)
	touch._on_drag(dm)
	var bt := InputEventScreenTouch.new(); bt.index = 2; bt.position = touch.flip_button_center(0); bt.pressed = true
	touch._on_touch(bt)
	touch.air_mode = true                        # el tirabuzón se hace en el aire inclinando el morado
	_draw_on(touch, 3, [rc, rc + Vector2(-40, 0), rc + Vector2(-90, 0)], false)
	var fr := touch.collect()
	touch.air_mode = false
	check("Multitáctil: joystick azul, botón de mortal y morado a la vez (correr + mortal + tirabuzón)",
		fr.move.y > 0.5 and fr.flip_press == -2 and fr.rot.x < -0.5, "move %s botón %d giro %s" % [fr.move, fr.flip_press, fr.rot])
	bt.pressed = false; touch._on_touch(bt)
	var e3 := InputEventScreenTouch.new(); e3.index = 3; e3.position = rc; e3.pressed = false
	touch._on_touch(e3)
	em.pressed = false; touch._on_touch(em)
	# Un dedo que empieza en el morado no activa el dorado aunque pase por encima
	_draw_on(touch, 4, [rc, (rc + jc) * 0.5, jc, jc + Vector2(0, -80)])
	var fr2 := touch.collect()
	check("Un dedo que empieza en un joystick no activa otro", fr2.flick == Vector2.ZERO and fr2.pattern.is_empty() and not fr2.jump_pressed, "flick %s %s" % [fr2.flick, fr2.pattern])
	# Salto de precisión: sale solo con SALTO al borde (la línea corta + toque ya no lo hace)
	_draw_on(touch, 2, [jc, jc + Vector2(0, -jr * 0.27), jc + Vector2(0, -jr * 0.55)])
	touch._time += 0.1
	_draw_on(touch, 2, [jc])
	var fr3 := touch.collect()
	check("Táctil: línea corta + toque en SALTO ya no dibuja la precisión", String(fr3.pattern.get("id", "")) != "precision", str(fr3.pattern))
	# Práctica de gestos: en modo gestos ya no hay gestos dibujados (no se abre)
	touch.toggle_training(true)
	check("Modo gestos sin gestos: la práctica de gestos no se abre", not touch.training and touch.train_items().is_empty(), str(touch.training))
	# Arrastrar el dedo por SALTO = solo un salto (ningún truco dibujado)
	_draw_on(touch, 2, _gpts("cork", jc, jr * 0.9))
	var frg := touch.collect()
	check("Modo gestos: dibujar en SALTO solo salta (sin gestos)", frg.jump_pressed and frg.pattern.is_empty(), "%s %s" % [frg.jump_pressed, frg.pattern])
	var ids := TouchControls.TRAIN.map(func(x): return x[0])
	var missing := []
	for need in ["aerial", "aerial_twist", "cork", "cork720", "webster", "gainer", "palm", "speed", "reverse",
			"vault", "kong", "wall_run", "wall_flip", "climb", "ledge_grab", "cat_leap", "precision", "wall_climb",
			"double_kong", "kash", "thief", "turn"]:
		if not need in ids:
			missing.append(need)
	check("Práctica: están todos los gestos pedidos (%d)" % ids.size(), missing.is_empty(), str(missing))
	touch.toggle_training(false)
	game.router.enabled = true
	collect_cleanup(touch)
	game.router.scripted = _drive
	Settings.trick_controls = old_mode

func collect_cleanup(touch: TouchControls) -> void:
	touch._fingers.clear()
	touch._await_tap = {}
	touch.collect()

## Como en el vídeo de referencia: una caída grande se recibe a cuatro apoyos (manos al suelo)
## y, tras recibir, los brazos se abren a los lados para equilibrarse.
func t_reference_landings() -> void:
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 2.9, 35), Vector3.FORWARD)
	var r := {"hands": 0, "gap": 9.0, "arms_out": 0.0, "imp": 0.0}
	await run(func(i, f):
		if landings.size() > 0:
			r.imp = landings[-1].impact
			if rig.contact_w.hl > 0.9 and rig.contact_w.hr > 0.9:
				r.hands += 1
				r.gap = minf(r.gap, maxf(rig.limb_end("hl").y, rig.limb_end("hr").y) - rig.ground_y)
			r.arms_out = maxf(r.arms_out, absf((rig.pose.shoulder_l as Vector3).z)), 120,
		func(): return landings.size() > 0 and player.land_timer > 1.0)
	check("Caída grande (%.1f m/s): recepción a cuatro apoyos con las manos en el suelo" % r.imp,
		r.imp > 6.0 and r.hands >= 5 and r.gap < 0.1 and landings[-1].quality in ["perfect", "clean"], "frames %d hueco %.2f %s" % [r.hands, r.gap, landings.map(func(l): return l.quality)])
	check("Tras recibir, brazos abiertos para equilibrarse, sin ponerse en T", r.arms_out > 0.5 and r.arms_out < 1.0, "%.2f" % r.arms_out)

## Cuerpo con piel: una sola malla continua (tronco, brazos y piernas) cuyo esqueleto sigue a las
## articulaciones en todo momento (también en pleno mortal, con la IK de las manos).
func t_skin_body() -> void:
	var rig: BodyRig = game.rig
	check("Personaje: cuerpo continuo con piel y esqueleto de 11 huesos", rig.skin_body != null and rig.skin_body.skeleton.get_bone_count() == 11
		and rig.skin_body.mesh_instance.mesh.get_surface_count() == 1, "")
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var worst := {"d": 0.0}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 2 and f < 25; i.jump_held = i.tuck
		var sk: Skeleton3D = rig.skin_body.skeleton
		for n in ["shoulder_l", "elbow_l", "elbow_r", "knee_l", "knee_r", "neck"]:
			var bi := sk.find_bone(n)
			var bt: Transform3D = sk.global_transform * sk.get_bone_global_pose(bi)
			var jt: Transform3D = (rig.joints[n] as Node3D).global_transform
			worst.d = maxf(worst.d, bt.origin.distance_to(jt.origin) + (bt.basis.y - jt.basis.y).length()), 120,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	check("Personaje: la piel sigue a las articulaciones durante un mortal (desvío %.4f)" % worst.d, worst.d < 0.01, str(worst))

## Agrupado real: en los mortales agrupados las manos agarran las espinillas.
func t_tuck_grab() -> void:
	game.rig.front_mixamo_chance = 0.0       # variación clásica del mortal adelante (agrupado)
	var rig: BodyRig = game.rig
	for c in [["Backflip", Vector2(0, -1)], ["Frontflip", Vector2(0, 1)], ["Sideflip", Vector2(1, 0)]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var r := {"frames": 0, "best": 9.0}
		await run(func(i, f):
			i.stick_twist = true
			i.jump_pressed = f == 0; i.flick = c[1] if f == 0 else Vector2.ZERO
			i.tuck = f < 40; i.jump_held = i.tuck
			if player.state == PlayerController.State.AIR and rig._grab_s > 0.95:
				var d := maxf(rig.limb_end("hl").distance_to(rig.shin_grip("l")), rig.limb_end("hr").distance_to(rig.shin_grip("r")))
				r.best = minf(r.best, d)
				if d < 0.05: r.frames += 1, 160,
			func(): return _f > 16 and player.state == PlayerController.State.GROUND)
		check("Agrupado real en %s: las manos agarran las espinillas (%d fotogramas)" % [c[0], r.frames],
			c[0] in moves and r.frames >= 6, "%s mejor %.3f" % [moves, r.best])
	game.rig.front_mixamo_chance = 0.5

## Tirabuzón real: mientras gira, los brazos se cruzan pegados al pecho.
func t_twist_wrap() -> void:
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var r := {"frames": 0, "best": 9.0}
	await run(func(i, f):
		i.stick_twist = true
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f < 19; i.jump_held = i.tuck
		i.twist = 1.0 if f >= 17 and f < 43 else 0.0
		if player.state == PlayerController.State.AIR and rig._wrap_s > 0.95:
			var d := maxf(rig.limb_end("hl").distance_to(rig.chest_grip("l")), rig.limb_end("hr").distance_to(rig.chest_grip("r")))
			r.best = minf(r.best, d)
			if d < 0.05: r.frames += 1, 160,
		func(): return _f > 16 and player.state == PlayerController.State.GROUND)
	check("Tirabuzón (Piru): brazos cruzados pegados al pecho mientras gira (%d fotogramas)" % r.frames,
		"Piru" in moves and r.frames >= 6, "%s mejor %.3f" % [moves, r.best])


## GIRO = tirabuzón con el cuerpo estirado (nunca acelera el mortal); botón de mortal = agruparse.
## Tras un tirabuzón, volver a pulsar un mortal pide otra vuelta (front + ½ giro + ATRÁS = doble).
## 1 PIE pulsado antes de saltar también vale.
func t_twist_layout_tuck() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var tap := func(pos: Vector2, idx: int) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	var hold_jump := func(t: float) -> void:
		var e := InputEventScreenTouch.new(); e.index = 14; e.position = touch._jump_center(); e.pressed = true
		touch._on_touch(e); touch._time += t
		e.pressed = false; touch._on_touch(e)
	for cs in ["piru_largo", "doble_front_back"]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		if cs == "doble_front_back":
			# (un doble necesita más de 1 s de vuelo: desde parado no da tiempo; desde 4 m sí)
			player.global_position.y = 4.0
			player.velocity = Vector3(0, 4.5, 0)
			player._enter_air("stand")
		else:
			hold_jump.call(0.3)
		var st := {"stage": 0, "maxp": 0.0, "maxt": 0.0, "layout": true}
		var te := InputEventScreenTouch.new(); te.index = 12
		for k in 300:
			await get_tree().physics_frame
			st.maxp = maxf(st.maxp, absf(player.tricks.total_pitch)); st.maxt = maxf(st.maxt, absf(player.tricks.total_twist))
			if st.stage == 0 and player.state == PlayerController.State.AIR:
				tap.call(touch.flip_button_center(0 if cs == "piru_largo" else 1), 11); st.stage = 1
			elif st.stage == 1 and player.tricks.air_time > (0.08 if cs == "piru_largo" else 0.12):
				touch.air_mode = true
				var rc := touch._rot_center()
				te.position = rc; te.pressed = true; touch._on_touch(te)
				# piru largo: a fondo (modo TIRABUZÓN) · doble: suave (zona GIRO, no frena el mortal)
				var td := InputEventScreenDrag.new(); td.index = 12; td.position = rc + Vector2(90 if cs == "piru_largo" else 45, 0); touch._on_drag(td)
				st.stage = 2
			elif st.stage == 2:
				if player.tricks.air_time > 0.35 and player.tricks.tuck_amount > 0.65:
					st.layout = false                     # girando con GIRO: como mucho medio agrupado (1 tirabuzón = 60 %)
				var stop := 99.0 if cs == "piru_largo" else PI - 0.6       # (soltar un poco antes: el giro frena hasta el ½)
				if absf(player.tricks.total_twist) > stop or player.time_to_ground() < 0.15:
					te.pressed = false; touch._on_touch(te); touch.air_mode = false; st.stage = 3
					if cs == "doble_front_back":
						tap.call(touch.flip_button_center(0), 11)
			if st.stage >= 3 and player.state == PlayerController.State.GROUND:
				break
		if st.stage == 2:
			te.pressed = false; touch._on_touch(te); touch.air_mode = false
		var clean: bool = landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]
		if cs == "piru_largo":
			check("GIRO mantenido en un backflip: más tirabuzón (%d°) y el mortal no se dobla (%d°), estirado" % [rad_to_deg(st.maxt), rad_to_deg(st.maxp)],
				st.maxt > deg_to_rad(500) and st.maxp < deg_to_rad(400) and st.layout and clean, "%s %s" % [moves, st])
		else:
			check("Front + medio tirabuzón + ATRÁS = doble mortal (%d° mortal, %d° giro)" % [rad_to_deg(st.maxp), rad_to_deg(st.maxt)],
				st.maxp > deg_to_rad(700) and absf(st.maxt - PI) < 0.3 and clean, "%s %s" % [moves, st])
	# 1 PIE pulsado antes de saltar: la recepción es a un pie y enlaza otro mortal
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	tap.call(touch.one_foot_center(), 15)
	await frames(2)
	hold_jump.call(0.0)
	var o := {"stage": 0}
	for k in 300:
		await get_tree().physics_frame
		if o.stage == 0 and player.state == PlayerController.State.AIR:
			tap.call(touch.flip_button_center(0), 11); o.stage = 1
		elif o.stage == 1 and player.state == PlayerController.State.SKILL and player.skill.get("id", "") == "one_foot" and player.skill.get("linked", false):
			tap.call(touch.flip_button_center(0), 11); o.stage = 2
		if o.stage == 2 and k > 60 and player.state == PlayerController.State.GROUND and moves.count("Backflip") >= 2:
			break
	check("1 PIE pulsado antes de saltar: cae a un pie y enlaza otro mortal", "One-Foot Landing" in moves and moves.count("Backflip") >= 2,
		"%s %s" % [moves, landings.map(func(l): return l.quality)])
	player.one_foot_q = false
	touch.air_mode = false
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## CHUTADA (mortal chutado): diagonal recta hacia arriba en el joystick dorado = patada como a un
## balón y después un backflip normal, sin tirabuzón. Con GIRO durante el mortal pasa a cork.
func t_chutada() -> void:
	var g := GestureRecognizer.recognize_salto(PackedVector2Array([Vector2(0, 0), Vector2(40, -40), Vector2(80, -80)]), 100.0)
	check("Gesto: diagonal recta hacia arriba = CHUTADA", String(g.get("id", "")) == "chutada", str(g))
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	for caso in ["sola", "giro", "scoot"]:
		var with_giro: bool = caso != "sola"
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		touch.air_mode = false
		# (en el modo gestos la diagonal ↗ es la flecha BACK FLIP: la chutada sale como patrón)
		if caso == "scoot":              # con los botones: SCOOT y, durante la media vuelta, CHUTADA
			for bt in [["scoot", 26], ["chutada", 0]]:
				var ib := range(TouchControls.FLIP_BTNS.size()).filter(func(x): return TouchControls.arrow_id(x) == bt[0])
				touch.flip_page = int(ib[0]) / TouchControls.FLIP_SET
				var tb := InputEventScreenTouch.new(); tb.index = 13; tb.position = touch.flip_button_center(ib[0]); tb.pressed = true
				touch._on_touch(tb); tb.pressed = false; touch._on_touch(tb)
				for k in int(bt[1]): await get_tree().physics_frame
			touch.flip_page = 0
		else:
			touch._salto_execute(GestureRecognizer._result("chutada", "pattern", 1.0, {"side": 1}, {}), {})
		var st := {"stage": 0, "tw": 0.0, "style": ""}
		var te := InputEventScreenTouch.new(); te.index = 12
		for k in 300:
			await get_tree().physics_frame
			st.tw = maxf(st.tw, absf(player.tricks.total_twist))
			if player.state == PlayerController.State.AIR and st.style == "":
				st.style = player.tricks.style
			if with_giro and st.stage == 0 and player.state == PlayerController.State.AIR and player.tricks.air_time > 0.1:
				touch.air_mode = true
				var rc := touch._rot_center()
				te.position = rc; te.pressed = true; touch._on_touch(te)
				var td := InputEventScreenDrag.new(); td.index = 12; td.position = rc + Vector2(90, 0); touch._on_drag(td)
				st.stage = 1
			elif st.stage == 1 and (absf(player.tricks.total_twist) > TAU - 0.5 or player.time_to_ground() < 0.12):
				te.pressed = false; touch._on_touch(te); touch.air_mode = false; st.stage = 2
			if k > 20 and player.state == PlayerController.State.GROUND and not moves.is_empty() and (caso != "scoot" or not landings.is_empty()):
				break
		if st.stage == 1:
			te.pressed = false; touch._on_touch(te)
		touch.air_mode = false
		var clean: bool = landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]
		if not with_giro:
			check("Chutada: patada y mortal atrás con solo el giro de 45° del despegue (%s, %d°)" % [str(moves), rad_to_deg(st.tw)], "Chutada" in moves and absf(st.tw - PI / 4.0) < 0.12 and st.style == "chutada" and clean,
				"%s %s %s" % [moves, landings.map(func(l): return l.quality), st])
		else:
			check("%sChutada + GIRO = Cork (%s)" % ["Botones SCOOT, " if caso == "scoot" else "", str(moves)], (caso != "scoot" or "Scoot" in moves) and moves.any(func(m): return String(m).begins_with("Cork")) and clean,
				"%s %s %s" % [moves, landings.map(func(l): return l.quality), st])
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## Flechas de SALTO (modo gestos): una línea recta desde SALTO hacia cada flecha, y el botón de
## esa flecha, hacen su truco con el salto completo y caen limpios.
## Rodilla más estirada con el cuerpo boca abajo (0,35-0,65 vueltas) y la peor "A": cadera doblada con las piernas rectas.
func _rodilla_en_vuelta(corre: bool, press: int, pat := "") -> Dictionary:
	var o := Vector3(0, 60, 0)
	await place(o + Vector3(0, 0.05, 14.0 if corre else 5.4), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var st := {"f": -1, "rod": 999.0, "a": -99.0}
	await run(func(i, f):
		i.move = Vector2(0, 1.0 if corre else 0.0); i.sprint = corre
		if st.f < 0 and f > 5 and (not corre or player.global_position.z < o.z + 6.4):
			st.f = f
			if pat == "": i.flip_press = press
			else: i.pattern = {"id": pat, "side": 1}
		var tr = player.tricks
		if st.f >= 0 and player.state == PlayerController.State.AIR and tr.active:
			var v: float = maxf(absf(tr.total_pitch), absf(tr.total_roll)) / TAU
			for sd in ["l", "r"]:
				var k := -rad_to_deg((game.rig.joints["knee_" + sd] as Node3D).rotation.x)
				var c := rad_to_deg((game.rig.joints["hip_" + sd] as Node3D).rotation.x)
				if v > 0.35 and v < 0.65: st.rod = minf(st.rod, k)
				if v > 0.3 and v < 0.95: st.a = maxf(st.a, c - k),
		400, func(): return st.f >= 0 and _f - st.f > 30 and player.state == PlayerController.State.GROUND)
	return st

func _suelo_alto(c: Vector3, t: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new()
	x.size = t; cs.shape = x; b.add_child(cs); game.add_child(b); b.global_position = c
	return b

## Al andar y al correr el cuerpo se mueve entero, dentro de lo que se mueve una persona, y la cabeza se queda quieta.
func t_cuerpo_vivo() -> void:
	var rig: BodyRig = game.rig
	for c in [["anda", 0.35, 60], ["corre", 1.0, 100]]:
		await place(Vector3(-35, 0.1, 52), Vector3.FORWARD)
		var m := {}
		var mide := func(k: String, v: float):
			var q: Vector2 = m.get(k, Vector2(INF, -INF))
			m[k] = Vector2(minf(q.x, v), maxf(q.y, v))
		await run(func(i, f):
			i.move = Vector2(0, c[1]); i.sprint = c[1] > 0.9
			if f < int(c[2]): return
			var inv := player.global_transform.affine_inverse()
			var hi: Vector3 = inv * (rig.joints.hip_l as Node3D).global_position
			var hd: Vector3 = inv * (rig.joints.hip_r as Node3D).global_position
			var si: Vector3 = inv * (rig.joints.shoulder_l as Node3D).global_position
			var sd: Vector3 = inv * (rig.joints.shoulder_r as Node3D).global_position
			var ca: Vector3 = (rig.joints.neck as Node3D).global_basis.z
			mide.call("cadera", rad_to_deg(atan2(hi.z - hd.z, hd.x - hi.x)))
			mide.call("hombros", rad_to_deg(atan2(si.z - sd.z, sd.x - si.x)))
			mide.call("lado", (hi.x + hd.x) * 50.0)
			mide.call("alto", (hi.y + hd.y) * 50.0)
			mide.call("cara", rad_to_deg(atan2(ca.x, ca.z))), int(c[2]) + 60)
		var r := {}
		for k in m: r[k] = snappedf(m[k].y - m[k].x, 0.1)
		check("Cuerpo vivo (%s): la cadera gira con cada paso (%.0f°) y los hombros al contrario (%.0f°)" % [c[0], r.cadera, r.hombros],
			r.cadera > 5.0 and r.cadera < (45.0 if c[0] == "corre" else 22.0) and r.hombros > 6.0 and r.hombros < (85.0 if c[0] == "corre" else 45.0), str(r))      # corriendo, balanceo de torso muy marcado (pedido)
		check("Cuerpo vivo (%s): el peso pasa de un pie al otro (%.1f cm) y el cuerpo sube y baja (%.1f cm)" % [c[0], r.lado, r.alto],
			r.lado > 1.5 and r.lado < (9.0 if c[0] == "corre" else 7.0) and r.alto > 2.0 and r.alto < (18.0 if c[0] == "corre" else 11.0), str(r))
		check("Cuerpo vivo (%s): la cara sigue mirando al frente (%.0f°)" % [c[0], r.cara], r.cara < 18.0, str(r))

## Parado cambia el peso de una pierna a otra y respira, con los pies clavados.
func t_parado_vivo() -> void:
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var rig: BodyRig = game.rig
	var st := {"a": INF, "b": -INF, "pies": 0.0, "p0": {}}
	await run(func(i, f):
		if f < 150: return
		if rig.sacude >= 0.0 or rig._peso_w < 1.0:            # sacudirse el polvo sí mueve un pie: se vuelve a medir al acabar
			st.p0.clear()
			return
		var sk: Skeleton3D = rig.human.skeleton
		var x := ((rig.joints.hip_l as Node3D).global_position.x + (rig.joints.hip_r as Node3D).global_position.x) * 0.5
		st.a = minf(st.a, x); st.b = maxf(st.b, x)
		for s in ["l", "r"]:
			var q: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + s))).origin
			if not st.p0.has(s): st.p0[s] = q
			st.pies = maxf(st.pies, q.distance_to(st.p0[s])), 1100)
	check("Parado: cambia el peso de pierna (la cadera se mueve %.1f cm) sin mover los pies (%.1f cm)" % [(st.b - st.a) * 100, st.pies * 100],
		st.b - st.a > 0.03 and st.b - st.a < 0.12 and st.pies < 0.02, "")

## Colgado no se queda congelado: respira y cambia el peso, con las manos quietas en el borde.
func t_colgado_vivo() -> void:
	var panel := _slide_beam(0.0, Vector3(4.0, 2.4, 0.25), 1.2)
	await place(Vector3(-35, 0.1, 27.3), Vector3.FORWARD)
	var rig: BodyRig = game.rig
	var st := {"c0": Vector3.INF, "c": 0.0, "m0": Vector3.INF, "m": 0.0, "n": 0}
	await run(func(i, f):
		if f < 30: i.move = Vector2(0, 0.6)
		i.jump_pressed = f == 8
		i.jump_held = f >= 8
		if player.state == PlayerController.State.HANG and player.state_time > 0.8:
			var c := (rig.joints.hip_l as Node3D).global_position
			var m := rig.limb_end("hl")
			if st.c0 == Vector3.INF: st.c0 = c; st.m0 = m
			st.n += 1
			st.c = maxf(st.c, c.distance_to(st.c0)); st.m = maxf(st.m, m.distance_to(st.m0)), 260)
	check("Colgado: está vivo (la cadera se mueve %.1f cm) y las manos no se mueven del borde (%.1f cm)" % [st.c * 100, st.m * 100], st.n > 60 and st.c > 0.015 and st.c < 0.15 and st.m < 0.02, str(st))
	panel.queue_free()
	await frames(2)

## Los mortales van siempre encogidos, caigan de la altura que caigan; estirado solo con el botón PLANCHA, y sin que se quede puesto.
func t_plancha() -> void:
	var a := _suelo_alto(Vector3(0, 59.5, 15), Vector3(20, 1, 20))
	var b := _suelo_alto(Vector3(0, 55.5, -20), Vector3(20, 1, 50))
	for corre in [false, true]:
		var m := await _rodilla_en_vuelta(corre, -2)
		check("Mortal atrás desde 4 m (%s): encogido (rodilla %.0f°) y sin hacer la A (%.0f°)" % ["corriendo" if corre else "parado", m.rod, m.a], m.rod > 80.0 and m.a < 25.0, str(moves))
	var p := await _rodilla_en_vuelta(false, 99, "plancha")
	check("Botón PLANCHA: estirado (rodilla %.0f°) y cae de pie" % p.rod, p.rod < 40.0 and "Layout" in moves and (landings.is_empty() or landings[-1].quality != "crash"), str(moves))
	game.rig._plancha = 1.0
	for q in [0, -2]:
		var m2 := await _rodilla_en_vuelta(true, q)
		check("Después de la plancha, el siguiente mortal (%s) vuelve encogido (%.0f°)" % ["lateral" if q == 0 else "atrás", m2.rod], m2.rod > 80.0, str(moves))
	a.queue_free(); b.queue_free()

## Quien ya ha saltado hacia un obstáculo cae encima o delante; el pasavallas es de quien llega corriendo y pulsa cerca.
func t_ya_saltado() -> void:
	var a := _suelo_alto(Vector3(0, 59.5, 0), Vector3(20, 1, 60))
	for alto: float in [0.6, 1.1]:
		for fondo: float in [0.4, 3.0]:
			var c := _suelo_alto(Vector3(0, 60.0 + alto * 0.5, -fondo * 0.5), Vector3(6, alto, fondo))
			for d: float in [1.3, 2.6, 3.6, 4.6]:
				await place(Vector3(0, 60.05, d + 9.0), Vector3.FORWARD)
				moves.clear()
				var st := {"f": -1, "v": false, "y": 0.0}
				await run(func(i, f):
					i.move = Vector2(0, 1.0 if st.f < 0 or player.state != PlayerController.State.GROUND or f - st.f < 12 else 0.0); i.sprint = true
					if st.f < 0 and player.global_position.z <= d:
						st.f = f; i.jump_pressed = true; i.jump_pies = 1
					if st.f >= 0 and player.state in [PlayerController.State.VAULT, PlayerController.State.CLIMB_UP]: st.v = true,
					320, func(): return st.f >= 0 and _f - st.f > 25 and player.state == PlayerController.State.GROUND)
				if d < 2.0:
					check("Corriendo y SALTO cerca (%.1f m) de %.1f × %.1f m: parkour" % [d, alto, fondo], st.v, str(moves))
				else:
					check("SALTO desde %.1f m a %.1f × %.1f m: cae encima, sin parkour en el aire (y %.2f)" % [d, alto, fondo, player.global_position.y - 60.0],
						not st.v and player.global_position.y - 60.0 > alto - 0.1, str(moves))
			c.queue_free()
			await frames(2)
	a.queue_free()

## Al salir de un desafío la prueba deja de existir: ni devuelve a su salida ni deja su agua en las Ruinas.
func t_sale_de_prueba() -> void:
	ChallengePark.start(game, String(ChallengePark.LIST[0].id))
	await frames(20)
	game._tick_resume(60.0)
	var r = SaveData.records.get("resume", {})
	var lejos: bool = not (r is Dictionary) or r.is_empty() or Vector3(float(r.get("x", 0)), 0, float(r.get("z", 0))).distance_to(ChallengePark.ORIGIN) > 30.0
	game.ui.menu_requested.emit()
	await frames(3)
	game.start_mode("freerun")
	await frames(30)
	check("Salir de un desafío: la prueba se cierra y no te devuelve a ella", ChallengePark.current == null and lejos and player.global_position.distance_to(ChallengePark.ORIGIN) > 30.0, str(player.global_position))
	var agua: int = player.water_volumes.size()
	game.drop_city()
	check("Al ir a otra región no queda agua invisible de la ciudad (%d → %d)" % [agua, player.water_volumes.size()], agua > 0 and player.water_volumes.is_empty(), "")
	game.ensure_city()
	await frames(5)

## Avance de los mortales: en llano 40 cm de parado y 1,70 m corriendo; desde altura, lo que da la gravedad real (9,81 m/s²)
## a la misma velocidad de despegue durante la caída más larga.
func t_mortal_avance() -> void:
	var a := _suelo_alto(Vector3(0, 59.5, -30), Vector3(30, 1, 60))
	for h: float in [0.0, 3.0]:
		var b := _suelo_alto(Vector3(0, 59.5 + h * 0.5, 10.0), Vector3(30, 1.0 + h, 20.0))
		for c in [["atrás", -2, false], ["adelante", 2, false], ["lateral", 0, false], ["atrás", -2, true], ["adelante", 2, true], ["lateral", 0, true]]:
			var filo: bool = h > 0.0 and not c[2]
			if filo and c[0] == "lateral":
				continue
			await place(Vector3(0, 60.05 + h, 13.0 if c[2] else (0.25 if filo else 5.0)), Vector3.BACK if c[1] == -2 and not c[2] else Vector3.FORWARD)
			landings.clear()
			player.inercia_libre = h == 0.0 and c[2]
			var st := {"n": false, "p": Vector3.INF, "vy": 0.0, "q": Vector3.INF}
			await run(func(i, f):
				i.move = Vector2(0, 1.0 if c[2] and st.p == Vector3.INF else 0.0); i.sprint = true
				if not st.n and f > 5 and (not c[2] or player.global_position.z < 1.6):
					st.n = true; i.flip_press = c[1]
				if st.n and st.p == Vector3.INF and player.state == PlayerController.State.AIR:
					st.p = player.global_position; st.vy = player.velocity.y
				if st.p != Vector3.INF and st.q == Vector3.INF and player.state != PlayerController.State.AIR: st.q = player.global_position,
				400, func(): return st.q != Vector3.INF)
			var d := ObstacleSensor.flat(st.q - st.p).length()
			var vuelo: float = (st.vy + sqrt(st.vy * st.vy + 2.0 * 9.81 * maxf(st.p.y - st.q.y, 0.0))) / 9.81
			var toca: float = (1.7 if c[2] else 0.4) * vuelo / (2.0 * st.vy / 9.81)
			var bien: bool = absf(d - toca) < 0.12 if not filo else (st.q.y < 60.2 and d < 1.6)
			check("Mortal %s %s desde %.0f m: avanza %.2f m%s" % [c[0], "corriendo" if c[2] else "parado", h, d, " y libra el borde" if filo else " (física: %.2f)" % toca],
				bien and (landings.is_empty() or landings[-1].quality != "crash"), str(st))
		b.queue_free()
		await frames(2)
	a.queue_free()

func _rondada_y_toques(toques: int, giro: bool) -> void:
	await place(Vector3(0, 60.05, 6), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var st := {"n": 0, "f": 0, "ro": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0 if not st.ro else 0.0); i.sprint = true
		if f == 40:
			player._start_skill("roundoff", 1); st.ro = true
		if player.state == PlayerController.State.SKILL and st.n < toques and f - st.f > 7:
			st.n += 1; st.f = f; i.flip_press = -2
		if giro and player.state == PlayerController.State.AIR and player.tricks.active and absf(player.tricks.total.twist) < TAU * 0.8:
			i.twist = 1.0; i.twist_held = true,
		300, func(): return not landings.is_empty())
	await frames(20)

## Doble mortal con tirabuzón: se gana cayendo limpio 5 dobles; dominado, dos toques en la rondada aseguran el doble.
func t_doble_dominado() -> void:
	var a := _suelo_alto(Vector3(0, 59.5, -20), Vector3(30, 1, 80))
	var antes: int = int(SaveData.stats.get("dobles_limpios", 0))
	SaveData.progress.unlock_all = false
	SaveData.stats["dobles_limpios"] = 0
	var avisos := []
	var oye := func(id): avisos.append(id)
	player.bloqueado.connect(oye)
	await _rondada_y_toques(2, true)
	check("Sin dominar el doble: el tirabuzón no entra en el doble y avisa de lo que falta", avisos == ["double_twist"] and landings.size() > 0 and int(landings[-1].trick.get("twist_halves", 0)) == 0, "%s %s" % [avisos, moves])
	SaveData.stats["dobles_limpios"] = 4
	await _rondada_y_toques(2, false)
	check("Quinto doble limpio: se desbloquea el doble con tirabuzón", Skills.unlocked(SaveData.progress, "double_twist"), "%s %s" % [SaveData.stats.dobles_limpios, landings.map(func(l): return l.quality)])
	for giro in [false, true]:
		var bien := 0
		var nombres := []
		for n in 3:
			await _rondada_y_toques(2, giro)
			if landings.size() > 0 and landings[-1].quality in ["perfect", "clean"] and int(landings[-1].trick.get("flips", 0)) == 2: bien += 1
			nombres.append([landings[-1].trick.get("name", "") if landings else "-", landings[-1].quality if landings else "-"])
		check("Dominado: rondada + dos toques%s = doble asegurado (%d de 3)" % [" + GIRO" if giro else "", bien], bien == 3 and (not giro or int(landings[-1].trick.get("twist_halves", 0)) != 0), str(nombres))
	await _rondada_y_toques(1, false)
	check("Rondada + un toque sigue siendo un solo mortal", landings.size() > 0 and int(landings[-1].trick.get("flips", 0)) == 1, str(moves))
	player.bloqueado.disconnect(oye)
	SaveData.stats["dobles_limpios"] = antes
	SaveData.progress.unlock_all = true
	a.queue_free()

## Girando, el tiempo se frena justo al llegar al medio giro y a cada giro completo: es el aviso para soltar. Soltando en
## ese momento, el tirabuzón se queda clavado ahí y cae de pie.
func t_pulso_giro() -> void:
	var a := _suelo_alto(Vector3(0, 59.5, -20), Vector3(30, 1, 80))
	var b := _suelo_alto(Vector3(0, 61.5, 15), Vector3(30, 5, 20))
	var c := _suelo_alto(Vector3(40, 69.5, 15), Vector3(30, 1, 20))      # dos giros piden más altura
	Settings.twist_slowmo = true
	for suelta: float in [0.5, 1.0, 2.0]:
		await place(Vector3(0, 64.05, 6.5) if suelta < 1.5 else Vector3(40, 70.05, 5.3), Vector3.FORWARD)
		landings.clear()
		var st := {"n": false, "marca": 9.0, "entre": 0.0, "fin": 0.0, "real": 0.0, "sol": false, "peor": 0.0}
		await run(func(i, f):
			if not st.n and f > 5:
				st.n = true; i.flip_press = 2
			if player.state == PlayerController.State.AIR and player.tricks.active and not st.sol:
				var u: float = absf(player.tricks.total.twist) / TAU
				if u > 0.02:
					var cerca := absf(u - (0.5 if u < 0.75 else roundf(u)))
					if cerca < 0.09: st.marca = minf(st.marca, Engine.time_scale)
					if cerca < 0.13: st.real += 1.0 / 60.0
					if cerca > 0.17: st.entre = maxf(st.entre, Engine.time_scale)
				# lo que dura cada frenazo, en segundos reales (con el tiempo frenado, cada paso sigue siendo 1/60 s de reloj)
				st.lento = float(st.get("lento", 0.0)) + 1.0 / 60.0 if Engine.time_scale < 0.97 else 0.0
				st.peor = maxf(st.peor, st.lento)
				if u > suelta - 0.07 and Engine.time_scale < 0.5: st.sol = true
				else:
					i.twist = 1.0; i.twist_held = true
			st.fin = player.tricks.total.twist if player.state == PlayerController.State.AIR else st.fin,
			900, func(): return not landings.is_empty() or player.global_position.y < 62.0 and suelta > 1.5)
		await frames(40)
		check("Pulso de cámara lenta: frena en la marca (%.2f) y suelta entre marcas (%.2f)" % [st.marca, st.entre], st.marca < 0.5 and st.entre > 0.7 and Engine.time_scale > 0.98, str(st))
		check("  soltando en el pulso de %.1f giros se queda clavado (%.2f)" % [suelta, absf(st.fin) / TAU], st.sol and absf(absf(st.fin) / TAU - suelta) < 0.04 and (suelta > 1.5 or landings.size() > 0 and landings[-1].quality != "crash"), str(landings.map(func(l): return [l.quality, l.trick.get("name", "")])))
		check("  y dura como mucho medio segundo (%.2f s)" % st.peor, st.peor > 0.02 and st.peor <= 0.52, "")
	# hacia atrás no hay ayuda de medio giro: el tiempo sólo se frena al llegar a la vuelta completa
	await place(Vector3(0, 64.05, 6.5), Vector3.FORWARD)
	landings.clear()
	var at := {"n": false, "medio": 1.0, "vuelta": 1.0}
	await run(func(i, f):
		if not at.n and f > 5:
			at.n = true; i.flip_press = -2
		if player.state == PlayerController.State.AIR and player.tricks.active:
			var u: float = absf(player.tricks.total.twist) / TAU
			if u < 0.8: at.medio = minf(at.medio, Engine.time_scale)
			elif u < 1.04: at.vuelta = minf(at.vuelta, Engine.time_scale)
			i.twist = 1.0 if u < 1.0 else 0.0; i.twist_held = u < 1.0,
		900, func(): return not landings.is_empty())
	check("Mortal atrás: sin frenazo en el medio giro (%.2f) y con él en la vuelta entera (%.2f)" % [at.medio, at.vuelta], at.medio > 0.97 and at.vuelta < 0.5, str(at))
	Settings.twist_slowmo = false
	Engine.time_scale = 1.0
	a.queue_free(); b.queue_free(); c.queue_free()

func t_salto_arrows() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var expect := {"chutada": "Chutada", "webster": "Webster|Frontflip", 
		"palm": "", "wall_flip": "", "roundoff": "Round-off", "bhs": "Flic|Back Handspring", "cartwheel": "Cartwheel", "scoot": "Scoot", "plancha": "Layout"}
	var ids := range(TouchControls.FLIP_BTNS.size()).map(func(i): return TouchControls.arrow_id(i))
	check("Sin botón para lo que ya sale solo: gainer, cork, piru, doble mortal y dive roll",
		not ["gainer", "cork", "full", "double_back", "dive_roll"].any(func(x): return x in ids), str(ids))
	for how in ["line", "button"]:
		for i in TouchControls.FLIP_BTNS.size():
			var id := TouchControls.arrow_id(i)
			if how == "button" and TouchControls.FLIP_BTNS[i][1] is int:
				continue                         # los botones de mortal se prueban en t_double_presses
			await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
			moves.clear(); landings.clear()
			touch.air_mode = false
			touch.flip_page = i / TouchControls.FLIP_SET
			var jc := touch._jump_center()
			if how == "line":
				var dir := (touch.flip_button_center(i) - jc).normalized()
				var pts := []
				for k in 12:
					pts.append(jc + dir * touch._jump_radius() * 0.9 * float(k) / 11.0)
				await _draw_on(touch, 16, pts)
			else:
				var e := InputEventScreenTouch.new(); e.index = 16; e.position = touch.flip_button_center(i); e.pressed = true
				touch._on_touch(e)
				e.pressed = false; touch._on_touch(e)
			var styles := []
			for k in 320:
				await get_tree().physics_frame
				if player.state == PlayerController.State.AIR and not (player.tricks.style in styles):
					styles.append(player.tricks.style)
				if k > 30 and player.state == PlayerController.State.GROUND and not moves.is_empty() and player.state_time > 0.2:
					break
			var bname := String(TouchControls.FLIP_BTNS[i][0]).replace("\n", " ")
			if how == "line":
				# Cada truco va solo en su botón: la línea hacia su flecha no hace nada
				check("Línea hacia %s: solo salta, sin truco (va solo en su botón)" % bname, moves.is_empty(), "%s %s" % [moves, styles])
				continue
			if String(expect[id]) == "":
				# Palm flip / wall flip sin pared, dive roll parado: no salta (avisa de lo que falta)
				check("Botón %s sin pared o sin carrera: no hace nada" % bname, moves.is_empty() and styles.is_empty(), "%s %s" % [moves, styles])
				continue
			if id == "":
				check("Hueco libre %d (%s): sin movimiento, no hace nada" % [i, "línea" if how == "line" else "botón"], moves.is_empty() and styles.is_empty(), "%s %s" % [moves, styles])
				continue
			var name_ok := moves.any(func(m): return Array(String(expect[id]).split("|")).any(func(x): return String(m).containsn(x)))
			var clean: bool = id in ["roundoff", "bhs", "cartwheel", "scoot", "dive_roll"] or (landings.size() > 0 and landings[-1].quality in (["perfect", "clean", "sloppy"] if id == "double_back" else ["perfect", "clean"]))
			check("Botón de SALTO %s = %s y cae de pie" % [bname, expect[id]],
				name_ok and clean, "%s %s %s" % [moves, landings.map(func(l): return l.quality), styles])
	touch.air_mode = false
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## Diseño del modo gestos (imagen de referencia): menú redondo arriba, MULTI y AGARRAR a la
## derecha, 8 trucos alrededor de SALTO y barra de habilidades abajo; nada se solapa ni se sale y
## cada botón responde.
## El móvil del personaje: los guiones de MENSAJES están bien enlazados, lo respondido se guarda y se reconstruye,
## y la canción elegida en MÚSICA es la que suena en la partida.
func t_movil() -> void:
	var era_movil: Dictionary = SaveData.movil.duplicate(true)
	var era_radio := Settings.radio
	var era_menu: bool = game.in_menu
	SaveData.movil = {}
	var mal := []
	for id: String in TelefonoApps.ORDEN:
		var c: Dictionary = TelefonoApps.CHATS[id]
		if not c.nodos.has(c.inicio): mal.append("%s: falta el nodo de inicio" % id)
		for n: String in c.nodos:
			var nodo: Dictionary = c.nodos[n]
			if (nodo.get("ellos", []) as Array).is_empty(): mal.append("%s/%s: nodo sin mensajes" % [id, n])
			for t in nodo.get("ellos", []):
				if String(t).length() > 90: mal.append("%s/%s: mensaje demasiado largo" % [id, n])
			if (nodo.get("resp", []) as Array).size() > 3: mal.append("%s/%s: más de 3 respuestas no caben" % [id, n])
			for r in nodo.get("resp", []):
				if not c.nodos.has(String(r[1])): mal.append("%s/%s: respuesta a un nodo que no existe (%s)" % [id, n, r[1]])
				if String(r[0]).length() > 30: mal.append("%s/%s: respuesta demasiado larga" % [id, n])
	check("Móvil: los guiones de los mensajes están bien enlazados y caben", mal.is_empty(), "; ".join(mal))
	var h := TelefonoApps.hilo("sebas")
	check("Móvil: una conversación nueva trae sus mensajes sin leer y respuestas a elegir",
		(h.burbujas as Array).size() == 2 and (h.resp as Array).size() == 2 and TelefonoApps.sin_leer("sebas") == 2, str(h))
	var ap := TelefonoApps.new()
	ap.contacto = "sebas"
	ap._responde(1)
	h = TelefonoApps.hilo("sebas")
	var b: Array = h.burbujas
	check("Móvil: la respuesta elegida se guarda y la conversación sigue por ahí",
		b.size() == 5 and b[2][0] == true and String(b[2][1]) == "¿Qué entreno hoy?" and b[3][0] == false and int(h.recientes) == 2
		and (SaveData.movil.get("chats", {}) as Dictionary).get("sebas", []) == [1], str(h))
	ap._leido("sebas", int(h.ellos))
	check("Móvil: lo leído deja de contar como nuevo", TelefonoApps.sin_leer("sebas") == 0 and TelefonoApps.sin_leer_total() > 0)
	SaveData.movil = {"chats": {"sebas": [9, 0]}, "visto": 3}
	h = TelefonoApps.hilo("sebas")
	check("Móvil: un guardado que no encaja con el guion no rompe la conversación", (h.burbujas as Array).size() == 2 and TelefonoApps.sin_leer("sebas") == 2)
	game.in_menu = false
	Settings.radio = String(Musica.CANCIONES[0][0])
	var q: Array = game.musica.toca()
	var con_pista: bool = game.musica.pistas.has(Settings.radio)
	check("Móvil: la canción elegida suena en la partida (también en el mundo libre)", not con_pista or (String(q[0]) == Settings.radio and float(q[1]) > 0.3), str(q))
	Settings.radio = "-"
	q = game.musica.toca()
	check("Móvil: «sin música» calla la partida", float(q[1]) == 0.0, str(q))
	game.in_menu = true
	Settings.radio = String(Musica.CANCIONES[0][0])
	check("Móvil: en el menú principal sigue sonando su música", String(game.musica.toca()[0]) == "menu")
	var faltan := []
	for c2 in Musica.CANCIONES:
		if Musica.ruta(String(c2[0])) == "": faltan.append(String(c2[0]))
		if not FileAccess.file_exists("res://web/musica/%s.mp3" % String(c2[0])) and DirAccess.dir_exists_absolute("res://web/musica"): faltan.append("web/" + String(c2[0]))
	check("Móvil: cada canción de la lista tiene su archivo (y su copia para la web)", faltan.is_empty(), ", ".join(faltan))
	game.in_menu = era_menu
	Settings.radio = era_radio
	SaveData.movil = era_movil

## Encargos: las misiones secundarias que llegan por MENSAJES. Se ofrecen al acabar la charla, se aceptan en el chat,
## marcan el sitio en el mapa, se cobran al llegar al tesoro y el aliado contesta.
## Al arrancar se sueltan los árboles de análisis de los guiones (más de 100 MB): los guiones, sus variables y sus tipos siguen siendo los mismos.
func t_suelta_guiones() -> void:
	var g: GDScript = load("res://scripts/core/settings.gd")
	var antes := Settings.trick_controls
	Settings.trick_controls = 3
	var n := SueltaGuiones.suelta()
	var guion := GDScript.new()
	guion.source_code = "extends RefCounted\nfunc f() -> int:\n\treturn Settings.trick_controls\n"      # se compila contra los sueltos
	var ok: bool = guion.reload() == OK and guion.new().f() == 3
	check("Memoria: soltar los guiones no los cambia (%d)" % n, n > 200 and ok and load("res://scripts/core/settings.gd") == g
		and g.resource_path == "res://scripts/core/settings.gd" and is_instance_of(player, load("res://scripts/player/player_controller.gd")), "%d %s %s" % [n, ok, g.resource_path])
	Settings.trick_controls = antes

## Clavada de héroe, medida en el cuerpo que se ve: rodilla y palma derechas en el suelo, la otra pierna tendida a un lado, el brazo
## contrario arriba, y la pierna plegada quieta (el suelo la empujaba y la rodilla daba vueltas alrededor del cuerpo).
## El cuerpo base bajo la ropa: cada prenda que se quita enseña su parte, y nunca se queda sin el bóxer
func t_cuerpo_base() -> void:
	await place(Vector3(-35, 0.1, 36), Vector3.FORWARD)
	var c: CuerpoBase = game.rig.human.cuerpo
	check("Cuerpo base: cargado con sus cuatro piezas", c != null and c.piezas.size() == 4)
	if c == null: return
	var ve := func(n: String) -> bool: return (c.piezas[n] as MeshInstance3D).visible
	check("Cuerpo base: vestido no se dibuja nada debajo", not ve.call("tronco") and not ve.call("piernas") and not ve.call("boxer"))
	c.levanta(true)
	check("Cuerpo base: si el aire levanta la camiseta se ve el tronco", ve.call("tronco") and not ve.call("piernas"))
	c.levanta(false)
	c.viste("top", false)
	# el borde del pantalón se cambia por la cinturilla según la altura EN REPOSO: con la altura animada, boca abajo desaparecían las perneras
	for m: MeshInstance3D in c.mallas:
		var v0 := (c.mallas[m][0] as Mesh).surface_get_arrays(0)
		var v1 := m.mesh.surface_get_arrays(0)
		var mal := 0
		for i in (v0[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			if absf(v1[Mesh.ARRAY_TEX_UV2][i].x - v0[Mesh.ARRAY_VERTEX][i].y) > 0.002: mal += 1
		check("Cuerpo base: el pantalón sabe la altura en reposo de cada punto (%d)" % mal, m.mesh == c.mallas[m][1] and mal == 0 and m.mesh.get_surface_count() == (c.mallas[m][0] as Mesh).get_surface_count())
	check("Cuerpo base: hay pantalón que recortar", c.mallas.size() > 0)
	c.viste("bottom", false)
	check("Cuerpo base: sin ropa de calle lleva siempre el bóxer", ve.call("tronco") and ve.call("piernas") and ve.call("boxer"))
	c.viste("top", true)
	c.viste("bottom", true)
	for m: MeshInstance3D in c.mallas: check("Cuerpo base: vestido recupera la malla de siempre", m.mesh == c.mallas[m][0])
	check("Cuerpo base: al vestirse vuelve a quedar como estaba", not ve.call("tronco") and not ve.call("piernas") and not ve.call("boxer"))

func t_heroe_rodilla() -> void:
	await place(Vector3(-35, 0.1, 36), Vector3.FORWARD)
	player.global_position.y = 25.0
	player.velocity = Vector3(0, -20, 0)
	player._set_state(PlayerController.State.AIR)
	player.caida_libre = true
	var st := {"n": 0, "salto": 0.0, "bota": 0.0, "mal": "", "ant": {}}
	var sk: Skeleton3D = game.rig.human.skeleton
	await run(func(_i, _f):
		if player.state != PlayerController.State.SKILL or String(player.skill.get("id", "")) != "heroe": return
		var b := Basis.looking_at(ObstacleSensor.flat(player.facing), Vector3.UP).inverse()
		var q := {}
		for h: String in ["calf_r", "calf_l", "foot_r", "foot_l", "hand_r", "hand_l", "lowerarm_r", "lowerarm_l", "Head", "pelvis"]:
			q[h] = b * ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h))).origin - player.global_position)
			if st.ant.has(h) and BodyRig.heroe_t(player.skill) > 0.14: st.salto = maxf(st.salto, (q[h] as Vector3).distance_to(st.ant[h]) if BodyRig.heroe_t(player.skill) < 0.6 else 0.0)
			if h in ["foot_l", "calf_r", "pelvis"] and st.ant.has(h) and BodyRig.heroe_t(player.skill) > 0.085 and BodyRig.heroe_t(player.skill) < 0.6: st.bota = maxf(st.bota, (q[h] as Vector3).y - (st.ant[h] as Vector3).y)
		st.ant = q
		if BodyRig.heroe_t(player.skill) < 0.2 or BodyRig.heroe_t(player.skill) > 0.6: return
		st.n += 1
		for c in [["rodilla derecha en el suelo", q.calf_r.y < 0.13 and q.calf_r.x > 0.1], ["pie derecho recogido bajo la cadera", absf(q.foot_r.x) < 0.14 and q.foot_r.y < 0.2],
			["palma derecha en el suelo", q.hand_r.y < 0.14 and q.hand_r.z < -0.4], ["codo derecho doblado hacia fuera", q.lowerarm_r.x > q.hand_r.x + 0.12],
			["pierna izquierda tendida a un lado", q.foot_l.x < -0.65 and q.foot_l.y < 0.16], ["rodilla izquierda alta", q.calf_l.y > 0.25],
			["brazo izquierdo arriba", q.lowerarm_l.y > 0.68 and q.hand_l.y > 0.6], ["cadera baja", q.pelvis.y < 0.45]]:
			if not c[1]: st.mal = "%s en %.2f: %s" % [c[0], BodyRig.heroe_t(player.skill), q], 400,
		func(): return st.n > 0 and player.state != PlayerController.State.SKILL)
	player.caida_libre = false      # si no, todo salto de las pruebas siguientes acababa en otra clavada
	check("Clavada de héroe: la postura es la de la referencia en todos los fotogramas (%d)" % st.n, st.n > 30 and st.mal == "", st.mal)
	check("Clavada de héroe: al apoyar no rebota contra el suelo (%.1f cm)" % (st.bota * 100.0), st.bota < 0.012, "")
	check("Clavada de héroe: nada da tirones mientras aguanta (%.1f cm)" % (st.salto * 100.0), st.salto < 0.04, "")

func t_encargos() -> void:
	var era_movil: Dictionary = SaveData.movil.duplicate(true)
	var era_monedas: int = SaveData.coins
	var era_prog: Dictionary = SaveData.progress.duplicate(true)
	var era_pos: Vector3 = game.player.global_position
	var era_vel: Vector3 = game.player.velocity
	var era_menu: bool = game.in_menu
	var era_rpg = game.rpg
	game.rpg = null                     # la XP por la vía sencilla: así las monedas cobradas son exactas
	var mal := []
	var ids := {}
	var espacio: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	for f: Dictionary in Encargos.LISTA:
		var id := String(f.id)
		if ids.has(id): mal.append(id + ": repetido")
		ids[id] = true
		if not TelefonoApps.CHATS.has(String(f.de)): mal.append(id + ": contacto desconocido")
		for k in ["oferta", "dentro", "espera", "fin"]:
			if (f[k] as Array).is_empty(): mal.append("%s: sin «%s»" % [id, k])
			for t in f[k]:
				if String(t).length() > 90: mal.append("%s: mensaje demasiado largo" % id)
		for k in ["si", "no", "retoma"]:
			if String(f[k]).length() > 30 or String(f[k]) == "": mal.append("%s: respuesta «%s» vacía o larga" % [id, k])
		if not ("%d monedas" % int(f.monedas)) in " ".join(f.fin): mal.append(id + ": el mensaje final no dice las monedas que da")
		var p = game.encargos.lugar(id)
		if not (p is Vector3):
			mal.append(id + ": el mundo libre no tiene ese sitio")
			continue
		var q := PhysicsRayQueryParameters3D.create((p as Vector3) + Vector3.UP * 1.5, (p as Vector3) + Vector3.DOWN * 2.5)
		q.exclude = [game.player.get_rid()]
		if espacio.intersect_ray(q).is_empty(): mal.append(id + ": no hay suelo bajo el tesoro")
	check("Encargos: fichas completas y cada sitio existe y tiene suelo", mal.is_empty(), "; ".join(mal))
	# la charla de Sebas hasta el final (siempre la primera respuesta) y entonces llega la primera oferta
	SaveData.movil = {}
	var ap := TelefonoApps.new()
	ap.contacto = "sebas"
	var tope := 0
	while tope < 20 and not (TelefonoApps.hilo("sebas").resp as Array).is_empty() and not String(TelefonoApps.hilo("sebas").resp[0][1]).begins_with("@"):
		ap._responde(0)
		tope += 1
	var h := TelefonoApps.hilo("sebas")
	var f0: Dictionary = Encargos.de("sebas")[0]
	check("Encargos: al acabar la charla el aliado ofrece la misión, con aceptar o dejarla para luego",
		(h.resp as Array).size() == 2 and String(h.resp[0][1]) == "@si:" + String(f0.id) and String((h.burbujas as Array).back()[1]) == String((f0.oferta as Array).back()), str(h.resp))
	ap._responde(1)      # «ahora no»
	h = TelefonoApps.hilo("sebas")
	check("Encargos: dejada para luego, se puede retomar", Encargos.estado(String(f0.id)) == "no" and (h.resp as Array).size() == 1 and String(h.resp[0][0]) == String(f0.retoma))
	game.in_menu = false
	game.waypoint.clear()
	ap._responde(0)      # la retoma
	h = TelefonoApps.hilo("sebas")
	var sitio = game.encargos.lugar(String(f0.id))
	check("Encargos: aceptada, queda en curso y marcada en el mapa (el destino no se quita solo)",
		Encargos.estado(String(f0.id)) == "si" and String(h.encargo) == String(f0.id) and (h.resp as Array).is_empty() and game.waypoint.target == sitio and game.waypoint.fijo, str(game.waypoint.target))
	game.encargos._repaso = 0.0
	game.encargos._process(0.016)
	check("Encargos: el tesoro aparece en el sitio", game.encargos._obj.has(String(f0.id)) and Encargos.estado(String(f0.id)) == "si")
	var antes_leer := TelefonoApps.sin_leer("sebas")
	game.player.global_position = (sitio as Vector3) + Vector3(1.0, 0.2, 0.5)      # de golpe: un viaje rápido
	game.player.velocity = Vector3.ZERO
	game.encargos._process(0.016)
	game.encargos._process(0.016)
	check("Encargos: aparecer al lado con un viaje rápido no cobra el tesoro", Encargos.estado(String(f0.id)) == "si" and SaveData.coins == era_monedas)
	game.player.global_position = (sitio as Vector3) + Vector3(Encargos.ALEJA + 5.0, 0.2, 0.0)      # se aleja...
	game.encargos._antes = game.player.global_position
	game.encargos._process(0.016)
	game.player.global_position = (sitio as Vector3) + Vector3(1.0, 0.2, 0.5)      # ...y vuelve por su pie
	game.encargos._antes = game.player.global_position
	game.encargos._process(0.016)
	h = TelefonoApps.hilo("sebas")
	var f1: Dictionary = Encargos.de("sebas")[1]
	check("Encargos: al llegar se cobra, se quita la marca y el aliado contesta y ofrece la siguiente",
		Encargos.estado(String(f0.id)) == "ok" and SaveData.coins == era_monedas + int(f0.monedas) and game.waypoint.target == null
		and not game.encargos._obj.has(String(f0.id)) and TelefonoApps.sin_leer("sebas") > antes_leer and String(h.resp[0][1]) == "@si:" + String(f1.id),
		"monedas %d → %d, estado %s" % [era_monedas, SaveData.coins, Encargos.estado(String(f0.id))])
	game.in_menu = true
	Encargos.pon_estado(String(f1.id), "si")
	game.waypoint.set_target(sitio)
	game.waypoint.fijo = true
	game.encargos._repaso = 0.0
	game.encargos._process(0.016)
	check("Encargos: fuera de la partida no hay tesoros en el mundo ni flecha de misión", game.encargos._obj.is_empty() and game.waypoint.target == null)
	game.in_menu = era_menu
	game.rpg = era_rpg
	game.waypoint.clear()
	game.player.global_position = era_pos
	game.player.velocity = era_vel
	SaveData.coins = era_monedas
	SaveData.progress = era_prog
	SaveData.movil = era_movil
	game.encargos._repaso = 0.0
	game.encargos._process(0.016)
	game.waypoint.clear()

func t_gesture_layout() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	var problems := []
	var old_scale := Settings.control_scale
	for combo in [[Vector2(1280, 720), 1.0], [Vector2(1560, 720), 1.0], [Vector2(1440, 720), 1.25], [Vector2(1560, 720), 1.4]]:
		var sz: Vector2 = combo[0]
		Settings.control_scale = combo[1]
		touch.size = sz
		var s := touch._s()
		var items := []          # [nombre, centro, radio]
		items.append(["joy", touch._joy_idle(), TouchControls.JOY_R * s])
		items.append(["giro", touch._rot_center(), touch._rot_radius()])
		items.append(["salto", touch._jump_center(), touch._jump_radius()])
		items.append(["agarrar", touch._grab_center(), TouchControls.PARK_R * s * TouchControls.AGARRA])
		items.append(["multi", touch.multi_center(), TouchControls.MULTI_R * s])
		items.append(["unpie", touch.one_foot_center(), TouchControls.FLIP_R * s])
		items.append(["cambiar", touch.flip_swap_center(), TouchControls.SWAP_R * s])
		for i in TouchControls.FLIP_SET:
			items.append(["truco%d" % i, touch.flip_button_center(i), TouchControls.FLIP_R * s])
		touch.menu_open = true                 # el menú desplegado tampoco puede pisar nada
		items.append(["menu", touch.menu_toggle_center(), TouchControls.MENU_R * s])
		for i in TouchControls.MENU_BTNS.size():
			items.append(["menu%d" % i, touch.menu_button_center(i), TouchControls.MENU_R * s])
		for i in TouchControls.TOP_BTNS.size():
			items.append(["top%d" % i, touch.top_button_center(i), TouchControls.TOP_R * s])
		for a in items:
			var c: Vector2 = a[1]
			if c.x - a[2] < -2 or c.y - a[2] < -2 or c.x + a[2] > sz.x + 2 or c.y + a[2] > sz.y + 2:
				problems.append("%s fuera en %s" % [a[0], sz])
		for i in items.size():
			for j in range(i + 1, items.size()):
				if (items[i][1] as Vector2).distance_to(items[j][1]) < float(items[i][2]) + float(items[j][2]):
					problems.append("%s/%s se solapan en %s" % [items[i][0], items[j][0], sz])
		if touch.menu_button_at(touch.menu_toggle_center()) != TouchControls.MENU_TOGGLE:
			problems.append("MENÚ no responde")
		for i in TouchControls.MENU_BTNS.size():
			if touch.menu_button_at(touch.menu_button_center(i)) != i:
				problems.append("menú %d no responde" % i)
		touch.menu_open = false
		if touch.top_button_at(touch.multi_center()) != TouchControls.TOP_BTNS.size():
			problems.append("MULTI no responde")
	Settings.control_scale = old_scale
	touch.size = Vector2(1280, 720)
	check("Modo gestos: diseño de referencia sin solapes ni botones fuera (16:9, iPhone y controles grandes)", problems.is_empty(), str(problems))
	# Botón de las dos flechas: cambia los 5 trucos por otros 5 y vuelve al principio
	touch.flip_page = 0
	var seen := {}
	var small := TouchControls.SWAP_R < TouchControls.FLIP_R * 0.7
	for pg in touch.flip_pages():
		for i in TouchControls.FLIP_BTNS.size():
			if touch.flip_shown(i) and touch.flip_button_at(touch.flip_button_center(i)) == i:
				seen[i] = true
		var e := InputEventScreenTouch.new(); e.index = 9; e.position = touch.flip_swap_center(); e.pressed = true
		touch._on_touch(e); e.pressed = false; touch._on_touch(e)
	check("Botón de cambiar (pequeño): recorre los %d trucos de 5 en 5 y vuelve al principio" % TouchControls.FLIP_BTNS.size(),
		small and seen.size() == TouchControls.FLIP_BTNS.size() and touch.flip_page == 0, "%d vistos, juego %d" % [seen.size(), touch.flip_page])
	touch.air_mode = false
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## Joystick GIRO en dos zonas (modo gestos): inclinarlo poco gira sin frenar el mortal; deslizarlo
## a fondo es el modo TIRABUZÓN: el mortal va más despacio y el tirabuzón mucho más rápido.
func t_twist_zones() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	var res := {}
	for z in [0.0, 0.5, 1.0]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		player.global_position.y = 9.0
		player.velocity = Vector3(0, 6, 0)
		player._enter_air("stand")
		var st := {"pr": [], "tr": []}
		await run(func(i, f):
			i.flip_press = -2 if f == 1 else 99
			i.flip_held = true
			i.twist = z if (f > 8 and f < 40) else 0.0
			i.twist_held = i.twist != 0.0
			if f > 16 and f < 36:
				st.pr.append(absf(player.tricks.rate.pitch))
				st.tr.append(absf(player.tricks.rate.twist)), 40)
		var avg := func(a: Array) -> float:
			var t := 0.0
			for v in a: t += v
			return t / maxf(a.size(), 1.0)
		res[z] = [avg.call(st.pr), avg.call(st.tr)]
	var info := "mortal %.1f / %.1f / %.1f rad/s · tirabuzón %.1f / %.1f rad/s" % [res[0.0][0], res[0.5][0], res[1.0][0], res[0.5][1], res[1.0][1]]
	check("GIRO poco inclinado: gira sin frenar el mortal (%s)" % info, res[0.5][0] >= res[0.0][0] * 0.85 and res[0.5][1] > 5.0, "")
	check("GIRO a fondo = modo TIRABUZÓN: mortal más lento y tirabuzón más rápido, sin pasar de lo humano (%s)" % info,
		res[1.0][0] <= res[0.0][0] * 0.7 and res[1.0][1] > res[0.5][1] * 1.15 and res[1.0][1] < 25.0, "")
	# Se deja caer al suelo antes de la siguiente prueba
	await run(func(i, f): i.flip_held = false, 200, func(): return player.state == PlayerController.State.GROUND)
	# Zona GIRO en un doble: tirabuzón completo en el 1.er mortal y el 2.º sin giro
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	player.global_position.y = 9.0
	player.velocity = Vector3(0, 6, 0)
	player._enter_air("stand")
	var d := {"twisting": true, "tw_at_2nd": -1.0, "maxp": 0.0}
	await run(func(i, f):
		i.flip_press = -2 if f == 1 else 99
		d.maxp = maxf(d.maxp, absf(player.tricks.total_pitch))
		i.flip_held = d.maxp < TAU * 1.55 and player.state == PlayerController.State.AIR
		if d.twisting and absf(player.tricks.total_twist) > TAU - 1.0:
			d.twisting = false
		i.twist = 0.68 if (f > 6 and d.twisting) else 0.0
		i.twist_held = i.twist != 0.0
		if d.tw_at_2nd < 0.0 and absf(player.tricks.total_pitch) > TAU:
			d.tw_at_2nd = absf(player.tricks.total_twist), 300,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	var clean: bool = landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]
	check("Zona GIRO: doble mortal con el tirabuzón en el 1.º y el 2.º sin giro = Full In (%s, giro %d° al empezar el 2.º)" % [moves, rad_to_deg(d.tw_at_2nd)],
		"Full In" in moves and clean, "%s %s" % [moves, landings.map(func(l): return l.quality)])
	Settings.trick_controls = old_mode


## Chutada: entra en diagonal con un paso y la pierna muy atrás; el joystick la desplaza y la segunda pulsación la hace doble
func t_chutada_diagonal() -> void:
	var rig: BodyRig = game.rig
	var av := []
	for caso in ["quieta", "palo", "doble"]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var st := {"giro": 0.0, "atras": 9.0, "brazos": -9.0, "vueltas": 0.0, "z0": player.global_position.z, "z": 0.0, "quieta": 0}
		landings.clear()
		await run(func(i, u):
			i.move = Vector2(0, 0.5) if caso == "palo" else Vector2.ZERO
			if u == 2 or (caso == "doble" and u == 14):
				i.pattern = {"id": "chutada", "ok": true, "kind": "pattern", "side": 1}
			if player.state == PlayerController.State.SKILL:
				st.giro = maxf(st.giro, absf(wrapf(rig._tilt.get_euler().y, -PI, PI)))
				st.atras = minf(st.atras, (rig.pose.hip_r as Vector3).x + rig._echado(rig._tilt) * -1.0)
			if player.state == PlayerController.State.AIR:
				st.vueltas = maxf(st.vueltas, absf(player.tricks.total.pitch) / TAU)
				if player.tricks.air_time < 0.15: st.brazos = maxf(st.brazos, minf((rig.pose.shoulder_l as Vector3).x, (rig.pose.shoulder_r as Vector3).x)),
			260, func(): return not landings.is_empty())
		av.append(absf(player.global_position.z - st.z0))
		var limpia: bool = not landings.is_empty() and landings[-1].quality in ["perfect", "clean"]
		check("Chutada %s: entra en diagonal, con la pierna atrás desde la cadera y los brazos arriba" % caso, st.giro > 0.65 and st.atras < -1.1 and st.brazos > 1.8, str(st))
		check("  %s y cae limpia" % ("dos vueltas" if caso == "doble" else "una vuelta"), limpia and absf(st.vueltas - (2.0 if caso == "doble" else 1.0)) < 0.15, "%s %s" % [st, landings.map(func(l): return l.quality)])
	check("  sin joystick casi no se mueve y con él avanza", av[0] < 0.5 and av[1] > av[0] + 0.8, str(av))

## Chutada en carrera de un murete a otro (como el vídeo de referencia): despega del borde con la
## patada, gira 45° la cintura justo al despegar, hace el mortal atrás avanzando y cae clavada encima
## del murete de enfrente. Con medio giro del GIRO es un cheat gainer.
func t_chutada_walls() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var boxes := []
	for b in [[Vector3(-35, 0.45, 31), Vector3(1.0, 0.9, 8)], [Vector3(-35, 0.45, 24.4), Vector3(3.0, 0.9, 0.45)]]:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = b[1]
		col.shape = bs
		body.add_child(col)
		body.position = b[0]
		game.add_child(body)
		boxes.append(body)
	await frames(2)
	for cs in ["muro", "cheat"]:
		await place(Vector3(-35, 1.0, 34.5), Vector3.FORWARD)
		moves.clear(); landings.clear()
		touch.air_mode = false
		var e := InputEventScreenTouch.new(); e.index = 1; e.position = touch._joy_idle(); e.pressed = true
		touch._on_touch(e)
		var dd := InputEventScreenDrag.new(); dd.index = 1; dd.position = touch._joy_idle() + Vector2(0, -120); touch._on_drag(dd)
		var st := {"tapped": false, "tw20": -1.0, "giro": 0, "land": Vector3.ZERO, "hv": 99.0}
		var tg := InputEventScreenTouch.new(); tg.index = 12
		var sal := InputEventScreenTouch.new(); sal.index = 3
		for k in 400:
			await get_tree().physics_frame
			if not st.tapped and player.global_position.z < 28.4:
				var t := InputEventScreenTouch.new(); t.index = 2; touch.flip_page = 1; t.position = touch.flip_button_center(5); t.pressed = true
				touch._on_touch(t); t.pressed = false; touch._on_touch(t)
				e.pressed = false; touch._on_touch(e)
				st.tapped = true
				if cs == "muro":                       # hacia el otro murete, solo con SALTO
					sal.position = touch._jump_center(); sal.pressed = true; touch._on_touch(sal)
			if player.state == PlayerController.State.AIR and st.tw20 < 0.0 and player.tricks.air_time >= 0.2:
				st.tw20 = absf(player.tricks.total_twist)
			if cs == "cheat" and player.state == PlayerController.State.AIR:
				# Medio giro más con el GIRO (zona suave) a mitad del mortal
				if st.giro == 0 and player.tricks.air_time > 0.22:
					touch.air_mode = true
					var rc := touch._rot_center()
					tg.position = rc; tg.pressed = true; touch._on_touch(tg)
					var td := InputEventScreenDrag.new(); td.index = 12; td.position = rc + Vector2(45, 0); touch._on_drag(td)
					st.giro = 1
				elif st.giro == 1 and absf(player.tricks.total_twist) > PI * 0.7:
					tg.pressed = false; touch._on_touch(tg); touch.air_mode = false; st.giro = 2
			if st.tapped and k > 20 and player.state == PlayerController.State.GROUND and not moves.is_empty():
				await frames(3)
				st.land = player.global_position
				st.hv = player.horizontal_velocity().length()
				break
		if sal.pressed:
			sal.pressed = false; touch._on_touch(sal)
			await frames(40)                           # el salto de soltar SALTO es de este caso: que no se cuele en el siguiente
		if st.giro == 1:
			tg.pressed = false; touch._on_touch(tg)
		touch.air_mode = false
		var clean: bool = landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]
		if cs == "muro":
			var on_wall: bool = st.land.y > 0.8 and absf(st.land.z - 24.4) < 0.3
			check("Chutada en carrera de muro a muro: cae clavada encima del murete (%s, %.2f m de alto, %.1f m/s)" % [moves, st.land.y, st.hv],
				"Chutada" in moves and on_wall and clean and st.hv < 1.5, "%s %s %s" % [moves, landings.map(func(l): return l.quality), st.land])
			check("Chutada: gira 45° la cintura justo al despegar (%d° a los 0,2 s)" % rad_to_deg(st.tw20), absf(st.tw20 - PI / 4.0) < 0.1, str(st.tw20))
		else:
			check("Chutada + medio giro (GIRO) = Cheat Gainer (%s)" % [moves], "Cheat Gainer" in moves and clean, "%s %s" % [moves, landings.map(func(l): return l.quality)])
	for b in boxes:
		b.queue_free()
	await frames(2)
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## Dobles con los botones: cada pulsación más en el aire (en cualquier momento) = una vuelta más
## y sigue agrupado; mantener el botón = agrupado todo el rato que permita la altura.
func t_double_presses() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var press := func(i: int, down: bool) -> void:
		var e := InputEventScreenTouch.new(); e.index = 11; e.position = touch.flip_button_center(i); e.pressed = down
		touch._on_touch(e)
	var hold_jump := func(t: float) -> void:
		var e := InputEventScreenTouch.new(); e.index = 14; e.position = touch._jump_center(); e.pressed = true
		touch._on_touch(e); touch._time += t
		e.pressed = false; touch._on_touch(e)
	# Mantener desde el suelo: las vueltas que quepan a un ritmo que se aprecia (una); desde una
	# altura, más (doble)
	var expect := {"dos_rapido": "Double Backflip", "dos_tarde": "Double Backflip", "mantener": "Backflip",
		"mantener_alto": "Double Backflip", "mantener_soltar_pronto": "Backflip", "mantener_alto_soltar": "Backflip"}
	var label := {"dos_rapido": "dos pulsaciones seguidas desde 4 m", "dos_tarde": "la 2.ª pasada media vuelta desde 4 m",
		"mantener": "botón mantenido desde el suelo", "mantener_alto": "botón mantenido desde 4 m",
		"mantener_soltar_pronto": "mantener y soltar pronto",
		"mantener_alto_soltar": "mantenido desde 4 m y soltado tras la 1.ª vuelta"}
	for cs in expect.keys():
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		if String(cs).begins_with("mantener_alto") or cs in ["dos_rapido", "dos_tarde"]:   # (dobles: desde 4 m)
			player.global_position.y = 4.0               # (con gravedad real, ~1,5 s de vuelo: cabe un doble)
			player.velocity = Vector3(0, 4.5, 0)
			player._enter_air("stand")
		else:
			hold_jump.call(0.3)
		var st := {"stage": 0, "maxp": 0.0, "rel_k": -1, "tuck_after": 1.0}
		for k in 300:
			await get_tree().physics_frame
			st.maxp = maxf(st.maxp, absf(player.tricks.total_pitch))
			var at: float = player.tricks.air_time
			if st.stage == 0 and player.state == PlayerController.State.AIR:
				press.call(0, true)
				if not String(cs).begins_with("mantener"): press.call(0, false)
				st.stage = 1
			elif st.stage == 1:
				if cs == "dos_rapido" and at > 0.08:
					press.call(0, true); press.call(0, false); st.stage = 2
				elif cs == "dos_tarde" and absf(player.tricks.total_pitch) > PI:
					press.call(0, true); press.call(0, false); st.stage = 2
				elif cs == "mantener_soltar_pronto" and at > 0.15:
					press.call(0, false); st.stage = 2
				elif cs == "mantener_alto_soltar" and absf(player.tricks.total_pitch) > TAU * 0.8:
					press.call(0, false); st.stage = 2; st.rel_k = k
			if st.rel_k >= 0 and k == st.rel_k + 9:
				st.tuck_after = player.tricks.tuck_amount
			if player.state == PlayerController.State.GROUND and k > 10:
				break
		press.call(0, false)
		var clean: bool = landings.size() > 0 and landings[-1].quality in ["perfect", "clean"]
		var ok_cs: bool = expect[cs] in moves and clean
		if cs == "mantener_alto_soltar":
			ok_cs = ok_cs and not ("Double Backflip" in moves) and st.tuck_after < 0.45   # se abre al soltar
		check("Botón ATRÁS, %s = %s (%d°)" % [label[cs], expect[cs], rad_to_deg(st.maxp)], ok_cs,
			"%s %s agrupado tras soltar %.2f" % [moves, landings.map(func(l): return l.quality), st.tuck_after])
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## Modo gestos: los movimientos de parkour se dibujan en el joystick dorado (SALTO); el joystick
## de movimiento solo mueve.
func t_parkour_move_stick() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var r := TouchControls.JOY_R * 0.8 * touch._s()
	var base := Vector2(230, 520)
	# El joystick de movimiento solo mueve: aunque se dibuje la U, no hace parkour
	await place(Vector3(0, 0.1, 20), Vector3.FORWARD)
	moves.clear()
	var e := InputEventScreenTouch.new(); e.index = 7; e.position = base; e.pressed = true
	touch._on_touch(e)
	for q in GestureRecognizer.resample(GestureRecognizer.preview_points("vault"), 30):
		var dd := InputEventScreenDrag.new(); dd.index = 7; dd.position = base + Vector2(q.x, -q.y) * r * 0.9; touch._on_drag(dd)
	await frames(20)
	e.pressed = false; touch._on_touch(e)
	await frames(10)
	check("Joystick de movimiento: solo mueve (dibujar no hace parkour)", not moves.any(func(m): return "Vault" in String(m)), str(moves))
	# Correr hacia el muro con el izquierdo y dibujar la U en el dorado = vault
	await place(Vector3(0, 0.1, 2), Vector3.FORWARD)
	moves.clear()
	e.position = base; e.pressed = true
	touch._on_touch(e)
	var up := InputEventScreenDrag.new(); up.index = 7; up.position = base + Vector2(0, -0.95) * r; touch._on_drag(up)
	var st := {"drawn": false}
	for k in 240:
		await get_tree().physics_frame
		var ob := player.sensor.probe_vault(player.global_position, Vector3.FORWARD, 8.0, player.t.vault_max_height, player.t.vault_min_height)
		if not st.drawn and not ob.is_empty() and float(ob.dist) < 1.4:      # cerca: desde más lejos, SALTO es caer encima
			st.drawn = true
			await _draw_on(touch, 16, _gpts("vault", touch._jump_center(), touch._jump_radius() * 0.9))
		if st.drawn and moves.any(func(m): return "Vault" in String(m) or "Kong" in String(m)):
			break
	e.pressed = false; touch._on_touch(e)
	# Sin gestos: tocar o arrastrar SALTO delante del muro, corriendo, lo supera (vault / kong)
	check("SALTO delante del muro, corriendo con el izquierdo = lo supera (%s)" % str(moves), moves.any(func(m): return "Vault" in String(m) or "Kong" in String(m)), str(moves))
	Settings.trick_controls = old_mode
	game.router.scripted = _drive

## Gestos de vault del joystick dorado: cada uno hace su técnica (M = kong, tres picos =
## doble kong, ✓ = kash, V y bajada = thief, de arriba abajo rodeando = turn vault).
func t_vault_gestures() -> void:
	var cases := [
		["kong", Vector3(0, 0.1, -8), true, -11.6, ["Kong Vault"]],
		["double_kong", Vector3(0, 0.1, -8), true, -11.6, ["Double Kong"]],
		["kash", Vector3(0, 0.1, -8), true, -11.6, ["Kash Vault"]],
		["thief", Vector3(0, 0.1, 2), false, -3.6, ["Thief Vault"]],
		["turn", Vector3(0, 0.1, 2), false, -3.6, ["Turn Vault"]],
		["reverse", Vector3(0, 0.1, 2), false, -3.6, ["Reverse Vault"]],
		["speed", Vector3(0, 0.1, 2), false, -3.6, ["Speed Vault"]],
	]
	for c in cases:
		await place(c[1], Vector3.FORWARD)
		moves.clear()
		var st := {"sent": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0 if c[2] else 0.8); i.sprint = c[2]
			if not st.sent and player.global_position.z <= c[3]:
				i.pattern = {"id": c[0], "ok": true, "kind": "parkour", "side": 1, "name": c[0]}
				st.sent = true, 220,
			func(): return st.sent and _f > 20 and player.state == PlayerController.State.GROUND and not moves.is_empty())
		check("Gesto %s = %s (%s)" % [c[0], c[4][0], str(moves)], moves.any(func(m): return m in c[4]), str(moves))


## Reconocimiento de los gestos de parkour del joystick dorado con trazos de dedo reales:
## tamaño variable y temblor.
func t_parkour_gesture_shapes() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var ids := ["vault", "kong", "double_kong", "kash", "thief", "turn", "speed", "reverse", "wall_run", "climb", "wall_climb", "cat_leap"]
	for id in ids:
		var ok := 0
		var wrong := {}
		for trial in 30:
			var sx := rng.randf_range(0.75, 1.1); var sy := rng.randf_range(0.75, 1.1)
			var pts := PackedVector2Array()
			for q in GestureRecognizer.resample(GestureRecognizer.preview_points(id), rng.randi_range(25, 50)):
				pts.append(Vector2(300, 400) + Vector2(q.x * sx, -q.y * sy) * 90 + Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7)))
			var ctx := {"obstacle": true, "wall_front": false, "wall_any": false, "ledge": false, "roll": true}
			if id in ["wall_climb", "climb", "cat_leap"]: ctx = {"obstacle": false, "wall_front": true, "wall_any": true, "ledge": true, "roll": true}
			elif id == "wall_run": ctx = {"obstacle": false, "wall_front": false, "wall_any": true, "ledge": false, "roll": true}
			var res := GestureRecognizer.recognize_salto(pts, 95.0, {"ctx": ctx, "prefer_templates": true})
			var g := String(res.get("id", "")) if res.get("ok", false) else "x" + String(res.get("id", ""))
			if g == id: ok += 1
			else: wrong[g] = int(wrong.get(g, 0)) + 1
		check("Gesto de parkour %s: reconocido con trazos de dedo reales (%d/30)" % [id, ok], ok >= 28, str(wrong))


## SALTO + joystick adelante: parado = salto de precisión (pies juntos, recepción clavada);
## en carrera = salto de longitud. Los dos detectan el borde al que llegan y caen en él.
## Móvil lento: la calidad que elige el jugador no se baja sola (antes bajaba a Baja y recortaba la
## distancia de dibujado: se veían edificios y rocas a medias). Solo se ajusta un poco la resolución.
func t_auto_quality_mobile() -> void:
	var pre0 := Settings.graphics_preset
	var mob0: int = Settings._mobile
	Settings._mobile = 1
	Settings.graphics_preset = 2
	game.apply_graphics()
	game._res_play_t = 0.0
	for k in 20:                       # 4 s a 5 FPS: aún cargando, no baja
		game._tick_resolution(0.2)
	var early := Settings.graphics_preset
	for k in 120:                      # 24 s más a 5 FPS
		game._tick_resolution(0.2)
	check("Móvil a 5 FPS en Alta: la calidad elegida NO se baja sola (al principio %d, al final %d, sombras %s)" % [early, Settings.graphics_preset, str(game.sun.shadow_enabled)],
		early == 2 and Settings.graphics_preset == 2 and game.sun.shadow_enabled and game._emergency == 0, "")
	# Gama media-alta a 45 FPS en Alta: baja resolución buscando 60 y, si no llega, se fija en 30
	# FPS estables (recupera la resolución y apaga el desenfoque); la calidad no baja
	Settings.graphics_preset = 2
	game.apply_graphics()
	var top: float = game.res_top()
	var ws := DisplayServer.window_get_size()
	game._res_play_t = 0.0
	game._fps_avg = 45.0
	var min_scale := 9.0
	for k in 1800:                     # 40 s a 45 FPS
		game._tick_resolution(1.0 / 45.0)
		min_scale = minf(min_scale, get_viewport().scaling_3d_scale)
	check("Móvil a 45 FPS en Alta: baja resolución (%.2f → %.2f) y se fija en 30 FPS estables (%d), sin bajar la calidad (%d)" % [top, min_scale, Settings.fps_target, Settings.graphics_preset],
		min_scale < top - 0.05 and Settings.fps_target == 30 and Engine.max_fps == 30 and Settings.graphics_preset == 2 and absf(get_viewport().scaling_3d_scale - top) < 0.01, "ventana %s" % str(ws))
	check("Móvil en Alta: límite de píxeles por pantalla (%.2f MP a escala %.2f)" % [ws.x * ws.y * top * top / 1000000.0, top],
		ws.x * ws.y * top * top <= 1.5e6 * 1.01 or absf(top - 1.0) < 0.001, "")
	Settings._mobile = mob0
	Settings.graphics_preset = pre0
	Settings.save_settings()
	game._emergency = 0
	game.apply_graphics()

## KONG PRECISIÓN: kong por encima de una caja de 1 m y caer clavado encima de un muro fino
## (30 cm) a la misma altura al otro lado: con huecos de 1,5 a 3,5 m, con botones y en automático.
## A 4 m no llega: kong normal al suelo.
func t_kong_precision() -> void:
	var Y := 60.0
	var made := []
	var floor_b := StaticBody3D.new()
	var fc := CollisionShape3D.new(); var fs := BoxShape3D.new(); fs.size = Vector3(12, 1, 60); fc.shape = fs
	floor_b.add_child(fc); floor_b.position = Vector3(0, Y - 0.5, 80); game.add_child(floor_b)
	var keep_auto := Settings.parkour_auto
	var res := []
	var ok := true
	for cs in [[1.5, false], [2.5, true], [3.5, false], [3.5, true], [4.0, false]]:
		var gap: float = cs[0]
		Settings.parkour_auto = cs[1]
		var bodies := []
		for bx in [[Vector3(0, Y + 0.5, 85), Vector3(1.4, 1, 1.2)], [Vector3(0, Y + 0.5, 84.4 - gap - 0.15), Vector3(2.0, 1, 0.3)]]:
			var body := StaticBody3D.new()
			var col := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = bx[1]; col.shape = bs
			body.add_child(col); body.position = bx[0]; game.add_child(body); bodies.append(body)
		await frames(2)
		moves.clear()
		await place(Vector3(0, Y + 0.1, 97), Vector3.FORWARD)
		var kg := {"j": false, "out": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			kg.j = kg.j or player.state == PlayerController.State.VAULT
			i.kong_hold = f > 8 and not kg.j                   # el kong, manteniendo SALTO
			i.jump_held = i.kong_hold
			if kg.j and player.state == PlayerController.State.AIR and moves.size() > 0: kg.out = true
			if kg.out and player.state != PlayerController.State.AIR: i.move = Vector2.ZERO, 500,
			func(): return kg.out and player.state != PlayerController.State.AIR and player.state_time > 0.3)
		var p := player.global_position
		var on_top := p.y > Y + 0.9 and absf(p.z - (84.4 - gap - 0.15)) < 0.4
		var want := gap <= KONG_PREC_TEST_MAX
		ok = ok and on_top == want and moves.size() > 0 and String(moves[0]).ends_with("Vault")
		res.append("%.1f m%s: %s" % [gap, " auto" if cs[1] else "", "encima" if on_top else "suelo"])
		for b in bodies: b.free()
	Settings.parkour_auto = keep_auto
	floor_b.free()
	check("Kong precisión: cae encima de un muro de 30 cm a 1,5-3,5 m; a 4 m, kong normal (%s)" % ", ".join(res), ok, "")

const KONG_PREC_TEST_MAX := 3.6

func t_precision_long_jump() -> void:
	var boxes := []
	for b in [[Vector3(30, 0.5, 20), Vector3(3, 1, 10)], [Vector3(30, 0.5, 7.2), Vector3(3, 1, 10)]]:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = b[1]
		col.shape = bs
		body.add_child(col)
		body.position = b[0]
		game.add_child(body)
		boxes.append(body)
	await frames(2)
	# En carrera por el primer muro (borde en z = 15) hacia el segundo (borde en z = 10.5)
	await place(Vector3(30, 1.1, 24.5), Vector3.FORWARD)
	var st := {"p": false, "kind": ""}
	await run(func(i, f):
		i.move = Vector2(0, 1.0); i.sprint = true
		if not st.p and player.global_position.z <= 16.4:
			i.jump_pressed = true
			st.p = true
		if player.state == PlayerController.State.AIR and st.kind == "":
			st.kind = player.air_kind
		if st.p and player.state == PlayerController.State.AIR:
			i.move = Vector2(0, 0.0), 300,
		func(): return st.kind != "" and player.state != PlayerController.State.AIR)
	await frames(10)
	check("En carrera, SALTO + adelante = salto de longitud (%s)" % st.kind, st.kind == "long" and "Long Jump" in moves, str(moves))
	check("Salto de longitud: cae en el borde del otro muro y clava (%s, %.1f m/s)" % [str(player.global_position.snapped(Vector3.ONE * 0.01)), player.speed()],
		player.global_position.y > 0.9 and player.global_position.z < 12.3 and player.global_position.z > 11.1 and player.speed() < 2.0, "")
	# Parado en llano: SALTO + adelante sin nada delante = precisión de ~1,8 m
	await place(Vector3(0, 0.1, 20), Vector3.FORWARD)
	moves.clear()
	var z0 := player.global_position.z
	var sp := {"j": false, "kind": ""}
	await run(func(i, f):
		i.move = Vector2(0, 0.6)
		i.jump_pressed = not sp.j and f == 2
		sp.j = sp.j or i.jump_pressed
		if player.state == PlayerController.State.AIR and sp.kind == "":
			sp.kind = player.air_kind, 200,
		func(): return sp.kind != "" and player.state != PlayerController.State.AIR)
	var dz := z0 - player.global_position.z
	check("Parado, SALTO + adelante = salto de precisión (%s, %.1f m) y clava la recepción" % [sp.kind, dz], sp.kind == "precision" and dz > 2.4 and dz < 3.9 and player.speed() < 1.5, str(moves))
	for b in boxes:
		b.queue_free()


## Rondada (o flic-flac) dibujada en el morado durante un mortal: sale al tocar el suelo, y un
## botón de mortal durante ella la enlaza (frontflip › rondada › backflip).
func t_air_giro_queue() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var tap := func(pos: Vector2, idx: int) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var hj := InputEventScreenTouch.new(); hj.index = 14; hj.position = touch._jump_center(); hj.pressed = true
	touch._on_touch(hj); touch._time += 0.3
	hj.pressed = false; touch._on_touch(hj)
	var st := {"stage": 0}
	for k in 420:
		await get_tree().physics_frame
		if st.stage == 0 and player.state == PlayerController.State.AIR:
			tap.call(touch.flip_button_center(1), 11); st.stage = 1               # ADELANTE
		elif st.stage == 1 and player.tricks.air_time > 0.25:
			touch.air_mode = true                                                    # botón RONDADA pulsado en el aire
			touch._ground_move("roundoff")
			st.stage = 2
		elif st.stage == 2 and player.state == PlayerController.State.SKILL and player.skill.get("id", "") == "roundoff":
			touch.air_mode = false
			tap.call(touch.flip_button_center(0), 11); st.stage = 3                # ATRÁS durante la rondada
		if st.stage == 3 and moves.count("Backflip") + moves.count("Round-off Rebound") > 0 and player.state == PlayerController.State.GROUND:
			break
	touch.air_mode = false
	check("Frontflip › botón RONDADA en el aire (sale al tocar el suelo) › backflip (%s)" % str(moves),
		moves.find("Frontflip") >= 0 and moves.find("Round-off") > moves.find("Frontflip") and moves.find("Backflip") > moves.find("Round-off"), str(moves))
	Settings.trick_controls = old_mode
	game.router.scripted = _drive


## En el aire: rondada y flic-flac dibujados seguidos (trazos algo torcidos y curvos, como con el
## pulgar) salen los dos al caer, en orden, y el mortal no gira por los trazos verticales.
func t_air_giro_double() -> void:
	var touch: TouchControls = game.ui.touch
	var rr := touch._rot_radius()
	# Reconocimiento: trazos inclinados hasta 35° y curvados
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var ok := 0
	for k in 40:
		var up := k % 2 == 0
		var tilt := deg_to_rad(rng.randf_range(-35.0, 35.0))
		var bend := rng.randf_range(-0.25, 0.25)
		var L := rr * rng.randf_range(0.6, 1.1)
		var pts: Array = []
		for q in 12:
			var u := q / 11.0
			var y := (-1.0 if up else 1.0) * L * u
			var x := bend * L * sin(u * PI)
			pts.append(Vector2(x, y).rotated(tilt) + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)))
		var g := TouchControls.air_giro(pts, rr)
		if String(g.get("id", "")) == ("rondada" if up else "flicflac"):
			ok += 1
	check("Aire: trazos morados verticales torcidos/curvos reconocidos (%d/40)" % ok, ok >= 38, "")
	# En juego: frontflip, rondada y flic-flac dibujados en el aire → al caer, rondada › flic-flac
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var tap := func(pos: Vector2, idx: int) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	var stroke := func(v: Vector2) -> void:
		var rc := touch._rot_center()
		var te := InputEventScreenTouch.new(); te.index = 12; te.position = rc - v * 0.5; te.pressed = true
		touch._on_touch(te)
		for q in 7:
			var td := InputEventScreenDrag.new(); td.index = 12
			td.position = rc - v * 0.5 + v * (q / 6.0) + Vector2(sin(q / 6.0 * PI) * 12.0, 0)
			touch._on_drag(td)
		te.position = rc + v * 0.5; te.pressed = false; touch._on_touch(te)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var hj := InputEventScreenTouch.new(); hj.index = 14; hj.position = touch._jump_center(); hj.pressed = true
	touch._on_touch(hj); touch._time += 0.3
	hj.pressed = false; touch._on_touch(hj)
	var st := {"stage": 0, "twist": 0.0}
	for k in 300:
		await get_tree().physics_frame
		if player.state == PlayerController.State.AIR:
			st.twist = maxf(st.twist, absf(player.tricks.total_twist))
		if st.stage == 0 and player.state == PlayerController.State.AIR:
			tap.call(touch.flip_button_center(1), 11); st.stage = 1                # ADELANTE
		elif st.stage == 1 and player.tricks.air_time > 0.2:
			touch.air_mode = true
			stroke.call(Vector2(30, -110))                                           # arriba (algo torcido) = rondada
			st.stage = 2
		elif st.stage == 2 and player.tricks.air_time > 0.35:
			stroke.call(Vector2(-25, 105))                                           # abajo = flic-flac
			st.stage = 3
		elif st.stage == 3 and player.state != PlayerController.State.AIR:
			touch.air_mode = false
			st.stage = 4
		if st.stage == 4 and player.state == PlayerController.State.GROUND and player.state_time > 0.8:
			break
	touch.air_mode = false
	# Modo gestos: el morado solo hace tirabuzones; rondada y flic-flac van en sus botones
	check("Modo gestos: trazos verticales del morado en el aire no piden rondada ni flic-flac (%s)" % str(moves),
		moves.find("Frontflip") >= 0 and not ("Round-off" in moves) and not ("Back Handspring" in moves), str(moves))
	check("Aire: los trazos verticales no hacen girar el mortal (giro %.2f rad)" % st.twist, st.twist < 0.5, "")
	Settings.trick_controls = old_mode
	game.router.scripted = _drive

## Cadena a un pie con los botones táctiles reales: SALTO, ATRÁS, 1 PIE una vez y ATRÁS justo
## antes de cada caída. Cada mortal cae a un pie (alternando) y enlaza el siguiente.
## UN PIE pulsado en mitad del mortal: la pierna amortigua, el otro pie no baja hasta 1 s, y dentro de ese segundo se encadena.
func t_un_pie_segundo() -> void:
	var rig: BodyRig = game.rig
	for espera in [99.0, 0.8]:
		player.one_foot_q = false
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		var st := {"pie": false, "t": 0.0, "baja": 0.0, "rod": 0.0, "libre": 9.0, "otro": false, "vuelos": 0, "aire": false, "apoya": 0.0}
		await run(func(i, f):
			if f == 4: i.flip_press = -2
			var en: bool = player.state == PlayerController.State.AIR and player.tricks.active
			if en and not st.aire: st.vuelos += 1
			st.aire = en
			if en and st.vuelos == 1 and not st.pie and player.tricks.air_time > 0.3:
				st.pie = true; i.one_foot = true
			if player.state == PlayerController.State.SKILL and st.vuelos == 1:
				st.t += 1.0 / 60.0
				var de := "l" if int(player.skill.get("side", 1)) > 0 else "r"
				var li := "r" if de == "l" else "l"
				st.rod = maxf(st.rod, -(rig.pose["knee_" + de] as Vector3).x)
				var alto: float = ((rig.joints["knee_" + li] as Node3D).global_transform * Vector3(0, -0.42, 0)).y - ((rig.joints["knee_" + de] as Node3D).global_transform * Vector3(0, -0.42, 0)).y
				if st.t > 0.1 and st.t < 0.95: st.libre = minf(st.libre, alto)
				if st.t >= espera and not st.otro:
					st.otro = true; i.flip_press = -2, 260,
			func(): return _f > 30 and player.state == PlayerController.State.GROUND and (st.vuelos >= 2 or espera > 2.0))
		if espera > 2.0:
			check("UN PIE en pleno mortal: amortigua con una pierna y el otro pie tarda 1 s en bajar", st.t > 1.0 and st.t < 1.3 and st.rod > 0.9 and st.libre > 0.06 and not player.one_foot_q, str(st))
		else:
			check("UN PIE: a los 0,8 s aún encadena otro mortal a un pie", st.vuelos == 2 and moves.count("One-Foot Landing") >= 1 and player.tricks != null and moves.count("Backflip") + moves.count("Gainer") >= 2, "%s %s" % [st, moves])
	player.one_foot_q = false

## UN PIE: cinco saltos de pie en pie sobre apoyos de medio metro y un cork desde el último, sin pisar con el otro pie
## Backflip a un pie: la de apoyo llega estirada, la libre y los brazos esperan atrás, y el siguiente sale de la patada con los brazos arriba
func t_un_pie_backflip_patada() -> void:
	var rig: BodyRig = game.rig
	player.one_foot_q = false
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"vuelos": 0, "aire": false, "pie": false, "suelo": 0, "rod": 9.0, "libre": 9.0, "brazo": 9.0, "pata": -9.0, "sube": -9.0, "nmin": 9.0}
	await run(func(i, f):
		if f == 4: i.flip_press = -2
		var en: bool = player.state == PlayerController.State.AIR
		if en and not st.aire: st.vuelos += 1
		st.aire = en
		if st.vuelos == 1 and en and not st.pie and player.tricks.active and player.tricks.air_time > 0.2:
			st.pie = true; i.one_foot = true
		var de := "l" if player.one_foot_side > 0 else "r"          # apoyo una vez en el suelo
		var li := "r" if de == "l" else "l"
		var frente := player.facing
		var pie := func(l: String) -> Vector3: return (rig.joints["knee_" + l] as Node3D).global_transform * Vector3(0, -0.42, 0)
		if st.vuelos == 1 and not en:
			st.suelo += 1
			if st.suelo == 1: st.rod = -(rig.pose["knee_" + de] as Vector3).x
			if st.suelo == 16: st.pasa = ((pie.call(li) as Vector3) - (pie.call(de) as Vector3)).dot(frente)
			if st.suelo <= 2:
				st.libre = minf(st.libre, ((pie.call(de) as Vector3) - (pie.call(li) as Vector3)).dot(frente))
				st.nmin = minf(st.nmin, (pie.call(li) as Vector3).y - (pie.call(de) as Vector3).y)
			if st.suelo == 1: st.brazo = maxf((rig.pose.shoulder_l as Vector3).x, (rig.pose.shoulder_r as Vector3).x)
			if st.suelo == 16: i.flip_press = -2
		if st.vuelos == 2 and en and player.tricks.air_time < 0.2:
			st.pata = maxf(st.pata, (rig.pose["hip_" + li] as Vector3).x - (rig.pose["hip_" + de] as Vector3).x)
			st.sube = maxf(st.sube, minf((rig.pose.shoulder_l as Vector3).x, (rig.pose.shoulder_r as Vector3).x)), 300,
		func(): return _f > 30 and st.vuelos >= 2 and player.state != PlayerController.State.AIR)
	player.one_foot_q = false
	check("BACKFLIP a un pie: la de apoyo toca un poco flexionada, lista para empujar", st.rod > 0.12 and st.rod < 0.6, str(st))
	check("BACKFLIP a un pie: toca con la libre y los brazos atrás y antes de tres décimas la patada ya ha pasado delante", st.libre > 0.3 and st.nmin > 0.1 and st.brazo < -0.5 and st.pasa > 0.1, str(st))
	check("BACKFLIP a un pie: menos de 0,4 s en el suelo", st.suelo <= 24, str(st))
	check("BACKFLIP a un pie: el siguiente sale de la patada con los brazos arriba", st.pata > 1.6 and st.sube > 2.0, str(st))

## CHUTADA -> ST -> CHUTADA: cae estirada sobre una pierna con la otra atrás desde la cadera, y esa misma patea la siguiente
func t_un_pie_chutada_st() -> void:
	var rig: BodyRig = game.rig
	player.one_foot_q = false
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"vuelos": 0, "aire": false, "pie": false, "suelo": 0, "rod": 9.0, "atras": 9.0, "pata": -9.0, "de": "", "patea": 0}
	await run(func(i, f):
		if f == 4: i.pattern = {"id": "chutada", "ok": true, "kind": "pattern", "side": 1}
		var en: bool = player.state == PlayerController.State.AIR
		if en and not st.aire: st.vuelos += 1
		st.aire = en
		if st.vuelos == 1 and en and not st.pie and player.tricks.active and player.tricks.air_time > 0.2:
			st.pie = true; i.one_foot = true
		if st.vuelos == 1 and not en:
			st.suelo += 1
			if st.suelo == 1:
				st.de = "l" if player.one_foot_side > 0 else "r"
				var li := "r" if st.de == "l" else "l"
				st.rod = -(rig.pose["knee_" + st.de] as Vector3).x
				st.atras = (rig.pose["hip_" + li] as Vector3).x - (rig.pose["hip_" + st.de] as Vector3).x
			if st.suelo == 16: i.pattern = {"id": "chutada", "ok": true, "kind": "pattern", "side": 1}
		if st.vuelos == 2 and en and player.tricks.air_time < 0.2:
			var lib := "r" if st.de == "l" else "l"
			st.pata = maxf(st.pata, (rig.pose["hip_" + lib] as Vector3).x - (rig.pose["hip_" + st.de] as Vector3).x), 300,
		func(): return _f > 30 and st.vuelos >= 2 and player.state != PlayerController.State.AIR)
	player.one_foot_q = false
	check("CHUTADA a un pie: toca un poco flexionada con la otra pierna atrás desde la cadera", st.rod > 0.12 and st.rod < 0.6 and st.atras < -0.8, str(st))
	check("CHUTADA -> ST -> CHUTADA: patea la pierna que venía atrás y está menos de 0,4 s en el suelo", st.vuelos >= 2 and st.pata > 1.0 and st.suelo <= 24, str(st))

func t_un_pie_apoyos() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	var nodos := []
	var pon := func(c: Vector3, s: Vector3) -> void:
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = s
		cs.shape = x; b.add_child(cs); add_child(b); b.global_position = c; nodos.append(b)
	var o := Vector3(0, 60, 0)
	pon.call(o + Vector3(0, -1.5, 12), Vector3(4, 3, 12))
	for k in 5:
		pon.call(o + Vector3(0, -1.0, 3.6 - 2.7 * k), Vector3(0.5, 2, 0.5))
	pon.call(o + Vector3(0, -1.5, -12.8), Vector3(4, 3, 7.4))
	for pausa in [14, 50]:
		player.one_foot_q = false
		await place(o + Vector3(0, 0.05, 13), Vector3.FORWARD)
		moves.clear()
		var st := {"v": 0, "aire": false, "suelo": 0, "patas": [], "ymin": 9.0, "sale": false, "cork": false, "libre": 9.0}
		await run(func(i, f):
			i.move = Vector2(0, 1) if st.v <= 5 else Vector2.ZERO
			var en: bool = player.state == PlayerController.State.AIR
			if en and not st.aire: st.v += 1
			if not en and st.aire:
				st.suelo = 0
				if not player.zancada.cae.is_empty(): st.patas.append(int(player.zancada.cae.p))
			st.aire = en; st.suelo += 1
			st.ymin = minf(st.ymin, player.global_position.y - o.y)
			if not en and st.v >= 1 and st.v <= 5 and st.suelo > 2:
				var pies := []
				for l in ["l", "r"]: pies.append(((game.rig.joints["knee_" + l] as Node3D).global_transform * Vector3(0, -0.42, 0)).y)
				var alza: float = maxf(pies[0], pies[1]) - o.y - 0.09      # lo que sube el pie libre sobre el apoyo
				if alza < st.libre: st.libre = alza; st.donde = [st.v, st.suelo]
			if player.state == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "cork_swing_uno": st.cork = true
			if st.v == 0 and not st.sale and player.global_position.z < 6.45: st.sale = true; i.jump_pressed = true
			if st.v == 1 and en and not player.one_foot_q and player.tricks.air_time > 0.12: i.one_foot = true
			if not en and st.v >= 1 and st.suelo == pausa:
				if st.v < 5: i.jump_pressed = true
				elif st.v == 5: i.jump_pressed = true; i.cork_request = true, 760,
			func(): return st.v >= 6 and player.state != PlayerController.State.AIR)
		check("UN PIE: 5 saltos de pie en pie por apoyos pequeños y cork a un pie (espera %.1f s)" % (pausa / 60.0), st.v == 6 and st.patas == [-1, 1, -1, 1, -1] or st.v == 6 and st.patas == [1, -1, 1, -1, 1],
			"%s %s" % [st, moves])
		check("  un pie por apoyo (el otro a %.2f m), sin caerse y con el cork desde la pierna de apoyo" % st.libre, st.libre > 0.1 and st.ymin > -0.3 and st.cork and player.state == PlayerController.State.SKILL and player.one_foot_q,
			"%s %s cork %s estado %d un pie %s %s" % [st.get("donde"), st.ymin, st.cork, player.state, player.one_foot_q, player.last_landing])
	for b in nodos: b.queue_free()
	player.one_foot_q = false
	Settings.trick_controls = old_mode

## Cork: con UN PIE cae sobre la izquierda y, sin tocar nada, la otra chuta y arrastra media vuelta; un mortal pulsado a mitad
## se encadena a un pie; sin UN PIE recibe con los dos pies y no hay patada
## CORK / CHUTADA pedidos justo antes de caer de un mortal: no giran a ras de suelo, salen al recepcionar
func t_cork_antes_de_caer() -> void:
	var antes := Settings.trick_controls
	Settings.trick_controls = 5
	for caso in ["cork_1pie", "cork_2pies", "chutada_1pie"]:
		player.one_foot_q = false
		await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
		moves.clear()
		var st := {"v": 0, "aire": false, "ped": false, "tw": 0.0, "estilo": "", "giro": 0.0, "suelo": 0}
		await run(func(i, f):
			if f == 4: i.flip_press = -2
			var en: bool = player.state == PlayerController.State.AIR
			if en and not st.aire: st.v += 1
			st.aire = en
			if not en and st.v == 1: st.suelo += 1
			if en and st.v == 1:
				if caso.ends_with("1pie") and player.tricks.air_time > 0.2 and not player.one_foot_q: i.one_foot = true
				if not st.ped and player.velocity.y < 0.0 and player.time_to_ground() < 0.14:
					st.ped = true
					if caso.begins_with("cork"): i.jump_pressed = true; i.cork_request = true
					else: i.pattern = {"id": "chutada", "ok": true, "kind": "pattern", "side": 1}
				if st.ped: st.tw = maxf(st.tw, absf(float(player.tricks.total.twist)))
			if en and st.v == 2:
				st.estilo = player.tricks.style if player.tricks.active else st.estilo
				st.giro = maxf(st.giro, absf(float(player.tricks.total.get("pitch", 0.0)))), 320,
			func(): return st.v >= 2 and player.state != PlayerController.State.AIR)
		check("%s pedido justo antes de caer: no gira en el aire y sale al recepcionar (%s)" % [caso, str(moves)],
			st.ped and st.tw < 0.2 and st.v == 2 and st.estilo == ("cork" if caso.begins_with("cork") else "chutada") and st.giro > 5.5, str(st))
	player.one_foot_q = false
	Settings.trick_controls = antes

func t_un_pie_cork_patada() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	for caso in ["solo", "encadena", "dos_pies"]:
		player.one_foot_q = false
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear()
		var st := {"v": 0, "aire": false, "pie": false, "t": 0.0, "hab": "", "lado": 0, "sube": 0.0, "roza": 9.0, "p0": Vector3.INF, "corre": 0.0, "rod": 0.0, "giro": 0.0, "salta": 0.0, "tp": 0.0, "brinca": 0.0, "ant": Vector3.INF, "otro": false}
		await run(func(i, f):
			i.jump_pressed = f == 3; i.cork_request = f == 3
			var en: bool = player.state == PlayerController.State.AIR and player.tricks.active
			if en and not st.aire: st.v += 1
			st.aire = en
			if en and st.v == 1 and not st.pie and caso != "dos_pies" and player.tricks.air_time > 0.2:
				st.pie = true; i.one_foot = true
			if player.state == PlayerController.State.SKILL and st.v == 1:
				st.t += 1.0 / 60.0
				st.hab = String(player.skill.get("id", "")); st.lado = int(player.skill.get("side", 0)); st.giro = absf(float(player.skill.get("giro", 0.0)))
				var sk: Skeleton3D = game.rig.human.skeleton
				var ap := "l" if st.lado > 0 else "r"
				var ba: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + ap))).origin
				var bl: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + ("r" if ap == "l" else "l")))).origin
				st.rod = maxf(st.rod, -(game.rig.pose["knee_" + ap] as Vector3).x)
				if st.t > 0.12 and st.t < 1.1:
					if st.p0 == Vector3.INF: st.p0 = ba
					if float(game.rig.contact_w.get("f" + ap, 0.0)) <= 0.0: st.p0 = Vector3(INF, st.p0.y, 0.0)      # en el saltito
					elif st.p0.x == INF and float(game.rig.contact_w.get("f" + ap, 0.0)) > 0.95: st.p0 = Vector3(ba.x, st.p0.y, ba.z)
					elif st.p0.x != INF and float(game.rig.contact_w.get("f" + ap, 0.0)) > 0.95: st.corre = maxf(st.corre, Vector2(ba.x - st.p0.x, ba.z - st.p0.z).length())
					st.brinca = maxf(st.brinca, ba.y - st.p0.y)
					st.roza = minf(st.roza, bl.y - st.p0.y)
					if bl.y - ba.y > st.sube: st.sube = bl.y - ba.y; st.tp = st.t
					if st.ant != Vector3.INF: st.salta = maxf(st.salta, st.ant.distance_to(bl))
					st.ant = bl
				if caso == "encadena" and st.t > 0.75 and not st.otro:
					st.otro = true; i.flip_press = -2, 300,
			func(): return _f > 40 and st.v >= (2 if caso == "encadena" else 1) and player.state in [PlayerController.State.GROUND, PlayerController.State.SKILL] and (caso != "solo" or player.state == PlayerController.State.GROUND))
		if caso == "solo":
			check("Cork a UN PIE sin tocar nada: cae sobre la izquierda, chuta con la derecha y da media vuelta en un saltito", st.brinca > 0.03 and st.brinca < 0.2 and st.hab == "one_foot_cork" and st.lado > 0 and st.sube > 0.6 and player.facing.z > 0.95 and st.rod > 0.8 and st.t > 1.1 and st.tp < 0.4, "%s mira %s" % [st, player.facing])
			check("  el pie de apoyo pivota sin correrse, el libre no roza y no da tirones", st.sube > 0.0 and st.corre < 0.05 and st.roza > 0.04 and st.salta < 0.3, "corre %.3f roza %.3f salto %.3f" % [st.corre, st.roza, st.salta])
		elif caso == "encadena":
			check("Cork a UN PIE: a mitad de la patada encadena otro mortal a un pie", st.v == 2 and st.hab == "one_foot_cork" and player.one_foot_q and player.state == PlayerController.State.SKILL and player.tricks != null, "%s %s estado %d" % [st, moves, player.state])
		else:
			check("Cork normal: recibe con los dos pies, sin patada", st.hab == "" and st.v == 1, "%s %s" % [st, moves])
	player.one_foot_q = false
	Settings.trick_controls = old_mode

## SCOOT: media vuelta baja sobre una sola mano que enlaza con el cork (a los dos lados)
func t_scoot_cork() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	for lado in [1, -1]:
		player.one_foot_q = false
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear()
		var st := {"t": 0.0, "apoya": 0.0, "otra": 9.0, "corre": 0.0, "p0": Vector3.INF, "alta": 0.0, "baja": 9.0, "mano_y": 0.0, "avanza": 0.0, "z0": 0.0, "fin": false, "vuelo": 9.0}
		await run(func(i, f):
			i.move = Vector2(-0.6 if lado < 0 and f < 6 else 0.0, 0.0)
			if f == 4: i.skill_request = "scoot"; st.z0 = player.global_position
			var en: bool = player.state == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "scoot"
			if en:
				st.t += 1.0 / 60.0
				if st.t > 0.4 and not st.fin: st.fin = true; i.jump_pressed = true; i.cork_request = true
				var sk: Skeleton3D = game.rig.human.skeleton
				var de := "l" if lado > 0 else "r"
				var ot := "r" if de == "l" else "l"
				var ma: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("middle_01_" + de))).origin
				if float(game.rig.contact_w.get("h" + de, 0.0)) > 0.98:
					st.apoya += 1.0 / 60.0
					if st.p0 == Vector3.INF: st.p0 = ma
					st.corre = maxf(st.corre, Vector2(ma.x - st.p0.x, ma.z - st.p0.z).length())
					st.mano_y = maxf(st.mano_y, ma.y)
					st.otra = minf(st.otra, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + ot))).origin.y)
					st.alta = maxf(st.alta, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + ot))).origin.y)
					st.baja = minf(st.baja, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin.y)
			elif st.t > 0.0 and st.vuelo > 8.0 and player.state == PlayerController.State.AIR: st.vuelo = f / 60.0 - 4.0 / 60.0 - st.t; st.avanza = player.global_position.distance_to(st.z0), 300,
			func(): return st.t > 0.0 and st.vuelo < 8.0 and player.state != PlayerController.State.AIR)
		check("SCOOT %s: una mano clavada, la otra en el aire, cadera alta y la pierna barre por arriba" % ("izquierda" if lado > 0 else "derecha"),
			st.apoya > 0.2 and st.corre < 0.11 and st.mano_y < 0.16 and st.otra > 0.25 and st.baja > 0.38 and st.alta > 0.75, str(st))
		check("  y enlaza con el cork sin pararse", moves.has("Scoot") and moves.has("Cork") and st.vuelo < 0.15 and st.avanza > 0.8, "%s vuelo %.2f avanza %.2f" % [moves, st.vuelo, st.avanza])
	Settings.trick_controls = old_mode

## Cadena de UN PIE sin límite: 20 apoyos pequeños con distancias (1,6-3,8 m), alturas y curvas distintas; la zancada se abre según los metros
func t_un_pie_cadena_larga() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	var nodos := []
	var pon := func(c: Vector3, s: Vector3) -> void:
		var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = s
		cs.shape = x; b.add_child(cs); add_child(b); b.global_position = c; nodos.append(b)
	var o := Vector3(0, 60, 0)
	pon.call(o + Vector3(0, -1.5, 12), Vector3(4, 3, 12))
	var metros := [2.4, 1.7, 2.0, 2.6, 3.2, 3.8, 3.0, 2.2, 1.6, 2.8, 3.5, 2.4, 1.9, 3.0, 3.8, 2.1, 1.7, 2.7, 3.3, 2.5]
	var tapa := []
	var q := o + Vector3(0, 0, 6)
	var rumbo := 0.0
	for k in 20:
		rumbo += [0.0, 0.0, 0.2, 0.25, 0.15, -0.1, -0.3, -0.3, 0.0, 0.2][k % 10]
		q += Vector3(-sin(rumbo), 0, -cos(rumbo)) * float(metros[k])
		q.y = o.y + [0.0, 0.1, 0.3, 0.2, 0.0, -0.2, 0.0, 0.25, 0.4, 0.2][k % 10]
		tapa.append(q)
		pon.call(q + Vector3.DOWN, Vector3(0.55, 2, 0.55))
	player.one_foot_q = false
	await place(o + Vector3(0, 0.05, 13), Vector3.FORWARD)
	moves.clear()
	var st := {"v": 0, "aire": false, "suelo": 0, "patas": [], "ampl": [], "err": 0.0, "sale": false, "cayo": false}
	await run(func(i, f):
		var n: int = mini(st.patas.size(), 19)
		var a := ObstacleSensor.flat((tapa[n] as Vector3) - player.global_position).normalized()
		i.move = Vector2(0, 1) if st.v == 0 else Vector2(a.dot(Vector3(cos(player.camera_yaw), 0, -sin(player.camera_yaw))), a.dot(Vector3(-sin(player.camera_yaw), 0, -cos(player.camera_yaw))))
		if st.patas.size() >= 20: i.move = Vector2.ZERO
		var en: bool = player.state == PlayerController.State.AIR
		if en and not st.aire:
			st.v += 1; st.ampl.append(snappedf(player.zancada.amplitud, 0.01))
		if not en and st.aire:
			st.suelo = 0
			if not player.zancada.cae.is_empty() and n == st.patas.size():
				st.err = maxf(st.err, ObstacleSensor.flat((tapa[n] as Vector3) - player.global_position).length())
				st.patas.append(int(player.zancada.cae.p))
		st.aire = en; st.suelo += 1
		if player.global_position.y < o.y - 1.0 or player.state in [PlayerController.State.HANG, PlayerController.State.CLIMB_UP]: st.cayo = true
		if st.v == 0 and not st.sale and player.global_position.z < 6.45: st.sale = true; i.jump_pressed = true
		if st.v == 1 and en and not player.one_foot_q and player.tricks.air_time > 0.12: i.one_foot = true
		if not en and st.v >= 1 and st.patas.size() < 20 and st.suelo == 8: i.jump_pressed = true, 1700,
		func(): return st.cayo or st.patas.size() >= 20)
	var alterna := true
	for k in range(1, st.patas.size()): alterna = alterna and st.patas[k] == -st.patas[k - 1]
	check("UN PIE sin límite: 20 apoyos seguidos, un pie en cada uno", st.patas.size() == 20 and alterna and not st.cayo and st.err < 0.3, str(st))
	var crece: bool = st.ampl.size() >= 20
	for k in range(1, st.ampl.size()):
		if absf(float(metros[k]) - float(metros[k - 1])) > 0.5:
			crece = crece and (float(st.ampl[k]) > float(st.ampl[k - 1])) == (float(metros[k]) > float(metros[k - 1]))
	check("La zancada se abre según la distancia al apoyo", crece, str(st.ampl))
	for b in nodos: b.queue_free()
	player.one_foot_q = false
	Settings.trick_controls = old_mode

## ESCALADA RÁPIDA (vídeo de referencia): tubería → pared de al lado → barandilla, y pared → pared lateral → pared contraria
func t_escalada_rapida() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	for caso in [1, 2]:
		var nodos := []
		var pon := func(c: Vector3, s: Vector3) -> void:
			var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = s
			cs.shape = x; b.add_child(cs); add_child(b); b.global_position = c; nodos.append(b)
		var o := Vector3(0, 60, 0)
		pon.call(o + Vector3(0, -0.5, 6), Vector3(20, 1, 20))
		if caso == 1:
			pon.call(o + Vector3(-3, 4, -0.5), Vector3(8, 8, 1)); pon.call(o + Vector3(1.75, 2.45, 3.5), Vector3(1.5, 4.9, 8)); pon.call(o + Vector3(5, 4.4, 3.5), Vector3(5.2, 1, 8))
			pon.call(o + Vector3(-3, 3, 0.05), Vector3(8, 0.09, 0.09)); pon.call(o + Vector3(1.25, 5.95, 3.5), Vector3(0.05, 0.05, 8))
			for k in 26: pon.call(o + Vector3(1.25, 5.42, 0.2 + k * 0.3), Vector3(0.025, 1.05, 0.025))
		else:
			pon.call(o + Vector3(0, 2.3, -0.5), Vector3(6, 4.6, 1)); pon.call(o + Vector3(-1.75, 4, 3), Vector3(1.5, 8, 6)); pon.call(o + Vector3(2.35, 2.05, 3), Vector3(1.5, 4.1, 6))
			pon.call(o + Vector3(1.75, 5, 3), Vector3(0.05, 0.05, 6)); pon.call(o + Vector3(4.6, 3.6, 3), Vector3(3.2, 1, 6))
			for k in 20: pon.call(o + Vector3(1.75, 4.55, 0.15 + k * 0.3), Vector3(0.025, 0.9, 0.025))
		await place(o + Vector3(0.35 if caso == 1 else 0.0, 0.05, 7), Vector3.FORWARD)
		var st := {"pasos": [], "ini": -1, "fin": -1, "salto": false, "vel": 0.0, "ant": {}, "peor": "", "codo": 0.0, "que": "", "suelta": 0.0, "dentro": 0.0, "ult2": {}, "rod": 0.0, "pie": 0.0, "punta": 0.0, "tob": [180.0, 0.0], "quep": "", "tras": 0, "ult3": {}}
		await run(func(i, f):
			var es: Escalada = player.escalada
			var tipo: String = es.m.get("tipo", "") if es.activa() else ""
			i.move = Vector2(0, 1)
			if tipo != "" and tipo != "cornisa" and (st.pasos.is_empty() or int(st.ultima) != es.ultima): st.pasos.append(tipo); st.ultima = es.ultima
			if not st.salto and player.global_position.z < o.z + 1.4: st.salto = true; st.ini = f; i.jump_pressed = true
			if caso == 2 and player.state == PlayerController.State.WALLCLIMB:
				i.move = Vector2(-1, 0.3); i.jump_pressed = player.state_time > 0.16
			if caso == 2 and st.pasos.size() > 1: i.move = Vector2(1, 0)
			if caso == 1 and st.pasos.size() > 2: i.move = Vector2(1, 0.3)
			if tipo == "cornisa" and es.t > 0.05 or tipo in ["agarra", "salta", "sube", "alcanza"] and es.fase() > 0.6 and es.fase() < 0.65: i.jump_pressed = true
			if es.activa() and game.rig:
				for k in ["hl", "hr", "fl", "fr"]:
					var q: Vector3 = game.rig.limb_end(k)
					if st.ant.has(k):
						var v: float = (q - (st.ant[k] as Vector3)).length() * 60.0
						if v > st.vel: st.vel = v; st.peor = "%s %s %.2f" % [k, tipo, es.fase()]
					st.ant[k] = q
				# Brazos de la MALLA: codos sin sacudidas, manos en su agarre y dedos fuera de los muros
				var sk: Skeleton3D = game.rig.human.skeleton
				for sd in ["l", "r"]:
					var pos := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + sd))).origin
					var co: Vector3 = pos.call("lowerarm_") - pos.call("upperarm_")
					var h: Array = st.ult2.get(sd, [])
					h.append(co)
					if h.size() > 2:
						var tir: float = (h[2] - 2.0 * h[1] + h[0]).length()
						if tir > st.codo: st.codo = tir; st.que = "%s %s %.2f" % [sd, tipo, es.fase()]
						h.pop_front()
					st.ult2[sd] = h
					if float(game.rig.contact_w["h" + sd]) > 0.99 and game.rig.human.hand_goals.has(sd) and tipo in ["agarra", "sube", "pasa"]:
						st.suelta = maxf(st.suelta, (game.rig.human.hand_goals[sd][0] as Vector3).distance_to(pos.call("hand_")))
					var pm: Vector3 = pos.call("middle_03_") - o
					if tipo == "pasa": st.dentro = maxf(st.dentro, -1.0 - pm.x)      # pared lateral, cara en x = -1
			else: st.ant = {}; st.ult2 = {}
			# Piernas de la MALLA, también al salir de la escalada: rodilla y pie sin sacudidas, puntera sin giros de golpe
			st.tras = 16 if es.activa() else int(st.tras) - 1
			if st.tras > 0 and game.rig:
				var sk: Skeleton3D = game.rig.human.skeleton
				for sd in ["l", "r"]:
					var hu := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + sd))).origin
					var cad: Vector3 = hu.call("thigh_")
					var h: Array = st.ult3.get(sd, [])
					h.append([(hu.call("calf_") as Vector3) - cad, (hu.call("foot_") as Vector3) - cad, ((hu.call("ball_") as Vector3) - (hu.call("foot_") as Vector3)).normalized()])
					h[-1].append(rad_to_deg((h[-1][1] - h[-1][0] as Vector3).angle_to(h[-1][2])))      # ángulo espinilla-pie: 120° en reposo
					if h.size() > 2:
						var a: float = (h[2][0] - 2.0 * h[1][0] + h[0][0]).length()
						if a > st.rod: st.rod = a; st.quep = "%s %s %.2f" % [sd, tipo, es.fase() if es.activa() else 0.0]
						st.pie = maxf(st.pie, (h[2][1] - 2.0 * h[1][1] + h[0][1]).length())
						if es.activa(): st.punta = maxf(st.punta, absf(h[2][3] - h[1][3])); st.tob = [minf(st.tob[0], h[2][3]), maxf(st.tob[1], h[2][3])]
						h.pop_front()
					st.ult3[sd] = h
			else: st.ult3 = {}
			if st.fin < 0 and st.pasos.has("salva") and player.state == PlayerController.State.GROUND: st.fin = f, 420,
			func(): return st.fin > 0 and st.tras <= 0)
		var espera: Array = ["agarra", "sube", "alcanza", "sube", "salva"] if caso == 1 else ["pasa", "salta", "sube", "salva"]
		check("Escalada rápida %d: %s" % [caso, " → ".join(espera)], st.pasos == espera and st.fin > 0, str(st))
		check("  sin pararse (%.1f s) y sin tirones de manos o pies (%.1f m/s, %s)" % [(st.fin - st.ini) / 60.0, st.vel, st.peor], st.fin - st.ini < 290 and st.vel < 16.0, str(player.global_position - o))
		check("  brazos: codos sin sacudidas (%.0f cm, %s), manos en su agarre (a %.0f cm) y dedos fuera del muro (%.0f cm)" % [st.codo * 100.0, st.que, st.suelta * 100.0, st.dentro * 100.0], st.codo < 0.2 and st.suelta < 0.06 and st.dentro < 0.02, "")
		check("  piernas: rodillas sin sacudidas (%.0f cm, %s), pies tampoco (%.0f cm) y el tobillo solo dobla lo que dobla (de %.0f a %.0f°, %.0f° por fotograma)" % [st.rod * 100.0, st.quep, st.pie * 100.0, st.tob[0], st.tob[1], st.punta], st.rod < 0.2 and st.pie < 0.2 and st.punta < 14.0 and st.tob[0] > 15.0 and st.tob[1] < 125.0, "")
		check("  acaba de pie al otro lado de la barandilla", player.global_position.y > o.y + (4.7 if caso == 1 else 3.9) and player.global_position.x > o.x + (1.3 if caso == 1 else 1.8), str(player.global_position - o))
		for b in nodos: b.queue_free()
		await get_tree().physics_frame
	Settings.trick_controls = old_mode

func t_one_foot_chain() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	var tap := func(pos: Vector2, idx: int) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
	# toggle_at: en ese vuelo se vuelve a pulsar 1 PIE (cae con los dos pies y la cadena termina)
	for toggle_at in [-1, 2]:
		player.one_foot_q = false
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		var hj := InputEventScreenTouch.new(); hj.index = 14; hj.position = touch._jump_center(); hj.pressed = true
		touch._on_touch(hj); touch._time += 0.3
		hj.pressed = false; touch._on_touch(hj)
		var st := {"air": 0, "in_air": false, "one": false, "flip": false, "first": false, "sides": [], "lit": false}
		for k in 900:
			await get_tree().physics_frame
			touch.air_mode = player.state == PlayerController.State.AIR
			touch.one_foot_on = player.one_foot_q
			if player.state == PlayerController.State.AIR and not st.in_air:
				st.in_air = true; st.air += 1; st.one = false; st.flip = false
			elif player.state != PlayerController.State.AIR:
				st.in_air = false
			if player.state == PlayerController.State.SKILL and player.skill.get("id", "") == "one_foot" and (st.sides.is_empty() or st.sides.size() < st.air):
				st.sides.append(int(player.skill.get("side", 0)))
			if st.in_air and not st.first:
				tap.call(touch.flip_button_center(0), 11); st.first = true            # ATRÁS
			if st.in_air and not st.one and player.tricks.air_time > 0.25:
				st.one = true
				if st.air == 1 or st.air == toggle_at:
					tap.call(touch.one_foot_center(), 12)                          # 1 PIE (solo una vez)
				if st.air == 2:
					st.lit = player.one_foot_q                                      # sigue encendido solo
			if st.in_air and st.one and not st.flip and st.air < 4 and player.velocity.y < 0.0 and player.time_to_ground() < 0.15:
				tap.call(touch.flip_button_center(0), 11); st.flip = true            # ATRÁS justo antes de caer
			if st.air >= (4 if toggle_at < 0 else toggle_at) and player.state == PlayerController.State.GROUND:
				break
		touch.air_mode = false
		var q := landings.map(func(l): return l.quality)
		if toggle_at < 0:
			var alternating: bool = st.sides.size() >= 4 and st.sides[0] != st.sides[1] and st.sides[1] != st.sides[2]
			check("1 PIE: cadena de 4 backflips a un pie pulsándolo una vez y ATRÁS justo antes de caer (%s)" % str(q),
				moves.count("Backflip") >= 4 and moves.count("One-Foot Landing") >= 4 and not ("crash" in q), str(moves))
			check("1 PIE: el pie de apoyo alterna y el botón sigue encendido en la cadena (%s)" % str(st.sides), alternating and st.lit, "")
		else:
			check("1 PIE: volver a pulsarlo en el aire = cae con los dos pies y la cadena termina (%s)" % str(moves),
				moves.count("One-Foot Landing") == toggle_at - 1 and not ("crash" in q) and not player.one_foot_q, str(moves))
	# Sin encadenar en 1 s apoya el segundo pie y se apaga solo: el siguiente mortal suelto ya cae con los dos
	player.one_foot_q = false
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	tap.call(touch.one_foot_center(), 12)
	await get_tree().physics_frame
	var lit_now := touch.one_foot_on
	game.router.scripted = _drive
	moves.clear(); landings.clear()
	var ones := 0
	for rep in 2:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		await run(func(i, f):
			i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
			i.tuck = f > 3 and f < 26; i.jump_held = i.tuck, 200,
			func(): return _f > 30 and player.state == PlayerController.State.GROUND)
		await run(func(i, f): pass, 90)
		ones += moves.count("One-Foot Landing")        # (place() vacía la lista en cada repetición)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f): i.jump_pressed = f == 0; i.jump_held = f < 10, 120,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	await run(func(i, f): pass, 20)
	check("1 PIE: si no encadena, apoya los dos pies y se apaga solo (%d de 2)" % ones,
		ones == 1 and not ("One-Foot Landing" in moves) and not player.one_foot_q and lit_now, str(moves))
	await t_un_pie_segundo()
	await t_un_pie_backflip_patada()
	await t_un_pie_chutada_st()
	await t_un_pie_apoyos()
	await t_un_pie_cork_patada()
	await t_cork_antes_de_caer()
	await t_scoot_cork()
	await t_un_pie_cadena_larga()
	await t_escalada_rapida()
	player.one_foot_q = false
	game.router.scripted = Callable()
	# Sin 1 PIE: ATRÁS justo antes de caer ya no añade una vuelta imposible (antes se estrellaba):
	# cae con los dos pies y sale el siguiente backflip
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var hj2 := InputEventScreenTouch.new(); hj2.index = 14; hj2.position = touch._jump_center(); hj2.pressed = true
	touch._on_touch(hj2); touch._time += 0.3
	hj2.pressed = false; touch._on_touch(hj2)
	var s2 := {"first": false, "late": false}
	for k in 400:
		await get_tree().physics_frame
		touch.air_mode = player.state == PlayerController.State.AIR
		if player.state == PlayerController.State.AIR and not s2.first:
			tap.call(touch.flip_button_center(0), 11); s2.first = true
		if s2.first and not s2.late and player.state == PlayerController.State.AIR and player.velocity.y < 0.0 and player.time_to_ground() < 0.15:
			tap.call(touch.flip_button_center(0), 11); s2.late = true
		if s2.late and moves.count("Backflip") >= 2 and player.state == PlayerController.State.GROUND:
			break
	touch.air_mode = false
	var q2 := landings.map(func(l): return l.quality)
	check("ATRÁS justo antes de caer: sale el siguiente backflip en vez de estrellarse (%s)" % str(q2),
		moves.count("Backflip") >= 2 and not ("crash" in q2), str(moves))
	# Empezando con un cork: cork a un pie y después backflips a un pie
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	game.router.scripted = _drive
	moves.clear(); landings.clear()
	var c := {"air": 0, "pa": -1, "one": false, "last": -1}
	await run(func(i, f):
		i.stick_twist = true
		if f == 0:
			i.jump_pressed = true; i.cork_request = true
		if player.state == PlayerController.State.AIR and c.last != PlayerController.State.AIR:
			c.air += 1
		c.last = player.state
		if player.state == PlayerController.State.AIR and not c.one and player.tricks.air_time > 0.2:
			i.one_foot = true; c.one = true
		if player.state == PlayerController.State.AIR and c.pa != c.air and player.velocity.y < 0.0 and player.time_to_ground() < 0.15 and c.air < 3:
			i.flip_press = -2; c.pa = c.air, 700,
		func(): return c.air >= 3 and player.state == PlayerController.State.GROUND)
	var q3 := landings.map(func(l): return l.quality)
	check("1 PIE: cork a un pie y backflips a un pie encadenados (%s)" % str(moves),
		moves.find("Cork") == 0 and moves.count("Backflip") >= 2 and moves.count("One-Foot Landing") >= 3 and not ("crash" in q3), str(q3))
	player.one_foot_q = false
	Settings.trick_controls = old_mode

## Bonificación por recepción perfecta: enlazar otro mortal enseguida tras caer perfecto da PUNTOS
## (Perfect Bonus), pero NO más altura ni más giro: el atleta no se dispara solo tras varios saltos.
## Saltos seguidos con SALTO + botón de frontflip (modo gestos, toques reales): cada pulsación es
## UN mortal y la altura no crece de un salto al siguiente (antes se disparaba y hacía dobles solo).
func t_no_runaway_flips() -> void:
	var old_mode := Settings.trick_controls
	var old_touch := Settings.force_touch_ui
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	var touch: TouchControls = game.ui.touch
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var apexes: Array = []
	var turns: Array = []
	for j in 6:
		var y0 := player.global_position.y
		var e := InputEventScreenTouch.new(); e.index = 14; e.position = touch._jump_center(); e.pressed = true
		touch._on_touch(e)
		e.pressed = false; touch._on_touch(e)
		var st := {"top": y0, "air": false, "pitch": 0.0, "btn": false}
		for k in 300:
			await get_tree().physics_frame
			if not st.btn and player.state == PlayerController.State.AIR:
				var b := InputEventScreenTouch.new(); b.index = 11; b.position = touch.flip_button_center(1); b.pressed = true
				touch._on_touch(b)
				b.pressed = false; touch._on_touch(b)
				st.btn = true
			st.top = maxf(st.top, player.global_position.y)
			st.pitch = maxf(st.pitch, absf(player.tricks.total_pitch))
			if player.state == PlayerController.State.AIR: st.air = true
			if st.air and player.state != PlayerController.State.AIR: break
		apexes.append(snappedf(st.top - y0, 0.01))
		turns.append(snappedf(st.pitch / TAU, 0.01))
		for i in 2: await get_tree().physics_frame
	# el rebote a tiempo da un poco más de impulso que el primero, pero no se acumula
	var ok_h: bool = apexes.max() < apexes[0] + 0.2 and apexes.max() - apexes.slice(1).min() < 0.05
	var ok_t: bool = turns.all(func(x): return x > 0.8 and x < 1.3)
	check("Frontflips seguidos: el rebote no acumula altura (%s m)" % str(apexes), ok_h, "")
	check("Frontflips seguidos: una vuelta por pulsación, sin dobles solos (%s)" % str(turns), ok_t, "")
	Settings.trick_controls = old_mode
	Settings.force_touch_ui = old_touch
	game.router.scripted = _drive

func t_perfect_bonus() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	player.one_foot_q = true                       # cadena a un pie: ATRÁS justo antes de caer
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var c := {"air": 0, "pa": -1, "last": -1, "y0": 0.0, "peaks": [], "spins": [], "rates": []}
	await run(func(i, f):
		i.stick_twist = true
		if f == 0:
			i.jump_pressed = true; i.flick = Vector2(0, -1)
		if player.state == PlayerController.State.AIR and c.last != PlayerController.State.AIR:
			c.air += 1
			c.y0 = player.global_position.y
			c.peaks.append(0.0); c.spins.append(1.0); c.rates.append(0.0)
		c.last = player.state
		if player.state == PlayerController.State.AIR and c.air > 0:
			c.peaks[c.air - 1] = maxf(c.peaks[c.air - 1], player.global_position.y - c.y0)
			c.spins[c.air - 1] = maxf(c.spins[c.air - 1], player.tricks.spin_bonus)
			c.rates[c.air - 1] = maxf(c.rates[c.air - 1], absf(player.tricks.pitch_rate))
		if player.state == PlayerController.State.AIR and c.pa != c.air and player.velocity.y < 0.0 and player.time_to_ground() < 0.15 and c.air < 3:
			i.flip_press = -2; c.pa = c.air, 700,
		func(): return c.air >= 3 and player.state != PlayerController.State.AIR and _f > 30)
	player.one_foot_q = false
	var q := landings.map(func(l): return l.quality)
	check("Bonus perfecto: da puntos y la altura no se acumula (%.2f → %.2f → %.2f m)" % [c.peaks[0], c.peaks[1], c.peaks[2]],
		moves.count("Perfect Bonus") == 2 and c.peaks[1] < c.peaks[0] + 0.15 and c.peaks[2] < c.peaks[1] + 0.05, "%s %s" % [moves, q])
	check("Bonus perfecto: sin giro extra (x%.2f → x%.2f)" % [c.spins[1], c.spins[2]],
		c.spins[0] == 1.0 and c.spins[1] == 1.0 and c.spins[2] == 1.0, "")
	check("Bonus perfecto: los mortales con bonus también caen bien (%s)" % str(q), not ("crash" in q) and not ("sloppy" in q), "")
	# Sin continuar a tiempo (parado más de la ventana) no hay bonus
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck, 200,
		func(): return _f > 30 and player.state == PlayerController.State.GROUND)
	var perfect_first: bool = landings.size() > 0 and landings[-1].quality == "perfect"
	await run(func(i, f): pass, 90)
	moves.clear()
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck, 200,
		func(): return _f > 30 and player.state == PlayerController.State.GROUND)
	check("Bonus perfecto: si esperas parado, el siguiente mortal no lleva bonus", perfect_first and not ("Perfect Bonus" in moves), str(moves))
	Settings.trick_controls = old_mode

## Movimientos de los vídeos de referencia (plaza de movimientos y parque):
##   KONG GAINER — kong y mortal atrás por encima del obstáculo (corriendo, desde parado saltando
##   la valla de una plataforma con caída, apoyando las manos en el borde de una altura, o
##   pulsando ATRÁS durante el apoyo de un kong) y PLANCHA BACK en un muro bajo.
func _move_case(pos: Vector3, face: Vector3, drive: Callable, frames_max := 320) -> Dictionary:
	await place(pos, face)
	moves.clear(); landings.clear()
	var st := {"kinds": [], "air": false, "done": false, "max_tuck_in_vault": 0.0}
	await run(func(i, f):
		drive.call(i, f, st)
		if player.state == PlayerController.State.VAULT and not (player.vault.kind in st.kinds):
			st.kinds.append(player.vault.kind)
		if player.state == PlayerController.State.AIR:
			st.air = true, frames_max,
		func(): return st.air and _f > 10 and player.state in [PlayerController.State.GROUND, PlayerController.State.SKILL,
			PlayerController.State.CRASH, PlayerController.State.ROLL])
	await run(func(i, f): pass, 10)
	st["moves"] = moves.duplicate()
	st["q"] = landings.map(func(l): return l.quality)
	st["pos"] = player.global_position
	return st

## Las rodillas solo doblan hacia delante: salida desde parado, carrera, media vuelta con dash y otra vez a correr.
func t_rodillas() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var sk: Skeleton3D = game.rig.human.skeleton
	var o := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(b)).origin
	var st := {"peor": 180.0, "f": 0, "giro": false, "dash": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1 if f < 85 else -1); i.sprint = true
		player.camera_yaw = 0.0
		if player.pivote.activo: st.giro = true
		if f < 40: st.dash = maxf(st.dash, player.speed())
		var der: Vector3 = (o.call("thigh_r") - o.call("thigh_l")).normalized()
		for z in ["l", "r"]:
			var mu: Vector3 = o.call("calf_" + z) - o.call("thigh_" + z)
			var es: Vector3 = o.call("foot_" + z) - o.call("calf_" + z)
			var g := rad_to_deg(atan2(-mu.cross(es).dot(der), mu.dot(es)))
			if g < st.peor: st.peor = g; st.f = f, 190)
	check("Rodillas: nunca doblan al revés al salir, correr y dar la media vuelta (la peor, %.0f° en el fotograma %d)" % [st.peor, st.f], st.giro and st.peor > -5.0, "")
	check("Salida desde parado: empujón por encima de la carrera (%.1f m/s)" % st.dash, st.dash > player.t.sprint_speed * 1.05 and st.dash < 8.5, "")

## Media vuelta corriendo: gira mientras la inercia se lo sigue llevando hacia donde iba, y el brazo de fuera no pasa de lo que da un
## hombro hacia atrás ni se estira.
func t_vuelta_inercia() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var sk: Skeleton3D = game.rig.human.skeleton
	var o := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(b)).origin
	var st := {"giro": false, "atras": -90.0, "codo": 180.0, "v": 0.0, "resto": 0.0, "ant": Vector3.ZERO}
	await run(func(i, f):
		i.move = Vector2(0, 1 if f < 85 else -1); i.sprint = true
		player.camera_yaw = 0.0
		var pi := player.pivote
		if not pi.activo or not pi.derrape: return
		st.giro = true
		if player.facing.angle_to(pi.d1) < 0.5 and pi.t < pi.ts:      # ya mira a la salida y el cuerpo aún se va
			if st.v == 0.0: st.v = player.velocity.dot(pi.d0)
			else: st.resto += (player.global_position - (st.ant as Vector3)).dot(pi.d0)
		st.ant = player.global_position
		if pi.t < 0.12: return
		var z := "r" if pi.lado > 0.0 else "l"
		var arr: Vector3 = (o.call("neck_01") - o.call("spine_01")).normalized()
		var lat: Vector3 = (o.call("upperarm_r") - o.call("upperarm_l")).normalized()
		lat = (lat - arr * lat.dot(arr)).normalized()
		var s3 := sk.find_bone("spine_03")
		var del := arr.cross(lat)
		if del.dot(sk.get_bone_global_pose(s3).basis * (sk.get_bone_global_rest(s3).basis.inverse() * Vector3.BACK)) < 0.0: del = -del
		var br: Vector3 = (o.call("lowerarm_" + z) - o.call("upperarm_" + z)).normalized()
		st.atras = maxf(st.atras, rad_to_deg(asin(clampf(-br.dot(del), -1.0, 1.0))))
		st.codo = minf(st.codo, rad_to_deg(br.angle_to(o.call("hand_" + z) - o.call("lowerarm_" + z)))), 190)
	check("Media vuelta: gira con la inercia (ya de espaldas a la marcha a %.1f m/s, y resbala %.2f m más)" % [st.v, st.resto], st.giro and st.v > 3.0 and st.resto > 0.5, "")
	check("Media vuelta: el brazo de fuera no se descoloca (%.0f° hacia atrás, codo a %.0f° o más)" % [st.atras, st.codo], st.giro and st.atras < 40.0 and st.codo > 40.0, "")

## Encadena trucos con los botones (número = sector del mortal, texto = acrobacia de suelo) y devuelve hacia dónde avanza cada uno.
func _pasada(pasos: Array, palo := Vector2.ZERO, corre := false, uno := false, lado := 0.0, libre := false) -> Dictionary:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	player.inercia_libre = libre
	if uno: player.one_foot_q = true
	var st := {"k": 0, "ini": Vector3.ZERO, "av": [], "cae": false, "en": false, "gira": [], "mano": [], "fac": []}
	await run(func(i, f):
		i.move = palo
		if lado != 0.0 and st.k <= 1: i.move = Vector2(lado, palo.y).limit_length(1.0)
		if corre: i.sprint = true
		player.camera_yaw = 0.0
		if uno: player.one_foot_q = true
		var vuela: bool = player.state == S().AIR or player.state == S().SKILL
		var toca := false
		if st.k == 0: toca = f == (50 if corre else 2)
		elif st.en and st.k < pasos.size() and st.av.size() == int(st.k) - 1:
			if player.state == S().AIR: toca = player.tricks.active and player.velocity.y < 0.0 and player.time_to_ground() < 0.14
			else: toca = float(player.skill.get("s", 0.0)) > 0.45
		if toca:
			var q = pasos[st.k]
			if q is String and q == "cork":
				i.jump_pressed = true; i.cork_request = true
			elif q is String and q in ["piru", "doble"]:
				i.jump_pressed = true; i.jump_held = true; i.flick = Vector2(0, -1)
				i.kick = q == "piru"
				i.double_flip = q == "doble"
			elif q is String: i.giro = {"id": q, "side": 1}
			else: i.flip_press = int(q)
			st.k += 1
		var clave := player.skill_serial if player.state == S().SKILL else -1
		var nuevo: bool = vuela and st.en and st.has("clave") and st.clave != clave
		if st.en and (not vuela or nuevo):
			st.av.append(ObstacleSensor.flat(player.global_position - (st.ini as Vector3)))
			st.en = false
		if vuela and not st.en:
			st.en = true
			st.ini = player.global_position
			st.clave = clave
			st.fac.append(rad_to_deg(player.facing.signed_angle_to(Vector3.FORWARD, Vector3.UP)))
			if player.state == S().SKILL: st.mano.append(int(player.skill.side))
		if player.state == S().AIR and player.velocity.y < 0.0 and absf(float(player.tricks.total.twist)) > PI * 0.8: st.tw = signf(float(player.tricks.total.twist))
		if player.state == S().AIR: st.vivo = true
		elif st.has("tw"): st.gira.append(st.tw); st.erase("tw")
		if player.state == S().CRASH: st.cae = true, 260, func(): return _f > 60 and st.k >= pasos.size() and not st.en and st.av.size() >= pasos.size())
	return st

## LA PASADA: todos los trucos de un combo avanzan en el sentido que eligió el jugador y ninguno lo invierte.
func t_pasada() -> void:
	var tc := Settings.trick_controls
	Settings.trick_controls = 5
	var n := {-2: "atrás", 2: "adelante", 0: "lateral", "rondada": "rondada", "flicflac": "flic-flac", "rueda": "rueda"}
	for corre in [false, true]:
		var mal := []
		var va := 0
		for a in n: for b in n:
			var st: Dictionary = await _pasada([a, b], Vector2(0, 1) if corre else Vector2.ZERO, corre)
			va += 1
			if st.cae: continue
			if st.av.size() < 2 or (st.av[0] as Vector3).dot(st.av[1]) < -0.0025: mal.append("%s→%s %s caras %s" % [n[a], n[b], st.av.map(func(v): return "(%.2f %.2f)" % [v.x, v.z]), st.fac.map(func(v): return roundi(v))])
		check("Pasada %s: las %d parejas de trucos siguen el mismo sentido" % ["corriendo" if corre else "parado", va], mal.is_empty(), " · ".join(mal))
	for palo in [Vector2.ZERO, Vector2(0, 1)]:
		var st: Dictionary = await _pasada(["rondada", -2, -2, -2], palo)
		check("Pasada: rondada y tres mortales atrás, todos hacia delante (joystick %s)" % palo, not st.cae and st.av.size() >= 4 and st.av.all(func(d): return (d as Vector3).z < 0.02), str(st.av))
	# lo contrario a la inercia acaba en caída; lo compatible, de pie
	for c in [["atrás corriendo en llano", [-2], true, true], ["rondada → adelante", ["rondada", 2], false, true], ["adelante → atrás", [2, -2], false, true],
			["flic-flac corriendo de frente", ["flicflac"], true, true], ["rondada → rondada", ["rondada", "rondada"], false, true],
			["atrás parado", [-2], false, false], ["adelante corriendo", [2], true, false], ["adelante → adelante", [2, 2], true, false], ["rondada → atrás", ["rondada", -2], true, false],
			["lateral corriendo", [0], true, false], ["rondada → flic-flac → atrás", ["rondada", "flicflac", -2], true, false]]:
		var st: Dictionary = await _pasada(c[1], Vector2(0, 1) if c[2] else Vector2.ZERO, c[2])
		check("Inercia: %s %s" % [c[0], "cae" if c[3] else "sale de pie"], st.cae == c[3] and (c[3] or st.av.size() >= (c[1] as Array).size()), str(st.av))
	var dob: Dictionary = await _pasada(["doble"])
	check("Inercia: doble atrás parado en llano cae", dob.cae, str(dob.av))
	dob = await _pasada(["rondada", "doble"], Vector2(0, 1), true)
	check("Inercia: rondada → doble atrás sale de pie", not dob.cae and dob.av.size() >= 2, str(dob.av))
	# EL LADO: lo fija el primer truco y los siguientes giran igual aunque ya no se toque el joystick
	for c in [["rondada → cork", ["rondada", "cork"], false], ["rondada → piru", ["rondada", "piru"], false], ["cork → cork a un pie", ["cork", "cork"], true], ["rondada → flic → piru", ["rondada", "flicflac", "piru"], false]]:
		var g := []
		for lado in [-1.0, 1.0]:
			var st: Dictionary = await _pasada(c[1], Vector2.ZERO, false, c[2], lado)
			g.append([st.mano, st.gira, st.cae])
		var bien: bool = not g[0][2] and not g[1][2] and g[0][1].size() > 0 and g[1][1].size() == g[0][1].size()
		if bien:
			for k in 2:
				var todos: Array = g[k][1].duplicate()
				if c[1][0] == "rondada": todos.append(float(g[k][0][0]))       # (el flic-flac no tiene lado)
				bien = bien and todos.all(func(v): return v == todos[0])
			bien = bien and g[0][1][0] == -g[1][1][0]
		check("Lado del combo: %s gira siempre igual, a izquierda y a derecha" % c[0], bien, str(g))
	var lib: Dictionary = await _pasada([-2], Vector2(0, 1), true, false, 0.0, true)
	player.inercia_libre = false
	check("Inercia: con el objeto de Origins el atrás corriendo sale de pie", not lib.cae and lib.av.size() >= 1, str(lib.av))
	Settings.trick_controls = tc

## Mortal desde altura: llega rodando, las zapatillas que se ven pisan el suelo desde el primer instante, no se hunden y no
## despegan al levantarse.
func t_rodar_pisa() -> void:
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	player.global_position.y += 14.0
	player.velocity = Vector3(0, 4.5, -3.5)
	var st := {"rueda": 0, "toca": 9.0, "hunde": 9.0, "flota": 0.0, "pie": 0, "tob": 0.0}
	await run(func(i, f):
		i.flick = Vector2(0, -1) if f == 3 else Vector2.ZERO
		if f < 20: return
		var b := minf(game.rig.human.suela_y("l"), game.rig.human.suela_y("r")) - player.global_position.y
		if st.rueda > 0: st.tob = maxf(st.tob, rad_to_deg(maxf(game.rig.human.tobillo_ang("l"), game.rig.human.tobillo_ang("r"))))
		if player.state == PlayerController.State.ROLL:
			st.rueda += 1
			if st.rueda == 3: st.toca = b
			if st.rueda > 2: st.hunde = minf(st.hunde, b)
		elif st.rueda > 0 and player.state == PlayerController.State.GROUND and st.pie < 24:
			st.pie += 1
			if st.pie > 2: st.flota = maxf(st.flota, b); st.hunde = minf(st.hunde, b), 200)
	check("Caída rodando: pisa al tocar (%.1f cm), no se hunde (%.1f cm) ni flota al levantarse (%.1f cm)" % [st.toca * 100.0, st.hunde * 100.0, st.flota * 100.0],
		st.rueda > 20 and st.pie > 15 and absf(st.toca) < 0.03 and st.hunde > -0.03 and st.flota < 0.05, "")
	check("Caída rodando: ningún tobillo se dobla más de lo que da (%.0f°)" % st.tob, st.tob < 42.0, "")

## Kong con mortal atrás: recibe en cuclillas con las dos palmas en el suelo cerca de un segundo, sin sentarse (la cadera no llega
## al suelo) y se levanta andando, sin despegar los pies.
func t_kong_recepcion() -> void:
	await place(Vector3(22, 0.1, -44.6), Vector3.FORWARD)
	var st := {"d": false, "toca": 0, "cad": 9.0, "vuelo": 0.0, "n": 0}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true; i.flip_press = 99
		i.kong_hold = f > 8 and player.state == PlayerController.State.GROUND and not st.d
		if not st.d and player.state == PlayerController.State.VAULT and player.vault_progress() > 0.12:
			i.flip_press = -2; st.d = true
		if st.d and player.last_landing.has("posa") and player.state == PlayerController.State.GROUND and player.land_timer < 1.8:
			var sk: Skeleton3D = game.rig.human.skeleton
			var y := func(b: String) -> float: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin.y - player.global_position.y
			st.n += 1
			if player.land_timer > 0.2 and player.land_timer < 1.1: st.cad = minf(st.cad, y.call("pelvis"))
			if y.call("hand_l") < 0.13 and y.call("hand_r") < 0.13: st.toca += 1
			if player.land_timer > 1.1 and player.land_timer < 1.3: st.vuelo = maxf(st.vuelo, minf(y.call("ball_l"), y.call("ball_r"))), 330)
	check("Kong atrás: recibe con las dos manos en el suelo (%.2f s) y en cuclillas (cadera a %.2f m)" % [st.toca / 60.0, st.cad],
		st.toca >= 48 and st.toca <= 80 and st.cad > 0.4 and st.cad < 0.7, str(moves))
	check("Kong atrás: se levanta con un pie siempre en el suelo (%.2f m)" % st.vuelo, st.n > 60 and st.vuelo < 0.16, "")

## Cambio de sentido con la cámara de cine: aunque la cámara acabe detrás, el joystick quieto sigue llevando al mismo sitio.
func t_giro_camara() -> void:
	var fx := Settings.camera_fx
	Settings.camera_fx = 1.0
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var cam: Node = game.camera
	cam.snap()
	var st := {"yaw0": player.camera_yaw, "peor": 1.0}
	await run(func(i, f):
		i.sprint = true
		i.move = Vector2(0, 1) if f < 70 else Vector2(0, -1)
		if f > 170: st.peor = minf(st.peor, player.facing.dot(Vector3.BACK)), 290)
	check("Cambio de sentido: con el joystick quieto corre recto hacia donde iba (%.2f)" % st.peor, st.peor > 0.9, "z=%.1f x=%.1f" % [player.global_position.z, player.global_position.x])
	Settings.camera_fx = fx

## Músculos de la cara: cada expresión mueve los suyos, vuelve a reposo, y las secuencias .json se leen y terminan solas.
func t_cara_musculos() -> void:
	var m := CaraMusculos.new()
	var mal := []
	for e: String in CaraMusculos.EXPRESIONES:
		m.expresa(e, 1.0, 0.1)
		for k in 40: m.paso(1.0 / 60.0)
		if e != "neutra" and m.activos().is_empty(): mal.append(e)
	m.expresa("neutra", 1.0, 0.1)
	for k in 90: m.paso(1.0 / 60.0)
	var quieta := Array(m.activos()).all(func(v): return absf(v.y) < 0.03 and absf(v.z) < 0.03)
	check("Cara: %d expresiones mueven sus músculos y la neutra la deja en reposo" % CaraMusculos.EXPRESIONES.size(), mal.is_empty() and quieta, str(mal) + str(m.activos()))
	var seq := CaraMusculos.lee("res://assets/cinematicas/ejemplo.json")
	m.actua(seq)
	var iba := m.fijo
	for k in 60 * 12: m.paso(1.0 / 60.0)
	check("Cara: la secuencia de ejemplo (%d pasos) se representa entera y devuelve la cara al juego" % seq.size(), seq.size() >= 9 and iba and not m.fijo, "")

func t_kong_gainer_plancha() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	# Plancha back: parado delante del muro bajo, ATRÁS
	var r := await _move_case(Vector3(24, 0.1, -26.1), Vector3.FORWARD, func(i, f, st):
		i.flip_press = -2 if f == 3 else 99)
	check("Plancha back: plancha en el muro bajo y mortal atrás, cae en su lado (%s %s z=%.2f)" % [r.moves, r.q, r.pos.z],
		"Plancha Back" in r.kinds and "Plancha Back" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"] and r.pos.z > -26.5, "")
	# Kong gainer corriendo hacia la valla (ATRÁS un poco antes de llegar)
	r = await _move_case(Vector3(39, 0.1, -11), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 1); i.sprint = true
		i.flip_press = 99
		if not st.done and player.global_position.z <= -17.2:
			i.flip_press = -2; st.done = true)
	check("Kong gainer corriendo: kong en la valla y mortal atrás por encima (%s %s z=%.2f)" % [r.moves, r.q, r.pos.z],
		"Kong Gainer" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"] and r.pos.z < -20.6, "")
	# Desde parado en la plataforma empujando hacia la valla: plancha back pasando la valla y cae de 1,6 m
	r = await _move_case(Vector3(32.5, 1.62, -30.35), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 0.6) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.flip_press = -2 if f == 4 else 99)
	check("Parado empujando hacia la valla: plancha back pasándola y cae de altura (%s %s y=%.2f)" % [r.moves, r.q, r.pos.y],
		"Plancha Back Over" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"] and r.pos.y < 0.3 and r.pos.z < -31.2, "")
	# Matriz en los muros del parque (0,7 m · 1,3 m de 2 m de fondo · caja de 1,1 m): pegado y
	# quieto = plancha back en su lado · parado empujando = plancha back pasando el muro ·
	# en carrera a 1 m = kong gainer. Muro de 1,9 m (demasiado alto): palm flip / wall flip.
	for w in [["0,7 m", -44.0, 28.5], ["1,3 m", -50.0, 28.5], ["caja 1,1 m", -49.5, 22.0]]:
		var fz: float = w[1]
		var wx: float = w[2]
		var a := await _move_case(Vector3(wx, 0.02, fz + 0.62), Vector3.FORWARD, func(i, f, st):
			i.flip_press = -2 if f == 3 else 99)
		var b := await _move_case(Vector3(wx, 0.02, fz + 0.62), Vector3.FORWARD, func(i, f, st):
			i.move = Vector2(0, 0.7) if player.state == PlayerController.State.GROUND else Vector2.ZERO
			i.flip_press = -2 if f == 3 else 99)
		var c := await _move_case(Vector3(wx, 0.02, fz + 3.6), Vector3.FORWARD, func(i, f, st):
			i.move = Vector2(0, 1) if player.state == PlayerController.State.GROUND else Vector2.ZERO
			i.flip_press = 99
			if not st.done and player.global_position.z <= fz + 1.0:
				i.flip_press = -2; st.done = true)
		var good := func(rr: Dictionary, name: String) -> bool:
			return name in rr.moves and rr.q.size() > 0 and rr.q[-1] in ["perfect", "clean"]
		check("Muro %s: pegado = plancha back en su lado · empujando = pasando el muro · carrera = kong gainer (%s | %s | %s)" % [w[0], a.moves, b.moves, c.moves],
			good.call(a, "Plancha Back") and a.pos.z > fz + 0.3 and good.call(b, "Plancha Back Over") and b.pos.z < fz - 0.4
			and good.call(c, "Kong Gainer") and c.pos.z < fz - 0.4, "")
	var hw := await _move_case(Vector3(28.5, 0.02, -56.0 + 0.62), Vector3.FORWARD, func(i, f, st):
		i.flip_press = -2 if f == 3 else 99)
	var hr := await _move_case(Vector3(28.5, 0.02, -56.0 + 3.6), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 1) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.flip_press = 99
		if not st.done and player.global_position.z <= -56.0 + 0.9:
			i.flip_press = -2; st.done = true)
	check("Muro de 1,9 m: ATRÁS pegado = palm flip, en carrera = wall flip; nunca un saltito contra el muro (%s | %s)" % [hw.moves, hr.moves],
		"Palm Flip" in hw.moves and "Wall Flip" in hr.moves and not ("crash" in hw.q) and not ("crash" in hr.q), "")
	# Corriendo hacia el borde de la plataforma: manos en el borde y mortal atrás en la caída
	r = await _move_case(Vector3(30.4, 1.7, -28.5), Vector3.RIGHT, func(i, f, st):
		i.move = Vector2(0, 1) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.sprint = true
		i.flip_press = 99
		if not st.done and player.global_position.x >= 33.7:
			i.flip_press = -2; st.done = true)
	check("Kong gainer en el borde de una altura (%s %s x=%.2f)" % [r.moves, r.q, r.pos.x],
		"Kong Gainer" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"] and r.pos.x > 35.3 and r.pos.y < 0.3, "")
	# ATRÁS durante el apoyo de un kong normal: el mortal empieza encima del obstáculo
	r = await _move_case(Vector3(22, 0.1, -44.6), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 1); i.sprint = true
		i.flip_press = 99
		i.kong_hold = f > 8 and player.state == PlayerController.State.GROUND and not st.done
		if not st.done and player.state == PlayerController.State.VAULT and player.vault_progress() > 0.15:
			i.flip_press = -2; st.done = true)
	check("Kong + ATRÁS en el apoyo = kong gainer encima de la caja (%s %s z=%.2f)" % [r.moves, r.q, r.pos.z],
		"Kong Vault" in r.kinds and "Kong Gainer" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"] and r.pos.z < -50.6, "")
	# ATRÁS en llano sin obstáculo: sigue siendo un mortal normal (no se inventa un kong)
	r = await _move_case(Vector3(-35, 0.1, 35), Vector3.FORWARD, func(i, f, st):
		i.flip_press = -2 if f == 3 else 99)
	check("ATRÁS sin obstáculo delante: no hay plancha ni kong", r.kinds.is_empty() and not ("Kong Gainer" in r.moves), str(r.moves))
	Settings.trick_controls = old_mode

## Gimnasio de parkour: los movimientos salen en sus obstáculos (barra suelta, caja, muros de
## madera, foso de espuma y muro alto).
func t_gym() -> void:
	var gc := Vector3(-130, 0, -15)
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	var r := await _move_case(gc + Vector3(-12, 0.02, 16.5), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 1); i.sprint = true
		i.vault_pressed = player.global_position.z - gc.z <= 12.6)
	check("Gimnasio: barra suelta de 1 m (hueco debajo) = vault (%s)" % str(r.moves), r.kinds.size() > 0 and r.pos.z < gc.z + 10.5, str(r.kinds))
	r = await _move_case(gc + Vector3(-12, 0.02, 9.6), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 1) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.flip_press = 99
		if not st.done and player.global_position.z - gc.z <= 6.5:
			i.flip_press = -2; st.done = true)
	check("Gimnasio: kong + mortal atrás en la caja de madera (%s %s)" % [r.moves, r.q], "Kong Gainer" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"], "")
	r = await _move_case(gc + Vector3(-12, 0.02, -0.25), Vector3.FORWARD, func(i, f, st):
		i.flip_press = -2 if f == 3 else 99)
	check("Gimnasio: plancha back en el muro fino de 1 m (%s %s)" % [r.moves, r.q], "Plancha Back" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"], "")
	r = await _move_case(gc + Vector3(-12, 0.02, -6.38), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(0, 0.7) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.flip_press = -2 if f == 3 else 99)
	check("Gimnasio: plancha back pasando el muro de 1,3 m (%s %s)" % [r.moves, r.q], "Plancha Back Over" in r.moves and r.q.size() > 0 and r.q[-1] in ["perfect", "clean"], "")
	r = await _move_case(gc + Vector3(14, 4.0, -13.5), Vector3.RIGHT, func(i, f, st):
		i.flick = Vector2(0, 1) if f == 2 else Vector2.ZERO, 300)
	check("Gimnasio: en el foso de espuma una mala caída no es caída (%s)" % str(r.q), r.q.size() > 0 and r.q[-1] != "crash" and not (PlayerController.State.CRASH in [player.state]), "")
	Settings.trick_controls = 0
	r = await _move_case(gc + Vector3(-15.75, 0.02, -1), Vector3.FORWARD, func(i, f, st):
		i.move = Vector2(-0.12 if player.global_position.z - gc.z < -9.0 else 0.0, 1.0); i.sprint = true
		i.jump_pressed = player.global_position.z - gc.z < -9.5 and player.state == PlayerController.State.GROUND
		i.jump_held = player.global_position.z - gc.z < -9.5, 300)
	check("Gimnasio: wall run en el muro alto de madera (%s)" % str(r.moves), "Wall Run" in r.moves, "")
	Settings.trick_controls = old_mode
	game.start_mode("freerun")
	await frames(5)

## Joystick de movimiento preciso: un toque pequeño mueve centímetros (paso lento), la velocidad
## crece con la inclinación (andar · correr · sprint) y un roce en el centro no mueve.
func t_precise_move() -> void:
	var dists := []
	for m in [0.15, 0.45, 1.0]:
		await place(Vector3(-35, 0.02, 35), Vector3.FORWARD)
		var p0 := player.global_position
		await run(func(i, f): i.move = Vector2(0, m) if f < (18 if m < 1.0 else 36) else Vector2.ZERO, 70)      # a fondo hay arrancada: primero se agacha
		dists.append(player.global_position.distance_to(p0))
	check("Joystick preciso: toque pequeño = centímetros (%.2f m), medio = andar (%.2f m), a fondo = correr (%.2f m, 0,6 s)" % dists,
		dists[0] < 0.2 and dists[1] > dists[0] * 1.8 and dists[1] < 0.6 and dists[2] > dists[1] * 2.2, "")
	# Paso preciso: cambiar de dirección despacio va recto (sin curva)
	await place(Vector3(-35, 0.02, 30), Vector3.FORWARD)
	var dev := {"m": 0.0}
	await run(func(i, f):
		i.move = Vector2(0.35, 0) if f < 30 else Vector2(-0.35, 0)
		dev.m = maxf(dev.m, absf(player.global_position.z - 30.0)), 60)
	check("Paso preciso: derecha → izquierda despacio sin curva (desvío %.3f m)" % dev.m, dev.m < 0.03, "")
	# Junto a un muro (gimnasio): llega a ~10 cm y empujando en diagonal no se desliza haciendo arcos
	game.start_mode("gym")
	await frames(5)
	await place(Vector3(-143.0, 0.02, -28.0), Vector3.LEFT)
	await run(func(i, f): i.move = Vector2(0, 0.3), 260)
	var cgap := player.global_position.x + 146.4
	await place(Vector3(-145.6, 0.02, -28.0), Vector3.LEFT)
	var zs := player.global_position.z
	await run(func(i, f): i.move = Vector2(0.25, 0.4), 120)
	var slide := absf(player.global_position.z - zs)
	check("Junto a un muro: se acerca hasta tocarlo (centro a %.2f m) y en diagonal solo avanza lo paralelo (%.2f m en 2 s)" % [cgap, slide],
		cgap < 0.3 and slide < 1.0, "")
	game.start_mode("freerun")
	await frames(5)
	check("Joystick táctil: zona muerta en el centro y recorrido completo al borde",
		TouchControls.joy_shape(Vector2(0, 0.08)) == Vector2.ZERO and TouchControls.joy_shape(Vector2(0, 1.0)).y > 0.99
		and TouchControls.joy_shape(Vector2(0, 0.3)).y < 0.3, "")

## GIRO AÉREO ANALÓGICO (joystick morado): las 10 pruebas pedidas. Mismo motor que el juego.
func _twist_flight(flick: Vector2, twist_of: Callable, extra := Callable(), from_height := 0.0) -> Dictionary:
	await place(Vector3(-35, 0.02, 30), Vector3.FORWARD)
	if from_height > 0.0:
		player.global_position.y = from_height
		player.velocity = Vector3(0, 4.5, 0)
		player._enter_air("stand")
	var st := {"rates": [], "totals": [], "land_rate": 0.0}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = flick if f == 0 else Vector2.ZERO; i.jump_held = true
		i.stick_twist = true
		var tw: Array = twist_of.call(f)
		i.twist = float(tw[0]); i.twist_held = bool(tw[1])
		if extra.is_valid():
			extra.call(i, f)
		if player.state == PlayerController.State.AIR:
			st.rates.append(float(player.tricks.rate.get("twist", 0.0)))
			st.totals.append(float(player.tricks.total.get("twist", 0.0)))
			st.land_rate = float(player.tricks.rate.get("twist", 0.0)), 240,
		func(): return _f > 20 and player.state == PlayerController.State.GROUND)
	st["moves"] = moves.duplicate()
	st["q"] = landings.map(func(l): return l.quality)
	return st

func t_air_twist_control() -> void:
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 0
	var ok_land := func(r: Dictionary) -> bool: return r.q.size() > 0 and r.q[-1] != "crash"
	# 1-2. Front flip con giro horario y antihorario
	var cw := await _twist_flight(Vector2(0, 1), func(f): return [1.0, true] if f > 4 and f < 40 else [0.0, false])
	var ccw := await _twist_flight(Vector2(0, 1), func(f): return [-1.0, true] if f > 4 and f < 40 else [0.0, false])
	check("Giro aéreo 1: Front Flip + derecha = giro horario (%s %s)" % [cw.moves, cw.q], cw.rates.max() > 10.0 and cw.rates.min() >= -0.01 and ok_land.call(cw), "")
	check("Giro aéreo 2: Front Flip + izquierda = giro antihorario (%s %s)" % [ccw.moves, ccw.q], ccw.rates.min() < -10.0 and ccw.rates.max() <= 0.01 and ok_land.call(ccw), "")
	# 3. Inversión a mitad del mortal
	var inv := await _twist_flight(Vector2(0, 1), func(f): return [1.0 if f < 24 else -1.0, true] if f > 4 else [0.0, false])
	var flip_at := -1
	for k in range(1, inv.rates.size()):
		if inv.rates[k - 1] > 0.0 and inv.rates[k] <= 0.0:
			flip_at = k
	check("Giro aéreo 3: inversión a mitad del mortal, inmediata (cambia en %d fotogramas) y aterriza (%s)" % [flip_at - 20, inv.q],
		flip_at > 0 and flip_at - 20 <= 12 and inv.rates.min() < -8.0 and ok_land.call(inv), "")
	# 4. Doble mortal con giro
	var dbl := await _twist_flight(Vector2(0, -1), func(f): return [0.7, true] if f > 6 and f < 30 else [0.0, false],
		func(i, f): i.double_flip = f == 0, 4.0)      # (doble: desde 4 m; desde parado no da tiempo)
	check("Giro aéreo 4: doble mortal combinando giro (%s %s)" % [dbl.moves, dbl.q], dbl.rates.max() > 6.0 and ok_land.call(dbl), "")
	# 5. Corkscrew con cambios de dirección
	# (el cork desde parado carga la patada en el suelo: el cambio de sentido va por tiempo de vuelo)
	var crk := await _twist_flight(Vector2.ZERO, func(f):
			if player.state != PlayerController.State.AIR:
				return [0.0, false]
			var at: float = player.tricks.air_time
			return [1.0 if at < 0.3 else -1.0, true] if at < 0.7 else [0.0, false],
		func(i, f): i.cork_request = f == 0)
	check("Giro aéreo 5: corkscrew con cambios de dirección (%s %s)" % [crk.moves, crk.q], crk.rates.max() > 4.0 and crk.rates.min() < -4.0 and ok_land.call(crk), "")
	# 6. Frenado antes del aterrizaje: dedo en el centro frena más rápido que soltar
	var brk := await _twist_flight(Vector2(0, 1), func(f): return [1.0, true] if f > 4 and f < 33 else ([0.0, true] if f >= 33 else [0.0, false]))
	var rel := await _twist_flight(Vector2(0, 1), func(f): return [1.0, true] if f > 4 and f < 33 else [0.0, false])
	var stop_b := -1
	var stop_r := -1
	for k in range(22, brk.rates.size()):
		if stop_b < 0 and absf(brk.rates[k]) < 0.5: stop_b = k
	for k in range(22, rel.rates.size()):
		if stop_r < 0 and absf(rel.rates[k]) < 0.5: stop_r = k
	check("Giro aéreo 6: frenado antes de aterrizar (centro frena en %d fotogramas, soltar en %d) y para (%.2f rad/s al caer)" % [stop_b - 22, stop_r - 22, brk.land_rate],
		stop_b > 0 and stop_r > 0 and stop_b < stop_r and absf(brk.land_rate) < 0.5 and ok_land.call(brk), "")
	# 8. Soltar el joystick en vuelo: inercia natural (no se corta de golpe ni se encaja a la fuerza)
	var rel_i := 0
	for k in range(1, rel.rates.size()):
		if rel_i == 0 and rel.rates[k] < rel.rates[k - 1] - 0.01 and rel.rates[k - 1] > 10.0:
			rel_i = k
	var r3: float = rel.rates[min(rel_i + 3, rel.rates.size() - 1)]
	var step0: float = rel.rates[rel_i - 1] - rel.rates[rel_i] if rel_i > 0 else 99.0
	check("Giro aéreo 8: al soltar decelera con inercia y sin saltos (3 fotogramas después aún %.1f rad/s; primer paso %.2f)" % [r3, step0],
		r3 > 7.0 and step0 < 1.8, "")
	# 9. Cambios rápidos de dirección sin bloqueos
	var zig := await _twist_flight(Vector2(0, -1), func(f): return [1.0 if (f / 6) % 2 == 0 else -1.0, true] if f > 4 and f < 52 else [0.0, false])   # (el giro va dentro del mortal: cambios cada 6 fotogramas)
	var flips := 0
	for k in range(1, zig.rates.size()):
		if signf(zig.rates[k]) != signf(zig.rates[k - 1]) and zig.rates[k] != 0.0 and zig.rates[k - 1] != 0.0:
			flips += 1
	check("Giro aéreo 9: cambios rápidos de dirección sin bloqueos (%d cambios de sentido) (%s)" % [flips, zig.q], flips >= 4 and ok_land.call(zig), "")
	# 10. Velocidad proporcional a la inclinación y aterrizajes con distintas velocidades
	var half := await _twist_flight(Vector2(0, 1), func(f): return [0.5, true] if f > 4 and f < 40 else [0.0, false])
	check("Giro aéreo 10: media inclinación gira más despacio (%.1f vs %.1f rad/s) y ambos aterrizan (%s / %s)" % [half.rates.max(), cw.rates.max(), half.q, cw.q],
		half.rates.max() < cw.rates.max() * 0.75 and half.rates.max() > 2.0 and ok_land.call(half), "")
	Settings.trick_controls = old_mode
	# 7. Multitáctil (modo gestos, botones táctiles reales): mover + GIRO + botón de mortal a la vez;
	# pulsar el mortal no corta el giro
	var touch: TouchControls = game.ui.touch
	Settings.trick_controls = 5
	Settings.force_touch_ui = true
	touch.visible = true
	touch.size = Vector2(1542, 720)
	game.router.scripted = Callable()
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var mk := func(idx: int, pos: Vector2, pressed: bool) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = pressed
		touch._on_touch(e)
	var dr := func(idx: int, pos: Vector2) -> void:
		var e := InputEventScreenDrag.new(); e.index = idx; e.position = pos; e.relative = Vector2.ZERO
		touch._on_drag(e)
	mk.call(14, touch._jump_center(), true); touch._time += 0.3; mk.call(14, touch._jump_center(), false)
	var mt := {"stage": 0, "before": 0.0, "after": 0.0}
	for k in 200:
		await get_tree().physics_frame
		touch.air_mode = player.state == PlayerController.State.AIR
		if mt.stage == 0 and player.state == PlayerController.State.AIR:
			mk.call(20, Vector2(200, 560), true); dr.call(20, Vector2(200, 480))           # mover
			var rc := touch._rot_center()
			mk.call(21, rc, true); dr.call(21, rc + Vector2(90, 0))                           # GIRO a la derecha
			mk.call(11, touch.flip_button_center(0), true); mk.call(11, touch.flip_button_center(0), false)   # ATRÁS
			mt.stage = 1
		elif mt.stage == 1 and player.tricks.air_time > 0.3:
			mt.before = float(player.tricks.rate.get("twist", 0.0))
			mk.call(12, touch.flip_button_center(0), true); mk.call(12, touch.flip_button_center(0), false)   # otra pulsación
			mt.stage = 2
		elif mt.stage == 2 and player.tricks.air_time > 0.42:
			mt.after = float(player.tricks.rate.get("twist", 0.0))
			mt.stage = 3
		if mt.stage == 3 and player.state != PlayerController.State.AIR:
			break
	mk.call(21, touch._rot_center(), false); mk.call(20, Vector2(200, 480), false)
	touch.air_mode = false
	check("Giro aéreo 7: mover + GIRO + botón de mortal a la vez; el botón no corta el giro (%.1f → %.1f rad/s)" % [mt.before, mt.after],
		mt.before > 3.0 and mt.after > 3.0, str(moves))
	Settings.trick_controls = old_mode
	game.router.scripted = _drive

func _ray_y(x: float, z: float, from_y := 60.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, z), Vector3(x, -40, z), 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else -999.0

## Mundo abierto (WorldBuilder): alturas de salto 3-30 m con agua profunda, suelo continuo entre
## distritos (sin agujeros), salida del agua andando por la orilla, salto real de 30 m y coste.
func t_open_world() -> void:
	var li: Dictionary = game.level_info
	var lp: Dictionary = li.get("launch_points", {})
	# 1 · Alturas de acantilado pedidas: 3, 5, 8, 10, 15, 20, 25 y 30 m sobre el mar
	var missing := []
	for h in [3.0, 5.0, 8.0, 10.0, 15.0, 20.0, 25.0, 30.0]:
		var found := false
		for k in lp:
			if absf(lp[k].h - h) < 0.6 and not k.begins_with("Cascada") and not k.begins_with("Poza"):
				found = true
		if not found:
			missing.append(h)
	check("Mundo: acantilados de 3, 5, 8, 10, 15, 20, 25 y 30 m", missing.is_empty(), "faltan %s" % str(missing))
	# 2 · Cada saliente es roca firme (colisión justo a su altura) y tiene agua profunda al lado
	var bad := []
	for k in lp:
		if lp[k].get("land", false):
			continue                         # saltos a tierra del spot (con foso de arena)
		var p: Vector3 = lp[k].pos
		var gy := _ray_y(p.x, p.z, p.y + 3.0)
		var deep := false
		for w in li.water:
			var depth: float = w.size.y
			var drop: float = p.y - w.end.y
			var dx := maxf(maxf(w.position.x - p.x, p.x - w.end.x), 0.0)
			var dz := maxf(maxf(w.position.z - p.z, p.z - w.end.z), 0.0)
			# profundidad necesaria según la caída: 3,5 m para saltos bajos, 8 m desde 18 m o más
			if drop > 0.0 and sqrt(dx * dx + dz * dz) < 4.0 and depth >= clampf(drop * 0.45, 3.5, 8.0):
				deep = true
		# y el fondo real (rayo) es hondo en algún punto a 3-9 m del borde: se cae en agua, no en tierra
		var real := false
		var near_w := (li.water as Array).filter(func(w: AABB): return w.grow(10.0).has_point(Vector3(p.x, w.get_center().y, p.z)))
		for r in [3.0, 5.0, 7.0, 9.0]:
			for a in 16:
				if real:
					break
				var q: Vector3 = p + Vector3(cos(TAU * a / 16.0), 0, sin(TAU * a / 16.0)) * r
				for w: AABB in near_w:
					if w.has_point(Vector3(q.x, w.end.y - 0.2, q.z)) and _ray_y(q.x, q.z, w.end.y - 0.1) < w.end.y - 3.0:
						real = true
						break
		if absf(gy - p.y) > 0.35 or not deep or not real:
			bad.append("%s (suelo %.2f, agua %s, fondo hondo %s)" % [k, gy, deep, real])
	check("Mundo: salientes firmes con agua profunda debajo (%d)" % lp.size(), bad.is_empty() and lp.size() >= 12, str(bad))
	# 3 · Suelo continuo del centro a cada distrito (ningún agujero ni caída al vacío)
	var routes := [["industrial", Vector3(0, 0, -60), Vector3(20, 0, -100)], ["puerto", Vector3(40, 0, -80), Vector3(98, 0, -100)],
		["residencial", Vector3(-30, 0, -20), Vector3(-100, 0, -21)], ["gimnasio", Vector3(-100, 0, -22), Vector3(-125, 0, -22)],
		["azoteas", Vector3(30, 0, -40), Vector3(97, 0, -50)], ["paseo y playa", Vector3(30, 0, -2), Vector3(140, 0, -2)],
		["parque", Vector3(0, 0, 30), Vector3(0, 0, 103)], ["sendero costa", Vector3(70, 0, 80), Vector3(70, 0, 95)],
		["prado al mar", Vector3(60, 0, 52), Vector3(98, 0, 52)]]
	var holes := []
	for r in routes:
		var n := int(r[1].distance_to(r[2]) / 1.5)
		for i in n + 1:
			var q: Vector3 = r[1].lerp(r[2], float(i) / n)
			if _ray_y(q.x, q.z) < -0.2:
				holes.append("%s en (%.0f, %.0f)" % [r[0], q.x, q.z])
				break
	check("Mundo: todas las zonas conectadas por suelo (%d rutas)" % routes.size(), holes.is_empty(), str(holes))
	# 3b · Corriendo de una zona a otra no se traba en bordillos ni juntas de suelo
	var stuck := []
	for rt in [["centro→parque", Vector3(-35, 0.1, 40), Vector3.BACK], ["centro→paseo", Vector3(38, 0.1, -2), Vector3.RIGHT],
			["centro→residencial", Vector3(-40, 0.1, -22), Vector3.LEFT], ["centro→industrial", Vector3(-30, 0.1, -66), Vector3.FORWARD]]:
		await place(rt[1], rt[2])
		var wd: Vector3 = rt[2]
		await run(func(i, f):
			var y := player.camera_yaw
			var fwd := Vector3(-sin(y), 0, -cos(y))
			var rgt := Vector3(cos(y), 0, -sin(y))
			i.move = Vector2(wd.dot(rgt), wd.dot(fwd)); i.sprint = true, 120)
		var adv := (player.global_position - (rt[1] as Vector3)).dot(wd)
		if adv < player.t.sprint_speed * 1.1:      # 2 s a tope, arrancada incluida
			stuck.append("%s (avanza %.1f m)" % [rt[0], adv])
	check("Mundo: corriendo entre zonas no se traba (bordillos a ras)", stuck.is_empty(), str(stuck))
	# 3c · TODO el mapa se recorre haciendo parkour: cada tejado, plataforma, contenedor, muro o
	# mueble pisable se alcanza desde el suelo con los movimientos del atleta (ParkourGraph)
	var pg := ParkourGraph.new()
	pg.build(li.world_solids, li.world_ramps, li.water)
	pg.terrain = li.get("terrain", {})
	var n_ok := pg.flood()
	var unreach := pg.unreachable(2.0).filter(func(t): return t.area < 3000.0)   # (las colinas del borde no cuentan)
	var shown := unreach.slice(0, 6).map(func(t): return "(%.0f, %.1f, %.0f) %.0f m²" % [(t.x0 + t.x1) * 0.5, t.y, (t.z0 + t.z1) * 0.5, t.area])
	check("Mundo: todo recorrible haciendo parkour (%d de %d superficies alcanzables desde el suelo)" % [n_ok, pg.tops.size()],
		unreach.is_empty(), "inalcanzables: %s" % str(shown))
	# 3d · Spot de parkour: torres de 2,5 y 4 m con foso de arena; un mortal desde la de 4 m cae bien
	await place(Vector3(85.0, 4.1, 84.5), Vector3.LEFT)
	var flip := {"done": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.7)
		if not flip.done and player.state == PlayerController.State.AIR:
			i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
			flip.done = true, 240,
		func(): return flip.done and player.state != PlayerController.State.AIR and _f > 10)
	var lq: String = landings[-1].quality if not landings.is_empty() else "-"
	check("Spot de parkour: mortal desde la torre de 4 m al foso de arena (%s, %s)" % [str(moves), lq],
		flip.done and lq != "crash" and lq != "-", "")
	# 4 · Rendimiento: geometría fusionada (pocas mallas para miles de piezas)
	# (la isla entera tiene más mallas que la ciudad sola: lo que cuesta en el móvil es lo que se
	# dibuja a la vez, así que se cuentan las mallas visibles desde cada aparición)
	var mis := []
	for kn in ["OpenWorld", "Districts", "CityFill"]:
		for nd in game.find_children(kn, "Node3D", true, false):
			for mi in nd.get_children():
				if mi is MeshInstance3D:
					mis.append(mi)
	var worst := {"n": 0, "at": ""}
	for k in li.spawns:
		var sp: Vector3 = li.spawns[k][0]
		var c := 0
		for mi: MeshInstance3D in mis:
			if (mi.global_transform * mi.get_aabb()).get_center().distance_to(sp) < mi.visibility_range_end:
				c += 1
		if c > worst.n:
			worst = {"n": c, "at": k}
	check("Mundo: geometría fusionada (%d piezas en %d mallas; como mucho %d visibles a la vez, en %s)" % [li.get("world_pieces", 0), li.get("world_meshes", 0), worst.n, worst.at],
		li.get("world_pieces", 0) > 1500 and worst.n < 520, "")
	# Ciudad sin descampados: barrio oeste con manzanas (edificios de más de 5 m) y barras
	var tall := 0
	for s2: AABB in li.world_solids:
		if s2.end.y > 5.0 and s2.position.y < 0.5 and s2.size.x > 5.0 and s2.size.z > 5.0 \
				and s2.position.x > -170.0 and s2.end.x < -112.0 and s2.position.z > -80.0 and s2.end.z < 48.0:
			tall += 1
	check("Mundo: barrio oeste denso (%d edificios, %d nuevos, %d barras, %d muebles)" % [tall, li.get("fill_buildings", 0), li.get("fill_bars", 0), li.get("fill_props", 0)],
		tall >= 10 and li.get("fill_buildings", 0) >= 16 and li.get("fill_bars", 0) >= 6 and li.get("fill_props", 0) >= 120, "")
	# 5 · Salto de 30 m desde la Punta: cae al agua de la cala 3 y nada
	await place(Vector3(125, 29.6, 195.5), Vector3.FORWARD)
	var land_y: float = player.global_position.y
	await run(func(i, f): i.move = Vector2(0, 1), 400, func(): return waters.size() > 0)
	check("Mundo: salto de 30 m desde la Punta al agua (sale de y=%.1f)" % land_y,
		waters.size() > 0 and player.state == S().SWIM and waters[0].height > 28.0, str(waters))
	# 6 · Nadando hacia la playa se sale andando por la rampa de arena (sin trepar)
	await place(Vector3(172, -1.7, 0), Vector3.LEFT)        # (mar adentro: la playa de la isla sube suave hasta x≈146)
	var swam: bool = player.state == S().SWIM
	await run(func(i, f): i.move = Vector2(0, 1), 900, func(): return player.state == S().GROUND and player.global_position.x < 155.0)
	check("Mundo: sale del mar andando por la orilla (nadaba: %s, x=%.1f)" % [swam, player.global_position.x],
		swam and player.state == S().GROUND and player.global_position.x < 155.0, str(player.state))
	game.start_mode("freerun")
	game.camera.set_process(false)

## Distritos del mundo principal (Origins, Neon, Skyline, Academy): suelo y apariciones firmes,
## se entra corriendo desde la avenida, coste acotado, cama elástica, foso de espuma, atmósfera
## propia de cada zona y viaje desde la pausa.
func t_districts() -> void:
	var li: Dictionary = game.level_info
	# 1 · Cada aparición de distrito está sobre suelo firme
	var bad := []
	for k in ["origins", "neon", "skyline", "sky_core", "academy", "meeting"]:
		var sp: Vector3 = li.spawns[k][0]
		var gy := _ray_y(sp.x, sp.z, sp.y + 1.0)
		if absf(gy - (sp.y - 0.1)) > 0.3:
			bad.append("%s (suelo %.2f)" % [k, gy])
	check("Distritos: las 6 apariciones están sobre suelo firme", bad.is_empty(), str(bad))
	# 2 · Suelo continuo de la ciudad a cada distrito cruzando la avenida (sin agujeros)
	var holes := []
	# (los distritos están colocados alrededor de la rotonda de la Corona: rutas desde su borde)
	var dr := []
	for k in ["origins", "neon", "skyline", "academy", "meeting"]:
		var sp: Vector3 = li.spawns[k][0]
		var dd := Vector3(sp.x - WorldLayout.CENTER.x, 0, sp.z - WorldLayout.CENTER.z).normalized()
		dr.append([k, WorldLayout.CENTER + dd * (WorldLayout.CROWN_R + 3.0), Vector3(sp.x, 0, sp.z)])
	for r in dr:
		var n := int(r[1].distance_to(r[2]) / 1.5)
		for i in n + 1:
			var q: Vector3 = r[1].lerp(r[2], float(i) / n)
			if _ray_y(q.x, q.z) < -0.2:
				holes.append("%s en (%.0f, %.0f)" % [r[0], q.x, q.z])
				break
	check("Distritos: suelo continuo desde la ciudad (5 rutas)", holes.is_empty(), str(holes))
	# 3 · Desde la avenida se entra corriendo en cada distrito sin trabarse
	var stuck := []
	for rt in [["origins", Vector3(-127.5, 0.1, -185)], ["neon", Vector3(-40, 0.1, -185)], ["skyline", Vector3(9.5, 0.1, -185)]]:
		await place(rt[1], Vector3.FORWARD)
		await run(func(i, f):
			var y := player.camera_yaw
			i.move = Vector2(Vector3.FORWARD.dot(Vector3(cos(y), 0, -sin(y))), Vector3.FORWARD.dot(Vector3(-sin(y), 0, -cos(y))))
			i.sprint = true, 120)
		var adv: float = (rt[1] as Vector3).z - player.global_position.z
		if adv < player.t.sprint_speed * 1.1:      # 2 s a tope, arrancada incluida
			stuck.append("%s (avanza %.1f m)" % [rt[0], adv])
	check("Distritos: se entra corriendo desde la avenida", stuck.is_empty(), str(stuck))
	# 4 · Coste: geometría de los distritos fusionada por trozos de 96 m
	check("Distritos: geometría fusionada (%d piezas en %d mallas)" % [li.get("district_pieces", 0), li.get("district_meshes", 0)],
		li.get("district_pieces", 0) > 4000 and li.get("district_meshes", 999) < 260, "")
	# 5 · Academia: corriendo hacia una cama elástica lanza alto
	check("Academia: parque de camas elásticas (9 camas + pista larga)", li.get("trampolines", 0) == 10 and li.get("trampolines_list", []).size() == 10, "")
	var ar: Array = DistrictBuilder.DISTRICTS.filter(func(d): return d.id == "academy")[0].rect
	check("Academia: no pisa el parque competitivo (x −170..−45, z −165..−80)",
		Rect2(ar[0], ar[1], ar[2] - ar[0], ar[3] - ar[1]).intersection(Rect2(-170, -165, 125, 85)).get_area() == 0.0, str(ar))
	# (el rebote de las camas elásticas se comprueba en t_trampolines)
	# 6 · Foso de espuma: mortal desde la plataforma de 4,5 m, nunca recepción dura
	await place(WorldLayout.to_final(Vector3(-127.3, 4.6, -491.6)), Vector3.FORWARD)   # (Academia colocada en la isla)
	landings.clear()
	var fl := {"done": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.8)
		if not fl.done and player.state == PlayerController.State.AIR:
			i.pattern = {"id": "front", "ok": true, "kind": "pattern", "side": 1}
			fl.done = true, 240,
		func(): return fl.done and player.state != PlayerController.State.AIR and _f > 10)
	var lq: String = landings[-1].quality if not landings.is_empty() else "-"
	check("Academia: mortal al foso de espuma sin recepción dura (%s)" % lq, fl.done and lq != "crash" and lq != "-", "")
	# 7 · Atmósfera: Neon de noche, Skyline con sol bajo, la ciudad igual que siempre
	var atm: ZoneAtmosphere = game.atmosphere
	var vn := atm.blend_at(Vector3(-40, 0, -300))
	var vs := atm.blend_at(Vector3(50, 0, -300))
	var vc := atm.blend_at(Vector3(0, 0, 0))
	check("Atmósfera: Neon de noche (sol %.2f), Skyline hora dorada (sol a %.0f°), ciudad sin cambios" % [vn.sun_e, vs.sun_r.x],
		vn.sun_e < 0.5 and vs.sun_r.x > -25.0 and is_equal_approx(vc.sun_e, atm.base.sun_e) and (vn.top as Color).v < 0.15, "")
	check("Atmósfera: transición suave en el borde (peso a 20 m fuera = %.2f)" % ZoneAtmosphere.zone_weight("neon", Vector3(-40, 0, -170)),
		ZoneAtmosphere.zone_weight("neon", Vector3(-40, 0, -170)) > 0.2 and ZoneAtmosphere.zone_weight("neon", Vector3(-40, 0, -170)) < 0.8
		and ZoneAtmosphere.zone_weight("neon", Vector3(-40, 0, -100)) == 0.0, "")
	var loop := ZoneAtmosphere.make_loop("neon")
	check("Atmósfera: ambiente sonoro en bucle por distrito", loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.data.size() > 40000, "")
	# 8 · Viaje desde la pausa a un distrito
	game.travel_to("skyline")
	await get_tree().physics_frame
	var d: float = player.global_position.distance_to(li.spawns.skyline[0])
	check("Viaje: desde la pausa al distrito Skyline (a %.2f m de la aparición)" % d, d < 1.0 and not game.paused, "")
	game.start_mode("freerun")
	game.camera.set_process(false)

## Entorno interactivo: barandillas, muretes y azoteas dan trucos solos (sin botón) y los
## gráficos nuevos (viento en las copas, resplandor del neón) respetan los presets.
func t_env_tricks() -> void:
	var walk := func(wd: Vector3, frames: int, sc := 0.5):
		await run(func(i, f):
			var y := player.camera_yaw
			i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y)))) * sc, frames)
	# 1 · Andar por la barandilla del paseo (1 m): equilibrio con brazos en cruz
	await place(Vector3(100.2, 1.15, -36), Vector3.FORWARD)
	await run(func(i, f): pass, 30)
	var stays: bool = player.global_position.y > 0.95 and player._on_rail()
	moves.clear()
	var bw := {"max": 0.0}
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.FORWARD
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y)))) * 0.5
		bw.max = maxf(bw.max, player.balance_w), 120)
	check("Entorno: de pie en la barandilla (%s) y andando por ella sale Rail Balance con brazos en cruz (%.2f)" % [stays, bw.max],
		stays and "Rail Balance" in moves and bw.max > 0.8, str(moves))
	# 2 · Murete de 0,4 m de Origins: también es equilibrio
	await place(WorldLayout.to_final(Vector3(-164, 1.6, -225.8)), Vector3.RIGHT)   # (Origins colocado en la isla)
	await run(func(i, f): pass, 20)
	moves.clear()
	await walk.call(Vector3.RIGHT, 120)
	check("Entorno: andar 2 m por un murete estrecho = Rail Balance", "Rail Balance" in moves, str(moves))
	# 3 · Salto de precisión a la barandilla del parque: llega por el aire y se clava encima
	await place(Vector3(74, 1.15, 58), Vector3.FORWARD)
	await run(func(i, f): pass, 20)
	moves.clear()
	player.rail = {}
	player.global_position.y += 0.35
	player.velocity = Vector3.UP * 1.5
	player._enter_air("jump")
	var hop := {"air": false}
	await run(func(i, f):
		hop.air = hop.air or player.state == PlayerController.State.AIR, 150,
		func(): return hop.air and player.state != PlayerController.State.AIR)
	await run(func(i, f): pass, 10)
	check("Entorno: salto clavado sobre la barandilla = Rail Precision (sigue encima: y=%.2f)" % player.global_position.y,
		"Rail Precision" in moves and player.global_position.y > 0.95, str(moves))
	# 4 · Roof Gap: de una azotea a otra por encima de 5 m de vacío
	var tmp := []
	for b in [[Vector3(45, 2.5, -480), Vector3(10, 5, 4)], [Vector3(57.2, 2.5, -480), Vector3(9.6, 5, 4)]]:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = b[1]
		cs.shape = sh
		sb.add_child(cs)
		sb.position = b[0]
		add_child(sb)
		tmp.append(sb)
	await get_tree().physics_frame
	await place(Vector3(42, 5.1, -480), Vector3.RIGHT)
	moves.clear()
	var st := {"j": false, "air": false}
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.RIGHT
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y)))); i.sprint = true
		i.jump_pressed = not st.j and player.global_position.x >= 49.2
		st.j = st.j or i.jump_pressed
		st.air = st.air or player.state == PlayerController.State.AIR, 300,
		func(): return st.air and player.state != PlayerController.State.AIR)
	var landed_x: float = player.global_position.x
	for sb in tmp:
		sb.queue_free()
	check("Entorno: salto entre azoteas sobre el vacío = Roof Gap (cae en x=%.1f)" % landed_x, "Roof Gap" in moves and landed_x > 52.4, str(moves))
	# 5 · Un salto normal en el suelo no es Roof Gap
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	moves.clear()
	await walk.call(Vector3.FORWARD, 20, 1.0)
	await run(func(i, f): i.move = Vector2(0, 1); i.jump_pressed = f == 2, 90, func(): return _f > 10 and player.state == PlayerController.State.GROUND)
	check("Entorno: un salto en llano no cuenta como Roof Gap", not ("Roof Gap" in moves), str(moves))
	# 6 · Los trucos nuevos puntúan, tienen nombre y salen en la biblioteca
	var ok := true
	for m in ["Roof Gap", "Rail Precision", "Rail Balance"]:
		ok = ok and ComboSystem.MOVES.has(m) and MoveNames.es(m) != m and MoveLibrary.MOVES.any(func(e): return e.name == m)
	check("Entorno: Roof Gap, Rail Precision y Rail Balance puntúan y están en la biblioteca", ok, "")
	# 7 · Gráficos: copas de árbol con viento, resplandor activo salvo en el preset bajo
	var wind: float = WorldKit.make_material("foliage").get_shader_parameter("wind")
	var old_p := Settings.graphics_preset
	Settings.graphics_preset = 0
	game.apply_graphics()
	var glow_low: bool = game.env.environment.glow_enabled
	Settings.graphics_preset = 2
	game.apply_graphics()
	var glow_high: bool = game.env.environment.glow_enabled
	Settings.graphics_preset = old_p
	game.apply_graphics()
	check("Gráficos: viento en las copas (%.1f) y resplandor en todas las calidades" % wind, wind > 0.0 and glow_low and glow_high, "")
	game.start_mode("freerun")
	game.camera.set_process(false)

## Giro en farola: corriendo hacia la farola del paseo y pulsando SALTO, la agarra, da una vuelta
## completa alrededor (sin atravesarla) y sale corriendo hacia delante, pasando el poste.
func t_pole_spin() -> void:
	var pole := Vector3(52.0, 0.0, -16.0)
	for lat: float in [0.15, -0.2]:
		await place(Vector3(52.0 + lat, 0.1, -9.0), Vector3.FORWARD)
		player.camera_yaw = 0.0
		moves.clear()
		var st := {"p": false, "turn": 0.0, "prev": player.facing, "min_d": INF, "max_y": 0.0, "f0": -1}
		await run(func(i, f):
			i.move = Vector2(0, 1.0)
			if not st.p and player.global_position.z <= pole.z + 1.5:
				i.jump_pressed = true
				st.p = true
			if player.state == PlayerController.State.VAULT and String(player.vault.get("kind", "")) == "Pole Spin":
				st.turn += absf((st.prev as Vector3).signed_angle_to(player.facing, Vector3.UP))
				var gp := player.global_position
				st.min_d = minf(st.min_d, Vector2(gp.x - pole.x, gp.z - pole.z).length())
				st.max_y = maxf(st.max_y, gp.y)
			st.prev = player.facing, 200,
			func(): return st.p and _f > 40 and player.state == PlayerController.State.GROUND and player.global_position.z < pole.z - 2.5)
		var gp := player.global_position
		var fw: bool = player.facing.dot(Vector3.FORWARD) > 0.9
		check("Giro en farola (lado %+.2f): vuelta de %.0f°, a %.2f m del poste, pies a %.2f m, sale hacia delante (z %.1f)" % [lat, rad_to_deg(st.turn), st.min_d, st.max_y, gp.z],
			"Pole Spin" in moves and st.turn > deg_to_rad(330) and st.turn < deg_to_rad(400) and st.min_d > 0.4 and st.max_y > 0.2 and fw and gp.z < pole.z - 2.5 and player.state == PlayerController.State.GROUND, str(moves))
	# Sin poste delante, SALTO es un salto normal (no aparece el giro)
	await place(Vector3(56.0, 0.1, -9.0), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 1.0)
		i.jump_pressed = f == 20, 90)
	check("Giro en farola: sin poste delante no se activa", not ("Pole Spin" in moves), str(moves))
	check("Giro en farola: puntúa, nombre y biblioteca", ComboSystem.MOVES.has("Pole Spin") and MoveNames.es("Pole Spin") == "Giro en farola", "")

## Arreglos de sensación: horizonte recto con el encuadre del móvil, mortal sobre un giro en
## marcha y apertura del mortal atrás (ni sentado en el aire ni como una tabla).
func t_feel_fixes() -> void:
	# 1 · Encuadre desplazado (móvil): la cámara nunca se inclina hacia los lados
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var old_vis: bool = game.ui.touch.visible
	var old_fr: bool = Settings.camera_framing
	game.ui.touch.visible = true
	Settings.camera_framing = true
	game.camera.set_process(true)
	var worst := 0.0
	for k in 40:
		await get_tree().process_frame
		if k > 20:
			worst = maxf(worst, absf(game.camera.cam.global_basis.x.y))
	var ft: Vector2 = game.camera.frame_target
	game.ui.touch.visible = old_vis
	Settings.camera_framing = old_fr
	game.camera.set_process(false)
	check("Cámara: con el encuadre del móvil %s el horizonte queda recto (inclinación %.3f)" % [str(ft), worst], worst < 0.01 and ft.x < 0.49, "")
	# 1b · Cámara PRO: corriendo hacia la cámara (dando la vuelta) acaba detrás de la carrera;
	# en el aire no gira
	var old_cm := Settings.camera_mode
	Settings.camera_mode = 3
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	var cr: CameraRig = game.camera
	cr.set_process(true)
	# Corre siempre hacia +Z (el lado contrario a donde miraba la cámara), gire como gire la cámara
	await run(func(i, f):
		var y := player.camera_yaw
		i.move = Vector2(-sin(y), -cos(y)); i.sprint = true, 150)
	var behind_run := atan2(-player.horizontal_velocity().x, -player.horizontal_velocity().z)
	var d_run := absf(angle_difference(cr.yaw, behind_run))
	var y_air := {"y0": 0.0, "max": 0.0}
	await run(func(i, f):
		i.move = Vector2(0.8, 0.0)
		i.jump_pressed = f == 0
		if player.state != PlayerController.State.AIR or f <= 6:
			if not y_air.has("vuela"): y_air.y0 = cr.yaw      # referencia: el último instante en el suelo
		else:
			y_air.vuela = true
			y_air.max = maxf(y_air.max, absf(angle_difference(cr.yaw, y_air.y0))), 50)
	cr.set_process(false)
	Settings.camera_mode = old_cm
	check("Cámara PRO: al dar la vuelta corriendo se coloca detrás (desvío %.2f rad) y en el aire queda fija (%.3f)" % [d_run, y_air.max],
		d_run < 0.35 and y_air.max < 0.02, "")
	# 2 · Mortal adelante pulsado con un 360 ya en marcha (doble toque de SALTO): sale el mortal
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var st := {"step": 0, "pitch": 0}
	await run(func(i, f):
		if f == 2:
			i.jump_pressed = true
		elif st.step == 0 and player.state == PlayerController.State.AIR and player.tricks.air_time > 0.08:
			i.kick = true
			st.step = 1
		elif st.step == 1:
			i.pattern = {"id": "front", "ok": true, "kind": "pattern", "side": 1}
			st.step = 2
		elif st.step == 2:
			st.pitch = mini(st.pitch, int(player.tricks.dir.pitch)), 200,
		func(): return st.step == 2 and player.state != PlayerController.State.AIR)
	check("Mortal adelante sobre un giro en marcha: arranca el mortal (%s)" % str(moves), st.pitch == -1, "")
	# 3 · Mortal atrás parado: se abre antes y con las piernas bajo el cuerpo
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var sh := {"done": false, "tuck_late": 0.0, "plank": 9.0, "en_a": -9.0}
	await run(func(i, f):
		if not sh.done and f > 2:
			i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
			sh.done = true
		var deg := rad_to_deg(absf(player.tricks.total_pitch))
		if player.state == PlayerController.State.AIR:
			if deg > 320.0 and deg < 345.0:
				sh.tuck_late = maxf(sh.tuck_late, -float(game.rig.pose.knee_l.x))
			if deg > 90.0 and deg < 345.0:
				sh.en_a = maxf(sh.en_a, float(game.rig.pose.hip_l.x) + float(game.rig.pose.knee_l.x))
			if deg > 285.0 and deg < 335.0:
				sh.plank = minf(sh.plank, float(game.rig.pose.hip_l.x)), 160,
		func(): return sh.done and _f > 20 and player.state == PlayerController.State.GROUND)
	check("Backflip: a los 320-345° ya baja las piernas (rodilla %.2f rad) y se abre a la vez cadera y rodilla, sin hacer la A (%.0f°)" % [sh.tuck_late, rad_to_deg(sh.en_a)], sh.tuck_late < 1.45 and sh.en_a < 0.45, "")
	check("Backflip: al abrirse la cadera queda en L, nunca como una tabla (cadera mín. %.2f rad)" % sh.plank, sh.plank > 0.3, "")
	# 3b · Los dos estilos (normal y de captura real): con el tronco ya casi vertical (inclinación
	# visible < 35°) las piernas van bajo el cuerpo, nunca al frente como sentado en una silla
	var old_style := Settings.backflip_style
	var old_bf: int = int(SaveData.stats.get("move_Backflip", 0))
	SaveData.stats["move_Backflip"] = maxi(old_bf, Settings.BACKFLIP_REAL_UNLOCK)
	for style in [0, 1]:
		Settings.backflip_style = style
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var sit := {"done": false, "max": 0.0, "n": 0}
		await run(func(i, f):
			if not sit.done and f > 2:
				i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
				sit.done = true
			var deg := rad_to_deg(absf(player.tricks.total_pitch))
			if player.state == PlayerController.State.AIR and deg > 290.0 and player.time_to_ground() > 0.02:
				var up: Vector3 = player.tricks.basis * Vector3.UP
				var lean := rad_to_deg(atan2(-up.z, up.y))
				if lean < 35.0 and lean > -10.0:
					# muslo real respecto a la vertical, de la cadera a la rodilla (la pelvis se inclina por su cuenta)
					var mus: Vector3 = (game.rig.joints.knee_l as Node3D).global_position - (game.rig.joints.hip_l as Node3D).global_position
					var thigh := rad_to_deg(atan2(mus.dot(-player.global_basis.z), -mus.y))
					sit.max = maxf(sit.max, thigh)
					sit.n += 1, 160,
			func(): return sit.done and _f > 20 and player.state == PlayerController.State.GROUND)
		check("Backflip %s: con el tronco casi vertical el muslo baja hacia el suelo (máx. %.0f° adelantado, %d muestras), nunca sentado" % ["normal" if style == 0 else "de captura real", sit.max, sit.n],
			sit.n > 2 and sit.max < 45.0, "")
	Settings.backflip_style = old_style
	SaveData.stats["move_Backflip"] = old_bf
	Settings.trick_controls = old

## Carrera atlética: al esprintar los brazos bracean amplio y contrarios a las piernas (brazo
## izquierdo atrás cuando la pierna izquierda va delante) y los hombros giran contra la cadera.
func t_run_arms() -> void:
	await place(Vector3(-36, 0.1, 44), Vector3.FORWARD)
	var m := {"n": 0, "corr": 0.0, "arm": 0.0, "leg": 0.0, "amin": 9.0, "amax": -9.0}
	await run(func(i, f):
		i.move = Vector2(0, 1); i.sprint = true
		if f > 90 and player.state == PlayerController.State.GROUND:
			var r: BodyRig = game.rig
			var arm: float = r.pose.shoulder_l.x - r.pose.shoulder_r.x
			var leg: float = r.pose.hip_l.x - r.pose.hip_r.x
			m.corr += arm * leg
			m.arm += arm * arm
			m.leg += leg * leg
			m.amin = minf(m.amin, float(r.pose.shoulder_l.x))
			m.amax = maxf(m.amax, float(r.pose.shoulder_l.x))
			m.n += 1, 150)
	var c: float = m.corr / maxf(sqrt(m.arm * m.leg), 0.0001)
	check("Carrera: braceo amplio (hombro de %.2f a %.2f rad) y contrario a las piernas (correlación %.2f)" % [m.amin, m.amax, c],
		m.n > 30 and m.amax - m.amin > 1.2 and c < -0.6, "")
	# Articulaciones humanas: las rodillas nunca quedan bloqueadas (de pie, casi rectas como en la postura aprobada; corriendo ≥ 18°)
	var kn := {}
	for cs in [["de pie", 0.0], ["corriendo", 1.0]]:
		await place(Vector3(-36, 0.1, 44), Vector3.FORWARD)
		var km := {"min": 9.0}
		await run(func(i, f):
			i.move = Vector2(0, cs[1]); i.sprint = cs[1] > 0.5
			if f > 80 and player.state == PlayerController.State.GROUND:
				km.min = minf(km.min, minf(-float(game.rig.pose.knee_l.x), -float(game.rig.pose.knee_r.x))), 150)
		kn[cs[0]] = rad_to_deg(km.min)
	check("Piernas: rodillas siempre algo flexionadas (de pie %.0f°, corriendo %.0f° como mínimo)" % [kn["de pie"], kn["corriendo"]],
		kn["de pie"] >= 2.0 and kn["corriendo"] >= 18.0, "")

## Parado: el atleta no queda como una estatua (respira, cambia el peso, mira) y, si sigue
## parado, hace acciones de atleta distintas (soltar brazos, hombros, botar, mirar atrás).
func t_idle_alive() -> void:
	await place(Vector3(-36, 0.1, 44), Vector3.FORWARD)
	var seen := {}
	var mn := {"neck": 9.0, "knee": 9.0}
	var mx := {"neck": -9.0, "knee": -9.0}
	await run(func(i, f):
		var r: BodyRig = game.rig
		if r.idle_action != "":
			seen[r.idle_action] = true
		if r.gestos and r.gestos.rasca >= 0.0:      # rascarse, colocarse la ropa, mirar la suela…
			seen[r.gestos.clase] = true
		var nk: float = r.pose.neck.y
		var kn: float = r.pose.knee_l.x
		mn.neck = minf(mn.neck, nk); mx.neck = maxf(mx.neck, nk)
		mn.knee = minf(mn.knee, kn); mx.knee = maxf(mx.knee, kn), 60 * 32)
	check("Parado: acciones de atleta (%s) y cuerpo vivo (cabeza %.2f rad, rodilla %.2f rad de recorrido)" % [str(seen.keys()), mx.neck - mn.neck, mx.knee - mn.knee],
		seen.size() >= 2 and mx.neck - mn.neck > 0.3 and mx.knee - mn.knee > 0.1, "")

## Editor de controles: mover un botón arrastrándolo, cambiar el movimiento de un botón de truco y
## de un hueco de la barra (se intercambian, no se pierde ninguno), y restablecer.
func t_control_editor() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	touch.visible = true
	touch.size = Vector2(1560, 720)
	var keep := [Settings.ui_layout.duplicate(), Settings.ui_flip.duplicate(), Settings.control_scale]
	touch.flip_page = 0
	Settings.ui_layout = {}; Settings.ui_flip = []
	touch.rebuild_moves()
	touch.start_edit()
	var ev := func(pos: Vector2, pressed: bool) -> void:
		var e := InputEventScreenTouch.new(); e.index = 3; e.position = pos; e.pressed = pressed
		touch._on_touch(e)
	var dr := func(pos: Vector2) -> void:
		var d := InputEventScreenDrag.new(); d.index = 3; d.position = pos
		touch._on_drag(d)
	# 1 · Arrastrar SALTO 200 px a la izquierda
	var j0 := touch._jump_center()
	ev.call(j0, true); dr.call(j0 + Vector2(-60, 0)); dr.call(j0 + Vector2(-200, 0)); ev.call(j0 + Vector2(-200, 0), false)
	var moved := touch._jump_center().distance_to(j0 + Vector2(-200, 0)) < 2.0
	# 2 · Tocar el botón de truco 0 (BACK FLIP) y elegir CHUTADA: se intercambian
	ev.call(touch.flip_button_center(0), true); ev.call(touch.flip_button_center(0), false)
	var opts := touch.edit_pick_options()
	var k := -1
	for i in opts.size():
		if String(opts[i][1]) == "chutada":
			k = i
	ev.call(touch.edit_pick_rect(k).get_center(), true); ev.call(touch.edit_pick_rect(k).get_center(), false)
	var f0 := TouchControls.flip_move_id(touch.flip_btns[0])
	var has_back := touch.flip_btns.any(func(b): return TouchControls.flip_move_id(b) == "back")
	# 4 · LISTO guarda y vuelve al juego; RESTABLECER deja todo de serie
	touch.end_edit()
	var saved_ok := not touch.edit_mode and Settings.ui_flip.size() == TouchControls.FLIP_BTNS.size()
	check("Editor de controles: mover SALTO (%s), truco 0 = %s (BACK FLIP sigue en otro botón: %s), guardado %s" % [moved, f0, has_back, saved_ok],
		moved and f0 == "chutada" and has_back and saved_ok, "")
	touch.start_edit()
	ev.call(touch.edit_button_rect(3).get_center(), true); ev.call(touch.edit_button_rect(3).get_center(), false)
	var reset_ok := Settings.ui_layout.is_empty() and TouchControls.flip_move_id(touch.flip_btns[0]) == "back" and touch._jump_center().distance_to(j0) < 2.0
	touch.end_edit()
	check("Editor de controles: RESTABLECER vuelve al diseño de serie", reset_ok, "")
	Settings.ui_layout = keep[0]; Settings.ui_flip = keep[1]; Settings.control_scale = keep[2]
	touch.rebuild_moves()
	Settings.trick_controls = old_mode
	touch.size = Vector2(1280, 720)

## GIRO dentro de SALTO (por defecto): en el aire SALTO se dibuja como GIRO, arrastrar desde él
## hace el tirabuzón y un toque sigue siendo salto; en el suelo no gira; no hay joystick aparte.
func t_giro_in_salto() -> void:
	var touch: TouchControls = game.ui.touch
	var old_mode := Settings.trick_controls
	Settings.trick_controls = 5
	Settings.giro_in_salto = true
	touch.visible = true
	touch.size = Vector2(1560, 720)
	var mk := func(idx: int, pos: Vector2, pressed: bool) -> void:
		var e := InputEventScreenTouch.new(); e.index = idx; e.position = pos; e.pressed = pressed
		touch._on_touch(e)
	var drag := func(idx: int, pos: Vector2) -> void:
		var d := InputEventScreenDrag.new(); d.index = idx; d.position = pos
		touch._on_drag(d)
	# Suelo: arrastrar desde SALTO no gira
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	touch.air_mode = false
	var jc := touch._jump_center()
	mk.call(5, jc, true); drag.call(5, jc + Vector2(60, 0))
	var ground_twist: bool = touch.collect().twist_held
	mk.call(5, jc + Vector2(60, 0), false)
	touch.collect()
	# Aire (cayendo desde la plataforma de 10 m): SALTO = GIRO
	await place(Vector3(26.6, 10.1, 10.6), Vector3.BACK)
	await run(func(i, f): i.move = Vector2(0, 0.6), 60, func(): return player.state == PlayerController.State.AIR)
	game.router.scripted = Callable()
	touch.air_mode = true
	var is_giro := touch.salto_is_giro()
	var sep_hidden := not touch.giro_separate()
	# El pulgar que aprieta SALTO resbala: un poco de lado, en diagonal o una deriva lenta no es un GIRO (salían patadas giratorias sin pedirlas)
	var resbala := false
	for caso in [[Vector2(24, 6), 3], [Vector2(40, 40), 4], [Vector2(-30, -8), 3], [Vector2(90, 10), 70]]:
		mk.call(7, jc, true)
		var pasos: int = caso[1]
		for k in pasos:
			drag.call(7, jc + (caso[0] as Vector2) * float(k + 1) / float(pasos))
			touch._time += 1.0 / 60.0
			resbala = resbala or touch.collect().twist_held
		mk.call(7, jc + (caso[0] as Vector2), false)
		touch.collect()
	check("GIRO dentro de SALTO: el resbalón del pulgar al apretar SALTO en el aire no es un giro", not resbala, str(resbala))
	mk.call(6, jc, true)
	var rate := 0.0
	for k in 12:
		drag.call(6, jc + Vector2(10 + k * 8, 0))
		await get_tree().physics_frame
		rate = maxf(rate, absf(float(player.tricks.rate.get("twist", 0.0))))
	mk.call(6, jc + Vector2(110, 0), false)
	await frames(2)
	# Toque corto en el aire = salto (pulsación)
	mk.call(7, jc, true); mk.call(7, jc, false)
	var tap_jump: bool = touch.collect().jump_pressed
	game.router.scripted = _drive
	check("GIRO dentro de SALTO: en el aire SALTO es GIRO (%s), arrastrar gira (%.1f rad/s), toque = salto (%s), en el suelo no gira (%s), sin joystick aparte (%s)" % [is_giro, rate, tap_jump, not ground_twist, sep_hidden],
		is_giro and rate > 1.0 and tap_jump and not ground_twist and sep_hidden, "")
	touch.air_mode = false
	Settings.giro_in_salto = false
	Settings.trick_controls = old_mode
	touch.size = Vector2(1280, 720)

func t_beach_buoy() -> void:
	var li: Dictionary = game.level_info
	var beach_buoys: Array = li.get("buoys", []).filter(func(b): return b.get("kind", "") != "trampoline")
	check("Playa: hay arena y una boya trampolín grande", beach_buoys.size() == 1 and li.get("sand", []).size() >= 1 and float(li.buoys[0].get("r", 0.0)) > 1.0, "")
	var c: Vector3 = li.buoys[0].pos
	var r: float = li.buoys[0].r
	var start := Vector3(c.x, 0.1, c.z + 9.0)
	# Salto normal en la arena como referencia (de espaldas a la boya: saltar hacia ella apunta a ella)
	await place(start, Vector3.BACK)
	var ref := {"y0": player.global_position.y, "peak": 0.0}
	await run(func(i, f):
		i.jump_pressed = f == 2
		ref.peak = maxf(ref.peak, player.global_position.y - ref.y0), 200,
		func(): return _f > 10 and player.state == PlayerController.State.GROUND)
	# Corriendo hacia la boya sin pulsar nada: rebote alto; mortal atrás con el botón en el aire
	await place(start, Vector3.FORWARD)
	moves.clear()
	landings.clear()
	var st := {"y0": player.global_position.y, "peak": 0.0, "flip": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if not moves.has("Buoy Launch") else Vector2.ZERO
		st.peak = maxf(st.peak, player.global_position.y - st.y0)
		if moves.has("Buoy Launch") and not st.flip and player.velocity.y < 9.0:
			i.flick = Vector2(0, -1)
			st.flip = true, 400,
		func(): return st.flip and _f > 20 and player.state == PlayerController.State.GROUND)
	check("Boya: pisarla corriendo te lanza mucho más alto (%.1f m vs %.1f m de un salto normal)" % [st.peak, ref.peak],
		"Buoy Launch" in moves and st.peak > ref.peak * 1.6, str(moves))
	check("Boya: mortal (atrás en carrera = gainer) en el aire y recepción limpia en la arena (%s)" % str(landings.map(func(l): return l.quality)),
		("Backflip" in moves or "Gainer" in moves) and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"], str(moves))
	# SALTO justo al llegar (a ~0,4 m de la superficie): impulso perfecto, sube bastante más
	await place(start, Vector3.FORWARD)
	moves.clear()
	var pk := {"y0": player.global_position.y, "peak": 0.0, "p": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if not moves.has("Buoy Launch") else Vector2.ZERO
		var dsurf := Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length() - r
		if not pk.p and dsurf < 0.75:
			i.jump_pressed = true
			pk.p = true
		pk.peak = maxf(pk.peak, player.global_position.y - pk.y0), 400,
		func(): return moves.has("Buoy Launch") and _f > 20 and player.state == PlayerController.State.GROUND)
	check("Boya: SALTO en el momento justo = impulso perfecto (%.1f m vs %.1f m sin pulsar)" % [pk.peak, st.peak],
		"Buoy Boost" in moves and pk.peak > st.peak + 0.25 and pk.peak <= 2.05 + 1.0 and not ("Long Jump" in moves), str(moves))
	# SALTO justo después de pisarla también vale (impulso extra)
	await place(start, Vector3.FORWARD)
	moves.clear()
	var late := {"n": -1}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if not moves.has("Buoy Launch") else Vector2.ZERO
		if moves.has("Buoy Launch") and late.n < 0:
			late.n = f
		i.jump_pressed = late.n >= 0 and f == late.n + 4, 300,
		func(): return late.n >= 0 and f_gt(late.n + 10))
	check("Boya: SALTO un instante después de pisarla también da impulso", "Buoy Boost" in moves or "Buoy Boost Good" in moves, str(moves))
	# Salto de longitud desde lejos: va a caer encima de la boya y rebota
	await place(Vector3(c.x, 0.1, c.z + 16.0), Vector3.FORWARD)
	moves.clear()
	var lj := {"p": false, "air": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.sprint = true
		if not lj.p and player.global_position.z <= c.z + 6.5:
			i.jump_pressed = true
			lj.p = true
		lj.air = lj.air or (lj.p and player.state == PlayerController.State.AIR), 400,
		func(): return lj.air and (moves.has("Buoy Launch") or player.state == PlayerController.State.GROUND))
	check("Boya: saltando en carrera hacia ella cae encima (%s)" % str(moves), "Buoy Launch" in moves, "")
	# Desviado 1,2 m a un lado: el salto corrige la dirección y también acierta
	await place(Vector3(c.x + 1.2, 0.1, c.z + 16.0), Vector3.FORWARD)
	moves.clear()
	var lj2 := {"p": false, "air": false}
	await run(func(i, f):
		i.move = Vector2(0, 1.0) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.sprint = true
		if not lj2.p and player.global_position.z <= c.z + 6.5:
			i.jump_pressed = true
			lj2.p = true
		lj2.air = lj2.air or (lj2.p and player.state == PlayerController.State.AIR), 400,
		func(): return lj2.air and (moves.has("Buoy Launch") or player.state == PlayerController.State.GROUND))
	check("Boya: salto de longitud desviado 1,2 m también acierta (%s)" % str(moves), "Buoy Launch" in moves, "")
	# Salto de precisión parado delante de la boya
	await place(Vector3(c.x, 0.1, c.z + r + 1.6), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 0.6) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.jump_pressed = f == 2, 300,
		func(): return moves.has("Buoy Launch") or (_f > 60 and player.state == PlayerController.State.GROUND))
	check("Boya: el salto de precisión cae encima de la boya (%s)" % str(moves), "Precision Jump" in moves and "Buoy Launch" in moves, "")
	# Saltar hacia la boya (normal, longitud o con mortal) desde 5,5-8,5 m y con desvío: el juego
	# entiende que quieres caer encima y ajusta la trayectoria
	var aim_ok := 0
	var aim_fails := []
	for kind in ["salto", "longitud", "mortal"]:
		for cfg in [[5.5, -1.2], [7.0, 0.0], [8.5, 1.2]]:
			await place(Vector3(c.x + float(cfg[1]), 0.05, c.z + 16.0), Vector3.FORWARD)
			moves.clear()
			var sa := {"p": false, "air": false}
			var dist: float = cfg[0]
			await run(func(i, f):
				var g: bool = player.state == PlayerController.State.GROUND
				i.move = Vector2(0, 1) if g and (not sa.p or kind == "longitud") else Vector2.ZERO
				i.sprint = true
				if not sa.p and player.global_position.z <= c.z + dist:
					i.jump_pressed = true; sa.p = true
					if kind == "mortal":
						i.flick = Vector2(0, -1)
				sa.air = sa.air or (sa.p and player.state == PlayerController.State.AIR), 300,
				func(): return moves.has("Buoy Launch") or (sa.air and player.state != PlayerController.State.AIR))
			if moves.has("Buoy Launch"):
				aim_ok += 1
			else:
				aim_fails.append([kind, cfg])
	check("Boya: saltando hacia ella (normal, longitud o con mortal) cae encima (%d/9)" % aim_ok, aim_ok == 9, str(aim_fails))
	# Mortal cayendo encima de la boya: el mortal cuenta y rebota (antes a veces se quedaba de pie)
	await place(Vector3(c.x + 0.4, c.y + r + 7.5, c.z), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f):
		i.flick = Vector2(0, -1) if f == 1 else Vector2.ZERO
		i.tuck = f > 1 and f < 22, 200,
		func(): return moves.has("Buoy Launch"))
	check("Boya: mortal cayendo encima = el mortal cuenta y rebota (%s)" % str(moves),
		moves.has("Buoy Launch") and moves.find("Backflip") >= 0 and moves.find("Backflip") < moves.find("Buoy Launch"), "")
	# Andando al lado sin ir hacia ella no salta
	await place(Vector3(c.x + r + 0.2, 0.1, c.z + 3), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 0.4), 120)
	check("Boya: andando al lado no dispara el rebote", not ("Buoy Launch" in moves), str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await frames(20)

func f_gt(n: int) -> bool:
	return _f > n

## Parque de obstáculos: cada calle sirve para los movimientos para los que está pensada.
func t_park() -> void:
	# [nombre, inicio, obstáculo cerca (z), estados aceptados]
	var cases := [
		["barandilla baja 0,8 m → vault", Vector3(22, 0.1, -38), -43.9, [PlayerController.State.VAULT]],
		["caja 1,1 m → vault (kong / kash...)", Vector3(22, 0.1, -45.5), -49.5, [PlayerController.State.VAULT]],
		["caja larga 2,6 m → vault", Vector3(22, 0.1, -51.5), -55.7, [PlayerController.State.VAULT]],
		["murete 1,3 m → subida", Vector3(28.5, 0.1, -46.3), -50.0, [PlayerController.State.VAULT, PlayerController.State.CLIMB_UP, PlayerController.State.HANG]],
		["muro 1,9 m → subida", Vector3(28.5, 0.1, -52.3), -56.0, [PlayerController.State.VAULT, PlayerController.State.CLIMB_UP, PlayerController.State.HANG, PlayerController.State.WALLCLIMB]],
		["muro 2,6 m → colgarse / subir", Vector3(28.5, 0.1, -58.3), -62.0, [PlayerController.State.HANG, PlayerController.State.CLIMB_UP, PlayerController.State.WALLCLIMB]],
	]
	for cs in cases:
		await place(cs[1], Vector3.FORWARD)
		moves.clear()
		var st := {"p": false, "hit": -1}
		var zj: float = cs[2] + 1.1
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			if not st.p and player.global_position.z <= zj:
				i.jump_pressed = true; i.vault_pressed = true; i.grab_pressed = true
				st.p = true
			i.jump_held = st.p
			if player.state in cs[3] and st.hit < 0:
				st.hit = player.state
			# Subida: acabar de pie encima del muro también cuenta (salto que llega arriba)
			if String(cs[0]).contains("subida") and st.hit < 0 and player.state == PlayerController.State.GROUND \
					and player.global_position.y > 1.0 and absf(player.global_position.z - float(cs[2])) < 2.2:
				st.hit = PlayerController.State.GROUND, 240,
			func(): return st.hit >= 0)
		check("Parque: %s (%s)" % [cs[0], str(moves)], st.hit >= 0, "estado %d" % player.state)
	# Muro largo de la calle 4: wall run corriendo en paralelo pegado a él
	await place(Vector3(41.5, 0.1, -40), Vector3.FORWARD)
	var w := {"hit": false}
	await run(func(i, f):
		i.move = Vector2(0.15, 1.0); i.sprint = true
		i.jump_pressed = player.global_position.z < -46.0 and player.state == PlayerController.State.GROUND
		i.jump_held = player.global_position.z < -46.0
		w.hit = w.hit or player.state == PlayerController.State.WALLRUN, 200,
		func(): return w.hit)
	check("Parque: muro largo de 4,5 m → wall run", w.hit, str(moves))
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await frames(10)


## Cámara lenta: al empezar un mortal el tiempo va más despacio ~1,5 s y vuelve a la normalidad.
## Barras: saltar bajo una barra = colgarse; joystick ↑ impulsa el balanceo; SALTO suelta lejos
## Vídeos del jugador: SALTO junto a una valla fina sube encima (no la pasa) y se anda por ella;
## SALTO al lado de una barra alta llega a colgarse; el joystick impulsa hacia delante y hacia
## atrás aunque la cámara mire a lo largo de la barra; SALTO suelta al momento.
func t_cinematic_camera() -> void:
	var cr: CameraRig = game.camera
	var gp0 := Settings.graphics_preset
	Settings.graphics_preset = 1
	Settings.camera_fx = 1.0
	Settings.motion_blur = true
	cr.set_process(true)
	# Valla baja para el vault
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.9, 0.5)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 0.45, 18)
	await get_tree().physics_frame
	await place(Vector3(-35, 0.1, 44), Vector3.FORWARD)
	cr.snap()
	await run(func(i, f): pass, 30)
	var idle_fov := cr.cam.fov
	var idle_len := cr._len
	var seen := {}
	var m := {"near": 99.0, "fov": 0.0, "sh": 0.0, "blur": false, "len_s": 0.0, "kick": 0.0, "len_air": 0.0}
	var rec := func():
		seen[CameraDirector.NAMES[cr.director.state]] = true
		var head := player.global_position + Vector3.UP * 1.55
		m.near = minf(m.near, cr.cam.global_position.distance_to(head))
	# 1) Sprint hacia la valla y VAULT
	await run(func(i, f):
		i.move = Vector2(0, 1)
		rec.call()
		if cr.director.state == CameraDirector.Cam.SPRINT:
			m.fov = maxf(m.fov, cr.cam.fov); m.sh = maxf(m.sh, absf(cr._shoulder)); m.len_s = cr._len - cr._lead.length()   # distancia al atleta, sin la anticipación
			m.blur = m.blur or cr.desenfoque
		i.vault_pressed = player.global_position.z < 19.6 and player.state == PlayerController.State.GROUND, 280,
		func(): return player.global_position.z < 15.5 and player.state == PlayerController.State.GROUND)
	check("Cámara: en sprint baja, se acerca y va al hombro (FOV %.1f→%.1f, hombro %.2f m, dist. %.2f→%.2f)" % [idle_fov, m.fov, m.sh, idle_len, m.len_s],
		seen.has("SPRINT") and m.fov > idle_fov + 3.0 and m.fov < 66.0 and m.sh > 0.3 and m.len_s < idle_len, str(seen.keys()))
	check("Cámara: desenfoque de velocidad activo en sprint", m.blur, "")
	check("Cámara: el vault tiene su propio encuadre (%s)" % str(seen.keys()), seen.has("VAULT") or seen.has("KONG") or seen.has("MONKEY"), str(moves))
	# 2) Salto en carrera: se aleja; al aterrizar, impulso
	await place(Vector3(-35, 0.1, 44), Vector3.FORWARD)
	seen.clear()
	await run(func(i, f):
		i.move = Vector2(0, 1)
		i.jump_pressed = f == 70; i.jump_held = f >= 70 and f < 80
		rec.call()
		if cr.director.state in [CameraDirector.Cam.JUMP, CameraDirector.Cam.FALL]:
			m.len_air = maxf(m.len_air, cr._len)
		m.kick = minf(m.kick, cr.director._kick), 160)
	check("Cámara: en el salto se aleja (%.2f m) y al caer da un impulso (%.3f)" % [m.len_air, m.kick],
		seen.has("JUMP") and seen.has("LANDING") and m.len_air > m.len_s + 0.15 and m.kick < -0.01, str(seen.keys()))
	# 3) Mortal atrás parado: encuadre abierto (cuerpo entero)
	await place(Vector3(-35, 0.1, 44), Vector3.FORWARD)
	await run(func(i, f): pass, 40)
	seen.clear()
	var lf := {"len": 0.0, "sh": 9.0}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck
		rec.call()
		if cr.director.state == CameraDirector.Cam.FLIP:
			lf.len = maxf(lf.len, cr._len); lf.sh = minf(lf.sh, absf(cr._shoulder)), 240,
		func(): return _f > 10 and player.state == PlayerController.State.GROUND)
	check("Cámara: en el mortal se abre el plano (dist. %.2f > %.2f) y se centra (hombro %.2f)" % [lf.len, idle_len, lf.sh],
		seen.has("FLIP") and lf.len > idle_len + 0.2 and lf.sh < 0.3, str(seen.keys()))
	check("Cámara: nunca se mete en el atleta (mín. %.2f m de la cabeza)" % m.near, m.near > 1.2, "")
	# 4) Parado: vuelve a la normalidad; con intensidad 0, la cámara clásica
	await run(func(i, f): pass, 150)
	check("Cámara: parado vuelve al encuadre normal (FOV %.1f, sin desenfoque)" % cr.cam.fov,
		absf(cr.cam.fov - CameraRig.BASE_FOV * Settings.camera_fov) < 1.5 and not cr.desenfoque and cr.director.state == CameraDirector.Cam.IDLE, CameraDirector.NAMES[cr.director.state])
	Settings.camera_fx = 0.0
	await run(func(i, f): i.move = Vector2(0, 1), 90)
	check("Cámara: con intensidad 0 no hay hombro ni balanceo (hombro %.3f)" % cr._shoulder, absf(cr._shoulder) < 0.02, "")
	Settings.camera_fx = 1.0
	Settings.graphics_preset = gp0
	cr.set_process(false)
	body.queue_free()
	await get_tree().physics_frame

func t_rail_and_bar_side() -> void:
	var made: Array[Node] = []
	for spec in [[Vector3(4.0, 0.06, 0.06), Vector3(-35, 0.97, 22)], [Vector3(4.0, 0.06, 0.06), Vector3(-35, 2.6, 34)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = spec[0]
		cs.shape = bx
		body.add_child(cs)
		game.add_child(body)
		body.global_position = spec[1]
		made.append(body)
	await get_tree().physics_frame
	# 1) Valla a 1 m: parado delante, SALTO sube encima y queda de pie (sin doble SALTO)
	var auto0 := Settings.parkour_auto
	Settings.parkour_auto = true
	await place(Vector3(-35, 0.1, 22.9), Vector3.FORWARD)
	player.camera_yaw = 0.0
	moves.clear()
	await run(func(i, f): i.jump_pressed = f == 3; i.jump_held = f >= 3 and f < 8, 90, func(): return not player.rail.is_empty() and player.state == PlayerController.State.GROUND)
	var on_top: bool = player.state == PlayerController.State.GROUND and absf(player.global_position.y - 1.0) < 0.08 and not player.rail.is_empty()
	check("Valla: parado, un solo SALTO hacia ella sube encima y queda de pie (y=%.2f, %s)" % [player.global_position.y, str(moves)], on_top and "Rail Precision" in moves, str(player.state))
	# Corriendo y sin soltar el joystick: el mismo toque, a 2,7 m, es el paso de parkour (antes solo salía pulsando a menos de 1,5 m)
	await place(Vector3(-35, 0.1, 27.0), Vector3.FORWARD)
	moves.clear()
	var rp := {"t": -1}
	await run(func(i, f):
		i.move = Vector2(0, 1)
		i.jump_pressed = false
		if rp.t < 0 and player.global_position.z < 24.6 and player.state == PlayerController.State.GROUND:
			i.jump_pressed = true
			rp.t = f
		i.jump_held = i.jump_pressed, 150, func(): return player.global_position.z < 20.5 and player.state == PlayerController.State.GROUND)
	check("Valla: corriendo sin soltar el joystick, SALTO a 2,7 m la pasa con parkour (z=%.2f, %s)" % [player.global_position.z, str(moves)],
		player.global_position.z < 21.5 and ("Reverse Vault" in moves or "Speed Vault" in moves) and not "Rail Precision" in moves, str(moves))
	# Corriendo: un solo SALTO hacia la valla → arriba de ella
	await place(Vector3(-35, 0.1, 27.0), Vector3.FORWARD)
	moves.clear()
	var rr := {"t": -1}
	await run(func(i, f):
		i.move = Vector2(0, 1) if rr.t < 0 else Vector2.ZERO
		i.jump_pressed = false
		if rr.t < 0 and player.global_position.z < 24.6 and player.state == PlayerController.State.GROUND:
			i.jump_pressed = true
			rr.t = f
		i.jump_held = i.jump_pressed, 150, func(): return not player.rail.is_empty() and player.state == PlayerController.State.GROUND)
	check("Valla: corriendo, un solo SALTO hacia ella sube encima y queda de pie (y=%.2f, %s)" % [player.global_position.y, str(moves)],
		player.state == PlayerController.State.GROUND and absf(player.global_position.y - 1.0) < 0.08 and not player.rail.is_empty(), str(player.state))
	Settings.parkour_auto = auto0
	player.camera_yaw = 0.0
	var x0 := player.global_position.x
	await run(func(i, f): i.move = Vector2(1, 0), 60)
	var walked := player.global_position.x - x0
	check("Valla: se anda por encima en equilibrio (%.2f m)" % walked, walked > 0.8 and absf(player.global_position.y - 1.0) < 0.08 and player.balance_w > 0.3, "")
	await run(func(i, f): i.jump_pressed = f == 2; i.jump_held = f >= 2 and f < 8, 80, func(): return player.state == PlayerController.State.GROUND and player.rail.is_empty() and _f > 20)
	check("Valla: SALTO salta desde ella", player.rail.is_empty() and player.global_position.y < 0.5, str(player.global_position))
	# VAULT la sigue pasando
	await place(Vector3(-35, 0.1, 24.5), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f): i.move = Vector2(0, 1); i.vault_pressed = player.global_position.z < 23.6 and player.state == PlayerController.State.GROUND, 120, func(): return player.global_position.z < 21.0 and player.state == PlayerController.State.GROUND)
	check("Valla: VAULT la sigue pasando por encima (%s)" % str(moves), player.global_position.z < 21.5 and player.rail.is_empty(), str(player.global_position))
	# 2) Barra alta (2,63 m) a 1 m delante: SALTO llega y se cuelga
	await place(Vector3(-35, 0.1, 35.0), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f): i.jump_pressed = f == 3; i.jump_held = f >= 3 and f < 10, 90, func(): return player.state == PlayerController.State.HANG)
	check("Barra: SALTO a 1 m de ella llega y se cuelga (%s)" % str(moves), player.state == PlayerController.State.HANG and player.hang.get("bar", false), str(player.state))
	if player.state == PlayerController.State.HANG:
		# Cámara mirando a lo largo de la barra: ↑ impulsa igual
		player.camera_yaw = PI * 0.5
		var amp := {"f": 0.0, "b": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, 1)
			amp.f = maxf(amp.f, float(player.hang.get("phi", 0.0))), 240)
		check("Barra: joystick ↑ balancea hacia delante con la cámara de lado (%.0f°)" % rad_to_deg(amp.f), amp.f > deg_to_rad(55), "")
		await run(func(i, f): pass, 120)
		await run(func(i, f):
			i.move = Vector2(0, -1)
			amp.b = minf(amp.b, float(player.hang.get("phi", 0.0))), 240)
		check("Barra: joystick ↓ balancea hacia atrás (%.0f°)" % rad_to_deg(-amp.b), amp.b < -deg_to_rad(55), "")
		await run(func(i, f): i.jump_pressed = f == 1, 4)
		check("Barra: SALTO suelta al momento", player.state != PlayerController.State.HANG, str(player.state))
		await run(func(i, f): pass, 90, func(): return player.state == PlayerController.State.GROUND)
	# 3) Corriendo hacia la barra alta y SALTO: se cuelga (no pasa por debajo solo)
	await place(Vector3(-35, 0.1, 41.0), Vector3.FORWARD)
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 1) if player.state == PlayerController.State.GROUND else Vector2.ZERO
		i.jump_pressed = player.global_position.z < 36.2 and player.state == PlayerController.State.GROUND
		i.jump_held = i.jump_pressed, 150, func(): return player.state == PlayerController.State.HANG)
	check("Barra: corriendo hacia ella, SALTO se cuelga (%s)" % str(moves), player.state == PlayerController.State.HANG and not ("Bar Swing" in moves), str(player.state))
	await run(func(i, f): i.jump_pressed = f == 1, 4)
	await run(func(i, f): pass, 90, func(): return player.state == PlayerController.State.GROUND)
	for b in made:
		b.queue_free()
	await get_tree().physics_frame

## Vallas giradas, precisión corriendo desde lejos y de valla a valla.
func t_rail_more() -> void:
	var auto0 := Settings.parkour_auto
	Settings.parkour_auto = true
	var made: Array[Node] = []
	for spec in [[Vector3(-35, 0.97, 22.0), 30.0], [Vector3(-35, 0.97, 19.6), 30.0], [Vector3(-35, 0.67, 16.9), 0.0]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(4.0, 0.06, 0.06)
		cs.shape = bx
		body.add_child(cs)
		game.add_child(body)
		body.global_position = spec[0]
		body.rotation.y = deg_to_rad(spec[1])
		made.append(body)
	await get_tree().physics_frame
	var on_rail := func(y: float) -> bool:
		return player.state == PlayerController.State.GROUND and not player.rail.is_empty() and absf(player.global_position.y - y) < 0.08
	# 1) Valla girada 30°: parado a 1 m, un SALTO → encima
	for k in 3:
		await place(Vector3(-35 + (k - 1) * 0.6, 0.1, 23.1 + k * 0.4), Vector3.FORWARD)
		player.camera_yaw = 0.0
		moves.clear()
		await run(func(i, f): i.jump_pressed = f == 3; i.jump_held = f >= 3 and f < 8, 90, func(): return on_rail.call(1.0))
		check("Valla girada: parado, SALTO sube encima (prueba %d, y=%.2f, %s)" % [k + 1, player.global_position.y, str(moves)], on_rail.call(1.0), str(player.state))
	# 2) Corriendo desde lejos (~3,8 m): precisión encima de la valla
	await place(Vector3(-35, 0.1, 30.0), Vector3.FORWARD)
	player.camera_yaw = 0.0
	moves.clear()
	var rr := {"t": -1}
	await run(func(i, f):
		i.move = Vector2(0, 1) if rr.t < 0 else Vector2.ZERO
		i.jump_pressed = false
		if rr.t < 0 and player.global_position.z < 25.9 and player.state == PlayerController.State.GROUND:
			i.jump_pressed = true
			rr.t = f
		i.jump_held = i.jump_pressed, 160, func(): return on_rail.call(1.0))
	check("Valla: corriendo, SALTO desde ~3,8 m cae encima (y=%.2f, %s)" % [player.global_position.y, str(moves)], on_rail.call(1.0), str(player.state))
	# 3) De valla a valla: empujando hacia la siguiente (a ~2,1 m) y SALTO → encima de la otra
	if on_rail.call(1.0):
		var z0 := player.global_position.z
		await run(func(i, f): i.move = Vector2(0, 1) if f < 12 else Vector2.ZERO; i.jump_pressed = f == 4; i.jump_held = f >= 4 and f < 9, 120,
			func(): return _f > 10 and on_rail.call(1.0) and player.global_position.z < z0 - 1.0)
		check("Valla a valla: SALTO llega a la siguiente y queda encima (z %.2f→%.2f, %s)" % [z0, player.global_position.z, str(moves)],
			on_rail.call(1.0) and player.global_position.z < z0 - 1.0, str(player.state))
		# Y a una valla más baja (0,7 m) a ~2,5 m, sin joystick (dirección de la cámara)
		var z1 := player.global_position.z
		await run(func(i, f): i.jump_pressed = f == 4; i.jump_held = f >= 4 and f < 9, 120,
			func(): return _f > 10 and on_rail.call(0.7))
		check("Valla a valla más baja: SALTO llega y queda encima (z %.2f→%.2f)" % [z1, player.global_position.z], on_rail.call(0.7), str(player.state))
	Settings.parkour_auto = auto0
	for b in made:
		b.queue_free()
	await get_tree().physics_frame

## Modo gestos: un mortal con tirabuzón y después un backflip de SALTO + gesto atrás: el backflip
## sale agrupado (rodillas al pecho), no abierto.
func t_flick_tuck_after_twist() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	await run(func(i, f): pass, 20)
	for k in 2:
		var tw := k == 0
		var st := {"tk": 0.0, "air": 0}
		await run(func(i, f):
			i.jump_pressed = f == 2
			i.jump_held = f >= 2 and f < 10
			if f == 2: i.flick = TouchControls.sector_dir(-2)
			if player.state == PlayerController.State.AIR:
				st.air += 1
				if tw and absf(float(player.tricks.total.twist)) < TAU - 0.4 and player.tricks.air_time > 0.1:
					i.twist = 1.0; i.twist_held = true
				st.tk = maxf(st.tk, player.tricks.tuck_amount), 200,
			func(): return st.air > 5 and player.state == PlayerController.State.GROUND)
		if not tw:
			check("Backflip de SALTO + gesto tras un tirabuzón: se agrupa (%.0f %%)" % (st.tk * 100.0), st.tk > 0.8, str(moves))
		await run(func(i, f): pass, 30)
	# Front con tirabuzón y medio y, en el mismo vuelo, ATRÁS: el mortal que sigue va agrupado
	# (rodillas al pecho, postura de backflip) aunque se siga manteniendo GIRO
	var plat := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4, 6, 4)
	cs.shape = bx
	plat.add_child(cs)
	game.add_child(plat)
	plat.global_position = Vector3(-60, 3.0, 44)
	await frames(2)
	await place(Vector3(-60, 6.1, 42.6), Vector3.FORWARD)
	await run(func(i, f): pass, 20)
	var rig: BodyRig = game.rig
	var s2 := {"ph": 0, "air": 0, "tk": 0.0, "kinds": [], "pf": -1}
	await run(func(i, f):
		i.move = Vector2(0, 1) if f < 25 else Vector2.ZERO
		i.jump_pressed = f == 20
		i.jump_held = f >= 20 and f < 28
		if f == 22: i.flip_press = 2
		if player.state == PlayerController.State.AIR:
			s2.air += 1
			if s2.air == 1:
				player.velocity.y += 4.0          # vuelo de sobra para otro mortal
			var tw := absf(float(player.tricks.total.twist))
			if player.tricks.air_time > 0.12 and tw < TAU * 1.5 - 0.5 and s2.ph == 0:
				i.twist = 1.0; i.twist_held = true
			if s2.ph == 0 and tw > TAU * 1.05:
				i.flip_press = -2; s2.ph = 1; s2.pf = f
			if s2.ph == 1 and f > s2.pf + 8:
				s2.tk = maxf(s2.tk, player.tricks.tuck_amount)
				var k := rig.trick_kind(player.tricks)
				if not (k in s2.kinds): s2.kinds.append(k), 300,
		func(): return s2.air > 5 and player.state != PlayerController.State.AIR)
	check("Front con tirabuzón + ATRÁS en el aire: el backflip va agrupado (%.0f %%, %s)" % [s2.tk * 100.0, str(s2.kinds)],
		s2.ph == 1 and s2.tk > 0.8 and "back" in s2.kinds, "")
	plat.queue_free()
	await frames(2)
	Settings.trick_controls = old

## De murito estrecho a murito (0,35 m de ancho y 0,6 m de alto, a 2,5 m): un mortal desde uno cae
## de pie encima del otro (con y sin joystick).
func t_flip_wall_to_wall() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var made: Array[Node] = []
	for z in [22.0, 19.5]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(4.0, 0.6, 0.35)
		cs.shape = bx
		body.add_child(cs)
		game.add_child(body)
		body.global_position = Vector3(-35, 0.3, z)
		made.append(body)
	await get_tree().physics_frame
	for cfg in [[2, 0.0, "front sin joystick"], [2, 1.0, "front con joystick"], [0, 1.0, "lateral con joystick"]]:
		await place(Vector3(-35, 0.7, 22.0), Vector3.FORWARD)
		player.camera_yaw = 0.0
		await run(func(i, f): pass, 20)
		moves.clear(); landings.clear()
		var st := {"air": 0}
		await run(func(i, f):
			i.move = Vector2(0, float(cfg[1])) if f < 12 else Vector2.ZERO
			i.jump_pressed = f == 2
			i.jump_held = f >= 2 and f < 10
			if f == 4: i.flip_press = int(cfg[0])
			if player.state == PlayerController.State.AIR: st.air += 1, 200,
			func(): return st.air > 5 and player.state != PlayerController.State.AIR)
		await run(func(i, f): pass, 20)
		var p := player.global_position
		var q: String = landings[-1].quality if not landings.is_empty() else "-"
		check("De murito a murito con mortal (%s): cae encima del otro (z=%.2f, y=%.2f, %s, %s)" % [cfg[2], p.z, p.y, q, str(moves)],
			absf(p.z - 19.5) < 0.2 and absf(p.y - 0.6) < 0.1 and q != "crash", "")
	for b in made:
		b.queue_free()
	await get_tree().physics_frame
	Settings.trick_controls = old

## Postes de madera (0,6 × 0,6 m) separados 1,6 m y 0,6 m más altos: desde uno, SALTO hacia el
## siguiente cae de pie en su centro con un salto de precisión (sin agarrarse al borde ni trepar).
func t_post_precision() -> void:
	var auto0 := Settings.parkour_auto
	Settings.parkour_auto = true
	var made: Array[Node] = []
	for spec in [[1.2, 22.0], [1.8, 19.8], [1.2, 17.6]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.6, spec[0], 0.6)
		cs.shape = bx
		body.add_child(cs)
		game.add_child(body)
		body.global_position = Vector3(-29.0, spec[0] * 0.5, spec[1])
		made.append(body)
	await get_tree().physics_frame
	await place(Vector3(-29.0, 1.3, 22.0), Vector3.FORWARD)
	player.camera_yaw = 0.0
	await run(func(i, f): pass, 20)
	for k in 2:
		moves.clear()
		var ty := 1.8 if k == 0 else 1.2
		var tz := 19.8 if k == 0 else 17.6
		await run(func(i, f):
			i.move = Vector2(0, 0.3) if f < 4 else Vector2.ZERO
			i.jump_pressed = f == 4; i.jump_held = f >= 4 and f < 9, 120, func(): return player.state == PlayerController.State.GROUND and _f > 15)
		var p := player.global_position
		check("Postes: SALTO de precisión al poste %d (%.1f m) cae en su centro (%.2f, %.2f · %s)" % [k + 2, ty, p.y, p.z, str(moves)],
			absf(p.y - ty) < 0.1 and absf(p.z - tz) < 0.2 and absf(p.x + 29.0) < 0.2 and "Precision Jump" in moves and not ("Climb Up" in moves or "Ledge Grab" in moves), str(player.state))
		await run(func(i, f): pass, 20)
	Settings.parkour_auto = auto0
	for b in made:
		b.queue_free()
	await get_tree().physics_frame

func t_bar_hang_swing() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.05, 0.05)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 2.35, 26)
	await get_tree().physics_frame
	await place(Vector3(-35, 0.1, 28.5), Vector3.FORWARD)
	player.camera_yaw = 0.0
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 0.5) if player.global_position.z > 26.5 else Vector2.ZERO
		i.jump_pressed = player.global_position.z < 26.5 and player.state == PlayerController.State.GROUND
		i.jump_held = i.jump_pressed, 150, func(): return player.state == PlayerController.State.HANG)
	var caught: bool = player.state == PlayerController.State.HANG and player.hang.get("bar", false)
	check("Barra: saltando bajo la barra se cuelga (%s)" % str(moves), caught and "Bar Catch" in moves, str(player.state))
	var amp := {"max": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1)
		amp.max = maxf(amp.max, absf(float(player.hang.get("phi", 0.0)))), 300, func(): return player.state != PlayerController.State.HANG)
	check("Barra: el joystick ↑ impulsa el balanceo (amplitud %.0f°)" % rad_to_deg(amp.max), player.state == PlayerController.State.HANG and amp.max > deg_to_rad(60), "")
	# Agarre de la malla y cámara: las muñecas del modelo en la barra (no flotando ni con el brazo
	# estirado de más) y, dando vueltas enteras, la cámara nunca entra en el cuerpo
	var hm: HumanModel = game.rig.human if game.rig else null
	if hm and hm.skeleton:
		var sk := hm.skeleton
		var gm := {"gap": 0.0, "cam": 99.0, "inv": false}
		player.hang.omega = 6.0
		game.camera.set_process(true)
		game.camera.snap()
		await run(func(i, f):
			i.move = Vector2(0, 1)
			if player.state != PlayerController.State.HANG:
				return
			gm.inv = gm.inv or absf(float(player.hang.phi)) > 2.6
			var cp: Vector3 = game.camera.cam.global_position
			for bn in ["Head", "hand_l", "hand_r", "pelvis", "foot_l", "foot_r", "spine_03"]:
				gm.cam = minf(gm.cam, cp.distance_to(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bn)).origin))
			for sd in ["l", "r"]:
				if hm.hand_goals.has(sd):
					var hw := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd)).origin
					gm.gap = maxf(gm.gap, hw.distance_to(hm.hand_goals[sd][0])), 90)
		check("Barra: las manos de la malla agarran la barra (máx. %.0f cm del agarre)" % (gm.gap * 100.0), gm.gap < 0.02 and hm.hand_goals.size() == 2, "")
		check("Barra: dando vueltas la cámara no entra en el cuerpo (mín. %.1f m, vuelta %s)" % [gm.cam, gm.inv], gm.cam > 1.5 and gm.inv, "")
		game.camera.set_process(false)
		player.hang.phi = 0.0
		player.hang.omega = 3.5               # vuelve a un balanceo normal (sin vueltas enteras)
	# Suelta en la subida hacia delante
	var z0: float = (player.hang.pivot as Vector3).z if player.hang.has("pivot") else player.global_position.z
	await run(func(i, f):
		i.move = Vector2(0, 1)
		var ph := float(player.hang.get("phi", 0.0)); var om := float(player.hang.get("omega", 0.0))
		i.jump_pressed = player.state == PlayerController.State.HANG and ph > 0.5 and om > 0.0, 200,
		func(): return player.state == PlayerController.State.GROUND and _f > 5)
	var dz := z0 - player.global_position.z
	check("Barra: SALTO suelta con el impulso (lache, %.1f m hacia delante)" % dz, "Lache" in moves and dz > 1.2 and dz < 4.0 and player.state == PlayerController.State.GROUND, str(moves))
	check("Barra: puntúa y tiene nombre", ComboSystem.MOVES.has("Giant Swing") and MoveNames.es("Bar Catch") == "Agarre a barra", "")
	body.queue_free()
	await get_tree().physics_frame

## Balanceos en la barra: agarrarse pulsando SALTO en el aire, pirueta, gigante atrás, dominada a
## apoyo, vuelta de cadera, bajada con impulso y salida por debajo
func t_barra_gimnasia() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.05, 0.05)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 2.6, 26)
	await get_tree().physics_frame
	var S := PlayerController.State
	var barra := body.global_position
	var rig: BodyRig = game.rig
	for vez in 2:
		await place(Vector3(-35, 0.75, 26.7), Vector3.FORWARD)
		player.camera_yaw = 0.0
		player.velocity = Vector3(0, 1.5, -1.2)
		player._enter_air("jump")
		await run(func(i, f): i.jump_pressed = f == 2; i.jump_held = f == 2, 14, func(): return player.state == S.HANG)
		if player.state != S.HANG:
			check("Barra de gimnasia: se agarra", false, str(player.state))
			body.queue_free()
			return
		await run(func(i, f): pass, 20)
		player.hang.phi = 0.0
		player.hang.omega = 0.0
		moves.clear()
		var mano := {"d": 0.0}
		var modo := func() -> String: return String(player.hang.get("mode", "")) if player.state == S.HANG else "fuera"
		var mide := func(f) -> void:
			if f > 3 and player.state == S.HANG and rig.human:
				for sd in ["l", "r"]:
					if modo.call() == "corte": continue          # al cortar, una mano suelta a propósito
					var h: Vector3 = rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("hand_" + sd)).origin
					mano.d = maxf(mano.d, Vector2(h.y - barra.y, h.z - barra.z).length())
		if vez == 0:
			await run(func(i, f): i.move = Vector2(0, -1) if f < 4 else Vector2.ZERO; i.vault_pressed = f == 2; mide.call(f), 90, func(): return modo.call() == "support")
			check("Barra: joystick atrás + VAULT = subida de estómago (%s)" % str(moves), "Pullover" in moves and modo.call() == "support", modo.call())
			for lado: float in [1.0, -1.0]:
				moves.clear()
				var c := {"y": 9.0}
				var pie := "fr" if lado > 0.0 else "fl"
				var cruza := func() -> void:
					var e := rig.limb_end(pie)
					if absf(e.z - barra.z) < 0.12: c.y = minf(c.y, e.y - barra.y)
				await run(func(i, f): i.move = Vector2(lado, 0) if f > 14 and f < 20 else Vector2.ZERO; mide.call(f); cruza.call(), 90, func(): return modo.call() == "cabal")
				check("Barra: corte de pierna %s, el pie pasa por encima (%.0f cm)" % ["derecha" if lado > 0.0 else "izquierda", c.y * 100.0], "Leg Cut" in moves and modo.call() == "cabal" and c.y > 0.0 and c.y < 2.0, str(moves))
				await run(func(i, f): i.move = Vector2(0, 1) if f > 12 and f < 18 else Vector2.ZERO; mide.call(f), 110, func(): return "Front Stride Circle" in moves and modo.call() == "cabal")
				check("Barra: vuelta al frente en cabalgata", "Front Stride Circle" in moves and modo.call() == "cabal", str(moves))
				await run(func(i, f): i.move = Vector2(0, -1) if f > 18 and f < 24 else Vector2.ZERO; mide.call(f), 90, func(): return modo.call() == "support")
				check("Barra: corte de pierna atrás vuelve al apoyo", "Leg Cut Back" in moves and modo.call() == "support", str(moves))
			moves.clear()
			await run(func(i, f): i.move = Vector2(0, -1) if f > 14 and f < 20 else Vector2.ZERO; i.vault_pressed = f == 33; mide.call(f), 130, func(): return modo.call() == "vert" and float(player.hang.t) > 0.6)
			var pies := (rig.limb_end("fl") + rig.limb_end("fr")) * 0.5 - barra
			check("Barra: impulso + VAULT = vertical invertida, recta sobre la barra (pies a %.2f m, desvío %.0f cm)" % [pies.y, absf(pies.z) * 100.0], "Bar Handstand" in moves and pies.y > 1.7 and absf(pies.z) < 0.18, "%s %s" % [modo.call(), moves])
			await run(func(i, f): i.move = Vector2(0, 1) if f < 6 else Vector2.ZERO; mide.call(f), 40)
			check("Barra: de la vertical cae a balanceo", modo.call() == "hang" and absf(float(player.hang.omega)) > 1.0, modo.call())
			check("Barra: las manos no se separan de la barra (máx %.0f cm)" % (mano.d * 100.0), mano.d < 0.14, "")
			await run(func(i, f): i.action_pressed = f == 1, 4)
			await run(func(i, f): pass, 90, func(): return player.state == S.GROUND)
		else:
			await run(func(i, f): i.vault_pressed = f == 1; mide.call(f), 70, func(): return modo.call() == "support")
			await run(func(i, f): i.move = Vector2(0, -1) if f > 14 and f < 20 else Vector2.ZERO; i.jump_pressed = f == 33; mide.call(f), 160, func(): return modo.call() == "fuera")
			var v := player.velocity
			check("Barra: impulso + SALTO = salida de plantillas hacia delante (%.1f, %.1f)" % [-v.z, v.y], "Sole Circle Shoot" in moves and -v.z > 2.0 and v.y > 1.0, "%s" % [moves])
			check("Barra: en plantillas las manos no se separan de la barra (máx %.0f cm)" % (mano.d * 100.0), mano.d < 0.14, "")
			await run(func(i, f): pass, 120, func(): return player.state == S.GROUND)
			check("Barra: cae de pie", player.state == S.GROUND, str(player.state))
	body.queue_free()

func t_bar_moves() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.05, 0.05)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 2.35, 26)
	await get_tree().physics_frame
	var bar_top := 2.375
	var S := PlayerController.State
	# 1) En el aire, cerca de la barra pero sin llegar con las manos: pulsando SALTO se agarra
	await place(Vector3(-35, 0.5, 26.7), Vector3.FORWARD)
	player.camera_yaw = 0.0
	player.velocity = Vector3(0, 1.5, -1.2)
	player._enter_air("jump")
	moves.clear()
	await run(func(i, f): i.jump_pressed = f == 2; i.jump_held = f == 2, 12, func(): return player.state == S.HANG)
	check("Barra: en el aire cerca de la barra, SALTO se agarra (%s)" % str(moves), player.state == S.HANG and player.hang.has("pivot") and "Bar Catch" in moves, str(player.state))
	if player.state != S.HANG:
		body.queue_free()
		return
	# 1b) Lanzándose desde lejos (salto normal corriendo) y pulsando SALTO al llegar: se agarra
	await run(func(i, f): i.action_pressed = f == 1, 4)
	await run(func(i, f): pass, 90, func(): return player.state == S.GROUND)
	await place(Vector3(-35, 0.1, 32.0), Vector3.FORWARD)
	player.camera_yaw = 0.0
	moves.clear()
	var jumped := {"j": false, "air": false}
	await run(func(i, f):
		i.move = Vector2(0, 1)
		i.sprint = true
		var z := player.global_position.z
		jumped.air = jumped.air or (jumped.j and player.state == S.AIR)
		var jp := false
		if not jumped.j and z < 29.6 and player.state == S.GROUND:
			jp = true
			jumped.j = true
		elif jumped.j and player.state == S.AIR and z < 27.2:
			jp = true
		i.jump_pressed = jp
		i.jump_held = jp, 200, func(): return player.state == S.HANG or (jumped.air and player.state == S.GROUND))
	check("Barra: lanzándose desde lejos y pulsando SALTO al llegar se agarra (%s)" % str(moves), player.state == S.HANG and "Bar Catch" in moves, str(player.state))
	if player.state != S.HANG:
		body.queue_free()
		return
	# 2) Pirueta: GIRO colgado da medio giro, cambia de lado y sigue colgado
	player.hang.omega = 1.5
	var f0: Vector3 = player.facing
	moves.clear()
	await run(func(i, f): i.twist = 1.0 if f >= 12 and f < 15 else 0.0; i.twist_held = f >= 12 and f < 15, 40)
	check("Barra: GIRO hace la pirueta (medio giro, %s)" % str(moves), "Pirouette" in moves and player.facing.dot(f0) < -0.9 and player.state == S.HANG, "")
	# 3) Gigante atrás: empujando ↓ con mucho impulso hacia atrás da la vuelta entera
	player.hang.phi = 0.0
	player.hang.omega = -6.5
	moves.clear()
	# (la cámara mira a -Z: hacia atrás del atleta según hacia dónde mire tras la pirueta)
	var back_stick := Vector2(0, 1) if player.facing.z > 0.0 else Vector2(0, -1)
	await run(func(i, f): i.move = back_stick, 120, func(): return "Back Giant" in moves)
	check("Barra: ↓ con impulso da el gigante atrás (%s)" % str(moves), "Back Giant" in moves and player.state == S.HANG, "")
	# 4) Dominada: quieto, VAULT sube al apoyo (cadera en la barra, hombros por encima)
	player.hang.phi = 0.0
	player.hang.omega = 0.0
	moves.clear()
	await run(func(i, f): i.vault_pressed = f == 1, 60, func(): return player.hang.get("mode", "") == "support")
	var feet_y := player.global_position.y
	check("Barra: VAULT colgado sube al apoyo (dominada, pies a %.2f m de la barra)" % (bar_top - feet_y),
		"Muscle Up" in moves and player.hang.get("mode", "") == "support" and absf(bar_top - feet_y - 0.98) < 0.1, str(moves))
	var hm: HumanModel = game.rig.human if game.rig else null
	if hm and hm.skeleton:
		await run(func(i, f): pass, 10)
		var sk := hm.skeleton
		var gap := 0.0
		for sd in ["l", "r"]:
			if hm.hand_goals.has(sd):
				var hw := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd)).origin
				gap = maxf(gap, hw.distance_to(hm.hand_goals[sd][0]))
		var hd := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
		check("Barra: en apoyo las manos agarran la barra y la cabeza queda por encima (%.0f cm, cabeza +%.2f m)" % [gap * 100.0, hd.y - bar_top],
			gap < 0.15 and hd.y > bar_top + 0.5, "")
	# 5) Vuelta de cadera: ↑ en apoyo da la vuelta entera y vuelve al apoyo
	moves.clear()
	var circ := {"max": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1) if f < 4 else Vector2.ZERO
		circ.max = maxf(circ.max, float(player.hang.get("circ", 0.0))), 90, func(): return _f > 10 and player.hang.get("mode", "") == "support")
	check("Barra: ↑ en apoyo hace la vuelta de cadera (%.0f°)" % rad_to_deg(circ.max), "Hip Circle" in moves and circ.max > deg_to_rad(300) and player.hang.get("mode", "") == "support", "")
	# 6) Bajada con impulso: ↓ en apoyo vuelve a colgar balanceándose
	moves.clear()
	await run(func(i, f): i.move = Vector2(0, -1) if f < 20 else Vector2.ZERO, 60, func(): return player.hang.get("mode", "") == "hang")
	var amp := {"max": 0.0}
	await run(func(i, f): amp.max = maxf(amp.max, absf(float(player.hang.get("phi", 0.0)))), 40)
	check("Barra: ↓ en apoyo baja con impulso al balanceo (%.0f°)" % rad_to_deg(amp.max), "Cast" in moves and player.state == S.HANG and amp.max > deg_to_rad(45), "")
	# 7) Salida por debajo: desde el apoyo, SALTO vuela hacia delante y cae de pie
	player.hang.phi = 0.0
	player.hang.omega = 0.0
	await run(func(i, f): i.vault_pressed = f == 1, 60, func(): return player.hang.get("mode", "") == "support")
	moves.clear()
	var p0 := player.global_position
	var fw: Vector3 = player.facing
	await run(func(i, f): i.jump_pressed = f == 3; i.jump_held = f == 3, 150, func(): return player.state == S.GROUND and _f > 10)
	var dz := (player.global_position - p0).dot(fw)
	check("Barra: SALTO en apoyo sale por debajo de la barra (%.1f m hacia delante, %s)" % [dz, str(moves)], "Underswing" in moves and player.state == S.GROUND and dz > 1.2 and dz < 5.0, "")
	check("Barra: los balanceos nuevos puntúan y tienen nombre", ComboSystem.MOVES.has("Hip Circle") and ComboSystem.MOVES.has("Back Giant") and MoveNames.es("Underswing") == "Salida por debajo de la barra", "")
	body.queue_free()
	await get_tree().physics_frame

## Soltarse de la barra balanceando: SALTO = salto de precisión hacia delante (clava la recepción);
## botón de mortal ADELANTE / ATRÁS = se suelta y hace ese mortal
func t_bar_release() -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.05, 0.05)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 2.35, 26)
	await get_tree().physics_frame
	var S := PlayerController.State
	for case in [["precision", 99], ["mortal adelante", 2], ["mortal atrás", -2]]:
		await place(Vector3(-35, 0.5, 26.7), Vector3.FORWARD)
		player.camera_yaw = 0.0
		player.velocity = Vector3(0, 1.5, -1.2)
		player._enter_air("jump")
		await run(func(i, f): i.jump_pressed = f == 2; i.jump_held = f == 2, 12, func(): return player.state == S.HANG)
		if player.state != S.HANG:
			check("Barra (%s): se agarra para soltarse" % case[0], false, str(player.state))
			continue
		player.hang.phi = 0.0
		player.hang.omega = 3.0
		moves.clear()
		var p0 := player.global_position
		var info := {"pitch": 0.0, "rel": false, "style": ""}
		var sec: int = case[1]
		await run(func(i, f):
			i.move = Vector2(0, 1) if player.state == S.HANG else Vector2.ZERO
			var go: bool = player.state == S.HANG and float(player.hang.phi) > 0.4 and float(player.hang.omega) > 0.0 and f > 30
			if go and not info.rel:
				info.rel = true
				if sec == 99:
					i.jump_pressed = true
					i.jump_held = true
				else:
					i.flip_press = sec
			if player.state == S.AIR:
				info.pitch = maxf(info.pitch, absf(float(player.tricks.total.get("pitch", 0.0))))
				if player.tricks.style != "":
					info.style = player.tricks.style, 300,
			func(): return info.rel and player.state in [S.GROUND, S.ROLL, S.CRASH] and _f > 5)
		var dz := p0.z - player.global_position.z
		if sec == 99:
			check("Barra: balanceando, SALTO hace un salto de precisión hacia delante y clava (%.1f m, %s)" % [dz, str(moves)],
				"Lache" in moves and "Precision Jump" in moves and player.state == S.GROUND and dz > 2.0 and dz < 8.0, str(player.state))
		else:
			var want := "front" if sec == 2 else "back"
			check("Barra: balanceando, botón de %s se suelta y hace el mortal (%.0f°, estilo %s, %s)" % [case[0], rad_to_deg(info.pitch), info.style, str(moves)],
				"Fly Away" in moves and info.style == want and info.pitch > deg_to_rad(300) and player.state != S.CRASH, str(player.state))
		await run(func(i, f): pass, 30)
	body.queue_free()
	await get_tree().physics_frame

## Saltos de precisión encima de vallas y barras: cayendo encima se posa y queda en equilibrio
## (desde arriba, corriendo desde lejos y soltándose de una barra)
func t_rail_precision_land() -> void:
	var S := PlayerController.State
	var mk := func(size: Vector3, pos: Vector3) -> StaticBody3D:
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var x := BoxShape3D.new()
		x.size = size
		c.shape = x
		b.add_child(c)
		game.add_child(b)
		b.global_position = pos
		return b
	var made := []
	# 1) Cayendo encima de una valla (perpendicular al camino)
	made.append(mk.call(Vector3(3.0, 0.05, 0.05), Vector3(-35, 1.0, 26)))
	# 2) Barra alta
	made.append(mk.call(Vector3(3.0, 0.05, 0.05), Vector3(-40, 2.35, 26)))
	await get_tree().physics_frame
	for c in [["valla", Vector3(-35, 2.2, 26.15), 1.025], ["barra alta", Vector3(-40, 3.4, 26.15), 2.375]]:
		await place(c[1], Vector3.FORWARD)
		player.velocity = Vector3(0, -0.5, -0.3)
		player._enter_air("jump")
		moves.clear()
		await run(func(i, f): pass, 90, func(): return player.state != S.AIR and _f > 3)
		await run(func(i, f): pass, 30)
		check("Precisión: cayendo encima de la %s se queda de pie en equilibrio (y=%.2f, %s)" % [c[0], player.global_position.y, str(moves)],
			player.state == S.GROUND and absf(player.global_position.y - float(c[2])) < 0.06 and player._on_rail() and "Rail Precision" in moves, str(player.state))
	# 3) Corriendo hacia la valla, SALTO desde 2,5 m: sube encima y se queda
	await place(Vector3(-35, 0.1, 33.0), Vector3.FORWARD)
	player.camera_yaw = 0.0
	moves.clear()
	var st := {"j": false, "air": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.6) if not st.j else Vector2.ZERO        # trotando
		var jp: bool = not st.j and player.global_position.z < 27.6 and player.state == S.GROUND
		if jp:
			st.j = true
		st.air = st.air or (st.j and player.state == S.AIR)
		i.jump_pressed = jp
		i.jump_held = jp, 200, func(): return st.air and player.state != S.AIR)
	await run(func(i, f): pass, 30)
	check("Precisión: trotando, SALTO desde 1,6 m sube encima de la valla y se queda (y=%.2f, %s)" % [player.global_position.y, str(moves)],
		player.state == S.GROUND and absf(player.global_position.y - 1.025) < 0.06 and "Rail Precision" in moves, str(player.state))
	# 3b) Encima de la valla: un mortal (botón) la deja y cae al suelo sin volver a pegarse a ella
	moves.clear()
	await run(func(i, f): i.flip_press = 2 if f == 2 else 99, 150, func(): return _f > 20 and player.state == S.GROUND)
	await run(func(i, f): pass, 20)
	check("Valla: encima, el botón de mortal hace el mortal y cae de pie (y=%.2f, %s)" % [player.global_position.y, str(moves)],
		player.global_position.y < 0.3 and player.rail.is_empty() and moves.any(func(m): return String(m).contains("lip") or String(m).contains("Front")) and player.state == S.GROUND, str(player.state))
	# 3c) Andando por la valla hasta pasar el extremo: cae (no se vuelve a subir sola)
	await place(Vector3(-34.0, 1.6, 26.0), Vector3.RIGHT)
	player.velocity = Vector3(0, -0.5, 0)
	player._enter_air("jump")
	await run(func(i, f): pass, 60, func(): return player.state == S.GROUND and _f > 3)
	var on0: bool = not player.rail.is_empty()
	var wk := {"y": 9.0}
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.RIGHT
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y))))
		wk.y = player.global_position.y, 200, func(): return player.global_position.y < 0.3 and player.state == S.GROUND)
	check("Valla: andando por ella hasta el extremo se cae al suelo (encima al empezar: %s, y=%.2f)" % [on0, player.global_position.y],
		on0 and player.global_position.y < 0.3, str(player.state))
	# 3d) Muro de 30 cm: es precisión normal, no equilibrio en valla
	var wall: StaticBody3D = mk.call(Vector3(3.0, 1.0, 0.3), Vector3(-30, 0.5, 26))
	await get_tree().physics_frame
	await place(Vector3(-30, 2.0, 26.1), Vector3.FORWARD)
	player.velocity = Vector3(0, -0.5, 0)
	player._enter_air("jump")
	await run(func(i, f): pass, 90, func(): return player.state != S.AIR and _f > 3)
	check("Precisión: en un muro de 30 cm no se trata como valla (rail vacío)", player.rail.is_empty() and player.state == S.GROUND, str(player.rail))
	wall.queue_free()
	# 4) Soltándose de una barra con salto de precisión encima de una valla (a lo largo del vuelo)
	for b in made:
		b.queue_free()
	made.clear()
	made.append(mk.call(Vector3(3.0, 0.05, 0.05), Vector3(-35, 2.35, 26)))
	# la salida de precisión es corta (humana: ~1 m), así que la valla empieza cerca de la barra
	made.append(mk.call(Vector3(0.05, 0.05, 8.0), Vector3(-35, 0.9, 20.8)))
	await get_tree().physics_frame
	await place(Vector3(-35, 0.5, 26.7), Vector3.FORWARD)
	player.camera_yaw = 0.0
	player.velocity = Vector3(0, 1.5, -1.2)
	player._enter_air("jump")
	await run(func(i, f): i.jump_pressed = f == 2; i.jump_held = f == 2, 12, func(): return player.state == S.HANG)
	var ok_hang: bool = player.state == S.HANG
	if ok_hang:
		player.hang.phi = 0.0
		player.hang.omega = 3.0
	moves.clear()
	var rel := {"r": false}
	await run(func(i, f):
		var go: bool = player.state == S.HANG and float(player.hang.phi) > 0.4 and float(player.hang.omega) > 0.0 and f > 20 and not rel.r
		if go:
			rel.r = true
		i.jump_pressed = go
		i.jump_held = go, 300, func(): return rel.r and player.state != S.AIR and player.state != S.HANG)
	await run(func(i, f): pass, 30)
	check("Precisión: soltándose de la barra cae encima de la valla y se queda (y=%.2f, %s)" % [player.global_position.y, str(moves)],
		ok_hang and player.state == S.GROUND and absf(player.global_position.y - 0.925) < 0.06 and "Rail Precision" in moves, str(player.state))
	for b in made:
		b.queue_free()
	await get_tree().physics_frame

## Peatones: aparecen alrededor, pisan suelo libre (nunca dentro de un muro) y se apartan
func t_crowd() -> void:
	if not game.PEDESTRIANS:
		check("Peatones: quitados del juego (no hay ningún NPC en el mundo)", game.crowd == null and game.find_child("Crowd", true, false) == null, "")
		return
	var cr: Crowd = game.crowd
	await place(Vector3(-20, 0.1, -10), Vector3.FORWARD)
	cr.visible = true
	cr.clear()
	cr.build_now(player.global_position, 40.0)
	await run(func(i, f): pass, 120)
	var space := game.get_viewport().world_3d.direct_space_state
	var bad := 0
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 1.0, 0.4)
	for n in cr.npcs:
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = box
		sq.transform = Transform3D(Basis(), n.pos + Vector3(0, 0.9, 0))
		sq.exclude = [player.get_rid()]
		if not space.intersect_shape(sq, 1).is_empty():
			bad += 1
	check("Peatones: aparecen por la ciudad sin meterse en muros (%d, %d dentro)" % [cr.npcs.size(), bad], cr.npcs.size() >= 20 and bad <= 1, "")
	# Los más cercanos llevan el modelo realista del jugador, animado
	cr.set_heroes(4)
	await run(func(i, f): pass, 30)
	var vis: Array = cr.heroes.filter(func(h): return h.visible)
	var moved := false
	if not vis.is_empty():
		var h: NpcActor = vis[0]
		var q0: Quaternion = (h.joints["hip_l"] as Node3D).quaternion
		await run(func(i, f): pass, 20)
		moved = h.visible and not (h.joints["hip_l"] as Node3D).quaternion.is_equal_approx(q0)
	check("Peatones: los cercanos usan el modelo realista y se animan (%d visibles)" % vis.size(), vis.size() >= 1 and moved, "")
	# Se apartan cuando el atleta se les echa encima
	var target: Dictionary = {}
	for n in cr.npcs:
		if n.wait <= 0.0:
			target = n
			break
	var f0 := cr.fled
	if not target.is_empty():
		await place(target.pos + Vector3(0, 0.1, 0), Vector3.FORWARD)
		await run(func(i, f): pass, 10)
	check("Peatones: se apartan corriendo si se les echa encima", cr.fled > f0 and float(target.get("speed", 0.0)) > 3.0, "")

## Mapa del mundo: se abre pausando, muestra los distritos, se mueve y acerca, y tocando un
## distrito se viaja a él (y se cierra quitando la pausa).
## Camas elásticas funcionales: el bote crece con SALTO a tiempo (hasta ~4 m, nunca más), sin
## pulsar se apaga hasta quedar de pie en la lona, y se puede hacer un mortal en el aire.
func t_trampolines() -> void:
	var tl: Array = game.level_info.get("trampolines_list", [])
	check("Camas elásticas: hay parque de camas", tl.size() >= 9, str(tl.size()))
	if tl.is_empty():
		return
	var td: Dictionary = tl[4]
	var r: Rect2 = td.rect
	var y: float = td.y
	await place(Vector3(r.get_center().x, y + 0.05, r.get_center().y), Vector3.FORWARD)
	moves.clear()
	var st := {"peaks": [], "cur": -99.0, "up": false, "off": false}
	await run(func(i, f):
		var p := player.global_position
		st.off = st.off or not r.grow(0.2).has_point(Vector2(p.x, p.z))
		# SALTO al empezar y cada vez que cae cerca de la lona
		i.jump_pressed = f == 2 or (player.state == PlayerController.State.AIR and player.velocity.y < 0.0 and p.y < y + 0.25 and p.y > y + 0.1)
		if player.state == PlayerController.State.AIR:
			if player.velocity.y > 0.0:
				st.up = true
			elif st.up:
				st.up = false
				st.peaks.append(p.y - y)
		, 600, func(): return st.peaks.size() >= 9)
	var pk: Array = st.peaks
	var top := 0.0
	for v in pk: top = maxf(top, v)
	var grows: bool = pk.size() >= 5 and pk[3] > pk[0] + 0.8
	check("Camas elásticas: SALTO a tiempo sube rebote a rebote (%s m)" % ", ".join(pk.map(func(v): return "%.1f" % v)), grows and top > 3.3 and top < 4.4 and not st.off, "")
	check("Camas elásticas: puntúa el rebote", "Trampoline Boost" in moves, str(moves.slice(0, 6)))
	# Sin pulsar: el bote se apaga y queda de pie sobre la lona
	var f_stop := await run(func(i, f): pass, 600, func(): return player.state == PlayerController.State.GROUND and player.state_time > 0.3)
	check("Camas elásticas: sin pulsar el bote se apaga y queda de pie (%.1f s)" % (f_stop / 60.0),
		player.state == PlayerController.State.GROUND and absf(player.global_position.y - y) < 0.1 and f_stop < 480, "")
	# Mortal atrás desde un bote alto: cae de pie y sigue rebotando
	moves.clear()
	var fl := {"done": false}
	await run(func(i, f):
		var p := player.global_position
		i.jump_pressed = f == 2 or (player.state == PlayerController.State.AIR and player.velocity.y < 0.0 and p.y < y + 0.25 and p.y > y + 0.1)
		if not fl.done and player.state == PlayerController.State.AIR and player.velocity.y > 6.0:
			i.flick = Vector2(0, 1); fl.done = true
		, 600, func(): return fl.done and moves.any(func(m): return "flip" in m.to_lower()))
	check("Camas elásticas: mortal en el aire y recepción en la lona (%s)" % str(moves.slice(0, 8)), moves.any(func(m): return "flip" in m.to_lower()), "")

## Mapa estilo GTA: tocar un icono (recorrido) abre su ficha y VIAJAR lleva a su salida; tocar el
## mapa marca un destino (ruta en el mapa, flecha y haz de luz en el juego) que se quita al llegar.
func _map_btn(ms: MapScreen, id: String) -> bool:
	for b in ms._btns:
		if b[1] == id:
			ms.tap((b[0] as Rect2).get_center())
			return true
	return false

func t_map_interactive() -> void:
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	var ms: MapScreen = game.ui.map_screen
	var course := {}
	for e in ms.pois:
		if e.kind == "course":
			course = e
			break
	check("Mapa interactivo: recorridos, saltos, spots, Corona y faro tocables (%d puntos)" % ms.pois.size(),
		not course.is_empty() and ms.pois.any(func(e): return e.kind == "jump") and ms.pois.any(func(e): return e.kind == "spot")
		and ms.pois.any(func(e): return e.kind == "crown"), "")
	var cq: Vector3 = course.pos
	ms.center = Vector2(cq.x, cq.z)
	ms.queue_redraw()
	await run(func(i, f): pass, 2)
	ms.tap(ms.w2s(Vector2(cq.x, cq.z)))
	await run(func(i, f): pass, 2)
	check("Mapa interactivo: tocar la salida de un recorrido abre su ficha", ms.sel_poi.get("kind", "") == "course" and String(ms.sel_poi.name) == String(course.name), str(ms.sel_poi.get("name", "")))
	var ok := _map_btn(ms, "poi_travel")
	await run(func(i, f): pass, 10)
	var d := Vector2(player.global_position.x - cq.x, player.global_position.z - cq.z).length()
	check("Mapa interactivo: VIAJAR lleva a la salida del recorrido (%.1f m) y vuelve al juego" % d, ok and d < 1.5 and not ms.visible and not get_tree().paused, "")
	# Destino: tocar un punto vacío del mapa a ~40 m
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	ms.sel_poi = {}; ms.selected = ""
	var target_w := Vector2(-35, 35)
	ms.center = target_w
	ms.queue_redraw()
	await run(func(i, f): pass, 2)
	ms.tap(ms.w2s(target_w))
	var wp: Waypoint = game.waypoint
	var wt: Vector3 = wp.target if wp.has_target() else Vector3.INF
	check("Mapa interactivo: tocar el mapa marca un destino en ese punto (ficha de DESTINO abierta)",
		wp.has_target() and Vector2(wt.x - target_w.x, wt.z - target_w.y).length() < 1.0 and ms.sel_poi.get("kind", "") == "wp", str(wt))
	ms.close()
	get_tree().paused = false
	await run(func(i, f): pass, 3)
	check("Destino: en el juego se ven la flecha y el haz de luz (%.0f m)" % wp.distance(), wp.hud.visible and wp.beacon.visible and wp.distance() > 20.0, "")
	await place(Vector3(-35, 0.1, 37), Vector3.FORWARD)
	await run(func(i, f): pass, 5)
	check("Destino: al llegar se quita solo", not wp.has_target() and not wp.beacon.visible, "")
	# QUITAR desde su ficha
	wp.set_target(Vector3(-35, 0.0, 20))
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	ms.center = Vector2(-35, 20)
	ms.queue_redraw()
	await run(func(i, f): pass, 2)
	ms.tap(ms.w2s(Vector2(-35, 20)))
	await run(func(i, f): pass, 2)
	var opened: bool = ms.sel_poi.get("kind", "") == "wp"
	_map_btn(ms, "wp_clear")
	check("Destino: tocarlo en el mapa abre su ficha y QUITAR lo borra", opened and not wp.has_target(), "")
	ms.close()
	get_tree().paused = false
	await run(func(i, f): pass, 2)

func t_world_map() -> void:
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	var ms: MapScreen = game.ui.map_screen
	var names := ms.badges.map(func(b): return b.name)
	check("Mapa: se abre, pausa el juego y muestra los distritos (%d)" % ms.badges.size(),
		ms.visible and get_tree().paused and ms.badges.size() >= 6 and names.has("SKYLINE") and not names.has("NEON DISTRICT") and names.has("FREERUNNING ACADEMY"), str(names))
	var z0 := ms.zoom
	ms.set_zoom(z0 * 2.0, ms.size * 0.5)
	var c0 := ms.center
	ms._press(0, Vector2(600, 300), true)
	ms._drag(0, Vector2(700, 340))
	ms._press(0, Vector2(700, 340), false)
	check("Mapa: se acerca y se arrastra", ms.zoom > z0 * 1.9 and ms.center.distance_to(c0) > 5.0 and ms.visible, "zoom %.2f centro %s" % [ms.zoom, ms.center])
	# Capa de spots de parkour: barandillas, barras, cajas/andamios y paredes de wall run, en su
	# sitio final (los de Neon dentro de Neon) y con interruptor en la leyenda
	var kinds := {}
	for e in ms.spots:
		kinds[e[1]] = kinds.get(e[1], 0) + 1
	var nr: Rect2 = WorldLayout.placed_rect("neon")
	var np_w: Dictionary = game.level_info.get("neon_props", {})
	var wall_ok := ms.spots.any(func(e): return e[1] == "wall" and nr.grow(2.0).has_point(e[0]) and (e[0] as Vector2).distance_to(Vector2(np_w.wall_at.x, np_w.wall_at.z)) < 12.0)
	ms.queue_redraw()
	await get_tree().process_frame
	var sw := Rect2()
	for b in ms._btns:
		if b[1] == "spots":
			sw = b[0]
	ms.tap(sw.get_center())
	var off := not ms.show_spots
	ms.tap(sw.get_center())
	check("Mapa: capa de spots de parkour %s, los de Neon en Neon, y se quita/pone desde la leyenda" % str(kinds),
		kinds.get("rail", 0) >= 20 and kinds.get("bar", 0) >= 12 and kinds.get("box", 0) >= 12 and kinds.get("wall", 0) >= 12 and wall_ok and off and ms.show_spots, "")
	ms.queue_redraw()
	await get_tree().process_frame
	var neon: Dictionary = {}
	for b in ms.badges:
		if b.key == "skyline":
			neon = b
	ms.center = neon.pos
	ms.queue_redraw()
	await get_tree().process_frame
	ms.tap(ms.w2s(neon.pos))
	ms.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var travel_r := Rect2()
	for b in ms._btns:
		if b[1] == "travel":
			travel_r = b[0]
	check("Mapa: tocar un distrito abre su ficha con VIAJAR (sin viajar aún)", ms.selected == "skyline" and ms.visible and travel_r.size.x > 0.0, ms.selected)
	ms.tap(travel_r.get_center())
	await run(func(i, f): pass, 5)
	var sp: Vector3 = game.level_info.spawns["skyline"][0]
	check("Mapa: VIAJAR lleva al distrito y cierra el mapa", not ms.visible and not get_tree().paused and player.global_position.distance_to(sp) < 3.0,
		str(player.global_position))

## Escaleras: con el joystick torcido 35° se sube igualmente sin caerse por el lado
func t_stair_assist() -> void:
	await place(Vector3(-17.3, 0.1, -100.6), Vector3.FORWARD)
	player.camera_yaw = 0.0
	var best := {"y": 0.0}
	await run(func(i, f):
		i.move = Vector2(sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0))) * 0.75
		best.y = maxf(best.y, player.global_position.y), 420)
	check("Escaleras: subiendo con el joystick torcido no se cae por el lado (llega a %.1f m)" % best.y, best.y > 4.6, str(player.global_position))
	var wide := 0
	for r in game.level_info.get("world_stairs", []):
		if float(r[2]) >= 1.5:
			wide += 1
	check("Escaleras: todas de 1,5 m o más (%d de %d)" % [wide, game.level_info.get("world_stairs", []).size()],
		wide == game.level_info.get("world_stairs", []).size(), "")

## Las barras del mundo (parque de barras de la plaza del barrio oeste) sirven para colgarse
func t_city_bar() -> void:
	await place(Vector3(-125.5, 0.1, 21.6), Vector3.BACK)
	player.camera_yaw = PI
	moves.clear()
	await run(func(i, f):
		i.move = Vector2(0, 0.5) if player.global_position.z < 23.6 else Vector2.ZERO
		i.jump_pressed = player.global_position.z >= 23.6 and player.state == PlayerController.State.GROUND
		i.jump_held = i.jump_pressed, 150, func(): return player.state == PlayerController.State.HANG)
	check("Ciudad: las barras del parque de la plaza se agarran (%s)" % str(moves),
		player.state == PlayerController.State.HANG and player.hang.get("bar", false), str(player.state))
	await place(Vector3(-125.5, 0.1, 21.6), Vector3.BACK)

## El muñeco se dibuja interpolado entre pasos de física (móvil a 30-45 FPS sin tirones)
func t_smooth_visual() -> void:
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	await run(func(i, f): i.move = Vector2(0, 1), 40)
	var r: BodyRig = game.rig
	var a: Vector3 = r._phys_prev
	var b: Vector3 = r._phys_cur
	var mid := r.visual_origin()
	var on_seg := a.distance_to(b) > 0.05 and absf(a.distance_to(mid) + mid.distance_to(b) - a.distance_to(b)) < 0.001 and b == player.global_position
	check("Movimiento suave: el muñeco se dibuja entre los dos últimos pasos de física (%.3f m entre pasos)" % a.distance_to(b), on_seg, "%s %s %s" % [a, mid, b])
	check("Movimiento suave: la cámara no usa interpolación propia (sigue al muñeco)", game.camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "")

func t_edge_and_takeoff() -> void:
	# Plataforma de 3 m con borde en z = 38
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(4, 3, 4)
	cs.shape = bx
	body.add_child(cs)
	game.add_child(body)
	body.global_position = Vector3(-35, 1.5, 40)
	await get_tree().physics_frame
	# 1) Andando hacia el borde se para en él; si sigue empujando, baja
	await place(Vector3(-35, 3.05, 39.2), Vector3.FORWARD)
	player.camera_yaw = 0.0
	var e := {"edge": 0, "minz": 99.0, "y_hold": 99.0}
	await run(func(i, f):
		i.move = Vector2(0, 0.4)
		if player.at_edge:
			e.edge += 1
		e.minz = minf(e.minz, player.global_position.z)
		e.y_hold = minf(e.y_hold, player.global_position.y), 200, func(): return e.edge >= 20)
	check("Borde: andando se para con las puntas en el borde (z mín %.2f, altura %.2f)" % [e.minz, e.y_hold],
		e.edge >= 20 and e.minz > 37.55 and e.y_hold > 2.9, str(e))
	await run(func(i, f): i.move = Vector2(0, 0.4), 150, func(): return player.global_position.y < 0.5 or player.state == PlayerController.State.HANG)
	check("Borde: si sigue empujando hacia el vacío, baja (%s, altura %.2f)" % [player.state, player.global_position.y], player.global_position.y < 0.5 or player.state == PlayerController.State.HANG, "")
	# 2) De espaldas al borde, mortal atrás desde parado: cae abajo (no en el mismo borde)
	await place(Vector3(-35, 3.05, 38.6), Vector3.BACK)
	moves.clear(); landings.clear()
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck, 240,
		func(): return _f > 10 and player.state == PlayerController.State.GROUND)
	var gp := player.global_position
	check("Borde: mortal atrás de espaldas al borde cae abajo (y %.2f, z %.2f, %s)" % [gp.y, gp.z, str(landings.map(func(l): return l.quality))],
		"Backflip" in moves and gp.y < 0.5 and gp.z < 37.6, str(moves))
	body.queue_free()
	await get_tree().physics_frame
	# 3) Cámara de despegue: cámara lenta corta + plano lateral, sin tocar el control
	Settings.takeoff_cam = true
	game.camera.set_process(true)
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	await run(func(i, f): pass, 10)
	var yaw0: float = player.camera_yaw
	var tk := {"min": 1.0, "cam": 0.0, "yaw": 0.0, "end_air": false}
	moves.clear(); landings.clear()
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck
		tk.min = minf(tk.min, Engine.time_scale)
		tk.cam = maxf(tk.cam, game.camera.takeoff)
		tk.yaw = maxf(tk.yaw, absf(player.camera_yaw - yaw0)), 600,
		func(): return _f > 10 and player.state == PlayerController.State.GROUND)
	await run(func(i, f): pass, 20)
	check("Cámara de despegue: tiempo al %.2f, plano lateral %.2f, control estable (yaw %.3f)" % [tk.min, tk.cam, tk.yaw],
		tk.min < 0.5 and tk.cam > 0.8 and tk.yaw < 0.01, "")
	check("Cámara de despegue: el mortal sale y cae limpio, y todo vuelve a la normalidad",
		"Backflip" in moves and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"] and Engine.time_scale == 1.0 and game.camera.takeoff == 0.0, str(landings.map(func(l): return l.quality)))
	Settings.takeoff_cam = false
	game.camera.set_process(false)

func t_slow_motion() -> void:
	Settings.slow_motion = true
	game.camera.set_process(true)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var sm := {"min": 1.0, "t0": -1, "t1": -1, "fov": 999.0, "dur": 0.0}
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		i.tuck = f > 3 and f < 26; i.jump_held = i.tuck
		if Engine.time_scale < 0.99 and sm.t0 < 0:
			sm.t0 = 1
		sm.dur = maxf(sm.dur, game.slowmo_t)
		if sm.t0 >= 0 and sm.t1 < 0 and Engine.time_scale >= 0.999:
			sm.t1 = 1
		sm.min = minf(sm.min, Engine.time_scale)
		sm.fov = minf(sm.fov, game.camera.cam.fov), 900,
		func(): return sm.t1 >= 0 and player.state == PlayerController.State.GROUND)
	var dur: float = sm.dur if sm.t1 >= 0 else -1.0
	check("Cámara lenta: al empezar el mortal el tiempo va a %.2f y dura %.2f s reales" % [sm.min, dur],
		sm.min < 0.55 and dur > 0.3 and dur <= 0.55, "")      # el usuario la quiere corta: medio segundo como mucho
	check("Cámara lenta: el mortal sale igual y cae limpio (%s)" % str(landings.map(func(l): return l.quality)),
		"Backflip" in moves and landings.size() > 0 and landings[-1].quality in ["perfect", "clean"], str(moves))
	check("Cámara lenta: el encuadre se cierra un poco y vuelve (fov mín %.1f, ahora %.1f)" % [sm.fov, game.camera.cam.fov],
		game.camera.cam.fov - sm.fov > 3.0 and Engine.time_scale == 1.0, "")
	Settings.slow_motion = false
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	await run(func(i, f):
		i.jump_pressed = f == 0; i.flick = Vector2(0, -1) if f == 0 else Vector2.ZERO
		sm.min = 1.0 if f == 0 else minf(sm.min, Engine.time_scale), 60)
	check("Cámara lenta: desactivada en Ajustes no cambia el tiempo", sm.min == 1.0, "")
	game.camera.set_process(false)

## Colgado: las manos sobre el borde y NINGUNA parte del cuerpo dentro del muro (medido con el
## volumen aproximado de cada parte: cabeza, pecho, pelvis, rodillas y puntas de los pies).
## Colgado de un muro fino (panel de 25 cm): SALTO sube y queda de pie encima sin caerse por el
## otro lado; joystick atrás + SALTO = salto hacia atrás dándose la vuelta (tic tac); SALTO y
## enseguida mortal atrás = plancha back.
func _hang_panel(mode: String) -> Dictionary:
	await place(Vector3(-35, 0.1, 27.4), Vector3.FORWARD)
	var st := {"hung": false, "jf": -1, "top": 0.0, "end": 0, "fz": 0.0, "z0": 0.0, "fdot": 0.0}
	await run(func(i, f):
		var hanging := player.state == PlayerController.State.HANG
		if hanging and not st.hung and player.state_time > 0.3:
			st.hung = true; st.jf = f; st.z0 = player.global_position.z
		i.move = Vector2(0, 0.8) if not st.hung else (Vector2(0, -1) if mode == "back" else Vector2.ZERO)
		i.jump_held = true
		i.jump_pressed = f == 8 or (st.hung and f == st.jf)
		if mode == "plancha" and st.hung and f == st.jf + 4:
			i.flick = Vector2(0, -1)
		if st.hung and f == st.jf + 12:
			st.fdot = ObstacleSensor.flat(player.facing).normalized().dot(Vector3.BACK)
		if st.hung and player.state == PlayerController.State.GROUND:
			st.end += 1
			st.top = player.global_position.y
		, 300, func(): return st.end >= 70)
	st["z"] = player.global_position.z
	return st

func t_hang_thin_wall() -> void:
	var panel := _slide_beam(0.0, Vector3(4.0, 2.4, 0.25), 1.2)
	await frames(2)
	moves.clear()
	var a := await _hang_panel("up")
	check("Muro fino: se cuelga", a.hung, str(moves))
	check("Muro fino: SALTO sube y se queda encima (no se cae)", a.hung and "Climb Up" in moves and a.top > 2.3 and player.global_position.y > 2.3,
		"y final %.2f %s" % [player.global_position.y, str(moves)])
	moves.clear()
	var b := await _hang_panel("back")
	check("Colgado: joystick atrás + SALTO = salto atrás dándose la vuelta (tic tac)", b.hung and "Tic Tac" in moves and b.fdot > 0.5 and float(b.z) > float(b.z0) + 1.0,
		"mira %.2f z %.2f→%.2f %s" % [b.fdot, b.z0, b.z, str(moves)])
	moves.clear()
	var c := await _hang_panel("plancha")
	check("Colgado: SALTO y mortal atrás = plancha back", c.hung and "Plancha Back" in moves and not ("Climb Up" in moves and player.global_position.y > 2.3),
		str(moves))
	panel.queue_free()
	await frames(2)

## Mortales: de suelo a suelo 2 vueltas como mucho (aunque se pulse más); en un mortal con
## tirabuzón el giro va dentro del mortal (de pie no gira) y la forma del cuerpo depende de los
## tirabuzones; un mortal hacia una valla cae encima en equilibrio.
func t_flip_rules() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	# 1 · Tres pulsaciones desde el suelo: doble como mucho
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var st := {"n": 0, "pitch": 0.0}
	var presses := [-1.0, 0.0, 0.05, 0.12]
	await run(func(i, f):
		if st.n < presses.size() and f > 3:
			var at := player.tricks.air_time if player.state == PlayerController.State.AIR else -1.0
			var pr: float = presses[st.n]
			if (pr < 0.0 and st.n == 0) or (pr >= 0.0 and at >= pr):
				i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
				st.n += 1
		if player.state == PlayerController.State.AIR:
			st.pitch = maxf(st.pitch, absf(float(player.tricks.total.pitch))), 300,
		func(): return st.n >= presses.size() and player.state == PlayerController.State.GROUND and _f > 10)
	check("Mortales: desde el suelo como mucho doble (%.2f vueltas)" % (st.pitch / TAU), st.pitch / TAU < 2.1 and st.pitch / TAU > 1.9, str(moves))
	# 2 · Mortal atrás con tirabuzón: no gira de pie al despegar; forma según tirabuzones
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var tw := {"early": 0.0, "mid": 0.0, "tuck": -1.0, "n": 0}
	await run(func(i, f):
		if f == 4:
			i.pattern = {"id": "full", "ok": true, "kind": "pattern", "side": 1}
		var tr: TrickSystem = player.tricks
		if player.state == PlayerController.State.AIR and tr.dir.pitch != 0 and tr.dir.twist != 0:
			var fp := absf(float(tr.total.pitch)) / (TAU * maxf(float(tr.goal.pitch), 1.0))
			if fp < 0.1:
				tw.early = maxf(tw.early, absf(tr.shown_twist()))
			elif fp > 0.35 and fp < 0.65:
				tw.mid = maxf(tw.mid, absf(tr.shown_twist()))
				tw.tuck = tr.tuck_amount
				tw.n = maxf(float(tr.goal.twist) * tr.twist_period, absf(tr.total.twist)) / TAU, 200,
		func(): return player.state == PlayerController.State.GROUND and _f > 30)
	check("Tirabuzón: no gira de pie al despegar (%.0f° antes del 10 %% del mortal)" % rad_to_deg(tw.early), tw.early < deg_to_rad(15.0), "")
	check("Tirabuzón: gira dentro del mortal (%.0f° a mitad)" % rad_to_deg(tw.mid), tw.mid > deg_to_rad(60.0), "")
	var want := 0.5 if tw.n <= 1.05 else (0.2 if tw.n >= 1.25 else -1.0)
	check("Tirabuzón: %.1f tirabuzón(es) → agrupado %.0f %%" % [tw.n, tw.tuck * 100.0], want < 0.0 or absf(tw.tuck - want) < 0.12, "esperado %.0f %%" % (want * 100.0))
	# 3 · Mortal adelante hacia una valla a 2 m: cae encima en equilibrio
	var fence := _slide_beam(0.0, Vector3(4.0, 0.06, 0.06), 1.0)
	await frames(2)
	await place(Vector3(-35, 0.1, 28.2), Vector3.FORWARD)
	moves.clear()
	var fs := {"on": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.6) if f < 30 else Vector2.ZERO
		i.jump_held = f >= 30 and f < 36          # con SALTO: se lanza a la valla
		if f == 30:
			i.pattern = {"id": "front", "ok": true, "kind": "pattern", "side": 1}
		fs.on = fs.on or (player.state == PlayerController.State.GROUND and not player.rail.is_empty() and player.global_position.y > 0.9), 200,
		func(): return fs.on and _f > 40)
	check("Mortal hacia una valla: cae encima en equilibrio", fs.on, "y %.2f estado %d %s" % [player.global_position.y, player.state, str(moves)])
	fence.queue_free()
	await frames(2)
	Settings.trick_controls = old

## Mortal hacia una valla con el joystick empujado: la pasa por encima y cae al otro lado
## (sin joystick cae encima, ver t_flip_rules). Mortal adelante y lateral, al trote y corriendo.
func t_flip_over_fence() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var cases: Array = [["front", 0.6, 28.4], ["side", 0.6, 28.4], ["front", 1.0, 29.5], ["side", 1.0, 29.5], ["side", 0.6, 27.6]]
	for k in cases.size():
		var cfg: Array = cases[k]
		var fence := _slide_beam(0.0, Vector3(4.0, 0.06, 0.06), 1.0)
		await frames(2)
		await place(Vector3(-35, 0.1, float(cfg[2])), Vector3.FORWARD)
		moves.clear()
		var st := {"crash": false, "maxy": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, float(cfg[1]))
			i.jump_held = f >= 24 and f < 30          # lanzarse a un obstáculo pide SALTO
			if f == 24:
				i.pattern = {"id": String(cfg[0]), "ok": true, "kind": "pattern", "side": 1}
			st.maxy = maxf(st.maxy, player.global_position.y)
			st.crash = st.crash or player.state == PlayerController.State.CRASH, 170,
			func(): return _f > 60 and player.state == PlayerController.State.GROUND and player.global_position.z < 25.0)
		var z := player.global_position.z
		check("Mortal %s hacia una valla con joystick (%.1f, a %.1f m): la pasa" % [cfg[0], cfg[1], float(cfg[2]) - 26.0],
			z < 25.4 and not st.crash and player.rail.is_empty(), "z %.2f crash %s %s" % [z, st.crash, str(moves)])
		fence.queue_free()
		await frames(2)
	Settings.trick_controls = old

## Rondada + mortales atrás: se agrupa enseguida al despegar (no sale abierto) y la 1.ª vuelta
## se hace subiendo. Desde una altura da para el triple: 1.ª subiendo, 2.ª en lo más alto y 3.ª
## en la caída.
func t_double_shape() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var plat := StaticBody3D.new()
	var pc := CollisionShape3D.new()
	var pb := BoxShape3D.new(); pb.size = Vector3(6.0, 3.0, 8.0)
	pc.shape = pb
	plat.add_child(pc)
	game.add_child(plat)
	plat.global_position = Vector3(-60, 1.5, 44)
	await frames(2)
	for cfg in [[Vector3(-35, 0.1, 40), 2], [Vector3(-60, 3.1, 42.6), 3]]:
		await place(cfg[0], Vector3.FORWARD)
		player._start_skill("roundoff", 1)
		moves.clear()
		var want_n: int = cfg[1]
		var st := {"n": 0, "air": 0, "tuck15": 0.0, "tapex": -1.0, "apex": -99.0, "t": [-1.0, -1.0, -1.0], "turns": 0.0}
		await run(func(i, f):
			var air := player.state == PlayerController.State.AIR
			i.jump_held = want_n == 3                 # desde la plataforma, con SALTO: se lanza al vacío
			if st.n == 0 and player.state == PlayerController.State.SKILL and player.skill.get("linked", false):
				i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}; st.n = 1
			elif st.n >= 1 and st.n < want_n and air:
				i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}; st.n += 1
			if air:
				st.air += 1
				var tt: float = st.air / 60.0
				if st.air == 9:
					st.tuck15 = player.tricks.tuck_amount
				var y := player.global_position.y
				if y > st.apex:
					st.apex = y; st.tapex = tt
				var turns := absf(float(player.tricks.total.pitch)) / TAU
				st.turns = maxf(st.turns, turns)
				for k in 3:
					if st.t[k] < 0.0 and turns >= k + 0.5:
						st.t[k] = tt, 360,
			func(): return st.n >= want_n and player.state in [PlayerController.State.GROUND, PlayerController.State.ROLL, PlayerController.State.CRASH] and _f > 60)
		var tag := "doble" if want_n == 2 else "triple desde 3 m"
		check("Rondada + %s: se agrupa enseguida (%.0f %% a 0,15 s)" % [tag, st.tuck15 * 100.0], st.tuck15 > 0.6, str(moves))
		check("Rondada + %s: 1.ª vuelta subiendo (cabeza abajo a %.2f s, lo más alto a %.2f s)" % [tag, st.t[0], st.tapex],
			st.t[0] > 0.0 and st.t[0] < st.tapex, "")
		if want_n == 3:
			check("Rondada + triple desde 3 m: 2.ª cerca de lo más alto (%.2f s) y 3.ª cayendo (%.2f s), %.2f vueltas, %s, cae a y=%.2f" % [st.t[1], st.t[2], st.turns, str(moves), player.global_position.y],
				st.turns > 2.9 and absf(st.t[1] - st.tapex) < 0.3 and st.t[2] > st.tapex + 0.15 and player.state != PlayerController.State.CRASH, "")
		else:
			check("Rondada + doble: completa las dos vueltas y cae (%.2f, %s)" % [st.turns, str(moves)],
				"Double Backflip" in moves and st.turns > 1.9 and player.state != PlayerController.State.CRASH, "")
		await run(func(i, f): pass, 20)
	plat.queue_free()
	await frames(2)
	Settings.trick_controls = old

## Agrupado del doble (rondada + doble atrás): piernas abiertas, rodillas a un palmo y medio del
## pecho (no lo tocan) y las manos agarrando las espinillas.
func t_knee_probe() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 0.1, 40), Vector3.FORWARD)
	player._start_skill("roundoff", 1)
	var st := {"n": 0, "kc": [], "hand": [], "gs": 0.0}
	await run(func(i, f):
		var air := player.state == PlayerController.State.AIR
		if st.n == 0 and player.state == PlayerController.State.SKILL and player.skill.get("linked", false):
			i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}; st.n = 1
		elif st.n == 1 and air:
			i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}; st.n = 2
		if air and player.tricks.tuck_amount > 0.9:
			var j: Dictionary = rig.joints
			var chest := (j.spine as Node3D).global_transform * Vector3(0, 0.32, 0)
			var kn := ((j.knee_l as Node3D).global_position + (j.knee_r as Node3D).global_position) * 0.5
			st.kc.append(kn.distance_to(chest))
			st.hand.append(maxf(rig.limb_end("hl").distance_to(rig.shin_grip("l")), rig.limb_end("hr").distance_to(rig.shin_grip("r"))))
			st.gs = maxf(st.gs, rig._grab_s), 300,
		func(): return st.n == 2 and _f > 40 and player.state == PlayerController.State.GROUND)
	var kc: Array = st.kc; var hd: Array = st.hand
	kc.sort(); hd.sort()
	check("Agrupado del doble: rodillas a un palmo y medio del pecho (%.2f m) y manos en las espinillas (%.3f m)" % [kc[kc.size() / 2], hd[hd.size() / 2]],
		kc.size() > 10 and kc[kc.size() / 2] > 0.22 and kc[kc.size() / 2] < 0.4 and hd[hd.size() / 2] < 0.05, "")
	Settings.trick_controls = old

func t_hang_no_clip() -> void:
	var rig: BodyRig = game.rig
	for xo in [0.0, 1.5]:
		await place(Vector3(xo, 0.1, -34.5), Vector3.FORWARD)
		var st := {"worst": INF, "part": "", "hand": INF, "frames": 0}
		await run(func(i, f):
			i.move = Vector2(0, 0.8) if player.state != PlayerController.State.HANG else Vector2.ZERO
			i.jump_pressed = f == 18
			i.jump_held = true
			if player.state == PlayerController.State.HANG and player.state_time > 0.35:
				st.frames += 1
				var n: Vector3 = player.hang.normal
				var wp: Vector3 = player.hang.wall_point
				var j: Dictionary = rig.joints
				var parts := {
					"cabeza": [(j.neck as Node3D).global_transform * Vector3(0, 0.14, 0), 0.12],
					"pecho": [(j.spine as Node3D).global_transform * Vector3(0, 0.32, 0), 0.15],
					"pelvis": [(j.pelvis as Node3D).global_position, 0.13],
					"rodilla_l": [(j.knee_l as Node3D).global_position, 0.07],
					"rodilla_r": [(j.knee_r as Node3D).global_position, 0.07],
					"pie_l": [rig.limb_end("fl") - n * 0.12, 0.04],
					"pie_r": [rig.limb_end("fr") - n * 0.12, 0.04],
				}
				for k in parts:
					var gap: float = (parts[k][0] - wp).dot(n) - float(parts[k][1])
					if gap < st.worst:
						st.worst = gap; st.part = k
				for c in ["hl", "hr"]:
					st.hand = minf(st.hand, absf(rig.limb_end(c).y - (float(player.hang.top_y) + BodyRig.HAND_R)))
			, 120, func(): return st.frames >= 30)
		check("Colgado (x=%.1f): ninguna parte del cuerpo dentro del muro" % xo, st.frames >= 30 and st.worst > -0.005, "peor %s %.3f m (%d fot.)" % [st.part, st.worst, st.frames])
		check("Colgado (x=%.1f): manos sobre el borde (< 4 cm)" % xo, st.hand < 0.04, "%.3f" % st.hand)


## Subirse a algo corto sin pasarse del borde (Kong Up y salto encima de una caja de 1,2 m de
## fondo: se queda arriba al soltar el joystick) y saltar un obstáculo con un mortal pedido (no sale
## el vault automático).
func t_stick_and_flip_over() -> void:
	var made := []
	var mk := func(pos: Vector3, size: Vector3) -> void:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = size
		col.shape = bs
		body.add_child(col)
		body.position = pos
		game.add_child(body)
		made.append(body)
	var old_auto := Settings.parkour_auto
	var old_mode := Settings.trick_controls
	# Caja de 1,2 m de alto y 1,2 m de fondo; cara delantera a 7 m de la salida
	mk.call(Vector3(-35, 0.6, 37.4), Vector3(3, 1.2, 1.2))
	await frames(2)
	for case in [["KONG UP", "kong_up", true]]:
		Settings.parkour_auto = case[2]
		await place(Vector3(-35, 0.1, 45), Vector3.FORWARD)
		player.camera_yaw = 0.0
		var st := {"sent": false, "top": false, "release": -1}
		await run(func(i, f):
			var z := player.global_position.z
			if st.release < 0:
				i.move = Vector2(0, 1); i.sprint = true
			if String(case[1]) != "" and not st.sent and z < 40.6:
				i.pattern = {"id": case[1], "ok": true, "kind": "parkour", "side": 1, "name": case[0]}
				i.jump_pressed = true
				st.sent = true
			elif String(case[1]) == "" and not st.sent and z < 41.0:
				i.jump_pressed = true; i.jump_held = true
				st.sent = true
			if st.sent and player.state == PlayerController.State.GROUND and player.global_position.y > 1.0 and st.release < 0:
				st.release = f                  # ya encima: suelta el joystick
			, 400, func(): return st.release >= 0 and _f > st.release + 70)
		var p := player.global_position
		check("%s a una caja de 1,2 m de fondo: se queda encima, sin pasarse del borde (y %.2f, z %.2f, %s)" % [case[0], p.y, p.z, str(moves)],
			p.y > 1.1 and p.z > 36.8 and p.z < 38.0, "")
	# Mortal pedido delante de un muro de 1 m: lo salta con el mortal (sin vault automático)
	Settings.parkour_auto = true
	Settings.trick_controls = 0
	mk.call(Vector3(-28, 0.5, 39.8), Vector3(3, 1.0, 0.35))
	await frames(2)
	await place(Vector3(-28, 0.1, 46), Vector3.FORWARD)
	player.camera_yaw = 0.0
	var fs := {"f0": -1}
	await run(func(i, f):
		if fs.f0 < 0:
			i.move = Vector2(0, 1); i.sprint = true
			if player.global_position.z < 43.2:
				fs.f0 = f
				i.jump_pressed = true
				i.flick = Vector2(0, 1)
		elif f < fs.f0 + 24:
			i.tuck = f > fs.f0 + 3
			i.jump_held = true, 300,
		func(): return fs.f0 >= 0 and _f > fs.f0 + 20 and player.state == PlayerController.State.GROUND and landings.size() > 0)
	var vaulted := false
	for m in moves:
		vaulted = vaulted or String(m).contains("Vault") or String(m).contains("Kong")
	check("Mortal adelante delante de un muro de 1 m: lo salta con el mortal, sin vault (%s, z %.1f)" % [str(moves), player.global_position.z],
		not vaulted and moves.size() > 0 and player.global_position.z < 39.4 and landings[-1].quality != "crash", str(landings.map(func(l): return l.quality)))
	Settings.parkour_auto = old_auto
	Settings.trick_controls = old_mode
	for b in made:
		b.queue_free()
	await frames(2)

## DIVE (tirarse de cabeza): plancha horizontal que llega lejos. Sin nada delante cae rodando;
## hacia un muro lejano apoya las manos (kong, o el vault pedido); con el morado gira sobre el eje
## largo (Vortex Kong); hacia una barra alta se agarra y desde ahí se suelta hacia delante (lache).
func t_dive() -> void:
	var made := []
	var mk := func(pos: Vector3, size: Vector3) -> void:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = size
		col.shape = bs
		body.add_child(col)
		body.position = pos
		game.add_child(body)
		made.append(body)
	# 1 · Zona abierta: plancha y rueda
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var st := {"sent": false, "pitch": 0.0, "top": -INF, "y0": player.global_position.y, "z0": player.global_position.z, "state": "",
		"up_pitch": 0.0, "air_dist": 0.0, "air_t": 0.0, "roll0": -1.0}
	await run(func(i, f):
		if not st.sent:
			i.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
			st.sent = true
		if player.state == PlayerController.State.AIR:
			st.pitch = maxf(st.pitch, player.dive_pitch)
			st.top = maxf(st.top, player.global_position.y - st.y0)
			st.air_dist = st.z0 - player.global_position.z
			st.air_t = player.tricks.air_time
			if player.velocity.y > 1.5:
				st.up_pitch = player.dive_pitch
		if player.state == PlayerController.State.ROLL and st.roll0 < 0.0:
			st.roll0 = player.roll_pitch0, 200,
		func(): return st.sent and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.3)
	var dz: float = st.z0 - player.global_position.z
	check("DIVE: sube en un arco pequeño (%.2f m, no un salto alto) y llega lejos (%.1f m)" % [st.top, dz],
		st.pitch > 1.4 and st.top > 0.55 and st.top < 1.0 and dz > 3.0, "")
	check("DIVE sin nada delante: cae rodando, sin caída (%s)" % str(moves), "Dive" in moves and "Dive Roll" in moves and bails.is_empty(), "%s %s" % [moves, bails])
	check("DIVE en arco: subiendo lleva el pecho por delante (%.0f°), sin planear (%.2f s en el aire); la voltereta empieza con las manos abajo (%.0f°)" % [rad_to_deg(st.up_pitch), st.air_t, rad_to_deg(st.roll0)],
		st.up_pitch > 0.95 and st.up_pitch < PI * 0.5 + 0.05 and st.air_t < 1.3 and st.roll0 > 1.2, "")
	# Muro lejano (1,1 m de alto, 0,6 de fondo) a ~4 m
	mk.call(Vector3(-35, 0.55, 30.4), Vector3(3, 1.1, 0.6))
	# Barra alta (2,25 m) en otro carril
	mk.call(Vector3(-29, 2.25, 30.6), Vector3(3, 0.06, 0.06))
	await frames(2)
	for c in [["", 0.0, "Dive Kong"], ["", 1.0, "Vortex Kong"], ["speed", 0.0, "Dive Speed Vault"]]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var s2 := {"sent": 0}
		await run(func(i, f):
			i.move = Vector2(0, 0.6)
			if s2.sent == 0 and player.global_position.z < 33.4:     # ~2,7 m antes del muro
				i.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
				s2.sent = 1
			elif s2.sent == 1 and player.state == PlayerController.State.AIR:
				if c[0] != "":
					i.pattern = {"id": c[0], "ok": true, "kind": "parkour", "side": 1, "name": c[0]}
				s2.sent = 2
			if c[1] != 0.0 and player.state == PlayerController.State.AIR and player.tricks.air_time < 0.42:
				i.twist = c[1]
				i.twist_held = true, 240,
			func(): return s2.sent == 2 and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.3)
		check("DIVE hacia un muro lejano%s = %s (%s)" % ["" if c[0] == "" and c[1] == 0.0 else (" + GIRO" if c[1] != 0.0 else " + PASAVALLAS"), c[2], str(moves)],
			c[2] in moves and bails.is_empty(), "%s %s" % [moves, bails])
	# SALTO → DIVE en el aire → KONG (botón) al llegar al muro
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var s5 := {"step": 0, "dive_air": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.6)
		if s5.step == 0 and player.global_position.z < 32.9:
			i.jump_pressed = true
			s5.step = 1
		elif s5.step == 1 and player.state == PlayerController.State.AIR and player.state_time > 0.1:
			i.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
			s5.step = 2
		elif s5.step == 2 and player.air_kind == "dive":
			s5.dive_air = true
			i.pattern = {"id": "kong", "ok": true, "kind": "parkour", "side": 1, "name": "KONG"}
			s5.step = 3, 240,
		func(): return s5.step == 3 and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.3)
	check("SALTO y DIVE en el aire y KONG al llegar al muro = Dive Kong (%s)" % str(moves),
		s5.dive_air and "Dive" in moves and "Dive Kong" in moves and bails.is_empty(), "%s %s" % [moves, bails])
	# SALTO normal y KONG en el aire (sin dive) también apoya las manos en el muro
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var s6 := {"step": 0}
	await run(func(i, f):
		i.move = Vector2(0, 0.6)
		if s6.step == 0 and player.global_position.z < 32.4:
			i.jump_pressed = true
			s6.step = 1
		elif s6.step == 1 and player.state == PlayerController.State.AIR and player.state_time > 0.08:
			i.pattern = {"id": "kong", "ok": true, "kind": "parkour", "side": 1, "name": "KONG"}
			s6.step = 2, 240,
		func(): return s6.step == 2 and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.3)
	check("SALTO y KONG en el aire hacia el muro = kong (%s)" % str(moves),
		moves.any(func(m): return String(m).contains("Kong")) and bails.is_empty(), "%s %s" % [moves, bails])
	# Barra alta: se agarra y se suelta hacia delante
	await place(Vector3(-29, 0.1, 35), Vector3.FORWARD)
	var s3 := {"sent": false, "hang": false, "lache": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.6)
		if not s3.sent and player.global_position.z < 33.2:
			i.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
			s3.sent = true
		if player.state == PlayerController.State.HANG:
			s3.hang = true
			if player.state_time > 0.5:
				i.jump_pressed = true
		if s3.hang and player.state == PlayerController.State.AIR:
			s3.lache = true, 300,
		func(): return s3.lache and player.state == PlayerController.State.GROUND and player.state_time > 0.3)
	check("DIVE hacia una barra alta: se agarra (Dive Catch) y se suelta hacia delante (Lache) (%s)" % str(moves),
		s3.hang and "Dive Catch" in moves and "Lache" in moves, str(moves))
	for b in made:
		b.queue_free()
	await frames(2)
	# Trampolines de 3 m y 6 m: DIVE = entrada al agua de cabeza, vertical (con GIRO, con tirabuzones)
	var wres := {"r": {}}
	var on_w := func(r: Dictionary) -> void: wres.r = r
	player.entered_water.connect(on_w)
	for c in [[Vector3(22, 3.1, 9.0), 0.0, "Dive Entry"], [Vector3(17, 6.1, 9.0), 0.0, "Dive Entry"], [Vector3(17, 6.1, 9.0), 1.0, "Twisting Dive Entry"]]:
		await place(c[0], Vector3.BACK)
		wres.r = {}
		var s4 := {"sent": false}
		await run(func(i, f):
			i.move = Vector2(0, 0.35) if player.global_position.z < 10.9 and not s4.sent else Vector2.ZERO
			if not s4.sent and player.global_position.z >= 10.9:     # en la punta del trampolín
				i.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
				s4.sent = true
			if c[1] != 0.0 and player.state == PlayerController.State.AIR and player.tricks.air_time < 0.45:
				i.twist = c[1]; i.twist_held = true, 300,
			func(): return not wres.r.is_empty())
		var r: Dictionary = wres.r
		check("DIVE desde %.0f m%s: entra al agua de cabeza y vertical = %s (%s, %.0f° %s)" % [c[0].y - 0.1, " + GIRO" if c[1] != 0.0 else "", c[2], r.get("quality", "-"), float(r.get("error", -1)), str(moves)],
			r.get("head_first", false) and r.get("quality", "") in ["perfect", "clean"] and moves.any(func(m): return String(m).ends_with(c[2])), str(r))
	player.entered_water.disconnect(on_w)


# ---------------------------------------------------------------- sin atravesar objetos

## Ninguna parte del cuerpo entra en obstáculos, paredes ni suelo durante los movimientos: piernas
## con su grosor (5,5 cm bajo el hueso), cadera, pecho, cabeza y codos; un pie solo cuenta si entra
## de verdad (no si apoya). Se mira la pose tal y como se dibuja (después del rig).
var _clip_check := Callable()
var _clip_ground := {}

func _process(_dt: float) -> void:
	if _clip_check.is_valid():
		_clip_check.call()

func _clip_inside(p: Vector3, skip_ground: bool) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.exclude = [player.get_rid()]
	q.position = p
	for h in player.get_world_3d().direct_space_state.intersect_point(q, 8):
		if skip_ground and _clip_ground.has("%s_%d" % [str(h.rid), int(h.shape)]):
			continue
		return true
	return false

func _clip_parts(rig: BodyRig) -> Array:
	var J: Dictionary = rig.joints
	var out := []
	for sd in ["l", "r"]:
		var hp := (J["hip_" + sd] as Node3D).global_position
		var kn: Node3D = J["knee_" + sd]
		var kp := kn.global_position
		var foot: Vector3 = kn.global_transform * Vector3(0, -BodyRig.LEG_L2, 0)
		for pt in [["muslo", hp.lerp(kp, 0.5)], ["rodilla", kp], ["espinilla", kp.lerp(foot, 0.5)]]:
			out.append([String(pt[0]) + "_" + sd, (pt[1] as Vector3) + Vector3(0, -0.055, 0), false])
		out.append(["pie_" + sd, foot, true])
		out.append(["codo_" + sd, (J["elbow_" + sd] as Node3D).global_position, false])
	out.append(["pelvis", (J.pelvis as Node3D).global_position, false])
	var nk: Node3D = J.neck
	out.append(["pecho", nk.global_position.lerp((J.spine as Node3D).global_position, 0.5), false])
	out.append(["cabeza", nk.global_transform * Vector3(0, 0.12, 0), false])
	return out

func t_no_clipping() -> void:
	process_priority = 100000
	var rig: BodyRig = null
	for c in player.find_children("*", "", true, false):
		if c is BodyRig:
			rig = c
	var cases := [
		["kong", Vector3(0, 0.1, -8), 1.0, true, {"id": "kong"}, func(): return player.global_position.z <= -11.0],
		["doble kong", Vector3(0, 0.1, -8), 1.0, true, {"id": "double_kong"}, func(): return player.global_position.z <= -11.0],
		["kong up", Vector3(0, 0.1, -8), 1.0, true, {"id": "kong_up"}, func(): return player.global_position.z <= -11.0],
		["kash", Vector3(0, 0.1, -8), 1.0, true, {"id": "kash"}, func(): return player.global_position.z <= -11.0],
		["pasavallas", Vector3(0, 0.1, 2), 0.8, false, {"id": "speed"}, func(): return player.global_position.z <= -4.0],
		["turn vault", Vector3(0, 0.1, -8), 1.0, true, {"id": "turn"}, func(): return player.global_position.z <= -11.0],
		["reverso", Vector3(0, 0.1, 2), 0.8, false, {"id": "reverse"}, func(): return player.global_position.z <= -4.0],
		["palm flip", Vector3(0, 0.1, -34.5), 0.8, false, {"id": "palm", "loops": 1}, func(): return player.global_position.z <= -34.0],
		["wall flip", Vector3(0, 0.1, -34.5), 0.8, false, {"id": "wall_flip"}, func(): return player.global_position.z <= -34.0],
		["rodar", Vector3(-35, 0.1, 35), 1.0, true, {"id": "roll"}, func(): return _f > 30],
		["dive", Vector3(-35, 0.1, 35), 0.6, false, {"id": "dive"}, func(): return _f > 3],
	]
	for cs in cases:
		await place(cs[1], Vector3.FORWARD)
		_clip_ground.clear()
		var rq := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.5, player.global_position - Vector3.UP * 0.5)
		rq.exclude = [player.get_rid()]
		var gh := player.get_world_3d().direct_space_state.intersect_ray(rq)
		if not gh.is_empty():
			_clip_ground["%s_%d" % [str(gh.rid), int(gh.shape)]] = true
		var st := {"p": false, "hits": {}, "n": 0}
		var trig: Callable = cs[5]
		_clip_check = func():
			if not st.p:
				return
			st.n += 1
			for part in _clip_parts(rig):
				var nm: String = part[0]
				var pt: Vector3 = part[1]
				var bad := false
				if player.subida.act and nm.substr(0, 4) in ["pie_", "espi", "rodi"]:
					continue                      # subiendo un pie y luego el otro las piernas las pone la malla (se miden en t_sube_pies)
				if part[2] and player.state == PlayerController.State.GROUND and rig.human and rig.human.skeleton:
					# en el suelo los pies los pone la malla (zancada): se mide el que se ve, con menos margen
					var sk: Skeleton3D = rig.human.skeleton
					for hu in ["ball_", "foot_"]:
						var ph: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(hu + nm.right(1))).origin
						bad = bad or _clip_inside(ph + Vector3(0, 0.02 if hu == "ball_" else -0.03, 0), true)
				elif part[2]:
					bad = _clip_inside(pt + Vector3(0, -0.0275, 0), true) and _clip_inside(pt + Vector3(0, 0.05, 0), true)
				else:
					bad = _clip_inside(pt, false)
				if bad:
					st.hits[nm] = int(st.hits.get(nm, 0)) + 1
		await run(func(i, f):
			i.move = Vector2(0, cs[2]); i.sprint = cs[3]
			if not st.p and trig.call():
				i.pattern = cs[4]
				st.p = true, 260,
			func(): return st.p and _f > 150)
		_clip_check = Callable()
		check("Sin atravesar objetos: %s (%s, %d fotogramas revisados)" % [cs[0], str(moves), st.n],
			st.hits.values().all(func(c): return c <= 1) and st.n > 30 and not moves.is_empty(), str(st.hits))


## Botón de mortal en mitad de otro mortal (con o sin tirabuzón): se agrupa y suma la vuelta; el
## tirabuzón se clava. Y el tiempo algo más lento mientras se gira con el joystick morado.
func t_air_flip_button() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	# Desde el suelo (poca altura): se agrupa y termina limpia la vuelta en curso, cae de pie.
	# Desde el trampolín de 3 m (altura de sobra): se agrupa y suma la vuelta.
	for cs in [[true, false], [false, false], [true, true], [false, true]]:
		var with_twist: bool = cs[0]
		var high: bool = cs[1]
		if high:
			await place(Vector3(26.6, 10.1, 10.6), Vector3.BACK)      # plataforma de 10 m
		else:
			await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		var st := {"step": 0, "tuck": 0.0, "goal0": 0, "goal1": 0, "tw_rate": 99.0}
		await run(func(i, f):
			if high and st.step == 0:
				i.move = Vector2(0, 0.6)
			if st.step == 0 and f > 3 and (not high or (player.state == PlayerController.State.AIR and player.global_position.y < 9.9)):
				# Con altura: el mortal empieza ya cayendo desde el borde del trampolín
				i.pattern = {"id": ("back" if high else "chutada") if with_twist else "back", "ok": true, "kind": "pattern", "side": 1}
				st.step = 1
			elif st.step == 1 and player.state == PlayerController.State.AIR and player.tricks.air_time > (0.06 if (high or with_twist) else 0.3):
				# (sin altura y sin tirabuzón se pulsa ya en el aire: justo al despegar sería un doble)
				if with_twist and player.tricks.air_time < 0.24:
					i.twist = 1.0; i.twist_held = true
				else:
					st.goal0 = int(player.tricks.goal.get("pitch", 1))
					i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
					st.step = 2
			elif st.step == 2 and player.state == PlayerController.State.AIR:
				st.goal1 = maxi(st.goal1, int(player.tricks.goal.get("pitch", 1)))
				st.tuck = maxf(st.tuck, player.tricks.tuck_amount)
				if player.tricks.air_time > 0.4:
					st.tw_rate = minf(st.tw_rate, absf(float(player.tricks.rate.twist))), 260,
			func(): return st.step == 2 and player.state in [PlayerController.State.GROUND, PlayerController.State.SWIM] and _f > 20)
		var nm := " mortal con tirabuzón" if with_twist else " backflip"
		if high:
			check("Botón BACKFLIP en mitad de un%s con altura: se agrupa (%.2f) y suma la vuelta (%d -> %d)%s" % [nm, st.tuck, st.goal0, st.goal1, " y el tirabuzón se clava" if with_twist else ""],
				st.tuck > 0.8 and st.goal1 > st.goal0 and (not with_twist or st.tw_rate < 0.5), str(moves))
		else:
			var q: String = landings[-1].quality if not landings.is_empty() else "-"
			check("Botón BACKFLIP en mitad de un%s sin altura: se agrupa (%.2f) y cae de pie (%s) sin forzar otra vuelta" % [nm, st.tuck, q],
				st.tuck > 0.8 and q in ["perfect", "clean", "sloppy"] and st.goal1 == st.goal0, str(moves))
	Settings.trick_controls = old
	# Tiempo más lento mientras se gira con el morado (y vuelve a la normalidad al soltar)
	Settings.twist_slowmo = true
	await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
	var ts := {"step": 0, "min": 1.0, "after": 0.0}
	await run(func(i, f):
		if ts.step == 0 and f > 3:
			i.jump_pressed = true
			ts.step = 1
		elif ts.step == 1 and player.state == PlayerController.State.AIR:
			if player.tricks.air_time < 0.35:
				i.twist = 1.0; i.twist_held = true
				ts.min = minf(ts.min, Engine.time_scale)
			else:
				ts.step = 2
		elif ts.step == 2:
			ts.after = Engine.time_scale, 240,
		func(): return ts.step == 2 and player.state == PlayerController.State.GROUND and _f > 30)
	await frames(30)
	Settings.twist_slowmo = false
	var after_land := Engine.time_scale
	Engine.time_scale = 1.0
	check("Girando con el morado el tiempo va más lento (%.2f) y vuelve a la normalidad (%.2f)" % [ts.min, after_land],
		ts.min < 0.8 and after_land > 0.98, "")


## Dobles, triples y cuádruples a base de pulsar el botón de mortal: desde el suelo sale el doble
## (despegue de doble); con altura (trampolín de 6 m, plataforma de 10 m) triples y cuádruples.
func t_multi_flips() -> void:
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	var cases := [
		["back", 2, "suelo", Vector3(-35, 0.1, 30), Vector3.FORWARD, 0.0, [-1.0, 0.0], "Double Backflip"],
		["front", 2, "suelo", Vector3(-35, 0.1, 30), Vector3.FORWARD, 0.0, [-1.0, 0.0], "Double Front"],
		["back", 3, "trampolín de 6 m", Vector3(17, 6.1, 11.4), Vector3.FORWARD, -0.6, [-1.0, 0.0, 0.05], "Triple Backflip"],
		["back", 3, "plataforma de 10 m", Vector3(26.6, 10.1, 11.2), Vector3.FORWARD, -0.6, [-1.0, 0.0, 0.05], "Triple Backflip"],
		["back", 4, "plataforma de 10 m", Vector3(26.6, 10.1, 11.2), Vector3.FORWARD, -0.6, [-1.0, 0.0, 0.05, 0.1], "Quadruple Backflip"],
		["front", 4, "plataforma de 10 m", Vector3(26.6, 10.1, 10.2), Vector3.BACK, 0.6, [-1.0, 0.0, 0.05, 0.1], "Quadruple Front"],
	]
	for cs in cases:
		await place(cs[3], cs[4])
		var presses: Array = cs[6]
		var st := {"n": 0, "pitch": 0.0}
		await run(func(i, f):
			i.move = Vector2(0, cs[5])
			if st.n < presses.size() and f > 3:
				var at := player.tricks.air_time if player.state == PlayerController.State.AIR else -1.0
				var p: float = presses[st.n]
				if (p < 0.0 and st.n == 0) or (p >= 0.0 and at >= p):
					i.pattern = {"id": cs[0], "ok": true, "kind": "pattern", "side": 1}
					st.n += 1
			if player.state == PlayerController.State.AIR:
				st.pitch = maxf(st.pitch, absf(float(player.tricks.total.pitch))), 400,
			func(): return st.n >= presses.size() and player.state in [PlayerController.State.GROUND, PlayerController.State.SWIM, PlayerController.State.CRASH] and _f > 10)
		var turns: float = st.pitch / TAU
		var ok_land: bool = player.state == PlayerController.State.SWIM or (not landings.is_empty() and landings[-1].quality in ["perfect", "clean"])
		check("%s x%d desde %s: %.2f vueltas = %s (%s)" % [String(cs[0]).to_upper(), cs[1], cs[2], turns, cs[7], str(moves)],
			turns > float(cs[1]) - 0.05 and cs[7] in moves and ok_land, str(landings.map(func(l): return l.quality)))
	Settings.trick_controls = old


# ------------------------------------------------------------------ competitivo (CUP SYSTEM)

func t_competitive() -> void:
	player.camera_yaw = 0.0                 # los pilotos de abajo dan el movimiento en coordenadas del mundo
	Settings.rotation_assist = 2
	Cups.PATH = SafeFile.path("competitive_test.cfg")
	Cups._defaults()
	# 1 · Copas: dificultad, rival más fuerte, protección de novato
	var w_e := Cups.delta_for("win", 0, 500, 500)
	var w_h := Cups.delta_for("win", 2, 500, 500)
	var w_strong := Cups.delta_for("win", 1, 500, 700)
	var w_weak := Cups.delta_for("win", 1, 500, 300)
	var l_new := Cups.delta_for("loss", 1, 50, 50)
	var l_mid := Cups.delta_for("loss", 1, 500, 500)
	check("Copas: más en juego en DIFÍCIL que en FÁCIL (%+d / %+d)" % [w_h, w_e], w_h > w_e and w_e > 0, "")
	check("Copas: ganar a un rival con más copas da más (%+d vs %+d)" % [w_strong, w_weak], w_strong > w_weak, "")
	check("Copas: derrota resta y el novato pierde menos (%d / %d)" % [l_new, l_mid], l_mid < l_new and l_new < 0, "")
	# 2 · Validación de resultados
	var bad := Cups.validate({"mode": "race", "tier": 0, "result": "win", "duration": 2.0, "my_score": 1.0})
	var good := Cups.validate({"mode": "flip", "tier": 1, "result": "win", "duration": 60.0, "my_score": 20.0, "opp_score": 15.0})
	check("Copas: rechaza un tiempo de carrera imposible y acepta uno válido (%s)" % bad, bad != "" and good == "", good)
	Cups.cups = 500
	Cups.best_cups = 500
	var r := Cups.apply_result({"mode": "flip", "tier": 1, "result": "win", "duration": 60.0, "my_score": 20.0, "opp_score": 15.0, "opp_cups": 500, "opp_name": "X"})
	check("Copas: victoria aplicada (%d → %d), historial y estadísticas" % [r.before, r.after],
		r.valid and r.after > r.before and Cups.wins("flip") == 1 and Cups.history.size() == 1, str(r))
	var before := Cups.cups
	var ab := Cups.apply_abandon({"mode": "race", "tier": 1, "opp_cups": 500, "opp_name": "Y"})
	check("Copas: abandonar = derrota con más castigo (%+d)" % int(ab.delta), Cups.cups < before and int(ab.delta) < Cups.delta_for("loss", 1, before, 500), str(ab))
	# 3 · Archivo editado a mano: se detecta y vuelve al último estado válido
	var valid_cups := Cups.cups
	Cups.save()
	var cfg := ConfigFile.new()
	cfg.load(Cups.PATH)
	var d: Dictionary = cfg.get_value("cups", "data")
	d["cups"] = 99999
	cfg.set_value("cups", "data", d)
	cfg.save(Cups.PATH)
	Cups.load_data()
	check("Copas: edición del archivo detectada (copas %d, no 99999)" % Cups.cups, Cups.tamper_detected and Cups.cups == valid_cups, "")
	Cups.tamper_detected = false
	# 4 · Temporada nueva: reinicio suave y premio
	Cups.cups = 1300
	Cups.season_best = 1300
	var s0 := Cups.season
	Cups.check_season(CompData.season_end(s0) + 100.0)
	check("Temporada: nueva temporada (%d → %d), copas 1300 → %d y premio" % [s0, Cups.season, Cups.cups],
		Cups.season == s0 + 1 and Cups.cups == 900 and not Cups.season_log.is_empty(), "")
	# 5 · Ligas
	check("Ligas: 0 Bronce I · 650 Oro I · 3200 Leyenda", CompData.league_name(0) == "BRONCE I" and CompData.league_name(650) == "ORO I" and CompData.league_name(3500) == "LEYENDA", "")
	# 6 · Juez del Flip Challenge
	var trick := {"name": "Backflip", "difficulty": 1.0, "flips": 1}
	var sand: Dictionary = CompData.SURFACES[0]
	var asph: Dictionary = CompData.SURFACES[2]
	var tg := Vector3.ZERO
	var perf := CompJudge.flip_score({"quality": "perfect", "error": 3.0, "trick": trick}, asph, Vector3(0.2, 0, 0), tg)
	var slop_a := CompJudge.flip_score({"quality": "sloppy", "error": 30.0, "trick": trick}, asph, Vector3(0.2, 0, 0), tg)
	var slop_s := CompJudge.flip_score({"quality": "sloppy", "error": 30.0, "trick": trick}, sand, Vector3(0.2, 0, 0), tg)
	var crash_a := CompJudge.flip_score({"quality": "crash", "error": 80.0, "trick": trick}, asph, Vector3(0.2, 0, 0), tg)
	var crash_s := CompJudge.flip_score({"quality": "crash", "error": 80.0, "trick": trick}, sand, Vector3(0.2, 0, 0), tg)
	var far := CompJudge.flip_score({"quality": "perfect", "error": 3.0, "trick": trick}, asph, Vector3(5, 0, 0), tg)
	var dbl := CompJudge.flip_score({"quality": "perfect", "error": 3.0, "trick": {"name": "Double Backflip", "difficulty": 2.8, "flips": 2}}, asph, Vector3(0.2, 0, 0), tg)
	check("Juez flip: perfecto %.1f > forzado (asfalto %.1f < playa %.1f) > caída (asfalto %.1f < playa %.1f)" % [perf.score, slop_a.score, slop_s.score, crash_a.score, crash_s.score],
		perf.score > slop_s.score and slop_s.score > slop_a.score and crash_a.score < crash_s.score and crash_a.score < 0.0, "")
	check("Juez flip: precisión (%.1f lejos de la diana < %.1f) y dificultad (doble %.1f)" % [far.score, perf.score, dbl.score],
		far.score < perf.score and dbl.score > perf.score, "")
	# 7 · Juez freestyle: repetir vale menos, caer resta
	var fj := CompJudge.Freestyle.new()
	var pts := []
	for k in 4:
		pts.append(fj.on_land({"quality": "perfect", "trick": trick}, k * 5.0))
	var other := fj.on_land({"quality": "perfect", "trick": {"name": "Frontflip", "difficulty": 1.0, "flips": 1}}, 30.0)
	var fall := fj.on_land({"quality": "crash", "trick": trick}, 40.0)
	check("Juez freestyle: repetir puntúa cada vez menos %s, truco nuevo %d, caída %d" % [str(pts), other, fall],
		pts[0] > pts[1] and pts[1] > pts[2] and pts[2] > pts[3] and other > pts[1] and fall < 0, "")
	# 8 · Flip Challenge real: el jugador salta de su torre con un mortal atrás y puntúa
	Cups._defaults()
	var opp := {"name": "BOT", "cups": 0, "skill": 0.6, "seed": 11}
	game.start_comp("flip", 1, opp)
	var m = game.mode
	var st := {"air": false}
	await run(func(i, f):
		if m.phase != "play" or m.round_t < 0.3:
			return
		i.move = Vector2(0, -0.75)
		if not st.air and player.state == PlayerController.State.AIR:
			i.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
			st.air = true, 900,
		func(): return not m.mine.is_empty())
	var mine: Dictionary = m.mine
	check("Flip Challenge: tu salto desde la torre puntúa (%s · %s · %.1f, a %.1f m de la diana)" % [mine.get("name", "-"), mine.get("quality", "-"), float(mine.get("score", 0)), float(mine.get("dist", 99))],
		float(mine.get("score", 0.0)) > 3.0 and str(mine.get("quality")) in ["perfect", "clean"], str(mine))
	await run(func(_i, _f): pass, 4000, func(): return m.finished)
	check("Flip Challenge: 3 rondas, resultado %s (%.1f – %.1f) y copas aplicadas (%d)" % [m.result, m.my_score, m.opp_score, Cups.cups],
		m.finished and m.my_rounds.size() == 3 and m.opp_rounds.size() == 3 and Cups.history.size() == 1, "")
	# 9 · Race: atajar no vale (llegar a la meta sin pasar los checkpoints no termina)
	game.start_comp("race", 0, opp)
	m = game.mode
	await run(func(_i, _f): pass, 400, func(): return m.phase == "play")
	var fin: Vector3 = m.gates[-1]
	game.place_player_at(fin + Vector3.UP * 0.1, Vector3.LEFT)
	await frames(30)
	check("Race: llegar a la meta saltándose checkpoints no cuenta (CP %d)" % m.my_next, m.my_time <= 0.0 and m.my_next == 0, "")
	# ... y recorriéndolo entero, sí: el jugador sigue el circuito y termina con su tiempo real
	game.place_player_at(m.circuit.start[0], m.circuit.dir)
	var path: Array = m.circuit.path
	var pi := {"i": 0}
	await run(func(i, f):
		if pi.i >= path.size():
			return
		var to: Vector3 = path[pi.i] - player.global_position
		to.y = 0.0
		if to.length() < 2.2:
			pi.i += 1
			return
		var dir := to.normalized()
		i.move = RivalAthlete.world_to_stick(dir)
		i.sprint = true
		if player.state == PlayerController.State.GROUND and player.speed() > 2.5:
			var h := RivalAthlete.obstacle_ahead(player, dir)
			if h > 0.0 and h < 1.35:
				i.vault_pressed = true
				i.jump_pressed = true
				i.jump_held = true, 5000,
		func(): return m.my_time > 0.0 or m.finished)
	check("Race: circuito completo en orden, tiempo real %s (rival %s) → %s" % [CompModes.Race.fmt(m.my_time), CompModes.Race.fmt(m.opp_time), m.result],
		m.my_time > 10.0 and m.my_next == m.gates.size() and m.finished, "CP %d/%d" % [m.my_next, m.gates.size()])
	# 10 · Freestyle Battle: dura 60 s y el rival puntúa con el mismo juez
	game.start_comp("freestyle", 1, opp)
	m = game.mode
	await run(func(_i, _f): pass, 4500, func(): return m.finished)
	check("Freestyle Battle: 60 s exactos (%.1f) y el rival puntúa con trucos variados (%d pts, %d distintos)" % [m.elapsed, m.judge_opp.score, m.judge_opp.variety()],
		m.finished and absf(m.elapsed - 60.0) < 0.2 and m.judge_opp.score > 0 and m.judge_opp.variety() >= 3, "")
	# 11 · Desconexión del rival al principio: no cuenta; abandonar tú: derrota
	var c0 := Cups.cups
	game.start_comp("freestyle", 1, opp)
	m = game.mode
	await run(func(_i, _f): pass, 400, func(): return m.phase == "play")
	m.opponent_disconnected()
	check("Desconexión temprana del rival: sin resultado y sin cambiar copas", m.result == "no_contest" and Cups.cups == c0 and Cups.pending.is_empty(), m.result)
	Cups.cups = 300
	game.start_comp("race", 1, opp)
	await frames(10)
	game.show_menu()
	check("Salir a mitad de partida = derrota por abandono (300 → %d)" % Cups.cups, Cups.cups < 300 and bool(Cups.history[0].get("abandon", false)), "")
	# 12 · Rival online: la pose que se envía (todas las articulaciones) se reproduce igual al otro lado
	game.start_comp("freestyle", 1, opp)
	m = game.mode
	await frames(20)
	var pose := Online.pack_pose(player, game.rig)
	var bytes := JSON.stringify({"pose": pose}).length()
	var enviada := {}                        # lo que se envió (el atleta propio sigue respirando después)
	for a in game.rig.joints:
		enviada[a] = (game.rig.joints[a] as Node3D).quaternion
	m.rival.set_remote()
	m.rival.push_pose(pose)
	m.rival.push_pose(pose)
	await get_tree().process_frame
	await get_tree().process_frame
	var dp: float = m.rival.player.global_position.distance_to(player.global_position)
	var dq := 0.0
	for a in enviada:
		dq = maxf(dq, ((m.rival.rig.joints[a] as Node3D).quaternion as Quaternion).angle_to(enviada[a]))
	check("Online: la pose del rival llega completa y se reproduce (%.3f m, %.3f rad, %d bytes por envío)" % [dp, dq, bytes],
		dp < 0.01 and dq < 0.01 and bytes < 2500, "")
	game.show_menu()
	# Pantallas de la interfaz competitiva
	var ui: CompUI = game.ui.comp
	ui.open_hub()
	await frames(3)
	check("Interfaz competitiva: pantalla principal con 3 modos y 3 dificultades", ui.hub.visible and ui.hub.cards.size() == 3 and ui.hub.tier_btns.size() == 9, "")
	ui.close_hub()
	game.start_mode("freerun")
	game.router.scripted = _drive
	DirAccess.remove_absolute(Cups.PATH)


## Cuerpo elástico: al aterrizar el tronco se comprime y rebota (muelle poco amortiguado), los
## brazos caen y se abren, y todo vuelve a reposo (no se queda descolocado)
func t_elastic_body() -> void:
	var rig: BodyRig = game.rig
	await place(Vector3(-35, 2.2, 30), Vector3.FORWARD)
	var mn := 0.0
	var mx := 0.0
	var arm := 0.0
	var landed := false
	for f in 150:
		await get_tree().physics_frame
		await get_tree().process_frame
		if player.state == PlayerController.State.GROUND:
			landed = true
		if landed:
			var sp: Vector3 = rig._sec.get("spine", Vector3.ZERO)
			mn = minf(mn, sp.x)
			mx = maxf(mx, sp.x)
			arm = maxf(arm, absf((rig._sec.get("shoulder_l", Vector3.ZERO) as Vector3).z))
	await frames(90)
	var rest: Vector3 = rig._sec.get("spine", Vector3.ZERO)
	check("Cuerpo elástico: al caer el tronco se comprime (%.2f), rebota (%.2f) y los brazos reaccionan (%.2f)" % [mn, mx, arm],
		landed and mn < -0.04 and mx > 0.005 and arm > 0.03, "")
	check("Cuerpo elástico: vuelve a reposo (tronco %.3f)" % rest.x, absf(rest.x) < 0.02, "")


## Parkour automático: SALTO al llegar a cada obstáculo saca siempre su movimiento según la
## forma, la altura y el fondo (sin botones). Recorre los obstáculos del mapa uno a uno.
func t_parkour_auto() -> void:
	Settings.parkour_auto = true
	var gc: Vector3 = LevelBuilder.GYM_C
	var ang := Vector3(0.574, 0, -0.819)
	# [obstáculo, inicio, dirección, sprint, dónde pulsar SALTO (distancia recorrida), movimiento esperado]
	# a tope solo salen los dos pasos que conservan la carrera: pasavallas y, desde la cintura (0,9 m), reverso
	var cases := [
		["muro estrecho 0,9 m", Vector3(0, 0.1, 2), Vector3.FORWARD, false, 6.85, "Speed Vault"],
		["caja 1 × 1,3 m", Vector3(0, 0.1, -8), Vector3.FORWARD, true, 4.9, "Reverse Vault"],
		["muro bajo 0,46 m", Vector3(0, 0.1, -16), Vector3.FORWARD, false, 3.0, "Speed Vault"],
		["barandilla 1,05 m", Vector3(0, 0.1, -22), Vector3.FORWARD, false, 3.5, "Reverse Vault"],
		["barandilla 1,05 m, pulsando ya encima", Vector3(0, 0.1, -22), Vector3.FORWARD, false, 3.9, "Reverse Vault"],
		["barandilla 0,65 m", Vector3(22, 0.1, -38), Vector3.FORWARD, false, 5.0, "Speed Vault"],
		["caja 1,1 × 1 m", Vector3(22, 0.1, -45.5), Vector3.FORWARD, false, 3.4, "Reverse Vault"],
		["caja 1 × 1,6 m", Vector3(22, 0.1, -52), Vector3.FORWARD, false, 3.0, "Reverse Vault"],
		["barandilla 0,85 m", Vector3(22, 0.1, -58.5), Vector3.FORWARD, false, 3.1, "Speed Vault"],
		["barandilla en diagonal", Vector3(19.6, 0.1, -40.6), ang, false, 3.4, "Speed Vault"],
		["caja 1 × 2 m", gc + Vector3(-12, 0.1, -3.0), Vector3.FORWARD, false, 3.3, "Reverse Vault"],
		["valla en el borde de una plataforma", gc + Vector3(4, 1.7, -1.5), Vector3.FORWARD, false, 3.6, "Turn Vault"],
		["muro 1,3 m para subir", Vector3(28.5, 0.1, -46.3), Vector3.FORWARD, false, 2.9, "Climb Up"],
		["barra a 1,9 m (baja para colgarse: pasa por debajo)", gc + Vector3(16, 0.1, 3.0), Vector3.BACK, false, 5.0, "Bar Swing"],
	]
	for cs in cases:
		await place(cs[1], cs[2])
		moves.clear()
		var st := {"p": false, "start": cs[1]}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = cs[3]
			var gone: float = Vector2(player.global_position.x - st.start.x, player.global_position.z - st.start.z).length()
			if not st.p and gone >= float(cs[4]):
				i.jump_pressed = true
				st.p = true, 260,
			func(): return st.p and _f > 30 and player.reverso_t <= 0.0 and player.state == PlayerController.State.GROUND and player.state_time > 0.15)
		check("Parkour automático: %s → %s" % [cs[0], cs[5]], cs[5] in moves, str(moves))
	# SALTO MANTENIDO (como lo manda el táctil: sin toque) = Kong, Double Kong o Kong Up según el fondo
	for cs in [["caja 1 × 1,3 m", Vector3(0, 0.1, -8), "Kong Vault"], ["caja 1 × 2 m", gc + Vector3(-12, 0.1, -3.0), "Double Kong"],
			["muro 1,3 m para subir", Vector3(28.5, 0.1, -46.3), "Kong Up"]]:
		await place(cs[1], Vector3.FORWARD)
		moves.clear()
		var kh := {"v": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0); i.sprint = true
			kh.v = kh.v or player.state == PlayerController.State.VAULT
			i.kong_hold = f > 12 and not kh.v, 260,
			func(): return kh.v and player.state == PlayerController.State.GROUND and player.state_time > 0.15)
		check("SALTO mantenido corriendo: %s → %s" % [cs[0], cs[2]], cs[2] in moves, str(moves))
	# Dos escalones seguidos (0,6 y 1,2 m): se sube al primero, no lo atraviesa hasta meterse en el segundo
	var esc := []
	for e in [[Vector3(3, 0.6, 2), Vector3(-35, 0.3, 20)], [Vector3(3, 1.2, 2), Vector3(-35, 0.6, 18)]]:
		var eb := StaticBody3D.new(); var ec := CollisionShape3D.new(); var ex := BoxShape3D.new()
		ex.size = e[0]; ec.shape = ex; eb.add_child(ec); game.add_child(eb); eb.global_position = e[1]; esc.append(eb)
	for modo in ["tocado", "mantenido"]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		moves.clear()
		var es := {"p": false}
		await run(func(i, f):
			i.move = Vector2(0, 1.0 if player.global_position.z > 20.6 else 0.0); i.sprint = true
			i.kong_hold = modo == "mantenido" and not es.p and player.global_position.z < 23.0
			i.jump_pressed = modo == "tocado" and not es.p and player.global_position.z < 21.9
			es.p = es.p or i.jump_pressed or player.state == PlayerController.State.VAULT, 260,
			func(): return es.p and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.2)
		check("Escalones seguidos, SALTO %s: queda de pie encima (y=%.2f)" % [modo, player.global_position.y],
			player.state == PlayerController.State.GROUND and player.global_position.y > 0.5, str(moves))
	for e in esc:
		e.queue_free()
	# Según la velocidad, el mismo obstáculo saca otro movimiento
	var by_speed := []
	for sp in [0.6, 1.0]:
		await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
		moves.clear()
		var sv := {"p": false}
		await run(func(i, f):
			i.move = Vector2(0, sp); i.sprint = sp > 0.9
			if not sv.p and player.global_position.z <= (-12.9 if sp > 0.9 else -12.6):
				i.jump_pressed = true
				sv.p = true, 320,
			func(): return sv.p and _f > 30 and player.state == PlayerController.State.GROUND and player.state_time > 0.15)
		by_speed.append(moves[0] if not moves.is_empty() else "-")
	check("Parkour automático: la misma caja despacio y a sprint no saca el mismo movimiento", by_speed[0] != by_speed[1] and not "-" in by_speed, str(by_speed))
	# Kong → backflip: sale del propio kong, sin que el juego lo eleve
	await place(Vector3(0, 0.1, -8), Vector3.FORWARD)
	moves.clear(); landings.clear()
	var kb := {"kong": 0.0, "flip": 0.0, "asked": false, "vy": 0.0, "dvy": 0.0, "hk": 0.0, "hf": 0.0, "salto": 0.0, "h": -1.0, "v0": 0.0}
	await run(func(i, f):
		# Cuerpo VISIBLE (los pies no enseñan si el cuerpo pega un salto en el aire)
		var hy: float = game.rig.masa().y        # el cuerpo entero: la cadera sola sube y baja al girar alrededor de él
		if kb.asked and kb.h > 0.0:
			kb.salto = maxf(kb.salto, hy - float(kb.h))
			if player.state == PlayerController.State.AIR and kb.v0 == 0.0:
				kb.hk = float(kb.h)               # cadera al soltar las manos y velocidad real del empuje
				kb.v0 = maxf(player.velocity.y, 0.01)
			kb.hf = maxf(kb.hf, hy)
		kb.h = hy
		i.move = Vector2(0, 1.0); i.sprint = true
		var in_v: bool = player.state == PlayerController.State.VAULT
		i.kong_hold = f > 12 and not in_v and not kb.asked
		if in_v:
			kb.kong = maxf(kb.kong, player.global_position.y)
			if not kb.asked and player.vault_progress() > 0.35:
				kb.asked = true
				i.flip_press = -2
		elif kb.asked and player.state == PlayerController.State.AIR:
			kb.flip = maxf(kb.flip, player.global_position.y)
			kb.dvy = maxf(kb.dvy, player.velocity.y - kb.vy)
			i.flip_held = absf(player.tricks.total_pitch) < 4.5
		kb.vy = player.velocity.y, 260,
		func(): return kb.asked and player.state == PlayerController.State.GROUND)
	check("Kong → backflip: misma altura e inercia del kong, solo un empujoncito de manos (kong %.2f m · mortal %.2f m)" % [kb.kong, kb.flip],
		kb.asked and kb.flip > 0.0 and kb.flip < kb.kong + 0.3 and moves.size() >= 2, "%s %s" % [moves, kb])
	# Empujado hacia arriba (foto de referencia): sube lo que da ese empuje, v²/2g, y no más
	var balistica: float = kb.v0 * kb.v0 / (2.0 * player._air_gravity_base())
	check("Kong → backflip: el cuerpo no se eleva solo (centro del cuerpo: al soltar %.2f m, arriba %.2f m; el empuje da %.2f m; mayor subida por fotograma %.0f mm)" % [kb.hk, kb.hf, balistica, kb.salto * 1000.0],
		kb.v0 > 0.0 and kb.hf < kb.hk + balistica + 0.12 and kb.salto < 0.09, str(kb))
	Settings.parkour_auto = false

## Animaciones de Mixamo: cargan, se usan en su movimiento y caen bien (mortal adelante en su
## variación de Mixamo, chutada, salto corriendo con variaciones, voltereta y zambullida)
func t_mixamo_clips() -> void:
	var rig: BodyRig = game.rig
	check("Mixamo: clips cargados (chutada, mortal adelante, voltereta, zambullida, pasavallas, giro, 2 saltos corriendo, reposo, frenada)",
		rig.mocap.has("chutada") and rig.mocap.has("front") and rig.roll_clip != null and rig.dive_clip != null and rig.run_jump_clips.size() == 2 and rig.speed_vault_clip != null and rig.butterfly_clip != null and rig.idle_clips.size() == 4 and rig.stop_clips.size() == 2, "")
	rig.front_mixamo_chance = 1.0
	var keep_style := Settings.flip_anim_style
	Settings.flip_anim_style = 1                  # estilo capturado (Mixamo)
	for c in [["front", "Frontflip"], ["chutada", "Chutada"]]:
		await place(Vector3(-35, 0.1, 30), Vector3.FORWARD)
		player.camera_yaw = 0.0
		var used := {"m": false}
		await run(func(i, f):
			if f == 2:
				i.pattern = {"id": c[0], "ok": true, "kind": "pattern", "side": 1}
			used.m = used.m or rig.mocap_active == c[0], 200,
			func(): return _f > 10 and player.state == PlayerController.State.GROUND)
		var q: String = landings[-1].quality if not landings.is_empty() else "-"
		check("Mixamo: %s con su animación y recepción limpia (%s)" % [c[1], q], used.m and q in ["perfect", "clean"] and c[1] in moves, str(moves))
	# Patada 360 con el giro capturado (estilo capturado)
	await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
	var usedk := {"m": false}
	await run(func(i, f):
		i.jump_pressed = f == 0 or f == 9
		i.jump_held = f < 2 or (f >= 9 and f < 11)
		usedk.m = usedk.m or rig.mocap_active == "kick", 120,
		func(): return _f > 12 and player.state == PlayerController.State.GROUND)
	var qk: String = landings[-1].quality if not landings.is_empty() else "-"
	check("Mixamo: 360 Kick con el giro capturado y recepción limpia (%s)" % qk, usedk.m and qk in ["perfect", "clean"] and "360 Kick" in moves, str(moves))
	rig.front_mixamo_chance = 0.5
	Settings.flip_anim_style = keep_style
	# Pasavallas con la captura (mano de apoyo, brazo libre fuera) y supera el muro
	var usedv := {"m": false}
	await place(Vector3(0, 0.1, 2), Vector3.FORWARD)
	var stv := {"pressed": false}
	await run(func(i, f):
		i.move = Vector2(0, 0.8)
		i.jump_pressed = not stv.pressed and player.global_position.z <= -4.85
		stv.pressed = stv.pressed or i.jump_pressed
		usedv.m = usedv.m or rig.vault_mocap, 200,
		func(): return stv.pressed and _f > 16 and player.state == PlayerController.State.GROUND)
	check("Mixamo: el pasavallas usa su captura y supera el muro", usedv.m and "Speed Vault" in moves and player.global_position.z < -6.5, "%s z %.2f" % [moves, player.global_position.z])

## Recorridos profesionales: el personaje real completa cada uno (todos los tramos, la meta, los
## movimientos previstos y sin caídas) con la botonera de serie, mediante tests/course_bot.gd.
func t_courses() -> void:
	var built: Array = game.level_info.get("courses", [])
	check("Recorridos construidos", built.size() == Courses.all().size(), "%d/%d" % [built.size(), Courses.all().size()])
	var cl: Array = game.level_info.get("course_clashes", [])
	check("Recorridos: ninguno choca con edificios, rocas, árboles ni agua (%d choques)" % cl.size(), cl.is_empty(), str(cl.slice(0, 6)))
	# los recorridos se cronometran en juego libre (t_modes deja el modo challenge y la cámara parada)
	game.start_mode("freerun")
	game.camera.set_process(true)
	await frames(5)
	for c in Courses.all():
		if int(c.get("leg", 0)) > 0:
			continue                      # los tramos siguientes se recorren desde el primero
		var bot := CourseBot.new(self)
		var r: Dictionary = await bot.run_course(c.id)
		check("Recorrido %s (%s) completo" % [c.id, c.get("circuit_name", c.name)], r.finished and r.missing.is_empty() and not r.crash,
			"meta=%s tramos=%d guion=%d/%d z=%.1f faltan=%s mov=%s\n   final: %s" % [r.finished, r.gates, r.steps_done, r.steps, r.reached_z, r.missing, r.moves, " | ".join(PackedStringArray(r.trace.slice(-14)))])
		if c.has("circuit") and r.finished:
			# Circuito por tramos: un solo cronómetro de la salida a la meta final, con puntos de
			# acrobacias, y REINICIAR (menú de pausa) vuelve a la salida del primer tramo
			var tr: CourseTracker = game.course_tracker
			var lr: Dictionary = tr.last_result
			check("Circuito %s: un solo tiempo de salida a meta (%.1f s) y puntos de acrobacias (%d)" % [c.circuit_name, float(lr.get("time", 0.0)), int(lr.get("points", 0))],
				String(lr.get("id", "")) == String(c.circuit) and float(lr.get("time", 0.0)) > 15.0 and int(lr.get("points", 0)) > 0, str(lr))
			var ok_r := tr.restart()
			await frames(5)
			var to_start := player.global_position.distance_to(Courses.to_world(c, Vector3(0, 0, 4.0)))
			check("Circuito %s: REINICIAR vuelve a la salida (%.1f m)" % [c.circuit_name, to_start], ok_r and to_start < 2.0, "")

## GENERADOR PROCEDURAL DE CIRCUITOS: 600 circuitos (6 entornos × 4 dificultades × 25 semillas)
## pasan el validador físico y las métricas de flujo; misma semilla = mismo circuito; firmas
## distintas; y el personaje real (bot) completa una muestra de entornos y dificultades.
## Diseñador de niveles: cada sección justificada, perfiles por modo distintos, el crítico
## rediseña planes flojos y los elementos opcionales pasan la física y no invaden el carril.
func t_level_designer() -> void:
	var no_why := 0
	var bad_spot := 0
	var rejected := 0
	var spots := 0
	var low := 0
	var n := 0
	var fam := {}
	for mode in ["carrera", "freestyle", "historia", "duelo", "agua"]:
		fam[mode] = {"flip": 0, "kong": 0, "total": 0}
		for s in 30:
			var g := ProceduralCourseGenerator.generate(4100 + s, {"env": "mixto", "diff": 2, "modules": 8, "mode": mode})
			n += 1
			var dz: Dictionary = g.report.design
			if dz.mode != mode:
				no_why += 1
			if dz.rationale.size() != g.report.plan.size():
				no_why += 1
			for r in dz.rationale:
				if String(r.funcion) == "" or (r.por_que as Array).is_empty():
					no_why += 1
			rejected += (dz.rejected as Array).size()
			if float(dz.score) < 0.8:
				low += 1
			for sp in g.def.spots:
				spots += 1
			for pc in g.def.pieces:
				if String(pc.get("id", "")).ends_with("opcional") or String(pc.get("id", "")) == "Bloque de truco":
					var bx: Vector3 = pc.base
					var sz: Vector3 = pc.size
					if bx.x + sz.x * 0.5 > -2.2:
						bad_spot += 1
			for id in g.report.plan:
				var gr := String(ProceduralCourseGenerator.MODULES[id].group)
				fam[mode].total += 1
				if gr in ["flip", "tricks", "wall_trick", "chain"]:
					fam[mode].flip += 1
				if gr in ["kong", "kongup", "precision", "vault"]:
					fam[mode].kong += 1
	check("Diseñador: %d circuitos con función, movimiento y motivo en cada sección" % n, no_why == 0, str(no_why))
	check("Diseñador: puntuación del crítico ≥ 0,8 en todos (%d por debajo)" % low, low == 0, "")
	check("Diseñador: el crítico rechaza y rediseña planes (%d rediseños)" % rejected, rejected > 0, "")
	check("Diseñador: elementos opcionales fuera del carril (%d colocados)" % spots, bad_spot == 0, str(bad_spot))
	var fr_flip: float = float(fam.freestyle.flip) / fam.freestyle.total
	var ca_flip: float = float(fam.carrera.flip) / fam.carrera.total
	var ca_flow: float = float(fam.carrera.kong) / fam.carrera.total
	var fr_flow: float = float(fam.freestyle.kong) / fam.freestyle.total
	check("Diseñador: freestyle tiene más acrobacia (%.0f%%) que carrera (%.0f%%), y carrera más flujo (%.0f%% vs %.0f%%)" % [fr_flip * 100, ca_flip * 100, ca_flow * 100, fr_flow * 100],
		fr_flip > ca_flip and ca_flow > fr_flow, "")
	var a := ProceduralCourseGenerator.generate(4321, {"env": "mixto", "diff": 2, "mode": "carrera"})
	check("Diseñador: carrera no pone elementos opcionales (no frenan)", a.def.spots.is_empty(), str(a.def.spots))


func t_procgen() -> void:
	var fails := []
	var sigs := {}
	var worst := 0.0
	var means := 0.0
	var n := 0
	for env in ProceduralCourseGenerator.ENVS:
		for d in 4:
			for s in 25:
				var g := ProceduralCourseGenerator.generate(500 + s, {"env": env, "diff": d, "modules": 8})
				n += 1
				sigs[g.report.signature] = true
				worst = maxf(worst, float(g.report.metrics.max_gap))
				means += float(g.report.metrics.mean_gap)
				if not g.ok:
					fails.append([env, d, s, g.report.failed])
	means /= n
	check("Generador: %d circuitos válidos (físicas y flujo)" % n, fails.is_empty(), str(fails.slice(0, 4)))
	check("Generador: hueco medio entre interacciones %.2f s (ideal 0,5-1,5) y máximo %.2f s (≤ 3)" % [means, worst],
		means >= 0.5 and means <= 1.5 and worst <= ProceduralCourseGenerator.GAP_MAX, "")
	check("Generador: variedad (%d firmas distintas de %d)" % [sigs.size(), n], sigs.size() >= n * 0.9, "")
	var a := ProceduralCourseGenerator.generate(77, {"env": "industrial", "diff": 2})
	var b := ProceduralCourseGenerator.generate(77, {"env": "industrial", "diff": 2})
	var c2 := ProceduralCourseGenerator.generate(78, {"env": "industrial", "diff": 2})
	check("Generador: misma semilla = mismo circuito; otra semilla = otro", str(a.def.pieces) == str(b.def.pieces) and str(a.def.pieces) != str(c2.def.pieces), "")
	var allowed := true
	for e in ProceduralCourseGenerator.ENVS:
		for d in 4:
			var g := ProceduralCourseGenerator.generate(900 + d, {"env": e, "diff": d})
			for id in g.report.plan:
				var m: Dictionary = ProceduralCourseGenerator.MODULES[id]
				allowed = allowed and int(m.diff) <= d and (m.envs.is_empty() or e in m.envs)
	check("Generador: solo secciones de su entorno y dificultad", allowed, "")
	var sea_last := true
	for e in ProceduralCourseGenerator.ENVS:
		for d in 4:
			var g := ProceduralCourseGenerator.generate(950 + d, {"env": e, "diff": d})
			var plan: Array = g.report.plan
			var want: bool = e in ProceduralCourseGenerator.SEA_ENVS
			sea_last = sea_last and (plan[-1] == "sea") == want and plan.count("sea") == (1 if want else 0) and bool(g.def.get("water", false)) == want
	var chains_ok := true
	for d in 4:
		for sd in 40:
			var g := ProceduralCourseGenerator.generate(1200 + sd, {"env": "gym", "diff": d})
			if "chain" in g.report.plan:
				var ch: Array = g.report.checks.filter(func(x): return String(x.check).begins_with("chain."))
				chains_ok = chains_ok and ch.size() >= 2 and ParkourPhysics.all_ok(ch)
	check("Generador: combinaciones de suelo con técnicas habilitadas y enlaces válidos (ChainSystem)", chains_ok, "")
	check("Generador: playa y costa acaban saltando al mar desde un muelle (y solo ellas)", sea_last, "")
	# Resistencia: cada dificultad, con la longitud del menú, se termina con la resistencia que pide
	var st_ok := true
	var st_why := ""
	var st_worst := [0.0, 0.0, 0.0, 0.0]
	for e in ProceduralCourseGenerator.ENVS:
		for d in 4:
			for sd in 10:
				var g := ProceduralCourseGenerator.generate(1500 + sd, {"env": e, "diff": d, "modules": KitMenu.GEN_MODULES[d]})
				var mx: float = Progression.course_stamina(d).x
				st_worst[d] = maxf(st_worst[d], float(g.report.metrics.stamina_need) / mx)
				if not g.ok or float(g.report.metrics.stamina_need) > mx * 0.9:
					st_ok = false; st_why += "%s d%d s%d %s; " % [e, d, sd, str(g.report.failed)]
	check("Generador: se acaba sin agotarse con la resistencia de cada dificultad (peor %d/%d/%d/%d %%)" % [
		roundi(st_worst[0] * 100), roundi(st_worst[1] * 100), roundi(st_worst[2] * 100), roundi(st_worst[3] * 100)], st_ok, st_why.left(300))
	# El personaje real recorre circuitos generados (urbano, gimnasio, costa, experto con doble)
	game.start_mode("freerun")
	game.camera.set_process(true)
	await frames(5)
	var built_n: int = game.level_info.courses.size()
	for cs in [[12, "urbano", 1], [14, "gym", 1], [15, "costa", 1], [21, "playa", 0], [25, "playa", 3], [31, "mixto", 3, ["f_double"]],
			[47, "gym", 1, ["chain"]], [61, "gym", 3, ["chain"]], [71, "arena", 1], [73, "arena", 3]]:
		var opts := {"env": cs[1], "diff": cs[2], "modules": 7}
		var g := ProcCourseHost.spawn(game, cs[0], opts)
		if cs.size() > 3:
			# busca una semilla cuyo plan incluya la sección pedida (doble mortal, combinación)
			var sd: int = cs[0]
			while not (String(cs[3][0]) in g.report.plan) and sd < cs[0] + 60:
				sd += 1
				g = ProcCourseHost.spawn(game, sd, opts)
		await frames(3)
		var bot := CourseBot.new(self)
		var r: Dictionary = await bot.run_course(g.def.id, 4200)
		check("Circuito generado %s %s (%s) completo" % [cs[1], ProceduralCourseGenerator.DIFF_NAMES[cs[2]], ", ".join(g.report.plan)],
			g.ok and r.finished and r.missing.is_empty() and not r.crash and (r.water or not g.def.get("water", false)),
			"meta=%s guion=%d/%d z=%.1f faltan=%s mov=%s" % [r.finished, r.steps_done, r.steps, r.reached_z, r.missing, r.moves])
	# Rutas altas (alternativas): el personaje real se desvía, sube al bloque, salta de precisión al
	# segundo, vuelve al carril y termina el circuito.
	# Las 4 primeras semillas (de 10 en adelante) que el diseñador decide con ruta alta; además la
	# ruta alta tiene que salir en una parte razonable de los circuitos.
	var alt_seeds: Array = []
	var alt_n := 0
	for sd in range(10, 90):
		var o := {"env": ["urbano", "industrial", "gym"][sd % 3], "diff": 1 + sd % 3, "modules": 7}
		if int(ProceduralCourseGenerator.generate(sd, o).def.get("branches", 0)) > 0:
			alt_n += 1
			if alt_seeds.size() < 4:
				alt_seeds.append(sd)
	check("Generador: rutas altas en %d de 80 circuitos" % alt_n, alt_n >= 16, "")
	for sd in alt_seeds:
		var opts := {"env": ["urbano", "industrial", "gym"][sd % 3], "diff": 1 + sd % 3, "modules": 7}
		var g := ProcCourseHost.spawn(game, sd, opts)
		var c: Dictionary = Courses.by_id(g.def.id)
		if c.get("alt_routes", []).is_empty():
			check("Generador: ruta alta en semilla %d" % sd, false, "sin ruta alta")
			continue
		c.bot = CourseBot.with_alt_route(c.bot, c.alt_routes[0])
		var bl: Array = c.pieces.filter(func(p): return String(p.id).begins_with("Ruta alta"))
		var on := {"b1": false, "b2": false, "stop": false}
		var mon := func():
			while not on.stop:
				var l := Courses.to_local(c, player.global_position)
				for k in 2:
					var bk: Dictionary = bl[k]
					if absf(l.x - bk.base.x) < 1.0 and l.y > 0.9 and absf(l.z - bk.base.z) < bk.size.z * 0.5:
						on["b%d" % (k + 1)] = true
				await get_tree().physics_frame
		mon.call()
		var r: Dictionary = await CourseBot.new(self).run_course(g.def.id)
		on.stop = true
		check("Generador: ruta alta %s (%s): sube, precisión al segundo bloque y meta" % [g.report.env, ", ".join(g.report.plan)],
			on.b1 and on.b2 and r.finished and not r.crash, "b1=%s b2=%s meta=%s faltan=%s" % [on.b1, on.b2, r.finished, r.missing])
	# Arena costera: la arquitectura fija rodea el carril sin invadirlo (ni el carril ni su vuelo)
	var ga := ProcCourseHost.spawn(game, 4321, {"env": "arena", "diff": 2, "modules": 10})
	var cdef: Dictionary = ga.def
	var bad := []
	for sa: AABB in ArenaBuilder.last_solids:
		for k in 8:
			var l := Courses.to_local(cdef, sa.get_endpoint(k))
			if sa.end.y > 0.05 and absf(l.x) < ArenaBuilder.LANE_CLEAR - 0.01 and l.z < 4.0 and l.z > -float(cdef.length) - 2.0:
				bad.append(sa)
				break
	check("Arena costera: %d volúmenes alrededor, ninguno dentro del carril; muro, torre y ciudad construidos" % ArenaBuilder.last_solids.size(),
		ga.ok and bad.is_empty() and ArenaBuilder.last_solids.size() > 40 and bool(cdef.get("arena", false)), str(bad.slice(0, 3)))
	await frames(3)
	var floor_y := []
	var sp := game.get_viewport().world_3d.direct_space_state
	for zz in [-10.0, -60.0]:
		for xx in [-12.0, 10.0]:
			var w := Courses.to_world(cdef, Vector3(xx, 3.0, zz))
			var q := PhysicsRayQueryParameters3D.create(w, w + Vector3.DOWN * 6.0)
			var hit := sp.intersect_ray(q)
			floor_y.append(hit.position.y if hit else -99.0)
	check("Arena costera: la cubierta a los lados del carril es suelo firme", floor_y.all(func(y): return y > -0.5), str(floor_y))
	# Arena FREERUN fija: se construye, tiene suelo y el pasillo del suelo hasta la META está libre
	var gf := ProcCourseHost.spawn_fixed(game)
	var fdef: Dictionary = gf.def
	await frames(3)
	var sp2 := game.get_viewport().world_3d.direct_space_state
	var blocked := []
	var holes := []
	var path := [Vector3(0, 0, 0), Vector3(9.2, 0, -1.0), Vector3(9.2, 0, -31.0)]
	for i in path.size() - 1:
		for k in 12:
			var l: Vector3 = path[i].lerp(path[i + 1], k / 11.0)
			var top := Courses.to_world(fdef, l + Vector3(0, 2.2, 0))
			var hit := sp2.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 4.0))
			if not hit or hit.position.y > Courses.to_world(fdef, l).y + 0.15 or hit.position.y < Courses.to_world(fdef, l).y - 0.3:
				(holes if not hit or hit.position.y < Courses.to_world(fdef, l).y else blocked).append(l)
	check("Arena FREERUN fija: %d volúmenes; pasillo de suelo libre y firme de la salida a la META" % ArenaBuilder.last_solids.size(),
		gf.ok and ArenaBuilder.last_solids.size() > 60 and blocked.is_empty() and holes.is_empty(), "bloq=%s huecos=%s" % [blocked.slice(0, 3), holes.slice(0, 3)])
	ProcCourseHost.clear(game)
	await frames(2)
	check("Generador: al quitarlo, la lista de recorridos vuelve a la de serie", game.level_info.courses.size() == built_n and Courses.generated.is_empty(),
		"%d vs %d" % [game.level_info.courses.size(), built_n])

## Rendijas: por toda la ciudad y los distritos se buscan puntos con suelo donde cabe el atleta
## pero el hueco entre paredes es estrecho (< 1,3 m); en cada zona el atleta real tiene que poder
## salir andando o saltando en alguna de 8 direcciones (nunca queda atrapado).
func t_slots() -> void:
	var space := game.get_viewport().world_3d.direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = PlayerController.CAPSULE_RADIUS
	cap.height = PlayerController.CAPSULE_HEIGHT
	var cand := []
	var areas := [Rect2(-180, -200, 330, 430)]
	for k in ["origins", "neon", "skyline", "academy", "meeting"]:
		areas.append(WorldLayout.placed_rect(k))
	var t0 := Time.get_ticks_msec()
	for ar: Rect2 in areas:
		var x := ar.position.x
		while x < ar.end.x:
			var z := ar.position.y
			while z < ar.end.y:
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -3, z))
				var r := space.intersect_ray(q)
				if not r.is_empty() and r.normal.y > 0.9 and r.position.y > -0.3:
					var fy: float = r.position.y
					var free := []
					for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
						var best := 3.0
						for hy in [0.4, 1.3]:
							var o := Vector3(x, fy + hy, z)
							var rq := PhysicsRayQueryParameters3D.create(o, o + d * 3.0)
							var rr := space.intersect_ray(rq)
							if not rr.is_empty():
								best = minf(best, o.distance_to(rr.position))
						free.append(best)
					var wx: float = free[0] + free[1]
					var wz: float = free[2] + free[3]
					if (wx < 1.3 and wz > 1.0) or (wz < 1.3 and wx > 1.0) or (wx < 1.3 and wz < 1.3):
						var sq := PhysicsShapeQueryParameters3D.new()
						sq.shape = cap
						sq.transform = Transform3D(Basis(), Vector3(x, fy + cap.height * 0.5 + 0.03, z))
						if space.intersect_shape(sq, 1).is_empty():
							cand.append(Vector3(x, fy, z))
				z += 0.5
			x += 0.5
	# agrupar a 3 m
	var clusters := []
	for c: Vector3 in cand:
		var hit := false
		for cl in clusters:
			if (cl.p as Vector3).distance_to(c) < 3.0:
				cl.n += 1
				hit = true
				break
		if not hit:
			clusters.append({"p": c, "n": 1})
	var stuck := []
	var dirs := []
	for a in 8:
		dirs.append(Vector3(cos(TAU * a / 8.0), 0, sin(TAU * a / 8.0)))
	for cl in clusters:
		var p: Vector3 = cl.p
		var escaped := false
		for d: Vector3 in dirs:
			await place(p + Vector3(0, 0.05, 0), d)
			_f = 0
			_script = func(i, f):
				var y := player.camera_yaw
				i.move = Vector2(d.dot(Vector3(cos(y), 0, -sin(y))), d.dot(Vector3(-sin(y), 0, -cos(y))))
				i.jump_pressed = f == 20 or f == 50
				i.jump_held = f > 18 and f < 40
			var dd := 0.0
			for _k in 80:                     # a 2 m del hueco ya está fuera: no hace falta esperar más
				await get_tree().physics_frame
				dd = Vector2(player.global_position.x - p.x, player.global_position.z - p.z).length()
				if dd > 2.0:
					break
			_script = Callable()
			if dd > 2.0 or player.global_position.y > p.y + 1.0:
				escaped = true
				break
		if not escaped:
			stuck.append("(%.1f, %.1f, %.1f) x%d" % [p.x, p.y, p.z, cl.n])
	check("Rendijas: ningún hueco estrecho atrapa al atleta (%d zonas estrechas probadas)" % clusters.size(),
		stuck.is_empty() and clusters.size() > 50, str(stuck.slice(0, 8)))
	print("  (rendijas: %d s)" % ((Time.get_ticks_msec() - t0) / 1000))

## Cámara en un hueco estrecho (pasillo de 1,2 m con pared detrás): no se mete en la cabeza del
## atleta, sube por encima y el atleta se sigue viendo.
func t_camera_narrow() -> void:
	var made := []
	var mk := func(pos: Vector3, size: Vector3) -> void:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = size
		col.shape = bs
		body.add_child(col)
		body.position = pos
		game.add_child(body)
		made.append(body)
	var c := Vector3(-35, 0, 40)
	mk.call(c + Vector3(-0.75, 2.0, 0), Vector3(0.3, 4.0, 8.0))
	mk.call(c + Vector3(0.75, 2.0, 0), Vector3(0.3, 4.0, 8.0))
	mk.call(c + Vector3(0, 2.0, 1.35), Vector3(1.8, 4.0, 0.3))
	await frames(2)
	await place(c + Vector3(0, 0.1, 0), Vector3.FORWARD)
	game.camera.set_process(true)
	game.camera.snap()
	await run(func(i, f): pass, 90)
	var cam: Camera3D = game.camera.cam
	var head := player.global_position + Vector3.UP * 1.55
	var d := cam.global_position.distance_to(head)
	var up := cam.global_position.y - head.y
	check("Cámara en un pasillo estrecho con pared detrás: lejos de la cabeza (%.2f m), por encima (+%.2f m) y el atleta visible" % [d, up],
		d > 0.9 and up > 0.3 and game.rig.visible, "")
	for b in made:
		b.queue_free()
	made.clear()
	# Poste de madera (0,6 × 1,8 m) justo detrás del atleta en campo abierto: la cámara no se
	# acerca a la espalda por él (se ve a través del poste)
	var c2 := Vector3(-35, 0, 52)
	mk.call(c2 + Vector3(0, 0.9, 1.3), Vector3(0.6, 1.8, 0.6))
	await frames(2)
	await place(c2 + Vector3(0, 0.1, 0), Vector3.FORWARD)
	game.camera.snap()
	await run(func(i, f): pass, 90)
	var d2 := cam.global_position.distance_to(player.global_position + Vector3.UP * 1.55)
	check("Cámara con un poste estrecho detrás: no se pega a la espalda (%.2f m)" % d2, d2 > 2.2, "")
	for b in made:
		b.queue_free()
	game.camera.set_process(false)
	await frames(2)

## Neon con elementos de juego: farolas, barandillas, cajas, andamios, barras y paredes marcadas;
## andando por una barandilla sale Rail Balance y junto a una pared marcada sale el wall run.
func t_neon_props() -> void:
	var np: Dictionary = game.level_info.get("neon_props", {})
	check("Neon: farolas %d, barandillas %d, cajas %d, andamios %d, barras %d, paredes de wall run %d" % [np.get("lamps", 0), np.get("railings", 0), np.get("crates", 0), np.get("scaffolds", 0), np.get("bars", 0), np.get("wallrun", 0)],
		np.get("lamps", 0) >= 12 and np.get("railings", 0) >= 8 and np.get("crates", 0) >= 24 and np.get("scaffolds", 0) >= 6 and np.get("bars", 0) >= 12 and np.get("wallrun", 0) >= 12, "")
	# Barandilla de la calle principal: equilibrio
	await place(np.rail_at, Vector3.FORWARD)
	await run(func(i, f): pass, 20)
	moves.clear()
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.FORWARD
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y)))) * 0.5, 120)
	check("Neon: andando por una barandilla de la calle principal = Rail Balance", "Rail Balance" in moves, str(moves))
	# Pared marcada de una calle transversal: wall run
	await place(np.wall_at, Vector3.RIGHT)
	var st := {"wr": false}
	await run(func(i, f):
		var y := player.camera_yaw
		var wd := Vector3.RIGHT
		i.move = Vector2(wd.dot(Vector3(cos(y), 0, -sin(y))), wd.dot(Vector3(-sin(y), 0, -cos(y))))
		i.sprint = true
		i.jump_held = f >= 45
		i.jump_pressed = f == 45
		st.wr = st.wr or player.state == PlayerController.State.WALLRUN, 150)
	check("Neon: corriendo junto a una pared marcada sale el wall run", st.wr, str(moves))

## Rueda de captura real (CMU 90_02): carga, va sincronizada con el ángulo del cuerpo y en la
## inversión apoya las manos en el suelo con los pies arriba, hacia los dos lados.
func t_cartwheel_mocap() -> void:
	var rig = game.rig
	check("Rueda: captura real cargada", rig.cartwheel_clip != null and rig.cartwheel_clip.frame_count() > 50, "")
	if rig.cartwheel_clip == null:
		return
	for side in [1, -1]:
		await place(Vector3(0, 0.1, 2), Vector3.FORWARD)
		for i in 10: await get_tree().physics_frame
		moves.clear()
		player._start_skill("cartwheel", side)
		var st := {"hand": 9.0, "foot": -9.0, "lat": 0.0}
		var p0 := player.global_position
		for f in 80:
			await get_tree().physics_frame
			if player.state == PlayerController.State.SKILL and absf(absf(float(player.skill_sample().roll)) - PI) < 0.5:
				var sk: Skeleton3D = rig.human.skeleton
				var bp := func(n: String) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin
				var g := player.global_position.y - 0.1
				st.hand = minf(st.hand, minf(bp.call("hand_l").y, bp.call("hand_r").y) - g)
				st.foot = maxf(st.foot, maxf(bp.call("foot_l").y, bp.call("foot_r").y) - g)
		st.lat = (player.global_position - p0).dot(player.facing.cross(Vector3.UP).normalized()) * float(side)
		check("Rueda %s: en la inversión manos al suelo (%.2f m) y pies arriba (%.2f m)" % ["derecha" if side > 0 else "izquierda", st.hand, st.foot],
			st.hand < 0.35 and st.foot > 1.3 and "Cartwheel" in moves, str(moves))

## Mapa con toques de verdad (como en el móvil, con los controles táctiles visibles): arrastrar lo
## mueve y tocar la X lo cierra. Antes los controles táctiles se quedaban todos los toques y el
## mapa no respondía a nada (ni se podía cerrar).
func _real_touch(p: Vector2, down: bool, idx := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = get_viewport().get_final_transform() * p   # push_input espera coordenadas de ventana
	ev.pressed = down
	get_viewport().push_input(ev)

func t_map_real_touch() -> void:
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	game.ui.touch.visible = true
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	var ms: MapScreen = game.ui.map_screen
	check("Mapa táctil: al abrirlo los controles del juego se ocultan", ms.visible and not game.ui.touch.visible, "")
	var c0 := ms.center
	var a := ms.size * 0.5
	_real_touch(a, true)
	for k in 6:
		var dr := InputEventScreenDrag.new()
		dr.index = 0
		dr.position = get_viewport().get_final_transform() * (a + Vector2(20 * (k + 1), 0))
		dr.relative = get_viewport().get_final_transform().basis_xform(Vector2(20, 0))
		get_viewport().push_input(dr)
	_real_touch(a + Vector2(120, 0), false)
	await run(func(i, f): pass, 2)
	check("Mapa táctil: arrastrar con el dedo lo mueve", ms.center.distance_to(c0) > 1.0, str(ms.center - c0))
	var close_r := Rect2()
	for b in ms._btns:
		if String(b[1]) == "close":
			close_r = b[0]
	_real_touch(close_r.get_center(), true)
	_real_touch(close_r.get_center(), false)
	await run(func(i, f): pass, 3)
	check("Mapa táctil: tocar VOLVER lo cierra y vuelven los controles", close_r.size.x > 0 and not ms.visible and not get_tree().paused, "rect %s" % close_r)


## Mapa: pestañas EXPLORAR / ENTRENAR / COMPETIR, filtros de la leyenda, zona del distrito y
## trazado del recorrido, todo con toques de dedo de verdad.
func _mm_btn(ms: MapScreen, id: String) -> Rect2:
	for b in ms._btns:
		if String(b[1]) == id:
			return b[0]
	return Rect2()

func _mm_tap(ms: MapScreen, id: String) -> bool:
	var r := _mm_btn(ms, id)
	if r.size.x <= 0:
		return false
	_real_touch(r.get_center(), true)
	_real_touch(r.get_center(), false)
	return true

func t_map_modes() -> void:
	await place(Vector3(0, 0.1, 6), Vector3.FORWARD)
	game.ui.open_map()
	await run(func(i, f): pass, 3)
	var ms: MapScreen = game.ui.map_screen
	ms.set_zoom(1.0, ms.size * 0.5)
	await run(func(i, f): pass, 2)
	var ok_t := _mm_tap(ms, "mode_train")
	await run(func(i, f): pass, 2)
	var train := ms.mode == "train" and ms.spots_on() and not ms.courses_on()
	var ok_f := _mm_tap(ms, "f_rail")
	await run(func(i, f): pass, 2)
	var rail_off := not ms.spot_on("rail") and ms.spot_on("bar")
	_mm_tap(ms, "f_rail")
	await run(func(i, f): pass, 2)
	check("Mapa: ENTRENAR muestra los spots con el mapa entero y la leyenda filtra por tipo",
		ok_t and train and ok_f and rail_off and ms.spot_on("rail"), "%s %s %s %s" % [ok_t, train, ok_f, rail_off])
	_mm_tap(ms, "mode_compete")
	await run(func(i, f): pass, 2)
	var route := {}
	for e in ms.pois:
		if e.kind == "course" and e.route.size() >= 3:
			route = e
			break
	check("Mapa: COMPETIR enseña los recorridos con su trazado (salida, puertas y meta) y oculta spots",
		ms.mode == "compete" and ms.courses_on() and not ms.spots_on() and not route.is_empty(), "")
	_mm_tap(ms, "mode_explore")
	await run(func(i, f): pass, 2)
	ms.select("skyline")
	var n := ms.area_counts("skyline")
	var poly: PackedVector2Array = ms.areas.get("skyline", PackedVector2Array())
	var b := ms.badge("skyline")
	# El distrito visible con más spots tiene que tener más de 10 (Skyline es de azoteas: tiene pocos)
	var por := {}
	for bb in ms.badges:
		if ms.areas.has(bb.key):
			por[bb.key] = int(ms.area_counts(bb.key).spot)
	var mas := 0
	for k in por:
		mas = maxi(mas, por[k])
	check("Mapa: cada distrito tiene su zona real (Skyline contiene su aparición y sus spots: %s; por distrito %s)" % [str(n), str(por)],
		ms.mode == "explore" and poly.size() >= 4 and Geometry2D.is_point_in_polygon(b.pos, poly) and n.spot > 0 and mas > 10 and not por.has("neon"), "")
	ms.close()
	await run(func(i, f): pass, 2)


## Niveles y atributos: los combos dan XP, se sube de nivel, se gastan puntos y cada atributo cambia
## el movimiento de verdad (y con todo a 0 el atleta es el de siempre).
## Guardado a prueba de cortes: archivo cortado, alterado, antiguo, corte entre pasos y datos raros
func t_safe_save() -> void:
	var p := SafeFile.path("save_test.cfg")
	var put := func(path: String, text: String) -> void:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	var wipe := func() -> void:
		for e in ["", ".tmp", ".bak", ".old", ".broken"]:
			DirAccess.remove_absolute(p + e) if FileAccess.file_exists(p + e) else OK
		SafeFile._seq.erase(p)
		SafeFile._good.erase(p)
	var sv: Node = load("res://scripts/core/save_data.gd").new()      # partida aparte de la del juego
	sv.PATH = p
	check("Guardado: las pruebas no tocan los datos del jugador", SaveData.PATH.begins_with("user://test_") and Settings.PATH.begins_with("user://test_"), SaveData.PATH)
	wipe.call()
	sv.load_data()
	check("Guardado: sin archivo empieza de cero y sin avisos", sv.coins == 0 and sv.load_note == "")
	for c in [100, 200, 300]:
		sv.coins = c
		sv.records["r"] = c
		sv.save()
	sv.load_data()
	check("Guardado: se lee lo último", sv.coins == 300 and sv.records.r == 300 and sv.load_note == "", str(sv.coins))
	var good := FileAccess.get_file_as_string(p)
	var bad_cuts := []
	for i in 40:                              # cortado en 40 sitios distintos
		put.call(p, good.left(int(good.length() * i / 40.0)))
		sv.load_data()
		if sv.coins < 200 or sv.load_note == "":
			bad_cuts.append([i, sv.coins, sv.load_note])
		wipe.call()
		sv.coins = 200
		sv.save()
		sv.coins = 300
		sv.save()
	check("Guardado: cortado por cualquier sitio se recupera la copia y se avisa", bad_cuts.is_empty(), str(bad_cuts))
	put.call(p, FileAccess.get_file_as_string(p).replace("coins=300", "coins=999999"))
	sv.load_data()
	check("Guardado: alterado a mano no se acepta", sv.coins == 200, str(sv.coins))
	check("Guardado: el archivo dañado se conserva aparte", FileAccess.file_exists(p + ".broken"))
	sv.load_data()
	check("Guardado: recuperado, la siguiente vez ya es normal", sv.coins == 200 and sv.load_note == "")
	# corte justo entre los dos pasos: el bueno ya es .bak y el nuevo sigue siendo .tmp
	sv.coins = 555
	sv.save()
	DirAccess.rename_absolute(p, p + ".tmp")
	sv.load_data()
	check("Guardado: un corte entre pasos no pierde lo último", sv.coins == 555, str(sv.coins))
	put.call(p + ".tmp", "; freerun-save 1 99\n[data]\ncoins=1")
	sv.load_data()
	check("Guardado: una escritura a medias no toca el archivo bueno", sv.coins == 555 and sv.load_note == "", str(sv.coins))
	for e in ["", ".tmp", ".bak", ".old"]:
		put.call(p + e, "basura {{{")
	sv.load_data()
	check("Guardado: si todo está roto empieza de cero, avisa y funciona", sv.coins == 0 and sv.load_note != "" and sv.progress.level == 1)
	# guardado de la versión publicada (sin cabecera ni suma)
	wipe.call()
	var old := ConfigFile.new()
	old.set_value("data", "coins", 77)
	old.set_value("data", "records", {"park_deriva": 31.5})
	old.set_value("data", "progress", {"v": 2, "level": 9, "xp": 50, "total_xp": 9000, "points": 3, "stats": {"fuerza": 4}, "collected": {"a": true}})
	old.save(p)
	sv.load_data()
	check("Guardado: el de la versión publicada se lee entero", sv.coins == 77 and sv.records.park_deriva == 31.5 and sv.progress.level == 9 and sv.progress.stats.fuerza == 4 and sv.progress.collected.has("a") and sv.load_note == "", str(sv.progress))
	sv.save()
	sv.load_data()
	check("Guardado: y pasa al formato nuevo sin perder nada", sv.coins == 77 and sv.progress.level == 9 and FileAccess.get_file_as_string(p).begins_with(SafeFile.HEAD))
	var back := ConfigFile.new()
	check("Guardado: el formato nuevo lo lee la versión anterior", back.load(p) == OK and back.get_value("data", "coins", 0) == 77)
	# datos con otra forma
	wipe.call()
	old.set_value("data", "stats", "texto")
	old.set_value("data", "coins", -5)
	old.set_value("data", "records", {"bueno": 5, "malo": NAN})
	old.set_value("data", "progress", {"v": 2, "level": 9999, "xp": "x", "points": -3, "stats": {"fuerza": 500, "salud": "x"}, "collected": 7})
	old.save(p)
	sv.load_data()
	var pr: Dictionary = sv.progress
	check("Guardado: datos con otra forma se corrigen sin perder los buenos", sv.stats is Dictionary and sv.coins == 0 and sv.records == {"bueno": 5}
		and pr.level == Progression.MAX_LEVEL and pr.xp == 0 and pr.points == 0 and pr.stats.fuerza == 10 and pr.stats.salud == 0 and pr.collected is Dictionary, str(pr))
	# autoguardado
	sv.save()
	sv.add_xp(40)
	sv._process(SaveData.AUTOSAVE - 1.0)
	var early: bool = sv._dirty
	sv._process(1.5)
	var t0 := Time.get_ticks_usec()
	for i in 20:
		sv.save()
	var ms := (Time.get_ticks_usec() - t0) / 20000.0
	check("Guardado: lo ganado se guarda solo a los 15 s", early and not sv._dirty)
	check("Guardado: guardar no da tirones (%.2f ms)" % ms, ms < 8.0)
	wipe.call()
	sv.free()

func t_progression() -> void:
	var p := Progression.default_progress()
	var base := Progression.tuned(p)
	var ref := MoveTuning.new()
	check("Atleta: con atributos a 0 se mueve igual que siempre",
		base.sprint_speed == ref.sprint_speed and base.flip_rate_max == ref.flip_rate_max and base.twist_rate_max == ref.twist_rate_max
		and base.jump_velocity == ref.jump_velocity and base.hard_impact == ref.hard_impact and base.clean_angle == ref.clean_angle
		and base.bar_pump_mult == 1.0 and base.balance_skill == 0.0, "")
	check("Atleta: curva de XP progresiva (nivel 1 → 2: %d XP; 10 → 11: %d XP)" % [Progression.xp_needed(1), Progression.xp_needed(10)],
		Progression.xp_needed(1) == 300 and Progression.xp_needed(10) > Progression.xp_needed(5) * 2.0 * 0.9 and Progression.xp_needed(2) > 300, "")
	var ups := Progression.add_xp(p, Progression.xp_needed(1))
	check("Atleta: subir de nivel da %d puntos" % Progression.POINTS_PER_LEVEL, ups == 1 and int(p.level) == 2 and int(p.points) == Progression.POINTS_PER_LEVEL and int(p.xp) == 0, str(p))
	Progression.add_xp(p, Progression.xp_needed(2) + Progression.xp_needed(3) + 10)
	check("Atleta: sube varios niveles de golpe y guarda la XP que sobra", int(p.level) == 4 and int(p.points) == 6 and int(p.xp) == 10, str(p))
	# Coste creciente: 1 punto hasta el nivel 4 del atributo, 2 hasta el 8, 3 después
	check("Atleta: el coste de mejora sube con el atributo (1, 2, 3)", Progression.cost(0) == 1 and Progression.cost(4) == 2 and Progression.cost(8) == 3, "")
	var n := 0
	while Progression.spend(p, "fuerza"):
		n += 1
	check("Atleta: con 6 puntos FUERZA llega a 5 (1+1+1+1+2) y no pasa de ahí", n == 5 and int(p.stats.fuerza) == 5 and int(p.points) == 0, str(p.stats))
	p.points = 100
	while Progression.spend(p, "fuerza"):
		pass
	check("Atleta: un atributo no pasa del máximo (%d)" % Progression.stat_max("fuerza"), int(p.stats.fuerza) == Progression.stat_max("fuerza"), "")
	var spent_total := 0
	for v in Progression.stat_max("fuerza"):
		spent_total += Progression.cost(v)
	var pts_before := int(p.points)
	Progression.reset_stats(p)
	check("Atleta: repartir de nuevo devuelve todo lo gastado", int(p.points) == pts_before + spent_total and int(p.stats.fuerza) == 0, str(p))
	# Partida antigua (v1, 5 atributos): se convierte sin perder el nivel
	var old := {"level": 5, "xp": 40, "points": 0, "stats": {"giro": 3, "agilidad": 1}}
	var mg := Progression.migrate(old)
	check("Atleta: una partida antigua conserva el nivel y recibe sus puntos para repartir",
		int(mg.level) == 5 and int(mg.points) == 4 * Progression.POINTS_PER_LEVEL and not mg.stats.has("giro") and mg.stats.has("giro_volteta") and int(mg.v) == Progression.VERSION, str(mg))
	var mx := Progression.default_progress()
	for k in Progression.STATS:
		mx.stats[k] = Progression.stat_max(k)
	var full := Progression.tuned(mx)
	check("Atleta: GIRO VOLTERETA al máximo: mortales un 35 %% más rápidos (%.1f → %.1f rad/s)" % [ref.flip_rate_max, full.flip_rate_max],
		absf(full.flip_rate_max / ref.flip_rate_max - 1.35) < 0.01 and full.twist_rate_max != ref.twist_rate_max, "")
	var only_v := Progression.default_progress()
	only_v.stats.giro_volteta = 10
	var tv := Progression.tuned(only_v)
	check("Atleta: VOLTERETA y TIRABUZÓN son independientes", tv.flip_rate_max > ref.flip_rate_max and tv.twist_rate_max == ref.twist_rate_max, "")
	check("Atleta: GIRO TIRABUZÓN al máximo: tirabuzones un 35 % más rápidos", absf(full.twist_rate_max / ref.twist_rate_max - 1.35) < 0.01, "")
	check("Atleta: FUERZA sube el salto, la distancia y el impulso en la barra sin exagerar (+12 %)",
		absf(full.jump_velocity / ref.jump_velocity - 1.12) < 0.01 and full.jump_speed_bonus > ref.jump_speed_bonus * 1.3 and full.bar_pump_mult > 1.5 and full.climb_up_time < ref.climb_up_time, "")
	check("Atleta: ATERRIZAJE y CONCENTRACIÓN dan más margen de recepción", full.clean_angle > ref.clean_angle * 1.4 and full.roll_window > ref.roll_window and full.hard_impact > ref.hard_impact * 1.25, "")
	check("Atleta: SALUD, CONCENTRACIÓN y RESISTENCIA amplían sus barras (vida %d, conc. %d, resist. %d)" % [Progression.max_health(mx), Progression.max_focus(mx), Progression.max_stamina(mx)],
		Progression.max_health(mx) > 200 and Progression.max_focus(mx) >= 200 and Progression.max_stamina(mx) >= 200, "")
	check("Atleta: TÉCNICA sube los puntos de combo y ATERRIZAJE reduce el daño", Progression.combo_mult(mx) > 1.2 and Progression.damage_mult(mx) < 0.6, "")
	check("Atleta: EQUILIBRIO llega al controlador (vallas)", full.balance_skill == 1.0, "")
	var inj := Progression.tuned(Progression.default_progress(), 1.0)
	check("Atleta: una lesión baja temporalmente la carrera y el salto", inj.sprint_speed < ref.sprint_speed and inj.jump_velocity < ref.jump_velocity, "")
	# En el juego: al cambiar los atributos, el jugador usa los valores nuevos al momento (y vuelve)
	SaveData.progress = mx
	SaveData.progress_changed.emit()
	var quick := player.t.flip_rate_max
	SaveData.reset_progress_for_tests()
	check("Atleta: en el juego el jugador recibe los atributos al momento (mortal %.2f → %.2f)" % [quick, player.t.flip_rate_max],
		absf(quick - ref.flip_rate_max * 1.35) < 0.01 and player.t.flip_rate_max == ref.flip_rate_max, "")
	# La ventana de atributos: se abre en plena partida sin pausar el menú, los + suben de verdad y al
	# cerrar todo sigue igual
	var w: AttributesWindow = game.ui.athlete_panel
	SaveData.progress = Progression.default_progress()
	SaveData.progress.points = 3
	SaveData.progress_changed.emit()
	await place(Vector3(-30.5, 0.1, 35), Vector3.FORWARD)
	var pos0 := player.global_position
	game.ui.open_athlete()
	await get_tree().process_frame
	check("Atleta: la ventana se abre en la partida, la congela y no abre el menú de pausa",
		w.visible and game.paused and get_tree().paused and not game.ui.pause_menu.visible, "")
	var rows := w._list.get_children().filter(func(c): return String(c.name).begins_with("Row_"))
	check("Atleta: lista con los 9 atributos (Voltereta y Tirabuzón por separado)", rows.size() == 9 and w._list.has_node("Row_giro_volteta") and w._list.has_node("Row_giro_tirabuzon"), "filas %d" % rows.size())
	var plus: Button = w._list.get_node("Row_fuerza").find_child("Plus_fuerza", true, false)
	plus.pressed.emit()
	await get_tree().process_frame
	check("Atleta: el + de FUERZA sube el atributo y gasta 1 punto (fuerza %d, puntos %d)" % [int(SaveData.progress.stats.fuerza), int(SaveData.progress.points)],
		int(SaveData.progress.stats.fuerza) == 1 and int(SaveData.progress.points) == 2 and w.selected == "fuerza", "")
	var row: Button = w._list.get_node("Row_giro_tirabuzon")
	row.pressed.emit()
	await get_tree().process_frame
	var up: Button = w._detail.find_child("Upgrade", true, false)
	up.pressed.emit()
	await get_tree().process_frame
	check("Atleta: seleccionar TIRABUZÓN muestra su ficha y MEJORAR lo sube", w.selected == "giro_tirabuzon" and int(SaveData.progress.stats.giro_tirabuzon) == 1 and int(SaveData.progress.points) == 1, "")
	(w._detail.find_child("Reset", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	check("Atleta: repartir de nuevo devuelve los puntos", int(SaveData.progress.points) == 3 and int(SaveData.progress.stats.fuerza) == 0, "")
	for tb in ["skills", "records"]:
		w._set_tab(tb)
		await get_tree().process_frame
		check("Atleta: la pestaña «%s» tiene contenido" % tb, w._list.get_child_count() > 5 and w._detail.get_child_count() > 2, "")
	w.close()
	await get_tree().process_frame
	check("Atleta: al cerrar la partida sigue donde estaba", not w.visible and not game.paused and not get_tree().paused and player.global_position.distance_to(pos0) < 0.05, "")
	# Desde el menú de pausa: al cerrar vuelve a la pausa
	game.set_paused(true)
	game.ui.open_athlete()
	w.close()
	check("Atleta: abierta desde la pausa, al cerrar sigue en pausa", game.paused and game.ui.pause_menu.visible, "")
	game.set_paused(false)
	SaveData.reset_progress_for_tests()

func _cd_touch_move(tc: TouchControls, frames_n: int) -> float:
	var p0: Vector3 = player.global_position
	var c: Vector2 = tc._joy_idle()
	var e := InputEventScreenTouch.new(); e.index = 3; e.position = c; e.pressed = true
	tc._on_touch(e)
	for k in frames_n:
		var d := InputEventScreenDrag.new(); d.index = 3; d.position = c + Vector2(0, -90); d.relative = Vector2(0, -1)
		tc._on_drag(d)
		await get_tree().physics_frame
	var u := InputEventScreenTouch.new(); u.index = 3; u.position = c + Vector2(0, -90); u.pressed = false
	tc._on_touch(u)
	await get_tree().physics_frame
	return player.global_position.distance_to(p0)
func t_course_countdown() -> void:
	var old_touch := Settings.force_touch_ui
	Settings.force_touch_ui = true
	game.router.scripted = Callable()
	game.show_menu()
	await get_tree().process_frame
	var mm: KitMenu = game.ui.find_children("*", "KitMenu", true, false)[0]
	var tc: TouchControls = game.ui.touch
	mm._gen_cb(0).call()
	await get_tree().physics_frame
	check("cuenta atrás: empieza al entrar al circuito", game.ui.countdown.running())
	var d1: float = await _cd_touch_move(tc, 90)
	check("cuenta atrás: quieto durante 3-2-1", d1 < 0.2, str(d1))
	for i in 60: await get_tree().physics_frame
	var d2: float = await _cd_touch_move(tc, 60)
	check("cuenta atrás: se mueve tras ¡YA!", d2 > 2.4, str(d2))
	game.ui.result_panel.show_result("level", {"name": "x", "points": 10, "coins": 50, "stars": 1, "time_txt": "0:30"})
	check("fin: botón MENÚ PRINCIPAL visible", game.ui.result_panel.b2.visible)
	game.ui.result_panel.b2.pressed.emit()
	await get_tree().process_frame
	check("fin: MENÚ PRINCIPAL vuelve al menú", game.in_menu and not game.ui.result_panel.visible)
	Settings.force_touch_ui = old_touch
	game.router.scripted = _drive
	ProcCourseHost.clear(game)
	game.start_mode("freerun")

func t_battle_pass() -> void:
	var keep_shop: Dictionary = SaveData.shop.duplicate(true)
	var keep_coins := SaveData.coins
	var keep_gems := SaveData.gems
	SaveData.shop = {}
	check("pase: empieza en nivel 0", BattlePass.tier() == 0 and BattlePass.xp() == 0)
	check("pase: no se cobra sin nivel", BattlePass.claim(1, false) != "")
	game.rpg.add_xp(BattlePass.XP_PER_TIER, "test")
	check("pase: la XP del atleta sube el pase", BattlePass.tier() == 1, str(BattlePass.xp()))
	var c0 := SaveData.coins
	check("pase: cobra nivel 1 gratis", BattlePass.claim(1, false) == "" and SaveData.coins - c0 == int(BattlePass.reward(1, false).n), str(SaveData.coins - c0))
	check("pase: no se cobra dos veces", BattlePass.claim(1, false) != "")
	check("pase: premium bloqueado (sin pago real)", BattlePass.claim(1, true) != "" and not BattlePass.premium())
	BattlePass.add_xp(BattlePass.XP_PER_TIER * 99)
	check("pase: tope en el nivel 30", BattlePass.tier() == BattlePass.TIERS and BattlePass.tier_frac() == 1.0)
	check("pase: la skin exclusiva no se compra", Shop.buy("pase_lima") != "")
	check("pase: nivel 10 da la skin exclusiva", BattlePass.claim(10, false) == "" and Shop.owned("pase_lima"))
	Shop.equip("pase_lima")
	check("pase: skin exclusiva equipable", Shop.equipped() == "pase_lima" and String(Shop.skin("pase_lima").name) == "LIMA ÁCIDA")
	check("pase: recompensas pendientes", BattlePass.pending() == BattlePass.TIERS - 2, str(BattlePass.pending()))
	# Pantalla de la tienda en la pestaña PASE: se dibuja y el toque cobra
	var sp: KitShop = game.ui.shop_panel
	sp.open()
	sp.tab = 4
	sp._layout()
	await get_tree().process_frame
	var g0 := SaveData.gems
	sp.pass_page = 0
	sp._layout()
	sp._pass_input((sp.pass_cells[8][0] as Rect2).get_center())      # nivel 5 gratis: gemas
	check("pase: tocar la casilla cobra", SaveData.gems - g0 == 5 and BattlePass.claimed(5, false), str(SaveData.gems - g0))
	sp.close()
	SaveData.shop = keep_shop
	SaveData.coins = keep_coins
	SaveData.gems = keep_gems
	SaveData.save()

func t_rpg() -> void:
	var rpg: RpgSystem = game.rpg
	SaveData.reset_progress_for_tests()
	Settings.rpg_survival = true
	await place(Vector3(-30.5, 0.1, 50), Vector3(0, 0, -1))
	rpg.full_restore()
	# --- Daño por caídas
	var small := rpg.landing_damage({"impact": 5.0, "quality": "clean"})
	var mid := rpg.landing_damage({"impact": 10.0, "quality": "clean"})
	var big := rpg.landing_damage({"impact": 16.0, "quality": "clean", "hard": true})
	var rolled := rpg.landing_damage({"impact": 16.0, "quality": "clean", "hard": true, "rolled": true})
	var crash := rpg.landing_damage({"impact": 7.0, "quality": "crash"})
	check("RPG: caída pequeña sin daño, media poco, grave mucho (%.0f / %.0f / %.0f)" % [small, mid, big], small == 0.0 and mid > 5.0 and mid < 40.0 and big > 80.0, "")
	check("RPG: rodar reduce el daño (%.0f → %.0f) y caer mal siempre duele (%.0f)" % [big, rolled, crash], rolled < big * 0.5 and crash >= 15.0, "")
	# Caída real desde 9 m sin rodar: hace daño
	rpg.full_restore()
	var h0 := rpg.health
	await place(Vector3(-30.5, 9.0, 50), Vector3(0, 0, -1))
	await run(func(_i, _f): pass, 120, func(): return player.state == S().GROUND)
	await frames(5)
	check("RPG: caer de 9 m quita vida en el juego (%.0f → %.0f)" % [h0, rpg.health], rpg.health < h0 - 10.0, "")
	# --- Lesión con un golpe fuerte
	rpg.full_restore()
	rpg.injury = 0.0
	rpg.damage(45.0, "test")
	check("RPG: un golpe fuerte (45) lesiona y baja la carrera (%.2f)" % rpg.injury, rpg.injury > 0.3 and player.t.sprint_speed < MoveTuning.new().sprint_speed, "")
	rpg.injury = 0.0
	rpg._apply_tuning()
	# --- Puntuación en riesgo, consolidación y game over
	rpg.full_restore()
	var saved0 := rpg.saved_score()
	game.combo.bank()
	rpg.banked_base = game.combo.total_score
	game.combo.total_score += 5000
	check("RPG: los puntos nuevos están EN RIESGO (%d)" % rpg.temp_score(), rpg.temp_score() >= 5000, "")
	rpg.consolidate("Prueba")
	check("RPG: al consolidar pasan a GUARDADOS (+%d)" % (rpg.saved_score() - saved0), rpg.saved_score() - saved0 >= 5000 and rpg.temp_score() == 0, "")
	game.combo.total_score += 3000
	var lv := int(SaveData.progress.level)
	var txp := int(SaveData.progress.total_xp)
	var saved1 := rpg.saved_score()
	rpg.damage(9999.0, "test")
	check("RPG: vida 0 = GAME OVER: pierde lo que estaba en riesgo y conserva nivel, XP y guardado",
		rpg.health == 0.0 and rpg.temp_score() == 0 and int(SaveData.progress.level) == lv and int(SaveData.progress.total_xp) >= txp and rpg.saved_score() == saved1, "temp %d" % rpg.temp_score())
	await run(func(_i, _f): pass, 140, func(): return rpg._go_t < 0.0 and rpg.health > 0.0)
	check("RPG: tras el game over reaparece con la vida llena", rpg.health == rpg.max_health() and rpg._go_t < 0.0, "vida %.0f" % rpg.health)
	# --- Resistencia: agotado no esprinta
	rpg.injury = 0.0
	rpg._apply_tuning()
	await place(Vector3(-30.5, 0.1, 35), Vector3.FORWARD)
	rpg.stamina = 3.0
	await run(func(i, _f): i.move = Vector2(0, 1); i.sprint = true, 260, func(): return rpg.exhausted)      # (la salida es más larga: hasta que se agote)
	await run(func(i, _f): i.move = Vector2(0, 1); i.sprint = true, 45)
	check("RPG: sin resistencia se agota y no puede esprintar (velocidad %.1f, sprint %.1f)" % [player.speed(), player.t.sprint_speed],
		rpg.exhausted and player.sprint_allow == 0.0 and player.speed() < player.t.sprint_speed - 0.5, "resist %.1f" % rpg.stamina)
	rpg.full_restore()
	await place(Vector3(-30.5, 0.1, 35), Vector3.FORWARD)
	await run(func(i, _f): i.move = Vector2(0, 1); i.sprint = true, 90)
	check("RPG: con resistencia vuelve a esprintar y la gasta", not rpg.exhausted and rpg.stamina < rpg.max_stamina(), "")
	# En un circuito (cronómetro en marcha) la resistencia se gasta a la mitad
	var drain := {}
	for in_course in [false, true]:
		rpg.full_restore()
		await place(Vector3(-30.5, 0.1, 35), Vector3.FORWARD)
		var s0 := rpg.stamina
		rpg.force_in_course = in_course
		await run(func(i, _f): i.move = Vector2(0, 1); i.sprint = true, 90)
		drain[in_course] = s0 - rpg.stamina
		rpg.force_in_course = false
	check("RPG: en los circuitos la resistencia dura el doble (gasto %.1f frente a %.1f)" % [drain[true], drain[false]],
		drain[false] > 0.0 and absf(drain[true] / drain[false] - RpgSystem.COURSE_DRAIN_MULT) < 0.08, "")
	# Requisitos de nivel y estadísticas por dificultad de los circuitos generados
	var newbie := {"level": 1, "stats": {}}
	check("RPG: atleta nuevo: Fácil abierto, Normal/Difícil/Experto cerrados",
		Progression.course_missing(newbie, 0).is_empty() and not Progression.course_missing(newbie, 1).is_empty()
		and not Progression.course_missing(newbie, 2).is_empty() and not Progression.course_missing(newbie, 3).is_empty(),
		str(Progression.course_missing(newbie, 1)))
	var all_ok := true
	var why := ""
	for d in range(1, 4):
		var req: Dictionary = Progression.COURSE_REQ[d]
		var pts := (int(req.nivel) - 1) * Progression.POINTS_PER_LEVEL
		var pp := {"level": int(req.nivel), "stats": {}}
		for k in req:
			if k != "nivel": pp.stats[k] = int(req[k])
		if Progression.course_points(d) > pts or not Progression.course_missing(pp, d).is_empty():
			all_ok = false; why += "d%d: %d>%d %s " % [d, Progression.course_points(d), pts, str(Progression.course_missing(pp, d))]
		pp.stats.resistencia = int(req.resistencia) - 1
		if Progression.course_missing(pp, d).size() != 1:
			all_ok = false; why += "d%d sin resistencia " % d
	check("RPG: cada dificultad se alcanza con los puntos de su nivel y se abre al cumplirla", all_ok, why)

	# --- Focus
	rpg.full_restore()
	await place(Vector3(-30.5, 0.1, 50), Vector3(0, 0, -1))
	var clean0 := player.t.clean_angle
	rpg.toggle_focus()
	for k in 40:
		await get_tree().process_frame
	check("RPG: FOCUS ralentiza el tiempo (%.2f) y da más margen de recepción" % Engine.time_scale,
		rpg.focus_active and Engine.time_scale < 0.8 and Engine.time_scale > 0.5 and player.t.clean_angle > clean0, "")
	check("RPG: FOCUS gasta concentración (%.0f)" % rpg.focus, rpg.focus < rpg.max_focus() - 5.0, "")
	rpg.toggle_focus()
	for k in 60:
		await get_tree().process_frame
	check("RPG: al quitar el FOCUS el tiempo vuelve a la normalidad (%.2f)" % Engine.time_scale, not rpg.focus_active and Engine.time_scale > 0.99, "")
	rpg.focus = 5.0
	rpg.toggle_focus()
	check("RPG: sin concentración suficiente no se activa", not rpg.focus_active, "")
	rpg.full_restore()
	# --- Habilidades: un atleta nuevo hace mortales simples y se desbloquean al subir
	var fresh := Progression.default_progress()
	check("RPG: de momento todo viene desbloqueado de serie (para probar)", not Settings.rpg_skill_locks and player.tricks.skill_max_flips == 0, "")
	check("RPG: nivel 1 → solo mortal simple; doble a nivel 3 con VOLTERETA 2",
		Skills.max_flips(fresh) == 1 and not Skills.unlocked(fresh, "double_flip") and Skills.unlocked(fresh, "front_flip") and Skills.unlocked(fresh, "kong"), "")
	fresh.level = 3
	fresh.stats.giro_volteta = 2
	check("RPG: doble mortal desbloqueado a nivel 3 con VOLTERETA 2", Skills.max_flips(fresh) == 2 and Skills.missing(fresh, "triple_flip").contains("nivel 12"), Skills.missing(fresh, "triple_flip"))
	Settings.rpg_skill_locks = true
	SaveData.progress = Progression.default_progress()
	SaveData.progress_changed.emit()
	check("RPG: con habilidades bloqueadas, el jugador tiene tope de 1 vuelta y sin mortal con tirabuzón",
		player.tricks.skill_max_flips == 1 and player.tricks.lock_flip_twist and not player.skill_check.call("wall_flip"), "")
	Settings.rpg_skill_locks = false
	SaveData.progress_changed.emit()
	check("RPG: desactivando el bloqueo en Ajustes vuelven todos los movimientos", player.tricks.skill_max_flips == 0 and not player.tricks.lock_flip_twist and player.skill_check.call("wall_flip"), "")
	SaveData.reset_progress_for_tests()
	Settings.rpg_survival = true
	# --- Coleccionables
	var col: Collectibles = rpg.collectibles
	check("RPG: hay coleccionables por el mapa (%d fragmentos, %d cristales, %d núcleos) y zonas seguras (%d)" % [col.total("fragment"), col.total("crystal"), col.total("core"), col.safe_zones.size()],
		col.ready_ and col.total("fragment") >= 30 and col.total("crystal") >= 5 and col.total("core") >= 2 and col.safe_zones.size() >= 3, "")
	var it: Dictionary = col.items.filter(func(e): return e.kind == "crystal")[0]
	var xp0 := int(SaveData.progress.total_xp)
	await place((it.pos as Vector3) + Vector3(0, -1.0, 0), Vector3(0, 0, -1))
	await frames(5)
	var gained := int(SaveData.progress.total_xp) - xp0
	check("RPG: recoger un cristal dorado da 50 XP (+%d) y queda recogido" % gained, it.taken and gained >= 50 and SaveData.progress.collected.has(it.id), "")
	await place((it.pos as Vector3) + Vector3(0, -1.0, 6), Vector3(0, 0, -1))
	var xp1 := int(SaveData.progress.total_xp)
	await place((it.pos as Vector3) + Vector3(0, -1.0, 0), Vector3(0, 0, -1))
	await frames(5)
	check("RPG: no se puede recoger otra vez", int(SaveData.progress.total_xp) - xp1 < 50, "+%d" % (int(SaveData.progress.total_xp) - xp1))
	# --- Zona segura: cura y consolida
	var z: Dictionary = col.safe_zones[0]
	rpg.health = 20.0
	rpg.banked_base = game.combo.total_score
	game.combo.total_score += 1000
	var s0 := rpg.saved_score()
	await place((z.pos as Vector3) + Vector3(1, 0.2, 0), Vector3(0, 0, -1))
	await frames(60)
	check("RPG: en una zona segura recupera vida (%.0f) y guarda los puntos en riesgo" % rpg.health, rpg.health > 30.0 and rpg.saved_score() >= s0 + 1000 and rpg.in_safe, "")
	# --- Desafíos diarios
	var pd := Progression.default_progress()
	var list := Challenges.ensure(pd)
	var c0: Dictionary = list[0]
	var done := Challenges.progress(pd, String(c0.type), int(c0.target), true)
	check("RPG: tres desafíos diarios por fecha, iguales para todos, y se completan una vez",
		list.size() == 3 and str(Challenges.for_date("2026-01-01")) == str(Challenges.for_date("2026-01-01")) and done.size() == 1 and Challenges.progress(pd, String(c0.type), 999999, true).is_empty(), "")
	Settings.rpg_survival = false
	SaveData.reset_progress_for_tests()
	rpg.full_restore()



## Mortales altos: caen cerca (≤1,9 m corriendo, ≤1,8 m desde un muro); solo a sprint completo
## o hacia otro muro se lanzan más lejos.
func _flip_dist(start: Vector3, stick: float, trig: Callable) -> float:
	await place(start, Vector3.FORWARD)
	var st := {"done": false, "air0": Vector3.INF, "land": Vector3.INF, "was_air": false}
	await run(func(i, f):
		i.move = Vector2(0, stick)
		if not st.done and trig.call(i, f):
			st.done = true
		var airish: bool = player.state == PlayerController.State.AIR
		if st.done and airish and st.air0 == Vector3.INF:
			st.air0 = player.global_position
		if airish:
			st.was_air = true
		if st.was_air and not airish and st.land == Vector3.INF:
			st.land = player.global_position, 360,
		func(): return st.land != Vector3.INF)
	if st.land == Vector3.INF or st.air0 == Vector3.INF:
		return -1.0
	return Vector2(st.land.x - st.air0.x, st.land.z - st.air0.z).length()

func t_flip_distance() -> void:
	for cfg in [["Webster corriendo", Vector2(0, 1)], ["Gainer corriendo", Vector2(0, -1)]]:
		moves.clear()
		var d := await _flip_dist(Vector3(-35, 0.1, 40), 1.0, func(i, f):
			if f == 50:
				i.jump_pressed = true; i.flick = cfg[1]; return true
			return false)
		check("%s: cae a ≤1,9 m del despegue (%.2f m)" % [cfg[0], d], d > 0.5 and d <= 1.95, str(moves))
	moves.clear()
	var dw := await _flip_dist(Vector3(0, 0.1, -32.5), 0.8, func(i, f):
		if player.global_position.z <= -34.0:
			i.pattern = {"id": "wall_flip"}; return true
		return false)
	check("Wall Flip: cae cerca del muro (≤1,8 m, %.2f m)" % dw, dw >= 0.0 and dw <= 1.8 and "Wall Flip" in moves, str(moves))

## Parque Extremo (DESAFÍOS): validación de saltos, plataformas que llevan al atleta, baldosas que
## caen, golpes, reaparición en el punto de control y el bot completando las tres pruebas.
func t_challenge_park() -> void:
	ProcCourseHost.clear(game)
	# 1) Todos los saltos del guion con la física del juego (en reposo) y con ventana de tiempo
	for d in ChallengePark.LIST:
		var pk := ChallengePark.start(game, String(d.id))
		await frames(2)
		var bad := []
		var prev := 0
		for st in pk.route:
			match String(st.a):
				"climb":
					if not ParkourPhysics.all_ok(ParkourPhysics.check_climb(float(st.h))):
						bad.append("muro %.1f m" % float(st.h))
				"drop":
					if not ParkourPhysics.all_ok(ParkourPhysics.check_drop(float(st.h), true)):
						bad.append("bajada %.1f m" % float(st.h))
				"rings":
					var gs: Array = st.grips
					for gi in range(1, gs.size()):
						var dg := float(gs[gi - 1]) - float(gs[gi])
						if dg < 1.6 or dg > 3.0:
							bad.append("anillas a %.1f m" % dg)
					var lp: Dictionary = pk.plats[int(st.to)]
					var dl := float(gs[-1]) - (float(lp.c.z) + float(lp.size.z) * 0.5)
					if dl < 0.4 or dl > 1.6:
						bad.append("recepción de anillas a %.1f m" % dl)
			if st.a != "jump":
				if st.has("to"):
					prev = int(st.to)
				continue
			var a: Dictionary = pk.plats[prev]
			var b: Dictionary = pk.plats[int(st.to)]
			var gap := (float(a.c.z) - float(a.size.z) * 0.5) - (float(b.c.z) + float(b.size.z) * 0.5)
			var rise := float(b.c.y) - float(a.c.y)
			var ck := ParkourPhysics.check_precision(gap, rise)
			if not ParkourPhysics.all_ok(ck):
				bad.append("%d→%d gap %.2f" % [prev, int(st.to), gap])
			# Ventana: fracción del ciclo en que el destino está alineado y firme al aterrizar
			var ok_n := 0
			for k in 100:
				var tt := k * 0.08
				if _park_ready(pk, prev, int(st.to), tt, String(pk.plats[prev].kind) == "vanish"):
					ok_n += 1
			if ok_n < 12:
				bad.append("%d→%d ventana %d%%" % [prev, int(st.to), ok_n])
			prev = int(st.to)
		check("Parque %s: %d pasos (saltos, muros, bajadas, anillas) dentro de la física del juego y con ventana de tiempo" % [d.id, pk.route.size()], bad.is_empty(), str(bad))
	# 2) Una plataforma que se desliza lleva al atleta encima
	var pk := ChallengePark.start(game, "deriva")
	pk.running = true
	var si := -1
	for i in pk.plats.size():
		if pk.plats[i].kind == "slide":
			si = i
			break
	var p0 := pk.plat_pos(si, pk.clock)
	await place(pk.world(p0) + Vector3.UP * 0.1, Vector3(0, 0, -1))
	var x0 := player.global_position.x
	var px0 := pk.plat_pos(si, pk.clock).x
	await frames(45)
	var moved := player.global_position.x - x0
	var pmoved := pk.plat_pos(si, pk.clock).x - px0
	check("Parque: la plataforma móvil lleva al atleta (%.2f m, plataforma %.2f m)" % [moved, pmoved],
		absf(pmoved) > 0.5 and absf(moved - pmoved) < 0.25 and player.is_on_floor(), "")
	# 3) Baldosa que se hunde: cae al agua y vuelve al punto de control
	var vi := -1
	for i in pk.plats.size():
		if pk.plats[i].kind == "vanish":
			vi = i
			break
	while pk.vanish_state(vi, pk.clock) != 0 or pk.vanish_state(vi, pk.clock + 0.5) != 0:
		await frames(1)
	await place(pk.world(pk.plat_pos(vi, pk.clock)) + Vector3.UP * 0.1, Vector3(0, 0, -1))
	var f0 := pk.falls
	var ok_v := false
	for k in 300:
		await frames(1)
		if pk.falls > f0:
			ok_v = true
			break
	var cp: Vector3 = pk.world(pk.cps[pk.last_cp].pos)
	check("Parque: la baldosa avisa, se hunde y el atleta vuelve al punto de control", ok_v and player.global_position.distance_to(cp) < 1.0,
		"caidas=%d dist=%.2f" % [pk.falls - f0, player.global_position.distance_to(cp)])
	# 4) Rodillo: quieto delante de él = golpe y caída
	pk = ChallengePark.start(game, "molinos")
	pk.running = true
	var h: Dictionary = pk.hazards[0]
	await place(pk.world(Vector3(0, ChallengePark.TOP, float(h.z) + 1.2)) + Vector3.UP * 0.1, Vector3(0, 0, -1))
	var crashed := false
	_script = func(i: InputIntent, _f: int): i.move = Vector2(0, 0.5)
	for k in 90:
		await frames(1)
		if player.state == PlayerController.State.CRASH:
			crashed = true
			break
	_script = Callable()
	check("Parque: el rodillo golpea y tira al atleta si no salta", crashed, PlayerController.STATE_NAMES[player.state])
	# 5) El bot completa las tres pruebas con el personaje real
	for d in ChallengePark.LIST:
		pk = ChallengePark.start(game, String(d.id))
		var r := await _park_bot(pk)
		check("Parque %s: el bot llega a la META (%s, caídas %d, %d★)" % [d.id, ChallengePark.fmt(pk.time), pk.falls, int(pk.result.get("stars", 0))],
			pk.done and pk.falls <= 2, "ruta %d/%d z=%.1f golpes %s %s" % [r.ri, pk.route.size(), r.z, str(pk.hits.slice(0, 4)), r.trace])
		game.ui.result_panel.visible = false
		var need_g := 0
		var need_w := 0
		var beams := 0
		for s2 in pk.route:
			if s2.a == "rings":
				need_g += (s2.grips as Array).size()
			if s2.a == "climb":
				need_w += 1
		for e in pk.plats:
			if float(e.size.x) < 0.5:
				beams += 1
		if need_g > 0 or need_w > 0 or beams > 0:
			check("Parque %s: se cuelga de %d/%d anillas, trepa %d/%d muros y se equilibra en las vigas (brazos %.2f)" % [d.id, int(r.grips), need_g, int(r.walls), need_w, float(r.balance)],
				int(r.grips) >= need_g and int(r.walls) == need_w and (beams == 0 or float(r.balance) > 0.5), "")
	ChallengePark.clear(game)
	game.start_mode("freerun")

## ¿Saltando ahora desde la plataforma `from` (atleta alineado con ella) se aterriza bien en `to`?
## Despegue a los ~0,5 s (carrerilla corta) y aterrizaje a ~1,0 s; el destino tiene que estar
## alineado con el carril, a una altura alcanzable y firme hasta que se vuelva a saltar.
func _park_ready(pk: ChallengePark, from: int, to: int, t0: float, rolling: bool) -> bool:
	var lead := 0.45 if rolling else 0.55
	var land := lead + 0.5
	var a := pk.plat_pos(from, pk.clock + t0 + lead)
	for k in 4:
		var tt := pk.clock + t0 + land + k * 0.1
		var b := pk.plat_pos(to, tt)
		if absf(b.x - a.x) > float(pk.plats[to].size.x) * 0.5 - 0.75:
			return false
		if b.y - a.y > 0.35 or a.y - b.y > 3.0:
			return false
		if not pk.solid(to, tt):
			return false
	# de baldosa en baldosa se llega antes de lo previsto (≈0,65 s desde que arranca): tiene que haber suelo también entonces
	for k in 4:
		if not pk.solid(to, pk.clock + t0 + land - 0.4 + k * 0.1):
			return false
	if String(pk.plats[to].kind) == "vanish":
		for k in 10:
			if not pk.solid(to, pk.clock + t0 + land + 0.8 + k * 0.1):
				return false
	return true

## Bot del parque: sigue el guion (saltos, rodillos, obstáculos que pasan) mirando el reloj de
## los mecanismos, como haría el jugador.
func _park_bot(pk: ChallengePark) -> Dictionary:
	var keep_auto := Settings.parkour_auto
	Settings.parkour_auto = true
	await frames(10)
	pk.running = true
	game.ui.countdown.cancel()
	game.router.enabled = true
	player.camera_yaw = 0.0
	var st := {"ri": 0, "cur": 0, "phase": "", "falls": 0, "z": 0.0, "trace": [], "grips": 0, "walls": 0, "balance": 0.0}
	var cp_ri := {}
	for i in pk.route.size():
		if pk.route[i].a == "jump":
			for c in pk.cps.size():
				if int(pk.cps[c].plat) == int(pk.route[i].to):
					cp_ri[c] = i + 1
	await run(func(i: InputIntent, f: int):
		var l := pk.local(player.global_position)
		st.z = l.z
		i.stick_twist = true
		if pk.falls != st.falls:
			st.falls = pk.falls
			st.ri = int(cp_ri.get(pk.last_cp, 0))
			st.cur = int(pk.cps[pk.last_cp].plat)
			st.phase = ""
			st.trace.append("caída en z %.1f" % l.z)
			return
		var lane: float = pk.plat_pos(st.cur, pk.clock).x
		if f % 90 == 0:
			st.trace.append("%.0fs z%.1f x%.1f %s ri%d %s" % [pk.time, l.z, l.x, PlayerController.STATE_NAMES[player.state], st.ri, st.phase])
		var xc := clampf((lane - l.x) * 0.8, -0.6, 0.6)
		if player.state == PlayerController.State.CRASH:
			st.phase = ""
			return
		if st.ri >= pk.route.size():
			i.move = Vector2(xc, 1.0)
			return
		var s: Dictionary = pk.route[st.ri]
		match String(s.a):
			"jump":
				var to := int(s.to)
				var on_from := String(pk.plats[st.cur].kind) == "vanish"
				if st.phase == "":
					var wz := float(s.z) + (0.9 if on_from else 2.2)
					if l.z > wz + 0.25:
						i.move = Vector2(xc, 0.6)
					elif _park_ready(pk, st.cur, to, -0.33 if l.z <= float(s.z) + 0.6 else 0.0, on_from):      # ya en el borde sale sin carrerilla: llega antes
						st.phase = "go"; st.go = pk.time
					else:
						i.move = Vector2(xc, -0.3 if l.z < wz - 0.4 else 0.0)
				if st.phase == "go":
					i.sprint = true
					i.move = Vector2(xc, 1.0)
					if l.z <= float(s.z) + 0.4:
						i.jump_pressed = true
						i.jump_held = true
						st.phase = "air"; st.sal = pk.time
				elif st.phase == "air":
					var b := pk.plat_pos(to, pk.clock)
					i.move = Vector2(clampf((b.x - l.x) * 0.8, -0.6, 0.6), 0.5)
					if player.is_on_floor() and pk._on_plat(to, l):
						st.cur = to
						st.ri += 1
						st.phase = ""
						st.trace.append("en %d (%s) t=%.1f sale %.2f llega %.2f" % [to, pk.plats[to].kind, pk.time, st.sal - st.go, pk.time - st.go])
			"walk":
				# Viga: al paso, centrado (el atleta abre los brazos para equilibrarse)
				i.sprint = false
				i.move = Vector2(clampf(-l.x * 1.2, -0.4, 0.4), 0.55)
				if String(pk.plats[st.cur].kind) == "pad" and float(pk.plats[st.cur].size.x) < 0.5:
					st.balance = maxf(float(st.balance), player.balance_w)
				if player.is_on_floor() and pk._on_plat(int(s.to), l):
					st.cur = int(s.to)
					st.ri += 1
					st.trace.append("en %d (%s) t=%.1f" % [int(s.to), pk.plats[int(s.to)].kind, pk.time])
			"drop":
				i.sprint = false
				i.move = Vector2(xc, 0.6)
				if player.is_on_floor() and pk._on_plat(int(s.to), l):
					st.cur = int(s.to)
					st.ri += 1
			"climb":
				# Muro de velocidad: carrera, salto a la pared, colgarse y SALTO para subir
				var S := PlayerController.State
				if st.phase == "":
					i.sprint = true
					i.move = Vector2(xc, 1.0)
					if l.z <= float(s.z) + 1.6:
						i.jump_pressed = true
						i.jump_held = true
						st.phase = "climb"
				elif st.phase == "climb":
					i.jump_held = true
					i.move = Vector2(0, 0.8)
					if player.state == S.HANG and player.state_time > 0.2:
						i.jump_pressed = true
					if player.state == S.GROUND and pk._on_plat(int(s.to), l):
						st.cur = int(s.to)
						st.ri += 1
						st.phase = ""
						st.trace.append("muro t=%.1f" % pk.time)
						st.walls += 1
					elif player.state == S.GROUND and l.z > float(s.z):
						st.phase = ""                     # no llegó: otra vez desde atrás
						i.move = Vector2(0, -0.6)
			"rings":
				# Anillas: debajo de la primera, salto vertical, balanceo con el joystick adelante y
				# suelta subiendo hacia delante (lache) a la siguiente; de la última, a la plataforma.
				var S := PlayerController.State
				var gs: Array = s.grips
				i.sprint = false
				if player.state == S.HANG:
					st.hung = true
					var wp: Vector3 = pk.local(player.hang.get("wall_point", player.global_position))
					if absf(wp.z - float(st.get("grip_z", 999.0))) > 0.5:
						st.grip_z = wp.z
						st.grips += 1
						st.amp = 0.0
					i.move = Vector2(0, 1)
					var ph := float(player.hang.get("phi", 0.0))
					st.amp = maxf(float(st.get("amp", 0.0)), absf(ph))
					i.jump_pressed = float(st.amp) > 0.9 and ph > 0.55 and float(player.hang.get("omega", 0.0)) > 0.0
				elif player.is_on_floor():
					if pk._on_plat(int(s.to), l):
						st.cur = int(s.to)
						st.ri += 1
						st.hung = false
						st.grip_z = 999.0
						st.trace.append("anillas t=%.1f" % pk.time)
					else:
						var dz: float = l.z - float(gs[0])
						if dz < 0.15:
							i.move = Vector2(xc, -0.6)
						elif dz < 0.6:
							i.move = Vector2.ZERO
							i.jump_pressed = true
							i.jump_held = true
						else:
							i.move = Vector2(xc, 0.5)
				else:
					i.move = Vector2(0, 0.5)
			"hop":
				i.sprint = true
				i.move = Vector2(xc, 1.0)
				var hz := float(pk.hazards[int(s.hz)].z)
				var va := player.speed()
				var salta := clampf(va * 0.38, 1.1, 2.4)      # el salto se mide por la velocidad que lleva: el rodillo queda en el centro
				if st.phase == "" and l.z < hz + 1.35 and (va < 3.0 or st.get("atras", false)):
					st.atras = l.z < hz + 1.3
					i.move = Vector2(xc, -0.7)          # demasiado pegado (tras un golpe): atrás
				elif st.phase == "" and l.z <= hz + salta:
					i.jump_pressed = true
					i.jump_held = true
					st.phase = "air"
				elif st.phase == "air" and player.is_on_floor() and l.z < float(pk.hazards[int(s.hz)].z) - 0.3:
					st.ri += 1
					st.phase = ""
			"pass":
				var h: Dictionary = pk.hazards[int(s.hz)]
				if st.phase == "":
					if l.z > float(s.z) + 0.25:
						i.move = Vector2(xc, 0.6)
						return
					if l.z < float(s.z) - 0.4:
						i.move = Vector2(xc, -0.5)
					var clear := f % 4 == 0
					for v in [] if not clear else [2.5, 4.0, 5.5, 7.0, 8.5]:          # sale despacio o rápido: libre en todos
						for k in 70:
							var tt := 0.1 + k * 0.05
							var zz: float = l.z - maxf(tt - 0.08, 0.0) * float(v)
							if zz < float(s.z_end) - 0.5:
								break
							if pk.hazard_hit(h, Vector3(l.x, ChallengePark.TOP, zz), pk.clock + tt, 0.3) != Vector3.ZERO:
								clear = false
								break
					if clear:
						st.phase = "go"
				if st.phase == "go":
					i.move = Vector2(xc, 1.0)
					i.sprint = true
					if l.z <= float(s.z_end):
						st.ri += 1
						st.phase = ""
		, 7200, func(): return pk.done)
	Settings.parkour_auto = keep_auto
	return st

## ORIGINS: 8 capítulos por la isla; las misiones cuentan dentro de la zona y dan premio.
func t_origins() -> void:
	check("ORIGINS: 8 capítulos con 3 misiones cada uno y salida en el mapa",
		Origins.CHAPTERS.size() == 8 and Origins.CHAPTERS.all(func(d): return d.m.size() == 3 and game.level_info.spawns.has(String(d.spawn))), "")
	var keep := {}
	for c in 8:
		for m in 3:
			keep[Origins.key(c, m)] = SaveData.records.get(Origins.key(c, m))
			SaveData.records.erase(Origins.key(c, m))
	check("ORIGINS: al empezar solo está abierto el capítulo 1", Origins.unlocked(0) and not Origins.unlocked(1), "")
	var coins0: int = SaveData.coins
	var o := Origins.start(game, 0)
	await frames(3)
	check("ORIGINS: el capítulo 1 lleva al distrito Origins", o != null and Origins.current == o and o.in_zone()
		and player.global_position.distance_to(game.level_info.spawns["origins"][0]) < 2.0, str(player.global_position))
	o.progress("moves", 10)
	o.progress("chain", 2)
	check("ORIGINS: una misión cumplida se guarda y da monedas", Origins.done(0, 0) and not Origins.done(0, 1) and SaveData.coins > coins0, "")
	o.progress("chain", 3)
	check("ORIGINS: con 2 misiones se abre el capítulo 2", Origins.unlocked(1) and Origins.stars(0) == 2, "")
	player.global_position = o.origin + Vector3(400, 0, 0)
	await frames(2)
	o._on_banked(99999, {"moves": 9})
	check("ORIGINS: fuera de la zona las misiones no cuentan", not Origins.done(0, 2), "")
	game.start_mode("freerun")
	await frames(2)
	check("ORIGINS: al cambiar de modo se quita el capítulo y su HUD", Origins.current == null, "")
	for k in keep:
		if keep[k] == null:
			SaveData.records.erase(k)
		else:
			SaveData.records[k] = keep[k]
	SaveData.save()

## Modalidades en el menú y nada de lo que existía se pierde (solo cambia de sitio).
func t_modalities() -> void:
	game.show_menu()
	await get_tree().process_frame
	var mm: KitMenu = game.ui.find_children("*", "KitMenu", true, false)[0]
	mm._go("modes")
	await get_tree().process_frame
	var pids: Array = ModeHub.PAGES.map(func(p): return String(p.id))
	check("Modalidades: ORIGINS, DESAFÍOS, COMPETITIVO, FREERUN CREATOR y ENTRENAMIENTO",
		pids == ["origins", "desafios", "competitivo", "creator", "train"] and mm.hub.visible and mm.cards.is_empty(), str(pids))
	var miss_art := []
	for p in ModeHub.PAGES:
		if not mm.hub._tex.has(String(p.art)):
			miss_art.append(p.art)
	check("Modalidades: cada pantalla tiene su arte", miss_art.is_empty(), str(miss_art))
	# cada pantalla: el botón pintado cae dentro de la pantalla y el panel no se corta
	var bad := []
	mm.hub.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mm.hub.size = Vector2(1600, 740)          # pantalla de móvil en horizontal (≈ 2,16 : 1)
	for i in ModeHub.PAGES.size():
		mm.hub.show_page(i, false)
		for h in mm.hub.pg().hits:
			var r: Rect2 = mm.hub.to_screen(h[1])
			if not Rect2(Vector2.ZERO, mm.hub.size).encloses(r):
				bad.append("%s:%s" % [mm.hub.pg().id, h[0]])
	check("Modalidades: botones y selectores dentro de la pantalla en todas las modalidades", bad.is_empty(), str(bad))
	mm.hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# ENTRAR en ORIGINS abre sus mundos y capítulos
	mm.hub.show_page(0, false)
	mm.hub._activate("play")
	check("ORIGINS: ENTRAR abre las misiones propias y los 8 capítulos (4 por página)", mm.screen == "origins" and mm.cards.size() == 4 and mm._pages() == 4, "%s %d %d" % [mm.screen, mm.cards.size(), mm._pages()])
	var orden: Array = mm.cards.map(func(c): return String(c.title).replace("\n", " "))
	mm.page = 1
	mm._build_cards()
	orden.append_array(mm.cards.map(func(c): return String(c.title).replace("\n", " ")))
	var ib := orden.find("BARCELONA")
	check("ORIGINS: Barcelona va justo antes de las Ruinas del templo", ib >= 0 and ib + 1 < orden.size() and orden[ib + 1] == "RUINAS OLVIDADAS", str(orden))
	mm.page = 0
	mm._build_cards()
	# el arte de los menús solo está en memoria mientras se ve
	mm._go("modes")
	var one := mm.hub._art.texture != null and mm.portada._bg.texture == null
	var was: bool = game.ui.main_menu.visible
	game.ui.show_main_menu(false)
	await get_tree().process_frame
	check("Menús: al jugar se suelta el arte de los menús y al volver se carga", one and mm.hub._art.texture == null and mm.portada._bg.texture == null and mm._thumbs.is_empty(), str([one, mm._thumbs.size()]))
	game.ui.show_main_menu(true)
	mm._go("modes")
	check("Menús: al volver, la pantalla de modalidades tiene su arte", mm.hub._art.texture != null)
	game.ui.show_main_menu(was)
	# deslizar pasa de modalidad
	mm.hub.show_page(1, false)
	check("Modalidades: DESAFÍOS con zonas animadas en el arte", int(mm.hub._art.material.get_shader_parameter("zn")) > 0, "")
	var ids := []
	for e in KitMenu.COMP:
		ids.append(String(e[0]))
	for e in KitMenu.TRAIN:
		ids.append(String(e[2]))
	for e in KitMenu.challenge_list():
		ids.append(String(e[0]))
	var need := ["hub:race", "hub:freestyle", "hub:flip", "generated", "freestyle", "challenge", "bcn:"]
	var miss := need.filter(func(n): return not n in ids)
	check("Modalidades: competición online, circuitos, contrarreloj y Barcelona, accesibles", miss.is_empty(), str(miss))
	check("Entrenamiento: una sola Barcelona, sin lista de barrios (pedido por el autor)", KitMenu.TRAIN.size() == 1 and String(KitMenu.TRAIN[0][2]) == "bcn:", str(KitMenu.TRAIN.size()))
	var parks := KitMenu.challenge_list().filter(func(e): return String(e[0]).begins_with("park:"))
	check("Modalidades: DESAFÍOS abre con las %d pruebas del Parque Extremo" % parks.size(), parks.size() == ChallengePark.LIST.size() and parks.size() >= 3, "")
	for s in ["comp", "train", "challenges", "origins"]:
		mm._go(s)
		await get_tree().process_frame
		check("Modalidades: pantalla %s con tarjetas" % s, mm.cards.size() > 0, "")
	mm._comp_cb("hub:race").call()
	await get_tree().process_frame
	check("Competitivo: CARRERA abre el hub con la disciplina elegida", game.ui.comp.hub.visible and game.ui.comp.sel_mode == "race", game.ui.comp.sel_mode)
	game.ui.comp.close_hub()
	mm._arena_cb().call()      # ya no tiene tarjeta en Entrenamiento, pero la arena sigue en el juego
	await frames(5)
	check("Entrenamiento libre: ARENA FREERUN se construye sin cuenta atrás ni cronómetro",
		not ProcCourseHost.current().is_empty()
		and not (ProcCourseHost.current() in game.level_info.courses) and not game.ui.countdown.running() and game.router.enabled, "")
	mm._challenge_cb("park:molinos").call()
	await frames(5)
	check("Desafíos: una tarjeta del parque construye la prueba y lleva a la salida",
		ChallengePark.current != null and String(ChallengePark.current.def.id) == "molinos"
		and player.global_position.distance_to(ChallengePark.current.world(ChallengePark.current.cps[0].pos)) < 1.5, "")
	ChallengePark.clear(game)
	game.start_mode("freerun")

## Obstáculos bajos: los sube solo andando y corriendo, sin pulsar nada; una valla fina o algo más alto, no.
func t_sube_solo() -> void:
	for caso in [[0.2, 1.2, 0.45, true], [0.2, 1.2, 1.0, true], [0.4, 1.2, 0.45, true], [0.5, 1.2, 1.0, true], [0.8, 1.2, 0.45, false], [0.4, 0.1, 0.45, false]]:
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(4.0, caso[0], caso[1])
		cs.shape = bx
		b.add_child(cs)
		game.add_child(b)
		b.global_position = Vector3(-35, float(caso[0]) * 0.5, 30.5)
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear()
		var st := {"y": 0.0, "salto": 0.0, "py": 0.0}
		await run(func(i, _f):
			i.move = Vector2(0, caso[2])
			st.y = maxf(st.y, player.global_position.y)
			st.salto = maxf(st.salto, absf(player.global_position.y - st.py) if _f > 5 else 0.0)
			st.py = player.global_position.y, 330, func(): return player.global_position.z < 28.6)
		var sube: bool = "Step Up" in moves and player.global_position.z < 29.5
		check("Obstáculo de %d cm y %.1f m de fondo, joystick %.2f: %s" % [int(float(caso[0]) * 100.0), caso[1], caso[2], "lo sube solo y sigue" if caso[3] else "no lo sube solo"],
			sube == caso[3] and st.salto < 0.16 and bails.is_empty(), "%s z %.2f alto %.2f" % [moves, player.global_position.z, st.y])
		b.queue_free()
		await get_tree().physics_frame

## Muro casi a la rodilla: sube un pie y luego el otro, cada uno clavado mientras carga, sin saltar (andando siempre hay un pie apoyado).
func t_sube_pies() -> void:
	for caso in [[0.2, 0.45, 35.0], [0.2, 0.45, 34.7], [0.45, 0.45, 35.0], [0.45, 0.45, 34.7], [0.45, 0.45, 34.5], [0.45, 1.0, 35.0]]:
		var bx := BoxShape3D.new()
		bx.size = Vector3(4.0, caso[0], 4.0)
		var b := _bloque(Vector3(-35, float(caso[0]) * 0.5, 28.0), bx)
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		var sk: Skeleton3D = game.rig.human.skeleton
		var st := {"l": -1, "r": -1, "aire": 0, "n": 0, "dy": 0.0, "py": 0.0, "salto": false, "desl": 0.0, "pl": Vector3.INF, "pr": Vector3.INF, "dentro": 0.0, "tras": 0}
		await run(func(i, f):
			i.move = Vector2(0, caso[1])
			st.dy = maxf(st.dy, absf(player.global_position.y - st.py) if f > 5 else 0.0)
			st.py = player.global_position.y
			if not player.subida.act:
				# el segundo pie apoya justo al soltar la subida: se mira unos fotogramas más
				st.tras += 1 if st.n > 0 else 0
				if st.n == 0 or st.tras > 4: return
			st.n += 1
			st.salto = st.salto or player.state != PlayerController.State.GROUND
			var pisa := false
			for sd in ["l", "r"]:
				var q: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + sd)).origin
				var arriba: bool = q.z < 29.98 and q.y < float(caso[0]) + 0.06
				if arriba and st[sd] < 0: st[sd] = f
				if arriba or q.y < 0.09: pisa = true
				if q.z < 29.95: st.dentro = maxf(st.dentro, float(caso[0]) - q.y)
				var clave: String = "p" + sd
				if arriba and st[clave] != Vector3.INF and f - st[sd] > 7 and f - st[sd] < 13: st.desl = maxf(st.desl, (q - (st[clave] as Vector3)).length())
				st[clave] = q if arriba else Vector3.INF
			if not pisa and player.subida.act: st.aire += 1, 300, func(): return player.global_position.z < 28.6)
		var entre: int = absi(int(st.l) - int(st.r))
		check("Muro de %d cm, joystick %.2f: sube un pie y luego el otro (%d fotogramas entre los dos), sin saltar" % [int(float(caso[0]) * 100.0), caso[1], entre],
			st.l > 0 and st.r > 0 and entre >= 6 and not st.salto and st.dy < 0.12 and st.dentro < 0.03 and st.desl < 0.03 and st.aire <= (2 if caso[1] < 0.6 else 12), str(st))
		b.queue_free()
		await get_tree().physics_frame

## Sin SALTO un mortal avanza lo suyo aunque haya un obstáculo a tiro; con SALTO se lanza a él.
func t_mortal_con_salto() -> void:
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.6, 0.35)
	var a := _bloque(Vector3(-35, 0.3, 22.0), bx)
	var b := _bloque(Vector3(-35, 0.3, 19.5), bx)
	for salto in [false, true]:
		await place(Vector3(-35, 0.7, 22.0), Vector3.FORWARD)
		await run(func(i, f): pass, 20)
		landings.clear()
		await run(func(i, f):
			i.jump_held = salto and f < 12
			if f == 4: i.flip_press = 2, 200, func(): return landings.size() > 0)
		var d := 22.0 - player.global_position.z
		check("Mortal parado de murito a murito %s: %.2f m" % ["con SALTO se lanza al otro" if salto else "sin SALTO avanza solo lo suyo", d], (absf(d - 2.5) < 0.25) if salto else d < 1.2, str(player.global_position))
	a.queue_free(); b.queue_free()

## AGARRAR del táctil: solo acciona mecanismos y objetos; ni trepa ni se cuelga.
func t_boton_agarrar() -> void:
	var touch: TouchControls = game.ui.touch
	var old := Settings.trick_controls
	Settings.trick_controls = 5
	touch.visible = true
	touch.size = Vector2(1560, 720)
	touch.rebuild_moves()
	touch.grab_label = "AGARRAR"
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = touch._grab_center(); ev.pressed = true
	touch._on_touch(ev)
	var f := touch.collect()
	ev.pressed = false
	touch._on_touch(ev)
	check("Botón AGARRAR: acciona (mecanismos y objetos) y no trepa", f.usar and not f.grab_pressed, "%s %s" % [f.usar, f.grab_pressed])
	var cerca := touch._grab_center().distance_to(touch.flip_button_center(4)) / touch._s()
	check("Botón AGARRAR: pegado a los botones de truco (%d)" % int(cerca), cerca < 200.0, "")
	touch.visible = false
	Settings.trick_controls = old
	touch.rebuild_moves()

## Tirabuzón con el pulgar en la mitad de arriba del botón = encogido; en la de abajo = estirado.
func t_forma_tirabuzon() -> void:
	var enc := {}
	for forma: int in [1, -1]:
		await place(Vector3(-35, 0.1, 35), Vector3.FORWARD)
		moves.clear(); landings.clear()
		var st := {"rod": 0.0, "p": false}
		await run(func(i, f):
			if f == 2: i.flip_press = -2
			if player.state == PlayerController.State.AIR and absf(player.tricks.shown_twist()) < TAU * 0.8:
				i.twist = 1.0; i.twist_held = true; i.stick_twist = true; i.twist_forma = forma
			if player.state == PlayerController.State.AIR and absf(player.tricks.shown_twist()) > TAU * 0.3 and absf(player.tricks.shown_twist()) < TAU * 0.6:
				st.rod = minf(st.rod, (game.rig.pose.knee_l as Vector3).x), 200,
			func(): return _f > 20 and landings.size() > 0)
		enc[forma] = st.rod
		check("Tirabuzón %s: cae de pie" % ("encogido (dedo arriba)" if forma > 0 else "estirado (dedo abajo)"), landings.size() > 0 and landings[-1].quality in ["perfect", "clean"], "%s %s" % [moves, landings.map(func(l): return l.quality)])
	check("Tirabuzón: arriba dobla las rodillas (%.2f) y abajo va estirado (%.2f)" % [enc[1], enc[-1]], enc[1] < -1.4 and enc[-1] > -1.15, "")

## Empujando hacia un muro, el salto no se desvía a un bordillo o un poste que está al lado (ni al escalón pegado a sus pies).
func t_manda_el_frente() -> void:
	for caso in [["bordillo a la derecha", Vector3(1.05, 0.15, 24.6), Vector3(0.5, 0.3, 1.6)], ["poste a la izquierda", Vector3(-0.95, 0.3, 24.9), Vector3(0.4, 0.6, 0.4)],
			["escalón al pie del muro", Vector3(0, 0.15, 23.9), Vector3(2.0, 0.3, 0.8)]]:
		for corre in [false, true]:
			var cuerpos: Array[Node3D] = []
			for c in [[Vector3(0, 1.4, 23.0), Vector3(3.0, 2.8, 1.0)], [caso[1], caso[2]]]:
				var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
				bx.size = c[1]; cs.shape = bx; b.add_child(cs); game.add_child(b)
				b.global_position = Vector3(-35, 0, 0) + (c[0] as Vector3); cuerpos.append(b)
			await place(Vector3(-35, 0.1, 30.0 if corre else 26.6), Vector3.FORWARD)
			moves.clear()
			var st := {"p": false, "x": 0.0, "z": 99.0, "n": 0}
			await run(func(i, f):
				i.move = Vector2(0, 1); i.sprint = corre
				if not st.p and player.global_position.z < (26.4 if corre else 26.55): i.jump_pressed = true; st.p = true
				if st.p:
					st.n += 1
					if st.n < 45: st.x = maxf(st.x, absf(player.global_position.x + 35.0)); st.z = minf(st.z, player.global_position.z), 200,
				func(): return st.n > 60)
			check("Manda el frente: %s, %s, sigue hacia el muro (desvío %.2f m)" % [caso[0], "corriendo" if corre else "despacio", st.x],
				st.x < 0.25 and st.z < (24.4 if corre else 25.6), "%s z %.2f y %.2f" % [moves, st.z, player.global_position.y])
			for b in cuerpos: b.queue_free()
			await frames(2)

## Poste y barra: el tic tac avanza poco y planta el pie, desde lo alto se salta corto, en equilibrio no hay brazos en cruz y a la barra se llega sin tirones.
func t_poste_barra() -> void:
	var o := Vector3(0, 60, 0)
	var cuerpos := [_suelo_alto(Vector3(0, 59.5, 0), Vector3(40, 1, 60)), _suelo_alto(o + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, 0.6)), _suelo_alto(o + Vector3(4, 1.4, 0), Vector3(0.6, 2.8, 0.6)), _suelo_alto(o + Vector3(2, 1.95, 0), Vector3(3.4, 0.06, 0.06))]
	await place(o + Vector3(7.6, 0.05, 5.2), Vector3(-0.6, 0, -1).normalized())      # carrera para llegar lanzado
	var st := {"p": false, "x": Vector3.INF, "pie": 9.0, "n": 0}
	await run(func(i, f):
		i.move = Vector2(0, 1) if st.x == Vector3.INF else Vector2.ZERO; i.sprint = true
		if not st.p and player.global_position.x < o.x + 5.35: i.jump_pressed = true; st.p = true
		if st.p and player.state == S().AIR and player.state_time > 0.05 and not st.has("j2"): i.jump_pressed = true; st.j2 = true      # SALTO otra vez junto al poste
		if player.state == S().AIR and player.tricks.takeoff_detail == "tictac" and st.x == Vector3.INF: st.x = player.global_position, 160,
		func(): return st.x != Vector3.INF and player.state == S().GROUND)
	var av := ObstacleSensor.flat(player.global_position - st.x).length() if st.x != Vector3.INF else 99.0
	check("Tic tac en un poste: avanza lo que una patada (%.2f m), no varios metros" % av, "Tic Tac" in moves and av > 1.0 and av < 2.6, "%s" % [moves])
	await place(o + Vector3(0, 2.05, 0), Vector3.FORWARD)
	st = {"z": 0.0}
	await run(func(i, f):
		st.z = maxf(st.z, maxf(absf(game.rig.pose.shoulder_l.z), absf(game.rig.pose.shoulder_r.z))), 60)
	check("De pie en lo alto de un poste: sin brazos en cruz (%.0f°)" % rad_to_deg(st.z), st.z < 1.0, "")
	var de := player.global_position
	await run(func(i, f):
		if f == 1: i.jump_pressed = true
		if f > 1 and f < 40: i.move = Vector2(0, 1), 160, func(): return _f > 30 and player.state == S().GROUND)
	av = ObstacleSensor.flat(player.global_position - de).length()
	check("Saltito desde un poste de 2 m: cae cerca (%.2f m)" % av, av > 0.9 and av < 2.7 and player.global_position.y < o.y + 0.3, "%s" % [moves])
	await place(o + Vector3(2, 2.3, 0), Vector3.RIGHT)
	st = {"z": 0.0, "dentro": 0.0}
	await run(func(i, f):
		if not player.rail.is_empty(): st.z = maxf(st.z, maxf(absf(game.rig.pose.shoulder_l.z), absf(game.rig.pose.shoulder_r.z)))
		st.dentro = maxf(st.dentro, absf(player.global_position.z - o.z)), 90)
	check("Equilibrio en la barra: brazos a media altura (%.0f°) y encima de ella" % rad_to_deg(st.z), st.z > 0.1 and st.z < 1.15 and st.dentro < 0.05, "%s" % [player.rail])
	await place(o + Vector3(2, 0.05, 0.9), Vector3.FORWARD)
	st = {"a": player.global_position, "s": 0.0, "phi": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1)
		if f == 5: i.jump_pressed = true
		st.s = maxf(st.s, player.global_position.distance_to(st.a)); st.a = player.global_position
		if player.state == S().HANG: st.phi = maxf(st.phi, float(player.hang.get("phi", 0.0))), 90)
	check("De parado a la barra: se cuelga sin tirones (%.2f m por fotograma) y se balancea sin tumbarse (%.0f°)" % [st.s, rad_to_deg(st.phi)],
		player.state == S().HANG and st.s < 0.16 and st.phi > 0.2 and st.phi < 1.42, "%s" % [moves])
	for b in cuerpos: b.queue_free()
	await frames(2)

## Al escalar no aparece nada en la pared: cada mano va a una grieta de las que ya se ven o a un canto que sobresale.
func t_agarres_de_verdad() -> void:
	var o := Vector3(-35, 0, 22)
	var muro := _suelo_alto(o + Vector3(0, 4, 0), Vector3(6, 8, 1))
	var canto := _suelo_alto(o + Vector3(0, 3.0, 0.53), Vector3(6, 0.12, 0.06))
	await place(o + Vector3(0, 0.05, 0.95), Vector3.FORWARD)
	var n := Vector3.BACK
	player.trepar.empieza(n, o + Vector3(0, 1.2, 0.5))
	var q0: Vector3 = player.trepar.presa(o + Vector3(0.1, 3.15, 0.5), n)
	check("Cerca de una moldura, la mano va encima de la moldura (a %.2f m)" % q0.y, absf(q0.y - 3.06) < 0.01, "")
	var antes := get_tree().get_node_count()
	var st := {"mal": 0, "n": 0, "canto": 0, "y": 0.0}
	await run(func(i, f):
		i.move = Vector2(0, 1)
		if not player.trepar.activa(): return
		st.y = maxf(st.y, player.global_position.y)
		for k in ["hl", "hr"]:
			var q: Vector3 = player.trepar.pos[k]
			st.n += 1
			if absf(q.y - 3.06) < 0.01:
				st.canto += 1
				continue
			var ok := false
			for a in range(roundi(q.x / Trepar.CEL.x) - 1, roundi(q.x / Trepar.CEL.x) + 2):
				for b in range(roundi(q.y / Trepar.CEL.y) - 1, roundi(q.y / Trepar.CEL.y) + 2):
					var g := Trepar.sitio(a, b, n, q)
					ok = ok or (g != Vector3.INF and g.distance_to(q) < 0.02)
			if not ok: st.mal += 1, 420, func(): return player.global_position.y > 5.0)
	check("Escalando: las manos van a grietas de la pared o a cantos (%d fuera de %d; %d en el canto)" % [st.mal, st.n, st.canto], st.n > 60 and st.mal == 0, "")
	check("Escalando: sube (%.1f m) y no aparece ninguna pieza nueva" % st.y, st.y > 3.0 and get_tree().get_node_count() <= antes + 2, "%d %d" % [antes, get_tree().get_node_count()])
	muro.queue_free(); canto.queue_free()
	await frames(2)
