class_name CameraRig
extends Node3D
## Cámara de tercera persona para parkour.
##
## Principios (por orden de prioridad):
##  1. Precisión: la cámara nunca gira sola en el aire ni durante un truco (las trayectorias se
##     calculan con un encuadre estable); no hay zooms ni giros cinematográficos invasivos.
##  2. Visibilidad: el atleta siempre en pantalla y nunca tapado; la cámara no atraviesa paredes
##     (barrido con esfera desde el pecho del atleta). Si una pared la empuja demasiado cerca, sube
##     por encima en vez de meterse en la cabeza del personaje, y recupera la distancia despacio.
##  3. Fluidez: todo se mueve con muelles críticamente amortiguados (sin tirones ni rebotes):
##     posición, anticipación, distancia, campo de visión y alineado.
##
## Control: arrastrar en una zona libre (o stick derecho / ratón) gira la cámara; doble toque =
## detrás del atleta. Modo híbrido: respeta lo que muevas y después se alinea sola detrás del
## movimiento (solo en el suelo). Ajustes: distancia, altura y modo (híbrida / manual / automática).

var player: PlayerController
var router: InputRouter
var cam: Camera3D

## Ángulos de órbita (los controla el jugador; el alineado automático los mueve despacio)
var yaw := 0.0
var pitch := -0.30
var manual_timer := 10.0
var slowmo := 0.0                 # 0..1 durante la cámara lenta: el encuadre se cierra un poco
## Plano de despegue (0..1): al empezar un mortal la cámara se abre ~40° hacia un lado y baja un
## poco para ver el giro de perfil. Solo visual: el joystick sigue usando `yaw` (controles estables).
var takeoff := 0.0
var takeoff_side := 1.0
const TAKEOFF_YAW := 0.7
const TAKEOFF_PITCH := 0.14
## Dónde queda el atleta en pantalla (0..1, x derecha, y abajo). En móvil se sube y se desplaza a
## la izquierda para que los joysticks no lo tapen (encuadre de «tercio», como en los juegos AAA).
## Se consigue girando un poco la lente (no mueve la cámara: ni colisiones ni órbita cambian).
var frame_target := Vector2(0.5, 0.5)
var _frame := Vector2(0.5, 0.5)

## Vista de juego: 0 normal · 1 POV (cámara de acción en la cabeza) · 2 dron
const VIEW_NAMES := ["NORMAL", "POV", "DRON"]
var view := 0
var rig: BodyRig
var alt_cam: Camera3D

# --- Parámetros (ajustados para móvil: suaves pero con respuesta inmediata al control) ---
const BASE_PITCH := -0.44         # encuadre de base elegido por el usuario (captura del 23-12): alto, cerca y ~25° hacia abajo
const PITCH_MIN := -0.9           # mirando hacia abajo (desde arriba, ~52°: nunca en picado)
const PITCH_MAX := 0.16           # mirando hacia arriba: poco (la cámara no baja al suelo)
const GROUND_CLEAR := 0.9         # altura mínima de la cámara sobre los pies del atleta
const BASE_FOV := 54.0                 # objetivo de cine: sin gran angular; la cámara se separa lo justo para verlo igual de grande
const LENTE := 1.22                    # tan(64°/2) / tan(54°/2)
const BASE_LEN := 2.55
const FOCUS_H := 1.6              # altura del punto de mira sobre los pies (pecho/cabeza)
const BAR_FOCUS_DROP := 0.8       # en barra: punto de mira bajo la barra (pecho del atleta colgado)
const BAR_LEN := 4.95              # en barra: más lejos que barra→pies (2,1 m) + el punto de mira
const COLL_RADIUS := 0.24         # radio de la esfera que barre el espacio cámara-atleta
const MIN_DIST := 1.25            # más cerca que esto: la cámara sube en vez de acercarse
const RAISE_BELOW := 1.0          # solo sube (un poco) si una pared la dejaría a menos de esto
const PITCH_FLOOR := -0.9         # inclinación máxima mirando abajo (~52°), también al esquivar
const LEAD_TIME := 0.12           # anticipación (segundos de velocidad)
const LEAD_MAX := 0.5
const FOLLOW_HOLD := [2.5, INF, 0.6, 0.9]   # segundos sin tocar la cámara antes de alinearse (híbrida, manual, automática, pro)
const FOLLOW_MAX_DIFF := [0.7, 0.0, 2.4, 3.3]   # híbrida: solo corrige desvíos pequeños (corriendo de lado no gira sola)
## Modo PRO (por defecto, como en los juegos de parkour profesionales): la cámara va detrás de la
## carrera siempre (también al dar la vuelta, con un giro amplio y suave), algo más baja y cerca,
## mira más hacia donde vas y en el aire queda fija para calcular el salto.
const PRO := 3
const PRO_LEN := 2.45
const PRO_LEAD_TIME := 0.22
const PRO_LEAD_MAX := 1.0

# --- Estado interno (muelles) ---
var _focus := Vector3.ZERO
var _focus_vel := Vector3.ZERO
var _lead := Vector3.ZERO
var _lead_vel := Vector3.ZERO
var _ref_y := 0.0
var _ref_y_vel := 0.0
var _len := BASE_LEN
var _len_vel := 0.0
var _dist := BASE_LEN             # distancia real (tras colisiones)
var _dist_vel := 0.0
var _raise := 0.0                 # inclinación extra hacia abajo cuando una pared empuja la cámara
var _raise_vel := 0.0
var _auto_pitch_vel := 0.0
var _yaw_vel := 0.0
var _fov := BASE_FOV
var _fov_vel := 0.0
var _roll := 0.0
var _tras_rendija := 0.0
var _cine := 0.0                  # 0..1: plano cinematográfico del deslizamiento
var sin_cine := false             # un mapa lo pone donde el plano de deslizamiento no deja ver (túneles, toboganes): cámara normal
var _cine_lado := 1.0
var _centro_y := 0.9
var _barras: Array[ColorRect] = []
var _paso := {}                   # hueco bajo un muro que la cámara cruza detrás del atleta
var _dip := 0.0
var _recenter := 0.0
var _was_air := false
var _drone := Vector3.ZERO
var _cam_pos := Vector3.INF
var _shape: SphereShape3D
var _query: PhysicsShapeQueryParameters3D
var _soft_query: PhysicsShapeQueryParameters3D
# Cámara cinematográfica: el director decide el encuadre de cada acción (ver camera_director.gd)
var director := CameraDirector.new()
var _cine_pitch := 0.0
var _shoulder := 0.0
var _blur_layer: CanvasLayer
var _blur_rect: ColorRect                # ya no se dibuja: el desenfoque va dentro de _acabado (una sola copia de pantalla)
var desenfoque := false                  # hay desenfoque de velocidad en esta imagen
var filtros := true                      # un mundo puede apagar el acabado y el desenfoque (filtros = false)
var _blur_mat: ShaderMaterial
var _acabado: ColorRect                  # nitidez y etalonado de cine, por debajo de la interfaz
const ACABADO := preload("res://shaders/acabado.gdshader")
const SPEED_BLUR := preload("res://shaders/speed_blur.gdshader")
const LENTE_CINE := preload("res://shaders/lente_cine.gdshader")
var _lente: ColorRect
var _lente_mat: ShaderMaterial

func setup(p: PlayerController, r: InputRouter) -> void:
	player = p
	router = r
	top_level = true
	# La cámara se coloca en cada fotograma (_process) a partir de la posición ya interpolada del
	# atleta: sin interpolación física propia (si no, a FPS distintos de 60 va a tirones)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam = Camera3D.new()
	cam.fov = BASE_FOV
	cam.near = 0.08
	cam.far = 400.0
	cam.top_level = true
	add_child(cam)
	cam.current = true
	alt_cam = Camera3D.new()
	alt_cam.near = 0.05
	alt_cam.far = 400.0
	alt_cam.top_level = true
	add_child(alt_cam)
	_shape = SphereShape3D.new()
	_shape.radius = COLL_RADIUS
	_query = PhysicsShapeQueryParameters3D.new()
	_query.shape = _shape
	_query.collision_mask = 1 | 2           # capa 2: solo cámara (copas de los árboles)
	_query.exclude = [p.get_rid()]
	var wide := SphereShape3D.new()
	wide.radius = 0.45
	_soft_query = PhysicsShapeQueryParameters3D.new()
	_soft_query.shape = wide
	_soft_query.collision_mask = 1 | 2
	_soft_query.exclude = [p.get_rid()]
	director.setup(p)
	_blur_layer = CanvasLayer.new()
	_blur_layer.layer = -1                     # por debajo de la interfaz: solo el mundo se desenfoca
	add_child(_blur_layer)
	_blur_rect = ColorRect.new()
	_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = SPEED_BLUR
	_blur_rect.material = _blur_mat
	_blur_rect.visible = false
	_blur_layer.add_child(_blur_rect)
	_acabado = ColorRect.new()
	_acabado.set_anchors_preset(Control.PRESET_FULL_RECT)
	_acabado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ma := ShaderMaterial.new()
	ma.shader = ACABADO
	_acabado.material = ma
	# lente de cine: viñeteado óptico, grano y bandas en los planos épicos (por debajo de la interfaz)
	var capa_lente := CanvasLayer.new()
	capa_lente.layer = -1
	add_child(capa_lente)
	_lente = ColorRect.new()
	_lente.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lente_mat = ShaderMaterial.new()
	_lente_mat.shader = LENTE_CINE
	_lente.material = _lente_mat
	capa_lente.add_child(_lente)
	var capa_fin := CanvasLayer.new()          # capa propia: lee la imagen ya con el desenfoque puesto
	capa_fin.layer = -1
	add_child(capa_fin)
	capa_fin.add_child(_acabado)
	_acabado.visible = Settings.acabado
	snap()

func cycle_view() -> void:
	set_view((view + 1) % VIEW_NAMES.size())

func set_view(v: int) -> void:
	view = v
	_drone = player.global_position + Vector3(0, 6, 6)
	if view == 0:
		cam.make_current()
	else:
		alt_cam.make_current()

## Coloca la cámara detrás del atleta al instante (inicio, reaparición, teletransporte).
func snap() -> void:
	yaw = atan2(-player.facing.x, -player.facing.z)
	pitch = _rest_pitch()
	var p := player.global_position
	_ref_y = p.y
	_focus = p + Vector3.UP * FOCUS_H
	_focus_vel = Vector3.ZERO
	_lead = Vector3.ZERO
	_lead_vel = Vector3.ZERO
	_len = (PRO_LEN if Settings.camera_mode == PRO else BASE_LEN) * Settings.camera_distance
	_dist = _len
	_dist_vel = 0.0
	_raise = 0.0
	_yaw_vel = 0.0
	_cine_pitch = 0.0
	_shoulder = 0.0
	_fov = BASE_FOV * clampf(Settings.camera_fov, 0.8, 1.25)
	_fov_vel = 0.0
	cam.fov = _fov
	_cam_pos = Vector3.INF
	global_position = _focus
	rotation = Vector3(pitch, yaw, 0)
	_place_camera(0.0)

