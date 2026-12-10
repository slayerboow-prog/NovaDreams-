class_name Progression
## Niveles y atributos del atleta. Los combos dan experiencia (XP); cada nivel da 1 punto de
## atributo que se gasta en el menú ATLETA. Con todos los atributos a 0 el atleta se mueve
## exactamente igual que antes (las pruebas y los recorridos siguen valiendo).
##
## Atributos (0..MAX_STAT) y lo que cambian en MoveTuning:
##   GIRO           velocidad de rotación de mortales y tirabuzones
##   FUERZA         altura de salto, saltos de pared, impulso en la barra y subidas más rápidas
##   AGILIDAD       velocidad de carrera/sprint, aceleración, giro en carrera y control en el aire
##   CONCENTRACIÓN  margen de recepción (perfecta/limpia) y ventana para rodar
##   SALUD          aguanta caídas más altas y se recupera antes de los golpes

const STATS := ["giro", "fuerza", "agilidad", "concentracion", "salud"]
const NAMES := {
	"giro": "GIRO", "fuerza": "FUERZA", "agilidad": "AGILIDAD",
	"concentracion": "CONCENTRACIÓN", "salud": "SALUD",
}
const INFO := {
	"giro": "Mortales y tirabuzones giran más rápido",
	"fuerza": "Saltas más alto, más impulso en barras y subes antes",
	"agilidad": "Corres más rápido, aceleras antes y controlas mejor el aire",
	"concentracion": "Más margen para recepciones perfectas y para rodar",
	"salud": "Aguantas caídas más altas y te recuperas antes",
}
const MAX_STAT := 10
const MAX_LEVEL := 50
const XP_PER_COMBO_MAX := 600

## XP necesaria para pasar del nivel l al l+1
static func xp_needed(l: int) -> int:
	return 300 + 150 * (l - 1)

## XP que da un combo cobrado (más puntos = más XP, con tope para que no se suba de golpe)
static func xp_for_points(points: int) -> int:
	return clampi(int(points / 25.0), 1, XP_PER_COMBO_MAX) if points > 0 else 0

static func default_progress() -> Dictionary:
	var st := {}
	for k in STATS:
		st[k] = 0
	return {"level": 1, "xp": 0, "points": 0, "stats": st}

## Suma XP; devuelve cuántos niveles se han subido
static func add_xp(p: Dictionary, amount: int) -> int:
	var ups := 0
	if int(p.level) >= MAX_LEVEL:
		return 0
	p.xp = int(p.xp) + maxi(amount, 0)
	while int(p.level) < MAX_LEVEL and int(p.xp) >= xp_needed(int(p.level)):
		p.xp = int(p.xp) - xp_needed(int(p.level))
		p.level = int(p.level) + 1
		p.points = int(p.points) + 1
		ups += 1
	if int(p.level) >= MAX_LEVEL:
		p.xp = 0
	return ups

## Gasta un punto en un atributo; false si no hay puntos o ya está al máximo
static func spend(p: Dictionary, stat: String) -> bool:
	if int(p.points) <= 0 or not p.stats.has(stat) or int(p.stats[stat]) >= MAX_STAT:
		return false
	p.stats[stat] = int(p.stats[stat]) + 1
	p.points = int(p.points) - 1
	return true

## Devuelve todos los puntos gastados (para repartirlos de nuevo)
static func reset_stats(p: Dictionary) -> void:
	var back := 0
	for k in STATS:
		back += int(p.stats.get(k, 0))
		p.stats[k] = 0
	p.points = int(p.points) + back

## MoveTuning con los atributos aplicados (parte de los valores base, nunca acumula)
static func tuned(p: Dictionary) -> MoveTuning:
	var t := MoveTuning.new()
	var st: Dictionary = p.get("stats", {})
	var g := float(clampi(int(st.get("giro", 0)), 0, MAX_STAT))
	var f := float(clampi(int(st.get("fuerza", 0)), 0, MAX_STAT))
	var a := float(clampi(int(st.get("agilidad", 0)), 0, MAX_STAT))
	var c := float(clampi(int(st.get("concentracion", 0)), 0, MAX_STAT))
	var h := float(clampi(int(st.get("salud", 0)), 0, MAX_STAT))
	# GIRO: hasta +35 % de velocidad de rotación (el tope humano del sistema de trucos sigue igual)
	var gm := 1.0 + 0.035 * g
	t.flip_rate_min *= gm
	t.flip_rate_max *= gm
	t.flip_rate_pro *= gm
	t.twist_rate_min *= gm
	t.twist_rate_max *= gm
	t.twist_stick_rate *= gm
	# FUERZA: hasta +12 % de impulso de salto (~+25 % de altura), saltos de pared y barra, subidas
	t.jump_velocity *= 1.0 + 0.012 * f
	t.max_jump_height += 0.03 * f
	t.walljump_up *= 1.0 + 0.015 * f
	t.tictac_up *= 1.0 + 0.015 * f
	t.wallrun_up_boost *= 1.0 + 0.015 * f
	t.climb_up_time *= 1.0 - 0.03 * f
	t.mantle_time *= 1.0 - 0.03 * f
	t.bar_pump_mult = 1.0 + 0.06 * f
	# AGILIDAD: hasta +15 % de velocidad punta y +30 % de aceleración
	t.run_speed *= 1.0 + 0.015 * a
	t.sprint_speed *= 1.0 + 0.015 * a
	t.accel *= 1.0 + 0.03 * a
	t.accel_start *= 1.0 + 0.03 * a
	t.turn_rate_fast *= 1.0 + 0.03 * a
	t.air_accel *= 1.0 + 0.05 * a
	# CONCENTRACIÓN: hasta +50 % de margen de ángulo en la recepción y +40 % de ventana para rodar
	t.perfect_angle *= 1.0 + 0.05 * c
	t.clean_angle *= 1.0 + 0.05 * c
	t.sloppy_angle = minf(t.sloppy_angle * (1.0 + 0.03 * c), 80.0)
	t.roll_window *= 1.0 + 0.04 * c
	# SALUD: aguanta caídas un 40 % más fuertes y se recupera un 40 % antes
	t.hard_impact *= 1.0 + 0.04 * h
	t.crash_impact *= 1.0 + 0.04 * h
	t.crash_time *= 1.0 - 0.04 * h
	t.stun_time *= 1.0 - 0.04 * h
	return t
