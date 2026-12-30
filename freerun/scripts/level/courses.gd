class_name Courses
extends RefCounted
## RECORRIDOS DE PARKOUR Y ACROBACIAS. Cada recorrido se diseña pieza a pieza: posición, medidas,
## movimiento previsto, alternativas y superficie de aterrizaje. Las distancias salen de las
## capacidades reales del personaje (MoveTuning y PlayerController):
##   · sprint 8 m/s (se alcanza en ~1,1 s, unos 8 m de carrera); salto corriendo a 6 m/s como
##     mucho, ningún salto sube más de 1,6 m (gravedad real 9,81).
##   · vault automático con SALTO entre 0,30 y 1,35 m: muro fino 0,9 m = speed vault · caja
##     1 × 1,3 m = kong · barandilla 0,65 m en diagonal = lazy · muro largo 0,7 m = subida.
##   · precisión: 3 m en llano; busca borde entre 1,5 y 3,75 m.
##   · wall run desde 5 m/s, 1,15 s como mucho; colgarse llega a 2,12 m sobre los pies.
## Cada recorrido lleva su prueba (tests/course_bot.gd): el personaje real lo completa con los
## mismos controles que el jugador.
##
## Coordenadas locales de un recorrido: origen en la línea de salida, x a la derecha, se corre
## hacia -z (de cara al recorrido), y sobre el suelo del recorrido. En el mundo:
## mundo = ancla + giro(yaw) · local.

const FLOOR_Y := 0.02                  # cara de arriba del pavimento del recorrido
const KIND_NAMES := {"urbano": "Parkour urbano", "vertical": "Parkour vertical", "mortales": "Saltos mortales",
	"acro": "Acrobacias avanzadas", "mixto": "Parkour + mortales"}
const DIFF_NAMES := ["Fácil", "Normal", "Difícil"]

static var _all: Array = []

## Todos los recorridos (definiciones con las piezas en coordenadas locales).
static func all() -> Array:
	if _all.is_empty():
		_all = [_u1_calle_estuco(), _m1_escalera_mortales()]
		_all.append_array(CourseDesigns.all())
	return _all

## Circuito generado en marcha (ProcCourseHost): también se encuentra por su id.
static var generated: Dictionary = {}

static func by_id(id: String) -> Dictionary:
	if not generated.is_empty() and generated.id == id:
		return generated
	for c in all():
		if c.id == id:
			return c
	return {}

# ------------------------------------------------------------------ geometría

static func basis_of(c: Dictionary) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(float(c.yaw)))

static func to_world(c: Dictionary, local: Vector3) -> Vector3:
	return c.anchor + basis_of(c) * local

static func to_local(c: Dictionary, world: Vector3) -> Vector3:
	return basis_of(c).inverse() * (world - c.anchor)

static func dir_of(c: Dictionary) -> Vector3:
	return basis_of(c) * Vector3.FORWARD

## Rectángulo del mundo (x0, z0, x1, z1) que ocupa cada recorrido (el terreno se aplana ahí).
static func footprints(cs: Array = []) -> Array:
	var out: Array = []
	for c in (cs if not cs.is_empty() else all()):
		var hw: float = c.width * 0.5
		var ln := float(c.get("land", c.length))
		var rear := 4.0 if int(c.get("leg", 0)) == 0 else 0.0
		var ho: float = hw + float(c.get("outer", 0.0))      # banda exterior con edificios (a la derecha)
		var pts := [Vector3(-hw, 0, rear), Vector3(ho, 0, rear), Vector3(-hw, 0, -ln), Vector3(ho, 0, -ln)]
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for p in pts:
			var w := to_world(c, p)
			mn = Vector2(minf(mn.x, w.x), minf(mn.y, w.z))
			mx = Vector2(maxf(mx.x, w.x), maxf(mx.y, w.z))
		out.append([mn.x, mn.y, mx.x, mx.y])
	return out

## Huella conjunta de cada circuito por tramos (el interior del cuadrado también queda llano).
static func circuit_rects(cs: Array = []) -> Array:
	var src := cs if not cs.is_empty() else all()
	var fps := footprints(src)
	var by := {}
	for k in src.size():
		var cid := String(src[k].get("circuit", ""))
		if cid == "":
			continue
		var f: Array = fps[k]
		if not by.has(cid):
			by[cid] = f.duplicate()
		else:
			var u: Array = by[cid]
			by[cid] = [minf(u[0], f[0]), minf(u[1], f[1]), maxf(u[2], f[2]), maxf(u[3], f[3])]
	return by.values()

## Choques de la huella de cada recorrido (carril + 1 m de margen) con lo que ya hay en el mundo:
## cualquier sólido que asome más de 25 cm sobre el suelo o agua que no sea del propio recorrido.
## Devuelve ["id: AABB", ...]; vacío = el recorrido cabe limpio.
static func clashes(solids: Array, water: Array, roads: Array = [], only: Array = []) -> Array:
	var out: Array = []
	var cs := all() if only.is_empty() else only
	var fps := footprints(cs)
	for k in cs.size():
		var f: Array = fps[k]
		var c: Dictionary = cs[k]
		var box := AABB(Vector3(f[0] - 1.0, c.anchor.y + 0.25, f[1] - 1.0), Vector3(f[2] - f[0] + 2.0, 6.0, f[3] - f[1] + 2.0))
		for s: AABB in solids:
			if s.intersects(box) and s.end.y > c.anchor.y + 0.25:
				out.append("%s: sólido %s" % [c.id, str(s)])
		for w: AABB in water:
			if c.get("water", false):
				continue
			if w.intersects(box.grow(0.0)) and w.end.y > c.anchor.y - 2.0:
				out.append("%s: agua %s" % [c.id, str(w)])
		# Calles: el eje de la calzada (media calzada: 4-6 m) a menos de 7 m del carril
		for pts: PackedVector2Array in roads:
			for q in pts:
				var dx := maxf(maxf(f[0] - q.x, q.x - f[2]), 0.0)
				var dz := maxf(maxf(f[1] - q.y, q.y - f[3]), 0.0)
				if Vector2(dx, dz).length() < 7.0:
					out.append("%s: calle en %s" % [c.id, str(q)])
					break
		# Otros recorridos
		for k2 in range(k + 1, cs.size()):
			if c.has("circuit") and cs[k2].get("circuit", "") == c.circuit:
				continue                  # los tramos de un circuito se tocan en las esquinas
			var g: Array = fps[k2]
			if Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]).intersects(Rect2(g[0], g[1], g[2] - g[0], g[3] - g[1])):
				out.append("%s: se solapa con %s" % [c.id, cs[k2].id])
	return out

