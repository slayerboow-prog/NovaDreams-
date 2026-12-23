extends Node3D
## La muestra de acabado dentro del juego de verdad: personaje, cámara, física y controles reales.
##   -- --data=<dir> --out=<dir> [--solo=carrera,valla...]   (con --write-movie graba el recorrido)
var game: Node
var player: PlayerController
var ruinas: MuestraRuinas
var arg := {}
var _script: Callable
var _f := 0
var n_shot := 0

func _init() -> void:
	Settings.trick_controls = 5
	Settings.giro_in_salto = true

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	HumanModel.modelo = arg.get("modelo", HumanModel.NUEVO)
	Settings.motion_blur = arg.has("write") or arg.get("solo", "") == "video"
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	game.start_mode("freerun")
	player = game.player
	game.drop_city()
	if game.crowd:
		game.crowd.visible = false
	var m := MuestraRuinas.new()
	ruinas = m
	game.add_child(m)
	m.optimo = arg.has("optimo")
	m.build(arg.data)
	var e := Environment.new()
	game.env.environment = e
	game.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	m.ambiente(e, game.sun)
	for z in game.find_children("*", "", true, false):
		if z is ZoneAtmosphere:
			z.process_mode = Node.PROCESS_MODE_DISABLED
	CameraRig.far_dist = 400.0
	game.router.enabled = true
	game.router.scripted = _drive
	var solo: String = arg.get("solo", "puente,carrera,valla,mortal,calle")
	for k in solo.split(","):
		await call("_" + k)
	print("tris ", m.tris, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitivas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " texturas MB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576)
	get_tree().quit()

func _drive(i: InputIntent, _frame: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_held = false
	i.tuck = false
	if _script.is_valid():
		_script.call(i, _f)
	_f += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func until(c: Callable, mx: int) -> bool:
	for i in mx:
		if c.call():
			return true
		await get_tree().physics_frame
	return false

func place(p: Vector3, d: Vector3) -> void:
	_script = Callable()
	player.set_spawn(Transform3D(Basis(), p), d)
	player.respawn()
	game.camera.snap()
	await frames(20)
	_f = 0

func shot(n: String) -> void:
	game.ui.visible = arg.has("hud")
	if not arg.has("out"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/j_%s.jpg" % [arg.out, n], 0.94)
	print(n, " pos ", player.global_position, " estado ", player.state)

## Retratos del personaje en la plaza: mismas cámaras siempre, para comparar versiones.
##   --modelo=res://… cambia el modelo; --tomas=cara,… solo esas
func _retrato() -> void:
	game.ui.visible = false
	await place(Vector3(17.0, 0.1, 11.0), Vector3(-0.75, 0, 0.66).normalized())
	await frames(60)
	var c := Camera3D.new()
	add_child(c)
	c.near = 0.02
	c.make_current()
	var f := Vector3(-0.75, 0, 0.66).normalized()      # hacia donde mira
	var d := f.cross(Vector3.UP)                        # su derecha
	var o := player.global_position
	# nombre: [delante, lado, altura, altura a la que mira, lado al que mira, campo]
	var T := {"v_frontal": [3.1, 0.0, 1.1, 0.95, 0.0, 40.0], "v_trasera": [-3.1, 0.0, 1.1, 0.95, 0.0, 40.0], "v_lateral": [0.0, 3.1, 1.1, 0.95, 0.0, 40.0],
		"entero": [2.9, 0.9, 1.35, 0.95, 0.0, 42.0], "espalda": [-2.8, -1.0, 1.4, 0.95, 0.0, 42.0], "torso": [1.25, 0.45, 1.35, 1.22, 0.0, 40.0],
		"cara": [0.85, 0.32, 1.66, 1.62, 0.0, 26.0], "perfil": [0.12, 0.95, 1.66, 1.6, 0.0, 26.0], "mano": [0.75, 0.75, 0.95, 0.88, 0.28, 32.0],
		"pantalon": [1.25, 0.7, 0.75, 0.55, 0.0, 44.0], "zapas": [0.95, 0.65, 0.38, 0.08, 0.0, 32.0]}
	var solo := (arg.get("tomas", "") as String).split(",", false)
	for n in T:
		if not solo.is_empty() and not n in solo:
			continue
		var t: Array = T[n]
		c.fov = t[5]
		c.look_at_from_position(o + f * t[0] + d * t[1] + Vector3(0, t[2], 0), o + d * t[4] + Vector3(0, t[3], 0))
		await frames(3)
		await shot(n)
	# de frente a la cara, mire donde mire
	if solo.is_empty() or "frente" in solo:
		var sk: Skeleton3D = game.rig.human.skeleton
		var hb := sk.find_bone("Head")
		var hg := sk.global_transform * sk.get_bone_global_pose(hb)
		var fr := ((hg.basis * sk.get_bone_global_rest(hb).basis.inverse()) * Vector3.BACK).normalized()
		var o2 := hg.origin + Vector3(0, 0.06, 0)
		print("CARA ", hb, " ", hg.origin, " ", fr)
		c.fov = 26.0
		c.look_at_from_position(o2 + fr.rotated(Vector3.UP, 0.25) * 0.95 + Vector3(0, 0.03, 0), o2)
		await frames(3)
		await shot("frente")

func _puente() -> void:
	await place(Vector3(1.2, 0.35, 13.6), Vector3.FORWARD)
	await frames(40)
	await shot("puente")

func _carrera() -> void:
	await place(Vector3(1.0, 0.35, 11.5), Vector3.FORWARD)
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
	await until(func(): return player.global_position.z < 1.5, 240)
	await shot("carrera")
	await until(func(): return player.global_position.z < -5.0, 240)
	await shot("arco")
	_script = Callable()

func _valla() -> void:
	await place(Vector3(-3.95, 0.1, 0.6), Vector3.FORWARD)
	var st := {"p": false}
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
		i.jump_pressed = not st.p and player.global_position.z < -4.7
		st.p = st.p or i.jump_pressed
	await until(func(): return player.state == PlayerController.State.VAULT and player.vault_progress() > 0.5, 260)
	var c := Camera3D.new()                       # cámara lateral de comprobación
	add_child(c)
	c.fov = 58
	c.look_at_from_position(Vector3(-0.6, 1.75, -4.4), Vector3(-4.3, 1.05, -7.4))
	c.make_current()
	await shot("valla")
	game.camera.cam.make_current()
	await frames(20)

func _mortal() -> void:
	await place(Vector3(1.6, 0.1, -1.0), Vector3(1, 0, -0.35).normalized())
	_script = func(i: InputIntent, k: int):
		i.jump_pressed = k == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if k == 3 else Vector2.ZERO
		i.tuck = k > 3 and k < 12
	await until(func(): return player.tricks.total_pitch > 2.6, 120)
	await shot("mortal")
	await frames(40)

## Cruce del puente de entrada: cada vano cede 0,5 s después de pisarlo. Montaje para comparar largos, no la mecánica final.
func _cruce() -> void:
	var l := float(ruinas.man.largo)
	game.ui.visible = false
	await place(Vector3(-l - 13, 0.1, 0.3), Vector3.RIGHT)
	print("inicio fotograma ", Engine.get_frames_drawn())
	await frames(24)
	if arg.has("out"):
		await shot("llegada")
	var v: Array = ruinas.man.vanos
	var t := {"a": -1, "b": -1, "n": 0}
	var cola := []
	_script = func(i: InputIntent, k: int):
		var x := player.global_position.x
		i.move = hacia(Vector3(9, 0, 3.5) if x > -1.0 else Vector3(x + 6, 0, 0))
		i.sprint = true
		if x > -l and t.a < 0: t.a = k
		if arg.has("traza") and k % 12 == 0: print("cruce traza ", k, " ", player.global_position.snappedf(0.01), " v ", snappedf(player.velocity.length(), 0.1), " e ", player.state)
		if x > 0 and t.b < 0: t.b = k
		if t.n < v.size() and x > float(v[t.n][1]):
			cola.append([k + 30, t.n])
			t.n += 1
		while not cola.is_empty() and k >= int(cola[0][0]):
			ruinas.caer(cola.pop_front()[1])
	if arg.has("lado"):                       # para el vídeo: cámara que acompaña desde el foso
		var c := Camera3D.new()
		add_child(c)
		c.fov = 58
		c.make_current()
		for i in int(60.0 * (l + 13.0) / 8.0 + 330.0):
			var x := clampf(player.global_position.x, -l, 0.0) - 3.0
			c.look_at_from_position(Vector3(x + 1.0, 1.4, 12.0), Vector3(x, -1.2, 0))
			await get_tree().physics_frame
		_script = Callable()
		return
	await until(func(): return player.global_position.x > -l * 0.42, 1500)
	if arg.has("out"):
		await shot("mitad")
		var c := Camera3D.new()
		add_child(c)
		c.fov = 55
		var x := player.global_position.x
		c.look_at_from_position(Vector3(x + 3.5, -0.6, 10.5), Vector3(x - 1.5, -0.9, 0))
		c.make_current()
		await shot("lateral")
		game.camera.cam.make_current()
	await until(func(): return player.global_position.x > 5.0, 1500)
	print("largo ", l, " cruce ", (int(t.b) - int(t.a)) / 60.0, " s, llega a y ", player.global_position.y)
	_script = Callable()
	await frames(75)
	if arg.has("out"):
		var c := Camera3D.new()
		add_child(c)
		c.fov = 60
		c.look_at_from_position(Vector3(-l * 0.5 + 2, 7, 15), Vector3(-l * 0.5 + 1, -2, 0))
		c.make_current()
		await shot("despues")
		game.camera.cam.make_current()

## La entrada: el puente cede mientras se cruza. Dos arcos se abren por delante (hay que saltarlos) y el resto cae detrás.
var _guion := []
func _armar(tr := true) -> Derrumbe:
	var d := ruinas.derrumbe
	d.enlazar(game)
	d.golpea.connect(func(e, f): print("GOLPE t ", snappedf(d._t, 0.01), " fuerza ", snappedf(f, 0.01), " empuje ", (e as Vector3).snappedf(0.1), " vida ", snappedf(game.rpg.health, 0.1), " en ", player.global_position.snappedf(0.1)))
	var v: Array = ruinas.man.vanos
	# [x que lo dispara, vano, segundos de aviso, orden]
	var cen := [[2, 0.0], [1, 0.07], [3, 0.12]]
	_guion = [[v[1][1], 3, 1.0, cen], [v[1][1] + 1.5, 1, 1.5, []], [v[2][1] + 0.6, 2, 1.3, []], [v[3][1] + 0.4, 5, 1.0, cen],
		[v[4][1] + 0.2, 3, 0.0, [[0, 0.5], [4, 0.75]]], [v[4][1] + 0.6, 4, 1.4, []], [v[6][1] + 0.2, 5, 0.0, [[0, 0.45], [4, 0.7]]], [v[6][1] + 0.4, 6, 1.3, []]]
	return d

func _pilas(d: Derrumbe) -> void:          # la pila cede cuando ya no la sujetan los arcos de los lados
	for i in d.vanos:
		if i > 100 and not d.cede(i):
			var a: Derrumbe.Vano = d.vanos.get(i - 101)
			var b: Derrumbe.Vano = d.vanos.get(i - 100)
			if a and b and [a, b].all(func(q): return q.trozos.all(func(t): return t.libre)):
				d.ceder(i, 0.8)

func _derrumbe() -> void:
	var l := float(ruinas.man.largo)
	game.ui.visible = false
	var d := _armar()
	await place(Vector3(-l - 11, 0.1, 0.3), Vector3.RIGHT)
	print("inicio fotograma ", Engine.get_frames_drawn())
	await frames(24)
	var st := {"salto": 0, "min": 9.0, "ms": 0.0, "fin": -1, "peor": 0.0}
	var golpes := [0]
	d.impacto.connect(func(_p, _f): golpes[0] += 1)
	var bordes := [ruinas.man.vanos[3][1] + 3.75 * 0.235, ruinas.man.vanos[5][1] + 3.75 * 0.235]
	var esp := int(arg.get("parar", "0"))
	_script = func(i: InputIntent, k: int):
		var x := player.global_position.x
		st.min = minf(st.min, player.global_position.y) if x < 2.0 else st.min
		i.move = hacia(Vector3(8, 0, 4.4) if x > 1.0 else Vector3(x + 6, 0, 0)) if x < 7.0 else Vector2.ZERO
		i.sprint = not arg.has("trote")
		i.jump_held = k - int(st.get("sf", -99)) < 14
		if st.salto < 2 and x > float(bordes[st.salto]) - 0.75:
			i.jump_pressed = true
			i.jump_held = true
			st.salto += 1
			st["sf"] = k
		while not _guion.is_empty() and x > float(_guion[0][0]):
			var g: Array = _guion.pop_front()
			d.ceder(g[1], g[2], g[3])
		_pilas(d)
		if arg.has("traza") and k % 10 == 0: print(k, " x ", snappedf(x, 0.1), " y ", snappedf(player.global_position.y, 0.01), " v ", snappedf(player.velocity.length(), 0.1), " e ", player.state, " act ", d.activos)
	var c: Camera3D
	if arg.has("lado"):
		c = Camera3D.new()
		add_child(c)
		c.fov = 58
		c.make_current()
	var tomas := (arg.get("tomas", "") as String).split(",", false)
	var dur := int(arg.get("dur", "720"))
	for k in dur:
		if c:
			var x := clampf(player.global_position.x, -l, 0.0) - 3.5
			if arg.lado == "fijo": x = -l * 0.5 + 2.0
			c.look_at_from_position(Vector3(x + 1.0, 0.9, 11.8), Vector3(x, -1.7, 0))
		await get_tree().physics_frame
		var ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		if k > 30: st.peor = maxf(st.peor, ms)
		st["dib"] = maxi(int(st.get("dib", 0)), int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		if k == 40: st["dib0"] = int(st.dib)
		if str(k) in tomas:
			await shot("d%03d" % k)
	_script = Callable()
	var firmes := 0
	var total := 0
	for i in d.vanos:
		for t in d.vanos[i].trozos:
			total += 1
			firmes += int(t.firme)
	print("DERRUMBE cruza ", player.global_position.x > 0.0, " y mínima ", snappedf(st.min, 0.01), " trozos ", total, " firmes ", firmes, " simulados a la vez ", d.max_activos, " impactos ", golpes[0], " dibujos antes ", st.get("dib0"), " máximo ", st.get("dib"), " física peor ms ", snappedf(st.peor, 0.1))

## Seguridad del derrumbe con el personaje real. --caso=foso (quieto debajo mientras cae todo) | parado (se queda sobre un arco que cede)
## La columna del sur: se pisa la losa, cae cruzada sobre el foso y se vuelve por encima. La otra se parte en la plaza.
func _columna() -> void:
	game.ui.visible = false
	var d := _armar()
	var losa := Vector3(20, 0, 13.2)
	await place(Vector3(26.5, 0.1, 9.5) if not arg.has("bajo") else Vector3(20, 0.1, 35.6), Vector3(-0.8, 0, 0.5).normalized())
	print("inicio fotograma ", Engine.get_frames_drawn())
	var st := {"t": -1, "mx": 0.0, "min": 9.0, "sube": -1, "sf": -99, "bail": 0}
	player.bailed.connect(func(_r): st.bail += 1)
	if arg.has("bajo"):
		d.ceder(200, 1.6)
	d.tramo_roto.connect(func(v, _s): if v == 200 and not arg.has("bajo"): d.ceder(201, 1.1))
	var col: Derrumbe.Columna = d.vanos[200]
	_script = func(i: InputIntent, k: int):
		var p := player.global_position
		var dz := ruinas.grupo(290)
		if Vector2(p.x - losa.x, p.z - losa.z).length() < 0.8 and st.t < 0:
			st.t = k
			d.ceder(200, 1.6)
		dz.position.y = move_toward(dz.position.y, -0.11 if st.t >= 0 else 0.0, 0.006)
		if arg.has("bajo"):              # se queda donde cae y, ya caída, sale andando de lado
			if k == 500: print("  bajo la columna: ", p.snappedf(0.01), " sólida ", col.echada)
			i.move = hacia(Vector3(26, 0, p.z)) if k > 500 and p.x < 25.0 else Vector2.ZERO
			return
		if st.t < 0:
			i.move = hacia(losa)
		elif k - st.t < 60:
			i.move = hacia(Vector3(24.5, 0, 14.5))
		elif col.echada:
			if p.z < 17.4 and p.y < 1.2:
				i.move = hacia(Vector3(20, 0, 25)) if absf(p.x - 20) < 0.35 else hacia(Vector3(20, 0, 15.6)) * clampf(p.distance_to(Vector3(20, p.y, 15.6)) * 0.4, 0.25, 1.0)
				if absf(p.x - 20) < 0.5 and p.z > 16.2 and k - st.sf > 40:
					st.sf = k
			else:
				i.move = hacia(Vector3(20, 0, p.z + 5)) if p.z < 40 else Vector2.ZERO
				if p.z > 17.0 and p.z < 18.6 and p.y < 2.0 and k - st.sf > 40:
					st.sf = k
			i.sprint = p.y > 1.8 and p.z > 20.0
			i.jump_pressed = k == st.sf
			i.jump_held = k - st.sf < 16
			if p.z > 20 and p.z < 34: st.min = minf(st.min, p.y)
		if arg.has("traza") and k % 20 == 0: print(k, " ", p.snappedf(0.01), " e ", player.state, " th ", snappedf(col.th, 0.01), " om ", snappedf(col.om, 0.01), " act ", d.activos)
	var c: Camera3D
	if arg.has("lado"):
		c = Camera3D.new()
		add_child(c)
		c.fov = 60
		c.make_current()
		if arg.lado == "plaza":
			c.look_at_from_position(Vector3(23.0, 2.4, 17.0), Vector3(25.2, 2.0, 8.6))
		else:
			c.look_at_from_position(Vector3(37.5, 6.5, 33.0), Vector3(20.5, 4.0, 24.5))
	var tomas := (arg.get("tomas", "") as String).split(",", false)
	var dur := int(arg.get("dur", "1000"))
	for k in dur:
		await get_tree().physics_frame
		if str(k) in tomas:
			await shot("c%04d" % k)
	_script = Callable()
	var p := player.global_position
	print("COLUMNA ", "bajo" if arg.has("bajo") else "cruza", " fin ", p.snappedf(0.01), " y mínima sobre el foso ", snappedf(st.min, 0.01), " caídas ", st.bail, " echada ", col.echada, " botes ", col.botes, " vuelco s ", snappedf(col.t, 0.1), " activos ", d.activos)
	var bajos := 0
	for v in [200, 201]:
		for t in d.vanos[v].trozos:
			if t.body.position.y < -0.2 and v == 201: bajos += 1
	print("  hundidos en la plaza ", bajos, "  velocidad al pararse ", snappedf(d.parada_max, 0.001), "  huella ", snappedf(d.vanos[201].trozos.reduce(func(a, t): return a + t.body.position.x + t.body.position.z * 3.0, 0.0), 0.001))

func _rodado(d: Derrumbe) -> void:
	var s: Array = d.rodado.map(func(q): return q[0])
	var m: Array = d.rodado.map(func(q): return q[1])
	s.sort()
	m.sort()
	var arriba := 0
	var masa := 0.0
	for i in d.vanos:
		for t in d.vanos[i].trozos:
			if t.libre and is_instance_valid(t.body) and t.body.position.y > -3.4:
				arriba += 1
				masa += t.body.mass / 1000.0
	print("ARRIBA ", arriba, " trozos, ", snappedf(masa, 0.1), " t")
	print("REPOSO velocidad al darse por quieto, máx ", snappedf(d.parada_max, 0.001), " m/s; tras el primer golpe se mueven (mediana, máx) ", snappedf(s[s.size() / 2], 0.1), " / ", snappedf(s[-1], 0.1), " s y ", snappedf(m[m.size() / 2], 0.1), " / ", snappedf(m[-1], 0.1), " m")

func _seguro() -> void:
	var d := _armar()
	var caso: String = arg.get("caso", "foso")
	var x: float = float(ruinas.man.vanos[4][0]) if caso == "foso" else float(ruinas.man.vanos[3][0])
	await place(Vector3(x, -5.8 if caso == "foso" else 0.1, 0.5), Vector3.BACK)
	await frames(40)
	var p0 := player.global_position
	var mal := {"empuje": 0.0, "bail": 0}
	player.bailed.connect(func(_r): mal.bail += 1)
	for i in [1, 2, 3, 4, 5, 6]:
		d.ceder(i, 1.0 + 0.2 * i)
	for k in 1300:
		_pilas(d)
		if caso == "foso":
			mal.empuje = maxf(mal.empuje, Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length())
		await get_tree().physics_frame
	var p1 := player.global_position
	# ¿puede salir por su pie? prueba los cuatro rumbos, con salto
	var mejor := 0.0
	for r in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		var a := player.global_position
		_f = 0
		_script = func(i: InputIntent, k: int):
			i.move = hacia(player.global_position + r * 5.0)
			i.jump_pressed = k % 45 == 20
			i.jump_held = k % 45 > 20 and k % 45 < 32
		await frames(130)
		_script = Callable()
		await frames(20)
		mejor = maxf(mejor, a.distance_to(player.global_position))
	var hundidos := 0
	var sin_firme := 0
	var suma := 0.0
	for i in d.vanos:
		for t in d.vanos[i].trozos:
			sin_firme += int(not t.firme)
			if is_instance_valid(t.body):
				hundidos += int(t.body.global_position.y < -6.3)
				suma += t.body.global_position.x * 3.0 + t.body.global_position.y * 7.0 + t.body.global_position.z
	_rodado(d)
	print("SEGURO ", caso, " queda en y ", snappedf(p1.y, 0.01), " empujado ", snappedf(mal.empuje, 0.02), " m, caídas ", mal.bail, ", sale andando ", snappedf(mejor, 0.1), " m, trozos hundidos ", hundidos, " sin asentar ", sin_firme, " huella ", snappedf(suma, 0.001))

func _hud() -> void:
	arg["hud"] = "1"
	await place(Vector3(0.6, 0.1, 2.5), Vector3(-0.25, 0, -1).normalized())
	await frames(420)                             # los avisos de zona del juego ya se han ido
	await shot("hud")

func _calle() -> void:
	await place(Vector3(-0.4, 0.1, -13.2), Vector3.BACK)
	await frames(20)
	await shot("calle")

## Rumbo a un punto del mundo, en ejes de la cámara (como lo daría el joystick)
func hacia(p: Vector3) -> Vector2:
	var d := (p - player.global_position) * Vector3(1, 0, 1)
	var b: Basis = game.camera.cam.global_transform.basis
	var fw := (-b.z * Vector3(1, 0, 1)).normalized()
	var rt := (b.x * Vector3(1, 0, 1)).normalized()
	return Vector2(d.dot(rt), d.dot(fw)).normalized()

func _video() -> void:
	game.ui.visible = false
	await place(Vector3(1.2, 0.1, 16.5), Vector3.FORWARD)
	print("inicio fotograma ", Engine.get_frames_drawn())
	await frames(20)
	var st := {"p": false}
	_script = func(i: InputIntent, _k: int):
		var q := player.global_position
		i.move = hacia(Vector3(1.2, 0, 4.0) if q.z > 5.5 else Vector3(-4.2, 0, 0.6 if q.z > 1.6 else -12.0))
		i.sprint = true
		i.jump_pressed = not st.p and q.z < -4.7
		st.p = st.p or i.jump_pressed
	await until(func(): return player.global_position.z < -8.4, 600)
	print("valla: ", player.global_position)
	_script = Callable()
	await frames(20)
	await _mortal()
	await frames(20)
	await place(Vector3(-0.5, 0.1, -5.0), Vector3.FORWARD)
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
	await until(func(): return player.global_position.z < -22.5, 500)
	print("escalera: ", player.global_position)
	_script = Callable()
	await frames(40)

## La ropa en movimiento: cámara lateral que acompaña al atleta en carrera, frenada, salto y mortal.
func _ropa() -> void:
	var c := Camera3D.new()
	add_child(c)
	c.fov = 36.0
	var n := [0]
	var fw := [Vector3.FORWARD]
	var toma := func(nom: String, cada: int, veces: int, lado: float) -> void:
		for k in veces:
			await frames(cada)
			var p: Vector3 = game.rig.human.skeleton.global_transform * game.rig.human.skeleton.get_bone_global_pose(game.rig.human.skeleton.find_bone("spine_01")).origin
			if Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
				fw[0] = Vector3(player.velocity.x, 0, player.velocity.z).normalized()
			c.look_at_from_position(p + (fw[0] as Vector3).rotated(Vector3.UP, lado) * 3.4 + Vector3(0, 0.25, 0), p)
			c.make_current()
			await shot("%02d_%s%d" % [n[0], nom, k])
			n[0] += 1
	await place(Vector3(1.0, 0.1, 1.0), Vector3.FORWARD)
	_script = func(i: InputIntent, _k: int):
		i.move = Vector2(0, 1)
		i.sprint = true
	await frames(16)
	await toma.call("corre", 5, 6, -1.2)
	_script = Callable()
	await toma.call("frena", 7, 3, -1.2)
	await place(Vector3(1.6, 0.1, -1.0), Vector3(1, 0, -0.35).normalized())
	_script = func(i: InputIntent, k: int):
		i.jump_pressed = k == 0
		i.jump_held = true
		i.flick = Vector2(0, -1) if k == 3 else Vector2.ZERO
		i.tuck = k > 3 and k < 12
	await toma.call("mortal", 7, 9, 1.4)
	await toma.call("aterriza", 5, 3, 1.4)


## Medida: guarda las mallas ya deformadas en cada instante de cada movimiento (las compara tests/muestra_ruinas/atraviesa.py)
func _medir() -> void:
	var mov := {"corre": [70, func(i: InputIntent, _k: int):
			i.move = Vector2(0, 1)
			i.sprint = true],
		"salto": [70, func(i: InputIntent, k: int):
			i.jump_pressed = k == 0
			i.jump_held = k < 12],
		"atras": [90, _gesto.bind(Vector2(0, -1))], "delante": [90, _gesto.bind(Vector2(0, 1))], "lado": [90, _gesto.bind(Vector2(1, 0))],
		"giro": [90, func(i: InputIntent, k: int):
			_gesto(i, k, Vector2(0, -1))
			i.twist = 1.0 if k > 4 and k < 30 else 0.0]}
	var ms := {}
	for mi in game.rig.human.find_children("*", "MeshInstance3D", true, false):
		ms[String(mi.name)] = mi
	print("MALLAS ", ms.keys())
	for n in ["camiseta", "pantalon", "piel"]:      # en reposo, con sus triángulos
		var me: Mesh = (ms[n] as MeshInstance3D).mesh
		var fi := FileAccess.open("%s/%s.idx" % [arg.out, n], FileAccess.WRITE)
		var fv := FileAccess.open("%s/reposo_%s.bin" % [arg.out, n], FileAccess.WRITE)
		var o := 0
		for s in me.get_surface_count():
			var ar := me.surface_get_arrays(s)
			fv.store_buffer((ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
			for x in ar[Mesh.ARRAY_INDEX]:
				fi.store_32(x + o)
			o += (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		fi.close()
		fv.close()
	for m in mov:
		if arg.has("mov") and not m in (arg.mov as String).split(","):
			continue
		await place(Vector3(1.6, 0.1, -1.0), Vector3(1, 0, -0.35).normalized())
		_script = mov[m][1]
		for k in int(mov[m][0]) / 3:
			await frames(3)
			await RenderingServer.frame_post_draw
			for n in ["camiseta", "pantalon", "piel"]:
				var am: ArrayMesh = (ms[n] as MeshInstance3D).bake_mesh_from_current_skeleton_pose()
				var f := FileAccess.open("%s/%s_%02d_%s.bin" % [arg.out, m, k, n], FileAccess.WRITE)
				for s in am.get_surface_count():
					var ar := am.surface_get_arrays(s)
					f.store_buffer((ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
				f.close()

func _gesto(i: InputIntent, k: int, g: Vector2) -> void:
	i.jump_pressed = k == 0
	i.jump_held = true
	i.flick = g if k == 3 else Vector2.ZERO
	i.tuck = k > 3 and k < 12
