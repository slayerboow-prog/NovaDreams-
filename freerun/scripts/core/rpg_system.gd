class_name RpgSystem
extends Node
## Progresión RPG en partida (lo une todo sin duplicar el controlador del jugador):
##   · Vida: daño por caídas según la velocidad del impacto y cómo se cae; lesiones temporales;
##     a 0 = GAME OVER (se pierde la puntuación en riesgo; nivel, XP y récords se conservan).
##   · Resistencia: el sprint la gasta; agotado, no se puede esprintar hasta recuperarla.
##   · Concentración: energía para el FOCUS MODE (tiempo más lento con el sistema de cámara lenta
##     del juego, más margen de recepción y de giro).
##   · Experiencia: trucos, combos, recepciones perfectas, recorridos, descubrimientos,
##     coleccionables y desafíos diarios.
##   · Puntuación: la de la sesión está EN RIESGO hasta llegar a una zona segura o terminar un
##     recorrido; entonces pasa a la GUARDADA (permanente).
## Con Settings.rpg_survival = false no hay daño, ni agotamiento, ni game over (solo progresión).

signal vitals_changed
var _vit_sig := Vector4i(-1, -1, -1, -1)
signal xp_gained(amount: int, reason: String)
signal game_over

const SAFE_IMPACT := 6.0           # m/s de caída sin daño (~1,8 m)
const DMG_K := 3.0                 # daño = DMG_K · (impacto − SAFE_IMPACT)^1,5 · modificadores
const REST_DELAY := 3.0            # s quieto para empezar a recuperar vida
const REST_REGEN := 2.0            # vida/s descansando
const SAFE_REGEN := 15.0           # vida/s en zona segura
const INJURY_HEAL := 1.0 / 90.0    # la lesión se cura sola en 90 s (x4 en zona segura)
const SPRINT_DRAIN := 9.0          # resistencia/s esprintando
const WALL_DRAIN := 14.0           # resistencia/s en carrera por pared o trepando
const STAMINA_DELAY := 0.8
const COURSE_DRAIN_MULT := 0.5    # en circuitos: la resistencia se gasta a la mitad
var force_in_course := false      # solo pruebas: como si hubiera un circuito en marcha
const EXHAUST_BACK := 0.3          # agotado: vuelve a esprintar al recuperar el 30 %
const FOCUS_MIN := 20.0            # energía mínima para activarlo
const FOCUS_DRAIN := 22.0          # energía/s (tiempo real) con el Focus activo
const FOCUS_PERFECT := 8.0         # energía por recepción perfecta
const GAME_OVER_DELAY := 1.4

var game: Node
var player: PlayerController
var combo: ComboSystem
var collectibles: Collectibles

var health := 100.0
var focus := 100.0
var stamina := 100.0
var injury := 0.0                 # 0..1
var exhausted := false
var focus_active := false
var banked_base := 0              # combo.total_score ya consolidado (lo de encima está en riesgo)
var saved_score_session := 0
var last_safe := {}
var in_safe := false
var _rest_t := 0.0
var _stam_t := 0.0
var _go_t := -1.0
var _last_injury_applied := -1.0
var _tune_dirty := true

func setup(g: Node) -> void:
	game = g
	player = g.player
	combo = g.combo
	SaveData.progress_changed.connect(_on_progress_changed)
	player.landed.connect(_on_landed)
	player.bailed.connect(_on_bailed)
	player.move_performed.connect(_on_move)
	player.respawned.connect(_on_respawned)
	combo.combo_banked.connect(_on_banked)
	if g.course_tracker:
		g.course_tracker.course_finished.connect(_on_course)
	player.skill_check = func(id: String) -> bool: return (not Settings.rpg_skill_locks and not Skills.DOMINIO.has(id)) or Skills.unlocked(SaveData.progress, id)
	player.bloqueado.connect(func(id: String): g.ui.popup("%s: llevas %s" % [String(Skills.TREE[id][0]).to_upper(), Skills.missing(p(), id).trim_prefix("Necesita: ")], Color(1, 0.8, 0.4)))
	collectibles = Collectibles.new()
	collectibles.name = "Collectibles"
	g.add_child(collectibles)
	collectibles.setup(g.level_info, player, SaveData.progress.collected)
	collectibles.collected.connect(_on_collected)
	collectibles.healed.connect(func(a, _p): heal(a, true); _snd("heal", 0.8))
	full_restore()
	_apply_tuning()

