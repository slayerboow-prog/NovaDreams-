class_name CreatorWorld
extends Node3D
## FREERUN CREATOR · el mapa construido en la escena.
##
## Se monta lejos de la isla (ORIGIN, mar abierto al sur): la isla y sus distritos quedan fuera
## de la distancia de dibujado y no se toca nada del mundo principal. Tiene:
##   · el escenario: suelo de construcción (con cuadrícula en el editor), mar y horizonte
##   · una pieza = un nodo «O<id>» con sus mallas (WorldKit: mismos materiales que el juego) y su
##     colisión exacta; se reconstruye sola cuando cambia (tamaño, material, ajustes)
##   · los mecanismos: plataformas móviles y ascensores (AnimatableBody3D: llevan al atleta
##     encima con la física de siempre), barras giratorias, péndulos, rodillos y obstáculos
##     oscilantes (golpean con PlayerController.knock, como en el Parque Extremo) y plataformas
##     que avisan parpadeando y desaparecen
##   · las piezas funcionales: salida, meta, checkpoints, puntos de reaparición, cronómetros y
##     zonas de activación (las consulta CreatorPlay)
## Todo se mueve con el reloj del mapa (determinista: el mismo ritmo para todos los jugadores).

const ORIGIN := Vector3(0.0, 0.0, 1500.0)
const SEA_Y := -0.6
const FALL_Y := -1.2                    # por debajo del suelo = al agua

signal gem_taken(got: int, total: int)
signal pushed(kind: String)                 # acelerador o lanzador: sonido
signal trapped                              # tocó una trampa: vuelve al último control
signal signal_changed(id: int, on: bool)

var logic := CreatorLogic.new(self)
var map: Dictionary = {}
var editor := true                      # en el editor: zonas visibles, sin golpes ni luces
var clock := 0.0
var animate := true
var nodes := {}                         # id -> Node3D
var movers := {}                        # id -> {node, kind, o, base_xf, shapes, hazard...}
var player: PlayerController
var stage: Node3D
var grid: MeshInstance3D
var _twins := {}                     # firma de pieza -> id de una igual ya construida
var _keys := {}
var _knock_cd := 0.0
var _mats := {}
var with_stage := true                  # false: solo las piezas (miniaturas de la biblioteca)

func setup(m: Dictionary, in_editor: bool) -> void:
	map = m
	editor = in_editor
	position = ORIGIN
	if with_stage:
		build_stage()
	for o in map.objs:
		add_obj(o)

# ================================================================== escenario

## Distrito y horizonte ya construidos, por tamaño de plataforma: editor, portada y prueba usan el
## mismo (se copian los nodos y se comparten las mallas). Se suelta al salir del Creator.
static var _scenery_cache := {}

static func _scenery(half: float) -> Node3D:
	if not _scenery_cache.has(half):
		drop_scenery()                    # solo se guarda un tamaño
		var n := Node3D.new()
		n.name = "Scenery"
		var near := CreatorKit3D.new(n, "Near")
		near.chunk_size = 1000000.0
		near.vis_end = 2000.0
		CreatorStage.build(near, half)
		near.commit()
		# horizonte: ciudad, faro, islotes y montañas (solo vista)
		var far := CreatorKit3D.new(n, "Far")
		far.chunk_size = 1000000.0
		far.vis_end = 4000.0
		ArenaBuilder.creator_backdrop(far, half + CreatorStage.CANAL + CreatorStage.DEPTH - 12.0)
		far.commit()
		for mi in n.get_node("Far").find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scenery_cache[half] = n
	return (_scenery_cache[half] as Node3D).duplicate()

static func drop_scenery() -> void:
	for n: Node3D in _scenery_cache.values():
		n.free()
	_scenery_cache.clear()

