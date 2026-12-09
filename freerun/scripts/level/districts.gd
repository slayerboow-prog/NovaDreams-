class_name DistrictBuilder
extends RefCounted
## DISTRITOS DEL MUNDO PRINCIPAL. El mundo de PROFECT FREERUNN, «la capital mundial del
## freerunning», se reparte en seis distritos con identidad propia:
##
##   ORIGINS        x −170..−85, z −425..−190   hormigón brutalista, muros, la Torre, pilares
##   NEON DISTRICT  x −85..5,    z −425..−190   ciudad vertical nocturna, rótulos, viaducto
##   SKYLINE        x 5..100,    z −425..−190   rascacielos, núcleo de escaleras a 48 m, puentes
##   URBAN CITY     el centro, el residencial, el industrial y las azoteas (WorldBuilder)
##   MEDITERRANEAN  paseo, playa de la boya, puerto, calas y acantilados de 3 a 30 m
##   ACADEMY        x −170..−112, z −160..−82   gran pabellón de entrenamiento profesional
##
## Todo se construye con el kit fusionado de WorldBuilder (una malla por trozo y material y
## colisiones simples), así que cuenta para la comprobación de que el mapa entero se recorre
## haciendo parkour (ParkourGraph). La decoración (rótulos, montantes, cables, farolas) no tiene
## colisión; todo lo que tiene colisión está medido para los movimientos del atleta:
##   · muros de 0,46 (step) · 0,9 (pasavallas) · 1,1 (kong) · 1,3–2,4 (subir) · 3,4 (pared)
##   · huecos de 1,5–3 m entre tejados a la misma altura · escalones de ≤ 2 m entre tejados
##
## La atmósfera (cielo, sol, niebla) y el sonido ambiente de cada distrito los cambia
## ZoneAtmosphere según la posición del jugador.

const NORTH_Z := -425.0           # borde norte de los distritos Origins · Neon · Skyline
const WORLD_NORTH := -515.0       # borde norte del mundo (franja de la Academia y punto de encuentro)
const AVENUE_Z0 := -190.0         # Avenida Norte (z −190..−165): une el industrial con los distritos
const AVENUE_Z1 := -165.0

## Distritos (para la atmósfera, el aviso al entrar y el menú de viaje). Rectángulo [x0, z0, x1, z1].
const DISTRICTS := [
	{"id": "origins", "name": "ORIGINS", "rect": [-170.0, -425.0, -85.0, -190.0], "color": Color(0.9, 0.82, 0.66)},
	{"id": "neon", "name": "NEON DISTRICT", "rect": [-85.0, -425.0, 5.0, -190.0], "color": Color(1.0, 0.3, 0.75)},
	{"id": "skyline", "name": "SKYLINE", "rect": [5.0, -425.0, 100.0, -190.0], "color": Color(1.0, 0.75, 0.4)},
	{"id": "academy", "name": "FREERUNNING ACADEMY", "rect": [-140.0, -506.0, -82.0, -430.0], "color": Color(0.62, 0.42, 1.0)},
	{"id": "coast", "name": "MEDITERRANEAN COAST", "rect": [45.0, -22.0, 330.0, 232.0], "color": Color(0.4, 0.85, 1.0)},
	{"id": "urban", "name": "URBAN CITY", "rect": [-170.0, -190.0, 330.0, 232.0], "color": Color(0.85, 0.9, 1.0)},
]

static func district_at(world_p: Vector3) -> Dictionary:
	var p := WorldLayout.design(world_p)      # los rectángulos están en coordenadas de diseño
	for d in DISTRICTS:
		var r: Array = d.rect
		if p.x >= r[0] and p.x <= r[2] and p.z >= r[1] and p.z <= r[3]:
			return d
	return DISTRICTS[DISTRICTS.size() - 1]

var wb: WorldBuilder
var kit: WorldKit
var rng := RandomNumberGenerator.new()
var labels: Array = []            # [texto, posición, tamaño, color, giro]
var trampolines := 0
var foot: Array = []              # huellas de edificios (para no poner mobiliario dentro)

func _in_foot(q: Vector3, m: float) -> bool:
	for f in foot:
		if q.x > f[0] - m and q.x < f[2] + m and q.z > f[1] - m and q.z < f[3] + m:
			return true
	return false
var signs := 0

func build(world: WorldBuilder) -> void:
	wb = world
	kit = world.kit
	rng.seed = 4242
	_ground()
	_avenue()
	_origins()
	_neon()
	_skyline()
	_academy()
	_meeting_point(Vector3(-30.0, 0, -470.0))
	_labels()
	wb.info["district_signs"] = signs
	wb.info["trampolines"] = trampolines

# ------------------------------------------------------------------ utilidades

## Suelo por baldosas de 48 m (cada una en su trozo: se oculta por distancia con él).
func ground(x0: float, z0: float, x1: float, z1: float, mat: String, top := 0.0) -> void:
	var x := x0
	while x < x1 - 0.01:
		var xe := minf(x + WorldKit.CHUNK, x1)
		var z := z0
		while z < z1 - 0.01:
			var ze := minf(z + WorldKit.CHUNK, z1)
			kit.block(Vector3(x, top - 3.0, z), Vector3(xe, top, ze), mat)
			z = ze
		x = xe

## Lámina de suelo decorativa a ras (losas, pasos de cebra, juntas) sin colisión propia.
func paint(x0: float, z0: float, x1: float, z1: float, mat: String) -> void:
	kit.block(Vector3(x0, 0.0, z0), Vector3(x1, 0.02, z1), mat, false)

## Escalera de emergencia en zigzag sobre una fachada este/oeste desde la altura y0 (como
## WorldBuilder.fire_escape_x, pero puede arrancar de una plataforma). floor_h: altura por tramo.
func escape(x: float, z0: float, z1: float, y0: float, top: float, side: float, floor_h := 3.0, mat := "metal") -> Array:
	var w := 1.5
	var run := (z1 - z0) - 2.8
	var y := y0
	var up := true
	var lx := x + side * (w + 0.05)
	var landings := []
	kit.box(Vector3(lx, y0 - 0.06, z0 + 0.7), Vector3(2.0 * w, 0.12, 1.4), mat)
	while y < top - 0.1:
		var rise := minf(floor_h, top - y)
		var xo := x + side * (w * 0.5 + 0.05 + (0.0 if up else w))
		kit.stairs(Vector3(xo, y, z0 + 1.4 if up else z1 - 1.4), Vector3(0, 0, 1 if up else -1), run, rise, w, mat)
		y += rise
		var lz := z1 - 0.7 if up else z0 + 0.7
		kit.box(Vector3(lx, y - 0.06, lz), Vector3(2.0 * w, 0.12, 1.4), mat)
		landings.append(Vector3(lx, y, lz))
		up = not up
	var ox := x + side * (2.0 * w + 0.08)
	for zz in [z0, z1]:
		kit.box(Vector3(ox, (y0 + top) * 0.5 + 0.5, zz), Vector3(0.08, top - y0 + 1.0, 0.08), mat, 0.0, true)
	return landings

## Pasamanos inclinado (con colisión: barandilla para vaults y precisiones) entre dos puntos del suelo de una escalera, a 0,95 m.
func handrail(a: Vector3, b: Vector3, mat := "steel") -> void:
	kit.pipe(a + Vector3.UP * 0.95, b + Vector3.UP * 0.95, 0.03, mat, true)
	var n := maxi(int(a.distance_to(b) / 2.0), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		kit.box(p + Vector3(0, 0.47, 0), Vector3(0.04, 0.95, 0.04), mat, 0.0, true)

## Farola (sin colisión arriba; el poste sí, fino): brazo y luminaria.
func lamp(p: Vector3, yaw := 0.0, mat := "steel", light := "neon_amber") -> void:
	kit.cyl(p + Vector3(0, 2.6, 0), 0.07, 5.2, mat, true, Basis(), 6)
	var d := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.7, 0, 0)
	kit.box(p + Vector3(0, 5.2, 0) + d * 0.5, Vector3(0.06, 0.06, 0.06) + Vector3(absf(d.x), 0, absf(d.z)), mat, 0.0, false)
	kit.box(p + Vector3(0, 5.1, 0) + d, Vector3(0.36, 0.08, 0.36), light, 0.0, false)

## Rótulo vertical de neón perpendicular a una fachada: `p` es el punto de la fachada, `out` la
## normal hacia la calle. Con colisión: se puede trepar, correr por la pared o agarrarse.
func vsign(p: Vector3, out: Vector3, h: float, mat: String) -> void:
	var yaw := rad_to_deg(atan2(out.x, out.z))
	kit.box(p + out * 0.75, Vector3(0.22, h, 1.2), mat, yaw, true)
	kit.box(p + out * 0.75 + Vector3(0, h * 0.5 + 0.05, 0), Vector3(0.3, 0.1, 1.3), "steel", yaw, true)
	kit.box(p + out * 0.08 + Vector3(0, h * 0.3, 0), Vector3(0.1, 0.1, 0.16), "steel", yaw, false)
	signs += 1

## Rótulo plano sobre una fachada (escaparate, cartel de azotea).
func fsign(p: Vector3, out: Vector3, w: float, h: float, mat: String) -> void:
	var yaw := rad_to_deg(atan2(out.x, out.z)) + 90.0
	kit.box(p + out * 0.12, Vector3(w, h, 0.12), mat, yaw, true)
	signs += 1

func label(text: String, p: Vector3, size: int, color: Color, yaw := 0.0) -> void:
	labels.append([text, p, size, color, yaw])

## Coche aparcado: carrocería maciza (obstáculo de 1,4 m para vaults y kongs) y cabina de cristal.
func car(p: Vector3, yaw: float, mat: String) -> void:
	kit.box(p + Vector3(0, 0.45, 0), Vector3(1.8, 0.7, 4.2), mat, yaw)
	kit.box(p + Vector3(0, 1.08, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, -0.2), Vector3(1.6, 0.56, 2.2), "glass", yaw, true)
	for s in [-1.0, 1.0]:
		for f in [-1.3, 1.3]:
			var o := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(s * 0.85, 0, f)
			kit.cyl(p + o + Vector3(0, 0.32, 0), 0.32, 0.22, "rubber", false, Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(yaw)), 8)

