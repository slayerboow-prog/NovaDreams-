class_name TelefonoHolo
extends Control
## EL MENÚ DE LA PARTIDA SALE DEL TELÉFONO DEL PERSONAJE.
## Al abrir MENÚ el atleta saca el móvil con una mano y lo mira; de la pantalla sube un haz que proyecta un panel
## con las opciones. La cámara NO cambia: se puede seguir andando con el móvil fuera. Al correr, saltar o cerrar, lo guarda.

const SACA := 0.34                # segundos en sacar o guardar
const AZUL := Color(0.35, 0.80, 1.0)
const CLARO := Color(0.80, 0.95, 1.0)
const ANDANDO := 4.2              # m/s: por encima de esto todavía corre y no puede sacarlo
const PASO := 0.55                 # con el móvil fuera la palanca a fondo es andar: no se cierra por empujarla de más
const COLS := 4
const TW := 132.0                 # cada opción (px a 720 de alto): 74 px son 44 pt en el iPhone, tamaño de dedo
const TH := 74.0
const GAP := 8.0
const MARGEN := 14.0
const CABEZA := 62.0
const HAZ := 70.0                 # alto mínimo del haz entre el móvil y el panel
const GRANDE := 2.0               # el móvil, mayor que uno real para que se lea a distancia
const SALIR := 99
const ORDEN := ["missions", "map", "athlete", "library", "settings"]

var game: Node
var a := 0.0                      # 0 guardado … 1 fuera
var con_cuerpo := false
var espera := false               # menú pedido corriendo: frena y lo saca (mientras, no se pinta la fila antigua)
var _at: BoneAttachment3D
var _movil: Node3D
var _luz3d: OmniLight3D
var _luz: Control                 # lo que brilla (haz, halo): se suma a la imagen
var _t := 0.0
var _encoge := 1.0
var apps := TelefonoApps.new()      # MÚSICA y MENSAJES: al abrir una, el cristal pasa a ser una pantalla vertical junto al personaje
var _fijo := Rect2()
var _hay_fijo := false
var _sigue := false
var _se_veia := false
var _cabeza := Vector2.ZERO       # la coronilla en la pantalla: el panel queda por encima, sin apoyarse en ella
var _ancla := Vector2.ZERO        # dónde está el borde de arriba del móvil (suavizado: no tiembla con el paso)
var _hay_ancla := false
var _zurdo := false
var _fuera_t := 0.0
var _espera_t := 0.0
var _ops: Array[int] = []
var _sitio_antes: Variant = null

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_luz = Control.new()
	_luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_luz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_luz.material = m
	_luz.draw.connect(_pinta_luz)
	add_child(_luz)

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
	if not ui.touch.visible:      # cinemática, duelo, creador: sin mandos no hay menú, y no vuelve solo al acabar
		ui.touch.menu_open = false
		return false
	return ui.touch.menu_open

func _puede() -> bool:
	var p: CharacterBody3D = game.player
	return p.is_on_floor() and p.state == PlayerController.State.GROUND and p.stun <= 0.0 and Vector2(p.velocity.x, p.velocity.z).length() < ANDANDO

func _process(dt: float) -> void:
	if game == null: return
	_t += dt
	apps.avanza(dt)
	apps.suena = game.musica.sonando() if game.musica else ""
	var q := _menu()
	var hay := _rig() != null and _rig().gestos != null
	if q and not con_cuerpo:
		if _puede(): _saca()
		_espera_t += dt
		if hay and not con_cuerpo and _espera_t >= 1.0:      # no ha podido sacarlo (va lanzado o por el aire): el menú se cierra, no queda a medias
			game.ui.touch.menu_open = false
			q = false
	else:
		_espera_t = 0.0
	espera = q and not con_cuerpo and hay
	if game.player: game.player.tope_palanca = PASO if (q and (con_cuerpo or espera)) else 1.0
	var pl: CharacterBody3D = game.player
	var bien: bool = pl.is_on_floor() and pl.state == PlayerController.State.GROUND
	_fuera_t = 0.0 if (not con_cuerpo or bien or get_tree().paused) else (1.0 if pl.velocity.y > 1.5 else _fuera_t + dt)      # un salto lo guarda al instante
	if con_cuerpo and q and _fuera_t > 0.22:      # salta o se cae (no un bordillo de un instante): lo guarda y cierra el menú
		game.ui.touch.menu_open = false
		q = false
	a = move_toward(a, 1.0 if (q and con_cuerpo) else 0.0, dt / SACA)
	if con_cuerpo:
		_coloca_movil()
		var f := foco()
		var c := _coronilla()
		_cabeza = c if not _hay_ancla else _cabeza.lerp(c, 1.0 - exp(-dt * 12.0))
		_ancla = f if not _hay_ancla else _ancla.lerp(f, 1.0 - exp(-dt * 12.0))
		_hay_ancla = true
		var e := _abre()
		if _luz3d: _luz3d.light_energy = 0.45 * e
		if not _hay_fijo:
			_encoge = clampf((minf(_ancla.y - HAZ * _base(), _cabeza.y - 14.0 * _base()) - 14.0 * _base()) / (_alto() * _base()), 0.9, 1.0)      # con la cabeza alta en pantalla mengua un poco; menos no, que deja de caber el dedo
			if a >= 1.0:
				_fijo = _quiere()
				_hay_fijo = true
				_sigue = false
		else:
			var d := _quiere()
			if absf(d.position.x - _fijo.position.x) > 70.0 * _k() or absf(d.position.y - _fijo.position.y) > 40.0 * _k(): _sigue = true      # solo se recoloca si el personaje se ha ido lejos
			if _sigue:
				_fijo.position = _fijo.position.lerp(d.position, 1.0 - exp(-dt * 5.0))
				if _fijo.position.distance_to(d.position) < 2.0: _sigue = false
		if game.minimapa: game.minimapa.modulate.a = 1.0 - e
		if not game.paused and game.ui.hud: game.ui.hud.modulate.a = 1.0 - e      # el marcador se aparta: manda el panel
		var rig := _rig()
		if q and rig and rig.human and rig.human.mirada and _movil: rig.human.mirada.sitio = _movil.global_position      # los ojos, al móvil
		if a <= 0.0: _guarda()
	var v := _visible()
	if v or _se_veia:      # guardado no repinta nada
		queue_redraw()
		_luz.queue_redraw()
	_se_veia = v

