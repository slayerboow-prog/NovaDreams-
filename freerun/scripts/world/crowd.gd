class_name Crowd
extends Node3D
## PEATONES por todo el mapa, baratos para el móvil:
##   · Un MultiMesh (una llamada de dibujo) con una persona de pocos polígonos; andar, colores y
##     bote van en el shader (sin esqueletos ni animaciones en CPU).
##   · Red de paso automática: rejilla de 3 m que se calcula sola alrededor del jugador (rayo al
##     suelo + hueco libre para una persona). Así sirve en todo el mapa (aceras, plazas, calles,
##     paseo) sin tener que dibujar rutas a mano, y nunca atraviesan muros ni mobiliario.
##   · Sólo existen cerca del jugador (aparecen a 25-70 m, desaparecen a más de 85 m).
##   · Pasean con rumbo (siguen la calle y giran en los cruces), algunos se paran; si el atleta
##     se les echa encima o aterriza cerca de un salto, se apartan corriendo.

const STEP := 3.0
const TILE := 8                 # nodos por lado de cada tesela de la red (24 m)
const SPAWN_MIN := 25.0
const SPAWN_MAX := 70.0
const DESPAWN := 85.0
const PROBES_PER_TICK := 48
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var player: Node3D
var max_npcs := 70
var nav := {}                   # Vector2i -> float (altura del suelo) o NAN (bloqueado)
var edges := {}                 # "a|b" -> bool
var tiles_done := {}            # Vector2i -> true
var tile_queue: Array = []
var npcs: Array = []            # Dictionary por peatón
var mm: MultiMesh               # de cerca: persona detallada (cuerpo redondeado, cara, manos)
var mmi: MultiMeshInstance3D
var mm_far: MultiMesh           # de lejos (> NEAR m): versión simple de pocos polígonos
const NEAR := 28.0
const HERO_R := 22.0            # de cerca (los más próximos): el modelo realista del jugador
var heroes: Array = []          # NpcActor
var max_heroes := 4
var _next_id := 1
var rng := RandomNumberGenerator.new()
var fled := 0                   # estadística (pruebas)
var _probe_cursor := 0
var _pending: Array = []        # nodos de la tesela en curso
var _box := BoxShape3D.new()
var _exclude: Array[RID] = []

func setup(p: Node3D, count: int) -> void:
	player = p
	max_npcs = count
	rng.seed = 4242
	_box.size = Vector3(0.7, 1.3, 0.7)
	if p is CollisionObject3D:
		_exclude = [(p as CollisionObject3D).get_rid()]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/crowd.gdshader")
	mm = _make_mm(_person_mesh(), mat)
	mmi = get_child(get_child_count() - 1)
	mm_far = _make_mm(_person_mesh_low(), mat)

func _make_mm(mesh: Mesh, mat: Material) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = 200
	m.visible_instance_count = 0
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = m
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.material_override = mat
	# Caja grande para que el recorte por cámara no la oculte (las instancias se mueven)
	inst.custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 200, 4000))
	add_child(inst)
	return m

## Crea de antemano los peatones realistas (instanciar en mitad de la partida daría tirones).
func set_heroes(count: int) -> void:
	max_heroes = clampi(count, 0, 12)
	while heroes.size() < max_heroes:
		var h := NpcActor.new()
		add_child(h)
		var r := RandomNumberGenerator.new()
		r.seed = 777 + heroes.size() * 31
		if not h.build(r):
			h.queue_free()
			max_heroes = heroes.size()
			return
		h.visible = false
		heroes.append(h)

func set_count(count: int) -> void:
	max_npcs = clampi(count, 0, 200)

func clear() -> void:
	npcs.clear()
	for h in heroes:
		h.visible = false
		h.npc_ref = null
	mm.visible_instance_count = 0
	mm_far.visible_instance_count = 0

# ------------------------------------------------------------------ red de paso

func _key_pos(k: Vector2i) -> Vector3:
	return Vector3(k.x * STEP + STEP * 0.5, 0, k.y * STEP + STEP * 0.5)

func _key_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / STEP)), int(floor(p.z / STEP)))

func _probe(space: PhysicsDirectSpaceState3D, k: Vector2i) -> float:
	var p := _key_pos(k)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 2.6, p.z), Vector3(p.x, -1.5, p.z))
	q.exclude = _exclude
	var r := space.intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.9:
		return NAN
	var y: float = r.position.y
	if y < -0.25 or y > 1.6:
		return NAN
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = _box
	sq.transform = Transform3D(Basis(), Vector3(p.x, y + 0.85, p.z))
	sq.exclude = _exclude
	if not space.intersect_shape(sq, 1).is_empty():
		return NAN
	return y