# ------------------------------------------------------------------ suelo y avenida

func _ground() -> void:
	ground(-170, NORTH_Z, -85, AVENUE_Z0, "brutal")
	ground(-85, NORTH_Z, 5, AVENUE_Z0, "wet_asphalt")
	ground(5, NORTH_Z, 100.5, AVENUE_Z0, "plaza")
	ground(-170, AVENUE_Z0, 100.5, AVENUE_Z1, "asphalt")
	# Franja norte (Academia y punto de encuentro), al otro lado de Origins y Neon
	ground(-170, WORLD_NORTH, 100.5, NORTH_Z, "plaza")

## AVENIDA NORTE (z −190..−165): bulevar de 25 m entre la ciudad y los distritos del norte, con
## mediana arbolada, aceras, farolas y pasos de cebra. Los arcos de entrada anuncian cada distrito.
func _avenue() -> void:
	paint(-170, -190, 100, -186.5, "sidewalk")
	paint(-170, -168.5, 100, -165, "sidewalk")
	# Mediana con jardineras bajas (0,46 m: se pasan con un step) y árboles
	var x := -160.0
	while x < 95.0:
		var ts := rng.randf_range(0.9, 1.2)
		kit.block(Vector3(x, 0, -178.4), Vector3(x + 9.0, 0.46, -176.6), "concrete")
		kit.block(Vector3(x + 0.3, 0.46, -178.1), Vector3(x + 8.7, 0.5, -176.9), "grass", false)
		wb.tree(Vector3(x + 4.5, 0.46, -177.5), "pine" if int(x) % 2 == 0 else "palm", ts)
		x += 14.0
	for xx in range(-165, 100, 18):
		lamp(Vector3(xx, 0, -187.5), 90.0)
		lamp(Vector3(xx + 9, 0, -167.5), -90.0)
	# Pasos de cebra
	for cx in [-127.0, -40.0, 52.0]:
		for i in 8:
			paint(cx - 4.0 + i * 1.0, -186.5, cx - 3.5 + i * 1.0, -168.5, "stucco_w")
	# Coches aparcados en los laterales (obstáculos)
	for i in 10:
		var px: float = -150.0 + i * 24.0 + rng.randf_range(-2, 2)
		car(Vector3(px, 0, -184.4), 90.0, ["cont_r", "cont_b", "cont_w", "metal", "cont_g"][i % 5])
	# Pórticos de entrada a cada distrito (vigas altas sin colisión, rótulo con el nombre)
	for g in [[-127.5, "ORIGINS", "brutal_d", "neon_amber"], [-40.0, "NEON DISTRICT", "steel", "neon_pink"], [52.0, "SKYLINE", "steel", "neon_cyan"]]:
		var gx: float = g[0]
		for s in [-1.0, 1.0]:
			kit.box(Vector3(gx + s * 7.5, 4.0, -192.0), Vector3(0.9, 8.0, 0.9), g[2])
		kit.box(Vector3(gx, 8.4, -192.0), Vector3(16.0, 0.9, 0.9), g[2], 0.0, false)
		kit.box(Vector3(gx, 7.65, -191.5), Vector3(12.0, 0.08, 0.1), g[3], 0.0, false)
		label(g[1], Vector3(gx, 8.4, -191.5), 220, Color(1, 1, 1), 0.0)

# ------------------------------------------------------------------ ORIGINS

## ORIGINS: la esencia del parkour clásico. Hormigón encofrado, muros de todas las alturas, una
## torre escultórica para trepar, pilares de precisión, una gran escalinata con barandillas hasta
## una plataforma sobre pilotes con bloques de viviendas brutalistas, un anfiteatro y un parque
## de barandillas.
func _origins() -> void:
	# Eje peatonal de losas (x −133..−122) de sur a norte
	paint(-133, -415, -122, -190, "brutal_w")
	_origins_walls()
	_origins_tower(Vector3(-152, 0, -300))
	_origins_deck()
	_origins_pillars()
	_origins_amphitheatre(Vector3(-108, 0, -335))
	_origins_rail_park()
	_origins_north_slab()
	# Mobiliario y vegetación del eje
	for z in range(-200, -410, -16):
		wb.bench(Vector3(-134.5, 0.02, z), 90.0)
		lamp(Vector3(-121.0, 0, z - 8.0), 180.0, "brutal_d", "neon_amber")
		wb.tree(Vector3(-136.5, 0, z - 8.0), "pine", rng.randf_range(0.9, 1.25))
	label("ORIGINS", Vector3(-127.5, 0.05, -205.0), 420, Color(0.95, 0.9, 0.8), 0.0)

## «El Muro»: campo de muros de hormigón de alturas medidas (step, pasavallas, kong, subidas,
## pared de 3,4 m para wall run y tic-tac) con huecos de precisión entre ellos.
func _origins_walls() -> void:
	var x0 := -166.0
	var z0 := -200.0
	paint(x0 - 1, z0 - 44, -136, z0 + 2, "concrete_d")
	# Fila 1: muros finos paralelos a distintas alturas (precisiones entre lomos, 2,4 m)
	var hs := [0.46, 0.9, 1.1, 1.3, 1.6, 1.3, 0.9]
	for i in hs.size():
		var zz := z0 - 3.0 - i * 2.4
		kit.block(Vector3(x0, 0, zz - 0.3), Vector3(x0 + 8.0, hs[i], zz), "brutal")
	# Fila 2: bloques macizos (cajas de kong 1,1 m de 1,2 y 1,6 de fondo, doble kong de 2 m)
	kit.block(Vector3(x0 + 11, 0, z0 - 6), Vector3(x0 + 14, 1.1, z0 - 4.8), "brutal_w")
	kit.block(Vector3(x0 + 11, 0, z0 - 11), Vector3(x0 + 14, 1.0, z0 - 9.4), "brutal_w")
	kit.block(Vector3(x0 + 11, 0, z0 - 17), Vector3(x0 + 14, 1.0, z0 - 15), "brutal_w")
	# Fila 3: escalones de subida (1,3 · 1,9 · 2,4 · 3,0 m) pegados como en un muro de entrenamiento
	var steps := [1.3, 1.9, 2.4, 3.0]
	for i in steps.size():
		kit.block(Vector3(x0 + 18, 0, z0 - 4 - i * 2.0), Vector3(x0 + 22, steps[i], z0 - 2 - i * 2.0), "brutal" if i % 2 == 0 else "brutal_d")
	# Pared de 3,4 m (wall run, tic-tac, subida a la pared) con una caja delante
	kit.block(Vector3(x0 + 26, 0, z0 - 24), Vector3(x0 + 26.6, 3.4, z0 - 6), "brutal_d")
	kit.block(Vector3(x0 + 24.6, 0, z0 - 14), Vector3(x0 + 25.8, 1.0, z0 - 12.8), "brutal_w")
	# «L» de muros de 1,5 m para recorridos de lomo (cat balance) y saltos de brazo
	kit.block(Vector3(x0, 0, z0 - 26), Vector3(x0 + 16, 1.5, z0 - 25.6), "brutal")
	kit.block(Vector3(x0 + 15.6, 0, z0 - 40), Vector3(x0 + 16, 1.5, z0 - 25.6), "brutal")
	# Hueco de precisión entre dos plataformas de 2 m (salto de 2,6 m) con rampa de subida
	kit.block(Vector3(x0 + 2, 0, z0 - 38), Vector3(x0 + 7, 2.0, z0 - 32), "brutal_w")
	kit.block(Vector3(x0 + 9.6, 0, z0 - 38), Vector3(x0 + 13.6, 2.0, z0 - 32), "brutal_w")
	kit.stairs(Vector3(x0 + 4.5, 0, z0 - 28.0), Vector3(0, 0, -1), 4.0, 2.0, 2.0, "brutal_d")
	label("LE MUR", Vector3(x0 + 13.0, 3.6, z0 - 6.0), 120, Color(0.95, 0.9, 0.8), -90.0)

## «La Torre»: escultura de hormigón de 13 m hecha de bloques en voladizo, cada uno 2,2 m más
## alto que el anterior y desplazado para que se pueda trepar (subir a un borde) hasta arriba.
## Huecos y aberturas visuales en las caras.
func _origins_tower(c: Vector3) -> void:
	paint(c.x - 14, c.z - 14, c.x + 14, c.z + 14, "brutal_w")
	var offs := [Vector2(-2.0, -1.2), Vector2(0.6, -2.2), Vector2(2.0, 0.4), Vector2(0.2, 2.2), Vector2(-2.2, 0.8), Vector2(0.0, -0.4)]
	var y := 0.0
	for i in offs.size():
		var o: Vector2 = offs[i]
		var h := 2.2
		var sz := Vector3(4.2 - i * 0.2, h, 4.2 - i * 0.2)
		kit.box(Vector3(c.x + o.x, y + h * 0.5, c.z + o.y), sz, "brutal" if i % 2 == 0 else "brutal_d")
		# Hueco visual en la cara (ventana de la escultura)
		kit.box(Vector3(c.x + o.x + sz.x * 0.5 + 0.01, y + h * 0.5, c.z + o.y), Vector3(0.04, 0.8, 1.2), "rubber", 0.0, false)
		y += h
	# Columna maciza central (soporte visual que llega al suelo)
	kit.box(Vector3(c.x, y * 0.5 - 1.0, c.z), Vector3(1.6, y - 2.0, 1.6), "brutal_d", 0.0, false)
	# Bloques de arranque: 1,1 · 2,0 m alrededor de la base
	kit.block(Vector3(c.x - 6.5, 0, c.z - 1.0), Vector3(c.x - 5.0, 1.1, c.z + 1.0), "brutal_w")
	kit.block(Vector3(c.x + 4.5, 0, c.z + 3.5), Vector3(c.x + 6.5, 2.0, c.z + 5.0), "brutal_w")
	# Bancos-muro en anillo
	for k in 6:
		var a := TAU * k / 6.0
		var p := c + Vector3(cos(a), 0, sin(a)) * 11.0
		kit.box(p + Vector3(0, 0.25, 0), Vector3(3.2, 0.5, 0.6), "brutal_w", -rad_to_deg(a) + 90.0)
	label("LA TORRE", Vector3(c.x, 14.5, c.z), 110, Color(0.95, 0.9, 0.8), 0.0)

