class_name ArenaBuilder
extends RefCounted
## Arena costera de parkour del modo de circuitos generados: la arquitectura PERMANENTE que rodea
## al recorrido procedural (que sigue generándose distinto cada vez en el carril central).
##
##  · Cubierta de hormigón sobre el mar con juntas, cambios de tono y marcas deportivas.
##  · Lado izquierdo: jardineras, terraza elevada con escaleras, palmeras, bancos, farolas y el
##    gran muro con el logotipo FREERUN.
##  · Lado derecho: estructuras de entrenamiento (barras, cajas de madera, muretes, plataformas),
##    zonas de recepción de caucho y barandilla de vidrio con vistas al mar abierto.
##  · Fondo: torre principal (hormigón y metal, plataformas, focos y estandarte vertical
##    FREERUN), y una ciudad costera con puerto y montañas (tarjetas baratas, sin colisión).
##
## Todo fuera del carril (|x| > 5,6 m) y de su zona de rutas alternativas; las piezas jugables son
## cajas simples con colisión; la decoración no colisiona. Se fusiona por material (WorldKit).

const LANE_CLEAR := 5.6        # nada de la arena dentro de este medio ancho (el carril mide 10 m)
const LEFT := -24.0            # borde izquierdo de la cubierta (hacia la isla)
const RIGHT := 16.0            # borde derecho (mar abierto)
const DECK_Y := -0.02          # cara de arriba de la cubierta (el pavimento del carril queda 4 cm más alto)

static var _c: Dictionary
## Volúmenes sólidos que añadió la última arena (las pruebas comprueban que ninguno invade el carril)
static var last_solids: Array[AABB] = []
static var _kit: WorldKit

static func _w(x: float, y: float, z: float) -> Vector3:
	return Courses.to_world(_c, Vector3(x, y, z))

## Caja por límites locales (x, y, z mínimos y máximos).
static func _bx(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String, col := true) -> void:
	_kit.box(_w((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)), mat, float(_c.yaw), col)

static func _label(text: String, local: Vector3, face_yaw: float, px: float, col: Color, outline: Color, parent: Node3D, fsize := 160) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = fsize
	lb.pixel_size = px
	lb.modulate = col
	lb.outline_size = 24
	lb.outline_modulate = outline
	lb.double_sided = false
	lb.shaded = false
	lb.position = _w(local.x, local.y, local.z)
	lb.basis = Courses.basis_of(_c) * Basis(Vector3.UP, deg_to_rad(face_yaw))
	lb.visibility_range_end = 260.0
	parent.add_child(lb)

## Construye la arena alrededor del circuito `c` (def ya colocado: anchor, yaw, length).
## `kit` es el del recorrido (colisiones y escaleras del jugador); `far` el del paisaje lejano.
static func build(kit: WorldKit, far: WorldKit, c: Dictionary) -> void:
	_c = c
	_kit = kit
	var s0 := kit.solids.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242                      # la arquitectura es fija; el recorrido es lo que cambia
	var L := float(c.length)
	var zf := 14.0
	var zb := -(L + 20.0)
	_deck(rng, L, zf, zb)
	_lane_edges(L)
	_left_side(rng, L)
	_right_side(rng, L)
	_tower(L)
	_entrance(zf)
	_kit = far
	_skyline(rng, L, zb)
	_kit = kit
	last_solids = kit.solids.slice(s0)

# ------------------------------------------------------------------ cubierta

static func _deck(rng: RandomNumberGenerator, L: float, zf: float, zb: float) -> void:
	# Losa principal (con colisión) y su canto oscuro hacia el mar, sobre pilares
	_bx(LEFT, RIGHT, DECK_Y - 1.0, DECK_Y, zb, zf, "arena_deck")
	_bx(LEFT - 0.05, RIGHT + 0.05, DECK_Y - 1.6, DECK_Y - 0.95, zb - 0.05, zf + 0.05, "arena_conc_d", false)
	var z := zf - 4.0
	while z > zb + 2.0:
		for x in [LEFT + 1.5, RIGHT - 1.5]:
			_kit.cyl(_w(x, -4.0, z), 0.55, 6.0, "arena_conc_d", false, Basis(), 8)
		z -= 12.0
	# (las juntas las dibuja la propia textura del hormigón; aquí solo cambios de tono)
	# Variación de tono: algunas losas algo más claras (hormigón vertido en días distintos)
	for i in 18:
		var side := -1.0 if i % 3 != 0 else 1.0
		var gx: float = (LEFT + 4.0 * (1 + rng.randi() % 4)) if side < 0 else (LANE_CLEAR + 0.4 + 4.0 * (rng.randi() % 2))
		var gz := zf - 4.0 - 4.0 * float(rng.randi() % int((zf - zb) / 4.0 - 2))
		_bx(gx + 0.05, gx + 3.95, DECK_Y, DECK_Y + 0.004, gz - 3.95, gz - 0.05, "arena_deck_l" if i % 2 == 0 else "arena_deck_d", false)

