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
var _en_centro := false
var _giros := ""                         # hacia qué lado gira cada truco: + / - (tirabuzón) · L+ / L- (lateral) · R+ / R- (rondada)
var _tw := 0.0
var _ro := 0.0
var _volo := false
var _sk := -1
func _mira_giro() -> void:
	if pl.state == S.SKILL and pl.skill_serial != _sk:
		_sk = pl.skill_serial
		if String(pl.skill.get("id", "")) in ["roundoff", "cartwheel"]:
			_giros += "R%s " % ("+" if int(pl.skill.get("side", 1)) > 0 else "-")
	if pl.state == S.AIR and pl.tricks.active:
		_volo = true
		_tw = float(pl.tricks.total.twist); _ro = float(pl.tricks.total.roll)
	elif _volo and pl.state != S.AIR:
		_volo = false
		if absf(_tw) > 1.0: _giros += "%s%.1f " % ["+" if _tw > 0 else "-", absf(_tw) / TAU]
		elif absf(_ro) > 3.0: _giros += "L%s " % ("+" if _ro > 0 else "-")
		_tw = 0.0; _ro = 0.0
# altura y caída de cada truco: [s de vuelo, m que suben los pies, s cayendo con el giro ya acabado]
var _alturas := ""
var _v0 := 0.0
var _y0 := 0.0
var _ymax := 0.0
var _gira_fin := 0.0
var _en := false
func _mira_altura() -> void:
	if pl.state == S.AIR:
		if not _en:
			_en = true; _v0 = 0.0; _y0 = pl.global_position.y; _ymax = _y0; _gira_fin = 0.0
		_v0 += 1.0 / 60.0
		_ymax = maxf(_ymax, pl.global_position.y)
		if pl.tricks.active and not pl.tricks.all_settled(): _gira_fin = _v0
	elif _en:
		_en = false
		if _v0 > 0.3: _alturas += "[%.2f s · sube %.2f m · sobra %.2f s] " % [_v0, _ymax - _y0, _v0 - _gira_fin]

func _sentido_ok() -> String:
	var mas := _giros.contains("+")
	var menos := _giros.contains("-")
	return ("¡CAMBIA DE LADO! " if mas and menos else "mismo lado ") + _giros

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
		if "--izquierda" in OS.get_cmdline_user_args(): _c.lado = -1
		var vel := ""
		var p0 := pl.global_position
		_giros = ""
		var atras := 0.0
		var xmax := -99.0
		for f in 900:
			await get_tree().physics_frame
			_mira_giro(); _mira_altura()
			var xx := (pl.global_position - sitio).dot(dir)
			xmax = maxf(xmax, xx)
			atras = maxf(atras, xmax - xx)
			if f % 6 == 0:
				var q := pl.global_position
				vel += "%s%.1f " % [S.keys()[pl.state].left(1), Vector2(q.x - p0.x, q.z - p0.z).length() * 10.0]
				p0 = q
			if _c.fin: break
		print("COMBO %-26s %s caídas %d  %s" % [id, "TODOS" if _c.fin and _c.hechos >= (COMBOS[id] as Array).size() else "a medias (%d de %d)" % [_c.hechos, (COMBOS[id] as Array).size()], _caidas, _nombres.filter(func(x: String) -> bool: return x != "Perfect Bonus" and not x.contains(":"))])
		print("    ALTURAS ", _alturas); _alturas = ""
		print("    SENTIDO %s · retrocede %.2f m" % [_sentido_ok(), atras])
		if solo != "": print("  ", vel)
	for id: String in CombosReales.DESDE:
		n += 1
		if solo != "" and id != solo or solo == "" and n % de != lote:
			continue
		if not _en_centro:
			_en_centro = true
			_c = null
			run = BcnRun.entrar(game, "centro")
			for i in 300: await get_tree().physics_frame
		_c = null
		game.combo.reset_all(); game.flow.reset()
		var r := CombosReales.base(id, run)
		run.distrito.reparte(r.pos, true)
		Settings.parkour_auto = bool(r.auto)
		pl.set_spawn(Transform3D(Basis(), r.pos), r.dir); pl.respawn()
		for i in 50: await get_tree().physics_frame
		_nombres.clear(); _caidas = 0
		var c := CombosReales.new(pl, (r.dir as Vector3).normalized(), CombosReales.DESDE[id][2])
		c._base = r.mando
		c._bmin = 130 if CombosReales.DESDE[id][0] == "kong" else 0
		_c = c
		_giros = ""
		for f in 1100:
			await get_tree().physics_frame
			_mira_giro(); _mira_altura()
			if c.fin: break
		print("COMBO %-30s %s caídas %d  %s" % [id, "TODOS" if c.fin and c.hechos > (CombosReales.DESDE[id][2] as Array).size() else "a medias (%d)" % c.hechos, _caidas, _nombres.filter(func(x: String) -> bool: return x != "Perfect Bonus" and not x.contains(":"))])
		print("    SENTIDO ", _sentido_ok())
	get_tree().quit()
