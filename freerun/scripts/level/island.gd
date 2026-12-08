class_name IslandBuilder
extends RefCounted
## La ciudad es una ISLA: mar alrededor por los cuatro lados (antes colinas y muros invisibles al
## oeste y al norte, y torres de fondo). Costa rocosa natural (rocas al pie del muelle por las que
## se sale nadando), una playa al oeste, el cabo del faro al noroeste (el faro se sube por una
## escalera de servicio y desde su galería se salta al mar) y las colinas del suroeste y del sur
## caen en acantilado al agua. La colisión invisible queda lejos, mar adentro.

const SEA := Rect2(-330.0, -650.0, 650.0, 950.0)       # x −330..320, z −650..300: mar navegable
const WEST_X := -170.0                                    # borde oeste de la tierra
const SOUTH_Z := 232.0                                    # pie de las colinas del sur
const BEACH_Z := Vector2(-352.0, -262.0)                  # tramo de la playa oeste (z)
const BEACH_W := 22.0                                     # ancho de la arena seca
const CAPE := Rect2(-206.0, -556.0, 42.0, 41.0)          # cabo del faro (x, z)
const LIGHTHOUSE := Vector3(-188.0, 0.0, -547.0)
const LH_GALLERY := 18.0                                  # altura de la galería del faro

var wb: WorldBuilder
var kit: WorldKit
var rng := RandomNumberGenerator.new()
var rocks := 0
var beach_rect := Rect2()

func build(world: WorldBuilder) -> void:
	wb = world
	kit = wb.kit
	rng.seed = 2601
	var nz: float = DistrictBuilder.WORLD_NORTH
	# Tierra firme (para el color del agua y las rocas): la isla entera y sus colinas
	wb.land_rects.append([WEST_X, nz, 100.5, 214.0])
	wb.massif(-170, 50, -46, SOUTH_Z, 8.0, true, "rock_d")
	wb.massif(-46, 214, 145, SOUTH_Z, 34.0, true, "rock_d")
	_west_beach()
	_cape()
	_quay_edge(Vector2(WEST_X, nz), Vector2(WEST_X, 50.0), Vector2(-1, 0))
	_quay_edge(Vector2(WEST_X, nz), Vector2(100.5, nz), Vector2(0, -1))
	_cliff_rocks(Vector2(WEST_X, 50.0), Vector2(WEST_X, SOUTH_Z), Vector2(-1, 0), 8.0)
	_cliff_rocks(Vector2(WEST_X, SOUTH_Z), Vector2(145.0, SOUTH_Z), Vector2(0, 1), 34.0)
	_sea()
	_limits()
	wb.info["island_rocks"] = rocks
	wb.info["island_sea"] = SEA
	wb.info["lighthouse"] = LIGHTHOUSE
	wb.info["west_beach"] = beach_rect

# ------------------------------------------------------------------ costa

## Borde de muelle natural: pared de roca hasta el fondo y, delante, rocas irregulares a ras de
## agua (unas asoman y se puede subir a ellas desde el mar, otras quedan sumergidas).
func _quay_edge(a: Vector2, b: Vector2, n: Vector2) -> void:
	var along := (b - a).normalized()
	var len := a.distance_to(b)
	# pared (evita ver por debajo del suelo desde el mar)
	var p0 := a + n * 1.5
	var p1 := b
	kit.block(Vector3(minf(p0.x, p1.x), WorldBuilder.SEABED_Y, minf(p0.y, p1.y)),
		Vector3(maxf(p0.x, p1.x), -0.03, maxf(p0.y, p1.y)), "rock_d")
	var t := 2.0
	while t < len - 1.0:
		var q := a + along * t
		t += rng.randf_range(3.2, 5.0)
		if _skip(q):
			continue
		var out := rng.randf_range(0.6, 3.0)
		var c := q + n * out
		var big := rng.randf() < 0.08
		var sz := Vector3(rng.randf_range(3.0, 6.0), 0.0, rng.randf_range(3.0, 6.0))
		var top := WorldBuilder.SEA_Y + (rng.randf_range(1.2, 2.6) if big else rng.randf_range(-0.4, 1.0))
		if big:
			sz *= 1.4
		sz.y = top - WorldBuilder.SEABED_Y
		kit.rock(Vector3(c.x, top - sz.y * 0.5, c.y), sz, "rock_d", rng.randf() * 90.0, true, 0.22)
		rocks += 1

