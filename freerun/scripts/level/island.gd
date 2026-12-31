class_name IslandBuilder
extends RefCounted
## GEOGRAFÍA DE LA ISLA: una isla compacta y ovalada con la ciudad repartida alrededor de la
## rotonda de la Corona (WorldLayout coloca cada distrito). Este constructor hace la parte que une
## la ciudad con el territorio, en coordenadas finales:
##   · Costa: contorno ovalado calculado alrededor de los distritos, con cabos, calas, playas y
##     tramos de roca; donde la ciudad da al mar (puerto, azoteas, calas del este, playa oeste,
##     faro) la costa se ciñe a ella.
##   · Terreno: rejilla de alturas con prados, dunas, costa alta y colinas; fondo marino que se
##     hunde mar adentro. Colisión exacta de la malla.
##   · Calles: circunvalación curva que sigue la costa y avenidas que salen de la Corona hacia
##     todos los distritos, asentadas en el terreno (lo allanan) con aceras, farolas y mobiliario
##     que se usa para parkour (bancos, muretes, barandillas, coches, marquesinas).
##   · Parkour natural: rocas escalonadas en playas y laderas, saltos al agua desde la costa alta,
##     plataformas flotantes, socorristas, troncos, barcos fondeados.
## build_north() construye en coordenadas de diseño el faro, la playa oeste y el muelle largo (se
## colocan con Origins y con el cabo).

const SEA := Rect2(-780.0, -470.0, 1200.0, 940.0)       # mar navegable (colisión invisible en el borde)
const WEST_X := -170.0                                    # borde oeste de Origins (diseño)
const BEACH_Z := Vector2(-352.0, -262.0)                  # tramo de la playa oeste (z, diseño)
const BEACH_W := 22.0
const CAPE := Rect2(-206.0, -556.0, 42.0, 41.0)          # cabo del faro (diseño)
const LIGHTHOUSE := Vector3(-188.0, 0.0, -551.5)          # (diseño; pegado al borde norte del cabo: el salto cae al agua honda)
const LH_GALLERY := 18.0
const PIER_Z := -307.0                                    # muelle largo (diseño)
const PIER_END := -240.0
const CROWN_R := WorldLayout.CROWN_R

const ISLE_C := Vector2(-175.0, 0.0)                      # centro del óvalo de la isla
const ISLE_A := 350.0                                     # semiejes del óvalo
const ISLE_B := 292.0
const GRID := Rect2(-620.0, -380.0, 860.0, 760.0)
const CELL := 4.0
const DEEP := -14.0

## Huellas de la ciudad en coordenadas finales [x0, z0, x1, z1]
##   deep: suelo propio con piscinas y canales (el terreno se esconde debajo)
##   level: el terreno hace de suelo a ras (y = 0)
##   flat: bajo una pieza propia (cabo, playa): a ras pero un poco por debajo
const S_E1 := [-170.0, -190.0, 100.5, 50.0]
const S_E2 := [-46.0, 50.0, 100.5, 214.0]
const ORIGINS := [-460.0, -117.5, -375.0, 117.5]
const BEACH := [-482.0, -44.5, -460.0, 45.5]

var wb: WorldBuilder
var kit: WorldKit
var city_solids: Array = []           # piezas de la ciudad ya colocadas (coordenadas finales)
var covered := PackedByteArray()      # vértices de la rejilla con suelo/edificio/agua de la ciudad encima
var rng := RandomNumberGenerator.new()
var rocks := 0
var beach_rect := Rect2()
var boats := 0
var parkour_spots := 0
var coast: PackedVector2Array = []
var coast_type: PackedByteArray = []       # 1 playa, 0 roca, 2 borde de la ciudad
var buckets := {}
var heights: PackedFloat32Array = []
var gnx := 0
var gnz := 0
var foot_deep: Array = []
var foot_level: Array = []
var foot_flat: Array = []
var roads: Array = []                       # {pts: PackedVector2Array, w: float, h: PackedFloat32Array, name}
var road_buckets := {}

func build_north(world: WorldBuilder) -> void:
	wb = world
	kit = wb.kit
	rng.seed = 2601
	_west_beach()
	_cape()
	_beach_pier()
	wb.info["west_beach"] = beach_rect

func build_geography(world: WorldBuilder) -> void:
	wb = world
	kit = wb.kit
	rng.seed = 2602
	_footprints()
	_make_coast()
	_plan_roads()
	_terrain()
	_build_roads()
	_coast_rocks()
	_coast_parkour()
	_hill_parkour()
	_nature()
	_crown_roundabout()
	_boats()
	_limits()
	wb.info["island_rocks"] = rocks
	wb.info["island_sea"] = SEA
	wb.info["island_coast"] = coast
	wb.info["island_roads"] = roads.map(func(r): return r.pts)
	wb.info["island_parkour"] = parkour_spots
	wb.info["lighthouse"] = WorldLayout.to_final(LIGHTHOUSE)
	wb.info["terrain"] = {"grid": GRID, "cell": CELL, "nx": gnx, "nz": gnz, "h": heights}
	wb.info["boats"] = boats
	wb.info["crown"] = WorldLayout.CENTER

func _r2a(r: Rect2) -> Array:
	return [r.position.x, r.position.y, r.end.x, r.end.y]

func _footprints() -> void:
	foot_deep = [S_E1, S_E2, ORIGINS, _r2a(WorldLayout.placed_rect("neon")), _r2a(WorldLayout.placed_rect("skyline"))]
	var c := WorldLayout.CENTER
	var cr := CROWN_R + 3.0
	foot_level = [_r2a(WorldLayout.placed_rect("academy")), _r2a(WorldLayout.placed_rect("meeting")), [c.x - cr, c.z - cr, c.x + cr, c.z + cr]]
	foot_level.append_array(Courses.footprints())      # recorridos de parkour: suelo llano
	foot_level.append_array(Courses.circuit_rects())   # circuitos por tramos: también el interior
	foot_flat = [BEACH, _r2a(WorldLayout.placed_rect("cape")), [100.5, -22.0, 147.0, 22.0]]

# ------------------------------------------------------------------ costa

## Distancia desde el centro de la isla hasta la salida de un rectángulo (crecido `m`) por el rayo `u`.
static func _ray_exit(u: Vector2, r: Array, m: float) -> float:
	var x0: float = r[0] - m - ISLE_C.x
	var x1: float = r[2] + m - ISLE_C.x
	var z0: float = r[1] - m - ISLE_C.y
	var z1: float = r[3] + m - ISLE_C.y
	var tmin := -INF
	var tmax := INF
	for ax in 2:
		var o := 0.0
		var d := u.x if ax == 0 else u.y
		var lo := x0 if ax == 0 else z0
		var hi := x1 if ax == 0 else z1
		if absf(d) < 1e-6:
			if o < lo or o > hi:
				return 0.0
		else:
			var t1 := (lo - o) / d
			var t2 := (hi - o) / d
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return 0.0
	return tmax

