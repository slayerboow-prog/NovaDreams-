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
const RIGHT := 22.0            # borde derecho (mar abierto)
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
	_compound(rng, L)
	_sea_rail(L)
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

# ------------------------------------------------------------------ complejo a ambos lados

## Complejo denso de bloques a varias alturas a los dos lados de la pista (como la referencia):
## volúmenes revestidos de chapa gris, frentes de madera, cajas rojas y de madera encima,
## colchonetas azules, paneles con chevrones amarillos, escaleras entre niveles, jardineras con
## palmeras, casetas con puerta y estandartes azules con la F. Fila cercana (1,4-3,4 m) y fila
## exterior más alta (3,5-6 m), con pasillos entre bloques.
static func _compound(rng: RandomNumberGenerator, L: float) -> void:
	for sd in [-1.0, 1.0]:
		var z := 9.0
		var k := 0 if sd < 0 else 3
		while z > -L - 2.0:
			var seg := rng.randf_range(8.0, 12.0)
			var z1 := maxf(z - seg, -L - 4.0)
			if z - z1 > 4.0:
				_near_block(rng, sd, z, z1, k)
				_far_block(rng, sd, z, z1, k)
			# pasillo entre bloques (con chevrones en el suelo, hacia la pista)
			var wz := z1 - 1.4
			if k % 2 == 0:
				_floor_chevrons(sd * 9.5, wz, sd)
			z = z1 - 2.8
			k += 1
	# Estandartes azules con la F por todo el perímetro
	var bz := 4.0
	var i := 0
	while bz > -L - 6.0:
		_banner_pole(-6.4 if i % 2 == 0 else 6.6, bz)
		bz -= 18.0
		i += 1
	bz = -4.0
	while bz > -L - 6.0:
		_banner_pole(LEFT + 0.8, bz)
		_banner_pole(RIGHT - 0.8, bz - 6.0)
		bz -= 22.0
	_helipad(-23.5, -13.5, 7.0, -7.0)
	_logo_wall(-L * 0.45)

## Bloque de la fila cercana (|x| 6,8 - 12,6).
static func _near_block(rng: RandomNumberGenerator, sd: float, z0: float, z1: float, k: int) -> void:
	var xa := sd * 6.8
	var xb := sd * 12.6
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	var face := xa                                  # cara que mira a la pista
	match k % 6:
		0:
			var h := rng.randf_range(2.6, 3.4)
			_clad(x0, x1, z1, z0, h, face, sd)
			_crate_red(lerpf(x0, x1, 0.35), h, lerpf(z0, z1, 0.3))
			_crate_red(lerpf(x0, x1, 0.6), h, lerpf(z0, z1, 0.36))
			_railing_x(z1 + 0.15, x0 + 0.2, x1 - 0.2, h, 1.0)
		1:
			var h := rng.randf_range(1.4, 1.8)
			_wood_front(x0, x1, z1, z0, h, face, sd)
			_bx(x0 + 0.5, x1 - 0.5, h, h + 0.05, z1 + 0.6, z0 - 0.6, "sport_blue", false)
		2:
			var h := 2.2
			_bx(x0, x1, DECK_Y, h, z1, lerpf(z1, z0, 0.55), "arena_conc")
			_cap(x0, x1, z1, lerpf(z1, z0, 0.55), h)
			_bx(face - sd * 0.02, face + sd * 0.01, h - 0.2, h - 0.12, z1, lerpf(z1, z0, 0.55), "sport_yellow", false)
			# escalera de subida paralela a la pista
			_kit.stairs(_w((x0 + x1) * 0.5, DECK_Y, z0 - 0.2), Courses.basis_of(_c) * Vector3.FORWARD, z0 - lerpf(z1, z0, 0.55) - 0.4, h, x1 - x0 - 1.0, "arena_conc_d")
			_wood_box(_w(lerpf(x0, x1, 0.5), h + 0.45, lerpf(z1, z0, 0.25)), Vector3(1.3, 0.9, 1.2), float(_c.yaw))
			_railing_x(z1 + 0.15, x0 + 0.2, x1 - 0.2, h, 1.0)
		3:
			_chevron_wall(face + sd * 0.6, z0 - 0.8, z1 + 0.8, 2.6, sd)
			_crate_wood(lerpf(x0, x1, 0.7), DECK_Y, lerpf(z0, z1, 0.5), 1.4)
			_crate_red(lerpf(x0, x1, 0.75), 1.4, lerpf(z0, z1, 0.5))
		4:
			_bx(x0 + 0.4, x1 - 0.4, DECK_Y, 0.8, z1 + 0.6, z0 - 0.6, "arena_conc")
			_cap(x0 + 0.4, x1 - 0.4, z1 + 0.6, z0 - 0.6, 0.8)
			_bx(x0 + 0.55, x1 - 0.55, 0.8, 0.82, z1 + 0.75, z0 - 0.75, "grass", false)
			for j in 3:
				var bz := lerpf(z0 - 1.5, z1 + 1.5, j / 2.0)
				_kit.rock(_w(lerpf(x0, x1, 0.5), 1.15, bz), Vector3(2.2, 0.8, 1.8), "foliage", float(j * 41), false, 0.35, false)
			_palm(lerpf(x0, x1, 0.55), lerpf(z0, z1, 0.5), rng.randf_range(6.0, 8.0), 0.8)
		5:
			var h := rng.randf_range(2.6, 3.0)
			_hut(x0, x1, z1, z0, h, face, sd)
			_crate_wood(lerpf(x0, x1, 0.4), h, lerpf(z0, z1, 0.5), 0.9)