## Rocas al pie de un acantilado (colinas que caen al mar)
func _cliff_rocks(a: Vector2, b: Vector2, n: Vector2, h: float) -> void:
	var along := (b - a).normalized()
	var len := a.distance_to(b)
	var t := 3.0
	while t < len - 2.0:
		var q := a + along * t
		t += rng.randf_range(4.0, 7.0)
		if rng.randf() < 0.25:
			continue
		var c := q + n * rng.randf_range(0.5, 3.5)
		var top := WorldBuilder.SEA_Y + rng.randf_range(0.0, minf(h * 0.4, 4.0))
		var sz := Vector3(rng.randf_range(3.0, 7.0), top - WorldBuilder.SEABED_Y, rng.randf_range(3.0, 7.0))
		kit.rock(Vector3(c.x, top - sz.y * 0.5, c.y), sz, "rock_d", rng.randf() * 90.0, true, 0.24)
		rocks += 1

func _skip(q: Vector2) -> bool:
	if q.x < WEST_X + 1.0 and q.y > BEACH_Z.x - 2.0 and q.y < BEACH_Z.y + 2.0:
		return true                                                   # playa
	if q.y < DistrictBuilder.WORLD_NORTH + 1.0 and q.x < CAPE.end.x + 2.0:
		return true                                                   # cabo del faro
	if q.x < WEST_X + 1.0 and q.y < CAPE.end.y + 2.0:
		return true
	return false

## Playa oeste: arena seca junto al barrio de Origins que baja suave al agua (se sale andando),
## con palmeras, sombrillas y tumbonas.
func _west_beach() -> void:
	var z0 := BEACH_Z.x
	var z1 := BEACH_Z.y
	var x1 := WEST_X
	var x0 := WEST_X - BEACH_W
	beach_rect = Rect2(x0, z0, BEACH_W, z1 - z0)
	kit.block(Vector3(x0, WorldBuilder.SEABED_Y, z0), Vector3(x1, 0.0, z1), "sand")
	wb.land_rects.append([x0, z0, x1, z1])
	# orilla: rampa de arena bajo el agua hasta 3,5 m de fondo
	kit.ramp(Vector3(x0, 0.0, (z0 + z1) * 0.5), Vector3(x0 - 16.0, -3.5, (z0 + z1) * 0.5), z1 - z0, "sand", 0.8)
	# dos espigones de roca a los lados de la playa (cierran la cala)
	for zz in [z0 - 2.0, z1 + 2.0]:
		for i in 5:
			var top := WorldBuilder.SEA_Y + rng.randf_range(0.6, 1.8)
			var sz := Vector3(rng.randf_range(4.0, 6.0), top - WorldBuilder.SEABED_Y, rng.randf_range(3.5, 5.0))
			kit.rock(Vector3(x1 - 2.0 - i * 4.6, top - sz.y * 0.5, zz + rng.randf_range(-1.0, 1.0)), sz, "rock_d", rng.randf() * 60.0, true, 0.22)
			rocks += 1
	# palmeras, sombrillas y tumbonas
	var z := z0 + 6.0
	var i := 0
	while z < z1 - 4.0:
		wb.tree(Vector3(x1 - 2.5, 0.0, z), "palm", rng.randf_range(0.95, 1.25))
		if i % 2 == 0:
			var c := Vector3(x0 + 8.0 + rng.randf_range(-1.5, 1.5), 0.0, z + 4.0)
			kit.cyl(c + Vector3(0, 1.2, 0), 0.05, 2.4, "steel", false, Basis(), 6)
			kit.cyl(c + Vector3(0, 2.35, 0), 1.4, 0.12, ["mat_red", "mat_blue", "facade_lemon", "facade_coral"][i / 2 % 4], false, Basis(), 12)
			for sd in [-1.0, 1.0]:
				kit.box(c + Vector3(sd * 1.0, 0.22, 1.6), Vector3(0.7, 0.12, 1.9), "wood", 0.0, false)
		z += 9.0
		i += 1
	# paseo de madera desde la calle hasta la arena
	kit.box(Vector3(x1 - 1.2, 0.03, (z0 + z1) * 0.5), Vector3(2.4, 0.06, z1 - z0 - 4.0), "wood", 0.0, false)

