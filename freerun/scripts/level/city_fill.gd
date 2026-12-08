class_name CityFill
extends RefCounted
## RELLENO URBANO: convierte los descampados que quedaban entre barrios en ciudad de verdad.
##   · Barrio oeste (x −168..−113, z −76..45, alrededor del gimnasio): manzanas compactas de
##     edificios de 2 a 7 plantas pegados (medianeras sin rendijas), bajos comerciales con
##     escaparate y toldo, balcones, escaleras de incendios, escalones de azotea a azotea.
##     Aceras, farolas, árboles, coches aparcados, bancos, papeleras y un parque de barras.
##   · Polígono industrial: naves nuevas en los huecos de asfalto, muelles, palés y barreras.
##   · Neón y calles del norte: mobiliario urbano y marcos de barras donde había plaza vacía.
## Nada se pisa con lo que ya existe: cada pieza se comprueba contra las colisiones del mundo
## (rejilla de 8 m) y se respetan las rutas y puntos que usa el juego.

const CELL := 8.0
const FACADES := ["facade_mint", "facade_coral", "facade_sky", "facade_lemon", "facade_p", "stucco_w", "facade_mint", "facade_coral"]
const NEONS := ["neon_pink", "neon_cyan", "neon_violet", "neon_amber"]
const AWNINGS := ["cont_r", "cont_g", "cont_b", "metal_y", "terracotta"]
const CARS := ["cont_r", "cont_b", "cont_w", "metal", "cont_g", "mat_grey"]

var wb: WorldBuilder
var kit: WorldKit
var rng := RandomNumberGenerator.new()
var grid := {}                 # Vector2i -> Array[Rect2] (huellas ocupadas)
var keep: Array = []           # [Vector2 centro, radio]: puntos de ruta y apariciones
var buildings := 0
var props := 0
var bars := 0

func build(w: WorldBuilder, solids: Array, stairs: Array = []) -> void:
	wb = w
	kit = w.kit
	rng.seed = 2207
	for s: AABB in solids:
		if s.end.y <= 0.06 or s.position.y > 40.0 or s.size.x > 150.0 or s.size.z > 150.0:
			continue
		_occupy(Rect2(s.position.x, s.position.z, s.size.x, s.size.z))
	# Escaleras y rampas (sus peldaños no tienen colisión propia): huella + 2 m de acceso
	for r in stairs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var hw: float = float(r[2]) * 0.5 + 0.3
		var d := Vector3(b.x - a.x, 0, b.z - a.z)
		if d.length() < 0.1:
			continue
		var u := d.normalized()
		var p0 := a - u * 2.0
		var p1 := b + u * 2.0
		var side := Vector3(u.z, 0, -u.x) * hw
		var xs := [p0.x + side.x, p0.x - side.x, p1.x + side.x, p1.x - side.x]
		var zs := [p0.z + side.z, p0.z - side.z, p1.z + side.z, p1.z - side.z]
		_occupy(Rect2(xs.min(), zs.min(), xs.max() - xs.min(), zs.max() - zs.min()))
	for k in w.info.spawns:
		var sp: Vector3 = w.info.spawns[k][0]
		keep.append([Vector2(sp.x, sp.z), 6.0])
	# Puntos y pasillos que usan las rutas (entradas a los distritos, gimnasio, polígono)
	for p in [[-127.5, -192.0, 9.0], [-40.0, -192.0, 9.0], [9.5, -192.0, 9.0], [-130.0, -15.0, 8.0],
			[-125.0, -22.0, 5.0], [-100.0, -22.0, 5.0], [-30.0, -66.0, 6.0], [-30.0, -78.0, 6.0],
			[-30.0, -90.0, 5.0], [20.0, -100.0, 4.0], [98.0, -100.0, 5.0], [10.0, -80.0, 7.0],
			[-40.0, -100.0, 4.0], [0.0, -60.0, 6.0], [40.0, -80.0, 5.0]]:
		keep.append([Vector2(p[0], p[1]), p[2]])
	_freeway()
	_west_quarter()
	_industrial_fill()
	_yard()
	_avenue_lights()
	_dress(Rect2(-83, -422, 86, 230), 70)          # Neón
	_dress(Rect2(-168, -422, 80, 230), 40)         # Origins
	_dress(Rect2(-44, -140, 140, 60), 50)          # polígono

# ------------------------------------------------------------------ ocupación

func _cells(r: Rect2) -> Array:
	var out := []
	for cx in range(int(floor(r.position.x / CELL)), int(floor(r.end.x / CELL)) + 1):
		for cz in range(int(floor(r.position.y / CELL)), int(floor(r.end.y / CELL)) + 1):
			out.append(Vector2i(cx, cz))
	return out

func _occupy(r: Rect2) -> void:
	for c in _cells(r):
		if not grid.has(c):
			grid[c] = []
		grid[c].append(r)

func _free(r: Rect2, margin := 0.5) -> bool:
	var g := r.grow(margin)
	for kp in keep:
		var c: Vector2 = kp[0]
		var q := Vector2(clampf(c.x, g.position.x, g.end.x), clampf(c.y, g.position.y, g.end.y))
		if q.distance_to(c) < kp[1]:
			return false
	for c in _cells(g):
		for o: Rect2 in grid.get(c, []):
			if g.intersects(o):
				return false
	return true

