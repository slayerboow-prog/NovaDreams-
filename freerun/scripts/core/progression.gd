class_name Progression
## Progresión RPG del atleta: niveles, experiencia (XP) y atributos.
##
## - Cada nivel da POINTS_PER_LEVEL puntos de atributo.
## - Subir un atributo cuesta más cuanto más alto está (cost()): especializarse sale caro y no se
##   puede maximizar todo (MAX_LEVEL no da puntos para todos los atributos al máximo).
## - Con todos los atributos a 0 el atleta se mueve exactamente igual que el original (las
##   pruebas y los recorridos siguen valiendo).
##
## Todos los números de equilibrio están aquí arriba (CONFIG / XP_*) para ajustarlos sin tocar
## el resto del juego.

const VERSION := 2

## Atributo -> [nombre, descripción, máximo]
const CONFIG := {
	"salud":          ["SALUD", "Vida máxima: aguantas más golpes y caídas", 10],
	"concentracion":  ["CONCENTRACIÓN", "Energía de Focus (tiempo lento) y precisión al girar", 10],
	"fuerza":         ["FUERZA", "Saltas más alto y más lejos, más impulso en barras y paredes", 10],
	"giro_volteta":   ["GIRO · VOLTERETA", "Mortales adelante y atrás más rápidos (dobles, triples...)", 10],
	"giro_tirabuzon": ["GIRO · TIRABUZÓN", "Tirabuzones más rápidos y combinaciones aéreas", 10],
	"equilibrio":     ["EQUILIBRIO", "Te posas mejor en vallas, barandillas y bordes estrechos", 10],
	"aterrizaje":     ["ATERRIZAJE", "Menos daño al caer y recepciones de más calidad", 10],
	"resistencia":    ["RESISTENCIA", "Sprint más largo y te recuperas antes del esfuerzo", 10],
	"tecnica":        ["TÉCNICA", "Más puntos por combo y más tiempo para enlazar movimientos", 10],
}
const STATS := ["salud", "concentracion", "fuerza", "giro_volteta", "giro_tirabuzon", "equilibrio", "aterrizaje", "resistencia", "tecnica"]

const MAX_LEVEL := 60
const POINTS_PER_LEVEL := 2
## XP para pasar del nivel l al l+1 = XP_BASE · l^XP_EXP (1→2: 300 · 5→6: ~2.240 · 20→21: ~12.000)
const XP_BASE := 300.0
const XP_EXP := 1.25
const XP_PER_COMBO_MAX := 600

# --- Fuentes de experiencia
const XP_TRICK_MAX := 12            # por movimiento (según su valor)
const XP_PERFECT := 6               # aterrizaje perfecto de un mortal
const XP_COURSE := 150              # circuito completado (el primero de cada uno, el doble)
const XP_DISCOVER := 120            # zona descubierta por primera vez
const XP_COLLECT := {"fragment": 10, "crystal": 50, "core": 150}

static func stat_name(k: String) -> String:
	return String(CONFIG[k][0])

static func stat_info(k: String) -> String:
	return String(CONFIG[k][1])

static func stat_max(k: String) -> int:
	return int(CONFIG[k][2])

## Puntos que cuesta subir un atributo de v a v+1 (1,1,1,1,2,2,2,2,3,3)
static func cost(v: int) -> int:
	return 1 + v / 4

static func xp_needed(l: int) -> int:
	return int(XP_BASE * pow(float(maxi(l, 1)), XP_EXP))

## XP que da un combo cobrado (más puntos = más XP, con tope para no subir de golpe)
static func xp_for_points(points: int) -> int:
	return clampi(int(points / 25.0), 1, XP_PER_COMBO_MAX) if points > 0 else 0

## XP de un movimiento según sus puntos base (los difíciles dan más)
static func xp_for_move(base_points: float) -> int:
	return clampi(int(round(base_points / 40.0)), 1, XP_TRICK_MAX)

static func default_progress() -> Dictionary:
	var st := {}
	for k in STATS:
		st[k] = 0
	return {"v": VERSION, "level": 1, "xp": 0, "total_xp": 0, "points": 0, "stats": st,
		"collected": {}, "discovered": {}, "courses": {}, "unlock_all": false}

## Completa un guardado antiguo o incompleto. Los de la versión 1 (5 atributos) devuelven todos
## sus puntos para repartirlos en los atributos nuevos.
static func migrate(p: Dictionary) -> Dictionary:
	var d := default_progress()
	if p.is_empty():
		return d
	var pv = p.get("v", 1)
	if not (pv is int or pv is float) or int(pv) < VERSION:
		p.stats = d.stats.duplicate()
		p.points = (maxi(int(p.level) if p.get("level") is int or p.get("level") is float else 1, 1) - 1) * POINTS_PER_LEVEL
		p.v = VERSION
	for k in d:
		if not p.has(k):
			p[k] = d[k]
		elif typeof(p[k]) != typeof(d[k]):      # dato con otra forma (archivo alterado)
			p[k] = int(p[k]) if d[k] is int and p[k] is float and is_finite(p[k]) else d[k]
	p.level = clampi(p.level, 1, MAX_LEVEL)
	for k in ["xp", "total_xp", "points"]:
		p[k] = maxi(p[k], 0)
	for k in STATS:
		var v = p.stats.get(k, 0)
		p.stats[k] = clampi(int(v), 0, stat_max(k)) if v is int or (v is float and is_finite(v)) else 0
	for k in p.stats.keys():
		if not k in STATS:
			p.stats.erase(k)
	return p

