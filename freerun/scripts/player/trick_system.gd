class_name TrickSystem
extends RefCounted
## Control corporal en el aire.
##
## El cuerpo gira sobre cuatro ejes con velocidad angular propia:
##   pitch  mortal atrás (+) / adelante (-)        → Backflip, Frontflip, Gainer, Webster
##   roll   mortal lateral (cabeza a la derecha +)  → Sideflip (siempre encogido)
##   twist  tirabuzón sobre el eje largo            → Cork, Cork 720, Cheat Gainer
##   spin   giro horizontal con el cuerpo tumbado   → Butterfly Kick
##
## El gesto elige la acrobacia y da el impulso inicial. Después el jugador controla el cuerpo:
##   MANTENER el dedo = agruparse → gira el doble de rápido (dobles, Cork 720...)
##   SOLTAR           = abrirse   → gira más despacio y, al acercarse a la vertical,
##                                   el cuerpo frena suavemente y prepara el aterrizaje.
## La ventana de "spotting" depende de la ayuda: Alta = amplia, Pro = casi nula
## (en Pro hay que soltar justo a tiempo o se aterriza torcido).

const AXES := ["pitch", "roll", "twist", "spin"]

var side_yaw := 0.0                  # sideflip: del pecho al eje del mortal (el cuerpo no va de perfil del todo)
var basis := Basis()                 # orientación del cuerpo relativa a la dirección de despegue
var rate := {}                       # rad/s con signo
var total := {}                      # ángulo acumulado con signo
var dir := {}                        # -1, 0, +1 (eje en uso)
var base := {}                       # velocidad "abierta" calibrada por eje
var settled := {}                    # eje frenado en vertical
var max_flips := 0                     # tope de vueltas del salto (0 = sin tope); salir de barra: 2
# Habilidades (árbol RPG; no se borran al resetear): vueltas máximas desbloqueadas (0 = sin tope) y
# si se puede meter tirabuzón durante un mortal (combinaciones volteta + tirabuzón)
var skill_max_flips := 0
var twist_in_flip := false             # el tirabuzón se reparte dentro del mortal
var seguro := false                   # doble asegurado (rondada + dos toques, ya dominado): se completa pase lo que pase
var ground_cap := 0                   # suelo a suelo (sin caída grande): 2 mortales como mucho
var lock_flip_twist := false
var goal := {}                       # vueltas pedidas con gestos (no se abre antes de cumplirlas)
var active := false
var flicks := 0
var tucked := false
var tuck_amount := 0.0               # 0..1 suavizado (animación)
var shape_tuck := false              # mortal sin tirabuzón: forma agrupada aunque no se mantenga el botón
var spotting := false                # preparando el aterrizaje
var style := ""                      # back, front, side, cork, butterfly
var twist_period := TAU              # cork: vueltas completas; tirabuzón añadido: medias vueltas
var takeoff_kind := "run"            # run, stand, wall, vault, ledge
var takeoff_detail := ""             # vault concreto (Kong Vault...) o pared (wallrun, wallclimb, tictac)
var takeoff_speed := 0.0
var un_pie := false                    # despega con UN PIE pulsado
var pie_lado := 1                      # pierna de apoyo de esa batida: 1 izquierda, -1 derecha
var air_time := 0.0
var max_height := 0.0
var _new_axes: Array[String] = []
var _recal: Array[String] = []       # ejes con más vueltas pedidas: recalibrar velocidad
var drive := 0.0                     # -1 frenar/abrir · 0 neutro · +1 empujar/agrupar (joystick, botón)
var twist_manual := false            # tirabuzón controlado con el joystick GIRO (en cuartos de vuelta)
var twist_hold := false              # el joystick GIRO está inclinado ahora mismo
## Medio giro y giros completos: cerca de ellos el tiempo se frena (game.gd) para que se vea cuándo soltar, y soltando ahí el
## tirabuzón se clava justo en esa marca aunque se vaya muy deprisa. Devuelve la marca (en vueltas) o 0.
const MARCA_ANTES := 0.13
const MARCA_TRAS := 0.04
static func marca(u: float) -> float:
	var m := 0.5 if u < 0.75 else roundf(u)
	return m if u > m - MARCA_ANTES and u < m + MARCA_TRAS else 0.0
## Mortal hacia delante (front, webster, front con tirabuzón…).
func hacia_delante() -> bool:
	return active and dir.pitch < 0

var _clava := false                     # soltado en la marca: para en ella
var twist_stop_at := INF             # al soltar: cuarto de vuelta donde va a parar (frenada natural)
var twist_stop_dec := 0.0            # frenada (rad/s²) calculada para llegar justo a ese cuarto
var _time_left := INF                # tiempo hasta el suelo (del último paso)
var _rel_rate := 0.0                 # velocidad del tirabuzón al soltar GIRO
var tuck_time := 0.0                 # tiempo agrupado (lateral agrupado = sideflip; abierto = aerial)
var travel_speed := 0.0              # velocidad horizontal total al despegar (takeoff_speed = hacia delante)
var twist_boost := 1.0               # giro heredado de un enlace (hook, raiz, scoot → cork / b-twist)
var spin_bonus := 1.0                # bonificación por recepción perfecta: gira más rápido (y caben más vueltas)
var linked := false                  # sale de un enlace (rondada, flic-flac, hook...)
## Botonera / rueda: mientras se mantiene el botón del mortal el cuerpo sigue agrupado y
## girando (doble, triple... lo que permita la altura). Con ayuda se abre solo si ya no queda
## altura para otra vuelta completa.
var keep_spinning := false
var layout_twist := false
var twist_end_at := -1.0            # mortal pedido tras un tirabuzón: el tirabuzón termina antes de este ángulo de mortal
var post_twist_flip := false         # mortal pedido después del tirabuzón (sale agrupado, sin forma de tirabuzón)
var twist_mode := false               # GIRO inclinado a fondo: modo tirabuzón (mortal más lento, tirabuzón rápido)
const GESTURE_TUCK_MULT := 1.08     # modo gestos: agrupado gira un 8 % más que la calibración
const GESTURE_HOLD_RATE := 11.0     # modo gestos: ritmo de giro agrupado con el botón mantenido (rad/s)
const GESTURE_EXTRA_CAP := 1.34     # botones: las vueltas extra giran lo que haga falta, hasta ~16 rad/s (élite)
## Límite físico de giro de un mortal (rad/s, ~2 vueltas por segundo agrupado): un doble necesita
## más de 1 s de vuelo, así que desde parado no da tiempo (como en la realidad).
const HUMAN_FLIP_MAX := 16.0          # ~2,5 vueltas/s: gimnasta o saltador de élite bien agrupado (dobles, triples...)
var auto_open := false               # agrupado por botón: completa las vueltas pedidas y se abre solo
var kick_side := 1                   # chutada: lado de la pierna de patada            # modo gestos: girar estira el cuerpo (agrupado gira poco)
var twist_queue: Array[int] = []     # tirabuzón combinado: sentidos pendientes tras la vuelta actual
var twist_extra_halves := 0          # medias vueltas ya hechas en sentidos anteriores (combinado)
var twist_combined := false
const QUARTER := PI * 0.5

## Fracción del vuelo en la que cada acrobacia completa su vuelta SIN agruparse. Agrupado
## (hasta ×tuck_mult, de forma progresiva) termina antes y queda tiempo para abrirse.
## Cada truco tiene su ritmo: el backflip es explosivo, el butterfly es amplio y lento.
const CORK_TWIST_AT := 0.3           # ~17°: el tirabuzón del cork arranca con el propio despegue
const CORK_TILT := 0.75               # inclinación del eje del cork (~43°: más tumbado, no vertical)
const COMPLETE_AT := {"back": 0.76, "front": 0.78, "side": 0.76, "aerial": 0.76, "cork": 0.78, "chutada": 0.78,
	"butterfly": 0.72, "kick": 0.64,
	# Suelo: el giro dura casi todo el vuelo (apoyo de manos, sin agrupar)
	"cartwheel": 0.8, "roundoff": 0.78, "bhs": 0.72, "fhs": 0.74}

# Compatibilidad con el resto del código
var pitch_rate: float:
	get: return rate.get("pitch", 0.0)
var roll_rate: float:
	get: return rate.get("roll", 0.0)
var twist_rate: float:
	get: return rate.get("twist", 0.0)
var total_pitch: float:
	get: return total.get("pitch", 0.0)
var total_roll: float:
	get: return total.get("roll", 0.0)
var total_twist: float:
	get: return total.get("twist", 0.0)
var total_spin: float:
	get: return total.get("spin", 0.0)

func _init() -> void:
	reset()

func reset(kind := "run", speed := 0.0) -> void:
	basis = Basis()
	giro_entrada = 0.0
	for ax in AXES:
		rate[ax] = 0.0
		total[ax] = 0.0
		dir[ax] = 0
		base[ax] = 0.0
		settled[ax] = false
		goal[ax] = 0
	max_flips = 0
	seguro = false
	sin_fuerza = 0.0
	de_espaldas = false
	twist_in_flip = false
	active = false
	flicks = 0
	tucked = false
	tuck_amount = 0.0
	shape_tuck = false
	spotting = false
	style = ""
	drive = 0.0
	twist_period = TAU
	takeoff_kind = kind
	takeoff_detail = ""
	takeoff_speed = speed
	air_time = 0.0
	max_height = 0.0
	_new_axes.clear()
	_recal.clear()
	twist_manual = false
	twist_mode = false
	twist_hold = false
	tuck_time = 0.0
	travel_speed = absf(speed)
	twist_boost = 1.0
	spin_bonus = 1.0
	twist_stop_at = INF
	twist_plan = 0
	_plan_done = false
	linked = false
	twist_queue.clear()
	twist_extra_halves = 0
	twist_combined = false
	post_twist_flip = false
	apura = false
	forma = 0
	plancha = false
	twist_end_at = -1.0
	tb_meta = INF
	clava_al_soltar = false
	_mortal_t0 = -1.0

func has_rotation() -> bool:
	if not active:
		return false
	var s := 0.0
	for ax in AXES:
		s += absf(total[ax])
	return s > 0.3

func all_settled() -> bool:
	if not active:
		return true
	for ax in AXES:
		if dir[ax] != 0 and not settled[ax]:
			return false
	return true

func _start_axis(ax: String, s: int) -> void:
	if ax in ["pitch", "roll"] and dir[ax] == 0 and absf(total.twist) < 0.05:
		twist_in_flip = true
	dir[ax] = s
	settled[ax] = false
	goal[ax] = maxi(goal[ax], 1)
	if base[ax] == 0.0:
		_new_axes.append(ax)

