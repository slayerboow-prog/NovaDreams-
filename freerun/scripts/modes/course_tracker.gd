class_name CourseTracker
extends Node
## Cronómetro de los recorridos de parkour en el modo libre: al cruzar el arco de salida
## corriendo hacia el recorrido empieza; cada franja morada es un tramo; el arco final es la meta
## (tiempo, récord personal y movimientos encadenados). Salirse del carril o reaparecer lo anula.

var game: Node
var courses: Array = []
var active := -1
var time := 0.0
var next_gate := 0
var moves_in_run := 0
var last_result := {}                  # último recorrido terminado (para las pruebas y la interfaz)
## Circuitos por tramos (Urban Playground…): varios tramos rectos encadenados con giros entre
## ellos. El cronómetro sigue al pasar del final de un tramo a la salida del siguiente.
var transfer := -1                     # índice del tramo siguiente mientras se dobla la esquina
var gates_done := 0                    # tramos (franjas) superados en tramos anteriores del circuito
var first := -1                        # primer tramo del circuito en curso (para reiniciar)
var last_started := -1                 # salida del último recorrido empezado (REINICIAR)
var last_started_t := 0.0
var score0 := 0                        # puntuación del combo al salir (puntos de acrobacias)

signal course_finished(result: Dictionary)

func setup(g: Node) -> void:
	game = g
	courses = g.level_info.get("courses", [])
	g.player.move_performed.connect(func(_n, _q, _i): if active >= 0: moves_in_run += 1)

func _local(c: Dictionary, p: Vector3) -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(float(c.yaw))).inverse() * (p - c.start)

func _physics_process(dt: float) -> void:
	if game == null or game.in_menu or game.player == null:
		active = -1
		return
	if game.mode != null and game.mode.id != "freerun":
		active = -1
		return
	var p: Vector3 = game.player.global_position
	if transfer >= 0:
		_tick_transfer(dt, p)
		return
	if active < 0:
		for i in courses.size():
			var c: Dictionary = courses[i]
			if int(c.get("leg", 0)) > 0:
				continue                  # a un tramo intermedio solo se llega desde el anterior
			var l := _local(c, p)
			var along: float = game.player.velocity.dot(c.dir)
			if absf(l.x) < c.width * 0.5 + 0.5 and l.z < 0.0 and l.z > -1.2 and absf(l.y) < 1.5 and along > 1.0:
				_start(i)
				break
		return
	var c: Dictionary = courses[active]
	time += dt
	var l := _local(c, p)
	if absf(l.x) > c.width * 0.5 + 8.0 or l.z > 6.0 or l.z < -float(c.length) - 12.0 or time > 300.0 or l.y < -4.0:
		_cancel()
		return
	var gates: Array = c.gates
	if next_gate < gates.size():
		var gl := _local(c, gates[next_gate])
		if l.z <= gl.z:
			next_gate += 1
			game.ui.popup("Tramo %d/%d  ·  %s" % [gates_done + next_gate, _total_gates(c) + 1, _fmt(time)], Color(0.75, 0.6, 1.0))
	var fl := _local(c, c.finish)
	if l.z <= fl.z and next_gate >= gates.size():
		var nx := _next_leg(c)
		if nx >= 0:
			gates_done += gates.size() + 1
			transfer = nx
			game.ui.popup("Tramo %d/%d  ·  %s  ·  ¡gira!" % [gates_done, _total_gates(c) + 1, _fmt(time)], Color(0.75, 0.6, 1.0))
		else:
			_finish()

## Entre dos tramos: el reloj sigue y se espera a que el atleta cruce la salida del siguiente
## (doblando la esquina). Si se aleja o tarda demasiado, el circuito se anula.
func _tick_transfer(dt: float, p: Vector3) -> void:
	time += dt
	var c: Dictionary = courses[transfer]
	var l := _local(c, p)
	if absf(l.x) < c.width * 0.5 + 1.5 and l.z <= 0.0 and l.z > -4.0 and absf(l.y) < 3.0:
		active = transfer
		transfer = -1
		next_gate = 0
		return
	if p.distance_to(c.start) > 30.0 or time > 300.0 or l.y < -4.0:
		_cancel()

