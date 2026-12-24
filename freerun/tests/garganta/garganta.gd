extends Node3D
## La Garganta jugada con el atleta, la física y los mandos reales, sin colocarlo a mano entre tramos.
##   godot --headless --fixed-fps 60 res://tests/garganta/garganta.tscn [-- --solo=ida,trampa,salto --fotos=<dir> --cada=n]
var game: Node
var player: PlayerController
var g: Garganta
var arg := {}
var mal := 0
var bien := 0
var total := 0
var _guion := Callable()
var _f := 0
var _fotos := 0
var dentro := 0.0

func _init() -> void:
	Settings.trick_controls = 5
	Settings.giro_in_salto = true

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if arg.has("fotos"):
		DirAccess.make_dir_recursive_absolute(arg.fotos)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	game.start_mode("freerun")
	player = game.player
	game.drop_city()
	if game.crowd:
		game.crowd.visible = false
	for z in game.find_children("*", "", true, false):
		if z is ZoneAtmosphere:
			z.process_mode = Node.PROCESS_MODE_DISABLED
	g = Garganta.new()
	game.add_child(g)
	g.setup(player)
	game.router.enabled = true
	game.router.scripted = _drive
	for c in (arg.get("solo", "ida,trampa,salto") as String).split(","):
		await call("_" + c)
	print("GARGANTA %d/%d" % [bien, bien + mal])
	get_tree().quit(1 if mal else 0)

func ok(c: bool, t: String, d := "") -> void:
	if c: bien += 1
	else: mal += 1
	print(("[OK]   " if c else "[FAIL] ") + t + ("  " + d if d else ""))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _drive(i: InputIntent, _n: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_held = false
	i.tuck = false
	if _guion.is_valid():
		_guion.call(i)
	_f += 1

## Dirección del mundo pasada por el joystick, que es relativo a la cámara
func hacia(i: InputIntent, d: Vector3) -> void:
	d.y = 0
	d = d.normalized()
	var y: float = player.camera_yaw
	i.move = Vector2(d.dot(Vector3(cos(y), 0, -sin(y))), d.dot(Vector3(-sin(y), 0, -cos(y))))
	i.sprint = true

func pon(z: float, x := 0.0) -> void:
	_guion = Callable()
	player.set_spawn(Transform3D(Basis(), Vector3(x, 0.1, z)), Vector3.FORWARD)
	player.respawn()
	game.camera.snap()
	await frames(30)

func foto() -> void:
	if not arg.has("fotos"): return
	total += 1
	if total % int(arg.get("cada", "3")): return
	game.ui.visible = arg.has("hud")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [arg.fotos, _fotos], 0.92)
	_fotos += 1

## Cruza el hueco que hay tras el pilar `i` por el lado `s`. Devuelve cómo acaba.
func cruza(i: int, s: float, doble := false, corre_pared := true) -> Dictionary:
	var borde: float = g.pilares[i].y
	var meta: float = g.pilares[i + 1].x
	var r := {"pared": 0, "llega": false, "salta": 0.0, "vuela": 0.0, "z": 0.0}
	var st := {"pulsa": 0, "salto2": false, "ant": -1}
	_guion = func(it: InputIntent):
		var p := player.global_position
		var x := s * (g.CARA - 0.55)
		if st.salto2: x = -s * (g.CARA - 0.55)
		hacia(it, Vector3((x - p.x) * 0.9, 0, -2.0))
		if not corre_pared: hacia(it, Vector3(-p.x, 0, -2.0))
		var en: bool = player.state == PlayerController.State.WALLRUN
		if p.z < borde + 0.75 and p.y > -0.5 and p.z > meta:
			it.jump_held = true
			if player.state == PlayerController.State.GROUND and st.pulsa == 0:
				it.jump_pressed = true
				st.pulsa = 1
			if doble and en and not st.salto2 and p.z < (borde + meta) * 0.5 + 0.9:
				it.jump_pressed = true
				st.salto2 = true
	for n in 420:
		await get_tree().physics_frame
		await foto()
		var p := player.global_position
		if player.state == PlayerController.State.WALLRUN: r.pared += 1
		if arg.has("traza") and _f % 6 == 0: print("T %.2f %.2f %.2f v%.1f %s ciclo %.2f k %.2f" % [p.x, p.y, p.z, player.horizontal_velocity().length(), PlayerController.State.keys()[player.state], fmod(g.reloj, 5.5), g.paneles[1].k])
		if r.salta == 0.0 and p.y > 0.12: r.salta = p.z
		if p.y > -0.02: r.vuela = r.salta - p.z          # metros que gana antes de bajar del nivel del pilar
		if p.z < meta - 0.5 and player.is_on_floor() and p.y > -0.3:
			r.llega = true; break
		if p.y < Garganta.LECHO + 0.6 and player.is_on_floor(): break
	r.z = player.global_position.z
	r.y = player.global_position.y
	_guion = Callable()
	return r

