extends Node
## Lo de detrás de la cascada, de punta a punta con el atleta de verdad: el piloto sigue los `pasos` del mundo (trepa, salta,
## espera a que pase el agua, echa los mortales, aguanta en las piedras) y la cámara del final.
##   godot --headless --fixed-fps 60 res://tests/cascada/juega.tscn   (-- --desde=<punto de control> --hasta=<paso> --log --video=<carpeta> --de= --a=)

var game: Node
var pl: PlayerController
var run: SaltoRun
var d: DimCascada
var bien := 0
var mal := 0
var _i := 0
var _salto := 0
var _quieto := 0
var _mort := 0
var _atasco := 0
var _f := 0
var _log := false
var caidas := {}

func check(n: String, ok: bool, q := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + q)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	Prologo.sin_presentacion = true
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_log = a.has("log")
	var cada := int(a.get("cada", 60))
	run = CascadaRun.entrar(game)
	pl = game.player
	d = run.act as DimCascada
	Settings.parkour_auto = true
	Settings.slow_motion = false
	var graba := a.has("video")
	if graba: RenderingServer.render_loop_enabled = false
	else: game.camera.set_process(false)
	if a.has("desde"):
		run.cp = run._control(int(a.desde))
		run._go(run.cp)
		_i = _paso_de(run.cp[0] - d.position)
	var hasta := int(a.get("hasta", 1 << 20))
	print("pasos %d · controles %d · triángulos %d" % [d.pasos.size(), d.controles.size(), d.tris])
	pl.landed.connect(func(inf: Dictionary) -> void: if _log and not inf.get("trick", {}).is_empty(): print("  TRUCO ", inf.trick.get("name"), " ", inf.trick.get("flips"), " ", inf.trick.get("rolls"), " ", inf.get("quality")))
	game.router.scripted = _maneja
	var f0 := 0
	var falls := 0
	var tope := int(a.get("seg", 900)) * 60
	var tiempos := {}
	while _f < tope and not run._hecho and _i < hasta:
		await get_tree().physics_frame
		_f += 1
		if graba and _f >= int(a.get("de", 0)) and _f <= int(a.get("a", 1 << 30)) and _f % int(a.get("cada_img", 1)) == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [a.video, _f], 0.92)
			RenderingServer.render_loop_enabled = false
		if graba and _f > int(a.get("a", 1 << 30)): break
		if _atasco > 60 * 14:
			var pa := pl.global_position - d.position
			print("  ATASCADO f%d en el paso %d: está en (%.1f %.1f %.1f) %s y va a %s" % [_f, _i, pa.x, pa.y, pa.z, PlayerController.State.keys()[pl.state], d.pasos[_i]])
			var fr := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP, pl.global_position + Vector3(0, 1, -1.5), 1, [pl.get_rid()]))
			print("  delante: ", fr.get("collider"), " ", fr.get("position"), " aros ", d._aros.map(func(x): return [x.on, x.cs.disabled])); break
		if run.falls > falls:
			falls = run.falls
			caidas[_i] = int(caidas.get(_i, 0)) + 1
			if _log: print("  f%d CAE en el paso %d %s" % [_f, _i, d.pasos[mini(_i, d.pasos.size() - 1)]])
			for w in 50: await get_tree().physics_frame
			_i = _paso_de(pl.global_position - d.position)
			_atasco = 0
			if int(caidas.values().max()) >= 6:
				print("  SE RINDE: seis caídas en el mismo paso"); break
		if _log and _f % cada == 0:
			var p := pl.global_position - d.position
			print("  f%d paso %d (%.1f %.1f %.1f) %s → %s %s" % [_f, _i, p.x, p.y, p.z, PlayerController.State.keys()[pl.state], d.pasos[mini(_i, d.pasos.size() - 1)][0], d.pasos[mini(_i, d.pasos.size() - 1)][1]])
	print("FIN f%d paso %d/%d caídas %s" % [_f, _i, d.pasos.size(), caidas])
	check("Se recorre entero, de la cueva a la cámara", _i >= mini(hasta, d.pasos.size() - 1), "paso %d de %d en %.0f s de juego" % [_i, d.pasos.size(), _f / 60.0])
	if hasta > 100000:
		check("La luz despierta y se queda para siempre", CascadaRun.despierta())
		check("Los cinco anillos han ardido", d._aros.all(func(x): return x.on))
		check("La misión acaba", run._hecho)
	print("bien, %d · mal, %d" % [bien, mal])
	get_tree().quit()

## El paso que toca estando en p: el más cercano, y de ahí en adelante
func _paso_de(p: Vector3) -> int:
	var m := INF; var k := 0
	for i in d.pasos.size():
		var q: Vector3 = d.pasos[i][0]
		var l := Vector2(q.x - p.x, q.z - p.z).length() + absf(q.y - p.y) * 3.0
		if l < m - 0.01: m = l; k = i
	return k

