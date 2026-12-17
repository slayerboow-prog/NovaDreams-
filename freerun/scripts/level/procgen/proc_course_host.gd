class_name ProcCourseHost
extends RefCounted
## Construye en marcha un circuito generado (ProceduralCourseGenerator) sobre el mar abierto del
## este de la isla (sin edificios, rocas ni carreteras: x 195-260) y lo registra como un
## recorrido más: cronómetro y tramos (CourseTracker), espuma y escaleras del jugador, y el bot de
## pruebas. Al generar otro se quita el anterior. Reutiliza Courses._build_one (mismas piezas).

const ANCHOR := Vector3(226.0, 0.0, 190.0)      # salida; se corre hacia -z (yaw 0)

static var _node: Node3D
static var _info: Dictionary = {}
static var _foam: Array = []
static var _stairs: Array = []

## Genera y construye. Devuelve {ok, def, report, info}.
static func spawn(game: Node, seed_v: int, opts := {}) -> Dictionary:
	var g := ProceduralCourseGenerator.generate(seed_v, opts)
	var def: Dictionary = g.def
	def.anchor = ANCHOR
	clear(game)
	_node = Node3D.new()
	_node.name = "ProcCourse"
	game.add_child(_node)
	var kit := WorldKit.new(_node, "ProcCourseKit")
	var wb := WorldBuilder.new()
	wb.kit = kit
	wb.info = {"foam": []}
	_info = Courses.new()._build_one(wb, def)
	_info.generated = true
	kit.commit()
	Courses.generated = def
	game.level_info.courses.append(_info)
	var pl: PlayerController = game.player
	for f in wb.info.foam:
		pl.foam_zones.append(f)
		_foam.append(f)
	for sr in kit.stair_runs:
		pl.stair_runs.append(sr)
		_stairs.append(sr)
	if game.has_method("_prewarm_shaders"):
		game._prewarm_shaders.call_deferred()
	return {"ok": g.ok, "def": def, "report": g.report, "info": _info}

static func clear(game: Node) -> void:
	if not _info.is_empty():
		var cs: Array = game.level_info.courses
		var i := cs.find(_info)
		if i >= 0:
			cs.remove_at(i)
			var tr: CourseTracker = game.course_tracker
			if tr:
				tr._cancel()
	var pl: PlayerController = game.player
	for f in _foam:
		pl.foam_zones.erase(f)
	for sr in _stairs:
		pl.stair_runs.erase(sr)
	_foam.clear()
	_stairs.clear()
	_info = {}
	Courses.generated = {}
	if is_instance_valid(_node):
		_node.queue_free()
	_node = null

static func current() -> Dictionary:
	return _info
