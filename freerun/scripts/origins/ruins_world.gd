class_name RuinsWorld
extends Node3D
## ORIGINS · RUINAS OLVIDADAS · exterior: isla de 180 m con el cauce seco, el puente roto, la plaza de
## las tres inscripciones, el huerto de obeliscos y el Gran Templo escalonado, sobre un mar de nubes y
## con las demás regiones en el horizonte.
##
## Coordenadas de la región: plaza en y = 0, llegada al sur (+Z), Templo al norte (−Z).

signal inscription_read(i: int)
signal door_reached(which: String)

const R := 90.0
const STEP := 2.0
const GORGE_Z := 32.0
const BED := -6.5
const RIVER_DRY := -8.2
const RIVER_FULL := -2.6
const SPAWN := [Vector3(0, 0.1, 78), Vector3(0, 0, -1)]
const BRUNO := Vector3(4.6, 0.0, 50.5)
const BRIDGE_CP := [Vector3(0, 0.1, 47.0), Vector3(0, 0, -1)]
const PLAZA_CP := [Vector3(0, 0.1, 13.0), Vector3(0, 0, -1)]
const INSCR := [Vector3(-32.6, 5.4, 0.4), Vector3(34.0, 0.0, -10.4), Vector3(-3.4, -6.5, 23.6)]
const DOOR := Vector3(-5.0, 7.2, -27.0)          # puerta alta de la fachada
const CRACK := Vector3(-29.0, 0.0, -44.0)        # grieta tras el tapiz
const TOP_EXIT := [Vector3(6.0, 14.5, -36.2), Vector3(0, 0, 1)]
const CHUNK_TIERS := [[30.0, 4.8], [24.5, 9.6], [19.0, 14.4], [13.5, 19.2]]
const TZ := -52.0                                 # centro del Templo

var player: PlayerController
var mech: RuinsMech
var steles: Array = []
var read := [false, false, false]
var river: MeshInstance3D
var falls: Array = []
var bridge_new: Node3D
var npc: NpcActor
var _ground_mat: ShaderMaterial
var _river_y := RIVER_DRY
var _river_want := RIVER_DRY
var _t := 0.0
var _broken: Array = []
static var _noise: FastNoiseLite

func setup(pl: PlayerController) -> void:
	player = pl
	mech = RuinsMech.new()
	mech.name = "Mech"
	add_child(mech)
	mech.player = pl
	_build_ground()
	var k := RuinsKit.new(self, "Geo")
	k.chunk_size = 60.0
	k.vis_end = 320.0
	_build_arrival(k)
	_build_bridge(k)
	_build_plaza(k)
	_build_aqueduct(k)
	_build_garden(k)
	_build_cave(k)
	_build_temple(k)
	_build_edges(k)
	k.commit()
	_build_river()
	_build_sky()

# ------------------------------------------------------------------ terreno

