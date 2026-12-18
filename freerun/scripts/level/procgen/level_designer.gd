class_name LevelDesigner
extends RefCounted
## DISEÑADOR DE NIVELES (AI LEVEL DESIGNER). Sustituye la elección al azar de secciones por un
## diseño razonado, con cuatro "agentes" que son algoritmos reales (deterministas por semilla):
##
##  1. SequenceDesigner · plan(): búsqueda en haz (beam search) sobre secuencias de secciones. En
##     cada paso expande todas las secciones permitidas (entorno, dificultad, reglas de encadenado)
##     y puntúa la secuencia parcial con el crítico; conserva las mejores BEAM y sigue. Una pizca
##     de ruido sembrado desempata para que cada semilla dé un circuito distinto.
##  2. PhysicsCheck · el generador valida cada maniobra con ParkourPhysics (no cambia).
##  3. Critic · score(): puntúa una secuencia por ritmo (curva de intensidad objetivo de la
##     modalidad), variedad, continuidad de velocidad (carrerilla desperdiciada), descanso tras lo
##     intenso, verticalidad y cobertura de familias de movimiento. final_score() añade las
##     métricas medidas del circuito construido (huecos, % activo). El generador rechaza y rediseña
##     los circuitos que no llegan al mínimo de su modalidad.
##  4. SpaceAnalyst · analyze(): mide cada tramo de carrera del circuito construido y lo clasifica
##     (aproximación necesaria, recuperación, aprovechable) y calcula la ocupación lateral del carril
##     por tramos de 10 m. compose_spots() decide qué hacer con lo aprovechable según la modalidad:
##     en carrera y duelo se acorta (no se rellena); en historia, freestyle y agua se coloca un
##     elemento opcional con función (bloque de truco con recepción, murete de vault) al lado del
##     carril, validado con ParkourPhysics.
##
## Cada sección del plan lleva su justificación calculada (función, movimiento, velocidad de
## llegada frente a la que pide, espacio que ocupa, por qué va ahí y qué viene después).

const BEAM := 6
const NOISE := 0.22

## Modalidades. curve: forma de la intensidad objetivo a lo largo del circuito; vertical: fracción
## de secciones con cambio de nivel deseada; rest_m: metros de recuperación tras algo intenso;
## favor: multiplicador de peso por familia; spots: qué hacer con el espacio aprovechable;
## min_score: calidad mínima para aceptar el circuito sin rediseñar.
const PROFILES := {
	"historia": {"name": "Historia", "curve": "ramp", "vertical": 0.35, "rest_m": 3.0, "spots": "vault",
		"favor": {}, "w": {"rhythm": 1.2, "variety": 1.2, "flow": 0.8, "rest": 1.2, "vertical": 0.6, "coverage": 1.2}, "min_score": 0.9},
	"carrera": {"name": "Carrera", "curve": "flow", "vertical": 0.25, "rest_m": 1.5, "spots": "shrink",
		"favor": {"vault": 1.4, "rail": 1.4, "kong": 1.4, "precision": 1.2, "climb": 0.6, "bar": 0.7, "tricks": 0.4, "chain": 0.3},
		"w": {"rhythm": 0.8, "variety": 0.9, "flow": 1.6, "rest": 0.6, "vertical": 0.5, "coverage": 0.7}, "min_score": 0.9},
	"duelo": {"name": "Uno contra uno", "curve": "flow", "vertical": 0.3, "rest_m": 1.2, "spots": "shrink",
		"favor": {"vault": 1.3, "kong": 1.4, "precision": 1.3, "rooftop": 1.2, "tricks": 0.4, "chain": 0.3},
		"w": {"rhythm": 0.9, "variety": 1.0, "flow": 1.5, "rest": 0.6, "vertical": 0.7, "coverage": 0.8}, "min_score": 0.9},
	"freestyle": {"name": "Freestyle", "curve": "waves", "vertical": 0.45, "rest_m": 3.5, "spots": "trick",
		"favor": {"flip": 1.6, "tricks": 1.5, "chain": 1.5, "wall_trick": 1.5, "kong": 1.1},
		"w": {"rhythm": 1.0, "variety": 1.3, "flow": 0.6, "rest": 1.0, "vertical": 0.8, "coverage": 1.3}, "min_score": 0.9},
	"agua": {"name": "Saltos al agua", "curve": "ramp", "vertical": 0.5, "rest_m": 3.0, "spots": "trick",
		"favor": {"flip": 1.6, "rooftop": 1.2, "climb": 1.2, "tricks": 1.2},
		"w": {"rhythm": 1.1, "variety": 1.0, "flow": 0.7, "rest": 1.0, "vertical": 1.2, "coverage": 0.9}, "min_score": 0.9},
}