# ------------------------------------------------------------------ bordes del carril

static func _lane_edges(L: float) -> void:
	# Izquierda: jardineras bajas de hormigón con vegetación (con huecos para pasar)
	var z := 8.0
	var k := 0
	while z > -L - 4.0:
		var z1 := z - 10.0
		var x0 := -LANE_CLEAR - 1.3
		_bx(x0, -LANE_CLEAR, DECK_Y, 0.55, z1, z, "arena_conc")
		_bx(x0 - 0.03, -LANE_CLEAR + 0.03, 0.55, 0.6, z1 - 0.03, z + 0.03, "arena_conc_d", false)
		_bx(x0 + 0.12, -LANE_CLEAR - 0.12, 0.6, 0.62, z1 + 0.12, z - 0.12, "grass", false)
		for j in 4:
			var bz := z - 1.2 - j * 2.5
			_kit.rock(_w(x0 + 0.65, 0.95, bz), Vector3(1.0, 0.75, 1.3), "foliage", float(j * 37 + k * 11), false, 0.35, false)
		z = z1 - 3.0
		k += 1
	# Derecha: barandilla de acero pintado en grafito (tramos con huecos)
	z = 8.0
	while z > -L - 4.0:
		_railing_z(LANE_CLEAR + 0.4, z, z - 9.0, 1.05, true)
		z -= 12.0
	# Marcas deportivas discretas a los lados de la pista (amarillo)
	for sd in [-1.0, 1.0]:
		_bx(sd * (LANE_CLEAR - 0.05) - 0.04, sd * (LANE_CLEAR - 0.05) + 0.04, DECK_Y, 0.0, -L - 2.0, 6.0, "sport_yellow", false)

## Barandilla a lo largo de z en x: postes, pasamanos, travesaño y (opcional) vidrio.
static func _railing_z(x: float, z0: float, z1: float, h: float, col: bool, glass := false) -> void:
	if col:
		_kit.collider(_w(x, h * 0.5, (z0 + z1) * 0.5), Vector3(0.1, h, absf(z1 - z0)), float(_c.yaw))
	var n := maxi(1, int(absf(z1 - z0) / 1.8))
	for i in n + 1:
		var zz := lerpf(z0, z1, float(i) / n)
		_bx(x - 0.04, x + 0.04, DECK_Y, h, zz - 0.04, zz + 0.04, "graphite", false)
	_bx(x - 0.05, x + 0.05, h - 0.06, h, z1, z0, "graphite", false)
	if glass:
		_bx(x - 0.015, x + 0.015, 0.12, h - 0.1, z1 + 0.05, z0 - 0.05, "glass", false)
	else:
		_bx(x - 0.025, x + 0.025, h * 0.5 - 0.025, h * 0.5 + 0.025, z1, z0, "graphite", false)

static func _railing_x(z: float, x0: float, x1: float, y0: float, h: float) -> void:
	var n := maxi(1, int(absf(x1 - x0) / 1.8))
	for i in n + 1:
		var xx := lerpf(x0, x1, float(i) / n)
		_bx(xx - 0.04, xx + 0.04, y0, y0 + h, z - 0.04, z + 0.04, "graphite", false)
	_bx(x0, x1, y0 + h - 0.06, y0 + h, z - 0.05, z + 0.05, "graphite", false)
	_bx(x0, x1, y0 + h * 0.5 - 0.025, y0 + h * 0.5 + 0.025, z - 0.025, z + 0.025, "graphite", false)