static func _n(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7
		_noise.frequency = 0.03
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(x, z)

static func gorge_z(x: float) -> float:
	return GORGE_Z + 4.0 * sin(x / 21.0) - 4.0 * sin(0.0)

## Altura del terreno (determinista). Lo llano es llano donde se juega.
static func height(x: float, z: float) -> float:
	var r := Vector2(x, z).length() + _n(x * 1.7 + 40.0, z * 1.7) * 14.0
	var y := _n(x, z) * 2.2
	# explanadas de juego
	var flat := 0.0
	for f: Array in [[0.0, 66.0, 13.0, 20.0], [0.0, 4.0, 22.0, 16.0], [-32.0, 2.0, 13.0, 14.0], [33.0, 0.0, 14.0, 17.0], [0.0, -50.0, 37.0, 38.0], [-20.0, 50.0, 14.0, 7.0], [20.0, 50.0, 14.0, 7.0]]:
		var dx := maxf(absf(x - f[0]) - f[2], 0.0)
		var dz := maxf(absf(z - f[1]) - f[3], 0.0)
		flat = maxf(flat, 1.0 - smoothstep(0.0, 9.0, sqrt(dx * dx + dz * dz)))
	y = lerpf(y + 0.4, 0.0, flat)
	# lomas en los flancos
	y += 7.0 * smoothstep(52.0, 74.0, absf(x)) * (1.0 - smoothstep(20.0, 50.0, absf(z + 5.0))) * (1.0 - flat)
	# cauce con dos bajadas suaves a cada orilla
	var gz := gorge_z(x)
	var d := absf(z - gz)
	var easy := maxf(1.0 - smoothstep(4.0, 11.0, absf(x - 27.0)), 1.0 - smoothstep(4.0, 11.0, absf(x + 27.0)))
	var bank := lerpf(4.0, 19.0, easy)
	var bed := 7.5 - easy * 1.5
	var k := 1.0 - smoothstep(bed, bed + bank, d)
	y = lerpf(y, BED + _n(x * 3.0, z * 3.0) * 0.5, k)
	# borde de la isla
	y -= 46.0 * smoothstep(R - 6.0, R + 5.0, r)
	return y

func _build_ground() -> void:
	var n := int(R * 2.0 / STEP) + 14
	var o := -n * STEP * 0.5
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			var x := o + i * STEP
			var z := o + j * STEP
			vs.append(Vector3(x, height(x, z), z))
			var e := 1.0
			ns.append(Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized())
			var path := 1.0 - smoothstep(2.0, 5.0, absf(x + sin(z * 0.13) * 1.2)) if z > -20.0 else 0.0
			path = maxf(path, 1.0 - smoothstep(2.0, 4.5, absf(z - 3.0 - sin(x * 0.12) * 1.5)) if absf(x) < 36.0 else 0.0)
			cs.append(Color(path, 0, 0))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var lo := minf(minf(vs[a].y, vs[a + 1].y), minf(vs[a + n + 1].y, vs[a + n + 2].y))
			if maxf(maxf(vs[a].y, vs[a + 1].y), maxf(vs[a + n + 1].y, vs[a + n + 2].y)) < -45.0 and lo < -45.0:
				continue
			ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = preload("res://shaders/ruins_ground.gdshader")
	for q: Array in [["t_sand", "sand"], ["t_rock", "rock"], ["t_grass", "grass"]]:
		_ground_mat.set_shader_parameter(q[0], WorldKit.world_texture(q[1])[0])
	var mi := SealTemple.mesh_node(self, mesh, _ground_mat, Vector3.ZERO)
	mi.name = "Ground"
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs3 := CollisionShape3D.new()
	cs3.shape = mesh.create_trimesh_shape()
	sb.add_child(cs3)
	add_child(sb)

# ------------------------------------------------------------------ llegada y campamento de Bruno

func _build_arrival(k: RuinsKit) -> void:
	# mirador de llegada con el arco del Origen
	k.cyl(Vector3(0, 0.02, 78), 4.6, 0.16, "ru_stone", true, Basis(), 36)
	k.cyl(Vector3(0, 0.05, 78), 3.7, 0.16, "ru_red", false, Basis(), 36)
	k.portal(Vector3(0, 0, 82.4), 4.2, 5.0, 1.0, "ru_stone", true)
	k.arch(Vector3(0, 6.3, 82.4), 2.7, 0.8, "ru_stone")
	for s: float in [-1.0, 1.0]:
		k.column(Vector3(s * 5.4, 0, 73.5), 6.0, 0.5)
		k.column(Vector3(s * 5.4, 0, 66.0), 3.1 if s > 0 else 6.0, 0.5, "ru_stone", s < 0)
		k.column(Vector3(s * 5.4, 0, 58.5), 6.0 if s > 0 else 2.2, 0.5, "ru_stone", s > 0)
	k.rubble(Vector3(5.6, 0, 63.5), 2.0, 9, 4)
	k.rubble(Vector3(-5.4, 0, 56.2), 2.2, 10, 5)
	for i in 12:
		k.slab(Vector3(-2.0 - 0.2 * sin(i * 3.0), 0.0, 74.0 - i * 2.25), Vector3(2.0 + 0.2 * cos(i * 2.0), 0.07, 71.95 - i * 2.25), "ru_floor", false, 0.03)
	# campamento: toldo de lona, cajas, tablones y una grúa de madera con su polea
	var c := BRUNO + Vector3(3.6, 0, 1.2)
	for q: Vector3 in [Vector3(-2, 0, -1.7), Vector3(2, 0, -1.7), Vector3(-2, 0, 1.7), Vector3(2, 0, 1.7)]:
		k.cyl(c + q + Vector3.UP * (1.25 if q.z > 0 else 1.05), 0.07, 2.5 if q.z > 0 else 2.1, "bark", true)
	k.ramp(c + Vector3(0, 2.12, -2.2), c + Vector3(0, 2.62, 2.2), 4.7, "mat_red", 0.05)
	for q: Array in [[Vector3(-1.2, 0.35, 0.9), 0.7], [Vector3(-0.4, 0.3, 1.1), 0.6], [Vector3(-1.0, 0.95, 0.95), 0.5], [Vector3(1.3, 0.4, 0.8), 0.8]]:
		k.bevel_box(c + q[0], Vector3.ONE * q[1], "arena_wood", q[1] * 50.0, true, 0.03)
	for i in 6:
		k.bevel_box(c + Vector3(3.4, 0.08 + (i % 3) * 0.13, -0.6 + (i / 3) * 0.6), Vector3(0.45, 0.1, 4.2), "arena_wood", 2.0 * i, false, 0.02)
	var g := Vector3(-6.4, 0, 48.6)
	k.bevel_box(g + Vector3(0, 0.15, 0), Vector3(2.4, 0.3, 2.4), "arena_wood_d", 0.0, true, 0.04)
	k.bevel_box(g + Vector3(0, 2.9, 0), Vector3(0.3, 5.6, 0.3), "arena_wood_d", 0.0, true, 0.03)
	k.box_basis(g + Vector3(1.3, 5.3, -1.0), Vector3(0.24, 0.24, 5.0), Basis(Vector3.UP, -0.9) * Basis(Vector3.RIGHT, 0.2), "arena_wood_d", false)
	k.cyl(g + Vector3(2.9, 4.2, -2.3), 0.03, 3.2, "bark", false)
	k.bevel_box(g + Vector3(2.9, 2.4, -2.3), Vector3(1.1, 0.6, 0.8), "ru_wall", 20.0, false, 0.05)

# ------------------------------------------------------------------ puente roto

func _build_bridge(k: RuinsKit) -> void:
	# estribos y pilas: [z inicio, z fin, ¿se desmorona?]
	for q: Array in [[45.0, 40.6], [32.7, 28.8], [20.6, 15.6]]:
		k.slab(Vector3(-2.3, -0.55, q[0]), Vector3(2.3, 0.0, q[1]), "ru_floor")
		k.slab(Vector3(-2.5, -0.95, q[0] + 0.1), Vector3(2.5, -0.55, q[1] - 0.1), "ru_stone", false)
		for s: float in [-1.0, 1.0]:
			k.slab(Vector3(s * 2.3, 0.0, q[0]), Vector3(s * 1.95, 0.55, q[1] + 0.9), "ru_stone", false)
	for q: Array in [[41.8, 2.0], [30.75, 2.2], [19.4, 2.4]]:
		k.slab(Vector3(-1.9, BED - 1.0, q[0] + q[1] * 0.5), Vector3(1.9, -0.95, q[0] - q[1] * 0.5), "ru_big")
		k.slab(Vector3(-2.3, BED - 1.0, q[0] + q[1] * 0.5 + 0.4), Vector3(2.3, BED + 1.2, q[0] - q[1] * 0.5 - 0.4), "ru_big")
	for z: float in [36.2, 24.6]:
		for s: float in [-1.0, 1.0]:
			k.arch(Vector3(0, -3.6, z), 2.6, 0.9, "ru_wall", 0.6, 90.0, 4)
	_broken.append(mech.crumble(self, Vector3(0.2, 0, 36.6), Vector3(3.4, 0.6, 3.0), 0.8, 5.0))
	_broken.append(mech.crumble(self, Vector3(-0.2, 0, 24.7), Vector3(3.4, 0.6, 3.4), 0.8, 5.0))
	k.rubble(Vector3(0.5, BED, 36.5), 2.6, 12, 11)
	k.rubble(Vector3(-0.5, BED, 25.0), 2.6, 12, 12)
	# tablero nuevo de Bruno (aparece al terminar la misión)
	bridge_new = Node3D.new()
	bridge_new.name = "PuenteNuevo"
	add_child(bridge_new)

func show_new_bridge() -> void:
	if bridge_new.get_child_count() > 0:
		return
	var k := RuinsKit.new(bridge_new, "Geo")
	k.chunk_size = 1000000.0
	k.vis_end = 300.0
	for q: Array in [[40.8, 31.7], [29.0, 20.0]]:
		var n := int((q[0] - q[1]) / 0.42)
		for i in n:
			var z: float = q[0] - 0.21 - i * 0.42
			k.bevel_box(Vector3(sin(i * 5.0) * 0.05, 0.0, z), Vector3(3.5, 0.1, 0.38), "arena_wood", 0.0, false, 0.02)
		k.collider(Vector3(0, -0.05, (q[0] + q[1]) * 0.5), Vector3(3.5, 0.2, q[0] - q[1]))
		for s: float in [-1.0, 1.0]:
			k.slab(Vector3(s * 1.5, -0.4, q[0]), Vector3(s * 1.2, -0.06, q[1]), "arena_wood_d", false, 0.03)
			for z2 in 4:
				var zz := lerpf(q[0] - 0.4, q[1] + 0.4, z2 / 3.0)
				k.bevel_box(Vector3(s * 1.72, 0.45, zz), Vector3(0.14, 1.0, 0.14), "arena_wood_d", 0.0, true, 0.02)
			k.slab(Vector3(s * 1.78, 0.86, q[0]), Vector3(s * 1.66, 0.98, q[1]), "arena_wood", true, 0.02)
	k.commit()
	for b in _broken:
		(b.node as Node3D).visible = false
		RuinsMech._solid(b.node, false)
		mech.parts.erase(b)

# ------------------------------------------------------------------ plaza e inscripciones

func _stele(k: RuinsKit, i: int, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	k.bevel_box(p + Vector3.UP * 0.2, Vector3(1.7, 0.4, 0.9), "ru_stone", yaw, true, 0.06)
	k.bevel_box(p + Vector3.UP * 1.4, Vector3(1.3, 2.1, 0.42), "ru_stone", yaw, true, 0.07)
	k.bevel_box(p + Vector3.UP * 2.5, Vector3(1.6, 0.24, 0.6), "ru_gold", yaw, false, 0.04)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 0.04)
	var m := RuinsKit.ru_material("ru_glyph~").duplicate() as ShaderMaterial
	var mi := SealTemple.mesh_node(self, bm, m, p + Vector3.UP * 1.45 + b * Vector3(0, 0, 0.22))
	mi.rotation.y = deg_to_rad(yaw)
	steles.append({"pos": p, "mat": m})

func set_read(i: int, on: bool) -> void:
	read[i] = on
	(steles[i].mat as ShaderMaterial).set_shader_parameter("glow_e", 4.0 if on else 0.0)

func _build_plaza(k: RuinsKit) -> void:
	k.cyl(Vector3(0, 0.0, 2), 11.5, 0.2, "ru_floor", true, Basis(), 48)
	k.cyl(Vector3(0, 0.02, 2), 8.4, 0.2, "ru_red", false, Basis(), 48)
	k.cyl(Vector3(0, 0.04, 2), 7.6, 0.2, "ru_floor", false, Basis(), 48)
	# fuente seca con el emblema
	k.cyl(Vector3(0, 0.35, 2), 2.7, 0.7, "ru_stone", true, Basis(), 32)
	k.cyl(Vector3(0, 0.72, 2), 2.85, 0.14, "ru_gold", false, Basis(), 32)
	k.cyl(Vector3(0, 0.76, 2), 2.3, 0.1, "ru_dark", false, Basis(), 32)
	k.cyl(Vector3(0, 1.5, 2), 0.45, 1.7, "ru_stone", true, Basis(), 18)
	k.cyl(Vector3(0, 2.35, 2), 1.15, 0.24, "ru_stone", false, Basis(), 24)
	# columnata en semicírculo, con tramos caídos
	for i in 14:
		var a := PI * (i + 0.5) / 14.0
		if i in [6, 7]:
			continue
		for s: float in [-1.0, 1.0]:
			var p := Vector3(cos(a) * 14.6 * s, 0, 2.0 + (sin(a) * 13.0 if s > 0 else -sin(a) * 13.0))
			if absf(p.x) < 4.5 or absf(p.z - 3.0) < 3.4:
				continue
			var whole := (i * 7 + int(s)) % 4 != 0
			k.column(p, 5.4 if whole else 1.6 + (i % 3) * 0.8, 0.46, "ru_stone", whole)
			if not whole:
				k.rubble(p + Vector3(0.9, 0, 0.6), 1.3, 5, i + 20)
	for s: float in [-1.0, 1.0]:
		_guardian(k, Vector3(s * 7.4, 0, -14.4))
		k.obelisk(Vector3(s * 11.5, 0, -17.0), 9.5, 1.1)
	for q: Array in [[Vector3(-19, 0, 10), 6.5], [Vector3(18.5, 0, 11), 7.2], [Vector3(-21.5, 0, -8), 5.8], [Vector3(20.5, 0, -14), 6.6], [Vector3(-9, 0, 53), 7.0], [Vector3(12.5, 0, 60), 6.2], [Vector3(-13, 0, 66), 7.4], [Vector3(14.5, 0, 72), 6.6], [Vector3(41, 0, 12), 6.6], [Vector3(-43, 0, 9), 6.2], [Vector3(-41, 0, -26), 7.0], [Vector3(41.5, 0, -30), 6.4]]:
		var p: Vector3 = q[0]
		p.y = height(p.x, p.z)
		k.palm(p, q[1], p.x * 0.7 + p.z)
		k.bush(p + Vector3(1.1, 0, 0.7), 0.9, p.x)
	var rr := RandomNumberGenerator.new()
	rr.seed = 5
	for i in 46:
		var x := rr.randf_range(-74, 74)
		var z := rr.randf_range(-74, 74)
		if height(x, z) < -1.0 or (absf(x) < 16.0 and z > -24.0) or (absf(x) < 33.0 and z < -18.0 and z > -86.0) or (absf(z) < 12.0 and absf(x) < 44.0):
			continue
		k.bush(Vector3(x, height(x, z), z), rr.randf_range(0.6, 1.3), i)

## Guardián sentado de piedra (coloso de la escalinata): se reconoce de lejos
func _guardian(k: RuinsKit, p: Vector3) -> void:
	var m := "ru_stone"
	k.bevel_box(p + Vector3(0, 0.6, 0), Vector3(3.2, 1.2, 4.0), "ru_wall", 0.0, true, 0.08)
	k.bevel_box(p + Vector3(0, 2.3, -0.9), Vector3(2.5, 2.2, 1.9), m, 0.0, true, 0.12)
	for s: float in [-1.0, 1.0]:
		k.bevel_box(p + Vector3(s * 0.65, 2.95, 0.55), Vector3(0.85, 0.85, 2.0), m, 0.0, false, 0.16)
		k.bevel_box(p + Vector3(s * 0.65, 1.95, 1.35), Vector3(0.75, 1.7, 0.75), m, 0.0, false, 0.14)
		k.bevel_box(p + Vector3(s * 0.65, 1.35, 1.65), Vector3(0.8, 0.35, 1.2), m, 0.0, false, 0.1)
		k.bevel_box(p + Vector3(s * 1.28, 4.4, -0.75), Vector3(0.62, 1.9, 0.75), m, 0.0, false, 0.16)
		k.bevel_box(p + Vector3(s * 1.1, 3.5, 0.2), Vector3(0.55, 0.5, 1.8), m, 0.0, false, 0.14)
		k.bevel_box(p + Vector3(s * 1.28, 5.35, -0.75), Vector3(0.85, 0.25, 0.95), "ru_gold", 0.0, false, 0.05)
	k.bevel_box(p + Vector3(0, 4.35, -0.85), Vector3(1.9, 2.1, 1.15), m, 0.0, false, 0.2)
	k.bevel_box(p + Vector3(0, 4.2, -0.24), Vector3(1.0, 1.0, 0.1), "ru_glyph", 0.0, false, 0.02)
	k.blob(p + Vector3(0, 6.25, -0.7), Vector3(0.72, 0.9, 0.75), m, p.x, 0.04, 9, 14)
	k.bevel_box(p + Vector3(0, 6.2, -0.98), Vector3(1.75, 1.7, 0.6), "ru_red", 0.0, false, 0.18)
	k.cyl(p + Vector3(0, 7.15, -0.75), 0.75, 0.35, "ru_gold", false, Basis(), 18)
	k.bevel_box(p + Vector3(0, 6.35, 0.02), Vector3(0.85, 0.14, 0.12), "ru_dark", 0.0, false, 0.03)

## Acueducto roto (oeste): se sube por dos cornisas y se cruza saltando de arco en arco
func _build_aqueduct(k: RuinsKit) -> void:
	k.slab(Vector3(-22.0, 0, 2.0), Vector3(-18.6, 2.4, -1.4), "ru_wall")
	k.slab(Vector3(-24.6, 0, 2.0), Vector3(-22.0, 4.8, -1.4), "ru_wall")
	for q: Array in [[-24.6, -22.0], [-29.2, -26.7], [-36.2, -31.3]]:
		k.slab(Vector3(q[0], 4.2, 1.8), Vector3(q[1], 4.8, -1.2), "ru_floor")
	k.slab(Vector3(-36.2, 4.8, 1.8), Vector3(-31.3, 5.4, -1.2), "ru_floor")
	for x: float in [-27.95, -32.4, -35.4]:
		k.slab(Vector3(x - 0.7, 0, 1.3), Vector3(x + 0.7, 4.2, -0.7), "ru_wall")
		k.slab(Vector3(x - 0.95, 0, 1.55), Vector3(x + 0.95, 0.7, -0.95), "ru_big", false)
	for x: float in [-40.4, -45.0, -49.6]:
		k.slab(Vector3(x - 0.7, -3, 1.3), Vector3(x + 0.7, 4.2 + (x + 45) * 0.1, -0.7), "ru_wall")
	for x: float in [-42.7, -47.3]:
		k.arch(Vector3(x, 2.4, 0.3), 1.6, 1.9, "ru_wall", 0.6, 0.0, 8)
		k.slab(Vector3(x - 2.4, 4.6, 1.8), Vector3(x + 2.4, 5.2, -1.2), "ru_floor", false)
	for v in 4:
		k.vine(Vector3(-28.4 - v * 2.4, 4.2, 1.85), 2.0 + v % 2, v * 3.0)
	k.rubble(Vector3(-30.2, 0, 2.2), 2.4, 10, 30)
	_stele(k, 0, INSCR[0] + Vector3(-2.4, 0, 0), 90.0)

## Huerto de obeliscos (este): estanque seco que se cruza por los pilares
func _build_garden(k: RuinsKit) -> void:
	k.slab(Vector3(24, 0, 8), Vector3(24.8, 0.6, -14), "ru_stone")
	k.slab(Vector3(43.2, 0, 8), Vector3(44, 0.6, -14), "ru_stone")
	k.slab(Vector3(24, 0, -14), Vector3(44, 0.6, -14.8), "ru_stone")
	k.slab(Vector3(30.8, 0, 3.4), Vector3(37.2, 1.2, 0.4), "ru_wall")
	k.stairs(Vector3(34, 0, 6.4), Vector3(0, 0, -1), 3.0, 1.2, 3.2, "ru_floor")
	for q: Array in [[34.4, -2.2], [33.6, -4.5], [34.3, -6.8]]:
		k.post(Vector3(q[0], 0, q[1]), 1.2, 0.95)
	k.slab(Vector3(31.4, 0, -8.6), Vector3(36.6, 1.2, -13.0), "ru_wall")
	for q: Array in [[27.5, -3.0], [40.5, -3.0], [27.5, -11.0], [40.5, -11.0]]:
		k.obelisk(Vector3(q[0], 0, q[1]), 7.2, 0.85)
	_stele(k, 1, INSCR[1] + Vector3(0, 1.2, -1.6), 0.0)

## Cueva del cauce, bajo el estribo norte: tercera inscripción
func _build_cave(k: RuinsKit) -> void:
	var p: Vector3 = INSCR[2]
	k.slab(p + Vector3(-2.6, -0.8, 3.4), p + Vector3(1.6, 0.05, -1.6), "ru_floor")
	k.slab(p + Vector3(-2.6, -0.6, -0.9), p + Vector3(1.6, 4.4, -2.0), "ru_red")
	for s: float in [-2.2, 1.2]:
		k.column(p + Vector3(s, 0.0, 1.9), 3.6, 0.3)
	k.slab(p + Vector3(-2.8, 3.6, 2.5), p + Vector3(1.8, 4.1, -1.2), "ru_glyph")
	k.slab(p + Vector3(-3.0, 4.1, 2.7), p + Vector3(2.0, 4.4, -1.4), "ru_stone")
	_stele(k, 2, p + Vector3(-0.5, 0.05, -0.2), 0.0)

# ------------------------------------------------------------------ Gran Templo

func _build_temple(k: RuinsKit) -> void:
	var y0 := -1.0
	for t in CHUNK_TIERS.size():
		var h: float = CHUNK_TIERS[t][0]
		var y1: float = CHUNK_TIERS[t][1]
		k.block(Vector3(-h, y0, TZ + h), Vector3(h, y1, TZ - h), "ru_big" if t % 2 == 0 else "ru_wall")
		# talud, friso y cornisa en las cuatro caras
		for q in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * q)
			var c := Vector3(0, 0, TZ)
			var yaw := 90.0 * q
			k.bevel_box(c + b * Vector3(0, y1 - 0.2, h + 0.12), Vector3(h * 2.0 + 0.5, 0.4, 0.5), "ru_stone", yaw, false, 0.06)
			k.bevel_box(c + b * Vector3(0, y1 - 0.9, h + 0.05), Vector3(h * 2.0, 0.9, 0.14), "ru_red", yaw, false, 0.02)
			k.bevel_box(c + b * Vector3(0, y1 - 1.45, h + 0.08), Vector3(h * 2.0 + 0.2, 0.18, 0.24), "ru_gold", yaw, false, 0.03)
			k.bevel_box(c + b * Vector3(0, maxf(y0, 0.0) + 0.35, h + 0.2), Vector3(h * 2.0 + 0.5, 0.7, 0.45), "ru_stone", yaw, false, 0.08)
			for s: float in [-1.0, 1.0]:
				k.bevel_box(c + b * Vector3(s * (h - 0.8), y1 + 0.45, h - 0.8), Vector3(1.3, 0.9, 1.3), "ru_red", yaw, true, 0.1)
				k.cyl(c + b * Vector3(s * (h - 0.8), y1 + 1.05, h - 0.8), 0.42, 0.35, "ru_gold", false, Basis(), 14)
		y0 = y1
	# remate: santuario con cuatro puertas, cresta y anillo de oro
	var top := 19.2
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			k.slab(Vector3(x * 7.4, top, TZ + z * 7.4), Vector3(x * 2.4, top + 6.0, TZ + z * 2.4), "ru_wall")
	k.slab(Vector3(-8, top + 6.0, TZ + 8), Vector3(8, top + 7.0, TZ - 8), "ru_red")
	k.slab(Vector3(-8.4, top + 7.0, TZ + 8.4), Vector3(8.4, top + 7.4, TZ - 8.4), "ru_gold", false)
	k.slab(Vector3(-5.5, top + 7.4, TZ + 5.5), Vector3(5.5, top + 9.4, TZ - 5.5), "ru_wall")
	k.slab(Vector3(-5.8, top + 9.4, TZ + 5.8), Vector3(5.8, top + 9.8, TZ - 5.8), "ru_stone", false)
	var ringp := []
	for i in 33:
		ringp.append(Vector3(sin(TAU * i / 32.0) * 3.2, top + 13.4 + cos(TAU * i / 32.0) * 3.2, TZ))
	k.tube(ringp, RuinsMech._same(0.4, 33), "ru_gold", 10)
	for i in 7:
		var b := Basis(Vector3.BACK, TAU * i / 7.0)
		k.box_basis(Vector3(0, top + 13.4, TZ) + b * Vector3(0, 4.3, 0), Vector3(0.35, 1.2, 0.35), b, "ru_gold", false)
	# escalinata central, rota a media altura, y puerta principal sepultada
	for s: float in [-1.0, 1.0]:
		k.slab(Vector3(s * 4.4, 0, -14.8), Vector3(s * 3.4, 1.3, -22.0), "ru_stone")
	k.portal(Vector3(0, 0, -21.8), 4.0, 3.4, 0.9, "ru_stone")
	k.slab(Vector3(-2.0, 0, -21.7), Vector3(2.0, 3.4, -22.1), "ru_dark", false)
	k.rubble(Vector3(0, 0, -20.4), 2.6, 26, 40, "ru_big")
	k.rubble(Vector3(0.4, 0.7, -21.0), 1.7, 16, 41, "ru_wall")
	k.slab(Vector3(-1.9, 0, -20.2), Vector3(1.9, 1.5, -22.0), "ru_big")
	# estandartes rojos de piedra a los lados
	for x: float in [-24.0, -16.0, 21.5, 26.0]:
		k.slab(Vector3(x - 0.9, 1.0, -21.95), Vector3(x + 0.9, 3.3, -21.75), "ru_glyph", false)
	# --- fachada, lado derecho: tres cornisas de 2,4 m
	k.slab(Vector3(12.0, 0, -18.6), Vector3(17.0, 2.4, -22.0), "ru_stone")
	k.slab(Vector3(12.0, 4.8, -24.6), Vector3(17.0, 7.2, -27.5), "ru_stone")
	for q: Array in [[Vector3(12.0, 2.4, -18.6), Vector3(17.0, 2.4, -18.6)], [Vector3(11.0, 4.8, -22.0), Vector3(18.0, 4.8, -22.0)], [Vector3(12.0, 7.2, -24.6), Vector3(17.0, 7.2, -24.6)]]:
		k.slab(q[0] + Vector3(0, -0.14, 0.52), q[1] + Vector3(0, 0.02, 0.0) + Vector3(0, 0, 0.0), "ru_gold", false, 0.02)
	# carrera por la pared del segundo cuerpo hasta la repisa de la barra
	k.slab(Vector3(6.0, 7.6, -27.52), Vector3(12.2, 9.4, -27.4), "ru_red", false, 0.02)
	k.slab(Vector3(5.0, 9.6, -27.5), Vector3(12.4, 11.2, -28.2), "ru_wall")
	k.slab(Vector3(2.0, 6.6, -24.8), Vector3(6.0, 7.2, -27.5), "ru_stone")
	k.slab(Vector3(2.6, 4.8, -25.6), Vector3(5.4, 6.6, -27.5), "ru_wall")
	# barra entre dos ménsulas y repisa de la puerta
	k.pipe(Vector3(0.2, 9.62, -24.6), Vector3(0.2, 9.62, -27.5), 0.045, "ru_gold")
	k.slab(Vector3(0.05, 4.8, -24.35), Vector3(0.35, 9.95, -24.6), "ru_bronze")
	k.slab(Vector3(-8.4, 6.6, -24.2), Vector3(-2.2, 7.2, -27.5), "ru_stone")
	k.slab(Vector3(-7.6, 4.8, -25.0), Vector3(-3.0, 6.6, -27.5), "ru_wall")
	k.portal(Vector3(-5.0, 7.2, -27.3), 2.4, 3.0, 0.7, "ru_stone", true)
	k.slab(Vector3(-6.2, 7.2, -27.45), Vector3(-3.8, 10.2, -27.55), "ru_dark", false)
	# salida alta (tercer cuerpo)
	k.portal(Vector3(6.0, 14.4, TZ + 13.5 + 0.2), 2.6, 3.2, 0.7, "ru_stone", true)
	k.slab(Vector3(4.7, 14.4, TZ + 13.55), Vector3(7.3, 17.6, TZ + 13.45), "ru_dark", false)
	# bajada: bloques escalonados desde la salida alta hasta la plaza
	k.slab(Vector3(4.0, 9.6, -33.0 + 2.6), Vector3(8.0, 12.0, -33.0), "ru_wall")
	# --- grieta del costado oeste: tapiz que la oculta
	k.portal(CRACK + Vector3(-1.0, 0, 0), 2.2, 2.8, 0.6, "ru_dark", false, 90.0)
	k.slab(Vector3(-30.05, 0, -42.9), Vector3(-29.95, 2.8, -45.1), "asphalt", false, 0.01)
	k.slab(Vector3(-30.62, 0.5, -42.8), Vector3(-30.52, 4.3, -43.8), "mat_red", false, 0.02)
	k.slab(Vector3(-30.66, 4.25, -42.4), Vector3(-30.4, 4.45, -45.6), "ru_gold", false, 0.03)
	k.vine(Vector3(-30.5, 4.6, -44.9), 3.2, 3.0)
	k.vine(Vector3(-30.5, 4.6, -45.4), 2.6, 5.0)
	k.rubble(Vector3(-32.6, 0, -46.6), 1.8, 9, 44)
	for v in 14:
		k.vine(Vector3(-27.0 + v * 4.1, 4.75, -21.6), 1.5 + (v * 7 % 5) * 0.5, v * 2.2)
	for v in 9:
		k.vine(Vector3(-22.0 + v * 5.3, 9.55, -27.1), 1.6 + (v * 5 % 4) * 0.5, v * 1.7 + 4.0)

