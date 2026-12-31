class_name TelefonoHolo
extends Control
## EL MENÚ DE LA PARTIDA SALE DEL TELÉFONO DEL PERSONAJE.
## Al abrir MENÚ el atleta saca el móvil con una mano y lo mira; de la pantalla sube un haz que proyecta un panel
## con las opciones. La cámara NO cambia: se puede seguir andando con el móvil fuera. Al correr, saltar o cerrar, lo guarda.

const SACA := 0.30                # segundos en sacar o guardar
const AZUL := Color(0.35, 0.80, 1.0)
const ANDANDO := 4.2              # m/s: por encima de esto ya corre y lo guarda
const FILA := 44.0                # alto de cada opción (px a 720 de alto)
const ANCHO := 220.0
const CABEZA := 40.0
const SALIR := 99

var game: Node
var a := 0.0                      # 0 guardado … 1 fuera
var con_cuerpo := false
var _at: BoneAttachment3D
var _movil: Node3D
var _t := 0.0
var _ancla := Vector2.ZERO        # dónde está el pie del panel (suavizado: no tiembla con el paso)
var _hay_ancla := false
var _zurdo := false
var _fuera_t := 0.0

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## ¿El panel está puesto (los botones del menú son los suyos)?
func activo() -> bool:
	return con_cuerpo and a > 0.5

func _menu() -> bool:
	var ui: Node = game.ui
	if ui == null or ui.touch == null or game.player == null: return false
	if (ui.main_menu and ui.main_menu.visible) or (ui.replay_ui and ui.replay_ui.visible):
		ui.touch.menu_open = false      # al salir de la partida el menú no se queda abierto para la siguiente
		return false
	if game.paused:      # en pausa manda el menú de pausa: el móvil se guarda y el menú queda cerrado
		ui.touch.menu_open = false
		return false
	return ui.touch.visible and ui.touch.menu_open

func _puede() -> bool:
	var p: CharacterBody3D = game.player
	return p.is_on_floor() and p.stun <= 0.0 and Vector2(p.velocity.x, p.velocity.z).length() < ANDANDO

func _process(dt: float) -> void:
	if game == null: return
	_t += dt
	var q := _menu()
	if q and not con_cuerpo and _puede(): _saca()
	_fuera_t = 0.0 if (not con_cuerpo or _puede() or get_tree().paused) else _fuera_t + dt
	if con_cuerpo and q and _fuera_t > 0.22:      # echa a correr o salta (no un bordillo de un instante): lo guarda y cierra el menú
		game.ui.touch.menu_open = false
		q = false
	a = move_toward(a, 1.0 if (q and con_cuerpo) else 0.0, dt / SACA)
	if con_cuerpo:
		_coloca_movil()
		var f := foco()
		_ancla = f if not _hay_ancla else _ancla.lerp(f, 1.0 - exp(-dt * 12.0))
		_hay_ancla = true
		if a <= 0.0: _guarda()
	queue_redraw()

func _rig() -> Node:
	return game.camera.rig if game.camera else null

func _saca() -> void:
	var rig := _rig()
	if rig == null or rig.gestos == null or rig.human == null or rig.human.skeleton == null: return
	con_cuerpo = true
	_hay_ancla = false
	_zurdo = Settings.left_handed      # el panel va al lado contrario de la palanca: móvil en la mano de ese lado
	rig.gestos.haz("menu_movil_izq" if _zurdo else "menu_movil")
	rig.gestos.aguanta = true
	var sk: Skeleton3D = rig.human.skeleton
	var hueso := "hand_l" if _zurdo else "hand_r"
	if _at == null or not is_instance_valid(_at) or _at.get_parent() != sk or _at.bone_name != hueso:
		if _at and is_instance_valid(_at): _at.queue_free()
		_at = BoneAttachment3D.new()
		_at.name = "Telefono"
		_at.bone_name = hueso
		sk.add_child(_at)
		_movil = _haz_movil()
		_at.add_child(_movil)
	_movil.visible = true

