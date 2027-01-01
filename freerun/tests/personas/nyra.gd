extends Node
## Nyra, jugando de verdad: trabaja, te oye, habla con respuestas, lo recuerda y se aparta.
##   godot --headless --fixed-fps 60 res://tests/personas/nyra.tscn
var bien := 0
var mal := 0
func check(n: String, ok: bool, q := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + q)
	if ok: bien += 1
	else: mal += 1

func espera(s: float) -> void:
	for i in int(s * 60): await get_tree().physics_frame

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var r := RuinasRun.entrar(game)
	var pl: PlayerController = game.player
	var v := r.nyra
	pl.teleport(Vector3(-132, 4.1, -41), Vector3.RIGHT) if pl.has_method("teleport") else pl.set_global_position(Vector3(-132, 4.1, -41))
	await espera(1.0)
	check("Está en su campamento y trabajando", v.estado == "trabaja" and v.p.sitio().distance_to(RuinasRun.NYRA[0][0]) < 0.6, str(v.p.sitio()))
	# pies en el suelo y cabeza a su altura
	var sk := v.p.sk
	var pie: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_l")).origin).y
	check("Los pies, en el suelo", absf(pie - v.p._suelo_y - 0.08) < 0.07, "%.2f" % (pie - v.p._suelo_y))
	var vistos := {}
	var lejos := 0.0
	var ant := v.p.sitio()
	var salto := 0.0
	for i in 60 * 70:
		await get_tree().physics_frame
		vistos[v._i] = true
		salto = maxf(salto, ant.distance_to(v.p.sitio()))
		ant = v.p.sitio()
		if v.estado == "trabaja": lejos = maxf(lejos, Vector2(ant.x, ant.z).distance_to(Vector2(RuinasRun.NYRA[v._i][0].x, RuinasRun.NYRA[v._i][0].z)))
	check("Va de una tarea a otra andando", vistos.size() == 3 and lejos < 0.8, "tareas %d, desvío %.2f m" % [vistos.size(), lejos])
	check("Nunca da un salto", salto < 0.09, "%.3f m por fotograma" % salto)
	# te oye
	var h := v.p.sitio() + Vector3(2.4, 0.1, 0.6)
	pl.global_position = h
	pl.velocity = Vector3.ZERO
	await espera(1.6)
	check("Te oye llegar, se vuelve y levanta la cresta", v.estado == "mira" and v.p._cr > 0.4, "%s %.2f" % [v.estado, v.p._cr])
	var d := (pl.global_position - v.p.sitio()).normalized()
	await espera(1.5)
	check("Te mira a ti", v.p.act.rumbo_ahora().dot(d) > 0.9, "%.2f" % v.p.act.rumbo_ahora().dot(d))
	if v.textos == null:
		print("(sus frases aún no están aprobadas: no se prueban)")
	else:
		check("Ofrece hablar", game.ui.touch.usable == "HABLAR", game.ui.touch.usable)
		pl.usa_buffer = 0.2
		await espera(0.3)
		var c := v.charla
		check("Se abre la conversación con su cámara", c != null and get_viewport().get_camera_3d() == c._cam)
		c.sigue()
		await espera(0.2)
		check("Hay dos respuestas", c.opciones().size() == 2)
		c.elige(0)
		for i in 3: c.sigue()
		check("Te pregunta quién te guía", c.id == "quien" and c.opciones().size() == 3, c.id)
		c.elige(1)
		check("Mentirle la enfada", v.p._animo == "furia")
		for i in 12:
			if is_instance_valid(c) and v.charla != null: c.sigue()
		await espera(0.5)
		check("Al acabar vuelve el juego", v.charla == null and get_viewport().get_camera_3d() == game.camera.cam and not game.router.scripted.is_valid())
		check("Recuerda la mentira", v.memoria().get("quien") == "mentira")
		check("La próxima vez te lo dice", v.textos.toca(v.memoria(), r) == "vuelve_mentira")
	# corre hacia ella
	v.estado = "mira"
	pl.global_position = v.p.sitio() + Vector3(5.0, 0.1, 0)
	pl.velocity = Vector3(-7, 0, 0)
	var aparta := false
	for i in 60:
		pl.velocity.x = -7.0
		await get_tree().physics_frame
		aparta = aparta or v.estado == "aparta"
	check("Se aparta si le corres encima", aparta)
	print("bien, %d · mal, %d" % [bien, mal])
	get_tree().quit(mal)
