class_name CreatorMode
extends Node
## FREERUN CREATOR · une el editor, la prueba del mapa, la comunidad y el juego.
##
## Estados (y pantallas de CreatorUI):
##   home      portada: escenario 3D real hecho con piezas del catálogo y el atleta encima
##   maps      MIS MAPAS (proyectos del dispositivo, con su portada)
##   edit      editor 3D (cámara propia; el atleta queda oculto y quieto)
##   play      PROBAR MAPA / jugar un mapa: el atleta real (PlayerController, mismos movimientos,
##             trucos, cámara y controles) en el mapa construido sin guías del editor, con las
##             mallas fijas fusionadas (rendimiento) y los mecanismos en marcha
##   publish   PUBLICAR MAPA (portada, datos, visibilidad) → servidor
##   discover  DESCUBRIR MAPAS de la comunidad (filtros, buscador, favoritos) y su ficha
##   ranks     CLASIFICACIONES de un mapa publicado
## Al volver al editor se reconstruye el mapa editable y la cámara vuelve a donde estaba.
## Nada de esto toca el mundo principal: el mapa se monta lejos de la isla y se quita al salir.

static var current: CreatorMode
static var _starting := false            # start_mode() llamado desde aquí (no cerrar el editor)

var game: Node
var ui: CreatorUI
var map: Dictionary = {}
var world: CreatorWorld
var editor: CreatorEditor
var state := "home"
var play: Play
var own := true                          # el mapa es del jugador (se puede editar)
var remote := {}                         # ficha del mapa de la comunidad que se está jugando
var _cam_state := {}
var _show_cam: Camera3D                  # cámara de la portada
var _show_t := 0.0
var _show_spot := Vector3.ZERO
var showcase := false
var _island_tramps: Array = []          # camas elásticas de la isla (se restauran al salir del mapa)
var _tramps_set := false

static func open(g: Node) -> CreatorMode:
	close_silent(g)
	var c := CreatorMode.new()
	c.name = "CreatorMode"
	c.game = g
	g.add_child(c)
	current = c
	c.enter_home()
	return c

## Cierra el editor (al ir al menú o empezar otro modo): guarda y quita todo
static func close_silent(g: Node) -> void:
	if _starting:
		return
	if current != null and is_instance_valid(current):
		current._teardown()
		current.queue_free()
		CreatorWorld.drop_scenery()
	current = null

func _teardown() -> void:
	if editor and editor.dirty and own:
		editor.save()
	if play and game.mode == play:
		game.mode = null
	play = null
	_free_world()
	if ui:
		ui.queue_free()
		ui = null
	ZoneAtmosphere.override = {}
	CameraRig.far_dist = 400.0
	_show_player(true)
	game.router.enabled = true
	if game.camera and game.camera.cam:
		game.camera.cam.make_current()

func _free_world() -> void:
	if _tramps_set and game and is_instance_valid(game.player):
		game.player.trampolines = _island_tramps
		_tramps_set = false
	if play:
		play.cleanup()
	if editor:
		editor.queue_free()
		editor = null
	if world:
		world.queue_free()
		world = null
	if _show_cam:
		_show_cam.queue_free()
		_show_cam = null
	showcase = false

func _show_player(v: bool) -> void:
	var pl: PlayerController = game.player
	pl.visible = v
	pl.process_mode = Node.PROCESS_MODE_INHERIT if v else Node.PROCESS_MODE_DISABLED
	if game.rig:
		game.rig.visible = v

func _ensure_ui() -> void:
	if ui == null:
		ui = CreatorUI.new()
		ui.mode = self
		game.ui.add_child(ui)

func _menu_state() -> void:
	if game.mode:
		game.mode.stop()
		game.mode = null
	game.in_menu = true
	game.ui.show_main_menu(false)
	game.ui.show_hud(false)
	game.router.enabled = false
	_ensure_ui()

# ================================================================== portada y menús

