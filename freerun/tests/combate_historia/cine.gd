extends Node
## EL COMBATE COMO CINEMÁTICA INTERACTIVA (CombateCine). Un piloto lo juega tres veces en la misma misión de Origins:
## pulsando siempre a tiempo (gana sin perder vidas), sin pulsar nunca (el rival le pega y pierde) y esquivando sin
## contraatacar (no le hacen daño, pero tampoco gana). Comprueba también que fuera de Origins no arranca.
##   godot --headless --fixed-fps 60 res://tests/combate_historia/cine.tscn        (… -- --video=<carpeta> con pantalla)
var game
var _ok := 0
var _mal := 0
var _cuadro := 0
var _video := ""

func check(que: String, bien: bool, nota := "") -> void:
	if bien: _ok += 1
	else: _mal += 1
	print(("[OK]   " if bien else "[FAIL] ") + que + ("  " + nota if nota != "" else ""))

func _graba() -> void:
	_cuadro += 1
	if _video != "" and _cuadro % 2 == 0:
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/c_%05d.jpg" % [_video, _cuadro / 2], 0.9)
		RenderingServer.render_loop_enabled = false

## Juega un combate. `pulsa`: qué botones pulsa el piloto ("todo", "nada", "esquivar"); `tope`: segundos reales como mucho
func juega(run: OriginsRun, rival: Luchador, centro: Vector3, eje: Vector3, pulsa: String, tope: float, graba := false) -> Dictionary:
	var pl: PlayerController = game.player
	pl.global_position = centro
	pl.velocity = Vector3.ZERO
	pl.facing = eje
	rival.planta(centro + eje * 1.6, -eje)
	for i in 12: await get_tree().process_frame
	var c := CombateCine.empieza(run, rival, {"semilla": 7})
	if c == null:
		return {"hay": false}
	var res := []
	c.fin.connect(func(g: bool) -> void: res.append(g))
	var datos := {"hay": true, "camara": get_viewport().get_camera_3d() == c.camara, "pedidos": {}, "vidas": c.vidas, "vida_rival": 1.0, "cuenta": c.cuenta, "ataques": {}, "hueco": 0.0}
	var ultima_fase := ""
	var ultimo_pedido := ""
	datos["pedidos_distintos"] = {}
	var sin_nada := 0.0
	var visto := 0.0
	var t := 0.0
	while res.is_empty() and t < tope:
		await get_tree().process_frame
		if graba: await _graba()
		var real := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
		t += real
		if not is_instance_valid(c): break
		if c.fase == "amenaza": datos.ataques[c._ultimo_ataque] = true
		# un parón es estar en guardia los dos sin que pase nada: ni golpe en marcha, ni finta, ni botón
		var pasa: bool = c.fase != ultima_fase or c.pide() != "" or c._yo.id != "fighting_idle" or c.rival.acto.id != "fighting_idle"
		ultima_fase = c.fase
		sin_nada = 0.0 if pasa or c.fase == "presenta" or c.fase == "gana" else sin_nada + real
		datos.hueco = maxf(float(datos.hueco), sin_nada)
		var p := c.pide()
		if p != "":
			datos.pedidos[p] = int(datos.pedidos.get(p, 0)) + (1 if visto == 0.0 else 0)
			if visto == 0.0 and p != ultimo_pedido: datos.pedidos_distintos[p] = true
			ultimo_pedido = p
			visto += real
			var forcejeo: bool = p.begins_with("¡PULSA")
			if visto > (0.09 if forcejeo else (0.36 if graba else 0.14)) and (pulsa == "todo" or (pulsa == "esquivar" and (p == "ESQUIVAR" or p == "BLOQUEAR"))):
				c.mando.inyecta("accion")
				visto = 0.0 if not forcejeo else 0.0001
		else:
			visto = 0.0
		datos.vidas = c.vidas
		datos.vida_rival = c.vida_rival / c.vida_rival_max
	datos.res = res.duplicate()
	datos.t = t
	if res.is_empty() and is_instance_valid(c):
		c.termina(false)
	for i in 20: await get_tree().process_frame
	return datos

func _fuentes(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".gd"): out.append(dir + "/" + f)
	for s in d.get_directories():
		_fuentes(dir + "/" + s, out)

