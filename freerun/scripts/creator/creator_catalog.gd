class_name CreatorCatalog
extends RefCounted
## FREERUN CREATOR · biblioteca de piezas.
##
## Cada pieza tiene su propia geometría (no solo cubos): se construye con las mismas primitivas
## y materiales que el resto del juego (WorldKit: biseles, texturas, sombras), a la medida exacta
## que pide el creador (no se estira la malla: se reconstruye, así los biseles, barrotes y
## escalones conservan sus proporciones y la colisión es exacta).
##
## Ejes locales de cada pieza: origen en el centro de la base (y = 0 en el suelo),
## tamaño = (ancho X, alto Y, largo Z). Las piezas con sentido (rampas, escaleras, salida)
## «miran» hacia -Z.
##
## Campos de cada entrada:
##   cat     categoría · name  nombre en el juego · size  tamaño por defecto (m)
##   min/max límites del tamaño (m) · axes  ejes que se pueden escalar ("xyz")
##   mat     material por defecto · mats  materiales que admite (acabados)
##   dyn     tipo de mecanismo (plataformas móviles, péndulos...) · cfg  ajustes por defecto
##   fn      pieza funcional (start, finish, cp, spawn, clock, trigger)
##   light   lleva luz (cuenta para el límite de luces)

const CATS := [
	["arch", "ARQUITECTURA", "ffd21f"],
	["plat", "PLATAFORMAS", "27c8ff"],
	["park", "PARKOUR", "3ef08a"],
	["dyn", "MECANISMOS", "ff3c6e"],
	["env", "ENTORNO", "ff9d3c"],
	["fn", "FUNCIONALES", "d43cff"],
]

const CONC := ["arena_conc", "concrete", "concrete_d", "brutal", "brutal_w", "brick", "stucco_w", "stucco_o", "stucco_b", "sport_yellow", "sport_orange", "sport_blue", "graphite"]
const METAL := ["steel", "metal", "metal_y", "metal_r", "graphite", "sport_yellow", "sport_orange", "sport_blue"]
const DECK := ["arena_deck", "arena_deck_l", "arena_track", "concrete", "arena_wood", "grating", "rubber", "mat_blue", "mat_red", "sport_yellow", "sport_blue"]
const WOOD := ["arena_wood", "arena_wood_d", "wood", "gym_floor"]
const PADS := ["mat_blue", "mat_red", "mat_grey", "sport_yellow", "sport_orange"]