## Coloca si cabe: comprueba la huella, la ocupa y devuelve true.
func _claim(r: Rect2, margin := 0.5) -> bool:
	if not _free(r, margin):
		return false
	_occupy(r)
	return true

# ------------------------------------------------------------------ autopista elevada

const FW_Z := -177.5        # eje (mediana de la Avenida Norte)
const FW_Y := 7.0           # cota del tablero
const FW_X0 := -112.0       # tramo elevado; rampas de 45 m a cada lado
const FW_X1 := 44.0

## Autopista elevada sobre la Avenida Norte: tablero de 11 m a 7 m de altura sobre pilas en la
## mediana, rampas de acceso de 45 m en los dos extremos (se sube corriendo), New Jersey a los
## lados, coches parados, farolas y pórticos de señalización. Por debajo se cruza la avenida.
func _freeway() -> void:
	var hw := 5.5
	# Los árboles de la mediana bajo el tablero y las rampas se quitan
	var keep_trees := []
	for t in wb.trees:
		var tp: Vector3 = t[0]
		if not (absf(tp.z - FW_Z) < 2.0 and tp.x > FW_X0 - 50.0 and tp.x < FW_X1 + 50.0):
			keep_trees.append(t)
	wb.trees = keep_trees
	# Tablero y pretiles
	kit.block(Vector3(FW_X0, FW_Y - 0.8, FW_Z - hw), Vector3(FW_X1, FW_Y, FW_Z + hw), "asphalt")
	for sd: float in [-1.0, 1.0]:
		var zb := FW_Z + sd * (hw - 0.22)
		kit.box(Vector3((FW_X0 + FW_X1) * 0.5, FW_Y + 0.45, zb), Vector3(FW_X1 - FW_X0, 0.9, 0.44), "concrete")
		kit.box(Vector3((FW_X0 + FW_X1) * 0.5, FW_Y - 0.4, FW_Z + sd * (hw + 0.05)), Vector3(FW_X1 - FW_X0, 0.8, 0.1), "metal_y", 0.0, false)
	# Marcas viales: discontinua central y líneas de borde
	var x := FW_X0 + 2.0
	while x < FW_X1 - 3.0:
		kit.box(Vector3(x + 1.5, FW_Y + 0.012, FW_Z), Vector3(3.0, 0.02, 0.18), "stucco_w", 0.0, false)
		x += 7.0
	for sd: float in [-1.0, 1.0]:
		kit.box(Vector3((FW_X0 + FW_X1) * 0.5, FW_Y + 0.012, FW_Z + sd * (hw - 0.75)), Vector3(FW_X1 - FW_X0, 0.02, 0.14), "metal_y", 0.0, false)
	# Rampas de acceso (ancho 9 m)
	var ramps := [[Vector3(FW_X0 - 45.0, 0.0, FW_Z), Vector3(FW_X0, FW_Y, FW_Z)], [Vector3(FW_X1 + 45.0, 0.0, FW_Z), Vector3(FW_X1, FW_Y, FW_Z)]]
	for r in ramps:
		kit.ramp(r[0], r[1], 9.0, "asphalt", 0.6)
	# Pilas en los huecos de la mediana (cada 14 m), con dintel bajo el tablero
	var px := -160.0 + 11.5
	while px < 95.0:
		var top := FW_Y - 0.8
		if px < FW_X0:
			top = FW_Y * (px - (FW_X0 - 45.0)) / 45.0 - 0.6
		elif px > FW_X1:
			top = FW_Y * ((FW_X1 + 45.0) - px) / 45.0 - 0.6
		if top > 2.4:
			var visual_only := px < FW_X0 or px > FW_X1
			kit.box(Vector3(px, top * 0.5, FW_Z), Vector3(1.4, top, 1.4), "concrete_d", 0.0, not visual_only)
			if visual_only:
				kit.collider(Vector3(px, top * 0.5, FW_Z), Vector3(1.4, top, 1.4))
			else:
				kit.box(Vector3(px, top - 0.3, FW_Z), Vector3(1.6, 0.6, 2.0 * hw - 1.0), "concrete_d")
			_occupy(Rect2(px - 0.7, FW_Z - 0.7, 1.4, 1.4))
		px += 14.0
	# Coches parados en los carriles (obstáculos para vaults y kongs)
	for i in 7:
		var cx := FW_X0 + 12.0 + i * 21.0 + rng.randf_range(-3.0, 3.0)
		var cz := FW_Z + (2.4 if i % 2 == 0 else -2.4)
		_car(Vector3(cx, FW_Y, cz), 90.0, CARS[rng.randi_range(0, CARS.size() - 1)])
	# Farolas sobre el pretil
	x = FW_X0 + 6.0
	var k := 0
	while x < FW_X1:
		var sd := 1.0 if k % 2 == 0 else -1.0
		wb.street_lamp(Vector3(x, FW_Y + 0.9, FW_Z + sd * (hw - 0.22)), 0.0 if sd > 0.0 else 180.0)
		x += 18.0
		k += 1
	# Pórticos de señalización (postes con colisión, panel visual)
	for gx: float in [-70.0, 12.0]:
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(gx, FW_Y + 3.2, FW_Z + sd * (hw - 0.22)), Vector3(0.35, 6.4, 0.35), "steel")
		kit.box(Vector3(gx, FW_Y + 6.2, FW_Z), Vector3(0.4, 0.4, 2.0 * hw), "steel", 0.0, false)
		for sd: float in [-1.0, 1.0]:
			kit.box(Vector3(gx + 0.25, FW_Y + 5.4, FW_Z + sd * 2.5), Vector3(0.08, 1.4, 3.8), "cont_g", 0.0, false)
			kit.box(Vector3(gx + 0.3, FW_Y + 5.4, FW_Z + sd * 2.5), Vector3(0.02, 0.1, 3.0), "stucco_w", 0.0, false)

