class_name TelefonoHolo
extends Control
## EL MENÚ DE LA PARTIDA SALE DEL TELÉFONO DEL PERSONAJE.
## Al abrir MENÚ (o una de sus ventanas) el atleta saca el móvil y lo mira; la cámara pasa a verlo de frente y de la
## pantalla sube un haz de luz que «proyecta» los botones. Al cerrar, lo guarda y la cámara vuelve a su sitio.
## Sólo con el personaje quieto y en el suelo: en plena carrera el menú se abre como siempre, sin teléfono.

const SACA := 0.38                # segundos en sacar o guardar
const AZUL := Color(0.35, 0.85, 1.0)

var game: Node
var a := 0.0                      # 0 guardado … 1 fuera
var con_cuerpo := false
var _cam: Camera3D
var _de: Transform3D
var _fov_de := 60.0
var _at: BoneAttachment3D
var _movil: Node3D
var _pantalla: Node3D
var _t := 0.0
var _lado := 1.0

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## ¿Hay algo del menú de partida abierto?
func quiere() -> bool:
	var ui: Node = game.ui
	if ui == null or ui.touch == null or game.player == null: return false
	if ui.main_menu and ui.main_menu.visible: return false
	if ui.replay_ui and ui.replay_ui.visible: return false
	if ui.touch.visible and ui.touch.menu_open: return true
	if a <= 0.0: return false      # las ventanas sólo lo mantienen fuera si ya lo había sacado
	for w: Variant in [ui.library_panel, ui.athlete_panel, ui.settings_panel, ui.map_screen]:
		if w != null and (w as CanvasItem).visible: return true
	return false

func _quieto() -> bool:
	var p: CharacterBody3D = game.player
	return p.is_on_floor() and Vector2(p.velocity.x, p.velocity.z).length() < 1.2

func _process(dt: float) -> void:
	if game == null: return
	_t += dt
	var q := quiere()
	if q and a <= 0.0 and not con_cuerpo and _quieto(): _saca()
	if con_cuerpo and not get_tree().paused and not _quieto(): q = false      # echa a andar: lo guarda
	a = move_toward(a, 1.0 if (q and con_cuerpo) else 0.0, dt / SACA)
	if con_cuerpo:
		_encuadra()
		if a <= 0.0: _guarda()
	queue_redraw()

func _rig() -> Node:
	return game.camera.rig if game.camera else null

func _saca() -> void:
	var rig := _rig()
	if rig == null or rig.gestos == null or rig.human == null or rig.human.skeleton == null: return
	con_cuerpo = true
	rig.gestos.haz("usar_movil")
	var sk: Skeleton3D = rig.human.skeleton
	if _at == null or not is_instance_valid(_at) or _at.get_parent() != sk:
		_at = BoneAttachment3D.new()
		_at.name = "Telefono"
		_at.bone_name = "hand_r"
		sk.add_child(_at)
		_movil = _haz_movil()
		_at.add_child(_movil)
	_movil.visible = true
	var c: Camera3D = game.camera.cam
	_de = c.global_transform
	_fov_de = c.fov
	if _cam == null or not is_instance_valid(_cam):
		_cam = Camera3D.new()
		_cam.name = "CamaraTelefono"
		_cam.process_mode = Node.PROCESS_MODE_ALWAYS
		game.add_child(_cam)
	_cam.global_transform = _de
	_cam.fov = _fov_de
	_cam.near = c.near
	_cam.far = c.far
	# por el lado que esté libre
	_lado = 1.0
	if _tapado(_meta(1.0).origin) and not _tapado(_meta(-1.0).origin): _lado = -1.0
	_cam.current = true

func _guarda() -> void:
	con_cuerpo = false
	var rig := _rig()
	if rig and rig.gestos: rig.gestos.haz("")
	if _movil and is_instance_valid(_movil): _movil.visible = false
	if _cam and is_instance_valid(_cam) and _cam.current:
		_cam.current = false
		if game.camera and game.camera.cam: game.camera.cam.current = true

## Teléfono de cristal: una lámina translúcida que brilla, con el marco fino (se ve por las dos caras, 7,2 × 15 cm)
func _haz_movil() -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	var marco := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.078, 0.158, 0.006)
	marco.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.62, 0.70)
	m.metallic = 0.9
	m.roughness = 0.25
	marco.material_override = m
	n.add_child(marco)
	for lado: float in [1.0, -1.0]:
		var pan := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.072, 0.152)
		pan.mesh = q
		var mp := StandardMaterial3D.new()
		mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mp.albedo_color = Color(0.45, 0.90, 1.0) if lado > 0.0 else Color(0.16, 0.42, 0.55)
		pan.material_override = mp
		pan.position = Vector3(0, 0, 0.0034 * lado)
		if lado < 0.0: pan.rotation.y = PI
		n.add_child(pan)
		if lado > 0.0: _pantalla = pan
	return n

