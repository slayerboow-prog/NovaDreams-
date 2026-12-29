class_name CameraDirector
extends RefCounted
## Director de cámara cinematográfica: decide en qué ESTADO de cámara está el atleta (a partir de
## sus estados reales: PlayerController.State, tipo de salto, tipo de vault, mortal en curso,
## movimientos emitidos) y mezcla de forma progresiva los parámetros de cada estado. También lleva
## los impulsos de aterrizaje (muelle vertical + vibración) y el balanceo de la carrera.
## La cámara (CameraRig) solo lee `p` (parámetros mezclados) y `shake_offset()`.

enum Cam { IDLE, WALK, RUN, SPRINT, JUMP, FALL, LANDING, VAULT, KONG, MONKEY, CAT_LEAP, WALL_RUN, FLIP, ROLL }
const NAMES := ["IDLE", "WALK", "RUN", "SPRINT", "JUMP", "FALL", "LANDING", "VAULT", "KONG", "MONKEY", "CAT_LEAP", "WALL_RUN", "FLIP", "ROLL"]

## Parámetros por estado (configurables aquí):
##  len    multiplica la distancia de la cámara      height  metros extra del punto de mira
##  pitch  inclinación extra (+ = cámara más baja)   shoulder metros hacia el hombro
##  fov    grados extra de campo de visión           blur    0..1 desenfoque de los bordes
##  bob    0..1 balanceo de carrera                  rate    rapidez de la transición (1/s)
const PARAMS := {
	Cam.IDLE:     {"len": 1.00, "height": 0.00, "pitch": 0.00, "shoulder": 0.30, "fov": 0.0,  "blur": 0.0,  "bob": 0.0, "rate": 1.6},
	Cam.WALK:     {"len": 0.98, "height": 0.00, "pitch": 0.01, "shoulder": 0.32, "fov": 1.0,  "blur": 0.0,  "bob": 0.25, "rate": 2.0},
	Cam.RUN:      {"len": 0.92, "height": -0.08, "pitch": 0.05, "shoulder": 0.42, "fov": 5.0,  "blur": 0.25, "bob": 0.6, "rate": 2.4},
	Cam.SPRINT:   {"len": 0.85, "height": -0.14, "pitch": 0.08, "shoulder": 0.48, "fov": 10.0, "blur": 0.7,  "bob": 1.0, "rate": 2.2},
	Cam.JUMP:     {"len": 1.10, "height": 0.05, "pitch": -0.02, "shoulder": 0.32, "fov": 6.0,  "blur": 0.3,  "bob": 0.0, "rate": 3.0},
	Cam.FALL:     {"len": 1.14, "height": 0.00, "pitch": -0.08, "shoulder": 0.25, "fov": 7.0,  "blur": 0.35, "bob": 0.0, "rate": 2.5},
	Cam.LANDING:  {"len": 0.96, "height": -0.10, "pitch": 0.03, "shoulder": 0.36, "fov": 3.0,  "blur": 0.1,  "bob": 0.0, "rate": 5.0},
	Cam.VAULT:    {"len": 0.94, "height": -0.10, "pitch": 0.06, "shoulder": 0.55, "fov": 6.0,  "blur": 0.35, "bob": 0.0, "rate": 5.0},
	Cam.KONG:     {"len": 1.00, "height": -0.06, "pitch": 0.10, "shoulder": 0.60, "fov": 8.0,  "blur": 0.4,  "bob": 0.0, "rate": 5.0},
	Cam.MONKEY:   {"len": 1.02, "height": 0.00, "pitch": 0.06, "shoulder": 0.55, "fov": 6.0,  "blur": 0.3,  "bob": 0.0, "rate": 5.0},
	Cam.CAT_LEAP: {"len": 1.16, "height": 0.20, "pitch": -0.10, "shoulder": 0.20, "fov": 5.0,  "blur": 0.2,  "bob": 0.0, "rate": 3.5},
	Cam.WALL_RUN: {"len": 1.00, "height": 0.05, "pitch": 0.02, "shoulder": 0.70, "fov": 9.0,  "blur": 0.5,  "bob": 0.0, "rate": 3.0},
	Cam.FLIP:     {"len": 1.22, "height": 0.10, "pitch": -0.04, "shoulder": 0.10, "fov": 4.0,  "blur": 0.15, "bob": 0.0, "rate": 3.2},
	Cam.ROLL:     {"len": 0.92, "height": -0.30, "pitch": 0.06, "shoulder": 0.40, "fov": 6.0,  "blur": 0.35, "bob": 0.0, "rate": 5.0},
}
const KEYS := ["len", "height", "pitch", "shoulder", "fov", "blur", "bob"]
const LANDING_TIME := 0.35
const RECENT_TIME := 0.7                # un movimiento emitido cuenta para el encuadre este tiempo

