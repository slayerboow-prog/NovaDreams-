extends Node
## MOVIMIENTO LIBRE: movimientos nuevos con el controlador de verdad, en un banco propio lejos del mapa.
##   godot --headless --fixed-fps 60 res://tests/movimiento/test_libre.tscn [-- solo=tictac] [film=carpeta]

const O := Vector3(0, 300, 0)
var game: Node
var pl: PlayerController
var _g := Callable()
var _f := 0
var bien := 0
var mal := 0
var movs: Array[String] = []
var piezas: Array[Node] = []
var film := ""
var cam: Camera3D
var _foto := 0
var _n := 0

func check(n: String, ok: bool, d := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + d)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	pl = game.player
	game.camera.set_process(false)
	Settings.parkour_auto = true
	Settings.trick_controls = 5
	Settings.slow_motion = false
	Settings.rotation_assist = 2
	game.router.scripted = _maneja
	pl.move_performed.connect(func(n, _q, _i): movs.append(n))
	var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("solo="): solo = a.substr(5)
		if a.begins_with("film="): film = a.substr(5)
	if film != "":
		cam = Camera3D.new()
		add_child(cam)
		cam.fov = 45
	for t: String in ["tictac", "giro", "verja", "sobre"]:
		if solo in ["", t]:
			await call("t_" + t)
			humano()
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)

