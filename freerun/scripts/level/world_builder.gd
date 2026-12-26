class_name WorldBuilder
extends RefCounted
## Mundo abierto de PROFECT FREERUNN alrededor del núcleo de pruebas (LevelBuilder, x −45..45,
## z −75..45, que se conserva intacto). Ciudad mediterránea con distritos (industrial, puerto,
## residencial, azoteas, parque) y costa natural (precipicios, calas, cuevas, acantilados de 3 a
## 30 m, cascadas y pozas). Todo conectado. Ver docs/MUNDO.md.
##
## Nivel del suelo urbano y = 0; nivel del mar y = −0,5; fondo marino y = −12.

const SEA_Y := -0.5
const SEABED_Y := -12.0
const SEA_MAT := preload("res://shaders/sea.gdshader")

var kit: WorldKit
var info: Dictionary
var rng := RandomNumberGenerator.new()
var land_rects: Array = []            # [x0, z0, x1, z1] tierra que toca el mar (color del agua)
var launch_points := {}               # nombre -> {"pos": Vector3, "h": altura sobre el agua}
var trees: Array = []                 # [pos, tipo, escala]

func build(parent: Node3D, level_info: Dictionary) -> Dictionary:
	info = level_info
	rng.seed = 911
	kit = WorldKit.new(parent, "OpenWorld")
	kit.chunk_size = 144.0
	# La ciudad se construye con coordenadas de diseño; el bloque norte se coloca al oeste del
	# bloque sur al crearse (WorldLayout). La geografía de la isla va después, en coordenadas finales.
	WorldLayout.active = true
	_streets()
	_azoteas()
	_promenade()
	_industrial()
	_port()
	_residential()
	_urban_park()
	_cascades()
	_coast()
	_parkour_spot()
	_bar_rail_park()
	# Distritos del norte y academia (DistrictBuilder) en su propio kit: mismas reglas de
	# fusión y colisión, contados aparte
	var main_kit := kit
	var dkit := WorldKit.new(parent, "Districts")
	dkit.chunk_size = 128.0
	kit = dkit
	DistrictBuilder.new().build(self)
	kit = main_kit
	CompArena.build(self)
	# Relleno urbano de los descampados (kit propio; se comprueba contra todo lo anterior)
	var fkit := WorldKit.new(parent, "CityFill")
	fkit.chunk_size = 96.0
	var prev: Array = kit.solids.duplicate()
	prev.append_array(dkit.solids)
	kit = fkit
	var fill := CityFill.new()
	fill.build(self, prev, main_kit.stair_runs + dkit.stair_runs + main_kit.ramps + dkit.ramps)
	kit = main_kit
	var island := IslandBuilder.new()
	island.build_north(self)
	WorldLayout.active = false
	info["spots"] = spots
	_apply_layout([main_kit, dkit, fkit])
	# Los distritos y el relleno ya no cambian: sus mallas se crean ya, antes de la isla, y se
	# libera su geometría en bruto. Así el pico de memoria al cargar es menor (en la web la
	# memoria del juego no se devuelve nunca y Safari en iPhone cierra la pestaña si sube mucho).
	info["district_meshes"] = dkit.commit()
	info["district_pieces"] = dkit.piece_count
	info["fill_meshes"] = fkit.commit()
	info["fill_pieces"] = fkit.piece_count
	# Y lo mismo con la ciudad: lo que añada la isla va en mallas nuevas
	var ciudad := main_kit.commit()
	island.city_solids = main_kit.solids + dkit.solids + fkit.solids
	island.build_geography(self)
	info["course_clashes"] = Courses.clashes(main_kit.solids + dkit.solids + fkit.solids, info.water, info.get("island_roads", []))
	if OS.has_environment("FREERUN_KEEP_SOLIDS"):
		info["_solids"] = main_kit.solids + dkit.solids + fkit.solids     # (búsqueda de sitio para recorridos)
	info["courses"] = Courses.new().build(self)
	_boundaries()
	_sea()
	_vegetation(parent)
	var meshes := ciudad + kit.commit()
	info["world_meshes"] = meshes
	info["world_pieces"] = kit.piece_count
	info["fill_buildings"] = fill.buildings
	info["fill_props"] = fill.props
	info["fill_bars"] = fill.bars
	var solids: Array[AABB] = kit.solids.duplicate()
	solids.append_array(dkit.solids)
	solids.append_array(fkit.solids)
	info["world_solids"] = solids
	info["world_ramps"] = kit.ramps + dkit.ramps + fkit.ramps
	info["world_stairs"] = kit.stair_runs + dkit.stair_runs + fkit.stair_runs
	info["launch_points"] = launch_points
	info.spawns["city_cliff"] = [Vector3(94, 18.1, -47), Vector3.RIGHT]
	info.spawns["punta"] = [Vector3(125, 29.6, 205), Vector3.FORWARD]
	info.spawns["cascades"] = [Vector3(0, 0.1, 104), Vector3.BACK]
	info.spawns["industrial"] = [Vector3(10, 0.1, -80), Vector3.FORWARD]
	info.spawns["origins"] = WorldLayout.spawn(Vector3(-127.5, 0.1, -196.0), Vector3.FORWARD)
	info.spawns["neon"] = WorldLayout.spawn(Vector3(-40.0, 0.1, -196.0), Vector3.FORWARD)
	info.spawns["skyline"] = WorldLayout.spawn(Vector3(52.0, 0.1, -232.0), Vector3.FORWARD)
	info.spawns["sky_core"] = WorldLayout.spawn(Vector3(47.2, 48.1, -322.0), Vector3.FORWARD)
	return info

# ------------------------------------------------------------------ utilidades

## Coloca en su sitio final los datos del bloque norte (las mallas ya se trasladaron al crearse).
func _apply_layout(kits: Array) -> void:
	for k: WorldKit in kits:
		k.move_layout()
	# Apariciones: posición y dirección giran con su distrito
	var sp: Dictionary = info.spawns
	var moved_sp := {}
	for key in sp.keys():
		var pos: Vector3 = sp[key][0]
		var t := WorldLayout.xf_at(pos)
		moved_sp[key] = [t * pos, (t.basis * Vector3(sp[key][1])).normalized()]
	info.erase("spawns")
	trees = trees.filter(func(tr): return WorldLayout.region_of(tr[0]) != -2)
	for k in launch_points.keys():
		if WorldLayout.region_of(launch_points[k].pos) == -2:
			launch_points.erase(k)
	WorldLayout.move_data(info)
	info["spawns"] = moved_sp
	WorldLayout.move_data(launch_points)
	WorldLayout.move_data(trees)
	var lrs := []
	for lr in land_rects:
		var c := Vector3((lr[0] + lr[2]) * 0.5, 0.0, (lr[1] + lr[3]) * 0.5)
		var ri := WorldLayout.region_of(c)
		if ri == -2:
			continue
		var a := WorldLayout.xf_at(c) * AABB(Vector3(lr[0], 0, lr[1]), Vector3(lr[2] - lr[0], 0, lr[3] - lr[1]))
		lrs.append([a.position.x, a.position.z, a.end.x, a.end.z])
	land_rects = lrs

## Spots de parkour para el mapa: [tipo, posición] (tipos: rail, bar, box, wall). Se guardan en
## coordenadas de diseño y el reparto de distritos los lleva a su sitio final como el resto.
var spots: Array = []
func spot(kind: String, p: Vector3) -> void:
	spots.append([kind, p])

func water(a: Vector3, b: Vector3) -> void:
	info.water.append(AABB(a, b - a))

## Edificio: bloque con fachada, losa de azotea a la altura exacta `h`, pretil con huecos (para
## poder saltar) y equipos en la azotea. Devuelve la altura del tejado.
func building(x0: float, z0: float, x1: float, z1: float, h: float, facade: String, opts := {}) -> float:
	var base_y: float = opts.get("base", 0.0)
	# Estuco liso -> fachada con ventanas, contraventanas y zócalo
	var fac: String = {"stucco_w": "facade_w", "stucco_o": "facade_o", "stucco_t": "facade_t", "stucco_b": "facade_b"}.get(facade, facade)
	kit.block(Vector3(x0, base_y, z0), Vector3(x1, h - 0.2, z1), fac)
	kit.block(Vector3(x0 - 0.15, h - 0.2, z0 - 0.15), Vector3(x1 + 0.15, h, z1 + 0.15), opts.get("roof", "concrete"))
	# Pretil a trozos (0,5 m): deja huecos de 3 m para salir corriendo hacia el tejado de al lado
	if opts.get("parapet", true):
		var pm: String = opts.get("parapet_mat", "concrete_d")
		for side in 4:
			var along := (x1 - x0) if side < 2 else (z1 - z0)
			var seg := 4.0
			var n := int(floor(along / (seg + 3.0)))
			for i in n:
				var t0 := 1.0 + i * (seg + 3.0)
				if t0 + seg > along - 0.5:
					break
				match side:
					0: kit.block(Vector3(x0 + t0, h, z0 - 0.15), Vector3(x0 + t0 + seg, h + 0.5, z0 + 0.15), pm)
					1: kit.block(Vector3(x0 + t0, h, z1 - 0.15), Vector3(x0 + t0 + seg, h + 0.5, z1 + 0.15), pm)
					2: kit.block(Vector3(x0 - 0.15, h, z0 + t0), Vector3(x0 + 0.15, h + 0.5, z0 + t0 + seg), pm)
					3: kit.block(Vector3(x1 - 0.15, h, z0 + t0), Vector3(x1 + 0.15, h + 0.5, z0 + t0 + seg), pm)
	# Equipos de azotea: obstáculos bajos e intermedios para parkour en el tejado
	if opts.get("props", true) and (x1 - x0) > 6.0 and (z1 - z0) > 6.0:
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var r := rng.randi() % 3
		kit.box(Vector3(cx - 1.5, h + 0.55, cz + 1.0), Vector3(2.2, 1.1, 1.4), "metal")          # climatizador
		if r != 1:
			kit.box(Vector3(cx + 2.0, h + 0.35, cz - 1.5), Vector3(1.0, 0.7, 3.0), "metal")      # conducto
		if r != 2:
			kit.cyl(Vector3(cx + 1.0, h + 1.2, cz + 2.5), 0.9, 2.4, "metal_r")                    # depósito
	return h