# ------------------------------------------------------------------ barrio oeste

func _west_quarter() -> void:
	# Calzada y aceras del barrio (sobre el césped, a ras para no trabar la carrera)
	kit.block(Vector3(-170, 0, -80), Vector3(-110.6, 0.015, -36.2), "asphalt")
	kit.block(Vector3(-170, 0, 6.2), Vector3(-110.6, 0.015, 50), "asphalt")
	kit.block(Vector3(-170, 0, -36.2), Vector3(-151.2, 0.015, 6.2), "asphalt")
	# Manzanas (calles de 8 m entre ellas; la calle x −140 cruza el barrio de norte a sur)
	_block(-166.0, -74.0, -144.0, -43.0)
	# Aparcamiento de varias plantas (manzana entera) y gasolinera en la esquina del sur
	kit.block(Vector3(-138.4, 0, -76.4), Vector3(-112.6, 0.03, -40.6), "sidewalk")
	_parking(Rect2(-136.0, -73.0, 21.0, 28.0))
	_block(-166.0, -32.0, -155.0, 2.0)
	kit.block(Vector3(-168.4, 0, 10.6), Vector3(-141.6, 0.03, 31.0), "sidewalk")
	_gas_station(Rect2(-166.0, 13.0, 22.0, 16.0))
	_block(-166.0, 33.0, -144.0, 44.0)
	_plaza(-136.0, 13.0, -115.0, 44.0)

## Manzana compacta: parcelas de 7 a 12 m de fachada, una o dos filas, edificios pegados.
func _block(x0: float, z0: float, x1: float, z1: float) -> void:
	kit.block(Vector3(x0 - 2.4, 0, z0 - 2.4), Vector3(x1 + 2.4, 0.03, z1 + 2.4), "sidewalk")
	var xs: Array = [x0]
	while x1 - xs.back() > 13.0:
		xs.append(xs.back() + rng.randf_range(7.0, 11.0))
	xs.append(x1)
	var zs: Array = [z0, z1] if z1 - z0 < 20.0 else [z0, (z0 + z1) * 0.5 + rng.randf_range(-2.0, 2.0), z1]
	var roofs := []
	# Primero se mira qué parcelas están libres (contra lo que ya había), luego se construye
	var ok := {}
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			ok[Vector2i(i, j)] = _free(Rect2(xs[i], zs[j], xs[i + 1] - xs[i], zs[j + 1] - zs[j]), 0.3)
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var lx0: float = xs[i]
			var lx1: float = xs[i + 1]
			var lz0: float = zs[j]
			var lz1: float = zs[j + 1]
			var r := Rect2(lx0, lz0, lx1 - lx0, lz1 - lz0)
			if not ok[Vector2i(i, j)]:
				_pocket_plaza(r)
				continue
			var floors: int = [2, 3, 3, 4, 4, 5, 6, 7][rng.randi_range(0, 7)]
			var h := 3.0 * floors + 0.4
			var fac: String = FACADES[rng.randi_range(0, FACADES.size() - 1)]
			wb.building(lx0, lz0, lx1, lz1, h, fac, {"roof": "terracotta" if floors <= 2 else "concrete", "props": floors >= 4})
			_occupy(r)
			buildings += 1
			roofs.append([lx0, lz0, lx1, lz1, h])
			# Fachadas a la calle: las que tocan el borde de la manzana
			var sides := []
			if is_equal_approx(lz0, z0): sides.append(Vector3.FORWARD)
			if is_equal_approx(lz1, z1): sides.append(Vector3.BACK)
			if is_equal_approx(lx0, x0): sides.append(Vector3.LEFT)
			if is_equal_approx(lx1, x1): sides.append(Vector3.RIGHT)
			for out: Vector3 in sides:
				_dress_facade(lx0, lz0, lx1, lz1, h, floors, out)
			_deco_trim(lx0, lz0, lx1, lz1, h, floors, sides)
			# Escalera de incendios en las fachadas laterales altas
			if floors >= 3 and lz1 - lz0 >= 9.0:
				if Vector3.LEFT in sides:
					wb.fire_escape_x(lx0, lz0 + 0.8, lz1 - 0.8, h, -1.0, 3.0)
					_occupy(Rect2(lx0 - 3.2, lz0, 3.2, lz1 - lz0))
				elif Vector3.RIGHT in sides:
					wb.fire_escape_x(lx1, lz0 + 0.8, lz1 - 0.8, h, 1.0, 3.0)
					_occupy(Rect2(lx1, lz0, 3.2, lz1 - lz0))
	wb.roof_steps(roofs)
	_street_furniture(x0, z0, x1, z1)