## Bloque de la fila exterior, más alto (hasta el borde de la cubierta).
static func _far_block(rng: RandomNumberGenerator, sd: float, z0: float, z1: float, k: int) -> void:
	var xa := sd * 13.6
	var xb := (LEFT + 1.8) if sd < 0 else (RIGHT - 1.8)
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	if x1 - x0 < 3.0:
		return
	if sd < 0 and z0 > -8.0 and z1 < 8.0:
		return                                      # sitio del helipuerto
	match (k + 2) % 4:
		0:
			var h := rng.randf_range(4.5, 6.0)
			_clad(x0, x1, z1, z0, h, xa, sd)
			_railing_x(z0 - 0.15, x0 + 0.2, x1 - 0.2, h, 1.0)
			_railing_x(z1 + 0.15, x0 + 0.2, x1 - 0.2, h, 1.0)
			_crate_wood(lerpf(x0, x1, 0.5), h, lerpf(z0, z1, 0.5), 1.2)
		1:
			var h := rng.randf_range(3.4, 4.2)
			_hut(x0, x1, z1, z0, h, xa, sd)
			_bx(x0 + 0.6, x1 - 0.6, h, h + 0.05, z1 + 0.6, z0 - 0.6, "sport_blue", false)
		2:
			var h := rng.randf_range(3.0, 3.6)
			_wood_front(x0, x1, z1, z0, h, xa, sd)
			_crate_red(lerpf(x0, x1, 0.4), h, lerpf(z0, z1, 0.4))
			_crate_red(lerpf(x0, x1, 0.4), h + 0.9, lerpf(z0, z1, 0.4))
		3:
			# Plataforma con escalera ancha (cambio de nivel) y jardinera
			var h := 1.8
			var zs := z0 - 3.4
			_bx(x0, x1, DECK_Y, h, z1, zs, "arena_conc")
			_cap(x0, x1, z1, zs, h)
			_kit.stairs(_w((x0 + x1) * 0.5, DECK_Y, z0 - 0.1), Courses.basis_of(_c) * Vector3.FORWARD, z0 - 0.1 - zs, h, x1 - x0 - 0.6, "arena_conc_d")
			_bx(x0 + 0.6, x1 - 0.6, h, h + 0.5, z1 + 0.6, z1 + 2.4, "arena_conc")
			_bx(x0 + 0.7, x1 - 0.7, h + 0.5, h + 0.52, z1 + 0.7, z1 + 2.3, "grass", false)
			_kit.rock(_w(lerpf(x0, x1, 0.5), h + 0.9, z1 + 1.5), Vector3(2.4, 0.8, 1.5), "foliage", 20.0, false, 0.35, false)