## Escalera de emergencia en zigzag pegada a una fachada este/oeste (x, de z0 a z1; side = ±1
## hacia fuera): tramos alternos en dos carriles (no se pisan la cabeza) y rellanos en los
## extremos cada `floor_h`, hasta `top`.
func fire_escape_x(x: float, z0: float, z1: float, top: float, side: float, floor_h := 3.0) -> void:
	var w := 1.5
	var run := (z1 - z0) - 2.8
	var y := 0.0
	var up := true
	var lx := x + side * (w + 0.05)
	kit.box(Vector3(lx, -0.06, z0 + 0.7), Vector3(2.0 * w, 0.12, 1.4), "metal")
	while y < top - 0.1:
		var rise := minf(floor_h, top - y)
		var xo := x + side * (w * 0.5 + 0.05 + (0.0 if up else w))
		var a := Vector3(xo, y, z0 + 1.4 if up else z1 - 1.4)
		kit.stairs(a, Vector3(0, 0, 1 if up else -1), run, rise, w, "metal")
		y += rise
		kit.box(Vector3(lx, y - 0.06, z1 - 0.7 if up else z0 + 0.7), Vector3(2.0 * w, 0.12, 1.4), "metal")
		up = not up
	# Postes y barandilla exterior (solo visual)
	var ox := x + side * (2.0 * w + 0.08)
	for zz in [z0, z1]:
		kit.box(Vector3(ox, top * 0.5 + 0.5, zz), Vector3(0.08, top + 1.0, 0.08), "metal", 0.0, true)
	kit.box(Vector3(ox, top + 1.0, (z0 + z1) * 0.5), Vector3(0.06, 0.06, z1 - z0), "metal", 0.0, true)

## Puente / tablón entre dos puntos a la misma altura (ancho w).
func bridge(a: Vector3, b: Vector3, w: float, mat := "metal") -> void:
	if absf(a.y - b.y) > 0.05:
		# Entre tejados de distinta altura: rampa que une los dos bordes (antes era un tablón plano
		# a media altura que no tocaba ninguno)
		kit.ramp(a if a.y < b.y else b, b if a.y < b.y else a, w, mat, 0.2)
		return
	var d := b - a
	var yaw := rad_to_deg(atan2(d.x, d.z))
	kit.box((a + b) * 0.5 - Vector3(0, 0.1, 0), Vector3(w, 0.2, Vector2(d.x, d.z).length()), mat, yaw)

## Accesos entre tejados vecinos de distinta altura (homogéneo en toda la ciudad): en el tejado bajo,
## junto al borde que mira al alto, casetas de escalera / aparatos de aire en escalón (cada uno
## ≤ 2 m) hasta quedar a la altura del alto (hueco > 1,9 m: se salta a nivel) o 1,1 m por debajo
## (hueco ≤ 1,9 m: salto de brazo al borde). roofs: [x0, z0, x1, z1, h] en una misma fila (x).
func roof_steps(roofs: Array) -> void:
	for a in roofs:
		for b in roofs:
			var lo: Array = a
			var hi: Array = b
			if hi[4] - lo[4] <= 1.3:
				continue
			var east: bool = hi[0] >= lo[2] - 0.01
			var gap: float = (hi[0] - lo[2]) if east else (lo[0] - hi[2])
			if gap < 0.0 or gap > 3.0:
				continue
			var z0 := maxf(lo[1], hi[1])
			var z1 := minf(lo[3], hi[3])
			if z1 - z0 < 2.5:
				continue
			var dh: float = hi[4] - lo[4]
			var target := dh if gap > 1.9 else dh - 1.1
			var n := int(ceil(target / 2.0))
			if n * 1.5 > (lo[2] - lo[0]) - 0.8:
				continue
			var zc := (z0 + z1) * 0.5
			for i in n:
				var top: float = lo[4] + target * float(i + 1) / n
				var k := n - 1 - i                       # 0 = el escalón pegado al borde
				var xa: float = (lo[2] - 0.05 - 1.5 * (k + 1)) if east else (lo[0] + 0.05 + 1.5 * k)
				kit.block(Vector3(xa, lo[4], zc - 1.1), Vector3(xa + 1.5, top, zc + 1.1), "concrete" if i == n - 1 else "metal")