func _edge_ok(a: Vector2i, b: Vector2i) -> bool:
	if not nav.has(a) or not nav.has(b):
		return false
	var ya: float = nav[a]
	var yb: float = nav[b]
	if is_nan(ya) or is_nan(yb) or absf(ya - yb) > 0.4:
		return false
	var key := "%d,%d|%d,%d" % [mini(a.x, b.x), mini(a.y, b.y), maxi(a.x, b.x), maxi(a.y, b.y)]
	if edges.has(key):
		return edges[key]
	var ok := true
	var space := get_world_3d().direct_space_state
	if space:
		# a la cintura y a la cabeza, por el centro y por los dos lados del carril (el peatón va
		# desplazado hasta 0,8 m y su cuerpo ocupa otros 0,25): sin barras, toldos ni ramas bajas a mitad de camino
		var side := Vector3(float(b.y - a.y), 0, float(a.x - b.x)).normalized() * 1.05   # (0,8 de carril + cuerpo)
		for hy in [0.5, 1.6]:
			for so in [-1.0, 0.0, 1.0]:
				if not ok:
					break
				var pa: Vector3 = _key_pos(a) + Vector3(0, ya + hy, 0) + side * so
				var pb: Vector3 = _key_pos(b) + Vector3(0, yb + hy, 0) + side * so
				var q := PhysicsRayQueryParameters3D.create(pa, pb)
				q.exclude = _exclude
				ok = space.intersect_ray(q).is_empty()
	edges[key] = ok
	return ok

func _queue_tiles(center: Vector3, radius: float) -> void:
	var tk := Vector2i(int(floor(center.x / (STEP * TILE))), int(floor(center.z / (STEP * TILE))))
	var r := int(ceil(radius / (STEP * TILE)))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var t := tk + Vector2i(dx, dz)
			if not tiles_done.has(t) and not t in tile_queue:
				tile_queue.append(t)

## Calcula la red poco a poco (unas decenas de rayos por paso de física).
func _build_nav(space: PhysicsDirectSpaceState3D) -> void:
	var budget := PROBES_PER_TICK
	while budget > 0:
		if _pending.is_empty():
			if tile_queue.is_empty():
				return
			# primero la tesela más cercana al jugador
			var pp := player.global_position
			var best := 0
			var bd := INF
			for i in tile_queue.size():
				var t: Vector2i = tile_queue[i]
				var c := Vector3((t.x + 0.5) * STEP * TILE, 0, (t.y + 0.5) * STEP * TILE)
				var d := c.distance_squared_to(pp)
				if d < bd:
					bd = d
					best = i
			var tile: Vector2i = tile_queue[best]
			tile_queue.remove_at(best)
			tiles_done[tile] = true
			for i in TILE:
				for j in TILE:
					_pending.append(Vector2i(tile.x * TILE + i, tile.y * TILE + j))
		var k: Vector2i = _pending.pop_back()
		if not nav.has(k):
			nav[k] = _probe(space, k)
		budget -= 1

## Termina de golpe la red alrededor de un punto (pruebas).
func build_now(center: Vector3, radius: float) -> void:
	_queue_tiles(center, radius)
	var space := get_world_3d().direct_space_state
	while not tile_queue.is_empty() or not _pending.is_empty():
		_build_nav(space)

func walkable_count() -> int:
	var n := 0
	for k in nav:
		if not is_nan(nav[k]):
			n += 1
	return n

# ------------------------------------------------------------------ peatones

func _physics_process(dt: float) -> void:
	if player == null or not visible:
		return
	var space := get_world_3d().direct_space_state
	_queue_tiles(player.global_position, SPAWN_MAX + 10.0)
	_build_nav(space)
	_spawn_some()
	_update(dt)

func _spawn_some() -> void:
	if npcs.size() >= max_npcs:
		return
	var pp := player.global_position
	for attempt in 6:
		if npcs.size() >= max_npcs:
			return
		var ang := rng.randf() * TAU
		var d := rng.randf_range(SPAWN_MIN if npcs.size() > 8 else 6.0, SPAWN_MAX)
		var k := _key_of(pp + Vector3(cos(ang), 0, sin(ang)) * d)
		if not nav.has(k) or is_nan(nav[k]):
			continue
		var dir: Vector2i = DIRS[rng.randi_range(0, 3)]
		var walking := rng.randf() < 0.82
		var n := {
			"from": k, "to": k, "t": 1.0, "dir": dir,
			"speed": rng.randf_range(1.0, 1.55) if walking else 0.0,
			"base": 0.0, "off": rng.randf_range(-0.8, 0.8),
			"flee": 0.0, "wait": 0.0 if walking else rng.randf_range(4.0, 14.0),
			"pos": _key_pos(k) + Vector3(0, nav[k], 0), "yaw": rng.randf() * TAU,
			"seed": rng.randf(), "hue": rng.randf(), "phase": rng.randf(), "id": _next_id,
		}
		_next_id += 1
		n.base = n.speed
		npcs.append(n)