static var ITEMS := {
	# ---------------------------------------------------------------- arquitectura
	"wall": {"cat": "arch", "name": "Muro", "size": Vector3(4, 2.5, 0.3), "min": Vector3(0.5, 0.3, 0.15), "max": Vector3(30, 12, 3), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"wall_climb": {"cat": "arch", "name": "Pared escalable", "size": Vector3(4, 4, 0.4), "min": Vector3(1, 1.5, 0.3), "max": Vector3(20, 12, 2), "axes": "xyz", "mat": "brutal_w", "mats": CONC},
	"pillar": {"cat": "arch", "name": "Pilar", "size": Vector3(0.6, 3, 0.6), "min": Vector3(0.25, 0.5, 0.25), "max": Vector3(4, 20, 4), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"column": {"cat": "arch", "name": "Columna", "size": Vector3(0.6, 3.5, 0.6), "min": Vector3(0.2, 0.5, 0.2), "max": Vector3(3, 20, 3), "axes": "xy", "mat": "stucco_w", "mats": CONC},
	"fence": {"cat": "arch", "name": "Valla", "size": Vector3(3, 1.1, 0.1), "min": Vector3(1, 0.6, 0.06), "max": Vector3(12, 2.5, 0.2), "axes": "xy", "mat": "metal", "mats": METAL},
	"railing": {"cat": "arch", "name": "Barandilla", "size": Vector3(3, 1.0, 0.1), "min": Vector3(1, 0.5, 0.08), "max": Vector3(15, 1.5, 0.15), "axes": "xy", "mat": "steel", "mats": METAL},
	"stairs": {"cat": "arch", "name": "Escalera", "size": Vector3(2, 1.6, 3), "min": Vector3(0.8, 0.3, 0.6), "max": Vector3(10, 8, 16), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"door": {"cat": "arch", "name": "Puerta", "size": Vector3(1.6, 2.6, 0.4), "min": Vector3(1.0, 2.0, 0.2), "max": Vector3(5, 5, 2), "axes": "xyz", "mat": "brutal", "mats": CONC},
	"window": {"cat": "arch", "name": "Ventana", "size": Vector3(3, 2.6, 0.35), "min": Vector3(1.6, 1.8, 0.2), "max": Vector3(8, 6, 2), "axes": "xyz", "mat": "brick", "mats": CONC},
	"arch_gate": {"cat": "arch", "name": "Arco", "size": Vector3(4, 4, 0.7), "min": Vector3(2, 2.5, 0.4), "max": Vector3(16, 12, 3), "axes": "xyz", "mat": "stucco_w", "mats": CONC},
	"tunnel": {"cat": "arch", "name": "Túnel", "size": Vector3(3, 2.6, 6), "min": Vector3(1.6, 1.4, 1), "max": Vector3(10, 6, 30), "axes": "xyz", "mat": "concrete_d", "mats": CONC},
	# ---------------------------------------------------------------- plataformas
	"platform": {"cat": "plat", "name": "Plataforma", "size": Vector3(3, 0.5, 3), "min": Vector3(0.5, 0.1, 0.5), "max": Vector3(40, 6, 40), "axes": "xyz", "mat": "arena_deck", "mats": DECK},
	"block": {"cat": "plat", "name": "Bloque", "size": Vector3(1, 1, 1), "min": Vector3(0.3, 0.2, 0.3), "max": Vector3(20, 20, 20), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"ramp": {"cat": "plat", "name": "Rampa", "size": Vector3(2, 1, 3), "min": Vector3(0.6, 0.2, 0.6), "max": Vector3(12, 6, 20), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"step": {"cat": "plat", "name": "Escalón", "size": Vector3(2, 0.3, 0.8), "min": Vector3(0.4, 0.1, 0.3), "max": Vector3(10, 1, 4), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"walkway": {"cat": "plat", "name": "Pasarela", "size": Vector3(1.2, 0.2, 6), "min": Vector3(0.4, 0.1, 1), "max": Vector3(4, 1, 30), "axes": "xyz", "mat": "grating", "mats": DECK},
	"bridge": {"cat": "plat", "name": "Puente", "size": Vector3(2.4, 1.3, 8), "min": Vector3(1.2, 0.8, 2), "max": Vector3(8, 3, 40), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + ["grating", "concrete"]},
	"scaffold": {"cat": "plat", "name": "Estructura metálica", "size": Vector3(2.5, 3, 2.5), "min": Vector3(1, 1, 1), "max": Vector3(10, 15, 10), "axes": "xyz", "mat": "metal_y", "mats": METAL},
	"hanging": {"cat": "plat", "name": "Plataforma suspendida", "size": Vector3(2.5, 0.3, 2.5), "min": Vector3(1, 0.15, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + ["grating", "steel"], "cfg": {"rope": 4.0}},
	# ---------------------------------------------------------------- parkour
	"bar": {"cat": "park", "name": "Barra", "size": Vector3(2.4, 2.1, 0.1), "min": Vector3(1, 1.5, 0.1), "max": Vector3(6, 3.5, 0.1), "axes": "xy", "mat": "steel", "mats": METAL},
	"bars_double": {"cat": "park", "name": "Barras dobles", "size": Vector3(2.4, 2.4, 2.2), "min": Vector3(1, 1.8, 1.4), "max": Vector3(6, 3.5, 4), "axes": "xyz", "mat": "steel", "mats": METAL},
	"precision_rail": {"cat": "park", "name": "Barandilla de saltos", "size": Vector3(3, 0.8, 0.1), "min": Vector3(1, 0.3, 0.1), "max": Vector3(12, 2, 0.1), "axes": "xy", "mat": "steel", "mats": METAL},
	"wallrun": {"cat": "park", "name": "Muro de wall run", "size": Vector3(8, 3.5, 0.5), "min": Vector3(3, 2, 0.3), "max": Vector3(30, 8, 2), "axes": "xyz", "mat": "brutal_w", "mats": CONC},
	"precision_wall": {"cat": "park", "name": "Muro de precisión", "size": Vector3(0.3, 1.2, 3), "min": Vector3(0.15, 0.3, 0.5), "max": Vector3(1, 4, 15), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"kong_box": {"cat": "park", "name": "Obstáculo de kong", "size": Vector3(1.8, 1.0, 1.6), "min": Vector3(0.8, 0.6, 0.6), "max": Vector3(6, 1.6, 4), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + CONC},
	"vault_box": {"cat": "park", "name": "Obstáculo de vault", "size": Vector3(2.0, 0.95, 0.5), "min": Vector3(0.8, 0.5, 0.25), "max": Vector3(8, 1.4, 1.5), "axes": "xyz", "mat": "arena_conc", "mats": CONC + WOOD},
	"tumble_track": {"cat": "park", "name": "Pista de rondadas", "size": Vector3(2, 0.12, 10), "min": Vector3(1, 0.05, 3), "max": Vector3(4, 0.5, 30), "axes": "xyz", "mat": "mat_blue", "mats": PADS},
	"trick_floor": {"cat": "park", "name": "Superficie de tricking", "size": Vector3(8, 0.1, 8), "min": Vector3(2, 0.05, 2), "max": Vector3(30, 0.5, 30), "axes": "xyz", "mat": "grass", "mats": ["grass", "mat_grey", "mat_blue", "gym_floor", "sand"]},
	"landing": {"cat": "park", "name": "Zona de aterrizaje", "size": Vector3(3, 0.45, 3), "min": Vector3(1, 0.15, 1), "max": Vector3(10, 1.5, 10), "axes": "xyz", "mat": "mat_red", "mats": PADS},
	"post": {"cat": "park", "name": "Poste de precisión", "size": Vector3(0.35, 1.2, 0.35), "min": Vector3(0.2, 0.3, 0.2), "max": Vector3(1.5, 6, 1.5), "axes": "xyz", "mat": "arena_conc", "mats": CONC + METAL},
	# ---------------------------------------------------------------- mecanismos
	"mover": {"cat": "dyn", "name": "Plataforma móvil", "size": Vector3(2.4, 0.4, 2.4), "min": Vector3(1, 0.2, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "sport_blue", "mats": DECK, "dyn": "slide", "cfg": {"dist": 4.0, "period": 4.0, "axis": "x", "phase": 0.0}},
	"lift": {"cat": "dyn", "name": "Ascensor", "size": Vector3(2.4, 0.4, 2.4), "min": Vector3(1, 0.2, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "sport_yellow", "mats": DECK, "dyn": "lift", "cfg": {"dist": 3.0, "period": 5.0, "phase": 0.0}},
	"spinner": {"cat": "dyn", "name": "Barra giratoria", "size": Vector3(8, 1.0, 8), "min": Vector3(3, 0.5, 3), "max": Vector3(16, 2.5, 16), "axes": "xy", "mat": "sport_orange", "mats": METAL, "dyn": "spin", "cfg": {"speed": 0.35, "phase": 0.0}},
	"pendulum": {"cat": "dyn", "name": "Péndulo", "size": Vector3(1.0, 5.0, 6), "min": Vector3(0.6, 3, 2), "max": Vector3(2.5, 12, 16), "axes": "yz", "mat": "sport_orange", "mats": METAL, "dyn": "pend", "cfg": {"angle": 55.0, "period": 3.2, "phase": 0.0}},
	"swinger": {"cat": "dyn", "name": "Obstáculo oscilante", "size": Vector3(2.5, 1.4, 0.5), "min": Vector3(1, 0.6, 0.3), "max": Vector3(6, 3, 1.5), "axes": "xyz", "mat": "sport_yellow", "mats": METAL + PADS, "dyn": "sweep", "cfg": {"dist": 3.0, "period": 2.6, "phase": 0.0}},
	"vanish": {"cat": "dyn", "name": "Plataforma que desaparece", "size": Vector3(2, 0.3, 2), "min": Vector3(0.8, 0.15, 0.8), "max": Vector3(6, 1, 6), "axes": "xyz", "mat": "glass_w", "mats": ["glass_w", "sport_yellow", "arena_deck", "neon_cyan"], "dyn": "vanish", "cfg": {"on": 2.5, "off": 1.5, "phase": 0.0}},
	"roller": {"cat": "dyn", "name": "Rodillo giratorio", "size": Vector3(3, 1.2, 1.2), "min": Vector3(1, 0.6, 0.6), "max": Vector3(10, 3, 3), "axes": "xyz", "mat": "sport_orange", "mats": PADS + METAL, "dyn": "roll", "cfg": {"speed": 0.6, "phase": 0.0}},
	# ---------------------------------------------------------------- entorno
	"building": {"cat": "env", "name": "Edificio", "size": Vector3(8, 10, 8), "min": Vector3(3, 3, 3), "max": Vector3(40, 60, 40), "axes": "xyz", "mat": "facade_w", "mats": ["facade_w", "facade_o", "facade_t", "facade_b", "facade_mint", "facade_coral", "facade_sky", "neon_facade", "tower_glass", "brutal"]},
	"container": {"cat": "env", "name": "Contenedor", "size": Vector3(2.44, 2.6, 6.1), "min": Vector3(2.44, 2.6, 3.0), "max": Vector3(2.44, 2.6, 12.2), "axes": "z", "mat": "cont_b", "mats": ["cont_b", "cont_r", "cont_g", "cont_w", "metal_r"]},
	"tree": {"cat": "env", "name": "Árbol", "size": Vector3(4, 6, 4), "min": Vector3(1.5, 2, 1.5), "max": Vector3(12, 18, 12), "axes": "xyz", "mat": "foliage", "mats": ["foliage", "pine", "jungle_leaf", "jungle_leaf_l"]},
	"rock": {"cat": "env", "name": "Roca", "size": Vector3(3, 1.8, 2.5), "min": Vector3(0.5, 0.3, 0.5), "max": Vector3(20, 12, 20), "axes": "xyz", "mat": "rock", "mats": ["rock", "rock_d", "moss"]},
	"bush": {"cat": "env", "name": "Vegetación", "size": Vector3(2, 1.2, 2), "min": Vector3(0.6, 0.4, 0.6), "max": Vector3(8, 4, 8), "axes": "xyz", "mat": "foliage", "mats": ["foliage", "jungle_leaf", "jungle_leaf_l", "moss"]},
	"lamp": {"cat": "env", "name": "Farola", "size": Vector3(0.4, 4.5, 0.4), "min": Vector3(0.3, 2.5, 0.3), "max": Vector3(0.6, 9, 0.6), "axes": "y", "mat": "graphite", "mats": METAL, "light": true},
	"bench": {"cat": "env", "name": "Banco", "size": Vector3(1.8, 0.45, 0.5), "min": Vector3(1, 0.4, 0.4), "max": Vector3(5, 0.6, 1), "axes": "x", "mat": "arena_wood", "mats": WOOD + ["concrete"]},
	"planter": {"cat": "env", "name": "Jardinera", "size": Vector3(2.5, 0.7, 1.2), "min": Vector3(0.8, 0.4, 0.8), "max": Vector3(10, 1.5, 6), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"barrier": {"cat": "env", "name": "Barrera de hormigón", "size": Vector3(3, 0.9, 0.6), "min": Vector3(1, 0.6, 0.4), "max": Vector3(6, 1.2, 0.8), "axes": "x", "mat": "concrete", "mats": CONC},
	"crates": {"cat": "env", "name": "Palés y cajas", "size": Vector3(1.2, 1.2, 1.2), "min": Vector3(0.6, 0.4, 0.6), "max": Vector3(4, 4, 4), "axes": "xyz", "mat": "wood", "mats": WOOD},
	"pipes": {"cat": "env", "name": "Tuberías industriales", "size": Vector3(6, 1.2, 1.4), "min": Vector3(2, 0.5, 0.8), "max": Vector3(20, 4, 3), "axes": "xyz", "mat": "metal_r", "mats": METAL},
	"billboard": {"cat": "env", "name": "Cartel luminoso", "size": Vector3(4, 4.5, 0.3), "min": Vector3(2, 2.5, 0.2), "max": Vector3(12, 12, 0.6), "axes": "xy", "mat": "neon_pink", "mats": ["neon_pink", "neon_cyan", "neon_amber", "neon_violet"]},
	# ---------------------------------------------------------------- funcionales
	"start": {"cat": "fn", "name": "Inicio", "size": Vector3(3, 0.25, 3), "min": Vector3(2, 0.1, 2), "max": Vector3(8, 1, 8), "axes": "xz", "mat": "sport_blue", "mats": DECK, "fn": "start"},
	"finish": {"cat": "fn", "name": "Meta", "size": Vector3(4, 3.6, 1.2), "min": Vector3(2, 2.6, 1), "max": Vector3(12, 6, 3), "axes": "xy", "mat": "sport_yellow", "mats": METAL, "fn": "finish"},
	"checkpoint": {"cat": "fn", "name": "Checkpoint", "size": Vector3(3, 2.6, 1.0), "min": Vector3(1.5, 2.2, 1), "max": Vector3(10, 5, 3), "axes": "xy", "mat": "neon_cyan", "mats": ["neon_cyan", "neon_amber", "neon_pink", "neon_violet"], "fn": "cp", "cfg": {"n": 1}},
	"spawn": {"cat": "fn", "name": "Punto de reaparición", "size": Vector3(1.4, 0.15, 1.4), "min": Vector3(1, 0.1, 1), "max": Vector3(3, 0.5, 3), "axes": "", "mat": "neon_violet", "mats": ["neon_violet", "neon_cyan", "neon_amber"], "fn": "spawn"},
	"clock": {"cat": "fn", "name": "Cronómetro", "size": Vector3(2.4, 3.2, 0.3), "min": Vector3(1.5, 2, 0.2), "max": Vector3(8, 10, 1), "axes": "xy", "mat": "graphite", "mats": METAL, "fn": "clock"},
	"trigger": {"cat": "fn", "name": "Zona de activación", "size": Vector3(3, 2.5, 3), "min": Vector3(0.5, 0.5, 0.5), "max": Vector3(30, 20, 30), "axes": "xyz", "mat": "neon_cyan", "mats": ["neon_cyan"], "fn": "trigger", "cfg": {"action": "boost"}},
}

## Acciones de la zona de activación
const TRIGGER_ACTIONS := [["boost", "IMPULSO"], ["respawn", "CAÍDA (REAPARECER)"], ["start_timer", "INICIAR TIEMPO"], ["stop_timer", "PARAR TIEMPO"]]

## Ajustes editables de los mecanismos: [clave, etiqueta, paso, mínimo, máximo]
const CFG_FIELDS := {
	"slide": [["dist", "RECORRIDO m", 0.5, 0.5, 20.0], ["period", "CICLO s", 0.25, 1.0, 20.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"lift": [["dist", "SUBIDA m", 0.5, 0.5, 15.0], ["period", "CICLO s", 0.25, 1.0, 20.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"spin": [["speed", "VUELTAS/s", 0.05, 0.05, 1.5], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"pend": [["angle", "AMPLITUD °", 5.0, 10.0, 85.0], ["period", "CICLO s", 0.25, 1.0, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"sweep": [["dist", "RECORRIDO m", 0.5, 0.5, 12.0], ["period", "CICLO s", 0.25, 1.0, 12.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"vanish": [["on", "VISIBLE s", 0.25, 0.5, 10.0], ["off", "OCULTA s", 0.25, 0.5, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"roll": [["speed", "VUELTAS/s", 0.05, 0.05, 2.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
}

static func info(t: String) -> Dictionary:
	return ITEMS.get(t, {})

static func items_in(cat: String) -> Array:
	var out: Array = []
	for k in ITEMS:
		if String(ITEMS[k].cat) == cat:
			out.append(k)
	return out

static func cat_name(cat: String) -> String:
	for c in CATS:
		if c[0] == cat:
			return String(c[1])
	return ""

static func cat_color(cat: String) -> Color:
	for c in CATS:
		if c[0] == cat:
			return Color(c[2])
	return Color.WHITE

## Color de muestra de un material (para las fichas de acabados)
static func mat_color(m: String) -> Color:
	var d: Array = WorldKit.MATS.get(m, [Color.GRAY])
	return d[0]

## Caja local (sin girar) que ocupa la pieza: sirve para seleccionar y para las guías.
static func local_aabb(t: String, s: Vector3, cfg: Dictionary = {}) -> AABB:
	var d := info(t)
	match String(d.get("dyn", "")):
		"slide":
			var dist := float(cfg.get("dist", 4.0))
			var ax := Vector3(dist, 0, 0) if String(cfg.get("axis", "x")) == "x" else Vector3(0, 0, dist)
			return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5) - ax * 0.5, s + ax)
		"lift":
			return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s + Vector3(0, float(cfg.get("dist", 3.0)), 0))
		"sweep":
			var dd := float(cfg.get("dist", 3.0))
			return AABB(Vector3(-s.x * 0.5 - dd * 0.5, 0, -s.z * 0.5), s + Vector3(dd, 0, 0))
	if t == "hanging":
		var rope := float(cfg.get("rope", 4.0))
		return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s + Vector3(0, rope, 0))
	return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s)

# ================================================================== construcción

## Construye la pieza (parte fija) en `kit` (coordenadas locales de la pieza). Las partes que se
## mueven las construye CreatorWorld en su propio nodo con build_moving().
static func build(kit: WorldKit, t: String, s: Vector3, m: String, cfg: Dictionary, node: Node3D, editor := false) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"wall":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y + 0.03, 0), Vector3(s.x + 0.04, 0.06, s.z + 0.06), "arena_conc_d", 0.0, false)
		"wall_climb":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			# repisas y presas de agarre en las dos caras (no cambian la colisión)
			var y := 0.7
			var row := 0
			while y < s.y - 0.3:
				var x := -hx + 0.35 + (0.3 if row % 2 else 0.0)
				while x < hx - 0.2:
					for side: float in [-1.0, 1.0]:
						kit.box(Vector3(x, y, side * (hz + 0.03)), Vector3(0.22, 0.07, 0.06), "sport_orange" if (row + int(x * 2)) % 3 == 0 else "graphite", 0.0, false)
					x += 0.75
				y += 0.6
				row += 1
			kit.box(Vector3(0, s.y + 0.04, 0), Vector3(s.x + 0.06, 0.08, s.z + 0.1), "metal", 0.0, false)
		"pillar":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.04)
			kit.box(Vector3(0, 0.08, 0), Vector3(s.x + 0.12, 0.16, s.z + 0.12), "arena_conc_d", 0.0, false)
			kit.box(Vector3(0, s.y - 0.06, 0), Vector3(s.x + 0.1, 0.12, s.z + 0.1), "arena_conc_d", 0.0, false)
		"column":
			var r := minf(s.x, s.z) * 0.5
			kit.cyl(Vector3(0, s.y * 0.5, 0), r, s.y, m, true, Basis(), 14)
			kit.cyl(Vector3(0, 0.1, 0), r * 1.25, 0.2, "arena_conc_d", false, Basis(), 14)
			kit.box(Vector3(0, s.y - 0.08, 0), Vector3(r * 2.6, 0.16, r * 2.6), "arena_conc_d", 0.0, false)
		"fence":
			var n := maxi(int(ceil(s.x / 1.5)), 1)
			for i in n + 1:
				var x := -hx + s.x * i / n
				kit.box(Vector3(x, s.y * 0.5, 0), Vector3(0.06, s.y, 0.06), m, 0.0, false)
			kit.pipe(Vector3(-hx, s.y - 0.03, 0), Vector3(hx, s.y - 0.03, 0), 0.035, m, false)
			kit.pipe(Vector3(-hx, 0.12, 0), Vector3(hx, 0.12, 0), 0.025, m, false)
			# malla de la valla (barrotes finos)
			var k := -hx + 0.12
			while k < hx:
				kit.box(Vector3(k, s.y * 0.5, 0), Vector3(0.018, s.y - 0.16, 0.018), m, 0.0, false)
				k += 0.12
			kit.collider(Vector3(0, s.y * 0.5, 0), Vector3(s.x, s.y, maxf(s.z, 0.08)))
		"railing", "precision_rail":
			var n2 := maxi(int(ceil(s.x / 1.6)), 1)
			for i in n2 + 1:
				var x := -hx + s.x * i / n2
				kit.cyl(Vector3(x, s.y * 0.5, 0), 0.03, s.y, m, true, Basis(), 8)
			kit.pipe(Vector3(-hx, s.y, 0), Vector3(hx, s.y, 0), 0.025, m, true)
			if t == "railing":
				kit.pipe(Vector3(-hx, s.y * 0.5, 0), Vector3(hx, s.y * 0.5, 0), 0.018, m, false)
		"stairs":
			var steps := maxi(int(round(s.y / 0.18)), 1)
			kit.stairs(Vector3(0, 0, hz), Vector3(0, 0, -1), s.z, s.y, s.x, m)
			# zancas laterales
			for side: float in [-1.0, 1.0]:
				var a := Vector3(side * (hx + 0.06), 0, hz)
				var b := Vector3(side * (hx + 0.06), s.y, -hz)
				var mid := (a + b) * 0.5
				var ln := Vector2(s.z, s.y).length()
				var ang := atan2(s.y, s.z)
				kit.box_basis(mid + Vector3(0, -0.05, 0), Vector3(0.12, 0.25, ln), Basis(Vector3.RIGHT, ang), "arena_conc_d", false)
			if steps > 0:
				pass
		"door":
			var w := 1.0 if s.x < 1.6 else s.x - 0.6
			var jam := (s.x - w) * 0.5
			kit.bevel_box(Vector3(-hx + jam * 0.5, s.y * 0.5, 0), Vector3(jam, s.y, s.z), m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(hx - jam * 0.5, s.y * 0.5, 0), Vector3(jam, s.y, s.z), m, 0.0, true, 0.03)
			var lint := maxf(s.y - 2.2, 0.3)
			kit.bevel_box(Vector3(0, s.y - lint * 0.5, 0), Vector3(w, lint, s.z), m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y - lint - 0.03, 0), Vector3(w, 0.06, s.z + 0.04), "steel", 0.0, false)
		"window":
			# hueco para pasar en ventana (window vault): alféizar a ~1 m
			var sill := minf(1.0, s.y * 0.38)
			var top := minf(sill + 1.1, s.y - 0.3)
			var ww := minf(s.x - 0.6, 1.6)
			var side_w := (s.x - ww) * 0.5
			kit.bevel_box(Vector3(0, sill * 0.5, 0), Vector3(s.x, sill, s.z), m, 0.0, true, 0.02)
			kit.bevel_box(Vector3(0, (top + s.y) * 0.5, 0), Vector3(s.x, s.y - top, s.z), m, 0.0, true, 0.02)
			kit.bevel_box(Vector3(-hx + side_w * 0.5, (sill + top) * 0.5, 0), Vector3(side_w, top - sill, s.z), m, 0.0, true, 0.02)
			kit.bevel_box(Vector3(hx - side_w * 0.5, (sill + top) * 0.5, 0), Vector3(side_w, top - sill, s.z), m, 0.0, true, 0.02)
			kit.box(Vector3(0, sill + 0.025, 0), Vector3(ww + 0.1, 0.05, s.z + 0.08), "arena_conc_d", 0.0, false)
		"arch_gate":
			var pw := clampf(s.x * 0.15, 0.4, 1.2)
			kit.bevel_box(Vector3(-hx + pw * 0.5, s.y * 0.35, 0), Vector3(pw, s.y * 0.7, s.z), m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(hx - pw * 0.5, s.y * 0.35, 0), Vector3(pw, s.y * 0.7, s.z), m, 0.0, true, 0.03)
			# arco de dovelas
			var segs := 9
			var rx := hx - pw * 0.5
			var ry := s.y * 0.3
			for i in segs:
				var a0 := PI * i / segs
				var a1 := PI * (i + 1) / segs
				var p0 := Vector3(-cos(a0) * rx, s.y * 0.7 + sin(a0) * ry, 0)
				var p1 := Vector3(-cos(a1) * rx, s.y * 0.7 + sin(a1) * ry, 0)
				var mid := (p0 + p1) * 0.5
				var ln := p0.distance_to(p1) + 0.04
				kit.box_basis(mid, Vector3(ln, pw * 0.8, s.z), Basis(Vector3.FORWARD, -atan2(p1.y - p0.y, p1.x - p0.x)), m, true)
		"tunnel":
			var th := 0.3
			kit.bevel_box(Vector3(-hx + th * 0.5, s.y * 0.5, 0), Vector3(th, s.y, s.z), m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(hx - th * 0.5, s.y * 0.5, 0), Vector3(th, s.y, s.z), m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(0, s.y - th * 0.5, 0), Vector3(s.x, th, s.z), m, 0.0, true, 0.03)
			kit.box(Vector3(0, 0.02, 0), Vector3(s.x - th * 2, 0.04, s.z), "arena_track", 0.0, false)
			# franjas de luz en el techo
			var zz := -hz + 1.0
			while zz < hz - 0.5:
				kit.box(Vector3(0, s.y - th - 0.02, zz), Vector3(s.x * 0.4, 0.04, 0.25), "lamp_glow", 0.0, false)
				zz += 2.0
		# ------------------------------------------------------------ plataformas
		"platform":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, minf(0.05, s.y * 0.2))
			# canto de color en los bordes (se lee el borde al saltar)
			if s.y >= 0.2:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0, s.y - 0.04, side * (hz + 0.005)), Vector3(s.x, 0.08, 0.02), "sport_yellow", 0.0, false)
					kit.box(Vector3(side * (hx + 0.005), s.y - 0.04, 0), Vector3(0.02, 0.08, s.z), "sport_yellow", 0.0, false)
		"block":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, minf(0.05, minf(s.x, s.y) * 0.15))
		"ramp":
			kit.ramp(Vector3(0, 0, hz), Vector3(0, s.y, -hz), s.x, m, 0.25)
			# relleno bajo la rampa (cuña escalonada, sin hueco por debajo)
			var n3 := maxi(int(s.z / 0.5), 1)
			for i in n3:
				var z0 := hz - s.z * (i + 1) / n3
				var hh := s.y * (i + 0.5) / n3
				kit.box(Vector3(0, hh * 0.5 - 0.05, z0 + s.z / n3 * 0.5), Vector3(s.x - 0.02, maxf(hh - 0.1, 0.02), s.z / n3), "arena_conc_d", 0.0, false)
		"step":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, minf(0.03, s.y * 0.2))
		"walkway":
			kit.box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * (hx - 0.02), s.y * 0.5, 0), Vector3(0.05, s.y + 0.04, s.z), "metal_y", 0.0, false)
		"bridge":
			var deck := 0.18
			kit.box(Vector3(0, deck * 0.5, 0), Vector3(s.x, deck, s.z), m, 0.0, true)
			var zz := -hz + 0.15
			while zz < hz:
				kit.box(Vector3(0, deck + 0.01, zz), Vector3(s.x, 0.02, 0.12), "arena_wood_d", 0.0, false)
				zz += 0.3
			for side: float in [-1.0, 1.0]:
				var x := side * (hx - 0.05)
				var n4 := maxi(int(ceil(s.z / 2.0)), 1)
				for i in n4 + 1:
					kit.box(Vector3(x, deck + (s.y - deck) * 0.5, -hz + s.z * i / n4), Vector3(0.08, s.y - deck, 0.08), "arena_wood_d", 0.0, false)
				kit.box(Vector3(x, s.y, 0), Vector3(0.1, 0.08, s.z), "arena_wood_d", 0.0, true)
				kit.box(Vector3(x, deck - 0.15, 0), Vector3(0.14, 0.3, s.z), "steel", 0.0, false)
		"scaffold":
			var r2 := 0.045
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					kit.cyl(Vector3(cx * (hx - 0.05), s.y * 0.5, cz * (hz - 0.05)), r2, s.y, m, true, Basis(), 8)
			var levels := maxi(int(s.y / 1.5), 1)
			for i in levels:
				var y := s.y * (i + 1) / levels
				for cz: float in [-1.0, 1.0]:
					kit.pipe(Vector3(-hx + 0.05, y - 0.05, cz * (hz - 0.05)), Vector3(hx - 0.05, y - 0.05, cz * (hz - 0.05)), 0.035, m, i < levels - 1)
				for cx: float in [-1.0, 1.0]:
					kit.pipe(Vector3(cx * (hx - 0.05), y - 0.05, -hz + 0.05), Vector3(cx * (hx - 0.05), y - 0.05, hz - 0.05), 0.035, m, false)
			kit.box(Vector3(0, s.y - 0.03, 0), Vector3(s.x - 0.05, 0.06, s.z - 0.05), "grating", 0.0, true)
			# diagonales
			for cz: float in [-1.0, 1.0]:
				kit.pipe(Vector3(-hx + 0.05, 0.1, cz * (hz - 0.05)), Vector3(hx - 0.05, s.y / levels - 0.1, cz * (hz - 0.05)), 0.025, m, false)
		"hanging":
			var rope := float(cfg.get("rope", 4.0))
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					kit.pipe(Vector3(cx * (hx - 0.1), s.y, cz * (hz - 0.1)), Vector3(cx * 0.15, s.y + rope, cz * 0.15), 0.015, "steel", false)
			kit.box(Vector3(0, s.y + rope, 0), Vector3(0.5, 0.12, 0.5), "steel", 0.0, false)
			kit.pipe(Vector3(0, s.y + rope, 0), Vector3(0, s.y + rope + 30.0, 0), 0.03, "steel", false)
		# ------------------------------------------------------------ parkour
		"bar":
			var bh := s.y
			for side: float in [-1.0, 1.0]:
				kit.cyl(Vector3(side * hx, bh * 0.5 + 0.1, 0), 0.05, bh + 0.2, "graphite", true, Basis(), 10)
				kit.box(Vector3(side * hx, 0.03, 0), Vector3(0.3, 0.06, 0.3), "steel", 0.0, false)
			kit.pipe(Vector3(-hx, bh, 0), Vector3(hx, bh, 0), 0.025, m, true)
		"bars_double":
			for side: float in [-1.0, 1.0]:
				for zz2: float in [-hz, hz]:
					var hb := s.y if zz2 < 0 else s.y - 0.5
					kit.cyl(Vector3(side * hx, hb * 0.5 + 0.1, zz2), 0.05, hb + 0.2, "graphite", true, Basis(), 10)
			kit.pipe(Vector3(-hx, s.y, -hz), Vector3(hx, s.y, -hz), 0.025, m, true)
			kit.pipe(Vector3(-hx, s.y - 0.5, hz), Vector3(hx, s.y - 0.5, hz), 0.025, m, true)
			for side: float in [-1.0, 1.0]:
				kit.pipe(Vector3(side * hx, s.y + 0.1, -hz), Vector3(side * hx, s.y - 0.4, hz), 0.035, "graphite", false)
		"wallrun":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			# franjas diagonales de guía en las dos caras
			var x2 := -hx + 0.6
			while x2 < hx - 0.6:
				for side: float in [-1.0, 1.0]:
					kit.box_basis(Vector3(x2, s.y * 0.55, side * (hz + 0.012)), Vector3(0.12, s.y * 0.5, 0.02), Basis(Vector3.FORWARD, 0.5 * side), "sport_yellow", false)
				x2 += 1.6
			kit.box(Vector3(0, s.y + 0.04, 0), Vector3(s.x + 0.06, 0.08, s.z + 0.08), "metal", 0.0, false)
		"precision_wall":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.025)
			kit.box(Vector3(0, s.y + 0.015, 0), Vector3(s.x + 0.02, 0.03, s.z + 0.02), "arena_conc_d", 0.0, false)
		"kong_box":
			kit.bevel_box(Vector3(0, s.y * 0.5 - 0.04, 0), Vector3(s.x, s.y - 0.08, s.z), m, 0.0, false, 0.03)
			kit.bevel_box(Vector3(0, s.y - 0.05, 0), Vector3(s.x + 0.02, 0.1, s.z + 0.02), "rubber", 0.0, false, 0.03)
			kit.collider(Vector3(0, s.y * 0.5, 0), s)
		"vault_box":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y + 0.012, 0), Vector3(s.x + 0.01, 0.024, s.z + 0.01), "metal", 0.0, false)
		"tumble_track":
			kit.box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * (hx - 0.06), s.y + 0.004, 0), Vector3(0.05, 0.008, s.z - 0.1), "stucco_w", 0.0, false)
			var zz3 := -hz + 1.0
			while zz3 < hz:
				kit.box(Vector3(0, s.y + 0.004, zz3), Vector3(s.x - 0.2, 0.008, 0.04), "stucco_w", 0.0, false)
				zz3 += 2.0
		"trick_floor":
			kit.box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true)
			kit.box(Vector3(0, s.y * 0.5 - 0.01, 0), Vector3(s.x + 0.2, s.y - 0.02, s.z + 0.2), "rubber", 0.0, false)
		"landing":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, minf(0.08, s.y * 0.3))
			kit.box(Vector3(0, s.y + 0.004, 0), Vector3(s.x * 0.5, 0.008, 0.08), "stucco_w", 0.0, false)
			kit.box(Vector3(0, s.y + 0.004, 0), Vector3(0.08, 0.008, s.z * 0.5), "stucco_w", 0.0, false)
		"post":
			if s.x < 0.3:
				kit.cyl(Vector3(0, s.y * 0.5, 0), s.x * 0.5, s.y, m, true, Basis(), 12)
			else:
				kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.025)
			kit.box(Vector3(0, s.y + 0.01, 0), Vector3(s.x * 0.8, 0.02, s.z * 0.8), "sport_yellow", 0.0, false)
		# ------------------------------------------------------------ mecanismos (base fija)
		"mover":
			for side: float in [-1.0, 1.0]:
				pass
		"lift":
			var dist := float(cfg.get("dist", 3.0))
			for cx: float in [-1.0, 1.0]:
				kit.box(Vector3(cx * (hx + 0.12), (s.y + dist) * 0.5 + 0.2, 0), Vector3(0.14, s.y + dist + 0.4, 0.14), "steel", 0.0, false)
			kit.box(Vector3(0, s.y + dist + 0.4, 0), Vector3(s.x + 0.4, 0.14, 0.14), "steel", 0.0, false)
		"spinner":
			kit.cyl(Vector3(0, s.y * 0.6, 0), 0.25, s.y * 1.2, "graphite", true, Basis(), 12)
			kit.cyl(Vector3(0, 0.08, 0), 0.6, 0.16, "steel", false, Basis(), 16)
		"pendulum":
			var top := s.y
			for side: float in [-1.0, 1.0]:
				kit.box_basis(Vector3(0, top * 0.5, side * (hz - 0.3)), Vector3(0.18, top + 0.4, 0.18), Basis(Vector3.RIGHT, side * 0.12), "steel", true)
			kit.pipe(Vector3(0, top, -hz + 0.3), Vector3(0, top, hz - 0.3), 0.08, "graphite", false)
		"swinger":
			var dd := float(cfg.get("dist", 3.0))
			kit.box(Vector3(0, 0.03, 0), Vector3(s.x + dd, 0.06, 0.25), "hazard", 0.0, false)
		"vanish":
			pass
		"roller":
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * (hx + 0.12), s.y * 0.5, 0), Vector3(0.18, s.y + 0.3, 0.3), "steel", 0.0, true)
		# ------------------------------------------------------------ entorno
		"building":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.05)
			kit.box(Vector3(0, s.y + 0.4, -hz + 0.12), Vector3(s.x, 0.8, 0.24), "arena_conc_d", 0.0, true)
			kit.box(Vector3(0, s.y + 0.4, hz - 0.12), Vector3(s.x, 0.8, 0.24), "arena_conc_d", 0.0, true)
			kit.box(Vector3(-hx + 0.12, s.y + 0.4, 0), Vector3(0.24, 0.8, s.z - 0.48), "arena_conc_d", 0.0, true)
			kit.box(Vector3(hx - 0.12, s.y + 0.4, 0), Vector3(0.24, 0.8, s.z - 0.48), "arena_conc_d", 0.0, true)
			if s.x > 3.5 and s.z > 3.5:
				kit.box(Vector3(hx * 0.4, s.y + 0.7, -hz * 0.3), Vector3(1.4, 1.4, 1.1), "metal", 0.0, true)
			kit.box(Vector3(0, 0.25, 0), Vector3(s.x + 0.08, 0.5, s.z + 0.08), "arena_conc_d", 0.0, false)
		"container":
			kit.box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true)
			var zz4 := -hz + 0.15
			while zz4 < hz - 0.1:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(side * (hx + 0.02), s.y * 0.5, zz4), Vector3(0.04, s.y - 0.2, 0.08), m, 0.0, false)
				zz4 += 0.3
			for cx: float in [-1.0, 1.0]:
				for cy: float in [0.0, 1.0]:
					kit.box(Vector3(0, 0.08 + cy * (s.y - 0.16), cx * (hz - 0.08)), Vector3(s.x + 0.04, 0.16, 0.16), "metal", 0.0, false)
			kit.box(Vector3(0, s.y * 0.5, -hz - 0.02), Vector3(s.x - 0.1, s.y - 0.2, 0.04), "metal", 0.0, false)
		"tree":
			var trunk_h := s.y * 0.45
			kit.cyl(Vector3(0, trunk_h * 0.5, 0), maxf(s.x * 0.05, 0.12), trunk_h, "bark", true, Basis(), 8)
			var rr := Vector3(s.x * 0.5, s.y * 0.32, s.z * 0.5)
			kit.blob(Vector3(0, trunk_h + rr.y * 0.7, 0), rr, m, float(int(s.x * 13.0) % 7), 0.3)
			kit.blob(Vector3(s.x * 0.18, trunk_h + rr.y * 1.4, -s.z * 0.1), rr * 0.65, m, 3.0, 0.3)
			kit.blob(Vector3(-s.x * 0.2, trunk_h + rr.y * 1.1, s.z * 0.15), rr * 0.6, m, 5.0, 0.3)
		"rock":
			kit.rock(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.18, true)
		"bush":
			kit.blob(Vector3(0, s.y * 0.45, 0), s * Vector3(0.5, 0.5, 0.5), m, 1.0, 0.35)
			kit.blob(Vector3(s.x * 0.25, s.y * 0.35, s.z * 0.1), s * Vector3(0.32, 0.36, 0.32), m, 4.0, 0.35)
		"lamp":
			kit.cyl(Vector3(0, s.y * 0.5, 0), 0.07, s.y, m, true, Basis(), 8)
			kit.box(Vector3(0, 0.15, 0), Vector3(0.3, 0.3, 0.3), m, 0.0, false)
			kit.box(Vector3(0.45, s.y - 0.02, 0), Vector3(1.0, 0.08, 0.12), m, 0.0, false)
			kit.box(Vector3(0.85, s.y - 0.1, 0), Vector3(0.36, 0.1, 0.22), "lamp_glow", 0.0, false)
			if not editor:
				var l := OmniLight3D.new()
				l.position = Vector3(0.85, s.y - 0.4, 0)
				l.light_color = Color(1.0, 0.86, 0.66)
				l.light_energy = 1.6
				l.omni_range = 9.0
				l.shadow_enabled = false
				node.add_child(l)
		"bench":
			kit.box(Vector3(0, s.y - 0.04, 0), Vector3(s.x, 0.08, s.z), m, 0.0, true)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * (hx - 0.15), (s.y - 0.08) * 0.5, 0), Vector3(0.1, s.y - 0.08, s.z * 0.9), "graphite", 0.0, true)
		"planter":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y - 0.04, 0), Vector3(s.x - 0.2, 0.06, s.z - 0.2), "dirt", 0.0, false)
			kit.blob(Vector3(0, s.y + 0.15, 0), Vector3(s.x * 0.4, 0.35, s.z * 0.4), "foliage", 2.0, 0.35)
		"barrier":
			kit.box(Vector3(0, 0.15, 0), Vector3(s.x, 0.3, s.z), m, 0.0, true)
			kit.box(Vector3(0, s.y * 0.5 + 0.12, 0), Vector3(s.x, s.y - 0.24, s.z * 0.45), m, 0.0, true)
			for side: float in [-1.0, 1.0]:
				kit.box_basis(Vector3(0, 0.38, side * s.z * 0.33), Vector3(s.x, 0.25, 0.12), Basis(Vector3.RIGHT, side * 0.55), m, false)
		"crates":
			var c1 := Vector3(s.x, s.y * 0.55, s.z)
			kit.bevel_box(Vector3(0, c1.y * 0.5, 0), c1, m, 0.0, true, 0.02)
			kit.bevel_box(Vector3(s.x * 0.08, c1.y + s.y * 0.225, -s.z * 0.06), Vector3(s.x * 0.7, s.y * 0.45, s.z * 0.7), m, 12.0, true, 0.02)
			for i in 3:
				kit.box(Vector3(0, 0.03 + c1.y * i / 2.5, hz + 0.01), Vector3(s.x, 0.06, 0.02), "arena_wood_d", 0.0, false)
		"pipes":
			var r3 := minf(s.y, s.z) * 0.22
			kit.pipe(Vector3(-hx, s.y - r3, -s.z * 0.22), Vector3(hx, s.y - r3, -s.z * 0.22), r3, m, true)
			kit.pipe(Vector3(-hx, s.y * 0.45, s.z * 0.22), Vector3(hx, s.y * 0.45, s.z * 0.22), r3 * 0.8, "steel", true)
			var x3 := -hx + 0.4
			while x3 < hx:
				kit.box(Vector3(x3, s.y * 0.5, 0), Vector3(0.12, s.y, s.z * 0.9), "graphite", 0.0, false)
				x3 += 2.0
		"billboard":
			var board_h := s.y * 0.5
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * hx * 0.6, (s.y - board_h) * 0.5, 0), Vector3(0.16, s.y - board_h, 0.16), "graphite", 0.0, true)
			kit.box(Vector3(0, s.y - board_h * 0.5, 0), Vector3(s.x, board_h, s.z), "graphite", 0.0, true)
			kit.box(Vector3(0, s.y - board_h * 0.5, -s.z * 0.5 - 0.01), Vector3(s.x - 0.2, board_h - 0.2, 0.02), m, 0.0, false)
		# ------------------------------------------------------------ funcionales
		"start":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			for i in 3:
				var z := hz * 0.5 - i * 0.55
				kit.box_basis(Vector3(-0.32, s.y + 0.005, z), Vector3(0.75, 0.01, 0.16), Basis(Vector3.UP, -0.7), "stucco_w", false)
				kit.box_basis(Vector3(0.32, s.y + 0.005, z), Vector3(0.75, 0.01, 0.16), Basis(Vector3.UP, 0.7), "stucco_w", false)
			_label(node, "SALIDA", Vector3(0, s.y + 0.02, hz - 0.35), Color("27c8ff"), 0.9, true)
		"finish":
			var pw2 := 0.3
			for side: float in [-1.0, 1.0]:
				kit.bevel_box(Vector3(side * (hx - pw2 * 0.5), s.y * 0.5, 0), Vector3(pw2, s.y, s.z * 0.5), m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y - 0.35, 0), Vector3(s.x, 0.7, s.z * 0.4), "graphite", 0.0, true)
			# franja de cuadros
			var n5 := maxi(int(s.x / 0.3), 2)
			for i in n5:
				for row in 2:
					kit.box(Vector3(-hx + (i + 0.5) * s.x / n5, s.y - 0.18 - row * 0.3, -s.z * 0.2 - 0.01), Vector3(s.x / n5, 0.28, 0.02), "stucco_w" if (i + row) % 2 == 0 else "graphite", 0.0, false)
			kit.box(Vector3(0, 0.01, 0), Vector3(s.x - pw2 * 2, 0.02, 0.4), "stucco_w", 0.0, false)
			_label(node, "META", Vector3(0, s.y + 0.45, 0), Color("ffd21f"), 1.4, false)
		"checkpoint":
			var n6 := int(cfg.get("n", 1))
			for side: float in [-1.0, 1.0]:
				kit.cyl(Vector3(side * (hx - 0.1), s.y * 0.5, 0), 0.08, s.y, "graphite", true, Basis(), 8)
				kit.box(Vector3(side * (hx - 0.1), s.y * 0.5, 0), Vector3(0.06, s.y * 0.9, 0.2), m, 0.0, false)
			kit.box(Vector3(0, s.y - 0.12, 0), Vector3(s.x - 0.2, 0.24, 0.08), m, 0.0, false)
			kit.box(Vector3(0, 0.01, 0), Vector3(s.x - 0.3, 0.02, 0.25), m, 0.0, false)
			_label(node, "CHECKPOINT %d" % n6, Vector3(0, s.y + 0.3, 0), Color("27c8ff"), 0.8, false)
		"spawn":
			kit.cyl(Vector3(0, s.y * 0.5, 0), s.x * 0.5, s.y, m, false, Basis(), 20)
			kit.cyl(Vector3(0, s.y + 0.005, 0), s.x * 0.3, 0.01, "stucco_w", false, Basis(), 20)
			if editor:
				_label(node, "REAPARICIÓN", Vector3(0, s.y + 0.5, 0), Color("d43cff"), 0.5, false)
		"clock":
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * hx * 0.5, (s.y - 1.2) * 0.5, 0), Vector3(0.14, s.y - 1.2, 0.14), "graphite", 0.0, true)
			kit.box(Vector3(0, s.y - 0.6, 0), Vector3(s.x, 1.2, s.z), m, 0.0, true)
			kit.box(Vector3(0, s.y - 0.6, -s.z * 0.5 - 0.005), Vector3(s.x - 0.16, 1.04, 0.01), "neon_facade", 0.0, false)
			var lb := _label(node, "00:00.00", Vector3(0, s.y - 0.6, -s.z * 0.5 - 0.03), Color("3ef08a"), 0.95, false)
			lb.name = "ClockLabel"
			lb.rotation.y = PI
		"trigger":
			if editor:
				_zone_box(node, s)

