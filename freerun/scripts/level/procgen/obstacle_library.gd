class_name ObstacleLibrary
extends RefCounted
## BIBLIOTECA DE OBSTÁCULOS del generador. Cada obstáculo no es solo una caja: lleva lo que se
## puede hacer con él. Medidas y distancias salen de CourseLane (calibradas con el personaje real).
##
## Metadatos de cada obstáculo:
##   size       rangos [min, max] de ancho (x), alto (y) y fondo (z), en metros
##   moves      maniobras compatibles (nombres que reconoce el juego)
##   support    tipo de apoyo: top (se pisa encima) · hands (apoyo de manos) · hang (agarre) ·
##              wall (pared lateral) · face (cara vertical) · none (recepción)
##   landing    superficie de recepción tras la maniobra
##   approach   metros de carrera libre antes del obstáculo (mínimo)
##   takeoff    distancia del despegue a la cara del obstáculo (lo usa el bot y el jugador)
##   entry      velocidad de entrada requerida (m/s)
##   exit       velocidad con la que se sale (m/s, para enlazar lo siguiente)
##   clearance  altura libre necesaria encima/debajo (m)
##   land_len   espacio de aterrizaje después (m)
##   envs       entornos donde encaja
##   diff       dificultad mínima (0 fácil · 1 normal · 2 difícil · 3 experto)

