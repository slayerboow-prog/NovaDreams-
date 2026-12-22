class_name CreatorParts
extends RefCounted
## FREERUN CREATOR · piezas con comportamiento: propulsores, trampas, puerta, cinta, estrella y
## señales (pulsador, sensor, temporizador, combinador). Aquí están su ficha y su geometría; lo que
## hacen al jugar está en CreatorLogic. CreatorCatalog las une al resto de la biblioteca.
##
## Campos propios, además de los de CreatorCatalog:
##   emit   puede encender otras piezas (c.out = ids de las que activa, como mucho MAX_OUT)
##   sig    puede recibir señal. Sin nada conectado funciona sola; conectada, solo con señal
##          (c.inv = 1: al revés, funciona hasta que llega la señal)

const FLOW := preload("res://shaders/creator_flow.gdshader")
const JET := preload("res://shaders/creator_jet.gdshader")
const MAX_OUT := 8

const PAINT := ["graphite", "steel", "sport_blue", "sport_yellow", "sport_orange", "metal_r"]

static var ITEMS := {
	# ---------------------------------------------------------------- propulsores
	"booster": {"cat": "prop", "name": "Acelerador", "size": Vector3(2, 0.06, 3), "min": Vector3(1, 0.06, 1.5), "max": Vector3(8, 0.06, 16), "axes": "xz", "mat": "graphite", "mats": PAINT, "dyn": "booster", "sig": true, "cfg": {"power": 12.0, "dur": 1.0, "keep": 1}},
	"launcher": {"cat": "prop", "name": "Muelle lanzador", "size": Vector3(1.8, 0.35, 1.8), "min": Vector3(1, 0.25, 1), "max": Vector3(5, 0.6, 5), "axes": "xz", "mat": "graphite", "mats": PAINT, "dyn": "launcher", "sig": true, "cfg": {"h": 3.0, "dist": 6.0}},
	"fan": {"cat": "prop", "name": "Ventilador", "size": Vector3(2.4, 0.5, 2.4), "min": Vector3(1.2, 0.4, 1.2), "max": Vector3(8, 0.8, 8), "axes": "xz", "mat": "graphite", "mats": PAINT, "dyn": "fan", "sig": true, "cfg": {"force": 7.0, "dist": 6.0}},
	# ---------------------------------------------------------------- obstáculos móviles
	"conveyor": {"cat": "dyn", "name": "Cinta transportadora", "size": Vector3(2, 0.4, 6), "min": Vector3(1, 0.3, 2), "max": Vector3(6, 1.5, 30), "axes": "xyz", "mat": "graphite", "mats": PAINT, "dyn": "belt", "sig": true, "cfg": {"speed": 3.0}},
	"door_auto": {"cat": "dyn", "name": "Compuerta", "size": Vector3(3, 3, 0.3), "min": Vector3(1.4, 2.2, 0.2), "max": Vector3(8, 6, 0.8), "axes": "xyz", "mat": "sport_yellow", "mats": PAINT + ["cont_b"], "dyn": "door", "sig": true, "cfg": {"on": 2.5, "off": 2.5, "time": 0.6, "phase": 0.0}},
	# ---------------------------------------------------------------- trampas
	"spikes": {"cat": "trap", "name": "Pinchos", "size": Vector3(2, 0.08, 2), "min": Vector3(1, 0.08, 1), "max": Vector3(10, 0.08, 10), "axes": "xz", "mat": "graphite", "mats": PAINT, "dyn": "spikes", "sig": true, "cfg": {"on": 1.5, "off": 1.5, "phase": 0.0, "hit": "respawn"}},
	"flame": {"cat": "trap", "name": "Lanzallamas", "size": Vector3(0.7, 2.6, 0.7), "min": Vector3(0.5, 1, 0.5), "max": Vector3(1.6, 8, 1.6), "axes": "xyz", "mat": "graphite", "mats": PAINT, "dyn": "flame", "sig": true, "cfg": {"on": 1.5, "off": 2.0, "phase": 0.0, "hit": "respawn"}},
	"crusher": {"cat": "trap", "name": "Prensa", "size": Vector3(2, 4, 2), "min": Vector3(1.2, 3, 1.2), "max": Vector3(6, 8, 6), "axes": "xyz", "mat": "sport_orange", "mats": PAINT, "dyn": "crush", "sig": true, "cfg": {"period": 3.0, "phase": 0.0, "hit": "respawn"}},
	"crumble": {"cat": "trap", "name": "Plataforma quebradiza", "size": Vector3(2, 0.35, 2), "min": Vector3(0.8, 0.2, 0.8), "max": Vector3(6, 1, 6), "axes": "xyz", "mat": "concrete", "mats": ["concrete", "brick", "arena_wood", "brutal_w", "stucco_o"], "dyn": "crumble", "cfg": {"delay": 0.7, "back": 3.0}},
	# ---------------------------------------------------------------- señales
	"switch": {"cat": "logic", "name": "Pulsador de suelo", "size": Vector3(1.2, 0.16, 1.2), "min": Vector3(0.8, 0.12, 0.8), "max": Vector3(4, 0.3, 4), "axes": "xz", "mat": "graphite", "mats": PAINT, "dyn": "switch", "emit": true, "cfg": {"mode": "toggle", "dur": 4.0}},
	"sensor": {"cat": "logic", "name": "Sensor de paso", "size": Vector3(3, 1.6, 0.3), "min": Vector3(1, 0.8, 0.3), "max": Vector3(14, 4, 0.3), "axes": "xy", "mat": "graphite", "mats": PAINT, "dyn": "sensor", "emit": true, "cfg": {"mode": "timed", "dur": 4.0}},
	"timer": {"cat": "logic", "name": "Temporizador", "size": Vector3(0.9, 1.3, 0.4), "min": Vector3(0.9, 1.3, 0.4), "max": Vector3(0.9, 1.3, 0.4), "axes": "", "mat": "graphite", "mats": PAINT, "dyn": "timer", "emit": true, "sig": true, "cfg": {"wait": 2.0, "dur": 2.0, "loop": 1}},
	"combiner": {"cat": "logic", "name": "Combinador de señales", "size": Vector3(0.9, 1.3, 0.4), "min": Vector3(0.9, 1.3, 0.4), "max": Vector3(0.9, 1.3, 0.4), "axes": "", "mat": "graphite", "mats": PAINT, "dyn": "logic", "emit": true, "sig": true, "cfg": {"op": "and"}},
	# ---------------------------------------------------------------- premio
	"gem": {"cat": "fn", "name": "Estrella", "size": Vector3(0.8, 1.6, 0.8), "min": Vector3(0.8, 1.6, 0.8), "max": Vector3(0.8, 1.6, 0.8), "axes": "", "mat": "sport_yellow", "mats": ["sport_yellow", "neon_cyan", "neon_pink", "neon_amber"], "dyn": "gem", "emit": true, "cfg": {}},
}