## Distancia de dibujado: 400 m en la isla; en la arena costera se alarga para que se vean la
## ciudad, las sierras y las nubes del fondo (ProcCourseHost la cambia al montar/quitar la arena).
static var far_dist := 400.0

func _process(dt: float) -> void:
	if cam and cam.far != far_dist:
		cam.far = far_dist
		alt_cam.far = far_dist
	if player == null or dt <= 0.0:
		return
	var S := PlayerController.State
	var st := player.state
	var in_air := st == S.AIR
	_read_input(dt)
	_acompana(dt)
	_auto_align(dt, in_air)
	director.update(dt, _side_room)
	var cf := minf(CameraDirector.fx(), 1.0) * (0.0 if view != 0 else 1.0)   # 0: cámara clásica
	var cp: Dictionary = director.p

	# --- Punto de mira: posición del atleta + anticipación, con el eje vertical tranquilo ---
	var ppos := rig.visual_origin() if rig else player.get_global_transform_interpolated().origin
	# Balanceo en barra: los pies giran alrededor de la barra (en un gigante pasan por encima). Se
	# mira a un punto fijo bajo la barra y desde más lejos que lo que mide el cuerpo colgado: la
	# cámara nunca entra en el atleta ni da tirones siguiendo el péndulo.
	var on_bar := st == S.HANG and player.hang.has("pivot")
	if on_bar:
		ppos = (player.hang.pivot as Vector3) - Vector3.UP * (BAR_FOCUS_DROP + FOCUS_H)
	if ppos.distance_to(_focus) > 9.0:
		snap()                                       # reaparición o teletransporte: sin barrido
		return
	var hv := player.horizontal_velocity()
	var lead_want := Vector3.ZERO
	if st in [S.GROUND, S.WALLRUN, S.VAULT, S.ROLL, S.SKILL]:
		lead_want = (hv * (PRO_LEAD_TIME if Settings.camera_mode == PRO else LEAD_TIME)).limit_length(PRO_LEAD_MAX if Settings.camera_mode == PRO else LEAD_MAX)
	elif in_air:
		lead_want = _lead                            # en el aire se congela: trayectoria estable
	var lr := _damp_v(_lead, lead_want, _lead_vel, 0.35, dt)
	_lead = lr[0]; _lead_vel = lr[1]
	# Vertical: en el suelo sigue al atleta; en el salto sube poco (se sigue viendo dónde caer) y
	# al caer más abajo de donde despegó le acompaña para no perderlo
	var ref_want := ppos.y
	var ref_smooth := 0.12
	if in_air:
		var t0 := player.takeoff_y
		if player.tramp_air:
			# Cama elástica: sube y baja varios metros en el sitio; la cámara le acompaña
			ref_want = ppos.y - 0.35
			ref_smooth = 0.1
		elif ppos.y >= t0:
			# Saltos muy altos (boya): nunca más de ~1 m por debajo del atleta, para no perderlo por arriba
			ref_want = maxf(t0 + (ppos.y - t0) * 0.35, ppos.y - 1.0)
			ref_smooth = 0.16
		else:
			# Cayendo más abajo de donde despegó: le acompaña de cerca (los pies no se salen)
			ref_want = ppos.y + minf((t0 - ppos.y) * 0.2, 0.3)
			ref_smooth = 0.07
	elif st in [S.HANG, S.WALLCLIMB, S.CLIMB_UP]:
		ref_smooth = 0.2
	var yr := _damp_f(_ref_y, ref_want, _ref_y_vel, ref_smooth, dt)
	_ref_y = yr[0]; _ref_y_vel = yr[1]
	if on_bar:
		_ref_y = ref_want; _ref_y_vel = 0.0
	_dip = lerpf(_dip, player.land_impact * 0.1 if st == S.GROUND else 0.0, 1.0 - exp(-18.0 * dt))
	var height := FOCUS_H + (Settings.camera_height - 1.0) * 0.6
	if not on_bar:
		height += float(cp.height) * cf          # corriendo baja un poco; en el cat leap sube
	var focus_want := Vector3(ppos.x, _ref_y + height - _dip, ppos.z) + _lead
	if st == S.CRASH:
		focus_want.y -= 0.5
	var fr := _damp_v(_focus, focus_want, _focus_vel, 0.05 if not in_air else 0.13, dt)
	_focus = fr[0]; _focus_vel = fr[1]
	if on_bar:
		# Punto fijo bajo la barra: directo (un retraso lo haría cruzar la propia barra)
		_focus = Vector3(focus_want.x, _focus.y, focus_want.z)
		_focus_vel = Vector3.ZERO
	# En vertical ya va suavizado (_ref_y): sin un segundo retraso encima (al caer rápido el
	# atleta se saldría del cuadro)
	_focus.y = focus_want.y
	_focus_vel.y = 0.0
	global_position = _focus - (nitro.d * NITRO_ATRAS * nitro.k if nitro else Vector3.ZERO)      # en la salida se queda atrás y lo alcanza

	# --- Distancia y campo de visión: cambian poco y despacio (no alteran la percepción) ---
	var spd := player.speed()
	var speed_t := clampf(spd / player.t.sprint_speed, 0.0, 1.2)
	var len_want := ((PRO_LEN + 0.2 * speed_t) if Settings.camera_mode == PRO else (BASE_LEN + 0.3 * speed_t)) * Settings.camera_distance
	if not on_bar:
		len_want *= lerpf(1.0, float(cp.len), cf)   # sprint: más cerca · salto y mortal: más lejos
	if on_bar or (st == S.VAULT and String(player.vault.get("kind", "")) == "Bar Swing"):
		len_want = maxf(len_want, BAR_LEN)        # (Bar Swing: el cuerpo gira bajo la barra, más lejos)
	if in_air and player.global_position.y - player.takeoff_y < -2.5:
		len_want += 0.4                              # caída grande: algo más de campo para el suelo
	len_want *= LENTE
	if not on_bar:                                   # la anticipación adelanta la mira, no acerca la cámara al atleta
		len_want += maxf(0.0, _lead.dot(Vector3(-sin(yaw), 0.0, -cos(yaw))))
	if nitro and not on_bar: len_want *= 1.0 - GIRO_CERCA * nitro.giro
	var dr := _damp_f(_len, len_want, _len_vel, 0.5 if nitro == null or nitro.giro < 0.05 else 0.25, dt)
	_len = dr[0]; _len_vel = dr[1]
	var fov_want := BASE_FOV * clampf(Settings.camera_fov, 0.8, 1.25) + lerpf(6.0 * speed_t, float(cp.fov) * CameraDirector.fx(), cf) * 0.35      # la velocidad se nota en la cámara, no deformando la imagen
	var fv := _damp_f(_fov, fov_want, _fov_vel, 0.6 if cf < 0.01 else 0.35, dt)
	_fov = fv[0]; _fov_vel = fv[1]
	cam.fov = _fov - 9.0 * slowmo + CINE_FOV * _cine_e() + ((NITRO_FOV * nitro.k + GIRO_FOV * nitro.giro) * (1.0 - nitro.cara) + CARA_FOV * nitro.cara if nitro else 0.0)                    # cámara lenta: acercamiento suave al atleta
	cam.fov += MORTAL_FOV * _mortal
	cam.fov = lerpf(cam.fov, rad_to_deg(2.0 * atan(CINE_TALLA / maxf(_cine_lejos, 1.0))), smoothstep(0.0, 1.0, _plan_w))
	_roll = lerpf(_roll, -0.05 * float(player.wall.get("side", 1.0)) if st == S.WALLRUN else (GIRO_LADEA * nitro.lado * nitro.giro if nitro else 0.0) - (signf(float(_vuelta.da)) * CINE_LADEA * sin(PI * _cine_u()) if _vuelta.has("real") else 0.0), 1.0 - exp(-(5.0 if nitro == null or nitro.giro < 0.05 else 9.0) * dt))
	# Inclinación: corriendo, la cámara baja; en el aire sigue la trayectoria (sube al subir, mira
	# hacia abajo al caer) sin pasarse
	var cpw := float(cp.pitch)
	if in_air and not player.tramp_air:
		cpw += clampf(player.velocity.y * 0.012, -0.09, 0.05)
	_cine_pitch = lerpf(_cine_pitch, cpw * cf + (GIRO_BAJA * nitro.giro if nitro else 0.0), 1.0 - exp(-(4.0 if nitro == null or nitro.giro < 0.05 else 8.0) * dt))
	var sh_want := 0.0 if on_bar or view != 0 else director.shoulder_offset()
	if st == S.WALLRUN and view == 0 and player.wall.has("normal"):      # corriendo por la pared se abre hacia el hueco, no contra el muro
		sh_want = (player.wall.normal as Vector3).dot(Vector3(cos(yaw), 0.0, -sin(yaw))) * 0.9
	_shoulder = lerpf(_shoulder, sh_want, 1.0 - exp(-(9.0 if st == S.WALLRUN else 5.0) * dt))

	_place_camera(dt / maxf(Engine.time_scale, 0.05) if _vuelta.has("real") else dt)
	_plano_heroe(dt)
	_no_lo_pierde()
	_sujeta_mando()
	# la cámara se ha puesto detrás sola: mientras no se suelte o se mueva el joystick, su dirección sigue siendo la misma
	if _mando_yaw != 0.0 and (player.intent.move.length() < 0.25 or absf(player.intent.move.angle_to(_mando_dir)) > 0.6):
		_mando_yaw = 0.0
		if not _vuelta.is_empty(): _vuelta.mando = false
	player.camera_yaw = yaw + _mando_yaw
	if view == 1 and rig:
		Replay._pov(alt_cam, rig)                    # cámara de acción en la cabeza
	elif view == 2:
		# Dron: alto y detrás, sigue con algo de retraso y mira al atleta
		var want := ppos + Vector3(sin(yaw) * 6.5, 6.0, cos(yaw) * 6.5)
		_drone = _drone.lerp(want, 1.0 - exp(-2.2 * dt))
		alt_cam.global_position = _drone
		alt_cam.look_at(ppos + Vector3.UP * 0.9, Vector3.UP)
		alt_cam.fov = 58.0

## Salida disparada y cambio de sentido (Nitro): el campo de visión se abre y la cámara se queda atrás un segundo; en el derrape
## baja a ras de suelo, se acerca y se ladea.
const NITRO_FOV := 4.0
const NITRO_ATRAS := 0.45
const GIRO_FOV := -2.0
const GIRO_MIRA := 0.75
const CORRE_MIRA := 0.38               # m que baja la mira a la carrera: con la mira adelantada, los pies se salían por abajo
const NITRO_MIRA := 0.30
const GIRO_BAJA := 0.10
const GIRO_LADEA := 0.02
const GIRO_CERCA := 0.16
var nitro: Nitro

## Cambio de sentido: la cámara del juego acompaña el giro del cuerpo en una sola vuelta amplia, a la misma distancia, y llega detrás
## cuando él ya sale corriendo. No hay plano aparte ni corte: solo gira el rumbo (`yaw`), empezando y acabando en reposo.
const ACOMPANA := 1.25                    # s que sigue girando después de que empiece a empujar
var _vuelta := {}                         # {t, dur, de, da, v, mando, marco}
var _mando_yaw := 0.0
var _mando_dir := Vector2.ZERO

