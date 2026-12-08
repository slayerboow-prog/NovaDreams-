class_name ParkourGraph
extends RefCounted
## Comprueba que el mapa se puede recorrer ENTERO haciendo parkour: cada tejado, plataforma,
## contenedor, muro o mueble con superficie pisable tiene que poder alcanzarse desde el suelo con
## los movimientos del atleta (andar, saltar huecos, subir a un borde, trepar, bajar). Usa las
## piezas sólidas y las escaleras que registra WorldKit.
##
## Reglas (medidas del atleta del juego, MoveTuning y ObstacleSensor.probe_ledge):
##   · misma altura (±0,35 m): hueco de hasta 3 m (salto corriendo)
##   · subir hasta 1,3 m: hueco de hasta 2 m (salto de brazo / precisión a un borde)
##   · subir hasta 2,4 m: pegado (hueco ≤ 0,9 m): agarrarse al borde y subir
##   · subir hasta 3,4 m pegado a la pared (hueco ≤ 0,35 m): carrera, escalada de pared, colgarse
##     y subir (medido en el muro de 3,4 m del centro)
##   · bajar: hueco de hasta 3 m + la mitad de la caída (máx. 5 m)
##   · escaleras y rampas unen su pie con su final

const SAME := 0.35
const JUMP_GAP := 3.0
const CAT_UP := 1.3
const CAT_GAP := 2.0
const CLIMB_UP := 2.4
const CLIMB_GAP := 0.9
const WALL_UP := 3.4
const WALL_GAP := 0.35
const CELL := 6.0

var tops: Array = []          # {x0, z0, x1, z1, y, area}
var reached: PackedByteArray

## solids: AABB sólidos · ramps: [inicio, fin, ancho] · water: AABB de agua (las superficies
## sumergidas no cuentan) · min_area: superficie mínima pisable
func build(solids: Array, ramps: Array, water: Array, min_area := 0.25) -> void:
	# 1 · Caras de arriba pisables (no tapadas por otra pieza a menos de 1,7 m)
	var cand: Array = []
	for s: AABB in solids:
		var a := s.size.x * s.size.z
		if a < min_area or s.size.x < 0.3 or s.size.z < 0.3:
			continue
		var y := s.end.y
		var sub := false
		for w: AABB in water:
			if y < w.end.y - 0.3 and s.position.x >= w.position.x - 1 and s.end.x <= w.end.x + 1 \
					and s.position.z >= w.position.z - 1 and s.end.z <= w.end.z + 1:
				sub = true
				break
		if sub:
			continue
		cand.append({"x0": s.position.x, "z0": s.position.z, "x1": s.end.x, "z1": s.end.z, "y": y, "area": a, "bottom": s.position.y})
	var grid := _grid(cand)
	for i in cand.size():
		var t: Dictionary = cand[i]
		var covered := 0.0
		for j in _near(grid, t, 0.0):
			if j == i:
				continue
			var o: Dictionary = cand[j]
			# pieza encima: su base está entre la cara y 1,7 m por encima
			var ob: float = o.bottom
			var ov := _overlap(t, o)
			if ob > t.y + 0.05 and ob < t.y + 1.7:
				covered += ov                     # techo bajo encima (no cabe el atleta)
			elif absf(ob - t.y) <= 0.05 and ov >= 0.9 * t.area:
				covered = t.area                  # otra pieza apoyada la tapa entera
		if covered < 0.6 * t.area:
			tops.append(t)
	reached = PackedByteArray()
	reached.resize(tops.size())
	_ramps = ramps
	_water = water

var _ramps: Array = []
var _water: Array = []
## Terreno de la isla (rejilla de alturas de IslandBuilder: {grid, cell, nx, nz, h}). La tierra
## firme (colinas, prados, playas, calles) se recorre andando: las caras que se alcanzan desde ella
## cuentan como alcanzables desde el suelo.
var terrain := {}

func terrain_h(x: float, z: float) -> float:
	if terrain.is_empty():
		return -INF
	var g: Rect2 = terrain.grid
	var c: float = terrain.cell
	var nx: int = terrain.nx
	var nz: int = terrain.nz
	var fi := (x - g.position.x) / c
	var fj := (z - g.position.y) / c
	if fi < 0.0 or fj < 0.0 or fi > nx - 1 or fj > nz - 1:
		return -INF
	var i := clampi(int(floor(fi)), 0, nx - 2)
	var j := clampi(int(floor(fj)), 0, nz - 2)
	var u := fi - i
	var v := fj - j
	var h: PackedFloat32Array = terrain.h
	return lerpf(lerpf(h[j * nx + i], h[j * nx + i + 1], u), lerpf(h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], u), v)

## ¿Se sube a esta cara desde la tierra firme de alrededor?
func _from_terrain(t: Dictionary) -> bool:
	if terrain.is_empty():
		return false
	var cx: float = (t.x0 + t.x1) * 0.5
	var cz: float = (t.z0 + t.z1) * 0.5
	var pts := [Vector2(t.x0 - 0.6, cz), Vector2(t.x1 + 0.6, cz), Vector2(cx, t.z0 - 0.6), Vector2(cx, t.z1 + 0.6),
		Vector2(t.x0 - 0.6, t.z0 - 0.6), Vector2(t.x1 + 0.6, t.z0 - 0.6), Vector2(t.x0 - 0.6, t.z1 + 0.6), Vector2(t.x1 + 0.6, t.z1 + 0.6)]
	for q: Vector2 in pts:
		var th := terrain_h(q.x, q.y)
		if th > -0.4 and can_move(0.6, t.y - th):        # tierra seca (sobre el mar)
			return true
	return false

