class_name ParkourPhysics
extends RefCounted
## VALIDADOR FÍSICO del generador de circuitos. Cada maniobra se comprueba con los valores REALES
## del personaje (MoveTuning, TrickSystem, ChainSystem, PlayerController): nunca se cambian las
## físicas para que un circuito pase, se cambia el circuito.
##
## Distingue, como pide el diseño:
##   1. geometría   (cabe el cuerpo, hay sitio para despegar y para recibir)
##   2. física      (velocidad, altura, tiempo de vuelo, impacto)
##   3. ejecución   (la técnica existe y el controlador la permite)
##   4. recepción   (superficie y anchura donde cae)
##   5. enlace      (velocidad de salida suficiente para lo siguiente)
## Cada comprobación devuelve {ok, check, value, limit, note} y se guarda en el informe del circuito.
##
## Valores medidos con el personaje real en los 23 recorridos manuales (CourseLane): las
## distancias de despegue y las tolerancias salen de ahí, no de una distancia máxima única.

const A_RUN := 4.0              # aceleración media efectiva al coger carrerilla (m/s²) — conservadora
const LEAP_VY := 3.7            # subida de un salto largo en carrera (≈ 0,7 m de altura)
const LEAP_VH := 6.0            # velocidad horizontal máxima de un salto en carrera
const FLIP_VY := 4.5            # subida de un mortal (despegue de mortal, sin rebote)
const FLIP_VH := 4.0            # avance de un mortal desde un borde en carrera
const SAFETY := 0.72            # fracción del máximo físico que se usa (margen de seguridad)
const MAX_FLIPS_GROUND := 2     # regla del juego: como mucho 2 mortales de suelo a suelo
const PRECISION_MIN := 1.5      # el apuntado de precisión busca borde entre 1,5 y 3,75 m
const PRECISION_MAX := 3.0      # máximo validado en llano con el bot
const CLIMB_MAX := 2.8          # trepada desde el suelo validada (colgarse llega a 2,12 m + impulso)
const CLIMB_MIN := 1.6          # por debajo es una subida (step up / kong up), no una trepada
const STAIR_SLOPE := 0.55       # escaleras: subida / recorrido como mucho

static var _t: MoveTuning

static func tuning() -> MoveTuning:
	if _t == null:
		_t = MoveTuning.new()
	return _t

static func r(ok: bool, check: String, value: float, limit: float, note := "") -> Dictionary:
	return {"ok": ok, "check": check, "value": snappedf(value, 0.01), "limit": snappedf(limit, 0.01), "note": note}

# ------------------------------------------------------------------ carrera

## Metros de carrera para pasar de v0 a v1 (m/s).
static func runup(v0: float, v1: float) -> float:
	if v1 <= v0:
		return 0.0
	return (v1 * v1 - v0 * v0) / (2.0 * A_RUN)

## Velocidad tras correr d metros partiendo de v0 (limitada al sprint).
static func speed_after(v0: float, d: float) -> float:
	return minf(sqrt(v0 * v0 + 2.0 * A_RUN * maxf(d, 0.0)), tuning().sprint_speed)

## Tiempo en recorrer d metros partiendo de v0, acelerando hasta el sprint.
static func run_time(v0: float, d: float) -> float:
	if d <= 0.0:
		return 0.0
	var vmax := tuning().sprint_speed
	var v0c := maxf(v0, 1.0)
	var d_acc := runup(v0c, vmax)
	if d <= d_acc:
		var v1 := sqrt(v0c * v0c + 2.0 * A_RUN * d)
		return (v1 - v0c) / A_RUN
	return (vmax - v0c) / A_RUN + (d - d_acc) / vmax

# ------------------------------------------------------------------ vuelo

## Tiempo de vuelo con subida vy y caída neta dh (positiva = aterriza más abajo).
static func flight_time(vy: float, dh: float) -> float:
	var g := tuning().gravity
	var disc := vy * vy + 2.0 * g * dh
	if disc < 0.0:
		return -1.0                        # no llega a esa altura
	return (vy + sqrt(disc)) / g

## Salto largo en carrera entre dos bordes (azoteas): hueco máximo para una caída dh.
static func leap_max(dh: float) -> float:
	var tf := flight_time(LEAP_VY, dh)
	return LEAP_VH * tf if tf > 0.0 else 0.0

static func check_leap(gap: float, dh: float, entry_speed: float) -> Array:
	var mx := leap_max(dh) * SAFETY
	return [r(entry_speed >= 5.0, "leap.speed", entry_speed, 5.0, "salto entre bordes en carrera"),
		r(gap <= mx, "leap.gap", gap, mx, "hueco ≤ %.0f %% del máximo físico" % (SAFETY * 100.0)),
		r(dh > -0.3, "leap.rise", -dh, 0.3, "no se sube saltando a otra azotea")]

## Salto de precisión (con su apuntado): hueco y diferencia de altura.
static func check_precision(gap: float, rise: float) -> Array:
	var mx := PRECISION_MAX - 0.8 * maxf(rise, 0.0)
	return [r(gap >= PRECISION_MIN, "precision.min", gap, PRECISION_MIN, "el apuntado busca bordes desde 1,5 m"),
		r(gap <= mx, "precision.max", gap, mx, "hueco de precisión validado"),
		r(rise <= 0.6, "precision.rise", rise, 0.6, "subida máxima en precisión")]