## Volumen revestido de chapa gris oscura con juntas verticales, albardilla y borde amarillo.
static func _clad(x0: float, x1: float, z0: float, z1: float, h: float, face: float, sd: float) -> void:
	_bx(x0, x1, DECK_Y, h, z0, z1, "arena_conc_d")
	_cap(x0, x1, z0, z1, h)
	var n := int((z1 - z0) / 1.2)
	for i in n + 1:
		var zz := lerpf(z0 + 0.1, z1 - 0.1, float(i) / n)
		_bx(face - sd * 0.02 - 0.02, face - sd * 0.02 + 0.02, 0.1, h - 0.1, zz - 0.025, zz + 0.025, "graphite", false)
	_bx(face - 0.025, face + 0.025, h - 0.18, h - 0.1, z0, z1, "sport_yellow", false)

## Bloque de hormigón con el frente forrado de tablas de madera.
static func _wood_front(x0: float, x1: float, z0: float, z1: float, h: float, face: float, sd: float) -> void:
	_bx(x0, x1, DECK_Y, h, z0, z1, "arena_conc")
	_cap(x0, x1, z0, z1, h)
	var fx := face - sd * 0.02
	_bx(fx - 0.03, fx + 0.03, 0.05, h - 0.12, z0 + 0.15, z1 - 0.15, "arena_wood", false)
	var y := 0.35
	while y < h - 0.2:
		_bx(fx - 0.04, fx + 0.04, y, y + 0.025, z0 + 0.15, z1 - 0.15, "arena_wood_d", false)
		y += 0.3

## Caseta de hormigón con puerta de madera y ventanuco.
static func _hut(x0: float, x1: float, z0: float, z1: float, h: float, face: float, sd: float) -> void:
	_bx(x0, x1, DECK_Y, h, z0, z1, "arena_conc")
	_cap(x0, x1, z0, z1, h)
	var zc := (z0 + z1) * 0.5
	var fx := face - sd * 0.01
	_bx(fx - 0.03, fx + 0.03, DECK_Y, 2.1, zc - 0.55, zc + 0.55, "arena_wood_d", false)
	_bx(fx - 0.04, fx + 0.04, 2.1, 2.18, zc - 0.65, zc + 0.65, "graphite", false)
	_bx(fx - 0.03, fx + 0.03, 1.4, 2.0, zc + 1.4, zc + 2.4, "glass", false)