# ------------------------------------------------------------------ piezas

## Pieza: caja de `size` con la base en `base` (centro de la cara de abajo, coordenadas locales).
static func _p(id: String, base: Vector3, size: Vector3, mat: String, move: String, land: String, alt: String, yaw := 0.0, kind := "box") -> Dictionary:
	return {"id": id, "k": kind, "base": base, "size": size, "mat": mat, "yaw": yaw, "move": move, "land": land, "alt": alt}

## Bloque por límites locales (x0..x1, z0..z1, altura h desde y0).
static func _blk(id: String, x0: float, z0: float, x1: float, z1: float, h: float, mat: String, move: String, land: String, alt: String, y0 := 0.0) -> Dictionary:
	return _p(id, Vector3((x0 + x1) * 0.5, y0, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), h, absf(z1 - z0)), mat, move, land, alt)

## Escalera (peldaños + rampa física) desde z0 hasta z1 subiendo de y0 a y1.
static func _stairs(id: String, x: float, z0: float, z1: float, y0: float, y1: float, w: float, mat: String) -> Dictionary:
	var p := _p(id, Vector3(x, y0, z0), Vector3(w, y1 - y0, absf(z1 - z0)), mat, "Subir corriendo", "escalones", "", 0.0, "stairs")
	return p

## Colchonetas de recepción, a ras del suelo (4 cm: no frenan la carrera al salir de ellas).
static func _mats(id: String, x0: float, z0: float, x1: float, z1: float, mat := "mat_blue") -> Dictionary:
	var p := _blk(id, x0, z0, x1, z1, 0.04, mat, "Recepción", "colchoneta", "")
	p.k = "mat"
	return p

