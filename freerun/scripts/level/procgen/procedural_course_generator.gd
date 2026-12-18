class_name ProceduralCourseGenerator
extends RefCounted
## GENERADOR PROCEDURAL DE CIRCUITOS. Diseña como un trazador de parkour: primero planifica la
## ruta (qué secciones, en qué orden, a qué velocidad se llega a cada una), después coloca las
## piezas con CourseLane (distancias de despegue medidas con el personaje real), valida cada
## maniobra con ParkourPhysics y mide el flujo (tiempo entre interacciones). Si algo no cumple,
## sustituye la sección o acorta la carrera; nunca toca las físicas.
##
##   generate(seed, {diff, env, modules, density, branches}) → {ok, def, report}
##
## · def: recorrido en el mismo formato que Courses (piezas, guion del bot, tramos, movimientos
##   esperados), listo para Courses._build_one y para CourseBot.
## · report: comprobaciones físicas, métricas de flujo, firma estructural y semilla.
## Misma semilla + mismas opciones = mismo circuito.

const DIFF_NAMES := ["Fácil", "Normal", "Difícil", "Experto"]
const ENVS := ["urbano", "industrial", "gym", "playa", "costa", "mixto", "arena"]
const GAP_IDEAL := Vector2(0.5, 1.5)     # segundos entre interacciones (ideal)
const GAP_USUAL := 2.0                   # habitual como mucho
const GAP_MAX := 3.0                     # por encima solo de forma excepcional (y se repara)

