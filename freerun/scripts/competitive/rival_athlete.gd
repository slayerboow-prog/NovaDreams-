class_name RivalAthlete
extends Node3D
## Rival de los modos competitivos: un segundo atleta con EXACTAMENTE el mismo PlayerController,
## la misma física, los mismos trucos y las mismas animaciones que el jugador. Lo maneja un
## "piloto" que escribe en su InputIntent (como haría un jugador con los botones), así que sus
## mortales salen o fallan por la física igual que los tuyos: mismas condiciones.
##
## Está en la misma capa de colisión que el jugador (2) y ninguno de los dos la detecta: no se
## pueden empujar ni bloquear.
##
## Pilotos:
##   "idle"      quieto (cuenta atrás, entre rondas)
##   "flip"      intento del Flip Challenge desde la torre (truco elegido según su nivel)
##   "race"      sigue los puntos de un circuito, salta los obstáculos bajos
##   "freestyle" rutina de trucos variados en el sitio durante la batalla

signal move_done(move_name: String, quality: float, info: Dictionary)
signal landed(result: Dictionary)
signal bailed(reason: String)

var player: PlayerController
var rig: BodyRig
var router: InputRouter
var tag: Label3D
var display_name := "RIVAL"
var skill := 0.5                         # 0 = principiante · 1 = élite
var rng := RandomNumberGenerator.new()
var pilot := "idle"
var _t := 0.0
var _flip := {}
var _route: Array = []                   # puntos del circuito (Vector3)
var route_i := 0
var _stuck_t := 0.0
var _best_d := INF
var _fs := {}                            # estado de la rutina freestyle
var frozen := true

func setup(game: Node, name_: String, skill_: float, seed_: int) -> void:
	display_name = name_
	skill = clampf(skill_, 0.0, 1.0)
	rng.seed = seed_
	router = InputRouter.new()
	router.name = "RivalInput"
	add_child(router)
	router.scripted = _drive
	player = PlayerController.new()
	player.name = "RivalPlayer"
	add_child(player)
	player.router = router
	player.water_volumes = game.level_info.water
	player.buoys = game.level_info.get("buoys", [])
	player.sand_zones = game.level_info.get("sand", [])
	player.foam_zones = game.level_info.get("foam", [])
	rig = BodyRig.new()
	rig.name = "RivalRig"
	player.add_child(rig)
	rig.setup(player)
	# Sin las luces de estudio propias (ya las tiene el atleta del jugador y se sumarían)
	if rig.human:
		for l in [rig.human._fill, rig.human._rim]:
			if l:
				l.queue_free()
		rig.human._fill = null
		rig.human._rim = null
	player.move_performed.connect(func(n, q, i): move_done.emit(n, q, i))
	player.landed.connect(func(r): landed.emit(r))
	player.bailed.connect(func(r): bailed.emit(r))
	tag = Label3D.new()
	tag.text = display_name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0016
	tag.font_size = 30
	tag.outline_size = 8
	tag.modulate = Color(1.0, 0.45, 0.4)
	tag.position = Vector3(0, 2.25, 0)
	player.add_child(tag)

func place(pos: Vector3, dir: Vector3) -> void:
	player.set_spawn(Transform3D(Basis(), pos), dir)
	player.respawn()
	pilot = "idle"
	_flip = {}
	_fs = {}
	_t = 0.0

func position_now() -> Vector3:
	return player.global_position

func set_pilot(p: String, data := {}) -> void:
	pilot = p
	_t = 0.0
	match p:
		"flip":
			_flip = {"stage": 0, "wait": data.get("wait", 2.0), "trick": data.get("trick", "back"),
				"dir": data.get("dir", Vector3.FORWARD), "early": data.get("early", 0.0),
				"late": data.get("late", 0.0)}
		"race":
			_route = data.get("route", [])
			route_i = 0
			_stuck_t = 0.0
			_best_d = INF
		"freestyle":
			_fs = {"next": rng.randf_range(0.6, 1.4), "stage": 0, "trick": ""}

## Truco del intento según su nivel (los fuertes arriesgan más; los dobles pueden fallar)
func pick_flip_trick(height_ok := true) -> String:
	var pool := [["back", 1.0], ["front", 0.9], ["side", 0.8]]
	if skill > 0.25:
		pool.append_array([["full", 1.2], ["gainer", 0.6], ["webster", 0.6]])
	if skill > 0.45:
		pool.append_array([["cork", 1.2], ["aerial", 0.5]])
	if skill > 0.6 and height_ok:
		pool.append_array([["double_back", 1.5 * skill]])
	var tot := 0.0
	for e in pool:
		tot += float(e[1])
	var r := rng.randf() * tot
	for e in pool:
		r -= float(e[1])
		if r <= 0.0:
			return e[0]
	return "back"

# ------------------------------------------------------------------ piloto

