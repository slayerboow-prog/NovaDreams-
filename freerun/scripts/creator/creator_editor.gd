class_name CreatorEditor
extends Node3D
## FREERUN CREATOR · el editor (lógica, cámara y gestos). La interfaz es CreatorUI.
##
## Gestos (móvil primero, con equivalentes de ratón):
##   · tocar una pieza = seleccionarla (con MULTI, añadir/quitar de la selección; un grupo se
##     selecciona entero)
##   · arrastrar SOBRE la pieza seleccionada = aplicar la herramienta activa:
##       MOVER   la desliza por el plano a su altura (ajuste a la cuadrícula)
##       ALTURA  arriba/abajo con el dedo (ajuste a la cuadrícula)
##       GIRAR   gira alrededor de la vertical (pasos de 15°)
##       ESCALAR crece/encoge (todos los ejes o el eje elegido)
##   · arrastrar fuera de la selección = orbitar la cámara · dos dedos = desplazar, pellizcar
##     para acercar/alejar y girar la vista
##   · ratón: botón izquierdo como el dedo, derecho orbita, central desplaza, rueda acerca
## Todo cambio va a la pila de deshacer (antes/después de cada pieza tocada).

signal changed                       # el mapa cambió (la UI refresca la ficha)
signal selection_changed
signal link_tapped(err: String, id: int)

const UNDO_MAX := 120
const AUTOSAVE_EVERY := 15.0
const GRID_STEPS := [0.0, 0.25, 0.5, 1.0, 2.0]

var map: Dictionary
var world: CreatorWorld
var cam: Camera3D
var target := Vector3(0, 0, 0)       # punto que mira la cámara (coordenadas del mapa)
var yaw := 0.6
var pitch := -0.36
var dist := 21.0
var sel: Array = []                  # ids seleccionados
var multi := false
var view := "free"                   # free · top (aérea) · player (a la altura de los ojos)
var link_from := -1                  # pieza emisora mientras se eligen sus conexiones
var _free_cam := {}
var _eye_y := 0.0
const EYE := 1.65
var tool := "move"                   # select · move · height · rotate · scale
var view_rect := Rect2()             # zona libre entre paneles: ahí se centra lo que mira la cámara
var _voff := Vector2.ZERO
var _live := {}                      # instantánea mientras se mantiene pulsado un − / +
var scale_axis := "all"              # all · x · y · z
var grid_i := 3                      # índice en GRID_STEPS (1 m)
var undo_stack: Array = []
var redo_stack: Array = []
var clipboard: Array = []
var dirty := false
var _autosave_t := 0.0
var _overlay: MeshInstance3D
var _imesh: ImmediateMesh
var _overlay_mat: StandardMaterial3D
var _labels: Array = []              # Label3D de las cotas
# gestos
var _touches := {}                   # índice -> posición
var _drag_mode := ""                 # "" · obj · orbit · pan · pinch
var _drag_start := Vector2.ZERO
var _drag_t0 := 0
var _drag_moved := false
var _drag_before := {}
var _drag_snap := {}                 # id -> dict de la pieza al empezar
var _drag_plane_y := 0.0
var _drag_hit0 := Vector3.ZERO
var _drag_acc := 0.0
var _pinch_d := 0.0
var _pinch_a := 0.0
var _mouse_btn := 0
# gizmo de transformación (flechas X/Y/Z, asas de escala y anillo de giro)
var _giz: Node3D
var _giz_axis := ""                  # eje bajo el dedo mientras se arrastra
var _giz_dir2 := Vector2.ZERO        # dirección del eje en pantalla
var _giz_ppm := 1.0                  # píxeles por metro a lo largo del eje
var show_gizmo := true

func setup(m: Dictionary, w: CreatorWorld) -> void:
	map = m
	world = w
	cam = Camera3D.new()
	cam.name = "EditorCam"
	cam.fov = 52.0
	cam.near = 0.1
	cam.far = 4000.0
	add_child(cam)
	_imesh = ImmediateMesh.new()
	_overlay = MeshInstance3D.new()
	_overlay.mesh = _imesh
	_overlay_mat = StandardMaterial3D.new()
	_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay_mat.vertex_color_use_as_albedo = true
	_overlay_mat.no_depth_test = true
	_overlay_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay_mat.render_priority = 10
	_overlay.material_override = _overlay_mat
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_overlay)
	_build_gizmo()
	frame_map()
	world.set_grid_step(grid_step())
	_update_cam()
	cam.make_current()

## Vista de apertura: la salida en primer plano y el circuito detrás, con el horizonte a la vista
func frame_map() -> void:
	var st := world.funcs("start")
	if st.is_empty():
		target = Vector3(0, 1.5, 0)
		return
	var p := CreatorMap.obj_pos(st[0])
	var c := Vector3.ZERO
	for o in map.objs:
		c += CreatorMap.obj_pos(o)
	c /= maxf(map.objs.size(), 1)
	var d := Vector3(c.x - p.x, 0, c.z - p.z)
	if d.length() > 3.0:
		yaw = atan2(-d.x, -d.z) + 0.45
		target = p.lerp(c, 0.6) + Vector3.UP * 1.4
		dist = clampf(d.length() * 1.15, 23.0, 34.0)
	else:
		target = p + Vector3.UP * 1.5
	pitch = -0.3

func grid_step() -> float:
	return GRID_STEPS[grid_i]

func cycle_grid() -> void:
	grid_i = (grid_i + 1) % GRID_STEPS.size()
	world.set_grid_step(grid_step())

func _process(dt: float) -> void:
	_update_cam()
	_draw_overlay()
	_update_gizmo()
	if dirty:
		_autosave_t += dt
		if _autosave_t >= AUTOSAVE_EVERY:
			save()

func save() -> bool:
	_autosave_t = 0.0
	var ok := CreatorStore.save(map)
	if ok:
		dirty = false
	return ok

# ================================================================== cámara

