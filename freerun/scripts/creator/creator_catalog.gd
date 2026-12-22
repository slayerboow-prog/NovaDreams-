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

## Familias de la biblioteca: [clave, nombre, color, icono]
const CATS := [
	["terr", "TERRENO", "b7a06a", "layers"],
	["plat", "ESTRUCTURAS", "27c8ff", "plat"],
	["ramp", "RAMPAS Y SALTOS", "ffd21f", "ramp"],
	["wall", "PAREDES", "ff9d3c", "arch"],
	["bar", "BARRAS Y EQUILIBRIO", "3ef08a", "park"],
	["dyn", "MÓVILES", "ff3c6e", "gear"],
	["prop", "PROPULSORES", "18e0ff", "bolt"],
	["trap", "TRAMPAS", "ff5a3c", "flame"],
	["logic", "SEÑALES", "a78bff", "link"],
	["deco", "DECORACIÓN", "8fd16a", "env"],
	["fn", "SALIDA Y META", "d43cff", "flag"],
]

const CONC := ["arena_conc", "concrete", "concrete_d", "brutal", "brutal_w", "brick", "stucco_w", "stucco_o", "stucco_b", "sport_yellow", "sport_orange", "sport_blue", "graphite"]
const METAL := ["steel", "metal", "metal_y", "metal_r", "graphite", "sport_yellow", "sport_orange", "sport_blue"]
const DECK := ["arena_deck", "arena_deck_l", "arena_track", "concrete", "arena_wood", "grating", "rubber", "mat_blue", "mat_red", "sport_yellow", "sport_blue"]
const WOOD := ["arena_wood", "arena_wood_d", "wood", "gym_floor"]
const PADS := ["mat_blue", "mat_red", "mat_grey", "sport_yellow", "sport_orange"]