# ------------------------------------------------------------------ lado izquierdo (hacia la isla)

static func _left_side(rng: RandomNumberGenerator, L: float) -> void:
	# Terraza elevada de hormigón (1,2 m) con escaleras, palmeras y bancos
	var tz0 := 2.0
	var tz1 := -L * 0.42
	_terrace(-24.0, -15.0, tz0, tz1, 1.2)
	var tz2 := tz1 - 8.0
	var tz3 := -L + 2.0
	if tz2 - tz3 > 8.0:
		_terrace(-24.0, -17.0, tz2, tz3, 2.0)
	# Muro principal con el logotipo FREERUN, entre las dos terrazas, de cara a la pista
	var lz := (tz1 + tz2) * 0.5
	_bx(-23.6, -22.6, DECK_Y, 4.6, lz - 8.0, lz + 8.0, "arena_conc")
	_bx(-23.65, -22.55, 4.6, 4.75, lz - 8.05, lz + 8.05, "arena_conc_d", false)
	_bx(-22.6, -22.56, 0.9, 1.0, lz - 7.6, lz + 7.6, "sport_yellow", false)
	_bx(-22.6, -22.56, 3.95, 4.02, lz - 7.6, lz + 7.6, "sport_yellow", false)
	_label("FREERUN", Vector3(-22.54, 2.85, lz), 90.0, 0.012, Color(1.0, 0.8, 0.1), Color(0.05, 0.05, 0.06), _kit.root, 220)
	_label("PARKOUR · FREERUNNING · TRICKING", Vector3(-22.54, 1.3, lz), 90.0, 0.004, Color(0.95, 0.95, 0.95), Color(0.05, 0.05, 0.06), _kit.root, 120)
	# Bancos y farolas por la zona baja; jardineras con palmeras junto al muro
	var z := -2.0
	while z > -L:
		_bench(-11.5, z)
		_lamp(-9.2, z - 3.0, 1.0)
		z -= 14.0
	z = lz + 10.0
	for i in 2:
		var pz := z if i == 0 else lz - 10.0
		_bx(-22.0, -19.6, DECK_Y, 0.6, pz - 1.2, pz + 1.2, "arena_conc")
		_bx(-21.9, -19.7, 0.6, 0.62, pz - 1.1, pz + 1.1, "grass", false)
		_palm(-20.8, pz, 6.5 + rng.randf() * 1.5, 0.6)