func _update_cam() -> void:
	if cam == null:
		return
	var half := float(map.env.size) * 0.5 + 20.0
	target.x = clampf(target.x, -half, half)
	target.z = clampf(target.z, -half, half)
	target.y = clampf(target.y, -2.0, 60.0)
	if view == "player":
		_update_eye()
		return
	if view == "top":
		pitch = -1.48
	pitch = clampf(pitch, -1.48, -0.08)
	dist = clampf(dist, 3.0, 220.0)
	var off := Vector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch)) * dist
	var wt := world.global_transform * target
	cam.global_position = wt + off
	if cam.global_position.y < world.global_position.y + 0.4:
		cam.global_position.y = world.global_position.y + 0.4
	cam.look_at(wt, Vector3.UP)
	# desplaza el encuadre (no el giro) para que el objetivo caiga en el centro de la zona libre
	var full := cam.get_viewport().get_visible_rect().size
	var want := Vector2.ZERO
	if view_rect.size.x > 1.0:
		want = (view_rect.get_center() - full * 0.5) / full.y
	_voff = _voff.lerp(want, 0.2) if _voff.distance_to(want) > 0.001 else want
	var hm := 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5))
	cam.h_offset = -_voff.x * hm
	cam.v_offset = _voff.y * hm

## Vista del jugador: los ojos del atleta sobre lo que tenga debajo; la palanca lo hace andar
func _update_eye() -> void:
	pitch = clampf(pitch, -1.3, 1.1)
	var from := world.global_transform * Vector3(target.x, _eye_y + 1.3, target.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 90.0, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	var y := 0.0 if hit.is_empty() else (world.global_transform.affine_inverse() * (hit.position as Vector3)).y
	_eye_y = lerpf(_eye_y, y, 0.25) if absf(_eye_y - y) > 0.01 else y
	target.y = maxf(y, 0.0)
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.global_position = world.global_transform * Vector3(target.x, _eye_y + EYE, target.z)
	cam.basis = Basis.from_euler(Vector3(pitch, yaw, 0))

func set_view(v: String) -> void:
	if v == view:
		return
	if view == "free":
		_free_cam = {"yaw": yaw, "pitch": pitch, "dist": dist, "y": target.y}
	else:
		yaw = _free_cam.yaw if view == "top" else yaw
		pitch = _free_cam.pitch
		dist = _free_cam.dist
		target.y = _free_cam.y
	view = v
	cam.fov = 66.0 if v == "player" else 52.0
	match v:
		"top":
			dist = maxf(dist, 38.0)
			yaw = 0.0
		"player":
			# de pie junto a la selección, o donde miraba la cámara
			if not sel.is_empty():
				var a := _sel_aabb()
				target = a.get_center()
				_eye_y = a.end.y
			else:
				_eye_y = target.y + 1.0
			pitch = -0.08
	_update_cam()

func cycle_view() -> void:
	set_view({"free": "top", "top": "player", "player": "free"}[view])

func orbit(rel: Vector2) -> void:
	if view == "player":
		yaw += rel.x * 0.004          # mirar alrededor: la escena sigue al dedo
		pitch += rel.y * 0.004
		return
	yaw -= rel.x * 0.006
	pitch -= rel.y * 0.005

func pan(rel: Vector2) -> void:
	var k := dist * 0.0018 if view != "player" else 0.009
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	target += (-right * rel.x + fwd * rel.y) * k

func zoom(f: float) -> void:
	if view == "player":
		target += Vector3(-sin(yaw), 0, -cos(yaw)) * (1.0 - f) * 6.0
		return
	dist *= f

func focus_selection() -> void:
	if sel.is_empty():
		return
	var a := _sel_aabb()
	target = a.get_center()
	if view == "player":
		return
	dist = clampf(a.size.length() * 1.6 + 5.0, 6.0, 120.0)

# ================================================================== rayos y selección

func _ray(sp: Vector2) -> Array:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	var inv := world.global_transform.affine_inverse()
	return [inv * o, (inv.basis * d).normalized()]

## Pieza bajo el punto de pantalla (por su caja, con giro): id o -1
func pick(sp: Vector2) -> int:
	var r := _ray(sp)
	var best := -1
	var best_t := INF
	for o in map.objs:
		var xf := CreatorMap.obj_xf(o)
		var inv := xf.affine_inverse()
		var lo: Vector3 = inv * r[0]
		var ld: Vector3 = inv.basis * r[1]
		var la := CreatorCatalog.local_aabb(String(o.t), CreatorMap.obj_size(o), o.get("c", {}))
		var hit = la.intersects_ray(lo, ld)
		if hit != null:
			var tt: float = (xf * (hit as Vector3) - r[0]).length()
			if tt < best_t:
				best_t = tt
				best = int(o.i)
	return best

## Punto del mapa bajo la pantalla: encima de una pieza (colisión) o en el suelo (y = 0)
func surface_point(sp: Vector2, exclude: Array = []) -> Vector3:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	var q := PhysicsRayQueryParameters3D.create(o, o + d * 600.0, 1)
	q.exclude = exclude
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	var inv := world.global_transform.affine_inverse()
	if not hit.is_empty():
		var p: Vector3 = inv * (hit.position as Vector3)
		if (hit.normal as Vector3).y > 0.6:
			return p
	var r := _ray(sp)
	var rd: Vector3 = r[1]
	if absf(rd.y) > 0.0001:
		var t := -(r[0] as Vector3).y / rd.y
		if t > 0.0:
			return (r[0] as Vector3) + rd * t
	return target

func obj(id: int) -> Dictionary:
	for o in map.objs:
		if int(o.i) == id:
			return o
	return {}

func select(id: int, additive := false) -> void:
	var ids := [id]
	var o := obj(id)
	if not o.is_empty() and int(o.get("g", 0)) != 0:
		ids = []
		for x in map.objs:
			if int(x.get("g", 0)) == int(o.g):
				ids.append(int(x.i))
	if id < 0:
		if not additive:
			sel.clear()
	elif additive:
		if id in sel:
			for k in ids:
				sel.erase(k)
		else:
			for k in ids:
				if not k in sel:
					sel.append(k)
	else:
		sel = ids
	selection_changed.emit()

func selected_objs() -> Array:
	var out: Array = []
	for o in map.objs:
		if int(o.i) in sel:
			out.append(o)
	return out

func _sel_aabb() -> AABB:
	var a := AABB()
	var first := true
	for o in selected_objs():
		var b := CreatorMap.obj_world_aabb(o)
		a = b if first else a.merge(b)
		first = false
	return a

func _bodies_of(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var n: Node3D = world.nodes.get(id)
		if n == null:
			continue
		for b in n.find_children("*", "CollisionObject3D", true, false):
			out.append((b as CollisionObject3D).get_rid())
	return out

# ================================================================== deshacer

func _snapshot(ids: Array) -> Dictionary:
	var out := {}
	for id in ids:
		var o := obj(id)
		out[id] = o.duplicate(true) if not o.is_empty() else null
	return out

## Registra un cambio: before/after = {id: dict o null}
func commit(before: Dictionary, after: Dictionary) -> void:
	var same := true
	for k in after:
		if JSON.stringify(before.get(k)) != JSON.stringify(after[k]):
			same = false
			break
	if same and before.size() == after.size():
		return
	undo_stack.append({"b": before, "a": after})
	if undo_stack.size() > UNDO_MAX:
		undo_stack.pop_front()
	redo_stack.clear()
	dirty = true
	map["verified"] = false
	changed.emit()

func _apply_state(state: Dictionary) -> void:
	for id in state:
		var cur := obj(int(id))
		var want = state[id]
		if want == null:
			if not cur.is_empty():
				map.objs.erase(cur)
				world.remove_obj(int(id))
				sel.erase(int(id))
		else:
			var w: Dictionary = (want as Dictionary).duplicate(true)
			if cur.is_empty():
				map.objs.append(w)
			else:
				map.objs[map.objs.find(cur)] = w
			world.add_obj(w)

func undo() -> void:
	if undo_stack.is_empty():
		return
	var e: Dictionary = undo_stack.pop_back()
	_apply_state(e.b)
	redo_stack.append(e)
	dirty = true
	map["verified"] = false
	changed.emit()
	selection_changed.emit()

func redo() -> void:
	if redo_stack.is_empty():
		return
	var e: Dictionary = redo_stack.pop_back()
	_apply_state(e.a)
	undo_stack.append(e)
	dirty = true
	map["verified"] = false
	changed.emit()
	selection_changed.emit()

# ================================================================== operaciones

func can_add() -> String:
	if map.objs.size() >= CreatorMap.MAX_OBJECTS:
		return "Máximo de %d piezas" % CreatorMap.MAX_OBJECTS
	return ""

## Añade una pieza delante de la cámara (encima de lo que haya debajo del centro de la pantalla)
func add_piece(t: String, sp := Vector2(-1, -1)) -> int:
	if can_add() != "":
		return -1
	var d := CreatorCatalog.info(t)
	var fn := String(d.get("fn", ""))
	if fn in ["start", "finish"] and not world.funcs(fn).is_empty():
		# solo una salida / una meta: se selecciona la que hay
		select(int(world.funcs(fn)[0].i))
		focus_selection()
		return -2
	if sp.x < 0:
		sp = view_rect.get_center() if view_rect.size.x > 1.0 else cam.get_viewport().get_visible_rect().size * 0.5
	var p := surface_point(sp)
	p = _snap_pos(p)
	var o := CreatorMap.make_obj(map, t, p)
	o.r = [0.0, snappedf(rad_to_deg(yaw) + 180.0, 90.0), 0.0] if fn in ["start", "finish", "cp"] or t in ["stairs", "ramp"] else [0.0, 0.0, 0.0]
	if fn == "cp":
		o.c["n"] = world.funcs("cp").size() + 1
	map.objs.append(o)
	world.add_obj(o)
	commit({int(o.i): null}, {int(o.i): o.duplicate(true)})
	sel = [int(o.i)]
	tool = "move"
	selection_changed.emit()
	return int(o.i)

func _snap_pos(p: Vector3) -> Vector3:
	var g := grid_step()
	if g > 0.0:
		p.x = snappedf(p.x, g)
		p.z = snappedf(p.z, g)
	return Vector3(snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001))

func delete_sel() -> void:
	if sel.is_empty():
		return
	var refs: Array = []
	for o in map.objs:
		if not int(o.i) in sel and CreatorMap.outs(o).any(func(x): return x in sel):
			refs.append(int(o.i))
	var before := _snapshot(sel + refs)
	var after := {}
	for id in refs:
		var src := obj(id)
		src.c = (src.c as Dictionary).duplicate(true)
		src.c.out = CreatorMap.outs(src).filter(func(x): return not x in sel)
		after[id] = src.duplicate(true)
	for id in sel.duplicate():
		after[id] = null
		map.objs.erase(obj(id))
		world.remove_obj(id)
	sel.clear()
	commit(before, after)
	selection_changed.emit()

func copy_sel() -> void:
	clipboard = []
	for o in selected_objs():
		clipboard.append(o.duplicate(true))

func paste(offset := Vector3.INF) -> void:
	if clipboard.is_empty():
		return
	if map.objs.size() + clipboard.size() > CreatorMap.MAX_OBJECTS:
		return
	if offset == Vector3.INF:
		var right := Vector3(cos(yaw), 0, -sin(yaw))
		var g := maxf(grid_step(), 1.0)
		offset = right * g * 2.0
	var after := {}
	var before := {}
	var group_map := {}
	var id_map := {}
	sel.clear()
	for src in clipboard:
		var t := String(src.t)
		var fn := String(CreatorCatalog.info(t).get("fn", ""))
		if fn in ["start", "finish"] and not world.funcs(fn).is_empty():
			continue
		var o: Dictionary = (src as Dictionary).duplicate(true)
		o.i = int(map.next)
		id_map[int(src.i)] = int(o.i)
		map.next = int(map.next) + 1
		o.p = CreatorMap.vec_arr(CreatorMap.obj_pos(src) + offset)
		if int(o.get("g", 0)) != 0:
			if not group_map.has(int(o.g)):
				group_map[int(o.g)] = _new_group_id()
			o.g = group_map[int(o.g)]
		if fn == "cp":
			o.c["n"] = world.funcs("cp").size() + 1
		map.objs.append(o)
		world.add_obj(o)
		before[int(o.i)] = null
		sel.append(int(o.i))
	# las conexiones entre las piezas copiadas van a las copias; las demás siguen a la original
	for id in sel:
		var o := obj(id)
		if (o.c as Dictionary).has("out"):
			o.c.out = CreatorMap.outs(o).map(func(x): return id_map.get(x, x)).filter(func(x): return not obj(x).is_empty())
		after[id] = o.duplicate(true)
	commit(before, after)
	selection_changed.emit()

# ------------------------------------------------------------------ conexiones entre piezas

func begin_link(id: int) -> void:
	link_from = id
	selection_changed.emit()

func end_link() -> void:
	var id := link_from
	link_from = -1
	if not obj(id).is_empty():
		sel = [id]
	selection_changed.emit()

## Une o separa el emisor `src` y la pieza `dst`. Devuelve "" o por qué no se puede.
func toggle_link(src: int, dst: int) -> String:
	var a := obj(src)
	var b := obj(dst)
	if a.is_empty() or b.is_empty() or src == dst:
		return "Toca otra pieza"
	if not CreatorCatalog.can_receive(String(b.t)):
		return "%s no obedece a señales" % String(CreatorCatalog.info(String(b.t)).name)
	var out := CreatorMap.outs(a)
	if not dst in out and out.size() >= CreatorParts.MAX_OUT:
		return "Máximo de %d conexiones" % CreatorParts.MAX_OUT
	var before := _snapshot([src])
	if dst in out:
		out.erase(dst)
	else:
		out.append(dst)
	a.c = (a.c as Dictionary).duplicate(true)
	a.c.out = out
	world.logic.dirty = true
	commit(before, _snapshot([src]))
	return ""

## Piezas que envían señal a `id`
func inputs_of(id: int) -> Array:
	var r: Array = []
	for o in map.objs:
		if id in CreatorMap.outs(o):
			r.append(int(o.i))
	return r

## Dónde empieza PROBAR DESDE AQUÍ: encima de la pieza elegida (o en el suelo de un arco), mirando
## hacia donde mira la pieza si tiene sentido, o hacia donde mira la cámara
func test_spot() -> Array:
	if sel.is_empty():
		return []
	var o := obj(sel[0])
	var d := CreatorCatalog.info(String(o.t))
	var a := CreatorMap.obj_world_aabb(o)
	var walk := String(d.get("fn", "")) in ["cp", "finish", "trigger", "spawn", "start"] or String(o.t) in ["gem", "sensor", "door_auto", "arch_gate", "door", "tunnel", "fan", "crusher"]
	var p := CreatorMap.obj_pos(o)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	if String(d.get("fn", "")) in ["cp", "spawn", "start"] or String(o.t) in ["booster", "launcher", "conveyor"]:
		fwd = CreatorMap.obj_basis(o) * Vector3.FORWARD
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	if String(o.t) in ["booster", "launcher", "conveyor", "door_auto", "crusher", "spikes", "flame", "fan", "finish", "sensor", "gem", "crumble"]:
		# justo antes de la pieza, para probarla entrando en ella
		p -= fwd * (maxf(a.size.x, a.size.z) * 0.5 + 1.2)
		walk = true
	if not walk:
		p = Vector3(a.get_center().x, a.end.y, a.get_center().z)
	# baja hasta el suelo que haya
	var from := world.global_transform * (p + Vector3.UP * 0.6)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1))
	var at := from - Vector3.UP * 0.55
	if not hit.is_empty():
		at = (hit.position as Vector3) + Vector3.UP * 0.05
	return [at, fwd]

