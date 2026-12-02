class_name CompData
extends RefCounted
## Datos del modo competitivo PROFECT FREERUNN — CUP SYSTEM: ligas, recompensas, temporadas,
## modos, superficies del Flip Challenge, circuitos de carrera y nombres de rivales.
## La ARENA COMPETITIVA está en el prado del noroeste (x −164..−50, z −164..−86).

# ------------------------------------------------------------------ modos

const MODES := ["flip", "race", "freestyle"]

const MODE_INFO := {
	"flip": {"title": "FLIP CHALLENGE", "short": "FLIP", "color": Color(1.0, 0.62, 0.2),
		"desc": "1 vs 1 · 3 rondas desde torres gemelas de 4 m. Gana la mejor nota total."},
	"race": {"title": "RACE", "short": "RACE", "color": Color(0.25, 0.85, 1.0),
		"desc": "1 vs 1 · misma salida y checkpoints. Gana el primero en cruzar la meta."},
	"freestyle": {"title": "FREESTYLE BATTLE", "short": "BATTLE", "color": Color(0.85, 0.4, 1.0),
		"desc": "1 vs 1 · 60 segundos. Dificultad, variedad, combos y recepciones limpias."},
}

## Dificultad: copas en juego (victoria / derrota base) y nombre
const TIERS := [
	{"id": "easy", "name": "FÁCIL", "win": 18, "loss": 12, "color": Color(0.45, 0.9, 0.5)},
	{"id": "normal", "name": "NORMAL", "win": 28, "loss": 24, "color": Color(1.0, 0.8, 0.3)},
	{"id": "hard", "name": "DIFÍCIL", "win": 42, "loss": 38, "color": Color(1.0, 0.38, 0.32)},
]

# ------------------------------------------------------------------ Flip Challenge

const TOWER_H := 4.0
const FLIP_Z := -155.0                  # centro de las torres (frente en z = −153)
const FLIP_TARGET_Z := -147.5           # centro de la diana de recepción
## Superficies (una por dificultad). Reglas del juez:
##   sloppy: valor de una recepción forzada · crash: penalización de una caída · prec_r: radio
##   (m) en el que la precisión puntúa · hard_pen: penalización por recepción dura sin rodar
const SURFACES := [
	{"id": "playa", "name": "PLAYA", "tier": 0, "x": -145.0, "mat": "sand",
		"sloppy": 0.75, "crash": 0.0, "prec_r": 4.0, "hard_pen": 0.0, "color": Color(0.95, 0.82, 0.55),
		"desc": "Arena blanda: recepciones permisivas, sin castigo por caer."},
	{"id": "cesped", "name": "CÉSPED", "tier": 1, "x": -122.0, "mat": "grass",
		"sloppy": 0.55, "crash": 1.0, "prec_r": 3.0, "hard_pen": 0.4, "color": Color(0.4, 0.8, 0.35),
		"desc": "Hierba: término medio. Una caída resta un punto."},
	{"id": "asfalto", "name": "ASFALTO", "tier": 2, "x": -99.0, "mat": "asphalt",
		"sloppy": 0.35, "crash": 2.5, "prec_r": 2.0, "hard_pen": 1.0, "color": Color(0.55, 0.58, 0.64),
		"desc": "Asfalto: muy estricto. Caer o recibir forzado sale muy caro."},
]

## Torre del jugador (0) y del rival (1). Mirando hacia la zona de recepción (+z), el rival
## queda a la derecha de la pantalla, en el hueco que deja libre el encuadre de la cámara.
static func tower_x(surface: Dictionary, side: int) -> float:
	return float(surface.x) + (3.0 if side == 0 else -3.0)

static func surface_by_tier(tier: int) -> Dictionary:
	for s in SURFACES:
		if int(s.tier) == tier:
			return s
	return SURFACES[1]

# ------------------------------------------------------------------ Freestyle

