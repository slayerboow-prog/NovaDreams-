extends Node
## Ajustes del jugador (autoload "Settings"). Se guardan en user://settings.cfg.

signal changed

var PATH := SafeFile.path("settings.cfg")

# Controles
var camera_sensitivity := 1.0
var gesture_sensitivity := 1.0
var control_scale := 1.0
## Editor de controles (modo gestos): posición de cada botón (fracción de pantalla) y qué
## movimiento lleva cada botón de truco (8 alrededor de SALTO) y cada hueco de la barra
var ui_layout := {}
var giro_in_salto := true          # en el aire SALTO se convierte en GIRO (sin joystick morado aparte)
var ui_flip: Array = []
var camera_distance := 1.0       # 0,8 cerca … 2 lejos
var camera_height := 1.0         # 0,4 baja … 2 alta (más cenital)
## Cámara: 0 híbrida (sigue al atleta, respeta lo que muevas), 1 manual, 2 automática
var camera_mode := 3              # 0 híbrida · 1 manual · 2 automática · 3 pro (por defecto)
var control_opacity := 0.55
var left_handed := false          # intercambia joystick y botones
var force_touch_ui := false       # mostrar controles táctiles en escritorio
var invert_camera_y := false
var camera_framing := true       # móvil: el atleta se encuadra arriba a la izquierda (los joysticks no lo tapan)
var camera_fx := 1.0               # intensidad de la cámara cinematográfica (hombro, impulsos, balanceo): 0 apagada … 1,5
var camera_response := 1.0         # rapidez con la que la cámara cambia de encuadre entre acciones
var camera_fov := 1.0              # campo de visión: 0,85 cerrado … 1,2 abierto
var fps_target := 60                # (no se guarda) 60 en gama alta; 30 estables si el móvil no llega
var motion_blur := true            # desenfoque de velocidad en los bordes (el atleta siempre nítido)
var acabado := true                # nitidez y etalonado de cine sobre la imagen final
var motion_blur_amount := 1.0      # cantidad de desenfoque
## Acrobacias: 0 doble joystick (rueda) · 1 solo gestos · 2 solo cruceta · 3 gestos + cruceta
## · 4 BOTONERA (SALTO grande + arco de botones, uno por movimiento) — por defecto
var trick_controls := 5
var controls_version := 9         # sube cuando cambia el esquema por defecto

# Jugabilidad
## 0 = Pro (sin ayudas), 1 = Media, 2 = Alta. Afecta a la calibración de rotaciones y al "spotting".
var rotation_assist := 2

# Gráficos: 0 bajo, 1 medio, 2 alto
var graphics_preset := 1
var gfx_auto_mobile := false      # móvil: la primera vez se elige la calidad Baja (clave nueva: la anterior pudo guardarse sin detectar el iPhone)
## Estilo del backflip: 0 clásico (por defecto) · 1 captura real (desbloqueable)
var backflip_style := 0
## Estilo de mortales (chutada y mortal adelante): 0 clásico agrupado · 1 capturado (Mixamo) · 2 variado (al azar)
var flip_anim_style := 0
## Parkour automático: SALTO elige el movimiento según la forma, altura y fondo del obstáculo
## (sin botones de parkour). Los mortales no cambian.
var parkour_auto := true
const BACKFLIP_REAL_UNLOCK := 20         # backflips hechos para desbloquear el de captura real
var show_fps := false
var music_volume := 0.6            # volumen de la música
var radio := ""                   # canción elegida en el móvil ("" = la música del juego; "-" = sin música)
var master_volume := 0.8          # volumen general (bus Master)
var vibration := true             # vibración del móvil al caer o recibir daño
## Cámara lenta de 1,5 s al empezar cada mortal (efecto épico). Apagada por defecto: a
## velocidad real el mortal se ve como el de un atleta (en cámara lenta parece que flota)
var slow_motion := false
var rpg_survival := true           # vida, daño por caídas, resistencia y lesiones (modo RPG)
var rpg_skill_locks := false       # (de momento todo desbloqueado para probar) movimientos avanzados por nivel/atributos
## Tiempo algo más lento mientras se gira con el joystick morado en el aire (tirabuzones precisos)
var twist_slowmo := true
var flip_cine := true              # plano de cine que acompaña los mortales, a velocidad real
var takeoff_cam := false           # cámara lenta corta y plano lateral al despegar un mortal
## Control del giro aéreo con el joystick morado GIRO (valores iniciales probados para móvil)
var twist_sensitivity := 1.0      # multiplica la velocidad para la misma inclinación
var twist_max_speed := 14.0       # rad/s con el joystick a fondo (~2,2 vueltas por segundo)
var twist_accel := 160.0          # rad/s² al acelerar (0 → máx. en ~0,09 s): sin saltos y sin retraso perceptible
var twist_decel := 90.0           # rad/s² al soltar el joystick (frenada natural: ~60° de inercia a tope)
var twist_assist := 0.5           # 0..1: ayuda a terminar en un cuarto de vuelta solo si ya va lento y cerca