func duplicate_sel() -> void:
	copy_sel()
	paste()

func _new_group_id() -> int:
	var mx := 0
	for o in map.objs:
		mx = maxi(mx, int(o.get("g", 0)))
	return mx + 1

func group_sel() -> void:
	if sel.size() < 2:
		return
	var before := _snapshot(sel)
	var gid := _new_group_id()
	for o in selected_objs():
		o.g = gid
	commit(before, _snapshot(sel))

func ungroup_sel() -> void:
	var before := _snapshot(sel)
	for o in selected_objs():
		o.g = 0
	commit(before, _snapshot(sel))

func sel_grouped() -> bool:
	for o in selected_objs():
		if int(o.get("g", 0)) != 0:
			return true
	return false

## Baja la selección hasta apoyarla en lo que tenga debajo (o el suelo)
func drop_sel() -> void:
	if sel.is_empty():
		return
	var before := _snapshot(sel)
	var a := _sel_aabb()
	var excl := _bodies_of(sel)
	var best := 0.0
	var space := world.get_world_3d().direct_space_state
	for dx: float in [-0.4, 0.0, 0.4]:
		for dz: float in [-0.4, 0.0, 0.4]:
			var c := a.get_center() + Vector3(a.size.x * dx, 0, a.size.z * dz)
			var from := world.global_transform * Vector3(c.x, a.position.y + 0.05, c.z)
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 120.0, 1)
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				best = maxf(best, (world.global_transform.affine_inverse() * (hit.position as Vector3)).y)
	var dy := best - a.position.y
	for o in selected_objs():
		var p := CreatorMap.obj_pos(o)
		p.y += dy
		o.p = CreatorMap.vec_arr(p)
		world.place_obj(o)
	commit(before, _snapshot(sel))

