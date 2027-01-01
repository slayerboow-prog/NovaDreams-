class_name BodyRig
extends Node3D
## Personaje 3D estilizado construido por código (sin assets externos) y animado
## de forma procedural a partir del estado físico del PlayerController:
## ciclo de carrera ligado a la velocidad real, poses de vault, wall run, colgado,
## agrupado/abierto en acrobacias, recepción, rodar y caída.
## La rotación de acrobacias se aplica en `pivot` (centro de masas).

signal footstep(strength: float)

const COM_HEIGHT := 0.95

var player: PlayerController
var pivot: Node3D
var body: Node3D
var joints := {}
var wrists := {}                   # muñecas (la mano cuelga de ellas)
const WRIST_Y := 0.262
const WRIST_MAX := 1.4             # flexión máxima de la muñeca (~80°)
var pose := {}            # rotación actual por articulación
var phase := 0.0
var body_drop := 0.0
var _tilt := Basis()
var _yaw := 0.0
var _serial := -1
var _prev_spd := 0.0
var grab_w := 0.0                 # agrupado: cuánto se agarran las manos a las espinillas (IK)
const GRAB_RATE := 7.0
var _grab_s := 0.0
var _wrap_s := 0.0
var wrap_w := 0.0                 # tirabuzón: brazos cruzados pegados al pecho (IK)
const GRAB_KINDS := ["back", "front", "side", "gainer", "chutada"]
var _retro := 0.0
var _ult_manos := {}                    # lo último que empujaba: al soltar, el cuerpo se incorpora sin tirón                 # cuánto se queda atrás el cuerpo al empujar una piedra
var _accel := 0.0                 # aceleración suavizada (inclinación al arrancar/frenar)
# Apoyos (IK): punto del suelo donde está plantada cada mano/pie y peso del apoyo
var plants := {}
var contact_w := {"hl": 0.0, "hr": 0.0, "fl": 0.0, "fr": 0.0}
var ground_y := 0.0
var ik_enabled := true
const ARM_L1 := 0.29
const ARM_L2 := 0.28
const HAND_R := 0.055
const LEG_L1 := 0.43
const LEG_L2 := 0.45
const PUNTERA := 0.15                    # del tobillo a la puntera
const SOLE := 0.05

# Paleta de identidad propia: sudadera turquesa, pantalón carbón, zapatillas naranja.
# Sudadera negra sin mangas con capucha y logo blanco, jogger cargo negro con franjas blancas,
# muñequeras y zapatillas negras con suela blanca
const COL_HOODIE := Color(0.075, 0.075, 0.085)
const COL_HOODIE_DARK := Color(0.045, 0.045, 0.05)
const COL_PANTS := Color(0.065, 0.065, 0.075)
const COL_PANTS_DARK := Color(0.04, 0.04, 0.045)
const COL_SKIN := Color(0.8, 0.58, 0.44)
const COL_SKIN_DARK := Color(0.68, 0.47, 0.35)
const COL_HAIR := Color(0.05, 0.04, 0.035)
const COL_EYE := Color(0.08, 0.07, 0.07)
const COL_SHOES := Color(0.07, 0.07, 0.08)
const COL_STRIPE := Color(0.92, 0.92, 0.9)
const COL_SOLE := Color(0.95, 0.95, 0.92)
const COL_CAP := Color(0.95, 0.95, 0.92)

## Capturas de movimiento reales (CMU) que sustituyen a la animación hecha a mano.
const MOCAP_FLIPS := {"back": "res://assets/mocap/backflip.json", "chutada": "res://assets/mocap/mixamo_flip_kick.json",
	"front": "res://assets/mocap/mixamo_front_flip.json",
	"back_tuck": "res://assets/mocap/cmu_back_tuck.json",       # CMU 88_05: backflip agrupado (variación)
	"webster": "res://assets/mocap/cmu_webster.json"}           # CMU 85_06: mortal adelante con patada
const MOCAP_ROLL := "res://assets/mocap/mixamo_roll.json"
var roll_clip: MocapClip
## Zambullida con voltereta (Mixamo «Jump Over»): vuelo del dive (16→42) y voltereta (42→58)
const MOCAP_DIVE := "res://assets/mocap/mixamo_dive_roll.json"
var dive_clip: MocapClip
## Mortal adelante: variación clásica (agrupado, manos a las espinillas) o la de Mixamo, al azar
var front_mixamo_chance := 0.5
var _front_mix := false
var _back_alt := false                    # este backflip usa la segunda captura (agrupado, CMU 88_05)
var fija_captura := -1                   # pruebas: 0 o 1 fija cuál de las dos capturas usa el backflip
var _fv_air := 99.0
var _var_rng := RandomNumberGenerator.new()
var use_mixamo := true                    # clips de Mixamo (chutada, mortal adelante, voltereta)
## Salto corriendo de captura real (CMU 127_25, tools/mocap/make_jumps.py): la forma del cuerpo
## sigue el progreso real del vuelo (tiempo en el aire / tiempo total), sirva para la altura que sea
const MOCAP_RUN_JUMP := "res://assets/mocap/run_jump.json"
## Variaciones del salto corriendo (Mixamo): en cada salto se elige una al azar
const MOCAP_RUN_JUMP_VARIANTS := ["res://assets/mocap/mixamo_run_jump_4.json"]
## Pasavallas (speed vault) y mariposa capturados (Mixamo "Jumping_2" y "Jumping_3")
var speed_vault_clip: MocapClip
var bar_swing_clip: MocapClip            # balanceo en barra (Mixamo "Run_And_Swing")
var butterfly_clip: MocapClip
## Peso de la captura sobre la pose del pasavallas (el resto evita rozar el obstáculo)
var speed_vault_mocap_w := 0.7
## Más capturas de Mixamo: voltereta al caer de altura, recepción dura, caída larga, salto desde
## pared y posturas de reposo (se alternan con fundido)
var fall_roll_clip: MocapClip
var hard_clip: MocapClip
var falling_clip: MocapClip
var wall_jump_clip: MocapClip
var idle_clips: Array[MocapClip] = []
## Frenada al dejar de correr (dos variaciones): se dispara al pasar de correr a casi parado
var stop_clips: Array[MocapClip] = []
var _stop_clip: MocapClip
var _stop_t := -1.0
var _prev_speed := 0.0
var run_jump_clips: Array[MocapClip] = []
var _rj_clip: MocapClip
var _rj_air := 99.0
var fija_salto := -1                      # pruebas: qué captura del salto trotando se usa
var _rj_rng := RandomNumberGenerator.new()
const MOCAP_CLIMB := "res://assets/mocap/ual_climb.json"
const MOCAP_SLIDE := "res://assets/mocap/ual_slide.json"   # slide (Quaternius UAL 2, CC0)
var slide_tilt := 0.5                       # escala del giro de la pelvis de la captura
var slide_drop_max := 0.85               # sentado en el suelo, tronco ~45° atrás
var slide_clip: MocapClip
var _desliza := 0.0                      # pierna que se dobla al deslizarse (+1 la derecha)
var cartwheel_clip: MocapClip            # rueda real (CMU 90_02)
const CARTWHEEL_SIDE := 1.0              # lado hacia el que gira la captura (dir.roll)
var cartwheel_w := 0.55                  # peso de la captura sobre la pose propia de la rueda
var climb_clip: MocapClip
var run_jump_clip: MocapClip
const MOCAP_PREP := 30.0                  # fotogramas de la captura que dura la flexión antes de despegar
var mocap := {}                           # tipo de mortal -> MocapClip
var mocap_active := ""                    # clip que manda en la pose este fotograma
var vault_mocap := false
var bar_swing_pitch_sign := 1.0             # sentido del balanceo (piernas hacia delante)                  # el vault de este fotograma usa una captura mezclada
var _force_blend := 0.0
var _prep_cabeza := 0.0
var _st_piernas := -1                    # estado del fotograma anterior (para soltar el pie de apoyo sin tirón)
var _mocap_recent := 0.0                  # tras una captura, la pose siguiente entra deprisa (sin arrastrar la pierna)
## Cambio de pose fuente (carrera → flexión → mortal → recepción…): durante unas centésimas la
## pose nueva entra con el muelle normal en vez de "casi al instante", para que brazos y piernas
## no salten 50° de un fotograma al siguiente al cambiar de captura.
const SOURCE_SWITCH_TIME := 0.14
const SOURCE_SWITCH_BLEND := 15.0
var _prev_source := ""
var _source_switch_t := 0.0
## Andar y correr de captura real (CMU, tools/mocap/make_locomotion.py): un ciclo de zancada de
## cada uno que se mezcla según la velocidad (andar → trotar → correr → esprintar)
const LOCOMOTION := "res://assets/mocap/locomotion.json"
var loco := {}                            # "walk"/"run" -> {"q": Array[Dictionary joint->Quaternion], "bob": PackedFloat32Array, "speed"}
var run_bob := 0.0                        # sube-baja del cuerpo en la zancada (m, + = más alto)

func setup(p: PlayerController) -> void:
	# El BodyRig ya suaviza él mismo la posición entre pasos de física (_follow_interpolated). Si el motor interpola también al
	# jugador, Godot 4.5 suma las dos cosas y el cuerpo se dibuja hasta 8 cm fuera de su sitio (manos lejos de la barra, pulsera suelta).
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player = p
	for k in MOCAP_FLIPS.keys():
		var c := MocapClip.load_clip(MOCAP_FLIPS[k])
		if c:
			mocap[k] = c
	_load_locomotion()
	player.pierna_apoyo = pie_de_apoyo
	run_jump_clip = MocapClip.load_clip(MOCAP_RUN_JUMP)
	if run_jump_clip:
		run_jump_clips.append(run_jump_clip)
	for vp in MOCAP_RUN_JUMP_VARIANTS:
		var vc := MocapClip.load_clip(vp)
		if vc:
			run_jump_clips.append(vc)
	_rj_rng.randomize()
	climb_clip = MocapClip.load_clip(MOCAP_CLIMB)
	slide_clip = MocapClip.load_clip(MOCAP_SLIDE)
	cartwheel_clip = MocapClip.load_clip("res://assets/mocap/cmu_cartwheel.json")
	speed_vault_clip = MocapClip.load_clip("res://assets/mocap/mixamo_speed_vault.json")
	butterfly_clip = MocapClip.load_clip("res://assets/mocap/mixamo_butterfly.json")
	bar_swing_clip = MocapClip.load_clip(PlayerController.BAR_SWING_CLIP)
	roll_clip = MocapClip.load_clip(MOCAP_ROLL)
	dive_clip = MocapClip.load_clip(MOCAP_DIVE)
	fall_roll_clip = MocapClip.load_clip("res://assets/mocap/mixamo_fall_roll.json")
	hard_clip = MocapClip.load_clip("res://assets/mocap/mixamo_hard_landing.json")
	falling_clip = MocapClip.load_clip("res://assets/mocap/mixamo_falling.json")
	wall_jump_clip = MocapClip.load_clip("res://assets/mocap/mixamo_wall_jump.json")
	for k in range(1, 3):
		var sc := MocapClip.load_clip("res://assets/mocap/mixamo_stop_%d.json" % k)
		if sc:
			stop_clips.append(sc)
	for k in range(1, 5):
		var ic := MocapClip.load_clip("res://assets/mocap/mixamo_idle_%d.json" % k)
		if ic:
			idle_clips.append(ic)
	_var_rng.randomize()
	# El muñeco se anima en cada fotograma (_process): sin interpolación física, para que las piezas
	# rígidas (cabeza, manos, zapatillas) y la piel se dibujen en la misma pose. Con interpolación
	# las piezas iban un paso por detrás de la piel y en movimientos rápidos se separaban.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pivot = Node3D.new()
	pivot.position.y = COM_HEIGHT
	add_child(pivot)
	body = Node3D.new()
	body.position.y = -COM_HEIGHT
	pivot.add_child(body)
	_build()

## El muñeco no usa interpolación física (ver _ready), así que se coloca a mano en la posición
## suavizada del atleta: se guardan las dos últimas posiciones de física y en cada fotograma se
## interpola entre ellas. Con el móvil a 30-45 FPS y la física a 60 Hz, cada fotograma avanza lo
## mismo (sin esto el personaje iba a saltos: unos fotogramas 1 paso de física y otros 2).
var _phys_prev := Vector3.INF
var _phys_cur := Vector3.INF

func _physics_process(_dt: float) -> void:
	if player == null:
		return
	var p := player.global_position                 # el atleta (padre) ya se movió en este paso
	_phys_prev = p if _phys_cur == Vector3.INF or _phys_cur.distance_to(p) > 2.0 else _phys_cur
	_phys_cur = p

## Posición del atleta para dibujar (interpolada entre pasos de física). La usa también la cámara.
func visual_origin() -> Vector3:
	var p := player.global_position
	if _phys_cur == Vector3.INF or _phys_cur.distance_to(p) > 0.001:
		return p                                     # recolocado fuera de la física: sin suavizar
	return _phys_prev.lerp(_phys_cur, Engine.get_physics_interpolation_fraction())

func _follow_interpolated() -> void:
	position = player.global_transform.basis.inverse() * (visual_origin() - player.global_position)

var _mats := {}
func _mat(c: Color, rough := 0.7) -> StandardMaterial3D:
	var key := "%s_%.2f" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	return m

func _joint(name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = name
	j.position = pos
	parent.add_child(j)
	joints[name] = j
	pose[name] = Vector3.ZERO
	return j

func _capsule(parent: Node3D, radius: float, length: float, color: Color, offset := Vector3.ZERO, scl := Vector3.ONE, rot := Vector3.ZERO, rough := 0.75) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(length, radius * 2.0)
	m.radial_segments = 12
	m.rings = 4
	mi.mesh = m
	mi.material_override = _mat(color, rough)
	mi.position = offset
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _box(parent: Node3D, size: Vector3, color: Color, offset := Vector3.ZERO, rot := Vector3.ZERO, rough := 0.75) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(color, rough)
	mi.position = offset
	mi.rotation = rot
	parent.add_child(mi)
	return mi

## Elipsoide (esfera escalada): cabeza, pecho, glúteos, músculos...
func _ellipsoid(parent: Node3D, radii: Vector3, color: Color, offset := Vector3.ZERO, rot := Vector3.ZERO, rough := 0.75, seg := 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = seg
	m.rings = maxi(6, seg / 2)
	mi.mesh = m
	mi.material_override = _mat(color, rough)
	mi.position = offset
	mi.rotation = rot
	mi.scale = radii
	parent.add_child(mi)
	return mi

## Personaje con proporciones humanas (~1,78 m): cabeza con cara, cuello, tronco con pecho y
## hombros, brazos con bíceps y antebrazo afinado, manos con dedos, muslos, gemelos y zapatillas
## con suela. Mismo esqueleto (articulaciones y longitudes) que usan las animaciones y la IK.
func _build() -> void:
	var details: Array[MeshInstance3D] = []       # piezas pequeñas: sin sombra (rendimiento móvil)
	var pelvis := _joint("pelvis", body, Vector3(0, 0.95, 0))
	var spine := _joint("spine", pelvis, Vector3(0, 0.06, 0))
	# Sudadera: bolsillo canguro, capucha a la espalda y cordones (el tronco es la malla con piel)
	details.append(_box(spine, Vector3(0.2, 0.085, 0.006), COL_HOODIE.lerp(COL_HOODIE_DARK, 0.45), Vector3(0, 0.085, -0.104), Vector3(-0.08, 0, 0), 0.9))
	_ellipsoid(spine, Vector3(0.13, 0.085, 0.07), COL_HOODIE_DARK, Vector3(0, 0.47, 0.095), Vector3(0.35, 0, 0), 0.9)
	# Logo blanco en la espalda: estrella de cuatro puntas con una punta larga hacia abajo
	for k in 4:
		var ang := float(k) * PI * 0.5
		var ln := 0.11 if k == 2 else 0.06
		details.append(_box(spine, Vector3(0.02, ln, 0.004), COL_STRIPE, Vector3(sin(ang) * ln * 0.5, 0.32 + cos(ang) * ln * 0.5, 0.122), Vector3(0, 0, -ang), 0.7))
		details.append(_box(spine, Vector3(0.012, 0.045, 0.004), COL_STRIPE, Vector3(sin(ang + 0.785) * 0.022, 0.32 + cos(ang + 0.785) * 0.022, 0.122), Vector3(0, 0, -ang - 0.785), 0.7))
	details.append(_capsule(spine, 0.006, 0.12, COL_SOLE, Vector3(-0.035, 0.385, -0.118), Vector3.ONE, Vector3(0.1, 0, 0)))
	details.append(_capsule(spine, 0.006, 0.12, COL_SOLE, Vector3(0.035, 0.385, -0.118), Vector3.ONE, Vector3(0.1, 0, 0)))
	var neck := _joint("neck", spine, Vector3(0, 0.54, 0))
	# Cabeza: cráneo, mandíbula y mentón, pómulos, nariz, ojos con blanco e iris, cejas, labios,
	# orejas y pelo con volumen (corte corto con tupé)
	var skin_mat_r := 0.55
	_ellipsoid(neck, Vector3(0.094, 0.124, 0.106), COL_SKIN, Vector3(0, 0.168, -0.006), Vector3.ZERO, skin_mat_r, 24)
	details.append(_ellipsoid(neck, Vector3(0.068, 0.05, 0.07), COL_SKIN, Vector3(0, 0.104, -0.03), Vector3.ZERO, skin_mat_r, 18))     # mandíbula
	details.append(_ellipsoid(neck, Vector3(0.028, 0.02, 0.024), COL_SKIN, Vector3(0, 0.072, -0.072), Vector3.ZERO, skin_mat_r, 10))   # mentón
	for x in [-1.0, 1.0]:
		details.append(_ellipsoid(neck, Vector3(0.017, 0.012, 0.008), Color(0.96, 0.95, 0.93), Vector3(0.036 * x, 0.193, -0.099), Vector3.ZERO, 0.3, 10))
		details.append(_ellipsoid(neck, Vector3(0.0085, 0.0095, 0.006), COL_EYE, Vector3(0.036 * x, 0.193, -0.105), Vector3.ZERO, 0.2, 8))
		details.append(_ellipsoid(neck, Vector3(0.02, 0.0055, 0.007), COL_HAIR, Vector3(0.037 * x, 0.214, -0.103), Vector3(0, 0, -0.15 * x), 0.9, 8))
		details.append(_ellipsoid(neck, Vector3(0.012, 0.03, 0.02), COL_SKIN_DARK, Vector3(0.099 * x, 0.172, 0.006), Vector3(0, 0.25 * x, 0), skin_mat_r, 10))   # oreja
	details.append(_ellipsoid(neck, Vector3(0.011, 0.024, 0.014), COL_SKIN, Vector3(0, 0.163, -0.108), Vector3(0.35, 0, 0), skin_mat_r, 10))   # nariz
	details.append(_ellipsoid(neck, Vector3(0.017, 0.009, 0.011), COL_SKIN, Vector3(0, 0.146, -0.11), Vector3.ZERO, skin_mat_r, 8))     # punta y aletas
	details.append(_ellipsoid(neck, Vector3(0.024, 0.0065, 0.01), Color(0.66, 0.4, 0.36), Vector3(0, 0.122, -0.1), Vector3.ZERO, 0.5, 10))   # labios
	_ellipsoid(neck, Vector3(0.103, 0.075, 0.114), COL_HAIR, Vector3(0, 0.238, 0.004), Vector3(-0.12, 0, 0), 0.95, 18)
	details.append(_ellipsoid(neck, Vector3(0.085, 0.03, 0.05), COL_HAIR, Vector3(0, 0.275, -0.062), Vector3(-0.45, 0, 0), 0.95, 12))   # flequillo hacia arriba
	_ellipsoid(neck, Vector3(0.1, 0.065, 0.05), COL_HAIR, Vector3(0, 0.2, 0.072), Vector3.ZERO, 0.95, 12)              # nuca
	for x in [-1.0, 1.0]:
		details.append(_ellipsoid(neck, Vector3(0.012, 0.045, 0.04), COL_HAIR, Vector3(0.096 * x, 0.215, 0.02), Vector3.ZERO, 0.95, 8))   # patillas
	# Brazos y manos (la manga y el antebrazo son la malla con piel; la mano va en el codo)
	for side in [["l", -1.0], ["r", 1.0]]:
		var sd: String = side[0]
		var x: float = side[1]
		var sh := _joint("shoulder_" + sd, spine, Vector3(0.23 * x, 0.47, 0))
		var el := _joint("elbow_" + sd, sh, Vector3(0, -0.29, 0))
		# Muñeca: la mano gira sobre ella para apoyarse plana (palma abajo, dedos al frente)
		var wr := Node3D.new()
		wr.name = "wrist_" + sd
		wr.position = Vector3(0, -WRIST_Y, 0)
		el.add_child(wr)
		wrists[sd] = wr
		var wo := Vector3(0, WRIST_Y, 0)
		_ellipsoid(wr, Vector3(0.037, 0.048, 0.017), COL_SKIN, Vector3(0, -0.282, -0.002) + wo, Vector3.ZERO, skin_mat_r, 12)   # palma
		for f in 4:
			var fx := (-0.024 + 0.016 * f) * x
			var fl := 0.05 if f in [1, 2] else 0.042
			details.append(_capsule(wr, 0.0085, fl, COL_SKIN, Vector3(fx, -0.335 - (0.004 if f in [1, 2] else 0.0), -0.01) + wo, Vector3.ONE, Vector3(0.35, 0, 0), skin_mat_r))
		details.append(_capsule(wr, 0.01, 0.05, COL_SKIN, Vector3(-0.038 * x, -0.275, -0.02) + wo, Vector3.ONE, Vector3(0.4, 0, 0.55 * x), skin_mat_r))   # pulgar
	# Piernas y zapatillas (pantalón y piernas son la malla con piel; la zapatilla va en la rodilla)
	for side in [["l", -1.0], ["r", 1.0]]:
		var sd: String = side[0]
		var x: float = side[1]
		var hip := _joint("hip_" + sd, pelvis, Vector3(0.1 * x, -0.02, 0))
		var knee := _joint("knee_" + sd, hip, Vector3(0, -0.43, 0))
		# Jogger cargo: franja blanca por fuera del muslo y de la pierna, bolsillo cargo y correa en la rodilla
		details.append(_box(hip, Vector3(0.012, 0.32, 0.014), COL_STRIPE, Vector3(0.1 * x, -0.22, 0.0), Vector3(0, 0, 0.084 * x), 0.8))
		details.append(_box(knee, Vector3(0.011, 0.23, 0.013), COL_STRIPE, Vector3(0.066 * x, -0.185, 0.004), Vector3(0, 0, 0.08 * x), 0.8))
		details.append(_box(hip, Vector3(0.03, 0.13, 0.1), COL_PANTS_DARK, Vector3(0.095 * x, -0.27, -0.005), Vector3(0, 0, 0.05 * x), 0.9))
		details.append(_box(hip, Vector3(0.033, 0.012, 0.104), COL_STRIPE, Vector3(0.097 * x, -0.205, -0.005), Vector3(0, 0, 0.05 * x), 0.8))
		# Zapatilla redondeada: talón, empeine, puntera, suela con canto y cordones
		_ellipsoid(knee, Vector3(0.05, 0.05, 0.065), COL_SHOES, Vector3(0, -0.425, 0.03), Vector3.ZERO, 0.6, 14)
		_ellipsoid(knee, Vector3(0.052, 0.04, 0.11), COL_SHOES, Vector3(0, -0.445, -0.06), Vector3.ZERO, 0.6, 14)
		_ellipsoid(knee, Vector3(0.05, 0.03, 0.05), COL_SHOES, Vector3(0, -0.455, -0.14), Vector3.ZERO, 0.6, 12)
		_box(knee, Vector3(0.112, 0.026, 0.285), COL_SOLE, Vector3(0, -0.482, -0.045), Vector3.ZERO, 0.8)
		details.append(_box(knee, Vector3(0.114, 0.006, 0.287), Color(0.25, 0.25, 0.27), Vector3(0, -0.495, -0.045)))   # canto de la suela
		details.append(_box(knee, Vector3(0.045, 0.01, 0.085), COL_SOLE, Vector3(0, -0.41, -0.075), Vector3(-0.35, 0, 0)))  # cordones
		details.append(_ellipsoid(knee, Vector3(0.052, 0.012, 0.045), COL_SOLE, Vector3(0, -0.385, 0.03), Vector3.ZERO, 0.7, 10))  # cuello acolchado
	# Tronco, cuello, brazos y piernas: una malla continua con piel que se dobla en las articulaciones
	skin_body = SkinBody.new()
	skin_body.name = "SkinBody"
	body.add_child(skin_body)
	skin_body.build(joints, {"hoodie": COL_HOODIE, "hoodie_dark": COL_HOODIE_DARK, "pants": COL_PANTS,
		"pants_dark": COL_PANTS_DARK, "skin": COL_SKIN, "sock": Color(0.92, 0.92, 0.9), "band": COL_STRIPE,
		"wrist": Color(0.06, 0.06, 0.07)})
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mi in details:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Atleta realista: si el modelo carga, sustituye a la vista procedural (que sigue existiendo
	# por debajo como esqueleto de referencia, invisible)
	human = HumanModel.new()
	human.name = "Human"
	body.add_child(human)
	human.wrists = wrists
	if human.build(joints):
		for mi in find_children("*", "MeshInstance3D", true, false):
			if not human.is_ancestor_of(mi):
				(mi as MeshInstance3D).visible = false
	else:
		human.queue_free()
		human = null

var skin_body: SkinBody
var human: HumanModel

# ------------------------------------------------------------------ animación

## Muelle de la pose: frecuencia relativa a blend_speed y amortiguamiento (<1 = leve rebote).
const SPRING_W := 1.9
const SPRING_ZETA := 0.86
# Las rodillas van algo por DELANTE de la cadera (en un mortal suben dobladas hacia el pecho, no
# salen estiradas hacia delante); codos y cuello van un poco por detrás del tronco.
## Cada articulación con su propia inercia, y distinta en cada lado: brazos y piernas nunca se
## mueven como un bloque (un lado va un instante por detrás del otro, codos y cuello más lentos)
## (Piernas iguales en los dos lados: el orden en que se mueven lo decide cada movimiento, p. ej.
## en el cork baja primero la pierna de patada)
const JOINT_LAG := {"elbow_l": 0.8, "elbow_r": 0.7, "knee_l": 1.25, "knee_r": 1.25, "neck": 0.72,
	"shoulder_l": 1.0, "shoulder_r": 0.88, "spine": 0.9}
var _pose_vel := {}
## Velocidad angular máxima de cada articulación (rad/s). Un brazo de atleta bracea a ~1500°/s
## como mucho; sin tope, al cambiar de pose (flexión → despegue → agrupado) brazos y tronco
## saltaban 50° de un fotograma al siguiente y el movimiento se veía a tirones.
const JOINT_MAX_SPEED := {"shoulder_l": 24.0, "shoulder_r": 24.0, "elbow_l": 26.0, "elbow_r": 26.0,
	"hip_l": 24.0, "hip_r": 24.0, "knee_l": 28.0, "knee_r": 28.0, "spine": 13.0, "neck": 13.0}

func _base_pose() -> Dictionary:
	var d := {}
	for k in joints.keys():
		d[k] = Vector3.ZERO
	return d

func _process(dt: float) -> void:
	if player and player.reubicado != Vector3.ZERO:
		if human: human.reubica(player.reubicado)
		player.reubicado = Vector3.ZERO
	if player == null:
		return
	_follow_interpolated()
	for w in wrists.values():
		(w as Node3D).basis = Basis()           # la muñeca vuelve recta; los apoyos la doblan
	if human:
		if not quieta: human.reposo = move_toward(human.reposo, 0.0, 6.0 * dt)
		quieta = false
		human.foot_dirs.clear()
		human.pie_rumbo.clear()
		human.pie_vuela.clear()
		human.media_planta.clear()
		human.hand_goals.clear()                # agarres de la malla: solo los del fotograma actual
		human.wrist_aim.clear()
		if human.mirada:
			human.mirada.jugador = player
			AtletaMirada.mio = human.mirada
	var st := player.state
	var spd := player.speed()
	grab_w = 0.0
	wrap_w = 0.0
	if dt > 0.0:
		_accel = lerpf(_accel, (spd - _prev_spd) / dt, 1.0 - exp(-8.0 * dt))
	_prev_spd = spd
	var target := _base_pose()
	if not _dry:
		_nat_t += dt
		idle_t = idle_t + dt if (player.state == PlayerController.State.GROUND and player.speed() <= 0.3) else 0.0
	var tilt := Basis()
	pies_punta = 0.0
	_recta = 0.0
	_uno_inclina = 0.0
	_cierra = 0.0
	_prec_inclina = 0.0
	_prec_pies = 0.0
	_prec_suelo = 0.0
	if player.state != PlayerController.State.AIR and player.jump_load <= 0.0:
		_prec_carga = false
	var drop := 0.0
	var blend_speed := 14.0
	mocap_active = ""
	vault_mocap = false
	_force_blend = 0.0

	# Orientación horizontal
	var fwd := player.facing
	var yaw_target := atan2(-fwd.x, -fwd.z)
	if player.skill_serial != _serial:
		# Empieza o termina una habilidad: la orientación de salida ya va incluida en su giro
		# (rondada, raiz...), así que se reorienta de golpe en vez de dar una vuelta extra.
		_serial = player.skill_serial
		_yaw = yaw_target
		if st != PlayerController.State.SKILL:
			_tilt = Basis()
	if player.une_pide > 0.0 and human and not _dry:
		human.une(player.une_pide)
		if player.sale_pie != "":
			_fase_pisa(player.sale_pie, 0.16)      # la zancada sigue por el pie que ya está empujando
			player.sale_pie = ""
		player.une_pide = 0.0
	if st == PlayerController.State.CRASH and _caida_n != player.caida_n:
		# La caída sigue desde la orientación exacta con la que venía el cuerpo (sin salto)
		_caida_n = player.caida_n
		if player.caida.has("clip") and human and (human.capa_w > 0.3 or player.caida.has("roza")): human.une(0.32 if human.capa_w > 0.3 else 0.2)      # de la acrobacia al traspié
		var antes := Basis(Vector3.UP, _yaw) * pivot.basis
		_yaw = yaw_target
		_tilt = (Basis(Vector3.UP, _yaw).inverse() * antes).orthonormalized()
	if _girando and st != PlayerController.State.AIR and st != PlayerController.State.CRASH and absf(angle_difference(_yaw, yaw_target)) > 0.6:
		# Cae mirando a otro lado (medio tirabuzón, uno y medio): el giro ya lo llevaba el cuerpo, la orientación pasa entera al suelo
		var venia := Basis(Vector3.UP, _yaw) * pivot.basis
		_yaw = yaw_target
		_tilt = (Basis(Vector3.UP, _yaw).inverse() * venia).orthonormalized()
	if not _dry:
		_girando = st == PlayerController.State.AIR and player.tricks.has_rotation()
	_bank_yaw = _yaw
	_yaw = lerp_angle(_yaw, yaw_target, 1.0 - exp(-20.0 * dt))
	if st == PlayerController.State.GROUND and player.pivote.activo:
		var rp := player.pivote.rumbo(pivota.tiempo(player.pivote))
		_yaw = lerp_angle(_yaw, atan2(-rp.x, -rp.z), 1.0 - exp(-60.0 * dt))
		_bank_yaw = _yaw
	elif st == PlayerController.State.GROUND and player.arrancada.activo:
		var ra := player.arrancada.rumbo(arranca.tiempo(player.arrancada))
		_yaw = lerp_angle(_yaw, atan2(-ra.x, -ra.z), 1.0 - exp(-60.0 * dt))
		_bank_yaw = _yaw
	if st == PlayerController.State.HANG and player.hang.has("pivot"):
		_yaw = yaw_target                  # en la barra el giro lo hace la pirueta (sobre el eje del cuerpo)
	rotation.y = _yaw
	var smp := {}
	var ground_contacts := {}

	match st:
		PlayerController.State.GROUND:
			if player.pivote.activo and player.jump_load <= 0.0:
				var pv := pivota.pose(self, player.pivote, target)
				drop += float(pv[0])
				tilt = pv[1]
				_pivotando = true
				blend_speed = 24.0
			elif player.arrancada.activo and player.jump_load <= 0.0:
				drop += arranca.pose(self, player.arrancada, target)
				_arrancando = true
				blend_speed = 24.0
			elif spd > 0.3:
				if _arrancando:
					_arrancando = false
					arranca.entrega(self, player.arrancada)
				if _pivotando:
					_pivotando = false
					pivota.entrega(self, player.pivote)
				_run_pose(target, spd, dt)
				_short_stride(target)
				# Naturalidad: el tronco se inclina al acelerar y se echa atrás al frenar, y cada
				# zancada sube y baja un poco el cuerpo (más cuanto más rápido)
				var amt := clampf(spd / 9.0, 0.0, 1.0)
				target.spine.x -= clampf(_accel * 0.035, -0.35, 0.4 * (1.0 - _tronco_w))      # esprintando ya lo lleva el cuerpo entero
				drop += _tronco_baja + _sale_bajo
				_sale_bajo = move_toward(_sale_bajo, 0.0, dt * 0.36)
				# En las curvas el cuerpo entero se inclina hacia dentro (como un corredor real),
				# más cuanto más rápido y más cerrada es la curva; la cabeza se mantiene nivelada
				var yr := angle_difference(_bank_yaw, _yaw) / maxf(dt, 0.001)
				_bank = lerpf(_bank, clampf(yr * spd * 0.022, -0.26, 0.26), 1.0 - exp(-6.0 * dt))
				tilt = Basis(Vector3.BACK, _bank)
				target.neck.z -= _bank * 0.6
				if loco.has("run"):
					# sube y baja de la captura, más marcado: al pisar la pierna cede y el cuerpo baja, al empujar sube; el tronco
					# se pliega un poco al recibir y se abre al impulsar
					var bote := smoothstep(3.0, 6.0, spd) * _tronco_libre
					drop -= run_bob * (1.0 + 0.9 * bote)
					var pli := clampf(run_bob / 0.05, -1.0, 1.0) * bote * (0.055 + 0.05 * (1.0 - smoothstep(6.0, 18.0, _tronco_m)))
					target.spine.x += pli
					target.neck.x -= pli * 0.6
					target.spine.x -= 0.05 * clampf((spd - 3.6) / 4.4, 0.0, 1.0) * (1.0 - _tronco_w)   # esprint: algo más inclinado
				else:
					drop += 0.045 * amt * (0.5 + 0.5 * cos(phase * 2.0))      # más bajo a mitad del apoyo
			else:
				idle_bounce = 0.0
				quieta = true
				_idle_pose(target)
				drop += idle_bounce
			if player.manos_en.has("cuerpo"):
				var am := AgarreMec.postura(target, player.manos_en.cuerpo)
				drop += float(am[0])
				tilt = Basis(Vector3.RIGHT, -float(am[1])) * tilt
			_manos_w = lerpf(_manos_w, float(player.manos_en.get("w", 0.0)), 1.0 - exp(-(14.0 if player.manos_en.has("hl") else 7.0) * dt))
			if player.manos_en.has("hl"):
				_ult_manos = player.manos_en
			elif player.manos_en.has("cuerpo") or _manos_w < 0.02:
				_ult_manos = {}
			if _manos_w > 0.02 and not _ult_manos.is_empty():
				var inc := float(_ult_manos.get("inclina", 0.0)) * _manos_w
				tilt = Basis(Vector3.RIGHT, -inc * 1.02) * tilt      # se echa entero sobre lo que empuja, con la espalda larga
				target.spine.x = lerpf(target.spine.x, inc * 0.12, _manos_w)
				# Con las dos manos fijas los hombros no se giran a cada paso: se quedan a la par de las dos palmas
				var escora := 0.0
				if _ult_manos.has("hl"):
					escora = clampf(((_ult_manos.hl as Vector3) - (_ult_manos.hr as Vector3)).dot(_ult_manos.n) / 0.34, -0.4, 0.4)
				target.spine.y = lerpf(target.spine.y, escora, _manos_w)
				target.spine.z = lerpf(target.spine.z, 0.0, _manos_w)
				target.neck.x = lerpf(target.neck.x, 0.0, _manos_w) + inc * 0.85      # la vista al frente, por encima de las manos
				drop += float(_ult_manos.get("baja", 0.09 * inc)) * _manos_w
			if player.stun > 0.0:
				if player.land_quality == "sloppy" and player.land_timer < 1.0:
					var tz := Caidas.tropiezo(self, target, clampf(player.stun / maxf(player.t.stun_time, 0.05), 0.0, 1.0), spd,
						float(player.last_landing.get("lado", 1.0)), Recepciones.fuerza(float(player.last_landing.get("impact", 3.0))))
					drop = float(tz[0])
					if float(tz[1]) > 0.02:
						ground_contacts["hr" if float(player.last_landing.get("lado", 1.0)) > 0.0 else "hl"] = float(tz[1])
					blend_speed = 24.0
				else:
					drop = 0.18
					target.spine.x = -0.5
					target.hip_l.x = 0.9; target.hip_r.x = 0.7
					target.knee_l.x = -1.4; target.knee_r.x = -1.2
			if player.apoyo_lat.activo:
				lat_uno = true
				drop = _apoyo_lat_pose(target)
				blend_speed = 34.0
			elif player.zancada.cargando:
				drop = Unilateral.impulso(self, target)
				blend_speed = 36.0
			elif player.jump_load > 0.0 and player.carga_prec and player.flick_timer <= 0.0:
				tilt = Basis(Vector3.RIGHT, -SaltoPrecision.carga(target, 1.0 - player.jump_load / maxf(player.jump_load_total, 0.01)))
				blend_speed = 34.0
				last_phase = "carga"
				_prec_pies = 1.0
				_prec_suelo = 1.0
				_prec_carga = true
			elif player.jump_load > 0.0:
				drop = _load_pose(target)
				if player.punteo_v > 0.0: drop -= _punteo(target)
				else: _pun_x = 0.0
				if player.jump_flip == "chutada" and not player.patea_uno():
					# entra en diagonal: el cuerpo gira los 45° durante el paso
					tilt = Basis(Vector3.UP, (1.0 if player.cork_side >= 0 else -1.0) * TrickSystem.CHUTADA_TURN * _smooth((1.0 - player.jump_load / maxf(player.jump_load_total, 0.01)) / 0.8)) * tilt
				# se agacha doblando la cadera, con la espalda larga: toda la flexión en la columna hacía chepa
				tilt = Basis(Vector3.RIGHT, -SaltoPrecision.bisagra(target)) * tilt
				if player.patea_uno():
					# la pelvis esperaba echada adelante (de ahí sale el muslo tan atrás) y se endereza con la patada
					tilt = Basis(Vector3.RIGHT, -_echado_uno()) * tilt
				_bisagra_sale = 1.0
				blend_speed = 34.0
			elif not player.zancada.cae.is_empty():
				_fase_tras_zancada()
				drop += Unilateral.recepcion(self, target)
				blend_speed = 30.0
				ground_contacts = {"fr" if int(player.zancada.cae.p) > 0 else "fl": 1.0 if player.zancada.cae.quieto and player.zancada.cae.t < 0.9 else 1.0 - _smooth((player.zancada.cae.t - 0.1) / 0.08)}
			var c := player.land_impact
			if player.jump_load > 0.0 and player.jump_flip == "chutada" and not player.patea_uno():
				c = 0.0
				ground_contacts = {"fl" if player.cork_side >= 0 else "fr": 1.0}
			if player.jump_load > 0.0 and player.patea_uno():
				c = 0.0                      # la recepción de dos pies no manda: empuja la de apoyo y la otra ya viene a patear
				ground_contacts = {"fr" if player.one_foot_side < 0 else "fl": 1.0}
			# Salto de precisión clavado: los pies no se mueven y el cuerpo pasa por encima al levantarse
			if _prec_aire and player.land_timer < SaltoPrecision.DURA_CAE and player.jump_load <= 0.0 and (player.rail.is_empty() or _longi_valla) \
					and player.land_quality in ["perfect", "clean"] and float(player.last_landing.get("impact", 0.0)) <= 7.5:
				var wp := (1.0 - _smooth((player.land_timer / SaltoPrecision.DURA_CAE - 0.72) / 0.28)) * (1.0 - _smooth((spd - 0.6) / 1.6))
				tilt = Basis(Vector3.RIGHT, -SaltoPrecision.recepcion(target, player.land_timer, _smooth((float(player.last_landing.get("impact", 0.0)) - 3.0) / 4.0), wp))
				_prec_pies = wp
				_prec_suelo = wp
				blend_speed = 34.0
				c = 0.0
			elif player.land_timer >= SaltoPrecision.DURA_CAE:
				_prec_aire = false
				_longi_valla = false
			var big := float(player.last_landing.get("impact", 0.0)) > 6.0 and player.land_timer < 0.7 \
				and player.land_quality in ["perfect", "clean"]
			var prec_land: bool = player.last_landing.get("precision", false) and player.land_timer < 0.8 \
				and player.land_quality in ["perfect", "clean"] and not big
			if c > 0.0 and prec_land:
				# Recepción de precisión encima de un murete (chutada de muro a muro): agachado, tronco
				# adelante, mirada al frente y una mano apoyada en el muro para clavar el equilibrio
				var kp := _smooth(c / 0.3)
				drop += 0.52 * kp
				var hs: String = "hr" if player.cork_side >= 0 else "hl"
				var sh := "shoulder_r" if hs == "hr" else "shoulder_l"
				var other := "shoulder_l" if hs == "hr" else "shoulder_r"
				var pose := {"spine": Vector3(-0.95, 0, 0), "neck": Vector3(0.65, 0, 0),
					"hip_l": Vector3(1.6, 0, -0.15), "hip_r": Vector3(1.55, 0, 0.15),
					"knee_l": Vector3(-2.15, 0, 0), "knee_r": Vector3(-2.1, 0, 0)}
				pose[sh] = Vector3(1.0, 0, 0.15 if hs == "hr" else -0.15)
				pose[other] = Vector3(0.9, 0, -0.9 if hs == "hr" else 0.9)
				_apply(target, pose, kp)
				ground_contacts = {hs: _smooth((c - 0.1) / 0.2)}
				c = 0.0
			var posa := float(player.last_landing.get("posa", 0.0))
			var posando := posa > 0.0 and (player.posa_t > 0.0 or player.land_timer >= posa and player.land_timer < posa + 0.6 and spd < 2.6) and player.jump_load <= 0.0
			if (posando or posa <= 0.0 and c > 0.0 and player.land_timer < 1.2) and not player.last_landing.is_empty() and player.stun <= 0.0:
				# Desnivel, impacto y marcha por separado (Recepciones)
				var rc_l := Recepciones.pose(self, target, player.last_landing, player.land_timer, player.land_quality)
				drop += float(rc_l[0])
				tilt = Basis(Vector3.RIGHT, -float(rc_l[2])) * tilt
				if _carga_br > 0.0:
					# viene de varios tirabuzones: el tronco sigue bajo mientras las piernas reciben y los brazos pasan por detrás
					var de_mas := maxf(_inclina - float(rc_l[2]), 0.0)
					tilt = Basis(Vector3.RIGHT, -de_mas) * tilt
					for sd in ["l", "r"]:
						target["hip_" + sd] = (target["hip_" + sd] as Vector3) + Vector3(de_mas, 0, 0)
					_apply(target, {"shoulder_l": Vector3(-0.8, 0, -0.45), "shoulder_r": Vector3(-0.8, 0, 0.45), "elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.3, 0, 0)}, _smooth(_carga_br))
				if _de_mortal > 0.0 and _carga_br <= 0.0:
					_apply(target, CAE_BRAZOS, _smooth(_de_mortal))
					_de_mortal = maxf(_de_mortal - get_process_delta_time() / 0.3, 0.0)
				for k in rc_l[1]:
					ground_contacts[k] = rc_l[1][k]
				blend_speed = 34.0
			if hard_clip and use_mixamo and c > 0.0 and bool(player.last_landing.get("hard", false)) and not bool(player.last_landing.get("rolled", false)):
				# Recepción dura capturada: cae a fondo, aguanta y se levanta con el cuerpo entero
				var hf := lerpf(3.0, 48.0, clampf(player.land_timer / 0.75, 0.0, 1.0))
				_apply(target, hard_clip.pose_at(hf), 0.85)
				drop = maxf(drop, hard_clip.baja_at(hf))
			# Tras recibir: brazos abiertos a los lados buscando el equilibrio (oscilan y se recogen)
			var lt := player.land_timer
			var shaky := float(player.last_landing.get("impact", 0.0)) > 6.0 or player.land_quality in ["sloppy", "hard"]
			if shaky and lt > 0.08 and lt < 1.1 and spd < 4.0 and player.jump_load <= 0.0:
				var wb := _smooth((lt - 0.08) / 0.18) * _smooth((1.1 - lt) / 0.45)
				var wob := sin(lt * 9.0) * 0.18 * (1.1 - lt)
				_apply(target, {"shoulder_l": Vector3(0.45 + wob, 0, -0.62 - wob * 0.5), "shoulder_r": Vector3(0.4 - wob, 0, 0.62 - wob * 0.5),
					"elbow_l": Vector3(0.7, 0, 0), "elbow_r": Vector3(0.7, 0, 0)}, wb)
				target.spine.z += wob * 0.4 * wb
			# Equilibrio sobre un apoyo estrecho: brazos en cruz que corrigen poco a poco
			if player.balance_w > 0.01:
				var bw: float = player.balance_w * lerpf(1.0, 0.55, _smooth((player.balance_t - 0.8) / 1.0)) if spd < 0.3 else player.balance_w
				var bwob := sin(player.balance_t * 2.6) * 0.10
				_apply(target, {"shoulder_l": Vector3(0.25 + bwob, 0, -0.60 + bwob * 0.4), "shoulder_r": Vector3(0.25 - bwob, 0, 0.60 + bwob * 0.4),
					"elbow_l": Vector3(0.65, 0, 0), "elbow_r": Vector3(0.65, 0, 0)}, bw)
				target.spine.z += bwob * 0.25 * bw
			if not player.rail.is_empty() and not (_prec_aire and _longi_valla):
				drop += _rail_pose(target, dt)
				tilt = Basis(Vector3.BACK, clampf(_rail_sway, -1.0, 1.0) * 0.13)
				blend_speed = 12.0
			else:
				_rail_was = false
			_piernas_pared(target)
		PlayerController.State.AIR:
			if player.air_kind == "dive" and not player.tricks.active:
				_dive_air(target)
				tilt = _de_hombro(player.dive_basis(), _smooth(1.0 - (player.time_to_ground() - 0.02) / 0.22) if player.velocity.y < 0.0 else 0.0)
			else:
				_air_pose(target)
				if _prec_inclina != 0.0:
					tilt = Basis(Vector3.RIGHT, -_prec_inclina)
				elif player.tricks.active:
					# al despegar y al abrirse para caer el tronco también sale de la cadera; agrupado, la espalda es la suya
					_bisagra_sale = maxf(0.0, _bisagra_sale - dt / 0.16)
					tilt = Basis(Vector3.RIGHT, -SaltoPrecision.bisagra(target, maxf(_smooth(_bisagra_sale), _bisagra_abre)) - _endereza - _uno_inclina)
					tilt = _patada_gira(tilt)
					if player.axe_lado != 0:      # el mortal sigue desde donde lo ha volcado la patada: el cuerpo no se endereza al despegar
						tilt = Basis(Vector3.RIGHT, -0.62 * (1.0 - _smooth((absf(float(player.tricks.total.pitch)) - 0.7) / 3.3))) * tilt
				tilt = _caida_tilt(tilt)
			blend_speed = 34.0 if player.tricks.active and player.tricks.air_time < 0.3 else 22.0   # se agrupa ya
		PlayerController.State.VAULT:
			tilt = _vault_pose(target)
			var ent := 0.05 if String(player.vault.get("kind", "")) in ["Speed Vault", "Dash Vault"] else 0.14
			_zancada_salida(target, minf(1.0 - _smooth(player.vault_progress() / ent) + _smooth((player.vault_progress() - 0.72) / 0.2), 1.0))
			drop = _vdrop
			blend_speed = 20.0
			if float(player.vault.get("front", 1.0)) < 0.7 and player.vault_progress() < 0.2:
				blend_speed = 42.0          # pegado al obstáculo: la zancada de carrera se recoge ya (sin rozar la cara)
		PlayerController.State.WALLRUN:
			_run_pose(target, maxf(spd, 6.0) * 1.15, dt)
			var side: float = player.wall.get("side", 1.0)
			tilt = Basis(Vector3.BACK, 0.42 * side)
			target.shoulder_l.z -= 0.5; target.shoulder_r.z += 0.5
		PlayerController.State.WALLCLIMB:
			phase += dt * 14.0
			target.hip_l.x = 0.9 + sin(phase) * 0.6; target.hip_r.x = 0.9 - sin(phase) * 0.6
			target.knee_l.x = -1.3; target.knee_r.x = -1.3
			target.shoulder_l.x = 2.6 - sin(phase) * 0.4; target.shoulder_r.x = 2.6 + sin(phase) * 0.4
			target.spine.x = 0.1
		PlayerController.State.HANG:
			var sw := sin(_nat_t * 2.4) * 0.22 + sin(_nat_t * 1.1) * 0.08
			# Brazos estirados por encima de la cabeza: las manos quedan sobre el borde
			target.shoulder_l.x = 3.12; target.shoulder_r.x = 3.12
			target.shoulder_l.z = -0.12; target.shoulder_r.z = 0.12
			target.elbow_l.x = 0.05; target.elbow_r.x = 0.05
			target.spine.x = 0.1
			target.neck.x = 0.25                                  # mira al borde
			# Piernas colgando algo hacia atrás (rodillas flexionadas lejos de la pared, nunca dentro)
			target.hip_l.x = -0.05 + sw * 0.5; target.hip_r.x = -0.12 + sw * 0.5
			target.knee_l.x = -0.45; target.knee_r.x = -0.3
			if player.hang.has("pivot"):
				_bar_pose(target)
				blend_speed = 18.0
		PlayerController.State.CLIMB_UP when player.climb.has("esc"):
			EscaladaPose.base(target, self)
			blend_speed = 24.0
		PlayerController.State.CLIMB_UP:
			# Subida por fases: TIRÓN (codos doblados, el pecho sube al borde) · EMPUJE (brazos
			# estirándose hacia abajo junto a la cadera, el tronco se inclina por encima del borde y una
			# rodilla sube a la tapa) · DE PIE (la pierna empuja, se endereza y los brazos se
			# adelantan para equilibrar). El cuerpo se inclina de verdad sobre el borde.
			var s := clampf(player.state_time / maxf(player.climb.get("duration", 0.4), 0.01), 0.0, 1.0)
			var pull := _smooth(s / 0.3)
			var press := _smooth((s - 0.3) / 0.3)
			var stand := _smooth((s - 0.72) / 0.25)
			var arm := lerpf(lerpf(3.0, 1.6, pull), -0.25, press)
			arm = lerpf(arm, 0.5, stand)
			target.shoulder_l.x = arm; target.shoulder_r.x = arm - 0.08
			target.shoulder_l.z = -0.2 - 0.25 * press * (1.0 - stand); target.shoulder_r.z = 0.2 + 0.25 * press * (1.0 - stand)
			var elb := lerpf(lerpf(0.15, 1.7, pull), 0.25, press)
			target.elbow_l.x = lerpf(elb, 0.5, stand); target.elbow_r.x = target.elbow_l.x + 0.08
			# Rodilla de delante a la tapa y la otra cuelga y luego empuja
			var knee_up := _smooth((s - 0.3) / 0.25) * (1.0 - stand)
			target.hip_l.x = lerpf(0.15 + 0.3 * pull, 1.9, knee_up)
			target.knee_l.x = lerpf(-0.4, -2.1, knee_up)
			target.hip_r.x = lerpf(-0.1, 0.35, press) * (1.0 - stand) + 0.05
			target.knee_r.x = lerpf(-0.3, -0.7, press) * (1.0 - stand) - 0.15
			target.spine.x = lerpf(0.05, -0.55, press) * (1.0 - stand) - 0.05
			target.neck.x = lerpf(0.3, 0.1, press)
			# El peso va primero a un brazo y luego a la pierna que sube: el pecho gira y se ladea, y al levantarse se endereza
			var gira := sin(PI * clampf((s - 0.12) / 0.72, 0.0, 1.0))
			target.spine.y = -0.2 * gira; target.spine.z = 0.14 * gira
			target.neck.y = 0.14 * gira
			target.hip_r.z = 0.16 * press * (1.0 - stand)
			tilt = Basis(Vector3.RIGHT, -0.5 * press * (1.0 - stand))
			blend_speed = 22.0
			if climb_clip:
				# Brazos, tronco y piernas de una subida animada (CC0) siguiendo la fase de la subida
				# (mezclada con la pose propia, que mantiene las manos en el borde)
				var cf := clampf(s, 0.0, 1.0) * float(climb_clip.frame_count() - 1)
				_apply(target, climb_clip.pose_at(cf), 0.6)
		PlayerController.State.ROLL:
			_tuck_pose(target, 1.0)
			var s := player.roll_progress()
			# Tras un dive la voltereta sigue desde la inclinación con que llegan las manos (sin
			# volver a ponerse de pie de golpe); si no, la voltereta normal desde de pie
			var p0 := player.roll_pitch0
			var e := _ease_in_out(s) if p0 < 0.2 else 1.0 - pow(1.0 - s, 1.6)
			var ang := p0 + (TAU - p0) * e
			tilt = _de_hombro(Basis(Vector3.RIGHT, -ang), _entra_hombro(ang, p0))
			drop = sin(s * PI) * 0.45                 # (orientativo: la altura la da la parte que apoya)
			blend_speed = 25.0
			if dive_clip and use_mixamo and p0 >= 0.2:
				# Voltereta que sigue a la zambullida (misma captura): manos, rodar y levantarse
				_apply(target, dive_clip.pose_at(lerpf(42.0, 58.0, clampf(s, 0.0, 1.0))), 0.85)
				_encoge_cabeza(target, 1.0 - _smooth((ang - 3.6) / 0.9))
				_redondo(target, 1.0 - _smooth((ang - 4.0) / 1.0))
				blend_speed = 30.0
			if use_mixamo and p0 < 0.2:
				# Voltereta capturada (Mixamo) siguiendo su avance: tras una caída desde altura, la
				# voltereta de seguridad ("Falling To Roll"); si no, la voltereta rápida que sale corriendo
				var big := float(player.last_landing.get("impact", 0.0)) > 7.0 and player.state_time < 1.5
				var rc: MocapClip = fall_roll_clip if (big and fall_roll_clip) else roll_clip
				if rc:
					var rf := lerpf(ROLL_INI, ROLL_FIN if rc == fall_roll_clip else float(rc.land), clampf(s, 0.0, 1.0))
					# giro real de la captura: se agacha, apoya, rueda sobre la espalda y sale por los pies
					ang = TAU * rc.giro_at(rf)
					tilt = _de_hombro(Basis(Vector3.RIGHT, -ang), _entra_hombro(ang, 0.0))
					_apply(target, rc.pose_at(rf), 0.85)
					# barbilla al pecho y espalda redonda mientras pasa por encima: rueda por los hombros,
					# no por la cabeza; las manos llegan antes y frenan
					var enc := _smooth((ang - 0.35) / 0.6) * (1.0 - _smooth((ang - 3.9) / 0.9))
					target.neck = (target.neck as Vector3).lerp(Vector3(-1.05, 0, 0.35), enc)
					target.spine.x = lerpf(target.spine.x, -1.0, enc * 0.75)
					for hs in ["hip_l", "hip_r"]:
						target[hs].x = lerpf(target[hs].x, maxf(target[hs].x, 1.7), enc * 0.8)
					_redondo(target, enc * 0.8)
					var man := _smooth((ang - 0.35) / 0.35) * (1.0 - _smooth((ang - 1.7) / 0.5))
					if man > 0.02:
						ground_contacts = {"hl": man, "hr": man}
					# cayendo de alto las piernas ceden desde el primer instante: cuclillas hondas y de ahí, sin parar, a rodar
					var cede := _smooth((player.state_time + 0.012) / 0.035) * (1.0 - _smooth((ang - 0.55) / 0.6)) * _smooth((float(player.last_landing.get("impact", 0.0)) - 8.0) / 5.0) if big else 0.0
					if cede > 0.0:
						_apply(target, {"spine": Vector3(-0.72, 0, 0), "neck": Vector3(0.10, 0, 0), "hip_l": Vector3(1.95, 0, -0.22), "hip_r": Vector3(1.75, 0, 0.22),
							"knee_l": Vector3(-2.05, 0, 0), "knee_r": Vector3(-1.95, 0, 0), "ankle_l": Vector3(0.45, 0, 0), "ankle_r": Vector3(0.45, 0, 0),
							"shoulder_l": Vector3(1.15, 0, -0.55), "shoulder_r": Vector3(1.05, 0, 0.55), "elbow_l": Vector3(0.45, 0, 0), "elbow_r": Vector3(0.45, 0, 0)}, cede)
						blend_speed = lerpf(blend_speed, 95.0, cede)
					# los pies pisan hasta que el peso pasa a las manos
					var pis := maxf(1.0 - _smooth((ang - 0.45) / 0.4), _smooth((ang - 5.5) / 0.5))
					if pis > 0.02:
						ground_contacts["fl"] = pis
						ground_contacts["fr"] = pis
					blend_speed = 34.0
			_rueda_pis = maxf((1.0 - _smooth((ang - 0.45) / 0.4)) if p0 < 0.2 else 0.0, _smooth((ang - 5.2) / 0.5))
			_rueda_t = 0.75
			_rueda_lomo = _smooth((ang - 1.7) / 0.6) * (1.0 - _rueda_pis)
			_rueda_cede = (1.0 - _smooth((ang - 0.45) / 0.5)) * _smooth((float(player.last_landing.get("impact", 0.0)) - 8.0) / 5.0) if p0 < 0.2 else 0.0
		PlayerController.State.SLIDE:
			# Sobre la espinilla, con una mano en el suelo, y arriba por encima del pie de delante (Deslizo)
			var ph := player.slide_phase()
			blend_speed = 34.0 if ph < 1.5 else 80.0       # al levantarse, el pie clavado no puede ir con retraso
			if ph < 0.12 or _desliza == 0.0:
				_desliza = 1.0 if (pose.get("hip_l", Vector3.ZERO) as Vector3).x >= (pose.get("hip_r", Vector3.ZERO) as Vector3).x else -1.0
			var sal := player.global_position - player.slide_exit_p
			var dz := Deslizo.pose(target, minf(ph, 1.0), clampf(ph - 2.0, 0.0, 1.0), Vector2(sal.x, sal.z).length(), player.slide_luz, _desliza, COM_HEIGHT)
			tilt = dz[0]
			drop = dz[1]
			last_phase = "slide"
		PlayerController.State.SKILL:
			smp = player.skill_sample()
			if not smp.is_empty():
				_apply(target, smp.pose, 1.0)
				if player.skill.get("id", "") == "cartwheel" and cartwheel_clip:
					# Rueda de captura real: brazos y piernas siguen el ángulo del cuerpo en la rueda
					_apply(target, cartwheel_pose(absf(float(smp.roll)), int(player.skill.get("side", 1))), cartwheel_w)
				tilt = smp.basis
				drop = COM_HEIGHT - float(smp.com)
				last_phase = String(smp.phase)
				last_kind = String(player.skill.get("id", ""))
				if player.skill.get("postura", "") == "one_foot_mortal" or player.skill.get("id", "") == "one_foot_cork":
					var tq := float(player.skill.s) * float(player.skill.dur)
					_barre_libre(target, "r" if int(player.skill.side) > 0 else "l", BARRE_ANTES + tq * (0.87 if player.skill.id == "one_foot_cork" else 1.0), _echado(tilt), LIBRE_ATRAS, 1.0 - _smooth((tq - (0.3 if player.skill.id == "one_foot_cork" else 0.25)) / 0.14))
			blend_speed = 30.0
		PlayerController.State.CRASH:
			var cm := Caidas.muestra(player.caida, player.caida_t, player.caida_dur)
			_apply(target, cm.pose, 1.0)
			tilt = cm.basis
			ground_contacts = cm.contactos if String(player.caida.tipo) != "manos" or (spd < 0.3 and player.caida_t > 0.2) else {}   # hasta asentarse no se clavan
			last_phase = String(cm.clave)
			blend_speed = 26.0
		PlayerController.State.SWIM:
			phase += dt * 4.0
			target.shoulder_l.x = 1.6 + sin(phase) * 1.2; target.shoulder_r.x = 1.6 - sin(phase) * 1.2
			target.hip_l.x = sin(phase * 1.3) * 0.4; target.hip_r.x = -sin(phase * 1.3) * 0.4
			tilt = Basis(Vector3.RIGHT, -0.9 if player.speed() > 0.6 else -0.2)

	_busca_w = 0.0
	if st == PlayerController.State.AIR and player.tricks.sin_fuerza != 0.0:
		# Ve venir el suelo: suelta las piernas y mete los brazos entre la cabeza y el suelo
		var am := player.tricks.a_manos()
		var bw := smoothstep(0.42, 0.72, player.tricks.sf_p) if am else smoothstep(0.55, 0.88, player.tricks.sf_p)
		_apply(target, Caidas.pose_busca(am, 1.0 if player.tricks.basis.y.x >= 0.0 else -1.0, player.tricks.de_espaldas), bw)
		grab_w *= 1.0 - smoothstep(0.0, 0.25, bw)
		if am: _busca_w = smoothstep(0.4, 1.0, bw)
	if st in [PlayerController.State.AIR, PlayerController.State.VAULT, PlayerController.State.WALLRUN,
			PlayerController.State.WALLCLIMB, PlayerController.State.HANG, PlayerController.State.CLIMB_UP] and mocap_active == "":
		_dynamics(target, st, dt)
		_naturalize(target, st)
	if mocap_active != "":
		_mocap_recent = 0.25
	elif _mocap_recent > 0.0:
		_mocap_recent -= dt
		_force_blend = maxf(_force_blend, 38.0)
	var source := "%d|%s|%s" % [st, mocap_active, last_kind if st == PlayerController.State.SKILL else ""]
	if not _dry:
		# En los vaults las manos tienen que llegar ya colocadas al apoyo: sin rampa
		if source != _prev_source and _prev_source != "" and st != PlayerController.State.VAULT:
			_source_switch_t = SOURCE_SWITCH_TIME
		elif st == PlayerController.State.VAULT:
			_source_switch_t = 0.0
		_prev_source = source
	if _force_blend > 0.0:
		blend_speed = _force_blend          # captura real: se sigue casi al instante
	if _source_switch_t > 0.0:
		# recién cambiada la pose fuente: entra con el muelle normal y acelera hasta seguirla al instante
		var k := 1.0 - _source_switch_t / SOURCE_SWITCH_TIME
		blend_speed = minf(blend_speed, lerpf(SOURCE_SWITCH_BLEND, maxf(blend_speed, SOURCE_SWITCH_BLEND), k * k))
		if not _dry:
			_source_switch_t -= dt
	_stop_layer(target, st, dt)
	# SALTO mantenido: se prepara para tirarse de cabeza (pecho adelante y brazos atrás) hasta que se suelta
	if not _dry:
		_prep_cabeza = move_toward(_prep_cabeza, 1.0 if st == PlayerController.State.GROUND and player.intent.kong_hold and not player.kong_used and player.jump_load <= 0.0 else 0.0, dt * 6.0)
	if _prep_cabeza > 0.0 and st == PlayerController.State.GROUND:
		_apply(target, {"spine": Vector3(-0.42, 0, 0), "neck": Vector3(0.3, 0, 0), "shoulder_l": Vector3(-1.05, 0, -0.25), "shoulder_r": Vector3(-1.05, 0, 0.25),
			"elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.35, 0, 0)}, _smooth(_prep_cabeza))
	_secondary(st, dt)
	_cuerpo_vivo(st, spd, dt)
	# Al despegar, el pie que estaba clavado al suelo se suelta desde donde se veía: si no, la pierna pegaba un salto de
	# postura en un fotograma (cadera de 36° a 79° en el despegue de los mortales corriendo)
	if st == PlayerController.State.AIR and _st_piernas == PlayerController.State.GROUND:
		for n: String in ["hip_l", "hip_r", "knee_l", "knee_r"]:
			pose[n] = (joints[n] as Node3D).rotation - (_sec.get(n, Vector3.ZERO) as Vector3)
	if not _dry:
		_st_piernas = st
	# Mezcla hacia la pose objetivo con un muelle amortiguado por articulación: arranca y frena
	# con suavidad (sin tirones de velocidad) y se pasa un pelín al final, como un cuerpo real.
	# Codos, rodillas, cuello y muñecas van un instante por detrás del tronco (inercia de las
	# extremidades): el movimiento "sigue" en vez de moverse todo a la vez.
	for name in joints.keys():
		var cur: Vector3 = pose[name]
		var vel: Vector3 = _pose_vel.get(name, Vector3.ZERO)
		var tgt: Vector3 = target[name]
		var wj: float = blend_speed * SPRING_W * float(JOINT_LAG.get(name, 1.0))
		if dt <= 0.0:
			continue
		var steps := maxi(1, int(ceil(dt * wj / 0.45)))
		var vmax: float = JOINT_MAX_SPEED.get(name, 0.0) * (1.0 + 0.9 * _cierra if String(name).begins_with("hip") else 1.0)
		var h := dt / float(steps)
		for i in steps:
			var acc := (tgt - cur) * (wj * wj) - vel * (2.0 * SPRING_ZETA * wj)
			vel += acc * h
			if vmax > 0.0 and vel.length() > vmax:
				vel = vel.normalized() * vmax
			cur += vel * h
		pose[name] = cur
		_pose_vel[name] = vel
		(joints[name] as Node3D).rotation = cur + (_sec.get(name, Vector3.ZERO) as Vector3)
	if (st == PlayerController.State.VAULT and String(player.vault.get("kind", "")) in ["Kong Vault", "Double Kong", "Dive Kong"]) \
			or (st == PlayerController.State.AIR and player.air_kind == "dive" and not player.tricks.has_rotation()):
		_empareja_brazos(dt)
	var direct := st in [PlayerController.State.ROLL, PlayerController.State.VAULT, PlayerController.State.SKILL]
	body_drop = drop if st == PlayerController.State.SKILL or mocap_active == "rendija" else lerpf(body_drop, drop, 1.0 - exp((-70.0 if st == PlayerController.State.SLIDE else -18.0) * dt))
	if st == PlayerController.State.AIR and _inclina > 0.0 and player.tricks.has_rotation():
		tilt = Basis(Vector3.RIGHT, -_inclina) * tilt
	elif not _dry and st != PlayerController.State.AIR:
		_inclina = move_toward(_inclina, 0.0, dt * 1.8)
		if player.jump_load > 0.0:
			_carga_br = move_toward(_carga_br, 0.0, dt * 16.0)      # empuja: los brazos sueltan hacia arriba
		elif player.land_timer > 0.1:
			_carga_br = move_toward(_carga_br, 0.0, dt * 3.0)
	_tilt = tilt if direct else _tilt.slerp(tilt, 1.0 - exp(-(16.0 if st == PlayerController.State.CRASH else 70.0 if st == PlayerController.State.SLIDE or st == PlayerController.State.GROUND and player.jump_load > 0.0 and player.patea_uno() else 22.0) * dt))
	var trick_basis := player.tricks.basis if st in [PlayerController.State.AIR, PlayerController.State.SWIM] else Basis()
	pivot.basis = (trick_basis * _tilt).orthonormalized()
	if st in [PlayerController.State.ROLL, PlayerController.State.CRASH]:
		_apoya_v = move_toward(_apoya_v, 1.0, dt / 0.07)
	else:
		_apoya_v = move_toward(_apoya_v, 0.0, dt / 0.16)
	pivot.position = Vector3(0.0, COM_HEIGHT - body_drop - (player.recogido if st == PlayerController.State.AIR else 0.0), 0.0) + _vaiven   # (los apoyos desplazan el cuerpo cada fotograma)
	if st == PlayerController.State.GROUND and player.manos_en.has("cuerpo"):
		pivot.position.z = -float(player.manos_en.cuerpo.adelante)
	elif st == PlayerController.State.GROUND and _ult_manos.has("hl") and _manos_w > 0.02:
		# Los pies se quedan atrás lo que piden los brazos: codos casi estirados, no encogidos contra la cara
		pivot.position.z = 0.0
		var hom := ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position) * 0.5
		var al := hom - ((_ult_manos.hl as Vector3) + (_ult_manos.hr as Vector3)) * 0.5
		var hay: float = al.dot(_ult_manos.n)
		var pide := sqrt(maxf(0.52 * 0.52 - al.y * al.y, 0.04))      # cuanto más bajas las manos, más cerca el cuerpo
		_retro = lerpf(_retro, clampf(pide + 0.03 - hay, 0.0, 0.8), 1.0 - exp(-12.0 * dt))
		pivot.position.z = _retro * _manos_w
	else:
		_retro = 0.0
	if _prec_pies > 0.0:
		SaltoPrecision.planta(self, _prec_pies, _prec_suelo)
	var bar_swing := st == PlayerController.State.HANG and player.hang.has("pivot")
	if _was_bar and not bar_swing:
		# Recién soltado de la barra: el cuerpo vuelve a vertical en unas décimas (no de golpe)
		_tilt = Basis(Vector3.RIGHT, _last_bar_angle)
		pivot.basis = (trick_basis * _tilt).orthonormalized()
	_was_bar = bar_swing
	if bar_swing:
		_last_bar_angle = _bar_angle()
		# Balanceo en barra: el cuerpo entero gira alrededor de las manos (los pies van en el péndulo);
		# en apoyo / vuelta de cadera gira alrededor de la barra a la altura de la cadera
		var rb := Basis(Vector3.RIGHT, _bar_angle()) * Basis(Vector3.UP, PI * float(player.hang.get("turn", 0.0)))
		pivot.basis = rb * pivot.basis
		pivot.position = rb * pivot.position
	if st == PlayerController.State.AIR and player.tricks.sin_fuerza != 0.0 and not player.tricks.a_manos():
		# llega tumbado: el cuerpo baja del todo y toca el suelo cuando toca el jugador (antes golpeaba en el aire)
		pivot.global_position.y -= maxf(_mas_bajo() - player.global_position.y, 0.0) * smoothstep(0.35, 1.0, player.tricks.sf_p)
	if _apoya_v > 0.0 and st in [PlayerController.State.ROLL, PlayerController.State.CRASH, PlayerController.State.GROUND]:
		apoya_cuerpo(_apoya_v)
		if st != PlayerController.State.GROUND:
			body_drop = COM_HEIGHT - pivot.position.y        # al ponerse de pie sale desde esta altura
	if st != PlayerController.State.HANG:
		_hang_off = Vector3.ZERO
	if st != PlayerController.State.CLIMB_UP:
		_climb_edge_ok = false
		esc_ult = {}
		esc_manos = {}
		esc_pies = {}
		esc_aparta = Vector3.ZERO
	if st != PlayerController.State.VAULT:
		_vault_off = Vector3.ZERO
	if st == PlayerController.State.VAULT:
		_vault_support()
	elif bar_swing:
		_bar_support()
	elif st == PlayerController.State.HANG and not player.hang.is_empty():
		_hang_support(dt)
	elif st == PlayerController.State.CLIMB_UP and not player.climb.is_empty():
		if player.climb.has("esc"):
			EscaladaPose.apoya(self)
		else:
			_climb_support()
	elif st == PlayerController.State.GROUND and not player.rail.is_empty() and ik_enabled:
		_rail_feet()
	elif st == PlayerController.State.GROUND and player.manos_en.has("cuerpo") and ik_enabled:
		var cp: Dictionary = player.manos_en.cuerpo
		_solve_contacts({}, dt, {"fl": cp.pw, "fr": cp.pw}, _pies_en(cp.pies))
		_rumbo_pies(cp.pw)
		if human:
			AgarreMec.manos(self, player.manos_en.agarre)
	elif st == PlayerController.State.GROUND and _manos_w > 0.02 and _ult_manos.has("hl") and ik_enabled:
		var apy := {"hl": _ult_manos.hl, "hr": _ult_manos.hr}
		if _ult_manos.has("avance"):
			var cm: Vector3 = ((apy.hl as Vector3) + (apy.hr as Vector3)) * 0.5
			apy.merge(_pies_en(AgarreMec.pasos(_ult_manos.avance, Vector3(cm.x, player.global_position.y, cm.z), _ult_manos.n, _ult_manos.get("base", 0.0))))
		var pw := {}
		for c in apy: pw[c] = _manos_w
		_solve_contacts({}, dt, pw, apy)
		if apy.has("fl"):
			_rumbo_pies(_manos_w)
		if human and _manos_w > 0.5:
			for side in ["l", "r"]:
				var mn: Vector3 = _ult_manos.n
				human.hand_goals[side] = [(_ult_manos["h" + side] as Vector3) + mn * 0.05 - Vector3.UP * 0.05, (mn * 0.3 + Vector3.DOWN + global_basis.x * (0.55 if side == "r" else -0.55)).normalized(),
					(Vector3.UP + global_basis.x * (-0.15 if side == "r" else 0.15)).normalized(), -mn, 1.0]
	elif st == PlayerController.State.GROUND and player.pivote.activo and player.jump_load <= 0.0 and ik_enabled:
		pivota.pies(self, player.pivote)
	elif st == PlayerController.State.GROUND and player.arrancada.activo and player.jump_load <= 0.0 and ik_enabled:
		arranca.pies(self, player.arrancada)
	elif st == PlayerController.State.GROUND and player.apoyo_lat.activo:
		var pc := "fr" if player.apoyo_lat.pierna > 0.0 else "fl"
		_solve_contacts({}, dt, {pc: player.apoyo_lat.peso()}, {pc: player.apoyo_lat.punto + Vector3.UP * SOLE})
	elif st == PlayerController.State.CRASH and Caidas.de_rodilla(player.caida) and player.caida_t > player.caida_dur - Caidas.ALZA_ROD:
		_se_alza(dt, ground_contacts)
	elif st == PlayerController.State.CRASH and String(player.caida.tipo) == "manos" and player.caida_t < player.caida_dur - Caidas.ALZA_ROD:
		_planta_palmas()
	elif st == PlayerController.State.GROUND and player.zancada.cargando:
		var ap := Unilateral.apoyo(self)
		_solve_contacts({}, dt, {ap[0]: ap[1]}, {ap[0]: ap[2]})
	else:
		if st == PlayerController.State.GROUND and spd <= 0.3 and ground_contacts.is_empty() and _apoya_v <= 0.0 and player.jump_load <= 0.0 and ik_enabled:
			_asienta_reposo()
		var gira: bool = st == PlayerController.State.SKILL and player.skill.get("id", "") == "one_foot_cork" and player.skill.has("apoyo")
		if gira:
			# La media planta de apoyo queda clavada y el talón gira a su alrededor con el cuerpo
			if float(player.skill.s) * float(player.skill.dur) < 0.36:
				var gyc := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
				_no_roza("fr" if int(player.skill.side) > 0 else "fl", (gyc if gyc != -INF else player.global_position.y) + SOLE + 0.17)
			var ca := "fl" if int(player.skill.side) > 0 else "fr"
			var fa := (player.skill.facing0 as Vector3).rotated(Vector3.UP, float(player.skill.get("giro", 0.0)))
			var gya := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
			# (la malla mide un poco distinto que el esqueleto de apoyo: se corrige con la planta que se ve)
			if human and human.skeleton and float(smp.contacts[ca]) > 0.9:
				var hb: int = human.skeleton.find_bone("ball_" + ca.substr(1, 1))
				var ve: Vector3 = (human.skeleton.global_transform * human.skeleton.get_bone_global_pose(hb)).origin
				if not player.skill.has("planta"):
					player.skill.planta = ve
					player.skill.corrige = player.skill.get("corrige", Vector3.ZERO)
				var er: Vector3 = (player.skill.planta as Vector3) - ve
				player.skill.corrige = ((player.skill.corrige as Vector3) + Vector3(er.x, 0.0, er.z) * 0.35).limit_length(0.08)
			elif player.skill.has("planta") and float(smp.contacts[ca]) <= 0.0:
				player.skill.erase("planta")          # en el saltito: al volver a caer se clava donde caiga
			var pa: Vector3 = player.skill.apoyo - fa * 0.13 + player.skill.get("corrige", Vector3.ZERO)
			_solve_contacts(smp.contacts, dt, {ca: smp.contacts[ca]}, {ca: Vector3(pa.x, (gya if gya != -INF else player.global_position.y) + SOLE + _talon(ca), pa.z)})
		elif st == PlayerController.State.SKILL and (String(player.skill.get("id", "")).begins_with("patada_") or player.skill.get("id", "") == "axe"):
			# El pie que recibe se queda donde ha caído y es el cuerpo el que pasa por encima (player.skill.deriva lo arrastra)
			var ca := "fr" if (player.skill.id != "patada_detras") == (int(player.skill.side) > 0) else "fl"
			var en := limb_end(ca)
			if not player.skill.has("planta"):
				player.skill.planta = en
			var pl := player.skill.planta as Vector3
			if float(smp.contacts[ca]) <= 0.0:      # ya se ha levantado apoyado en la otra: da el paso y se junta
				player.skill.planta = en
				pl = en
			player.skill.deriva = Vector3(pl.x - en.x, 0.0, pl.z - en.z)
			var gya := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
			_solve_contacts(smp.contacts, dt, {ca: smp.contacts[ca]}, {ca: Vector3(pl.x, (gya if gya != -INF else player.global_position.y) + SOLE + _talon(ca), pl.z)})
			if player.skill.id == "axe":      # todo a un pie: la que patea pasa rozando, pero nunca toca
				var li := "fl" if ca == "fr" else "fr"
				_no_roza(li, (gya if gya != -INF else player.global_position.y) + SOLE + 0.29)
		elif _recibe_uno(st):
			# El pie que recibe no patina: el cuerpo pasa por encima mientras la libre barre y patea
			var ca := ("fl" if int(player.skill.side) > 0 else "fr") if st == PlayerController.State.SKILL else ("fr" if player.one_foot_side < 0 else "fl")
			if _uno_planta == Vector3.INF: _uno_planta = limb_end(ca)
			var po := player.global_position
			var va := Vector2(_uno_planta.x - po.x, _uno_planta.z - po.z).limit_length(0.36)
			_uno_planta = Vector3(po.x + va.x, 0, po.z + va.y)
			var gya := player.sensor.ground_below(po + Vector3.UP * 0.5)
			var cs: Dictionary = smp.get("contacts", ground_contacts)
			_solve_contacts(cs, dt, {ca: cs.get(ca, 1.0)}, {ca: Vector3(_uno_planta.x, (gya if gya != -INF else po.y) + SOLE + minf(_talon(ca), 0.008), _uno_planta.z)})
			if human and gya != -INF: human.pie_pisa[ca.substr(1)] = gya
			if st == PlayerController.State.GROUND or float(player.skill.s) * float(player.skill.dur) < 0.35:
				_no_roza("fl" if ca == "fr" else "fr", (gya if gya != -INF else po.y) + SOLE + 0.17)
		else:
			_solve_contacts(smp.get("contacts", ground_contacts), dt)
			if st == PlayerController.State.GROUND and _tronco_w > 0.0 and ground_contacts.is_empty() and not smp.has("contacts") and ik_enabled and not _dry:
				_pisa_corriendo(dt, spd)
			else:
				_pisa.clear()
		if sacude >= 0.0 and st == PlayerController.State.GROUND:
			_sacude_manos()
	_gira_en_centro(st, dt)
	var lift := 0.0
	var snap := 0.0
	if st == PlayerController.State.VAULT:
		snap = _vault_snap(player.vault_progress(), dt)
		pivot.global_position -= Vector3.UP * snap
		lift = _vault_lift(player.vault_progress())
		pivot.global_position += Vector3.UP * lift
	else:
		_snap = 0.0
		_snap_exit = -1.0
	if not _dry:
		_vault_exit_height(st)
		_no_frena(st, dt)
	if player.canto_vis > 0.0:                # sube el canto en unas décimas, no de golpe
		pivot.global_position.y -= player.canto_vis
		if not _dry:
			player.canto_vis = maxf(player.canto_vis - maxf(player.canto_vis * 12.0, 0.6) * dt, 0.0)
	if mocap_active != "rendija" and not (player.subida.act and human != null and human.subida != null):      # subiendo un muro bajo los pies los pone AtletaSubida · el hueco está medido: pasa entero sin tocar
		_depenetrate(st)
	if player.patada.w > 0.0:                 # el pie va a la tabla, esté como esté girado el cuerpo
		_limb_ik("f" + player.patada.lado, player.patada.punto, _smooth(player.patada.w))
	if st == PlayerController.State.VAULT:
		_alto_manos = masa().y
		_centro = masa() - global_position              # (lo usa _gira_en_centro al soltar las manos)
	if st == PlayerController.State.CLIMB_UP and player.climb.has("esc") and depen_offset != Vector3.ZERO:
		pivot.global_position -= depen_offset           # lo corrige EscaladaPose en los fotogramas siguientes, sin tirón
		esc_roza = Vector3(depen_offset.x, 0.0, depen_offset.z)
	if not _dry and st == PlayerController.State.VAULT:
		_vault_com = pivot.global_position.y - player.global_position.y
		_vault_ade = pivot.global_position - player.global_position
		_era_mortal = _kong_mortal() > 0.5
	if st == PlayerController.State.VAULT and (_ensayado or lift > 0.0 or snap > 0.0 or depen_offset != Vector3.ZERO) and not _last_ik.is_empty():
		# Las manos siguen apoyadas en la tapa; si el cuerpo tiene que ir más alto de lo que llegan
		# los brazos estirados, la mano se suelta (en ese instante el atleta va en el aire)
		var ik2 := _reachable(_last_ik, _last_targets)
		for k in ik2.keys():
			contact_w[k] = float(ik2[k])
		_solve_contacts({}, 0.0, ik2, _last_targets)
	if player.state == PlayerController.State.CRASH and String(player.caida.tipo) == "manos":
		_busca_w = 1.0 - smoothstep(0.3, 0.6, player.caida_t)
	if _busca_w > 0.0 and not _dry:
		for sd in ["l", "r"]: _flat_hand(sd, _busca_w)
	if not _dry:
		_ensayado = false
	# Las manos van a las espinillas (y al pecho) en ~0,2 s, no de golpe al cerrar el agrupado
	if not _dry:
		var air := st == PlayerController.State.AIR
		_grab_s = move_toward(_grab_s, grab_w if air else 0.0, dt * GRAB_RATE)
		_wrap_s = move_toward(_wrap_s, wrap_w if air else 0.0, dt * GRAB_RATE)
	if st == PlayerController.State.AIR and _grab_s > 0.01:
		_grab_shins(_grab_s)
	if st == PlayerController.State.AIR and _wrap_s > 0.01:
		_wrap_chest(_wrap_s)
	if st == PlayerController.State.AIR and player.air_kind == "dive" and player.kong_borde != Vector3.INF and ik_enabled:
		_busca_muro()
	if _dry:
		return
	if skin_body:
		skin_body.sync()
	if human:
		# Agarrarse a un borde o barra, subir y soltarse: el cuerpo pasa a otra pose muy distinta.
		# Durante un instante ningún hueso gira de golpe (se reparte en unos fotogramas)
		if st != _lim_state:
			var S := PlayerController.State
			if st in [S.HANG, S.CLIMB_UP] or _lim_state in [S.HANG, S.CLIMB_UP] or (_lim_state == S.AIR and st == S.GROUND):
				human.limit_t = 0.3
			var pared := [S.HANG, S.CLIMB_UP, S.WALLCLIMB, S.WALLRUN]
			if st in [S.HANG, S.CLIMB_UP] or _lim_state in pared and not st in pared: human.une()
			_lim_state = st
		var hang_grip: float = 1.0 if st == PlayerController.State.HANG or float(esc_ult.get("puno", 0.0)) > 0.5 else 0.0
		var apoyo := Vector2(contact_w.hl, contact_w.hr) if hang_grip == 0.0 else Vector2.ZERO      # palma abierta al apoyar
		_suelo_malla(st)
		if human.brazos:
			var vuela: bool = st == PlayerController.State.AIR and player.tricks.active
			var clava: bool = st == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe"      # la clavada de héroe lleva sus brazos puestos a mano
			human.brazos.activo = vuela or (st == PlayerController.State.SKILL and not clava) or st == PlayerController.State.AIR and _grab_s > 0.0
			human.brazos.agarre = _grab_s if vuela else 0.0
			human.brazos.cruzados = _wrap_s
			human.brazos.captura = vuela and mocap_active != "" and not last_kind in ["front", "webster"]
			# Un mortal de pared toca las piernas un instante: no da tiempo a coger la rodilla
			human.brazos.abre = vuela and player.tricks.takeoff_kind == "wall" and player.tricks.takeoff_detail == "palm"
			human.brazos.coge_rodilla = 1.0 if vuela and (last_kind in ["front", "webster"] or last_kind in ["back", "gainer", "chutada"] and mocap_active == "") and player.tricks.takeoff_kind != "wall" else 0.0
		if player.manos_en.has("cuerpo") and st == PlayerController.State.GROUND:
			grab_w = maxf(float(player.manos_en.agarre.l.w), float(player.manos_en.agarre.r.w)) * 0.86
		var cierra := grab_w if player.manos_en.has("cuerpo") and st == PlayerController.State.GROUND else maxf(minf(grab_w, 0.22), human.brazos.peso * 0.22) if human.brazos and hang_grip == 0.0 else maxf(grab_w, hang_grip)      # la mano se ajusta a la espinilla
		if human.brazos and hang_grip == 0.0 and not player.manos_en.has("cuerpo"):
			apoyo = apoyo.max(Vector2.ONE * human.brazos.peso * lerpf(0.6, 0.4, human.brazos.rodilla))      # la pierna es más gruesa que el puño: la mano la abraza casi abierta
		var ajusta: bool = human.brazos and human.brazos.activo and st == PlayerController.State.AIR and (_grab_s > 0.0 or human.brazos.peso > 0.0)
		ajusta = ajusta or st == PlayerController.State.CRASH           # caídas: sus apoyos en el suelo se midieron con el hombro bajo
		human.agarrando = move_toward(human.agarrando, 1.0 if ajusta else 0.0, dt * (14.0 if ajusta else 3.0))
		human.mano_fija = Vector2(contact_w.hl, contact_w.hr)      # apoyadas: el hombro sube pero la palma no se mueve
		human.apoyo_plano.clear()
		if st == PlayerController.State.VAULT and ik_enabled and String(player.vault.get("kind", "")) in PlayerController.KONG_KINDS:
			var al_frente := ObstacleSensor.flat(player.vault.dir).normalized()
			for sd in ["l", "r"]:
				var wk: float = contact_w["h" + sd]
				var q: Vector3 = limb_end("h" + sd)
				var al := ObstacleSensor.flat(q - (player.vault.p0 as Vector3)).dot(al_frente)
				# también justo al soltar: la muñeca se despega primero y los dedos no se clavan al irse
				if wk > 0.0 or (al > float(player.vault.front) - 0.4 and al < float(player.vault.front) + float(player.vault.depth) + 0.15 and q.y < float(player.vault.top_y) + PALMA_ALTO + (0.24 if wk > 0.0 else 0.45)):
					var tapa := float(player.vault.top_y) + PALMA_ALTO
					# de camino sigue su arco; ya a ras de la tapa, la palma va plana y nunca por debajo
					var ras := _smooth((0.24 - (q.y - tapa)) / 0.12) if wk > 0.0 else _smooth((0.45 - (q.y - tapa)) / 0.35)
					if wk <= 0.0:
						ras *= _smooth((al - float(player.vault.front) + 0.4) / 0.25)      # al irse hacia atrás la mano gira poco a poco, no de golpe en el canto
					if wk > 0.0 and _last_targets.has("h" + sd):
						q = Vector3(_last_targets["h" + sd].x, q.y, _last_targets["h" + sd].z)
					human.apoyo_plano[sd] = [Vector3(q.x, maxf(q.y, tapa), q.z), al_frente, maxf(wk, ras), tapa, wk,
						al_frente.cross(Vector3.UP) * (0.75 if sd == "r" else -0.75) - al_frente * 0.6 + Vector3.UP * 0.15]
					if sd == "l": apoyo.x = maxf(apoyo.x, ras)      # mientras siga a ras, los dedos no se cierran contra la tapa
					else: apoyo.y = maxf(apoyo.y, ras)
			human.mano_fija = Vector2(maxf(contact_w.hl, float(human.apoyo_plano.l[2]) if human.apoyo_plano.has("l") else 0.0), maxf(contact_w.hr, float(human.apoyo_plano.r[2]) if human.apoyo_plano.has("r") else 0.0))
		_palma_heroe(st)
		if human.nuevo and human.choque == null:
			human.choque = AtletaChoque.new(human)
			human.escalera = AtletaEscalera.new(human)
			human.baja_escalera = player.escalera
			human.subida = AtletaSubida.new(human)
			human.sube_muro = player.subida
			human.muro = AtletaMuro.new(human)
			human.trepa = AtletaTrepa.new(human)
		if human.choque:
			var ch := human.choque
			apoyo = apoyo.max(ch.abre())
			ch.excluye = [player.get_rid()]
			ch.excluye.append_array(_barra_agarrada())
			ch.pasa = _sobre_muro(st)
			ch.recibe = _recibe_pared(st, get_process_delta_time())
			if ch.recibe.is_empty(): ch.recibe = _roza_pared(st)
			ch.centro = player.global_position + Vector3.UP * 0.9
			if mocap_active == "rendija": ch.centro = pivot.global_position      # tumbado: el centro del cuerpo va por el hueco
			ch.suelo = player.global_position.y if st != PlayerController.State.AIR else player.global_position.y - 0.05
			human.muro_n = Vector3.ZERO
			human.trepa_n = Vector3.ZERO
			if st == PlayerController.State.WALLCLIMB and player.wall.has("normal") and player.palm_t <= 0.0:
				var nt := ObstacleSensor.flat(player.wall.normal).normalized()
				var ot := player.global_position + Vector3.UP * 0.7
				var ht := player.sensor.ray(ot, ot - nt * 1.1)
				if not ht.is_empty():
					human.trepa_n = nt; human.trepa_p = ht.position
			if st == PlayerController.State.WALLRUN and player.wall.has("normal"):
				var nm := ObstacleSensor.flat(player.wall.normal).normalized()
				var om := player.global_position + Vector3.UP * 0.9
				var hm2 := player.sensor.ray(om, om - nm * 1.1)
				if not hm2.is_empty():
					human.muro_n = nm; human.muro_p = hm2.position; human.muro_v = player.velocity
			ch.agarra = st in [PlayerController.State.HANG, PlayerController.State.CLIMB_UP]
			ch.manos = Vector2.ONE if ch.agarra else Vector2(contact_w.hl, contact_w.hr)
		human.jugador = player.global_position
		human.en_vuelta = st == PlayerController.State.SKILL or (st == PlayerController.State.AIR and player.tricks.active)
		human.manos_firmes = st == PlayerController.State.CRASH and Caidas.de_rodilla(player.caida)
		if not human.manos_firmes:
			human._firme.clear()
		human.calma = 0.4 if st == PlayerController.State.CRASH or (st == PlayerController.State.AIR and player.tricks.sin_fuerza != 0.0 and player.tricks.sf_p > 0.4) else maxf(human.calma - dt, 0.0)
		human.pisando = st in [PlayerController.State.GROUND, PlayerController.State.ROLL]
		if gestos == null and human.nuevo and human.choque: gestos = GestosManos.new(human)
		if st == PlayerController.State.AIR: _caida_v = minf(_caida_v, player.velocity.y)
		elif _caida_v < 0.0:
			if gestos and st in [PlayerController.State.GROUND, PlayerController.State.ROLL] and _caida_v < -9.0: gestos.tras_caida()
			_caida_v = 0.0
		var plantado: bool = st == PlayerController.State.GROUND and player.speed() < 0.4 and player.wish_dir().length() < 0.1
		if gestos: gestos.ocupado = idle_action != ""; gestos.vida(dt, plantado and sacude < 0.0 and atiende < 0.5 and _manos_w < 0.05)
		if gestos and human.mirada: human.mirada.ladea = gestos.cabeza()
		if gestos and gestos.clase == "suela" and gestos.rasca >= 0.0:      # el peso pasa a la otra pierna, que no se mueve del sitio
			var dr := global_basis.x
			var su := gestos.suela(dr, -global_basis.z)
			pivot.global_position += -dr * float(su.s) * 0.105 * smoothstep(0.0, 0.7, float(su.w)) - Vector3.UP * 0.018 * float(su.w)
			var e2: String = su.otro
			human.pies_fin[e2] = {"tob": gestos._pie.tob2, "bola": gestos._pie.bola2, "w": 1.0, "polo": -global_basis.z, "mira": gestos._pie.bola2 - gestos._pie.tob2, "suelto": 0.0}
			human.pies_fin[gestos._rs] = {"tob": su.tob, "bola": gestos._pie.bola, "w": 1.0 - smoothstep(0.0, 0.10, float(su.w)), "polo": su.polo, "mira": gestos._pie.bola - gestos._pie.tob, "suelto": 0.10 - 0.46 * float(su.w)}
		if gestos and (plantado or gestos.vivo()) and human.manos_fin.is_empty():
			gestos.suelta = not plantado and not gestos.aguanta
			gestos.aplica(dt)
		elif not human.dedos_gesto.is_empty(): human.dedos_gesto.clear()
		var clavado: bool = st == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe" and heroe_t(player.skill) < 1.50
		human.dedos_abanico = move_toward(human.dedos_abanico, 1.0 if clavado else 0.0, dt * 8.0)
		if clavado:      # palma entera con los dedos abiertos; la otra mano, relajada y separada
			var ht := heroe_t(player.skill)
			var puno := smoothstep(0.72, 0.96, ht)      # al erguirse cierra los puños
			var suelta_p := 1.0 - smoothstep(1.38, 1.50, ht)
			human.dedos_gesto["r"] = [[puno, puno, puno, puno, puno * 0.85], suelta_p]
			human.dedos_gesto["l"] = [[lerpf(0.14, 1.0, puno), lerpf(0.18, 1.0, puno), lerpf(0.22, 1.0, puno), lerpf(0.26, 1.0, puno), lerpf(0.1, 0.85, puno)], suelta_p]
			human.dedos_abanico = minf(human.dedos_abanico, 1.0 - puno)
		if st == PlayerController.State.VAULT and player.vault.get("lanzado", false) or player.empuje.activo: human.brazos_t = 0.3
		if player.zancada.cae.has("paso"): human.piernas_t = 0.1
		human.canto = _canto_que_pasa()
		human.sync(cierra, apoyo)      # colgado: puños cerrados alrededor de la barra/borde
		if joyas == null and human.pro and human.choque:
			joyas = Joyas.new(human); add_child(joyas)

## ANTI-ATRAVESAMIENTO: tras colocar la pose, ninguna parte del cuerpo puede quedar dentro de un
## obstáculo, una pared o el suelo (rodillas, espinillas, pies con el grosor de la pierna, cadera,
## pecho, cabeza y codos; las manos sí se apoyan). Si alguna entra, el cuerpo se desplaza lo justo
## hacia la superficie más cercana (encima del obstáculo, fuera de la pared...).
const DEPEN_MAX := 0.6
const DEPEN_THICK := 0.055                # radio de la pierna (la parte de abajo de la rodilla)
var depen_offset := Vector3.ZERO          # último desplazamiento aplicado (para pruebas)
var depen_info := ""                      # qué punto lo provocó (diagnóstico)

func _body_check_points(st: int) -> Array:
	var pts := []
	var low := Vector3(0, -DEPEN_THICK, 0)
	for sd in ["l", "r"]:
		var hip: Node3D = joints["hip_" + sd]
		var kn: Node3D = joints["knee_" + sd]
		var hp := hip.global_position
		var kp := kn.global_position
		var foot: Vector3 = kn.global_transform * Vector3(0, -LEG_L2, 0)
		pts.append(hp.lerp(kp, 0.5) + low)
		pts.append(kp + low)
		pts.append(kp.lerp(foot, 0.5) + low)
		if st != PlayerController.State.GROUND:
			pts.append(foot + low * 0.5)             # de pie, el pie apoya en el suelo
		else:
			pts.append(foot + Vector3(0, 0.08, 0))  # corriendo contra un muro bajo: el pie no entra en él
		pts.append((joints["elbow_" + sd] as Node3D).global_position)
	pts.append((joints.pelvis as Node3D).global_position)
	var nk: Node3D = joints.neck
	pts.append(nk.global_position.lerp((joints.spine as Node3D).global_position, 0.5))
	pts.append(nk.global_transform * Vector3(0, 0.12, 0))
	return pts

## Pasando por encima de algo en lo que se apoya (salto de valla, pie o mano en el muro): el cuerpo libra por arriba, no se le empuja hacia atrás.
func _sobre_muro(st: int) -> bool:
	return st == PlayerController.State.VAULT or player.apoyo_lat.activo and player.apoyo_lat.frente or player.empuje.activo and player.empuje.t < player.empuje.th + 0.2

func _depenetrate(st: int) -> void:
	depen_offset = Vector3.ZERO
	if not is_inside_tree() or st in [PlayerController.State.SWIM, PlayerController.State.CRASH]:
		return
	var space := get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	var fuera: Array[RID] = [player.get_rid()]
	fuera.append_array(_barra_agarrada())
	q.exclude = fuera
	var fwd := ObstacleSensor.flat(player.facing).normalized()
	if fwd == Vector3.ZERO:
		fwd = Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	var dirs := [Vector3.UP, -fwd, fwd, right, -right]
	var total := Vector3.ZERO
	for it in 3:
		var best := Vector3.ZERO
		var pts := _body_check_points(st)
		for pi in pts.size():
			var p: Vector3 = pts[pi] + total
			q.position = p
			if space.intersect_point(q, 1).is_empty():
				continue
			var push := _exit_push(space, p, dirs, _sobre_muro(st) and total.y < 0.25)
			if push.length() > best.length():
				best = push
				depen_info = "punto %d en %s" % [pi, str(p.snapped(Vector3.ONE * 0.01))]
		if best == Vector3.ZERO:
			break
		total += best
	if total == Vector3.ZERO:
		return
	total = total.limit_length(DEPEN_MAX)
	depen_offset = total
	pivot.global_position += total

## En los ejercicios de barra (a caballo, plantillas, vertical) el cuerpo se apoya en ella a propósito: no hay que apartarlo.
func _barra_agarrada() -> Array[RID]:
	var out: Array[RID] = []
	if player.state != PlayerController.State.HANG or not player.hang.has("pivot"):
		return out
	if not (player.hang.has("brazo") or String(player.hang.get("mode", "")) in ["corte", "cabal", "mill"]):
		return out
	var q := PhysicsPointQueryParameters3D.new()
	q.position = player.hang.pivot
	for r in get_world_3d().direct_space_state.intersect_point(q, 4):
		out.append(r.rid)
	return out

## Vector más corto para sacar un punto de dentro de un objeto (rayo desde fuera hacia el punto).
func _exit_push(space: PhysicsDirectSpaceState3D, p: Vector3, dirs: Array, prefer_up := false) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	if prefer_up:
		# Subir solo si la parte está cerca de la tapa (pasando por encima); si choca contra la cara
		# del obstáculo (p. ej. la rodilla al despegar pegado a él) se aparta, no se eleva el cuerpo
		var uq := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p)
		uq.exclude = [player.get_rid()]
		var uh := space.intersect_ray(uq)
		if uh.is_empty() or float(uh.position.y) - p.y > 0.3:
			prefer_up = false
	for d: Vector3 in dirs:
		var from := p + d * 0.6
		var rq := PhysicsRayQueryParameters3D.create(from, p)
		rq.exclude = [player.get_rid()]
		var hit := space.intersect_ray(rq)
		if hit.is_empty():
			continue
		var dist := ((hit.position as Vector3) - p).length()
		# En un vault el cuerpo pasa POR ENCIMA del obstáculo: se prefiere subir a echarse atrás
		var score := dist * (2.5 if prefer_up and d != Vector3.UP else 1.0)
		if score < best_d:
			best_d = score
			best = d * (dist + 0.025)
	return best

## Caída con captura real de cuerpo entero: entra en 0,1 s y, ya de pie, devuelve el cuerpo en 0,3 s.
## SALTO DESDE PARADO, a dos pies y sin truco: captura real. La carga dura lo que tarde el jugador en despegar, el vuelo lo que
## dure de verdad (recoge las rodillas a mitad y saca los pies al llegar) y al caer se hunde y se levanta como en la toma.
var _parado_n := 0                    # 0 nada · 1 carga · 2 vuelo · 3 recepción
var _parado_dir := Vector3.FORWARD
func _salto_parado(st: int) -> bool:
	var S := PlayerController.State
	var c := ClipCuerpo.carga("salto_parado")
	var t := -1.0
	if st == S.GROUND and player.jump_load > 0.0 and player.jump_load_kind == "stand" and player.jump_flip == "jump" and not player.batida_uno \
			and player.rail.is_empty() and not player.chain.active() and not player.carga_prec and player.hop_q.is_empty() and player.speed() < 1.5:
		_parado_n = 1
		_parado_dir = player.facing
		t = lerpf(float(c.marcas.baja), float(c.marcas.despega), clampf(1.0 - player.jump_load / maxf(player.jump_load_total, 0.01), 0.0, 1.0))
	elif st == S.AIR and player.cae_barra and not player.tricks.active and player.air_kind == "precision" and player.rail_hop.is_empty() and player.time_to_ground() < 1.6:
		# De la barra al suelo: las piernas cuelgan, se recogen un poco y buscan el suelo juntas y debajo del cuerpo
		var ab := player.tricks.air_time
		_parado_n = 2
		_parado_dir = player.facing
		t = lerpf(lerpf(float(c.marcas.despega), float(c.marcas.llega), 0.35), float(c.marcas.llega), clampf(ab / maxf(ab + player.time_to_ground(), 0.1), 0.0, 1.0))
		human.capa_w = minf(human.capa_w, _smooth((ab - 0.05) / 0.25))
	elif st == S.AIR and _parado_n in [1, 2] and player.air_kind == "stand" and not player.tricks.active and not player.intent.action_held:
		var at := player.tricks.air_time
		var q := clampf(at / maxf(at + player.time_to_ground(), 0.1), 0.0, 1.0)
		if player.time_to_ground() < 1.2:
			_parado_n = 2
			_parado_q = maxf(_parado_q, q) if at > 0.02 else q
			t = lerpf(float(c.marcas.despega), float(c.marcas.llega), _parado_q)
	elif st == S.GROUND and _parado_n >= 2 and player.jump_load <= 0.0 and player.intent.move.length() < 0.2 and player.speed() < 2.0:
		_parado_n = 3
		t = float(c.marcas.llega) + player.land_timer
		if t > c.dur - 0.05: t = -1.0
	if t < 0.0:
		_parado_n = 0
		return false
	human.capa = c
	human.capa_t = t
	human.capa_rumbo = _parado_dir
	return true

var _parado_q := 0.0
const ESPRINT_IZQ := 0.90      # punto de la zancada de captura con la pierna izquierda más adelantada
var _capa_sigue := false
var _rebota := false                  # acaba de hacer la rondada
const REBOTA_SUELTA := 0.17           # s de vuelo en los que la captura cede el cuerpo al mortal
var _quieto := 0.0             # s que lleva parado: cruzar la velocidad cero en una media vuelta no es salir de parado
var _apoyo_s := "l"
var _apoyo_p := Vector3.ZERO
var _de_parado := 0.0          # s que quedan de la salida desde parado
var _capa_n := 0
## BATIDA EN CARRERA y primer apoyo al caer: el pie que se ve delante pisa, se queda clavado mientras el cuerpo le pasa por encima
## y solo se suelta cuando ya ha empujado.
const BATIDA_DELANTE := 0.26            # m por delante de la cadera donde cae el pie
const BATIDA_TRAS := 0.36               # m por detrás donde se suelta
var _bat := {}
var _volaba_largo := false
func _clava_batida(st: int, dt: float) -> void:
	var v := player.horizontal_velocity()
	var suelo := st == PlayerController.State.GROUND
	var empieza := ""
	if suelo and player.batida_v > 0.0 and player.jump_flip in ["jump", "gainer"]:
		if _bat.is_empty() or _bat.tipo != "sale": empieza = "sale"
	elif suelo and _volaba_largo and v.length() > 3.0 and player.stun <= 0.0 and player.jump_load <= 0.0: empieza = "cae"
	_volaba_largo = st == PlayerController.State.AIR and player.air_kind == "long"
	if empieza != "":
		var d := v.normalized()
		var cad := player.get_global_transform_interpolated().origin
		var del := "l" if (human.punta("l") - human.punta("r")).dot(d) > 0.0 else "r"
		var sd := del
		for s: String in ["l", "r"]:      # si un pie ya está pisando y no se ha quedado atrás, es ese
			if empieza == "sale" and human.suela_y(s) < ground_y + 0.035 and (_tobillo(s) - cad).dot(d) > -0.12: sd = s
		var p := _tobillo(sd)
		var x := (p - cad).dot(d)
		var pisa := human.suela_y(sd) < ground_y + 0.035
		if not pisa or empieza == "cae": p += d * (maxf(BATIDA_DELANTE, minf(x, 0.38)) + v.length() * 0.025 - x)
		_bat = {"sd": sd, "p": p, "t": 0.0, "tipo": empieza, "w": 1.0 if pisa and empieza == "sale" else 0.0, "d": d}
		if empieza == "sale":
			player.zancada.pierna = 1 if sd == "r" else -1
			if player.jump_flip == "jump":      # la libre pasa como en un paso de carrera: rodilla doblada y arriba
				human.une(0.16)
				human.une_rumbo = d
				human.une_delante = "l" if sd == "r" else "r"
		else:
			_fase_pisa(sd, 0.02)
			human.une(0.15)
			human.une_cae = sd      # el cuerpo sigue bajando y esta pierna pisa ya; la otra pierna se recoge poco a poco hacia atrás, sin latigazo a ras de suelo
	if _bat.is_empty(): return
	_bat.t += dt
	var tras := (player.get_global_transform_interpolated().origin - (_bat.p as Vector3)).dot(_bat.d)
	var suelta: bool = _bat.t > 0.4 or tras > BATIDA_TRAS or (not suelo if _bat.tipo == "cae" else st != PlayerController.State.AIR and player.batida_v <= 0.0)
	if _bat.tipo == "sale" and st == PlayerController.State.AIR:
		_bat.aire = float(_bat.get("aire", 0.0)) + dt      # la puntera aguanta en el suelo hasta que la pierna se ha estirado del todo
		suelta = _bat.aire > 0.034 or tras > 0.45
	_bat.w = move_toward(float(_bat.w), 0.0 if suelta else 1.0, dt / (0.07 if suelta else 0.034))
	if suelta and float(_bat.w) <= 0.0:
		_bat = {}
		return
	var sd2: String = _bat.sd
	var alto := _tobillo(sd2).y - human.suela_y(sd2)      # lo que levanta el tobillo la postura del pie (talón arriba al empujar)
	human.pie_clava[sd2] = [Vector3(_bat.p.x, ground_y + alto, _bat.p.z), _smooth(float(_bat.w))]

func _tobillo(sd: String) -> Vector3:
	var sk := human.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + sd))).origin
func _capa_caida(st: int) -> void:
	human.en_barra = move_toward(human.en_barra, 1.0 if st == PlayerController.State.HANG and player.hang.has("pivot") else 0.0, get_process_delta_time() / 0.15)
	var dt := get_process_delta_time()
	_clava_batida(st, dt)
	# ESPRINT DE CAPTURA: manda en llano y a la carrera; en salida, giros, escaleras, muros y cargas de salto manda lo suyo
	var zm := 0.0
	if st == PlayerController.State.GROUND and player.is_on_floor() and not player.arrancada.activo and not player.pivote.activo and player.jump_load <= 0.0 and player.stun <= 0.0 and player.get_floor_normal().y > 0.97:
		zm = _smooth((player.speed() - CORRE_DESDE) / 1.0) * smoothstep(0.35, 0.95, _tronco_libre)
		# DE PARADO A CORRER: la postura de carrera entra desde el primer instante y por el pie que ya está delante. Esperando a los
		# 2,2 m/s llegaba de pie y se tumbaba en tres fotogramas.
		var corre_ya: bool = player.intent.sprint or player.intent.move.length() > 0.93
		_quieto = _quieto + dt if player.speed() < 0.35 else _quieto if player.speed() < 2.0 and _de_parado == 0.0 else 0.0
		if player.speed() < 0.35: _de_parado = 0.0
		elif corre_ya and _quieto > 0.12 and _de_parado == 0.0 and player.speed() < 2.0 and human.zanc_w <= 0.0:
			_de_parado = 0.45
			_apoyo_s = "l" if (human.punta("l") - human.punta("r")).dot(player.facing) > 0.0 else "r"
			var skp := human.skeleton
			_apoyo_p = (skp.global_transform * skp.get_bone_global_pose(skp.find_bone("foot_" + _apoyo_s))).origin
			if player.dash_t > 0.0: _zanc_gr = 1.0
			_fase_pisa("l" if (human.punta("l") - human.punta("r")).dot(player.facing) > 0.0 else "r", 0.05)
		if _de_parado > 0.0:
			_de_parado = maxf(_de_parado - dt, 0.001)
			var ya := 0.45 - _de_parado
			if player.dash_t > 0.0: _sale_bajo = maxf(_sale_bajo, 0.15 * _smooth(ya / 0.10))      # sale agachado y sube poco a poco
			if ya < 0.20: human.pie_clava[_apoyo_s] = [_apoyo_p, 1.0 - _smooth((ya - 0.11) / 0.08)]      # el pie que empuja no se arrastra con el cuerpo
			if corre_ya: zm = maxf(zm, smoothstep(0.35, 2.4, player.speed()) * smoothstep(0.35, 0.95, _tronco_libre))
		for x in [human.escalera, human.subida, human.muro]:
			if x: zm *= 1.0 - float(x.w)
	var em: float = player.empuje.mano()
	if st == PlayerController.State.VAULT and String(player.vault.get("kind", "")) == "Reverse Vault" and not player.vault.get("mount", false) and player.vault.has("hands"):
		# REVERSO: la palma carga el peso en la tapa hasta que el brazo se ha estirado del todo
		var vr: Dictionary = player.vault
		var rh: Array = vr.hands[0]
		var rs := player.vault_progress()
		var rr := 0.1 / maxf(float(vr.duration), 0.3)
		var rw := smoothstep(float(rh[1]) - rr, float(rh[1]), rs) * (1.0 - smoothstep(float(rh[2]), float(rh[2]) + rr, rs))
		if rw > 0.0:
			var rd: Vector3 = vr.dir
			var rq: Vector3 = (vr.p0 as Vector3) + rd * (float(vr.front) + float(vr.depth) * float(rh[3])) + rd.cross(Vector3.UP).normalized() * float(rh[4])
			rq.y = float(vr.top_y) + PALMA_ALTO
			human.mano_planta[String(rh[0]).substr(1, 1)] = [rq, -rd + Vector3.UP * 0.3, rd, Vector3.DOWN, rw]
	if em > 0.0 and human.skeleton.find_bone("hand_l") >= 0:      # sideflip que empuja en el muro: la mano que queda más cerca de la tapa
		var eq: Vector3 = player.empuje.punto
		if em < 0.12 or _emp_lado == "":
			var sk0 := human.skeleton
			var dl := (sk0.global_transform * sk0.get_bone_global_pose(sk0.find_bone("upperarm_l")).origin).distance_to(eq)
			var dr := (sk0.global_transform * sk0.get_bone_global_pose(sk0.find_bone("upperarm_r")).origin).distance_to(eq)
			_emp_lado = "l" if dl < dr else "r"
		var ed: Vector3 = player.empuje.dir
		var el := ed.cross(Vector3.UP)      # bajo el hombro que empuja, no en el centro del muro
		eq += el * clampf(el.dot((human.skeleton.global_transform * human.skeleton.get_bone_global_pose(human.skeleton.find_bone("upperarm_" + _emp_lado)).origin) - eq), -0.35, 0.35)
		# La palma llega con el codo doblado, empuja y, en cuanto el brazo se ha estirado, suelta: no se queda pegada a la tapa
		# tirando del hombro (ni la busca si no llega).
		var skb := human.skeleton
		var hb := skb.global_transform * skb.get_bone_global_pose(skb.find_bone("upperarm_" + _emp_lado)).origin
		var largo := skb.get_bone_global_pose(skb.find_bone("upperarm_" + _emp_lado)).origin.distance_to(skb.get_bone_global_pose(skb.find_bone("lowerarm_" + _emp_lado)).origin) \
			+ skb.get_bone_global_pose(skb.find_bone("lowerarm_" + _emp_lado)).origin.distance_to(skb.get_bone_global_pose(skb.find_bone("hand_" + _emp_lado)).origin)
		var lejos := hb.distance_to(eq + Vector3.UP * PALMA_ALTO) / maxf(largo, 0.3)
		if player.empuje.t > player.empuje.th - 0.03 and lejos > 0.95: _emp_solto = true
		_emp_fuera = move_toward(_emp_fuera, 1.0 if _emp_solto else 0.0, dt / 0.05)
		em *= (1.0 - _emp_fuera) * (1.0 - smoothstep(0.98, 1.06, lejos))
		emp_lejos = lejos
		human.mano_salida[_emp_lado] = [eq + Vector3.UP * PALMA_ALTO, -ed + Vector3.UP * 0.3, ed, Vector3.DOWN, em, em]
		human.mano_planta[_emp_lado] = [eq + Vector3.UP * PALMA_ALTO, -ed + Vector3.UP * 0.3, ed, Vector3.DOWN, em]
	else:
		_emp_lado = ""
		_emp_solto = false
		_emp_fuera = 0.0
	if st == PlayerController.State.GROUND:
		var sk := human.skeleton
		var bl := sk.find_bone("hand_l")
		var br := sk.find_bone("hand_r")
		if bl >= 0 and br >= 0:      # la mano que se ve delante (la zancada la mueve la malla, no este esqueleto)
			player.brazo_delante = 1.0 if (sk.global_basis * (sk.get_bone_global_pose(bl).origin - sk.get_bone_global_pose(br).origin)).dot(player.facing) > 0.0 else -1.0
	var puntea := st == PlayerController.State.GROUND and player.punteo_v > 0.0
	human.prisa = 2.8 if puntea else 1.0
	human.zanc_w = move_toward(human.zanc_w, zm, dt / (0.09 if puntea else 0.24 if _de_parado > 0.002 else 0.16 if st == PlayerController.State.GROUND else 0.08))
	if human.zanc_w > 0.0:
		if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
		human.zanc_fase = (phase - _fase_izq) / TAU + ESPRINT_IZQ
		human.zanc_largo = 2.0 * player.speed() / _cadencia(player.speed())
		human.zanc_suelo = player.get_global_transform_interpolated().origin
		human.zanc_rumbo = -global_basis.orthonormalized().z
	human.braceo_sd = {"l": 1.0, "r": 1.0}
	human.braceo_abre = move_toward(human.braceo_abre, 0.0, dt / 0.30) if st == PlayerController.State.GROUND else 0.0      # tras el derrape el brazo de atrás se suelta poco a poco
	if human.braceo_abre <= 0.0: human.braceo_dobla = 0.0
	# braceo: en la salida lo marca cada despegue; corriendo, la propia zancada
	var enc := st == PlayerController.State.GROUND and player.arrancada.activo and player.jump_load <= 0.0
	human.sale_w = move_toward(human.sale_w, 1.0 if enc else 0.0, dt / (0.10 if enc else 0.25))
	human.braceo_w = move_toward(human.braceo_w, 1.0 if enc else zm, dt / (0.13 if st == PlayerController.State.GROUND else 0.08))
	if enc:
		human.braceo = arranca.braceo(player.arrancada)
		human.braceo_su = 0.40 * smoothstep(player.arrancada.carga + 0.30, player.arrancada.dur, arranca.tiempo(player.arrancada))
	elif st == PlayerController.State.GROUND and player.pivote.activo and player.pivote.derrape:      # sale del derrape: la mano del suelo sube a la frente
		var pi := player.pivote
		var sv := smoothstep(pi.ts - 0.03, pi.ts + 0.20, pivota.tiempo(pi))      # desde el empujón: una mano delante y la otra atrás, a tope
		# y antes, derrapando, el brazo de fuera va lanzado atrás y abierto, contra la inercia: de lado, con el tronco tumbado, el codo tapaba la cara
		var fue := smoothstep(pi.tb * 0.02, pi.tb * 0.42, pivota.tiempo(pi))
		var de := "l" if pi.lado > 0.0 else "r"
		var fu := "r" if pi.lado > 0.0 else "l"
		human.braceo_w = maxf(sv, fue)
		human.braceo = {de: sv, fu: -fue}
		human.braceo_sd = {de: sv / maxf(human.braceo_w, 0.001), fu: 1.0}
		human.braceo_abre = fue      # y en el disparo: codo atrás junto a la cadera, nunca por encima de la espalda
		human.braceo_dobla = PivotePose.carga(pi, minf(pivota.tiempo(pi), pi.ts))
		human.braceo_su = lerpf(0.35, 0.75, sv)
	elif zm > 0.0:
		var q := clampf(1.18 * cos(TAU * (human.zanc_fase - ESPRINT_IZQ)), -1.0, 1.0)      # llega al extremo y lo aguanta: brazos separados casi toda la zancada
		_brazo_suave = maxf(_brazo_suave - dt, 0.0)
		if human.braceo_w > 0.3 or _brazo_suave > 0.0: q = move_toward(float(human.braceo.r), q, (7.0 if _brazo_suave > 0.0 else 13.0) * dt)      # sigue donde lo dejó la salida
		human.braceo = {"l": -q, "r": q}
		human.braceo_su = move_toward(human.braceo_su, 1.0, dt / 1.3)
	if st == PlayerController.State.GROUND and player.pivote.activo:      # cambio de dirección: tronco y brazos no saltan de una postura a otra
		human.limit_t = maxf(human.limit_t, 0.22)
	if st == PlayerController.State.GROUND and human.limit_t > 0.0:
		human.tope_giro = 0.62
		if player.pivote.activo and player.pivote.derrape and pivota.tiempo(player.pivote) > player.pivote.ts: human.tope_piernas = 1.2
		elif not player.pivote.activo: human.tope_piernas = lerpf(1.2, 3.0, clampf(1.0 - human.limit_t / (0.36 if _brazo_suave > 0.0 else 0.22), 0.0, 1.0))      # se suelta poco a poco: al apagarse de golpe, la pierna recuperaba el retraso en un tirón
		elif player.pivote.activo and not player.pivote.derrape: human.tope_piernas = 2.0      # el pie llega a su apoyo cuando pisa: frenado, seguía resbalando ya "clavado"
	human.pasando = _sobre_muro(st)
	var heroe_de_pie := st == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe" and heroe_t(player.skill) > 0.66
	if st == PlayerController.State.GROUND and _rueda_t > 0.0:
		_rueda_t = maxf(_rueda_t - dt, 0.0)
		_rueda_pis = 1.0 if _rueda_t > 0.15 else _rueda_t / 0.15
	elif st == PlayerController.State.AIR and _tras > 0.0 and player.velocity.y < 0.0 and player.time_to_ground() < 0.26:
		# los pies buscan el suelo antes de llegar: al tocar ya están ahí y el cuerpo no cae de golpe a su sitio
		_rueda_pis = _smooth((0.26 - player.time_to_ground()) / 0.24) * minf(_tras, 1.0)
		_rueda_t = 0.45
	elif st != PlayerController.State.ROLL:
		_rueda_t = 0.0
		_rueda_pis = 0.0
	if st != PlayerController.State.ROLL:
		_rueda_lomo = 0.0
		_rueda_cede = 0.0
	human.rueda_lomo = _rueda_lomo
	human.rueda_cede = _rueda_cede
	human.rueda_s = player.state_time
	human.rueda_w = 1.0 if st != PlayerController.State.GROUND else clampf(_rueda_t / 0.15, 0.0, 1.0)
	var ve := player.speed()
	human.rueda_alza = st == PlayerController.State.GROUND and player.jump_load <= 0.0 and ve < 3.0 and player.intent.move.length() < 0.15      # se queda en el sitio
	human.rodando = st == PlayerController.State.ROLL
	if st == PlayerController.State.GROUND and not human.rueda_alza: _rueda_t = minf(_rueda_t, 0.15)      # sigue corriendo: pies libres ya
	human.rueda_pis = _rueda_pis
	human.rueda = _rueda_t > 0.0 and (st == PlayerController.State.AIR or player.is_on_floor() and player.get_floor_normal().y > 0.995)
	human.rueda_suelo = player.global_position.y
	human.recien = st == PlayerController.State.GROUND and player.state_time < 0.2
	human.espaldas_f = player.espaldas_f if st == PlayerController.State.GROUND and player.jump_load <= 0.0 else 0
	human.espaldas_suelo = player.global_position.y
	player.espaldas_pie = human._esp_uno
	human.espaldas_va = player.horizontal_velocity().normalized()
	human.suelo_y = player.global_position.y if (st == PlayerController.State.GROUND or heroe_de_pie) and player.is_on_floor() and player.get_floor_normal().y > 0.995 else -INF
	human.se_desliza = st == PlayerController.State.SLIDE or player.escalada.activa()
	if st == PlayerController.State.CRASH and player.caida.has("clip"):
		human.capa = ClipCuerpo.carga(player.caida.clip)
		human.capa_t = player.caida_t
		human.capa_rumbo = player.caida.rumbo
		human.cuelga = smoothstep(1.4, 1.58, player.caida_t) * (1.0 - smoothstep(1.95, 2.15, player.caida_t)) if player.caida.tipo == "atras" else 0.0
		human.capa_w = move_toward(human.capa_w, 1.0, dt / 0.1)
	elif st == PlayerController.State.SKILL and player.clip_skill() != "":
		human.capa = ClipCuerpo.carga(player.clip_skill())
		human.capa_t = maxf(float(player.skill.s) * float(player.skill.dur) - PlayerController.CLIP_ENTRA, 0.0)
		# llega corriendo: la captura empieza casi de pie, con los pies juntos; se entra por su zancada, que es la que ya lleva
		var lanzado: float = float(player.skill.get("v0", 0.0)) if player.skill.id == "roundoff" else 0.0
		human.capa_t = maxf(human.capa_t, RONDADA_ZANCADA * lanzado)
		human.capa_rumbo = player.skill.power.dir
		if lanzado > 0.5 and human.capa_w < 1.0:      # de la postura que lleva corriendo, directo a la captura
			human.une(RONDADA_ENTRA)
			human.une_rumbo = player.skill.power.dir
			human.une_delante = "r" if int(player.skill.side) > 0 else "l"
			human.capa_w = 1.0
		human.capa_w = move_toward(human.capa_w, 1.0, dt / 0.13)
		_rebota = player.skill.id == "roundoff"
	elif _rebota and (st == PlayerController.State.GROUND and player.jump_load > 0.0 or st == PlayerController.State.AIR and player.tricks.air_time < REBOTA_SUELTA):
		# de la rondada al salto: los pies bloquean, el tronco y los brazos suben y sale del suelo estirado; después se agrupa
		human.capa_t += dt
		human.capa_w = 1.0 if st == PlayerController.State.GROUND else 1.0 - smoothstep(0.03, REBOTA_SUELTA, player.tricks.air_time)
	elif st == PlayerController.State.GROUND and player.arrancada.activo and player.jump_load <= 0.0 and player.stun <= 0.0:
		var ar := player.arrancada
		human.capa = ar.clip
		human.capa_t = ar.en_clip(arranca.tiempo(ar))
		human.capa_rumbo = ar.rumbo(arranca.tiempo(ar))
		human.capa_w = move_toward(human.capa_w, 1.0, dt / 0.09)
		if _capa_n != ar.n:
			_capa_n = ar.n
			human.capa_ancla = {arranca.empuja: [human.punta(arranca.empuja), Arrancada.SUELTA_EMPUJA, 0.14], arranca.libre: [human.punta(arranca.libre), Arrancada.SUELTA_LIBRE, 0.13]}
		_capa_sigue = true
	elif _salto_parado(st):
		human.capa_w = move_toward(human.capa_w, 1.0, dt / 0.08)
	else:
		_rebota = false
		if _capa_sigue: human.capa_t += dt            # sigue corriendo mientras pasa a la carrera: los pies no se frenan
		human.capa_w = move_toward(human.capa_w, 0.0, dt / ((0.09 if _capa_sigue else 0.3) if st == PlayerController.State.GROUND else 0.12))
		if human.capa_w <= 0.0:
			_capa_sigue = false
			human.capa_ancla.clear()
		if st == PlayerController.State.GROUND: player.arrancada.empuja = arranca.elige(self, player.facing)
	if human.capa_w > 0.0:
		var p := player.global_position
		var gy := player.sensor.ground_below(p + Vector3.UP * 0.5)
		human.capa_suelo = Vector3(p.x, gy if gy != -INF and p.y - gy < 0.4 and not (_rebota and st == PlayerController.State.AIR) else p.y, p.z)

## Suelo real bajo cada pie y cada mano (un rayo por extremo), para que tobillos y muñecas se adapten.
func _suelo_malla(st: int) -> void:
	human.suelo_pies.clear()
	human.suelo_manos.clear()
	human.mano_roza.clear()
	human.mano_cara.clear()
	var S := PlayerController.State
	if st == S.SLIDE or (mocap_active == "rendija" and not player.vault.get("cabeza", false)):
		if mocap_active == "rendija" and Deslizo.guarda > 0.0:
			human.mano_cara["l" if float(player.vault.get("lado", 1.0)) > 0.0 else "r"] = Deslizo.guarda
		var lado := _desliza if st == S.SLIDE else float(player.vault.get("lado", 1.0))
		for l: float in [lado, -lado]:
			var pm := limb_end("hr" if l > 0.0 else "hl")
			var hs := player.sensor.ray(pm + Vector3.UP * 0.4, pm - Vector3.UP * 0.7) if l == lado else {}
			var y0: float = float(hs.position.y) if not hs.is_empty() and (hs.normal as Vector3).y > 0.6 else -INF
			human.mano_roza["r" if l > 0.0 else "l"] = [y0, 1.0 - smoothstep(0.16, 0.4, pm.y - y0) if y0 > -1e6 else 0.0]
	if human.camiseta:
		human.camiseta.bola = move_toward(human.camiseta.bola, 1.0 if st == S.AIR and player.tricks.active else 0.0, get_process_delta_time() / 0.15)
		human.camiseta.sujeta = move_toward(human.camiseta.sujeta, 1.0 if player.pivote.activo and st == S.GROUND else 0.0, get_process_delta_time() / (0.08 if player.pivote.activo else 0.9))
		var tp := player.pivote.t - player.pivote.ts
		var sopla := smoothstep(0.0, 0.05, tp) * (1.0 - smoothstep(0.20, 0.34, tp)) * player.pivote.hondo if player.pivote.activo and player.pivote.derrape else 0.0
		human.camiseta.rafaga = maxf(sopla, move_toward(human.camiseta.rafaga, 0.0, get_process_delta_time() / 0.22))
		if human.cuerpo: human.cuerpo.levanta(human.camiseta.rafaga > 0.01)
		human.camiseta.suelo = ground_y if st in [S.ROLL, S.CRASH] or _apoya_v > 0.0 or (st == S.GROUND and body_drop > 0.4) else -INF
	_capa_caida(st)
	if human.capa_w > 0.5:
		return                    # manos y pies ya vienen apoyados en la captura
	human.tob_libre = pies_punta
	var cabeza: bool = mocap_active == "rendija" and player.vault.get("cabeza", false)
	human.muneca_rueda = st == S.ROLL or cabeza
	var heroe: bool = st == S.SKILL and String(player.skill.get("id", "")) == "heroe"      # clavada de héroe: pies y palma de verdad en el suelo
	if not ik_enabled or not (st in [S.GROUND, S.ROLL, S.CRASH, S.SLIDE] or (st == S.AIR and pies_punta != 0.0) or cabeza or heroe):
		return
	var tendido: bool = cabeza or st in [S.ROLL, S.CRASH] or _apoya_v > 0.0
	var asienta := 0.0 if st in [S.ROLL, S.SLIDE, S.AIR] else 1.0 - 0.75 * _smooth((player.speed() - 0.8) / 2.5)
	for sd in ["l", "r"]:
		var p := limb_end("f" + sd)
		var h := player.sensor.ray(p + Vector3.UP * 0.45, p - Vector3.UP * 0.45)
		if not h.is_empty() and (h.normal as Vector3).y > 0.6:
			human.suelo_pies[sd] = [float(h.position.y), asienta]
		if (tendido or contact_w["h" + sd] > 0.05 or (heroe and sd == "r" and heroe_t(player.skill) > 0.07 and heroe_t(player.skill) < 0.7)) and not human.mano_roza.has(sd):
			var m := limb_end("h" + sd)
			var hm := player.sensor.ray(m + Vector3.UP * 0.4, m - Vector3.UP * 0.4)
			if not hm.is_empty() and (hm.normal as Vector3).y > 0.6:
				human.suelo_manos[sd] = float(hm.position.y)

## Clavada de héroe: la palma derecha apoyada de verdad, plana y con los dedos abiertos hacia delante (la captura del brazo la
## dejaba del revés, sobre el dorso). El sitio se fija al tocar: la mano no patina mientras aguanta.
var _heroe_mano := Vector3.INF
## Reloj de la clavada, en tramos de 1,75 s: 0-0,62 clavado · 0,98 de pie, plantado como un héroe · 1,42 se relaja · 1,57 fin
static func heroe_t(sk: Dictionary) -> float:
	var h := float(sk.s) * float(sk.dur) / 1.75
	if h <= 0.62: return h
	return minf(0.62 + (h - 0.62) / 1.35, 1.0) + maxf(h - 1.133, 0.0)      # levantarse va más despacio que clavarse: con peso
func _palma_heroe(st: int) -> void:
	var s: float = heroe_t(player.skill) if st == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe" else -1.0
	var w := _smooth((s - 0.015) / 0.045) * (1.0 - _smooth((s - 0.64) / 0.12))
	_pierna_heroe(s)
	_cara_heroe(s)
	if s < 0.0 or w <= 0.0 or not ik_enabled:
		_heroe_mano = Vector3.INF
		return
	var de := ObstacleSensor.flat(player.facing).normalized()
	var dr := de.cross(Vector3.UP)
	if _heroe_mano == Vector3.INF:      # por dentro de la rodilla: es lo que obliga al codo a doblarse hacia fuera
		_heroe_mano = player.global_position - dr * 0.10 + de * 0.60
		var h := player.sensor.ray(_heroe_mano + Vector3.UP * 0.5, _heroe_mano - Vector3.UP * 0.5)
		_heroe_mano.y = (float(h.position.y) if not h.is_empty() else player.global_position.y) + PALMA_ALTO
	var codo := (joints.elbow_r as Node3D).global_position - ((joints.shoulder_r as Node3D).global_position + _heroe_mano) * 0.5
	human.apoyo_plano["r"] = [_heroe_mano, (de - dr * 0.25).normalized(), w, _heroe_mano.y, w, codo.normalized()]
	human.mano_fija.y = maxf(human.mano_fija.y, w)

## Pierna que se arrodilla en la clavada de héroe: el pie va en línea recta de donde ha pisado a debajo de la cadera y vuelve al
## levantarse. Interpolando solo ángulos daba la vuelta por fuera, y con la pierna tan plegada la rodilla no sabía hacia dónde ir.
const HEROE_PIE := Vector3(0.05, 0.165, 0.07)           # derecha, altura y detrás, respecto al centro: talón arriba, puntera en el suelo
const HEROE_ROD := Vector3(0.24, -0.75, -0.35)          # hacia dónde apunta la rodilla
const HEROE_ANCHO := 0.21
var _heroe_pie := Vector3.INF
var _heroe_izq := Vector3.INF
## Clavado en el suelo mira al frente, serio y con el ceño fruncido: decidido. La cámara da la vuelta hasta ponerse delante de su cara.
var cara_heroe := 0.0
var pie_heroe := 0.0                 # ya erguido, con la cámara casi de frente: la busca también con la cabeza
var _heroe_serio := false
func _cara_heroe(s: float) -> void:
	cara_heroe = smoothstep(0.12, 0.38, s) * (1.0 - smoothstep(0.64, 0.86, s)) if s >= 0.0 else 0.0
	pie_heroe = smoothstep(0.84, 1.04, s) * (1.0 - smoothstep(1.38, 1.52, s)) if s >= 0.0 else 0.0
	if human == null or human.mirada == null: return
	var serio := s >= 0.06 and s < 1.42
	if serio != _heroe_serio:
		_heroe_serio = serio
		human.mirada.emocion("determinado" if serio else "neutro", 1.3)
		if serio:      # el ceño, sin bajar la barbilla ni cerrar los ojos: la mirada tiene que llegar a la cámara
			human.mirada._emo_cab_meta = Vector3(-0.06, 0.0, 0.0)
			human.mirada._emo_ojo_meta = 0.0
			human.mirada._emo_mf = 0.35      # labios cerrados: con más fuerza se entreabrían
func _pierna_heroe(s: float) -> void:
	if human.choque: human.choque.posada = "r" if s >= 0.0 and s < 0.90 else ""
	if s < 0.0 or not ik_enabled:
		_heroe_pie = Vector3.INF
		_heroe_izq = Vector3.INF
		if human and human.camiseta: human.camiseta.posa = 0.0
		return
	var b := Basis.looking_at(ObstacleSensor.flat(player.facing).normalized(), Vector3.UP)
	var o := player.global_position
	var ahora := b.inverse() * (limb_end("fr") - o)
	if _heroe_pie == Vector3.INF: _heroe_pie = ahora
	var k := _ease_in_out(clampf(s / 0.085, 0.0, 1.0))
	var u := _ease_in_out(clampf((s - 0.66) / 0.20, 0.0, 1.0))
	var pie := _heroe_pie.lerp(HEROE_PIE, k).lerp(Vector3(HEROE_ANCHO, SOLE, 0.11), u)
	var baja := _ease_in_out(clampf((s - 0.70) / 0.17, 0.0, 1.0))      # al levantarse el talón baja según la pierna carga el peso
	if baja > 0.0: pie.y = lerpf(HEROE_PIE.y, SOLE, baja)
	var polo := Vector3(0.0, 0.0, -1.0).lerp(HEROE_ROD.normalized(), k * (1.0 - u))
	_ik(joints.hip_r, joints.knee_r, o + b * pie, LEG_L1, LEG_L2, b * polo, -1.0, 1.0)
	# la pierna tendida: cuando la otra ya carga el peso, recoge con un paso corto y se planta a la anchura de los hombros
	if s > 0.62:
		if _heroe_izq == Vector3.INF: _heroe_izq = b.inverse() * (limb_end("fl") - o)
		var v := clampf((s - 0.74) / 0.20, 0.0, 1.0)
		var izq := _heroe_izq.lerp(Vector3(-HEROE_ANCHO, SOLE, -0.13), _ease_in_out(v))
		izq.y += 0.16 * sin(PI * pow(v, 0.8))
		_ik(joints.hip_l, joints.knee_l, o + b * izq, LEG_L1, LEG_L2, b * Vector3(-0.25 * (1.0 - v) - 0.10, 0.5 * (1.0 - v), -1.0), -1.0, 1.0)
	if human:
		human.media_planta["r"] = k * (1.0 - smoothstep(0.92, 1.0, baja))      # hasta que el talón toca, la puntera no se mueve del suelo
		human.heroe_sube = s > 0.66
		if s > 0.74 and s < 0.94: human.tob_libre = 0.30      # el pie que da el paso entra con el talón, no con la punta colgando
		if s > 0.6 and s < 1.0: human.pie_falta["r"] = 0.0      # de puntillas la punta "se hundía", el pie subía para librarla y ya no volvía a bajar
		if human.camiseta: human.camiseta.posa = k * (1.0 - _ease_in_out(clampf((s - 0.80) / 0.20, 0.0, 1.0)))

## Fotogramas de la voltereta de seguridad que se usan rodando (después solo queda ponerse de pie)
const ROLL_INI := 3.0
const ROLL_FIN := 33.0

## Partes del tronco y las piernas que pueden sostener el cuerpo en el suelo, con el grosor de la ropa.
const APOYA := [["neck", Vector3(0, 0.17, 0), 0.105], ["neck", Vector3(0, 0.03, 0.02), 0.075],
	["spine", Vector3(-0.15, 0.44, 0.0), 0.085], ["spine", Vector3(0.15, 0.44, 0.0), 0.085], ["spine", Vector3(0, 0.36, 0.02), 0.125],
	["spine", Vector3(0, 0.14, 0.02), 0.115], ["pelvis", Vector3(-0.09, -0.03, 0.03), 0.105], ["pelvis", Vector3(0.09, -0.03, 0.03), 0.105],
	["knee_l", Vector3.ZERO, 0.06], ["knee_r", Vector3.ZERO, 0.06], ["knee_l", Vector3(0, -0.45, 0), 0.05], ["knee_r", Vector3(0, -0.45, 0), 0.05]]
var _apoya_v := 0.0
var _rueda_pis := 0.0                  # al rodar: cuánto sostienen los pies
var _rueda_lomo := 0.0                 # cuánto sostiene la espalda
var _rueda_cede := 0.0                 # recién tocado el suelo desde alto: la cadera se hunde
var _rueda_t := 0.0                    # s que quedan de levantarse tras rodar
var _palmas := {}                      # dónde ha apoyado cada mano al recibir un mortal atrás corto
var _palmas_t := 0.0
var _busca_w := 0.0                   # palmas abiertas hacia el suelo, a punto de recibir
var _caida_n := 0

## Rodando o tendido: la altura del cuerpo es la que deja en contacto con el suelo la parte más baja
## (hombro, espalda, cadera, rodilla, pie). Ni flota ni se hunde, sea cual sea la postura.
func _mas_bajo() -> float:
	var bajo := INF
	for a in APOYA:
		bajo = minf(bajo, ((joints[a[0]] as Node3D).global_transform * (a[1] as Vector3)).y - float(a[2]))
	return bajo

func apoya_cuerpo(w: float) -> void:
	var gy := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	if gy == -INF or player.global_position.y - gy > 0.35:
		return                                    # aún en el aire
	var bajo := _mas_bajo()
	if player.state == PlayerController.State.CRASH and String(player.caida.tipo) == "manos":
		# primero sostienen las manos; al llegar las rodillas, comparten el peso
		var cede := 0.5 * smoothstep(0.16, 0.34, player.caida_t)
		for sd in ["l", "r"]:
			bajo = minf(bajo, limb_end("h" + sd).y - HAND_R + cede)
	pivot.global_position.y += (gy - bajo) * w

## Punto de agarre en la espinilla (delante del hueso, algo por debajo de la rodilla).
func shin_grip(side: String) -> Vector3:
	return (joints["knee_" + side] as Node3D).global_transform * Vector3(0.0, -0.1, -0.09)   # manos sobre las rodillas

## Puntos de las manos con los brazos cruzados: la izquierda al pecho derecho y la derecha al
## izquierdo (una algo más alta que la otra).
var prieto := 0.0                      # 0..1: más de un tirabuzón
func chest_grip(side: String) -> Vector3:
	var spine: Node3D = joints.spine
	var c := Vector3(0.07, 0.37, -0.175) if side == "l" else Vector3(-0.07, 0.3, -0.18)
	# varios tirabuzones: puños cerrados y apretados arriba del pecho, los brazos bien recogidos
	return spine.global_transform * c.lerp(Vector3(0.035, 0.42, -0.165) if side == "l" else Vector3(-0.035, 0.345, -0.175), prieto)

func _wrap_chest(w: float) -> void:
	var spine: Node3D = joints.spine
	for sd in ["l", "r"]:
		var sign := -1.0 if sd == "l" else 1.0
		var pole := (spine.global_basis.x * sign * lerpf(0.6, 0.95, prieto) - spine.global_basis.y * lerpf(0.8, 0.45, prieto)).normalized()   # codos abajo y fuera
		_ik(joints["shoulder_" + sd], joints["elbow_" + sd], chest_grip(sd), ARM_L1, ARM_L2, pole, 1.0, w)

## Las manos rodean y agarran las espinillas (IK de brazo); los codos se abren hacia fuera.
func _grab_shins(w: float) -> void:
	var spine: Node3D = joints.spine
	for sd in ["l", "r"]:
		var sign := -1.0 if sd == "l" else 1.0
		# Codos flexionados hacia atrás y algo afuera (se ve el brazo doblado, como al agarrarse)
		var pole := (spine.global_basis.x * sign * 0.45 + spine.global_basis.z * 0.9).normalized()
		_ik(joints["shoulder_" + sd], joints["elbow_" + sd], shin_grip(sd), ARM_L1, ARM_L2, pole, 1.0, w)

## Apoyos de manos de cada vault sobre el obstáculo: [mano, desde, hasta, avance sobre el
## obstáculo (0 = borde de delante, 1 = borde de detrás), lateral]. La mano se clava en la
## superficie de arriba y el cuerpo se coloca con los hombros a la longitud del brazo.
const VAULT_HANDS := {
	"Kong Vault": [["hl", 0.28, 0.55, 0.25, -0.24], ["hr", 0.28, 0.55, 0.25, 0.24]],
	"Double Kong": [["hl", 0.18, 0.38, 0.15, -0.17], ["hr", 0.18, 0.38, 0.15, 0.17],
		["hl", 0.55, 0.74, 0.85, -0.17], ["hr", 0.55, 0.74, 0.85, 0.17]],
	"Dive Kong": [["hl", 0.12, 0.45, 0.2, -0.17], ["hr", 0.12, 0.45, 0.2, 0.17]],
	"Kong Up": [["hl", 0.12, 0.5, 0.25, -0.17], ["hr", 0.12, 0.5, 0.25, 0.17]],
	"Kash Vault": [["hl", 0.22, 0.45, 0.25, -0.17], ["hr", 0.22, 0.45, 0.25, 0.17]],
	"Speed Vault": [["hl", 0.3, 0.58, 0.45, -0.12]],
	"Lazy Vault": [["hl", 0.25, 0.52, 0.35, -0.15], ["hr", 0.48, 0.74, 0.7, 0.1]],
	"Step Vault": [["hr", 0.22, 0.55, 0.3, 0.15]],
	"Thief Vault": [["hr", 0.35, 0.66, 0.2, 0.15]],
	"Turn Vault": [["hl", 0.22, 0.68, 0.5, -0.2], ["hr", 0.22, 0.68, 0.5, 0.2]],
	"Reverse Vault": [["hl", 0.2, 0.42, 0.2, 0.0]],
	"Plancha Back": [["hl", 0.14, 0.7, 0.15, -0.17], ["hr", 0.14, 0.7, 0.15, 0.17]],
	"Plancha Over": [["hl", 0.14, 0.6, 0.15, -0.17], ["hr", 0.14, 0.6, 0.15, 0.17]],
}
const KONG_SUELTA := 0.30              # kong de cabeza: las manos empujan hasta aquí
const VAULT_SHOULDER_H := 0.5

var _vault_off := Vector3.ZERO      # desplazamiento horizontal acumulado del cuerpo sobre las manos (vault)
var _last_ik := {}
var _last_targets := {}
## Kong desde la plancha: antes de llegar, los brazos dejan de ir al frente y apuntan al borde donde se van a apoyar.
const KONG_MANOS_X := 0.24               # algo más abiertas que los hombros: las rodillas pasan entre los brazos
func _busca_muro() -> void:
	var lado := player.facing.cross(Vector3.UP).normalized()
	for sd in ["l", "r"]:
		var sh := (joints["shoulder_" + sd] as Node3D).global_position
		var pt: Vector3 = player.kong_borde + lado * (KONG_MANOS_X if sd == "r" else -KONG_MANOS_X) + Vector3.UP * HAND_R
		var w := _smooth((2.1 - sh.distance_to(pt)) / 1.0)
		if w > 0.0:
			_limb_ik("h" + sd, pt, w)

## ¿Kong que llega de cabeza? Las manos ya vienen buscando el muro: apoyan desde el primer instante.
func _kong_de_cabeza() -> bool:
	return String(player.vault.get("kind", "")) in ["Dive Kong", "Kong Up"] and float(player.vault.get("pitch0", 0.0)) > 0.3

## Kong normal: mismo apoyo, pero el momento sale de por dónde va el cuerpo: las manos tocan cuando el brazo alcanza el borde
## y sueltan cuando los hombros ya lo han pasado. Vacío si es doble o con mortal (llevan sus propios apoyos).
## Kong a la carrera: desde que sueltan las manos el cuerpo se va abriendo sin pararse hasta la zancada con la que cae
## (rodilla derecha delante, izquierda atrás, brazos al contrario). Devuelve la inclinación del cuerpo.
func _kong_a_carrera(p: Dictionary, s: float, suelta: float, inc: float) -> float:
	if not player.vault.get("lanzado", false) or player.one_foot_q or _kong_mortal() > 0.0 or player.vault.get("gainer", false):
		return inc
	_force_blend = 34.0
	var libre := maxf(_kong_clear_s(), suelta)
	var e := clampf((s - suelta) / maxf(1.02 - suelta, 0.1), 0.0, 1.0)          # todo el vuelo
	var a := _smooth((s - libre + 0.1) / maxf(1.12 - libre, 0.1))                # las piernas, ya pasado el canto
	p.hip_r = (p.hip_r as Vector3).lerp(Vector3(0.85, 0, 0.05), a)
	p.knee_r = (p.knee_r as Vector3).lerp(Vector3(-0.62, 0, 0), a)
	p.hip_l = (p.hip_l as Vector3).lerp(Vector3(-0.5, 0, -0.05), a * a)
	p.knee_l = (p.knee_l as Vector3).lerp(Vector3(-1.15, 0, 0), a)
	var b := _smooth(e)
	p.shoulder_l = (p.shoulder_l as Vector3).lerp(Vector3(-0.75, 0, -0.16 - 0.3 * sin(PI * e)), b)
	p.shoulder_r = (p.shoulder_r as Vector3).lerp(Vector3(0.85, 0, 0.16 + 0.3 * sin(PI * e)), b)
	p.elbow_l = (p.elbow_l as Vector3).lerp(Vector3(0.8, 0, 0), b)
	p.elbow_r = (p.elbow_r as Vector3).lerp(Vector3(1.2, 0, 0), b)
	p.spine = (p.spine as Vector3).lerp(Vector3(-0.2, -0.18, 0), b)
	p.neck = (p.neck as Vector3).lerp(Vector3(0.14, 0.1, 0), b)
	return lerpf(inc, 0.12, e)

func _kong_normal() -> Array:
	var v: Dictionary = player.vault
	if String(v.get("kind", "")) != "Kong Vault":
		return []
	if v.has("hands") and float(v.get("front", 0.5)) < 0.75:
		return []          # despega pegado a una caja larga: sube ya agrupado, con los apoyos del controlador
	var l := maxf(float(v.get("length", 1.0)), 0.1)
	var a := float(v.hands[0][3]) if v.has("hands") else 0.0        # caja larga: apoya más adentro
	var x := float(v.get("front", 0.5)) + float(v.get("depth", 0.6)) * a
	var x0 := clampf((x - 0.72) / l, 0.08, 0.5)
	return [x0, clampf((x + KONG_FIN) / l, x0 + (0.14 if a > 0.0 else 0.14), 0.72), a]

func _kong_gira() -> bool:
	return _kong_de_cabeza() or not _kong_normal().is_empty() or _kong_doble()

## Doble kong (dos apoyos): sus manos vienen puestas por el controlador.
func _kong_doble() -> bool:
	var v: Dictionary = player.vault
	return String(v.get("kind", "")) == "Double Kong" and v.has("hands")

## El empuje de los brazos en el kong lanza el cuerpo hacia ARRIBA: las rodillas y los pies pasan
## con aire de sobra por encima del muro, sin rozarlo. Empieza con las manos aún apoyadas.
const KONG_IMPULSO := 0.36
const KONG_PEGADO := 0.6
const DOBLE_PEGADO := 0.42
const KONG_LLEGA := 0.21
const DOBLE_SUBE := 0.12
const GAINER_SUBE := 0.1                 # kong con mortal: lo que empujan los brazos hacia arriba antes de soltar
func _kong_sube(s: float) -> float:
	var kn := _kong_normal()
	var a := 0.0
	if _kong_de_cabeza(): a = 0.1
	elif not kn.is_empty(): a = float(kn[0]) - 0.04
	elif _kong_doble():
		var hs: Array = player.vault.hands      # también algo al empujar en el primer apoyo
		return DOBLE_SUBE * _smooth((s - float(hs[0][1]) + 0.12) / 0.14) * (1.0 - _smooth((s - float(hs[2][1]) + 0.1) / 0.1)) + KONG_IMPULSO * _smooth((s - float(hs[2][1]) - DOBLE_EMP) / 0.18) * (1.0 - _smooth((s - 0.7) / 0.3))
	else: return 0.0
	var sube := KONG_IMPULSO * _smooth((s - a) / 0.18) * (1.0 - _smooth((s - 0.6) / 0.4))
	if not kn.is_empty() and not _kong_de_cabeza():
		# llega con el pecho alto: los brazos reciben el peso sin doblarse hasta abajo
		# (a tope el cuerpo ya viene lanzado por encima: con el pecho tan alto las manos no llegaban a tocar la caja)
		sube = maxf(sube, KONG_LLEGA * (0.75 if player.vault.get("lanzado", false) else 1.0) * _smooth((s - a + 0.08) / 0.12) * (1.0 - _smooth((s - 0.5) / 0.2)))
	return sube

func _vault_support() -> void:
	pivot.global_position += _vault_off
	var c := _vault_contacts(player.vault_progress())
	var contacts: Dictionary = c[0]
	var targets: Dictionary = c[1]
	var delta := _vault_body_shift(c)
	if delta != Vector3.ZERO:
		pivot.global_position += delta
		_vault_off += Vector3(delta.x, 0.0, delta.z)
	elif _vault_off != Vector3.ZERO:
		# Sin manos apoyadas: el cuerpo vuelve con suavidad a su trayectoria (antes se quedaba
		# desplazado hacia el apoyo y saltaba de golpe al terminar el vault)
		var back := _vault_off * (1.0 - exp(-14.0 * get_process_delta_time()))
		_vault_off -= back
		pivot.global_position -= back
	var ik := {}
	for k in contacts.keys():
		if float(contacts[k]) > 0.0:
			ik[k] = contacts[k]
	# Si se pide el mortal con el empuje ya empezado, se queda con lo que haya subido (quitárselo hundía la cadera)
	if _kong_mortal() <= 0.0:
		_sube = _kong_sube(player.vault_progress())
	pivot.global_position.y += _sube
	if _kong_mortal() > 0.0 and not _kong_normal().is_empty():
		var k0m: float = _kong_normal()[0]
		var ini := -0.03 if float(player.vault.get("ask_s", 0.0)) > 0.05 else 0.03      # pedido tarde: los brazos aguantan el pecho desde que tocan
		pivot.global_position.y += GAINER_SUBE * (1.7 if float(player.vault.get("ask_s", 0.0)) > 0.05 else 1.0) * _kong_mortal() * _smooth((player.vault_progress() - k0m - ini) / maxf(player.kong_flip_s() - k0m - 0.03, 0.05))
	# Mortal pedido con las manos ya apoyadas: el pecho cambia de inclinación deprisa y la cadera
	# lo seguía a golpes; aquí su velocidad cambia poco a poco
	var dt := get_process_delta_time()
	var y := pivot.global_position.y
	if _kong_mortal() > 0.0 and float(player.vault.get("ask_s", 0.0)) > 0.3 and dt > 0.0:
		var vy := clampf((y - _cadera_y) / dt, _cadera_v - CADERA_ACEL * dt, _cadera_v + CADERA_ACEL * dt)
		y = _cadera_y + clampf(vy, -1.0, 3.0) * dt
		pivot.global_position.y = y
	_cadera_v = (y - _cadera_y) / maxf(dt, 0.001)
	_cadera_y = y
	_solve_contacts({}, 0.0, _reachable(ik, targets), targets)
	_vault_no_clip()
	_last_ik = ik
	_last_targets = targets

## Manos y pies nunca dentro del obstáculo que se está pasando: si un extremo queda por debajo de
## la superficie de arriba (al bajar la mano al apoyo o al recoger los pies), se sube justo encima.
func _vault_no_clip() -> void:
	var v: Dictionary = player.vault
	if v.is_empty() or not ik_enabled:
		return
	# Barras, farolas y planchas se agarran por el lado o por debajo: no aplica
	if String(v.get("kind", "")) in ["Rendija", "Bar Swing", "Pole Spin", "Plancha Back", "Plancha Over", "Turn Vault"]:
		return
	var dir: Vector3 = v.get("dir", player.facing)
	dir = Vector3(dir.x, 0.0, dir.z).normalized()
	var p0: Vector3 = v.get("p0", player.global_position)
	var top: float = v.get("top_y", 0.0)
	var front: float = v.get("front", 0.5)
	var depth: float = v.get("depth", 0.6)
	if v.get("mount", false):
		depth = maxf(depth, 3.0)
	for c in ["hl", "hr", "fl", "fr"]:
		var end := limb_end(c)
		var along := (end - p0).dot(dir)
		if along < front - 0.03 or along > front + depth + 0.03:
			continue
		var lift := HAND_R if c.begins_with("h") else SOLE
		if end.y < top + lift - 0.005 and end.y > top - 0.6:
			_limb_ik(c, Vector3(end.x, top + lift, end.z), 1.0)

## Lo que se está pasando, para que el cuerpo visible no lo cruce con los pies (AtletaCanto). Sigue hasta que el cuerpo entero lo deja atrás.
const SALVA_CANTO := ["Speed Vault", "Lazy Vault", "Dash Vault", "Step Vault", "Thief Vault", "Reverse Vault", "Kong Vault", "Double Kong", "Kash Vault"]
var _canto := {}
func _canto_que_pasa() -> Dictionary:
	if player.state == PlayerController.State.VAULT and not _dry:
		var v: Dictionary = player.vault
		_canto = {}
		if String(v.get("kind", "")) in SALVA_CANTO and not v.get("mount", false):
			var d: Vector3 = v.dir
			_canto = {"p0": v.p0, "dir": Vector3(d.x, 0, d.z).normalized(), "top": float(v.top_y), "front": float(v.front), "depth": float(v.depth), "lanzado": v.get("lanzado", false), "rapido": String(v.kind).contains("Kong")}
			if String(v.kind) == "Step Vault" and float(v.depth) > 0.2: _canto["aire"] = 0.025      # aquí un pie pisa la tapa
	elif player.state == PlayerController.State.AIR and player.rail_hop.has("filo"):
		var c: Array = player.rail_hop.filo
		_canto = {"p0": c[0], "dir": c[1], "top": (c[0] as Vector3).y, "front": 0.0, "depth": float(c[2]), "aire": 0.02}
	elif not _canto.is_empty():
		var x: float = (player.global_position - (_canto.p0 as Vector3)).dot(_canto.dir)
		if x > float(_canto.front) + float(_canto.depth) + 1.1 or x < 0.0 or player.state != PlayerController.State.AIR: _canto = {}
	return _canto

## Una mano solo se apoya si el brazo llega: si el hombro queda más lejos que el brazo estirado,
## el apoyo se suelta (en ese instante el cuerpo va en el aire), sin manos estiradas en el vacío.
func _reachable(ik: Dictionary, targets: Dictionary) -> Dictionary:
	var out := {}
	for k in ik.keys():
		var sh := (joints["shoulder_" + String(k).substr(1, 1)] as Node3D).global_position
		if _kong_gira() and (targets[k] as Vector3 - sh).dot(player.vault.dir) > 0.0:
			out[k] = ik[k]                       # aún llegando: el brazo estirado sigue apuntando al borde
			continue
		var dist := sh.distance_to(targets[k] as Vector3)
		var afloja := 0.5 if _kong_doble() and player.vault_progress() < 0.42 else 0.1      # del primer apoyo al segundo la mano hace su recorrido, no salta
		var keep := clampf(1.0 - (dist - (ARM_L1 + ARM_L2 + 0.06)) / afloja, 0.0, 1.0)   # +6 cm: el hombro también sube (más, y el brazo se estira de más)
		out[k] = float(ik[k]) * keep
	return out

## El cuerpo se apoya en los brazos: desplazamiento para que los hombros queden sobre las manos.
func _vault_body_shift(c: Array) -> Vector3:
	var contacts: Dictionary = c[0]
	var targets: Dictionary = c[1]
	var body_w: float = c[2]
	var sum_w := 0.0
	var delta := Vector3.ZERO
	for k in contacts.keys():
		var sh := (joints["shoulder_" + String(k).substr(1, 1)] as Node3D).global_position
		var want: Vector3 = targets[k] + Vector3.UP * VAULT_SHOULDER_H
		if String(player.vault.get("kind", "")) == "Reverse Vault":
			# BOMBEO: entra con el brazo cediendo y, al estirarse, empuja el hombro hacia arriba hasta soltar la mano
			var hh: Array = player.vault.hands[0]
			var em := _smooth((player.vault_progress() - float(hh[1])) / maxf(float(hh[2]) - float(hh[1]), 0.01))
			want.y = clampf(sh.y, want.y + lerpf(-0.16, 0.0, em), want.y + lerpf(-0.10, 0.05, em))
		if _kong_gira():
			# Los hombros pasan por encima de las manos girando sobre los brazos: el cuerpo no se frena ni se tira hacia ellas
			var h := ObstacleSensor.flat(sh - (targets[k] as Vector3))
			var hc := h.limit_length(0.34)
			# al empujar el brazo se estira del todo: el hombro no baja al pasar las manos
			var brazo := lerpf(0.55, 0.55 if _kong_doble() else BRAZO_EMPUJA, _smooth(h.dot(player.vault.dir) / 0.3))
			var up := Vector3.UP * sqrt(brazo * brazo - hc.length_squared())
			if h.dot(player.vault.dir) > 0.0:
				hc = h                      # ya ha pasado las manos: empuja hacia delante, no se queda retenido
			want = (targets[k] as Vector3) + hc + up
		delta += want - sh
		sum_w += 1.0
	if sum_w <= 0.0:
		return Vector3.ZERO
	delta = delta / sum_w
	if String(player.vault.get("kind", "")) == "Step Vault":
		# En el step la mano solo toca de paso (el peso va en el pie que pisa la tapa): no se
		# hunde el cuerpo hasta la mano, que con un muro bajo lo metía dentro del obstáculo
		delta *= 0.6
	if player.vault.get("lanzado", false) and not _kong_gira():
		# a la carrera el cuerpo adelanta a la mano: el apoyo lo sostiene y lo ladea, no lo frena ni tira de él
		var d: Vector3 = player.vault.dir
		delta -= d * delta.dot(d)
	return delta.limit_length(0.7) * body_w

## Apoyos de manos del vault en el progreso s: [pesos de contacto, puntos, peso del cuerpo].
func _vault_contacts(s: float) -> Array:
	var v: Dictionary = player.vault
	var defs: Array = v.get("hands", VAULT_HANDS.get(v.get("kind", ""), []))
	if String(v.get("kind", "")) == "Step Vault" and _step_low():
		defs = []          # muro bajo (por debajo de la rodilla alta): se pasa pisando, sin mano
	var exact: bool = v.get("hand_exact", false)
	var cabeza := _kong_de_cabeza()
	if cabeza:
		defs = [["hl", 0.0, KONG_SUELTA, 0.0, -KONG_MANOS_X], ["hr", 0.0, KONG_SUELTA, 0.0, KONG_MANOS_X]]
		exact = true
	var kn := _kong_normal()
	if not kn.is_empty():
		defs = [["hl", kn[0], kn[1], kn[2], -KONG_MANOS_X], ["hr", kn[0], kn[1], kn[2], KONG_MANOS_X]]
		exact = true
	var abre := 0.05 if String(v.get("kind", "")) == "Kong Vault" and kn.is_empty() else 0.0      # caja larga: manos tan abiertas como en el kong normal
	var gira := _kong_gira()
	var ancho := KONG_MANOS_X / 0.17 if _kong_doble() else 1.0
	var dir: Vector3 = v.get("dir", player.facing)
	var right := dir.cross(Vector3.UP).normalized()
	var p0: Vector3 = v.get("p0", player.global_position)
	var top: float = v.get("top_y", 0.0)
	var front: float = v.get("front", 0.5)
	var depth: float = v.get("depth", 0.6)
	var contacts := {}
	var targets := {}
	var body_w := 0.0
	for h in defs:
		var x0: float = h[1]
		var x1: float = h[2]
		var ramp := 0.12 if s < x0 and String(v.get("kind", "")) == "Kong Vault" else 0.05      # la mano baja buscando el borde
		if v.get("lanzado", false) and not _kong_doble(): ramp = maxf(ramp, 0.12 / maxf(float(v.get("duration", 0.7)), 0.3))      # a la carrera la mano va y vuelve en un barrido
		var suelta := 0.1 if String(v.get("kind", "")) == "Double Kong" and s < 0.4 else ramp      # entre los dos apoyos las manos viajan, no saltan
		var w := 0.0
		if s >= x0 and s <= x1: w = 1.0
		elif s < x0 and s > x0 - ramp: w = (s - (x0 - ramp)) / ramp
		elif s > x1 and s < x1 + suelta: w = 1.0 - (s - x1) / suelta
		if v.get("lanzado", false): w = _smooth(w)
		# El cuerpo entra y sale del apoyo de forma gradual (sin saltos de la pose)
		var bw := 0.0
		var br := 0.17 if s > x1 and String(v.get("kind", "")) == "Reverse Vault" else 0.28 if gira and s > x1 else 0.18        # al empujar, el cuerpo sale hacia arriba poco a poco
		if s >= x0 and s <= x1: bw = 1.0
		elif s < x0 and s > x0 - br: bw = _smooth((s - (x0 - br)) / br)
		elif s > x1 and s < x1 + br: bw = _smooth(1.0 - (s - x1) / br)
		body_w = maxf(body_w, bw)
		if bw > 0.0 and not targets.has(h[0] + "_body"):
			targets[h[0] + "_body"] = true
		if w > contacts.get(h[0], 0.0) or (bw > 0.0 and not targets.has(h[0])):
			contacts[h[0]] = w
			# Punto de apoyo: donde está el cuerpo a mitad del apoyo, dentro de la superficie
			var along: float = float(v.get("length", 1.0)) * (x0 + x1) * 0.5
			along = clampf(lerpf(along, front + depth * float(h[3]), 1.0 if exact else 0.35), front + (0.09 if gira else 0.08), front + maxf(depth - 0.08, 0.12))
			var pt := p0 + dir * along + right * (float(h[4]) * ancho + abre * signf(float(h[4])))
			targets[h[0]] = Vector3(pt.x, top + HAND_R, pt.z)
	if cabeza:
		body_w = minf(body_w, _smooth(s / 0.14))      # primero tocan las manos y luego cargan el peso
	return [contacts, targets, body_w]

## Colgado: las manos se clavan SOBRE el borde (dedos por encima de la arista, a la anchura de
## los hombros) y el cuerpo cuelga de ellas con los brazos casi estirados y el pecho pegado a la
## pared. Así las manos nunca flotan por debajo del borde ni se meten dentro del muro.
const HANG_HAND_SPREAD := 0.22
const HANG_ARM_EXT := 0.8            # brazos doblados (codos abajo y abiertos): cabeza a la altura del borde
const HANG_FOOT_DOWN := 1.15           # pie apoyado en la pared: tanto por debajo del borde
const HANG_FOOT_OUT := 0.17           # suela sobre la pared (la rodilla no entra en el muro)
const HANG_HAND_IN := 0.04           # centro de la mano un poco por encima del muro (dedos sobre la arista)
const HANG_SHOULDER_OUT := 0.34      # hombros separados de la pared: el pecho (≈0,15) nunca la toca
const HANG_TILT := 0.45               # inclinación del cuerpo desde los hombros (rad)
const HANG_FOOT_HI := 0.98            # pie izquierdo alto (rodilla recogida); el derecho más bajo
func _hang_support(dt: float) -> void:
	var hg: Dictionary = player.hang
	var n: Vector3 = hg.normal
	var tangent := n.cross(Vector3.UP).normalized()
	var top: float = hg.top_y
	var base := player.global_position
	# Arista del borde a la altura de las manos, justo detrás de la pared (n apunta hacia fuera)
	var wall: Vector3 = hg.wall_point
	var edge := Vector3(base.x, top, base.z)
	edge += n * (n.dot(wall - edge))                 # plano de la pared
	var targets := {}
	for side in ["l", "r"]:
		var sgn := -1.0 if side == "l" else 1.0
		# tangent = n × UP: con el atleta mirando a la pared (-n), +tangent es su izquierda
		var pt := edge - tangent * sgn * HANG_HAND_SPREAD - n * HANG_HAND_IN
		var ps := _hang_pasos("h" + side, base, tangent, dt)
		targets["h" + side] = Vector3(pt.x, top + HAND_R * 0.6 + ps.y * 0.09, pt.z) + tangent * ps.x + n * ps.y * 0.04
	# El cuerpo cuelga de las manos: hombros bajo ellas y pegados a la pared
	var delta := Vector3.ZERO
	for side in ["l", "r"]:
		var sh := (joints["shoulder_" + side] as Node3D).global_position
		var hand: Vector3 = targets["h" + side]
		# Altura de los hombros según el alcance real del brazo (mano en el borde, hombro separado)
		var horiz: float = HANG_SHOULDER_OUT + HANG_HAND_IN
		var reach: float = (ARM_L1 + ARM_L2) * HANG_ARM_EXT
		var want := hand - Vector3.UP * sqrt(maxf(reach * reach - horiz * horiz, 0.04)) + n * HANG_SHOULDER_OUT
		delta += want - sh
	delta = (delta * 0.5).limit_length(0.45)
	# Al agarrarse entra rápido pero sin salto (el cuerpo «cae» hasta quedar colgado de las manos)
	_hang_off = delta if _hang_off == Vector3.ZERO and player.state_time > 0.3 else _hang_off.lerp(delta, 1.0 - exp(-24.0 * dt))
	# Vivo aunque no se mueva: respira, cambia el peso de un brazo a otro; al ir de lado cuelga del brazo que se queda
	var ml := _hang_pasos("hl", base, tangent, 0.0).y
	var mr := _hang_pasos("hr", base, tangent, 0.0).y
	var peso := 0.028 * sin(_nat_t * 1.15) + 0.012 * sin(_nat_t * 2.63)
	pivot.global_position += _hang_off + tangent * (peso + 0.05 * (mr - ml)) - Vector3.UP * (0.008 + 0.008 * sin(_nat_t * 1.9) + 0.04 * maxf(ml, mr))
	# Cat hang: el cuerpo se inclina hacia atrás desde los hombros (cadera fuera del muro, en
	# cuclillas contra la pared), como un atleta real; no cuelga recto pegado a la pared
	var shc := ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position) * 0.5
	var tilt := Transform3D(Basis(tangent, HANG_TILT), shc) * Transform3D(Basis(), -shc)
	tilt = Transform3D(Basis(n, 1.1 * peso + 0.13 * (mr - ml)), shc) * Transform3D(Basis(), -shc) * tilt
	pivot.global_transform = tilt * pivot.global_transform
	# Un pie apoyado en la pared con la rodilla doblada (como un atleta: no cuelga con el cuerpo
	# pegado al muro); la otra pierna cuelga
	_solve_contacts({}, 0.0, {"hl": 1.0, "hr": 1.0}, targets)
	# Brazos doblados como en un cat hang: codos hacia abajo, abiertos y algo separados del muro
	for side in ["l", "r"]:
		var out := tangent if side == "l" else -tangent
		var pole := (-Vector3.UP * 0.75 + out * 0.55 + n * 0.35).normalized()
		_ik(joints["shoulder_" + side], joints["elbow_" + side], targets["h" + side], ARM_L1, ARM_L2, pole, 1.0, 1.0)
		_flat_hand(side, 1.0)
	# Los dos pies en la pared con las rodillas recogidas: uno alto y otro más bajo
	var pr := _hang_pasos("fr", base, tangent, dt)
	var pl := _hang_pasos("fl", base, tangent, dt)
	_wall_foot(edge + tangent * pr.x + n * pr.y * 0.1, n, tangent, top - HANG_FOOT_DOWN + pr.y * 0.05, 0.95)
	_wall_foot(edge + tangent * pl.x + n * pl.y * 0.1, n, tangent, top - HANG_FOOT_HI + pl.y * 0.05, 0.95, "l")
	if human:
		for side in ["l", "r"]:
			# Muñeca a la altura de la arista y algo fuera de la pared; la palma apoya encima y los
			# dedos pasan por encima del borde (antes la mano seguía al antebrazo: dedos al aire)
			var out := tangent if side == "l" else -tangent
			var hq: Vector3 = targets["h" + side]
			hq += n * (n.dot(wall - hq) + 0.068)          # nudillos por fuera de la arista, dedos encima
			hq.y -= HAND_R * 0.6 + 0.121
			hq += n * 0.16 * (1.0 - smoothstep(0.0, 0.20, human.une_t))      # llega al borde por fuera, no a través
			human.hand_goals[side] = [hq, (-Vector3.UP * 0.75 + out * 0.55 + n * 0.35).normalized(), (Vector3.UP - n * 0.10).normalized(), (-n - Vector3.UP * 0.10).normalized()]
			human.manos_fin[side] = human.hand_goals[side]
			human.dedos_canto[side] = [n, 1.0]
var _hang_off := Vector3.ZERO

## De lado por una cornisa las manos y los pies dan pasos: cada uno se queda clavado donde se apoyó mientras
## el cuerpo avanza y pasa al sitio siguiente (mano y pie contrario a la vez). En el salto lateral, primero la mano y
## el pie de delante y luego los otros. Devuelve (desvío a lo largo de la cornisa, altura del paso 0-1).
const HANG_PASO := 0.46
var _hp := {}
func _hang_pasos(c: String, base: Vector3, tg: Vector3, dt: float) -> Vector2:
	var s := base.dot(tg)
	var q: Dictionary = _hp.get(c, {})
	if q.is_empty() or player.state_time < 0.05 or absf(float(q.s) - s) > 0.6:
		q = {"s": s, "d": 0.0, "v": 0.0}
		_hp[c] = q
	q.v = lerpf(q.v, absf(s - float(q.s)) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	var izq := c.ends_with("l")
	var d := 0.0
	var alza := 0.0
	if player.hang.has("paso"):
		var h: Dictionary = player.hang.paso
		var a := (h.de as Vector3).dot(tg)
		var b := (h.a as Vector3).dot(tg)
		var delante := izq == (b > a)                       # +tangent es su izquierda
		var u: float = h.u
		var w := smoothstep(0.16, 0.66, u) if delante else smoothstep(0.42, 0.94, u)
		if c.begins_with("f"): w = smoothstep(0.12, 0.8, u) if delante else smoothstep(0.24, 0.9, u)
		d = lerpf(a, b, w) - s
		alza = 1.6 * sin(PI * w)
	else:
		var f := s / HANG_PASO + (0.5 if c in ["hl", "fr"] else 0.0)
		var r := f - floorf(f)
		var m := smoothstep(0.5, 1.0, r)
		d = (floorf(f) + m - f + 0.25) * HANG_PASO * clampf(float(q.v) / 0.5, 0.0, 1.0)
		alza = sin(PI * m) * clampf(float(q.v) / 0.8, 0.0, 1.0)
	q.d = lerpf(float(q.d) - (s - float(q.s)), d, 1.0 - exp(-26.0 * dt))
	q.s = s
	return Vector2(q.d, alza)
var _lim_state := -1

## Subida a un borde: las manos se quedan apoyadas encima del muro (empujan) mientras el cuerpo
## sube y se sueltan al ponerse de pie. Antes los brazos seguían solo la pose y se abrían al aire.
func _climb_support() -> void:
	var cl: Dictionary = player.climb
	var n: Vector3 = cl.get("normal", Vector3.BACK)
	n = Vector3(n.x, 0.0, n.z).normalized()
	var top: float = cl.top_y
	var s := clampf(player.state_time / maxf(cl.get("duration", 0.4), 0.01), 0.0, 1.0)
	var w := 1.0 - _smooth((s - 0.72) / 0.2)            # manos apoyadas hasta ponerse de pie
	var wf := 1.0 - _smooth((s - 0.3) / 0.15)           # pie en la pared: empuja al principio
	if not _climb_edge_ok:
		var from: Vector3 = cl.get("from", player.global_position)
		var o := Vector3(from.x, top - 0.25, from.z) + n * 0.6
		var hit := player.sensor.ray(o, o - n * 2.0)
		_climb_edge = (hit.position as Vector3) if not hit.is_empty() else Vector3(from.x, top - 0.25, from.z) - n * 0.3
		_climb_edge.y = top
		_climb_edge_ok = true
	var tangent := n.cross(Vector3.UP).normalized()
	var targets := {}
	var ws := {}
	if w > 0.0:
		for side in ["l", "r"]:
			var sgn := -1.0 if side == "l" else 1.0
			# En la plancha las manos se apoyan algo más dentro, bajo los hombros
			var pt := _climb_edge - tangent * sgn * HANG_HAND_SPREAD - n * lerpf(0.06, 0.16, _smooth(s / 0.4))
			targets["h" + side] = Vector3(pt.x, top + HAND_R * 0.6, pt.z)
			ws["h" + side] = w
	if wf > 0.0:
		var fy := top - lerpf(HANG_FOOT_DOWN, 0.7, _smooth(s / 0.3))
	_solve_contacts({}, 0.0, ws, targets)
	if wf > 0.0:
		_wall_foot(_climb_edge, n, tangent, top - lerpf(HANG_FOOT_DOWN, 0.75, _smooth(s / 0.3)), wf)
	if human and w > 0.5:
		for side in ["l", "r"]:
			var press := _smooth((s - 0.15) / 0.25)
			var fdir := (-n - Vector3.UP * lerpf(0.35, 0.0, press)).normalized()
			human.hand_goals[side] = [(targets["h" + side] as Vector3) + Vector3.UP * lerpf(-0.03, 0.03, press) + n * lerpf(0.06, 0.0, press), n, fdir]
## Pie derecho apoyado en la pared (suela contra el muro) con la rodilla hacia fuera y a un lado,
## como en la plancha: así la rodilla nunca entra en el muro.
var _manos_w := 0.0
func _wall_foot(edge: Vector3, n: Vector3, tangent: Vector3, y: float, w: float, side := "r") -> void:
	var out := -tangent if side == "r" else tangent     # +tangent es la izquierda del atleta
	var foot := Vector3(edge.x, y, edge.z) + out * 0.09 + n * HANG_FOOT_OUT   # piernas juntas
	_ik(joints["hip_" + side], joints["knee_" + side], foot, LEG_L1, LEG_L2, (Vector3.UP * 0.85 + out * 0.06 - n * 0.35).normalized(), -1.0, w)
	plants["f" + side] = foot
	contact_w["f" + side] = w
	if human and w > 0.5:
		human.foot_dirs[side] = (-n + Vector3.UP * 0.4).normalized()   # puntera contra la pared
var _climb_edge := Vector3.ZERO
var esc_manos := {}
var esc_pies := {}
var esc_aparta := Vector3.ZERO
var esc_roza := Vector3.ZERO
var esc_ult := {}                     # escalada rápida: manos, pies y cadera del fotograma anterior
var _climb_edge_ok := false

# ------------------------------------------------------------------ apoyos (IK)

## Apoyos reales: una mano/pie apoyado se fija en un punto del suelo y el brazo/pierna se
## resuelve con IK de dos huesos mientras el cuerpo gira por encima. Además, ninguna mano ni
## pie puede quedar por debajo del suelo en ningún estado.
func _solve_contacts(contacts: Dictionary, _dt: float, extra := {}, extra_targets := {}) -> void:
	if not ik_enabled:
		return
	var gy := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	ground_y = gy if gy != -INF else player.global_position.y - 100.0
	for c in extra.keys():
		# Apoyos fuera del suelo (manos sobre un obstáculo): punto fijado por el movimiento
		contact_w[c] = extra[c]
		plants[c] = extra_targets[c]
		if c.begins_with("h") and player.state == PlayerController.State.VAULT and String(player.vault.get("kind", "")) in PlayerController.KONG_KINDS:
			_baja_mano(c, extra_targets[c], float(extra[c]))
		else:
			_limb_ik(c, extra_targets[c], float(extra[c]))
	for c in ["hl", "hr", "fl", "fr"]:
		if extra.has(c):
			continue
		var w: float = contacts.get(c, 0.0)
		contact_w[c] = w
		var end := limb_end(c)
		if w > 0.0:
			# Mientras la mano baja el punto de apoyo se sigue buscando; queda clavado al cargar peso
			if not plants.has(c) or (c.begins_with("h") and w < 0.99):
				var lift := HAND_R if c.begins_with("h") else SOLE
				var pt := end
				if c.begins_with("h"):
					# La mano se apoya delante del hombro, en la dirección a la que apunta el brazo
					var sh := (joints["shoulder_" + c.substr(1, 1)] as Node3D).global_position
					var off := Vector2(end.x - sh.x, end.z - sh.z).limit_length(0.08)
					pt = Vector3(sh.x + off.x, 0.0, sh.z + off.y)
				plants[c] = Vector3(pt.x, ground_y + lift, pt.z)
			if c.begins_with("f"):
				# Pie apoyado: sigue la horizontal del cuerpo pero baja hasta el suelo
				plants[c] = Vector3(end.x, ground_y + SOLE + _talon(c), end.z)
			_limb_ik(c, plants[c], w)
		else:
			plants.erase(c)
		# Nunca por debajo del suelo (en el aire solo al bajar: al despegar el cuerpo sube y gira,
		# y fijar el pie al suelo estiraba una pierna hacia atrás como si se quedara enganchada)
		if player.state == PlayerController.State.AIR and player.velocity.y > -1.0:
			continue
		end = limb_end(c)
		var floor_y := ground_y + (HAND_R if c.begins_with("h") else SOLE * 0.6 + _talon(c))
		if end.y < floor_y:
			_limb_ik(c, Vector3(end.x, floor_y, end.z), 1.0)

## LEVANTARSE POR LA RODILLA: el pie de delante da el paso y queda plantado entero; el de atrás mete los dedos y empuja con
## la media planta mientras el peso pasa por encima; al final da el paso y se queda junto al otro.
var _alza := {}
func _se_alza(dt: float, contactos: Dictionary) -> void:
	var s := player.caida_t - (player.caida_dur - Caidas.ALZA_ROD)
	var gy := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	var fw := -global_basis.z
	var sx := signf(float(player.caida.lado)) if float(player.caida.lado) != 0.0 else 1.0
	var del := "r" if sx > 0.0 else "l"
	var atr := "l" if sx > 0.0 else "r"
	var rt := global_basis.x * sx                     # hacia el lado de la pierna de delante
	var cad: Vector3 = (joints.pelvis as Node3D).global_position
	if _alza.is_empty() or s < float(_alza.s):
		var a := limb_end("f" + atr)
		_alza = {"fd": limb_end("f" + del), "fa": a, "cad": cad}
	_alza.s = s
	# la rodilla de atrás descansa en el suelo hasta que empieza el empuje
	var rod: float = (joints["knee_" + atr] as Node3D).global_position.y - gy - 0.065
	pivot.global_position.y -= clampf(rod, -0.05, 0.3) * smoothstep(0.0, 0.16, s) * (1.0 - smoothstep(0.24, 0.4, s))
	var c0: Vector3 = _alza.cad
	var paso := func(de: Vector3, a: Vector3, u: float, alto: float) -> Vector3:
		return de.lerp(a, smoothstep(0.0, 1.0, u)) + Vector3.UP * alto * sin(PI * clampf(u, 0.0, 1.0))
	var pd := c0 + fw * 0.27 + rt * 0.09
	pd.y = gy + SOLE
	var pa := c0 - fw * 0.42 - rt * 0.09
	pa.y = gy + SOLE + 0.075                          # tobillo alto: apoya el metatarso y los dedos
	var fin := c0 + fw * (Caidas.AVANZA - 0.04) - rt * 0.09
	fin.y = gy + SOLE
	var u2 := clampf((s - 0.4) / 0.2, 0.0, 1.0)
	var t_atr: Vector3 = paso.call(_alza.fa, pa, s / 0.18, 0.02) if s < 0.18 else paso.call(pa, fin, u2, 0.07)
	var t_del: Vector3 = paso.call(_alza.fd, pd, s / 0.2, 0.09)
	var w := smoothstep(0.0, 0.05, s)
	_solve_contacts(contactos, dt, {"f" + del: w, "f" + atr: w}, {"f" + del: t_del, "f" + atr: t_atr})
	if human:
		human.media_planta[atr] = smoothstep(0.02, 0.16, s) * (1.0 - smoothstep(0.55, 1.0, u2))
		human.pie_rumbo[del] = [fw, w]

## Mortal atrás corto: cada palma se queda donde tocó; el cuerpo cae y gira por encima y son el codo y el hombro los que ceden.
func _planta_palmas() -> void:
	if player.caida_t < _palmas_t:
		_palmas.clear()
	_palmas_t = player.caida_t
	var gy := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	var pw := {}
	if player.caida.has("roza"):      # venía lanzado: las palmas resbalan con él hasta que la inercia se gasta
		var d := player.horizontal_velocity() * get_process_delta_time()
		for c in _palmas: _palmas[c] += d
		if human:
			for sd in human._firme: human._firme[sd][0] += d
	if _palmas.size() == 2:
		# Las manos no se mueven: es el tronco el que pivota sobre ellas (la cadera se va atrás, los hombros quedan encima)
		var f: Vector3 = ((_palmas.hl + _palmas.hr) - (limb_end("hl") + limb_end("hr"))) * 0.5
		f = Vector3(f.x, 0.0, f.z).limit_length(0.85)
		player.caida["al_apoyo"] = f
		pivot.global_position += f * (1.0 - smoothstep(player.caida_dur - 1.1, player.caida_dur - 0.6, player.caida_t))
	for c in ["hl", "hr"]:
		var e := limb_end(c)
		if not _palmas.has(c) and (e.y - gy < HAND_R + 0.06 or player.caida_t > 0.12):
			_palmas[c] = Vector3(e.x, gy + HAND_R, e.z)
		if _palmas.has(c):
			var sh := (joints["shoulder_" + c.substr(1, 1)] as Node3D).global_position
			var d := Vector2(_palmas[c].x - sh.x, _palmas[c].z - sh.z).limit_length(0.5)      # si no alcanza, arrastra en vez de estirarse
			_palmas[c] = Vector3(sh.x + d.x, gy + HAND_R, sh.z + d.y)
			pw[c] = smoothstep(0.0, 0.05, player.caida_t)
	_solve_contacts({}, 0.0, pw, _palmas)

## Lanzarse con las dos manos: vienen del braceo de la carrera (uno delante y otro detrás) y en unas
## décimas quedan a la misma altura, en vez de volar uno arriba y otro abajo.
func _empareja_brazos(dt: float) -> void:
	var k := exp(-38.0 * dt)
	for j in ["shoulder_", "elbow_"]:
		var a: Vector3 = pose[j + "l"]
		var b: Vector3 = pose[j + "r"]
		var va: Vector3 = _pose_vel.get(j + "l", Vector3.ZERO)
		var vb: Vector3 = _pose_vel.get(j + "r", Vector3.ZERO)
		# x igual en los dos lados; y, z en espejo
		var m := Vector3(a.x + b.x, a.y - b.y, a.z - b.z) * 0.5
		var d := Vector3(a.x - b.x, a.y + b.y, a.z + b.z) * 0.5 * k
		var vm := Vector3(va.x + vb.x, va.y - vb.y, va.z - vb.z) * 0.5
		var vd := Vector3(va.x - vb.x, va.y + vb.y, va.z + vb.z) * 0.5 * k
		pose[j + "l"] = m + d
		pose[j + "r"] = Vector3(m.x - d.x, -m.y + d.y, -m.z + d.z)
		_pose_vel[j + "l"] = vm + vd
		_pose_vel[j + "r"] = Vector3(vm.x - vd.x, -vm.y + vd.y, -vm.z + vd.z)
		(joints[j + "l"] as Node3D).rotation = pose[j + "l"]
		(joints[j + "r"] as Node3D).rotation = pose[j + "r"]

## Kong: la mano va del vuelo al apoyo (y al revés) por el camino recto. Mezclar los giros de las dos
## posturas hacía rodar los brazos sobre sí mismos y los dos se iban hacia el mismo lado del cuerpo.
func _baja_mano(c: String, meta: Vector3, w: float) -> void:
	if w <= 0.001:
		return
	if w >= 0.999:
		_limb_ik(c, meta, 1.0)
		return
	var hom: Node3D = joints["shoulder_" + c.substr(1, 1)]
	var codo: Node3D = joints["elbow_" + c.substr(1, 1)]
	var o := hom.global_position
	var de := limb_end(c) - o
	var a := meta - o
	if de.length() < 0.05 or a.length() < 0.05:
		_limb_ik(c, meta, w)
		return
	var alcance := (ARM_L1 + ARM_L2) * 0.999
	var dir := de.normalized().slerp(a.normalized(), w).normalized()
	var punto := o + dir * lerpf(de.length(), minf(a.length(), alcance), w)
	var antes := hom.global_basis.orthonormalized()
	_limb_ik(c, punto, 1.0)                       # postura de apoyo con la mano ya en ese punto
	var apoyo := hom.global_basis.orthonormalized()
	# la misma mano y el mismo codo girando lo mínimo desde la postura de vuelo: solo cambia hacia dónde mira el codo
	hom.global_basis = antes
	var ahora := (limb_end(c) - o).normalized()
	var vuelo := Basis(Quaternion(ahora, (punto - o).normalized())) * antes
	hom.global_basis = vuelo.orthonormalized().slerp(apoyo, w)
	codo.force_update_transform()

## El tobillo ya no flexiona más: el talón sube (la rodilla se dobla) y el pie apoya por el metatarso.
func _talon(c: String) -> float:
	if human == null or player.state == PlayerController.State.AIR:
		return 0.0
	return float(human.pie_falta.get(c.substr(1), 0.0))

## Corriendo, el pie que baja pisa de verdad: toca un poco por delante de la cadera, se queda clavado en su sitio mientras el
## cuerpo pasa por encima y se va por la punta. Entre pisada y pisada, vuelo.
const PISA_ANTES := 0.40      # m por delante de la cadera al tocar
const PISA_TRAS := 0.50       # m por detrás al despegar
var _pisa := {}
var _pisa_ult := ""          # los pies se alternan: no pisa dos veces seguidas el mismo
var _pisa_t := 0.0
var pivota := PivotePose.new()
var arranca := ArrancadaPose.new()
var _arrancando := false
var _pivotando := false
const PIE_PLANTA := 0.135       # m del tobillo a la bola del pie
## Tobillo de un pie apoyado que gira sobre la bola: rumbo r0 al pisar, rum ahora; emp = cuánto ha levantado el talón
static func sobre_planta(base_dir: Vector3, r0: float, rum: float, emp: float) -> Vector3:
	var b := base_dir.rotated(Vector3.UP, r0) * PIE_PLANTA
	return b - base_dir.rotated(Vector3.UP, rum) * PIE_PLANTA * (1.0 - 0.95 * emp)

func _pisa_corriendo(dt: float, spd: float) -> void:
	var fw := -global_basis.orthonormalized().z
	_pisa_t += dt
	for sd in ["l", "r"]:
		var c: String = "f" + sd
		var e := limb_end(c)
		var cad := (joints["hip_" + sd] as Node3D).global_position
		var d := (e - cad).dot(fw)
		var q: Dictionary = _pisa.get(sd, {"d": d, "w": 0.0, "on": false, "p": e, "t": 0.0})
		var v := (d - float(q.d)) / maxf(dt, 0.001)
		q.d = d
		var otro: Dictionary = _pisa.get("r" if sd == "l" else "l", {})
		if q.on:
			q.t += dt
			var dp := ((q.p as Vector3) - cad).dot(fw)
			if dp < -PISA_TRAS or dp > PISA_ANTES + 0.25 or q.t > 0.45:
				q.on = false
		elif v < -0.5 and d < PISA_ANTES + 0.12 and d > -0.1 and not otro.get("on", false) and (_pisa_ult != sd or _pisa_t > 0.45):
			q.on = true
			_pisa_ult = sd
			_pisa_t = 0.0
			q.t = 0.0
			q.p = cad + fw * minf(d, PISA_ANTES) + (e - cad) * Vector3(1, 0, 1) - fw * d
		if q.on:
			q.w = move_toward(q.w, 1.0, dt / 0.045)
		else:
			q.w = move_toward(q.w, 0.0, dt / 0.09)
			q.p = (q.p as Vector3) + fw * spd * dt * 0.85          # al despegar, el pie sale con el cuerpo, no se queda enganchado
		_pisa[sd] = q
		if q.w > 0.0:
			var dp2 := ((q.p as Vector3) - cad).dot(fw)
			var punta := 0.11 * smoothstep(-0.12, -PISA_TRAS, dp2)
			if q.on: q.erase("alto")
			punta = maxf(punta, float(q.get("alto", 0.0)))      # venía por el aire: sigue por el aire
			_limb_ik(c, Vector3(q.p.x, ground_y + SOLE + _talon(c) + punta, q.p.z), _smooth(float(q.w)) * _tronco_w)
			if human and q.get("malla", false):      # el primer paso tras el pivotaje: la malla también lo deja donde pisó hasta que despega
				if q.on:
					human.pie_clava[sd] = [Vector3(q.p.x, ground_y + PivotePose.PIE_MALLA + punta, q.p.z), 1.0]
					human.media_planta[sd] = smoothstep(0.0, 0.05, punta)
				else: q.malla = false

## Quieto de pie: el peso descansa siempre en un pie. La captura de reposo mueve la cadera y las
## rodillas; el cuerpo baja lo justo para que el pie más bajo pise y el otro se asienta con la pierna.
var _ancla := {}
func _asienta_reposo() -> void:
	var gy := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	if gy == -INF:
		return
	var a := limb_end("fl").y
	var b := limb_end("fr").y
	var sobra := minf(a, b) - (gy + SOLE)
	pivot.global_position.y -= clampf(sobra, -0.06, 0.14)
	if _peso_w <= 0.0: _ancla.clear()
	for c in ["fl", "fr"]:
		var e := limb_end(c)
		if _peso_w > 0.0:
			# clavados donde estaban al quedarse quieto: se mueve el cuerpo, no los pies
			if not _ancla.has(c) or (_ancla[c] as Vector3).distance_to(e) > 0.35: _ancla[c] = e
			var k := _smooth(_peso_w)
			_limb_ik(c, Vector3(lerpf(e.x, _ancla[c].x, k), lerpf(e.y, gy + SOLE, k), lerpf(e.z, _ancla[c].z, k)), 1.0)
		elif e.y > gy + SOLE + 0.004 and e.y < gy + SOLE + 0.12:
			_limb_ik(c, Vector3(e.x, gy + SOLE, e.z), 1.0)

## Posición en el mundo del extremo (centro de la mano / suela) de cada miembro.
func limb_end(c: String) -> Vector3:
	match c:
		"hl": return (joints.elbow_l as Node3D).global_transform * Vector3(0, -ARM_L2, 0)
		"hr": return (joints.elbow_r as Node3D).global_transform * Vector3(0, -ARM_L2, 0)
		"fl": return (joints.knee_l as Node3D).global_transform * Vector3(0, -LEG_L2, 0)
		"fr": return (joints.knee_r as Node3D).global_transform * Vector3(0, -LEG_L2, 0)
	return Vector3.ZERO

## Las punteras miran adelante, algo abiertas, y no giran aunque lo hagan la cadera y la rodilla.
func _rumbo_pies(w: float) -> void:
	if human:
		for sd in ["l", "r"]:
			human.pie_rumbo[sd] = [(-global_basis.z).rotated(Vector3.UP, 0.16 if sd == "l" else -0.16), w]

## Pies plantados: el punto en planta lo da quien los pone; la altura, el suelo que hay debajo.
func _pies_en(l: Dictionary) -> Dictionary:
	var out := {}
	var y0 := player.global_position.y
	for c: String in l:
		var q: Vector3 = l[c]
		var gy := player.sensor.ground_below(Vector3(q.x, y0 + 0.5, q.z))
		# con el talón arriba el pie gira sobre la puntera: el tobillo avanza y la puntera no se mueve
		var h := minf(_talon(c), 0.147)
		q -= global_basis.z * (PUNTERA - sqrt(PUNTERA * PUNTERA - h * h))
		out[c] = Vector3(q.x, (gy if absf(gy - y0) < 0.35 else y0) + SOLE + (q.y - y0) + _talon(c), q.z)
	return out

func _limb_ik(c: String, target: Vector3, w: float) -> void:
	var side := "l" if c.ends_with("l") else "r"
	if c.begins_with("h"):
		var spine: Node3D = joints.spine
		# El codo apunta hacia atrás del tronco (el antebrazo se flexiona hacia delante)
		_ik(joints["shoulder_" + side], joints["elbow_" + side], target, ARM_L1, ARM_L2, spine.global_basis.z, 1.0, w)
		# kong: la palma llega ya abierta y al frente, no se endereza en el último instante
		var llega := player.state == PlayerController.State.VAULT and String(player.vault.get("kind", "")) in PlayerController.KONG_KINDS and player.vault_progress() < 0.3
		_flat_hand(side, minf(w * 3.0, 1.0) if llega else w)
	else:
		var pelvis: Node3D = joints.pelvis
		# La rodilla apunta hacia delante (la pierna se flexiona hacia atrás)
		var hacia := -pelvis.global_basis.z
		if c == "fl" and player.state == PlayerController.State.SKILL and String(player.skill.get("id", "")) == "heroe" and heroe_t(player.skill) < 0.72:
			# clavada de héroe: la rodilla alta se queda en el lado en que la pone la postura
			hacia = (joints["knee_" + side] as Node3D).global_position - ((joints["hip_" + side] as Node3D).global_position + limb_end("f" + side)) * 0.5
		_ik(joints["hip_" + side], joints["knee_" + side], target, LEG_L1, LEG_L2, hacia, -1.0, w)

## Manos en la barra: agarradas a la anchura de los hombros sobre el eje de la barra. El cuerpo
## cuelga de ellas: los hombros se colocan bajo la barra a la distancia que llega el brazo (codos
## apenas doblados), así el brazo nunca se estira de más ni las manos flotan lejos de la barra.
const BAR_GRIP_W := 0.29         # agarre algo más abierto que los hombros: los brazos suben en V
const BAR_SHOULDER := 0.615              # barra → línea de hombros (brazo casi estirado, codo sin bloquear)
func _bar_support() -> void:
	var hg: Dictionary = player.hang
	var piv: Vector3 = hg.pivot
	var axis: Vector3 = hg.get("axis", player.facing.cross(Vector3.UP))
	var right := player.facing.cross(Vector3.UP).normalized()
	if axis.dot(right) < 0.0:
		axis = -axis
	axis = axis.normalized()
	var w := clampf(float(hg.get("sup_w", 0.0)), 0.0, 1.0)
	var rb := Basis(Vector3.RIGHT, _bar_angle())
	var pb := (pivot.get_parent() as Node3D).global_basis.orthonormalized()
	var radial := (pb * rb * Vector3.UP).normalized()      # del cuerpo hacia la barra (colgado)
	var front := (pb * rb * Vector3.FORWARD).normalized()  # hacia donde mira el pecho
	var mid := ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position) * 0.5
	var want := piv - radial * BAR_SHOULDER - front * 0.1     # (los hombros de la malla van ~10 cm por delante)
	# En apoyo los hombros quedan por encima de la barra y algo por delante (brazos estirados abajo)
	var cab := float(hg.get("cab", 0.0))                  # a caballo sobre la barra: elevado, con los brazos rectos
	var alto := sin(clampf(float(hg.t) / PlayerController.BAR_CORTE_TIME, 0.0, 1.0) * PI) if hg.get("mode", "") == "corte" else 0.0
	var want_sup := piv + radial * (BAR_SUP_SHOULDER + 0.07 * maxf(cab, alto)) + front * 0.005 * (1.0 - cab)
	want = want.lerp(want_sup, w) - front * 0.8 * w * (1.0 - w)     # al pasar de colgado a apoyo, el pecho rodea la barra
	# Vertical y plantillas: los brazos van rectos y se abren desde el apoyo (brazo = PI) hasta quedar en línea con el cuerpo (0)
	var suelto_br := hg.has("brazo")
	var hacia := Vector3.UP
	if suelto_br:
		var br := float(hg.brazo)
		hacia = (pb * rb * (Vector3.UP * cos(br) + Vector3.FORWARD * sin(br))).normalized()      # del hombro a la barra
		want = piv - hacia * 0.55 - front * 0.05 * (1.0 + cos(br))
	var delta := want - mid
	delta -= axis * delta.dot(axis)                        # a lo largo de la barra no se mueve
	pivot.global_position += delta.limit_length(1.8 if suelto_br else 0.6)
	for sd in ["l", "r"]:
		var sgn := -1.0 if sd == "l" else 1.0
		var grip := piv + axis * BAR_GRIP_W * sgn
		# Colgado, los codos miran a los lados y un poco hacia atrás; en apoyo encima de la barra, hacia atrás
		var pole := (axis * sgn * 0.9 - front * 0.45).normalized().slerp(-front, clampf(w, 0.0, 1.0))
		# Corte de pierna: la mano de ese lado suelta, deja pasar la pierna y vuelve a agarrar
		var pasa := 0.0
		if hg.get("mode", "") == "corte" and (float(hg.lado) > 0.0) == (sd == "r"):
			pasa = sin(clampf((float(hg.t) / PlayerController.BAR_CORTE_TIME - 0.2) / 0.6, 0.0, 1.0) * PI)
			grip += radial * 0.26 * pasa + axis * sgn * 0.2 * pasa
		_limb_ik("h" + sd, (grip - hacia * 0.02) if suelto_br else grip - radial * 0.02 * (1.0 - w) + radial * 0.02 * w, 1.0)
		contact_w["h" + sd] = 1.0
		if human:
			# Colgado: muñeca por debajo y detrás de la barra (la palma en la cara de atrás, los dedos
			# por encima). En apoyo: la palma encima de la barra, muñeca por encima
			var hang_goal := grip - radial * 0.065 - front * 0.05
			var sup_goal := grip + radial * 0.05 - front * 0.02
			human.hand_goals[sd] = [(grip - hacia * 0.055) if suelto_br else hang_goal.lerp(sup_goal, w), pole]
			if not suelto_br and w < 0.98:      # la palma va contra la barra y los dedos la rodean por encima (antes quedaban en el aire, 4 cm más allá)
				human.hand_goals[sd].append_array([(radial * 0.97 + front * 0.24).normalized(), front, 1.0 - w])
			human.barra_fija = true
	if hg.get("mode", "") == "planta" and float(hg.get("pliegue", 0.0)) > 0.0:
		# Plantillas: la planta de los pies empuja la barra, por fuera de las manos
		for sd in ["l", "r"]:
			_limb_ik("f" + sd, piv + axis * 0.36 * (-1.0 if sd == "l" else 1.0) - hacia * 0.03, _smooth((float(hg.pliegue) - 0.5) / 0.45))

## EQUILIBRIO EN VALLA O BARRA. Mirando a lo largo: un pie delante del otro sobre la línea,
## rodillas flexionadas, tronco algo adelantado, mirada a la barra y brazos abiertos que corrigen
## despacio (el cuerpo oscila a los lados y los brazos compensan al revés); andando, pasos cortos
## de talón a punta. Mirando de través (recién caído de un salto de precisión): pies juntos sobre
## la barra, agachado y brazos delante, como en una precisión clavada.
const RAIL_STEP := 0.3
var _rail_sway := 0.0
var _rail_sway_v := 0.0
var _rail_t := 0.0
var _rail_kick_t := 1.5                  # próximo desequilibrio (s)
var _rail_lift := 0.0                    # pierna libre levantada para compensar (signo = lado)
var _rail_was := false

func _rail_along() -> float:
	var ax: Vector3 = player.rail.get("axis", Vector3.RIGHT)
	var f := Vector3(player.facing.x, 0.0, player.facing.z).normalized()
	return absf(f.dot(ax))

func _rail_pose(target: Dictionary, dt: float) -> float:
	_rail_t += dt
	var spd := player.speed()
	if not _rail_was or player.state_time < 0.05:
		# Recién posado: el impacto lo desequilibra (más si venía de lejos o rápido)
		var imp := float(player.last_landing.get("impact", 3.0))
		_rail_sway = 0.0
		_rail_sway_v = (1.0 if randf() < 0.5 else -1.0) * clampf(0.5 + imp * 0.14, 0.5, 1.5)
		_rail_kick_t = randf_range(1.5, 3.0)
	_rail_was = true
	# De vez en cuando pierde un poco el equilibrio (más a menudo andando) y lo recupera
	_rail_kick_t -= dt * (1.0 + spd * 1.5)
	if _rail_kick_t <= 0.0:
		_rail_kick_t = randf_range(2.0, 4.5)
		_rail_sway_v += (1.0 if randf() < 0.5 else -1.0) * randf_range(0.5, 1.2) * (1.0 if spd > 0.2 else 0.5)
	# Balanceo lateral: muelle con pequeños empujones irregulares (no una onda perfecta)
	var push := sin(_rail_t * 1.7) * 0.6 + sin(_rail_t * 2.9 + 1.3) * 0.4 + spd * 0.4 * sin(_rail_t * 5.0)
	# EQUILIBRIO (atributo): con más nivel se tambalea menos y se recupera antes
	var bal := player.t.balance_skill
	_rail_sway_v += (push * 2.5 * (1.0 - 0.6 * bal) - _rail_sway * 9.0 * (1.0 + 0.5 * bal) - _rail_sway_v * 2.2 * (1.0 + 0.8 * bal)) * dt
	_rail_sway += _rail_sway_v * dt
	var sw := clampf(_rail_sway, -1.0, 1.0)
	# Desequilibrio grande: la pierna del lado contrario sale hacia fuera como contrapeso
	var big := _smooth((absf(sw) - 0.45) / 0.3)
	_rail_lift = move_toward(_rail_lift, -signf(sw) * big, dt * 5.0)
	var along := _smooth((_rail_along() - 0.45) / 0.3)
	var w := clampf(player.state_time / 0.25, 0.0, 1.0)      # entra desde la recepción
	var p := {}
	# Brazos: abiertos casi en cruz, el del lado al que cae sube y el otro baja (compensan)
	var calma := _smooth((player.state_time - 0.35) / 0.7) if spd < 0.2 else 0.0      # ya parado, se yergue y baja los brazos
	var arm_up_l := 0.55 * maxf(sw, 0.0) - 0.25 * calma
	var arm_up_r := 0.55 * maxf(-sw, 0.0) - 0.25 * calma
	var a_al := {"shoulder_l": Vector3(0.3 + 0.1 * sw, 0, -0.68 - arm_up_l), "shoulder_r": Vector3(0.3 - 0.1 * sw, 0, 0.68 + arm_up_r),
		"elbow_l": Vector3(0.7, 0, 0), "elbow_r": Vector3(0.7, 0, 0),
		"spine": Vector3(0.18, 0, -0.12 * sw), "neck": Vector3(0.45, 0, 0.1 * sw),
		"hip_l": Vector3(0.35, 0, 0), "hip_r": Vector3(0.35, 0, 0),
		"knee_l": Vector3(-0.6, 0, 0), "knee_r": Vector3(-0.6, 0, 0)}
	# De través: pies juntos, agachado, brazos delante
	var a_cr := {"shoulder_l": Vector3(lerpf(0.95, 0.35, calma) + 0.15 * sw, 0, -0.42), "shoulder_r": Vector3(lerpf(0.95, 0.35, calma) - 0.15 * sw, 0, 0.42),
		"elbow_l": Vector3(0.65, 0, 0), "elbow_r": Vector3(0.65, 0, 0),
		"spine": Vector3(lerpf(0.35, 0.16, calma), 0, -0.08 * sw), "neck": Vector3(lerpf(0.35, 0.2, calma), 0, 0),
		"hip_l": Vector3(lerpf(0.95, 0.42, calma), 0, 0.05), "hip_r": Vector3(lerpf(0.95, 0.42, calma), 0, -0.05),
		"knee_l": Vector3(lerpf(-1.45, -0.7, calma), 0, 0), "knee_r": Vector3(lerpf(-1.45, -0.7, calma), 0, 0)}
	for k in a_al.keys():
		p[k] = (a_cr[k] as Vector3).lerp(a_al[k] as Vector3, along)
	# Recuperación: el brazo del lado al que cae da molinetes rápidos y el tronco se dobla al
	# lado contrario; la pierna libre se abre (el pie se separa de la barra)
	if big > 0.01:
		var mill := sin(_rail_t * 9.0) * 0.4 * big
		var side_l := sw > 0.0
		var ks := "shoulder_l" if side_l else "shoulder_r"
		var v: Vector3 = p[ks]
		p[ks] = v + Vector3(mill, 0.0, (-0.4 if side_l else 0.4) * big)
		var sp: Vector3 = p.spine
		p.spine = sp + Vector3(0.1 * big, 0.0, -0.25 * sw * big)
		var lk := "hip_r" if _rail_lift > 0.0 else "hip_l"
		var lv: Vector3 = p[lk]
		p[lk] = lv + Vector3(0.25, 0.0, (0.55 if _rail_lift > 0.0 else -0.55)) * absf(_rail_lift)
		var kk := "knee_r" if _rail_lift > 0.0 else "knee_l"
		var kv: Vector3 = p[kk]
		p[kk] = kv + Vector3(-0.4, 0.0, 0.0) * absf(_rail_lift)
	_apply(target, p, w)
	return lerpf(lerpf(0.2, 0.08, calma), 0.07, along) * w

func _rail_feet() -> void:
	var r: Dictionary = player.rail
	var ax: Vector3 = r.axis
	var a: Vector3 = r.a
	var y := float(r.y) + SOLE
	var f := Vector3(player.facing.x, 0.0, player.facing.z).normalized()
	var dir := ax if f.dot(ax) >= 0.0 else -ax
	var along := _smooth((_rail_along() - 0.45) / 0.3)
	var s := (player.global_position - a).dot(dir)
	var spd := player.speed()
	var feet := {}
	# A lo largo: cada pie se planta en la línea y avanza un paso entero mientras el otro apoya
	for k in 2:
		var v := (s / RAIL_STEP + k) * 0.5
		var i := floorf(v)
		var fr := v - i
		var sw := _smooth((fr - 0.5) * 2.0) if fr > 0.5 else 0.0
		var sk := (2.0 * i + 2.0 * sw - k + 0.5) * RAIL_STEP
		var lift := sin(PI * sw) * 0.09 * clampf(spd / 0.3, 0.0, 1.0)
		var pa := a + dir * sk
		feet["fl" if k == 0 else "fr"] = Vector3(pa.x, y + lift, pa.z)
	# De través: los dos pies juntos sobre la barra, a los lados del cuerpo
	var right := f.cross(Vector3.UP).normalized()
	var rs := ax if right.dot(ax) >= 0.0 else -ax
	var c := a + dir * s
	var cross := {"fl": c - rs * 0.1, "fr": c + rs * 0.1}
	for k in ["fl", "fr"]:
		var cr: Vector3 = cross[k]
		var tgt: Vector3 = Vector3(cr.x, y, cr.z).lerp(feet[k], along)
		var wk := 1.0
		if (k == "fr" and _rail_lift > 0.0) or (k == "fl" and _rail_lift < 0.0):
			wk = 1.0 - absf(_rail_lift)                # pierna de contrapeso: suelta de la barra
		contact_w[k] = wk
		plants[k] = tgt
		if wk > 0.0:
			_limb_ik(k, tgt, wk)
	contact_w["hl"] = 0.0
	contact_w["hr"] = 0.0

var _was_bar := false
var _last_bar_angle := 0.0
const BAR_APOYO_INCLINA := 0.24         # inclinación del apoyo facial (rad)
const BAR_SUP_SHOULDER := 0.5           # apoyo: barra → línea de hombros (brazos estirados hacia abajo)

## Ángulo del cuerpo alrededor de la barra: el del péndulo colgado o, en apoyo, el de la vuelta de cadera
func _bar_angle() -> float:
	var hg: Dictionary = player.hang
	var w := clampf(float(hg.get("sup_w", 0.0)), 0.0, 1.0)
	if hg.has("brazo"):                      # vertical y plantillas: el controlador da el giro del cuerpo
		return float(hg.giro)
	# En apoyo el cuerpo va recto e inclinado: hombros algo por delante de la barra, muslos apoyados y pies detrás
	return lerpf(float(hg.get("phi", 0.0)), float(hg.get("circ", 0.0)) - BAR_APOYO_INCLINA * (1.0 - float(hg.get("cab", 0.0))), w)

## Pose en la barra. Colgado: balanceo de gimnasta (arqueado detrás, carpado y patada delante) que
## sigue al péndulo. En apoyo: brazos estirados abajo, tronco algo inclinado sobre la barra; en la
## vuelta de cadera y la salida por debajo se carpa (piernas pegadas a la barra).
func _bar_pose(target: Dictionary) -> void:
	var hg: Dictionary = player.hang
	var phi := float(hg.get("phi", 0.0))
	var om := float(hg.get("omega", 0.0))
	var w := clampf(float(hg.get("sup_w", 0.0)), 0.0, 1.0)
	var mode: String = hg.get("mode", "hang")
	# BALANCEO EN LÁTIGO, según por dónde va del vaivén (fa = 0 abajo yendo adelante · PI/2 arriba delante · PI abajo volviendo ·
	# -PI/2 arriba detrás): al bajar las piernas se quedan atrás con el pecho abierto; al pasar por abajo dan la patada; delante la
	# cadera se recoge y la espalda se ahueca; y a la vuelta el cuerpo se estira otra vez. `amp`: cuánto se balancea.
	var w0 := sqrt(9.8 / PlayerController.BAR_LC)
	var amp := _smooth(sqrt(phi * phi + om * om / (w0 * w0)) / 1.05)
	var fa := atan2(phi, om / w0)
	var patada := cos(fa - 0.95)                       # +1 un poco después de pasar por abajo hacia delante
	var hip := 0.06 + amp * (0.16 + 0.60 * patada)
	var knee := -0.22 - amp * (0.05 + 0.42 * _smooth(0.5 + 0.5 * cos(fa + 0.55)))
	# Estilo parkour, no gimnasia: piernas sueltas, cada una por su cuenta. La derecha llega tarde a la patada y va más doblada,
	# y nunca se quedan clavadas (vida)
	var t_viva := player.state_time
	var vida_l := 0.05 * sin(t_viva * 2.1)
	var vida_r := 0.06 * sin(t_viva * 1.7 + 1.3)
	var hip_r2 := 0.06 + amp * (0.16 + 0.52 * cos(fa - 0.95 - 0.55))
	var knee_r2 := -0.34 - amp * (0.05 + 0.62 * _smooth(0.5 + 0.5 * cos(fa + 0.55 - 0.6)))
	# Barra baja: piernas encogidas (rodillas atrás) para no arrastrar los pies por el suelo
	var legs := clampf(float(hg.get("legs", 0.0)), 0.0, 1.0)
	legs *= lerpf(1.0, 0.15, _smooth((1.0 - cos(phi)) / 0.32))      # lejos de abajo ya no roza: las suelta y se estira
	hip += 0.35 * legs
	knee -= 1.5 * legs
	hip_r2 += 0.35 * legs
	knee_r2 -= 1.45 * legs
	var suelto := 1.0 - 0.6 * legs
	var h_spine := 0.05 - amp * 0.24 * cos(fa - 0.7)
	var h_sh := 3.12 - amp * 0.16 * maxf(sin(fa), 0.0)
	var h_elb := 0.06 + amp * 0.14 * maxf(sin(fa), 0.0)
	if mode == "up":
		# Tirón: codos doblados a mitad de la dominada
		var u := clampf(float(hg.get("t", 0.0)) / PlayerController.BAR_UP_TIME, 0.0, 1.0)
		h_elb = lerpf(0.05, 1.9, sin(u * PI))
		hip = lerpf(hip, 0.75, sin(u * PI))
		hip_r2 = lerpf(hip_r2, 0.35, sin(u * PI))      # sube con un golpe de rodilla, una pierna antes que la otra
		knee = lerpf(knee, -1.05, sin(u * PI))
		knee_r2 = lerpf(knee_r2, -0.7, sin(u * PI))
	# Apoyo
	var s_hip := 0.02
	var s_spine := -0.08                             # pecho ahuecado, cuerpo en una línea
	var s_knee := -0.18
	var s_hip_r := s_hip + 0.12                      # apoyado sin rigidez: una rodilla recogida
	var s_knee_r := -0.5
	if mode == "pull":
		# Subida de estómago: las piernas suben juntas por delante y pasan por encima de la barra; al llegar arriba se abre
		var u := clampf(float(hg.get("t", 0.0)) / PlayerController.BAR_PULL_TIME, 0.0, 1.0)
		var carpa := _smooth(u / 0.3) * (1.0 - _smooth((u - 0.5) / 0.38))
		hip = lerpf(hip, 1.45, carpa)
		s_hip = lerpf(s_hip, 1.45, carpa)
		hip_r2 = lerpf(hip_r2, 1.15, carpa)
		s_hip_r = lerpf(s_hip_r, 1.15, carpa)
		knee = lerpf(knee, -0.95, carpa)
		s_knee = lerpf(s_knee, -0.95, carpa)
		knee_r2 = lerpf(knee_r2, -0.75, carpa)
		s_knee_r = lerpf(s_knee_r, -0.75, carpa)
		s_spine = lerpf(s_spine, -0.3, carpa)
	if mode == "circle":
		var u := clampf(float(hg.get("t", 0.0)) / PlayerController.BAR_CIRCLE_TIME, 0.0, 1.0)
		var pk := sin(u * PI)
		s_hip = lerpf(s_hip, 0.62, pk)               # vuelta atrás: la primera pierna tira y la otra la sigue
		s_hip_r = lerpf(s_hip_r, 0.28, pk)
		s_knee = lerpf(s_knee, -0.75, pk)
		s_knee_r = lerpf(s_knee_r, -0.6, pk)
		s_spine = lerpf(s_spine, -0.22, pk)
	elif mode == "under":
		var u := clampf(float(hg.get("t", 0.0)) / PlayerController.BAR_UNDER_TIME, 0.0, 1.0)
		s_hip = lerpf(1.3, 0.2, u * u)               # carpado y se abre al soltar
		s_spine = lerpf(0.4, -0.1, u)
	elif mode == "cast":
		# Impulso atrás: las piernas van un poco delante y luego atrás y arriba, con el cuerpo recto
		var u := clampf(float(hg.get("t", 0.0)) / PlayerController.BAR_CAST_PREP, 0.0, 1.0)
		s_hip = lerpf(0.55 * sin(minf(u / 0.45, 1.0) * PI), -0.3, _smooth((u - 0.4) / 0.4))
		s_hip_r = lerpf(0.4 * sin(minf(maxf(u - 0.1, 0.0) / 0.45, 1.0) * PI), 0.1, _smooth((u - 0.5) / 0.4))
		s_knee = -0.25 - 0.35 * sin(u * PI)
		s_knee_r = -0.35 - 0.5 * sin(u * PI)
	target.hip_l.x = lerpf(hip + 0.03 * suelto + vida_l, s_hip + vida_l, w); target.hip_r.x = lerpf(hip_r2 + vida_r, s_hip_r + vida_r, w)
	target.knee_l.x = lerpf(knee, s_knee, w) - absf(vida_l) * 1.5; target.knee_r.x = lerpf(knee_r2, s_knee_r, w) - absf(vida_r) * 1.5
	target.spine.x = lerpf(h_spine, s_spine, w)
	target.neck.x = lerpf(0.06 - 0.34 * sin(clampf(phi, -1.4, 1.4)) - 0.5 * (h_spine - 0.05), -0.05, w)      # la mirada, al frente
	target.shoulder_l.x = lerpf(h_sh, 0.2, w); target.shoulder_r.x = lerpf(h_sh, 0.2, w)
	target.elbow_l.x = lerpf(h_elb, 0.05, w); target.elbow_r.x = lerpf(h_elb, 0.05, w)
	if hg.has("brazo"):
		# Vertical invertida: todo en línea, piernas juntas y pecho ahuecado. Plantillas: plegado con los pies en la barra
		var f := float(hg.get("pliegue", 0.0))
		var salida: float = 0.35 * _smooth((float(hg.get("giro", 0.0)) - 0.2) / 0.8) if mode == "planta" else 0.0
		var sube := 0.0
		if mode == "vert_up":
			sube = sin(clampf(float(hg.t) / PlayerController.BAR_VERT_TIME, 0.0, 1.0) * PI) * 0.35      # de carpado a recto
		for s in ["l", "r"]:
			# vertical de calle: piernas en tijera, una rodilla suelta, y corrigen el equilibrio sin parar
			var izq: bool = s == "l"
			var tijera := (0.34 if izq else -0.3) * _smooth(1.0 - float(hg.brazo) / 1.6) if mode != "planta" else (0.1 if izq else -0.12)
			tijera += (vida_l if izq else -vida_r) * 1.6
			target["hip_" + s].x = lerpf(0.16 + salida + sube + tijera, 2.45, f)
			target["hip_" + s].z = (-0.38 if s == "l" else 0.38) * f
			target["knee_" + s].x = lerpf((-0.22 if izq else -0.75) if mode != "planta" else (-0.25 if izq else -0.45), -0.35, f)
			target["shoulder_" + s].x = PI - float(hg.brazo)
			target["elbow_" + s].x = 0.03
		target.spine.x = lerpf(-0.05, -0.3, f)
		target.neck.x = lerpf(0.16, -0.1, f)
	elif mode in ["corte", "cabal", "mill"]:
		# A caballo: una pierna delante y otra detrás, las dos extendidas; la que corta pasa por fuera y por encima de la barra
		var lado := float(hg.get("lado", 1.0))
		var cab := float(hg.get("cab", 1.0))
		var arco := sin(clampf(float(hg.t) / PlayerController.BAR_CORTE_TIME, 0.0, 1.0) * PI) if mode == "corte" else 0.0
		var uc := clampf(float(hg.t) / PlayerController.BAR_CORTE_TIME, 0.0, 1.0) if mode == "corte" else 0.0
		var arriba := _smooth(uc / 0.3) * (1.0 - _smooth((uc - 0.66) / 0.34))      # sube de lado, barre por encima y baja
		var barre := lerpf(-1.0, 1.0, _smooth((uc - 0.24) / 0.44)) * (-1.0 if hg.get("vuelve", false) else 1.0)
		var abre := 0.0
		if mode == "mill":
			abre = sin(clampf(float(hg.t) / PlayerController.BAR_MILL_TIME, 0.0, 1.0) * PI)
		var a := "r" if lado > 0.0 else "l"
		var b := "l" if lado > 0.0 else "r"
		target["hip_" + a].x = lerpf(0.02, 1.0 + 0.25 * abre, cab)
		target["hip_" + a].z = lado * 1.8 * arriba
		target["hip_" + a].y = lado * 0.95 * barre * arriba
		target["knee_" + a].x = lerpf(-0.2, -0.42, cab) - vida_l - 0.25 * arriba
		target["hip_" + b].x = lerpf(0.02, -0.5 - 0.1 * abre, cab)
		target["knee_" + b].x = lerpf(-0.4, -0.62, cab) + 0.2 * abre - absf(vida_r)
		target.spine.x = lerpf(-0.08, -0.04, cab)
		target.spine.z = lado * 0.36 * arco

## LLEGA A UNA PARED SIN PULSAR NADA: levanta las manos cuando la ve encima (antes cuanto más rápido va), la recibe con
## las palmas, los codos amortiguan según el golpe y luego empujan hasta dejar el cuerpo separado. Todo automático.
const PARED_FRENA := 0.95              # distancia a la que empieza a frenar el cuerpo
const PARED_LEJOS := 0.57              # del centro del cuerpo al muro, ya recuperado
var pared_w := 0.0                     # 0..1 cuánto está recibiendo (para la postura de las piernas)
var _pared_t := -1.0                   # tiempo desde que toca (-1 = aún no)
var _pared_v := 0.0                    # velocidad con la que llegó
var _pared_suelta := 0.0
func _recibe_pared(st: int, dt: float) -> Dictionary:
	var out := {}
	var f := ObstacleSensor.flat(player.facing).normalized()
	var v := ObstacleSensor.flat(player.velocity).length()
	var empuja: bool = player.intent.move.length() > 0.2
	if st == PlayerController.State.GROUND and f != Vector3.ZERO and human.capa_w <= 0.0 and player.manos_en.is_empty():
		var o := player.global_position + Vector3.UP * 1.24
		var ve := maxf(1.0, 0.55 + v * 0.26)
		var h := player.sensor.ray(o, o + f * ve)
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.3 and not player.paso_delante(f, v, ve + 0.1):
			var n := ObstacleSensor.flat(h.normal).normalized()
			var d := (o - (h.position as Vector3)).dot(n)
			if f.dot(-n) > 0.72 and (empuja or v > 0.6 or _pared_t >= 0.0):
				if _pared_t < 0.0:
					_pared_v = maxf(_pared_v, v)
					if d < 0.62: _pared_t = 0.0
				else: _pared_t += dt
				_pared_suelta = 0.0 if empuja or _pared_t < 0.0 else _pared_suelta + dt
				var golpe := clampf(_pared_v / 7.0, 0.0, 1.0)
				# Frena antes de llegar: el último medio metro se recorre cada vez más despacio, con las palmas ya puestas; los codos
				# ceden con el golpe hasta `cerca` y después empujan. El cuerpo nunca llega al muro.
				var cerca := lerpf(0.53, 0.46, golpe)
				var hasta := lerpf(cerca, PARED_FRENA, clampf((d - 0.26) / (PARED_FRENA - 0.26), 0.0, 1.0)) if d < PARED_FRENA else 0.0
				if _pared_t >= 0.0:
					hasta = maxf(hasta, lerpf(cerca, PARED_LEJOS, _smooth((_pared_t - 0.12) / lerpf(0.3, 0.5, golpe))))
				out = {"n": n, "sep": maxf(hasta - d, 0.0), "inclina": 0.0}
				if _pared_suelta < 0.3:
					var lado := Vector3.UP.cross(n)      # hacia la derecha de quien mira al muro
					for sd in ["l", "r"]:
						var q := o + lado * (-0.2 if sd == "l" else 0.2) + Vector3.UP * (0.03 if sd == "l" else -0.02)
						var hq := player.sensor.ray(q, q - n * (d + 0.25))
						if not hq.is_empty() and (hq.normal as Vector3).dot(n) > 0.9: out[sd] = hq.position
					out.inclina = lerpf(0.45, 1.0, golpe * (1.0 - _smooth((_pared_t - 0.1) / 0.5))) if out.has("l") or out.has("r") else 0.0
	if out.is_empty():
		_pared_t = -1.0; _pared_v = 0.0; _pared_suelta = 0.0
	pared_w = move_toward(pared_w, 1.0 if _pared_t >= 0.0 and out.has("inclina") and float(out.inclina) > 0.0 else 0.0, dt * (6.0 if _pared_t >= 0.0 else 3.0))
	return out

## CORRE O ANDA PEGADO A UNA PARED (a menos de 20 cm del costado), o corre por ella: el cuerpo se separa lo justo y la
## mano de ese lado va rozándola, con la palma plana y un poco por delante del hombro.
const ROZA := 0.47                     # del centro del cuerpo a la pared: medio cuerpo + 20 cm
var _roza_sd := ""
func _roza_pared(st: int) -> Dictionary:
	var S := PlayerController.State
	var antes := _roza_sd
	_roza_sd = ""
	var v := ObstacleSensor.flat(player.velocity)
	if not st in [S.GROUND, S.WALLRUN] or v.length() < 0.5 or human.capa_w > 0.0 or not player.manos_en.is_empty() or player.jump_load > 0.0:
		return {}
	var f := v.normalized()
	var o := player.global_position + Vector3.UP * (1.32 if st == S.GROUND else 1.4)
	var der := f.cross(Vector3.UP)
	var cerca := ROZA + (0.12 if antes != "" or st == S.WALLRUN else 0.0)
	var out := {}
	for sd in ["l", "r"]:
		var l := der * (1.0 if sd == "r" else -1.0)
		var h := player.sensor.ray(o, o + l * cerca)
		if h.is_empty() or absf((h.normal as Vector3).y) > 0.3 or (h.normal as Vector3).dot(-l) < 0.75: continue
		var n := ObstacleSensor.flat(h.normal).normalized()
		var d := (o - (h.position as Vector3)).dot(n)
		if not out.is_empty() and d > float(out.d): continue
		var g := f - n * f.dot(n)
		var q := o + g * 0.34 + Vector3.UP * (0.02 * sin(phase) if st == S.GROUND else 0.0)
		var h2 := player.sensor.ray(q, q - n * (d + 0.15))
		if h2.is_empty() or (h2.normal as Vector3).dot(n) < 0.9: continue       # la pared se acaba: la mano la suelta
		out = {"n": n, "sep": maxf((0.40 if st == S.GROUND else d) - d, 0.0), "inclina": 0.0, "desliza": g.normalized(), "d": d}
		out[sd] = h2.position
		_roza_sd = sd
	return out

## Piernas de quien aguanta contra un muro: un pie delante con la rodilla doblada y el otro atrás, empujando.
func _piernas_pared(p: Dictionary) -> void:
	var w := _smooth(pared_w) * (1.0 - _smooth((player.speed() - 1.0) / 2.0))
	if w <= 0.0: return
	p.spine = (p.spine as Vector3).lerp(Vector3(-0.04, 0, 0), w)      # hombros de frente al muro: los dos brazos llegan igual
	if p.has("pelvis"): p.pelvis = (p.pelvis as Vector3).lerp(Vector3.ZERO, w)
	p.hip_l = (p.hip_l as Vector3).lerp(Vector3(0.42, 0, -0.05), w); p.knee_l = (p.knee_l as Vector3).lerp(Vector3(-0.5, 0, 0), w)
	p.hip_r = (p.hip_r as Vector3).lerp(Vector3(-0.3, 0, 0.07), w); p.knee_r = (p.knee_r as Vector3).lerp(Vector3(-0.2, 0, 0), w)

## Corriendo contra una pared o una caja alta: la zancada se acorta para que el pie de delante no
## se meta dentro (la pierna no se adelanta más de lo que deja el hueco hasta el obstáculo).
func _short_stride(p: Dictionary) -> void:
	var f := Vector3(player.facing.x, 0.0, player.facing.z)
	if f.length() < 0.01:
		return
	f = f.normalized()
	var space := player.get_world_3d().direct_space_state
	var o := player.global_position + Vector3.UP * 0.4
	var q := PhysicsRayQueryParameters3D.create(o, o + f * 0.8)
	q.exclude = [player.get_rid()]
	q.collision_mask = 1
	var h := space.intersect_ray(q)
	if h.is_empty() or (h.normal as Vector3).y > 0.6:
		return
	var d := (h.position as Vector3).distance_to(o)
	# Hueco libre delante de la cadera -> flexión máxima de cadera (pie a ~0,9 m de la cadera)
	var mx := asin(clampf((d - 0.12) / 0.9, 0.0, 1.0))
	for sd in ["l", "r"]:
		var hk: String = "hip_" + sd
		var hv: Vector3 = p[hk]
		if hv.x > mx:
			hv.x = mx
			p[hk] = hv

## Mano apoyada: la muñeca se dobla para que la palma quede plana sobre la superficie y los dedos
## apunten hacia delante (como en un kong o un apoyo real). Sin esto la mano seguía la línea del
## antebrazo y apoyaba con la palma mirando al frente (parecía al revés).
func _flat_hand(side: String, w: float) -> void:
	var wr: Node3D = wrists.get(side)
	if wr == null or w <= 0.0 or player.state == PlayerController.State.HANG:
		return                                   # colgado: la mano agarra (no se apoya plana)
	var fwd := player.vault.get("dir", player.facing) as Vector3 if player.state == PlayerController.State.VAULT else player.facing
	fwd = Vector3(fwd.x, 0.0, fwd.z)
	if fwd.length() < 0.01:
		return
	fwd = fwd.normalized()
	# Mano: los dedos van por -Y local y la palma mira a -Z local
	var y := -fwd
	var z := Vector3.UP
	var target := Basis(y.cross(z).normalized(), y, z)
	var cur := (joints["elbow_" + side] as Node3D).global_basis.orthonormalized()   # el codo ya resuelto por la IK
	var rel := cur.inverse() * target
	var q := rel.get_rotation_quaternion()
	var ang := q.get_angle()
	if ang > WRIST_MAX:
		q = Quaternion().slerp(q, WRIST_MAX / ang)
	wr.basis = Basis(Quaternion().slerp(q, clampf(w, 0.0, 1.0)))
	if human:
		human.wrist_aim[side] = [fwd, w]

## IK analítico de dos huesos. bend_sign +1: el segundo hueso se dobla hacia -Z local (codo);
## -1: hacia +Z (rodilla). El resultado se mezcla con la pose (peso w).
func _ik(upper: Node3D, lower: Node3D, target: Vector3, l1: float, l2: float, pole: Vector3, bend_sign: float, w: float) -> void:
	var parent := upper.get_parent() as Node3D
	var pg := parent.global_transform
	var root := pg * upper.position
	var v := target - root
	if v.length() < 0.0001:
		return
	var dir := v.normalized()
	var d := clampf(v.length(), 0.05, (l1 + l2) * 0.999)
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var bend := PI - acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))
	var p := pole - dir * pole.dot(dir)
	if p.length() < 0.001:
		p = pg.basis.x - dir * pg.basis.x.dot(dir)
	p = p.normalized()
	var u := (dir * cos(a) + p * sin(a)).normalized()
	var y := -u
	var z := (p - u * p.dot(u)).normalized() * bend_sign
	var x := y.cross(z).normalized()
	var local := pg.basis.orthonormalized().inverse() * Basis(x, y, z)
	upper.basis = upper.basis.orthonormalized().slerp(local.orthonormalized(), clampf(w, 0.0, 1.0))
	var lr := lower.rotation
	lower.rotation = Vector3(lerpf(lr.x, bend * bend_sign, w), lr.y * (1.0 - w), lr.z * (1.0 - w))

func _ease_in_out(s: float) -> float:
	return s * s * (3.0 - 2.0 * s)

## De pie relajado: respiración, peso algo más en una pierna, brazos sueltos con los codos
## ligeramente flexionados y un leve balanceo.
## Parado: postura de atleta relajado con vida. Siempre: respiración (pecho y hombros), cambio
## lento del peso de una pierna a otra y mirar alrededor de vez en cuando. Si sigue parado, cada
## pocos segundos hace una acción de atleta que se mantiene caliente: soltar los brazos, girar los
## hombros o botar en el sitio. Tiempo de juego (reproducible), sin tirones (todo con fundidos).
var idle_t := 0.0                # segundos parado (lo pone _process)
var idle_action := ""            # acción en curso (pruebas)
const IDLE_ACTIONS := ["brazos", "hombros", "botar", "mirar"]

const EJE_PELVIS := -0.015       # pecho fuera: la pelvis bascula un poco, el lomo se arquea y la cabeza queda a plomo
const EJE_LOMO := 0.155
const EJE_CUELLO := -0.115
const ABRE_TORSO := 0.12          # rad que se abre cada brazo en reposo cuando va sin camiseta
const ABRE_PIERNA := 0.068
const ABRE_PUNTA := 0.22
## conversación: 1 = atiende a quien le habla (deja de curiosear alrededor)
var atiende := 0.0
var _caida_v := 0.0
var joyas: Joyas                    # collar y pulsera
const RONDADA_ZANCADA := 0.05      # s de la captura en los que ya está en zancada
const RONDADA_ENTRA := 0.17
var gestos: GestosManos            # manos que acompañan a la palabra (cinemáticas y diálogos)

func _idle_pose(p: Dictionary) -> void:
	var tm := _nat_t
	var b := sin(tm * 2.3)                                  # respiración
	# Base: de pie natural (oreja, hombro y cadera en la vertical), rodillas algo flexionadas
	p.spine.x = 0.18 + 0.025 * b
	p.neck.x = -0.04 - 0.02 * b
	# Brazos: separados del costado desde el hombro, colgando un poco por delante y con el codo apenas doblado
	var va := 0.050 * sin(tm * 0.83) + 0.018 * sin(tm * 1.37)          # vaivén lento: un poco hacia delante y hacia atrás…
	var vl := 0.036 * sin(tm * 0.59 + 0.7)                              # …y de un lado a otro
	p.shoulder_l.x = -0.20 + 0.02 * b + va; p.shoulder_r.x = -0.20 + 0.02 * b + va * 0.55 + 0.022 * sin(tm * 0.71 + 1.9)
	p.shoulder_l.z = -0.215 - 0.012 * b + vl; p.shoulder_r.z = 0.215 + 0.012 * b + vl
	p.elbow_l = Vector3(0.27, 0.10, 0.05); p.elbow_r = Vector3(0.29, -0.10, -0.05)
	p.hip_l.x = 0.17; p.hip_r.x = 0.2
	p.hip_l.z = -0.035; p.hip_r.z = 0.035
	p.knee_l.x = -0.32; p.knee_r.x = -0.36
	# Cambio de peso (ciclo de ~9 s): la cadera cae hacia la pierna de apoyo, la otra se relaja con
	# la rodilla más flexionada; el tronco compensa al otro lado
	var wsh := _smooth(0.5 + 0.5 * sin(tm * 0.7)) * 2.0 - 1.0        # -1 izquierda .. +1 derecha
	p.pelvis = (p.pelvis as Vector3) + Vector3(0, 0.04 * wsh, 0.07 * wsh)
	p.spine = (p.spine as Vector3) + Vector3(0, -0.03 * wsh, -0.06 * wsh)
	p.hip_l = (p.hip_l as Vector3) + Vector3(0.06 * maxf(wsh, 0.0), 0, -0.05 * wsh)
	p.hip_r = (p.hip_r as Vector3) + Vector3(0.06 * maxf(-wsh, 0.0), 0, -0.05 * wsh)
	p.knee_l = (p.knee_l as Vector3) + Vector3(-0.18 * maxf(wsh, 0.0), 0, 0)
	p.knee_r = (p.knee_r as Vector3) + Vector3(-0.18 * maxf(-wsh, 0.0), 0, 0)
	# Posturas de reposo capturadas (Mixamo): entran poco a poco al quedarse quieto y se van
	# alternando con fundido (peso que cambia de pierna, brazos y cabeza vivos)
	if use_mixamo and not idle_clips.is_empty() and idle_t > 0.4:
		var wi := _smooth((idle_t - 0.4) / 1.0) * 0.85 * (1.0 - maxf(0.9 * atiende, float(human != null and human.mirada != null and human.mirada.musculos.fijo)))
		var tt := idle_t - 0.4
		var acc := 0.0
		var k := 0
		var lens: Array[float] = []
		for ic in idle_clips:
			lens.append(float(ic.frame_count()) / 30.0)
		while true:
			var L: float = lens[k % lens.size()]
			if tt < acc + L:
				break
			acc += L
			k += 1
		var ca: MocapClip = idle_clips[k % idle_clips.size()]
		var lt2 := tt - acc
		var pa := ca.pose_at(lt2 * 30.0)
		var L2: float = lens[k % lens.size()]
		var fade := _smooth((lt2 - (L2 - 0.6)) / 0.6)
		if fade > 0.0:
			var cb: MocapClip = idle_clips[(k + 1) % idle_clips.size()]
			var pb := cb.pose_at((lt2 - L2 + 0.6) * 30.0)
			for jn in pa.keys():
				if pb.has(jn):
					pa[jn] = (pa[jn] as Vector3).lerp(pb[jn], fade)
		# Brazos: las capturas de reposo los separan y los giran hacia atrás (codos abiertos y palmas
		# hacia fuera, como si los brazos fueran más largos): en reposo cuelgan con la postura natural
		# y de la captura solo se toma un poco de vida
		var arms := {}
		for aj in ["shoulder_l", "shoulder_r", "elbow_l", "elbow_r"]:
			if pa.has(aj):
				arms[aj] = pa[aj]
				pa.erase(aj)
		_apply(p, pa, wi)
		_apply(p, arms, wi * 0.08)
	# De pie, relajado: las capturas doblan y abren demasiado las piernas
	for jn in ["hip_l", "hip_r", "knee_l", "knee_r"]:
		p[jn] = Vector3((p[jn] as Vector3).x * 0.22, p[jn].y, p[jn].z * 0.35)
	# Tronco a plomo: oreja, hombro, cadera y tobillo casi en la misma vertical; ni echado atrás ni sacando la cadera
	# y el pecho abierto con una curva muy leve hacia atrás
	p.spine = Vector3((p.spine as Vector3).x * 0.10 + EJE_LOMO, p.spine.y, p.spine.z * 0.7)
	p.pelvis = Vector3((p.pelvis as Vector3).x * 0.10 + EJE_PELVIS, p.pelvis.y, p.pelvis.z * 0.7)
	p.neck = Vector3((p.neck as Vector3).x * 0.35 + EJE_CUELLO, p.neck.y, p.neck.z)
	p.hip_l.x = p.hip_l.x * 0.5 - EJE_PELVIS + 0.01; p.hip_r.x = p.hip_r.x * 0.5 - EJE_PELVIS + 0.01
	p.knee_l.x *= 0.5; p.knee_r.x *= 0.5
	if human: human.reposo = move_toward(human.reposo, 1.0, 4.0 * get_process_delta_time())
	# Pose neutra (referencia del jugador): pies algo más abiertos que los hombros con las puntas hacia fuera, piernas casi rectas,
	# pecho abierto y brazos colgando separados del costado, con las manos a la altura del muslo
	p.hip_l = Vector3((p.hip_l as Vector3).x, ABRE_PUNTA, -ABRE_PIERNA + (p.hip_l as Vector3).z * 0.4)
	p.hip_r = Vector3((p.hip_r as Vector3).x, -ABRE_PUNTA, ABRE_PIERNA + (p.hip_r as Vector3).z * 0.4)
	# sin camiseta los brazos van algo más abiertos: los dorsales ocupan sitio y se tiene que ver aire entre el brazo y el costado
	if human and human.cuerpo and not human.cuerpo.puesto.top and p.has("shoulder_l") and p.has("shoulder_r"):
		p.shoulder_l = (p.shoulder_l as Vector3) + Vector3(0, 0, -ABRE_TORSO); p.shoulder_r = (p.shoulder_r as Vector3) + Vector3(0, 0, ABRE_TORSO)
	# Mirar alrededor: giros de cabeza lentos con pausas
	var look := sin(tm * 0.37) * _smooth(absf(sin(tm * 0.21)) * 1.6 - 0.4)
	p.neck = (p.neck as Vector3) + Vector3(0.05 * sin(tm * 0.53), 0.45 * look, 0)
	p.spine = (p.spine as Vector3) + Vector3(0, 0.1 * look, 0)
	# Acciones (tras 2,5 s parado): una cada 6 s, 2,6 s cada una, con fundido de entrada y salida
	idle_action = ""
	if human and human.mirada and human.mirada.musculos.fijo:      # actuando en una escena: quieto, manda la secuencia
		return
	if sacude >= 0.0:
		_sacude_pose(p)
		return
	if gestos and gestos.rasca >= 0.0:
		_gesto_cuerpo(p)
		return
	if idle_t < 2.5:
		return
	var cada := 6.0 if gestos == null else 26.0      # con gestos de persona, calentar es solo de vez en cuando
	var ti := idle_t - (2.5 if gestos == null else 16.0)
	if ti < 0.0: return
	var slot := int(ti / cada)
	var lt := fmod(ti, cada)
	if lt > 2.6:
		return
	var w := _smooth(lt / 0.35) * (1.0 - _smooth((lt - 2.2) / 0.4))
	idle_action = IDLE_ACTIONS[slot % IDLE_ACTIONS.size()]
	match idle_action:
		"brazos":
			# Suelta los brazos sacudiendo las manos (como antes de entrenar)
			var sh := sin(lt * 22.0)
			_apply(p, {"shoulder_l": Vector3(0.05 + 0.12 * sh, 0, -0.32), "shoulder_r": Vector3(0.05 - 0.12 * sh, 0, 0.32),
				"elbow_l": Vector3(0.35 + 0.2 * sh, 0, 0), "elbow_r": Vector3(0.35 - 0.2 * sh, 0, 0)}, w)
		"hombros":
			# Círculos de hombros hacia atrás con los brazos sueltos
			var a := lt * 5.0
			_apply(p, {"shoulder_l": Vector3(-0.1 + 0.25 * sin(a), 0, -0.22 - 0.12 * cos(a)),
				"shoulder_r": Vector3(-0.1 + 0.25 * sin(a + 0.5), 0, 0.22 + 0.12 * cos(a + 0.5)),
				"spine": Vector3(0.22 + 0.04 * cos(a), 0, 0), "neck": Vector3(0.05, 0, 0)}, w)
		"botar":
			# Botar suave en el sitio con las rodillas, brazos sueltos (listo para moverse)
			var bo := 0.5 + 0.5 * sin(lt * 12.0)
			_apply(p, {"knee_l": Vector3(-0.35 - 0.3 * bo, 0, 0), "knee_r": Vector3(-0.38 - 0.3 * bo, 0, 0),
				"hip_l": Vector3(0.2 + 0.15 * bo, ABRE_PUNTA, -ABRE_PIERNA), "hip_r": Vector3(0.22 + 0.15 * bo, -ABRE_PUNTA, ABRE_PIERNA),
				"shoulder_l": Vector3(0.1 + 0.15 * bo, 0, -0.25), "shoulder_r": Vector3(0.1 + 0.15 * bo, 0, 0.25),
				"elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(0.5, 0, 0), "spine": Vector3(0.1 - 0.05 * bo, 0, 0)}, w)
			idle_bounce = 0.05 * bo * w
		"mirar":
			# Mira atrás por encima del hombro y vuelve (el tronco acompaña)
			var lk := sin(lt / 2.6 * PI)
			p.neck = (p.neck as Vector3) + Vector3(0, 0.6 * lk * w, 0)
			p.spine = (p.spine as Vector3) + Vector3(0, 0.3 * lk * w, 0)
			p.pelvis = (p.pelvis as Vector3) + Vector3(0, 0.1 * lk * w, 0)
## El tronco acompaña al gesto: se inclina hacia el pie, hacia el brazo que se rasca o hacia la ropa
func _gesto_cuerpo(p: Dictionary) -> void:
	var w := gestos.fuerza(0.8, 0.9)
	var s := 1.0 if gestos._rs == "r" else -1.0
	match gestos.clase:
		"suela": p.spine = (p.spine as Vector3) + Vector3(-0.40, 0.05 * s, 0.05 * s) * w; p.pelvis = (p.pelvis as Vector3) + Vector3(-0.12, 0.0, 0.0) * w; p.neck = (p.neck as Vector3) + Vector3(-0.22, 0.0, 0.0) * w
		"ropa": p.spine = (p.spine as Vector3) + Vector3(-0.09, 0.0, 0.0) * w; p.neck = (p.neck as Vector3) + Vector3(-0.22, 0.0, 0.0) * w
		"codo", "antebrazo": p.spine = (p.spine as Vector3) + Vector3(-0.06, 0.05 * s, 0.0) * w; p.neck = (p.neck as Vector3) + Vector3(-0.10, 0.10 * s, 0.0) * w
		"alrededor":
			var g := gestos.cabeza().y
			p.spine = (p.spine as Vector3) + Vector3(0.0, 0.22 * g, 0.0); p.neck = (p.neck as Vector3) + Vector3(0.0, 0.25 * g, 0.0)

var idle_bounce := 0.0
var quieta := false

## Sacudirse la ropa (Suciedad): pecho con las dos manos, un brazo con la otra mano, el otro brazo y,
## doblando el tronco, los muslos. Las manos van de verdad a la prenda (IK) y barren hacia abajo.
var sacude := -1.0                     # 0..1 dentro de la animación (-1: no)
var sacude_punto := Vector3.INF        # dónde está la mano que barre (para el polvo)
const SACUDE_PALMADAS := 12            # 2 + 2 pecho · 2 + 2 brazos · 4 muslos

func _sacude_w() -> float:
	return _smooth(sacude / 0.07) * (1.0 - _smooth((sacude - 0.93) / 0.07))

## Qué mano barre y cuánto: cada zona son dos pasadas; la mano sube con calma, barre y vuelve a su sitio.
func _sacude_mano(side: String, n: float) -> float:
	if n >= 8.0:
		return _smooth((n - 8.0) / 0.6) * (1.0 - _smooth((n - 11.4) / 0.6))
	var zona := int(n / 2.0)                           # 0 pecho con la derecha · 1 pecho con la izquierda · 2 brazo izq. · 3 brazo der.
	if (side == "r") != (zona % 2 == 0):
		return 0.0
	var m := fposmod(n, 2.0)
	return _smooth(m / 0.6) * (1.0 - _smooth((m - 1.4) / 0.6))

func _sacude_pose(p: Dictionary) -> void:
	var w := _sacude_w()
	var n := sacude * SACUDE_PALMADAS
	var abajo := _smooth((n - 7.5) / 1.3) * (1.0 - _smooth((n - 11.0) / 1.0))
	var lado := (_sacude_mano("r", n) - _sacude_mano("l", n)) * (1.0 - abajo)      # el tronco acompaña un poco a la mano que barre
	_apply(p, {"spine": Vector3(-0.04 - 0.5 * abajo, 0.10 * lado, 0), "neck": Vector3(-0.34 + 0.12 * abajo, 0.10 * lado, 0),
		"hip_l": Vector3(0.05 + 0.34 * abajo, 0, -0.05), "hip_r": Vector3(0.05 + 0.34 * abajo, 0, 0.05),
		"knee_l": Vector3(-0.10 - 0.32 * abajo, 0, 0), "knee_r": Vector3(-0.10 - 0.32 * abajo, 0, 0)}, w)
	# brazo que recibe: antebrazo por delante del vientre
	if n >= 4.0 and n < 8.0:
		var da := "l" if n < 6.0 else "r"
		var m := fposmod(n, 2.0)
		var k := w * _smooth(m / 0.5) * (1.0 - _smooth((m - 1.55) / 0.45))
		_apply(p, {"shoulder_" + da: Vector3(0.22, 0.75 if da == "r" else -0.75, 0), "elbow_" + da: Vector3(1.45, 0, 0)}, k)

func _sacude_manos() -> void:
	var w := _sacude_w()
	var n := sacude * SACUDE_PALMADAS
	var u := fposmod(n, 1.0)
	var barre := _smooth(u / 0.62)                       # baja barriendo y vuelve separada de la tela
	var sep := 0.07 * sin(clampf((u - 0.62) / 0.38, 0.0, 1.0) * PI)
	if u > 0.62:
		barre = 1.0 - _smooth((u - 0.62) / 0.38)
	var sp: Node3D = joints.spine
	var fr := -sp.global_basis.z.normalized()
	var de := sp.global_basis.x.normalized()
	var ab := -sp.global_basis.y.normalized()
	for side in ["l", "r"]:
		var x := -1.0 if side == "l" else 1.0
		var k := w * _sacude_mano(side, n)
		if k <= 0.001:
			continue
		var pt: Vector3                                   # muñeca
		var dedos: Vector3
		var palma := -fr
		var codo: Vector3 = (Vector3.DOWN + de * 0.45 * x - fr * 0.25).normalized()      # codo bajo, junto al cuerpo
		if n < 4.0:                                        # pecho: del hombro contrario hacia abajo
			pt = sp.global_transform * Vector3(lerpf(0.0, 0.07, barre) * x, lerpf(0.27, 0.06, barre), 0.0) + fr * (0.20 + sep)
			dedos = (-de * x * 0.85 + ab * lerpf(-0.55, 0.15, barre)).normalized()
		elif n < 8.0:                                      # brazos: de la manga a la muñeca
			var da := "l" if side == "r" else "r"
			var a: Vector3 = (joints["shoulder_" + da] as Node3D).global_position
			var b: Vector3 = (joints["elbow_" + da] as Node3D).global_position
			var c := limb_end("h" + da)
			var q := a.lerp(b, lerpf(0.80, 1.0, minf(barre * 2.5, 1.0))).lerp(c, maxf(barre * 2.5 - 1.0, 0.0) / 1.5 * 0.7)
			var nn := (fr + Vector3.UP * 0.5).normalized()
			pt = q + nn * (0.075 + sep) + de * 0.10 * x
			dedos = (-de * x + ab * 0.15).normalized()
			palma = -nn
		else:                                              # muslos, las dos a la vez
			var h: Vector3 = (joints["hip_" + side] as Node3D).global_position
			var r: Vector3 = (joints["knee_" + side] as Node3D).global_position
			var eje := (r - h).normalized()
			var nn := (fr + Vector3.UP * 0.3).slide(eje).normalized()
			pt = h.lerp(r, lerpf(0.10, 0.55, barre)) + nn * (0.115 + sep) + de * 0.035 * x
			dedos = (eje - de * x * 0.12).normalized()
			palma = -nn
			codo = (-fr * 0.6 + de * 0.7 * x + Vector3.UP * 0.1).normalized()
		_limb_ik("h" + side, pt, k)
		if human:
			human.hand_goals[side] = [pt, codo, dedos, palma, k, k]
		if k > 0.6:
			sacude_punto = pt + dedos * 0.08

## Origen de los ciclos: "ual" (Quaternius, hechos para juego) o "cmu" (tomas en bruto). En los dos
## el juego añade su capa atlética (el esprint de la librería bracea poco: ~34°).
var loco_style := "cmu"
const UAL_BOB := 0.55          # el trote de la librería sube y baja mucho (24 cm): se suaviza

func _load_locomotion() -> void:
	if not FileAccess.file_exists(LOCOMOTION):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(LOCOMOTION))
	if typeof(data) != TYPE_DICTIONARY:
		return
	for name in ["walk", "run", "sprint"]:
		if not data.has(name):
			if name == "sprint":
				break                             # el esprint capturado es opcional
			return
		var qs := []
		var bob := PackedFloat32Array()
		for f in data[name].frames:
			var d := {}
			for k in (f.j as Dictionary).keys():
				var q: Array = f.j[k]
				d[String(k)] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
			qs.append(d)
			bob.append(float(f.bob))
		loco[name] = {"q": qs, "bob": bob, "speed": float(data[name].speed)}
	loco_style = String(data.get("style", "cmu"))

## Pasos por segundo de un corredor real según la velocidad (m/s): andando ~1,8, trotando ~2,8 y
## esprintando ~4,3. La longitud del paso sale de aquí (velocidad / cadencia), así las piernas no
## pedalean deprisa con pasos cortos.
const CADENCE := [[0.0, 1.5], [1.26, 1.8], [2.4, 2.45], [3.65, 2.82], [5.2, 3.35], [8.0, 4.3], [12.0, 4.8]]

static func cadence(spd: float) -> float:
	for i in range(1, CADENCE.size()):
		if spd <= CADENCE[i][0]:
			var a: Array = CADENCE[i - 1]
			var b: Array = CADENCE[i]
			return lerpf(a[1], b[1], (spd - a[0]) / (b[0] - a[0]))
	return CADENCE[-1][1]

## Pose de un ciclo de locomoción en la fase `cyc` (0..1 desde el apoyo del pie izquierdo).
func _loco_at(name: String, cyc: float, joint: String) -> Quaternion:
	var qs: Array = loco[name].q
	var n := qs.size()
	var f := fposmod(cyc, 1.0) * n
	var i := int(f) % n
	var j := (i + 1) % n
	return (qs[i][joint] as Quaternion).slerp(qs[j][joint], f - floorf(f))

## Pie que está en el suelo en este punto de la carrera: el que tiene el muslo pasando de delante a
## atrás con la rodilla casi estirada.
func pie_de_apoyo() -> int:
	return 1 if (pose.knee_r as Vector3).x > (pose.knee_l as Vector3).x else -1

## Al caer sobre una pierna la carrera sigue por donde toca: la fase se pone en el momento en que ese
## mismo pie está apoyado delante (si no, la zancada siguiente saldría con el pie cambiado).
var _fase_cae := -1
func _fase_tras_zancada() -> void:
	var c: Dictionary = player.zancada.cae
	if c.has("paso"):
		if not _dry and not c.has("fase"):
			c["fase"] = true
			_fase_en("l" if int(c.p) > 0 else "r", 0.17)      # la segunda pisada es la de la otra pierna
		return
	if c.t > 0.05 or _dry or _fase_cae == player.zancada.cadena * 2 + int(c.p) or not loco.has("run"):
		return
	_fase_cae = player.zancada.cadena * 2 + int(c.p)
	_fase_en("r" if int(c.p) > 0 else "l")

func _fase_en(s: String, antes := 0.12) -> void:
	if not loco.has("run"): return
	var mejor := INF
	var cual := 0.0
	for i in 32:
		var cy := float(i) / 32.0
		var h := MocapClip.canonical_euler(Basis(_loco_at("run", cy, "hip_" + s)).get_euler()).x
		var h2 := MocapClip.canonical_euler(Basis(_loco_at("run", cy + 0.03, "hip_" + s)).get_euler()).x
		var k := MocapClip.canonical_euler(Basis(_loco_at("run", cy, "knee_" + s)).get_euler()).x
		var e := absf(h - 0.1) + 0.6 * absf(k + 0.35) + (1.0 if h2 > h else 0.0)
		if e < mejor:
			mejor = e
			cual = cy
	# a los 0,2 s (cuando la carrera ya manda) estará en ese punto
	phase = cual * TAU - PI * cadence(maxf(player.speed(), 3.0)) * antes

func _cadencia(spd: float) -> float:
	return cadence(spd) * (1.0 - ZANC_GR_LENTA * _smooth(_zanc_gr * 1.6))

## La carrera entra justo donde la dejan la salida o el giro: el pie `s` pisó hace `hace` segundos, y en la zancada capturada también.
func _fase_pisa(s: String, hace: float) -> void:
	if not loco.has("run"): return
	if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
	var z := (0.0 if s == "l" else 0.5) + hace * 0.5 * _cadencia(maxf(player.speed(), 3.0))
	phase = _fase_izq + TAU * (z - ESPRINT_IZQ)

func _loco_bob(name: String, cyc: float) -> float:
	var b: PackedFloat32Array = loco[name].bob
	var n := b.size()
	var f := fposmod(cyc, 1.0) * n
	var i := int(f) % n
	return lerpf(b[i], b[(i + 1) % n], f - floorf(f))

## Zancada con la que se entra y se sale de un obstáculo: la pierna que queda atrás empuja con la rodilla doblada, no como un
## palo, y los pies van a los lados, no uno delante del otro.
func _zancada_salida(p: Dictionary, w: float) -> void:
	if w <= 0.0: return
	var abre := _smooth((absf((p.hip_l as Vector3).x - (p.hip_r as Vector3).x) - 0.35) / 0.5) * w
	for sd in [["l", -1.0], ["r", 1.0]]:
		var h: Vector3 = p["hip_" + String(sd[0])]
		var k: Vector3 = p["knee_" + String(sd[0])]
		var atras := _smooth((-h.x - 0.05) / 0.4) * abre
		p["hip_" + String(sd[0])] = Vector3(h.x + 0.10 * atras, h.y, h.z + float(sd[1]) * 0.09 * abre)
		p["knee_" + String(sd[0])] = Vector3(minf(k.x, lerpf(k.x, -0.62, atras)), k.y, k.z)

func _run_pose(p: Dictionary, spd: float, dt: float) -> void:
	if loco.has("walk") and loco.has("run"):
		_mocap_run_pose(p, spd, dt)
		return
	_procedural_run_pose(p, spd, dt)

## Carrera de captura real: andar ↔ correr ↔ esprintar mezclados por velocidad. Por encima de la
## carrera capturada (~3,6 m/s) entra el esprint real (Mixamo "Sprint", ~6,2 m/s: rodillas altas,
## braceo fuerte, tronco adelantado); sin él se acentúa la carrera hacia un esprint.
var last_sprint_mix := 0.0    # peso del esprint capturado en la pose de carrera (pruebas)
var _fase_izq := -1.0
## Fase de la captura en la que la pierna izquierda está más adelantada.
func _busca_fase_izq() -> float:
	var mejor := -9.0
	var f := 0.0
	for i in 48:
		var e := MocapClip.canonical_euler(Basis(_loco_at("run", i / 48.0, "hip_l")).get_euler()).x
		if e > mejor: mejor = e; f = TAU * i / 48.0
	return f

func _mocap_run_pose(p: Dictionary, spd: float, dt: float) -> void:
	var prev_half := floori(phase / PI)
	_zanc_gr = move_toward(_zanc_gr, ZANC_SIEMPRE * smoothstep(CORRE_DESDE, CORRE_DESDE + 1.0, spd), dt * 1.1)
	phase += PI * _cadencia(spd) * dt
	if human.escalera and human.escalera.w > 0.3 and player.escalera.act:      # bajando escaleras el paso lo marcan los peldaños
		if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
		phase = lerp_angle(phase, PI * (human.escalera.fase + 0.15) + _fase_izq, human.escalera.w)
	elif human.subida and human.subida.w > 0.1 and player.subida.act:
		if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
		phase = lerp_angle(phase, PI * (human.subida.fase + 0.15) + _fase_izq, human.subida.w)
	elif human.muro and human.muro.w > 0.1:
		if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
		phase = lerp_angle(phase, PI * (human.muro.fase + 0.15) + _fase_izq, human.muro.w)
	if floori(phase / PI) != prev_half:
		footstep.emit(clampf(spd / 9.0, 0.2, 1.0))
	var ws: float = loco.walk.speed
	var rs: float = loco.run.speed
	var t := clampf((spd - ws) / (rs - ws), 0.0, 1.0)
	var st := 0.0                                     # cuánto esprint capturado entra
	if spd > rs:
		if loco.has("sprint"):
			st = clampf((spd - rs) / (float(loco.sprint.speed) - rs), 0.0, 1.0)
		else:
			t = 1.0 + 0.32 * clampf((spd - rs) / (8.0 - rs), 0.0, 1.0)
	last_sprint_mix = st
	var cyc := fposmod(phase, TAU) / TAU
	for k in (loco.run.q[0] as Dictionary).keys():
		if not p.has(k):
			continue
		var q := _loco_at("walk", cyc, k).slerp(_loco_at("run", cyc, k), t)
		if st > 0.0:
			q = q.slerp(_loco_at("sprint", cyc, k), st)
		p[k] = MocapClip.canonical_euler(Basis(q).get_euler())
	# Andando muy despacio, menos amplitud (pasitos)
	if spd < ws:
		var k0 := clampf(spd / ws, 0.0, 1.0)
		for k in ["hip_l", "hip_r", "knee_l", "knee_r", "shoulder_l", "shoulder_r"]:
			p[k] = (p[k] as Vector3) * lerpf(0.55, 1.0, k0)
	run_bob = lerpf(_loco_bob("walk", cyc), _loco_bob("run", cyc), clampf(t, 0.0, 1.25))
	if st > 0.0:
		run_bob = lerpf(run_bob, _loco_bob("sprint", cyc), st)
	if loco_style == "ual":
		run_bob *= UAL_BOB
	_athletic_run(p, spd)
	_human_legs_run(p, spd)

## Piernas humanas al andar y correr: la rodilla nunca se bloquea (≥ 12° andando, ≥ 20° corriendo)
## y a mitad de apoyo, con el pie bajo el cuerpo, se flexiona más para amortiguar el peso (~40°
## corriendo), como un corredor de verdad. La cadera acompaña (pie bajo el cuerpo, no adelantado).
func _human_legs_run(p: Dictionary, spd: float) -> void:
	var amt := clampf((spd - 1.2) / 5.0, 0.0, 1.0)
	var kmin := lerpf(0.21, 0.36, amt)
	for sd in ["l", "r"]:
		var hk: String = "hip_" + sd
		var kk: String = "knee_" + sd
		var hv: Vector3 = p[hk]
		var kv: Vector3 = p[kk]
		# Apoyo: muslo cerca de la vertical y rodilla aún poco doblada (no es el balanceo)
		var stance := exp(-pow((hv.x - 0.08) / 0.32, 2.0)) * clampf((kv.x + 1.1) / 0.6, 0.0, 1.0)
		var kx := minf(kv.x, -kmin) - lerpf(0.12, 0.38, amt) * stance
		p[kk] = Vector3(kx, kv.y, kv.z)
		p[hk] = Vector3(hv.x + 0.4 * (kv.x - kx), hv.y, hv.z)

## Capa atlética sobre la captura (la toma de carrera es un trote suave con los brazos casi
## quietos): braceo amplio contrario a las piernas con los codos a ~90°, giro de hombros contra la
## cadera en cada zancada (la cabeza compensa y mira al frente) y, al esprintar, rodillas más
## altas. Todo sale de la fase de las piernas de la propia captura: siempre sincronizado.
var last_arm_swing := 0.0     # amplitud del braceo (pruebas)
## Tronco según los metros de esprint: salida muy inclinada (55°) y sigue echado hacia delante toda la carrera.
const TRONCO_FASES := [[0.0, 55.0], [10.0, 51.0], [20.0, 48.0], [30.0, 45.0]]
const TRONCO_BASE := 0.14
const CORRE_BAJO := 0.072     # la cadera va algo más baja que de pie: si no, los pies no llegan al suelo
const TRONCO_GIRO := 0.35     # lo que queda del giro de hombros y cadera de la captura: el tronco no se tuerce
var _sale_bajo := 0.0         # lo que aún le queda por subir al salir de un derrape
var _tronco_m := 0.0          # metros corridos en este esprint
var _tronco_w := 0.0
var _tronco_baja := 0.0
var _tronco_libre := 1.0      # con una pared cerca delante no se echa encima
static func tronco_en(m: float) -> float:
	for i in range(1, TRONCO_FASES.size()):
		if m <= TRONCO_FASES[i][0]:
			var a: Array = TRONCO_FASES[i - 1]
			var b: Array = TRONCO_FASES[i]
			return deg_to_rad(lerpf(a[1], b[1], (m - a[0]) / (b[0] - a[0])))
	return deg_to_rad(TRONCO_FASES[-1][1])

func _tronco(p: Dictionary, spd: float, w: float) -> void:
	var dt := get_process_delta_time()
	_tronco_m = 0.0 if spd < 2.5 else _tronco_m + spd * dt
	var libre := 1.0
	var de := player.global_position + Vector3.UP * 1.25
	var pq := PhysicsRayQueryParameters3D.create(de, de - global_basis.orthonormalized().z * 2.6, 1, [player.get_rid()])
	var da := player.get_world_3d().direct_space_state.intersect_ray(pq)
	if not da.is_empty():
		libre = clampf((de.distance_to(da.position) - 1.0) / 1.4, 0.0, 1.0)
	if human and human.escalera: libre *= 1.0 - human.escalera.w
	if human and human.muro: libre *= 1.0 - human.muro.w
	if human and human.subida: libre *= 1.0 - human.subida.w
	_tronco_libre = lerpf(_tronco_libre, libre, 1.0 - exp(-9.0 * dt))
	_tronco_w = w
	var fin: float = deg_to_rad(TRONCO_FASES[-1][1])
	var meta := lerpf(fin, tronco_en(_tronco_m), _tronco_libre * _smooth((spd - 3.0) / 2.0))
	meta -= TRONCO_BASE                      # el cuello ya va por delante de la cadera estando de pie
	# Una tabla: se inclina el cuerpo entero desde la cadera, la espalda recta; las piernas empujan más atrás
	var pv: Vector3 = p.pelvis
	var sv: Vector3 = p.spine
	var nv: Vector3 = p.neck
	var curva := 0.05
	var dl := (-(meta - curva) - pv.x) * w
	p.pelvis = Vector3(pv.x + dl, pv.y * lerpf(1.0, TRONCO_GIRO, w), pv.z)
	p.spine = Vector3(lerpf(sv.x, -curva, w), sv.y * lerpf(1.0, TRONCO_GIRO, w), sv.z * lerpf(1.0, 0.5, w))
	# al salir, la barbilla recogida: la cabeza sigue la línea de la espalda y se levanta con el tronco
	p.neck = Vector3(lerpf(nv.x, meta * lerpf(0.12, 0.62, smoothstep(5.0, 24.0, _tronco_m)), w), nv.y * lerpf(1.0, TRONCO_GIRO, w), nv.z)
	var sigue := 0.62 if dl < 0.0 else 1.0
	for h in ["hip_l", "hip_r"]:
		p[h] = (p[h] as Vector3) - Vector3(dl * sigue, 0, 0)
	_tronco_baja = COM_HEIGHT * (1.0 - cos(minf(dl, 0.0) * (1.0 - sigue))) + CORRE_BAJO * w * clampf((spd - 3.0) / 3.0, 0.0, 1.0)

const GIRO_BRAZO := 0.22      # el brazo rota hacia fuera lo justo: el antebrazo va recto adelante, no hacia el esternón
## RODILLA ARRIBA: la pierna que avanza se recoge (talón al glúteo) y sube la rodilla hasta la altura de la cadera; en cuanto
## empieza a bajar se suelta y se estira para pisar. La que empuja no se toca.
const SUBE_MUSLO := 0.62
## Las primeras zancadas al salir de un derrape: menos pasos y más largos, con la rodilla más arriba (1 al salir).
## Y corriendo a cualquier velocidad se corre igual, con la zancada del esprint: despacio solo mide menos
const ZANC_SIEMPRE := 0.55
const CORRE_DESDE := 2.2       # m/s: por debajo se anda
var _zanc_gr := 0.0
var _brazo_suave := 0.0        # s: tras un recorte los brazos siguen desde donde los dejó, sin latigazo
const ZANC_GR_LENTA := 0.20
const ZANC_GR_MUSLO := 0.34
const RECOGE := 0.85
const RODILLA_VIVA := 0.44                          # rad (25°): lo mínimo que va doblada la rodilla corriendo
var _rod := {"l": [0.0, 0.0], "r": [0.0, 0.0]}      # [cadera del paso anterior, cuánto va recogida]
func _rodillas(p: Dictionary, w: float) -> void:
	var dt := maxf(get_process_delta_time(), 0.001)
	for sd: String in ["l", "r"]:
		var h: Vector3 = p["hip_" + sd]
		var k: Vector3 = p["knee_" + sd]
		var v := (h.x - float(_rod[sd][0])) / dt
		_rod[sd][0] = h.x
		var meta := smoothstep(0.3, 3.0, v) * smoothstep(-0.35, 0.25, h.x) if absf(v) < 40.0 else 0.0
		_rod[sd][1] = lerpf(_rod[sd][1], meta, 1.0 - exp(-(22.0 if meta > float(_rod[sd][1]) else 13.0) * dt))
		var f := float(_rod[sd][1]) * w
		p["hip_" + sd] = Vector3(minf(h.x + (SUBE_MUSLO + ZANC_GR_MUSLO * _zanc_gr) * f, maxf(h.x, 1.62 + 0.12 * _zanc_gr)), h.y, h.z)
		p["knee_" + sd] = Vector3(maxf(k.x - RECOGE * f, minf(k.x, -2.3)), k.y, k.z)
		p["knee_" + sd].x = minf(p["knee_" + sd].x, -RODILLA_VIVA * w)      # nunca bloqueada

func _athletic_run(p: Dictionary, spd: float) -> void:
	var amt := clampf((spd - 1.8) / 6.2, 0.0, 1.0)          # 0 andando · 1 esprint
	if amt <= 0.0:
		_tronco_m = 0.0; _tronco_w = 0.0; _tronco_baja = 0.0
		return
	var hl: Vector3 = p.hip_l
	var hr: Vector3 = p.hip_r
	var hd := clampf((hl.x - hr.x) / 1.1, -1.0, 1.0)        # +1 = pierna izquierda delante
	# Brazos: el contrario a la pierna que va delante; adelante más que atrás (como un velocista)
	# Brazo que va atrás: llega bien atrás (codo por detrás de la espalda) y se abre hacia fuera en
	# horizontal; el que va delante sube hasta la altura del pecho
	var g := lerpf(0.65, 1.2, amt)
	# Braceo de corredor: codo a unos 90° todo el recorrido, el impulso es hacia atrás (el codo pasa la línea del tronco)
	# y delante vuelve por inercia, menos; paralelo al costado, sin cruzar las manos ni abrir los codos
	var arm_l := -hd * g
	var arm_r := hd * g
	# Los primeros metros de la salida y de cada cambio de dirección: brazadas muy grandes, de la cara a detrás de la espalda
	var ex := (1.0 - smoothstep(7.0, 20.0, _tronco_m)) * _smooth((spd - 3.0) / 1.5) if player.state == PlayerController.State.GROUND else 0.0
	arm_l = clampf(arm_l * (0.62 if arm_l > 0.0 else 0.78) * (1.0 + 0.75 * ex), lerpf(-0.86, -1.32, ex), lerpf(0.6, 1.12, ex)) + 0.02
	arm_r = clampf(arm_r * (0.62 if arm_r > 0.0 else 0.78) * (1.0 + 0.75 * ex), lerpf(-0.86, -1.32, ex), lerpf(0.6, 1.12, ex)) + 0.02
	var w := _smooth(amt * 2.5)
	# A velocidad de crucero el codo no va clavado: se abre al pasar por la cadera y se cierra al subir la mano (medido: 09_01, 141_01, 143_03)
	var vive := 1.0 - 0.6 * ex
	for sd in [["l", arm_l, -1.0], ["r", arm_r, 1.0]]:
		var sk: String = "shoulder_" + String(sd[0])
		var ek: String = "elbow_" + String(sd[0])
		var sv: Vector3 = p[sk]
		var a: float = sd[1]
		var back := maxf(-a, 0.0)
		p[sk] = Vector3(lerpf(sv.x, a, w), lerpf(sv.y, -float(sd[2]) * GIRO_BRAZO, w), lerpf(sv.z, float(sd[2]) * (0.22 + 0.08 * back), w))      # separados del torso
		# Codo ~90° delante; atrás se abre (el antebrazo sale hacia atrás, no queda pegado)
		var ev: Vector3 = p[ek]
		p[ek] = Vector3(lerpf(ev.x, lerpf(1.55, 1.74, amt) + (0.16 + 0.50 * vive) * maxf(a, 0.0) - 0.06 * back - 0.34 * vive * exp(-pow((a + 0.12) / 0.3, 2.0)), w), ev.y, ev.z)
	last_arm_swing = absf(arm_l - arm_r)
	p.spine.y *= lerpf(1.0, 0.45, vive * w)                 # (el clip giraba los hombros el doble que una persona)
	# Hombros contra cadera
	p.spine = (p.spine as Vector3) + Vector3(0, 0.15 * amt * hd, 0)
	p.pelvis = (p.pelvis as Vector3) + Vector3(0, -0.12 * amt * hd, 0)
	p.neck = (p.neck as Vector3) + Vector3(0, -0.15 * amt * hd, 0)
	if human: human.zancada = w
	# Piernas algo separadas; la de atrás dobla más la rodilla y la de delante se estira al ir a pisar
	for sd3 in [["l", -1.0], ["r", 1.0]]:
		var hz: Vector3 = p["hip_" + String(sd3[0])]
		var kz: Vector3 = p["knee_" + String(sd3[0])]
		var atras := _smooth((-hz.x - 0.02) / 0.40) * w
		var ante := _smooth((hz.x - 0.30) / 0.45) * w
		p["hip_" + String(sd3[0])] = Vector3(hz.x + 0.06 * ante, hz.y, hz.z + float(sd3[1]) * 0.125 * w)
		p["knee_" + String(sd3[0])] = Vector3(minf(maxf(kz.x - 0.80 * atras, -2.3), -1.15 * ante), kz.y, kz.z)
	# Esprint: la rodilla que avanza sube más y el talón se recoge más en el balanceo
	var sp := clampf((spd - 5.0) / 3.0, 0.0, 1.0)
	if sp > 0.0:
		for sd2 in ["l", "r"]:
			var hk: String = "hip_" + sd2
			var kk: String = "knee_" + sd2
			var hv: Vector3 = p[hk]
			var kv: Vector3 = p[kk]
			if hv.x > 0.2:
				p[hk] = Vector3(hv.x * (1.0 + 0.22 * sp), hv.y, hv.z)
			if kv.x < -0.9:
				p[kk] = Vector3(maxf(kv.x * (1.0 + 0.2 * sp), -2.3), kv.y, kv.z)
	_rodillas(p, w)
	_tronco(p, spd, w)
	_contoneo(p, hd, w * lerpf(0.6, 1.0, amt) * lerpf(0.45, 1.0, _tronco_libre), ex)

## El tronco corre con los brazos: los hombros giran hacia el lado de la pierna que va delante, la cadera al contrario, el cuerpo se
## vence hacia el pie que va a pisar y la cabeza acompaña un poco. Las manos siguen yendo rectas adelante, no se cruzan.
const GIRO_HOMBROS := 0.38    # ±22° respecto al frente
const GIRO_CADERA := 0.13
const VENCE := 0.115          # inclinación a los lados
const GIRO_CABEZA := 0.10
## En la arrancada y en cada cambio de dirección (ex) el balanceo es muy exagerado: se tira de hombros a un lado y a otro.
func _contoneo(p: Dictionary, hd: float, w: float, ex: float) -> void:
	var s := sin(hd * PI * 0.5)                          # llega a cada lado frenando, sin golpe
	var gh := GIRO_HOMBROS * (1.0 + 0.75 * ex)
	var gc := GIRO_CADERA * (1.0 + 0.6 * ex)
	var ve := VENCE * (1.0 + 1.35 * ex)
	var gb := GIRO_CABEZA * (1.0 + 1.2 * ex)
	var cad := lerpf(p.pelvis.y, -gc * s, w)
	var esp := lerpf(p.spine.y, (gh + gc) * s, w)
	p.pelvis = Vector3(p.pelvis.x, cad, p.pelvis.z - 0.03 * (1.0 + ex) * s * w)
	p.spine = Vector3(p.spine.x, esp, p.spine.z + ve * s * w)
	p.neck = Vector3(p.neck.x, lerpf(p.neck.y, (gb - gh) * s, w), p.neck.z - ve * 0.5 * s * w)
	for sd in ["l", "r"]:
		var h: Vector3 = p["shoulder_" + sd]
		p["shoulder_" + sd] = Vector3(h.x, h.y - 0.7 * gh * s * w, h.z)

func _procedural_run_pose(p: Dictionary, spd: float, dt: float) -> void:
	var step_len := 0.55 + 0.085 * spd
	var prev_half := floori(phase / PI)
	phase += TAU * spd / (2.0 * step_len) * dt
	if floori(phase / PI) != prev_half:
		footstep.emit(clampf(spd / 9.0, 0.2, 1.0))
	var amt := clampf(spd / 9.0, 0.0, 1.0)
	var amp := 0.35 + 0.65 * amt
	var s := sin(phase)
	p.hip_l.x = s * amp + 0.15 * amt
	p.hip_r.x = -s * amp + 0.15 * amt
	# Rodilla: casi recta en el apoyo (pequeña flexión al recibir el peso) y muy doblada en el
	# balanceo, justo después de despegar el pie (el talón sube hacia el glúteo al correr rápido)
	var swing_l := pow(maxf(0.0, cos(phase + 0.35)), 1.3)
	var swing_r := pow(maxf(0.0, cos(phase + 0.35 + PI)), 1.3)
	p.knee_l.x = -(0.2 + (0.55 + 1.35 * amt) * swing_l + 0.22 * amt * maxf(0.0, -cos(phase)))
	p.knee_r.x = -(0.2 + (0.55 + 1.35 * amt) * swing_r + 0.22 * amt * maxf(0.0, cos(phase)))
	p.shoulder_l.x = -s * (0.4 + 0.7 * amt)
	p.shoulder_r.x = s * (0.4 + 0.7 * amt)
	p.shoulder_l.z = -0.12; p.shoulder_r.z = 0.12
	p.elbow_l.x = 0.6 + 0.9 * amt; p.elbow_r.x = 0.6 + 0.9 * amt
	p.spine.x = -0.06 - 0.3 * amt
	# Cadera y hombros giran en sentidos opuestos en cada zancada; la cabeza compensa y mira al frente
	p.pelvis.y = -s * 0.16 * amt
	p.spine.y = s * 0.26 * amt
	p.pelvis.z = 0.04 * cos(phase) * amt
	p.neck.y = -s * 0.12 * amt
	p.neck.x = 0.15 * amt

func _tuck_pose(p: Dictionary, amount: float) -> void:
	p.spine.x = -0.7 * amount
	p.neck.x = -0.35 * amount
	p.hip_l.x = 2.45 * amount; p.hip_r.x = 2.35 * amount
	p.knee_l.x = -2.55 * amount; p.knee_r.x = -2.5 * amount
	p.hip_l.z = -0.12 * amount; p.hip_r.z = 0.12 * amount
	p.shoulder_l.x = 1.3 * amount; p.shoulder_r.x = 1.3 * amount
	p.shoulder_l.z = -0.25 * amount; p.shoulder_r.z = 0.25 * amount
	p.elbow_l.x = 1.7 * amount; p.elbow_r.x = 1.7 * amount

func _air_pose(p: Dictionary) -> void:
	_air_pose_base(p)
	_cierra_en_paso(p)
	if not player.tricks.active:
		_cat_prep(p)
		_busca_barra(p)
		_planea(p)
	_caida_pose(p)

## CAÍDA LIBRE (ver caida_libre.gd): de pecho, arqueado, brazos y piernas abiertos y vivos por el aire que le pega.
func _caida_pose(p: Dictionary) -> void:
	var c: RefCounted = player.caida_l
	var w := _smooth(c.wp)
	if w <= 0.0: return
	var t := Time.get_ticks_msec() * 0.001
	var a := sin(t * 9.0) * 0.045 + sin(t * 5.3 + 1.0) * 0.05      # el aire sacude brazos y piernas, cada uno a su aire
	var b := sin(t * 7.7 + 2.0) * 0.045 + sin(t * 4.1) * 0.05
	var fr: float = c.freno
	var ca: float = c.cabeza
	var la: float = c.lado
	# EN PICADO (la postura de siempre al caer): el cuerpo lanzado de cabeza, pecho abierto y la mirada al frente, los
	# brazos barridos hacia atrás a los lados del cuerpo y las piernas algo abiertas con las rodillas dobladas, pies arriba.
	var q := {
		"spine": Vector3(0.26 - 0.14 * ca + 0.1 * fr, 0.10 * la, -0.16 * la), "neck": Vector3(0.62 - 0.3 * ca, -0.25 * la, 0),
		"pelvis": Vector3(0.0, 0.0, 0.0),
		"shoulder_l": Vector3(-0.55 + a, 0, -0.04 + b * 0.5), "shoulder_r": Vector3(-0.55 + b, 0, 0.04 + a * 0.5),
		"elbow_l": Vector3(0.20 + b, 0, 0), "elbow_r": Vector3(0.20 + a, 0, 0),
		"hip_l": Vector3(-0.20 + a, 0, -0.24), "hip_r": Vector3(-0.20 + b, 0, 0.24),
		"knee_l": Vector3(-1.05 + b * 1.4, 0, 0), "knee_r": Vector3(-0.90 + a * 1.4, 0, 0),
		"ankle_l": Vector3(-0.5, 0, 0), "ankle_r": Vector3(-0.5, 0, 0)}
	# hacia un lado: el brazo de ese lado se recoge y baja, el otro se abre y sube; las piernas acompañan
	if la != 0.0:
		var d := "r" if la > 0.0 else "l"
		var o := "l" if la > 0.0 else "r"
		var s := 1.0 if la > 0.0 else -1.0
		var k := absf(la)
		q["shoulder_" + d] = (q["shoulder_" + d] as Vector3) + Vector3(-0.45 * k, 0, -0.55 * s * k)
		q["elbow_" + d] = (q["elbow_" + d] as Vector3) + Vector3(0.35 * k, 0, 0)
		q["shoulder_" + o] = (q["shoulder_" + o] as Vector3) + Vector3(0.3 * k, 0, -0.18 * s * k)
		q["elbow_" + o] = (q["elbow_" + o] as Vector3) + Vector3(-0.6 * k, 0, 0)
		q["hip_" + d] = (q["hip_" + d] as Vector3) + Vector3(-0.1 * k, 0, -0.2 * s * k)
		q["knee_" + o] = (q["knee_" + o] as Vector3) + Vector3(0.45 * k, 0, 0)
	# frenándose: se echa de pecho y se abre en cruz todo lo que da, manos y pies por delante contra el aire, bracea
	if fr > 0.0:
		var br := sin(t * 11.0) * 0.16 * fr
		for sd: String in ["l", "r"]:
			var s2 := -1.0 if sd == "l" else 1.0
			q["shoulder_" + sd] = (q["shoulder_" + sd] as Vector3).lerp(Vector3(1.05 + br * s2, 0, 1.25 * s2), fr)
			q["elbow_" + sd] = (q["elbow_" + sd] as Vector3).lerp(Vector3(0.45 - br * s2, 0, 0), fr)
			q["hip_" + sd] = (q["hip_" + sd] as Vector3).lerp(Vector3(0.75 - br * s2, 0, 0.62 * s2), fr)
			q["knee_" + sd] = (q["knee_" + sd] as Vector3).lerp(Vector3(-1.0 + br * s2, 0, 0), fr)
	# de cabeza: flecha, brazos pegados atrás y piernas largas
	if ca > 0.0:
		for sd: String in ["l", "r"]:
			var s3 := -1.0 if sd == "l" else 1.0
			q["shoulder_" + sd] = (q["shoulder_" + sd] as Vector3).lerp(Vector3(-0.35, 0, 0.32 * s3), ca)
			q["elbow_" + sd] = (q["elbow_" + sd] as Vector3).lerp(Vector3(0.15, 0, 0), ca)
			q["hip_" + sd] = (q["hip_" + sd] as Vector3).lerp(Vector3(-0.1, 0, 0.1 * s3), ca)
			q["knee_" + sd] = (q["knee_" + sd] as Vector3).lerp(Vector3(-0.12, 0, 0), ca)
	_apply(p, q, w)
	_recta = maxf(_recta, w * ca)
	_force_blend = maxf(_force_blend, 14.0)

func _caida_tilt(tilt: Basis) -> Basis:
	var c: RefCounted = player.caida_l
	var w := _smooth(c.w)
	if w <= 0.0: return tilt
	var t := Time.get_ticks_msec() * 0.001
	var ang := lerpf(lerpf(2.32, 1.10, c.freno), 2.80, c.cabeza) + sin(t * 2.3) * 0.04      # en picado: la cabeza unos 35° por debajo de los pies; de cabeza del todo, casi vertical
	var de_pecho := Basis(Vector3.UP, -0.3 * c.lado) * Basis(Vector3.RIGHT, -ang) * Basis(Vector3.UP, -0.5 * c.lado + sin(t * 1.7) * 0.05)
	return tilt.slerp(de_pecho, w)

## SANDALIAS ALADAS: pecho al frente, brazos abiertos algo atrás y piernas largas; al llegar al suelo se recoge para caer.
func _planea(p: Dictionary) -> void:
	var w := _smooth(player.poderes.abre) * _smooth((player.time_to_ground() - 0.12) / 0.25)
	if w <= 0.0: return
	var o := sin(Time.get_ticks_msec() * 0.0042) * 0.06      # el aire lo mece
	_apply(p, {"spine": Vector3(-0.42, 0, 0), "neck": Vector3(0.36, 0, 0), "hip_l": Vector3(-0.48 + o, 0, -0.12), "hip_r": Vector3(0.22 - o, 0, 0.10),
		"knee_l": Vector3(-0.35, 0, 0), "knee_r": Vector3(-1.15, 0, 0), "shoulder_l": Vector3(-0.30, 0, -1.42 + o), "shoulder_r": Vector3(-0.30, 0, 1.42 + o),
		"elbow_l": Vector3(0.22, 0, 0), "elbow_r": Vector3(0.22, 0, 0)}, w)

## VOLANDO HACIA UNA BARRA: la ve venir y lleva las manos a donde va a estar (antes las bajaba para caer y pegaban un tirón al agarrarla).
var _barra_w := 0.0
var _barra_t := 0.0
var _barra_p := Vector3.ZERO
func _busca_barra(p: Dictionary) -> void:
	var dt := get_process_delta_time()
	var si := false
	if player.tricks.air_time < 0.05:      # vuelo nuevo: no hereda el gesto a medias de una barra del salto anterior
		_barra_w = 0.0
		_barra_t = 0.0
	if player.air_kind != "dive" and player.tricks.air_time > 0.05 and player.velocity.y < 3.5:
		for k in 7:
			var t := 0.04 + 0.07 * k
			var c := player.global_position + player.velocity * t - Vector3.UP * (0.5 * player.t.gravity * t * t) + player.facing * 0.1
			var arr := player.sensor.ray(c + Vector3.UP * 2.7, c + Vector3.UP * 1.75)
			if arr.is_empty() or (arr.normal as Vector3).y < 0.7: continue
			var q: Vector3 = arr.position
			var ab := player.sensor.ray(Vector3(q.x, c.y + 1.5, q.z), q + Vector3.UP * 0.02)
			if ab.is_empty() or q.y - float(ab.position.y) > 0.14: continue
			_barra_p = q
			si = true
			break
	# una barra es fina y entre rayo y rayo se pierde: vale mientras siga delante
	_barra_t = 0.2 if si else _barra_t - dt
	si = _barra_t > 0.0 and player.air_kind != "dive" and (_barra_p - player.global_position).dot(player.facing) > -0.2
	_barra_w = move_toward(_barra_w, 1.0 if si else 0.0, dt / (0.2 if si else 0.15))
	if _barra_w <= 0.0: return
	var w := _smooth(_barra_w)
	var hom := player.global_position + Vector3.UP * 1.45
	var v := _barra_p - hom
	var x := clampf(atan2(maxf(v.dot(player.facing), 0.0), -v.y) - float(p.spine.x), 1.6, 3.1)
	for sd in ["l", "r"]:
		p["shoulder_" + sd] = (p["shoulder_" + sd] as Vector3).lerp(Vector3(x, 0.0, -0.1 if sd == "l" else 0.1), w)
		p["elbow_" + sd] = (p["elbow_" + sd] as Vector3).lerp(Vector3(0.22, 0.0, 0.0), w)
	p.neck.x = lerpf(p.neck.x, 0.32, w)

func _air_pose_base(p: Dictionary) -> void:
	var tr := player.tricks
	if tr.active:
		_trick_pose(p, tr)
		_cae_tras_mortal(p, tr)
		return
	_tras = 0.0
	if player.air_kind == "stride":
		var tq := player.time_to_ground()
		var av := clampf(tr.air_time / maxf(tr.air_time + tq, 0.05), 0.0, 1.0)
		var vf := sqrt(player.velocity.y * player.velocity.y + 2.0 * player.t.gravity * maxf(player.global_position.y - player._ground_y_at(player.global_position + player.horizontal_velocity() * tq + Vector3.UP * 0.5), 0.0))
		Unilateral.aire(self, p, av, vf >= 6.4)
		mocap_active = "zancada"
		_force_blend = 24.0
		last_phase = "zancada"
		return
	if player.air_kind == "precision":
		_precision_air(p, tr)
		if player.one_foot_q and player.rail_hop.is_empty():
			_prec_aire = false
			_prec_pies = 0.0
			Unilateral.busca(self, p)
		return
	if player.air_kind == "long":
		_long_jump_air(p, tr)
		return
	if player.air_kind == "vault":
		_vault_exit_air(p)
		if player.one_foot_q:
			Unilateral.busca(self, p)
		return
	if player.air_kind == "run" and run_jump_clip:
		_run_jump_mocap(p, tr)
		return
	var vy := player.velocity.y
	var rising := clampf(vy / 8.0, -1.0, 1.0)
	# Despegue sin truco: extensión explosiva y brazos arriba; después piernas preparadas.
	var imp := clampf(1.0 - tr.air_time / 0.14, 0.0, 1.0)
	p.hip_l.x = 0.7 + 0.3 * rising
	p.hip_r.x = 0.15
	p.knee_l.x = -1.1
	p.knee_r.x = -0.5 - 0.4 * maxf(0.0, -rising)
	p.shoulder_l.x = 0.6 + 1.0 * rising
	p.shoulder_r.x = -0.2 + 1.0 * rising
	p.shoulder_l.z = -0.7; p.shoulder_r.z = 0.7
	p.elbow_l.x = 0.5; p.elbow_r.x = 0.5
	p.spine.x = -0.15
	if imp > 0.0:
		_apply(p, {"hip_l": Vector3(-0.1, 0, 0), "hip_r": Vector3(0.2, 0, 0), "knee_l": Vector3(-0.1, 0, 0),
			"knee_r": Vector3(-0.3, 0, 0), "shoulder_l": Vector3(2.4, 0, -0.3), "shoulder_r": Vector3(2.4, 0, 0.3),
			"spine": Vector3(0.1, 0, 0)}, imp)
	var ttg := player.time_to_ground()
	if use_mixamo:
		if player.air_kind == "wall" and tr.takeoff_detail == "tictac":
			# Tras la patada: rodilla de fuera arriba, la que ha empujado se recoge detrás y los brazos equilibran a media altura
			var ab := _smooth(tr.air_time / 0.22)
			_apply(p, {"spine": Vector3(-0.22, 0, 0), "neck": Vector3(0.12, 0, 0), "hip_l": Vector3(1.05, 0, -0.08), "knee_l": Vector3(-1.25, 0, 0),
				"hip_r": Vector3(lerpf(-0.1, 0.65, ab), 0, 0.08), "knee_r": Vector3(-1.05, 0, 0),
				"shoulder_l": Vector3(0.55, 0, -0.55), "shoulder_r": Vector3(0.85, 0, 0.45), "elbow_l": Vector3(1.0, 0, 0), "elbow_r": Vector3(0.9, 0, 0)}, 1.0)
		elif player.air_kind == "wall" and wall_jump_clip:
			# Salto desde la pared capturado, según el avance del vuelo
			var pr := clampf(tr.air_time / maxf(tr.air_time + ttg, 0.05), 0.0, 1.0)
			_apply(p, wall_jump_clip.pose_at(pr * float(wall_jump_clip.frame_count() - 1)), 0.8)
		elif falling_clip and vy < -4.0 and ttg > 0.3:
			# Caída larga: brazos arriba y piernas que buscan el suelo (bucle capturado)
			var lf := fmod(tr.air_time * 30.0, float(falling_clip.frame_count() - 1))
			_apply(p, falling_clip.pose_at(lf), clampf((-vy - 4.0) / 5.0, 0.0, 0.8))
	_vuelo_vivo(p, tr, ttg)
	_pre_land(p)

## El giro ha terminado y aún queda caída: el cuerpo no se queda en la pose de recibir, cae vivo (brazos que equilibran, piernas
## que buscan) y se prepara para la recepción que toque según la altura. La decisión se toma al acabar el giro y ya no se deshace.
var _tras := 0.0
func _cae_tras_mortal(p: Dictionary, tr: TrickSystem) -> void:
	var ttg := player.time_to_ground()
	# el giro puede acabar justo antes del suelo: cayendo de alto también se encoge y abre los brazos, no llega de pie y tieso
	var llega := player.velocity.y < -7.0 and ttg < 0.42 and tr.upright_error() < 0.95
	if not llega and (not tr.all_settled() or not tr.has_rotation() or tr.upright_error() > 0.9):
		_tras = move_toward(_tras, 0.0, get_process_delta_time() / 0.10)
	elif _tras > 0.0 or llega or (ttg > 0.34 and player.velocity.y < -1.0):
		_tras = move_toward(maxf(_tras, 0.001), 1.0, get_process_delta_time() / 0.22)
	if _tras <= 0.0: return
	var des := player.takeoff_y - (player.global_position.y + player.velocity.y * ttg - 0.5 * player.t.gravity * ttg * ttg)
	var alto := Recepciones._s((des - 0.8) / 1.6)
	var vivo := p.duplicate()
	if alto < 1.0:
		if tr.all_settled(): _vuelo_vivo(vivo, tr, ttg)
		_pre_land(vivo)
	# de alto: rodillas recogidas y brazos abiertos que corrigen el equilibrio (cada uno a su aire); al final las piernas se alargan
	# hacia el suelo, una antes que la otra y sin llegar rectas, para que al tocar puedan ceder
	var e := clampf((0.40 - ttg) / 0.36, 0.0, 1.0)      # sin parar quieto en ninguna postura: desde que se abre hasta que toca, todo se mueve
	e = lerpf(e, _smooth(e), 0.5)
	var b1 := sin(tr.air_time * 11.0)
	var b2 := sin(tr.air_time * 9.0 + 1.7)
	var k := 1.0 - e
	_apply(vivo, {"spine": Vector3(-0.34 + 0.08 * e, 0.06 * b1 * k, 0.05 * b2 * k), "neck": Vector3(-0.16 - 0.24 * e, 0, 0),
		"hip_l": Vector3(lerpf(1.50 + 0.10 * b1, 0.66, e), 0, -0.20), "hip_r": Vector3(lerpf(1.02 - 0.10 * b1, 0.44, e), 0, 0.20),
		"knee_l": Vector3(lerpf(-1.62, -0.62, e), 0, 0), "knee_r": Vector3(lerpf(-1.48, -0.46, e), 0, 0),
		"ankle_l": Vector3(lerpf(-0.25, 0.10, e), 0, 0), "ankle_r": Vector3(lerpf(-0.35, 0.10, e), 0, 0),
		"shoulder_l": Vector3(lerpf(0.75 + 0.38 * b1, 0.85, e), 0, lerpf(-1.62 + 0.18 * b2, -0.52, e)),
		"shoulder_r": Vector3(lerpf(0.55 - 0.38 * b1, 0.70, e), 0, lerpf(1.56 + 0.18 * b2, 0.56, e)),
		"elbow_l": Vector3(lerpf(0.45, 0.55, e), 0, 0), "elbow_r": Vector3(lerpf(0.60, 0.55, e), 0, 0)}, alto)
	_apply(p, vivo, _smooth(_tras))

## En el aire nadie se queda quieto. Salto de parado hacia delante: los brazos lanzan, las rodillas suben al pecho a mitad
## del vuelo y las piernas se abren buscando dónde caer. Caída: los brazos dan vueltas para no volcar y las piernas pedalean,
## cada lado a su ritmo, y todo se calma al acercarse el suelo.
func _vuelo_vivo(p: Dictionary, tr: TrickSystem, ttg: float) -> void:
	if player.air_kind == "stand":
		var av := clampf(tr.air_time / maxf(tr.air_time + ttg, 0.05), 0.0, 1.0)
		var w := _smooth((tr.air_time + ttg - 0.3) / 0.2)
		var recoge := lerpf(0.42, 1.0, _smooth((player.horizontal_velocity().length() - 0.6) / 1.4))      # en el sitio, solo cuelgan y se recogen un poco
		if w > 0.0:
			var enc := recoge * sin(PI * clampf((av - 0.08) / 0.8, 0.0, 1.0))
			var fin := recoge * _smooth((av - 0.6) / 0.35)
			_apply(p, {"spine": Vector3(lerpf(0.08, -0.42 * recoge, _smooth(av / 0.5)), 0, 0), "neck": Vector3(0.18 * enc, 0, 0),
				"hip_l": Vector3(1.45 * enc + 0.55 * fin, 0, -0.05), "hip_r": Vector3(1.32 * enc + 0.55 * fin, 0, 0.05),
				"knee_l": Vector3(-1.7 * enc - 0.15, 0, 0), "knee_r": Vector3(-1.58 * enc - 0.15, 0, 0),
				"shoulder_l": Vector3(lerpf(2.35, 0.85, _smooth(av / 0.75)), 0, -0.28), "shoulder_r": Vector3(lerpf(2.25, 0.78, _smooth(av / 0.75)), 0, 0.28),
				"elbow_l": Vector3(0.45, 0, 0), "elbow_r": Vector3(0.52, 0, 0)}, 0.85 * w)
			return
	var c := _smooth((-player.velocity.y - 0.6) / 1.6) * _smooth((ttg - 0.12) / 0.2) * _smooth(tr.air_time / 0.16)
	if c <= 0.0 or player.air_kind in ["wall", "dive", "swim"]:
		return
	var a := tr.air_time * 10.5
	var b := tr.air_time * 9.3 + 2.4
	var q := tr.air_time * 8.0
	p.shoulder_l = (p.shoulder_l as Vector3).lerp(Vector3(0.95 + 0.75 * sin(a), 0, -0.95 - 0.38 * cos(a)), c)
	p.shoulder_r = (p.shoulder_r as Vector3).lerp(Vector3(0.95 + 0.75 * sin(b), 0, 0.95 + 0.38 * cos(b)), c)
	p.elbow_l.x = lerpf(p.elbow_l.x, 0.55 + 0.25 * cos(a), c); p.elbow_r.x = lerpf(p.elbow_r.x, 0.6 + 0.25 * cos(b), c)
	p.hip_l = (p.hip_l as Vector3).lerp(Vector3(0.62 + 0.42 * sin(q), 0, -0.08), c)
	p.hip_r = (p.hip_r as Vector3).lerp(Vector3(0.52 - 0.42 * sin(q), 0, 0.08), c)
	p.knee_l.x = lerpf(p.knee_l.x, -0.95 - 0.4 * cos(q), c); p.knee_r.x = lerpf(p.knee_r.x, -0.9 + 0.4 * cos(q), c)
	p.spine = (p.spine as Vector3).lerp(Vector3(-0.22, 0.12 * sin(q), 0.07 * (sin(a) - sin(b))), c)

## Salto corriendo sin truco con la captura real: impulso de una pierna, rodilla libre arriba,
## brazos que equilibran y piernas que se adelantan para recibir. El fotograma sale del progreso
## del vuelo, así un salto corto o una caída desde un tejado usan la misma forma natural.
func _run_jump_mocap(p: Dictionary, tr: TrickSystem) -> void:
	# Salto nuevo (el tiempo en el aire vuelve a empezar): elige una de las variaciones
	if tr.air_time < _rj_air or _rj_clip == null:
		_rj_clip = run_jump_clips[_rj_rng.randi() % run_jump_clips.size()] if not run_jump_clips.is_empty() else run_jump_clip
	if fija_salto >= 0:
		_rj_clip = run_jump_clips[mini(fija_salto, run_jump_clips.size() - 1)]
	_rj_air = tr.air_time
	var c := _rj_clip
	var ttg := player.time_to_ground()
	var prog := clampf(tr.air_time / maxf(tr.air_time + ttg, 0.05), 0.0, 1.0)
	var f := lerpf(float(c.takeoff), float(c.land), prog)
	var mp := c.pose_at(f)
	for k in mp.keys():
		if p.has(k):
			p[k] = mp[k]
	_pre_land(p)
	mocap_active = "run_jump"
	_force_blend = 20.0
	last_phase = "vuelo"

## Saliendo de un vault (kong, pasavallas...): las piernas siguen por delante buscando el suelo,
## el tronco algo adelantado y los brazos al frente para equilibrar; cerca del suelo se preparan
## para recibir. Antes se ponía de pie con las piernas rectas y bajaba "flotando".
## Del pasavallas a la carrera: en la caída los brazos se cambian, la pierna de atrás pasa ya hacia delante con el talón alto y la
## de delante se estira, busca el suelo y vuelve bajo el cuerpo. Cuando pisa ya está en el paso siguiente.
var _cae0 := 0.3
func _cae_corriendo(p: Dictionary) -> void:
	var ttg := player.time_to_ground()
	if last_phase != "salida": _cae0 = clampf(ttg, 0.08, 0.6)
	var a := clampf(1.0 - ttg / _cae0, 0.0, 1.0)
	var c := lerpf(a, _smooth(a), 0.35)              # sale ya en marcha: la zancada pedalea todo el vuelo
	p["hip_r"] = Vector3(lerpf(0.85, 0.4, c) + 0.34 * sin(PI * a), 0.0, 0.05)
	p["knee_r"] = Vector3(lerpf(-0.62, -0.42, c) - 0.3 * sin(TAU * a), 0.0, 0.0)
	p["hip_l"] = Vector3(lerpf(-0.5, 0.35, c), 0.0, -0.05)
	p["knee_l"] = Vector3(lerpf(-1.15, -1.85, c), 0.0, 0.0)
	p["ankle_r"] = Vector3(lerpf(-0.2, 0.18, c), 0.0, 0.0)
	p["shoulder_l"] = Vector3(lerpf(-0.75, 0.85, c), 0.0, -0.16)
	p["shoulder_r"] = Vector3(lerpf(0.85, -0.7, c), 0.0, 0.16)
	p["elbow_l"] = Vector3(lerpf(0.8, 1.35, c), 0.0, 0.0)
	p["elbow_r"] = Vector3(lerpf(1.2, 0.95, c), 0.0, 0.0)
	p.spine = Vector3(lerpf(-0.2, -0.26, c), lerpf(-0.18, 0.2, c), 0.0)
	p.neck = Vector3(0.14, lerpf(0.1, -0.12, c), 0.0)
	_force_blend = 30.0

## A punto de caer con carrera: la pierna del lado del muro baja recta al suelo y la otra se estira por delante; una sola línea cada una.
## Vale con el cuerpo aún de perfil o inclinado: el paso se abre siempre hacia donde va.
func _dos_pisadas(p: Dictionary, cerca: int, w: float, hacia := Vector3.ZERO, k := -1.0) -> void:
	var fr := 1.0
	var la := 0.0
	var echado := 0.0
	if hacia != Vector3.ZERO:
		var b := _emp_base
		la = clampf(b.x.normalized().dot(hacia), -1.0, 1.0)
		fr = sqrt(maxf(1.0 - la * la, 0.0))
		echado = clampf(asin(clampf(b.y.normalized().dot(hacia), -1.0, 1.0)), -0.7, 0.7)
	var c := "r" if cerca > 0 else "l"
	var l := "l" if cerca > 0 else "r"
	var fc := float(cerca)
	var ac := 0.10 + echado                                       # cuelga a plomo
	var alta := _smooth((player.time_to_ground() - 0.01) / 0.09)   # arriba del todo y recta; baja en el último instante, a por la pisada
	var al := clampf(lerpf(1.15, 2.2, alta) + echado, 0.4, 2.05)
	var rc := -0.28
	var rl := lerpf(-0.10, -0.03, alta)
	if k >= 0.0:
		# Del empuje al suelo nada se queda parado: la de cerca se va estirando hacia abajo y llega aún algo doblada para recoger el peso;
		# la de lejos sale del agrupado con un latigazo, alcanza lo más alto a media bajada y desde ahí viene a por su pisada
		# (sin mesetas: cada articulación sigue una curva que no se detiene en ningún momento del descenso)
		# la de cerca cae enseguida: a un tercio de la bajada ya cuelga larga buscando el suelo, sigue alargándose y solo al final cede para recoger el peso
		var cae := _smooth(k / 0.34)
		ac = lerpf(1.05, ac, cae) - 0.16 * _smooth((k - 0.3) / 0.7)
		rc = lerpf(-1.35, -0.1, cae) - 0.2 * _smooth((k - 0.72) / 0.28)
		var arco := sin(PI * pow(k, 0.75))                       # la de lejos sube, toca techo a media bajada y viene a por la pisada
		al = clampf(lerpf(1.2, 0.95, k) + 1.05 * arco + echado, 0.4, 2.05)
		rl = lerpf(-1.3, 0.0, _smooth(k / 0.26))                 # recta del todo, hasta el talón
		_tiesa[l] = w * _smooth(k / 0.26)
		p.spine = (p.spine as Vector3).lerp(Vector3(lerpf(0.12, -0.25, k), 0.0, fc * lerpf(0.22, -0.08, k)), w)
		p.neck = (p.get("neck", Vector3.ZERO) as Vector3).lerp(Vector3(lerpf(-0.2, 0.15, k), 0.0, 0.0), w)
	p["hip_" + c] = (p["hip_" + c] as Vector3).lerp(Vector3(ac * fr, 0.0, ac * la + fc * 0.02), w)
	p["knee_" + c] = (p["knee_" + c] as Vector3).lerp(Vector3(rc, 0.0, 0.0), w)
	p["hip_" + l] = (p["hip_" + l] as Vector3).lerp(Vector3(al * fr, 0.0, al * la - fc * 0.02), w)
	p["knee_" + l] = (p["knee_" + l] as Vector3).lerp(Vector3(rl, 0.0, 0.0), w)
	p["ankle_" + c] = (p.get("ankle_" + c, Vector3.ZERO) as Vector3).lerp(Vector3(0.08, 0.0, 0.0), w)
	p["ankle_" + l] = (p.get("ankle_" + l, Vector3.ZERO) as Vector3).lerp(Vector3(lerpf(0.42, 0.15, alta), 0.0, 0.0), w)      # la punta arriba: entra de talón
	_force_blend = lerpf(24.0, 40.0, w)

var _emp_base := Basis.IDENTITY
var _emp_solto := false
var _emp_fuera := 0.0
var emp_lejos := 0.0                     # hombro-tapa entre lo que mide el brazo (lo leen las pruebas)
## Sideflip que ha empujado en el muro: la vuelta se cierra ya en zancada.
func _mide_emp() -> void:
	var hl := (joints.hip_l as Node3D).global_position
	var hr := (joints.hip_r as Node3D).global_position
	_emp_base = Basis((hr - hl).normalized(), ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position - hl - hr).normalized(), Vector3.ZERO)

func _cierra_en_paso(p: Dictionary) -> void:
	var em: RefCounted = player.empuje
	if not em.activo or not em.hecho: return
	if em.pie:      # de frente: se abre al final de la vuelta, el tronco echado hacia delante y los brazos fuera para el equilibrio
		var tr := player.tricks
		var w := _smooth((0.30 - player.time_to_ground()) / 0.17) if player.velocity.y < 0.0 else 0.0
		if w <= 0.0 or tr.active and absf(float(tr.total.pitch)) < 4.0: return
		var up := tr.basis * Vector3.UP          # el pecho llega por delante de los pies: cae ya corriendo, no sentado hacia atrás
		_endereza = lerpf(_endereza, clampf(-atan2(-up.z, up.y), -0.3, 1.6) + 0.3, w)
		_mide_emp()
		_dos_pisadas(p, em.cerca, w, em.dir)
		p.spine = (p.spine as Vector3).lerp(Vector3(-0.3, 0.0, 0.0), w)
		p.shoulder_l = (p.shoulder_l as Vector3).lerp(Vector3(0.75, 0.0, -0.9), w)
		p.shoulder_r = (p.shoulder_r as Vector3).lerp(Vector3(-0.35, 0.0, 0.85), w)
		p.elbow_l = (p.elbow_l as Vector3).lerp(Vector3(0.45, 0.0, 0.0), w)
		p.elbow_r = (p.elbow_r as Vector3).lerp(Vector3(0.5, 0.0, 0.0), w)
		return
	var hip_l := (joints.hip_l as Node3D).global_position
	var hip_r := (joints.hip_r as Node3D).global_position
	var lat := (hip_r - hip_l).normalized()
	if em.t - em.th < 0.03: em.cerca = -1 if lat.dot(em.dir) > 0.0 else 1
	_emp_base = Basis(lat, ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position - hip_l - hip_r).normalized(), Vector3.ZERO)
	# cae como en cualquier sideflip, de perfil, pero no a la vez con los dos pies: la pierna del lado del muro baja larga y pisa primero,
	# la otra viene recogida un instante por detrás
	var va: float = maxf(em.t - em.th, 0.0)
	var k: float = va / maxf(va + player.time_to_ground(), 0.05)
	var w := _smooth(va / 0.12)
	var c := "r" if em.cerca > 0 else "l"
	var l := "l" if em.cerca > 0 else "r"
	var fc := float(em.cerca)
	# nada de tabla: las piernas se abren en tijera en el plano del giro, la cintura se arquea hacia el suelo y se endereza al llegar,
	# el brazo que empujó cae suelto por detrás y el otro barre de arriba abajo para frenar la vuelta
	var abre := sin(PI * clampf(k / 0.85, 0.0, 1.0))
	p.spine = (p.spine as Vector3).lerp(Vector3(-0.08, 0.12 * fc * (1.0 - k), -fc * 0.30 * abre), w)
	p.neck = (p.get("neck", Vector3.ZERO) as Vector3).lerp(Vector3(0.1, 0.0, fc * 0.22 * abre), w)
	p["shoulder_" + c] = (p["shoulder_" + c] as Vector3).lerp(Vector3(lerpf(0.5, -0.35, _smooth(k / 0.6)), 0.0, fc * lerpf(1.5, 0.35, _smooth(k / 0.7))), w)
	p["elbow_" + c] = (p["elbow_" + c] as Vector3).lerp(Vector3(lerpf(0.25, 0.85, abre), 0.0, 0.0), w)
	p["shoulder_" + l] = (p["shoulder_" + l] as Vector3).lerp(Vector3(lerpf(0.2, 0.45, k), 0.0, -fc * lerpf(2.3, 0.75, _smooth((k - 0.1) / 0.8))), w)
	p["elbow_" + l] = (p["elbow_" + l] as Vector3).lerp(Vector3(lerpf(0.35, 0.7, k), 0.0, 0.0), w)
	p["hip_" + c] = (p["hip_" + c] as Vector3).lerp(Vector3(lerpf(0.9, 0.12, _smooth(k / 0.5)), 0.0, fc * (0.10 + 0.42 * abre)), w)
	p["knee_" + c] = (p["knee_" + c] as Vector3).lerp(Vector3(lerpf(-1.3, -0.16, _smooth(k / 0.5)) - 0.18 * _smooth((k - 0.8) / 0.2), 0.0, 0.0), w)
	p["hip_" + l] = (p["hip_" + l] as Vector3).lerp(Vector3(lerpf(1.25, 0.55, _smooth((k - 0.25) / 0.75)), 0.0, -fc * 0.32), w)
	p["knee_" + l] = (p["knee_" + l] as Vector3).lerp(Vector3(lerpf(-1.5, -0.95, _smooth((k - 0.35) / 0.65)), 0.0, 0.0), w)
	_force_blend = lerpf(24.0, 36.0, w)

func _vault_exit_air(p: Dictionary) -> void:
	if player.zancada.de_pasavallas() and not player.one_foot_q:
		var z := player.zancada
		z.pierna = -z.cerca_del_muro()
		z.tipo = "larga"
		z.amplitud = 0.3
		_cae_corriendo(p)
		if String(player.vault.get("kind", "")) == "Reverse Vault": _dos_pisadas(p, z.cerca_del_muro(), 1.0)
		last_phase = "salida"
		return
	_apply(p, {"spine": Vector3(-0.32, 0, 0), "neck": Vector3(0.2, 0, 0),
		"hip_l": Vector3(0.95, 0, -0.06), "hip_r": Vector3(0.85, 0, 0.06),
		"knee_l": Vector3(-0.75, 0, 0), "knee_r": Vector3(-0.68, 0, 0),
		"shoulder_l": Vector3(1.3, 0, -0.35), "shoulder_r": Vector3(1.3, 0, 0.35),
		"elbow_l": Vector3(0.4, 0, 0), "elbow_r": Vector3(0.4, 0, 0)}, 1.0)
	_pre_land(p)
	last_phase = "salida"

## DIVE (tirarse de cabeza): impulso con una pierna, después cuerpo recto y estirado, brazos por
## delante de la cabeza (las manos buscan la barra o el muro) y la mirada al frente; al llegar al
## suelo los brazos se preparan para apoyar y rodar.
func _dive_air(p: Dictionary) -> void:
	var tr := player.tricks
	var imp := _smooth(1.0 - tr.air_time / 0.16)
	var ttg := player.time_to_ground()
	var land := _smooth(1.0 - ttg / 0.3) if player.velocity.y < 0.0 else 0.0
	_apply(p, {"spine": Vector3(0.12, 0, 0), "neck": Vector3(0.55, 0, 0),
		"shoulder_l": Vector3(2.95, 0, -0.18), "shoulder_r": Vector3(2.95, 0, 0.18),
		"elbow_l": Vector3(0.12, 0, 0), "elbow_r": Vector3(0.12, 0, 0),
		"hip_l": Vector3(-0.12, 0, -0.06), "hip_r": Vector3(-0.05, 0, 0.06),
		"knee_l": Vector3(-0.2, 0, 0), "knee_r": Vector3(-0.35, 0, 0)}, 1.0)
	_apply(p, {"hip_l": Vector3(0.9, 0, 0), "knee_l": Vector3(-1.2, 0, 0), "hip_r": Vector3(-0.3, 0, 0),
		"knee_r": Vector3(-0.1, 0, 0), "spine": Vector3(-0.2, 0, 0)}, imp)
	# Llegando al suelo: brazos por delante buscando el suelo (codos algo flexionados para
	# amortiguar), barbilla al pecho y piernas que empiezan a recogerse para la voltereta
	_apply(p, {"shoulder_l": Vector3(2.75, 0, -0.32), "shoulder_r": Vector3(2.75, 0, 0.32),
		"elbow_l": Vector3(0.55, 0, 0), "elbow_r": Vector3(0.55, 0, 0), "neck": Vector3(-0.45, 0, 0),
		"spine": Vector3(-0.3, 0, 0),
		"hip_l": Vector3(0.45, 0, 0), "hip_r": Vector3(0.45, 0, 0), "knee_l": Vector3(-0.8, 0, 0), "knee_r": Vector3(-0.8, 0, 0)}, land)
	if dive_clip and use_mixamo:
		# Forma del cuerpo de una zambullida capturada (Mixamo), según el avance real del vuelo
		var prog := clampf(tr.air_time / maxf(tr.air_time + ttg, 0.05), 0.0, 1.0)
		_apply(p, dive_clip.pose_at(lerpf(16.0, 42.0, prog)), 0.75)
	_curva_dive(p, clampf(tr.air_time / maxf(tr.air_time + ttg, 0.05), 0.0, 1.0), imp)
	if player.velocity.y < 0.0:
		_encoge_cabeza(p, _smooth(1.0 - (ttg - 0.02) / 0.16))
	last_phase = "impulso" if imp > 0.5 else ("recepcion" if land > 0.5 else "plancha")

## Salto de precisión: brazos lanzados al frente en el despegue (pies juntos), rodillas recogidas
## en el vuelo y, al llegar, piernas adelante buscando el borde y brazos al frente para equilibrar.
var pies_punta := 0.0                    # tobillos estirados en el aire (rad): el pie sigue la línea de la pierna
var _prec_inclina := 0.0                 # cuerpo entero inclinado sobre los pies (salto de precisión)
var _prec_pies := 0.0                    # 0..1 pies clavados en su sitio este fotograma
var _prec_suelo := 0.0
var _prec_carga := false                 # el salto salió de la flexión de precisión (si no, no hay barrido de brazos)
var _longi_valla := false                # ...y el último acaba encima de una valla
var _prec_aire := false                  # el último vuelo fue un salto de precisión
func _precision_air(p: Dictionary, tr: TrickSystem) -> void:
	var at := tr.air_time
	var ttg := player.time_to_ground()
	if not player.rail_hop.is_empty():         # de valla a valla: su propio reloj (tricks no corre aquí)
		at = float(player.rail_hop.t)
		ttg = float(player.rail_hop.dur) - at
	var a := clampf(at / maxf(at + ttg, 0.05), 0.0, 1.0)
	if not _prec_carga:
		a = lerpf(0.24, 1.0, a)               # de valla a valla o soltándose de una barra: ya viene con el cuerpo reunido
	_prec_inclina = SaltoPrecision.vuelo(p, a)
	_prec_aire = true
	pies_punta = SaltoPrecision.tobillo(a)
	_prec_pies = maxf(1.0 - _smooth(a / 0.3), _smooth((a - 0.62) / 0.3)) if _prec_carga else _smooth((a - 0.62) / 0.3)
	_force_blend = 30.0
	if player.rail_hop.is_empty():
		var cae_en := player.global_position.y + player.velocity.y * ttg - 0.5 * player.t.gravity * ttg * ttg
		_pre_land(p, 0.6 * Recepciones._s((player.takeoff_y - cae_en - 1.6) / 1.2))
	last_phase = "impulso" if a < 0.12 else ("recepcion" if a > 0.8 else "vuelo")

## VOLTERETA DE HOMBRO: no rueda recto por la nuca, sino en diagonal, del hombro derecho a la cadera izquierda. El eje
## de giro se abre HOMBRO_EJE y el tronco se tuerce para ofrecer el hombro; al salir vuelve a mirar al frente.
const HOMBRO_EJE := 0.42
const HOMBRO_TUERCE := 0.5
func _de_hombro(b: Basis, w: float) -> Basis:
	if w <= 0.0:
		return b
	return Basis(Vector3.UP, -HOMBRO_EJE * w) * b * Basis(Vector3.UP, (HOMBRO_EJE + HOMBRO_TUERCE) * w)

## El cuerpo del dive no es una tabla: se arquea al lanzarse (pecho y cabeza arriba, piernas sueltas por detrás), pasa
## por encima como un puente (cadera alta, tronco y piernas cayendo a cada lado) y llega ya redondo. `a` = avance del vuelo.
func _curva_dive(p: Dictionary, a: float, imp: float) -> void:
	var w := 1.0 - imp * 0.7
	var K := func(v: Array) -> float: return Unilateral._k(v, a)
	_apply(p, {"spine": Vector3(K.call([[0, 0.1], [0.3, 0.32], [0.55, -0.15], [0.8, -0.7], [1, -0.95]]), 0, 0),
		"neck": Vector3(K.call([[0, 0.2], [0.35, 0.5], [0.65, 0.2], [1, -0.7]]), 0, 0),
		# piernas largas y juntas durante todo el vuelo, con la cadera algo abierta; sólo se recogen al llegar las manos
		"hip_l": Vector3(K.call([[0, -0.1], [0.25, -0.28], [0.55, -0.16], [0.8, 0.12], [1, 0.75]]), 0, -0.05),
		"hip_r": Vector3(K.call([[0, -0.2], [0.25, -0.2], [0.55, -0.06], [0.8, 0.22], [1, 0.9]]), 0, 0.04),
		"knee_l": Vector3(K.call([[0, -0.25], [0.18, -0.03], [0.8, -0.03], [0.9, -0.2], [1, -0.7]]), 0, 0),
		"knee_r": Vector3(K.call([[0, -0.2], [0.18, -0.02], [0.8, -0.05], [0.9, -0.28], [1, -0.85]]), 0, 0),
		"shoulder_l": Vector3(K.call([[0, 2.0], [0.35, 2.75], [0.7, 2.45], [1, 2.2]]), 0, -0.3),
		"shoulder_r": Vector3(K.call([[0, 2.0], [0.35, 2.6], [0.7, 2.35], [1, 2.1]]), 0, 0.3),
		"elbow_l": Vector3(K.call([[0, 0.5], [0.35, 0.25], [0.8, 0.4], [1, 0.75]]), 0, 0),
		"elbow_r": Vector3(K.call([[0, 0.5], [0.35, 0.35], [0.8, 0.5], [1, 0.85]]), 0, 0)}, w)
	pies_punta = -Unilateral._k([[0, 0.65], [0.3, 0.65], [1, 0.62]], a)

## Hecho una bola al rodar: espalda redonda y rodillas recogidas (una algo más que la otra), pies estirados.
func _redondo(p: Dictionary, w: float) -> void:
	_apply(p, {"hip_l": Vector3(1.75, 0, -0.12), "hip_r": Vector3(2.0, 0, 0.1), "knee_l": Vector3(-1.8, 0, 0), "knee_r": Vector3(-2.15, 0, 0)}, w)
	p.spine.x = lerpf(p.spine.x, minf(p.spine.x, -0.95), w)
	pies_punta = -0.62 * w

## Barbilla al pecho y cabeza vuelta hacia el lado contrario al hombro que apoya, con la espalda redonda.
func _encoge_cabeza(p: Dictionary, w: float) -> void:
	_apply(p, {"neck": Vector3(-1.1, 0.35, CABEZA_LADO), "spine": Vector3(-0.85, 0, 0)}, w)

const CABEZA_LADO := 0.5
func _entra_hombro(ang: float, p0: float) -> float:
	return (_smooth((ang - 0.25) / 1.0) if p0 < 0.2 else 1.0) * (1.0 - _smooth((ang - 2.5) / 1.9))

## Salto de longitud: despega con el pie izquierdo y la rodilla derecha arriba; la pierna de atrás pasa UNA vez
## hacia delante, se junta con la otra y los dos pies van por delante para recibir. Sigue el avance del vuelo, no el
## reloj: en un salto alto las piernas esperan recogidas en vez de seguir pedaleando.
func _long_jump_air(p: Dictionary, tr: TrickSystem) -> void:
	var ttg := player.time_to_ground()
	var at := tr.air_time
	if not player.rail_hop.is_empty():           # longi a una valla: el reloj es el del salto guiado
		at = float(player.rail_hop.t)
		ttg = float(player.rail_hop.dur) - at
	var dura := clampf(at + ttg, 0.4, 0.85)
	var a := 0.62 * clampf(at / (0.62 * dura), 0.0, 1.0)
	if player.velocity.y < 0.0:
		a += 0.38 * clampf(1.0 - (ttg - 0.03) / (0.38 * dura), 0.0, 1.0)
	p.hip_r = Vector3(Unilateral._k([[0, 0.7], [0.14, 1.45], [0.34, 1.25], [0.52, 1.0], [0.66, 1.15], [0.86, 1.4], [1, 0.95]], a), 0, 0.05)
	p.knee_r = Vector3(Unilateral._k([[0, -1.2], [0.14, -1.6], [0.34, -1.1], [0.52, -0.85], [0.66, -0.95], [0.88, -0.28], [1, -0.4]], a), 0, 0)
	p.hip_l = Vector3(Unilateral._k([[0, -0.4], [0.16, -0.55], [0.3, -0.35], [0.46, 0.5], [0.62, 1.15], [0.86, 1.4], [1, 0.95]], a), 0, -0.05)
	p.knee_l = Vector3(Unilateral._k([[0, -0.15], [0.16, -0.4], [0.32, -1.15], [0.46, -1.45], [0.62, -1.0], [0.88, -0.28], [1, -0.4]], a), 0, 0)
	# Brazos: el contrario a la rodilla sube en la batida; cuando las piernas van al frente, los dos bajan juntos y
	# quedan estirados atrás y arriba (referencia del usuario: recepción de precisión), y así llegan al suelo
	p.shoulder_l = Vector3(Unilateral._k([[0, 1.2], [0.16, 2.55], [0.34, 2.5], [0.54, 1.35], [0.82, -1.3], [1, -1.3]], a), 0, Unilateral._k([[0.4, -0.3], [0.84, -0.2]], a))
	p.shoulder_r = Vector3(Unilateral._k([[0, -0.4], [0.18, 2.2], [0.34, 2.4], [0.54, 1.3], [0.82, -1.3], [1, -1.3]], a), 0, Unilateral._k([[0.4, 0.3], [0.84, 0.2]], a))
	p.elbow_l = Vector3(Unilateral._k([[0, 0.9], [0.3, 0.5], [0.84, 0.08], [1, 0.15]], a), 0, 0)
	p.elbow_r = Vector3(Unilateral._k([[0, 0.9], [0.3, 0.8], [0.84, 0.08], [1, 0.15]], a), 0, 0)
	if player.zancada.pierna > 0:                # batió con la derecha: lo mismo en espejo
		for n in ["hip_", "knee_", "shoulder_", "elbow_"]:
			var iz: Vector3 = p[n + "l"]
			var de: Vector3 = p[n + "r"]
			p[n + "l"] = Vector3(de.x, -de.y, -de.z)
			p[n + "r"] = Vector3(iz.x, -iz.y, -iz.z)
	if not player.rail_hop.is_empty() or player.jump_target != Vector3.INF:
		_prec_aire = true                        # clava los pies y baja a cuclillas
		_longi_valla = not player.rail_hop.is_empty()
	# Tronco: erguido en la batida y echado sobre las piernas al llegar, mirando dónde pisa
	p.spine = Vector3(Unilateral._k([[0, -0.05], [0.3, 0.05], [0.55, -0.15], [0.86, -0.5], [1, -0.5]], a), 0, 0)
	p.neck = Vector3(Unilateral._k([[0, 0.05], [0.5, 0.05], [1, 0.1]], a), 0, 0)
	# Cayendo desde bastante más abajo manda la preparación de la recepción fuerte
	var cae_en := player.global_position.y + player.velocity.y * ttg - 0.5 * player.t.gravity * ttg * ttg
	_pre_land(p, 0.6 * Recepciones._s((player.takeoff_y - cae_en - 1.6) / 1.2))
	pies_punta = -Unilateral._k([[0, 0.7], [0.3, 0.4], [0.55, 0.4], [0.8, 0.68], [1, 0.65]], a)
	_prec_inclina = SaltoPrecision.bisagra(p)      # el tronco se echa adelante desde la cadera, sin joroba
	last_phase = "impulso" if a < 0.12 else ("recepcion" if a > 0.8 else "pasada")

## Variante visual de la acrobacia en curso (cada truco tiene su propia ejecución).
func trick_kind(tr: TrickSystem) -> String:
	var moving := tr.takeoff_speed > 4.0 or tr.un_pie
	var after_tw: bool = tr.post_twist_flip and tr.dir.get("twist", 0) != 0 and tr.settled.get("twist", false)
	var twisting: bool = tr.dir.get("twist", 0) != 0 and not after_tw
	var sty := tr.style
	if after_tw and sty in ["front", "back"] and int(round(absf(tr.total_twist) / PI)) % 2 == 1:
		# Tras medio tirabuzón (o 1½) el cuerpo mira al revés: el mismo giro es el mortal contrario
		# (front + 1½ tirabuzón y luego mortal = backflip): agrupado de backflip
		sty = "back" if sty == "front" else "front"
	if after_tw:
		moving = false                         # en el aire: mortal agrupado, no webster/gainer de carrera
	match sty:
		"back":
			if twisting:
				return "twist"
			return "gainer" if moving else "back"
		"front":
			if twisting:
				return "twist"
			return "webster" if moving and not player.a_dos_pies else "front"      # punteando, las dos piernas empujan juntas
		"side":
			if twisting:
				return "twist"
			return "side"   # lateral siempre encogido (rodillas al pecho)
		"aerial":
			return "twist" if twisting else "aerial"   # rueda sin manos: piernas abiertas
		"cork":
			return "cork"
		"chutada":
			return "chutada"
		"butterfly":
			return "butterfly"
		"kick":
			return "kick"
		"cartwheel", "roundoff", "bhs", "fhs":
			return tr.style
	return "back"

const V0 := Vector3.ZERO

## Batida del sideflip. rs = lado hacia el que cae la cabeza (+1 derecha): la pierna contraria es la de
## atrás, la que se lanza hacia arriba.
## q = 0..1 a lo largo del primer cuarto de vuelta: el brazo de fuera va muy arriba y baja de golpe con el
## hombro, el pecho se dobla hacia ese lado y sube la rodilla del lado al que cae la cabeza.
var lat_uno := false                     # sideflip que sale de un pie (apoyado en algo bajo, o con UN PIE); si no, de los dos a la vez
## Sale recto hacia arriba, piernas largas y casi juntas; sube SOLO el brazo del lado hacia el que gira, el otro va pegado al
## cuerpo algo flexionado. Ya en el aire mete las rodillas al pecho y las manos van a agarrarlas.
func _side_sube(rs: float, q: float) -> Dictionary:
	var bola := _gather_pose("side", rs, 0.0)
	var tira := _smooth((q - 0.1) / 0.7)
	var fu := "l" if rs > 0.0 else "r"
	var de := "r" if rs > 0.0 else "l"
	var o := -1.0 if fu == "l" else 1.0
	var r := {"spine": Vector3(-0.08, 0, 0.12 * rs), "neck": Vector3(0.05, 0.25 * rs, 0.08 * rs),
		"hip_l": Vector3(0.05, 0, -0.09), "hip_r": Vector3(0.05, 0, 0.09), "knee_l": Vector3(-0.12, 0, 0), "knee_r": Vector3(-0.12, 0, 0),
		"shoulder_" + de: Vector3(2.85, 0, -0.12 * o), "elbow_" + de: Vector3(0.3, 0, 0),
		"shoulder_" + fu: Vector3(0.3, 0, 0.10 * o), "elbow_" + fu: Vector3(0.95, 0, 0)}
	for k in r:
		r[k] = (r[k] as Vector3).lerp(bola.get(k, r[k]), tira)
	return r

func _side_kick(rs: float, q := 1.0) -> Dictionary:
	if not lat_uno and not player.tricks.un_pie:
		return _side_sube(rs, q)
	# q = 0: recién despegado de UNA pierna (la de delante, estirada debajo), la otra sube abierta de lado, pecho abierto y
	# brazos en cruz. q = 1: brazos y piernas se recogen de golpe hacia la bola.
	var up := "l" if rs > 0.0 else "r"
	var lo := "r" if rs > 0.0 else "l"
	var o := -1.0 if up == "l" else 1.0            # hacia fuera de la pierna de arriba
	var tira := _smooth((q - 0.12) / 0.75)
	return {"spine": Vector3(lerpf(0.04, -0.62, tira), 0.18 * rs * tira, lerpf(0.34, 0.3, tira) * rs), "neck": Vector3(lerpf(0.05, -0.35, tira), 0.25 * rs * (1.0 - tira), 0.12 * rs),
		"hip_" + up: Vector3(lerpf(-0.22, 1.75, tira), 0, lerpf(0.85, 0.12, tira) * o), "knee_" + up: Vector3(lerpf(-0.4, -2.05, tira), 0, 0),
		"hip_" + lo: Vector3(lerpf(-0.02, 1.95, tira), 0, lerpf(-0.12, -0.08, tira) * o), "knee_" + lo: Vector3(lerpf(-0.1, -2.1, tira), 0, 0),
		"shoulder_" + up: Vector3(lerpf(0.35, 1.05, tira), 0, lerpf(1.95, 0.0, tira) * o), "elbow_" + up: Vector3(lerpf(0.25, 0.9, tira), 0, 0),
		"shoulder_" + lo: Vector3(lerpf(0.5, 1.05, tira), 0, lerpf(-1.35, 0.0, tira) * o), "elbow_" + lo: Vector3(lerpf(0.2, 0.9, tira), 0, 0)}

## Fase 2 · IMPULSO: extensión explosiva al despegar (distinta en cada truco).
func _impulse_pose(kind: String, rs: float) -> Dictionary:
	match kind:
		"front":
			return {"spine": Vector3(-0.35, 0, 0), "neck": Vector3(-0.35, 0, 0),
				"shoulder_l": Vector3(2.75, 0, -0.2), "shoulder_r": Vector3(2.75, 0, 0.2),
				"elbow_l": Vector3(0.15, 0, 0), "elbow_r": Vector3(0.15, 0, 0),
				"hip_l": Vector3(0.1, 0, 0), "hip_r": Vector3(0.1, 0, 0), "knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.1, 0, 0)}
		"webster":
			return {"spine": Vector3(-0.75, 0, 0), "neck": Vector3(-0.3, 0, 0),
				"shoulder_l": Vector3(0.5, 0, -0.35), "shoulder_r": Vector3(0.5, 0, 0.35),
				"elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.3, 0, 0),
				"hip_l": Vector3(-0.95, 0, 0), "knee_l": Vector3(-0.25, 0, 0),      # pierna de atrás patea arriba
				"hip_r": Vector3(0.55, 0, 0), "knee_r": Vector3(-0.4, 0, 0)}
		"side":
			return _side_kick(rs, 0.0)          # brazo de fuera arriba del todo e inclinado hacia el otro lado
		"aerial":
			# Tronco tumbado hacia delante, brazos lanzados abajo y atrás, pierna de atrás arriba
			return {"spine": Vector3(-1.05, 0.35 * rs, 0), "neck": Vector3(0.45, 0, 0),
				"shoulder_l": Vector3(-0.5, 0, -0.5), "shoulder_r": Vector3(-0.5, 0, 0.5),
				"elbow_l": Vector3(0.4, 0, 0), "elbow_r": Vector3(0.4, 0, 0),
				"hip_l": Vector3(-0.9, 0, -0.3), "knee_l": Vector3(-0.15, 0, 0),
				"hip_r": Vector3(0.35, 0, 0.1), "knee_r": Vector3(-0.2, 0, 0)}
		"gainer":
			return {"spine": Vector3(0.3, 0, 0), "neck": Vector3(0.4, 0, 0),
				"shoulder_l": Vector3(2.9, 0, -0.25), "shoulder_r": Vector3(2.9, 0, 0.25),
				"elbow_l": Vector3(0.1, 0, 0), "elbow_r": Vector3(0.1, 0, 0),
				"hip_r": Vector3(1.6, 0, 0), "knee_r": Vector3(-0.35, 0, 0),         # pierna libre lanzada arriba
				"hip_l": Vector3(-0.2, 0, 0), "knee_l": Vector3(-0.05, 0, 0)}
		"cork", "chutada":
			return _cork_legs(CORK_KICK)
		"twist":
			return {"spine": Vector3(0.2, 0.55 * rs, 0), "neck": Vector3(0.3, 0.3 * rs, 0),
				"shoulder_l": Vector3(2.5, 0, -0.7), "shoulder_r": Vector3(1.7, 0, 0.9),
				"elbow_l": Vector3(0.2, 0, 0), "elbow_r": Vector3(0.6, 0, 0),
				"hip_l": Vector3(-0.1, 0, 0), "hip_r": Vector3(0.4, 0, 0), "knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.5, 0, 0)}
		"kick":
			# Patada giratoria: brazos lanzados hacia el giro, pierna de impulso empujando
			return {"spine": Vector3(-0.15, 0.6 * rs, 0), "neck": Vector3(0.1, 0.4 * rs, 0),
				"shoulder_l": Vector3(1.6, 0, -1.0), "shoulder_r": Vector3(1.2, 0, 1.2),
				"elbow_l": Vector3(0.6, 0, 0), "elbow_r": Vector3(0.6, 0, 0),
				"hip_l": Vector3(-0.1, 0, 0), "knee_l": Vector3(-0.1, 0, 0),
				"hip_r": Vector3(1.2, 0, 0), "knee_r": Vector3(-1.5, 0, 0)}
		"butterfly":
			return {"spine": Vector3(-0.75, 0.6 * rs, 0), "neck": Vector3(0.4, 0, 0),
				"shoulder_l": Vector3(1.5, 0, -1.0), "shoulder_r": Vector3(1.5, 0, 1.0),
				"elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(0.5, 0, 0),
				"hip_l": Vector3(-0.85, 0, -0.2), "knee_l": Vector3(-0.15, 0, 0),
				"hip_r": Vector3(0.3, 0, 0), "knee_r": Vector3(-0.3, 0, 0)}
		"cartwheel", "roundoff":
			# Zancada de entrada: pierna delantera flexionada, brazos arriba, tronco cayendo de lado
			var lean := 0.35 if kind == "cartwheel" else 0.6
			return {"spine": Vector3(-lean, 0, 0.35 * rs), "neck": Vector3(0.2, 0, 0.2 * rs),
				"shoulder_l": Vector3(2.95, 0, -0.15), "shoulder_r": Vector3(2.95, 0, 0.15),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_r": Vector3(0.75, 0, 0), "knee_r": Vector3(-0.7, 0, 0),
				"hip_l": Vector3(-0.45, 0, 0), "knee_l": Vector3(-0.05, 0, 0)}
		"bhs":
			# Flic-flac: tras sentarse, extensión explosiva con brazos atrás-arriba y cabeza atrás
			return {"spine": Vector3(0.5, 0, 0), "neck": Vector3(0.6, 0, 0),
				"shoulder_l": Vector3(3.05, 0, -0.2), "shoulder_r": Vector3(3.05, 0, 0.2),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(-0.3, 0, 0), "hip_r": Vector3(-0.3, 0, 0), "knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.1, 0, 0)}
		"fhs":
			# Paloma: tronco lanzado adelante buscando el suelo con las manos, pierna de atrás pateando
			return {"spine": Vector3(-0.75, 0, 0), "neck": Vector3(-0.15, 0, 0),
				"shoulder_l": Vector3(2.9, 0, -0.15), "shoulder_r": Vector3(2.9, 0, 0.15),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(-0.8, 0, 0), "knee_l": Vector3(-0.1, 0, 0),
				"hip_r": Vector3(0.55, 0, 0), "knee_r": Vector3(-0.45, 0, 0)}
	# Backflip: brazos arriba, pecho y cabeza atrás, piernas estiradas empujando el suelo
	return {"spine": Vector3(0.3, 0, 0), "neck": Vector3(0.45, 0, 0),
		"shoulder_l": Vector3(2.95, 0, -0.25), "shoulder_r": Vector3(2.95, 0, 0.25),
		"elbow_l": Vector3(0.1, 0, 0), "elbow_r": Vector3(0.1, 0, 0),
		"hip_l": Vector3(-0.15, 0, 0), "hip_r": Vector3(-0.15, 0, 0), "knee_l": Vector3(-0.05, 0, 0), "knee_r": Vector3(-0.05, 0, 0)}

## Fases 3-4 · AGRUPACIÓN y ROTACIÓN: forma del cuerpo durante el giro.
func _gather_pose(kind: String, rs: float, ph: float) -> Dictionary:
	match kind:
		"front":
			# Agrupado cerrado, cabeza metida, manos abrazando las espinillas
			return {"spine": Vector3(-0.5, 0, 0), "neck": Vector3(-0.55, 0, 0),
				"hip_l": Vector3(2.0, 0, -0.19), "hip_r": Vector3(1.97, 0, 0.19), "knee_l": Vector3(-2.3, 0, 0), "knee_r": Vector3(-2.26, 0, 0),
				"shoulder_l": Vector3(0.75, 0, 0.12), "shoulder_r": Vector3(0.75, 0, -0.12),
				"elbow_l": Vector3(1.75, 0, 0), "elbow_r": Vector3(1.75, 0, 0)}
		"webster":
			# Mortal adelante a una pierna: tijera, la pierna de atrás llega tarde
			return {"spine": Vector3(-0.5, 0, 0), "neck": Vector3(-0.45, 0, 0),
				"hip_r": Vector3(2.0, 0, 0.05), "knee_r": Vector3(-2.2, 0, 0),
				"hip_l": Vector3(0.6, 0, -0.05), "knee_l": Vector3(-1.9, 0, 0),
				"shoulder_l": Vector3(0.9, 0, 0.1), "shoulder_r": Vector3(0.9, 0, -0.1),
				"elbow_l": Vector3(1.5, 0, 0), "elbow_r": Vector3(1.5, 0, 0)}
		"side":
			# Sideflip real: bola cerrada. Rodillas al pecho, talones a los glúteos, manos
			# agarrando las rodillas y cabeza metida; la pierna de atrás sube primero.
			return {"spine": Vector3(-0.5, 0, 0.15 * rs), "neck": Vector3(-0.4, 0, 0.2 * rs),
				"hip_l": Vector3(2.1, 0, -0.17 + 0.05 * rs), "hip_r": Vector3(2.08, 0, 0.17 + 0.05 * rs),      # rodillas algo abiertas
				"knee_l": Vector3(-2.2, 0, 0), "knee_r": Vector3(-2.2, 0, 0),
				"shoulder_l": Vector3(1.15, 0, 0.18), "shoulder_r": Vector3(1.15, 0, -0.18),
				"elbow_l": Vector3(1.05, 0, 0), "elbow_r": Vector3(1.05, 0, 0)}
		"aerial":
			# Rueda sin manos: tronco carpado, piernas abiertas en el plano del giro, brazos pegados
			return {"spine": Vector3(-1.1, 0, 0), "neck": Vector3(0.45, 0, 0),
				"hip_l": Vector3(0.15, 0, -1.05), "hip_r": Vector3(0.3, 0, 0.9),
				"knee_l": Vector3(-0.2, 0, 0), "knee_r": Vector3(-0.35, 0, 0),
				"shoulder_l": Vector3(0.45, 0, 0.45), "shoulder_r": Vector3(0.45, 0, -0.45),
				"elbow_l": Vector3(1.95, 0, 0), "elbow_r": Vector3(1.95, 0, 0)}
		"gainer":
			# Gainer: tras la patada de la pierna libre en el despegue, agrupado como un backflip
			# normal (las dos rodillas juntas al pecho, no una pierna delante y otra detrás)
			return _gather_pose("back", rs, ph)
		"chutada":
			# Mortal chutado: tras la patada (impulso) es un backflip normal, agrupado
			return _gather_pose("back", rs, ph)
		"cork":
			# Tirabuzón: piernas juntas y casi rectas (eje recto y rápido), brazos cerrados al pecho
			# y la cabeza mirando por encima del hombro hacia el giro
			return {"spine": Vector3(-0.12, 0, 0), "neck": Vector3(0.15, 0.45 * rs, 0),
				"hip_l": Vector3(0.52, 0, 0.07), "hip_r": Vector3(0.58, 0, -0.07),
				"knee_l": Vector3(-0.8, 0, 0), "knee_r": Vector3(-0.9, 0, 0),
				"shoulder_l": Vector3(0.6, 0, 0.6), "shoulder_r": Vector3(0.6, 0, -0.6),
				"elbow_l": Vector3(2.35, 0, 0), "elbow_r": Vector3(2.35, 0, 0)}
		"twist":
			# Mortal con tirabuzón: cuerpo largo para girar rápido sobre el eje largo, pero no
			# rígido: cadera y rodillas un poco flexionadas (natural, y desde ahí agruparse otra
			# vez es inmediato) y brazos cerrados al pecho
			# (piernas algo flexionadas y escalonadas: nada de ir como una tabla)
			# Estirado al 90 % y con las piernas juntas (el 35 % de agrupado con 1 tirabuzón lo
			# añade la forma del tirabuzón en TrickSystem)
			# Cuerpo RECTO (hombros, cadera y pies en línea, nada de "plátano"): el eje inclinado
			# del tirabuzón ya lo da la rotación, no el cuerpo
			# Vivo, no de madera: el tronco se tuerce un poco hacia el giro (hombro que guía), la
			# cabeza busca el giro por encima del hombro, cadera ligeramente carpada, rodillas
			# blandas y brazos envolviendo el pecho de forma asimétrica (uno arriba, otro abajo).
			# Un pequeño vaivén con la fase del giro para que respire. Sin arquear la espalda.
			var br := sin(ph * 2.0)
			return {"spine": Vector3(0.1 + 0.04 * br, 0.22 * rs, 0.05 * rs), "neck": Vector3(0.12, 0.38 * rs, 0.04 * br),
				"hip_l": Vector3(0.28 + 0.05 * br, 0, 0.06), "hip_r": Vector3(0.28 + 0.05 * br, 0, -0.06),
				"knee_l": Vector3(-0.45, 0, 0), "knee_r": Vector3(-0.45, 0, 0),
				"shoulder_l": Vector3(0.62 + 0.18 * rs, 0, 0.5), "shoulder_r": Vector3(0.62 - 0.18 * rs, 0, -0.5),
				"elbow_l": Vector3(2.05 + 0.15 * rs, 0, 0), "elbow_r": Vector3(2.05 - 0.15 * rs, 0, 0)}
		"kick":
			# Giro vertical con brazos cerrados; a mitad de vuelta sale la patada (pierna extendida)
			var kf := sin(ph * 0.5)
			var kick := clampf(kf * 1.4, 0.0, 1.0)
			return {"spine": Vector3(-0.2 - 0.3 * kick, 0, 0.35 * kick * rs), "neck": Vector3(0.15, 0, 0),
				"shoulder_l": Vector3(0.6, 0, 0.55), "shoulder_r": Vector3(0.6, 0, -0.55),
				"elbow_l": Vector3(2.2, 0, 0), "elbow_r": Vector3(2.2, 0, 0),
				"hip_l": Vector3(0.3 + 1.2 * kick, 0, -0.9 * kick), "knee_l": Vector3(-1.2 + 1.05 * kick, 0, 0),
				"hip_r": Vector3(0.9 - 0.5 * kick, 0, 0.05), "knee_r": Vector3(-1.4 + 0.6 * kick, 0, 0)}
		"butterfly":
			# Cuerpo tumbado, patada de tijera continua, brazos a la altura del hombro y flexionados
			var k := sin(ph)
			return {"spine": Vector3(0.15, 0.25 * k, 0), "neck": Vector3(0.4, 0, 0),
				"hip_l": Vector3(-0.15 + 1.05 * k, 0, -0.3), "hip_r": Vector3(-0.15 - 1.05 * k, 0, 0.3),
				"knee_l": Vector3(-0.15 - 0.3 * maxf(0.0, -k), 0, 0), "knee_r": Vector3(-0.15 - 0.3 * maxf(0.0, k), 0, 0),
				"shoulder_l": Vector3(1.35 + 0.35 * k, 0, -0.75), "shoulder_r": Vector3(1.35 - 0.35 * k, 0, 0.75),
				"elbow_l": Vector3(1.1, 0, 0), "elbow_r": Vector3(1.1, 0, 0)}
		"cartwheel":
			# Rueda con apoyo: brazos estirados por encima de la cabeza (al suelo), cuerpo recto
			# en el plano del giro, piernas en straddle amplio
			return {"spine": Vector3(0.0, 0, 0), "neck": Vector3(0.3, 0, 0),
				"shoulder_l": Vector3(3.05, 0, -0.2), "shoulder_r": Vector3(3.05, 0, 0.2),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(0.05, 0, -1.15), "hip_r": Vector3(0.05, 0, 1.15),
				"knee_l": Vector3(-0.05, 0, 0), "knee_r": Vector3(-0.05, 0, 0)}
		"roundoff":
			# Rondada: en la vertical las piernas se juntan y la cadera carpa para el golpe al suelo
			return {"spine": Vector3(-0.35, 0, 0), "neck": Vector3(0.35, 0, 0),
				"shoulder_l": Vector3(3.0, 0, -0.15), "shoulder_r": Vector3(3.0, 0, 0.15),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(0.6, 0, -0.08), "hip_r": Vector3(0.6, 0, 0.08),
				"knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.1, 0, 0)}
		"bhs":
			# Puente en el aire: espalda arqueada, cabeza atrás buscando las manos, piernas juntas
			return {"spine": Vector3(0.75, 0, 0), "neck": Vector3(0.7, 0, 0),
				"shoulder_l": Vector3(3.05, 0, -0.18), "shoulder_r": Vector3(3.05, 0, 0.18),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(-0.45, 0, -0.04), "hip_r": Vector3(-0.45, 0, 0.04),
				"knee_l": Vector3(-0.15, 0, 0), "knee_r": Vector3(-0.15, 0, 0)}
		"fhs":
			# Vuelo extendido y arqueado sobre las manos, piernas ligeramente separadas
			return {"spine": Vector3(0.45, 0, 0), "neck": Vector3(0.6, 0, 0),
				"shoulder_l": Vector3(3.05, 0, -0.18), "shoulder_r": Vector3(3.05, 0, 0.18),
				"elbow_l": Vector3(0.05, 0, 0), "elbow_r": Vector3(0.05, 0, 0),
				"hip_l": Vector3(-0.5, 0, 0), "hip_r": Vector3(-0.15, 0, 0),
				"knee_l": Vector3(-0.1, 0, 0), "knee_r": Vector3(-0.15, 0, 0)}
	# Backflip como en la foto de referencia del usuario: rodillas muy flexionadas (~130°) y algo abiertas, muslo a unos
	# 40° del tronco, espalda larga (no una bola), cabeza en línea con ella y las manos cogiendo la rodilla por delante
	return {"spine": Vector3(-0.4, 0, 0), "neck": Vector3(0.05, 0, 0),
		"hip_l": Vector3(2.0, 0, -0.2), "hip_r": Vector3(1.95, 0, 0.2), "knee_l": Vector3(-2.3, 0, 0), "knee_r": Vector3(-2.22, 0, 0),
		"shoulder_l": Vector3(0.95, 0, -0.35), "shoulder_r": Vector3(0.95, 0, 0.35),
		"elbow_l": Vector3(1.5, 0, 0), "elbow_r": Vector3(1.5, 0, 0)}

## Cork: patada de la pierna de atrás (derecha si cork_side = 1) con los brazos arriba.
const CORK_KICK := {"spine": Vector3(0.22, 0, 0), "neck": Vector3(0.35, 0, 0),
	"shoulder_l": Vector3(2.85, 0, -0.3), "shoulder_r": Vector3(2.85, 0, 0.3),
	"elbow_l": Vector3(0.1, 0, 0), "elbow_r": Vector3(0.1, 0, 0),
	"hip_r": Vector3(2.0, 0, -0.25), "knee_r": Vector3(-0.1, 0, 0), "hip_l": Vector3(0.1, 0, 0), "knee_l": Vector3(-0.1, 0, 0)}
## Chutada: patada al aire con la pierna estirada, pecho fuera (espalda arqueada), brazos abiertos
## hacia atrás y la mirada arriba y a la izquierda; de ahí sale la inclinación del mortal.
const CHUTADA_KICK := {"spine": Vector3(0.45, 0.55, 0), "neck": Vector3(0.55, 0.65, 0),
	"shoulder_l": Vector3(1.5, 0, -1.35), "shoulder_r": Vector3(1.7, 0, 1.25),
	"elbow_l": Vector3(0.25, 0, 0), "elbow_r": Vector3(0.2, 0, 0),
	"hip_r": Vector3(2.3, 0, -0.15), "knee_r": Vector3(-0.05, 0, 0), "hip_l": Vector3(-0.3, 0, 0.05), "knee_l": Vector3(-0.35, 0, 0)}
## Cork: apertura, la pierna de patada baja primero (estirada al suelo), la otra llega después.
const CORK_OPEN := {"hip_r": Vector3(0.05, 0, 0.04), "knee_r": Vector3(-0.08, 0, 0),
	"hip_l": Vector3(0.65, 0, -0.04), "knee_l": Vector3(-0.75, 0, 0),
	"shoulder_l": Vector3(1.4, 0, -0.9), "shoulder_r": Vector3(1.4, 0, 0.9)}

## Intercambia izquierda/derecha según la pierna de patada del cork.
func _cork_legs(v: Dictionary) -> Dictionary:
	if player.cork_side >= 0:
		return v
	var o := {}
	for k in v.keys():
		var n: String = k
		if n.ends_with("_l"):
			n = n.trim_suffix("_l") + "_r"
		elif n.ends_with("_r"):
			n = n.trim_suffix("_r") + "_l"
		var x: Vector3 = v[k]
		o[n] = Vector3(x.x, -x.y, -x.z)
	return o

## Fase 5 · APERTURA: el cuerpo se alarga (frena el giro) y las piernas buscan el suelo.
const OPEN_POSE := {"spine": Vector3(-0.05, 0, 0), "neck": Vector3(0.1, 0, 0),
	"hip_l": Vector3(0.22, 0, -0.05), "hip_r": Vector3(0.18, 0, 0.05), "knee_l": Vector3(-0.22, 0, 0), "knee_r": Vector3(-0.18, 0, 0),
	"shoulder_l": Vector3(0.95, 0, -1.0), "shoulder_r": Vector3(0.95, 0, 1.0),
	"elbow_l": Vector3(0.45, 0, 0), "elbow_r": Vector3(0.45, 0, 0)}

## Fase 5 · APERTURA de los mortales hacia atrás / adelante (ver _trick_pose).
const BACK_OPEN := {"spine": Vector3(-0.18, 0, 0), "neck": Vector3(0.05, 0, 0),
	"hip_l": Vector3(0.62, 0, -0.07), "hip_r": Vector3(0.55, 0, 0.07), "knee_l": Vector3(-0.62, 0, 0), "knee_r": Vector3(-0.55, 0, 0),
	"shoulder_l": Vector3(1.55, 0, -0.55), "shoulder_r": Vector3(1.55, 0, 0.55),
	"elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.35, 0, 0)}
const FRONT_OPEN := {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(-0.1, 0, 0),
	"hip_l": Vector3(0.7, 0, -0.07), "hip_r": Vector3(0.64, 0, 0.07), "knee_l": Vector3(-0.7, 0, 0), "knee_r": Vector3(-0.64, 0, 0),
	"shoulder_l": Vector3(1.75, 0, -0.4), "shoulder_r": Vector3(1.75, 0, 0.4),
	"elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.3, 0, 0)}
const OPEN_KINDS := {"back": BACK_OPEN, "gainer": BACK_OPEN, "chutada": BACK_OPEN, "front": FRONT_OPEN, "webster": FRONT_OPEN, "side": FRONT_OPEN}

## Fase 6 · RECEPCIÓN: piernas flexionadas listas para absorber, brazos delante para equilibrar.
## Justo antes de tocar el suelo las piernas se estiran hacia él (casi rectas, algo adelantadas)
## y el tronco se endereza con los brazos delante para equilibrar; al contacto flexionan.
const LAND_REACH := {"spine": Vector3(-0.08, 0, 0), "neck": Vector3(0.12, 0, 0),
	"hip_l": Vector3(0.42, 0, -0.06), "hip_r": Vector3(0.3, 0, 0.06), "knee_l": Vector3(-0.22, 0, 0), "knee_r": Vector3(-0.3, 0, 0),
	"shoulder_l": Vector3(1.05, 0, -0.45), "shoulder_r": Vector3(0.9, 0, 0.45),
	"elbow_l": Vector3(0.45, 0, 0), "elbow_r": Vector3(0.45, 0, 0)}

func _pre_land(p: Dictionary, k := 1.0) -> void:
	if player.velocity.y >= 0.0:
		return
	var ttg := player.time_to_ground()
	var vy := player.velocity.y
	var cae_en := player.global_position.y + vy * ttg - 0.5 * player.t.gravity * ttg * ttg
	var des := player.takeoff_y - cae_en
	Recepciones.prepara(self, p, Recepciones._s((-des - 0.2) / 0.5), Recepciones._s((des - 0.8) / 1.4), _smooth((lerpf(0.42, 0.32, Recepciones._s((des - 0.8) / 1.4)) - ttg) / 0.18) * _smooth(ttg / 0.05) * k)
	var reach := (1.0 - Recepciones._s((absf(des + 0.3) - 0.5) / 0.5)) * _smooth((0.34 - ttg) / 0.14)            # de 0,34 s a 0,2 s del suelo: piernas abajo
	var absorb := _smooth((0.09 - ttg) / 0.09)           # al contacto: flexiona para amortiguar
	_apply(p, LAND_REACH, reach * (1.0 - absorb) * k)
	_apply(p, RECEPTION if not player.air_kind in ["long", "precision"] else RECEPTION_PIERNAS, absorb * 0.7)

## Lanzándose a un muro (cat leap / salto de brazo): rodillas arriba y brazos al frente buscando
## el borde; ya cerca, los pies se adelantan para apoyarse en la pared.
func _cat_prep(p: Dictionary) -> void:
	if player.air_kind in ["dive", "wall"] or player.state != PlayerController.State.AIR:
		return
	var hv := player.horizontal_velocity()
	if hv.length() < 1.0:
		return
	var dir := hv.normalized()
	var o := player.global_position + Vector3.UP * 1.3
	var hit := player.sensor.ray(o, o + dir * 2.2)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
		return
	var hp: Vector3 = hit.position
	var dtop := player.sensor.ray(hp - (hit.normal as Vector3) * 0.12 + Vector3.UP * 2.0, hp - (hit.normal as Vector3) * 0.12 - Vector3.UP * 1.2)
	if dtop.is_empty():
		return
	var rel := float(dtop.position.y) - player.global_position.y
	if rel < 1.3 or rel > 2.7:
		return                                  # no es un borde al que agarrarse (muy bajo: se pasa; muy alto: no llega)
	var dist := ObstacleSensor.flat(hp - player.global_position).length()
	var w := _smooth((2.2 - dist) / 1.0)
	var near := _smooth((0.9 - dist) / 0.4)
	_apply(p, {"spine": Vector3(-0.15, 0, 0), "neck": Vector3(0.3, 0, 0),
		"shoulder_l": Vector3(2.35, 0, -0.22), "shoulder_r": Vector3(2.35, 0, 0.22),
		"elbow_l": Vector3(0.25, 0, 0), "elbow_r": Vector3(0.25, 0, 0),
		"hip_l": Vector3(1.3, 0, -0.06), "hip_r": Vector3(1.0, 0, 0.06), "knee_l": Vector3(-1.55, 0, 0), "knee_r": Vector3(-1.2, 0, 0)}, w * (1.0 - near))
	_apply(p, {"spine": Vector3(0.05, 0, 0), "neck": Vector3(0.35, 0, 0),
		"shoulder_l": Vector3(2.7, 0, -0.18), "shoulder_r": Vector3(2.7, 0, 0.18),
		"elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.3, 0, 0),
		"hip_l": Vector3(1.0, 0, -0.06), "hip_r": Vector3(0.75, 0, 0.06), "knee_l": Vector3(-1.0, 0, 0), "knee_r": Vector3(-0.8, 0, 0)}, w * near)
	last_phase = "brazo"

const RECEPTION := {"spine": Vector3(-0.3, 0, 0), "neck": Vector3(0.15, 0, 0),
	"hip_l": Vector3(0.8, 0, -0.08), "hip_r": Vector3(0.7, 0, 0.08), "knee_l": Vector3(-1.1, 0, 0), "knee_r": Vector3(-1.0, 0, 0),
	"shoulder_l": Vector3(1.3, 0, -0.55), "shoulder_r": Vector3(1.3, 0, 0.55),
	"elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(0.5, 0, 0)}

## Lo mismo sin mover los brazos: el salto en carrera llega con ellos atrás y los adelanta al ceder las piernas.
const RECEPTION_PIERNAS := {"spine": Vector3(-0.4, 0, 0), "hip_l": Vector3(0.95, 0, -0.08), "hip_r": Vector3(0.9, 0, 0.08),
	"knee_l": Vector3(-0.8, 0, 0), "knee_r": Vector3(-0.75, 0, 0)}

func _apply(p: Dictionary, vals: Dictionary, w: float) -> void:
	if w <= 0.0:
		return
	w = minf(w, 1.0)
	for k in vals.keys():
		p[k] = (p.get(k, Vector3.ZERO) as Vector3).lerp(vals[k], w)      # los tobillos solo están en algunas posturas

## Pose de la rueda capturada para un ángulo del cuerpo (0..2π) y un lado (dir.roll / side).
func cartwheel_pose(angle: float, side: int) -> Dictionary:
	var mp := cartwheel_clip.pose_at(cartwheel_clip.frame_at_pitch(angle))
	return mirror_pose(mp) if float(side) * CARTWHEEL_SIDE < 0.0 else mp

## Pose en espejo (izquierda <-> derecha): se cambian los lados y se invierten los giros en Y y Z.
static func mirror_pose(mp: Dictionary) -> Dictionary:
	var out := {}
	for k in mp.keys():
		var v: Vector3 = mp[k]
		var key := String(k)
		if key.ends_with("_l"):
			key = key.left(-2) + "_r"
		elif key.ends_with("_r"):
			key = key.left(-2) + "_l"
		out[key] = Vector3(v.x, -v.y, -v.z)
	return out

## Mezcla una pose de captura (rotaciones Euler) con peso w; ignora articulaciones que no existan.
func _apply_clip(p: Dictionary, mp: Dictionary, w: float) -> void:
	for k in mp.keys():
		if p.has(k):
			p[k] = (p[k] as Vector3).lerp(mp[k], clampf(w, 0.0, 1.0))

func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Pose de acrobacia por fases: impulso → agrupación → rotación → apertura → recepción.
## Las fases salen del estado físico real del giro (no de una animación fija).
var last_phase := ""          # para pruebas/depuración: fase visible actual
var last_lean := 0.0          # inclinación visible del tronco en el último mortal (pruebas)
var last_kind := ""

func _mocap_for_kind(kind: String) -> MocapClip:
	if kind == "back" and not Settings.backflip_real():
		return null                          # el de captura real es una versión desbloqueable
	if kind == "back" and _back_alt and mocap.has("back_tuck"):
		return mocap["back_tuck"]
	return mocap.get(kind, null)

## Mortal estirado (plancha): cuerpo largo, pecho abierto, piernas juntas y brazos pegados.
## MORTAL A UN PIE. Sale con la patada: la libre sube doblada hacia el hombro, la de apoyo acaba de estirarse y los brazos van
## arriba. Llega con la de apoyo estirada buscando el suelo, y la libre y los brazos atrás, cargados para la patada siguiente.
var _uno_inclina := 0.0                 # tronco echado adelante al caer: deja sitio al muslo libre para irse atrás sin forzar la cadera
func _mortal_un_pie(p: Dictionary, tr: TrickSystem) -> void:
	if not tr.active or tr.style == "cork":
		return
	if tr.un_pie and tr.style == "back" and tr.dir.get("twist", 0) == 0:
		var w := 1.0 - _smooth((tr.air_time - 0.1) / 0.12)
		if w > 0.0:
			var pat := "l" if tr.pie_lado < 0 else "r"
			_apply(p, _patada_un_pie(pat, 1.0), w)
			grab_w *= 1.0 - w
			_force_blend = 60.0
	if player.one_foot_q and player.velocity.y < 0.0:
		var ap := "l" if (player.cork_side > 0 if tr.style == "chutada" else player.lado_recibe() > 0) else "r"          # el lado cambia al caer; de la chutada, sobre la contraria a la que patea
		_separa_piernas(p, ap)
		var w := _smooth(1.0 - (player.time_to_ground() - 0.08) / 0.17)
		if w > 0.0:
			var up := tr.basis * Vector3.UP
			var cae := clampf(atan2(-up.z, up.y), -0.4, 1.3)       # lo que el tronco va echado: la pierna apunta al suelo de verdad
			var q: Dictionary = SkillLibrary.POSES.mortal_uno_toca.duplicate()
			_uno_inclina = w * clampf(UNO_ECHADO - cae, 0.0, UNO_ECHADO)      # si aún viene tumbado del giro, no hace falta más
			cae += _uno_inclina
			var fl := 1.0 - _smooth((player.time_to_ground() - 0.01) / 0.09)      # busca el suelo estirada y toca con la rodilla un pelín flexionada, lista para empujar
			q["hip_l"] = Vector3(cae + 0.12 + 0.12 * fl, 0, 0)
			q["knee_l"] = Vector3(-0.03 - 0.3 * fl, 0, 0)
			q["hip_r"] = Vector3(cae + LIBRE_ATRAS, 0, 0.06)      # muslo horizontal desde la cadera y el pie arriba
			q["knee_r"] = Vector3(-LIBRE_CARGA, 0, 0)
			for br in ["shoulder_l", "shoulder_r"]: q[br] = Vector3(lerpf(-0.8, -1.15, _smooth(1.0 - player.time_to_ground() / 0.2)), 0, q[br].z)      # siguen yéndose atrás hasta tocar
			_apply(p, q if ap == "l" else SkillLibrary.mirror_pose(q), w)
			grab_w *= 1.0 - w
			_recta = maxf(_recta, w * (1.0 - fl))
			_force_blend = maxf(_force_blend, 40.0)
			_barre_libre(p, "r" if ap == "l" else "l", BARRE_ANTES - player.time_to_ground(), cae, LIBRE_ATRAS)

## Un pie: la libre barre de atrás a la patada en un solo gesto que arranca BARRE_ANTES s antes de tocar y no se para al pisar
const BARRE_ANTES := 0.07
const BARRE_T := 0.39
## Ritmo del barrido (0 atrás .. 1 patada): arranca despacio, pasa junto al apoyo y acelera hacia arriba sin frenarse al llegar
func _barrido(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * lerpf(3.0 - 2.0 * x, 1.0, 0.6)
const LIBRE_CARGA := 0.8      # al recibir, la libre está montada arriba: muslo 45° por encima de la horizontal y la espinilla hacia el cielo
const LIBRE_LARGA := 0.25      # al bajar se alarga (sin quedarse rígida) y da el latigazo
const LIBRE_ATRAS := -2.62
const UNO_ECHADO := 1.35       # el tronco se vence para que esa altura salga de la cadera
func _rodilla_libre(e: float, fin: float, recoge: float) -> float:
	return -lerpf(lerpf(LIBRE_CARGA, LIBRE_LARGA, _smooth(e / 0.26)), fin, _smooth((e - 0.5) / 0.5)) - 0.7 * recoge
func _recoge(e: float) -> float:
	return _smooth((e - 0.30) / 0.25) * (1.0 - _smooth((e - 0.6) / 0.4))
## Lo que va echado el tronco hacia delante (rad), sin contar hacia dónde mira
func _echado(b: Basis) -> float:
	var f := b * Vector3.FORWARD
	var u := b * Vector3.UP
	var h := Vector3(f.x, 0, f.z) if u.y > 0.05 else Vector3.FORWARD
	return atan2(u.dot(h.normalized()), u.y)

var _uno_planta := Vector3.INF          # dónde ha pisado la pierna que recibe el ST
func _recibe_uno(st: int) -> bool:
	var si: bool = st == PlayerController.State.SKILL and player.skill.get("postura", "") == "one_foot_mortal" \
		or st == PlayerController.State.GROUND and player.jump_load > 0.0 and player.patea_uno()
	if not si: _uno_planta = Vector3.INF
	return si
## La pierna que patea pasa rozando el suelo, pero nunca toca: como mucho baja hasta `alto`.
func _no_roza(li: String, alto: float) -> void:
	var pe := limb_end(li)
	var falta := alto - pe.y
	if falta > -0.06: _limb_ik(li, pe + Vector3.UP * (falta if falta > 0.06 else (falta + 0.06) * (falta + 0.06) / 0.24), 1.0)
func _echado_uno() -> float:
	return (0.35 if player.carga_uno > 0.0 else 1.1) * (1.0 - _smooth(player.patada_u() / 0.75))      # ya de pie, la vuelve a cargar sin tumbarse
func _libre_atras() -> float:
	return -1.5 if player.carga_uno > 0.0 else LIBRE_ATRAS

func _barre_libre(p: Dictionary, li: String, tau: float, tronco: float, atras: float, w := 1.0) -> void:
	# tronco: lo que va echado hacia delante (rad); la pierna se lleva por su ángulo con el suelo, así no se frena si el tronco se mueve a la vez
	if tau <= 0.0 or w <= 0.0:
		return
	var e := _barrido(tau / BARRE_T)
	var recoge := _recoge(e)      # carga atrás con la pierna larga y solo dobla la rodilla al pasar junto a la de apoyo, para no rozar el suelo
	var z: float = (p["hip_" + li] as Vector3).z * (1.0 - e)
	p["hip_" + li] = (p["hip_" + li] as Vector3).lerp(Vector3(lerpf(atras, 1.9, e) + tronco, 0, z), w)
	p["knee_" + li] = (p["knee_" + li] as Vector3).lerp(Vector3(_rodilla_libre(e, 0.3, recoge), 0, 0), w)
	_force_blend = maxf(_force_blend, 55.0)

## Un pie: aún en el aire, nada más abrirse, la libre empieza a irse atrás desde la cadera mientras la de apoyo va delante
func _separa_piernas(p: Dictionary, ap: String) -> void:
	var w := _smooth(1.0 - (player.time_to_ground() - 0.2) / 0.2)
	if w <= 0.0:
		return
	var li := "r" if ap == "l" else "l"
	p["hip_" + li] = (p["hip_" + li] as Vector3).lerp(Vector3(-0.75, 0, 0.1 if li == "r" else -0.1), w)
	p["knee_" + li] = (p["knee_" + li] as Vector3).lerp(Vector3(-0.5, 0, 0), w)
	p["hip_" + ap] = (p["hip_" + ap] as Vector3).lerp(Vector3(0.55, 0, 0), w)
	p["knee_" + ap] = (p["knee_" + ap] as Vector3).lerp(Vector3(-0.3, 0, 0), w)
	for l in [["l", -1.0], ["r", 1.0]]:      # los brazos ya se van atrás, estirados, a coger impulso
		p["shoulder_" + l[0]] = (p["shoulder_" + l[0]] as Vector3).lerp(Vector3(-0.8, 0, 0.4 * l[1]), w)
		p["elbow_" + l[0]] = (p["elbow_" + l[0]] as Vector3).lerp(Vector3(0.1, 0, 0), w)
	grab_w *= 1.0 - w
	_force_blend = maxf(_force_blend, 40.0 * w)

## La patada con impulso (u: 0 libre y brazos atrás, apoyo flexionado .. 1 rodilla al hombro, brazos arriba, apoyo estirado)
func _patada_un_pie(pat: String, u: float) -> Dictionary:
	var ap := "r" if pat == "l" else "l"
	var pasa := _smooth((u - 0.14) / 0.24) * (1.0 - _smooth((u - 0.5) / 0.42))      # larga atrás; solo al pasar bajo el cuerpo se recoge, para no rozar el suelo
	var emp := _smooth((u - 0.35) / 0.55)
	return {"spine": Vector3(lerpf(-0.22, 0.12, u), 0, 0), "neck": Vector3(lerpf(0.2, 0.25, u), 0, 0),
		"hip_" + pat: Vector3(lerpf(-1.0, 2.25, u), 0, 0), "knee_" + pat: Vector3(lerpf(-LIBRE_LARGA, -0.22, u) - 0.8 * pasa, 0, 0),
		"hip_" + ap: Vector3(lerpf(1.13, -0.18, emp), 0, 0), "knee_" + ap: Vector3(lerpf(-0.96, -0.03, emp), 0, 0),
		"shoulder_l": Vector3(lerpf(-1.2, 2.75, u), 0, -0.35), "shoulder_r": Vector3(lerpf(-1.2, 2.75, u), 0, 0.35),
		"elbow_l": Vector3(0.1 + 0.5 * pasa, 0, 0), "elbow_r": Vector3(0.1 + 0.5 * pasa, 0, 0)}

const PLANCHA := {"spine": Vector3(0.1, 0, 0), "neck": Vector3(0.12, 0, 0),
	"hip_l": Vector3(0.02, 0, 0.02), "hip_r": Vector3(0.02, 0, -0.02), "knee_l": Vector3(-0.12, 0, 0), "knee_r": Vector3(-0.12, 0, 0),
	"shoulder_l": Vector3(0.35, 0, -0.75), "shoulder_r": Vector3(0.35, 0, 0.75),
	"elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.35, 0, 0)}
var _plancha := 0.0
const PATADA_MURO_R := {"hip_r": Vector3(1.45, 0, -0.08), "knee_r": Vector3(-0.06, 0, 0), "hip_l": Vector3(0.75, 0, 0.1), "knee_l": Vector3(-1.75, 0, 0),
	"shoulder_l": Vector3(0.5, 0, -1.15), "shoulder_r": Vector3(-0.5, 0, 1.0), "elbow_l": Vector3(0.5, 0, 0), "elbow_r": Vector3(0.7, 0, 0)}
const PATADA_MURO_L := {"hip_l": Vector3(1.45, 0, 0.08), "knee_l": Vector3(-0.06, 0, 0), "hip_r": Vector3(0.75, 0, -0.1), "knee_r": Vector3(-1.75, 0, 0),
	"shoulder_r": Vector3(0.5, 0, 1.15), "shoulder_l": Vector3(-0.5, 0, -1.0), "elbow_l": Vector3(0.7, 0, 0), "elbow_r": Vector3(0.5, 0, 0)}

func _trick_pose(p: Dictionary, tr: TrickSystem) -> void:
	_postura_mortal(p, tr)
	_mortal_un_pie(p, tr)
	# La plancha entra al dejar el suelo y se deshace para recibir
	var quiere := tr.estirado() if tr.active else 0.0
	_plancha = quiere if tr.air_time < 0.06 else move_toward(_plancha, quiere, 6.0 * get_process_delta_time())
	var w := _plancha * _smooth((tr.air_time - 0.06) / 0.2) * (1.0 - _smooth(1.0 - (player.time_to_ground() - 0.04) / 0.26) if player.velocity.y < 0.0 else 1.0)
	if w > 0.0:
		_apply(p, PLANCHA, w)
		grab_w *= 1.0 - w
	# Patada a la pared de tablas: la última pierna sale estirada, la otra se recoge y los brazos abren para no girar
	var pw: float = player.patada.w
	if pw > 0.0:
		_apply(p, PATADA_MURO_R if player.patada.lado == "r" else PATADA_MURO_L, pw)
		grab_w *= 1.0 - pw
		_force_blend = maxf(_force_blend, 55.0)

var _bisagra_sale := 0.0      # lo que queda de la inclinación desde la cadera con que se despegó
var _endereza := 0.0          # mortal adelante: lo que el cuerpo se adelanta a su giro para abrirse más erguido (rad)
const ENDEREZA := 0.46
var _bisagra_abre := 0.0      # 0 agrupado .. 1 abierto para caer

## Apertura del mortal adelante: saliendo del giro boca arriba, el cuerpo se arquea sacando pecho, las
## piernas se estiran y las puntas de los pies van a buscar el suelo.
const ARCO := {"spine": Vector3(0.5, 0, 0), "neck": Vector3(-0.35, 0, 0),
	"hip_l": Vector3(-0.3, 0, -0.05), "hip_r": Vector3(-0.36, 0, 0.05), "knee_l": Vector3(-0.22, 0, 0), "knee_r": Vector3(-0.32, 0, 0),
	"shoulder_l": Vector3(0.6, 0, -0.7), "shoulder_r": Vector3(0.45, 0, 0.7),
	"elbow_l": Vector3(1.1, 0, 0), "elbow_r": Vector3(1.2, 0, 0)}
## 1 en el aire .. 0 justo antes de tocar: ahí las piernas ceden para recibir.
const CAE_BRAZOS := {"shoulder_l": Vector3(0.42, 0, -0.55), "shoulder_r": Vector3(0.28, 0, 0.55), "elbow_l": Vector3(1.4, 0, 0), "elbow_r": Vector3(1.5, 0, 0)}
func _recibe_mortal(p: Dictionary, w: float) -> void:
	_apply(p, RECEPTION, w)
	_apply(p, CAE_BRAZOS, w)

func _aun_vuela() -> float:
	return _smooth((player.time_to_ground() - 0.02) / 0.08) if player.velocity.y < 0.0 else 1.0

## El arco se hace en los últimos grados del giro y ya ha terminado al llegar a la vertical: ahí queda el
## cuerpo largo, con las piernas buscando el suelo. `tumbado` = lo que se ve echado hacia atrás (rad).
func _arco_giro(tumbado: float) -> float:
	return _smooth((tumbado - 0.12) / 0.46)

func _arquea(p: Dictionary, w: float) -> void:
	if w <= 0.0:
		return
	_apply(p, ARCO, w)
	pies_punta = -0.75 * w
	_force_blend = maxf(_force_blend, 22.0 + 6.0 * w)      # se abre con decisión, no a remolque

var _de_mortal := 0.0         # 1 recién caído de un mortal .. 0: los brazos siguen sueltos al recibir
func _postura_mortal(p: Dictionary, tr: TrickSystem) -> void:
	_de_mortal = 1.0 if trick_kind(tr) in ["back", "front", "side", "gainer", "webster"] else 0.0
	_bisagra_abre = 0.0
	_endereza = 0.0
	var kind := trick_kind(tr)
	var mk := ""
	if tr.air_time < _fv_air:
		# Mortal nuevo: estilo según Ajustes (clásico, capturado o al azar)
		match Settings.flip_anim_style:
			0: _front_mix = false
			1: _front_mix = true
			_: _front_mix = _var_rng.randf() < front_mixamo_chance
		_back_alt = _var_rng.randf() < 0.5
		if fija_captura >= 0: _back_alt = fija_captura == 1
	_fv_air = tr.air_time
	if not tr.all_settled():
		if kind in ["back", "gainer"]:
			mk = "back"
		elif kind == "chutada" and use_mixamo and _front_mix:
			mk = "chutada"
		elif kind == "front" and use_mixamo and _front_mix:
			mk = "front"
		elif kind == "webster" and _front_mix and player.axe_lado == 0:
			mk = "webster"
	if kind in ["butterfly", "kick"] and use_mixamo and _front_mix and butterfly_clip and not tr.all_settled():
		# Giro capturado (patada 360 / mariposa): cuerpo tumbado y piernas en tijera; la forma sigue el progreso del vuelo
		var ttg_b := player.time_to_ground()
		var prog_b := clampf(tr.air_time / maxf(tr.air_time + ttg_b, 0.05), 0.0, 1.0)
		var mp_b := butterfly_clip.pose_at(lerpf(float(butterfly_clip.takeoff), float(butterfly_clip.land), prog_b))
		for k in mp_b.keys():
			if p.has(k):
				p[k] = mp_b[k]
		if player.velocity.y < 0.0 and ttg_b < 0.25:
			_apply(p, RECEPTION, _smooth(1.0 - ttg_b / 0.25))
		grab_w = 0.0
		last_kind = kind
		if tr.air_time < 0.12:
			last_phase = "impulso"
		elif player.velocity.y < 0.0 and ttg_b < 0.12:
			last_phase = "recepcion"
		elif prog_b < 0.5:
			last_phase = "agrupado"
		else:
			last_phase = "apertura"
		mocap_active = kind
		_force_blend = 40.0
		return
	var mc := _mocap_for_kind(mk)
	if mc and absf(tr.total_pitch) < float(maxi(int(tr.goal.get("pitch", 1)), 1)) * TAU - 0.12:
		# Captura real: la forma del cuerpo sigue el giro del mortal (agrupa y abre en el mismo
		# ángulo que el atleta de verdad). En dobles, las primeras vueltas van agrupadas.
		var goal := maxi(int(tr.goal.get("pitch", 1)), 1)
		var tot := absf(tr.total_pitch)
		var prog := 0.0
		if tot < float(goal - 1) * TAU:
			prog = 0.45
		else:
			prog = clampf((tot - float(goal - 1) * TAU) / TAU, 0.0, 1.0)
			if goal == 1 and prog < 0.45 and tr.tuck_amount > 0.0:
				# Agrupado pedido (botón de mortal): se encoge nada más despegar, no a mitad de subida
				prog = lerpf(prog, 0.45 * pow(prog / 0.45, 0.35), clampf(tr.tuck_amount, 0.0, 1.0))
		var mp := mc.pose_at(mc.flight_frame(prog))
		for k in mp.keys():
			p[k] = mp[k]
		# Segunda mitad del giro: la captura deja las piernas al frente con el tronco ya vertical
		# (parece sentado en el aire). Se sacan las piernas hacia el suelo según la inclinación REAL
		# del tronco que se ve: cadera en L mientras va inclinado, piernas rectas bajo el cuerpo
		# al quedar vertical (rodillas apenas flexionadas hasta la recepción)
		var up_m := tr.basis * Vector3.UP
		var lean_m := clampf(atan2(-up_m.z, up_m.y), 0.0, 1.4)
		last_lean = lean_m
		var wo := _smooth((prog - 0.55) / 0.2)
		var arco := 0.0
		if wo > 0.0 and mk == "back":
			for sd in ["l", "r"]:
				var hk: String = "hip_" + sd
				var kk: String = "knee_" + sd
				var hv: Vector3 = p[hk]
				var kv: Vector3 = p[kk]
				p[hk] = hv.lerp(Vector3(0.12 + lean_m * 0.82, 0.0, -0.06 if sd == "l" else 0.06), wo)
				p[kk] = kv.lerp(Vector3(-0.3 - lean_m * 0.18, 0.0, 0.0), wo)
			p["spine"] = (p["spine"] as Vector3).lerp(Vector3(-0.1 - 0.1 * lean_m, 0, 0), wo * 0.6)
		elif mk in ["front", "webster"]:
			# la captura suelta el agrupado boca arriba, con las piernas en tijera: sigue agrupado con ellas juntas hasta abrirse
			arco = _smooth((prog - 0.74) / 0.18)
		# Cerca del suelo pasa a la recepción con las dos piernas (la captura cae a un pie)
		if player.velocity.y < 0.0 and prog > 0.6:
			_recibe_mortal(p, _smooth(1.0 - player.time_to_ground() / 0.25))
		var bola := 0.0
		if mk in ["front", "webster"]:
			bola = _smooth((prog - 0.3) / 0.16) * (1.0 - _smooth((prog - 0.7) / 0.17))
			_apply(p, _gather_pose("front", 1.0, 0.0), bola)
			var junta := _smooth((prog - 0.3) / 0.16)
			for par in ["hip_", "knee_"]:
				var iz: Vector3 = p[par + "l"]
				var de: Vector3 = p[par + "r"]
				var med := (iz.x + de.x) * 0.5
				p[par + "l"] = Vector3(lerpf(iz.x, med + 0.04, junta), iz.y, iz.z)
				p[par + "r"] = Vector3(lerpf(de.x, med - 0.04, junta), de.y, de.z)
			_endereza = 1.08 * ENDEREZA * _smooth((prog - 0.36) / 0.38) * (1.0 - _smooth((prog - 0.64) / 0.2)) * clampf(-atan2(-up_m.z, up_m.y), 0.0, 1.8)
		else:
			# las capturas hacia atrás y de lado llegan al agrupado con la rodilla a medio doblar: se cierra
			var cierra := _smooth((prog - 0.2) / 0.15) * (1.0 - _smooth((prog - 0.5) / 0.18))
			for kk in ["knee_l", "knee_r"]:
				var kv: Vector3 = p[kk]
				p[kk] = Vector3(lerpf(kv.x, minf(kv.x, -2.2), cierra), kv.y, kv.z)
		if arco > 0.0:
			var tumb := -atan2(-up_m.z, up_m.y) - _endereza
			_apply(p, LAND_REACH, arco * (1.0 - _arco_giro(tumb)) * _aun_vuela())
			_apply(p, CAE_BRAZOS, arco * (1.0 - _arco_giro(tumb)))
			_arquea(p, arco * _arco_giro(tumb) * _aun_vuela())
		grab_w = 0.0                         # las manos ya van donde las llevaba el atleta
		_bisagra_abre = _smooth((prog - 0.55) / 0.25) * (1.0 - bola)
		grab_w = bola
		# Fases del mortal (mismas que la versión clásica): impulso, agrupado, apertura, recepción
		last_kind = kind
		if tr.air_time < 0.12:
			last_phase = "impulso"
		elif player.velocity.y < 0.0 and player.time_to_ground() < 0.12:
			last_phase = "recepcion"
		elif prog > 0.55:
			last_phase = "apertura"
		else:
			last_phase = "agrupado"
		mocap_active = kind
		_force_blend = 60.0
		return
	var ax := tr.primary_axis()
	var s: int = tr.dir.get(ax, 1)
	var rs := float(tr.dir.get("roll", 0)) if kind in ["side", "aerial", "cartwheel", "roundoff"] else float(tr.dir.get("twist", 0))
	if rs == 0.0:
		rs = float(tr.dir.get("spin", 1))
	var period := tr.twist_period if ax == "twist" else TAU
	var prog: float = absf(tr.total.get(ax, 0.0))
	var goal_turns := maxi(int(tr.goal.get(ax, 1)), 1)
	# Agrupación: empieza en cuanto termina el impulso; manteniendo el dedo es inmediata y más cerrada.
	var early := kind in ["side", "back", "front", "gainer", "cartwheel", "roundoff", "bhs", "fhs"]
	# (mortales de suelo: se encoge nada más despegar, a las ~0,07 s ya va en bola)
	var gather := _smooth((tr.air_time - (0.01 if early else 0.06)) / (0.06 if tr.tucked or tr.shape_tuck or early else 0.1))
	# Apertura: al acercarse la última vuelta pedida (sin mantener) el cuerpo se alarga y frena.
	var open := 0.0
	if tr.all_settled():
		open = 1.0
	elif tr.spotting or not (tr.tucked or tr.shape_tuck):
		var next_stop := (floorf(prog / period + 0.0001) + 1.0) * period
		if next_stop >= goal_turns * period - 0.001 or tr.spotting:
			# Se abre solo en el último tramo de la vuelta (~290°-330°): agrupado durante casi todo el giro
			# Mortales hacia atrás: se abren antes (~230°-290°), como un atleta que ve el suelo y saca
			# las piernas; si siguiera agrupado boca abajo parecería sentado en el aire
			var back_like := kind in ["back", "gainer", "chutada"]
			var o0 := 0.36 if back_like else (0.13 if kind == "side" else (0.4 if kind in OPEN_KINDS else 0.2))
			open = _smooth((period * o0 - (next_stop - prog)) / (period * (0.17 if back_like else (0.15 if kind == "side" else 0.25 if kind in OPEN_KINDS else 0.11))))
	if not tr.all_settled() and kind in ["back", "front", "side", "gainer"]:
		# en los saltos altos la vuelta es lenta: se abre cuando ya llega el suelo, no a media caída
		open = minf(open, _smooth((0.46 - player.time_to_ground()) / 0.18))
	var imp := _smooth(1.0 - tr.air_time / (0.06 if early else 0.13))
	if tr.takeoff_kind == "vault" and kind in ["back", "gainer"]:
		# Mortal que sale del apoyo de un vault (kong gainer): ya viene agrupado de las manos,
		# sin estirarse con los brazos arriba como en un despegue desde el suelo
		imp = 0.0
		gather = maxf(gather, 0.8)
		pies_punta = -PIES_KONG * (1.0 - _smooth((tr.air_time - 0.12) / 0.2))
	var ttg := player.time_to_ground()
	var rec := 0.0
	# Giro que aún falta hasta la vertical (rad): mientras el cuerpo siga inclinado las piernas
	# apuntan al suelo; la recepción (cadera y rodillas flexionadas) llega al estar casi vertical.
	# Si no, con el cuerpo aún tumbado hacia atrás la cadera flexionada lo deja "sentado" en el aire.
	var rem_r := clampf(goal_turns * period - prog, 0.0, 1.4) if ax in ["pitch", "roll"] else 0.0
	# Inclinación REAL del tronco hacia delante (rad, + = pecho hacia el suelo), de la rotación que
	# se ve en pantalla. El contador de grados del mortal y el giro visible pueden no ir a la par
	# (asistencias, frenada de la mirada): las piernas se colocan según lo que se ve, nunca según
	# el contador. Así con el tronco ya vertical las piernas van rectas bajo el cuerpo (no "sentado").
	var up_b := tr.basis * Vector3.UP
	var lean := atan2(-up_b.z, up_b.y)
	last_lean = lean
	var back_style := tr.style in ["back", "chutada", "cork"]
	if back_style and ax == "pitch":
		rem_r = clampf(lean, 0.0, 1.4) if open > 0.0 else rem_r
	if open >= 0.99 and player.velocity.y < 0.0:
		rec = _smooth(1.0 - ttg / (0.3 if kind in OPEN_KINDS else 0.24))   # las rodillas se preparan antes de tocar
		rec *= clampf(1.0 - rem_r / 0.45, 0.0, 1.0)

	_bisagra_abre = maxf(open, _smooth((0.34 - player.time_to_ground()) / 0.16) if player.velocity.y < 0.0 else 0.0)      # el lateral se abre tarde: llega ya con la espalda larga
	var ph := absf(tr.total_spin) * 2.0 + tr.air_time * 9.0
	if kind == "kick":
		ph = absf(tr.total_twist)
	var g := _gather_pose(kind, rs, ph)
	if player.axe_lado < 0 and kind == "webster": g = SkillLibrary.mirror_pose(g)
	var alcanza := 1.0
	if kind == "webster":
		# la tijera es solo para despegar a una pierna: la de atrás alcanza a la otra y se agrupan juntas
		alcanza = _smooth((prog / TAU - 0.12) / 0.22)
		if tr.sin_fuerza != 0.0 and tr.sin_giro:
			alcanza = _smooth(tr.air_time / 0.25)
		var junto := _gather_pose("front", rs, ph)
		for k in junto:
			g[k] = (g.get(k, Vector3.ZERO) as Vector3).lerp(junto[k], alcanza)
	# Base abierta → agrupado → impulso (inicio) → recepción (final)
	_apply(p, OPEN_POSE, 1.0)
	if kind == "butterfly":
		_apply(p, g, 1.0 - open * 0.6)       # la tijera sigue hasta casi aterrizar
	else:
		_apply(p, g, gather * (1.0 - open))
		if kind in ["back", "gainer"] and g.has("knee_l"):
			# Al agruparse las rodillas suben primero (al pecho) y la cadera las sigue: nunca un
			# instante con las piernas estiradas al frente y el tronco tumbado (parecería sentado)
			var kg := _smooth(gather * 1.8) * (1.0 - open)
			for kk in ["knee_l", "knee_r"]:
				var kv: Vector3 = p[kk]
				p[kk] = Vector3(minf(kv.x, lerpf(kv.x, (g[kk] as Vector3).x, kg)), kv.y, kv.z)
		if kind in ["twist", "cork"] and tr.tuck_amount > 0.01:
			# Botón de mortal durante un tirabuzón: se agrupa (rodillas al pecho) para ganar
			# velocidad de mortal; al girar con GIRO vuelve a estirarse
			var bk: String = {"front": "front", "side": "side"}.get(tr.style, "back")
			var gp := _gather_pose(bk, rs, ph)
			var tw_w := tr.tuck_amount
			if tr.style == "side":
				tw_w = _smooth((tr.tuck_amount - 0.2) / 0.3)      # sideflip con un poco de giro: la misma bola cerrada
			elif not tr.tucked:
				# Forma del CORK (1 tirabuzón, 50 %): como el atleta real, brazos cruzados al pecho,
				# cadera doblada ~90° y rodillas ~95°, piernas juntas y pies unidos. Con más de 1
				# tirabuzón (20 %) queda casi estirado. Postura propia: escalar la bola no se veía.
				gp = {"spine": Vector3(-0.22, 0, 0), "neck": Vector3(-0.25, 0, 0),
					"hip_l": Vector3(1.55, 0, 0.1), "hip_r": Vector3(1.55, 0, -0.1),
					"knee_l": Vector3(-1.65, 0, 0), "knee_r": Vector3(-1.65, 0, 0)}
				# 50 % (1 tirabuzón) → postura completa del cork; 20 % (más de 1) → estirado
				tw_w = _smooth((tr.tuck_amount - 0.2) / 0.3)
			_apply(p, gp, tw_w * gather * (1.0 - open))
		# Vuelta completada: se abre estirando las piernas hacia el suelo (no se queda "sentado"
		# en el aire); las rodillas solo se flexionan justo antes de tocar el suelo (RECEPTION).
	if kind in OPEN_KINDS and open > 0.0:
		# Apertura de verdad (no un tablón): las piernas se estiran hacia el suelo sin bloquear
		# las rodillas, la cadera queda algo flexionada y los brazos salen de las espinillas hacia
		# delante y a los lados para frenar el giro y equilibrar
		_apply(p, OPEN_KINDS[kind], open * (1.0 - rec))
	if open > 0.0 and rem_r > 0.0 and tr.style in ["back", "chutada", "cork"]:
		# Mortal hacia atrás abriéndose: en el último cuarto de vuelta el TRONCO VA INCLINADO HACIA
		# DELANTE (pecho hacia el suelo) y se va enderezando. Para que las piernas caigan rectas al
		# suelo la cadera se flexiona lo que falta de giro (forma de "L", rodillas casi estiradas):
		# los pies van bajo el cuerpo. Extenderla dejaría el cuerpo como una tabla boca abajo y
		# seguir agrupado lo dejaría sentado en el aire.
		var wl := open * (1.0 - rec)
		for sd in ["l", "r"]:
			var hk: String = "hip_" + sd
			var kk: String = "knee_" + sd
			var hv: Vector3 = p[hk]
			var kv: Vector3 = p[kk]
			p[hk] = Vector3(lerpf(hv.x, 0.12 + rem_r * 0.82, wl), hv.y, hv.z)
			# (las rodillas se estiran a la vez que la cadera, no antes: con la cadera doblada y las piernas rectas el cuerpo hacía una "A")
			p[kk] = Vector3(lerpf(kv.x, -0.3 - rem_r * 0.18 - 1.25 * _smooth((rem_r - 0.3) / 0.8), wl), kv.y, kv.z)
		p["spine"] = (p["spine"] as Vector3) - Vector3(0.1 * rem_r * wl, 0, 0)
	elif open > 0.0 and rem_r > 0.0 and tr.style == "front":
		# Mortal adelante: el cuerpo va inclinado hacia delante; la cadera flexiona lo justo para
		# llevar los pies bajo el cuerpo (no quedan detrás)
		var wf := open * (1.0 - rec)
		for sd in ["l", "r"]:
			var hk: String = "hip_" + sd
			var fv: Vector3 = p[hk]
			p[hk] = Vector3(lerpf(fv.x, maxf(fv.x, 0.3 + rem_r * 0.6), wf), fv.y, fv.z)
	var sale := _impulse_pose(kind, rs)
	if player.axe_lado != 0 and kind == "webster": sale = SkillLibrary.POSES["axe_sale"] if player.axe_lado > 0 else SkillLibrary.mirror_pose(SkillLibrary.POSES["axe_sale"])
	_apply(p, sale, imp)
	var chut := 0.0
	if kind == "chutada":
		# Primer tercio del mortal: la patada y el pecho fuera; después se agrupa
		chut = _smooth(1.0 - prog / (TAU * 0.16)) * (1.0 - rec) * (1.0 - imp)
		_apply(p, _cork_legs(CHUTADA_KICK), chut)
		# Giro de cintura en el despegue: los hombros van por delante de la cadera mientras el cuerpo
		# gira los 45°, y la cintura se recoloca al terminar el giro
		var tw_k := clampf(tr.air_time / TrickSystem.CHUTADA_TURN_TIME, 0.0, 1.0)
		p.spine.y += 0.45 * float(player.cork_side) * sin(PI * tw_k)
	elif kind == "side":
		# Batida del sideflip: la cabeza cae hacia delante, la pierna de atrás sube abierta y los
		# brazos se abren; pasado el primer cuarto de vuelta se agrupa
		chut = _smooth(1.45 - prog / (TAU * 0.26)) * (1.0 - rec) * (1.0 - open)
		_apply(p, _side_kick(rs, clampf(prog / (TAU * 0.24), 0.0, 1.0)), chut)
		# Recibe un pie y luego el otro: la pierna de delante baja estirada a buscar el suelo y la otra llega detrás
		var baja := open * (1.0 - 0.45 * rec)
		var p1 := "l" if rs > 0.0 else "r"
		var p2 := "r" if rs > 0.0 else "l"
		_apply(p, {"hip_" + p1: Vector3(0.66, 0, (0.12 if p1 == "r" else -0.12)), "knee_" + p1: Vector3(-0.3, 0, 0),
			"hip_" + p2: Vector3(0.05, 0, (0.42 if p2 == "r" else -0.42)), "knee_" + p2: Vector3(-1.15, 0, 0),
			"spine": Vector3(-0.5, 0, 0.12 * rs)}, baja)
	# Mirada: al final del giro la cabeza busca el suelo (atrás en los mortales hacia atrás, el
	# mentón abajo en los de delante) y se endereza al recibir
	var spot := open * (1.0 - rec)
	if kind in ["back", "gainer", "cork", "chutada", "twist", "bhs", "roundoff"]:
		p.neck.x += 0.38 * spot
	elif kind in ["front", "webster", "fhs", "aerial", "side"]:
		p.neck.x -= 0.32 * spot
	_recibe_mortal(p, rec)
	if kind in ["front", "webster"]:
		_endereza = ENDEREZA * _smooth((prog / TAU - float(goal_turns - 1) - 0.36) / 0.38) * (1.0 - _smooth((prog / TAU - float(goal_turns - 1) - 0.64) / 0.2)) * clampf(-lean, 0.0, 1.8)
		var va := open * _aun_vuela()
		_apply(p, LAND_REACH, va * (1.0 - _arco_giro(-lean - _endereza)))
		_apply(p, CAE_BRAZOS, open * (1.0 - _arco_giro(-lean - _endereza)))
		_arquea(p, va * _arco_giro(-lean - _endereza))
	# Agrupado de verdad: las manos agarran las espinillas mientras el cuerpo está cerrado
	if kind in GRAB_KINDS or kind == "webster":
		grab_w = (alcanza if kind == "webster" else 1.0) * clampf(gather * (1.0 - open) * (1.0 - imp) * (1.0 - rec) * (1.0 - chut), 0.0, 1.0)
	elif kind in ["twist", "cork"] and tr.dir.get("twist", 0) != 0:
		# Mientras gira el tirabuzón los brazos se cierran cruzados sobre el pecho (gira más rápido);
		# se abren al terminar el giro para aterrizar
		var twisting := 0.0 if tr.settled.get("twist", true) else 1.0
		var pre := 0.0
		if kind == "cork":
			# Antes de cerrar el giro: patada arriba, brazos arriba, cadera que sube (inversión)
			pre = clampf(1.0 - absf(float(tr.total.get("twist", 0.0))) / 0.35, 0.0, 1.0) * twisting
			_apply(p, _cork_legs(CORK_KICK), pre * (1.0 - rec))
			# Apertura: se separan los brazos y baja primero la pierna de patada para frenar
			_apply(p, _cork_legs(CORK_OPEN), open * (1.0 - rec))
		wrap_w = clampf(gather * (1.0 - imp) * (1.0 - rec) * (1.0 - pre) * maxf(twisting, 1.0 - open), 0.0, 1.0)
		if kind == "twist":
			# Piernas juntas durante todo el vuelo (también en el impulso), iguales y sin escalonar;
			# solo se separan para recibir
			var lt := clampf((1.0 - rec) * maxf(gather, 1.0 - imp * 0.5), 0.0, 1.0)
			var hl: Vector3 = p.get("hip_l", Vector3.ZERO)
			var hr: Vector3 = p.get("hip_r", Vector3.ZERO)
			var hx := (hl.x + hr.x) * 0.5
			p["hip_l"] = Vector3(lerpf(hl.x, hx, lt), lerpf(hl.y, 0.0, lt), lerpf(hl.z, 0.17, lt))
			p["hip_r"] = Vector3(lerpf(hr.x, hx, lt), lerpf(hr.y, 0.0, lt), lerpf(hr.z, -0.17, lt))
			var kl: Vector3 = p.get("knee_l", Vector3.ZERO)
			var kr: Vector3 = p.get("knee_r", Vector3.ZERO)
			var kx := (kl.x + kr.x) * 0.5
			p["knee_l"] = Vector3(lerpf(kl.x, kx, lt), kl.y, kl.z)
			p["knee_r"] = Vector3(lerpf(kr.x, kx, lt), kr.y, kr.z)
			# Agrupado: las manos pasan del pecho a las espinillas
			var tk := tr.tuck_amount * gather * (1.0 - open) * (1.0 - imp) * (1.0 - rec)
			if tr.style == "side":                        # agarrado a las espinillas, no con los brazos cruzados
				var bola := _smooth((tr.tuck_amount - 0.2) / 0.3)
				grab_w = bola * clampf(gather * (1.0 - open) * (1.0 - imp) * (1.0 - rec), 0.0, 1.0)
				wrap_w *= 1.0 - bola
			elif tr.tucked:
				grab_w = clampf(tk, 0.0, 1.0)
				wrap_w *= 1.0 - tr.tuck_amount
			# (medio agrupado por la forma del tirabuzón: los brazos siguen cruzados al pecho)
		pies_punta = maxf(pies_punta, TOB_TIRA * wrap_w)
		_una_atras(p, rs, rec)
	_patada_y_medio(p)
	if player.one_foot_q and player.velocity.y < 0.0:
		# Va a caer a un pie: una pierna baja a buscar el suelo y la otra se queda recogida detrás
		var ck: bool = tr.active and tr.style == "cork"
		var ap := "l" if (player.cork_side > 0 if ck else player.lado_recibe() > 0) else "r"        # (el lado alterna; el cork, sobre la contraria a la que patea)
		if ck:
			# Acabado el tirabuzón, la de apoyo se estira hacia el suelo y la libre se queda atrás, cargada para la patada
			_separa_piernas(p, ap)
			var wc := _smooth(1.0 - (player.time_to_ground() - 0.08) / 0.18)
			var up := tr.basis * Vector3.UP
			var cae := clampf(atan2(-up.z, up.y), -0.4, 1.3)
			_uno_inclina = wc * clampf(UNO_ECHADO - cae, 0.0, UNO_ECHADO)
			cae += _uno_inclina
			var q: Dictionary = SkillLibrary.POSES.cork_toca.duplicate()
			var fl := 1.0 - _smooth((player.time_to_ground() - 0.01) / 0.09)
			q["knee_l"] = Vector3(-0.03 - 0.3 * fl, 0, 0)
			q["knee_r"] = Vector3(-LIBRE_CARGA, 0, 0)
			for br in ["shoulder_l", "shoulder_r"]: q[br] = Vector3(lerpf(-0.8, -1.15, _smooth(1.0 - player.time_to_ground() / 0.2)), 0, q[br].z)      # siguen yéndose atrás hasta tocar
			q["hip_l"] = Vector3(cae + 0.05 + 0.12 * fl, 0, 0)                 # la de apoyo apunta al suelo; la libre, estirada atrás a la altura de la cadera
			q["hip_r"] = Vector3(cae + LIBRE_ATRAS, 0, 0.12)
			_apply(p, q if ap == "l" else SkillLibrary.mirror_pose(q), wc)
			_recta = maxf(_recta, wc * (1.0 - fl))
			_barre_libre(p, "r" if ap == "l" else "l", BARRE_ANTES - player.time_to_ground(), cae, LIBRE_ATRAS)
	last_kind = kind
	if imp > 0.5:
		last_phase = "impulso"
	elif rec > 0.3:
		last_phase = "recepcion"
	elif open > 0.5:
		last_phase = "apertura"
	elif gather > 0.6:
		last_phase = "agrupado"
	else:
		last_phase = "agrupando"

## MORTAL ATRÁS CON TIRABUZÓN (360, cork; con más de una vuelta no se encoge): sale estirado con las piernas juntas; al cuarto de vuelta (cuerpo tumbado) ya va encogido; cuando
## quedan pocos grados estira las piernas por delante, doblando la cadera, para buscar el suelo con los pies. La cabeza va
## por delante del giro y en cuanto puede busca con la mirada el sitio donde va a caer.
var _una_w := 0.0
var _inclina := 0.0                      # tronco echado hacia el suelo al abrirse de varios tirabuzones (rad)
var _carga_br := 0.0                     # y brazos atrás, cargados para el siguiente impulso
var _una_t := 0.0
var _cierra := 0.0                      # las piernas se cierran de golpe tras la patada
var _recta := 0.0                       # piernas de verdad estiradas (sin la flexión mínima de los saltos)
var _una_n := 1.0                       # vueltas de tirabuzón
var _una_mira := Vector2.ZERO           # cuello: giro y altura
const CUELLO_GIRO := 1.05
## Centro de gravedad real de la postura (pesos por segmento de un cuerpo humano).
func masa() -> Vector3:
	var cad := ((joints.hip_l as Node3D).global_position + (joints.hip_r as Node3D).global_position) * 0.5
	var hom := ((joints.shoulder_l as Node3D).global_position + (joints.shoulder_r as Node3D).global_position) * 0.5
	var sube := (hom - cad).normalized()
	var c := cad * 0.142 + (cad.lerp(hom, 0.6)) * 0.355 + (hom + sube * 0.2) * 0.081
	for sd in ["l", "r"]:
		var h := (joints["hip_" + sd] as Node3D).global_position
		var k := joints["knee_" + sd] as Node3D
		var s := (joints["shoulder_" + sd] as Node3D).global_position
		var e := joints["elbow_" + sd] as Node3D
		c += h.lerp(k.global_position, 0.43) * 0.1 + k.global_transform * Vector3(0, -0.24, 0) * 0.061
		c += s.lerp(e.global_position, 0.45) * 0.028 + e.global_transform * Vector3(0, -0.16, 0) * 0.022
	return c

## En el aire nada empuja al cuerpo: es su centro de gravedad el que sigue la parábola del salto, no la cadera. Girando sobre
## la cadera, con el tronco boca abajo el cuerpo entero se hundía a mitad del mortal.
var _centro := Vector3.ZERO
var _centro_w := 0.0
var _centro_mano := false
func _gira_en_centro(st: int, dt: float) -> void:
	var tr := player.tricks
	var ax := "pitch" if tr.dir.pitch != 0 else "roll"
	var c := masa() - pivot.global_position
	if st == PlayerController.State.VAULT:               # mortal desde un apoyo de manos: el centro parte de donde lo dejan las manos
		_centro_mano = true
	if st != PlayerController.State.AIR or tr.sin_fuerza != 0.0:
		_centro_w = 0.0
		if st != PlayerController.State.VAULT: _centro_mano = false
		return
	if _centro_mano and tr.active and tr.dir[ax] != 0:   # recoger las piernas no levanta el cuerpo: sube solo lo que da el empuje
		var u := absf(float(tr.total[ax])) / (TAU * maxf(float(tr.goal[ax]), 1.0))
		if not _dry: _centro_w = 1.0 - smoothstep(0.55, 1.0, u)
		pivot.global_position += (global_position + _centro - masa()) * _centro_w * smoothstep(0.03, 0.16, player.time_to_ground())
		return
	if not tr.active or tr.dir[ax] == 0:                 # el truco acaba en el aire: vuelve a su sitio sin tirón
		if not _dry:
			_centro_w = move_toward(_centro_w, 0.0, dt * 8.0)
		pivot.global_position += (_centro - c) * _centro_w
		return
	var v := absf(float(tr.total[ax])) / (TAU * maxf(float(tr.goal[ax]), 1.0))
	if v < 0.03:
		_centro = c
		_centro_w = 0.0
		return
	var w := smoothstep(0.03, 0.09, v) * (1.0 - smoothstep(0.82, 1.0, v)) * smoothstep(0.03, 0.16, player.time_to_ground())
	if not _dry:
		_centro_w = move_toward(_centro_w, w, dt * (12.0 if w > _centro_w else 7.0))
	pivot.global_position += (_centro - c) * _centro_w

const TOB_TIRA := 0.16                  # rad: en los tirabuzones los tobillos van sueltos, algo flexionados, no de puntillas
var _una_est := -1.0                    # 0 encogido · 1 estirado durante el tirabuzón
func _una_atras(p: Dictionary, rs: float, rec: float) -> void:
	var tr := player.tricks
	if tr.air_time < _una_t or tr.air_time < 0.03:
		_una_w = 1.0 if tr.vueltas_atras() > 0.0 else 0.0
		_una_mira = Vector2(0.0, 0.25)
		_una_est = -1.0
		_una_t = tr.air_time
	var dt := maxf(tr.air_time - _una_t, 0.0)
	var n := tr.vueltas_atras()
	if n > 0.0:
		_una_n = n
	_una_t = tr.air_time
	if n == 0.0:
		prieto = move_toward(prieto, 0.0, dt * 8.0)
	_una_w = move_toward(_una_w, 1.0 if n > 0.0 else 0.0, dt * (30.0 if tr.air_time < 0.12 else 9.0))
	if _una_w <= 0.0:
		return
	var u := absf(tr.shown_twist()) / TAU
	var vuelta := absf(tr.total_pitch) / TAU
	var enc := _smooth((vuelta - 0.09) / 0.12)       # tumbado (un cuarto de vuelta) ya va encogido
	var gira2 := _smooth((_una_n - 1.15) / 0.2)
	# con más de un tirabuzón va estirado todo el vuelo; si el pulgar pide encogido (arriba) o estirado (abajo), manda él
	var quiere := gira2 if tr.forma == 0 else (1.0 if tr.forma < 0 else 0.0)
	_una_est = quiere if _una_est < 0.0 else move_toward(_una_est, quiere, dt * (40.0 if vuelta < 0.2 else 8.0))      # al salir se decide ya: nada de encoger y volver a estirar
	enc *= 1.0 - _una_est
	var tramo := clampf(_una_n, 1.0, 3.0)            # si gira más rápido, se abre con más vuelta por delante: el mismo tiempo
	var fin := _smooth((0.27 * tramo - (_una_n - u)) / (0.18 * tramo))
	enc *= 1.0 - fin
	var est := 1.0 - maxf(enc, fin)
	prieto = move_toward(prieto, _una_est * (1.0 - fin), dt * 8.0)
	var w := _una_w * (1.0 - rec)
	# hacia dónde cae el suelo visto desde el cuerpo: ahí apuntan las piernas al abrirse
	var ab := tr.basis.inverse() * Vector3.DOWN
	var cad := clampf(atan2(-ab.z, maxf(-ab.y, 0.05)) + 0.34, 0.4, 1.4)
	var hip := (-0.06 + 0.42 * _una_est) * est + 1.75 * enc + cad * fin
	var rod := (-0.05 - 0.6 * _una_est) * est - 1.95 * enc - 0.14 * fin
	var q := {"spine": Vector3((0.1 - 0.2 * _una_est) * est - 0.3 * enc - 0.16 * fin, 0.2 * rs * (est + enc), 0)}
	for sd in ["l", "r"]:
		var z := 0.07 if sd == "l" else -0.07
		# varias vueltas: un pie se monta sobre el otro, pegados al eje
		var cruza := _una_est * est * (1.0 if (sd == "l") == (rs > 0.0) else -1.0)
		q["hip_" + sd] = Vector3(hip + 0.06 * cruza, 0, z * (1.0 - fin) + (0.03 if sd == "l" else -0.03) * _una_est * est)
		q["knee_" + sd] = Vector3(rod - 0.05 * cruza, 0, 0)
	_recta = 0.3 * _una_est * est * w
	if tr.patada():
		# A una pierna: la libre pega la patada hacia arriba (de ahí sale el giro), la otra empuja el suelo y la alcanza en el aire
		# (con varias vueltas sube pegada al tronco, hacia el hombro; el giro arranca después y es la de atrás la que sube a juntarse: si no, el giro la barre de lado)
		var chuta := 1.0 - _smooth((vuelta - lerpf(0.13, 0.15, gira2)) / lerpf(0.15, 0.04, gira2))
		_recta = maxf(_recta, chuta * _una_w)
		# se juntan arriba y ahí se quedan: es el cuerpo el que pasa por debajo, y la cadera se abre justo lo que él se invierte.
		# (si se estiran con el tronco aún tumbado, los pies caen y tienen que volver a subir)
		var arriba := maxf(deg_to_rad(122.0) - TAU * vuelta, 0.0)
		var junta := gira2 * _smooth((vuelta - 0.14) / 0.05)
		_cierra = gira2 * _una_w * float(vuelta > 0.13 and vuelta < 0.4)
		if vuelta < 0.3:
			_force_blend = 60.0                          # latigazo: la pierna no llega tarde
		var pat := "l" if tr.un_pie and tr.pie_lado < 0 else "r"      # patea la libre; la de apoyo es la que ha recibido
		var apo := "r" if pat == "l" else "l"
		q["hip_" + pat] = (q["hip_" + pat] as Vector3).lerp(Vector3(lerpf(2.05, 2.25, gira2), 0, 0.0), chuta)
		q["knee_" + pat] = (q["knee_" + pat] as Vector3).lerp(Vector3(lerpf(-0.75, lerpf(-1.2, -0.7, gira2), _smooth(vuelta / 0.09)), 0, 0), chuta)      # sube con la rodilla doblada
		q["hip_" + apo] = (q["hip_" + apo] as Vector3).lerp(Vector3(-0.22, 0, 0.0), chuta * (1.0 - enc))
		q["knee_" + apo] = (q["knee_" + apo] as Vector3).lerp(Vector3(-0.03, 0, 0), chuta * (1.0 - enc))
		# el cuerpo ya gira bajo ellas: lo que la cadera dobla va pasando de delante al costado y las piernas siguen apuntando a
		# la diagonal en vez de barrer de lado (se adelanta un poco: lo que tarda la cadera en llegar)
		var gir := minf(u + 0.05 * _smooth(u / 0.05), 0.5) * TAU * gira2 * _smooth(arriba / 0.35)
		for sd in ["l", "r"]:
			var ca := q["hip_" + sd] as Vector3
			var dobla := lerpf(ca.x, maxf(ca.x, arriba), junta)
			q["hip_" + sd] = Vector3(atan2(sin(dobla) * cos(gir), cos(dobla)), ca.y, ca.z + rs * asin(clampf(sin(dobla) * sin(gir), -1.0, 1.0)))
		q["spine"] = (q.spine as Vector3) + Vector3(maxf(0.12 * chuta, 0.08 * junta * minf(arriba * 2.0, 1.0)), 0, 0)      # pecho abierto: dobla la cadera, no el tronco
	_apply(p, q, w)
	_apply(p, {"shoulder_l": Vector3(1.0, 0, -0.75), "shoulder_r": Vector3(1.0, 0, 0.75), "elbow_l": Vector3(0.55, 0, 0), "elbow_r": Vector3(0.55, 0, 0)}, w * fin * (1.0 - gira2))
	# Hechas las vueltas: dobla la cadera y echa el tronco hacia el suelo, los pies bajan primero (uno por delante) y los
	# brazos se abren cargados, uno atrás y arriba y el otro delante, listos para el impulso del siguiente
	var bus := gira2 * fin * _una_w
	_inclina = move_toward(_inclina, 0.6 * bus, dt * 6.0)
	_carga_br = move_toward(_carga_br, bus, dt * 9.0)
	var tras := "l" if rs > 0.0 else "r"
	var dela := "r" if rs > 0.0 else "l"
	var sg := -1.0 if tras == "l" else 1.0
	_apply(p, {"shoulder_" + tras: Vector3(-0.95, 0, 0.75 * sg), "elbow_" + tras: Vector3(0.25, 0, 0),
		"shoulder_" + dela: Vector3(0.7, 0, -0.55 * sg), "elbow_" + dela: Vector3(0.35, 0, 0)}, _carga_br)
	p["hip_" + dela] = (p["hip_" + dela] as Vector3) + Vector3(_inclina + 0.16 * bus, 0, 0)
	p["hip_" + tras] = (p["hip_" + tras] as Vector3) + Vector3(_inclina - 0.12 * bus, 0, 0)
	p["knee_" + tras] = (p["knee_" + tras] as Vector3) + Vector3(-0.2 * bus, 0, 0)
	wrap_w = lerpf(wrap_w, _smooth((vuelta - lerpf(0.08, 0.05, gira2)) / lerpf(0.12, 0.08, gira2)) * (1.0 - fin) * (1.0 - rec), _una_w)
	grab_w *= 1.0 - _una_w
	pies_punta = lerpf(pies_punta, TOB_TIRA * (est + enc) - 0.36 * fin, w)      # sueltos girando; antes del suelo se tensan y buscan con la punta de la planta
	# MIRADA
	var tq := maxf(player.time_to_ground(), 0.0)
	var cae := player.global_basis.inverse() * Vector3(player.velocity.x * tq, 0.0, player.velocity.z * tq)
	var h := player.sensor.ground_below(player.global_position + Vector3.UP * 0.5)
	cae.y = -maxf(player.global_position.y + 1.3 - h, 0.5) if h != -INF else -3.0
	var d := ((tr.basis * Basis(Vector3.RIGHT, -_inclina) * Basis.from_euler(p.get("spine", Vector3.ZERO))).inverse() * cae).normalized()
	var gira := atan2(-d.x, -d.z) * smoothstep(0.12, 0.45, Vector2(d.x, d.z).length())      # justo debajo: basta con bajar la barbilla
	var alza := atan2(d.y, Vector2(d.x, d.z).length())
	if absf(gira) > CUELLO_GIRO + 0.75:
		gira = CUELLO_GIRO * rs                      # aún no lo ve: la cabeza tira del giro
		alza = clampf(alza, -0.1, 0.4)
	var busca := _smooth((u - 0.08) / 0.2)
	var meta := Vector2(0.65 * rs, 0.25).lerp(Vector2(clampf(gira, -CUELLO_GIRO, CUELLO_GIRO), clampf(alza, -0.6, 0.6)), busca)
	_una_mira = _una_mira.move_toward(meta, 11.0 * dt)
	p["neck"] = (p["neck"] as Vector3).lerp(Vector3(_una_mira.y, _una_mira.x, 0.0), maxf(w, bus))

## TIRABUZÓN Y MEDIO (del vídeo de referencia): gira con las piernas juntas y a falta de un cuarto de tirabuzón se queda de lado: las
## piernas se abren en tijera, la de abajo busca el suelo y la de arriba sigue recta por encima. Toca con una sola pierna, el tronco casi
## tumbado, y el cuarto que falta lo da ya en el suelo mientras la patada termina de barrer.
const PAT_LADEA := 0.42                 # lo que le falta por enderezarse al tocar (rad)
var _pat_w := 0.0
var _pat_t := 0.0
var _girando := false
func _patada_y_medio(p: Dictionary) -> void:
	var tr := player.tricks
	var que := 0 if player.one_foot_q else tr.uno_y_medio()
	var u := absf(float(tr.total.twist)) / TAU
	# se abre con calma si hay altura y más deprisa si el suelo está cerca
	var ritmo := clampf((1.0 - _pat_w) / maxf(player.time_to_ground() - 0.14, 0.04), 4.0, 12.0)
	_pat_w = 0.0 if tr.air_time < _pat_t or tr.air_time < 0.05 else move_toward(_pat_w, _smooth((u - 0.94) / 0.24) if que != 0 else 0.0, (tr.air_time - _pat_t) * ritmo)
	_pat_t = tr.air_time
	if _pat_w <= 0.0 or que == 0:
		return
	var ttg := player.time_to_ground() if player.velocity.y < 0.0 else 9.0
	var llega := _smooth(1.0 - (ttg - 0.02) / 0.2)
	var fl := _smooth(1.0 - ttg / 0.09)
	var pat := "l" if tr.total.twist * float(que) > 0.0 else "r"      # la que queda arriba al ir de lado
	var ap := "r" if pat == "l" else "l"
	var o := 1.0 if pat == "r" else -1.0
	var q: Dictionary = SkillLibrary.POSES.pat_toca.duplicate()
	if pat == "r":
		q = SkillLibrary.mirror_pose(q)
	# Nunca llega quieto: la pierna alta latiguea y va bajando, los brazos se abren para frenar el giro, la cabeza busca el suelo
	# antes que el tronco y la de apoyo lo espera blanda
	var va := _smooth(1.0 - (ttg - 0.02) / 0.36)
	var lat := sin(PI * clampf(1.0 - (ttg - 0.06) / 0.3, 0.0, 1.0))
	q["hip_" + pat] = Vector3(0.12 * va + 0.25 * lat, 0, lerpf(1.72, 1.32, va) * o)
	q["knee_" + pat] = Vector3(-0.14 - 0.75 * lat, 0, 0)
	q["hip_" + ap] = Vector3(lerpf(0.0, 0.5, llega), 0, lerpf(0.85, 0.5, va) * -o)
	q["knee_" + ap] = Vector3(-0.1 - 0.2 * va - 0.42 * llega, 0, 0)
	q["spine"] = (q.spine as Vector3) * lerpf(0.2, 1.0, llega)
	q["neck"] = (q.neck as Vector3) * lerpf(0.3, 1.0, _smooth(va * 1.6))
	var abre := _smooth(va * 1.25)
	for sd: String in ["l", "r"]:
		var b0: Vector3 = Vector3(0.75, 0, 0.1 * (1.0 if sd == "r" else -1.0))
		q["shoulder_" + sd] = b0.lerp(q["shoulder_" + sd], abre)
		q["elbow_" + sd] = Vector3(1.6, 0, 0).lerp(q["elbow_" + sd], abre)
	_apply(p, q, _smooth(_pat_w))
	_inclina *= 1.0 - _pat_w
	wrap_w *= 1.0 - _pat_w
	grab_w *= 1.0 - _pat_w
	_recta = maxf(_recta, _pat_w * (1.0 - fl))
	pies_punta = lerpf(pies_punta, 0.0, _pat_w)
	_force_blend = maxf(_force_blend, 24.0 * _pat_w)

func _patada_gira(tilt: Basis) -> Basis:
	var tr := player.tricks
	if _pat_w <= 0.0 or tr.uno_y_medio() == 0 or player.one_foot_q:
		return tilt
	var tw := float(tr.total.twist)
	var sobra := maxf(absf(tw) - 1.25 * TAU, 0.0) * signf(tw) * _smooth(_pat_w)
	# el último tramo del mortal gira algo más despacio (nunca vuelve atrás) y llega al suelo sin haberse enderezado
	var va := PAT_LADEA * clampf((absf(float(tr.total.pitch)) - 3.9) / (TAU - 3.9), 0.0, 1.0) * _smooth(_pat_w)
	return tr.basis.inverse() * Basis(Vector3.RIGHT * float(tr.dir.pitch), -va) * tr.basis * Basis(Vector3.UP, -sobra) * tilt.slerp(Basis(), _pat_w)

## Batida del sideflip sobre un apoyo bajo: la rodilla de delante sube a plantar el pie, el cuerpo pasa por encima estirando
## esa pierna, la de atrás empuja y se va abriendo, y los brazos suben en cruz.
## PIE EN EL MURO, DE FRENTE: la rodilla sube, el pie pisa la tapa y el pecho pasa por encima; al estirarse esa pierna, la de atrás
## patea hacia arriba y el tronco se vuelca hacia delante: de ahí sale girando.
func _apoyo_frente_pose(p: Dictionary) -> float:
	var a := player.apoyo_lat
	var u := a.avance()
	var alza := _smooth(u / 0.42)
	var pasa := _smooth((u - a.pisa()) / (1.0 - a.pisa()))
	var emp := _smooth((u - a.pisa() - 0.2) / (0.8 - a.pisa()))
	p["hip_r"] = Vector3(lerpf(lerpf(0.3, 1.75 + 0.35 * a.alto_u(), alza), 0.35, emp), 0, 0.05)
	p["knee_r"] = Vector3(lerpf(lerpf(-0.6, -1.7 - 0.3 * a.alto_u(), alza), -0.12, emp), 0, 0)
	p["ankle_r"] = Vector3(lerpf(0.15 * alza, -0.45, emp), 0, 0)
	p["hip_l"] = Vector3(lerpf(lerpf(-0.1, -0.42, alza), -1.0, pasa * pasa), 0, -0.05)
	p["knee_l"] = Vector3(lerpf(lerpf(-0.3, -0.25, alza), -0.5, pasa), 0, 0)
	p["ankle_l"] = Vector3(-0.45 * alza, 0, 0)
	p["shoulder_l"] = Vector3(lerpf(lerpf(0.4, 1.25, alza), 0.35, emp), 0, -0.4)
	p["shoulder_r"] = Vector3(lerpf(lerpf(-0.3, 1.0, alza), 0.2, emp), 0, 0.4)
	p["elbow_l"] = Vector3(lerpf(0.9, 0.45, emp), 0, 0)
	p["elbow_r"] = Vector3(lerpf(1.0, 0.45, emp), 0, 0)
	p.spine = Vector3(lerpf(-0.55, -0.8, emp), 0, 0)
	p.neck = Vector3(lerpf(0.12, -0.25, emp), 0, 0)
	return 0.05 * alza * (1.0 - pasa)

func _apoyo_lat_pose(p: Dictionary) -> float:
	var a := player.apoyo_lat
	if a.frente: return _apoyo_frente_pose(p)
	var u := a.avance()
	var s := a.pierna
	var de := "r" if s > 0.0 else "l"
	var fu := "l" if s > 0.0 else "r"
	var alza := _smooth(u / 0.4)
	var emp := _smooth((u - a.pisa() - 0.17) / (0.83 - a.pisa()))            # pisa flexionado, cede un poco y entonces empuja
	p["hip_" + de] = Vector3(lerpf((1.45 + 0.5 * a.alto_u()) * alza, -0.02, emp), 0, 0.06 * s)
	p["knee_" + de] = Vector3(lerpf((-1.5 - 0.4 * a.alto_u()) * alza, -0.1, emp), 0, 0)
	p["hip_" + fu] = Vector3(lerpf(0.1, -0.5, alza) + 0.25 * emp, 0, -lerpf(0.06, 0.6, emp) * s)
	p["knee_" + fu] = Vector3(lerpf(-0.45, -0.4, emp), 0, 0)
	p["shoulder_" + de] = Vector3(lerpf(0.9 * alza, 0.5, emp), 0, lerpf(0.4, 1.35, emp) * s)
	p["elbow_" + de] = Vector3(lerpf(1.0, 0.25, emp), 0, 0)
	p["shoulder_" + fu] = Vector3(lerpf(-0.45 * alza, 0.35, emp), 0, -lerpf(0.5, 1.9, emp) * s)
	p["elbow_" + fu] = Vector3(lerpf(0.8, 0.3, emp), 0, 0)
	p.spine = Vector3(lerpf(-0.3, 0.0, emp) * alza, 0.1 * s * alza, 0.28 * s * emp)
	p.neck = Vector3(0.1, 0, 0)
	return (0.06 + 0.1 * (1.0 - a.alto_u()) * _smooth((u - 0.3) / 0.35)) * alza * (1.0 - emp)

## ENLACE entre mortales: la recepción ES la flexión. Las rodillas ceden al caer y empujan sin pararse; los brazos, que venían
## abiertos por delante, suben de una vez hacia el siguiente (nada de volver atrás a coger impulso).
func _enlace_pose(p: Dictionary, kind: String, side: float, prog: float) -> float:
	var t0 := clampf(player.enlace_desde / PlayerController.ENLACE_T, 0.0, 1.0)
	var u := lerpf(t0 * 0.45, 1.0, prog)
	var f := sin(PI * clampf(0.22 + u * 0.62, 0.0, 1.0))           # ya cede al tocar, fondo a la mitad y sale casi estirado
	var sube := _smooth(u)
	var br := lerpf(1.05, 2.75, sube)
	var tr := {"front": -0.5, "double_front": -0.5, "back": -0.28, "double_back": -0.28}
	var q := {"spine": Vector3(float(tr.get(kind, -0.36)) * f, 0, 0), "neck": Vector3(0.15 * f, 0, 0),
		"hip_l": Vector3(0.98 * f, 0, -0.07), "hip_r": Vector3(0.9 * f, 0, 0.07),
		"knee_l": Vector3(-1.45 * f, 0, 0), "knee_r": Vector3(-1.38 * f, 0, 0),
		"shoulder_l": Vector3(br, 0, -0.3 + 0.12 * sube), "shoulder_r": Vector3(br, 0, 0.3 - 0.12 * sube),
		"elbow_l": Vector3(lerpf(0.55, 0.3, sube), 0, 0), "elbow_r": Vector3(lerpf(0.55, 0.3, sube), 0, 0)}
	if kind in ["side", "double_side"]:
		# de lado: empujan los dos pies al ancho de los hombros y los brazos suben, el de atrás por encima de la cabeza
		for sd in ["l", "r"]:
			q["hip_" + sd] = (q["hip_" + sd] as Vector3) + Vector3(0, 0, -0.12 if sd == "l" else 0.12)
	_apply(p, q, 1.0)
	return 0.17 * f

## Fase 1 · PREPARACIÓN (en el suelo, antes de despegar): flexión de piernas, brazos atrás.
## Cada mortal tiene su preparación: contramovimiento de piernas y balanceo de brazos que
## empieza atrás/abajo y se lanza hacia arriba justo antes de despegar (p = progreso 0..1).
func _load_pose(p: Dictionary) -> float:
	lat_uno = false
	var f := player.flick_buffer if player.flick_timer > 0.0 else Vector2.ZERO
	var sec := TouchControls.sector_of(f) if f != Vector2.ZERO else 99
	var kind := player.jump_flip
	var prog := clampf(1.0 - player.jump_load / maxf(player.jump_load_total, 0.01), 0.0, 1.0)
	if player.batida_uno and player.jump_load_kind == "run" and kind == "jump":
		if player.batida_v > 0.0: _force_blend = 55.0      # son cuatro fotogramas: la rodilla libre ya pasa doblada y subiendo
		return Unilateral.impulso(self, p)        # corriendo: batida a un pie, con la rodilla libre y el brazo arriba
	if kind == "gainer" and player.batida_v > 0.0:
		# GAINER en carrera: batida a un pie con la otra rodilla arriba y los dos brazos subiendo mientras el pecho se endereza
		var gd := Unilateral.impulso(self, p)
		var gb := _smooth((prog - 0.15) / 0.85)
		for sd: String in ["l", "r"]:
			p["shoulder_" + sd] = Vector3(lerpf(-0.55, 1.75, gb), 0, -0.2 if sd == "l" else 0.2)
			p["elbow_" + sd] = Vector3(lerpf(0.9, 0.5, gb), 0, 0)
		p.spine = Vector3(lerpf(-0.3, 0.1, _smooth(prog / 0.8)), 0, 0)
		p.neck = Vector3(0.1, 0, 0)
		_force_blend = lerpf(18.0, 45.0, _smooth(prog / 0.4))
		return gd
	if player.patea_uno():
		var pt := "l" if player.one_foot_side < 0 else "r"
		var e := _barrido(player.patada_u())
		_apply(p, _patada_un_pie(pt, e), 1.0)
		p["hip_" + pt] = Vector3(lerpf(_libre_atras(), 1.9, e) + _echado_uno(), 0, 0)      # el mismo barrido que traía de la recepción
		p["knee_" + pt] = Vector3(_rodilla_libre(e, 0.22, _recoge(e)), 0, 0)
		var em := _smooth((e - 0.35) / 0.55)
		p["hip_" + ("r" if pt == "l" else "l")] = Vector3(_echado_uno() + lerpf(0.55, -0.15, em), 0, 0)      # el pie de apoyo, bajo la cadera por mucho que se incline el tronco
		_force_blend = 70.0
		return 0.06 * (1.0 - _smooth((player.patada_u() - 0.3) / 0.6))
	if kind == "chutada":
		# en carrera: el paso planta la de apoyo, la otra se va atrás desde la cadera y de ahí barre a patear
		_apply(p, _patada_un_pie("r" if player.cork_side >= 0 else "l", 0.72 * _smooth((prog - 0.35) / 0.65)), 1.0)
		_force_blend = 45.0
		return 0.08 * (1.0 - _smooth((prog - 0.4) / 0.5))
	if player.enlaza:
		return _enlace_pose(p, kind, 1.0 if sec in [0, 1, -1] else -1.0, prog)
	var mc := _mocap_for_kind("back" if kind in ["back", "double_back", "gainer"] else "")
	if mc:
		# Captura real: flexión y braceo del atleta de verdad hasta el despegue
		var fr := lerpf(float(mc.takeoff) - MOCAP_PREP, float(mc.takeoff), prog)
		var mp := mc.pose_at(fr)
		for k in mp.keys():
			p[k] = mp[k]
		mocap_active = kind
		# Entra en la flexión con un muelle (sin latigazo de brazos desde la carrera) y acaba
		# siguiendo la captura al instante en el impulso
		_force_blend = lerpf(16.0, 60.0, _smooth(prog / 0.3))
		var emp := _smooth((prog - 0.4) / 0.45)
		if emp > 0.0 and absf(player.intent.twist) > TrickSystem.TWIST_DEAD and player.one_foot_q and kind == "back":
			# Batida a una pierna (UN PIE) para el tirabuzón: la de apoyo se estira empujando el suelo y la libre ya sube a patear
			var pa := "l" if player.one_foot_side < 0 else "r"
			var ap := "r" if pa == "l" else "l"
			p["hip_" + ap] = (p["hip_" + ap] as Vector3).lerp(Vector3(-0.2, 0, 0), emp)
			p["knee_" + ap] = (p["knee_" + ap] as Vector3).lerp(Vector3(-0.05, 0, 0), emp)
			p["hip_" + pa] = (p["hip_" + pa] as Vector3).lerp(Vector3(1.5, 0, 0), emp)
			p["knee_" + pa] = (p["knee_" + pa] as Vector3).lerp(Vector3(-0.8, 0, 0), emp)
			return mc.drop_at(fr) * (1.0 - emp)
		return mc.drop_at(fr)
	var down := _smooth(prog / 0.65)                    # bajada (flexión)
	var swing := _smooth((prog - 0.6) / 0.4)            # brazos lanzados arriba al final
	var depth := 1.0
	if kind.begins_with("double"):
		depth = 1.2
	elif kind == "jump":
		depth = 0.75
	var arm_x := lerpf(lerpf(0.3, -1.15, down), 2.2, swing)
	var vals := {"spine": Vector3(-0.42 * down * depth, 0, 0), "neck": Vector3(0.2, 0, 0),
		"hip_l": Vector3(1.1 * down * depth, 0, -0.06), "hip_r": Vector3(1.05 * down * depth, 0, 0.06),
		"knee_l": Vector3(-1.8 * down * depth, 0, 0), "knee_r": Vector3(-1.75 * down * depth, 0, 0),
		"shoulder_l": Vector3(arm_x, 0, -0.18), "shoulder_r": Vector3(arm_x, 0, 0.18),
		"elbow_l": Vector3(0.35, 0, 0), "elbow_r": Vector3(0.35, 0, 0)}
	var side := 1.0 if sec in [0, 1, -1] else -1.0
	match kind:
		"front", "double_front":
			# Pecho delante y brazos muy atrás arriba: se proyecta adelante
			vals.spine = Vector3(-0.7 * down, 0, 0)
			vals.neck = Vector3(-0.1, 0, 0)
			var fx := lerpf(lerpf(0.4, -1.0, down), 2.3, swing)
			vals.shoulder_l = Vector3(fx, 0, -0.2); vals.shoulder_r = Vector3(fx, 0, 0.2)
			var fc := lerpf(lerpf(1.2, 0.85, down), 0.5, swing)
			vals.elbow_l = Vector3(fc, 0, 0); vals.elbow_r = Vector3(fc, 0, 0)
		"side", "double_side":
			# BOMBEO: de perfil, los dos pies a la vez y al ancho de los hombros; se sienta con los brazos atrás del todo y, de un
			# latigazo, rodillas, cadera y tobillos se estiran a la vez que sube el brazo. Nada de tumbarse aún: primero se sube.
			var de := "r" if side > 0.0 else "l"            # la del lado hacia el que gira
			var fu := "l" if side > 0.0 else "r"
			var baj := _smooth(prog / 0.56)
			var emp := _smooth((prog - 0.6) / 0.4)
			var fl := baj * (1.0 - 0.94 * emp)
			vals.spine = Vector3(-0.66 * fl - 0.02 * baj, 0, 0.05 * side * emp)
			vals.neck = Vector3(0.22 * fl, 0.25 * side * baj, 0)
			for sd in ["l", "r"]:
				var o := -1.0 if sd == "l" else 1.0
				vals["hip_" + sd] = Vector3(1.42 * fl, 0, 0.2 * o * baj)
				vals["knee_" + sd] = Vector3(-2.12 * fl - 0.06, 0, 0)
				vals["ankle_" + sd] = Vector3(-0.55 * emp, 0, 0)
			var br := lerpf(lerpf(0.2, -1.25, baj), 2.75, emp)
			vals["shoulder_" + de] = Vector3(br + 0.1 * emp, 0, lerpf(0.3, 0.12, emp) * side)
			vals["shoulder_" + fu] = Vector3(lerpf(lerpf(0.2, -1.25, baj), 0.3, emp), 0, -lerpf(0.3, 0.10, emp) * side)
			vals["elbow_" + de] = Vector3(lerpf(0.45, 0.3, emp), 0, 0)
			vals["elbow_" + fu] = Vector3(lerpf(0.45, 0.95, emp), 0, 0)
			_force_blend = lerpf(15.0, 40.0, _smooth(prog / 0.45))      # entra en la flexión sin salto desde lo que estuviera haciendo
			_apply(p, vals, 1.0)
			return _baja_piernas(vals) - 0.06 * emp      # acaba de puntillas
		"aerial":
			# Zancada: pierna delantera flexionada, la de atrás estirada, tronco que cae y brazos barriendo
			vals.spine = Vector3(-0.85 * down, 0.2 * down, 0)
			vals.hip_r = Vector3(0.95 * down, 0, 0.05); vals.knee_r = Vector3(-1.0 * down, 0, 0)
			vals.hip_l = Vector3(-0.45 * down, 0, -0.05); vals.knee_l = Vector3(-0.15 * down, 0, 0)
			var ax := lerpf(lerpf(2.4, 0.4, down), -0.6, swing)
			vals.shoulder_l = Vector3(ax, 0, -0.5); vals.shoulder_r = Vector3(ax, 0, 0.5)
		"cork":
			# Cork: carga girada (hombros contra cadera) para lanzar el tirabuzón fuera de eje
			var cs := float(player.cork_side)
			vals.spine = Vector3(-0.4 * down, 0.6 * cs * down, 0)
			vals.shoulder_l = Vector3(lerpf(0.9, 2.6, swing), 0, lerpf(-0.9 if cs > 0 else 0.2, -0.4, swing))
			vals.shoulder_r = Vector3(lerpf(-0.6, 2.2, swing), 0, lerpf(0.9 if cs < 0 else -0.2, 0.5, swing))
		"butterfly":
			# Carga baja y girada, brazos lanzados hacia el lado del giro
			vals.spine = Vector3(-0.9 * down, 0.6 * down, 0)
			vals.shoulder_l = Vector3(lerpf(0.4, 1.4, swing), 0, lerpf(-1.2, -0.6, swing))
			vals.shoulder_r = Vector3(lerpf(0.4, 1.4, swing), 0, lerpf(1.2, 0.6, swing))
		_:
			if sec in [-1, -3]:
				vals.spine.y = 0.35 * side * down       # cork: carga ligeramente girada
	_apply(p, vals, 1.0)
	return _baja_piernas(vals)

## PUNTEO de un mortal en carrera: un paso bajo con las piernas cambiando, los dos pies se clavan por delante de la cadera y
## el cuerpo les pasa por encima mientras empuja. Devuelve lo que sube la cadera en ese paso (m).
const PUN_PISA := 0.42
const PUN_DELANTE := 0.25
var _pun_x := 0.0                        # m que van los pies por delante de la cadera, en el sentido de la carrera
func _punteo(p: Dictionary) -> float:
	var u := player.punteo_u()
	var v := player.horizontal_velocity()
	if v.length() < 0.3: return 0.0
	var d := v.normalized()
	var a := 0.0
	if u < PUN_PISA:
		_pun_x = PUN_DELANTE * _smooth(u / PUN_PISA)
		a = sin(PI * u / PUN_PISA)
	else: _pun_x = maxf(_pun_x - v.length() * get_process_delta_time(), -0.24)
	var de := player.facing.cross(Vector3.UP)
	var ang := Vector3(d.dot(player.facing), 0, d.dot(de)) * (_pun_x / 0.80)
	var pri := "r" if player.side_axis.dot(Vector3.UP.cross(d)) >= 0.0 else "l"      # la pierna que entra primero
	var baja := 0.0
	if not player.jump_flip.ends_with("side"):      # el lateral ya trae su sentadilla; atrás y adelante la hacen aquí
		var fl := _smooth((u - 0.12) / 0.40) * (1.0 - _smooth((u - 0.68) / 0.32))
		var b0 := _baja_piernas(p)
		var fal := clampf((1.75 + (p["knee_l"] as Vector3).x) / 1.05, 0.0, 1.0)      # sólo lo que le falte a la postura para sentarse
		_force_blend = lerpf(15.0, 40.0, _smooth(u / 0.45))
		for sd: String in ["l", "r"]:
			p["hip_" + sd] = (p["hip_" + sd] as Vector3) + Vector3(0.62 * fl * fal, 0, 0)
			p["knee_" + sd] = (p["knee_" + sd] as Vector3) + Vector3(-1.05 * fl * fal, 0, 0)
		baja = maxf(_baja_piernas(p) - b0, 0.0)
		if player.jump_flip.ends_with("back"): p.spine = (p.get("spine", Vector3.ZERO) as Vector3) + Vector3(0.22 * _smooth(u / 0.5), 0, 0)      # frena con el pecho arriba
	for sd: String in ["l", "r"]:
		var h: Vector3 = p.get("hip_" + sd, Vector3.ZERO)
		var k: Vector3 = p.get("knee_" + sd, Vector3.ZERO)
		var o := 1.0 if sd == pri else -1.0
		p["hip_" + sd] = h + Vector3(ang.x + 0.32 * o * a, 0, ang.z)
		p["knee_" + sd] = k + Vector3(-0.35 * a if o > 0.0 else -0.55 * a, 0, 0)
	return 0.07 * a - baja

## Lo que baja la cadera con las piernas así dobladas y los pies en el suelo (manda la más estirada)
func _baja_piernas(v: Dictionary) -> float:
	var b := 9.0
	for sd: String in ["l", "r"]:
		var h: float = (v["hip_" + sd] as Vector3).x
		b = minf(b, 0.43 * (1.0 - cos(h)) + 0.43 * (1.0 - cos(-(v["knee_" + sd] as Vector3).x - h)))
	return b
## Salida del kong: las piernas pasan por delante recogidas, listas para recibir.
## Plancha de un kong real: brazos por delante con los codos sueltos, mirada al obstáculo, espalda
## algo arqueada, cadera ligeramente flexionada y las piernas escalonadas (la de impulso estirada
## atrás y la otra algo recogida), no una línea recta de las manos a los pies.
## Tras empujar, los brazos salen lanzados hacia atrás (estirados, algo abiertos) con las rodillas todavía en el pecho.
const KONG_ATRAS := {"shoulder_l": Vector3(-0.46, 0, -0.32), "shoulder_r": Vector3(-0.46, 0, 0.32),
	"elbow_l": Vector3(0.15, 0, 0), "elbow_r": Vector3(0.15, 0, 0), "neck": Vector3(0.45, 0, 0)}
const KONG_PLANCHA := {"spine": Vector3(0.12, 0.0, 0), "neck": Vector3(0.5, 0, 0),
	"hip_l": Vector3(-0.12, 0, -0.06), "hip_r": Vector3(0.1, 0, 0.08),
	"knee_l": Vector3(-0.2, 0, 0), "knee_r": Vector3(-0.3, 0, 0),
	"shoulder_l": Vector3(2.65, 0, -0.22), "shoulder_r": Vector3(2.55, 0, 0.2),
	"elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.38, 0, 0)}
## Despegue del kong: la pierna de impulso empuja estirada atrás, la otra rodilla sube al frente,
## el tronco se lanza hacia el obstáculo y los brazos van por delante (no sale como un palo).
const KONG_TAKEOFF := {"spine": Vector3(-0.18, 0.0, 0), "neck": Vector3(0.3, 0, 0),
	"hip_l": Vector3(-0.3, 0, -0.04), "knee_l": Vector3(-0.22, 0, 0),
	"hip_r": Vector3(0.95, 0, 0.05), "knee_r": Vector3(-1.15, 0, 0),
	"shoulder_l": Vector3(2.2, 0, -0.25), "shoulder_r": Vector3(2.05, 0, 0.22),
	"elbow_l": Vector3(0.4, 0, 0), "elbow_r": Vector3(0.48, 0, 0)}
## Paso de las piernas en el kong (no es el agrupado de un mortal): la cadera flexionada ~85° (las
## rodillas no suben al pecho), las rodillas plegadas con los talones hacia los glúteos para que
## los pies pasen por encima del borde, algo separadas, y el tronco más erguido; los brazos, tras
## empujar, vuelven al frente para equilibrar.
## Rodillas al pecho ENTRE los brazos con la espalda redondeada (con el tronco casi horizontal, una
## cadera de solo ~1,5 rad dejaba los muslos verticales: parecía ir a cuatro patas sobre la caja)
const KONG_PASS := {"spine": Vector3(-0.5, 0.0, 0), "neck": Vector3(0.28, 0, 0),
	"hip_l": Vector3(2.2, 0, -0.12), "hip_r": Vector3(2.32, 0, 0.1),
	"knee_l": Vector3(-2.3, 0, 0), "knee_r": Vector3(-2.38, 0, 0),
	"shoulder_l": Vector3(1.25, 0, -0.28), "shoulder_r": Vector3(1.15, 0, 0.26),
	"elbow_l": Vector3(0.45, 0, 0), "elbow_r": Vector3(0.55, 0, 0)}

func _kong_pass(p: Dictionary, w: float) -> void:
	for k in KONG_PASS.keys():
		p[k] = (KONG_PASS[k] as Vector3) * w

const KONG_CLOSE_TAKEOFF := {"spine": Vector3(-0.1, 0, 0), "neck": Vector3(0.35, 0, 0),
	"hip_l": Vector3(-0.28, 0, -0.05), "knee_l": Vector3(-0.35, 0, 0),
	"hip_r": Vector3(-0.18, 0, 0.05), "knee_r": Vector3(-0.5, 0, 0),
	"shoulder_l": Vector3(2.3, 0, -0.22), "shoulder_r": Vector3(2.2, 0, 0.2)}
const KONG_EXIT_LEGS := {"hip_l": Vector3(1.0, 0, -0.06), "hip_r": Vector3(0.9, 0, 0.06),
	"knee_l": Vector3(-0.9, 0, 0), "knee_r": Vector3(-0.8, 0, 0), "spine": Vector3(-0.35, 0, 0)}

## Momento del vault (0..1, progreso real) en que los pies ya han pasado el borde de detrás.
func _kong_clear_s() -> float:
	var v: Dictionary = player.vault
	var length: float = maxf(float(v.get("length", 1.0)), 0.1)
	return clampf((float(v.get("front", 0.5)) + float(v.get("depth", 0.6)) + 0.12) / length, 0.45, 0.95)

var _vdrop := 0.0                          # descenso del cuerpo en el vault (piernas recogidas: pies a ras)

## Capa de naturalidad (después de la pose de cada movimiento): un cuerpo real nunca forma líneas
## rectas perfectas ni es simétrico. Rodillas y codos nunca quedan bloqueados, la pierna y el brazo
## de un lado van un poco distintos que los del otro, la cintura gira y se curva levemente y hay un
## micro-movimiento vivo (tensión muscular, respiración) que evita la pose de estatua.
const NAT_KNEE := [-0.3, -0.38]           # flexión mínima de rodilla (izq, der): nunca bloqueada
const NAT_ELBOW := [0.2, 0.28]            # flexión mínima de codo (izq, der)

var _nat_t := 0.0                         # reloj del micro-movimiento (tiempo de juego: reproducible)
var _dyn_vy := 0.0
var _bank := 0.0                          # inclinación en las curvas (rad)
var _bank_yaw := 0.0
var _dyn_ay := 0.0
var _dyn_yaw := 0.0
var _dyn_yawv := 0.0

## Movimiento secundario de todos los movimientos de parkour y del aire (lo que hace que no parezca
## una figura rígida): reacciona a la física real del atleta.
##   · impulso hacia arriba: el tronco se estira y los brazos siguen subiendo un instante
##   · caída: los brazos se abren para equilibrar y la cabeza busca el suelo
##   · giro del cuerpo (cambio de dirección): los brazos se abren por la inercia
## En los vaults no toca los brazos (las manos van apoyadas en el obstáculo).
func _dynamics(p: Dictionary, st: int, dt: float) -> void:
	if dt <= 0.0:
		return
	var vy := player.velocity.y
	var ay := (vy - _dyn_vy) / dt
	_dyn_vy = vy
	_dyn_ay = lerpf(_dyn_ay, clampf(ay, -40.0, 40.0), 1.0 - exp(-10.0 * dt))
	var yw := rotation.y
	_dyn_yawv = lerpf(_dyn_yawv, clampf(angle_difference(_dyn_yaw, yw) / dt, -8.0, 8.0), 1.0 - exp(-8.0 * dt))
	_dyn_yaw = yw
	var tricking := player.tricks.active
	var vault := st == PlayerController.State.VAULT
	# Cabeza: busca el suelo al caer, mira al frente al subir
	if not tricking:
		p.neck = (p.neck as Vector3) + Vector3(clampf(-vy * 0.03, -0.12, 0.22), -0.06 * _dyn_yawv, 0)
	# Tronco: se estira con el impulso hacia arriba y se recoge un poco al frenar la subida
	p.spine = (p.spine as Vector3) + Vector3(clampf(_dyn_ay * 0.004, -0.08, 0.12), 0.04 * _dyn_yawv, 0)
	if vault or tricking:
		return
	if st == PlayerController.State.AIR:
		var fall := clampf(-vy / 7.0, 0.0, 1.0)
		var rise := clampf(vy / 5.0, 0.0, 1.0)
		for sd in [["shoulder_l", -1.0], ["shoulder_r", 1.0]]:
			var v: Vector3 = p[sd[0]]
			p[sd[0]] = v + Vector3(0.25 * fall + 0.15 * rise, 0, float(sd[1]) * (0.3 * fall + 0.1 * absf(_dyn_yawv)))
		p.elbow_l = (p.elbow_l as Vector3) + Vector3(0.15 * fall, 0, 0)
		p.elbow_r = (p.elbow_r as Vector3) + Vector3(0.2 * fall, 0, 0)

# ------------------------------------------------------------------ movimiento secundario

## CUERPO ELÁSTICO: capa de movimiento secundario encima de la pose. Muelles poco amortiguados
## (rebotan un poco antes de asentarse) que responden a la aceleración real del atleta:
##   · tronco: al arrancar se queda un instante atrás, al frenar se va adelante; al aterrizar se
##     comprime (flexiona) y rebota; al despegar se estira
##   · cabeza: compensa el tronco (la mirada se mantiene estable) y se adelanta en los giros
##   · brazos: inercia propia; al frenar siguen hacia delante, al aterrizar caen y rebotan, en las
##     curvas se abren un poco hacia fuera; los codos se doblan con la velocidad del brazo
## No toca piernas ni caderas (apoyos y contactos con el suelo siguen exactos).
var _sec := {}
var _sec_v := {}                           # canal -> [posición, velocidad]
var _sec_prev_v := Vector3.ZERO
var _sec_acc := Vector3.ZERO               # aceleración suavizada (adelante, lado, arriba)
var _sec_ready := false
const SEC_CH := {
	# canal: [frecuencia (rad/s), amortiguamiento]
	"torso_p": [9.0, 0.38], "torso_r": [8.0, 0.42], "head_p": [12.0, 0.45], "head_y": [10.0, 0.5],
	"arm_f": [7.0, 0.32], "arm_out": [7.5, 0.34], "elbow": [11.0, 0.4],
}

## FRENADA: al soltar el joystick corriendo, el cuerpo frena de verdad (tronco atrás, pasos de
## freno, brazos que compensan) con una de las dos frenadas capturadas
func _stop_layer(p: Dictionary, st: int, dt: float) -> void:
	var spd := player.speed()
	var S := PlayerController.State
	if st != S.GROUND or not use_mixamo or stop_clips.is_empty() or not player.zancada.cae.is_empty() or player.zancada.cargando:
		_stop_t = -1.0
		_prev_speed = spd
		return
	var want: float = player.router.intent.move.length() if player.router else 1.0
	if _stop_t < 0.0 and _prev_speed > 4.5 and spd < _prev_speed - 0.05 and want < 0.15:
		_stop_t = 0.0
		_stop_clip = stop_clips[_var_rng.randi() % stop_clips.size()]
	_prev_speed = spd
	if _stop_t < 0.0:
		return
	if want > 0.3:
		_stop_t = -1.0                        # vuelve a correr: se corta la frenada
		return
	_stop_t += dt
	var n := float(_stop_clip.frame_count() - 1)
	var f := _stop_t * 30.0
	if f >= n + 6.0:
		_stop_t = -1.0
		return
	var w := 0.6 * (1.0 - _smooth((f - (n - 6.0)) / 12.0))
	_apply(p, _stop_clip.pose_at(minf(f, n)), w)

func _sec_spring(ch: String, drive: float, dt: float) -> float:
	var d: Array = SEC_CH[ch]
	var w: float = d[0]
	var z: float = d[1]
	var sv: Array = _sec_v.get(ch, [0.0, 0.0])
	var x: float = sv[0]
	var v: float = sv[1]
	var steps := maxi(1, int(ceil(dt * w / 0.3)))
	var h := dt / steps
	for i in steps:
		var a := (drive - x) * w * w - v * 2.0 * z * w
		v += a * h
		x += v * h
	_sec_v[ch] = [x, v]
	return x

func _secondary(st: int, dt: float) -> void:
	if dt <= 0.0 or player == null:
		return
	var vel := player.velocity
	if not _sec_ready:
		_sec_prev_v = vel
		_sec_ready = true
	var a := (vel - _sec_prev_v) / dt
	_sec_prev_v = vel
	var fwd := player.facing
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var loc := Vector3(a.dot(fwd), a.dot(right), a.y)
	loc = loc.clamp(Vector3(-40, -30, -60), Vector3(40, 30, 120))
	_sec_acc = _sec_acc.lerp(loc, 1.0 - exp(-25.0 * dt))
	var S := PlayerController.State
	# Cuánto se nota: entero en carrera, suelo y aire normal; poco en mortales, vaults y colgado
	var k := 1.0
	if st in [S.HANG, S.CLIMB_UP, S.VAULT]:
		k = 0.55
	elif st in [S.WALLCLIMB, S.SWIM]:
		k = 0.3
	elif st == S.AIR and player.tricks.active:
		k = 0.25
	elif st in [S.SKILL, S.ROLL, S.CRASH]:
		k = 0.2
	if mocap_active != "":
		k *= 0.4
	var af := _sec_acc.x
	var al := _sec_acc.y
	var au := _sec_acc.z
	# al aterrizar la aceleración vertical es un pico hacia arriba: compresión del tronco
	var land := clampf(au / 60.0, 0.0, 1.0) if st != S.AIR else 0.0
	var tp := _sec_spring("torso_p", k * clampf(af * 0.012 - land * 0.32 + clampf(-au, 0.0, 30.0) * 0.0, -0.3, 0.25), dt)
	var tr := _sec_spring("torso_r", k * clampf(-al * 0.01, -0.18, 0.18), dt)
	var hp := _sec_spring("head_p", -tp * 0.55 + k * land * 0.12, dt)
	var hy := _sec_spring("head_y", k * clampf(_dyn_yawv * 0.06, -0.2, 0.2), dt)
	var arm_f := _sec_spring("arm_f", k * clampf(-af * 0.03 + land * 0.35, -0.45, 0.5), dt)
	var arm_out := _sec_spring("arm_out", k * clampf(land * 0.45 + absf(al) * 0.012, 0.0, 0.55), dt)
	var arm_v: float = (_sec_v["arm_f"] as Array)[1]
	var el := _sec_spring("elbow", k * clampf(absf(arm_v) * 0.08 + land * 0.25, 0.0, 0.5), dt)
	_sec["spine"] = Vector3(tp, 0.0, tr)
	_sec["neck"] = Vector3(hp, hy, -tr * 0.5)
	_sec["shoulder_l"] = Vector3(arm_f, 0.0, -arm_out - tr * 0.3)
	_sec["shoulder_r"] = Vector3(arm_f * 0.9, 0.0, arm_out - tr * 0.3)
	_sec["elbow_l"] = Vector3(el, 0.0, 0.0)
	_sec["elbow_r"] = Vector3(el * 0.85, 0.0, 0.0)

## PARADO: nadie reparte el peso por igual mucho rato. Cada pocos segundos la cadera se va encima de un pie, cae del otro lado y
## esa pierna se afloja; el pecho lo compensa y respira. Los pies no se mueven del sitio.
var _peso := 0.0
var _peso_w := 0.0
func _de_pie(st: int, dt: float) -> Vector3:
	var si := st == PlayerController.State.GROUND and human != null and idle_t > 0.7 and human.reposo > 0.9 and _manos_w < 0.01 and player.rail.is_empty() \
		and player.jump_load <= 0.0 and player.manos_en.is_empty() and sacude < 0.0
	_peso_w = move_toward(_peso_w, 1.0 if si else 0.0, dt / (0.9 if si else 0.18))
	if _peso_w <= 0.0:
		_peso = 0.0
		return Vector3.ZERO
	_peso = lerpf(_peso, clampf(sin(_nat_t * 0.62) * 3.0, -1.0, 1.0) * (0.82 + 0.18 * sin(_nat_t * 0.23)), 1.0 - exp(-2.6 * dt))
	var q := _peso * _smooth(_peso_w)                         # +1: todo encima del pie derecho
	var d := 0.036 * q
	var cae := 0.055 * q                                      # cae la cadera del lado libre
	var abre := -d / (LEG_L1 + LEG_L2)
	var aire := sin(_nat_t * 1.55) * _smooth(_peso_w)
	_sec["pelvis"] = Vector3(0.0, 0.03 * q, cae)
	_sec["hip_l"] = Vector3(0.10 * maxf(q, 0.0), -0.03 * q, abre - cae)
	_sec["hip_r"] = Vector3(0.10 * maxf(-q, 0.0), -0.03 * q, abre - cae)
	_sec["knee_l"] = Vector3(-0.20 * maxf(q, 0.0), 0.0, 0.0)
	_sec["knee_r"] = Vector3(-0.20 * maxf(-q, 0.0), 0.0, 0.0)
	_sec["spine"] = (_sec.get("spine", Vector3.ZERO) as Vector3) + Vector3(0.014 * aire, -0.05 * q, -1.45 * cae)
	_sec["neck"] = (_sec.get("neck", Vector3.ZERO) as Vector3) + Vector3(-0.010 * aire, 0.02 * q, 0.35 * cae)
	return Vector3(d, 0.0, 0.0)

## EL CUERPO AL ANDAR Y CORRER. Con cada paso, como en una persona: la cadera gira con la pierna que avanza y cae del lado
## de la que va por el aire, los hombros giran al revés, el peso pasa de un pie al otro, el tronco cede un poco al recibirlo
## y el cuerpo baja a mitad del apoyo y sube al volar. La cabeza lo absorbe y sigue mirando al frente. Va sumado al final,
## sin muelle: a cuatro pasos por segundo el muelle se lo comería. Las piernas descuentan el giro: los pies no se mueven.
var _vivo_w := 0.0
var _vaiven := Vector3.ZERO           # m: a los lados y arriba
var _mira_col := 0.0
func _cuerpo_vivo(st: int, spd: float, dt: float) -> void:
	var va := st == PlayerController.State.GROUND and spd > 0.3 and loco.has("run") and player.jump_load <= 0.0 and player.stun <= 0.0 \
		and player.rail.is_empty() and not player.pivote.activo and not player.arrancada.activo and not player.apoyo_lat.activo and not player.manos_en.has("cuerpo")
	_vivo_w = move_toward(_vivo_w, clampf(spd / 0.9, 0.0, 1.0) if va else 0.0, dt / (0.16 if va else 0.12))
	var w := _smooth(_vivo_w) * (1.0 - _manos_w)
	if human:
		for capa in [human.escalera, human.subida, human.muro]:
			if capa: w *= 1.0 - 0.75 * float(capa.w)
	if st == PlayerController.State.HANG and not player.hang.has("pivot"):
		# colgado mira a un lado y a otro buscando por dónde seguir; si se mueve, hacia donde va
		var va_a := clampf(-player.velocity.dot((player.hang.normal as Vector3).cross(Vector3.UP).normalized()) * 0.9, -1.0, 1.0)
		_mira_col = lerpf(_mira_col, -0.5 * va_a if absf(va_a) > 0.1 else 0.42 * clampf(sin(_nat_t * 0.55) * 2.2, -1.0, 1.0) * _smooth((player.state_time - 0.8) / 0.6), 1.0 - exp(-4.0 * dt))
		_sec["neck"] = (_sec.get("neck", Vector3.ZERO) as Vector3) + Vector3(0.05 * sin(_nat_t * 0.9), _mira_col, 0.0)
		_sec["spine"] = (_sec.get("spine", Vector3.ZERO) as Vector3) + Vector3(0.018 * sin(_nat_t * 1.9), 0.0, 0.0)
	if w <= 0.001:
		_vaiven = _de_pie(st, dt)
		if _peso_w <= 0.0:
			for n in ["pelvis", "hip_l", "hip_r", "knee_l", "knee_r"]: _sec.erase(n)
		return
	if _fase_izq < 0.0: _fase_izq = _busca_fase_izq()
	var a := _smooth((spd - 1.5) / 3.5)                       # 0 andando · 1 corriendo
	var medio := lerpf(2.92, 3.95, last_sprint_mix)           # medido: punto del ciclo en que el cuerpo pasa por encima del pie izquierdo
	var th := phase - _fase_izq - medio                       # 0: justo encima del pie izquierdo
	var g := cos(th + 1.3)                                    # +1: pierna izquierda delante
	var apoya := cos(th)                                      # +1: todo el peso en el pie izquierdo · -1: en el derecho
	var gira := -lerpf(0.075, 0.115, a) * g * w
	var cae := -lerpf(0.052, 0.072, a) * apoya * w
	var pecho := lerpf(0.055, 0.105, a) * g * w               # hombros contra cadera
	var cede := -lerpf(0.012, 0.042, a) * cos(2.0 * (th - 0.3)) * w      # se echa adelante al recibir el peso
	_peso_w = 0.0
	for n in ["knee_l", "knee_r"]: _sec.erase(n)
	_sec["pelvis"] = Vector3(0.0, gira, cae)
	_sec["hip_l"] = Vector3(0.0, -gira, -cae)
	_sec["hip_r"] = Vector3(0.0, -gira, -cae)
	var ladea := lerpf(0.052 * 1.35, 0.20, a) * cos(th - 0.35 * a) * w                                  # los hombros se nivelan y pasan un poco al pie que carga
	_sec["spine"] = (_sec.get("spine", Vector3.ZERO) as Vector3) + Vector3(cede, pecho - gira, ladea)
	_sec["neck"] = (_sec.get("neck", Vector3.ZERO) as Vector3) + Vector3(-cede * 0.8, clampf(-0.88 * (float(pose.pelvis.y) + float(pose.spine.y)) * w - float(pose.neck.y) * w - pecho * 0.9, -0.6, 0.6), -(cae + ladea) * 0.8)
	_vaiven = Vector3(-lerpf(0.022, 0.026, a) * apoya, -0.034 * a * cos(2.0 * th), 0.0) * w

## Fotograma de un clip cuyo giro acumulado de cadera es `ang` (radianes, creciente)
func _clip_frame_for_angle(c: MocapClip, ang: float) -> float:
	var n := c.pitch.size()
	if n < 2:
		return 0.0
	if ang <= c.pitch[0]:
		return 0.0
	for i in range(1, n):
		if c.pitch[i] >= ang:
			var a := c.pitch[i - 1]
			var b := c.pitch[i]
			return float(i - 1) + (ang - a) / maxf(b - a, 0.0001)
	return float(n - 1)

var _tiesa := {"l": 0.0, "r": 0.0}      # pierna que va recta del todo este fotograma (la que se estira arriba al salir del empuje)
func _naturalize(p: Dictionary, st: int) -> void:
	var t := _nat_t
	var k_l: Vector3 = p.knee_l
	var k_r: Vector3 = p.knee_r
	var kn := 0.25 if player.state == PlayerController.State.AIR and player.air_kind == "dive" else 1.0      # en la plancha las piernas van estiradas
	kn *= 1.0 - 0.85 * _recta
	p.knee_l = Vector3(minf(k_l.x, NAT_KNEE[0] * kn * (1.0 - float(_tiesa.l))), k_l.y, k_l.z)
	p.knee_r = Vector3(minf(k_r.x, NAT_KNEE[1] * kn * (1.0 - float(_tiesa.r))), k_r.y, k_r.z)
	var e_l: Vector3 = p.elbow_l
	var e_r: Vector3 = p.elbow_r
	p.elbow_l = Vector3(maxf(e_l.x, NAT_ELBOW[0]), e_l.y, e_l.z)
	p.elbow_r = Vector3(maxf(e_r.x, NAT_ELBOW[1]), e_r.y, e_r.z)
	# Asimetría: la pierna derecha algo adelantada y más flexionada, el brazo izquierdo algo más alto
	# (menos cuanto más recogido va el cuerpo, donde las dos piernas van juntas al pecho)
	var tuck := clampf(((p.hip_l as Vector3).x + (p.hip_r as Vector3).x) * 0.5 / 2.2, 0.0, 1.0)
	var asym := 1.0 - tuck
	p.hip_r = (p.hip_r as Vector3) + Vector3(0.07 * asym, 0, 0.02 * asym)
	p.hip_l = (p.hip_l as Vector3) + Vector3(-0.03 * asym, 0, -0.02 * asym)
	p.knee_r = (p.knee_r as Vector3) + Vector3(-0.08 * asym * (1.0 - float(_tiesa.r)), 0, 0)
	_tiesa.l = 0.0
	_tiesa.r = 0.0
	p.shoulder_l = (p.shoulder_l as Vector3) + Vector3(0.06 * asym, 0, -0.03)
	p.shoulder_r = (p.shoulder_r as Vector3) + Vector3(-0.04 * asym, 0, 0.03)
	# Cintura: leve giro y curva (la cadera no va alineada con los hombros como un bloque)
	p.spine = (p.spine as Vector3) + Vector3(-0.04, 0.07 * asym, 0.03 * asym)
	p.pelvis = (p.pelvis as Vector3) + Vector3(0, -0.04 * asym, -0.02 * asym)
	# Micro-movimiento vivo
	p.spine = (p.spine as Vector3) + Vector3(0.03 * sin(t * 2.1), 0.025 * sin(t * 1.3 + 1.0), 0.02 * sin(t * 1.7))
	p.neck = (p.neck as Vector3) + Vector3(0.035 * sin(t * 1.9 + 0.5), 0.05 * sin(t * 1.1), 0.0)
	p.shoulder_l = (p.shoulder_l as Vector3) + Vector3(0.05 * sin(t * 2.6), 0, 0.04 * sin(t * 1.4))
	p.shoulder_r = (p.shoulder_r as Vector3) + Vector3(0.05 * sin(t * 2.3 + 1.2), 0, 0.04 * sin(t * 1.6 + 0.4))

var _s_override := -1.0                    # progreso simulado (cálculo anticipado del despeje)

## DESPEJE ANTICIPADO DE LOS VAULTS: al empezar cada vault se simula entero (misma pose y misma
## trayectoria, 32 muestras) y se calcula cuánto debe subir el cuerpo en cada momento para que
## ninguna parte (rodillas, espinillas, pies, cadera...) entre en el obstáculo. La curva se
## ensancha y suaviza: el cuerpo empieza a subir antes de que las piernas lleguen (como un atleta
## que levanta la cadera para pasar) en vez de corregirse de golpe.
## PEGADO AL OBSTÁCULO: al pasar por encima de una caja o un muro ancho, la parte más baja del
## cuerpo (pies, rodillas, cadera) va a ras de la tapa, no flotando a la altura de estar de pie.
## Si la pose deja el cuerpo más alto de lo necesario, se baja lo que sobra; al salir del borde
## esa bajada se devuelve poco a poco hasta la recepción (sin saltos hacia arriba).
const SNAP_CLEAR := 0.2                   # holgura que se deja entre el cuerpo y la tapa (m)
const SNAP_MAX := 0.6
const SNAP_SKIP := ["Rendija", "Bar Swing", "Pole Spin", "Turn Vault", "Plancha Back", "Plancha Over", "Kong Up", "Step Up", "Climb Up"]
## Del vault al mortal: en el kong el cuerpo va bajo (manos en la tapa) y en el aire va de pie sobre
## sus pies. Sin esto la cadera subía 45 cm de golpe al empezar el mortal, sin apoyo ninguno. El
## cuerpo sigue desde la altura que llevaba y esa diferencia se reparte en todo el vuelo.
var _vault_com := -1.0                   # altura del centro del cuerpo sobre los pies en el vault
var _vault_ade := Vector3.ZERO           # posición del centro del cuerpo respecto a los pies en el vault
var _exit_ade := Vector3.ZERO            # adelanto que traía al soltar las manos: se deshace en unas décimas, sin tirón hacia atrás
var _exit_drop := 0.0
var _exit_sube := 0.0
var _sube := 0.0
var _cadera_y := 0.0
var _cadera_v := 0.0
const CADERA_ACEL := 30.0
var _exit_alto := INF                    # altura del centro de gravedad desde que suelta las manos: solo baja
var _exit_y0 := 0.0
var _alto_manos := 0.0
var _era_mortal := false
var _exit_t := 0.0

## El cuerpo no pega frenazos: el sitio de la cadera respecto a por donde va el atleta cambia de una postura a otra (al soltar las
## manos, al llevar los pies delante, al recibir) y ese cambio se reparte; antes la cadera se paraba en el aire un instante.
const NO_FRENA_V := 1.1                  # m/s que puede ganar o perder la cadera respecto a la carrera
var _nf_pos := Vector3.ZERO
var _nf_on := false
var _nf_vault := false
var _emp_lado := ""
const NO_FRENA_Y := 2.0                  # ...ni caer o subir de golpe al recibir
var _nf_y := 0.0
func _no_frena(st: int, dt: float) -> void:
	var r := ObstacleSensor.flat(pivot.global_position - player.global_position)
	var y := pivot.global_position.y - player.global_position.y
	var vuela: bool = st == PlayerController.State.AIR and not player.tricks.active and player.rail_hop.is_empty()
	if st == PlayerController.State.VAULT and player.vault.get("lanzado", false):
		vuela = true
		_nf_vault = true
	elif not _nf_on: _nf_vault = false
	if (vuela or (_nf_on and st == PlayerController.State.GROUND)) and player.horizontal_velocity().length() > 3.8:
		_nf_on = true
		var d := r - _nf_pos
		var mx := NO_FRENA_V * dt
		if d.length() > mx:
			var q := _nf_pos + d.normalized() * mx
			pivot.global_position += q - r
			r = q
		elif st == PlayerController.State.GROUND and absf(y - _nf_y) < NO_FRENA_Y * dt:
			_nf_on = false
		if _nf_vault and st != PlayerController.State.VAULT and absf(y - _nf_y) > NO_FRENA_Y * dt:
			var y2 := move_toward(_nf_y, y, NO_FRENA_Y * dt)
			pivot.global_position.y += y2 - y
			y = y2
	else:
		_nf_on = false
	_nf_pos = r
	_nf_y = y

func _vault_exit_height(st: int) -> void:
	if st == PlayerController.State.VAULT:
		_exit_drop = 0.0
		return
	if _vault_com >= 0.0:
		if st == PlayerController.State.AIR and player.tricks.active:
			_exit_drop = clampf(pivot.global_position.y - player.global_position.y - _vault_com, 0.0, 0.8)
			_exit_t = maxf(player.time_to_ground(), 0.2)
			_exit_sube = 1.0 if _era_mortal else 0.0
			_exit_alto = _alto_manos if player.tricks.takeoff_detail.contains("Kong") else INF
			_exit_y0 = _exit_alto
			if _centro_mano: _exit_drop = 0.0      # la altura ya la lleva _gira_en_centro
			_exit_ade = ObstacleSensor.flat(_vault_ade - (pivot.global_position - player.global_position)).limit_length(0.5)
		_vault_com = -1.0
	if st != PlayerController.State.AIR or not player.tricks.active:
		_exit_alto = INF
	if st != PlayerController.State.AIR:
		_exit_drop = 0.0
		_exit_ade = Vector3.ZERO
	pivot.global_position += _exit_ade * (1.0 - _smooth(player.state_time / 0.35))
	if _exit_drop > 0.0:
		# kong con mortal atrás: sube solo lo que da el empuje; la altura perdida al apoyarse se recupera ya cayendo
		pivot.global_position.y -= _exit_drop * (1.0 - pow(1.0 - clampf(player.time_to_ground() / _exit_t, 0.0, 1.0), 2.0))
	# Mortal que sale de un apoyo de manos: ya nada lo empuja. Aguanta la altura un instante y cae; jamás sube
	if _exit_alto < INF:
		var u := clampf(player.state_time / maxf(player.state_time + player.time_to_ground(), 0.1), 0.0, 1.0)
		var m := masa().y
		var suelo := player.sensor.ground_below(player.global_position + Vector3.UP * 0.3)
		if suelo == -INF: suelo = player.global_position.y - 1.0
		var y := minf(_exit_alto, lerpf(_exit_y0 - maxf(_exit_y0 - suelo - 0.95, 0.0) * u * u, m, _smooth((u - 0.7) / 0.3)))
		pivot.global_position.y += y - m
		if not _dry: _exit_alto = y

var _snap := 0.0
var _snap_hold := 0.0
var _snap_exit := -1.0

func _vault_snap(s: float, dt: float) -> float:
	var v: Dictionary = player.vault
	var kind := String(v.get("kind", ""))
	if kind in SNAP_SKIP or bool(v.get("mount", false)) or bool(v.get("gainer", false)) or float(v.get("depth", 0.0)) < 0.5 or kind == "Reverse Vault":
		return 0.0
	var p0: Vector3 = v.p0
	var dir: Vector3 = v.dir
	var front: float = v.front
	var depth: float = v.depth
	var top: float = v.top_y
	var lo := INF
	for p: Vector3 in _body_check_points(PlayerController.State.VAULT):
		var al := ObstacleSensor.flat(p - p0).dot(dir)
		if al > front - 0.05 and al < front + depth + 0.05:
			lo = minf(lo, p.y - top)
	var want := 0.0
	if lo != INF:
		want = clampf(lo - SNAP_CLEAR, 0.0, SNAP_MAX)
		_snap_hold = want
		_snap_exit = s
	elif _snap_exit >= 0.0 and s > _snap_exit:
		want = _snap_hold * (1.0 - _sm01((s - _snap_exit) / maxf(1.0 - _snap_exit, 0.05)))
	var suelta := _kong_suelta()
	if suelta >= 0.0 and s <= suelta:
		want *= DOBLE_PEGADO if _kong_doble() or player.vault.has("hands") else KONG_PEGADO                 # apoyado en los brazos: el pecho no se pega a la tapa (doblaba los codos más de 100°)
	if suelta >= 0.0 and s > suelta:
		# Kong: tras el empuje el cuerpo vuela en un solo arco; ya no se pega al muro (bajaba y luego botaba)
		want = minf(lerpf(-0.02, KONG_PEGA, _sm01((s - suelta) / 0.22)) * (1.0 - _sm01((s - 0.6) / 0.4)), want if lo != INF else INF)
	if kind in ["Speed Vault", "Lazy Vault", "Dash Vault"]:
		want *= _smooth((s - front / maxf(float(v.length), 0.1)) / 0.14)      # no se pega a la tapa hasta que las dos piernas ya van por encima
	_snap = lerpf(_snap, want, 1.0 - exp(-25.0 * maxf(dt, 0.0)))
	return _snap

const KONG_PEGA := 0.6
const GAINER_RECOGE := 0.07
const PIES_KONG := 0.6
const PALMA_ALTO := 0.082                # de la muñeca a la tapa con la palma plana (medido en la malla)
const BRAZO_EMPUJA := 0.62
const KONG_FIN := -0.02
const KONG_ALZA := 0.01
const CAB_ALZA := 0.02
const DOBLE_GIRO := 1.9
const DOBLE_EMP := -0.08
## Momento en que las manos sueltan el muro en un kong (-1 si no es un kong de los que empujan hacia arriba)
const GAINER_INC := 1.15
## Cuánto manda el "kong con mortal atrás" sobre la postura del kong (entra suave si se pide con las manos ya apoyadas)
func _kong_mortal() -> float:
	return _smooth(float(player.vault.get("lift", 0.0))) if player.kong_flip_s() >= 0.0 else 0.0

func _kong_suelta() -> float:
	if _kong_de_cabeza():
		return KONG_SUELTA
	if _kong_doble():
		return float(player.vault.hands[2][2])
	var kn := _kong_normal()
	return float(kn[1]) if not kn.is_empty() else -1.0

static func _sm01(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

const LIFT_SAMPLES := 32
var _lift_curve := PackedFloat32Array()
var _lift_key := ""
var _ensayado := false                  # se ha ensayado un movimiento en este fotograma: los brazos quedaron sin apoyar y hay que volver a colocarlos
var _dry := false                        # ensayo en seco (no se dibuja ni suena nada)

func _vault_lift(s: float) -> float:
	var v: Dictionary = player.vault
	if String(v.get("kind", "")) in ["Rendija", "Bar Swing", "Pole Spin"]:
		return 0.0                          # pasa POR DEBAJO de la barra: no se levanta el cuerpo
	var key := "%s|%s|%s" % [str(v.get("p0", Vector3.ZERO)), String(v.get("kind", "")), str(v.get("duration", 0.0))]
	if key != _lift_key:
		_lift_key = key
		_precompute_lift()
	if _lift_curve.is_empty():
		return 0.0
	var f := clampf(s, 0.0, 1.0) * LIFT_SAMPLES
	var i := mini(int(f), LIFT_SAMPLES - 1)
	return lerpf(_lift_curve[i], _lift_curve[i + 1], f - float(i))

func _precompute_lift() -> void:
	_lift_curve = PackedFloat32Array()
	if not is_inside_tree() or _dry:
		return
	# Ensayo en seco con el propio código del rig (muelles, IK de manos, apoyo sobre las manos y
	# anti-atravesamiento incluidos): se recorre el vault fotograma a fotograma sin dibujarlo, se
	# anota cuánto hay que subir el cuerpo y se restaura todo tal cual estaba.
	var saved := {"pose": pose.duplicate(), "vel": _pose_vel.duplicate(), "tilt": _tilt, "drop": body_drop,
		"voff": _vault_off, "yaw": _yaw, "rot": rotation, "piv": pivot.transform, "grab": grab_w, "wrap": wrap_w,
		"cw": contact_w.duplicate(), "plants": plants.duplicate(), "acc": _accel, "pspd": _prev_spd,
		"phase": phase, "gy": ground_y, "fb": _force_blend, "mr": _mocap_recent, "lp": last_phase, "lk": last_kind,
		"pos": player.global_position, "st_t": player.state_time, "dep": depen_offset, "snap": [_snap, _snap_hold, _snap_exit]}
	var dur: float = maxf(float(player.vault.get("duration", 0.7)), 0.1)
	var frames := clampi(int(ceil(dur * 60.0)), 4, 60)    # mismo paso que el juego (como mucho 60)
	var dt := dur / float(frames)
	var ys := PackedFloat32Array()
	_ensayado = true
	var ik_antes := _last_ik
	var puntos_antes := _last_targets
	_dry = true
	for f in frames + 1:
		var sp := float(f) / float(frames)
		player.state_time = sp * dur
		player.global_position = player._vault_point(minf(sp, 1.0))
		_process(dt)
		ys.append(maxf(depen_offset.y, 0.0))
	_last_ik = ik_antes
	_last_targets = puntos_antes
	_dry = false
	player.global_position = saved.pos
	player.state_time = saved.st_t
	pose = saved.pose
	_pose_vel = saved.vel
	for k in joints.keys():
		(joints[k] as Node3D).rotation = pose[k]
	_tilt = saved.tilt; body_drop = saved.drop; _vault_off = saved.voff; _yaw = saved.yaw
	_snap = saved.snap[0]; _snap_hold = saved.snap[1]; _snap_exit = saved.snap[2]
	rotation = saved.rot; pivot.transform = saved.piv; grab_w = saved.grab; wrap_w = saved.wrap
	contact_w = saved.cw; plants = saved.plants; _accel = saved.acc; _prev_spd = saved.pspd
	phase = saved.phase; ground_y = saved.gy; _force_blend = saved.fb; _mocap_recent = saved.mr
	last_phase = saved.lp; last_kind = saved.lk; depen_offset = saved.dep
	var raw := PackedFloat32Array()
	for i in LIFT_SAMPLES + 1:
		var fi := float(i) / float(LIFT_SAMPLES) * float(frames)
		var a := int(floor(fi))
		var m := 0.0
		for j in range(maxi(a - 1, 0), mini(a + 2, ys.size())):
			m = maxf(m, ys[j])
		raw.append(minf(m, 0.8))
	_finish_lift(raw)

func _finish_lift(raw: PackedFloat32Array) -> void:
	# Ensancha (máximo de las vecinas: sube antes y baja después) y suaviza
	var n := raw.size()
	var dil := PackedFloat32Array()
	for i in n:
		var m := 0.0
		for j in range(maxi(0, i - 3), mini(n, i + 4)):
			m = maxf(m, raw[j])
		dil.append(m)
	for pass_i in 3:
		var sm := PackedFloat32Array()
		for i in n:
			sm.append((dil[maxi(i - 1, 0)] + 2.0 * dil[i] + dil[mini(i + 1, n - 1)]) * 0.25)
		dil = sm
	for i in n:
		dil[i] = maxf(dil[i], raw[i])
	_lift_curve = dil

## Despegue pegado al obstáculo: no hay sitio para adelantar la rodilla (chocaría con la cara del
## muro); desde cerca se salta con las piernas atrás. Lejos (≥1,3 m), rodilla adelantada completa.
## Ventana de cruce del obstáculo (0..1): sube un poco antes de que los pies lleguen al borde de
## delante y baja al pasar el de detrás. Para que las piernas vayan arriba justo mientras cruzan.
func _step_low() -> bool:
	var v: Dictionary = player.vault
	return float(v.get("top_y", 0.0)) - float(v.get("y0", 0.0)) < 0.6

func _cross_w(s: float) -> float:
	var v: Dictionary = player.vault
	var length: float = maxf(float(v.get("length", 1.0)), 0.1)
	var fr: float = float(v.get("front", 0.5))
	var dp: float = float(v.get("depth", 0.6))
	var s_in := clampf((fr - 0.15) / length, 0.0, 1.0)
	var s_out := clampf((fr + dp + 0.15) / length, 0.0, 1.0)
	return _smooth((s - (s_in - 0.14)) / 0.14) * (1.0 - _smooth((s - s_out) / 0.1))

func _knee_room() -> float:
	return clampf((float(player.vault.get("front", 1.0)) - 0.45) / 0.85, 0.0, 1.0)

## Giro en farola: el brazo del lado del poste estirado agarrándolo a la altura del pecho, el
## otro abierto para equilibrar, piernas juntas que se recogen al despegar del suelo y el cuerpo
## inclinado hacia fuera por la fuerza del giro.
func _pole_spin_pose(p: Dictionary, s: float) -> Basis:
	var v: Dictionary = player.vault
	var sa: float = v.get("sa", 0.0)
	var side: float = v.get("side", 1.0)
	var reach := _smooth(s / maxf(sa, 0.05))                       # el brazo va al poste al llegar
	var k := clampf((s - sa) / maxf(1.0 - sa, 0.001), 0.0, 1.0)
	var swing := sin(PI * k)                                       # pies en el aire a mitad de vuelta
	var out := _smooth((k - 0.82) / 0.18)                          # suelta y vuelve a correr
	var grip := reach * (1.0 - out)
	var inner := "r" if side > 0.0 else "l"
	var outer := "l" if side > 0.0 else "r"
	var zs := side                                                 # z positiva abre el brazo derecho
	p["shoulder_" + inner].x = 0.15 * grip
	p["shoulder_" + inner].z = 1.0 * zs * grip                       # horizontal con el cuerpo inclinado
	p["elbow_" + inner].x = 0.25 * grip
	p["shoulder_" + outer].x = 0.25 * grip
	p["shoulder_" + outer].z = -0.85 * zs * grip
	p["elbow_" + outer].x = 0.45 * grip
	p.hip_l.x = lerpf(p.hip_l.x, 0.55 * swing + 0.1, grip)
	p.hip_r.x = lerpf(p.hip_r.x, 0.45 * swing + 0.1, grip)
	p.knee_l.x = lerpf(p.knee_l.x, -0.9 * swing - 0.15, grip)
	p.knee_r.x = lerpf(p.knee_r.x, -0.75 * swing - 0.15, grip)
	p.spine.x = 0.12 * grip
	p.spine.z = 0.15 * zs * grip
	_vdrop = 0.06 * swing
	return Basis(Vector3.BACK, 0.38 * side * grip * (0.5 + 0.5 * swing)) * Basis(Vector3.RIGHT, -0.12 * swing * grip)

## PASAVALLAS RÁPIDO con la mano izquierda. No es una postura que se desliza por encima: son cuatro tiempos, y cada pierna lleva el suyo.
##  batida   la derecha (la de fuera) se lanza arriba y hacia el lado mientras la izquierda empuja el suelo
##  subida   la izquierda la sigue y ya está a la altura de la tapa ANTES de que la cadera llegue al muro
##  cruce    cuerpo tumbado de costado sobre la mano, piernas largas y abiertas en zancada, el brazo libre equilibra
##  salida   la derecha baja primero a buscar el suelo, la izquierda pasa detrás y ya es la siguiente zancada
func _pasavallas(p: Dictionary, s: float, tumba := 1.0) -> Basis:
	var v: Dictionary = player.vault
	var largo := maxf(float(v.get("length", 1.0)), 0.1)
	var cara := float(v.get("front", 0.5)) / largo                       # la cadera en la cara de delante
	var fin := (float(v.get("front", 0.5)) + float(v.get("depth", 0.6))) / largo
	var a1 := _smooth(s / clampf(cara - 0.05, 0.07, 0.24))
	var a2 := _smooth((s - clampf(cara - 0.31, 0.0, 0.3)) / clampf(cara - 0.05, 0.08, 0.2))
	var sb := clampf(fin + 0.02, 0.4, 0.72)
	var b1 := _smooth((s - sb) / (1.14 - sb))          # sigue bajando al soltar el paso: nada llega antes y espera
	var b2 := _smooth((s - minf(sb + 0.08, 0.76)) / (1.12 - minf(sb + 0.08, 0.76)))
	# reloj del cruce (0 = llega a la cara, 1 = suelta la mano): NADA se queda quieto mientras corre
	var ini := maxf(cara - 0.16, 0.0)
	var u := clampf((s - ini) / maxf(clampf(fin + 0.3, 0.6, 0.92) - ini, 0.1), 0.0, 1.0)
	var arco := sin(PI * u)
	var baja := 1.0 - tumba                                              # lo que no se tumba el cuerpo lo suben las piernas
	# pierna de fuera: patea arriba y al lado, y BARRE hacia delante hasta buscar el suelo
	var r_x := lerpf(0.55, 1.5, _smooth(u * 1.1)) + baja * 0.9
	var r_z := lerpf(0.85, 0.12, _smooth((u - 0.2) / 0.8)) + baja * 0.5 * (1.0 - u)
	var r_k := -0.75 + 0.62 * sin(PI * clampf(u * 1.15, 0.0, 1.0))       # se estira de latigazo a mitad y se ablanda para recibir
	p.hip_r = Vector3(lerpf(lerpf(0.35, r_x, a1), 0.85, b1), 0.0, r_z * a1 * (1.0 - b1))
	p.knee_r = Vector3(lerpf(lerpf(-0.35, r_k, a1), -0.62, b1), 0.0, 0.0)
	# pierna de batida: empuja atrás, el talón sube al glúteo, la rodilla pasa junto al pecho y se abre otra vez atrás
	var l_x := lerpf(0.0, 1.35, _smooth(u / 0.55)) - 0.75 * _smooth((u - 0.6) / 0.4) + baja * 0.7
	var l_k := -1.0 - 0.95 * sin(PI * clampf(u * 1.25, 0.0, 1.0))
	p.hip_l = Vector3(lerpf(lerpf(-0.6, l_x, a2), -0.5, b2), 0.0, 0.45 * a2 * (1.0 - _smooth((u - 0.35) / 0.6)))
	p.knee_l = Vector3(lerpf(lerpf(-0.2, l_k, a2), -1.15, b2), 0.0, 0.0)
	p["ankle_r"] = Vector3(lerpf(-0.45, 0.15, u), 0.0, 0.0)
	p["ankle_l"] = Vector3(-0.45 * a2 * (1.0 - u), 0.0, 0.0)
	# tronco: entra encogido y girado hacia la mano, y se abre y se endereza al empujar
	var entra := a1 * (1.0 - _smooth((u - 0.35) / 0.5))
	p.spine = Vector3(-0.42 * entra - 0.2 * b1, lerpf(0.32, -0.3, _smooth(u)) * a1 * (1.0 - b2), 0.0)
	p.neck = Vector3(0.28 * entra + 0.1 * arco, lerpf(-0.2, 0.2, _smooth(u)) * a1 * (1.0 - b2), 0.0)
	# el brazo de apoyo busca la tapa; al empujar sale atrás, como en la carrera
	p.shoulder_l = Vector3(lerpf(0.75 * a1, -0.75, _smooth((u - 0.62) / 0.38)), 0.0, -0.22 * (1.0 - b1))
	p.elbow_l = Vector3(lerpf(0.5, 1.0, b1), 0.0, 0.0)
	# brazo libre: sube por delante, abre por fuera y arriba en el cruce y vuelve delante para el primer paso
	var gira := _smooth(u)
	p.shoulder_r = Vector3(lerpf(lerpf(0.9, -0.7, _smooth(u / 0.6)), 0.85, _smooth((u - 0.6) / 0.4)) * a1, 0.0, 0.25 + 1.15 * arco)
	p.elbow_r = Vector3(lerpf(1.1, 0.35, arco) + 0.15 * gira, 0.0, 0.0)
	if speed_vault_clip and speed_vault_mocap_w > 0.0:
		var mp := speed_vault_clip.pose_at(lerpf(float(speed_vault_clip.takeoff), float(speed_vault_clip.land), s))
		for k in mp.keys():
			if not String(k) in ["neck"]: mp.erase(k)       # de la captura, la mirada: piernas y brazos van con el muro que hay
		_apply_clip(p, mp, 0.35)
		vault_mocap = true
	_force_blend = 38.0
	# el cuerpo rueda sobre la mano: se tumba, llega al máximo encima del muro y vuelve, sin pararse
	var rueda := maxf(0.45 * a1 * (1.0 - u), pow(arco, 0.8)) * (1.0 - b2)
	return Basis(Vector3.BACK, 0.95 * rueda * tumba) * Basis(Vector3.UP, lerpf(0.42, -0.22, _smooth(u)) * a1 * (1.0 - b2)) * Basis(Vector3.RIGHT, (lerpf(-0.16, 0.2, _smooth(u))) * a1 * (1.0 - b2))

## DASH: pies por delante. Las rodillas suben al pecho antes de llegar, las piernas se estiran por encima, la cadera pasa rasante y las
## manos caen al canto por detrás y empujan; baja una pierna y luego la otra, ya corriendo.
func _pasa_sentado(p: Dictionary, s: float) -> Basis:
	var v: Dictionary = player.vault
	var largo := maxf(float(v.get("length", 1.0)), 0.1)
	var cara := float(v.get("front", 0.5)) / largo
	var fin := (float(v.get("front", 0.5)) + float(v.get("depth", 0.6))) / largo
	var sale := clampf(fin + 0.12, 0.45, 0.72)
	var sube := clampf(cara - 0.12, 0.07, 0.24)
	var ini := maxf(cara - 0.22, 0.0)
	for sd in ["r", "l"]:
		var der: bool = sd == "r"
		var r := 0.0 if der else 0.06                                     # una pierna siempre por delante de la otra: tijera, no bloque
		var a := _smooth((s - r * 0.6) / sube)                            # recoge
		var u := clampf((s - ini - r) / maxf(sale + 0.06 - ini, 0.1), 0.0, 1.0)      # patada: sale, se estira y cae, sin pararse
		var b := _smooth((s - sale - (0.0 if der else 0.1)) / (1.02 - sale - (0.0 if der else 0.1)))       # baja a buscar el suelo
		var cad := lerpf(0.25 if der else -0.4, 2.15 - 0.95 * u * u + 0.12 * sin(PI * u), a)
		var rod := lerpf(-0.5, lerpf(-2.35, -0.12, _smooth(u * 1.5)) - 0.5 * _smooth((u - 0.7) / 0.3), a)
		p["hip_" + sd] = Vector3(lerpf(cad, 0.85 if der else -0.4, b), 0.0, (0.1 if der else -0.1) * (1.0 - b))
		p["knee_" + sd] = Vector3(lerpf(rod, -0.6 if der else -1.15, b), 0.0, 0.0)
	var u2 := clampf((s - ini) / maxf(sale + 0.16 - ini, 0.1), 0.0, 1.0)
	var salida := _smooth((s - sale) / (1.02 - sale))
	p.spine = Vector3(lerpf(-0.38, -0.05, _smooth(u2 * 1.4)) * _smooth(s / 0.1) - 0.2 * salida, 0.16 * sin(TAU * u2), 0.0)
	p.neck = Vector3(-0.16 * sin(PI * u2) + 0.12 * salida, 0.0, 0.0)
	# brazos: suben con el salto, caen al canto, y al empujar salen uno detrás y otro delante
	var manos := _smooth((s - cara + 0.1) / 0.16)
	p.shoulder_l = Vector3(lerpf(lerpf(1.25, -0.8, manos), -0.75, salida), 0.0, -0.35 * (1.0 - salida))
	p.shoulder_r = Vector3(lerpf(lerpf(1.25, -0.8, manos), 0.85, salida), 0.0, 0.35 * (1.0 - salida))
	p.elbow_l = Vector3(lerpf(lerpf(0.9, 0.25, manos), 0.9, salida), 0.0, 0.0)
	p.elbow_r = Vector3(lerpf(lerpf(0.9, 0.25, manos), 1.1, salida), 0.0, 0.0)
	_force_blend = 38.0
	return Basis(Vector3.RIGHT, -0.3 * _smooth(s / 0.08) * (1.0 - _smooth((s - ini) / 0.16)) + 0.72 * pow(sin(PI * u2), 0.9))

## REVERSO: llega mirando al frente con los pies ya de lado, planta la mano izquierda en el canto y bate. La mano frena ese lado y la
## inercia lleva el otro hacia delante: gira hacia la IZQUIERDA, con la cadera tirando y los hombros detrás, y pasa DE ESPALDAS sobre el brazo
## estirado: tronco echado atrás, rodillas al pecho, el otro brazo arriba y la mirada por encima del hombro hacia donde cae.
func _reverso(p: Dictionary, s: float) -> Basis:
	var hs: Array = player.vault.get("hands", VAULT_HANDS["Reverse Vault"])
	var m1 := float(hs[0][2])
	var sb := float(player.vault.get("bate", 0.0))
	var u := clampf((s - sb * 0.7) / (1.0 - sb * 0.7), 0.0, 1.0)
	var va := _smooth(s / maxf(sb, 0.01))                          # último paso: el brazo va al canto
	var giro := u + 0.13 * sin(TAU * u)                            # una vuelta entera sin pararse: enseguida está de espaldas al muro
	var ab := _smooth((u - 0.56) / 0.5)                            # abre para caer corriendo
	# siempre va por delante la parte de arriba: entra inclinado sobre la mano, se da la vuelta y pasa tirado de espaldas; las piernas, las últimas
	var echa := _smooth((s - m1 + 0.25) / 0.2) * (1.0 - _smooth((u - 0.42) / 0.42))
	var rr := _smooth(u / 0.18) * (1.0 - _smooth((u - 0.9) / 0.22))      # la pierna de fuera sube la primera y es la última en bajar
	var recta := _smooth((u - 0.62) / 0.22)                        # y pasa estirada del todo, arriba
	var rl := _smooth((u - 0.03) / 0.17) * (1.0 - _smooth((u - 0.62) / 0.5))
	p.hip_r = Vector3(lerpf(lerpf(0.5, 0.92, ab), lerpf(2.42, 1.9, recta), rr), 0.0, 0.1)
	p.knee_r = Vector3(lerpf(lerpf(-0.7, -0.08, ab), lerpf(-1.35 - 0.15 * sin(PI * u), -0.04, recta), rr), 0.0, 0.0)
	p.hip_l = Vector3(lerpf(lerpf(-0.45, 0.1, ab), 2.55, rl), 0.0, -0.08)
	p.knee_l = Vector3(lerpf(lerpf(-0.15, -0.3, ab), -1.2, rl), 0.0, 0.0)
	p["ankle_r"] = Vector3(lerpf(-0.3 * rr, 0.3, recta), 0.0, 0.0)
	p["ankle_l"] = Vector3(lerpf(-0.5, -0.3, _smooth(u / 0.2)) * (1.0 - ab), 0.0, 0.0)
	# brazo de apoyo: recto, empuja y se suelta; ya no vuelve al muro. Se recoge en el pecho para girar más deprisa y sale al braceo
	var fl := sin(PI * clampf(s / maxf(sb * 1.3, 0.01), 0.0, 1.0))      # la pierna de batida cede y dispara
	p.hip_l += Vector3(0.35 * fl, 0.0, 0.0)
	p.knee_l -= Vector3(0.75 * fl, 0.0, 0.0)
	var suelta := _smooth((s - m1) / 0.14)
	p.shoulder_l = Vector3(lerpf(lerpf(0.3, 1.15, va), lerpf(1.05, -0.75, ab), suelta), 0.0, lerpf(lerpf(-0.2, -0.6, clampf(u * 6.0, 0.0, 1.0)), lerpf(0.25, -0.16, ab), suelta))
	p.elbow_l = Vector3(lerpf(0.06, lerpf(1.6, 0.85, ab), suelta), 0.0, 0.0)
	# brazo libre: sube con la batida, se dobla junto a la cabeza y baja delante para el primer paso
	var sube := _smooth(u / 0.22)
	p.shoulder_r = Vector3(lerpf(lerpf(0.2, 1.75, sube), 0.85, ab), 0.0, lerpf(0.5, 0.16, ab))
	p.elbow_r = Vector3(lerpf(lerpf(0.5, 2.1, _smooth(u / 0.24)), 1.1, ab), 0.0, 0.0)
	p.spine = Vector3(-0.3 * rr - 0.2 * ab - 0.18 * fl, -0.34 * sin(PI * clampf(u / 0.7, 0.0, 1.0)), 0.0)      # la cadera va por delante de los hombros
	p.neck = Vector3(-0.12 * echa + 0.12 * ab, 0.75 * (_smooth((u - 0.4) / 0.14) * (1.0 - _smooth((u - 0.7) / 0.3)) - _smooth(u / 0.1) * (1.0 - _smooth((u - 0.26) / 0.14))), 0.0)      # mira al frente, y vuelve a buscarlo por el otro lado
	_force_blend = 40.0
	# la cabeza cae hacia donde va, dé la cara o la espalda: de frente es inclinarse, de espaldas es tirarse hacia atrás
	var b := Basis(Vector3.RIGHT, -0.22 * va * (1.0 - echa) * (1.0 - _smooth(u / 0.5)) - 0.95 * echa) * Basis(Vector3.UP, TAU * giro) \
		* Basis(Vector3.RIGHT, -0.12 * ab)
	if float(player.vault.get("lado", 1.0)) > 0.0: return b
	for k in ["hip_", "knee_", "ankle_", "shoulder_", "elbow_"]:          # con la mano derecha, lo mismo en el espejo
		var iz: Vector3 = p[k + "l"]
		p[k + "l"] = (p[k + "r"] as Vector3) * Vector3(1, -1, -1)
		p[k + "r"] = iz * Vector3(1, -1, -1)
	p.spine *= Vector3(1, -1, -1)
	p.neck *= Vector3(1, -1, -1)
	var q := b.get_rotation_quaternion()
	return Basis(Quaternion(q.x, -q.y, -q.z, q.w))

func _vault_pose(p: Dictionary) -> Basis:
	_vdrop = 0.0
	var s := _s_override if _s_override >= 0.0 else player.vault_progress()
	var kind: String = player.vault.get("kind", "Speed Vault")
	var arc := sin(s * PI)
	if kind == "Rendija":
		mocap_active = "rendija"
		_force_blend = 40.0
		if not player.vault.has("lado"):
			player.vault["lado"] = 1.0 if (pose.get("hip_l", Vector3.ZERO) as Vector3).x >= (pose.get("hip_r", Vector3.ZERO) as Vector3).x else -1.0
		if player.vault.get("cabeza", false):
			var rc := Rendija.pose_cabeza(player.vault, s, p, COM_HEIGHT)
			_vdrop = rc[1]
			pies_punta = -0.62 * float(rc[3])
			return _de_hombro(Basis(Vector3.RIGHT, -float(rc[0])), rc[2])
		var rp := Rendija.pose(player.vault, s, p, COM_HEIGHT)
		_vdrop = rp[1]
		return rp[0]
	if kind == "Bar Swing" and bar_swing_clip:
		# Captura completa: agarre con los brazos arriba, piernas por delante bajo la barra y suelta
		var bf := lerpf(float(PlayerController.BAR_SWING_F0), float(PlayerController.BAR_SWING_F1), s)
		var mp := bar_swing_clip.pose_at(bf)
		for k in mp.keys():
			if p.has(k):
				p[k] = mp[k]
		mocap_active = "bar_swing"
		_force_blend = 40.0
		var bi := mini(int(bf), bar_swing_clip.pitch.size() - 2)
		var bp := lerpf(bar_swing_clip.pitch[bi], bar_swing_clip.pitch[bi + 1], bf - float(bi))
		return Basis(Vector3.RIGHT, bar_swing_pitch_sign * bp)
	if kind == "Pole Spin":
		return _pole_spin_pose(p, s)
	match kind:
		"Kong Vault":
			# Tres fases como un kong real: se lanza con los brazos al frente (tronco a ~60°),
			# apoya y empuja mientras las piernas recogidas pasan entre los brazos, y sale con las
			# piernas delante, el tronco enderezándose y los brazos al frente para equilibrar
			# El tronco sigue inclinado hacia delante mientras las piernas pasan bajo el pecho y solo
			# se endereza al final (no queda erguido y "sentado" encima del obstáculo)
			# Muro ancho: la plancha dura hasta el apoyo (en el centro o al final) y el resto se desplaza
			var k0: float = player.vault.get("k0", 0.28)
			k0 = clampf(k0, 0.1, 0.6)
			var kn := _kong_normal()
			if not kn.is_empty():
				k0 = kn[0]
			var s1 := s
			# Recogido hasta pasar entero el borde de detrás: no estira las piernas encima del muro
			var hold := 1.0 - _smooth((s - _kong_clear_s()) / 0.1)
			s = s * 0.28 / k0 if s < k0 else 0.28 + (s - k0) * 0.72 / (1.0 - k0)
			var dive := _smooth(s / 0.3) * (1.0 - _smooth((s - 0.5) / 0.45))
			if player.vault.get("gainer", false) and kn.is_empty():
				# Kong gainer: tras el apoyo sube las rodillas al pecho y se endereza ya agrupado
				# para empezar el giro atrás encima del obstáculo
				var tg := _smooth(s / 0.22) * (1.0 - _smooth((s - 0.2) / 0.22))
				_tuck_pose(p, _smooth((s - 0.12) / 0.2))
				var ag := lerpf(2.6, 1.4, _smooth((s - 0.12) / 0.15))
				ag = lerpf(ag, 2.4, _smooth((s - 0.3) / 0.12))
				p.shoulder_l.x = ag; p.shoulder_r.x = ag
				p.shoulder_l.z = -0.2; p.shoulder_r.z = 0.2
				p.neck.x = 0.35 * tg
				return Basis(Vector3.RIGHT, -0.95 * tg + 0.25 * _smooth((s - 0.3) / 0.12))
			# estirado hasta que las manos tocan; entonces suben las rodillas entre los brazos
			var tk0 := 0.15 if kn.is_empty() else (0.19 if float(kn[2]) > 0.0 else 0.25)      # caja larga: las rodillas entran antes entre los brazos
			var tkd := 0.2 if kn.is_empty() else 0.15
			var tk := _smooth((s - tk0) / tkd) * (1.0 - _smooth((s - (0.62 if kn.is_empty() else 0.84)) / (0.22 if kn.is_empty() else 0.16)))
			tk = maxf(tk, _smooth((s - tk0) / tkd) * hold)
			_kong_pass(p, tk)
			var arms := lerpf(2.6, 1.55, _smooth((s - 0.2) / 0.2))
			arms = lerpf(arms, 1.15, _smooth((s - 0.55) / 0.25))
			p.shoulder_l.x = arms; p.shoulder_r.x = arms
			p.shoulder_l.z = -0.18; p.shoulder_r.z = 0.18
			p.elbow_l.x = lerpf(0.15, 0.45, _smooth((s - 0.5) / 0.3)); p.elbow_r.x = p.elbow_l.x
			p.neck.x = 0.4 * dive + 0.05
			_apply(p, KONG_PLANCHA, dive * (1.0 - tk))
			# Pegado al obstáculo: las dos piernas estiradas atrás (la recogida rozaría la cara del muro)
			_apply(p, {"hip_r": Vector3(-0.06, 0, 0.06), "knee_r": Vector3(-0.28, 0, 0)}, dive * (1.0 - tk) * (1.0 - _knee_room()))
			_apply(p, KONG_TAKEOFF, (1.0 - _smooth(s / 0.24)) * _knee_room())
			# Despegue pegado al muro: las dos piernas atrás desde el primer instante (la de delante de
			# la zancada de carrera rozaría la cara del obstáculo)
			_apply(p, KONG_CLOSE_TAKEOFF, (1.0 - _smooth(s / 0.3)) * (1.0 - _knee_room()))
			if not kn.is_empty():
				# empuja y sale lanzado: brazos atrás y rodillas en el pecho hasta que toca preparar la caída
				p.spine.x *= 0.5
				var gz := _kong_mortal()
				_apply(p, KONG_ATRAS, _smooth((s1 - float(kn[1]) + 0.24) / 0.13) * (1.0 - gz))      # rápido: al soltar, la mano sale atrás y no se arrastra por la tapa
				_apply(p, KONG_EXIT_LEGS, _smooth((s - 0.86) / 0.14) * 0.6)
				# tumbado hasta el empuje; al soltar las manos el pecho se levanta (no sale de cabeza)
				var alza := _smooth((s1 - float(kn[1]) + KONG_ALZA) / 0.16)
				var inc := lerpf(1.5 * _smooth(s / 0.3), 0.5, alza) * (1.0 - 0.4 * _smooth((s - 0.75) / 0.25))
				if gz > 0.0:
					# Kong con mortal atrás: el pecho sube ya mientras las manos empujan, los hombros encima de los brazos rectos
					# las rodillas entran entre los brazos en cuanto las manos tocan: los pies salvan el canto recogidos
					var rec_g := _smooth((s1 - float(kn[0]) + GAINER_RECOGE) / 0.1) * gz
					for k in ["hip_l", "hip_r", "knee_l", "knee_r"]:
						p[k] = (p[k] as Vector3).lerp(KONG_PASS[k], rec_g)
					p.spine = (p.spine as Vector3).lerp(KONG_PASS.spine, rec_g)
					var em := _smooth((s1 - float(kn[0]) + 0.02) / maxf(player.kong_flip_s() - float(kn[0]), 0.05))
					inc = lerpf(inc, lerpf(1.2 * _smooth(s / 0.28), GAINER_INC, em), gz)
					p.spine.x *= 1.0 - 0.9 * em * gz
					pies_punta = -PIES_KONG * em * gz      # los pies pasan estirados: la puntera no cuelga hacia la tapa
					p.neck.x = lerpf(p.neck.x, 0.35, em * gz)
				inc = _kong_a_carrera(p, s1, float(kn[1]), inc)
				return Basis(Vector3.RIGHT, -inc)
			_apply(p, KONG_EXIT_LEGS, _smooth((s - 0.55) / 0.3) * (1.0 - hold))
			if player.vault.has("hands") and not player.vault.get("gainer", false):
				_apply(p, KONG_ATRAS, _smooth((s1 - float(player.vault.hands[0][2]) + 0.06) / 0.13))      # tras empujar, brazos atrás
			p.spine.x -= 0.15 * _smooth((s - 0.6) / 0.3)          # sale algo inclinado hacia delante, no echado atrás
			var inc2 := 1.05 * maxf(dive, 0.55 * hold * _smooth((s - 0.2) / 0.1)) + 0.22 * _smooth((s - 0.6) / 0.3)
			return Basis(Vector3.RIGHT, -_kong_a_carrera(p, s1, float(player.vault.hands[0][2]) if player.vault.has("hands") else 0.5, inc2))
		"Plancha Over":
			# Igual que la plancha back hasta la plancha; después empuja y la cadera pasa sobre las
			# manos: se agrupa y se endereza encima del muro para el mortal atrás al otro lado
			var reach_o := _smooth(s / 0.18)
			var pl_o := _smooth((s - 0.16) / 0.26) * (1.0 - _smooth((s - 0.44) / 0.14))
			var tk_o := _smooth((s - 0.44) / 0.14)
			var crouch_o := reach_o * (1.0 - _smooth((s - 0.16) / 0.2))
			_tuck_pose(p, maxf(0.55 * crouch_o, tk_o))
			var arm_o := lerpf(0.3, 1.5, reach_o)
			arm_o = lerpf(arm_o, 2.4, _smooth((s - 0.5) / 0.12))
			p.shoulder_l.x = arm_o; p.shoulder_r.x = arm_o
			p.shoulder_l.z = -0.18; p.shoulder_r.z = 0.18
			if pl_o > 0.0:
				_apply(p, {"hip_l": Vector3(-0.15, 0, -0.03), "hip_r": Vector3(-0.15, 0, 0.03),
					"knee_l": Vector3(-0.05, 0, 0), "knee_r": Vector3(-0.05, 0, 0), "spine": Vector3(-0.1, 0, 0),
					"neck": Vector3(0.5, 0, 0)}, pl_o)
			return Basis(Vector3.RIGHT, -0.55 * crouch_o - 1.75 * pl_o + 0.2 * tk_o)
		"Plancha Back":
			# Manos al muro bajo · patada arriba hasta la plancha (cuerpo casi horizontal, piernas
			# estiradas atrás) · empuje de brazos: las piernas bajan bajo el cuerpo y queda de pie
			# en el aire con los brazos arriba, listo para el mortal atrás
			var reach := _smooth(s / 0.18)
			var pl := _smooth((s - 0.16) / 0.3) * (1.0 - _smooth((s - 0.58) / 0.2))
			var snap := _smooth((s - 0.6) / 0.2)
			var crouch := reach * (1.0 - _smooth((s - 0.16) / 0.2))
			_tuck_pose(p, 0.55 * crouch + 0.35 * snap * (1.0 - _smooth((s - 0.82) / 0.15)))
			var arm := lerpf(0.3, 1.5, reach)
			arm = lerpf(arm, 3.0, snap)
			p.shoulder_l.x = arm; p.shoulder_r.x = arm
			p.shoulder_l.z = -0.18; p.shoulder_r.z = 0.18
			p.elbow_l.x = 0.1; p.elbow_r.x = 0.1
			if pl > 0.0:
				# Plancha: piernas juntas y estiradas hacia atrás, cuerpo en línea
				_apply(p, {"hip_l": Vector3(-0.15, 0, -0.03), "hip_r": Vector3(-0.15, 0, 0.03),
					"knee_l": Vector3(-0.05, 0, 0), "knee_r": Vector3(-0.05, 0, 0), "spine": Vector3(-0.1, 0, 0),
					"neck": Vector3(0.5, 0, 0)}, pl)
			p.spine.x += 0.18 * _smooth((s - 0.82) / 0.18)            # arqueo al iniciar el mortal
			var pitch := -0.55 * crouch - 1.75 * pl + 0.18 * _smooth((s - 0.85) / 0.15)    # piernas por encima de la horizontal
			return Basis(Vector3.RIGHT, pitch)
		"Kong Up":
			# KONG UP: plancha con los brazos por delante, manos al borde, las piernas se recogen
			# bajo el pecho y siguen recogidas hasta posar los pies encima (cae en cuclillas, como
			# una precisión), sin estirarse en el aire
			var reach_u := _smooth(s / 0.25)
			var tk_u := _smooth((s - 0.18) / 0.22)
			_apply(p, KONG_PLANCHA, reach_u * (1.0 - tk_u))
			_apply(p, KONG_TAKEOFF, (1.0 - _smooth(s / 0.2)) * _knee_room())
			var tku := tk_u * (1.0 - 0.35 * _smooth((s - 0.82) / 0.18))
			_kong_pass(p, tku)
			_vdrop = 0.48 * tku                # recogido: el cuerpo baja y los pies pasan a ras del borde
			p.shoulder_l.x = lerpf(lerpf(1.2, 2.7, reach_u), 1.0, _smooth((s - 0.35) / 0.4)); p.shoulder_r.x = p.shoulder_l.x
			p.shoulder_l.z = -0.2; p.shoulder_r.z = 0.2
			p.elbow_l.x = lerpf(0.15, 0.5, _smooth((s - 0.4) / 0.3)); p.elbow_r.x = p.elbow_l.x
			p.neck.x = 0.45 * reach_u * (1.0 - _smooth((s - 0.5) / 0.3)) + 0.1
			var lean_u := reach_u * (1.0 - _smooth((s - 0.45) / 0.4))
			return Basis(Vector3.RIGHT, -0.95 * lean_u - 0.3 * _smooth((s - 0.6) / 0.3) * (1.0 - _smooth((s - 0.9) / 0.1)))
		"Dive Kong":
			# Llega en plancha con los brazos estirados por delante; recoge las piernas entre los
			# brazos sobre el obstáculo y se endereza para caer (o quedar de pie arriba)
			# (recogidas hasta que los pies han pasado el borde de detrás: así no hay que alzar el cuerpo de golpe)
			var pasa := _kong_clear_s()
			var pk := _smooth(s / 0.4) * (1.0 - _smooth((s - pasa) / 0.2))
			_kong_pass(p, pk)
			if _kong_de_cabeza():
				# las rodillas suben entre los brazos con la espalda larga: no se hace una bola
				p.spine.x *= 0.45
			p.shoulder_l.x = lerpf(3.0, 0.4, _smooth(s / (0.5 if _kong_de_cabeza() else 0.7))); p.shoulder_r.x = p.shoulder_l.x
			p.elbow_l.x = 0.12; p.elbow_r.x = 0.12
			p.neck.x = 0.45 * (1.0 - s)
			if _kong_de_cabeza():
				pk = _smooth(s / 0.3) * (1.0 - _smooth((s - 0.86) / 0.14))
				_kong_pass(p, pk)
				p.spine.x *= 0.45
				p.neck.x = lerpf(0.45, 0.3, s)
				p.shoulder_l.x = lerpf(2.6, 0.5, _smooth(s / 0.42)); p.shoulder_r.x = p.shoulder_l.x
				_apply(p, KONG_ATRAS, _smooth((s - KONG_SUELTA + 0.14) / 0.2))      # con la mano aún apoyada: al soltar sale directa atrás
				_apply(p, KONG_EXIT_LEGS, _smooth((s - 0.88) / 0.12) * 0.6)
			else:
				_apply(p, KONG_EXIT_LEGS, _smooth((s - pasa) / 0.25))
			var p0k := float(player.vault.get("pitch0", 0.0))
			if p0k > 0.3:
				# Viene ya de cabeza: sigue tumbado con la cadera alta hasta empujar con las manos; no se pone de pie antes
				# y al soltarlas levanta el pecho
				return Basis(Vector3.RIGHT, -lerpf(lerpf(p0k, 1.15, _smooth(s / 0.35)), 0.5, _smooth((s - KONG_SUELTA + CAB_ALZA) / 0.24)) * (1.0 - 0.4 * _smooth((s - 0.75) / 0.25)))
			# Se tumba en plancha en el primer cuarto (sin saltos de orientación) y se endereza al final
			return Basis(Vector3.RIGHT, -1.15 * minf(_smooth(s / 0.22), sin(PI * (0.3 + 0.7 * s))))
		"Double Kong":
			# DOBLE KONG: plancha hasta el primer apoyo · empuja y sigue estirado (piernas atrás, sin
			# recogerlas) para llegar al segundo apoyo · en el segundo el cuerpo llega casi vertical
			# sobre las manos · ahí recoge las piernas entre los brazos, se endereza y solo pasado el
			# borde de detrás baja las piernas para caer de pie
			var hs2: Array = player.vault.get("hands", VAULT_HANDS["Double Kong"])
			var a1 := 0.18
			var b1 := 0.38
			var a2 := 0.55
			var b2 := 0.74
			if hs2.size() >= 4:
				a1 = float(hs2[0][1]); b1 = float(hs2[0][2]); a2 = float(hs2[2][1]); b2 = float(hs2[2][2])
			var clr := maxf(_kong_clear_s(), b2 + 0.04)
			var pre := _smooth(s / maxf(a1, 0.05))
			var m0 := lerpf(a1, b1, 0.5)                      # empieza a verticalizar en el primer empuje
			var mid := _smooth((s - m0) / maxf(a2 - m0, 0.05))
			var tk2 := _smooth((s - a2 - 0.03) / 0.11) * (1.0 - _smooth((s - clr) / 0.1))
			var ext := _smooth((s - clr) / 0.12)
			# Cuerpo lanzado: brazos al frente, piernas atrás algo escalonadas (no un tablón)
			_apply(p, KONG_PLANCHA, 1.0)
			_apply(p, KONG_TAKEOFF, (1.0 - _smooth(s / maxf(a1 * 0.7, 0.06))) * _knee_room())      # las dos piernas atrás ANTES de tocar: ninguna rodilla cuelga junto al canto
			_apply(p, {"hip_r": Vector3(-0.16, 0, 0.06), "knee_r": Vector3(-0.22, 0, 0)}, _smooth(s / maxf(a1 * 0.7, 0.06)))
			# Llegando al segundo apoyo casi vertical: cadera algo carpada y la mirada a las manos
			_apply(p, {"hip_l": Vector3(0.55, 0, -0.03), "hip_r": Vector3(0.5, 0, 0.03), "neck": Vector3(0.7, 0, 0),
				"shoulder_l": Vector3(2.95, 0, -0.15), "shoulder_r": Vector3(2.95, 0, 0.15)}, mid * (1.0 - tk2))
			if tk2 > 0.0:
				var tp := {}
				for k in ["spine", "neck", "hip_l", "hip_r", "knee_l", "knee_r", "shoulder_l", "shoulder_r", "elbow_l", "elbow_r"]:
					tp[k] = p[k]
				_kong_pass(tp, 1.0)
				_apply(p, tp, tk2)
			_apply(p, KONG_EXIT_LEGS, ext)
			_apply(p, KONG_ATRAS, _smooth((s - b2 + 0.12) / 0.16))      # tras el segundo empuje, brazos atrás
			# Inclinación: plancha (~60°) → casi vertical en el segundo apoyo (cadera sobre las
			# manos y piernas arriba, ~130°) → las piernas bajan recogidas entre los brazos, se
			# endereza y queda de pie al pasar el muro
			var tilt2 := -1.05 * pre
			tilt2 = lerpf(tilt2, -DOBLE_GIRO, mid)
			tilt2 = lerpf(tilt2, -0.2, _smooth((s - a2 - 0.08) / maxf(clr - a2 - 0.04, 0.08)))
			tilt2 = lerpf(tilt2, 0.0, ext)
			return Basis(Vector3.RIGHT, tilt2)
		"Kash Vault":
			# KASH: kong (manos al borde y piernas recogidas bajo el pecho) y, aún encima del
			# obstáculo, las piernas se lanzan juntas al frente por encima (dash) y las manos empujan
			# atrás; las piernas nunca cuelgan sobre la caja y bajan al pasar el borde de detrás
			var cw := _cross_w(s)
			var pre_k := _smooth(s / 0.22)
			var pass_k := _smooth((s - 0.18) / 0.16) * (1.0 - _smooth((s - 0.42) / 0.14))
			var dash := _smooth((s - 0.4) / 0.16) * (1.0 - _smooth((s - _kong_clear_s()) / 0.12))
			_apply(p, KONG_PLANCHA, pre_k * (1.0 - pass_k) * (1.0 - dash))
			_apply(p, KONG_PASS, pass_k)
			_apply(p, {"spine": Vector3(-0.45, 0, 0), "neck": Vector3(0.25, 0, 0),
				"hip_l": Vector3(1.55, 0, -0.06), "hip_r": Vector3(1.45, 0, 0.06),
				"knee_l": Vector3(-0.22, 0, 0), "knee_r": Vector3(-0.32, 0, 0),
				"shoulder_l": Vector3(-0.55, 0, -0.25), "shoulder_r": Vector3(-0.5, 0, 0.25),
				"elbow_l": Vector3(0.3, 0, 0), "elbow_r": Vector3(0.3, 0, 0)}, dash)
			_apply(p, KONG_EXIT_LEGS, _smooth((s - _kong_clear_s()) / 0.12))
			_apply(p, {"hip_l": Vector3(0.9, 0, 0), "hip_r": Vector3(0.85, 0, 0)}, cw * (1.0 - maxf(pass_k, dash)))
			# Tronco inclinado mientras las piernas pasan bajo el pecho (cadera alta sobre las manos)
			return Basis(Vector3.RIGHT, -0.95 * pre_k * (1.0 - _smooth((s - 0.42) / 0.18)) + 0.3 * dash)
		"Reverse Vault":
			return _reverso(p, s)
		"Thief Vault":
			arc = clampf(sin(s * PI) * 1.7, 0.0, 1.0)    # la postura se forma ya al despegar
			# Piernas primero, juntas y rasantes; una mano atrás sobre el obstáculo, la otra delante
			# para equilibrar; tronco algo girado hacia la mano de apoyo
			p.hip_l.x = 1.35 * arc; p.hip_r.x = 1.2 * arc
			p.knee_l.x = -0.35 * arc; p.knee_r.x = -0.5 * arc
			p.shoulder_r.x = -0.9 * arc; p.shoulder_r.z = 0.35 * arc
			p.shoulder_l.x = 1.3 * arc; p.shoulder_l.z = -0.4 * arc
			p.spine.x = 0.2 * arc
			return Basis(Vector3.UP, 0.45 * arc) * Basis(Vector3.RIGHT, 0.32 * arc)
		"Turn Vault":
			# TURN VAULT: dos manos sobre el obstáculo, la cadera sube y las piernas van recogidas a un
			# lado (por encima de la tapa) mientras el cuerpo gira media vuelta; las piernas solo
			# bajan pasado el borde, y al final quedan bajo el cuerpo (sin meterse en la pared)
			var cw2 := _cross_w(s)
			var turn := _ease_in_out(clampf((s - 0.15) / 0.7, 0.0, 1.0))
			var up_t := maxf(clampf(sin(s * PI) * 1.7, 0.0, 1.0), cw2)
			p.shoulder_l.x = 1.25; p.shoulder_r.x = 1.25
			p.elbow_l.x = 0.25; p.elbow_r.x = 0.25
			p.hip_l.x = 1.55 * up_t; p.hip_r.x = 1.4 * up_t
			p.hip_l.z = -0.15 * up_t; p.hip_r.z = -0.05 * up_t
			p.knee_l.x = -1.9 * up_t; p.knee_r.x = -1.75 * up_t
			p.spine.x = -0.4 * up_t
			var end_t := _smooth((s - 0.82) / 0.18)
			_apply(p, {"hip_l": Vector3(0.12, 0, 0), "hip_r": Vector3(0.08, 0, 0), "knee_l": Vector3(-0.35, 0, 0),
				"knee_r": Vector3(-0.3, 0, 0), "spine": Vector3(0.1, 0, 0)}, end_t * (1.0 - cw2))
			return Basis(Vector3.UP, PI * turn) * Basis(Vector3.RIGHT, -0.55 * up_t) * Basis(Vector3.BACK, 0.35 * up_t)
		"Dash Vault":
			return _pasa_sentado(p, s)
		"Step Vault":
			# Por fases, según dónde está el obstáculo: la pierna de delante sube y pisa la tapa
			# con el tronco inclinado y la mano de apoyo abajo · encima, esa pierna se estira y
			# empuja mientras la de atrás pasa recogida por delante · al salir, la de atrás baja a
			# buscar el suelo y el tronco se endereza para seguir corriendo
			var sl: float = maxf(float(player.vault.get("length", 1.0)), 0.1)
			var sf := clampf(float(player.vault.get("front", 0.5)) / sl, 0.12, 0.6)
			var sb := clampf((float(player.vault.get("front", 0.5)) + float(player.vault.get("depth", 0.5))) / sl, sf + 0.12, 0.88)
			var up := _smooth(s / sf)
			var push := _smooth((s - sf) / (sb - sf))
			var swing := _smooth((s - sf - 0.04) / (sb - sf))
			var out := _smooth((s - sb) / (1.0 - sb))
			p.hip_r.x = lerpf(lerpf(1.45 * up, -0.3, push), 0.25, out)
			p.knee_r.x = lerpf(lerpf(-1.7 * up, -0.2, push), -0.55, out)
			p.hip_l.x = lerpf(lerpf(-0.25 * up, 1.35, swing), 0.55, out)
			p.knee_l.x = lerpf(-0.45 * up - 1.25 * sin(swing * PI), -0.3, out)
			if _step_low():
				# Sin mano: los dos brazos delante y algo abiertos para equilibrar el paso
				p.shoulder_r.x = 0.7 * up * (1.0 - out) + 0.45 * out
				p.shoulder_r.z = 0.35 * up * (1.0 - out)
				p.elbow_r.x = 0.6
			else:
				p.shoulder_r.x = 0.75 * up * (1.0 - out) + 0.45 * out
			p.shoulder_l.x = 0.9 * up * (1.0 - out) + 0.5 * out
			p.shoulder_l.z = -0.3 * up * (1.0 - out)
			p.elbow_l.x = 0.5
			p.spine.x = -0.3 * up * (1.0 - out)
			p.neck.x = 0.15 * up
			return Basis(Vector3.RIGHT, -0.55 * up * (1.0 - 0.6 * push) - 0.12 * out * (1.0 - _smooth((s - 0.9) / 0.1)))
		"Step Up", "Climb Up":
			p.hip_r.x = 1.6 * arc; p.knee_r.x = -1.9 * arc
			p.hip_l.x = 0.6 * arc; p.knee_l.x = -0.9 * arc
			p.shoulder_l.x = 1.0 * arc; p.shoulder_r.x = 0.6 * arc
			p.spine.x = -0.35 * arc
			return Basis()
		_:
			# Speed / Lazy vault: cuerpo de lado, mano de apoyo abajo y las piernas juntas casi
			# estiradas por encima del obstáculo mientras lo cruzan (se elevan antes de llegar al
			# borde y solo bajan al pasarlo)
			# Por fases (no una postura fija que se desplaza):
			#  despegue: la pierna de dentro sube flexionada y la de fuera empuja · cruce: las piernas
			#  se estiran juntas por encima, el tronco de lado sobre la mano de apoyo · salida: la
			#  pierna de delante baja primero a buscar el suelo y el tronco se endereza para seguir
			#  corriendo. El brazo libre sale hacia fuera en horizontal para equilibrar (nunca al cielo)
			if kind == "Speed Vault":
				return _pasavallas(p, s)
			if kind == "Lazy Vault":
				return _pasavallas(p, s, 0.72)          # el mismo paso, despacio: menos tumbado y con la otra mano detrás
			var cw3 := _cross_w(s)
			arc = maxf(clampf(sin(s * PI) * 1.4, 0.0, 1.0), cw3)
			var tk3 := 1.0 - _smooth((s - 0.12) / 0.25)                  # recogidas al despegar
			var out3 := _smooth((s - 0.62) / 0.3) * (1.0 - cw3)          # bajan al pasar el borde
			# Piernas como en la foto de referencia: las dos recogidas y apiladas de lado, muslos
			# horizontales y rodillas a ~100°, girando hacia el lado contrario a la mano de apoyo;
			# la de dentro (derecha) va algo más recogida por debajo de la otra
			var lg := maxf(arc, out3)
			var hold := cw3 * (1.0 - out3)
			p.hip_l.x = lerpf(2.05 * arc, 0.55, out3)
			p.knee_l.x = lerpf(-1.1 - 0.6 * cw3 - 0.2 * tk3, -0.45, out3) * lg
			p.hip_r.x = lerpf(1.55 * arc, 0.15, out3)
			p.knee_r.x = lerpf(-1.3 - 0.6 * cw3 - 0.1 * tk3, -0.25, out3) * lg
			# Rodillas mirando hacia delante (sin abrir el muslo hacia el lado) y el muslo girado
			# sobre sí mismo: las espinillas quedan horizontales, hacia el lado, muy por encima de la tapa
			# (giro aplicado en el eje propio del muslo ya flexionado, no en el vertical del cuerpo)
			# Una encima de la otra con hueco entre ellas: la de arriba (izquierda) más adelantada y
			# más girada; la de abajo algo menos, así no se funden
			p.hip_l = (Basis(Vector3.RIGHT, p.hip_l.x) * Basis(Vector3.UP, 1.65 * hold)).get_euler()
			p.hip_r = (Basis(Vector3.RIGHT, p.hip_r.x) * Basis(Vector3.UP, 1.15 * hold)).get_euler()
			p.shoulder_l.z = -0.2 * arc; p.shoulder_l.x = 0.4 * arc
			# Al salir, la mano de apoyo se aparta hacia delante y fuera mientras las piernas bajan
			# (si no, la mano queda colgando justo donde pasa el muslo)
			p.shoulder_l.z -= 0.35 * out3
			p.shoulder_l.x += 0.45 * out3
			# Brazo libre: delante y fuera al despegar → fuera y algo atrás en el cruce → delante al salir
			p.shoulder_r.x = lerpf(lerpf(0.9, -0.2, _smooth((s - 0.15) / 0.35)), 0.7, out3)
			p.shoulder_r.z = (0.55 + 0.15 * cw3) * maxf(arc, out3 * 0.5)
			p.elbow_r.x = lerpf(0.7, 0.35, cw3)
			# Cruce con las piernas recogidas de lado: el brazo libre sube hacia fuera y algo atrás,
			# por encima de las rodillas (si cuelga, la mano atraviesa los muslos)
			p.shoulder_r.z = lerpf(p.shoulder_r.z, 1.35, hold)
			p.shoulder_r.x = lerpf(p.shoulder_r.x, -0.45, hold)
			p.elbow_r.x = lerpf(p.elbow_r.x, 0.25, hold)
			p.spine.x = -0.25 * arc - 0.2 * out3
			p.neck.x = 0.15 * arc
			if kind == "Speed Vault" and speed_vault_clip and speed_vault_mocap_w > 0.0:
				# Captura real del pasavallas: mano de apoyo, brazo libre fuera y piernas juntas de
				# lado. Se mezcla con la pose propia, que mantiene las piernas sobre la tapa.
				var vf := lerpf(float(speed_vault_clip.takeoff), float(speed_vault_clip.land), s)
				var mpv := speed_vault_clip.pose_at(vf)
				for k in ["spine", "shoulder_l", "elbow_l"]:
					mpv.erase(k)      # tronco y brazo de apoyo propios: la mano llega a la tapa
				# Piernas: mientras cruzan por encima de la tapa manda la pose propia (si bajan, el
				# cuerpo se levanta para no tocar y la mano de apoyo ya no llega)
				var legs := {}
				for k in ["hip_l", "hip_r", "knee_l", "knee_r"]:
					if mpv.has(k):
						legs[k] = mpv[k]
						mpv.erase(k)
				# Brazo libre: mientras las piernas pasan recogidas de lado, ese brazo manda la pose
				# propia (alto y hacia fuera, por encima de las rodillas); el de la captura colgaba
				# hacia abajo y la mano atravesaba las piernas
				var arm := {}
				for k in ["shoulder_r", "elbow_r"]:
					if mpv.has(k):
						arm[k] = mpv[k]
						mpv.erase(k)
				_apply_clip(p, mpv, speed_vault_mocap_w)
				_apply_clip(p, arm, speed_vault_mocap_w * (1.0 - hold))
				_apply_clip(p, legs, speed_vault_mocap_w * (1.0 - _smooth((s - 0.08) / 0.12)) * (1.0 - cw3) + speed_vault_mocap_w * out3)
				vault_mocap = true
			var roll := (0.6 if kind == "Speed Vault" else 0.8) * arc * (1.0 - 0.6 * out3)
			return Basis(Vector3.BACK, roll) * Basis(Vector3.UP, (0.5 if kind == "Lazy Vault" else 0.2) * arc)