## Escenario de fondo de la portada y de las pantallas de menú: el mapa de muestra en 3D con el
## atleta de pie encima de un bloque y una cámara que se mueve despacio.
func _ensure_showcase() -> void:
	if showcase:
		return
	_free_world()
	world = CreatorWorld.new()
	world.name = "CreatorWorld"
	game.add_child(world)
	world.setup(CreatorShowcase.make(), false)
	world.merge_static()
	world.apply_sky()
	CameraRig.far_dist = 1700.0
	_show_cam = Camera3D.new()
	_show_cam.fov = 52.0
	_show_cam.far = 4000.0
	add_child(_show_cam)
	_show_cam.make_current()
	_show_spot = world.global_transform * Vector3(4.5, 2.25, 6.0)
	_show_player(true)
	game.place_player_at(_show_spot, Vector3(-0.35, 0, -1).normalized())
	world.player = null                  # sin peligros en la portada
	showcase = true
	_show_t = 0.0

func _process(dt: float) -> void:
	if not showcase or _show_cam == null:
		return
	_show_t += dt
	# el atleta mira al parque; la cámara oscila despacio detrás de él
	var a := 0.55 + sin(_show_t * 0.12) * 0.16
	var look := _show_spot + Vector3(-7.0, -0.5, -14.0)
	_show_cam.global_position = _show_spot + Vector3(sin(a) * 5.4, 1.9, cos(a) * 5.4)
	_show_cam.look_at(look.lerp(_show_spot, 0.3), Vector3.UP)
	# girada hacia la izquierda: el atleta queda en el tercio derecho y el título a la izquierda
	_show_cam.global_rotate(Vector3.UP, 0.36)
	var pl: PlayerController = game.player
	if pl.global_position.distance_to(_show_spot) > 1.5:
		game.place_player_at(_show_spot, Vector3(-0.35, 0, -1).normalized())

func enter_home() -> void:
	state = "home"
	_menu_state()
	_ensure_showcase()
	ui.show_screen("home")

func enter_maps() -> void:
	state = "maps"
	_menu_state()
	_ensure_showcase()
	ui.show_screen("maps")
	_bake_missing_covers()

## Portadas que faltan (mapas antiguos o creados sin pasar por el editor): se montan de uno en uno
## lejos del escenario de muestra, se fotografían con el mismo encuadre que el editor y se guardan.
var _baking := false
func _bake_missing_covers() -> void:
	if _baking or DisplayServer.get_name() == "headless":
		return
	_baking = true
	var n := 0
	for e in CreatorStore.list():
		if n >= 6 or state != "maps" or not is_instance_valid(self):
			break
		var id := String(e.get("id", ""))
		if id == "" or CreatorStore.cover(id) != null:
			continue
		var m := CreatorStore.load_map(id)
		if m.is_empty() or (m.objs as Array).is_empty():
			continue
		var img: Image = await render_cover(m)
		if not is_instance_valid(self):
			return
		if img:
			CreatorStore.save_cover(id, img)
			n += 1
			if ui and state == "maps":
				ui._local_covers.erase(id)
				if ui.modal == "":
					ui._rebuild()
	_baking = false

## Foto de portada de un mapa cualquiera (sin abrir el editor): mapa completo con su escenario,
## a 3 km del escenario de muestra, en el mismo mundo (mismo cielo y sol).
func render_cover(m: Dictionary, size := Vector2i(384, 216), yaw := 0.6) -> Image:
	var w := CreatorWorld.new()
	w.animate = false
	game.add_child(w)
	w.setup(m, false)
	w.position = CreatorWorld.ORIGIN + Vector3(3000.0, 0.0, 0.0)
	var a := AABB()
	var first := true
	for o in m.objs:
		if String(o.t) == "building":
			continue
		var b := CreatorMap.obj_world_aabb(o)
		a = b if first else a.merge(b)
		first = false
	if first:
		a = AABB(Vector3(-8, 0, -8), Vector3(16, 4, 16))
	var vp := SubViewport.new()
	vp.size = size
	vp.world_3d = w.get_world_3d()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Camera3D.new()
	c.fov = 48.0
	c.far = 4000.0
	vp.add_child(c)
	add_child(vp)
	var ctr := w.global_transform * a.get_center()
	var r := maxf(a.size.length() * 0.5, 6.0)
	var pit := 0.52
	c.global_position = ctr + Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)) * r * 1.55
	c.look_at(ctr, Vector3.UP)
	c.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image() if is_instance_valid(vp) else null
	vp.queue_free()
	w.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	return img