## Foso de espuma: recepción muy blanda (cualquier caída).
static func _foam(id: String, x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	var p := _blk(id, x0, z0, x1, z1, 0.04, "mat_red", "Recepción libre", "foso de espuma (recepción blanda)", "")
	p.k = "foam"
	return p

# ------------------------------------------------------------------ recorridos

## U1 · CALLE DEL ESTUCO (urbano, normal). La secuencia del diseño: carrerilla, speed vault, kong,
## lazy por una barandilla en diagonal, subida a una plataforma, wall run con salto de pared,
## dos muros seguidos, escalones hasta la terraza y precisión final entre dos plataformas.
static func _u1_calle_estuco() -> Dictionary:
	var c := {"id": "u1", "name": "Calle del Estuco", "kind": "urbano", "diff": 1, "env": "Calle urbana",
		"anchor": Vector3(-240.0, 0.0, 252.0), "yaw": 0.0, "length": 110.0, "width": 10.0, "floor": "sidewalk",
		"desc": "Fluidez en la calle: dos vaults, lazy, subida, wall run y precisión sin dejar de correr."}
	c.pieces = [
		_p("1 · Muro bajo", Vector3(0, 0, -16.0), Vector3(3.5, 0.9, 0.35), "stucco_w", "Speed Vault",
			"calle (pavimento)", "Kash o salto directo; por los lados se rodea"),
		_p("2 · Jardinera", Vector3(0, 0, -25.0), Vector3(3.0, 1.0, 1.3), "concrete", "Kong Vault",
			"calle", "Dive kong saltando desde más lejos; subirse y saltar"),
		_p("3 · Barandilla en diagonal", Vector3(0, 0, -33.5), Vector3(4.2, 0.65, 0.15), "steel", "Lazy Vault",
			"calle", "Speed vault de frente; precisión sobre la barra", 35.0),
		_blk("4 · Plataforma", -2.0, -39.0, 1.0, -47.0, 0.7, "brutal_w", "Subida (step up)",
			"plataforma 3 × 8 m", "Kong up; precisión desde la barandilla"),
		_blk("5 · Pared de wall run", 1.3, -44.5, 1.9, -58.5, 4.0, "brick", "Wall Run + Wall Jump",
			"calle, a la izquierda de la pared", "Tic-tac; seguir corriendo por la plataforma y saltar"),
		_p("6a · Muro", Vector3(-0.75, 0, -69.0), Vector3(4.5, 0.8, 0.35), "concrete", "Speed Vault",
			"calle", "Step vault o kash"),
		_p("6b · Muro", Vector3(-0.75, 0, -74.5), Vector3(4.5, 0.8, 0.35), "concrete", "Speed Vault",
			"calle", "Dash vault o salto directo"),
		_blk("7a · Escalón", -1.5, -82.0, 1.5, -84.0, 0.6, "concrete_d", "Subida", "escalón 0,6 m", "Salto directo al 2.º"),
		_blk("7b · Escalón", -1.5, -84.0, 1.5, -86.0, 1.2, "concrete_d", "Subida", "escalón 1,2 m", "Kong up desde el suelo"),
		_blk("7c · Terraza", -1.5, -86.0, 1.5, -96.0, 1.8, "brutal", "Subida", "terraza 3 × 10 m a 1,8 m", "Escalada lateral (borde a 1,8 m)"),
		_blk("8 · Plataforma de precisión", -0.8, -98.6, 0.8, -101.0, 1.8, "brutal_w", "Precision Jump (2,6 m)",
			"plataforma 1,6 × 2,4 m", "Salto largo en carrera (también cae dentro); bajar con mortal o rodando"),
	]
	# Guion del bot (y del diseño): [z local donde actuar, acción, carril x]
	c.bot = [[-14.5, "jump", 0.0], [-23.6, "jump", 0.0], [-32.2, "jump", 0.0], [-37.9, "jump", 0.0],
		[-45.6, "wallrun", 0.2], [0.0, "walljump", 0.0], [-67.6, "jump", -0.5], [-73.1, "jump", -0.5],
		[-81.2, "jump", 0.0], [-83.6, "jump", 0.0], [-85.6, "jump", 0.0], [-92.0, "walk", 0.0], [-95.6, "precision", 0.0]]
	c.expect = ["Speed Vault", "Kong Vault", "Lazy Vault|Speed Vault", "Wall Run", "Precision Jump"]   # a tope la barandilla en diagonal se pasa de pasavallas
	c.gates = [-20.0, -40.0, -62.0, -90.0]
	return c

## M1 · ESCALERA DE MORTALES (mortales, normal). Plataformas cada vez más altas con recepción en
## colchonetas: mortal adelante (1 m), mortal atrás en carrera (1,2 m), mortal lateral (0,8 m),
## doble mortal desde 3 m y combinación libre desde 4 m al foso de espuma.
static func _m1_escalera_mortales() -> Dictionary:
	var c := {"id": "m1", "name": "Escalera de Mortales", "kind": "mortales", "diff": 1, "env": "Zona deportiva",
		"anchor": Vector3(-213.5, 0.0, 250.0), "yaw": 0.0, "length": 133.0, "width": 9.0, "floor": "rubber",
		"desc": "Cinco saltos con el aire justo para cada mortal: adelante, atrás, lateral, doble y libre."}
	c.pieces = [
		_stairs("Subida 1", 0.0, -7.0, -10.0, 0.0, 1.0, 4.0, "concrete"),
		_blk("1 · Plataforma 1 m", -2.0, -10.0, 2.0, -16.0, 1.0, "concrete", "Frontflip (salto en carrera)",
			"colchonetas a 3-11 m del borde", "Mortal lateral o backflip parado"),
		_mats("Colchonetas 1", -3.0, -18.5, 3.0, -27.5),
		_stairs("Subida 2", 0.0, -29.0, -32.0, 0.0, 1.2, 4.0, "concrete"),
		_blk("2 · Plataforma 1,2 m", -2.0, -32.0, 2.0, -38.0, 1.2, "concrete", "Gainer (mortal atrás en carrera)",
			"colchonetas a 2-10 m del borde", "Backflip parado en la plataforma (6 m de fondo)"),
		_mats("Colchonetas 2", -3.0, -40.0, 3.0, -49.0),
		_blk("3 · Bloque 0,8 m", -1.5, -56.0, 1.5, -60.0, 0.8, "brutal_w", "Sideflip",
			"colchonetas laterales y al frente", "Aerial o mortal adelante"),
		_mats("Colchonetas 3", -3.5, -61.5, 3.5, -70.0),
		_stairs("Subida 4", 0.0, -71.0, -79.0, 0.0, 4.0, 3.5, "concrete"),
		_blk("4 · Torre 4 m", -2.0, -79.0, 2.0, -82.0, 4.0, "brutal", "Double Front (doble mortal adelante)",
			"colchonetas grandes 7 × 14 m", "Mortal con tirabuzón (Full) o simple con caída larga y rodada"),
		_mats("Colchonetas 4", -3.5, -84.0, 3.5, -98.0),
		_stairs("Subida 5", 0.0, -100.0, -110.0, 0.0, 5.0, 3.5, "concrete"),
		_blk("5 · Torre 5 m", -2.0, -110.0, 2.0, -113.0, 5.0, "brutal", "Combinación libre (doble con tirabuzón, cork...)",
			"foso de espuma 8 × 14 m", "Triple mortal en el foso; caída con rodada"),
		_foam("Foso de espuma", -4.0, -115.0, 4.0, -129.0),
	]
	c.bot = [[-15.2, "flip_front", 0.0], [-36.9, "flip_back", 0.0], [-55.0, "jump", 0.0], [-59.2, "flip_side", 0.0],
		[-81.2, "double_front", 0.0], [-112.2, "double_back", 0.0]]
	c.expect = ["Frontflip|Webster", "Backflip|Gainer|Kong Gainer", "Sideflip", "Double"]
	c.gates = [-29.0, -52.0, -71.0, -100.0]
	return c

# ------------------------------------------------------------------ construcción

## Construye todos los recorridos en el kit del mundo y devuelve los datos para el juego.
func build(wb: WorldBuilder) -> Array:
	var out: Array = []
	for c in all():
		out.append(_build_one(wb, c))
	return out

func _build_one(wb: WorldBuilder, c: Dictionary) -> Dictionary:
	var kit: WorldKit = wb.kit
	var yaw: float = c.yaw
	var hw: float = c.width * 0.5
	var L: float = c.length
	var LL := float(c.get("land", L))
	# Pavimento del recorrido (con bordillo); en los de costa, solo la parte en tierra
	# (tramo intermedio de un circuito: sin los 4 m de detrás, que ya son la esquina del anterior)
	var rear := 4.0 if int(c.get("leg", 0)) == 0 else 0.0
	var custom: bool = c.get("custom", false)   # escenario propio (Arena FREERUN): sin pavimento, bordillos ni arcos
	var mid := to_world(c, Vector3(0, -0.25 + FLOOR_Y * 0.5, (rear - LL) * 0.5))
	if not custom:
		kit.box(mid, Vector3(c.width, 0.5 + FLOOR_Y, LL + rear), c.floor, yaw)
	# Bordillos; si el circuito sigue, se cortan antes de la esquina (para girar sin tropezar)
	var curb_end := LL - float(c.get("corner", 0.0))
	for sd in ([] if custom else [-1.0, 1.0]):
		kit.box(to_world(c, Vector3(sd * (hw + 0.15), 0.06, (rear - curb_end) * 0.5)), Vector3(0.3, 0.12, curb_end + rear), "concrete_d", yaw, false)
		if c.has("circuit"):
			# Línea de luz que marca la ruta a los dos lados (como un circuito iluminado)
			kit.box(to_world(c, Vector3(sd * (hw - 0.35), FLOOR_Y + 0.012, (rear - curb_end) * 0.5)), Vector3(0.14, 0.02, curb_end + rear), "neon_cyan", yaw, false)
	# Arcos de salida y meta (postes fuera del carril, travesaño alto). En un circuito por tramos,
	# solo la salida del primero y la meta del último; en las esquinas, flechas de giro en el suelo.
	var leg := int(c.get("leg", 0))
	var legs := int(c.get("legs", 1))
	if custom:
		pass
	elif leg == 0:
		if c.has("circuit"):
			_arch(kit, c, 0.0, "INICIO")
		else:
			_gate(kit, c, 0.0, "sport_yellow" if c.get("arena", false) else "purple")
	else:
		_turn_arrow(kit, c, 1.2)
	if custom:
		pass
	elif leg == legs - 1:
		if c.has("circuit"):
			_arch(kit, c, -L + 2.0, "META")
		else:
			_gate(kit, c, -L + 2.0, "sport_yellow" if c.get("arena", false) else "neon_violet")
	else:
		for k in 3:
			kit.box(to_world(c, Vector3(0, FLOOR_Y + 0.012, -L + 2.0 - k * 0.6)), Vector3(c.width - 2.0, 0.02, 0.22), "neon_cyan", yaw, false)
	# Marcas de tramo (franjas en el suelo, sin colisión)
	for gz in ([] if custom else c.gates):
		kit.box(to_world(c, Vector3(0, FLOOR_Y + 0.01, gz)), Vector3(c.width - 0.6, 0.02, 0.3), "sport_yellow" if c.get("arena", false) else "purple", yaw, false)
	var base_y := FLOOR_Y
	for p in c.pieces:
		var size: Vector3 = p.size
		var b: Vector3 = p.base
		if String(p.k).begins_with("scn_"):
			_scenery(kit, c, p, base_y)
			continue
		match p.k:
			"stairs":
				var start := to_world(c, Vector3(b.x, base_y + b.y, b.z))
				kit.stairs(start, basis_of(c) * Vector3.FORWARD, size.z, size.y, size.x, p.mat)
			_:
				var center := to_world(c, Vector3(b.x, base_y + b.y + size.y * 0.5, b.z))
				# Arena costera: obstáculos con aspecto de equipamiento real (misma colisión)
				if not (c.get("arena", false) and ArenaBuilder.dress(kit, c, p, center, size, yaw + float(p.yaw))):
					kit.box(center, size, p.mat, yaw + float(p.yaw))
				# Borde marcado en lo alto de las plataformas (lectura del salto)
				if p.k == "box" and size.y >= 0.6 and size.z >= 1.5:
					var edge := to_world(c, Vector3(b.x, base_y + b.y + size.y + 0.01, b.z - size.z * 0.5 + 0.15))
					kit.box(edge, Vector3(size.x, 0.02, 0.3), String(c.get("edge", "purple")), yaw, false)
				if p.k == "foam":
					wb.info.foam.append(_rot_aabb(c, Vector3(b.x, base_y + b.y, b.z), size))
	var gates_w: Array = []
	for gz in c.gates:
		gates_w.append(to_world(c, Vector3(0, base_y, gz)))
	var out := {"id": c.id, "name": c.name, "kind": c.kind, "diff": c.diff, "start": to_world(c, Vector3(0, base_y, 0)),
		"dir": dir_of(c), "yaw": yaw, "width": c.width, "length": L, "gates": gates_w,
		"finish": to_world(c, Vector3(0, base_y, -L + 2.0)), "anchor": c.anchor}
	for k in ["circuit", "circuit_name", "leg", "legs"]:
		if c.has(k):
			out[k] = c[k]
	return out

## Flecha de giro en el suelo a la entrada de un tramo intermedio (marca por dónde seguir).
func _turn_arrow(kit: WorldKit, c: Dictionary, z: float) -> void:
	var yaw: float = c.yaw
	kit.box(to_world(c, Vector3(0, FLOOR_Y + 0.012, z)), Vector3(c.width - 2.0, 0.02, 0.3), "neon_cyan", yaw, false)
	for k in 3:
		var zz := z - 1.2 - k * 1.1
		for sd in [-1.0, 1.0]:
			kit.box(to_world(c, Vector3(sd * 0.45, FLOOR_Y + 0.012, zz)), Vector3(1.2, 0.02, 0.28), "neon_cyan", yaw - sd * 40.0, false)

## Decoración de un recorrido (CourseLane.scenery): grafiti geométrico, jardineras, árboles,
## farolas, contenedores… Barata (pocas cajas, sin luces) y casi toda sin colisión.
func _scenery(kit: WorldKit, c: Dictionary, p: Dictionary, base_y: float) -> void:
	var b: Vector3 = p.base
	var size: Vector3 = p.size
	var yaw: float = float(c.yaw) + float(p.yaw)
	var col: bool = p.get("collide", false)
	var kind := String(p.k).substr(4)
	var bas := Basis(Vector3.UP, deg_to_rad(yaw))
	var at := func(local: Vector3) -> Vector3: return to_world(c, b + Vector3(0, base_y, 0)) + bas * local
	# la decoración de la costa no consume números del generador del mundo (no cambia lo demás)
	var rng_state := kit.rng.state
	_scenery_kind(kit, c, p, kind, size, yaw, col, at, bas, b)
	if kind in ["palm", "rocks", "falls"]:
		kit.rng.state = rng_state

func _scenery_kind(kit: WorldKit, c: Dictionary, p: Dictionary, kind: String, size: Vector3, yaw: float, col: bool, at: Callable, bas: Basis, b: Vector3) -> void:
	match kind:
		"box":
			kit.box(at.call(Vector3(0, size.y * 0.5, 0)), size, p.mat, yaw, col)
		"cyl":
			kit.cyl(at.call(Vector3(0, size.y * 0.5, 0)), size.x, size.y, p.mat, col, Basis(), 10)
		"tree":
			kit.cyl(at.call(Vector3(0, size.y * 0.3, 0)), 0.16, size.y * 0.6, "bark", col, Basis(), 6)
			kit.rock(at.call(Vector3(0, size.y * 0.72, 0)), Vector3(size.x, size.y * 0.5, size.x), "foliage", yaw, false, 0.35, false)
			kit.rock(at.call(Vector3(size.x * 0.22, size.y * 0.92, -size.x * 0.12)), Vector3(size.x * 0.65, size.y * 0.32, size.x * 0.65), "foliage", yaw + 40.0, false, 0.35, false)
		"planter":
			kit.box(at.call(Vector3(0, 0.25, 0)), Vector3(size.x, 0.5, size.z), "concrete_d", yaw, col)
			kit.box(at.call(Vector3(0, 0.51, 0)), Vector3(size.x - 0.2, 0.04, size.z - 0.2), "grass", yaw, false)
			var nb := maxi(1, int(size.x / 1.4))
			for i in nb:
				var xo := -size.x * 0.5 + (i + 0.5) * size.x / nb
				kit.rock(at.call(Vector3(xo, 0.85, 0)), Vector3(0.9, 0.7, minf(size.z - 0.3, 0.9)), "foliage", yaw + i * 33.0, false, 0.35, false)
		"palm":
			# Palmera: tronco algo inclinado y copa de hojas en abanico
			var lean := Basis(Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw)), 0.12)
			kit.cyl(at.call(Vector3(0, size.y * 0.5, 0)), 0.17, size.y, "bark", col, lean, 6)
			var top: Vector3 = at.call(Vector3(0, size.y, 0)) + lean * Vector3(0, size.y * 0.5, 0) - Vector3(0, size.y * 0.5, 0)
			for k in 6:
				var ang := float(k) * TAU / 6.0 + deg_to_rad(yaw)
				var dirv := Vector3(cos(ang), 0, sin(ang))
				kit.rock(top + dirv * size.x * 0.32 + Vector3(0, -0.15, 0), Vector3(size.x * 0.55, 0.22, 0.7), "foliage", rad_to_deg(-ang), false, 0.25, false)
			kit.rock(top, Vector3(0.9, 0.6, 0.9), "foliage", yaw, false, 0.3, false)
		"rocks":
			kit.rock(at.call(Vector3(0, size.y * 0.45, 0)), size, p.mat, yaw + 17.0, col, 0.2, false)
		"falls":
			# Pared de roca con una cascada y su poza (agua de adorno, sin colisión)
			kit.box(at.call(Vector3(0, (size.y + 0.3) * 0.5, 1.2)), Vector3(size.x + 3.0, size.y + 0.3, 2.0), p.mat, yaw, true)
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(size.x * 0.6, size.y)
			mi.mesh = qm
			var wm := ShaderMaterial.new()
			wm.shader = preload("res://shaders/waterfall.gdshader")
			mi.material_override = wm
			mi.position = at.call(Vector3(0, size.y * 0.5 + 0.1, 0.15))
			mi.rotation_degrees.y = yaw + 180.0
			kit.root.add_child(mi)
			kit.cyl(at.call(Vector3(0, 0.07, -1.4)), size.x * 0.55, 0.12, "glass", false, Basis(), 14)
			kit.rock(at.call(Vector3(-size.x * 0.6, 0.3, -1.6)), Vector3(1.4, 0.7, 1.2), "rock", yaw, false, 0.2, false)
			kit.rock(at.call(Vector3(size.x * 0.65, 0.25, -1.3)), Vector3(1.1, 0.6, 1.0), "rock_d", yaw, false, 0.2, false)
		"lamp":
			kit.cyl(at.call(Vector3(0, 2.3, 0)), 0.07, 4.6, "steel", col, Basis(), 6)
			kit.box(at.call(Vector3(0, 4.62, -0.45)), Vector3(0.22, 0.1, 1.0), "steel", yaw, false)
			kit.box(at.call(Vector3(0, 4.55, -0.85)), Vector3(0.3, 0.05, 0.4), "neon_amber", yaw, false)
		"building":
			_building(kit, c, p, at, bas, yaw)
		"banner":
			_banner_tower(kit, c, p, at, bas, yaw)
		"sign":
			_sign(kit, c, p, at, bas, yaw)
		"mural", "paint":
			# Pared de hormigón con grafiti geométrico de colores por las dos caras ("paint": solo el
			# grafiti, sobre la cara de una pared que ya existe, hacia -z local)
			if kind == "mural":
				kit.box(at.call(Vector3(0, size.y * 0.5, 0)), size, p.mat, yaw, col)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(c.id) + str(b))
			var cols := ["neon_pink", "neon_cyan", "neon_amber", "neon_violet", "metal_y", "cont_g", "cont_r", "facade_sky"]
			for face in ([-1.0, 1.0] if kind == "mural" else [-1.0]):
				var zf: float = face * (size.z * 0.5 + 0.015)
				var n := int(size.x / 1.1) + 2
				for i in n:
					var w := rng.randf_range(0.6, 2.2)
					var h := rng.randf_range(0.4, size.y * 0.75)
					var xo := rng.randf_range(-size.x * 0.5 + w * 0.5, size.x * 0.5 - w * 0.5)
					var yo := rng.randf_range(0.25 + h * 0.5, size.y - 0.15 - h * 0.5)
					var rot := rng.randf_range(-35.0, 35.0)
					var m: String = cols[rng.randi() % cols.size()]
					kit.box_basis(at.call(Vector3(xo, yo, zf)), Vector3(w, h, 0.02), bas * Basis(Vector3.BACK, deg_to_rad(rot)), m, false)
				# Franja de firma (trazo largo y fino de otro color)
				var sm: String = cols[rng.randi() % cols.size()]
				kit.box_basis(at.call(Vector3(0, size.y * 0.35, zf * 1.02)), Vector3(size.x * 0.8, 0.12, 0.02), bas * Basis(Vector3.BACK, deg_to_rad(rng.randf_range(-8.0, 8.0))), sm, false)