static func _terrace(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	_bx(x0, x1, DECK_Y, h, z1, z0, "arena_conc")
	_bx(x0 - 0.04, x1 + 0.04, h, h + 0.06, z1 - 0.04, z0 + 0.04, "arena_conc_d", false)
	_bx(x1 - 0.02, x1 + 0.01, h - 0.22, h - 0.14, z1, z0, "sport_yellow", false)
	# Escalera de subida desde la pista (lado de la pista, a mitad de la terraza)
	var sz := (z0 + z1) * 0.5
	var run := h / 0.18 * 0.3
	_kit.stairs(_w(x1 + run, DECK_Y, sz), Courses.basis_of(_c) * Vector3.LEFT, run, h, 2.4, "arena_conc_d")
	_railing_x(z0 - 0.15, x0 + 0.3, x1 - 0.3, h, 1.0)
	_railing_x(z1 + 0.15, x0 + 0.3, x1 - 0.3, h, 1.0)
	# Palmeras y bancos arriba
	var z := z0 - 3.0
	var i := 0
	while z > z1 + 2.0:
		if absf(z - sz) > 2.5:
			if i % 2 == 0:
				_bx(x0 + 1.0, x0 + 2.6, h, h + 0.5, z - 0.8, z + 0.8, "arena_conc")
				_bx(x0 + 1.1, x0 + 2.5, h + 0.5, h + 0.52, z - 0.7, z + 0.7, "grass", false)
				_palm(x0 + 1.8, z, 6.0 + float(i % 3), h + 0.5)
			else:
				_bench(x0 + 4.0, z, h)
		z -= 5.0
		i += 1

static func _palm(x: float, z: float, h: float, y0: float) -> void:
	var lean := Basis(Vector3.FORWARD, 0.1 * (1.0 if int(z) % 2 == 0 else -1.0))
	_kit.cyl(_w(x, y0 + h * 0.5, z), 0.17, h, "bark", true, lean, 6)
	var top := _w(x, y0, z) + lean * Vector3(0, h, 0)
	for k in 7:
		var ang := float(k) * TAU / 7.0
		var dirv := Vector3(cos(ang), 0, sin(ang))
		_kit.rock(top + dirv * 1.0 + Vector3(0, -0.2, 0), Vector3(2.0, 0.2, 0.6), "foliage", rad_to_deg(-ang), false, 0.25, false)
	_kit.rock(top, Vector3(0.8, 0.5, 0.8), "foliage", 0.0, false, 0.3, false)

static func _bench(x: float, z: float, y0 := DECK_Y) -> void:
	_bx(x - 0.25, x + 0.25, y0, y0 + 0.4, z - 0.9, z - 0.7, "arena_conc_d", false)
	_bx(x - 0.25, x + 0.25, y0, y0 + 0.4, z + 0.7, z + 0.9, "arena_conc_d", false)
	_bx(x - 0.3, x + 0.3, y0 + 0.4, y0 + 0.47, z - 1.1, z + 1.1, "arena_wood")

static func _lamp(x: float, z: float, face: float) -> void:
	_kit.cyl(_w(x, 2.4, z), 0.07, 4.8, "graphite", false, Basis(), 6)
	_bx(x, x + face * 0.9, 4.75, 4.85, z - 0.08, z + 0.08, "graphite", false)
	_bx(x + face * 0.55, x + face * 0.95, 4.7, 4.75, z - 0.12, z + 0.12, "lamp_glow", false)

# ------------------------------------------------------------------ lado derecho (mar abierto)

static func _right_side(rng: RandomNumberGenerator, L: float) -> void:
	# Barandilla con vidrio sobre el mar
	_railing_z(RIGHT - 0.3, 12.0, -L - 18.0, 1.1, true, true)
	# Estaciones de entrenamiento repartidas: barras, cajas de madera, muretes y recepciones
	var z := 2.0
	var k := 0
	while z > -L + 6.0:
		match k % 4:
			0: _bar_rig(9.0, 14.5, z)
			1: _box_park(rng, z)
			2: _wall_park(z)
			3: _landing_zone(z)
		z -= 13.0
		k += 1

static func _bar_rig(x0: float, x1: float, z: float) -> void:
	# Pórtico de barras de entrenamiento (tres alturas) con soportes visibles
	for xx in [x0, (x0 + x1) * 0.5, x1]:
		_bx(xx - 0.08, xx + 0.08, DECK_Y, 2.8, z - 0.08, z + 0.08, "graphite")
		_bx(xx - 0.25, xx + 0.25, DECK_Y, 0.06, z - 0.25, z + 0.25, "graphite", false)
	_kit.pipe(_w(x0, 1.6, z), _w((x0 + x1) * 0.5, 1.6, z), 0.03, "steel", true)
	_kit.pipe(_w((x0 + x1) * 0.5, 2.25, z), _w(x1, 2.25, z), 0.03, "steel", true)
	_kit.pipe(_w(x0, 2.75, z), _w(x1, 2.75, z), 0.035, "graphite", false)
	_bx(x0 - 0.5, x1 + 0.5, DECK_Y, 0.04, z - 2.4, z - 0.6, "rubber", false)
	_bx(x0 - 0.5, x1 + 0.5, DECK_Y, 0.04, z + 0.6, z + 2.4, "rubber", false)

static func _box_park(rng: RandomNumberGenerator, z: float) -> void:
	# Cajas de salto de madera reforzada de varias alturas
	var specs := [[8.6, 0.6, 1.2], [10.4, 0.9, 1.2], [12.2, 1.2, 1.2], [13.9, 0.45, 1.6]]
	for s in specs:
		var x: float = s[0]
		var h: float = s[1]
		var d: float = s[2]
		var zz := z + rng.randf_range(-1.0, 1.0)
		_wood_box(_w(x, DECK_Y + h * 0.5, zz), Vector3(1.4, h, d), float(_c.yaw))

static func _wall_park(z: float) -> void:
	# Muretes de hormigón arquitectónico (bajo, medio, alto) y plataforma con borde amarillo
	_conc_wall(_w(8.8, DECK_Y + 0.55, z), Vector3(3.0, 1.1, 0.35), float(_c.yaw))
	_conc_wall(_w(12.6, DECK_Y + 0.75, z - 2.0), Vector3(3.0, 1.5, 0.4), float(_c.yaw))
	_conc_wall(_w(10.5, DECK_Y + 1.1, z + 3.0), Vector3(4.0, 2.2, 0.45), float(_c.yaw))
	_bx(8.0, 14.6, DECK_Y, 0.04, z - 5.0, z - 3.2, "rubber", false)

static func _landing_zone(z: float) -> void:
	# Plataforma alta de despegue con escalera y zona de recepción de caucho
	_bx(9.0, 12.0, DECK_Y, 1.6, z + 1.0, z + 4.0, "arena_conc")
	_bx(8.96, 12.04, 1.6, 1.66, z + 0.96, z + 4.04, "arena_conc_d", false)
	_bx(9.0, 12.0, 1.66, 1.68, z + 0.96, z + 1.2, "sport_yellow", false)
	_kit.stairs(_w(13.6 + 1.6, DECK_Y, z + 2.5), Courses.basis_of(_c) * Vector3.LEFT, 3.2, 1.6, 1.4, "arena_conc_d")
	_bx(8.4, 14.8, DECK_Y, 0.05, z - 5.0, z + 0.6, "rubber", false)
	for i in 3:
		_bx(8.6, 14.6, 0.05, 0.056, z - 1.0 - i * 1.4, z - 0.92 - i * 1.4, "sport_orange", false)

# ------------------------------------------------------------------ obstáculos (familias reconocibles)

## Caja de salto de madera: tablero, cantos reforzados oscuros y asideros. Colisión = la caja.
static func _wood_box(center: Vector3, size: Vector3, yaw: float, col := true) -> void:
	var k := _kit
	k.box(center, size, "arena_wood", yaw, col)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var h := size * 0.5
	var t := 0.05
	# Cantos verticales reforzados (sobresalen 1 cm)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(sx * (h.x - t * 0.5 + 0.01), 0.0, sz * (h.z - t * 0.5 + 0.01)), Vector3(t, size.y, t), "arena_wood_d", yaw, false)
	# Marco superior
	for sz in [-1.0, 1.0]:
		k.box(center + b * Vector3(0, h.y - 0.025, sz * (h.z + 0.005)), Vector3(size.x, 0.05, 0.02), "arena_wood_d", yaw, false)
	for sx in [-1.0, 1.0]:
		k.box(center + b * Vector3(sx * (h.x + 0.005), h.y - 0.025, 0), Vector3(0.02, 0.05, size.z), "arena_wood_d", yaw, false)
	# Asideros (ranuras oscuras) en las caras largas si la caja es alta
	if size.y >= 0.7:
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(0, h.y * 0.45, sz * (h.z + 0.006)), Vector3(minf(0.5, size.x * 0.3), 0.08, 0.012), "graphite", yaw, false)

