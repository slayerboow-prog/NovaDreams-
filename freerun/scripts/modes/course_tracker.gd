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
	if active < 0:
		for i in courses.size():
			var c: Dictionary = courses[i]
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
			game.ui.popup("Tramo %d/%d  ·  %s" % [next_gate, gates.size() + 1, _fmt(time)], Color(0.75, 0.6, 1.0))
	var fl := _local(c, c.finish)
	if l.z <= fl.z and next_gate >= gates.size():
		_finish()

func _start(i: int) -> void:
	active = i
	time = 0.0
	next_gate = 0
	moves_in_run = 0
	var c: Dictionary = courses[i]
	game.ui.popup("%s  ·  %s  ·  %s" % [String(c.name).to_upper(), Courses.KIND_NAMES[c.kind], Courses.DIFF_NAMES[c.diff]], Color(0.8, 0.6, 1.0))

func _finish() -> void:
	var c: Dictionary = courses[active]
	var key := "course_" + String(c.id)
	var best = SaveData.get_record(key, null)
	var rec := SaveData.submit_record(key, time, false)
	last_result = {"id": c.id, "time": time, "moves": moves_in_run, "record": rec, "kind": c.kind}
	course_finished.emit(last_result)
	if rec:
		game.ui.popup("¡RÉCORD!  %s  ·  %s  ·  %d movimientos" % [c.name, _fmt(time), moves_in_run], Color(1, 0.85, 0.2))
	else:
		game.ui.popup("META  %s  ·  %s  (récord %s)  ·  %d movimientos" % [c.name, _fmt(time), _fmt(float(best)), moves_in_run], Color(0.7, 0.9, 1))
	active = -1

func _cancel() -> void:
	active = -1

func on_respawn() -> void:
	active = -1

static func _fmt(t: float) -> String:
	return "%02d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]