## Cabo del faro (noroeste): roca a ras de calle unida a la esquina de la isla; el faro blanco
## con franjas rojas, su caseta de servicio con escalera de zigzag y una galería a 18 m que
## asoma al mar (salto al agua).
func _cape() -> void:
	var r := CAPE
	# plataforma de roca a la altura de la calle (se llega andando desde la esquina)
	kit.rock(Vector3(r.get_center().x, (0.0 + WorldBuilder.SEABED_Y) * 0.5, r.get_center().y),
		Vector3(r.size.x, 0.0 - WorldBuilder.SEABED_Y, r.size.y), "rock_d", 0.0, true, 0.06, true)
	wb.land_rects.append([r.position.x, r.position.y, r.end.x, r.end.y])
	kit.block(Vector3(r.position.x + 3.0, -0.2, r.position.y + 3.0), Vector3(r.end.x - 3.0, 0.02, r.end.y - 3.0), "concrete", true)
	# rocas sueltas alrededor del cabo
	for k in 16:
		var a := TAU * k / 16.0 + rng.randf_range(-0.1, 0.1)
		var c := r.get_center() + Vector2(cos(a) * r.size.x * 0.55, sin(a) * r.size.y * 0.55)
		if c.x > WEST_X - 1.0 and c.y > DistrictBuilder.WORLD_NORTH - 1.0:
			continue
		if sin(a) < -0.45:
			continue                       # al norte no: es donde cae el salto del faro
		var top := WorldBuilder.SEA_Y + rng.randf_range(0.0, 1.4)
		var sz := Vector3(rng.randf_range(4.0, 7.0), top - WorldBuilder.SEABED_Y, rng.randf_range(4.0, 7.0))
		kit.rock(Vector3(c.x, top - sz.y * 0.5, c.y), sz, "rock_d", rng.randf() * 90.0, true, 0.24)
		rocks += 1
	var c3 := LIGHTHOUSE
	# faro: base, fuste con franjas, galería, linterna y cúpula
	kit.cyl(c3 + Vector3(0, 1.5, 0), 3.4, 3.0, "stucco_w", true, Basis(), 16)
	var h := LH_GALLERY - 3.0
	kit.cyl(c3 + Vector3(0, 3.0 + h * 0.5, 0), 2.4, h, "stucco_w", true, Basis(), 16)
	for band in [6.5, 11.5]:
		kit.cyl(c3 + Vector3(0, band + 1.0, 0), 2.45, 2.0, "mat_red", false, Basis(), 16)
	kit.cyl(c3 + Vector3(0, LH_GALLERY - 0.15, 0), 3.6, 0.3, "concrete", true, Basis(), 16)      # galería (se pisa)
	for k in 12:
		var a := TAU * k / 12.0
		kit.box(c3 + Vector3(cos(a) * 3.45, LH_GALLERY + 0.5, sin(a) * 3.45), Vector3(0.06, 1.0, 0.06), "steel", 0.0, false)
	kit.cyl(c3 + Vector3(0, LH_GALLERY + 1.05, 0), 3.5, 0.06, "steel", false, Basis(), 16)       # pasamanos
	kit.cyl(c3 + Vector3(0, LH_GALLERY + 1.4, 0), 1.6, 2.8, "glass", true, Basis(), 12)
	kit.cyl(c3 + Vector3(0, LH_GALLERY + 1.4, 0), 0.7, 1.6, "neon_amber", false, Basis(), 10)    # la luz
	kit.cyl(c3 + Vector3(0, LH_GALLERY + 3.2, 0), 1.9, 0.8, "mat_red", true, Basis(), 12)
	kit.cyl(c3 + Vector3(0, LH_GALLERY + 4.0, 0), 0.9, 0.8, "mat_red", false, Basis(), 10)
	# cajones de mantenimiento junto a la linterna: se sube a la cúpula (el punto más alto de la isla)
	kit.box(c3 + Vector3(2.6, LH_GALLERY + 0.6, 0.0), Vector3(0.8, 1.2, 1.0), "steel")
	kit.box(c3 + Vector3(2.6, LH_GALLERY + 1.2, 1.0), Vector3(0.8, 2.4, 1.0), "steel")
	# caseta de servicio al sur del faro con escalera de emergencia hasta la galería
	var hx0 := c3.x - 2.2
	var hx1 := c3.x + 2.2
	var hz0 := c3.z + 2.0
	var hz1 := c3.z + 8.0
	wb.building(hx0, hz0, hx1, hz1, LH_GALLERY, "stucco_w", {"parapet": false, "props": false})
	wb.fire_escape_x(hx1, hz0, hz1 + 4.0, LH_GALLERY, 1.0)
	# del tejado de la caseta a la galería (pasarela corta)
	kit.box(Vector3(c3.x, LH_GALLERY - 0.1, c3.z + 2.4), Vector3(2.0, 0.2, 2.2), "steel")
	# borde de salto hacia el mar (norte)
	wb.launch("Faro 18 m", c3 + Vector3(0, LH_GALLERY, -3.4))
	# farolas en el cabo
	for q in [Vector3(r.end.x - 6.0, 0, r.end.y - 6.0), Vector3(r.position.x + 6.0, 0, r.end.y - 6.0)]:
		wb.street_lamp(q)