func build_stage() -> void:
	if stage:
		stage.queue_free()
	stage = Node3D.new()
	stage.name = "Stage"
	add_child(stage)
	var env: Dictionary = map.env
	var half := float(env.size) * 0.5
	var kit := CreatorKit3D.new(stage, "Ground")
	kit.chunk_size = 1000000.0
	kit.vis_end = 2000.0
	var g := String(env.ground)
	# losa del suelo (colisión exacta) y zócalo que baja al agua
	kit.box(Vector3(0, -0.5, 0), Vector3(half * 2.0, 1.0, half * 2.0), g, 0.0, true)
	kit.box(Vector3(0, -2.6, 0), Vector3(half * 2.0 - 4.0, 3.4, half * 2.0 - 4.0), "arena_conc_d", 0.0, false)
	kit.commit()
	stage.add_child(_scenery(half))
	if bool(env.get("sea", true)):
		var sea := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(4000, 4000)
		pm.subdivide_width = 40
		pm.subdivide_depth = 40
		sea.mesh = pm
		sea.position = Vector3(0, SEA_Y, 0)
		var m := ShaderMaterial.new()
		m.shader = WorldBuilder.SEA_MAT
		m.set_shader_parameter("depth_override", 0.85)
		sea.material_override = m
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sea.name = "Sea"
		stage.add_child(sea)
	if editor:
		_build_grid(half)
	apply_sky()

## Mañana de costa: sol alto por la izquierda de la vista inicial (las caras que mira el creador
## quedan iluminadas), sombras definidas, cielo azul saturado y aire limpio
const DAY := {
	"top": Color(0.05, 0.27, 0.74), "hor": Color(0.55, 0.77, 0.98), "ghor": Color(0.45, 0.62, 0.8),
	"sun_e": 1.6, "sun_c": Color(1.0, 0.84, 0.62), "sun_r": Vector3(-38, -38, 0),
	"amb": 0.5, "fog_c": Color(0.5, 0.72, 0.96), "fog_d": 0.0014, "exp": 0.95, "sat": 1.2,
}

func apply_sky() -> void:
	var sky := String(map.env.get("sky", "dia"))
	ZoneAtmosphere.override = DAY if sky == "dia" else ZoneAtmosphere.PRESETS.get({"tarde": "skyline", "noche": "neon"}.get(sky, "arena"), {})
	# en los menús y en el editor el ambiente no se actualiza solo (ZoneAtmosphere espera a que
	# se esté jugando): se aplica aquí el cielo, el sol y la niebla del mapa
	var g := get_parent()
	while g != null and not (g.get("atmosphere") is ZoneAtmosphere):
		g = g.get_parent()
	if g != null:
		var at: ZoneAtmosphere = g.get("atmosphere")
		at._apply_mix(at._override_mix())