var player: PlayerController
var state: int = Cam.IDLE
var p := {}                             # parámetros mezclados (lo que usa la cámara)
var shoulder_side := 1.0                # +1 hombro derecho (atleta a la izquierda) · -1 izquierdo
var _side_want := 1.0
var _side_hold := 0.0
var _landing_t := 0.0
var _recent := ""
var _recent_t := 0.0
# Impulso de aterrizaje: muelle amortiguado (desplazamiento vertical) + vibración que decae
var _kick := 0.0
var _kick_v := 0.0
var _trauma := 0.0
var _time := 0.0
var _phase := 0.0
var hard_landing := false

func setup(pl: PlayerController) -> void:
	player = pl
	for k in KEYS:
		p[k] = float(PARAMS[Cam.IDLE][k])
	pl.landed.connect(_on_landed)
	pl.move_performed.connect(_on_move)

func _on_move(name: String, _q: float, _info: Dictionary) -> void:
	_recent = name
	_recent_t = RECENT_TIME

func _on_landed(result: Dictionary) -> void:
	var impact := float(result.get("impact", player.land_impact * 8.0))
	hard_landing = impact > 7.0 or player.land_impact > 0.85
	_landing_t = LANDING_TIME
	var k := clampf(impact / 9.0, 0.4, 1.0)
	_kick_v -= (2.8 if hard_landing else 1.8) * k * fx()       # la cámara cae con el atleta y rebota (~4 cm normal, ~12 cm fuerte)
	_trauma = minf(1.0, _trauma + (0.55 if hard_landing else 0.18) * k)

## Sacudida corta de un impacto propio (la salida disparada)
func golpe(x: float) -> void:
	_trauma = maxf(_trauma, x * fx())

## Intensidad general de los efectos (Ajustes)
static func fx() -> float:
	return clampf(Settings.camera_fx, 0.0, 1.5)

## Estado de cámara a partir de los estados reales del atleta.
func classify() -> int:
	var S := PlayerController.State
	var st := player.state
	var spd := player.speed()
	match st:
		S.VAULT:
			var kind := String(player.vault.get("kind", ""))
			if kind.contains("Monkey") or kind == "Kong Up":
				return Cam.MONKEY
			if kind.contains("Kong"):
				return Cam.KONG
			return Cam.VAULT
		S.WALLRUN:
			return Cam.WALL_RUN
		S.ROLL, S.SLIDE:
			return Cam.ROLL
		S.HANG, S.WALLCLIMB, S.CLIMB_UP:
			# Agarrado a una pared o un borde (cat leap, colgado, trepando): se ve la pared y el borde.
			# En una barra manda el encuadre propio de la barra (CameraRig).
			return Cam.IDLE if player.hang.has("pivot") else Cam.CAT_LEAP
		S.AIR:
			if player.tricks.active:
				return Cam.FLIP
			if player.air_grab_t > 0.0 or (_recent == "Cat Leap" and _recent_t > 0.0):
				return Cam.CAT_LEAP
			if player.air_kind == "vault":
				return Cam.VAULT
			if player.velocity.y < -1.5 and player.global_position.y < player.takeoff_y - 0.6:
				return Cam.FALL
			return Cam.JUMP
	if _landing_t > 0.0:
		return Cam.LANDING
	if spd > player.t.run_speed + 0.8:
		return Cam.SPRINT
	if spd > player.t.walk_speed + 0.6:
		return Cam.RUN
	if spd > 0.3:
		return Cam.WALK
	return Cam.IDLE