## Murete de hormigón arquitectónico: cuerpo, albardilla algo más ancha y zócalo oscuro.
static func _conc_wall(center: Vector3, size: Vector3, yaw: float, mat := "arena_conc", col := true) -> void:
	var k := _kit
	k.box(center, size, mat, yaw, col)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	k.box(center + b * Vector3(0, size.y * 0.5 - 0.03, 0), Vector3(size.x + 0.06, 0.07, size.z + 0.06), "arena_conc_d", yaw, false)
	k.box(center + b * Vector3(0, -size.y * 0.5 + 0.06, 0), Vector3(size.x + 0.02, 0.12, size.z + 0.02), "arena_conc_d", yaw, false)

## Viste una pieza del recorrido generado según su material (la colisión es la de siempre).
## Devuelve true si la pieza ya está construida (el llamador no añade la caja normal).
static func dress(kit: WorldKit, c: Dictionary, p: Dictionary, center: Vector3, size: Vector3, yaw: float) -> bool:
	_c = c
	_kit = kit
	var mat := String(p.mat)
	var kind := String(p.k)
	if kind == "box" and mat == "steel" and size.z <= 0.2 and size.y <= 1.4:
		# Barandilla de vallas (lazy/thief): colisión sólida + barandilla de verdad (postes y pasamanos)
		kit.collider(center, size, yaw)
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		var hx := size.x * 0.5
		var bot := center.y - size.y * 0.5
		for i in 4:
			var xx := lerpf(-hx + 0.08, hx - 0.08, i / 3.0)
			kit.box(center + b * Vector3(xx, 0, 0), Vector3(0.07, size.y, 0.07), "graphite", yaw, false)
			kit.box(Vector3(center.x, bot + 0.01, center.z) + b * Vector3(xx, 0, 0), Vector3(0.24, 0.02, 0.24), "graphite", yaw, false)
		kit.box(center + b * Vector3(0, size.y * 0.5 - 0.04, 0), Vector3(size.x, 0.08, size.z), "graphite", yaw, false)
		kit.box(center + b * Vector3(0, -size.y * 0.1, 0), Vector3(size.x, 0.04, 0.05), "graphite", yaw, false)
		return true
	if kind == "bar" and mat == "steel":
		kit.box(center, size, "graphite", yaw)
		return true
	match mat:
		"arena_wood":
			_wood_box(center, size, yaw)
			return true
		"arena_conc", "arena_conc_d":
			if size.y >= 0.5 and size.x <= 6.0:
				_conc_wall(center, size, yaw, mat)
				return true
	return false