## Plataforma sobre pilotes a 6 m (x −125..−88, z −242..−282) a la que sube una gran escalinata
## con barandillas; encima, dos bloques de viviendas brutalistas unidos por un puente y con
## escaleras de emergencia. Bajo la plataforma, una galería de columnas.
func _origins_deck() -> void:
	var x0 := -125.0
	var x1 := -88.0
	var z0 := -282.0
	var z1 := -242.0
	var dy := 6.0
	kit.block(Vector3(x0, dy - 0.6, z0), Vector3(x1, dy, z1), "brutal")
	paint(x0, z0, x1, z1, "concrete_d")
	var cx := x0 + 3.0
	while cx < x1 - 1.0:
		var cz := z0 + 3.0
		while cz < z1 - 1.0:
			kit.box(Vector3(cx, (dy - 0.6) * 0.5, cz), Vector3(0.8, dy - 0.6, 0.8), "brutal_d")
			cz += 6.0
		cx += 6.2
	# Gran escalinata (14 m de ancho) del eje a la plataforma, con barandillas
	var sx := -110.0
	kit.stairs(Vector3(sx, 0, -230.0), Vector3(0, 0, -1), 12.0, dy, 14.0, "brutal_w")
	kit.block(Vector3(sx - 7.0, dy - 0.6, -242.0), Vector3(sx + 7.0, dy, -241.9), "brutal", false)
	for rx in [-7.0, -2.3, 2.3, 7.0]:
		handrail(Vector3(sx + rx, 0, -230.0), Vector3(sx + rx, dy, -242.0))
	# Pretiles y barandillas del borde de la plataforma (huecos para saltar abajo)
	for seg in [[x0, z1, x0 + 8.0, z1], [x0 + 22.0, z1, x1, z1], [x0, z0, x1, z0]]:
		wb.railing(Vector3(seg[0], dy, seg[1]), Vector3(seg[2], dy, seg[3]), "steel")
	# Bloques de viviendas sobre la plataforma (fachada encofrada con franjas de ventanas)
	_slab(-122.0, -276.0, -110.0, -250.0, dy, 18.0)
	_slab(-102.0, -276.0, -91.0, -250.0, dy, 15.0)
	escape(-122.0, -275.0, -262.0, dy, 18.0, -1.0)
	escape(-91.0, -275.0, -262.0, dy, 15.0, 1.0)
	wb.bridge(Vector3(-110.0, 18.0, -263.0), Vector3(-102.0, 15.0, -263.0), 1.4, "steel")
	# Jardín secreto en la azotea alta: muros bajos y una pérgola
	kit.block(Vector3(-120.0, 18.0, -258.0), Vector3(-116.0, 18.46, -254.0), "brutal_w")
	wb.planter(Vector3(-114.0, 18.0, -270.0), Vector3(2.0, 0.6, 2.0))
	label("LES BARRES", Vector3(-106.0, dy + 0.6, -244.0), 90, Color(0.95, 0.9, 0.8), 0.0)

## Bloque brutalista: volumen encofrado, forjados que vuelan 0,35 m por planta, franjas de
## ventanas oscuras y aletas verticales (todo lo añadido es visual).
func _slab(x0: float, z0: float, x1: float, z1: float, base: float, top: float) -> void:
	wb.building(x0, z0, x1, z1, top, "brutal", {"base": base, "roof": "brutal_d", "parapet_mat": "brutal_d"})
	var y := base + 3.0
	while y < top - 0.5:
		for s in [-1.0, 1.0]:
			var zf := z1 + 0.2 if s > 0 else z0 - 0.2
			kit.box(Vector3((x0 + x1) * 0.5, y, zf), Vector3(x1 - x0 + 0.6, 0.22, 0.45), "brutal_d", 0.0, true)
			kit.box(Vector3((x0 + x1) * 0.5, y + 1.3, zf + s * -0.17), Vector3(x1 - x0 - 1.0, 1.4, 0.06), "glass", 0.0, true)
		y += 3.0
	var fx := x0 + 1.5
	while fx < x1 - 1.0:
		for zf in [z0 - 0.35, z1 + 0.35]:
			kit.box(Vector3(fx, (base + top) * 0.5, zf), Vector3(0.25, top - base, 0.5), "brutal", 0.0, true)
		fx += 3.0

## Pilares de precisión (0,7 × 0,7 m) en retícula, de 0,8 a 2,2 m, a 2,2–2,6 m entre centros.
func _origins_pillars() -> void:
	var hs := [0.8, 1.2, 1.6, 1.2, 2.0, 1.4, 0.8, 1.8, 2.2, 1.6, 1.0, 1.4, 1.8, 1.2, 2.0, 1.0]
	var k := 0
	for i in 4:
		for j in 4:
			var h: float = hs[k % hs.size()]
			k += 1
			var p := Vector3(-165.0 + i * 2.4 + (0.2 if j % 2 else 0.0), 0, -332.0 - j * 2.5)
			kit.box(p + Vector3(0, h * 0.5, 0), Vector3(0.7, h, 0.7), "brutal_w")
	# Bloque de arranque y de llegada
	kit.block(Vector3(-168.0, 0, -345.0), Vector3(-166.5, 1.2, -330.0), "brutal")
	kit.block(Vector3(-154.5, 0, -345.0), Vector3(-153.0, 1.6, -330.0), "brutal")
	label("PILIERS", Vector3(-160.0, 3.0, -328.0), 90, Color(0.95, 0.9, 0.8), 0.0)

## Anfiteatro: gradas en «U» de 0,45 m (se suben y bajan corriendo, saltos de precisión entre
## gradas) alrededor de un escenario de 0,6 m.
func _origins_amphitheatre(c: Vector3) -> void:
	for t in 6:
		var h := 0.45 * (t + 1)
		var r := 13.0 - t * 1.1
		var d := 1.1
		kit.block(Vector3(c.x - r, 0, c.z - r), Vector3(c.x + r, h, c.z - r + d), "brutal_w")
		kit.block(Vector3(c.x - r, 0, c.z - r), Vector3(c.x - r + d, h, c.z + 4.0), "brutal_w")
		kit.block(Vector3(c.x + r - d, 0, c.z - r), Vector3(c.x + r, h, c.z + 4.0), "brutal_w")
	kit.block(Vector3(c.x - 5.0, 0, c.z - 2.0), Vector3(c.x + 5.0, 0.6, c.z + 4.0), "brutal")

## Parque de barandillas y terrazas (x −126..−88, z −360..−410): terrazas de 1,5 y 3 m con
## escaleras, barandillas a 1 m, bordillos de 0,5 m y huecos para saltos de nivel.
func _origins_rail_park() -> void:
	var x0 := -126.0
	kit.block(Vector3(x0, 0, -410), Vector3(x0 + 16, 1.5, -390), "brutal")
	kit.block(Vector3(x0 + 18.5, 0, -410), Vector3(x0 + 34, 3.0, -394), "brutal_d")
	kit.block(Vector3(x0 + 16, 0, -410), Vector3(x0 + 18.5, 2.25, -404), "brutal_w")    # escalón entre terrazas
	kit.stairs(Vector3(x0 + 4, 0, -382.0), Vector3(0, 0, -1), 8.0, 1.5, 6.0, "brutal_w")
	handrail(Vector3(x0 + 4, 0, -382.0), Vector3(x0 + 4, 1.5, -390.0))
	handrail(Vector3(x0 + 7, 0, -382.0), Vector3(x0 + 7, 1.5, -390.0))
	for i in 4:
		var zz := -366.0 - i * 5.0
		wb.railing(Vector3(x0 + 18.0, 0, zz), Vector3(x0 + 32.0, 0, zz), "steel")
		kit.block(Vector3(x0 + 2.0, 0, zz - 0.25), Vector3(x0 + 12.0, 0.5, zz + 0.25), "brutal_w")
	label("RAILS", Vector3(x0 + 26.0, 3.4, -394.5), 90, Color(0.95, 0.9, 0.8), 0.0)

## Bloque largo del borde norte (24 m) con escalera exterior: telón de fondo del distrito y
## mirador sobre la Torre.
func _origins_north_slab() -> void:
	_slab(-166.0, -422.0, -140.0, -412.0, 0.0, 24.0)
	escape(-140.0, -421.5, -412.5, 0.0, 24.0, 1.0)
	_slab(-160.0, -392.0, -148.0, -366.0, 0.0, 12.0)
	escape(-148.0, -391.0, -378.0, 0.0, 12.0, 1.0)

# ------------------------------------------------------------------ NEON DISTRICT

## NEON DISTRICT: ciudad vertical de noche. Calle principal (x −45..−35) con un viaducto de tren
## a 9 m y estación, calles transversales, callejones de 2,4 m entre edificios estrechos de 8 a
## 26 m (tejados encadenados: huecos de salto y escalones), escaleras de emergencia, toldos que se
## escalan, rótulos de neón, farolillos y cables. Asfalto mojado que refleja las luces.
func _neon() -> void:
	paint(-45.0, NORTH_Z, -35.0, AVENUE_Z0, "wet_asphalt")
	for z in range(-200, -420, -6):
		paint(-40.2, z, -39.8, z - 3.0, "stucco_w")             # línea discontinua
	# Manzanas: filas en z, dos medias manzanas en x (oeste y este de la calle principal)
	var rows := [[-193.0, -253.0], [-263.0, -323.0], [-333.0, -393.0], [-403.0, -423.0]]
	var heights := [8.0, 11.0, 14.0, 17.0, 20.0]
	for ri in rows.size():
		var r: Array = rows[ri]
		for half in [[-83.0, -47.0, -1.0], [-33.0, 3.0, 1.0]]:
			_neon_block(half[0], r[0], half[1], r[1], half[2], heights)
	_neon_viaduct()
	_neon_bridge(Vector3(-40.0, 0, -296.0))
	_neon_street(rows)
	label("NEON", Vector3(-40.0, 10.5, -205.0), 300, Color(1.0, 0.4, 0.85), 0.0)