# ------------------------------------------------------------------ mar

## Mar alrededor de la isla: fondo, volúmenes de agua para nadar y superficie con el color
## según la distancia a la costa (las zonas del este ya las pone WorldBuilder._sea).
func _sea() -> void:
	var nz: float = DistrictBuilder.WORLD_NORTH
	var rects := [
		Rect2(SEA.position.x, SEA.position.y, WEST_X - SEA.position.x, SEA.size.y),        # oeste
		Rect2(WEST_X, SEA.position.y, 100.5 - WEST_X, nz - SEA.position.y),                # norte (centro)
		Rect2(100.5, SEA.position.y, SEA.end.x - 100.5, nz - 5.0 - SEA.position.y),         # norte (este)
		Rect2(WEST_X, SOUTH_Z, 100.5 - WEST_X, SEA.end.y - SOUTH_Z),                       # sur
		Rect2(100.5, 270.0, SEA.end.x - 100.5, SEA.end.y - 270.0),                          # sur (este)
	]
	# pie del acantilado sur al este (el fondo y la superficie ya los pone WorldBuilder._sea)
	wb.water(Vector3(100.5, WorldBuilder.SEABED_Y, SOUTH_Z), Vector3(140.0, WorldBuilder.SEA_Y, 270.0))
	for r: Rect2 in rects:
		kit.block(Vector3(r.position.x, WorldBuilder.SEABED_Y - 1.0, r.position.y), Vector3(r.end.x, WorldBuilder.SEABED_Y, r.end.y), "seabed")
		wb.water(Vector3(r.position.x, WorldBuilder.SEABED_Y, r.position.y), Vector3(r.end.x, WorldBuilder.SEA_Y, r.end.y))
		wb._sea_surface(r, 6.0)

## Colisión invisible lejos, mar adentro (no se pierde nadando)
func _limits() -> void:
	var c := SEA.get_center()
	kit.collider(Vector3(SEA.position.x, 5, c.y), Vector3(1, 30, SEA.size.y))
	kit.collider(Vector3(SEA.end.x, 5, c.y), Vector3(1, 30, SEA.size.y))
	kit.collider(Vector3(c.x, 5, SEA.position.y), Vector3(SEA.size.x, 30, 1))
	kit.collider(Vector3(c.x, 5, SEA.end.y), Vector3(SEA.size.x, 30, 1))