func enter_discover() -> void:
	state = "discover"
	_menu_state()
	_ensure_showcase()
	ui.show_screen("discover")

## Clasificación de un mapa publicado ({id, name, ...})
func enter_ranks(info: Dictionary) -> void:
	remote = info
	state = "ranks"
	if play:
		if game.mode == play:
			game.mode = null
		play = null
	_menu_state()
	_ensure_showcase()
	ui.show_screen("ranks")

## Mapa nuevo: vacío (salida y meta) o con el parque de ejemplo ya montado para modificarlo
func new_project(park := false) -> void:
	var n := CreatorStore.list().size() + 1
	var m := CreatorMap.new_map("MI MAPA %d" % n, Cups.player_name if Cups.player_name != "" else "Creador")
	# punto de partida: salida y meta ya colocadas, para probar enseguida
	if park:
		var ex := CreatorShowcase.make()
		for key in ["env", "objs", "next"]:
			m[key] = ex[key]
	else:
		var st := CreatorMap.make_obj(m, "start", Vector3(0, 0, 8))
		m.objs.append(st)
		var fin := CreatorMap.make_obj(m, "finish", Vector3(0, 0, -16))
		m.objs.append(fin)
	CreatorStore.save(m)
	open_map(m, true)

func open_id(id: String) -> void:
	var m := CreatorStore.load_map(id)
	if m.is_empty():
		ui.toast("No se pudo abrir el mapa", CK.RED)
		return
	open_map(m, true)

func open_map(m: Dictionary, editable: bool) -> void:
	var errs := CreatorMap.validate(m)
	if not errs.is_empty():
		ui.toast("Mapa no válido: %s" % String(errs[0]), CK.RED)
		return
	map = m
	own = editable
	if editable:
		remote = {}
		_cam_state = {}
		_enter_edit()
	else:
		start_play(false)

## Jugar un mapa de la comunidad: se descarga, se valida contra el catálogo y se juega
func play_remote(info: Dictionary) -> String:
	var d := await CreatorNet.get_map(String(info.id))
	if d.has("error"):
		return String(d.error)
	var m := CreatorMap.migrate(d.get("map", {}) as Dictionary)
	var errs := CreatorMap.validate(m, true)
	if not errs.is_empty():
		return "Mapa no válido: %s" % String(errs[0])
	remote = (d.get("info", info) as Dictionary)
	map = m
	own = false
	_cam_state = {}
	start_play(false)
	CreatorNet.played(String(info.id))
	return ""

## Copia editable de un mapa de la comunidad (si su autor lo permite)
func copy_remote(info: Dictionary) -> String:
	var d := await CreatorNet.get_map(String(info.id))
	if d.has("error"):
		return String(d.error)
	var src := CreatorMap.migrate(d.get("map", {}) as Dictionary)
	if not CreatorMap.validate(src).is_empty():
		return "Mapa no válido"
	var c := CreatorMap.new_map(String(src.name).left(CreatorMap.MAX_NAME - 7) + " (copia)", Cups.player_name)
	for k in CreatorMap.COPY_KEYS:
		if src.has(k):
			c[k] = src[k]
	CreatorStore.save(c)
	open_map(c, true)
	return ""

# ================================================================== editor