## Media manzana: 3 edificios en x separados por callejones de 2,4 m y dos filas en z separadas
## por un callejón de 3 m. Alturas en múltiplos de 3 m (iguales o ≥ 3 m de diferencia: los
## escalones de azotea lo resuelven). Escaleras de emergencia en las caras que dan a una calle.
func _neon_block(x0: float, z0: float, x1: float, z1: float, street_side: float, heights: Array) -> void:
	var alley := 2.4
	var n := 3
	var bw := ((x1 - x0) - alley * (n - 1)) / n
	var zrows := [[z0, z1]] if absf(z1 - z0) < 30.0 else [[z0, (z0 + z1) * 0.5 + 1.5], [(z0 + z1) * 0.5 - 1.5, z1]]
	for zr in zrows:
		var za: float = minf(zr[0], zr[1])
		var zb: float = maxf(zr[0], zr[1])
		var roofs := []
		for i in n:
			var bx0 := x0 + i * (bw + alley)
			var bx1 := bx0 + bw
			var h: float = heights[rng.randi() % heights.size()]
			var fac: String = ["neon_facade", "neon_facade_r", "neon_facade_b"][rng.randi() % 3]
			wb.building(bx0, za, bx1, zb, h, fac, {"roof": "concrete_d", "parapet_mat": "concrete_d"})
			roofs.append([bx0, za, bx1, zb, h])
			_neon_dress(bx0, za, bx1, zb, h, street_side, i, n)
		wb.roof_steps(roofs)
		# Escaleras de emergencia en las fachadas a calle (el edificio de fuera a cada lado)
		var outer: Array = roofs[n - 1] if street_side < 0.0 else roofs[0]
		var ox: float = outer[2] if street_side < 0.0 else outer[0]
		escape(ox, za + 1.0, za + 14.0, 0.0, outer[4], -street_side)
		var far: Array = roofs[0] if street_side < 0.0 else roofs[n - 1]
		var fx: float = far[0] if street_side < 0.0 else far[2]
		escape(fx, zb - 14.0, zb - 1.0, 0.0, far[4], street_side)
		# Farolillos y cables cruzando los callejones
		for i in n - 1:
			var ax := x0 + (i + 1) * (bw + alley) - alley * 0.5
			for k in 5:
				var zz := za + 3.0 + k * (zb - za - 6.0) / 4.0
				kit.pipe(Vector3(ax - alley * 0.5, 6.0 + k * 0.4, zz), Vector3(ax + alley * 0.5, 6.0 + k * 0.4, zz), 0.015, "rubber", true)
				kit.box(Vector3(ax, 5.6 + k * 0.4, zz), Vector3(0.28, 0.4, 0.28), "neon_amber" if k % 2 == 0 else "neon_pink", 0.0, false)

## Rótulos, toldos (con colisión: se escalan), persianas y equipos de cada edificio de neón.
func _neon_dress(x0: float, z0: float, x1: float, z1: float, h: float, street_side: float, i: int, n: int) -> void:
	var neons := ["neon_pink", "neon_cyan", "neon_amber", "neon_violet"]
	# Fachada a la calle principal (este u oeste)
	if (street_side < 0.0 and i == n - 1) or (street_side > 0.0 and i == 0):
		var fx := x1 if street_side < 0.0 else x0
		var out := Vector3(-street_side, 0, 0)
		var z := z0 + 16.0                  # (los primeros 15 m: escalera de emergencia)
		while z < z1 - 2.0:
			var sh := rng.randf_range(3.5, minf(9.0, h - 4.0))
			if sh > 2.5:
				vsign(Vector3(fx, 4.2 + sh * 0.5, z), out, sh, neons[rng.randi() % neons.size()])
			fsign(Vector3(fx, 3.3, z + 2.2), out, 3.6, 0.7, neons[rng.randi() % neons.size()])
			z += rng.randf_range(5.0, 7.5)
		# Toldo corrido a 2,8 m (1,4 m de vuelo)
		kit.box(Vector3(fx + out.x * 0.7, 2.8, (z0 + 15.0 + z1 - 1.0) * 0.5), Vector3(1.4, 0.12, (z1 - 1.0) - (z0 + 15.0)), "metal")
	# Fachadas a las calles transversales (norte y sur): escaparates y rótulos planos
	for side in [-1.0, 1.0]:
		var fz := z0 if side < 0.0 else z1
		var outz := Vector3(0, 0, side)
		fsign(Vector3((x0 + x1) * 0.5, 3.4, fz), outz, (x1 - x0) * 0.7, 0.8, neons[rng.randi() % neons.size()])
		if h >= 14.0:
			vsign(Vector3(x0 + 1.0, 8.0, fz), outz, 6.0, neons[rng.randi() % neons.size()])
	# Cartel de azotea en los altos
	if h >= 17.0 and rng.randf() < 0.6:
		var cxz := Vector3((x0 + x1) * 0.5, h, z0 + 2.0)
		for lx in [-2.5, 2.5]:
			kit.box(cxz + Vector3(lx, 1.6, 0), Vector3(0.15, 3.2, 0.15), "steel", 0.0, true)
		kit.box(cxz + Vector3(0, 4.6, 0), Vector3(7.0, 2.8, 0.25), neons[rng.randi() % neons.size()], 0.0, true)
		signs += 1
	# Máquinas expendedoras junto a la puerta (1,8 m: se suben)
	if rng.randf() < 0.5:
		var vz := z0 - 0.45 if rng.randf() < 0.5 else z1 + 0.45
		kit.box(Vector3(x0 + 1.5, 0.9, vz), Vector3(1.0, 1.8, 0.8), "cont_w")
		kit.box(Vector3(x0 + 1.5, 1.2, vz + (0.41 if vz > z1 else -0.41)), Vector3(0.8, 0.9, 0.02), "neon_cyan", 0.0, false)

## Mobiliario de juego de Neon: farolas y barandillas por tramos en las aceras de la calle
## principal; en las calles transversales, andamios de dos niveles (2,2 y 4,4 m, con un cajón para
## pasar de uno a otro), pilas de cajas de 1 y 2 m, barras alta y baja y franjas de neón que marcan
## las paredes para correr por ellas (wall run). Nada en los callejones (no deja rendijas).
var neon_props := {"lamps": 0, "railings": 0, "crates": 0, "scaffolds": 0, "bars": 0, "wallrun": 0}
func _neon_street(rows: Array) -> void:
	# Zonas de la acera ocupadas: escaleras de emergencia (15 primeros m de cada fila), escaleras
	# de la pasarela y de la estación
	var busy := [[-299.0, -278.0], [-353.0, -307.0]]
	for r in rows:
		var za: float = minf(r[0], r[1])
		var zb: float = maxf(r[0], r[1])
		var zrows := [[za, zb]] if zb - za < 30.0 else [[za, (za + zb) * 0.5 - 1.5], [(za + zb) * 0.5 + 1.5, zb]]
		for zr in zrows:
			busy.append([zr[0], zr[0] + 15.5])
	var free_at := func(z: float, m: float) -> bool:
		for b in busy:
			if z > b[0] - m and z < b[1] + m:
				return false
		return true
	# Calle principal: farolas (brazo hacia la calzada) y barandillas junto al bordillo
	var z := -204.0
	while z > NORTH_Z + 6.0:
		for sd in [[-45.3, 90.0], [-34.7, -90.0]]:
			if free_at.call(z, 0.6):
				lamp(Vector3(sd[0], 0, z), sd[1], "steel", "neon_pink" if neon_props.lamps % 3 == 0 else "neon_cyan")
				neon_props.lamps += 1
		z -= 16.0
	z = -206.0
	while z > NORTH_Z + 10.0:
		for rx in [-44.85, -35.15]:
			if free_at.call(z, 0.5) and free_at.call(z - 6.0, 0.5):
				wb.railing(Vector3(rx, 0, z), Vector3(rx, 0, z - 6.0), "steel")
				if neon_props.railings == 0:
					neon_props["rail_at"] = Vector3(rx, 1.15, z - 0.8)     # (pruebas: encima, al principio)
				neon_props.railings += 1
		z -= 16.0
	# Calles transversales (entre filas): por cada media calle, andamio, cajas, barras y franjas
	for ri in rows.size() - 1:
		var zn: float = rows[ri][1]           # fachada norte de la fila (mira a −z)
		var zs: float = rows[ri + 1][0]       # fachada sur de la fila siguiente (mira a +z)
		for xh0 in [-83.0, -33.0]:
			_neon_scaffold(xh0 + 3.0, zs)
			# Cajas pegadas a la otra fachada: 2 de 1 m y una encima (2 m)
			var cx: float = xh0 + 30.0
			for k in 2:
				kit.box(Vector3(cx + k * 1.05, 0.5, zn - 0.75), Vector3(1.0, 1.0, 1.0), "wood", 0.0, true)
			kit.box(Vector3(cx + 1.05, 1.5, zn - 0.75), Vector3(1.0, 1.0, 1.0), "wood", 0.0, true)
			wb.spot("box", Vector3(cx + 1.0, 0, zn - 0.75))
			kit.box(Vector3(cx + 3.2, 0.4, zn - 0.65), Vector3(1.2, 0.8, 0.8), "cont_r", 0.0, true)
			neon_props.crates += 4
			# Barras: alta (2,3 m) cruzando media calle y baja (1,1 m) para precisiones
			var bx: float = xh0 + 19.0
			_academy_bar(Vector3(bx, 0, (zn + zs) * 0.5 - 2.0), Vector3(bx, 0, (zn + zs) * 0.5 + 2.0), 2.3)
			_academy_bar(Vector3(bx + 4.0, 0, (zn + zs) * 0.5 - 1.5), Vector3(bx + 4.0, 0, (zn + zs) * 0.5 + 1.5), 1.1)
			neon_props.bars += 2
			# Franjas de neón (sin colisión) en la fachada lisa: aquí se corre por la pared
			for fx in [xh0 + 2.0, xh0 + 14.8]:
				kit.box(Vector3(fx + 3.5, 1.7, zn - 0.03), Vector3(7.0, 0.12, 0.04), "neon_cyan", 0.0, false)
				if neon_props.wallrun == 0:
					neon_props["wall_at"] = Vector3(fx - 3.0, 0.1, zn - 0.6)   # (pruebas: salida de la carrera junto a la pared)
				kit.box(Vector3(fx + 3.5, 2.6, zn - 0.03), Vector3(7.0, 0.06, 0.04), "neon_pink", 0.0, false)
				neon_props.wallrun += 1
				wb.spot("wall", Vector3(fx + 3.5, 0, zn - 0.6))
	wb.info["neon_props"] = neon_props