func p() -> Dictionary:
	return SaveData.progress

func max_health() -> float:
	return Progression.max_health(p())

func max_focus() -> float:
	return Progression.max_focus(p())

func max_stamina() -> float:
	return Progression.max_stamina(p())

func temp_score() -> int:
	return maxi(combo.total_score - banked_base, 0) + combo.current_value()

func saved_score() -> int:
	return int(SaveData.get_record("saved_score", 0))

func full_restore() -> void:
	health = max_health()
	focus = max_focus()
	stamina = max_stamina()
	exhausted = false
	vitals_changed.emit()

# ------------------------------------------------------------------ atributos -> jugador

func _on_progress_changed() -> void:
	if collectibles and collectibles.ready_:
		collectibles.resync()
	health = minf(health, max_health())
	focus = minf(focus, max_focus())
	stamina = minf(stamina, max_stamina())
	_apply_tuning()

func _apply_tuning() -> void:
	var t := Progression.tuned(p(), injury if Settings.rpg_survival else 0.0)
	if focus_active:
		t.perfect_angle *= 1.35                    # Focus: más margen de recepción y de giro
		t.clean_angle *= 1.25
		t.roll_window *= 1.3
	player.t = t
	var locks := Settings.rpg_skill_locks
	player.tricks.skill_max_flips = Skills.max_flips(p()) if locks else 0
	player.tricks.lock_flip_twist = locks and not Skills.unlocked(p(), "flip_twist")
	combo.score_mult = Progression.combo_mult(p())
	combo.grace_mult = Progression.combo_grace_mult(p())
	_last_injury_applied = injury

# ------------------------------------------------------------------ experiencia

func add_xp(amount: int, reason: String) -> void:
	if amount <= 0:
		return
	var ups := SaveData.add_xp(amount)
	SaveData.add_coins_from_xp(amount)
	if BattlePass.add_xp(amount) > 0 and game.ui:
		game.ui.popup("PASE: ¡NIVEL %d!  Recompensa en Tienda → PASE" % BattlePass.tier(), Color(1.0, 0.85, 0.2))
	xp_gained.emit(amount, reason)
	if ups > 0:
		_snd("levelup", 1.0)
		if game.ui:
			game.ui.popup("¡NIVEL %d!  +%d puntos de atributo  (pausa → Atleta)" % [int(p().level), ups * Progression.POINTS_PER_LEVEL], Color(0.75, 0.6, 1.0))
		full_restore()

func _on_move(move_name: String, quality: float, info: Dictionary) -> void:
	if info.get("penalty", false) or quality <= 0.0:
		return
	add_xp(Progression.xp_for_move(ComboSystem.base_points(move_name, info)), "")
	var n := move_name.to_lower()
	SaveData.add_stat("moves_total")
	if int(info.get("twist_halves", 0)) >= 4:
		SaveData.add_stat("twists_720")
	if n.contains("flip") or n.contains("full") or n.contains("cork") or n.contains("salto") or n.contains("layout"):
		SaveData.add_stat("flips_total")
		_daily("flips")
	if n.ends_with("vault"):
		_daily("vaults")
	if move_name in ["Bar Swing", "Bar Catch", "Giant Swing", "Back Giant", "Lache", "Fly Away", "Pirouette", "Muscle Up", "Pullover", "Leg Cut", "Leg Cut Back", "Front Stride Circle", "Sole Circle Shoot", "Bar Handstand", "Bar Kip", "Hip Circle", "Underswing", "Cast"]:
		_daily("bars")

func _on_banked(points: int, _summary: Dictionary) -> void:
	if points <= 0:
		return
	add_xp(Progression.xp_for_points(points), "combo")
	_daily("combo", points, true)