## Recepción desde una altura: impacto (sin rodar / con rodada) frente a los umbrales del juego.
static func check_drop(h: float, can_roll: bool) -> Array:
	var t := tuning()
	var v := sqrt(2.0 * t.gravity * maxf(h, 0.0))
	var lim := t.hard_impact * 0.95 if not can_roll else t.crash_impact * 0.85
	return [r(v <= lim, "drop.impact", v, lim, "rodada" if can_roll else "recepción sin rodar")]

static func drop_needs_roll(h: float) -> bool:
	var t := tuning()
	return sqrt(2.0 * t.gravity * maxf(h, 0.0)) > t.hard_impact * 0.95

# ------------------------------------------------------------------ obstáculos

static func check_vault(h: float, entry_speed: float) -> Array:
	var t := tuning()
	return [r(h >= t.vault_min_height and h <= t.vault_max_height, "vault.height", h, t.vault_max_height, "altura de vault"),
		r(entry_speed >= t.vault_min_speed, "vault.speed", entry_speed, t.vault_min_speed, "velocidad mínima de vault")]

static func check_step_up(rise: float) -> Array:
	return [r(rise <= tuning().vault_max_height, "stepup.rise", rise, tuning().vault_max_height, "subida a una plataforma")]

static func check_climb(rise: float) -> Array:
	return [r(rise >= CLIMB_MIN and rise <= CLIMB_MAX, "climb.rise", rise, CLIMB_MAX, "trepada (colgarse + subida)")]

static func check_wallrun(entry_speed: float, len_m: float) -> Array:
	var t := tuning()
	var reach := t.wallrun_max_time * entry_speed + 2.0
	return [r(entry_speed >= t.wallrun_min_speed, "wallrun.speed", entry_speed, t.wallrun_min_speed, "velocidad para correr por la pared"),
		r(len_m >= 6.0 and len_m <= reach + 6.0, "wallrun.len", len_m, reach + 6.0, "pared lo bastante larga (y no un pasillo)")]

static func check_stairs(rise: float, run_len: float) -> Array:
	return [r(rise / maxf(run_len, 0.01) <= STAIR_SLOPE, "stairs.slope", rise / maxf(run_len, 0.01), STAIR_SLOPE, "pendiente de escalera")]

# ------------------------------------------------------------------ acrobacias

## Mortales desde una altura h: tiempo de vuelo frente al giro necesario (vueltas y tirabuzones) con
## la velocidad de giro humana del juego, la regla de 2 mortales y la recepción (impacto y alcance).
static func check_flip(h: float, flips: int, twists: float, landing_from: float, landing_len: float, soft: bool) -> Array:
	var t := tuning()
	var tf := flight_time(FLIP_VY, h)
	var rate := minf(t.flip_rate_max * 1.5, TrickSystem.HUMAN_FLIP_MAX) * 0.8
	var need := float(flips) * TAU / rate + twists * TAU / (t.twist_rate_max * 0.85) * 0.5 + 0.25
	var out := [r(tf >= need, "flip.airtime", tf, need, "%d mortal(es) y %.1f tirabuzón(es)" % [flips, twists])]
	if h < 0.3:
		out.append(r(flips <= MAX_FLIPS_GROUND, "flip.ground_rule", flips, MAX_FLIPS_GROUND, "máximo 2 mortales de suelo a suelo"))
	var vimp := sqrt(FLIP_VY * FLIP_VY + 2.0 * t.gravity * h)
	var lim := t.crash_impact * 0.9 if soft else t.hard_impact
	out.append(r(vimp <= lim, "flip.impact", vimp, lim, "recepción " + ("blanda" if soft else "en colchoneta/suelo")))
	var reach := FLIP_VH * tf
	out.append(r(landing_from <= reach * 0.7 and landing_from + landing_len >= reach * 1.3 + 1.0, "flip.landing", reach, landing_from + landing_len,
		"la zona de recepción cubre el avance del mortal"))
	return out

## Combinación de tricking de suelo: cada técnica debe estar habilitada en el controlador y cada
## enlace debe ser coherente según ChainSystem.
static func check_chain(ids: Array) -> Array:
	var out := []
	for k in ids.size():
		var id := String(ids[k])
		var skill := not id.begins_with("flip_")
		if skill:
			out.append(r(not (id in PlayerController.DISABLED_SKILLS) and not SkillLibrary.get_def(id).is_empty(), "chain.enabled", 1.0, 1.0, id))
		if k > 0:
			out.append(r(ChainSystem.allowed(String(ids[k - 1]), id), "chain.link", 1.0, 1.0, "%s → %s" % [ids[k - 1], id]))
	return out

## Habilidades de suelo que el controlador permite ejecutar ahora (no basta con estar definidas).
static func enabled_skills() -> Array:
	var out := []
	for id in ["roundoff", "bhs", "cartwheel", "macaco", "td_raiz", "scoot", "kipup", "handstand"]:
		if not (id in PlayerController.DISABLED_SKILLS) and not SkillLibrary.get_def(id).is_empty():
			out.append(id)
	return out

static func all_ok(checks: Array) -> bool:
	for c in checks:
		if not c.ok:
			return false
	return true

static func failed(checks: Array) -> Array:
	return checks.filter(func(c): return not c.ok)