## Andamio contra la fachada (que mira a +z) de `z`, desde x0 y 6,5 m de largo: plataforma a 2,2 m
## (se sube agarrándose al borde) y otra a 4,4 m en la segunda mitad, con un cajón de paso.
func _neon_scaffold(x0: float, zf: float) -> void:
	wb.spot("box", Vector3(x0 + 3.25, 0, zf + 0.9))
	var z0 := zf + 0.25
	var z1 := zf + 1.55
	var x1 := x0 + 6.5
	kit.block(Vector3(x0, 2.1, z0), Vector3(x1, 2.2, z1), "wood")
	kit.block(Vector3(x0 + 3.6, 4.3, z0), Vector3(x1, 4.4, z1), "wood")
	kit.block(Vector3(x0 + 2.4, 2.2, z0 + 0.1), Vector3(x0 + 3.5, 3.3, z0 + 1.1), "metal")      # cajón de paso
	for xx in [x0, x0 + 3.25, x1]:
		for zz in [z0 + 0.05, z1 - 0.05]:
			kit.box(Vector3(xx, 2.75, zz), Vector3(0.06, 5.5, 0.06), "metal_y", 0.0, true)
	kit.box(Vector3((x0 + x1) * 0.5, 3.2, z1 - 0.05), Vector3(6.5, 0.05, 0.05), "metal_y", 0.0, false)   # barandilla visual
	neon_props.scaffolds += 1

## Viaducto del tren a 9 m sobre la calle principal, con estación (andén, escaleras a los dos
## lados) y un tren parado (su techo, a 12,4 m, se alcanza desde el andén).
func _neon_viaduct() -> void:
	var y := 9.0
	kit.block(Vector3(-42.5, y - 0.8, NORTH_Z + 2.0), Vector3(-37.5, y, -196.0), "concrete_d")
	var z := -200.0
	while z > NORTH_Z + 4.0:
		kit.box(Vector3(-40.0, (y - 0.8) * 0.5, z), Vector3(1.4, y - 0.8, 1.4), "concrete_d")
		z -= 16.0
	# Barandillas de la vía (a los lados)
	for sx in [-42.4, -37.6]:
		kit.box(Vector3(sx, y + 0.5, (NORTH_Z + 2.0 - 196.0) * 0.5), Vector3(0.08, 1.0, -196.0 - NORTH_Z - 2.0), "steel", 0.0, true)
	# Estación (z −330..−350): andenes a los lados del viaducto y escaleras al suelo
	for s in [-1.0, 1.0]:
		var px: float = -40.0 + s * 4.5
		kit.block(Vector3(px - 2.0, y - 0.6, -350.0), Vector3(px + 2.0, y, -330.0), "concrete")
		kit.block(Vector3(px - 2.0, y + 3.4, -350.0), Vector3(px + 2.0, y + 3.6, -330.0), "glass_w", false)
		kit.stairs(Vector3(px, 0, -312.0), Vector3(0, 0, -1), 18.0, y, 3.0, "metal")
		fsign(Vector3(px, y + 2.6, -330.0), Vector3(0, 0, 1), 3.4, 0.6, "neon_cyan")
	# Tren parado en la estación
	kit.block(Vector3(-41.6, y, -349.0), Vector3(-38.4, y + 3.4, -331.0), "cont_w")
	kit.box(Vector3(-41.62, y + 2.0, -340.0), Vector3(0.04, 0.9, 17.0), "glass", 0.0, true)
	kit.box(Vector3(-38.38, y + 2.0, -340.0), Vector3(0.04, 0.9, 17.0), "glass", 0.0, true)
	kit.box(Vector3(-41.63, y + 0.8, -340.0), Vector3(0.03, 0.12, 17.6), "neon_pink", 0.0, false)
	kit.box(Vector3(-38.37, y + 0.8, -340.0), Vector3(0.03, 0.12, 17.6), "neon_pink", 0.0, false)
	label("STATION", Vector3(-40.0, y + 4.2, -329.8), 80, Color(0.6, 0.95, 1.0), 0.0)

## Pasarela peatonal sobre la calle principal a 6 m con escaleras a los dos lados.
func _neon_bridge(c: Vector3) -> void:
	var y := 6.0
	kit.block(Vector3(c.x - 6.0, y - 0.3, c.z - 1.5), Vector3(c.x + 6.0, y, c.z + 1.5), "metal")
	for s in [-1.0, 1.0]:
		kit.stairs(Vector3(c.x + s * 6.0, 0, c.z + 1.5 + 12.0), Vector3(0, 0, -1), 12.0, y, 2.5, "metal")
		kit.block(Vector3(c.x + s * 6.0 - 1.25, y - 0.3, c.z - 1.5), Vector3(c.x + s * 6.0 + 1.25, y, c.z + 1.5), "metal")
		for zz in [c.z - 1.5, c.z + 1.5]:
			kit.box(Vector3(c.x, y + 0.5, zz), Vector3(12.0, 1.0, 0.05), "glass_w", 0.0, true)
	fsign(Vector3(c.x, y - 0.8, c.z + 1.5), Vector3(0, 0, 1), 10.0, 0.9, "neon_violet")

# ------------------------------------------------------------------ SKYLINE

## SKYLINE: distrito financiero junto al mar. Un núcleo de escaleras de acero sube por la fachada
## de la torre 1 hasta 48 m con rellanos cada 6 m; desde los de 12, 24, 36 y 48 m salen puentes a
## torres de esas alturas (una pasarela de 25 m a 36 m cruza por encima de otra torre). Entre
## torres: huecos de salto, vigas de equilibrio y bajadas. Torre del puerto con salto de 30 m al
## mar. Plaza con fuentes, coches, jardineras y árboles.
func _skyline() -> void:
	paint(5, NORTH_Z, 14, AVENUE_Z0, "asphalt")
	for i in 9:
		car(Vector3(12.0, 0, -205.0 - i * 24.0), 0.0, ["cont_b", "metal", "cont_w", "cont_r"][i % 4])
	# Torres de la plaza sur (con escaleras propias)
	_tower(18.0, -222.0, 36.0, -200.0, 15.0, "tower_glass")
	escape(18.0, -221.0, -207.0, 0.0, 15.0, -1.0)
	_tower(44.0, -222.0, 62.0, -200.0, 21.0, "tower_glass_g")
	_tower(64.5, -222.0, 80.0, -200.0, 21.0, "tower_glass_c")
	escape(80.0, -221.0, -207.0, 0.0, 21.0, 1.0)
	# Torre del puerto (30 m), asomada al Bulevar Central
	_tower(86.0, -246.0, 99.5, -228.0, 30.0, "tower_glass")
	escape(86.0, -245.0, -229.0, 0.0, 30.0, -1.0, 3.0, "steel")
	# (la torre ya no da al mar: queda sobre el Bulevar Central, sin salto al agua)
	# Núcleo de escaleras (fachada este de la torre 1, x = 46) hasta 48 m
	_tower(28.0, -305.0, 46.0, -275.0, 12.0, "tower_glass_g")
	var lands := escape(46.0, -305.0, -275.0, 0.0, 48.0, 1.0, 6.0, "steel")
	for k in 4:
		kit.box(Vector3(46.15, 30.0, -305.0 + k * 10.0), Vector3(0.3, 60.0, 0.3), "steel", 0.0, true)
	label("SKY CORE", Vector3(49.0, 49.5, -304.3), 90, Color(1.0, 0.85, 0.6), 90.0)
	# Torres que salen de los rellanos (rellanos en z −304,3; x 46..48,5)
	_tower(56.0, -312.0, 72.0, -296.0, 24.0, "tower_glass")          # T2 · 24 m
	wb.bridge(Vector3(48.4, 24.0, -304.3), Vector3(56.0, 24.0, -304.3), 1.6, "steel")
	_tower(80.0, -312.0, 96.0, -296.0, 36.0, "tower_glass_c")        # T3 · 36 m
	wb.bridge(Vector3(48.4, 36.0, -304.3), Vector3(80.0, 36.0, -304.3), 2.0, "steel")
	_truss(Vector3(48.4, 36.0, -304.3), Vector3(80.0, 36.0, -304.3))
	_tower(40.0, -340.0, 58.0, -320.0, 48.0, "tower_glass")          # T4 · 48 m (cumbre)
	wb.bridge(Vector3(47.2, 48.0, -305.0), Vector3(47.2, 48.0, -320.0), 1.8, "steel")
	_truss(Vector3(47.2, 48.0, -305.0), Vector3(47.2, 48.0, -320.0))
	_helipad(Vector3(49.0, 48.0, -330.0))
	# T5 junto a T3 (36 m, hueco de 2,5 m: salto) y vigas de equilibrio entre ambas
	_tower(80.0, -293.5, 96.0, -279.0, 36.0, "tower_glass_g")
	for bx in [83.0, 93.0]:
		kit.box(Vector3(bx, 35.9, -294.75), Vector3(0.3, 0.2, 2.5), "steel")
	# T6 (27 m) al lado de T2 por el norte: escalones para subir de T2 y bajar de T5
	_tower(56.0, -293.5, 72.0, -279.0, 27.0, "tower_glass_c")
	kit.block(Vector3(66.0, 24.0, -296.0), Vector3(70.0, 25.5, -293.5), "steel")
	kit.block(Vector3(72.0, 27.0, -289.0), Vector3(76.0, 31.5, -285.0), "steel")
	kit.block(Vector3(76.0, 27.0, -289.0), Vector3(80.0, 34.0, -285.0), "steel")
	# Torres del norte (12–24 m) con tejados encadenados hacia el borde
	var row := [[18.0, -380.0, 32.0, -350.0, 12.0], [34.5, -380.0, 48.0, -350.0, 15.0], [50.5, -380.0, 64.0, -350.0, 18.0],
		[66.5, -380.0, 80.0, -350.0, 21.0], [82.5, -380.0, 99.5, -350.0, 24.0]]
	var mats := ["tower_glass", "tower_glass_g", "tower_glass_c", "tower_glass", "tower_glass_g"]
	for i in row.size():
		var r: Array = row[i]
		_tower(r[0], r[1], r[2], r[3], r[4], mats[i])
	wb.roof_steps(row)
	escape(18.0, -379.0, -363.0, 0.0, 12.0, -1.0, 3.0, "steel")
	_tower(18.0, -420.0, 60.0, -400.0, 9.0, "tower_glass_c")
	escape(18.0, -419.0, -405.0, 0.0, 9.0, -1.0, 3.0, "steel")
	# Plaza: fuentes, jardineras, árboles, bancos y farolas
	for fz in [-250.0, -390.0]:
		_fountain(Vector3(50.0, 0, fz))
	foot.append([45.0, -255.0, 55.0, -245.0]); foot.append([45.0, -395.0, 55.0, -385.0])
	for z in range(-235, -400, -10):
		for x in [20.0, 52.0, 76.0]:
			var q := Vector3(x, 0.02, z)
			if _in_foot(q, 3.0):
				continue
			if int(z) % 20 == 5:
				wb.planter(q, Vector3(4.0, 0.6, 1.2))
				wb.tree(q + Vector3(0, 0.6, 0), "palm", rng.randf_range(0.9, 1.15))
			else:
				lamp(q + Vector3(2.5, 0, 0), 0.0, "steel", "glass_w")
				wb.bench(q, 0.0)
	# Paseo del puerto con barandilla y muelle
	kit.block(Vector3(99.5, WorldBuilder.SEABED_Y, WORLD_NORTH), Vector3(100.5, 0, AVENUE_Z1), "rock_d")
	wb.railing(Vector3(100.2, 0, -250.0), Vector3(100.2, 0, -330.0), "steel")
	wb.railing(Vector3(100.2, 0, -386.0), Vector3(100.2, 0, -420.0), "steel")
	wb.land_rects.append([5.0, NORTH_Z, 100.5, AVENUE_Z1])
	wb.land_rects.append([-170.0, WORLD_NORTH, 100.5, NORTH_Z])
	label("SKYLINE", Vector3(53.0, 16.0, -199.6), 260, Color(1.0, 0.85, 0.6), 0.0)