func _on_course(r: Dictionary) -> void:
	var id := String(r.get("id", ""))
	var first: bool = not p().courses.has(id)
	p().courses[id] = int(p().courses.get(id, 0)) + 1
	add_xp(Progression.XP_COURSE * (2 if first else 1), "recorrido")
	SaveData.add_stat("courses_done")
	_daily("course")
	consolidate("Recorrido completado")

func _on_collected(kind: String, _id: String, _pos: Vector3) -> void:
	_snd("pickup", 0.9, {"fragment": 1.0, "crystal": 1.15, "core": 0.85}[kind])
	add_xp(int(Progression.XP_COLLECT[kind]), {"fragment": "fragmento", "crystal": "cristal", "core": "núcleo"}[kind])
	SaveData.add_stat("collected_" + kind)
	_daily("collect")
	SaveData.save()

func _daily(type: String, amount := 1, absolute := false) -> void:
	for c in Challenges.progress(p(), type, amount, absolute):
		SaveData.add_stat("daily_done")
		if game.ui:
			game.ui.popup("DESAFÍO DIARIO COMPLETADO: %s  (+%d XP)" % [Challenges.text(c), int(c.xp)], Color(1, 0.85, 0.3))
		add_xp(int(c.xp), "desafío")

## Zona descubierta por primera vez (cerca de la aparición de un distrito)
func _check_discovery(pos: Vector3) -> void:
	if OriginsRun.active:
		return                                   # en una región de ORIGINS no está la ciudad
	var sp: Dictionary = game.level_info.get("spawns", {})
	for k in sp:
		if p().discovered.has(k):
			continue
		if (sp[k][0] as Vector3).distance_to(pos) < 20.0:
			p().discovered[k] = true
			SaveData.add_stat("discovered")
			if game.ui:
				game.ui.popup("ZONA DESCUBIERTA: %s  (+%d XP)" % [String(k).to_upper().replace("_", " "), Progression.XP_DISCOVER], Color(0.5, 0.9, 1.0))
			add_xp(Progression.XP_DISCOVER, "descubrimiento")

# ------------------------------------------------------------------ salud y daño

## Daño de un aterrizaje (0 si no hace daño). Público para las pruebas.
func landing_damage(r: Dictionary) -> float:
	var v := float(r.get("impact", 0.0))
	if v <= SAFE_IMPACT and r.get("quality", "") != "crash":
		return 0.0
	var d := DMG_K * pow(maxf(v - SAFE_IMPACT, 0.0), 1.5)
	var q := String(r.get("quality", "clean"))
	if r.get("rolled", false):
		d *= 0.35                                  # rodar absorbe la mayor parte
	elif q == "perfect":
		d *= 0.8
	elif q == "sloppy":
		d *= 1.2
	if r.get("hard", false):
		d *= 1.3
	if q == "crash":
		d = maxf(d * 1.6, 15.0)                    # caer de mala manera siempre duele
	return d * Progression.damage_mult(p())

func damage(amount: float, reason := "") -> void:
	if amount <= 0.0 or not Settings.rpg_survival or _go_t >= 0.0:
		return
	if game.mode and game.mode.is_comp():
		return                                     # competitivo: sin daño
	health = maxf(health - amount, 0.0)
	_rest_t = 0.0
	_snd("hurt", clampf(amount / 40.0, 0.4, 1.0))
	if amount >= 30.0:
		injury = clampf(injury + amount / 90.0, 0.0, 1.0)
		if game.ui:
			game.ui.popup("LESIÓN: corres y saltas menos un rato (descansa o ve a una zona segura)", Color(1, 0.55, 0.4))
		_apply_tuning()
	SaveData.add_stat("damage_taken", int(amount))
	Settings.vibrate(int(clampf(amount * 3.0, 30.0, 120.0)))
	vitals_changed.emit()
	if health <= 0.0:
		_go_t = GAME_OVER_DELAY
		combo.bail()
		var lost := temp_score()
		combo.total_score = banked_base             # se pierde la puntuación en riesgo
		SaveData.add_stat("game_overs")
		if game.ui:
			game.ui.popup("GAME OVER  ·  pierdes %d puntos en riesgo (nivel y récords se conservan)" % lost, Color(1, 0.3, 0.3))
		game_over.emit()