## Cambio de dirección sin vuelta de cámara (el jugador la acaba de mover, efectos quitados…): la alineación automática también la
## gira, y el rumbo pedido se torcía con ella hasta cortar el giro a la mitad. Con el joystick quieto, el rumbo no cambia.
var _sujeta_n := 0
var _sujeta := false
var _sujeta_marco := 0.0
func _sujeta_mando() -> void:
	var pi := player.pivote
	if pi.activo and pi.n != _sujeta_n:
		_sujeta_n = pi.n
		_sujeta = true
		_sujeta_marco = player.camera_yaw
		_mando_dir = player.intent.move
	if not _sujeta: return
	if not _vuelta.is_empty() or manual_timer <= 0.0 or player.intent.move.length() < 0.25 or player.state != PlayerController.State.GROUND:
		_sujeta = false                      # manda la vuelta de cine, la mano del jugador o ya no corre: el rumbo sigue desde donde está
		return
	if absf(player.intent.move.angle_to(_mando_dir)) > 0.6:
		if not pi.activo:
			_sujeta = false
			return
		_mando_dir = player.intent.move      # el pulgar aún viajaba
	_mando_yaw = angle_difference(yaw, _sujeta_marco)

## Devuelve si va a pasar por delante de su cara
func acompana_giro(rumbo: Vector3, ang: float, dura: float) -> bool:
	if view != 0 or rumbo.length() < 0.1: return false
	if Settings.camera_mode == 1 or manual_timer < 1.2: return false       # la ha colocado el jugador: se queda donde la puso
	var da := angle_difference(yaw, atan2(-rumbo.x, -rumbo.z))
	if absf(da) < 0.6:      # ya mira hacia donde va a salir (venía corriendo hacia la cámara): se queda, no da un bandazo de ida y vuelta
		_vuelta = {"t": 0.0, "dur": dura + 0.4, "de": yaw, "da": da, "v": 0.0, "mando": true, "marco": player.camera_yaw}
		_mando_dir = player.intent.move
		return false
	if absf(da) > 1.9 and signf(da) != signf(ang): da -= signf(da) * TAU       # por el mismo lado por el que gira el cuerpo
	_vuelta = {"t": 0.0, "dur": dura + ACOMPANA, "de": yaw, "da": da, "v0": clampf(float(_vuelta.get("v", 0.0)), -GIRO_TOPE, GIRO_TOPE), "v": 0.0, "mando": true, "marco": player.camera_yaw}
	_mando_dir = player.intent.move
	return absf(da) > 1.75

## MEDIA VUELTA DE CINE: mientras el cuerpo se carga, la cámara da los 180° mirándolo a la cara y llega detrás justo cuando va a salir;
## entonces despega. Va en segundos reales (el juego se ralentiza lo justo para que dé tiempo: Game._tick_giro_cine).
## Antes de empezar mira todo el arco: va baja, casi a ras de suelo, y pasa por encima de lo que estorbe. Si no cabe, no hay plano.
const CINE_LEJOS := [3.7, 3.1, 2.6]       # lente larga y de lejos (~50 mm); si no hay sitio, más cerca y con el campo que lo deja igual de grande
const CINE_TALLA := 1.06
var _cine_lejos := 3.7
const CINE_ALTURAS := [0.0, -0.14, -0.28, -0.42, -0.56, -0.70]
const CINE_LADEA := 0.10                  # rad que se ladea en mitad del arco
var _plan := PackedFloat32Array()
var _plan_p := 0.0
var _plan_w := 0.0
var _plan_v := 0.0
## Se demora delante de la cara y acelera al ir hacia la espalda; llega frenando
static func _curva(u: float) -> float:
	var w := pow(u, 1.45)
	return w * w * (3.0 - 2.0 * w)

func _arco(da: float, donde: Vector3) -> PackedFloat32Array:
	var ps := PackedFloat32Array()
	for i in 13:
		var u := float(i) / 12.0
		var y := float(_vuelta.de) + da * _curva(u)
		var va := INF
		for h: float in CINE_ALTURAS:
			if _cast_dir(donde + Vector3.UP * 0.48, h - 0.10 * u, _cine_lejos, y, _soft_query) > _cine_lejos * 0.97:
				va = h - 0.10 * u
				break
		if va == INF: return PackedFloat32Array()
		ps.append(va)
	return ps

func acompana_cine(espera: float, dura: float, donde: Vector3) -> bool:
	# siempre por el costado de la mano que apoya; por el otro, solo si por ese hay un muro pegado
	var de0 := float(_vuelta.da)
	for da: float in [de0, de0 - signf(de0) * TAU]:
		if absf(da) > 4.0: continue
		for lejos: float in CINE_LEJOS:
			_cine_lejos = lejos
			var ps := _arco(da, donde)
			if ps.is_empty(): continue
			_plan = PackedFloat32Array()
			for i in 13:                             # sube con tiempo antes del obstáculo y baja después
				var m := ps[i]
				for k: int in [-2, -1, 1, 2]: m = minf(m, ps[clampi(i + k, 0, 12)] + (0.0 if absi(k) == 1 else 0.05))
				_plan.append(m)
			_vuelta.t = -espera
			_vuelta.dur = dura
			_vuelta.da = da
			_vuelta.real = true
			_vuelta.v0 = 0.0
			return true
	return false

func _cine_u() -> float:
	return clampf(float(_vuelta.t) / float(_vuelta.dur), 0.0, 1.0) if _vuelta.has("real") else 0.0

## Se ha cortado a medias: termina de colocarse sin prisa desde donde está
func suelta_cine() -> void:
	if _vuelta.is_empty() or not _vuelta.has("real"): return
	var falta := float(_vuelta.de) + float(_vuelta.da) - yaw
	_vuelta = {"t": 0.0, "dur": 0.35 + 0.35 * absf(falta), "de": yaw, "da": falta, "v0": float(_vuelta.v), "v": 0.0, "mando": _vuelta.mando, "marco": _vuelta.marco}

func _acompana(dt: float) -> void:
	if _vuelta.is_empty() or dt <= 0.0: return
	if manual_timer <= 0.0:                 # el jugador coge la cámara: manda él
		_vuelta = {}
		return
	var cine := _vuelta.has("real")
	_vuelta.t = minf(float(_vuelta.t) + (dt / maxf(Engine.time_scale, 0.05) if cine else dt), float(_vuelta.dur))
	var u := maxf(float(_vuelta.t) / float(_vuelta.dur), 0.0)
	var e := _curva(u) if cine else u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
	var arr := u - 6.0 * pow(u, 3) + 8.0 * pow(u, 4) - 3.0 * pow(u, 5)      # si ya venía girando, sigue sin tirón
	# La velocidad del giro se mide contra su propio valor anterior: el `yaw` lleva sumados otros ajustes de la imagen (esquivar, despegue),
	# y medida contra él salía cuarenta veces mayor; un segundo cambio de sentido la heredaba y la cámara daba vueltas al atleta
	var antes := float(_vuelta.get("y", _vuelta.de))
	yaw = float(_vuelta.de) + float(_vuelta.da) * e + float(_vuelta.get("v0", 0.0)) * float(_vuelta.dur) * arr
	_vuelta.v = clampf((yaw - antes) / dt, -GIRO_TOPE, GIRO_TOPE)
	_vuelta.y = yaw
	_yaw_vel = 0.0
	if _vuelta.mando:                       # el mando no se tuerce mientras la cámara gira
		_mando_yaw = angle_difference(yaw, float(_vuelta.marco))
	if u >= 1.0: _vuelta = {}

## Arrastres del jugador (y doble toque = detrás del atleta).
func _read_input(dt: float) -> void:
	var cam_in := router.take_camera() if router else {"delta": Vector2.ZERO, "recenter": false}
	var cd: Vector2 = cam_in.delta
	if cd.length() > 0.0001:
		yaw -= cd.x
		# Arrastre casi horizontal = solo girar (el pulgar nunca va recto: sin inclinar por accidente);
		# en vertical, la mitad de sensibilidad
		var dy := cd.y if absf(cd.y) > absf(cd.x) * 0.45 else 0.0
		pitch -= dy * 0.55 * (-1.0 if Settings.invert_camera_y else 1.0)
		pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)
		manual_timer = 0.0
		_recenter = 0.0
		_yaw_vel = 0.0
		_auto_pitch_vel = 0.0
	else:
		manual_timer += dt
	if cam_in.recenter:
		_recenter = 1.2

## Alineado automático: solo en el suelo (en el aire la cámara no gira: el jugador calcula la
## trayectoria con un encuadre fijo) y nunca da la vuelta cuando el atleta corre hacia la cámara.
func _auto_align(dt: float, in_air: bool) -> void:
	if not _vuelta.is_empty():
		_was_air = in_air
		return
	var S := PlayerController.State
	var behind := atan2(-player.facing.x, -player.facing.z)
	# Tras un tirabuzón que cambia hacia dónde mira: vuelve detrás al aterrizar, sin brusquedad
	if _was_air and not in_air and Settings.camera_mode in [2, PRO] and manual_timer > 0.6 \
			and not player.last_landing.get("trick", {}).is_empty() and absf(angle_difference(yaw, behind)) > 1.0:
		_recenter = 1.0
	_was_air = in_air
	if _recenter > 0.0:
		_recenter -= dt
		yaw = _damp_angle(yaw, behind, 0.22, dt)
		var pr := _damp_f(pitch, _rest_pitch(), _auto_pitch_vel, 0.3, dt)
		pitch = pr[0]; _auto_pitch_vel = pr[1]
		if absf(angle_difference(yaw, behind)) < 0.02:
			_recenter = 0.0
		return
	var mode := clampi(Settings.camera_mode, 0, 3)
	var hold: float = FOLLOW_HOLD[mode]
	var spd := player.speed()
	if manual_timer > hold and spd > 2.0 and player.state in [S.GROUND, S.WALLRUN, S.VAULT, S.ROLL, S.CLIMB_UP, S.SKILL]:
		var hv := player.horizontal_velocity()
		var target := atan2(-hv.x, -hv.z)
		var diff := absf(angle_difference(yaw, target))
		var max_diff: float = FOLLOW_MAX_DIFF[mode]
		if mode == PRO and diff > 0.01:
			# PRO: siempre detrás de la carrera. Desvíos pequeños se corrigen rápido (sigue las
			# curvas); al dar la vuelta gira amplio y suave, sin latigazo
			var sm := lerpf(0.75, 0.32, clampf(spd / 8.0, 0.0, 1.0)) * (1.0 + 0.6 * clampf((diff - 1.2) / 1.8, 0.0, 1.0))
			yaw = _damp_angle(yaw, target, sm, dt)
		elif diff < max_diff and diff > 0.03:
			# Más rápido cuanto más corre (en sprint sigue las curvas; andando apenas se mueve).
			# En híbrida es una corrección suave de deriva: nunca da la vuelta por su cuenta.
			var slow := 1.6 if Settings.camera_mode == 0 else 1.0
			yaw = _damp_angle(yaw, target, lerpf(1.1, 0.4, clampf(spd / 9.0, 0.0, 1.0)) * slow, dt)
	else:
		_yaw_vel = 0.0
	if manual_timer > hold + 0.8:
		var want := _rest_pitch()
		if in_air and player.velocity.y < -2.0:
			want -= 0.1                              # cayendo: mira un poco más al suelo
		elif player.state in [S.HANG, S.WALLCLIMB]:
			want += 0.08
		var pr2 := _damp_f(pitch, want, _auto_pitch_vel, 0.8, dt)
		pitch = pr2[0]; _auto_pitch_vel = pr2[1]

