class_name MoveTuning
extends Resource
## Todos los parámetros del núcleo de movimiento en un único sitio.
## Las cinco disciplinas comparten este mismo controlador y estos valores.

# Locomoción
@export var walk_speed := 1.6           # andar (m/s, como una persona)
@export var run_speed := 5.2            # trote/carrera
@export var sprint_speed := 8.0         # sprint de un atleta de parkour
@export var accel := 18.0              # aceleración cerca de la velocidad máxima
@export var accel_start := 38.0        # aceleración al arrancar (explosiva)
@export var overspeed_decel := 6.0      # pierde exceso de velocidad suavemente (conserva momentum)
@export var decel := 26.0
@export var skid_decel := 34.0
@export var turn_rate_slow := 13.0      # rad/s a baja velocidad
@export var turn_rate_fast := 4.0       # rad/s a sprint: inercia de un corredor real
@export var turn_response := 7.0        # suavidad del giro: corrige lo que falta, progresivo al empezar y suave al llegar
@export var facing_turn := 14.0
@export var momentum_build := 1.1       # s corriendo recto para pasar de carrera a sprint completo
@export var flow_speed_bonus := 0.06    # en flow máximo, +6 % de velocidad punta (nada imposible)

# Salto y aire
## Gravedad real (9,81 m/s²), también en las acrobacias. Ningún salto sube más de
## max_jump_height (1,6 m; las camas elásticas aparte): la velocidad de subida se limita a sqrt(2·g·h).
@export var gravity := 9.81
@export var trick_gravity_mult := 1.0
@export var jump_velocity := 3.1        # salto en el sitio de ~0,5 m (como un atleta real)
@export var stand_jump_velocity := 3.9  # salto parado sin truco: ~0,75 m, para subirse mejor a las cosas
@export var jump_speed_bonus := 0.08    # la carrera da algo de impulso: a sprint, ~0,7 m
@export var max_jump_height := 1.6      # lo máximo que sube cualquier salto (m), como un atleta real
@export var low_jump_mult := 2.2        # soltar salto pronto = salto corto
@export var max_fall := 53.0            # velocidad terminal real de una persona
@export var air_accel := 5.0            # en el aire apenas se corrige (no se alarga el salto)
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.14
@export var jump_load_time := 0.07     # flexión previa al despegue (anticipación visible)

# Aterrizajes
@export var perfect_angle := 14.0       # grados de error permitidos
@export var clean_angle := 30.0
@export var sloppy_angle := 58.0
@export var hard_impact := 8.9          # m/s de caída (~4 m con gravedad real): sin rodar = recepción dura
@export var crash_impact := 14.0        # m/s (~10 m): sin rodar = caída
@export var roll_window := 0.32
@export var roll_time := 0.55
@export var crash_time := 1.5
@export var stun_time := 0.45

# Vaults
@export var vault_min_speed := 2.2
@export var vault_min_height := 0.3
@export var vault_max_height := 1.35

# Paredes
@export var wallrun_min_speed := 5.0
@export var wallrun_max_time := 1.15
@export var wallrun_up_boost := 3.6
@export var wallrun_gravity := 0.3
@export var walljump_push := 5.5
@export var walljump_up := 7.6
@export var tictac_up := 4.2           # patada a la pared: ~0,9 m de subida y ~2,8 m de recorrido
@export var wallclimb_speed := 6.2
@export var wallclimb_time := 0.55
@export var climb_up_time := 0.95      # subida desde colgado: pie a la pared, tirón, plancha y pierna arriba
@export var mantle_time := 0.6
@export var shimmy_speed := 1.6

# Acrobacias (rad/s)
@export var balance_skill := 0.0       # 0..1 (EQUILIBRIO): más margen para posarse en vallas
@export var bar_pump_mult := 1.0       # impulso en la barra (FUERZA lo sube)
@export var flip_rate_min := 6.0
@export var flip_rate_max := 12.0       # ~2 vueltas por segundo agrupado: el límite de un cuerpo humano
@export var flip_rate_pro := 10.5
@export var twist_rate_min := 7.0
@export var twist_rate_max := 16.0
@export var twist_stick_rate := 14.0 # rad/s con el joystick GIRO a fondo (¼ ≈ 0,11 s, 1 vuelta ≈ 0,45 s, 2 ≈ 0,9 s); poco inclinado = más lento y preciso
@export var tuck_mult := 1.5         # agrupado del todo: gira un 50 % más rápido (se alcanza poco a poco)
@export var open_mult_pro := 0.55

@export var kill_y := -25.0

## Velocidad de subida máxima para no pasar de max_jump_height con la gravedad real.
func max_jump_velocity() -> float:
	return sqrt(2.0 * gravity * max_jump_height)