## Contorno ovalado: el óvalo base con un trazado irregular (ruido y calas) que nunca entra en la
## ciudad; en los tramos donde la ciudad da al mar, la costa se ciñe a ella.
func _make_coast() -> void:
	var soft := [[ORIGINS, 22.0], [_r2a(WorldLayout.placed_rect("neon")), 42.0], [_r2a(WorldLayout.placed_rect("skyline")), 42.0],
		[_r2a(WorldLayout.placed_rect("academy")), 22.0], [_r2a(WorldLayout.placed_rect("meeting")), 20.0], [S_E1, 38.0], [S_E2, 40.0]]
	var hard := [[BEACH, 4.0], [_r2a(WorldLayout.placed_rect("cape")), 1.0]]
	var east := [[[-170.0, -190.0, 101.5, 50.0], 0.0], [[-46.0, 50.0, 101.0, 212.0], 0.0], [[100.5, -22.0, 151.0, 22.0], 3.0]]
	var n1 := FastNoiseLite.new()
	n1.seed = 31
	n1.frequency = 0.9
	var n2 := FastNoiseLite.new()
	n2.seed = 57
	n2.frequency = 1.6
	var n3 := FastNoiseLite.new()
	n3.seed = 12
	n3.frequency = 1.3
	var N := 400
	var rr := PackedFloat32Array()
	var tt := PackedByteArray()
	rr.resize(N)
	tt.resize(N)
	for i in N:
		var th := TAU * i / N
		var u := Vector2(cos(th), sin(th))
		var ell := 1.0 / sqrt(pow(u.x / ISLE_A, 2) + pow(u.y / ISLE_B, 2))
		var pc := Vector2(cos(th), sin(th)) * 2.0
		var r := ell * (1.0 + 0.055 * n1.get_noise_2d(pc.x, pc.y))
		r -= 34.0 * maxf(n2.get_noise_2d(pc.x, pc.y) - 0.25, 0.0) / 0.75      # calas
		var need := 0.0
		var raw := 0.0
		for sf in soft:
			need = maxf(need, _ray_exit(u, sf[0], sf[1]))
			raw = maxf(raw, _ray_exit(u, sf[0], 0.0))
		var t := 1 if n3.get_noise_2d(pc.x, pc.y) > 0.05 else 0
		r = maxf(r, need)
		# la ciudad da al mar: la costa se ciñe (playa oeste, faro)
		for h in hard:
			var he := _ray_exit(u, h[0], h[1])
			if he > 0.0 and he >= raw:
				r = he
				t = 1 if h_is_beach(u) else 2
		# frente este (puerto, azoteas, calas, playa mediterránea)
		var ex := 0.0
		for e in east:
			ex = maxf(ex, _ray_exit(u, e[0], e[1]))
		if u.x > 0.0 and ex > 0.0 and ISLE_C.x + u.x * ex > 99.0:
			r = ex
			t = 1 if h_is_beach(u) else 2
		rr[i] = r
		tt[i] = t
	# suavizado (los tramos ceñidos a la ciudad no se mueven)
	for it in 3:
		var sm := rr.duplicate()
		for i in N:
			if tt[i] == 2:
				continue
			sm[i] = maxf(rr[i], (rr[(i - 1 + N) % N] + rr[i] * 2.0 + rr[(i + 1) % N]) * 0.25)
		rr = sm
	coast.resize(N)
	coast_type.resize(N)
	for i in N:
		var th := TAU * i / N
		coast[i] = ISLE_C + Vector2(cos(th), sin(th)) * rr[i]
		coast_type[i] = tt[i]
	for i in N:
		var a := coast[i]
		var b := coast[(i + 1) % N]
		for cx in range(int(floor(minf(a.x, b.x) / 24.0)), int(floor(maxf(a.x, b.x) / 24.0)) + 1):
			for cz in range(int(floor(minf(a.y, b.y) / 24.0)), int(floor(maxf(a.y, b.y) / 24.0)) + 1):
				var key := Vector2i(cx, cz)
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(i)

## Playas pegadas a la ciudad: la playa oeste (Origins) y la del este (costa mediterránea).
func h_is_beach(u: Vector2) -> bool:
	var p := ISLE_C + u * 300.0
	return (u.x < -0.9 and absf(p.y) < 60.0) or (u.x > 0.9 and absf(ISLE_C.y + u.y * 300.0) < 30.0)

## Distancia con signo a la costa (positiva en tierra) y peso de playa (0 roca .. 1 playa).
func coast_info(q: Vector2) -> Vector2:
	var inside := Geometry2D.is_point_in_polygon(q, coast)
	var db := 60.0
	var dr := 60.0
	var c := Vector2i(int(floor(q.x / 24.0)), int(floor(q.y / 24.0)))
	var m := coast.size()
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for i in buckets.get(Vector2i(c.x + dx, c.y + dz), []):
				var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, coast[i], coast[(i + 1) % m]))
				if coast_type[i] == 1:
					db = minf(db, d)
				else:
					dr = minf(dr, d)
	var best := minf(minf(db, dr), 48.0)
	return Vector2(best if inside else -best, clampf(0.5 + (dr - db) / 36.0, 0.0, 1.0))

static func _in_rect(q: Vector2, r: Array, inset := 0.0) -> bool:
	return q.x > r[0] + inset and q.x < r[2] - inset and q.y > r[1] + inset and q.y < r[3] - inset

static func _dist_rect(q: Vector2, r: Array) -> float:
	var dx := maxf(maxf(r[0] - q.x, q.x - r[2]), 0.0)
	var dz := maxf(maxf(r[1] - q.y, q.y - r[3]), 0.0)
	return sqrt(dx * dx + dz * dz)

func _dist_foot(q: Vector2) -> float:
	var best := 999.0
	for r in foot_deep + foot_level + foot_flat:
		best = minf(best, _dist_rect(q, r))
	return best

## Altura natural: perfil de playa o de roca según la costa más cercana, a ras de la calle junto a
## la ciudad y colinas lejos de ella.
func _height(q: Vector2, ci: Vector2, hill: FastNoiseLite) -> float:
	var d := ci.x
	var fp := _dist_foot(q)
	var near_city := smoothstep(4.0, 24.0, fp)
	var hn := maxf(hill.get_noise_2d(q.x, q.y), 0.0)
	var hb: float
	var hr: float
	if d < 0.0:
		hb = maxf(-0.9 + d * 0.11 - maxf(0.0, -d - 16.0) * 0.35, WorldBuilder.SEABED_Y)
		hr = maxf(-1.6 + d * 1.6, WorldBuilder.SEABED_Y)
	else:
		hb = minf(-0.9 + d * 0.13, 0.0) + smoothstep(10.0, 30.0, d) * near_city * (0.4 + 3.0 * hn)
		var cliff := (2.5 + 4.0 * (hill.get_noise_2d(q.x * 1.7, q.y * 1.7) * 0.5 + 0.5)) * near_city
		hr = minf(-0.6 + d * 1.3, maxf(cliff, 0.0))
		if d > 6.0:
			hr = maxf(hr, 0.0)
		hr += smoothstep(14.0, 40.0, d) * near_city * 5.0 * hn
	var h := lerpf(hr, hb, ci.y)
	if d >= 47.0:
		h += near_city * smoothstep(20.0, 60.0, fp) * 5.0 * hn
	return h

# ------------------------------------------------------------------ calles (trazado)