## Coloca la cámara detrás del punto de mira evitando la geometría. Si una pared la empujaría a
## menos de MIN_DIST, prueba posiciones más altas (más cenitales) y se queda con la que más espacio
## deja: así nunca se mete en la cabeza del atleta ni queda atrapada detrás de una columna.
var _aparta := Vector3.ZERO
## Al pasar por delante, la cámara baja a la altura del pecho y sigue girando hasta quedar detrás: se le ve la cara sin primer plano
const CARA_FOV := -4.0
const CARA_LEJOS := 2.60
var _cara_foco := Vector3.INF
var _corre_mira := 0.0
const GIRO_TOPE := 4.7                 # rad/s
var _giro_ant := Quaternion(0, 0, 0, 0)
func _place_camera(dt: float) -> void:
	var from := _focus
	var largo := _len
	var ca := smoothstep(0.0, 1.0, nitro.cara) if nitro and view == 0 else 0.0
	if view == 0 and player.state == PlayerController.State.GROUND or _corre_mira > 0.0:
		_corre_mira = move_toward(_corre_mira, smoothstep(3.5, 6.0, player.speed()) if player.state == PlayerController.State.GROUND else 0.0, dt / 0.6)
		from.y -= CORRE_MIRA * smoothstep(0.0, 1.0, _corre_mira)
	if nitro:                                   # el cuerpo va por los suelos: la mira baja con él y no se sale por abajo
		from.y -= GIRO_MIRA * nitro.giro + NITRO_MIRA * nitro.k
		var suyo_ := player.get_global_transform_interpolated().origin      # el punto de mira iba por delante de la carrera: al frenar en seco, él se iba al borde de abajo
		from = from.lerp(Vector3(suyo_.x, from.y, suyo_.z), 0.85 * smoothstep(0.0, 1.0, nitro.giro))
	if ca > 0.005 and rig and rig.human:
		var sk: Skeleton3D = rig.human.skeleton
		var cz := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin - Vector3.UP * (0.08 if _vuelta.has("real") else 0.22) - player.global_position
		_cara_foco = cz if _cara_foco == Vector3.INF else _cara_foco.lerp(cz, 1.0 - exp(-16.0 * dt))
		from = from.lerp(player.global_position + _cara_foco, ca)
		_len = lerpf(_len, _cine_lejos if _vuelta.has("real") else CARA_LEJOS * LENTE, ca)
	else: _cara_foco = Vector3.INF
	var chest := player.global_position + Vector3.UP * 1.1    # siempre libre (dentro de la cápsula)
	if player.state == PlayerController.State.HANG and player.hang.has("pivot"):
		chest = _focus                           # en barra (cabeza abajo en un gigante) el pecho no vale
	# Si el punto de mira quedara dentro de algo (techo bajo), se barre desde el pecho
	if _cast(chest, from) < 0.999:
		from = chest
	# Rendija: al salir, el muro queda pegado detrás y el punto de mira va por delante: el atleta se salía del encuadre.
	# Se mira a él hasta que la cámara vuelve a tener sitio
	_cine_mira(dt)
	_paso_mira(dt)
	if not _paso.is_empty():
		_tras_rendija = 0.9
	elif dt > 0.0:
		_tras_rendija = maxf(_tras_rendija - dt, 0.0)
	var cerca := smoothstep(0.0, 0.45, _tras_rendija)
	if cerca > 0.0:
		var suyo := player.global_position
		from = from.lerp(Vector3(suyo.x, minf(from.y, suyo.y + 1.1), suyo.z), cerca)
	# Hombro: el pivote se desplaza a un lado (el atleta queda a un lado de la pantalla, como en
	# los juegos de tercera persona); nunca dentro de una pared
	if absf(_shoulder) > 0.005:
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var to := from + right * _shoulder * (1.0 - _mortal)
		from = from + (to - from) * _cast(from, to)
	# Trepando: el punto de mira se aparta del muro y de los barrotes (pegado a ellos la cámara no tenía por dónde salir)
	var sale: Vector3 = player.escalada.agarre.get("n", Vector3.ZERO) * 0.5 if player.escalada.activa() else Vector3.ZERO
	_aparta = _aparta.lerp(sale, 1.0 - exp(-7.0 * dt)) if dt > 0.0 else sale
	if _aparta.length() > 0.01:
		var libre := chest + _aparta * _cast(chest, chest + _aparta)
		var alto := Vector3(from.x, from.y, from.z) + _aparta
		from = libre + (alto - libre) * _cast(libre, alto)
	from = _despega(from)
	var need_raise := 0.0
	var swing := 0.0
	var yaw0 := yaw
	_mortal_mira(dt)
	var abre := _mortal_arco * _mortal
	yaw += abre
	_len = lerpf(_len, minf(_len, MORTAL_LARGO), _mortal)
	from.y += -0.22 * _mortal + 0.35 * _mortal * maxf(player.global_position.y - player.takeoff_y, 0.0) * (1.0 if player.state == PlayerController.State.AIR else 0.0)
	yaw += TAKEOFF_YAW * takeoff * takeoff_side      # plano de despegue (se restaura al final)
	var free := _cast_dir(from, pitch, _len, yaw)
	# Ve venir el muro: si está girando, mira también donde estará dentro de un momento y empieza a subir ya
	var gira := float(_vuelta.v) if not _vuelta.is_empty() else _yaw_vel
	var luego := free
	if dt > 0.0 and absf(gira) > 0.4 and player.state == PlayerController.State.GROUND:
		luego = _cast_dir(from, pitch, _len, yaw + clampf(gira * 0.35, -0.7, 0.7))
		if luego < RAISE_BELOW and free >= RAISE_BELOW: need_raise = 0.35
	if free < RAISE_BELOW:
		# Algo detrás muy cerca (pared, columna): primero se acerca; solo si quedaría pegada al
		# atleta sube un poco por encima (~20°; en un hueco estrecho, más). Nunca se pone en picado ni gira sola
		# hacia los lados: el encuadre lo decide el jugador.
		var best := free
		for k in [0.2, 0.35]:
			var f2 := _cast_dir(from, pitch - k, _len, yaw)
			if f2 > best + 0.2:
				best = f2
				need_raise = k
			if best >= RAISE_BELOW * 1.4:
				break
		# Espacio estrecho (paredes detrás y a los lados) y arriba libre: sube por encima del
		# atleta en vez de meterse en su cabeza (sin pasar del límite de ~52° mirando abajo)
		if best < MIN_DIST:
			for k in [0.5, 0.65]:
				var f2 := _cast_dir(from, pitch - k, _len, yaw)
				if f2 > best + 0.2:
					best = f2
					need_raise = k
				if best >= MIN_DIST:
					break
		# Techo bajo (bajo un arco, un túnel): por arriba no cabe; baja y se queda detrás, a la altura de la espalda
		if best < MIN_DIST:
			for k in [0.25, 0.45]:
				if pitch + k > 0.12:
					break
				var f2 := _cast_dir(from, pitch + k, _len, yaw)
				if f2 > best + 0.5:
					best = f2
					need_raise = -k
				if best >= RAISE_BELOW:
					break
		# Aún pegada al atleta (muro detrás y encima, p. ej. al caer junto a un bloque): solo en
		# ese caso se desliza hacia el lado con hueco, en el suelo y sin tocar la cámara
		if best < 0.9 and player.state != PlayerController.State.AIR and manual_timer > 0.3:
			var best_side := best
			for off: float in [0.5, -0.5, 1.0, -1.0]:
				var f3 := _cast_dir(from, pitch - need_raise, _len, yaw + off)
				if f3 > best_side + 0.35:
					best_side = f3
					swing = off
	if dt <= 0.0 or free < 0.6:
		if dt <= 0.0:
			_raise = maxf(_raise, need_raise) if need_raise >= 0.0 else need_raise
		else:                                        # casi dentro del atleta: deprisa, pero sin saltar de un fotograma a otro
			var ra := _damp_f(_raise, maxf(_raise, need_raise) if need_raise >= 0.0 else need_raise, _raise_vel, 0.10, dt)
			_raise = ra[0]; _raise_vel = ra[1]
		var des := swing * (1.0 - exp(-8.0 * dt))
		yaw += swing if dt <= 0.0 else clampf(des, -3.0 * dt, 3.0 * dt)   # (la posición barre rápido hasta allí, abajo)
	else:
		var rr := _damp_f(_raise, need_raise, _raise_vel, 0.18 if need_raise > _raise else 0.8, dt)
		_raise = rr[0]; _raise_vel = rr[1]
		if swing != 0.0:
			yaw += swing * (1.0 - exp(-2.5 * dt))    # se desliza hacia el hueco libre
	var eff_pitch := clampf(pitch - _raise + TAKEOFF_PITCH * takeoff + _cine_pitch, PITCH_FLOOR, PITCH_MAX + 0.08)
	eff_pitch = lerpf(eff_pitch, -0.05, ca)
	eff_pitch = lerpf(eff_pitch, MORTAL_INCLINA, _mortal)
	# Nunca a ras de suelo: limita la inclinación para que la cámara quede por encima de los pies
	var feet_y := player.global_position.y if player.state != PlayerController.State.AIR else minf(player.global_position.y, player.takeoff_y)
	if player.state == PlayerController.State.HANG and player.hang.has("pivot"):
		feet_y = (player.hang.pivot as Vector3).y - PlayerController.HANG_REACH   # en un gigante los pies van arriba
	var room := (from.y - feet_y - GROUND_CLEAR) / maxf(_len, 0.5)
	eff_pitch = minf(eff_pitch, asin(clampf(room, -1.0, 1.0)))
	if _vuelta.has("real") and _plan.size() == 13:
		var pu := _cine_u() * 12.0
		var pi0 := mini(int(pu), 11)
		_plan_p = lerpf(_plan[pi0], _plan[pi0 + 1], smoothstep(0.0, 1.0, pu - pi0))
		# el cuerpo no acaba justo donde se calculó: se vuelve a mirar lo que viene desde donde está de verdad
		for k: float in [0.0, 0.08, 0.16]:
			var uk := minf(_cine_u() + k, 1.0)
			var yk := float(_vuelta.de) + float(_vuelta.da) * _curva(uk)
			for h: float in CINE_ALTURAS:
				if _cast_dir(from, h, _len, yk, _soft_query) > _len * 0.97:
					_plan_v = minf(_plan_v, h - 0.03) if k > 0.0 or _plan_v < h else h
					break
		_plan_p = minf(_plan_p, _plan_v)
		_plan_v = move_toward(_plan_v, 0.0, dt * 1.6)
		_plan_w = move_toward(_plan_w, 1.0, dt / 0.22)
	else: _plan_w = move_toward(_plan_w, 0.0, dt / 0.5)
	eff_pitch = lerpf(eff_pitch, _plan_p, smoothstep(0.0, 1.0, _plan_w))
	var hit := _cast_dir(from, eff_pitch, _len, yaw)
	# Barrido ancho: ve venir la pared antes de que se interponga y la cámara se acerca con
	# suavidad (en vez de saltar de golpe cuando el obstáculo cruza la línea de visión)
	var soft := minf(_cast_dir(from, eff_pitch, _len, yaw, _soft_query) + 0.35, _len)
	var want := minf(soft, hit)
	var en_cine := _vuelta.has("real") and float(_vuelta.t) > 0.0
	if en_cine: want = hit                     # el arco ya está mirado: sin acercones
	if dt <= 0.0:
		_dist = hit
		_dist_vel = 0.0
	else:
		var dd := _damp_f(_dist, want, _dist_vel, 0.16 if want < _dist else 0.12 if en_cine else 0.45, dt)
		_dist = dd[0]; _dist_vel = dd[1]
	# Nunca dentro de la pared: el barrido fino manda
	if _dist > hit:
		_dist = hit
		_dist_vel = minf(_dist_vel, 0.0)
	var basis := Basis.from_euler(Vector3(eff_pitch, yaw, 0.0))
	var pos := from + basis * Vector3(0, 0, _dist)
	if dt > 0.0 and _cam_pos != Vector3.INF and _cam_pos.distance_to(pos) > 0.35:
		# Salto grande de posición (sale de detrás de un muro): barrido rápido en vez de corte,
		# sin atravesar nada (si el camino choca, se queda en el punto libre)
		var kb := 1.0 - exp(-22.0 * dt)
		var sweep := _cam_pos.lerp(pos, kb)
		if (sweep - from).length() > 0.02:       # rodea al atleta a su distancia, no lo cruza por dentro
			sweep = from + (sweep - from).normalized() * lerpf(_cam_pos.distance_to(from), pos.distance_to(from), kb)
		var fsw := _cast(from, sweep)
		var lib := from + (sweep - from) * fsw
		# Pegada al cuerpo, la dirección cámara-atleta no significa nada (se invertía y la imagen daba la vuelta entera un instante):
		# ahí manda la órbita; el barrido solo cuenta con distancia y sin darse la vuelta
		var dl := from.distance_to(lib)
		var fia := 0.0
		if dl > 0.05:
			var mira := Basis.looking_at(from - lib, Vector3.UP)
			fia = smoothstep(0.55, 1.1, dl) * (1.0 - smoothstep(0.7, 1.3, mira.get_rotation_quaternion().angle_to(basis.get_rotation_quaternion())))
			basis = basis.slerp(mira, fia)
		pos = pos.lerp(lib, fia)
		pos = from + (pos - from) * _cast(from, pos)
	if cerca > 0.0:
		var cuerpo := player.global_position + Vector3.UP * 0.55 - pos
		var w := cerca * smoothstep(1.9, 1.1, _dist)
		if w > 0.0 and ObstacleSensor.flat(cuerpo).length() > 0.12:
			basis = basis.slerp(Basis.looking_at(cuerpo, Vector3.UP), w)
	if _cine > 0.001:
		var ts := _cine_plano(Transform3D(basis, pos))
		basis = ts.basis
		pos = ts.origin
	if not _paso.is_empty() and dt > 0.0:
		var tr := _paso_cruza(Transform3D(basis, pos), dt)
		basis = tr.basis
		pos = tr.origin
	_cam_pos = pos
	# Si aun así quedara casi dentro de la cabeza, oculta al atleta (nunca se ve el interior)
	if rig:
		rig.visible = pos.distance_to(player.global_position + Vector3.UP * 1.55) > 0.42 or view != 0
	# Pase lo que pase (muros, esquinas, quiebros encadenados), la imagen no gira más deprisa que esto si no la mueve el jugador
	if dt > 0.0 and view == 0 and _cine <= 0.001 and _paso.is_empty() and not _vuelta.has("real") and manual_timer > 0.15 and _giro_ant != Quaternion(0, 0, 0, 0):
		var qa := basis.get_rotation_quaternion()
		var gi := _giro_ant.angle_to(qa)
		if gi > GIRO_TOPE * dt: basis = Basis(_giro_ant.slerp(qa, GIRO_TOPE * dt / gi))
	_giro_ant = basis.get_rotation_quaternion()
	cam.global_transform = Transform3D(basis, pos)
	_apply_framing(dt)
	cam.rotate_object_local(Vector3.FORWARD, _roll + CINE_GIRO * _cine_lado * _cine_e() + MORTAL_LADEA * signf(_mortal_arco) * _mortal)
	# Impulso de aterrizaje, vibración y balanceo de carrera (pequeños: sin marear)
	if view == 0 and dt > 0.0:
		var so := director.shake_offset()
		var mv := cam.global_basis * Vector3(so.x, so.y, 0.0)
		var fr := _cast(from, pos + mv) if mv.length() > 0.001 else 1.0
		if fr > 0.999:
			cam.global_position += mv
		cam.rotate_object_local(Vector3.FORWARD, so.z)
	_update_blur()
	yaw = yaw0 + (yaw - yaw0 - abre - TAKEOFF_YAW * takeoff * takeoff_side)   # solo el giro de esquivar queda
	rotation = Vector3(eff_pitch, yaw, 0.0)
	_len = largo