## Gesto / joystick derecho en 8 direcciones (x derecha, y arriba):
##   ↓ backflip · ↑ frontflip · ←/→ sideflip (encogido) · ↙/↘ mortal atrás + tirabuzón (cork)
##   ↗ mortal adelante + tirabuzón (Front Full) · ↖ adelante + giro lateral: Aerial (parado)
##   o Butterfly Kick (con carrera)
## Durante un mortal: gesto lateral = añadir tirabuzón; misma dirección = otra vuelta.
## allow_twist = false (doble joystick): la rueda de SALTO solo hace mortales; los tirabuzones
## son exclusivamente del joystick GIRO.
func apply_flick(d: Vector2, allow_twist := true) -> void:
	if d.length() < 0.1:
		return
	var sector := int(round(rad_to_deg(atan2(d.y, d.x)) / 45.0))
	if sector == -4:
		sector = 4
	var horizontal := sector == 0 or sector == 4
	var hs := 1 if sector == 0 else -1
	var any := false
	for ax in AXES:
		if dir[ax] != 0:
			any = true
	if any and _only_twist() and not horizontal and lock_flip_twist:
		return                               # tirabuzón + mortal: habilidad aún bloqueada
	if any and _only_twist() and not horizontal:
		# Solo había giro sobre el eje largo (360, pirueta con GIRO): el botón de mortal arranca el
		# mortal y el giro sigue con él (Back Full, Front Full...). Antes se ignoraba en silencio.
		_flip_over_twist(sector)
		flicks += 1
		active = true
		return
	if not any:
		match sector:
			-2:
				_start_axis("pitch", 1); style = "back"
			2:
				_start_axis("pitch", -1); style = "front"
			0, 4:
				_start_axis("roll", hs); style = "side"
			-1, -3:
				_start_axis("pitch", 1); style = "back"
				if not lock_flip_twist:
					_start_axis("twist", 1 if sector == -1 else -1); style = "cork"
			1:
				_start_axis("pitch", -1); style = "front"
				if not lock_flip_twist:
					_start_axis("twist", 1); twist_period = PI
					goal.twist = 2
			3:
				_start_axis("roll", -1); style = "aerial"      # (sin butterfly: eliminado)
	else:
		if (not allow_twist or lock_flip_twist) and horizontal and dir.roll == 0:
			return                           # zona LATERAL durante un mortal adelante/atrás: no gira
		if horizontal and (dir.pitch != 0 or dir.spin != 0):
			if dir.twist == 0:
				_start_axis("twist", hs)
				twist_period = PI
			elif dir.twist == hs:
				base.twist = minf(base.twist * 2.0, 26.0)   # segundo gesto: tirabuzón doble
				goal.twist += 1
				settled.twist = false
			else:
				settled.twist = false
		elif sector in [-1, -3] and dir.pitch == 1 and dir.twist == 0 and lock_flip_twist:
			pass                             # cork en pleno mortal: habilidad aún bloqueada
		elif sector in [-1, -3] and dir.pitch == 1 and dir.twist == 0:
			_start_axis("twist", 1 if sector == -1 else -1)
			style = "cork"
		else:
			# Misma dirección: otra vuelta con un empujón
			for ax in ["pitch", "roll", "spin"]:
				if dir[ax] != 0:
					settled[ax] = false
					goal[ax] += 1
					if not _recal.has(ax):
						_recal.append(ax)
	flicks += 1
	active = true

## Combinación volteta + tirabuzón aún no desbloqueada y hay un mortal en marcha
func _twist_locked() -> bool:
	return lock_flip_twist and (dir.pitch != 0 or dir.roll != 0)

func _only_twist() -> bool:
	return dir.twist != 0 and dir.pitch == 0 and dir.roll == 0 and dir.spin == 0

## Mortal que empieza sobre un giro ya en marcha: atrás (y diagonales de atrás) o adelante.
func _flip_over_twist(sector: int) -> void:
	if sector in [-2, -1, -3]:
		_start_axis("pitch", 1)
		style = "back"
	elif sector == 3:
		_start_axis("roll", -1)
		style = "aerial"
	else:
		_start_axis("pitch", -1)
		style = "front"

## Joystick SALTO (modo gestos): solo mortales, nunca tirabuzones. Por ángulo (x derecha, y arriba):
##   ↑ mortal adelante · ↗ webster (adelante a una pierna) · ↖ aerial
##   ← → mortal lateral · ↓ mortal atrás · ↘ ↙ gainer (mortal atrás avanzando)
## Durante un mortal, la misma dirección = otra vuelta; otra dirección no cambia el giro.
func apply_salto(d: Vector2) -> void:
	if d.length() < 0.1:
		return
	var sector := int(round(rad_to_deg(atan2(d.y, d.x)) / 45.0))
	if sector == -4:
		sector = 4
	var any := false
	for ax in AXES:
		if dir[ax] != 0:
			any = true
	if any and _only_twist() and sector not in [0, 4]:
		_flip_over_twist(sector)
		flicks += 1
		active = true
		return
	if any:
		var ax := primary_axis()
		var same: bool = (ax == "pitch" and ((sector in [-2, -1, -3] and dir.pitch == 1) or (sector == 2 and dir.pitch == -1))) \
			or (ax == "pitch" and sector == 1 and dir.pitch == -1) or (ax == "roll" and sector in [0, 4, 3])
		if same and ax != "twist":
			# Otra vuelta solo si cabe antes del suelo (agrupado a tope): si no, se queda en la que
			# está y cae limpio (antes la forzaba y caía mal o se estrellaba)
			if not can_add_flip(ax):
				return
			_mark_post_twist()
			settled[ax] = false
			goal[ax] += 1
			if not _recal.has(ax):
				_recal.append(ax)
			flicks += 1
		return
	match sector:
		2:
			_start_axis("pitch", -1); style = "front"
		1:
			_start_axis("pitch", -1); style = "front"
			takeoff_speed = maxf(takeoff_speed, 4.5)      # webster: mortal adelante a una pierna
		3:
			_start_axis("roll", -1); style = "aerial"
		0, 4:
			_start_axis("roll", 1 if sector == 0 else -1); style = "side"
		-2:
			_start_axis("pitch", 1); style = "back"
		-1, -3:
			_start_axis("pitch", 1); style = "back"
			takeoff_speed = maxf(takeoff_speed, 4.5)      # gainer: mortal atrás avanzando
	flicks += 1
	active = true

## Movimientos de suelo (joystick derecho sin SALTO): rueda, rondada, flic-flac, paloma.
func start_ground(kind: String, side: int) -> void:
	match kind:
		"cartwheel":
			_start_axis("roll", side)
		"roundoff":
			_start_axis("roll", side)
			_start_axis("twist", side)
			twist_period = PI
			goal.twist = 1                    # media vuelta: cae mirando hacia atrás
		"bhs":
			_start_axis("pitch", 1)
		"fhs":
			_start_axis("pitch", -1)
	style = kind
	flicks += 1
	active = true

## Giro sobre el eje largo con el cuerpo vertical (patadas giratorias 360/540/720...).
## Sin acrobacia en curso: empieza un giro de 360 (cada toque más suma media vuelta).
## Durante un mortal: añade un tirabuzón completo (Back Full, Front Full, Gainer Full...).
func apply_kick(d := 1) -> void:
	var any := false
	for ax in AXES:
		if dir[ax] != 0:
			any = true
	if not any:
		style = "kick"
		twist_period = PI
		_start_axis("twist", d)
		goal.twist = 2
	elif dir.twist == 0:
		twist_period = PI
		_start_axis("twist", d)
		goal.twist = 2
	elif settled.twist and (dir.pitch != 0 or dir.roll != 0):
		# PIRU encadenada (p. ej. front con tirabuzón y medio + piru): el tirabuzón anterior ya
		# terminó; este es un tirabuzón COMPLETO dentro del mortal siguiente, con forma de piru
		# (no un backflip agrupado y luego girar de pie)
		twist_manual = false
		twist_hold = false
		twist_stop_at = INF
		post_twist_flip = false
		var done := int(round(absf(float(total.twist)) / twist_period))
		goal.twist = done + int(round(TAU / twist_period))
		settled.twist = false
		if not _recal.has("twist"):
			_recal.append("twist")
	else:
		goal.twist += 1
		settled.twist = false
		if not _recal.has("twist"):
			_recal.append("twist")
	flicks += 1
	active = true

## Círculo dibujado en el joystick morado (modo gestos): una vuelta entera de tirabuzón en el
## sentido del círculo (d = +1 horario / derecha). Sin mortal = giro de 360 sobre el eje largo.
## El mismo sentido otra vez = doble, triple...; el sentido contrario = tirabuzón combinado (al
## terminar la vuelta en curso cambia de sentido). Solo se acepta si da tiempo antes de caer.
func add_twist_turn(d: int, time_left: float, t: MoveTuning) -> bool:
	if _twist_locked():
		return false
	var any := false
	for ax in AXES:
		if dir[ax] != 0:
			any = true
	var left := 0.0
	if dir.twist != 0:
		left = maxf(goal.twist * twist_period - absf(total.twist), 0.0) + TAU * twist_queue.size()
	var cap := t.twist_rate_max * 1.6
	if left + TAU > maxf(time_left - 0.12, 0.0) * cap:
		return false                         # no da tiempo a otra vuelta: no se empieza
	if dir.twist == 0:
		twist_period = PI
		_start_axis("twist", d)
		goal.twist = 2
		if not any:
			style = "kick"
	elif dir.twist == d and twist_queue.is_empty():
		goal.twist += int(round(TAU / twist_period))
		settled.twist = false
		if not _recal.has("twist"):
			_recal.append("twist")
	else:
		twist_queue.append(d)
	flicks += 1
	active = true
	return true

## Medias vueltas de tirabuzón añadidas (aerial twist, cork 720).
func add_twist_halves(n: int, d: int) -> void:
	if n <= 0 or _twist_locked():
		return
	if dir.twist == 0:
		twist_period = PI
		_start_axis("twist", 1 if d >= 0 else -1)
		goal.twist = n
	else:
		goal.twist += int(n * PI / twist_period)
		settled.twist = false
		if not _recal.has("twist"):
			_recal.append("twist")
	active = true

## Tirabuzón combinado: la vuelta en curso terminó y queda otra en sentido contrario.
func _next_twist_segment() -> void:
	var k := roundf(total.twist / TAU)
	twist_extra_halves += int(absf(k)) * 2
	total.twist -= k * TAU
	dir.twist = twist_queue.pop_front()
	goal.twist = 2
	twist_period = PI
	settled.twist = false
	rate.twist = 0.0
	twist_combined = true
	if not _recal.has("twist"):
		_recal.append("twist")