## Bajo comercial (escaparate y toldo pisable a 2,9 m) y balcones en las plantas altas.
func _dress_facade(x0: float, z0: float, x1: float, z1: float, h: float, floors: int, out: Vector3) -> void:
	var along_x := absf(out.z) > 0.5
	var w := (x1 - x0) if along_x else (z1 - z0)
	var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var face := c + Vector3(out.x * (x1 - x0) * 0.5, 0, out.z * (z1 - z0) * 0.5)
	var sz := func(len: float, hgt: float, dep: float) -> Vector3:
		return Vector3(len, hgt, dep) if along_x else Vector3(dep, hgt, len)
	# Escaparate oscuro con marco y puerta
	kit.box(face + out * 0.04 + Vector3(0, 1.35, 0), sz.call(w - 1.6, 2.3, 0.08), "glass", 0.0, false)
	kit.box(face + out * 0.06 + Vector3(0, 2.55, 0), sz.call(w - 1.2, 0.18, 0.12), "concrete_d", 0.0, false)
	# Toldo de lona (se puede aterrizar encima o agarrarse al borde)
	if rng.randf() < 0.75:
		var am: String = AWNINGS[rng.randi_range(0, AWNINGS.size() - 1)]
		kit.box(face + out * 0.65 + Vector3(0, 2.95, 0), sz.call(w - 1.4, 0.08, 1.3), am, 0.0, true)
	# Balcones (uno por planta, en la mitad de la fachada; barandilla baja)
	if floors >= 2 and rng.randf() < 0.8:
		var bw := minf(w * 0.45, 4.0)
		for f in range(1, floors):
			var by := 3.0 * f
			kit.box(face + out * 0.55 + Vector3(0, by - 0.1, 0), sz.call(bw, 0.2, 1.1), "concrete", 0.0, true)
			kit.box(face + out * 1.08 + Vector3(0, by + 0.45, 0), sz.call(bw, 0.7, 0.06), "metal", 0.0, true)

## Aceras: farolas, árboles, bancos, papeleras, bolardos y coches aparcados en la calzada.
func _street_furniture(x0: float, z0: float, x1: float, z1: float) -> void:
	var edges := [[Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3.FORWARD], [Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3.BACK],
		[Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3.LEFT], [Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3.RIGHT]]
	for e in edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var out: Vector3 = e[2]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var n := int(len / 6.0)
		for i in range(1, n):
			var p := a + dir * (len * float(i) / n) + out * 2.1
			var k := i % 4
			if k == 1:
				var yaw := rad_to_deg(atan2(-out.x, -out.z))
				if _claim(Rect2(p.x - 0.3, p.z - 0.3, 0.6, 0.6), 0.2):
					wb.street_lamp(p, yaw + 180.0)
					props += 1
			elif k == 3:
				if _claim(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8), 0.2):
					wb.tree(p, "palm" if rng.randf() < 0.85 else "pine", rng.randf_range(1.0, 1.4))
			elif k == 2 and rng.randf() < 0.6:
				var q := p - out * 0.6
				var yaw2 := 90.0 if absf(out.x) > 0.5 else 0.0
				if _claim(Rect2(q.x - 1.0, q.z - 1.0, 2.0, 2.0), 0.1):
					wb.bench(q, yaw2)
					props += 1
			# Coches aparcados en la calzada, en línea con la acera
			if i % 2 == 0 and rng.randf() < 0.55:
				var cp := a + dir * (len * (float(i) + 0.5) / n) + out * 3.9
				var cyaw := 0.0 if absf(out.x) > 0.5 else 90.0
				var cr := Rect2(cp.x - 2.2, cp.z - 2.2, 4.4, 4.4)
				if _claim(cr, 0.3):
					_car(cp, cyaw, CARS[rng.randi_range(0, CARS.size() - 1)])
					props += 1
		# Semáforo en la primera esquina de cada lado
		var tl := a + dir * 0.6 + out * 2.0
		if _claim(Rect2(tl.x - 0.3, tl.z - 0.3, 0.6, 0.6), 0.2):
			_traffic_light(tl, out)
		# Papeleras y bolardos en las esquinas
		for t in [0.04, 0.96]:
			var bp := a.lerp(b, t) + out * 1.6
			if _claim(Rect2(bp.x - 0.3, bp.z - 0.3, 0.6, 0.6), 0.1):
				wb.bollard(bp)
				props += 1

