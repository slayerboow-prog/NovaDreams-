extends Node
## COMBATE DEL MODO HISTORIA · FASE 2 (golpes cuerpo a cuerpo). Comprueba que el combate solo se abre desde una misión
## de Origins, que cada golpe de GolpesCombate llega cuando y donde dice su ficha, que el rival lo encaja y pierde lo
## que toca, que lejos se da al aire, que los botones sacan el golpe que corresponde a cada dirección, que el golpe
## compromete (no se corta) y que al acabar vuelven el mando, la cámara y la pantalla de correr.
##   godot --headless --fixed-fps 60 res://tests/combate_historia/fase2.tscn
##   … -- --video=<carpeta>     (con pantalla) guarda la demostración de todos los golpes
var game
var _ok := 0
var _mal := 0
var _cuadro := 0

func check(que: String, bien: bool, nota := "") -> void:
	if bien: _ok += 1
	else: _mal += 1
	print(("[OK]   " if bien else "[FAIL] ") + que + ("  " + nota if nota != "" else ""))

func _fuentes(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".gd"): out.append(dir + "/" + f)
	for s in d.get_directories():
		_fuentes(dir + "/" + s, out)

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var video := String(a.get("video", ""))
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	if video != "":
		RenderingServer.render_loop_enabled = false      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
	# --- LA PUERTA: fuera de una misión de Origins no hay combate
	game.start_mode("freerun")
	for i in 20: await get_tree().process_frame
	var suelto := Luchador.crea(game, "saqueador")
	check("En el modo libre el combate no arranca", Combate.empieza(null, suelto) == null and Combate.activo == null)
	for m: String in ["challenge", "tricking", "freestyle"]:
		game.start_mode(m)
		for i in 10: await get_tree().process_frame
		check("En el modo «%s» el combate no arranca" % m, Combate.empieza(null, suelto) == null and Combate.activo == null)
	suelto.queue_free()
	var fuentes := []
	_fuentes("res://scripts", fuentes)
	var fuera := []
	for f: String in fuentes:
		if f.begins_with("res://scripts/origins/"): continue
		if FileAccess.get_file_as_string(f).contains("Combate.empieza("): fuera.append(f)
	check("Nadie fuera de Origins llama a la puerta del combate", fuera.is_empty(), str(fuera))
	# --- dentro de una misión de la historia
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run: SaltoRun = SigiloRun.entrar(game)
	var bz := run.act as DimBarrio
	var pl: PlayerController = game.player
	Settings.slow_motion = false
	var tope := 0
	while (run.pelicula.activa or tope < 30) and tope < 60 * 60:
		tope += 1
		await get_tree().physics_frame
	bz.fase = 5                                       # la misión, quieta: aquí solo se prueba el combate
	var centro := bz.position + Vector3(0.65, -4.5, -178.1)
	var eje := Vector3(-1, 0, 0)
	pl.global_position = centro
	pl.velocity = Vector3.ZERO
	for i in 30: await get_tree().physics_frame
	var rival := Luchador.crea(game, "saqueador")
	rival.planta(centro + eje * 1.6, -eje)
	for i in 10: await get_tree().process_frame
	var antes_mando: Callable = game.router.scripted
	var c := Combate.empieza(run, rival)
	check("Dentro de una misión de Origins el combate arranca", c != null and Combate.activo == c)
	if c == null:
		get_tree().quit(1)
		return
	check("Mientras dura mandan su cámara y su mando, y la pantalla de correr se oculta", get_viewport().get_camera_3d() == c.camara and not game.ui.hud.visible and game.router.scripted.is_valid())
	check("No puede haber dos combates a la vez", Combate.empieza(run, rival) == null)
	var res := []
	c.fin.connect(func(g: bool) -> void: res.append(g))
	var encajes := {}
	c.golpe_dado.connect(func(id: String, _t: bool) -> void: encajes[id] = rival.acto.id)
	var graba := func() -> void:
		_cuadro += 1
		if video != "" and _cuadro % 2 == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/c_%05d.jpg" % [video, _cuadro / 2], 0.9)
			RenderingServer.render_loop_enabled = false
	var coloca := func(lejos: float) -> void:
		c.estado = "libre"
		c._yo.para(0.0)
		pl.global_position = centro
		pl.velocity = Vector3.ZERO
		pl.facing = eje
		rival.planta(centro + eje * lejos, -eje)
		c.vida_rival = c.vida_rival_max
		c._cae_t = -1.0
	# --- cada golpe, uno por uno
	for id: String in GolpesCombate.FICHAS:
		var f: Dictionary = GolpesCombate.FICHAS[id]
		coloca.call(1.5)
		for i in (36 if video != "" else 14):
			await get_tree().process_frame
			await graba.call()
		var vida0 := c.vida_rival
		var t0 := 0.0
		var pedido := c.pide(id)
		var corta := c.pide("jab")                    # en mitad de un golpe no entra otro
		var n := 0
		while c.estado == "ataca" and n < 60 * 5:
			await get_tree().process_frame
			await graba.call()
			n += 1
			t0 += get_process_delta_time()
		var u: Dictionary = c.ultimo
		var bien: bool = pedido and not corta and u.get("id", "") == id and bool(u.get("toca", false)) and absf(float(u.get("t", 9.0)) - float(f.en)) < 0.06 and is_equal_approx(vida0 - c.vida_rival, float(f.dano)) and String(encajes.get(id, "")) == String(f.encaja)
		check("%s: llega en su instante, toca, quita lo suyo y el rival lo encaja" % f.nombre, bien, "a los %.2f s (ficha %.2f) · el miembro llega %.2f m delante y %.2f al lado, a %.2f de alto · cuerpos a %.2f m · queda a %.2f m del eje del rival · quita %d · encaja «%s» · el mando vuelve a los %.2f s" % [float(u.get("t", -1.0)), float(f.en), float(u.get("delante", 0.0)), float(u.get("lado", 0.0)), float(u.get("alto", 0.0)), float(u.get("sep", 0.0)), float(u.get("a", -1.0)), int(vida0 - c.vida_rival), encajes.get(id, ""), t0])
		for i in (40 if video != "" else 6):
			await get_tree().process_frame
			await graba.call()
		var junto: bool = Vector2(pl.global_position.x - c._pie().x, pl.global_position.z - c._pie().z).length() < 0.15
		if not junto:
			check("%s: al acabar, el cuerpo queda donde quedó la figura" % f.nombre, false, "a %.2f m" % Vector2(pl.global_position.x - c._pie().x, pl.global_position.z - c._pie().z).length())
	# --- lejos, al aire
	coloca.call(4.0)
	for i in 14: await get_tree().process_frame
	c.pide("directo")
	var n2 := 0
	while c.estado == "ataca" and n2 < 300:
		await get_tree().process_frame
		n2 += 1
	check("A cuatro metros el golpe se da al aire", not bool(c.ultimo.get("toca", true)) and is_equal_approx(c.vida_rival, c.vida_rival_max), str(c.ultimo))
	# --- los botones: cada dirección de la palanca (respecto al rival) saca su golpe
	var pares := [["puno", "neutro", "jab"], ["puno", "delante", "directo"], ["puno", "izq", "barrido"], ["puno", "atras", "martillo"],
		["patada", "neutro", "frontal"], ["patada", "delante", "empuje"], ["patada", "izq", "circular"], ["patada", "der", "lateral"], ["patada", "atras", "giratoria"]]
	var mapa_ok := true
	var mapa_nota := ""
	for q: Array in pares:
		coloca.call(1.5)
		c._racha = {"puno": 0, "patada": 0}
		for i in 10: await get_tree().process_frame
		var y := c.camara.rumbo()
		var fwd := Vector3(-sin(y), 0.0, -cos(y))
		var der := Vector3(cos(y), 0.0, -sin(y))
		var mundo: Vector3 = {"neutro": Vector3.ZERO, "delante": eje, "atras": -eje, "der": eje.cross(Vector3.UP), "izq": -eje.cross(Vector3.UP)}[q[1]]
		c.mando.forzada = Vector2(mundo.dot(der), mundo.dot(fwd))
		c.estado = "libre"
		c.mando.inyecta(q[0])
		c.mando.forzada = Vector2.ZERO
		if c._id != q[2] or c.estado != "ataca":
			mapa_ok = false
			mapa_nota += "%s+%s dio «%s» y no «%s»  " % [q[0], q[1], c._id, q[2]]
		var n3 := 0
		while c.estado == "ataca" and n3 < 300:
			await get_tree().process_frame
			n3 += 1
	check("Cada botón saca el golpe de su dirección (nueve combinaciones)", mapa_ok, mapa_nota)
	# --- suelto, corre con la palanca
	coloca.call(3.0)
	for i in 10: await get_tree().process_frame
	var p0 := pl.global_position
	c.mando.forzada = Vector2(0, 1)
	for i in 70: await get_tree().physics_frame
	c.mando.forzada = Vector2.ZERO
	check("Entre golpe y golpe se corre con la palanca", pl.global_position.distance_to(p0) > 1.0, "%.2f m" % pl.global_position.distance_to(p0))
	for i in 30: await get_tree().process_frame
	# --- hasta tumbarlo
	coloca.call(1.5)
	for i in 14: await get_tree().process_frame
	var golpes := 0
	while res.is_empty() and golpes < 30:
		if c.estado != "ataca":
			if c._cae_t < 0.0 and c.pide("giratoria" if golpes % 2 == 0 else "empuje"): golpes += 1
		await get_tree().process_frame
		await graba.call()
	check("Sin vida, el rival cae y el combate acaba ganado", res == [true], "%d golpes" % golpes)
	for i in 20: await get_tree().process_frame
	check("Al acabar vuelven el mando, la cámara y la pantalla de correr", Combate.activo == null and game.router.scripted == antes_mando and get_viewport().get_camera_3d() == game.camera.cam and game.ui.hud.visible and is_equal_approx(Engine.time_scale, 1.0))
	check("La misión sigue viva después del combate", is_instance_valid(run.root) and not run._hecho)
	print("%d bien, %d mal" % [_ok, _mal])
	get_tree().quit(0 if _mal == 0 else 1)