## Barandilla: barra a 1 m sobre postes (se puede saltar, hacer precisión encima o pasavallas).
func railing(a: Vector3, b: Vector3, mat := "metal") -> void:
	var d := b - a
	var len := Vector2(d.x, d.z).length()
	var yaw := rad_to_deg(atan2(d.x, d.z))
	kit.box((a + b) * 0.5 + Vector3(0, 1.0, 0), Vector3(0.06, 0.06, len), mat, yaw)
	var n := maxi(int(len / 1.5), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		kit.box(p + Vector3(0, 0.5, 0), Vector3(0.05, 1.0, 0.05), mat, 0.0, false)
	kit.collider((a + b) * 0.5 + Vector3(0, 0.5, 0), Vector3(0.08, 1.0, len), yaw)
	spot("rail", (a + b) * 0.5)

func bench(p: Vector3, yaw := 0.0) -> void:
	kit.box(p + Vector3(0, 0.45, 0), Vector3(1.8, 0.08, 0.5), "wood", yaw)
	kit.box(p + Vector3(0, 0.22, 0), Vector3(1.6, 0.44, 0.35), "concrete_d", yaw)

## Mesa de terraza (tapa maciza a 0,75 m) con dos sillas (asiento a 0,45 m y respaldo bajo).
func cafe_table(p: Vector3) -> void:
	kit.box(p + Vector3(0, 0.72, 0), Vector3(0.8, 0.06, 0.8), "wood")
	kit.box(p + Vector3(0, 0.35, 0), Vector3(0.5, 0.7, 0.5), "metal")
	for sd in [-1.0, 1.0]:
		var c := p + Vector3(0, 0, sd * 0.85)
		kit.box(c + Vector3(0, 0.42, 0), Vector3(0.45, 0.06, 0.45), "wood")
		kit.box(c + Vector3(0, 0.2, 0), Vector3(0.36, 0.4, 0.36), "metal")
		kit.box(c + Vector3(0, 0.72, sd * 0.2), Vector3(0.45, 0.55, 0.05), "wood", 0.0, false)

func planter(p: Vector3, size: Vector3) -> void:
	kit.box(p + Vector3(0, size.y * 0.5, 0), size, "concrete")
	kit.box(p + Vector3(0, size.y + 0.02, 0), Vector3(size.x - 0.3, 0.06, size.z - 0.3), "grass", 0.0, false)

func bollard(p: Vector3) -> void:
	kit.cyl(p + Vector3(0, 0.45, 0), 0.14, 0.9, "concrete_d", true, Basis(), 8)

func container(p: Vector3, yaw: float, mat: String) -> void:
	# Contenedor de 6 m (2,4 × 2,6): sólido, con el techo pisable
	kit.box(p + Vector3(0, 1.3, 0), Vector3(2.4, 2.6, 6.0), mat, yaw)

func tree(p: Vector3, kind := "pine", s := 1.0) -> void:
	trees.append([p, kind, s])

## Macizo de roca natural del acantilado: caras irregulares, cima plana a `top` (para pisar y
## saltar). Llega hasta el fondo marino si toca el agua.
func massif(x0: float, z0: float, x1: float, z1: float, top: float, sea_side := true, mat := "rock") -> void:
	var bottom := SEABED_Y if sea_side else -2.0
	var size := Vector3(x1 - x0, top - bottom, z1 - z0)
	var pos := Vector3((x0 + x1) * 0.5, (top + bottom) * 0.5, (z0 + z1) * 0.5)
	var rough := clampf(1.6 / maxf(minf(size.x, size.z), 1.0), 0.04, 0.16)
	kit.rock(pos, size, mat, 0.0, true, rough, true)
	# Mesetas interiores grandes: cima de prado (no una losa de roca oscura vista desde arriba)
	if not sea_side and minf(size.x, size.z) >= 12.0:
		kit.box(Vector3(pos.x, top + 0.03, pos.z), Vector3(size.x - 3.0, 0.06, size.z - 3.0), "grass", 0.0, false)
	if sea_side:
		land_rects.append([x0, z0, x1, z1])

func launch(name: String, p: Vector3) -> void:
	launch_points[name] = {"pos": p, "h": p.y - SEA_Y}
	# Pequeño detalle morado: placa con la altura en el borde de salto (identidad del juego)
	kit.box(p + Vector3(0, 0.02, 0), Vector3(1.2, 0.04, 0.5), "purple", 0.0, false)

# ------------------------------------------------------------------ calles

## Calles y suelos de los distritos nuevos (y = 0) alrededor del núcleo.
func _streets() -> void:
	# Industrial + puerto (norte)
	kit.block(Vector3(-45, -3, -165), Vector3(100, 0, -75), "asphalt")
	# Residencial (oeste) y terreno alrededor del gimnasio (x −150..−110, z −35..5, suelo propio)
	kit.block(Vector3(-110, -3, -80), Vector3(-45, 0, 50), "asphalt")
	kit.block(Vector3(-170, -3, -165), Vector3(-45, 0, -80), "grass")
	kit.block(Vector3(-170, -3, -80), Vector3(-110, 0, -35.6), "grass")
	kit.block(Vector3(-170, -3, 5.6), Vector3(-110, 0, 50), "grass")
	kit.block(Vector3(-170, -3, -35.6), Vector3(-150.6, 0, 5.6), "grass")
	kit.block(Vector3(-110.6, -3, -35.6), Vector3(-110, 0, 5.6), "asphalt")
	# Azoteas (este) y paseo
	kit.block(Vector3(45, -3, -75), Vector3(100, 0, 45), "asphalt")
	# Parque urbano (sur) y prado costero
	kit.block(Vector3(-45, -3, 45), Vector3(100, 0, 105), "grass")
	# Aceras a lo largo de las calles principales (bordillo de 15 cm)
	for r in [[-45, -82, 99.5, -78], [-110, 46, 45, 50], [45, 41, 99.5, 45], [-49, -78, -45, 46]]:
		kit.block(Vector3(r[0], 0, r[1]), Vector3(r[2], 0.03, r[3]), "sidewalk")   # a ras (sin bordillo que trabe)

# ------------------------------------------------------------------ azoteas (este)

## Distrito de azoteas x 45..100: edificios de 4 a 24 m con tejados encadenados (huecos de 1,5 a
## 4 m), puentes, escaleras de emergencia y andamios. Al este acaba en el acantilado urbano sobre
## el mar (x = 100): la ruta de la ciudad termina en un salto de 18 m.
func _azoteas() -> void:
	# Fila norte (z −72..−28), del centro hacia el mar: alturas que suben y bajan
	var row_n := [[48, 56, 4.5, "stucco_w"], [58, 64, 7.5, "stucco_o"], [66.5, 74, 6.0, "brick"],
		[76.5, 83.4, 10.5, "glass"], [86, 92, 13.5, "stucco_w"], [93.5, 99.5, 18.0, "concrete"]]
	var r1 := []
	var r2 := []
	for b in row_n:
		var h1: float = b[2]
		var h2: float = maxf(b[2] - 3.0, 3.0) if b[2] < 18.0 else 15.0
		building(b[0], -72, b[1], -52, h1, b[3])
		building(b[0], -48, b[1], -28, h2, b[3] if b[3] != "glass" else "glass_w")
		r1.append([b[0], -72.0, b[1], -52.0, h1])
		r2.append([b[0], -48.0, b[1], -28.0, h2])
	roof_steps(r1)
	roof_steps(r2)
	# Escaleras de emergencia: suben del suelo al primer tejado de cada manzana
	fire_escape_x(48, -71, -60, 4.5, -1.0)
	fire_escape_x(48, -46, -34, 3.0, -1.0)
	fire_escape_x(86, -71, -60, 13.5, -1.0)
	# Puentes entre tejados (cruzan la calle de z −52..−48)
	bridge(Vector3(70, 6.0, -52), Vector3(70, 6.0, -48), 1.2)
	bridge(Vector3(89, 13.5, -52), Vector3(89, 10.5, -48), 1.0)
	bridge(Vector3(96.5, 18.0, -52), Vector3(96.5, 15.0, -48), 1.4, "wood")
	# Marquesinas para subir del suelo al nivel intermedio
	for z in [-50.0, -26.0]:
		kit.box(Vector3(61, 3.2, z), Vector3(5.0, 0.2, 2.2), "glass_w")
		kit.box(Vector3(79, 3.6, z), Vector3(5.0, 0.2, 2.2), "metal")
	# Andamio en la fachada del edificio de cristal (sube a 10,5 m por plataformas)
	for i in 4:
		var y := 2.5 + i * 2.5
		kit.box(Vector3(79.95, y - 0.06, -73.0), Vector3(6.9, 0.12, 1.4), "wood")
		for x in [76.8, 83.1]:
			kit.box(Vector3(x, y * 0.5, -73.6), Vector3(0.08, y, 0.08), "metal", 0.0, false)
	kit.stairs(Vector3(76.8, 0, -74.5), Vector3.RIGHT, 3.5, 2.5, 1.5, "metal")
	# Fila sur (z −18..−4 y 4..18 junto al paseo): edificios bajos con terrazas
	var r3 := []
	for b in [[48, 55, 3.5, "stucco_b"], [57.5, 64, 6.5, "stucco_w"], [66, 71.4, 5.0, "stucco_o"], [74, 82, 8.5, "glass_w"], [84, 90, 4.0, "stucco_t"]]:
		building(b[0], 26, b[1], 42, b[2], b[3])
		r3.append([b[0], 26.0, b[1], 42.0, b[2]])
	roof_steps(r3)
	fire_escape_x(74, 27, 38, 8.5, -1.0)
	bridge(Vector3(64, 6.5, 33), Vector3(66, 5.0, 33), 1.2)
	# Acantilado urbano: el muelle de piedra baja al mar en x = 100 (z −75..−22)
	kit.block(Vector3(99.5, SEABED_Y, -78), Vector3(100.5, 0, -22), "rock_d")
	land_rects.append([95, -165, 100.5, -22])
	railing(Vector3(100.2, 0, -26), Vector3(100.2, 0, -46))
	launch("Azotea 18 m", Vector3(99.0, 18.0, -62))
	launch("Azotea 15 m", Vector3(99.0, 15.0, -38))

# ------------------------------------------------------------------ paseo marítimo

## Paseo desde el centro hasta la playa (z −22..22): bancos, farolas, jardineras, barandillas y
## escalones; plaza de la boya junto a la arena.
## Farola: poste fino con colisión (se puede agarrar para el giro en farola) y, de decoración,
## base, brazo curvo y luminaria con el difusor encendido. `yaw` orienta el brazo.
func street_lamp(p: Vector3, yaw := 0.0) -> void:
	kit.cyl(p + Vector3(0, 2.2, 0), 0.08, 4.4, "metal", true, Basis(), 6)
	kit.cyl(p + Vector3(0, 0.15, 0), 0.13, 0.3, "metal", false, Basis(), 6)
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var d := b * Vector3(0, 0, -1)
	kit.box_basis(p + Vector3(0, 4.42, 0) + d * 0.42, Vector3(0.05, 0.05, 0.84), b, "metal", false)
	kit.box_basis(p + Vector3(0, 4.36, 0) + d * 0.86, Vector3(0.26, 0.1, 0.46), b, "metal", false)
	kit.box_basis(p + Vector3(0, 4.3, 0) + d * 0.86, Vector3(0.22, 0.03, 0.4), b, "neon_amber", false)

func _promenade() -> void:
	kit.block(Vector3(45, 0, -22), Vector3(103, 0.03, 22), "sidewalk")
	for x in range(50, 100, 8):
		bench(Vector3(x, 0.03, -12), 0.0)
		bench(Vector3(x + 4, 0.03, 12), 0.0)
		planter(Vector3(x, 0.03, 0), Vector3(2.0, 0.7, 2.0))
		street_lamp(Vector3(x + 2, 0.03, -16), 180.0)
		bollard(Vector3(x + 6, 0.03, -6))
		bollard(Vector3(x + 6, 0.03, 6))
	# Escalinata hacia la arena y muros escalonados (tic-tac, precisiones)
	for i in 3:
		kit.block(Vector3(96 + i * 1.5, 0, -18), Vector3(97.5 + i * 1.5, 0.9 - i * 0.3, 18), "concrete")
	for z in [-19.0, 19.0]:
		kit.block(Vector3(55, 0, z - 0.4), Vector3(95, 1.1, z + 0.4), "concrete")
	# Terrazas de café: mesas (0,75 m) y sillas (0,45 m) macizas, para precisiones y saltos encima;
	# sombrillas moradas (el palo no estorba: sin colisión)
	for tc in [[62.0, -6.0], [70.0, 6.5], [78.0, -6.0], [86.0, 6.5]]:
		for k in 3:
			var c := Vector3(tc[0] + k * 2.6, 0.03, tc[1])
			cafe_table(c)
		kit.cyl(Vector3(tc[0] + 2.6, 1.3, tc[1]), 0.04, 2.6, "metal", false, Basis(), 6)
		kit.cyl(Vector3(tc[0] + 2.6, 2.55, tc[1]), 1.6, 0.12, "purple", false, Basis(), 12)
	land_rects.append([45, -22, 103, 22])
	land_rects.append([103, -22, 147, 22])        # playa (LevelBuilder)

# ------------------------------------------------------------------ industrial (norte)

## Distrito industrial x −45..75, z −160..−82: naves con azotea, contenedores apilados (1-3
## alturas), pasarelas a 5 m, tuberías, andamios, rampas y una grúa con pasarela a 12 m.
func _industrial() -> void:
	# Naves (8-12 m) con escaleras industriales
	var naves := [[-40, -150, -20, -122, 9.0], [-14, -152, 8, -128, 11.5], [14, -150, 34, -126, 8.0], [40, -152, 62, -130, 12.0]]
	for nv in naves:
		building(nv[0], nv[1], nv[2], nv[3], nv[4], "metal", {"roof": "metal", "parapet_mat": "metal"})
		kit.stairs(Vector3(nv[2] + 0.8, 0, nv[3] + 1.0), Vector3(0, 0, -1), (nv[3] - nv[1]) * 0.75, nv[4], 1.8, "metal_y")
	# Pasarelas elevadas a 5 m entre naves y torres de andamio
	for tw in [[-17, -110], [11, -112], [37, -110], [65, -112]]:
		for y in [2.5, 5.0]:
			kit.box(Vector3(tw[0], y - 0.06, tw[1]), Vector3(3.0, 0.12, 3.0), "metal")
		for c in [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(1.4, 1.4)]:
			kit.box(Vector3(tw[0] + c.x, 2.5, tw[1] + c.y), Vector3(0.1, 5.0, 0.1), "metal_y", 0.0, true)
		kit.stairs(Vector3(tw[0], 0, tw[1] + 8.5), Vector3.FORWARD, 7.0, 5.0, 1.8, "metal")
	for i in 3:
		var a := Vector3([-17, 11, 37][i] + 1.5, 5.0, [-110, -112, -110][i])
		var b := Vector3([11, 37, 65][i] - 1.5, 5.0, [-112, -110, -112][i])
		bridge(a, b, 1.1)
		railing(a + Vector3(0, 0, 0.55), b + Vector3(0, 0, 0.55))
	# Pilas de contenedores: del suelo (2,6 m) a 3 alturas (7,8 m), escalonadas para subir
	var mats := ["cont_b", "cont_r", "cont_g", "cont_w"]
	# (pilas vecinas a 0,3 m: se trepa de una a otra pegado a la pared, 2,6 m cada vez)
	var stacks := [[-36, -100, 1], [-33.3, -100, 2], [-30.6, -100, 3], [-22, -92, 1], [-8, -100, 2], [-5.3, -100, 1],
		[20, -96, 1], [22.7, -96, 2], [25.4, -96, 2], [44, -100, 1], [46.7, -100, 2], [49.4, -100, 3], [56, -92, 1]]
	var k := 0
	for s in stacks:
		for lvl in int(s[2]):
			container(Vector3(s[0], lvl * 2.6, s[1]), 0.0, mats[(k + lvl) % 4])
		k += 1
	# Contenedores tumbados en cruz (saltos laterales, precisiones)
	container(Vector3(0, 0, -88), 90.0, "cont_r")
	container(Vector3(34, 0, -86), 90.0, "cont_b")
	# Tuberías horizontales (barras para colgarse / precisión) y verticales
	kit.pipe(Vector3(-20, 3.2, -118), Vector3(14, 3.2, -118), 0.25, "metal_r")
	kit.pipe(Vector3(34, 2.2, -120), Vector3(40, 2.2, -120), 0.12, "metal")
	kit.pipe(Vector3(-45, 4.0, -126), Vector3(-40, 4.0, -126), 0.35, "metal_r")
	for x in [-10, -4, 2]:
		kit.box(Vector3(x, 1.6, -118), Vector3(0.3, 3.2, 0.3), "metal", 0.0, true)
	# Rampa y muelles de carga (1,2 m)
	kit.block(Vector3(-40, 0, -122), Vector3(-20, 1.2, -118.5), "concrete")
	kit.ramp(Vector3(-46, 0, -119.75), Vector3(-40, 1.2, -119.75), 2.5, "concrete")
	kit.block(Vector3(14, 0, -126), Vector3(34, 1.2, -122.5), "concrete")
	# Grúa pórtico (pasarela a 12 m que cruza sobre el puerto): patas con escalera
	for x in [68.0, 92.0]:
		kit.box(Vector3(x, 6.0, -140), Vector3(1.0, 12.0, 1.0), "metal_y")
		kit.box(Vector3(x, 6.0, -128), Vector3(1.0, 12.0, 1.0), "metal_y")
	kit.box(Vector3(80, 12.3, -134), Vector3(26, 0.6, 2.0), "metal_y")
	kit.box(Vector3(107, 12.3, -134), Vector3(28, 0.6, 1.4), "metal_y")      # pluma sobre el mar
	fire_escape_x(68.5, -140, -128, 12.0, 1.0, 3.0)
	kit.block(Vector3(68.6, 11.88, -138.6), Vector3(70.9, 12.0, -135.0), "metal")   # de la escalera a la pasarela
	launch("Grúa 12 m", Vector3(119, 12.6, -134))

# ------------------------------------------------------------------ puerto

func _port() -> void:
	# Muelle de piedra (borde x = 100) y pantalanes de madera sobre el agua
	kit.block(Vector3(99.5, SEABED_Y, -165), Vector3(100.5, 0, -78), "concrete_d")
	for z in [-150.0, -118.0, -92.0]:
		kit.block(Vector3(100, 0.2, z - 1.5), Vector3(132, 0.5, z + 1.5), "wood")
		for x in range(102, 132, 4):
			kit.cyl(Vector3(x, -4.0, z - 1.6), 0.18, 9.0, "wood", false)
			kit.cyl(Vector3(x, -4.0, z + 1.6), 0.18, 9.0, "wood", false)
		bollard(Vector3(130, 0.5, z))
	# Barcos amarrados (cubierta pisable a 1,2 m, cabina a 3 m)
	for bt in [[116, -146.6], [122, -114.6], [110, -95.4]]:       # atracados pegados a los pantalanes
		kit.box(Vector3(bt[0], 0.4, bt[1]), Vector3(9.0, 1.6, 3.4), "stucco_w")
		kit.box(Vector3(bt[0] - 1.0, 2.1, bt[1]), Vector3(3.5, 1.8, 2.4), "glass_w")
	# Bolardos y barandilla del muelle
	for z in range(-160, -80, 6):
		bollard(Vector3(98.8, 0, z))
	launch("Muelle 0,5 m", Vector3(131, 0.5, -118))

# ------------------------------------------------------------------ residencial (oeste)

## Barrio residencial x −110..−48: casas de 1 a 4 plantas con balcones (losas pisables a cada
## planta), garajes, patios con muros y vallas, escaleras exteriores y terrazas.
func _residential() -> void:
	var cols := ["stucco_w", "stucco_o", "stucco_t", "stucco_b"]
	var z := -74.0
	var row := 0
	while z < 40.0:
		var x := -108.0
		var col := 0
		while x < -52.0:
			var w := rng.randf_range(7.0, 10.0)
			var floors := 1 + (row + col) % 4
			var h := 3.0 * floors
			var d := 9.0
			building(x, z, x + w, z + d, h, cols[(row + col) % 4], {"roof": "terracotta" if floors <= 2 else "concrete", "props": floors >= 3})
			# Balcones en la fachada sur a cada planta (1,2 m de vuelo, barandilla baja)
			for f in range(1, floors):
				var by := 3.0 * f
				kit.box(Vector3(x + w * 0.5, by - 0.1, z + d + 0.6), Vector3(w * 0.5, 0.2, 1.2), "concrete")
				kit.box(Vector3(x + w * 0.5, by + 0.45, z + d + 1.15), Vector3(w * 0.5, 0.7, 0.06), "metal", 0.0, true)
			# Garaje / anexo bajo (2,6 m) y muro de patio (1,2 m) entre casas
			kit.block(Vector3(x + w, 0, z + 1.0), Vector3(x + w + 2.2, 2.6, z + 6.0), "concrete")
			kit.block(Vector3(x + w, 0, z + 6.0), Vector3(x + w + 0.3, 1.2, z + d), "stucco_w")
			# Escalera exterior en las casas de 2 o más plantas
			# Escalera exterior hasta la azotea (casas de 2 plantas, típica mediterránea)
			if floors == 2:
				kit.stairs(Vector3(x + 0.3, 0, z - 0.85), Vector3.RIGHT, w - 0.6, h, 1.5, "stucco_w")
			x += w + 3.0
			col += 1
		# Calle entre manzanas: vallas, contenedores de basura, bancos, bolardos
		var sz := z + 9.0 + 5.0
		for xx in range(-104, -50, 9):
			kit.box(Vector3(xx, 0.6, sz), Vector3(1.6, 1.2, 1.0), "cont_g")
			railing(Vector3(xx + 3.0, 0, sz - 1.2), Vector3(xx + 6.0, 0, sz - 1.2))
		z += 9.0 + 10.0
		row += 1
	# Patio interior con bancos y jardineras
	for p in [Vector3(-80, 0, -30), Vector3(-70, 0, 8)]:
		planter(p, Vector3(3.0, 0.8, 3.0))
		bench(p + Vector3(3.0, 0, 0), 90.0)

# ------------------------------------------------------------------ parque urbano (sur)

## Parque x −45..45, z 50..104: terrazas a distintas alturas (desniveles), muros, rocas, barras
## horizontales y estructuras de juego para movimientos fluidos.
func _urban_park() -> void:
	# Terrazas escalonadas con escaleras y muros de contención (0,6 · 1,2 · 2,0 m)
	kit.block(Vector3(-40, 0, 62), Vector3(-10, 0.6, 76), "concrete")
	kit.block(Vector3(-36, 0.6, 66), Vector3(-16, 1.2, 76), "concrete")
	kit.block(Vector3(-32, 1.2, 70), Vector3(-20, 2.0, 76), "grass")
	kit.stairs(Vector3(-13, 0, 58), Vector3(0, 0, 1), 3.0, 0.6, 3.0, "concrete")
	# Rocas del parque (saltos de precisión entre ellas)
	for r in [[5, 60, 1.0], [8, 63.5, 1.4], [11.5, 61, 0.8], [14, 65, 1.8], [17.5, 62.5, 1.2]]:
		kit.rock(Vector3(r[0], r[2] * 0.5, r[1]), Vector3(1.6, r[2], 1.6), "rock", rng.randf() * 90.0)
	# Barras horizontales (calistenia / lache / precisión)
	for i in 4:
		var x := 24.0 + i * 3.0
		kit.box(Vector3(x, 2.2 + i * 0.25, 70), Vector3(0.06, 0.06, 2.4), "metal")
		for zz in [68.8, 71.2]:
			kit.box(Vector3(x, (2.2 + i * 0.25) * 0.5, zz), Vector3(0.08, 2.2 + i * 0.25, 0.08), "metal", 0.0, true)
	# Estructura de juego: plataformas a 1,5 y 3 m con tobogán (rampa) y red (muro)
	kit.block(Vector3(-6, 0, 86), Vector3(-2, 1.5, 90), "wood")
	kit.block(Vector3(-2, 0, 86), Vector3(2, 3.0, 90), "wood")
	kit.ramp(Vector3(6, 0, 88), Vector3(2, 3.0, 88), 1.2, "purple")
	# Muros y bancos dispersos
	for m in [[-30, 90, 6, 0.9], [20, 88, 4, 1.4], [32, 96, 8, 0.6]]:
		kit.block(Vector3(m[0] - m[2] * 0.5, 0, m[1] - 0.3), Vector3(m[0] + m[2] * 0.5, m[3], m[1] + 0.3), "concrete")
	for b in [Vector3(-20, 0, 55), Vector3(0, 0, 55), Vector3(20, 0, 55), Vector3(36, 0, 80)]:
		bench(b, 0.0)
	for t in [Vector3(-42, 0, 54), Vector3(-26, 0, 98), Vector3(10, 0, 100), Vector3(40, 0, 60), Vector3(28, 0, 102)]:
		tree(t, "pine", rng.randf_range(0.9, 1.3))

# ------------------------------------------------------------------ spot de parkour

## Borde morado (identidad del juego) pegado a la cara de una pieza: tira fina sin colisión.
func purple_edge(a: Vector3, b: Vector3) -> void:
	kit.block(a, b, "purple", false)

## Foso de arena a ras de suelo para caer de los mortales (recepción blanda).
func sand_pit(x0: float, z0: float, x1: float, z1: float) -> void:
	kit.block(Vector3(x0, -0.4, z0), Vector3(x1, 0.02, z1), "sand")
	kit.block(Vector3(x0 - 0.25, 0, z0 - 0.25), Vector3(x1 + 0.25, 0.12, z0), "wood", false)
	kit.block(Vector3(x0 - 0.25, 0, z1), Vector3(x1 + 0.25, 0.12, z1 + 0.25), "wood", false)
	info.sand.append(AABB(Vector3(x0, -1.0, z0), Vector3(x1 - x0, 2.0, z1 - z0)))

## SPOT DE PARKOUR del mirador (x 50..94, z 54..92, junto a la costa): zonas pensadas para cada
## movimiento, con carrerilla y espacio para caer. De norte a sur:
##   A · línea de Kong (cajas de 1,1 m) y barandilla · B · precisiones (bloques que se separan y
##   suben) · C · mortales: caja de 1 m, torre de 2,5 m y torre de 4 m con fosos de arena ·
##   D · muro de 3,2 m (wall run, wall flip, tic-tac), muro de 2 m para subir y hueco de 3 m entre
##   plataformas con arena debajo.
# ------------------------------------------------------------------ parque de barras y vallas

## PARQUE DE BARRAS Y VALLAS (plaza vacía de Urban City, x −46..−4, z −78..−16): filas largas para
## practicar lanzarse de una barra a otra (lache), soltarse con mortal y saltos de precisión encima
## de vallas y barras. Barras convencionales de 2 m; vallas finas de 1 m y 0,6 m. Cada fila con su
## separación (fija o creciente) para medir hasta dónde llegas.
const PARK_BAR_H := 2.5
func _bar_rail_park() -> void:
	kit.block(Vector3(-46, -0.2, -78), Vector3(-4, 0.02, -16), "concrete")
	# Mitad norte: filas de barras (x −41, −34, −27) y de vallas de 1 m (x −20, −14, −8)
	_park_row(-41.0, -74.0, [2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5], "bar")
	_park_row(-34.0, -74.0, [3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0, 3.0], "bar")
	_park_row(-27.0, -74.0, [2.0, 2.5, 3.0, 3.5, 3.0, 2.5], "bar")
	_park_row(-20.0, -74.0, [1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5], "rail", 1.0)
	_park_row(-14.0, -74.0, [2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0], "rail", 1.0)
	_park_row(-8.0, -74.0, [1.5, 2.0, 2.0, 2.5, 2.5, 3.0, 3.0, 3.5], "rail", 1.0)
	# Mitad sur: vallas bajas, valla-barra alternas, vallas largas de equilibrio, vallas a 2,5 y
	# 3 m y barras a 3,5 m (lache largo). Termina en z −27: deja libre la calle del centro al
	# residencial (z −26..−16)
	_park_row(-41.0, -44.0, [2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0], "rail", 0.6)
	var z := -44.0
	for i in 6:
		if i % 2 == 0:
			_park_bar(Vector3(-35.5, 0, z), Vector3(-32.5, 0, z))
		else:
			_park_rail(Vector3(-35.25, 0, z), Vector3(-32.75, 0, z), 1.0)
		z += 3.0
	for xx in [-29.0, -27.0, -25.0]:
		_park_rail(Vector3(xx, 0, -44.0), Vector3(xx, 0, -36.0), 1.0 if xx != -27.0 else 0.6)
		_park_rail(Vector3(xx, 0, -34.0), Vector3(xx, 0, -28.0), 1.2 if xx != -27.0 else 0.8)
	_park_row(-20.0, -44.0, [2.5, 2.5, 2.5, 2.5, 2.5, 2.5], "rail", 1.0)
	_park_row(-14.0, -44.0, [3.0, 3.0, 3.0, 3.0, 3.0], "rail", 1.0)
	_park_row(-8.0, -44.0, [3.5, 3.5, 3.5, 3.5], "bar")
	var lb := Label3D.new()
	lb.text = "BAR & RAIL PARK"
	lb.font_size = 160
	lb.pixel_size = 0.01
	lb.modulate = Color(0.75, 0.6, 1.0)
	lb.outline_size = 24
	lb.position = Vector3(-25.0, 4.2, -15.6)
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y       # se lee bien desde cualquier lado
	kit.root.add_child(lb)

## Fila de barras o vallas atravesadas al camino (a lo largo de x, 3 m / 2,5 m de ancho) que
## avanza en +z; `gaps` = separación hasta la siguiente.
func _park_row(x: float, z0: float, gaps: Array, kind: String, h := PARK_BAR_H) -> void:
	var z := z0
	var n := gaps.size() + 1
	if kind == "bar":
		kit.block(Vector3(x - 2.2, 0.02, z0 - 1.5), Vector3(x + 2.2, 0.06, z0 + _sum(gaps) + 1.5), "rubber")
	for i in n:
		if kind == "bar":
			_park_bar(Vector3(x - 1.5, 0, z), Vector3(x + 1.5, 0, z))
		else:
			_park_rail(Vector3(x - 1.25, 0, z), Vector3(x + 1.25, 0, z), h)
		if i < gaps.size():
			z += float(gaps[i])

func _sum(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += float(v)
	return t

## Barra de 2 m (tubo de acero de 3 cm) con dos postes amarillos.
func _park_bar(a: Vector3, b: Vector3) -> void:
	kit.pipe(a + Vector3.UP * (PARK_BAR_H - 0.03), b + Vector3.UP * (PARK_BAR_H - 0.03), 0.03, "steel", true)
	for e in [a, b]:
		kit.box(e + Vector3(0, PARK_BAR_H * 0.5, 0), Vector3(0.08, PARK_BAR_H, 0.08), "metal_y", 0.0, true)
	spot("bar", (a + b) * 0.5)

## Valla fina a la altura `h`: tubo de 3 cm arriba (para posarse y caminar en equilibrio) y postes.
func _park_rail(a: Vector3, b: Vector3, h: float) -> void:
	kit.pipe(a + Vector3.UP * (h - 0.03), b + Vector3.UP * (h - 0.03), 0.03, "steel", true)
	var n := maxi(int(a.distance_to(b) / 2.0), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		kit.box(p + Vector3(0, (h - 0.06) * 0.5, 0), Vector3(0.05, h - 0.06, 0.05), "steel", 0.0, true)
	spot("rail", (a + b) * 0.5)

func _parkour_spot() -> void:
	# Suelo de hormigón del spot (se distingue del prado) con borde morado
	kit.block(Vector3(50, -0.2, 53), Vector3(94, 0.02, 93), "concrete")
	# A · Kong: cuatro cajas en línea (se pueden encadenar kongs y dobles kongs) y barandilla
	for i in 4:
		var x := 55.0 + i * 4.2
		kit.block(Vector3(x, 0, 56.5), Vector3(x + 1.2 + (0.6 if i == 2 else 0.0), 1.1, 59.5), "obstacle")
		purple_edge(Vector3(x, 1.1, 56.48), Vector3(x + 1.2 + (0.6 if i == 2 else 0.0), 1.14, 56.5))
		spot("box", Vector3(x + 0.6, 0, 58.0))
	railing(Vector3(74, 0, 56.8), Vector3(74, 0, 59.2))
	railing(Vector3(77, 0, 56.8), Vector3(77, 0, 59.2))
	kit.block(Vector3(81, 0, 56.5), Vector3(85, 1.6, 59.5), "concrete")        # muro para kong up / subir
	# B · Precisión: bloques de 0,7 m que se separan cada vez más y luego suben
	var px := [54.0, 56.0, 58.4, 61.2, 64.4, 67.2, 69.8, 72.6]
	var ph := [0.8, 0.8, 0.8, 0.8, 0.8, 1.3, 1.8, 1.3]
	for i in px.size():
		kit.block(Vector3(px[i], 0, 63.5), Vector3(px[i] + 0.7, ph[i], 64.2), "concrete")
		purple_edge(Vector3(px[i], ph[i] - 0.05, 63.48), Vector3(px[i] + 0.7, ph[i], 63.5))
	# C1 · Caja de mortales de 1 m con foso de arena delante (mortales parado y con carrerilla)
	kit.block(Vector3(52, 0, 69), Vector3(57, 1.0, 77), "concrete")
	purple_edge(Vector3(56.98, 0.0, 69), Vector3(57.02, 1.0, 77))
	kit.stairs(Vector3(52, 0, 79.5), Vector3(0, 0, -1), 2.5, 1.0, 2.0, "concrete")
	sand_pit(57.2, 69, 66, 77)
	# C2 · Torre de 2,5 m: se sube por la escalera de atrás y se salta al foso (dobles con altura)
	kit.block(Vector3(72, 0, 69.5), Vector3(76, 2.5, 76.5), "concrete")
	purple_edge(Vector3(71.98, 2.3, 69.5), Vector3(72.02, 2.5, 76.5))
	kit.stairs(Vector3(81, 0, 73), Vector3.LEFT, 5.0, 2.5, 2.0, "metal")
	sand_pit(66.4, 69, 71.8, 77)
	# C3 · Torre de 4 m (mortales dobles y triples) con foso grande
	kit.block(Vector3(84, 0, 81), Vector3(88, 4.0, 88), "concrete")
	purple_edge(Vector3(83.98, 3.8, 81), Vector3(84.02, 4.0, 88))
	kit.stairs(Vector3(93.5, 0, 84.5), Vector3.LEFT, 5.5, 4.0, 2.0, "metal")
	sand_pit(74, 80.5, 83.8, 88.5)
	launch_points["Spot 4 m"] = {"pos": Vector3(84.3, 4.0, 84.5), "h": 4.0, "land": true}
	launch_points["Spot 2,5 m"] = {"pos": Vector3(72.3, 2.5, 73), "h": 2.5, "land": true}
	# D · Muros: 3,2 m largo (wall run a lo largo, wall flip de cara), 2 m (subir) y tic-tac
	kit.block(Vector3(52, 0, 90.6), Vector3(66, 3.2, 91.2), "facade_w")
	spot("wall", Vector3(59, 0, 90.0))
	purple_edge(Vector3(52, 3.2, 90.6), Vector3(66, 3.24, 91.2))
	kit.block(Vector3(52, 0, 83), Vector3(53.2, 2.0, 87), "concrete")
	kit.block(Vector3(60, 0, 85.5), Vector3(64, 0.9, 86.1), "concrete")      # muro bajo junto al alto (tic-tac)
	# Hueco de 3 m entre dos plataformas de 2 m con arena debajo
	kit.block(Vector3(56, 0, 81.5), Vector3(59, 2.0, 84.5), "concrete")
	kit.stairs(Vector3(57.5, 0, 89.5), Vector3(0, 0, -1), 5.0, 2.0, 1.6, "metal")
	kit.block(Vector3(62, 0, 81.5), Vector3(65, 2.0, 84.5), "concrete")
	sand_pit(59.2, 81.5, 61.8, 84.5)
	purple_edge(Vector3(58.98, 1.8, 81.5), Vector3(59.02, 2.0, 84.5))
	purple_edge(Vector3(61.98, 1.8, 81.5), Vector3(62.02, 2.0, 84.5))
	# Bancos y farolas alrededor
	for z in [55.0, 67.0, 79.0]:
		bench(Vector3(91.5, 0.02, z), 90.0)
	for z in [61.0, 73.0]:
		street_lamp(Vector3(92.6, 0.02, z), -90.0)
	info.spawns["spot"] = [Vector3(70, 0.1, 66.5), Vector3.LEFT]

# ------------------------------------------------------------------ cascadas y pozas

## Zona interior x −40..44, z 104..166: terrazas de roca a 0, 4, 9 y 15 m con pozas profundas y
## cascadas entre ellas. Saltos de 5, 6, 9 y 15 m. Se sube por senderos excavados en la roca.
func _cascades() -> void:
	# Poza baja (superficie −0,2, 5 m de profundidad) al pie de todo
	kit.block(Vector3(-40, -5.5, 105), Vector3(44, -5.0, 128), "seabed")
	kit.block(Vector3(-40, -5.0, 105), Vector3(-34, 0, 128), "rock")
	kit.block(Vector3(38, -5.0, 105), Vector3(44, 0, 128), "rock")
	kit.block(Vector3(-34, -5.0, 105), Vector3(38, -3.0, 105.4), "rock")
	water(Vector3(-34, -5.0, 105), Vector3(38, -0.2, 128))
	_pool_surface(Vector3(2, -0.2, 116.5), Vector2(72, 23))
	# Orilla de roca baja para salir del agua (asoma 0,2 m sobre la superficie)
	kit.rock(Vector3(-20, -0.5, 106.0), Vector3(14, 1.0, 1.6), "rock")
	# Terraza 1 (y 4) con poza media (superficie 3,8, 4 m de profundidad)
	massif(-40, 128, 44, 132, 4.0, false)
	kit.block(Vector3(-30, -1.4, 132), Vector3(20, -1.2, 146), "seabed")
	massif(-40, 132, -30, 146, 4.0, false)
	massif(20, 132, 44, 146, 4.0, false)
	water(Vector3(-30, -1.2, 132), Vector3(20, 3.8, 146))
	_pool_surface(Vector3(-5, 3.8, 139), Vector2(50, 14))
	# Terraza 2 (y 9) con poza alta (superficie 8,8)
	massif(-40, 146, 44, 150, 9.0, false)
	kit.block(Vector3(-20, 3.6, 150), Vector3(10, 3.8, 158), "seabed")
	massif(-40, 150, -20, 158, 9.0, false)
	massif(10, 150, 44, 158, 9.0, false)
	water(Vector3(-20, 3.8, 150), Vector3(10, 8.8, 158))
	_pool_surface(Vector3(-5, 8.8, 154), Vector2(30, 8))
	# Terraza 3 (y 15): fuente de la cascada y punto de salto más alto
	massif(-40, 158, 44, 168, 15.0, false)
	massif(-46, 168, 44, 214, 15.0, false)
	# Cascadas (cortinas de agua animadas) entre terrazas
	_waterfall(Vector3(-5, 15.0, 158.2), 10.0, 6.2)
	_waterfall(Vector3(-5, 9.0, 146.2), 14.0, 5.2)
	_waterfall(Vector3(-5, 4.0, 128.2), 18.0, 4.2)
	# Salientes de salto (rebasan el borde para caer en la poza de abajo)
	kit.rock(Vector3(-15, 14.6, 157), Vector3(3.0, 0.8, 3.0), "rock")
	launch("Cascada 15 m", Vector3(-15, 15.0, 156.2))
	kit.rock(Vector3(15, 8.6, 145), Vector3(3.0, 0.8, 3.0), "rock")
	launch("Cascada 9 m", Vector3(15, 9.0, 144.2))
	kit.rock(Vector3(25, 3.6, 127.4), Vector3(3.0, 0.8, 2.0), "rock")
	launch("Poza 4 m", Vector3(25, 4.0, 126.8))
	# Senderos excavados: escalones de roca en el lado este (subida natural)
	kit.stairs(Vector3(41, 0, 106), Vector3(0, 0, 1), 22.0, 4.0, 3.0, "rock")
	kit.stairs(Vector3(41, 4.0, 139), Vector3(0, 0, 1), 7.0, 5.0, 3.0, "rock")
	kit.stairs(Vector3(41, 9.0, 151), Vector3(0, 0, 1), 7.0, 6.0, 3.0, "rock")
	# Bloques para escalar en la pared oeste (de la terraza de 4 m a la de 9 m con las manos)
	for i in 3:
		var bh := 1.6 * (i + 1)
		kit.rock(Vector3(-36, 4.0 + bh * 0.5, 140.5 + i * 2.0), Vector3(3.0, bh, 2.0), "rock_d", 0.0, true, 0.1)
	for t in [Vector3(-38, 15, 162), Vector3(-20, 15, 166), Vector3(30, 15, 164), Vector3(42, 9, 152), Vector3(-38, 4, 138)]:
		tree(t, "pine", rng.randf_range(1.0, 1.4))

func _pool_surface(c: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = int(size.x / 4.0)
	pm.subdivide_depth = int(size.y / 4.0)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = SEA_MAT
	m.set_shader_parameter("shallow", Color(0.2, 0.62, 0.6))
	m.set_shader_parameter("deep", Color(0.06, 0.3, 0.36))
	m.set_shader_parameter("wave_height", 0.03)
	m.set_shader_parameter("depth_override", 0.55)
	mi.material_override = m
	mi.position = c
	kit.root.add_child(mi)

## Cortina de agua animada (sin colisión) de ancho w y alto h, desde `top` hacia abajo.
func _waterfall(top: Vector3, w: float, h: float) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	mi.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/waterfall.gdshader")
	mi.material_override = m
	mi.position = top + Vector3(0, -h * 0.5, -0.3)
	mi.rotation_degrees.y = 180.0
	kit.root.add_child(mi)
	# Espuma al pie
	var foam := CPUParticles3D.new()
	foam.amount = 24
	foam.lifetime = 1.2
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	foam.emission_box_extents = Vector3(w * 0.5, 0.1, 0.5)
	foam.direction = Vector3(0, 1, -0.4)
	foam.spread = 25.0
	foam.initial_velocity_min = 1.0
	foam.initial_velocity_max = 2.4
	foam.gravity = Vector3(0, -6, 0)
	foam.scale_amount_min = 0.3
	foam.scale_amount_max = 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.25; sm.height = 0.5; sm.radial_segments = 6; sm.rings = 3
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.92, 0.96, 1.0, 0.8)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = fm
	foam.mesh = sm
	foam.position = top + Vector3(0, -h + 0.1, -0.8)
	kit.root.add_child(foam)

# ------------------------------------------------------------------ costa y acantilados

## Costa de piedra caliza x 45..142, z 45..212: precipicios y senderos que suben hacia el sur,
## salientes de salto a 3, 5, 8, 10, 15, 20, 25 y 30 m y tres calas distintas.
func _coast() -> void:
	# Prado costero (y 0) y primeras rocas junto al mar
	massif(100, 45, 128, 58, 2.5)                                     # 3 m
	launch("Roca 3 m", Vector3(127, 2.5, 51))
	massif(100, 58, 116, 68, 4.5)                                     # 5 m
	massif(116, 58, 128, 68, 7.5)                                     # 8 m (pináculo)
	launch("Roca 5 m", Vector3(114, 4.5, 67.5))
	launch("Pináculo 8 m", Vector3(122, 7.5, 67.5))
	kit.stairs(Vector3(96, 0, 50), Vector3.RIGHT, 4.0, 2.5, 3.0, "rock")
	kit.stairs(Vector3(104, 2.5, 55), Vector3(0, 0, 1), 3.0, 2.0, 2.5, "rock")
	for i in 2:
		var rh := 1.5 * (i + 1)
		kit.rock(Vector3(112.5 + i * 1.6, 4.5 + rh * 0.5, 64.0), Vector3(1.6, rh, 1.6), "rock_d")
	# CALA 1 (z 68..96): agua turquesa, playita al oeste, rocas que asoman, cueva al sur
	kit.block(Vector3(100, SEABED_Y, 68), Vector3(110, -3.0, 96), "seabed")
	kit.ramp(Vector3(101, 0.0, 82), Vector3(112, -2.2, 82), 26.0, "sand", 0.6)
	kit.block(Vector3(100, -3.0, 68), Vector3(103, 0.0, 96), "sand")
	water(Vector3(103, SEABED_Y, 68), Vector3(140, SEA_Y, 96))
	land_rects.append([100, 68, 106, 96])
	info.sand.append(AABB(Vector3(100, -3.0, 68), Vector3(12, 4.0, 28)))
	for r in [[125, 80, 1.3], [132, 86, 1.3], [118, 90, 0.8]]:
		kit.rock(Vector3(r[0], (r[2] + SEABED_Y) * 0.5, r[1]), Vector3(2.2, r[2] - SEABED_Y, 2.4), "rock_d", rng.randf() * 60.0)
	# Sur de la cala 1: macizo de 10 m con una cueva marina debajo (hueco de 4 m de alto)
	massif(96, 96, 120, 112, 9.5)
	massif(132, 96, 140, 112, 9.5)
	kit.rock(Vector3(126, 6.75, 104), Vector3(12, 5.5, 16), "rock_d")                 # techo de la cueva
	kit.block(Vector3(120, SEABED_Y, 104), Vector3(132, -6.0, 112), "seabed")
	water(Vector3(120, SEABED_Y, 96), Vector3(132, SEA_Y, 112))
	launch("Cala 10 m", Vector3(110, 9.5, 96.6))
	# Mirador de 15 m (z 112..122) con escalones excavados desde la cala
	massif(96, 112, 140, 122, 14.5)
	launch("Mirador 15 m", Vector3(138, 14.5, 117))
	kit.stairs(Vector3(98, 9.5, 108), Vector3(0, 0, 1), 4.0, 5.0, 2.5, "rock")
	# CALA 2 (z 122..146): paredes verticales de 15 y 20 m y un arco de roca en la boca
	massif(96, 122, 112, 146, 14.5)
	kit.block(Vector3(112, SEABED_Y, 122), Vector3(140, SEABED_Y + 0.5, 146), "seabed")
	water(Vector3(112, SEABED_Y, 122), Vector3(140, SEA_Y, 146))
	kit.rock(Vector3(138.5, 9.5, 134), Vector3(3.0, 3.0, 26), "rock")                # arco (pasarela natural a 11 m)
	launch("Arco 11 m", Vector3(138.5, 11.0, 134))
	launch("Pared 15 m", Vector3(111.4, 14.5, 134))
	massif(96, 146, 140, 160, 19.5)                                   # 20 m
	launch("Acantilado 20 m", Vector3(126, 19.5, 146.4))
	kit.stairs(Vector3(98, 14.5, 140), Vector3(0, 0, 1), 6.0, 5.0, 2.5, "rock")
	# Precipicios: cornisa de 25 m
	massif(96, 160, 140, 170, 24.5)
	kit.stairs(Vector3(98, 19.5, 155), Vector3(0, 0, 1), 6.0, 5.0, 2.5, "rock")
	launch("Cornisa 25 m", Vector3(138.6, 24.5, 165))
	# CALA 3 (z 170..196): cala profunda bajo la Punta
	massif(92, 170, 108, 196, 19.5)
	kit.block(Vector3(108, SEABED_Y, 170), Vector3(140, SEABED_Y + 0.5, 196), "seabed")
	water(Vector3(108, SEABED_Y, 170), Vector3(142, SEA_Y, 196))
	launch("Cala 20 m", Vector3(107.4, 19.5, 183))
	# LA PUNTA (30 m): promontorio con un saliente que vuela sobre la cala 3
	massif(108, 196, 142, 214, 29.5)
	kit.rock(Vector3(125, 28.9, 194.5), Vector3(8.0, 1.2, 3.0), "rock")
	launch("La Punta 30 m", Vector3(125, 29.5, 193.4))
	# Sendero interior (x 45..96): plateaus que suben hacia el sur, enlazados por escalones en la
	# roca y repisas para escalar; conecta con la cascada (15 m) y con cada mirador
	kit.block(Vector3(44, -3.0, 105), Vector3(100, 0.0, 214), "grass")
	massif(44, 105, 96, 112, 9.5, false)
	massif(44, 112, 60, 146, 9.5, false)
	massif(60, 112, 96, 146, 14.5, false)
	massif(44, 146, 96, 170, 19.5, false)
	massif(44, 170, 92, 214, 24.5, false)
	massif(85, 196, 108, 214, 29.5, false)
	kit.stairs(Vector3(70, 0, 96), Vector3(0, 0, 1), 9.0, 9.5, 3.0, "rock")
	kit.stairs(Vector3(70, 9.5, 105), Vector3(0, 0, 1), 7.0, 5.0, 3.0, "rock")
	kit.stairs(Vector3(80, 14.5, 140), Vector3(0, 0, 1), 6.0, 5.0, 3.0, "rock")
	kit.stairs(Vector3(38, 15.0, 163), Vector3.RIGHT, 6.0, 4.5, 3.0, "rock")
	kit.stairs(Vector3(64, 19.5, 161), Vector3(0, 0, 1), 9.0, 5.0, 3.0, "rock")
	kit.stairs(Vector3(90, 24.5, 187), Vector3(0, 0, 1), 9.0, 5.0, 2.5, "rock")
	# Bloques de escalada (ruta alternativa de 9,5 a 14,5 m con subidas de 1,3 m)
	for i in 4:
		var bh := 1.3 * (i + 1)
		kit.rock(Vector3(58.5, 9.5 + bh * 0.5, 120 + i * 2.0), Vector3(3.0, bh, 2.0), "rock_d", 0.0, true, 0.1)
	for t in [Vector3(80, 9.5, 108), Vector3(70, 14.5, 125), Vector3(88, 14.5, 140), Vector3(60, 19.5, 165),
			Vector3(75, 24.5, 190), Vector3(100, 29.5, 208)]:
		tree(t, "pine", rng.randf_range(1.0, 1.5))
	# Tierra entre la playa y la costa (z 22..45) es mar; borde de rocas al pie del prado
	for z in range(56, 94, 7):
		kit.rock(Vector3(97.5, 0.4, z), Vector3(2.4, 0.8, 2.4), "rock_d", rng.randf() * 90.0)

# ------------------------------------------------------------------ mar

func _sea() -> void:
	# El fondo, el agua y la superficie del mar alrededor de la isla los pone IslandBuilder (terreno
	# de la costa); aquí quedan la rampa de arena de la playa del este y las rocas de los acantilados.
	kit.block(Vector3(100.5, SEABED_Y - 1.0, 22), Vector3(140, SEABED_Y, 45), "seabed")
	kit.ramp(Vector3(147, 0.0, 0), Vector3(160, -3.5, 0), 44.0, "sand", 0.8)
	kit.ramp(Vector3(125, 0.0, 22), Vector3(125, -3.5, 32), 44.0, "sand", 0.8)
	_shore_rocks()

## Rocas al pie de los acantilados, a ras de agua (asoman 0,2-1,2 m): dan textura a la costa y
## sirven para salir del mar subiéndose a ellas.
func _shore_rocks() -> void:
	var cliffs := land_rects.filter(func(r): return r[0] >= 96.0 and r[1] >= 45.0)
	for lr in cliffs:
		var edges := [[Vector2(lr[0], lr[1]), Vector2(lr[2], lr[1]), Vector2(0, -1)],
			[Vector2(lr[0], lr[3]), Vector2(lr[2], lr[3]), Vector2(0, 1)],
			[Vector2(lr[0], lr[1]), Vector2(lr[0], lr[3]), Vector2(-1, 0)],
			[Vector2(lr[2], lr[1]), Vector2(lr[2], lr[3]), Vector2(1, 0)]]
		for e in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var n: Vector2 = e[2]
			var steps := int(a.distance_to(b) / 5.0)
			for i in steps:
				var q := a.lerp(b, (i + 0.5) / steps) + n * rng.randf_range(0.6, 1.8)
				if not _in_open_water(q) or rng.randf() < 0.3 or _near_launch(q, 9.0):
					continue
				var sz := Vector3(rng.randf_range(1.6, 3.4), 0.0, rng.randf_range(1.6, 3.2))
				var top := SEA_Y + rng.randf_range(0.2, 1.2)
				sz.y = top - (SEA_Y - 2.5)
				kit.rock(Vector3(q.x, top - sz.y * 0.5, q.y), sz, "rock_d", rng.randf() * 90.0, true, 0.2)

func _near_launch(q: Vector2, r: float) -> bool:
	for k in launch_points:
		var p: Vector3 = launch_points[k].pos
		if Vector2(p.x, p.z).distance_to(q) < r:
			return true
	return false

func _in_open_water(q: Vector2) -> bool:
	for lr in land_rects:
		if q.x > lr[0] - 0.3 and q.x < lr[2] + 0.3 and q.y > lr[1] - 0.3 and q.y < lr[3] + 0.3:
			return false
	for w in info.water:
		if absf(w.end.y - SEA_Y) < 0.01 and q.x > w.position.x and q.x < w.end.x and q.y > w.position.z and q.y < w.end.z:
			return true
	return false

## Superficie del mar: malla con color de vértice según la distancia a tierra (turquesa en la
## orilla y en las calas, azul oscuro mar adentro) y espuma junto a las rocas.
func _sea_surface(r: Rect2, step: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(r.size.x / step)
	var nz := int(r.size.y / step)
	var cols := []
	for j in nz + 1:
		var row := []
		for i in nx + 1:
			var x := r.position.x + i * step
			var z := r.position.y + j * step
			var d := _dist_land(x, z)
			row.append(Color(clampf(d / 28.0, 0.0, 1.0), clampf(1.0 - d / 3.5, 0.0, 1.0), 0.0))
		cols.append(row)
	for j in nz:
		for i in nx:
			var x0 := r.position.x + i * step
			var z0 := r.position.y + j * step
			var p := [Vector3(x0, SEA_Y, z0), Vector3(x0 + step, SEA_Y, z0), Vector3(x0 + step, SEA_Y, z0 + step), Vector3(x0, SEA_Y, z0 + step)]
			var c := [cols[j][i], cols[j][i + 1], cols[j + 1][i + 1], cols[j + 1][i]]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(c[k]); st.set_normal(Vector3.UP)
				st.add_vertex(p[k])
	var mi := MeshInstance3D.new()
	st.index()   # vértices compartidos (sin índice, cada vértice se repetía ~6 veces)
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = SEA_MAT
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Sea"
	kit.root.add_child(mi)

func _dist_land(x: float, z: float) -> float:
	var best := 999.0
	for lr in land_rects:
		var dx := maxf(maxf(lr[0] - x, x - lr[2]), 0.0)
		var dz := maxf(maxf(lr[1] - z, z - lr[3]), 0.0)
		best = minf(best, sqrt(dx * dx + dz * dz))
	return best

# ------------------------------------------------------------------ límites

## Bordes del mundo: colinas/muros donde acaba el mapa (no se cae al vacío) y colisión invisible
## alta sobre ellos. El mar sí se puede cruzar nadando hasta el horizonte cercano.
func _boundaries() -> void:
	# La ciudad es una isla (IslandBuilder): costa y mar alrededor, colisión invisible solo mar
	# adentro. Las colinas del sur son prados de la isla y se recorren.
	pass

# ------------------------------------------------------------------ vegetación

## Árboles mediterráneos (pinos y palmeras) con MultiMesh: dos llamadas de dibujo para todos.
## El tronco tiene colisión (fino); la copa solo frena a la cámara.
func _vegetation(parent: Node3D) -> void:
	for x in range(52, 98, 12):
		tree(Vector3(x, 0.03, 18), "palm", 1.0)
		tree(Vector3(x + 6, 0.03, -18), "palm", 1.1)
	# Calles del barrio residencial: palmeras y pinos alternos entre los contenedores
	for zr in [-60, -41, -3, 16, 35]:
		for i in range(6):
			var xx := -104 + i * 9 + 7.5
			tree(Vector3(xx, 0.0, zr + 2.4), "palm" if i % 2 == 0 else "pine", rng.randf_range(0.85, 1.15))
	# Acera entre el centro y el barrio: fila de palmeras
	for z in range(2, 42, 8):
		tree(Vector3(-47.0, 0.03, z), "palm", rng.randf_range(0.9, 1.2))
	if trees.is_empty():
		return
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12; trunk.bottom_radius = 0.2; trunk.height = 1.0; trunk.radial_segments = 6; trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radius = 1.0; crown.height = 1.4; crown.radial_segments = 8; crown.rings = 4
	var pines := []
	var palms := []
	for t in trees:
		(palms if t[1] == "palm" else pines).append(t)
	var mm_t := _multimesh(trunk, trees.size())
	var mm_c := _multimesh(crown, pines.size())
	var mm_p := _multimesh(_palm_fronds(), palms.size())
	var ic := 0
	var ip := 0
	for i in trees.size():
		var p: Vector3 = trees[i][0]
		var palm: bool = trees[i][1] == "palm"
		var s: float = trees[i][2]
		var th := (6.5 if palm else 4.5) * s
		var lean := Basis(Vector3(1, 0, 0.3).normalized(), 0.06 if palm else 0.0)
		mm_t.set_instance_transform(i, Transform3D(lean * Basis().scaled(Vector3(1, th, 1)), p + Vector3(0, th * 0.5, 0)))
		var top := p + lean * Vector3(0, th, 0)
		if palm:
			mm_p.set_instance_transform(ip, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), top))
			ip += 1
			kit.collider(top, Vector3(3.5, 1.5, 3.5) * s, 0.0, 2)
		else:
			# Pino piñonero: copa ancha y plana
			var cs := Vector3(3.2, 1.6, 3.2) * s
			mm_c.set_instance_transform(ic, Transform3D(Basis().scaled(cs), top + Vector3(0, cs.y * 0.3, 0)))
			ic += 1
			kit.collider(top + Vector3(0, 0.4, 0), cs * 1.6, 0.0, 2)
		kit.collider(p + Vector3(0, th * 0.5, 0), Vector3(0.35, th, 0.35))
	for pair in [[mm_t, "bark"], [mm_c, "pine"], [mm_p, "foliage"]]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = pair[0]
		mi.material_override = kit.material(pair[1])
		parent.add_child(mi)

func _multimesh(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	return mm

## Copa de palmera: 9 hojas largas que salen del penacho y se curvan hacia abajo (dos caras).
func _palm_fronds() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var yaw := TAU * k / 9.0 + (0.2 if k % 2 else 0.0)
		var dir := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-dir.z, 0, dir.x)
		var pts := []
		for j in 5:
			var t := j / 4.0
			var r := t * 3.0
			var y := 0.7 * sin(t * PI * 0.5) - t * t * 2.0
			var w := 0.24 * sin(t * PI) + 0.03
			pts.append([dir * r + Vector3(0, y, 0), side * w])
		for j in 4:
			var a: Vector3 = pts[j][0] - pts[j][1]; var b: Vector3 = pts[j][0] + pts[j][1]
			var c: Vector3 = pts[j + 1][0] + pts[j + 1][1]; var d: Vector3 = pts[j + 1][0] - pts[j + 1][1]
			var n := (b - a).cross(d - a).normalized()
			if n.y < 0.0:
				n = -n
			for v in [a, b, c, a, c, d, a, c, b, a, d, c]:
				st.set_color(Color.WHITE); st.set_normal(n)
				st.add_vertex(v)
	st.index()   # vértices compartidos (sin índice, cada vértice se repetía ~6 veces)
	return st.commit()
