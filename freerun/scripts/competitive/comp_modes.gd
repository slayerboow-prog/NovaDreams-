class_name CompModes
extends RefCounted
## Modos 1 vs 1 del CUP SYSTEM. Se enchufan al mismo sistema de modos que el resto del juego
## (GameModes.Base): mismo PlayerController, mismos controles, misma física. El rival es un
## RivalAthlete (otro atleta igual que el tuyo) en una posición gemela: mismas condiciones.
##
## Fases: "countdown" (3-2-1, nadie se mueve) → "play" → "done" (resultado enviado a Cups).

static func create(mode_id: String) -> CompBase:
	match mode_id:
		"race": return Race.new()
		"freestyle": return Battle.new()
	return Flip.new()


class CompBase:
	extends GameModes.Base
	var tier := 1
	var opp := {}                          # {name, cups, skill, seed, title, emblem}
	var rival: RivalAthlete
	var phase := "countdown"
	var phase_t := 0.0
	var elapsed := 0.0
	var my_score := 0.0
	var opp_score := 0.0
	var result := ""                       # "win" | "loss" | "draw" | "no_contest"
	var end_reason := ""
	var events: Array = []                 # [texto, color] para el HUD competitivo
	const COUNTDOWN := 3.0
	# Online: rival real por el canal en tiempo real de la partida
	var online := false
	var match_id := ""
	var channel: Node
	var send_t := 0.0
	var play_rx := false                   # ya ha llegado algo del rival durante el juego
	const SEND_EVERY := 0.125
	const DROP_TIME := 6.0

	func configure(tier_: int, opp_: Dictionary) -> void:
		tier = tier_
		opp = opp_

	## Posición de salida (0 o 1). Online, el servidor da a cada jugador un lado distinto.
	func me_slot() -> int:
		return clampi(int(opp.get("side", 0)), 0, 1)

	func opp_slot() -> int:
		return 1 - me_slot()

	func is_comp() -> bool:
		return true

	func start() -> void:
		super.start()
		phase = "countdown"
		phase_t = 0.0
		elapsed = 0.0
		rival = RivalAthlete.new()
		rival.name = "Rival"
		game.add_child(rival)
		rival.setup(game, String(opp.get("name", "RIVAL")), float(opp.get("skill", 0.5)), int(opp.get("seed", 1)))
		rival.frozen = true
		match_id = String(opp.get("match_id", ""))
		online = bool(opp.get("online", false)) and match_id != ""
		if online:
			rival.set_remote()
			channel = Online.open_channel(match_id)
			channel.message.connect(_on_net)
		rival.move_done.connect(_on_rival_move)
		rival.landed.connect(_on_rival_land)
		rival.bailed.connect(_on_rival_bail)
		_place_both()
		game.router.enabled = false
		Cups.begin_match(summary_base())

	func stop() -> void:
		if channel:
			channel.close()
			channel.queue_free()
			channel = null
		if rival:
			rival.queue_free()
			rival = null
		if game and game.router:
			game.router.enabled = true

	func _place_both() -> void:
		pass

	func summary_base() -> Dictionary:
		var s := {"mode": id, "tier": tier, "opp_name": String(opp.get("name", "")), "opp_cups": int(opp.get("cups", 0)),
			"duration": elapsed, "my_score": my_score, "opp_score": opp_score, "progress": progress()}
		if match_id != "":
			s["match_id"] = match_id
			s["online"] = online
		return s

	# --- red
	func _net_tick(dt: float) -> void:
		if not online or channel == null:
			return
		send_t -= dt
		if send_t <= 0.0:
			send_t = SEND_EVERY
			channel.broadcast("s", {"pose": Online.pack_pose(game.player, game.rig), "st": net_payload(), "ph": phase})
		if phase == "play":
			var now := Time.get_ticks_msec() / 1000.0
			var last: float = channel.last_rx
			if (last > 0.0 and now - last > DROP_TIME) or (last <= 0.0 and elapsed > DROP_TIME * 2.0):
				event("Conexión con el rival perdida", Color(1, 0.5, 0.4))
				opponent_disconnected()

	func _on_net(ev: String, p: Dictionary) -> void:
		if ev != "s" or rival == null:
			return
		var pose = p.get("pose", [])
		if typeof(pose) == TYPE_ARRAY:
			rival.push_pose(pose)
		var st = p.get("st", {})
		if typeof(st) == TYPE_DICTIONARY and phase == "play":
			net_state(st)

	## Estado propio que ve el rival (marcador, rondas, checkpoints)
	func net_payload() -> Dictionary:
		return {}

	func net_state(_d: Dictionary) -> void:
		pass

	func tick(dt: float) -> void:
		phase_t += dt
		_net_tick(dt)
		match phase:
			"countdown":
				if phase_t >= COUNTDOWN:
					phase = "play"
					phase_t = 0.0
					game.router.enabled = true
					rival.frozen = false
					on_play_start()
			"play":
				elapsed += dt
				play_tick(dt)

	func countdown_value() -> int:
		return ceili(COUNTDOWN - phase_t) if phase == "countdown" else 0

	func on_play_start() -> void:
		pass

	func play_tick(_dt: float) -> void:
		pass

	func progress() -> float:
		return 0.0

	func event(text: String, col := Color.WHITE) -> void:
		events.push_front([text, col])
		if events.size() > 4:
			events.pop_back()
		if game and game.ui:
			game.ui.popup(text, col)

	## Termina la partida: el resultado se valida y se aplica en Cups (game.comp_finished)
	func finish(res: String, reason := "") -> void:
		if phase == "done":
			return
		phase = "done"
		result = res
		end_reason = reason
		finished = true
		if rival:
			rival.frozen = true
		game.router.enabled = false
		var s := summary_base()
		s["result"] = res
		s["duration"] = elapsed
		game.comp_finished(self, s)

	## El rival se ha desconectado (online). Si la partida iba avanzada, gana el que queda; si
	## acababa de empezar, no cuenta (nadie gana copas por una desconexión temprana).
	func opponent_disconnected() -> void:
		if phase == "done":
			return
		if progress() >= 0.5:
			finish("win", "rival desconectado")
		else:
			phase = "done"
			result = "no_contest"
			end_reason = "rival desconectado al principio: no cuenta"
			finished = true
			Cups.cancel_pending()
			game.comp_finished(self, {})

	func on_respawn() -> void:
		pass

	func _on_rival_move(_n: String, _q: float, _i: Dictionary) -> void:
		pass

	func _on_rival_land(_r: Dictionary) -> void:
		pass

	func _on_rival_bail(_r: String) -> void:
		pass

	func hud() -> Dictionary:
		return {}

	func status_text() -> String:
		return ""

	func record_key() -> String:
		return "comp_" + id

	func on_combo_banked(_points: int) -> void:
		pass

	func tier_name() -> String:
		return CompData.TIERS[tier].name

	func venue_name() -> String:
		return ""