## Secciones (módulos). Todas empiezan y acaban en el suelo del recorrido y encadenan por carrera.
##   group     familia (para no repetir y para los pesos del entorno)
##   diff      dificultad mínima
##   need      velocidad de entrada necesaria (m/s)
##   approach  carrera mínima antes de la sección (incluye los pasos andando del apuntado)
##   exit      velocidad de salida (m/s)
##   acts      interacciones: [segundos desde el inicio de la sección, duración]
##   len_t     segundos que dura la sección de principio a fin
##   envs      entornos donde encaja ([] = todos)
##   not_next  familias que no pueden ir justo después (tras el salto de pared se cae rodando y
##             fuera del carril: el personaje real fallaba ahí mortales y vaults en carrera)
##   recover   carrera mínima DESPUÉS de la sección para recuperar el carril (salto de pared: se
##             cae a un lado y rodando)
const MODULES := {
	"step":      {"group": "vault", "diff": 0, "need": 2.2, "approach": 4.0, "exit": 6.0, "acts": [[0.0, 0.5]], "len_t": 0.5, "envs": []},
	"speed":     {"group": "vault", "diff": 0, "need": 3.0, "approach": 5.0, "exit": 6.0, "acts": [[0.0, 0.6]], "len_t": 0.6, "envs": ["urbano", "industrial", "gym", "playa", "mixto", "arena"]},
	"lazy":      {"group": "rail", "diff": 0, "need": 3.0, "approach": 5.0, "exit": 6.0, "acts": [[0.0, 0.6]], "len_t": 0.6, "envs": ["urbano", "playa", "costa", "mixto", "arena"]},
	"thief":     {"group": "rail", "diff": 0, "need": 3.0, "approach": 5.0, "exit": 6.0, "acts": [[0.0, 0.6]], "len_t": 0.6, "envs": ["urbano", "industrial", "mixto", "arena"]},
	"kong":      {"group": "kong", "diff": 0, "need": 4.0, "approach": 5.0, "exit": 6.0, "acts": [[0.0, 0.7]], "len_t": 0.7, "envs": ["urbano", "industrial", "gym", "playa", "mixto", "arena"]},
	"kash":      {"group": "kong", "diff": 1, "need": 5.0, "approach": 6.0, "exit": 6.0, "acts": [[0.0, 0.8]], "len_t": 0.8, "envs": ["urbano", "industrial", "gym", "mixto", "arena"]},
	"dkong":     {"group": "kong", "diff": 1, "need": 6.0, "approach": 7.0, "exit": 6.0, "acts": [[0.0, 0.9]], "len_t": 0.9, "envs": ["urbano", "industrial", "gym", "mixto", "arena"]},
	"prec":      {"group": "precision", "diff": 0, "need": 2.5, "approach": 4.0, "exit": 4.5, "acts": [[0.0, 0.5], [1.6, 2.4], [4.6, 0.6]], "len_t": 5.2, "envs": []},
	"climb":     {"group": "climb", "diff": 0, "need": 0.0, "approach": 7.0, "exit": 4.5, "acts": [[0.0, 2.0], [2.8, 0.7]], "len_t": 3.5, "envs": ["urbano", "industrial", "costa", "gym", "mixto", "arena"]},
	"kongup":    {"group": "kongup", "diff": 1, "need": 4.0, "approach": 7.0, "exit": 4.5, "acts": [[0.0, 0.9], [1.4, 0.6]], "len_t": 2.0, "envs": ["urbano", "industrial", "gym", "costa", "mixto", "arena"]},
	"bar":       {"group": "bar", "diff": 1, "need": 0.0, "approach": 6.0, "exit": 3.5, "acts": [[0.0, 3.0]], "len_t": 3.0, "envs": ["urbano", "industrial", "gym", "mixto", "arena"]},
	"wallrun":   {"group": "wallrun", "diff": 1, "need": 4.0, "approach": 6.0, "exit": 4.0, "recover": 10.0, "not_next": ["flip", "chain", "vault", "rail", "kong"], "acts": [[0.0, 0.5], [0.9, 1.5]], "len_t": 2.6, "envs": ["urbano", "industrial", "playa", "mixto", "arena"]},
	"rooftop":   {"group": "rooftop", "diff": 1, "need": 0.0, "approach": 3.0, "exit": 5.0, "acts": [[0.0, 1.0], [2.2, 0.7], [3.8, 0.7]], "len_t": 4.6, "envs": ["urbano", "industrial", "mixto", "arena"]},
	"f_front":   {"group": "flip", "diff": 0, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 0.8], [1.6, 1.1]], "len_t": 3.0, "envs": []},
	"f_back":    {"group": "flip", "diff": 0, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 0.8], [1.6, 1.1]], "len_t": 3.0, "envs": []},
	"f_side":    {"group": "flip", "diff": 0, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 0.5], [0.8, 1.1]], "len_t": 2.2, "envs": []},
	"f_full":    {"group": "flip", "diff": 2, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 1.4], [2.2, 1.3]], "len_t": 4.0, "envs": ["urbano", "industrial", "gym", "playa", "mixto", "arena"]},
	"f_ffull":   {"group": "flip", "diff": 2, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 1.4], [2.2, 1.3]], "len_t": 4.0, "envs": ["urbano", "industrial", "gym", "mixto", "arena"]},
	"f_double":  {"group": "flip", "diff": 3, "need": 0.0, "approach": 3.0, "exit": 3.0, "acts": [[0.0, 1.8], [2.4, 1.5]], "len_t": 4.4, "envs": ["urbano", "industrial", "gym", "mixto", "arena"]},
	"tricks":    {"group": "tricks", "diff": 0, "need": 0.0, "approach": 2.0, "exit": 3.0, "acts": [], "len_t": 0.0, "envs": ["gym", "playa", "mixto", "arena"]},
	"wall_trick": {"group": "wall_trick", "diff": 1, "need": 0.0, "approach": 4.0, "exit": 3.0, "acts": [[0.6, 1.2], [3.4, 0.0]], "len_t": 3.6, "envs": ["gym", "urbano", "industrial", "mixto", "arena"]},
	# Combinación de suelo (tricking) en colchonetas: rondada → (flic-flac) → mortal atrás. Se acaba
	# mirando hacia atrás: carrera de recuperación para darse la vuelta y seguir.
	"chain":     {"group": "chain", "diff": 0, "need": 0.0, "approach": 3.0, "exit": 2.0, "recover": 5.0, "acts": [[0.0, 0.7], [0.7, 0.7], [1.4, 1.1]], "len_t": 2.8, "envs": ["gym", "playa", "mixto", "arena"]},
	# Final al mar (playa y costa): escalera al muelle, carrera por el muelle y salto o mortal al
	# agua desde la punta. Siempre es la última sección.
	"sea":       {"group": "sea", "diff": 0, "need": 0.0, "approach": 3.0, "exit": 0.0, "acts": [[0.0, 0.8], [2.6, 1.3]], "len_t": 4.0, "envs": ["playa", "costa"]},
}
const SEA_ENVS := ["playa", "costa"]

## Peso del entorno por familia de módulo (ObstacleLibrary.ENVS.weights usa estas claves).
const GROUP_KEY := {"vault": "vault", "rail": "rail", "kong": "kong", "precision": "precision", "climb": "climb",
	"kongup": "kongup", "bar": "bar", "wallrun": "wallrun", "rooftop": "rooftop", "flip": "flip", "tricks": "tricks",
	"wall_trick": "wall_trick", "chain": "chain"}

