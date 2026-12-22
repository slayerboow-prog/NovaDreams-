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
## Los volúmenes jugables (con colisión y de más de 30 cm) llevan las aristas biseladas.
static func _bx(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: String, col := true, bevel := -1.0) -> void:
	var sz := Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0))
	if bevel < 0.0 and col and minf(sz.x, minf(sz.y, sz.z)) >= 0.3:
		bevel = 0.035
	if bevel > 0.0:
		_kit.bevel_box(_w((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), sz, mat, float(_c.yaw), col, bevel)
		return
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
	_hillside(rng, L, zf, zb)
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
	# Zonas de pavimento deportivo junto al carril: goma oscura de recepción y colchonetas azules,
	# con líneas amarillas de seguridad (todo a ras de suelo: no cambia la colisión)
	z = zf - 8.0
	var k := 0
	while z > zb + 14.0:
		var sd := -1.0 if k % 2 == 0 else 1.0
		var x0 := sd * (LANE_CLEAR + 0.6)
		var x1 := sd * (LANE_CLEAR + 0.6 + rng.randf_range(3.0, 5.5))
		var zl := rng.randf_range(5.0, 9.0)
		var m := "rubber" if k % 3 != 2 else "sport_blue"
		_bx(minf(x0, x1), maxf(x0, x1), DECK_Y, DECK_Y + 0.006, z - zl, z, m, false)
		for zz in [z - zl, z]:
			_bx(minf(x0, x1), maxf(x0, x1), DECK_Y + 0.007, DECK_Y + 0.01, zz - 0.06, zz + 0.06, "sport_yellow", false)
		z -= zl + rng.randf_range(7.0, 14.0)
		k += 1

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
	if (k + 2) % 5 == 4:
		_scaffold(x0 + 0.3, x1 - 0.3, z1 + 0.3, z0 - 0.3, rng.randf_range(3.0, 3.8))
		return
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

## Estructura metálica de entrenamiento: pilares tubulares, vigas, cruces de San Andrés,
## plataforma de chapa con colisión, barandilla arriba y escalera de gato en la cara del carril.
static func _scaffold(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var za := minf(z0, z1)
	var zb := maxf(z0, z1)
	var xs := [x0, (x0 + x1) * 0.5, x1] if x1 - x0 > 5.0 else [x0, x1]
	var zs := [za, (za + zb) * 0.5, zb] if zb - za > 5.0 else [za, zb]
	for xx in xs:
		for zz in zs:
			_kit.cyl(_w(xx, h * 0.5, zz), 0.09, h, "graphite", true, Basis(), 8)
			_bx(xx - 0.2, xx + 0.2, DECK_Y, DECK_Y + 0.03, zz - 0.2, zz + 0.2, "steel", false)
	for yy in [h * 0.5, h - 0.1]:
		for zz in zs:
			_kit.pipe(_w(x0, yy, zz), _w(x1, yy, zz), 0.06, "graphite", false)
		for xx in xs:
			_kit.pipe(_w(xx, yy, za), _w(xx, yy, zb), 0.06, "graphite", false)
	# Cruces en las caras largas
	for xx in [x0, x1]:
		for i in zs.size() - 1:
			_kit.pipe(_w(xx, 0.2, zs[i]), _w(xx, h * 0.5, zs[i + 1]), 0.035, "steel", false)
			_kit.pipe(_w(xx, h * 0.5, zs[i]), _w(xx, 0.2, zs[i + 1]), 0.035, "steel", false)
	# Plataforma de chapa (pisable) con canto amarillo y barandilla
	_bx(x0 - 0.1, x1 + 0.1, h - 0.12, h, za - 0.1, zb + 0.1, "grating")
	_bx(x0 - 0.12, x1 + 0.12, h - 0.12, h - 0.06, za - 0.12, zb + 0.12, "sport_yellow", false)
	_railing_x(za - 0.05, x0, x1, h, 1.0)
	_railing_x(zb + 0.05, x0, x1, h, 1.0)
	# Escalera de gato hacia el carril
	var lx := x0 if absf(x0) < absf(x1) else x1
	var lz := (za + zb) * 0.5
	for e in [-0.25, 0.25]:
		_kit.pipe(_w(lx, DECK_Y, lz + e), _w(lx, h + 0.9, lz + e), 0.03, "steel", false)
	var yy2 := 0.3
	while yy2 < h:
		_kit.pipe(_w(lx, yy2, lz - 0.25), _w(lx, yy2, lz + 0.25), 0.02, "steel", false)
		yy2 += 0.3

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
	_bx(x0 - 0.04, x1 + 0.04, h - 0.02, h + 0.06, z0 - 0.04, z1 + 0.04, "arena_deck_l", false, 0.025)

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

## Palmera datilera: tronco curvado con inclinación propia (hash de la posición), anillos,
## falda de hojas secas bajo la copa, racimos y una copa de 11-15 hojas plegadas en V a lo largo
## del nervio, que se arquean y caen; las de abajo más oscuras y más caídas (hojas viejas).
static func _palm(x: float, z: float, h: float, y0: float) -> void:
	var hs := absf(sin(x * 12.9898 + z * 78.233) * 43758.5453)
	hs -= floorf(hs)
	var lean_a := hs * TAU
	var lean := 0.1 + 0.14 * fmod(hs * 7.0, 1.0)
	var p := _w(x, y0, z)
	var dir := Vector3.UP
	var segs := 7
	var bend := (Courses.basis_of(_c) * Vector3(cos(lean_a) * lean, 1.0, sin(lean_a) * lean)).normalized()
	for i in segs:
		var t := float(i) / segs
		dir = dir.lerp(bend, 0.22 + t * 0.1).normalized()
		var sl := h / segs
		var r := lerpf(0.22, 0.14, t) + (0.05 if i == 0 else 0.0)
		var q := p + dir * sl
		_kit.pipe(p, q, r, "bark", i < 2)
		_kit.pipe(q - dir * 0.03, q + dir * 0.03, r + 0.035, "bark", false)
		p = q
	var top := p
	# Falda de hojas secas y corona
	_kit.rock(top + Vector3(0, -0.45, 0), Vector3(0.62, 0.7, 0.62), "wood", hs * 90.0, false, 0.35, false)
	_kit.rock(top + Vector3(0, -0.1, 0), Vector3(0.5, 0.45, 0.5), "bark", 0.0, false, 0.3, false)
	for k in 4:
		var a := TAU * k / 4.0 + hs
		_kit.rock(top + Vector3(cos(a) * 0.26, -0.4, sin(a) * 0.26), Vector3(0.2, 0.26, 0.2), "stucco_t", k * 40.0, false, 0.2, false)
	# Copa
	var n := 11 + int(hs * 5.0)
	var fl := clampf(h / 7.0, 0.8, 1.25)
	for k in n:
		var low := k % 3 == 2
		var ang := (float(k) + hs) * TAU / n + (0.2 if k % 2 == 1 else 0.0)
		var lift := (0.5 if k % 3 == 0 else 0.22) - (0.35 if low else 0.0)
		var mat := "pine" if low else "foliage"
		var q := top
		for s2 in 4:
			var pitch := lift - 0.3 * s2 * (1.25 if low else 1.0)
			var bas := Basis(Vector3.UP, -ang) * Basis(Vector3.BACK, pitch)
			var ln: float = [1.0, 0.95, 0.85, 0.7][s2] * fl
			var wd: float = [0.3, 0.36, 0.3, 0.18][s2] * fl
			var c := q + bas * Vector3(ln * 0.5, 0, 0)
			for v in [-1.0, 1.0]:
				var hb := bas * Basis(Vector3.RIGHT, v * 0.55)
				_kit.box_basis(c + hb * Vector3(0, 0, v * wd * 0.5), Vector3(ln, 0.025, wd), hb, mat, false)
			q += bas * Vector3(ln, 0, 0)

static func _sea_rail(L: float) -> void:
	# Barandilla con vidrio sobre el mar
	_railing_z(RIGHT - 0.3, 12.0, -L - 18.0, 1.1, true, true)

# ------------------------------------------------------------------ obstáculos (familias reconocibles)

## Caja de salto de madera: tablero, cantos reforzados oscuros y asideros. Colisión = la caja.
static func _wood_box(center: Vector3, size: Vector3, yaw: float, col := true) -> void:
	var k := _kit
	k.bevel_box(center, size, "arena_wood", yaw, col, 0.03)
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
	# Zócalo de goma y marcas amarillas en las esquinas de arriba (como las cajas de competición)
	k.box(center + b * Vector3(0, -h.y + 0.03, 0), Vector3(size.x + 0.02, 0.06, size.z + 0.02), "rubber", yaw, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(sx * (h.x - 0.2), h.y + 0.004, sz * (h.z - 0.03)), Vector3(0.4, 0.008, 0.06), "sport_yellow", yaw, false)
	# Asideros (ranuras oscuras) en las caras largas si la caja es alta
	if size.y >= 0.7:
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(0, h.y * 0.45, sz * (h.z + 0.006)), Vector3(minf(0.5, size.x * 0.3), 0.08, 0.012), "graphite", yaw, false)

## Murete de hormigón arquitectónico: cuerpo, albardilla algo más ancha y zócalo oscuro.
static func _conc_wall(center: Vector3, size: Vector3, yaw: float, mat := "arena_conc", col := true) -> void:
	var k := _kit
	k.bevel_box(center, size, mat, yaw, col, 0.03)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	k.bevel_box(center + b * Vector3(0, size.y * 0.5 - 0.03, 0), Vector3(size.x + 0.06, 0.07, size.z + 0.06), "arena_deck_l", yaw, false, 0.02)
	k.box(center + b * Vector3(0, -size.y * 0.5 + 0.06, 0), Vector3(size.x + 0.02, 0.12, size.z + 0.02), "arena_conc_d", yaw, false)
	# Canto amarillo de seguridad en los muros de vault y juntas verticales entre paneles
	if size.y <= 1.5:
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(0, size.y * 0.5 + 0.01, sz * (size.z * 0.5 + 0.02)), Vector3(size.x + 0.06, 0.05, 0.04), "sport_yellow", yaw, false)
	var nj := int(size.x / 1.8)
	for j in range(1, nj + 1):
		var xx := -size.x * 0.5 + size.x * j / float(nj + 1)
		for sz in [-1.0, 1.0]:
			k.box(center + b * Vector3(xx, 0.0, sz * (size.z * 0.5 + 0.004)), Vector3(0.03, size.y * 0.92, 0.01), "arena_conc_d", yaw, false)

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
	if kind == "post":
		# Pilar de barra: tubo de acero galvanizado con placa de anclaje atornillada y tapón
		kit.collider(center, size, yaw)
		var bot := center - Vector3(0, size.y * 0.5, 0)
		kit.cyl(center, 0.065, size.y, "steel", false, Basis(), 10)
		kit.box(bot + Vector3(0, 0.015, 0), Vector3(0.3, 0.03, 0.3), "graphite", yaw, false)
		kit.cyl(center + Vector3(0, size.y * 0.5 + 0.02, 0), 0.08, 0.04, "graphite", false, Basis(), 10)
		for k2 in 4:
			var o := Basis(Vector3.UP, deg_to_rad(yaw) + k2 * PI * 0.5) * Vector3(0.1, 0.035, 0.1)
			kit.cyl(bot + o, 0.02, 0.03, "steel", false, Basis(), 6)
		return true
	if kind == "bar" and mat == "steel":
		# Barra de entrenamiento: tubo de acero con anclajes en los extremos (colisión = caja)
		kit.collider(center, size, yaw)
		var yb := Basis(Vector3.UP, deg_to_rad(yaw))
		var along := yb.x if size.x >= size.z else yb.z
		var ln := maxf(size.x, size.z)
		var r := clampf(minf(size.y, minf(size.x, size.z)) * 0.5, 0.03, 0.06)
		kit.pipe(center - along * ln * 0.5, center + along * ln * 0.5, r, "steel", false)
		for e in [-1.0, 1.0]:
			kit.box(center + along * (ln * 0.5 - 0.03) * e, Vector3(0.12, 0.12, 0.12), "graphite", yaw, false)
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