func update(dt: float, side_room: Callable) -> void:
	_time += dt
	_recent_t = maxf(0.0, _recent_t - dt)
	_landing_t = maxf(0.0, _landing_t - dt)
	state = classify()
	var want: Dictionary = PARAMS[state]
	var rate := float(want.rate) * clampf(Settings.camera_response, 0.4, 2.0)
	var a := 1.0 - exp(-rate * dt)
	for k in KEYS:
		p[k] = lerpf(float(p[k]), float(want[k]), a)
	# Salto largo: más campo y algo más lejos (sensación de velocidad y altura)
	if state in [Cam.JUMP, Cam.FALL] and (player.air_kind == "long" or player.horizontal_velocity().length() > player.t.run_speed + 1.0):
		p.fov = lerpf(float(p.fov), 11.0, a)
		p.len = lerpf(float(p.len), 1.2, a)
	_update_side(dt, side_room)
	# Muelle del impulso de aterrizaje (vuelve a 0 sin oscilar mucho)
	# Pasos cortos (≤ 1/60 s) y semiimplícito: un fotograma lento (carga de un mapa) no puede
	# hacer divergir el muelle (antes la cámara acababa en el infinito y la pantalla salía gris)
	var w := 14.0
	var left := minf(dt, 0.25)
	while left > 0.0:
		var h := minf(left, 1.0 / 60.0)
		_kick_v += (-w * w * _kick - 2.0 * 0.55 * w * _kick_v) * h
		_kick += _kick_v * h
		left -= h
	if not is_finite(_kick) or not is_finite(_kick_v):
		_kick = 0.0
		_kick_v = 0.0
	_kick = clampf(_kick, -0.4, 0.4)
	_trauma = maxf(0.0, _trauma - dt * (1.6 if hard_landing else 2.6))
	# Fase de zancada: más rápida cuanto más corre
	var spd := player.speed() if player.state == PlayerController.State.GROUND else 0.0
	_phase += dt * TAU * (1.2 + spd * 0.2)

## Lado del hombro: en wall run, lejos de la pared; si no, el preferido, salvo que detrás de ese
## lado haya pared y del otro no. Con retardo: nunca cambia de golpe ni a cada momento.
func _update_side(dt: float, side_room: Callable) -> void:
	var pref := -1.0 if Settings.left_handed else 1.0
	var want := pref
	if state == Cam.WALL_RUN:
		want = -float(player.wall.get("side", 1.0))       # pared a la derecha (+1): cámara a la izquierda
	elif side_room.is_valid():
		var room_pref: float = side_room.call(pref)
		var room_other: float = side_room.call(-pref)
		if room_pref < 0.5 and room_other > room_pref + 0.4:
			want = -pref
	if want != _side_want:
		_side_hold += dt
		if _side_hold > (0.15 if state == Cam.WALL_RUN else 0.6):
			_side_want = want
			_side_hold = 0.0
	else:
		_side_hold = 0.0
	shoulder_side = move_toward(shoulder_side, _side_want, dt * 1.4)   # ~1,4 s de un hombro al otro

## Desplazamiento de la cámara (impulso + vibración + balanceo de carrera), en coordenadas de la
## lente: x derecha, y arriba; z = giro (roll) en radianes.
func shake_offset() -> Vector3:
	var f := fx()
	var tr := _trauma * _trauma
	var sx := tr * 0.06 * sin(_time * 47.0) * f
	var sy := tr * 0.07 * sin(_time * 53.0 + 1.3) * f
	var sr := tr * 0.018 * sin(_time * 41.0 + 2.1) * f
	var b := float(p.get("bob", 0.0)) * f
	var bob_y := absf(sin(_phase)) * 0.035 * b - 0.017 * b
	var bob_x := sin(_phase * 0.5) * 0.02 * b
	var bob_r := sin(_phase * 0.5) * 0.006 * b
	return Vector3(sx + bob_x, sy + bob_y + _kick, sr + bob_r)

func shoulder_offset() -> float:
	return float(p.get("shoulder", 0.0)) * shoulder_side * fx()

func blur_amount() -> float:
	if not Settings.motion_blur:
		return 0.0
	var spd := player.speed()
	var by_speed := clampf((spd - player.t.run_speed * 0.6) / (player.t.sprint_speed - player.t.run_speed * 0.6), 0.0, 1.0)
	return clampf(float(p.get("blur", 0.0)) * (0.35 + 0.65 * by_speed) * Settings.motion_blur_amount, 0.0, 1.0)