func _ready() -> void:
	load_settings()
	apply_audio()
	if not gfx_auto_mobile:
		# En el móvil (app o navegador) la calidad Media va lenta: se empieza en Baja
		# (sin sombras, sin brillo ni niebla, menos peatones). Se puede subir en Ajustes.
		if is_mobile():
			graphics_preset = 0
		print("Calidad gráfica inicial: ", ["Baja", "Media", "Alta"][clampi(graphics_preset, 0, 2)], " (móvil: ", is_mobile(), ")")
		gfx_auto_mobile = true
		save_settings()

## Móvil: app Android/iOS o el juego abierto en el navegador de un móvil o tableta. En el
## navegador se mira también el propio navegador (el iPad y algunos iPhone se presentan como Mac).
static var _mobile := -1
static func is_mobile() -> bool:
	if _mobile < 0:
		var m := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
		if not m and OS.has_feature("web"):
			var r = JavaScriptBridge.eval("(/iPhone|iPad|iPod|Android|Mobile/i.test(navigator.userAgent) || (navigator.maxTouchPoints > 1 && /Macintosh/.test(navigator.userAgent))) ? 1 : 0", true)
			m = int(r) == 1 if r != null else false
		_mobile = 1 if m else 0
	return _mobile == 1

func load_settings() -> void:
	var cfg: ConfigFile = SafeFile.load_cfg(PATH).cfg
	if cfg.get_sections().is_empty():
		return
	for key in _keys():
		var v = cfg.get_value("settings", key, get(key))
		var num := (v is int or v is float) and (get(key) is int or get(key) is float)
		if num or typeof(v) == typeof(get(key)):       # un ajuste con otra forma se queda por defecto
			set(key, v)
	if int(cfg.get_value("settings", "controls_version", 0)) < 3:
		trick_controls = 5            # nuevo esquema por defecto: todo con gestos (SALTO + GIRO)
		controls_version = 3
	if int(cfg.get_value("settings", "controls_version", 0)) < 4:
		slow_motion = false           # los mortales a velocidad real por defecto (se puede activar en Ajustes)
		controls_version = 4
	if int(cfg.get_value("settings", "controls_version", 0)) < 5:
		camera_mode = 3               # cámara PRO por defecto
		controls_version = 5
	if int(cfg.get_value("settings", "controls_version", 0)) < 6:
		camera_distance = 1.0         # encuadre de base nuevo: lo guardado era relativo al anterior
		camera_height = 1.0
		controls_version = 6
	if int(cfg.get_value("settings", "controls_version", 0)) < 7:
		ui_layout = {}                # botones nuevos: SALTO en la esquina y cinco trucos alrededor
		ui_flip = []
		controls_version = 7
	if int(cfg.get_value("settings", "controls_version", 0)) < 8:
		ui_flip = []                  # fuera CORK, DOBLE, PIRU y DIVE ROLL: ya salen sin botón
		controls_version = 8
	if int(cfg.get_value("settings", "controls_version", 0)) < 9:
		ui_flip = []                  # fuera GAINER: es el mortal atrás con el joystick hacia delante
		controls_version = 9
	if int(cfg.get_value("settings", "controls_version", 0)) < 10:
		takeoff_cam = false           # mortales a velocidad real: al 30 % parecía que el atleta flotaba (sigue en Ajustes)
		controls_version = 10

func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(0, master_volume <= 0.001)

## Vibración corta (solo móvil y si está activada en Ajustes)
func vibrate(ms := 40) -> void:
	if vibration and is_mobile():
		Input.vibrate_handheld(ms)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in _keys():
		cfg.set_value("settings", key, get(key))
	SafeFile.save_cfg(PATH, cfg)
	changed.emit()

func _keys() -> Array:
	return ["ui_layout", "ui_flip", "giro_in_salto", "camera_sensitivity", "gesture_sensitivity", "control_scale", "camera_distance", "camera_height", "camera_mode", "control_opacity",
		"left_handed", "force_touch_ui", "invert_camera_y", "camera_framing", "camera_fx", "flip_cine", "camera_response", "camera_fov", "motion_blur", "acabado", "motion_blur_amount", "trick_controls", "controls_version", "rotation_assist", "graphics_preset", "gfx_auto_mobile", "show_fps", "backflip_style", "flip_anim_style", "parkour_auto", "slow_motion", "twist_slowmo", "takeoff_cam",
		"twist_sensitivity", "twist_max_speed", "twist_accel", "twist_decel", "twist_assist", "rpg_survival", "rpg_skill_locks", "master_volume", "music_volume", "vibration", "radio"]

func backflips_done() -> int:
	return int(SaveData.stats.get("move_Backflip", 0)) + int(SaveData.stats.get("move_Gainer", 0))

func backflip_real_unlocked() -> bool:
	return backflips_done() >= BACKFLIP_REAL_UNLOCK

## Backflip de captura real activo (elegido y desbloqueado).
func backflip_real() -> bool:
	return backflip_style == 1 and backflip_real_unlocked()

func assist_strength() -> float:
	return [0.0, 0.5, 1.0][clampi(rotation_assist, 0, 2)]