func _maneja(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_held = false
	i.jump_pressed = false
	i.giro = {}
	if _g.is_valid(): _g.call(i, _f)
	_f += 1

## Caja del banco: esquina inferior centrada en x,z
func caja(p: Vector3, t: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = t
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = t
	m.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.55, 0.53, 0.5)
	m.material_override = mt
	b.add_child(m)
	add_child(b)
	b.global_position = O + p + Vector3.UP * t.y * 0.5
	piezas.append(b)
	return b

func limpia() -> void:
	_g = Callable()
	for p in piezas: p.queue_free()
	piezas.clear()

func pon(p: Vector3, d: Vector3) -> void:
	_g = Callable()
	pl.set_spawn(Transform3D(Basis(), O + p), d)
	pl.respawn()
	pl.camera_yaw = atan2(-d.x, -d.z)
	await espera(16)
	movs.clear()
	_f = 0

func espera(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		if tipo() != "": _piernas()
		if film != "" and cam != null:
			var q := pl.global_position + Vector3.UP * 0.9
			cam.global_position = q + _cam
			cam.look_at(q)
			cam.make_current()
			_n += 1
			if _n % 3 == 0 and _g.is_valid():
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [film, _foto])
				_foto += 1
var _cam := Vector3(0, 0.3, 5.5)

## Piernas humanas: la rodilla dobla hacia delante del propio muslo, no de lado ni al revés, y la cadera no pasa de su tope.
var _hum := {}
func _piernas() -> void:
	var sk: Skeleton3D = game.rig.human.skeleton
	var en := func(b: String) -> Vector3: return sk.get_bone_global_pose(sk.find_bone(b)).origin
	var re := func(b: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(b)).origin
	var ip := sk.find_bone("pelvis")
	var B := sk.get_bone_global_pose(ip).basis.orthonormalized() * sk.get_bone_global_rest(ip).basis.orthonormalized().inverse()
	var fr0: Vector3 = (re.call("ball_l") - re.call("foot_l"))
	fr0.y = 0.0
	var fr: Vector3 = (B * fr0).normalized()
	var ar := (B * Vector3.UP).normalized()
	for l: String in ["l", "r"]:
		var de: Vector3 = (B * (re.call("thigh_" + l) - re.call("thigh_" + ("r" if l == "l" else "l")))).normalized()
		var mu: Vector3 = (en.call("calf_" + l) - en.call("thigh_" + l)).normalized()
		var pi: Vector3 = (en.call("foot_" + l) - en.call("calf_" + l)).normalized()
		var dobla := rad_to_deg(mu.angle_to(pi))
		var m := {"flexion": rad_to_deg(atan2(mu.dot(fr), Vector2(mu.dot(ar), mu.dot(de)).length() * signf(-mu.dot(ar) + 0.0001))), "abre": rad_to_deg(asin(clampf(mu.dot(de), -1, 1))), "rodilla": dobla, "torcida": 0.0}
		if dobla > 25.0:
			# hacia dónde apunta la rodilla frente a donde apunta el muslo sin girarlo
			var giro := Quaternion(-ar, mu) if (-ar).dot(mu) > -0.99 else Quaternion.IDENTITY
			var espera_ := (giro * fr).slide(mu).normalized()
			var va := (-pi).slide(mu).normalized()
			m.torcida = rad_to_deg(espera_.angle_to(va))
		var h: Dictionary = _hum.get_or_add(tipo(), {})
		for c: String in m:
			var x: Array = h.get_or_add(c, [9999.0, 0.0, -9999.0, 0.0])
			var f: float = pl.escalada.fase()
			if m[c] < x[0]: x[0] = m[c]; x[1] = f
			if m[c] > x[2]: x[2] = m[c]; x[3] = f

## Cuánto baja del tubo de la verja (z = plano de la verja) lo más bajo de cada pierna al cruzarla: hueso y suela.
var _antes := {}
func cruza_verja(z: float, tubo: float) -> float:
	var sk: Skeleton3D = game.rig.human.skeleton
	var peor := 9.0
	for b: String in ["calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]:
		var q: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin
		if _antes.has(b):
			var a: Vector3 = _antes[b]
			if (a.z - z) * (q.z - z) <= 0.0 and a.z != q.z:
				peor = minf(peor, a.lerp(q, (z - a.z) / (q.z - a.z)).y - tubo)
		_antes[b] = q
	return peor

func humano() -> void:
	for t: String in _hum:
		var h: Dictionary = _hum[t]
		check("Piernas humanas en %s" % t, h.torcida[2] < 60.0 and h.rodilla[2] < 152.0 and h.flexion[0] > -45.0 and h.abre[2] < 62.0 and h.abre[0] > -38.0,
			" · ".join(h.keys().map(func(c): return "%s %.0f (%.2f) a %.0f (%.2f)" % [c, h[c][0], h[c][1], h[c][2], h[c][3]])))
	_hum = {}

func tipo() -> String:
	return String(pl.escalada.m.get("tipo", "")) if pl.state == PlayerController.State.CLIMB_UP else ""

## Callejón de paredes lisas a lo largo de z. Devuelve lo que ha subido y cuántos rebotes.
func _callejon(hueco: float, alto: float, veces: int, cuando: String) -> Dictionary:
	caja(Vector3(0, -0.5, 0), Vector3(12, 0.5, 12))
	caja(Vector3(-hueco * 0.5 - 0.5, 0, 0), Vector3(1, alto, 5))
	caja(Vector3(hueco * 0.5 + 0.5, 0, 0), Vector3(1, alto, 5))
	await pon(Vector3(-hueco * 0.5 + 0.45, 0.05, 0), Vector3.RIGHT)
	var r := {"reb": 0, "y": 0.0, "peor": 0.0, "dentro": 0.0}
	var ant := [""]
	_g = func(i: InputIntent, f: int) -> void:
		var t := tipo()
		if f < 6 or pl.state != PlayerController.State.CLIMB_UP:
			i.move = Vector2(0, 1)
		if f == 6:
			i.jump_pressed = true
		if t == "planta" and ant[0] != "planta":
			r.reb += 1
		ant[0] = t
		if r.reb <= veces:
			if cuando == "bien" and t == "planta" and pl.escalada.t > 0.05 and pl.escalada.t < 0.07: i.jump_pressed = true
			if cuando == "pronto" and t == "cruza" and pl.escalada.t > 0.10 and pl.escalada.t < 0.12: i.jump_pressed = true
			if cuando == "pronto" and t == "planta" and r.reb == 1 and pl.escalada.t > 0.05 and pl.escalada.t < 0.07: i.jump_pressed = true
	var y0 := pl.global_position.y
	var pa := pl.global_position
	for k in 60 + veces * 48:
		await espera(1)
		r.y = maxf(r.y, pl.global_position.y - y0)
		if tipo() in ["planta", "cruza"]:
			r.peor = maxf(r.peor, pl.global_position.distance_to(pa))
			r.dentro = maxf(r.dentro, absf(pl.global_position.x) + 0.3 - hueco * 0.5)
		pa = pl.global_position
	await espera(50)
	r.suelo = pl.is_on_floor()
	r.st = pl.state
	limpia()
	await espera(2)
	return r

func t_tictac() -> void:
	if film != "":
		await _callejon(2.4, 14.0, 5, "bien")
		return
	for h: float in [1.6, 2.4, 3.4]:
		var r: Dictionary = await _callejon(h, 14.0, 7, "bien")
		check("Tic tac entre dos paredes a %.1f m: sube mientras se pulse a tiempo" % h, r.reb >= 7 and r.y > 3.8, str(r))
		check("   sin saltos de posición ni meterse en la pared (%.1f m)" % h, r.peor < 0.16 and r.dentro < 0.05, "%.3f m por fotograma, %.3f dentro" % [r.peor, r.dentro])
	var c: Dictionary = await _callejon(2.4, 14.0, 0, "nunca")
	check("Sin pulsar: aguanta un momento en la pared y cae", c.reb == 1 and c.suelo and c.y < 1.6, str(c))
	c = await _callejon(2.4, 14.0, 6, "pronto")
	check("Pulsar demasiado pronto corta la cadena y cae", c.reb <= 2 and c.suelo, str(c))
	c = await _callejon(5.0, 14.0, 6, "bien")
	check("Con las paredes a 5 m no hay rebote", c.reb == 0, str(c))

func t_giro() -> void:
	for lado: float in [1.0, -1.0]:
		caja(Vector3(0, -0.5, 0), Vector3(24, 0.5, 8))
		caja(Vector3(0, 0, -1.6), Vector3(24, 5, 0.6))
		_cam = Vector3(-lado * 0.8, 0.4, 5.2)
		await pon(Vector3(-lado * 6.0, 0.05, 0.4), Vector3(lado, 0, -0.12).normalized())
		var r := {"cabeza": 9.0, "peor": 0.0, "dentro": 0.0, "visto": false}
		_g = func(i: InputIntent, f: int) -> void:
			i.move = Vector2(0, 1)
			if f == 62: i.giro = {"id": "rondada", "side": 1}
		var pa := pl.global_position
		for k in 170:
			await espera(1)
			if tipo() == "giro":
				r.visto = true
				var cab: Vector3 = game.rig.joints.neck.global_position
				r.cabeza = minf(r.cabeza, cab.y - game.rig.joints.pelvis.global_position.y)
				r.peor = maxf(r.peor, pl.global_position.distance_to(pa))
				r.dentro = maxf(r.dentro, (O.z - 1.3 + 0.24) - pl.global_position.z)
			pa = pl.global_position
		check("Wall Spin %s: da la vuelta entera con las manos en el muro y sigue corriendo" % ("a la derecha" if lado > 0.0 else "a la izquierda"),
			r.visto and r.cabeza < -0.3 and pl.is_on_floor() and pl.state == PlayerController.State.GROUND and pl.horizontal_velocity().length() > 2.0, str(r) + str(movs))
		check("   sin tirones ni entrar en el muro", r.peor < 0.2 and r.dentro < 0.05, "")
		limpia()
		await espera(2)
		if film != "": return

func t_verja() -> void:
	for h: float in [1.1, 1.4]:
		caja(Vector3(0, -0.5, 0), Vector3(12, 0.5, 16))
		caja(Vector3(0, h - 0.06, 0), Vector3(5, 0.06, 0.06))
		for x: float in [-2.4, -1.2, 0.0, 1.2, 2.4]: caja(Vector3(x, 0, 0), Vector3(0.05, h - 0.06, 0.05))
		for x in 40: caja(Vector3(-2.4 + x * 0.12, 0.1, 0), Vector3(0.02, h - 0.16, 0.02))
		_cam = Vector3(4.2, 0.6, 1.8)
		await pon(Vector3(0.3, 0.05, 1.5), Vector3(0, 0, -1))
		_g = func(i: InputIntent, f: int) -> void:
			if f < 24: i.move = Vector2(0, 0.45)
			if f == 24: i.jump_pressed = true
		var libre := 9.0
		_antes = {}
		for k in 120:
			await espera(1)
			libre = minf(libre, cruza_verja(O.z, O.y + h))
		check("   las piernas pasan por encima del tubo", libre > 0.03 and libre < 9.0, "%.2f m" % libre)
		check("Gate Vault sobre una verja de %.1f m andando" % h, movs.has("Gate Vault") and pl.global_position.z < O.z - 0.3 and pl.is_on_floor() and pl.global_position.y < O.y + 0.1, str(movs) + str(pl.global_position - O))
		limpia()
		await espera(2)
		if film != "": return

func t_sobre() -> void:
	for h: float in [1.7, 2.0, 2.3]:
		for lado: float in [1.0, -1.0]:
			caja(Vector3(0, -0.5, 0), Vector3(12, 0.5, 24))
			caja(Vector3(lado * 1.05, 0, 0), Vector3(0.5, 5, 12))
			caja(Vector3(-lado * 1.0, h - 0.06, 0), Vector3(3.6, 0.06, 0.06))
			for x in 30: caja(Vector3(lado * (0.78 - x * 0.12), 0, 0), Vector3(0.02, h - 0.06, 0.02))
			_cam = Vector3(-lado * 3.4, 0.7, 3.4)
			await pon(Vector3(0.1 * lado, 0.05, 6.0), Vector3(0, 0, -1))
			var r := {"alto": 0.0, "peor": 0.0}
			var hecho := [false]
			_g = func(i: InputIntent, _x: int) -> void:
				i.move = Vector2(0, 1)
				if pl.global_position.z < O.z + 1.55 and not hecho[0]:
					hecho[0] = true
					i.jump_pressed = true
			var pa := pl.global_position
			var libre := 9.0
			_antes = {}
			for k in 170:
				await espera(1)
				libre = minf(libre, cruza_verja(O.z, O.y + h))
				if tipo() == "sobre": r.peor = maxf(r.peor, pl.global_position.distance_to(pa))
				pa = pl.global_position
				r.alto = maxf(r.alto, pa.y - O.y)
			check("   las piernas pasan por encima del tubo", libre > 0.07 and libre < 9.0, "%.2f m" % libre)
			check("Tic tac en el muro para pasar una verja de %.1f m (muro a la %s)" % [h, "derecha" if lado > 0.0 else "izquierda"],
				movs.has("Tic Tac Over") and pl.global_position.z < O.z - 1.0 and pl.is_on_floor() and r.peor < 0.15, str(r) + str(movs) + str(pl.global_position - O))
			limpia()
			await espera(2)
			if film != "" and h > 1.8: return
