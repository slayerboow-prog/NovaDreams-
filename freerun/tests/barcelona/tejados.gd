extends Node
## Tejados inclinados: se anda, se corre y se salta por ellos en todas direcciones sin que el juego los tome por una barandilla,
## y al subir por el alero se queda de pie y libre.   -- --lugar= [--n=8]
var game
var p: PlayerController
var _dir := Vector2.ZERO
var _salta := false
var ok := 0
var n := 0

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("TEJADO [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func _ready() -> void:
	var lu := ""
	var cuantos := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--n="): cuantos = int(a.substr(4))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, f: int):
		i.move = _dir
		i.jump_pressed = _salta and f % 50 == 0
	var movs := []
	p.move_performed.connect(func(m, _q, _i): movs.append(m))
	var sp := p.get_world_3d().direct_space_state
	var L := []                          # puntos de tejado: [posición, normal]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c: Vector3 = r.salida[0]
	for i in 6000:
		if L.size() >= cuantos: break
		if i % 60 == 0:
			c = (r.salida[0] as Vector3) + Vector3(rng.randf_range(-130, 130), 0, rng.randf_range(-130, 130))
			r.distrito.reparte(c, true)
			await get_tree().physics_frame
			await get_tree().physics_frame
		var q := c + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
		var par := PhysicsRayQueryParameters3D.create(q + Vector3.UP * 70.0, q, 1)
		var h := sp.intersect_ray(par)
		if h.is_empty() or h.position.y < c.y + 7.0 or h.normal.y > 0.95 or h.normal.y < 0.72: continue
		if L.any(func(e): return e[0].distance_to(h.position) < 25.0): continue
		var liso := true                 # en medio del faldón: la misma pendiente alrededor
		for k in 8:
			var o: Vector3 = h.position + Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0)) * 1.6
			var h2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * 3.0, o + Vector3.DOWN * 3.0, 1))
			if h2.is_empty() or (h2.normal as Vector3).dot(h.normal) < 0.99: liso = false
		if liso: L.append([h.position, h.normal])
	print("TEJADO puntos ", L.size(), " pendientes ", L.map(func(e): return int(rad_to_deg(acos(e[1].y)))))
	for i in L.size():
		var o: Vector3 = L[i][0]
		var libres := 0
		var dist := []
		movs.clear()
		var barra := 0
		for k in 4:
			var yaw := k * PI / 2.0
			r.distrito.reparte(o, true)
			p.set_spawn(Transform3D(Basis(Vector3.UP, yaw), o + Vector3.UP * 0.15), Vector3(-sin(yaw), 0, -cos(yaw)))
			p.respawn()
			p.camera_yaw = yaw
			_dir = Vector2.ZERO
			for q in 40: await get_tree().physics_frame
			_dir = Vector2(0, 1)
			_salta = k == 3
			var a := p.global_position
			for q in 45:
				await get_tree().physics_frame
				p.camera_yaw = yaw
				if not p.rail.is_empty(): barra += 1
			_dir = Vector2.ZERO
			_salta = false
			var d := Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length()
			dist.append(snappedf(d, 0.1))
			if d > 1.0: libres += 1
		check("%d a %d°: libre en las cuatro direcciones" % [i, int(rad_to_deg(acos(L[i][1].y)))], libres == 4 and barra == 0, "avanza %s · en barandilla %d pasos · %s" % [str(dist), barra, str(movs.slice(0, 6))])
	# el alero: se llega trepando por la fachada y hay que quedar de pie, libre, y poder andar hacia dentro
	for i in L.size():
		var o: Vector3 = L[i][0]
		var baja := Vector3((L[i][1] as Vector3).x, 0, (L[i][1] as Vector3).z).normalized()
		r.distrito.reparte(o, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var borde := Vector3.INF
		var y := o.y
		for k in 400:
			var q := o + baja * (k * 0.05)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.6, q.z), Vector3(q.x, y - 0.8, q.z), 1))
			if h.is_empty(): break
			y = h.position.y
			borde = h.position
		var malos := []
		for m: float in [0.05, 0.15, 0.25, 0.4]:
			var q := borde - baja * m
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.0, q + Vector3.DOWN * 1.0, 1))
			if h.is_empty(): continue
			var yaw := atan2(baja.x, baja.z)
			p.set_spawn(Transform3D(Basis(Vector3.UP, yaw), h.position + Vector3.UP * 0.1), -baja)
			p.respawn()
			p.camera_yaw = yaw
			for k in 40: await get_tree().physics_frame
			var en := not p.rail.is_empty()
			_dir = Vector2(0, 1)
			var a := p.global_position
			for k in 80:
				await get_tree().physics_frame
				p.camera_yaw = yaw
				en = en or not p.rail.is_empty()
			_dir = Vector2.ZERO
			var d := (p.global_position - a).dot(-baja)
			if en or d < 1.0: malos.append([m, snappedf(d, 0.1), en])
		check("%d alero: de pie, libre y hacia dentro" % i, malos.is_empty(), "a [m del borde, avanza, en barandilla] %s" % str(malos))
	print("TEJADO %d/%d %s" % [ok, n, lu])
	get_tree().quit(0 if ok == n else 1)