var rng := RandomNumberGenerator.new()
var opts: Dictionary
var env_id := "urbano"
var env: Dictionary
var diff := 1
var _used := {}                  # uso de cada módulo (penalización de repetición global)
var _pairs := {}
var _attempt := 0                 # pares consecutivos ya usados (penalización de n-gramas)

static func generate(seed_v: int, o := {}) -> Dictionary:
	var g := ProceduralCourseGenerator.new()
	return g._generate(seed_v, o)

func _generate(seed_v: int, o: Dictionary) -> Dictionary:
	opts = o
	env_id = String(o.get("env", "urbano"))
	diff = clampi(int(o.get("diff", 1)), 0, 3)
	var last := {}
	# Varios intentos deterministas (subsemillas) hasta que pase el validador y las métricas
	for attempt in 8:
		_attempt = attempt
		rng.seed = hash([seed_v, env_id, diff, int(o.get("modules", 8)), float(o.get("density", 0.6)), attempt])
		_used = {}
		_pairs = {}
		var plan := _plan()
		var built := _build(seed_v, plan)
		var checks: Array = built.checks
		var metrics := _metrics(built.timeline, built.def)
		# Resistencia: el atleta mínimo de la dificultad (Progression.COURSE_REQ) lo termina sin agotarse
		var stv := Progression.course_stamina(diff)
		var st_min := _stamina_min(built.timeline, stv.x, stv.y)
		metrics.stamina_need = snappedf(stv.x - st_min, 0.1)
		metrics.stamina_max = stv.x
		checks.append(ParkourPhysics.r(st_min >= stv.x * 0.1, "stamina.finish", stv.x - st_min, stv.x * 0.9,
			"resistencia para acabar sin agotarse (atleta mínimo de %s)" % DIFF_NAMES[diff]))
		var bad := ParkourPhysics.failed(checks)
		var ok := bad.is_empty() and float(metrics.max_gap) <= GAP_MAX
		last = {"ok": ok, "def": built.def, "report": {"seed": seed_v, "attempt": attempt, "env": env_id, "diff": diff,
			"plan": plan.map(func(s): return s.id), "checks": checks, "failed": bad, "metrics": metrics,
			"signature": signature(plan), "branches": built.branches}}
		if ok:
			return last
	return last

# ------------------------------------------------------------------ planificación

## Planifica la secuencia de secciones: pesos del entorno × dificultad × penalización de
## repetición; y la carrera entre secciones según la velocidad que pide la siguiente.
func _plan() -> Array:
	# Si un intento no cabe en la resistencia de la dificultad, los siguientes son algo más cortos
	var n := clampi(int(opts.get("modules", 8)) - maxi(0, _attempt - 2), 3, 20)
	var density := clampf(float(opts.get("density", 0.6)), 0.0, 1.0)
	var env_d: Dictionary = ObstacleLibrary.env_of(env_id if env_id != "mixto" else "urbano")
	var weights: Dictionary = env_d.weights
	if env_id == "mixto":
		weights = {}
		for e in ObstacleLibrary.MIX:
			var w: Dictionary = ObstacleLibrary.ENVS[e].weights
			for k in w:
				weights[k] = float(weights.get(k, 0.0)) + float(w[k]) / ObstacleLibrary.MIX.size()
	var plan: Array = []
	var prev := ""
	var prev_group := ""
	var v_exit := 0.0
	var recover := 0.0
	var not_next: Array = []
	var sea := env_id in SEA_ENVS and bool(opts.get("sea_finish", true))
	for k in n:
		if sea and k == n - 1:
			# Última sección: final al mar
			var gap_s := maxf(maxf(3.0, recover), 2.0 + rng.randf() * 2.0)
			plan.append({"id": "sea", "run": snappedf(gap_s, 0.1), "v_in": ParkourPhysics.speed_after(v_exit, gap_s)})
			break
		var cands := []
		var total := 0.0
		for id in MODULES:
			var m: Dictionary = MODULES[id]
			if int(m.diff) > diff or m.group == "sea":
				continue
			if not (m.envs.is_empty() or env_id in m.envs):
				continue
			var w := float(weights.get(GROUP_KEY[m.group], 0.5))
			if not_next.has(m.group):
				w = 0.0
			if id == prev:
				w = 0.0                                   # nunca la misma sección dos veces seguidas
			elif m.group == prev_group:
				w *= 0.3                                  # misma familia: poco probable
			if _pairs.has(prev + ">" + id):
				w *= 0.3                                  # mismo par ya usado: n-grama repetido
			w /= 1.0 + 1.5 * float(_used.get(id, 0))      # cuanto más usado, menos probable
			# La dificultad empuja hacia las secciones de su nivel (y no solo a las fáciles)
			w *= 1.0 + 0.6 * float(int(m.diff) == diff)
			# Primera sección: algo que se pueda abordar con la carrera inicial
			if k == 0 and m.group in ["flip", "tricks", "wall_trick"]:
				w *= 0.2
			if w > 0.0:
				cands.append([id, w])
				total += w
		var pick := String(cands[0][0])
		var r := rng.randf() * total
		for cw in cands:
			r -= float(cw[1])
			if r <= 0.0:
				pick = String(cw[0])
				break
		var m: Dictionary = MODULES[pick]
		# Carrera antes de la sección: lo que pide la técnica + lo que falta para la velocidad + holgura
		var need_run := ParkourPhysics.runup(v_exit, float(m.need))
		var slack := lerpf(3.0, 0.4, density) * (0.5 + rng.randf())
		var gap := maxf(maxf(float(m.approach), need_run), recover) + slack
		if k == 0:
			gap = maxf(gap, 9.0 + rng.randf() * 3.0)
		plan.append({"id": pick, "run": snappedf(gap, 0.1), "v_in": ParkourPhysics.speed_after(v_exit, gap)})
		_used[pick] = int(_used.get(pick, 0)) + 1
		_pairs[prev + ">" + pick] = true
		prev = pick
		prev_group = String(m.group)
		v_exit = float(m.exit)
		recover = float(m.get("recover", 0.0))
		not_next = m.get("not_next", [])
	return plan