## Joystick GIRO (eje x, -1..1): tirabuzón sobre el eje largo para CUALQUIER mortal.
## Mantenerlo inclinado gira (más inclinado = más rápido); al soltarlo el giro termina en el
## cuarto de vuelta más cercano: ¼ (hyper), ½, ¾, 1 (full), 1½, 2... Sin mortal = pirueta.
## GIRO AÉREO ANALÓGICO (joystick morado). x = inclinación horizontal (-1..1): izquierda =
## antihorario, derecha = horario; más inclinación = más velocidad (curva progresiva). Funciona
## durante cualquier mortal y en cualquier momento del vuelo: se puede añadir, reducir, frenar o
## invertir el giro. held = hay un dedo en el joystick (en el centro frena y estabiliza).
## La velocidad cambia con aceleración suave (sin saltos) y al soltar decelera de forma natural;
## la asistencia solo encaja en un cuarto de vuelta si el giro ya va lento y está cerca.
const TWIST_DEAD := 0.1
## Chutada: patada al aire sacando pecho y mirando arriba a un lado; de ahí sale la inclinación
## (eje fuera de vertical) y el cuerpo gira un poco mientras hace el mortal atrás (empieza recto).
## Con medio tirabuzón más es un cheat gainer y con uno completo, un cork.
const CHUTADA_TURN := PI / 4.0         # 45° justo al despegar, girando la cintura (sigue siendo chutada)
const CHUTADA_TURN_TIME := 0.1        # s: el giro se hace en el despegue, no durante el mortal
var giro_entrada := 0.0                # parte de los 45° ya girada en el paso de entrada (0..1)
const CHUTADA_TILT := 0.42             # inclinación del eje durante la chutada
const TWIST_TILT := 0.32               # mortal con tirabuzón: el eje va algo en diagonal (no tan recto)
const BACK_TWIST_TILT := deg_to_rad(45.0)   # mortal ATRÁS con tirabuzón (suelo, barra, muro...): visto de frente gira sobre la diagonal de un cuadrado (de esquina inferior a superior)
const BACK_TWIST_PLANO := deg_to_rad(2.0)  # apenas abierto alrededor de esa diagonal: un óvalo estrecho, nunca horizontal
## Joystick GIRO (modo gestos), dos zonas: inclinarlo un poco = GIRO (gira sin frenar el mortal:
## caben dobles, uno con tirabuzón y otro sin); deslizar más allá de TWIST_MODE_AT = TIRABUZÓN
## (el cuerpo se estira, el mortal va más despacio y el tirabuzón al máximo: un mortal, muchos giros).
const TWIST_MODE_AT := 0.72
const GIRO_FRAC := 1.15                # velocidad de tirabuzón en la zona GIRO (fracción de la máxima)
const TWIST_MODE_BOOST := 1.15         # zona TIRABUZÓN: algo por encima de la máxima (controlable)
const FLIP_TWIST_BOOST := 2.0       # tirabuzón con GIRO dentro de un mortal (piru, cork, front full...)
const KICK_SPIN_BOOST := 1.5        # piruetas sin mortal (rondada + GIRO, patada 360...): caben 3 en el rebote
const TWIST_MODE_FLIP := 0.5           # zona TIRABUZÓN: el mortal gira a la mitad
var flip_tw_boost := 1.0
## GIRO mantenido dentro de un mortal: vueltas enteras que caben en el vuelo (0 = sin plan). El
## tirabuzón se reparte para completarlas justo antes de caer, en vez de cortarse en la vuelta y media
## cuando el mortal acababa antes que el vuelo. Soltar GIRO sigue parando donde se suelta.
var twist_plan := 0
var _plan_done := false
var _plan_t := 0.0                   # s que quedan para completarlo
const PLAN_FROM := 1.05              # vueltas ya hechas para empezar a planear (soltar antes: piru normal)
const PLAN_ROUND := 0.65             # se redondea a la entera siguiente si faltaba algo menos de media
const PLAN_LINKED := 0.12             # viene de rondada o flic-flac: el impulso ayuda a cerrar otra
const PLAN_MAX_RATE := 44.0          # rad/s: más rápido no es creíble
const PLAN_LET_GO := 16.0
const PLAN_EXTRA := 0.15             # s que se puede alargar el mortal para acabar a la vez (desde muy alto no se estira más)
const PLAN_END := 0.12               # s antes de caer: ya está recto para aterrizar

## REPARTO DEL GIRO EN EL VUELO. Un mortal gira desde que despega hasta que toca el suelo, dure lo que dure
## el salto: ni acaba arriba y baja de pie, ni se frena de golpe. El tirabuzón va dentro, a una sola
## velocidad: al empezar se decide cuántas vueltas caben y todas salen iguales.
const REPARTO := ["back", "front", "side", "aerial", "cork", "chutada", "gainer", "webster"]
const MANTENIDO := 12.6                # rad/s: dos vueltas por segundo, bien agrupado
const MORTAL_FIN := 0.02               # s antes de tocar el suelo en que queda vertical
const TB_FIN := 0.03                   # s antes de tocar el suelo en que acaba el tirabuzón
const TB_ABRE := 0.12                  # s que se guarda para abrirse tras varias vueltas
const TB_VISTO := 20.5                 # rad/s: algo más de tres vueltas por segundo; a más ya no se distinguen, solo si no hay otra
const TB_MAX := 26.5                   # rad/s: 4 vueltas por segundo, un tirabuzón de élite
const TB_MIN := 12.5                    # GIRO apenas inclinado: una vuelta tranquila
const TB_DESDE := 0.55                 # rad de mortal: antes de esto aún está de pie y no gira
const TB_PRONTO := 0.17                # con dos o más vueltas por delante el giro arranca en los primeros grados del mortal
const TB_DECIDE := 0.1                 # s para acabar de inclinar GIRO antes de fijar las vueltas
var tb_meta := INF                     # ángulo (con signo) en que acaba el tirabuzón; INF = sin plan
var tb_t := 0.0                        # s desde que se fijó el plan
var clava_al_soltar := false           # hay otro mortal pedido: al soltar GIRO se clava y sigue agrupado
## PIRU DENTRO, MORTAL FUERA: con vuelo de sobra (rondada, carrera, altura) un solo tirabuzón se hace en la primera
## parte del salto; así, al verlo terminar, aún se puede pedir otro mortal con el botón y sale agrupado.
const PIRU_DENTRO := 0.4               # parte del vuelo en que acaba
const PIRU_VUELO := 0.84               # s de vuelo desde los que se hace así
const APURA := 20.0                    # rad/s: tope del mortal que se añade detrás (algo más de tres vueltas por segundo, muy agrupado)
var forma := 0                         # tirabuzón pedido encogido (+1, dedo arriba) o estirado (-1, abajo); 0 = según las vueltas
var apura := false                     # hay un mortal añadido tras el tirabuzón
var _mortal_t0 := -1.0                 # momento del vuelo en que empezó el mortal

func reparte() -> bool:
	return layout_twist and active and style in REPARTO and (dir.pitch != 0 or dir.roll != 0) and _time_left < INF

## Mortal hacia atrás con tirabuzón (cork incluido): vueltas de tirabuzón con las que va a caer; 0 = no es ese movimiento.
## Tirabuzón y medio ya decidido (no de paso hacia más vueltas): 1 en los mortales hacia atrás,
## -1 en los de delante, 0 si no lo es.
func uno_y_medio() -> int:
	if dir.twist == 0 or dir.pitch == 0 or maxi(goal.pitch, goal.roll) > 1 or post_twist_flip:
		return 0
	if twist_manual and tb_meta == INF and not settled.twist:
		# con el giro mantenido no se sabe cuántas serán; al soltarlo ya está decidido dónde para
		return 0 if twist_stop_at == INF or absf(absf(twist_stop_at) / TAU - 1.5) > 0.12 else (-1 if dir.pitch < 0 else 1)
	var v: float = (absf(tb_meta) if tb_meta != INF else (absf(total.twist) if twist_manual else float(goal.twist) * twist_period)) / TAU
	return 0 if absf(v - 1.5) > 0.12 else (-1 if dir.pitch < 0 else 1)

func vueltas_atras() -> float:
	if not active or dir.pitch <= 0 or dir.twist == 0 or goal.pitch > 1 or style not in ["back", "cork"] or post_twist_flip or tucked and not layout_twist:
		return 0.0
	if tb_meta == INF and absf(total.twist) < 0.1 * TAU:
		return 1.0 if layout_twist or twist_manual else maxf(float(goal.twist) * twist_period / TAU, 1.0)
	var v: float = (absf(tb_meta) if tb_meta != INF else (absf(total.twist) if twist_manual else float(goal.twist) * twist_period)) / TAU
	return v if v > 0.7 else 0.0

## Peso del giro según el momento del vuelo (0 despegue, 1 suelo): coge velocidad al agruparse y la
## pierde al abrirse, como un cuerpo que conserva su impulso.
## Con varios tirabuzones (`entra`) el mortal va por delante: coge vuelta desde el despegue, para que se lea como
## mortal con tirabuzón y no como un tirabuzón suelto.
static func _peso(k: float, vueltas: int, entra := false, dentro := false) -> float:
	if dentro:
		return lerpf(1.0, 1.4, smoothstep(0.0, 0.10, k)) * lerpf(1.0, 0.55, smoothstep(0.38, 0.62, k))
	if entra:
		# el latigazo de la patada: el tronco pasa rápido por tumbado y cuando las piernas se juntan ya están en línea con él
		var latigo := 1.0 + 0.22 * smoothstep(0.08, 0.16, k) * (1.0 - smoothstep(0.21, 0.32, k))
		return lerpf(1.1, 1.45, smoothstep(0.0, 0.10, k)) * lerpf(1.0, 0.5, smoothstep(0.2, 0.55, k)) * latigo
	var fin := 0.7 if vueltas <= 1 else 0.8
	return lerpf(0.6, 1.0, smoothstep(0.0, 0.16, k)) * lerpf(1.0, fin, smoothstep(0.7, 1.0, k))

## EN PLANCHA solo si el jugador lo pide (botón PLANCHA): cualquier otro mortal va agrupado, caiga de donde caiga.
var plancha := false
func estirado() -> float:
	return 1.0 if plancha and active and dir.pitch != 0 and dir.twist == 0 else 0.0

## Sideflip: primero se sube recto y el giro arranca ya en el aire, al meter las rodillas.
func _primero_sube(k: float) -> float:
	return lerpf(0.65, 1.0, smoothstep(0.02, 0.16, k)) if style == "side" else 1.0