func _build_edges(k: RuinsKit) -> void:
	# acantilados y roca madre bajo la isla
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 40:
		var a := TAU * i / 40.0
		var d := R - 3.0 + r.randf_range(-3, 3)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		if absf(p.z - gorge_z(p.x)) < 15.0:
			continue
		var s := r.randf_range(5.0, 10.0)
		k.rock(p + Vector3(0, -s * 0.9 - 3.0, 0), Vector3(s * 1.4, s * 2.2, s), "rock", rad_to_deg(-a) + 90.0, false, 0.3, false)
	for i in 9:
		var a := TAU * i / 9.0
		k.rock(Vector3(cos(a) * 48.0, -52.0, sin(a) * 48.0), Vector3(62, 46, 52), "rock_d", i * 40.0, false, 0.35, false)
	k.rock(Vector3(0, -78, 0), Vector3(80, 60, 76), "rock_d", 20.0, false, 0.4, false)
	# cantos del cauce
	for i in 34:
		var x := r.randf_range(-70, 70)
		var z := gorge_z(x) + r.randf_range(-5.5, 5.5)
		if absf(x) < 7.0 or absf(absf(x) - 27.0) < 3.0:
			continue
		var s := r.randf_range(0.5, 1.7)
		k.rock(Vector3(x, height(x, z) + s * 0.2, z), Vector3(s * 1.3, s * 0.8, s), "rock", r.randf() * 180.0, s > 1.0, 0.25)

