extends Node
## VERIFICADOR DE LAS RECETAS DEL TRÁILER (tests/pelicula_bcn/recetas.gd). Solo física, sin dibujar.
## Cada receta se corre VECES veces (3) con los botones del juego y se imprime lo que el atleta ha dicho que hacía
## (`move_performed`, `landed`, `bailed`), si salió lo esperado, cuándo, dónde acaba y cuánto sitio libre hay alrededor.
##   godot --headless --fixed-fps 60 res://tests/pelicula_bcn/recetas_prueba.tscn -- [--solo=a,b] [--barrio=rambla] [--veces=3] [--traza]
##   --sonda=/ruta/abs/sonda.gd [--barrio=x]: carga el barrio y llama a `ir(h)` de ese guion (exploración; no es parte de la entrega)
const S := PlayerController.State

var game: Node
var run: BcnRun
var pl: PlayerController
var man: Dictionary
var barrio := "?"
var arg := {}
var moves: Array = []                   # nombres, en orden
var cuando: Array = []                  # [fotograma, nombre]
var caidas: Array = []                  # motivos de `bailed`
var suelos: Array = []                  # resultados de `landed`
var _s := Callable()
var _f := 0
var _conectado: PlayerController
var _mandos0 := 5

func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		arg[kv[0]] = x.substr(x.find("=") + 1) if kv.size() > 1 else "1"
	SaveData.reset_progress_for_tests()
	SaveData.progress.unlock_all = true
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	Engine.max_fps = 0
	_mandos0 = Settings.trick_controls
	seed(7)
	if arg.has("parque"):
		RecetasBcn.forzar_parque = String(arg.parque)
	if arg.has("sonda"):
		entra(String(arg.get("barrio", "")))
		var sd: Object = (load(String(arg.sonda)) as GDScript).new()
		await sd.call("ir", self)
		get_tree().quit()
		return
	var solo: Array = Array(String(arg.get("solo", "")).split(",", false))
	var veces := int(arg.get("veces", 3))
	var resumen := []
	var por_barrio := {}
	for n: String in RecetasBcn.NOMBRES:
		if not solo.is_empty() and n not in solo:
			continue
		var b: String = RecetasBcn.barrio_de(n)
		if arg.has("barrio") and b != String(arg.barrio):
			continue
		if not por_barrio.has(b):
			por_barrio[b] = []
		por_barrio[b].append(n)
	for b: String in por_barrio:
		entra(b)
		for n: String in por_barrio[b]:
			resumen.append(await prueba(n, veces))
	print("\n==== RESUMEN ====")
	for l: String in resumen:
		print(l)
	get_tree().quit()

func entra(b: String) -> void:
	if b == barrio:
		return
	barrio = b
	run = BcnRun.entrar(game, b)
	pl = game.player
	man = run.distrito.man
	Settings.slow_motion = false
	if _conectado != pl:
		_conectado = pl
		pl.move_performed.connect(func(a: String, _q: float, _i: Dictionary) -> void:
			moves.append(a); cuando.append([_f, a]))
		pl.bailed.connect(func(r: String) -> void: caidas.append([_f, r]))
		pl.landed.connect(func(r: Dictionary) -> void: suelos.append([_f, String(r.get("quality", "")), snappedf(float(r.get("impact", 0.0)), 0.1), bool(r.get("rolled", false)), snappedf(float(r.get("drop", 0.0)), 0.1)]))
	game.router.scripted = func(i: InputIntent, _n: int) -> void:
		RecetasBcn.limpia(i)
		if _s.is_valid():
			_s.call(i, _f)
		_f += 1
	print("BARRIO «%s» cargado" % b)