func _drive(i: InputIntent, _frame: int) -> void:
	var dt := get_physics_process_delta_time()
	_t += dt
	player.camera_yaw = 0.0                     # el piloto da el movimiento en coordenadas del mundo
	if frozen:
		return
	match pilot:
		"flip": _drive_flip(i, dt)
		"race": _drive_race(i, dt)
		"freestyle": _drive_freestyle(i, dt)

static func world_to_stick(v: Vector3) -> Vector2:
	# camera_yaw = 0: adelante = −Z, derecha = +X
	return Vector2(v.x, -v.z)

func _drive_flip(i: InputIntent, _dt: float) -> void:
	var S := PlayerController.State
	match int(_flip.stage):
		0:
			if _t >= float(_flip.wait):
				_flip.stage = 1
				_flip.t0 = _t
		1:
			# Corre hacia el borde de la torre y salta por inercia (salida de un paso)
			i.move = world_to_stick(_flip.dir) * 0.75
			# Al llegar al borde, salta (impulso de piernas, como un jugador)
			if player.state == S.GROUND and _drop_ahead(_flip.dir) > 1.0:
				i.jump_pressed = true
				i.jump_held = true
			if player.state == S.AIR:
				_flip.stage = 2
				_flip.ta = _t
			elif _t - float(_flip.t0) > 3.0:
				i.jump_pressed = true
				i.jump_held = true
		2:
			i.move = world_to_stick(_flip.dir) * 0.5
			# Lanza el truco nada más dejar la torre (los menos hábiles, algo tarde)
			var delay := 0.04 + (1.0 - skill) * 0.12 + float(_flip.early)
			if _t - float(_flip.ta) >= delay:
				var tr := String(_flip.trick)
				i.pattern = _pattern_for({"double": "double_back", "triple": "back"}.get(tr, tr))
				_flip.stage = 3
				_flip.tp = _t
		3:
			i.move = Vector2.ZERO
			var since := _t - float(_flip.tp)
			if String(_flip.trick) == "triple" and not _flip.get("second", false) and since >= 0.04:
				i.pattern = _pattern_for("back")      # 2.ª pulsación seguida: dos vueltas más (triple)
				_flip.second = true
			# Error de ejecución: se le va la mano y pide otra vuelta tarde (se pasa o no llega)
			var late := float(_flip.get("late", 0.0))
			if late > 0.0 and not _flip.get("late_done", false) and since >= late:
				i.pattern = _pattern_for(String(_flip.trick) if String(_flip.trick) in ["front", "side"] else "back")
				_flip.late_done = true
			if player.state != S.AIR:
				_flip.stage = 4

func _pattern_for(tr: String) -> Dictionary:
	match tr:
		"cork":
			return {"id": "cork", "ok": true, "kind": "pattern", "side": 1 if rng.randf() < 0.5 else -1}
		"full":
			return {"id": "full", "ok": true, "kind": "pattern", "side": 1}
		"aerial":
			return {"id": "aerial", "ok": true, "kind": "pattern", "side": 1}
	return {"id": tr, "ok": true, "kind": "pattern", "side": 1}

func flip_finished() -> bool:
	return pilot != "flip" or int(_flip.get("stage", 0)) >= 4

func _drive_race(i: InputIntent, dt: float) -> void:
	if route_i >= _route.size():
		i.move = Vector2.ZERO
		return
	var S := PlayerController.State
	var target: Vector3 = _route[route_i]
	var p := player.global_position
	var to := target - p
	to.y = 0.0
	var d := to.length()
	if d < 2.2:
		route_i += 1
		_best_d = INF
		_stuck_t = 0.0
		return
	# Atasco: si no se acerca en 2,5 s, salta; si sigue, "recupera" en el punto anterior
	if d < _best_d - 0.3:
		_best_d = d
		_stuck_t = 0.0
	else:
		_stuck_t += dt
	var dir := to / maxf(d, 0.001)
	var pace := lerpf(0.82, 1.0, skill)
	i.move = world_to_stick(dir) * pace
	i.sprint = skill > 0.3
	if player.state == S.GROUND and player.speed() > 2.5:
		# Obstáculo bajo delante: vault (lo resuelve el mismo sistema que el del jugador)
		var hit := obstacle_ahead(player, dir)
		if hit > 0.0 and hit < 1.35:
			i.vault_pressed = true
			i.jump_pressed = true
			i.jump_held = true
	if _stuck_t > 1.4 and _stuck_t < 1.5:
		i.jump_pressed = true
		i.jump_held = true
	if _stuck_t > 3.5:
		recover()

## Vuelve al último punto alcanzado (como el jugador al caerse: pierde el tiempo que tarda)
func recover() -> void:
	var back: Vector3 = _route[maxi(route_i - 1, 0)] if not _route.is_empty() else player.global_position
	var fwd := Vector3.FORWARD
	if route_i < _route.size():
		fwd = (_route[route_i] - back)
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	player.set_spawn(Transform3D(Basis(), back + Vector3.UP * 0.1), fwd)
	player.respawn()
	_stuck_t = 0.0
	_best_d = INF

