extends Node
## El prólogo de ORIGINS, entero: se rueda de principio a fin, sale todo lo que tiene que salir, devuelve el mando y la misión
## empieza donde debe. Y saltándolo, también.   --mision=meteorito|gotic|salto|sigilo   --video=dir (graba a 30 por segundo)
var game: Node
var run: SaltoRun
var bien := 0
var mal := 0

func check(que: String, ok: bool, nota := "") -> void:
	print("[%s] %s%s" % ["OK" if ok else "FAIL", que, ("  (" + nota + ")") if nota != "" else ""])
	if ok: bien += 1
	else: mal += 1

func _entra(cual: String) -> SaltoRun:
	match cual:
		"gotic": return GoticRun.entrar(game)
		"salto": return SaltoRun.entrar(game)
		"sigilo": return SigiloRun.entrar(game)
	return MeteoritoRun.entrar(game)

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var cual := String(a.get("mision", "meteorito"))
	var graba := a.has("video")
	Prologo.sin_pelicula = a.has("sin_peli")        # --sin_peli: la presentación en vivo, como cuando no hay vídeo
	var con_peli := ResourceLoader.exists(Prologo.PELI) and not Prologo.sin_pelicula
	if graba:
		RenderingServer.render_loop_enabled = false
	run = _entra(cual)
	var pl: PlayerController = game.player
	var entero := run._con_prologo()
	check("Al entrar se rueda la presentación y la misión espera", run.abriendo and run.pelicula.activa and run.pelicula.nombre == Prologo.NOMBRE and is_instance_valid(run.prologo), "planos %d" % (run.prologo.planos if is_instance_valid(run.prologo) else -1))
	var pro := run.prologo
	var f := 0
	var aire := false
	var lejos := 0.0
	var parado := 0
	var cp: Vector3 = run.cp[0]
	var otras := ""
	var trucos: Array = []
	pl.landed.connect(func(r: Dictionary) -> void:
		if run.abriendo and not (r.get("trick", {}) as Dictionary).is_empty():
			trucos.append(String((r.trick as Dictionary).get("name", "?")) + ":" + String(r.get("quality", ""))))
	var congelado_s := false
	var caidas0 := run.falls
	var dicho_antes := false
	while run.abriendo and f < 60 * 240:
		await get_tree().physics_frame
		f += 1
		aire = aire or (pl.state == PlayerController.State.AIR and Engine.time_scale < 0.2)
		if Engine.time_scale < 0.2 and is_instance_valid(run.sebas) and not pro._ficha.is_empty() and String(pro._ficha[0]).begins_with("SEBAS"):
			congelado_s = congelado_s or run.sebas.cuerpo.global_position.y - run.act.position.y > -0.5      # el terrado donde cae está a -0,79
		lejos = maxf(lejos, Vector2(pl.global_position.x - cp.x, pl.global_position.z - cp.z).length())
		if run.abriendo and run.pelicula.activa and run.pelicula.nombre != Prologo.NOMBRE:
			otras = run.pelicula.nombre
		dicho_antes = dicho_antes or (run.abriendo and run.charla.dichas.has(run._primera()))
		if graba and f % 2 == 0 and f >= int(a.get("de", 0)) and f <= int(a.get("a", 1 << 30)):
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/p_%05d.jpg" % [a.video, f / 2], 0.9)
			RenderingServer.render_loop_enabled = false
	var seg := f / 60.0
	print("  la presentación dura %.1f s de juego" % seg)
	var v: Dictionary = pro.vistos
	if entero and con_peli:
		check("Salen las tres frases de la leyenda, el Ancestral, el título y la película de Barcelona", int(v.get("leyenda", 0)) == 3 and v.has("ancestral") and v.has("cartel_ORIGINS") and v.has("pelicula"), str(v.keys()))
		check("La película se pasa entera y acaba sola", pro.peli_s > 50.0 and pro.peli_s < 60.0 and v.has("pelicula_fin"), "%.1f s" % pro.peli_s)
		check("Mientras dura, nadie se mueve del primer tejado ni se cae", lejos < 16.0 and run.falls == caidas0, "%.1f m" % lejos)
	elif entero:
		check("Salen las tres frases de la leyenda, el Ancestral, el título, el lugar con la fecha y las dos fichas", int(v.get("leyenda", 0)) == 3 and v.has("ancestral") and v.has("cartel_ORIGINS") and v.has("lugar") and v.has("ficha_j") and v.has("ficha_s"), str(v.keys()))
		check("La imagen se congela con Máximo en el aire", aire)
		if run.act is DimAzoteas:
			check("Compiten de verdad por las azoteas: saltos, trucos clavados y ninguna caída", pro.saltos >= 3 and trucos.size() >= 2 and str(trucos).contains("Sideflip") and run.falls == caidas0 and lejos > 55.0, "%d saltos, trucos %s, %.0f m" % [pro.saltos, str(trucos), lejos])
			check("A Sebas también se le presenta en el aire, y al final chocan la mano y cruza una estrella fugaz", congelado_s and v.has("choque") and v.has("fugaz"), str(v.keys()))
		else:
			check("Nadie se sale del primer tejado durante la presentación", lejos < 16.0, "%.1f m" % lejos)
	check("Sale el cartel del capítulo", v.has("cartel_" + String(run._capitulo()[1])), str(run._capitulo()))
	check("Ninguna otra escena la pisa y lo primero de la misión no se dice antes de tiempo", otras == "" and not dicho_antes, otras)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var en_sitio := Vector2(pl.global_position.x - cp.x, pl.global_position.z - cp.z).length() < 1.5
	check("Al acabar, el jugador está en su punto de salida, a velocidad normal y con la frase en off apagada", en_sitio and is_equal_approx(Engine.time_scale, 1.0) and not run.charla.en_off, "%.1f" % Vector2(pl.global_position.x - cp.x, pl.global_position.z - cp.z).length())
	# la misión sigue: o rueda su apertura o devuelve el mando
	var t := 0
	while run.pelicula.activa and t < 60 * 60:
		await get_tree().physics_frame
		t += 1
	check("Después devuelve el mando y la misión dice lo primero", not run.pelicula.activa and run._mc.is_empty() and (run.charla.dichas.has(run._primera()) or OS.get_environment("FR_SIN_FRASES") == "1" or run.charla.dichas.size() > 0), str(run.charla.dichas.keys()))
	# saltándola
	if not graba:
		run = _entra(cual)
		pl = game.player
		for i in 90:
			await get_tree().physics_frame
		run.pelicula.salta()
		for i in 30:
			await get_tree().physics_frame
		var cp2: Vector3 = run.cp[0]
		check("Saltándola: se corta, se queda en su sitio y la misión arranca", not run.abriendo and is_equal_approx(Engine.time_scale, 1.0) and Vector2(pl.global_position.x - cp2.x, pl.global_position.z - cp2.z).length() < 1.5 and not run.charla.en_off)
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)
