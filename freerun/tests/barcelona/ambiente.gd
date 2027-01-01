extends Node
## Peatones y sonido: hay gente y anda por donde debe, se aparta y mira; cada sitio suena a lo suyo; los pasos cambian con el suelo; al salir
## vuelven los sonidos del juego.   -- --lugar=
var game
var p: PlayerController
var ok := 0
var n := 0
var _it := Callable()

func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("AMBIENTE [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func _pon(q: Vector3, d := Vector3.FORWARD) -> void:
	(OriginsRun.active as BcnRun).distrito.reparte(q, true)
	game.place_player_at(q, d)
	p.camera_yaw = atan2(-d.x, -d.z)
	for k in 70: await get_tree().physics_frame

func _ready() -> void:
	var lu := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	game.router.scripted = func(i: InputIntent, _f: int):
		if _it.is_valid(): _it.call(i)
	var fb = game.get_node("Feedback")
	var paso = fb.sounds.step
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	var g := r.gente
	var s := r.sonido
	check("hay red y gente", g != null and g.red.size() > 1000 and g.L.size() > 5, "" if g == null else "%d casillas, %d personas" % [g.red.size(), g.L.size()])
	check("hay sonido", s != null)
	var t0 := Time.get_ticks_usec()
	var fuera := 0
	var mueve := 0.0
	var ini := []
	for a in g.L: ini.append([a, a.p])
	var clase := {}
	for k in 600:
		await get_tree().physics_frame
		if k % 60 == 0:
			for a in g.L:
				clase[a.modo] = true
				if a.modo != "sienta" and g.alto(a.p) == -INF: fuera += 1
	for a in ini: mueve = maxf(mueve, (a[0].p as Vector3).distance_to(a[1]))
	check("nadie fuera de la calle", fuera == 0, str(fuera))
	check("andan", mueve > 5.0, "%.1f m" % mueve)
	check("hacen cosas distintas", clase.size() >= 3, str(clase.keys()))
	t0 = Time.get_ticks_usec()
	for k in 200: g._process(0.0166)
	print("AMBIENTE gente: %.2f ms por imagen en este PC con %d personas" % [(Time.get_ticks_usec() - t0) / 200000.0, g.L.size()])
	check("en la calle se oye la calle", s.sitio == "calle" and s.meta.trafico > -30.0 and s.meta.agua <= BcnSonido.MUDO, s.sitio)
	# carrera hacia alguien: se aparta
	var ap := false
	for a in g.L.duplicate():
		if a.modo != "anda" or a.has("ido"): continue
		var d := Vector3(sin(a.g), 0, cos(a.g))
		var de: Vector3 = a.p + d * 7.0
		if not g.recto(a.p, de): continue
		var yd: float = g.alto(de)      # en cuesta, siete metros más allá el suelo está a otra altura
		if yd == -INF: continue
		de.y = yd
		var antes := g.sustos
		(OriginsRun.active as BcnRun).distrito.reparte(de, true)
		game.place_player_at(de + Vector3.UP * 0.1, -d)
		p.camera_yaw = atan2(d.x, d.z)
		_it = func(i): i.move = Vector2(0, 1)
		var np := s.pasos
		for k in 110: await get_tree().physics_frame
		_it = Callable()
		if np == s.pasos: check("suenan los pasos", false)
		if g.sustos > antes:
			ap = true
			break
	check("se apartan de quien viene corriendo", ap)
	for a in g.L.duplicate().slice(0, 12):      # si la carrera de antes acabó en choque, unos metros más en otra acera
		if s.pasos > 3: break
		if a.modo != "anda" or a.has("ido"): continue
		var d := Vector3(sin(a.g), 0, cos(a.g))
		if not g.recto(a.p, a.p + d * 7.0): continue
		(OriginsRun.active as BcnRun).distrito.reparte(a.p, true)
		game.place_player_at(a.p + d * 1.2 + Vector3.UP * 0.1, d)
		p.camera_yaw = atan2(-d.x, -d.z)
		_it = func(i): i.move = Vector2(0, 1)
		for k in 110: await get_tree().physics_frame
		_it = Callable()
	check("suenan mis pasos", s.pasos > 3, "%d, en %s" % [s.pasos, s.suelo])
	var m0 := g.miradas
	g._miran(40.0)
	check("se paran a mirar un truco", g.miradas > m0)
	# azotea, alcantarilla y caída
	var az: Array = r.distrito.man.azoteas.duplicate()
	az.sort_custom(func(x, y): return x[3] > y[3])
	for q: Array in az.slice(0, 12):
		await _pon(Vector3(q[0], q[1] + 0.4, q[2]))
		if s.sitio == "azotea": break
	check("en la azotea manda el viento", s.sitio == "azotea" and s.meta.viento_alto > -24.0, "%s a %.0f m, viento %.0f dB" % [s.sitio, s.altura, s.meta.viento_alto])
	if not (r.distrito.man.get("pozos", []) as Array).is_empty():
		var z: Array = r.distrito.man.pozos[0]
		await _pon(Vector3(z[0], z[3] + 0.4, z[2]))
		check("bajo tierra, agua y goteo", s.sitio == "subsuelo" and s.meta.goteo > -20.0 and s.meta.pajaros <= BcnSonido.MUDO and s._superficie() in ["tunel", "agua"], "%s, %s" % [s.sitio, s._superficie()])
	p.velocity = Vector3(0, -18, 0)
	p.set_physics_process(false)
	for k in 30: await get_tree().process_frame
	check("cayendo suena el aire", s.meta.aire_oidos > -20.0, "%.0f dB" % s.meta.aire_oidos)
	p.set_physics_process(true)
	for c: String in BcnSonido.PASOS:
		for i in BcnSonido.PASOS[c]:
			if s._trae("paso_%s%d" % [c, i]) == null: check("falta el sonido " + c, false)
	OriginsRun.leave(game, false)
	for k in 5: await get_tree().process_frame
	check("al salir vuelven los sonidos del juego", fb.sounds.step == paso)
	print("AMBIENTE %d/%d" % [ok, n])
	get_tree().quit(0 if ok == n else 1)