## [clave, etiqueta, paso, mínimo, máximo]
const FIELDS := {
	"booster": [["power", "VELOCIDAD m/s", 1.0, 6.0, 20.0], ["dur", "DURACIÓN s", 0.25, 0.25, 5.0]],
	"launcher": [["h", "ALTURA m", 0.5, 1.0, 8.0], ["dist", "ALCANCE m", 0.5, 0.0, 20.0]],
	"fan": [["force", "FUERZA m/s", 1.0, 2.0, 14.0], ["dist", "ALCANCE m", 0.5, 1.0, 15.0]],
	"belt": [["speed", "VELOCIDAD m/s", 0.5, -8.0, 8.0]],
	"door": [["on", "ABIERTA s", 0.25, 0.5, 15.0], ["off", "CERRADA s", 0.25, 0.5, 15.0], ["time", "TARDA EN ABRIR s", 0.1, 0.2, 4.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"spikes": [["on", "FUERA s", 0.25, 0.5, 10.0], ["off", "DENTRO s", 0.25, 0.5, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"flame": [["on", "ENCENDIDO s", 0.25, 0.5, 10.0], ["off", "APAGADO s", 0.25, 0.5, 10.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"crush": [["period", "CICLO s", 0.25, 1.5, 12.0], ["phase", "DESFASE", 0.125, 0.0, 1.0]],
	"crumble": [["delay", "AGUANTA s", 0.1, 0.2, 5.0], ["back", "VUELVE EN s", 0.5, 1.0, 20.0]],
	"switch": [["dur", "DURACIÓN s", 0.5, 0.5, 30.0]],
	"sensor": [["dur", "DURACIÓN s", 0.5, 0.5, 30.0]],
	"timer": [["wait", "ESPERA s", 0.25, 0.0, 30.0], ["dur", "ENCENDIDO s", 0.25, 0.25, 30.0]],
}
const HIT := ["hit", "AL TOCARLO", [["respawn", "VUELVE AL CONTROL"], ["knock", "GOLPE Y CAÍDA"]]]
const MODES := ["mode", "SEÑAL", [["toggle", "ALTERNA AL PISAR"], ["timed", "CON DURACIÓN"], ["hold", "MIENTRAS SE PISA"], ["once", "PARA SIEMPRE"]]]
## Ajustes de elegir: [clave, etiqueta, [[valor, texto]…]]
const CHOICES := {
	"booster": [["keep", "AL TERMINAR", [[1, "CONSERVA EL IMPULSO"], [0, "VUELVE A SU RITMO"]]]],
	"spikes": [HIT], "flame": [HIT], "crush": [HIT],
	"switch": [MODES], "sensor": [MODES],
	"timer": [["loop", "REPETICIÓN", [[1, "SE REPITE"], [0, "UNA VEZ"]]]],
	"logic": [["op", "SE ENCIENDE CON", [["and", "TODAS LAS SEÑALES"], ["or", "ALGUNA SEÑAL"], ["not", "NINGUNA SEÑAL"]]]],
}

const DESC := {
	"booster": "Dispara la carrera hacia donde apuntan las flechas.",
	"launcher": "Lanza al atleta con la altura y el alcance que elijas.",
	"fan": "Columna de aire: eleva o empuja. Gírala en X para viento lateral.",
	"conveyor": "Cinta que arrastra. Velocidad negativa: al revés.",
	"door_auto": "Compuerta que sube y baja sola o con una señal.",
	"spikes": "Pinchos que salen del suelo a su ritmo.",
	"flame": "Chorro de fuego a intervalos. Gíralo para cruzar el paso.",
	"crusher": "Bloque que cae de golpe: pasa cuando sube.",
	"crumble": "Tiembla y se cae poco después de pisarla.",
	"switch": "Al pisarlo enciende las piezas conectadas.",
	"sensor": "Rayos que detectan el paso del atleta.",
	"timer": "Espera y enciende sus piezas, una vez o en bucle.",
	"combiner": "Une señales: todas, alguna o ninguna.",
	"gem": "Estrella para recoger. Puede abrir puertas.",
}

static func has(t: String) -> bool:
	return ITEMS.has(t)

# ================================================================== geometría fija

static func build(kit: WorldKit, t: String, s: Vector3, m: String, cfg: Dictionary, node: Node3D) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"booster":
			kit.box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true)
			for e: float in [-1.0, 1.0]:
				kit.bevel_box(Vector3(e * (hx - 0.05), s.y * 0.5 + 0.03, 0), Vector3(0.12, s.y + 0.06, s.z), "steel", 0.0, false, 0.02)
				kit.box(Vector3(e * (hx - 0.05), s.y + 0.065, 0), Vector3(0.05, 0.012, s.z - 0.1), "neon_cyan", 0.0, false)
		"launcher":
			# bastidor bajo con el muelle a la vista; el plato es la parte que se mueve
			kit.bevel_box(Vector3(0, 0.05, 0), Vector3(s.x, 0.1, s.z), m, 0.0, false, 0.02)
			kit.collider(Vector3(0, s.y * 0.5, 0), s)
			for ex: float in [-1.0, 1.0]:
				for ez: float in [-1.0, 1.0]:
					kit.cyl(Vector3(ex * (hx - 0.14), 0.12, ez * (hz - 0.14)), 0.06, 0.08, "steel", false, Basis(), 12)
			_coil(kit, Vector3(0, 0.1, 0), minf(hx, hz) * 0.5, s.y - 0.16)
			kit.box(Vector3(0, 0.105, -hz + 0.12), Vector3(s.x * 0.6, 0.012, 0.1), "hazard", 0.0, false)
		"fan":
			var r := minf(hx, hz)
			for e: float in [-1.0, 1.0]:
				kit.box(Vector3(e * (hx - 0.06), s.y * 0.5, 0), Vector3(0.12, s.y, s.z), m, 0.0, false)
				kit.box(Vector3(0, s.y * 0.5, e * (hz - 0.06)), Vector3(s.x, s.y, 0.12), m, 0.0, false)
				kit.box(Vector3(e * (hx - 0.06), s.y + 0.006, 0), Vector3(0.08, 0.012, s.z), "hazard", 0.0, false)
			kit.box(Vector3(0, 0.02, 0), Vector3(s.x, 0.04, s.z), "graphite", 0.0, false)
			kit.cyl(Vector3(0, s.y * 0.35, 0), r * 0.18, s.y * 0.6, "steel", false, Basis(), 16)
			# rejilla protectora: se puede pisar
			var n := int(s.x / 0.2)
			for i in range(1, n):
				kit.box(Vector3(-hx + s.x * i / n, s.y - 0.015, 0), Vector3(0.02, 0.03, s.z - 0.2), "steel", 0.0, false)
			for i in range(1, 4):
				kit.box(Vector3(0, s.y - 0.03, -hz + s.z * i / 4.0), Vector3(s.x - 0.2, 0.03, 0.03), "steel", 0.0, false)
			kit.collider(Vector3(0, s.y * 0.5, 0), s)
		"conveyor":
			kit.collider(Vector3(0, s.y * 0.5, 0), s)
			kit.box(Vector3(0, s.y - 0.09, 0), Vector3(s.x - 0.16, 0.16, s.z - 0.18), "rubber", 0.0, false)
			for e: float in [-1.0, 1.0]:
				kit.bevel_box(Vector3(e * (hx - 0.05), s.y - 0.1, 0), Vector3(0.1, 0.24, s.z), m, 0.0, false, 0.02)
				kit.box(Vector3(e * (hx + 0.002), s.y - 0.1, 0), Vector3(0.01, 0.06, s.z - 0.2), "hazard", 0.0, false)
				kit.cyl(Vector3(0, s.y - 0.1, e * (hz - 0.09)), 0.09, s.x - 0.18, "steel", false, Basis(Vector3.BACK, PI * 0.5), 14)
				var legs := maxi(2, int(s.z / 2.0) + 1)
				for i in legs:
					var z := lerpf(-hz + 0.25, hz - 0.25, float(i) / (legs - 1))
					kit.box(Vector3(e * (hx - 0.08), (s.y - 0.2) * 0.5, z), Vector3(0.1, maxf(s.y - 0.2, 0.05), 0.1), "graphite", 0.0, false)
			kit.box(Vector3(hx + 0.12, s.y - 0.14, hz - 0.35), Vector3(0.22, 0.24, 0.4), "sport_blue", 0.0, false)
		"door_auto":
			var top := s.y * 2.0 + 0.1
			for e: float in [-1.0, 1.0]:
				# montantes con carril donde corre la hoja
				kit.bevel_box(Vector3(e * (hx + 0.14), top * 0.5, 0), Vector3(0.28, top, s.z + 0.24), "graphite", 0.0, true, 0.02)
				kit.box(Vector3(e * (hx + 0.14), top * 0.5, -(hz + 0.125)), Vector3(0.1, top - 0.2, 0.01), "steel", 0.0, false)
				kit.box(Vector3(e * (hx + 0.14), top * 0.5, hz + 0.125), Vector3(0.1, top - 0.2, 0.01), "steel", 0.0, false)
				kit.box(Vector3(e * (hx + 0.14), 0.04, 0), Vector3(0.5, 0.08, s.z + 0.5), "graphite", 0.0, false)
			kit.bevel_box(Vector3(0, top + 0.15, 0), Vector3(s.x + 0.6, 0.3, s.z + 0.34), "graphite", 0.0, true, 0.03)
			kit.cyl(Vector3(hx * 0.5, top + 0.42, 0), 0.15, 0.5, "sport_blue", false, Basis(Vector3.BACK, PI * 0.5), 16)
			kit.box(Vector3(0, 0.008, 0), Vector3(s.x, 0.016, s.z + 0.2), "hazard", 0.0, false)
		"spikes":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, true, 0.02)
			for e: float in [-1.0, 1.0]:
				kit.box(Vector3(e * (hx - 0.07), s.y + 0.004, 0), Vector3(0.12, 0.008, s.z), "hazard", 0.0, false)
				kit.box(Vector3(0, s.y + 0.004, e * (hz - 0.07)), Vector3(s.x - 0.24, 0.008, 0.12), "hazard", 0.0, false)
			for p in _spike_grid(s):
				kit.cyl(Vector3(p.x, s.y + 0.004, p.y), 0.09, 0.008, "graphite", false, Basis(), 10)
		"flame":
			kit.bevel_box(Vector3(0, 0.1, 0), Vector3(s.x, 0.2, s.z), m, 0.0, true, 0.03)
			kit.cyl(Vector3(0, 0.27, 0), s.x * 0.3, 0.16, "steel", false, Basis(), 16)
			kit.cyl(Vector3(0, 0.36, 0), s.x * 0.36, 0.05, "graphite", false, Basis(), 16)
			for i in 4:
				var a := i * PI * 0.5 + PI * 0.25
				kit.cyl(Vector3(cos(a) * s.x * 0.42, 0.21, sin(a) * s.x * 0.42), 0.035, 0.05, "steel", false, Basis(), 8)
			kit.box(Vector3(0, 0.1, hz + 0.006), Vector3(s.x * 0.8, 0.09, 0.012), "hazard", 0.0, false)
			kit.box(Vector3(0, 0.1, -hz - 0.006), Vector3(s.x * 0.8, 0.09, 0.012), "hazard", 0.0, false)
			kit.pipe(Vector3(hx, 0.09, 0), Vector3(hx + 0.35, 0.05, 0), 0.05, "metal_r", false)
		"crusher":
			for ex: float in [-1.0, 1.0]:
				for ez: float in [-1.0, 1.0]:
					kit.box(Vector3(ex * (hx + 0.12), s.y * 0.5, ez * (hz - 0.1)), Vector3(0.2, s.y, 0.2), "graphite", 0.0, true)
					kit.box(Vector3(ex * (hx + 0.12), 0.05, ez * (hz - 0.1)), Vector3(0.36, 0.1, 0.36), "steel", 0.0, false)
				kit.box(Vector3(ex * (hx + 0.12), s.y - 0.1, 0), Vector3(0.16, 0.2, s.z - 0.4), "graphite", 0.0, false)
			kit.bevel_box(Vector3(0, s.y + 0.18, 0), Vector3(s.x + 0.5, 0.36, s.z + 0.1), "graphite", 0.0, true, 0.04)
			kit.cyl(Vector3(0, s.y + 0.55, 0), minf(hx, hz) * 0.32, 0.5, "steel", false, Basis(), 18)
			kit.box(Vector3(0, 0.02, 0), Vector3(s.x, 0.04, s.z), "hazard", 0.0, false)
		"switch":
			kit.bevel_box(Vector3(0, 0.03, 0), Vector3(s.x, 0.06, s.z), m, 0.0, false, 0.015)
			kit.collider(Vector3(0, 0.04, 0), Vector3(s.x, 0.08, s.z))
			for i in 8:
				var a2 := TAU * i / 8.0
				kit.cyl(Vector3(cos(a2) * (hx - 0.07), 0.065, sin(a2) * (hz - 0.07)), 0.025, 0.02, "steel", false, Basis(), 8)
		"sensor":
			for e: float in [-1.0, 1.0]:
				kit.bevel_box(Vector3(e * (hx - 0.08), s.y * 0.5, 0), Vector3(0.16, s.y, 0.22), m, 0.0, false, 0.02)
				kit.box(Vector3(e * (hx - 0.08), 0.02, 0), Vector3(0.34, 0.04, 0.4), "graphite", 0.0, false)
				kit.box(Vector3(e * (hx - 0.08), s.y + 0.02, 0), Vector3(0.18, 0.04, 0.24), "sport_yellow", 0.0, false)
		"timer", "combiner":
			kit.bevel_box(Vector3(0, 0.85, 0), Vector3(s.x, 0.9, s.z), m, 0.0, true, 0.04)
			kit.cyl(Vector3(0, 0.2, 0), 0.07, 0.42, "steel", false, Basis(), 12)
			kit.box(Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.4), "graphite", 0.0, false)
			kit.box(Vector3(0, 0.85, hz + 0.003), Vector3(s.x - 0.12, 0.76, 0.012), "steel", 0.0, false)
			if t == "timer":
				kit.cyl(Vector3(0, 0.9, hz + 0.02), 0.27, 0.03, "stucco_w", false, Basis(Vector3.RIGHT, PI * 0.5), 24)
				for i in 12:
					var a3 := TAU * i / 12.0
					kit.box_basis(Vector3(cos(a3) * 0.23, 0.9 + sin(a3) * 0.23, hz + 0.038), Vector3(0.05, 0.016, 0.006), Basis(Vector3.BACK, a3), "graphite", false)
			else:
				for p2: Vector2 in [Vector2(-0.24, 1.05), Vector2(-0.24, 0.72), Vector2(0.24, 0.885)]:
					kit.cyl(Vector3(p2.x, p2.y, hz + 0.014), 0.085, 0.03, "graphite", false, Basis(Vector3.RIGHT, PI * 0.5), 16)
				kit.box(Vector3(-0.1, 1.05, hz + 0.014), Vector3(0.2, 0.03, 0.012), "sport_blue", 0.0, false)
				kit.box(Vector3(-0.1, 0.72, hz + 0.014), Vector3(0.2, 0.03, 0.012), "sport_blue", 0.0, false)
				kit.box(Vector3(0.0, 0.885, hz + 0.014), Vector3(0.03, 0.36, 0.012), "sport_blue", 0.0, false)
				kit.box(Vector3(0.08, 0.885, hz + 0.014), Vector3(0.16, 0.03, 0.012), "sport_blue", 0.0, false)

static func _coil(kit: WorldKit, base: Vector3, r: float, h: float) -> void:
	var pts := 40
	var prev := base + Vector3(r, 0, 0)
	for i in range(1, pts + 1):
		var a := TAU * 3.0 * i / pts
		var p := base + Vector3(cos(a) * r, h * i / pts, sin(a) * r)
		kit.pipe(prev, p, 0.028, "steel", false)
		prev = p

static func _spike_grid(s: Vector3) -> Array:
	var out: Array = []
	var nx := maxi(2, int((s.x - 0.4) / 0.42) + 1)
	var nz := maxi(2, int((s.z - 0.4) / 0.42) + 1)
	for i in nx:
		for j in nz:
			out.append(Vector2(lerpf(-s.x * 0.5 + 0.28, s.x * 0.5 - 0.28, float(i) / (nx - 1)), lerpf(-s.z * 0.5 + 0.28, s.z * 0.5 - 0.28, float(j) / (nz - 1))))
	return out

# ================================================================== partes que se mueven

## Construye la parte móvil. Devuelve las cajas de colisión (como CreatorCatalog.build_moving).
static func build_moving(kit: WorldKit, t: String, s: Vector3, m: String, cfg: Dictionary) -> Array:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	match t:
		"launcher":
			kit.bevel_box(Vector3(0, s.y - 0.04, 0), Vector3(s.x - 0.06, 0.08, s.z - 0.06), "sport_yellow", 0.0, false, 0.02)
			kit.cyl(Vector3(0, s.y + 0.006, 0), minf(hx, hz) * 0.62, 0.012, "graphite", false, Basis(), 24)
			for i in 3:
				# flecha hacia donde lanza (−Z)
				for e: float in [-1.0, 1.0]:
					kit.box_basis(Vector3(e * 0.13, s.y + 0.016, 0.24 - i * 0.24), Vector3(0.36, 0.012, 0.09), Basis(Vector3.UP, e * -0.7), "sport_yellow", false)
		"fan":
			for i in 5:
				var b := Basis(Vector3.UP, TAU * i / 5.0)
				kit.box_basis(b * Vector3(minf(hx, hz) * 0.48, 0, 0), Vector3(minf(hx, hz) * 0.78, 0.03, 0.34), b * Basis(Vector3.RIGHT, 0.45), "sport_blue", false)
		"door_auto":
			kit.bevel_box(Vector3(0, s.y * 0.5, 0), s, m, 0.0, false, 0.03)
			var n := maxi(2, int(s.y / 0.6))
			for i in range(1, n):
				for e: float in [-1.0, 1.0]:
					kit.box(Vector3(0, s.y * i / n, e * (hz + 0.004)), Vector3(s.x - 0.1, 0.03, 0.01), "graphite", 0.0, false)
			for e: float in [-1.0, 1.0]:
				kit.box(Vector3(0, 0.12, e * (hz + 0.006)), Vector3(s.x - 0.04, 0.2, 0.012), "hazard", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, s.y * 0.5, 0), "size": s}]
		"spikes":
			for p: Vector2 in _spike_grid(s):
				_cone(kit, Vector3(p.x, 0, p.y), 0.075, 0.6, "steel")
		"crusher":
			var h := crush_h(s)
			kit.bevel_box(Vector3(0, h * 0.5, 0), Vector3(s.x - 0.08, h, s.z - 0.04), m, 0.0, false, 0.06)
			kit.box(Vector3(0, 0.09, 0), Vector3(s.x - 0.06, 0.18, s.z - 0.02), "hazard", 0.0, false)
			kit.cyl(Vector3(0, h + s.y * 0.3, 0), minf(hx, hz) * 0.2, s.y * 0.6, "steel", false, Basis(), 16)
			for e: float in [-1.0, 1.0]:
				kit.box(Vector3(e * hx * 0.5, h * 0.55, 0), Vector3(0.14, h * 0.7, s.z), "graphite", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, h * 0.5, 0), "size": Vector3(s.x - 0.08, h, s.z - 0.04)}]
		"crumble":
			# losa partida en trozos con grietas a la vista
			var cx := [-hx, -hx * 0.2, hx * 0.45, hx]
			var cz := [-hz, hz * 0.1, hz]
			for i in 3:
				for j in 2:
					var a := Vector3(cx[i] + 0.012, 0, cz[j] + 0.012)
					var c := Vector3(cx[i + 1] - 0.012, s.y - 0.02 * float((i * 2 + j) % 3), cz[j + 1] - 0.012)
					kit.bevel_box((a + c) * 0.5, c - a, m, 0.0, false, 0.025)
			kit.box(Vector3(0, s.y * 0.4, 0), Vector3(s.x - 0.1, s.y * 0.6, s.z - 0.1), "graphite", 0.0, false)
			return [{"shape": "box", "pos": Vector3(0, s.y * 0.5, 0), "size": s}]
		"switch":
			kit.bevel_box(Vector3(0, s.y - 0.03, 0), Vector3(s.x - 0.24, 0.08, s.z - 0.24), "steel", 0.0, false, 0.02)
		"timer":
			kit.box(Vector3(0, 0.085, 0), Vector3(0.026, 0.19, 0.012), "metal_r", 0.0, false)
			kit.cyl(Vector3.ZERO, 0.03, 0.02, "metal_r", false, Basis(Vector3.RIGHT, PI * 0.5), 12)
		"gem":
			_star(kit, m)
	return []