const OBSTACLES := {
	"wall_low": {"name": "Murete", "size": [[3.0, 3.5], [0.4, 0.55], [0.35, 0.35]], "moves": ["Step Vault"],
		"support": "top", "landing": "suelo", "approach": 4.0, "takeoff": 1.0, "entry": 2.2, "exit": 6.5,
		"clearance": 1.0, "land_len": 2.0, "envs": ["urbano", "industrial", "playa", "costa", "mixto", "arena"], "diff": 0},
	"wall_mid": {"name": "Muro bajo", "size": [[3.0, 3.5], [0.8, 1.0], [0.35, 0.35]], "moves": ["Speed Vault", "Kash Vault", "Dash Vault"],
		"support": "hands", "landing": "suelo", "approach": 5.0, "takeoff": 1.3, "entry": 3.0, "exit": 6.5,
		"clearance": 1.0, "land_len": 2.5, "envs": ["urbano", "industrial", "playa", "costa", "gym", "mixto", "arena"], "diff": 0},
	"box_kong": {"name": "Caja (kong)", "size": [[3.0, 3.0], [1.0, 1.0], [1.3, 1.3]], "moves": ["Kong Vault"],
		"support": "hands", "landing": "suelo", "approach": 5.0, "takeoff": 0.75, "entry": 4.0, "exit": 6.0,
		"clearance": 1.0, "land_len": 2.5, "envs": ["urbano", "industrial", "gym", "playa", "mixto", "arena"], "diff": 0},
	"box_kash": {"name": "Caja larga (kash)", "size": [[3.0, 3.0], [1.0, 1.0], [1.6, 1.6]], "moves": ["Kash Vault", "Kong Vault"],
		"support": "hands", "landing": "suelo", "approach": 6.0, "takeoff": 0.75, "entry": 5.0, "exit": 6.0,
		"clearance": 1.0, "land_len": 2.5, "envs": ["urbano", "industrial", "gym", "mixto", "arena"], "diff": 1},
	"box_dkong": {"name": "Caja muy larga (double kong)", "size": [[3.0, 3.0], [1.0, 1.0], [2.0, 2.0]], "moves": ["Double Kong", "Kong Vault", "Kash Vault"],
		"support": "hands", "landing": "suelo", "approach": 7.0, "takeoff": 0.75, "entry": 6.0, "exit": 6.0,
		"clearance": 1.0, "land_len": 3.0, "envs": ["urbano", "industrial", "gym", "mixto", "arena"], "diff": 1},
	"rail_lazy": {"name": "Barandilla en diagonal", "size": [[4.2, 4.2], [0.65, 0.65], [0.15, 0.15]], "moves": ["Lazy Vault"],
		"support": "hands", "landing": "suelo", "approach": 5.0, "takeoff": 1.3, "entry": 3.0, "exit": 6.0,
		"clearance": 1.0, "land_len": 2.0, "envs": ["urbano", "playa", "costa", "mixto", "arena"], "diff": 0},
	"rail_thief": {"name": "Barandilla recta", "size": [[4.2, 4.2], [0.85, 0.85], [0.15, 0.15]], "moves": ["Thief Vault", "Speed Vault", "Lazy Vault"],
		"support": "hands", "landing": "suelo", "approach": 5.0, "takeoff": 1.3, "entry": 3.0, "exit": 6.0,
		"clearance": 1.0, "land_len": 2.0, "envs": ["urbano", "industrial", "mixto", "arena"], "diff": 0},
	"block_step": {"name": "Plataforma (subida)", "size": [[3.0, 4.0], [0.6, 0.8], [4.0, 8.0]], "moves": ["Step Up"],
		"support": "top", "landing": "encima", "approach": 4.0, "takeoff": 1.1, "entry": 2.5, "exit": 4.0,
		"clearance": 2.0, "land_len": 3.0, "envs": ["urbano", "industrial", "playa", "costa", "gym", "mixto", "arena"], "diff": 0},
	"block_kongup": {"name": "Bloque alto (kong up)", "size": [[3.0, 3.0], [1.3, 1.3], [3.0, 3.0]], "moves": ["Kong Up", "Climb Up"],
		"support": "hands", "landing": "encima", "approach": 6.0, "takeoff": 1.1, "entry": 4.0, "exit": 2.5,
		"clearance": 2.0, "land_len": 3.0, "envs": ["urbano", "industrial", "gym", "mixto", "arena"], "diff": 1},
	"precision_block": {"name": "Bloque de precisión", "size": [[1.6, 3.0], [0.6, 7.2], [2.0, 3.0]], "moves": ["Precision Jump"],
		"support": "top", "landing": "encima (estrecho)", "approach": 4.0, "takeoff": 0.4, "entry": 1.6, "exit": 0.0,
		"clearance": 2.0, "land_len": 2.0, "envs": ["urbano", "industrial", "playa", "costa", "gym", "mixto", "arena"], "diff": 0},
	"rooftop": {"name": "Azotea", "size": [[3.0, 4.0], [2.4, 3.2], [5.0, 10.0]], "moves": ["Running Jump"],
		"support": "top", "landing": "azotea", "approach": 6.0, "takeoff": 0.5, "entry": 5.0, "exit": 5.0,
		"clearance": 2.0, "land_len": 4.0, "envs": ["urbano", "industrial", "mixto", "arena"], "diff": 1},
	"stairs": {"name": "Escalera", "size": [[3.5, 4.0], [1.0, 5.2], [3.0, 10.0]], "moves": ["Subir corriendo"],
		"support": "top", "landing": "escalones", "approach": 2.0, "takeoff": 0.0, "entry": 0.0, "exit": 4.0,
		"clearance": 2.2, "land_len": 0.0, "envs": ["urbano", "industrial", "playa", "costa", "gym", "mixto", "arena"], "diff": 0},
	"wallrun_wall": {"name": "Pared de wall run", "size": [[0.6, 0.6], [4.0, 4.0], [9.0, 13.0]], "moves": ["Wall Run", "Wall Jump"],
		"support": "wall", "landing": "suelo (al lado)", "approach": 7.0, "takeoff": 1.1, "entry": 5.0, "exit": 4.0,
		"clearance": 2.0, "land_len": 5.0, "envs": ["urbano", "industrial", "playa", "mixto", "arena"], "diff": 1},
	"climb_wall": {"name": "Muro para trepar", "size": [[4.0, 4.0], [2.2, 2.8], [3.0, 6.0]], "moves": ["Climb Up", "Mantle", "Kong Up"],
		"support": "hang", "landing": "encima del muro", "approach": 6.0, "takeoff": 2.0, "entry": 1.6, "exit": 0.0,
		"clearance": 2.0, "land_len": 3.0, "envs": ["urbano", "industrial", "costa", "gym", "mixto", "arena"], "diff": 0},
	"bar": {"name": "Barra", "size": [[3.0, 3.0], [2.35, 2.35], [0.06, 0.06]], "moves": ["Bar Catch", "Lache"],
		"support": "hang", "landing": "suelo, 2-6 m más allá", "approach": 5.0, "takeoff": 0.5, "entry": 1.6, "exit": 3.0,
		"clearance": 3.0, "land_len": 6.0, "envs": ["urbano", "industrial", "gym", "mixto", "arena"], "diff": 1},
	"flip_platform": {"name": "Plataforma de mortales", "size": [[4.0, 4.0], [0.8, 5.2], [3.0, 4.0]], "moves": ["Frontflip", "Backflip", "Sideflip", "Double", "Full", "Cork"],
		"support": "top", "landing": "colchonetas / foso / arena / agua", "approach": 2.0, "takeoff": 0.8, "entry": 3.0, "exit": 2.0,
		"clearance": 3.0, "land_len": 7.0, "envs": ["urbano", "industrial", "gym", "playa", "costa", "mixto", "arena"], "diff": 0},
	"mats": {"name": "Colchonetas", "size": [[7.0, 7.0], [0.04, 0.04], [6.0, 20.0]], "moves": ["Aerial", "Webster", "Gainer", "Cork", "Sideflip", "Round-off", "Back Handspring"],
		"support": "none", "landing": "colchoneta", "approach": 2.0, "takeoff": 0.0, "entry": 0.0, "exit": 3.0,
		"clearance": 3.5, "land_len": 3.0, "envs": ["gym", "playa", "urbano", "mixto", "arena"], "diff": 0},
	"foam": {"name": "Foso de espuma", "size": [[8.0, 8.0], [0.04, 0.04], [7.0, 14.0]], "moves": ["Recepción libre"],
		"support": "none", "landing": "foso (blando)", "approach": 0.0, "takeoff": 0.0, "entry": 0.0, "exit": 1.5,
		"clearance": 4.0, "land_len": 0.0, "envs": ["gym", "mixto", "arena"], "diff": 0},
	"trick_wall": {"name": "Pared de palm/wall flip", "size": [[1.6, 1.6], [3.0, 3.0], [1.0, 1.0]], "moves": ["Palm Flip", "Wall Flip"],
		"support": "face", "landing": "colchonetas delante", "approach": 3.0, "takeoff": 3.0, "entry": 2.5, "exit": 2.0,
		"clearance": 3.0, "land_len": 4.0, "envs": ["gym", "urbano", "industrial", "mixto", "arena"], "diff": 1},
	"pier": {"name": "Muelle sobre el mar", "size": [[4.0, 4.0], [1.6, 3.0], [12.0, 27.0]], "moves": ["Salto al agua", "Double", "Backflip"],
		"support": "top", "landing": "mar", "approach": 3.0, "takeoff": 1.1, "entry": 4.0, "exit": 0.0,
		"clearance": 4.0, "land_len": 10.0, "envs": ["playa", "costa"], "diff": 0},
}