## Velocidad (rad/s) para que `falta` radianes acaben justo al llegar al suelo, con esa forma.
func _ritmo_mortal(falta: float, queda: float, vueltas: int) -> float:
	var ido := maxf(air_time - _mortal_t0, 0.0)
	var todo := ido + queda
	var k := ido / todo
	var entra := vueltas == 1 and vueltas_atras() > 1.15
	var dentro := vueltas == 1 and piru_dentro()
	var suma := 0.0
	for i in 12:
		suma += _peso(k + (1.0 - k) * (float(i) + 0.5) / 12.0, vueltas, entra, dentro) * _primero_sube(k + (1.0 - k) * (float(i) + 0.5) / 12.0)
	return falta * _peso(k, vueltas, entra, dentro) * _primero_sube(k) / maxf(suma / 12.0 * queda, 0.001)

## Mortal atrás con un solo tirabuzón y vuelo para hacerlo pronto.
func piru_dentro() -> bool:
	if int(dir.pitch) <= 0 or dir.twist == 0 or tb_meta == INF or absf(tb_meta) > TAU * 1.05 or absf(tb_meta) < TAU * 0.7:
		return false
	return maxf(air_time - _mortal_t0, 0.0) + _time_left >= PIRU_VUELO and _mortal_t0 >= 0.0

## Tope de giro de un mortal pedido ahora: el segundo (también detrás de un tirabuzón) se hace cerrándose del todo y apurando;
## del tercero en adelante hace falta altura de verdad.
func tope_mortal() -> float:
	return APURA if maxi(goal.pitch, goal.roll) == 1 and (dir.twist == 0 or absf(tb_meta) < TAU * 1.05) else HUMAN_FLIP_MAX

## GIRO inclinado dentro de un mortal: vueltas enteras que caben y velocidad constante hasta el suelo.
## Al soltarlo acaba en el medio tirabuzón que tocaba, repartido en lo que queda de vuelo.
func _tirabuzon(x: float, u: float, dt: float) -> void:
	var queda := maxf(_time_left - TB_FIN, dt)
	if u > 0.0:
		var s := 1.0 if x > 0.0 else -1.0
		if _flip_prog() < TB_DESDE and absf(total.twist) < 0.01 and not (_flip_prog() >= _pronto() and _caben(x, queda) > 1.94):
			dir.twist = int(s)
			return
		if tb_meta == INF or signf(rate.twist) == -s or not twist_hold:
			tb_meta = INF
			tb_t = 0.0
		tb_t += dt
		if tb_meta == INF or tb_t <= TB_DECIDE:
			var aqui: float = total.twist * s
			var llega: float = aqui + _caben(x, queda) * TAU
			var n := floorf(llega / TAU + 0.06) * TAU
			if n < aqui + 0.3:
				n = floorf(llega / PI + 0.1) * PI          # ya no cabe entera: media
			if n >= aqui + 0.3 and (tb_meta == INF or n > tb_meta * s):
				tb_meta = n * s
			elif tb_meta == INF:
				tb_meta = total.twist                  # sin tiempo: no lo empieza
	elif twist_hold or tb_meta == INF:
		# Recién soltado: acaba en el medio tirabuzón siguiente (un toque corto, en el cuarto)
		var s := signf(rate.twist)
		if s == 0.0:
			tb_meta = total.twist
		else:
			var aqui: float = total.twist * s
			var paso := QUARTER if aqui < QUARTER * 0.8 else PI
			tb_meta = ceilf((aqui + absf(rate.twist) * 0.02) / paso - 0.15) * paso * s
	twist_hold = u > 0.0
	var falta: float = tb_meta - total.twist
	if absf(falta) < 0.004:
		total.twist = tb_meta
		rate.twist = 0.0
		settled.twist = true
		if absf(total.twist) < 0.01 and u == 0.0:
			dir.twist = 0
			twist_manual = false
		return
	settled.twist = false
	dir.twist = 1 if falta > 0.0 else -1
	var v := minf(absf(falta) / queda, TB_MAX * 1.15)
	if absf(tb_meta) > TAU * 1.5:
		# varias vueltas: acaba un poco antes y se abre buscando el suelo, si no hace falta correr más de la cuenta para ello
		v = maxf(v, minf(absf(falta) / maxf(queda - TB_ABRE, dt), TB_VISTO))
	if piru_dentro():
		v = maxf(v, minf(absf(falta) / maxf((air_time - _mortal_t0 + _time_left) * PIRU_DENTRO - (air_time - _mortal_t0), dt), TB_VISTO))
	if patada() and absf(tb_meta) > TAU * 1.5 and int(dir.pitch) > 0:
		# la patada lanza el giro: nace suave con la pierna subiendo (girado del todo, la cadera no podría sostenerla en la
		# diagonal) y al cerrar las piernas ya va a su ritmo, constante hasta el suelo y sin acelerones
		v *= lerpf(0.3, 1.0, smoothstep(0.09, 0.17, _flip_prog() / TAU))
	if post_twist_flip and u == 0.0:
		v = maxf(v, TB_MAX * 0.8)            # se ha pedido otro mortal: el tirabuzón se clava y sigue agrupado
	rate.twist = move_toward(rate.twist, signf(falta) * v, 700.0 * dt)
	total.twist += signf(rate.twist) * minf(absf(rate.twist) * dt, absf(falta)) if signf(rate.twist) == signf(falta) else rate.twist * dt

## A una pierna primero patea y luego gira; a dos pies el giro sale casi del suelo.
func _pronto() -> float:
	return 0.25 if patada() else TB_PRONTO

## ¿Lanza el giro con una patada? Solo el cork, la chutada o con UN PIE; un mortal atrás con tirabuzón salta con las dos piernas a la vez.
func patada() -> bool:
	return un_pie or style in ["cork", "chutada"]

## Vueltas de tirabuzón que dan tiempo con GIRO así de inclinado.
func _caben(x: float, queda: float) -> float:
	var g := clampf((absf(x) - TWIST_DEAD) / (TWIST_MODE_AT - TWIST_DEAD), 0.0, 1.0)
	return lerpf(TB_MIN, TB_MAX, pow(g, 1.35)) * queda / TAU