## Cambia un valor exacto de la selección (paneles de precisión): campo px/py/pz, sx/sy/sz, ry/rx/rz
func nudge(field: String, delta: float) -> void:
	if sel.is_empty():
		return
	var before := _snapshot(sel)
	var rebuild := field.begins_with("s")
	for o in selected_objs():
		var ax := "xyz".find(field.right(1))
		match field.left(1):
			"p":
				var p := CreatorMap.obj_pos(o)
				p[ax] += delta
				o.p = CreatorMap.vec_arr(_clamp_area(p))
			"s":
				var s := CreatorMap.obj_size(o)
				s[ax] += delta
				o.s = CreatorMap.vec_arr(CreatorMap.clamp_size(String(o.t), s))
			"r":
				var r := CreatorMap.obj_rot(o)
				r[ax] = wrapf(r[ax] + delta, -180.0, 180.0)
				if ax != 1:
					r[ax] = clampf(r[ax], -90.0, 90.0)
				o.r = CreatorMap.vec_arr(r)
		if rebuild:
			world.add_obj(o)
		else:
			world.place_obj(o)
	if _live.is_empty():
		commit(before, _snapshot(sel))

## Mientras se mantiene un − / + los pasos no se registran uno a uno: un solo paso de deshacer
func begin_live() -> void:
	if _live.is_empty():
		_live = _snapshot(sel)