func espera_paneles() -> void:           # como un jugador: espera a que salgan y arranca
	while true:
		var c := fmod(g.reloj, Garganta.FUERA + Garganta.DENTRO + 1.0)
		if c > 0.15 and c < 0.35: return
		await get_tree().physics_frame
		await foto()

func anda(z: float, x: float, mx := 300) -> bool:
	_guion = func(it: InputIntent):
		hacia(it, Vector3(x, 0, z) - player.global_position)
		it.sprint = false
		it.move *= 0.7
	for n in mx:
		await get_tree().physics_frame
		await foto()
		if Vector2(player.global_position.x - x, player.global_position.z - z).length() < 0.45:
			_guion = Callable()
			return true
	_guion = Callable()
	return false

func _ida() -> void:
	await pon(5.5)
	var r := await cruza(0, 1.0)
	ok(r.llega and r.pared > 20, "primera carrera", str(r))
	await anda(player.global_position.z - 1.0, 1.2)
	await espera_paneles()
	r = await cruza(1, 1.0, true)
	ok(r.llega and r.pared > 30, "la garganta respira: dos paneles y salto de pared", str(r))
	for i in 3:
		var s: float = [1.0, -1.0, 1.0][i]
		r = await cruza(2 + i, s)
		ok(r.llega and r.pared > 20 and g.acertados == i + 1, "la frase: signo %d" % (i + 1), "%s aciertos %d" % [r, g.acertados])
	await frames(270)
	ok(g.abierta and g.reja.position.y > 7.5, "la reja se abre con la frase entera")
	var ocultos := [0]
	var mira := func(): ocultos[0] += 0 if game.rig.visible else 1
	get_tree().physics_frame.connect(mira)
	ok(await anda(g.pilares[-1].x - 6.0, 0.0), "se pasa por debajo de la reja")
	get_tree().physics_frame.disconnect(mira)
	ok(ocultos[0] == 0, "la cámara no pierde al atleta al pasar", "%d pasos" % ocultos[0])

func _respira() -> void:
	await pon(g.pilares[1].x - 0.8, 1.2)
	await espera_paneles()
	var r := await cruza(1, 1.0, true)
	ok(r.llega and r.pared > 30, "dos paneles y salto de pared", str(r))

func _trampa() -> void:
	g.acertados = 0
	await pon(g.pilares[2].y + 6.0, -1.2)
	var r := await cruza(2, -1.0)
	ok(not r.llega and r.y < -3.0, "el panel que miente te lleva al cauce", str(r))
	await frames(60)
	# vuelve por los bloques al mismo pilar, con SALTO como en el juego
	var st := {"ant": 0}
	_guion = func(it: InputIntent):
		var p := player.global_position
		var pie: float = g.pilares[2].y - 4.6
		var fase: bool = absf(p.x) < 0.5 and p.z < pie + 1.2 or st.ant == 1
		if fase: st.ant = 1
		hacia(it, Vector3(-p.x, 0, 2.0) if fase else Vector3(0, 0, pie) - p)
		it.sprint = false
		if fase and _f % 40 == 0: it.jump_pressed = true
		it.jump_held = fase and _f % 40 < 14
	var sube := false
	for n in 900:
		await get_tree().physics_frame
		await foto()
		if player.global_position.y > -0.2 and player.is_on_floor():
			sube = true; break
	_guion = Callable()
	ok(sube, "del cauce se vuelve a subir por los bloques", str(player.global_position))

func _salto() -> void:
	for i in [0, 2]:
		await pon(g.pilares[i].y + (4.6 if i else 6.8))
		var r := await cruza(i, 1.0, false, false)
		ok(not r.llega, "saltando por el centro no se cruza (hueco %d)" % i, str(r))