## Torre de cristal: volumen con muro cortina, base de piedra de 4 m, aletas verticales, corona
## sobre la azotea y antena. La azotea (con pretil a trozos) a la altura exacta h.
func _tower(x0: float, z0: float, x1: float, z1: float, h: float, glass: String) -> void:
	foot.append([x0, z0, x1, z1])
	wb.building(x0, z0, x1, z1, h, glass, {"roof": "concrete_d", "parapet_mat": "steel"})
	kit.box(Vector3((x0 + x1) * 0.5, 2.0, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.12, 4.0, z1 - z0 + 0.12), "concrete_d", 0.0, false)
	# Aletas verticales en las cuatro caras (visual)
	var step := 3.0
	var x := x0 + step
	while x < x1 - 0.5:
		for zf in [z0 - 0.18, z1 + 0.18]:
			kit.box(Vector3(x, (4.0 + h) * 0.5, zf), Vector3(0.12, h - 4.0, 0.36), "steel", 0.0, true)
		x += step
	var z := z0 + step
	while z < z1 - 0.5:
		for xf in [x0 - 0.18, x1 + 0.18]:
			kit.box(Vector3(xf, (4.0 + h) * 0.5, z), Vector3(0.36, h - 4.0, 0.12), "steel", 0.0, true)
		z += step
	# Corona (marco sobre la azotea) y antena
	if h >= 20.0:
		kit.box(Vector3((x0 + x1) * 0.5, h + 3.2, z0 + 0.3), Vector3(x1 - x0, 0.6, 0.3), "steel", 0.0, false)
		kit.box(Vector3((x0 + x1) * 0.5, h + 3.2, z1 - 0.3), Vector3(x1 - x0, 0.6, 0.3), "steel", 0.0, false)
		kit.cyl(Vector3(x1 - 2.0, h + 5.0, z1 - 2.0), 0.08, 10.0, "steel", false, Basis(), 6)
		kit.box(Vector3(x1 - 2.0, h + 10.0, z1 - 2.0), Vector3(0.2, 0.2, 0.2), "neon_pink", 0.0, false)