func fr(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func pon(q: Vector3, d: Vector3) -> void:
	_s = Callable()
	run.distrito.reparte(q, true)
	pl.set_spawn(Transform3D(Basis(), q), d)
	pl.respawn()
	pl.camera_yaw = atan2(-d.x, -d.z)
	await fr(20)
	moves.clear(); cuando.clear(); caidas.clear(); suelos.clear()

func corre(s: Callable, n: int, c := Callable()) -> bool:
	_f = 0
	_s = s
	for i in n:
		await get_tree().physics_frame
		run.distrito.reparte(pl.global_position)
		if c.is_valid() and c.call():
			_s = Callable()
			return true
	_s = Callable()
	return false

func rayo(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [pl.get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

## metros libres desde `de` hacia `dir` (capa 1), hasta `tope`
func libre(de: Vector3, dir: Vector3, tope := 12.0) -> float:
	var r := rayo(de, de + dir * tope)
	return tope if r.is_empty() else snappedf(de.distance_to(r.position), 0.1)

## [izquierda, derecha, detrás, delante, arriba] a 1,2 m del suelo
func hueco(p: Vector3, dir: Vector3) -> Array:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var der := d.cross(Vector3.UP)
	var o := p + Vector3.UP * 1.2
	return [libre(o, -der), libre(o, der), libre(o, -d), libre(o, d), libre(o, Vector3.UP, 20.0)]

func suelo(x: float, y: float, z: float, hondo := 8.0) -> Vector3:
	var h := rayo(Vector3(x, y, z), Vector3(x, y - hondo, z))
	return h.position if not h.is_empty() else Vector3.INF

func prueba(n: String, veces: int) -> String:
	var bien := 0
	var linea := ""
	var r0 := {}
	for v in veces:
		var r: Dictionary = RecetasBcn.receta(n, run, pl)
		if r.is_empty():
			print("RECETA %s: sin sitio en este barrio" % n)
			return "%-16s SIN SITIO" % n
		r0 = r
		Settings.parkour_auto = bool(r.get("auto", true))
		Settings.rotation_assist = int(r.get("asiste", 2))
		Settings.trick_controls = _mandos0
		for k: String in r.get("ajustes", {}):
			Settings.set(k, r.ajustes[k])
		var pos: Vector3 = r.pos
		var dir: Vector3 = r.dir
		await pon(pos, dir)
		var y0 := pl.global_position.y
		var st := {"ymin": y0, "ymax": y0, "vmax": 0.0, "est": {}, "donde": {}}
		var mando: Callable = r.mando
		var esp: Array = r.espera
		await corre(func(i: InputIntent, f: int) -> void:
			mando.call(i, f, pl)
			st.ymin = minf(st.ymin, pl.global_position.y); st.ymax = maxf(st.ymax, pl.global_position.y)
			st.vmax = maxf(st.vmax, pl.speed())
			st.est[S.keys()[pl.state]] = int(st.est.get(S.keys()[pl.state], 0)) + 1
			if arg.has("traza") and f % 6 == 0:
				print("   f%d %s %s v %.1f vy %.1f" % [f, S.keys()[pl.state], str(pl.global_position.snappedf(0.01)), pl.speed(), pl.velocity.y])
			for c: Array in cuando:
				if not st.donde.has(c[0]):
					st.donde[c[0]] = [c[1], pl.global_position.snappedf(0.01)], int(r.frames))
		# lo esperado: cada nombre de `espera` tiene que haber salido (una alternativa «A|B» vale con cualquiera)
		var ok := true
		for e: String in esp:
			var alguno := false
			for alt in e.split("|"):
				if alt in moves or (alt.begins_with("~") and bool(r.get("visto", {}).get(alt, false))):
					alguno = true
			ok = ok and alguno
		var mal: Array = r.get("sin", [])
		for m: String in mal:
			if m in moves:
				ok = false
		if not caidas.is_empty() and not bool(r.get("cae", false)):
			ok = false
		if ok:
			bien += 1
		if r.has("visto") and r.visto.has("~Slide"):
			r.visto["~Slide"] = int(st.est.get("SLIDE", 0)) > 60          # el tobogán no emite nombre: cuenta el estado SLIDE
			ok = ok and r.visto["~Slide"]
			if ok and bien < v + 1: bien = v + 1
		print("RECETA %s #%d %s: movimientos %s · caídas %s · suelos %s · y0 %.2f mín %.2f máx %.2f · vel máx %.1f · estados %s · acaba %s en %s%s" % [
			n, v + 1, "BIEN" if ok else "MAL", str(cuando), str(caidas), str(suelos), y0, st.ymin, st.ymax, st.vmax, str(st.est),
			S.keys()[pl.state], str(pl.global_position.snappedf(0.01)), (" · visto " + str(r.visto)) if r.has("visto") else ""])
		if v == 0:
			print("   dónde: ", st.donde.values())
			print("   sitio libre [izq, der, detrás, delante, arriba] salida ", hueco(pos, dir), " · final ", hueco(pl.global_position, dir))
			for k: int in st.donde:
				var q: Vector3 = st.donde[k][1]
				print("     en «%s» (f%d) %s: %s" % [st.donde[k][0], k, str(q), str(hueco(q, dir))])
	linea = "%-16s barrio «%s» pos %s dir %s auto %s frames %d espera %s → %d/%d" % [n, RecetasBcn.barrio_de(n), str((r0.pos as Vector3).snappedf(0.01)),
		str((r0.dir as Vector3).snappedf(0.001)), str(r0.get("auto", true)), int(r0.frames), str(r0.espera), bien, veces]
	return linea
