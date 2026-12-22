class_name CreatorPreview
extends SubViewport
## FREERUN CREATOR · estudio de una pieza: la construye con el mismo código que el juego y la
## fotografía con luz de estudio y fondo transparente. Lo usan la vista 3D del panel de propiedades
## (solo se dibuja cuando la pieza cambia) y tools/creator_thumbs.gd (miniaturas de la biblioteca).

var world: CreatorWorld
var cam: Camera3D
var _sig := ""
var _type := ""
var _left := 0                       # fotogramas que faltan por dibujar
## Piezas cuya cara buena mira a −Z (pantallas, puertas, cornisas)
const FRONT_Z := ["billboard", "clock", "ledge_wall", "building", "container", "ac_unit", "launcher", "booster", "conveyor"]

func _init(px := Vector2i(256, 256)) -> void:
	size = px
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.72, 0.8, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.83, 1.0)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	cam = Camera3D.new()
	cam.environment = env
	cam.fov = 24.0
	cam.near = 0.1
	cam.far = 400.0
	add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, 62, 0)
	key.light_color = Color(1.0, 0.95, 0.86)
	key.light_energy = 0.72
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 120.0
	add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 125, 0)
	rim.light_color = Color(0.6, 0.78, 1.0)
	rim.light_energy = 0.55
	add_child(rim)

## Monta la pieza `o` (dict del mapa). Devuelve false si ya estaba igual (no hay nada que dibujar).
func show_piece(o: Dictionary) -> bool:
	var sig := JSON.stringify([o.t, o.s, o.m, o.get("c", {})])
	if sig == _sig:
		return false
	_sig = sig
	_type = String(o.t)
	if world:
		world.queue_free()
		remove_child(world)
	world = CreatorWorld.new()
	world.with_stage = false
	world.animate = false
	add_child(world)
	var c: Dictionary = o.duplicate(true)
	c.p = [0.0, 0.0, 0.0]
	c.r = [0.0, 0.0, 0.0]
	c.i = 1
	world.setup({"objs": [c], "env": {}}, true)
	_frame()
	# unos fotogramas: el primero puede salir vacío mientras se compilan los materiales
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_left = 6
	return true

func _process(_dt: float) -> void:
	if _left > 0:
		_left -= 1
		if _left == 0:
			render_target_update_mode = SubViewport.UPDATE_DISABLED

func _frame() -> void:
	var a := AABB()
	var first := true
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var mi := n as GeometryInstance3D
		if mi is MeshInstance3D and (mi as MeshInstance3D).mesh == null:
			continue
		var b := world.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		a = b if first else a.merge(b)
		first = false
	if first:
		a = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	# las piezas alargadas en x se miran más de frente; el resto, en tres cuartos
	var yaw := deg_to_rad(32.0 if a.size.x > a.size.z * 0.5 else 48.0)
	if a.size.z < 0.6 and a.size.x > 1.0:
		yaw = deg_to_rad(28.0)
	if _type in FRONT_Z:
		yaw = PI - yaw
	var pit := deg_to_rad(24.0)
	var dir := Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit))
	var ctr := a.get_center()
	var asp := float(size.x) / size.y
	cam.basis = Basis.looking_at(-dir, Vector3.UP)
	var t := tan(deg_to_rad(cam.fov * 0.5)) * 0.93
	var inv := cam.basis.inverse()
	var d := 0.5
	# encuadre exacto: dos pasadas (centrar lo proyectado y ajustar la distancia)
	for pass_i in 3:
		d = 0.5
		for i in 8:
			var q := inv * (a.position + a.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - ctr)
			d = maxf(d, q.z + maxf(absf(q.x) / (t * asp), absf(q.y) / t))
		var lo := Vector2(INF, INF)
		var hi := -lo
		for i in 8:
			var q := inv * (a.position + a.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - ctr)
			var s := Vector2(q.x, q.y) / (d - q.z)
			lo = lo.min(s)
			hi = hi.max(s)
		var m := (lo + hi) * 0.5 * d
		ctr += cam.basis * Vector3(m.x, m.y, 0)
	cam.position = world.position + ctr + dir * d
	cam.current = true