## Secciones con cambio de nivel (subir, bajar, saltar entre alturas, pared).
const VERTICAL := ["prec", "climb", "kongup", "bar", "wallrun", "rooftop", "f_front", "f_back", "f_side", "f_full",
	"f_ffull", "f_double", "wall_trick", "sea"]

## Función jugable de cada sección (lo que aporta) y movimiento principal que propone.
const PURPOSE := {
	"step": ["romper el ritmo de carrera sin frenar", "Step Vault"],
	"speed": ["vault a velocidad sobre muro bajo", "Speed Vault / Kash"],
	"lazy": ["barandilla en diagonal: vault de lado sin perder línea", "Lazy Vault"],
	"thief": ["barandilla recta para pasar a velocidad", "Thief / Speed Vault"],
	"kong": ["caja para el kong: convierte velocidad en vuelo", "Kong Vault"],
	"kash": ["caja larga: kong que encadena con un vault", "Kash Vault"],
	"dkong": ["caja muy larga: dos apoyos de manos", "Double Kong"],
	"prec": ["subida, precisión entre bloques y bajada: control y recepción", "Step up + Precision"],
	"climb": ["muro alto: cambia de ritmo y sube de nivel", "Climb up"],
	"kongup": ["bloque alto: kong que termina encima", "Kong Up"],
	"bar": ["barra: balanceo que impulsa hacia delante", "Swing / Lache"],
	"wallrun": ["tarima y pared larga: carrera por la pared", "Wall Run"],
	"rooftop": ["escalera, azotea y salto entre edificios", "Gap jump"],
	"f_front": ["plataforma de 1 m con colchoneta: primer mortal", "Frontflip / Webster"],
	"f_back": ["plataforma de 1 m: mortal atrás", "Backflip / Gainer"],
	"f_side": ["bloque bajo: mortal lateral", "Sideflip"],
	"f_full": ["plataforma alta: mortal con tirabuzón", "Full / Piru"],
	"f_ffull": ["plataforma alta: mortal adelante con tirabuzón", "Front Full / Rudi"],
	"f_double": ["torre de 4 m: doble mortal (momento cumbre)", "Double"],
	"tricks": ["pista en llano para trucos encadenados", "Aerial / Webster / Cork"],
	"wall_trick": ["pared para palm flip o wall flip", "Palm / Wall Flip"],
	"chain": ["pista de tricking: combinación de suelo", "Rondada + flic-flac + mortal"],
	"sea": ["muelle y salto final al mar", "Salto / mortal al agua"],
}

## Modalidad por defecto según el entorno (si no la indica quien pide el circuito).
static func mode_for(env_id: String, o: Dictionary) -> String:
	var m := String(o.get("mode", ""))
	if PROFILES.has(m):
		return m
	if env_id in ProceduralCourseGenerator.SEA_ENVS:
		return "agua"
	if env_id in ["gym", "arena"]:
		return "freestyle"
	return "carrera"

# ------------------------------------------------------------------ intensidad

## Intensidad 0..1 de una sección, a partir de sus datos: velocidad que pide, número de
## interacciones, dificultad mínima y riesgo (mortales, pared, barra, combinaciones).
static func intensity(id: String) -> float:
	var m: Dictionary = ProceduralCourseGenerator.MODULES[id]
	var risk := 0.2 if String(m.group) in ["flip", "wallrun", "bar", "chain", "wall_trick", "sea"] else 0.0
	if id in ["f_full", "f_ffull"]:
		risk += 0.1
	if id == "f_double":
		risk += 0.25
	return clampf(0.15 + float(m.need) / 20.0 + (m.acts as Array).size() * 0.08 + int(m.diff) * 0.12 + risk, 0.0, 1.0)

## Intensidad objetivo de la posición k de n según la curva de la modalidad.
static func target(curve: String, k: int, n: int) -> float:
	var t := float(k) / maxf(n - 1, 1)
	match curve:
		"ramp":
			# aprendizaje: suave al principio, sube, pequeño respiro y cumbre al final
			return clampf(0.3 + 0.55 * t - 0.12 * float(absf(t - 0.7) < 0.12), 0.2, 0.9)
		"waves":
			# freestyle: alterna momentos fuertes y respiros
			return 0.55 + 0.25 * (1.0 if k % 2 == 1 else -1.0) + 0.1 * t
		_:
			# carrera: ritmo alto y sostenido con olas pequeñas
			return 0.55 + 0.08 * sin(float(k) * 1.7)

# ------------------------------------------------------------------ crítico