func end_live() -> void:
	if _live.is_empty():
		return
	var b := _live
	_live = {}
	commit(b, _snapshot(b.keys()))

## Valor exacto escrito a mano (de la primera pieza; el resto se mueve lo mismo)
func set_value(field: String, v: float) -> void:
	if sel.is_empty():
		return
	nudge(field, v - value_of(field))

func value_of(field: String) -> float:
	var o: Dictionary = selected_objs()[0]
	var ax := "xyz".find(field.right(1))
	match field.left(1):
		"p": return CreatorMap.obj_pos(o)[ax]
		"r": return CreatorMap.obj_rot(o)[ax]
	return CreatorMap.obj_size(o)[ax]

func _clamp_area(p: Vector3) -> Vector3:
	var h := CreatorMap.HALF_AREA
	return Vector3(clampf(p.x, -h, h), clampf(p.y, CreatorMap.MIN_Y, CreatorMap.MAX_Y), clampf(p.z, -h, h))

func set_material(m: String) -> void:
	var before := _snapshot(sel)
	for o in selected_objs():
		if m in CreatorCatalog.info(String(o.t)).mats:
			o.m = m
			world.add_obj(o)
	commit(before, _snapshot(sel))

func set_cfg(key: String, value) -> void:
	var before := _snapshot(sel)
	for o in selected_objs():
		var c: Dictionary = o.get("c", {})
		c[key] = value
		o.c = c
		world.add_obj(o)
	if _live.is_empty():
		commit(before, _snapshot(sel))

func set_env(key: String, value) -> void:
	map.env[key] = value
	world.build_stage()
	world.set_grid_step(grid_step())
	dirty = true
	map["verified"] = false
	changed.emit()

# ================================================================== gestos