static func _cap(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	_bx(x0 - 0.04, x1 + 0.04, h - 0.02, h + 0.06, z0 - 0.04, z1 + 0.04, "arena_conc_d", false)

static func _crate_red(x: float, y0: float, z: float) -> void:
	_bx(x - 0.55, x + 0.55, y0, y0 + 0.9, z - 0.7, z + 0.7, "cont_r")
	for sz in [-1.0, 1.0]:
		_bx(x - 0.57, x + 0.57, y0 + 0.82, y0 + 0.9, z + sz * 0.7 - 0.04, z + sz * 0.7 + 0.04, "graphite", false)
	_bx(x - 0.57, x + 0.57, y0 + 0.4, y0 + 0.48, z - 0.72, z + 0.72, "metal_r", false)

static func _crate_wood(x: float, y0: float, z: float, s: float) -> void:
	_wood_box(_w(x, y0 + s * 0.5, z), Vector3(s, s, s), float(_c.yaw))

## Panel oscuro con chevrones amarillos («) que señalan la dirección de la pista.
static func _chevron_wall(x: float, z0: float, z1: float, h: float, sd: float) -> void:
	var x0 := x - 0.25
	var x1 := x + 0.25
	_bx(x0, x1, DECK_Y, h, z1, z0, "arena_conc_d")
	_cap(x0, x1, z1, z0, h)
	var fx := x - sd * 0.27
	var zc := (z0 + z1) * 0.5
	var yb := Courses.basis_of(_c)
	for j in 2:
		var cz := zc + (float(j) - 0.5) * 1.1
		for s in [-1.0, 1.0]:
			var p := _w(fx, h * 0.55 + s * 0.28, cz - 0.18)
			_kit.box_basis(p, Vector3(0.03, 0.75, 0.18), yb * Basis(Vector3.RIGHT, deg_to_rad(s * 50.0)), "sport_yellow", false)

## Chevrones pintados en el suelo de los pasillos (amarillo sobre asfalto oscuro).
static func _floor_chevrons(x: float, z: float, sd: float) -> void:
	_bx(x - 2.0, x + 2.0, DECK_Y, DECK_Y + 0.006, z - 1.2, z + 1.2, "arena_conc_d", false)
	for j in 2:
		var cx := x + (float(j) - 0.5) * 1.3 * sd
		for s in [-1.0, 1.0]:
			_kit.box(_w(cx - sd * 0.2, DECK_Y + 0.01, z + s * 0.3), Vector3(0.75, 0.01, 0.18), "sport_yellow", float(_c.yaw) + s * sd * 50.0, false)

## Mástil con estandarte azul y la F blanca (a las dos caras).
static func _banner_pole(x: float, z: float) -> void:
	_kit.cyl(_w(x, 3.6, z), 0.08, 7.2, "graphite", true, Basis(), 6)
	_bx(x - 0.04, x + 0.04, 3.4, 6.6, z - 0.05, z + 0.95, "sport_blue", false)
	_bx(x - 0.05, x + 0.05, 6.6, 6.7, z - 0.1, z + 1.05, "graphite", false)
	for f in [-1.0, 1.0]:
		_label("F", Vector3(x + f * 0.06, 5.1, z + 0.45), 90.0 if f > 0 else -90.0, 0.012, Color(1, 1, 1), Color(0.05, 0.2, 0.55), _kit.root, 120)
	_bx(x - 0.12, x + 0.12, 6.9, 7.3, z - 0.3, z + 0.3, "lamp_glow", false)

## Edificio con helipuerto en la azotea (con ventanas y la H dentro de un círculo).
static func _helipad(x0: float, x1: float, z0: float, z1: float) -> void:
	var h := 4.6
	_bx(x0, x1, DECK_Y, h, z1, z0, "arena_conc")
	_cap(x0, x1, z1, z0, h)
	_bx(x1 - 0.02, x1 + 0.03, 1.5, 3.4, z1 + 0.6, z0 - 0.6, "glass", false)
	for i in 5:
		var zz := lerpf(z1 + 0.6, z0 - 0.6, i / 4.0)
		_bx(x1 - 0.04, x1 + 0.05, 1.5, 3.4, zz - 0.06, zz + 0.06, "graphite", false)
	_bx(x0 + 0.4, x1 - 0.4, h + 0.06, h + 0.1, z1 + 0.4, z0 - 0.4, "arena_conc_d", false)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	for i in 24:
		var a := TAU * i / 24.0
		_kit.box(_w(cx + cos(a) * 3.6, h + 0.11, cz + sin(a) * 3.6), Vector3(0.25, 0.01, 0.98), "cont_w", float(_c.yaw) - rad_to_deg(a), false)
	for sx in [-1.0, 1.0]:
		_bx(cx + sx * 0.8 - 0.18, cx + sx * 0.8 + 0.18, h + 0.1, h + 0.112, cz - 1.4, cz + 1.4, "cont_w", false)
	_bx(cx - 0.8, cx + 0.8, h + 0.1, h + 0.112, cz - 0.18, cz + 0.18, "cont_w", false)
	_railing_x(z0 - 0.2, x0 + 0.2, x1 - 0.2, h, 1.0)
	_railing_x(z1 + 0.2, x0 + 0.2, x1 - 0.2, h, 1.0)

## Gran muro de hormigón con el logotipo «F  FREERUN PROJECT» pintado en gris oscuro.
static func _logo_wall(lz: float) -> void:
	_bx(-23.6, -22.6, DECK_Y, 6.0, lz - 9.0, lz + 9.0, "arena_conc")
	_bx(-23.65, -22.55, 6.0, 6.12, lz - 9.05, lz + 9.05, "arena_conc_d", false)
	var dark := Color(0.16, 0.17, 0.19)
	_label("F", Vector3(-22.54, 3.0, lz + 5.6), 90.0, 0.03, dark, Color(0.16, 0.17, 0.19, 0.0), _kit.root, 220)
	_label("FREERUN", Vector3(-22.54, 3.4, lz - 1.2), 90.0, 0.012, dark, Color(0.16, 0.17, 0.19, 0.0), _kit.root, 220)
	_label("PROJECT", Vector3(-22.54, 2.2, lz - 4.6), 90.0, 0.006, dark, Color(0.16, 0.17, 0.19, 0.0), _kit.root, 160)

static func _palm(x: float, z: float, h: float, y0: float) -> void:
	var lean := Basis(Vector3.FORWARD, 0.1 * (1.0 if int(z) % 2 == 0 else -1.0))
	_kit.cyl(_w(x, y0 + h * 0.5, z), 0.17, h, "bark", true, lean, 6)
	var top := _w(x, y0, z) + lean * Vector3(0, h, 0)
	# Copa: hojas largas y estrechas que salen del penacho y caen hacia fuera (dos coronas)
	for ring in 2:
		var n := 8 if ring == 0 else 6
		for k in n:
			var ang := (float(k) + 0.5 * ring) * TAU / n
			var droop := deg_to_rad(18.0 + 22.0 * ring)
			var bas := Basis(Vector3.UP, -ang) * Basis(Vector3.BACK, -droop)
			var dirv := bas * Vector3.RIGHT
			_kit.box_basis(top + dirv * 1.25 + Vector3(0, 0.05 - 0.15 * ring, 0), Vector3(2.6, 0.05, 0.42), bas, "foliage", false)
			_kit.box_basis(top + dirv * 2.35 + Vector3(0, -0.45 - 0.2 * ring, 0), Vector3(0.9, 0.05, 0.28), bas * Basis(Vector3.BACK, -0.5), "foliage", false)
	_kit.rock(top, Vector3(0.6, 0.45, 0.6), "foliage", 0.0, false, 0.3, false)

static func _sea_rail(L: float) -> void:
	# Barandilla con vidrio sobre el mar
	_railing_z(RIGHT - 0.3, 12.0, -L - 18.0, 1.1, true, true)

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
	# Cuerpo macizo de hormigón con placas (juntas) y azotea con barandilla; balcones al mar
	_bx(x0, x1, DECK_Y, H, z1, z0, "arena_conc")
	_cap(x0, x1, z1, z0, H)
	for y in [4.0, 8.0, 12.0]:
		_bx(x0 - 0.02, x1 + 0.02, y - 0.03, y + 0.03, z1 - 0.02, z0 + 0.02, "arena_conc_d", false)
	_railing_x(z0 - 0.2, x0 + 0.2, x1 - 0.2, H, 1.1)
	for lv in [5.0, 10.0]:
		_bx(x1, x1 + 1.4, lv - 0.25, lv, z1, z0, "arena_conc_d")
		_bx(x1 + 1.38, x1 + 1.42, lv - 0.3, lv - 0.22, z1, z0, "sport_yellow", false)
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
	# Gran estandarte rojo con la F en la cara que mira a la salida; antena en la azotea
	var bx := (x0 + x1) * 0.5
	_bx(bx - 2.1, bx + 2.1, 5.6, H - 0.6, z0, z0 + 0.08, "mat_red", false)
	_bx(bx - 2.2, bx + 2.2, H - 0.6, H - 0.45, z0, z0 + 0.12, "graphite", false)
	_label("F", Vector3(bx, (5.6 + H - 0.6) * 0.5 + 0.6, z0 + 0.1), 0.0, 0.022, Color(1, 1, 1), Color(0.5, 0.05, 0.05, 0.0), _kit.root, 220)
	_railing_x(z1 - 0.2, x0 - 0.9, x1 + 0.9, H, 1.1)
	_kit.cyl(_w(bx + 1.5, H + 3.5, (z0 + z1) * 0.5), 0.06, 7.0, "graphite", false, Basis(), 6)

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