func heal(amount: float, cure_injury := false) -> void:
	health = minf(health + amount, max_health())
	if cure_injury and injury > 0.0:
		injury = maxf(injury - 0.5, 0.0)
		_apply_tuning()
	vitals_changed.emit()

func _on_landed(r: Dictionary) -> void:
	var d := landing_damage(r)
	if d > 0.0:
		damage(d, "caída")
	if r.get("quality", "") == "perfect" and not (r.get("trick", {}) as Dictionary).is_empty():
		focus = minf(focus + FOCUS_PERFECT, max_focus())
		add_xp(Progression.XP_PERFECT, "perfecto")
		SaveData.add_stat("perfect_landings")
		_daily("perfect")
	# Dominar el doble mortal: cada doble sin tirabuzón que cae limpio cuenta para el doble con tirabuzón
	var tk: Dictionary = r.get("trick", {})
	if r.get("quality", "") in ["perfect", "clean"] and maxi(absi(int(tk.get("flips", 0))), absi(int(tk.get("rolls", 0)))) >= 2 and int(tk.get("twist_halves", 0)) == 0:
		var antes := Skills.dominio("double_twist")
		SaveData.add_stat("dobles_limpios")
		var ahora := Skills.dominio("double_twist")
		if ahora > antes and not SaveData.progress.get("unlock_all", false):
			game.ui.popup("DESBLOQUEADO: DOBLE MORTAL CON TIRABUZÓN" if ahora == int(Skills.DOMINIO.double_twist[1]) else "DOBLE MORTAL %d/%d" % [ahora, Skills.DOMINIO.double_twist[1]], Color(0.5, 1, 0.65))
	var drop := float(r.get("drop", 0.0))
	if health > 0.0 and drop > float(SaveData.get_record("max_drop", 0.0)):
		SaveData.submit_record("max_drop", drop)
	var air := float(r.get("air_time", 0.0))
	if air > float(SaveData.get_record("max_air", 0.0)):
		SaveData.submit_record("max_air", air)

func _on_bailed(reason: String) -> void:
	if not reason in ["landing", "derrumbe"]:      # (el derrumbe quita lo suyo: Derrumbe.enlazar)
		damage(12.0, reason)                       # golpe contra algo (no la caída, ya contada)

func _on_respawned() -> void:
	if _go_t < 0.0 and health <= 0.0:
		full_restore()

# ------------------------------------------------------------------ puntuación

## La puntuación en riesgo pasa a la guardada (zona segura o recorrido terminado)
func consolidate(why: String) -> void:
	combo.bank()
	var gain := combo.total_score - banked_base
	if gain <= 0:
		return
	banked_base = combo.total_score
	saved_score_session += gain
	var tot := saved_score() + gain
	SaveData.records["saved_score"] = tot
	SaveData.save()
	if game.ui:
		game.ui.popup("%s: +%d puntos GUARDADOS (total %d)" % [why, gain, tot], Color(0.45, 1.0, 0.6))

# ------------------------------------------------------------------ Focus

func toggle_focus() -> void:
	if focus_active:
		set_focus(false)
	elif focus >= FOCUS_MIN and not (game.mode and game.mode.is_comp()):
		set_focus(true)
	elif game.ui:
		game.ui.popup("Concentración insuficiente para el FOCUS", Color(0.6, 0.8, 1.0))

func set_focus(v: bool) -> void:
	if v == focus_active:
		return
	focus_active = v
	if v:
		_snd("focus", 0.8)
		SaveData.add_stat("focus_uses")
	_apply_tuning()
	vitals_changed.emit()

# ------------------------------------------------------------------ bucle