func _next_dir(n: Dictionary) -> Vector2i:
	var at: Vector2i = n.to
	var cur: Vector2i = n.dir
	var opts: Array = []
	for d: Vector2i in DIRS:
		if d == -cur:
			continue
		if _edge_ok(at, at + d):
			opts.append(d)
	if opts.is_empty():
		return -cur if _edge_ok(at, at - cur) else Vector2i.ZERO
	if cur in opts and rng.randf() < 0.82:
		return cur
	return opts[rng.randi_range(0, opts.size() - 1)]

func _update(dt: float) -> void:
	var pp := player.global_position
	var pv: Vector3 = player.get("velocity") if player.get("velocity") != null else Vector3.ZERO
	var slam := pv.y < -7.0
	var i := 0
	while i < npcs.size():
		var n: Dictionary = npcs[i]
		var pos: Vector3 = n.pos
		var to_p := Vector3(pp.x - pos.x, 0, pp.z - pos.z)
		var dist := to_p.length()
		if dist > DESPAWN:
			npcs.remove_at(i)
			continue
		# Reacción al atleta: si se acerca mucho (o cae desde alto cerca), se aparta corriendo
		if n.flee <= 0.0 and absf(pp.y - pos.y) < 2.2 and (dist < 1.6 or (slam and dist < 5.0)):
			n.flee = 3.0
			n.speed = 3.6
			n.wait = 0.0
			fled += 1
			var away := -to_p.normalized() if dist > 0.01 else Vector3.FORWARD
			var bestd: Vector2i = n.dir
			var bv := -2.0
			for d: Vector2i in DIRS:
				var v: float = Vector3(d.x, 0, d.y).dot(away)
				if v > bv and _edge_ok(n.to, n.to + d):
					bv = v
					bestd = d
			# da media vuelta ya si huye hacia atrás
			if Vector3(bestd.x, 0, bestd.y).dot(Vector3(n.dir.x, 0, n.dir.y)) < -0.5:
				var f: Vector2i = n.from
				n.from = n.to
				n.to = f
				n.t = 1.0 - n.t
			n.dir = bestd
		if n.flee > 0.0:
			n.flee -= dt
			if n.flee <= 0.0:
				n.speed = n.base
		if n.wait > 0.0:
			n.wait -= dt
			if n.wait <= 0.0:
				n.speed = rng.randf_range(1.0, 1.5)
				n.base = n.speed
		elif n.speed > 0.0:
			n.t += n.speed * dt / STEP
			while n.t >= 1.0:
				n.t -= 1.0
				n.from = n.to
				var nd := _next_dir(n)
				if nd == Vector2i.ZERO:
					n.t = 0.0
					n.speed = 0.0
					n.wait = rng.randf_range(2.0, 5.0)
					break
				n.dir = nd
				n.to = n.from + nd
				if n.flee <= 0.0 and rng.randf() < 0.02:
					n.wait = rng.randf_range(3.0, 9.0)
					n.speed = 0.0
			var a := _key_pos(n.from) + Vector3(0, nav.get(n.from, 0.0), 0)
			var b := _key_pos(n.to) + Vector3(0, nav.get(n.to, 0.0), 0)
			var dirv := Vector3(n.dir.x, 0, n.dir.y)
			var side: Vector3 = Vector3(-dirv.z, 0, dirv.x) * float(n.off)
			n.pos = a.lerp(b, n.t) + side
			var want: float = atan2(-dirv.x, -dirv.z)
			n.yaw = lerp_angle(n.yaw, want, minf(1.0, dt * 8.0))
		i += 1
	# Dibujo: cerca la persona detallada, lejos la simple
	var cam := get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam else pp
	var near_n := 0
	var far_n := 0
	# Los más próximos a la cámara llevan el cuerpo realista
	var cand: Array = []
	for n in npcs:
		var d2: float = (n.pos as Vector3).distance_squared_to(eye)
		if d2 < HERO_R * HERO_R:
			cand.append([d2, n])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	var hero_of := {}                 # id del peatón -> NpcActor (o true si aún no tiene)
	var by_id := {}
	for k in mini(cand.size(), max_heroes):
		hero_of[cand[k][1].id] = true
		by_id[cand[k][1].id] = cand[k][1]
	# los que ya tenían cuerpo lo conservan (sin cambiar de ropa de golpe)
	var free_h: Array = []
	for h: NpcActor in heroes:
		if h.npc_ref != null and hero_of.has(h.npc_ref):
			hero_of[h.npc_ref] = h
		else:
			h.npc_ref = null
			free_h.append(h)
	for id in hero_of.keys():
		if hero_of[id] is bool:
			if free_h.is_empty():
				hero_of.erase(id)
				continue
			var h: NpcActor = free_h.pop_back()
			h.npc_ref = id
			h.phase = float(by_id[id].phase) * TAU
			hero_of[id] = h
	for h: NpcActor in free_h:
		h.visible = false
	for id in hero_of.keys():
		var h: NpcActor = hero_of[id]
		var n: Dictionary = by_id[id]
		h.visible = true
		h.global_transform = Transform3D(Basis(Vector3.UP, n.yaw), n.pos)
		h.animate(0.0 if n.wait > 0.0 else float(n.speed), dt)
	for j in npcs.size():
		var n: Dictionary = npcs[j]
		if hero_of.has(n.id):
			continue
		var sc := 0.94 + 0.12 * float(n.seed)
		var xf := Transform3D(Basis(Vector3.UP, n.yaw).scaled(Vector3(sc, sc, sc)), n.pos)
		var rate: float = 0.0 if n.wait > 0.0 else float(n.speed) * 1.25
		var cd := Color(n.phase, rate, n.hue, n.seed)
		if (n.pos as Vector3).distance_squared_to(eye) < NEAR * NEAR:
			mm.set_instance_transform(near_n, xf)
			mm.set_instance_custom_data(near_n, cd)
			near_n += 1
		else:
			mm_far.set_instance_transform(far_n, xf)
			mm_far.set_instance_custom_data(far_n, cd)
			far_n += 1
	mm.visible_instance_count = near_n
	mm_far.visible_instance_count = far_n

