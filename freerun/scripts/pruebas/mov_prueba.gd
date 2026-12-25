class_name MovPrueba
extends Node
## ZONA DE PRUEBAS · MOVIMIENTO (Ajustes → DESARROLLO): pista despejada para ver la arrancada y los pivotajes desde varios
## ángulos, con el atleta, los controles y la física de siempre. No da progreso ni toca la historia.
const SITIO := Vector3(0, 420, 0)
const LADO := 180.0
const CAMARAS := [["JUEGO", 0.0, 0.0, 0.0], ["LADO", 90.0, 5.2, 0.25], ["FRENTE", 0.0, 5.4, 0.2], ["DETRÁS", 180.0, 5.4, 0.5], ["TRES CUARTOS", 40.0, 5.4, 0.6], ["ALTA", 125.0, 6.0, 3.6]]
## Demostraciones: [segundos, grados respecto a la calle (null = quieto)]
const DEMOS := {
	"SALIDA": [[0.7, null], [2.2, 0.0], [0.6, null]],
	"DIAGONAL": [[0.7, null], [2.2, 45.0], [0.6, null]],
	"90° IZQ": [[0.7, null], [1.7, 0.0], [1.4, -90.0], [0.6, null]],
	"90° DER": [[0.7, null], [1.7, 0.0], [1.4, 90.0], [0.6, null]],
	"180°": [[0.7, null], [1.7, 0.0], [1.6, 180.0], [0.6, null]],
}

var game: Node
var pista: Node3D
var cam: Camera3D
var ui: MovPruebaUI
var vista := 0
var lenta := false
var demo := ""
var _paso := 0
var _t := 0.0
var _cam_juego: Camera3D
var _centro := Vector3.ZERO
var _rumbo := Vector3(0, 0, -1)
var _modo: RefCounted

static func abrir(g: Node) -> MovPrueba:
	var p := MovPrueba.new()
	p.game = g
	g.get_tree().root.add_child(p)
	return p

static func crea_pista() -> Node3D:
	var n := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(LADO, 2.0, LADO)
	c.shape = b
	c.position.y = -1.0
	n.add_child(c)
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(LADO, LADO)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pista_pruebas.gdshader")
	pl.material = mat
	m.mesh = pl
	n.add_child(m)
	return n

func _ready() -> void:
	game.start_mode("freerun")
	_modo = game.mode
	pista = crea_pista()
	game.add_child(pista)
	pista.global_position = SITIO
	_cam_juego = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.near = 0.05
	cam.fov = 34.0
	add_child(cam)
	var capa := CanvasLayer.new()
	capa.layer = 60
	add_child(capa)
	ui = MovPruebaUI.new()
	ui.prueba = self
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(ui)
	coloca()

func coloca() -> void:
	game.place_player_at(SITIO + Vector3(0, 0.05, 0), _rumbo)
	_centro = SITIO + Vector3(0, 0.95, 0)

func cerrar() -> void:
	_para_demo()
	Engine.time_scale = 1.0
	if _cam_juego and is_instance_valid(_cam_juego):
		_cam_juego.current = true
	pista.queue_free()
	if game.mode == _modo:
		game.show_menu()
	queue_free()

func pon_vista(i: int) -> void:
	vista = posmod(i, CAMARAS.size())
	if vista == 0 and is_instance_valid(_cam_juego):
		_cam_juego.current = true
	else:
		cam.current = true

func pon_lenta(v: bool) -> void:
	lenta = v
	Engine.time_scale = 0.3 if v else 1.0

func haz(que: String) -> void:
	demo = que
	_paso = 0
	_t = 0.0
	coloca()
	game.router.scripted = _manda

func _para_demo() -> void:
	if demo != "":
		demo = ""
		game.router.scripted = Callable()
		game.router.intent.move = Vector2.ZERO
		game.router.intent.sprint = false

## La demostración mueve el joystick por la persona: el movimiento sale del juego, no de una grabación.
func _manda(i, _f) -> void:
	var g: Variant = DEMOS[demo][_paso][1]
	game.player.camera_yaw = 0.0
	i.move = Vector2.ZERO if g == null else Vector2(0, 1).rotated(deg_to_rad(-g))
	i.sprint = g != null

func _physics_process(dt: float) -> void:
	if demo == "" or get_tree().paused:
		return
	_t += dt
	if _t >= DEMOS[demo][_paso][0]:
		_t = 0.0
		_paso += 1
		if _paso >= DEMOS[demo].size():
			_para_demo()

func _process(dt: float) -> void:
	if game.mode != _modo or game.in_menu:            # se ha salido por el menú de pausa
		cerrar()
		return
	var p: Node3D = game.player
	if p.global_position.y < SITIO.y - 4.0 or Vector2(p.global_position.x, p.global_position.z).length() > LADO * 0.5 - 3.0:
		coloca()
	if lenta and Engine.time_scale > 0.31:
		Engine.time_scale = 0.3
	_centro = _centro.lerp(p.global_position + Vector3(0, 0.95, 0), 1.0 - exp(-14.0 * dt))
	if vista > 0:
		var c: Array = CAMARAS[vista]
		var o := (_rumbo * float(c[2])).rotated(Vector3.UP, deg_to_rad(c[1])) + Vector3(0, c[3], 0)
		cam.look_at_from_position(_centro + o, _centro, Vector3.UP)