## Plaza de barrio: pavimento, parque de barras en el centro (cuatro barras a 3 m para
## encadenar balanceo y lache), árboles alrededor, bancos y jardineras.
func _plaza(x0: float, z0: float, x1: float, z1: float) -> void:
	kit.block(Vector3(x0 - 2.4, 0, z0 - 2.4), Vector3(x1 + 2.4, 0.03, z1 + 2.4), "plaza")
	var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	_bar_park(c + Vector3(0, 0, -4.5), 4)
	for i in 5:
		var t := float(i) / 4.0
		for x in [x0 + 1.5, x1 - 1.5]:
			var p := Vector3(x, 0.03, lerpf(z0 + 2.0, z1 - 2.0, t))
			if _claim(Rect2(p.x - 0.4, p.z - 0.4, 0.8, 0.8), 0.3):
				wb.tree(p, "palm" if i % 2 == 0 else "pine", rng.randf_range(0.9, 1.15))
	for p in [Vector3(x0 + 4.5, 0, z0 + 4.0), Vector3(x1 - 4.5, 0, z1 - 4.0)]:
		if _claim(Rect2(p.x - 1.6, p.z - 1.6, 3.2, 3.2), 0.5):
			wb.planter(p, Vector3(3.0, 0.8, 3.0))
	for p in [Vector3(x0 + 4.5, 0, z1 - 4.0), Vector3(x1 - 4.5, 0, z0 + 4.0)]:
		if _claim(Rect2(p.x - 1.0, p.z - 1.0, 2.0, 2.0), 0.3):
			wb.bench(p, 90.0)
	_street_furniture(x0, z0, x1, z1)

## Parcela que no cabe (ya hay algo): plazoleta con jardinera y banco si hay sitio.
func _pocket_plaza(r: Rect2) -> void:
	var c := r.get_center()
	if _claim(Rect2(c.x - 1.6, c.y - 1.6, 3.2, 3.2), 0.6):
		wb.planter(Vector3(c.x, 0, c.y), Vector3(3.0, 0.7, 3.0))
		props += 1

## Fila de barras horizontales (2,35 m) separadas 3 m: balanceo, lache de una a otra.
func _bar_park(p: Vector3, n: int) -> void:
	var r := Rect2(p.x - 2.0, p.z - 1.6, 4.0, 3.0 * n + 0.2)
	if not _claim(r, 0.4):
		return
	kit.block(Vector3(r.position.x - 0.6, 0, r.position.y - 0.6), Vector3(r.end.x + 0.6, 0.04, r.end.y + 0.6), "rubber")
	for i in n:
		var z := p.z + 3.0 * i
		_bar(Vector3(p.x - 1.5, 0, z), Vector3(p.x + 1.5, 0, z), 2.35)

func _bar(a: Vector3, b: Vector3, top: float) -> void:
	kit.pipe(a + Vector3.UP * (top - 0.03), b + Vector3.UP * (top - 0.03), 0.03, "steel", true)
	for e in [a, b]:
		kit.box(e + Vector3(0, top * 0.5, 0), Vector3(0.08, top, 0.08), "metal_y", 0.0, true)
	bars += 1
	wb.spot("bar", (a + b) * 0.5)

func _car(p: Vector3, yaw: float, mat: String) -> void:
	kit.box(p + Vector3(0, 0.45, 0), Vector3(1.8, 0.7, 4.2), mat, yaw)
	kit.box(p + Vector3(0, 1.08, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, -0.2), Vector3(1.6, 0.56, 2.2), "glass", yaw, true)
	for s in [-1.0, 1.0]:
		for f in [-1.3, 1.3]:
			var o := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(s * 0.85, 0, f)
			kit.cyl(p + o + Vector3(0, 0.32, 0), 0.32, 0.22, "rubber", false, Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(yaw)), 8)

## Remate art déco: franja de neón bajo la cornisa y, en los altos, una aleta vertical con
## escalones en la fachada principal que sobresale del tejado (sirve para correr por la pared).
func _deco_trim(x0: float, z0: float, x1: float, z1: float, h: float, floors: int, sides: Array) -> void:
	if sides.is_empty():
		return
	var neon: String = NEONS[rng.randi_range(0, NEONS.size() - 1)]
	for out: Vector3 in sides:
		var along_x := absf(out.z) > 0.5
		var w := (x1 - x0) if along_x else (z1 - z0)
		var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var face := c + Vector3(out.x * (x1 - x0) * 0.5, 0, out.z * (z1 - z0) * 0.5)
		var sz := Vector3(w - 0.4, 0.14, 0.06) if along_x else Vector3(0.06, 0.14, w - 0.4)
		kit.box(face + out * 0.05 + Vector3(0, h - 0.65, 0), sz, neon, 0.0, false)
	if floors >= 5 and rng.randf() < 0.7:
		var out: Vector3 = sides[0]
		var along_x := absf(out.z) > 0.5
		var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var face := c + Vector3(out.x * (x1 - x0) * 0.5, 0, out.z * (z1 - z0) * 0.5)
		var top := h + 2.4
		var fsz := Vector3(1.0, top - 3.2, 0.5) if along_x else Vector3(0.5, top - 3.2, 1.0)
		kit.box(face + out * 0.25 + Vector3(0, 3.2 + (top - 3.2) * 0.5, 0), fsz, "stucco_w", 0.0, true)
		kit.box(face + out * 0.52 + Vector3(0, 3.2 + (top - 3.2) * 0.5, 0), Vector3(0.12, top - 3.4, 0.04) if along_x else Vector3(0.04, top - 3.4, 0.12), neon, 0.0, false)
		for i in 3:
			var st := Vector3(1.0 + 0.6 * (2 - i), 0.3, 0.6) if along_x else Vector3(0.6, 0.3, 1.0 + 0.6 * (2 - i))
			kit.box(face + Vector3(0, h + 0.15 + 0.6 * i, 0) - out * 0.3, st, "stucco_w", 0.0, true)

