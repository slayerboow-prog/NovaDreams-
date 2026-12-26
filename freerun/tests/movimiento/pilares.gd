extends Node3D
## Restos de columna de las Ruinas: un toque de SALTO sube encima y salta de uno a otro; el kong solo sale manteniendo 1 s.
##   godot --headless --fixed-fps 60 res://tests/movimiento/pilares.tscn [-- --parte=quieto|andando|sprint|superficies]   (sin parte: todo)
var game: Node
var player: PlayerController
var guion := Callable()
var f := 0
var movs: Array[String] = []
var bien := 0
var mal := 0

func ok(n: String, c: bool, d := "") -> void:
	bien += int(c); mal += int(not c)
	print("[OK]   " if c else "[FAIL] ", n, "" if c else "  " + d)

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _entrada(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO; i.sprint = false; i.jump_held = false; i.jump_pressed = false; i.kong_hold = false
	i.tuck = false; i.grab_pressed = false; i.pattern = {}
	if guion.is_valid(): guion.call(i)
	f += 1

func hacia(v: Vector3) -> Vector2:
	var y := player.camera_yaw
	v = Vector3(v.x, 0, v.z).normalized()
	return Vector2(v.dot(Vector3(cos(y), 0, -sin(y))), v.dot(Vector3(-sin(y), 0, -cos(y))))

func pon(p: Vector3, mira: Vector3) -> void:
	guion = Callable()
	player.set_spawn(Transform3D(Basis(), p), mira)
	player.respawn()
	player.camera_yaw = atan2(-mira.x, -mira.z)
	await frames(12)
	movs.clear(); f = 0

func encima(q: Dictionary) -> bool:
	var d: Vector3 = player.global_position - (q.to as Vector3)
	return player.state == PlayerController.State.GROUND and absf(d.y) < 0.15 and Vector2(d.x, d.z).length() < float(q.r) + 0.1

func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	var viejo = SaveData.records.get(RuinasRun.CLAVE, null)
	var run := RuinasRun.entrar(game)
	player = game.player
	game.router.scripted = _entrada
	player.move_performed.connect(func(n, _q, _i): movs.append(n))
	await frames(40)
	var s := player.sensor
	var P := []
	for m in run.plaza.man.get("macizos", []):
		var c := Vector3.ZERO; var alto := -INF
		for q in m: alto = maxf(alto, q[1])
		var n := 0
		for q in m:
			if q[1] > alto - 0.12: c += Vector3(q[0], q[1], q[2]); n += 1
		c = run.plaza.to_global(c / n)
		var h := s.ray(c + Vector3.UP * 0.4, c - Vector3.UP * 0.4)
		var h2 := s.ray(c + Vector3.UP * 2.6, c - Vector3.UP * 0.4)      # desde arriba: si hay un fuste encima no es un remate
		if h.is_empty() or h2.is_empty() or absf(h2.position.y - h.position.y) > 0.05: continue
		var a := player._medida_pilar(h.position, Vector3.FORWARD, PlayerController.PILAR_ANCHO) if player._es_redondo(h) else {}
		if a.is_empty() or not s.ray(a.to + Vector3.UP * 0.12, a.to + Vector3.UP * 1.75).is_empty(): continue
		# apoyo suelto de verdad: sin un fuste más alto pegado, que no deja sitio para el cuerpo
		if range(8).any(func(i): return not s.ray(a.to + Vector3.UP * 0.9, a.to + Vector3.UP * 0.9 + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 0.6).is_empty()): continue
		P.append(a)
	print("pilares pisables en el mapa: ", P.size(), " de ", run.plaza.man.get("macizos", []).size())
	# 1. Desde el suelo, por todos los lados: quieto a 1,4 y 2,4 m, andando y a sprint; joystick hasta 25° torcido
	var casos := {"quieto": [0, 0], "andando": [0, 0], "sprint": [0, 0]}
	var fallos := []
	var mira_kong := 0
	var parte := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--parte="): parte = a.trim_prefix("--parte=")
	for k in (P.size() if parte != "superficies" else 0):
		var q: Dictionary = P[k]
		for modo: String in casos:
			if parte != "" and parte != modo: continue
			for lado in 6:
				var u := Vector3.FORWARD.rotated(Vector3.UP, TAU * lado / 6.0 + k * 0.7)
				var lejos: float = {"quieto": float(q.r) + (0.7 if lado % 2 == 0 else 1.5), "andando": 3.0, "sprint": 6.0}[modo]
				var de: Vector3 = q.to + u * lejos
				var g := s.ray(de + Vector3.UP * 1.2, de - Vector3.UP * 2.2)
				if g.is_empty() or (g.normal as Vector3).y < 0.9: continue
				var alto: float = q.to.y - g.position.y
				if alto < 0.3 or alto > 1.2: continue
				var libre := true
				for hh in [0.3, 1.0, 1.6]:                 # sin nada más entre medias
					var w := s.ray(g.position + Vector3.UP * hh, Vector3(q.to.x, g.position.y + hh, q.to.z))
					libre = libre and (w.is_empty() or Vector2(w.position.x - q.to.x, w.position.z - q.to.z).length() < float(q.r) + 0.8)
				if not libre: continue
				await pon(g.position + Vector3.UP * 0.05, -u)
				if player.global_position.distance_to(g.position) > 0.3: continue
				var st := {"p": false, "ok": false, "v": ""}
				var torcido := deg_to_rad([0.0, 25.0, -25.0][lado % 3]) if modo == "quieto" else 0.0
				guion = func(i: InputIntent):
					var v: Vector3 = q.to - player.global_position
					var dd := Vector2(v.x, v.z).length()
					if not st.p or player.state == PlayerController.State.AIR:
						i.move = hacia(v.rotated(Vector3.UP, torcido)) * (0.6 if modo == "andando" else 1.0 if modo == "sprint" else 0.5)
						i.sprint = modo == "sprint"
					if not st.p and (modo == "quieto" and f > 1 or modo == "andando" and dd < 1.9 or modo == "sprint" and dd < 2.9):
						i.jump_pressed = true; st.p = true
						st.v = "a %.1f m, %.1f m/s" % [dd, player.speed()]
				for i in 170:
					await frames(1)
					if st.p and (encima(q) or P.any(func(o): return encima(o)) or player.state == PlayerController.State.GROUND and absf(player.global_position.y - q.to.y) < 0.12 and Vector2(player.global_position.x - q.to.x, player.global_position.z - q.to.z).length() < 1.0): st.ok = true; break      # vale el vecino pegado
				casos[modo][1] += 1
				casos[modo][0] += int(st.ok)
				for mv in movs: mira_kong += int("Kong" in mv)
				if not st.ok and fallos.size() < 40: fallos.append("%s h%.2f r%.2f %s en %s → %s est %d · %s" % [modo, alto, q.r, q.to.snapped(Vector3.ONE * .1), player.global_position.snapped(Vector3.ONE * .1), str(movs), player.state, st.v])
	for modo in casos: if parte in ["", modo]: ok("Subir al pilar con un toque, %s: %d de %d" % [modo, casos[modo][0], casos[modo][1]], casos[modo][1] > 5 and casos[modo][0] >= casos[modo][1] * ({"sprint": 0.85, "quieto": 0.75}.get(modo, 0.9)))
	for x in fallos: print("    ", x)
	# 2. De pilar en pilar
	var saltos := [0, 0]
	for a in (P if parte in ["", "superficies"] else []):
		for b in P:
			var v: Vector3 = b.to - a.to
			var pl := Vector2(v.x, v.z).length()
			if a == b or pl < 1.3 or pl > 3.3 or v.y > 0.9 or v.y < -0.9: continue
			if not s.ray(a.to + Vector3.UP * (1.0 + maxf(v.y, 0)), Vector3(b.to.x, a.to.y + 1.0 + maxf(v.y, 0), b.to.z)).is_empty(): continue
			await pon(a.to + Vector3.UP * 0.05, Vector3(v.x, 0, v.z).normalized())
			var st := {"p": false}
			guion = func(i: InputIntent):
				if f < 3: i.move = hacia(v.rotated(Vector3.UP, 0.3)) * 0.4
				if f == 2: i.jump_pressed = true
			var si := false
			for i in 120:
				await frames(1)
				if f > 10 and encima(b): si = true; break
			saltos[1] += 1; saltos[0] += int(si)
			for mv in movs: mira_kong += int("Kong" in mv)
			if not si: print("    de ", a.to.snapped(Vector3.ONE * .1), " a ", b.to.snapped(Vector3.ONE * .1), " queda ", player.global_position.snapped(Vector3.ONE * .1), " ", movs)
	if parte in ["", "superficies"]: ok("De pilar en pilar: %d de %d" % saltos, saltos[1] > 0 and saltos[0] >= saltos[1] * 0.95)
	if parte in ["", "superficies"]: await superficies()
	ok("Ningún toque sacó un kong", mira_kong == 0, str(mira_kong))
	if viejo != null: SaveData.records[RuinasRun.CLAVE] = viejo
	print("%d/%d pruebas superadas (PILARES)" % [bien, bien + mal])
	get_tree().quit(1 if mal else 0)

## Cajones, muros anchos y plataformas: parado, andando y corriendo; y el kong solo manteniendo 1 s y si llega a la altura
func superficies() -> void:
	var o := Vector3(0, 300, 0)
	var piso := StaticBody3D.new(); var pc := CollisionShape3D.new(); var pb := BoxShape3D.new()
	pb.size = Vector3(60, 1, 60); pc.shape = pb; piso.add_child(pc); game.add_child(piso); piso.global_position = o - Vector3.UP * 0.5
	await pon(o + Vector3(0, 0.05, 12), Vector3.FORWARD)
	var y0 := player.global_position.y; var arriba := 0.0
	guion = func(i: InputIntent): i.jump_pressed = f == 2; i.jump_held = f < 14
	for i in 70: await frames(1); arriba = maxf(arriba, player.global_position.y - y0)
	ok("Salto parado: sube %.2f m" % arriba, arriba > 0.65 and arriba < 0.9)
	for alto: float in [0.5, 0.8, 1.0, 1.2, 2.8]:
		var c := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		bx.size = Vector3(5, alto, 5); cs.shape = bx; c.add_child(cs); game.add_child(c); c.global_position = o + Vector3(0, alto * 0.5, 0)
		for modo: String in ["parado", "parado lejos", "corriendo", "mantenido"]:
			if (alto > 1.25) != (modo == "mantenido") and not (modo == "mantenido" and alto > 0.7): continue
			await pon(o + Vector3(0, 0.05, 2.5 + {"parado": 0.8, "parado lejos": 1.9, "corriendo": 9.0, "mantenido": 11.0}[modo]), Vector3.FORWARD)
			var st := {"p": 0, "t": 0}
			guion = func(i: InputIntent):
				var dz: float = player.global_position.z - 2.5
				if modo.begins_with("parado"):
					i.move = hacia(Vector3.FORWARD) * 0.4 if f < 4 else Vector2.ZERO
					i.jump_pressed = f == 3
				elif modo == "corriendo":
					i.move = hacia(Vector3.FORWARD) if st.p == 0 or player.state != PlayerController.State.GROUND else Vector2.ZERO
					i.sprint = true
					if st.p == 0 and dz < 2.8: i.jump_pressed = true; st.p = 1
				else:
					i.move = hacia(Vector3.FORWARD) if player.global_position.y < o.y + 0.4 else Vector2.ZERO
					i.sprint = true
					if dz < 3.2:
						i.kong_hold = true
						if st.p == 0: st.p = 1; i.pattern = {"id": "dive", "side": 1, "loops": 1}
			for i in 230: await frames(1)
			var esta: bool = absf(player.global_position.y - o.y - alto) < 0.12
			var kong := movs.any(func(x): return "Kong" in x)
			if modo == "mantenido":
				ok("Mantener SALTO 1 s ante %.1f m: de cabeza%s" % [alto, " y kong" if alto < 1.25 else ", sin kong (no llega)"], kong == (alto < 1.25), str(movs))
			else:
				ok("Superficie de %.1f m, %s: acaba encima" % [alto, modo], esta and not kong, "%s %s" % [movs, player.global_position - o])
		c.queue_free()
		await frames(2)
	# pasar de largo una caja a la distancia de siempre: con un toque, sin kong
	piso.queue_free()