## Suma XP; devuelve cuántos niveles se han subido
static func add_xp(p: Dictionary, amount: int) -> int:
	if amount <= 0:
		return 0
	p.total_xp = int(p.get("total_xp", 0)) + amount
	if int(p.level) >= MAX_LEVEL:
		return 0
	var ups := 0
	p.xp = int(p.xp) + amount
	while int(p.level) < MAX_LEVEL and int(p.xp) >= xp_needed(int(p.level)):
		p.xp = int(p.xp) - xp_needed(int(p.level))
		p.level = int(p.level) + 1
		p.points = int(p.points) + POINTS_PER_LEVEL
		ups += 1
	if int(p.level) >= MAX_LEVEL:
		p.xp = 0
	return ups

static func can_raise(p: Dictionary, stat: String) -> bool:
	if not p.stats.has(stat):
		return false
	var v := int(p.stats[stat])
	return v < stat_max(stat) and int(p.points) >= cost(v)

## Sube un atributo pagando su coste; false si no hay puntos o ya está al máximo
static func spend(p: Dictionary, stat: String) -> bool:
	if not can_raise(p, stat):
		return false
	var v := int(p.stats[stat])
	p.points = int(p.points) - cost(v)
	p.stats[stat] = v + 1
	return true

## Devuelve todos los puntos gastados (para repartirlos de nuevo)
static func reset_stats(p: Dictionary) -> void:
	var back := 0
	for k in STATS:
		for v in int(p.stats.get(k, 0)):
			back += cost(v)
		p.stats[k] = 0
	p.points = int(p.points) + back

static func _s(p: Dictionary, k: String) -> float:
	return float(clampi(int(p.get("stats", {}).get(k, 0)), 0, stat_max(k)))

## Valores derivados que no son de MoveTuning (los usa RpgSystem)
static func max_health(p: Dictionary) -> float:
	return 100.0 + 12.0 * _s(p, "salud")

static func max_focus(p: Dictionary) -> float:
	return 100.0 + 10.0 * _s(p, "concentracion")

static func focus_regen(p: Dictionary) -> float:
	return 6.0 * (1.0 + 0.08 * _s(p, "concentracion"))        # por segundo

static func max_stamina(p: Dictionary) -> float:
	return 100.0 * (1.0 + 0.1 * _s(p, "resistencia"))

static func stamina_regen(p: Dictionary) -> float:
	return 22.0 * (1.0 + 0.06 * _s(p, "resistencia"))

## REQUISITOS DE LOS CIRCUITOS POR DIFICULTAD (Fácil, Normal, Difícil, Experto): el nivel del
## atleta y sus estadísticas. Con el atleta inicial se termina tranquilo un circuito Fácil; para los
## demás hay que subir de nivel y repartir los puntos en lo que piden sus secciones:
##   resistencia (circuitos más largos sin agotarse) · fuerza (azoteas, trepadas, kong up) ·
##   equilibrio (precisiones, barandillas) · aterrizaje (caídas desde torres y azoteas) ·
##   giro de volteta (dobles) · giro de tirabuzón (full, cork) · salud (aguantar los golpes).
## Puntos necesarios: Normal 5 (nivel 4 da 6) · Difícil 13 (nivel 8 da 14) · Experto 26 (nivel 14 da 26).
const COURSE_REQ := [
	{},
	{"nivel": 4, "resistencia": 2, "fuerza": 1, "equilibrio": 1, "aterrizaje": 1},
	{"nivel": 8, "resistencia": 4, "fuerza": 2, "equilibrio": 2, "aterrizaje": 2, "giro_volteta": 2, "salud": 1},
	{"nivel": 14, "resistencia": 6, "fuerza": 3, "equilibrio": 3, "aterrizaje": 3, "giro_volteta": 4, "giro_tirabuzon": 3, "salud": 2},
]

## Puntos de atributo que cuesta cumplir los requisitos de una dificultad (comprobación de diseño)
static func course_points(diff: int) -> int:
	var n := 0
	var req: Dictionary = COURSE_REQ[clampi(diff, 0, COURSE_REQ.size() - 1)]
	for k in req:
		if k != "nivel":
			for v in int(req[k]):
				n += cost(v)
	return n