## Entrada del visor (la UI pasa aquí lo que no cae en sus botones). Devuelve true si la usó.
func handle_input(e: InputEvent) -> bool:
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION:
		return true                        # ratón emulado desde un toque: ya se trató el toque
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
			if _touches.size() == 1:
				_begin_one(e.position)
			elif _touches.size() == 2:
				_end_obj_drag()
				_drag_mode = "pinch"
				var ps: Array = _touches.values()
				_pinch_d = (ps[0] as Vector2).distance_to(ps[1])
				_pinch_a = ((ps[1] as Vector2) - ps[0]).angle()
		else:
			_touches.erase(e.index)
			if _touches.is_empty():
				_end_one(e.position)
			elif _drag_mode == "pinch":
				_drag_mode = "done"
		return true
	if e is InputEventScreenDrag:
		_touches[e.index] = e.position
		if _drag_mode == "pinch" and _touches.size() >= 2:
			var ps: Array = _touches.values()
			var d := (ps[0] as Vector2).distance_to(ps[1])
			var a: float = ((ps[1] as Vector2) - ps[0]).angle()
			if _pinch_d > 1.0 and d > 1.0:
				zoom(_pinch_d / d)
			yaw -= wrapf(a - _pinch_a, -PI, PI)
			_pinch_d = d
			_pinch_a = a
			pan(e.relative * 0.5)
		elif _touches.size() == 1:
			_move_one(e.position, e.relative)
		return true
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom(0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom(1.1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_mouse_btn = 1
				_begin_one(e.position)
			else:
				_mouse_btn = 0
				_end_one(e.position)
		elif e.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_mouse_btn = e.button_index if e.pressed else 0
		return true
	if e is InputEventMouseMotion:
		if _mouse_btn == 1:
			_move_one(e.position, e.relative)
		elif _mouse_btn == MOUSE_BUTTON_RIGHT:
			orbit(e.relative)
		elif _mouse_btn == MOUSE_BUTTON_MIDDLE:
			pan(e.relative)
		return true
	return false

func _begin_one(p: Vector2) -> void:
	_drag_start = p
	_drag_t0 = Time.get_ticks_msec()
	_drag_moved = false
	var ax := _giz_pick(p)
	if ax != "" and link_from < 0:
		_giz_axis = ax
		_drag_before = _snapshot(sel)
		_drag_snap = _snapshot(sel)
		_drag_acc = 0.0
		if ax == "ring":
			_drag_mode = "obj"             # el anillo gira igual que arrastrar la pieza con GIRAR
		else:
			_drag_mode = "axis"
			var o := _giz.global_position
			var d := _giz_axis_dir(ax)
			var s0 := cam.unproject_position(o)
			var s1 := cam.unproject_position(o + d)
			_giz_ppm = maxf((s1 - s0).length(), 0.5)
			_giz_dir2 = (s1 - s0).normalized()
		return
	var id := pick(p)
	if link_from < 0 and id >= 0 and id in sel and tool != "select":
		_drag_mode = "obj"
		_drag_before = _snapshot(sel)
		_drag_snap = _snapshot(sel)
		_drag_acc = 0.0
		var a := _sel_aabb()
		_drag_plane_y = a.position.y
		_drag_hit0 = _plane_hit(p, _drag_plane_y)
	else:
		_drag_mode = "orbit"

func _plane_hit(sp: Vector2, y: float) -> Vector3:
	var r := _ray(sp)
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	if absf(d.y) < 0.02:
		d.y = -0.02 if d.y <= 0.0 else 0.02
	var t := (y - o.y) / d.y
	if t < 0.0:
		t = 200.0
	return o + d * minf(t, 400.0)

func _move_one(p: Vector2, rel: Vector2) -> void:
	if not _drag_moved and p.distance_to(_drag_start) > 10.0:
		_drag_moved = true
	if not _drag_moved:
		return
	match _drag_mode:
		"orbit":
			orbit(rel)
		"obj":
			_drag_obj(p, rel)
		"axis":
			_drag_axis(rel)

func _drag_obj(p: Vector2, rel: Vector2) -> void:
	var g := grid_step()
	match tool:
		"move":
			var hit := _plane_hit(p, _drag_plane_y)
			var delta := hit - _drag_hit0
			delta.y = 0.0
			if g > 0.0:
				delta.x = snappedf(delta.x, g)
				delta.z = snappedf(delta.z, g)
			for id in _drag_snap:
				var o := obj(id)
				if o.is_empty():
					continue
				o.p = CreatorMap.vec_arr(_clamp_area(CreatorMap.obj_pos(_drag_snap[id]) + delta))
				world.place_obj(o)
		"height":
			_drag_acc += -rel.y * dist * 0.0022
			var dy := snappedf(_drag_acc, g if g > 0.0 else 0.05)
			for id in _drag_snap:
				var o := obj(id)
				if o.is_empty():
					continue
				var pp := CreatorMap.obj_pos(_drag_snap[id])
				pp.y += dy
				o.p = CreatorMap.vec_arr(_clamp_area(pp))
				world.place_obj(o)
		"rotate":
			_drag_acc += rel.x * 0.6
			var deg := snappedf(_drag_acc, 15.0)
			var c := Vector3.ZERO
			for id in _drag_snap:
				c += CreatorMap.obj_pos(_drag_snap[id])
			c /= maxf(_drag_snap.size(), 1)
			var b := Basis(Vector3.UP, deg_to_rad(-deg))
			for id in _drag_snap:
				var o := obj(id)
				if o.is_empty():
					continue
				var src: Dictionary = _drag_snap[id]
				var pp := c + b * (CreatorMap.obj_pos(src) - c)
				o.p = CreatorMap.vec_arr(_snap_rot_pos(pp, CreatorMap.obj_pos(src)))
				var r := CreatorMap.obj_rot(src)
				r.y = wrapf(r.y - deg, -180.0, 180.0)
				o.r = CreatorMap.vec_arr(r)
				world.place_obj(o)
		"scale":
			_drag_acc += (rel.x - rel.y) * 0.004
			var f := maxf(1.0 + _drag_acc, 0.05)
			for id in _drag_snap:
				var o := obj(id)
				if o.is_empty():
					continue
				var s0 := CreatorMap.obj_size(_drag_snap[id])
				var s := s0
				match scale_axis:
					"x": s.x *= f
					"y": s.y *= f
					"z": s.z *= f
					_: s *= f
				var step := g * 0.5 if g > 0.0 else 0.05
				s = Vector3(maxf(snappedf(s.x, step), 0.05), maxf(snappedf(s.y, step), 0.05), maxf(snappedf(s.z, step), 0.05))
				s = CreatorMap.clamp_size(String(o.t), s)
				if CreatorMap.obj_size(o) != s:
					o.s = CreatorMap.vec_arr(s)
					world.add_obj(o)

func _snap_rot_pos(p: Vector3, orig: Vector3) -> Vector3:
	if _drag_snap.size() == 1:
		return orig
	return Vector3(snappedf(p.x, 0.001), p.y, snappedf(p.z, 0.001))

func _end_obj_drag() -> void:
	if _drag_mode in ["obj", "axis"] and _drag_moved:
		commit(_drag_before, _snapshot(sel))
	_drag_mode = ""
	_giz_axis = ""

func _end_one(p: Vector2) -> void:
	if not _drag_moved and _drag_mode != "done" and _drag_mode != "pinch":
		# toque: seleccionar
		var id := pick(p)
		if link_from >= 0:
			if id >= 0:
				link_tapped.emit(toggle_link(link_from, id), id)
		else:
			select(id, multi)
	elif _drag_mode in ["obj", "axis"]:
		_end_obj_drag()
	_drag_mode = ""
	_giz_axis = ""

# ================================================================== guías visuales

func _draw_overlay() -> void:
	_imesh.clear_surfaces()
	for l in _labels:
		l.visible = false
	var links := _links_shown()
	if sel.is_empty() and links.is_empty():
		return
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var li := 0
	var px := 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / maxf(cam.get_viewport().get_visible_rect().size.y, 1.0)
	var u := clampf(cam.get_viewport().get_visible_rect().size.y / 720.0, 0.7, 2.5)
	var many := sel.size() > 40
	for o in selected_objs():
		var xf := world.global_transform * CreatorMap.obj_xf(o)
		var la := CreatorCatalog.local_aabb(String(o.t), CreatorMap.obj_size(o), o.get("c", {})).grow(0.03)
		var c: Array = []
		for i in 8:
			c.append(xf * (la.position + la.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
		# cristal azul tenue sobre la pieza + contorno con resplandor
		for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			for i: int in [0, 1, 2, 0, 2, 3]:
				_imesh.surface_set_color(Color(0.1, 0.65, 1.0, 0.05))
				_imesh.surface_add_vertex(c[q[i]])
		for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
			if not many:
				_line3(c[e[0]], c[e[1]], 13.0 * u * px, Color(0.1, 0.7, 1.0, 0.16))
				_line3(c[e[0]], c[e[1]], 7.0 * u * px, Color(0.15, 0.8, 1.0, 0.3))
			_line3(c[e[0]], c[e[1]], 2.6 * u * px, Color(0.6, 0.95, 1.0, 1.0))
		# altura sobre el suelo: línea de plomada
		var base := xf.origin
		var ground := Vector3(base.x, world.global_position.y, base.z)
		if base.y - ground.y > 0.05:
			_line3(base, ground, 2.6 * u * px, Color(0.25, 0.9, 0.4, 0.95))
		if li < 3 and _drag_moved and _drag_mode in ["obj", "axis"]:
			var lb := _label(li)
			var p := CreatorMap.obj_pos(o)
			var s := CreatorMap.obj_size(o)
			match tool:
				"scale": lb.text = "%.2f × %.2f × %.2f m" % [s.x, s.y, s.z]
				"rotate": lb.text = "%d°" % int(round(CreatorMap.obj_rot(o).y))
				_: lb.text = "X %.2f   Y %.2f   Z %.2f" % [p.x, p.y, p.z]
			lb.global_position = xf * (la.position + la.size * Vector3(0.5, 1.0, 0.5)) + Vector3.UP * 0.6
			lb.visible = true
			li += 1
	for l in links:
		_draw_link(l, u * px)
	_imesh.surface_end()

## Conexiones a la vista: las de la selección, o todas mientras se conecta
func _links_shown() -> Array:
	var out: Array = []
	for o in map.objs:
		var id := int(o.i)
		for x in CreatorMap.outs(o):
			var hot: bool = id == link_from if link_from >= 0 else (id in sel or x in sel)
			if hot or link_from >= 0:
				var b := obj(x)
				if not b.is_empty():
					out.append([_link_pt(o), _link_pt(b), hot])
	return out

func _link_pt(o: Dictionary) -> Vector3:
	var s := CreatorMap.obj_size(o)
	return world.global_transform * (CreatorMap.obj_xf(o) * Vector3(0, s.y * 0.6 + 0.15, 0))

## Cable en arco con flecha en el destino y un pulso que corre de emisor a receptor
func _draw_link(l: Array, w: float) -> void:
	var a: Vector3 = l[0]
	var b: Vector3 = l[1]
	var col := Color(1.0, 0.82, 0.1) if l[2] else Color(0.65, 0.55, 1.0, 0.6)
	var lift := clampf(a.distance_to(b) * 0.18, 0.4, 3.0)
	var at := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.UP * lift * 4.0 * t * (1.0 - t)
	var prev: Vector3 = a
	for i in range(1, 17):
		var p: Vector3 = at.call(i / 16.0)
		_line3(prev, p, 8.0 * w, Color(0, 0, 0, 0.35))
		_line3(prev, p, 3.6 * w, col)
		prev = p
	var t0 := fposmod(Time.get_ticks_msec() * 0.0006, 1.0)
	_line3(at.call(t0 * 0.94), at.call(t0 * 0.94 + 0.06), 9.0 * w, Color.WHITE)
	var d: Vector3 = ((at.call(1.0) as Vector3) - (at.call(0.94) as Vector3)).normalized()
	var side := d.cross(cam.global_position - b).normalized()
	var sz := 16.0 * w * b.distance_to(cam.global_position)
	for sg: float in [-1.0, 1.0]:
		_line3(b, b - d * sz + side * sz * 0.6 * sg, 4.5 * w, col)

## Línea con grosor en pantalla (w = metros por metro de distancia)
func _line3(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var cp := cam.global_transform * Vector3(cam.h_offset, cam.v_offset, 0)
	var side_a := (b - a).cross(a - cp).normalized() * w * 0.5 * a.distance_to(cp)
	var side_b := (b - a).cross(b - cp).normalized() * w * 0.5 * b.distance_to(cp)
	for v: Vector3 in [a - side_a, a + side_a, b + side_b, a - side_a, b + side_b, b - side_b]:
		_imesh.surface_set_color(col)
		_imesh.surface_add_vertex(v)

func _label(i: int) -> Label3D:
	while _labels.size() <= i:
		var l := Label3D.new()
		l.font = KitUI.fi(800)
		l.font_size = 30
		l.pixel_size = 0.0009
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.modulate = Color(1, 1, 1)
		l.outline_size = 10
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.render_priority = 11
		add_child(l)
		_labels.append(l)
	return _labels[i]

# ================================================================== gizmo

func _giz_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA      # se pinta después de todo lo opaco
	m.render_priority = 20
	return m

func _build_gizmo() -> void:
	_giz = Node3D.new()
	_giz.name = "Gizmo"
	add_child(_giz)
	var cols := {"x": CK.AX_X, "y": CK.AX_Y, "z": CK.AX_Z}
	for ax in ["x", "y", "z"]:
		var n := Node3D.new()
		n.name = ax
		var mat := _giz_mat(cols[ax])
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = 1.0
		cm.radial_segments = 8
		cm.rings = 1
		shaft.mesh = cm
		shaft.position = Vector3(0, 0.5, 0)
		var tip := MeshInstance3D.new()
		tip.name = "tip"
		var cn := CylinderMesh.new()
		cn.top_radius = 0.0
		cn.bottom_radius = 0.17
		cn.height = 0.42
		cn.radial_segments = 14
		cn.rings = 1
		tip.mesh = cn
		tip.position = Vector3(0, 1.12, 0)
		var box := MeshInstance3D.new()
		box.name = "box"
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.27
		box.mesh = bm
		box.position = Vector3(0, 1.08, 0)
		for mi in [shaft, tip, box]:
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
		match ax:
			"x": n.rotation = Vector3(0, 0, -PI * 0.5)
			"z": n.rotation = Vector3(PI * 0.5, 0, 0)
		_giz.add_child(n)
	var ring := MeshInstance3D.new()
	ring.name = "ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _giz_mat(CK.YEL)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_giz.add_child(ring)
	var hub := MeshInstance3D.new()
	hub.name = "hub"
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	hub.mesh = sm
	hub.material_override = _giz_mat(Color(1, 1, 1, 0.9))
	_giz.add_child(hub)
	_giz.visible = false

## Qué asas muestra cada herramienta
func _giz_parts() -> Array:
	match tool:
		"move": return ["x", "y", "z"]
		"height": return ["y"]
		"scale": return ["x", "y", "z"]
		"rotate": return ["ring"]
	return []

func _update_gizmo() -> void:
	if _giz == null:
		return
	if sel.is_empty() or not show_gizmo or cam == null or link_from >= 0:
		_giz.visible = false
		return
	var a := _sel_aabb()
	var c := world.global_transform * a.get_center()
	if tool == "rotate":
		c = world.global_transform * Vector3(a.get_center().x, a.position.y + 0.05, a.get_center().z)
	var sc := clampf(cam.global_position.distance_to(c) * 0.13, 0.4, 30.0)
	var b := Basis()
	if tool == "scale" and sel.size() == 1:
		b = CreatorMap.obj_basis(obj(sel[0])).orthonormalized()
	if tool == "rotate":
		sc = maxf(maxf(a.size.x, a.size.z) * 0.62, sc * 0.9)
	_giz.global_transform = Transform3D(b.scaled(Vector3.ONE * sc), c)
	_giz.visible = true
	var parts := _giz_parts()
	for ch in _giz.get_children():
		var nm := String(ch.name)
		if nm == "hub":
			ch.visible = tool in ["move", "scale"]
			continue
		ch.visible = nm in parts
		if nm in ["x", "y", "z"]:
			(ch.get_node("tip") as Node3D).visible = tool != "scale"
			(ch.get_node("box") as Node3D).visible = tool == "scale"
			var hot := nm == _giz_axis
			ch.scale = Vector3.ONE * (1.15 if hot else 1.0)

## Dirección (1 m) del eje en el mundo
func _giz_axis_dir(ax: String) -> Vector3:
	var b := _giz.global_transform.basis.orthonormalized()
	match ax:
		"x": return b.x
		"y": return b.y
	return b.z

## Asa bajo el punto de pantalla: "x" · "y" · "z" · "ring" o ""
func _giz_pick(p: Vector2) -> String:
	if _giz == null or not _giz.visible:
		return ""
	var o := _giz.global_position
	if cam.is_position_behind(o):
		return ""
	var reach := 26.0 * clampf(cam.get_viewport().get_visible_rect().size.y / 600.0, 0.8, 2.4)
	var best := ""
	var best_d := reach
	var len := _giz.global_transform.basis.get_scale().x
	for ax in _giz_parts():
		if ax == "ring":
			var prev := Vector2.INF
			for i in 33:
				var t := TAU * i / 32.0
				var wp := o + (_giz.global_transform.basis.orthonormalized() * Vector3(cos(t), 0, sin(t))) * len * 0.965
				var sp := cam.unproject_position(wp)
				if prev != Vector2.INF:
					var d := Geometry2D.get_closest_point_to_segment(p, prev, sp).distance_to(p)
					if d < best_d:
						best_d = d
						best = "ring"
				prev = sp
			continue
		var d3 := _giz_axis_dir(ax)
		var s0 := cam.unproject_position(o + d3 * len * 0.3)
		var s1 := cam.unproject_position(o + d3 * len * 1.3)
		var dd := Geometry2D.get_closest_point_to_segment(p, s0, s1).distance_to(p)
		if dd < best_d:
			best_d = dd
			best = ax
	return best

func _drag_axis(rel: Vector2) -> void:
	_drag_acc += rel.dot(_giz_dir2) / _giz_ppm
	var g := grid_step()
	var stp := g if g > 0.0 else 0.05
	var dir := _giz_axis_dir(_giz_axis)
	var inv := world.global_transform.basis.inverse()
	var dloc := (inv * dir).normalized()
	for id in _drag_snap:
		var o := obj(id)
		if o.is_empty():
			continue
		var src: Dictionary = _drag_snap[id]
		if tool == "scale":
			var s0 := CreatorMap.obj_size(src)
			var s := s0
			var half := g * 0.5 if g > 0.0 else 0.05
			# las asas X/Z crecen por los dos lados (la base queda centrada); la Y solo hacia arriba
			match _giz_axis:
				"x": s.x = s0.x + snappedf(_drag_acc * 2.0, half)
				"y": s.y = s0.y + snappedf(_drag_acc, half)
				"z": s.z = s0.z + snappedf(_drag_acc * 2.0, half)
			s = CreatorMap.clamp_size(String(o.t), s)
			if CreatorMap.obj_size(o) != s:
				o.s = CreatorMap.vec_arr(s)
				world.add_obj(o)
		else:
			var amount := snappedf(_drag_acc, stp if _giz_axis != "y" else (stp * 0.5 if g > 0.0 else 0.05))
			var pp := CreatorMap.obj_pos(src) + dloc * amount
			o.p = CreatorMap.vec_arr(_clamp_area(pp))
			world.place_obj(o)

# ================================================================== portada

## Renderiza una portada del mapa (sin guías del editor) desde la vista actual, encuadrando todo.
func capture_cover(size := Vector2i(384, 216)) -> Image:
	if DisplayServer.get_name() == "headless" or map.objs.is_empty():
		return null
	var a := AABB()
	var first := true
	for o in map.objs:
		if String(CreatorCatalog.info(String(o.t)).get("cat", "")) == "deco" and String(o.t) == "building":
			continue                       # los edificios del fondo no deciden el encuadre
		var b := CreatorMap.obj_world_aabb(o)
		a = b if first else a.merge(b)
		first = false
	var vp := SubViewport.new()
	vp.size = size
	vp.world_3d = world.get_world_3d()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Camera3D.new()
	c.fov = 48.0
	c.far = 4000.0
	vp.add_child(c)
	add_child(vp)
	var ctr := world.global_transform * a.get_center()
	var r := maxf(a.size.length() * 0.5, 6.0)
	var pit := 0.52
	var dir := Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit))
	c.global_position = ctr + dir * r * 1.55
	c.look_at(ctr, Vector3.UP)
	c.current = true
	var was := [_overlay.visible, _giz.visible, world.grid.visible if world.grid else false]
	_overlay.visible = false
	_giz.visible = false
	show_gizmo = false
	for l in _labels:
		l.visible = false
	if world.grid:
		world.grid.visible = false
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	_overlay.visible = was[0]
	show_gizmo = true
	if world.grid:
		world.grid.visible = was[2]
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	return img
