extends Node
## LABORATORIO DE COMBINACIONES (lista de Sebastián). Cada una se ejecuta en el juego con las mismas órdenes que da un jugador y se
## apunta qué reconoce el juego, si se cae y a qué velocidad va. `-- --solo=nombre` prueba una; `-- --lote=0/4` reparte entre procesos.
##   godot --headless --fixed-fps 60 res://tests/pelicula_bcn/combos.tscn
const S := PlayerController.State
const COMBOS := CombosReales.LISTA
var game: Node
var pl: PlayerController
var _c: CombosReales
var _nombres: Array = []
var _caidas := 0

func _ready() -> void:
	var solo := ""
	var lote := 0
	var de := 1
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--solo="): solo = x.get_slice("=", 1)
		if x.begins_with("--lote="):
			lote = int(x.get_slice("=", 1).get_slice("/", 0)); de = int(x.get_slice("/", 1))
	SaveData.reset_progress_for_tests(); SaveData.progress.unlock_all = true
	Settings.slow_motion = false; Settings.twist_slowmo = false; Settings.giro_in_salto = false; Settings.takeoff_cam = false; Settings.rpg_survival = false
	game = load("res://scenes/main.tscn").instantiate(); add_child(game)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	Settings.rotation_assist = 2
	var run := BcnRun.entrar(game, "mj")
	pl = game.player
	Settings.trick_controls = 1
	Settings.parkour_auto = false
	for i in 240: await get_tree().physics_frame
	pl.move_performed.connect(func(n: String, _q: float, _i: Dictionary) -> void: _nombres.append(n))
	pl.bailed.connect(func(_r: String) -> void: _caidas += 1)
	game.router.scripted = func(i: InputIntent, _x: int) -> void:
		if _c != null: _c.mando(i)
	var sitio := Vector3(24.6, -5.2, -386.0)
	var dir := Vector3(0, 0, 1)
	var n := -1
	for id: String in COMBOS:
		n += 1
		if solo != "" and id != solo or solo == "" and n % de != lote:
			continue
		game.combo.reset_all(); game.flow.reset()
		_c = null
		run.distrito.reparte(sitio, true)
		pl.set_spawn(Transform3D(Basis(), sitio), dir); pl.respawn()
		for i in 50: await get_tree().physics_frame
		_nombres.clear(); _caidas = 0
		_c = CombosReales.new(pl, dir, COMBOS[id])
		var vel := ""
		var p0 := pl.global_position
		for f in 900:
			await get_tree().physics_frame
			if f % 6 == 0:
				var q := pl.global_position
				vel += "%s%.1f " % [S.keys()[pl.state].left(1), Vector2(q.x - p0.x, q.z - p0.z).length() * 10.0]
				p0 = q
			if _c.fin: break
		print("COMBO %-26s %s caídas %d  %s" % [id, "TODOS" if _c.fin and _c.hechos >= (COMBOS[id] as Array).size() else "a medias (%d de %d)" % [_c.hechos, (COMBOS[id] as Array).size()], _caidas, _nombres.filter(func(x: String) -> bool: return x != "Perfect Bonus" and not x.contains(":"))])
		if solo != "": print("  ", vel)
	get_tree().quit()
