extends Node
## NO HAGAS RUIDO jugada de punta a punta con el atleta de verdad: el piloto baja por los patios esperando bajo los cobertizos,
## cruza el patio de manzana de sitio caliente en sitio caliente, pasa los tejados y la cornisa con el autobús, y llega a la reja.
##   godot --headless --fixed-fps 60 res://tests/sigilo/juega.tscn      (-- --video=<carpeta> --de=<fotograma> --a=<fotograma> --limpio)

var game: Node
var pl: PlayerController
var run: SaltoRun
var bz: DimBarrio
var bien := 0
var mal := 0
var _salto := 0
var _i := 0
var estados := {}
var _antes := {}
var _ahora := {}

var _visto := 0.0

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
	run = SigiloRun.entrar(game)
	pl = game.player
	bz = run.act as DimBarrio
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
	if a.has("limpio"):
		run.hud._layer.visible = false
		game.ui.visible = false
	Settings.parkour_auto = true
	Settings.slow_motion = false
	game.router.scripted = _maneja
	var f := 0
	var cayo := 0
	var fases := {}
	var duelos := {}
	while f < 60 * 420 and not run._hecho:
		await get_tree().physics_frame
		f += 1
		if a.has("rueda"):                               # graba entera, a 30 por segundo, la escena de ese nombre (o "todas")
			var esa: bool = run.pelicula.activa and (String(a.rueda) == "todas" or run.pelicula.nombre == String(a.rueda))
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
			if f >= de and f % 2 == 0:               # solo se dibuja el fotograma que se guarda (a cámara lenta, entre uno y otro pasan varios)
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [a.video, f / 2], 0.9)
				RenderingServer.render_loop_enabled = false
		# el combate de la reja (cinemática interactiva): el piloto pulsa el botón cuando aparece
		if bz._duelo != null and is_instance_valid(bz._duelo):
			duelos[bz._duelo.get_instance_id()] = true
			_visto = _visto + get_physics_process_delta_time() / maxf(Engine.time_scale, 0.05) if bz._duelo.pide() != "" else 0.0
			if _visto > 0.14:
				bz._duelo.mando.inyecta("accion")
				_visto = 0.0
			continue
		estados[PlayerController.STATE_NAMES[pl.state]] = true
		if not fases.has(bz.fase):
			fases[bz.fase] = f
			print("  tramo %d a los %.1f s (fotograma %d)" % [bz.fase, f / 60.0, f])
		if run.falls != cayo:
			cayo = run.falls
			var lq := pl.global_position - run.act.position
			print("  visto, oído o caído en (%.1f, %.1f, %.1f) a los %.1f s, yendo a la parada %d" % [lq.x, lq.y, lq.z, f / 60.0, _i])
			_i = 0
		if f % 1200 == 0:
			var lp := pl.global_position - run.act.position
			print("  … %d s  (%.1f, %.1f, %.1f)  %s  veces %d  tramo %d  parada %d" % [f / 60, lp.x, lp.y, lp.z, PlayerController.STATE_NAMES[pl.state], run.falls, bz.fase, _i])
	check("Baja por los patios y cruza el patio del rastreador", fases.has(2), str(fases.keys()))
	check("Pasa los tejados y la cornisa", fases.has(4), str(fases.keys()))
	check("Al pie de la reja hay un duelo con el que la guarda, y ganándolo se entra", bz.duelo_ganado and duelos.size() >= 1, "duelos: %d, ganado: %s" % [duelos.size(), bz.duelo_ganado])
	check("Llega a la reja de las alcantarillas", bz.fase == 5, "tramo %d" % bz.fase)
	check("La misión se da por completada y se guarda", run._hecho and bool(SaltoRun.hecho_de(SigiloRun.REG_S).get("done", false)), "%.0f s de juego" % (f / 60.0))
	check("Con paciencia se pasa: pocas veces visto u oído", run.falls <= 6, "%d veces" % run.falls)
	check("Nunca se estampa: las bajadas son de verdad", not estados.has("Caída"), str(estados.keys()))
	var rod: Dictionary = run.pelicula.rodadas
	check("Las escenas de película se ruedan enteras y devuelven el mando", rod.get("m4_apertura", 0) == 3 and rod.get("m4_escucha", 0) == 2 and rod.get("m4_final", 0) == 1 and not run.pelicula.activa, str(rod))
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
	var plan: Array = DimBarrio.PLAN
	while _i < plan.size() - 1 and lp.z < float(plan[_i][1]) - 0.6:
		_i += 1
	var q: Array = plan[_i]
	var meta := Vector2(q[0], q[1])
	var ahora := {"f0": (bz.focos[0].suelo as Vector3).z, "f2": (bz.focos[2].suelo as Vector3).z}
	if _ahora.is_empty():
		_ahora = ahora
	_antes = _ahora
	_ahora = ahora
	if Vector2(lp.x, lp.z).distance_to(meta) < 0.7:
		var sigue := true
		var que := String(q[2])
		if que.begins_with("f") and _i + 1 < plan.size():
			var f: Dictionary = bz.focos[int(que.substr(1))]
			var s: Vector3 = f.suelo
			var prox := Vector2(plan[_i + 1][0], plan[_i + 1][1])
			var medio := (meta + prox) * 0.5
			var s2 := Vector2(s.x, s.z)
			sigue = s2.distance_to(prox) > 7.5 and s2.distance_to(medio) > 6.5 and s2.distance_to(meta) > 4.5
			if int(que.substr(1)) != 1:
				# los rayos de las naves van y vienen a lo largo: se sale cuando se alejan del trozo que toca cruzar
				var vz := s.z - float(_antes.get(que, s.z))
				sigue = sigue and ((s.z > medio.y and vz > 0.0) or (s.z < medio.y and vz < 0.0))
		elif que == "bus":
			sigue = bz.bus_suena() and bz.bus_queda() > 3.6
		if not sigue and OS.get_environment("FR_BOT_TORPE") != "1":     # (con FR_BOT_TORPE=1 no espera nunca: tienen que verlo)
			return                                           # quieto, esperando
		_i = mini(_i + 1, plan.size() - 1)
		q = plan[_i]
		meta = Vector2(q[0], q[1])
	var d := meta - Vector2(lp.x, lp.z)
	if d.length() > 0.05:
		d = d.normalized()
		i.move = Vector2(d.x, -d.y)
	if pl.is_on_floor() and _salto == 0:
		var esp := pl.get_world_3d().direct_space_state
		var de := pl.global_position + Vector3(d.x, 0, d.y) * 1.0
		var r1 := PhysicsRayQueryParameters3D.create(de + Vector3.UP * 0.6, de + Vector3.DOWN * 1.9, 1)
		r1.exclude = [pl.get_rid()]
		var hueco := esp.intersect_ray(r1).is_empty()
		var r2 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 0.35, pl.global_position + Vector3.UP * 0.35 + Vector3(d.x, 0, d.y) * 1.5, 1)
		r2.exclude = [pl.get_rid()]
		var r3 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 1.45, pl.global_position + Vector3.UP * 1.45 + Vector3(d.x, 0, d.y) * 2.2, 1)
		r3.exclude = [pl.get_rid()]
		var bajo := not esp.intersect_ray(r2).is_empty() and esp.intersect_ray(r3).is_empty()
		if hueco or bajo:
			i.jump_pressed = true
			_salto = 16