## Lo que le falta al atleta para una dificultad: ["Nivel 3", "Resistencia 2 (tienes 0)", ...]
static func course_missing(p: Dictionary, diff: int) -> Array:
	var out := []
	var req: Dictionary = COURSE_REQ[clampi(diff, 0, COURSE_REQ.size() - 1)]
	for k in req:
		var have := int(p.get("level", 1)) if k == "nivel" else int(p.get("stats", {}).get(k, 0))
		if have < int(req[k]):
			out.append("%s %d (tienes %d)" % ["Nivel" if k == "nivel" else stat_name(k).capitalize(), int(req[k]), have])
	return out

## Resistencia (máximo y recuperación) del atleta mínimo de una dificultad: el generador la usa
## para que el circuito se pueda terminar sin agotarse con lo que pide esa dificultad.
static func course_stamina(diff: int) -> Vector2:
	var req: Dictionary = COURSE_REQ[clampi(diff, 0, COURSE_REQ.size() - 1)]
	var pp := {"stats": {"resistencia": int(req.get("resistencia", 0))}}
	return Vector2(max_stamina(pp), stamina_regen(pp))

static func damage_mult(p: Dictionary) -> float:
	return 1.0 - 0.05 * _s(p, "aterrizaje")                   # hasta −50 % de daño

static func combo_mult(p: Dictionary) -> float:
	return 1.0 + 0.025 * _s(p, "tecnica")                     # hasta +25 % de puntos por combo

static func combo_grace_mult(p: Dictionary) -> float:
	return 1.0 + 0.04 * _s(p, "tecnica")                      # hasta +40 % de tiempo para enlazar

static func balance(p: Dictionary) -> float:
	return _s(p, "equilibrio") / 10.0                         # 0..1

## MoveTuning con los atributos aplicados (parte de los valores base, nunca acumula).
## `injury` (0..1) es la lesión temporal: resta capacidades mientras dura.
static func tuned(p: Dictionary, injury := 0.0) -> MoveTuning:
	var t := MoveTuning.new()
	var f := _s(p, "fuerza")
	var gv := _s(p, "giro_volteta")
	var gt := _s(p, "giro_tirabuzon")
	var c := _s(p, "concentracion")
	var at := _s(p, "aterrizaje")
	var eq := _s(p, "equilibrio")
	# GIRO VOLTERETA: hasta +35 % de velocidad de mortal (el tope humano del sistema sigue igual)
	var gm := 1.0 + 0.035 * gv
	t.flip_rate_min *= gm
	t.flip_rate_max *= gm
	t.flip_rate_pro *= gm
	# GIRO TIRABUZÓN: hasta +35 % de velocidad de tirabuzón
	var tm := 1.0 + 0.035 * gt
	t.twist_rate_min *= tm
	t.twist_rate_max *= tm
	t.twist_stick_rate *= tm
	# FUERZA: hasta +12 % de impulso (≈ +25 % de altura) y +40 % del impulso de carrera (más lejos)
	t.jump_velocity *= 1.0 + 0.012 * f
	t.jump_speed_bonus *= 1.0 + 0.04 * f
	t.max_jump_height += 0.03 * f
	t.walljump_up *= 1.0 + 0.015 * f
	t.tictac_up *= 1.0 + 0.015 * f
	t.wallrun_up_boost *= 1.0 + 0.015 * f
	t.climb_up_time *= 1.0 - 0.02 * f
	t.mantle_time *= 1.0 - 0.02 * f
	t.bar_pump_mult = 1.0 + 0.06 * f
	# CONCENTRACIÓN: algo más de precisión al girar (margen de recepción +2 %/punto)
	t.perfect_angle *= 1.0 + 0.02 * c
	t.clean_angle *= 1.0 + 0.02 * c
	# ATERRIZAJE: recepciones de más calidad, aguanta golpes más fuertes, rueda con más margen
	t.perfect_angle *= 1.0 + 0.03 * at
	t.clean_angle *= 1.0 + 0.03 * at
	t.sloppy_angle = minf(t.sloppy_angle * (1.0 + 0.02 * at), 80.0)
	t.hard_impact *= 1.0 + 0.03 * at
	t.crash_impact *= 1.0 + 0.03 * at
	t.roll_window *= 1.0 + 0.04 * at
	t.stun_time *= 1.0 - 0.04 * at
	t.crash_time *= 1.0 - 0.03 * at
	# EQUILIBRIO: más margen para posarse en vallas y bordes (lo usa el controlador)
	t.balance_skill = eq / 10.0
	# LESIÓN: mientras dura, corre, salta y gira menos
	if injury > 0.0:
		var k := clampf(injury, 0.0, 1.0)
		t.run_speed *= 1.0 - 0.12 * k
		t.sprint_speed *= 1.0 - 0.18 * k
		t.jump_velocity *= 1.0 - 0.08 * k
		t.flip_rate_max *= 1.0 - 0.1 * k
		t.flip_rate_pro *= 1.0 - 0.1 * k
	return t