func _next_leg(c: Dictionary) -> int:
	if not c.has("circuit") or int(c.leg) >= int(c.legs) - 1:
		return -1
	for i in courses.size():
		if courses[i].get("circuit", "") == c.circuit and int(courses[i].leg) == int(c.leg) + 1:
			return i
	return -1

## Franjas de tramo de todo el circuito (o del recorrido suelto)
func _total_gates(c: Dictionary) -> int:
	if not c.has("circuit"):
		return c.gates.size()
	var n := 0
	for k in courses:
		if k.get("circuit", "") == c.circuit:
			n += k.gates.size() + 1
	return n - 1

## Nombre e id que identifican la carrera completa (el circuito, no el tramo)
func _run_id(c: Dictionary) -> String:
	return String(c.get("circuit", c.id))

func _run_name(c: Dictionary) -> String:
	return String(c.get("circuit_name", c.name))

## REINICIAR desde la pausa: vuelve a la salida del último recorrido empezado (en los 3 minutos
## siguientes). Devuelve false si no hay ninguno reciente.
func restart() -> bool:
	if last_started < 0 or Time.get_ticks_msec() / 1000.0 - last_started_t > 180.0:
		return false
	var c: Dictionary = courses[last_started]
	active = -1
	transfer = -1
	game.place_player_at(c.start + Vector3.UP * 0.1 - c.dir * 4.0, c.dir)
	game.ui.popup("Reinicio: %s · corre hacia el arco" % _run_name(c), Color(0.8, 0.6, 1.0))
	return true

func _start(i: int) -> void:
	active = i
	first = i
	transfer = -1
	time = 0.0
	next_gate = 0
	gates_done = 0
	moves_in_run = 0
	last_started = i
	last_started_t = Time.get_ticks_msec() / 1000.0
	score0 = _score_now()
	var c: Dictionary = courses[i]
	game.ui.popup("%s  ·  %s  ·  %s" % [_run_name(c).to_upper(), Courses.KIND_NAMES[c.kind], Courses.DIFF_NAMES[c.diff]], Color(0.8, 0.6, 1.0))

func _score_now() -> int:
	var cb = game.get("combo")
	if cb == null:
		return 0
	return int(cb.total_score) + int(cb.current_value())

func _finish() -> void:
	var c: Dictionary = courses[active]
	var key := "course_" + _run_id(c)
	var best = SaveData.get_record(key, null)
	var rec := SaveData.submit_record(key, time, false)
	# Puntos de acrobacias de la carrera (lo que sumó el combo entre la salida y la meta)
	var pts := maxi(_score_now() - score0, 0)
	var pkey := "course_pts_" + _run_id(c)
	var best_pts := int(SaveData.get_record(pkey, 0))
	if pts > best_pts:
		SaveData.records[pkey] = pts
		SaveData.save()
	last_result = {"id": _run_id(c), "time": time, "moves": moves_in_run, "record": rec, "kind": c.kind, "points": pts}
	course_finished.emit(last_result)
	var pts_txt := "%d pts%s" % [pts, " (¡récord!)" if pts > best_pts and best_pts > 0 else ""]
	if rec:
		game.ui.popup("¡RÉCORD!  %s  ·  %s  ·  %d movimientos  ·  %s" % [_run_name(c), _fmt(time), moves_in_run, pts_txt], Color(1, 0.85, 0.2))
	else:
		game.ui.popup("META  %s  ·  %s  (récord %s)  ·  %d movimientos  ·  %s" % [_run_name(c), _fmt(time), _fmt(float(best)), moves_in_run, pts_txt], Color(0.7, 0.9, 1))
	active = -1

func _cancel() -> void:
	active = -1
	transfer = -1

func on_respawn() -> void:
	active = -1
	transfer = -1

static func _fmt(t: float) -> String:
	return "%02d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]