func _rig() -> Node:
	return game.camera.rig if game.camera else null

func _saca() -> void:
	var rig := _rig()
	if rig == null or rig.gestos == null or rig.human == null or rig.human.skeleton == null: return
	con_cuerpo = true
	_hay_ancla = false
	_hay_fijo = false
	_sitio_antes = rig.human.mirada.sitio if rig.human.mirada else null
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
	apps.inicio()
	var rig := _rig()
	if rig and rig.gestos and String(rig.gestos.fijo[0] + rig.gestos.fijo[1]) == "g_movil_lado":      # si una escena ya ha puesto su gesto, no se lo quita
		rig.gestos.haz("")
		if rig.human and rig.human.mirada: rig.human.mirada.sitio = _sitio_antes
	if rig and rig.gestos: rig.gestos.aguanta = false
	if game.minimapa: game.minimapa.modulate.a = 1.0
	if not game.paused and game.ui and game.ui.hud: game.ui.hud.modulate.a = 1.0
	if _movil and is_instance_valid(_movil): _movil.visible = false

## Teléfono: marco oscuro con el canto encendido, pantalla que alumbra y un emblema detrás (es lo que ve la cámara)
func _haz_movil() -> Node3D:
	var n := Node3D.new()
	n.top_level = true
	var marco := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.078, 0.158, 0.008) * GRANDE
	marco.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.06, 0.08)
	m.metallic = 0.8
	m.roughness = 0.3
	marco.material_override = m
	n.add_child(marco)
	var luz := StandardMaterial3D.new()
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.albedo_color = Color(0.28, 0.72, 1.0)
	var canto := MeshInstance3D.new()
	var bc := BoxMesh.new()
	bc.size = Vector3(0.0790, 0.1590, 0.0016) * GRANDE
	canto.mesh = bc
	canto.material_override = luz
	n.add_child(canto)
	var pan := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.061, 0.136) * GRANDE
	pan.mesh = q
	var fondo := StandardMaterial3D.new()      # la pantalla: azul hondo, con un anillo claro, para que se distinga del marco
	fondo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fondo.albedo_color = Color(0.04, 0.22, 0.52)
	pan.material_override = fondo
	var aro := MeshInstance3D.new()
	var to := TorusMesh.new()
	to.inner_radius = 0.017 * GRANDE
	to.outer_radius = 0.022 * GRANDE
	aro.mesh = to
	aro.rotation.x = PI * 0.5
	aro.scale = Vector3(1, 0.05, 1)
	aro.material_override = luz
	aro.position = Vector3(0, 0, 0.0050 * GRANDE)
	n.add_child(aro)
	pan.position = Vector3(0, 0, 0.0045 * GRANDE)
	n.add_child(pan)
	var emb := MeshInstance3D.new()
	var d := SphereMesh.new()
	d.radius = 0.017 * GRANDE
	d.height = 0.034 * GRANDE
	emb.mesh = d
	emb.scale = Vector3(1, 1, 0.05)
	emb.material_override = luz
	emb.position = Vector3(0, 0.018 * GRANDE, -0.0042 * GRANDE)
	n.add_child(emb)
	_luz3d = OmniLight3D.new()      # la pantalla alumbra la mano, el pecho y la cara
	_luz3d.light_color = AZUL
	_luz3d.omni_range = 0.75
	_luz3d.light_energy = 0.0
	_luz3d.shadow_enabled = false
	_luz3d.position = Vector3(0, 0.0, 0.05)
	n.add_child(_luz3d)
	return n