const GRID_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float grid_step = 1.0;
uniform vec4 col : source_color = vec4(0.45, 0.9, 1.0, 0.3);
uniform vec4 major : source_color = vec4(0.3, 0.9, 1.0, 0.75);
varying vec3 wp;
varying vec2 lp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX.xz;
}
float gline(vec2 p, float s) {
	vec2 q = p / s;
	vec2 g = abs(fract(q - 0.5) - 0.5) / max(fwidth(q), vec2(1e-4));
	return 1.0 - min(min(g.x, g.y), 1.0);
}
void fragment() {
	float a = gline(lp, grid_step) * col.a;
	float b = gline(lp, grid_step * 5.0) * major.a;
	float fade = clamp(1.0 - length(wp - CAMERA_POSITION_WORLD) / 90.0, 0.0, 1.0);
	ALBEDO = b > a ? major.rgb : col.rgb;
	ALPHA = max(a, b) * fade;
}
"""

func _build_grid(half: float) -> void:
	grid = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half * 2.0, half * 2.0)
	grid.mesh = pm
	grid.position = Vector3(0, 0.012, 0)
	var sh := Shader.new()
	sh.code = GRID_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	grid.material_override = m
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.name = "Grid"
	stage.add_child(grid)

func set_grid_step(s: float) -> void:
	if grid:
		grid.visible = s > 0.0
		(grid.material_override as ShaderMaterial).set_shader_parameter("grid_step", maxf(s, 0.25))

# ================================================================== piezas

func add_obj(o: Dictionary) -> Node3D:
	var id := int(o.i)
	remove_obj(id)
	var t := String(o.t)
	var d := CreatorCatalog.info(t)
	if d.is_empty():
		return null
	# una pieza igual a otra que ya está puesta se copia (mallas y formas compartidas): los mapas
	# grandes abren antes y ocupan menos memoria
	var key := "" if d.has("dyn") else JSON.stringify([t, o.s, o.get("m", ""), o.get("c", {})])
	var twin: Node3D = nodes.get(_twins.get(key, -1))
	if key != "" and twin != null and _keys.get(_twins[key], "") == key:
		var cp: Node3D = twin.duplicate()
		cp.name = "O%d" % id
		cp.transform = CreatorMap.obj_xf(o)
		add_child(cp)
		nodes[id] = cp
		logic.dirty = true
		_keys[id] = key
		return cp
	_twins[key] = id
	_keys[id] = key
	var n := Node3D.new()
	n.name = "O%d" % id
	n.transform = CreatorMap.obj_xf(o)
	add_child(n)
	var s := CreatorMap.obj_size(o)
	var cfg: Dictionary = o.get("c", {})
	var mat := CreatorKit3D.tinted(String(o.get("m", d.mat)), int(cfg.get("col", 0)))
	var kit := CreatorKit3D.new(n, "K")
	kit.chunk_size = 1000000.0
	kit.vis_end = 450.0
	CreatorCatalog.build(kit, t, s, mat, cfg, n, editor)
	kit.commit()
	nodes[id] = n
	logic.dirty = true
	if d.has("dyn"):
		_add_mover(id, o, n, d, s, mat, cfg)
	return n

func remove_obj(id: int) -> void:
	if nodes.has(id):
		var n: Node3D = nodes[id]
		n.queue_free()
		remove_child(n)
		nodes.erase(id)
	movers.erase(id)
	logic.dirty = true
	logic.st.erase(id)

## Solo mueve/gira la pieza (sin reconstruir la malla): arrastres fluidos en el editor
func place_obj(o: Dictionary) -> void:
	var id := int(o.i)
	if nodes.has(id):
		nodes[id].transform = CreatorMap.obj_xf(o)
		if movers.has(id):
			movers[id].base = Transform3D.IDENTITY

func rebuild_all() -> void:
	for id in nodes.keys():
		remove_obj(id)
	for o in map.objs:
		add_obj(o)

func _add_mover(id: int, o: Dictionary, n: Node3D, d: Dictionary, s: Vector3, mat: String, cfg: Dictionary) -> void:
	var kind := String(d.dyn)
	var body: Node3D
	var shapes := []
	var solid := kind in ["slide", "lift", "vanish", "sweep", "door", "crush", "crumble"]
	if solid:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = true
		ab.collision_layer = 1
		ab.collision_mask = 0
		body = ab
	else:
		body = Node3D.new()
	body.name = "Mov"
	if kind == "pend":
		body.position = Vector3(0, s.y, 0)
	elif kind == "roll":
		body.position = Vector3(0, s.y * 0.5 + 0.02, 0)
	n.add_child(body)
	var kit := CreatorKit3D.new(body, "K")
	kit.chunk_size = 1000000.0
	kit.vis_end = 450.0
	shapes = CreatorCatalog.build_moving(kit, String(o.t), s, mat, cfg)
	kit.commit()
	if solid:
		for sh in shapes:
			if sh.shape == "box":
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = sh.size
				cs.shape = bs
				cs.position = sh.pos
				body.add_child(cs)
	movers[id] = {"node": body, "kind": kind, "o": o, "s": s, "shapes": shapes, "hidden": false, "tt": 0.0, "base": Transform3D.IDENTITY}
	if CreatorParts.has(String(o.t)):
		CreatorParts.build_fx(body, String(o.t), s, cfg)
		logic.animate(id, movers[id], 0.0)
	else:
		_pose_mover(movers[id], clock)

func _pose_mover(mv: Dictionary, tt: float) -> void:
	var o: Dictionary = mv.o
	var c: Dictionary = o.get("c", {})
	var s: Vector3 = mv.s
	var body: Node3D = mv.node
	if not is_instance_valid(body):
		return
	var ph := float(c.get("phase", 0.0))
	match String(mv.kind):
		"slide":
			var per := maxf(float(c.get("period", 4.0)), 0.5)
			var off := sin(TAU * (tt / per + ph)) * float(c.get("dist", 4.0)) * 0.5
			body.position = Vector3(off, 0, 0) if String(c.get("axis", "x")) == "x" else Vector3(0, 0, off)
		"lift":
			var per2 := maxf(float(c.get("period", 5.0)), 0.5)
			body.position = Vector3(0, (0.5 - 0.5 * cos(TAU * (tt / per2 + ph))) * float(c.get("dist", 3.0)), 0)
		"sweep":
			var per3 := maxf(float(c.get("period", 2.6)), 0.5)
			body.position = Vector3(sin(TAU * (tt / per3 + ph)) * float(c.get("dist", 3.0)) * 0.5, 0, 0)
		"spin":
			body.rotation.y = TAU * (tt * float(c.get("speed", 0.35)) + ph)
		"roll":
			body.rotation.x = TAU * (tt * float(c.get("speed", 0.6)) + ph)
		"pend":
			var per4 := maxf(float(c.get("period", 3.2)), 0.5)
			body.rotation.x = deg_to_rad(float(c.get("angle", 55.0))) * sin(TAU * (tt / per4 + ph))
		"vanish":
			var on := float(c.get("on", 2.5))
			var offt := float(c.get("off", 1.5))
			var cyc := on + offt
			var k := fposmod(tt + ph * cyc, cyc)
			var linked := logic.linked(int(o.i))
			var shown := (logic.powered(int(o.i), c) if linked else k < on) or editor          # en el editor siempre a la vista
			var warn := shown and k > on - 0.8 and not editor and not linked
			body.visible = shown and not (warn and int(k * 10.0) % 2 == 0)
			if shown != not mv.hidden:
				mv.hidden = not shown
				for ch in body.get_children():
					if ch is CollisionShape3D:
						ch.set_deferred("disabled", not shown)

func _physics_process(dt: float) -> void:
	if animate:
		clock += dt
		logic.tick(dt)
	for id in movers:
		var mv: Dictionary = movers[id]
		if not CreatorParts.has(String(mv.o.t)):
			_pose_mover(mv, time_of(id))
	if not editor and player != null:
		_knock_cd = maxf(_knock_cd - dt, 0.0)
		if _knock_cd <= 0.0:
			_check_hazards()

## Reloj de un mecanismo: el del mapa, o el suyo si depende de una señal (se para sin ella)
func time_of(id: int) -> float:
	return float(movers[id].tt) if logic.linked(id) else clock

## Golpes de los mecanismos que no son plataformas (giratorias, péndulos, rodillos, oscilantes)
func _check_hazards() -> void:
	var pp := player.global_position + Vector3.UP * 0.9
	for id in movers:
		var mv: Dictionary = movers[id]
		var body: Node3D = mv.node
		if not is_instance_valid(body) or not logic.powered(id, mv.o.c):
			continue
		var clock := time_of(id)
		var s: Vector3 = mv.s
		var inv := body.global_transform.affine_inverse()
		var lp := inv * pp
		var hit := false
		var push := Vector3.ZERO
		match String(mv.kind):
			"spin":
				# brazos cruzados a la altura s.y (en el sistema del nodo que gira)
				if absf(lp.y - s.y) < 0.75 and Vector2(lp.x, lp.z).length() < s.x * 0.5 + 0.3:
					if absf(lp.z) < 0.45 or absf(lp.x) < 0.45:
						hit = true
						var tang := body.global_transform.basis * Vector3(-lp.z, 0, lp.x).normalized()
						push = tang * 8.0 * signf(float(mv.o.c.get("speed", 0.35))) + Vector3.UP * 3.0
			"pend":
				var arm := s.y - 0.9
				var ball := body.global_transform * Vector3(0, -arm, 0)
				if ball.distance_to(pp) < s.x * 0.5 + 0.45:
					hit = true
					var swing := body.global_transform.basis.z * signf(cos(TAU * clock / maxf(float(mv.o.c.get("period", 3.2)), 0.5)))
					push = swing * 9.0 + Vector3.UP * 3.5
			"roll":
				if absf(lp.x) < s.x * 0.5 and Vector2(lp.y, lp.z).length() < s.y * 0.5 + 0.35:
					hit = true
					push = body.global_transform.basis.z * -7.0 + Vector3.UP * 4.0
			"sweep":
				var lp2 := lp - Vector3(0, s.y * 0.5 + 0.3, 0)
				if absf(lp2.x) < s.x * 0.5 + 0.3 and absf(lp2.y) < s.y * 0.5 + 0.6 and absf(lp2.z) < s.z * 0.5 + 0.35:
					hit = true
					var dir := signf(cos(TAU * clock / maxf(float(mv.o.c.get("period", 2.6)), 0.5)))
					push = body.global_transform.basis.x * dir * 8.0 + Vector3.UP * 3.0
		if hit:
			player.knock(push)
			_knock_cd = 1.2
			return

# ================================================================== funcionales

## Camas elásticas del mapa en coordenadas del mundo, con el formato de PlayerController.trampolines
func trampolines() -> Array:
	var out: Array = []
	for o in funcs("tramp"):
		var n: Node3D = nodes.get(int(o.i))
		if n == null:
			continue
		var s := CreatorMap.obj_size(o)
		var fw := 0.35
		var xf := n.global_transform
		var r := Rect2()
		var first := true
		for c in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
			var w: Vector3 = xf * (c * Vector3(s.x * 0.5 - fw, 0, s.z * 0.5 - fw))
			if first:
				r = Rect2(w.x, w.z, 0, 0)
				first = false
			else:
				r = r.expand(Vector2(w.x, w.z))
		var bed: Node3D = n.find_child("TrampBed", true, false)
		out.append({"rect": r, "y": (xf * Vector3(0, s.y, 0)).y, "node": bed, "rest_y": bed.position.y if bed else 0.0})
	return out

func funcs(kind: String) -> Array:
	var out: Array = []
	for o in map.objs:
		if String(CreatorCatalog.info(String(o.t)).get("fn", "")) == kind:
			out.append(o)
	return out

## Salida: [posición mundo encima del pad, dirección] o [] si no hay
func start_spot() -> Array:
	var st := funcs("start")
	if st.is_empty():
		return []
	var o: Dictionary = st[0]
	var xf := CreatorMap.obj_xf(o)
	var s := CreatorMap.obj_size(o)
	var p := global_transform * (xf * Vector3(0, s.y + 0.05, 0))
	var fwd := (xf.basis * Vector3.FORWARD)
	fwd.y = 0
	return [p, fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD]

## ¿Está el punto (mundo) dentro de la pieza (con margen)?
func inside(o: Dictionary, wp: Vector3, grow := 0.3) -> bool:
	var lp := (global_transform * CreatorMap.obj_xf(o)).affine_inverse() * wp
	var la := CreatorCatalog.local_aabb(String(o.t), CreatorMap.obj_size(o), o.get("c", {})).grow(grow)
	return la.has_point(lp)

func update_clocks(txt: String) -> void:
	for o in funcs("clock"):
		var n: Node3D = nodes.get(int(o.i))
		if n:
			var lb := n.get_node_or_null("ClockLabel") as Label3D
			if lb:
				lb.text = txt

## Fusiona las mallas fijas (al probar el mapa): muchas menos llamadas de dibujo en el móvil
func merge_static() -> Array:
	var keep: Array = []
	for id in movers:
		keep.append(movers[id].node)
	for id in nodes:
		var n: Node3D = nodes[id]
		for ch in n.get_children():
			if ch is Label3D or ch is Light3D or String(ch.name) in ["TrampBed", "Air", "Halo", "Lamp"]:
				keep.append(ch)
	# el mapa entero cabe en la distancia de dibujado: con el mismo alcance, el escenario y las piezas
	# del mismo material se juntan en una sola llamada
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.visibility_range_end >= 450.0:
			mi.visibility_range_end = 4000.0
	return MeshMerge.merge_tree(self, keep)