## Partes que se mueven (CreatorWorld las anima). Devuelve la caja de colisión (o null si no hay).
static func build_moving(kit: WorldKit, t: String, s: Vector3, m: String, _cfg: Dictionary) -> Array:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"mover", "lift", "vanish":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, false, minf(0.05, s.y * 0.2))
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, s.y * 0.5, side * (hz + 0.01)), Vector3(s.x, s.y * 0.6, 0.02), "hazard", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, s.y * 0.5, 0), "size": s}]
		"spinner":
			# dos brazos a la altura de las piernas (s.y): hay que saltarlos
			for a in 2:
				kit.box_basis(Vector3(0, s.y, 0), Vector3(s.x, 0.22, 0.22), Basis(Vector3.UP, a * PI * 0.5), m, false)
			kit.cyl(Vector3(0, s.y, 0), 0.34, 0.4, "graphite", false, Basis(), 12)
			return [{"shape": "hazard", "r": hx, "h": s.y}]
		"pendulum":
			var arm := s.y - 0.9
			kit.pipe(Vector3(0, 0, 0), Vector3(0, -arm, 0), 0.06, "steel", false)
			kit.blob(Vector3(0, -arm, 0), Vector3(s.x * 0.5, s.x * 0.5, s.x * 0.5), m, 2.0, 0.05, 8, 12)
			return [{"shape": "hazard", "r": s.x * 0.5 + 0.35, "h": 0.0}]
		"swinger":
			kit.bevel_box(Vector3(0, s.y * 0.5 + 0.3, 0), s, m, 0.0, false, 0.08)
			kit.box(Vector3(0, s.y + 0.3, 0), Vector3(s.x, 0.05, s.z + 0.02), "hazard", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, s.y * 0.5 + 0.3, 0), "size": s, "knock": true}]
		"roller":
			kit.cyl(Vector3.ZERO, s.y * 0.5, s.x, m, false, Basis(Vector3.BACK, PI * 0.5), 18)
			for i in 6:
				var ang := TAU * i / 6.0
				kit.box_basis(Vector3(0, cos(ang), sin(ang)) * s.y * 0.5, Vector3(s.x * 0.98, 0.06, 0.12), Basis(Vector3.RIGHT, ang), "graphite", false)
			return [{"shape": "hazard_cyl", "r": s.y * 0.5 + 0.2, "len": s.x}]
	return []