## Celosía de acero bajo una pasarela (cordones y diagonales, visual).
func _truss(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := Vector2(d.x, d.z).length()
	var n := maxi(int(len / 2.5), 1)
	var side := Vector3(-d.z, 0, d.x).normalized()
	for s in [-1.0, 1.0]:
		var o: Vector3 = side * s * 0.9
		kit.pipe(a + o - Vector3.UP * 1.2, b + o - Vector3.UP * 1.2, 0.06, "steel", true)
		kit.pipe(a + o + Vector3.UP * 1.05, b + o + Vector3.UP * 1.05, 0.04, "steel", true)
		for i in n:
			var p0: Vector3 = a.lerp(b, float(i) / n) + o
			var p1: Vector3 = a.lerp(b, float(i + 1) / n) + o
			kit.pipe(p0 - Vector3.UP * 1.2, p1 + Vector3.UP * 0.0, 0.035, "steel", true)
			kit.box(p0 + Vector3.UP * 0.5, Vector3(0.05, 1.05, 0.05), "steel", 0.0, true)

func _helipad(c: Vector3) -> void:
	kit.cyl(c + Vector3(0, 0.03, 0), 6.0, 0.06, "concrete_d", false, Basis(), 24)
	kit.box(c + Vector3(0, 0.07, 0), Vector3(0.6, 0.02, 4.0), "stucco_w", 0.0, false)
	kit.box(c + Vector3(0, 0.07, 0), Vector3(3.0, 0.02, 0.6), "stucco_w", 0.0, false)
	for k in 8:
		var a := TAU * k / 8.0
		kit.box(c + Vector3(cos(a) * 6.0, 0.08, sin(a) * 6.0), Vector3(0.25, 0.08, 0.25), "neon_amber", 0.0, false)

func _fountain(c: Vector3) -> void:
	kit.cyl(c + Vector3(0, 0.3, 0), 5.0, 0.6, "concrete", true, Basis(), 20)
	kit.cyl(c + Vector3(0, 0.61, 0), 4.6, 0.02, "glass", false, Basis(), 20)
	kit.cyl(c + Vector3(0, 1.2, 0), 1.0, 1.2, "concrete", true, Basis(), 12)

# ------------------------------------------------------------------ ACADEMY

## FREERUNNING ACADEMY (x −170..−112, z −160..−84): pabellón de 58 × 76 m con lucernarios.
##   A · Fosos de espuma (dos) con plataformas de salto de 1,5 · 3 · 4,5 m y pista de carrera
##   B · Trampolines (cuatro camas elásticas en fila, rebote como la boya) con colchonetas
##   C · Pista de acrobacias (tumbling) y zona de mortales con plataformas de 1,2 · 2 · 3 m
##   D · Barras a 1 · 1,6 · 2,2 m y barras de balanceo (bar swing)
##   E · Estructuras de parkour modulares: muros medidos, cajas de kong, torre de 4,5 m
##   F · Circuito perimetral de obstáculos y entreplanta con gradas a 4 m
## La Academia se diseñó en coordenadas locales y se coloca en la franja norte (lejos del
## parque competitivo, que ocupa x −170..−45, z −165..−80)
const ACADEMY_OFS := Vector3(30.0, 0.0, -346.0)

func _academy() -> void:
	var o := ACADEMY_OFS
	var x0 := -170.0 + o.x
	var x1 := -112.0 + o.x
	var z0 := -160.0 + o.z
	var z1 := -84.0 + o.z
	var wall_h := 9.0
	kit.block(Vector3(x0, 0, z0), Vector3(x1, 0.04, z1), "gym_floor")
	# Paredes: zócalo de hormigón y banda alta de cristal; entrada de 10 m al sur y 6 m al este
	# (muros de 9 m: colisión aparte, sus cantos no son superficies de parkour)
	var ex0 := -146.0 + o.x               # entrada sur (10 m) y lateral este (6 m)
	var ex1 := -136.0 + o.x
	var ez0 := -125.0 + o.z
	var ez1 := -119.0 + o.z
	for w in [[x0 - 0.6, 0, z0 - 0.6, x1 + 0.6, z0], [x0 - 0.6, 0, z0, x0, z1 + 0.6], [x0, 0, z1, ex0, z1 + 0.6],
			[ex1, 0, z1, x1 + 0.6, z1 + 0.6], [ex0, 4.0, z1, ex1, z1 + 0.6], [x1, 0, z0, x1 + 0.6, ez0],
			[x1, 0, ez1, x1 + 0.6, z1], [x1, 3.5, ez0, x1 + 0.6, ez1]]:
		var a := Vector3(w[0], w[1], w[2])
		var b := Vector3(w[3], wall_h, w[4])
		kit.block(a, b, "brutal_d", false)
		kit.collider((a + b) * 0.5, b - a)
	for g in [[x0 - 0.62, z0 - 0.62, x1 + 0.62, z0 - 0.6], [x0 - 0.62, z0, x0 - 0.6, z1], [x1 + 0.6, z0, x1 + 0.62, z1]]:
		kit.block(Vector3(g[0], 5.0, g[1]), Vector3(g[2], 8.2, g[3]), "tower_glass", false)
	# Cubierta: vigas de celosía y franjas de techo con lucernarios entre ellas (sin colisión)
	var tz := z0 + 4.0
	while tz < z1:
		kit.box(Vector3((x0 + x1) * 0.5, wall_h + 0.8, tz), Vector3(x1 - x0, 0.5, 0.4), "steel", 0.0, false)
		kit.box(Vector3((x0 + x1) * 0.5, wall_h + 0.2, tz), Vector3(x1 - x0, 0.15, 0.25), "steel", 0.0, false)
		kit.box(Vector3((x0 + x1) * 0.5, wall_h + 1.2, tz + 2.0), Vector3(x1 - x0 + 1.2, 0.2, 4.0), "metal", 0.0, false)
		kit.box(Vector3((x0 + x1) * 0.5, wall_h + 0.6, tz + 2.0), Vector3(x1 - x0 - 4.0, 0.06, 0.3), "glass_w", 0.0, false)
		tz += 8.0
	label("FREERUNNING ACADEMY", Vector3((x0 + x1) * 0.5, wall_h - 1.2, z1 + 0.65), 200, Color(0.75, 0.6, 1.0), 0.0)
	kit.box(Vector3((x0 + x1) * 0.5, wall_h - 2.2, z1 + 0.66), Vector3(26.0, 0.12, 0.04), "purple", 0.0, false)
	_academy_foam(Vector3(-160.0, 0, -152.0) + o)
	_academy_foam(Vector3(-144.0, 0, -152.0) + o)
	_academy_trampolines(Vector3(-124.0, 0, -150.0) + o)
	_academy_tumble(Vector3(-166.0, 0, -106.0) + o)
	_academy_bars(Vector3(-128.0, 0, -122.0) + o)
	_academy_parkour(Vector3(-140.0, 0, -96.0) + o)
	_academy_slide(Vector3(-142.0, 0, -114.0) + o)
	_academy_mezzanine(o)
	wb.info.spawns["academy"] = [Vector3(-141.0, 0.1, -88.0) + o, Vector3.FORWARD]
	# Paseo de acceso desde Origins (franja libre x −135..−90) hasta la entrada
	paint(ex0 - 2.0, z1 + 0.6, ex1 + 2.0, NORTH_Z, "brutal_w")

## Foso de espuma (9 × 9 m) con borde, cubos de espuma y plataformas de salto escalonadas
## (1,5 · 3 · 4,5 m) con escalera.
func _academy_foam(c: Vector3) -> void:
	var mn := c + Vector3(-4.5, 0, -4.5)
	var mx := c + Vector3(4.5, 0.6, 4.5)
	for e in [[mn.x - 0.4, mn.z - 0.4, mx.x + 0.4, mn.z], [mn.x - 0.4, mx.z, mx.x + 0.4, mx.z + 0.4], [mn.x - 0.4, mn.z, mn.x, mx.z], [mx.x, mn.z, mx.x + 0.4, mx.z]]:
		kit.block(Vector3(e[0], 0, e[1]), Vector3(e[2], 0.6, e[3]), "mat_grey")
	for k in 80:
		var p := Vector3(rng.randf_range(mn.x + 0.3, mx.x - 0.3), rng.randf_range(0.15, 0.5), rng.randf_range(mn.z + 0.3, mx.z - 0.3))
		kit.box(p, Vector3(0.5, 0.45, 0.5), ["mat_blue", "mat_red", "mat_grey"][k % 3], rng.randf_range(0, 90), false)
	wb.info.foam.append(AABB(mn - Vector3(0, 1, 0), mx - mn + Vector3(0, 3, 0)))
	# Plataformas al sur del foso (z mayor), escalonadas, con escalera
	var pz := mx.z + 0.4
	kit.block(Vector3(c.x - 4.0, 0, pz), Vector3(c.x - 1.4, 1.5, pz + 3.0), "mat_blue")
	kit.block(Vector3(c.x - 1.4, 0, pz), Vector3(c.x + 1.4, 3.0, pz + 3.0), "mat_grey")
	kit.block(Vector3(c.x + 1.4, 0, pz), Vector3(c.x + 4.0, 4.5, pz + 3.0), "mat_blue")
	kit.stairs(Vector3(c.x + 2.7, 0, pz + 12.0), Vector3(0, 0, -1), 9.0, 4.5, 2.2, "steel")
	label("FOAM PIT", Vector3(c.x, 6.0, mn.z - 0.3), 70, Color(0.75, 0.6, 1.0), 0.0)

## PARQUE DE CAMAS ELÁSTICAS: plataforma acolchada de 0,6 m con nueve camas cuadradas (3,4 m)
## encastradas y una pista larga de acrobacias elástica (16 m). Las camas son funcionales: cada
## caída rebota según la velocidad con la que llega, SALTO en el contacto suma impulso (hasta
## ~4 m) y sin pulsar el bote se apaga hasta quedar de pie. Se suben por el escalón del frente.
const TRAMP_DECK := 0.6
func _academy_trampolines(c: Vector3) -> void:
	var o := c + Vector3(-4.0, 0, 0)               # centro de la cuadrícula
	var size := 3.4
	var pitch := 4.2
	var x0 := o.x - pitch - size * 0.5 - 0.6
	var x1 := o.x + pitch + size * 0.5 + 0.6
	var z0 := o.z - 6.5 - pitch - size * 0.5 - 0.6
	var z1 := o.z - 6.5 + pitch + size * 0.5 + 0.6
	kit.block(Vector3(x0, 0, z0), Vector3(x1, TRAMP_DECK, z1), "mat_blue")
	kit.block(Vector3(x0, 0, z1), Vector3(x1, TRAMP_DECK * 0.5, z1 + 0.8), "mat_grey")   # escalón
	for i in 3:
		for j in 3:
			var p := Vector3(o.x + (i - 1) * pitch, TRAMP_DECK, o.z - 6.5 + (j - 1) * pitch)
			_trampoline_bed(p, Vector2(size, size))
	# Pista elástica de acrobacias (16 × 2,2 m) en su propia plataforma
	var tx := o.x + 10.5
	var tz0 := z0
	var tz1 := z0 + 18.0
	kit.block(Vector3(tx - 1.7, 0, tz0), Vector3(tx + 1.7, TRAMP_DECK, tz1), "mat_blue")
	kit.block(Vector3(tx - 1.7, 0, tz1), Vector3(tx + 1.7, TRAMP_DECK * 0.5, tz1 + 0.8), "mat_grey")
	_trampoline_bed(Vector3(tx, TRAMP_DECK, (tz0 + tz1) * 0.5), Vector2(2.2, 16.0))
	# Colchonetas de recepción alrededor (blandas)
	kit.block(Vector3(x0 - 2.0, 0.04, z0), Vector3(x0, 0.24, z1), "mat_grey")
	wb.info.sand.append(AABB(Vector3(x0 - 2.0, -1.0, z0 - 0.5), Vector3(tx + 2.0 - x0 + 2.0, 6.0, z1 - z0 + 1.5)))
	label("TRAMPOLINE PARK", Vector3(o.x + 3.0, 6.5, z0 - 0.2), 80, Color(0.75, 0.6, 1.0), 0.0)
	label("SALTO al tocar la lona = más alto", Vector3(o.x, 1.6, z1 + 1.4), 36, Color(1, 1, 1), 0.0)

## Una cama elástica: lona negra encastrada a ras de la plataforma, marco de colchoneta de colores
## y la red de muelles. Se registra para el rebote del atleta.
func _trampoline_bed(p: Vector3, sz: Vector2) -> void:
	var bed := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz.x, 0.04, sz.y)
	bed.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.07)
	m.roughness = 0.45
	m.metallic_specular = 0.6
	bed.material_override = m
	bed.position = p + Vector3(0, 0.012, 0)
	kit.root.add_child(bed)
	# franja de muelles (gris) y marco acolchado (rojo) alrededor de la lona
	var hx := sz.x * 0.5
	var hz := sz.y * 0.5
	for e in [[0, hz + 0.12, sz.x + 0.48, 0.24], [0, -hz - 0.12, sz.x + 0.48, 0.24], [hx + 0.12, 0, 0.24, sz.y], [-hx - 0.12, 0, 0.24, sz.y]]:
		kit.box(p + Vector3(e[0], 0.01, e[1]), Vector3(e[2], 0.03, e[3]), "steel", 0.0, false)
	for e in [[0, hz + 0.42, sz.x + 1.08, 0.36], [0, -hz - 0.42, sz.x + 1.08, 0.36], [hx + 0.42, 0, 0.36, sz.y + 0.48], [-hx - 0.42, 0, 0.36, sz.y + 0.48]]:
		kit.box(p + Vector3(e[0], 0.03, e[1]), Vector3(e[2], 0.06, e[3]), "mat_red", 0.0, false)
	wb.info.trampolines_list.append({"rect": Rect2(p.x - hx, p.z - hz, sz.x, sz.y), "y": p.y, "node": bed, "rest_y": bed.position.y})
	trampolines += 1

## Pista de acrobacias (2 × 24 m de colchoneta, recepción blanda) y zona de mortales: plataformas
## de 1,2 · 2 · 3 m sobre colchoneta gruesa.
func _academy_tumble(c: Vector3) -> void:
	kit.block(Vector3(c.x, 0.04, c.z - 24.0), Vector3(c.x + 2.4, 0.14, c.z), "mat_blue")
	wb.info.sand.append(AABB(Vector3(c.x, -1.0, c.z - 24.0), Vector3(2.4, 3.0, 24.0)))
	var px := c.x + 6.0
	kit.block(Vector3(px, 0, c.z - 6.0), Vector3(px + 3.0, 1.2, c.z - 3.0), "mat_grey")
	kit.block(Vector3(px, 0, c.z - 10.0), Vector3(px + 3.0, 2.0, c.z - 7.0), "mat_grey")
	kit.block(Vector3(px, 0, c.z - 14.5), Vector3(px + 3.0, 3.0, c.z - 11.5), "mat_grey")
	kit.block(Vector3(px + 3.0, 0.04, c.z - 18.0), Vector3(px + 11.0, 0.3, c.z), "mat_red")
	wb.info.sand.append(AABB(Vector3(px + 3.0, -1.0, c.z - 18.0), Vector3(8.0, 3.0, 18.0)))
	label("TUMBLING", Vector3(c.x + 1.2, 3.5, c.z + 0.5), 70, Color(0.75, 0.6, 1.0), 0.0)