func _guarda() -> void:
	con_cuerpo = false
	var rig := _rig()
	if rig and rig.gestos:
		rig.gestos.haz("")
		rig.gestos.aguanta = false
	if _movil and is_instance_valid(_movil): _movil.visible = false

## Teléfono: marco metálico y pantalla encendida (7,8 × 15,8 cm)
func _haz_movil() -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	var marco := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.078, 0.158, 0.007)
	marco.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.07, 0.09)
	m.metallic = 0.8
	m.roughness = 0.3
	marco.material_override = m
	n.add_child(marco)
	var pan := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.070, 0.148)
	pan.mesh = q
	var mp := StandardMaterial3D.new()
	mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mp.albedo_color = Color(0.40, 0.85, 1.0)
	pan.material_override = mp
	pan.position = Vector3(0, 0, 0.0040)
	n.add_child(pan)
	return n

## El teléfono va en la palma, de pie y con la pantalla hacia los ojos
func _coloca_movil() -> void:
	if _movil == null or not is_instance_valid(_movil) or _at == null or not is_instance_valid(_at): return
	var sk: Skeleton3D = _rig().human.skeleton
	var ojos: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin + Vector3.UP * 0.04
	var mano := _at.global_position + _at.global_transform.basis.y.normalized() * 0.085      # el hueso nace en la muñeca: la palma queda más allá
	var z := (ojos - mano).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x).normalized()
	_movil.global_transform = Transform3D(Basis(x, y, z), mano + y * 0.045 + z * 0.040)

func _k() -> float:
	return size.y / 720.0

## Punto de la pantalla del juego donde está el borde de arriba del teléfono
func foco() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _movil == null or not is_instance_valid(_movil): return size * 0.5
	var p := _movil.global_position + _movil.global_transform.basis.y * 0.079
	if cam.is_position_behind(p): return size * Vector2(0.5, 0.6)
	return cam.unproject_position(p)

func _n() -> int:
	return game.ui.touch.MENU_BTNS.size() + 1      # las opciones y SALIR

## El panel proyectado: encima del teléfono, sin salirse ni pisar los mandos
func panel() -> Rect2:
	var k := _k()
	var alto := (CABEZA + FILA * float(_n()) + 14.0) * k
	var ancho := ANCHO * k
	# al lado del teléfono, hacia fuera (el personaje y su mano quedan a la vista), en el hueco que dejan los mandos
	var x := clampf(_ancla.x + 30.0 * k, size.x * 0.40, size.x * 0.745 - ancho)
	if _zurdo: x = clampf(_ancla.x - 30.0 * k - ancho, size.x * 0.255, size.x * 0.60 - ancho)
	var y := clampf(_ancla.y - alto * 0.55, 66.0 * k, size.y * 0.60 - alto)
	return Rect2(x, y, ancho, alto)

func fila(i: int) -> Rect2:
	var k := _k()
	var r := panel()
	return Rect2(r.position.x + 10.0 * k, r.position.y + (CABEZA + FILA * float(i)) * k + 3.0 * k, r.size.x - 20.0 * k, (FILA - 6.0) * k)

func fila_centro(i: int) -> Vector2:
	return fila(i).get_center()

## Opción bajo el dedo: su índice, SALIR o -1
func fila_en(p: Vector2) -> int:
	if not activo(): return -1
	for i in _n():
		if fila(i).grow(3.0 * _k()).has_point(p):
			return i if i < _n() - 1 else SALIR
	return -1

## ¿El dedo cae en el panel? (para que no mueva la cámara ni otro mando)
func tapa(p: Vector2) -> bool:
	return activo() and panel().has_point(p)