func _enter_edit() -> void:
	state = "edit"
	if play:
		play.cleanup()
		play = null
	if game.mode:
		game.mode.stop()
		game.mode = null
	game.in_menu = true
	game.ui.show_hud(false)
	game.router.enabled = false
	_show_player(false)
	_free_world()
	world = CreatorWorld.new()
	world.name = "CreatorWorld"
	game.add_child(world)
	world.setup(map, true)
	world.apply_sky()
	CameraRig.far_dist = 1700.0
	editor = CreatorEditor.new()
	editor.name = "CreatorEditor"
	game.add_child(editor)
	editor.setup(map, world)
	if not _cam_state.is_empty():
		editor.target = _cam_state.target
		editor.yaw = _cam_state.yaw
		editor.pitch = _cam_state.pitch
		editor.dist = _cam_state.dist
		editor.grid_i = _cam_state.grid
		editor.undo_stack = _cam_state.undo
		editor.redo_stack = _cam_state.redo
		world.set_grid_step(editor.grid_step())
	_ensure_ui()
	ui.attach_editor(editor)
	ui.show_screen("edit")

func save_now() -> bool:
	if editor:
		return editor.save()
	return CreatorStore.save(map)

## Guarda la portada del proyecto (render del propio mapa) si estamos en el editor
func refresh_cover() -> void:
	if editor == null or not own:
		return
	var img := await editor.capture_cover()
	if img and is_instance_valid(self) and map.has("id"):
		CreatorStore.save_cover(String(map.id), img)

func exit_to_projects() -> void:
	if editor and own:
		editor.save()
		await refresh_cover()
	_cam_state = {}
	ZoneAtmosphere.override = {}
	enter_maps()

func exit_to_menu() -> void:
	var g := game
	close_silent(g)
	g.show_menu()

## Publica el mapa abierto. opts: name, desc, tags, diff, public, allow_copy. Devuelve "" o el error.
func publish(opts: Dictionary) -> String:
	var errs := CreatorMap.validate(map, true)
	if not errs.is_empty():
		return String(errs[0])
	if not bool(map.get("verified", false)):
		return "Completa el mapa en PROBAR MAPA antes de publicarlo"
	map.name = String(opts.get("name", map.name)).strip_edges().left(CreatorMap.MAX_NAME)
	map.desc = String(opts.get("desc", "")).left(CreatorMap.MAX_DESC)
	map.tags = (opts.get("tags", []) as Array).slice(0, CreatorMap.MAX_TAGS)
	map.diff = int(opts.get("diff", 2))
	map["pub_opts"] = {"public": bool(opts.get("public", true)), "allow_copy": bool(opts.get("allow_copy", false))}
	save_now()
	var d := await CreatorNet.publish(map, opts, CreatorStore.cover_b64(String(map.id)))
	if d.has("error"):
		return String(d.error)
	map["pub_id"] = String(d.get("id", ""))
	save_now()
	return ""

# ================================================================== probar / jugar

## PROBAR MAPA (testing = true, se vuelve al editor) o jugar un mapa de otro (testing = false)
## from: [posición, dirección] para empezar a mitad de recorrido (solo practicar: no guarda récord ni
## da el mapa por completado)
func start_play(testing: bool, from: Array = []) -> void:
	if not testing:
		_cam_state = {}
	var spot: Array = []
	if editor:
		editor.set_view("free")
		_cam_state = {"target": editor.target, "yaw": editor.yaw, "pitch": editor.pitch, "dist": editor.dist,
			"grid": editor.grid_i, "undo": editor.undo_stack, "redo": editor.redo_stack}
		if own:
			editor.save()
			await refresh_cover()
	_free_world()
	world = CreatorWorld.new()
	world.name = "CreatorWorld"
	game.add_child(world)
	world.setup(map, false)
	world.merge_static()
	spot = world.start_spot() if from.is_empty() else from
	if spot.is_empty():
		spot = [world.global_transform * Vector3(0, 0.1, 0), Vector3.FORWARD]
	state = "play"
	_starting = true
	game.start_mode("freerun")
	_starting = false
	if game.mode:
		game.mode.stop()
	play = Play.new()
	play.cm = self
	play.testing = testing
	play.from_here = not from.is_empty()
	play.world = world
	play.setup(game)
	world.trapped.connect(play.on_trap)
	world.gem_taken.connect(play.on_star)
	world.pushed.connect(play.on_push)
	world.signal_changed.connect(play.on_signal)
	game.mode = play
	_show_player(true)
	world.player = game.player
	if not _tramps_set:
		_island_tramps = game.player.trampolines
		_tramps_set = true
	game.player.trampolines = _island_tramps + world.trampolines()
	CameraRig.far_dist = 1700.0
	world.apply_sky()
	game.camera.cam.make_current()
	play.spawn = spot
	play.restart()
	_ensure_ui()
	ui.show_screen("play")