# ------------------------------------------------------------------ malla

# Partes (UV.x = id / 10 + 0.05; UV.y = lado): 0 cara · 1 pelo · 2 torso · 3 brazo · 4 antebrazo
# · 5 mano · 6 muslo · 7 espinilla · 8 zapato · 9 cuello · 10 ojos
const HIP := 0.9
const KNEE := 0.5
const SHOULDER := 1.43
const ELBOW := 1.16

## Persona de cerca (~1100 triángulos, 1,75 m, mirando a −Z): tubos redondeados con normales
## suaves, cabeza, pelo, ojos, manos y zapatos.
func _person_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# torso (caderas, cintura, pecho, hombros y cierre hacia el cuello)
	_tube(st, Vector2(0, 0), [[HIP - 0.04, 0.165, 0.105], [1.02, 0.15, 0.1], [1.22, 0.18, 0.115], [1.4, 0.2, 0.11], [1.49, 0.12, 0.08], [1.52, 0.05, 0.05]], 10, 2, 0.5)
	_tube(st, Vector2(0, 0.005), [[1.49, 0.048, 0.048], [1.57, 0.045, 0.045]], 8, 9, 0.5)
	_ellipsoid(st, Vector3(0, 1.645, 0), Vector3(0.093, 0.112, 0.104), 10, 8, 0, 0.5)
	_ellipsoid(st, Vector3(0, 1.66, 0.03), Vector3(0.1, 0.125, 0.108), 10, 8, 1, 0.5, 0.6)
	for sd: float in [-1.0, 1.0]:
		var side := 0.0 if sd < 0.0 else 1.0
		_ellipsoid(st, Vector3(sd * 0.035, 1.655, -0.094), Vector3(0.013, 0.01, 0.008), 6, 4, 10, side)
		# brazo (manga), antebrazo, mano
		var ax := sd * 0.235
		_tube(st, Vector2(ax, 0), [[SHOULDER + 0.02, 0.05, 0.055], [1.3, 0.048, 0.05], [ELBOW, 0.042, 0.044]], 8, 3, side)
		_tube(st, Vector2(ax, 0), [[ELBOW + 0.01, 0.041, 0.043], [1.03, 0.037, 0.038], [0.9, 0.031, 0.033]], 8, 4, side)
		_ellipsoid(st, Vector3(ax, 0.845, -0.005), Vector3(0.028, 0.068, 0.042), 6, 5, 5, side)
		# muslo, espinilla, zapato
		var lx := sd * 0.095
		_tube(st, Vector2(lx, 0), [[HIP + 0.02, 0.085, 0.09], [0.72, 0.07, 0.074], [KNEE, 0.054, 0.058]], 8, 6, side)
		_tube(st, Vector2(lx, 0.005), [[KNEE + 0.01, 0.054, 0.058], [0.33, 0.05, 0.054], [0.1, 0.038, 0.04]], 8, 7, side)
		_ellipsoid(st, Vector3(lx, 0.055, -0.035), Vector3(0.05, 0.055, 0.125), 8, 5, 8, side)
	st.index()
	return st.commit()