## Firma estructural (para medir la variedad entre semillas): secuencia de familias.
static func signature(plan: Array) -> String:
	return "-".join(plan.map(func(s): return String(MODULES[s.id].group)))

# ------------------------------------------------------------------ construcción

func _mat(role: String) -> String:
	var e: Dictionary = ObstacleLibrary.env_of(env_id if env_id != "mixto" else ObstacleLibrary.MIX[rng.randi() % ObstacleLibrary.MIX.size()])
	return ObstacleLibrary.mat(e, role, rng)

func _land_mat() -> String:
	return String(ObstacleLibrary.env_of(env_id if env_id != "mixto" else "gym").land)

func _build(seed_v: int, plan: Array) -> Dictionary:
	var e: Dictionary = ObstacleLibrary.env_of(env_id if env_id != "mixto" else "urbano")
	var kind: String = {"urbano": "urbano", "industrial": "urbano", "costa": "vertical", "gym": "mixto", "playa": "mixto", "mixto": "mixto", "arena": "mixto"}[env_id]
	var name := "%s · %s #%d" % [ObstacleLibrary.env_of(env_id).name if env_id != "mixto" else "Mixto", DIFF_NAMES[diff], seed_v % 10000]
	var L := CourseLane.new({"id": "pg_%d" % seed_v, "name": name, "kind": kind, "diff": mini(diff, 2), "level": diff,
		"env": e.name if env_id != "mixto" else "Mixto", "anchor": Vector3.ZERO, "yaw": 0.0, "width": 10.0,
		"floor": ObstacleLibrary.mat(e, "floor", rng), "desc": "Circuito generado (semilla %d)." % seed_v, "edge": e.edge,
		"generated": true, "arena": env_id == "arena"})
	var checks: Array = []
	var timeline: Array = []            # [z de inicio de la sección, id, velocidad de entrada, carrera]
	var branches := 0
	var alt_routes: Array = []
	var last_branch := -9                # nunca dos rutas altas seguidas (se pisarían)
	for k in plan.size():
		var s: Dictionary = plan[k]
		# Ruta alternativa: cajas a la derecha que se suben y se recorren en paralelo a una sección
		# de suelo (decisión del jugador: ruta alta o ruta principal), y vuelven al carril.
		# Va al lado del obstáculo (x 2,2..3,8; el obstáculo ocupa ±1,5): bloque 1 desde 2,5 m antes
		# y bloque 2 pasado el obstáculo. La carrera previa se alarga a 8,5 m para dar tiempo a
		# desviarse; solo con espacio hasta la sección siguiente, que empieza en el suelo y por el
		# centro, y sin una caída justo antes (azotea, mortal...) que se coma la carrera.
		var nxt_run: float = float(plan[k + 1].run) if k < plan.size() - 1 else 4.0
		var nxt_flat: bool = k == plan.size() - 1 or MODULES[plan[k + 1].id].group in ["vault", "rail", "kong", "precision", "kongup", "flip", "tricks"]
		var prv_flat: bool = k == 0 or not MODULES[plan[k - 1].id].group in ["rooftop", "flip", "tricks", "wall_trick", "chain", "climb", "kongup", "bar", "wallrun"]
		var branch: bool = bool(opts.get("branches", true)) and MODULES[s.id].group in ["vault", "rail", "kong"] \
				and nxt_run >= 6.0 and prv_flat and nxt_flat and branches < 3 and last_branch < k - 1 and rng.randf() < 0.7
		var run_m: float = maxf(float(s.run), 8.5) if branch else float(s.run)
		L.run(run_m)
		var z0 := L.z
		checks.append_array(_module(L, String(s.id), float(s.v_in)))
		timeline.append({"id": s.id, "run": run_m, "v_in": float(s.v_in), "z0": z0, "z1": L.z})
		var mlen := z0 - L.z
		if k % 2 == 1 and k < plan.size() - 1:
			L.gate()
		if branch:
			var zr := mlen                        # relativo al cursor: zr = inicio de la sección
			L.side("Ruta alta · bloque", 2.2, 3.8, zr + 2.5, zr - 0.5, 1.0, _mat("box"), "Subida (step up)", "Ruta alta: bloque de 1 m a la derecha")
			L.side("Ruta alta · bloque", 2.2, 3.8, zr - 2.3, zr - 5.5, 1.0, _mat("box"), "Precisión (1,8 m)", "Ruta alta: se vuelve al carril bajando")
			checks.append_array(ParkourPhysics.check_step_up(1.0))
			checks.append_array(ParkourPhysics.check_precision(1.8, 0.0))
			alt_routes.append({"from": z0 + run_m - 0.3, "to": z0 - mlen - 0.05, "bot": [
				[z0 + run_m - 0.3, "run", 3.0], [z0 + 3.6, "jump", 3.0], [z0 + 3.5, "walk", 3.0], [z0 - 0.1, "precision", 3.0]]})
			branches += 1
			last_branch = k
	var def: Dictionary
	if not plan.is_empty() and plan[-1].id == "sea":
		def = L.finish(1.5)                 # meta en el agua, pasada la punta del muelle
	else:
		L.run(4.0 + rng.randf() * 2.0)
		def = L.finish(4.0)
	def.branches = branches
	def.alt_routes = alt_routes
	return {"def": def, "checks": checks, "timeline": timeline, "branches": branches}