## El teléfono va en la mano, de pie y con la pantalla hacia los ojos
func _coloca_movil() -> void:
	if _movil == null or not is_instance_valid(_movil) or _at == null: return
	var rig := _rig()
	var sk: Skeleton3D = rig.human.skeleton
	var ojos: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin + Vector3.UP * 0.04
	var mano := _at.global_position + _at.global_transform.basis.y.normalized() * 0.085      # el hueso nace en la muñeca: la palma queda más allá
	var z := (ojos - mano).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	_movil.global_transform = Transform3D(Basis(x, y, z), mano + y * 0.045 + z * 0.040)

func _pecho() -> Vector3:
	return (game.player as Node3D).global_position + Vector3.UP * 1.30

func _tapado(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_pecho(), p)
	q.exclude = [(game.player as CollisionObject3D).get_rid()]
	return not (game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Dónde se pone la cámara: delante y a un lado, con el personaje a la izquierda de la imagen y sitio arriba para el menú
func _meta(lado: float) -> Transform3D:
	var f: Vector3 = game.player.facing
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var pos := _pecho() + f.rotated(Vector3.UP, -0.50 * lado) * 1.75 + Vector3.UP * 0.12
	var tr := Transform3D(Basis.IDENTITY, pos).looking_at(_pecho() + Vector3.UP * 0.10, Vector3.UP)
	tr.origin += tr.basis.x * 0.42 * lado
	return tr

func _encuadra() -> void:
	if _cam == null or not is_instance_valid(_cam): return
	var k := smoothstep(0.0, 1.0, a)
	var m := _meta(_lado)
	if _tapado(m.origin):      # una pared delante: se acerca lo que haga falta
		var q := PhysicsRayQueryParameters3D.create(_pecho(), m.origin)
		q.exclude = [(game.player as CollisionObject3D).get_rid()]
		var h := (game.player as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty(): m.origin = _pecho().lerp(h.position, 0.85)
	# gira alrededor del personaje (no en línea recta, que pasaría por dentro de su cabeza)
	var c := _pecho()
	var d0 := _de.origin - c
	var d1 := m.origin - c
	var a0 := atan2(d0.x, d0.z)
	var a1 := a0 + wrapf(atan2(d1.x, d1.z) - a0, -PI, PI)
	var ang := lerpf(a0, a1, k)
	var rad := lerpf(Vector2(d0.x, d0.z).length(), Vector2(d1.x, d1.z).length(), k)
	var pos := c + Vector3(sin(ang) * rad, lerpf(d0.y, d1.y, k), cos(ang) * rad)
	_cam.global_transform = Transform3D(_de.basis.slerp(m.basis, k), pos)
	_coloca_movil()
	_cam.fov = lerpf(_fov_de, 42.0, k)

## Punto de la pantalla del juego donde está la pantalla del teléfono
func foco() -> Vector2:
	if _cam == null or _pantalla == null or not is_instance_valid(_pantalla): return size * Vector2(0.3, 0.7)
	return _cam.unproject_position(_movil.global_position + _movil.global_transform.basis.y * 0.077)      # el borde de arriba

func _draw() -> void:
	if a <= 0.02 or not con_cuerpo or _cam == null: return
	var ui: Node = game.ui
	var k := smoothstep(0.35, 1.0, a) * (0.90 + 0.10 * sin(_t * 23.0) * sin(_t * 7.3))
	var f := foco()
	# a dónde proyecta: la fila de botones del menú
	var r := Rect2(size.x * 0.25, size.y * 0.10, size.x * 0.5, size.y * 0.12)
	if ui.touch.visible and ui.touch.menu_open:
		var p0: Vector2 = ui.touch.menu_toggle_center()
		var p1: Vector2 = ui.touch.menu_button_center(ui.touch.MENU_BTNS.size() - 1)
		var rr: float = ui.touch.MENU_R * 1.5 * size.y / 720.0
		r = Rect2(Vector2(minf(p0.x, p1.x) - rr, p0.y - rr), Vector2(absf(p1.x - p0.x) + 2.0 * rr, 2.0 * rr))
	var abajo := r.position.y + r.size.y
	var c0 := Color(AZUL, 0.42 * k)
	var c1 := Color(AZUL, 0.05 * k)
	var w := 11.0 * size.y / 720.0
	draw_polygon(PackedVector2Array([f + Vector2(-w, 0), f + Vector2(w, 0), Vector2(r.end.x, abajo), Vector2(r.position.x, abajo)]),
		PackedColorArray([c0, c0, c1, c1]))
	for i in 14:      # rayas del holograma, subiendo
		var u := fmod(float(i) / 14.0 + _t * 0.22, 1.0)
		var y := lerpf(f.y, abajo, u)
		var xa := lerpf(f.x - w, r.position.x, u)
		var xb := lerpf(f.x + w, r.end.x, u)
		draw_line(Vector2(xa, y), Vector2(xb, y), Color(AZUL, 0.20 * k * (1.0 - u)), 1.5)
	draw_rect(r.grow(2.0), Color(AZUL, 0.10 * k))
	draw_rect(r.grow(2.0), Color(AZUL, 0.55 * k), false, 2.0)
