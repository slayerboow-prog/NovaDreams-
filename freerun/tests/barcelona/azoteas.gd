extends Node
## Azoteas y tejados de verdad utilizables: en cada uno, elegido al azar, el atleta aparece encima, no se hunde y puede moverse; y desde la calle trepa la fachada
## hasta arriba con la palanca y SALTO.   -- --lugar= [--parte=pisar|trepar] [--seg=60] [--semilla=1]
var p: PlayerController
var _m := Vector2.ZERO
var _s := false

func fr(n: int) -> void:
	for k in n: await get_tree().physics_frame

func pon(r: BcnRun, q: Vector3, d: Vector3) -> void:
	_m = Vector2.ZERO
	_s = false
	r.distrito.reparte(q, true)
	p.set_spawn(Transform3D(Basis.IDENTITY, q), d)
	p.respawn()
	p.camera_yaw = atan2(-d.x, -d.z)

func _ready() -> void:
	RenderingServer.render_loop_enabled = false          # nada que dibujar (va con --fixed-fps)
	var lu := ""
	var parte := "pisar"
	var seg := 60.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--parte="): parte = a.substr(8)
		if a.begins_with("--seg="): seg = float(a.substr(6))
		if a.begins_with("--semilla="): rng.seed = int(a.substr(10))
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _x: int):
		i.move = _m
		i.jump_pressed = _s
		i.jump_held = _s
	var t0 := Time.get_ticks_msec()
	var n := 0
	var ok := 0
	var mal := []
	var co := PackedVector2Array()
	for q in r.distrito.man.contorno: co.append(Vector2(q[0], q[1]))
	if parte == "pisar":
		var L: Array = r.distrito.man.azoteas.filter(func(a): return float(a[3]) >= 12.0 and Geometry2D.is_point_in_polygon(Vector2(a[0], a[2]), co))
		while Time.get_ticks_msec() - t0 < seg * 1000.0:
			var a: Array = L[rng.randi() % L.size()]
			var o := Vector3(a[0], float(a[1]) + 0.4, a[2])
			r.distrito.reparte(o, true)
			await fr(2)
			var techo := p.sensor.ray(o + Vector3.UP * 30.0, o - Vector3.UP * 3.0)
			# un tendedero o el balcón del vecino por encima no quitan la azotea de debajo; dentro de una caseta (pared en los cuatro lados) sí se sube a su techo
			var lados := 0
			var pegado := false
			for k in 4:
				if not p.sensor.ray(o + Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2.0) * 3.0, o).is_empty(): lados += 1
				pegado = pegado or not p.sensor.ray(o, o + Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2.0) * 0.45).is_empty()
			var libre_aqui := lados < 4 and not pegado and p.sensor.ray(o, o + Vector3.UP * 1.5).is_empty() and not p.sensor.ray(o, o - Vector3.UP * 0.9).is_empty()
			if techo.is_empty() or (techo.position as Vector3).y < float(a[1]) - 0.5:      # el hueco de la escalera por la que se sale a la azotea (hay peldaño a menos de una planta): se prueba al lado. Sin peldaño es un agujero, y falla
				var peldano := false
				for k in 9:
					var q := o + (Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0) * 0.8 if k < 8 else Vector3.ZERO)
					var h := p.sensor.ray(q, q - Vector3.UP * 3.0)
					peldano = peldano or not h.is_empty() and (h.position as Vector3).y < float(a[1]) - 0.5
				if peldano:
					for k in 8:
						var q := o + Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0) * 2.4
						if not p.sensor.ray(q + Vector3.UP * 0.4, q - Vector3.UP * 0.5).is_empty() and p.sensor.ray(q + Vector3.UP * 0.4, q + Vector3.UP * 1.9).is_empty():
							o = q
							libre_aqui = true
							break
			if not libre_aqui and not techo.is_empty() and (techo.position as Vector3).y > o.y: o.y = (techo.position as Vector3).y + 0.2      # un tejado inclinado o una caseta encima
			await pon(r, o, Vector3.FORWARD)
			await fr(25)
			var y0 := p.global_position.y
			n += 1
			var libre := 0.0
			for k in 4:
				var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2.0)
				var b := p.global_position
				p.camera_yaw = atan2(-d.x, -d.z)
				_m = Vector2(0, 0.6)
				await fr(28)
				_m = Vector2.ZERO
				libre = maxf(libre, ObstacleSensor.flat(p.global_position - b).length())
			if y0 > float(a[1]) - 0.5 and libre > 0.7: ok += 1
			else: mal.append([a[4], o.snappedf(0.1), snappedf(y0 - float(a[1]), 0.1), snappedf(libre, 0.1)])
		print("AZOTEAS %s pisables: %d de %d " % [lu, ok, n], mal.slice(0, 6))
	else:
		var alt := []
		var U: Array = r.distrito.man.get("subidas", [])          # [x, pie, z, techo, hacia fuera x, z, 1 desde la calle / 0 desde la azotea de al lado]
		while Time.get_ticks_msec() - t0 < seg * 1000.0:
			var u: Array = U[rng.randi() % U.size()]
			var nn := Vector3(u[4], 0, u[5]).normalized()
			var su: float = u[1]
			var pie := Vector3(u[0], su + 0.15, u[2]) + nn * 0.9
			await pon(r, pie, -nn)
			await fr(15)
			n += 1
			var arriba: float = u[3]
			su = p.global_position.y
			var mx := p.global_position.y
			for k in 1700:
				_m = Vector2(0, 1)
				_s = k % 26 == 12 or k % 26 == 13
				await get_tree().physics_frame
				mx = maxf(mx, p.global_position.y)
				if p.global_position.y > arriba - 0.3 and p.is_on_floor(): break
			alt.append("%d/%d" % [roundi(mx - su), roundi(arriba - su)])
			if mx > arriba - 0.6: ok += 1
			else: mal.append([pie.snappedf(0.1), snappedf(mx - su, 0.1), snappedf(arriba - su, 0.1), PlayerController.State.keys()[p.state]])
		print("AZOTEAS %s trepando desde la calle: %d de %d llegan arriba " % [lu, ok, n], alt, "\n   ", mal.slice(0, 6))
	get_tree().quit()