# ------------------------------------------------------------------ FLIP CHALLENGE

class Flip:
	extends CompBase
	const ROUNDS := 3
	const ROUND_T := 20.0
	const BETWEEN := 2.6
	var surface := {}
	var round_i := 0
	var round_t := 0.0
	var between_t := -1.0
	var mine := {}                         # intento de esta ronda (vacío = aún no)
	var theirs := {}
	var my_rounds: Array = []
	var opp_rounds: Array = []
	var targets: Array[Node3D] = []
	var my_air := false

	func _init() -> void:
		id = "flip"

	func venue_name() -> String:
		return "Torres gemelas · " + String(surface.get("name", ""))

	func start() -> void:
		surface = CompData.surface_by_tier(tier)
		super.start()
		_build_targets()
		round_i = 0
		_reset_round()

	func stop() -> void:
		for t in targets:
			if is_instance_valid(t):
				t.queue_free()
		targets.clear()
		super.stop()

	func target_of(side: int) -> Vector3:
		return Vector3(CompData.tower_x(surface, side), 0.0, CompData.FLIP_TARGET_Z)

	func tower_spawn(side: int) -> Vector3:
		return Vector3(CompData.tower_x(surface, side), CompData.TOWER_H + 0.1, CompData.FLIP_Z - 1.2)

	func _place_both() -> void:
		game.place_player_at(tower_spawn(me_slot()), Vector3.BACK)
		rival.place(tower_spawn(opp_slot()), Vector3.BACK)

	const TARGET_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 accent = vec3(1.0, 0.54, 0.16);
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d > 1.0) discard;
	float a = 0.0;
	vec3 c = vec3(1.0);
	// anillos: borde exterior blanco, banda de color, anillo blanco, diana roja
	if (d > 0.92) { c = vec3(1.0); a = 0.95; }
	else if (d > 0.62) { c = accent * 0.35; a = 0.55; }
	else if (d > 0.56) { c = vec3(1.0); a = 0.95; }
	else if (d > 0.3) { c = accent; a = 0.92; }
	else if (d > 0.24) { c = vec3(1.0); a = 0.95; }
	else { c = vec3(1.0, 0.22, 0.2); a = 0.95; }
	// onda que sale del centro
	float w = fract(TIME * 0.6);
	float ring = smoothstep(0.04, 0.0, abs(d - w)) * (1.0 - w);
	c = mix(c, vec3(1.0), ring * 0.8);
	a = max(a, ring * 0.7);
	// marcas en cruz
	vec2 q = abs(UV - vec2(0.5));
	if ((q.x < 0.006 || q.y < 0.006) && d > 0.62 && d < 0.92) { c = vec3(1.0); a = 0.8; }
	ALBEDO = c;
	ALPHA = a;
}
"""

	func _build_targets() -> void:
		var sh := Shader.new()
		sh.code = TARGET_SHADER
		for side in 2:
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(3.4, 3.4)
			mi.mesh = pm
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = target_of(side) + Vector3.UP * 0.04
			game.add_child(mi)
			targets.append(mi)

	func _reset_round() -> void:
		mine = {}
		theirs = {}
		round_t = 0.0
		between_t = -1.0
		my_air = false

	func on_play_start() -> void:
		_start_round()

	func _start_round() -> void:
		_reset_round()
		_place_both()
		event("RONDA %d / %d" % [round_i + 1, ROUNDS], Color(1, 0.85, 0.35))
		if online:
			return
		var trick := rival.pick_flip_trick(true)
		if trick == "double_back":
			trick = "triple" if rival.skill > 0.85 and rival.rng.randf() < 0.35 else "double"
		# En asfalto el rival arriesga menos (como haría una persona)
		if int(surface.tier) == 2 and trick in ["double", "triple"] and rival.rng.randf() > rival.skill:
			trick = "full"
		var err_p := lerpf(0.38, 0.06, rival.skill)
		var late := rival.rng.randf_range(0.25, 0.5) if rival.rng.randf() < err_p else 0.0
		rival.set_pilot("flip", {"wait": rival.rng.randf_range(1.2, 4.0), "trick": trick, "dir": Vector3.BACK, "late": late})

	func play_tick(dt: float) -> void:
		if between_t >= 0.0:
			between_t -= dt
			if between_t < 0.0:
				round_i += 1
				if round_i >= ROUNDS:
					_finish_match()
				else:
					_start_round()
			return
		round_t += dt
		if game.player.state == PlayerController.State.AIR:
			my_air = true
		if round_t >= ROUND_T:
			if mine.is_empty():
				mine = {"score": CompJudge.NO_ATTEMPT, "name": "Sin intento", "quality": "-"}
				event("Tiempo: intento nulo", Color(1, 0.5, 0.4))
			if theirs.is_empty() and (not online or round_t >= ROUND_T + 5.0):
				theirs = {"score": CompJudge.NO_ATTEMPT, "name": "Sin intento", "quality": "-"}
		if not mine.is_empty() and not theirs.is_empty():
			_end_round()

	func on_land(r: Dictionary) -> void:
		if phase != "play" or between_t >= 0.0 or not mine.is_empty():
			return
		var p: Vector3 = game.player.global_position
		if p.y > 1.0:
			return                                # aún en la torre o en la escalera
		mine = CompJudge.flip_score(r, surface, p, target_of(me_slot()))
		event("TÚ: %s · %s · %.1f" % [MoveNames.es(mine.name), _qname(mine.quality), mine.score],
			Color(0.45, 1.0, 0.75) if mine.quality in ["perfect", "clean"] else Color(1, 0.6, 0.4))

	func _on_rival_land(r: Dictionary) -> void:
		if phase != "play" or between_t >= 0.0 or not theirs.is_empty():
			return
		var p := rival.position_now()
		if p.y > 1.0:
			return
		theirs = CompJudge.flip_score(r, surface, p, target_of(opp_slot()))
		event("%s: %s · %s · %.1f" % [rival.display_name, MoveNames.es(theirs.name), _qname(theirs.quality), theirs.score],
			Color(1.0, 0.55, 0.5))

	static func _qname(q: String) -> String:
		return {"perfect": "PERFECTO", "clean": "LIMPIO", "sloppy": "FORZADO", "crash": "CAÍDA"}.get(q, q)

	func net_payload() -> Dictionary:
		var mini_of := func(x: Dictionary) -> Dictionary: return {"n": String(x.get("name", "")), "q": String(x.get("quality", "")), "s": float(x.get("score", 0.0))}
		return {"att": my_rounds.map(mini_of), "cur": mini_of.call(mine) if not mine.is_empty() else {}, "ri": round_i}

	func net_state(d: Dictionary) -> void:
		if not theirs.is_empty() or between_t >= 0.0:
			return
		var att: Array = d.get("att", [])
		var x: Dictionary = {}
		if att.size() > round_i:
			x = att[round_i]
		elif int(d.get("ri", -1)) == round_i and typeof(d.get("cur")) == TYPE_DICTIONARY and not (d.cur as Dictionary).is_empty():
			x = d.cur
		if x.is_empty():
			return
		theirs = {"name": String(x.get("n", "")), "quality": String(x.get("q", "")), "score": clampf(float(x.get("s", 0.0)), -10.0, 25.0)}
		event("%s: %s · %s · %.1f" % [String(opp.get("name", "")), MoveNames.es(theirs.name), _qname(theirs.quality), theirs.score], Color(1.0, 0.55, 0.5))

	func _end_round() -> void:
		my_rounds.append(mine)
		opp_rounds.append(theirs)
		my_score = snappedf(my_score + float(mine.score), 0.1)
		opp_score = snappedf(opp_score + float(theirs.score), 0.1)
		var a := float(mine.score)
		var b := float(theirs.score)
		event("Ronda %d: %.1f – %.1f  %s" % [round_i + 1, a, b, "· ganas tú" if a > b else ("· gana el rival" if b > a else "· empate")],
			Color(1, 0.9, 0.4))
		between_t = BETWEEN

	func _finish_match() -> void:
		if absf(my_score - opp_score) < 0.05:
			finish("draw", "misma nota total")
		else:
			finish("win" if my_score > opp_score else "loss")

	func on_respawn() -> void:
		# Reaparecer antes de saltar: vuelve a la torre (el intento sigue abierto)
		pass

	func progress() -> float:
		return clampf((float(round_i) + (0.5 if not mine.is_empty() else 0.0)) / ROUNDS, 0.0, 1.0)

	func hud() -> Dictionary:
		var center := "RONDA %d/%d" % [mini(round_i + 1, ROUNDS), ROUNDS]
		var sub := "%d s" % ceili(maxf(ROUND_T - round_t, 0.0)) if between_t < 0.0 and phase == "play" else ""
		return {"left": "%.1f" % my_score, "right": "%.1f" % opp_score, "center": center, "sub": sub,
			"rounds_me": my_rounds.map(func(x): return float(x.score)), "rounds_opp": opp_rounds.map(func(x): return float(x.score)),
			"rounds": ROUNDS}

	func status_text() -> String:
		return "FLIP CHALLENGE · %s · salta desde tu torre y cae en la diana" % String(surface.get("name", ""))


# ------------------------------------------------------------------ RACE

class Race:
	extends CompBase
	var circuit := {}
	var gates: Array = []
	var gate_nodes: Array[Node3D] = []
	var my_next := 0
	var opp_next := 0
	var my_time := 0.0
	var opp_time := 0.0
	var first_finish_t := -1.0
	var limit := 120.0
	const AFTER_FIRST := 15.0
	const FALL_Y := -1.5

	func _init() -> void:
		id = "race"

	func venue_name() -> String:
		return String(circuit.get("name", ""))

	func start() -> void:
		circuit = CompData.circuit_by_tier(tier)
		gates = circuit.gates
		limit = maxf(90.0, CompData.path_length(circuit) / 3.0)
		super.start()
		_build_gates()
		_update_gates()

	func stop() -> void:
		for g in gate_nodes:
			if is_instance_valid(g):
				g.queue_free()
		gate_nodes.clear()
		if ring and is_instance_valid(ring):
			ring.queue_free()
		ring = null
		super.stop()

	func _place_both() -> void:
		var d: Vector3 = circuit.dir
		game.place_player_at(circuit.start[me_slot()], d)
		rival.place(circuit.start[opp_slot()], d)

	func on_play_start() -> void:
		var path: Array = circuit.path
		if not online:
			rival.set_pilot("race", {"route": path})
		event("¡YA!", Color(0.5, 1, 0.7))

	var gate_mats: Array = []             # [material de luz de cada arco]
	var ring: MeshInstance3D

	## Arcos de checkpoint con la identidad de la arena: pilonos oscuros con franja de luz,
	## pancarta con el número y la meta a cuadros. El siguiente se ilumina en verde y tiene un
	## anillo en el suelo que late. Sin colisión (no estorban).
	func _build_gates() -> void:
		var frame := StandardMaterial3D.new()
		frame.albedo_color = Color("1a2133")
		frame.metallic = 0.6
		frame.roughness = 0.5
		var banner := StandardMaterial3D.new()
		banner.albedo_color = Color("0d1426")
		var white := StandardMaterial3D.new()
		white.albedo_color = Color("eef1f6")
		white.emission_enabled = true
		white.emission = Color("eef1f6")
		white.emission_energy_multiplier = 0.4
		var black := StandardMaterial3D.new()
		black.albedo_color = Color("10131a")
		var font := ArenaStyle.font("display")
		var R := CompData.GATE_R
		for i in gates.size():
			var g := Node3D.new()
			var pos: Vector3 = gates[i]
			g.position = pos
			var prev: Vector3 = circuit.start[0] if i == 0 else gates[i - 1]
			var dir := pos - prev
			dir.y = 0.0
			g.rotation.y = atan2(dir.x, dir.z)
			var last := i == gates.size() - 1
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color("22d3ee")
			lm.emission_enabled = true
			lm.emission = Color("22d3ee")
			lm.emission_energy_multiplier = 0.6
			gate_mats.append(lm)
			for sx in [-1.0, 1.0]:
				_gbox(g, Vector3(sx * R, 1.75, 0), Vector3(0.34, 3.5, 0.34), frame)
				_gbox(g, Vector3(sx * R, 0.12, 0), Vector3(0.7, 0.24, 0.7), frame)
				for face in [-1.0, 1.0]:
					_gbox(g, Vector3(sx * R, 1.75, face * 0.18), Vector3(0.1, 3.0, 0.02), lm)
			_gbox(g, Vector3(0, 3.6, 0), Vector3(R * 2.0 + 0.5, 0.8, 0.3), frame)
			if last:
				for k in 24:
					for j in 2:
						var m: StandardMaterial3D = white if (k + j) % 2 == 0 else black
						for face in [-1.0, 1.0]:
							_gbox(g, Vector3(-R + (k + 0.5) * (R * 2.0 / 24.0), 3.42 + j * 0.36, face * 0.16), Vector3(R * 2.0 / 24.0, 0.36, 0.02), m)
			else:
				for face in [-1.0, 1.0]:
					_gbox(g, Vector3(0, 3.6, face * 0.16), Vector3(R * 2.0 + 0.3, 0.64, 0.02), banner)
					_gbox(g, Vector3(0, 3.25, face * 0.17), Vector3(R * 2.0 + 0.3, 0.06, 0.02), lm)
					_gbox(g, Vector3(0, 3.95, face * 0.17), Vector3(R * 2.0 + 0.3, 0.06, 0.02), lm)
			for face in [1.0, -1.0]:
				var lab := Label3D.new()
				lab.text = "META" if last else "%d" % (i + 1)
				lab.font = font
				lab.font_size = 96
				lab.pixel_size = 0.0058
				lab.outline_size = 12 if last else 0
				lab.outline_modulate = Color(0, 0, 0, 0.9)
				lab.modulate = Color.WHITE
				lab.shaded = false
				lab.position = Vector3(0, 3.6, 0.19 * face)
				lab.rotation.y = 0.0 if face < 0.0 else PI
				lab.double_sided = false
				g.add_child(lab)
			game.add_child(g)
			gate_nodes.append(g)
		# anillo que late en el suelo del siguiente checkpoint
		ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = R - 0.22
		tm.outer_radius = R
		tm.rings = 48
		tm.ring_segments = 6
		ring.mesh = tm
		ring.scale = Vector3(1, 0.05, 1)
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(0.25, 1.0, 0.55, 0.8)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(ring)

	func _gbox(parent: Node3D, c: Vector3, sz: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.position = c
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

	func _update_gates() -> void:
		for i in gate_nodes.size():
			var g := gate_nodes[i]
			g.visible = i >= my_next
			var lm: StandardMaterial3D = gate_mats[i]
			var c := Color("3ef08a") if i == my_next else (Color("ffc83d") if i == gates.size() - 1 else Color("22d3ee"))
			lm.albedo_color = c
			lm.emission = c
			lm.emission_energy_multiplier = 0.9 if i == my_next else 0.5
		if ring:
			ring.visible = my_next < gates.size()
			if ring.visible:
				ring.position = (gates[my_next] as Vector3) + Vector3.UP * 0.06

	func _pulse_ring() -> void:
		if ring and ring.visible:
			var k := fmod(elapsed * 1.3, 1.0)
			var sc := 0.7 + 0.45 * k
			ring.scale = Vector3(sc, 0.05, sc)
			(ring.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - k)

	static func passed(pos: Vector3, gate: Vector3) -> bool:
		var h := Vector2(pos.x - gate.x, pos.z - gate.z).length()
		return h < CompData.GATE_R and pos.y > gate.y - 1.0 and pos.y < gate.y + CompData.GATE_UP

	func play_tick(_dt: float) -> void:
		_pulse_ring()
		var p: Vector3 = game.player.global_position
		if my_time <= 0.0:
			if my_next < gates.size() and passed(p, gates[my_next]):
				my_next += 1
				_update_gates()
				if my_next >= gates.size():
					my_time = elapsed
					my_score = my_time
					event("¡META!  %s" % fmt(my_time), Color(0.5, 1, 0.7))
					_on_someone_finished()
				else:
					event("Checkpoint %d/%d · %s" % [my_next, gates.size(), fmt(elapsed)], Color(0.6, 0.95, 1))
					# Reaparecer (botón o caída) te deja en este checkpoint, mirando al siguiente
					var g: Vector3 = gates[my_next - 1]
					var d: Vector3 = gates[my_next] - g
					d.y = 0.0
					game.player.set_spawn(Transform3D(Basis(), g + Vector3.UP * 0.1), d.normalized())
			if p.y < FALL_Y or game.player.state == PlayerController.State.SWIM:
				event("¡Caída! Vuelves al último checkpoint", Color(1, 0.45, 0.35))
				respawn_at_checkpoint()
		if opp_time <= 0.0 and rival and not online:
			var q := rival.position_now()
			if opp_next < gates.size() and passed(q, gates[opp_next]):
				opp_next += 1
				if opp_next >= gates.size():
					opp_time = elapsed
					opp_score = opp_time
					event("%s en meta · %s" % [rival.display_name, fmt(opp_time)], Color(1, 0.55, 0.5))
					_on_someone_finished()
			if q.y < FALL_Y:
				rival.recover()
		if first_finish_t >= 0.0 and elapsed - first_finish_t >= AFTER_FIRST:
			_decide()
		elif elapsed >= limit:
			_decide()

	func net_payload() -> Dictionary:
		return {"n": my_next, "t": my_time}

	func net_state(d: Dictionary) -> void:
		opp_next = clampi(int(d.get("n", opp_next)), 0, gates.size())
		var t := float(d.get("t", 0.0))
		if t > 0.0 and opp_time <= 0.0:
			opp_time = t
			opp_score = t
			event("%s en meta · %s" % [String(opp.get("name", "")), fmt(t)], Color(1, 0.55, 0.5))
			_on_someone_finished()

	func _on_someone_finished() -> void:
		if my_time > 0.0 and opp_time > 0.0:
			_decide()
		elif my_time > 0.0:
			_decide()                              # has cruzado primero: ganas por tiempo real
		elif first_finish_t < 0.0:
			first_finish_t = elapsed

	func _decide() -> void:
		if my_time > 0.0 and (opp_time <= 0.0 or my_time < opp_time):
			finish("win")
		elif opp_time > 0.0 and (my_time <= 0.0 or opp_time < my_time):
			finish("loss", "" if my_time > 0.0 else "no terminaste a tiempo")
		elif my_time > 0.0 and absf(my_time - opp_time) < 0.005:
			finish("draw", "mismo tiempo")
		else:
			# nadie terminó: gana quien llegó más lejos
			var a := race_progress(true)
			var b := race_progress(false)
			if absf(a - b) < 0.02:
				finish("draw", "tiempo agotado")
			else:
				finish("win" if a > b else "loss", "tiempo agotado")

	func respawn_at_checkpoint() -> void:
		var at: Vector3 = circuit.start[me_slot()] if my_next == 0 else gates[my_next - 1]
		var nxt: Vector3 = gates[mini(my_next, gates.size() - 1)]
		var d := nxt - at
		d.y = 0.0
		game.place_player_at(at + Vector3.UP * 0.1, d.normalized() if d.length() > 0.1 else Vector3(circuit.dir))

	func on_respawn() -> void:
		pass

	func race_progress(me: bool) -> float:
		var nxt := my_next if me else opp_next
		if nxt >= gates.size():
			return float(gates.size())
		var pos: Vector3 = game.player.global_position if me else rival.position_now()
		var a: Vector3 = circuit.start[0] if nxt == 0 else gates[nxt - 1]
		var b: Vector3 = gates[nxt]
		var seg := Vector2(b.x - a.x, b.z - a.z).length()
		var d := Vector2(b.x - pos.x, b.z - pos.z).length()
		return float(nxt) + clampf(1.0 - d / maxf(seg, 0.1), 0.0, 0.99)

	func progress() -> float:
		return clampf(race_progress(true) / float(gates.size()), 0.0, 1.0)

	static func fmt(t: float) -> String:
		return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

	func hud() -> Dictionary:
		var a := race_progress(true)
		var b := race_progress(false)
		var my_pos := 1 if (my_time > 0.0 and (opp_time <= 0.0 or my_time <= opp_time)) or (my_time <= 0.0 and opp_time <= 0.0 and a >= b) else 2
		return {"left": fmt(my_time) if my_time > 0.0 else ("%dº" % my_pos), "right": fmt(opp_time) if opp_time > 0.0 else ("%dº" % (3 - my_pos)),
			"center": fmt(elapsed), "sub": "CP %d/%d" % [mini(my_next, gates.size()), gates.size()],
			"prog_me": a / float(gates.size()), "prog_opp": b / float(gates.size()), "position": my_pos}

	func status_text() -> String:
		return "RACE · %s · checkpoints en orden" % String(circuit.get("name", ""))


# ------------------------------------------------------------------ FREESTYLE BATTLE

class Battle:
	extends CompBase
	var judge_me := CompJudge.Freestyle.new()
	var judge_opp := CompJudge.Freestyle.new()
	var time_left := CompData.FS_TIME

	func _init() -> void:
		id = "freestyle"

	func venue_name() -> String:
		return "Foso de freestyle"

	func _place_both() -> void:
		var spots := [CompData.FS_CENTER + Vector3(2.5, 0.1, -4), CompData.FS_CENTER + Vector3(-2.0, 0.1, 4.5)]
		game.place_player_at(spots[me_slot()], Vector3.BACK)
		rival.place(spots[opp_slot()], Vector3.BACK)

	func on_play_start() -> void:
		time_left = CompData.FS_TIME
		if not online:
			rival.set_pilot("freestyle")
		event("¡60 SEGUNDOS!", Color(0.85, 0.5, 1.0))

	func play_tick(dt: float) -> void:
		time_left = maxf(0.0, CompData.FS_TIME - elapsed)
		if time_left <= 0.0:
			my_score = judge_me.score
			opp_score = judge_opp.score
			if judge_me.score == judge_opp.score:
				finish("draw", "misma puntuación")
			else:
				finish("win" if judge_me.score > judge_opp.score else "loss")

	func on_land(r: Dictionary) -> void:
		if phase != "play":
			return
		var pts := judge_me.on_land(r, elapsed)
		my_score = judge_me.score
		if pts != 0:
			var n := String(judge_me.feed[0][0]) if not judge_me.feed.is_empty() else ""
			event("%s %+d%s" % [MoveNames.es(n), pts, ("  · combo x%d" % (judge_me.chain + 1)) if judge_me.chain > 0 and pts > 0 else ""],
				Color(0.5, 1, 0.75) if pts > 0 else Color(1, 0.45, 0.35))

	func on_bail(reason: String) -> void:
		if phase == "play" and reason != "landing":
			judge_me.on_fall(elapsed)
			my_score = judge_me.score

	func _on_rival_land(r: Dictionary) -> void:
		if phase != "play":
			return
		judge_opp.on_land(r, elapsed)
		opp_score = judge_opp.score

	func _on_rival_bail(reason: String) -> void:
		if phase == "play" and reason != "landing":
			judge_opp.on_fall(elapsed)
			opp_score = judge_opp.score

	func progress() -> float:
		return clampf(elapsed / CompData.FS_TIME, 0.0, 1.0)

	func net_payload() -> Dictionary:
		return {"sc": judge_me.score, "fd": judge_me.feed, "v": judge_me.variety(), "f": judge_me.falls, "tl": judge_me.tricks_landed}

	func net_state(d: Dictionary) -> void:
		judge_opp.score = clampi(int(d.get("sc", judge_opp.score)), -2000, 60000)
		var fd = d.get("fd", [])
		if typeof(fd) == TYPE_ARRAY:
			judge_opp.feed = (fd as Array).slice(0, 4)
		judge_opp.variety_override = int(d.get("v", -1))
		judge_opp.falls = int(d.get("f", judge_opp.falls))
		judge_opp.tricks_landed = int(d.get("tl", judge_opp.tricks_landed))
		opp_score = judge_opp.score

	func hud() -> Dictionary:
		return {"left": str(judge_me.score), "right": str(judge_opp.score), "center": "%d" % ceili(time_left),
			"sub": "VARIEDAD %d · CAÍDAS %d" % [judge_me.variety(), judge_me.falls],
			"feed_me": judge_me.feed, "feed_opp": judge_opp.feed}

	func status_text() -> String:
		return "FREESTYLE BATTLE · trucos distintos y limpios · repetir puntúa menos"