func _process(dt: float) -> void:
	if game == null or game.paused or game.in_menu:
		return
	var real_dt := dt / maxf(Engine.time_scale, 0.01)
	var S := PlayerController.State
	var surv := Settings.rpg_survival
	var pos := player.global_position
	# Game over: tras el golpe, reaparece en la última zona segura con todo recuperado
	if _go_t >= 0.0:
		_go_t -= real_dt
		if _go_t < 0.0:
			if not last_safe.is_empty():
				game.place_player_at((last_safe.pos as Vector3) + Vector3.UP * 0.1, player.spawn_facing)
			else:
				game.respawn_player()
			injury = 0.3
			full_restore()
			_apply_tuning()
		return
	# Zona segura
	var z := collectibles.safe_zone_at(pos)
	var was := in_safe
	in_safe = not z.is_empty()
	if in_safe:
		last_safe = z
		if not was:
			consolidate("Zona segura")
		health = minf(health + SAFE_REGEN * real_dt, max_health())
		focus = minf(focus + Progression.focus_regen(p()) * 2.0 * real_dt, max_focus())
	# Descanso: quieto en el suelo recupera vida poco a poco
	if player.state == S.GROUND and player.speed() < 0.3:
		_rest_t += real_dt
		if _rest_t > REST_DELAY:
			health = minf(health + REST_REGEN * real_dt, max_health())
	else:
		_rest_t = 0.0
	# Lesión: se cura con el tiempo (más rápido en zona segura o descansando)
	if injury > 0.0:
		injury = maxf(injury - INJURY_HEAL * real_dt * (4.0 if in_safe else (2.0 if _rest_t > REST_DELAY else 1.0)), 0.0)
		if absf(injury - _last_injury_applied) > 0.05 or (injury == 0.0 and _last_injury_applied > 0.0):
			_apply_tuning()
	# Resistencia
	var spd := player.speed()
	var draining := false
	# En los circuitos (recorridos cronometrados, también los generados) se corre casi todo el
	# tiempo: la resistencia se gasta a la mitad. Aun así, los circuitos largos (Normal, Difícil,
	# Experto) piden subir RESISTENCIA (Progression.COURSE_REQ) para no agotarse.
	var tr = game.get("course_tracker")
	var dm := COURSE_DRAIN_MULT if force_in_course or (tr != null and int(tr.active) >= 0) else 1.0
	if surv:
		if player.state == S.GROUND and spd > player.t.run_speed + 0.8:
			stamina -= SPRINT_DRAIN * dm * real_dt
			draining = true
		elif player.state in [S.WALLRUN, S.WALLCLIMB]:
			stamina -= WALL_DRAIN * dm * real_dt
			draining = true
	if draining:
		_stam_t = 0.0
		if stamina <= 0.0:
			stamina = 0.0
			if not exhausted and game.ui:
				game.ui.popup("AGOTADO: sin sprint hasta recuperar resistencia", Color(1, 0.8, 0.35))
			exhausted = true
	else:
		_stam_t += real_dt
		if _stam_t > STAMINA_DELAY:
			stamina = minf(stamina + Progression.stamina_regen(p()) * real_dt, max_stamina())
	if exhausted and stamina >= max_stamina() * EXHAUST_BACK:
		exhausted = false
	if not surv:
		stamina = max_stamina()
		exhausted = false
	player.sprint_allow = 0.0 if exhausted else 1.0
	# Concentración
	if focus_active:
		focus -= FOCUS_DRAIN * real_dt
		if focus <= 0.0:
			focus = 0.0
			set_focus(false)
	else:
		focus = minf(focus + Progression.focus_regen(p()) * real_dt, max_focus())
	_check_discovery(pos)
	# El panel solo se redibuja si algo visible ha cambiado (antes, cada fotograma).
	var sig := Vector4i(int(health), int(200.0 * stamina / maxf(max_stamina(), 1.0)), int(200.0 * focus / maxf(max_focus(), 1.0)), int(exhausted))
	if sig != _vit_sig:
		_vit_sig = sig
		vitals_changed.emit()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F:
		toggle_focus()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_C and game.ui and not game.paused:
		game.ui.open_athlete()          # C: ventana de atributos (se cierra con C, Esc o la X)

func _snd(name: String, vol := 1.0, pitch := 1.0) -> void:
	var fb := game.get_node_or_null("Feedback")
	if fb:
		fb.play(name, vol, pitch)