const FS_CENTER := Vector3(-70.0, 0.0, -150.0)
const FS_TIME := 60.0

# ------------------------------------------------------------------ carreras

## Plataformas de la "línea alta" (centro de la zona de carreras): 7 bloques de 6 m con huecos de
## 2 m, alturas 1,2 / 1,6 alternas, z −106..−102. Huecos en x = −133, −125, ... , −93.
static func chain_blocks() -> Array:
	var out := []
	for k in 7:
		var x0 := -140.0 + 8.0 * k
		out.append([x0, x0 + 6.0, 1.2 if k % 2 == 0 else 1.6])
	return out

## Muros bajos (para vault) y cajas: [centro, tamaño]
const RACE_WALLS := [
	[Vector3(-72, 0.45, -92), Vector3(0.4, 0.9, 3.6)],
	[Vector3(-100, 0.45, -92), Vector3(0.4, 0.9, 3.6)],
	[Vector3(-130, 0.45, -92), Vector3(0.4, 0.9, 3.6)],
	[Vector3(-88, 0.5, -118), Vector3(0.4, 1.0, 3.6)],
	[Vector3(-122, 0.5, -118), Vector3(0.4, 1.0, 3.6)],
	[Vector3(-146, 0.55, -118), Vector3(1.2, 1.1, 3.6)],
]

const CIRCUITS := [
	{"id": "sprint", "name": "SPRINT DEL PARQUE", "tier": 0,
		"start": [Vector3(-55, 0.1, -90.5), Vector3(-55, 0.1, -93.5)], "dir": Vector3(-1, 0, 0),
		"gates": [Vector3(-86, 0, -92), Vector3(-115, 0, -92), Vector3(-145, 0, -92), Vector3(-157, 0, -105),
			Vector3(-140, 0, -118), Vector3(-105, 0, -118), Vector3(-65, 0, -118)],
		"path": [Vector3(-86, 0, -92), Vector3(-115, 0, -92), Vector3(-145, 0, -92), Vector3(-157, 0, -105),
			Vector3(-140, 0, -118), Vector3(-105, 0, -118), Vector3(-65, 0, -118)]},
	{"id": "slalom", "name": "SLALOM TÉCNICO", "tier": 1,
		"start": [Vector3(-55, 0.1, -97.5), Vector3(-55, 0.1, -100.5)], "dir": Vector3(-1, 0, 0),
		"gates": [Vector3(-80, 0, -99), Vector3(-93, 0, -104), Vector3(-105, 0, -109.5), Vector3(-117, 0, -104),
			Vector3(-129, 0, -99), Vector3(-146, 0, -104), Vector3(-155, 0, -92), Vector3(-120, 0, -92),
			Vector3(-88, 0, -92), Vector3(-60, 0, -92)],
		"path": [Vector3(-80, 0, -99), Vector3(-93, 0, -99.5), Vector3(-93, 0, -108.5), Vector3(-105, 0, -109.5),
			Vector3(-117, 0, -108.5), Vector3(-117, 0, -99.5), Vector3(-129, 0, -99), Vector3(-141.5, 0, -99.5),
			Vector3(-146, 0, -104), Vector3(-155, 0, -92), Vector3(-120, 0, -92), Vector3(-88, 0, -92), Vector3(-60, 0, -92)]},
	{"id": "linea", "name": "LÍNEA ALTA", "tier": 2,
		"start": [Vector3(-55, 0.1, -116.5), Vector3(-55, 0.1, -119.5)], "dir": Vector3(-1, 0, 0),
		"gates": [Vector3(-80, 0, -118), Vector3(-110, 0, -118), Vector3(-135, 0, -118), Vector3(-157, 0, -110),
			Vector3(-157, 0, -99), Vector3(-133, 0, -104), Vector3(-117, 0, -104), Vector3(-101, 0, -104),
			Vector3(-60, 0, -104)],
		"path": [Vector3(-80, 0, -118), Vector3(-110, 0, -118), Vector3(-135, 0, -118), Vector3(-157, 0, -110),
			Vector3(-157, 0, -99), Vector3(-133, 0, -99.5), Vector3(-133, 0, -108.5), Vector3(-117, 0, -108.5),
			Vector3(-117, 0, -99.5), Vector3(-101, 0, -99.5), Vector3(-101, 0, -108.5), Vector3(-84, 0, -108),
			Vector3(-80, 0, -104), Vector3(-60, 0, -104)]},
]