## Ladera aterrazada al lado de la isla (como el lado izquierdo de la referencia): muros de
## contención de hormigón a cuatro alturas (3,2 - 12,8 m) con remate claro y canto amarillo,
## jardines con arbustos y palmeras, barandillas, escaleras entre terrazas, estandartes, focos
## y, arriba del todo, una fila de edificios de estuco con balcones mirando a la arena.
## Solo el primer muro tiene colisión (cierra el borde de la cubierta); lo demás es decorado.
static func _hillside(rng: RandomNumberGenerator, L: float, zf: float, zb: float) -> void:
	var za := zf + 6.0
	var zc := zb - 6.0
	var STEP := 7.5
	var H := 3.2
	for i in 4:
		var xin := LEFT - STEP * i                # cara del muro (hacia la arena)
		var xout := xin - STEP
		var top := H * (i + 1)
		_bx(xout, xin, DECK_Y - 1.0, top, zc, za, "arena_conc", i == 0)
		_bx(xin - 0.04, xin + 0.06, top - 0.1, top + 0.08, zc - 0.04, za + 0.04, "arena_deck_l", false)
		_bx(xin + 0.05, xin + 0.08, top - 0.32, top - 0.18, zc, za, "sport_yellow", false)
		# juntas verticales de los paneles del muro
		var jz := za - 2.0
		while jz > zc + 1.0:
			_bx(xin, xin + 0.03, DECK_Y + 0.1, top - 0.35, jz - 0.04, jz + 0.04, "arena_conc_d", false)
			jz -= 3.0
		# jardín corrido en la terraza: césped, arbustos y palmeras
		_bx(xout + 0.6, xin - 1.6, top, top + 0.04, zc, za, "grass", false)
		var bz := za - 2.0 - rng.randf_range(0.0, 3.0)
		while bz > zc + 2.0:
			_bush(lerpf(xout, xin, rng.randf_range(0.2, 0.6)), bz, top, rng.randf_range(1.4, 2.6))
			bz -= rng.randf_range(3.0, 6.0)
		var pz := za - 6.0 - i * 4.0
		while pz > zc + 4.0:
			_palm(lerpf(xout, xin, 0.45), pz, rng.randf_range(6.0, 9.0), top)
			pz -= rng.randf_range(18.0, 30.0)
		_railing_zy(xin - 0.4, za, zc, top, 1.05)
		# escaleras que suben de una terraza a la siguiente y focos
		var sz := za - 14.0 - i * 9.0
		while sz > zc + 12.0:
			if i < 3:
				_kit.stairs(_w(xout + 4.2, top, sz), Courses.basis_of(_c) * Vector3.LEFT, 4.0, H, 2.4, "arena_conc_d")
			_flood_pole(xin - 1.0, sz - 5.0, top)
			sz -= 36.0
		# pabellones acristalados y pérgolas de madera que rompen la repetición de las terrazas
		if i == 1 or i == 2:
			var vz := za - 8.0 - i * 11.0
			while vz > zc + 14.0:
				var vx0 := xout + 1.0
				var vx1 := xin - 2.4
				var vd := rng.randf_range(6.0, 10.0)
				if i == 1:
					_bx(vx0, vx1, top, top + 3.0, vz - vd, vz, "arena_conc")
					_cap(vx0, vx1, vz - vd, vz, top + 3.0)
					_bx(vx1 - 0.02, vx1 + 0.04, top + 0.6, top + 2.6, vz - vd + 0.5, vz - 0.5, "glass", false)
					for g in 4:
						var gz := lerpf(vz - vd + 0.5, vz - 0.5, g / 3.0)
						_bx(vx1 - 0.03, vx1 + 0.05, top + 0.6, top + 2.6, gz - 0.05, gz + 0.05, "graphite", false)
				else:
					for c in 4:
						var cz := lerpf(vz - vd, vz, c / 3.0)
						for cx in [vx0 + 0.3, vx1 - 0.3]:
							_bx(cx - 0.12, cx + 0.12, top, top + 2.8, cz - 0.12, cz + 0.12, "arena_wood_d", false)
					var sl := vz - vd
					while sl < vz:
						_bx(vx0, vx1, top + 2.8, top + 2.95, sl, sl + 0.12, "arena_wood", false)
						sl += 0.5
				vz -= vd + rng.randf_range(22.0, 34.0)
		if i == 0:
			var fz := za - 10.0
			while fz > zc + 6.0:
				_banner_pole(xin - 1.0, fz)
				fz -= 26.0
	# Edificios encima de la última terraza, con balcones hacia la arena
	var ytop := H * 4.0
	var x1 := LEFT - STEP * 4.0
	var z := za
	var facades := ["facade_w", "facade_o", "facade_lemon", "facade_w", "facade_coral", "facade_sky"]
	while z > zc + 8.0:
		var d := rng.randf_range(12.0, 18.0)
		var w := rng.randf_range(10.0, 14.0)
		_med_building(x1 - w, x1, z - d, z, int(rng.randf_range(3.0, 6.0)), facades[rng.randi() % facades.size()], rng, ytop, 1.0)
		z -= d + rng.randf_range(2.0, 5.0)

static func _skyline(rng: RandomNumberGenerator, L: float, zb: float) -> void:
	## Costa mediterránea al fondo y a la derecha (sin colisión, en el kit lejano): playa, ciudad
	## de estuco con balcones y azoteas, torres modernas en el centro, puerto, barcos, colinas
	## verdes y cordilleras en el horizonte. Todo con materiales compartidos (pocas mallas).
	_kit.vis_end = 1600.0
	var LX := 90.0                         # orilla de la ciudad (x local)
	var Z0 := zb + 40.0
	var Z1 := zb - 330.0
	# Tierra firme y paseo marítimo, playa en pendiente hacia el agua
	_bx(LX + 22.0, LX + 420.0, -2.0, 1.2, Z1, Z0, "plaza", false)
	_bx(LX + 8.0, LX + 22.0, -2.0, 0.9, Z1, Z0, "sidewalk", false)
	_kit.box_basis(_w(LX + 2.0, -0.55, (Z0 + Z1) * 0.5), Vector3(16.0, 1.0, Z0 - Z1),
		Courses.basis_of(_c) * Basis(Vector3.FORWARD, deg_to_rad(4.0)), "sand", false)
	# Promontorio rocoso con su cala (como el de la referencia), delante de la ciudad
	_kit.rock(_w(LX - 6.0, 2.0, Z0 - 20.0), Vector3(34.0, 14.0, 40.0), "rock", 20.0, false, 0.35, false)
	_kit.rock(_w(LX + 6.0, 5.0, Z0 - 12.0), Vector3(22.0, 12.0, 26.0), "grass", 40.0, false, 0.3, false)
	# Manzanas de edificios de estuco (alturas de 4 a 9 plantas), más altas hacia dentro
	var facades := ["facade_w", "facade_o", "facade_t", "facade_lemon", "facade_coral", "facade_w", "facade_sky", "facade_o"]
	var z := Z0 - 8.0
	var row := 0
	while z > Z1 + 20.0:
		var x := LX + 26.0 + rng.randf_range(0.0, 6.0)
		while x < LX + 250.0:
			var w := rng.randf_range(12.0, 22.0)
			var d := rng.randf_range(12.0, 18.0)
			var depth_k := clampf((x - LX) / 200.0, 0.0, 1.0)
			var floors := int(rng.randf_range(4.0, 7.0) + depth_k * rng.randf_range(0.0, 6.0))
			var m: String = facades[rng.randi() % facades.size()]
			_med_building(x, x + w, z - d, z, floors, m, rng)
			x += w + rng.randf_range(3.0, 9.0)
		z -= rng.randf_range(24.0, 32.0)
		row += 1
	# Torres modernas de cristal en el centro (perfil reconocible, con remate y antena)
	var glass := ["tower_glass", "tower_glass_g", "tower_glass_c", "tower_glass"]
	for i in 9:
		var tx := LX + 70.0 + i * 17.0 + rng.randf_range(-4.0, 4.0)
		var tz := zb - 120.0 - rng.randf_range(0.0, 110.0)
		var cen := 1.0 - absf(float(i) - 4.0) / 4.0
		var h := 48.0 + cen * 60.0 + rng.randf_range(-6.0, 10.0)
		_tower_bld(tx, tz, rng.randf_range(12.0, 17.0), h, glass[i % glass.size()])
	# Puerto: dique con grúas y contenedores, a la izquierda de la ciudad
	var px := LX - 10.0
	var pz := Z1 + 60.0
	_bx(px - 40.0, px + 10.0, -2.0, 1.0, pz - 20.0, pz, "concrete_d", false)
	for i in 3:
		_crane(px - 32.0 + i * 13.0, pz - 3.0)
	for i in 10:
		var cm: String = ["cont_r", "cont_b", "cont_g", "cont_w"][i % 4]
		_bx(px - 34.0 + (i % 5) * 6.5, px - 28.5 + (i % 5) * 6.5, 1.0, 3.6 + float(i / 5) * 2.6, pz - 16.0 + float(i / 5) * 3.0, pz - 13.6 + float(i / 5) * 3.0, cm, false)
	# Barcos y veleros fondeados
	for bt in [[40.0, zb - 40.0, 1.0], [70.0, zb - 150.0, 1.6], [-30.0, zb - 90.0, 0.8], [120.0, 30.0, 1.2], [-70.0, zb - 200.0, 2.4], [60.0, -40.0, 0.7]]:
		_boat(bt[0], bt[1], bt[2], rng)
	# Colinas verdes detrás de la ciudad y cordilleras en el horizonte (malla de picos, sin colisión)
	_clouds(rng, zb)
	_mountains(rng, [
		[LX + 200.0, Z1 - 70.0, 520.0, 110.0, 70.0, 0.0],
		[-380.0, zb - 640.0, 700.0, 300.0, 170.0, 1.0],
		[260.0, zb - 760.0, 820.0, 320.0, 210.0, 1.0],
		[760.0, zb - 520.0, 520.0, 260.0, 150.0, 1.0],
		[-700.0, zb - 260.0, 420.0, 220.0, 110.0, 1.0]])