## Edificio de hormigón de 2-3 plantas junto al circuito (size: frente × alto × fondo; la fachada
## mira a -z local). Escalonado para que todos sus tejados se alcancen desde el suelo: anexo de 3 m
## en un extremo, cuerpo de `alto` m y, si es alto, una planta retranqueada encima. Ventanas por
## planta, remates amarillos de seguridad en los bordes, depósito de agua y barandilla.
func _building(kit: WorldKit, c: Dictionary, p: Dictionary, at: Callable, bas: Basis, yaw: float) -> void:
	var w: float = p.size.x
	var h: float = p.size.y
	var d: float = p.size.z
	var bury := 2.0                                   # enterrado: el terreno de alrededor no es llano
	var mat := String(p.mat)
	var aw := 3.0                                     # anexo de 3 m (primer escalón)
	var mw := w - aw
	var mx := aw * 0.5                                # el cuerpo, desplazado hacia +x
	kit.box(at.call(Vector3(-w * 0.5 + aw * 0.5, (3.0 - bury) * 0.5, 0)), Vector3(aw, 3.0 + bury, d), "concrete_d", yaw, true)
	# Cajón de madera de 1,2 m pegado al anexo: escalón para subir desde la acera
	kit.box(at.call(Vector3(-w * 0.5 + aw * 0.5, 0.6, -d * 0.5 - 0.45)), Vector3(aw - 0.4, 1.2, 0.9), "wood", yaw, true)
	kit.box(at.call(Vector3(mx, (h - bury) * 0.5, 0)), Vector3(mw, h + bury, d), mat, yaw, true)
	var top := h
	if h >= 6.0:
		# Planta retranqueada (3 m más) sobre la mitad de atrás del cuerpo
		kit.box(at.call(Vector3(mx + mw * 0.15, h + 1.5, d * 0.2)), Vector3(mw * 0.6, 3.0, d * 0.5), mat, yaw, true)
		top = h + 3.0
	# Ventanas: una banda de cristal por planta en la fachada (y en el anexo)
	var floors := int(h / 3.0)
	for f in floors:
		kit.box(at.call(Vector3(mx, f * 3.0 + 1.7, -d * 0.5 - 0.03)), Vector3(mw - 1.2, 1.2, 0.05), "glass", yaw, false)
		for k in int((mw - 1.2) / 2.4):
			kit.box(at.call(Vector3(mx - (mw - 1.2) * 0.5 + 2.4 * (k + 1), f * 3.0 + 1.7, -d * 0.5 - 0.06)), Vector3(0.14, 1.3, 0.06), mat, yaw, false)
	# Remates amarillos de seguridad en el borde de los tejados (frente y lados)
	for e in [[Vector3(mx, h + 0.06, -d * 0.5 + 0.15), Vector3(mw, 0.12, 0.3)],
			[Vector3(-w * 0.5 + aw * 0.5, 3.06, -d * 0.5 + 0.15), Vector3(aw, 0.12, 0.3)],
			[Vector3(mx - mw * 0.5 + 0.15, h + 0.06, 0), Vector3(0.3, 0.12, d)],
			[Vector3(mx + mw * 0.5 - 0.15, h + 0.06, 0), Vector3(0.3, 0.12, d)]]:
		kit.box(at.call(e[0]), e[1], "metal_y", yaw, false)
	# Barandilla en el borde del tejado alto y depósito de agua
	for k in 2:
		kit.box(at.call(Vector3(mx, top + 0.5 + k * 0.45, -d * 0.5 + 0.3 + (d * 0.2 if top > h else 0.0) + (d * 0.0))), Vector3(mw * (0.6 if top > h else 1.0) - 0.4, 0.06, 0.06), "steel", yaw, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(c.id) + str(p.base))
	var tx := mx + rng.randf_range(-mw * 0.3, mw * 0.3)
	kit.cyl(at.call(Vector3(tx, top + 0.25, d * 0.15)), 0.5, 0.5, "steel", false, Basis(), 6)
	kit.cyl(at.call(Vector3(tx, top + 1.3, d * 0.15)), 1.0, 1.6, "cont_w" if rng.randf() < 0.5 else "metal", false, Basis(), 10)
	# Grafiti en la planta baja (a veces)
	if rng.randf() < 0.6:
		var cols := ["neon_pink", "neon_cyan", "neon_amber", "neon_violet", "cont_g", "facade_sky"]
		for i in 4:
			var gw := rng.randf_range(0.8, 2.0)
			kit.box_basis(at.call(Vector3(mx + rng.randf_range(-mw * 0.35, mw * 0.35), rng.randf_range(0.5, 1.2), -d * 0.5 - 0.04)),
				Vector3(gw, rng.randf_range(0.3, 0.8), 0.02), bas * Basis(Vector3.BACK, deg_to_rad(rng.randf_range(-30.0, 30.0))), cols[rng.randi() % cols.size()], false)