## Catmull-Rom por puntos de control: devuelve una polilínea con un punto cada ~4 m.
static func _spline(ctrl: Array, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ctrl.size()
	var segs := n if closed else n - 1
	for i in segs:
		var p0: Vector2 = ctrl[(i - 1 + n) % n] if (closed or i > 0) else ctrl[0]
		var p1: Vector2 = ctrl[i]
		var p2: Vector2 = ctrl[(i + 1) % n]
		var p3: Vector2 = ctrl[(i + 2) % n] if (closed or i + 2 < n) else ctrl[n - 1]
		var steps := maxi(int(p1.distance_to(p2) / 4.0), 1)
		for k in steps:
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	if not closed:
		out.append(ctrl[n - 1])
	return out

## Red de calles: circunvalación que rodea la isla siguiendo la costa (por el norte, el oeste y
## el sur; al este la cierran las calles de Urban City y el puerto) y avenidas desde la Corona.
func _plan_roads() -> void:
	var c := Vector2(WorldLayout.CENTER.x, WorldLayout.CENTER.z)
	var ring := [Vector2(96, -203), Vector2(20, -206), Vector2(-80, -207), Vector2(-160, -203), Vector2(-215, -205),
		Vector2(-262, -268), Vector2(-320, -280), Vector2(-362, -258), Vector2(-366, -180), Vector2(-362, -60),
		Vector2(-362, 60), Vector2(-366, 180), Vector2(-362, 262), Vector2(-320, 272), Vector2(-250, 270),
		Vector2(-180, 262), Vector2(-110, 250), Vector2(-46, 228), Vector2(30, 226), Vector2(92, 228)]
	_add_road("Circunvalación", _spline(ring), 11.0)
	# Avenidas desde la Corona
	_add_road("Avenida de Poniente", _spline([c + Vector2(-CROWN_R, 0), c + Vector2(-60, 2), c + Vector2(-110, -2), Vector2(-362, 0)]), 12.0)
	_add_road("Avenida de Levante", _spline([c + Vector2(CROWN_R, 0), Vector2(-168, 0)]), 12.0)
	_add_road("Avenida de la Academia", _spline([c + Vector2(0, -CROWN_R), c + Vector2(-14, -40), Vector2(-246, -70),
		Vector2(-246, -140), Vector2(-244, -200), Vector2(-228, -205)]), 10.0)
	_add_road("Calle del Puerto Norte", _spline([Vector2(-246, -178), Vector2(-210, -178), Vector2(-172, -178)]), 9.0)
	_add_road("Avenida del Sur", _spline([c + Vector2(0, CROWN_R), c + Vector2(26, 40), Vector2(-178, 125),
		Vector2(-176, 190), Vector2(-182, 258)]), 10.0)
	_add_road("Paseo de las Colinas", _spline([Vector2(-176, 150), Vector2(-130, 140), Vector2(-90, 105), Vector2(-60, 60), Vector2(-48, 48)]), 8.0)

func _add_road(name: String, pts: PackedVector2Array, w: float) -> void:
	var idx := roads.size()
	roads.append({"name": name, "pts": pts, "w": w, "h": PackedFloat32Array()})
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		for cx in range(int(floor((minf(a.x, b.x) - 12.0) / 16.0)), int(floor((maxf(a.x, b.x) + 12.0) / 16.0)) + 1):
			for cz in range(int(floor((minf(a.y, b.y) - 12.0) / 16.0)), int(floor((maxf(a.y, b.y) + 12.0) / 16.0)) + 1):
				var key := Vector2i(cx, cz)
				if not road_buckets.has(key):
					road_buckets[key] = []
				road_buckets[key].append(Vector2i(idx, i))

## Calle más cercana a un punto: [distancia, índice de calle, parámetro a lo largo (en segmentos)].
func _near_road(q: Vector2) -> Array:
	var best := [999.0, -1, 0.0]
	for e: Vector2i in road_buckets.get(Vector2i(int(floor(q.x / 16.0)), int(floor(q.y / 16.0))), []):
		var pts: PackedVector2Array = roads[e.x].pts
		var a := pts[e.y]
		var b := pts[e.y + 1]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		var d := q.distance_to(a + ab * t)
		if d < best[0]:
			best = [d, e.x, e.y + t]
	return best

## Altura de cada calle a lo largo de su trazado: el terreno natural suavizado (sube y baja con
## las colinas, pendientes suaves) y a ras junto a la ciudad.
func _road_profiles(hill: FastNoiseLite) -> void:
	for r in roads:
		var pts: PackedVector2Array = r.pts
		var h := PackedFloat32Array()
		h.resize(pts.size())
		for i in pts.size():
			var q := pts[i]
			var ci := coast_info(q)
			h[i] = maxf(_height(q, ci, hill), 0.0) if ci.x > 4.0 else 0.0
			if _dist_foot(q) < 10.0:
				h[i] = 0.0
		for it in 8:
			var sm := h.duplicate()
			for i in range(1, pts.size() - 1):
				sm[i] = (h[i - 1] + h[i] * 2.0 + h[i + 1]) * 0.25
			h = sm
		h[0] = 0.0 if _dist_foot(pts[0]) < 30.0 else h[0]
		h[pts.size() - 1] = 0.0 if _dist_foot(pts[pts.size() - 1]) < 30.0 else h[pts.size() - 1]
		r.h = h

func _road_h(ri: int, t: float) -> float:
	var h: PackedFloat32Array = roads[ri].h
	var i := clampi(int(floor(t)), 0, h.size() - 1)
	var j := mini(i + 1, h.size() - 1)
	return lerpf(h[i], h[j], t - floor(t))

## Terreno: rejilla de alturas con malla (un solo material) y colisión HeightMap; volúmenes de
## agua del mar donde el fondo queda bajo el nivel del mar; superficie del mar con el color según
## la distancia a la orilla.
func _terrain() -> void:
	gnx = int(GRID.size.x / CELL) + 1
	gnz = int(GRID.size.y / CELL) + 1
	heights.resize(gnx * gnz)
	var dist := PackedFloat32Array()
	dist.resize(gnx * gnz)
	var sand := PackedFloat32Array()
	sand.resize(gnx * gnz)
	var rockw := PackedFloat32Array()
	rockw.resize(gnx * gnz)
	var deep := PackedByteArray()
	deep.resize(gnx * gnz)
	_coverage()
	var hill := FastNoiseLite.new()
	hill.seed = 91
	hill.frequency = 0.012
	_road_profiles(hill)
	for j in gnz:
		for i in gnx:
			var q := Vector2(GRID.position.x + i * CELL, GRID.position.y + j * CELL)
			var k := j * gnx + i
			var ci := coast_info(q)
			dist[k] = ci.x
			var h := _height(q, ci, hill)
			var dflag := 0
			# calles: el terreno se allana bajo la calzada y baja en talud a los lados
			var nr := _near_road(q)
			if nr[1] >= 0:
				var hw: float = roads[nr[1]].w * 0.5 + 2.6
				var rh := _road_h(nr[1], nr[2]) - 0.03
				if nr[0] < hw:
					h = rh
				elif nr[0] < hw + 10.0:
					h = lerpf(rh, h, smoothstep(hw, hw + 10.0, nr[0]))
			for r in foot_deep:
				if _in_rect(q, r, 6.0):
					if covered[k] == 1:
						h = DEEP
						dflag = 1
					else:
						# hueco sin suelo propio dentro del distrito: prado a ras (nunca un foso)
						h = -0.12
						dflag = 2
				elif _in_rect(q, r, -0.5):
					h = minf(h, -0.2)
					dflag = 2
			for r in foot_level:
				if _in_rect(q, r, -1.0):
					h = -0.01
					dflag = maxi(dflag, 2)
			for r in foot_flat:
				if _in_rect(q, r, -0.5):
					h = -0.2
					dflag = maxi(dflag, 2)
			heights[k] = h
			deep[k] = dflag
			var sb := clampf(1.0 - (ci.x - 12.0) / 10.0, 0.0, 1.0)
			var sr := clampf(1.0 - (ci.x + 1.0) / 2.0, 0.0, 1.0) * 0.5
			sand[k] = lerpf(sr, sb, ci.y)
			rockw[k] = lerpf(clampf(1.0 - (ci.x - 8.0) / 8.0, 0.0, 1.0), 0.0, ci.y)
	_deep_under_launches(deep)
	_terrain_collision(_terrain_mesh(sand, rockw, deep))
	_sea_water(deep)
	for lp in wb.launch_points.values():
		if not lp.get("land", false):
			# agua también en la franja pegada al muro (las celdas que tocan la ciudad no la llevan)
			var c: Vector3 = lp.pos
			wb.water(Vector3(c.x - 9.0, DEEP, c.z - 9.0), Vector3(c.x + 9.0, WorldBuilder.SEA_Y, c.z + 9.0))
	_sea_surface(dist, deep)

## Delante de cada salto al mar el fondo cae a pico (no una playa que baja poco a poco): el agua
## es honda justo al pie del muro o de la roca.
func _deep_under_launches(deep: PackedByteArray) -> void:
	for lp in wb.launch_points.values():
		if lp.get("land", false):
			continue
		var c: Vector3 = lp.pos
		var i0 := maxi(int(floor((c.x - 14.0 - GRID.position.x) / CELL)), 0)
		var i1 := mini(int(ceil((c.x + 14.0 - GRID.position.x) / CELL)), gnx - 1)
		var j0 := maxi(int(floor((c.z - 14.0 - GRID.position.y) / CELL)), 0)
		var j1 := mini(int(ceil((c.z + 14.0 - GRID.position.y) / CELL)), gnz - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * gnx + i
				var q := Vector2(GRID.position.x + i * CELL, GRID.position.y + j * CELL)
				if deep[k] == 1 or q.distance_to(Vector2(c.x, c.z)) >= 16.0:
					continue
				# hacia donde se salta, todo lo que queda fuera de la roca/muro (también la franja pegada)
				var outward: bool = lp.has("out") and (q - Vector2(c.x, c.z)).dot(lp.out) > 0.5 and not _on_land_rect(q, 0.0)
				if (deep[k] == 0 and heights[k] < WorldBuilder.SEA_Y) or outward:
					heights[k] = WorldBuilder.SEABED_Y
					deep[k] = 0

func _on_land_rect(q: Vector2, m := 0.5) -> bool:
	for lr in wb.land_rects:
		if q.x > lr[0] - m and q.x < lr[2] + m and q.y > lr[1] - m and q.y < lr[3] + m:
			return true
	return false

func _hk(i: int, j: int) -> float:
	return heights[clampi(j, 0, gnz - 1) * gnx + clampi(i, 0, gnx - 1)]

## Qué vértices de la rejilla quedan bajo el suelo propio de la ciudad (losas, edificios que
## llegan al suelo; al menos una celda hacia dentro, para que el talud del hueco quede tapado) o
## bajo agua de la ciudad (pozas, dársenas). Solo esos se hunden; el resto del distrito es prado.
func _coverage() -> void:
	covered = PackedByteArray()
	covered.resize(gnx * gnz)
	var boxes: Array = []
	for a: AABB in city_solids:
		if a.position.y <= 0.6 and a.end.y >= -0.7 and a.size.x > CELL * 2.0 and a.size.z > CELL * 2.0:
			boxes.append(Rect2(a.position.x + CELL, a.position.z + CELL, a.size.x - CELL * 2.0, a.size.z - CELL * 2.0))
	for w: AABB in wb.info.water:
		boxes.append(Rect2(w.position.x - 1.0, w.position.z - 1.0, w.size.x + 2.0, w.size.z + 2.0))
	for r: Rect2 in boxes:
		var i0 := maxi(int(ceil((r.position.x - GRID.position.x) / CELL)), 0)
		var i1 := mini(int(floor((r.end.x - GRID.position.x) / CELL)), gnx - 1)
		var j0 := maxi(int(ceil((r.position.y - GRID.position.y) / CELL)), 0)
		var j1 := mini(int(floor((r.end.y - GRID.position.y) / CELL)), gnz - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				covered[j * gnx + i] = 1

func _terrain_mesh(sand: PackedFloat32Array, rockw: PackedFloat32Array, deep: PackedByteArray) -> Mesh:
	# Los vértices se comparten desde el principio: con SurfaceTool la lista intermedia llegaba a 55 MB (y otros 36 al crecer), un
	# pico al arrancar que el navegador del móvil no devuelve nunca
	var num := PackedInt32Array()                 # vértice de la rejilla -> su número en la malla (-1: sin usar)
	num.resize(gnx * gnz)
	num.fill(-1)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var tri := PackedInt32Array()
	for j in gnz - 1:
		for i in gnx - 1:
			var k0 := j * gnx + i
			var k3 := k0 + gnx
			if deep[k0] == 1 and deep[k0 + 1] == 1 and deep[k3 + 1] == 1 and deep[k3] == 1:
				continue
			for k: int in [k0, k0 + 1, k3 + 1, k0, k3 + 1, k3]:
				if num[k] < 0:
					var gi := k % gnx
					var gj := k / gnx
					num[k] = vs.size()
					vs.append(Vector3(GRID.position.x + gi * CELL, heights[k], GRID.position.y + gj * CELL))
					ns.append(Vector3(_hk(gi - 1, gj) - _hk(gi + 1, gj), 2.0 * CELL, _hk(gi, gj - 1) - _hk(gi, gj + 1)).normalized())
					cs.append(Color(sand[k], rockw[k], 0.0))
				tri.append(num[k])
	var mi := MeshInstance3D.new()
	mi.name = "IslandTerrain"
	mi.mesh = _malla(vs, ns, cs, tri)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/terrain.gdshader")
	for t in ["grass", "sand", "rock", "dirt"]:
		var tx: Array = WorldKit.world_texture(t)
		if tx[0] != null:
			m.set_shader_parameter(t + "_tex", tx[0])
	m.set_shader_parameter("use_tex", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.add_child(mi)
	return mi.mesh

static func _malla(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, tri: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_INDEX] = tri
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Colisión exacta de la malla del terreno (triángulos; sin las celdas escondidas bajo la ciudad).
func _terrain_collision(mesh: Mesh) -> void:
	var sb := StaticBody3D.new()
	sb.name = "IslandTerrainBody"
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true     # pisable sea cual sea el sentido de los triángulos
	cs.shape = shape
	sb.add_child(cs)
	kit.root.add_child(sb)

## Volúmenes de agua: celdas de la rejilla con fondo bajo el mar (fuera de la ciudad), unidas en
## tiras por filas y las tiras iguales en bloques; más cuatro bloques mar adentro.
func _sea_water(deep: PackedByteArray) -> void:
	var runs := {}           # Vector2i(i0, i1) -> [j0, j1]
	var out: Array = []
	var prev := {}
	for j in gnz - 1:
		var cur := {}
		var i := 0
		while i < gnx - 1:
			if _wet_cell(i, j, deep):
				var i0 := i
				while i < gnx - 1 and _wet_cell(i, j, deep):
					i += 1
				var key := Vector2i(i0, i)
				if prev.has(key):
					cur[key] = prev[key]
					prev.erase(key)
				else:
					cur[key] = j
			else:
				i += 1
		for key in prev:
			out.append([key, prev[key], j])
		prev = cur
	for key in prev:
		out.append([key, prev[key], gnz - 1])
	for o in out:
		var k: Vector2i = o[0]
		var x0 := GRID.position.x + k.x * CELL
		var x1 := GRID.position.x + k.y * CELL
		var z0 := GRID.position.y + int(o[1]) * CELL
		var z1 := GRID.position.y + int(o[2]) * CELL
		wb.water(Vector3(x0, DEEP, z0), Vector3(x1, WorldBuilder.SEA_Y, z1))
	# mar adentro (fuera de la rejilla) y su fondo
	var g := GRID
	for r: Rect2 in [Rect2(SEA.position.x, SEA.position.y, g.position.x - SEA.position.x, SEA.size.y),
			Rect2(g.end.x - CELL, SEA.position.y, SEA.end.x - g.end.x + CELL, SEA.size.y),
			Rect2(g.position.x, SEA.position.y, g.size.x, g.position.y - SEA.position.y),
			Rect2(g.position.x, g.end.y - CELL, g.size.x, SEA.end.y - g.end.y + CELL)]:
		wb.water(Vector3(r.position.x, DEEP, r.position.y), Vector3(r.end.x, WorldBuilder.SEA_Y, r.end.y))
		kit.block(Vector3(r.position.x, WorldBuilder.SEABED_Y - 1.0, r.position.y), Vector3(r.end.x, WorldBuilder.SEABED_Y, r.end.y), "seabed")

func _wet_cell(i: int, j: int, deep: PackedByteArray) -> bool:
	var ks := [j * gnx + i, j * gnx + i + 1, (j + 1) * gnx + i + 1, (j + 1) * gnx + i]
	var lo := 99.0
	for k in ks:
		if deep[k] != 0:
			return false
		lo = minf(lo, heights[k])
	return lo < WorldBuilder.SEA_Y - 0.15

## Superficie del mar: rejilla sobre el agua cercana (color por distancia a la orilla, espuma
## en la línea de costa) y cuatro paños lisos mar adentro.
func _sea_surface(dist: PackedFloat32Array, deep: PackedByteArray) -> void:
	var num := PackedInt32Array()                 # (como el terreno: vértices compartidos desde el principio)
	num.resize(gnx * gnz)
	num.fill(-1)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var tri := PackedInt32Array()
	var y := WorldBuilder.SEA_Y
	var col := func(k: int) -> Color:
		var d := -dist[k]
		var depth := clampf((WorldBuilder.SEA_Y - heights[k]) / 9.0, 0.0, 1.0)
		return Color(maxf(clampf(d / 40.0, 0.0, 1.0), depth * 0.8), clampf(1.0 - absf(d) / 4.0, 0.0, 1.0), 0.0)
	for j in gnz - 1:
		for i in gnx - 1:
			var ks := [j * gnx + i, j * gnx + i + 1, (j + 1) * gnx + i + 1, (j + 1) * gnx + i]
			var dry := true
			var city := false
			for k in ks:
				if heights[k] < y + 0.25:
					dry = false
				if deep[k] == 1:
					city = true
			if dry or city:
				continue
			for t in [0, 1, 2, 0, 2, 3]:
				var k: int = ks[t]
				if num[k] < 0:
					num[k] = vs.size()
					vs.append(Vector3(GRID.position.x + (k % gnx) * CELL, y, GRID.position.y + (k / gnx) * CELL))
					ns.append(Vector3.UP)
					cs.append(col.call(k))
				tri.append(num[k])
	# paños de mar adentro (subdivididos para el oleaje del vértice)
	var g := GRID
	for r: Rect2 in [Rect2(SEA.position.x, SEA.position.y, g.position.x - SEA.position.x, SEA.size.y),
			Rect2(g.end.x, SEA.position.y, SEA.end.x - g.end.x, SEA.size.y),
			Rect2(g.position.x, SEA.position.y, g.size.x, g.position.y - SEA.position.y),
			Rect2(g.position.x, g.end.y, g.size.x, SEA.end.y - g.end.y)]:
		var step := 20.0
		var nx := maxi(int(r.size.x / step), 1)
		var nz := maxi(int(r.size.y / step), 1)
		var sx := r.size.x / nx
		var sz := r.size.y / nz
		for jj in nz:
			for ii in nx:
				var p0 := Vector3(r.position.x + ii * sx, y, r.position.y + jj * sz)
				var quad := [p0, p0 + Vector3(sx, 0, 0), p0 + Vector3(sx, 0, sz), p0 + Vector3(0, 0, sz)]
				var n0 := vs.size()
				for t in 4:
					vs.append(quad[t])
					ns.append(Vector3.UP)
					cs.append(Color(1, 0, 0))
				for t: int in [0, 1, 2, 0, 2, 3]:
					tri.append(n0 + t)
	var mi := MeshInstance3D.new()
	mi.mesh = _malla(vs, ns, cs, tri)
	var m := ShaderMaterial.new()
	m.shader = WorldBuilder.SEA_MAT
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Sea"
	kit.root.add_child(mi)

## Rocas a lo largo de los tramos de roca: unas a ras de agua (se sube a ellas desde el mar) y
## otras grandes que forman la cara del acantilado bajo.
func _coast_rocks() -> void:
	var m := coast.size()
	var t := 0.0
	var i := 0
	while i < m:
		var a := coast[i]
		var b := coast[(i + 1) % m]
		var seg := a.distance_to(b)
		if coast_type[i] == 0 and coast_info(a).y < 0.3 and not _near_city_edge(a):
			while t < seg:
				var q := a.lerp(b, t / maxf(seg, 0.001))
				var tg := (b - a).normalized()
				var out := -Vector2(tg.y, -tg.x)        # hacia el mar (contorno en sentido horario)
				if Geometry2D.is_point_in_polygon(q + out * 3.0, coast):
					out = -out
				var land_h := _sample(q - out * 4.0)
				# cara del acantilado (de la orilla a la altura de la tierra)
				if land_h > 0.6 and rng.randf() < 0.85:
					var sz := Vector3(rng.randf_range(4.0, 7.0), land_h - WorldBuilder.SEABED_Y + 0.3, rng.randf_range(3.5, 6.0))
					var c := q + out * rng.randf_range(-0.5, 1.0)
					kit.rock(Vector3(c.x, land_h + 0.3 - sz.y * 0.5, c.y), sz, "rock_d", rng.randf() * 90.0, true, 0.2)
					rocks += 1
				# bolos a ras de agua
				if rng.randf() < 0.45:
					var c2 := q + out * rng.randf_range(3.0, 8.0)
					var top := WorldBuilder.SEA_Y + rng.randf_range(-0.3, 1.1)
					# a ras de agua no: o asoma (se sube nadando) o queda bien hundida
					if top < WorldBuilder.SEA_Y + 0.1:
						top = WorldBuilder.SEA_Y + 0.1 if top > WorldBuilder.SEA_Y - 0.15 else WorldBuilder.SEA_Y - 0.35
					var sz2 := Vector3(rng.randf_range(2.0, 4.5), top - WorldBuilder.SEABED_Y, rng.randf_range(2.0, 4.0))
					kit.rock(Vector3(c2.x, top - sz2.y * 0.5, c2.y), sz2, "rock_d", rng.randf() * 90.0, true, 0.24)
					rocks += 1
				t += rng.randf_range(4.5, 7.0)
		t = maxf(t - seg, 0.0)
		i += 1

## Tramos de costa pegados a la ciudad (muelles y azoteas del este, playa oeste): ahí la orilla ya
## la construye la ciudad.
func _near_city_edge(q: Vector2) -> bool:
	if q.x > 96.0 and q.y > -200.0 and q.y < 220.0:
		return true
	for lp in wb.launch_points.values():
		if Vector2(lp.pos.x, lp.pos.z).distance_to(q) < 14.0:
			return true
	return false

func _sample(q: Vector2) -> float:
	var fi := (q.x - GRID.position.x) / CELL
	var fj := (q.y - GRID.position.y) / CELL
	var i := clampi(int(floor(fi)), 0, gnx - 2)
	var j := clampi(int(floor(fj)), 0, gnz - 2)
	var u := clampf(fi - i, 0.0, 1.0)
	var v := clampf(fj - j, 0.0, 1.0)
	return lerpf(lerpf(_hk(i, j), _hk(i + 1, j), u), lerpf(_hk(i, j + 1), _hk(i + 1, j + 1), u), v)

## Pinos y palmeras en los prados y colinas (no en la playa ni en las laderas de roca).
func _nature() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.03
	var n := 0
	for it in 2600:
		var q := Vector2(rng.randf_range(GRID.position.x, GRID.end.x), rng.randf_range(GRID.position.y, GRID.end.y))
		if noise.get_noise_2d(q.x, q.y) < 0.05:
			continue                                  # en bosquecillos, no repartidos por igual
		var ci := coast_info(q)
		if ci.x < 14.0 or _dist_foot(q) < 8.0 or _near_road(q)[0] < 11.0:
			continue
		var h := _sample(q)
		if h < 0.2 or absf(_sample(q + Vector2(2, 0)) - h) > 1.0 or absf(_sample(q + Vector2(0, 2)) - h) > 1.0:
			continue
		wb.tree(Vector3(q.x, h - 0.05, q.y), "pine" if ci.y < 0.5 or rng.randf() < 0.6 else "palm", rng.randf_range(0.85, 1.35))
		n += 1
		if n >= 260:
			break

# ------------------------------------------------------------------ calles (construcción)

## Cinta (calzada, acera, línea) a lo largo de una polilínea, entre los desplazamientos laterales
## o0 y o1, a la altura de la calle + dy.
func _ribbon(st: SurfaceTool, ri: int, o0: float, o1: float, dy: float) -> void:
	var pts: PackedVector2Array = roads[ri].pts
	var n := pts.size()
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	for i in n:
		var tg := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var nr := Vector2(-tg.y, tg.x)
		var h := _road_h(ri, float(i)) + dy
		var a := Vector3(pts[i].x + nr.x * o0, h, pts[i].y + nr.y * o0)
		var b := Vector3(pts[i].x + nr.x * o1, h, pts[i].y + nr.y * o1)
		if i > 0:
			for v in [prev_a, a, b, prev_a, b, prev_b]:
				st.set_color(Color.WHITE)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		prev_a = a
		prev_b = b

func _mesh_node(st: SurfaceTool, mat: String, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	st.index()   # vértices compartidos (sin índice, cada vértice se repetía ~6 veces)
	mi.mesh = st.commit()
	mi.material_override = WorldKit.make_material(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.root.add_child(mi)

## Calzadas, aceras, marcas, farolas y el mobiliario de parkour de toda la red de calles.
func _build_roads() -> void:
	var asphalt := SurfaceTool.new()
	asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walk := SurfaceTool.new()
	walk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var curb := SurfaceTool.new()
	curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in roads.size():
		var w: float = roads[ri].w
		var dy := 0.035 + ri * 0.003
		_ribbon(asphalt, ri, -w * 0.5, w * 0.5, dy)
		_ribbon(walk, ri, -w * 0.5 - 2.6, -w * 0.5, dy + 0.02)
		_ribbon(walk, ri, w * 0.5, w * 0.5 + 2.6, dy + 0.02)
		_ribbon(curb, ri, -w * 0.5 - 0.18, -w * 0.5 + 0.02, dy + 0.04)
		_ribbon(curb, ri, w * 0.5 - 0.02, w * 0.5 + 0.18, dy + 0.04)
		_road_dressing(ri)
	_mesh_node(asphalt, "asphalt", "IslandRoads")
	_mesh_node(walk, "sidewalk", "IslandSidewalks")
	_mesh_node(curb, "concrete", "IslandCurbs")

## Punto de una calle a la distancia s (m) desde su inicio: [posición 2D, tangente, altura].
func _road_at(ri: int, s: float) -> Array:
	var pts: PackedVector2Array = roads[ri].pts
	var acc := 0.0
	for i in pts.size() - 1:
		var seg := pts[i].distance_to(pts[i + 1])
		if acc + seg >= s:
			var t := (s - acc) / maxf(seg, 0.001)
			return [pts[i].lerp(pts[i + 1], t), (pts[i + 1] - pts[i]).normalized(), _road_h(ri, i + t)]
		acc += seg
	var n := pts.size()
	return [pts[n - 1], (pts[n - 1] - pts[n - 2]).normalized(), _road_h(ri, n - 1)]

func _road_len(ri: int) -> float:
	var pts: PackedVector2Array = roads[ri].pts
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l

## Libre para colocar mobiliario: lejos de la ciudad, de los cruces con otras calles y del agua.
func _free_spot(q: Vector2, ri: int) -> bool:
	if _dist_foot(q) < 3.0 or coast_info(q).x < 3.0:
		return false
	var c := Vector2(WorldLayout.CENTER.x, WorldLayout.CENTER.z)
	if q.distance_to(c) < CROWN_R + 12.0:
		return false
	for oj in roads.size():
		if oj == ri:
			continue
		var pts: PackedVector2Array = roads[oj].pts
		for i in range(0, pts.size() - 1):
			var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1]))
			if d < roads[oj].w * 0.5 + 9.0:
				return false
	return true

## Marcas viales, farolas y mobiliario a lo largo de una calle. El mobiliario va en la acera, por
## el lado de fuera, y cada pieza sirve para moverse: bancos (vaults), muretes de 0,6 y 1,1 m,
## barandillas de equilibrio, jardineras, coches aparcados (se salta encima), marquesinas
## (tejado a 2,7 m para subir y saltar) y bloques escalonados.
func _road_dressing(ri: int) -> void:
	var w: float = roads[ri].w
	var L := _road_len(ri)
	var s := 3.0
	while s < L - 3.0:
		var p: Array = _road_at(ri, s)
		var q: Vector2 = p[0]
		var tg: Vector2 = p[1]
		if _dist_foot(q) > 2.0:
			kit.box(Vector3(q.x, p[2] + 0.05, q.y), Vector3(0.15, 0.01, 3.0), "stucco_w", rad_to_deg(atan2(tg.x, tg.y)), false)
		s += 7.0
	var k := 0
	s = 14.0
	while s < L - 10.0:
		var p: Array = _road_at(ri, s)
		var q: Vector2 = p[0]
		var tg: Vector2 = p[1]
		var nr := Vector2(-tg.y, tg.x)
		var side := 1.0 if k % 2 == 0 else -1.0
		var y: float = p[2] + 0.06
		var yaw := rad_to_deg(atan2(tg.x, tg.y))
		var lp := q + nr * side * (w * 0.5 + 0.6)
		if _free_spot(lp, ri):
			wb.street_lamp(Vector3(lp.x, y, lp.y), yaw + (90.0 if side > 0 else -90.0))
		var fp := q - nr * side * (w * 0.5 + 1.6)
		if _free_spot(fp, ri):
			_furniture(k, Vector3(fp.x, y, fp.y), yaw, q - nr * side * (w * 0.5 - 1.4))
			parkour_spots += 1
		k += 1
		s += 17.0

func _furniture(k: int, p: Vector3, yaw: float, lane: Vector2) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	match k % 8:
		0:
			wb.bench(p, yaw + 90.0)
			wb.bench(p + b * Vector3(0, 0, 3.0), yaw + 90.0)
		1:
			kit.box(p + Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 5.0), "concrete", yaw)          # murete bajo
			kit.box(p + b * Vector3(0, 0, 4.6) + Vector3(0, 0.55, 0), Vector3(0.45, 1.1, 3.0), "concrete_d", yaw)   # murete alto
		2:
			wb.railing(p + b * Vector3(0, 0, -3.5), p + b * Vector3(0, 0, 3.5), "steel")      # barandilla de equilibrio
		3:
			var ly := p.y - 0.06 + 0.05
			var cp := Vector3(lane.x, ly, lane.y)
			_parked_car(cp, yaw, ["cont_r", "cont_b", "cont_w", "mat_grey", "cont_g"][k / 8 % 5])
		4:
			# marquesina: tejado a 2,7 m sobre postes, banco y panel lateral (se sube desde el banco)
			kit.box(p + Vector3(0, 2.7, 0), Vector3(1.6, 0.12, 4.2), "metal", yaw)
			for f in [-1.8, 1.8]:
				kit.box(p + b * Vector3(-0.6, 0, f) + Vector3(0, 1.32, 0), Vector3(0.1, 2.64, 0.1), "steel", yaw)
			kit.box(p + b * Vector3(-0.7, 0, 0) + Vector3(0, 1.3, 0), Vector3(0.05, 2.0, 3.6), "glass", yaw)
			wb.bench(p + b * Vector3(-0.3, 0, 0), yaw + 90.0)
		5:
			wb.planter(p, Vector3(1.4, 0.6, 3.0))
			wb.planter(p + b * Vector3(0, 0, 4.2), Vector3(1.4, 0.9, 2.0))
		6:
			# bloques escalonados (0,5 · 1,0 · 1,5 m): saltos de precisión y mortales al bajar
			for i in 3:
				var hh := 0.5 * (i + 1)
				kit.box(p + b * Vector3(0, 0, -2.4 + i * 2.4) + Vector3(0, hh * 0.5, 0), Vector3(1.4, hh, 1.4), "brutal_w", yaw)
		7:
			for i in 4:
				wb.bollard(p + b * Vector3(0, 0, -2.4 + i * 1.6))

func _parked_car(p: Vector3, yaw: float, mat: String) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	kit.box(p + Vector3(0, 0.45, 0), Vector3(1.8, 0.7, 4.2), mat, yaw)
	kit.box(p + Vector3(0, 1.08, 0) + b * Vector3(0, 0, -0.2), Vector3(1.6, 0.56, 2.2), "glass", yaw, true)
	for sx in [-1.0, 1.0]:
		for f in [-1.3, 1.3]:
			kit.cyl(p + b * Vector3(sx * 0.85, 0, f) + Vector3(0, 0.32, 0), 0.32, 0.22, "rubber", false, Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.FORWARD, PI * 0.5), 8)

# ------------------------------------------------------------------ parkour natural

## Playas y costa alta: escalones de roca en la arena, troncos de equilibrio, torres de socorrista
## (salto a la arena), salientes de roca con salto al agua donde el mar es hondo y plataformas
## flotantes con trampolín en las calas.
func _coast_parkour() -> void:
	var m := coast.size()
	var last_beach := -999
	var last_cliff := -999
	var cluster := 0
	for i in m:
		var a := coast[i]
		var b := coast[(i + 1) % m]
		var tg := (b - a).normalized()
		var out := Vector2(tg.y, -tg.x)
		if Geometry2D.is_point_in_polygon(a + out * 3.0, coast):
			out = -out
		if _dist_foot(a) < 16.0 or _near_city_edge(a) or _near_road(a)[0] < 12.0:
			continue
		var ci := coast_info(a)
		if ci.y > 0.6 and i - last_beach > 9:
			last_beach = i
			_beach_cluster(a, out, cluster)
			cluster += 1
		elif ci.y < 0.3 and coast_type[i] == 0 and i - last_cliff > 12:
			if _cliff_jump(a, out):
				last_cliff = i

func _beach_cluster(a: Vector2, out: Vector2, k: int) -> void:
	var land := a - out * 9.0
	var side := Vector2(out.y, -out.x)
	var y0 := _sample(land)
	if y0 < -0.3:
		return
	# escalones de roca hacia el agua (0,6 · 1,2 · 1,9 m y bajada)
	var hs := [0.6, 1.2, 1.9, 1.3]
	for j in hs.size():
		var q := land + side * (j * 2.6 - 4.0) + out * (j * 0.8)
		var gy := _sample(q)
		var hh: float = hs[j]
		kit.rock(Vector3(q.x, gy + hh * 0.5 - 0.3, q.y), Vector3(rng.randf_range(1.6, 2.2), hh + 0.6, rng.randf_range(1.6, 2.2)), "rock", rng.randf() * 90.0, true, 0.12)
		rocks += 1
	# tronco varado (equilibrio)
	var lq := land - out * 5.0 + side * 3.0
	var lgy := _sample(lq)
	var la := Vector3(lq.x - side.x * 3.0, lgy + 0.25, lq.y - side.y * 3.0)
	var lb := Vector3(lq.x + side.x * 3.0, lgy + 0.25, lq.y + side.y * 3.0)
	kit.pipe(la, lb, 0.25, "wood")
	if k % 3 == 0:
		# torre de socorrista: plataforma a 2,6 m con escalones; se salta con mortal a la arena
		var t := land - out * 2.0 - side * 6.0
		var ty := _sample(t)
		for f in [Vector2(-0.9, -0.9), Vector2(0.9, -0.9), Vector2(-0.9, 0.9), Vector2(0.9, 0.9)]:
			kit.box(Vector3(t.x + f.x, ty + 1.3, t.y + f.y), Vector3(0.14, 2.6, 0.14), "wood")
		kit.box(Vector3(t.x, ty + 2.65, t.y), Vector3(2.2, 0.12, 2.2), "wood")
		kit.box(Vector3(t.x, ty + 4.1, t.y), Vector3(2.4, 0.08, 2.4), "mat_red", 0.0, false)
		for st in 4:
			var sq := t - out * (1.6 + st * 0.55)
			kit.box(Vector3(sq.x, ty + 0.33 * (st + 1) - 0.06, sq.y), Vector3(1.0, 0.12, 0.5), "wood")
		wb.info.sand.append(AABB(Vector3(t.x - 8.0, ty - 1.0, t.y - 8.0), Vector3(16.0, 3.0, 16.0)))
	wb.info.sand.append(AABB(Vector3(land.x - 9.0, y0 - 1.5, land.y - 9.0), Vector3(18.0, 3.5, 18.0)))
	parkour_spots += 1
	# plataformas flotantes con trampolín donde el agua es honda
	if k % 2 == 1:
		var f0 := a + out * 26.0
		if _sample(f0) < -4.0 and _sample(f0 + out * 10.0) < -5.0:
			var deck := WorldBuilder.SEA_Y + 0.45
			for j in 3:
				var fq := f0 + side * (j * 4.6 - 4.6) + out * (j % 2) * 2.0
				kit.box(Vector3(fq.x, deck - 0.3, fq.y), Vector3(3.0, 0.6, 3.0), "wood")
				kit.box(Vector3(fq.x, deck - 0.75, fq.y), Vector3(3.2, 0.3, 3.2), "mat_blue", 0.0, false)
			# trampolín de 3 m en la plataforma central
			var tq := f0
			for f in [Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(-0.6, 0.6), Vector2(0.6, 0.6)]:
				kit.box(Vector3(tq.x + f.x, deck + 1.5, tq.y + f.y), Vector3(0.1, 3.0, 0.1), "steel")
			kit.box(Vector3(tq.x, deck + 3.0, tq.y), Vector3(1.6, 0.1, 1.6), "wood")
			for st in 5:
				kit.box(Vector3(tq.x - side.x * 1.0, deck + 0.5 * (st + 1), tq.y - side.y * 1.0 + 0.0), Vector3(0.5, 0.08, 0.5), "steel")
			wb.launch("Plataforma 3 m", Vector3(tq.x, deck + 3.05, tq.y) + Vector3(out.x, 0, out.y) * 0.7)
			parkour_spots += 1

## Saliente de roca en la costa alta con salto al agua (solo si el mar delante es hondo).
func _cliff_jump(a: Vector2, out: Vector2) -> bool:
	var top_q := a - out * 3.0
	var h := _sample(top_q)
	if h < 2.0:
		return false
	for dd in [5.0, 8.0, 11.0]:
		if _sample(a + out * dd) > -4.0:
			return false
	var plat := Vector3(top_q.x, h + 0.25, top_q.y)
	kit.rock(plat - Vector3(0, 1.5, 0) + Vector3(out.x, 0, out.y) * 1.2, Vector3(3.6, 3.5, 3.6), "rock", rng.randf() * 30.0, true, 0.08)
	# escalón de subida desde el prado
	var st := top_q - out * 4.5
	kit.rock(Vector3(st.x, _sample(st) + 0.4, st.y), Vector3(2.2, 0.8 + maxf(h - _sample(st), 0.0), 2.2), "rock", 0.0, true, 0.1)
	var edge := plat + Vector3(out.x, 0, out.y) * 2.2           # (dentro de la roca aunque esté girada)
	wb.launch("Costa %d m" % int(round(edge.y - WorldBuilder.SEA_Y)), edge)
	rocks += 2
	parkour_spots += 1
	return true

## Colinas: afloramientos de roca en fila (saltos de precisión entre 0,8 y 3 m) y muros de piedra
## seca para pasar por encima.
func _hill_parkour() -> void:
	var placed: Array = []
	for it in 900:
		if placed.size() >= 34:
			break
		var q := Vector2(rng.randf_range(GRID.position.x, GRID.end.x), rng.randf_range(GRID.position.y, GRID.end.y))
		var ci := coast_info(q)
		if ci.x < 18.0 or _dist_foot(q) < 10.0 or _near_road(q)[0] < 12.0:
			continue
		var close := false
		for o: Vector2 in placed:
			if o.distance_to(q) < 40.0:
				close = true
				break
		if close:
			continue
		placed.append(q)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var n := rng.randi_range(4, 7)
		var gap := rng.randf_range(2.2, 3.2)
		for j in n:
			var p := q + dir * (j * (gap + 1.6))
			var gy := _sample(p)
			# (hasta 2,3 m sobre su suelo: cualquier poste se trepa desde la colina aunque falle el salto)
			var hh := clampf(0.8 + j * 0.45 + rng.randf_range(-0.2, 0.3), 0.8, 2.3)
			if j == n - 1:
				hh = 1.0
			var sz := rng.randf_range(1.5, 2.3)
			var ry := rng.randf() * 90.0
			if _dist_foot(p) < sz:
				continue                  # nunca dentro de un recorrido (la fila sigue igual)
			kit.rock(Vector3(p.x, gy + hh * 0.5 - 0.3, p.y), Vector3(sz, hh + 0.6, sz), "rock", ry, true, 0.1)
			rocks += 1
		if placed.size() % 3 == 0:
			var wq := q + Vector2(dir.y, -dir.x) * 6.0
			var gy := _sample(wq)
			kit.box(Vector3(wq.x, gy + 0.45, wq.y), Vector3(6.0, 1.1, 0.7), "rock_d", rad_to_deg(dir.angle()), true)
		parkour_spots += 1

## Barcos fondeados alrededor de la isla (cubiertas pisables; se sube nadando y se salta desde
## ellos), repartidos por la costa donde el agua es honda.
func _boats() -> void:
	var m := coast.size()
	var kinds := ["sail", "motor", "yacht", "motor", "sail", "yacht", "motor", "sail", "motor", "sail", "yacht"]
	var k := 0
	var i := 7
	while i < m and k < kinds.size():
		var a := coast[i]
		var b := coast[(i + 1) % m]
		var tg := (b - a).normalized()
		var out := Vector2(tg.y, -tg.x)
		if Geometry2D.is_point_in_polygon(a + out * 3.0, coast):
			out = -out
		var q := a + out * rng.randf_range(34.0, 48.0)
		if _sample(q) < -6.0 and coast_info(q).x < -28.0 and not _near_city_edge(a):
			var len: float = {"sail": 12.0, "motor": 9.0, "yacht": 14.0}[kinds[k]]
			boat(Vector3(q.x, 0, q.y), rad_to_deg(atan2(-tg.y, tg.x)) + rng.randf_range(-20.0, 20.0), len, kinds[k])
			k += 1
			i += 33
		else:
			i += 3

func _limits() -> void:
	var c := SEA.get_center()
	kit.collider(Vector3(SEA.position.x, 5, c.y), Vector3(1, 30, SEA.size.y))
	kit.collider(Vector3(SEA.end.x, 5, c.y), Vector3(1, 30, SEA.size.y))
	kit.collider(Vector3(c.x, 5, SEA.position.y), Vector3(SEA.size.x, 30, 1))
	kit.collider(Vector3(c.x, 5, SEA.end.y), Vector3(SEA.size.x, 30, 1))

# ------------------------------------------------------------------ bloque norte (diseño)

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
	# (la orilla bajo el agua la hace el terreno de la isla: pendiente suave de arena)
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
	wb.launch_points["Faro 18 m"]["out"] = Vector2(0, -1)       # hacia dónde se salta (se cava agua honda)
	# farolas en el cabo
	for q in [Vector3(r.end.x - 6.0, 0, r.end.y - 6.0), Vector3(r.position.x + 6.0, 0, r.end.y - 6.0)]:
		wb.street_lamp(q)

# ------------------------------------------------------------------ muelle y barcos

## Muelle largo de madera desde la playa oeste mar adentro (cubierta a 0,6 m sobre pilotes),
## con plataforma final, farolas, bolardos, un quiosco y salto al agua desde la punta. Dos barcos
## amarrados a los lados.
func _beach_pier() -> void:
	var x0 := WEST_X - BEACH_W + 2.0
	var x1 := PIER_END
	var w := 3.2
	var y := 0.6
	kit.block(Vector3(x1, y - 0.3, PIER_Z - w * 0.5), Vector3(x0, y, PIER_Z + w * 0.5), "wood")
	var x := x0 - 2.0
	while x > x1 + 1.0:
		for sd in [-1.0, 1.0]:
			kit.cyl(Vector3(x, (y - 0.3 + WorldBuilder.SEABED_Y) * 0.5, PIER_Z + sd * (w * 0.5 - 0.15)), 0.16, y - 0.3 - WorldBuilder.SEABED_Y, "wood", false)
		x -= 4.0
	# plataforma de la punta (8 × 8 m) con quiosco y barandilla en los lados
	var pc := Vector3(x1 - 4.0, y, PIER_Z)
	kit.block(Vector3(pc.x - 4.0, y - 0.3, pc.z - 4.0), Vector3(pc.x + 4.0, y, pc.z + 4.0), "wood")
	for k in 4:
		for sd in [-1.0, 1.0]:
			kit.cyl(Vector3(pc.x - 3.5 + k * 2.3, (y - 0.3 + WorldBuilder.SEABED_Y) * 0.5, pc.z + sd * 3.7), 0.2, y - 0.3 - WorldBuilder.SEABED_Y, "wood", false)
	kit.box(pc + Vector3(1.5, 1.3, -2.6), Vector3(2.6, 2.6, 2.2), "facade_lemon")       # quiosco (se sube)
	kit.box(pc + Vector3(1.5, 2.75, -2.6), Vector3(3.2, 0.3, 2.8), "mat_red", 0.0, false)
	for sd in [-1.0, 1.0]:
		wb.railing(Vector3(x0 - 1.0, y, PIER_Z + sd * (w * 0.5 - 0.1)), Vector3(x1 + 0.2, y, PIER_Z + sd * (w * 0.5 - 0.1)), "wood")
	var lx := x0 - 6.0
	while lx > x1:
		wb.street_lamp(Vector3(lx, y, PIER_Z - w * 0.5 + 0.2), 0.0)
		lx -= 14.0
	for bz in [-3.4, 3.4]:
		wb.bollard(Vector3(pc.x - 3.6, y, pc.z + bz))
	wb.launch("Muelle 0,6 m", Vector3(pc.x - 4.0, y, pc.z))
	wb.land_rects.append([x1 - 8.0, PIER_Z - 4.0, x0, PIER_Z + 4.0])
	# barcos amarrados al muelle
	boat(Vector3(x1 + 10.0, 0.0, PIER_Z - 5.2), 0.0, 9.0, "motor")
	boat(Vector3(x1 + 22.0, 0.0, PIER_Z + 5.4), 180.0, 11.0, "sail")

## Un barco: casco con cubierta pisable a 0,7 m sobre el agua, proa afilada y, según el tipo,
## cabina (motor), mástil y botavara (vela) o dos cubiertas (yate).
func boat(p: Vector3, yaw: float, length: float, kind: String) -> void:
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	var fwd := bs * Vector3(1, 0, 0)
	var side := bs * Vector3(0, 0, 1)
	var beam := clampf(length * 0.34, 2.6, 4.6)
	var deck := WorldBuilder.SEA_Y + 1.2
	var hull_mat: String = "stucco_w" if kind != "motor" else ["mat_blue", "mat_red", "stucco_w"][boats % 3]
	var c := Vector3(p.x, 0.0, p.z)
	kit.box(c + fwd * (-length * 0.1) + Vector3.UP * (deck - 0.8), Vector3(length * 0.8, 1.6, beam), hull_mat, yaw)
	kit.box_basis(c + fwd * (length * 0.32) + Vector3.UP * (deck - 0.8), Vector3(length * 0.36, 1.6, beam * 0.72), bs * Basis(Vector3.UP, PI * 0.25), hull_mat)
	kit.box(c + Vector3.UP * (deck - 1.45), Vector3(length * 0.9, 0.3, beam * 1.02), "mat_blue" if kind != "yacht" else "steel", yaw, false)   # franja de flotación
	kit.box(c + fwd * (-length * 0.1) + Vector3.UP * (deck + 0.02), Vector3(length * 0.76, 0.04, beam * 0.92), "wood", yaw, false)          # cubierta de teca
	match kind:
		"motor":
			kit.box(c + fwd * (length * 0.02) + Vector3.UP * (deck + 0.8), Vector3(length * 0.28, 1.6, beam * 0.7), "glass_w", yaw)
		"sail":
			kit.cyl(c + fwd * (length * 0.12) + Vector3.UP * (deck + length * 0.6), 0.09, length * 1.2, "steel", false)
			kit.box(c + fwd * (-length * 0.12) + Vector3.UP * (deck + 1.2), Vector3(length * 0.5, 0.1, 0.1), "steel", yaw, false)
			kit.box(c + fwd * (-length * 0.15) + Vector3.UP * (deck + 0.45), Vector3(length * 0.22, 0.9, beam * 0.6), "stucco_w", yaw)
		"yacht":
			kit.box(c + fwd * (-length * 0.05) + Vector3.UP * (deck + 0.9), Vector3(length * 0.5, 1.8, beam * 0.8), "stucco_w", yaw)
			kit.box(c + fwd * (-length * 0.02) + Vector3.UP * (deck + 1.0), Vector3(length * 0.52, 0.7, beam * 0.82), "glass_w", yaw, false)
			kit.box(c + fwd * (-length * 0.1) + Vector3.UP * (deck + 2.2), Vector3(length * 0.32, 0.8, beam * 0.6), "glass_w", yaw)
	boats += 1

# ------------------------------------------------------------------ rotonda de la corona

## Rotonda de la Corona en el centro de la isla, sobre el Bulevar Central: isleta
## de césped con bordillo bajo, pedestal escalonado y la CORONA del juego en neón violeta (se
## trepa por el pedestal), marcas de calzada en anillo y un rótulo.
func _crown_roundabout() -> void:
	var c := WorldLayout.CENTER
	kit.cyl(c + Vector3(0, 0.035, 0), CROWN_R, 0.07, "asphalt", false, Basis(), 32)
	# marcas: línea discontinua en anillo y borde exterior
	for k in 28:
		var a := TAU * k / 28.0
		var q := c + Vector3(cos(a), 0.0, sin(a)) * (CROWN_R - 2.6)
		kit.box(q + Vector3(0, 0.075, 0), Vector3(0.9, 0.01, 0.14), "stucco_w", -rad_to_deg(a) + 90.0, false)
	# isleta: bordillo (se pasa con un paso), césped y anillo de flores violeta
	kit.cyl(c + Vector3(0, 0.16, 0), 6.0, 0.32, "concrete", true, Basis(), 28)
	kit.cyl(c + Vector3(0, 0.33, 0), 5.7, 0.04, "grass", false, Basis(), 28)
	kit.cyl(c + Vector3(0, 0.38, 0), 4.6, 0.1, "neon_violet", false, Basis(), 28)
	kit.cyl(c + Vector3(0, 0.38, 0), 4.2, 0.12, "grass", false, Basis(), 28)
	# pedestal escalonado (0,7 · 1,4 · 2,1 m: se sube a saltos) y corona
	kit.cyl(c + Vector3(0, 0.35, 0), 3.4, 0.7, "brutal_w", true, Basis(), 20)
	kit.cyl(c + Vector3(0, 1.05, 0), 2.6, 0.7, "brutal_w", true, Basis(), 20)
	kit.cyl(c + Vector3(0, 1.75, 0), 1.9, 0.7, "concrete_d", true, Basis(), 20)
	var top := 2.1
	kit.cyl(c + Vector3(0, top + 0.35, 0), 1.6, 0.7, "purple", true, Basis(), 20)      # aro de la corona
	kit.cyl(c + Vector3(0, top + 0.72, 0), 1.65, 0.06, "neon_violet", false, Basis(), 20)
	for k in 5:
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var pb := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.22)        # punta inclinada hacia fuera
		kit.box_basis(c + out * 1.45 + Vector3.UP * (top + 1.6), Vector3(0.22, 1.9, 0.5), pb, "purple", false)
		kit.cyl(c + out * 1.7 + Vector3.UP * (top + 2.6), 0.18, 0.3, "neon_violet", false)
	kit.cyl(c + Vector3(0, top + 1.3, 0), 0.5, 1.2, "neon_violet", false)                # brillo central
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		wb.street_lamp(c + Vector3(cos(a), 0.0, sin(a)) * 5.0 + Vector3.UP * 0.32, rad_to_deg(-a))
