extends Node
## Alcantarillas sin agujeros. Con todo el choque del barrio puesto, se recorre a casillas todo lo que se alcanza andando desde los pozos (y
## el metro): en ninguna puede faltar el suelo, ni puede uno salirse del túnel. Luego el atleta corre y salta por ellas al azar.   -- --lugar= [--seg=40]
const C := 0.4
var game
var p: PlayerController
var r: BcnRun
var _d := Vector2.ZERO
var _s := false

func _ready() -> void:
	var lu := ""
	var seg := 40.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--seg="): seg = float(a.substr(6))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	r = BcnRun.entrar(game, lu)
	var d := r.distrito
	p.process_mode = Node.PROCESS_MODE_DISABLED
	d.set_physics_process(false)
	for k in d.sectores:
		if not d.cuerpos.has(k): d._choca(k)
	for k in 4: await get_tree().physics_frame
	var ex: Array[RID] = [p.get_rid()]
	var sp := p.get_world_3d().direct_space_state
	var rayo := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b, p.collision_mask)
		q.exclude = ex
		return sp.intersect_ray(q)
	var L: Array = []
	for q: Array in d.man.get("pozos", []): L.append(Vector3(q[0], q[3], q[2]))
	var vis := {}
	var mal: Array = []
	var fuera := 0
	var t0 := Time.get_ticks_msec()
	for o: Vector3 in ([] if "--solo_atleta" in OS.get_cmdline_user_args() else L):
		var h: Dictionary = rayo.call(o + Vector3.UP * 1.2, o + Vector3.DOWN * 4.0)
		if h.is_empty():
			mal.append(["bajo el pozo", o])
			continue
		var cola: Array = [[Vector2i(roundi(o.x / C), roundi(o.z / C)), (h.position as Vector3).y]]
		vis[Vector3i(cola[0][0].x, roundi(cola[0][1] / 1.5), cola[0][0].y)] = true
		while not cola.is_empty() and vis.size() < 400000:
			var e: Array = cola.pop_back()
			var a := Vector3(e[0].x * C, e[1], e[0].y * C)
			for w: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = e[0] + w
				var b := Vector3(n.x * C, e[1], n.y * C)
				var u := (b - a).normalized() * 0.12
				# el atleta es una cápsula: pasa si caben rodillas, cadera y pecho
				if not (rayo.call(a + Vector3.UP * 0.5, b + u + Vector3.UP * 0.5) as Dictionary).is_empty() or not (rayo.call(a + Vector3.UP * 1.0, b + u + Vector3.UP * 1.0) as Dictionary).is_empty() \
					or not (rayo.call(a + Vector3.UP * 1.5, b + u + Vector3.UP * 1.5) as Dictionary).is_empty(): continue
				var g: Dictionary = rayo.call(b + Vector3.UP * 0.9, b + Vector3.DOWN * 6.0)
				if g.is_empty():                  # un rayo justo en la junta de dos losas se cuela; el cuerpo no: agujero es que fallen todos los de alrededor
					for o2: Vector3 in [Vector3(0.09, 0, 0.05), Vector3(-0.07, 0, 0.09), Vector3(0.06, 0, -0.1), Vector3(-0.1, 0, -0.06)]:
						g = rayo.call(b + o2 + Vector3.UP * 0.9, b + o2 + Vector3.DOWN * 6.0)
						if not g.is_empty(): break
				elif e[1] - (g.position as Vector3).y > 1.6:      # lo mismo si debajo hay otra cosa (el techo del metro): es caída si también caen los rayos de alrededor
					for o2: Vector3 in [Vector3(0.09, 0, 0.05), Vector3(-0.07, 0, 0.09), Vector3(0.06, 0, -0.1), Vector3(-0.1, 0, -0.06)]:
						var g2: Dictionary = rayo.call(b + o2 + Vector3.UP * 0.9, b + o2 + Vector3.DOWN * 6.0)
						if not g2.is_empty() and (g2.position as Vector3).y > (g.position as Vector3).y + 0.5: g = g2
				if g.is_empty():
					var kk := Vector3i(n.x, -9999, n.y)
					if not vis.has(kk):
						vis[kk] = true
						mal.append(["sin suelo", b])
					continue
				var y: float = (g.position as Vector3).y
				if (rayo.call(b + Vector3.UP * 0.9, b + Vector3.UP * 60.0) as Dictionary).is_empty() and y > d.man.pozos[0][3] + 3.0:
					fuera += 1                   # ha salido a la calle (escaleras del metro, bocas): por ahí no se sigue
					continue
				var c := Vector3i(n.x, roundi(y / 1.5), n.y)
				if vis.has(c): continue
				vis[c] = true
				cola.append([n, y])
	# los agujeros vecinos se cuentan juntos
	var gr: Array = []
	for m: Array in mal:
		var ya := false
		for q: Array in gr:
			if (q[1] as Vector3).distance_to(m[1]) < 3.0:
				q[2] += 1
				ya = true
				break
		if not ya: gr.append([m[0], (m[1] as Vector3).snapped(Vector3.ONE * 0.1), 1])
	if "--solo_atleta" not in OS.get_cmdline_user_args(): print("CLOACAS %s: casillas %d (%.0f m2) · agujeros %d (casillas %d) · salidas a la calle %d · %.0f s" % [lu, vis.size(), vis.size() * C * C, gr.size(), mal.size(), fuera, (Time.get_ticks_msec() - t0) / 1000.0], " ", gr.slice(0, 14))
	# --- y ahora el atleta de verdad, con la carga por sectores de siempre
	d.set_physics_process(true)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	game.router.scripted = func(i: InputIntent, f: int):
		i.move = _d
		i.jump_pressed = _s and f % 40 == 0
		i.sprint = true if "sprint" in i else false
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semilla="): rng.seed = int(a.substr(10))
	var caidas: Array = []
	var movs: Array = []
	p.move_performed.connect(func(m, _q, _i): movs.append("%s %s" % [m, p.global_position.snapped(Vector3.ONE * 0.1)]))
	var t1 := Time.get_ticks_msec()
	var intentos := 0
	while Time.get_ticks_msec() - t1 < seg * 1000.0 and not L.is_empty():
		intentos += 1
		var o: Vector3 = L[rng.randi() % L.size()]
		d.reparte(o, true)
		game.place_player_at(o + Vector3.UP * 0.3, Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU))
		var bueno := o
		for v in 14:
			_d = Vector2.from_angle(rng.randf() * TAU)
			_s = rng.randf() < 0.6
			var mal_ := false
			for k in 70:
				await get_tree().physics_frame
				if p.state == PlayerController.State.GROUND: bueno = p.global_position
				if p.global_position.y < bueno.y - 5.0 and p.velocity.y < -9.0 and p.sensor.ground_below(p.global_position, 12.0) == -INF:
					mal_ = true
					break
			if mal_:
				caidas.append([bueno.snapped(Vector3.ONE * 0.1), "salta" if _s else "anda", "cae en", p.global_position.snapped(Vector3.ONE * 0.1), "choque puesto" if d.cuerpos.has(Vector2i(floori(bueno.x / 64.0), floori(bueno.z / 64.0))) else "SIN CHOQUE", movs.slice(-4)])
				break
	print("CLOACAS %s: atleta suelto %d veces, se cae del mapa %d · la red lo devuelve %d" % [lu, intentos, caidas.size(), d.rescates], " ", caidas.slice(0, 10))
	get_tree().quit(0 if mal.is_empty() and caidas.is_empty() else 1)
