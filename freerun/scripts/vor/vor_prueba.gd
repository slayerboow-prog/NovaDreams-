class_name VorPrueba
extends Node
## ZONA DE PRUEBAS · VOR — Cámara de manifestación (Ajustes → DESARROLLO).
## Se abre encima del menú, detiene el juego y al salir lo deja como estaba: no toca historia, progreso ni guardado.
##
## Un dedo o ratón: girar · dos dedos, rueda o −/+: acercar y alejar · ▲ ▼: altura
const VISTAS := [["JUGADOR", 82.0], ["ESCALA", 78.0], ["PANORÁMICA", 44.0], ["ROSTRO", 34.0], ["NÚCLEO", 34.0], ["MANO", 40.0], ["LIBRE", 50.0]]

var game: Node
var cosmos: VorCosmos
var cam: Camera3D
var ui: VorPruebaUI
var vista := 0
var giro := 0.0
var alza := 0.0
var dist := 1.0
var _g := 0.0
var _a := 0.0
var _d := 1.0
var _v := 0.0                            # mezcla entre la vista anterior y la nueva
var _pos0 := Vector3.ZERO
var _mira0 := Vector3.ZERO
var _fov0 := 60.0
var _mira := Vector3.ZERO
var _t := 0.0
var _raiz: SubViewportContainer
var _vp: SubViewport
var _toques := {}
var _capa: CanvasLayer
var _pausado := false

static func abrir(g: Node) -> VorPrueba:
	var p := VorPrueba.new()
	p.game = g
	g.get_tree().root.add_child(p)
	return p

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pausado = get_tree().paused
	get_tree().paused = true
	# mundo propio: ni ve el mapa del juego ni el juego lo ve a él
	_capa = CanvasLayer.new()
	_capa.layer = 90
	add_child(_capa)
	_raiz = SubViewportContainer.new()
	_raiz.stretch = true
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_raiz)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.handle_input_locally = false
	_raiz.add_child(_vp)
	cosmos = VorCosmos.new()
	_vp.add_child(cosmos)
	cam = Camera3D.new()
	cam.near = 0.3
	cam.far = 60000.0
	_vp.add_child(cam)
	cam.current = true
	ui = VorPruebaUI.new()
	ui.prueba = self
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa.add_child(ui)
	get_viewport().disable_3d = true         # el mapa de detrás no se dibuja mientras tanto
	_ajusta()
	get_viewport().size_changed.connect(_ajusta)
	pon_vista(0, true)

## Resolución interna: en el móvil, la mitad de los píxeles de la pantalla (el resto lo pone el escalado).
func _ajusta() -> void:
	var px := get_viewport().get_visible_rect().size * get_viewport().get_final_transform().get_scale()
	_vp.scaling_3d_scale = clampf(sqrt(1.35e6 / maxf(px.x * px.y, 1.0)), 0.5, 1.0) if Settings.is_mobile() else 1.0

func cerrar() -> void:
	get_viewport().disable_3d = false
	get_tree().paused = _pausado
	if OS.has_feature("web") and FileAccess.file_exists("/tmp/vor.pck"):
		DirAccess.remove_absolute("/tmp/vor.pck")          # el fichero bajado ocupa memoria: fuera al salir
	queue_free()

func pon_vista(i: int, ya := false) -> void:
	_pos0 = cam.global_position
	_mira0 = _mira
	_fov0 = cam.fov
	vista = i
	_v = 1.0 if ya else 0.0
	giro = 0.0
	alza = 0.0
	dist = 1.0
	_g = 0.0
	_a = 0.0
	_d = 1.0

func reproduce_aparicion() -> void:
	cosmos.vor.aparece()

func reproduce_gesto() -> void:
	cosmos.vor.manipula()