## El teléfono va tumbado en la palma, con la pantalla hacia arriba y hacia la cara: la cámara, que va detrás y más alta, la ve encendida
func _coloca_movil() -> void:
	if _movil == null or not is_instance_valid(_movil) or _at == null or not is_instance_valid(_at): return
	var sk: Skeleton3D = _rig().human.skeleton
	var ojos: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin + Vector3.UP * 0.04
	var mano := _at.global_position + _at.global_transform.basis.y.normalized() * 0.085      # el hueso nace en la muñeca: la palma queda más allá
	var a_ojos := (ojos - mano).normalized()
	var z := (a_ojos * 0.55 + Vector3.UP).normalized()
	var x := Vector3.UP.cross(a_ojos).normalized()
	var y := z.cross(x).normalized()
	_movil.global_transform = Transform3D(Basis(x, y, z), mano + y * 0.06 + z * 0.035)

## La coronilla del personaje en la pantalla
func _coronilla() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var rig := _rig()
	if cam == null or rig == null or rig.human == null or rig.human.skeleton == null: return Vector2(size.x * 0.5, size.y)
	var sk: Skeleton3D = rig.human.skeleton
	var p: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin + Vector3.UP * 0.15
	if cam.is_position_behind(p): return Vector2(size.x * 0.5, size.y)
	return cam.unproject_position(p)

func _base() -> float:
	return clampf(minf(size.y / 720.0, size.x / 1280.0), 0.6, 2.0)      # la misma base que los mandos

func _alto() -> float:
	var filas := ceili(float(_n()) / float(COLS))
	return CABEZA + TH * float(filas) + GAP * float(filas - 1) + MARGEN

func _k() -> float:
	return _base() * _encoge

## Punto de la pantalla del juego donde está la pantalla del teléfono: de ahí sale el haz
func foco() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _movil == null or not is_instance_valid(_movil): return size * 0.5
	var p := _movil.global_position
	if cam.is_position_behind(p): return size * Vector2(0.5, 0.6)
	return cam.unproject_position(p)

func _n() -> int:
	if _ops.is_empty():      # las opciones del menú, en el orden del panel (PARKOUR no: en este modo de control no hace nada)
		for ac: String in ORDEN:
			for i in game.ui.touch.MENU_BTNS.size():
				if String(game.ui.touch.MENU_BTNS[i][2]) == ac: _ops.append(i)
	return _ops.size() + 3      # las opciones, MÚSICA, MENSAJES y CERRAR

func _abre() -> float:
	var u := smoothstep(0.15, 1.0, a)
	return 1.0 - (1.0 - u) * (1.0 - u)

## Dónde querría estar el panel: ENCIMA del teléfono y por encima de la cabeza, sin pisar los mandos ni los botones de arriba
func _quiere() -> Rect2:
	if apps.app != "": return _quiere_app()
	var k := _k()
	var filas := ceili(float(_n()) / float(COLS))
	var ancho := (TW * float(COLS) + GAP * float(COLS - 1) + MARGEN * 2.0) * k
	var alto := (CABEZA + TH * float(filas) + GAP * float(filas - 1) + MARGEN) * k
	var lo := size.x * (0.295 if _zurdo else 0.08)      # con aire hasta los botones de arriba
	var x := clampf(_ancla.x + (-90.0 if _zurdo else 90.0) * k - ancho * 0.5, lo, maxf(lo, size.x * (0.92 if _zurdo else 0.705) - ancho))
	var pie := minf(_ancla.y - HAZ * k, _cabeza.y - 14.0 * k)
	return Rect2(x, maxf(14.0 * k, pie - alto), ancho, alto)

## Con una aplicación abierta el cristal es una pantalla vertical, al lado libre del personaje y por encima del móvil
func _quiere_app() -> Rect2:
	var k := _base()
	var x0 := size.x * 0.290 if _zurdo else maxf(_cabeza.x + 46.0 * k, _ancla.x + 34.0 * k)      # al lado del móvil, sin taparlo
	var x1 := minf(_cabeza.x - 46.0 * k, _ancla.x - 34.0 * k) if _zurdo else size.x * 0.710
	var techo := 12.0 * k
	var pie := clampf(_ancla.y + 52.0 * k, 340.0 * k, size.y * 0.60)
	var ancho := minf(x1 - x0, 340.0 * k)
	if ancho < 290.0 * k:      # no cabe entre el móvil y los botones de arriba: baja por debajo de ellos y gana el ancho que falta
		techo = 98.0 * k
		ancho = 340.0 * k
		if _zurdo: x0 = maxf(x1 - ancho, 112.0 * k)
		else: x1 = minf(x0 + ancho, size.x - 112.0 * k)
		ancho = x1 - x0
	var alto := minf(pie - techo, (TelefonoApps.CAB + 16.0 + apps.alto_cuerpo()) * k)
	return Rect2((x1 - ancho) if _zurdo else x0, pie - alto, ancho, alto)

## El panel: una vez abierto se queda quieto en la pantalla (se toca con el dedo); solo el haz sigue al móvil
func panel() -> Rect2:
	return _fijo if _hay_fijo else _quiere()