func _grid(list: Array) -> Dictionary:
	var g := {}
	for i in list.size():
		var t: Dictionary = list[i]
		for cx in range(int(floor(t.x0 / CELL)), int(floor(t.x1 / CELL)) + 1):
			for cz in range(int(floor(t.z0 / CELL)), int(floor(t.z1 / CELL)) + 1):
				var k := Vector2i(cx, cz)
				if not g.has(k):
					g[k] = []
				g[k].append(i)
	return g

func _near(g: Dictionary, t: Dictionary, margin: float) -> Array:
	var out := {}
	for cx in range(int(floor((t.x0 - margin) / CELL)), int(floor((t.x1 + margin) / CELL)) + 1):
		for cz in range(int(floor((t.z0 - margin) / CELL)), int(floor((t.z1 + margin) / CELL)) + 1):
			for i in g.get(Vector2i(cx, cz), []):
				out[i] = true
	return out.keys()

func _overlap(a: Dictionary, b: Dictionary) -> float:
	var w := minf(a.x1, b.x1) - maxf(a.x0, b.x0)
	var d := minf(a.z1, b.z1) - maxf(a.z0, b.z0)
	return maxf(w, 0.0) * maxf(d, 0.0)

func _gap(a: Dictionary, b: Dictionary) -> float:
	var dx := maxf(maxf(a.x0 - b.x1, b.x0 - a.x1), 0.0)
	var dz := maxf(maxf(a.z0 - b.z1, b.z0 - a.z1), 0.0)
	return sqrt(dx * dx + dz * dz)

## ¿Se puede pasar de a a b?
static func can_move(gap: float, dh: float) -> bool:
	if dh <= SAME:
		var down := maxf(-dh, 0.0)
		return gap <= JUMP_GAP + minf(down * 0.5, 2.0) and down <= 30.0
	if dh <= CAT_UP:
		return gap <= CAT_GAP
	if dh <= CLIMB_UP:
		return gap <= CLIMB_GAP
	if dh <= WALL_UP:
		return gap <= WALL_GAP
	return false

## Recorrido desde el suelo (caras a y≈0 de más de 40 m²). Devuelve cuántas se alcanzan.
func flood(seed_y := 0.0) -> int:
	var g := _grid(tops)
	var queue: Array[int] = []
	for i in tops.size():
		var t: Dictionary = tops[i]
		if absf(t.y - seed_y) < 0.25 and t.area > 40.0:
			reached[i] = 1
			queue.append(i)
	for i in tops.size():
		if not reached[i] and _from_terrain(tops[i]):
			reached[i] = 1
			queue.append(i)
	# escaleras / rampas: índices de caras cerca de cada extremo
	var ramp_ends: Array = []
	for r in _ramps:
		ramp_ends.append([_tops_at(g, r[0]), _tops_at(g, r[1])])
	# Nadando: las superficies pegadas al agua que asoman ≤ 1,9 m se alcanzan saliendo del agua
	for w: AABB in _water:
		if w.size.x * w.size.z < 20.0:
			continue
		var wr := {"x0": w.position.x, "z0": w.position.z, "x1": w.end.x, "z1": w.end.z}
		for j in _near(g, wr, 1.0):
			var t: Dictionary = tops[j]
			if not reached[j] and t.y > w.end.y and t.y - w.end.y <= 1.9 and _gap(t, wr) <= 1.0:
				reached[j] = 1
				queue.append(j)
	var n := queue.size()
	while not queue.is_empty():
		var i: int = queue.pop_back()
		var a: Dictionary = tops[i]
		for j in _near(g, a, JUMP_GAP + 2.0):
			if reached[j]:
				continue
			var b: Dictionary = tops[j]
			if can_move(_gap(a, b), b.y - a.y):
				reached[j] = 1
				queue.append(j)
				n += 1
		for re in ramp_ends:
			if i in re[0] or i in re[1]:
				for j in re[0] + re[1]:
					if not reached[j]:
						reached[j] = 1
						queue.append(j)
						n += 1
	return n

func _tops_at(g: Dictionary, p: Vector3) -> Array:
	var out: Array = []
	var probe := {"x0": p.x - 0.8, "x1": p.x + 0.8, "z0": p.z - 0.8, "z1": p.z + 0.8}
	for j in _near(g, probe, 0.0):
		var t: Dictionary = tops[j]
		if absf(t.y - p.y) < 0.45 and _gap(t, probe) <= 0.01:
			out.append(j)
	return out

## Caras alcanzables que NO se alcanzan (de al menos min_area m²), las más grandes primero.
func unreachable(min_area := 2.0) -> Array:
	var out: Array = []
	for i in tops.size():
		var t: Dictionary = tops[i]
		if not reached[i] and t.area >= min_area:
			out.append(t)
	out.sort_custom(func(a, b): return a.area > b.area)
	return out