# ------------------------------------------------------------------ torre principal y entrada

static func _tower(L: float) -> void:
	# Torre de hormigón y metal al fondo, desplazada a la derecha de la meta (no tapa la llegada)
	var x0 := 8.0
	var x1 := 14.0
	var z0 := -L - 6.0
	var z1 := -L - 13.0
	var H := 16.0
	_bx(x0 + 1.0, x1 - 1.0, DECK_Y, H, z1 + 1.0, z0 - 1.0, "arena_conc")
	for lv in [5.0, 10.0, 15.0]:
		_bx(x0 - 1.0, x1 + 1.0, lv - 0.25, lv, z1 - 0.5, z0 + 1.0, "arena_conc_d")
		_bx(x0 - 1.0, x1 + 1.0, lv - 0.3, lv - 0.22, z0 + 0.98, z0 + 1.02, "sport_yellow", false)
		_railing_x(z0 + 0.9, x0 - 0.9, x1 + 0.9, lv, 1.1)
	# Pilares metálicos en las esquinas
	for xx in [x0 - 0.8, x1 + 0.8]:
		for zz in [z0 + 0.8, z1 - 0.3]:
			_bx(xx - 0.12, xx + 0.12, DECK_Y, H + 1.4, zz - 0.12, zz + 0.12, "graphite", false)
	# Escalera exterior en zigzag (visual) por el lado del mar
	for f in 3:
		var y0 := 5.0 * f
		var flip := 1.0 if f % 2 == 0 else -1.0
		var za := (z0 if flip > 0 else z1)
		var zc := (z1 if flip > 0 else z0)
		var n := 14
		for i in n:
			var t := float(i) / n
			var zz := lerpf(za, zc, t)
			_bx(x1 + 1.1, x1 + 2.3, y0 + t * 5.0 - 0.06, y0 + t * 5.0 + 0.06, zz - 0.2, zz + 0.2, "graphite", false)
	# Focos en lo alto
	for xx in [x0, (x0 + x1) * 0.5, x1]:
		_bx(xx - 0.05, xx + 0.05, H, H + 1.6, z0 + 0.7, z0 + 0.8, "graphite", false)
		_bx(xx - 0.45, xx + 0.45, H + 1.5, H + 2.0, z0 + 0.7, z0 + 1.0, "graphite", false)
		_bx(xx - 0.4, xx + 0.4, H + 1.55, H + 1.95, z0 + 1.0, z0 + 1.03, "lamp_glow", false)
	# Estandarte vertical FREERUN en la cara que mira a la salida
	var bx := x0 - 1.3
	_bx(bx - 0.75, bx + 0.75, 3.0, H - 0.8, z0 - 0.1, z0 + 0.02, "sport_yellow", false)
	_bx(bx - 0.65, bx + 0.65, 3.1, H - 0.9, z0 + 0.02, z0 + 0.04, "graphite", false)
	_label("F\nR\nE\nE\nR\nU\nN", Vector3(bx, (3.0 + H - 0.8) * 0.5, z0 + 0.06), 0.0, 0.0085, Color(1.0, 0.8, 0.1), Color(0.03, 0.03, 0.04), _kit.root, 150)

