extends Node
## DUELO POR GESTOS: el lector distingue los trazos; acertándolos se gana, sin tocar la pantalla se pierde, y al acabar
## el mando vuelve al jugador.   godot --headless --fixed-fps 60 res://tests/combate/duelo.tscn
## Con FILMA=<carpeta> (y pantalla) guarda fotogramas del duelo acertado.
var game
var _ok := 0
var _n := 0

func check(que: String, bien: bool, nota := "") -> void:
	_n += 1
	if bien: _ok += 1
	print("[%s] Duelo: %s %s" % ["OK" if bien else "FAIL", que, "" if bien else "(%s)" % nota])

func trazo(f: Callable, n := 40) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n: p.append(f.call(float(i) / (n - 1)) + Vector2(sin(i * 12.9) * 2.0, cos(i * 7.3) * 2.0))      # con el temblor del dedo
	return p

func _ready() -> void:
	var c := Vector2(640, 400)
	for q: Array in [
			["izq", func(u): return c + Vector2(-260.0 * u, 18.0 * u)], ["der", func(u): return c + Vector2(240.0 * u, -30.0 * u)],
			["arriba", func(u): return c + Vector2(20.0 * u, -230.0 * u)], ["abajo", func(u): return c + Vector2(-12.0 * u, 220.0 * u)],
			["semi", func(u): return c + Vector2.from_angle(PI + PI * u) * 130.0], ["semi", func(u): return c + Vector2.from_angle(-PI * 1.15 * u) * 90.0],
			["circulo", func(u): return c + Vector2.from_angle(TAU * 1.02 * u) * 120.0], ["circulo", func(u): return c + Vector2.from_angle(0.7 - TAU * 0.93 * u) * Vector2(150, 95)],
			["toque", func(u): return c + Vector2(4.0 * u, 3.0 * u)],
			["der", func(u): return c + Vector2(300.0 * u, 40.0 * sin(u * PI))]]:      # una línea algo curvada sigue siendo una línea
		var r := GestoLector.clasifica(trazo(q[1]), 720.0)
		check("trazo «%s» reconocido" % q[0], r == q[0], r)
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	for i in 60: await get_tree().physics_frame
	var player: PlayerController = game.player
	var rival := Luchador.crea(game, "saqueador")
	check("el rival tiene cuerpo entero", rival.rig.human != null and rival.rig.human.skeleton != null)
	var filma := OS.get_environment("FILMA")
	# 1) acertando todo
	var res := []
	var pasos_bien := []
	var d := Duelo.lanza(game, rival)
	var vidas := [0]
	d.fin.connect(func(g): res.append(g); vidas[0] = d.vidas)
	d.paso_resuelto.connect(func(_i, b): pasos_bien.append(b))
	check("mientras dura, el mando táctil está oculto y manda la cámara del duelo", not game.ui.touch.visible and get_viewport().get_camera_3d() != game.camera.cam)
	var dist_golpe := 9.0
	var lento := false
	var cuadro := 0
	var mano_min := 9.0
	var por_paso := {}
	while res.is_empty() and cuadro < 60 * 60:
		await get_tree().process_frame
		cuadro += 1
		if not res.is_empty(): break
		var pide := d.pide()
		if Engine.time_scale < 0.5 and d._fase == "amenaza": lento = true
		if pide != "" and (d._fase == "pide" and d._reloj > (0.9 if filma != "" else 0.25) or d._fase == "amenaza" and Engine.time_scale < 0.5 and (filma == "" or rival.acto.t > float(d.paso().en) - 0.2)):
			d.lector.inyecta(pide)
		if d._fase == "ataca":      # el golpe del jugador: ¿llega al rival?
			for h in ["hand_l", "hand_r", "foot_l", "foot_r"]:
				var sk := game.rig.human.skeleton as Skeleton3D
				var pm: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)).origin
				var pr := rival.hueso("pelvis")
				var dd := Vector2(pm.x - pr.x, pm.z - pr.z).length()
				if d._i == 5: dd = pm.distance_to(rival.hueso("Head")) if h == "foot_l" else 9.0      # el remate va a la cabeza
				mano_min = minf(mano_min, dd)
				if not por_paso.has(d._i) or dd < por_paso[d._i]: por_paso[d._i] = dd
		if filma != "" and cuadro % 3 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/d_%04d.jpg" % [filma, cuadro / 3], 0.85)
	check("acertando todos los gestos se gana", res == [true], str(res))
	check("los seis intercambios salen bien", pasos_bien.size() == 6 and not pasos_bien.has(false), str(pasos_bien))
	check("el tiempo se frena para esquivar", lento)
	print("ALCANCE ", por_paso)
	check("los golpes del jugador llegan al cuerpo del rival", por_paso.get(1, 9.0) < 0.27 and por_paso.get(3, 9.0) < 0.34 and por_paso.get(5, 9.0) < 0.32, str(por_paso))
	check("no se pierde ninguna vida", vidas[0] == Duelo.VIDAS, str(vidas[0]))
	await get_tree().process_frame
	check("al acabar vuelve el tiempo normal, el mando y la cámara del juego", Engine.time_scale == 1.0 and game.ui.hud.visible and get_viewport().get_camera_3d() == game.camera.cam)
	check("el rival vencido queda tumbado", rival.hueso("Head").y - game.player.global_position.y < 0.6, "%.2f" % (rival.hueso("Head").y - game.player.global_position.y))
	for i in 30: await get_tree().physics_frame
	check("el jugador queda donde acabó la pelea y en pie", player.state == PlayerController.State.GROUND and player.global_position.distance_to(rival.sitio()) < 8.0)
	check("y vuelve a moverse con el mando", not game.router.scripted.is_valid() or game.router.scripted.get_method() != &"_quieto")
	# 2) sin tocar la pantalla
	res.clear()
	pasos_bien.clear()
	var d2 := Duelo.lanza(game, rival)
	d2.fin.connect(func(g): res.append(g); vidas[0] = d2.vidas)
	d2.paso_resuelto.connect(func(_i, b): pasos_bien.append(b))
	cuadro = 0
	while res.is_empty() and cuadro < 60 * 60:
		await get_tree().process_frame
		cuadro += 1
	check("sin dibujar nada se pierde", res == [false], str(res))
	check("se pierde al tercer golpe encajado", vidas[0] == 0 and pasos_bien == [false, false, false], "%d %s" % [vidas[0], str(pasos_bien)])
	# 3) un trazo equivocado cuenta como fallo
	res.clear()
	var d3 := Duelo.lanza(game, rival, [{"t": "esquiva", "g": "izq", "ataque": "punch_cross", "en": 0.57}], {"vidas": 1})
	d3.fin.connect(func(g): res.append(g))
	cuadro = 0
	while res.is_empty() and cuadro < 60 * 20:
		await get_tree().process_frame
		cuadro += 1
		if not res.is_empty(): break
		if d3._fase == "amenaza" and Engine.time_scale < 0.5: d3.lector.inyecta("der")
	check("esquivar hacia el lado equivocado no vale", res == [false], str(res))
	print("%d/%d pruebas del duelo" % [_ok, _n])
	get_tree().quit(0 if _ok == _n else 1)