func back_to_editor() -> void:
	if not own:
		if remote.is_empty():
			enter_maps()
		else:
			enter_discover()
		return
	_enter_edit()

## Paso de las pruebas automáticas y del bot: el estado de la partida
func play_state() -> Dictionary:
	if play == null:
		return {}
	return {"time": play.time, "running": play.running, "done": play.done, "cp": play.cp_reached.size(), "cps": play.cp_total, "falls": play.falls}

# ================================================================== partida en el mapa

class Play:
	extends GameModes.Base
	var cm: CreatorMode
	var world: CreatorWorld
	var testing := true
	var spawn: Array = []
	var respawn_at: Array = []
	var time := 0.0
	var running := false
	var done := false
	var falls := 0
	var from_here := false           # PROBAR DESDE AQUÍ
	var failed := ""                 # condición incumplida: partida perdida
	var rules := {}
	var cp_total := 0
	var cp_reached := {}             # n -> true
	var hide_hud_timer := true       # el cronómetro lo dibuja CreatorUI (sin duplicar el del HUD)
	var _inside := {}                # id de zona -> dentro (para disparar al entrar)
	var _boost_cd := 0.0

	func _init() -> void:
		id = "creator"

	func cleanup() -> void:
		pass

	func restart() -> void:
		time = 0.0
		running = false
		done = false
		falls = 0
		cp_reached.clear()
		_inside.clear()
		cp_total = world.funcs("cp").size()
		respawn_at = spawn
		failed = ""
		rules = CreatorMap.rules(world.map)
		world.clock = 0.0
		world.logic.reset()
		_place(spawn)
		game.start_countdown()

	func _place(sp: Array) -> void:
		game.place_player_at(sp[0], sp[1])
		game.camera.snap()

	func status_text() -> String:
		return ""                        # el tiempo, el récord y los checkpoints los pinta CreatorUI

	func extra_button() -> String:
		return ""                        # la interfaz de prueba del Creator lleva su propio botón

	func on_extra_button() -> void:
		if testing:
			cm.back_to_editor()
		else:
			cm.exit_to_projects()

	func tick(dt: float) -> void:
		if done or not is_instance_valid(world):
			return
		var pp: Vector3 = player.global_position
		if not running and game.router.enabled and not world.funcs("start").is_empty():
			# el tiempo arranca al salir de la plataforma de salida
			if not world.inside(world.funcs("start")[0], pp, 0.2):
				running = true
		elif not running and game.router.enabled and world.funcs("start").is_empty():
			running = true
		if from_here and game.router.enabled:
			running = true
		if running:
			time += dt
			if int(rules.time) > 0 and time >= float(rules.time) and not from_here:
				_fail("SE ACABÓ EL TIEMPO")
				return
		world.update_clocks(ChallengePark.fmt(time))
		_boost_cd = maxf(_boost_cd - dt, 0.0)
		# caída al agua o fuera del mapa
		if pp.y < world.global_position.y + CreatorWorld.FALL_Y:
			_fall()
			return
		for o in world.map.objs:
			var fn := String(CreatorCatalog.info(String(o.t)).get("fn", ""))
			if fn == "" or fn == "start":
				continue
			var inside := world.inside(o, pp + Vector3.UP * 0.9, 0.15)
			var was := bool(_inside.get(int(o.i), false))
			_inside[int(o.i)] = inside
			if not inside or was:
				continue
			match fn:
				"cp":
					var n := int(o.c.get("n", 1))
					if not cp_reached.has(n):
						cp_reached[n] = true
						respawn_at = [pp, player.facing]
						game.ui.popup("CHECKPOINT %d/%d   %s" % [cp_reached.size(), cp_total, ChallengePark.fmt(time)], KitUI.CYAN)
				"spawn":
					var s := CreatorMap.obj_size(o)
					respawn_at = [world.global_transform * (CreatorMap.obj_xf(o) * Vector3(0, s.y + 0.05, 0)), player.facing]
				"trigger":
					_trigger(o)
				"finish":
					if from_here:
						_finish()
					elif bool(rules.stars) and world.logic.gems_got < world.logic.gems_total:
						game.ui.popup("Faltan estrellas: %d/%d" % [world.logic.gems_got, world.logic.gems_total], Color(1, 0.55, 0.3))
					elif cp_reached.size() < cp_total:
						game.ui.popup("Faltan checkpoints: %d/%d" % [cp_reached.size(), cp_total], Color(1, 0.55, 0.3))
					else:
						_finish()

	func _trigger(o: Dictionary) -> void:
		match String(o.c.get("action", "boost")):
			"boost":
				if _boost_cd <= 0.0:
					var f: Vector3 = player.facing
					player.velocity += Vector3(f.x, 0.0, f.z).normalized() * 6.0 + Vector3.UP * 2.0
					_boost_cd = 1.0
			"respawn":
				_fall()
			"start_timer":
				running = true
			"stop_timer":
				running = false

	func _fall() -> void:
		falls += 1
		if int(rules.falls) >= 0 and falls > int(rules.falls) and not from_here:
			_fail("SIN CAÍDAS" if int(rules.falls) == 0 else "HAS SUPERADO LAS %d CAÍDAS" % int(rules.falls))
			return
		_place(respawn_at)

	## No se cumplió una condición del mapa: se acaba la partida (REPETIR o salir)
	func _fail(why: String) -> void:
		failed = why
		done = true
		running = false
		_place(respawn_at)
		cm.ui.show_result(time, null, false, falls)

	func _fb(snd: String, vol := 1.0, pitch := 1.0) -> void:
		var fb := game.get_node_or_null("Feedback") as Feedback
		if fb:
			fb.play(snd, vol, pitch)

	func on_trap() -> void:
		if done:
			return
		_fb("bail", 0.8)
		_fall()

	func on_star(got: int, total: int) -> void:
		_fb("chime", 0.8, 1.0 + 0.06 * got)
		game.ui.popup("ESTRELLA %d/%d" % [got, total], CK.YEL)

	func on_push(kind: String) -> void:
		_fb("jump", 1.0, 0.7 if kind == "launch" else 1.3)

	func on_signal(_id: int, now: bool) -> void:
		_fb("slap", 0.7, 1.4 if now else 1.0)

	func _finish() -> void:
		done = true
		running = false
		if from_here:
			cm.ui.show_result(time, null, false, falls)
			return
		var key := "creator_" + String(world.map.id)
		var prev = SaveData.get_record(key, null)
		var best := SaveData.submit_record(key, time, false)
		if testing and cm.own:
			# completado de principio a fin: ya se puede publicar
			cm.map["verified"] = true
			cm.map["est"] = snappedf(time, 0.1)          # tiempo estimado: el del creador
			CreatorStore.save(cm.map)
		cm.ui.show_result(time, prev, best, falls)
		if not cm.remote.is_empty():
			var d := await CreatorNet.score(String(cm.remote.id), time)
			if is_instance_valid(cm) and cm.ui:
				cm.ui.online_result(d)

	func on_respawn() -> void:
		pass