func _traffic_light(p: Vector3, out: Vector3) -> void:
	kit.cyl(p + Vector3(0, 2.4, 0), 0.08, 4.8, "steel", true, Basis(), 6)
	var arm := -out * 2.6
	kit.box(p + Vector3(0, 4.7, 0) + arm * 0.5, Vector3(absf(arm.x) + 0.08, 0.08, absf(arm.z) + 0.08), "steel", 0.0, false)
	var hd := p + Vector3(0, 4.25, 0) + arm
	kit.box(hd, Vector3(0.34, 0.95, 0.34), "rubber", 0.0, false)
	var lights := ["neon_pink", "neon_amber", "neon_cyan"]
	for i in 3:
		kit.box(hd + Vector3(0, 0.3 - 0.3 * i, 0) + out * 0.18, Vector3(0.18, 0.18, 0.18), lights[i], 0.0, false)

## Semáforos en los pasos de cebra de la Avenida Norte.
func _avenue_lights() -> void:
	for cx: float in [-127.0, -40.0, 52.0]:
		for sd: float in [-1.0, 1.0]:
			var p := Vector3(cx + sd * 5.0, 0, -177.5 + sd * 9.6)
			if _claim(Rect2(p.x - 0.3, p.z - 0.3, 0.6, 0.6), 0.2):
				_traffic_light(p, Vector3(0, 0, sd))

## Aparcamiento de tres plantas abierto: forjados a 3,2 / 6,4 / 9,6 m sobre pilares, rampas
## alternas a los lados, antepechos de 1 m (precisiones, saltos de planta a planta) y coches.
func _parking(r: Rect2) -> void:
	_occupy(r.grow(1.0))
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var lh := 3.2
	kit.block(Vector3(x0, 0, z0), Vector3(x1, 0.03, z1), "concrete")
	for k in range(1, 4):
		var y := lh * k
		var east := k % 2 == 1
		# rampa de la planta k-1 a la k por una franja lateral de 4,5 m
		var rx := (x1 - 2.5) if east else (x0 + 2.5)
		var za := z0 + 2.0 if east else z1 - 2.0
		var zb := z0 + 14.0 if east else z1 - 14.0
		kit.ramp(Vector3(rx, y - lh, za), Vector3(rx, y, zb), 4.5, "concrete_d", 0.3)
		# forjado: todo menos la franja de la rampa hasta donde llega
		var sx0 := (x1 - 4.8) if east else x0
		var sx1 := x1 if east else (x0 + 4.8)
		kit.block(Vector3(x0 if east else sx1, y - 0.3, z0), Vector3(sx0 if east else x1, y, z1), "concrete")
		if east:
			kit.block(Vector3(sx0, y - 0.3, zb), Vector3(sx1, y, z1), "concrete")
		else:
			kit.block(Vector3(sx0, y - 0.3, z0), Vector3(sx1, y, zb), "concrete")
		# pilares (hasta la cara de abajo del forjado)
		var xx := x0 + 0.3
		while xx < x1:
			for zz: float in [z0 + 0.3, (z0 + z1) * 0.5, z1 - 0.3]:
				var inside_ramp: bool = (east and xx > sx0 - 0.4 and zz < zb) or (not east and xx < sx1 + 0.4 and zz > zb)
				if not inside_ramp:
					kit.box(Vector3(xx, y - lh + (lh - 0.3) * 0.5, zz), Vector3(0.5, lh - 0.3, 0.5), "concrete_d")
			xx += 6.4
		# antepechos de 1 m en los lados largos (con un hueco de 3 m en el centro)
		for zz: float in [z0 + 0.15, z1 - 0.15]:
			var mid := (x0 + x1) * 0.5
			# sin antepecho sobre el hueco de la rampa
			var px0 := sx1 if (not east and zz > z0 + 1.0) else x0
			var px1 := sx0 if (east and zz < z0 + 1.0) else x1
			kit.block(Vector3(px0, y, zz - 0.15), Vector3(mid - 1.5, y + 1.0, zz + 0.15), "concrete")
			kit.block(Vector3(mid + 1.5, y, zz - 0.15), Vector3(px1, y + 1.0, zz + 0.15), "concrete")
			kit.box(Vector3((x0 + x1) * 0.5, y + 0.6, zz + (0.17 if zz > z0 + 1.0 else -0.17)), Vector3(x1 - x0 - 1.0, 0.08, 0.02), "neon_cyan", 0.0, false)
		# coches aparcados
		for i in 2:
			var cxp := lerpf(x0 + 6.0, x1 - 7.0, float(i))
			_car(Vector3(cxp, y, (z0 + z1) * 0.5 + (2.8 if i == 0 else -2.8)), 0.0, CARS[rng.randi_range(0, CARS.size() - 1)])
	# farolas en la azotea
	for p in [Vector3(x0 + 1.0, lh * 3.0 + 1.0, z0 + 0.15), Vector3(x1 - 1.0, lh * 3.0 + 1.0, z1 - 0.15)]:
		wb.street_lamp(p, 90.0)
	buildings += 1