func twist_input(x: float, dt: float, t: MoveTuning, held := false) -> void:
	flip_tw_boost = 1.0
	if _twist_locked():
		x = 0.0
	if reparte() and (absf(x) > TWIST_DEAD or (twist_manual and not held)):
		var ux := clampf((absf(x) - TWIST_DEAD) / (1.0 - TWIST_DEAD), 0.0, 1.0)
		twist_mode = absf(x) >= TWIST_MODE_AT
		if ux > 0.0:
			if not twist_manual:
				tb_meta = INF
				twist_hold = false
			twist_manual = true
			if (style == "back" and linked and takeoff_kind in ["run", "stand"]) or style == "chutada":
				style = "cork"
		elif clava_al_soltar and not held:
			clava_al_soltar = false
			_mark_post_twist()
		_tirabuzon(x, ux, dt)
		return
	tb_meta = INF
	# El tirabuzón va dentro del mortal: al acabar el mortal (o a punto de tocar el suelo) se da
	# por soltado GIRO y para en el medio tirabuzón siguiente; nunca gira de pie
	if active and int(dir.get("pitch", 0)) != 0 and float(goal.get("pitch", 0)) > 0.0:
		var fp := absf(float(total.pitch)) / (TAU * float(goal.pitch))
		if _plan_done and held:
			return                               # vueltas completadas: recto hasta el suelo
		if (fp > 0.97 or _time_left < 0.15) and twist_plan == 0:
			x = 0.0
			held = false
	var u := clampf((absf(x) - TWIST_DEAD) / (1.0 - TWIST_DEAD), 0.0, 1.0)
	twist_mode = layout_twist and absf(x) >= TWIST_MODE_AT
	held = held or u > 0.0
	if u > 0.0:
		var s := 1 if x > 0.0 else -1
		if not twist_manual:
			if dir.twist != 0 and not settled.twist and style == "cork" and s == dir.twist:
				pass                             # cork: el GIRO en el mismo sentido toma el tirabuzón de la patada
			twist_manual = true                  # toma el control (también de un giro automático en curso)
			if absf(rate.twist) < 0.01:
				dir.twist = s
			settled.twist = false
			if style == "":
				style = "kick"                   # giro sin mortal: pirueta / patada giratoria
			active = true
		# Mortal atrás + tirabuzón: suelto es un PIRU; dentro de un combo es un CORK
		if style == "back" and linked and takeoff_kind in ["run", "stand"]:
			style = "cork"
		if style == "chutada":
			style = "cork"                       # chutada + GIRO = cork (360, 540, 720 según lo mantengas)
	if not twist_manual:
		twist_hold = false
		return
	twist_hold = held
	settled.twist = false
	var target := 0.0
	if u > 0.0 or held:
		twist_stop_at = INF                      # el jugador manda: se olvida la parada calculada
	if u > 0.0:
		# El giro manual no acumula el bonus de los enlaces (antes cada truco enlazado lo aceleraba
		# más y costaba decidir cuándo parar): siempre la misma velocidad para la misma inclinación
		var maxs: float = Settings.twist_max_speed * Settings.twist_sensitivity * minf(twist_boost, 1.1)
		if style == "kick" and int(dir.get("pitch", 0)) == 0 and int(dir.get("roll", 0)) == 0:
			maxs *= KICK_SPIN_BOOST      # piruetas en vertical: cuerpo recto y brazos pegados, giran más rápido
		elif int(dir.get("pitch", 0)) != 0 or int(dir.get("roll", 0)) != 0:
			# Tirabuzón dentro de un mortal (piru, cork...): cuerpo estirado y brazos cerrados, gira
			# como un atleta de verdad (~3,7 vueltas/s). A 2,5 vueltas/s tras un flic-flac solo cabían
			# 2 y se paraba de pie antes de caer
			# Solo pasada la vuelta y media (busca 2, 3...): piru, back half, front full y 540
			# se controlan igual que siempre
			flip_tw_boost = lerpf(1.0, FLIP_TWIST_BOOST, smoothstep(TAU * 1.1, TAU * 1.6, absf(float(total.twist))))
			maxs *= flip_tw_boost
		target = signf(x) * maxs * lerpf(0.18, 1.0, pow(u, 1.35))
		if layout_twist:
			if twist_mode:
				target = signf(x) * maxs * TWIST_MODE_BOOST          # estirado: tirabuzón a tope
			else:
				# Zona GIRO: tirabuzón a buen ritmo sin tocar el mortal (aunque vaya agrupado)
				var g := clampf((absf(x) - TWIST_DEAD) / (TWIST_MODE_AT - TWIST_DEAD), 0.0, 1.0)
				target = signf(x) * maxs * GIRO_FRAC * lerpf(0.3, 1.0, g)
	target = _planned_rate(target, u, dt)
	if _plan_done:
		return
	var acc: float
	if u > 0.0 and signf(target) != signf(rate.twist) and absf(rate.twist) > 0.05:
		acc = Settings.twist_accel * 1.6               # inversión: cambia de sentido enseguida
	elif u > 0.0 and twist_plan > 0:
		acc = 900.0
	elif u > 0.0 and absf(target) >= absf(rate.twist):
		acc = Settings.twist_accel * flip_tw_boost * flip_tw_boost   # cierra los brazos: acelera de golpe
	elif u > 0.0:
		acc = Settings.twist_accel * 0.8                # acercando al centro: reduce progresivamente
	elif held:
		acc = Settings.twist_decel * 2.2                # dedo en el centro: frena y estabiliza
	else:
		acc = Settings.twist_decel                      # soltado: inercia natural
	if u == 0.0 and not held and Settings.twist_assist > 0.0 and absf(rate.twist) > 0.3:
		# Soltado con asistencia: frena de forma natural pero calculada para parar justo en el
		# siguiente cuarto de vuelta en el sentido del giro (nunca vuelve atrás)
		var sgn := signf(rate.twist)
		var dec: float = maxf(Settings.twist_decel, 1.0)
		if twist_stop_at == INF or (not _clava and signf(twist_stop_at - float(total.twist)) != sgn):
			# Cuarto de vuelta más cercano, alcanzable frenando entre 0,6× y 3× la frenada configurada
			# (como un atleta que clava el tirabuzón: firme y muy corto, nunca hacia atrás)
			var stop_d: float = rate.twist * rate.twist / (2.0 * dec)
			var here: float = float(total.twist) * sgn
			# (sesgo hacia donde está ahora: al soltar a la altura de un cuarto, para en ese cuarto)
			# Pasado el primer cuarto, para en medios tirabuzones (½, 1, 1½, 2...): es mucho más fácil
			# clavar 1, 2 o 3 exactos (un toque corto sigue dando el ¼ del Hyper)
			var stp: float = QUARTER if here < QUARTER * 0.8 else PI
			var q: float = roundf((here + stop_d * 0.35) / stp) * stp
			var lo: float = here + rate.twist * rate.twist / (2.0 * dec * lerpf(1.5, 9.0, Settings.twist_assist))
			var hi: float = here + rate.twist * rate.twist / (2.0 * dec * 0.6)
			if q < lo:
				q = ceilf(lo / stp) * stp
			elif q > hi:
				q = maxf(floorf(hi / stp) * stp, ceilf(lo / stp) * stp)
			var mk := marca(here / TAU) if Settings.twist_slowmo else 0.0
			_clava = mk > 0.0
			if _clava:
				q = mk * TAU
			twist_stop_at = q * sgn
			twist_stop_dec = 0.0
			_rel_rate = absf(rate.twist)
		var nxt: float = twist_stop_at
		var rem: float = (nxt - float(total.twist)) * sgn
		# Frenada constante calculada para llegar justo al cuarto elegido (perfil suave, sin saltos)
		if twist_stop_dec <= 0.0:
			twist_stop_dec = rate.twist * rate.twist / maxf(2.0 * rem, 0.0001)
		var want: float = sqrt(2.0 * twist_stop_dec * maxf(rem, 0.0))
		want = clampf(want, minf(2.5, absf(rate.twist)), absf(rate.twist))
		# Que llegue antes de tocar el suelo (si no, aterrizaría a medio tirabuzón): frena menos
		if _time_left < INF:
			want = maxf(want, minf(maxf(rem, 0.0) / maxf(_time_left - 0.1, 0.05), _rel_rate * 1.15))
		if _clava and rem < 0.0:
			total.twist = move_toward(total.twist, nxt, 4.0 * dt)        # pasado por muy poco: se asienta en la marca
			rate.twist = 0.0 if absf(float(total.twist) - nxt) < 0.001 else sgn * 0.5
			if rate.twist == 0.0:
				twist_stop_at = INF
		elif rem <= absf(want) * dt:
			total.twist = nxt
			rate.twist = 0.0
			twist_stop_at = INF
		else:
			rate.twist = sgn * want
		target = rate.twist
		acc = 0.0
	rate.twist = move_toward(rate.twist, target, acc * dt) if acc > 0.0 else rate.twist
	# Asistencia: solo si ya no se pide giro y va lento, ayuda a terminar en el cuarto de vuelta
	# más cercano (nunca contra una orden del jugador)
	if u == 0.0 and held and Settings.twist_assist > 0.0 and absf(rate.twist) < 2.5:
		var stp2: float = QUARTER if absf(float(total.twist)) < QUARTER * 0.8 else PI
		var tq: float = roundf(float(total.twist) / stp2) * stp2
		var off: float = tq - float(total.twist)
		if absf(off) < (0.45 if stp2 == QUARTER else 0.9):
			var pull := signf(off) * minf(absf(off) * 8.0, 3.0) * Settings.twist_assist
			rate.twist = lerpf(rate.twist, pull, 1.0 - exp(-10.0 * dt))
	total.twist += rate.twist * dt
	if absf(rate.twist) > 0.01:
		dir.twist = 1 if rate.twist > 0.0 else -1
	if u == 0.0 and absf(rate.twist) < 0.05:
		rate.twist = 0.0
		settled.twist = true
		if absf(total.twist) < 0.2 and not held:
			total.twist = 0.0
			dir.twist = 0                        # toque accidental: sin tirabuzón
			twist_manual = false

## Velocidad para que quepan las vueltas enteras del plan (o `target` si no hay plan)
func _planned_rate(target: float, u: float, dt: float) -> float:
	var sgn := signf(target)
	if u <= 0.0 or _time_left == INF or int(dir.get("pitch", 0)) == 0 or signf(float(total.twist)) != sgn:
		if twist_plan > 0:
			rate.twist = clampf(rate.twist, -PLAN_LET_GO, PLAN_LET_GO)      # suelta: abre los brazos y frena
		twist_plan = 0
		_plan_done = false
		return target
	var here := absf(float(total.twist))
	if here < TAU * PLAN_FROM:
		return target
	if twist_plan == 0:
		var fl := TAU * float(goal.pitch) - absf(float(total.pitch))
		_plan_t = maxf(fl, 0.0) / maxf(absf(float(rate.pitch)), 2.5) + PLAN_EXTRA
	else:
		_plan_t -= dt
	var room := maxf(minf(_plan_t, _time_left - PLAN_END), 0.001)
	if _time_left > PLAN_END:
		# Hasta dónde llegaría solo: ritmo normal y, pasada la vuelta y media, con los brazos cerrados
		var nat := absf(target) / flip_tw_boost
		var t1 := maxf(TAU * 1.5 - here, 0.0) / nat
		var to := here + nat * room if t1 >= room else maxf(here, TAU * 1.5) + nat * FLIP_TWIST_BOOST * (room - t1)
		var n := int(floor(to / TAU + PLAN_ROUND + (PLAN_LINKED if linked else 0.0)))
		if n > twist_plan and n * TAU > here and (n * TAU - here) / room <= PLAN_MAX_RATE:
			twist_plan = n
	if twist_plan == 0:
		return target
	var rem := twist_plan * TAU - here
	if rem <= absf(rate.twist) / 60.0 or rem <= 0.02:
		total.twist = sgn * twist_plan * TAU
		rate.twist = 0.0
		settled.twist = true
		_plan_done = true
		return 0.0
	return sgn * clampf(minf(rem / room, sqrt(1800.0 * rem)), 6.0, PLAN_MAX_RATE)

## Pide una vuelta más del mortal en curso (botón de mortal pulsado otra vez). Con force, en
## cualquier momento; sin él, solo si la vuelta en curso ya pasó de la mitad. Se agrupa a tope:
## gira más rápido, hasta un máximo físico (sin altura no se completa).
## Botón de mortal soltado: el mortal termina en la vuelta en curso (no en las que se habían pedido
## de más mientras estaba mantenido). Abierto gira más despacio: si no llega, no cae de pie.
func stop_at_current() -> void:
	for ax in ["pitch", "roll"]:
		if dir[ax] == 0:
			continue
		var g := maxi(1, int(ceil(absf(total[ax]) / TAU - 0.0001)))
		if g < goal[ax]:
			goal[ax] = g

## Forma de tirabuzón (piernas juntas, poco agrupado): mientras gira el tirabuzón. Un mortal pedido
## después (doble + front con tirabuzón y medio + backflip) vuelve a ser un mortal agrupado.
func twist_shape() -> bool:
	if dir.twist == 0 or (dir.pitch == 0 and dir.roll == 0):
		return false
	if post_twist_flip and twist_end_at > 0.0 and _flip_prog() >= twist_end_at:
		return false                     # ya en el mortal siguiente: agrupado como un backflip
	return not (post_twist_flip and settled.twist)

func _flip_prog() -> float:
	return absf(total.pitch) if dir.pitch != 0 else absf(total.roll)

## Mortal añadido con un tirabuzón en curso (cork/piru + ATRÁS = «full in, back out»): el tirabuzón
## se acaba dentro de la vuelta actual y la siguiente sale agrupada, sin forma de tirabuzón.
func _mark_post_twist() -> void:
	if dir.twist == 0 or settled.twist:
		post_twist_flip = post_twist_flip or dir.twist != 0
		return
	post_twist_flip = true
	var pr := _flip_prog()
	twist_end_at = (floorf(pr / TAU) + 1.0) * TAU - 0.5

## ¿Cabe otra vuelta de mortal antes del suelo? Ritmo necesario frente al máximo humano agrupado
## (con un tirabuzón aún girando, algo menos: el giro largo frena el mortal).
func can_add_flip(ax := "") -> bool:
	if ax == "":
		ax = "pitch" if dir.pitch != 0 else "roll"
	if _time_left == INF:
		return true
	var left_rot: float = (float(goal[ax]) + 1.0) * TAU - absf(float(total[ax]))
	var lim := HUMAN_FLIP_MAX * 1.07 * minf(spin_bonus, 1.1)
	if dir.twist != 0 and not settled.twist:
		lim *= 0.96
	return left_rot / maxf(_time_left, 0.05) <= lim

## Vueltas de mortal pedidas en este salto.
func vueltas_pedidas() -> int:
	return maxi(goal.pitch if dir.pitch != 0 else 0, goal.roll if dir.roll != 0 else 0)

func request_flip(force := false) -> void:
	apura = tope_mortal() > HUMAN_FLIP_MAX
	if dir.twist != 0:
		_mark_post_twist()
	for ax in ["pitch", "roll"]:
		if dir[ax] == 0:
			continue
		var prog := absf(total[ax])
		if force or prog > goal[ax] * TAU - PI:
			goal[ax] += 1
			settled[ax] = false
			# Agrupado fuerte: gira lo que haga falta, pero con un tope físico (step lo limita);
			# si con ese tope no da tiempo antes del suelo, la vuelta no se completa
			if not _recal.has(ax):
				_recal.append(ax)
		return

## Cuartos de vuelta de tirabuzón completados (con el joystick GIRO).
func twist_quarters() -> int:
	return int(floor((absf(total.twist) + deg_to_rad(25.0)) / QUARTER))