## Nubes de buen tiempo: planos con textura suave, siempre de cara a la cámara (sin niebla).
static func _clouds(rng: RandomNumberGenerator, zb: float) -> void:
	var tex: Texture2D = load("res://assets/textures/world/cloud.png")
	for i in 16:
		var ang := rng.randf_range(-1.3, 1.6)
		var dist := rng.randf_range(1050.0, 1450.0)
		var loc := Vector3(sin(ang) * dist, rng.randf_range(250.0, 420.0), zb * 0.4 - cos(ang) * dist)
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = false
		sp.double_sided = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.pixel_size = rng.randf_range(0.65, 1.1)
		sp.modulate = Color(1, 1, 1, 0.9)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Courses.to_world(_c, loc)
		_kit.root.add_child(sp)

## r = [x, z, ancho, fondo, altura máx, lejanía 0..1] en coordenadas locales.
## Cordilleras como relieve real: cada sierra es una malla de alturas (rejilla 56 x 28) con ruido
## de crestas (FastNoiseLite ridged + fbm), envolvente elíptica para que nazca del suelo, laderas
## con pinar oscuro abajo, matorral, roca gris en pendientes fuertes y cumbres claras. Las sierras
## lejanas se funden con el color del horizonte (perspectiva aérea pintada en el color del vértice,
## sin niebla, para que no se vuelvan blancas). Una sola malla y un material para todas.
static func _mountains(rng: RandomNumberGenerator, ranges: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pine := Color(0.22, 0.36, 0.2)
	var scrub := Color(0.44, 0.5, 0.3)
	var rock := Color(0.56, 0.54, 0.5)
	var crest := Color(0.64, 0.62, 0.58)
	var haze := Color(0.62, 0.73, 0.86)
	# luz del sol de la arena (ZoneAtmosphere "arena": giro -42, -140): el relieve se sombrea aquí,
	# en el color del vértice, y el material es sin luz (sin contraluces azul marino ni brillos blancos)
	var to_sun := -(Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(-140.0), 0.0)) * Vector3.FORWARD)
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	nz.fractal_octaves = 5
	nz.frequency = 0.004
	var dn := FastNoiseLite.new()
	dn.frequency = 0.02
	dn.fractal_octaves = 3
	var base_i := 0
	for r in ranges:
		nz.seed = rng.randi()
		var NX := 56
		var NZ := 28
		var W: float = r[2]
		var D: float = r[3] * 1.6
		var H: float = r[4]
		var far_k: float = clampf(r[5], 0.0, 1.0)
		var hgt := PackedFloat32Array()
		hgt.resize((NX + 1) * (NZ + 1))
		for j in NZ + 1:
			for i in NX + 1:
				var u := float(i) / NX * 2.0 - 1.0
				var v := float(j) / NZ * 2.0 - 1.0
				var env := clampf(1.0 - (u * u * 0.85 + v * v), 0.0, 1.0)
				env = env * env * (3.0 - 2.0 * env)
				var lx: float = r[0] + u * W * 0.5
				var lz: float = r[1] + v * D * 0.5
				var n := (nz.get_noise_2d(lx, lz) + 1.0) * 0.5
				var h := H * env * (0.35 + 0.85 * n) + dn.get_noise_2d(lx, lz) * H * 0.05 * env
				hgt[j * (NX + 1) + i] = h - 4.0 + env * 2.0
		for j in NZ + 1:
			for i in NX + 1:
				var h: float = hgt[j * (NX + 1) + i]
				var hl: float = hgt[j * (NX + 1) + maxi(i - 1, 0)]
				var hr: float = hgt[j * (NX + 1) + mini(i + 1, NX)]
				var hd: float = hgt[maxi(j - 1, 0) * (NX + 1) + i]
				var hu: float = hgt[mini(j + 1, NZ) * (NX + 1) + i]
				var gx := (hr - hl) / (W / NX * 2.0)
				var gz := (hu - hd) / (D / NZ * 2.0)
				var slope := clampf(Vector2(gx, gz).length() * 0.9, 0.0, 1.0)
				var nrm := (Courses.basis_of(_c) * Vector3(-gx, 1.0, -gz)).normalized()
				var lit := 0.62 + 0.48 * maxf(nrm.dot(to_sun), 0.0)
				var t := clampf(h / H, 0.0, 1.0)
				var c := pine.lerp(scrub, smoothstep(0.25, 0.65, t))
				c = c.lerp(rock, clampf(smoothstep(0.75, 1.0, slope) * 0.7 + smoothstep(0.72, 0.95, t) * 0.5, 0.0, 1.0))
				c = c.lerp(crest, smoothstep(0.86, 1.0, t) * (1.0 - slope * 0.6) * 0.7)
				var jit := dn.get_noise_2d(float(i) * 7.0, float(j) * 7.0) * 0.06
				c = Color(c.r + jit, c.g + jit, c.b + jit * 0.6)
				c = Color(c.r * lit, c.g * lit, c.b * lit)
				c = c.lerp(haze, 0.1 + far_k * 0.32 - t * 0.05)
				var u := float(i) / NX * 2.0 - 1.0
				var v := float(j) / NZ * 2.0 - 1.0
				st.set_color(c)
				st.add_vertex(Courses.to_world(_c, Vector3(r[0] + u * W * 0.5, h, r[1] + v * D * 0.5)))
		for j in NZ:
			for i in NX:
				var a := base_i + j * (NX + 1) + i
				var b := a + 1
				var cc := a + NX + 1
				var d := cc + 1
				for k in [a, cc, b, b, cc, d]:
					st.add_index(k)
		base_i += (NX + 1) * (NZ + 1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Mountains"
	_kit.root.add_child(mi)

## Edificio residencial mediterráneo: cuerpo con ventanas, balcones corridos en la fachada que
## mira al mar, cornisa, azotea con casetón, depósito y antenas; a veces un ático retranqueado.
static func _med_building(x0: float, x1: float, z0: float, z1: float, floors: int, m: String, rng: RandomNumberGenerator, y0 := 0.0, face := -1.0) -> void:
	## Cuatro tipologías para que la ciudad no sea una fila de copias:
	##   0 residencial con balcones sueltos y azotea · 1 hotel con terrazas corridas en cada planta
	##   y banda de rótulo · 2 casa con tejado de teja a cuatro aguas · 3 bloque escalonado con
	##   áticos retranqueados y pérgola. Todas con pilastras en las esquinas, planta baja comercial
	##   con toldo, ménsulas bajo los balcones y cornisa.
	var style := rng.randi() % 4
	if style == 1:
		floors += 3
	var fh := 3.1
	var h := y0 + 1.2 + floors * fh
	var xf := x0 if face < 0 else x1          # fachada principal (balcones)
	var fs := -1.0 if face < 0 else 1.0
	var body_top := h if style != 3 else y0 + 1.2 + maxi(floors - 2, 2) * fh
	_bx(x0, x1, y0 - 1.0, body_top, z0, z1, m, false)
	# Pilastras de esquina y zócalo comercial con toldo
	for zz in [z0, z1]:
		_bx(minf(xf, xf + fs * 0.18), maxf(xf, xf + fs * 0.18), y0, body_top, zz - 0.25 if zz == z0 else zz - 0.35, zz + 0.35 if zz == z0 else zz + 0.25, "stucco_w", false)
	_bx(x0 - 0.05, x1 + 0.05, y0 + 1.2, y0 + 4.2, z0 - 0.05, z1 + 0.05, "stucco_w", false)
	var awn: String = ["mat_red", "sport_blue", "stucco_t", "sport_yellow", "cont_g"][rng.randi() % 5]
	var ab := Courses.basis_of(_c) * Basis(Vector3.FORWARD, deg_to_rad(-14.0 * fs))
	_kit.box_basis(_w(xf + fs * 0.75, y0 + 3.75, (z0 + z1) * 0.5), Vector3(1.5, 0.08, z1 - z0 - 2.0), ab, awn, false)
	# Balcones con losa, ménsulas y barandilla de vidrio (hotel: corridos en cada planta)
	var top_floor := floors if style != 3 else maxi(floors - 2, 2)
	for f in range(1, top_floor):
		var y := y0 + 1.2 + f * fh
		var run := style == 1 or f % 2 == 1
		var bz0 := z0 + 0.8
		var bz1 := z1 - 0.8
		if not run:
			var mid := (z0 + z1) * 0.5
			bz0 = mid - 2.2
			bz1 = mid + 2.2
		var bd := 1.3 if style == 1 else 1.0
		_bx(minf(xf, xf + fs * bd), maxf(xf, xf + fs * bd), y, y + 0.16, bz0, bz1, "stucco_w", false)
		var xg := xf + fs * (bd - 0.03)
		_bx(xg - 0.04, xg + 0.04, y + 0.16, y + 1.05, bz0, bz1, "glass" if style != 2 else "steel", false)
		_bx(xg - 0.05, xg + 0.05, y + 1.0, y + 1.06, bz0, bz1, "steel", false)
		if style != 1:
			for zz in [bz0 + 0.2, bz1 - 0.2]:
				_bx(minf(xf, xf + fs * bd * 0.8), maxf(xf, xf + fs * bd * 0.8), y - 0.35, y, zz - 0.08, zz + 0.08, "stucco_w", false)
	# Remates de cubierta según la tipología
	match style:
		2:
			_bx(x0 - 0.3, x1 + 0.3, h, h + 0.3, z0 - 0.3, z1 + 0.3, "stucco_w", false)
			var wd := x1 - x0 + 0.8
			var rise := minf(wd * 0.22, 3.5)
			var ang := atan2(rise, wd * 0.5)
			var sl := (wd * 0.5) / cos(ang)
			var cx := (x0 + x1) * 0.5
			for sd in [-1.0, 1.0]:
				var rb := Courses.basis_of(_c) * Basis(Vector3.FORWARD, -sd * ang)
				_kit.box_basis(_w(cx + sd * wd * 0.25, h + 0.3 + rise * 0.5, (z0 + z1) * 0.5), Vector3(sl, 0.18, z1 - z0 + 0.8), rb, "terracotta", false)
			_bx(cx - 0.6, cx + 0.6, h + 0.3, h + 0.3 + rise + 1.0, z0 + 2.0, z0 + 3.0, "brick", false)
		3:
			# dos áticos retranqueados con terraza, pérgola y jardineras
			var y1 := body_top
			_bx(x0 - 0.2, x1 + 0.2, y1, y1 + 0.3, z0 - 0.2, z1 + 0.2, "stucco_w", false)
			var xa := x0 + (x1 - x0) * 0.25 if face < 0 else x0
			var xb := x1 if face < 0 else x1 - (x1 - x0) * 0.25
			_bx(xa, xb, y1, y1 + fh, z0 + 1.0, z1 - 1.0, m, false)
			_bx(xa - 0.2, xb + 0.2, y1 + fh, y1 + fh + 0.25, z0 + 0.8, z1 - 0.8, "stucco_w", false)
			var xp := xa if face < 0 else xb
			for zz in [z0 + 1.2, (z0 + z1) * 0.5, z1 - 1.2]:
				_bx(xp + fs * 2.2 - 0.1, xp + fs * 2.2 + 0.1, y1 + 0.3, y1 + 2.7, zz - 0.1, zz + 0.1, "wood", false)
			_bx(minf(xp, xp + fs * 2.4), maxf(xp, xp + fs * 2.4), y1 + 2.7, y1 + 2.85, z0 + 1.0, z1 - 1.0, "wood", false)
			_bx(minf(xf, xf + fs * 0.6), maxf(xf, xf + fs * 0.6), y1 + 0.3, y1 + 0.9, z0 + 0.6, z1 - 0.6, "terracotta", false)
		_:
			_bx(x0 - 0.3, x1 + 0.3, h, h + 0.35, z0 - 0.3, z1 + 0.3, "stucco_w", false)
			_bx(x0 + 1.0, x0 + 4.0, h + 0.35, h + 2.8, z0 + 1.0, z0 + 4.0, "stucco_w", false)
			_kit.cyl(_w(x1 - 2.5, h + 1.3, z1 - 2.5), 0.9, 1.9, "steel", false, Basis(), 8)
			if style == 1:
				# banda del rótulo del hotel y marquesina de entrada
				_bx(minf(xf, xf + fs * 0.25), maxf(xf, xf + fs * 0.25), h - 1.6, h - 0.4, z0 + 2.0, z1 - 2.0, "graphite", false)
				_bx(minf(xf, xf + fs * 0.28), maxf(xf, xf + fs * 0.28), h - 1.3, h - 0.7, z0 + 3.0, z1 - 3.0, "lamp_glow", false)
				_bx(minf(xf, xf + fs * 3.0), maxf(xf, xf + fs * 3.0), y0 + 3.9, y0 + 4.15, (z0 + z1) * 0.5 - 3.0, (z0 + z1) * 0.5 + 3.0, "graphite", false)
			elif rng.randf() < 0.5:
				_bx(x0 + 3.0, x1 - 2.0, h + 0.35, h + fh, z0 + 2.0, z1 - 2.0, m, false)
				_bx(x0 + 2.0, x1 - 1.4, h + fh, h + fh + 0.3, z0 + 1.4, z1 - 1.4, "stucco_t", false)

## Torre moderna: dos cuerpos retranqueados, bandas de forjado, remate y antena.
static func _tower_bld(x: float, z: float, w: float, h: float, m: String) -> void:
	var h1 := h * 0.68
	_bx(x - w * 0.5, x + w * 0.5, -1.0, h1, z - w * 0.5, z + w * 0.5, m, false)
	_bx(x - w * 0.38, x + w * 0.38, h1, h, z - w * 0.38, z + w * 0.38, m, false)
	_bx(x - w * 0.52, x + w * 0.52, h1 - 0.6, h1 + 0.4, z - w * 0.52, z + w * 0.52, "concrete", false)
	_bx(x - w * 0.42, x + w * 0.42, h, h + 2.2, z - w * 0.42, z + w * 0.42, "concrete_d", false)
	_kit.cyl(_w(x, h + 8.0, z), 0.25, 12.0, "steel", false, Basis(), 6)

## Grúa portuaria amarilla (pórtico y pluma).
static func _crane(x: float, z: float) -> void:
	for dx in [-3.0, 3.0]:
		for dz in [-3.0, 3.0]:
			_bx(x + dx - 0.35, x + dx + 0.35, 1.0, 22.0, z + dz - 0.35, z + dz + 0.35, "sport_yellow", false)
	_bx(x - 3.6, x + 3.6, 20.0, 22.5, z - 3.6, z + 3.6, "sport_yellow", false)
	_bx(x - 30.0, x + 12.0, 22.5, 24.0, z - 0.8, z + 0.8, "sport_yellow", false)
	_bx(x - 2.0, x + 2.0, 24.0, 28.0, z - 1.5, z + 1.5, "graphite", false)

## Barco: casco blanco con franja, cubierta, puente y (si es velero) mástil y vela.
static func _boat(x: float, z: float, s: float, rng: RandomNumberGenerator) -> void:
	var yaw := float(_c.yaw) + rng.randf_range(-40.0, 40.0)
	var b := Courses.basis_of(_c) * Basis(Vector3.UP, deg_to_rad(yaw - float(_c.yaw)))
	var p := _w(x, -0.3, z)
	_kit.box_basis(p, Vector3(3.2, 1.4, 11.0) * s, b, "stucco_w", false)
	_kit.box_basis(p + b * Vector3(0, 0.45 * s, 0), Vector3(3.24, 0.18, 11.04) * s, b, "sport_blue", false)
	_kit.box_basis(p + b * Vector3(0, 1.1 * s, 1.0 * s), Vector3(2.4, 1.2, 4.0) * s, b, "stucco_w", false)
	_kit.box_basis(p + b * Vector3(0, 1.3 * s, -0.95 * s), Vector3(2.3, 0.5, 0.1) * s, b, "glass", false)
	if s < 1.0:
		_kit.box_basis(p + b * Vector3(0, 6.0 * s, -1.0 * s), Vector3(0.18, 11.0, 0.18) * s, b, "steel", false)
		_kit.box_basis(p + b * Vector3(0, 5.5 * s, -3.0 * s), Vector3(0.05, 8.0, 3.6) * s, b, "stucco_w", false)

# ================================================================== ARENA FREERUN (circuito fijo)
# Réplica pieza a pieza de la imagen de referencia: plaza costera compacta a varios niveles.
# Ejes locales: x a la derecha, -z hacia la torre (fondo de la imagen). Suelo a FY.
# Escala sacada de la imagen: puerta de la caseta 2,1 m, escalones de ~18 cm, contenedor rojo
# 2,4 m. Recorrido principal: salida en la pasarela oscura (z 0), pasillo central de la línea
# azul (x 7,6-10,8) hasta la base de la torre (meta, z -31); el resto son líneas libres por
# encima (cajas, bloques, escaleras, terrazas).

const FY := 0.02

static func fixed_def() -> Dictionary:
	return {"id": "arena_freerun", "name": "Arena FREERUN", "kind": "mixto", "diff": 1, "level": 1,
		"env": "Arena costera", "anchor": Vector3.ZERO, "yaw": 0.0, "width": 56.0, "length": 33.0,
		"floor": "arena_deck", "edge": "sport_yellow", "gates": [-12.0, -22.0], "pieces": [], "bot": [],
		"arena": true, "custom": true, "generated": true,
		"desc": "Arena de parkour costera: réplica de la imagen de referencia."}

## Construye la arena fija completa (suelo, todos los objetos, torre y paisaje).
static func build_fixed(kit: WorldKit, far: WorldKit, c: Dictionary) -> void:
	_c = c
	_kit = kit
	var s0 := kit.solids.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	_fx_floor(rng)
	_fx_front()
	_fx_left()
	_fx_center()
	_fx_right()
	_fx_back()
	_fx_tower()
	_fx_extra()
	_kit = far
	_skyline(rng, 33.0, -64.0)
	_kit = kit
	last_solids = kit.solids.slice(s0)

# ------------------------------------------------------------------ suelo y pintura
static func _fx_floor(rng: RandomNumberGenerator) -> void:
	_bx(-32.0, 32.0, FY - 1.0, FY, -64.0, 16.0, "arena_deck")
	_bx(-32.05, 32.05, FY - 1.6, FY - 0.95, -64.05, 16.05, "arena_conc_d", false)
	var z := 12.0
	while z > -62.0:
		for x in [-30.5, 30.5]:
			_kit.cyl(_w(x, -4.0, z), 0.6, 6.0, "arena_conc_d", false, Basis(), 8)
		z -= 12.0
	for i in 22:
		var gx := -28.0 + 4.0 * float(rng.randi() % 14)
		var gz := 12.0 - 4.0 * float(rng.randi() % 18)
		_bx(gx + 0.05, gx + 3.95, FY, FY + 0.004, gz - 3.95, gz - 0.05, "arena_deck_l" if i % 2 == 0 else "arena_deck_d", false)
	# Pasillo central: bordes amarillos y línea azul pintada (como en la imagen)
	for x in [7.4, 11.0]:
		_bx(x - 0.06, x + 0.06, FY, FY + 0.008, -31.0, 6.0, "sport_yellow", false)
	_bx(9.14, 9.26, FY, FY + 0.008, -30.0, 4.0, "sport_blue", false)
	# Mancha azul pintada delante a la izquierda
	_bx(-11.0, -6.5, FY, FY + 0.006, 8.0, 12.5, "sport_blue", false)
	# Salida (franja a cuadros) y meta
	for i in 12:
		_bx(-3.0 + i * 0.5, -2.5 + i * 0.5, FY, FY + 0.01, -0.25, 0.25, "cont_w" if i % 2 == 0 else "graphite", false)
	for i in 8:
		_bx(7.4 + i * 0.45, 7.85 + i * 0.45, FY, FY + 0.01, -31.25, -30.75, "cont_w" if i % 2 == 0 else "graphite", false)
	_label("META", Vector3(9.2, 3.4, -31.9), 0.0, 0.01, Color(1, 0.82, 0.1), Color(0.03, 0.03, 0.04), _kit.root, 140)

# ------------------------------------------------------------------ zona delantera
static func _fx_front() -> void:
	# Pasarela de rejilla oscura (salida) y valla baja con marco amarillo
	_bx(-4.0, 4.0, FY, FY + 0.012, -1.0, 10.0, "arena_deck_l", false)
	for zz in [-1.0, 10.0]:
		_bx(-4.0, 4.0, FY + 0.012, FY + 0.016, zz - 0.06, zz + 0.06, "sport_yellow", false)
	_rail_gate(3.0, 6.2, 0.6, 1.0)
	# Jardinera grande de hormigón con plantas (1,2 m)
	_planter(-10.0, -5.2, 1.0, 6.0, 1.2, 3)
	# Parapetos de la esquina delantera
	_bx(-32.0, -20.0, FY, 1.2, 9.0, 16.0, "arena_conc")
	_cap(-32.0, -20.0, 9.0, 16.0, 1.2)
	_bx(22.0, 32.0, FY, 1.2, 12.0, 16.0, "arena_conc")
	_cap(22.0, 32.0, 12.0, 16.0, 1.2)
	_palm(26.0, 11.0, 7.5, FY)
	_banner_pole_z(-16.5, 5.0)

# ------------------------------------------------------------------ densidad extra (primer plano y huecos)
static func _bush(x: float, z: float, y0: float, s: float) -> void:
	## Matorral mediterráneo: mata principal y dos menores de verdes distintos; a veces flor
	## (buganvilla / lavanda) asomando.
	var hs := absf(sin(x * 3.1 + z * 7.7) * 4375.85)
	hs -= floorf(hs)
	_kit.rock(_w(x, y0 + s * 0.35, z), Vector3(s, s * 0.7, s), "foliage", x * 13.0 + z * 7.0, false, 0.4, false)
	_kit.rock(_w(x + s * 0.45, y0 + s * 0.22, z - s * 0.3), Vector3(s * 0.6, s * 0.45, s * 0.6), "pine", hs * 200.0, false, 0.45, false)
	_kit.rock(_w(x - s * 0.4, y0 + s * 0.18, z + s * 0.35), Vector3(s * 0.5, s * 0.36, s * 0.5), "grass", hs * 90.0, false, 0.45, false)
	if hs > 0.55:
		_kit.rock(_w(x + s * 0.1, y0 + s * 0.62, z + s * 0.1), Vector3(s * 0.45, s * 0.3, s * 0.45), "purple" if hs > 0.8 else "facade_coral", hs * 50.0, false, 0.5, false)


static func _fx_extra() -> void:
	var bb := Courses.basis_of(_c)
	# Primer plano izquierdo: bloque de 1,4 m con jardinera, arbustos y caja de madera
	_bx(-19.0, -9.0, FY, 1.4, 6.0, 14.0, "arena_conc")
	_cap(-19.0, -9.0, 6.0, 14.0, 1.4)
	_planter(-18.6, -14.0, 6.4, 13.6, 0.7, 3, 1.4)
	_wood_box(_w(-11.2, 1.4 + 0.7, 9.0), Vector3(2.6, 1.4, 2.2), float(_c.yaw))
	_kit.stairs(_w(-7.6, FY, 14.0), bb * Vector3.FORWARD, 3.0, 1.4, 2.6, "arena_conc_d")
	_railing_x(6.0, -19.0, -9.0, 1.4, 1.0)
	# Primer plano central: plataforma con rampa de rejilla oscura que baja hacia la salida
	_bx(-4.0, 4.0, FY, 1.6, 11.0, 16.0, "arena_conc_d")
	_cap(-4.0, 4.0, 11.0, 16.0, 1.6)
	_kit.stairs(_w(0.0, FY, 7.0), bb * Vector3.BACK, 4.0, 1.6, 4.0, "rubber")
	_mesh_fence_z(-4.1, 11.0, 16.0, 1.6, 1.0)
	_mesh_fence_z(4.1, 11.0, 16.0, 1.6, 1.0)
	# Primer plano derecho: jardineras escalonadas con arbustos y marcas en el suelo
	_planter(12.5, 21.0, 8.0, 12.0, 1.0, 3)
	_planter(14.0, 21.0, 3.0, 7.0, 0.6, 2)
	_bx(12.0, 12.3, FY, 1.0, -1.0, 12.0, "arena_conc")
	_bx(12.0, 12.3, 1.0, 1.04, -1.0, 12.0, "sport_yellow", false)
	_floor_chevrons(5.4, 4.0, -1.0)
	# Muretes de 1 m con borde amarillo que separan las zonas del centro
	for w in [[-4.0, 1.0, -15.6], [-15.0, -8.0, -16.8], [12.0, 16.0, -20.0]]:
		_bx(w[0], w[1], FY, 1.0, w[2] - 0.15, w[2] + 0.15, "arena_conc")
		_bx(w[0], w[1], 1.0, 1.04, w[2] - 0.17, w[2] + 0.17, "sport_yellow", false)
	_bx(-1.0, -0.7, FY, 1.0, -7.6, -0.8, "arena_conc")
	_bx(-1.0, -0.7, 1.0, 1.04, -7.6, -0.8, "sport_yellow", false)
	# Arbustos y vegetación repartidos por los bordes de las plataformas
	for b in [[-18.0, -1.0, FY], [-17.6, -9.0, FY], [-8.0, -18.0, FY], [1.4, -14.6, FY], [6.6, -20.5, FY],
			[16.4, -8.0, FY], [20.0, -21.0, FY], [27.0, -20.0, FY], [29.0, -32.0, FY], [-3.0, -28.0, FY],
			[24.0, 2.0, 2.6], [28.0, -6.0, 2.6], [-14.0, -29.0, 5.2], [4.0, -42.0, 6.6], [-10.0, -42.0, 6.6]]:
		_bush(b[0], b[1], b[2], 1.4)
	# Más cajas de madera y rojas como en la referencia
	_crate_wood(-2.0, 3.4, -10.5, 1.0)
	_crate_wood(22.0, 3.6, -26.0, 1.1)
	_crate_red(-13.0, 3.4, -11.5)
	_crate_red(15.0, 2.6, -15.5)
	_crate_wood(-8.0, 5.2, -24.0, 1.0)

# ------------------------------------------------------------------ lado izquierdo
static func _fx_left() -> void:
	# Gran muro de contención con terraza arriba (5,6 m) y el logotipo FREERUN PROJECT
	var h := 5.6
	_bx(-32.0, -19.0, FY, h, -34.0, 4.0, "arena_conc")
	_cap(-32.0, -19.0, -34.0, 4.0, h)
	for y in [1.9, 3.8]:
		_bx(-19.02, -18.98, y - 0.03, y + 0.03, -34.0, 4.0, "arena_conc_d", false)
	var dark := Color(0.04, 0.045, 0.05)
	_label("F", Vector3(-18.96, 2.8, -6.0), 90.0, 0.03, dark, Color(dark, 0.0), _kit.root, 220)
	_label("FREERUN", Vector3(-18.96, 3.3, -13.0), 90.0, 0.013, dark, Color(dark, 0.0), _kit.root, 220)
	_label("PROJECT", Vector3(-18.96, 2.1, -16.6), 90.0, 0.0065, dark, Color(dark, 0.0), _kit.root, 160)
	# Arriba: jardinera corrida con plantas, barandilla y palmeras
	_bx(-21.2, -19.4, h, h + 0.6, -32.0, 2.0, "arena_conc")
	_bx(-21.0, -19.6, h + 0.6, h + 0.62, -31.8, 1.8, "grass", false)
	var z := 0.0
	while z > -32.0:
		_kit.rock(_w(-20.3, h + 0.95, z), Vector3(1.6, 0.8, 2.2), "foliage", z * 7.0, false, 0.35, false)
		z -= 3.0
	_railing_zy(-21.6, 3.5, -33.5, h, 1.0)
	_palm(-25.0, -2.0, 7.0, h)
	_palm(-26.0, -24.0, 8.0, h)
	_banner_pole_z(-23.5, -10.0, h)
	_banner_pole_z(-23.5, -28.0, h)
	# Escalera de subida a la terraza (al fondo del muro, junto al edificio)
	_kit.stairs(_w(-17.6, FY, -27.0), Courses.basis_of(_c) * Vector3.FORWARD, 7.0, h, 2.6, "arena_conc_d")
	_bx(-19.0, -16.3, FY, h, -36.0, -34.0, "arena_conc")
	# Jardinera baja a lo largo del pie del muro
	_planter(-19.0, -16.6, -12.0, 2.0, 0.9, 4)
	_banner_pole_z(-16.0, -16.0)
	# Plataforma de la caja de madera grande (1,5 m) con su escalera y la valla de malla
	_bx(-15.0, -7.0, FY, 1.5, -6.0, -1.0, "arena_conc")
	_cap(-15.0, -7.0, -6.0, -1.0, 1.5)
	_kit.stairs(_w(-13.75, FY, 3.0), Courses.basis_of(_c) * Vector3.FORWARD, 4.0, 1.5, 2.5, "arena_conc_d")
	_wood_box(_w(-11.0, 1.5 + 0.7, -3.3), Vector3(4.0, 1.4, 2.6), float(_c.yaw))
	_mesh_fence_z(-7.15, -1.2, -5.8, 1.5, 2.2)
	# Escalera de la plataforma a la terraza media (3,4 m) que sigue en la azotea de la caseta
	_kit.stairs(_w(-10.8, 1.5, -6.0), Courses.basis_of(_c) * Vector3.FORWARD, 3.4, 1.9, 2.4, "arena_conc_d")
	_bx(-15.0, -4.2, FY, 3.4, -14.0, -9.4, "arena_conc")
	_cap(-15.0, -4.2, -14.0, -9.4, 3.4)
	_railing_x(-9.5, -15.0, -12.2, 3.4, 1.0)
	# Bloque gris de chapa entre la terraza y el fondo (5,2 m)
	_clad(-12.0, -6.0, -30.0, -20.0, 5.2, -6.0, -1.0)
	_railing_x(-20.15, -12.0, -6.0, 5.2, 1.0)
	# Edificio con helipuerto al fondo a la izquierda (9,5 m)
	_helipad_h(-32.0, -19.0, -36.0, -56.0, 9.5)
	_banner_pole_z(-17.5, -38.0)

# ------------------------------------------------------------------ centro
static func _fx_center() -> void:
	# Bloque de la colchoneta azul (2,6 m): chapa oscura y panel de madera en el frente
	var h := 2.6
	_bx(2.0, 7.0, FY, h, -7.0, -2.0, "arena_conc_d")
	_cap(2.0, 7.0, -7.0, -2.0, h)
	_bx(2.0, 7.0, h + 0.06, h + 0.16, -7.0, -2.0, "sport_blue", false)
	_bx(4.6, 6.9, 0.05, h - 0.15, -1.99, -1.95, "arena_wood", false)
	var y := 0.35
	while y < h - 0.2:
		_bx(4.6, 6.9, y, y + 0.025, -1.96, -1.93, "arena_wood_d", false)
		y += 0.3
	for i in 4:
		var xx := 2.2 + i * 0.6
		_bx(xx - 0.02, xx + 0.02, 0.1, h - 0.1, -1.97, -1.94, "graphite", false)
	# Caseta de hormigón con puerta de madera (3,4 m)
	_bx(-4.0, 1.0, FY, 3.4, -13.0, -8.0, "arena_conc")
	_cap(-4.0, 1.0, -13.0, -8.0, 3.4)
	_bx(-2.1, -1.0, FY, 2.1, -7.99, -7.95, "arena_wood_d", false)
	_bx(-2.2, -0.9, 2.1, 2.18, -7.99, -7.93, "graphite", false)
	_bx(-1.2, -1.12, 1.0, 1.1, -7.95, -7.9, "metal_y", false)
	# Escalera metálica oscura junto a la caseta, hasta la azotea (3,4 m)
	_kit.stairs(_w(3.0, FY, -7.6), Courses.basis_of(_c) * Vector3.FORWARD, 4.4, 3.4, 2.8, "graphite")
	_bx(1.6, 4.4, FY, 3.4, -13.4, -12.0, "arena_conc_d")
	# Caja de madera pequeña con marca amarilla (1,6 m)
	_wood_box(_w(6.0, 0.8, -9.8), Vector3(1.2, 1.6, 1.2), float(_c.yaw))
	_bx(5.8, 6.2, 1.1, 1.3, -9.19, -9.17, "sport_yellow", false)
	# Plataforma alta de los contenedores rojos (4,6 m)
	_bx(-6.0, 2.0, FY, 4.6, -20.0, -14.0, "arena_conc_d")
	_cap(-6.0, 2.0, -20.0, -14.0, 4.6)
	_container_red(-3.4, 4.6, -16.0, 2.4)
	_container_red(-0.6, 4.6, -16.6, 2.4)
	_container_red(-2.0, 5.8, -16.3, 2.4)
	_railing_x(-14.15, -6.0, -4.2, 4.6, 1.0)
	_railing_x(-19.85, -6.0, 2.0, 4.6, 1.0)
	# Rejillas de palés sobre un marco bajo (0,7 m)
	_bx(3.0, 7.0, FY, 0.55, -17.0, -14.5, "graphite")
	var gx := 3.15
	while gx < 7.0:
		_bx(gx, gx + 0.1, 0.55, 0.7, -16.9, -14.6, "arena_wood_d", false)
		gx += 0.3
	# Colchonetas azules en el suelo delante del bloque de los chevrones
	_bx(-1.5, 2.5, FY, 0.17, -23.5, -21.2, "sport_blue")

# ------------------------------------------------------------------ lado derecho
static func _fx_right() -> void:
	# Rampa oscura con chevrones pintados entre muretes de 1,2 m y valla de rejilla al fondo
	_bx(11.6, 16.6, FY, FY + 0.03, -6.0, 4.0, "rubber", false)
	for j in 2:
		var cz := 1.5 - j * 4.0
		for s in [-1.0, 1.0]:
			for k in 2:
				_kit.box(_w(13.2 + k * 1.6, FY + 0.04, cz + s * 0.35), Vector3(0.9, 0.01, 0.22), "sport_yellow", float(_c.yaw) - s * 50.0, false)
	_bx(11.2, 11.6, FY, 1.2, -6.0, 4.0, "arena_conc")
	_cap(11.2, 11.6, -6.0, 4.0, 1.2)
	_bx(16.6, 17.0, FY, 1.2, -6.0, 4.0, "arena_conc")
	_mesh_fence_x(-6.0, 11.6, 16.6, FY, 1.2)
	# Muro diagonal de 2,6 m que sostiene la terraza derecha
	_bx(17.0, 17.8, FY, 2.6, -12.0, 10.0, "arena_conc")
	_cap(17.0, 17.8, -12.0, 10.0, 2.6)
	_bx(17.8, 30.0, FY, 2.6, -12.0, 10.0, "arena_conc")
	_cap(17.8, 30.0, -12.0, 10.0, 2.6)
	_kit.stairs(_w(20.3, FY, 14.0), Courses.basis_of(_c) * Vector3.FORWARD, 4.0, 2.6, 2.6, "arena_conc_d")
	# Arriba: barandilla de malla roja, cajas de madera, jardinera, palmera y estandartes
	_mesh_fence_z(18.2, 9.5, -11.5, 2.6, 1.1, "metal_r")
	_wood_box(_w(22.2, 2.6 + 0.8, -7.0), Vector3(2.4, 1.6, 1.8), float(_c.yaw))
	_wood_box(_w(24.8, 2.6 + 0.8, -7.4), Vector3(2.4, 1.6, 1.8), float(_c.yaw))
	_wood_box(_w(23.5, 4.2 + 0.7, -7.2), Vector3(2.2, 1.4, 1.6), float(_c.yaw))
	_planter(26.0, 29.4, -4.0, 2.0, 0.6, 3, 2.6)
	_palm(27.6, 6.0, 7.0, 2.6)
	_banner_pole_z(28.6, -1.0, 2.6)
	_banner_pole_z(29.6, -1.0, 2.6)
	# Escalera azul hasta el bloque gris de chapa (2,6 m)
	_kit.stairs(_w(13.5, FY, -9.0), Courses.basis_of(_c) * Vector3.FORWARD, 4.0, 2.6, 3.0, "sport_blue")
	_clad(11.0, 18.0, -18.0, -13.0, 2.6, 11.0, 1.0)
	_railing_x(-13.15, 15.2, 18.0, 2.6, 1.0)
	# Cajas rojas pequeñas y cajas de madera en el suelo
	_crate_red(12.4, FY, -19.6)
	_crate_red(14.4, FY, -21.0)
	_wood_box(_w(16.5, 1.0, -19.6), Vector3(2.0, 2.0, 1.8), float(_c.yaw))
	_wood_box(_w(18.9, 0.8, -21.2), Vector3(1.6, 1.6, 1.6), float(_c.yaw))
	# Bloque de chapa con frente de madera al fondo a la derecha (3,6 m)
	_wood_front(18.0, 26.0, -30.0, -22.0, 3.6, 18.0, 1.0)
	_crate_wood(22.0, 3.6, -26.0, 1.2)
	# Barandilla de vidrio sobre el mar y palmeras de la orilla derecha
	_railing_z(31.6, 15.0, -62.0, 1.1, true, true)
	_palm(29.0, -16.0, 8.0, FY)
	_planter(27.0, 31.0, -20.0, -12.5, 0.8, 3)
	_banner_pole_z(24.5, -34.0)

# ------------------------------------------------------------------ fondo (chevrones y cubierta alta)
static func _fx_back() -> void:
	# Bloque oscuro de 5 m con el panel de chevrones amarillos mirando a la salida
	_bx(-2.0, 6.0, FY, 5.0, -30.0, -24.0, "arena_conc_d")
	_cap(-2.0, 6.0, -30.0, -24.0, 5.0)
	_chevron_panel_z(0.0, 4.0, 1.4, 4.0, -24.0)
	_railing_x(-24.15, -2.0, 6.0, 5.0, 1.0)
	_crate_wood(3.4, 5.0, -26.6, 1.2)
	_crate_wood(4.8, 5.0, -27.2, 1.2)
	# Cubierta alta (6,6 m) con su parapeto de chevrones, focos y estandartes azules
	var h := 6.6
	_bx(-12.0, 6.0, FY, h, -44.0, -30.0, "arena_conc")
	_cap(-12.0, 6.0, -44.0, -30.0, h)
	_railing_x(-30.15, -12.0, -2.0, h, 1.0)
	_bx(-7.0, 5.0, h, h + 2.4, -44.0, -43.4, "arena_conc_d")
	_chevron_panel_z(-3.0, 1.0, h + 0.4, h + 2.2, -43.4)
	_railing_x(-43.0, -12.0, -7.2, h, 1.0)
	_wood_box(_w(-8.5, h + 0.6, -36.0), Vector3(2.2, 1.2, 1.6), float(_c.yaw))
	_wood_box(_w(-6.0, h + 0.6, -36.4), Vector3(2.0, 1.2, 1.6), float(_c.yaw))
	_container_red(-10.0, h, -32.6, 2.4)
	_banner_pole_z(-2.0, -41.0, h)
	_banner_pole_z(0.4, -41.0, h)
	for x in [-11.0, 4.6]:
		_flood_pole(x, -42.6, h)
	# Escalera de la azotea del bloque de chapa (5,2) a la cubierta alta (6,6)

# ------------------------------------------------------------------ torre
static func _fx_tower() -> void:
	var x0 := 6.0
	var x1 := 16.0
	var z0 := -32.0
	var z1 := -44.0
	var H := 18.0
	_bx(x0, x1, FY, H, z1, z0, "arena_conc")
	_cap(x0, x1, z1, z0, H)
	for y in [4.5, 9.0, 13.5]:
		_bx(x0 - 0.02, x1 + 0.02, y - 0.03, y + 0.03, z1 - 0.02, z0 + 0.02, "arena_conc_d", false)
	# Ventanas oscuras de la planta alta
	for i in 4:
		var xx := x0 + 1.4 + i * 2.4
		_bx(xx - 0.5, xx + 0.5, H - 3.0, H - 1.2, z0 - 0.01, z0 + 0.03, "glass", false)
	# Gran estandarte rojo con la F
	_bx(8.3, 13.7, 5.5, 14.4, z0, z0 + 0.08, "mat_red", false)
	_bx(8.2, 13.8, 14.4, 14.56, z0, z0 + 0.12, "graphite", false)
	_label("F", Vector3(11.0, 10.4, z0 + 0.1), 0.0, 0.026, Color(1, 1, 1), Color(0.5, 0.05, 0.05, 0.0), _kit.root, 220)
	# Azotea: jaula de barandillas, caseta y antena
	_railing_x(z0 - 0.15, x0, x1, H, 1.2)
	_railing_x(z1 + 0.15, x0, x1, H, 1.2)
	for xx in [x0 + 0.1, x1 - 0.1]:
		var n := 6
		for i in n + 1:
			var zz := lerpf(z0, z1, float(i) / n)
			_bx(xx - 0.04, xx + 0.04, H, H + 1.2, zz - 0.04, zz + 0.04, "graphite", false)
		_bx(xx - 0.05, xx + 0.05, H + 1.14, H + 1.2, z1, z0, "graphite", false)
	_bx(x0 + 2.0, x1 - 4.0, H, H + 2.2, z1 + 2.0, z0 - 3.0, "arena_conc_d", false)
	_kit.cyl(_w(x0 + 3.0, H + 5.0, (z0 + z1) * 0.5), 0.06, 10.0, "graphite", false, Basis(), 6)
	for xx in [x0 + 0.5, x1 - 0.5]:
		_bx(xx - 0.4, xx + 0.4, H + 1.3, H + 1.8, z0 - 0.4, z0 - 0.1, "graphite", false)
		_bx(xx - 0.35, xx + 0.35, H + 1.35, H + 1.75, z0 - 0.1, z0 - 0.07, "lamp_glow", false)
	# Balcones al mar con escalera exterior
	for lv in [6.0, 12.0]:
		_bx(x1, x1 + 1.6, lv - 0.25, lv, z1, z0, "arena_conc_d")
		_bx(x1 + 1.56, x1 + 1.62, lv - 0.3, lv - 0.22, z1, z0, "sport_yellow", false)

# ------------------------------------------------------------------ piezas de la arena fija
static func _planter(x0: float, x1: float, z0: float, z1: float, h: float, n: int, y0 := FY) -> void:
	var za := minf(z0, z1)
	var zb := maxf(z0, z1)
	_bx(x0, x1, y0, y0 + h, za, zb, "arena_conc")
	_cap(x0, x1, za, zb, y0 + h)
	_bx(x0 + 0.15, x1 - 0.15, y0 + h, y0 + h + 0.03, za + 0.15, zb - 0.15, "grass", false)
	for j in n:
		var t := (float(j) + 0.5) / n
		_kit.rock(_w(lerpf(x0, x1, 0.5), y0 + h + 0.45, lerpf(za, zb, t)), Vector3((x1 - x0) * 0.75, 1.0, (zb - za) / n * 0.95), "foliage", float(j * 53), false, 0.4, false)

## Valla baja de tubo con marco amarillo (pasavallas), colisión sólida.
static func _rail_gate(x0: float, x1: float, z: float, h: float) -> void:
	_kit.collider(_w((x0 + x1) * 0.5, FY + h * 0.5, z), Vector3(x1 - x0, h, 0.12), float(_c.yaw))
	for xx in [x0 + 0.05, x1 - 0.05]:
		_bx(xx - 0.05, xx + 0.05, FY, FY + h, z - 0.05, z + 0.05, "metal_y", false)
	_bx(x0, x1, FY + h - 0.08, FY + h, z - 0.05, z + 0.05, "metal_y", false)
	_bx(x0, x1, FY + h * 0.5 - 0.03, FY + h * 0.5 + 0.03, z - 0.03, z + 0.03, "graphite", false)
	_bx(x0, x1, FY + 0.12, FY + 0.18, z - 0.03, z + 0.03, "graphite", false)

## Valla de malla metálica (marco y barrotes) a lo largo de z, con colisión.
static func _mesh_fence_z(x: float, z0: float, z1: float, y0: float, h: float, mat := "graphite") -> void:
	_kit.collider(_w(x, y0 + h * 0.5, (z0 + z1) * 0.5), Vector3(0.08, h, absf(z1 - z0)), float(_c.yaw))
	var za := minf(z0, z1)
	var zb := maxf(z0, z1)
	for yy in [y0 + 0.05, y0 + h - 0.05]:
		_bx(x - 0.05, x + 0.05, yy - 0.05, yy + 0.05, za, zb, mat, false)
	var zz := za
	while zz <= zb + 0.01:
		_bx(x - 0.02, x + 0.02, y0, y0 + h, zz - 0.015, zz + 0.015, mat, false)
		zz += 0.18
	zz = za
	while zz <= zb + 0.01:
		_bx(x - 0.05, x + 0.05, y0, y0 + h, zz - 0.05, zz + 0.05, mat, false)
		zz += 2.0

static func _mesh_fence_x(z: float, x0: float, x1: float, y0: float, h: float) -> void:
	_kit.collider(_w((x0 + x1) * 0.5, y0 + h * 0.5, z), Vector3(absf(x1 - x0), h, 0.08), float(_c.yaw))
	for yy in [y0 + 0.05, y0 + h - 0.05]:
		_bx(x0, x1, yy - 0.05, yy + 0.05, z - 0.05, z + 0.05, "graphite", false)
	var xx := x0
	while xx <= x1 + 0.01:
		_bx(xx - 0.015, xx + 0.015, y0, y0 + h, z - 0.02, z + 0.02, "graphite", false)
		xx += 0.18

## Contenedor rojo (2,4 × 1,2 × 1,2) con nervios y franja.
static func _container_red(x: float, y0: float, z: float, w: float) -> void:
	_bx(x - w * 0.5, x + w * 0.5, y0, y0 + 1.2, z - 0.6, z + 0.6, "cont_r")
	var n := int(w / 0.4)
	for i in n + 1:
		var xx := x - w * 0.5 + i * w / n
		_bx(xx - 0.02, xx + 0.02, y0 + 0.05, y0 + 1.15, z + 0.6, z + 0.63, "metal_r", false)
	_bx(x - w * 0.5 - 0.02, x + w * 0.5 + 0.02, y0 + 1.12, y0 + 1.2, z - 0.62, z + 0.62, "graphite", false)

## Panel de chevrones amarillos («« ») en una cara que mira a +z.
static func _chevron_panel_z(x0: float, x1: float, y0: float, y1: float, zf: float) -> void:
	_bx(x0, x1, y0, y1, zf, zf + 0.04, "graphite", false)
	var yb := Courses.basis_of(_c)
	var yc := (y0 + y1) * 0.5
	var hh := (y1 - y0) * 0.36
	for j in 2:
		var cx := lerpf(x0, x1, 0.33 + 0.34 * j)
		for s in [-1.0, 1.0]:
			var p := _w(cx + 0.2, yc + s * hh * 0.5, zf + 0.06)
			_kit.box_basis(p, Vector3(0.24, hh * 1.25, 0.03), yb * Basis(Vector3.BACK, deg_to_rad(s * 42.0)), "sport_yellow", false)

## Mástil con estandarte azul con la F (mirando a la salida, +z).
static func _banner_pole_z(x: float, z: float, y0 := FY) -> void:
	_kit.cyl(_w(x, y0 + 3.6, z), 0.08, 7.2, "graphite", true, Basis(), 6)
	_bx(x - 0.48, x + 0.48, y0 + 3.4, y0 + 6.6, z - 0.04, z + 0.04, "sport_blue", false)
	_bx(x - 0.55, x + 0.55, y0 + 6.6, y0 + 6.7, z - 0.06, z + 0.06, "graphite", false)
	for f in [1.0, -1.0]:
		_label("F", Vector3(x, y0 + 5.1, z + f * 0.06), 0.0 if f > 0 else 180.0, 0.012, Color(1, 1, 1), Color(0.05, 0.2, 0.55), _kit.root, 120)
	_bx(x - 0.3, x + 0.3, y0 + 7.0, y0 + 7.4, z - 0.15, z + 0.15, "graphite", false)
	_bx(x - 0.26, x + 0.26, y0 + 7.04, y0 + 7.36, z + 0.15, z + 0.18, "lamp_glow", false)

static func _flood_pole(x: float, z: float, y0: float) -> void:
	_kit.cyl(_w(x, y0 + 3.0, z), 0.08, 6.0, "graphite", false, Basis(), 6)
	for sx in [-0.35, 0.35]:
		_bx(x + sx - 0.25, x + sx + 0.25, y0 + 5.8, y0 + 6.3, z - 0.1, z + 0.2, "graphite", false)
		_bx(x + sx - 0.21, x + sx + 0.21, y0 + 5.84, y0 + 6.26, z + 0.2, z + 0.23, "lamp_glow", false)

static func _helipad_h(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	var za := minf(z0, z1)
	var zb := maxf(z0, z1)
	_bx(x0, x1, FY, h, za, zb, "arena_conc")
	_cap(x0, x1, za, zb, h)
	for fl in [1.2, 4.6]:
		_bx(x1 - 0.02, x1 + 0.03, fl, fl + 2.2, za + 0.6, zb - 0.6, "glass", false)
		_bx(x0 + 0.5, x1 - 0.5, fl, fl + 2.2, zb - 0.02, zb + 0.03, "glass", false)
		var i := 0.0
		while i <= 1.0:
			_bx(x1 - 0.04, x1 + 0.05, fl, fl + 2.2, lerpf(za + 0.6, zb - 0.6, i) - 0.06, lerpf(za + 0.6, zb - 0.6, i) + 0.06, "graphite", false)
			i += 0.125
	_bx(x0 + 0.4, x1 - 0.4, h + 0.06, h + 0.1, za + 0.4, zb - 0.4, "arena_conc_d", false)
	var cx := (x0 + x1) * 0.5
	var cz := (za + zb) * 0.5
	for k in 28:
		var a := TAU * k / 28.0
		_kit.box(_w(cx + cos(a) * 4.0, h + 0.11, cz + sin(a) * 4.0), Vector3(0.28, 0.01, 0.95), "cont_w", float(_c.yaw) - rad_to_deg(a), false)
	for sx in [-1.0, 1.0]:
		_bx(cx + sx * 1.0 - 0.22, cx + sx * 1.0 + 0.22, h + 0.1, h + 0.112, cz - 1.6, cz + 1.6, "cont_w", false)
	_bx(cx - 1.0, cx + 1.0, h + 0.1, h + 0.112, cz - 0.2, cz + 0.2, "cont_w", false)
	_railing_x(zb - 0.2, x0 + 0.2, x1 - 0.2, h, 1.0)

## Barandilla a lo largo de z apoyada a la altura y0.
static func _railing_zy(x: float, z0: float, z1: float, y0: float, h: float) -> void:
	var n := maxi(1, int(absf(z1 - z0) / 1.8))
	for i in n + 1:
		var zz := lerpf(z0, z1, float(i) / n)
		_bx(x - 0.04, x + 0.04, y0, y0 + h, zz - 0.04, zz + 0.04, "graphite", false)
	_bx(x - 0.05, x + 0.05, y0 + h - 0.06, y0 + h, minf(z0, z1), maxf(z0, z1), "graphite", false)
	_bx(x - 0.025, x + 0.025, y0 + h * 0.5 - 0.025, y0 + h * 0.5 + 0.025, minf(z0, z1), maxf(z0, z1), "graphite", false)

# ================================================================== FONDO DE FREERUN CREATOR
## Costa alrededor de la plataforma de construcción del editor (solo vista, sin colisión): paseo
## marítimo con palmeras y ciudad de estuco al fondo, torres de cristal, puerto con grúas y
## contenedores a la izquierda, promontorio con faro a la derecha, barcos, montañas y nubes.
## half = medio lado de la plataforma (el fondo siempre queda fuera de la zona de construcción).
static func creator_backdrop(far: WorldKit, half: float) -> void:
	_c = {"anchor": Vector3.ZERO, "yaw": 0.0}
	_kit = far
	far.vis_end = 1800.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var zq := -half - 34.0                 # línea del muelle del fondo
	# Paseo marítimo del fondo: muelle de hormigón, acera y tierra firme
	_bx(-half - 160.0, half + 160.0, -3.0, 0.6, zq - 14.0, zq, "concrete_d", false)
	_bx(-half - 160.0, half + 160.0, 0.6, 0.75, zq - 14.0, zq - 1.0, "sidewalk", false)
	_bx(-half - 400.0, half + 400.0, -3.0, 0.9, zq - 380.0, zq - 14.0, "plaza", false)
	var x := -half - 120.0
	while x < half + 120.0:
		_palm(x + rng.randf_range(-2.0, 2.0), zq - 4.0, rng.randf_range(7.0, 10.0), 0.75)
		x += rng.randf_range(14.0, 22.0)
	# Manzanas de estuco: fachada mirando a la plataforma (+z), más altas hacia el fondo
	var facades := ["facade_w", "facade_o", "facade_t", "facade_lemon", "facade_coral", "facade_w", "facade_sky", "facade_o"]
	var row := 0
	var zr := zq - 20.0
	while row < 4:
		x = -half - 110.0 + rng.randf_range(0.0, 8.0)
		while x < half + 110.0:
			var w := rng.randf_range(12.0, 22.0)
			var d := rng.randf_range(12.0, 18.0)
			var floors := int(rng.randf_range(3.0, 6.0) + row * rng.randf_range(0.5, 2.0))
			_med_building_z(x, x + w, zr - d, zr, floors, facades[rng.randi() % facades.size()], rng)
			x += w + rng.randf_range(3.0, 8.0)
		zr -= rng.randf_range(26.0, 34.0)
		row += 1
	var glass := ["tower_glass", "tower_glass_g", "tower_glass_c", "tower_glass"]
	for i in 7:
		var cen := 1.0 - absf(float(i) - 3.0) / 3.0
		_tower_bld(-60.0 + i * 22.0 + rng.randf_range(-4.0, 4.0), zq - 150.0 - rng.randf_range(0.0, 60.0), rng.randf_range(12.0, 17.0), 46.0 + cen * 50.0 + rng.randf_range(-6.0, 8.0), glass[i % 4])
	# Puerto a la izquierda: dique, grúas y contenedores apilados
	var px := -half - 70.0
	_bx(px - 30.0, px + 18.0, -3.0, 1.0, -half - 20.0, half + 30.0, "concrete_d", false)
	for i in 3:
		_crane_z(px - 8.0, -half + 10.0 + i * 30.0)
	for i in 16:
		var cm: String = ["cont_r", "cont_b", "cont_g", "cont_w"][i % 4]
		var cz := -half + 2.0 + (i % 8) * 7.0
		var lvl := float(i / 8)
		_bx(px - 22.0, px - 10.0, 1.0 + lvl * 2.6, 3.6 + lvl * 2.6, cz, cz + 2.4, cm, false)
	# Promontorio rocoso con faro a la derecha
	var lx := half + 60.0
	var lz := -half + 10.0
	_kit.rock(_w(lx, 1.0, lz), Vector3(46.0, 16.0, 52.0), "rock", 20.0, false, 0.35, false)
	_kit.rock(_w(lx + 8.0, 6.0, lz - 6.0), Vector3(28.0, 10.0, 30.0), "grass", 50.0, false, 0.3, false)
	_lighthouse(lx + 4.0, lz - 4.0, 10.0)
	for p in [[lx - 10.0, lz + 14.0], [lx - 14.0, lz + 4.0], [lx + 14.0, lz + 10.0]]:
		_palm(p[0], p[1], rng.randf_range(6.5, 8.5), 6.0)
	# Barcos fondeados entre la plataforma y la costa
	for bt in [[half + 30.0, half - 10.0, 1.0], [half + 40.0, -10.0, 0.7], [-half - 30.0, half + 40.0, 1.4], [20.0, half + 60.0, 0.8], [-40.0, half + 90.0, 2.0], [half + 90.0, half + 50.0, 1.6]]:
		_boat(bt[0], bt[1], bt[2], rng)
	_clouds(rng, -half)
	_mountains(rng, [
		[0.0, zq - 420.0, 900.0, 260.0, 150.0, 0.6],
		[-700.0, -200.0, 420.0, 600.0, 120.0, 1.0],
		[800.0, -300.0, 520.0, 500.0, 170.0, 1.0]])

## Edificio con la fachada mirando a +z (usa la tipología mediterránea girada 90°).
static func _med_building_z(x0: float, x1: float, z0: float, z1: float, floors: int, m: String, rng: RandomNumberGenerator) -> void:
	var save: Dictionary = _c
	# girar el sistema local -90°: la fachada «x0» del original pasa a mirar a +z
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var hw := (x1 - x0) * 0.5
	var hd := (z1 - z0) * 0.5
	_c = {"anchor": Courses.to_world(save, Vector3(cx, 0, cz)), "yaw": float(save.yaw) - 90.0}
	_med_building(-hd, hd, -hw, hw, floors, m, rng, 0.0, 1.0)
	_c = save

## Grúa portuaria con la pluma hacia el mar (+x).
static func _crane_z(x: float, z: float) -> void:
	var save: Dictionary = _c
	_c = {"anchor": Courses.to_world(save, Vector3(x, 0, z)), "yaw": float(save.yaw) + 180.0}
	_crane(0.0, 0.0)
	_c = save

## Faro blanco con franjas rojas, balcón y linterna.
static func _lighthouse(x: float, z: float, y0: float) -> void:
	var h := 24.0
	for i in 6:
		var y := y0 + i * h / 6.0
		var r := lerpf(2.6, 1.9, float(i) / 6.0)
		_kit.cyl(_w(x, y + h / 12.0, z), r, h / 6.0, "mat_red" if i % 2 == 1 else "stucco_w", false, Basis(), 16)
	_kit.cyl(_w(x, y0 + h + 0.2, z), 2.8, 0.4, "graphite", false, Basis(), 16)
	_kit.cyl(_w(x, y0 + h + 1.6, z), 1.5, 2.4, "lamp_glow", false, Basis(), 12)
	_kit.cyl(_w(x, y0 + h + 3.2, z), 1.9, 0.8, "mat_red", false, Basis(), 12)
	_kit.cyl(_w(x, y0 + h + 4.0, z), 0.9, 0.8, "graphite", false, Basis(), 8)
	_bx(x - 4.0, x + 4.0, y0 - 2.0, y0 + 3.0, z - 3.0, z + 5.0, "stucco_w", false)
	_bx(x - 4.3, x + 4.3, y0 + 3.0, y0 + 3.4, z - 3.3, z + 5.3, "terracotta", false)
