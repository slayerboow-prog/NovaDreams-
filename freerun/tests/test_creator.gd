extends Node
## FREERUN CREATOR · pruebas automáticas (fases A-E).
##   godot --headless --fixed-fps 60 res://tests/test_creator.tscn
## Formato, validación y límites · guardado y recuperación · todas las piezas se construyen con
## colisión · operaciones del editor (añadir, mover, deshacer, copiar, grupos, soltar) · gestos
## táctiles simulados · PROBAR MAPA con el atleta real (salida, checkpoint, meta, récord, caída al
## agua, plataformas móviles que lo llevan, golpe de la barra giratoria) · vuelta al editor ·
## rendimiento de un mapa grande.

var game: Node
var player: PlayerController
var results: Array = []
var _script: Callable
var _f := 0

func _ready() -> void:
	CreatorStore.dir_override = "user://creator_test"
	_wipe()
	Online.enabled = false
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	player = game.player
	game.router.scripted = _drive
	Settings.slow_motion = false
	Settings.takeoff_cam = false
	await frames(5)
	await t_format()
	await t_store()
	t_index()
	await t_catalog()
	await t_editor_ops()
	t_showcase()
	await t_panel()
	await t_gestures()
	await t_play()
	await t_links()
	await t_logic()
	await t_rules()
	await t_perf()
	await t_isolation()
	var failed := 0
	print("\n================ RESULTADOS CREATOR ================")
	for r in results:
		print(("  OK   " if r[1] else "  FAIL ") + r[0] + ("" if r[1] else "   -> " + r[2]))
		if not r[1]:
			failed += 1
	print("%d/%d pruebas superadas" % [results.size() - failed, results.size()])
	_wipe()
	get_tree().quit(1 if failed > 0 else 0)

func _wipe() -> void:
	var d := DirAccess.open("user://creator_test")
	if d:
		for fn in d.get_files():
			d.remove(fn)

func _drive(intent: InputIntent, _frame: int) -> void:
	intent.move = Vector2.ZERO
	intent.sprint = false
	intent.jump_held = false
	if _script.is_valid():
		_script.call(intent, _f)
	_f += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail := "") -> void:
	results.append([name, ok, detail])
	print(("[OK]   " if ok else "[FAIL] ") + name + ("" if ok else "  " + detail))

# ------------------------------------------------------------------ formato