# ------------------------------------------------------------------ agua, nubes y horizonte

func _build_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 60
	for i in n:
		var x0 := -92.0 + 184.0 * i / n
		var x1 := -92.0 + 184.0 * (i + 1) / n
		var a := Vector3(x0, 0, gorge_z(x0) + 14.0)
		var b := Vector3(x1, 0, gorge_z(x1) + 14.0)
		var c := Vector3(x1, 0, gorge_z(x1) - 14.0)
		var d := Vector3(x0, 0, gorge_z(x0) - 14.0)
		for v: Vector3 in [a, d, b, b, d, c]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) * 0.1)
			st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = WorldBuilder.SEA_MAT
	m.set_shader_parameter("depth_override", 0.45)
	river = SealTemple.mesh_node(self, st.commit(), m, Vector3(0, RIVER_DRY, 0))
	river.name = "River"
	river.visible = false

	# caños: del Templo a la fuente y del borde de la isla al vacío
	for q: Array in [[Vector3(-88.5, RIVER_FULL - 13.0, gorge_z(-88)), 90.0, 20.0, 26.0], [Vector3(88.5, RIVER_FULL - 13.0, gorge_z(88)), 90.0, 20.0, 26.0],
			[Vector3(-19.5, 7.2, -27.25), 0.0, 4.0, 4.8], [Vector3(-19.5, 2.4, -21.7), 0.0, 4.6, 4.8]]:
		var qm := QuadMesh.new()
		qm.size = Vector2(q[2], q[3])
		var wm := ShaderMaterial.new()
		wm.shader = preload("res://shaders/waterfall.gdshader")
		var mi := SealTemple.mesh_node(self, qm, wm, q[0])
		mi.rotation.y = deg_to_rad(q[1])
		mi.visible = false
		falls.append(mi)