const GATE_R := 2.6                     # radio horizontal de cada checkpoint
const GATE_UP := 5.0                    # se puede pasar por encima hasta 5 m (por las plataformas)

static func circuit_by_tier(tier: int) -> Dictionary:
	for c in CIRCUITS:
		if int(c.tier) == tier:
			return c
	return CIRCUITS[0]

static func path_length(c: Dictionary) -> float:
	var pts: Array = [c.start[0]] + c.path
	var l := 0.0
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		l += Vector2(a.x - b.x, a.z - b.z).length()
	return l

# ------------------------------------------------------------------ ligas

## [nombre, copas mínimas, color, estrellas del emblema]
const LEAGUES := [
	["BRONCE I", 0, Color(0.72, 0.45, 0.25), 1],
	["BRONCE II", 100, Color(0.72, 0.45, 0.25), 2],
	["BRONCE III", 200, Color(0.72, 0.45, 0.25), 3],
	["PLATA I", 300, Color(0.75, 0.8, 0.88), 1],
	["PLATA II", 400, Color(0.75, 0.8, 0.88), 2],
	["PLATA III", 500, Color(0.75, 0.8, 0.88), 3],
	["ORO I", 650, Color(1.0, 0.8, 0.25), 1],
	["ORO II", 800, Color(1.0, 0.8, 0.25), 2],
	["ORO III", 950, Color(1.0, 0.8, 0.25), 3],
	["PLATINO I", 1100, Color(0.4, 0.95, 0.85), 1],
	["PLATINO II", 1300, Color(0.4, 0.95, 0.85), 2],
	["PLATINO III", 1500, Color(0.4, 0.95, 0.85), 3],
	["DIAMANTE I", 1750, Color(0.45, 0.65, 1.0), 1],
	["DIAMANTE II", 2000, Color(0.45, 0.65, 1.0), 2],
	["DIAMANTE III", 2250, Color(0.45, 0.65, 1.0), 3],
	["MAESTRO", 2500, Color(0.85, 0.4, 1.0), 4],
	["LEYENDA", 3200, Color(1.0, 0.3, 0.35), 5],
]

static func league_index(cups: int) -> int:
	var idx := 0
	for i in LEAGUES.size():
		if cups >= int(LEAGUES[i][1]):
			idx = i
	return idx

static func league_name(cups: int) -> String:
	return LEAGUES[league_index(cups)][0]

static func league_color(cups: int) -> Color:
	return LEAGUES[league_index(cups)][2]

## Progreso hacia la siguiente liga: [fracción 0..1, copas que faltan, nombre siguiente]
static func league_progress(cups: int) -> Array:
	var i := league_index(cups)
	if i >= LEAGUES.size() - 1:
		return [1.0, 0, ""]
	var lo := int(LEAGUES[i][1])
	var hi := int(LEAGUES[i + 1][1])
	return [clampf(float(cups - lo) / float(hi - lo), 0.0, 1.0), hi - cups, LEAGUES[i + 1][0]]

## Familia de la liga (0 bronce … 6 leyenda) para recompensas y temporadas
static func league_family(cups: int) -> int:
	var i := league_index(cups)
	return mini(i / 3, 6) if i < 15 else (5 if i == 15 else 6)

const FAMILIES := ["Bronce", "Plata", "Oro", "Platino", "Diamante", "Maestro", "Leyenda"]

# ------------------------------------------------------------------ recompensas (solo estéticas)