static var BASE := {
	# ---------------------------------------------------------------- arquitectura
	"wall": {"cat": "wall", "name": "Muro", "size": Vector3(4, 2.5, 0.3), "min": Vector3(0.5, 0.3, 0.15), "max": Vector3(30, 12, 3), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"wall_climb": {"cat": "wall", "name": "Pared escalable", "size": Vector3(4, 4, 0.4), "min": Vector3(1, 1.5, 0.3), "max": Vector3(20, 12, 2), "axes": "xyz", "mat": "brutal_w", "mats": CONC},
	"pillar": {"cat": "plat", "name": "Pilar", "size": Vector3(0.6, 3, 0.6), "min": Vector3(0.25, 0.5, 0.25), "max": Vector3(4, 20, 4), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"column": {"cat": "plat", "name": "Columna", "size": Vector3(0.6, 3.5, 0.6), "min": Vector3(0.2, 0.5, 0.2), "max": Vector3(3, 20, 3), "axes": "xy", "mat": "stucco_w", "mats": CONC},
	"fence": {"cat": "wall", "name": "Valla", "size": Vector3(3, 1.1, 0.1), "min": Vector3(1, 0.6, 0.06), "max": Vector3(12, 2.5, 0.2), "axes": "xy", "mat": "metal", "mats": METAL},
	"railing": {"cat": "bar", "name": "Barandilla", "size": Vector3(3, 1.0, 0.1), "min": Vector3(1, 0.5, 0.08), "max": Vector3(15, 1.5, 0.15), "axes": "xy", "mat": "steel", "mats": METAL},
	"stairs": {"cat": "ramp", "name": "Escalera", "size": Vector3(2, 1.6, 3), "min": Vector3(0.8, 0.3, 0.6), "max": Vector3(10, 8, 16), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"door": {"cat": "plat", "name": "Puerta", "size": Vector3(1.6, 2.6, 0.4), "min": Vector3(1.0, 2.0, 0.2), "max": Vector3(5, 5, 2), "axes": "xyz", "mat": "brutal", "mats": CONC},
	"window": {"cat": "plat", "name": "Ventana", "size": Vector3(3, 2.6, 0.35), "min": Vector3(1.6, 1.8, 0.2), "max": Vector3(8, 6, 2), "axes": "xyz", "mat": "brick", "mats": CONC},
	"arch_gate": {"cat": "plat", "name": "Arco", "size": Vector3(4, 4, 0.7), "min": Vector3(2, 2.5, 0.4), "max": Vector3(16, 12, 3), "axes": "xyz", "mat": "stucco_w", "mats": CONC},
	"ledge_wall": {"cat": "wall", "name": "Muro con cornisa", "size": Vector3(4, 3.2, 0.5), "min": Vector3(1.5, 1.8, 0.3), "max": Vector3(20, 10, 2), "axes": "xyz", "mat": "brick", "mats": CONC},
	"corner_wall": {"cat": "wall", "name": "Esquina en L", "size": Vector3(3, 3, 3), "min": Vector3(1.2, 1.5, 1.2), "max": Vector3(12, 10, 12), "axes": "xyz", "mat": "brutal_w", "mats": CONC},
	"roof_slope": {"cat": "ramp", "name": "Tejado inclinado", "size": Vector3(4, 2.2, 4), "min": Vector3(1.5, 0.6, 1.5), "max": Vector3(20, 8, 20), "axes": "xyz", "mat": "stucco_o", "mats": CONC},
	"tunnel": {"cat": "plat", "name": "Túnel", "size": Vector3(3, 2.6, 6), "min": Vector3(1.6, 1.4, 1), "max": Vector3(10, 6, 30), "axes": "xyz", "mat": "concrete_d", "mats": CONC},
	# ---------------------------------------------------------------- plataformas
	"platform": {"cat": "plat", "name": "Plataforma", "size": Vector3(3, 0.5, 3), "min": Vector3(0.5, 0.1, 0.5), "max": Vector3(40, 6, 40), "axes": "xyz", "mat": "arena_deck", "mats": DECK},
	"block": {"cat": "terr", "name": "Bloque", "size": Vector3(1, 1, 1), "min": Vector3(0.3, 0.2, 0.3), "max": Vector3(20, 20, 20), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"ramp": {"cat": "ramp", "name": "Rampa", "size": Vector3(2, 1, 3), "min": Vector3(0.6, 0.2, 0.6), "max": Vector3(12, 6, 20), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"step": {"cat": "ramp", "name": "Escalón", "size": Vector3(2, 0.3, 0.8), "min": Vector3(0.4, 0.1, 0.3), "max": Vector3(10, 1, 4), "axes": "xyz", "mat": "concrete", "mats": CONC},
	"walkway": {"cat": "plat", "name": "Pasarela", "size": Vector3(1.2, 0.2, 6), "min": Vector3(0.4, 0.1, 1), "max": Vector3(4, 1, 30), "axes": "xyz", "mat": "grating", "mats": DECK},
	"bridge": {"cat": "plat", "name": "Puente", "size": Vector3(2.4, 1.3, 8), "min": Vector3(1.2, 0.8, 2), "max": Vector3(8, 3, 40), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + ["grating", "concrete"]},
	"scaffold": {"cat": "plat", "name": "Estructura metálica", "size": Vector3(2.5, 3, 2.5), "min": Vector3(1, 1, 1), "max": Vector3(10, 15, 10), "axes": "xyz", "mat": "metal_y", "mats": METAL},
	"rooftop": {"cat": "terr", "name": "Azotea", "size": Vector3(8, 4, 8), "min": Vector3(3, 1.5, 3), "max": Vector3(30, 20, 30), "axes": "xyz", "mat": "facade_w", "mats": ["facade_w", "facade_o", "facade_t", "facade_b", "facade_mint", "facade_coral", "facade_sky", "brick", "brutal"]},
	"quarter_pipe": {"cat": "ramp", "name": "Cuarto de tubo", "size": Vector3(3, 2, 2.5), "min": Vector3(1, 0.8, 1), "max": Vector3(12, 5, 6), "axes": "xyz", "mat": "arena_deck", "mats": DECK + CONC},
	"hanging": {"cat": "plat", "name": "Plataforma suspendida", "size": Vector3(2.5, 0.3, 2.5), "min": Vector3(1, 0.15, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + ["grating", "steel"], "cfg": {"rope": 4.0}},
	# ---------------------------------------------------------------- parkour
	"bar": {"cat": "bar", "name": "Barra", "size": Vector3(2.4, 2.1, 0.1), "min": Vector3(1, 1.5, 0.1), "max": Vector3(6, 3.5, 0.1), "axes": "xy", "mat": "steel", "mats": METAL},
	"bars_double": {"cat": "bar", "name": "Barras dobles", "size": Vector3(2.4, 2.4, 2.2), "min": Vector3(1, 1.8, 1.4), "max": Vector3(6, 3.5, 4), "axes": "xyz", "mat": "steel", "mats": METAL},
	"precision_rail": {"cat": "bar", "name": "Barandilla de saltos", "size": Vector3(3, 0.8, 0.1), "min": Vector3(1, 0.3, 0.1), "max": Vector3(12, 2, 0.1), "axes": "xy", "mat": "steel", "mats": METAL},
	"wallrun": {"cat": "wall", "name": "Muro de wall run", "size": Vector3(8, 3.5, 0.5), "min": Vector3(3, 2, 0.3), "max": Vector3(30, 8, 2), "axes": "xyz", "mat": "brutal_w", "mats": CONC},
	"precision_wall": {"cat": "wall", "name": "Muro de precisión", "size": Vector3(0.3, 1.2, 3), "min": Vector3(0.15, 0.3, 0.5), "max": Vector3(1, 4, 15), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"kong_box": {"cat": "ramp", "name": "Obstáculo de kong", "size": Vector3(1.8, 1.0, 1.6), "min": Vector3(0.8, 0.6, 0.6), "max": Vector3(6, 1.6, 4), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + CONC},
	"vault_box": {"cat": "ramp", "name": "Obstáculo de vault", "size": Vector3(2.0, 0.95, 0.5), "min": Vector3(0.8, 0.5, 0.25), "max": Vector3(8, 1.4, 1.5), "axes": "xyz", "mat": "arena_conc", "mats": CONC + WOOD},
	"tumble_track": {"cat": "terr", "name": "Pista de rondadas", "size": Vector3(2, 0.12, 10), "min": Vector3(1, 0.05, 3), "max": Vector3(4, 0.5, 30), "axes": "xyz", "mat": "mat_blue", "mats": PADS},
	"trick_floor": {"cat": "terr", "name": "Superficie de tricking", "size": Vector3(8, 0.1, 8), "min": Vector3(2, 0.05, 2), "max": Vector3(30, 0.5, 30), "axes": "xyz", "mat": "grass", "mats": ["grass", "mat_grey", "mat_blue", "gym_floor", "sand"]},
	"landing": {"cat": "terr", "name": "Zona de aterrizaje", "size": Vector3(3, 0.45, 3), "min": Vector3(1, 0.15, 1), "max": Vector3(10, 1.5, 10), "axes": "xyz", "mat": "mat_red", "mats": PADS},
	"post": {"cat": "bar", "name": "Poste de precisión", "size": Vector3(0.35, 1.2, 0.35), "min": Vector3(0.2, 0.3, 0.2), "max": Vector3(1.5, 6, 1.5), "axes": "xyz", "mat": "arena_conc", "mats": CONC + METAL},
	"monkey_bars": {"cat": "bar", "name": "Pasamanos", "size": Vector3(1.0, 2.4, 5), "min": Vector3(0.6, 1.8, 2), "max": Vector3(2, 3.5, 16), "axes": "xyz", "mat": "steel", "mats": METAL},
	"beam": {"cat": "bar", "name": "Viga de equilibrio", "size": Vector3(0.2, 1.2, 6), "min": Vector3(0.1, 0.2, 1.5), "max": Vector3(0.6, 6, 30), "axes": "xyz", "mat": "arena_wood", "mats": WOOD + METAL},
	"step_posts": {"cat": "bar", "name": "Pilotes escalonados", "size": Vector3(0.5, 2.0, 6), "min": Vector3(0.3, 0.6, 2), "max": Vector3(1.5, 8, 24), "axes": "xyz", "mat": "arena_conc", "mats": CONC + METAL},
	"trampoline": {"cat": "prop", "name": "Cama elástica", "size": Vector3(3, 0.6, 3), "min": Vector3(1.6, 0.3, 1.6), "max": Vector3(8, 1.2, 12), "axes": "xyz", "mat": "mat_red", "mats": PADS, "fn": "tramp"},
	# ---------------------------------------------------------------- mecanismos
	"mover": {"cat": "dyn", "name": "Plataforma móvil", "size": Vector3(2.4, 0.4, 2.4), "min": Vector3(1, 0.2, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "sport_blue", "mats": DECK, "dyn": "slide", "cfg": {"dist": 4.0, "period": 4.0, "axis": "x", "phase": 0.0}},
	"lift": {"cat": "dyn", "name": "Ascensor", "size": Vector3(2.4, 0.4, 2.4), "min": Vector3(1, 0.2, 1), "max": Vector3(8, 1, 8), "axes": "xyz", "mat": "sport_yellow", "mats": DECK, "dyn": "lift", "cfg": {"dist": 3.0, "period": 5.0, "phase": 0.0}},
	"spinner": {"cat": "dyn", "name": "Barra giratoria", "size": Vector3(8, 1.0, 8), "min": Vector3(3, 0.5, 3), "max": Vector3(16, 2.5, 16), "axes": "xy", "mat": "sport_orange", "mats": METAL, "dyn": "spin", "cfg": {"speed": 0.35, "phase": 0.0}},
	"pendulum": {"cat": "dyn", "name": "Péndulo", "size": Vector3(1.0, 5.0, 6), "min": Vector3(0.6, 3, 2), "max": Vector3(2.5, 12, 16), "axes": "yz", "mat": "sport_orange", "mats": METAL, "dyn": "pend", "cfg": {"angle": 55.0, "period": 3.2, "phase": 0.0}},
	"swinger": {"cat": "dyn", "name": "Obstáculo oscilante", "size": Vector3(2.5, 1.4, 0.5), "min": Vector3(1, 0.6, 0.3), "max": Vector3(6, 3, 1.5), "axes": "xyz", "mat": "sport_yellow", "mats": METAL + PADS, "dyn": "sweep", "cfg": {"dist": 3.0, "period": 2.6, "phase": 0.0}},
	"vanish": {"cat": "dyn", "name": "Plataforma que desaparece", "size": Vector3(2, 0.3, 2), "min": Vector3(0.8, 0.15, 0.8), "max": Vector3(6, 1, 6), "axes": "xyz", "mat": "glass_w", "mats": ["glass_w", "sport_yellow", "arena_deck", "neon_cyan"], "dyn": "vanish", "cfg": {"on": 2.5, "off": 1.5, "phase": 0.0}},
	"roller": {"cat": "dyn", "name": "Rodillo giratorio", "size": Vector3(3, 1.2, 1.2), "min": Vector3(1, 0.6, 0.6), "max": Vector3(10, 3, 3), "axes": "xyz", "mat": "sport_orange", "mats": PADS + METAL, "dyn": "roll", "cfg": {"speed": 0.6, "phase": 0.0}},
	# ---------------------------------------------------------------- entorno
	"building": {"cat": "deco", "name": "Edificio", "size": Vector3(8, 10, 8), "min": Vector3(3, 3, 3), "max": Vector3(40, 60, 40), "axes": "xyz", "mat": "facade_w", "mats": ["facade_w", "facade_o", "facade_t", "facade_b", "facade_mint", "facade_coral", "facade_sky", "neon_facade", "tower_glass", "brutal"]},
	"container": {"cat": "plat", "name": "Contenedor", "size": Vector3(2.44, 2.6, 6.1), "min": Vector3(2.44, 2.6, 3.0), "max": Vector3(2.44, 2.6, 12.2), "axes": "z", "mat": "cont_b", "mats": ["cont_b", "cont_r", "cont_g", "cont_w", "metal_r"]},
	"tree": {"cat": "deco", "name": "Árbol", "size": Vector3(4, 6, 4), "min": Vector3(1.5, 2, 1.5), "max": Vector3(12, 18, 12), "axes": "xyz", "mat": "foliage", "mats": ["foliage", "pine", "jungle_leaf", "jungle_leaf_l"]},
	"rock": {"cat": "terr", "name": "Roca", "size": Vector3(3, 1.8, 2.5), "min": Vector3(0.5, 0.3, 0.5), "max": Vector3(20, 12, 20), "axes": "xyz", "mat": "rock", "mats": ["rock", "rock_d", "moss"]},
	"bush": {"cat": "deco", "name": "Vegetación", "size": Vector3(2, 1.2, 2), "min": Vector3(0.6, 0.4, 0.6), "max": Vector3(8, 4, 8), "axes": "xyz", "mat": "foliage", "mats": ["foliage", "jungle_leaf", "jungle_leaf_l", "moss"]},
	"lamp": {"cat": "deco", "name": "Farola", "size": Vector3(0.4, 4.5, 0.4), "min": Vector3(0.3, 2.5, 0.3), "max": Vector3(0.6, 9, 0.6), "axes": "y", "mat": "graphite", "mats": METAL, "light": true},
	"bench": {"cat": "deco", "name": "Banco", "size": Vector3(1.8, 0.45, 0.5), "min": Vector3(1, 0.4, 0.4), "max": Vector3(5, 0.6, 1), "axes": "x", "mat": "arena_wood", "mats": WOOD + ["concrete"]},
	"planter": {"cat": "deco", "name": "Jardinera", "size": Vector3(2.5, 0.7, 1.2), "min": Vector3(0.8, 0.4, 0.8), "max": Vector3(10, 1.5, 6), "axes": "xyz", "mat": "arena_conc", "mats": CONC},
	"barrier": {"cat": "ramp", "name": "Barrera de hormigón", "size": Vector3(3, 0.9, 0.6), "min": Vector3(1, 0.6, 0.4), "max": Vector3(6, 1.2, 0.8), "axes": "x", "mat": "concrete", "mats": CONC},
	"crates": {"cat": "deco", "name": "Palés y cajas", "size": Vector3(1.2, 1.2, 1.2), "min": Vector3(0.6, 0.4, 0.6), "max": Vector3(4, 4, 4), "axes": "xyz", "mat": "wood", "mats": WOOD},
	"pipes": {"cat": "deco", "name": "Tuberías industriales", "size": Vector3(6, 1.2, 1.4), "min": Vector3(2, 0.5, 0.8), "max": Vector3(20, 4, 3), "axes": "xyz", "mat": "metal_r", "mats": METAL},
	"billboard": {"cat": "deco", "name": "Cartel luminoso", "size": Vector3(4, 4.5, 0.3), "min": Vector3(2, 2.5, 0.2), "max": Vector3(12, 12, 0.6), "axes": "xy", "mat": "neon_pink", "mats": ["neon_pink", "neon_cyan", "neon_amber", "neon_violet"]},
	"palm": {"cat": "deco", "name": "Palmera", "size": Vector3(3, 7, 3), "min": Vector3(1.5, 3, 1.5), "max": Vector3(8, 16, 8), "axes": "xyz", "mat": "jungle_leaf", "mats": ["jungle_leaf", "jungle_leaf_l", "foliage"]},
	"ac_unit": {"cat": "deco", "name": "Aire acondicionado", "size": Vector3(1.4, 1.0, 0.9), "min": Vector3(0.8, 0.6, 0.6), "max": Vector3(4, 2.5, 3), "axes": "xyz", "mat": "stucco_w", "mats": ["stucco_w", "metal", "graphite", "steel"]},
	"water_tank": {"cat": "deco", "name": "Depósito de agua", "size": Vector3(2.4, 3.6, 2.4), "min": Vector3(1.2, 2, 1.2), "max": Vector3(6, 8, 6), "axes": "xy", "mat": "arena_wood_d", "mats": WOOD + METAL},
	"dumpster": {"cat": "deco", "name": "Contenedor de basura", "size": Vector3(1.9, 1.3, 1.1), "min": Vector3(1.2, 1.0, 0.8), "max": Vector3(3, 1.6, 1.6), "axes": "xyz", "mat": "cont_g", "mats": ["cont_g", "cont_b", "cont_r", "graphite"]},
	"cones": {"cat": "deco", "name": "Conos", "size": Vector3(2.4, 0.7, 0.4), "min": Vector3(0.4, 0.4, 0.3), "max": Vector3(12, 1.0, 0.6), "axes": "xy", "mat": "sport_orange", "mats": ["sport_orange", "sport_yellow", "sport_blue"]},
	"flag": {"cat": "deco", "name": "Bandera", "size": Vector3(1.6, 5, 0.1), "min": Vector3(0.8, 2.5, 0.1), "max": Vector3(4, 12, 0.1), "axes": "xy", "mat": "sport_blue", "mats": ["sport_blue", "sport_yellow", "sport_orange", "neon_pink", "neon_cyan"]},
	"bollards": {"cat": "deco", "name": "Bolardos", "size": Vector3(4, 0.9, 0.3), "min": Vector3(0.3, 0.5, 0.2), "max": Vector3(20, 1.4, 0.6), "axes": "xy", "mat": "graphite", "mats": METAL + CONC},
	# ---------------------------------------------------------------- funcionales
	"start": {"cat": "fn", "name": "Inicio", "size": Vector3(3, 0.25, 3), "min": Vector3(2, 0.1, 2), "max": Vector3(8, 1, 8), "axes": "xz", "mat": "sport_blue", "mats": DECK, "fn": "start"},
	"finish": {"cat": "fn", "name": "Meta", "size": Vector3(4, 3.6, 1.2), "min": Vector3(2, 2.6, 1), "max": Vector3(12, 6, 3), "axes": "xy", "mat": "sport_yellow", "mats": METAL, "fn": "finish"},
	"checkpoint": {"cat": "fn", "emit": true, "name": "Checkpoint", "size": Vector3(3, 2.6, 1.0), "min": Vector3(1.5, 2.2, 1), "max": Vector3(10, 5, 3), "axes": "xy", "mat": "neon_cyan", "mats": ["neon_cyan", "neon_amber", "neon_pink", "neon_violet"], "fn": "cp", "cfg": {"n": 1}},
	"spawn": {"cat": "fn", "name": "Punto de reaparición", "size": Vector3(1.4, 0.15, 1.4), "min": Vector3(1, 0.1, 1), "max": Vector3(3, 0.5, 3), "axes": "", "mat": "neon_violet", "mats": ["neon_violet", "neon_cyan", "neon_amber"], "fn": "spawn"},
	"clock": {"cat": "fn", "name": "Cronómetro", "size": Vector3(2.4, 3.2, 0.3), "min": Vector3(1.5, 2, 0.2), "max": Vector3(8, 10, 1), "axes": "xy", "mat": "graphite", "mats": METAL, "fn": "clock"},
	"trigger": {"cat": "fn", "name": "Zona de activación", "size": Vector3(3, 2.5, 3), "min": Vector3(0.5, 0.5, 0.5), "max": Vector3(30, 20, 30), "axes": "xyz", "mat": "neon_cyan", "mats": ["neon_cyan"], "fn": "trigger", "cfg": {"action": "boost"}},
}

## Acciones de la zona de activación
const TRIGGER_ACTIONS := [["boost", "IMPULSO"], ["respawn", "CAÍDA (REAPARECER)"], ["start_timer", "INICIAR TIEMPO"], ["stop_timer", "PARAR TIEMPO"]]

## Ajustes editables de los mecanismos: [clave, etiqueta, paso, mínimo, máximo]
const BASE_FIELDS := {
	"slide": [["dist", "RECORRIDO m", 0.5, 0.5, 20.0], ["period", "CICLO s", 0.25, 1.0, 20.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"lift": [["dist", "SUBIDA m", 0.5, 0.5, 15.0], ["period", "CICLO s", 0.25, 1.0, 20.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"spin": [["speed", "VUELTAS/s", 0.05, 0.05, 1.5], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"pend": [["angle", "AMPLITUD °", 5.0, 10.0, 85.0], ["period", "CICLO s", 0.25, 1.0, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"sweep": [["dist", "RECORRIDO m", 0.5, 0.5, 12.0], ["period", "CICLO s", 0.25, 1.0, 12.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"vanish": [["on", "VISIBLE s", 0.25, 0.5, 10.0], ["off", "OCULTA s", 0.25, 0.5, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"roll": [["speed", "VUELTAS/s", 0.05, 0.05, 2.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
}

## Biblioteca completa: las piezas de aquí y las que tienen comportamiento (CreatorParts)
static var ITEMS: Dictionary = _merge(BASE, CreatorParts.ITEMS)
static var CFG_FIELDS: Dictionary = _merge(BASE_FIELDS, CreatorParts.FIELDS)

static func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	out.merge(b)
	return out

## Mecanismos de siempre que también obedecen a una señal
const LINKABLE := ["slide", "lift", "spin", "pend", "sweep", "vanish", "roll"]

static func can_emit(t: String) -> bool:
	return bool(info(t).get("emit", false))

static func can_receive(t: String) -> bool:
	var d := info(t)
	return bool(d.get("sig", false)) or String(d.get("dyn", "")) in LINKABLE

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
		"door":
			return AABB(Vector3(-s.x * 0.5 - 0.28, 0, -s.z * 0.5 - 0.12), Vector3(s.x + 0.56, s.y * 2.0 + 0.4, s.z + 0.24))
	if t == "hanging":
		var rope := float(cfg.get("rope", 4.0))
		return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s + Vector3(0, rope, 0))
	return AABB(Vector3(-s.x * 0.5, 0, -s.z * 0.5), s)

# ================================================================== construcción

## Construye la pieza (parte fija) en `kit` (coordenadas locales de la pieza). Las partes que se
## mueven las construye CreatorWorld en su propio nodo con build_moving().
static func build(kit: WorldKit, t: String, s: Vector3, m: String, cfg: Dictionary, node: Node3D, editor := false) -> void:
	if CreatorParts.has(t):
		CreatorParts.build(kit, t, s, m, cfg, node)
		return
	_detail(kit, t, s, m, cfg)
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
		"ledge_wall":
			# muro con cornisa saliente arriba (colgarse y desplazarse) y repisa a media altura
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(0, s.y - 0.09, 0), Vector3(s.x + 0.1, 0.18, s.z + 0.36), "arena_conc_d", 0.0, true, 0.03)
			if s.y > 2.6:
				kit.bevel_box(Vector3(0, s.y * 0.48, -hz - 0.1), Vector3(s.x, 0.12, 0.2), "arena_conc_d", 0.0, true, 0.02)
			# hiladas de ladrillo marcadas
			var yb := 0.3
			while yb < s.y - 0.3:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0, yb, side * (hz + 0.004)), Vector3(s.x - 0.02, 0.018, 0.01), "arena_conc_d", 0.0, false)
				yb += 0.45
		"corner_wall":
			# dos muros en L (esquina para tic-tac y saltos de pared a pared)
			var t2 := clampf(minf(s.x, s.z) * 0.12, 0.25, 0.5)
			kit.bevel_box(Vector3(0, s.y * 0.5, -hz + t2 * 0.5), Vector3(s.x, s.y, t2), m, 0.0, true, 0.03)
			kit.bevel_box(Vector3(-hx + t2 * 0.5, s.y * 0.5, t2 * 0.5), Vector3(t2, s.y, s.z - t2), m, 0.0, true, 0.03)
			kit.box(Vector3(0, s.y + 0.03, -hz + t2 * 0.5), Vector3(s.x + 0.04, 0.06, t2 + 0.06), "metal", 0.0, false)
			kit.box(Vector3(-hx + t2 * 0.5, s.y + 0.03, t2 * 0.5), Vector3(t2 + 0.06, 0.06, s.z - t2), "metal", 0.0, false)
			# marcas de pie para el tic-tac
			for i in 3:
				kit.box(Vector3(-hx + 0.6 + i * 0.7, 0.9 + i * 0.35, -hz + t2 + 0.006), Vector3(0.3, 0.06, 0.012), "sport_yellow", 0.0, false)
		"roof_slope":
			# tejado a dos aguas sobre su base: se puede correr por los faldones y saltar desde la cumbrera
			var base := s.y * 0.35
			kit.bevel_box(Vector3(0, base * 0.5, 0), Vector3(s.x, base, s.z), m, 0.0, true, 0.03)
			var rise := s.y - base
			for side: float in [-1.0, 1.0]:
				var ang := atan2(rise, hz)
				var ln := Vector2(hz, rise).length() + 0.15
				kit.box_basis(Vector3(0, base + rise * 0.5, side * hz * 0.5), Vector3(s.x + 0.3, 0.16, ln), Basis(Vector3.RIGHT, side * ang), "terracotta", true)
			# relleno del hastial (dos tramos por lado)
			for i in 5:
				var y0 := rise * i / 5.0
				var y1 := rise * (i + 1) / 5.0
				kit.box(Vector3(0, base + (y0 + y1) * 0.5, 0), Vector3(s.x - 0.02, y1 - y0, maxf(s.z * (1.0 - (i + 1) / 5.0) - 0.02, 0.05)), m, 0.0, false)
			kit.box(Vector3(0, s.y + 0.04, 0), Vector3(s.x + 0.34, 0.12, 0.22), "graphite", 0.0, false)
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
		"rooftop":
			# bloque de edificio con azotea transitable: pretil bajo, salida de escalera, máquinas
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.05)
			kit.box(Vector3(0, s.y + 0.01, 0), Vector3(s.x - 0.3, 0.02, s.z - 0.3), "concrete_d", 0.0, false)
			var ph := 0.55
			kit.box(Vector3(0, s.y + ph * 0.5, -hz + 0.1), Vector3(s.x, ph, 0.2), "arena_conc_d", 0.0, true)
			kit.box(Vector3(0, s.y + ph * 0.5, hz - 0.1), Vector3(s.x, ph, 0.2), "arena_conc_d", 0.0, true)
			kit.box(Vector3(-hx + 0.1, s.y + ph * 0.5, 0), Vector3(0.2, ph, s.z - 0.4), "arena_conc_d", 0.0, true)
			kit.box(Vector3(hx - 0.1, s.y + ph * 0.5, 0), Vector3(0.2, ph, s.z - 0.4), "arena_conc_d", 0.0, true)
			if s.x >= 4.0 and s.z >= 4.0:
				kit.bevel_box(Vector3(-hx * 0.5, s.y + 1.2, hz * 0.45), Vector3(1.8, 2.4, 1.6), "arena_conc", 0.0, true, 0.03)
				kit.box(Vector3(-hx * 0.5, s.y + 1.0, hz * 0.45 - 0.81), Vector3(0.9, 2.0, 0.04), "graphite", 0.0, false)
				kit.bevel_box(Vector3(hx * 0.45, s.y + 0.45, -hz * 0.4), Vector3(1.4, 0.9, 1.0), "stucco_w", 0.0, true, 0.03)
				kit.cyl(Vector3(hx * 0.45, s.y + 0.91, -hz * 0.4), 0.36, 0.03, "graphite", false, Basis(), 14)
			# franjas de ventanas en las fachadas
			var fy := 1.4
			while fy < s.y - 0.6:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0, fy, side * (hz + 0.01)), Vector3(s.x - 0.8, 0.9, 0.02), "glass_w", 0.0, false)
					kit.box(Vector3(side * (hx + 0.01), fy, 0), Vector3(0.02, 0.9, s.z - 0.8), "glass_w", 0.0, false)
				fy += 2.6
		"quarter_pipe":
			# curva cóncava que sube hasta vertical (correr y saltar hacia arriba), con plataforma
			var segs2 := 8
			var r4 := minf(s.y, s.z)
			for i in segs2:
				var a0 := PI * 0.5 * i / segs2
				var a1 := PI * 0.5 * (i + 1) / segs2
				var p0 := Vector2(hz - r4 * sin(a0), r4 * (1.0 - cos(a0)))
				var p1 := Vector2(hz - r4 * sin(a1), r4 * (1.0 - cos(a1)))
				var mid := (p0 + p1) * 0.5
				var ln := p0.distance_to(p1) + 0.03
				var ang := atan2(p1.y - p0.y, p0.x - p1.x)
				kit.box_basis(Vector3(0, mid.y, mid.x), Vector3(s.x, 0.12, ln), Basis(Vector3.RIGHT, ang), m, true)
			# relleno de la estructura y cubierta superior
			var back := hz - r4
			kit.box(Vector3(0, s.y * 0.5, (back - hz) * 0.5 if back > -hz else -hz), Vector3(s.x, s.y, maxf(back + hz, 0.2)), "arena_conc_d", 0.0, true)
			kit.box(Vector3(0, s.y + 0.02, back - 0.05), Vector3(s.x + 0.06, 0.05, 0.1), "metal", 0.0, false)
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
		"monkey_bars":
			# escalera horizontal: dos largueros y peldaños cada 0,4 m (agarre de barra), patas
			var top2 := s.y
			for cx: float in [-1.0, 1.0]:
				kit.pipe(Vector3(cx * hx, top2, -hz), Vector3(cx * hx, top2, hz), 0.035, m, false)
				for cz: float in [-1.0, 1.0]:
					kit.cyl(Vector3(cx * hx, top2 * 0.5, cz * hz), 0.05, top2, "graphite", true, Basis(), 10)
					kit.box(Vector3(cx * hx, 0.03, cz * hz), Vector3(0.26, 0.06, 0.26), "steel", 0.0, false)
			var zr := -hz + 0.3
			while zr < hz - 0.2:
				kit.pipe(Vector3(-hx, top2, zr), Vector3(hx, top2, zr), 0.022, m, true)
				zr += 0.4
		"beam":
			# viga estrecha elevada sobre caballetes
			kit.bevel_box(Vector3(0, s.y - 0.06, 0), Vector3(s.x, 0.12, s.z), m, 0.0, true, minf(0.02, s.x * 0.1))
			var n7 := maxi(int(ceil(s.z / 3.0)), 1)
			for i in n7 + 1:
				var z := -hz + 0.2 + (s.z - 0.4) * i / n7
				if s.y > 0.25:
					kit.box(Vector3(0, (s.y - 0.12) * 0.5, z), Vector3(0.1, s.y - 0.12, 0.1), "graphite", 0.0, true)
					kit.box(Vector3(0, 0.03, z), Vector3(0.7, 0.06, 0.25), "graphite", 0.0, false)
		"step_posts":
			# fila de pilotes que suben de altura (saltos de precisión en escalera)
			var cnt := maxi(int(round(s.z / 1.5)), 2)
			for i in cnt:
				var z := hz - (i + 0.5) * s.z / cnt
				var h := s.y * (0.35 + 0.65 * float(i) / float(cnt - 1))
				kit.bevel_box(Vector3(0, h * 0.5, z), Vector3(s.x, h, s.x), m, 0.0, true, 0.025)
				kit.box(Vector3(0, h + 0.01, z), Vector3(s.x * 0.8, 0.02, s.x * 0.8), "sport_yellow", 0.0, false)
		"trampoline":
			# marco acolchado y lona negra a ras (rebote al jugar)
			var fw := 0.35
			kit.box(Vector3(0, (s.y - 0.06) * 0.5, 0), Vector3(s.x, s.y - 0.06, s.z), "graphite", 0.0, true)
			for e in [[0, hz - fw * 0.5, s.x, fw], [0, -hz + fw * 0.5, s.x, fw], [hx - fw * 0.5, 0, fw, s.z - fw * 2.0], [-hx + fw * 0.5, 0, fw, s.z - fw * 2.0]]:
				kit.box(Vector3(e[0], s.y - 0.03, e[1]), Vector3(e[2], 0.06, e[3]), m, 0.0, false)
			kit.box(Vector3(0, s.y - 0.055, 0), Vector3(s.x - fw * 2.0 + 0.02, 0.01, s.z - fw * 2.0 + 0.02), "steel", 0.0, false)
			var bed := MeshInstance3D.new()
			bed.name = "TrampBed"
			var bm := BoxMesh.new()
			bm.size = Vector3(s.x - fw * 2.0 - 0.16, 0.04, s.z - fw * 2.0 - 0.16)
			bed.mesh = bm
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.05, 0.05, 0.07)
			bmat.roughness = 0.45
			bed.material_override = bmat
			bed.position = Vector3(0, s.y - 0.03, 0)
			node.add_child(bed)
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
		"palm":
			# tronco curvo que se estrecha y corona de hojas largas caídas
			var lean := s.x * 0.12
			var tp: Array = []
			var tr: Array = []
			for i in 7:
				var f := i / 6.0
				tp.append(Vector3(lean * f * f, s.y * 0.86 * f, 0))
				tr.append(lerpf(maxf(s.x * 0.06, 0.12), maxf(s.x * 0.035, 0.07), f))
			kit.tube(tp, tr, "bark", 8)
			kit.collider(Vector3(0, s.y * 0.4, 0), Vector3(0.3, s.y * 0.8, 0.3))
			var crown: Vector3 = tp[6]
			for i in 12:
				var a := TAU * i / 12.0 + 0.3
				var dir := Vector3(cos(a), 0, sin(a))
				var ln2 := s.x * (0.62 if i % 2 == 0 else 0.5)
				var up := 0.06 if i % 2 == 0 else 0.12
				var lp: Array = [crown, crown + dir * ln2 * 0.35 + Vector3.UP * s.y * up, crown + dir * ln2 * 0.75 + Vector3.UP * s.y * up * 0.3, crown + dir * ln2 + Vector3.DOWN * s.y * 0.12]
				kit.tube(lp, [0.12, 0.32, 0.24, 0.03], m, 5)
			kit.blob(crown, Vector3(0.35, 0.3, 0.35), "bark", 2.0, 0.2, 5, 8)
		"ac_unit":
			kit.bevel_box(Vector3(0, s.y * 0.5 + 0.06, 0), Vector3(s.x, s.y - 0.12, s.z), m, 0.0, true, 0.03)
			for side: float in [-1.0, 1.0]:
				var fr := minf(s.y, s.x) * 0.32
				kit.box(Vector3(-s.x * 0.18, s.y * 0.5 + 0.06, side * (hz + 0.005)), Vector3(fr * 2.0, fr * 2.0, 0.02), "graphite", 0.0, false)
				kit.cyl(Vector3(-s.x * 0.18, s.y * 0.5 + 0.06, side * (hz + 0.03)), 0.06, 0.03, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 10)
				var gx := s.x * 0.18
				while gx < hx - 0.08:
					kit.box(Vector3(gx, s.y * 0.5 + 0.06, side * (hz + 0.01)), Vector3(0.025, s.y - 0.3, 0.02), "graphite", 0.0, false)
					gx += 0.07
			for cx: float in [-1.0, 1.0]:
				kit.box(Vector3(cx * (hx - 0.12), 0.03, 0), Vector3(0.1, 0.06, s.z + 0.1), "graphite", 0.0, false)
		"water_tank":
			# depósito sobre torre de patas (tipo azotea de ciudad)
			var leg := s.y * 0.38
			var r5 := minf(s.x, s.z) * 0.5
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					kit.box(Vector3(cx * r5 * 0.65, leg * 0.5, cz * r5 * 0.65), Vector3(0.14, leg, 0.14), "graphite", 0.0, true)
			kit.box(Vector3(0, leg + 0.05, 0), Vector3(r5 * 1.8, 0.1, r5 * 1.8), "graphite", 0.0, true)
			kit.cyl(Vector3(0, leg + 0.1 + (s.y - leg - 0.6) * 0.5, 0), r5, s.y - leg - 0.6, m, true, Basis(), 16)
			for i in 3:
				kit.cyl(Vector3(0, leg + 0.4 + i * (s.y - leg - 1.2) * 0.5, 0), r5 + 0.02, 0.05, "steel", false, Basis(), 16)
			kit.blob(Vector3(0, s.y - 0.45, 0), Vector3(r5 * 1.05, 0.5, r5 * 1.05), "graphite", 0.0, 0.0, 5, 16)
		"dumpster":
			kit.bevel_box(Vector3(0, s.y * 0.45 + 0.12, 0), Vector3(s.x, s.y * 0.9 - 0.12, s.z), m, 0.0, true, 0.03)
			kit.box_basis(Vector3(0, s.y - 0.02, 0.04), Vector3(s.x + 0.04, 0.05, s.z + 0.08), Basis(Vector3.RIGHT, -0.08), "graphite", true)
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					kit.cyl(Vector3(cx * (hx - 0.15), 0.06, cz * (hz - 0.12)), 0.06, 0.05, "graphite", false, Basis(Vector3.FORWARD, PI * 0.5), 8)
		"cones":
			var nc := maxi(int(round(s.x / 0.8)), 1)
			for i in nc:
				var x := -hx + (i + 0.5) * s.x / nc
				kit.box(Vector3(x, 0.02, 0), Vector3(0.34, 0.04, 0.34), "graphite", 0.0, false)
				kit.tube([Vector3(x, 0.04, 0), Vector3(x, s.y, 0)], [0.14, 0.025], m, 10)
				kit.cyl(Vector3(x, s.y * 0.55, 0), 0.085, 0.1, "stucco_w", false, Basis(), 10)
			kit.collider(Vector3(0, s.y * 0.5, 0), Vector3(s.x, s.y, maxf(s.z, 0.3)))
		"flag":
			kit.cyl(Vector3(0, s.y * 0.5, 0), 0.05, s.y, "steel", true, Basis(), 8)
			kit.box(Vector3(0, 0.08, 0), Vector3(0.4, 0.16, 0.4), "arena_conc_d", 0.0, false)
			var fh := minf(s.y * 0.3, s.x * 0.65)
			# tela ondulada (tres paños)
			for i in 3:
				var w2 := s.x / 3.0
				kit.box_basis(Vector3(0.05 + w2 * (i + 0.5), s.y - 0.2 - fh * 0.5, sin(i * 1.7) * 0.06), Vector3(w2 + 0.02, fh, 0.02), Basis(Vector3.UP, 0.25 * (1 if i % 2 else -1)), m, false)
		"bollards":
			var nb := maxi(int(round(s.x / 1.3)) + 1, 1)
			for i in nb:
				var x := -hx + (s.x * i / maxf(nb - 1, 1) if nb > 1 else hx)
				kit.cyl(Vector3(x, s.y * 0.5, 0), s.z * 0.5, s.y, m, true, Basis(), 12)
				kit.cyl(Vector3(x, s.y * 0.82, 0), s.z * 0.5 + 0.01, 0.06, "sport_yellow", false, Basis(), 12)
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

## Acabado de cada pieza: guías, bastidores, juntas, herrajes y remates. SOLO dibujo: nada de esto
## tiene colisión, así que la física y el comportamiento de los mapas ya creados no cambian.
static func _detail(kit: WorldKit, t: String, s: Vector3, m: String, cfg: Dictionary) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"mover":
			# dos carriles laterales con topes y patas; el carro rueda por ellos
			var along_x := String(cfg.get("axis", "x")) == "x"
			var b := Basis() if along_x else Basis(Vector3.UP, PI * 0.5)
			var hl := (hx if along_x else hz) + float(cfg.get("dist", 4.0)) * 0.5 + 0.12
			var hw := (hz if along_x else hx) + 0.17
			var ry := s.y * 0.5
			for side: float in [-1.0, 1.0]:
				kit.box_basis(b * Vector3(0, ry + 0.05, side * hw), Vector3(hl * 2.0, 0.03, 0.13), b, "steel", false)
				kit.box_basis(b * Vector3(0, ry - 0.05, side * hw), Vector3(hl * 2.0, 0.03, 0.13), b, "steel", false)
				kit.box_basis(b * Vector3(0, ry, side * (hw + 0.045)), Vector3(hl * 2.0, 0.08, 0.03), b, "steel", false)
				for e: float in [-1.0, 1.0]:
					kit.box_basis(b * Vector3(e * hl, ry * 0.5 + 0.05, side * hw), Vector3(0.12, ry + 0.14, 0.2), b, "graphite", false)
					kit.box_basis(b * Vector3(e * hl, 0.015, side * hw), Vector3(0.3, 0.03, 0.34), b, "graphite", false)
					kit.box_basis(b * Vector3(e * (hl + 0.002), ry + 0.15, side * hw), Vector3(0.14, 0.07, 0.22), b, "sport_yellow", false)
		"lift":
			var top := s.y + float(cfg.get("dist", 3.0)) + 0.4
			for cx: float in [-1.0, 1.0]:
				var x := cx * (hx + 0.12)
				kit.box(Vector3(x, 0.03, 0), Vector3(0.44, 0.06, 0.6), "graphite", 0.0, false)
				for e: float in [-1.0, 1.0]:
					kit.box(Vector3(x, top * 0.5, e * 0.1), Vector3(0.2, top, 0.03), "steel", 0.0, false)
					kit.pipe(Vector3(x, 0.06, e * 0.28), Vector3(x, 0.75, e * 0.08), 0.025, "graphite", false)
				# cremallera
				var y := 0.2
				while y < top - 0.1:
					kit.box(Vector3(x - cx * 0.075, y, 0), Vector3(0.03, 0.05, 0.1), "graphite", 0.0, false)
					y += 0.16
				kit.cyl(Vector3(x, top + 0.12, 0), 0.15, 0.09, "graphite", false, Basis(Vector3.RIGHT, PI * 0.5), 14)
			kit.box(Vector3(0, top + 0.16, 0), Vector3(0.7, 0.26, 0.32), "sport_orange", 0.0, false)
			for i in 4:
				kit.box(Vector3(-0.2 + i * 0.13, top + 0.16, -0.17), Vector3(0.05, 0.18, 0.02), "graphite", 0.0, false)
		"spinner":
			kit.cyl(Vector3(0, 0.02, 0), 0.8, 0.04, "graphite", false, Basis(), 20)
			for i in 8:
				var a := TAU * i / 8.0
				kit.cyl(Vector3(cos(a) * 0.68, 0.055, sin(a) * 0.68), 0.045, 0.04, "steel", false, Basis(), 6)
			for i in 4:
				var a := TAU * i / 4.0 + PI * 0.25
				kit.pipe(Vector3(cos(a) * 0.52, 0.14, sin(a) * 0.52), Vector3(cos(a) * 0.24, s.y * 0.55, sin(a) * 0.24), 0.04, "steel", false)
			kit.cyl(Vector3(0, s.y * 0.72, 0), 0.31, 0.1, "sport_yellow", false, Basis(), 16)
		"pendulum":
			# caballete en A completo: la pieza maciza lleva la colisión, estos son tirantes y herrajes
			for side: float in [-1.0, 1.0]:
				var foot := Vector3(0, 0, side * (hz - 0.3) - side * 0.0)
				for e: float in [-1.0, 1.0]:
					kit.pipe(Vector3(e * 0.9, 0.05, foot.z + side * 0.28), Vector3(0, s.y - 0.1, side * (hz - 0.45)), 0.06, "steel", false)
					kit.box(Vector3(e * 0.9, 0.025, foot.z + side * 0.28), Vector3(0.34, 0.05, 0.34), "graphite", 0.0, false)
				kit.pipe(Vector3(-0.55, s.y * 0.4, foot.z + side * 0.1), Vector3(0.55, s.y * 0.4, foot.z + side * 0.1), 0.04, "steel", false)
				kit.cyl(Vector3(0, s.y, side * (hz - 0.42)), 0.17, 0.16, "sport_yellow", false, Basis(Vector3.RIGHT, PI * 0.5), 14)
			kit.cyl(Vector3(0, s.y, 0), 0.16, 0.34, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 14)
		"swinger":
			var hl := hx + float(cfg.get("dist", 3.0)) * 0.5
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, 0.06, side * 0.17), Vector3(hl * 2.0, 0.06, 0.05), "steel", 0.0, false)
				kit.box(Vector3(side * hl, 0.14, 0), Vector3(0.12, 0.28, 0.5), "graphite", 0.0, false)
				kit.box(Vector3(side * (hl - 0.08), 0.18, 0), Vector3(0.08, 0.12, 0.3), "sport_orange", 0.0, false)
			var x := -hl + 0.4
			while x < hl:
				kit.box(Vector3(x, 0.02, 0), Vector3(0.12, 0.04, 0.6), "graphite", 0.0, false)
				x += 0.6
		"vanish":
			# cuatro emisores: marcan el sitio aunque la plataforma esté oculta
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					var p := Vector3(cx * (hx + 0.09), s.y * 0.5, cz * (hz + 0.09))
					kit.box(p, Vector3(0.16, s.y + 0.06, 0.16), "graphite", 0.0, false)
					kit.box(p + Vector3.UP * (s.y * 0.5 + 0.045), Vector3(0.1, 0.03, 0.1), "neon_cyan", 0.0, false)
		"roller":
			kit.box(Vector3(0, 0.04, 0), Vector3(s.x + 0.4, 0.08, 0.22), "graphite", 0.0, false)
			for side: float in [-1.0, 1.0]:
				var x := side * (hx + 0.12)
				kit.box(Vector3(x, 0.03, 0), Vector3(0.36, 0.06, maxf(s.z, 0.7)), "graphite", 0.0, false)
				for e: float in [-1.0, 1.0]:
					kit.pipe(Vector3(x, 0.06, e * maxf(hz - 0.08, 0.27)), Vector3(x, s.y * 0.5, e * 0.12), 0.035, "steel", false)
				kit.cyl(Vector3(x + side * 0.06, s.y * 0.5, 0), 0.17, 0.16, "sport_yellow", false, Basis(Vector3.BACK, PI * 0.5), 14)
			kit.box(Vector3(hx + 0.42, s.y * 0.5, 0), Vector3(0.4, 0.32, 0.32), "sport_blue", 0.0, false)
		"platform":
			if s.y >= 0.3 and s.x >= 1.0 and s.z >= 1.0:
				# zócalo retranqueado oscuro y juntas de los paneles laterales
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(0, 0.05, side * (hz + 0.004)), Vector3(s.x - 0.1, 0.1, 0.012), "graphite", 0.0, false)
					kit.box(Vector3(side * (hx + 0.004), 0.05, 0), Vector3(0.012, 0.1, s.z - 0.1), "graphite", 0.0, false)
				for cx: float in [-1.0, 1.0]:
					for cz: float in [-1.0, 1.0]:
						kit.box(Vector3(cx * (hx - 0.06), s.y * 0.5, cz * (hz - 0.06)), Vector3(0.14, s.y - 0.1, 0.14), "steel", 0.0, false)
		"walkway":
			var n := maxi(int(s.z / 1.2), 1)
			for i in n + 1:
				kit.box(Vector3(0, -0.02, -hz + 0.1 + (s.z - 0.2) * i / n), Vector3(s.x + 0.06, 0.08, 0.1), "graphite", 0.0, false)
		"scaffold":
			var levels := maxi(int(s.y / 1.5), 1)
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					var p := Vector3(cx * (hx - 0.05), 0, cz * (hz - 0.05))
					kit.box(p + Vector3.UP * 0.015, Vector3(0.24, 0.03, 0.24), "graphite", 0.0, false)
					for i in levels:
						kit.cyl(p + Vector3.UP * (s.y * (i + 1) / levels - 0.05), 0.075, 0.11, "graphite", false, Basis(), 10)
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, s.y - 0.05, side * (hz - 0.02)), Vector3(s.x, 0.12, 0.03), m, 0.0, false)
				kit.box(Vector3(side * (hx - 0.02), s.y - 0.05, 0), Vector3(0.03, 0.12, s.z), m, 0.0, false)
		"hanging":
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, s.y * 0.5, side * (hz + 0.02)), Vector3(s.x + 0.08, s.y * 0.6, 0.04), "steel", 0.0, false)
				kit.box(Vector3(side * (hx + 0.02), s.y * 0.5, 0), Vector3(0.04, s.y * 0.6, s.z), "steel", 0.0, false)
		"container":
			# puertas con barras de cierre, bisagras y cantoneras
			for e: float in [-0.75, -0.3, 0.3, 0.75]:
				kit.cyl(Vector3(e * hx, s.y * 0.5, -hz - 0.07), 0.025, s.y - 0.3, "steel", false, Basis(), 8)
				kit.box(Vector3(e * hx + 0.12, s.y * 0.42, -hz - 0.08), Vector3(0.28, 0.05, 0.03), "steel", 0.0, false)
			kit.box(Vector3(0, s.y * 0.5, -hz - 0.045), Vector3(0.03, s.y - 0.3, 0.02), "graphite", 0.0, false)
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					for y: float in [0.09, s.y - 0.09]:
						kit.box(Vector3(cx * (hx - 0.05), y, cz * (hz - 0.05)), Vector3(0.2, 0.2, 0.2), "graphite", 0.0, false)
		"bench":
			for i in 3:
				kit.box(Vector3(0, s.y + 0.001, -hz + s.z * (i + 1) / 4.0), Vector3(s.x - 0.02, 0.004, 0.02), "graphite", 0.0, false)
		"crates":
			var h1 := s.y * 0.55
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					kit.box(Vector3(cx * (hx - 0.04), h1 * 0.5, cz * (hz - 0.04)), Vector3(0.12, h1 + 0.02, 0.12), "arena_wood_d", 0.0, false)
			for side: float in [-1.0, 1.0]:
				for y: float in [0.06, h1 - 0.06]:
					kit.box(Vector3(0, y, side * (hz + 0.008)), Vector3(s.x, 0.1, 0.03), "arena_wood_d", 0.0, false)
					kit.box(Vector3(side * (hx + 0.008), y, 0), Vector3(0.03, 0.1, s.z), "arena_wood_d", 0.0, false)
		"tree":
			var th := s.y * 0.45
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				kit.tube([Vector3(0, th * 0.65, 0), Vector3(cos(a) * s.x * 0.16, th * 1.05, sin(a) * s.z * 0.16), Vector3(cos(a) * s.x * 0.26, th * 1.35, sin(a) * s.z * 0.26)], [s.x * 0.03, s.x * 0.022, s.x * 0.01], "bark", 6)
				kit.tube([Vector3(cos(a) * s.x * 0.11, -0.02, sin(a) * s.z * 0.11), Vector3(0, th * 0.25, 0)], [s.x * 0.015, s.x * 0.05], "bark", 6)
				kit.blob(Vector3(cos(a) * s.x * 0.3, th + s.y * (0.2 + 0.06 * (i % 2)), sin(a) * s.z * 0.3), Vector3(s.x * 0.22, s.y * 0.15, s.z * 0.22), m, i + 8.0, 0.4)
		"lamp":
			kit.cyl(Vector3(0, 0.34, 0), 0.12, 0.1, "steel", false, Basis(), 12)
			kit.pipe(Vector3(0, s.y - 0.7, 0), Vector3(0.45, s.y - 0.06, 0), 0.03, m, false)
			kit.box(Vector3(0.85, s.y, 0), Vector3(0.5, 0.1, 0.3), m, 0.0, false)
		"billboard":
			var bh := s.y * 0.5
			var cy := s.y - bh * 0.5
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, cy + side * bh * 0.5, 0), Vector3(s.x + 0.12, 0.1, s.z + 0.12), "steel", 0.0, false)
				kit.box(Vector3(side * hx, cy, 0), Vector3(0.1, bh, s.z + 0.12), "steel", 0.0, false)
				kit.box(Vector3(side * hx * 0.6, 0.04, 0), Vector3(0.5, 0.08, 0.6), "steel", 0.0, false)
				kit.pipe(Vector3(side * hx * 0.6, 0.1, 0.0), Vector3(-side * hx * 0.6, s.y - bh, 0.0), 0.03, "steel", false)
				kit.pipe(Vector3(side * hx * 0.5, s.y + 0.05, 0), Vector3(side * hx * 0.5, s.y + 0.2, -0.6), 0.025, "steel", false)
				kit.box(Vector3(side * hx * 0.5, s.y + 0.18, -0.65), Vector3(0.4, 0.08, 0.16), "graphite", 0.0, false)
		"water_tank":
			var r := minf(s.x, s.z) * 0.5
			kit.tube([Vector3(0, s.y - 0.52, 0), Vector3(0, s.y + 0.05, 0)], [r * 1.08, 0.08], "graphite", 18)
			var leg := s.y * 0.38
			for e: float in [-1.0, 1.0]:
				kit.pipe(Vector3(-r * 0.65, 0.1, e * r * 0.65), Vector3(r * 0.65, leg, e * r * 0.65), 0.03, "steel", false)
				kit.pipe(Vector3(e * r * 0.65, 0.1, -r * 0.65), Vector3(e * r * 0.65, leg, r * 0.65), 0.03, "steel", false)
		"dumpster":
			var x := -hx + 0.2
			while x < hx - 0.1:
				for side: float in [-1.0, 1.0]:
					kit.box(Vector3(x, s.y * 0.48, side * (hz + 0.02)), Vector3(0.07, s.y * 0.68, 0.05), m, 0.0, false)
				x += 0.3
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(side * (hx + 0.05), s.y * 0.6, 0), Vector3(0.1, 0.12, s.z * 0.6), "steel", 0.0, false)
		"bar", "bars_double":
			for side: float in [-1.0, 1.0]:
				for zz: float in ([0.0] if t == "bar" else [-hz, hz]):
					var hb := s.y if t == "bar" or zz < 0 else s.y - 0.5
					kit.cyl(Vector3(side * hx, hb, zz), 0.075, 0.13, "sport_yellow", false, Basis(), 12)
					kit.box(Vector3(side * hx, 0.03, zz), Vector3(0.34, 0.06, 0.34), "steel", 0.0, false)
		"beam":
			kit.box(Vector3(0, s.y - 0.13, 0), Vector3(s.x * 0.6, 0.06, s.z - 0.1), "graphite", 0.0, false)
		"building":
			# cornisa, puerta con marquesina y balcones
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, s.y - 0.12, side * (hz + 0.08)), Vector3(s.x + 0.3, 0.24, 0.18), "arena_conc", 0.0, false)
				kit.box(Vector3(side * (hx + 0.08), s.y - 0.12, 0), Vector3(0.18, 0.24, s.z), "arena_conc", 0.0, false)
			kit.box(Vector3(0, 1.15, -hz - 0.05), Vector3(1.7, 2.3, 0.08), "graphite", 0.0, false)
			kit.box(Vector3(0, 1.1, -hz - 0.1), Vector3(1.4, 2.0, 0.04), "steel", 0.0, false)
			kit.box(Vector3(0, 2.5, -hz - 0.5), Vector3(2.4, 0.12, 1.0), "arena_conc_d", 0.0, false)
			var y := 5.6
			while y < s.y - 1.8:
				for e: float in ([-0.5, 0.5] if s.x > 6.0 else [0.0]):
					var c := Vector3(e * hx, y, -hz - 0.45)
					kit.box(c, Vector3(1.9, 0.12, 0.9), "arena_conc", 0.0, false)
					kit.box(c + Vector3(0, 0.95, -0.42), Vector3(1.9, 0.05, 0.05), "graphite", 0.0, false)
					for i in 9:
						kit.box(c + Vector3(-0.9 + i * 0.225, 0.5, -0.42), Vector3(0.025, 0.9, 0.025), "graphite", 0.0, false)
				y += 3.2

## Partes que se mueven (CreatorWorld las anima). Devuelve la caja de colisión (o null si no hay).
static func build_moving(kit: WorldKit, t: String, s: Vector3, m: String, _cfg: Dictionary) -> Array:
	if CreatorParts.has(t):
		return CreatorParts.build_moving(kit, t, s, m, _cfg)
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"mover", "lift", "vanish":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, false, minf(0.05, s.y * 0.2))
			for side: float in [-1.0, 1.0]:
				kit.box(Vector3(0, s.y * 0.5, side * (hz + 0.01)), Vector3(s.x, s.y * 0.6, 0.02), "hazard" if t != "vanish" else "neon_cyan", 0.0, false)
				if t == "mover":
					# ruedas del carro, metidas en el carril
					var ax := String(_cfg.get("axis", "x")) == "x"
					for e: float in [-0.7, 0.7]:
						var wp := Vector3(e * hx, s.y * 0.5, side * (hz + 0.1)) if ax else Vector3(side * (hx + 0.1), s.y * 0.5, e * hz)
						kit.cyl(wp, 0.05, 0.16, "graphite", false, Basis(Vector3.RIGHT, PI * 0.5) if ax else Basis(Vector3.BACK, PI * 0.5), 12)
				elif t == "lift":
					kit.box(Vector3(side * (hx + 0.06), s.y * 0.5, 0), Vector3(0.14, s.y + 0.25, 0.42), "graphite", 0.0, false)
				else:
					kit.box(Vector3(side * (hx + 0.01), s.y * 0.5, 0), Vector3(0.02, s.y * 0.6, s.z), "neon_cyan", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, s.y * 0.5, 0), "size": s}]
		"spinner":
			# dos brazos a la altura de las piernas (s.y): hay que saltarlos
			for a in 2:
				kit.box_basis(Vector3(0, s.y, 0), Vector3(s.x, 0.22, 0.22), Basis(Vector3.UP, a * PI * 0.5), m, false)
			kit.cyl(Vector3(0, s.y, 0), 0.34, 0.4, "graphite", false, Basis(), 16)
			kit.cyl(Vector3(0, s.y + 0.22, 0), 0.2, 0.06, "steel", false, Basis(), 12)
			for i in 4:
				# puntas acolchadas y franjas de aviso
				var d := Basis(Vector3.UP, i * PI * 0.5)
				kit.box_basis(d * Vector3(hx - 0.2, 0, 0) + Vector3.UP * s.y, Vector3(0.4, 0.3, 0.3), d, "graphite", false)
				kit.box_basis(d * Vector3(hx * 0.6, 0, 0) + Vector3.UP * s.y, Vector3(0.3, 0.235, 0.235), d, "stucco_w", false)
				kit.box_basis(d * Vector3(0.55, 0, 0) + Vector3.UP * s.y, Vector3(0.5, 0.28, 0.28), d, "steel", false)
			return [{"shape": "hazard", "r": hx, "h": s.y}]
		"pendulum":
			var arm := s.y - 0.9
			kit.pipe(Vector3(0, 0, 0), Vector3(0, -arm, 0), 0.06, "steel", false)
			kit.blob(Vector3(0, -arm, 0), Vector3(s.x * 0.5, s.x * 0.5, s.x * 0.5), m, 2.0, 0.0, 10, 18)
			kit.cyl(Vector3(0, -arm, 0), s.x * 0.5 + 0.015, 0.1, "graphite", false, Basis(), 20)
			kit.cyl(Vector3(0, -arm + s.x * 0.5, 0), 0.13, 0.2, "steel", false, Basis(), 12)
			return [{"shape": "hazard", "r": s.x * 0.5 + 0.35, "h": 0.0}]
		"swinger":
			kit.bevel_box(Vector3(0, s.y * 0.5 + 0.3, 0), s, m, 0.0, false, 0.08)
			kit.box(Vector3(0, s.y + 0.3, 0), Vector3(s.x, 0.05, s.z + 0.02), "hazard", 0.0, false)
			kit.box(Vector3(0, 0.2, 0), Vector3(s.x * 0.7, 0.16, 0.5), "graphite", 0.0, false)
			for e: float in [-1.0, 1.0]:
				for z: float in [-0.17, 0.17]:
					kit.cyl(Vector3(e * s.x * 0.28, 0.14, z), 0.07, 0.07, "steel", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
				kit.box(Vector3(e * hx * 0.5, s.y * 0.5 + 0.3, 0), Vector3(0.12, s.y - 0.1, s.z + 0.03), "stucco_w", 0.0, false)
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
	"ledge_wall": "Muro con cornisa para colgarse y desplazarse.",
	"corner_wall": "Esquina en L para tic-tac y saltos de pared a pared.",
	"roof_slope": "Tejado a dos aguas para correr y saltar desde la cumbre.",
	"rooftop": "Edificio con azotea transitable, pretil y salida de escalera.",
	"quarter_pipe": "Curva que sube a vertical: corre y sube por la pared.",
	"monkey_bars": "Escalera horizontal: avanza de barra en barra colgado.",
	"beam": "Viga estrecha y elevada para equilibrio y precisión.",
	"step_posts": "Pilotes que suben de altura: saltos de precisión en escalera.",
	"trampoline": "Cama elástica: pulsa SALTO al tocar la lona para subir más.",
	"palm": "Palmera costera.",
	"ac_unit": "Aparato de aire acondicionado de azotea.",
	"water_tank": "Depósito de agua sobre torre metálica.",
	"dumpster": "Contenedor de basura con tapa.",
	"cones": "Fila de conos de señalización.",
	"flag": "Mástil con bandera de color.",
	"bollards": "Fila de bolardos para saltos de precisión.",
}

static func desc(t: String) -> String:
	return String(DESC.get(t, CreatorParts.DESC.get(t, "")))