## DESLIZAMIENTO CINEMATOGRÁFICO, a tiempo real: mientras el atleta va por el suelo la cámara baja casi a ras, en tres
## cuartos por el lado con más sitio, abre la lente, se inclina un poco y entran las barras de cine. No cambia el giro
## que lleva el jugador (el joystick sigue apuntando igual). Se apaga con Ajustes > Cámara cinematográfica a 0.
const CINE_FOV := 9.0
const CINE_GIRO := 0.07
const CINE_ATRAS := 1.75
const CINE_LADO := 1.35
const CINE_ALTO := 0.42
const CINE_BARRA := 0.085       # alto de cada barra (fracción de la pantalla)
func _cine_e() -> float:
	return smoothstep(0.0, 1.0, _cine) * minf(CameraDirector.fx(), 1.0)

func _desliza() -> bool:
	return player.state == PlayerController.State.SLIDE \
		or player.state == PlayerController.State.VAULT and String(player.vault.get("kind", "")) == "Rendija"

func _cine_mira(dt: float) -> void:
	var va := view == 0 and dt > 0.0 and CameraDirector.fx() > 0.01 and _desliza() and not sin_cine
	if sin_cine: _cine = 0.0
	if va and _cine <= 0.001:
		var c := player.global_position + Vector3.UP * 0.5
		var d := _cast(c, c + _cine_hueco(1.0))
		var i := _cast(c, c + _cine_hueco(-1.0))
		_cine_lado = director.shoulder_side if absf(d - i) < 0.1 else (1.0 if d > i else -1.0)
		_cine_lado = 1.0 if _cine_lado >= 0.0 else -1.0
	_cine = 0.0 if dt <= 0.0 else move_toward(_cine, 1.0 if va else 0.0, dt * (4.5 if va else 2.6))
	_pon_barras()

func _cine_hueco(lado: float) -> Vector3:
	var n := ObstacleSensor.flat(player.facing).normalized()
	return -n * CINE_ATRAS + n.cross(Vector3.UP) * CINE_LADO * lado + Vector3.UP * (CINE_ALTO - 0.5)

## Centro del cuerpo que se ve: tumbado en una rendija alta va por el hueco, y de pie algo por encima de la cadera
func _centro() -> Vector3:
	var alto := 0.5 if player.state == PlayerController.State.SLIDE else 1.0
	var c := player.global_position + Vector3.UP * alto
	if rig and rig.pivot:
		c.y = clampf(rig.pivot.global_position.y, player.global_position.y + 0.3, player.global_position.y + 1.7) if _desliza() else c.y
	_centro_y = lerpf(_centro_y, c.y - player.global_position.y, 1.0 - exp(-12.0 * maxf(get_process_delta_time(), 0.001)))
	return Vector3(c.x, player.global_position.y + _centro_y, c.z)

func _cine_plano(tr: Transform3D) -> Transform3D:
	var c := _centro()
	var h := _cine_hueco(_cine_lado)
	var libre := _cast(c, c + h)
	var e := _cine_e() * smoothstep(0.35, 0.7, libre)         # sin sitio al lado, se queda la cámara normal
	var pos := tr.origin.lerp(c + h * libre, e)
	var ojo := c - Vector3.UP * 0.05 + ObstacleSensor.flat(player.facing).normalized() * 0.35 - pos
	var b := tr.basis
	if ObstacleSensor.flat(ojo).length() > 0.12:
		b = b.slerp(Basis.looking_at(ojo, Vector3.UP), e)
	return Transform3D(b, pos)

func _pon_barras() -> void:
	var e := _cine_e()
	if _barras.is_empty():
		if e <= 0.0:
			return
		var capa := CanvasLayer.new()
		capa.layer = _blur_layer.layer if _blur_layer else 0
		add_child(capa)
		for i in 2:
			var q := ColorRect.new()
			q.color = Color.BLACK
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.anchor_right = 1.0
			capa.add_child(q)
			_barras.append(q)
	for i in 2:
		_barras[i].visible = e > 0.001
		_barras[i].anchor_top = 0.0 if i == 0 else 1.0 - CINE_BARRA * e
		_barras[i].anchor_bottom = CINE_BARRA * e if i == 0 else 1.0