## Gasolinera: marquesina de 4,6 m sobre pilares, dos islas de surtidores, tienda con neón,
## escalera a su tejado (desde ahí se salta a la marquesina) y tótem de precios.
func _gas_station(r: Rect2) -> void:
	_occupy(r.grow(1.0))
	var x0 := r.position.x
	var z0 := r.position.y
	kit.block(Vector3(x0, 0, z0), Vector3(r.end.x, 0.03, r.end.y), "concrete")
	# marquesina
	var cz := z0 + 5.0
	var cx0 := x0 + 1.0
	var cx1 := x0 + 14.0
	kit.block(Vector3(cx0, 4.1, cz - 4.0), Vector3(cx1, 4.6, cz + 4.0), "stucco_w")
	kit.box(Vector3((cx0 + cx1) * 0.5, 4.35, cz - 4.03), Vector3(cx1 - cx0, 0.12, 0.04), "neon_pink", 0.0, false)
	kit.box(Vector3((cx0 + cx1) * 0.5, 4.35, cz + 4.03), Vector3(cx1 - cx0, 0.12, 0.04), "neon_pink", 0.0, false)
	for px: float in [cx0 + 1.5, cx1 - 1.5]:
		for pz: float in [cz - 2.5, cz + 2.5]:
			kit.box(Vector3(px, 2.05, pz), Vector3(0.4, 4.1, 0.4), "steel")
	# islas de surtidores (bordillo + dos surtidores de 1,6 m)
	for ix: float in [cx0 + 4.5, cx1 - 4.5]:
		kit.block(Vector3(ix - 0.7, 0, cz - 2.0), Vector3(ix + 0.7, 0.25, cz + 2.0), "concrete_d")
		for pz: float in [cz - 1.0, cz + 1.0]:
			kit.box(Vector3(ix, 0.25 + 0.8, pz), Vector3(0.6, 1.6, 0.9), "cont_r")
	# tienda (tejado a 4 m, junto a la marquesina con 1,4 m de hueco)
	var sx0 := cx1 + 1.4
	wb.building(sx0, z0 + 1.0, sx0 + 6.5, z0 + 9.0, 4.0, "facade_mint", {"roof": "concrete", "parapet": false})
	kit.box(Vector3(sx0 - 0.04, 1.3, z0 + 5.0), Vector3(0.08, 2.2, 6.0), "glass", 0.0, false)
	kit.box(Vector3(sx0 - 0.06, 3.3, z0 + 5.0), Vector3(0.06, 0.25, 7.0), "neon_cyan", 0.0, false)
	kit.stairs(Vector3(sx0 + 3.25, 0, z0 + 9.0 + 4.8), Vector3(0, 0, -1), 4.8, 4.0, 1.8, "metal_y")
	# tótem de precios
	var tp := Vector3(x0 + 0.8, 0, z0 + 13.5)
	kit.box(tp + Vector3(0, 2.5, 0), Vector3(0.3, 5.0, 0.3), "steel", 0.0, true)
	kit.box(tp + Vector3(0, 5.6, 0), Vector3(0.3, 2.0, 2.2), "cont_b", 0.0, false)
	kit.box(tp + Vector3(0.17, 6.2, 0), Vector3(0.02, 0.5, 1.8), "neon_amber", 0.0, false)
	buildings += 1

# ------------------------------------------------------------------ polígono

## Naves nuevas en los huecos de asfalto del polígono (z −138..−84), con muelle de carga y
## escalera a la cubierta.
func _industrial_fill() -> void:
	var tries := 0
	var placed := 0
	while tries < 900 and placed < 11:
		tries += 1
		var w := rng.randf_range(9.0, 18.0)
		var d := rng.randf_range(7.0, 12.0)
		var x := rng.randf_range(-42.0, 90.0 - w)
		var z := rng.randf_range(-139.0, -84.0 - d)
		var r := Rect2(x, z, w, d)
		if not _free(r, 2.6):
			continue
		_occupy(r.grow(2.0))
		var h := rng.randf_range(6.5, 10.0)
		wb.building(x, z, x + w, z + d, h, "metal", {"roof": "metal", "parapet_mat": "metal"})
		kit.stairs(Vector3(x + w + 0.95, 0, z + d - 0.6), Vector3(0, 0, -1), d - 1.2, h, 1.8, "metal_y")
		# Portón y muelle de carga (1,2 m) en la fachada sur
		kit.box(Vector3(x + w * 0.4, 1.9, z + d + 0.04), Vector3(4.0, 3.8, 0.08), "metal_r", 0.0, false)
		kit.block(Vector3(x + 1.0, 0, z + d), Vector3(x + w * 0.4 + 2.4, 1.2, z + d + 1.6), "concrete")
		buildings += 1
		placed += 1

