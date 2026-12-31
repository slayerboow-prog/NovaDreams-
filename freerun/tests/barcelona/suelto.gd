extends Node
## El atleta suelto al azar por todo el barrio (calles, azoteas, interiores y pozos): corre, salta, agarra y suelta. Apunta dónde se sale del
## mundo, dónde se queda atascado y dónde acaba metido en un edificio macizo.   -- --lugar= [--seg=90] [--semilla=1]
var game
var p: PlayerController
var _m := Vector2.ZERO
var _j := 0
var _g := 0
var _v := 0

func _ready() -> void:
	var lu := ""
	var seg := 90.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--seg="): seg = float(a.substr(6))
		if a.begins_with("--semilla="): rng.seed = int(a.substr(10))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	var r := BcnRun.entrar(game, lu)
	var d := r.distrito
	game.router.scripted = func(i: InputIntent, f: int):
		i.move = _m
		i.jump_pressed = _j > 0 and f % _j == 0
		i.jump_held = _j > 0 and f % _j < 14
		i.grab_pressed = _g > 0 and f % _g == 0
		if "vault_pressed" in i: i.set("vault_pressed", _v > 0 and f % _v == 0)
	var P := {"calle": [], "azotea": [], "interior": [], "pozo": []}
	for q: Array in d.man.ruta: P.calle.append(Vector3(q[0], q[1] + 0.3, q[2]))
	for q: Array in d.man.azoteas: P.azotea.append(Vector3(q[0], q[1] + 0.3, q[2]))
	for q: Array in d.man.get("abiertos", []): P.interior.append(Vector3(q[0], q[1] + 0.4, q[2]))
	for q: Array in d.man.get("pozos", []): P.pozo.append(Vector3(q[0], q[3] + 0.3, q[2]))
	var res: Array = []
	d.rescatado.connect(func(de, a): res.append([(de as Vector3).snapped(Vector3.ONE * 0.1), (a as Vector3).snapped(Vector3.ONE * 0.1)]))
	var movs: Array = []
	p.move_performed.connect(func(m, _q, _i): movs.append(m))
	var fuera := []
	var atasco := []
	var N := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seg * 1000.0:
		var tipo: String = P.keys()[rng.randi() % 4]
		if P[tipo].is_empty(): continue
		var o: Vector3 = P[tipo][rng.randi() % P[tipo].size()]
		N[tipo] = int(N.get(tipo, 0)) + 1
		_m = Vector2.ZERO
		d.reparte(o, true)
		game.place_player_at(o, Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU))
		for k in 10: await get_tree().physics_frame
		var ancla := p.global_position
		var quieto := 0
		var vn := rng.randf_range(-0.5, 0.5)
		for v in 10:
			_m = Vector2.from_angle(rng.randf() * TAU)
			_j = [0, 23, 37, 61][rng.randi() % 4]
			_g = [0, 0, 11, 29][rng.randi() % 4]
			_v = [0, 0, 31][rng.randi() % 3]
			for k in 60:
				await get_tree().physics_frame
			if not res.is_empty():
				fuera.append([tipo, res.duplicate(), movs.slice(-4)])
				res.clear()
				break
			if p.global_position.distance_to(ancla) < 0.5: quieto += 1
			else:
				quieto = 0
				ancla = p.global_position
			if quieto >= 5:
				atasco.append([tipo, ancla.snapped(Vector3.ONE * 0.1), "estado %d" % p.state, movs.slice(-3)])
				break
	print("SUELTO %s: %s · se sale %d · atascos %d" % [lu, N, fuera.size(), atasco.size()])
	for q in fuera.slice(0, 8): print("  SALE ", q)
	for q in atasco.slice(0, 10): print("  ATASCO ", q)
	get_tree().quit(1 if fuera.size() + atasco.size() > 0 else 0)