## Al salir, el panel crece desde la pantalla del móvil
func _xf() -> Transform2D:
	var esc := lerpf(0.2, 1.0, _abre())
	return Transform2D(Vector2(esc, 0.0), Vector2(0.0, esc), _ancla * (1.0 - esc))

## Hueco de la opción i en el panel
func fila(i: int) -> Rect2:
	var k := _k()
	var r := panel()
	return Rect2(r.position + Vector2(MARGEN + float((COLS - 1 - i % COLS) if _zurdo else (i % COLS)) * (TW + GAP), CABEZA + float(i / COLS) * (TH + GAP)) * k, Vector2(TW, TH) * k)

## Dónde tocar la opción i, ya en la pantalla
func fila_centro(i: int) -> Vector2:
	return _xf() * fila(i).get_center()

## Opción bajo el dedo: su índice en el menú, SALIR o -1
func fila_en(p: Vector2) -> int:
	if not activo() or apps.app != "": return -1
	var q := _xf().affine_inverse() * p
	for i in _n():
		if fila(i).grow(GAP * 0.5 * _k()).has_point(q):      # casillas contiguas: no hay franja que se trague el dedo
			return _ops[i] if i < _ops.size() else (SALIR if i == _n() - 1 else -1)
	return -1

## Toque en el cristal que no es una opción del menú: las aplicaciones (abrir una desde el inicio, o lo que haya dentro)
func toque(p: Vector2) -> void:
	if not activo(): return
	var q := _xf().affine_inverse() * p
	var antes := apps.app
	if apps.app == "":
		for i in [_ops.size(), _ops.size() + 1]:
			if fila(i).grow(GAP * 0.5 * _k()).has_point(q):
				apps.abre("musica" if i == _ops.size() else "mensajes")
	else:
		apps.toque(q)
	if apps.aviso != "":
		game.ui.popup(apps.aviso, Encargos.ORO, 2.4)
		apps.aviso = ""
	if apps.cerrar:
		apps.cerrar = false
		game.ui.touch.menu_open = false
		return
	if antes != apps.app:      # cambia de pantalla: el cristal se ajusta a lo que enseña
		_hay_fijo = false
		_encoge = 1.0

## ¿El dedo cae en el panel? (para que no mueva la cámara ni otro mando)
func tapa(p: Vector2) -> bool:
	return activo() and game.ui.touch.menu_open and panel().grow(4.0 * _k()).has_point(_xf().affine_inverse() * p)

## Contorno de un cristal con dos esquinas cortadas grandes (arriba derecha, abajo izquierda) y dos pequeñas
func _cristal(r: Rect2, g: float, c: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - g, r.position.y), Vector2(r.end.x, r.position.y + g), Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + g, r.end.y), Vector2(r.position.x, r.end.y - g), Vector2(r.position.x, r.position.y + c)])

func _visible() -> bool:
	return a > 0.02 and con_cuerpo