## Torre con pancarta morada de un corredor (hito visual del circuito). Escalonada como los
## edificios (3 / 6 / 9 m) para que su azotea también se alcance; la pancarta no tiene colisión.
func _banner_tower(kit: WorldKit, c: Dictionary, p: Dictionary, at: Callable, bas: Basis, yaw: float) -> void:
	var w: float = p.size.x
	var d: float = p.size.z
	var bury := 2.0
	for k in 3:
		var hh := 3.0 * (k + 1)
		var ww := w - k * 1.0
		kit.box(at.call(Vector3(k * 0.5, (hh - bury) * 0.5, k * 0.6)), Vector3(ww, hh + bury, d - k * 1.2), "brutal", yaw, true)
		kit.box(at.call(Vector3(k * 0.5, hh + 0.06, k * 0.6 - (d - k * 1.2) * 0.5 + 0.15)), Vector3(ww, 0.12, 0.3), "metal_y", yaw, false)
	# Pancarta: tela morada colgada de la fachada con la silueta blanca de un corredor
	var bz := -d * 0.5 - 0.06
	var bh := 6.0
	var cy := 5.2
	kit.box(at.call(Vector3(0, cy, bz)), Vector3(w * 0.7, bh, 0.04), "purple", yaw, false)
	kit.box(at.call(Vector3(0, cy + bh * 0.5 + 0.1, bz - 0.05)), Vector3(w * 0.8, 0.14, 0.14), "steel", yaw, false)
	var fz := bz - 0.04
	var limb := func(a: Vector2, b: Vector2, t: float) -> void:
		var m := (a + b) * 0.5
		var v := b - a
		kit.box_basis(at.call(Vector3(m.x, cy + m.y, fz)), Vector3(v.length(), t, 0.02), bas * Basis(Vector3.BACK, atan2(v.y, v.x)), "cont_w", false)
	kit.cyl(at.call(Vector3(0.55, cy + 2.05, fz)), 0.32, 0.03, "cont_w", false, Basis(Vector3.RIGHT, PI * 0.5), 10)
	limb.call(Vector2(0.4, 1.65), Vector2(-0.2, 0.2), 0.42)       # tronco inclinado hacia delante
	limb.call(Vector2(0.35, 1.45), Vector2(1.2, 1.0), 0.2)        # brazo delantero
	limb.call(Vector2(1.2, 1.0), Vector2(1.6, 1.5), 0.18)
	limb.call(Vector2(0.3, 1.4), Vector2(-0.5, 1.0), 0.2)         # brazo de atrás
	limb.call(Vector2(-0.5, 1.0), Vector2(-0.9, 0.55), 0.18)
	limb.call(Vector2(-0.2, 0.2), Vector2(0.7, -0.6), 0.24)       # pierna delantera
	limb.call(Vector2(0.7, -0.6), Vector2(0.6, -1.6), 0.2)
	limb.call(Vector2(-0.2, 0.2), Vector2(-1.0, -0.4), 0.24)      # pierna de atrás
	limb.call(Vector2(-1.0, -0.4), Vector2(-1.7, -0.1), 0.2)