## Coloca una sección y devuelve sus comprobaciones físicas.
func _module(L: CourseLane, id: String, v_in: float) -> Array:
	var P := ParkourPhysics
	var out: Array = []
	var soft := env_id in ["gym", "mixto", "arena"]
	match id:
		"step":
			L.wall("Murete", 0.46, _mat("wall"), "Saltarlo directo o rodearlo", "Step Vault", 3.0, "Step Vault", 1.0)
			out.append_array(P.check_vault(0.46, v_in))
		"speed":
			L.wall("Muro bajo", 0.9, _mat("wall"), "Kash; pasar por el lado", "Speed Vault", 3.5, "Speed Vault")
			out.append_array(P.check_vault(0.9, v_in))
		"lazy":
			L.rail("Barandilla en diagonal", 0.65, 35.0 if rng.randf() < 0.5 else -35.0, "Speed vault de frente")
			out.append_array(P.check_vault(0.65, v_in))
		"thief":
			L.rail("Barandilla", 0.85, 0.0, "Speed vault; lazy de lado", "Thief Vault", "Thief Vault|Speed Vault|Lazy Vault")
			out.append_array(P.check_vault(0.85, v_in))
		"kong":
			L.box("Caja (kong)", 1.3, _mat("box"), "Dive kong; subirse y bajar")
			out.append_array(P.check_vault(1.0, v_in))
		"kash":
			L.box("Caja larga (kash)", 1.6, _mat("box"), "Kong largo; subirse y saltar", "Kash Vault", "Kash Vault|Kong Vault")
			out.append_array(P.check_vault(1.0, v_in))
		"dkong":
			L.box("Caja muy larga", 2.0, _mat("box"), "Kong y paso encima", "Double Kong", "Double Kong|Kong Vault|Kash Vault")
			out.append_array(P.check_vault(1.0, v_in))
		"prec":
			var gap := 2.0 if diff < 2 else 2.4
			L.block("Plataforma", 0.7, 6.0, _mat("plat"), "Subida (step up)", "plataforma a 0,7 m", "Kong up")
			L.precision("Bloque de precisión", gap, 0.7, 2.0, _mat("box"), "Saltar directo al suelo", 1.6)
			L.drop(3.0)
			out.append_array(P.check_step_up(0.7))
			out.append_array(P.check_precision(gap, 0.0))
			out.append_array(P.check_drop(0.7, false))
		"climb":
			var h: float = [2.2, 2.4, 2.6][mini(diff, 2)]
			L.climb("Muro para trepar", h, 4.0 + rng.randf() * 2.0, _mat("tall"), "Rodear")
			L.drop(4.0)
			out.append_array(P.check_climb(h))
			out.append_array(P.check_drop(h, true))
		"kongup":
			L.block("Bloque alto", 1.3, 3.0, _mat("plat"), "Kong Up", "bloque a 1,3 m", "Trepar", 1.1)
			L.drop(4.0)
			out.append_array(P.check_vault(1.3, v_in))
			out.append_array(P.check_drop(1.3, false))
		"bar":
			L.bar("Barra", "Pasar por debajo")
		"wallrun":
			var len_m := 11.0 + rng.randf() * 2.0
			L.block("Tarima", 0.7, 7.0, _mat("plat"), "Subida", "tarima a 0,7 m", "Kong up")
			L.wallrun("Pared de wall run", len_m, _mat("tall"), "Seguir por el suelo", 3.0)
			out.append_array(P.check_step_up(0.7))
			out.append_array(P.check_wallrun(maxf(v_in, 5.5), len_m))
		"rooftop":
			L.stairs("Escalera", 3.0, 6.0, _mat("wall"))
			L.block("Azotea A", 3.0, 8.0, _mat("tall"), "Correr por la azotea", "azotea", "")
			L.leap(3.0).block("Azotea B", 3.0, 6.0, _mat("tall"), "Salto entre edificios (3 m)", "azotea B", "Precisión al borde")
			L.drop(4.0)
			out.append_array(P.check_stairs(3.0, 6.0))
			out.append_array(P.check_leap(3.0, 0.0, 6.0))
			out.append_array(P.check_drop(3.0, true))
		"f_front":
			L.stairs("Subida", 1.0, 3.0, _mat("wall")).block("Plataforma 1 m", 1.0, 4.0, _mat("plat"), "Frontflip", "colchonetas", "Mortal lateral")
			L.flip("flip_front", 2.5, 7.0, "Frontflip|Webster", soft and rng.randf() < 0.5, _land_mat())
			out.append_array(P.check_stairs(1.0, 3.0))
			out.append_array(P.check_flip(1.0, 1, 0.0, 2.5, 7.0, true))
		"f_back":
			L.stairs("Subida", 1.0, 3.0, _mat("wall")).block("Plataforma 1 m", 1.0, 4.0, _mat("plat"), "Backflip / gainer", "colchonetas", "Backflip parado")
			L.flip("flip_back", 2.0, 7.0, "Backflip|Gainer|Kong Gainer", soft and rng.randf() < 0.5, _land_mat(), 1.1)
			out.append_array(P.check_stairs(1.0, 3.0))
			out.append_array(P.check_flip(1.0, 1, 0.0, 2.0, 7.0, true))
		"f_side":
			L.block("Bloque 0,8 m", 0.8, 4.0, _mat("plat"), "Sideflip", "colchonetas", "Aerial", 1.0)
			L.flip("flip_side", 1.5, 7.0, "Sideflip", soft and rng.randf() < 0.5, _land_mat())
			out.append_array(P.check_step_up(0.8))
			out.append_array(P.check_flip(0.8, 1, 0.0, 1.5, 7.0, true))
		"f_full":
			L.stairs("Escalera", 2.6, 5.5, _mat("wall")).block("Plataforma 2,6 m", 2.6, 6.0, _mat("plat"), "Mortal atrás con tirabuzón (Full)", "colchonetas", "Backflip simple")
			L.flip("flip_back_full", 2.0, 10.0, "Full|Piru|Backflip|Gainer", false, _land_mat(), 1.1)
			out.append_array(P.check_stairs(2.6, 5.5))
			out.append_array(P.check_flip(2.6, 1, 1.0, 2.0, 10.0, true))
		"f_ffull":
			L.stairs("Escalera", 3.0, 6.0, _mat("wall")).block("Plataforma 3 m", 3.0, 4.0, _mat("plat"), "Front Full", "colchonetas", "Frontflip")
			L.flip("flip_front_full", 2.0, 10.0, "Front Full|Rudi|Frontflip|Webster", false, _land_mat())
			out.append_array(P.check_stairs(3.0, 6.0))
			out.append_array(P.check_flip(3.0, 1, 1.0, 2.0, 10.0, true))
		"f_double":
			var back := rng.randf() < 0.5
			L.stairs("Escalera", 4.0, 8.0, _mat("wall")).block("Torre 4 m", 4.0, 3.0, _mat("plat"), "Double Back" if back else "Double Front", "colchonetas grandes", "Mortal con tirabuzón")
			L.flip("double_back" if back else "double_front", 2.0, 14.0, "Double", back and soft)
			out.append_array(P.check_stairs(4.0, 8.0))
			out.append_array(P.check_flip(4.0, 2, 0.0, 2.0, 14.0, true))
		"tricks":
			# Pista de acrobacias en llano: 1-3 trucos separados ~8,5 m (tiempo de recuperación)
			var pool := [["pat:aerial", "Aerial"], ["pat:webster", "Webster|Frontflip"]]
			if diff >= 1:
				pool.append(["pat:gainer", "Gainer|Backflip"])
				pool.append(["flip_side", "Sideflip"])
			if diff >= 2:
				pool.append(["pat:cork", "Cork"])
			var n := clampi(1 + diff, 1, 3)
			var picks := []
			for i in n:
				var p: Array = pool[rng.randi() % pool.size()]
				if p in picks:
					p = pool[(pool.find(p) + 1) % pool.size()]
				picks.append(p)
			var len_m := 8.5 * n + 3.0
			L.mats("Pista de acrobacias", len_m, _land_mat())
			for i in n:
				L.trick(String(picks[i][0]), len_m - 3.0 - 8.5 * i, String(picks[i][1]))
				out.append(P.r(true, "tricks.flat", 0.0, 0.0, String(picks[i][1])))
		"chain":
			# Fácil: rondada → mortal atrás · Normal: + flic-flac · Difícil: dos flic-flacs ·
			# Experto: rondada → flic-flac → doble mortal atrás (el rebote del flic-flac da la altura)
			var ids: Array = [["roundoff", "flip_back"], ["roundoff", "bhs", "flip_back"], ["roundoff", "bhs", "bhs", "flip_back"],
				["roundoff", "bhs", "double_back"]][diff]
			var len_m := 14.0
			L.mats("Pista de tricking", len_m, _land_mat())
			L.trick("chain:" + ",".join(ids), len_m - 1.5, "Round-off")
			if "bhs" in ids:
				L._exp("Back Handspring")
			L._exp("Double" if ids[-1] == "double_back" else "Backflip|Gainer|Double")
			var chk: Array = ids.map(func(x): return "flip_back" if x == "double_back" else x)
			out.append_array(P.check_chain(chk))
			if ids[-1] == "double_back":
				out.append(P.r("bhs" in ids, "chain.double_rebound", 1.0, 1.0, "el doble en llano solo con el rebote de un flic-flac"))
		"sea":
			# Muelle sobre el mar: el recorrido en tierra acaba al pie de la escalera; el muelle y la
			# meta están sobre el agua. Fácil: salto desde 1,6 m; Normal: mortal desde 1,6 m;
			# Difícil/Experto: doble mortal atrás desde 3 m (como el Muelle de Mortales).
			var h := 1.6 if diff < 2 else 3.0
			var run_len := 4.0 if diff < 2 else 6.0
			var pier := 12.0 + rng.randf() * 4.0
			L.c.water = true
			L.stairs("Escalera del muelle", h, run_len, "wood")
			L.c.land = -L.z + 2.0
			L.block("Muelle", h, pier, "wood", "Correr por el muelle", "muelle de madera a %.1f m sobre el mar" % h, "", 1.1, 4.0)
			var hw := h - WorldBuilder.SEA_Y                  # altura sobre el agua
			match diff:
				0:
					L.trick("jump", 0.5, "")
					out.append_array(P.check_drop(hw, true))
				1:
					var back := rng.randf() < 0.5
					L.trick("flip_back" if back else "flip_front", 1.1 if back else 0.8, "Backflip|Gainer|Kong Gainer" if back else "Frontflip|Webster")
					out.append_array(P.check_flip(hw, 1, 0.0, 0.0, 20.0, true))
				_:
					L.trick("double_back", 1.1, "Double")
					out.append_array(P.check_flip(hw, 2, 0.0, 0.0, 20.0, true))
			out.append_array(P.check_stairs(h, run_len))
		"wall_trick":
			var palm := rng.randf() < 0.5
			L.wall_trick("Pared de palm" if palm else "Pared de wall flip", "palm" if palm else "wall_flip", "Palm Flip" if palm else "Wall Flip",
				3.0, 1.0, _mat("wall"), "Rodear", 1.0 if rng.randf() < 0.5 else -1.0)
	return out