func _draw() -> void:
	if not _visible(): return
	var k := _k()
	var al := smoothstep(0.2, 1.0, a) * (0.95 + 0.05 * sin(_t * 23.0) * sin(_t * 7.3))
	var r := panel()
	var font: Font = Neon.heavy()
	var xf := _xf()
	var tinta := Color(0.01, 0.04, 0.10, 0.75 * al)      # el cristal deja ver el mundo: la letra lleva su sombra para leerse sobre cualquier fondo
	var gr := int(3.0 * k)
	draw_set_transform_matrix(xf)
	var pts := _cristal(r, 24.0 * k, 8.0 * k)
	var cols := PackedColorArray()
	for p in pts:
		var u := (p.y - r.position.y) / r.size.y
		cols.append(Color(0.015, 0.07, 0.19, 0.52 * al).lerp(Color(0.05, 0.24, 0.50, 0.27 * al), u))      # holograma: más denso arriba, más luz abajo
	var tras := PackedVector2Array()      # el canto: una segunda lámina detrás, es un cristal con grosor
	for p in pts: tras.append(p + Vector2(7.0, 6.0) * k)
	draw_colored_polygon(tras, Color(0.03, 0.16, 0.38, 0.16 * al))
	tras.append(tras[0])
	draw_polyline(tras, Color(AZUL, 0.55 * al), 1.4 * k, true)
	for e in [1, 2, 3, 4, 5]: draw_line(pts[e], tras[e], Color(AZUL, 0.45 * al), 1.2 * k, true)
	draw_polygon(pts, cols)
	# canto del cristal y reflejo: es una lámina con grosor, no un cartel
	draw_polygon(PackedVector2Array([r.position + Vector2(r.size.x * 0.10, 2.0 * k), r.position + Vector2(r.size.x * 0.30, 2.0 * k), r.position + Vector2(r.size.x * 0.12, r.size.y - 2.0 * k), r.position + Vector2(8.0 * k, r.size.y - 2.0 * k), r.position + Vector2(8.0 * k, r.size.y * 0.55)]),
		PackedColorArray([Color(1, 1, 1, 0.10 * al), Color(1, 1, 1, 0.03 * al), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.05 * al)]))
	draw_rect(Rect2(r.position + Vector2(10.0, 4.0) * k, Vector2(r.size.x - 34.0 * k, ((CABEZA if apps.app == "" else TelefonoApps.CAB) - 12.0) * k)), Color(0.01, 0.05, 0.14, 0.50 * al))      # más tinta tras el nombre
	# trama fina: la imagen está hecha de líneas, como una proyección
	var paso := 4.0 * k
	var nl := int(r.size.y / paso)
	for i in nl:
		var yy := r.position.y + (float(i) + 0.5) * paso
		draw_line(Vector2(r.position.x + 6.0 * k, yy), Vector2(r.end.x - 6.0 * k, yy), Color(AZUL, 0.065 * al), 1.0)
	# barrido: una franja de luz que baja despacio por el cristal
	var yb := r.position.y + fposmod(_t * 0.22, 1.25) * r.size.y
	var hb := 46.0 * k
	var y0 := clampf(yb - hb, r.position.y + 3.0 * k, r.end.y - 3.0 * k)
	var y1 := clampf(yb, r.position.y + 3.0 * k, r.end.y - 3.0 * k)
	if y1 - y0 > 1.0:
		draw_polygon(PackedVector2Array([Vector2(r.position.x + 5.0 * k, y0), Vector2(r.end.x - 5.0 * k, y0), Vector2(r.end.x - 5.0 * k, y1), Vector2(r.position.x + 5.0 * k, y1)]),
			PackedColorArray([Color(CLARO, 0.0), Color(CLARO, 0.0), Color(CLARO, 0.085 * al), Color(CLARO, 0.085 * al)]))
		draw_line(Vector2(r.position.x + 5.0 * k, y1), Vector2(r.end.x - 5.0 * k, y1), Color(CLARO, 0.20 * al), 1.2 * k, true)
	# marcas técnicas en el canto izquierdo y nudos de luz en los vértices
	for i in 7:
		var ym := r.position.y + r.size.y * (0.16 + 0.11 * float(i))
		if ym > r.end.y - 30.0 * k: break
		draw_line(Vector2(r.position.x + 3.0 * k, ym), Vector2(r.position.x + (9.0 if i % 3 == 0 else 6.0) * k, ym), Color(CLARO, 0.55 * al), 1.2 * k, true)
	var borde := pts.duplicate()
	borde.append(pts[0])
	draw_polyline(borde, Color(AZUL, 0.22 * al), 7.0 * k, true)      # resplandor del borde
	var dentro := _cristal(r.grow(-5.0 * k), 22.0 * k, 6.0 * k)
	dentro.append(dentro[0])
	draw_polyline(dentro, Color(AZUL, 0.28 * al), 1.0 * k, true)      # segundo filo, por dentro
	draw_polyline(borde, Color(AZUL, 0.95 * al), 2.4 * k, true)
	draw_polyline(PackedVector2Array([pts[7], pts[0], pts[1], pts[2]]), Color(CLARO, 0.75 * al), 1.3 * k, true)      # el filo de arriba pilla la luz
	for e in [1, 2, 5, 6]:
		draw_circle(pts[e], 3.2 * k, Color(CLARO, 0.95 * al))
		draw_circle(pts[e], 6.5 * k, Color(AZUL, 0.22 * al))
	_estado(r, k, al, font)
	if apps.app == "":
		_pinta_inicio(k, al, r, font, xf, tinta, gr)
	else:
		apps.pinta(self, r, _base(), al, _t)
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Lo que tiene cualquier móvil arriba: la hora, la cobertura y la batería (en el inicio; las aplicaciones tienen su cabecera)
func _estado(r: Rect2, k: float, al: float, font: Font) -> void:
	if apps.app != "": return
	var h := Time.get_time_dict_from_system()
	var hora := "%02d:%02d" % [int(h.hour), int(h.minute)]
	var fs := int(20.0 * k)
	var col := Color(CLARO, 0.95 * al)
	var y := r.position.y + 36.0 * k
	draw_string_outline(font, Vector2(r.position.x + 22.0 * k, y), hora, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(3.0 * k), Color(0.01, 0.04, 0.10, 0.75 * al))
	draw_string(font, Vector2(r.position.x + 22.0 * k, y), hora, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var x := r.end.x - 112.0 * k
	for i in 4:      # cobertura
		var hb := (5.0 + 3.5 * float(i)) * k
		draw_rect(Rect2(x + float(i) * 7.5 * k, y - hb, 5.0 * k, hb), col)
	var bx := Rect2(x + 40.0 * k, y - 15.0 * k, 32.0 * k, 15.0 * k)      # batería
	draw_rect(bx, col, false, 2.0 * k)
	draw_rect(Rect2(bx.end.x + 1.5 * k, bx.position.y + 4.5 * k, 3.0 * k, 6.0 * k), col)
	draw_rect(Rect2(bx.position + Vector2(3.5, 3.5) * k, Vector2(19.0, 8.0) * k), col)

## La pantalla de inicio: el nombre del juego y las opciones
func _pinta_inicio(k: float, al: float, r: Rect2, font: Font, xf: Transform2D, tinta: Color, gr: int) -> void:
	# cabecera: el nombre grande, en cursiva y centrado, con el corredor pegado
	var f1 := int(17.0 * k)
	var f2 := int(34.0 * k)
	var w2 := font.get_string_size("FREERUN", HORIZONTAL_ALIGNMENT_LEFT, -1, f2).x
	var x0 := r.get_center().x - (w2 + 54.0 * k) * 0.5
	var yb := r.position.y + 48.0 * k
	draw_set_transform_matrix(xf * Transform2D(Vector2(1.0, 0.0), Vector2(-0.20, 1.0), Vector2(0.20 * yb, 0.0)))
	draw_string_outline(font, Vector2(x0 + 2.0 * k, yb - 28.0 * k), "PROJECT", HORIZONTAL_ALIGNMENT_LEFT, -1, f1, gr, tinta)
	draw_string(font, Vector2(x0 + 2.0 * k, yb - 28.0 * k), "PROJECT", HORIZONTAL_ALIGNMENT_LEFT, -1, f1, Color(CLARO, 0.92 * al))
	draw_string_outline(font, Vector2(x0, yb), "FREERUN", HORIZONTAL_ALIGNMENT_LEFT, -1, f2, gr, tinta)
	draw_string(font, Vector2(x0, yb), "FREERUN", HORIZONTAL_ALIGNMENT_LEFT, -1, f2, Color(1, 1, 1, al))
	draw_set_transform_matrix(xf)
	Neon.trick_icon(self, "run", Vector2(x0 + w2 + 30.0 * k, yb - 15.0 * k), 27.0 * k, Color(CLARO, al))
	var ys := r.position.y + (CABEZA - 9.0) * k
	draw_polyline_colors(PackedVector2Array([Vector2(r.position.x + MARGEN * k, ys), Vector2(r.get_center().x, ys), Vector2(r.end.x - MARGEN * k, ys)]),
		PackedColorArray([Color(AZUL, 0.0), Color(CLARO, 0.9 * al), Color(AZUL, 0.0)]), 1.6 * k, true)
	var tc: Node = game.ui.touch
	var hot := int(tc._flash.get("menu_i", -1)) if tc._flash.has("menu_t") else -1
	var fs := int(20.0 * k)
	for i in _n():
		var b := fila(i)
		var ultimo := i == _n() - 1
		var propia := i - _ops.size() if (i >= _ops.size() and not ultimo) else -1      # 0 MÚSICA, 1 MENSAJES
		var on := not ultimo and propia < 0 and _ops[i] == hot
		var prim := i == 0
		var caja := _cristal(b, 11.0 * k, 4.0 * k)
		draw_colored_polygon(caja, Color(0.45, 0.85, 1.0, 0.70 * al) if on else (Color(0.10, 0.55, 0.95, 0.52 * al) if prim else Color(0.04, 0.15, 0.32, 0.40 * al)))
		var cb := caja.duplicate()
		cb.append(caja[0])
		draw_polyline(cb, Color(CLARO if (on or prim) else AZUL, (1.0 if (on or prim) else 0.60) * al), (2.2 if prim else 1.5) * k, true)
		var ci := Vector2(b.get_center().x, b.position.y + 27.0 * k)
		var col := Color(1, 1, 1, al)
		if ultimo:
			draw_line(ci + Vector2(-10, -10) * k, ci + Vector2(10, 10) * k, col, 3.0 * k, true)
			draw_line(ci + Vector2(10, -10) * k, ci + Vector2(-10, 10) * k, col, 3.0 * k, true)
		elif propia >= 0:
			TelefonoApps.icono(self, "nota" if propia == 0 else "chat", ci + Vector2(0, -1.0 * k), 14.0 * k, col)
			var nuevos := TelefonoApps.chats_nuevos() if propia == 1 else 0
			if nuevos > 0:      # mensajes sin leer
				var pc := Vector2(b.end.x - 17.0 * k, b.position.y + 17.0 * k)
				draw_circle(pc, 11.0 * k, Color(1.0, 0.35, 0.35, al))
				var sn := str(mini(nuevos, 9))
				draw_string(font, pc + Vector2(-font.get_string_size(sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * k)).x * 0.5, 5.5 * k), sn, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15.0 * k), Color(1, 1, 1, al))
		else:
			Neon.trick_icon(self, String(tc.MENU_BTNS[_ops[i]][1]), ci, 17.0 * k, col)
		var nom: String = "CERRAR" if ultimo else (String(["MÚSICA", "MENSAJES"][propia]) if propia >= 0 else String(tc.MENU_BTNS[_ops[i]][0]))
		if nom == "MOVIMIENTO": nom = "MOVIMIENTOS"
		var wn := font.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pn := Vector2(b.get_center().x - wn * 0.5, b.end.y - 13.0 * k)
		draw_string_outline(font, pn, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, gr, tinta)
		draw_string(font, pn, nom, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Lo que es luz: el cono que sube de la pantalla del móvil, su destello y el halo del panel
func _pinta_luz() -> void:
	if not _visible(): return
	var k := _k()
	var al := smoothstep(0.1, 0.8, a) * (0.92 + 0.08 * sin(_t * 17.0) * sin(_t * 5.1))
	var r := panel()
	var xf := _xf()
	var f := _ancla
	var an := r.size.x      # la boca se coloca por la cabeza, no por un porcentaje: el haz nunca la cruza
	var bl := Vector2.ZERO
	var br := Vector2.ZERO
	var w := Vector2(6.0 * k, 0.0)
	var lado := apps.app != ""      # la pantalla vertical queda al lado del móvil: el haz entra por su canto
	if lado:
		var ex := r.end.x if _zurdo else r.position.x
		var medio_l := minf(78.0 * k, r.size.y * 0.24)
		var ym := clampf(f.y - 40.0 * k, r.position.y + medio_l + 20.0 * k, r.end.y - medio_l - 10.0 * k)
		bl = Vector2(ex, ym - medio_l)
		br = Vector2(ex, ym + medio_l)
		w = Vector2(0.0, 3.0 * k)
		an = medio_l * 2.4
	elif _zurdo:
		br = Vector2(clampf(_cabeza.x - 30.0 * k, r.position.x + an * 0.62, r.end.x - an * 0.06), r.end.y)
		bl = br - Vector2(an * 0.56, 0.0)
	else:
		bl = Vector2(clampf(_cabeza.x + 30.0 * k, r.position.x + an * 0.06, r.end.x - an * 0.62), r.end.y)
		br = bl + Vector2(an * 0.56, 0.0)
	bl = xf * bl
	br = xf * br
	var ll := 0.42 if lado else 1.0      # de lado cruza por delante del brazo: el relleno, apenas un velo; lo dibujan los rayos y las aristas
	# el cono: sale del móvil y se abre hasta el canto del cristal; halo ancho, cuerpo y núcleo
	_luz.draw_polygon(PackedVector2Array([f - w * 1.8, f + w * 1.8, br + (br - bl) * 0.07, bl - (br - bl) * 0.07]), PackedColorArray([Color(AZUL, 0.22 * ll * al), Color(AZUL, 0.22 * ll * al), Color(AZUL, 0.02 * ll * al), Color(AZUL, 0.02 * ll * al)]))
	_luz.draw_polygon(PackedVector2Array([f - w, f + w, br, bl]), PackedColorArray([Color(AZUL, 0.52 * ll * al), Color(AZUL, 0.52 * ll * al), Color(AZUL, 0.16 * ll * al), Color(AZUL, 0.16 * ll * al)]))
	_luz.draw_polygon(PackedVector2Array([f - w * 0.5, f + w * 0.5, bl.lerp(br, 0.68), bl.lerp(br, 0.32)]),
		PackedColorArray([Color(CLARO, 0.40 * ll * al), Color(CLARO, 0.40 * ll * al), Color(CLARO, 0.05 * ll * al), Color(CLARO, 0.05 * ll * al)]))
	for i in 6:      # rayos dentro del cono
		var u := (float(i) + 0.5) / 6.0
		_luz.draw_line(f + w * (u * 2.0 - 1.0) * 0.7, bl.lerp(br, u), Color(CLARO, (0.09 + 0.05 * sin(_t * 3.1 + float(i) * 1.7)) * al), 2.6 * k, true)
	# las dos aristas del cono, nítidas
	_luz.draw_polyline_colors(PackedVector2Array([f - w, bl]), PackedColorArray([Color(CLARO, 0.75 * al), Color(CLARO, 0.30 * al)]), 1.8 * k, true)
	_luz.draw_polyline_colors(PackedVector2Array([f + w, br]), PackedColorArray([Color(CLARO, 0.75 * al), Color(CLARO, 0.30 * al)]), 1.8 * k, true)
	# cortes de luz que suben por el cono (detalle, tenues)
	var eje := (bl + br) * 0.5 - f
	var ang := (br - bl).angle()
	for i in 3:
		var u := fposmod(float(i) / 3.0 + _t * 0.14, 1.0)
		_luz.draw_line((f - w).lerp(bl, u), (f + w).lerp(br, u), Color(CLARO, 0.20 * al * sin(u * PI)), 1.3 * k, true)
	# donde aterriza: el canto del cristal se enciende
	var cae := f + eje
	_luz.draw_polyline_colors(PackedVector2Array([bl, bl.lerp(br, 0.5), br]), PackedColorArray([Color(CLARO, 0.25 * al), Color(1, 1, 1, 0.95 * al), Color(CLARO, 0.25 * al)]), 3.0 * k, true)
	_luz.draw_polyline_colors(PackedVector2Array([bl, bl.lerp(br, 0.5), br]), PackedColorArray([Color(AZUL, 0.0), Color(AZUL, 0.40 * al), Color(AZUL, 0.0)]), 11.0 * k, true)
	_luz.draw_set_transform(cae, ang, Vector2(1.0, 0.16))
	for rr: Vector2 in ([] if lado else [Vector2(0.30, 0.07), Vector2(0.22, 0.10), Vector2(0.14, 0.14)]):      # de lado quedaban aros flotando junto al hombro
		_luz.draw_circle(Vector2.ZERO, an * rr.x, Color(AZUL.lerp(CLARO, 0.3), rr.y * al))
	_luz.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 22:      # motas que suben, de tamaños distintos y con parpadeo
		var u := fposmod(float(i) * 0.618 + _t * (0.16 + 0.14 * fposmod(float(i) * 0.37, 1.0)), 1.0)
		var d := bl.lerp(br, fposmod(float(i) * 0.271 + 0.13, 1.0))
		var tam := (1.0 + 1.6 * fposmod(float(i) * 0.43, 1.0)) * k
		_luz.draw_circle((f + w * (fposmod(float(i) * 0.53, 1.0) * 2.0 - 1.0)).lerp(d, u), tam, Color(CLARO, (0.45 + 0.25 * sin(_t * 9.0 + float(i))) * al * (1.0 - u)))
	# destello de la pantalla: pequeño, para no borrar el móvil, y dos anillos tumbados sobre ella
	_luz.draw_set_transform(f, 0.0, Vector2(1.0, 0.42))
	_luz.draw_circle(Vector2.ZERO, 12.0 * k, Color(AZUL, 0.10 * al))
	_luz.draw_circle(Vector2.ZERO, 5.0 * k, Color(CLARO, 0.30 * al))
	_luz.draw_arc(Vector2.ZERO, 9.0 * k, _t * 1.3, _t * 1.3 + 4.6, 28, Color(CLARO, 0.60 * al), 1.6 * k, true)
	_luz.draw_arc(Vector2.ZERO, 14.0 * k, -_t * 0.9, -_t * 0.9 + 3.4, 28, Color(AZUL, 0.45 * al), 1.3 * k, true)
	# el punto donde nace la luz: núcleo blanco y destello en cruz
	var pulso := 0.88 + 0.12 * sin(_t * 7.0)
	_luz.draw_set_transform(f, 0.0, Vector2.ONE)
	for q: Vector2 in [Vector2(11.0, 0.10), Vector2(7.0, 0.20), Vector2(4.0, 0.45)]:
		_luz.draw_circle(Vector2.ZERO, q.x * k * pulso, Color(CLARO, q.y * al))
	_luz.draw_circle(Vector2.ZERO, 2.2 * k, Color(1, 1, 1, 0.95 * al))
	for q: Vector2 in [Vector2(22.0, 0.0), Vector2(0.0, 11.0)]:
		var e := q * k * pulso
		_luz.draw_polyline_colors(PackedVector2Array([-e, Vector2.ZERO, e]), PackedColorArray([Color(CLARO, 0.0), Color(1, 1, 1, 0.85 * al), Color(CLARO, 0.0)]), 1.6 * k, true)
	# halo del cristal y esquinas encendidas
	_luz.draw_set_transform_matrix(xf)
	var pts := _cristal(r, 24.0 * k, 8.0 * k)
	pts.append(pts[0])
	for h: Vector2 in [Vector2(16.0, 0.08), Vector2(9.0, 0.15), Vector2(4.5, 0.26)]:
		_luz.draw_polyline(pts, Color(AZUL, h.y * al), h.x * k, true)
	var g := 24.0 * k
	var c := 8.0 * k
	var l := 34.0 * k
	var cc := Color(AZUL.lerp(CLARO, 0.5), 0.9 * al)
	_luz.draw_polyline(PackedVector2Array([Vector2(r.end.x - g - l, r.position.y), Vector2(r.end.x - g, r.position.y), Vector2(r.end.x, r.position.y + g), Vector2(r.end.x, r.position.y + g + l)]), cc, 2.2 * k, true)
	_luz.draw_polyline(PackedVector2Array([Vector2(r.position.x + g + l, r.end.y), Vector2(r.position.x + g, r.end.y), Vector2(r.position.x, r.end.y - g), Vector2(r.position.x, r.end.y - g - l)]), cc, 2.2 * k, true)
	_luz.draw_polyline(PackedVector2Array([Vector2(r.position.x, r.position.y + c + l), Vector2(r.position.x, r.position.y + c), Vector2(r.position.x + c, r.position.y), Vector2(r.position.x + c + l, r.position.y)]), Color(cc, 0.55 * al), 1.8 * k, true)
	_luz.draw_polyline(PackedVector2Array([Vector2(r.end.x, r.end.y - c - l), Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.end.x - c - l, r.end.y)]), Color(cc, 0.55 * al), 1.8 * k, true)
	if apps.app == "":
		var b := _cristal(fila(0), 11.0 * k, 4.0 * k)      # la primera opción, encendida
		b.append(b[0])
		_luz.draw_polyline(b, Color(AZUL, 0.14 * al), 12.0 * k, true)
		_luz.draw_polyline(b, Color(AZUL, 0.22 * al), 5.0 * k, true)
	_luz.draw_set_transform_matrix(Transform2D.IDENTITY)