static func _label(node: Node3D, text: String, pos: Vector3, col: Color, size: float, flat: bool) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = KitUI.fi(900)
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = col
	l.outline_size = 18
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.position = pos
	if flat:
		l.rotation.x = -PI * 0.5
	else:
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.double_sided = true
	l.no_depth_test = false
	node.add_child(l)
	return l

## Caja translúcida (zona de activación, visible solo en el editor)
static func _zone_box(node: Node3D, s: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = Vector3(0, s.y * 0.5, 0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.15, 0.9, 1.0, 0.18)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)

## Descripción corta de cada pieza (ficha de la biblioteca).
const DESC := {
	"wall": "Muro de hormigón para cerrar zonas y hacer saltos de gato.",
	"wall_climb": "Pared alta con presas para trepar.",
	"pillar": "Pilar macizo: apoyo, salto de precisión o pared corta.",
	"column": "Columna redonda decorativa.",
	"fence": "Valla metálica para pasar por encima.",
	"railing": "Barandilla para pasavallas y equilibrio.",
	"stairs": "Escalera para subir de nivel o saltar huecos.",
	"door": "Marco de puerta para atravesar muros.",
	"window": "Muro con hueco para saltar a través.",
	"arch_gate": "Arco monumental de entrada.",
	"tunnel": "Túnel para pasar por debajo o correr por encima.",
	"platform": "Plataforma de hormigón a cualquier altura.",
	"block": "Bloque macizo: la pieza básica para construir.",
	"ramp": "Rampa para ganar altura corriendo.",
	"step": "Escalón bajo para enlazar alturas.",
	"walkway": "Pasarela estrecha de equilibrio.",
	"bridge": "Puente con barandillas entre dos zonas.",
	"scaffold": "Estructura metálica de tubos y plataformas.",
	"hanging": "Plataforma colgada de cables.",
	"bar": "Barra fija para colgarse y balancearse.",
	"bars_double": "Dos barras paralelas para enlazar balanceos.",
	"precision_rail": "Barandilla fina para saltos de precisión.",
	"wallrun": "Muro largo para correr por la pared.",
	"precision_wall": "Muro estrecho para caer encima con precisión.",
	"kong_box": "Bloque acolchado para el salto kong.",
	"vault_box": "Bloque bajo para pasavallas y vaults.",
	"tumble_track": "Pista elástica para rondadas y mortales.",
	"trick_floor": "Suelo amplio para encadenar trucos.",
	"landing": "Colchoneta para aterrizar sin daño.",
	"post": "Poste para saltos de precisión de uno en uno.",
	"mover": "Plataforma que va y viene: calcula el salto.",
	"lift": "Ascensor que sube y baja.",
	"spinner": "Barra giratoria que barre el suelo: sáltala.",
	"pendulum": "Péndulo que cruza el camino.",
	"swinger": "Obstáculo que oscila de lado a lado.",
	"vanish": "Plataforma que aparece y desaparece.",
	"roller": "Rodillo giratorio para cruzar sin caer.",
	"building": "Edificio de fondo con fachada y ventanas.",
	"container": "Contenedor marítimo apilable.",
	"tree": "Árbol para dar vida al mapa.",
	"rock": "Roca natural.",
	"bush": "Vegetación baja decorativa.",
	"lamp": "Farola con luz real al jugar.",
	"bench": "Banco urbano para pasavallas.",
	"planter": "Jardinera para saltos y vaults.",
	"barrier": "Barrera de hormigón tipo New Jersey.",
	"crates": "Palés y cajas apiladas.",
	"pipes": "Tuberías industriales para trepar y equilibrio.",
	"billboard": "Cartel luminoso sobre postes.",
	"start": "Punto de salida del circuito (uno por mapa).",
	"finish": "Arco de meta (uno por mapa).",
	"checkpoint": "Control intermedio: guarda el punto de reaparición.",
	"spawn": "Punto de reaparición tras una caída.",
	"clock": "Pantalla con el tiempo de la carrera.",
	"trigger": "Zona invisible: impulso, reaparición o cronómetro.",
}

static func desc(t: String) -> String:
	return String(DESC.get(t, ""))
