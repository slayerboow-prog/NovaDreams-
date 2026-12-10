class_name Collectibles
extends Node3D
## Objetos del mapa del sistema RPG:
##   · Fragmentos azules (10 XP), cristales dorados (50 XP) y núcleos morados (150 XP): cada uno se
##     recoge UNA vez (se guarda su id); giran, flotan y brillan, y al cogerlos suenan y estallan.
##   · Botiquines verdes (+35 de vida): vuelven a salir a los 90 s.
##   · Zonas seguras (anillo verde): curan, recuperan concentración y consolidan la puntuación.
## Se colocan sobre los spots de parkour del mapa (posiciones fijas: siempre los mismos sitios).

signal collected(kind: String, id: String, pos: Vector3)
signal healed(amount: float, pos: Vector3)

const KINDS := {
	"fragment": [Color(0.3, 0.7, 1.0), 0.26],
	"crystal": [Color(1.0, 0.8, 0.25), 0.34],
	"core": [Color(0.75, 0.35, 1.0), 0.32],
}
const PICK_R := 1.5
const HEAL_RESPAWN := 90.0
const HEAL_AMOUNT := 35.0
const SAFE_R := 5.0

var items := []              # {id, kind, pos, mm, idx, taken}
var heals := []              # {pos, cd, idx}
var safe_zones := []         # {pos, name}
var _mm := {}                # kind -> MultiMeshInstance3D
var _heal_mm: MultiMeshInstance3D
var _burst: CPUParticles3D
var player: Node3D
var saved: Dictionary = {}   # ids ya recogidos (SaveData.progress.collected)

var ready_ := false

func setup(level_info: Dictionary, pl: Node3D, collected_ids: Dictionary) -> void:
	player = pl
	saved = collected_ids
	_build.call_deferred(level_info)

## Se coloca tras un par de pasos de física (las colisiones del mundo recién creado aún no están
## en el espacio físico en el mismo fotograma)
func _build(level_info: Dictionary) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var spots: Array = level_info.get("spots", [])
	var counts := {"fragment": 0, "crystal": 0, "core": 0}
	var plan := []
	for i in spots.size():
		var kind := ""
		if i % 61 == 7:
			kind = "core"
		elif i % 19 == 3:
			kind = "crystal"
		elif i % 5 == 0:
			kind = "fragment"
		elif i % 37 == 11:
			kind = "heal"
		if kind == "":
			continue
		var p: Vector3 = spots[i][1]
		var y := _ground(space, p)
		if y == -INF:
			continue
		plan.append([kind, Vector3(p.x, y + 1.1, p.z), i])
	for kind in KINDS:
		var list := plan.filter(func(e): return e[0] == kind)
		_mm[kind] = _make_mm(kind, list.size())
		for j in list.size():
			var e: Array = list[j]
			var id := "%s_%d" % [kind, int(e[2])]
			var it := {"id": id, "kind": kind, "pos": e[1], "idx": j, "taken": saved.has(id)}
			items.append(it)
			_place(_mm[kind], j, e[1], not it.taken)
			counts[kind] += 1
	var hl := plan.filter(func(e): return e[0] == "heal")
	_heal_mm = _make_heal_mm(hl.size())
	for j in hl.size():
		heals.append({"pos": hl[j][1], "cd": 0.0, "idx": j})
		_place(_heal_mm, j, hl[j][1], true)
	# Zonas seguras: las apariciones de los distritos (sin repetir las que están juntas)
	var sp: Dictionary = level_info.get("spawns", {})
	for k in sp:
		var pos: Vector3 = sp[k][0]
		var near := false
		for z in safe_zones:
			if (z.pos as Vector3).distance_to(pos) < 25.0:
				near = true
		if not near:
			safe_zones.append({"pos": pos, "name": String(k)})
			_make_safe_visual(pos)
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.amount = 28
	_burst.lifetime = 0.7
	_burst.spread = 180.0
	_burst.initial_velocity_min = 2.0
	_burst.initial_velocity_max = 4.5
	_burst.gravity = Vector3(0, -4, 0)
	_burst.scale_amount_min = 0.5
	var bm := SphereMesh.new()
	bm.radius = 0.05; bm.height = 0.1; bm.radial_segments = 6; bm.rings = 3
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.vertex_color_use_as_albedo = true
	bm.material = bmat
	_burst.mesh = bm
	_burst.top_level = true
	add_child(_burst)
	ready_ = true