## `push`: 0..1 cuánto se agrupa/empuja el jugador (botón AGRUPAR, dedo en SALTO, joystick
## derecho inclinado hacia el giro); negativo = tirar en contra: abrirse y frenar.
## Cayendo de alto el giro no se reparte hasta el suelo: acaba antes y quedan estos segundos para preparar la recepción.
var reserva := 0.0
func step(dt: float, push: float, time_left: float, assist: float, t: MoveTuning) -> void:
	_time_left = time_left
	if sin_fuerza != 0.0 and active and (dir.pitch != 0 or dir.roll != 0):
		_paso_sin_fuerza(dt, time_left)
		return
	var flip_cap := max_flips
	if ground_cap > 0:
		flip_cap = ground_cap if flip_cap <= 0 else mini(flip_cap, ground_cap)
	if skill_max_flips > 0:
		flip_cap = skill_max_flips if flip_cap <= 0 else mini(flip_cap, skill_max_flips)
	if flip_cap > 0:
		for ax in ["pitch", "roll"]:
			goal[ax] = mini(goal[ax], flip_cap)
	air_time += dt
	drive = clampf(push, -1.0, 1.0)
	var held := drive > 0.5
	tucked = held and active
	# Agrupación progresiva: el cuerpo tarda ~0,25 s en cerrarse del todo (y se abre algo más rápido)
	var tuck_target := maxf(drive, 0.0) if active else 0.0
	if active and style == "side" and not all_settled():
		# Sideflip: siempre en bola (rodillas al pecho) y girando rápido hasta casi la vertical.
		# Abierto y lento parecía una hélice tumbada en el aire.
		tuck_target = 1.0
	# Backflip / frontflip sin tirabuzón: el CUERPO se ve siempre agrupado (rodillas al pecho), se
	# pulse el botón un instante o se mantenga (solo forma; la física del giro no cambia).
	# Se abre si se tira en contra (drive < 0)
	shape_tuck = active and style in ["back", "front", "gainer"] and dir.pitch != 0 and not twist_shape() \
			and not settled.pitch and drive >= 0.0
	if active and twist_shape() and style != "side" and not all_settled():
		# (aunque se mantenga el botón de mortal: en el tirabuzón nunca va en bola)
		tucked = false
		# Mortal con tirabuzón: con 1 tirabuzón va encogido al 50 % (rodillas y cadera dobladas,
		# piernas juntas); con más de 1 se estira al 80 % (queda un 20 % de agrupado)
		var ntw := maxf(float(goal.twist) * twist_period, absf(total.twist)) / TAU + float(twist_queue.size())
		if twist_manual and twist_hold and absf(total.twist) > TAU * 1.02:
			ntw = maxf(ntw, 1.3)         # sigue girando pasada la 1.ª vuelta: busca más de 1 tirabuzón
		tuck_target = lerpf(0.5, 0.2, clampf((ntw - 1.0) / 0.25, 0.0, 1.0)) if forma == 0 else (0.85 if forma > 0 else 0.08)
	# Modo gestos: el botón de mortal agrupa de golpe (~0,12 s), como un atleta que se encoge
	var close_rate := 9.5 if layout_twist else 9.0
	tuck_amount = move_toward(tuck_amount, tuck_target, dt * (close_rate if tuck_target > tuck_amount else 6.0))
	if not active:
		return
	if drive > 0.5:
		tuck_time += dt
	if not twist_queue.is_empty() and dir.twist != 0 and settled.twist:
		_next_twist_segment()
	var raw_left := time_left
	time_left = maxf(maxf(time_left - reserva, minf(time_left, 0.6)), 0.25)
	for ax in _new_axes:
		var period := TAU
		var lo := t.flip_rate_min
		var hi := t.flip_rate_max
		if ax == "twist":
			lo = t.twist_rate_min
			hi = t.twist_rate_max
		elif ax == "spin":
			hi = 22.0                                # patadas giratorias: el giro vertical es muy rápido
		if ax == "twist" and style == "kick":
			hi = 22.0
		# Calibrado por truco (COMPLETE_AT): una vuelta visible, ni borrón ni cámara lenta.
		var frac: float = COMPLETE_AT.get(style, 0.8)
		var cal := clampf(period / (time_left * frac), lo, hi)
		var pro := t.flip_rate_pro * (1.5 if ax == "twist" else 1.0)
		base[ax] = lerpf(pro, cal, assist) * spin_bonus
		rate[ax] = dir[ax] * base[ax] * 0.7         # impulso inicial
	_new_axes.clear()
	# Más vueltas pedidas en el aire: acelera lo justo para completarlas antes de aterrizar
	for ax in _recal:
		var per := twist_period if ax == "twist" else TAU
		var left: float = goal[ax] * per - absf(total[ax])
		var need := left / maxf(time_left * 0.75, 0.05)
		var cap := (t.twist_rate_max if ax == "twist" else t.flip_rate_max) * (GESTURE_EXTRA_CAP if layout_twist and ax != "twist" else 1.6) * spin_bonus
		if ax in ["pitch", "roll"]:
			cap = minf(cap, HUMAN_FLIP_MAX * minf(spin_bonus, 1.1))
		base[ax] = clampf(maxf(base[ax], need), 0.0, cap)
		rate[ax] = dir[ax] * maxf(absf(rate[ax]), base[ax] * 0.9)
	_recal.clear()

	var open_mult := lerpf(t.open_mult_pro, 1.0, assist)
	# Modo gestos: el botón agrupa durante todo el mortal, así que agrupado gira casi a la
	# velocidad calibrada (la vuelta ocupa casi todo el vuelo y se aprecia); antes giraba un
	# 50 % más rápido, terminaba a mitad del salto y apenas se veía
	var tuck_m := GESTURE_TUCK_MULT if layout_twist else t.tuck_mult
	if drive < -0.4:
		open_mult *= 0.8                     # tirar en contra: cuerpo extendido, gira más despacio
	spotting = false
	var tw_t := _twist_time_left()
	if post_twist_flip and twist_end_at > 0.0 and dir.twist != 0 and not settled.twist and not twist_manual and goal.twist > 0:
		# El tirabuzón tiene que acabar antes de empezar la vuelta siguiente: acelera lo justo
		var pr := _flip_prog()
		var prate := absf(rate.pitch) if dir.pitch != 0 else absf(rate.roll)
		var tleft2: float = goal.twist * twist_period - absf(total.twist)
		if pr < twist_end_at and tleft2 > 0.0:
			var tt2 := maxf((twist_end_at - pr) / maxf(prate, 2.5), 0.06)
			base.twist = clampf(maxf(base.twist, tleft2 / tt2), 0.0, t.twist_rate_max * 2.2)
			rate.twist = dir.twist * maxf(absf(rate.twist), base.twist)
		elif pr >= twist_end_at and tleft2 < 0.9:
			total.twist = dir.twist * goal.twist * twist_period     # remate (ya casi completo)
			rate.twist = 0.0
			settled.twist = true
	for ax in AXES:
		var s: int = dir[ax]
		if s == 0:
			continue
		if ax == "twist" and twist_manual:
			_step_manual_twist(dt)
			continue
		if ax == "twist" and not post_twist_flip and reparte() and not settled.twist:
			# Tirabuzón pedido de una vez (cork, mortal con giro): la misma velocidad de principio a fin
			var mio: float = maxf(goal.twist * twist_period - absf(total.twist), 0.0)
			if _flip_prog() >= (_pronto() if goal.twist * twist_period > TAU * 1.5 else TB_DESDE):
				var mio_q := raw_left - TB_FIN
				mio_q = maxf(mio_q - reserva, minf(mio_q, mio / 11.0))
				var v := minf((mio + TAU * twist_queue.size()) / maxf(mio_q, dt), TB_MAX * 1.3)
				var da := minf(v * dt, mio)
				rate.twist = s * v
				total.twist += s * da
				if mio - da < 0.004:
					total.twist = s * goal.twist * twist_period
					rate.twist = 0.0
					settled.twist = true
			continue
		if ax == "twist" and style == "cork" and not settled.twist:
			# Cork: primero sube la cadera y los hombros van atrás (inversión, como un cheat gainer);
			# el tirabuzón se cierra después, rápido, y termina antes de abrirse para aterrizar.
			var pg := absf(total.pitch)
			if pg < CORK_TWIST_AT and absf(total.twist) < 0.01:
				rate.twist = 0.0
				continue
			var tleft: float = goal.twist * twist_period - absf(total.twist)
			var pleft := maxf(maxf(goal.pitch, 1) * TAU * 0.84 - pg, 0.4)
			var tt := minf(pleft / maxf(absf(rate.pitch), 2.5), time_left * 0.8)
			base.twist = clampf(tleft / maxf(tt, 0.08), base.twist, t.twist_rate_max * 1.8)
		var period := twist_period if ax == "twist" else TAU
		var window := deg_to_rad(lerpf(22.0, 70.0 if ax == "twist" else 120.0, assist) * (1.4 if drive < -0.4 else 1.0))
		if style == "side" and ax == "roll":
			window = deg_to_rad(40.0)            # sideflip: frena solo al final, ya casi de pie
		var prog: float = total[ax] * s
		# Vueltas pedidas ya completadas (o pasadas por un pelo al frenar): queda asentado ahí. Sin
		# esto, al llegar a la vuelta casi parado se pasaba una milésima y volvía a acelerar.
		var no_room := time_left < period / HUMAN_FLIP_MAX + 0.12        # ya no cabe otra vuelta
		if ax != "twist" and (drive <= 0.5 or no_room) and not settled[ax] and goal[ax] > 0 \
				and absf(prog - goal[ax] * period) < 0.03 and absf(rate[ax]) < 4.0:
			total[ax] = s * goal[ax] * period
			rate[ax] = 0.0
			settled[ax] = true
			continue
		var next_stop := (floorf(prog / period + 0.0001) + 1.0) * period
		var rem := next_stop - prog
		# Ayuda alta: al completar las vueltas pedidas el cuerpo se abre aunque sigas agrupado
		# (más vueltas se piden de forma explícita: volver a inclinar / deslizar otra vez).
		# Sin ayuda completa (pro/media) agruparse sigue girando: abrirse a tiempo es cosa tuya.
		var force_spot := held and (assist > 0.75 or auto_open) and not keep_spinning
		if keep_spinning and held and ax != "twist" and layout_twist:
			# Modo gestos, botón mantenido: tantas vueltas como quepan en lo que queda de vuelo a
			# un ritmo agrupado que se aprecia (~0,57 s por vuelta); con altura salen dobles,
			# triples... y la velocidad se reparte para que cada vuelta se vea
			var fit := int(floor((prog + maxf(time_left - 0.14, 0.0) * GESTURE_HOLD_RATE * spin_bonus) / period))
			if reparte() and tuck_time > 0.18:
				# Botón mantenido de verdad (no un toque): el mortal ocupa todo el vuelo, así que la cuenta
				# se hace con el vuelo entero
				fit = maxi(fit, int(floor((prog + maxf(raw_left - MORTAL_FIN, 0.0) * MANTENIDO * spin_bonus) / period)))
			if fit > goal[ax]:
				goal[ax] = fit
				if not _recal.has(ax):
					_recal.append(ax)
			else:
				force_spot = true                # no cabe otra: completa la que lleva y abre
		elif keep_spinning and held and ax != "twist":
			# ¿Cabe otra vuelta entera después de esta (agrupándose al máximo)? Si cabe, se pide
			# al acercarse al final de la vuelta; si no, con ayuda se abre ya para aterrizar.
			var cap := minf(t.flip_rate_max * (GESTURE_EXTRA_CAP if layout_twist else 1.6) * spin_bonus, HUMAN_FLIP_MAX * minf(spin_bonus, 1.1))
			var can_more := time_left > (rem + period) / cap + 0.16
			if can_more and next_stop >= goal[ax] * period - 0.001 and rem < deg_to_rad(40.0):
				goal[ax] += 1
				if not _recal.has(ax):
					_recal.append(ax)
			elif not can_more and (assist > 0.25 or auto_open):
				force_spot = true
		if settled[ax]:
			if held and not force_spot and ax != "twist" and not no_room:   # el tirabuzón hace solo las vueltas pedidas
				settled[ax] = false
			else:
				rate[ax] = 0.0
				continue
		if ax != "twist" and reparte() and (assist > 0.25 or auto_open):
			# El mortal ocupa todo el vuelo: llega a la vertical al tocar el suelo
			if _mortal_t0 < 0.0:
				_mortal_t0 = air_time - dt
			var falta: float = goal[ax] * TAU - prog
			var queda := maxf(raw_left - (0.0 if takeoff_detail.contains("Kong") else MORTAL_FIN), dt)      # desde el kong apura hasta el suelo
			queda = maxf(queda - reserva, minf(queda, falta / 9.0))      # de alto acaba antes, pero nunca a costa de girar como un molinillo
			var v := minf(_ritmo_mortal(falta, queda, goal[ax]), (22.0 if seguro else APURA * 1.1) if apura or seguro else HUMAN_FLIP_MAX * minf(spin_bonus, 1.1))
			spotting = falta < TAU * 0.3
			var da := minf(v * dt, falta)
			rate[ax] = s * v
			total[ax] += s * da
			if falta - da < 0.002:
				total[ax] = s * goal[ax] * TAU
				rate[ax] = 0.0
				settled[ax] = true
			continue
		var goal_ok: bool = next_stop >= goal[ax] * period - 0.001
		var spot: bool = (not held or force_spot or ax == "twist" or (style == "side" and ax == "roll")) and rem < window and goal_ok
		if spot:
			spotting = true
			# Frenado suave hasta quedar exactamente en vertical
			var mag := minf(absf(rate[ax]), rem / 0.09 + 0.8)
			var floor_mag := 1.5
			if ax in ["pitch", "roll"] and raw_left < 0.6 and dir.get("twist", 0) == 0 and style != "side":
				# Como un atleta: abierto sigue girando (más despacio) y llega a la vertical un instante antes de
				# tocar el suelo, sin quedarse "colgado" de pie bajando como en un ascensor
				mag = minf(mag, maxf(rem / maxf(raw_left - 0.09, 0.05), 1.0))
				floor_mag = 1.0
			if ax in ["pitch", "roll"] and tw_t > 0.0:
				# El tirabuzón aún no ha terminado: el mortal espera (sin pasarse del suelo)
				mag = minf(mag, maxf(rem / tw_t, rem / maxf(raw_left - 0.1, 0.05)))
				floor_mag = minf(floor_mag, 0.5)
			var adv := minf(maxf(mag, floor_mag) * dt, rem)
			total[ax] += s * adv
			rate[ax] = s * mag
			if rem - adv <= 0.0005:
				total[ax] = s * next_stop
				rate[ax] = 0.0
				settled[ax] = true
		else:
			var want: float = base[ax] * lerpf(open_mult, tuck_m, tuck_amount)
			if ax in ["pitch", "roll"]:
				want = minf(want, HUMAN_FLIP_MAX * minf(spin_bonus, 1.1))   # límite humano de giro
			if twist_mode and ax != "twist":
				# Modo tirabuzón: el mortal cede ante el tirabuzón, pero solo hasta donde aún puede
				# completar su vuelta antes de llegar al suelo (si no, el atleta caería de cabeza)
				var left_ang: float = goal[ax] * period - prog
				var need: float = left_ang / maxf(time_left - 0.12, 0.05)
				want = minf(want, maxf(want * TWIST_MODE_FLIP, need))
			if ax in ["pitch", "roll"] and tw_t > 0.0 and goal[ax] > 0:
				# Mortal y tirabuzón terminan juntos: si el tirabuzón va por detrás, el mortal gira
				# más despacio (nunca tanto como para no completarse antes de tocar el suelo)
				var fl: float = goal[ax] * period - prog
				if fl > 0.0:
					want = minf(want, maxf(fl / tw_t, fl / maxf(time_left - 0.12, 0.05)))
			var cur := move_toward(absf(rate[ax]), want, 65.0 * dt)
			rate[ax] = s * cur
			total[ax] += rate[ax] * dt
	if style == "chutada" and not twist_manual and dir.pitch != 0:
		total.twist = float(kick_side) * CHUTADA_TURN * maxf(giro_entrada, smoothstep(0.0, CHUTADA_TURN_TIME, air_time))
	_update_basis()