## Patio del polígono junto a la calle (z −100..−84): talleres bajos (4,5-6 m, tejado pisable
## desde un contenedor o un camión) y camiones aparcados (remolque de 2,8 m para kong y subir).
func _yard() -> void:
	var placed := 0
	for z in [-97.0, -91.0]:
		var x := -42.0
		while x < 92.0:
			var w := rng.randf_range(8.0, 12.0)
			var r := Rect2(x - 1.9, z, w + 1.9, 6.5)
			if placed < 7 and _free(r, 1.6):
				_occupy(r.grow(1.0))
				var h := rng.randf_range(4.4, 6.2)
				wb.building(x, z, x + w, z + 6.5, h, "brick" if rng.randf() < 0.5 else "concrete", {"roof": "metal", "parapet": false})
				kit.box(Vector3(x + w * 0.5, 1.6, z + 6.54), Vector3(3.2, 3.2, 0.08), "metal_r", 0.0, false)
				kit.stairs(Vector3(x - 0.95, 0, z + 6.2), Vector3(0, 0, -1), 5.9, h, 1.8, "metal_y")
				kit.box(Vector3(x + w * 0.5, 3.45, z + 7.2), Vector3(w - 1.0, 0.08, 1.4), AWNINGS[rng.randi_range(0, 3)], 0.0, true)
				buildings += 1
				placed += 1
				x += w + 3.5
				continue
			var tr := Rect2(x, z + 1.5, 11.0, 2.6)
			if _free(tr, 1.4):
				_occupy(tr)
				_truck(Vector3(x + 5.5, 0, z + 2.8), ["cont_b", "cont_r", "cont_w", "cont_g"][rng.randi_range(0, 3)])
				props += 1
				x += 14.0
				continue
			x += 2.0

## Camión: cabina de 2,6 m y remolque de 2,8 m de alto sobre ruedas (orientado en x).
func _truck(c: Vector3, mat: String) -> void:
	kit.box(c + Vector3(-1.2, 1.9, 0), Vector3(8.0, 2.6, 2.5), mat)
	kit.box(c + Vector3(-1.2, 0.35, 0), Vector3(7.6, 0.3, 1.8), "metal", 0.0, false)
	kit.box(c + Vector3(4.1, 1.3, 0), Vector3(2.0, 2.6, 2.4), "metal_y")
	kit.box(c + Vector3(5.12, 1.75, 0), Vector3(0.06, 1.0, 2.0), "glass", 0.0, false)
	for xo in [-4.0, -2.8, 3.8]:
		for zs in [-1.0, 1.0]:
			kit.cyl(c + Vector3(xo, 0.45, zs * 1.05), 0.45, 0.3, "rubber", false, Basis(Vector3.RIGHT, PI * 0.5), 8)

# ------------------------------------------------------------------ mobiliario disperso

## Llena huecos libres con mobiliario de parkour: bancos, jardineras, barreras, cajas de palés,
## kioscos y marcos de barras. Sólo donde no hay nada a menos de 1,5 m.
func _dress(area: Rect2, count: int) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 30:
		tries += 1
		var p := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		var roll := rng.randf()
		var yaw := 90.0 if rng.randf() < 0.5 else 0.0
		var ext := Vector2(2.2, 1.0) if yaw == 0.0 else Vector2(1.0, 2.2)
		if roll < 0.18:
			if _claim(Rect2(p.x - ext.x, p.z - ext.y, ext.x * 2.0, ext.y * 2.0), 1.5):
				wb.bench(p, yaw)
				placed += 1
		elif roll < 0.34:
			if _claim(Rect2(p.x - 1.7, p.z - 1.7, 3.4, 3.4), 1.5):
				wb.planter(p, Vector3(3.0, rng.randf_range(0.6, 1.1), 3.0))
				placed += 1
		elif roll < 0.48:
			# Barrera de obra (1 m): pasavallas y precisiones
			if _claim(Rect2(p.x - ext.x * 1.4, p.z - ext.y * 1.4, ext.x * 2.8, ext.y * 2.8), 1.5):
				var d := Vector3(2.8, 0, 0) if yaw == 0.0 else Vector3(0, 0, 2.8)
				wb.railing(p - d, p + d, "metal_y")
				placed += 1
		elif roll < 0.62:
			# Palés apilados / caja de 1,2 m (kong y vault)
			if _claim(Rect2(p.x - 1.0, p.z - 1.0, 2.0, 2.0), 1.5):
				kit.box(p + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.4), "wood", yaw)
				placed += 1
		elif roll < 0.74:
			# Kiosco: caja de 2,6 m con tejadillo pisable
			if _claim(Rect2(p.x - 1.8, p.z - 1.8, 3.6, 3.6), 2.6):
				kit.box(p + Vector3(0, 1.25, 0), Vector3(2.4, 2.5, 2.4), "cont_g", yaw)
				kit.box(p + Vector3(0, 2.6, 0), Vector3(3.4, 0.14, 3.4), "metal", yaw)
				kit.box(p + Vector3(0, 1.2, 1.22), Vector3(1.8, 0.9, 0.06), "glass", 0.0, false)
				placed += 1
		elif roll < 0.86:
			# Marco de barra (2,35 m) para balanceo
			var a := p - (Vector3(1.5, 0, 0) if yaw == 0.0 else Vector3(0, 0, 1.5))
			var b := p + (Vector3(1.5, 0, 0) if yaw == 0.0 else Vector3(0, 0, 1.5))
			if _claim(Rect2(p.x - ext.x, p.z - ext.y, ext.x * 2.0, ext.y * 2.0), 2.0):
				_bar(a, b, 2.35)
				placed += 1
		else:
			if _claim(Rect2(p.x - 0.5, p.z - 0.5, 1.0, 1.0), 1.5):
				kit.box(p + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 0.8), "cont_g")
				placed += 1
	props += placed