static func crush_h(s: Vector3) -> float:
	return minf(1.4, s.y * 0.35)

static func _cone(kit: WorldKit, p: Vector3, r: float, h: float, m: String) -> void:
	var st := kit._st(p, m)
	for i in 8:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 8.0)
		var na := (a * h + Vector3.UP * r).normalized()
		var nb := (b * h + Vector3.UP * r).normalized()
		CreatorKit3D._tri3(st, p + a * r, p + Vector3.UP * h, p + b * r, na, (na + nb).normalized(), nb, Color(0.6, 0.6, 0.6), Color.WHITE, Color(0.6, 0.6, 0.6), false)

static func _star(kit: WorldKit, m: String) -> void:
	var st := kit._st(Vector3.ZERO, m)
	var pts: Array = []
	for i in 10:
		var a := PI * 0.5 + i * PI / 5.0
		pts.append(Vector3(cos(a), sin(a), 0) * (0.4 if i % 2 == 0 else 0.18))
	for side: float in [-1.0, 1.0]:
		var c := Vector3(0, 0, side * 0.14)
		for i in 10:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[(i + 1) % 10]
			var n := (b - a).cross(c - a).normalized()
			if n.z * side < 0.0:
				n = -n
			CreatorKit3D._tri3(st, a, c, b, n, n, n, Color.WHITE, Color.WHITE, Color.WHITE, side < 0.0)