## Puntúa una secuencia (aunque esté incompleta) con la modalidad. Devuelve {score, parts, issues}.
static func score(ids: Array, n_total: int, prof: Dictionary) -> Dictionary:
	var n := ids.size()
	if n == 0:
		return {"score": 0.0, "parts": {}, "issues": []}
	var mods: Dictionary = ProceduralCourseGenerator.MODULES
	var issues: Array = []
	# Ritmo: distancia a la curva objetivo
	var dev := 0.0
	for k in n:
		dev += absf(intensity(ids[k]) - target(prof.curve, k, n_total))
	var rhythm := 1.0 - dev / n
	# Variedad: familias distintas y sin la misma familia a menos de 2 secciones
	var groups := ids.map(func(i): return String(mods[i].group))
	var distinct := {}
	var near_rep := 0
	for k in n:
		distinct[groups[k]] = true
		if k >= 1 and groups[k] == groups[k - 1]:
			near_rep += 2
			issues.append("misma familia seguida: %s" % groups[k])
		elif k >= 2 and groups[k] == groups[k - 2]:
			near_rep += 1
	var variety := clampf(float(distinct.size()) / minf(n, 7.0) - 0.12 * near_rep, 0.0, 1.0)
	# Continuidad de velocidad: carrerilla que haría falta más allá de la aproximación de la técnica
	var waste := 0.0
	for k in range(1, n):
		var a: Dictionary = mods[ids[k - 1]]
		var b: Dictionary = mods[ids[k]]
		var w := maxf(ParkourPhysics.runup(float(a.exit), float(b.need)) - float(b.approach), 0.0)
		if w > 3.0:
			issues.append("%s llega lento a %s (%.1f m de más)" % [ids[k - 1], ids[k], w])
		waste += w
	var flow := 1.0 - clampf(waste / maxf(n - 1, 1) / 5.0, 0.0, 1.0)
	# Descanso: nunca tres secciones intensas seguidas
	var rest := 1.0
	for k in range(2, n):
		if intensity(ids[k]) > 0.68 and intensity(ids[k - 1]) > 0.68 and intensity(ids[k - 2]) > 0.68:
			rest -= 0.35
			issues.append("tres secciones intensas seguidas hasta %s" % ids[k])
	rest = clampf(rest, 0.0, 1.0)
	# Verticalidad
	var vert := 0
	for i in ids:
		vert += int(i in VERTICAL)
	var vertical := 1.0 - absf(float(vert) / n - float(prof.vertical)) * 1.6
	# Cobertura de familias de movimiento
	var coverage := clampf(float(distinct.size()) / minf(float(n_total), 6.0), 0.0, 1.0)
	var w: Dictionary = prof.w
	var parts := {"rhythm": rhythm, "variety": variety, "flow": flow, "rest": rest, "vertical": clampf(vertical, 0.0, 1.0), "coverage": coverage}
	var tot := 0.0
	var ws := 0.0
	for k in parts:
		tot += float(parts[k]) * float(w[k])
		ws += float(w[k])
	for k in parts:
		parts[k] = snappedf(float(parts[k]), 0.01)
	return {"score": tot / ws, "parts": parts, "issues": issues}

## Nota final del circuito construido: el plan más las métricas medidas (huecos y % activo).
static func final_score(plan_score: float, metrics: Dictionary) -> Dictionary:
	var gap_pen := clampf((float(metrics.max_gap) - ProceduralCourseGenerator.GAP_USUAL) * 0.15, 0.0, 0.2)
	var act := clampf(float(metrics.pct_active) / 45.0, 0.0, 1.0)
	return {"score": snappedf(plan_score * 0.85 + act * 0.15 - gap_pen, 0.001), "gap_penalty": snappedf(gap_pen, 0.01), "active": snappedf(act, 0.01)}

# ------------------------------------------------------------------ diseñador de secuencias

## Búsqueda en haz de la secuencia. `allowed` devuelve las secciones permitidas en la posición k
## tras la secuencia dada (las reglas de encadenado son del generador); `prior` el peso del entorno.
static func search(n: int, prof: Dictionary, rng: RandomNumberGenerator, allowed: Callable, prior: Callable, sea_last: bool) -> Array:
	var beam: Array = [[[], 0.0]]
	for k in n:
		var nxt: Array = []
		for st in beam:
			var seq: Array = st[0]
			var opts: Array = ["sea"] if (sea_last and k == n - 1) else allowed.call(k, seq)
			for id in opts:
				var s2: Array = seq.duplicate()
				s2.append(id)
				var sc: float = score(s2, n, prof).score
				var g := String(ProceduralCourseGenerator.MODULES[id].group)
				var pr: float = prior.call(id) * float(prof.favor.get(g, 1.0))
				# preferencia del entorno y la modalidad (log), repetición global y desempate sembrado
				sc += 0.08 * log(maxf(pr, 0.05)) - 0.05 * s2.count(id) + rng.randf() * NOISE
				nxt.append([s2, sc])
		if nxt.is_empty():
			break
		nxt.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
		beam = nxt.slice(0, BEAM)
	return beam[0][0]