## Vuelve el agua (acontecimiento de la región). instant: ya estaba, sin animación.
func bring_water(instant := false) -> void:
	_river_want = RIVER_FULL
	river.visible = true
	for f in falls:
		f.visible = true
	if instant:
		_river_y = RIVER_FULL
	_apply_river()

func water_box() -> AABB:
	var o := global_position
	return AABB(o + Vector3(-85, BED - 2.0, GORGE_Z - 16.0), Vector3(170, RIVER_FULL - BED + 2.0, 32.0))

func _apply_river() -> void:
	river.position.y = _river_y
	_ground_mat.set_shader_parameter("base_y", global_position.y)
	_ground_mat.set_shader_parameter("wet_y", _river_y if river.visible else -999.0)

func _build_sky() -> void:
	_ground_mat.set_shader_parameter("base_y", global_position.y)
	for q: Array in [[-58.0, 2600.0], [-84.0, 3200.0]]:
		var pm := PlaneMesh.new()
		pm.size = Vector2(q[1], q[1])
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/cloud_sea.gdshader")
		SealTemple.mesh_node(self, pm, m, Vector3(0, q[0], 0)).name = "Clouds"
	# las otras regiones, en silueta
	var far := RuinsKit.new(self, "Horizonte")
	far.chunk_size = 1000000.0
	far.vis_end = 4000.0
	_isle(far, Vector3(0, -20, 560), 120, 26, "rock_d")                  # Ciudadela (al sur, de donde se viene)
	for i in 5:
		var h: float = [120.0, 60.0, 74.0, 46.0, 52.0][i]
		far.slab(Vector3(-14 + [0, 34, -36, 60, -64][i], 0, 540 + i * 9), Vector3(14 + [0, 28, -30, 52, -56][i], h, 566 + i * 9), "stucco_w", false, 1.5)
	_isle(far, Vector3(-560, 6, 120), 110, 30, "rock_d")                 # Cumbres
	for q: Array in [[Vector3(-590, 90, 110), Vector3(120, 210, 110)], [Vector3(-520, 60, 170), Vector3(90, 150, 90)], [Vector3(-560, 50, 60), Vector3(100, 130, 80)]]:
		far.rock(q[0], q[1], "tile", q[1].x, false, 0.5, false)
	_isle(far, Vector3(-430, -30, -330), 100, 20, "rock_d")              # Bosque
	for i in 16:
		far.blob(Vector3(-430 + sin(i * 2.4) * 80, 6 + (i % 3) * 7, -330 + cos(i * 1.7) * 70), Vector3(30, 24, 30), "jungle_leaf", i, 0.4, 6, 9)
	far.blob(Vector3(-430, 74, -330), Vector3(62, 36, 62), "jungle_leaf_l", 3.0, 0.4, 8, 12)
	far.cyl(Vector3(-430, 28, -330), 9.0, 70.0, "bark", false)
	for i in 6:                                                          # Celestiales
		var p := Vector3(330 + sin(i * 2.1) * 120, 80 + i * 16, 200 + cos(i * 1.6) * 130)
		_isle(far, p, 26 + (i % 3) * 9, 10, "rock")
		far.slab(p + Vector3(-5, 0, -5), p + Vector3(5, 26, 5), "stucco_w", false, 0.8)
	_isle(far, Vector3(470, -30, -300), 90, 24, "rock_d")                # Laboratorio
	for i in 4:
		far.slab(Vector3(440 + i * 18, -8, -330 + i * 12), Vector3(456 + i * 18, 34 + (i * 17 % 30), -312 + i * 12), "graphite", false, 1.0)
	far.commit()
	for mi in far.root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# haz de la Torre del Origen y cristal del Laboratorio
	var cy := CylinderMesh.new()
	cy.top_radius = 5.0
	cy.bottom_radius = 7.0
	cy.height = 420.0
	SealTemple.mesh_node(self, cy, SealTemple.emissive("farbeam", Color(0.3, 0.75, 1.0), 1.0, 0.4), Vector3(0, 320, 553))
	var pm2 := PrismMesh.new()
	pm2.size = Vector3(34, 90, 34)
	SealTemple.mesh_node(self, pm2, SealTemple.emissive("farcrystal", Color(0.62, 0.25, 1.0), 1.6), Vector3(480, 40, -340))