## Tirabuzón del joystick GIRO: mientras está inclinado ya giró en twist_input; al soltarlo
## termina suavemente en el cuarto de vuelta más cercano (puede corregir unos grados atrás).
func _step_manual_twist(_dt: float) -> void:
	pass                                         # el giro manual se integra en twist_input (cada fotograma)

## Mortal a destiempo: nunca se completa y se cae de costado. Pulsado PRONTO hay altura pero no giro (sube y apenas voltea);
## pulsado TARDE hay giro pero no altura (voltea deprisa y el suelo llega antes). Todo sale del vuelo que queda, sin tirones.
var sin_fuerza := 0.0                   # 0 = normal; ±1 = lado hacia el que se vence
const SF_VUELTA := 0.93                 # adelante / atrás: casi cierra la vuelta, pero ya vencido de lado
const SF_LATERAL := 0.79                # lateral: se queda corto y cae sobre el costado
const SF_VUELCO := 1.36
const SF_POCO := 0.1                    # pronto: lo que llega a voltear adelante / atrás
const SF_POCO_LAT := 0.225              # pronto: lateral, se queda tumbado de lado
var de_espaldas := false                # adelante contra la marcha: la inercia le frena la vuelta y cae tumbado sobre la espalda
const SF_ESPALDA := 0.79
var sin_giro := false                   # true = pronto (altura sin giro)
func _paso_sin_fuerza(dt: float, time_left: float) -> void:
	air_time += dt
	var p := clampf(air_time / maxf(air_time + time_left, 0.1), 0.0, 1.0)
	tuck_amount = move_toward(tuck_amount, (0.4 if sin_giro else 0.85) if p < (0.45 if a_manos() or de_espaldas else 0.6) else 0.0, dt * 4.0)
	var ax := "pitch" if dir.pitch != 0 else "roll"
	sf_p = p
	var manos := a_manos()
	var antes: float = total[ax]
	total[ax] = float(dir[ax]) * TAU * ((SF_POCO if sin_giro else (SF_MANOS if manos else (SF_ESPALDA if de_espaldas else SF_VUELTA))) if ax == "pitch" else (SF_POCO_LAT if sin_giro else SF_LATERAL)) * pow(p, 1.12)
	rate[ax] = (total[ax] - antes) / maxf(dt, 0.001)
	vuelco = sin_fuerza * SF_VUELCO * smoothstep(0.3, 1.0, p) if ax == "pitch" and not manos and not de_espaldas else 0.0
	_update_basis()
	basis = (Basis(Vector3.BACK, vuelco) * basis).orthonormalized()
var vuelco := 0.0
const SF_MANOS := 0.63                  # mortal atrás mal encadenado: llega aún invertido, con las palmas buscando el suelo; luego bajan las rodillas
var sf_p := 0.0                         # avance del vuelo flojo

## El mortal atrás que se queda corto no cae de costado: pasa la vertical y lo paran las manos y las rodillas.
func a_manos() -> bool:
	return sin_fuerza != 0.0 and not sin_giro and dir.pitch > 0

func _update_basis() -> void:
	var lean := 0.0
	if dir.spin != 0:
		var frac := fmod(absf(total.spin), TAU) / TAU
		lean = -1.35 * sin(PI * frac)
		if not settled.spin and absf(total.spin) > TAU - 0.05 and dir.twist != 0:
			lean = -1.35
	# Cork: eje fuera de vertical (el cuerpo se inclina hacia el giro durante la inversión)
	var tilt := 0.0
	var plano := 0.0
	if style == "cork" and dir.twist != 0:
		var fr := clampf(absf(total.pitch) / (TAU * maxf(goal.pitch, 1)), 0.0, 1.0)
		tilt = CORK_TILT * float(dir.twist) * sin(PI * fr)
	elif dir.twist != 0 and dir.pitch != 0:
		# Mortal con tirabuzón: gira un poco en diagonal y se endereza para caer
		var frt := clampf(absf(total.pitch) / (TAU * maxf(goal.pitch, 1)), 0.0, 1.0)
		if dir.pitch > 0:
			# la diagonal entra ya con la patada
			var dg := smoothstep(0.0, 0.14, frt) * (1.0 - smoothstep(0.74, 1.0, frt)) * float(dir.twist)
			tilt = BACK_TWIST_TILT * dg
			plano = -BACK_TWIST_PLANO * dg * (1.0 - smoothstep(0.4, 0.6, frt))
		else:
			tilt = TWIST_TILT * float(dir.twist) * sin(PI * frt)
	elif style == "chutada":
		# La patada y el pecho fuera inclinan el eje hacia el lado de la mirada
		var frc := clampf(absf(total.pitch) / (TAU * maxf(goal.pitch, 1)), 0.0, 1.0)
		tilt = CHUTADA_TILT * float(kick_side) * sin(PI * frc)
	basis = (Basis(Vector3.UP, total.spin) * Basis(Vector3.BACK, tilt) * Basis(Vector3.UP, plano) * Basis(Vector3.RIGHT, total.pitch + lean)
		* Basis(Vector3.UP, side_yaw) * Basis(Vector3.BACK, -total.roll) * Basis(Vector3.UP, -side_yaw) * Basis(Vector3.UP, shown_twist())).orthonormalized()