# ------------------------------------------------------------------ mallas con brillo propio

static func _mi(node: Node3D, nm: String, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	node.add_child(mi)
	return mi

## Piloto: rojo apagado / verde encendido
static func _lamp(node: Node3D, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(node, "Lamp", bm, _glow(Color("e01818")), pos)

static func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.5
	return m

static func set_glow(mi: Node, c: Color) -> void:
	if mi is MeshInstance3D:
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m and m.albedo_color != c:
			m.albedo_color = c
			m.emission = c

## Partes con material propio (flechas, llamas, rayos, pilotos). Van colgadas del nodo móvil.
static func build_fx(body: Node3D, t: String, s: Vector3, cfg: Dictionary) -> void:
	match t:
		"booster", "conveyor":
			var belt := t == "conveyor"
			var w := s.x - (0.26 if belt else 0.22)
			var pm := PlaneMesh.new()
			pm.size = Vector2(w, s.z - (0.2 if belt else 0.06))
			var sm := ShaderMaterial.new()
			sm.shader = FLOW
			sm.set_shader_parameter("dims", pm.size)
			if belt:
				sm.set_shader_parameter("base", Color(0.07, 0.075, 0.085))
				sm.set_shader_parameter("arrow", Color(0.85, 0.62, 0.08))
				sm.set_shader_parameter("glow", 0.0)
				sm.set_shader_parameter("pitch", 1.1)
			_mi(body, "Flow", pm, sm, Vector3(0, s.y + (0.004 if belt else 0.006), 0))
		"fan":
			var h := float(cfg.get("dist", 6.0))
			var cm := CylinderMesh.new()
			cm.height = h
			cm.bottom_radius = minf(s.x, s.z) * 0.42
			cm.top_radius = cm.bottom_radius * 1.05
			cm.cap_top = false
			cm.cap_bottom = false
			cm.radial_segments = 20
			var am := ShaderMaterial.new()
			am.shader = JET
			am.set_shader_parameter("hot", Color(0.55, 0.85, 1.0, 0.16))
			am.set_shader_parameter("cool", Color(0.4, 0.75, 1.0))
			am.set_shader_parameter("speed", 1.6)
			am.set_shader_parameter("tongues", 16.0)
			_mi(body.get_parent(), "Air", cm, am, Vector3(0, s.y + h * 0.5, 0))
		"flame":
			for k in 2:
				var cm2 := CylinderMesh.new()
				cm2.height = maxf(s.y - 0.4, 0.4)
				cm2.bottom_radius = s.x * (0.3 if k == 0 else 0.17)
				cm2.top_radius = s.x * (0.5 if k == 0 else 0.24)
				cm2.cap_top = false
				cm2.cap_bottom = false
				cm2.radial_segments = 14
				var fm := ShaderMaterial.new()
				fm.shader = JET
				fm.set_shader_parameter("hot", Color(1.0, 0.62, 0.08, 0.9) if k == 0 else Color(1.0, 0.86, 0.35, 1.0))
				fm.set_shader_parameter("tongues", 5.0 + k * 2.0)
				_mi(body, "Jet%d" % k, cm2, fm, Vector3(0, 0.38 + cm2.height * 0.5, 0))
		"switch":
			var cm3 := CylinderMesh.new()
			cm3.top_radius = minf(s.x, s.z) * 0.24
			cm3.bottom_radius = cm3.top_radius
			cm3.height = 0.02
			_mi(body, "Lamp", cm3, _glow(Color("e01818")), Vector3(0, s.y + 0.015, 0))
		"sensor":
			var n := maxi(2, int(s.y / 0.5))
			for i in n:
				var bm := BoxMesh.new()
				bm.size = Vector3(s.x - 0.32, 0.02, 0.02)
				_mi(body, "Beam%d" % i, bm, _glow(Color("e01818")), Vector3(0, s.y * (i + 0.6) / n, 0))
		"timer":
			_lamp(body.get_parent(), Vector3(0, 0.52, s.z * 0.5 + 0.02), Vector3(0.5, 0.06, 0.02))
		"combiner":
			_lamp(body, Vector3(0.24, 0.885, s.z * 0.5 + 0.035), Vector3(0.09, 0.09, 0.02))
		"gem":
			var hm := TorusMesh.new()
			hm.inner_radius = 0.3
			hm.outer_radius = 0.34
			hm.rings = 24
			hm.ring_segments = 6
			_mi(body.get_parent(), "Halo", hm, _glow(Color("ffd21f")), Vector3(0, 0.03, 0))