## PASAR POR DEBAJO CON EL ATLETA. En una rendija, o resbalando bajo un muro alto, la cámara baja a la altura del hueco,
## lo cruza detrás de él y sube al otro lado: así nunca queda el muro en medio ni la cámara pegada a la pared.
const PASO_DETRAS := 1.75        # m por detrás del atleta
const PASO_FUERA := 0.4          # m pasada la otra cara del muro para volver a la cámara normal
func _paso_mira(dt: float) -> void:
	if view != 0 or dt <= 0.0:
		_paso = {}
		return
	var pp := player.global_position
	if _paso.is_empty():
		var v := player.vault
		if player.state == PlayerController.State.VAULT and String(v.get("kind", "")) == "Rendija":
			_paso = {"p0": v.p0, "n": v.dir, "a": float(v.front), "b": float(v.front) + float(v.depth), "y": (float(v.top_y) + float(v.alto)) * 0.5, "t": 0.0}
		elif player.state == PlayerController.State.SLIDE:
			var hacia := ObstacleSensor.flat(player.facing).normalized()
			for i in 9:                                       # el muro se ve venir: la cámara baja antes de llegar
				var alto := _bajo_muro(pp + hacia * (0.25 * i))
				if alto > 0.0:
					_paso = {"p0": pp, "n": hacia, "a": 0.25 * i - 0.2, "b": 0.25 * i + 0.2, "y": pp.y + alto * 0.5, "t": 0.0, "crece": true}
					break
		if _paso.is_empty():
			return
		_paso["w"] = 0.0
		_paso["x"] = minf((_cam_pos - (_paso.p0 as Vector3)).dot(_paso.n), -0.6) if _cam_pos != Vector3.INF else -3.0
	var n: Vector3 = _paso.n
	var x := (pp - (_paso.p0 as Vector3)).dot(n)
	if _paso.has("crece") and _bajo_muro(pp) > 0.0:
		_paso.b = maxf(float(_paso.b), x + 0.15)            # sigue debajo: el muro es así de grueso
	var fuera := player.state != PlayerController.State.VAULT and player.state != PlayerController.State.SLIDE
	if fuera:
		_paso.t = float(_paso.t) + dt
	# La cámara avanza por la línea del atleta y nunca retrocede; si él ya se ha parado al otro lado, termina de salir
	var meta := minf(maxf(x - PASO_DETRAS, float(_paso.b) + PASO_FUERA if fuera else -INF), x - 0.5)
	var c: float = _paso.x
	_paso.x = maxf(c, minf(lerpf(c, meta, 1.0 - exp(-14.0 * dt)), c + 11.0 * dt))
	yaw = lerp_angle(yaw, atan2(-n.x, -n.z), 1.0 - exp(-9.0 * dt))
	if float(_paso.x) >= float(_paso.b) + PASO_FUERA - 0.05 or float(_paso.t) > 0.7:
		_paso = {}

func _paso_cruza(tr: Transform3D, dt: float) -> Transform3D:
	var n: Vector3 = _paso.n
	var c: float = _paso.x
	var lejos := maxf(float(_paso.a) - c, c - float(_paso.b))          # m hasta el muro (negativo: dentro)
	var w := smoothstep(2.6, 0.7, lejos) if c < float(_paso.a) else 1.0
	_paso.w = w if c > float(_paso.a) - 0.3 else move_toward(float(_paso.w), w, 6.0 * dt)
	w = _paso.w
	var q: Vector3 = _paso.p0 + n * c
	q.y = float(_paso.y) + 0.35 * smoothstep(0.15, 1.2, lejos)
	var pos := tr.origin.lerp(q, w)
	var ojo := _centro() - pos
	var b := tr.basis
	if ObstacleSensor.flat(ojo).length() > 0.12:
		b = b.slerp(Basis.looking_at(ojo, Vector3.UP), w)
	return Transform3D(b, pos)

## Altura libre sobre los pies si hay encima un muro que llega más arriba de la cabeza (0: no lo hay).
func _bajo_muro(pie: Vector3) -> float:
	var sp := get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(pie + Vector3.UP * 0.1, pie + Vector3.UP * 1.5, 1, [player.get_rid()])
	var h := sp.intersect_ray(rq)
	if h.is_empty():
		return 0.0
	var pq := PhysicsPointQueryParameters3D.new()
	pq.position = pie + Vector3.UP * 2.1
	pq.collision_mask = 1
	pq.exclude = [player.get_rid()]
	return float(h.position.y) - pie.y if not sp.intersect_point(pq, 1).is_empty() else 0.0

## Espacio libre detrás del atleta hacia un hombro (fracción 0..1), para elegir el lado.
func _side_room(side: float) -> float:
	if player == null:
		return 1.0
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var from := player.global_position + Vector3.UP * 1.3
	return _cast(from, from + right * side * 0.9 + back * 1.6)

## Desenfoque de velocidad en los bordes y acabado de cine: una sola pasada (shaders/acabado.gdshader).
func _update_blur() -> void:
	if _acabado == null:
		return
	var amt := director.blur_amount() if view == 0 and filtros else 0.0
	if _lente_mat:
		var bn = _lente_mat.get_shader_parameter("bandas")
		amt *= 1.0 - clampf(float(bn) if bn != null else 0.0, 0.0, 1.0)      # con bandas de cine no: las emborronaría
	desenfoque = amt > 0.02
	var ma := _acabado.material as ShaderMaterial
	_acabado.visible = filtros and (Settings.acabado or desenfoque)
	ma.set_shader_parameter("etalonado", 1.0 if Settings.acabado else 0.0)
	ma.set_shader_parameter("mov", amt if desenfoque else 0.0)
	if not desenfoque:
		return
	var vp := get_viewport()
	var sz := vp.get_visible_rect().size if vp else Vector2(16, 9)
	var c := Vector2(0.5, 0.45)
	var chest := player.global_position + Vector3.UP * 1.1
	if not cam.is_position_behind(chest):
		c = cam.unproject_position(chest) / sz
	ma.set_shader_parameter("muestras", 4 if Settings.is_mobile() else 6)
	ma.set_shader_parameter("centro", c)
	ma.set_shader_parameter("aspecto", sz.x / maxf(sz.y, 1.0))

## Lado del plano de despegue: el que tenga más hueco libre detrás del atleta.
func side_for_takeoff() -> float:
	if player == null:
		return 1.0
	var from := player.global_position + Vector3.UP * 1.2
	var l := _cast_dir(from, pitch, _len, yaw - TAKEOFF_YAW)
	var r := _cast_dir(from, pitch, _len, yaw + TAKEOFF_YAW)
	return 1.0 if r >= l else -1.0

## MORTAL DE CINE: al despegar la cámara se abre en arco hacia tres cuartos, baja y cierra lente mirando al cuerpo entero; acompaña el
## vuelo y vuelve sola a la espalda al caer. A velocidad real, sin corte ni primer plano, y sin tocar el giro del jugador (`yaw`):
## el joystick apunta igual antes, durante y después. Encadenando mortales se queda por el mismo lado.
const MORTAL_ABRE := {"side": 0.6}       # rad; el lateral gira de frente: con menos arco ya se ve entero
const MORTAL_ARCO := 1.15
const MORTAL_INCLINA := 0.12              # la lente a la altura del pecho, casi horizontal: el cuerpo se recorta contra el horizonte
const MORTAL_FOV := -9.0
const MORTAL_LARGO := 3.15
const MORTAL_CUADRO := Vector2(0.5, 0.42)
const MORTAL_LADEA := 0.045
var en_comp := false                      # competitivo: la cámara no se mueve, igual para todos
var _mortal := 0.0
var _mortal_v := 0.0
var _mortal_arco := 0.0
var _mortal_queda := 0.0

func empieza_mortal(estilo: String) -> void:
	if view != 0 or not Settings.flip_cine or CameraDirector.fx() < 0.01 or manual_timer < 0.6 or not _vuelta.is_empty(): return
	var a: float = MORTAL_ABRE.get(estilo, MORTAL_ARCO)
	if absf(_mortal) > 0.15:                       # ya está abierta: mismo lado
		_mortal_queda = 0.12
		return
	var de := player.global_position + Vector3.UP * 1.2
	for k: float in [1.0, 0.6]:                    # si no cabe el arco entero, uno más corto; si tampoco, no hay plano
		var mejor := 0.0
		var lado := 0.0
		for l: float in [director.shoulder_side, -director.shoulder_side]:
			var sg := 1.0 if l >= 0.0 else -1.0
			var hueco := minf(_cast_dir(de, pitch, _len, yaw + a * k * sg), _cast_dir(de, pitch, _len, yaw + a * k * sg * 0.5))
			if hueco > mejor + 0.3:
				mejor = hueco
				lado = sg
		if mejor > _len * 0.85:
			_mortal_arco = a * k * lado
			_mortal_queda = 0.12
			return

func _mortal_mira(dt: float) -> void:
	if not en_comp and player.jump_load > 0.0 and player.jump_flip != "jump" and _mortal_queda <= 0.0 and dt > 0.0:
		empieza_mortal(player.jump_flip)            # ya en la flexión: cuando despega, la cámara viene moviéndose
	if view != 0 or dt <= 0.0 or manual_timer < 0.05:
		if view != 0 or dt <= 0.0:
			_mortal = 0.0
			_mortal_v = 0.0
		_mortal_queda = 0.0
		if view != 0 or dt <= 0.0: return
	var volando := player.state == PlayerController.State.AIR and player.tricks.active
	if not volando: _mortal_queda = maxf(_mortal_queda - dt, 0.0)
	var va := _mortal_queda > 0.0
	var m := _damp_f(_mortal, 1.0 if va else 0.0, _mortal_v, 0.27 if va else 0.45, dt)
	_mortal = m[0]
	_mortal_v = m[1]

## Gira la lente para que el punto de mira caiga en frame_target de la pantalla.
func _apply_framing(dt: float) -> void:
	var cuadro := frame_target.lerp(MORTAL_CUADRO, _mortal)
	_frame = cuadro if dt <= 0.0 else _frame.lerp(cuadro, 1.0 - exp(-lerpf(4.0, 9.0, _mortal) * dt))
	if _frame.distance_to(Vector2(0.5, 0.5)) < 0.002:
		return
	var vp := get_viewport()
	var sz := vp.get_visible_rect().size if vp else Vector2(16, 9)
	var aspect := sz.x / maxf(sz.y, 1.0)
	var ht := tan(deg_to_rad(cam.fov) * 0.5)
	var ndc := Vector2((_frame.x - 0.5) * 2.0, (_frame.y - 0.5) * 2.0)
	# Atleta a la izquierda (ndc.x < 0): la lente gira a la derecha. Atleta arriba: la lente baja.
	# Giro horizontal sobre la VERTICAL DEL MUNDO (no sobre el eje de la lente, que va inclinado
	# hacia abajo): así el horizonte nunca se tuerce hacia los lados
	var xf := cam.global_transform
	xf.basis = Basis(Vector3.UP, atan(ndc.x * ht * aspect)) * xf.basis
	cam.global_transform = xf
	cam.rotate_object_local(Vector3.RIGHT, atan(ndc.y * ht))