func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--video="): _video = x.trim_prefix("--video=")
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	if _video != "":
		RenderingServer.render_loop_enabled = false      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
	game.start_mode("freerun")
	for i in 20: await get_tree().process_frame
	var suelto := Luchador.crea(game, "saqueador")
	check("Fuera de una misión de Origins la cinemática de combate no arranca", CombateCine.empieza(null, suelto) == null and Combate.cine == null)
	suelto.queue_free()
	var fuentes := []
	_fuentes("res://scripts", fuentes)
	var fuera := []
	for f: String in fuentes:
		if not f.begins_with("res://scripts/origins/") and FileAccess.get_file_as_string(f).contains("CombateCine.empieza("): fuera.append(f)
	check("Nadie fuera de Origins la llama", fuera.is_empty(), str(fuera))
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	var run: SaltoRun = SigiloRun.entrar(game)
	var bz := run.act as DimBarrio
	Settings.slow_motion = false
	var tope := 0
	while (run.pelicula.activa or tope < 30) and tope < 60 * 60:
		tope += 1
		await get_tree().physics_frame
	bz.fase = 5
	var centro := bz.position + Vector3(0.65, -4.5, -178.1)
	var eje := Vector3(-1, 0, 0)
	game.player.global_position = centro
	for i in 30: await get_tree().physics_frame
	var rival := Luchador.crea(game, "saqueador")
	var antes_mando: Callable = game.router.scripted
	# --- 1) pulsando todo a tiempo
	var a: Dictionary = await juega(run, rival, centro, eje, "todo", 120.0, _video != "")
	check("Dentro de una misión de Origins arranca, con su cámara", bool(a.hay) and bool(a.get("camara", false)))
	check("Pulsando a tiempo se gana sin perder ninguna vida", a.get("res", []) == [true] and int(a.vidas) == 3, "%s en %.0f s · vidas %d · %s" % [a.get("res", []), float(a.get("t", 0.0)), int(a.get("vidas", -1)), a.get("cuenta", {})])
	var ped: Dictionary = a.get("pedidos", {})
	check("Salen los botones de la cinemática: esquivar, bloquear, contraatacar, forcejeo y rematar", ped.has("ESQUIVAR") and ped.has("BLOQUEAR") and ped.has("CONTRAATACAR") and ped.has("¡PULSA RÁPIDO!") and ped.has("REMATAR"), str(ped.keys()))
	var cu: Dictionary = a.get("cuenta", {})
	check("Hay derribos, bloqueos y un forcejeo en la pelea", int(cu.get("derribos", 0)) >= 1 and int(cu.get("bloqueos", 0)) >= 1 and int(cu.get("forcejeos", 0)) == 1, "derribos %d · bloqueos %d · forcejeos %d · perfectos %d" % [int(cu.get("derribos", 0)), int(cu.get("bloqueos", 0)), int(cu.get("forcejeos", 0)), int(cu.get("perfectos", 0))])
	var pl: Dictionary = (a.get("cuenta", {}) as Dictionary).get("planos", {})
	check("La cámara va cambiando de plano: muchos distintos en una misma pelea", pl.size() >= 9 and pl.has("presenta") and pl.has("heroe"), "%d planos distintos: %s" % [pl.size(), pl])
	check("El rival ataca de muchas maneras", (a.get("ataques", {}) as Dictionary).size() >= 6, "%d ataques distintos: %s" % [(a.get("ataques", {}) as Dictionary).size(), (a.get("ataques", {}) as Dictionary).keys()])
	check("No hay parones: de un momento al siguiente pasa menos de un segundo y medio", float(a.get("hueco", 9.0)) < 1.5, "el hueco más largo sin nada: %.2f s" % float(a.get("hueco", 9.0)))
	check("Al acabar vuelven el mando, la cámara y la pantalla de correr", Combate.cine == null and game.router.scripted == antes_mando and get_viewport().get_camera_3d() == game.camera.cam and game.ui.hud.visible and is_equal_approx(Engine.time_scale, 1.0))
	# --- 2) sin pulsar nunca
	var b: Dictionary = await juega(run, rival, centro, eje, "nada", 90.0)
	check("Sin pulsar, el rival pega cada vez y se pierde", b.get("res", []) == [false] and int(b.vidas) == 0 and int((b.cuenta as Dictionary).recibidos) == 3 and is_equal_approx(float(b.vida_rival), 1.0), "%s · vidas %d · recibidos %d" % [b.get("res", []), int(b.vidas), int((b.cuenta as Dictionary).recibidos)])
	# --- 3) esquivando sin contraatacar
	var c: Dictionary = await juega(run, rival, centro, eje, "esquivar", 30.0)
	check("Solo esquivando no te tocan, pero el rival tampoco pierde vida", int(c.vidas) == 3 and is_equal_approx(float(c.vida_rival), 1.0) and int((c.cuenta as Dictionary).esquivas) >= 5 and (c.get("res", []) as Array).is_empty(), "esquivas %d en 30 s · vidas %d · vida del rival %.2f · %s" % [int((c.cuenta as Dictionary).esquivas), int(c.vidas), float(c.vida_rival), c.get("res", [])])
	check("La misión sigue viva después de tres combates", is_instance_valid(run.root) and not run._hecho and Combate.cine == null)
	print("%d bien, %d mal" % [_ok, _mal])
	get_tree().quit(0 if _mal == 0 else 1)