func _draw() -> void:
	if a <= 0.02 or not con_cuerpo: return
	var f := foco()
	var k := _k()
	var al := smoothstep(0.3, 1.0, a) * (0.93 + 0.07 * sin(_t * 23.0) * sin(_t * 7.3))
	var r := panel()
	r = Rect2(r.position + Vector2(0, (1.0 - smoothstep(0.0, 1.0, a)) * 30.0 * k), r.size)
	var font: Font = Neon.heavy()
	# haz del teléfono al costado del panel
	var w := 7.0 * k
	var c0 := Color(AZUL, 0.55 * al)
	var c1 := Color(AZUL, 0.05 * al)
	var bx := r.end.x if _zurdo else r.position.x
	var p0 := Vector2(bx, r.position.y + r.size.y * 0.06)
	var p1 := Vector2(bx, r.end.y - r.size.y * 0.06)
	if absf(f.x - bx) > 4.0 and (f.x > bx) == _zurdo:
		draw_polygon(PackedVector2Array([f + Vector2(0, -w), f + Vector2(0, w), p1, p0]), PackedColorArray([c0, c0, c1, c1]))
		for i in 6:
			var u := fmod(float(i) / 6.0 + _t * 0.40, 1.0)
			draw_line((f + Vector2(0, -w)).lerp(p0, u), (f + Vector2(0, w)).lerp(p1, u), Color(AZUL, 0.32 * al * (1.0 - u)), 1.5)
		draw_circle(f, w * 1.5, Color(0.8, 0.97, 1.0, 0.60 * al))
	# cristal del panel, con las esquinas cortadas
	var e := 16.0 * k
	var pts := PackedVector2Array([r.position + Vector2(e, 0), Vector2(r.end.x - e, r.position.y), Vector2(r.end.x, r.position.y + e), Vector2(r.end.x, r.end.y - e),
		Vector2(r.end.x - e, r.end.y), Vector2(r.position.x + e, r.end.y), Vector2(r.position.x, r.end.y - e), Vector2(r.position.x, r.position.y + e)])
	draw_colored_polygon(pts, Color(0.03, 0.10, 0.22, 0.86 * al))
	var borde := pts.duplicate()
	borde.append(pts[0])
	draw_polyline(borde, Color(AZUL, 0.95 * al), 2.0 * k, true)
	for i in 9:      # líneas de barrido
		var yy := r.position.y + fmod(float(i) * r.size.y / 9.0 + _t * 22.0 * k, r.size.y)
		draw_line(Vector2(r.position.x + 3.0, yy), Vector2(r.end.x - 3.0, yy), Color(AZUL, 0.07 * al), 1.0)
	_texto(font, Vector2(r.get_center().x, r.position.y + 13.0 * k), "PROJECT", 12.0 * k, Color(0.80, 0.93, 1.0, 0.85 * al))
	_texto(font, Vector2(r.get_center().x, r.position.y + 29.0 * k), "FREERUN", 20.0 * k, Color(1, 1, 1, al))
	var tc: Node = game.ui.touch
	var hot := int(tc._flash.get("menu_i", -1)) if tc._flash.has("menu_t") else -1
	for i in _n():
		var b := fila(i)
		b.position.y += r.position.y - panel().position.y
		var ultimo := i == _n() - 1
		var on := i == hot
		draw_rect(b, Color(AZUL, 0.55 * al) if on else Color(0.08, 0.22, 0.40, 0.55 * al))
		draw_rect(b, Color(AZUL, (0.95 if on else 0.45) * al), false, 1.5 * k)
		var nom := "CERRAR" if ultimo else String(tc.MENU_BTNS[i][0])
		var ico := "close" if ultimo else String(tc.MENU_BTNS[i][1])
		var ci := Vector2(b.position.x + 24.0 * k, b.get_center().y)
		if ultimo:
			draw_line(ci + Vector2(-7, -7) * k, ci + Vector2(7, 7) * k, Color(1, 1, 1, al), 2.5 * k, true)
			draw_line(ci + Vector2(7, -7) * k, ci + Vector2(-7, 7) * k, Color(1, 1, 1, al), 2.5 * k, true)
		else:
			Neon.trick_icon(self, ico, ci, 11.0 * k, Color(1, 1, 1, al))
		var fs := int(17.0 * k)
		draw_string(font, Vector2(b.position.x + 48.0 * k, b.get_center().y + fs * 0.36), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, al))

func _texto(font: Font, c: Vector2, t: String, fs: float, col: Color) -> void:
	var n := int(fs)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	draw_string(font, c + Vector2(-w * 0.5, n * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col)