## Persona de lejos (cajas, ~120 triángulos).
func _person_mesh_low() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := [
		[Vector3(-0.1, 0.48, 0), Vector3(0.15, 0.82, 0.16), 6, 0.0], [Vector3(0.1, 0.48, 0), Vector3(0.15, 0.82, 0.16), 6, 1.0],
		[Vector3(-0.1, 0.05, -0.04), Vector3(0.14, 0.1, 0.25), 8, 0.0], [Vector3(0.1, 0.05, -0.04), Vector3(0.14, 0.1, 0.25), 8, 1.0],
		[Vector3(0, 1.17, 0), Vector3(0.38, 0.62, 0.22), 2, 0.5],
		[Vector3(-0.24, 1.15, 0), Vector3(0.1, 0.6, 0.11), 3, 0.0], [Vector3(0.24, 1.15, 0), Vector3(0.1, 0.6, 0.11), 3, 1.0],
		[Vector3(0, 1.64, 0), Vector3(0.19, 0.23, 0.21), 0, 0.5], [Vector3(0, 1.75, 0.01), Vector3(0.2, 0.06, 0.22), 1, 0.5],
	]
	for p in parts:
		_box_into(st, p[0], p[1], p[2], p[3])
	return st.commit()

func _uv(id: int, side: float) -> Vector2:
	return Vector2(id * 0.1 + 0.05, side)

## Tubo vertical de anillos elípticos [y, rx, rz] (de abajo a arriba) con tapas y normales suaves.
func _tube(st: SurfaceTool, c: Vector2, rings: Array, seg: int, id: int, side: float) -> void:
	var uv := _uv(id, side)
	var pts := []
	var nrm := []
	for r in rings:
		var row := []
		var nrow := []
		for i in seg:
			var a := TAU * float(i) / seg
			row.append(Vector3(c.x + cos(a) * r[1], r[0], c.y + sin(a) * r[2]))
			nrow.append(Vector3(cos(a) / r[1], 0, sin(a) / r[2]).normalized())
		pts.append(row)
		nrm.append(nrow)
	for k in rings.size() - 1:
		for i in seg:
			var i2 := (i + 1) % seg
			var q := [[pts[k][i], nrm[k][i]], [pts[k][i2], nrm[k][i2]], [pts[k + 1][i2], nrm[k + 1][i2]], [pts[k + 1][i], nrm[k + 1][i]]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(uv)
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])
	# tapas
	for e in [[0, Vector3.DOWN], [rings.size() - 1, Vector3.UP]]:
		var k: int = e[0]
		var n: Vector3 = e[1]
		var cen := Vector3(c.x, rings[k][0], c.y)
		for i in seg:
			var i2 := (i + 1) % seg
			var tri := [cen, pts[k][i], pts[k][i2]] if n.y > 0.0 else [cen, pts[k][i2], pts[k][i]]
			for v in [tri[0], tri[2], tri[1]]:
				st.set_uv(uv)
				st.set_normal(n)
				st.add_vertex(v)

## Elipsoide (o sólo su casquete de arriba hasta la fracción `upto` de 0..π: pelo).
func _ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, seg: int, rings: int, id: int, side: float, upto := 1.0) -> void:
	var uv := _uv(id, side)
	var pt := func(i: int, j: int) -> Array:
		var th := PI * upto * float(j) / rings
		var ph := TAU * float(i) / seg
		var u := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		return [c + u * r, Vector3(u.x / r.x, u.y / r.y, u.z / r.z).normalized()]
	for j in rings:
		for i in seg:
			var q := [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_uv(uv)
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])

func _box_into(st: SurfaceTool, c: Vector3, s: Vector3, id: int, side: float) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3(0, 0, 1), Vector3.UP], [Vector3.LEFT, Vector3(0, 0, -1), Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3(0, 0, 1)], [Vector3.DOWN, Vector3.RIGHT, Vector3(0, 0, -1)],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var du: Vector3 = f[1] * h
		var dv: Vector3 = f[2] * h
		var o := c + n * h
		var q := [o - du - dv, o + du - dv, o + du + dv, o - du + dv]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(_uv(id, side))
			st.set_normal(n)
			st.add_vertex(q[idx])