## Cuánto baja el suelo justo delante (borde de una torre o de un muro)
func _drop_ahead(dir: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + dir * 0.55 + Vector3.UP * 0.4
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 6.0
	return player.global_position.y - float(hit.position.y)

## Altura del obstáculo que tiene justo delante (0 si no hay)
static func obstacle_ahead(player: PlayerController, dir: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 1.6, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	# altura de la cara de arriba
	var top_from: Vector3 = hit.position + dir * 0.15 + Vector3.UP * 2.5
	var q2 := PhysicsRayQueryParameters3D.create(top_from, top_from + Vector3.DOWN * 3.0, 1)
	var h2 := space.intersect_ray(q2)
	if h2.is_empty():
		return 0.0
	return float(h2.position.y) - player.global_position.y

const FS_TRICKS := ["back", "front", "side", "full", "cork", "aerial", "webster", "gainer", "double_back"]

func _drive_freestyle(i: InputIntent, _dt: float) -> void:
	var S := PlayerController.State
	match int(_fs.stage):
		0:
			if _t >= float(_fs.next) and player.state == S.GROUND:
				_fs.trick = _pick_freestyle()
				_fs.stage = 1
				_fs.t0 = _t
				# SALTO con impulso (mantener un poco) y el truco en el aire
				i.jump_pressed = true
				i.jump_held = true
				i.jump_charge = 0.2 + skill * 0.1
		1:
			i.jump_held = _t - float(_fs.t0) < 0.15
			if player.state == S.AIR:
				i.pattern = _pattern_for(String(_fs.trick))
				_fs.stage = 2
			elif _t - float(_fs.t0) > 1.0:
				_fs.stage = 0
				_fs.next = _t + 0.5
		2:
			if player.state != S.AIR:
				_fs.stage = 0
				# Los buenos encadenan rápido; los flojos se paran a pensar
				_fs.next = _t + lerpf(1.8, 0.7, skill) + rng.randf_range(0.0, 0.6)

var _fs_used := {}
func _pick_freestyle() -> String:
	# Varía para no repetir (el juez penaliza repetir), con trucos más difíciles cuanto más nivel
	var n := 4 + int(skill * 5.0)
	var opts: Array = FS_TRICKS.slice(0, mini(n, FS_TRICKS.size()))
	opts.sort_custom(func(a, b): return int(_fs_used.get(a, 0)) < int(_fs_used.get(b, 0)))
	var pick: String = opts[mini(rng.randi_range(0, 1), opts.size() - 1)]
	_fs_used[pick] = int(_fs_used.get(pick, 0)) + 1
	return pick

# ------------------------------------------------------------------ rival online

## Rival real (online): no tiene física propia; se ve exactamente la pose que envía el otro
## jugador, con 150 ms de margen para interpolar entre envíos sin saltos.
var remote := false
var _snaps: Array = []                  # [t_local, pose]
const REMOTE_DELAY := 0.15

func set_remote() -> void:
	remote = true
	frozen = true
	player.set_physics_process(false)
	rig.set_process(false)
	router.set_physics_process(false)

func push_pose(a: Array) -> void:
	var f := Online.unpack_pose(a, rig)
	if f.is_empty():
		return
	_snaps.append([Time.get_ticks_msec() / 1000.0, f])
	while _snaps.size() > 12:
		_snaps.pop_front()

func _process(_dt: float) -> void:
	if not remote or _snaps.is_empty():
		return
	var t := Time.get_ticks_msec() / 1000.0 - REMOTE_DELAY
	var a: Array = _snaps[0]
	var b: Array = _snaps[-1]
	for k in range(_snaps.size() - 1):
		if float(_snaps[k + 1][0]) >= t:
			a = _snaps[k]
			b = _snaps[k + 1]
			break
	var span := float(b[0]) - float(a[0])
	var w := clampf((t - float(a[0])) / span, 0.0, 1.0) if span > 0.0 else 1.0
	_apply_pose(a[1], b[1], w)

func _apply_pose(fa: Dictionary, fb: Dictionary, w: float) -> void:
	player.global_transform = (fa.p as Transform3D).interpolate_with(fb.p, w)
	player.reset_physics_interpolation()
	rig.transform = (fa.r as Transform3D).interpolate_with(fb.r, w)
	rig.pivot.transform = (fa.pv as Transform3D).interpolate_with(fb.pv, w)
	rig.body.transform = (fa.b as Transform3D).interpolate_with(fb.b, w)
	var names := rig.joints.keys()
	for k in names.size():
		(rig.joints[names[k]] as Node3D).transform = (fa.j[k] as Transform3D).interpolate_with(fb.j[k], w)
	if rig.skin_body:
		rig.skin_body.sync()
	if rig.human:
		rig.human.sync(lerpf(float(fa.g), float(fb.g), w))