## Letrero grande pintado en una pared (Label3D sobre la fachada que mira a -z local), con una
## corona encima. p.mat = texto.
func _sign(kit: WorldKit, c: Dictionary, p: Dictionary, at: Callable, bas: Basis, yaw: float) -> void:
	var lb := Label3D.new()
	lb.text = String(p.mat)
	lb.font_size = 256
	lb.pixel_size = p.size.y / 256.0 * 0.9
	lb.modulate = Color(0.25, 0.75, 1.0)
	lb.outline_size = 40
	lb.outline_modulate = Color(0.05, 0.1, 0.35)
	lb.uppercase = true
	lb.double_sided = false
	lb.no_depth_test = false
	lb.position = at.call(Vector3(0, p.size.y * 0.5, -0.05))
	lb.basis = bas * Basis(Vector3.UP, PI)            # el texto se lee desde -z (la fachada)
	kit.root.add_child(lb)
	# Corona amarilla encima de las letras
	var cy: float = p.size.y + 0.5
	kit.box(at.call(Vector3(0, cy, -0.04)), Vector3(2.2, 0.35, 0.03), "neon_amber", yaw, false)
	for k in 3:
		var xo := (k - 1) * 0.9
		kit.box_basis(at.call(Vector3(xo, cy + 0.45, -0.04)), Vector3(0.5, 0.5, 0.03), bas * Basis(Vector3.BACK, PI * 0.25), "neon_amber", false)

