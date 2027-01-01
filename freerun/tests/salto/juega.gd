extends Node
## EL SALTO ENTRE UNIVERSOS jugado de punta a punta con el atleta de verdad: un piloto que corre, salta donde falta suelo y se deja
## caer por El Entre. Comprueba que se cruzan todos los portales, que nada es imposible y que la misión se da por acabada.
##   godot --headless --fixed-fps 60 res://tests/salto/juega.tscn

var game: Node
var pl: PlayerController
var run: SaltoRun
var bien := 0
var mal := 0
var _salto := 0
## Por dónde va el piloto en cada mundo (x, z en las medidas del mundo); después, al portal
const RUTA := {
	"soles": [Vector2(0, -80), Vector2(0, -84.4), Vector2(1.1, -89.6), Vector2(-0.6, -94.8), Vector2(0.8, -100.0), Vector2(-0.9, -105.2), Vector2(0.3, -110.4), Vector2(0, -116.0)],
	"hielo": [Vector2(0, -60), Vector2(0, -146)]}
var _i := 0
var _mundo := ""
var estados := {}
var golpes := 0
var cogidos := 0
var giro := 0.0
var mole := false

func check(n: String, ok: bool, d := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + d)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	for x in OS.get_cmdline_user_args():                 # -- --entres=templos,entre: qué dos clases de El Entre salen
		if x.begins_with("--entres="):
			SaltoRun.fuerza = Array(x.trim_prefix("--entres=").split(","))
	if SaltoRun.fuerza.is_empty():
		SaltoRun.fuerza = ["entre", "puente"]
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	run = SaltoRun.entrar(game)
	pl = game.player
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var graba := a.has("video")               # -- --video=<carpeta> --de=<fotograma> --a=<fotograma>: guarda uno de cada dos
	var de := int(a.get("de", 0))
	var hasta := int(a.get("a", 1 << 30))
	if graba or a.has("cine") or a.has("rueda"):
		RenderingServer.render_loop_enabled = false      # sin GPU: solo dibuja el trozo que se graba (pide --fixed-fps 60)
	else:
		game.camera.set_process(false)
	Settings.parkour_auto = true
	Settings.slow_motion = false
	game.router.scripted = _maneja
	var t0 := 0.0
	var visto := 0
	var marcas := []
	var cayo := 0
	var f := 0
	var quieto := 0
	var antes := Vector3.ZERO
	while f < 60 * 420 and not run._hecho and quieto < 60 * 12:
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
			if f >= de - 6: RenderingServer.render_loop_enabled = true
			if f >= de and f % 2 == 0:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [a.video, f / 2], 0.9)
		estados[PlayerController.STATE_NAMES[pl.state]] = true
		if not run._pre.is_empty() or not run._at.is_empty():
			giro = maxf(giro, absf(pl.tricks.total_pitch))
		quieto = quieto + 1 if pl.global_position.distance_to(antes) < 0.02 and run.orden[run.n] != "vuelta" and not run.pelicula.activa else 0
		antes = pl.global_position
		if run.cruces != visto:
			visto = run.cruces
			marcas.append("%s a los %.1f s (y %.1f, cae a %.1f m/s)" % [run.orden[run.n], f / 60.0 - t0, pl.global_position.y, -pl.velocity.y])
			t0 = f / 60.0
		if run.falls != cayo:
			cayo = run.falls
			var lq := pl.global_position - run.act.position
			print("  cae en %s (%.1f, %.1f, %.1f) a los %.1f s" % [run.orden[run.n], lq.x, lq.y, lq.z, f / 60.0])
		if f % 600 == 0 or quieto == 60 * 12:
			var lp := pl.global_position - run.act.position
			print("  … %d s  %s  (%.1f, %.1f, %.1f)  %s  caídas %d" % [f / 60, run.orden[run.n], lp.x, lp.y, lp.z, PlayerController.STATE_NAMES[pl.state], run.falls])
	for m in marcas: print("  cruza a ", m)
	check("Cruza los cinco portales, uno detrás de otro", run.cruces == 5, "%d cruzados, acaba en %s" % [run.cruces, run.orden[run.n]])
	check("La misión se da por completada y se guarda", run._hecho and bool(SaltoRun.hecho().get("done", false)), "%.0f s de juego" % (f / 60.0))
	check("El piloto la pasa sin atascarse", run.falls <= 6, "%d caídas" % run.falls)
	check("En el hielo se pasa resbalando bajo las puertas", estados.has("Slide"), str(estados.keys()))
	if run.orden.has("entre"):
		check("A media caída aterriza en la mole, la cruza y vuelve a saltar", mole and run.cruces >= 2, "")
	check("Por el camino bueno se cogen Precursores", cogidos >= 6, "%d cogidos" % cogidos)
	check("Antes del portal echa el mortal solo", giro > 4.0, "%.1f rad girados" % giro)
	check("El piloto baja por El Entre buscando los aros sin chocar", golpes == 0, "%d golpes" % golpes)
	check("Tras caer del cielo aterriza de pie, sin estamparse", not estados.has("Caída"), str(estados.keys()))
	var rod: Dictionary = run.pelicula.rodadas
	check("Las escenas de película se ruedan enteras y devuelven el mando", rod.get("s1_portal", 0) == 3 and rod.get("s2_ancestral", 0) >= 6 and rod.get("s3_vuelta", 0) == 3 and not run.pelicula.activa, str(rod))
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
	var k: String = run.orden[run.n]
	if k != _mundo:
		_mundo = k; _i = 0
	if k == "vuelta":
		return
	if k == "entre" or k == "templos":                   # cayendo: planea hacia donde diga el mundo (los aros)
		var en := run.act as DimEntre
		if en.golpes > golpes:
			var lg := pl.global_position - run.act.position
			print("  golpe en (%.1f, %.1f, %.1f); el camino pasa por %s" % [lg.x, lg.y, lg.z, str(en.camino_en(-lg.y))])
		golpes = maxi(golpes, en.golpes)
		cogidos = maxi(cogidos, en.cogidos)
		mole = mole or en.etapa == 1
		if en.en_el_aire():
			var lq := pl.global_position - run.act.position
			var dd := en.piloto(lq) - Vector2(lq.x, lq.z)
			i.move = Vector2(dd.x, -dd.y).limit_length(1.0) if dd.length() > 0.4 else Vector2.ZERO
			return
	var lp := pl.global_position - run.act.position
	var r: Array = RUTA.get(k, run.act.ruta)
	var meta := Vector2(run.act.salida.x, run.act.salida.z - 1.5)
	if k == "entre" or k == "templos":
		meta = run.act.piloto(lp)
		r = []
	if _i < r.size():
		meta = r[_i]
		if Vector2(lp.x, lp.z).distance_to(meta) < 0.9 or lp.z < meta.y - 0.3:
			_i += 1
	var d := meta - Vector2(lp.x, lp.z)
	if d.length() > 0.05:
		d = d.normalized()
		i.move = Vector2(d.x, -d.y)
	# ¿falta suelo un metro por delante? salta
	if pl.is_on_floor() and _salto == 0 and k != "casa":
		var de := pl.global_position + Vector3(d.x, 0, d.y) * 1.0
		var q := PhysicsRayQueryParameters3D.create(de + Vector3.UP * 0.6, de + Vector3.DOWN * 1.6, 1)
		q.exclude = [pl.get_rid()]
		var hueco := pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		# ¿o hay algo bajo en medio (un tambor caído, un murete)? también
		var q2 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 0.35, pl.global_position + Vector3.UP * 0.35 + Vector3(d.x, 0, d.y) * 1.5, 1)
		q2.exclude = [pl.get_rid()]
		var q3 := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 1.45, pl.global_position + Vector3.UP * 1.45 + Vector3(d.x, 0, d.y) * 2.2, 1)
		q3.exclude = [pl.get_rid()]
		var esp := pl.get_world_3d().direct_space_state
		var bajo := not esp.intersect_ray(q2).is_empty() and esp.intersect_ray(q3).is_empty()
		if hueco or bajo:
			i.jump_pressed = true
			_salto = 16
