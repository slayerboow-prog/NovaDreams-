extends Node
## LA CAÍDA DE LA TARDE (la noche del meteorito) jugada de punta a punta con el atleta de verdad: un piloto corre la línea de las azoteas, salta los
## patios, sube y baja de terrado, ve caer el meteorito y baja al cráter hasta el cubo.
##   godot --headless --fixed-fps 60 res://tests/meteorito/juega.tscn      (-- --video=<carpeta> --de=<fotograma> --a=<fotograma>)

var game: Node
var pl: PlayerController
var run: SaltoRun
var bien := 0
var mal := 0
var _salto := 0
var _i := 0
var estados := {}

func check(n: String, ok: bool, d := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + d)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	run = MeteoritoRun.entrar(game)
	pl = game.player
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var graba := a.has("video")
	var de := int(a.get("de", 0))
	var hasta := int(a.get("a", 1 << 30))
	if graba or a.has("cine") or a.has("rueda"):
		RenderingServer.render_loop_enabled = false      # sin GPU: solo dibuja el trozo que se graba (pide --fixed-fps 60)
	else:
		game.camera.set_process(false)
	if a.has("limpio"):                             # sin marcador ni conversación: para sacar la imagen de la tarjeta
		run.hud._layer.visible = false
		game.ui.visible = false
	Settings.parkour_auto = true
	Settings.slow_motion = false
	game.router.scripted = _maneja
	var az := run.act as DimAzoteas
	print("  triángulos de la obra fija: ", az.tris)
	var f := 0
	var quieto := 0
	var antes := Vector3.ZERO
	var cayo := 0
	var vio := false
	var fases := {}
	while f < 60 * 420 and not run._hecho and quieto < 60 * 14:
		await get_tree().physics_frame
		f += 1
		if a.has("rueda"):                               # graba entera, a 30 por segundo, la escena de ese nombre (o "todas")
			var esa: bool = run.pelicula.activa and (String(a.rueda) == "todas" or run.pelicula.nombre in String(a.rueda).split(","))
			RenderingServer.render_loop_enabled = esa
			if esa and f % 2 == 0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%05d.jpg" % [a.video_cine, run.pelicula.nombre, f / 2], 0.9)
		if a.has("cine"):                                # solo dibuja (y guarda una imagen de cuando en cuando) mientras hay escena de película
			var rod: bool = run.pelicula.activa
			RenderingServer.render_loop_enabled = rod and f % 40 >= 34
			if rod and f % 40 == 39:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%05d.jpg" % [a.cine, run.pelicula.nombre, f], 0.88)
		if graba:
			if f > hasta: break
			if f >= de - 6: RenderingServer.render_loop_enabled = true
			if f >= de and f % 2 == 0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [a.video, f / 2], 0.9)
		estados[PlayerController.STATE_NAMES[pl.state]] = true
		if not fases.has(az.fase):
			fases[az.fase] = f
			print("  fase %d a los %.1f s (fotograma %d)" % [az.fase, f / 60.0, f])
		vio = vio or az.fase == 1
		quieto = quieto + 1 if pl.global_position.distance_to(antes) < 0.02 and not az.fase in [3, 5] and run._mc.is_empty() and not run.charla.hablando() else 0
		antes = pl.global_position
		if run.falls != cayo:
			cayo = run.falls
			var lq := pl.global_position - run.act.position
			print("  cae en (%.1f, %.1f, %.1f) a los %.1f s" % [lq.x, lq.y, lq.z, f / 60.0])
		if f % 600 == 0 or quieto == 60 * 10:
			var lp := pl.global_position - run.act.position
			print("  … %d s  (%.1f, %.1f, %.1f)  %s  caídas %d  fase %d" % [f / 60, lp.x, lp.y, lp.z, PlayerController.STATE_NAMES[pl.state], run.falls, az.fase])
	check("El meteorito cruza el cielo a media carrera", vio)
	check("Llega al cubo, al fondo del cráter", fases.has(3), "fase %d" % az.fase)
	check("Escapa andamio abajo y cruza bajo el helicóptero hasta la puerta", az.fase == 5, "fase %d, vistos %d" % [az.fase, run.falls])
	check("La misión se da por completada y se guarda", run._hecho and bool(SaltoRun.hecho_de(MeteoritoRun.REG_M).get("done", false)), "%.0f s de juego" % (f / 60.0))
	check("El piloto la pasa sin atascarse", run.falls <= 4, "%d caídas o veces visto" % run.falls)
	check("Nunca se estampa: las bajadas son de verdad", not estados.has("Caída"), str(estados.keys()))
	var rod: Dictionary = run.pelicula.rodadas
	check("Las seis escenas de película se ruedan enteras y devuelven el mando", rod.get("m1_apertura", 0) == 2 and rod.get("m1_antena", 0) == 3 and rod.get("m1_meteoro", 0) == 4 and rod.get("m1_crater", 0) == 3 and rod.get("m1_huida", 0) == 2 and rod.get("m1_final", 0) == 1 and not run.pelicula.activa, str(rod))
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)

func _maneja(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = true
	i.jump_pressed = false
	i.jump_held = _salto > 0
	_salto = maxi(_salto - 1, 0)
	if run == null or run.act == null or run._busy:
		return
	pl.camera_yaw = 0.0
	var lp := pl.global_position - run.act.position
	var r: Array = run.act.ruta
	var meta := Vector2(run.act.salida.x, run.act.salida.z - 1.5)
	if lp.z > -2.0 and _i > 0:
		_i = 0                                           # ha vuelto al principio
	while _i < r.size() and lp.z < (r[_i] as Vector2).y - 0.3:
		_i += 1
	if _i < r.size():
		meta = r[_i]
		if Vector2(lp.x, lp.z).distance_to(meta) < 0.9:
			_i += 1
	var az := run.act as DimAzoteas
	if az.fase < 4 and lp.z < -126.5:
		return                                           # con el cubo delante, espera a que acaben de hablar
	if az.fase == 4 and lp.z < DimAzoteas.ZONA[0] + 4.0 and lp.z > DimAzoteas.ZONA[1] - 2.0:
		# bajo el helicóptero: por el lado contrario al foco; y si el foco está justo delante, espera
		meta = Vector2(-4.3 if az.foco.x > 0.0 else 4.3, lp.z - 4.0)
		if absf(az.foco.z - (lp.z - 3.0)) < 4.5 and absf(az.foco.x - meta.x) < 5.0:
			meta = Vector2(meta.x, lp.z + 0.2)
	var d := meta - Vector2(lp.x, lp.z)
	if d.length() > 0.05:
		d = d.normalized()
		i.move = Vector2(d.x, -d.y)
	if pl.is_on_floor() and _salto == 0:
		var esp := pl.get_world_3d().direct_space_state
		var de := pl.global_position + Vector3(d.x, 0, d.y) * 1.0
		var q := PhysicsRayQueryParameters3D.create(de + Vector3.UP * 0.6, de + Vector3.DOWN * 1.9, 1)
		q.exclude = [pl.get_rid()]
		var hueco := esp.intersect_ray(q).is_empty()
		var q2 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 0.35, pl.global_position + Vector3.UP * 0.35 + Vector3(d.x, 0, d.y) * 1.5, 1)
		q2.exclude = [pl.get_rid()]
		var q3 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 1.45, pl.global_position + Vector3.UP * 1.45 + Vector3(d.x, 0, d.y) * 2.2, 1)
		q3.exclude = [pl.get_rid()]
		var bajo := not esp.intersect_ray(q2).is_empty() and esp.intersect_ray(q3).is_empty()
		if hueco or bajo:
			i.jump_pressed = true
			_salto = 16