## Arco de salida o meta de un circuito: postes de neón azul, banda de cuadros y letrero.
func _arch(kit: WorldKit, c: Dictionary, z: float, text: String) -> void:
	var hw: float = c.width * 0.5 + 0.6
	var yaw: float = c.yaw
	for sd in [-1.0, 1.0]:
		kit.box(to_world(c, Vector3(sd * hw, 2.1, z)), Vector3(0.5, 4.2, 0.5), "brutal_d", yaw)
		kit.box(to_world(c, Vector3(sd * (hw - 0.27), 2.1, z)), Vector3(0.06, 3.9, 0.2), "neon_cyan", yaw, false)
	kit.box(to_world(c, Vector3(0, 4.45, z)), Vector3(hw * 2.0 + 0.5, 0.9, 0.5), "brutal_d", yaw, false)
	kit.box(to_world(c, Vector3(0, 3.98, z)), Vector3(hw * 2.0 - 0.5, 0.06, 0.55), "neon_cyan", yaw, false)
	# Banda de cuadros blancos y negros por las dos caras
	var n := int(hw * 2.0 / 0.5)
	for i in n:
		for r in 2:
			var m := "cont_w" if (i + r) % 2 == 0 else "brutal_d"
			if m == "brutal_d":
				continue
			for f in [-1.0, 1.0]:
				kit.box(to_world(c, Vector3(-hw + 0.25 + i * 0.5, 4.2 + r * 0.45, z + f * 0.27)), Vector3(0.5, 0.45, 0.02), m, yaw, false)
	for f in [-1.0, 1.0]:
		var lb := Label3D.new()
		lb.text = text
		lb.font_size = 200
		lb.pixel_size = 0.006
		lb.modulate = Color(0.3, 0.85, 1.0)
		lb.outline_size = 30
		lb.outline_modulate = Color(0.02, 0.08, 0.25)
		lb.double_sided = false
		lb.position = to_world(c, Vector3(0, 5.35, z + f * 0.3))
		lb.basis = basis_of(c) * Basis(Vector3.UP, 0.0 if f > 0 else PI)
		kit.root.add_child(lb)