func t_format() -> void:
	var m := CreatorMap.new_map("Prueba", "Tester")
	check("Mapa nuevo vacío es válido", CreatorMap.validate(m).is_empty(), str(CreatorMap.validate(m)))
	check("Publicar exige salida y meta", CreatorMap.validate(m, true).size() >= 2)
	var o := CreatorMap.make_obj(m, "platform", Vector3(1, 0, 2))
	m.objs.append(o)
	var js := CreatorMap.to_json(m)
	var back := CreatorMap.from_json(js)
	check("Ida y vuelta JSON conserva las piezas", back.objs.size() == 1 and CreatorMap.obj_pos(back.objs[0]) == Vector3(1, 0, 2) and String(back.objs[0].t) == "platform")
	# datos maliciosos o rotos
	var bad := back.duplicate(true)
	bad.objs[0].t = "bomba"
	check("Rechaza tipos desconocidos", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.objs[0].s = [500.0, 0.5, 3.0]
	check("Rechaza tamaños fuera de límites", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.objs[0].p = [9000.0, 0.0, 0.0]
	check("Rechaza piezas fuera del área", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.objs[0].p = ["x", 0.0, 0.0]
	check("Rechaza números no válidos", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.objs[0].m = "lava"
	check("Rechaza materiales no permitidos", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.name = "x".repeat(200)
	check("Rechaza nombres larguísimos", not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	for i in CreatorMap.MAX_OBJECTS + 1:
		bad.objs.append(CreatorMap.make_obj(bad, "block", Vector3(i % 50, 0, i / 50)))
	check("Rechaza más de %d piezas" % CreatorMap.MAX_OBJECTS, not CreatorMap.validate(bad).is_empty())
	bad = back.duplicate(true)
	bad.objs.append(CreatorMap.make_obj(bad, "start", Vector3.ZERO))
	bad.objs.append(CreatorMap.make_obj(bad, "start", Vector3(3, 0, 0)))
	check("Rechaza dos salidas", not CreatorMap.validate(bad).is_empty())
	check("JSON roto no carga", CreatorMap.from_json("{no es json").is_empty())
	var old := {"name": "Viejo", "objs": [{"i": 4, "t": "block", "p": [0, 0, 0], "s": [1, 1, 1], "m": "concrete"}]}
	var mig := CreatorMap.migrate(old)
	check("Migra mapas sin campos nuevos", CreatorMap.validate(mig).is_empty() and int(mig.next) == 5, str(CreatorMap.validate(mig)))

# ------------------------------------------------------------------ guardado

func t_store() -> void:
	var m := CreatorMap.new_map("Guardado", "Tester")
	m.objs.append(CreatorMap.make_obj(m, "wall", Vector3(2, 0, 0)))
	check("Guarda el proyecto", CreatorStore.save(m))
	var l := CreatorStore.load_map(String(m.id))
	check("Carga el proyecto", not l.is_empty() and l.objs.size() == 1)
	check("Aparece en la lista", CreatorStore.list().any(func(e): return String(e.id) == String(m.id)))
	m.objs.append(CreatorMap.make_obj(m, "block", Vector3(5, 0, 0)))
	CreatorStore.save(m)
	# el archivo principal se corrompe: se recupera la copia anterior
	var f := FileAccess.open("user://creator_test/%s.frmap" % m.id, FileAccess.WRITE)
	f.store_string("basura")
	f.close()
	var rec := CreatorStore.load_map(String(m.id))
	check("Recupera la copia de seguridad si el archivo se corrompe", not rec.is_empty() and rec.objs.size() == 1, str(rec.get("objs", []).size()))
	CreatorStore.delete(String(m.id))
	check("Borra el proyecto", CreatorStore.load_map(String(m.id)).is_empty() and not CreatorStore.list().any(func(e): return String(e.id) == String(m.id)))

# ------------------------------------------------------------------ biblioteca

func t_index() -> void:
	var a := CreatorMap.new_map("Perdido", "Tester")
	CreatorStore.save(a)
	var n := CreatorStore.list().size()
	var f := FileAccess.open(CreatorStore._dir() + "/index.json", FileAccess.WRITE)
	f.store_string("{cortado")
	f.close()
	check("Lista de mapas dañada: se rehace con todos los mapas", CreatorStore.list().size() == n and CreatorStore.list().any(func(e): return String(e.name) == "Perdido"), str(CreatorStore.list()))
	CreatorStore.delete(String(a.id))
	check("Un mapa borrado no reaparece", CreatorStore.list().size() == n - 1)

func t_catalog() -> void:
	var m := CreatorMap.new_map("Catálogo", "Tester")
	var x := -60.0
	for t in CreatorCatalog.ITEMS:
		m.objs.append(CreatorMap.make_obj(m, t, Vector3(x, 0, 0)))
		x += 6.0 if x < 60.0 else 0.0
	var w := CreatorWorld.new()
	add_child(w)
	w.setup(m, true)
	await frames(2)
	var no_col: Array = []
	var decor := ["bush", "trigger", "spawn", "tree", "mover", "lift", "vanish", "swinger", "pendulum", "spinner", "roller", "gem", "sensor"]
	for o in m.objs:
		var n: Node3D = w.nodes.get(int(o.i))
		if n == null:
			no_col.append(String(o.t) + "(sin nodo)")
			continue
		var cols := n.find_children("*", "CollisionShape3D", true, false)
		if cols.is_empty() and not String(o.t) in decor:
			no_col.append(String(o.t))
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty() and String(o.t) != "trigger":
			no_col.append(String(o.t) + "(sin malla)")
	check("Las %d piezas se construyen con malla y colisión" % CreatorCatalog.ITEMS.size(), no_col.is_empty(), str(no_col))
	var cats_ok := true
	for c in CreatorCatalog.CATS:
		if CreatorCatalog.items_in(c[0]).size() < 4:
			cats_ok = false
	check("Cada familia tiene al menos 4 piezas", cats_ok)
	# las barras son finas (el atleta las agarra) y los obstáculos de kong tienen tapa
	var bar_ok := true
	for o in m.objs:
		if String(o.t) == "bar":
			var p := w.global_transform * (CreatorMap.obj_pos(o) + Vector3(0, CreatorMap.obj_size(o).y + 0.3, 0))
			var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 0.5)
			var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
			bar_ok = not hit.is_empty()
	check("La barra tiene colisión fina a su altura", bar_ok)
	w.queue_free()
	await frames(2)

# ------------------------------------------------------------------ editor

func _open_editor(m: Dictionary) -> CreatorMode:
	CreatorStore.save(m)
	var cm := CreatorMode.open(game)
	cm.open_map(m, true)
	await frames(3)
	return cm

func t_editor_ops() -> void:
	var m := CreatorMap.new_map("Editor", "Tester")
	var cm := await _open_editor(m)
	var ed := cm.editor
	check("El editor se abre con su cámara", ed != null and ed.cam.current)
	check("El atleta queda oculto en el editor", not player.visible)
	var id := ed.add_piece("platform")
	check("Añadir pieza", id > 0 and ed.map.objs.size() == 1 and ed.sel == [id])
	var p0 := CreatorMap.obj_pos(ed.obj(id))
	ed.nudge("px", 2.0)
	check("Mover con precisión", is_equal_approx(CreatorMap.obj_pos(ed.obj(id)).x, p0.x + 2.0))
	ed.nudge("sy", 1.0)
	check("Escalar respeta límites", CreatorMap.obj_size(ed.obj(id)).y <= 6.0 and CreatorMap.obj_size(ed.obj(id)).y > 0.5)
	ed.nudge("ry", 15.0)
	check("Girar 15°", is_equal_approx(CreatorMap.obj_rot(ed.obj(id)).y, 15.0))
	ed.undo()
	check("Deshacer el giro", is_equal_approx(CreatorMap.obj_rot(ed.obj(id)).y, 0.0))
	ed.redo()
	check("Rehacer el giro", is_equal_approx(CreatorMap.obj_rot(ed.obj(id)).y, 15.0))
	ed.duplicate_sel()
	check("Duplicar", ed.map.objs.size() == 2 and ed.sel.size() == 1 and int(ed.sel[0]) != id)
	var dup: int = ed.sel[0]
	ed.select(id, true)
	ed.group_sel()
	ed.select(-1)
	ed.select(dup)
	check("Agrupar: tocar uno selecciona el grupo", ed.sel.size() == 2)
	ed.copy_sel()
	ed.paste()
	check("Copiar y pegar un grupo (grupo nuevo)", ed.map.objs.size() == 4 and ed.sel.size() == 2 and int(ed.obj(ed.sel[0]).g) != int(ed.obj(id).g))
	ed.ungroup_sel()
	check("Desagrupar", int(ed.obj(ed.sel[0]).g) == 0)
	ed.delete_sel()
	check("Borrar", ed.map.objs.size() == 2)
	ed.undo()
	check("Deshacer el borrado", ed.map.objs.size() == 4)
	# soltar: una caja elevada baja hasta apoyarse en la plataforma
	ed.select(-1)
	var b := ed.add_piece("block")
	var bo := ed.obj(b)
	bo.p = CreatorMap.vec_arr(CreatorMap.obj_pos(ed.obj(id)) + Vector3(0, 5, 0))
	ed.world.place_obj(bo)
	await frames(2)
	ed.drop_sel()
	var top := CreatorMap.obj_pos(ed.obj(id)).y + CreatorMap.obj_size(ed.obj(id)).y
	check("SOLTAR apoya la pieza encima de la de abajo", absf(CreatorMap.obj_pos(ed.obj(b)).y - top) < 0.05, "%.2f vs %.2f" % [CreatorMap.obj_pos(ed.obj(b)).y, top])
	ed.set_material("sport_blue")
	check("Cambiar acabado (solo los permitidos)", String(ed.obj(b).m) == "sport_blue")
	ed.set_material("lava")
	check("Ignora acabados no permitidos", String(ed.obj(b).m) == "sport_blue")
	check("Solo una salida", ed.add_piece("start") > 0 and ed.add_piece("start") == -2)
	check("Guardado automático marca cambios", ed.dirty)
	ed.save()
	check("Guardar", not ed.dirty and CreatorStore.load_map(String(m.id)).objs.size() == ed.map.objs.size())
	cm.exit_to_projects()
	await frames(2)
	check("Salir a MIS MAPAS: sin editor, atleta visible en el escenario de muestra", player.visible and cm.editor == null and cm.state == "maps" and cm.showcase)
	CreatorMode.close_silent(game)
	await frames(2)

# ------------------------------------------------------------------ gestos

func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	CreatorMode.current.ui._gui_input(e)

func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	CreatorMode.current.ui._gui_input(e)

func t_showcase() -> void:
	var m := CreatorShowcase.make()
	check("El mapa de muestra de la portada es un mapa válido", CreatorMap.validate(m, true).is_empty(), str(CreatorMap.validate(m, true)))

## Panel de propiedades, herramienta de selección, colores y copias de piezas iguales
func t_panel() -> void:
	var m := CreatorMap.new_map("Panel", "Tester")
	var a := CreatorMap.make_obj(m, "wall", Vector3(0, 0, 0))
	var b := CreatorMap.make_obj(m, "wall", Vector3(8, 0, 2))
	m.objs.append_array([a, b])
	var cm := await _open_editor(m)
	var ed := cm.editor
	var na: Node3D = ed.world.nodes[int(a.i)]
	var nb: Node3D = ed.world.nodes[int(b.i)]
	var shapes := func(n: Node3D) -> int: return n.find_children("*", "CollisionShape3D", true, false).size()
	check("Dos piezas iguales comparten malla y conservan su colisión", shapes.call(na) > 0 and shapes.call(na) == shapes.call(nb)
		and (na.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh == (nb.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh)
	check("Cada copia está en su sitio", nb.position.is_equal_approx(Vector3(8, 0, 2)) and na.position.is_equal_approx(Vector3.ZERO))
	ed.select(int(a.i))
	await frames(2)
	var u0 := ed.undo_stack.size()
	ed.begin_live()
	for i in 10:
		ed.nudge("px", 0.5)
	ed.end_live()
	check("Mantener + mueve paso a paso y es un solo deshacer", is_equal_approx(CreatorMap.obj_pos(a).x, 5.0) and ed.undo_stack.size() == u0 + 1, "x %.2f" % CreatorMap.obj_pos(a).x)
	ed.undo()
	check("Deshacer recupera la posición de partida", is_equal_approx(CreatorMap.obj_pos(ed.selected_objs()[0] if not ed.sel.is_empty() else m.objs[0]).x, 0.0))
	ed.select(int(m.objs[0].i))
	ed.set_value("sy", 4.0)
	check("Escribir un valor exacto cambia la medida", is_equal_approx(ed.value_of("sy"), 4.0))
	ed.set_cfg("col", 4)
	check("El color se guarda en la pieza y el mapa sigue siendo válido", int(ed.selected_objs()[0].c.get("col", 0)) == 4 and CreatorMap.validate(cm.map).is_empty())
	check("El objeto sin cambiar conserva su aspecto", int((m.objs[1].get("c", {}) as Dictionary).get("col", 0)) == 0)
	# el − / + real del panel, con toques
	await frames(2)                  # los botones anteriores se liberan al acabar el fotograma
	var hold: CK.Hold = null
	for n in cm.ui.find_children("*", "", true, false):
		if n is CK.Hold and (n as CK.Hold).ico == "plus":
			hold = n
			break
	var ap := ed.value_of(cm.ui._fld)
	var e := InputEventScreenTouch.new()
	e.position = hold.size * 0.5
	e.pressed = true
	hold._gui_input(e)
	await frames(2)
	var e2 := e.duplicate() as InputEventScreenTouch
	e2.pressed = false
	hold._gui_input(e2)
	await frames(3)
	check("Un toque en + avanza un solo paso", is_equal_approx(ed.value_of(cm.ui._fld) - ap, cm.ui._step_of(cm.ui._fld)), "%.2f" % (ed.value_of(cm.ui._fld) - ap))
	# paneles sin solaparse, en móvil ancho y en 16:9
	var bad := ""
	for key: String in cm.ui._rects:
		for k2: String in cm.ui._rects:
			if key < k2 and not (key in ["lib_detail", "g_save", "g_edit"] or k2 in ["lib_detail", "g_save"]):
				if (cm.ui._rects[key] as Rect2).grow(-1).intersects((cm.ui._rects[k2] as Rect2).grow(-1)):
					bad += "%s/%s " % [key, k2]
	check("Los paneles del editor no se solapan", bad == "", bad)
	cm.new_project(true)
	await frames(3)
	check("El parque de ejemplo se abre como mapa propio y válido", cm.map.objs.size() > 40 and cm.own and CreatorMap.validate(cm.map).is_empty())
	CreatorMode.close_silent(game)
	await frames(2)

func t_gestures() -> void:
	var m := CreatorMap.new_map("Gestos", "Tester")
	var o := CreatorMap.make_obj(m, "platform", Vector3(0, 0, 0))
	o.s = [4.0, 0.5, 4.0]
	m.objs.append(o)
	var cm := await _open_editor(m)
	var ed := cm.editor
	ed.target = Vector3.ZERO
	ed.dist = 20.0
	await frames(2)
	var sp := ed.cam.unproject_position(ed.world.global_transform * Vector3(0, 0.5, 0))
	_touch(0, sp, true)
	_touch(0, sp, false)
	check("Tocar una pieza la selecciona", ed.sel == [int(o.i)], str(ed.sel))
	var sky := Vector2(sp.x, 96)   # bajo la barra superior
	_touch(0, sky, true)
	_touch(0, sky, false)
	check("Tocar el cielo quita la selección", ed.sel.is_empty())
	ed.select(int(o.i))
	ed.tool = "move"
	var x0 := CreatorMap.obj_pos(ed.obj(int(o.i))).x
	var target_sp := ed.cam.unproject_position(ed.world.global_transform * Vector3(3, 0.5, 0))
	_touch(0, sp, true)
	var steps := 10
	for i in steps:
		var a := sp.lerp(target_sp, (i + 1.0) / steps)
		_drag(0, a, (target_sp - sp) / steps)
	_touch(0, target_sp, false)
	var x1 := CreatorMap.obj_pos(ed.obj(int(o.i))).x
	check("Arrastrar la pieza la mueve (ajustada a la cuadrícula)", absf(x1 - x0 - 3.0) < 0.6 and is_equal_approx(x1, snappedf(x1, 1.0)), "%.2f -> %.2f" % [x0, x1])
	ed.undo()
	check("El arrastre se deshace de una vez", is_equal_approx(CreatorMap.obj_pos(ed.obj(int(o.i))).x, x0))
	var yaw0 := ed.yaw
	_touch(0, sky, true)
	for i in 6:
		_drag(0, sky + Vector2(20 * (i + 1), 0), Vector2(20, 0))
	_touch(0, sky + Vector2(120, 0), false)
	check("Arrastrar fuera de la pieza orbita la cámara", absf(ed.yaw - yaw0) > 0.3 and ed.sel == [int(o.i)])
	var d0 := ed.dist
	_touch(0, Vector2(400, 300), true)
	_touch(1, Vector2(600, 300), true)
	_drag(1, Vector2(800, 300), Vector2(200, 0))
	_touch(1, Vector2(800, 300), false)
	_touch(0, Vector2(400, 300), false)
	check("Pellizcar acerca/aleja", ed.dist < d0 * 0.8, "%.1f -> %.1f" % [d0, ed.dist])
	ed.tool = "height"
	ed.select(int(o.i))
	var sp2 := ed.cam.unproject_position(ed.world.global_transform * Vector3(0, 0.5, 0))
	_touch(0, sp2, true)
	for i in 8:
		_drag(0, sp2 - Vector2(0, 15 * (i + 1)), Vector2(0, -15))
	_touch(0, sp2 - Vector2(0, 120), false)
	check("ALTURA: arrastrar hacia arriba sube la pieza", CreatorMap.obj_pos(ed.obj(int(o.i))).y > 0.4, "%.2f" % CreatorMap.obj_pos(ed.obj(int(o.i))).y)
	CreatorMode.close_silent(game)
	await frames(2)

# ------------------------------------------------------------------ probar

func _course() -> Dictionary:
	var m := CreatorMap.new_map("Circuito", "Tester")
	m.env.sea = true
	var add := func(t: String, p: Vector3, s = null, c = null) -> Dictionary:
		var o := CreatorMap.make_obj(m, t, p)
		if s != null:
			o.s = CreatorMap.vec_arr(s)
		if c != null:
			o.c = c
		m.objs.append(o)
		return o
	add.call("start", Vector3(0, 0, 0))
	add.call("platform", Vector3(8, 0, -10), Vector3(4, 0.3, 6))
	add.call("checkpoint", Vector3(0, 0, -10))
	add.call("mover", Vector3(12, 0, -10), Vector3(2.4, 0.4, 2.4), {"dist": 4.0, "period": 4.0, "axis": "x", "phase": 0.0})
	add.call("spinner", Vector3(-12, 0, -10), Vector3(8, 1.0, 8), {"speed": 0.35, "phase": 0.0})
	add.call("trampoline", Vector3(20, 0, 10), Vector3(3, 0.6, 3))
	add.call("finish", Vector3(0, 0, -24))
	return m

func t_play() -> void:
	var m := _course()
	var cm := await _open_editor(m)
	var ed := cm.editor
	ed.yaw = 1.234
	ed.add_piece("block")
	var undo_n := ed.undo_stack.size()
	cm.start_play(true)
	await frames(2)
	check("PROBAR: el atleta aparece en la salida", player.visible and player.global_position.distance_to(cm.world.start_spot()[0]) < 1.0,
		str(player.global_position) + " vs " + str(cm.world.start_spot()[0]))
	check("PROBAR: cámara del juego y mallas fusionadas", game.camera.cam.current and cm.world.editor == false)
	for i in 300:
		await get_tree().physics_frame
		if game.router.enabled:
			break
	check("Cuenta atrás y control", game.router.enabled)
	# correr hacia -z: sale de la salida (arranca el tiempo), sube a la plataforma, cruza el checkpoint
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	player.camera_yaw = 0.0
	for i in 240:
		await get_tree().physics_frame
		if cm.play.cp_reached.size() > 0:
			break
	_script = Callable()
	check("Arranca el cronómetro al salir", cm.play.running and cm.play.time > 0.2, str(cm.play_state()))
	check("Checkpoint alcanzado corriendo", cm.play.cp_reached.size() == 1, str(cm.play_state()) + " pos " + str(player.global_position - cm.world.global_position))
	# meta (atajo: se lleva al atleta delante de la meta y corre a través)
	game.place_player_at(cm.world.global_transform * Vector3(0, 0.1, -20), Vector3.FORWARD)
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	for i in 180:
		await get_tree().physics_frame
		if cm.play.done:
			break
	_script = Callable()
	check("Cruzar la meta termina la carrera", cm.play.done)
	check("Guarda el récord del mapa", SaveData.get_record("creator_" + String(m.id), null) != null)
	check("Muestra el resultado", not cm.ui._result.is_empty())
	# repetir y caída al agua
	cm.play.restart()
	for i in 300:
		await get_tree().physics_frame
		if game.router.enabled:
			break
	game.place_player_at(cm.world.global_transform * Vector3(0, 0.2, 70.0), Vector3.FORWARD)
	player.global_position = cm.world.global_transform * Vector3(0, 0.2, 70.0)
	# fuera del suelo (60 m de lado por defecto 120: se lleva más allá del borde)
	player.global_position = cm.world.global_transform * Vector3(0, -3.0, 80.0)
	await frames(3)
	check("Caer al agua devuelve a la salida/checkpoint", cm.play.falls >= 1 and (player.global_position - cm.world.global_position).y > -0.5, str(cm.play_state()))
	# plataforma móvil: lleva al atleta
	var mv: Dictionary = {}
	for k in cm.world.movers:
		if String(cm.world.movers[k].kind) == "slide":
			mv = cm.world.movers[k]
	var body: Node3D = mv.node
	game.place_player_at(body.global_position + Vector3(0, 0.6, 0), Vector3.FORWARD)
	await frames(20)
	var rel0: Vector3 = player.global_position - body.global_position
	var x0 := player.global_position.x
	await frames(60)
	var moved := absf(player.global_position.x - x0)
	var rel1: Vector3 = player.global_position - body.global_position
	check("La plataforma móvil lleva al atleta encima", moved > 0.5 and Vector2(rel1.x - rel0.x, rel1.z - rel0.z).length() < 0.4, "movió %.2f, deriva %.2f" % [moved, Vector2(rel1.x - rel0.x, rel1.z - rel0.z).length()])
	# barra giratoria: golpea
	var falls_before := player.stun
	var spin_c := cm.world.global_transform * Vector3(-12, 0, -10)
	var knocked := false
	for k in 4:
		game.place_player_at(spin_c + Vector3(2.5, 0.1, 0), Vector3.FORWARD)
		for i in 200:
			await get_tree().physics_frame
			if cm.world._knock_cd > 0.0:
				knocked = true
				break
		if knocked:
			break
	check("La barra giratoria derriba al atleta", knocked, "stun %.2f" % falls_before)
	# cama elástica: el atleta cae encima y rebota
	var tr: Array = cm.world.trampolines()
	check("La cama elástica se registra al jugar", tr.size() == 1 and player.trampolines.any(func(td): return td.node == tr[0].node))
	var tc := cm.world.global_transform * Vector3(20, 0, 10)
	game.place_player_at(tc + Vector3(0, 3.0, 0), Vector3.FORWARD)
	var max_vy := -99.0
	var touched := false
	for i in 120:
		await get_tree().physics_frame
		if player.global_position.y < tc.y + 1.0:
			touched = true
		if touched:
			max_vy = maxf(max_vy, player.velocity.y)
	check("La cama elástica hace rebotar", touched and max_vy > 4.0, "vy máx %.2f" % max_vy)
	# volver al editor: misma vista y mismo historial
	cm.back_to_editor()
	await frames(3)
	check("Volver al editor conserva la vista y el deshacer", cm.editor != null and is_equal_approx(cm.editor.yaw, 1.234) and cm.editor.undo_stack.size() == undo_n and cm.editor.cam.current)
	check("En el editor el atleta vuelve a ocultarse", not player.visible)
	CreatorMode.close_silent(game)
	await frames(2)
	check("Al salir se quitan las camas elásticas del mapa", not player.trampolines.any(func(td): return td.node == tr[0].node))

# ------------------------------------------------------------------ rendimiento

# ------------------------------------------------------------------ señales y mecanismos

func _until(cond: Callable, maxf: int) -> bool:
	for i in maxf:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()

func t_links() -> void:
	var m := CreatorMap.new_map("Conexiones", "Tester")
	var cm := await _open_editor(m)
	var ed := cm.editor
	ed.add_piece("switch")
	var sw: int = ed.sel[0]
	ed.add_piece("door_auto")
	var door: int = ed.sel[0]
	ed.add_piece("wall")
	var wall: int = ed.sel[0]
	check("Conectar pulsador y compuerta", ed.toggle_link(sw, door) == "" and CreatorMap.outs(ed.obj(sw)) == [door] and ed.inputs_of(door) == [sw])
	check("No deja conectar con una pieza que no obedece", ed.toggle_link(sw, wall) != "" and CreatorMap.outs(ed.obj(sw)) == [door])
	ed.undo()
	check("Deshacer quita la conexión", CreatorMap.outs(ed.obj(sw)).is_empty())
	ed.redo()
	check("Rehacer la pone", CreatorMap.outs(ed.obj(sw)) == [door])
	ed.sel = [sw, door]
	ed.duplicate_sel()
	var sw2 := -1
	var door2 := -1
	for id in ed.sel:
		if String(ed.obj(id).t) == "switch":
			sw2 = id
		else:
			door2 = id
	check("Las copias se conectan entre sí", sw2 > 0 and CreatorMap.outs(ed.obj(sw2)) == [door2] and CreatorMap.outs(ed.obj(sw)) == [door], str(ed.obj(sw2)))
	ed.select(door)
	ed.delete_sel()
	check("Borrar el receptor limpia la conexión", CreatorMap.outs(ed.obj(sw)).is_empty())
	ed.undo()
	check("Deshacer el borrado la recupera", CreatorMap.outs(ed.obj(sw)) == [door] and not ed.obj(door).is_empty())
	# por la interfaz: CONECTAR en propiedades, tocar la pieza en la escena, LISTO
	ed.toggle_link(sw, door)
	ed.select(sw)
	await frames(2)
	var link_b: CK.B = null
	for b in cm.ui.find_children("*", "Control", true, false):
		if b is CK.B and b.has_meta("act") and String(b.get_meta("act")) == "link" and not b.is_queued_for_deletion():
			link_b = b
	check("Propiedades del pulsador: botón CONECTAR", link_b != null)
	if link_b:
		link_b.pressed.emit()
		await frames(2)
		ed.frame_map()
		ed.target = CreatorMap.obj_pos(ed.obj(door))
		ed.dist = 24.0
		await frames(12)
		var sp := ed.cam.unproject_position(ed.world.global_transform * (CreatorMap.obj_pos(ed.obj(door)) + Vector3(0, 3, 0)))
		ed._begin_one(sp)
		ed._end_one(sp)
		await frames(2)
		check("Tocar la compuerta en la escena la conecta", CreatorMap.outs(ed.obj(sw)) == [door], str(ed.obj(sw)) + str(ed.pick(sp)))
		ed.end_link()
		check("LISTO vuelve al editor con el pulsador elegido", ed.link_from == -1 and ed.sel == [sw])
	check("El mapa conectado es válido y sobrevive al guardado", CreatorMap.validate(m).is_empty() and ed.save() and CreatorMap.outs(CreatorStore.load_map(String(m.id)).objs[0]) == [door], str(CreatorMap.validate(m)))
	var bad := m.duplicate(true)
	bad.objs[0].c["mode"] = "explota"
	check("Rechaza opciones desconocidas", not CreatorMap.validate(bad).is_empty())
	# vistas
	ed.sel = []
	var free := [ed.yaw, ed.pitch, ed.dist]
	ed.set_view("top")
	await frames(3)
	check("Vista aérea: mira hacia abajo", (-ed.cam.global_transform.basis.z).y < -0.98)
	ed.set_view("player")
	await frames(30)
	var eye := ed.cam.global_position.y - ed.world.global_position.y
	check("Vista del jugador: a la altura de los ojos", eye > 1.4 and eye < 6.0, str(eye))
	var p0 := ed.cam.global_position
	ed.pan(Vector2(0, 200))
	await frames(3)
	check("Vista del jugador: anda", ed.cam.global_position.distance_to(p0) > 1.0)
	ed.set_view("free")
	check("Vuelve a la vista libre donde estaba", absf(ed.yaw - free[0]) < 0.001 and absf(ed.dist - free[2]) < 0.001, str([free, ed.yaw, ed.pitch, ed.dist]))
	cm.exit_to_menu()
	await frames(3)

func t_logic() -> void:
	var m := CreatorMap.new_map("Lógica", "Tester")
	m.env.size = 200.0
	var id := {}
	var add := func(key: String, t: String, p: Vector3, c := {}, s = null) -> void:
		var o := CreatorMap.make_obj(m, t, p)
		if s != null:
			o.s = CreatorMap.vec_arr(s)
		o.c.merge(c, true)
		m.objs.append(o)
		id[key] = int(o.i)
	var out := func(a: String, l: Array) -> void:
		for o in m.objs:
			if int(o.i) == id[a]:
				o.c.out = l.map(func(x): return id[x])
	add.call("start", "start", Vector3(0, 0, 80))
	add.call("sw", "switch", Vector3(0, 0, 0), {"mode": "toggle"})
	add.call("door", "door_auto", Vector3(0, 0, -6), {"time": 0.5})
	add.call("doorinv", "door_auto", Vector3(6, 0, -6), {"time": 0.5, "inv": 1})
	add.call("mov", "mover", Vector3(12, 0, -6))
	add.call("hold", "switch", Vector3(0, 0, 20), {"mode": "hold"})
	add.call("sens", "sensor", Vector3(-10, 0, 0), {"mode": "timed", "dur": 1.0})
	add.call("and", "combiner", Vector3(-20, 0, 0), {"op": "and"})
	add.call("not", "combiner", Vector3(-22, 0, 0), {"op": "not"})
	add.call("tim", "timer", Vector3(-24, 0, 0), {"wait": 0.5, "dur": 0.5, "loop": 0})
	add.call("cross", "combiner", Vector3(-26, 0, 0), {"op": "or"})
	add.call("cross2", "combiner", Vector3(-28, 0, 0), {"op": "or"})
	add.call("boost", "booster", Vector3(30, 0, 0), {"power": 14.0, "dur": 1.0})
	add.call("launch", "launcher", Vector3(40, 0, 0), {"h": 4.0, "dist": 8.0})
	add.call("fan", "fan", Vector3(50, 0, 0), {"force": 9.0, "dist": 6.0})
	add.call("belt", "conveyor", Vector3(58, 0, 0), {"speed": 3.0}, Vector3(3, 0.4, 14))
	add.call("spk", "spikes", Vector3(-40, 0, 0), {"on": 10.0, "off": 0.5})
	add.call("fire", "flame", Vector3(-48, 0, 0), {"on": 10.0, "off": 0.5, "hit": "knock"})
	add.call("crush", "crusher", Vector3(-56, 0, 0), {"period": 2.0})
	add.call("crumb", "crumble", Vector3(-64, 3, 0), {"delay": 0.5, "back": 1.0})
	add.call("gem", "gem", Vector3(-72, 0, 0))
	add.call("gemdoor", "door_auto", Vector3(-72, 0, -8))
	out.call("sw", ["door", "doorinv", "mov", "and", "not"])
	out.call("sens", ["and"])
	out.call("and", ["tim"])
	out.call("tim", ["cross"])
	out.call("cross", ["cross2"])
	out.call("cross2", ["cross"])
	out.call("gem", ["gemdoor"])
	check("El mapa con todas las piezas nuevas es válido", CreatorMap.validate(m).is_empty(), str(CreatorMap.validate(m)))
	# el mapa guardado y releído (los números del JSON llegan con decimales)
	m = CreatorMap.from_json(CreatorMap.to_json(m))
	var cm := await _open_editor(m)
	cm.start_play(true)
	await _until(func(): return game.router.enabled, 400)
	var w := cm.world
	var lg := w.logic
	var at := func(p: Vector3) -> void: game.place_player_at(w.global_transform * p, Vector3.FORWARD)
	var pos := func() -> Vector3: return player.global_position - w.global_position
	var door_y := func(k: String) -> float: return (w.movers[id[k]].node as Node3D).position.y
	player.camera_yaw = 0.0
	at.call(Vector3(0, 0.1, 3))
	await frames(5)
	check("Sin señal: compuerta cerrada, la inversa abierta y plataforma parada", door_y.call("door") < 0.01 and door_y.call("doorinv") > 2.9 and float(w.movers[id.mov].tt) == 0.0, str([door_y.call("door"), door_y.call("doorinv")]))
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 0.6)
	var on := await _until(func(): return lg.on.get(id.sw, false), 200)
	_script = Callable()
	check("El atleta pisa el pulsador y lo enciende", on)
	await frames(45)
	check("Con señal: compuerta abierta, la inversa cerrada y plataforma en marcha", door_y.call("door") > 2.9 and door_y.call("doorinv") < 0.01 and float(w.movers[id.mov].tt) > 0.5, str([door_y.call("door"), door_y.call("doorinv")]))
	player.camera_yaw = 0.0
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	var crossed := await _until(func(): return pos.call().z < -8.0, 300)
	_script = Callable()
	check("Pasa corriendo por la compuerta abierta", crossed, str(pos.call()))
	check("Combinador: NINGUNA apagado, TODAS a falta del sensor", not lg.on.get(id["not"], false) and not lg.on.get(id["and"], false))
	at.call(Vector3(-10, 0.1, 0))
	await frames(4)
	check("El sensor detecta al atleta y TODAS se enciende", lg.on.get(id.sens, false) and lg.on.get(id["and"], false))
	check("El temporizador espera", not lg.on.get(id.tim, false))
	await frames(35)
	check("El temporizador se enciende a los 0,5 s", lg.on.get(id.tim, false))
	at.call(Vector3(0, 0.1, 40))
	await frames(75)
	check("El sensor con duración se apaga solo", not lg.on.get(id.sens, false))
	check("Un bucle de conexiones no bloquea el juego", lg.on.get(id.cross, false) and lg.on.get(id.cross2, false))
	at.call(Vector3(0, 0.1, 20))
	await frames(4)
	var h1: bool = lg.on.get(id.hold, false)
	at.call(Vector3(0, 0.1, 30))
	await frames(4)
	check("Pulsador MIENTRAS SE PISA", h1 and not lg.on.get(id.hold, false))
	# acelerador
	at.call(Vector3(30, 0.1, 6))
	player.camera_yaw = 0.0
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	var vmax := [0.0]
	await _until(func():
		vmax[0] = maxf(vmax[0], player.horizontal_velocity().length())
		return pos.call().z < -12.0, 300)
	_script = Callable()
	check("Acelerador: pasa de la carrera a 14 m/s", vmax[0] > 13.0 and pos.call().z < -11.0, "%.1f m/s en %s" % [vmax[0], str(pos.call())])
	# lanzador: mide altura y alcance reales
	at.call(Vector3(40, 0.5, 0))
	var y0: float = 0.35
	var top := [0.0]
	var land := await _until(func():
		top[0] = maxf(top[0], pos.call().y)
		return top[0] > 2.0 and player.state != PlayerController.State.AIR, 300)
	check("Muelle lanzador: sube los 4 m pedidos", absf(top[0] - y0 - 4.0) < 0.5, "%.2f" % (top[0] - y0))
	check("Muelle lanzador: cae a los 8 m pedidos", land and absf(-pos.call().z - 8.0) < 1.2, str(pos.call()))
	at.call(Vector3(40, 0.1, 4))
	player.camera_yaw = 0.0
	_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
	var ran := await _until(func(): return pos.call().y > 3.0, 200)
	_script = Callable()
	check("Muelle lanzador: también corriendo contra él", ran, str(pos.call()))
	# ventilador
	at.call(Vector3(50, 0.6, 0))
	top[0] = 0.0
	for i in 200:
		await get_tree().physics_frame
		top[0] = maxf(top[0], pos.call().y)
	check("Ventilador: levanta y mantiene en el aire al atleta", top[0] > 3.0 and pos.call().y > 2.0, "tope %.2f, y %.2f" % [top[0], pos.call().y])
	# cinta
	at.call(Vector3(58, 0.45, 5))
	await frames(10)
	var z0: float = pos.call().z
	await frames(60)
	check("Cinta: arrastra a 3 m/s sin tocar el mando", absf((z0 - pos.call().z) - 3.0) < 0.5, "%.2f m en 1 s" % (z0 - pos.call().z))
	# trampas
	at.call(Vector3(-40, 0.1, 5))
	var f0: int = cm.play.falls
	await frames(60)
	at.call(Vector3(-40, 0.2, 0))
	await frames(10)
	check("Pinchos: devuelven al último control", cm.play.falls == f0 + 1 and pos.call().distance_to(Vector3(0, 0, 80)) < 3.0, str([cm.play.falls, pos.call()]))
	await frames(70)
	at.call(Vector3(-48, 0.1, 0.6))
	var knocked := await _until(func(): return player.state == PlayerController.State.CRASH, 60)
	check("Lanzallamas en modo GOLPE: tira al atleta", knocked)
	await frames(150)
	at.call(Vector3(-56, 0.1, 0))
	f0 = cm.play.falls
	var hit := await _until(func(): return cm.play.falls > f0, 200)
	check("Prensa: aplasta al que se queda debajo", hit)
	at.call(Vector3(-64, 3.4, 0))
	await frames(15)
	var held: bool = pos.call().y > 3.0
	var fell := await _until(func(): return pos.call().y < 2.0, 120)
	check("Plataforma quebradiza: aguanta un momento y se cae", held and fell, str(pos.call()))
	await _until(func(): return String(lg.st[id.crumb].get("ph", "")) == "", 120)
	at.call(Vector3(-64, 3.4, 0))
	await frames(12)
	check("Plataforma quebradiza: vuelve a estar", pos.call().y > 3.0, str(pos.call()))
	# estrella
	check("Estrella: su compuerta empieza cerrada", door_y.call("gemdoor") < 0.01)
	at.call(Vector3(-72, 0.1, 0))
	await frames(50)
	check("Estrella recogida: cuenta y abre su compuerta", lg.gems_got == 1 and lg.gems_total == 1 and door_y.call("gemdoor") > 2.9, str([lg.gems_got, door_y.call("gemdoor")]))
	cm.play.restart()
	await frames(3)
	check("REPETIR deja todo como al principio", lg.gems_got == 0 and door_y.call("door") < 0.01 and not lg.on.get(id.sw, false) and (w.movers[id.gem].node as Node3D).visible)
	cm.exit_to_menu()
	await frames(3)

func t_rules() -> void:
	var m := _course()
	m["rules"] = {"time": 30, "falls": 0, "stars": true}
	check("Pedir estrellas sin ponerlas no deja publicar", not CreatorMap.validate(m, true).is_empty())
	m.objs.append(CreatorMap.make_obj(m, "gem", Vector3(0, 0, -16)))
	check("Con estrella sí", CreatorMap.validate(m, true).is_empty(), str(CreatorMap.validate(m, true)))
	var cm := await _open_editor(m)
	cm.start_play(true)
	await _until(func(): return game.router.enabled, 400)
	var w := cm.world
	var go := func(z0: float, cond: Callable) -> bool:
		game.place_player_at(cm.world.global_transform * Vector3(0, 0.1, z0), Vector3.FORWARD)
		player.camera_yaw = 0.0
		_script = func(i: InputIntent, _ff: int): i.move = Vector2(0, 1)
		var ok := await _until(cond, 240)
		_script = Callable()
		return ok
	await go.call(-7.0, func(): return cm.play.cp_reached.size() > 0)
	await go.call(-20.0, func(): return (player.global_position - w.global_position).z < -27.0)
	check("La meta no vale sin las estrellas", not cm.play.done)
	await go.call(-13.0, func(): return cm.play.done)
	check("Con todas las estrellas se completa y queda verificado", cm.play.done and cm.play.failed == "" and bool(m.get("verified", false)) and float(m.get("est", 0.0)) > 0.0, str(cm.play_state()))
	cm.play.restart()
	await _until(func(): return game.router.enabled, 400)
	cm.play.running = true
	player.global_position = w.global_transform * Vector3(0, -3, 90)
	await frames(3)
	check("SIN CAÍDAS: una caída termina la partida", cm.play.done and cm.play.failed != "")
	cm.play.restart()
	await _until(func(): return game.router.enabled, 400)
	cm.play.running = true
	cm.play.time = 29.95
	await frames(10)
	check("Tiempo límite: se acaba la partida", cm.play.done and cm.play.failed != "")
	# probar desde aquí
	m["verified"] = false
	cm.back_to_editor()
	await frames(3)
	var ed := cm.editor
	for o in m.objs:
		if String(o.t) == "checkpoint":
			ed.select(int(o.i))
	cm.start_play(true, ed.test_spot())
	await _until(func(): return game.router.enabled, 400)
	var lp: Vector3 = player.global_position - cm.world.global_position
	check("PROBAR DESDE AQUÍ empieza en la pieza elegida", Vector2(lp.x, lp.z + 10.0).length() < 1.0 and absf(lp.y) < 0.5, str(lp))
	w = cm.world
	await go.call(-20.0, func(): return cm.play.done)
	check("Desde aquí se puede llegar a meta, sin dar el mapa por completado", cm.play.done and not bool(m.get("verified", false)))
	cm.back_to_editor()
	await frames(3)
	check("Se vuelve al editor con las %d piezas" % m.objs.size(), cm.state == "edit" and cm.editor.map.objs.size() == m.objs.size())
	cm.exit_to_menu()
	await frames(3)

func t_perf() -> void:
	var m := CreatorMap.new_map("Grande", "Tester")
	var types := ["platform", "wall", "block", "pillar", "railing", "kong_box", "vault_box", "ramp", "container", "bar", "stairs", "post"]
	for i in 600:
		m.objs.append(CreatorMap.make_obj(m, types[i % types.size()], Vector3((i % 25) * 5.0 - 60.0, 0, (i / 25) * 5.0 - 60.0)))
	m.objs.append(CreatorMap.make_obj(m, "start", Vector3(0, 0, 70)))
	var t0 := Time.get_ticks_msec()
	var cm := await _open_editor(m)
	var t_edit := Time.get_ticks_msec() - t0
	var ed_meshes := cm.world.find_children("*", "MeshInstance3D", true, false).size()
	t0 = Time.get_ticks_msec()
	cm.start_play(true)
	var t_play := Time.get_ticks_msec() - t0
	await frames(2)
	var play_meshes := cm.world.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n.is_visible_in_tree()).size()
	print("PERF editor %d ms (%d mallas) · probar %d ms (%d mallas tras fusionar)" % [t_edit, ed_meshes, t_play, play_meshes])
	check("Mapa de 600 piezas: editor en < 6 s", t_edit < 6000, "%d ms" % t_edit)
	check("Mapa de 600 piezas: PROBAR en < 6 s", t_play < 6000, "%d ms" % t_play)
	check("Al probar se fusionan las mallas (≤ 60 llamadas fijas)", play_meshes <= 60, "%d mallas" % play_meshes)
	CreatorMode.close_silent(game)
	await frames(2)

# ------------------------------------------------------------------ aislamiento

func t_isolation() -> void:
	var cm := CreatorMode.open(game)
	cm.new_project()
	await frames(3)
	game.show_menu()
	await frames(3)
	check("Ir al menú cierra el editor y quita el mapa", CreatorMode.current == null and game.get_node_or_null("CreatorWorld") == null and game.get_node_or_null("CreatorEditor") == null)
	check("Tras salir, el atleta vuelve a verse y la cámara del juego manda", player.visible and game.camera.cam.current)
	game.start_mode("freerun")
	await frames(5)
	check("Los modos de siempre siguen funcionando", game.mode != null and game.mode.id == "freerun" and player.process_mode != Node.PROCESS_MODE_DISABLED)
	check("Hay proyectos guardados de las pruebas", CreatorStore.list().size() > 0)