## Tirabuzón que se ve: en un mortal con tirabuzón el giro ocurre dentro del mortal (con el cuerpo
## ya invertido), nunca de pie al despegar. Empieza enseguida (al 2 % del mortal) y desde el 28 %
## va con el tirabuzón real; al final coincide con el tirabuzón real (la recepción no cambia).
func shown_twist() -> float:
	var fax := "pitch" if dir.pitch != 0 else ("roll" if dir.roll != 0 else "")
	if fax == "" or not twist_in_flip or (layout_twist and style in REPARTO) or style in ["chutada", "side"] or absf(total.twist) < 0.001:
		return total.twist
	var fp := clampf(absf(float(total[fax])) / (TAU * maxf(float(goal[fax]), 1.0)), 0.0, 1.0)
	return total.twist * smoothstep(0.02, 0.18 if style == "cork" else 0.28, fp)

## Tiempo que le falta al tirabuzón para terminar (0 si no hay tirabuzón pendiente). Sirve para
## que el mortal no acabe antes: el tirabuzón se hace DENTRO del mortal, nunca ya de pie.
func _twist_time_left() -> float:
	if dir.twist == 0 or settled.twist:
		return 0.0
	if twist_plan > 0 and twist_hold:
		return maxf(_plan_t, 0.02)               # mortal y tirabuzón acaban a la vez
	if style in ["chutada", "side", "cork", "kick"]:
		return 0.0
	var tw := absf(float(total.twist))
	var left := 0.0
	if twist_manual:
		if twist_stop_at != INF:
			left = absf(twist_stop_at - float(total.twist))
		elif twist_hold and not (layout_twist and not twist_mode):
			return 99.0                                  # GIRO mantenido: el mortal ocupa todo el vuelo
			# (zona GIRO del modo gestos: el mortal no se frena; solo espera al último medio giro)
		else:
			left = ceilf(tw / PI - 0.001) * PI - tw          # como poco, hasta el medio tirabuzón siguiente
	else:
		left = maxf(float(goal.twist) * twist_period - tw, 0.0) + TAU * twist_queue.size()
	if left < 0.02:
		return 0.0
	return left / maxf(absf(float(rate.twist)), 3.0)

## Ángulo entre el "arriba" del cuerpo y la vertical.
func upright_error() -> float:
	return (basis * Vector3.UP).angle_to(Vector3.UP)

## Giro horizontal resultante (tirabuzones/butterfly) para reorientar al aterrizar.
func landing_yaw() -> float:
	var f := basis * Vector3.FORWARD
	f.y = 0.0
	if f.length() < 0.2:
		return 0.0
	return Vector3.FORWARD.signed_angle_to(f.normalized(), Vector3.UP)

## Eje principal y su ángulo actual (para el indicador del HUD).
func primary_axis() -> String:
	if dir.pitch != 0: return "pitch"
	if dir.roll != 0: return "roll"
	if dir.spin != 0: return "spin"
	return "twist"

func counts() -> Dictionary:
	return {
		"pn": int(floor((absf(total.pitch) + deg_to_rad(50.0)) / TAU)),
		"rn": int(floor((absf(total.roll) + deg_to_rad(50.0)) / TAU)),
		"sn": int(floor((absf(total.spin) + deg_to_rad(50.0)) / TAU)),
		"th": int(floor((absf(total.twist) + deg_to_rad(40.0)) / PI)) + twist_extra_halves,
	}

## Prefijo de vueltas: 2 = Double, 3 = Triple, 4 = Quadruple, 5 = Quintuple...
static func mult(n: int) -> String:
	return ["", "", "Double", "Triple", "Quadruple", "Quintuple", "Sextuple"][clampi(n, 0, 6)]

static func trick_name(pn: int, rn: int, sn: int, th: int, back: bool, moving: bool, wall: bool,
		st := "", kind := "", detail := "") -> String:
	var cork := st in ["cork", "chutada"] and th >= 2   # cork = mortal atrás en carrera con tirabuzón completo
	var vaulted := kind == "vault"
	match st:
		"cartwheel":
			if rn >= 1: return "Cartwheel" if th == 0 else "Cartwheel Twist"
		"roundoff":
			if rn >= 1: return "Round-off"
		"bhs":
			if pn >= 1: return "Back Handspring" if th < 2 else "Back Handspring Full"
		"fhs":
			if pn >= 1: return "Front Handspring"
	if pn >= 1:
		if back:
			if th == 0:
				if st == "chutada":
					return (mult(pn) + " Chutada") if pn >= 2 else "Chutada"
				if pn == 1:
					if wall:
						if detail == "palm": return "Palm Flip"
						return "Wall Flip" if detail in ["wallclimb", ""] else "Wall Gainer"
					if detail == "plancha": return "Plancha Back"
					if detail == "plancha_over": return "Plancha Back Over"
					if vaulted:
						if detail.begins_with("Kong") or detail in ["Double Kong", "Kash Vault"]:
							return "Kong Gainer"
						if detail == "Dash Vault": return "Dash Gainer"
						return "Vault Gainer"
					if kind == "ledge": return "Ledge Backflip"
					if detail in ["crescent", "reverse_crescent"]: return "Swing Gainer"
					return "Gainer" if moving else "Backflip"
				return mult(pn) + (" Gainer" if moving else " Backflip")
			if st in ["cork", "chutada"] and th == 1:
				return "Cheat Gainer"                # chutada + medio giro
			if cork:
				if pn >= 2: return mult(pn) + " Cork"
				if th >= 8: return "Cork 1440"
				if th >= 6: return "Cork 1080"
				if th >= 4: return "Cork 720"
				return "Cork" if th <= 2 else "Cork 540"
			if wall:
				if detail == "palm":
					return "Palm Double Full" if th >= 4 else ("Palm Full" if th >= 2 else "Palm Half")
				return "Wall Full" if th >= 2 else "Wall Half"
			if pn >= 3:
				return mult(pn) + (" Full" if th >= 4 else " Full In")
			if pn >= 2:
				return "Double Full" if th >= 4 else "Full In"
			match th:
				1: return "Cheat Gainer" if moving else "Back Half"
				2: return "Piru"                 # mortal atrás con tirabuzón de 360
				3: return "Piru 540"
				4, 5: return "Piru 720"
				6, 7: return "Piru 1080"
				_: return "Piru 1440"
		if th == 0:
			if pn == 1:
				if wall: return "Wall Front"
				if vaulted:
					return "Dash Bomb" if detail == "Dash Vault" else "Kong Front"
				return "Webster" if moving else "Frontflip"
			return mult(pn) + " Front"
		if pn >= 2: return mult(pn) + " Arabian"
		match th:
			1: return "Arabian"
			2: return "Front Full"
			3: return "Rudi"
			_: return "Front Double Full"
	if rn >= 1:
		if st == "aerial" and th == 0:
			return (mult(rn) + " Aerial") if rn >= 2 else "Aerial"
		if th >= 4: return "Aerial Double Twist"
		if th >= 2: return "Sideflip Twist" if st == "side" else "Aerial Twist"
		if th == 1: return "Sideflip Half"
		if rn >= 2: return mult(rn) + " Sideflip"
		if wall: return "Wall Sideflip"
		return "Sideflip"
	if sn >= 1:
		if th >= 4: return "Butterfly Twist 720"
		if th >= 2: return "Butterfly Twist"
		return "Butterfly Kick" if sn == 1 else "Double Butterfly"
	if st == "kick":
		match th:
			0, 1: return ""
			2:
				if detail in ["scoot", "crescent", "reverse_crescent", "hook", "td_raiz"]:
					return "Cheat 360 Kick"
				return "Tornado Kick" if moving else "360 Kick"
			3: return "540 Kick"
			4: return "Cheat 720" if moving else "720 Kick"
			5: return "900 Kick"
			_: return "1080 Kick"
	return ""

## Identifica el truco realizado a partir de las rotaciones acumuladas.
func evaluate() -> Dictionary:
	var c := counts()
	var tq := -1
	if twist_manual:
		tq = twist_quarters()
		c.th = tq / 2
	var name := trick_name(c.pn, c.rn, c.sn, c.th, total.pitch > 0.0, takeoff_speed > 4.0, takeoff_kind == "wall",
		style, takeoff_kind, takeoff_detail)
	if name == "":
		return {}
	if tq > 0 and tq % 2 == 1:
		name += " Hyper" if tq == 1 else " +¼"    # cuarto de vuelta: aterriza de lado
	if twist_combined:
		name += " Combinado"                       # tirabuzón en un sentido y luego en el otro
	var difficulty: float = 1.0 + (c.pn - 1) * 1.8 + c.th * 0.6
	if c.pn == 0:
		difficulty = 0.9 + (c.rn + c.sn - 1) * 1.6 + c.th * 0.6
	if style == "kick":
		difficulty = 0.6 + (c.th - 2) * 0.55
	var ground_diff := {"cartwheel": 0.5, "roundoff": 0.7, "fhs": 0.8, "bhs": 0.9}
	if ground_diff.has(style):
		difficulty = ground_diff[style]
	if linked:
		difficulty += 0.5                    # enlace (rondada → mortal, hook → cork...)
	if takeoff_kind == "vault":
		difficulty += 0.5
	if takeoff_speed > 4.0:
		difficulty += 0.15
	if takeoff_kind == "wall":
		difficulty += 0.4
	if tq > 0 and tq % 2 == 1:
		difficulty += 0.3
	if plancha and name in ["Backflip", "Gainer", "Ledge Backflip"]:
		name = "Layout"
	return {"name": name, "difficulty": difficulty, "chain": linked, "from": takeoff_detail if linked else "", "flips": c.pn, "rolls": c.rn, "spins": c.sn,
		"twist_halves": c.th, "twist_quarters": tq if tq >= 0 else c.th * 2, "air_time": air_time}

## Nombre en directo para el HUD (lo que se está ejecutando ahora mismo).
func live_name() -> String:
	var e := evaluate()
	if not e.is_empty():
		return e.name
	match style:
		"back": return "Layout" if plancha else ("Gainer" if takeoff_speed > 4.0 else "Backflip")
		"front": return "Webster" if takeoff_speed > 4.0 else "Frontflip"
		"side": return "Sideflip"
		"aerial": return "Aerial"
		"cartwheel": return "Cartwheel"
		"roundoff": return "Round-off"
		"bhs": return "Back Handspring"
		"fhs": return "Front Handspring"
		"cork": return "Cork"
		"butterfly": return "Butterfly Kick"
		"kick": return "Tornado Kick" if takeoff_speed > 4.0 else "360 Kick"
	return ""