func _rot_aabb(c: Dictionary, b: Vector3, size: Vector3) -> AABB:
	var a := AABB(to_world(c, b + Vector3(-size.x * 0.5, 0, -size.z * 0.5)), Vector3.ZERO)
	for corner in [Vector3(size.x * 0.5, size.y, -size.z * 0.5), Vector3(-size.x * 0.5, size.y, size.z * 0.5), Vector3(size.x * 0.5, size.y, size.z * 0.5)]:
		a = a.expand(to_world(c, b + corner))
	a.position.y -= 1.0
	a.size.y += 3.0
	return a

func _gate(kit: WorldKit, c: Dictionary, z: float, accent: String) -> void:
	var hw: float = c.width * 0.5 + 0.6
	var m := "graphite" if c.get("arena", false) else "steel"
	for sd in [-1.0, 1.0]:
		kit.box(to_world(c, Vector3(sd * hw, 1.9, z)), Vector3(0.3, 3.8, 0.3), m, c.yaw)
	kit.box(to_world(c, Vector3(0, 3.9, z)), Vector3(hw * 2.0 + 0.3, 0.3, 0.3), m, c.yaw, false)
	kit.box(to_world(c, Vector3(0, 3.62, z)), Vector3(hw * 2.0 - 0.4, 0.18, 0.06), accent, c.yaw, false)

# ------------------------------------------------------------------ ficha técnica

## Ficha técnica de un recorrido (Markdown): cada pieza con su posición en el mundo, medidas,
## distancias al anterior y al siguiente, movimiento previsto, aterrizaje y alternativas.
static func sheet(c: Dictionary) -> String:
	var s := "## %s · %s · %s\n\n" % [c.name, KIND_NAMES[c.kind], DIFF_NAMES[c.diff]]
	s += "%s\n\nEntorno: %s · Salida en (%.1f, %.1f) mirando a %s · Longitud %d m · Ancho %d m\n\n" % [c.desc, c.env,
		c.anchor.x, c.anchor.z, _heading(dir_of(c)), int(c.length), int(c.width)]
	s += "| Pieza | Posición (x, y, z) | Ancho × alto × fondo | Desde la anterior | Hasta la siguiente | Movimiento | Aterrizaje | Alternativas |\n"
	s += "|---|---|---|---|---|---|---|---|\n"
	var ps: Array = c.pieces.filter(func(q): return String(q.id) != "")
	for i in ps.size():
		var p: Dictionary = ps[i]
		var w := to_world(c, p.base + Vector3(0, FLOOR_Y, 0))
		var prev := "salida %.1f m" % absf(_near_z(p)) if i == 0 else "%.1f m" % _gap(ps[i - 1], p)
		var nxt := "meta %.1f m" % absf(-float(c.length) + 2.0 - _far_z(p)) if i == ps.size() - 1 else "%.1f m" % _gap(p, ps[i + 1])
		s += "| %s | (%.1f, %.2f, %.1f) | %.2f × %.2f × %.2f | %s | %s | %s | %s | %s |\n" % [p.id, w.x, w.y, w.z,
			p.size.x, p.size.y, p.size.z, prev, nxt, p.move, p.land, p.alt]
	s += "\nColisión: cajas exactas (BoxShape3D) en todas las piezas; escaleras con rampa física.\n"
	s += "Espacio libre: carril de %d m de ancho sin elementos fuera de las piezas; arcos de salida y meta fuera del carril.\n\n" % int(c.width)
	return s

static func _near_z(p: Dictionary) -> float:
	return float(p.base.z) + float(p.size.z) * 0.5 if p.k != "stairs" else float(p.base.z)

static func _far_z(p: Dictionary) -> float:
	return float(p.base.z) - float(p.size.z) * 0.5 if p.k != "stairs" else float(p.base.z) - float(p.size.z)

static func _gap(a: Dictionary, b: Dictionary) -> float:
	return maxf(_far_z(a) - _near_z(b), 0.0)

static func _heading(d: Vector3) -> String:
	var a := rad_to_deg(atan2(d.x, -d.z))
	var names := ["norte", "noreste", "este", "sureste", "sur", "suroeste", "oeste", "noroeste"]
	return names[int(round(fposmod(a, 360.0) / 45.0)) % 8]