func _isle(k: RuinsKit, c: Vector3, r: float, h: float, m: String) -> void:
	k.rock(c + Vector3(0, -h * 0.5, 0), Vector3(r * 2.0, h, r * 1.8), m, r, false, 0.25, false)
	k.rock(c + Vector3(0, -h * 1.5, 0), Vector3(r * 1.35, h * 1.6, r * 1.2), m, r + 30.0, false, 0.4, false)
	k.rock(c + Vector3(0, -h * 2.5, 0), Vector3(r * 0.6, h * 1.6, r * 0.6), m, r + 70.0, false, 0.5, false)

func spawn_npc() -> void:
	if npc != null:
		return
	npc = NpcActor.new()
	npc.position = BRUNO
	add_child(npc)
	var g := RandomNumberGenerator.new()
	g.seed = 31
	if not npc.build(g):
		npc.queue_free()
		npc = null
		return
	npc.rotation.y = PI * 0.75

# ------------------------------------------------------------------ cada fotograma

func _physics_process(dt: float) -> void:
	if player == null or not visible:
		return
	_t += dt
	if absf(_river_y - _river_want) > 0.01:
		_river_y = move_toward(_river_y, _river_want, dt * 0.75)
		_apply_river()
	var pp := player.global_position
	for i in 3:
		if read[i]:
			continue
		var d: Vector3 = to_global(steles[i].pos) - pp
		if Vector2(d.x, d.z).length() < 2.3 and absf(d.y) < 1.6:
			set_read(i, true)
			inscription_read.emit(i)
	var l := to_local(pp)
	if l.distance_to(DOOR + Vector3(0, 0, 0.6)) < 1.3:
		door_reached.emit("puerta")
	elif l.distance_to(CRACK + Vector3(-1.7, 0, 0)) < 1.2:
		door_reached.emit("grieta")