func _academy_bar(a: Vector3, b: Vector3, y: float) -> void:
	wb.spot("bar", (a + b) * 0.5)
	kit.pipe(Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), 0.03, "steel")
	for p in [a, b]:
		kit.box(Vector3(p.x, y * 0.5, p.z), Vector3(0.09, y, 0.09), "steel")

## Barras: escalera de barras a tres alturas, barras de balanceo a 2,1 m (pasa por debajo y sale
## volando) con colchoneta detrás.
func _academy_bars(c: Vector3) -> void:
	for i in 3:
		var y: float = [1.0, 1.6, 2.2][i]
		_academy_bar(c + Vector3(-6.0, 0, -i * 3.0), c + Vector3(0.0, 0, -i * 3.0), y)
	for k in 2:
		var z := c.z - 12.0 - k * 7.0
		_academy_bar(Vector3(c.x - 6.0, 0, z), Vector3(c.x - 1.0, 0, z), 2.1)
		kit.block(Vector3(c.x - 6.0, 0.04, z - 4.5), Vector3(c.x - 1.0, 0.14, z - 0.8), "mat_blue")
	label("BARS", Vector3(c.x - 3.0, 3.6, c.z + 0.5), 70, Color(0.75, 0.6, 1.0), 0.0)

## Estructuras de parkour: calle de vaults medida (step · pasavallas · kong · doble kong), muros
## escalonados, una torre de 4,5 m con bloques de subida y precisiones sobre barras bajas.
func _academy_parkour(c: Vector3) -> void:
	var lane := [[0.46, 0.4], [0.9, 0.3], [1.1, 1.2], [1.0, 2.0], [1.3, 0.4]]
	for i in lane.size():
		var h: float = lane[i][0]
		var d: float = lane[i][1]
		var xx := c.x - 14.0 + i * 4.5
		kit.block(Vector3(xx, 0, c.z - 3.0), Vector3(xx + d, h, c.z), "wood" if i % 2 == 0 else "gym_floor")
	var steps := [0.8, 1.6, 2.4, 3.2]
	for i in steps.size():
		kit.block(Vector3(c.x - 6.0 + i * 2.6, 0, c.z - 12.0), Vector3(c.x - 3.6 + i * 2.6, steps[i], c.z - 9.0), "wood" if i % 2 else "gym_floor")
	# Torre de 4,5 m con bloques de 1,5 y 3 m pegados
	kit.block(Vector3(c.x + 8.0, 0, c.z - 14.0), Vector3(c.x + 12.0, 4.5, c.z - 10.0), "wood")
	kit.block(Vector3(c.x + 5.6, 0, c.z - 14.0), Vector3(c.x + 8.0, 3.0, c.z - 11.0), "gym_floor")
	kit.block(Vector3(c.x + 3.2, 0, c.z - 14.0), Vector3(c.x + 5.6, 1.5, c.z - 11.5), "wood")
	kit.block(Vector3(c.x + 12.0, 0.04, c.z - 18.0), Vector3(c.x + 18.0, 0.34, c.z - 8.0), "mat_red")
	wb.info.sand.append(AABB(Vector3(c.x + 12.0, -1.0, c.z - 18.0), Vector3(6.0, 3.0, 10.0)))
	# Barras bajas de precisión (0,5 m) y pilares de madera
	for k in 4:
		var p := Vector3(c.x - 6.0 + k * 2.2, 0, c.z - 16.0)
		kit.box(p + Vector3(0, 0.6 + k * 0.3, 0), Vector3(0.6, 1.2 + k * 0.6, 0.6), "wood")
	label("PARKOUR LAB", Vector3(c.x - 4.0, 4.0, c.z + 0.6), 70, Color(0.75, 0.6, 1.0), 0.0)

## Calle de SLIDE: tres vigas con el paso libre por debajo a ~1 m; corriendo hacia ellas el atleta
## se desliza solo por debajo (sentado, una pierna por delante) y se levanta corriendo.
func _academy_slide(c: Vector3) -> void:
	var zs := []
	for k in 3:
		var z := c.z - 3.0 - k * 6.0
		zs.append(z)
		kit.box(Vector3(c.x, 1.32, z), Vector3(3.4, 0.5, 0.3), "purple" if k % 2 == 0 else "gym_floor")
		for sx in [-1.78, 1.78]:
			kit.box(Vector3(c.x + sx, 0.75, z), Vector3(0.14, 1.5, 0.3), "steel")
	kit.block(Vector3(c.x - 1.6, 0.04, c.z - 17.0), Vector3(c.x + 1.6, 0.06, c.z + 1.0), "mat_blue")
	wb.info["slide_lane"] = {"start": Vector3(c.x, 0.1, c.z + 4.5), "end": Vector3(c.x, 0.1, zs[2] - 2.5)}
	label("SLIDE", Vector3(c.x, 2.4, c.z + 0.5), 70, Color(0.75, 0.6, 1.0), 0.0)

## Entreplanta de 4 m a lo largo de la pared oeste con escalera, barandilla y gradas.
func _academy_mezzanine(o: Vector3) -> void:
	var y := 4.0
	kit.block(Vector3(-170.0, y - 0.3, -146.0) + o, Vector3(-166.5, y, -94.5) + o, "concrete_d")
	for z in range(-144, -96, 8):
		kit.box(Vector3(-166.8, (y - 0.3) * 0.5, z) + o, Vector3(0.3, y - 0.3, 0.3), "steel")
	kit.stairs(Vector3(-168.2, 0, -84.5) + o, Vector3(0, 0, -1), 10.0, y, 2.4, "steel")
	kit.box(Vector3(-166.55, y + 0.5, -121.0) + o, Vector3(0.05, 1.0, 50.0), "glass_w", 0.0, true)

## PUNTO DE ENCUENTRO (franja norte, entre la Academia y el borde del mundo): plaza circular con
## fuente de dos alturas (0,5 · 1,1 m), bancos, anillo de árboles, muretes medidos para calentar
## (0,6 · 1,0 m) y un gran plano de distritos. Se llega por la calle principal de Neon.
func _meeting_point(c: Vector3) -> void:
	paint(c.x - 24.0, c.z - 24.0, c.x + 24.0, c.z + 24.0, "brutal_w")
	paint(-45.0, c.z + 24.0, -35.0, NORTH_Z, "wet_asphalt")          # calle de Neon hasta la plaza
	# Fuente: vaso de 0,5 m y pila central de 1,1 m (se sube con un step y un salto)
	kit.block(c + Vector3(-5.0, 0, -5.0), c + Vector3(5.0, 0.5, 5.0), "brutal")
	kit.block(c + Vector3(-1.4, 0, -1.4), c + Vector3(1.4, 1.1, 1.4), "brutal_d")
	kit.box(c + Vector3(0, 0.52, 0), Vector3(9.0, 0.04, 9.0), "glass", 0.0, false)   # lámina de agua
	# Anillo de bancos y árboles
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		wb.bench(c + d * 9.0 + Vector3(0, 0.02, 0), rad_to_deg(a) + 90.0)
		wb.tree(c + d * 15.0, "palm" if k % 2 == 0 else "pine", rng.randf_range(0.95, 1.2))
		lamp(c + d * 12.0, rad_to_deg(a))
	# Muretes de calentamiento: precisiones y vaults a un lado de la plaza
	for i in 5:
		var h: float = [0.6, 1.0, 0.6, 1.0, 0.6][i]
		kit.block(c + Vector3(16.0, 0, -8.0 + i * 3.5), c + Vector3(20.0, h, -7.6 + i * 3.5), "brutal")
	# Plano de distritos (panel) con los nombres de cada zona
	kit.box(c + Vector3(-18.0, 1.6, 0), Vector3(0.3, 3.2, 7.0), "steel", 0.0, true)
	var names := [["ORIGINS", Color(0.9, 0.82, 0.66)], ["NEON DISTRICT", Color(1.0, 0.3, 0.75)], ["SKYLINE", Color(1.0, 0.75, 0.4)],
		["ACADEMY", Color(0.62, 0.42, 1.0)], ["URBAN CITY", Color(0.85, 0.9, 1.0)], ["COAST", Color(0.4, 0.85, 1.0)]]
	for i in names.size():
		label(names[i][0], c + Vector3(-17.8, 2.9 - i * 0.42, 0), 36, names[i][1], 90.0)
	label("PUNTO DE ENCUENTRO", c + Vector3(0, 4.2, -6.0), 130, Color(1.0, 0.85, 0.55), 0.0)
	wb.info.spawns["meeting"] = [c + Vector3(0, 0.1, 20.5), Vector3.FORWARD]

# ------------------------------------------------------------------ fondo y rótulos

func _labels() -> void:
	for l in labels:
		var lb := Label3D.new()
		lb.text = l[0]
		lb.font_size = l[2]
		lb.pixel_size = 0.01
		lb.modulate = l[3]
		lb.outline_size = 18
		lb.outline_modulate = Color(0, 0, 0, 0.55)
		lb.position = l[1]
		lb.rotation_degrees = Vector3(0, l[4], 0)
		lb.double_sided = true
		lb.shaded = false
		lb.visibility_range_end = 260.0
		if (l[1] as Vector3).y < 0.2:
			lb.rotation_degrees = Vector3(-90, l[4], 0)     # pintado en el suelo
			lb.modulate.a = 0.55
			lb.outline_size = 0
		kit.root.add_child(lb)
