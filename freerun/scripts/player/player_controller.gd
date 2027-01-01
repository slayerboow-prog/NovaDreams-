class_name PlayerController
extends CharacterBody3D
## Núcleo de movimiento único para todas las disciplinas.
##
## Física cinemática propia (CharacterBody3D) con máquina de estados:
## suelo, aire, vault, wall run, wall climb, colgado, subida, rodar, caída y agua.
## El origen del nodo está en los pies. La rotación de acrobacias es solo visual
## (el colisionador siempre está de pie) y la gestiona TrickSystem.

signal move_performed(move_name: String, quality: float, info: Dictionary)
signal landed(result: Dictionary)
signal bailed(reason: String)
signal state_changed(old_state: int, new_state: int)
signal entered_water(result: Dictionary)
signal respawned
signal bloqueado(id: String)             # ha pedido algo que aún no domina
signal truco_en_el_aire(nombre: String, info: Dictionary)      # mortal o tirabuzón completado en plena caída libre, sin tocar suelo
signal trick_started(style: String)       # empieza un mortal (para la cámara lenta)

enum State { GROUND, AIR, VAULT, WALLRUN, WALLCLIMB, HANG, CLIMB_UP, ROLL, CRASH, SWIM, SKILL, SLIDE }
const STATE_NAMES := ["Suelo", "Aire", "Vault", "Wall Run", "Wall Climb", "Colgado", "Subida", "Rodando", "Caída", "Agua", "Habilidad", "Slide"]

const CAPSULE_RADIUS := 0.24              # ajustada al cuerpo: puede quedar a ~10 cm de un muro
const CAPSULE_HEIGHT := 1.8

var t: MoveTuning = MoveTuning.new()
## Habilidades del árbol RPG: (id) -> bool. Por defecto todo desbloqueado (rivales, pruebas).
var skill_check: Callable = func(_id: String) -> bool: return true
## Resistencia (RPG): 0 = agotado (no puede esprintar), 1 = normal
var sprint_allow := 1.0

func _skill(id: String) -> bool:
	return skill_check.call(id)
var router: InputRouter
var intent := InputIntent.new()
var camera_yaw := 0.0                    # la cámara lo actualiza: el stick es relativo a cámara
var water_volumes: Array[AABB] = []      # los rellena el nivel
var buoys: Array = []                    # boyas trampolín de la playa: {"pos", "node"}
var sand_zones: Array = []               # AABB de arena: recepciones más suaves
var foam_zones: Array = []               # AABB de fosos de espuma: recepciones muy blandas (nunca duras)
const FOAM_SOFT := 0.3
var buoy_cd := 0.0
var _trick_was_active := false
var buoy_press_t := -1.0                 # tiempo desde que se pulsó SALTO llegando a la boya
var buoy_post := 0.0                     # ventana tras el rebote para pulsar SALTO
var buoy_air := false                    # vuelo lanzado por la boya (sin salto corto al soltar)
## Camas elásticas: {"rect": Rect2 (x, z) de la lona, "y": altura de la lona, "node": malla}.
## Rebote real: cada caída devuelve parte de la velocidad con la que llega; SALTO en el contacto
## suma impulso (la altura crece rebote a rebote hasta ~4 m); sin pulsar, se apaga y queda de pie.
var trampolines: Array = []
var launch_vmax := 0.0                   # tope de subida de un lanzador o ventilador de Creator (0 = ninguno)
var tramp_air := false                    # vuelo de cama elástica (su tope de altura es otro)
var tramp_press_t := -1.0                 # SALTO pulsado antes de tocar la lona (s desde la pulsación)
var tramp_post := 0.0                     # ventana tras el contacto en la que SALTO aún vale
var tramp_bounces := 0                    # rebotes seguidos en la cama
const TRAMP_REST := 0.8                   # parte de la velocidad que devuelve la lona
const TRAMP_PUMP := 2.6                   # impulso de piernas con SALTO a tiempo
const TRAMP_START_VY := 4.0               # primer bote desde de pie en la lona (~0,8 m)
const TRAMP_STOP_VY := 3.2                # sin pulsar y por debajo de esto: se clava de pie
const TRAMP_MAX_VY := 9.0                 # techo: ~4,1 m (una cama elástica de competición)
const TRAMP_PRESS := 0.28                 # SALTO hasta este tiempo antes del contacto
const TRAMP_POST := 0.12                  # o hasta este después
var rail_aim_y := -INF                   # altura de la valla a la que va apuntado el mortal
var rail_clear_v := Vector3.ZERO          # mortal que pasa una valla: avance que mantiene hasta pasarla
var rail_clear_p := Vector3.ZERO          # (punto de la valla que pasa)
var buoy_aimed := false                  # salto apuntado a una boya (trayectoria calculada: se respeta)
const BUOY_MAX_VY := 6.26                # tope de la boya y del lache: 2 m
const BUOY_VY := 5.6                     # rebote de la boya (~1,6 m); el impulso perfecto llega al tope de 2 m
const BUOY_MIN_SPEED := 4.0             # hay que llegar corriendo (andando no rebota)
const BUOY_PERFECT := 0.12              # SALTO a menos de esto del contacto = impulso perfecto
const BUOY_GOOD := 0.3                  # hasta esto antes del contacto = impulso extra menor
const BUOY_POST_WINDOW := 0.25          # SALTO hasta este tiempo después del contacto aún vale
const BUOY_BONUS_PERFECT := 1.3          # (se limita al tope de 2 m)
const BUOY_BONUS_GOOD := 0.6
const BUOY_MAGNET := 1.0
const SAND_SOFT := 0.8                   # la arena absorbe parte del impacto

var state: int = State.AIR
var state_time := 0.0
var facing := Vector3.FORWARD
var tricks := TrickSystem.new()
var sensor: ObstacleSensor

var coyote := 0.0
var jump_buffer := 0.0
var roll_buffer := 0.0
const AUTO_ROLL_CORRIENDO := 0.8         # lo mismo si llega con carrera (~2,6 m)
const AUTO_ROLL_FRAC := 0.95             # caída desde la que rueda solo (× hard_impact, ~4 m)
var stun := 0.0
var ledge_cooldown := 0.0
var wall_cooldown := 0.0
var last_wall_normal := Vector3.ZERO
var air_kind := "fall"
var takeoff_y := 0.0
## Trucos del entorno (sin botón): equilibrio sobre apoyos estrechos (muretes, barandillas)
var balance_w := 0.0                    # 0..1: brazos en cruz del rig
var balance_t := 0.0
var balance_dist := 0.0
var balance_done := false
var takeoff_pos := Vector3.ZERO        # punto de despegue (distancia del Dive Kong)
var peak_y := 0.0
var prev_velocity := Vector3.ZERO
var land_impact := 0.0                  # para la animación de recepción
var flick_buffer := Vector2.ZERO        # gesto hecho en el suelo justo antes de saltar
var flick_timer := 0.0
var kick_timer := 0.0                   # botón GIRO pulsado justo antes de saltar
var last_landing := {}
var jump_load := 0.0                    # flexión previa al salto (anticipación)
var jump_load_kind := "stand"
var jump_load_total := 0.07             # duración de la flexión en curso (para la animación)
var jump_flip := "jump"                 # despegue propio del mortal pedido (TAKEOFF)
var takeoff_style := ""                 # se aplica en el impulso del salto
var pre_twist := 0.0                    # GIRO ya inclinado durante la flexión: el tirabuzón arranca en el despegue
var pre_twist_dir := 0.0
## Despegue de cada mortal: flexión (s), impulso vertical extra (m/s) y desplazamiento propio
## (m/s, + adelante) que solo se nota con poca velocidad (corriendo manda la carrera).
##   atrás: flexión profunda, brazos abajo-atrás y arriba; sale un poco hacia atrás
##   doble: flexión más profunda y salto más alto (necesita más tiempo de vuelo)
##   adelante: tronco delante, brazos atrás, proyecta hacia delante
##   aerial: zancada y barrido de brazos; avanza · butterfly: carga baja y girada
const CARGA_PARADO := 0.15
const TAKEOFF := {
	"jump": {"load": 0.07, "vy": 0.0, "fwd": 0.0},
	"back": {"load": 0.24, "vy": 0.0, "fwd": -0.9},
	"double_back": {"load": 0.26, "vy": 1.1, "fwd": -0.6},
	"front": {"load": 0.24, "vy": -0.2, "fwd": 1.3},
	"double_front": {"load": 0.26, "vy": 0.9, "fwd": 1.2},
	"side": {"load": 0.32, "vy": 0.0, "fwd": 1.3},           # avanza como el mortal adelante (de lado)
	"double_side": {"load": 0.28, "vy": 0.9, "fwd": 1.2},
	"aerial": {"load": 0.20, "vy": -0.4, "fwd": 1.6},
	"butterfly": {"load": 0.13, "vy": -0.3, "fwd": 0.4},
	"cork": {"load": 0.14, "vy": -0.05, "fwd": 0.0},
	"chutada": {"load": 0.2, "vy": -0.35, "fwd": 2.0},       # patada y mortal atrás avanzando
	"gainer": {"load": 0.14, "vy": 0.2, "fwd": 2.6},          # mortal atrás avanzando: empuje adelante
}
var land_quality := ""                  # último aterrizaje (para la animación de recepción)
var land_timer := 9.0                   # tiempo desde el último aterrizaje
var context_hint := ""                  # texto del botón contextual
var vault_buffer := 0.0                 # botón VAULT pulsado hace poco
var usa_buffer := 0.0                   # AGARRAR del táctil: palancas, ruedas, cadenas y objetos
var grab_buffer := 0.0                  # botón AGARRAR pulsado hace poco
var ground_pending := 0.22              # espera: joystick derecho en el suelo sin SALTO
var ground_wait := 0.0                  # = movimiento de suelo (rueda, rondada, flic-flac...)
var roundoff_timer := 0.0               # rebote tras una rondada: el siguiente salto sale más alto
var twist_lock := false                 # el joystick derecho hizo un movimiento de suelo: no gira hasta soltarlo
var side_turn := 0.0                    # > 0: girando el cuerpo de lado antes de un sideflip en carrera
var side_target := Vector3.ZERO
var side_travel := Vector3.ZERO         # sideflip: dirección en la que avanza (la que miraba al empezar)
var air_side_t := 0.0                    # sideflip pedido ya en el aire: tiempo que queda para ponerse de lado
var rail := {}                          # de pie sobre una barandilla/valla fina: {a, axis, s0, s1, y}
var flip_to := Vector3.INF              # centro del apoyo pequeño donde va a caer el mortal en curso
var rail_hop := {}                      # salto encima de una barandilla en curso: {from, to, t, dur, arc, rail}
const RAIL_WALK := 1.7                  # andar en equilibrio sobre la barandilla (m/s)
const AIR_SIDE_TURN := 0.12
## Sideflip: el cuerpo no se pone de perfil del todo; sigue mirando hacia donde corre, girado este ángulo.
## La cabeza cae siempre en el sentido de la carrera (tricks.side_yaw corrige el eje).
const SIDE_ANG := deg_to_rad(82.0)           # bloqueo del sideflip: el cuerpo se pone de perfil
var side_axis := Vector3.ZERO            # perfil completo (eje del mortal lateral), aunque el cuerpo gire menos
var poderes := Poderes.new(self)        # artefactos de los Ancestrales: sin ellos no cambia nada
var caida_libre := false                 # de pecho como un paracaidista en cuanto está en el aire (sola entra tras medio segundo cayendo desde muy alto)
var caida_l: RefCounted = preload("res://scripts/player/caida_libre.gd").new(self)
## El mortal de entrada de la caída libre, ahora: una vuelta adelante y cae con una rodilla y una mano en el suelo.
func entrada_heroe() -> void:
	caida_l.entrada()
var patada: RefCounted = preload("res://scripts/player/patada_mortal.gd").new(self)      # mortal + patada que revienta una pared de tablas
var empuje: RefCounted = preload("res://scripts/player/empuje_muro.gd").new(self)      # sideflip a esprint que empuja en el muro
var carrera_mortal := 0.0                # velocidad que traía el mortal antes de la batida
var arrancada := Arrancada.new(self)    # de parado a correr a tope
const DASH_SALE := 0.46        # s
const DASH_MAS := 2.8         # m/s de más en lo mejor del empujón
var dash_t := 0.0
var _parado_t := 0.0
var _sale_t := 0.0            # s que quedan desde que sale de un giro o de una arrancada
var pivote := Pivote.new(self)          # cambio brusco de dirección en pleno esprint
var momentum := 0.0                     # carrera acumulada 0..1: el sprint completo se gana corriendo
var flow_boost := 0.0                   # 0..1 lo fija el FlowSystem (algo más de velocidad y recuperación)
var gestures := GestureInterpreter.new() # flick, mantener, arco, cambio de dirección... del joystick derecho
var gesture_event := {}                 # evento de gesto de este frame
var chain := ChainSystem.new()          # ventana de enlace y potencia que deja el último movimiento
var chain_event := {}                   # gesto hecho DURANTE una habilidad: siguiente movimiento en cola
var chain_event_t := 0.0
var skill := {}                         # habilidad de suelo en curso (SkillLibrary)
var skill_serial := 0                   # cambia con cada habilidad (el rig reorienta sin giros raros)
var last_skill := {}                    # datos de la última habilidad (pruebas/HUD)
var double_buffer := 0.0                # botonera: se pidió doble mortal hace poco
var st_queued := false                  # CORK pulsado durante un cork: caer a un pie (ST); lo siguiente lo enlaza el jugador
var chutada_q := false                  # el cork pedido es una chutada (sin tirabuzón)
var chutada_t := 0.0
var plancha_t := 0.0                    # s que sigue pedido el mortal en plancha (botón PLANCHA)
var cork_buffer := 0.0                  # botón CORK pulsado hace poco (se aplica en el despegue)
var butterfly_buffer := 0.0             # botón MARIPOSA pulsado hace poco
var cork_side := 1
# Modo gestos: patrones del joystick dorado y círculos del joystick morado
var vault_pref := ""                     # técnica pedida con un gesto: kong, double_kong, kash, thief, turn, speed, reverse
var vault_pref_t := 0.0
## DIVE (tirarse de cabeza): plancha horizontal con los brazos por delante. Llega lejos para
## agarrar una barra o apoyar las manos en un muro lejano (kong o el vault pedido); el joystick
## morado lo hace girar sobre el eje largo (Vortex Kong). Sin nada delante, cae rodando.
var dive_buffer := 0.0
var dive_pitch := 0.0                   # inclinación hacia delante del cuerpo (0 = de pie, ~1,4 = horizontal)
var dive_twist := 0.0                   # giro acumulado sobre el eje largo (rad)
var dive_twist_dir := 0.0
var dive_twist_stop := INF              # al soltar el morado: vuelta completa en la que se para
var flip_over_dir := Vector3.ZERO       # hacia dónde corría al pedirlo: al despegar puede ir ya de lado o frenado contra el obstáculo
var flip_over_q := false                # este salto lleva un mortal pedido con un obstáculo delante
var flip_over_hs := 0.0                 # avance que necesita ese mortal para pasar el obstáculo
var stick_t := 0.0                      # tras subirse a una superficie corta: no acelera hasta soltar o pasar el tiempo
var stick_cap := 0.0
var posa_t := 0.0                       # kong back: segundos que le quedan agachado con las dos manos en el suelo
const POSA_MANOS := 1.12               # lo que tarda en llegar abajo más un segundo entero apoyado
var dive_libre := false                 # este dive pasa por encima del obstáculo sin apoyar las manos
var dive_up := false                    # dive desde el suelo (SALTO mantenido): horizontal (90°) mientras sube
var dive_air_buffer := 0.0              # DIVE pulsado en el aire durante un mortal: sale al terminarlo
## SLIDE: corriendo hacia un hueco bajo (barra, tubo o mesa a la altura del pecho con el paso libre
## por debajo) el atleta se desliza solo por debajo, sentado y con una pierna por delante.
const SLIDE_CAP_H := 0.9                  # cápsula durante el slide (cabe por huecos de ~1 m)
const SLIDE_MIN_T := 0.45                 # tiempo mínimo tumbado
const SLIDE_MAX_T := 1.1                  # sin nada encima, se levanta a lo sumo a este tiempo
const SLIDE_EXIT_T := 0.32                # levantarse
const SLIDE_MIN_SPEED := 3.0              # velocidad desde la que entra solo
var slide_exit_t := -1.0                  # momento (state_time) en que empezó a levantarse
var _cap: CapsuleShape3D
var _cap_node: CollisionShape3D
var roll_pitch0 := 0.0                  # voltereta que empieza ya inclinada (viene de un dive)
var land_trick := false                 # la última recepción venía de un mortal (amortigua más)
const DIVE_SPEED_MIN := 3.2             # m/s hacia delante saliendo parado (impulso de piernas)
const DIVE_RISE := 0.8                  # dive desde el suelo: primero sube en arco (~0,8 m) y luego la gravedad lo lleva abajo
const DIVE_SOBRE := 0.95                # obstáculo hasta esta altura: se pasa por encima de cabeza y se rueda al otro lado
const DIVE_SPEED_MAX := 8.0             # nunca más rápido que un sprint: el dive no da velocidad
const DIVE_PITCH := 1.42                # cuerpo casi horizontal, de cabeza
const DIVE_LAND_PITCH := 1.45           # al llegar al suelo: manos abajo (la voltereta sigue desde aquí)
const DIVE_PITCH_MAX := 1.95            # cayendo: de cabeza como mucho ~110° (las manos buscan el suelo)
const DIVE_AIR_SPEED_MIN := 1.2         # dive desde un salto en el sitio: los brazos lanzan algo el cuerpo
const DIVE_TWIST_RATE := 14.0           # rad/s con el morado inclinado a fondo
const DIVE_KIND := {"speed": "Speed Vault", "kash": "Kash Vault", "thief": "Thief Vault", "turn": "Turn Vault",
	"reverse": "Reverse Vault", "double_kong": "Double Kong"}
var keep_buf := ""                       # "vault" / "grab": el patrón sigue pidiendo esa acción un rato
var keep_t := 0.0                        # (da tiempo a llegar al obstáculo o a la pared)
var air_grab_t := 0.0                    # cat leap / agarre: agarrar en cuanto haya borde o pared en el aire
var palm_t := 0.0                        # palm flip: manos a la pared y mortal atrás enseguida
var wallflip_t := 0.0                    # wall flip: tras empezar a trepar, mortal atrás desde la pared
var wallrun_hold_t := 0.0                # wall run: el salto se mantiene para engancharse a la pared
var precision_t := 0.0                   # salto de precisión: clavar la recepción
var extra_twist_halves := 0              # aerial twist: medias vueltas de tirabuzón añadidas al mortal
var extra_twist_dir := 1
var extra_twist_t := 0.0
var cork_more := 0                       # cork 720: medias vueltas extra del cork
var cork_more_t := 0.0
var pending_twists: Array[int] = []      # círculos dibujados en el suelo: salen en el despegue
var pending_twists_t := 0.0
# Botones de mortal (estilo Madness): 1.ª pulsación carga el salto, 2.ª agrupa y gira, 3.ª abre
var mad_axis := 99                       # sector del mortal elegido (-2 atrás · 2 adelante · 0/4 lateral)
var mad_stage := 0                       # 0 nada · 1 cargando / en el aire sin girar · 2 agrupado · 3 abierto
var mad_charge := 0.0                    # carga extra del salto (s)
var mad_hold_t := 0.0                    # botón de mortal mantenido en el aire (s)
const HOLD_OPEN_MIN := 0.2              # mantenido más que esto: al soltar se abre en ese momento
var roll_on_land := false               # rodar pedido en el aire: al tocar el suelo
var super_jump_q := false               # SUPER SALTO (barra de habilidades): el próximo salto, mucho más alto
const SUPER_JUMP_VY := 3.2
var super_hold_t := 0.0                 # SUPER SALTO: salto sostenido entero (sin dedo en SALTO)
var queued_flip_btn := []               # botón de mortal repetido durante la flexión: [id, sector]
const DOBLE_SEGURO_T := 0.95            # s de vuelo del doble tras rondada (~1,1 m de subida, como un gimnasta)
var _desde_rondada := false
const REBOTA_V := 2.6
var rebota := {}                      # de la rondada al salto: el empujón es el de la misma captura {clip, t, dir, v}
## LA PASADA: el rumbo que el jugador eligió al empezar el combo. Todos los trucos que enlaza siguen en ese sentido por inercia y ninguno
## lo invierte; solo cambia si él mueve el joystick hacia otro lado. Se olvida al dejar de enlazar.
const PASADA_T := 0.42                     # s en el suelo sin enlazar
const INERCIA_ANG := deg_to_rad(110.0)     # lo que da tiempo a recolocar el cuerpo entre dos trucos
const A_UN_PIE := ["gainer", "chutada", "cork", "aerial", "butterfly"]
const MORTALES := ["back", "double_back", "front", "double_front", "side", "double_side", "gainer", "chutada", "cork", "aerial", "butterfly"]
var pasada := Vector3.ZERO
var pasada_palo := Vector2.ZERO            # joystick con el que se eligió
var pasada_t := 0.0
var pasada_nace := false                   # este truco la estrena
var pasada_sigue := false                  # este truco continúa la misma
var lado_combo := 0                        # +1 = todo el combo gira a la izquierda
var vuelo_suelo := {}                      # {estilo, hs, sigue}; vacío = este vuelo no es un mortal salido del suelo

## Se compara el joystick, no el rumbo del mundo: que gire la cámara no es una elección
func _palo_cambia() -> bool:
	return intent.move.length() > 0.2 and (pasada_palo == Vector2.ZERO or absf(intent.move.angle_to(pasada_palo)) > deg_to_rad(35.0))

func _rumbo_pasada() -> Vector3:
	if pasada == Vector3.ZERO or not _palo_cambia(): return pasada
	var w := wish_dir().normalized()
	var hv := horizontal_velocity()
	return w if hv.length() < 1.5 or w.dot(hv.normalized()) > -0.2 else pasada      # lanzado no se invierte

func _fija_pasada(natural: Vector3, manda := false) -> void:
	var hv := horizontal_velocity()
	var rum := _rumbo_pasada()
	pasada_nace = pasada == Vector3.ZERO
	if pasada_nace: rum = (natural if manda or hv.length() <= 0.8 else hv).normalized()
	pasada_sigue = not pasada_nace and rum.is_equal_approx(pasada)
	if not pasada_sigue: pasada_palo = intent.move if intent.move.length() > 0.2 else Vector2.ZERO
	pasada = rum
	pasada_t = 0.0

func _olvida_pasada() -> void:
	pasada = Vector3.ZERO
	pasada_palo = Vector2.ZERO
	pasada_t = 0.0
	lado_combo = 0

## Hacia dónde debe mirar el cuerpo para ese mortal (ZERO = le da igual)
func _cara_para(estilo: String) -> Vector3:
	if estilo in ["back", "double_back"] and not one_foot_q: return -_rumbo_pasada()
	if estilo in ["front", "double_front"]: return _rumbo_pasada()
	return Vector3.ZERO

const HAB_RUMBO := ["roundoff", "bhs", "cartwheel", "td_raiz", "scoot"]
func _cara_habilidad(id: String, side: int) -> Vector3:
	if id == "bhs": return -pasada
	if id == "cartwheel": return Vector3.UP.cross(pasada) * float(side)
	return pasada

## CAÍDAS POR INERCIA: un mortal contrario a la marcha no se completa. Solo un objeto de ORIGINS lo permitirá (inercia_libre).
var inercia_libre := false
var sale_pie := ""                         # pie que queda empujando al salir corriendo de una recepción
var une_pide := 0.0                        # s: el cuerpo funde la postura que tenía con la siguiente
var caida_roza := 0.0                      # m/s² con que frena el suelo esa caída (0 = la normal)
const INERCIA_HS := 3.0                    # primer mortal: por debajo no hay carrera que lo impida
const INERCIA_CAIDA := 0.8                 # desde esta altura da tiempo a completarlo
## ATRÁS exige la espalda hacia la marcha; ADELANTE, el pecho. El lateral y las técnicas a un pie valen siempre.
## Un doble necesita carrera, rebote o altura: de parado y en llano no da la vuelta.
func _contra_inercia() -> bool:
	if inercia_libre or vuelo_suelo.is_empty() or tramp_air: return false
	var estilo := String(vuelo_suelo.estilo)
	var sigue := bool(vuelo_suelo.sigue)
	var mal := estilo.begins_with("double_") and not sigue and float(vuelo_suelo.hs) < 1.5
	var p := int(tricks.dir.pitch)
	if not mal and p != 0 and not (p > 0 and (tricks.un_pie or estilo in A_UN_PIE)) and (sigue or float(vuelo_suelo.hs) > INERCIA_HS):
		var v: Vector3 = pasada if pasada != Vector3.ZERO else horizontal_velocity().normalized()
		mal = -float(p) * facing.dot(v) <= -0.35
	if not mal: return false
	var y := _ground_y_at(global_position + horizontal_velocity() * time_to_ground())
	return y > -INF and takeoff_y - y < INERCIA_CAIDA

## ¿La acrobacia pedida durante otra va contra la marcha? (rondada tras rondada, flic-flac tras una rueda que sale de frente…)
func _enlace_imposible(ev: Dictionary) -> bool:
	if inercia_libre or pasada == Vector3.ZERO or _palo_cambia(): return false
	var id := ""
	var lado := 1
	match String(ev.get("type", "")):
		"skill":
			id = String(ev.id).get_slice(":", 0)
			if String(ev.id).contains(":"): lado = int(String(ev.id).get_slice(":", 1))
		"flick", "double":
			if Settings.trick_controls >= 4:
				var sec := int(ev.sector)
				id = "roundoff" if sec in [1, 2, 3] else ("bhs" if sec in [-1, -2, -3] else "cartwheel")
				if sec == 4: lado = -1
	if not id in HAB_RUMBO: return false
	var sale := (skill.facing0 as Vector3).rotated(Vector3.UP, float(SkillLibrary.get_def(skill.id).exit_yaw) * float(skill.side))
	return sale.angle_to(_cara_habilidad(id, lado)) > INERCIA_ANG

## Pide una acrobacia contra la marcha: trastabilla hacia donde lo lleva la inercia y cae.
func _se_vence() -> void:
	_crash("inercia", true)
	if caida.has("clip"): caida_t = 0.4      # la captura empieza de pie y quieto: entra ya desequilibrado

## El primer truco con lado manda en todo el combo: los demás giran hacia el mismo
func _lado(pedido: int) -> int:
	if lado_combo == 0:
		lado_combo = pedido
		pasada_t = 0.0
	return lado_combo
func lado_recibe() -> int:
	return lado_combo if lado_combo != 0 else -one_foot_side
var _aviso_tb := false
var mad_pre_extra := 0                  # pulsaciones de mortal extra antes de despegar (vueltas más)
var mad_twisted := false                # tirabuzón hecho con el cuerpo abierto desde la última agrupación
var one_foot_q := false                  # botón 1 PIE: despega y cae a un pie mientras se encadene antes de 1 s; al apoyar el segundo pie se apaga solo
var one_foot_side := 1
var land_flip_q := 99                    # botón de mortal pulsado justo antes de caer: sale al recepcionar
var land_flip_t := 0.0
var land_flip_now := false
## KONG GAINER (kong + mortal atrás) y PLANCHA BACK (plancha en un muro bajo + mortal atrás)
var gainer_q := 0.0                      # ATRÁS pedido delante de un obstáculo: el próximo vault es kong gainer
const HANG_REACH := 2.12                 # colgado: de los pies a las manos estiradas sobre el borde
const GAINER_POP := 0.42                 # fase del kong en la que las manos empujan y empieza el giro atrás
const PLANCHA_OVER_POP := 0.64           # plancha pasando el muro: la cadera ya ha pasado sobre las manos
const KONG_KINDS := ["Kong Vault", "Double Kong", "Kash Vault", "Dive Kong"]
## Bonificación por recepción perfecta: si tras caer perfecto un mortal enlazas otro enseguida
## (la inercia se conserva), el siguiente sale más alto y gira más rápido. Se acumula (x3 máx.).
var perfect_bonus_t := 0.0               # ventana abierta tras una recepción perfecta
var perfect_streak := 0                  # recepciones perfectas seguidas (nivel de la bonificación)
var perfect_ready := 0                   # despegue dentro de la ventana: nivel a aplicar si sale mortal
const PERFECT_WINDOW := 0.9
## La racha de recepciones perfectas solo da PUNTOS: antes sumaba altura y giro en cada mortal
## seguido y, tras varios saltos, el atleta salía disparado y hacía dobles sin pedirlos.
const PERFECT_VY := 0.0                  # m/s de impulso extra por nivel (sin impulso)
const PERFECT_SPIN := 0.0                # velocidad de giro extra por nivel (sin giro extra)
const PERFECT_MAX := 3
const LAND_FLIP_TIME := 0.3
## ENLACE DE MORTALES: el siguiente mortal sale de la propia recepción. Las piernas ya llegan flexionadas, así que se saltan
## la flexión desde de pie y empujan: un único contacto igual para todos (delante, atrás, lateral), sin parón entre uno y otro.
const ENLACE_T := 0.13                  # contacto completo si el botón ya estaba pedido al caer
const PATADA_FIN := 0.34               # s desde el contacto en que la patada de la recepción deja de servir para despegar
const CHUTADA_AVANCE := 1.9            # m/s que añade el joystick a la chutada parada o andando
const PATADA_T := 0.33                  # UN PIE: lo que tarda la pierna libre en ir de atrás a la patada
const ENLACE_MIN := 0.075               # empuje mínimo si se pide con la flexión ya hecha
const ESPALDAS_T := 0.28                # cae de espaldas a la marcha y quiere seguir: amortigua esto y se da la vuelta
const ESPALDAS_V := 0.15
const ESPALDAS_PASA := 1.3              # m/s de lado, los 0,2 s que dura la vuelta
var espaldas_pie := ""                  # con cuál pivota (lo elige el cuerpo)
var _esp_lado := Vector3.ZERO
var espaldas_f := 0                     # 1 amortigua sobre los dos pies · 2 se gira y empuja con uno
func _cae_de_espaldas() -> bool:
	var hv := horizontal_velocity()
	return land_trick and land_timer < 0.7 and hv.length() > (0.05 if espaldas_f > 0 else 0.3) and (facing.dot(hv.normalized()) < 0.2 or espaldas_f > 0) and intent.move.length() > 0.2 and wish_dir().dot(hv) > 0.0 and not pivote.activo and not arrancada.activo

const ENLACE_VENTANA := 0.42            # hasta aquí tras caer sigue siendo un enlace
## RITMO: tras un mortal el siguiente sale del rebote de la recepción, y el momento lo pone el jugador. Pulsado cuando las
## piernas acaban de recibir, empujan con la inercia (un poco más de impulso). Pulsado antes de caer o a contrabote (cuando ya
## se están estirando) el mortal no se completa y cae de lado: pronto = altura sin giro; tarde = giro sin altura. Ya recuperado, salta normal cuando quiera.
const BOTE_ANTES := 0.16                # margen antes de tocar (el dedo y la pantalla tardan)
const BOTE_BIEN := 0.2                  # hasta aquí tras tocar, las piernas aún están cargadas
const BOTE_CONTRA := 0.5                # hasta aquí, contrabote; después, salto normal
const BOTE_INERCIA := 2.6               # con esta velocidad (o dos rebotes a tiempo) el movimiento sale entero aunque se falle: solo no cae de pie
const BOTE_VY := 0.35                   # impulso extra a tiempo
const BOTE_MAL := 0.76                  # tarde: las piernas ya se han estirado, sale bajo
signal ritmo_marcado(como: String, seguidos: int)
var ritmo := ""                         # "", "bien", "pronto", "tarde": del próximo despegue
var ritmo_n := 0                        # rebotes a tiempo seguidos
var vuelo_flojo := false                # el vuelo en curso salió a contrabote: un mortal no se completa
var ritmo_lado := 1
var vuelo_sin_giro := false             # flojo por pronto (altura sin giro); si no, por tarde (giro sin altura)
var sale_uno := false                   # el salto en curso sale de una recepción a un pie: patea la libre
var carga_uno := 0.0                     # s de más si la libre estaba delante (tras la patada del cork): antes tiene que irse atrás
var enlaza := false                     # la carga en curso es un enlace
var enlace_desde := 0.0                 # tiempo de recepción que ya llevaba al empezar a empujar
const MAD_CHARGE_MAX := 0.12
const GIRO_VY := 0.36
const AERIAL_VY := 0.22                    # sin manos y sin encogerse: necesita algo más de vuelo que un mortal
const FLIP_ARM_VY := 0.15                 # mortales y patadas: el lanzamiento de brazos sube un poco más (~0,54 m parado)
const MORTAL_VY := 3.0                   # tope de un mortal de suelo a suelo: 46 cm de subida, 0,61 s de vuelo
const GIRO_TARDE := 0.12                   # aún extiende las piernas: pedir el giro aquí cuenta como pedirlo al despegar
var giro_guardado := 0.0                   # impulso que se reserva en el mortal sin giro
## El rebote de la rondada o del flic-flac es para girar más, no para flotar: un mortal simple solo coge un poco (~55 cm),
## con tirabuzón llega a ~75 cm y el resto se guarda por si, aún despegando, se pide el doble.
const REBOTE_SIMPLE := 0.35
const GIRO_TOPE_VY := 3.85
var rebote_guardado := 0.0
const HOP_VY := 1.6                      # botón de mortal sin SALTO: saltito sin impulso (13 cm)
var twist_wait_t := 0.0                  # ventana para combinar el círculo con un mortal del dorado
const TWIST_WAIT := 0.4

# Datos de la acción en curso
var vault := {}
var wall := {}
var hang := {}
var climb := {}
var roll_dir := Vector3.FORWARD

var spawn_transform := Transform3D.IDENTITY
var spawn_facing := Vector3.FORWARD

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	floor_constant_speed = true
	wall_min_slide_angle = deg_to_rad(10.0)
	safe_margin = 0.02
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_RADIUS
	cap.height = CAPSULE_HEIGHT
	shape.shape = cap
	shape.position = Vector3(0, CAPSULE_HEIGHT * 0.5, 0)
	add_child(shape)
	_cap = cap
	_cap_node = shape
	sensor = ObstacleSensor.new(self)
	zancada = Zancada.new(self)
	rendija = Rendija.new(self)
	escalada = Escalada.new(self)
	trepar = Trepar.new(self)
	spawn_transform = global_transform

# ---------------------------------------------------------------- utilidades

func horizontal_velocity() -> Vector3:
	return Vector3(velocity.x, 0.0, velocity.z)

func speed() -> float:
	return horizontal_velocity().length()

func set_spawn(xform: Transform3D, dir: Vector3) -> void:
	spawn_transform = xform
	spawn_facing = dir.normalized()

func respawn() -> void:
	_olvida_pasada()
	global_transform = spawn_transform
	velocity = Vector3.ZERO
	balance_dist = 0.0
	balance_done = false
	balance_w = 0.0
	facing = spawn_facing
	tricks.reset()
	caida_l.suelta()
	empuje.brinco = false; empuje.brinco_t = 0.0; empuje.activo = false; empuje.corre_t = 0.0
	apoyo_lat.espera = 0.0; reverso_t = 0.0; _rev_espera = false
	giro_guardado = 0.0; rebote_guardado = 0.0; _esp_emp = 0.0
	stun = 0.0
	jump_load = 0.0
	zancada.corta()
	mad_stage = 0; mad_axis = 99; mad_charge = 0.0; roll_on_land = false; super_jump_q = false; super_hold_t = 0.0; land_flip_t = 0.0; cork_cae_t = 0.0; perfect_bonus_t = 0.0; perfect_streak = 0; perfect_ready = 0; mad_twisted = false; chutada_q = false; mad_pre_extra = 0; giro_qs = []
	keep_t = 0.0; air_grab_t = 0.0; wallflip_t = 0.0; wallrun_hold_t = 0.0; precision_t = 0.0
	extra_twist_t = 0.0; cork_more = 0; pending_twists.clear(); vault_pref = ""; pasa_t = 0.0
	ground_wait = 0.0
	roundoff_timer = 0.0
	momentum = 0.0
	side_turn = 0.0
	rail = {}
	rail_hop = {}
	skill = {}
	chain.link = {}
	chain_event = {}
	gestures.cancel()
	_set_state(State.AIR)
	air_kind = "fall"
	reset_physics_interpolation()
	respawned.emit()

## Velocidad en el suelo según la inclinación del joystick (0..1): curva progresiva para poder
## moverse centímetros. Poco = paso muy lento (0,4 m/s) · medio = andar · más = correr · tope = sprint.
const CREEP_SPEED := 0.4
var tope_palanca := 1.0      # con el móvil fuera, la palanca a fondo es andar
func ground_target_speed(mag: float) -> float:
	mag = minf(mag, tope_palanca)
	if mag < 0.55:
		var u := clampf((mag - 0.08) / 0.47, 0.0, 1.0)
		return lerpf(CREEP_SPEED, t.walk_speed, pow(u, 1.6))
	return lerpf(t.walk_speed, t.run_speed, clampf((mag - 0.55) / 0.3, 0.0, 1.0))

## Saltos a una pierna (zancadas, laterales y recepción sobre una): Zancada decide, el resto lo hace este controlador.
var zancada: Zancada
var rendija: Rendija               # pasar tumbado por un hueco de 50 cm entre dos muros
var escalada: Escalada
var trepar: Trepar                      # escalada libre por la pared y de lado por las cornisas
var pierna_apoyo := Callable()              # la pone el cuerpo: qué pie está en el suelo en la carrera (1 derecho, -1 izquierdo)

## Manos apoyadas en algo del escenario (empujar una piedra, tirar de una palanca): lo rellena cada fotograma quien lo mueve.
## {"hl", "hr": punto del mundo, "w": peso 0..1, "inclina": tronco hacia delante, "n": normal de la cara}
var manos_en := {}
## Alguien lo lleva a un sitio (colocarse ante una palanca): manda sobre el joystick. INF = nadie.
var guia := Vector3.INF

## Dirección deseada en el mundo (relativa a la cámara) con magnitud 0..1.
func wish_dir() -> Vector3:
	if guia != Vector3.INF:
		return guia
	var m := intent.move
	if m.length() < 0.08:
		return Vector3.ZERO
	var fwd := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	return (right * m.x + fwd * m.y).limit_length(1.0)

func _set_state(s: int) -> void:
	if s == state:
		return
	var old := state
	state = s
	state_time = 0.0
	_hueco = Vector3.INF
	if not s in [State.GROUND, State.AIR, State.SKILL]: _olvida_pasada()
	if old == State.SLIDE:
		_set_capsule(CAPSULE_HEIGHT)
	if s != State.GROUND:
		subida.act = false
		rail = {}
		apoyo_lat.espera = 0.0
	if s != State.AIR and s != State.GROUND:
		caida_l.suelta()                     # el vuelo acabó sin pisar suelo (al agua, a un borde, a un vault): la próxima caída no es «de héroe»
	if s != State.AIR:
		rail_hop = {}
		air_side_t = 0.0
		buoy_air = false
		buoy_aimed = false
		rail_aim_y = -INF
		flip_to = Vector3.INF
	if s != State.GROUND:
		apoyo_lat.activo = false
		rail_clear_v = Vector3.ZERO
		tramp_air = false
		launch_vmax = 0.0
		if s != State.GROUND or _tramp_under().is_empty():
			tramp_bounces = 0
	state_changed.emit(old, s)

func _turn_facing(dir: Vector3, rate: float, dt: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var ang := facing.signed_angle_to(dir, Vector3.UP)
	var step := clampf(ang, -rate * dt, rate * dt) if rate > 0.0 else ang
	facing = facing.rotated(Vector3.UP, step).normalized()

func _emit_move(name: String, quality := 1.0, info := {}) -> void:
	move_performed.emit(name, quality, info)

## Gravedad en el aire. Durante una acrobacia el atleta "flota" algo más (impulso explosivo
## de piernas y brazos): da tiempo a ver cada fase sin acelerar ni ralentizar el giro.
func _air_gravity_base() -> float:
	if tricks.active and state == State.AIR:
		return t.gravity * t.trick_gravity_mult
	return t.gravity

func time_to_ground() -> float:
	# Predictivo: se mira el suelo donde se va a caer (según la velocidad horizontal), no solo el
	# de debajo; saltando desde un borde (plataforma, azotea) el vuelo dura hasta el suelo de abajo
	var p := global_position
	var hv := horizontal_velocity()
	if buoy_aimed and rail_aim_y > -INF and state == State.AIR and p.y > rail_aim_y - 0.15:
		return _fall_time(p.y - rail_aim_y)   # mortal apuntado a una valla: aterriza a su altura
	var gy := _ground_y_at(p)
	if gy == -INF or p.y - gy > 60.0:
		return _llega_a_plataforma(p, hv, 1.2) if hv.length() >= 0.5 and state == State.AIR else 1.2
	var tt := _fall_time(p.y - gy)
	for it in 2:
		if hv.length() < 0.3:
			break
		var g2 := _ground_y_at(p + hv * tt)
		if g2 == -INF or g2 >= gy - 0.25:
			break
		gy = g2
		tt = _fall_time(p.y - gy)
	if hv.length() >= 0.5 and p.y - gy > 0.8 and state == State.AIR:
		return _llega_a_plataforma(p, hv, tt)
	return tt

## Volando sobre un hueco: sigue la parábola y mira si antes del fondo se llega a la plataforma de enfrente
## (sin esto el mortal se repartía hasta el fondo, giraba despacio y llegaba al borde a medias).
var _plat := {"f": -1, "t": 0.0, "v": Vector3.ZERO}
func _llega_a_plataforma(p: Vector3, hv: Vector3, tt: float) -> float:
	var f := Engine.get_physics_frames()
	if _plat.f == f and (_plat.v as Vector3).is_equal_approx(velocity):
		return _plat.t
	var res := tt
	var g := _air_gravity_base()
	var pie := hv.normalized() * 0.2                 # el cuerpo tiene ancho: apoya antes de que llegue su centro
	var k := maxf(velocity.y / g, 0.0) + 0.05
	while k < tt:
		var y := p.y + velocity.y * k - 0.5 * g * k * k
		var s := _ground_y_at(p + hv * k + pie)
		if s > -INF and s >= y and s <= y + 0.45:
			res = _fall_time(p.y - s)
			break
		k += 0.07
	_plat = {"f": f, "t": res, "v": velocity}
	return res

func _fall_time(h: float) -> float:
	var vy := velocity.y
	var g := _air_gravity_base()
	var disc := vy * vy + 2.0 * g * maxf(h, 0.0)
	return (vy + sqrt(disc)) / g

## Altura del suelo en un punto (sobre la piscina, la superficie del agua).
func _ground_y_at(p: Vector3) -> float:
	var gy := sensor.ground_below(p)
	for box in water_volumes:
		var top: float = box.position.y + box.size.y
		if p.y > top and p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z:
			gy = maxf(gy, top)
	return gy

# ---------------------------------------------------------------- bucle

## Lo que se pide mientras aún está flexionando para el mortal (otro gesto, un toque, un golpe corto de GIRO) no se pierde:
## se guarda y sale en cuanto despega, en el mismo orden.
var _carga_gestos := []
var _carga_giro := []
func _guarda_carga(dt: float) -> void:
	if state == State.GROUND and jump_load > 0.0 and jump_flip != "jump":
		if Settings.trick_controls != 5 and jump_load < jump_load_total - dt * 1.5:
			if intent.flick != Vector2.ZERO:
				_carga_gestos.append(intent.flick)
				intent.flick = Vector2.ZERO
			elif intent.jump_pressed:
				_carga_gestos.append(null)
				intent.jump_pressed = false
		if absf(intent.twist) > 0.3: _carga_giro.append(intent.twist)
		return
	if state != State.AIR or not tricks.active:
		_carga_gestos.clear()
		_carga_giro.clear()
		return
	if tricks.air_time < 0.03:
		if absf(intent.twist) < 0.05 and not _carga_giro.is_empty() and absf(tricks.total_twist) > 0.0:
			# soltó GIRO antes de despegar: no sale ya girado, el golpe se da en el aire
			tricks.total.twist = 0.0
			tricks.rate.twist = 0.0
			tricks.twist_manual = false
		return
	if not _carga_gestos.is_empty():
		var g = _carga_gestos.pop_front()
		if g == null: intent.jump_pressed = true
		else: intent.flick = g
	if absf(intent.twist) > 0.05: _carga_giro.clear()              # sigue inclinado: manda el dedo
	elif not _carga_giro.is_empty() and absf(tricks.total_pitch) + absf(tricks.total_roll) > 0.6:
		intent.twist = _carga_giro.pop_front()
		intent.twist_held = true

func _physics_process(dt: float) -> void:
	if router:
		intent = router.intent
	state_time += dt
	ledge_cooldown = maxf(0.0, ledge_cooldown - dt)
	bar_catch_cd = maxf(0.0, bar_catch_cd - dt)
	wall_cooldown = maxf(0.0, wall_cooldown - dt)
	stun = maxf(0.0, stun - dt)
	if kong_used and intent.jump_pressed and intent.jump_charge > 0.0:
		intent.jump_pressed = false          # al mantener SALTO ya salió el kong: soltarlo no salta
	_guarda_carga(dt)
	if intent.jump_pressed:
		salto_pies = intent.jump_pies
	elif jump_buffer <= 0.0 and jump_load <= 0.0 and state == State.GROUND:
		salto_pies = 0
	# Las caídas grandes se absorben más despacio (recepción a cuatro apoyos)
	# Amortiguación de la recepción: dura ~0,35-0,5 s (las rodillas bajan y suben, no es un golpe seco)
	land_impact = move_toward(land_impact, 0.0, dt * (1.3 if float(last_landing.get("impact", 0.0)) > 6.0 else (1.6 if land_trick else 1.7)))
	land_timer += dt
	posa_t = 0.0 if intent.jump_pressed or jump_load > 0.0 or state != State.GROUND else maxf(posa_t - dt, 0.0)      # SALTO lo corta
	if ritmo != "" and (state in [State.CRASH, State.SWIM, State.ROLL, State.VAULT] or state == State.GROUND and land_timer > 0.12 and jump_load <= 0.0 and jump_buffer <= 0.0 and land_flip_t <= 0.0):
		ritmo = ""
	if toque_pronto and jump_load <= 0.0:
		if state == State.AIR and tricks.air_time > 0.03:
			intent.jump_pressed = true
			toque_pronto = false
		elif state != State.AIR:
			toque_pronto = false
	if intent.jump_pressed and intent.flip_press == 99:
		_marca_ritmo()
	jump_buffer = t.jump_buffer_time if intent.jump_pressed else maxf(0.0, jump_buffer - dt)
	jump_t_empuja = 0.35 if wish_dir().dot(facing) > 0.25 else maxf(0.0, jump_t_empuja - dt)
	if intent.jump_pressed and air_kind == "stride" and state == State.AIR:
		jump_buffer = 0.28                   # en plena zancada el dedo puede adelantarse un poco
	if intent.jump_pressed or intent.jump_held or intent.salto_dedo or intent.jump_charge > 0.0:
		con_salto = true
	elif state == State.GROUND and jump_load <= 0.0 and jump_buffer <= 0.0 or state == State.SKILL and skill.is_empty():
		con_salto = false
	zancada.tick(dt)
	poderes.tick(dt)
	roll_buffer = t.roll_window if intent.action_pressed else maxf(0.0, roll_buffer - dt)
	if intent.flick != Vector2.ZERO:
		flick_buffer = intent.flick
		flick_timer = 0.25
	elif jump_load <= 0.0:
		flick_timer = maxf(0.0, flick_timer - dt)    # durante la flexión el gesto pedido se conserva
	kick_timer = 0.25 if intent.kick else maxf(0.0, kick_timer - dt)
	axe_q = maxf(0.0, axe_q - dt)
	vault_buffer = 0.3 if intent.vault_pressed else maxf(0.0, vault_buffer - dt)
	usa_buffer = 0.3 if intent.usar else maxf(0.0, usa_buffer - dt)
	grab_buffer = 0.3 if intent.grab_pressed else maxf(0.0, grab_buffer - dt)
	dive_buffer = maxf(0.0, dive_buffer - dt)
	stick_t = maxf(0.0, stick_t - dt) if intent.move.length() > 0.2 else 0.0
	dive_air_buffer = maxf(0.0, dive_air_buffer - dt) if state == State.AIR else 0.0
	chain.tick(dt)
	roundoff_timer = chain.time_left()
	# Gestos del joystick derecho: solo cuentan los que empiezan en el suelo (o durante una
	# habilidad / tumbado). Un giro del aire que sigue inclinado al aterrizar no dispara nada.
	if intent.jump_pressed or intent.vault_pressed:
		gestures.cancel()
	var can_start := (state == State.GROUND and jump_load <= 0.0 and not intent.jump_held) or state == State.SKILL or state == State.CRASH
	gesture_event = gestures.update(intent.rot, dt, can_start)
	chain_event_t = maxf(0.0, chain_event_t - dt)
	if chain_event_t <= 0.0:
		chain_event = {}
	if not gesture_event.is_empty() and state == State.SKILL and gesture_event.type != "release":
		chain_event = gesture_event
		chain_event_t = 0.45
	# Botonera: botón de un movimiento de suelo (como un gesto: en una habilidad queda en cola)
	if intent.skill_request != "":
		var bev := {"type": "skill", "id": intent.skill_request}
		if state == State.SKILL and intent.skill_request == "td_raiz" and skill.get("id", "") == "scoot" and float(skill.s) < 0.34:
			_start_skill("td_raiz", int(skill.side), 0.05)      # SCOOT mantenido: la misma carga acaba en TD RAIZ
		elif state == State.SKILL:
			chain_event = bev
			chain_event_t = 0.45
		elif state == State.GROUND or state == State.CRASH:
			gesture_event = bev
	double_buffer = 0.25 if intent.double_flip else maxf(0.0, double_buffer - dt)
	if intent.butterfly_request:
		butterfly_buffer = 0.25
	elif jump_load <= 0.0:
		butterfly_buffer = maxf(0.0, butterfly_buffer - dt)
	_suelta_cork_pedido(dt)
	if intent.cork_request:
		cork_buffer = 0.25
		cork_side = _lado(-1 if intent.move.x > 0.3 else 1)     # el tirabuzón gira hacia donde empujas
	elif jump_load <= 0.0:
		cork_buffer = maxf(0.0, cork_buffer - dt)
	_tick_gestures(dt)
	if intent.respawn_pressed:
		respawn()
		return
	if state != State.GROUND or jump_load > 0.0: escalera.suelta()
	prev_velocity = velocity
	buoy_cd = maxf(0.0, buoy_cd - dt)
	if (state == State.GROUND or state == State.AIR) and _tramp_check(dt):
		return
	if (state == State.GROUND or state == State.AIR) and _buoy_check(dt):
		return
	_cap_jump()
	if state == State.GROUND and _wade_too_deep():
		return
	match state:
		State.GROUND:
			if subida.act and (jump_buffer > 0.0 or vault_buffer > 0.0 or flick_timer > 0.0 or cork_buffer > 0.0 or dive_buffer > 0.0 or stun > 0.0 or intent.flip_press != 99):
				subida.corta()
			if subida.act: subida.tick(dt)
			else: _state_ground(dt)
		State.AIR: _state_air(dt)
		State.VAULT: _state_vault(dt)
		State.WALLRUN: _state_wallrun(dt)
		State.WALLCLIMB: _state_wallclimb(dt)
		State.HANG: _state_hang(dt)
		State.CLIMB_UP: _state_climb_up(dt)
		State.ROLL: _state_roll(dt)
		State.CRASH: _state_crash(dt)
		State.SWIM: _state_swim(dt)
		State.SKILL: _state_skill(dt)
		State.SLIDE: _state_slide(dt)
	_cap_jump()
	_tick_balance(dt)
	_update_context_hint()
	if giro_guardado > 0.0 and state == State.AIR and tricks.air_time <= GIRO_TARDE and velocity.y > 0.0 and absf(intent.twist) > TrickSystem.TWIST_DEAD:
		velocity.y += giro_guardado
		giro_guardado = 0.0
	if giro_guardado > 0.0 and (state != State.AIR or tricks.air_time > GIRO_TARDE):
		giro_guardado = 0.0                  # no se usó en este despegue: no se queda para un vuelo posterior
	if rebote_guardado > 0.0:
		if state != State.AIR or velocity.y <= 0.0:
			rebote_guardado = 0.0
		elif tricks.active and maxi(int(tricks.goal.get("pitch", 0)), int(tricks.goal.get("roll", 0))) >= 2:
			velocity.y += rebote_guardado      # pide otra vuelta subiendo: ahora sí hace falta toda la altura
			rebote_guardado = 0.0
	if tricks.active and not _trick_was_active and state == State.AIR:
		if vuelo_flojo:
			tricks.sin_fuerza = 1.0 if ritmo_lado > 0 else -1.0
			tricks.sin_giro = vuelo_sin_giro
			ritmo_lado = -ritmo_lado
		if air_kind in ["run", "stand"] and not buoy_air and not buoy_aimed and tricks.air_time < 0.4 \
				and velocity.y > 0.0 and not vuelo_flojo and con_salto and _aim_flip_at_rail():
			pass                                   # mortal hacia una valla/barra: cae encima
		elif air_kind in ["run", "stand"] and not buoy_air and not buoy_aimed and tricks.air_time < 0.4:
			# Un mortal convierte la carrera en giro y altura: no sale lanzado hacia delante
			var cap := maxf(flip_hs_cap(), flip_over_hs)   # (salvo para pasar un obstáculo)
			flip_air_cap = cap
			var gap_hs := _flip_gap_hs(cap) if con_salto else -1.0
			var hvf := horizontal_velocity().limit_length(cap)
			if gap_hs > 0.0:
				hvf = ObstacleSensor.flat(horizontal_velocity()).normalized() * gap_hs   # se lanza al otro muro
			velocity.x = hvf.x
			velocity.z = hvf.z
			if not vuelo_flojo and gap_hs <= 0.0 and flip_over_hs <= 0.0 and _contra_inercia():
				tricks.sin_fuerza = float(lado_combo if lado_combo != 0 else (1 if ritmo_lado > 0 else -1))
				tricks.sin_giro = false
				tricks.de_espaldas = int(tricks.dir.pitch) < 0 and facing.dot(pasada) < -0.35
				caida_roza = 5.0
		if perfect_ready > 0 and tricks.air_time < 0.3:
			_apply_perfect_bonus(perfect_ready)
		perfect_ready = 0
		flip_over_hs = 0.0
		trick_started.emit(tricks.style)
	if perfect_ready > 0 and (state != State.AIR or tricks.air_time >= 0.3):
		perfect_ready = 0
		perfect_streak = 0                        # despegó sin mortal: la racha se pierde
	if perfect_bonus_t > 0.0 and state in [State.GROUND, State.SKILL]:
		perfect_bonus_t -= dt
		if perfect_bonus_t <= 0.0:
			perfect_streak = 0                    # no se continuó a tiempo
	_trick_was_active = tricks.active and state == State.AIR
	empuje.tick(dt)
	if state != State.AIR and patada.w > 0.0: patada.suelta()
	if global_position.y < t.kill_y:
		bailed.emit("fall")
		respawn()

# ---------------------------------------------------------------- suelo

func _state_ground(dt: float) -> void:
	last_wall_normal = Vector3.ZERO         # de pie, por la vía que sea: ya puede volver a correr por ese lado
	pivote.espera = maxf(pivote.espera - dt, 0.0)
	if pasada != Vector3.ZERO or lado_combo != 0:
		pasada_t = pasada_t + dt if jump_load <= 0.0 and jump_buffer <= 0.0 and not chain.active() else 0.0
		if pasada_t > PASADA_T: _olvida_pasada()
	arrancada.espera = maxf(arrancada.espera - dt, 0.0)
	if not rail.is_empty() and _rail_tick(dt):
		return
	if apoyo_lat.activo:
		apoyo_lat.tick(dt)
		return
	var wish := wish_dir() if not zancada.plantado() else Vector3.ZERO
	var hv := horizontal_velocity()
	if jump_load <= 0.0 and stun <= 0.0 and is_on_floor() and pivote.viaja(wish, hv, dt): wish = hv.normalized()
	var mag := wish.length()
	var spd := hv.length()
	_parado_t = _parado_t + dt if spd < 0.35 else _parado_t if spd < 1.0 else 0.0
	if mag <= 0.08:
		dash_t = 0.0
		pivote.suelta()
		arrancada.suelta()
	if mag > 0.08:
		var target_speed := ground_target_speed(mag)
		var running := (intent.sprint or mag > 0.93) and tope_palanca >= 1.0
		if running:
			# El sprint no es instantáneo: se acumula corriendo recto (y en flow se va algo más rápido).
			target_speed = lerpf(t.run_speed + 0.6, t.sprint_speed, momentum * sprint_allow) * (1.0 + t.flow_speed_bonus * flow_boost * sprint_allow)
		if stun > 0.0:
			target_speed *= 0.35
		if guia != Vector3.INF:
			target_speed = minf(target_speed, t.walk_speed * 0.95)      # va solo a un mecanismo: frena y llega andando (corriendo daba vueltas alrededor sin acertar)
		if stick_t > 0.0:
			target_speed = minf(target_speed, stick_cap)   # recién subido a algo corto: clava los pies
		if posa_t > 0.0:
			target_speed = 0.0
		elif last_landing.has("posa") and land_timer < POSA_MANOS + 0.42:      # se levanta y echa a andar a la vez, sin salir disparado
			target_speed = minf(target_speed, 0.6 + 8.0 * maxf(land_timer - POSA_MANOS, 0.0))
		var desired := wish.normalized()
		var heading := hv / spd if spd > 0.4 else desired
		var ang := heading.signed_angle_to(desired, Vector3.UP)
		# Arrancar hacia atrás desde parado: primero gira sobre sí mismo, luego acelera.
		if stun <= 0.0 and jump_load <= 0.0 and stick_t <= 0.0 and posa_t <= 0.0 and not (last_landing.has("posa") and land_timer < POSA_MANOS + 0.42) and is_on_floor() and not chain.active():
			pivote.intenta(wish, hv, running)
			if pivote.activo:                            # la media vuelta pasa por velocidad cero: eso no es arrancar
				arrancada.suelta()
			elif poderes.arranque:
				arrancada.intenta(wish, hv, running)
		else:
			pivote.suelta()
			arrancada.suelta()
		var pivot := spd < 1.2 and absf(facing.signed_angle_to(desired, Vector3.UP)) > 1.7
		if running and absf(ang) < 0.6 and stun <= 0.0 and spd > t.run_speed * 0.8:
			momentum = minf(1.0, momentum + dt / t.momentum_build)
		elif absf(ang) > 1.2:
			momentum = maxf(0.0, momentum - dt * 1.6)    # giro cerrado: se pierde la carrera
		elif not running:
			momentum = maxf(0.0, momentum - dt * 0.5)
		var turn_rate := lerpf(t.turn_rate_slow, t.turn_rate_fast, clampf(spd / t.sprint_speed, 0.0, 1.0))
		# Paso preciso (hasta velocidad de andar): va exactamente hacia donde apunta el joystick,
		# sin arcos; contra una pared solo avanza la parte paralela a ella (no se desliza con toda
		# la velocidad haciendo semicírculos). La inercia y el giro abierto, solo corriendo.
		var precise := target_speed <= t.walk_speed + 0.01 and spd < t.walk_speed + 0.6
		# DASH DE SALIDA: desde parado un empujón lo lleva unos tres metros más deprisa de lo que corre y cae ya en la carrera. No es
		# otro estado: se puede saltar o girar en cualquier momento, y el suelo no se rompe.
		if running and stun <= 0.0 and jump_load <= 0.0 and _parado_t > 0.12 and not pivote.activo and absf(facing.signed_angle_to(desired, Vector3.UP)) < 1.2:
			_parado_t = 0.0
			# con un obstáculo cerca no se lanza: llega a él con la carrera de siempre, medida para pasarlo
			var o := global_position + Vector3.UP * 0.35
			if sensor.ray(o, o + desired * 6.0).is_empty(): dash_t = DASH_SALE
		if not running: dash_t = 0.0
		if dash_t > 0.0:
			dash_t = maxf(dash_t - dt, 0.0)
			target_speed += DASH_MAS * pow(sin(PI * clampf(1.0 - dash_t / DASH_SALE, 0.0, 1.0)), 2.0)
		_sale_t = 0.7 if pivote.activo or arrancada.activo else maxf(_sale_t - dt, 0.0)
		if pivote.activo:
			hv = pivote.paso(dt, wish)
			spd = hv.length()
			heading = hv / spd if spd > 0.05 else pivote.d1
			momentum = maxf(momentum, 0.0) if pivote.activo or poderes.lanza and pivote.derrape else minf(momentum, lerpf(0.55, 0.3, pivote.k))
		elif arrancada.activo:
			hv = arrancada.paso(dt, wish)
			spd = hv.length()
			heading = hv / spd if spd > 0.05 else arrancada.d
		elif precise:
			heading = desired
			var acc_p := t.decel if spd > target_speed else lerpf(t.accel_start, t.accel, clampf(spd / t.sprint_speed, 0.0, 1.0))
			if spd < target_speed and target_speed < t.walk_speed:
				acc_p = minf(acc_p, 7.0)
			if pivot and spd < target_speed:
				acc_p *= 0.25
			spd = move_toward(spd, target_speed, acc_p * dt)
		elif absf(ang) > 2.3 and spd > t.run_speed * 0.75:
			spd = move_toward(spd, 0.0, t.skid_decel * dt)    # derrape antes de girar
			if spd < 2.0:
				heading = desired
		else:
			# Giro proporcional a lo que falta (rápido al empezar, suave al llegar), con el límite de
			# la inercia a esa velocidad: sin giros a ritmo constante que se sienten de robot
			var turn_step := ang * (1.0 - exp(-t.turn_response * dt))
			# Los ajustes finos de puntería (pocos grados) se completan enseguida: precisión al apuntar
			turn_step = signf(ang) * minf(absf(ang), maxf(absf(turn_step), 2.5 * dt))
			heading = heading.rotated(Vector3.UP, clampf(turn_step, -turn_rate * dt, turn_rate * dt))
			# Arranque explosivo: acelera mucho al salir y menos cerca de la velocidad máxima.
			if _sale_t > 0.0 and running: target_speed = maxf(target_speed, spd)      # acaba de dispararse: no pierde lo que ha ganado
			var acc := t.overspeed_decel if dash_t <= 0.0 else 22.0
			if spd < target_speed:
				acc = lerpf(t.accel_start, t.accel, clampf(spd / t.sprint_speed, 0.0, 1.0))
				if pivot:
					acc *= 0.25
				if land_timer < 0.5 and not (last_landing.get("trick", {}) as Dictionary).is_empty(): acc = minf(acc, SALE_MORTAL)
				if target_speed < t.walk_speed:
					acc = minf(acc, 7.0)               # pasos cortos: arranque suave y preciso (sin tirón)
			elif target_speed < t.walk_speed:
				acc = t.decel                          # al aflojar el joystick frena enseguida a la nueva velocidad
			spd = move_toward(spd, target_speed, acc * dt)
		hv = heading * spd
		hv = _stair_assist(hv, wish)
		if not running and stun <= 0.0 and jump_load <= 0.0:
			hv = _edge_stop(hv, dt)
		else:
			edge_push_t = 0.0
	elif jump_load <= 0.0 and not chain.active():   # flexión del salto o rebote de un enlace: conserva el impulso
		hv = hv.move_toward(_pisa_dentro() if spd < 0.7 else Vector3.ZERO, t.decel * dt)
		momentum = maxf(0.0, momentum - dt * 2.5)
	var tope := escalera.tick(hv, mag) if jump_load <= 0.0 and stun <= 0.0 else INF
	if hv.length() > tope:                       # llega corriendo a una escalera: frena para poder pisarla
		hv = hv.normalized() * maxf(tope, hv.length() - Escalera.FRENO * 2.2 * dt)
		momentum = maxf(0.0, momentum - dt * 1.5)
	if punteo_v > 0.0:
		if jump_load > 0.0 and hv.length() > 0.5:
			# último paso y bloqueo: la carrera se frena mientras los dos pies se clavan delante (antes se deslizaba agachado)
			hv = hv.normalized() * minf(punteo_v, lerpf(punteo_v, punteo_sale, smoothstep(0.0, 0.62, punteo_u())))
		else: punteo_v = 0.0
	if batida_v > 0.0:
		if jump_load > 0.0 and hv.length() > 0.5:
			# la batida gasta la carrera mientras el pie pisa, no de golpe al despegar
			# (si se afloja el joystick, la carrera que se guarda para el salto baja igual que siempre)
			var afloja := minf(hv.length() - Vector2(velocity.x, velocity.z).length(), 0.0)
			batida_v = maxf(batida_v + afloja, 0.5)
			batida_sale = minf(batida_sale, batida_v)
			hv = hv.normalized() * minf(batida_v, lerpf(batida_v, batida_sale, smoothstep(0.0, 1.0, punteo_u())))
			batida_falta += (batida_v - hv.length()) * dt
		else: batida_v = 0.0
	if jump_load > 0.0 and patea_uno():          # plantado sobre un pie: el palo no lo echa a correr mientras patea
		hv = hv.limit_length(maxf(Vector2(velocity.x, velocity.z).length(), 1.2))
	var de_esp := _cae_de_espaldas() and jump_load <= 0.0
	espaldas_f = (1 if land_timer < ESPALDAS_T else 2) if de_esp else 0
	if espaldas_f != 2: _esp_lado = Vector3.ZERO
	elif espaldas_pie != "":
		if _esp_lado == Vector3.ZERO: _esp_lado = facing.cross(Vector3.UP).normalized() * (1.0 if espaldas_pie == "r" else -1.0)
		if hv.length() > 0.1 and facing.dot(hv.normalized()) < 0.95:
			move_and_collide(_esp_lado * ESPALDAS_PASA * dt)      # gira alrededor del pie: la cadera pasa al otro lado y las piernas no se cruzan
	if de_esp and hv.length() > 0.1:
		# ha caído de espaldas a la marcha: amortigua frenando, se da la vuelta sobre el pie y solo entonces corre
		var va0 := Vector2(velocity.x, velocity.z).length()
		hv = hv.normalized() * (move_toward(va0, ESPALDAS_V, 16.0 * dt) if land_timer < ESPALDAS_T else minf(hv.length(), maxf(va0, ESPALDAS_V) + (4.0 if facing.dot(hv.normalized()) < 0.5 else 17.0) * dt))
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y = -1.0
	if side_turn > 0.0 and jump_load > 0.0:
		# Sideflip en carrera: antes de despegar el atleta se pone de lado (eje del mortal
		# perpendicular a la carrera) y seguirá avanzando mientras gira, mirando al lado.
		_turn_facing(side_target, absf(facing.signed_angle_to(side_target, Vector3.UP)) / maxf(jump_load - 0.28 * jump_load_total, dt), dt)      # ya de lado al clavar los pies
	elif pivote.activo:
		facing = pivote.rumbo(pivote.t)
	elif arrancada.activo:
		facing = arrancada.rumbo(arrancada.t)
	elif pasada != Vector3.ZERO and jump_load > 0.0 and _cara_para(jump_flip if jump_flip != "jump" else _flip_kind(speed())) != Vector3.ZERO:
		# flexión dentro de una pasada: se coloca para el mortal pedido si da tiempo; casi de espaldas a lo que necesita, no se gira solo
		var cara := _cara_para(jump_flip if jump_flip != "jump" else _flip_kind(speed()))
		var falta := facing.angle_to(cara)
		if falta < INERCIA_ANG: _turn_facing(cara, falta / maxf(jump_load, dt), dt)
	elif pasada != Vector3.ZERO and land_trick and land_timer < (ESPALDAS_T if intent.move.length() > 0.2 else ENLACE_VENTANA) and facing.dot(pasada) < -0.35 and not _palo_cambia():
		pass        # ha caído de espaldas a la marcha y aún puede enlazar: no se da la vuelta solo
	elif jump_load > 0.0 and patea_uno():
		pass        # sale hacia donde mira: sobre un pie no se gira a mitad de la patada
	elif hv.length() > 0.3 and (mag > 0.08 or not chain.active()):
		# Tras una rondada/flic-flac se sigue deslizando de espaldas: no se gira solo
		_turn_facing(hv, t.facing_turn, dt)
	elif mag > 0.08:
		_turn_facing(wish, t.facing_turn, dt)

	if jump_load > 0.0:
		# Flexión de piernas y brazos atrás antes de despegar (anticipación del salto).
		if jump_flip == "jump" and flick_timer > 0.0 and not chain.active():
			# El gesto llegó durante la flexión: se alarga a la del mortal pedido
			jump_flip = _flip_kind(horizontal_velocity().length())
			if carga_prec or jump_load_kind == "stand" and not batida_uno:
				jump_load = minf(jump_load, TAKEOFF["jump"].load)       # el mortal no espera a la flexión larga
				carga_prec = false
			var extra: float = TAKEOFF[jump_flip].load - TAKEOFF["jump"].load
			jump_load += extra
			jump_load_total += extra
		if intent.jump_pressed and jump_load < jump_load_total and jump_load_kind == "stand" and jump_flip == "jump":
			jump_load = minf(jump_load, 0.03)
			toque_pronto = true              # segundo toque antes de despegar: vale en cuanto esté en el aire
		jump_load -= dt
		if not rebota.is_empty():            # los pies, clavados: el cuerpo pasa por encima lo que pasa en la captura
			var pr := ClipCuerpo.carga(rebota.clip).paso(rebota.t, rebota.t + dt).z * (0.907 / dt)
			rebota.t += dt
			if jump_load > 0.0: velocity = (rebota.dir as Vector3) * pr + Vector3.DOWN
			else:
				velocity = rebota.v
				rebota = {}
		if zancada.cargando:
			zancada.lleva()
		if carga_prec:                       # a pies juntos: planta los dos pies y se queda en el sitio
			var vh := _edge_stop(Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, 45.0 * dt), dt)
			velocity.x = vh.x
			velocity.z = vh.z
		if not hop_q.is_empty():
			velocity.x = 0.0
			velocity.z = 0.0
			_turn_facing(hop_q.face, 12.0, dt)
			if jump_load <= 0.0:
				_launch_hop()
			else:
				move_and_slide()
			return
		if absf(intent.twist) >= 0.35:
			# El tirabuzón se inicia ya en el despegue (como en la realidad): cuenta el GIRO de la flexión
			pre_twist += dt
			pre_twist_dir = intent.twist
		if jump_load <= 0.0:
			if zancada.cargando:
				zancada.sale()
				return
			_takeoff(jump_load_kind)
			return
	elif stun <= 0.0:
		if _kong_hold_tick():
			return
		if _kong_llega_tick(dt):
			return
		if _pasa_tick(dt):
			return
		if reverso_t > 0.0 and _llega_al_reverso(spd):
			return
		if apoyo_lat.llega(dt, spd):
			return
		if zancada.sube_solo(spd):
			return                             # algo bajo delante: lo sube solo, sin pulsar nada
		# VAULT: supera el obstáculo con la técnica viable (variante = dirección del joystick derecho);
		# si es una pared alta, trepa. AGARRAR junto a una pared: escalada.
		# VAULT junto a una barra alta corriendo: pasa por debajo (Bar Swing, movimiento automático).
		# SALTO en cambio se cuelga de ella para balancearse a mano.
		var llegando := reverso_t > 0.0
		if vault_buffer > 0.0 and (_try_vault() or _try_bar_swing() or _try_wall_climb()):
			vault_buffer = 0.0
			ground_wait = 0.0
			# con el reverso ya pedido y aún llegando al muro, VAULT pulsado otra vez no para la carrera (se quedaba clavado en el sitio)
			if not (llegando and state == State.GROUND and reverso_t > 0.0):
				return
		if grab_buffer > 0.0 and _try_wall_climb():
			grab_buffer = 0.0
			return
		if dive_buffer > 0.0:
			dive_buffer = 0.0
			if not _kong_por_dive():
				_dive()
			return
		if not gesture_event.is_empty() and jump_buffer <= 0.0 and vault_buffer <= 0.0 and not _obstacle_ahead():
			if _ground_gesture(gesture_event):
				return
		if jump_buffer > 0.0 and not _espera_muro(spd) and not _espera_empuje(spd, dt):
			jump_buffer = 0.0
			# (el giro en farola agarrando el poste se quitó: saltaba solo al pasar junto a postes)
			flip_over_q = _flip_requested()
			flip_over_dir = (horizontal_velocity().normalized() if spd > 0.5 else ObstacleSensor.flat(facing).normalized()) if flip_over_q else Vector3.ZERO
			if not flip_over_q and rendija.intenta(spd):
				return                         # muro abajo y muro arriba: pasa tumbado por el hueco
			if not flip_over_q and flick_timer <= 0.0 and vault_pref == "" and (escalada.sobre_verja(spd) or escalada.verja_cerca()):
				return                         # verja alta con muro al lado: lo pisa y pasa por encima · verja delante: Gate Vault
			if ritmo in ["", "bien"] and not chain.active():
				# SIDE FLIP con un escalón o muro bajo delante: manda sobre pasarlo con parkour
				if con_salto and _mortal_de_frente(spd):
					if apoyo_lat.activo: apoyo_lat.tick(dt)
					else: _mover_sin_clavarse()
					return
				_prepare_side_turn(spd)
				if side_turn > 0.0 and con_salto and apoyo_lat.intenta(side_travel, spd, "run" if spd > 3.0 else "stand"):
					jump_flip = _flip_kind(maxf(spd, 1.0))
					return
				side_turn = 0.0
			if not flip_over_q and flick_timer <= 0.0 and cork_buffer <= 0.0 and kick_timer <= 0.0 and mad_stage == 0 and not super_jump_q \
					and not one_foot_q and vault_pref == "" and not zancada.hay_serie(spd) and _sube_pilar():
				return                         # resto de columna, tocón o poste delante: arriba de él
			if not flip_over_q and flick_timer <= 0.0 and cork_buffer <= 0.0 and kick_timer <= 0.0 and mad_stage == 0 and not super_jump_q \
					and salto_pies != 2 and zancada.intenta(spd):
				return                         # zancada, salto lateral o diagonal: a una pierna
			if not flip_over_q and flick_timer <= 0.0 and cork_buffer <= 0.0 and kick_timer <= 0.0 and mad_stage == 0 and not super_jump_q \
					and not one_foot_q and vault_pref == "" and dive_q <= 0.0 and not chain.active() and _pasa_al_llegar(spd):
				return                         # corriendo hacia algo que se pasa: el toque es el paso de parkour, no el salto que cae encima
			if not flip_over_q and Settings.parkour_auto and spd > 3.0 and _try_rail_hop(true):
				# Corriendo y SALTO ya pegado a una valla fina: la pasa con parkour
				force_vault = true
				var ok := _try_vault()
				force_vault = false
				if ok:
					return
			if not flip_over_q and salto_pies != 2 and spd > 3.0 and intent.move.length() > 0.35 and zancada.longi(wish_dir().normalized(), spd):
				return                         # corriendo hacia una valla: longi, batida a un pie y dos pies encima
			if not flip_over_q and _try_rail_hop():
				return                         # SALTO hacia una valla fina (parado, o corriendo desde 1,3-3 m): arriba de ella
			if not flip_over_q and _try_precision_hop():
				return                         # poste o bloque pequeño delante: salto de precisión a su centro
			if not flip_over_q and _try_vault():
				return                         # con un mortal pedido salta el obstáculo con el mortal
			if not flip_over_q and flick_timer <= 0.0 and cork_buffer <= 0.0 and kick_timer <= 0.0 and mad_stage == 0 and not super_jump_q \
					and vault_pref == "" and dive_q <= 0.0 and not chain.active() and _sube_superficie():
				return                         # el salto da para caer encima de lo que hay delante: cae encima
			if _try_bar_jump():
				return                         # barra alta delante: salta hacia ella y se cuelga (balanceo a mano)
			if _try_bar_swing():
				return                         # barra baja (no da para colgarse estirado): pasa por debajo
			if _try_wall_climb():
				return
			if cork_buffer > 0.0 and not chain.active() and t.jump_load_time > 0.0 and not (chutada_q and spd > 3.0):
				# Cork quieto o con un paso: carga, patada de la pierna de atrás y despegue vertical
				# (la chutada en carrera despega directamente, sin frenar: patada y mortal avanzando)
				cork_buffer = 0.0
				flick_timer = 0.0
				if one_foot_q and not zancada.cae.is_empty():
					cork_side = -int(zancada.cae.p)          # apoya la pierna que ha recibido y patea la libre
					zancada.ventana = maxf(zancada.ventana, 0.5)   # la carga no gasta la inercia que traía
					_start_skill("cork_swing_uno", cork_side)
				else:
					_start_skill("cork_swing_chut" if chutada_q else "cork_swing", cork_side)
				return
			var kind := "run" if spd > 3.0 else "stand"
			_prepare_side_turn(spd)
			if _es_enlace():
				jump_flip = _flip_kind(spd)
				enlaza = true
				enlace_desde = land_timer
				jump_load = maxf(ENLACE_T - land_timer, ENLACE_MIN)
				if patea_uno():
					jump_load = maxf(jump_load, maxf(PATADA_T + carga_uno, 0.035))
				jump_load_total = jump_load
				jump_load_kind = kind
				return
			if side_turn <= 0.0 and not chain.active() and (land_impact > 0.3 or t.jump_load_time <= 0.0):
				# Rebote: las piernas ya vienen flexionadas del aterrizaje → enlace inmediato.
				_takeoff(kind)
				return
			# Cada mortal tiene su propio despegue (flexión, brazos, impulso). En un enlace la
			# recepción ya es la flexión: contacto corto de rebote (0,06 s).
			jump_flip = _flip_kind(spd)
			var load: float = TAKEOFF[jump_flip].load if t.jump_load_time > 0.0 else 0.0
			jump_load = maxf(load if not chain.active() else 0.06, 0.2 if side_turn > 0.0 else 0.0)
			if load > 0.0 and patea_uno():
				jump_load = maxf(jump_load, maxf(PATADA_T + carga_uno, 0.035))
			carga_prec = salto_pies != 1 and kind == "stand" and jump_flip == "jump" and not chain.active() and load > 0.0 and _va_de_precision()
			if carga_prec:
				jump_load = lerpf(CARGA_PRECISION, 0.18, clampf((spd - 1.8) / 1.2, 0.0, 1.0))
			jump_load_total = maxf(jump_load, 0.01)
			jump_load_kind = kind
			punteo_sale = PUNTEO_SALE
			if jump_flip == "side" and spd > t.sprint_speed * A_TOPE:
				var mu := sensor.probe_vault(global_position, hv.normalized(), 24.0, 1.25, 0.45)
				if not mu.is_empty() and not mu.mount: punteo_sale = spd * 0.84
			punteo_v = spd if spd > 3.2 and jump_load >= 0.18 and jump_flip in PUNTEO and not chain.active() and not patea_uno() \
				and not (jump_flip == "front" and Settings.flip_anim_style > 0) else 0.0      # el estilo «capturado» es un webster: batida a un pie
			batida_v = 0.0
			if punteo_v <= 0.0 and spd > 3.2 and jump_load > 0.03 and jump_flip in BATIDA_FRENA and not chain.active() and not patea_uno() \
					and sensor.ray(global_position + Vector3.UP * 0.35, global_position + Vector3.UP * 0.35 + hv.normalized() * 3.0).is_empty():
				batida_v = spd
				batida_falta = 0.0
				batida_sale = clampf(spd * BATIDA_HS, 3.5, 6.0) if jump_flip == "jump" else FLIP_HS_NEAR + 0.2
			batida_uno = salto_pies != 2 and (kind == "run" and spd > 3.0 or salto_pies == 1) and jump_flip == "jump" and not chain.active() and load > 0.0
			if batida_uno:
				zancada.pierna = zancada._de_apoyo()     # corriendo se bate siempre con una pierna
				zancada.tipo = "larga"
			elif kind == "stand" and jump_flip == "jump" and load > 0.0 and not carga_prec and not chain.active() and spd < 1.0:
				jump_load = maxf(jump_load, CARGA_PARADO)         # de parado hay que sentarse y echar los brazos atrás
				jump_load_total = jump_load
		if intent.action_pressed and spd > 3.0:
			_start_roll(false)
			return
		if rendija.tick(dt, spd):
			return
		if spd > SLIDE_MIN_SPEED and mag > 0.5 and _slide_gap_ahead(hv / spd, spd):
			_start_slide()
			return
	_mover_sin_clavarse()
	if not is_on_floor():
		if jump_load > 0.0:
			if zancada.cargando:
				zancada.sale()
				return
			_takeoff(jump_load_kind)
			return
		if _baja_peldano(dt):
			return
		coyote = t.coyote_time
		_enter_air("fall")

## BAJAR UN PELDAÑO no es caerse: si justo debajo hay suelo a la altura de un escalón, sigue andando y baja con él
## (antes cada peldaño contaba como una caída y el personaje bajaba las escaleras recibiendo con los brazos por delante).
const PELDANO := 0.42
func _baja_peldano(dt: float) -> bool:
	var y := sensor.ground_below(global_position + Vector3.UP * 0.1)
	var hueco := global_position.y - y
	if hueco > PELDANO or hueco < -0.1 or velocity.y > 0.5:
		return false
	var baja := minf(maxf(hueco, 0.0), maxf(1.6, speed() * 0.65 + 0.3) * dt)
	if baja > 0.0:
		move_and_collide(Vector3.DOWN * baja)      # pasado el canto, la pierna de delante lleva el cuerpo abajo
	velocity.y = 0.0
	return true

## Si el salto lleva un mortal lateral: alarga un poco la flexión y gira el cuerpo de lado (el
## lado hacia el que gira el mortal mira hacia delante). Así el sideflip avanza hacia donde se dirige
## al personaje, como un mortal adelante pero de lado, también parado o andando.
## Sideflip pedido en el aire (botón SIDE FLIP tras SALTO, o rueda en el aire): como un mortal
## adelante pero de lado. El cuerpo se pone de lado en un instante y el mortal avanza hacia donde el
## jugador dirige al personaje (joystick); sin joystick, hacia donde iba o miraba.
func _begin_air_side(d: Vector2) -> void:
	var sec := TouchControls.sector_of(d)
	if sec != 0 and sec != 4:
		return
	var hs := 1.0 if sec == 0 else -1.0
	var hv := horizontal_velocity()
	var v := hv
	var wd := wish_dir()
	wd.y = 0.0
	var steering := intent.move.length() > 0.2 and wd.length() > 0.01
	if steering:
		v = wd
	elif v.length() < 0.5:
		v = Vector3(facing.x, 0.0, facing.z)
	v.y = 0.0
	v = v.normalized()
	side_axis = Vector3.UP.cross(v) * hs
	var tgt := v.rotated(Vector3.UP, SIDE_ANG * hs)
	if absf(facing.signed_angle_to(tgt, Vector3.UP)) < 0.25:
		return                                    # ya despegó de lado (rueda en la flexión)
	side_target = tgt
	air_side_t = AIR_SIDE_TURN
	if steering and hv.length() > 0.5:
		velocity.x = v.x * hv.length()            # avanza hacia donde se le dirige
		velocity.z = v.z * hv.length()

func _prepare_side_turn(spd: float) -> void:
	side_turn = 0.0
	side_travel = Vector3.ZERO
	if flick_timer <= 0.0:
		return
	var sec := TouchControls.sector_of(flick_buffer)
	if sec != 0 and sec != 4:
		return
	var hs := 1.0 if sec == 0 else -1.0
	# Dirección del mortal: hacia donde el jugador dirige al personaje con el joystick; sin
	# joystick, hacia donde va (o hacia donde mira si está parado).
	var v := horizontal_velocity()
	var wd := wish_dir()
	wd.y = 0.0
	if intent.move.length() > 0.2 and wd.length() > 0.01:
		v = wd
	elif spd < 1.0 or v.length() < 0.5:
		v = Vector3(facing.x, 0.0, facing.z)
	v = v.normalized()
	if pasada != Vector3.ZERO: v = _rumbo_pasada()
	side_travel = v
	side_axis = Vector3.UP.cross(v) * hs
	side_target = v.rotated(Vector3.UP, SIDE_ANG * hs)
	side_turn = 1.0

## MORTAL DE FRENTE CON UN MURO DELANTE: corriendo, planta un pie en la tapa y sale en mortal adelante (webster). A esprint todo mortal
## sobre un muro va de frente, también el que se pide de lado: a esa velocidad el cuerpo mira hacia donde corre. A media carrera, el lateral es lateral.
func _mortal_de_frente(spd: float) -> bool:
	if spd < 3.0 or not is_on_floor() or intent.move.length() < 0.2:
		return false
	var k := _flip_kind(spd)
	var lado := k == "side"
	if not k == "front" and not (lado and spd >= t.sprint_speed * A_TOPE):
		return false
	if not apoyo_lat.intenta(horizontal_velocity().normalized(), spd, "run", true):
		return false
	if lado:
		flick_buffer = Vector2(0, 1)
		if mad_axis in [0, 4]: mad_axis = 2
	jump_flip = "front"
	return true

## Modo gestos (dos joysticks): el joystick SALTO elige el mortal por ángulo y nunca añade giros.
func gesture_sticks() -> bool:
	return Settings.trick_controls == 5

func _apply_jump_flick(d: Vector2, allow_twist := true, ya_de_lado := false) -> void:
	var was_side := ya_de_lado or tricks.active and tricks.style in ["side", "double_side"]
	if gesture_sticks():
		tricks.apply_salto(d)
	else:
		tricks.apply_flick(d, allow_twist)
	# Todo mortal lateral que empieza en el aire pone el cuerpo de lado, venga del botón SIDE FLIP o
	# de la rueda (antes el botón se lo saltaba y giraba mirando al frente, como una hélice)
	if state == State.AIR and not was_side and tricks.active and tricks.style in ["side", "double_side"]:
		_begin_air_side(d)

## Hay un mortal pedido con este salto (gesto, botón de mortal, cork...) y ningún vault pedido:
## el obstáculo se salta con el mortal en vez de pasarlo con un vault.
func _flip_requested() -> bool:
	if vault_pref != "" or gainer_q > 0.0:
		return false
	if _flip_kind(speed()) == "jump":
		return false
	# Pegado al obstáculo el gesto elige la variante del vault (Reverse, Double Kong, Kash...);
	# desde más lejos es un mortal que pasa por encima
	var hv := horizontal_velocity()
	var dir := hv.normalized() if hv.length() > 0.3 else ObstacleSensor.flat(facing).normalized()
	var info := sensor.probe_vault(global_position, dir, hv.length(), t.vault_max_height, t.vault_min_height)
	if info.is_empty():
		return true
	# Botón de mortal: el mortal manda sobre el parkour siempre que el salto dé para pasar por encima o caer arriba (antes, con cualquier
	# caja delante, el botón de mortal hacía un pasavallas)
	if gesture_sticks() and mad_stage == 1 and mad_axis != 99 and _mortal_alcanza(info):
		return true
	# Valla o barandilla fina: el botón de mortal la pasa con el mortal (o cae encima sin joystick)
	return flick_buffer != Vector2.ZERO and float(info.get("depth", 1.0)) < 0.25 and not bool(info.get("mount", false))

## El salto más alto del atleta llega a pasar ese obstáculo con el cuerpo recogido.
const MORTAL_HOLGURA := 0.3
func _mortal_alcanza(info: Dictionary) -> bool:
	var h: float = float(info.get("top_y", global_position.y)) - global_position.y
	var vm := t.max_jump_velocity()
	return vm * vm / (2.0 * _air_gravity_base()) >= h + MORTAL_HOLGURA

## Qué mortal sale con este salto (zona/botón pulsado) para elegir su despegue.
func _flip_kind(spd: float) -> String:
	if cork_buffer > 0.0:
		return "chutada" if chutada_q else "cork"
	if mad_stage == 1 and mad_axis != 99:
		match mad_axis:
			2: return "front"
			-2: return "back"
			0, 4: return "side"
	if flick_timer <= 0.0:
		return "jump"
	var dbl := double_buffer > 0.0 or intent.double_flip
	if gesture_sticks():
		match TouchControls.sector_of(flick_buffer):
			2: return "front"
			1: return "front"
			3: return "aerial"
			0, 4: return "side"
			-2: return "back"
			-1, -3: return "gainer"
		return "jump"
	match TouchControls.sector_of(flick_buffer):
		-2, -1, -3: return "double_back" if dbl else "back"
		2, 1: return "double_front" if dbl else "front"
		0, 4: return "double_side" if dbl else "side"
		3: return "aerial"
	return "jump"

func _takeoff(kind: String) -> void:
	giro_guardado = 0.0
	jump_load = 0.0
	a_dos_pies = punteo_v > 0.0
	punteo_v = maxf(punteo_v, batida_v)
	batida_v = 0.0
	carrera_mortal = maxf(punteo_v, speed())
	if punteo_v > 0.0:                    # el salto se calcula con la carrera que traía
		var pd := horizontal_velocity().normalized() * punteo_v
		velocity.x = pd.x; velocity.z = pd.z
		punteo_v = 0.0
	sale_uno = false
	de_enlace = enlaza
	enlaza = false
	batida_hs = speed()
	var de_prec := carga_prec            # decidido al pulsar SALTO: vale aunque se suelte el joystick durante la flexión
	carga_prec = false
	takeoff_style = jump_flip if jump_flip != "jump" else _flip_kind(speed())
	jump_flip = "jump"
	var de_lado := side_turn > 0.0
	if de_lado:
		facing = side_target          # despega ya de lado
		side_turn = 0.0
	# Destino del salto (para el enlace): mortal atrás/adelante/lateral, butterfly, giro o salto
	var target := "jump"
	if flick_timer > 0.0:
		target = ChainSystem.jump_target(TouchControls.sector_of(flick_buffer), speed())
	elif intent.rot.length() > 0.55 and not intent.stick_twist:
		target = ChainSystem.jump_target(TouchControls.sector_of(intent.rot), speed())
	elif kick_timer > 0.0:
		target = "kick"
	var lp := _link_for(target)
	# SALTO solo con el joystick hacia delante: parado = salto de precisión; en carrera = salto de
	# longitud. Los dos buscan un borde al que llegar (muro, bordillo, otra plataforma) y caen en él
	var plain := target == "jump" and lp.is_empty() and flick_timer <= 0.0 and kick_timer <= 0.0 \
		and cork_buffer <= 0.0 and mad_stage == 0 and butterfly_buffer <= 0.0 and pending_twists.is_empty() \
		and takeoff_style in ["", "jump", "run", "stand"] and not super_jump_q
	var fwd := de_prec or intent.move.length() > 0.2 and wish_dir().normalized().dot(facing) > 0.5   # (dirección, no fuerza: un toque suave también vale)
	if plain and fwd and kind in ["run", "stand"]:
		# "stand"/"run" se decide al pulsar SALTO (durante la flexión el atleta aún acelera)
		if kind == "stand":
			_precision_jump()
			if salto_pies == 1:
				air_kind = "long"                  # toque: batida con una pierna
			return
		# En carrera = salto de longitud (el Dive Kong va en el joystick GIRO: diagonal arriba; con
		# el gesto de precisión, salto normal clavando la recepción)
		if speed() >= t.run_speed * 0.8 and precision_t <= 0.0 and dive_q <= 0.0 and not _jump_needs_speed():
			_long_jump()
			if salto_pies == 2 and air_kind == "long":
				air_kind = "precision"             # mantenido: despega y vuela a pies juntos
			return
	dk_pedido = dive_q > 0.0
	dive_q = 0.0
	var estilo := takeoff_style
	var hs0 := batida_hs
	if estilo in MORTALES:
		var lat := estilo in ["side", "double_side"] and side_travel != Vector3.ZERO
		_fija_pasada(side_travel if lat else (-facing if estilo in ["back", "double_back"] and not one_foot_q else facing), lat)
	_do_jump(kind, lp)
	if estilo in MORTALES: vuelo_suelo = {"estilo": "gainer" if estilo == "back" and flick_timer > 0.0 and TouchControls.sector_of(flick_buffer) in [-1, -3] else estilo, "hs": hs0, "sigue": pasada_sigue}      # en diagonal es un cork: a un pie
	if target == "jump" and not lp.is_empty():
		# Rebote limpio sin acrobacia (punch): "Round-off Rebound", "Back Handspring Rebound"...
		_emit_move(String(lp.name) + " Rebound", 1.0, {"difficulty": 0.4 + 0.3 * float(lp.timing), "chain": true})
	if butterfly_buffer > 0.0:
		# Botón MARIPOSA: el barrido de piernas da la rotación horizontal aunque no haya carrera
		tricks.takeoff_speed = maxf(tricks.takeoff_speed, 4.5)
		tricks.travel_speed = maxf(tricks.travel_speed, 4.5)
		butterfly_buffer = 0.0
	# Gesto hecho justo antes de saltar (o durante la flexión): el mortal arranca en el despegue.
	if flick_timer > 0.0:
		_apply_jump_flick(flick_buffer, true, de_lado)
	elif intent.rot.length() > 0.55 and not intent.stick_twist:
		# Joystick derecho ya inclinado al pulsar SALTO: el mortal sale en el despegue
		tricks.apply_flick(TouchControls.sector_dir(TouchControls.sector_of(intent.rot)))
	if kick_timer > 0.0:
		tricks.apply_kick(_kick_dir())
	if double_buffer > 0.0 and flick_timer > 0.0:
		tricks.apply_flick(flick_buffer, false)       # botón DOBLE: otra vuelta pedida desde el despegue
		double_buffer = 0.0
	if cork_buffer > 0.0:
		if chutada_q:
			_make_chutada()
			tricks.giro_entrada = 0.0 if sale_uno else 1.0        # la diagonal ya se ha hecho en el paso
			if con_salto:
				_aim_flip_at_edge()
		else:
			_make_cork()
		cork_buffer = 0.0
	if pre_twist > 0.0 and intent.stick_twist:
		# GIRO ya inclinado en la flexión: el tirabuzón arranca en el despegue con su velocidad
		tricks.twist_input(pre_twist_dir, 0.0, t, true)
		if not (tricks.layout_twist and tricks.style in TrickSystem.REPARTO):
			tricks.rate.twist = signf(pre_twist_dir) * Settings.twist_max_speed * Settings.twist_sensitivity * clampf(absf(pre_twist_dir), 0.4, 1.0)
			tricks.total.twist += tricks.rate.twist * pre_twist
		# (en un mortal las vueltas se reparten en el vuelo: sumarlo aquí hacía saltar el cuerpo un tercio de vuelta de golpe)
	pre_twist = 0.0
	if mad_stage == 1 and tricks.active:
		mad_stage = 2                              # botón de mortal: sale agrupado y girando
		for i in mad_pre_extra:
			tricks.request_flip(true)              # pulsado varias veces antes de despegar: doble...
		if mad_pre_extra > 0 and _desde_rondada and _skill("double_twist"):
			# DOBLE ASEGURADO: dominado el doble, dos toques durante la rondada dan la altura justa para las dos vueltas
			# y el mortal se cierra solo; al jugador le queda decidir el tirabuzón
			tricks.seguro = true
			velocity.y = maxf(velocity.y, t.gravity * DOBLE_SEGURO_T * 0.5)
	mad_pre_extra = 0
	_desde_rondada = false
	if not queued_flip_btn.is_empty() and tricks.active and state == State.AIR:
		_air_flip_button(String(queued_flip_btn[0]), int(queued_flip_btn[1]))
	queued_flip_btn = []
	if extra_twist_t > 0.0 and tricks.active:
		tricks.add_twist_halves(extra_twist_halves, extra_twist_dir)      # aerial twist
	extra_twist_t = 0.0
	for ev in pending_twists:
		tricks.add_twist_turn(ev, time_to_ground(), t)                   # círculos dibujados antes de despegar
	pending_twists.clear()
	flick_timer = 0.0
	kick_timer = 0.0
	flip_over_hs = 0.0
	if flip_over_q:
		flip_over_q = false
		# con o sin SALTO: con un obstáculo delante el mortal lleva la altura para pasarlo (solo con el botón se estrellaba contra la cara)
		_flip_over_obstacle()

## Mortal pedido delante de un obstáculo (sin vault): el despegue lleva la altura y el avance justos
## para pasar por encima (como un atleta que salta el muro con el mortal), sin pasar del salto máximo.
func _flip_over_obstacle() -> void:
	var hv := horizontal_velocity()
	var dir := hv.normalized() if hv.length() > 0.5 else ObstacleSensor.flat(facing).normalized()
	if flip_over_dir != Vector3.ZERO:
		dir = flip_over_dir
		flip_over_dir = Vector3.ZERO
	var info := sensor.probe_vault(global_position, dir, 12.0, t.vault_max_height, t.vault_min_height)   # mira ~2,6 m
	if info.is_empty():
		return
	var g := _air_gravity_base()
	if info.mount:
		# Obstáculo para subirse (caja grande, muro ancho): el mortal cae de pie arriba, no contra la cara
		var hm: float = float(info.top_y) - global_position.y
		var vym := minf(sqrt(2.0 * g * (hm + 0.5)), t.max_jump_velocity())
		var dm := vym * vym - 2.0 * g * hm
		if dm <= 0.0:
			return
		velocity.y = maxf(velocity.y, vym)
		var tm := (vym + sqrt(dm)) / g                     # momento en que baja a la altura de arriba
		var vm := clampf((float(info.dist) + 0.75) / maxf(tm, 0.1), minf(hv.dot(dir), FLIP_HS), t.sprint_speed)
		velocity.x = dir.x * vm
		velocity.z = dir.z * vm
		tricks.travel_speed = maxf(tricks.travel_speed, vm)
		flip_over_hs = vm
		return
	if tricks.style == "side" and con_salto:           # el empuje de mano en la tapa es del mortal lanzado con SALTO; solo con el botón, pasa limpio por encima
		var ve: float = empuje.prepara(info, dir, carrera_mortal, g)
		if ve > 0.0:
			tricks.travel_speed = maxf(tricks.travel_speed, ve)
			flip_over_hs = ve
			return
	var h: float = float(info.top_y) - global_position.y
	var vy := minf(sqrt(2.0 * g * (h + 0.45)), t.max_jump_velocity())
	velocity.y = maxf(velocity.y, vy)
	var disc := vy * vy - 2.0 * g * h
	if disc <= 0.0:
		return
	var t_cross := (vy + sqrt(disc)) / g                  # momento en que vuelve a la altura del muro
	var need := (float(info.dist) + float(info.depth) + 0.45) / maxf(t_cross, 0.1)
	var vh := clampf(need, minf(hv.dot(dir), FLIP_HS), t.sprint_speed)   # el justo: no sale lanzado
	velocity.x = dir.x * vh
	velocity.z = dir.z * vh
	tricks.travel_speed = maxf(tricks.travel_speed, vh)
	flip_over_hs = vh

## Cuánto empuja el jugador la rotación (0..1), o -1 si tira en contra para abrirse y frenar.
## AGRUPAR (o el dedo en SALTO) = agrupado total; el joystick derecho es analógico:
## inclinarlo hacia el sentido del giro agrupa poco a poco, soltarlo abre, en contra frena.
func trick_push() -> float:
	var p := 1.0 if intent.tuck else 0.0
	if gesture_sticks() and tricks.active and absf(intent.twist) >= TrickSystem.TWIST_MODE_AT and not twist_lock:
		# Modo TIRABUZÓN (GIRO deslizado a fondo; inclinarlo poco gira sin cambiar el mortal): el cuerpo se estira (como en la realidad: estirado gana
		# giro sobre el eje largo y el mortal va más lento). Queda abierto hasta que vuelvas a
		# pulsar un botón de mortal, que lo agrupa otra vez.
		if tricks.clava_al_soltar:
			return 0.0                     # ya se ha pedido otro mortal con GIRO inclinado: no se le quita
		if mad_stage == 2:
			mad_stage = 3
			tricks.stop_at_current()       # modo tirabuzón: un mortal (el que lleva) con muchos giros
		mad_twisted = true
		return -0.25
	if mad_stage == 2:
		return 1.0                # botón: agrupado y girando hasta la 3.ª pulsación
	if mad_stage == 3:
		return -0.6               # botón: abierto, frena y prepara el aterrizaje
	if gesture_sticks() and mad_stage == 0 and tricks.active and tricks.style in ["back", "front"] \
			and not tricks.twist_shape() and (int(tricks.dir.get("pitch", 0)) != 0):
		# Mortal de SALTO + gesto (sin botón de mortal): va agrupado igual que con el botón (antes
		# quedaba abierto y el backflip no se encogía nunca)
		return 1.0
	if intent.stick_twist:
		return p                  # rueda de SALTO mantenida = agrupado; el joystick derecho es el GIRO
	var r := intent.rot
	if not tricks.active or r.length() < 0.25:
		return p
	var along := 0.0
	match tricks.primary_axis():
		"pitch": along = -r.y * tricks.dir.pitch
		"roll": along = r.x * tricks.dir.roll
		"spin": along = r.length()
		"twist": along = absf(r.x)
	if along > 0.3:
		p = maxf(p, clampf((along - 0.3) / 0.55, 0.0, 1.0))
	elif along < -0.45 and p < 0.5:
		p = -1.0
	return p

## Sentido del giro: hacia donde empuja el joystick (por defecto, a la izquierda).
func _kick_dir() -> int:
	return _lado(-1 if intent.move.x > 0.3 else 1)

## Ningún salto sube más de max_jump_height (2 m con gravedad real): impulsos de carga, mortal,
## enlaces, rebotes, paredes o boyas se suman, pero la subida se limita.
func _cap_jump() -> void:
	var vmax := t.max_jump_velocity()
	if tramp_air:
		vmax = TRAMP_MAX_VY
	elif buoy_air:
		vmax = BUOY_MAX_VY                        # boya de la playa y suelta de barra: algo más de vuelo
	vmax = maxf(vmax, launch_vmax)
	if velocity.y > vmax:
		velocity.y = vmax

const RUN_JUMP_MAX_HS := 6.0            # al saltar corriendo se frena en la batida: ~4,5 m de salto a sprint
func _do_jump(kind: String, link := {}) -> void:
	# SALTO EN PLENO CAMBIO DE SENTIDO: el cuerpo ya está girando hacia el rumbo nuevo y casi parado. Antes salía con el
	# salto de carrera puesto mirando hacia donde venía y resbalando hacia atrás (una pierna colgando y los brazos tiesos).
	# Ahora salta hacia donde apunta el joystick, con el salto que corresponde a la velocidad que de verdad lleva.
	if kind in ["run", "stand"] and takeoff_style in ["", "jump"] and kick_timer <= 0.0 and cork_buffer <= 0.0 \
			and mad_stage == 0 and flick_timer <= 0.0 and butterfly_buffer <= 0.0 and pending_twists.is_empty() and jump_target == Vector3.INF:
		var quiere := wish_dir()
		var va := horizontal_velocity()
		var rumbo := ObstacleSensor.flat(pivote.d1) if pivote.activo else quiere
		if rumbo.length() > 0.35 and (pivote.activo or va.length() > 1.0 and quiere.normalized().dot(va.normalized()) < 0.15):
			rumbo = rumbo.normalized()
			var sale := maxf(va.dot(rumbo), lerpf(2.2, 3.4, clampf(pivote.t / maxf(pivote.dur, 0.05), 0.0, 1.0)) if pivote.activo else 2.4)
			velocity.x = rumbo.x * sale
			velocity.z = rumbo.z * sale
			facing = rumbo
			kind = "run" if sale > 3.0 else "stand"
			pivote.suelta()
	var spd := speed()
	velocity.y = t.jump_velocity + spd * t.jump_speed_bonus
	if kind == "stand" and takeoff_style in ["", "jump"]:
		velocity.y = maxf(velocity.y, t.stand_jump_velocity)
	if kind == "run" and spd > RUN_JUMP_MAX_HS:
		var hk := RUN_JUMP_MAX_HS / spd
		velocity.x *= hk
		velocity.z *= hk
	if flow_boost > 0.0:
		velocity.x *= 1.0 + 0.04 * flow_boost     # en flow el salto llega un poco más lejos
		velocity.z *= 1.0 + 0.04 * flow_boost
	_aplica_ritmo(float(link.get("rebound_vy", 0.0)))
	# Enlace: el rebote de la recepción anterior (rondada, flic-flac...) se suma al impulso de
	# piernas. No es un multiplicador: sale de la velocidad de recepción y de la técnica.
	velocity.y += float(link.get("rebound_vy", 0.0))
	if mad_charge > 0.0:
		velocity.y += mad_charge / MAD_CHARGE_MAX * 0.5   # botón mantenido en la carga: algo más alto
	if kick_timer > 0.0 and not TAKEOFF.has(takeoff_style):
		velocity.y += FLIP_ARM_VY                    # patada giratoria: brazos lanzados hacia el giro
		mad_charge = 0.0
	if super_jump_q:
		velocity.y += SUPER_JUMP_VY                # SUPER SALTO: flexión profunda y extensión completa
		super_jump_q = false
	# Despegue propio del mortal: más alto para los dobles, hacia atrás/adelante según la técnica
	if TAKEOFF.has(takeoff_style):
		var tk: Dictionary = TAKEOFF[takeoff_style]
		velocity.y += float(tk.vy)
		if takeoff_style != "jump":
			velocity.y -= spd * t.jump_speed_bonus * 0.5      # un mortal corriendo no es un salto de altura: la carrera sube la mitad
		if takeoff_style != "jump":
			velocity.y += FLIP_ARM_VY + (AERIAL_VY if takeoff_style == "aerial" else 0.0)      # lanzamiento de brazos del mortal
			if absf(intent.twist) > TrickSystem.TWIST_DEAD: velocity.y += GIRO_VY + (0.16 if one_foot_q else 0.0)      # va a girar: extiende del todo para que le dé tiempo a abrirse
		if takeoff_style in ["back", "front", "side"] and (not con_salto or float(link.get("rebound_vy", 0.0)) > 0.0):
			# lo que sube de verdad una persona: ni la carrera ni la técnica lo pasan; solo suman el rebote, la carga y el giro
			# (con tirabuzón no se recorta: esa altura es la que le da tiempo a girar y abrirse)
			var rebote := float(link.get("rebound_vy", 0.0))
			var tope := MORTAL_VY + minf(rebote, REBOTE_SIMPLE) + mad_charge / MAD_CHARGE_MAX * 0.5 + (0.25 if con_salto else 0.0)
			var con_giro := maxf(GIRO_TOPE_VY, tope)
			rebote_guardado = maxf((velocity.y if con_salto else minf(velocity.y, MORTAL_VY + rebote)) - tope, 0.0)
			if absf(intent.twist) <= TrickSystem.TWIST_DEAD:
				giro_guardado = minf(maxf(velocity.y - tope, 0.0) + GIRO_VY, con_giro - tope)
				velocity.y = minf(velocity.y, tope)
			elif rebote > 0.0:
				velocity.y = minf(velocity.y, con_giro)
		elif takeoff_style in ["cork", "gainer", "aerial", "butterfly", "chutada"] and float(link.get("rebound_vy", 0.0)) > 0.0:
			rebote_guardado = maxf(velocity.y - GIRO_TOPE_VY, 0.0)
			velocity.y = minf(velocity.y, GIRO_TOPE_VY)
		var slow := 1.0 - clampf(spd / 5.0, 0.0, 1.0)
		# Mortal en el sitio: sin joystick el empuje de la técnica casi no desplaza (para caer donde
		# se despega o encima del mismo muro); con el joystick, desplaza. Gainer y aerial siempre avanzan.
		var aim := 1.0 if takeoff_style in ["gainer", "aerial", "butterfly"] else lerpf(0.3 if takeoff_style == "chutada" else _empuje_quieto(), 1.3 if takeoff_style == "chutada" else 1.0, clampf(intent.move.length() / 0.6, 0.0, 1.0))
		borde_hs = 0.0
		mortal_avanza = takeoff_style in ["chutada", "gainer", "aerial", "butterfly", "cork"]
		var fwd := float(tk.fwd)
		if not mortal_avanza and takeoff_style != "jump":
			# de parado, 40 cm: hacia atrás el de atrás y hacia delante los demás (encima de algo pequeño, casi nada)
			fwd = signf(fwd) * mortal_hs(velocity.y, 0.0)
			aim = 0.3 if _empuje_quieto() < 0.2 else 1.0
			slow = 1.0 if spd < 0.8 else 0.0
		var push_dir := facing
		if takeoff_style in ["side", "double_side"] and side_travel != Vector3.ZERO:
			push_dir = side_travel                   # de lado, pero avanzando hacia donde miraba
		if pasada != Vector3.ZERO and takeoff_style in MORTALES:
			push_dir = pasada
			fwd = absf(fwd)
			if not pasada_nace:      # de su velocidad solo sigue lo que va en el rumbo: nunca sale al revés
				var va := maxf(horizontal_velocity().dot(pasada), 0.0)
				velocity.x = pasada.x * va
				velocity.z = pasada.z * va
				if not mortal_avanza: slow = 1.0 if va < 0.8 else 0.0
		velocity.x += push_dir.x * fwd * slow * aim
		velocity.z += push_dir.z * fwd * slow * aim
		_edge_flip_assist(takeoff_style, spd)
	takeoff_style = ""
	side_travel = Vector3.ZERO
	_aim_at_buoy()
	var td := _tramp_under()
	var on_tramp := not td.is_empty() and absf(global_position.y - float(td.y)) < 0.2
	if on_tramp:
		# Desde de pie en la lona: la cama devuelve el impulso (también para los mortales)
		velocity.y = maxf(velocity.y + 0.9, TRAMP_START_VY)
		velocity.x *= 0.4
		velocity.z *= 0.4
	_enter_air(kind)
	if on_tramp:
		tramp_air = true
		buoy_air = true
		tramp_bounces += 1
	if not link.is_empty():
		_apply_link_to_air(link)
	move_and_slide()

## Parte del empuje del mortal que se usa sin joystick: con suelo libre delante y detrás avanza como en la realidad (nadie
## cae en la misma baldosa); encima de algo pequeño o junto a un borde casi no se desplaza, para volver a caer en él.
func _empuje_quieto() -> float:
	for s: float in [-1.0, 1.0]:
		var y := sensor.ground_below(global_position + facing * s * 1.0 + Vector3.UP * 0.6, 3.0)
		if absf(y - global_position.y) > 0.25:
			return 0.15
	return 0.3 if takeoff_style in ["back", "double_back"] else 0.75

## BORDE: andando (joystick a menos de la mitad, sin correr) el atleta se para con las puntas en el borde de una caída en vez
## de caerse; si sigue empujando el joystick hacia el vacío un momento, baja. Así es fácil
## colocarse en el borde de cualquier sitio para lanzarse con un mortal.
const EDGE_DROP := 1.1
const EDGE_PUSH := 0.6
var edge_push_t := 0.0
var at_edge := false
var escalera := Escalera.new(self)
var subida := Subida.new(self)
var apoyo_lat := ApoyoLateral.new(self)
var stair_runs: Array = []          # [inicio, fin, ancho] de cada escalera del mundo
var on_stairs := false

## Asistencia en escaleras: si se avanza a lo largo de una escalera (aunque el joystick vaya
## torcido hasta 55°), el atleta sube o baja recto por ella y se recoloca hacia el centro en vez
## de salirse por el lado. Empujando claramente hacia un lado (o saltando) se sale sin problema.
func _stair_assist(hv: Vector3, wish: Vector3) -> Vector3:
	on_stairs = false
	var spd := hv.length()
	if stair_runs.is_empty() or spd < 0.3:
		return hv
	var p := global_position
	for r in stair_runs:
		var w: float = r[2]
		if w > 3.2:
			continue
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var hd := Vector3(b.x - a.x, 0, b.z - a.z)
		var len := hd.length()
		if len < 0.5:
			continue
		var u := hd / len
		var rel := Vector3(p.x - a.x, 0, p.z - a.z)
		var s := rel.dot(u)
		if s < -0.2 or s > len + 0.1:
			continue
		var side := Vector3(u.z, 0, -u.x)
		var lat := rel.dot(side)
		if absf(lat) > w * 0.5 + 0.35:
			continue
		var y_on := a.y + (b.y - a.y) * clampf(s / len, 0.0, 1.0)
		if absf(p.y - y_on) > 0.7:
			continue
		on_stairs = true
		var dir := wish if wish.length() > 0.1 else hv / spd
		var along := dir.normalized().dot(u)
		if absf(along) < 0.57:                 # más de 55° de la escalera: quiere salir de lado
			return hv
		var safe := maxf(w * 0.5 - 0.35, 0.0)
		var back := 0.0
		if absf(lat) > safe:
			back = -signf(lat) * minf((absf(lat) - safe) * 6.0, 2.5)
		return u * signf(along) * spd + side * back
	return hv


func _edge_unsafe(dir: Vector3, spd: float) -> bool:
	var p := global_position + dir * (0.2 + spd * 0.06) + Vector3.UP * 0.6
	return sensor.ground_below(p, 4.0) < global_position.y - EDGE_DROP

func _edge_stop(hv: Vector3, dt: float) -> Vector3:
	at_edge = false
	var spd := hv.length()
	if spd < 0.05 or spd > t.walk_speed + 0.3 or not is_on_floor():
		edge_push_t = 0.0
		return hv
	if not _edge_unsafe(hv / spd, spd):
		edge_push_t = 0.0
		return hv
	edge_push_t += dt
	if edge_push_t > EDGE_PUSH:
		return hv                                  # sigue empujando hacia el vacío: baja
	at_edge = true
	# Se desliza a lo largo del borde (componente segura), nunca hacia la caída
	var out := Vector3.ZERO
	for c: Vector3 in [Vector3(hv.x, 0, 0), Vector3(0, 0, hv.z)]:
		if c.length() > 0.05 and not _edge_unsafe(c.normalized(), c.length()):
			out += c
	return out

## Mortal desde parado al borde de una caída (de espaldas al vacío con el mortal atrás, o de
## cara con el mortal adelante): el empuje lleva al atleta por encima del borde para caer abajo,
## en vez de volver a caer en el mismo borde.
func _edge_flip_assist(style: String, spd: float) -> void:
	if spd > 3.0:
		return
	var sgn := 0.0
	if style in ["back", "double_back"]:
		sgn = -1.0
	elif style in ["front", "double_front"]:
		sgn = 1.0
	if sgn == 0.0:
		return
	var dir := pasada if pasada_sigue and pasada != Vector3.ZERO else facing * sgn
	for d: float in ([0.25, 0.5, 0.75, 1.0, 1.3] if con_salto else [0.25, 0.5]):      # sin SALTO, solo si los 40 cm darían en el canto
		if sensor.ground_below(global_position + dir * d + Vector3.UP * 0.6, 4.0) < global_position.y - EDGE_DROP:
			var need := clampf((d + 0.34) * t.gravity / (2.0 * maxf(velocity.y, 2.5)), 0.9, 2.4)      # lo justo para librar el borde
			var along := Vector3(velocity.x, 0, velocity.z).dot(dir)
			if along < need:
				velocity.x += dir.x * (need - along)
				velocity.z += dir.z * (need - along)
			borde_hs = need
			return

const PRECISION_VY := 3.9               # salto parado: ~0,75 m, para subirse mejor a las cosas
const JUMP_DIST := 3.0                  # precisión y longitud: "10 pasos" (pies de punta a talón)
const PRECISION_FLAT := 2.3             # sin borde delante: distancia de un salto de precisión
const FLIP_HS := 3.8                    # velocidad horizontal máxima de un mortal lanzado a sprint completo (busca distancia)
var flip_air_cap := INF                  # velocidad horizontal máxima del mortal en curso (el joystick dirige, no alarga)
const FLIP_HS_NEAR := 2.0               # tope de los mortales que ya avanzan de por sí (chutada, gainer, aerial)
const WALL_FLIP_HS := 1.3               # mortal desde un muro: cae a ≤1,8 m de la pared

## Mortal corriendo desde un muro hacia otro al otro lado de un hueco: si con el mortal corto
## caería en el hueco, sale con la velocidad justa para clavar los pies encima del muro de enfrente
## (lanzarse lejos a propósito). Devuelve -1 si no hay tal muro.
func _flip_gap_hs(cap: float) -> float:
	var hv := horizontal_velocity()
	if hv.length() < 1.5:
		return -1.0
	var dir := ObstacleSensor.flat(hv).normalized()
	var y0 := takeoff_y
	var gap := false
	var d := 0.5                                   # (más cerca el rayo daría con el propio cuerpo)
	while d <= 4.6:
		var q := global_position + dir * d
		var h := sensor.ray(Vector3(q.x, y0 + 0.5, q.z), Vector3(q.x, y0 - 0.6, q.z))
		var solid := not h.is_empty() and (h.normal as Vector3).y > 0.7
		if not gap:
			gap = not solid
			if not gap and d > 2.0:
				return -1.0                        # el borde aún queda lejos: mortal corto normal
		elif solid:
			var top_y := float(h.position.y)
			var g := _air_gravity_base()
			var vy := velocity.y
			var disc := vy * vy - 2.0 * g * (top_y - global_position.y)
			if disc <= 0.0:
				return -1.0
			var tt := (vy + sqrt(disc)) / g
			var hs := (d + 0.3) / maxf(tt, 0.1)
			return hs if hs > cap and hs <= 4.8 else -1.0
		d += 0.1
	return -1.0

## AVANCE DE UN MORTAL. En llano: 40 cm de parado y 1,70 m corriendo (andando, entre medias). De ahí sale la velocidad con la
## que despega = avance / tiempo que tarda en volver a la altura de los pies (2·vy/g, con g = 9,81 m/s²). En el aire nada
## frena ni empuja: conserva esa velocidad, y desde más altura cae más lejos porque vuela más tiempo.
const MORTAL_QUIETO := 0.4
const MORTAL_CORRE := 1.7
func flip_hs_cap() -> float:
	var vy := velocity.y + _air_gravity_base() * tricks.air_time
	return mortal_hs(vy, batida_hs, mortal_avanza)
func mortal_hs(vy: float, pisada: float, avanza := false) -> float:
	var k := clampf((pisada - 0.8) / (t.run_speed * 0.75 - 0.8), 0.0, 1.0)
	var hs := lerpf(MORTAL_QUIETO, MORTAL_CORRE, k) / maxf(2.0 * vy / t.gravity, 0.45)
	hs = maxf(hs, borde_hs)
	return maxf(hs, FLIP_HS_NEAR) if avanza else hs
## Un mortal solo se lanza hacia un obstáculo (caer encima, pasarlo, cruzar un hueco) si se pulsa SALTO: antes, a la vez o manteniéndolo.
## Con el botón de mortal a secas avanza lo suyo (40 cm parado, 1,70 m corriendo).
var con_salto := false
var borde_hs := 0.0                      # al filo de una caída: lo justo para librar el canto
var mortal_avanza := false              # chutada, gainer, aerial, mariposa: su técnica ya lleva avance propio
## PUNTEO: último paso bajo y dos pies a la vez antes de un mortal en carrera
const PUNTEO_SALE := 2.6
var punteo_sale := PUNTEO_SALE          # a esprint contra un muro (sideflip con empuje) la batida casi no frena
const PUNTEO := ["back", "double_back", "front", "double_front", "side", "double_side"]
var a_dos_pies := false                 # el último despegue fue punteando con los dos pies
var punteo_v := 0.0                     # velocidad que traía (0 = no hay punteo)
## BATIDA a un pie (salto en carrera, gainer, aerial, mariposa, chutada): igual, la carrera se gasta en el último apoyo
const BATIDA_FRENA := ["jump", "gainer", "aerial", "butterfly", "chutada"]
var batida_v := 0.0                     # velocidad que traía (0 = no frena)
var batida_sale := 0.0
const SALE_MORTAL := 13.0               # m/s²: tras un mortal la carrera vuelve en varias zancadas, no de un tirón
var batida_falta := 0.0                 # m que no ha avanzado por frenar: el salto en carrera los recupera en el vuelo y llega igual de lejos
func punteo_u() -> float:
	return clampf(1.0 - jump_load / maxf(jump_load_total, 0.01), 0.0, 1.0)
var batida_hs := 0.0                    # velocidad con la que se pisó el despegue
var de_enlace := false                  # el vuelo en curso sale de la recepción de otro mortal
const PRECISION_MAX_HS := 6.0
const PRECISION_REACH := 3.7            # hasta dónde busca un borde donde caer (los recorridos tienen huecos de 3 m)
var jump_target := Vector3.INF          # borde donde caer (salto de precisión / longitud)
var jump_hs := 0.0                      # velocidad horizontal del salto de precisión / longitud
var dk_pedido := false                  # este salto lleva el Dive Kong pedido: al llegar con las manos, kong
var dive_q := 0.0                       # Dive Kong pedido con el joystick GIRO (diagonal arriba)
var giro_qs: Array = []                 # rondada / flic-flac / rueda dibujadas en el aire: salen en orden al tocar el suelo
var giro_q_t := 0.0
var giro_q_serial := -1                  # habilidad que lanzó la cola (la siguiente va en su enlace)
const GIRO_Q_MAX := 3
const GESTURE_VAULT_SPEED := 4.6        # vault pedido con gesto sin carrera: impulso de un par de pasos
## Duración mínima de cada vault (s): ritmo real de cada técnica, se aprecia el movimiento
const VAULT_MIN_DUR := {"Speed Vault": 0.6, "Step Vault": 0.65, "Lazy Vault": 0.65, "Dash Vault": 0.72,
	"Kong Vault": 0.75, "Double Kong": 1.0, "Kash Vault": 0.82, "Thief Vault": 0.68, "Reverse Vault": 0.82,
	"Turn Vault": 0.8, "Kong Up": 0.8, "Step Up": 0.6, "Climb Up": 0.8, "Dive Kong": 0.72}

## Velocidad horizontal para caer a `dist` y `dy` metros con velocidad vertical vy (la sube si no
## alcanza esa altura). Devuelve [vy, horizontal].
## Desnivel (negativo = más abajo) del suelo a `dist` metros delante. 0 si no hay suelo o está más alto.
func _drop_dy(dir: Vector3, dist: float) -> float:
	var gy := _ground_y_at(global_position + dir * dist + Vector3.UP * 0.5)
	if gy == -INF:
		return 0.0
	return clampf(gy - global_position.y, -6.0, 0.0)

func _ballistic(dist: float, dy: float, vy: float, g_override := 0.0) -> Array:
	var g := g_override if g_override > 0.0 else t.gravity
	if vy * vy - 2.0 * g * dy < 1.0:
		vy = sqrt(maxf(2.0 * g * dy, 0.0) + 4.0)        # llega con un poco de margen por encima
	var tt := (vy + sqrt(maxf(vy * vy - 2.0 * g * dy, 0.0))) / g
	return [vy, dist / maxf(tt, 0.05)]

## Salto de precisión (parado + SALTO + joystick adelante): pies juntos, brazos al frente y
## recepción clavada. Si delante hay un borde al alcance, el salto va justo a ese borde.
## Flexión del salto de precisión parado: brazos atrás, a fondo y barrido (en el vídeo de referencia dura 0,9 s; aquí se
## comprime para que el salto responda). Con la carrera empezada se acorta.
const CARGA_PRECISION := 0.34
var carga_prec := false
var salto_pies := 0                      # cómo se pidió el último SALTO: toque (1), mantenido (2) o sin decir (0)
var batida_uno := false                  # salto en carrera: batida a un pie

## ¿SALTO va a ser un salto de precisión? (joystick delante, sin truco pedido y sin una pared pegada delante)
func _va_de_precision() -> bool:
	# A medio darse la vuelta (acaba de empujar el joystick hacia atrás) también: termina el giro en la flexión
	var v0 := horizontal_velocity().length()
	var girando := v0 > 0.02 and v0 < 1.6 and intent.move.length() > 0.7
	if intent.move.length() <= 0.2 or (wish_dir().normalized().dot(facing) <= 0.5 and not girando) or flick_timer > 0.0 or kick_timer > 0.0 \
			or cork_buffer > 0.0 or butterfly_buffer > 0.0 or mad_stage != 0 or not pending_twists.is_empty() or super_jump_q \
			or (intent.rot.length() > 0.55 and not intent.stick_twist) or not hop_q.is_empty():
		return false
	var dir := ObstacleSensor.flat(wish_dir() if girando else facing).normalized()
	for h in [0.5, 1.2]:
		var fr: Vector3 = global_position + Vector3.UP * float(h)
		if not sensor.ray(fr, fr + dir * (PRECISION_FLAT + 0.5)).is_empty():
			var b := _borde_prec(dir)
			return not b.is_empty() and not b.has("blocked")
	return true

## Dónde cae el salto de precisión. Si lo primero que hay queda muy por debajo (un cascote entre dos pilares) pero algo más
## allá hay un apoyo a su altura y al alcance, va a ese: es al que está mirando.
func _borde_prec(dir: Vector3) -> Dictionary:
	var e := sensor.find_landing_edge(global_position, dir, 0.7, PRECISION_REACH, 1.25, 2.6)
	if not e.is_empty() and not e.has("blocked") and float(e.dy) < -0.7:
		var f := sensor.find_landing_edge(global_position, dir, 0.7, PRECISION_REACH, 1.25, 0.6)
		if not f.is_empty() and not f.has("blocked"):
			return f
	return e

const SALTO_A_MURO := 3.6                  # m/s: salto de parado hacia un muro
## Si el salto cae a menos de un pie del canto de un escalón (8-60 cm), el punto de dentro donde caben los dos pies.
func _tras_canto(dir: Vector3, dist: float) -> Vector3:
	var g0 := global_position.y
	var d := maxf(dist - 0.35, 0.3)
	while d <= dist + 0.35:
		var q := global_position + dir * d
		var y := _ground_y_at(q + Vector3.UP * 0.6)
		if y - g0 > 0.08 and y - g0 < 0.6:
			var fin := q + dir * 0.3
			return Vector3(fin.x, y, fin.z) if absf(_ground_y_at(fin + Vector3.UP * 0.6) - y) < 0.06 else Vector3.INF
		d += 0.05
	return Vector3.INF

func _precision_jump() -> void:
	var dir := ObstacleSensor.flat(facing).normalized()
	var edge := _buoy_target(dir, 0.6, 6.0)
	if edge.is_empty():
		edge = _borde_prec(dir)
	if edge.has("blocked"):
		edge = {}
	if edge.is_empty():
		# Delante hay un muro donde no se puede caer (demasiado alto): salto normal, para poder
		# agarrarse al borde o trepar, en vez de estamparse contra él
		for h in [0.5, 1.2]:
			var fr: Vector3 = global_position + Vector3.UP * float(h)
			var da := sensor.ray(fr, fr + dir * (PRECISION_FLAT + 0.5))
			if not da.is_empty():
				_do_jump("stand")
				# sale hacia el muro, no en vertical: llega a él en lo alto del salto
				var hs_m := clampf((ObstacleSensor.flat((da.position as Vector3) - global_position).length() - 0.4) / 0.45, 0.0, SALTO_A_MURO)
				if speed() < hs_m:
					velocity.x = dir.x * hs_m; velocity.z = dir.z * hs_m
				jump_hs = maxf(speed(), hs_m)          # el vuelo conserva lo que sale: con el dato viejo se frenaba y no llegaba
				return
	var dist := PRECISION_FLAT
	var dy := 0.0
	jump_target = Vector3.INF
	if not edge.is_empty():
		var tp: Vector3 = edge.pos
		dist = ObstacleSensor.flat(tp - global_position).length()
		if edge.get("buoy", false):
			dir = ObstacleSensor.flat(tp - global_position).normalized()   # corrige hacia la boya
		dy = float(edge.dy)
		jump_target = tp
	else:
		var c := _tras_canto(dir, dist)
		if c != Vector3.INF:                      # iba a caer justo en el canto de un bordillo: un palmo más y pisa encima
			dist = ObstacleSensor.flat(c - global_position).length()
			dy = c.y - global_position.y
			jump_target = c
	var b := _ballistic(dist, dy, PRECISION_VY)
	if edge.is_empty() and _drop_dy(dir, 1.0) < -0.6:
		b = [2.7, 2.0]                            # se deja caer desde lo alto de algo: un saltito, no una longitud
	var hs := minf(float(b[1]), PRECISION_MAX_HS)
	velocity = dir * hs + Vector3.UP * float(b[0])
	jump_hs = hs
	_enter_air("precision")
	precision_t = 2.0
	move_and_slide()

## Salto (normal o con mortal) en dirección a una boya: el juego entiende que quieres caer
## encima y ajusta la trayectoria (dirección y fuerza) para llegar justo a su parte de arriba.
func _aim_at_buoy() -> void:
	if buoys.is_empty() or not con_salto:
		return
	var hv := horizontal_velocity()
	var dir := hv.normalized() if hv.length() > 0.6 else ObstacleSensor.flat(facing).normalized()
	var wish := wish_dir()
	if hv.length() <= 0.6 and wish.length() > 0.3:
		dir = wish.normalized()
	for bd in buoys:
		var c: Vector3 = bd.pos
		var r: float = bd.get("r", 1.0)
		var v := Vector3(c.x - global_position.x, 0.0, c.z - global_position.z)
		var along := v.dot(dir)
		var side := (v - dir * along).length()
		if along < 1.0 or along > 9.5 or side > r + 1.0 or v.normalized().dot(dir) < 0.55:
			continue
		var top := Vector3(c.x, c.y + r, c.z)
		# Con mortal el atleta flota algo más (gravedad de acrobacia): la trayectoria lo tiene en cuenta
		var flip := flick_timer > 0.0 or cork_buffer > 0.0 or mad_stage > 0 or kick_timer > 0.0 or intent.rot.length() > 0.55
		var g := t.gravity * (t.trick_gravity_mult if flip else 1.0)
		var b := _ballistic(v.length(), top.y - global_position.y, maxf(velocity.y, 6.0), g)
		var hs := clampf(float(b[1]), 0.3, 11.0)
		var to := v.normalized()
		velocity = Vector3(to.x * hs, float(b[0]), to.z * hs)
		facing = to
		jump_target = top
		jump_hs = hs
		buoy_aimed = true
		return

## Boya delante en la dirección del salto (con margen lateral generoso): {"pos": su parte de
## arriba, "dy"} para que el salto de precisión o de longitud caiga encima. {} si no hay.
func _buoy_target(dir: Vector3, dmin: float, dmax: float) -> Dictionary:
	var best := {}
	var best_d := INF
	for bd in buoys:
		var c: Vector3 = bd.pos
		var r: float = bd.get("r", 1.0)
		var v := Vector3(c.x - global_position.x, 0.0, c.z - global_position.z)
		var along := v.dot(dir)
		var side := (v - dir * along).length()
		if along < dmin or along > dmax or side > r + 0.8 or along >= best_d:
			continue
		var tp := Vector3(c.x, c.y + r, c.z)
		best = {"pos": tp, "dy": tp.y - global_position.y, "buoy": true}
		best_d = along
	return best

## Salto de longitud (en carrera + SALTO + joystick adelante): despega a un pie, pedalea en el
## aire y cae con los dos pies. Si hay un borde al alcance de la trayectoria, ajusta para caer en él.
## Salto en carrera que debe conservar la velocidad (no es una longitudinal de 3 m): hay una pared
## al lado (wall run) o un obstáculo / pared delante (kong, dive kong, subir) al alcance del salto.
func _jump_needs_speed() -> bool:
	var dir := ObstacleSensor.flat(horizontal_velocity()).normalized()
	if dir == Vector3.ZERO:
		return false
	for k in [0.0, 1.5, 3.0]:                  # al lado ahora o en los próximos metros (wall run)
		for side in [1.0, -1.0]:
			if not sensor.probe_side_wall(global_position + dir * float(k), dir, side, 1.4).is_empty():
				return true
	for h in [0.5, 1.2]:
		var from: Vector3 = global_position + Vector3.UP * float(h)
		if not sensor.ray(from, from + dir * 4.5).is_empty():
			return true
	return false

const BATIDA_HS := 0.78
func _long_jump() -> void:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 0.5 else ObstacleSensor.flat(facing).normalized()
	var vy := t.jump_velocity * 0.98 + spd * t.jump_speed_bonus
	# Salto de longitud real: arco bajo y rápido. En la batida se frena (las piernas convierten parte
	# de la carrera en altura): a sprint ~4,3 m con ~0,7 m de subida, como un traceur (antes 5,4 m).
	var hs := clampf(spd * BATIDA_HS, 3.5, 6.0)
	hs += batida_falta * t.gravity / (2.0 * vy)
	batida_falta = 0.0
	var natural := hs * 2.0 * vy / t.gravity
	jump_target = Vector3.INF
	var edge := _buoy_target(dir, 1.0, 9.5)
	var on_buoy := not edge.is_empty()
	if not on_buoy:
		edge = sensor.find_landing_edge(global_position, dir, natural * 0.5, natural * 1.15, 1.25, 3.5)
	if edge.has("blocked"):
		_do_jump("run")                              # obstáculo muy cerca: salto normal (kong / vault)
		return
	if not edge.is_empty():
		var tp: Vector3 = edge.pos
		var dist := ObstacleSensor.flat(tp - global_position).length()
		var dy := float(edge.dy)
		if on_buoy:
			dir = ObstacleSensor.flat(tp - global_position).normalized()   # corrige hacia la boya
		var b := _ballistic(dist, dy, vy)
		if on_buoy:
			vy = float(b[0])                         # boya delante: el salto va justo encima
			hs = float(b[1])
			jump_target = tp
		elif float(b[1]) >= hs * 0.65 and float(b[1]) < hs * 1.12:
			vy = float(b[0])
			hs = float(b[1])
			jump_target = tp
		elif float(b[1]) < hs * 0.65:
			# Borde más cerca: frena algo y salta un poco más alto para caer justo en él
			var hs2 := hs * 0.65
			var tt := dist / hs2
			var vy2 := (dy + 0.5 * t.gravity * tt * tt) / tt
			if vy2 <= vy * 1.25:
				vy = vy2
				hs = hs2
				jump_target = tp
	if jump_target == Vector3.INF:
		pass                                       # sin borde: vuela con la velocidad que lleva; desde más alto, llega más lejos
	velocity = dir * hs + Vector3.UP * vy
	jump_hs = hs
	_enter_air("long")
	move_and_slide()

## Lo que hereda una acrobacia del movimiento anterior: el giro de un hook/raiz/scoot precarga
## el tirabuzón; el barrido de pierna (aerial, td raiz) da la rotación horizontal que
## convierte el salto en butterfly o en gainer aunque no haya carrera.
func _apply_link_to_air(link: Dictionary) -> void:
	tricks.takeoff_detail = String(link.from)
	tricks.linked = true
	var timing := float(link.get("timing", 1.0))
	match String(link.get("kind", "")):
		"giro":
			tricks.twist_boost = 1.0 + 0.3 * float(link.get("spin", 1.0)) * timing
			tricks.takeoff_speed = maxf(tricks.takeoff_speed, 4.5)
			tricks.travel_speed = maxf(tricks.travel_speed, 4.5)
		"barrido":
			tricks.takeoff_speed = maxf(tricks.takeoff_speed, 4.5)
			tricks.travel_speed = maxf(tricks.travel_speed, 4.5)
	if link.get("strong", false):
		# Entrada de potencia: más altura y el tirabuzón sale con mucha más inercia
		tricks.twist_boost = maxf(tricks.twist_boost, 1.35)
		velocity.y += 0.35
		tricks.takeoff_speed = maxf(tricks.takeoff_speed, 5.0)

## Consume el enlace abierto para `target` (habilidad o salto). {} si no hay o no es coherente.
func _link_for(target: String) -> Dictionary:
	if not chain.active():
		return {}
	var from := chain.from_id()
	if target == "jump":
		var table: Dictionary = ChainSystem.CHAINS.get(from, {})
		for k in table.keys():
			if table[k] == "rebote":
				var lp := chain.consume(k)
				lp.to = "jump"
				return lp
		chain.link = {}
		return {}
	return chain.consume(target)

func _enter_air(kind: String) -> void:
	vuelo_suelo = {}
	if kind in ["run", "stand"]:
		zancada.devuelve_inercia()
	air_kind = kind
	salto_largo_q = false
	if kind != "precision": cae_barra = false
	auto_dive = false
	rueda_pies = false
	flip_air_cap = INF
	if perfect_bonus_t > 0.0 and kind != "fall" and perfect_streak > 0:
		perfect_ready = mini(perfect_streak, PERFECT_MAX)   # se aplica si sale un mortal
	perfect_bonus_t = 0.0
	takeoff_y = global_position.y
	takeoff_pos = global_position
	peak_y = takeoff_y
	# Velocidad de despegue hacia donde mira (gainer = mortal atrás avanzando) y total
	tricks.reset(kind if kind != "fall" else "run", horizontal_velocity().dot(facing))
	axe_lado = 0
	tricks.un_pie = one_foot_q and kind != "fall"
	tricks.pie_lado = one_foot_side
	tricks.travel_speed = speed()
	poderes.despega(kind)
	_set_state(State.AIR)

# ---------------------------------------------------------------- aire

## Salto de carrera a un pie, en llano y sin un borde al que clavarse, con el joystick aún hacia delante.
var salto_largo_q := false
func _sigue_corriendo(hv: Vector3, wish: Vector3) -> bool:
	if salto_pies != 1 or not batida_uno or jump_target != Vector3.INF or tricks.active or hv.length() < 3.4 or mad_stage != 0 \
			or wish.length() < 0.35 or wish.normalized().dot(hv.normalized()) < 0.8:
		return false
	var fin := global_position + hv * time_to_ground()
	var y := _ground_y_at(fin)
	return absf(takeoff_y - y) < 0.45 and absf(_ground_y_at(fin + hv.normalized() * 1.2) - y) < 0.12

func _state_air(dt: float) -> void:
	if rail_clear_v != Vector3.ZERO:
		# Pasando una valla con un mortal: si despegó pegado a ella, la valla frena el avance
		# mientras los pies están por debajo; en cuanto suben por encima sigue hacia el otro lado
		if tricks.air_time < 1.0:
			var cd := rail_clear_v.normalized()
			var ahead := (rail_clear_p - global_position).dot(cd)
			var low := global_position.y < rail_clear_p.y + 0.15 and ahead > -0.1 and ahead < 0.5
			velocity.x = 0.0 if low else rail_clear_v.x      # pegado y aún por debajo: sube sin chocar
			velocity.z = 0.0 if low else rail_clear_v.z
		else:
			rail_clear_v = Vector3.ZERO
	if not rail_hop.is_empty() and (dive_air_buffer > 0.0 or (vault_pref_t > 0.0 and vault_pref != "")):
		rail_hop = {}                              # pide tirarse de cabeza o un pasavallas en pleno salto: manda lo que pide
		air_kind = "run"
	if not rail_hop.is_empty() and not _mortal_en_salto():
		_rail_hop_tick(dt)
		return
	coyote = maxf(0.0, coyote - dt)
	if coyote > 0.0 and jump_buffer > 0.0 and air_kind == "fall":
		jump_buffer = 0.0
		_do_jump("run")
		return
	if _try_rail_land(dt):
		return
	var wish := wish_dir()
	var hv := horizontal_velocity()
	if bar_release_t > 0.0:
		# Recién soltado de la barra: el joystick venía empujando el balanceo (con la cámara de lado
		# eso apuntaba a un lado o atrás); no desvía ni frena el salto hasta pasado un momento
		bar_release_t -= dt
		recogido = BAR_RECOGE * smoothstep(0.0, 0.45, bar_release_t)
		wish = Vector3.ZERO
	if air_kind == "wall" and tricks.air_time < 0.5:
		# Recién empujado desde la pared (palm flip, wall flip): no se puede volver hacia ella en el
		# aire (el cuerpo girando la atravesaría); sí dirigir hacia los lados o alejarse
		var fw := ObstacleSensor.flat(facing).normalized()
		wish -= fw * maxf(0.0, wish.dot(fw))
	if wish.length() > 0.08:
		# Control en el aire también durante los mortales y los saltos de precisión / longitud:
		# el joystick lleva el cuerpo hacia donde apuntas (adelante, atrás o a un lado) para caer
		# con precisión encima de otro muro
		var max_s := maxf(hv.length(), t.run_speed)
		if tricks.active and air_kind in ["run", "stand"] and not buoy_air:
			max_s = maxf(hv.length(), flip_air_cap)    # en un mortal el joystick dirige, no acelera
		if tricks.active and air_kind == "wall":
			max_s = minf(max_s, maxf(hv.length(), WALL_FLIP_HS))   # mortal de pared: cae cerca del muro
		if air_kind in ["precision", "long", "stride"] or buoy_aimed:
			# dirige o frena, pero no acelera: el borde calculado vale (con un borde apuntado, ni un 5 %:
			# en un muro fino de 30 cm ese 5 % lo pasaba de largo)
			max_s = maxf(jump_hs * (1.0 if jump_target != Vector3.INF else 1.05), 1.5)
		var acc := t.air_accel * (1.35 if tricks.active or air_kind in ["precision", "long"] else 1.0)
		hv += wish * acc * dt
		hv = hv.limit_length(max_s)
	# Salto apuntado a un borde (precisión, longitud, kong precisión): se corrige el vuelo para caer
	# justo en el borde calculado (el joystick atrás sigue pudiendo frenar)
	if air_kind in ["precision", "long", "stride"] and jump_target != Vector3.INF and not buoy_aimed and wish.dot(facing) > -0.3 \
			and hv.length() > 0.5:
		var gg := _air_gravity_base()
		var dyt := global_position.y - jump_target.y
		var disc := velocity.y * velocity.y + 2.0 * gg * dyt
		var along := ObstacleSensor.flat(jump_target - global_position).dot(hv.normalized())
		if disc >= 0.0 and along > 0.05:
			var t_rem := (velocity.y + sqrt(disc)) / gg
			if t_rem > 0.06:
				hv = hv.normalized() * clampf(along / t_rem, 0.0, maxf(jump_hs * 1.1, 1.5))
	if flip_to != Vector3.INF and tricks.active and (wish.length() < 0.08 or wish.dot(ObstacleSensor.flat(flip_to - global_position)) > -0.02):
		# Mortal hacia una columna, un tambor o un bloque pequeño: se corrige el vuelo para clavar su centro
		# (tirando del joystick en contra se renuncia a él)
		var ft := _tiempo_a(flip_to.y)
		if ft > 0.05:
			hv = (ObstacleSensor.flat(flip_to - global_position) / ft).limit_length(maxf(jump_hs * 1.2, 1.0))
	velocity.x = hv.x
	velocity.z = hv.z
	if air_kind == "long" and velocity.y < 1.2 and _sigue_corriendo(hv, wish):
		air_kind = "stride"                      # salió con una pierna y sigue corriendo: cae sobre la otra y no para
		zancada.amplitud = 0.85
		salto_largo_q = true
	var g := _air_gravity_base()
	if velocity.y > 0.0 and not intent.jump_held and intent.rot.length() < 0.3 and not tricks.active and air_kind == "run" and not buoy_air and not buoy_aimed:
		g *= t.low_jump_mult
	velocity.y = maxf(velocity.y - g * dt, -t.max_fall)
	velocity.y = poderes.en_aire(velocity.y, dt)
	peak_y = maxf(peak_y, global_position.y)

	if air_side_t > 0.0:
		_turn_facing(side_target, PI / AIR_SIDE_TURN, dt)
		air_side_t -= dt
	if intent.cork_request:
		# Botón CORK en el aire: durante un cork = ST (caer a un pie, sin enlazar nada solo); si no hay
		# mortal (cayendo de una altura, desde el borde) empieza el cork justo en ese punto; durante
		# un mortal atrás le añade el tirabuzón del cork.
		if _cork_para_despues(false):
			pass
		elif tricks.style == "cork":
			st_queued = true
		elif not tricks.active or tricks.style == "back":
			_make_cork()
	elif intent.flick != Vector2.ZERO:
		if intent.butterfly_request and not tricks.active:
			tricks.takeoff_speed = maxf(tricks.takeoff_speed, 4.5)
		_apply_jump_flick(intent.flick, not intent.stick_twist)
		if intent.double_flip:
			tricks.apply_flick(intent.flick, false)            # botón DOBLE en el aire: dos vueltas
		if extra_twist_t > 0.0 and tricks.active:
			tricks.add_twist_halves(extra_twist_halves, extra_twist_dir)   # aerial twist dibujado en el aire
			extra_twist_t = 0.0
	if intent.kick:
		tricks.apply_kick(_kick_dir())
	if twist_lock and absf(intent.twist) < 0.3:
		twist_lock = false
	var dive_air := air_kind == "dive" and not tricks.active
	if plancha_t > 0.0 and tricks.active and tricks.style in ["back", "gainer"]:
		tricks.plancha = true
		tricks.forma = -1                          # si además se gira, el tirabuzón también va estirado
		plancha_t = 0.0
	if intent.twist_forma != 0 and absf(intent.twist) > TrickSystem.TWIST_DEAD and not twist_lock:
		tricks.forma = intent.twist_forma
	# Tirabuzón dentro de un doble mortal: hay que dominar antes el doble (los corks dobles van aparte)
	var sin_tb: bool = absf(intent.twist) > TrickSystem.TWIST_DEAD and tricks.active and tricks.vueltas_pedidas() >= 2 and tricks.style != "cork" \
		and tricks.dir.get("twist", 0) == 0 and not _skill("double_twist")
	if sin_tb and not _aviso_tb:
		bloqueado.emit("double_twist")
	_aviso_tb = sin_tb
	var no_gira: bool = twist_lock or dive_air or sin_tb
	tricks.twist_input(0.0 if no_gira else intent.twist, dt, t, intent.twist_held and not no_gira)
	if tricks.active and velocity.y < 0.0 and absf(float(tricks.total.twist)) > PI * 0.75:      # el tirabuzón que da el jugador también fija el lado del combo
		lado_combo = 1 if float(tricks.total.twist) > 0.0 else -1
		if tricks.style == "cork": cork_side = lado_combo
	# Modo gestos: mantener pulsado el botón de mortal = sigue agrupado y girando mientras haya
	# altura; al soltar termina la vuelta en curso (o las pedidas) y se abre para caer
	# Botón de mortal mantenido: sigue agrupado y suma vueltas mientras quepan (dobles, triples).
	# Al soltarlo (tras mantenerlo un poco) deja de agruparse en ese instante: el jugador decide
	# cuándo termina el mortal. Un toque corto hace un mortal completo.
	if gesture_sticks() and mad_stage == 2:
		if intent.flip_held:
			mad_hold_t += dt
		elif mad_hold_t >= HOLD_OPEN_MIN:
			mad_stage = 3
			mad_hold_t = 0.0
			tricks.stop_at_current()
	else:
		mad_hold_t = 0.0
	tricks.keep_spinning = (intent.stick_twist and not gesture_sticks()) or (gesture_sticks() and mad_stage == 2 and intent.flip_held)
	# (los trucos de un toque —webster, chutada, palm flip, wall flip— no tienen fase de botón: se abren solos igual)
	tricks.auto_open = gesture_sticks() and mad_stage != 3
	tricks.layout_twist = gesture_sticks()
	var ttg_now := time_to_ground()
	# Como una persona: de suelo a suelo (sin caer desde muy alto) dan para un doble como mucho,
	# también con tirabuzones; triples solo desde altura (trampolín, plataforma, azotea)
	var land_y := _ground_y_at(global_position + horizontal_velocity() * ttg_now)
	tricks.ground_cap = 2 if (land_y > -INF and takeoff_y - land_y < 2.0 and not buoy_air) else 0
	tricks.side_yaw = facing.signed_angle_to(side_axis, Vector3.UP) if tricks.style == "side" and side_axis != Vector3.ZERO else 0.0
	tricks.reserva = clampf((tricks.air_time + ttg_now - 1.0) * 0.8, 0.0, 0.5)
	ttg_now = caida_l.tick(dt, ttg_now)
	if caida_l.activa or caida_l.vino: tricks.reserva = 0.0
	if caida_l.vino:
		tricks.ground_cap = 0
	tricks.step(dt, trick_push(), ttg_now, Settings.assist_strength(), t)
	if not tricks.active and hv.length() > 1.0:
		_turn_facing(hv, 4.0, dt)
	elif tricks.active and tricks.style == "side" and tricks.dir.twist == 0 and hv.length() > 2.0 and velocity.y < 0.0 \
			and int(tricks.goal.roll) > 0 and absf(tricks.total_roll) > float(tricks.goal.roll) * TAU - 0.12:
		_turn_facing(hv, 7.0, dt)                 # sideflip terminado: cae ya mirando hacia donde corre

	# Dive Kong: saltando hacia un obstáculo desde lejos, las manos solo llegan si la trayectoria
	# da para ello (distancia y altura). Si te quedas corto o bajo, no hay kong.
	if dive_air_buffer > 0.0 and _dive_in_air():
		dive_air_buffer = 0.0
	elif rueda_pies and intent.jump_pressed:
		jump_buffer = 0.6                    # ya va a rodar: el salto sale de la voltereta
	elif velocity.y < 0.0 and intent.jump_pressed and air_kind != "dive":
		auto_dive = true                     # quiere encadenar otro salto: no rueda
	elif not auto_dive and _cae_rodando():
		auto_dive = true
		rueda_pies = true
		roll_on_land = true
	if air_kind == "dive" and not tricks.active:
		_dive_step(dt)
		if _try_bar_grab():
			return
	if _try_dive_kong():
		return
	# SALTO o AGARRAR en el aire cerca de una barra: se agarra aunque no llegue justo (alcance de
	# brazos ampliado); sin pulsar nada, solo si las manos pasan por la barra
	if (jump_buffer > 0.0 or grab_buffer > 0.0) and _try_bar_catch(true):
		jump_buffer = 0.0
		grab_buffer = 0.0
		return
	if _try_bar_catch():
		return
	# AGARRAR / VAULT en el aire: agarrar el borde (o subirlo) aunque vengas de un giro,
	# si el cuerpo ya está casi vertical; si no hay borde, agarrarse a la pared.
	if (grab_buffer > 0.0 or vault_buffer > 0.0) and tricks.upright_error() < deg_to_rad(70.0):
		if _try_ledge():
			grab_buffer = 0.0
			vault_buffer = 0.0
			return
		if grab_buffer > 0.0 and _try_wall_climb():
			grab_buffer = 0.0
			return
	var upright := tricks.upright_error() < deg_to_rad(45.0)
	if upright and not tricks.has_rotation():
		if _try_ledge():
			return
		if velocity.y < 3.0 and escalada.al_vuelo(-wish_dir()):
			return
		if escalada.rebota():
			return                         # dos paredes cerca: la recibe con una pierna y una mano, lista para el tic tac
		if intent.jump_pressed and flick_timer <= 0.0 and trepar.agarra_delante():
			return                         # doble toque de SALTO delante de algo alto: se agarra
		if jump_buffer > 0.0 and _try_tic_tac():
			return
		if jump_buffer > 0.0 and _try_wall_climb():
			return
		if air_kind == "run" and escalada.pisa_muro() and _try_wall_climb():
			return                         # saltó corriendo de frente a la pared: el pie la pisa y sube
		if intent.jump_held and _try_wall_run():
			return
	# Volver a pulsar SALTO en el aire (lejos de paredes): giro 360/540/720 o tirabuzón completo.
	# (Con doble joystick la rueda de SALTO nunca gira: los giros son solo del joystick GIRO.)
	var a_punto: bool = not tricks.active and velocity.y < 0.0 and time_to_ground() < 0.16     # a punto de pisar: el SALTO es para encadenar
	if intent.jump_pressed and jump_buffer > 0.0 and air_kind != "fall" and not a_punto and not intent.stick_twist and not intent.cork_request:      # el botón CORK trae también SALTO: su giro lo pone el cork
		tricks.apply_kick(_kick_dir())
		jump_buffer = 0.0

	patada.mira(dt)
	_mover_en_aire()
	if _check_water():
		return
	if not is_on_floor():
		_apoyo_en_aire(dt)
	else:
		# Cae encima de la boya: rebota (el mortal que traía cuenta si cae bien)
		var bb := _buoy_below()
		if not bb.is_empty() and buoy_cd <= 0.0 and _buoy_credit_trick():
			_buoy_launch(bb, horizontal_velocity())
			return
		_land()

## Boya trampolín: entrar corriendo en ella o caerle encima te lanza muy alto (en el aire se
## hacen los mortales con los botones de siempre). Pulsar SALTO justo al pisarla (un poco antes
## o justo después) da un impulso extra. Devuelve true si ha lanzado.
func _buoy_check(dt: float) -> bool:
	if buoys.is_empty():
		return false
	if buoy_press_t >= 0.0:
		buoy_press_t += dt
		if buoy_press_t > 0.5:
			buoy_press_t = -1.0
	# Ventana tras el rebote: SALTO un instante después de pisarla también vale
	if buoy_post > 0.0:
		buoy_post -= dt
		if intent.jump_pressed and state == State.AIR:
			var late := BUOY_POST_WINDOW - buoy_post
			_buoy_bonus(late <= BUOY_PERFECT * 0.8)
			buoy_post = 0.0
			jump_buffer = 0.0
			intent.jump_pressed = false
	if buoy_cd > 0.0:
		return false
	var p := global_position
	var hv := horizontal_velocity()
	for bd in buoys:
		var c: Vector3 = bd.pos
		var r: float = bd.get("r", 1.0)
		var d := Vector3(c.x - p.x, 0.0, c.z - p.z)
		var dl := d.length()
		var top := c.y + r
		var toward := dl < 0.05 or (hv.length() > 0.5 and hv.normalized().dot(d / dl) > 0.6)
		# SALTO pulsado al llegar a la boya: se guarda para el impulso (no hace un salto normal)
		if intent.jump_pressed and dl < r + 1.3 and p.y < top + 2.5 and \
				((state == State.GROUND and toward and hv.length() >= BUOY_MIN_SPEED) or (state == State.AIR and velocity.y < 1.0)):
			buoy_press_t = 0.0
			jump_buffer = 0.0
			intent.jump_pressed = false
		# En el aire cayendo hacia ella: el cuerpo se dirige un poco hacia el centro (es fácil acertar)
		if state == State.AIR and velocity.y < 0.0 and dl < r + 1.4 and dl > 0.05 and p.y > top - 0.3 and p.y < top + 3.0:
			var pull := (d / dl) * minf(BUOY_MAGNET * dt, dl)
			velocity.x += pull.x * 6.0
			velocity.z += pull.z * 6.0
		# Contacto: distancia de los pies (algo por encima) al centro de la esfera
		var probe := p + Vector3.UP * 0.25
		var reach := r + 0.35 + (hv.length() * 0.05 if state == State.GROUND else 0.1)
		if probe.distance_to(c) > reach or p.y < c.y:
			continue
		if state == State.GROUND:
			# hay que ir hacia ella corriendo (andando al lado no salta); de pie encima, rebota
			var on_top := dl < r * 0.85 and p.y > c.y + r * 0.5
			if not on_top and (hv.length() < BUOY_MIN_SPEED or not toward):
				continue
		elif velocity.y > 0.5:
			continue                           # subiendo: aún no la pisa
		elif not _buoy_credit_trick():
			continue                           # cae mal (cabeza abajo): recepción normal, sin rebote
		_buoy_launch(bd, hv)
		return true
	return false

## Cama elástica bajo el atleta (dentro de la lona, por encima o a su altura). {} si no.
func _tramp_under() -> Dictionary:
	var p := global_position
	for td in trampolines:
		var r: Rect2 = td.rect
		if r.grow(-0.1).has_point(Vector2(p.x, p.z)) and p.y > float(td.y) - 0.3:
			return td
	return {}

## Rebote en cama elástica. Devuelve true si rebotó (estado ya cambiado).
func _tramp_check(dt: float) -> bool:
	if trampolines.is_empty():
		return false
	if tramp_press_t >= 0.0:
		tramp_press_t += dt
		if tramp_press_t > TRAMP_PRESS:
			tramp_press_t = -1.0
	var td := _tramp_under()
	# Ventana tras el contacto: SALTO un instante tarde aún impulsa
	if tramp_post > 0.0:
		tramp_post -= dt
		if intent.jump_pressed and state == State.AIR and tramp_air:
			velocity.y = minf(velocity.y + TRAMP_PUMP * 0.85, TRAMP_MAX_VY)
			_emit_move("Trampoline Boost", 1.0, {})
			tramp_post = 0.0
			jump_buffer = 0.0
			intent.jump_pressed = false
	if td.is_empty():
		return false
	var y: float = td.y
	var p := global_position
	if state == State.AIR and velocity.y < 0.0 and intent.jump_pressed and p.y < y + 3.0:
		tramp_press_t = 0.0                      # cayendo hacia la lona: el impulso se guarda
		jump_buffer = 0.0
		intent.jump_pressed = false
	if state == State.GROUND:
		if (intent.jump_pressed or jump_buffer > 0.0) and absf(p.y - y) < 0.15:
			jump_buffer = 0.0
			intent.jump_pressed = false
			_tramp_bounce(td, TRAMP_START_VY, true)
			return true
		return false
	if state != State.AIR or velocity.y >= 0.0:
		return false
	# Contacto (previsto este fotograma: a mucha velocidad la lona no se atraviesa ni se "aterriza")
	if p.y + velocity.y * dt > y + 0.03:
		return false
	var incoming := -velocity.y
	var pumped := tramp_press_t >= 0.0 and tramp_press_t <= TRAMP_PRESS
	tramp_press_t = -1.0
	if not _buoy_credit_trick():
		# Cae mal (de espaldas o de cabeza): la lona lo devuelve flojo y sin puntos
		_tramp_bounce(td, clampf(incoming * 0.35, 1.5, 3.0), false)
		return true
	var vy := incoming * TRAMP_REST + (TRAMP_PUMP if pumped else 0.0)
	if not pumped and vy < TRAMP_STOP_VY:
		global_position.y = y
		return false                             # se clava: recepción normal de pie sobre la lona
	_tramp_bounce(td, minf(vy, TRAMP_MAX_VY), pumped)
	return true

func _tramp_bounce(td: Dictionary, vy: float, pumped: bool) -> void:
	caida_l.suelta()
	var y: float = td.y
	var r: Rect2 = td.rect
	global_position.y = maxf(global_position.y, y)
	# La lona frena casi todo el desplazamiento y empuja un poco hacia el centro: se rebota en el sitio
	var hv := horizontal_velocity() * 0.3
	var to_c := Vector3(r.get_center().x - global_position.x, 0.0, r.get_center().y - global_position.z)
	hv += to_c * 0.6
	velocity = Vector3(hv.x, vy, hv.z)
	precision_t = 0.0
	jump_target = Vector3.INF
	tramp_bounces += 1
	_enter_air("run")
	tramp_air = true
	buoy_air = true                              # sin salto corto al soltar SALTO
	tramp_post = 0.0 if pumped else TRAMP_POST
	_emit_move("Trampoline Boost" if pumped else "Trampoline Bounce", 1.0, {"vy": vy, "bounces": tramp_bounces})
	var node = td.get("node")
	if node is Node3D and (node as Node3D).is_inside_tree():
		var n := node as Node3D                  # la lona se hunde y recupera
		n.scale = Vector3(1.0, 1.0, 1.0)
		n.position.y = float(td.get("rest_y", n.position.y)) - clampf(vy * 0.03, 0.05, 0.3)
		var tw := n.create_tween()
		tw.tween_property(n, "position:y", float(td.get("rest_y", n.position.y + 0.1)), 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	move_and_slide()

## Boya justo bajo los pies (encima de su superficie). {} si no.
func _buoy_below() -> Dictionary:
	for bd in buoys:
		var c: Vector3 = bd.pos
		var r: float = bd.get("r", 1.0)
		var dxz := Vector2(global_position.x - c.x, global_position.z - c.z).length()
		if dxz < r * 0.95 and global_position.y > c.y + r * 0.3:
			return bd
	return {}

## Mortal que acaba encima de la boya: si cae de pie se apunta (como una recepción) y rebota;
## si cae mal, recepción normal (caída). Devuelve si puede rebotar.
func _buoy_credit_trick() -> bool:
	if not tricks.has_rotation():
		return true
	var err := rad_to_deg(tricks.upright_error())
	if err > t.sloppy_angle:
		return false
	var trick := tricks.evaluate()
	facing = facing.rotated(Vector3.UP, tricks.landing_yaw()).normalized()
	if not trick.is_empty():
		_emit_move(trick.name, 1.25 if err <= t.perfect_angle else (1.0 if err <= t.clean_angle else 0.5), trick)
	return true

func _buoy_launch(bd: Dictionary, hv: Vector3) -> void:
	caida_l.suelta()
	buoy_cd = 0.5
	var c: Vector3 = bd.pos
	var r: float = bd.get("r", 1.0)
	# Se apoya en la superficie de la boya en ese punto (sin saltos de posición bruscos)
	var dxz := Vector2(global_position.x - c.x, global_position.z - c.z).length()
	if dxz < r:
		global_position.y = maxf(global_position.y, c.y + sqrt(r * r - dxz * dxz))
	if state == State.AIR and air_kind == "long":
		_emit_move("Long Jump", 1.0, {"precision": true})      # el salto de longitud acaba en la boya
	elif state == State.AIR and air_kind == "precision":
		_emit_move("Precision Jump", 1.0, {})
	precision_t = 0.0
	jump_target = Vector3.INF
	velocity = Vector3(hv.x * 0.9, BUOY_VY, hv.z * 0.9)
	_enter_air("run")
	buoy_air = true
	_emit_move("Buoy Launch", 1.0, {})
	if buoy_press_t >= 0.0 and buoy_press_t <= BUOY_GOOD:
		_buoy_bonus(buoy_press_t <= BUOY_PERFECT)    # SALTO pulsado justo antes de pisarla
	else:
		buoy_post = BUOY_POST_WINDOW                 # (demasiado pronto o sin pulsar: aún puede después)
	buoy_press_t = -1.0
	var node = bd.get("node")
	if node is Node3D and (node as Node3D).is_inside_tree():
		# la boya se aplasta y recupera (goma)
		var n := node as Node3D
		n.scale = Vector3(1.12, 0.82, 1.12)
		var tw := n.create_tween()
		tw.tween_property(n, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	move_and_slide()

## Impulso extra por pulsar SALTO a tiempo en la boya (perfecto = el máximo).
func _apply_perfect_bonus(level: int) -> void:
	velocity.y += PERFECT_VY * level
	tricks.spin_bonus = 1.0 + PERFECT_SPIN * level
	tricks.twist_boost = maxf(tricks.twist_boost, tricks.spin_bonus)
	_emit_move("Perfect Bonus", 1.0, {"level": level})

func _buoy_bonus(perfect: bool) -> void:
	velocity.y += BUOY_BONUS_PERFECT if perfect else BUOY_BONUS_GOOD
	_emit_move("Buoy Boost" if perfect else "Buoy Boost Good", 1.0, {})

func _on_sand() -> bool:
	for a in sand_zones:
		if (a as AABB).has_point(global_position):
			return true
	return false

func _check_water() -> bool:
	if water_volumes.is_empty():
		return false
	var p := global_position
	for box in water_volumes:
		if box.has_point(p + Vector3.UP * 0.05):
			_enter_water(box)
			return true
	return false

# ---------------------------------------------------------------- aterrizaje

func _land() -> void:
	var impact := poderes.impacto(-prev_velocity.y)
	var de_heroe: bool = caida_l.aterriza()
	if de_heroe:                              # viene de caída libre: lo recibe con todo el cuerpo, una rodilla y una mano en el suelo
		impact = minf(impact, t.hard_impact * 0.4)
		roll_buffer = 0.0
		roll_on_land = false
	var en_tierra := impact < -prev_velocity.y        # Peso de la Montaña: el golpe lo recibe el suelo
	if not sand_zones.is_empty() and _on_sand():
		impact *= SAND_SOFT
	var in_foam := false
	for fz in foam_zones:
		if (fz as AABB).has_point(global_position):
			impact *= FOAM_SOFT
			in_foam = true
			break
	mad_stage = 0; mad_twisted = false
	mad_axis = 99
	var prec := precision_t > 0.0
	precision_t = 0.0
	var target_pos := jump_target           # borde al que iba el salto de precisión / longitud
	jump_target = Vector3.INF
	pending_twists.clear()
	last_wall_normal = Vector3.ZERO
	var err := rad_to_deg(tricks.upright_error())
	var trick := tricks.evaluate() if tricks.has_rotation() else {}
	var quality := "perfect"
	if err > t.sloppy_angle:
		quality = "crash"
	elif err > t.clean_angle:
		quality = "sloppy"
	elif err > t.perfect_angle:
		quality = "clean"
	if de_heroe:
		quality = "perfect"
	if escombro_t > 0.0 and quality == "crash":
		quality = "sloppy"                       # entre piedras irregulares no se cae por llegar torcido
	if in_foam and quality == "crash":
		quality = "sloppy"                       # foso de espuma: caer mal no hace daño
	# Rueda solo al caer desde una altura alta (~4 m o más) si cae de pie: absorbe el golpe
	# (con carrera, desde ~2,5 m: la inercia ya lo pide)
	var desde := AUTO_ROLL_FRAC if horizontal_velocity().length() < 3.0 else AUTO_ROLL_CORRIENDO
	var auto_roll := roll_buffer <= 0.0 and quality != "crash" and impact > t.hard_impact * desde
	var rolled := roll_buffer > 0.0 or auto_roll or roll_on_land
	roll_on_land = false
	var hard := false
	if quality != "crash" and not rolled:
		if impact > t.crash_impact:
			quality = "crash"
		elif impact > t.hard_impact:
			hard = true
	var result := {"quality": quality, "error": err, "impact": impact, "trick": trick,
		"rolled": rolled, "hard": hard, "air_time": tricks.air_time,
		"drop": takeoff_y - global_position.y}
	result["lado"] = 1.0 if (tricks.basis * Vector3.UP).x >= 0.0 else -1.0      # hacia dónde se vence
	if not trick.is_empty() and tricks.takeoff_detail.contains("Kong") and quality != "crash" and not rolled:
		result["frena"] = 1.0                    # viene girando y con carrera: clava los pies, se hunde y de ahí sale
		velocity.x *= 0.35
		velocity.z *= 0.35
		stick_t = 0.34
		stick_cap = 1.5
		if float(tricks.total.pitch) > PI:      # mortal atrás: se queda abajo con las dos manos apoyadas
			result["posa"] = POSA_MANOS
			posa_t = POSA_MANOS
			velocity.x *= 0.5
			velocity.z *= 0.5
	elif en_tierra and quality != "crash" and not rolled:       # abajo del todo, con las dos manos en el suelo
		result["frena"] = 1.0
		result["posa"] = POSA_MANOS
		posa_t = POSA_MANOS
		velocity.x = 0.0
		velocity.z = 0.0
	last_landing = result
	vuelo_flojo = false            # también si acaba en caída: no pasa al vuelo siguiente
	if quality == "crash":
		momentum = 0.0
		landed.emit(result)
		_crash("landing")
		return
	# Los tirabuzones cambian hacia dónde mira el personaje al aterrizar.
	facing = facing.rotated(Vector3.UP, tricks.landing_yaw()).normalized()
	var qmult: float = {"perfect": 1.25, "clean": 1.0, "sloppy": 0.5}[quality]
	land_quality = "hard" if hard else quality
	land_timer = 0.0
	cae_barra = false
	if not trick.is_empty():
		_emit_move(trick.name, qmult, trick)
	# Acrobacias preparatorias (aerial, patadas giratorias, butterfly): dejan una ventana de enlace
	if not trick.is_empty() and quality != "sloppy" and tricks.style in ["aerial", "kick", "butterfly"]:
		var hvl := horizontal_velocity()
		chain.open(tricks.style, String(trick.name), 0.42, {"rebound_vy": 0.5, "exit_speed": hvl.length(),
			"dir": hvl.normalized() if hvl.length() > 0.3 else facing, "spin": 1.0})
	# Recepción perfecta de un mortal (sin golpe): abre la ventana de bonificación para el siguiente
	if quality == "perfect" and not trick.is_empty() and not hard and not rolled:
		perfect_streak = mini(perfect_streak + 1, PERFECT_MAX)
		perfect_bonus_t = PERFECT_WINDOW
	else:
		perfect_streak = 0
		perfect_bonus_t = 0.0
	var do_st := st_queued and quality in ["perfect", "clean"] and not hard and not trick.is_empty() and String(trick.name).contains("Cork")
	st_queued = false
	var de_cork := not trick.is_empty() and String(trick.name).contains("Cork")
	# 1 PIE activado: la voltereta o el salto caen a un pie (la zancada y el salto de precisión llevan su propia recepción)
	var do_one := one_foot_q and (not trick.is_empty() or (air_kind in ["run", "stand"] and jump_target == Vector3.INF)) and quality in ["perfect", "clean", "sloppy"] and not hard and not rolled and not do_st
	# Tirabuzón y medio: cae sobre una pierna con la otra aún en la patada
	var pat := tricks.uno_y_medio() if not trick.is_empty() and not one_foot_q and not hard and not rolled and quality in ["perfect", "clean"] else 0
	var pat_lado := 1 if float(tricks.total.twist) > 0.0 else -1
	tricks.reset()
	land_impact = clampf(impact / 8.0, 0.3, 1.0)
	land_trick = not trick.is_empty() and not rolled
	if land_trick:
		# Tras un mortal las piernas absorben de verdad: rodillas bien flexionadas y cadera atrás
		# (no cae tieso); cuanto más alto, más profunda
		land_impact = maxf(land_impact, 0.9)
	landed.emit(result)
	if do_st:
		# ST: cae a un pie tras el cork. El siguiente movimiento (otro cork, un mortal...) lo
		# enlaza el jugador en la ventana de la recepción: cada botón hace un único movimiento.
		_emit_move("ST", 1.0, {"difficulty": 0.8, "chain": true})
		_set_state(State.GROUND)
		one_foot_side = cork_side
		_start_skill("one_foot_cork", cork_side)
		return
	if de_heroe:
		_set_state(State.GROUND)
		velocity.x = 0.0
		velocity.z = 0.0
		poderes.golpes += 1                  # el suelo cede bajo él
		_start_skill("heroe", 1)
		return
	if pat != 0:
		_set_state(State.GROUND)
		_start_skill("patada_delante" if pat > 0 else "patada_detras", pat_lado)
		if state == State.SKILL and String(skill.get("id", "")).begins_with("patada_") and intent.move.length() > 0.3:
			skill.power.exit_speed = float(skill.power.travel) * 0.6
			skill.postura = String(skill.id) + "_corre"      # sigue corriendo: la pierna de la patada da el primer paso
			skill.dur = float(SkillLibrary.get_def(skill.postura).dur)
		return
	if do_one:
		# Botón 1 PIE: cae sobre una pierna (alternando) y enlaza lo siguiente sin apoyar la otra
		_set_state(State.GROUND)
		one_foot_side = cork_side if de_cork or String(trick.get("name", "")).contains("Chutada") else lado_recibe()       # el cork cae siempre sobre la pierna contraria a la que patea
		_start_skill("one_foot_cork" if de_cork else "one_foot", one_foot_side)
		if not trick.is_empty() and not de_cork:
			skill.postura = "one_foot_mortal"
		return
	var hv := horizontal_velocity()
	if rolled and (impact > 4.7 or hv.length() > 3.0):
		if air_kind == "dive":
			_emit_move("Dive Roll", 1.0, {"difficulty": 0.3})     # de cabeza: manos al suelo y rueda
		elif impact > t.hard_impact * 0.8 or rueda_pies:
			_emit_move("Safety Roll", 1.0, {"impact": impact})    # de pie: los pies primero y luego rueda
		var p0 := dive_pitch if air_kind == "dive" else 0.0
		_set_state(State.GROUND)
		_start_roll(true)
		roll_pitch0 = clampf(p0, 0.0, DIVE_PITCH_MAX)
		if air_kind != "dive":
			roll_dura = _dura_rodada()
		return
	_set_state(State.GROUND)
	if hard:
		stun = (t.stun_time + 0.25) * (1.0 - 0.3 * flow_boost)
		momentum *= 0.2
		velocity.x *= 0.3
		velocity.z *= 0.3
		_emit_move("Hard Landing", 0.0, {"penalty": true})
	elif quality == "sloppy":
		# Recepción torcida: tropieza, pierde velocidad y tarda en recuperar el control.
		stun = t.stun_time * (1.0 - 0.3 * flow_boost)
		momentum *= 0.5
		velocity.x *= 0.5
		velocity.z *= 0.5
	else:
		var llega := horizontal_velocity()
		var una := trick.is_empty() and zancada.a_una(impact)
		if una and air_kind == "stride" and llega.length() < jump_hs:
			# el ajuste fino para caer en el apoyo frena en los últimos centímetros: la carrera sigue
			llega = (llega.normalized() if llega.length() > 0.3 else zancada.dir_salida) * jump_hs * 0.96
			velocity.x = llega.x
			velocity.z = llega.z
		# Recepción buena: absorbe con las piernas. Perfecta: conserva (y premia) el impulso.
		var keep := 1.04 if quality == "perfect" else 0.9
		var hv2 := horizontal_velocity() * keep
		if hv2.length() > t.sprint_speed * 1.1:
			hv2 = hv2.normalized() * t.sprint_speed * 1.1
		velocity.x = hv2.x
		velocity.z = hv2.z
		if impact > 7.3:
			_emit_move("Drop Landing", qmult, {"impact": impact})
		var railed := rail.is_empty() and not trick.size() and _snap_to_rail_contact()
		if railed:
			_emit_move("Rail Precision", qmult, {})   # en equilibrio encima de la valla o barra
		var narrow := sensor.is_narrow_footing(global_position, facing)
		var on_target := target_pos != Vector3.INF and ObstacleSensor.flat(global_position - target_pos).length() < 0.7
		if railed:
			prec = true
		elif air_kind == "long" and not trick.size():
			_emit_move("Long Jump", qmult, {"precision": on_target})
			if on_target or narrow:
				prec = true                   # cae en el borde: clava la recepción
		elif air_kind in ["run", "stand", "wall", "ledge", "vault", "precision"] and tricks.air_time >= 0.0 and narrow:
			_emit_move("Rail Precision" if _on_rail() else "Precision Jump", qmult, {})
		elif prec and air_kind in ["run", "stand", "precision"] and not trick.size():
			_emit_move("Rail Precision" if _on_rail() else "Precision Jump", qmult, {})
		elif prec and on_target and trick.size():
			_emit_move("Precision Landing", qmult, {})   # mortal clavado encima del murete
		_check_roof_gap()
		if prec:
			velocity.x *= 0.12                # salto de precisión: clava la recepción, sin pasos
			velocity.z *= 0.12
			result["precision"] = on_target or narrow
		elif global_position.y > takeoff_y + 0.25 and not (una and jump_buffer > 0.0):
			# Subido de un salto a algo más alto: no se pasa del borde de delante (frena lo justo)
			var hv3 := horizontal_velocity()
			if hv3.length() > 0.5:
				var keep_v := _stick_speed(_room_ahead(hv3.normalized()), hv3.length())
				if keep_v < hv3.length() - 0.3:
					stick_t = STICK_TIME
					stick_cap = keep_v
				var hv4 := hv3.normalized() * keep_v
				velocity.x = hv4.x
				velocity.z = hv4.z
		if trick.is_empty() and impact < 7.5 and rail.is_empty():
			var corto := narrow or (una and _room_ahead(llega.normalized()) < 1.3)
			zancada.recibe(impact, llega, una, corto or prec)
			if una:
				if salto_largo_q: _emit_move("Long Jump", qmult, {"precision": false})
				land_impact = 0.0                 # la absorbe una pierna (Unilateral), no las dos
				if corto and jump_buffer <= 0.0:
					velocity.x *= 0.12            # apoyo pequeño: clava el pie; si llega SALTO, sale con lo que traía
					velocity.z *= 0.12
				if corto and jump_buffer <= 0.0 or intent.move.length() < 0.25:
					_emit_move("One-Leg Landing", qmult, {"difficulty": 0.3})

## Distancia (m) que queda hasta el borde de delante sobre la superficie en la que está (99 si
## sigue más de 3 m).
func _room_ahead(dir: Vector3) -> float:
	var p0 := global_position
	var k := 0.2
	while k <= 3.0:
		var p := p0 + dir * k
		if sensor.ray(p + Vector3.UP * 0.4, p - Vector3.UP * 0.35).is_empty():
			return k - 0.2
		k += 0.2
	return 99.0

## Velocidad con la que se puede seguir sobre una superficie de `room` m sin pasarse del borde
## (frenando con los pies; en superficies largas no cambia nada).
const STICK_TIME := 0.45

func _stick_speed(room: float, v: float) -> float:
	return minf(v, maxf(0.0, room - 0.35) * 2.2)

# ---------------------------------------------------------------- trucos del entorno

## Apoyo de barandilla o barra (más estrecho que ~12 cm en alguna dirección): a los dos lados,
## a 6 cm, no hay suelo a la altura de los pies (una viga de 30 cm es precisión normal).
func _on_rail() -> bool:
	# Se mide alrededor del punto donde la cápsula toca el apoyo (no del centro: al caer en un
	# canto el centro queda fuera aunque el apoyo sea ancho)
	var c := global_position
	for k in get_slide_collision_count():
		var col := get_slide_collision(k)
		if col.get_normal().y > 0.5:
			c = Vector3(col.get_position().x, global_position.y, col.get_position().z)
			break
	if sensor.ray(c + Vector3.UP * 0.2, c - Vector3.UP * 0.3).is_empty():
		return false
	var right := facing.cross(Vector3.UP).normalized()
	for axis: Vector3 in [right, facing]:
		var miss := 0
		for sd in [-1.0, 1.0]:
			var p: Vector3 = c + axis * 0.06 * sd
			if sensor.ray(p + Vector3.UP * 0.2, p - Vector3.UP * 0.3).is_empty():
				miss += 1
		if miss == 2:
			return true
	return false

## Roof Gap: salto de un apoyo alto a otro por encima de un vacío de 2,5 m o más (entre
## azoteas, de un muro a otro sobre una calle, sobre un hueco de escalera...).
func _check_roof_gap() -> void:
	if air_kind in ["fall", "dive"]:
		return
	var a := takeoff_pos
	var b := global_position
	var d := ObstacleSensor.flat(b - a).length()
	if d < 2.0:
		return
	var low := minf(a.y, b.y)
	var deepest := INF
	for f in [0.3, 0.5, 0.7]:
		var m: Vector3 = a.lerp(b, f)
		var gy := sensor.ground_below(Vector3(m.x, low + 0.3, m.z), 60.0)
		var drop := low - gy if gy != -INF else 60.0
		if drop < 2.5:
			return
		deepest = minf(deepest, drop)
	_emit_move("Roof Gap", 1.0, {"gap": d, "drop": deepest, "difficulty": clampf(d / 4.0 + deepest / 20.0, 0.5, 2.0)})

## Equilibrio: andar sobre un apoyo estrecho (murete, barandilla, bordillo alto) abre los
## brazos; recorrer 2 m seguidos cuenta como Rail Balance (una vez por apoyo).
## Estrecho de verdad: a los dos lados (o delante y detrás) falta el suelo a un palmo. Al borde de un muro ancho no.
func _apoyo_estrecho() -> bool:
	var falta := func(d: Vector3) -> bool:
		var q := global_position + d * 0.21
		return sensor.ray(q + Vector3.UP * 0.2, q - Vector3.UP * 0.35).is_empty()
	var r := facing.cross(Vector3.UP).normalized()
	return falta.call(r) and falta.call(-r) or falta.call(facing) and falta.call(-facing)

## Parado con medio pie en el aire: hacia dónde dar el pasito para tener los dos pies encima.
func _pisa_dentro() -> Vector3:
	if not is_on_floor() or stun > 0.0 or not rail.is_empty() or subida.act:
		return Vector3.ZERO
	var s := Vector3.ZERO
	for i in 8:
		var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var q := global_position + d * 0.22
		if sensor.ray(q + Vector3.UP * 0.2, q - Vector3.UP * 0.3).is_empty():
			s -= d
	return s.normalized() * 0.55 if s.length() > 0.7 else Vector3.ZERO

func _tick_balance(dt: float) -> void:
	var on := state == State.GROUND and stun <= 0.0 and _apoyo_estrecho()
	if on and rail.is_empty() and speed() < 2.5 and is_on_floor() and jump_load <= 0.0 and hop_q.is_empty():
		# De pie sobre algo tan fino como una barra, venga de donde venga: se coloca encima, en equilibrio
		var h := sensor.ray(global_position + Vector3.UP * 0.2, global_position - Vector3.UP * 0.3)
		var r := _rail_from_top(h.position) if not h.is_empty() else {}
		if not r.is_empty():
			var s := clampf((global_position - (r.a as Vector3)).dot(r.axis), float(r.s0), float(r.s1))
			r["off"] = ObstacleSensor.flat(global_position - ((r.a as Vector3) + (r.axis as Vector3) * s))
			rail = r
	if on:
		balance_t += dt
		balance_dist += speed() * dt
		if balance_dist >= 2.0 and not balance_done:
			balance_done = true
			_emit_move("Rail Balance", 1.0, {"length": balance_dist})
	else:
		balance_t = 0.0
		balance_dist = 0.0
		balance_done = false
	balance_w = move_toward(balance_w, 1.0 if on and balance_t > 0.15 else 0.0, dt * 4.0)

# ---------------------------------------------------------------- modo gestos

## Temporizadores de los patrones y lo dibujado este frame en los joysticks dorado y morado.
func _tick_gestures(dt: float) -> void:
	vault_pref_t = maxf(0.0, vault_pref_t - dt)
	if vault_pref_t <= 0.0:
		vault_pref = ""
	keep_t = maxf(0.0, keep_t - dt)
	if keep_t > 0.0:
		if keep_buf == "vault":
			vault_buffer = maxf(vault_buffer, 0.05)
		elif keep_buf == "grab":
			grab_buffer = maxf(grab_buffer, 0.05)
	air_grab_t = maxf(0.0, air_grab_t - dt)
	if air_grab_t > 0.0 and state == State.AIR:
		grab_buffer = maxf(grab_buffer, 0.05)
	palm_t = maxf(0.0, palm_t - dt)
	if palm_t > 0.0 and state == State.WALLCLIMB and state_time > 0.06:
		intent.flick = Vector2(0, -1)          # palm flip: empuje de manos y mortal atrás
	wallflip_t = maxf(0.0, wallflip_t - dt)
	if wallflip_t > 0.0 and state == State.WALLCLIMB and state_time > 0.1:
		intent.flick = Vector2(0, -1)          # wall flip: mortal atrás impulsándose en la pared
		wallflip_t = 0.0
	wallrun_hold_t = maxf(0.0, wallrun_hold_t - dt)
	super_hold_t = maxf(0.0, super_hold_t - dt)
	if super_hold_t > 0.0:
		intent.jump_held = true
	if wallrun_hold_t > 0.0:
		intent.jump_held = true
	precision_t = maxf(0.0, precision_t - dt * (0.0 if state == State.AIR else 1.0))
	if jump_load <= 0.0:
		extra_twist_t = maxf(0.0, extra_twist_t - dt)
		pending_twists_t = maxf(0.0, pending_twists_t - dt)
		if pending_twists_t <= 0.0 and twist_wait_t <= 0.0:
			pending_twists.clear()
	cork_more_t = maxf(0.0, cork_more_t - dt)
	chutada_t = maxf(0.0, chutada_t - dt)
	dive_q = maxf(0.0, dive_q - dt) if state != State.AIR else 0.0
	if chutada_t <= 0.0 and state != State.SKILL:
		chutada_q = false
	if cork_more_t <= 0.0:
		cork_more = 0
	if state != State.SKILL and jump_load <= 0.0:
		plancha_t = maxf(0.0, plancha_t - dt)
	if intent.flip_press != 99 or state in [State.CRASH, State.SWIM]:
		plancha_t = 0.0                            # otro mortal: agrupado
		tricks.plancha = false
	if not intent.pattern.is_empty():
		if String(intent.pattern.get("id", "")) != "plancha":
			plancha_t = 0.0
		_apply_pattern(intent.pattern)
	if not intent.kong_hold:
		kong_used = false
	if not intent.giro.is_empty():
		_apply_giro(intent.giro)
	_tick_giro_queue()
	_tick_flip_buttons(dt)
	if intent.one_foot:
		# 1 PIE: vale también en mitad de un mortal (esa caída ya es a un pie). Volver a pulsarlo lo quita
		one_foot_q = not one_foot_q
		if not rail_hop.is_empty():
			rail_hop["uno"] = one_foot_q          # pedido en pleno salto de precisión: esa caída es a un pie
		if not one_foot_q:
			zancada.a_dos()
	if state == State.CRASH:
		one_foot_q = false
	if twist_wait_t > 0.0:
		twist_wait_t -= dt
		if twist_wait_t <= 0.0 and state == State.GROUND and not pending_twists.is_empty() and jump_load <= 0.0 and jump_buffer <= 0.0:
			jump_buffer = t.jump_buffer_time         # nadie pidió mortal: salto con giro de 360
	if not pending_twists.is_empty() and intent.flick != Vector2.ZERO and TouchControls.sector_of(intent.flick) == 2:
		flick_buffer = Vector2(-0.71, 0.71)          # círculo + SALTO ↑ = aerial twist
	if intent.giro_sector != 99:
		# Joystick morado en línea recta: rondada, flic-flac o rueda (en una habilidad, en cola)
		var gev := {"type": "flick", "sector": intent.giro_sector}
		if state == State.SKILL:
			chain_event = gev
			chain_event_t = 0.45
		elif state == State.GROUND or state == State.CRASH:
			gesture_event = gev
	for ev in intent.twist_loops:
		# Cada círculo del joystick morado = una vuelta de tirabuzón (si da tiempo en el aire)
		match state:
			State.AIR:
				tricks.add_twist_turn(ev, time_to_ground(), t)
			State.VAULT:
				var q: Array = vault.get("twists", [])
				q.append(ev)
				vault["twists"] = q
			State.GROUND:
				# Círculo en el suelo: espera un instante por si llega un mortal del dorado
				# (↑ aerial twist · ← → sideflip twist · ↓ piru); si no, salto con giro de 360
				pending_twists.append(ev)
				pending_twists_t = 1.0
				twist_wait_t = TWIST_WAIT

## Botones ATRÁS / ADELANTE / LATERAL (estilo Madness):
##   1.ª pulsación: salta y hace directamente el mortal, agrupado (en el aire, lo empieza ya);
##   agrupado sigue girando (dobles con altura).
##   2.ª: se abre y frena para aterrizar (otra pulsación vuelve a agrupar).
## El impulso (mantener para saltar más alto) es del botón SALTO.
## Con ayuda alta, si no abres, se abre solo cuando ya no cabe otra vuelta.
func _tick_flip_buttons(dt: float) -> void:
	gainer_q = maxf(0.0, gainer_q - dt)
	if intent.jump_charge > 0.0 and state in [State.GROUND, State.SKILL, State.ROLL]:
		# SALTO mantenido antes de soltar: impulso, salto algo más alto
		mad_charge = clampf(intent.jump_charge, 0.0, 0.3) / 0.3 * MAD_CHARGE_MAX
	if land_flip_t > 0.0:
		land_flip_t -= dt
		if state in [State.GROUND, State.SKILL] and intent.flip_press == 99:
			intent.flip_press = land_flip_q          # pulsado justo antes de caer: sale ahora, al recepcionar
			land_flip_t = 0.0
			land_flip_now = true
		elif land_flip_t <= 0.0 or state in [State.CRASH, State.SWIM, State.ROLL]:
			land_flip_t = 0.0
	if intent.flip_press == 99:
		land_flip_now = false
		return
	if state == State.GROUND and not rail.is_empty():
		return                                     # encima de una valla: lo hace _rail_tick
	var sec := intent.flip_press
	if state == State.GROUND and sec == -2 and jump_load <= 0.0 and not land_flip_now:
		# ATRÁS junto a un obstáculo: plancha back (parado, pegado a un muro bajo), kong gainer
		# (en carrera) o, si el muro es demasiado alto, wall flip / palm flip
		var moving_now := speed() > 1.5
		if _try_plancha_back() or (moving_now and _try_gainer_start()) or _try_high_wall_flip(moving_now):
			return
	match state:
		State.GROUND, State.SKILL, State.ROLL:
			mad_axis = sec
			flick_buffer = TouchControls.sector_dir(sec)
			flick_timer = 0.25
			if land_flip_now and state == State.GROUND:
				# Pedido justo antes de caer: rebote con impulso de piernas (no un saltito sin fuerza)
				land_flip_now = false
				mad_stage = 1
				jump_buffer = t.jump_buffer_time
				return
			if state == State.GROUND and jump_load <= 0.0:
				_marca_ritmo()
				# El botón de mortal basta: flexiona y despega con su mortal (con o sin SALTO a la vez). Antes, sin
				# SALTO o con los dos en el mismo fotograma, salía un saltito de 13 cm que nunca daba la vuelta
				mad_stage = 1
				jump_buffer = t.jump_buffer_time
				return
			if jump_load > 0.0 or state == State.SKILL:
				# SALTO ya pulsado (flexión) o ventana de enlace: el mortal sale con ese despegue.
				# Otra pulsación antes de despegar = una vuelta más (doble)
				if mad_stage == 1:
					mad_pre_extra += 1
				mad_stage = 1
				if jump_load > 0.0 and sec in [0, 4] and side_turn <= 0.0:
					# SIDE FLIP pulsado durante la flexión: se pone de lado antes de despegar (antes
					# solo lo hacía si el botón llegaba antes que SALTO o ya en el aire)
					_prepare_side_turn(speed())
				if state == State.SKILL:
					jump_buffer = t.jump_buffer_time
					if not skill.is_empty() and not skill.get("linked", false):
						# Pulsado durante la rondada / flic-flac: queda en cola hasta la recepción
						# (antes caducaba antes de llegar al enlace y el mortal no salía)
						skill.jump_q = true
						skill.jump_flick = flick_buffer
						skill.jump_double = false
				return
			# Sin SALTO: no hay impulso de piernas, solo un saltito. Sin altura, lo normal es no
			# completar el giro y no caer de pie (como en la realidad)
			flick_timer = 0.0
			velocity.y = HOP_VY
			_enter_air("stand")
			_apply_jump_flick(flick_buffer)
			mad_stage = 2
		State.AIR, State.VAULT:
			if state == State.AIR and tricks.active and (velocity.y < 0.0 and time_to_ground() < LAND_FLIP_TIME or _es_del_siguiente(sec)):
				# Pulsado en el último tramo antes de caer (cualquier mortal: backflip, cork...): ya
				# no cabe otra vuelta. Queda para el siguiente mortal, que sale al recepcionar
				# (a un pie con 1 PIE: cadena sin parar)
				if land_flip_t <= 0.0:
					_marca_ritmo_vuelo()
					land_flip_q = sec
				land_flip_t = time_to_ground() + 0.4
			elif state == State.AIR and air_kind == "vault" and not tricks.active and time_to_ground() < VAULT_FLIP_AIR - 0.12:
				land_flip_q = sec                  # saliendo de un vault, sin altura: sale al recepcionar
				land_flip_t = 0.6
			elif mad_stage <= 1:
				if mad_axis == 99:
					mad_axis = sec               # cayendo de una altura: empieza el mortal ya
				var d := TouchControls.sector_dir(mad_axis)
				if state == State.VAULT:
					vault.flick = d
				else:
					_apply_jump_flick(d)
				mad_stage = 2
			elif state == State.AIR:
				# Cada pulsación más en el aire = una vuelta más, en cualquier momento del mortal
				# (dos pulsaciones = doble, tres = triple). Sigue agrupado hasta completarlas y
				# entonces se abre para caer. También tras un tirabuzón (front + ½ giro + ATRÁS).
				# Gira lo que haga falta hasta un tope físico: sin altura no se completa.
				mad_stage = 2
				if tricks.dir.get("twist", 0) != 0 and tricks.vueltas_pedidas() == 1 and not _skill("double_twist"):
					bloqueado.emit("double_twist")
					return
				tricks.request_flip(true)
				mad_twisted = false
				if tricks.dir.get("twist", 0) != 0:
					# Mortal pedido durante/tras el tirabuzón: el tirabuzón termina en su medio giro y el
					# mortal sale agrupado (el GIRO mantenido ya no lo vuelve a estirar hasta soltarlo)
					_mortal_tras_tirabuzon()
				# El joystick GIRO sigue mandando sobre el giro (pulsar un mortal no lo bloquea):
				# agruparse frena el giro de forma natural, sin cortarlo

## Recién caído de un mortal y con otro pedido: rebote directo.
## ¿Está abierta la ventana del rebote? (para iluminar los botones)
func rebote_abierto() -> bool:
	return state == State.GROUND and land_trick and land_timer <= BOTE_BIEN and stun <= 0.0 and jump_load <= 0.0 and ritmo == "" \
		and land_quality in ["perfect", "clean"]

## Anota en qué momento de la recepción se ha pulsado (vale la primera pulsación: machacar el botón no sirve).
func _marca_ritmo() -> void:
	if ritmo != "" or chain.active() or not rail.is_empty():
		return
	if state == State.AIR:
		if tricks.active and velocity.y < 0.0:
			ritmo = "bien" if time_to_ground() <= BOTE_ANTES else "pronto"
	elif state == State.GROUND and land_trick and jump_load <= 0.0 and land_quality in ["perfect", "clean"]:
		if land_timer <= BOTE_BIEN:
			ritmo = "bien"
		elif land_timer <= BOTE_CONTRA:
			ritmo = "tarde"

## Botón de mortal pulsado en el aire para el siguiente: solo vale si ya casi toca el suelo.
func _marca_ritmo_vuelo() -> void:
	if ritmo == "" and rail.is_empty():
		ritmo = "bien" if velocity.y < 0.0 and time_to_ground() <= BOTE_ANTES else "pronto"

func _aplica_ritmo(rebote := 0.0) -> void:
	var r := ritmo
	ritmo = ""
	vuelo_flojo = false
	if r == "" or not land_trick or land_timer > BOTE_CONTRA + ENLACE_T:
		ritmo_n = 0
		return
	if r == "bien":
		ritmo_n += 1
		velocity.y += maxf(BOTE_VY - rebote, 0.0)      # si el enlace ya rebota, no se suman
	else:
		var inercia := speed() >= BOTE_INERCIA or ritmo_n >= 2
		ritmo_n = 0
		vuelo_flojo = true
		vuelo_sin_giro = r == "pronto" and not inercia
		if inercia:
			velocity.y *= 1.0 if r == "pronto" else 0.9      # la inercia da el giro y la altura; lo que falta es clavar la caída
		elif vuelo_sin_giro:
			velocity.y += BOTE_VY
		else:
			velocity.y *= BOTE_MAL
	ritmo_marcado.emit(r, ritmo_n)

## Mortal atrás que sale de una recepción a un pie: empuja la de apoyo y la libre, que esperaba atrás, pega la patada
func patea_uno() -> bool:
	return sale_uno and one_foot_q and jump_flip in ["back", "double_back", "gainer", "chutada", "cork"]

## 0 pierna libre atrás, cargada .. 1 despega
func patada_u() -> float:
	if carga_uno < 0.0:                    # sigue el barrido que ya traía la pierna, sin volver atrás ni pararse
		return lerpf(clampf(-carga_uno / PATADA_T, 0.0, 1.0), 1.0, clampf(1.0 - jump_load / maxf(jump_load_total, 0.01), 0.0, 1.0))
	return clampf(1.0 - jump_load / PATADA_T, 0.0, 1.0)

func _es_enlace() -> bool:
	return flick_timer > 0.0 and mad_stage == 1 and land_trick and land_timer < ENLACE_VENTANA and stun <= 0.0 and not chain.active() \
		and t.jump_load_time > 0.0 and hop_q.is_empty() and land_quality in ["perfect", "clean"]

## Un botón de mortal pulsado en pleno mortal, ¿es otra vuelta de este o el siguiente mortal? Otro botón distinto es siempre el
## siguiente (salvo tras un tirabuzón a medias, que lo remata); el mismo, solo si aún cabe otra vuelta antes del suelo.
func _es_del_siguiente(sec: int) -> bool:
	if tricks.dir.get("pitch", 0) == 0 and tricks.dir.get("roll", 0) == 0:
		return false
	var tt := time_to_ground()
	if sec != mad_axis and mad_axis != 99 and tricks.dir.get("twist", 0) == 0:
		return tt < 1.6
	var falta := 0.0
	for ax in ["pitch", "roll"]:
		if tricks.dir.get(ax, 0) != 0:
			falta = maxf(falta, (float(tricks.goal[ax]) + 1.0) * TAU - absf(float(tricks.total[ax])))
	return falta / tricks.tope_mortal() + (0.04 if tricks.tope_mortal() == TrickSystem.HUMAN_FLIP_MAX else 0.02) > tt

## Cola de movimientos de suelo pedidos en el aire: al aterrizar sale el primero; los siguientes
## se meten en el enlace de la habilidad en curso (rondada → flic-flac) hasta que arrancan.
const GIRO_Q_CERCA := 1.1               # s hasta el suelo: dentro de un mortal normal una rondada o rueda pulsada en el aire se guarda para la recepción; en una caída larga, no
func _tick_giro_queue() -> void:
	if giro_qs.is_empty():
		return
	if state == State.AIR and intent.flip_press != 99:
		giro_qs.clear()                         # otro mortal pedido después: lo guardado ya no vale
		giro_q_serial = -1
		return
	if state in [State.AIR, State.VAULT, State.WALLRUN, State.WALLCLIMB]:
		giro_q_t = 1.5
		giro_q_serial = -1
		return
	if state == State.SKILL:
		if giro_q_serial >= 0 and skill_serial != giro_q_serial:
			giro_qs.pop_front()                     # el siguiente de la cola ya ha arrancado
			giro_q_serial = skill_serial
			if giro_qs.is_empty():
				return
		if giro_q_serial < 0:
			giro_q_serial = skill_serial
		var g: Dictionary = giro_qs[0]
		var skill_id := String(GIRO_SKILLS.get(String(g.get("id", "")), ""))
		if skill_id != "":
			chain_event = {"type": "skill", "id": "%s:%d" % [skill_id, 1 if int(g.get("side", 1)) >= 0 else -1]}
			chain_event_t = 0.45                    # se mantiene pedido hasta la ventana de enlace
		return
	if state == State.GROUND and giro_q_serial < 0:
		var gq: Dictionary = giro_qs.pop_front()
		_apply_giro(gq)                            # aterrizó: sale la primera pedida en el aire
		if state == State.SKILL:
			giro_q_serial = skill_serial
		return
	# Fuera de una habilidad (caída, rodada...) o la cadena terminó: la cola caduca
	giro_q_t -= 1.0 / 60.0
	if giro_q_t <= 0.0 or (state == State.GROUND and giro_q_serial >= 0):
		giro_qs.clear()
		giro_q_serial = -1

## Joystick morado en el suelo (GestureRecognizer.recognize_giro): habilidades de suelo y
## entradas de potencia. En una habilidad quedan en cola para el enlace.
const GIRO_SKILLS := {"rondada": "roundoff", "flicflac": "bhs", "rueda": "cartwheel",
	"td_raiz": "td_raiz", "macaco": "macaco", "scoot": "scoot"}
func _apply_giro(g: Dictionary) -> void:
	var id := String(g.get("id", ""))
	var sd := 1 if int(g.get("side", 1)) >= 0 else -1
	if id in ["rondada", "rueda"] and state == State.AIR and not tricks.active and escalada.giro_muro():
		return
	if id in ["rondada", "flicflac", "rueda"] and state == State.SKILL and skill.id == "axe":
		if giro_qs.is_empty(): giro_q_serial = -1
		if giro_qs.size() < GIRO_Q_MAX: giro_qs.append(g)          # pedida mientras patea: sale al caer del webster
		giro_q_t = 1.5
		return
	if id in ["rondada", "flicflac", "rueda"] and state in [State.AIR, State.VAULT, State.WALLRUN, State.WALLCLIMB]:
		# Dibujada en el aire (p. ej. durante un frontflip): sale en cuanto toca el suelo. Varias
		# seguidas (rondada y flic-flac) quedan en cola y salen encadenadas, en el orden dibujado.
		# Solo como pulsación adelantada de la recepción: pedida lejos del suelo salía sola segundos después, sin venir a cuento
		if state == State.AIR and time_to_ground() > GIRO_Q_CERCA:
			return
		if giro_qs.size() < GIRO_Q_MAX:
			giro_qs.append(g)
		giro_q_t = 1.5
		return
	if id == "dive_kong":
		# Dive Kong: salto de carrera hacia el obstáculo; si las manos llegan, kong desde lejos
		if state in [State.GROUND, State.SKILL] and jump_load <= 0.0:
			dive_q = 0.6
			jump_buffer = t.jump_buffer_time
		return
	if id == "twist":
		var tl: Array[int] = []
		for k in maxi(int(g.get("loops", 1)), 1):
			tl.append(int(g.get("dir", 1)))
		if state == State.GROUND:
			for e in tl:
				pending_twists.append(e)
			pending_twists_t = 1.0
			twist_wait_t = TWIST_WAIT
		elif state == State.AIR:
			for e in tl:
				tricks.add_twist_turn(e, time_to_ground(), t)
		elif state == State.SKILL:
			for e in tl:
				pending_twists.append(e)          # sale en el mortal que se enlace (rueda → piru)
			pending_twists_t = 1.5
		return
	if id == "rondada":
		sd = _lado(-1 if intent.move.x < -0.3 else 1)
	var skill_id := String(GIRO_SKILLS.get(id, ""))
	var strong := id == "scoot_power"
	if strong:
		skill_id = "scoot"
	if skill_id == "":
		return
	if state == State.SKILL and not strong:
		chain_event = {"type": "skill", "id": "%s:%d" % [skill_id, sd]}
		chain_event_t = 0.45
	elif state in [State.GROUND, State.CRASH] and jump_load <= 0.0:
		gestures.cancel()
		_start_skill(skill_id, sd, -1.0, strong)

## Botón de mortal pulsado EN MITAD de otro mortal (lleve o no tirabuzón): si va en el mismo
## sentido, el atleta se agrupa y suma una vuelta (si hay altura la completa; si no, no llega). El
## tirabuzón se clava en el cuarto de vuelta más cercano mientras está agrupado. Antes, con un
## tirabuzón en curso, la pulsación se ignoraba y seguía estirado.
const DOUBLE_SET_TIME := 0.0           # (sin fase abierta: se agrupa al despegar; 1.ª vuelta subiendo)
const DOUBLE_TAKEOFF_WIN := 0.07        # s tras despegar en los que la 2.ª pulsación aún es "despegue de doble"
const DOUBLE_TAKEOFF_BOOST := 1.45       # m/s de impulso extra como mucho (solo para el doble desde el suelo)

func _air_flip_button(id: String, sec: int) -> bool:
	var want_pitch := 1 if id in ["back", "double_back"] else (-1 if id == "front" else 0)
	var same := false
	if want_pitch != 0:
		same = tricks.dir.pitch == want_pitch
	else:
		same = tricks.dir.roll != 0
	if not same:
		return false                          # otro sentido: lo gestiona el flujo normal
	if velocity.y < 0.0 and time_to_ground() < LAND_FLIP_TIME:
		land_flip_q = sec                     # ya no cabe otra vuelta: sale al recepcionar
		land_flip_t = 0.5
		return true
	mad_stage = 2
	mad_hold_t = 0.0
	# ¿Hay altura (inercia) para otra vuelta agrupado a tope? Si la hay, se suma; si no, se agrupa
	# igual para terminar limpia la vuelta en curso y caer de pie (no fuerza una vuelta imposible)
	var ax := "pitch" if want_pitch != 0 else "roll"
	var extra := 2 if id == "double_back" else 1
	for k in extra:
		var left: float = (float(tricks.goal[ax]) + 1.0) * TAU - absf(float(tricks.total[ax]))
		var need := left / TrickSystem.HUMAN_FLIP_MAX + 0.1
		var ttg := time_to_ground()
		if ttg <= need + DOUBLE_SET_TIME and air_kind in ["run", "stand"] and tricks.air_time < DOUBLE_TAKEOFF_WIN and velocity.y > 0.0 \
				and int(tricks.goal[ax]) == 1:
			# Segunda pulsación justo al despegar = despegue de doble mortal: brazos y piernas
			# empujan más (salto más alto, como un gimnasta que va a por el doble). Solo da para un
			# doble desde el suelo; triples y cuádruples necesitan altura (trampolín, boya, muros)
			var g := _air_gravity_base()
			var h := global_position.y - sensor.ground_below(global_position)
			var want_t := need + 0.14 + DOUBLE_SET_TIME   # margen para salir abierto, agruparse y caer limpio
			var vy_need := (g * want_t * want_t * 0.5 - maxf(h, 0.0)) / maxf(want_t, 0.1)
			var vy_new := minf(maxf(velocity.y, vy_need), velocity.y + DOUBLE_TAKEOFF_BOOST)
			if vy_new > velocity.y:
				velocity.y = vy_new
				ttg = time_to_ground()
		if ttg > need:
			tricks.request_flip(true)
	# Con GIRO inclinado manda el joystick: el tirabuzón sigue hasta el suelo. Suelto, se clava y el
	# resto del mortal va agrupado
	if tricks.dir.twist != 0:
		_mortal_tras_tirabuzon()
	mad_twisted = false
	return true

func _mortal_tras_tirabuzon() -> void:
	var girando := absf(intent.twist) >= TrickSystem.TWIST_DEAD and tricks.reparte()
	twist_lock = not girando
	tricks.post_twist_flip = not girando
	tricks.clava_al_soltar = girando
	if girando:
		tricks.twist_end_at = -1.0

## Ejecuta un patrón reconocido en el joystick dorado (GestureRecognizer) con las mismas
## mecánicas que los botones: el jugador solo hace lo que es físicamente posible ahora.
func _apply_pattern(p: Dictionary) -> void:
	var id := String(p.get("id", ""))
	var air := state in [State.AIR, State.VAULT, State.WALLRUN, State.WALLCLIMB, State.HANG]
	match id:
		"front", "back", "side", "full", "double_back":
			# Flechas de SALTO: mortal adelante / atrás / lateral, twist (atrás con giro completo)
			# y doble mortal atrás. En el suelo salta con el despegue de ese mortal.
			var sec := 2 if id == "front" else (-2 if id != "side" else (0 if int(p.get("side", 1)) >= 0 else 4))
			var d := TouchControls.sector_dir(sec)
			if state == State.AIR and tricks.active and id in ["front", "back", "side", "double_back"] and _air_flip_button(id, sec):
				return
			if state == State.GROUND and jump_load > 0.0 and flick_timer > 0.0 and id in ["front", "back", "side"] \
					and TouchControls.sector_of(flick_buffer) == sec:
				queued_flip_btn = [id, sec]           # 2.ª pulsación en la flexión: doble al despegar
				return
			flick_buffer = d
			flick_timer = 0.25
			intent.flick = d
			if id == "double_back":
				double_buffer = 0.6                     # dura toda la flexión del salto
				intent.double_flip = air
			if id == "full":
				extra_twist_halves = 2
				extra_twist_dir = _lado(1 if int(p.get("side", 1)) >= 0 else -1)
				extra_twist_t = 0.6
			if not air:
				jump_buffer = t.jump_buffer_time
		"super_jump":
			if not air:
				super_jump_q = true
				super_hold_t = 1.4
				jump_buffer = t.jump_buffer_time
		"webster", "gainer", "aerial", "aerial_twist":
			var d := Vector2(-0.71, 0.71)
			if id == "webster":
				if state == State.AIR and tricks.active and velocity.y < 0.0 and tricks.uno_y_medio() != 0 and time_to_ground() < 0.35:
					axe_q = 0.6                       # pedido justo antes de caer a una pierna: sale en cuanto reciba el peso
					return
				d = Vector2(0.71, 0.71)
			elif id == "gainer":
				d = Vector2(0.71, -0.71)
			flick_buffer = d
			flick_timer = 0.25
			intent.flick = d
			if not air:
				jump_buffer = t.jump_buffer_time
			if id == "aerial_twist":
				extra_twist_halves = 2 * maxi(int(p.get("loops", 1)), 1)
				extra_twist_dir = 1 if int(p.get("twist", 1)) >= 0 else -1
				extra_twist_t = 0.6
		"plancha":
			# Mortal atrás con el cuerpo largo: mismo despegue y mismo giro que BACK FLIP; solo cambia la forma
			plancha_t = 1.2
			intent.flip_press = -2
		"chutada":
			# Mortal chutado: la patada de la pierna de atrás (lado del trazo) y después un backflip
			# normal, sin tirabuzón. GIRO durante el mortal lo convierte en cork.
			if state == State.AIR and tricks.active and tricks.style == "chutada" and not tricks.twist_manual:
				_air_flip_button("back", -2)          # 2.ª pulsación: doble chutada
				return
			if state == State.SKILL and String(skill.get("id", "")).begins_with("cork_swing") and chutada_q \
					or state == State.GROUND and jump_load > 0.0 and jump_flip == "chutada":
				queued_flip_btn = ["back", -2]        # pulsada otra vez en el paso: doble al despegar
				return
			cork_side = _lado(1 if int(p.get("side", 1)) >= 0 else -1)
			cork_buffer = 0.25
			chutada_q = true
			chutada_t = 1.0
			if air and _cork_para_despues(true):
				cork_buffer = 0.0
			elif air:
				_make_chutada()
				cork_buffer = 0.0
			elif state == State.SKILL and not skill.is_empty() and not skill.get("linked", false):
				# Pulsada durante la rondada / flic-flac: sale en el rebote (antes caducaba)
				skill.jump_q = true
				skill.jump_flick = Vector2.ZERO
				skill.cork_q = true
			else:
				jump_buffer = t.jump_buffer_time
		"cork", "cork720":
			chutada_q = false
			cork_side = _lado(-1 if int(p.get("twist", 1)) > 0 else 1)
			cork_buffer = 0.25
			intent.cork_request = true
			cork_more = 2 * maxi(int(p.get("loops", 1)) - 1, 0)
			cork_more_t = 2.5
			if state == State.SKILL and not skill.is_empty() and not skill.get("linked", false):
				skill.jump_q = true
				skill.jump_flick = Vector2.ZERO
				skill.cork_q = true
			elif not air:
				jump_buffer = t.jump_buffer_time
		"vault", "kong":
			vault_buffer = 0.3
			vault_pref = id
			vault_pref_t = 1.3                # dura al menos lo que el vault queda pedido (keep_t)
			keep_buf = "vault"
			keep_t = 0.9
		"wall_run":
			if not air:
				jump_buffer = t.jump_buffer_time
			wallrun_hold_t = 1.0
		"wall_flip":
			grab_buffer = 0.3
			keep_buf = "grab"
			keep_t = 0.9
			wallflip_t = 1.4
		"palm":
			grab_buffer = 0.3
			keep_buf = "grab"
			keep_t = 0.9
			palm_t = 1.4
		"speed", "reverse", "double_kong", "kong_up", "kash", "thief", "turn":
			vault_buffer = 0.3
			vault_pref = id
			vault_pref_t = 1.3
			keep_buf = "vault"
			keep_t = 0.9
		"climb", "wall_climb":
			grab_buffer = 0.3
			keep_buf = "grab"
			keep_t = 0.9
		"cat_leap":
			if not air:
				jump_buffer = t.jump_buffer_time
			air_grab_t = 1.2
		"ledge_grab":
			grab_buffer = 0.3
			keep_buf = "grab"
			keep_t = 0.7
			air_grab_t = 0.7
		"dive":
			if kong_used:
				return                            # al mantener SALTO ya salió el kong: soltarlo no hace otra cosa
			if state == State.AIR:
				dive_air_buffer = 0.45           # tras SALTO: se tira de cabeza en el aire
			elif not air:
				dive_buffer = 0.3
		"precision":
			if not air:
				jump_buffer = t.jump_buffer_time
			precision_t = 2.0
		"roll":
			roll_buffer = t.roll_window
			intent.action_pressed = true
			if air:
				roll_on_land = true               # pedido en el aire: rueda al tocar el suelo

## Qué permite el entorno ahora mismo (para validar los patrones de parkour antes de aceptarlos).
func gesture_context() -> Dictionary:
	var air := state in [State.AIR, State.WALLRUN, State.WALLCLIMB, State.HANG, State.VAULT]
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 1.0 else facing
	var pos := global_position
	var obstacle := not sensor.probe_vault(pos, dir, maxf(spd, 6.0), t.vault_max_height, t.vault_min_height).is_empty()
	var wf := not sensor.probe_front_wall(pos, dir, 2.6, 1.0).is_empty() and not sensor.probe_front_wall(pos, dir, 2.6, 1.9).is_empty()
	var near := wf
	for sd in [1.0, -1.0]:
		if not sensor.probe_side_wall(pos, dir, sd, 1.6).is_empty():
			near = true
		if not sensor.probe_front_wall(pos, dir.rotated(Vector3.UP, sd * 0.7), 2.4, 1.0).is_empty():
			near = true
	return {"air": air, "obstacle": obstacle, "wall_front": wf or state in [State.WALLCLIMB, State.WALLRUN, State.HANG],
		"wall_any": near or state == State.WALLRUN, "ledge": air or wf or state == State.HANG, "roll": air or spd > 3.0}

# ---------------------------------------------------------------- vaults

## BALANCEO EN BARRA (captura Mixamo "Run_And_Swing"): saltando con carrera hacia una barra alta
## (1,5 – 2,4 m) con sitio por debajo, se agarra, pasa por debajo con las piernas por delante y se
## suelta al otro lado. La trayectoria es la de la captura (avance y altura de la cadera),
## adaptada a la distancia y a la altura de la barra.
const BAR_SWING_CLIP := "res://assets/mocap/mixamo_bar_swing.json"
const BAR_SWING_F0 := 12          # despegue en la captura
const BAR_SWING_F1 := 64          # recepción
const BAR_SWING_UNDER := 34       # la cadera pasa justo bajo la barra
const BAR_SWING_HAND_H := 2.12    # altura de las manos (barra) en la captura
static var _bar_swing_track: Array = []

static func bar_swing_track() -> Array:
	if _bar_swing_track.is_empty():
		var f := FileAccess.open(BAR_SWING_CLIP, FileAccess.READ)
		if f:
			var d: Dictionary = JSON.parse_string(f.get_as_text())
			for fr in d.get("frames", []):
				_bar_swing_track.append(Vector2(float(fr.get("fwd", 0.0)), float(fr.get("h", 0.0))))
	return _bar_swing_track

func _try_bar_swing() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < 3.0 or flick_timer > 0.0 or bar_swing_track().size() <= BAR_SWING_F1:
		return false
	var dir := hv / spd
	var pos := global_position
	# Barra fina: se busca con rayos verticales delante (de arriba abajo y de abajo arriba)
	var k := 0.7
	while k <= 2.5:
		var c := pos + dir * k
		var top := sensor.ray(c + Vector3.UP * 2.55, c + Vector3.UP * 1.45)
		k += 0.03                              # una barra de 6 cm no se cuela entre dos rayos
		if top.is_empty() or (top.normal as Vector3).y < 0.7:
			continue
		if escalada.con_barrotes(top.position, dir):
			return false                       # es una verja: por debajo no se pasa
		var top_y := float(top.position.y)
		var bot := sensor.ray(c + Vector3.UP * 1.3, Vector3(c.x, top_y + 0.05, c.z))
		if bot.is_empty() or top_y - float(bot.position.y) > 0.16:
			return false                             # tabla gruesa o muro: no es una barra
		# Fina también de delante a atrás
		var front_free := sensor.ray(c - dir * 0.18 + Vector3.UP * 2.55, c - dir * 0.18 + Vector3.UP * 1.45).is_empty()
		var back_free := sensor.ray(c + dir * 0.18 + Vector3.UP * 2.55, c + dir * 0.18 + Vector3.UP * 1.45).is_empty()
		if not (front_free and back_free):
			return false
		var mid := Vector3(c.x, top_y, c.z)
		var bar_h := top_y - pos.y
		var d := Vector2(mid.x - pos.x, mid.z - pos.z).length()
		if bar_h < 1.5 or bar_h > 2.4 or d < 0.8 or d > 2.5:
			return false
		# Sitio por debajo de la barra para pasar el cuerpo
		for yy: float in [0.35, 0.8, bar_h - 0.35]:
			var a := pos + Vector3.UP * yy
			if not sensor.ray(a, a + dir * (d + 0.5)).is_empty():
				return false
		# Al otro lado: suelo a la misma altura y sin pared
		var land := mid + dir * 2.3
		var gy := sensor.ground_below(Vector3(land.x, pos.y + 1.2, land.z), 3.0)
		if gy == -INF or absf(gy - pos.y) > 0.6:
			return false
		var la := Vector3(mid.x, pos.y + 0.9, mid.z) + dir * 0.15
		if not sensor.ray(la, Vector3(land.x, pos.y + 0.9, land.z)).is_empty():
			return false
		_start_bar_swing(dir, d, top_y, spd)
		return true
	return false

func _start_bar_swing(dir: Vector3, d: float, top_y: float, spd: float) -> void:
	var tr := bar_swing_track()
	var under: float = tr[BAR_SWING_UNDER].x - tr[BAR_SWING_F0].x
	var kx := clampf(d / maxf(under, 0.1), 0.7, 1.6)
	var dur := float(BAR_SWING_F1 - BAR_SWING_F0) / 30.0 * clampf(4.2 / maxf(spd, 0.1), 0.75, 1.0)
	vault = {"kind": "Bar Swing", "p0": global_position, "dir": dir, "length": kx * (tr[BAR_SWING_F1].x - tr[BAR_SWING_F0].x),
		"duration": dur, "y0": global_position.y, "y1": global_position.y, "ctrl": global_position.y,
		"exit_speed": maxf(spd * 0.85, 3.5), "mount": false, "jump_queued": false, "flick": Vector2.ZERO,
		"top_y": top_y, "front": d, "depth": 0.06, "land_y": global_position.y, "gainer": false,
		"kx": kx, "bar_off": (top_y - global_position.y) - BAR_SWING_HAND_H}
	facing = dir
	tricks.reset("vault", spd)
	_set_state(State.VAULT)
	_emit_move("Bar Swing", 1.0, {"timing": 1.0, "height": top_y - global_position.y})

## POLE SPIN (giro en farola): corriendo hacia un poste fino (farola, señal, mástil) y pulsando
## SALTO, el atleta lo agarra con la mano del lado del poste, da una vuelta completa a su
## alrededor con los pies despegados y sale corriendo en la dirección en que venía, pasando junto
## al poste. Un botón = un movimiento: no encadena nada más.
const POLE_R := 0.55                 # radio de la órbita (hombro al poste con el brazo estirado)
const POLE_MAX_THICK := 0.26         # grosor máximo del poste (m)
const POLE_ORBIT_T := 0.72           # duración de la vuelta (s)

func _try_pole_spin() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < 2.5 or flick_timer > 0.0:
		return false
	var dir := hv / spd
	var right := dir.cross(Vector3.UP).normalized()
	var pos := global_position
	# Abanico de rayos paralelos a la altura del pecho: un poste fino se escapa a un solo rayo
	var a := pos + Vector3.UP * 1.2
	var hit := {}
	for o: float in [0.0, 0.08, -0.08, 0.16, -0.16, 0.24, -0.24, 0.32, -0.32, 0.4, -0.4]:
		var hh := sensor.ray(a + right * o, a + right * o + dir * 2.4)
		if not hh.is_empty() and (hit.is_empty() or (hh.position as Vector3).distance_to(a) < (hit.position as Vector3).distance_to(a)):
			hit = hh
	if hit.is_empty():
		return false
	var h: Vector3 = hit.position
	# Fino: desde el otro lado se ve su cara de atrás muy cerca
	var back := sensor.ray(h + dir * 0.45, h - dir * 0.02)
	if back.is_empty():
		return false
	var thick := ObstacleSensor.flat((back.position as Vector3) - h).length()
	if thick > POLE_MAX_THICK:
		return false
	var c := (h + (back.position as Vector3)) * 0.5
	# Afinar el centro de lado a lado (el rayo puede rozar el poste por un lateral)
	var l1 := sensor.ray(c - right * 0.4, c + right * 0.02)
	var l2 := sensor.ray(c + right * 0.4, c - right * 0.02)
	if l1.is_empty() or l2.is_empty():
		return false
	var wide := ObstacleSensor.flat((l2.position as Vector3) - (l1.position as Vector3)).length()
	if wide > POLE_MAX_THICK:
		return false
	c = ((l1.position as Vector3) + (l2.position as Vector3)) * 0.5
	c = Vector3(c.x, pos.y, c.z)
	var to_c := c - pos
	var d := to_c.dot(dir)
	var lat := to_c.dot(right)
	if d < 0.75 or d > 2.3 or absf(lat) > 0.45:
		return false
	# Poste vertical y alto: sigue ahí abajo y por encima de la cabeza, y libre a los lados
	for yy: float in [0.4, 2.1]:
		var q := c + Vector3.UP * yy
		if sensor.ray(q - dir * 0.4, q + dir * 0.02).is_empty():
			return false
		for sd: float in [-1.0, 1.0]:
			var o := q + right * sd * 0.2
			if not sensor.ray(o - dir * 0.4, o + dir * 0.4).is_empty():
				return false
	# Sitio para la vuelta: el círculo libre a varias alturas y suelo a nivel debajo
	var side := 1.0 if lat <= 0.0 else -1.0        # el poste queda a la derecha (1) o a la izquierda (-1)
	var start := c - right * side * POLE_R
	var prev := Vector3.ZERO
	for k in 13:
		var o := (start - c).rotated(Vector3.UP, -side * TAU * float(k) / 12.0)
		var pt := c + o
		var gy := sensor.ground_below(Vector3(pt.x, pos.y + 1.0, pt.z), 2.0)
		if gy == -INF or absf(gy - pos.y) > 0.35:
			return false
		if k > 0:
			for yy: float in [0.35, 1.0, 1.7]:
				if not sensor.ray(prev + Vector3.UP * yy, pt + Vector3.UP * yy).is_empty():
					return false
		prev = pt
	# Llegada y salida despejadas
	for yy: float in [0.5, 1.2]:
		if not sensor.ray(pos + Vector3.UP * yy, start + Vector3.UP * yy).is_empty():
			return false
		if not sensor.ray(start + Vector3.UP * yy, start + dir * 1.6 + Vector3.UP * yy).is_empty():
			return false
	var ta := (start - pos).length() / maxf(spd, 3.0)
	var dur := ta + POLE_ORBIT_T
	vault = {"kind": "Pole Spin", "p0": pos, "dir": dir, "length": 0.0, "duration": dur,
		"y0": pos.y, "y1": pos.y, "ctrl": pos.y, "exit_speed": maxf(spd * 0.9, 4.0), "mount": true,
		"jump_queued": false, "flick": Vector2.ZERO, "top_y": pos.y + 1.2, "front": d, "depth": 0.05,
		"land_y": pos.y, "gainer": false, "hands": [], "pole": c, "start": start, "side": side,
		"sa": ta / dur}
	facing = dir
	tricks.reset("vault", spd)
	_set_state(State.VAULT)
	_emit_move("Pole Spin", 1.0, {"timing": 1.0, "height": 1.2})
	return true

## Trayectoria del giro en farola: llegada en línea al punto junto al poste y vuelta completa
## (los pies se despegan del suelo a mitad de vuelta). Devuelve también hacia dónde mira.
func _pole_spin_point(s: float) -> Vector3:
	var sa: float = vault.sa
	var p0: Vector3 = vault.p0
	var st: Vector3 = vault.start
	if s <= sa:
		return p0.lerp(st, s / maxf(sa, 0.001))
	var u := _sm((s - sa) / maxf(1.0 - sa, 0.001)) * 0.35 + clampf((s - sa) / maxf(1.0 - sa, 0.001), 0.0, 1.0) * 0.65
	var c: Vector3 = vault.pole
	var o := (st - c).rotated(Vector3.UP, -float(vault.side) * TAU * u)
	var q := c + o
	return Vector3(q.x, float(vault.y0) + 0.32 * sin(PI * u), q.z)

func pole_spin_angle() -> float:
	var sa: float = vault.get("sa", 0.0)
	var s := vault_progress()
	if s <= sa:
		return 0.0
	var k := clampf((s - sa) / maxf(1.0 - sa, 0.001), 0.0, 1.0)
	return TAU * (_sm(k) * 0.35 + k * 0.65)

## Punto de la trayectoria del balanceo en el progreso s (la cadera de la captura, escalada).
func _bar_swing_point(s: float) -> Vector3:
	var tr := bar_swing_track()
	var f := lerpf(float(BAR_SWING_F0), float(BAR_SWING_F1), clampf(s, 0.0, 1.0))
	var i := mini(int(f), tr.size() - 2)
	var c: Vector2 = (tr[i] as Vector2).lerp(tr[i + 1], f - float(i))
	var c0: Vector2 = tr[BAR_SWING_F0]
	# Colgado de la barra: las manos siguen a la barra real (más alta o más baja que en la captura)
	var hang := _sm((f - 15.0) / 6.0) * (1.0 - _sm((f - 54.0) / 6.0))
	var y := float(vault.y0) + (c.y - c0.y) + float(vault.bar_off) * hang
	var h: Vector3 = vault.p0 + vault.dir * ((c.x - c0.x) * float(vault.kx))
	return Vector3(h.x, maxf(y, float(vault.y0)), h.z)

## Tabla del parkour automático: SALTO delante de un obstáculo. Decide el tipo de obstáculo (fondo),
## su altura y la velocidad que trae el atleta (despacio < 3,5 m/s · corriendo · esprint > 5 m/s).
## | obstáculo                     | altura      | despacio    | corriendo     | sprint        |
## | valla (fondo ≤ 0,3 m)         | < 0,75 m    | Step Vault  | Speed Vault   | Speed Vault   |
## | valla                         | 0,75–0,95 m | Lazy Vault  | Thief Vault   | Speed Vault   |
## | valla                         | ≥ 0,95 m    | Lazy Vault  | Reverse Vault | Dash Vault    |
## | muro estrecho (≤ 0,65 m)      | < 0,55 m    | Step Vault  | Step Vault    | Speed Vault   |
## | muro estrecho                 | ≥ 0,55 m    | Lazy Vault  | Speed Vault   | Speed / Dash  |
## | caja (≤ 1,5 m)                | < 0,55 m    | Step Vault  | Step Vault    | Speed Vault   |
## | caja                          | ≥ 0,55 m    | Lazy Vault  | Speed / Thief | Dash Vault    |
## | caja larga (≤ 2,2 m)          | < 1,2 m     | sube encima | sube encima   | Dash Vault    |
## | más larga o muro para subir   | cualquiera  | Step Up (< 0,75 m) · Climb Up               |
## En diagonal (> 28°) por un obstáculo estrecho: Lazy Vault. Con caída detrás: Turn Vault.
## KONG: solo manteniendo SALTO (_kong_hold_tick): caja = Kong · larga = Double Kong · más larga = Kong Up.
const AUTO_RAIL := 0.3
const AUTO_NARROW := 0.65
const AUTO_BOX := 1.5
const AUTO_SLOW := 3.5
const DASH_LEJOS := 1.15            # m de carrera que pide pasar con los pies por delante
const AUTO_FAST := 5.0
const AUTO_SHAPE := {"Step Up": [0.1, 1.2, 0.75], "Climb Up": [0.1, 1.4, 0.75], "Turn Vault": [0.1, 1.2, 0.0],
	"Lazy Vault": [0.25, 1.3, 0.95], "Speed Vault": [0.25, 1.8, 1.0], "Thief Vault": [0.5, 1.6, 0.95],
	"Reverse Vault": [0.25, 1.4, 0.92], "Step Vault": [0.15, 1.1, 0.85], "Dash Vault": [0.6, 2.2, 1.0]}

func auto_vault_kind(info: Dictionary, feet_y: float) -> Dictionary:
	var k := _auto_kind(info, feet_y)
	var sh: Array = AUTO_SHAPE[k]
	return {"kind": k, "ideal": Vector2(sh[0], sh[1]), "mult": sh[2], "boost": k in ["Thief Vault", "Climb Up"]}

func _auto_kind(info: Dictionary, feet_y: float) -> String:
	var h: float = info.height
	var depth: float = info.depth
	var spd := horizontal_velocity().length()
	var slow := spd < AUTO_SLOW
	var fast := spd > AUTO_FAST
	if info.mount or depth > LONG_TOP:
		return "Step Up" if h < 0.75 else "Climb Up"
	if feet_y - float(info.land_y) > 1.2 and depth <= AUTO_BOX:
		return "Turn Vault"          # caída al otro lado: queda de cara al obstáculo, con control
	if depth <= AUTO_NARROW and rad_to_deg(float(info.approach)) > 28.0:
		return "Lazy Vault"
	if depth <= AUTO_RAIL:
		if h < 0.75:
			return "Step Vault" if slow else "Speed Vault"
		if slow:
			return "Lazy Vault"
		if h < 0.95:
			return "Speed Vault" if fast else "Thief Vault"
		return "Dash Vault" if fast else "Reverse Vault"
	if depth <= AUTO_BOX:
		if h < 0.55:
			return "Speed Vault" if fast else "Step Vault"
		if slow:
			return "Lazy Vault"
		if depth <= AUTO_NARROW:
			return "Dash Vault" if fast and h >= 0.95 else "Speed Vault"
		if fast:
			return "Dash Vault"
		return "Speed Vault" if depth <= 1.05 else "Thief Vault"
	if fast and h < 1.2:
		return "Dash Vault"
	return "Step Up" if h < 0.75 else "Climb Up"

## SALTO MANTENIDO corriendo: el kong queda preparado y sale solo al llegar al obstáculo (a la
## distancia a la que un atleta se lanza). Soltarlo antes, sin obstáculo, es el DIVE de siempre, que
## también acaba en kong si las manos llegan. Un kong por pulsación.
const KONG_LONG := 1.45                 # fondo desde el que hace falta un doble kong
const KONG_LONG_MAX := 2.7              # más largo: kong y de pie encima
var kong_used := false

func _kong_hold_tick() -> bool:
	if not intent.kong_hold or kong_used or jump_load > 0.0 or stun > 0.0:
		return false
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < t.vault_min_speed:
		return false
	var info := sensor.probe_vault(global_position, hv / spd, spd, MOUNT_MAX_HEIGHT if spd >= t.run_speed * 0.8 else t.vault_max_height, t.vault_min_height)
	if info.is_empty() or float(info.dist) > clampf(spd * 0.3, 1.1, 2.1):
		return false
	var depth: float = info.depth
	vault_pref = "kong_up" if info.mount or depth > KONG_LONG_MAX or (float(info.height) > 1.2 and depth > 1.6) else ("double_kong" if depth >= KONG_LONG else "kong")
	vault_pref_t = 0.2
	kong_used = _try_vault()
	return kong_used

const MOUNT_MAX_HEIGHT := 2.0      # muro para subir de un salto con carrera (kong up)
var force_vault := false        # SALTO junto a una valla fina: vault también parado (pasos de impulso)

## Desde qué parte del esprint se va «a tope»: ahí solo salen pasavallas y reverso (el kong, manteniendo SALTO; los demás, más despacio o pedidos con su gesto).
const A_TOPE := 0.82
const REVERSO_CANTO := 0.22           # m de fondo mínimo para apoyar la mano del reverso
const REVERSO_ALTO := 0.9            # m: desde la cintura ya no se pasa de lado, se pasa con reverso

const REVERSO_CERCA := 1.3           # m de la cadera al muro a los que la mano ya lo toca (con lo que avanza mientras la planta)
var brazo_delante := 1.0             # lo dice el cuerpo: +1 si la mano izquierda va por delante en la zancada, -1 la derecha
var _rev_espera := false
var reverso_t := 0.0                 # > 0: reverso pedido, corriendo los últimos pasos con la mano ya buscando el canto
func _llega_al_reverso(spd: float) -> bool:
	reverso_t = maxf(reverso_t - get_physics_process_delta_time(), 0.0)
	if spd < t.vault_min_speed or intent.move.length() < 0.2:
		reverso_t = 0.0
		return false
	vault_pref = "reverse"
	vault_pref_t = 0.1
	reverso_t = maxf(reverso_t, 0.001)
	var antes := reverso_t
	_rev_espera = false
	if not _try_vault() and not _rev_espera:
		vault_pref = ""
		reverso_t = 0.0
		return false
	if state == State.VAULT: return true
	reverso_t = antes                # sigue acercándose
	return false

func _try_vault() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 0.3 else ObstacleSensor.flat(facing).normalized()
	var gainer := gainer_q > 0.0
	if spd < t.vault_min_speed:
		# Botón VAULT andando hacia el obstáculo: lo pasa despacio. Si aún faltan unos pasos, espera a llegar (antes no hacía nada)
		var andando := vault_buffer > 0.0 and spd > 0.6 and intent.move.length() > 0.2
		if vault_pref == "" and not gainer and not force_vault and not andando:
			return false
		if andando and vault_pref == "":
			var ve := sensor.probe_vault(global_position, dir, 5.0, t.vault_max_height, t.vault_min_height)
			if ve.is_empty():
				return false
			if float(ve.dist) > 0.85:
				vault_buffer = 0.12
				return false
		# Vault dibujado con el gesto andando o parado delante del obstáculo: un par de pasos de
		# impulso y sale igual (antes no hacía nada sin carrera)
		dir = ObstacleSensor.flat(facing).normalized()
		spd = GESTURE_VAULT_SPEED
	var info := sensor.probe_vault(global_position, dir, spd, t.vault_max_height, t.vault_min_height)
	var high_mount := false
	if info.is_empty() and spd >= t.run_speed * 0.8:
		# Muro alto para subir (1,35 – 2 m) con carrera: sube de un salto (kong up) igual que si
		# se pulsa desde más lejos. Antes, pulsado cerca, se agarraba al borde y trepaba; pulsado
		# lejos subía de un salto, y parecía que a veces funcionaba y a veces no
		var hi := sensor.probe_vault(global_position, dir, spd, MOUNT_MAX_HEIGHT, t.vault_min_height)
		if not hi.is_empty() and (hi.mount or float(hi.depth) > LONG_TOP or (vault_pref == "kong_up" and float(hi.depth) >= 0.45)):
			info = hi
			high_mount = true
	if info.is_empty():
		return false
	var h: float = info.height
	var d: float = info.dist
	var depth: float = info.depth
	var top_depth: float = INF if info.mount else depth      # fondo real de la superficie (INF: más de 3,4 m)
	if not info.mount and depth > (KONG_LONG_MAX if vault_pref == "double_kong" else LONG_TOP):
		# Obstáculo muy largo: no se puede pasar entero por encima, se sube arriba
		info.mount = true
		depth = 0.9
	var kind := "Speed Vault"
	var ideal := Vector2(0.25, 1.3)
	var speed_mult := 1.0
	if info.mount and spd > t.sprint_speed * 0.8 and h >= 0.55:
		kind = "Kong Up"              # kong a precisión: cae de pie encima del obstáculo largo
		ideal = Vector2(0.5, 1.9)
		speed_mult = 0.8
	elif info.mount:
		kind = "Step Up" if h < 0.75 else "Climb Up"
		ideal = Vector2(0.1, 1.2)
		speed_mult = 0.75
	elif rad_to_deg(info.approach) > 28.0:
		kind = "Lazy Vault"
		speed_mult = 0.9
	elif spd > t.sprint_speed * 0.8 and depth >= 0.75:
		kind = "Kong Vault"
		ideal = Vector2(0.7, 2.0)
		speed_mult = 1.08
	elif spd > t.sprint_speed * 0.8 and d > 1.1:
		kind = "Dash Vault"
		ideal = Vector2(1.0, 2.2)
	elif spd < t.run_speed * 0.8 or h < 0.55:
		kind = "Step Vault"
		speed_mult = 0.85
		ideal = Vector2(0.15, 1.0)
	# PARKOUR AUTOMÁTICO: el movimiento sale de la forma del obstáculo (barandilla, muro estrecho,
	# caja, caja larga, muro para subir), de su altura, su fondo, el ángulo de llegada y lo que hay
	# detrás. Siempre el mismo movimiento en el mismo obstáculo; los botones/gestos no hacen falta.
	var auto := Settings.parkour_auto and vault_pref == "" and not gainer
	if auto:
		var ak := auto_vault_kind(info, global_position.y)
		kind = String(ak.kind)
		if kind == "Dash Vault" and depth <= AUTO_NARROW and d < DASH_LEJOS:
			ak = {"kind": "Speed Vault", "ideal": Vector2(0.25, 1.8), "mult": 1.0}      # demasiado cerca para subir los pies por delante: de lado
			kind = "Speed Vault"
		ideal = ak.ideal
		speed_mult = float(ak.mult)
		if ak.get("boost", false):
			spd = maxf(spd, 4.2)     # la técnica da el impulso que necesita (pasos de impulso del kong)
		if kind in ["Climb Up", "Step Up"]:
			info.mount = true
	if vault_pref == "" and not gainer and not info.mount and spd > t.sprint_speed * A_TOPE and depth <= LONG_TOP:
		# A TOPE solo los dos pasos que conservan el impulso: pasavallas y, si llega a la cintura, reverso. El kong, manteniendo SALTO (lanzándose de cabeza)
		if kind != "Turn Vault":
			kind = "Speed Vault" if h < REVERSO_ALTO else "Reverse Vault"      # una barandilla no tiene canto donde plantar la mano
			ideal = Vector2(0.25, 2.2)
			speed_mult = 1.0
	# Botón KONG: siempre un kong (nunca otro vault). Sin carrera, los pasos de impulso le dan la
	# velocidad mínima de un kong; en un obstáculo largo o alto apoya las manos y cae encima.
	var kong_family := vault_pref in ["kong", "double_kong", "kash", "kong_up"]
	var kup_len := -1.0
	if (vault_pref == "kong_up" or high_mount) and (info.mount or depth >= 0.45) and h >= 0.4:
		# KONG UP: manos como en un kong y cae de pie encima del obstáculo (no lo pasa). La
		# recepción queda dentro de la superficie de arriba, aunque el muro sea estrecho.
		if not info.mount:
			kup_len = d + clampf(depth * 0.55, 0.28, 0.95)
		info.mount = true
		kind = "Kong Up"
		ideal = Vector2(0.4, 2.0)
		speed_mult = 0.75
		spd = maxf(spd, 4.2)
		if high_mount and not kong_family:
			kind = "Climb Up"              # con un toque se trepa; el kong es solo manteniendo SALTO
	elif kong_family and info.mount:
		if h >= 0.45:
			kind = "Kong Up"
			ideal = Vector2(0.5, 1.9)
			speed_mult = 0.8
			spd = maxf(spd, 4.2)
	elif kong_family:
		spd = maxf(spd, 4.2)
	if vault_pref in ["kong", "kong_up"] and not info.mount:     # KONG UP sin sitio encima: kong
		kind = "Kong Vault"
		ideal = Vector2(0.6, 2.0)
		speed_mult = 1.05
	elif vault_pref == "speed" and not info.mount:
		kind = "Speed Vault"               # pasavallas: de lado con una mano
		ideal = Vector2(0.25, 1.3)
		speed_mult = 1.0
	elif vault_pref == "reverse" and not info.mount:
		kind = "Reverse Vault"             # reverso: entra de espaldas a una mano y media vuelta
		speed_mult = 0.92
	elif vault_pref == "double_kong" and not info.mount:
		# Doble monkey (tres picos): dos apoyos de manos; en un obstáculo corto sale un kong
		kind = "Double Kong" if depth >= 0.9 and _skill("double_kong") else "Kong Vault"
		ideal = Vector2(0.6, 2.0)
		speed_mult = 1.1 if depth >= 0.9 else 1.05
	elif vault_pref == "kash" and not info.mount:
		kind = "Kash Vault"                # kong y, en el aire, paso de piernas tipo pasavallas
		ideal = Vector2(0.6, 2.0)
		speed_mult = 1.05
	elif vault_pref == "thief" and not info.mount:
		kind = "Thief Vault"               # piernas primero, una mano detrás
		ideal = Vector2(0.5, 1.6)
		speed_mult = 0.95
	elif vault_pref == "turn" and not info.mount:
		kind = "Turn Vault"                # dos manos, media vuelta y cae mirando al obstáculo
		ideal = Vector2(0.1, 1.2)
		speed_mult = 0.0
	vault_pref = ""
	# Variantes elegidas con un gesto justo antes del vault (SALTO + deslizar o cruceta):
	#   lateral = Reverse Vault (giro de 360 sobre el obstáculo)
	#   arriba en caja de kong = Double Kong · abajo en caja de kong = Kash Vault
	#   ↖ ↗ en obstáculo estrecho = Thief Vault (paso de ladrón: piernas primero, una mano detrás)
	#   ↙ ↘ = Turn Vault (paso con giro: dos manos, media vuelta y cae mirando al obstáculo, frenado)
	var vdir := flick_buffer if flick_timer > 0.0 else (intent.rot if intent.rot.length() > 0.55 else Vector2.ZERO)
	if auto:
		vdir = Vector2.ZERO          # automático: la técnica la decide el obstáculo
	if vdir != Vector2.ZERO and not info.mount:
		var sec := TouchControls.sector_of(vdir)
		if sec in [0, 4]:
			kind = "Reverse Vault"
			speed_mult = 0.92
		elif kind == "Kong Vault" and sec == 2 and depth >= 1.2 and _skill("double_kong"):
			kind = "Double Kong"
			speed_mult = 1.1
		elif kind == "Kong Vault" and sec == -2:
			kind = "Kash Vault"
			speed_mult = 1.05
		elif sec in [1, 3] and depth < 0.9 and spd > 3.5:
			# Necesita obstáculo estrecho (las piernas pasan por delante de la mano de apoyo) y carrera
			kind = "Thief Vault"
			speed_mult = 0.95
			ideal = Vector2(0.5, 1.6)
		elif sec in [-1, -3] and depth < 1.2:
			kind = "Turn Vault"
			speed_mult = 0.0
			ideal = Vector2(0.1, 1.2)
		if kind in ["Reverse Vault", "Double Kong", "Kash Vault", "Thief Vault", "Turn Vault"]:
			flick_timer = 0.0
	if gainer and not info.mount:
		# Kong gainer: apoyo de kong en cualquier obstáculo (también una valla fina, desde parado)
		kind = "Kong Vault"
		ideal = Vector2(0.15, 2.3)
		speed_mult = 1.0
		flick_timer = 0.0
	# ...salvo que ya esté parado contra el muro (llegó en diagonal o el canto queda lejos): ahí bate ya, no se queda corriendo en el sitio
	var frenado := reverso_t > 0.0 and (is_on_wall() or get_real_velocity().length() < spd * 0.45)
	if kind == "Reverse Vault" and not info.mount and spd > VAULT_LANZADO_V and d > REVERSO_CERCA and not frenado:
		var primera := reverso_t <= 0.0
		if primera: move_and_slide()
		reverso_t = 0.5              # aún no llega con la mano: sigue corriendo hacia el muro y bate al tocarlo
		_rev_espera = true
		return primera               # ya pedido: quien vuelva a pulsar (SALTO o VAULT mantenidos) no para la carrera
	reverso_t = 0.0
	var timing := 1.0
	if d < ideal.x or d > ideal.y:
		timing = 0.6
		speed_mult *= 0.82
	var top_y: float = info.top_y
	var length := d + depth + 0.85
	if info.mount:
		length = d + (0.95 if kind == "Kong Up" else 0.55)
		if kup_len > 0.0:
			length = kup_len
	var exit_speed := maxf(spd * speed_mult, 3.5)
	var mount_exit := exit_speed
	if info.mount and top_depth < INF:
		# Encima de una superficie corta: cae dentro y sale con la velocidad que cabe antes del borde
		var off := minf(length - d, maxf(top_depth * 0.55, 0.28))
		length = d + off
		mount_exit = _stick_speed(top_depth - off, exit_speed)
	# Duración con un mínimo real por técnica: a sprint el paso por encima se veía en un parpadeo
	var duration := clampf(maxf(length / maxf(exit_speed, 4.0) * (1.25 if info.mount else 1.0), float(VAULT_MIN_DUR.get(kind, 0.6))), 0.3, 1.2)
	if kind == "Turn Vault":
		# Apoyo en dos manos y media vuelta: más lento, el cuerpo queda pegado al obstáculo
		length = d + depth + 0.62           # cae a un paso del muro, mirándolo (las rodillas no lo rozan)
		exit_speed = 0.2
		duration = clampf(length / maxf(spd, 3.0) * 1.6, 0.5, 0.8)
	var y0 := global_position.y
	var y1 := top_y + 0.02 if info.mount else maxf(top_y - 0.35, info.land_y + 0.02)
	if not info.mount and kind in ["Kong Vault", "Double Kong", "Kash Vault"]:
		# Kong: las manos empujan hacia abajo y delante; los pies llegan al suelo a un paso y poco
		# de la caja (antes salía a la altura de la caja y volaba ~3 m más a sprint)
		y1 = maxf(top_y - 0.75, info.land_y + 0.02)
		length += 0.5
	var peak := top_y + (0.0 if kind in ["Step Vault", "Step Up", "Climb Up"] else (0.3 if kind == "Double Kong" else 0.14))
	if kind == "Thief Vault":
		peak = top_y + 0.08          # trayectoria baja y rasante
	elif kind == "Reverse Vault" and not info.mount:
		peak = top_y + 0.3      # bombeo: el empujón del brazo lo saca hacia arriba, con aire bajo la cadera          # sentado en el aire: nada roza la tapa una vez que la mano ha empujado
	elif kind == "Turn Vault":
		peak = top_y + 0.32          # cadera alta sobre las manos para girar
	if info.mount:
		peak = top_y + (0.1 if kind == "Kong Up" else 0.12)     # rasante: las piernas van recogidas
	# Kong: las piernas pasan recogidas bajo el pecho (los pies a la altura de la cadera), así que
	# el cuerpo va bajo y rasante sobre las manos, no flotando por encima del obstáculo
	var tucked_pass := kind in ["Kong Vault", "Double Kong", "Kash Vault"] and not gainer
	if tucked_pass:
		peak = top_y - 0.12 if kind != "Double Kong" else top_y + 0.05
	if kind == "Dash Vault" and not info.mount and not gainer:
		peak = top_y - 0.5            # sentado: las piernas van a la altura de la cadera, así que la cadera pasa a un palmo de la tapa
	# KONG PRECISIÓN: al otro lado hay un apoyo (muro, barandilla, bloque) a la altura de la caja y
	# al alcance de un salto de precisión: las manos empujan hacia delante y arriba y el vuelo
	# termina clavado en su borde (en vez de bajar al suelo y chocar con él).
	var kp_target := Vector3.INF
	if not info.mount and not gainer and kind in ["Kong Vault", "Double Kong", "Kash Vault", "Dash Vault"]:
		var far := global_position + dir * (d + depth)
		far.y = top_y
		var e := sensor.find_landing_edge(far, dir, 0.5, KONG_PREC_REACH, 0.6, 0.6)
		if not e.is_empty() and not e.has("blocked") and float(e.dy) > -0.6:
			kp_target = e.pos - dir * 0.08          # a pocos cm del borde: también en un muro fino
			y1 = top_y - 0.3
			length = minf(length, d + depth + 0.15)     # sale justo pasado el borde trasero de la caja
	# A la carrera el paso no frena: en lo que dura se recorren los metros que tocan a esa velocidad, y se cae ya lanzado
	var pisa := false
	var lanzado := false
	if not info.mount and not gainer and kp_target == Vector3.INF and kind in VAULT_LANZADO and hv.length() > VAULT_LANZADO_V:
		lanzado = true
		var pide_l := hv.length() * VAULT_AIRE * duration
		if pide_l > length:
			length += _sitio_tras(dir, d + depth, top_y, float(info.land_y), length - d - depth, minf(pide_l - length, 2.4))
		duration = clampf(length / (hv.length() * VAULT_AIRE), 0.42, duration)
		var tc := (length - d - depth) / hv.length()
		y1 = maxf(float(info.land_y) + 0.02, minf(y1, top_y - 0.1 - 4.9 * tc * tc))
		pisa = y1 < float(info.land_y) + 0.08
	var ctrl := 2.0 * peak - 0.5 * (y0 + y1)
	if not info.mount and kind not in ["Step Vault", "Turn Vault"]:
		ctrl = _clear_ctrl(ctrl, y0, y1, top_y - (0.08 if tucked_pass else (0.58 if kind == "Dash Vault" else (0.5 if kind == "Reverse Vault" else 0.0))), d, depth, length)
	vault = {"kind": kind, "p0": global_position, "dir": dir, "length": length, "duration": duration,
		"y0": y0, "y1": y1, "ctrl": ctrl, "exit_speed": mount_exit if info.mount else exit_speed,
		"mount": info.mount, "jump_queued": false, "flick": Vector2.ZERO, "top_y": top_y,
		"front": d, "depth": depth, "land_y": float(info.land_y), "gainer": gainer and not info.mount,
		"kp_target": kp_target, "pisa": pisa, "lanzado": lanzado, "v0": hv.dot(dir)}
	if not info.mount and not gainer:
		_kong_hands(vault)
	gainer_q = 0.0
	facing = dir
	tricks.reset("vault", spd)
	_set_state(State.VAULT)
	# el primer fotograma ya avanza: si no, el cuerpo se paraba en seco un instante
	state_time = get_physics_process_delta_time()
	global_position = _vault_point(vault_progress())
	_emit_move(kind, timing, {"timing": timing, "height": h})
	return true

## Apoyos de manos de los kong según el fondo del obstáculo. En un muro ancho el kong simple se
## lanza en plancha y apoya las manos en el centro (o hacia el final si es muy largo); el doble
## kong apoya al principio y otra vez cerca del final. Guarda en el vault los apoyos (momento del
## vault y punto exacto sobre el obstáculo) para la animación.
const KONG_HAND_LEAD := 0.55        # las manos van por delante de los pies en la plancha (m)

## Metros libres y con suelo que hay detrás del obstáculo para caer más lejos (hasta `pide`).
const VAULT_LANZADO := ["Speed Vault", "Lazy Vault", "Dash Vault", "Thief Vault", "Reverse Vault", "Step Vault", "Kong Vault", "Kash Vault", "Double Kong"]
const VAULT_LANZADO_V := 3.8
const VAULT_AIRE := 0.95              # avance en el aire respecto a la carrera
func _sitio_tras(dir: Vector3, borde: float, top: float, suelo: float, ya: float, pide: float) -> float:
	var o := global_position + dir * (borde + 0.1)
	var hay := pide
	for y: float in [suelo + 0.35, suelo + 1.0, top + 0.5]:
		var h := sensor.ray(Vector3(o.x, y, o.z), Vector3(o.x, y, o.z) + dir * (ya + pide + 1.0))
		if not h.is_empty(): hay = minf(hay, ObstacleSensor.flat(h.position - o).length() - ya - 1.0)
	while hay > 0.05:
		var q := global_position + dir * (borde + ya + hay)
		var g := sensor.ray(Vector3(q.x, suelo + 0.4, q.z), Vector3(q.x, suelo - 0.3, q.z))
		if not g.is_empty(): break
		hay -= 0.25
	return maxf(hay, 0.0)

## Avance del paso (0..1 del largo): entra con la velocidad que traía y sale con la que va a llevar.
func _vault_avance(s: float) -> float:
	var l := maxf(float(vault.length), 0.1)
	var media := l / maxf(float(vault.duration), 0.05)
	var a := clampf(float(vault.get("v0", media)) / media, 0.55, 1.5)
	var b := clampf(float(vault.get("exit_speed", media)) / media, 0.55, 1.5)
	return (s * s * s - 2.0 * s * s + s) * a + (3.0 - 2.0 * s) * s * s + (s * s * s - s * s) * b

func _kong_hands(v: Dictionary) -> void:
	var kind := String(v.kind)
	var depth: float = v.depth
	var front: float = v.front
	var length: float = v.length
	if kind == "Dash Vault":
		# las manos van al canto cuando la cadera ya lo ha pasado, y empujan por detrás hasta que el cuerpo sale
		var sx := (front + minf(depth * 0.5, 0.35)) / length
		v["hands"] = [["hl", sx + 0.02, sx + 0.17, minf(0.5, 0.35 / maxf(depth, 0.01)), -0.27], ["hr", sx + 0.02, sx + 0.17, minf(0.5, 0.35 / maxf(depth, 0.01)), 0.27]]
		v["hand_exact"] = true
		return
	if kind == "Reverse Vault":
		# la mano se planta en el canto de delante antes de saltar, empuja y ya no vuelve a tocar el muro
		var a := minf(depth * 0.5, 0.24)
		var m0 := clampf((front - 0.62) / length, 0.04, 0.3)
		v["lado"] = brazo_delante          # planta la mano que la zancada ya trae delante; el giro va hacia ese lado
		v["hands"] = [["hl" if brazo_delante > 0.0 else "hr", m0, clampf((front + a) / length, m0 + 0.1, 0.5), a / maxf(depth, 0.01), -0.05 * brazo_delante]]
		v["hand_exact"] = true
		v["bate"] = m0          # los pies dejan el suelo cuando la mano ya está en el muro
		return
	if v.get("lanzado", false) and kind in ["Speed Vault", "Lazy Vault", "Thief Vault"]:
		# la mano toca cuando los hombros llegan, el cuerpo la adelanta y suelta al estirarse el brazo
		var a := minf(depth * 0.5, 0.3)
		var mitad := (front + a - (0.12 if kind != "Thief Vault" else -0.12)) / length
		var medio := maxf(0.24 / length, 0.06)
		v["hands"] = [["hr" if kind == "Thief Vault" else "hl", mitad - medio, mitad + medio, a / maxf(depth, 0.01), 0.17 if kind == "Thief Vault" else -0.17]]
		v["hand_exact"] = true
		return
	var spots := []
	if kind in ["Kong Vault", "Kash Vault"] and depth >= 1.0:
		spots = [0.5 if depth < 1.5 else 0.68]
	elif kind == "Double Kong":
		spots = [0.15, 0.85]
	if spots.is_empty():
		return
	var hands := []
	var first := 1.0
	for a: float in spots:
		var along := front + depth * a
		var mid := clampf((along - KONG_HAND_LEAD) / maxf(length, 0.1), 0.22, 0.72)
		var half := 0.065 if spots.size() > 1 else 0.13     # doble: apoyos cortos con vuelo entre ellos
		var s0 := maxf(mid - half, 0.08)
		first = minf(first, s0)
		for side in [["hl", -0.17], ["hr", 0.17]]:
			hands.append([side[0], s0, mid + half, a, side[1]])
	v["hands"] = hands
	v["hand_exact"] = true
	v["k0"] = first

## DIVE KONG: en el aire (salto con carrera, sin acrobacia), si el obstáculo queda al alcance de
## los brazos (delante y con la parte de arriba entre los pies y la cabeza), se apoya en él en
## plancha y pasa por encima. La distancia se mide desde el despegue hasta el muro: cuanto más
## lejos, más puntos y récord personal. Si no llegas (caes antes o llegas demasiado bajo) no hay kong.
const DIVE_REACH := 0.85            # alcance horizontal de los brazos estirados (m)
const DIVE_MAX_ABOVE := 1.45        # la parte de arriba como mucho a la altura de las manos estiradas
const DIVE_MIN_ABOVE := -0.7        # pasando por encima: las manos aún llegan abajo hasta ~0,7 m

func _try_dive_kong() -> bool:
	if state != State.AIR or tricks.has_rotation() or air_kind not in ["run", "stand", "dive", "fall", "long", "precision"]:
		return false
	var dove := air_kind == "dive"
	if not dove and (vault_pref_t <= 0.0 or vault_pref == "") and (not dk_pedido or air_kind in ["fall", "long", "precision"]):
		return false                 # si ya ha saltado, cae: el parkour es de quien llega corriendo o andando (o de quien pide el vault)
	if dove and dive_libre and vault_pref_t <= 0.0:
		return false                 # va a pasar por encima y rodar
	var turns := roundi(dive_twist / TAU) if dove else 0
	if dove and absf(dive_twist - turns * TAU) > 0.9:
		return false                 # de lado o de espaldas a mitad de giro: las manos no llegan
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < t.vault_min_speed:
		return false
	var dir := hv / spd
	var pos := global_position
	# Parte de arriba del obstáculo justo delante (mirando hacia abajo y adelante): sirve tanto
	# subiendo (pies por debajo del borde) como bajando o pasando por encima (manos hacia abajo)
	var top_y := -INF
	for k in [0.35, 0.65, 0.95, 1.25]:
		var c: Vector3 = pos + dir * float(k)
		var hit := sensor.ray(c + Vector3.UP * (DIVE_MAX_ABOVE + 0.1), c - Vector3.UP * (DIVE_MIN_ABOVE * -1.0 + 0.1))
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.7 and float(hit.position.y) > takeoff_y + 0.4:
			top_y = float(hit.position.y)
			break
	if top_y == -INF:
		return false
	var above := top_y - pos.y
	if above > DIVE_MAX_ABOVE or above < DIVE_MIN_ABOVE:
		return false              # demasiado bajo (no llegan las manos) o pasa muy por encima
	# Cara del obstáculo, profundidad y caída al otro lado (con unos "pies" virtuales bajo el borde)
	var info := sensor.probe_vault(Vector3(pos.x, top_y - 0.6, pos.z), dir, 3.0, 1.0, 0.3)
	if info.is_empty():
		return false
	var d: float = info.dist
	if d > DIVE_REACH:
		return false
	var mount: bool = info.mount
	var depth: float = info.depth
	var top_depth: float = INF if info.mount else depth
	var kup_land := 0.95
	if not mount and vault_pref_t > 0.0 and vault_pref == "kong_up" and depth >= 0.45:
		mount = true                 # KONG UP desde el aire: cae de pie encima (dentro de la superficie)
		kup_land = clampf(depth * 0.55, 0.28, 0.95)
	if not mount and depth > (KONG_LONG_MAX if dove else LONG_TOP):
		mount = true                 # obstáculo muy largo: kong y de pie encima
		depth = 0.9
	var dist := Vector3(global_position.x - takeoff_pos.x, 0.0, global_position.z - takeoff_pos.z).length() + d
	if dist < 0.9:
		return false
	var kind := "Kong Up" if mount else "Dive Kong"
	if not dove and not dk_pedido and (vault_pref_t <= 0.0 or vault_pref == ""):
		# Un toque de SALTO nunca es un kong: llega con las manos y lo pasa con la técnica de ese obstáculo
		if not _pilar_en(dir, 0.3, 1.6, 0.2).is_empty():
			return false                 # un pilar no se pasa: se cae encima
		var inf := info.duplicate()
		inf["height"] = top_y - takeoff_y
		kind = "Climb Up" if mount else String(auto_vault_kind(inf, takeoff_y).kind)
		if kind in ["Climb Up", "Step Up"]:
			mount = true
	var shown := kind
	if not mount and vault_pref_t > 0.0 and DIVE_KIND.has(vault_pref):
		# El vault pedido con su botón (en el suelo, en el salto o durante la plancha) sale al llegar
		kind = DIVE_KIND[vault_pref]
		shown = ("Dive " + kind) if dove else kind
	elif dove and not mount and turns != 0:
		# Giros completos sobre el eje largo antes de apoyar las manos = Vortex Kong
		shown = "Vortex Kong" if absi(turns) == 1 else "%s Vortex Kong" % ["Double", "Triple"][mini(absi(turns), 3) - 2]
	elif dove and not mount and depth >= KONG_LONG:
		kind = "Double Kong"             # de cabeza y el obstáculo es largo: dos apoyos de manos
		shown = kind
	if dove:
		dive_twist = 0.0
	# Técnica: manos a la altura buena (ni rozando con los pies ni con los brazos al límite)
	var timing := 1.0 if above > 0.25 and above < 1.15 else 0.7
	var length := d + (kup_land if mount else depth + 0.85)
	var exit_speed := maxf(spd * 1.04, 4.0)
	var duration := clampf(maxf(length / maxf(exit_speed, 4.0) * (1.15 if mount else 1.0), 0.66 if dove and kind == "Dive Kong" else float(VAULT_MIN_DUR.get(kind, 0.7))), 0.3, 1.1)      # de cabeza llega lanzado: no se frena en el muro
	if mount and top_depth < INF:
		exit_speed = _stick_speed(top_depth - kup_land, exit_speed)    # no se pasa del borde de delante
	var y0 := global_position.y
	var y1: float = top_y + 0.02 if mount else maxf(top_y - 0.35, float(info.land_y) + 0.02)
	# La trayectoria sigue el vuelo que traía (misma velocidad vertical al apoyar las manos) y
	# la cadera pasa por encima del borde
	var ctrl := maxf(y0 + velocity.y * duration * 0.5, 2.0 * (top_y + 0.15 - 0.25 * (y0 + y1)))
	if not mount:
		ctrl = _clear_ctrl(ctrl, y0, y1, top_y, d, depth, length)
	vault = {"kind": kind, "p0": global_position, "dir": dir, "length": length, "duration": duration,
		"y0": y0, "y1": y1, "ctrl": ctrl, "exit_speed": exit_speed,
		"mount": mount, "jump_queued": false, "flick": Vector2.ZERO, "top_y": top_y,
		"front": d, "depth": depth, "distance": dist, "land_y": float(info.land_y), "pitch0": dive_pitch if dove else 0.0}
	if kind == "Double Kong":
		_kong_hands(vault)
	facing = dir
	tricks.reset("vault", spd)
	_set_state(State.VAULT)
	last_dive_kong = dist
	roll_on_land = false
	_emit_move(shown, timing, {"timing": timing, "height": above, "distance": dist, "dive": true,
		"difficulty": 0.4 + 0.25 * dist + 0.5 * absi(turns)})
	return true

var last_dive_kong := 0.0

## SALTO mantenido delante de un muro: el parkour manda sobre el salto. Si a menos de tres metros hay algo que se pasa
## o se sube con las manos y el dive no lo libra por encima, y se sale parado o ya pegado a él, sale el kong (dando
## los pasos que falten) en vez de tirarse de cabeza contra el muro: sin carrera el dive no llega y se estampaba.
func _kong_por_dive() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 1.0 else ObstacleSensor.flat(facing).normalized()
	var w := wish_dir()
	if w.length() > 0.3 and spd <= 1.0:
		dir = w.normalized()
	var info := sensor.probe_vault(global_position, dir, 11.7, MOUNT_MAX_HEIGHT, t.vault_min_height)      # mira 3 m
	if info.is_empty():
		return false
	if spd >= 1.0 and float(info.dist) > 1.4:
		return false                       # con carrera y sitio: el dive llega y sale el Dive Kong al tocar el muro
	if _dive_sobre(dir, clampf(spd * 0.95 + 0.7, DIVE_SPEED_MIN, DIVE_SPEED_MAX)) > 0.0:
		return false                       # bajo y fino: el dive lo pasa limpio por encima
	var depth: float = info.depth
	facing = dir
	vault_pref = "kong_up" if info.mount or depth > KONG_LONG_MAX or (float(info.height) > 1.2 and depth > 1.6) else ("double_kong" if depth >= KONG_LONG else "kong")
	if float(info.height) > t.vault_max_height:
		vault_pref = "kong_up"             # más alto que el pecho: un kong no lo pasa; apoya las manos y cae de pie encima (antes no hacía nada)
	vault_pref_t = 1.3
	if _try_vault():
		return true
	kong_llega_t = 0.9                     # aún lejos: da los pasos que faltan y lo pasa al llegar
	kong_llega_dir = dir
	kong_llega_pref = vault_pref
	return true

var kong_llega_t := 0.0
var kong_llega_dir := Vector3.FORWARD
var kong_llega_pref := ""
func _kong_llega_tick(dt: float) -> bool:
	if kong_llega_t <= 0.0:
		return false
	kong_llega_t -= dt
	var w := wish_dir()
	if w.length() > 0.3 and w.normalized().dot(kong_llega_dir) < 0.2:
		kong_llega_t = 0.0                 # el jugador se va hacia otro lado: se deja
		return false
	var v := maxf(horizontal_velocity().length(), t.run_speed)
	velocity.x = kong_llega_dir.x * v
	velocity.z = kong_llega_dir.z * v
	facing = kong_llega_dir
	vault_pref = kong_llega_pref
	vault_pref_t = 0.2
	if _try_vault():
		kong_llega_t = 0.0
		return true
	return false

## SALTO corriendo hacia algo que se pasa (valla, murete, caja): el paso de parkour (pasavallas, reverso) tiene más alcance que el salto
## que cae encima. Pulsado hasta medio segundo de carrera antes, da los pasos que faltan y lo pasa al llegar. Antes el paso solo salía
## pulsando a menos de 1,5 m (un cuarto de segundo esprintando); desde más lejos saltaba y se quedaba encima, y casi nunca se veía.
## Caer encima sigue estando: parado o andando (salto estático, corto), pulsando desde más lejos, soltando el joystick o tocando
## SALTO otra vez antes de llegar, o SALTO otra vez en el aire.
const PASA_TIEMPO := 0.5
var pasa_t := 0.0
var pasa_dir := Vector3.FORWARD
var _pasa_no := 0
func _pasa_al_llegar(spd: float) -> bool:
	if not Settings.parkour_auto or spd < 3.0 or intent.move.length() < 0.35 or Engine.get_physics_frames() < _pasa_no:
		return false
	var dir := ObstacleSensor.flat(horizontal_velocity()).normalized()
	if wish_dir().normalized().dot(dir) < 0.7:
		return false
	var alcance := clampf(spd * PASA_TIEMPO, 1.6, 3.4)
	var info := sensor.probe_vault(global_position, dir, (alcance - 0.55) / 0.21, t.vault_max_height, t.vault_min_height)
	if info.is_empty() or bool(info.mount) or float(info.depth) > LONG_TOP or float(info.dist) > alcance:
		return false
	if global_position.y - float(info.land_y) > 1.2:
		return false                       # caída al otro lado: eso lo decide quien salta
	pasa_dir = dir
	if _try_vault():
		return true
	pasa_t = 0.9
	return true

func _pasa_tick(dt: float) -> bool:
	if pasa_t <= 0.0:
		return false
	pasa_t -= dt
	var w := wish_dir()
	if w.length() < 0.2 or jump_buffer > 0.0:
		# Suelta el joystick o vuelve a tocar SALTO antes de llegar: no quiere pasarlo, quiere caer encima (equilibrio en la valla)
		pasa_t = 0.0
		_pasa_no = Engine.get_physics_frames() + 30
		jump_buffer = maxf(jump_buffer, 0.12)
		return false
	if w.normalized().dot(pasa_dir) < 0.5:
		pasa_t = 0.0                       # se va hacia otro lado: se deja
		return false
	if _try_vault():
		pasa_t = 0.0
		return true
	return false

## DIVE: despegue de cabeza hacia delante (más lejos y más rasante que un salto).
func _dive() -> void:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 1.0 else ObstacleSensor.flat(facing).normalized()
	var w := wish_dir()
	if w.length() > 0.3 and spd <= 1.0:
		dir = w.normalized()
	# Como un salto de verdad: sale con la velocidad que traes (un poco más por el impulso de
	# piernas) y una parábola normal; no planea ni acelera en el aire
	var hs := clampf(spd * 0.95 + 0.7, DIVE_SPEED_MIN, DIVE_SPEED_MAX)
	# Hacia delante y algo arriba: plancha rasante (la cadera sube ~DIVE_RISE), no un salto completo
	velocity = dir * hs + Vector3.UP * maxf(sqrt(2.0 * _air_gravity_base() * DIVE_RISE), _dive_sobre(dir, hs))
	dive_up = true
	facing = dir
	dive_pitch = 0.0
	dive_twist = 0.0
	dive_twist_dir = 0.0
	dive_twist_stop = INF
	roll_on_land = true                  # sin barra ni muro: manos al suelo y rueda
	jump_buffer = 0.0
	_enter_air("dive")
	_emit_move("Dive", 1.0, {"difficulty": 0.3})

## Impulso para pasar de cabeza por encima de un obstáculo bajo y fino sin tocarlo (0 = no lo hay o no cabe: kong).
func _dive_sobre(dir: Vector3, hs: float) -> float:
	dive_libre = false
	var info := sensor.probe_vault(global_position, dir, 18.0, DIVE_SOBRE, 0.3)
	if info.is_empty() or info.mount:
		return 0.0
	var g := _air_gravity_base()
	var vy := 0.0
	for x: float in [maxf(float(info.dist) - 0.4, 0.05), float(info.dist) + float(info.depth) + 0.4]:
		var s := x / hs
		vy = maxf(vy, (float(info.height) + 0.1) / s + g * s * 0.5)
	if vy * vy / (2.0 * g) > 1.3:
		return 0.0
	dive_libre = true
	return vy

## DIVE en el aire (después de SALTO, al caer de un borde o al acabar un mortal): el cuerpo se
## lanza de cabeza conservando la trayectoria que traía (en el aire no se gana impulso). Desde
## ahí valen el kong / vault de su botón al llegar al muro, agarrar una barra o entrar al agua.
func _dive_in_air() -> bool:
	if state != State.AIR or air_kind == "dive" or tricks.active or buoy_air:
		return false
	var hv := horizontal_velocity()
	var f := ObstacleSensor.flat(facing).normalized()
	if hv.dot(f) < DIVE_AIR_SPEED_MIN:
		hv += f * (DIVE_AIR_SPEED_MIN - hv.dot(f))
	velocity.x = hv.x
	velocity.z = hv.z
	if hv.length() > 0.5:
		facing = hv.normalized()
	dive_pitch = 0.0
	dive_twist = 0.0
	dive_twist_dir = 0.0
	dive_twist_stop = INF
	roll_on_land = true
	dive_up = false
	dive_libre = false
	air_kind = "dive"
	tricks.reset("dive", hv.dot(facing))
	tricks.travel_speed = speed()
	_emit_move("Dive", 1.0, {"difficulty": 0.35, "air": true})
	return true

## DOS RODADAS. De cabeza (DIVE: manos, hombro y espalda; pasa por encima de obstáculos) solo si se pide. Y la de
## AMORTIGUAR, sin botón: al caer de un salto a la carrera o de un desnivel yendo deprisa, primero tocan los pies,
## las piernas ceden y el cuerpo rueda por el hombro para no perder la inercia. No sale si quien juega pide otra cosa (SALTO
## para encadenar, soltar la carrera, salto de precisión) ni si no hay sitio para rodar.
const DIVE_AUTO_V := 5.6              # m/s: carrera de verdad, no un trote
const DIVE_AUTO_SITIO := 4.2          # m de suelo liso que hacen falta por delante
var rueda_pies := false               # rodada de amortiguar: pies, piernas que ceden y hombro
var auto_dive := false                # ya se decidió en este salto

func _cae_rodando() -> bool:
	if velocity.y > -0.5 or tricks.active or buoy_air or buoy_aimed or not air_kind in ["run", "long", "fall"]:
		return false
	var queda := time_to_ground()
	if queda > 0.3 or queda < 0.16:
		return false
	if intent.jump_held or jump_buffer > 0.0 or flick_timer > 0.0 or precision_t > 0.0 or jump_target != Vector3.INF or one_foot_q \
			or grab_buffer > 0.0 or vault_buffer > 0.0:
		return false
	var hv := horizontal_velocity()
	var v := hv.length()
	var cae := global_position + hv * queda
	var suelo := _ground_y_at(cae)
	var baja := peak_y - suelo
	var salto := v >= DIVE_AUTO_V and air_kind != "fall" and takeoff_y - suelo > -0.15 \
			and ObstacleSensor.flat(cae - takeoff_pos).length() > 3.0
	var desnivel := v >= 3.8 and baja > 1.2
	if not (salto or desnivel) or baja > 2.6:       # desde más alto, primero los pies y luego rueda
		return false
	var dir := hv / v
	if wish_dir().dot(dir) < 0.6 or _water_surface_below() > -INF:
		return false
	var sitio := maxf(DIVE_AUTO_SITIO, v * ROLL_PIES + 2.5)       # lo que rueda y unos pasos para ver lo que viene
	for k in [0.8, 1.7, 2.6, 3.4, 4.3, 5.2, 6.1, 7.0, 7.8, sitio]:
		if float(k) > sitio:
			continue
		if absf(_ground_y_at(cae + dir * float(k)) - suelo) > 0.2:
			return false
	for h in [0.35, 1.0]:
		var o := Vector3(cae.x, suelo + float(h), cae.z)
		if not sensor.ray(o, o + dir * sitio).is_empty():
			return false
	return true

## Plancha en el aire: el cuerpo se tumba de cabeza; el morado lo hace girar (vueltas completas).
## Borde que va a agarrar con las manos en un kong desde la plancha (INF = nada delante): las manos lo buscan ya en el vuelo.
var kong_borde := Vector3.INF

func _busca_borde() -> void:
	kong_borde = Vector3.INF
	var hv := horizontal_velocity()
	if dive_libre or hv.length() < t.vault_min_speed or absf(dive_twist - roundf(dive_twist / TAU) * TAU) > 0.9:
		return
	var dir := hv.normalized()
	var pos := global_position
	var cara := sensor.ray(pos + Vector3.UP * 0.1, pos + Vector3.UP * 0.1 + dir * 2.8)
	if cara.is_empty():
		cara = sensor.ray(pos - Vector3.UP * 0.4, pos - Vector3.UP * 0.4 + dir * 2.8)
	if cara.is_empty() or absf((cara.normal as Vector3).y) > 0.4:
		return
	var c: Vector3 = (cara.position as Vector3) + dir * 0.12
	var tapa := sensor.ray(Vector3(c.x, pos.y + DIVE_MAX_ABOVE + 0.1, c.z), Vector3(c.x, pos.y + DIVE_MIN_ABOVE - 0.1, c.z))
	if not tapa.is_empty() and (tapa.normal as Vector3).y > 0.7 and float(tapa.position.y) > takeoff_y + 0.4:
		kong_borde = tapa.position

func _dive_step(dt: float) -> void:
	_busca_borde()
	# El cuerpo sigue la trayectoria (como un saltador de verdad): subiendo va inclinado hacia
	# delante, en lo alto queda horizontal y al caer la cabeza baja para que las manos lleguen
	# primero. No se queda tumbado "volando".
	var hs := horizontal_velocity().length()
	var path := atan2(-velocity.y, maxf(hs, 1.0))
	var want := clampf(PI * 0.5 + path * 0.85, 0.75, DIVE_PITCH_MAX)
	if dive_up:
		want = maxf(want, 1.0)               # arco: sube con el pecho por delante, arriba va horizontal y al caer baja la cabeza
	var rate := (15.0 if dive_up else 9.0) if tricks.air_time < 0.15 else 4.5   # desde el suelo: se tumba ya al despegar (sube poco)
	var surf := _water_surface_below()
	if surf > -INF:
		# Salto al agua de cabeza: de la plancha a vertical (cabeza abajo, brazos por delante) justo
		# a tiempo de entrar en el agua; el giro se reparte en lo que queda de caída
		want = DIVE_WATER_PITCH
		if velocity.y < 0.0:
			var h := maxf(global_position.y - surf, 0.05)
			var vy := -velocity.y
			var t_left := (-vy + sqrt(vy * vy + 2.0 * _air_gravity_base() * h)) / maxf(_air_gravity_base(), 0.1)
			rate = clampf((want - dive_pitch) / maxf(t_left - 0.06, 0.08), 1.5, 9.0)
		else:
			want = maxf(want, DIVE_PITCH)
	elif velocity.y < 0.0 and time_to_ground() < 0.3:
		want = clampf(want, DIVE_LAND_PITCH, DIVE_PITCH_MAX)     # manos al suelo para rodar
	dive_pitch = move_toward(dive_pitch, want, rate * dt)
	var x := intent.twist
	if absf(x) > 0.25:
		dive_twist_dir = signf(x)
		dive_twist += dive_twist_dir * DIVE_TWIST_RATE * clampf(absf(x), 0.45, 1.0) * dt
		dive_twist_stop = INF
	elif dive_twist_dir != 0.0:
		# Al soltar termina la vuelta en curso (nunca queda de lado al llegar)
		if dive_twist_stop == INF:
			var k := dive_twist / TAU
			dive_twist_stop = (ceil(k - 0.02) if dive_twist_dir > 0.0 else floor(k + 0.02)) * TAU
		dive_twist = move_toward(dive_twist, dive_twist_stop, DIVE_TWIST_RATE * dt)
		if is_equal_approx(dive_twist, dive_twist_stop):
			dive_twist_dir = 0.0

## Altura de la superficie del agua justo debajo (o en la trayectoria inmediata); -INF si no hay.
func _water_surface_below() -> float:
	var p := global_position + horizontal_velocity() * 0.25
	for box in water_volumes:
		var top := box.position.y + box.size.y
		if p.y > top and p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z:
			return top
	return -INF

const DIVE_WATER_PITCH := PI            # vertical, cabeza abajo

## Orientación visual de la plancha (de cabeza y girando sobre el eje largo).
func dive_basis() -> Basis:
	return Basis(Vector3.RIGHT, -dive_pitch) * Basis(Vector3.UP, dive_twist)

## BARRAS: saltando hacia/bajo una barra fina a la altura de las manos, el atleta se cuelga.
## Colgado, el joystick hacia delante impulsa el balanceo (como un péndulo: cada vaivén sube
## más), hacia atrás frena; SALTO suelta con el impulso del balanceo (lache, con mortal si se
## pide) y con mucho impulso da la vuelta entera (gigante). AGARRAR suelta y cae.
const BAR_LC := 1.1                      # barra-centro de masas (m): ritmo del péndulo
const BAR_PUMP := 3.2                    # impulso del joystick (rad/s²)
const BAR_DAMP := 0.12
const BAR_TOPE := 0.95                   # rad: con el cuerpo ya casi horizontal no se puede empujar más
var bar_catch_cd := 0.0
var bar_release_t := 0.0
const BAR_RECOGE := 0.45
var cae_barra := false                 # se ha soltado de una barra y no va a otra: cae a dos pies
var toque_pronto := false
var recogido := 0.0                     # cuánto lleva recogidas las piernas tras soltarse de una barra (m)
var reubicado := Vector3.ZERO           # lo que ha saltado el punto de referencia sin moverse el cuerpo

var bar_last_piv := Vector3.INF          # barra de la que se acaba de soltar
var bar_last_axis := Vector3.ZERO

## ¿Es `piv` un punto de la barra de la que se acaba de soltar? (el tiempo de espera tras soltarse
## solo bloquea esa barra: la siguiente se puede agarrar enseguida)
func _is_last_bar(piv: Vector3) -> bool:
	if bar_last_piv == Vector3.INF:
		return true
	var v := piv - bar_last_piv
	var off := v - bar_last_axis * v.dot(bar_last_axis)
	return off.length() < 0.6

## Barra con una pared a menos de 35 cm por detrás o por delante.
func _tubo_en_pared(c: Vector3, dir: Vector3) -> bool:
	for s in [1.0, -1.0]:
		var d := dir * float(s)
		for dy in [0.25, -0.3]:
			var o := c - d * 0.3 + Vector3.UP * float(dy)
			if not sensor.ray(o, o + d * 0.65).is_empty():
				return true
	return false

func _try_bar_catch(wide := false) -> bool:
	var cd := ledge_cooldown > 0.0 or bar_catch_cd > 0.0
	if velocity.y > (7.0 if wide else 3.5) or tricks.upright_error() > deg_to_rad(80.0 if wide else 60.0):
		return false
	var hv := horizontal_velocity()
	var fwd := hv.normalized() if hv.length() > 0.5 else facing
	var pos := global_position
	var h_lo := 1.3 if wide else 1.75      # pulsando: alcanza la barra con los brazos (más baja o más alta)
	var h_hi := 2.75 if wide else 2.55
	# Cada 4 cm (corriendo avanza 10 cm por fotograma: con pasos de 20 cm una barra fina se escapaba)
	# Primero, por donde va; pulsando SALTO o AGARRAR alarga los brazos a los lados: también vale la barra que le pasa al lado
	var puntos: Array[Vector3] = []
	var dd := -0.45 if wide else -0.3
	while dd <= (1.1 if wide else 0.75):
		puntos.append(pos + fwd * dd)
		dd += 0.04
	if wide:
		for gr: float in [30.0, -30.0, 60.0, -60.0, 90.0, -90.0]:
			var la := fwd.rotated(Vector3.UP, deg_to_rad(gr))
			for k in range(3, 22):
				puntos.append(pos + la * (0.04 * k))
	for c: Vector3 in puntos:
		var top := sensor.ray(c + Vector3.UP * (h_hi + 0.15), c + Vector3.UP * (h_lo - 0.1))
		if top.is_empty() or (top.normal as Vector3).y < 0.7:
			continue
		var top_y := float(top.position.y)
		var hh := top_y - pos.y
		if hh < h_lo or hh > h_hi:
			continue
		var bot := sensor.ray(c + Vector3.UP * (h_lo - 0.25), Vector3(c.x, top_y + 0.02, c.z))
		if bot.is_empty() or top_y - float(bot.position.y) > 0.14:
			continue                                   # no es fina: viga o tabla
		# Eje de la barra: hacia donde continúa (a los lados del punto) y libre en perpendicular
		var right := fwd.cross(Vector3.UP).normalized()
		var axis := Vector3.ZERO
		# La barra puede ir en cualquier dirección, no solo cruzada, de frente o a 45°: se prueba cada 5° y vale el centro de los que encajan
		var suma := Vector2.ZERO               # ángulo doble: un eje y su contrario son el mismo
		for ia in 36:
			var an := deg_to_rad(5.0 * ia)
			var ax := right.rotated(Vector3.UP, an)
			if sensor.ray(c + ax * 0.3 + Vector3.UP * (hh + 0.1), c + ax * 0.3 + Vector3.UP * (hh - 0.1)).is_empty() \
				or sensor.ray(c - ax * 0.3 + Vector3.UP * (hh + 0.1), c - ax * 0.3 + Vector3.UP * (hh - 0.1)).is_empty():
				continue
			var perp := ax.cross(Vector3.UP).normalized()
			if sensor.ray(c + perp * 0.2 + Vector3.UP * (hh + 0.1), c + perp * 0.2 + Vector3.UP * (hh - 0.1)).is_empty() \
				and sensor.ray(c - perp * 0.2 + Vector3.UP * (hh + 0.1), c - perp * 0.2 + Vector3.UP * (hh - 0.1)).is_empty():
				suma += Vector2.from_angle(an * 2.0)
		if suma.length() > 0.01:
			axis = right.rotated(Vector3.UP, suma.angle() * 0.5)
		if axis == Vector3.ZERO:
			continue
		var sfwd := axis.cross(Vector3.UP).normalized()
		if sfwd.dot(fwd) < 0.0:
			sfwd = -sfwd
		var piv := Vector3(c.x, top_y, c.z)
		if _tubo_en_pared(piv, sfwd):
			continue                                   # tubería pegada a la pared: no se balancea, se trepa
		if cd and _is_last_bar(piv):
			continue
		var floor_y := sensor.ground_below(piv - Vector3.UP * 0.3)
		if top_y - floor_y < 1.95:
			continue
		var v_f := hv.dot(sfwd)
		hang = {"top_y": top_y, "normal": -sfwd, "wall_point": piv, "can_stand": false, "bar": true,
			"pivot": piv, "axis": axis, "phi": 0.0, "omega": 0.0, "giants": 0, "acc": 0.0}
		# Se cuelga con la inclinación y la velocidad que traía: el cuerpo no salta de golpe debajo de la barra
		var rel := pos - piv
		var phi0 := clampf(atan2(rel.dot(sfwd), maxf(-rel.y, 0.6)), -0.4, 0.4)
		hang.phi = phi0
		hang.omega = clampf((v_f * cos(phi0) + velocity.y * sin(phi0)) / BAR_LC, -4.0, 4.0) * (0.7 if batida_hs > 2.0 else 0.35)      # de parado apenas se mece
		hang.off = pos - (piv + _bar_rot(phi0, sfwd) * Vector3(0, -HANG_REACH, 0))
		global_position = pos
		velocity = Vector3.ZERO
		facing = sfwd
		jump_buffer = 0.0                         # el SALTO que llevó a la barra no la suelta
		vault_buffer = 0.0                        # ni un VAULT o AGARRAR pulsado antes (la soltaban solos)
		grab_buffer = 0.0
		ledge_cooldown = 0.0
		bar_catch_cd = 0.0
		tricks.reset("ledge", 0.0)
		_set_state(State.HANG)
		_emit_move("Bar Catch", 1.0, {"difficulty": 0.4})
		return true
	return false

## Largo del cuerpo colgado (pies-manos): estirado si la barra es alta; en una barra baja (≈2 m)
## encoge las piernas para no tocar el suelo. Guarda en hang.legs cuánto encoge (0..1) para la pose.
func _bar_reach(piv: Vector3) -> float:
	if not hang.has("floor_y"):
		# desde debajo de la barra: mirando desde ella misma, el «suelo» era la propia barra y encogía siempre las piernas
		var ab := sensor.ray(piv - Vector3.UP * 0.25, piv - Vector3.UP * 6.0)
		hang.floor_y = piv.y - 10.0 if ab.is_empty() else float(ab.position.y)
	var r := clampf(piv.y - float(hang.floor_y) - 0.12, 1.25, HANG_REACH)
	hang.legs = clampf((HANG_REACH - r) / 0.75, 0.0, 1.0)
	return r

## Péndulo en la barra: devuelve true si se soltó (estado ya cambiado).
func _bar_swing(dt: float) -> bool:
	if not hang.has("pivot"):
		return false
	if hang.get("mode", "hang") != "hang":
		return _bar_support_tick(dt)
	var piv: Vector3 = hang.pivot
	var fwd: Vector3 = -(hang.normal as Vector3)
	var phi: float = hang.phi
	var om: float = hang.omega
	hang.turn = maxf(float(hang.get("turn", 0.0)) - dt / BAR_TURN_TIME, 0.0)
	hang.turn_cd = maxf(float(hang.get("turn_cd", 0.0)) - dt, 0.0)
	# GIRO (joystick morado o gesto de giro) colgado: medio giro sobre el eje del cuerpo (pirueta);
	# cambia de mano y sigue el balanceo hacia el otro lado
	var giro_req := absf(intent.twist) > 0.6 or intent.rot_flick.x != 0.0 or intent.kick
	if giro_req and float(hang.turn_cd) <= 0.0 and absf(phi) < 2.0 and state_time > 0.15:
		hang.normal = -(hang.normal as Vector3)
		fwd = -fwd
		phi = -phi
		om = -om
		facing = fwd
		hang.turn = 1.0
		hang.turn_cd = BAR_TURN_TIME + 0.25
		_emit_move("Pirouette", 1.0, {"difficulty": 0.5})
	# Joystick ↑ = hacia delante del atleta, ↓ = hacia atrás. Con la cámara de lado (mirando a lo
	# largo de la barra) la dirección de la cámara no dice nada: cuenta el joystick tal cual.
	var m := 0.0
	if intent.move.length() > 0.2:
		var wd := wish_dir()
		wd.y = 0.0
		var cam_dot := wd.normalized().dot(fwd) if wd.length() > 0.01 else 0.0
		m = cam_dot if absf(cam_dot) > 0.5 else clampf(intent.move.y, -1.0, 1.0)
	var alpha := -9.8 / BAR_LC * sin(phi) - BAR_DAMP * om
	if absf(phi) > 0.5 and signf(phi) == signf(om):
		m *= clampf((BAR_TOPE - absf(phi)) / (BAR_TOPE - 0.5), 0.0, 1.0)
	if absf(m) > 0.3:
		# Impulso como un gimnasta: empuja mientras el cuerpo va hacia el lado pedido (cada vaivén
		# crece); quieto, el primer empujón ya lo pone en marcha hacia ese lado
		if absf(om) < 0.25 or signf(om) == signf(m):
			alpha += BAR_PUMP * t.bar_pump_mult * m
		else:
			alpha += BAR_PUMP * t.bar_pump_mult * 0.35 * m
	else:
		alpha -= 0.25 * om                              # sin joystick se va calmando (poco a poco)
	om += alpha * dt
	var nphi := phi + om * dt
	# Barra baja (≈2 m): no da para colgarse con el cuerpo estirado; encoge las piernas (rodillas
	# atrás) lo justo para que los pies no toquen el suelo y se balancea igual
	var reach := _bar_reach(piv)
	# Sin chocar: si el cuerpo fuera a entrar en algo, rebota suave
	var feet := piv + _bar_rot(nphi, fwd) * Vector3(0, -reach, 0)
	var mid := piv + _bar_rot(nphi, fwd) * Vector3(0, -reach * 0.6, 0)
	var below := piv + _bar_rot(nphi, fwd) * Vector3(0, -0.3, 0)          # por debajo de la propia barra
	if not sensor.ray(below, feet).is_empty() or not sensor.ray(mid, feet).is_empty():
		om = -om * 0.3
		nphi = phi
	# Vuelta entera (gigante)
	if absf(nphi) > PI and not _skill("giant"):
		nphi = signf(nphi) * PI * 0.97            # gigante aún bloqueado: llega arriba y vuelve
		om = -om * 0.2
	if absf(nphi) > PI:
		nphi -= signf(nphi) * TAU
		hang.giants = int(hang.giants) + 1
		# Con los pies por delante subiendo = gigante adelante; al revés, gigante atrás
		_emit_move("Giant Swing" if om > 0.0 else "Back Giant", 1.0, {"difficulty": 0.8})
	hang.phi = nphi
	hang.omega = om
	hang.off = (hang.get("off", Vector3.ZERO) as Vector3) * exp(-13.0 * dt)
	global_position = piv + _bar_rot(nphi, fwd) * Vector3(0, -HANG_REACH, 0) + (hang.off as Vector3)
	velocity = Vector3.ZERO
	# Botones de mortal colgado (ADELANTE, ATRÁS, LATERAL): se suelta y hace ese mortal
	var flip_d := Vector2.ZERO
	if intent.flip_press != 99:
		flip_d = TouchControls.sector_dir(intent.flip_press)
	elif intent.flick != Vector2.ZERO:
		flip_d = intent.flick
	if (jump_buffer > 0.0 or flip_d != Vector2.ZERO) and state_time > 0.18:
		jump_buffer = 0.0
		_bar_release(piv, fwd, nphi, om, flip_d)
		return true
	# VAULT colgado: sube por encima de la barra hasta quedar en apoyo (dominada con subida o, con
	# balanceo, kip). Necesita sitio encima de la barra.
	if vault_buffer > 0.0 and state_time > 0.05 and absf(om) < 3.0 and absf(nphi) < 1.3 and _bar_room_above(piv, fwd):
		vault_buffer = 0.0
		var nm := "Muscle Up" if absf(om) < 0.9 else "Bar Kip"
		hang.mode = "up"
		if m < -0.5 and absf(om) < 1.4 and absf(nphi) < 0.5:      # con el joystick atrás: subida de estómago
			nm = "Pullover"
			hang.mode = "pull"
		hang.t = 0.0
		hang.circ = 0.0
		hang.from_phi = nphi
		hang.sup_w = 0.0
		_emit_move(nm, 1.0, {"difficulty": 0.5 if nm == "Muscle Up" else 0.6})
		return false
	if (intent.action_pressed or intent.grab_pressed or vault_buffer > 0.0) and state_time > 0.25:
		vault_buffer = 0.0
		ledge_cooldown = 0.5
		bar_catch_cd = 0.8
		_mark_last_bar()
		velocity = (fwd * cos(nphi) + Vector3.UP * sin(nphi)) * om * BAR_LC
		global_position = piv - Vector3.UP * HANG_REACH
		_enter_air("fall")
		return true
	return false

const BAR_TURN_TIME := 0.32               # pirueta colgado (s)
const BAR_UP_TIME := 0.6                  # dominada hasta el apoyo (s)
const BAR_CAST_TIME := 0.28               # bajada del apoyo al balanceo (s)
const BAR_CAST_PREP := 0.42               # impulso atrás: piernas delante, atrás y arriba antes de caer (s)
const BAR_CORTE_TIME := 0.52              # corte de pierna por encima de la barra (s)
const BAR_MILL_TIME := 0.9               # vuelta al frente en cabalgata (s)
const BAR_VERT_TIME := 0.65               # del impulso a la vertical invertida (s)
const BAR_PULL_TIME := 0.95               # subida de estómago (s)
const BAR_CIRCLE_TIME := 0.85             # vuelta de cadera (s)
const BAR_UNDER_TIME := 0.42              # salida por debajo: hasta soltar (s)
const BAR_SUP_FEET := Vector3(0.0, -0.98, 0.14)   # apoyo: pies respecto a la barra (y, z hacia atrás)

## Posición de salida de la barra: la cápsula (vertical desde los pies) no puede contener la barra
func _bar_safe_pos(piv: Vector3, fwd: Vector3, p: Vector3) -> Vector3:
	var off := ObstacleSensor.flat(p - piv)
	var d := off.length()
	if p.y < piv.y + 0.05 and p.y > piv.y - CAPSULE_HEIGHT - 0.05 and d < CAPSULE_RADIUS + 0.12:
		var away := off.normalized() if d > 0.01 else fwd
		p += away * (CAPSULE_RADIUS + 0.12 - d)
	return p

func _bar_room_above(piv: Vector3, fwd: Vector3) -> bool:
	var c := piv + fwd * -0.15 + Vector3.UP * 0.12
	return sensor.ray(c, c + Vector3.UP * 1.0).is_empty()

## Posición de los pies en apoyo sobre la barra, girada `circ` alrededor de ella (vuelta de cadera)
func _bar_support_pos(piv: Vector3, fwd: Vector3, circ: float) -> Vector3:
	var off := Vector3.UP * BAR_SUP_FEET.y - fwd * BAR_SUP_FEET.z
	return piv + _bar_rot(circ, fwd) * off

## En apoyo sobre la barra (brazos estirados, cadera en la barra) y transiciones:
##   up: dominada desde colgado · support: quieto en apoyo · circle: vuelta de cadera completa ·
##   cast: bajada con impulso al balanceo · under: salida por debajo de la barra (vuela adelante).
## En apoyo: SALTO = salida por debajo (con gesto de mortal, sale en mortal) · ↑ = vuelta de cadera ·
## ↓ = bajada con impulso (balanceo grande) · AGARRAR = bajar a colgado quieto.
## ←/→ = corte de pierna: queda a caballo (cabal). A caballo: ↑ = vuelta al frente (mill) · ↓, ← o → = corte atrás.
## Mientras el impulso atrás sube: SALTO = plantillas (pies a la barra, vuelta por debajo y salida) · VAULT = vertical
## invertida. En la vertical: ↑ = cae por delante · ↓ = cae por detrás, a balanceo grande.
func _bar_support_tick(dt: float) -> bool:
	var piv: Vector3 = hang.pivot
	var fwd: Vector3 = -(hang.normal as Vector3)
	var mode: String = hang.mode
	hang.t = float(hang.get("t", 0.0)) + dt
	var tt: float = hang.t
	velocity = Vector3.ZERO
	var hang_pos := func(ph: float) -> Vector3: return piv + _bar_rot(ph, fwd) * Vector3(0, -HANG_REACH, 0)
	match mode:
		"pull":
			# Vuelta hacia atrás tirando de los brazos: el cuerpo gira con los pies por delante y acaba en apoyo
			var u := clampf(tt / BAR_PULL_TIME, 0.0, 1.0)
			var a := TAU * u * u * (3.0 - 2.0 * u)
			hang.phi = lerpf(float(hang.get("from_phi", 0.0)), 0.0, minf(u * 4.0, 1.0)) + a
			hang.circ = a
			hang.omega = 0.0
			hang.sup_w = smoothstep(0.12, 0.5, u)
			global_position = (hang_pos.call(float(hang.phi)) as Vector3).lerp(_bar_support_pos(piv, fwd, a), float(hang.sup_w))
			if u >= 1.0:
				hang.phi = 0.0
				hang.circ = 0.0
				hang.sup_w = 1.0
				hang.mode = "support"
				hang.t = 0.0
		"up":
			var u := clampf(tt / BAR_UP_TIME, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			var ph := lerpf(float(hang.get("from_phi", 0.0)), 0.0, minf(u * 2.0, 1.0))
			hang.phi = ph
			hang.omega = 0.0
			hang.sup_w = e
			global_position = (hang_pos.call(ph) as Vector3).lerp(_bar_support_pos(piv, fwd, 0.0), e)
			if u >= 1.0:
				hang.mode = "support"
				hang.t = 0.0
		"support":
			hang.sup_w = 1.0
			hang.circ = 0.0
			global_position = _bar_support_pos(piv, fwd, 0.0)
			var mv := clampf(intent.move.y, -1.0, 1.0) if intent.move.length() > 0.3 else 0.0
			if mv < 0.3: hang.vuelta_dada = false          # otra vuelta de cadera: soltar y volver a empujar
			var sfl := TouchControls.sector_dir(intent.flip_press) if intent.flip_press != 99 else intent.flick
			if (jump_buffer > 0.0 or sfl != Vector2.ZERO) and tt > 0.12:
				hang.flip = sfl
				jump_buffer = 0.0
				hang.mode = "under"
				hang.t = 0.0
			elif mv > 0.6 and tt > 0.08 and not hang.get("vuelta_dada", false):
				hang.mode = "circle"
				hang.t = 0.0
				hang.vuelta_dada = true
				_emit_move("Hip Circle", 1.0, {"difficulty": 0.6})
			elif mv > 0.6 and tt > 0.35 and hang.get("vuelta_dada", false):
				# Sigue empujando hacia delante tras la vuelta: quiere seguir su camino, no otra vuelta (antes se quedaba dando
				# vueltas de cadera sin fin hasta tocar SALTO). Sale por debajo hacia delante.
				hang.flip = Vector2.ZERO
				hang.mode = "under"
				hang.t = 0.0
			elif absf(intent.move.x) > 0.6 and absf(intent.move.y) < 0.5 and tt > 0.08:
				hang.mode = "corte"
				hang.t = 0.0
				# la pierna del lado al que apuntas en pantalla, mire hacia donde mire la cámara
				var der := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw)).dot(fwd.cross(Vector3.UP))
				hang.lado = signf(intent.move.x) * (-1.0 if der < -0.3 else 1.0)
				hang.vuelve = false
				_emit_move("Leg Cut", 1.0, {"difficulty": 0.4})
			elif mv < -0.6 and tt > 0.08:
				hang.mode = "cast"
				hang.t = 0.0
				hang.cast_om = 0.0
				_emit_move("Cast", 1.0, {"difficulty": 0.3})
			elif (intent.grab_pressed or intent.action_pressed or vault_buffer > 0.0) and tt > 0.12:
				vault_buffer = 0.0
				hang.mode = "cast"
				hang.t = 0.0
				hang.cast_om = 0.0
				hang.cast_soft = true
		"corte":
			var u := clampf(tt / BAR_CORTE_TIME, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			hang.cab = 1.0 - e if hang.vuelve else e
			hang.sup_w = 1.0
			hang.circ = 0.0
			global_position = _bar_support_pos(piv, fwd, 0.0)
			if u >= 1.0:
				hang.mode = "support" if hang.vuelve else "cabal"
				hang.t = 0.0
		"cabal":
			hang.sup_w = 1.0
			hang.cab = 1.0
			hang.circ = 0.0
			global_position = _bar_support_pos(piv, fwd, 0.0)
			if intent.move.y > 0.6 and tt > 0.04:
				hang.mode = "mill"
				hang.t = 0.0
				_emit_move("Front Stride Circle", 1.0, {"difficulty": 0.7})
			elif (tt > 0.1 and (intent.move.y < -0.6 or absf(intent.move.x) > 0.6)) or (tt > 0.12 and (jump_buffer > 0.0 or vault_buffer > 0.0 or intent.grab_pressed or intent.action_pressed)):
				# SALTO se queda pulsado en la memoria: al volver a apoyo, sale
				if jump_buffer > 0.0:
					jump_buffer = BAR_CORTE_TIME + 0.25
				vault_buffer = 0.0
				hang.mode = "corte"
				hang.t = 0.0
				hang.vuelve = true
				_emit_move("Leg Cut Back", 1.0, {"difficulty": 0.4})
		"mill":
			# Al frente: sube la cadera, la pierna de delante sale larga y el cuerpo gira en bloque alrededor de la barra
			var u := clampf(tt / BAR_MILL_TIME, 0.0, 1.0)
			hang.circ = -TAU * (u - sin(u * TAU) / TAU * 0.55)
			hang.sup_w = 1.0
			global_position = _bar_support_pos(piv, fwd, float(hang.circ))
			if u >= 1.0:
				hang.circ = 0.0
				hang.mode = "cabal"
				hang.t = 0.0
		"vert_up":
			# Los hombros se adelantan, los pies suben por detrás y los hombros se abren hasta la línea recta
			var u := clampf(tt / BAR_VERT_TIME, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - u, 2.2)
			hang.giro = lerpf(float(hang.desde), -PI, e)
			hang.brazo = PI * (1.0 - smoothstep(0.0, 1.0, e))
			global_position = _bar_support_pos(piv, fwd, float(hang.giro)).lerp(hang_pos.call(float(hang.giro)) as Vector3, smoothstep(0.0, 1.0, u))
			if u >= 1.0:
				hang.mode = "vert"
				hang.t = 0.0
				_emit_move("Bar Handstand", 1.0, {"difficulty": 0.8})
		"vert":
			# Equilibrio: el cuerpo no se dobla, corrige desde las muñecas y oscila entero, muy poco
			var osc := (0.028 * sin(tt * 2.6) + 0.016 * sin(tt * 4.3 + 1.0)) * minf(tt * 2.0, 1.0)
			hang.giro = -PI + osc
			hang.brazo = 0.0
			global_position = hang_pos.call(float(hang.giro))
			if tt > 0.25 and (absf(intent.move.y) > 0.6 or jump_buffer > 0.0 or vault_buffer > 0.0 or intent.grab_pressed or tt > 6.0):
				var delante := intent.move.y > 0.6 or jump_buffer > 0.0
				jump_buffer = 0.0
				vault_buffer = 0.0
				hang.erase("brazo")
				hang.mode = "hang"
				hang.sup_w = 0.0
				hang.phi = (PI - 0.05) if delante else (-PI + 0.05)
				hang.omega = -1.1 if delante else 1.1
				state_time = 0.0
		"planta":
			# Plantillas: pies a la barra por fuera de las manos, vuelta por debajo plegado y, al subir, se abre y suelta
			var f := smoothstep(0.0, 1.0, tt / 0.34)
			if tt < 0.34:
				hang.giro = lerpf(float(hang.desde), -2.25 + 0.69, f)
				hang.brazo = lerpf(PI, 1.29, f)
				hang.phi = -2.25
				hang.omega = 1.2
			else:
				hang.omega = minf(float(hang.omega) - 9.8 / 0.8 * sin(float(hang.phi)) * dt, 5.4)
				hang.phi = float(hang.phi) + float(hang.omega) * dt
				f = 1.0 - smoothstep(0.1, 0.95, float(hang.phi))
				hang.giro = float(hang.phi) + 0.69 * f
				hang.brazo = 1.29 * f
			hang.pliegue = f
			var llega := smoothstep(0.0, 1.0, tt / 0.34)            # de la postura del impulso a la del plegado, sin salto
			global_position = _bar_support_pos(piv, fwd, float(hang.giro)).lerp(hang_pos.call(float(hang.phi)) as Vector3, llega)
			if tt > 0.34 and float(hang.phi) > 1.05:
				global_position = _bar_safe_pos(piv, fwd, global_position)
				velocity = fwd * 3.2 + Vector3.UP * 3.0
				ledge_cooldown = 0.45
				bar_catch_cd = 0.6
				_mark_last_bar()
				_enter_air("ledge")
				buoy_air = true
				tricks.takeoff_kind = "ledge"
				_emit_move("Sole Circle Shoot", 1.0, {"difficulty": 0.7})
				return true
		"circle":
			var u := clampf(tt / BAR_CIRCLE_TIME, 0.0, 1.0)
			var e := u - sin(u * TAU) / TAU * 0.35          # arranca y acaba algo más despacio
			hang.circ = e * TAU
			hang.sup_w = 1.0
			global_position = _bar_support_pos(piv, fwd, float(hang.circ))
			if u >= 1.0:
				hang.circ = 0.0
				hang.mode = "support"
				hang.t = 0.0
		"cast":
			# Las piernas van atrás y el cuerpo cae a colgar con impulso (suave con AGARRAR)
			var soft: bool = hang.get("cast_soft", false)
			var prep := 0.0 if soft else BAR_CAST_PREP
			var sube := clampf(tt / BAR_CAST_PREP, 0.0, 1.0) if not soft else 0.0
			if sube > 0.35 and sube < 1.0 and (jump_buffer > 0.0 or vault_buffer > 0.0):
				# Con las piernas subiendo: SALTO = plantillas, VAULT = vertical (si hay sitio encima)
				var vert := vault_buffer > 0.0
				vault_buffer = 0.0
				jump_buffer = 0.0
				if not vert or sensor.ray(piv + Vector3.UP * 0.12, piv + Vector3.UP * 2.1).is_empty():
					hang.desde = float(hang.circ) - BodyRig.BAR_APOYO_INCLINA
					hang.giro = hang.desde
					hang.brazo = PI
					hang.sup_w = 0.0
					hang.mode = "vert_up" if vert else "planta"
					hang.t = 0.0
					return false
			var alza := 0.16 * sin(minf(sube / 0.45, 1.0) * PI) - 0.95 * smoothstep(0.4, 1.0, sube)
			var u := clampf((tt - prep) / BAR_CAST_TIME, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u)
			var ph_end := -0.25 if soft else -1.35
			hang.sup_w = 1.0 - e
			hang.circ = alza
			hang.phi = lerpf(alza, ph_end, e)
			global_position = _bar_support_pos(piv, fwd, alza).lerp(hang_pos.call(float(hang.phi)) as Vector3, e)
			if u >= 1.0:
				hang.mode = "hang"
				hang.sup_w = 0.0
				hang.phi = ph_end
				hang.omega = -0.4 if soft else -1.2
				hang.erase("cast_soft")
				state_time = 0.2
		"under":
			# Salida por debajo: la cadera baja bajo la barra, los pies salen hacia delante y suelta
			var u := clampf(tt / BAR_UNDER_TIME, 0.0, 1.0)
			var e := u * u
			hang.circ = 1.35 * e
			hang.sup_w = 1.0
			global_position = _bar_support_pos(piv, fwd, float(hang.circ))
			if u >= 1.0:
				var fl: Vector2 = hang.get("flip", Vector2.ZERO)
				global_position = _bar_safe_pos(piv, fwd, global_position)
				velocity = fwd * 2.6 + Vector3.UP * 2.4      # salida por debajo: sale hacia delante, sin volar
				ledge_cooldown = 0.45
				bar_catch_cd = 0.6
				_mark_last_bar()
				_enter_air("ledge")
				buoy_air = true
				tricks.takeoff_kind = "ledge"
				_emit_move("Underswing", 1.0, {"difficulty": 0.6})
				if fl != Vector2.ZERO:
					tricks.apply_flick(fl)
				return true
	return false

func _mark_last_bar() -> void:
	if hang.has("pivot"):
		bar_last_piv = hang.pivot
		bar_last_axis = (hang.get("axis", Vector3.RIGHT) as Vector3).normalized()

## Barra fina delante (de `dmin` a `dmax` en `fwd`, a ±0,9 m de altura de la actual): {"pivot"} o {}.
func _find_bar_ahead(piv: Vector3, fwd: Vector3, dmin: float, dmax: float) -> Dictionary:
	var d := dmin
	while d <= dmax:
		var c := piv + fwd * d
		d += 0.05
		var top := sensor.ray(c + Vector3.UP * 0.9, c - Vector3.UP * 0.9)
		if top.is_empty() or (top.normal as Vector3).y < 0.7:
			continue
		var ty := float(top.position.y)
		var bot := sensor.ray(Vector3(c.x, ty - 0.3, c.z), Vector3(c.x, ty + 0.02, c.z))
		if bot.is_empty() or ty - float(bot.position.y) > 0.14:
			return {}                  # lo primero que hay delante no es una barra (muro, valla ancha…)
		return {"pivot": Vector3(c.x, ty, c.z)}
	return {}

## Suelta la barra desde el balanceo. Sin mortal: salto de PRECISIÓN hacia delante (llega más lejos
## cuanto más balanceo lleve y si suelta subiendo hacia delante) y clava la recepción. Con botón de
## mortal: sale más alto y hace ese mortal (adelante viaja hacia delante; atrás, hacia donde vaya
## el balanceo; lateral, hacia delante).
func _bar_release(piv: Vector3, fwd: Vector3, phi: float, om: float, flip_d: Vector2) -> void:
	# Velocidad del cuerpo en lo más bajo del vaivén (energía del balanceo)
	var v_sw := sqrt(om * om * BAR_LC * BAR_LC + 2.0 * 9.8 * BAR_LC * (1.0 - cos(phi)))
	var good := om > 0.3 and phi > 0.2                 # suelta subiendo hacia delante: más lejos
	# Como una persona: al soltarse el cuerpo apenas sube sobre el punto de suelta (el balanceo ya
	# lo ha subido) y avanza 1-3 m. Soltando en lo alto del vaivén ya se está arriba: aún menos impulso.
	var h_sw := BAR_LC * (1.0 - cos(clampf(phi, -PI, PI)))   # altura ganada con el balanceo
	var vf := clampf(0.8 + 0.2 * v_sw, 1.0, 2.6) * (1.1 if good else 1.0)
	var vy := clampf(2.3 - 1.2 * h_sw, 0.9, 2.3)       # tirón de brazos: cuanto más abajo se suelta, más hace falta
	var flip := flip_d != Vector2.ZERO
	# Sale desde la CADERA (el centro de gravedad), donde está de verdad: con los pies por referencia, al enderezarse el cuerpo
	# giraba alrededor de ellos y la cadera corría un metro en dos décimas
	var rel_pos := _bar_safe_pos(piv, fwd, piv + _bar_rot(phi, fwd) * Vector3(0, -(_bar_reach(piv) - 0.95), 0) - Vector3.UP * (0.95 - BAR_RECOGE))
	recogido = BAR_RECOGE                              # al soltarse recoge las piernas: los pies suben, la cadera no
	if flip:
		# Tiempo de vuelo según el balanceo: poco balanceo = un mortal; balanceo grande (soltando
		# arriba) = da para un doble, nunca para un triple (a ~2 vueltas/s haría falta >1,5 s)
		var gy := _ground_y_at(rel_pos)
		var h := clampf(rel_pos.y - gy, 0.0, 3.0) if gy > -INF else 0.5
		var tt := lerpf(0.88, 1.0, clampf(h_sw / 1.1, 0.0, 1.0))      # da para un doble sin subir mucho
		vy = clampf(9.81 * tt * 0.5 - h / tt, 2.0, 4.2)
		vf = clampf(1.0 + 0.2 * v_sw, 1.0, 2.6)
		if flip_d.y < -0.5 and om < -0.5:
			vf = -clampf(1.0 + 0.2 * v_sw, 1.0, 2.4)   # mortal atrás con el balanceo hacia atrás: viaja atrás
	# La cadera sale por detrás de donde iban los pies: el impulso del balanceo cubre esa diferencia y se cae en el mismo sitio
	var suelo_b := _ground_y_at(rel_pos)
	var cae := clampf(rel_pos.y - suelo_b, 0.0, 3.0) if suelo_b > -INF else 0.5
	var vuelo := (vy + sqrt(vy * vy + 2.0 * 9.81 * cae)) / 9.81
	vf += 0.95 * sin(clampf(phi, -PI * 0.5, PI * 0.5)) / maxf(vuelo, 0.45)
	velocity = fwd * vf + Vector3.UP * vy
	if not flip:
		# Lache a otra barra delante: si está al alcance del balanceo (de 3 m con poco impulso
		# a 3,8 m con mucho), el vuelo va a que las manos lleguen a ella y se agarre
		var reach := lerpf(3.0, 3.8, clampf((v_sw - 3.0) / 2.5, 0.0, 1.0))
		var nb := _find_bar_ahead(piv, fwd, 0.9, reach)
		if not nb.is_empty():
			var tgt: Vector3 = nb.pivot - fwd * 0.2 - Vector3.UP * (HANG_REACH - 0.05)
			var dist := ObstacleSensor.flat(tgt - rel_pos).length()
			var b := _ballistic(dist, tgt.y - rel_pos.y, clampf(2.0 + 0.3 * dist, 2.4, 3.4))
			velocity = fwd * float(b[1]) + Vector3.UP * float(b[0])
		cae_barra = nb.is_empty()
	# Sale desde donde está (sin saltos de posición); solo si la cápsula quedara dentro de la barra
	# (cuerpo casi invertido) se aparta lo justo
	# Colgado, el cuerpo se mueve con el balanceo sin mirar paredes: si la barra está pegada a un muro, el punto de suelta
	# podía quedar dentro de él o al otro lado, y salía atravesándolo. Desde la vertical de la barra hasta ese punto no
	# puede haber pared: si la hay, se suelta delante de ella y sin velocidad hacia dentro
	var plomo := Vector3(piv.x, rel_pos.y, piv.z)
	var va := ObstacleSensor.flat(rel_pos - plomo)
	if va.length() > 0.02:
		var vd := va.normalized()
		for dy: float in [0.0, 0.45, -0.3]:
			var hw := sensor.ray(plomo + Vector3.UP * dy, rel_pos + Vector3.UP * dy + vd * 0.32)
			if hw.is_empty() or absf((hw.normal as Vector3).y) > 0.5:
				continue
			var cabe := maxf(ObstacleSensor.flat((hw.position as Vector3) - plomo).length() - 0.32, 0.0)
			if cabe < va.length():
				rel_pos = plomo + vd * cabe
				va = vd * cabe
			var nw := ObstacleSensor.flat(hw.normal).normalized()
			var hacia := velocity.dot(-nw)
			if hacia > 0.0:
				velocity += nw * hacia
	reubicado += rel_pos - global_position             # (cambia la referencia, no el cuerpo: la malla lo descuenta)
	global_position = rel_pos
	_mark_last_bar()
	ledge_cooldown = 0.45
	bar_catch_cd = 0.6
	facing = fwd
	_enter_air("ledge" if flip else "precision")
	bar_release_t = 0.45
	buoy_air = true                                    # el balanceo da el vuelo (tope de 2 m, como la boya)
	tricks.takeoff_kind = "ledge"
	var diff := clampf(0.4 + v_sw * 0.1, 0.4, 1.0)
	if flip:
		_emit_move("Fly Away", 1.0, {"difficulty": diff})
		tricks.apply_flick(flip_d)
		tricks.max_flips = 2                           # desde una barra a 2 m: doble como mucho, nunca triple
		mad_stage = 2
		# El balanceo ya lleva el cuerpo inclinado: el mortal sigue desde ese ángulo (no se endereza
		# primero para empezar a girar desde cero, que lo hacía lento)
		var pd := int(tricks.dir.get("pitch", 0))
		if pd != 0 and signf(phi) == float(pd):
			tricks.total.pitch = float(pd) * minf(absf(phi), 1.1)
	else:
		precision_t = 2.0                              # recepción de precisión: clava sin pasos
		_emit_move("Lache", 1.0, {"difficulty": diff})

## Barandilla o valla fina delante (o al lado, hacia donde se empuja): SALTO sube encima de ella
## y queda de pie en equilibrio. Corriendo muy rápido sigue pasándola (y VAULT la pasa siempre).
func _try_rail_hop(only_find := false) -> bool:
	# SALTO hacia una valla fina: salto guiado que cae de pie encima de ella. Parado desde 0,2-3 m;
	# corriendo llega más lejos (hasta ~4,6 m a tope), como una precisión a la valla.
	# only_find: solo comprueba si hay una valla fina pegada delante (no salta).
	var spd := horizontal_velocity().length()
	# (pegado = pasarla con parkour: hasta 1,3 m trotando y 1,9 m a sprint, que se llega antes)
	var reach := lerpf(1.3, 1.9, clampf((spd - 3.0) / 4.0, 0.0, 1.0)) if only_find else lerpf(3.0, 4.2, clampf((spd - 2.0) / 4.5, 0.0, 1.0))
	var dirs: Array[Vector3] = []
	var wd := wish_dir()
	wd.y = 0.0
	if intent.move.length() > 0.2 and wd.length() > 0.01:
		dirs.append(wd.normalized())
	var ff := ObstacleSensor.flat(facing).normalized()
	if dirs.is_empty():
		dirs.append(ff)                        # si se empuja hacia otro lado, manda el joystick
	for dir in dirs:
		var f := _find_rail(global_position, dir, 0.15, reach, 0.3, 1.45)
		if f.is_empty():
			continue
		if only_find:
			return true
		if _start_rail_hop(f, 0.25):
			return true
	return false

## Valla fina en la dirección `dir` desde `from` (los pies), a d0-d1 m y con la parte de arriba de
## dy_lo a dy_hi sobre los pies. Barrido de rayos verticales cada 4 cm (una valla de 6 cm no se
## escapa) que sirve con vallas giradas en cualquier ángulo. `skip`: valla en la que ya se está.
## Devuelve {"to": punto de llegada encima, "r": la valla} o {}.
func _find_rail(from: Vector3, dir: Vector3, d0: float, d1: float, dy_lo: float, dy_hi: float, skip := {}) -> Dictionary:
	var y0 := from.y
	var d := d0
	while d <= d1:
		var q := from + dir * d
		d += 0.04
		var h := sensor.ray(Vector3(q.x, y0 + dy_hi + 0.3, q.z), Vector3(q.x, y0 + dy_lo - 0.1, q.z))
		if h.is_empty() or (h.normal as Vector3).y < 0.7:
			continue
		var top_y := float(h.position.y)
		var dy := top_y - y0
		if dy < dy_lo or dy > dy_hi:
			continue
		var r := _rail_from_top(h.position)
		if r.is_empty():
			continue
		var ax: Vector3 = r.axis
		if absf(ax.dot(dir)) > 0.8:
			continue                               # va a lo largo de la valla, no hacia ella
		if not skip.is_empty():
			var rel: Vector3 = (r.a as Vector3) - (skip.a as Vector3)
			rel.y = 0.0
			var sa: Vector3 = skip.axis
			if (rel - sa * rel.dot(sa)).length() < 0.25:
				continue                           # es la misma valla
		var a: Vector3 = r.a
		var sp := clampf((Vector3(q.x, top_y, q.z) - a).dot(ax), float(r.s0) + 0.25, float(r.s1) - 0.25)
		var to := a + ax * sp
		if not sensor.ray(to + Vector3.UP * 0.1, to + Vector3.UP * 1.7).is_empty():
			continue                               # sin sitio para el cuerpo encima
		# Nada en medio (una pared entre el atleta y la valla)
		var fr := from + dir * 0.45 + Vector3.UP * maxf(1.0, dy + 0.6)
		if not sensor.ray(fr, to + Vector3.UP * 0.35).is_empty():
			continue
		return {"to": to, "r": r}
	return {}

## Salto hasta encima de la valla encontrada con _find_rail: flexión, impulso y vuelo libre.
func _start_rail_hop(f: Dictionary, _arc0: float) -> bool:
	var ax: Vector3 = (f.r as Dictionary).axis
	var into := ax.cross(Vector3.UP).normalized()
	if into.dot((f.to as Vector3) - global_position) < 0.0:
		into = -into
	return _start_hop(f.to, f.r, into)

## Salto de precisión de verdad: velocidad de salida que alcanza una persona y parábola con la
## gravedad del juego (antes iba guiado por una curva y parecía volar solo). Si no llega con un salto
## humano, no hay salto. Parado, primero flexiona las piernas.
const HOP_LOAD := 0.13                  # s de flexión antes de saltar (parado)
const HOP_HS := 3.5                     # m/s hacia delante de un salto a pies juntos
var hop_q := {}

func _start_hop(to: Vector3, r: Dictionary, face: Vector3, canto := 0.0) -> bool:
	var g := _air_gravity_base()
	var d := ObstacleSensor.flat(to - global_position).length()
	var dy := to.y - global_position.y
	var spd := speed()
	var hmax := maxf(HOP_HS, spd * 1.02)
	var vy := sqrt(2.0 * g * (maxf(dy, 0.0) + 0.14 + 0.02 * d))
	var vmax := t.max_jump_velocity()
	var tt := 0.0
	while true:
		tt = (vy + sqrt(maxf(vy * vy - 2.0 * g * dy, 0.0))) / g
		if d / tt <= hmax:
			break
		vy += 0.08
		if vy > vmax:
			return false
	# Subiendo desde cerca, los pies tienen que ir ya por encima al llegar al canto (canto = del centro al borde)
	while canto > 0.0 and dy > 0.0:
		tt = (vy + sqrt(maxf(vy * vy - 2.0 * g * dy, 0.0))) / g
		var tc := tt * clampf((d - canto - 0.12) / maxf(d, 0.01), 0.12, 1.0)
		if vy * tc - 0.5 * g * tc * tc >= dy + 0.03 or vy > vmax:
			break
		vy += 0.06
	if vy > vmax:
		return false
	hop_q = {"to": to, "rail": r, "vy": vy, "dur": tt, "g": g, "face": face, "canto": canto > 0.0 and dy > 0.0}
	batida_hs = spd
	if spd < 2.0:
		jump_load = lerpf(HOP_LOAD, 0.07, clampf(spd - 0.5, 0.0, 1.0))      # ya andando casi no se para a flexionar
		jump_load_total = jump_load
		jump_load_kind = "stand"
		batida_uno = salto_pies == 1 and jump_flip == "jump"
		if batida_uno:
			zancada.pierna = zancada._de_apoyo()
			zancada.tipo = "larga"
	else:
		_launch_hop()
	return true

func _launch_hop() -> void:
	var h := hop_q
	hop_q = {}
	jump_load = 0.0
	rail = {}
	h["from"] = global_position
	h["t"] = 0.0
	rail_hop = h
	# Sale con la velocidad y el rumbo que traía y los va corrigiendo en el aire: ni acelerón ni quiebro al despegar
	var media := ObstacleSensor.flat((h.to as Vector3) - global_position) / float(h.dur)
	h["v0"] = media + (horizontal_velocity() - media).limit_length(media.length() * (0.15 if h.get("canto", false) else 0.45)) if batida_hs > 0.8 else media
	velocity = (h.v0 as Vector3) + Vector3.UP * float(h.vy)
	var corre: bool = salto_pies != 2 and speed() > 3.0 and batida_hs > 3.0 or salto_pies == 1 or h.get("longi", false)
	_enter_air("precision")
	if corre:
		air_kind = "long"                       # corriendo: longi con batida a un pie; parado, a pies juntos
	if mad_stage == 1 and mad_axis != 99:
		_apply_jump_flick(TouchControls.sector_dir(mad_axis))     # mortal pulsado a la vez que SALTO: sale ya
		mad_stage = 2

## Segundos que faltan para bajar a la altura `y` con el impulso que lleva (0 si no llega).
func _tiempo_a(y: float) -> float:
	var g := _air_gravity_base()
	var disc := velocity.y * velocity.y - 2.0 * g * (y - global_position.y)
	return (velocity.y + sqrt(disc)) / g if disc > 0.0 else 0.0

## Mortal pedido durante un salto de precisión (de columna a columna, a un poste, a una valla): deja de ser un salto
## guiado y pasa a vuelo libre con el mortal girando de verdad, apuntado al mismo sitio. (Antes el salto guiado no
## movía el giro: el atleta cruzaba el hueco congelado en la postura de despegue.) Si ya no hay tiempo para una vuelta,
## el mortal queda pedido y sale nada más recepcionar.
const MORTAL_SALTO_T := 0.62            # s de vuelo que busca para una vuelta
const MORTAL_SALTO_MIN := 0.42          # con menos no cabe
const MORTAL_SALTO_VY := 1.3            # lo que puede sumar el lanzamiento de brazos
func _mortal_en_salto() -> bool:
	if not tricks.active:
		return false
	var h := rail_hop
	var to: Vector3 = h.to
	var g := _air_gravity_base()
	var dy := to.y - global_position.y
	var queda := float(h.dur) - float(h.t)
	var vy := velocity.y
	if queda < MORTAL_SALTO_T and float(h.t) < 0.3:
		vy = minf(minf(dy / MORTAL_SALTO_T + 0.5 * g * MORTAL_SALTO_T, vy + MORTAL_SALTO_VY), t.max_jump_velocity())
	var disc := vy * vy - 2.0 * g * dy
	var tt := (vy + sqrt(disc)) / g if disc > 0.0 else 0.0
	if tt < MORTAL_SALTO_MIN:
		tricks.reset()
		air_side_t = 0.0
		land_flip_q = mad_axis
		land_flip_t = queda + 0.2
		mad_stage = 0
		return false
	rail_hop = {}
	velocity.y = maxf(vy, velocity.y)
	air_kind = "stand"
	jump_target = Vector3.INF
	_apunta_mortal(to, tt)
	return true

## Lleva el mortal en curso a caer de pie en `to` dentro de `tt` segundos.
func _apunta_mortal(to: Vector3, tt: float) -> void:
	var hv := ObstacleSensor.flat(to - global_position) / maxf(tt, 0.1)
	velocity.x = hv.x
	velocity.z = hv.z
	jump_hs = hv.length()
	tricks.travel_speed = maxf(tricks.travel_speed, jump_hs)
	flip_to = to
	buoy_aimed = true
	rail_aim_y = to.y
	precision_t = 2.0                              # recepción de precisión: clava sin pasos

## Apoyo pequeño al otro lado de un hueco (columna en pie o tumbada, tambor, pilar, bloque de hasta 1,7 m) hacia el
## que va el mortal, de -2 a +0,7 m de altura. Prueba también un poco a los lados: con el pulgar no se apunta al grado.
func _apoyo_mortal(dir: Vector3, y0: float, solo_curvo := false) -> Vector3:
	for ang: float in [0.0, 0.14, -0.14, 0.28, -0.28]:
		var u := dir.rotated(Vector3.UP, ang)
		var hueco := false
		var d := 0.3
		while d <= 4.4:
			var q := global_position + u * d
			d += 0.1
			var h := sensor.ray(Vector3(q.x, y0 + 1.2, q.z), Vector3(q.x, y0 - 2.1, q.z))
			var y := float(h.position.y) if not h.is_empty() else -INF
			if not hueco:
				hueco = y < y0 - 0.3
				if not hueco:
					continue
			if y == -INF or y > y0 + 0.75 or (h.normal as Vector3).y < 0.55:
				continue
			var c := _centro_apoyo(Vector3(q.x, y, q.z), u)
			if c != Vector3.INF and (not solo_curvo or _es_curvo(c, u)) and not _va_a_otra_cosa(c, dir):
				return c
	return Vector3.INF

## ¿Es el lomo de un cilindro tumbado (fuste, tubo, tronco)?
func _es_curvo(c: Vector3, u: Vector3) -> bool:
	for v: Vector3 in [u, Vector3.UP.cross(u).normalized()]:
		var a := sensor.ray(c + v * 0.24 + Vector3.UP * 0.4, c + v * 0.24 - Vector3.UP * 0.35)
		var b := sensor.ray(c - v * 0.24 + Vector3.UP * 0.4, c - v * 0.24 - Vector3.UP * 0.35)
		if not a.is_empty() and not b.is_empty() and (a.normal as Vector3).y < 0.985 and (b.normal as Vector3).y < 0.985 \
				and (a.normal as Vector3).dot(b.normal) < 0.97:
			return true
	return false

## Centro de la parte de arriba de un apoyo pequeño y aislado (también curvo, como un fuste tumbado) que se toca en `p`
## yendo hacia `u`. INF si es suelo corrido, si no cabe el cuerpo encima o si es demasiado estrecho.
func _centro_apoyo(p: Vector3, u: Vector3) -> Vector3:
	var alto := func(q: Vector3) -> float:
		var h := sensor.ray(Vector3(q.x, p.y + 0.9, q.z), Vector3(q.x, p.y - 0.35, q.z))
		return float(h.position.y) if not h.is_empty() else -INF
	# sube hasta lo más alto (se llega por el flanco de un cilindro)
	var c := p
	for i in 14:
		var n := p + u * (0.08 * i)
		var y: float = alto.call(n)
		if y == -INF:
			break
		if y > c.y + 0.004:
			c = Vector3(n.x, y, n.z)
	var lado := Vector3.UP.cross(u).normalized()
	for ej: Vector3 in [u, lado, u]:
		var e := [0.0, 0.0]
		for k in 2:
			var sg := 1.0 if k == 0 else -1.0
			while e[k] < 1.8:
				var y: float = alto.call(c + ej * (sg * (e[k] + 0.06)))
				if y == -INF or absf(y - c.y) > 0.13:
					break
				e[k] += 0.06
		var ancho: float = e[0] + e[1]
		if ej == u and ancho > 1.7 or ancho < 0.24:
			return Vector3.INF
		if ancho <= 1.7:
			c += ej * (e[0] - e[1]) * 0.5
		elif minf(e[0], e[1]) < 0.35:
			c += ej * (0.35 - e[0] if e[0] < e[1] else e[1] - 0.35) * -1.0   # largo (fuste de través): lejos de la punta
		c.y = alto.call(c)
		if c.y == -INF:
			return Vector3.INF
	# tiene que caer a los lados (si no, es un resalte del suelo)
	var y1: float = sensor.ground_below(c + u * 1.1 + Vector3.UP * 0.4, 4.0)
	if y1 > c.y - 0.25 or not sensor.ray(c + Vector3.UP * 0.15, c + Vector3.UP * 1.7).is_empty():
		return Vector3.INF
	return c

## Mortal hacia una valla, barandilla o barra delante (a 0,7-3,6 m, de -0,5 a +1,3 m de altura):
## el vuelo se ajusta para caer de pie encima de ella (como apuntar la recepción); al tocarla,
## _try_rail_land deja al atleta en equilibrio. Sin valla delante no cambia nada.
func _aim_flip_at_rail() -> bool:
	var hv := horizontal_velocity()
	var dir := ObstacleSensor.flat(hv).normalized() if hv.length() > 0.4 else ObstacleSensor.flat(facing).normalized()
	var wd := wish_dir()
	wd.y = 0.0
	if intent.move.length() > 0.3 and wd.length() > 0.01:
		dir = wd.normalized()
	var y0 := takeoff_y
	var g := _air_gravity_base()
	# Columna, tambor o bloque al otro lado de un hueco: cae de pie en su centro
	var ap := dir
	if intent.move.length() <= 0.3 and tricks.style in ["back", "double_back"]:
		ap = -ObstacleSensor.flat(facing).normalized()          # sin joystick, el mortal atrás va hacia atrás
	var ce := _apoyo_mortal(ap, y0)
	if ce != Vector3.INF:
		var ft := _tiempo_a(ce.y)
		if ft > 0.35 and ObstacleSensor.flat(ce - global_position).length() / ft <= 5.6:
			_apunta_mortal(ce, ft)
			return true
	var d := 0.15 if intent.move.length() > 0.3 else 0.7
	var gap_seen := false
	while d <= 3.6:
		var q := Vector3(global_position.x, 0.0, global_position.z) + dir * d
		d += 0.04                                  # (una valla de 6 cm no se escapa entre dos rayos)
		var h := sensor.ray(Vector3(q.x, y0 + 1.9, q.z), Vector3(q.x, y0 - 0.6, q.z))
		if h.is_empty() or float(h.position.y) < y0 - 0.25:
			gap_seen = true                        # hueco (más bajo que el despegue) entre medias
		if h.is_empty() or (h.normal as Vector3).y < 0.7:
			continue
		var top_y := float(h.position.y)
		var dy := top_y - y0
		if gap_seen and absf(dy) < 0.35:
			# Murito estrecho a la misma altura al otro lado del hueco (de murito a murito): el
			# mortal cae de pie en el centro de su parte de arriba
			var nt := _narrow_top(Vector3(q.x, top_y, q.z), dir)
			if not nt.is_empty():
				return _aim_flip_land(nt.to as Vector3, top_y, g)
		if dy < -0.5 or dy > 1.3 or absf(dy) < 0.25:
			continue
		var r := _rail_from_top(h.position)
		if r.is_empty():
			continue
		var ax: Vector3 = r.axis
		if absf(ax.dot(dir)) > 0.6:
			continue                               # va a lo largo de la valla, no hacia ella
		var a: Vector3 = r.a
		var sp := clampf((Vector3(q.x, top_y, q.z) - a).dot(ax), float(r.s0) + 0.25, float(r.s1) - 0.25)
		var to := a + ax * sp
		if not sensor.ray(to + Vector3.UP * 0.1, to + Vector3.UP * 1.7).is_empty():
			continue
		# Tiempo hasta bajar a la altura de la valla (en la bajada) con el impulso de este salto
		var py := global_position.y
		var vy := velocity.y
		var dist := ObstacleSensor.flat(to - global_position).length()
		var to_dir := ObstacleSensor.flat(to - global_position).normalized()
		if intent.move.length() > 0.3:
			# Con el joystick empujado el mortal PASA la valla y cae al otro lado (sin joystick cae
			# encima, en equilibrio): sube lo justo para que los pies pasen por encima y avanza
			var clear_y := top_y + 0.4
			var vy_c := maxf(vy, sqrt(maxf(2.0 * g * (clear_y + 0.1 - py), 0.0)))
			if vy_c > t.max_jump_velocity() * 1.08:
				return false
			var disc_c := vy_c * vy_c - 2.0 * g * (clear_y - py)
			if disc_c <= 0.0:
				return false
			var tc := (vy_c + sqrt(disc_c)) / g             # bajando, todavía por encima de la valla
			var hs_c := maxf(maxf((dist + 0.45) / maxf(tc, 0.1), 2.0), minf(horizontal_velocity().length(), 6.5))
			if hs_c > 6.5:
				return false
			velocity.y = vy_c
			velocity.x = to_dir.x * hs_c
			velocity.z = to_dir.z * hs_c
			jump_hs = hs_c
			tricks.travel_speed = maxf(tricks.travel_speed, hs_c)
			rail_clear_v = to_dir * hs_c
			rail_clear_p = to
			return true
		var disc := vy * vy - 2.0 * g * (top_y - py)
		if disc <= 0.0:
			return false                           # no llega tan alto: mortal normal
		var tt := (vy + sqrt(disc)) / g
		var hs := dist / maxf(tt, 0.1)
		if hs > 6.5:
			return false
		velocity.x = to_dir.x * hs
		velocity.z = to_dir.z * hs
		jump_hs = hs
		buoy_aimed = true
		rail_aim_y = top_y
		return true
	return false

## Parte de arriba estrecha (murito de 15-90 cm de fondo en la dirección del salto, al menos 60 cm
## de largo) en `p`: devuelve {"to": su centro} o {}.
func _narrow_top(p: Vector3, dir: Vector3) -> Dictionary:
	var top_y := p.y
	var has := func(q: Vector3) -> bool:
		var h := sensor.ray(Vector3(q.x, top_y + 0.3, q.z), Vector3(q.x, top_y - 0.15, q.z))
		return not h.is_empty() and absf(float(h.position.y) - top_y) < 0.08
	var ef := 0.0
	while ef < 0.95 and has.call(p + dir * (ef + 0.05)):
		ef += 0.05
	var eb := 0.0
	while eb < 0.95 and has.call(p - dir * (eb + 0.05)):
		eb += 0.05
	var depth := ef + eb
	if depth < 0.15 or depth > 0.9:
		return {}
	var c := p + dir * (ef - eb) * 0.5
	var side := Vector3.UP.cross(dir).normalized()
	if not (has.call(c + side * 0.3) and has.call(c - side * 0.3)):
		return {}
	if not sensor.ray(c + Vector3.UP * 0.1, c + Vector3.UP * 1.7).is_empty():
		return {}
	return {"to": c}

## Ajusta el vuelo del mortal en curso para caer de pie en `to` (a la altura top_y), en la bajada.
func _aim_flip_land(to: Vector3, top_y: float, g: float) -> bool:
	var py := global_position.y
	var vy := velocity.y
	var disc := vy * vy - 2.0 * g * (top_y - py)
	if disc <= 0.0:
		return false
	var tt := (vy + sqrt(disc)) / g
	var dist := ObstacleSensor.flat(to - global_position).length()
	var to_dir := ObstacleSensor.flat(to - global_position).normalized()
	var hs := dist / maxf(tt, 0.1)
	if hs > 6.5:
		return false
	velocity.x = to_dir.x * hs
	velocity.z = to_dir.z * hs
	jump_hs = hs
	tricks.travel_speed = maxf(tricks.travel_speed, hs)
	buoy_aimed = true
	rail_aim_y = top_y
	precision_t = 2.0                              # recepción de precisión: clava sin pasos
	return true

## PILAR: resto de columna, tocón, tambor o poste, al que se sube de un salto con un toque de SALTO, también desde el suelo
## y corriendo. No hace falta apuntar fino: busca en abanico hacia donde se empuja el joystick y cae en su centro.
const PILAR_ANG := 0.5             # rad a cada lado
const PILAR_ANCHO := 1.95           # m: más ancho ya es una plataforma
func _sube_pilar() -> bool:
	if not is_on_floor():
		return false
	var wd := wish_dir()
	wd.y = 0.0
	var dir := wd.normalized() if intent.move.length() > 0.2 and wd.length() > 0.01 else ObstacleSensor.flat(facing).normalized()
	var a := _pilar_en(dir, 0.45, 3.4 + clampf(speed() - 3.0, 0.0, 5.0) * 0.26, PILAR_ANG)
	return not a.is_empty() and not _va_a_otra_cosa(a.to, dir, true) and _start_hop(a.to, {}, a.dir, a.r)

## SUPERFICIE al alcance del salto (cajón, muro ancho, plataforma, roca, cornisa baja) hacia donde se empuja: si el impulso
## da para subir y hay sitio de pie, el salto acaba encima, sin tener que clavar la distancia.
const SUPERFICIE_ALTO := 1.25

## ¿El jugador empuja hacia un muro u obstáculo y `to` es otra cosa (un bordillo o un poste de al lado, o el escalón pegado
## a sus pies)? Entonces ese apoyo no se lleva el salto: manda lo que tiene delante.
func _va_a_otra_cosa(to: Vector3, dir: Vector3, seguido := false) -> bool:
	var v := ObstacleSensor.flat(to - global_position)
	var largo := v.dot(dir)
	var lado := (v - dir * largo).length()
	for h: float in [0.45, 0.9, 1.35]:
		var o := global_position + Vector3.UP * h
		var m := sensor.ray(o, o + dir * 4.6)
		if m.is_empty() or absf((m.normal as Vector3).y) > 0.5:
			continue
		var mp: Vector3 = m.position
		if to.y > mp.y - 0.2 and ObstacleSensor.flat(to - mp).length() < 0.8:
			continue                           # es el propio obstáculo: a su parte de arriba
		var detras := ObstacleSensor.flat(mp - global_position).length() - largo
		if lado > 0.3 and detras < 1.6:
			return true                        # (un muro mucho más allá del apoyo no es a lo que va)
		if seguido and detras > -0.1 and detras < 1.1 and to.y - global_position.y < 0.5 and mp.y > to.y + 0.3:
			return true
	return false

## Corriendo hacia un muro de 1,25 a 2,2 m, desde demasiado lejos para saltar encima y demasiado cerca para un salto entero:
## saltar ya era estamparse contra él. El SALTO se guarda las dos o tres zancadas que faltan y sale solo a su distancia.
const MURO_CERCA := 1.7
const MURO_LEJOS := 3.6
## SIDEFLIP CON LA MANO EN EL MURO pedido desde lejos: sigue corriendo y despega cuando el muro queda a un paso largo.
var _esp_emp := 0.0
func _espera_empuje(spd: float, dt: float) -> bool:
	if not con_salto or _esp_emp > 1.2 or vault_pref != "" or chain.active() or _flip_kind(spd) != "side":
		_esp_emp = 0.0
		return false
	var hv := horizontal_velocity()
	if hv.length() < 3.0:
		_esp_emp = 0.0
		return false
	var info := sensor.probe_vault(global_position, hv.normalized(), 26.0, t.vault_max_height, t.vault_min_height)
	if info.is_empty() or info.mount or not empuje.aun_lejos(info, spd, _air_gravity_base()):
		_esp_emp = 0.0
		return false
	_esp_emp += dt
	jump_buffer = 0.1
	flick_timer = maxf(flick_timer, 0.25)
	return true

func _espera_muro(spd: float) -> bool:
	if spd < 3.0 or intent.move.length() < 0.35 or not Settings.parkour_auto or salto_pies == 0 or _flip_requested() or flick_timer > 0.0 \
			or mad_stage != 0 or cork_buffer > 0.0 or kick_timer > 0.0 or super_jump_q or one_foot_q or vault_pref != "" or chain.active():
		return false
	var dir := wish_dir().normalized()
	var o := global_position + Vector3.UP * 1.0
	var m := sensor.ray(o, o + dir * MURO_LEJOS)
	if m.is_empty() or absf((m.normal as Vector3).y) > 0.3 or dir.dot(-(m.normal as Vector3)) < 0.7:
		return false
	var d := ObstacleSensor.flat((m.position as Vector3) - global_position).length()
	if d < MURO_CERCA:
		return false
	# nada antes del muro (un cajón se pisa, un hueco se salta): suelo liso y la misma cara de abajo arriba
	var o2 := global_position + Vector3.UP * 0.35
	if not sensor.ray(o2, o2 + dir * (d - 0.25)).is_empty():
		return false
	var k := 0.5
	while k < d - 0.2:
		if absf(_ground_y_at(global_position + dir * k) - global_position.y) > 0.15: return false
		k += 0.4
	var c: Vector3 = (m.position as Vector3) + dir * 0.15
	var t2 := sensor.ray(Vector3(c.x, global_position.y + 2.3, c.z), Vector3(c.x, global_position.y + 1.0, c.z))
	if t2.is_empty() or float(t2.position.y) - global_position.y < SUPERFICIE_ALTO - 0.02:
		return false
	jump_buffer = 0.1
	return true

func _sube_superficie() -> bool:
	if not is_on_floor() or intent.move.length() < 0.2:
		return false
	var wd := wish_dir()
	wd.y = 0.0
	if wd.length() < 0.01:
		return false
	var dir := wd.normalized()
	var y0 := global_position.y
	var dmax := 2.6 + clampf(speed() - 2.0, 0.0, 6.0) * 0.52
	# Lo que está a distancia de pasavallas ya se ha pasado: esto es más lejos, y SALTO es caer encima aunque sea estrecho
	var pide := 0.24
	for ang: float in [0.0, 0.1, -0.1, 0.2, -0.2]:
		var u := dir.rotated(Vector3.UP, ang)
		var d := 0.35
		while d <= dmax:
			var q := global_position + u * d
			d += 0.1
			var h := sensor.ray(Vector3(q.x, y0 + 2.0, q.z), Vector3(q.x, y0 + 0.28, q.z))
			if h.is_empty():
				continue
			var y := float(h.position.y)
			if y > y0 + SUPERFICIE_ALTO or (h.normal as Vector3).y < 0.85:
				break                          # pared o piedra en pico: por aquí no
			# el canto de verdad: el tanteo va de 10 en 10 cm y un murete de 30 parecía de 20
			for k in 5:
				var qa := q - u * 0.02
				var ha := sensor.ray(Vector3(qa.x, y + 0.3, qa.z), Vector3(qa.x, y - 0.12, qa.z))
				if ha.is_empty() or absf(float(ha.position.y) - y) > 0.03: break
				q = qa
			# sitio para los dos pies, un poco metido desde el canto
			var fondo := 0.0
			while fondo < (2.4 if speed() > 2.0 else 0.7):
				var k := q + u * (fondo + 0.1)
				var h2 := sensor.ray(Vector3(k.x, y + 0.3, k.z), Vector3(k.x, y - 0.12, k.z))
				if h2.is_empty() or absf(float(h2.position.y) - y) > 0.1:
					break
				fondo += 0.1
			if fondo < pide - 0.05:
				break
			var to: Vector3 = q + u * clampf(fondo * 0.5, 0.0, 0.34)
			to.y = y
			var hp := sensor.ray(to + Vector3.UP * 0.3, to - Vector3.UP * 0.2)
			if hp.is_empty() or not sensor.ray(to + Vector3.UP * 0.12, to + Vector3.UP * 1.7).is_empty():
				break
			to = hp.position
			if not sensor.ray(Vector3(global_position.x, y + 0.75, global_position.z), Vector3(to.x, y + 0.75, to.z)).is_empty():
				break
			if _va_a_otra_cosa(to, dir, true):
				break
			if not _start_hop(to, {}, u, ObstacleSensor.flat(to - q).length() + 0.1):
				return false
			(rail_hop if hop_q.is_empty() else hop_q)["ancho"] = fondo > 2.3
			(rail_hop if hop_q.is_empty() else hop_q)["filo"] = [Vector3(q.x, y, q.z), u, fondo]      # por aquí suben los pies (AtletaCanto)
			return true
	return false

func _pilar_en(dir: Vector3, dmin: float, dmax: float, abanico: float) -> Dictionary:
	var y0 := global_position.y
	var best := {}
	var nota := INF
	var vistos: Array[Vector3] = []
	var n := 9 if abanico > 0.3 else 3
	for i in n:
		var ang := (float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)) * abanico / float(n / 2)
		var u := dir.rotated(Vector3.UP, ang)
		var d := dmin
		while d <= dmax:
			var q := global_position + u * d
			d += 0.22
			var h := sensor.ray(Vector3(q.x, y0 + 1.75, q.z), Vector3(q.x, y0 - 1.7, q.z))
			if h.is_empty() or (h.normal as Vector3).y < 0.85:
				continue
			var p: Vector3 = h.position
			if vistos.any(func(v: Vector3): return v.distance_squared_to(p) < 0.12):
				continue
			var redondo := _es_redondo(h)
			var m := _medida_pilar(p, u, PILAR_ANCHO if redondo else 0.95)
			if m.is_empty():
				continue
			vistos.append(p)
			var to: Vector3 = m.to
			if not redondo and float(m.r) > 0.35:
				# Un cajón tan ancho como alto se pasa como cualquier obstáculo; un pilar es claramente más alto que ancho
				var pie := to - u * (float(m.r) + 0.4)
				var sue := sensor.ray(pie + Vector3.UP * 0.1, pie + Vector3.DOWN * 3.0)
				if not sue.is_empty() and to.y - float(sue.position.y) < float(m.r) * 2.0 * 1.3:
					continue
			var lejos := ObstacleSensor.flat(to - global_position)
			if lejos.length() < maxf(float(m.r) + 0.05, 0.5) or lejos.length() > dmax + 0.3:
				continue                       # es el pilar en el que ya está
			var desvio := lejos.normalized().angle_to(dir)
			if desvio > abanico + 0.1 or not sensor.ray(to + Vector3.UP * 0.12, to + Vector3.UP * 1.7).is_empty():
				continue
			# nada en medio por donde pasa el cuerpo
			var alto := maxf(to.y, y0) + 0.75
			if not sensor.ray(Vector3(global_position.x, alto, global_position.z), Vector3(to.x, alto, to.z)).is_empty():
				continue
			var k := lejos.length() + desvio * 4.0 + maxf(y0 - 0.35 - to.y, 0.0) * 1.5
			if k < nota:
				nota = k
				best = {"to": to, "r": m.r, "dir": lejos.normalized()}
	return best

func _es_redondo(h: Dictionary) -> bool:
	var c = h.get("collider")
	if not (c is CollisionObject3D) or not h.has("shape"):
		return false
	var s := (c as CollisionObject3D).shape_owner_get_shape((c as CollisionObject3D).shape_find_owner(int(h.shape)), 0)
	return s is ConvexPolygonShape3D or s is CylinderShape3D

## Centro y radio de un remate pequeño y suelto (con caída alrededor); {} si es suelo, muro o plataforma.
func _medida_pilar(p: Vector3, dir: Vector3, ancho: float) -> Dictionary:
	var side := Vector3.UP.cross(dir).normalized()
	var c := p
	var r := 0.0
	var largo := 0.0
	for vuelta in 2:
		var baja := 0
		largo = 0.0
		var o := c
		r = INF
		for eje: Vector3 in [dir, side]:
			var e := [0.0, 0.0]
			for s in 2:
				var ax := eje * (1.0 if s == 0 else -1.0)
				var ya := c.y                  # la piedra rota no es plana: se compara con lo recién pisado
				while true:
					var q := o + ax * (float(e[s]) + 0.08)
					var h := sensor.ray(Vector3(q.x, ya + 0.35, q.z), Vector3(q.x, ya - 0.3, q.z))
					if h.is_empty():
						baja += 1
						break
					if float(h.position.y) > ya + 0.16:
						return {}              # escalón más alto al lado: no es un remate suelto
					if float(h.position.y) < ya - 0.16:
						baja += 1
						break
					ya = float(h.position.y)
					e[s] = float(e[s]) + 0.08
					if float(e[s]) > ancho:
						return {}
			var w := float(e[0]) + float(e[1])
			if w > ancho or w < 0.24:
				return {}
			c += eje * (float(e[0]) - float(e[1])) * 0.5
			r = minf(r, w * 0.5)
			largo = maxf(largo, w)
		if baja < 4:
			return {}
	var t0 := sensor.ray(c + Vector3.UP * 0.35, c - Vector3.UP * 0.35)
	if t0.is_empty():
		return {}
	# Un muro fino mirado en diagonal también parece pequeño en sus dos ejes: se busca su lado estrecho, se centra
	# ahí y se mide lo más largo que tiene desde ese centro
	var fino := INF
	var eje_f := dir
	var des := 0.0
	for k in 12:
		var e8 := dir.rotated(Vector3.UP, PI * k / 12.0)
		var w8 := _vuela(c, e8, ancho)
		if w8.x + w8.y < fino:
			fino = w8.x + w8.y
			eje_f = e8
			des = (w8.x - w8.y) * 0.5
	var medio := c + eje_f * des
	for k in 12:
		var w9 := _vuela(medio, dir.rotated(Vector3.UP, PI * k / 12.0), ancho)
		if maxf(w9.x, w9.y) > ancho - 0.07:
			return {}                          # hacia un lado no se le ve el final: es la punta de un muro
		largo = maxf(largo, w9.x + w9.y)
	if largo > ancho * 1.5:
		return {}
	return {"to": t0.position, "r": r, "largo": largo}

## Cuánta piedra hay desde c hacia cada lado del eje (hasta `tope` m)
func _vuela(c: Vector3, eje: Vector3, tope: float) -> Vector2:
	var o := Vector2.ZERO
	for i in 2:
		var l := 0.06
		while l <= tope:
			var q := c + eje * (l if i == 0 else -l)
			if sensor.ray(Vector3(q.x, c.y + 0.4, q.z), Vector3(q.x, c.y - 0.35, q.z)).is_empty():
				break
			l += 0.06
		o[i] = l - 0.06
	return o

## SALTO de precisión a un apoyo pequeño (poste, pilar, bloque estrecho de hasta 1,5 m) que está
## delante a 1-3,2 m, separado por un hueco y de -1,6 a +1 m de altura: salto guiado que cae en su
## centro (como hace un traceur: mira el punto, salta y clava los pies). Corriendo a tope no se usa
## (ahí manda el salto normal).
func _try_precision_hop() -> bool:
	if not is_on_floor() or speed() > t.run_speed - 0.6:
		return false
	var dirs: Array[Vector3] = []
	var wd := wish_dir()
	wd.y = 0.0
	if intent.move.length() > 0.2 and wd.length() > 0.01:
		dirs.append(wd.normalized())
	var de_cara := ObstacleSensor.flat(facing).normalized()
	if dirs.is_empty() or dirs[0].dot(de_cara) > 0.95:
		dirs.append(de_cara)               # si se empuja hacia otro lado, manda el joystick
	var y0 := global_position.y
	var bajo := []                              # cascote mucho más bajo entre medias: solo si no hay un apoyo mejor detrás
	for dir in dirs:
		var d := 1.0
		while d <= 3.2:
			var q := global_position + dir * d
			var h := sensor.ray(Vector3(q.x, y0 + 1.6, q.z), Vector3(q.x, y0 - 1.7, q.z))
			d += 0.15
			if h.is_empty() or (h.normal as Vector3).y < 0.8:
				continue
			var top_y := float(h.position.y)
			var dy := top_y - y0
			if dy < -1.6 or dy > 1.0 or absf(dy) < 0.05 and d < 1.3:
				continue
			# Tiene que haber hueco entre medias (si no, es el mismo suelo o un escalón seguido)
			var gap := false
			var k := 0.35
			while k < d - 0.3:
				var m := global_position + dir * k
				var hm := sensor.ray(Vector3(m.x, y0 + 0.2, m.z), Vector3(m.x, minf(y0, top_y) - 0.45, m.z))
				if hm.is_empty():
					gap = true
					break
				k += 0.15
			if not gap:
				continue                  # suelo seguido (o el mismo apoyo): se sigue buscando
			# Medidas del apoyo: pequeño en las dos direcciones
			var c: Vector3 = h.position
			var side := Vector3.UP.cross(dir).normalized()
			var ext := {}
			for ax in [[dir, "f"], [-dir, "b"], [side, "r"], [-side, "l"]]:
				var e := 0.0
				while e < 0.9:
					var pp: Vector3 = c + (ax[0] as Vector3) * (e + 0.05)
					var hp := sensor.ray(Vector3(pp.x, top_y + 0.3, pp.z), Vector3(pp.x, top_y - 0.15, pp.z))
					if hp.is_empty() or absf(float(hp.position.y) - top_y) > 0.08:
						break
					e += 0.05
				ext[ax[1]] = e
			var depth := float(ext.f) + float(ext.b)
			var width := float(ext.r) + float(ext.l)
			if depth > 1.5 or width > 1.5 or depth < 0.25 or width < 0.25:
				continue
			var to := c + dir * (float(ext.f) - float(ext.b)) * 0.5 + side * (float(ext.r) - float(ext.l)) * 0.5
			to.y = top_y
			# Sitio para el cuerpo encima
			if not sensor.ray(to + Vector3.UP * 0.1, to + Vector3.UP * 1.7).is_empty():
				break
			if dy < -0.7:
				if bajo.is_empty(): bajo = [to, dir]
				continue
			if _va_a_otra_cosa(to, dir):
				break
			return _start_hop(to, {}, dir)
	if not bajo.is_empty():
		return _start_hop(bajo[0], {}, bajo[1])
	# Fuste tumbado de través: largo, pero de lomo estrecho
	var fu := _apoyo_mortal(dirs[0], y0, true)
	var df := ObstacleSensor.flat(fu - global_position).length() if fu != Vector3.INF else 0.0
	return df > 0.9 and df <= 3.4 and _start_hop(fu, {}, dirs[0])

## Apoyo fino (valla, barandilla, barra) cuya parte de arriba está en `p`: devuelve la barandilla
## (centro, eje, extremos, altura) o {} si no es fina (más de ~16 cm de ancho) o es muy corta.
func _rail_from_top(p: Vector3) -> Dictionary:
	var top_y := p.y
	var que := sensor.ray(p + Vector3.UP * 0.25, p - Vector3.UP * 0.2)
	if not que.is_empty() and que.collider is RigidBody3D:
		return {}                          # el canto de una piedra caída no es una barra: ahí se anda y se salta normal
	# la parte de arriba está inclinada y sigue subiendo en plano: es un tejado o una rampa (también en su borde),
	# no una barra. Una barra redonda también da la normal ladeada, pero 10 cm más arriba ya no hay nada
	if not que.is_empty() and (que.normal as Vector3).y < 0.95:
		var nq: Vector3 = que.normal
		var sube := -ObstacleSensor.flat(nq).normalized() * 0.1
		var y1 := float(que.position.y) + 0.1 * sqrt(1.0 - nq.y * nq.y) / maxf(nq.y, 0.2)
		var h1 := sensor.ray(Vector3(p.x, y1 + 0.25, p.z) + sube, Vector3(p.x, y1 - 0.2, p.z) + sube)
		if not h1.is_empty() and absf(float(h1.position.y) - y1) < 0.03:
			return {}
	var has_top := func(q: Vector3) -> bool:
		var h := sensor.ray(Vector3(q.x, top_y + 0.25, q.z), Vector3(q.x, top_y - 0.2, q.z))
		return not h.is_empty() and absf(float(h.position.y) - top_y) < 0.06
	# Eje exacto: la normal de la cara lateral (vallas giradas en cualquier ángulo); si no, 16 ángulos
	var axes: Array[Vector3] = []
	var o := Vector3(p.x, top_y - 0.03, p.z)
	for v: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3(1, 0, 1).normalized(), Vector3(1, 0, -1).normalized()]:
		for sg in [1.0, -1.0]:
			var hs := sensor.ray(o + v * (0.3 * sg), o)
			if not hs.is_empty() and absf((hs.normal as Vector3).y) < 0.3:
				axes.append(ObstacleSensor.flat(hs.normal).normalized().cross(Vector3.UP).normalized())
				break
		if not axes.is_empty():
			break
	for k in 16:
		var ang := k * PI / 16.0
		axes.append(Vector3(cos(ang), 0.0, sin(ang)))
	for ax: Vector3 in axes:
		var perp := ax.cross(Vector3.UP).normalized()
		if not (has_top.call(p + ax * 0.25) and has_top.call(p - ax * 0.25)):
			continue
		if has_top.call(p + perp * 0.1) or has_top.call(p - perp * 0.1):
			continue
		# un faldón de tejado o una rampa no es una barra: a los dos lados sigue habiendo suelo, uno más alto y otro
		# más bajo, y el punto queda justo en medio (en un bordillo o una cumbrera los dos lados quedan por debajo)
		var la := sensor.ray(Vector3(p.x, top_y + 0.25, p.z) + perp * 0.1, Vector3(p.x, top_y - 0.2, p.z) + perp * 0.1)
		var lb := sensor.ray(Vector3(p.x, top_y + 0.25, p.z) - perp * 0.1, Vector3(p.x, top_y - 0.2, p.z) - perp * 0.1)
		if not la.is_empty() and not lb.is_empty() and absf((float(la.position.y) + float(lb.position.y)) * 0.5 - top_y) < 0.03:
			continue
		# Centro exacto a lo ancho (rayos desde los dos lados justo bajo la parte de arriba)
		var yy := top_y - 0.025
		var e1 := sensor.ray(Vector3(p.x, yy, p.z) + perp * 0.3, Vector3(p.x, yy, p.z))
		var e2 := sensor.ray(Vector3(p.x, yy, p.z) - perp * 0.3, Vector3(p.x, yy, p.z))
		var center := Vector3(p.x, top_y, p.z)
		if not e1.is_empty() and not e2.is_empty():
			center = ((e1.position as Vector3) + (e2.position as Vector3)) * 0.5
			center.y = top_y
		var ext := [0.0, 0.0]
		for sg in [1, -1]:
			var d := 0.2
			while d <= 12.0 and has_top.call(center + ax * (d * sg)):
				d += 0.2
			ext[0 if sg < 0 else 1] = (d - 0.2) * sg
		if float(ext[1]) - float(ext[0]) < 0.6:
			continue
		return {"a": center, "axis": ax, "s0": ext[0], "s1": ext[1], "y": top_y}
	return {}

## Ha caído con la cápsula apoyada en el canto de una valla o barra fina (los pies un poco a un
## lado): se coloca encima de ella, en equilibrio, en vez de quedarse de pie en el borde.
func _snap_to_rail_contact() -> bool:
	for k in get_slide_collision_count():
		var col := get_slide_collision(k)
		if col.get_normal().y < 0.3:
			continue
		var cp := col.get_position()
		var h := sensor.ray(Vector3(cp.x, global_position.y + 0.25, cp.z), Vector3(cp.x, global_position.y - 0.3, cp.z))
		if h.is_empty():
			continue
		var r := _rail_from_top(h.position)
		if r.is_empty():
			continue
		var ax: Vector3 = r.axis
		var a: Vector3 = r.a
		var sp := clampf((global_position - a).dot(ax), float(r.s0) + 0.2, float(r.s1) - 0.2)
		var to := a + ax * sp
		if not sensor.ray(to + Vector3.UP * 0.1, to + Vector3.UP * 1.7).is_empty():
			continue
		global_position = Vector3(to.x, float(r.y), to.z)
		rail = r
		velocity = Vector3.ZERO
		var hf := ObstacleSensor.flat(facing).normalized()
		if absf(hf.dot(ax)) > 0.5:
			facing = ax if hf.dot(ax) >= 0.0 else -ax
		return true
	return false

## Cayendo encima de una valla, barandilla o barra (salto de precisión, desde un muro, soltándose
## de otra barra...): los pies se posan en ella y queda de pie en equilibrio.
func _try_rail_land(dt: float) -> bool:
	# EQUILIBRIO: acepta caer más torcido (hasta 60°) y algo desviado del tubo (hasta 15 cm)
	if velocity.y > 0.0 or state_time < 0.12 or tricks.upright_error() > deg_to_rad(40.0 + 20.0 * t.balance_skill) or air_kind == "dive":
		return false
	var nxt := global_position + velocity * dt
	var probes: Array[Vector3] = [nxt, global_position]
	if true:
		var o := 0.12 + 0.15 * t.balance_skill
		for d in [Vector3(o, 0, 0), Vector3(-o, 0, 0), Vector3(0, 0, o), Vector3(0, 0, -o)]:
			probes.append(nxt + d)
	for q: Vector3 in probes:
		var h := sensor.ray(Vector3(q.x, global_position.y + 0.25, q.z), Vector3(q.x, nxt.y - 0.04, q.z))
		if h.is_empty() or (h.normal as Vector3).y < 0.7:
			continue
		var r := _rail_from_top(h.position)
		if r.is_empty():
			continue
		var ax: Vector3 = r.axis
		var a: Vector3 = r.a
		var s_hit := (q - a).dot(ax)
		if s_hit < float(r.s0) or s_hit > float(r.s1):
			continue                                # pasado el extremo: cae
		var sp := clampf(s_hit, float(r.s0) + 0.2, float(r.s1) - 0.2)
		# Sitio para el cuerpo encima
		var to := a + ax * sp
		if not sensor.ray(to + Vector3.UP * 0.1, to + Vector3.UP * 1.7).is_empty():
			continue
		r["off"] = ObstacleSensor.flat(global_position - to)      # se recoloca encima en unas décimas
		global_position.y = float(r.y)
		rail = r
		velocity = Vector3.ZERO
		var hf := ObstacleSensor.flat(facing)
		var along := ax if hf.dot(ax) >= 0.0 else -ax
		if absf(hf.normalized().dot(ax)) > 0.5:
			facing = along                       # mirando a lo largo: sigue en esa dirección
		_set_state(State.GROUND)
		_emit_move("Rail Precision", 1.0, {})
		return true
	return false

## Vuelo del salto de precisión (parábola con la gravedad del juego) y recepción clavada.
func _rail_hop_tick(dt: float) -> void:
	var h := rail_hop
	h.t = minf(float(h.t) + dt, float(h.dur))
	var tt: float = h.t
	var u := tt / float(h.dur)
	var a: Vector3 = h.from
	var media := ObstacleSensor.flat((h.to as Vector3) - a) / float(h.dur)
	var v0: Vector3 = h.get("v0", media)
	var p := a + v0 * tt + (media - v0) * tt * u
	p.y = a.y + float(h.vy) * tt - 0.5 * float(h.g) * tt * tt
	if u >= 1.0:
		p = h.to
	global_position = p
	velocity = v0 + (media - v0) * 2.0 * u + Vector3.UP * (float(h.vy) - float(h.g) * tt)
	_turn_facing(h.face, 9.0, dt)
	if u >= 1.0:
		rail = h.rail
		rail_hop = {}
		if h.get("uno", false) and one_foot_q and rail.is_empty():
			var trae := ObstacleSensor.flat(velocity)
			velocity = Vector3.ZERO
			land_impact = 0.35
			_set_state(State.GROUND)
			zancada.recibe(3.0, trae, true, true)          # plantado en una pierna; la carrera se guarda para el siguiente
			_emit_move("Precision Jump", 1.0, {"difficulty": 0.3})
			return
		if air_kind == "long":
			one_foot_q = false                     # clava los dos pies: acaba la cadena
		if air_kind == "long" or rail.is_empty():
			# la recepción es la de ESTE salto: sin esto, a pies juntos caía tieso, con los datos de la anterior
			land_timer = 0.0
			land_quality = "perfect"
			last_landing = {"quality": "perfect", "impact": 7.0 if air_kind == "long" else clampf(1.5 - velocity.y, 4.6, 7.0), "precision": true, "trick": {}, "rolled": false, "hard": false, "error": 0.0}
		var llega := ObstacleSensor.flat(velocity)
		# SALTO pulsado justo antes de caer: enlaza el siguiente sin parada; los toques de más atrás no cuentan
		jump_buffer = 0.12 if jump_buffer > 0.0 and intent.move.length() > 0.3 else 0.0
		velocity = Vector3.ZERO
		_set_state(State.GROUND)
		if h.get("ancho", false) and intent.move.length() > 0.3 and wish_dir().normalized().dot(h.face) > 0.5:
			velocity = llega.limit_length(maxf(batida_hs, 2.0)) * 0.9      # hay sitio y sigue empujando: cae y sigue corriendo
			zancada.recibe(2.2, velocity, true, false)
			zancada.ventana = 0.0
			_emit_move("Precision Jump", 1.0, {"difficulty": 0.3})
			return
		land_impact = 0.35                         # recepción de precisión: flexión suave
		if rail.is_empty():
			_emit_move("Precision Jump", 1.0, {"difficulty": 0.3})
		else:
			_emit_move("Rail Precision", 1.0, {})

## De pie sobre la barandilla: se anda a lo largo (joystick), SALTO salta desde ella y pasado un
## extremo se cae. Devuelve false para que el suelo normal procese el salto.
func _rail_tick(dt: float) -> bool:
	if not hop_q.is_empty():
		return false
	if vault_buffer > 0.0:
		rail = {}
		return false
	if intent.flip_press != 99:
		# Botón de mortal encima de la valla: despega con fuerza (la valla da el impulso) hacia donde
		# se empuja o hacia delante y hace ese mortal; si cae otra vez en la valla, se queda encima
		var fd := wish_dir()
		fd.y = 0.0
		if fd.length() < 0.2:
			fd = ObstacleSensor.flat(facing)
		fd = fd.normalized()
		var sec := intent.flip_press
		intent.flip_press = 99                     # (ya no lo procesa el suelo: sería un saltito)
		rail = {}
		velocity = fd * 2.6 + Vector3.UP * t.jump_velocity * 1.05
		facing = fd
		_enter_air("stand")
		_apply_jump_flick(TouchControls.sector_dir(sec))
		mad_stage = 2
		mad_axis = sec
		return true
	if jump_buffer > 0.0:
		# Salto desde la valla: hacia donde se empuja o, sin joystick, hacia delante de la cámara
		# (bajando al otro lado); nunca en vertical, que volvería a caer encima.
		var jd := wish_dir()
		jd.y = 0.0
		if jd.length() < 0.2:
			jd = Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
		jd = jd.normalized()
		# Otra valla hacia donde salta (hasta 3,6 m, de 1,3 m más baja a 1 m más alta): salto guiado
		# de valla a valla que cae de pie encima de ella
		var nr := _find_rail(global_position, jd, 0.3, 3.6, -1.3, 1.0, rail)
		if nr.is_empty():
			var ax2: Vector3 = rail.axis
			var pd := jd - ax2 * jd.dot(ax2)
			if pd.length() > 0.2:
				nr = _find_rail(global_position, pd.normalized(), 0.3, 3.6, -1.3, 1.0, rail)
		if not nr.is_empty():
			jump_buffer = 0.0
			if _start_rail_hop(nr, 0.35):
				_emit_move("Rail Hop")
				return true
			jump_buffer = t.jump_buffer_time
		var ax3: Vector3 = rail.axis
		var side := jd - ax3 * jd.dot(ax3)
		if side.length() < 0.35:            # empujando a lo largo de la valla: sale un poco de lado
			side = ax3.cross(Vector3.UP) * (1.0 if ax3.cross(Vector3.UP).dot(Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))) >= 0.0 else -1.0)
			jd = (jd * 0.7 + side.normalized() * 0.7).normalized()
		rail = {}
		jump_buffer = 0.0
		velocity = jd * 2.1 + Vector3.UP * 2.8
		facing = jd
		_enter_air("jump")
		_emit_move("Rail Hop")
		return true
	var a: Vector3 = rail.a
	var axis: Vector3 = rail.axis
	var s := (global_position - a).dot(axis)
	var m := 0.0
	if intent.move.length() > 0.2:
		m = clampf(wish_dir().dot(axis) * 1.4, -1.0, 1.0)
		if absf(m) < 0.25:
			m = 0.0
	var v := m * RAIL_WALK
	s += v * dt
	if s < float(rail.s0) - 0.1 or s > float(rail.s1) + 0.1:
		rail = {}
		velocity = axis * v
		coyote = t.coyote_time
		_enter_air("fall")
		return true
	var off: Vector3 = (rail.get("off", Vector3.ZERO) as Vector3) * exp(-16.0 * dt)
	rail["off"] = off
	global_position = a + axis * s + off
	global_position.y = float(rail.y)
	velocity = axis * v
	if absf(m) > 0.0:
		_turn_facing(axis * signf(m), 9.0, dt)
	return true

## Barra alta a menos de 1,5 m (delante o hacia donde se empuja): SALTO va hacia ella y se cuelga
## en lo alto del salto (antes saltaba en vertical y no llegaba).
func _try_bar_jump() -> bool:
	var dirs: Array[Vector3] = []
	var wd := wish_dir()
	wd.y = 0.0
	if intent.move.length() > 0.2 and wd.length() > 0.01:
		dirs.append(wd.normalized())
	dirs.append(ObstacleSensor.flat(facing).normalized())
	var pos := global_position
	for dir in dirs:
		var d := 0.2
		var d_max := 2.6 if speed() > 2.0 else 1.6   # corriendo, la barra puede estar más lejos
		while d <= d_max:                    # cada 4 cm: una barra de 5 cm no se escapa
			var c := pos + dir * d
			d += 0.04
			var top := sensor.ray(c + Vector3.UP * 3.4, c + Vector3.UP * 1.9)
			if top.is_empty() or (top.normal as Vector3).y < 0.7:
				continue
			var top_y := float(top.position.y)
			var bot := sensor.ray(c + Vector3.UP * 1.7, Vector3(c.x, top_y + 0.02, c.z))
			if bot.is_empty() or top_y - float(bot.position.y) > 0.14:
				continue
			if top_y - sensor.ground_below(c + Vector3.UP * 1.0) < 1.95 or _tubo_en_pared(Vector3(c.x, top_y, c.z), dir):
				continue
			# Llega con los pies a la altura de colgarse, en lo alto del salto
			var dy := top_y - HANG_REACH + 0.1 - pos.y
			# Velocidad horizontal: la que lleva (parado, un paso suave); llega a la barra en tt con
			# las manos a su altura, ya casi sin subir (si no, corriendo pasaba de largo)
			var g := t.gravity
			var vy := sqrt(2.0 * g * maxf(dy, 0.05)) + 0.6
			var tt := maxf((vy - sqrt(maxf(vy * vy - 2.0 * g * dy, 0.0))) / g, 0.18)
			if speed() > 2.5:
				# Corriendo: conserva su velocidad (hasta 6 m/s) y llega con las manos a la barra ya
				# casi sin subir; con el cálculo de parado salía disparado y pasaba de largo
				tt = maxf(d / clampf(speed(), 2.5, 6.0), 0.3)
				vy = minf(maxf(dy, 0.05) / tt + 0.5 * g * tt + 0.15, t.max_jump_velocity() * 1.15)
			velocity = dir * (d / tt) + Vector3.UP * vy
			facing = dir
			_enter_air("stand")
			bar_catch_cd = 0.0
			return true
	return false

func _bar_rot(phi: float, fwd: Vector3) -> Basis:
	return Basis(fwd.cross(Vector3.UP).normalized(), phi)   # phi > 0: pies hacia delante

## DIVE hacia una barra: si las manos llegan a una barra fina por delante, se agarra (colgado).
func _try_bar_grab() -> bool:
	if ledge_cooldown > 0.0:
		return false
	var turns := roundi(dive_twist / TAU)
	if absf(dive_twist - turns * TAU) > 0.9:
		return false
	var hv := horizontal_velocity()
	if hv.length() < 1.0:
		return false
	var dir := hv.normalized()
	var pos := global_position
	for hgt: float in [1.9, 1.6, 1.3, 1.0, 0.7]:
		var from := pos + Vector3.UP * hgt
		var hit := sensor.ray(from, from + dir * 1.5)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			continue
		var p: Vector3 = hit.position
		# Fina en profundidad (la cara de detrás está a pocos cm) y en altura (arriba y abajo)
		var back := sensor.ray(p + dir * 0.22, p + dir * 0.005)
		if back.is_empty():
			continue
		var mid := p + dir * (p.distance_to(back.position) * 0.5)
		var top := sensor.ray(mid + Vector3.UP * 0.2, mid - Vector3.UP * 0.02)
		var bot := sensor.ray(mid - Vector3.UP * 0.2, mid + Vector3.UP * 0.02)
		if top.is_empty() or bot.is_empty():
			continue
		var top_y := float(top.position.y)
		if top_y - float(bot.position.y) > 0.16:
			continue
		var floor_y := sensor.ground_below(Vector3(mid.x, top_y - 0.3, mid.z))
		if top_y - floor_y < 1.95:
			return false                 # barra baja: no hay sitio para colgarse (se pasa por encima)
		if _tubo_en_pared(mid, dir):
			continue
		hang = {"top_y": top_y, "normal": -dir, "wall_point": p, "can_stand": false, "bar": true}
		global_position = Vector3(mid.x, maxf(top_y - HANG_REACH, floor_y + 0.03), mid.z)
		velocity = Vector3.ZERO
		facing = dir
		dive_twist = 0.0
		roll_on_land = false
		tricks.reset("ledge", 0.0)
		_set_state(State.HANG)
		_emit_move("Dive Catch", 1.0, {"difficulty": 0.5})
		return true
	return false

## Obstáculo más largo que esto (m): no se pasa entero por encima, el vault termina arriba.
const LONG_TOP := 2.2

## Trayectoria de un vault que PASA el obstáculo: los pies quedan por encima de la parte de
## arriba desde que la cadera pasa el borde de delante hasta que superan el borde de atrás
## (no "aterriza" encima). Devuelve el punto de control de la curva que lo cumple.
func _clear_ctrl(ctrl: float, y0: float, y1: float, top_y: float, front: float, depth: float, length: float) -> float:
	for pt in [[front + 0.3, top_y - 0.05], [front + depth + 0.25, top_y + 0.06]]:
		var se := clampf(float(pt[0]) / maxf(length, 0.01), 0.05, 0.95)
		var need := (float(pt[1]) - (1.0 - se) * (1.0 - se) * y0 - se * se * y1) / (2.0 * se * (1.0 - se))
		ctrl = maxf(ctrl, need)
	return ctrl

## Hay un obstáculo saltable justo delante: el joystick derecho elige la variante del vault
## en vez de hacer un movimiento de suelo.
func _obstacle_ahead() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < t.vault_min_speed:
		return false
	return not sensor.probe_vault(global_position, hv / spd, spd, t.vault_max_height, t.vault_min_height).is_empty()

## Tricking de suelo con el joystick derecho (sin SALTO). El intérprete de gestos decide:
##   FLICK (inclinar y soltar)   ← → rueda · ↙ ↘ rondada · ↓ flic-flac · ↑ paloma
##                                ↗ patada 360 / tornado · ↖ aerial (parado) / butterfly (carrera)
##   MANTENER (0,5 s)             ↑ pino (soltar o SALTO = snap down)
##                                ← → raiz · ↖ ↗ touchdown raiz · ↙ ↘ macaco
##   ARCO por abajo               hook kick (gira hacia el sentido del arco)
##   CAMBIO DE DIRECCIÓN          scoot hacia el lado final
## Cada habilidad tiene fases, apoyos y potencia propios (SkillLibrary) y transfiere su
## impulso al siguiente movimiento si se enlaza en la recepción (ChainSystem).
func _ground_gesture(ev: Dictionary) -> bool:
	match String(ev.type):
		"skill":
			# Botón de la botonera. Lado (rueda, rondada, macaco): hacia donde empuja el joystick izquierdo
			var side := -1 if intent.move.x < -0.3 else 1
			var id := String(ev.id)
			if id.contains(":"):
				side = int(id.get_slice(":", 1))      # dirección dibujada en SALTO (izquierda/derecha)
				id = id.get_slice(":", 0)
			_start_skill(id, _lado(side) if id == "roundoff" else side)
			return true
		"flick", "double":
			if Settings.trick_controls >= 4:
				return _giro_flick(int(ev.sector))
			return _ground_flick(int(ev.sector))
		"hold":
			if gesture_sticks():
				return false        # modo gestos: esas habilidades están en las páginas de SALTO
			var sec := int(ev.sector)
			match sec:
				2: _start_skill("handstand", 1)
				1, 3: _start_skill("td_raiz", 1 if sec == 1 else -1)
				-1, -3: _start_skill("macaco", 1 if sec == -1 else -1)
				_: return false
			return true
		"arc":
			if Settings.trick_controls >= 4:
				# Botonera, joystick GIRO: semicírculo empezando abajo = scoot; empezando arriba =
				# macaco (el lado sale del sentido del giro del pulgar)
				var from := int(ev.from)
				var sd := 1 if int(ev.dir) > 0 else -1
				if from in [2, 1, 3]:
					_start_skill("macaco", -sd)
					return true
				return false
			return false              # (crescents y hook eliminados)
		"change":
			var to := int(ev.to)
			return false          # (scoot eliminado)
	return false

## Botonera, joystick GIRO en el suelo: ↑ rondada · ↓ flic-flac · ← → rueda lateral.
## (El lado de la rondada sale del joystick izquierdo.)
func _giro_flick(sec: int) -> bool:
	match sec:
		2, 1, 3:
			_start_skill("roundoff", _lado(-1 if intent.move.x < -0.3 else 1))
		-2, -1, -3:
			_start_skill("bhs", 1)
		0, 4:
			_start_skill("cartwheel", 1 if sec == 0 else -1)
		_:
			return false
	return true

func _ground_flick(sec: int) -> bool:
	match sec:
		0, 4:
			_start_skill("cartwheel", 1 if sec == 0 else -1)
		-1, -3:
			_start_skill("roundoff", 1 if sec == -1 else -1)
		-2:
			_start_skill("bhs", 1)
		1:
			# Patada giratoria en el aire (360 / tornado / cheat 360 si viene de una entrada)
			twist_lock = true
			jump_load = 0.0
			var lp := _link_for("kick")
			_do_jump("run" if speed() > 3.0 else "stand", lp)
			tricks.apply_kick(_kick_dir())
		3:
			twist_lock = true
			jump_load = 0.0
			var lp2 := _link_for(ChainSystem.jump_target(3, maxf(speed(), 4.6 if chain.active() else 0.0)))
			_do_jump("run" if speed() > 3.0 else "stand", lp2)
			tricks.apply_flick(Vector2(-0.7, 0.7))
		_:
			return false
	return true

# ---------------------------------------------------------------- habilidades de suelo

## strong: entrada de potencia (scoot fuerte): más recorrido y más rebote para lo que el jugador
## enlace después. Ninguna habilidad encadena otra sola: los combos se hacen movimiento a movimiento.
## Tricking de suelo desactivado mientras se rehacen sus animaciones (vuelven más adelante).
const DISABLED_SKILLS := ["macaco", "spin_entry", "handstand", "pushoff"]

func _start_skill(id: String, side: int, start_s := -1.0, strong := false) -> void:
	if id in DISABLED_SKILLS:
		return
	if id == "roundoff" and libre_uno != 0:
		# recién caído a una pierna: la libre baja delante, hacia la marcha, y manda la mano de ese lado
		side = libre_uno
		if pasada != Vector3.ZERO: facing = pasada
	if id in ["roundoff", "cartwheel"] and state == State.GROUND and escalada.giro_muro():
		return                             # junto a un muro: la vuelta se da con las manos en la pared
	var d := SkillLibrary.get_def(id)
	# Solo si la habilidad sale del propio joystick GIRO (rondada, flic-flac, rueda dibujadas) y
	# sigue inclinado: eso no es un tirabuzón. Un botón (cork, mortal...) nunca bloquea el GIRO.
	twist_lock = absf(intent.twist) >= 0.35 and (not intent.giro.is_empty() or intent.giro_sector != 99 or not gesture_event.is_empty())
	jump_load = 0.0
	ground_wait = 0.0
	flick_timer = 0.0
	chain_event = {}
	if state == State.GROUND and id in HAB_RUMBO:
		var nat := SkillLibrary.travel_dir(id, facing, side)
		if pasada == Vector3.ZERO:
			var hv0 := horizontal_velocity()
			if not inercia_libre and hv0.length() > INERCIA_HS and nat.dot(hv0.normalized()) < -0.35:
				_se_vence()            # flic-flac lanzado hacia delante
				return
			_fija_pasada(nat, true)
		else:
			_fija_pasada(nat)
			var cara := _cara_habilidad(id, side)
			if facing.angle_to(cara) <= INERCIA_ANG: facing = cara
			elif not inercia_libre:
				_se_vence()
				return
	var lp := _link_for(id)
	var quality := float(lp.get("timing", 1.0)) if not lp.is_empty() else 1.0
	var mira := facing
	if id in ["one_foot", "one_foot_cork", "patada_delante", "patada_detras", "cork_swing", "cork_swing_uno", "cork_swing_chut"]:
		# la postura sigue mirando a donde mira; el desplazamiento va con la marcha
		var hvr := horizontal_velocity()
		var rum := pasada if pasada != Vector3.ZERO else (hvr.normalized() if hvr.length() > 0.3 else Vector3.ZERO)
		if rum != Vector3.ZERO: mira = -rum if id == "patada_detras" else rum
	var pw := SkillLibrary.power(id, horizontal_velocity(), mira, side, quality)
	if not lp.is_empty():
		# Enlace coherente: la potencia de la recepción anterior se suma (pasada de tumbling)
		pw.rebound_vy = clampf(float(pw.rebound_vy) + float(lp.get("rebound_vy", 0.0)) * 0.35, 0.0, 3.2)
	if strong:
		pw.travel = float(pw.travel) * 1.3
		pw.exit_speed = float(pw.exit_speed) * 1.3
		pw.rebound_vy = minf(float(pw.rebound_vy) + 1.0, 3.6)
		pw.strong = true
	var s0 := start_s
	if s0 < 0.0:
		s0 = float(d.chain_start) if not lp.is_empty() else 0.0
	skill = {"id": id, "side": side, "s": s0, "dur": float(d.dur) * (0.92 if not lp.is_empty() else 1.0),
		"power": pw, "link": lp, "facing0": facing, "linked": false, "air": 0.0, "hold_t": 0.0, "strong": strong}
	skill_serial += 1
	last_skill = {"id": id, "power": pw, "linked_from": String(lp.get("from", "")), "timing": quality}
	_set_state(State.SKILL)

func skill_sample() -> Dictionary:
	if skill.is_empty():
		return {}
	var smp := SkillLibrary.sample(String(skill.get("postura", skill.id)), clampf(skill.s, 0.0, 1.0), skill.side)
	if String(skill.get("postura", "")).ends_with("_corre"):
		# el cuerpo se abre hacia la marcha mientras recoge la pierna (llegaba de lado y se encaraba de golpe al salir)
		if not skill.has("abre"):
			var va := _marcha_patada()
			skill.abre = 0.0 if va == Vector3.ZERO else wrapf((skill.facing0 as Vector3).signed_angle_to(va, Vector3.UP) + 1.4 * float(skill.side), -PI, PI)
		smp.basis = Basis(Vector3.UP, float(skill.abre) * smoothstep(0.12, 0.6, float(skill.s))) * (smp.basis as Basis)
	elif String(skill.id).begins_with("patada_"):
		# acaba con los pies como en el reposo (el derecho algo por delante): no se cruzan al quedarse quieto
		var w := smoothstep(0.47, 0.68, float(skill.s))
		if w > 0.0:
			smp.pose = (smp.pose as Dictionary).duplicate()
			var hl: Vector3 = smp.pose.hip_l
			var hr: Vector3 = smp.pose.hip_r
			smp.pose.hip_l = Vector3(lerpf(hl.x, 0.125, w), hl.y, lerpf(hl.z, -0.115, w))
			smp.pose.hip_r = Vector3(lerpf(hr.x, 0.14, w), hr.y, lerpf(hr.z, 0.08, w))
			var k: String = "knee_r" if (skill.id == "patada_delante") == (int(skill.side) > 0) else "knee_l"
			smp.pose[k] = (smp.pose[k] as Vector3) + Vector3(-0.55 * sin(PI * clampf((float(skill.s) - 0.5) / 0.22, 0.0, 1.0)), 0, 0)   # levanta el pie al darlo
	elif skill.id == "axe" and skill.has("giro0"):
		smp.basis = (smp.basis as Basis) * Basis(Vector3.UP, float(skill.giro0) * (1.0 - smoothstep(0.0, 0.5, float(skill.s))))
	return smp

## AXE: recién caído de un giro y medio sobre una pierna, WEBSTER no salta a pies juntos: la libre, que está arriba delante,
## baja y patea hacia atrás, y esa patada lo lanza en mortal adelante (el swing del cork, al revés).
var libre_uno := 0                        # pierna libre de la recepción a un pie desde la que sale una rondada: 1 derecha, -1 izquierda
func _pierna_libre() -> int:
	match String(skill.get("id", "")):
		"one_foot", "one_foot_cork": return int(skill.side)
		"patada_delante": return -int(skill.side)
		"patada_detras": return int(skill.side)
	return 0
var axe_q := 0.0                          # WEBSTER pedido para la recepción a una pierna (s que le quedan)
var axe_lado := 0                         # pierna que patea en el webster en curso: 1 la izquierda, -1 la derecha, 0 no viene de un axe
func _empieza_axe() -> void:
	var va := _marcha_patada()
	var f0: Vector3 = skill.facing0
	var cuerpo := ObstacleSensor.flat(Basis(Vector3.UP, atan2(-f0.x, -f0.z)) * (skill_sample().basis as Basis) * Vector3.FORWARD).normalized()
	if va == Vector3.ZERO: va = cuerpo
	var lado := 1 if (skill.id == "patada_delante") == (int(skill.side) > 0) else -1
	axe_q = 0.0
	var pisa: Variant = skill.get("planta")
	var trae := maxf(horizontal_velocity().dot(va), 0.0)
	_finish_skill(false)
	_set_state(State.GROUND)
	facing = va
	_fija_pasada(va)
	velocity = va * maxf(trae, 1.6)
	flick_timer = 0.0
	_start_skill("axe", lado)
	skill.giro0 = va.signed_angle_to(cuerpo, Vector3.UP)
	if pisa != null: skill.planta = pisa          # el pie que ha recibido no se mueve de donde está
	une_pide = 0.07

func _sale_axe() -> void:
	var lado := int(skill.side)
	_finish_skill(false)
	_set_state(State.GROUND)
	velocity = facing * clampf(float(last_skill.power.travel), AXE_HS, 4.5)
	velocity.y = MORTAL_VY + AXE_VY
	jump_load = 0.0
	_fija_pasada(facing)
	_enter_air("run")
	axe_lado = lado
	une_pide = 0.1                            # el pie que empuja se despega desde donde estaba
	tricks.takeoff_detail = "axe"
	tricks.linked = true
	tricks.takeoff_speed = maxf(tricks.takeoff_speed, 4.5)
	tricks.apply_flick(Vector2(0, 1))          # webster limpio: el tirabuzón, solo si lo pide con GIRO
	if not queued_flip_btn.is_empty() and tricks.active:
		_air_flip_button(String(queued_flip_btn[0]), int(queued_flip_btn[1]))
	queued_flip_btn = []
	move_and_slide()
const AXE_HS := 2.8
const AXE_VY := 0.15

func _marcha_patada() -> Vector3:
	return pasada if pasada != Vector3.ZERO else ObstacleSensor.flat(wish_dir()).normalized()

const CLIP_ENTRA := 0.1                  # s en los que el cuerpo pasa de la carrera a la primera postura del clip

## Clip de cuerpo entero del truco en curso, según el lado.
func clip_skill() -> String:
	var c := String(SkillLibrary.get_def(skill.id).get("clip", "")) if not skill.is_empty() else ""
	return "" if c == "" else c + ("_izq" if int(skill.side) >= 0 else "_der")

func _state_skill(dt: float) -> void:
	var d := SkillLibrary.get_def(skill.id)
	var hold: bool = d.get("hold", false)
	skill.s = float(skill.s) + dt / float(skill.dur)
	if hold and skill.s >= 1.0:
		# Pino: se mantiene mientras el joystick siga inclinado. Soltar o SALTO = bajada del pino
		# (snap down: bloqueo de hombros y rebote).
		skill.s = 1.0
		skill.hold_t = float(skill.hold_t) + dt
		if jump_buffer > 0.0:
			jump_buffer = 0.0
			_finish_skill(false)
			_start_skill("pushoff", 1)
			return
		if (intent.rot.length() < 0.3 and not intent.skill_hold) or skill.hold_t > 5.0:
			var held := float(skill.hold_t)
			_finish_skill(false)
			_emit_move("Handstand", 1.0, {"difficulty": float(d.difficulty) + minf(held, 2.0) * 0.2})
			_start_skill("pushoff", 1)
			return
	if skill.id == "one_foot_cork" and float(skill.s) * float(skill.dur) < 0.08 and intent.move.length() > 0.25:
		# El jugador ya manda: recepción a un pie normal, sin la patada ni la media vuelta
		skill.s = float(skill.s) * float(skill.dur) / float(SkillLibrary.get_def("one_foot").dur)
		skill.dur = float(SkillLibrary.get_def("one_foot").dur)
		skill.id = "one_foot"
		d = SkillLibrary.get_def("one_foot")
	var smp := skill_sample()
	var pw: Dictionary = skill.power
	var tdir: Vector3 = pw.dir
	if d.has("curve"):
		# Trayectoria curva (pasos en C de la entrada de cork)
		var u := clampf(float(skill.s), 0.0, 1.0)
		tdir = tdir.rotated(Vector3.UP, float(d.curve) * float(skill.side) * u * u * (3.0 - 2.0 * u))
	var hv: Vector3 = tdir * float(pw.travel) * float(smp.vel)
	var sw := float(smp.support)
	if sw > 0.0:
		# Manos apoyadas: el desplazamiento sale de pivotar sobre ellas
		var f0: Vector3 = skill.facing0
		var frame := Basis(Vector3.UP, atan2(-f0.x, -f0.z))
		var vs := frame * SkillLibrary.support_velocity(skill.id, float(skill.s), int(skill.side), float(skill.dur))
		hv = hv.lerp(vs, SkillLibrary._smooth(sw))
	if skill.id == "one_foot_cork":
		# Pivota sobre la media planta de apoyo: es el cuerpo el que rodea al pie, no al revés
		# (llega con el pie por delante y el peso pasa por encima de él antes de girar)
		var g1 := float(smp.yaw)
		skill.giro = g1
		var f0 := skill.facing0 as Vector3
		var lat := f0.cross(Vector3.UP).normalized() * 0.09 * float(skill.side)
		if not skill.has("apoyo"):
			skill.apoyo = global_position + f0 * 0.38 - lat          # donde ha caído la media planta
		var falta := pow(1.0 - clampf(float(skill.s) * float(skill.dur) / 0.26, 0.0, 1.0), 2.0)
		var va: Vector3 = (skill.apoyo as Vector3) + (lat - f0 * (0.1 + 0.28 * falta)).rotated(Vector3.UP, g1) - global_position
		hv = Vector3(va.x, 0.0, va.z).limit_length(4.0 * dt) / dt
	if skill.has("deriva"):
		hv = hv * 0.6 + (skill.deriva as Vector3).limit_length(0.3) * 14.0
		if pasada != Vector3.ZERO:      # la marcha no se clava con el pie: la planta resbala mientras gira encima y nunca lo devuelve atrás
			if not skill.has("resbala"): skill.resbala = clampf(float(pw.entry), 0.0, 3.5)
			var para: bool = skill.id != "axe" and not skill.has("postura")          # se queda: la inercia se gasta del todo
			skill.resbala = maxf(float(skill.resbala) - (4.5 if para else 3.0) * dt, 0.0 if para else minf(float(skill.resbala), 1.0))
			if skill.id != "axe": skill.planta += pasada * float(skill.resbala) * (1.0 - smoothstep(0.068, 0.23, float(skill.s) * float(skill.dur))) * dt
			var pide := float(skill.resbala)
			if skill.id == "axe":      # el empujón llega con el pie aún en el suelo, no al despegar
				var em := smoothstep(0.6, 1.0, float(skill.s))
				pide = lerpf(pide, AXE_HS, em)
				hv = hv.limit_length(lerpf(2.0, AXE_HS, em))
			elif not para:             # y la salida a correr, igual: acelera mientras empuja
				pide = lerpf(pide, 3.4, smoothstep(0.24, 0.42, float(skill.s) * float(skill.dur)))
			else:                      # se para: la velocidad solo baja, sin tirones al abrir la zancada
				# y al levantarse el cuerpo pasa encima del pie de delante: el de atrás da un paso de verdad
				pide = maxf(pide, 1.05 * sin(PI * clampf((float(skill.s) * float(skill.dur) - 0.8) / 0.62, 0.0, 1.0)))
				hv = hv.limit_length(maxf(pide, 0.35) + 0.25)
			hv += pasada * maxf(pide - hv.dot(pasada), 0.0)
	if d.has("clip"):
		# Movimiento reconstruido de vídeo: el jugador avanza justo lo que avanza el cuerpo; la carrera se frena en la zancada
		var cc := ClipCuerpo.carga(clip_skill())
		var tc := float(skill.s) * float(skill.dur) - CLIP_ENTRA
		var pc := cc.paso(maxf(tc - dt, 0.0), maxf(tc, 0.0)) * (0.907 / dt)
		if not skill.has("empuje"):
			skill.empuje = minf(horizontal_velocity().length(), 4.0)
		skill.empuje = move_toward(float(skill.empuje), 0.0, 26.0 * dt)
		if skill.id == "roundoff":
			# llega corriendo y no frena: de su velocidad a la de la captura, sin que patinen las manos
			# (desde parado no hay carrerilla: el paso de entrada y el vuelo hasta los pies son más cortos; con las manos apoyadas, igual)
			if not skill.has("v_in"): skill.v_in = minf(horizontal_velocity().length(), 4.5)
			if not skill.has("v0"): skill.v0 = minf(horizontal_velocity().length() / 4.0, 1.0)
			var corto := lerpf(0.3, 1.0, skill.v0) if tc < 0.17 else (lerpf(0.7, 1.0, skill.v0) if tc > 0.43 else 1.0)
			hv = hv.lerp(Vector3.UP.cross(tdir) * pc.x + tdir * maxf(pc.z * corto, float(skill.v_in) * (1.0 - smoothstep(0.05, 0.13, tc))), smoothstep(-0.02, 0.06, tc)) if tc < float(cc.marcas.get("fin", cc.dur)) else tdir * float(pw.travel) * float(smp.vel)
		else: hv = Vector3.UP.cross(tdir) * pc.x + tdir * (pc.z + float(skill.empuje))
	velocity = Vector3(hv.x, -1.0, hv.z)
	move_and_slide()
	if not is_on_floor():
		skill.air = float(skill.air) + dt
		if float(skill.air) > 0.12:
			# El suelo se acaba (borde): sigue como caída con la orientación de un cuerpo de pie
			_finish_skill(false)
			_enter_air("fall")
			return
	else:
		skill.air = 0.0
	# Recepción con los pies: el movimiento cuenta y se abre la ventana de enlace
	if not skill.linked and skill.s >= float(d.link_at):
		skill.linked = true
		var lp: Dictionary = skill.link
		var chained := not lp.is_empty()
		_emit_move(String(d.name), 1.0, {"difficulty": float(d.difficulty) + (0.3 if chained else 0.0),
			"chain": chained, "skill": skill.id, "power": pw})
		var lpw: Dictionary = pw.duplicate()
		lpw.skill_serial = skill_serial
		chain.open(skill.id, String(d.name), float(d.window) * (0.7 + 0.3 * float(d.stability)), lpw)
	if not skill.linked and intent.jump_pressed:
		# SALTO un poco antes de recibir: queda en cola (con su zona de la rueda) para el rebote
		if intent.flick != Vector2.ZERO or not skill.get("jump_q", false):
			skill.jump_flick = intent.flick      # (con el mortal ya en cola, SALTO no se lo quita)
		skill.jump_q = true
		skill.jump_double = intent.double_flip
	if not skill.linked and (intent.kick or intent.cork_request):
		# GIRO (piru) o CORK pulsados durante la rondada / flic-flac: salen en el rebote, con el
		# tirabuzón desde el despegue (antes caducaban y salía un backflip sin giro)
		if intent.kick:
			skill.kick_q = true
		if intent.cork_request:
			skill.cork_q = true
		if not skill.get("jump_q", false):
			skill.jump_q = true
			skill.jump_flick = intent.flick       # GIRO solo = piruetas en vertical en el rebote
	if skill.linked:
		if skill.get("jump_q", false):
			skill.jump_q = false
			jump_buffer = 0.1
			if skill.jump_flick != Vector2.ZERO:
				flick_buffer = skill.jump_flick
				flick_timer = 0.25
			if skill.get("jump_double", false):
				double_buffer = 0.25
			if skill.get("kick_q", false):
				kick_timer = 0.25
			if skill.get("cork_q", false):
				cork_buffer = 0.25
			skill.kick_q = false
			skill.cork_q = false
		if String(skill.id).begins_with("patada_"):
			if jump_buffer > 0.0 and flick_timer > 0.0 and TouchControls.sector_of(flick_buffer) == 1:
				axe_q = 0.6
				jump_buffer = 0.0
				flick_timer = 0.0
			if axe_q > 0.0 and float(skill.s) * float(skill.dur) >= 0.03:      # con el pie ya puesto: la patada con la que cae y el axe son el mismo movimiento
				_empieza_axe()
				return
		# Enlace en la recepción: SALTO (mortal con rebote) o un gesto (siguiente habilidad)
		if jump_buffer > 0.0:
			jump_buffer = 0.0
			var de_rondada: bool = skill.id in ["roundoff", "bhs"]
			rebota = {"clip": clip_skill(), "t": float(skill.s) * float(skill.dur) - CLIP_ENTRA, "dir": skill.power.dir, "v0": float(skill.get("v0", 0.0))} if skill.id == "roundoff" else {}
			_finish_skill(true)
			if not rebota.is_empty(): rebota.v = (rebota.dir as Vector3) * maxf(speed(), REBOTA_V * maxf(rebota.v0, minf(intent.move.length() * 1.2, 1.0))) + Vector3.DOWN      # viniendo en carrera, el mortal avanza como los de carrera
			_set_state(State.GROUND)
			# Contacto corto de rebote: el gesto de la rueda/deslizar que llega ahora aún cuenta
			jump_load = 0.06
			if sale_uno:
				jump_flip = _flip_kind(speed())
				if jump_flip in ["chutada", "cork"]:
					cork_side = one_foot_side      # patea la libre
				if patea_uno():
					jump_load = maxf(PATADA_T + carga_uno, 0.035)
					jump_load_total = jump_load
			jump_load_kind = "run" if speed() > 3.0 else "stand"
			_desde_rondada = de_rondada
			return
		if not chain_event.is_empty():
			var ev := chain_event
			chain_event = {}
			if _enlace_imposible(ev):
				skill.cae = true             # termina de caer de pie y entonces se vence: no corta la acrobacia a medias
				return
			libre_uno = _pierna_libre()
			_finish_skill(true)
			_set_state(State.GROUND)
			_ground_gesture(ev)
			if libre_uno != 0 and not skill.is_empty() and skill.id == "roundoff":
				skill.v0 = 0.8               # el paso lo empuja la pierna que lo ha recibido
				une_pide = 0.2
			libre_uno = 0
			return                       # la habilidad ya terminó (skill vacío): no seguir aquí
	if skill.id == "heroe" and BodyRig.heroe_t(skill) > 0.98 and intent.move.length() > 0.3:      # ya de pie: el joystick manda, no espera a que acabe de posar
		_finish_skill(true)
		_set_state(State.GROUND)
		return
	if String(skill.id).begins_with("patada_") and float(skill.s) * float(skill.dur) > 0.42 and intent.move.length() > 0.3:
		var corre := String(skill.get("postura", "")).ends_with("_corre")
		var va := _marcha_patada()
		sale_pie = ("r" if (skill.id == "patada_delante") == (int(skill.side) > 0) else "l") if corre else ""
		_finish_skill(true)            # con el pie ya en el suelo sigue corriendo: no se planta a posar
		_set_state(State.GROUND)
		facing = va
		velocity = va * (3.4 if corre else 2.2) + Vector3.DOWN
		une_pide = 0.16 if corre else 0.26
		return
	if skill.get("cae", false) and skill.id in ["one_foot", "one_foot_cork"] and float(skill.s) * float(skill.dur) > 0.2:      # sobre un pie no aguanta: se vence ya, no posa antes de caer
		one_foot_q = false
		_finish_skill(true)
		une_pide = 0.22
		_se_vence()
		return
	if skill.s >= 1.0 and not hold:
		if skill.id == "axe":
			_sale_axe()
			return
		if d.get("cork_takeoff", false):
			var side := int(skill.side)
			var via := String(skill.id)
			_finish_skill(true)
			_cork_takeoff(side, via)
			return
		if skill.id in ["one_foot", "one_foot_cork"]:
			one_foot_q = false                 # se acabó el segundo: apoya los dos pies
		var cae: bool = skill.get("cae", false)
		if String(skill.id).begins_with("patada_"): une_pide = 0.3      # de la parada al reposo se funde, no salta
		_finish_skill(not String(skill.id).begins_with("patada_"))
		_set_state(State.GROUND)
		if une_pide > 0.0: state_time = 1.1      # ya viene erguido: el reposo no vuelve a encogerse
		if cae: _se_vence()

## Mortal en carrera hacia un murete o un borde al alcance (chutada de muro a muro): ajusta la
## trayectoria para caer justo encima y la recepción es de precisión (clavada). Sin borde, nada.
func _aim_flip_at_edge() -> void:
	var hv := horizontal_velocity()
	var dir := hv.normalized() if hv.length() > 1.0 else ObstacleSensor.flat(facing).normalized()
	var edge := sensor.find_landing_edge(global_position, dir, 1.2, 5.5, 1.0, 2.5)
	if edge.is_empty() or edge.has("blocked"):
		return
	var tp: Vector3 = edge.pos
	# Muretes estrechos: apunta al centro de la parte de arriba (no al canto)
	var top_y := tp.y
	var w := 0.0
	while w < 0.8:
		var q := tp + dir * (w + 0.1)
		if sensor.ground_below(Vector3(q.x, top_y + 0.5, q.z), 1.0) < top_y - 0.15:
			break
		w += 0.1
	tp += dir * minf(w * 0.5, 0.35)
	var g := t.gravity * t.trick_gravity_mult
	var v := ObstacleSensor.flat(tp - global_position)
	var b := _ballistic(v.length(), tp.y - global_position.y, maxf(velocity.y, 6.0), g)
	var hs := clampf(float(b[1]), 0.5, 9.0)
	var to := v.normalized()
	velocity = Vector3(to.x * hs, float(b[0]), to.z * hs)
	jump_target = tp
	jump_hs = hs
	precision_t = 2.0

## CHUTADA (mortal chutado): patada como a un balón para despegar y después un backflip
## normal (agrupado, sobre su eje), sin tirabuzón. El GIRO durante el mortal lo convierte en cork (360, 540, 720...).
func _make_chutada() -> void:
	chutada_q = false
	if not tricks.active:
		tricks.apply_flick(Vector2(0, -1))
	tricks.style = "chutada"
	tricks.kick_side = cork_side
	tricks.linked = true

## Convierte el salto/caída actual en un CORK: mortal atrás fuera de eje con tirabuzón de 360 que
## arranca solo (el GIRO en el mismo sentido lo alarga a 540, 720...).
## CORK o CHUTADA pedidos en el último tramo antes de caer: ya no caben en este vuelo (giraban un instante en el aire y se
## perdían). Quedan para la recepción, igual que los mortales. En un cork sin 1 PIE, CORK sigue siendo el ST.
var cork_cae_t := 0.0
var cork_cae_chut := false
func _cork_para_despues(chut: bool) -> bool:
	if state != State.AIR or velocity.y >= 0.0 or tricks.style == "cork" and not one_foot_q and not chut: return false
	var tt := time_to_ground()
	if tt >= (LAND_FLIP_TIME if tricks.active else 0.16): return false
	if cork_cae_t <= 0.0: _marca_ritmo_vuelo()
	cork_cae_t = tt + 0.4
	cork_cae_chut = chut
	return true
func _suelta_cork_pedido(dt: float) -> void:
	if cork_cae_t <= 0.0: return
	cork_cae_t -= dt
	if state in [State.GROUND, State.SKILL]:
		cork_cae_t = 0.0
		intent.cork_request = true
		intent.jump_pressed = true
		jump_buffer = t.jump_buffer_time
		chutada_q = cork_cae_chut
		if chutada_q: chutada_t = 1.0
	elif state != State.AIR: cork_cae_t = 0.0

func _make_cork() -> void:
	if not tricks.active:
		tricks.apply_flick(Vector2(0, -1))
	tricks.style = "cork"
	tricks.linked = true
	tricks.twist_boost = 1.2
	if tricks.dir.get("twist", 0) == 0:
		tricks.apply_kick(cork_side)
	_cork_extra()

## Cork 720 dibujado (dos círculos al final del trazo): una vuelta más de tirabuzón.
func _cork_extra() -> void:
	if cork_more > 0:
		tricks.add_twist_halves(cork_more, int(tricks.dir.get("twist", cork_side)))
		cork_more = 0

## Despegue del CORK tras la entrada (tres pasos en C y patada al balón) o tras un ST: la patada
## da la inercia (salto algo más alto y la carrera de la curva) y el tirabuzón de 360 arranca solo;
## el joystick GIRO en el mismo sentido lo alarga (540, 720...).
func _cork_takeoff(side: int, via: String) -> void:
	cork_side = side
	jump_load = 0.0
	_fija_pasada(facing)
	# La patada eleva como los brazos de un mortal normal: nunca más alto que él
	velocity.y = t.jump_velocity + ((0.25 if chutada_q else 0.6) if via.begins_with("cork_swing") else (0.1 if chutada_q else 0.35)) + speed() * t.jump_speed_bonus * 0.5
	_enter_air("run")
	tricks.takeoff_detail = via
	tricks.linked = true
	tricks.twist_boost = 1.25
	tricks.apply_flick(Vector2(0, -1))
	if chutada_q:
		_make_chutada()              # misma patada y despegue, sin tirabuzón
		tricks.giro_entrada = 1.0
		# sin joystick cae casi donde salta; con él, la patada lo lleva hacia delante
		var av := pasada * CHUTADA_AVANCE * clampf(intent.move.length() / 0.6, 0.0, 1.0)
		velocity.x += av.x; velocity.z += av.z
	else:
		tricks.style = "cork"
		tricks.apply_kick(side)
		_cork_extra()
	st_queued = false
	if not queued_flip_btn.is_empty() and tricks.active:
		_air_flip_button(String(queued_flip_btn[0]), int(queued_flip_btn[1]))
	queued_flip_btn = []
	move_and_slide()

## Termina la habilidad: orientación de salida (media vuelta en rondada/raiz) y velocidad.
func _finish_skill(keep_speed: bool) -> void:
	if skill.is_empty():
		return
	var d := SkillLibrary.get_def(skill.id)
	var pw: Dictionary = skill.power
	var sale := float(d.exit_yaw) * float(skill.side)
	if skill.id == "one_foot_cork" and float(skill.s) < 1.0:
		sale = float(skill.get("giro", 0.0))          # enlaza a mitad de la media vuelta: sale hacia donde mira
		if pasada == Vector3.ZERO:          # dentro de una pasada gira el cuerpo, no la marcha
			pw.dir = (pw.dir as Vector3).rotated(Vector3.UP, sale)
			pw.exit_speed = float(pw.exit_speed) * (1.0 - 0.7 * absf(sale) / PI)
	facing = (skill.facing0 as Vector3).rotated(Vector3.UP, sale).normalized()
	if keep_speed:
		var edir: Vector3 = pw.dir
		if d.has("curve"):
			edir = edir.rotated(Vector3.UP, float(d.curve) * float(skill.side))
		var v: Vector3 = edir * float(pw.exit_speed)
		velocity = Vector3(v.x, -1.0, v.z)
	last_skill.exit_speed = float(pw.exit_speed)
	carga_uno = 0.0
	if skill.id in ["one_foot", "one_foot_cork"]:
		# La libre barre desde el contacto: el salto sigue ese barrido donde vaya; pasada la patada, vuelve antes atrás
		var tq := float(skill.s) * float(SkillLibrary.SKILLS[skill.id].dur)
		if skill.get("postura", "") == "one_foot_mortal" or skill.id == "one_foot_cork":
			carga_uno = -PATADA_T * clampf((tq + 0.07) / 0.39, 0.0, 1.0) if tq < PATADA_FIN else 0.12
	sale_uno = one_foot_q and skill.id in ["one_foot", "one_foot_cork"] and float(skill.s) < 1.0
	skill = {}
	skill_serial += 1

func _vault_point(s: float) -> Vector3:
	var p0: Vector3 = vault.p0
	if vault.kind == "Rendija":
		return Rendija.punto(vault, s)
	if vault.kind == "Bar Swing":
		return _bar_swing_point(s)
	if vault.kind == "Pole Spin":
		return _pole_spin_point(s)
	if vault.kind == "Plancha Over":
		# Plancha y, empujando, la cadera pasa por encima de las manos hacia el otro lado
		var ap: float = clampf(float(vault.front) - 0.42, 0.0, 0.5)
		var xo: float = ap * _sm(s / 0.3) + (float(vault.front) + 0.2 - ap) * _sm((s - 0.42) / 0.22)
		var lf: float = clampf((float(vault.top_y) - float(vault.y0)) * 0.55, 0.25, 0.7)
		var yo: float = float(vault.y0) + lf * _sm((s - 0.16) / 0.3)
		yo += (float(vault.top_y) + 0.22 - yo) * _sm((s - 0.42) / 0.2)
		var ho: Vector3 = p0 + vault.dir * xo
		return Vector3(ho.x, yo, ho.z)
	if vault.kind == "Plancha Back":
		# Se acerca al muro, sube la cadera sobre las manos (plancha) y vuelve atrás al empujar
		var appr: float = clampf(float(vault.front) - 0.42, 0.0, 0.5)
		var x: float = appr * _sm(s / 0.3) * (1.0 - _sm((s - 0.6) / 0.3)) - 0.18 * _sm((s - 0.65) / 0.35)
		var lift: float = clampf((float(vault.top_y) - float(vault.y0)) * 0.55, 0.25, 0.6)
		var y: float = float(vault.y0) + lift * _sm((s - 0.18) / 0.3) * (1.0 - _sm((s - 0.58) / 0.22)) + 0.12 * _sm((s - 0.8) / 0.2)
		var hp: Vector3 = p0 + vault.dir * x
		return Vector3(hp.x, y, hp.z)
	var horiz: Vector3 = p0 + vault.dir * vault.length * (_vault_avance(s) if vault.has("v0") and not vault.mount else s)
	if vault.kind == "Step Vault" and not vault.mount:
		# Paso encima: el pie de apoyo llega a la tapa (los pies a su altura al apoyar), cruza a
		# ras y baja al otro lado. Con la curva simple el pie quedaba por debajo de la tapa al
		# apoyar y había que levantar todo el cuerpo, que luego salía "saltando" de más.
		var ty: float = float(vault.top_y) + 0.02
		var sy: float = float(vault.y0) + (ty - float(vault.y0)) * _sm(s / 0.34)
		sy += (float(vault.y1) - ty) * _sm((s - 0.6) / 0.4) * _sm((s - 0.6) / 0.4)
		return Vector3(horiz.x, sy, horiz.z)
	var sb: float = vault.get("bate", 0.0)
	if vault.kind == "Reverse Vault" and not vault.mount and vault.has("hands"):
		return Vector3(horiz.x, _reverso_alto(s, sb), horiz.z)
	if sb > 0.0: s = clampf((s - sb) / (1.0 - sb), 0.0, 1.0)
	var y: float = (1.0 - s) * (1.0 - s) * vault.y0 + 2.0 * s * (1.0 - s) * vault.ctrl + s * s * vault.y1
	return Vector3(horiz.x, y, horiz.z)

## REVERSO: con la palma plantada el cuerpo sube a pulso, bajo, sobre ese brazo; al estirarse del todo lo lanza hacia arriba y vuela.
const REV_BRAZO := 0.66                  # m por debajo de la tapa que va la raíz al soltar la mano (hombro a un brazo de la piedra)
const REV_PICO := 0.06                   # y hasta dónde sube después, respecto a la tapa
func _reverso_alto(s: float, sb: float) -> float:
	var m1: float = vault.hands[0][2]
	var y0: float = vault.y0
	var y1: float = vault.y1
	var ya := maxf(float(vault.top_y) - REV_BRAZO, y0 + 0.12)
	var yp := maxf(float(vault.top_y) + REV_PICO, ya + 0.3)
	var a := sqrt(yp - ya)
	var sp := m1 + (1.0 - m1) * a / (a + sqrt(maxf(yp - y1, 0.01)))      # momento del punto más alto
	if s >= m1:
		var k := (s - sp) / ((sp - m1) if s < sp else (1.0 - sp))
		return yp - (yp - (ya if s < sp else y1)) * k * k
	if s <= sb: return y0
	var u := (s - sb) / maxf(m1 - sb, 0.01)
	var v1 := 2.0 * (yp - ya) / (sp - m1) * (m1 - sb)                      # sale con la velocidad con la que va a volar
	return lerpf(y0, ya, (3.0 - 2.0 * u) * u * u) + v1 * (u * u * u - u * u)

static func _sm(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

## Mortal que sale de un vault (kong + backflip, etc.). Empieza cuando las piernas van por la mitad
## del obstáculo y sigue con la MISMA velocidad, altura y gravedad que traía el paso: solo se suma el
## empujón de manos, unos pocos centímetros, si se pidió antes de soltar el obstáculo. Pedido con las
## manos ya fuera no hay de dónde impulsarse: ni un centímetro de más.
const VAULT_FLIP_KINDS := ["Kong Vault", "Double Kong", "Kash Vault", "Dive Kong", "Speed Vault", "Dash Vault",
	"Lazy Vault", "Step Vault", "Thief Vault", "Reverse Vault"]
const VAULT_PUSH_MIN := 0.0              # sin empujón: la altura es la que llevaba y desde ahí cae
const VAULT_PUSH_MAX := 2.0              # obstáculo muy bajo: ~20 cm, lo justo para que la cabeza pase
const VAULT_FLIP_AIR := 0.46             # s de vuelo que necesita un mortal agrupado (el cuerpo no sube: BodyRig._vault_exit_height)

func _vault_wants_flip() -> bool:
	return vault.get("gainer", false) or vault.flick != Vector2.ZERO or vault.get("cork", false) or vault.get("kick", false) \
		or not (vault.get("twists", []) as Array).is_empty()

## Momento del vault en el que los pies van por la mitad del obstáculo.
func vault_mid() -> float:
	return clampf((float(vault.front) + float(vault.depth) * 0.5) / maxf(float(vault.length), 0.1), 0.3, 0.8)

## Kong + mortal atrás: el giro nace del empuje de las manos, no después. Momento en que sueltan el obstáculo.
func kong_flip_s() -> float:
	if String(vault.get("kind", "")) != "Kong Vault" or not (vault.get("gainer", false) or (vault.get("flick", Vector2.ZERO) as Vector2).y < -0.5):
		return -1.0
	var a := float(vault.hands[0][3]) if vault.has("hands") else 0.0
	return clampf((float(vault.front) + float(vault.depth) * a + GAINER_SUELTA) / maxf(float(vault.length), 0.1), 0.25, vault_mid())

const GAINER_SUELTA := -0.38              # m: el cuerpo está justo sobre las manos al empujar
const GAINER_HS := 4.8                   # conserva casi toda la carrera

func _vault_flip_exit() -> void:
	var s := vault_progress()
	var de_kong := kong_flip_s() >= 0.0 and float(vault.get("ask_s", 0.0)) < kong_flip_s() + 0.04
	var dir: Vector3 = vault.dir
	var hs := clampf(float(vault.length) / maxf(float(vault.duration), 0.1), 2.0, t.sprint_speed)
	if vault.get("edge", false):
		hs = minf(hs, VAULT_POP_MAX_HS)
	var g := _air_gravity_base()
	var drop := maxf(global_position.y - float(vault.get("land_y", float(vault.top_y) - 0.6)), 0.0)
	var vy := VAULT_PUSH_MIN
	while vy < VAULT_PUSH_MAX and (vy + sqrt(vy * vy + 2.0 * g * drop)) / g < VAULT_FLIP_AIR:
		vy += 0.05
	if de_kong and not vault.get("edge", false):
		hs = minf(hs, GAINER_HS)
	# El cuerpo no sube (tope en BodyRig._vault_exit_height); los pies aguantan lo justo para librar el canto de salida
	var falta := float(vault.front) + float(vault.depth) + 0.36 - ObstacleSensor.flat(global_position - vault.p0).dot(dir)
	if falta > 0.0:
		var tc := falta / hs
		# con margen y siempre hacia arriba: rozando la tapa, el cuerpo se quedaba pegado encima y el mortal no salía (kong manteniendo SALTO)
		vy = maxf(vy, clampf((float(vault.top_y) + 0.12 - global_position.y) / tc + 0.5 * g * tc, 0.7, 2.6))
	velocity = dir * hs + Vector3.UP * vy
	facing = dir
	var v := vault
	_enter_air("vault")
	tricks.reset("vault", hs)
	tricks.takeoff_detail = String(v.kind)
	tricks.travel_speed = hs
	ledge_cooldown = 0.6
	if v.get("cork", false):
		_make_cork()
	elif v.get("gainer", false):
		_apply_jump_flick(Vector2(0, -1), true)
		mad_axis = -2
	elif v.flick != Vector2.ZERO:
		_apply_jump_flick(v.flick, not intent.stick_twist)
		mad_axis = TouchControls.sector_of(v.flick)
	if tricks.active:
		mad_stage = 2
	if v.get("kick", false):
		tricks.apply_kick(_kick_dir())
	for ev in v.get("twists", []):
		tricks.add_twist_turn(int(ev), time_to_ground(), t)
	move_and_slide()

## Plancha pasando el muro: las manos empujan y el mortal atrás cae al otro lado.
func _gainer_exit() -> void:
	var p := global_position
	var dir: Vector3 = vault.dir
	var along := ObstacleSensor.flat(p - vault.p0).dot(dir)
	var rem := maxf(float(vault.front) + float(vault.depth) + 0.8 - along, 0.6)
	var top_y: float = vault.top_y
	var land_y: float = vault.get("land_y", top_y - 0.6)
	var g := t.gravity * t.trick_gravity_mult
	var apex := maxf(top_y + 1.1, p.y + 0.75)
	var vy := sqrt(2.0 * g * (apex - p.y))
	var tt := vy / g + sqrt(2.0 * maxf(apex - land_y, 0.1) / g)
	var hs := clampf(rem / tt, 1.2, 7.0)
	velocity = dir * hs + Vector3.UP * vy
	facing = dir
	_enter_air("vault")
	tricks.takeoff_detail = "plancha_over"
	_apply_jump_flick(Vector2(0, -1), true)
	mad_stage = 2
	mad_axis = -2
	ledge_cooldown = 0.6
	move_and_slide()

## Plancha back: tras la plancha sobre el muro bajo, empuja con los brazos, queda de pie en el
## aire y mete un mortal atrás, cayendo en el mismo lado desde el que empezó.
func _plancha_exit() -> void:
	var dir: Vector3 = vault.dir
	velocity = -dir * 0.9 + Vector3.UP * t.jump_velocity * 0.98
	facing = dir
	_enter_air("stand")
	tricks.takeoff_detail = "plancha"
	_apply_jump_flick(Vector2(0, -1), true)
	mad_stage = 2
	mad_axis = -2
	ledge_cooldown = 0.6
	move_and_slide()

## ATRÁS parado delante de un muro bajo (hasta ~1,4 m, pegado a él): PLANCHA BACK. Sin empujar
## el joystick cae en el mismo lado; empujando hacia el muro, pasa por encima y cae al otro lado.
func _try_plancha_back() -> bool:
	if speed() > 3.0:
		return false                             # (al empezar a andar hacia el muro aún vale: pegado = plancha)
	var dir := ObstacleSensor.flat(facing).normalized()
	var info := sensor.probe_vault(global_position, dir, 1.5, 1.45, 0.35)
	if info.is_empty() or float(info.dist) > 0.95 or float(info.height) > 1.42:
		return false
	var wish := wish_dir()
	var push := wish.length() > 0.4 and wish.normalized().dot(dir) > 0.5
	var passable: bool = not info.mount and float(info.depth) <= LONG_TOP
	var over := push and passable
	vault = {"kind": "Plancha Over" if over else "Plancha Back", "p0": global_position, "dir": dir,
		"length": float(info.dist), "duration": 0.95 if over else 0.9,
		"y0": global_position.y, "y1": global_position.y, "ctrl": global_position.y, "exit_speed": 0.0,
		"mount": false, "jump_queued": false, "flick": Vector2.ZERO, "top_y": float(info.top_y),
		"front": float(info.dist), "depth": minf(float(info.depth), LONG_TOP) if over else minf(float(info.depth), 0.5),
		"land_y": float(info.land_y) if over else global_position.y, "gainer": over, "pop": PLANCHA_OVER_POP}
	tricks.reset("vault", 0.0)
	_set_state(State.VAULT)
	return true

## Muro demasiado alto para un vault o una plancha: ATRÁS corriendo = wall flip (sube un paso por
## la pared y mortal atrás); parado pegado = palm flip. Nunca un saltito que se estrella.
func _try_high_wall_flip(moving: bool) -> bool:
	if not _skill("wall_flip"):
		return false
	var dir := ObstacleSensor.flat(horizontal_velocity() if moving else facing).normalized()
	if dir == Vector3.ZERO:
		return false
	var hit := sensor.probe_front_wall(global_position, dir, 1.4 if moving else 1.0, 1.0)
	if hit.is_empty():
		return false
	# Impulso en la pared (un paso en carrera, las manos parado) y mortal atrás alejándose de ella
	facing = dir
	var up := t.jump_velocity * (1.12 if moving else 1.0)
	velocity = -dir * (WALL_FLIP_HS if moving else 1.0) + Vector3.UP * up
	_enter_air("wall")
	tricks.takeoff_detail = "wallclimb" if moving else "palm"
	_apply_jump_flick(Vector2(0, -1), true)
	mad_stage = 2
	mad_axis = -2
	wall_cooldown = 0.5
	ledge_cooldown = 0.6
	move_and_slide()
	return true

## ATRÁS corriendo hacia un obstáculo (o parado empujando hacia una valla): kong gainer. Corriendo
## hacia el borde de una altura: apoya las manos en el borde y gira hacia atrás en la caída.
func _try_gainer_start() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var wish := wish_dir()
	var moving := spd > 1.5
	if not moving:
		return false                             # parado: la plancha back (pasando el muro si empujas)
	var dir := hv / spd
	# Mira algo más lejos que un vault normal: pulsado un poco antes de llegar, queda pedido y
	# el kong gainer sale al llegar al obstáculo (no un mortal que choca contra la valla)
	var info := sensor.probe_vault(global_position, dir, maxf(spd, 3.0) + (7.0 if moving else 0.0), t.vault_max_height, t.vault_min_height)
	if not info.is_empty() and not info.mount and float(info.dist) < (3.2 if moving else 1.1):
		gainer_q = 0.7
		facing = dir
		if _try_vault():
			return true
		vault_buffer = 0.7                       # aún lejos: se intenta en cada paso hasta llegar
		return true
	if not moving or spd < 3.0:
		return false
	for k in [0.45, 0.75, 1.05, 1.35]:
		var q: Vector3 = global_position + dir * k
		var gy := sensor.ground_below(q + Vector3.UP * 0.5, 8.0)
		if gy < global_position.y - 0.9:
			_start_edge_gainer(dir, k, gy if gy != -INF else global_position.y - 6.0, spd)
			return true
	return false

func _start_edge_gainer(dir: Vector3, k: float, land_y: float, spd: float) -> void:
	var front := maxf(k - 0.3, 0.12)
	var top_y := global_position.y
	var length := front + 0.45
	var y0 := global_position.y
	var y1 := top_y - 0.25
	var peak := top_y + 0.3
	vault = {"kind": "Kong Vault", "p0": global_position, "dir": dir, "length": length,
		"duration": clampf((front + 0.2) / maxf(spd, 4.0) / GAINER_POP, 0.35, 0.8),
		"y0": y0, "y1": y1, "ctrl": 2.0 * peak - 0.5 * (y0 + y1), "exit_speed": spd,
		"mount": false, "jump_queued": false, "flick": Vector2.ZERO, "top_y": top_y,
		"front": front, "depth": 0.25, "land_y": land_y, "gainer": true, "edge": true}
	facing = dir
	tricks.reset("vault", spd)
	_set_state(State.VAULT)

const VAULT_POP_MAX_HS := 4.6     # velocidad horizontal máxima del empuje para un mortal al salir de un vault

func vault_progress() -> float:
	return clampf(state_time / maxf(vault.get("duration", 1.0), 0.01), 0.0, 1.0) if state == State.VAULT else 0.0

func _state_vault(dt: float) -> void:
	var s := vault_progress()
	if jump_buffer > 0.0 and s > 0.55:
		vault.jump_queued = true
		jump_buffer = 0.0
	if intent.flick != Vector2.ZERO:
		vault.flick = intent.flick
	if intent.cork_request:
		vault.cork = true
	if intent.kick:
		vault.kick = true
	var prev := global_position
	var p := _vault_point(s)
	var flipping: bool = not vault.mount and String(vault.kind) in VAULT_FLIP_KINDS and _vault_wants_flip()
	if flipping:
		if not vault.has("ask_s"):
			vault["ask_s"] = s
		# Golpea el obstáculo con más fuerza: los pies suben lo justo para quedar por encima de la tapa
		vault["lift"] = minf(float(vault.get("lift", 0.0)) + dt / (0.05 if kong_flip_s() >= 0.0 else 0.1), 1.0)
		var over := float(vault.front) + float(vault.depth) + CAPSULE_RADIUS > float(vault.length) * s
		if over:
			p.y += maxf(float(vault.top_y) + 0.03 - p.y, 0.0) * _sm(float(vault.lift)) * _sm((s - 0.15) / 0.25)
		elif float(vault.lift) < 1.0:
			p.y = maxf(p.y, minf(prev.y, float(vault.top_y) + 0.03))
	global_position = p
	velocity = (p - prev) / maxf(dt, 0.001)
	if flipping and s >= (kong_flip_s() if kong_flip_s() >= 0.0 else vault_mid()) and float(vault.lift) >= 1.0 and s < 0.97:
		_vault_flip_exit()
		return
	if vault.kind == "Pole Spin":
		# Mira siempre en la dirección de la vuelta (tangente al círculo)
		facing = (vault.dir as Vector3).rotated(Vector3.UP, -float(vault.side) * pole_spin_angle()).normalized()
	if vault.kind == "Plancha Over" and s >= PLANCHA_OVER_POP:
		_gainer_exit()
		return
	if vault.kind == "Plancha Back" and s >= 1.0:
		_plancha_exit()
		return
	if s >= 1.0:
		var exit: Vector3 = vault.dir * vault.exit_speed
		if vault.get("lanzado", false) and not vault.mount:      # lo que sobraba del último fotograma también se avanza: sin parón al caer
			move_and_collide(exit * clampf(dt - (p - prev).length() / maxf(exit.length(), 0.1), 0.0, dt))
		if vault.get("cabeza", false):           # de cabeza por la rendija: manos al suelo y rueda
			velocity = Vector3(exit.x, -1.0, exit.z)
			_set_state(State.GROUND)
			_start_roll(true)
			roll_pitch0 = Rendija.GIRO_FIN
			_emit_move("Dive Roll", 1.0, {"difficulty": 0.3})
			return
		if vault.kind == "Turn Vault":
			facing = -vault.dir          # termina de cara al obstáculo
			ledge_cooldown = 0.6         # no se vuelve a agarrar al borde que acaba de pasar
		velocity = Vector3(exit.x, 0.0 if vault.mount else -1.0, exit.z)
		if vault.mount:
			if float(vault.exit_speed) < 3.4:
				stick_t = STICK_TIME             # encima de una superficie corta: clava los pies
				stick_cap = float(vault.exit_speed)
			_set_state(State.GROUND)
			move_and_slide()
			if not is_on_floor():
				_enter_air("fall")
			return
		var kpt: Vector3 = vault.get("kp_target", Vector3.INF)
		if kpt == Vector3.INF and one_foot_q:
			kpt = zancada.apoyo_tras_gato(vault.dir)      # gato a un pie: va al apoyo de delante
		if kpt != Vector3.INF and vault.flick == Vector2.ZERO and not vault.get("cork", false) and not vault.get("kick", false) \
				and vault.get("twists", []).is_empty():
			_kong_precision_exit(kpt)
			return
		_enter_air("vault")
		var cork_q: bool = vault.get("cork", false)
		var kick_q: bool = vault.get("kick", false)
		var twq: Array = vault.get("twists", [])
		if vault.flick != Vector2.ZERO or cork_q or kick_q or not twq.is_empty():
			# Con las manos ya fuera del obstáculo no hay impulso: el mortal pedido sale al recepcionar
			if not cork_q and not kick_q and twq.is_empty() and time_to_ground() < VAULT_FLIP_AIR - 0.12:
				land_flip_q = TouchControls.sector_of(vault.flick)
				land_flip_t = 0.6
				return
			air_kind = "vault"
			tricks.reset("vault", vault.exit_speed)
			tricks.takeoff_detail = vault.kind
			if cork_q:
				_make_cork()
			elif vault.flick != Vector2.ZERO:
				_apply_jump_flick(vault.flick, not intent.stick_twist)
			if kick_q:
				tricks.apply_kick(_kick_dir())
			for ev in twq:
				tricks.add_twist_turn(int(ev), time_to_ground(), t)

const KONG_PREC_REACH := 3.6         # hasta dónde, pasada la caja, llega una kong precisión (m)

## Salida de una kong precisión: vuelo de precisión (arco bajo) hasta el borde del apoyo; la
## recepción la clava como un salto de precisión.
func _kong_precision_exit(target: Vector3) -> void:
	var dir: Vector3 = vault.dir
	var dist := maxf(ObstacleSensor.flat(target - global_position).dot(dir), 0.3)
	var b := _ballistic(dist, target.y - global_position.y, PRECISION_VY)
	var hs := minf(float(b[1]), KONG_PREC_MAX_HS)
	velocity = dir * hs + Vector3.UP * float(b[0])
	jump_target = target
	jump_hs = hs
	facing = dir
	_enter_air("precision")
	tricks.takeoff_detail = String(vault.kind)
	precision_t = 2.0
	move_and_slide()

const KONG_PREC_MAX_HS := 7.0

# ---------------------------------------------------------------- paredes

func _try_wall_run() -> bool:
	if wall_cooldown > 0.0:
		return false
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < t.wallrun_min_speed:
		return false
	var dir := hv / spd
	for side in [1.0, -1.0]:
		var hit := sensor.probe_side_wall(global_position, dir, side)
		if hit.is_empty():
			continue
		var n: Vector3 = ObstacleSensor.flat(hit.normal).normalized()
		if last_wall_normal.dot(n) > 0.9:
			continue   # misma pared que acabamos de dejar: hay que tocar suelo u otra pared
		if absf(dir.dot(n)) > 0.66:
			continue
		var tangent := (dir - n * dir.dot(n)).normalized()
		wall = {"normal": n, "side": side, "tangent": tangent, "speed": maxf(spd, t.wallrun_min_speed),
			"point": hit.position}
		velocity.y = maxf(velocity.y, t.wallrun_up_boost)
		facing = tangent
		last_wall_normal = n
		tricks.reset("wall", spd)
		_set_state(State.WALLRUN)
		_emit_move("Wall Run", 1.0, {})
		return true
	return false

func _state_wallrun(dt: float) -> void:
	var n: Vector3 = wall.normal
	var hit := sensor.probe_front_wall(global_position, -n, 1.1, 1.0)
	if hit.is_empty() or state_time > t.wallrun_max_time:
		wall_cooldown = 0.3
		_enter_air("wallrun_end")
		tricks.takeoff_kind = "wall"
		return
	n = ObstacleSensor.flat(hit.normal).normalized()
	wall.normal = n
	var tangent: Vector3 = wall.tangent
	tangent = (tangent - n * tangent.dot(n)).normalized()
	wall.tangent = tangent
	wall.speed = move_toward(wall.speed, t.wallrun_min_speed * 0.8, 1.6 * dt)
	var gscale := lerpf(t.wallrun_gravity, 1.1, clampf(state_time / t.wallrun_max_time, 0.0, 1.0))
	velocity.y -= t.gravity * gscale * dt
	var dist: float = hit.distance
	var stick := (dist - (CAPSULE_RADIUS + 0.04)) * 10.0
	var hv: Vector3 = tangent * wall.speed - n * stick
	velocity.x = hv.x
	velocity.z = hv.z
	facing = tangent
	if jump_buffer > 0.0 or intent.flick != Vector2.ZERO:
		jump_buffer = 0.0
		var out: Vector3 = tangent * wall.speed * 0.9 + n * t.walljump_push
		velocity = Vector3(out.x, t.walljump_up, out.z)
		facing = ObstacleSensor.flat(out).normalized()
		wall_cooldown = 0.25
		_enter_air("wall")
		tricks.takeoff_detail = "wallrun"
		_emit_move("Wall Jump", 1.0, {})
		if intent.flick != Vector2.ZERO:
			tricks.apply_flick(intent.flick)
		return
	if not intent.jump_held and state_time > 0.15:
		wall_cooldown = 0.3
		_enter_air("wallrun_end")
		return
	move_and_slide()
	if is_on_floor():
		_land()

const TICTAC_MAX_HS := 2.7

func _try_tic_tac() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	if spd < 3.0 or wall_cooldown > 0.0:
		return false
	var dir := hv / spd
	var hit := sensor.probe_front_wall(global_position, dir, 1.0, 0.9)
	if hit.is_empty():
		# también se puede patear una pared que está ligeramente de lado
		for side in [1.0, -1.0]:
			var d2 := dir.rotated(Vector3.UP, -side * deg_to_rad(40.0))
			hit = sensor.probe_front_wall(global_position, d2, 0.95, 0.9)
			if not hit.is_empty():
				break
	if hit.is_empty():
		return false
	var n: Vector3 = ObstacleSensor.flat(hit.normal).normalized()
	var ang := rad_to_deg(dir.angle_to(-n))
	if ang < 18.0 or ang > 75.0:
		return false
	var reflected := dir - 2.0 * dir.dot(n) * n
	var tangent := (dir - n * dir.dot(n)).normalized()
	var out := (reflected * 0.45 + tangent * 0.55).normalized()
	# Patada a la pared: cambia de dirección y gana algo de altura, pero no sale lanzado
	# (antes conservaba toda la carrera y subía 1,9 m: recorría casi 8 m en el aire)
	last_wall_normal = n
	escalada.tictac(hit.position, n, out, out * clampf(spd * 0.5, 2.1, TICTAC_MAX_HS) + Vector3.UP * t.tictac_up)
	return true

func _try_wall_climb() -> bool:
	var hv := horizontal_velocity()
	var spd := hv.length()
	var dir := hv / spd if spd > 0.5 else facing
	var hit := sensor.probe_front_wall(global_position, dir, 0.85, 1.0)
	if hit.is_empty():
		return false
	var n: Vector3 = ObstacleSensor.flat(hit.normal).normalized()
	if dir.dot(-n) < 0.72:
		return false
	if spd < 2.0 and state == State.AIR:
		return false
	# Pared demasiado baja = es un obstáculo, no para trepar.
	if sensor.probe_front_wall(global_position, dir, 0.85, 1.9).is_empty():
		return false
	wall = {"normal": n, "speed": spd}
	velocity = Vector3(0.0, t.wallclimb_speed + minf(spd, t.sprint_speed) * 0.2, 0.0)
	facing = -n
	jump_buffer = 0.0
	tricks.reset("wall", 0.0)
	_set_state(State.WALLCLIMB)
	if palm_t <= 0.0:
		_emit_move("Wall Climb", 1.0, {})
	return true

func _state_wallclimb(dt: float) -> void:
	var n: Vector3 = wall.normal
	velocity.y -= t.gravity * 0.55 * dt
	var hit := sensor.probe_front_wall(global_position, -n, 0.9, 1.0)
	if not hit.is_empty():
		var stick: float = (hit.distance - (CAPSULE_RADIUS + 0.04)) * 10.0
		velocity.x = -n.x * stick
		velocity.z = -n.z * stick
	if intent.flick == Vector2.ZERO and _try_ledge(true):
		return
	if palm_t <= 0.0 and escalada.al_vuelo(n):
		return
	if jump_buffer > 0.0 and palm_t <= 0.0 and intent.flick == Vector2.ZERO and escalada.pared_lateral(n):
		return
	if intent.jump_pressed and palm_t <= 0.0 and intent.flick == Vector2.ZERO and flick_timer <= 0.0 and wish_dir().dot(n) < 0.3 and not hit.is_empty() and trepar.empieza(n, hit.position):
		return                             # subiendo por la pared, otro SALTO: se queda agarrado y escala
	if jump_buffer > 0.0 or intent.flick != Vector2.ZERO:
		jump_buffer = 0.0
		var palm := palm_t > 0.0
		# Impulso de un atleta real (~0,8-0,9 s en el aire): antes salía a 6-7 m/s y flotaba
		var wish := wish_dir()
		# Mortal desde la pared: cae cerca del muro (≤1,8 m). Solo tirando del joystick hacia
		# fuera (para lanzarse lejos a propósito) sale con más distancia.
		var away := wish.dot(n) > 0.4 and not palm
		velocity = n * (1.3 if palm else (3.0 if away else 1.5)) + Vector3.UP * (4.5 if palm else 5.3)
		if wish.dot(n) > 0.4 and not palm:
			facing = n                     # gira y sale de cara
		_enter_air("wall")
		tricks.takeoff_detail = "palm" if palm else "wallclimb"
		ledge_cooldown = maxf(ledge_cooldown, 0.6)   # el mortal sale de la pared: no se agarra al borde
		if not palm:
			_emit_move("Wall Kick", 1.0, {})
		palm_t = 0.0
		if intent.flick != Vector2.ZERO:
			tricks.apply_flick(intent.flick)
		return
	if state_time > t.wallclimb_time or hit.is_empty() or velocity.y < -2.0:
		wall_cooldown = 0.25
		_enter_air("fall")
		return
	move_and_slide()

# ---------------------------------------------------------------- bordes

var jump_t_empuja := 0.0
func _try_ledge(from_climb := false) -> bool:
	if ledge_cooldown > 0.0:
		return false
	if velocity.y > 4.5 and not from_climb:
		return false
	if not from_climb and state == State.AIR and velocity.y <= 0.5 \
			and global_position.y - sensor.ground_below(global_position + Vector3.UP * 0.3) < 0.35:
		return false                             # con el suelo bajo los pies no se cuelga (quedaba con los pies bajo tierra)
	var hv := horizontal_velocity()
	var dir := facing
	if hv.length() > 1.0:
		dir = hv.normalized()
	var wish := wish_dir()
	var va := jump_t_empuja > 0.0                 # saltó empujando hacia aquí: soltar el joystick un instante antes de llegar no lo anula
	var bajo := state == State.AIR and not from_climb and va and velocity.y < 1.5 and air_kind != "fall"
	var info := sensor.probe_ledge(global_position, dir, bajo)
	if info.is_empty() and wish.length() > 0.3:
		dir = wish.normalized()
		info = sensor.probe_ledge(global_position, dir, bajo)
	if info.is_empty():
		return false
	var n: Vector3 = info.normal
	if dir.dot(-n) < 0.5:
		return false
	var rel: float = info.rel
	var into := -n
	if rel <= 1.15 and info.can_stand and not from_climb and grab_buffer <= 0.0 and vault_buffer <= 0.0 \
			and float(info.top_y) - sensor.ground_below(global_position + Vector3.UP * 0.3) < SUPERFICIE_ALTO + (0.0 if va else 0.1):
		return false                             # algo bajo con el suelo al lado: ha saltado y cae, no trepa
	if rel <= 1.15 and info.can_stand:
		_start_climb(info, t.mantle_time, "Mantle")
		return true
	if rel > 1.15 and rel <= 2.35:
		var wp: Vector3 = info.wall_point
		# Muro tan bajo que colgado los pies tocarían el suelo: se sube (o no se agarra)
		var floor_y := sensor.ground_below(Vector3(wp.x, info.top_y - 0.3, wp.z) + n * (CAPSULE_RADIUS + 0.05))
		if info.top_y - floor_y < HANG_REACH + 0.05:
			if info.can_stand and not from_climb and vault_pref != "" and vault_pref_t > 0.0 and hv.length() >= t.run_speed * 0.8 and _try_vault():
				return true                      # con carrera: sube de un salto (kong up), no trepa
			if info.can_stand:
				_start_climb(info, t.climb_up_time, "Climb Up")
				return true
			return false
		hang = {"top_y": info.top_y, "normal": n, "wall_point": wp, "can_stand": info.can_stand}
		if info.get("body") is AnimatableBody3D:
			hang.body = info.body                  # borde que se mueve (losa, contrapeso): va con él
			hang.body_pos = (info.body as Node3D).global_position
		# Cornisa que vuela sobre la pared: se cuelga de su canto, no con la cabeza metida en ella
		var canto := Vector3(wp.x, info.top_y - 0.04, wp.z)
		var labio := sensor.ray(canto + n * 0.62, canto + n * 0.02)
		if not labio.is_empty() and (labio.normal as Vector3).dot(n) > 0.7:
			wp = Vector3(labio.position.x, wp.y, labio.position.z)
			hang.wall_point = wp
		var grab_speed := hv.length()
		global_position = Vector3(wp.x, info.top_y - HANG_REACH, wp.z) + n * (CAPSULE_RADIUS + 0.05)
		velocity = Vector3.ZERO
		facing = into
		tricks.reset("ledge", 0.0)
		_set_state(State.HANG)
		_emit_move("Cat Leap" if grab_speed > 3.5 and not from_climb else "Ledge Grab", 1.0, {})
		return true
	return false

func _start_climb(info: Dictionary, duration: float, name: String) -> void:
	duration /= poderes.trepa
	var n: Vector3 = info.normal
	var wp: Vector3 = info.wall_point
	var top_y: float = info.top_y
	# Fondo real de la parte de arriba (justo donde apoya las manos): un muro fino o una valla no
	# da para meterse 45 cm; acaba de pie encima, en el centro, sin caerse por el otro lado
	var depth := 0.0
	var dd := 0.05
	while dd <= 1.2:
		var q := Vector3(wp.x, 0.0, wp.z) - n * dd
		var h := sensor.ray(Vector3(q.x, top_y + 0.3, q.z), Vector3(q.x, top_y - 0.15, q.z))
		if h.is_empty() or absf(float(h.position.y) - top_y) > 0.08:
			break
		depth = dd
		dd += 0.05
	var inset := clampf(depth * 0.5, 0.06, 0.45) if depth < 0.9 else 0.45
	var target := Vector3(wp.x, top_y + 0.02, wp.z) - n * inset
	var r := {}
	if depth < 0.6:
		r = _rail_from_top(Vector3(target.x, top_y, target.z))
		if not r.is_empty():
			var ax: Vector3 = r.axis
			var a: Vector3 = r.a
			var sp := clampf((target - a).dot(ax), float(r.s0) + 0.2, float(r.s1) - 0.2)
			var on := a + ax * sp
			target = Vector3(on.x, float(r.y), on.z)
	climb = {"from": global_position, "to": target, "duration": duration, "top_y": top_y, "normal": n,
		"depth": depth, "rail": r}
	velocity = Vector3.ZERO
	facing = -n
	_set_state(State.CLIMB_UP)
	_emit_move(name, 1.0, {})

func _state_hang(dt: float) -> void:
	var n: Vector3 = hang.normal
	var tangent := n.cross(Vector3.UP).normalized()
	var wish := wish_dir()
	var lateral := wish.dot(tangent)
	var bar: bool = hang.get("bar", false)
	if bar and hang.has("pivot"):
		_bar_swing(dt)
		return
	if hang.has("body") and not _hang_follow():
		return
	if hang.has("paso"):
		_hang_paso(dt)
		return
	if bar and (jump_buffer > 0.0 or intent.flick != Vector2.ZERO) and state_time > 0.08:
		# Barra: soltarse balanceando hacia delante (lache), con mortal si hay botón de mortal
		jump_buffer = 0.0
		velocity = -n * 5.0 + Vector3.UP * 4.2
		ledge_cooldown = 0.45
		_enter_air("ledge")
		tricks.takeoff_kind = "wall"
		_emit_move("Lache", 1.0, {"difficulty": 0.5})
		if intent.flick != Vector2.ZERO:
			tricks.apply_flick(intent.flick)
		return
	if intent.jump_pressed and not bar and state_time < 0.25 and not hang.has("esc") and not hang.has("visto") and wish.dot(n) < 0.3 and absf(lateral) < 0.5:
		hang.visto = true                      # es el segundo toque, el de agarrarse: ya se había agarrado solo
		jump_buffer = 0.0
		return
	if not bar and not hang.has("body") and state_time > 0.05 and jump_buffer <= 0.0:
		trepar.n = n
		var mv := trepar.mando()
		if absf(mv.x) > 0.35 and mv.y > 0.35 and state_time > 0.12 and trepar.sigue_arriba(n, hang.top_y, signf(mv.x)):
			return
		if absf(mv.x) > 0.35 and mv.y < -0.35 and state_time > 0.12 and trepar.baja_de_borde(n, hang.top_y, signf(mv.x)):
			return
		if absf(mv.x) > 0.35 and absf(mv.x) > absf(mv.y) * 0.8:
			var ag: Dictionary = hang.get("esc", {})
			if ag.is_empty():
				ag = escalada.busca(global_position, -n, 1.8, 2.5, 0.9)
			trepar.pasos = 0
			if not ag.is_empty() and trepar.cornisa(ag, mv.x):
				return
			if state_time > 0.12 and trepar.sigue_pared(mv):
				return
		elif mv.y < -0.6 and state_time > 0.25 and trepar.baja_de_borde(n, hang.top_y):
			return
		elif mv.y > 0.6 and state_time > 0.25 and not hang.can_stand and trepar.sigue_arriba(n, hang.top_y):
			return
		elif mv.y > 0.6 and state_time > 0.30 and hang.has("esc") and hang.can_stand and escalada.desde_colgado():
			return                                 # joystick arriba en la pared: se sube sin tener que pulsar nada
	if absf(lateral) > 0.3 and not bar and hang.has("body"):
		var test_pos := global_position + tangent * signf(lateral) * 0.45
		var info := sensor.probe_ledge(test_pos, -n)
		if not info.is_empty() and absf(info.top_y - hang.top_y) < 0.35:
			global_position += tangent * lateral * t.shimmy_speed * dt
			hang.can_stand = info.can_stand
			hang.wall_point = info.wall_point
	if jump_buffer > 0.0 and state_time > 0.08 and not bar and absf(lateral) > 0.6 and _hang_lado(tangent * signf(lateral)):
		return
	if jump_buffer > 0.0 and state_time > 0.08 and not bar and not hang.has("body"):
		trepar.n = n
		if trepar.salto_borde(trepar.mando()):
			jump_buffer = 0.0
			return
	if jump_buffer > 0.0 and state_time > 0.08 and not bar and escalada.desde_colgado():
		return
	if jump_buffer > 0.0 and wish.dot(n) > 0.45 and state_time > 0.08:
		# Joystick atrás + SALTO: empuja con los pies, se da la vuelta y salta hacia atrás (como un
		# tic tac) para llegar a otro muro detrás
		jump_buffer = 0.0
		velocity = n * 5.2 + Vector3.UP * 6.0
		facing = n
		ledge_cooldown = 0.45
		_enter_air("ledge")
		tricks.takeoff_kind = "wall"
		_emit_move("Tic Tac", 1.0, {})
		return
	if intent.flick != Vector2.ZERO:
		# Botón de mortal colgado: salto hacia atrás desde el borde con ese mortal
		velocity = n * 5.0 + Vector3.UP * 6.8
		ledge_cooldown = 0.45
		_enter_air("ledge")
		tricks.takeoff_kind = "wall"
		_emit_move("Wall Jump", 1.0, {})
		tricks.apply_flick(intent.flick)
		return
	if jump_buffer > 0.0 and state_time > 0.08:
		jump_buffer = 0.0
		if hang.can_stand:
			_start_climb({"normal": n, "wall_point": hang.wall_point, "top_y": hang.top_y}, t.climb_up_time, "Climb Up")
		else:
			velocity = Vector3.UP * 6.0
			ledge_cooldown = 0.25
			_enter_air("ledge")
		return
	if intent.action_pressed or intent.grab_pressed or (wish.dot(n) > 0.8 and intent.move.length() > 0.95 and state_time > 0.4):
		ledge_cooldown = 0.5
		velocity = n * 1.0
		_enter_air("fall")

## Colgado, joystick a un lado + SALTO con la cornisa cortada: impulso lateral hasta el trozo siguiente.
const LADO_MAX := 1.75
func _hang_lado(d: Vector3) -> bool:
	var n: Vector3 = hang.normal
	var hueco := false
	var k := 0.3
	while k <= LADO_MAX:
		var i := sensor.probe_ledge(global_position + d * k, -n)
		var vale: bool = not i.is_empty() and absf(float(i.top_y) - float(hang.top_y)) < 0.4 and (i.normal as Vector3).dot(n) > 0.9
		if not vale: hueco = true
		elif hueco:
			k += 0.22                             # las dos manos caben en el trozo nuevo
			var j := sensor.probe_ledge(global_position + d * k, -n)
			if j.is_empty(): j = i
			var medio := global_position + Vector3.UP * 1.0
			if not sensor.ray(medio, medio + d * (k + 0.25)).is_empty(): return false
			jump_buffer = 0.0
			var wp: Vector3 = j.wall_point
			hang.paso = {"de": global_position, "a": Vector3(wp.x, float(j.top_y) - HANG_REACH, wp.z) + n * (CAPSULE_RADIUS + 0.05), "t": 0.0,
				"dur": 0.34 + 0.12 * k, "i": j, "y0": hang.top_y, "u": 0.0}
			_emit_move("Lateral Dyno", 1.0, {"difficulty": 0.4})
			return true
		k += 0.08
	return false

func _hang_paso(dt: float) -> void:
	var q: Dictionary = hang.paso
	q.t += dt
	q.u = clampf(float(q.t) / float(q.dur), 0.0, 1.0)
	var u: float = q.u
	var e := smoothstep(0.0, 1.0, u)
	global_position = (q.de as Vector3).lerp(q.a, e) + Vector3.UP * (0.16 * sin(PI * clampf((u - 0.12) / 0.88, 0.0, 1.0)) - 0.09 * sin(PI * clampf(u / 0.3, 0.0, 1.0)))
	hang.top_y = lerpf(q.y0, q.i.top_y, e)
	if u >= 1.0:
		hang.erase("paso")
		hang.top_y = q.i.top_y
		hang.wall_point = q.i.wall_point
		hang.can_stand = q.i.can_stand
		global_position = q.a

## Colgado de algo que se mueve: el atleta lo acompaña. Si la pieza desaparece o cae a plomo, se suelta.
func _hang_follow() -> bool:
	var b = hang.body
	var d := Vector3.ZERO
	if is_instance_valid(b) and (b as Node3D).is_visible_in_tree():
		d = (b as Node3D).global_position - (hang.body_pos as Vector3)
	else:
		d = Vector3.DOWN
	if d.length() > 0.35:
		ledge_cooldown = 0.5
		_enter_air("fall")
		return false
	hang.body_pos = (hang.body_pos as Vector3) + d
	global_position += d
	hang.top_y = float(hang.top_y) + d.y
	hang.wall_point = (hang.wall_point as Vector3) + d
	return true

func _state_climb_up(_dt: float) -> void:
	if climb.has("esc"):
		escalada.tick(_dt)
		return
	var dur: float = climb.duration
	var s := clampf(state_time / dur, 0.0, 1.0)
	if intent.flick != Vector2.ZERO and s < 0.55:
		# SALTO y enseguida un mortal: plancha (empuja con las manos en el borde) y sale hacia
		# atrás con el mortal (plancha back), sin terminar de subir
		var n0: Vector3 = climb.normal
		velocity = n0 * 2.2 + Vector3.UP * 6.4
		ledge_cooldown = 0.45
		_enter_air("ledge")
		tricks.takeoff_kind = "wall"
		_emit_move("Plancha Back", 1.0, {"difficulty": 0.6})
		tricks.apply_flick(intent.flick)
		return
	var from: Vector3 = climb.from
	var to: Vector3 = climb.to
	# Como una persona: el pie empuja en la pared y los brazos tiran (sube el pecho al borde), luego
	# la plancha (brazos estirados empujando, la cadera llega arriba) y la pierna sube a la tapa
	var rise := clampf(s / 0.7, 0.0, 1.0)
	var fwd := clampf((s - 0.5) / 0.5, 0.0, 1.0)
	var y := lerpf(from.y, to.y, 1.0 - pow(1.0 - rise, 2.0))
	var xz := Vector3(from.x, 0, from.z).lerp(Vector3(to.x, 0, to.z), fwd * fwd * (3.0 - 2.0 * fwd))
	global_position = Vector3(xz.x, y, xz.z)
	velocity = Vector3.ZERO
	if s >= 1.0:
		var n: Vector3 = climb.normal
		var r: Dictionary = climb.get("rail", {})
		if not r.is_empty():
			# Encima de un muro fino o una valla: de pie en equilibrio, como al subirse a una valla
			rail = r
			velocity = Vector3.ZERO
			_set_state(State.GROUND)
			return
		# Arriba con sitio: avanza un poco; si la parte de arriba es estrecha, se queda quieto
		velocity = -n * (2.5 if float(climb.get("depth", 1.0)) >= 0.9 else 0.0)
		_set_state(State.GROUND)

# ---------------------------------------------------------------- rodar / caída

const ROLL_PIES := 0.74               # s: apoyar los pies, ceder y rodar
var roll_dura := 0.55

## Con algo delante rueda más recogido, para llegar de pie y poder pasarlo; con sitio, se toma su tiempo.
func _dura_rodada() -> float:
	var hv := horizontal_velocity()
	var v := maxf(hv.length(), 3.6)
	var dir := facing if hv.length() < 0.5 else hv.normalized()
	var libre := v * ROLL_PIES + 2.5
	var o := global_position + Vector3.UP * 0.45
	var hit := sensor.ray(o, o + dir * libre)
	if hit.is_empty():
		return ROLL_PIES
	return clampf((o.distance_to(hit.position) - 2.5) / v, t.roll_time, ROLL_PIES)

func _start_roll(from_landing: bool) -> void:
	var hv := horizontal_velocity()
	roll_dir = hv.normalized() if hv.length() > 0.5 else facing
	var spd := maxf(hv.length() * (0.97 if from_landing else 0.92), 3.6)
	velocity = Vector3(roll_dir.x * spd, -1.0, roll_dir.z * spd)
	facing = roll_dir
	roll_buffer = 0.0
	roll_pitch0 = 0.0
	roll_dura = t.roll_time
	_set_state(State.ROLL)
	if not from_landing:
		_emit_move("Roll", 1.0, {})

func _state_roll(dt: float) -> void:
	var hv := horizontal_velocity()
	var wish := wish_dir()
	if wish.length() > 0.1 and hv.length() > 0.5:
		hv = hv.rotated(Vector3.UP, clampf(hv.signed_angle_to(wish, Vector3.UP), -2.0 * dt, 2.0 * dt))
	hv = hv.move_toward(Vector3.ZERO, 2.0 * dt)
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y = -1.0
	facing = hv.normalized() if hv.length() > 0.5 else facing
	move_and_slide()
	if not is_on_floor() and state_time > 0.1:
		_enter_air("fall")
		return
	if state_time > roll_dura:
		_set_state(State.GROUND)
	elif state_time > roll_dura * 0.6 and jump_buffer > 0.0:
		jump_buffer = 0.0
		_set_state(State.GROUND)
		if mad_stage == 0 and flick_timer <= 0.0 and _try_vault():
			return                                     # sale de la voltereta corriendo con el obstáculo pegado: lo pasa
		_do_jump("run")

# ---------------------------------------------------------------- slide

## Hecho una bola en un mortal los pies no cuelgan: el choque se encoge por abajo
var _cap_su := 0.0
func _cap_sube(q: float) -> void:
	if is_equal_approx(q, _cap_su) or _cap == null: return
	_cap_su = q
	_cap.height = CAPSULE_HEIGHT - q
	_cap_node.position = Vector3(0, q + (CAPSULE_HEIGHT - q) * 0.5, 0)

func _set_capsule(h: float) -> void:
	if _cap == null or is_equal_approx(_cap.height, h):
		return
	_cap.height = h
	_cap_node.position = Vector3(0, h * 0.5, 0)

## Hueco bajo delante por el que se pasa deslizándose: algo a la altura del pecho, paso libre por
## debajo (en todo el ancho del cuerpo) y suelo al mismo nivel al otro lado. Una barandilla al
## borde de un desnivel no cuenta (al otro lado no hay suelo al mismo nivel).
## ¿Lo que tiene delante se pasa por debajo o por en medio? Entonces no hay pared que recibir: sigue corriendo normal.
func paso_delante(dir: Vector3, spd: float, lejos: float) -> bool:
	if spd < SLIDE_MIN_SPEED or intent.move.length() < 0.35:
		return false
	if _slide_gap_ahead(dir, spd, lejos):
		return true
	var r := rendija.busca(dir, lejos)
	return not r.is_empty() and (float(r.bajo) - global_position.y < 0.12 or float(r.d) > Rendija.CERCA)

func _slide_gap_ahead(dir: Vector3, spd: float, lejos := 0.0) -> bool:
	var feet := global_position
	var reach := maxf(lejos, clampf(spd * 0.3, 1.0, 2.5))
	var hi := sensor.ray(feet + Vector3.UP * 1.3, feet + Vector3.UP * 1.3 + dir * reach)
	if hi.is_empty() or absf((hi.normal as Vector3).y) > 0.5:
		return false
	var dist := ObstacleSensor.flat(hi.position - feet).length()
	var side := dir.cross(Vector3.UP).normalized()
	# Altura libre bajo el obstáculo
	var under: Vector3 = hi.position + dir * 0.12
	var up := sensor.ray(Vector3(under.x, feet.y + 0.25, under.z), Vector3(under.x, feet.y + 1.45, under.z))
	if up.is_empty():
		return false
	var clear: float = (up.position as Vector3).y - feet.y
	if clear < SLIDE_CAP_H + 0.06 or clear > 1.5:
		return false
	# Paso libre por debajo, a lo ancho y a lo largo (hasta 1,4 m pasado el borde)
	var span := dist + 1.4
	for o in [-0.2, 0.0, 0.2]:
		for hy in [0.3, 0.6]:
			var a: Vector3 = feet + side * o + Vector3.UP * hy
			if not sensor.ray(a, a + dir * span).is_empty():
				return false
	var gy := sensor.ground_below(feet + dir * span + Vector3.UP * 0.5, 2.0)
	if gy == -INF or absf(gy - feet.y) >= 0.3:
		return false
	slide_luz = clear
	slide_d = dist
	return true

func _can_stand() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = CAPSULE_RADIUS * 0.95
	c.height = CAPSULE_HEIGHT - 0.06
	q.shape = c
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (CAPSULE_HEIGHT * 0.5 + 0.05))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _start_slide() -> void:
	var hv := horizontal_velocity()
	var spd := hv.length()
	facing = hv / spd
	velocity = Vector3(hv.x, -1.0, hv.z)
	slide_exit_t = -1.0
	momentum = maxf(0.0, momentum - 0.3)
	_set_state(State.SLIDE)
	_set_capsule(SLIDE_CAP_H)
	_emit_move("Slide", 1.0, {})
	_slide_ini = global_position
	_slide_quieto = 0.0
	_slide_paso = false
	_slide_libre = 0.0
	slide_entra = clampf((slide_d - 0.4) / maxf(spd, 1.0), 0.14, 0.3)

var slide_d := 1.0                      # del cuerpo a lo que va a pasar por debajo
var slide_entra := 0.28                 # s que tarda en bajar: la cabeza ya está abajo al llegar
var _slide_libre := 0.0                 # m desde que dejó de tener algo encima: la cabeza va detrás de la cadera
var _slide_paso := false                 # ya ha pasado por debajo: se levanta en cuanto cabe
var slide_exit_p := Vector3.ZERO        # donde clava el pie para levantarse
var slide_luz := 1.0                     # altura libre bajo lo que pasa
var _slide_ini := Vector3.ZERO           # dónde empezó: ahí cabe de pie
var _slide_quieto := 0.0                 # tiempo atascado bajo algo sin salida

## Entre el suelo y una piedra irregular, el margen de contacto del motor puede anular todo el movimiento:
## el personaje «corre» sin avanzar aunque solo toque suelo. Si pasa, repite el paso con un margen fino.
func _mover_sin_clavarse() -> void:
	var p := global_position
	var v := velocity
	_pisa_escombros()
	move_and_slide()
	_mira_escombros()
	_sube_canto(p, v)
	if Vector2(v.x, v.z).length() < 1.0 or p.distance_squared_to(global_position) > 1e-8:
		return
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y < 0.7:
			return                                # hay una pared de verdad
	velocity = v
	safe_margin = 0.004
	move_and_slide()
	safe_margin = 0.02

## Lo mismo en el aire: encajado contra una piedra no puede quedarse colgado acumulando velocidad de caída.
func _mover_en_aire() -> void:
	if _hueco != Vector3.INF and global_position.distance_to(_hueco) > 2.5:
		_hueco = Vector3.INF                 # lo han llevado a otro sitio
	if _hueco != Vector3.INF:                # sale entre las piedras hacia el hueco, a paso de gatear
		global_position = global_position.move_toward(_hueco, 3.0 * get_physics_process_delta_time())
		velocity = Vector3.ZERO
		if global_position.distance_to(_hueco) < 0.001:
			_hueco = Vector3.INF
		return
	var p := global_position
	var v := velocity
	_pisa_escombros()
	move_and_slide()
	_mira_escombros()
	if v.length() < 2.0 or p.distance_squared_to(global_position) > 1e-8 or is_on_floor():
		return
	velocity = v
	safe_margin = 0.004
	move_and_slide()
	safe_margin = 0.02
	if p.distance_squared_to(global_position) < 1e-8 and not is_on_floor():
		velocity = Vector3(v.x, maxf(v.y, -3.0), v.z)

# ------------------------------------------------------------------ escombros (piedras sueltas de un derrumbe)

const ESCOMBRO_INCL := 62.0              # grados: una losa caída se pisa más empinada que un tejado
const CANTO := 0.5                       # m: canto de piedra que se sube corriendo, sin pararse
var escombro_t := 0.0                    # > 0: está tocando piedras sueltas
var canto_vis := 0.0                     # lo que el cuerpo aún no ha subido del último canto (lo reparte el rig)
var _aire_ancla := Vector3.INF
var _aire_quieto := 0.0
var _aire_veces := 0                     # impulsos seguidos que no lo han sacado
var _hueco := Vector3.INF                # adonde sale cuando ningún impulso puede
const AIRE_ENCAJADO := 0.3               # s sin salir de 4 cm: en lo alto de un salto se está como mucho 0,18

func _pisa_escombros() -> void:
	escombro_t = maxf(escombro_t - get_physics_process_delta_time(), 0.0)
	floor_max_angle = deg_to_rad(ESCOMBRO_INCL if escombro_t > 0.0 else 48.0)

func _mira_escombros() -> void:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_collider() is RigidBody3D:
			escombro_t = 0.35
			return

## Corriendo entre piedras sueltas: un canto bajo se sube de un paso en vez de frenar en seco.
func _sube_canto(p: Vector3, v: Vector3) -> void:
	var h := Vector3(v.x, 0.0, v.z)
	if escombro_t <= 0.0 or h.length() < 1.0:
		return
	var dt := get_physics_process_delta_time()
	if ObstacleSensor.flat(global_position - p).dot(h.normalized()) > h.length() * dt * 0.5:
		return
	var d := h.normalized()
	for alto: float in [0.2, 0.35, CANTO]:
		var tf := global_transform
		if test_move(tf, Vector3.UP * alto):
			return                            # no hay hueco por encima
		tf.origin.y += alto
		if test_move(tf, d * 0.2):
			continue
		tf.origin += d * 0.12
		var col := KinematicCollision3D.new()
		if not test_move(tf, Vector3.DOWN * (alto + 0.05), col) or col.get_normal().y < cos(deg_to_rad(ESCOMBRO_INCL)):
			continue
		tf.origin += col.get_travel()
		canto_vis = clampf(canto_vis + tf.origin.y - global_position.y, 0.0, 0.6)
		global_position = tf.origin
		velocity = Vector3(v.x, 0.0, v.z)
		apply_floor_snap()
		return

## En el aire pero apoyado: encajado sin moverse, o sobre una losa suelta demasiado empinada para ser suelo.
## El SALTO tiene que saltar (no girar) y el cuerpo no puede quedarse ahí.
func _apoyo_en_aire(dt: float) -> void:
	if _aire_ancla == Vector3.INF or global_position.distance_to(_aire_ancla) > 0.04:
		_aire_veces = 0
	if _aire_ancla == Vector3.INF or global_position.distance_to(_aire_ancla) > 0.04 or state_time < 0.05:
		_aire_ancla = global_position
		_aire_quieto = 0.0
	else:
		_aire_quieto += dt
	var losa := escombro_t > 0.3 and velocity.y < 0.5 and state_time > 0.1
	if get_slide_collision_count() == 0 or not (losa or _aire_quieto > AIRE_ENCAJADO):
		return
	if tricks.has_rotation() and _aire_quieto <= AIRE_ENCAJADO:
		return                                # un truco de verdad rozando una piedra: que termine
	tricks.reset()
	air_kind = "fall"
	coyote = 0.15
	if _aire_quieto > AIRE_ENCAJADO:
		# sale por donde empuja el jugador; si no empuja, por donde lo aparta la piedra
		var fuera := wish_dir()
		if fuera.length() < 0.2:
			fuera = ObstacleSensor.flat(get_slide_collision(0).get_normal())
		velocity = fuera.limit_length(1.0) * 2.5 + Vector3.UP * 2.2
		_aire_quieto = 0.0
		_aire_veces += 1
		if _aire_veces >= 3 or _en_piedra():
			_aire_veces = 0
			_hueco = _busca_hueco(fuera)

## Entre dos piedras que empujan a la vez en sentidos contrarios ningún impulso lo mueve: el sitio libre más cercano,
## mejor hacia donde empuja el jugador. Solo se cruza por piedras sueltas, nunca por un muro.
func _busca_hueco(hacia: Vector3) -> Vector3:
	var esp := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	var mejor := Vector3.INF
	var nota := INF
	for alto: float in [0.05, 0.3, 0.6, 0.9, 1.3, 1.7]:
		for k in 8:
			for rad: float in [0.0, 0.3, 0.6, 1.0]:
				if rad == 0.0 and k > 0:
					continue
				var d := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
				var a := global_position + d * rad + Vector3.UP * alto
				var n := rad + alto - 0.3 * rad * d.dot(hacia)
				if n >= nota:
					continue
				q.transform = Transform3D(Basis(), a + Vector3.UP * 0.85)
				if esp.intersect_shape(q, 1).is_empty() and not _muro_entre(global_position + Vector3.UP * 0.85, a + Vector3.UP * 0.85):
					nota = n
					mejor = a
	return mejor

## Tiene una piedra dentro del cuerpo (no solo rozándolo).
func _en_piedra() -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.9)
	for h in get_world_3d().direct_space_state.intersect_shape(q, 4):
		if h.collider is RigidBody3D:
			return true
	return false

func _muro_entre(a: Vector3, b: Vector3) -> bool:
	var r := PhysicsRayQueryParameters3D.create(a, b, collision_mask, [get_rid()])
	for i in 8:
		var h := get_world_3d().direct_space_state.intersect_ray(r)
		if h.is_empty():
			return false
		if not h.collider is RigidBody3D:
			return true
		r.exclude = r.exclude + [h.rid]
	return true

## Una piedra del puente lo aparta sin tirarlo: sigue de pie y con el control.
func empuja(push: Vector3) -> void:
	velocity.x += push.x
	velocity.z += push.z
	if state == State.GROUND:
		land_impact = 0.7
		land_timer = 0.0

func _state_slide(dt: float) -> void:
	var antes := global_position
	var hv := horizontal_velocity()
	var spd := hv.length()
	var standing := slide_exit_t >= 0.0
	var blocked := not standing and not _can_stand()
	_slide_paso = _slide_paso or blocked
	_slide_libre = 0.0 if blocked else _slide_libre + spd * dt
	# Frena poco a poco; mientras tiene algo encima nunca se queda parado debajo
	spd = move_toward(spd, 0.0, (2.2 if not standing else 5.0) * dt)
	if blocked:
		spd = maxf(spd, 2.4)
	var dir := hv / hv.length() if hv.length() > 0.1 else facing
	var wish := wish_dir()
	if wish.length() > 0.2:
		dir = dir.rotated(Vector3.UP, clampf(dir.signed_angle_to(wish, Vector3.UP), -1.2 * dt, 1.2 * dt))
	if blocked and _slide_quieto > 0.2:
		# sin salida por delante: retrocede por donde entró
		var atras := _slide_ini - global_position
		atras.y = 0.0
		dir = atras.normalized() if atras.length() > 0.1 else -dir
	velocity.x = dir.x * spd
	velocity.z = dir.z * spd
	velocity.y = -1.0 if is_on_floor() else maxf(velocity.y - t.gravity * dt, -t.max_fall)
	facing = dir
	move_and_slide()
	if blocked and (global_position - antes).length() < 0.8 * dt:
		_slide_quieto += dt
		if _slide_quieto > 1.0:              # ni así: vuelve al sitio donde cabía de pie
			global_position = _slide_ini
			velocity = Vector3.ZERO
			_slide_quieto = 0.0
	elif not blocked:
		_slide_quieto = 0.0
	if not standing and state_time > SLIDE_MIN_T and not blocked \
			and (_slide_paso and _slide_libre > 0.5 or state_time > SLIDE_MAX_T or spd < 3.0 or jump_buffer > 0.0 or not is_on_floor()):
		slide_exit_t = state_time
		slide_exit_p = global_position
		_set_capsule(CAPSULE_HEIGHT)
		standing = true
	if not standing:
		return
	if spd > SLIDE_MIN_SPEED * 0.8 and is_on_floor() and _slide_gap_ahead(dir, maxf(spd, SLIDE_MIN_SPEED)):
		# Otra viga baja mientras se levanta: vuelve a tumbarse y sigue deslizándose
		state_time = slide_entra * (1.0 - clampf((state_time - slide_exit_t) / SLIDE_EXIT_T, 0.0, 1.0))
		slide_exit_t = -1.0
		_slide_paso = false
		_set_capsule(SLIDE_CAP_H)
		_emit_move("Slide", 1.0, {})
		return
	if not is_on_floor():
		_enter_air("fall")
	elif jump_buffer > 0.0 and state_time - slide_exit_t > 0.08:
		jump_buffer = 0.0
		_set_state(State.GROUND)
		_do_jump("run")
	elif state_time - slide_exit_t > SLIDE_EXIT_T:
		_set_state(State.GROUND)

## Fase del slide para la animación: 0-1 al tumbarse, 1-2 deslizándose, 2-3 al levantarse.
func slide_phase() -> float:
	if state != State.SLIDE:
		return 0.0
	if slide_exit_t >= 0.0:
		return 2.0 + clampf((state_time - slide_exit_t) / SLIDE_EXIT_T, 0.0, 1.0)
	if state_time < slide_entra:
		return state_time / slide_entra
	return 1.0 + fmod(state_time - slide_entra, 1.0)

func roll_progress() -> float:
	return clampf(state_time / roll_dura, 0.0, 1.0) if state == State.ROLL else 0.0

## Golpe de un obstáculo móvil (Parque Extremo): sale despedido con `push` y cae (misma caída).
func knock(push: Vector3, motivo := "golpe") -> void:
	velocity = push
	_crash(motivo, true)

var caida := {"tipo": "atras", "lado": 1.0, "fuerza": 0.0}   # cómo cae (Caidas)
var caida_t := 0.0                       # avance de la caída: en el aire espera a tocar el suelo
var caida_dur := 1.5
var caida_n := 0

func _crash(reason: String, empujado := false) -> void:
	caida = Caidas.decide(tricks.basis, facing, prev_velocity if not empujado else velocity, maxf(-prev_velocity.y, 0.0), empujado)
	caida_dur = Caidas.dura(t.crash_time, float(caida.fuerza))
	# llega ya volteado: la caída empieza en la postura que corresponde, no de pie
	caida_t = 0.0 if empujado else Caidas.entrada(tricks.basis)
	if not empujado and tricks.a_manos() and (tricks.basis * Vector3.FORWARD).y < 0.3:
		caida = {"tipo": "manos", "lado": signf(tricks.sin_fuerza), "facing": facing, "fuerza": caida.fuerza}
		caida_t = 0.02
	if not empujado:
		caida.t0 = caida_t                 # contacto: desde aquí ceden las articulaciones
		caida_dur += caida_t
	if caida_roza > 0.0 and not empujado: caida.roza = caida_roza
	caida_roza = 0.0
	caida_n += 1
	facing = caida.facing
	var toma := Caidas.clip_de(caida)
	if tricks.de_espaldas and caida.tipo == "atras" and Caidas.captura and toma != "":      # la captura entra cuando ya está sentándose
		caida_t = 0.86
		empujado = true
	if Caidas.captura and empujado and toma != "":
		var cc := ClipCuerpo.carga(toma)
		if cc:
			caida.clip = toma
			caida.rumbo = facing
			caida.empuje = horizontal_velocity()
			caida_dur = cc.dur
			if pasada != Vector3.ZERO:      # se incorpora girando hacia la marcha que eligió el jugador, nunca hacia atrás
				caida.rumbo0 = facing
				var falta := wrapf(facing.signed_angle_to(pasada, Vector3.UP) - cc.rumbo_fin, -PI, PI)
				if signf(falta) != signf(cc.rumbo_fin) and absf(falta) > 2.0: falta += TAU * signf(cc.rumbo_fin)
				caida.vira = falta
				caida_dur -= 0.18            # suelta con la marcha puesta, antes de que la captura se pare
	tricks.reset()
	stun = 0.0
	_set_state(State.CRASH)
	bailed.emit(reason)

## Caída con captura: el jugador avanza lo que avanza el cuerpo capturado, más el empujón que se apaga.
const VIRA_DE := 0.46
const VIRA_A := 0.88
func _caida_clip(dt: float) -> void:
	var cc := ClipCuerpo.carga(caida.clip)
	if caida.has("vira"):
		caida.rumbo = (caida.rumbo0 as Vector3).rotated(Vector3.UP, float(caida.vira) * smoothstep(cc.dur * VIRA_DE, cc.dur * VIRA_A, caida_t))
	var r: Vector3 = caida.rumbo
	var p := cc.paso(caida_t, caida_t + dt) * (0.907 / dt)
	caida.empuje = (caida.empuje as Vector3).move_toward(Vector3.ZERO, 14.0 * dt)
	var v: Vector3 = Vector3.UP.cross(r) * p.x + r * p.z + caida.empuje
	velocity = Vector3(v.x, maxf(velocity.y - t.gravity * dt, -t.max_fall), v.z)
	move_and_slide()
	caida_t += dt

func _caida_postura(dt: float) -> void:
	if Caidas.de_rodilla(caida) and caida_t > caida_dur - 0.44 and is_on_floor():
		move_and_collide(facing * Caidas.AVANZA * dt / 0.44)       # el peso pasa sobre el pie de delante
	if caida.has("al_apoyo") and caida_t > 0.2:       # el cuerpo se queda donde han apoyado las manos (la malla ya está ahí)
		var va: Vector3 = caida.al_apoyo * (1.0 - exp(-(4.0 if caida.has("roza") else 9.0) * dt))
		caida.al_apoyo -= va
		move_and_collide(va)
	var hv := horizontal_velocity().move_toward(Vector3.ZERO, float(caida.get("roza", 26.0 if caida.tipo == "manos" else 12.0)) * dt)   # manos y rodillas agarran
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y = maxf(velocity.y - t.gravity * dt, -t.max_fall)
	move_and_slide()
	if is_on_floor() or caida_t < 0.08:
		caida_t += dt

func _state_crash(dt: float) -> void:
	if caida.has("clip"):
		_caida_clip(dt)
	else:
		_caida_postura(dt)
	# Kip-up: tumbado de espaldas (de bruces o de lado, SALTO acorta la espera y se levanta ya), SALTO o joystick derecho ↑ = levantarse de un golpe de riñones
	var kip_gesture := not gesture_event.is_empty() and int(gesture_event.get("sector", 99)) in [1, 2, 3]
	if caida.has("clip") and caida_t < 1.0 and kip_gesture:
		caida.kip = true          # lo pidió cayendo: se hace en cuanto toca el suelo
	var hasta := caida_dur - 0.95      # hasta cuándo sigue tendido
	if caida.has("clip"):
		hasta = 1.35 if caida_t > 1.0 and caida.tipo == "atras" else 0.0      # de lado no queda de espaldas: no hay kip-up
		kip_gesture = kip_gesture or caida.get("kip", false)
	elif caida.tipo == "atras":
		hasta = caida_dur - 0.6
	if state_time > 0.3 and is_on_floor() and (jump_buffer > 0.0 or kip_gesture) and caida_t < hasta:
		jump_buffer = 0.0
		gestures.cancel()
		if caida.tipo != "atras":
			caida_dur = maxf(caida_t, 0.42) + 0.95
			return
		velocity = Vector3.ZERO
		_start_skill("kipup", 1)
		return
	if caida_t > caida_dur and is_on_floor():
		if caida.has("clip"):      # ya va andando: la carrera sigue con la velocidad que lleva
			facing = (caida.rumbo as Vector3).rotated(Vector3.UP, ClipCuerpo.carga(caida.clip).rumbo_fin)
			velocity = facing * minf(horizontal_velocity().length(), 2.4)
			if caida.has("vira"): une_pide = 0.24
		else:
			velocity = Vector3.ZERO
		_set_state(State.GROUND)

# ---------------------------------------------------------------- agua

## Andando hacia el agua por una orilla en pendiente: al dejar de hacer pie (más de 1,3 m de
## agua) se pasa a nadar sin salpicadura de entrada.
func _wade_too_deep() -> bool:
	var p := global_position
	for box in water_volumes:
		var top: float = box.position.y + box.size.y
		if box.has_point(p + Vector3.UP * 0.05) and top - p.y > 1.3:
			velocity.y = 0.0
			_set_state(State.SWIM)
			hang = {"surface": top}
			return true
	return false

func _enter_water(box: AABB) -> void:
	var dove := air_kind == "dive" and not tricks.active
	var b := tricks.basis * (dive_basis() if dove else Basis())
	var up := b * Vector3.UP
	var vertical_err := minf(up.angle_to(Vector3.UP), up.angle_to(Vector3.DOWN))
	var head_first := up.dot(Vector3.DOWN) > 0.5
	var trick := tricks.evaluate() if tricks.has_rotation() else {}
	var entry_speed := -prev_velocity.y
	var height := peak_y - (box.position.y + box.size.y)
	var err_deg := rad_to_deg(vertical_err)
	var quality := "perfect" if err_deg < 12.0 else ("clean" if err_deg < 25.0 else ("sloppy" if err_deg < 50.0 else "flat"))
	var result := {"quality": quality, "error": err_deg, "head_first": head_first, "trick": trick,
		"entry_speed": entry_speed, "height": height, "air_time": tricks.air_time,
		"surface_y": box.position.y + box.size.y}
	if not trick.is_empty() and quality != "flat":
		var qmult: float = {"perfect": 1.3, "clean": 1.0, "sloppy": 0.55}[quality]
		_emit_move(trick.name, qmult, trick)
	elif dove and quality != "flat":
		# DIVE al agua: entrada de cabeza (con giros sobre el eje largo si se han hecho)
		var turns := absi(roundi(dive_twist / TAU))
		var nm := "Dive Entry" if head_first else "Feet-First Entry"
		if head_first and turns > 0:
			nm = "Twisting Dive Entry" if turns == 1 else "Double Twisting Dive Entry"
		var qm: float = {"perfect": 1.3, "clean": 1.0, "sloppy": 0.55}[quality]
		_emit_move(nm, qm, {"difficulty": 0.4 + 0.25 * height / 3.0 + 0.5 * turns})
		result["dive"] = true
	if dove:
		roll_on_land = false
		dive_twist = 0.0
	entered_water.emit(result)
	velocity = Vector3(velocity.x * 0.2, maxf(velocity.y * 0.25, -3.0), velocity.z * 0.2)
	_set_state(State.SWIM)
	hang = {"surface": box.position.y + box.size.y}

func _state_swim(dt: float) -> void:
	var surface: float = hang.get("surface", global_position.y)
	var target_y := surface - 1.35
	var wish := wish_dir()
	# Fondo que sube (orilla, rampa de arena, roca baja): se apoya en él en vez de chocar
	var probe := global_position + Vector3.UP * 1.2 + horizontal_velocity().limit_length(1.0) * 0.4
	var rq := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * 3.2, 1)
	rq.exclude = [get_rid()]
	var fh := get_world_3d().direct_space_state.intersect_ray(rq)
	var floor_y: float = fh.position.y if not fh.is_empty() else -INF
	if floor_y > target_y:
		target_y = floor_y + 0.02
	velocity.y = lerpf(velocity.y, (target_y - global_position.y) * (8.0 if floor_y > surface - 1.35 else 3.0), 1.0 - exp(-3.0 * dt))
	var hv := horizontal_velocity().lerp(wish * 2.6, 1.0 - exp(-2.5 * dt))
	velocity.x = hv.x
	velocity.z = hv.z
	if hv.length() > 0.3:
		_turn_facing(hv, 4.0, dt)
	tricks.basis = tricks.basis.slerp(Basis(), 1.0 - exp(-6.0 * dt))
	move_and_slide()
	# Salir andando por la orilla: el fondo sube (playa, rampa de arena, roca baja) y se hace pie
	if state_time > 0.4 and surface - floor_y < 1.25 and global_position.y - floor_y < 0.25:
		velocity.y = 0.0
		tricks.reset()
		_set_state(State.GROUND)
		return
	if state_time > 0.7 and jump_buffer > 0.0:
		# Salir del agua si hay borde cerca
		var info := sensor.probe_ledge(global_position, facing)
		if not info.is_empty():
			_start_climb(info, t.climb_up_time, "Climb Up")
			tricks.reset()

# ---------------------------------------------------------------- interfaz

func _update_context_hint() -> void:
	match state:
		State.HANG: context_hint = "SOLTAR"
		State.AIR: context_hint = "RODAR"
		State.GROUND: context_hint = "RODAR" if speed() > 3.0 else ""
		State.SKILL: context_hint = "ENLAZA" if skill.get("linked", false) else ""
		_: context_hint = ""