## Justificación de cada sección del plan (datos calculados, no texto fijo).
static func rationale(plan: Array, prof: Dictionary) -> Array:
	var mods: Dictionary = ProceduralCourseGenerator.MODULES
	var out: Array = []
	var n := plan.size()
	for k in n:
		var s: Dictionary = plan[k]
		var m: Dictionary = mods[s.id]
		var why: Array = []
		var v_in := float(s.v_in)
		if float(m.need) > 0.0:
			why.append("llega a %.1f m/s y la técnica pide %.1f" % [v_in, float(m.need)])
		else:
			why.append("no necesita velocidad: sirve para cambiar de ritmo")
		var it := intensity(s.id)
		var tg := target(prof.curve, k, n)
		why.append("intensidad %.2f para un objetivo de %.2f (%s)" % [it, tg, "sube" if it > tg + 0.1 else ("respiro" if it < tg - 0.1 else "a ritmo")])
		if k > 0 and intensity(plan[k - 1].id) > 0.68:
			why.append("viene de algo intenso: %.1f m para recuperar" % float(s.get("rest", 0.0)))
		if s.id in VERTICAL:
			why.append("cambia de nivel")
		out.append({"k": k, "id": s.id, "funcion": PURPOSE[s.id][0], "movimiento": PURPOSE[s.id][1],
			"aproximacion_m": snappedf(float(s.get("need_m", m.approach)), 0.1), "carrera_m": float(s.run),
			"por_que": why, "despues": (plan[k + 1].id if k < n - 1 else "meta")})
	return out

# ------------------------------------------------------------------ analista de espacio

## Clasifica cada tramo de carrera del plan: aproximación necesaria (técnica + carrerilla),
## recuperación tras lo intenso y lo que sobra (aprovechable). Con la lista de piezas construidas
## mide la ocupación lateral (|x| > 1,8 m) en tramos de 10 m.
static func analyze(plan: Array, timeline: Array, pieces: Array, length_m: float) -> Dictionary:
	var runs: Array = []
	var free_tot := 0.0
	for k in plan.size():
		var s: Dictionary = plan[k]
		var need := float(s.get("need_m", 0.0))
		var rest := float(s.get("rest", 0.0))
		var free := maxf(float(timeline[k].run) - need - rest, 0.0)
		free_tot += free
		runs.append({"k": k, "antes_de": s.id, "carrera_m": snappedf(float(timeline[k].run), 0.1), "aproximacion_m": snappedf(need, 0.1),
			"recuperacion_m": snappedf(rest, 0.1), "aprovechable_m": snappedf(free, 0.1)})
	# Ocupación lateral por tramos de 10 m (rejilla de 0,5 m)
	var segs := maxi(1, ceili(length_m / 10.0))
	var lat: Array = []
	for i in segs:
		lat.append(0)
	for p in pieces:
		var b: Vector3 = p.get("base", Vector3.ZERO)
		var sz: Vector3 = p.get("size", Vector3.ZERO)
		if absf(b.x) + sz.x * 0.5 < 1.8 or sz.y < 0.05:
			continue
		var z0 := -(b.z + sz.z * 0.5)
		var z1 := -(b.z - sz.z * 0.5)
		for i in segs:
			if z1 > i * 10.0 and z0 < (i + 1) * 10.0:
				lat[i] += 1
	var empty_segs := 0
	for c in lat:
		empty_segs += int(c == 0)
	return {"runs": runs, "free_m": snappedf(free_tot, 0.1), "lateral_segments": segs, "lateral_empty": empty_segs, "lateral_use": lat}

## Elementos opcionales para el espacio aprovechable de un tramo de carrera, según la modalidad.
## Devuelve [] o un diseño: {kind, h, len, why}. Se colocan a la izquierda del carril (x -4,6..-2,6),
## fuera de la línea del corredor y del lado de las rutas altas (derecha).
static func spot_for(prof: Dictionary, free_m: float, prev_id: String) -> Dictionary:
	if String(prof.spots) == "shrink" or prev_id in ["wallrun", "wall_trick", "chain"]:
		return {}
	if free_m >= 10.5 and String(prof.spots) == "trick":
		return {"kind": "trick", "h": 0.8, "len": 2.0, "land": 7.0,
			"why": "%.1f m sin uso entre secciones: bloque de 0,8 m con recepción para un mortal opcional" % free_m}
	if free_m >= 3.9:
		return {"kind": "vault", "h": 0.9, "len": 0.35, "land": 2.0,
			"why": "%.1f m sin uso entre secciones: murete de 0,9 m para un vault opcional" % free_m}
	return {}