## Tras cambiar la partida guardada (repartir de nuevo, pruebas): vuelve a leer qué está recogido
func resync() -> void:
	var col: Dictionary = SaveData.progress.get("collected", {})
	for it in items:
		it.taken = col.has(it.id)
		_place(_mm[it.kind], it.idx, it.pos, not it.taken)

func total(kind := "") -> int:
	return items.filter(func(it): return kind == "" or it.kind == kind).size()

func taken_count(kind := "") -> int:
	return items.filter(func(it): return it.taken and (kind == "" or it.kind == kind)).size()

static func _ground(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0)
	q.collision_mask = 1
	var h := space.intersect_ray(q)
	return float((h.position as Vector3).y) if not h.is_empty() else -INF

func _shader(col: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * 2.0 + id * 1.7;
	mat2 r = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
	VERTEX.xz = r * VERTEX.xz;
	VERTEX.y += sin(TIME * 2.4 + id) * 0.12;
}
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = col.rgb * (1.2 + 1.8 * rim);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", col)
	return m

func _make_mm(kind: String, n: int) -> MultiMeshInstance3D:
	var d: Array = KINDS[kind]
	var mesh: Mesh
	match kind:
		"fragment":
			var pm := PrismMesh.new()
			pm.size = Vector3(1, 1.6, 1) * float(d[1])
			mesh = pm
		"crystal":
			# Diamante (octaedro alargado)
			var dm := SphereMesh.new()
			dm.radius = float(d[1]) * 0.6; dm.height = float(d[1]) * 1.8; dm.radial_segments = 4; dm.rings = 1
			mesh = dm
		_:
			var sm := SphereMesh.new()
			sm.radius = float(d[1]); sm.height = float(d[1]) * 2.0; sm.radial_segments = 12; sm.rings = 6
			mesh = sm
	mesh.surface_set_material(0, _shader(d[0]))
	return _mm_node(mesh, n)

func _make_heal_mm(n: int) -> MultiMeshInstance3D:
	var bx := BoxMesh.new()
	bx.size = Vector3(0.36, 0.12, 0.12)
	var st := SurfaceTool.new()
	st.append_from(bx, 0, Transform3D.IDENTITY)
	st.append_from(bx, 0, Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO))
	var mesh := st.commit()
	mesh.surface_set_material(0, _shader(Color(0.3, 1.0, 0.45)))
	return _mm_node(mesh, n)

func _mm_node(mesh: Mesh, n: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	add_child(mi)
	return mi

func _place(mi: MultiMeshInstance3D, i: int, p: Vector3, visible_: bool) -> void:
	mi.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE if visible_ else Vector3.ONE * 0.0001), p))

func _make_safe_visual(p: Vector3) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = SAFE_R - 0.12
	tm.outer_radius = SAFE_R
	tm.rings = 48
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.35, 1.0, 0.55, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.position = p + Vector3.UP * 0.06
	mi.scale = Vector3(1, 0.15, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var lb := Label3D.new()
	lb.text = "ZONA SEGURA"
	lb.font_size = 64
	lb.pixel_size = 0.01
	lb.modulate = Color(0.45, 1.0, 0.6)
	lb.outline_size = 12
	lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lb.position = p + Vector3(0, 3.0, 0)
	add_child(lb)

## Zona segura en la que está el jugador (o {})
func safe_zone_at(p: Vector3) -> Dictionary:
	for z in safe_zones:
		var d: Vector3 = p - (z.pos as Vector3)
		if Vector2(d.x, d.z).length() < SAFE_R and absf(d.y) < 3.0:
			return z
	return {}

func _physics_process(dt: float) -> void:
	if player == null or not ready_:
		return
	var c := player.global_position + Vector3.UP * 0.9
	for it in items:
		if it.taken:
			continue
		if c.distance_squared_to(it.pos) < PICK_R * PICK_R:
			it.taken = true
			SaveData.progress.collected[it.id] = true
			_place(_mm[it.kind], it.idx, it.pos, false)
			_pop(it.pos, KINDS[it.kind][0])
			collected.emit(it.kind, it.id, it.pos)
	for h in heals:
		if h.cd > 0.0:
			h.cd -= dt
			if h.cd <= 0.0:
				_place(_heal_mm, h.idx, h.pos, true)
			continue
		if c.distance_squared_to(h.pos) < PICK_R * PICK_R:
			h.cd = HEAL_RESPAWN
			_place(_heal_mm, h.idx, h.pos, false)
			_pop(h.pos, Color(0.3, 1.0, 0.45))
			healed.emit(HEAL_AMOUNT, h.pos)

func _pop(p: Vector3, col: Color) -> void:
	_burst.global_position = p
	_burst.color = col
	_burst.restart()
	_burst.emitting = true