## id, tipo (title/emblem/fx/celebration/skin), nombre, copas necesarias
const REWARDS := [
	{"id": "t_rookie", "type": "title", "name": "Novato del asfalto", "cups": 0},
	{"id": "e_bronze", "type": "emblem", "name": "Emblema Bronce", "cups": 0},
	{"id": "c_fist", "type": "celebration", "name": "Puño al cielo", "cups": 0},
	{"id": "t_jumper", "type": "title", "name": "Saltador urbano", "cups": 200},
	{"id": "e_silver", "type": "emblem", "name": "Emblema Plata", "cups": 300},
	{"id": "fx_trail_cyan", "type": "fx", "name": "Estela cian", "cups": 400},
	{"id": "s_neon", "type": "skin", "name": "Ribete neón", "cups": 500},
	{"id": "e_gold", "type": "emblem", "name": "Emblema Oro", "cups": 650},
	{"id": "c_backflip", "type": "celebration", "name": "Mortal de victoria", "cups": 800},
	{"id": "t_flow", "type": "title", "name": "Maestro del flow", "cups": 950},
	{"id": "e_plat", "type": "emblem", "name": "Emblema Platino", "cups": 1100},
	{"id": "fx_trail_gold", "type": "fx", "name": "Estela dorada", "cups": 1300},
	{"id": "s_gold", "type": "skin", "name": "Ribete dorado", "cups": 1500},
	{"id": "e_diamond", "type": "emblem", "name": "Emblema Diamante", "cups": 1750},
	{"id": "t_rooftop", "type": "title", "name": "Rey de las azoteas", "cups": 2000},
	{"id": "fx_trail_violet", "type": "fx", "name": "Estela violeta", "cups": 2250},
	{"id": "e_master", "type": "emblem", "name": "Emblema Maestro", "cups": 2500},
	{"id": "c_crown", "type": "celebration", "name": "Corona de campeón", "cups": 2800},
	{"id": "e_legend", "type": "emblem", "name": "Emblema Leyenda", "cups": 3200},
	{"id": "t_legend", "type": "title", "name": "Leyenda de PROFECT", "cups": 3200},
]

const REWARD_TYPE_NAMES := {"title": "Título", "emblem": "Emblema", "fx": "Efecto", "celebration": "Celebración", "skin": "Aspecto"}

static func reward(id: String) -> Dictionary:
	for r in REWARDS:
		if r.id == id:
			return r
	return {}

# ------------------------------------------------------------------ temporadas

const SEASON_DAYS := 28
const SEASON_EPOCH := 1767571200        # 2026-01-05 00:00 UTC (lunes)

static func season_at(unix: float) -> int:
	return int(floor((unix - SEASON_EPOCH) / (SEASON_DAYS * 86400.0))) + 1

static func season_end(season: int) -> float:
	return SEASON_EPOCH + season * SEASON_DAYS * 86400.0

## Reinicio suave al cambiar de temporada: por encima de 500 copas se pierde la mitad del exceso
static func season_reset(cups: int) -> int:
	return cups if cups <= 500 else 500 + (cups - 500) / 2

# ------------------------------------------------------------------ rivales

const RIVAL_NAMES := ["Kairo_FR", "Nyx.Run", "TomiVault", "ZetaFlow", "LeoKong", "MaraFlip", "Dax540",
	"IrisLeap", "BrunoGap", "SuriTwist", "NeoPrecision", "AriCork", "VegaRoof", "Juno.Wall", "RikoDash",
	"Lumen_Tic", "OrionRun", "KenjiFlow", "NaliaGap", "Pax_Kash"]

## Nivel del rival (0..1) a partir de sus copas: los de más copas eligen trucos difíciles,
## corren más y fallan menos
static func skill_for_cups(cups: int) -> float:
	return clampf(0.18 + float(cups) / 3000.0 * 0.8, 0.15, 0.98)