## El punto desde el que se mide no puede quedar rozando una pared: corriendo pegado a un muro, la bola del barrido empezaba ya
## en contacto, el barrido devolvía cero y la cámara se metía en la cabeza del atleta. Se aparta unos centímetros del muro.
const DESPEGA := 0.08
var _roce: PhysicsShapeQueryParameters3D
func _despega(from: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null: return from
	if _roce == null:
		var bola := SphereShape3D.new()
		bola.radius = COLL_RADIUS + DESPEGA
		_roce = PhysicsShapeQueryParameters3D.new()
		_roce.shape = bola
		_roce.collision_mask = 1 | 2
	_roce.exclude = _query.exclude
	for _i in 3:                               # en un rincón tocan dos o tres caras
		_roce.transform = Transform3D(Basis(), from)
		var info := space.get_rest_info(_roce)
		if info.is_empty() or _thin_shape(info): break
		var n: Vector3 = info.normal
		var hueco := (from - (info.point as Vector3)).dot(n)
		if hueco >= COLL_RADIUS + DESPEGA - 0.002: break
		from += n * (COLL_RADIUS + DESPEGA - hueco)
	return from

## Distancia libre en la dirección de la órbita (giro y, inclinación p).
func _cast_dir(from: Vector3, p: float, length: float, y: float, q: PhysicsShapeQueryParameters3D = null) -> float:
	var dir := Basis.from_euler(Vector3(p, y, 0.0)) * Vector3(0, 0, 1)
	return length * _cast(from, from + dir * length, q)

## Cuerpos que no apartan la cámara (cascotes: quien los pone se ocupa de que no tapen).
func ignora(rids: Array[RID]) -> void:
	var ex: Array[RID] = [player.get_rid()]
	ex.append_array(rids)
	_query.exclude = ex
	_soft_query.exclude = ex.duplicate()

## Fracción libre de un barrido con esfera de a hasta b (1 = sin obstáculos).
func _cast(a: Vector3, b: Vector3, q: PhysicsShapeQueryParameters3D = null) -> float:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return 1.0
	if q == null:
		q = _query
	q.transform = Transform3D(Basis(), a)
	q.motion = b - a
	var r := space.cast_motion(q)
	if r.size() == 0 or float(r[0]) >= 1.0:
		return 1.0
	# Barras, vallas y farolas finas no apartan la cámara: se ve el cuerpo a través de ellas (antes,
	# soltándose de una barra, la cámara chocaba con la propia barra y se metía dentro del cuerpo)
	var orig := q.exclude
	var ex := orig.duplicate()
	for _i in 3:
		q.transform = Transform3D(Basis(), a + (b - a) * float(r[1]))
		var info := space.get_rest_info(q)
		if info.is_empty() or not _thin_shape(info):
			break
		ex.append(info.rid)
		q.exclude = ex
		q.transform = Transform3D(Basis(), a)
		r = space.cast_motion(q)
		if r.size() == 0 or float(r[0]) >= 1.0:
			r = [1.0, 1.0]
			break
	q.exclude = orig
	q.transform = Transform3D(Basis(), a)
	return float(r[0]) if r.size() > 0 else 1.0

## Forma fina como un palo (barra, tubo de valla, farola): dos de sus medidas por debajo de 20 cm.
static func _thin_shape(info: Dictionary) -> bool:
	var rid: RID = info.get("rid", RID())
	if not rid.is_valid():
		return false
	var sh := PhysicsServer3D.body_get_shape(rid, int(info.get("shape", 0)))
	if not sh.is_valid():
		return false
	var data: Variant = PhysicsServer3D.shape_get_data(sh)
	match PhysicsServer3D.shape_get_type(sh):
		PhysicsServer3D.SHAPE_BOX:
			var he: Vector3 = data
			var small := int(he.x < 0.1) + int(he.y < 0.1) + int(he.z < 0.1)
			if small >= 2:
				return true
			# Postes y columnas estrechas (hasta ~70 cm de lado y más altos que anchos): la cámara no
			# se mete en la espalda del atleta por un poste que queda detrás; se ve a través
			var bt: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
			var st: Transform3D = PhysicsServer3D.body_get_shape_transform(rid, int(info.get("shape", 0)))
			var basis: Basis = (bt.basis * st.basis).orthonormalized()
			var up: Vector3 = basis.inverse() * Vector3.UP
			var ax := 1 if absf(up.y) > 0.9 else (0 if absf(up.x) > 0.9 else (2 if absf(up.z) > 0.9 else -1))
			if ax < 0:
				return false
			var tall: float = he[ax]
			var w1: float = he[(ax + 1) % 3]
			var w2: float = he[(ax + 2) % 3]
			return w1 < 0.36 and w2 < 0.36 and tall > maxf(w1, w2) * 1.5
		PhysicsServer3D.SHAPE_CYLINDER, PhysicsServer3D.SHAPE_CAPSULE:
			return float((data as Dictionary).get("radius", 1.0)) < 0.1
	return false

## Inclinación de reposo según la altura elegida (más alta = algo más cenital).
func _rest_pitch() -> float:
	return BASE_PITCH - (Settings.camera_height - 1.0) * 0.35

# --- Muelles críticamente amortiguados (sin rebote: llegan suaves y no se pasan) ---

static func _damp_f(cur: float, target: float, vel: float, smooth: float, dt: float) -> Array:
	var omega := 2.0 / maxf(smooth, 0.0001)
	var x := omega * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - target
	var temp := (vel + omega * change) * dt
	return [target + (change + temp) * e, (vel - omega * temp) * e]

static func _damp_v(cur: Vector3, target: Vector3, vel: Vector3, smooth: float, dt: float) -> Array:
	var omega := 2.0 / maxf(smooth, 0.0001)
	var x := omega * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - target
	var temp := (vel + omega * change) * dt
	return [target + (change + temp) * e, (vel - omega * temp) * e]

func _damp_angle(cur: float, target: float, smooth: float, dt: float) -> float:
	var t2 := cur + angle_difference(cur, target)
	var r := _damp_f(cur, t2, _yaw_vel, smooth, dt)
	_yaw_vel = r[1]
	return r[0]

## ENTRADA DE HÉROE: plano bajo y de frente con objetivo largo, que se acerca despacio mientras aguanta la pose y vuelve
## detrás del atleta al levantarse. Solo mueve la imagen: el rumbo del joystick (camera_yaw) no cambia.
const HEROE_FOV := 30.0
var _heroe_w := 0.0
var _heroe_t := 0.0
var _heroe_eje := Vector3.FORWARD
var _caida_cw := 0.0
var _caida_t := 0.0
const CAIDA_PLANO := 1.7      # s de primer plano por delante al empezar a caer
const CAIDA_GIRO := 1.1       # s que tarda en rodearlo hasta la cámara de juego
var _heroe_suelo := 0.0
var _heroe_en := 0.0
var _heroe_hundido := 0.0
var _heroe_ult := Vector3.ZERO         # dónde estaba la cámara en el último fotograma de la clavada
var _heroe_obj := Vector3.ZERO
var _heroe_lente := HEROE_FOV
var _relleno: OmniLight3D
func _plano_heroe(dt: float) -> void:
	if _lente_mat:
		var tam := get_viewport().get_visible_rect().size
		_lente_mat.set_shader_parameter("aspecto", tam.x / maxf(tam.y, 1.0))
		_lente_mat.set_shader_parameter("bandas", smoothstep(0.0, 1.0, _heroe_w))
	_luz_personaje()
	var cl: RefCounted = player.caida_l
	var pp := player.get_global_transform_interpolated().origin
	# CAÍDA LIBRE: la cámara cae con él, encima y algo detrás, mirándolo contra el vacío (no se queda atrás a 22 m/s)
	var cayendo: bool = (cl.activa or cl.heroe) and player.state == PlayerController.State.AIR      # también en la entrada de héroe: el barrido parte de cerca, no de 30 m atrás
	_caida_cw = move_toward(_caida_cw, 1.0 if cayendo else 0.0, dt / (0.6 if cayendo else 0.35))
	_caida_t = _caida_t + dt if cayendo and cl.activa else (0.0 if not cayendo else _caida_t)
	if _caida_cw > 0.0:
		var cw := smoothstep(0.0, 1.0, _caida_cw)
		var atras := Vector3(sin(yaw), 0.0, cos(yaw))
		var lado := atras.cross(Vector3.UP).normalized()
		var ojo := pp + Vector3.UP * 0.9
		# PRIMER PLANO DE PICADO: al echarse a caer la cámara lo recibe de cerca, por delante y algo por debajo, con el
		# horizonte ladeado y el mundo al fondo; luego lo rodea hasta quedarse detrás y arriba, cerca, para ver adónde cae.
		var u := smoothstep(CAIDA_PLANO, CAIDA_PLANO + CAIDA_GIRO, _caida_t)
		var de_cara := (-atras * 1.55 + lado * 1.55 + Vector3.UP * 0.12)      # a la altura de su cara: se le ve el rostro y, detrás, el mundo al que cae
		var de_juego := (atras * 2.1 + lado * 0.5 + Vector3.UP * lerpf(1.7, 2.5, float(cl.cabeza)))
		var o := de_cara.normalized().slerp(de_juego.normalized(), u) * lerpf(de_cara.length(), de_juego.length(), u)
		var p3 := cam.global_position.lerp(ojo + o, cw)
		p3 = ojo + (p3 - ojo) * maxf(_cast(ojo, p3), 0.35)      # no se mete en el edificio del que se acaba de saltar
		var techo := (Vector3.UP + lado * lerpf(0.26, 0.10, u)).normalized()      # horizonte ladeado, como rodado desde otro paracaidista
		var cara := ojo                              # en el primer plano el eje óptico va a su cara, no al bulto del cuerpo
		if rig and rig.human and rig.human.skeleton:
			var hb: int = rig.human.skeleton.find_bone("Head")
			if hb >= 0: cara = (rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(hb)).origin
		cara = ojo.lerp(cara, 0.8)
		cam.global_transform = Transform3D(Basis.IDENTITY, p3).looking_at(cara.lerp(pp + Vector3.UP * 0.75, u), techo)      # siempre lo mira a él: nunca se queda con el cielo
		cam.fov = lerpf(cam.fov, lerpf(40.0, 50.0, u), cw)
	var en: bool = player.state == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe"
	var entra: bool = cl.heroe and player.state == PlayerController.State.AIR
	var aguanta: bool = entra or (en and BodyRig.heroe_t(player.skill) < 1.42)
	if aguanta and _heroe_w <= 0.0:
		_heroe_eje = ObstacleSensor.flat(player.facing).normalized()
		_heroe_t = 0.0
	if entra:
		var gy: float = player.sensor.ground_below(pp)
		_heroe_suelo = gy if gy > -1e6 else pp.y
	elif en: _heroe_suelo = pp.y
	if aguanta: _barre = false
	elif _heroe_w > 0.0 and not _barre: _barre_empieza(pp)
	var prisa: bool = player.state == PlayerController.State.AIR or player.speed() > 1.5      # ya se va: el barrido se da prisa, sin cortarse
	_barre_v = move_toward(_barre_v, 1.0 if prisa else BARRIDO, dt * 3.0)
	_heroe_w = move_toward(_heroe_w, 1.0 if aguanta else 0.0, dt / (0.6 if aguanta else _barre_v))
	if _heroe_w <= 0.0:
		_cara_cerca = false
		_barre = false
		return
	if _barre:
		_barrido(pp, 1.0 - _heroe_w)
		return
	_heroe_t += dt
	var w := smoothstep(0.0, 1.0, _heroe_w)
	_heroe_en = move_toward(_heroe_en, 1.0 if en else 0.0, dt / (0.2 if en else 0.4))      # llega abajo a la vez que él: la mano y los pies no se salen por la banda
	var ya := smoothstep(0.0, 1.0, _heroe_en)
	# mientras cae, la cámara baja con él (un palmo por debajo, mirándolo desde abajo) y se queda en el suelo cuando él llega
	var pie := Vector3(pp.x, maxf(_heroe_suelo, pp.y - 1.7), pp.z)
	var izq := -_heroe_eje.cross(Vector3.UP).normalized()
	var hundido := clampf((rig.body_drop if rig else 0.0) / 0.7, 0.0, 1.0) * ya
	_heroe_hundido = hundido
	var lejos := lerpf(5.3, lerpf(3.9, 3.3, smoothstep(0.0, 2.0, _heroe_t)) + 1.1 * (1.0 - hundido), ya)      # de cuerpo entero cayendo; primer plano y travelling lento al clavar
	var desde := pie + _heroe_eje * lejos * 0.95 + izq * lejos * lerpf(0.3, 0.06, ya) + Vector3.UP * lerpf(1.3, 0.42, ya)
	# encuadra el cuerpo que hay, no un punto fijo: al clavar el centro baja con la cadera y se va hacia la pierna estirada (la izquierda);
	# al levantarse vuelve a subir con él
	var mira := Vector3(pp.x, maxf(pp.y, _heroe_suelo) + lerpf(0.95, 0.34, hundido), pp.z) + izq * 0.24 * hundido
	# clavado, se acerca un poco a su cara: se le ve mirar a la cámara
	var acerca: float = rig.cara_heroe if rig else 0.0
	if acerca > 0.0 and rig.human and rig.human.skeleton:
		var hb: int = rig.human.skeleton.find_bone("Head")
		var cara: Vector3 = (rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(hb)).origin + Vector3.UP * 0.05
		var q := smoothstep(0.0, 1.0, acerca)
		mira = mira.lerp(cara, 0.20 * q)
		var al := -(rig.joints.neck as Node3D).global_basis.z
		al = Vector3(al.x, 0.0, al.z).normalized()
		desde = desde.lerp(cara + al * 2.75 - Vector3.UP * 0.16, q)
	# se levanta de cuerpo entero, con los pies en cuadro hasta que los planta; entonces la cámara avanza hacia la cara
	var ht := BodyRig.heroe_t(player.skill) if en else 0.0
	var erguido := smoothstep(0.66, 0.90, ht)
	_cara_cerca = ht > 1.06
	if erguido > 0.0:
		var va := smoothstep(1.06, 1.42, ht)
		var cabeza := pp + Vector3.UP * 1.68
		if rig and rig.human and rig.human.skeleton:
			cabeza.y = (rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("Head"))).origin.y
		mira = mira.lerp((pp + Vector3.UP * 0.90).lerp(cabeza - Vector3.UP * 0.10, smoothstep(0.0, 0.7, va)), erguido)      # sube antes de acercarse: la cabeza no se sale
		desde = desde.lerp(pp + _heroe_eje * lerpf(5.7, 2.3, va) + izq * lerpf(0.9, 0.45, va) + Vector3.UP * lerpf(0.55, 1.30, va), erguido)
	# de detrás a delante rodeándolo, no atravesándolo: se interpola el ángulo alrededor del atleta
	var a0 := cam.global_position - mira
	var a1 := desde - mira
	var ang := Vector2(a0.x, a0.z).angle_to(Vector2(a1.x, a1.z))
	var d := Vector2(a0.x, a0.z).rotated(ang * w).normalized() * lerpf(Vector2(a0.x, a0.z).length(), Vector2(a1.x, a1.z).length(), w)
	var pos2 := mira + Vector3(d.x, lerpf(a0.y, a1.y, w), d.y)
	var obj := mira                              # el eje óptico no suelta al atleta en ningún fotograma del barrido
	cam.global_transform = Transform3D(Basis.IDENTITY, pos2).looking_at(obj, Vector3.UP)
	cam.fov = lerpf(cam.fov, HEROE_FOV, w)
	# manos y pies enteros dentro de las bandas (miden un 13 % cada una) hasta que están plantados: si algo asoma por abajo, la cámara baja lo justo
	if rig and rig.human and rig.human.skeleton and en:
		var sk: Skeleton3D = rig.human.skeleton
		var inv := cam.global_transform.affine_inverse()
		var tv := tan(deg_to_rad(cam.fov) * 0.5)
		var bajo := 0.0
		for bn in ["ball_l", "ball_r", "foot_l", "foot_r", "hand_l", "hand_r"]:
			var l := inv * ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bn))).origin - Vector3.UP * 0.07)
			if l.z < -0.1: bajo = minf(bajo, l.y / -l.z / tv)
		var sobra := clampf(-0.58 - bajo, 0.0, 0.5) * tv * w * (1.0 - smoothstep(1.02, 1.20, ht))
		cam.rotate_object_local(Vector3.RIGHT, -atan(sobra))
	_heroe_ult = cam.global_position
	_heroe_obj = mira
	_heroe_lente = cam.fov