func _process(dt: float) -> void:
	_t += dt
	var k := 1.0 - exp(-dt * 5.0)
	_g = lerpf(_g, giro, k)
	_a = lerpf(_a, alza, k)
	_d = lerpf(_d, dist, k)
	_v = minf(_v + dt / 2.2, 1.0)
	var v := cosmos.vor
	# ante el jugador, VOR adelanta la mano (salvo mientras se está manifestando)
	v.ofrece_quieto = move_toward(v.ofrece_quieto, 1.0 if vista < 2 and v.t_aparece < 0.0 else 0.0, dt * 0.22)
	cosmos.figura.visible = vista != 0 and _v > 0.3
	var p := _punto()
	var e := _v * _v * (3.0 - 2.0 * _v)
	var pos: Vector3 = _pos0.lerp(p[0], e)
	_mira = _mira0.lerp(p[1], e)
	cam.fov = lerpf(_fov0, float(VISTAS[vista][1]) * _campo(), e)
	cam.global_position = pos
	cam.look_at(_mira)

func _campo() -> float:
	return clampf(_d, 0.45, 1.15) if vista == 0 else 1.0

## [posición, punto al que mira] de la vista elegida, con lo que haya movido la persona.
func _punto() -> Array:
	var v := cosmos.vor
	var resp := Vector3(sin(_t * 0.5) * 0.02, sin(_t * 0.9) * 0.025, 0.0)      # respiración de quien mira
	if vista == 0:
		var o := Vector3(0, 1.72, 0) + resp
		var d := (cosmos.a_mundo(Vector3(0.0, 58.0, 0.0)) - o).normalized()
		d = d.rotated(Vector3.UP, clampf(-_g, -1.3, 1.3))
		d = d.rotated(d.cross(Vector3.UP).normalized(), clampf(_a * 0.02, -0.5, 0.7))
		return [o, o + d * 100.0]
	if vista == 1:                               # detrás de quien mira: la persona es un punto a los pies de VOR
		var q := cosmos.figura.position + Vector3(0, 1.0, 0)
		var gi := -_g * 0.8
		var des := Vector3(sin(gi), 0, cos(gi)) * 38.0 * _d + Vector3(0, -1.2 + maxf(_a, 0.0) * 0.12, 0)
		return [q + des, q + des + (cosmos.a_mundo(Vector3(0, 61, 0)) - q - des).normalized() * 100.0]
	var c: Vector3
	var r: float
	var g0 := 0.0
	var a0 := 0.04
	match vista:
		2: c = Vector3(0, 63, 0); r = 156.0; a0 = -0.03
		3: c = Vector3(0, 98, 0); r = 66.0; g0 = 0.12; a0 = -0.12
		4: c = Vector3(0, 63, 12); r = 46.0; g0 = -0.14; a0 = -0.05
		5: c = cosmos.vor.to_local(v.palma("der")) + Vector3(2, -1, 0); r = 52.0; g0 = -0.45; a0 = 0.20
		_: c = Vector3(0, 60, 0); r = 160.0; g0 = 0.6; a0 = 0.12
	r *= _d
	var a := clampf(a0 + _a * 0.02, -1.2, 1.35)
	var g := g0 + _g * 1.6
	var pos := c + Vector3(sin(g) * cos(a), sin(a), cos(g) * cos(a)) * r
	return [cosmos.a_mundo(pos), cosmos.a_mundo(c)]

func acerca(f: float) -> void:
	dist = clampf(dist * f, 0.35, 2.2)

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		cerrar()
		get_viewport().set_input_as_handled()

## Lo llama la interfaz con lo que no cae en un botón.
func gesto(e: InputEvent) -> void:
	var w := get_viewport().get_visible_rect().size.x
	if e is InputEventScreenTouch:
		if e.pressed: _toques[e.index] = e.position
		else: _toques.erase(e.index)
	elif e is InputEventScreenDrag:
		if _toques.size() >= 2:
			var otro := Vector2.ZERO
			for i in _toques:
				if i != e.index: otro = _toques[i]
			acerca(clampf((e.position - e.relative).distance_to(otro) / maxf(e.position.distance_to(otro), 1.0), 0.8, 1.25))
		else:
			_mueve(e.relative / w)
		_toques[e.index] = e.position
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: acerca(0.92)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: acerca(1.08)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _toques.is_empty():
		_mueve(e.relative / w)

func _mueve(d: Vector2) -> void:
	giro -= d.x * 2.6
	alza = clampf(alza + d.y * 90.0, -70.0, 70.0)