func _hay_suelo(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 1.1, 1, [pl.get_rid()])
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _murete(g: Vector3, di: Vector3) -> bool:
	var e := pl.get_world_3d().direct_space_state
	var r := func(y: float) -> bool: return not e.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3.UP * y, g + Vector3.UP * y + di * 1.5, 1, [pl.get_rid()])).is_empty()
	return r.call(0.4) and not r.call(1.3)

func _maneja(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = true
	i.jump_pressed = false
	i.flip_press = 99
	i.jump_held = _salto > 0
	_salto = maxi(_salto - 1, 0)
	pl.camera_yaw = 0.0
	if run._busy or _i >= d.pasos.size(): return
	var p := pl.global_position - d.position
	var q: Array = d.pasos[_i]
	var que := String(q[1])
	var v: Vector3 = (q[0] as Vector3) - p
	var h := Vector2(v.x, v.z)
	var suelo := pl.state == PlayerController.State.GROUND
	# --- lo que hay que hacer antes de ir
	if que.begins_with("sube"):                           # se espera al bloque que llega
		var o: Dictionary = d._orbitas[int(que.trim_prefix("sube"))]
		var listo := false
		for b: Node3D in o.b:
			if suelo and Vector2(b.position.x - p.x, b.position.z - p.z).length() < 1.5: _i += 1; _quieto = 0; return
			var l: Vector3 = b.position - (o.c as Vector3)
			if absf(atan2(l.x, l.z) + signf(float(o.v)) * 0.11) < 0.05: listo = true
		if suelo and not listo and _quieto == 0: return
		_quieto = 1 if not (suelo and h.length() < 0.9 and absf(v.y) < 0.4) else 0
	elif que.begins_with("baja"):                          # se va subido, centrado en su bloque, hasta dar media vuelta
		var k := int(que.trim_prefix("baja"))
		var o: Dictionary = d._orbitas[k]
		_quieto = 0
		var mio: Node3D = null
		for b: Node3D in o.b:
			if Vector2(b.position.x - p.x, b.position.z - p.z).length() < 1.9: mio = b
		if mio != null and suelo:
			var l: Vector3 = mio.position - (o.c as Vector3)
			if absf(angle_difference(atan2(l.x, l.z), PI)) > 0.12:
				var e := Vector2(mio.position.x - p.x, mio.position.z - p.z)
				if e.length() > 0.35: i.move = Vector2(e.x, -e.y).limit_length(0.5)
				i.sprint = false
				return
	elif que.begins_with("pesa"):
		var k := int(que.trim_prefix("pesa"))
		if suelo and h.length() < 0.55 and absf(v.y) < 1.6:
			var sig: float = d._pesas[k + 1].k if k + 1 < d._pesas.size() else 0.0
			if sig > 0.12:
				return                                      # espera en su piedra a que suba la otra
			_i += 1; return
	elif que.begins_with("mortal"):
		var a: Dictionary = d._aros[int(que.trim_prefix("mortal"))]
		if a.on: _i += 1; _mort = 0; return
		if h.length() < 0.5 or _mort > 0:
			_mort += 1
			if suelo and _mort < 25: return                 # parado del todo
			if suelo and _mort % 90 == 25: i.flip_press = [2, -2, 0][int(a.cual)]
			return
	elif que == "quieto":
		if h.length() < 1.0: return
	# --- llegar
	if suelo and que == "" and _i > 0 and absf(v.y) < 0.9:                       # ya se ha pasado de largo: no se vuelve
		var an: Vector3 = d.pasos[_i - 1][0]
		var tr := Vector2(q[0].x - an.x, q[0].z - an.z)
		if tr.length() > 0.5 and h.dot(tr.normalized()) < 0.0 and h.length() < 2.6: _i += 1; return
	var cerca := 0.55 if que in ["trepa", "salta"] else 0.7
	if suelo and h.length() < cerca and absf(v.y) < 0.9 and not que.begins_with("pesa") and not que.begins_with("mortal"):
		if que.begins_with("chorro") and float(d.chorro(int(que.trim_prefix("chorro")))[1]) < 1.5: return        # espera a que escampe
		if que != "quieto": _i += 1
		_atasco = 0
		return
	var w := h.normalized()
	i.move = Vector2(w.x, -w.y)
	if h.length() < 1.2 and que == "": i.move *= 0.7
	_atasco += 1
	if not suelo: return
	var g := pl.global_position
	var di := Vector3(w.x, 0, w.y)
	# escalón alto delante: salta contra él; hueco delante: salta en el borde
	if que == "trepa" and v.y > 0.6 and h.length() < 2.1 and _salto == 0:
		i.jump_pressed = true; i.jump_held = true; _salto = 26
	elif _salto == 0 and _murete(g, di):
		i.jump_pressed = true; i.jump_held = true; _salto = 10
	elif _salto == 0 and not _hay_suelo(g + di * 0.55) and h.length() > 1.0:
		i.jump_pressed = true; i.jump_held = true; _salto = 22