## BARRIDO DE SALIDA de la clavada: desde la cara, la cámara baja casi al suelo, lo rodea de izquierda a derecha mirándolo desde
## abajo y sube por detrás hasta el sitio de siempre.
const BARRIDO := 1.9                 # s
var _barre := false
var _barre_v := BARRIDO
var _barre_ang := 0.0
var _barre_gira := 0.0               # rad que le quedan hasta quedar detrás, siempre hacia el mismo lado
var _barre_r := 2.3
var _barre_y := 1.3
var _barre_mira := 1.5
var _barre_fov := HEROE_FOV
func _barre_empieza(pp: Vector3) -> void:
	_barre = true
	_barre_v = BARRIDO
	var d := _heroe_ult - pp
	_barre_ang = atan2(d.z, d.x)
	_barre_r = Vector2(d.x, d.z).length()
	_barre_y = d.y
	_barre_mira = clampf(_heroe_obj.y - pp.y, 0.3, 1.8)
	_barre_fov = _heroe_lente
	# de izquierda a derecha en pantalla: la cámara se va hacia su propia derecha
	var der := Vector3.UP.cross(d * Vector3(1, 0, 1))
	var sg := signf(Vector2(d.x, d.z).angle_to(Vector2(der.x, der.z)))
	var g := cam.global_position - pp
	_barre_gira = sg * wrapf(angle_difference(_barre_ang, atan2(g.z, g.x)) * sg, 0.35, TAU + 0.35)

func _barrido(pp: Vector3, x: float) -> void:
	var juego := cam.global_transform
	var g := juego.origin - pp
	_barre_gira += angle_difference(_barre_ang + _barre_gira, atan2(g.z, g.x))      # si giras la cámara o corres, el final se mueve contigo
	var u := x * x * x * (x * (x * 6.0 - 15.0) + 10.0)
	var abajo := smoothstep(0.0, 0.34, x) * (1.0 - smoothstep(0.58, 1.0, x))
	var fin := smoothstep(0.5, 1.0, x)
	var a := _barre_ang + _barre_gira * u
	var r := lerpf(lerpf(_barre_r, 2.9, smoothstep(0.0, 0.4, x)), Vector2(g.x, g.z).length(), fin)
	var y := lerpf(lerpf(_barre_y, g.y, fin), 0.24, abajo)
	var pos := pp + Vector3(cos(a) * r, y, sin(a) * r)
	var gy: float = player.sensor.ground_below(Vector3(pos.x, maxf(pos.y, pp.y + 0.9), pos.z))
	if gy > pp.y - 1.0: pos.y = maxf(pos.y, gy + 0.2)
	var ojo := pp + Vector3.UP * 0.95
	pos = ojo + (pos - ojo) * maxf(_cast(ojo, pos), 0.35)
	var mira := pp + Vector3.UP * lerpf(_barre_mira, 1.0, smoothstep(0.0, 0.34, x))
	cam.global_transform = Transform3D(Basis.IDENTITY, pos).looking_at(mira, Vector3.UP)
	cam.global_basis = cam.global_basis.slerp(juego.basis.orthonormalized(), smoothstep(0.62, 1.0, x)).orthonormalized()
	cam.fov = lerpf(lerpf(_barre_fov, 46.0, smoothstep(0.0, 0.4, x)), cam.fov, fin)

## EL ATLETA SIEMPRE EN CUADRO: pase lo que pase en un plano (barridos, órbitas, caídas a 20 m/s), si el pecho del atleta
## queda fuera de la zona segura de la imagen o detrás de la cámara, el eje óptico gira lo justo para devolverlo dentro.
const CUADRO_SEGURO := 0.72               # fracción del medio campo (vertical y horizontal) que puede ocupar
## Única excepción: un plano que enfoca a propósito otra cosa (un enemigo, algo que se acerca). Ese plano lo pone a true
## mientras dura y lo devuelve a false al acabar.
var otro_objetivo := false
var _cara_cerca := false               # primer plano de la cara en la clavada: el pecho puede quedar abajo
func _no_lo_pierde() -> void:
	if _cara_cerca: return
	# los planos que enseñan el camino (laberintos, pruebas, intros) usan su propia cámara: si la del juego no es la activa, no se toca
	if view != 0 or player == null or otro_objetivo or not cam.current: return
	var pecho := player.get_global_transform_interpolated().origin + Vector3.UP * lerpf(0.9, 0.45, _heroe_hundido * _heroe_w)      # clavado en el suelo el pecho está a medio metro
	var loc := cam.global_transform.affine_inverse() * pecho
	var ty := tan(deg_to_rad(cam.fov) * 0.5) * CUADRO_SEGURO * lerpf(1.0, 0.6, _heroe_w)      # con bandas de cine, menos alto útil
	var tam := get_viewport().get_visible_rect().size
	var tx := ty * tam.x / maxf(tam.y, 1.0)
	if loc.z < -0.05 and absf(loc.x) <= -loc.z * tx and absf(loc.y) <= -loc.z * ty: return
	var lejos := maxf(loc.length(), 0.2)
	var dentro := Vector3(clampf(loc.x, -lejos * tx, lejos * tx), clampf(loc.y, -lejos * ty, lejos * ty), -lejos).normalized()      # donde debe verse
	var q := Quaternion(dentro, loc.normalized())      # gira la cámara para que esa dirección apunte al pecho
	cam.global_basis = (cam.global_basis * Basis(q)).orthonormalized()

## LUZ DE PERSONAJE: una luz suave que viaja con la cámara y solo alumbra al atleta (capa 2), no al escenario. Sin ella, a
## contraluz o a la sombra la cara se queda negra y no se le reconoce. Sin sombras propias: en móvil cuesta una luz simple.
const CAPA_ATLETA := 2
var _relleno_n := 0
func _luz_personaje() -> void:
	if _relleno == null:
		_relleno = OmniLight3D.new()
		_relleno.shadow_enabled = false
		_relleno.omni_range = 9.0
		_relleno.omni_attenuation = 0.6
		_relleno.light_color = Color(1.0, 0.95, 0.88)
		_relleno.light_specular = 0.2
		_relleno.light_cull_mask = CAPA_ATLETA
		_relleno.position = Vector3(0.8, 0.5, 0.3)
		cam.add_child(_relleno)
	_relleno_n -= 1
	if _relleno_n <= 0 and rig:                       # la ropa y el modelo se rehacen: se vuelve a marcar de vez en cuando
		_relleno_n = 45
		for m in rig.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).layers |= CAPA_ATLETA
	_relleno.visible = view == 0
	_relleno.light_energy = lerpf(float(OS.get_environment("LUZ_P")) if OS.get_environment("LUZ_P") != "" else 1.05, 1.5, smoothstep(0.0, 1.0, _heroe_w))