static func _entrance(zf: float) -> void:
	# Pórtico de acceso detrás de la salida con el nombre de la instalación
	var z := zf - 1.0
	for sd in [-1.0, 1.0]:
		_bx(sd * 9.0 - 0.3, sd * 9.0 + 0.3, DECK_Y, 5.2, z - 0.3, z + 0.3, "arena_conc_d")
	_bx(-9.3, 9.3, 4.4, 5.2, z - 0.25, z + 0.25, "graphite", false)
	_bx(-8.6, 8.6, 4.42, 4.48, z - 0.27, z - 0.25, "sport_yellow", false)
	_label("FREERUN  ARENA", Vector3(0, 4.8, z - 0.27), 0.0, 0.006, Color(1, 1, 1), Color(0.03, 0.03, 0.04), _kit.root, 140)

# ------------------------------------------------------------------ paisaje lejano (sin colisión)

static func _skyline(rng: RandomNumberGenerator, L: float, zb: float) -> void:
	_kit.vis_end = 1400.0
	var glass := ["tower_glass", "tower_glass_g", "tower_glass_c", "facade_w", "facade_b"]
	# Ciudad costera al fondo: torres de alturas variadas (más altas en el centro)
	for i in 34:
		var x := rng.randf_range(-60.0, 110.0)
		var z := zb - rng.randf_range(110.0, 220.0)
		var cen := 1.0 - clampf(absf(x - 20.0) / 90.0, 0.0, 1.0)
		var h := rng.randf_range(14.0, 30.0) + cen * rng.randf_range(10.0, 55.0)
		var w := rng.randf_range(10.0, 22.0)
		var m: String = glass[rng.randi() % glass.size()]
		_bx(x - w * 0.5, x + w * 0.5, -1.0, h, z - w * 0.5, z + w * 0.5, m, false)
		if h > 40.0:
			_bx(x - w * 0.3, x + w * 0.3, h, h + 4.0, z - w * 0.3, z + w * 0.3, "arena_conc_d", false)
	# Puerto: muelle largo, grúas y contenedores a la derecha
	var pz := zb - 80.0
	_bx(40.0, 140.0, -1.0, 1.0, pz - 30.0, pz, "concrete_d", false)
	var cont := ["cont_b", "cont_r", "cont_g", "cont_w"]
	for i in 16:
		var x := 50.0 + (i % 8) * 10.0
		var zz := pz - 8.0 - float(i / 8) * 4.0
		_bx(x, x + 6.0, 1.0, 3.6 + float(i % 3) * 2.6, zz - 1.2, zz + 1.2, cont[i % 4], false)
	for i in 3:
		var x := 60.0 + i * 28.0
		for sx in [-3.0, 3.0]:
			_bx(x + sx - 0.4, x + sx + 0.4, 1.0, 26.0, pz - 3.4, pz - 2.6, "metal_y", false)
		_bx(x - 4.0, x + 4.0, 25.0, 27.0, pz - 3.6, pz - 2.4, "metal_y", false)
		_bx(x - 1.0, x + 1.0, 25.0, 26.4, pz - 2.4, pz + 26.0, "metal_y", false)
	# Montañas detrás de la ciudad
	for i in 7:
		var x := -120.0 + i * 50.0 + rng.randf_range(-10.0, 10.0)
		var z := zb - rng.randf_range(330.0, 420.0)
		var h := rng.randf_range(70.0, 140.0)
		_kit.rock(_w(x, h * 0.35, z), Vector3(rng.randf_range(120.0, 180.0), h, 90.0), "rock_d", rng.randf_range(0.0, 60.0), false, 0.25, false)
		_kit.rock(_w(x, h * 0.6, z + 20.0), Vector3(90.0, h * 0.5, 60.0), "pine", rng.randf_range(0.0, 60.0), false, 0.3, false)