## Entornos: materiales por función, superficie de recepción, decoración y pesos de los módulos
## (lo que más se ve en cada sitio). Cada entorno tiene su propia identidad.
const ENVS := {
	"urbano": {"name": "Urbano", "floor": ["sidewalk", "asphalt", "plaza"], "wall": ["brick", "stucco_w", "stucco_o", "concrete"],
		"box": ["concrete", "brutal_w", "concrete_d"], "plat": ["brutal", "brutal_w", "facade_t", "facade_b", "facade_o"],
		"tall": ["brick", "facade_w", "facade_coral", "facade_sky"], "rail": "steel", "land": "mat_blue", "edge": "purple",
		"scenery": ["lamp", "planter", "tree"],
		"weights": {"vault": 3.0, "kong": 2.5, "rail": 2.0, "wallrun": 1.6, "climb": 1.2, "precision": 1.6, "rooftop": 1.4,
			"bar": 0.8, "flip": 0.9, "tricks": 0.4, "wall_trick": 0.4, "chain": 0.3, "kongup": 1.0, "vertical": 0.6}},
	"industrial": {"name": "Industrial", "floor": ["asphalt", "concrete_d"], "wall": ["concrete", "metal", "cont_w"],
		"box": ["cont_b", "cont_r", "cont_g", "wood"], "plat": ["cont_g", "cont_w", "metal_y", "cont_b"],
		"tall": ["cont_r", "cont_b", "metal"], "rail": "steel", "land": "mat_grey", "edge": "neon_amber",
		"scenery": ["box", "lamp"],
		"weights": {"vault": 2.0, "kong": 2.8, "rail": 1.6, "wallrun": 1.2, "climb": 2.0, "precision": 2.0, "rooftop": 1.6,
			"bar": 1.4, "flip": 0.8, "tricks": 0.2, "wall_trick": 0.5, "chain": 0.2, "kongup": 1.4, "vertical": 1.4}},
	"gym": {"name": "Gimnasio", "floor": ["gym_floor", "rubber"], "wall": ["mat_grey", "rubber"],
		"box": ["mat_red", "mat_blue", "obstacle"], "plat": ["obstacle", "brutal_w", "mat_grey"],
		"tall": ["brutal", "obstacle"], "rail": "steel", "land": "mat_blue", "edge": "neon_cyan",
		"scenery": ["box"],
		"weights": {"vault": 1.6, "kong": 2.0, "rail": 0.6, "wallrun": 0.6, "climb": 1.0, "precision": 1.6, "rooftop": 0.0,
			"bar": 2.2, "flip": 2.6, "tricks": 2.2, "wall_trick": 1.4, "chain": 1.6, "kongup": 1.0, "vertical": 0.4}},
	"playa": {"name": "Playa", "floor": ["sand"], "wall": ["wood", "terracotta", "stucco_w"],
		"box": ["wood", "terracotta"], "plat": ["wood", "terracotta"], "tall": ["facade_coral", "facade_sky", "facade_lemon"],
		"rail": "steel", "land": "sand", "edge": "neon_pink", "scenery": ["palm", "lamp"],
		"weights": {"vault": 2.4, "kong": 1.6, "rail": 1.4, "wallrun": 1.0, "climb": 0.4, "precision": 1.4, "rooftop": 0.0,
			"bar": 0.4, "flip": 2.0, "tricks": 2.0, "wall_trick": 0.2, "chain": 1.2, "kongup": 0.6, "vertical": 0.0}},
	# Arena costera de parkour (modo de circuitos generados): hormigón arquitectónico, cajas de madera
	# reforzadas, metal grafito, caucho en las recepciones y acentos amarillo deportivo.
	"arena": {"name": "Arena costera", "floor": ["arena_track"], "wall": ["arena_conc", "arena_conc_d"],
		"box": ["arena_wood", "arena_wood", "arena_conc"], "plat": ["arena_conc", "arena_wood", "arena_conc_d", "arena_wood"],
		"tall": ["arena_conc", "arena_conc_d"], "rail": "graphite", "land": "mat_blue", "edge": "sport_yellow",
		"scenery": ["planter", "lamp"],
		"weights": {"vault": 2.6, "kong": 2.4, "rail": 1.8, "wallrun": 1.4, "climb": 1.2, "precision": 1.8, "rooftop": 1.0,
			"bar": 1.4, "flip": 1.4, "tricks": 0.8, "wall_trick": 0.8, "chain": 0.6, "kongup": 1.0, "vertical": 0.6}},
	"costa": {"name": "Costa y acantilados", "floor": ["rock", "sand"], "wall": ["rock", "rock_d"],
		"box": ["rock", "rock_d"], "plat": ["rock", "rock_d"], "tall": ["rock", "rock_d"], "rail": "steel", "land": "sand",
		"edge": "neon_amber", "scenery": ["rocks", "palm"],
		"weights": {"vault": 1.4, "kong": 0.8, "rail": 0.6, "wallrun": 0.0, "climb": 2.6, "precision": 2.6, "rooftop": 0.0,
			"bar": 0.0, "flip": 1.2, "tricks": 0.4, "wall_trick": 0.0, "chain": 0.2, "kongup": 1.0, "vertical": 2.0}},
}

static func env_of(id: String) -> Dictionary:
	return ENVS.get(id, ENVS.urbano)

## Entorno "mixto": cada módulo toma el material de un entorno distinto (sin agua ni playa).
const MIX := ["urbano", "industrial", "gym"]

static func get_obstacle(id: String) -> Dictionary:
	return OBSTACLES.get(id, {})

## Material de una función ("wall", "box", "plat", "tall", "floor") en el entorno.
static func mat(env: Dictionary, role: String, rng: RandomNumberGenerator) -> String:
	var v = env.get(role, "concrete")
	if v is Array:
		return String(v[rng.randi() % v.size()])
	return String(v)

## Obstáculos que encajan en un entorno y una dificultad.
static func available(env_id: String, diff: int) -> Array:
	var out := []
	for k in OBSTACLES:
		var o: Dictionary = OBSTACLES[k]
		if (env_id in o.envs or env_id == "mixto") and diff >= int(o.diff):
			out.append(k)
	return out