# ------------------------------------------------------------------ resistencia

## Simula la barra de resistencia del atleta por el circuito con las reglas de RpgSystem: el
## sprint en el suelo gasta (a la mitad en circuitos), las secciones (vuelo, vaults, colgarse)
## no gastan y, pasados STAMINA_DELAY s sin gastar, se recupera. Devuelve el mínimo alcanzado.
func _stamina_min(tl: Array, mx: float, regen: float) -> float:
	var drain := RpgSystem.SPRINT_DRAIN * RpgSystem.COURSE_DRAIN_MULT
	var st := mx
	var lo := mx
	var v := 0.0
	for s in tl:
		var m: Dictionary = MODULES[s.id]
		st -= drain * ParkourPhysics.run_time(v, float(s.run))      # (conservador: todo a sprint)
		lo = minf(lo, st)
		var lt := float(m.len_t) if s.id != "tricks" else 1.2 * clampi(1 + diff, 1, 3) + 0.6
		st = minf(mx, st + regen * maxf(lt - RpgSystem.STAMINA_DELAY, 0.0))
		v = float(m.exit)
	st -= drain * ParkourPhysics.run_time(v, 6.0)
	return minf(lo, st)

# ------------------------------------------------------------------ métricas de flujo

## Recorre la línea de tiempo con el modelo de carrera (aceleración hasta el sprint, velocidad
## de salida de cada sección) y mide: duración, tiempo activo y muerto, huecos medio y máximo,
## porcentaje activo, número de interacciones, cadenas (interacciones a < 1,5 s) y decisiones.
func _metrics(tl: Array, def: Dictionary) -> Dictionary:
	var t := 0.0
	var active := 0.0
	var gaps: Array = []
	var last_end := -1.0
	var inter := 0
	var chains := 0
	var v := 0.0
	var counts := {}
	for k in tl.size():
		var s: Dictionary = tl[k]
		var m: Dictionary = MODULES[s.id]
		t += ParkourPhysics.run_time(v, float(s.run))
		var acts: Array = m.acts
		if s.id == "tricks":
			acts = []
			var n := clampi(1 + diff, 1, 3)
			for i in n:
				acts.append([1.2 * i + 0.4, 1.0])            # 8,5 m a ~5 m/s entre trucos
		for a in acts:
			var st := t + float(a[0])
			if last_end >= 0.0:
				var g := maxf(st - last_end, 0.0)
				gaps.append(g)
				if g < GAP_IDEAL.y:
					chains += 1
			active += float(a[1])
			last_end = st + float(a[1])
			inter += 1
		var lt := float(m.len_t) if s.id != "tricks" else 1.2 * clampi(1 + diff, 1, 3) + 0.6
		t += lt
		v = float(m.exit)
		var g2 := String(m.group)
		counts[g2] = int(counts.get(g2, 0)) + 1
	t += ParkourPhysics.run_time(v, 6.0)
	var mean := 0.0
	var mx := 0.0
	var over2 := 0
	for g in gaps:
		mean += g
		mx = maxf(mx, g)
		over2 += int(g > GAP_USUAL)
	mean = mean / maxf(gaps.size(), 1)
	return {"duration": snappedf(t, 0.1), "active": snappedf(active, 0.1), "idle": snappedf(t - active, 0.1),
		"pct_active": snappedf(100.0 * active / maxf(t, 0.01), 0.1), "interactions": inter, "mean_gap": snappedf(mean, 0.01),
		"max_gap": snappedf(mx, 0.01), "gaps_over_2s": over2, "chains": chains, "decisions": int(def.get("branches", 0)),
		"length_m": snappedf(float(def.length), 0.1), "counts": counts}
