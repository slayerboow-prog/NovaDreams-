class_name MapScreen
extends Control
## Mapa del mundo: vista aérea REAL del mundo (se fotografía una vez desde arriba con una cámara
## ortográfica), los distritos con su icono y
## rótulo, los saltos al agua, tu posición y hacia dónde miras, la escala y la brújula.
## Se mueve arrastrando, se acerca con el pellizco, la rueda o los botones; tocando un distrito se
## abre su ficha y desde ella se viaja.

const AREA := Rect2(-590.0, -330.0, 820.0, 640.0)    # x, z del mundo que abarca la foto (toda la isla)
const TEX_H := 2048
const PURPLE := Color("9b4dff")
const PURPLE_L := Color("c79bff")
const PURPLE_D := Color("5a1fb8")
const INK := Color(0.035, 0.025, 0.09, 0.9)
const CYAN := Color("38e1ff")
const ZOOM_MIN := 1.0
const ZOOM_MAX := 6.0

## Distritos: clave de aparición, nombre, subtítulo, icono, color, descripción
const DISTRICTS := [
	["freerun", "URBAN CITY", "Ciudad Principal", "city", Color(0.85, 0.9, 1.0), "Plazas, escaleras, bancos y azoteas del centro"],
	["origins", "ORIGINS", "El Origen", "mountain", Color(0.95, 0.85, 0.66), "Hormigón y precisión: muros, pilares y anfiteatro"],
	["neon", "NEON DISTRICT", "Distrito Futurista", "gate", Color(1.0, 0.45, 0.88), "Azoteas de noche entre rótulos de neón y pasarelas"],
	["skyline", "SKYLINE", "Rascacielos", "skyline", Color(1.0, 0.78, 0.45), "Rascacielos, helipuerto y la cima de la torre (48 m)"],
	["academy", "FREERUNNING ACADEMY", "Centro de Entrenamiento", "runner", Color(0.75, 0.6, 1.0), "Camas elásticas, foso de espuma, barras y circuito"],
	["beach", "MEDITERRANEAN COAST", "Costa y Playa", "palm", Color(0.45, 0.88, 1.0), "Playa, paseo marítimo y saltos al mar"],
	["punta", "LA PUNTA", "Acantilado", "cliff", Color(0.45, 0.88, 1.0), "Acantilado con salientes de salto de 3 a 30 m"],
	["meeting", "PUNTO DE ENCUENTRO", "Refugio", "home", Color(1.0, 0.85, 0.55), "Plaza con fuente para quedar con otros jugadores"],
]

signal closed

var game: Node
var tex: Texture2D
var zoom := 1.0
var center := Vector2(-180.0, -30.0)           # punto del mundo (x, z) en el centro de la pantalla
var badges: Array = []                          # [{key, pos: Vector2, name, sub, icon, col, desc, rect: Rect2}]
var jumps: Array = []                           # [[pos: Vector2, altura]]
var courses: Array = []                         # [[salida: Vector2, código, tipo, dirección: Vector2]]
var spots: Array = []                           # [[pos: Vector2, tipo]] barandillas, barras, cajas, paredes
var show_spots := true                          # capa de spots de parkour (se quita desde la leyenda)
const SPOTS_ZOOM := 2.0                         # los spots salen al acercar (con el mapa entero serían ruido)
## Modos del mapa: EXPLORAR (todo), ENTRENAR (spots por tipo, desde el mapa entero) y COMPETIR
## (recorridos con su trazado completo). Cada capa además se enciende y apaga desde la leyenda.
const MODES := [["explore", "EXPLORAR"], ["train", "ENTRENAR"], ["compete", "COMPETIR"]]
var mode := "explore"
var filters := {"course": true, "jump": true, "rail": true, "bar": true, "box": true, "wall": true}
## Distrito del mapa -> distrito del mundo (DistrictBuilder.DISTRICTS: el mismo que avisa al entrar)
const BADGE_DISTRICT := {"freerun": "urban", "origins": "origins", "neon": "neon", "skyline": "skyline", "academy": "academy", "beach": "coast"}
var areas := {}                                 # clave del distrito -> PackedVector2Array (x, z) de su zona real
const SPOT_COL := {"rail": Color(0.4, 0.95, 0.55), "bar": Color(1.0, 0.62, 0.2), "box": Color(0.95, 0.82, 0.35), "wall": Color(1.0, 0.42, 0.85)}
const SPOT_NAMES := {"rail": "Barandilla", "bar": "Barra", "box": "Cajas · andamio", "wall": "Pared de wall run"}
var selected := ""                              # clave del distrito con la ficha abierta
## Puntos tocables (estilo GTA): recorridos, saltos al agua, spots, Corona, faro y el destino marcado.
## {kind, pos: Vector3, name, sub, desc, col, dir: Vector3, spot}
var pois: Array = []
var sel_poi := {}                               # punto con la ficha abierta
var rendering := false
var _touches := {}
var _moved := 0.0
var _pinch0 := 0.0
var _zoom0 := 1.0
var _t := 0.0
var _open_t := 0.0                              # para la animación de entrada
var _btns: Array = []                           # [Rect2, id]
var _bg: ColorRect
var _img: TextureRect

func setup(g: Node) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	z_index = 10              # por encima del HUD aunque sus hijos (mar y foto) vayan por debajo de él
	# fondo (mar) y foto del mapa por debajo de lo que dibuja este nodo (rótulos, leyenda…)
	_bg = ColorRect.new()
	_bg.color = Color("08223f")
	_bg.z_index = -2
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_img = TextureRect.new()
	_img.z_index = -1
	_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_SCALE
	_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map_land.gdshader")
	_img.material = mat
	add_child(_img)

func is_open() -> bool:
	return visible

func open() -> void:
	visible = true
	selected = ""
	sel_poi = {}
	_open_t = 0.0
	_build_badges()
	zoom = 1.6
	var p: Vector3 = game.player.global_position
	center = Vector2(p.x, p.z)
	_clamp_center()
	if tex == null and not rendering:
		render_aerial()
	queue_redraw()

func close() -> void:
	visible = false
	selected = ""
	if Settings.is_mobile() and not rendering:
		tex = null                        # móvil: suelta la foto aérea (~20-30 MB); se rehace al abrir
	closed.emit()

func _build_badges() -> void:
	badges.clear()
	var sp: Dictionary = game.level_info.get("spawns", {})
	for d in DISTRICTS:
		if not sp.has(d[0]):
			continue
		var w: Vector3 = sp[d[0]][0]
		badges.append({"key": d[0], "pos": Vector2(w.x, w.z), "name": d[1], "sub": d[2], "icon": d[3], "col": d[4],
			"desc": d[5], "rect": Rect2()})
	courses.clear()
	for c in game.level_info.get("courses", []):
		if int(c.get("leg", 0)) > 0:
			continue                      # circuito por tramos: una sola salida en el mapa
		var st: Vector3 = c.start
		courses.append([Vector2(st.x, st.z), String(c.id).to_upper(), String(c.kind), Vector2(c.dir.x, c.dir.z)])
	spots.clear()
	for e in game.level_info.get("spots", []):
		var q: Vector3 = e[1]
		spots.append([Vector2(q.x, q.z), String(e[0])])
	jumps.clear()
	var lp: Dictionary = game.level_info.get("launch_points", {})
	for k in lp:
		var q: Vector3 = lp[k].pos
		jumps.append([Vector2(q.x, q.z), float(lp[k].h)])
	_build_pois()
	areas.clear()
	for b in badges:
		var poly := district_area(String(b.key))
		if poly.size() >= 3:
			areas[b.key] = poly

const COURSE_NAMES := {"urbano": "Recorrido urbano", "vertical": "Recorrido vertical", "mortales": "Recorrido de mortales",
	"acro": "Recorrido acrobático", "mixto": "Recorrido mixto"}

func _build_pois() -> void:
	pois.clear()
	sel_poi = {}
	var all_c: Array = game.level_info.get("courses", [])
	for c in all_c:
		if int(c.get("leg", 0)) > 0:
			continue
		var d: Vector3 = c.dir
		var route := PackedVector2Array([Vector2(c.start.x, c.start.z)])
		var total := 0.0
		var title := "%s · %s" % [String(c.id).to_upper(), String(c.name)]
		var legs := [c]
		if c.has("circuit"):
			# Circuito por tramos: la ruta sigue todos los tramos, de la salida a la meta final
			legs = all_c.filter(func(k): return k.get("circuit", "") == c.circuit)
			legs.sort_custom(func(a, b): return int(a.leg) < int(b.leg))
			title = String(c.get("circuit_name", c.name))
		for lg in legs:
			if lg != c:
				route.append(Vector2(lg.start.x, lg.start.z))
			for g in lg.get("gates", []):
				route.append(Vector2(g.x, g.z))
			if lg.has("finish"):
				route.append(Vector2(lg.finish.x, lg.finish.z))
			total += float(lg.get("length", 0.0))
		pois.append({"kind": "course", "route": route, "diff": int(c.get("diff", 1)), "len": total,
			"pos": c.start, "name": title,
			"sub": COURSE_NAMES.get(String(c.kind), "Recorrido"), "col": COURSE_COL.get(String(c.kind), PURPLE_L),
			"desc": "Salida del recorrido. Dificultad %d de 5: corre hacia la flecha y el cronómetro arranca solo." % int(c.get("diff", 1)), "dir": d})
	var lp: Dictionary = game.level_info.get("launch_points", {})
	for k in lp:
		var q: Vector3 = lp[k].pos
		var o = lp[k].get("out")
		var od := Vector3(o.x, 0, o.y) if o is Vector2 else Vector3.FORWARD
		pois.append({"kind": "jump", "pos": q, "name": String(k).to_upper(), "sub": "Salto al agua", "col": CYAN,
			"desc": "Plataforma a %d m sobre el mar, con agua honda al pie: mortales y zambullidas." % roundi(float(lp[k].h)), "dir": od})
	for e in game.level_info.get("spots", []):
		var t := String(e[0])
		var spot_desc := {"rail": "Barandilla para equilibrios, precisiones y pasavallas.", "bar": "Barra para balanceos y salidas en vuelo.",
			"box": "Cajas y andamio para subir, saltar y encadenar vaults.", "wall": "Pared lisa para correr por ella (wall run)."}
		pois.append({"kind": "spot", "spot": t, "pos": e[1], "name": SPOT_NAMES.get(t, "Spot").to_upper(), "sub": "Spot de parkour",
			"col": SPOT_COL.get(t, Color.WHITE), "desc": spot_desc.get(t, ""), "dir": Vector3.FORWARD})
	var cw = game.level_info.get("crown")
	if cw is Vector3:
		pois.append({"kind": "crown", "pos": cw, "name": "ROTONDA DE LA CORONA", "sub": "Centro de la isla", "col": PURPLE_L,
			"desc": "La gran rotonda central: de aquí salen las avenidas a todos los distritos.", "dir": Vector3.FORWARD})
	var lh = game.level_info.get("lighthouse")
	if lh is Vector3:
		pois.append({"kind": "lighthouse", "pos": lh, "name": "EL FARO", "sub": "Cabo", "col": Color(1, 0.85, 0.55),
			"desc": "Faro al borde del cabo, con salto de 18 m al mar.", "dir": Vector3.FORWARD})

func spots_on() -> bool:
	return show_spots and mode != "compete" and zoom >= (1.0 if mode == "train" else SPOTS_ZOOM)

func spot_on(t: String) -> bool:
	return spots_on() and bool(filters.get(t, true))

func courses_on() -> bool:
	return mode != "train" and bool(filters.course)

func jumps_on() -> bool:
	return mode != "compete" and bool(filters.jump)

func set_mode(m: String) -> void:
	mode = m
	sel_poi = {}
	queue_redraw()

## Zona real de un distrito en el mundo (x, z): los rectángulos de DistrictBuilder (los mismos que
## deciden en qué distrito estás) llevados a su sitio en la isla; el Punto de Encuentro usa su región.
func district_area(key: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	var region := {"origins": "origins", "neon": "neon", "skyline": "skyline", "academy": "academy", "meeting": "meeting"}
	if region.has(key):
		# distritos colocados alrededor de la Corona: su bloque tal como está construido
		var mr := WorldLayout.placed_rect(region[key])
		if mr.size != Vector2.ZERO:
			out = PackedVector2Array([mr.position, Vector2(mr.end.x, mr.position.y), mr.end, Vector2(mr.position.x, mr.end.y)])
		return out
	var id: String = BADGE_DISTRICT.get(key, "")
	var rects := {}
	for d in DistrictBuilder.DISTRICTS:
		rects[d.id] = d.rect
	if not rects.has(id):
		return out
	var r: Array = rects[id]
	var pts: Array
	if id == "urban":
		# Urban City: su rectángulo menos la costa (la costa va antes en la búsqueda de distrito)
		var c: Array = rects["coast"]
		pts = [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], c[1]), Vector2(c[0], c[1]), Vector2(c[0], r[3]), Vector2(r[0], r[3])]
	else:
		pts = [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]
	# recortado a la isla que abarca el mapa (los rectángulos siguen mar adentro)
	var box := PackedVector2Array([AREA.position, Vector2(AREA.end.x, AREA.position.y), AREA.end, Vector2(AREA.position.x, AREA.end.y)])
	var cut := Geometry2D.intersect_polygons(PackedVector2Array(pts), box)
	return cut[0] if cut.size() > 0 else out

## Recorridos, spots y saltos dentro de la zona de un distrito (datos reales del nivel).
func area_counts(key: String) -> Dictionary:
	var n := {"course": 0, "spot": 0, "jump": 0}
	if not areas.has(key):
		return n
	var poly: PackedVector2Array = areas[key]
	for e in pois:
		if n.has(String(e.kind)):
			var q: Vector3 = e.pos
			if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), poly):
				n[e.kind] += 1
	return n

## Punto tocable visible en pantalla bajo el dedo (los spots solo con el zoom que los muestra).
func poi_at(p: Vector2) -> Dictionary:
	var best := {}
	var bd := 18.0 * _s()
	for e in pois:
		if e.kind == "spot" and not spot_on(String(e.spot)):
			continue
		if (e.kind == "course" and not courses_on()) or (e.kind == "jump" and not jumps_on()):
			continue
		var q: Vector3 = e.pos
		var d := w2s(Vector2(q.x, q.z)).distance_to(p)
		if d < bd:
			bd = d
			best = e
	return best

## Suelo en un punto del mundo (x, z); null si no hay (mar).
func ground_at(x: float, z: float) -> Variant:
	var space := game.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 150.0, z), Vector3(x, -4.0, z))
	q.collision_mask = 1
	var r := space.intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.6:
		return null
	return r.position

func waypoint_poi() -> Dictionary:
	var wp = game.get("waypoint")
	if wp == null or not wp.has_target():
		return {}
	return {"kind": "wp", "pos": wp.target, "name": "DESTINO", "sub": "Marcado en el mapa", "col": PURPLE_L,
		"desc": "Sigue la flecha y el haz de luz morado en el juego. Al llegar se quita solo.", "dir": Vector3.FORWARD}

## Marca el destino en un punto del mapa (pantalla).
func mark_waypoint(p: Vector2) -> void:
	var w := s2w(p)
	var g = ground_at(w.x, w.y)
	var t: Vector3 = g if g is Vector3 else Vector3(w.x, 0.0, w.y)
	game.waypoint.set_target(t)
	sel_poi = waypoint_poi()
	selected = ""
	queue_redraw()

func select_poi(e: Dictionary) -> void:
	sel_poi = e
	selected = ""
	queue_redraw()

## Viajar al punto de la ficha: a su suelo (los saltos al agua, al borde mirando al mar).
func travel_poi(e: Dictionary) -> void:
	if game.mode and game.mode.is_comp():
		if game.ui:
			game.ui.popup("En una partida competitiva no se puede viajar", Color(1, 0.6, 0.4))
		return
	var q: Vector3 = e.pos
	var dir: Vector3 = e.get("dir", Vector3.FORWARD)
	var pos: Variant = q
	if e.kind in ["spot", "crown", "lighthouse", "wp"] or q.y < 0.05:
		var g = ground_at(q.x, q.z)
		if g == null:
			for k in 12:                                 # en el mar o dentro de algo: el suelo libre más cerca
				var a := TAU * k / 12.0
				g = ground_at(q.x + cos(a) * 4.0, q.z + sin(a) * 4.0)
				if g != null:
					break
		if g == null:
			if game.ui:
				game.ui.popup("Ahí no se puede viajar (mar)", Color(1, 0.6, 0.4))
			return
		pos = g
	close()
	game.travel_to_point(pos, dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD)

func badge(key: String) -> Dictionary:
	for b in badges:
		if b.key == key:
			return b
	return {}

# ------------------------------------------------------------------ foto aérea

## Fotografía el mundo desde arriba (una sola vez) con una cámara ortográfica en un SubViewport que
## comparte el mundo 3D. Durante esa foto se quitan las distancias de dibujado, se esconden el
## jugador, los peatones y los rótulos 3D, y se amplía la distancia de sombras del sol.
func render_aerial() -> void:
	if DisplayServer.get_name() == "headless" or game == null:
		return
	rendering = true
	var vp := SubViewport.new()
	# Móvil: foto de 1536 px de alto y sin MSAA (a 2048 con MSAA 2× pedía de golpe ~100 MB de memoria
	# gráfica y Safari podía cerrar la pestaña y recargar el juego)
	var th := 1536 if Settings.is_mobile() else TEX_H
	vp.size = Vector2i(int(th * AREA.size.x / AREA.size.y), th)
	vp.world_3d = game.get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.mesh_lod_threshold = 0.0
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if Settings.is_mobile() else Viewport.MSAA_2X
	vp.positional_shadow_atlas_size = 0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = AREA.size.y
	cam.near = 1.0
	cam.far = 260.0
	cam.position = Vector3(AREA.get_center().x, 215.0, AREA.get_center().y)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	var we: Environment = game.get_viewport().world_3d.environment
	if we:
		var e := we.duplicate() as Environment
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
		e.ssao_enabled = false
		e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # el mar no refleja el sol del cielo
		e.glow_enabled = false
		cam.environment = e
	vp.add_child(cam)
	add_child(vp)
	cam.current = true
	var saved := []
	var hide := []
	for gi: GeometryInstance3D in game.find_children("*", "GeometryInstance3D", true, false):
		if gi is Label3D or gi is SpriteBase3D:
			hide.append(gi)
			continue
		if gi.visibility_range_end > 0.0:
			saved.append([gi, gi.visibility_range_end])
			gi.visibility_range_end = 0.0
	for n in [game.player, game.get("crowd")]:
		if n is Node3D:
			hide.append(n)
	for l: Light3D in game.find_children("*", "Light3D", true, false):
		if not l is DirectionalLight3D:
			hide.append(l)                    # farolas y focos: en la foto cenital son manchas blancas
	var hidden := []
	for n: Node3D in hide:
		if n.visible:
			hidden.append(n)
			n.visible = false
	var sun: DirectionalLight3D = game.get("sun")
	var sun_d := 0.0
	var sun_sh := false
	var sun_spec := 1.0
	if sun:
		sun_d = sun.directional_shadow_max_distance
		sun_sh = sun.shadow_enabled
		sun_spec = sun.light_specular
		sun.directional_shadow_max_distance = 600.0
		sun.shadow_enabled = true
		sun.light_specular = 0.0          # sin el reflejo blanco del sol sobre el mar en la foto cenital
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for s in saved:
		if is_instance_valid(s[0]):
			s[0].visibility_range_end = s[1]
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true
	if sun:
		sun.directional_shadow_max_distance = sun_d
		sun.shadow_enabled = sun_sh
		sun.light_specular = sun_spec
	vp.queue_free()
	rendering = false
	if img and not img.is_empty():
		img.adjust_bcs(1.04, 1.1, 1.15)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	queue_redraw()

# ------------------------------------------------------------------ coordenadas

func _s() -> float:
	return clampf(size.y / 720.0, 0.6, 2.5)

## Píxeles de pantalla por metro
func _ppm() -> float:
	return size.y / AREA.size.y * zoom

func w2s(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * _ppm()

func s2w(p: Vector2) -> Vector2:
	return center + (p - size * 0.5) / _ppm()

func _clamp_center() -> void:
	var half := size * 0.5 / maxf(_ppm(), 0.001)
	var lo := AREA.position + half * 0.4
	var hi := AREA.end - half * 0.4
	center.x = clampf(center.x, minf(lo.x, AREA.get_center().x), maxf(hi.x, AREA.get_center().x))
	center.y = clampf(center.y, minf(lo.y, AREA.get_center().y), maxf(hi.y, AREA.get_center().y))

func set_zoom(z: float, pivot: Vector2) -> void:
	var w := s2w(pivot)
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	center = w - (pivot - size * 0.5) / _ppm()
	_clamp_center()
	queue_redraw()

# ------------------------------------------------------------------ entrada

func _process(dt: float) -> void:
	if visible:
		_t += dt
		_open_t = minf(_open_t + dt, 1.0)
		queue_redraw()

## La entrada se lee en _input (no en _gui_input) para que ningún otro Control encima
## ni los controles táctiles del juego puedan quedarse con los toques mientras el mapa está abierto.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var ev := event.xformed_by(get_global_transform_with_canvas().affine_inverse())
	_handle(ev)
	get_viewport().set_input_as_handled()

func _handle(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(zoom * 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(zoom / 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
			_press(0, mb.position, mb.pressed)
	elif ev is InputEventMouseMotion and not DisplayServer.is_touchscreen_available():
		if (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(0, (ev as InputEventMouseMotion).position)
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		_press(st.index, st.position, st.pressed)
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		_drag(sd.index, sd.position)

func _press(id: int, p: Vector2, down: bool) -> void:
	if down:
		_touches[id] = p
		if _touches.size() == 1:
			_moved = 0.0
		elif _touches.size() == 2:
			var v: Array = _touches.values()
			_pinch0 = (v[0] as Vector2).distance_to(v[1])
			_zoom0 = zoom
			_moved = 999.0
	else:
		var was_single := _touches.size() == 1
		_touches.erase(id)
		if was_single and _moved < 14.0 * _s():
			tap(p)

func _drag(id: int, p: Vector2) -> void:
	if not _touches.has(id):
		return
	var prev: Vector2 = _touches[id]
	_touches[id] = p
	if _touches.size() >= 2:
		var v: Array = _touches.values()
		var d := (v[0] as Vector2).distance_to(v[1])
		if _pinch0 > 1.0:
			set_zoom(_zoom0 * d / _pinch0, ((v[0] as Vector2) + (v[1] as Vector2)) * 0.5)
		return
	_moved += prev.distance_to(p)
	center -= (p - prev) / _ppm()
	_clamp_center()
	queue_redraw()

## Toque: botones; si no, el distrito bajo el dedo (abre su ficha); si no, cierra la ficha.
func tap(p: Vector2) -> void:
	for i in range(_btns.size() - 1, -1, -1):        # lo último dibujado (encima) primero
		var b: Array = _btns[i]
		if (b[0] as Rect2).grow(6.0 if b[1] != "card" else 0.0).has_point(p):
			match String(b[1]):
				"close": close()
				"plus": set_zoom(zoom * 1.4, size * 0.5)
				"minus": set_zoom(zoom / 1.4, size * 0.5)
				"me":
					var pp: Vector3 = game.player.global_position
					center = Vector2(pp.x, pp.z)
					_clamp_center()
				"travel":
					if selected != "":
						travel(selected)
				"deselect":
					selected = ""
					sel_poi = {}
				"poi_travel":
					if not sel_poi.is_empty():
						travel_poi(sel_poi)
				"poi_wp":
					if not sel_poi.is_empty():
						var q: Vector3 = sel_poi.pos
						game.waypoint.set_target(q)
						sel_poi = waypoint_poi()
				"wp_clear":
					game.waypoint.clear()
					sel_poi = {}
				"spots":
					show_spots = not show_spots
				var other:
					var o := String(other)
					if o.begins_with("mode_"):
						set_mode(o.substr(5))
					elif o.begins_with("f_"):
						filters[o.substr(2)] = not filters[o.substr(2)]
						sel_poi = {}
			queue_redraw()
			return
	for b in badges:
		if (b.rect as Rect2).has_point(p) or w2s(b.pos).distance_to(p) < 22.0 * _s():
			select(String(b.key))
			return
	var wpp := waypoint_poi()
	if not wpp.is_empty():
		var wq: Vector3 = wpp.pos
		if w2s(Vector2(wq.x, wq.z)).distance_to(p) < 22.0 * _s():
			select_poi(wpp)
			return
	var e := poi_at(p)
	if not e.is_empty():
		select_poi(e)
		return
	if selected != "" or not sel_poi.is_empty():
		selected = ""                     # con una ficha abierta, tocar fuera la cierra
		sel_poi = {}
		return
	mark_waypoint(p)                      # tocar el mapa: marcar destino (estilo GTA)

func select(key: String) -> void:
	selected = key
	sel_poi = {}
	queue_redraw()

func travel(key: String) -> void:
	if game.mode and game.mode.is_comp():
		if game.ui:
			game.ui.popup("En una partida competitiva no se puede viajar", Color(1, 0.6, 0.4))
		return
	close()
	game.travel_to(key)

# ------------------------------------------------------------------ dibujo

func _ease() -> float:
	return 1.0 - pow(1.0 - clampf(_open_t / 0.35, 0.0, 1.0), 3.0)

func _draw() -> void:
	var s := _s()
	var a := _ease()
	_draw_sea_pattern()
	# la foto entra con un pequeño zoom suave
	var k := lerpf(0.94, 1.0, a)
	var r := Rect2(w2s(AREA.position), AREA.size * _ppm())
	r = Rect2(size * 0.5 + (r.position - size * 0.5) * k, r.size * k)
	_img.visible = tex != null
	_img.modulate.a = a
	if tex:
		_img.texture = tex
		_img.position = r.position
		_img.size = r.size
	else:
		_draw_fallback()
	_draw_vignette()
	_draw_areas()
	_draw_spots()
	_draw_jumps()
	_draw_routes()
	_draw_courses()
	_draw_landmarks()
	_draw_waypoint()
	_layout_badges()
	for b in badges:
		if b.key != selected:
			_draw_badge(b, false)
	var sb := badge(selected)
	if not sb.is_empty():
		_draw_badge(sb, true)
	_draw_player()
	_btns.clear()
	_draw_title()
	_draw_modes()
	_draw_legend()
	_draw_compass()
	_draw_scale()
	_draw_controls()
	if not sb.is_empty():
		_draw_card(sb)
	elif not sel_poi.is_empty():
		_draw_poi_card(sel_poi)
	if rendering:
		var cr := Rect2(size * 0.5 - Vector2(150, 34) * s, Vector2(300, 68) * s)
		draw_colored_polygon(ArenaStyle.chamfer(cr, 12 * s), INK)
		draw_arc(cr.position + Vector2(36, 34) * s, 14 * s, _t * 6.0, _t * 6.0 + 4.2, 24, PURPLE, 3.5 * s, true)
		ArenaStyle.text(self, cr.position + Vector2(64, 43) * s, "Fotografiando el mapa…", "head", int(24 * s), Color.WHITE)
	# fundido de entrada
	if a < 1.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.05, 1.0 - a))

func _draw_sea_pattern() -> void:
	var s := _s()
	var step := 46.0 * s
	var col := Color(1, 1, 1, 0.035)
	var y := fposmod(_t * 6.0, step) - step
	while y < size.y:
		var x := fposmod(y * 0.7, step) - step
		while x < size.x:
			draw_line(Vector2(x, y), Vector2(x + 14 * s, y), col, 1.5 * s)
			x += step
		y += step * 0.5

func _draw_vignette() -> void:
	var s := _s()
	var dark := Color(0.02, 0.02, 0.07, 0.8)
	var clear := Color(0.02, 0.02, 0.07, 0.0)
	ArenaStyle.vgrad(self, PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, 120 * s), Vector2(0, 120 * s)]), dark, clear)
	ArenaStyle.vgrad(self, PackedVector2Array([Vector2(0, size.y - 100 * s), Vector2(size.x, size.y - 100 * s), size, Vector2(0, size.y)]), clear, dark)
	ArenaStyle.hgrad(self, PackedVector2Array([Vector2(0, 0), Vector2(90 * s, 0), Vector2(90 * s, size.y), Vector2(0, size.y)]), Color(dark, 0.5), clear)
	ArenaStyle.hgrad(self, PackedVector2Array([Vector2(size.x - 90 * s, 0), Vector2(size.x, 0), size, Vector2(size.x - 90 * s, size.y)]), clear, Color(dark, 0.5))

## Sin foto (servidor sin pantalla o mientras carga): tierra a partir de los rectángulos del mundo.
func _draw_fallback() -> void:
	var lr: Array = game.level_info.get("land_rects", []) if game else []
	for q in lr:
		var a := w2s(Vector2(q[0], q[1]))
		var b := w2s(Vector2(q[2], q[3]))
		draw_rect(Rect2(a, b - a).abs(), Color(0.86, 0.82, 0.72))

## Saltos al agua: rombo cian con la altura (la altura solo se lee de cerca)
## Lugares emblemáticos de la isla: la rotonda de la corona y el faro.
## Zonas de los distritos: contorno tenue de todas (en EXPLORAR) y la del distrito abierto
## resaltada con relleno y un trazo discontinuo que avanza.
func _draw_areas() -> void:
	var s := _s()
	for k in areas:
		var sel: bool = k == selected
		if not sel:
			continue
		var b := badge(String(k))
		var col: Color = b.col if not b.is_empty() else PURPLE_L
		var poly := PackedVector2Array()
		for q in areas[k]:
			poly.append(w2s(q))
		var closed := poly.duplicate()
		closed.append(poly[0])
		if sel:
			draw_colored_polygon(poly, Color(col, 0.16))
			draw_polyline(closed, Color(col, 0.35), 7.0 * s, true)
			_dashed(closed, Color.WHITE, 2.4 * s, 14.0 * s, 9.0 * s, _t * 40.0 * s)
		else:
			draw_polyline(closed, Color(col, 0.28), 1.6 * s, true)

## Línea discontinua sobre una polilínea (desplazada `phase` píxeles: así parece que avanza).
func _dashed(pts: PackedVector2Array, col: Color, w: float, on: float, off: float, phase := 0.0) -> void:
	var per := on + off
	var acc := per - fmod(absf(phase), per)     # el trazo avanza hacia el final de la línea
	for i in pts.size() - 1:
		var a := pts[i]
		var d := pts[i + 1] - a
		var L := d.length()
		if L < 0.01:
			continue
		var u := d / L
		var x := -fmod(acc, per)
		while x < L:
			var x0 := maxf(x, 0.0)
			var x1 := minf(x + on, L)
			if x1 > x0:
				draw_line(a + u * x0, a + u * x1, col, w, true)
			x += per
		acc += L

## Trazado de los recorridos: en COMPETIR todos (tenues) y el elegido resaltado, con salida,
## puertas numeradas y meta.
func _draw_routes() -> void:
	if not courses_on():
		return
	var s := _s()
	for e in pois:
		if e.kind != "course" or not e.has("route"):
			continue
		var sel: bool = not sel_poi.is_empty() and sel_poi.get("kind") == "course" and sel_poi.name == e.name
		if not sel and mode != "compete":
			continue
		var col: Color = e.col
		var pts := PackedVector2Array()
		for q in e.route:
			pts.append(w2s(q))
		if pts.size() < 2:
			continue
		if sel:
			draw_polyline(pts, Color(0, 0, 0, 0.55), 9.0 * s, true)
			draw_polyline(pts, Color(col, 0.95), 5.0 * s, true)
			_dashed(pts, Color.WHITE, 2.0 * s, 10.0 * s, 10.0 * s, _t * 60.0 * s)
			for i in range(1, pts.size() - 1):
				draw_circle(pts[i], 8.0 * s, Color(0.05, 0.02, 0.12, 0.95))
				draw_arc(pts[i], 8.0 * s, 0, TAU, 20, col, 2.0 * s, true)
				var t := str(i)
				var fs := int(11 * s)
				var tw := ArenaStyle.text_w(t, "head", fs)
				ArenaStyle.text(self, pts[i] + Vector2(-tw * 0.5, fs * 0.38), t, "head", fs, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
			_finish_flag(pts[pts.size() - 1], s)
		else:
			draw_polyline(pts, Color(col, 0.55), 3.0 * s, true)
			draw_circle(pts[pts.size() - 1], 3.5 * s, Color(col, 0.8))

func _finish_flag(p: Vector2, s: float) -> void:
	draw_line(p, p + Vector2(0, -26) * s, Color.WHITE, 2.4 * s)
	var o := p + Vector2(1, -26) * s
	for i in 4:
		for j in 3:
			var c := Color.WHITE if (i + j) % 2 == 0 else Color(0.05, 0.02, 0.12)
			draw_rect(Rect2(o + Vector2(i * 4.5, j * 4.5) * s, Vector2(4.5, 4.5) * s), c)
	draw_circle(p, 4.0 * s, Color.WHITE)

## Pestañas de modo arriba en el centro.
func _draw_modes() -> void:
	var s := _s()
	var bw := 150.0 * s
	var gap := 8.0 * s
	var x := (size.x - (bw * 3 + gap * 2)) * 0.5
	for m in MODES:
		var r := Rect2(Vector2(x, 20 * s), Vector2(bw, 42 * s))
		var on: bool = mode == m[0]
		_btns.append([r, "mode_" + String(m[0])])
		var pts := ArenaStyle.skew(r, 12 * s)
		ArenaStyle.shadow(self, pts, 0.7, 4 * s)
		if on:
			ArenaStyle.vgrad(self, pts, Color(PURPLE, 0.98), Color(PURPLE_D, 0.98))
		else:
			draw_colored_polygon(pts, INK)
		ArenaStyle.outline(self, pts, PURPLE_L if on else Color(PURPLE, 0.7), 1.6 * s)
		ArenaStyle.text(self, r.position + Vector2(bw * 0.5, 29 * s), String(m[1]), "display", int(21 * s),
			Color.WHITE if on else Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, -1)
		x += bw + gap

func _draw_landmarks() -> void:
	var s := _s()
	var cw = game.level_info.get("crown") if game else null
	if cw is Vector3:
		var p := w2s(Vector2(cw.x, cw.z))
		ArenaStyle.halo(self, p, 22 * s, PURPLE, 0.5)
		crown_icon(self, p, 13 * s, PURPLE_L)
	var lh = game.level_info.get("lighthouse") if game else null
	if lh is Vector3:
		var q := w2s(Vector2(lh.x, lh.z))
		draw_circle(q, 9 * s, Color(0.95, 0.95, 0.95))
		draw_rect(Rect2(q + Vector2(-3, -6) * s, Vector2(6, 12) * s), Color(0.85, 0.15, 0.15))
		draw_arc(q, 9 * s, 0, TAU, 20, INK, 1.6 * s, true)

## Corona del juego (cinco puntas sobre un aro).
static func crown_icon(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(-1.0, 0.55) * r, c + Vector2(-1.0, -0.45) * r, c + Vector2(-0.5, 0.05) * r,
		c + Vector2(0.0, -0.75) * r, c + Vector2(0.5, 0.05) * r, c + Vector2(1.0, -0.45) * r, c + Vector2(1.0, 0.55) * r])
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color.WHITE, maxf(1.0, r * 0.12), true)

## Spots de parkour: un icono por tipo (barandilla, barra, cajas/andamio, pared de wall run).
## Solo al acercar el zoom; los que se taparían entre sí se dibujan una vez.
func _draw_spots() -> void:
	if not spots_on():
		return
	var s := _s()
	var drawn: Array = []
	# Agrupa los del mismo tipo que caen juntos en pantalla (una manzana con 20 barandillas = un
	# icono con su número); al acercar se separan solos
	var gap := 64.0 * s
	for e in spots:
		if not filters.get(e[1], true):
			continue
		var p := w2s(e[0])
		if p.x < -20 or p.y < -20 or p.x > size.x + 20 or p.y > size.y + 20:
			continue
		var near := false
		for q in drawn:
			if q[1] == e[1] and (q[0] as Vector2).distance_to(p) < gap:
				q[2] += 1
				near = true
				break
		if not near:
			drawn.append([p, e[1], 1])
	var font := get_theme_default_font()
	for q in drawn:
		spot_icon(self, String(q[1]), q[0], s)
		if q[2] > 1:
			var tp: Vector2 = q[0] + Vector2(8, -8) * s
			draw_circle(tp, 7.0 * s, Color(0.08, 0.06, 0.14, 0.95))
			draw_arc(tp, 7.0 * s, 0, TAU, 20, SPOT_COL.get(String(q[1]), Color.WHITE), 1.4 * s, true)
			var t := str(q[2]) if q[2] < 100 else "99+"
			var fs := int(9 * s)
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, tp + Vector2(-tw * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

## Icono de un spot: círculo oscuro con el dibujo del elemento en su color.
static func spot_icon(ci: CanvasItem, kind: String, c: Vector2, s: float) -> void:
	var col: Color = SPOT_COL.get(kind, Color.WHITE)
	ci.draw_circle(c, 7.5 * s, Color(0.03, 0.02, 0.08, 0.9))
	ci.draw_arc(c, 7.5 * s, 0, TAU, 18, col, 1.4 * s, true)
	match kind:
		"rail":
			ci.draw_line(c + Vector2(-4.5, -1.5) * s, c + Vector2(4.5, -1.5) * s, col, 1.8 * s)
			for x in [-3.5, 0.0, 3.5]:
				ci.draw_line(c + Vector2(x, -1.5) * s, c + Vector2(x, 4.0) * s, col, 1.2 * s)
		"bar":
			ci.draw_line(c + Vector2(-4.5, -3.0) * s, c + Vector2(4.5, -3.0) * s, col, 1.8 * s)
			ci.draw_line(c + Vector2(-4.0, -3.0) * s, c + Vector2(-4.0, 4.5) * s, col, 1.4 * s)
			ci.draw_line(c + Vector2(4.0, -3.0) * s, c + Vector2(4.0, 4.5) * s, col, 1.4 * s)
		"box":
			ci.draw_rect(Rect2(c + Vector2(-4.0, -1.0) * s, Vector2(8.0, 5.0) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-1.5, -4.5) * s, Vector2(3.0, 3.5) * s), col)
		"wall":
			ci.draw_rect(Rect2(c + Vector2(-1.8, -4.8) * s, Vector2(3.6, 9.6) * s), col)
		_:
			ci.draw_circle(c, 2.5 * s, col)

func _draw_jumps() -> void:
	if not jumps_on():
		return
	var s := _s()
	var show_h := zoom >= 2.2
	for j in jumps:
		var p := w2s(j[0])
		if p.x < -20 or p.y < -20 or p.x > size.x + 20 or p.y > size.y + 20:
			continue
		var d := 6.5 * s
		var pts := PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0)])
		draw_colored_polygon(pts, Color(CYAN, 0.95))
		ArenaStyle.outline(self, pts, Color(0, 0.05, 0.12, 0.9), 1.6 * s)
		if show_h:
			var txt := "%d m" % roundi(j[1])
			var tw := ArenaStyle.text_w(txt, "head", int(14 * s))
			var tr := Rect2(p + Vector2(9 * s, -9 * s), Vector2(tw + 10 * s, 18 * s))
			draw_rect(tr, Color(0, 0.05, 0.12, 0.8))
			ArenaStyle.text(self, tr.position + Vector2(5 * s, 14 * s), txt, "head", int(14 * s), CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, false)

## Salidas de los recorridos: banderín del color de su tipo con el código (U1, M2...) y una flecha
## hacia donde se corre. Con zoom se lee el código.
const COURSE_COL := {"urbano": Color(0.98, 0.72, 0.2), "vertical": Color(0.35, 0.85, 0.5), "mortales": Color(0.95, 0.35, 0.45),
	"acro": Color(0.4, 0.75, 1.0), "mixto": Color(0.85, 0.55, 1.0)}
func _draw_courses() -> void:
	if not courses_on():
		return
	var s := _s()
	for c in courses:
		var p := w2s(c[0])
		if p.x < -30 or p.y < -30 or p.x > size.x + 30 or p.y > size.y + 30:
			continue
		var col: Color = COURSE_COL.get(c[2], PURPLE_L)
		var d: Vector2 = (c[3] as Vector2).normalized()
		draw_line(p, p + d * 16 * s, Color(col, 0.9), 3.0 * s)
		draw_colored_polygon(PackedVector2Array([p + d * 22 * s, p + d * 13 * s + d.orthogonal() * 5 * s, p + d * 13 * s - d.orthogonal() * 5 * s]), col)
		draw_circle(p, 6.5 * s, Color(0.05, 0.02, 0.12, 0.95))
		draw_circle(p, 4.5 * s, col)
		if zoom >= 1.6:
			var txt: String = c[1]
			var tw := ArenaStyle.text_w(txt, "head", int(13 * s))
			var tr := Rect2(p + Vector2(-tw * 0.5 - 4 * s, -24 * s), Vector2(tw + 8 * s, 16 * s))
			draw_rect(tr, Color(0.05, 0.02, 0.12, 0.85))
			ArenaStyle.text(self, tr.position + Vector2(4 * s, 13 * s), txt, "head", int(13 * s), col, HORIZONTAL_ALIGNMENT_LEFT, -1, false)

## Coloca los rótulos sin que se pisen ni tapen la interfaz: encima del punto, y si choca, debajo,
## a un lado o más lejos (de arriba abajo en pantalla).
func _layout_badges() -> void:
	var s := _s()
	var f_name := ArenaStyle.font("display")
	var order := badges.duplicate()
	order.sort_custom(func(a, b): return w2s(a.pos).y < w2s(b.pos).y)
	var placed: Array[Rect2] = [Rect2(size.x - 270 * s, 0, 270 * s, 250 * s), Rect2(size.x - 300 * s, size.y - 330 * s, 300 * s, 330 * s),
		Rect2(0, size.y - 110 * s, size.x, 110 * s), Rect2(0, 0, 320 * s, 125 * s)]
	for b in order:
		var p := w2s(b.pos)
		var cp := _compact(b)
		var tw := f_name.get_string_size(String(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, int((16 if cp else 20) * s)).x
		if not cp:
			tw = maxf(tw, ArenaStyle.text_w(String(b.sub), "cond", int(14 * s)))
		var sz := Vector2((40.0 if cp else 52.0) * s + tw + (16 if cp else 26) * s, (36 if cp else 54) * s)
		var cands := [Vector2(-sz.x * 0.5, -72 * s), Vector2(-sz.x * 0.5, 18 * s), Vector2(18 * s, -sz.y * 0.5),
			Vector2(-sz.x - 18 * s, -sz.y * 0.5), Vector2(-sz.x * 0.5, -130 * s), Vector2(-sz.x * 0.5, 76 * s)]
		var best := Rect2(p + cands[0], sz)
		for o: Vector2 in cands:
			var r := Rect2(p + o, sz)
			var ok := true
			for q in placed:
				if q.grow(4 * s).intersects(r):
					ok = false
					break
			if ok:
				best = r
				break
		placed.append(best)
		b.rect = best

## Con el mapa alejado los rótulos van en pequeño (icono y nombre); al acercar, con subtítulo.
func _compact(b: Dictionary) -> bool:
	return zoom < 2.4 and b.key != selected

func _draw_badge(b: Dictionary, sel: bool) -> void:
	var s := _s()
	var p := w2s(b.pos)
	var col: Color = b.col
	var r: Rect2 = b.rect
	var lift := sin(_t * 2.0 + p.x * 0.01) * 1.5 * s
	r.position.y += lift
	var edge := PURPLE_L if sel else PURPLE
	# punto real en el mapa: anillo que late
	var ring := fposmod(_t * 0.8 + p.y * 0.003, 1.0)
	draw_circle(p, 5.5 * s, Color(edge, 1.0))
	draw_circle(p, 2.5 * s, Color.WHITE)
	draw_arc(p, (8.0 + ring * 14.0) * s, 0, TAU, 24, Color(edge, 0.7 * (1.0 - ring)), 2.0 * s, true)
	# pincho desde el borde del rótulo más cercano
	var e := Vector2(clampf(p.x, r.position.x + 16 * s, r.end.x - 16 * s), clampf(p.y, r.position.y + 14 * s, r.end.y - 14 * s))
	var side := (p - e).normalized().orthogonal() * 8 * s
	draw_colored_polygon(PackedVector2Array([e - side, e + side, p.move_toward(e, 7 * s)]), Color(INK, 0.95))
	var pts := ArenaStyle.chamfer(r, 13 * s)
	ArenaStyle.shadow(self, pts, 1.0, 7 * s)
	ArenaStyle.vgrad(self, pts, Color(0.12, 0.06, 0.24, 0.95), Color(0.03, 0.02, 0.08, 0.95))
	if sel:
		ArenaStyle.halo(self, r.get_center(), r.size.x * 0.6, PURPLE, 0.6)
	ArenaStyle.outline(self, pts, Color(edge, 0.95), (2.6 if sel else 1.8) * s)
	# acento de color del distrito (raya fina arriba)
	draw_line(r.position + Vector2(16 * s, 1.5 * s), r.position + Vector2(r.size.x * 0.55, 1.5 * s), col, 2.5 * s)
	# icono en un disco morado
	var cp := _compact(b)
	var ir := (13.0 if cp else 19.0) * s
	var ic := r.position + Vector2(ir + 10 * s, r.size.y * 0.5)
	draw_circle(ic, ir, Color(PURPLE_D, 0.95))
	draw_arc(ic, ir, 0, TAU, 28, Color(PURPLE_L, 0.8), 1.5 * s, true)
	district_icon(self, String(b.icon), ic, ir * 1.37, Color.WHITE)
	if cp:
		draw_string(ArenaStyle.font("display"), Vector2(r.position.x + 40 * s, r.position.y + r.size.y * 0.5 + 6 * s), String(b.name),
			HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * s), col)
		return
	var tx := r.position.x + 56 * s
	draw_string(ArenaStyle.font("display"), Vector2(tx, r.position.y + 25 * s), String(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * s), col)
	ArenaStyle.text(self, Vector2(tx, r.position.y + 44 * s), String(b.sub), "cond", int(14 * s), Color(1, 1, 1, 0.88), HORIZONTAL_ALIGNMENT_LEFT, -1, false)

## Ficha del distrito elegido: icono, nombre, descripción, distancia y botón VIAJAR.
func _draw_card(b: Dictionary) -> void:
	var s := _s()
	var w := 470.0 * s
	var h := 132.0 * s
	var r := Rect2(Vector2((size.x - w) * 0.5, size.y - h - 84 * s), Vector2(w, h))
	_btns.append([r, "card"])
	var pts := ArenaStyle.chamfer(r, 16 * s)
	ArenaStyle.shadow(self, pts, 1.2, 10 * s)
	ArenaStyle.vgrad(self, pts, Color(0.14, 0.07, 0.28, 0.97), Color(0.03, 0.02, 0.08, 0.97))
	ArenaStyle.outline(self, pts, PURPLE_L, 2.2 * s)
	var col: Color = b.col
	var ic := r.position + Vector2(52 * s, 52 * s)
	draw_circle(ic, 34 * s, PURPLE_D)
	draw_arc(ic, 34 * s, 0, TAU, 32, PURPLE_L, 2.0 * s, true)
	district_icon(self, String(b.icon), ic, 46 * s, Color.WHITE)
	var tx := r.position.x + 100 * s
	draw_string(ArenaStyle.font("display"), Vector2(tx, r.position.y + 36 * s), String(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * s), col)
	var sub := String(b.sub).to_upper()
	if areas.has(String(b.key)):
		var n := area_counts(String(b.key))
		sub = "%d RECORRIDOS · %d SPOTS · %d SALTOS AL AGUA" % [n.course, n.spot, n.jump]
	ArenaStyle.caps(self, Vector2(tx, r.position.y + 56 * s), sub, int(12 * s), Color(1, 1, 1, 0.7), 2.0)
	ArenaStyle.text(self, Vector2(tx, r.position.y + 80 * s), String(b.desc), "cond", int(17 * s), Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_LEFT, w - 120 * s, false)
	var pp: Vector3 = game.player.global_position
	var dist := Vector2(pp.x, pp.z).distance_to(b.pos)
	var dtxt := "Estás aquí" if dist < 25.0 else "A %d m de ti" % roundi(dist)
	ArenaStyle.text(self, Vector2(tx, r.position.y + 114 * s), dtxt, "head", int(16 * s), PURPLE_L, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	_button(Rect2(r.end - Vector2(150, 50) * s, Vector2(136, 38) * s), "travel", "VIAJAR")
	_button(Rect2(r.position + Vector2(w - 40 * s, 8 * s), Vector2(32, 32) * s), "deselect", "×")

## Destino marcado: ruta discontinua desde el jugador, pin morado y distancia.
func _draw_waypoint() -> void:
	var wp = game.get("waypoint") if game else null
	if wp == null or not wp.has_target():
		return
	var s := _s()
	var t: Vector3 = wp.target
	var pp: Vector3 = game.player.global_position
	var a := w2s(Vector2(pp.x, pp.z))
	var b := w2s(Vector2(t.x, t.z))
	var L := a.distance_to(b)
	if L > 1.0:
		var dir := (b - a) / L
		var dash := 12.0 * s
		var k := fposmod(-_t * 30.0 * s, dash * 2.0)
		while k < L:
			var e0 := a + dir * maxf(k, 0.0)
			var e1 := a + dir * minf(k + dash, L)
			draw_line(e0, e1, Color(0.05, 0.02, 0.12, 0.85), 7.0 * s)
			draw_line(e0, e1, PURPLE_L, 4.0 * s)
			k += dash * 2.0
	var pulse := fposmod(_t * 0.9, 1.0)
	draw_arc(b, (10.0 + pulse * 16.0) * s, 0, TAU, 28, Color(PURPLE_L, 0.8 * (1.0 - pulse)), 2.5 * s, true)
	draw_colored_polygon(PackedVector2Array([b, b + Vector2(-9, -16) * s, b + Vector2(9, -16) * s]), PURPLE_L)
	draw_circle(b + Vector2(0, -20) * s, 11 * s, PURPLE_L)
	draw_circle(b + Vector2(0, -20) * s, 5 * s, Color(0.05, 0.02, 0.12))
	var txt := "%d m" % roundi(wp.distance())
	var tw := ArenaStyle.text_w(txt, "head", int(15 * s))
	var tr := Rect2(b + Vector2(14 * s, -30 * s), Vector2(tw + 12 * s, 20 * s))
	draw_rect(tr, Color(0.05, 0.02, 0.12, 0.85))
	ArenaStyle.text(self, tr.position + Vector2(6 * s, 15 * s), txt, "head", int(15 * s), PURPLE_L, HORIZONTAL_ALIGNMENT_LEFT, -1, false)

## Ficha de un punto (recorrido, salto, spot, Corona, faro o destino): nombre, tipo, descripción,
## distancia y botones VIAJAR y DESTINO (o QUITAR en el destino marcado).
func _draw_poi_card(e: Dictionary) -> void:
	var s := _s()
	var w := 500.0 * s
	var h := 172.0 * s
	var r := Rect2(Vector2((size.x - w) * 0.5, size.y - h - 84 * s), Vector2(w, h))
	_btns.append([r, "card"])
	var pts := ArenaStyle.chamfer(r, 16 * s)
	ArenaStyle.shadow(self, pts, 1.2, 10 * s)
	ArenaStyle.vgrad(self, pts, Color(0.14, 0.07, 0.28, 0.97), Color(0.03, 0.02, 0.08, 0.97))
	ArenaStyle.outline(self, pts, PURPLE_L, 2.2 * s)
	var col: Color = e.col
	var ic := r.position + Vector2(52 * s, 52 * s)
	draw_circle(ic, 34 * s, PURPLE_D)
	draw_arc(ic, 34 * s, 0, TAU, 32, PURPLE_L, 2.0 * s, true)
	match String(e.kind):
		"spot": spot_icon(self, String(e.spot), ic, s * 2.4)
		"jump":
			var d := 16.0 * s
			draw_colored_polygon(PackedVector2Array([ic + Vector2(0, -d), ic + Vector2(d, 0), ic + Vector2(0, d), ic + Vector2(-d, 0)]), CYAN)
		"course":
			draw_circle(ic, 13 * s, col)
			draw_line(ic, ic + Vector2(22, 0) * s, col, 5.0 * s)
		"crown": crown_icon(self, ic, 20 * s, PURPLE_L)
		"lighthouse":
			draw_rect(Rect2(ic + Vector2(-6, -16) * s, Vector2(12, 30) * s), Color(0.95, 0.95, 0.95))
			draw_rect(Rect2(ic + Vector2(-6, -4) * s, Vector2(12, 7) * s), Color(0.85, 0.15, 0.15))
		_:
			draw_circle(ic + Vector2(0, -4) * s, 13 * s, PURPLE_L)
			draw_colored_polygon(PackedVector2Array([ic + Vector2(0, 18) * s, ic + Vector2(-11, 2) * s, ic + Vector2(11, 2) * s]), PURPLE_L)
			draw_circle(ic + Vector2(0, -4) * s, 5 * s, PURPLE_D)
	var tx := r.position.x + 100 * s
	draw_string(ArenaStyle.font("display"), Vector2(tx, r.position.y + 36 * s), String(e.name), HORIZONTAL_ALIGNMENT_LEFT, w - 150 * s, int(26 * s), col)
	var pp: Vector3 = game.player.global_position
	var q: Vector3 = e.pos
	var dist := Vector2(pp.x, pp.z).distance_to(Vector2(q.x, q.z))
	var dtxt := "ESTÁS AQUÍ" if dist < 8.0 else "A %d M DE TI" % roundi(dist)
	ArenaStyle.caps(self, Vector2(tx, r.position.y + 56 * s), "%s  ·  %s" % [String(e.sub).to_upper(), dtxt], int(12 * s), Color(1, 1, 1, 0.75), 2.0)
	draw_multiline_string(ArenaStyle.font("cond"), Vector2(tx, r.position.y + 80 * s), String(e.desc), HORIZONTAL_ALIGNMENT_LEFT,
		w - 116 * s, int(16 * s), 2, Color(1, 1, 1, 0.92))
	_button(Rect2(r.end - Vector2(150, 50) * s, Vector2(136, 38) * s), "poi_travel", "VIAJAR")
	if e.kind == "wp":
		_button(Rect2(r.end - Vector2(294, 50) * s, Vector2(136, 38) * s), "wp_clear", "QUITAR")
	else:
		_button(Rect2(r.end - Vector2(294, 50) * s, Vector2(136, 38) * s), "poi_wp", "DESTINO")
	_button(Rect2(r.position + Vector2(w - 40 * s, 8 * s), Vector2(32, 32) * s), "deselect", "×")

func _draw_player() -> void:
	if game == null or game.player == null:
		return
	var s := _s()
	var pp: Vector3 = game.player.global_position
	var p := w2s(Vector2(pp.x, pp.z))
	var f: Vector3 = game.player.facing
	var ang := atan2(f.x, -f.z)          # 0 = norte (arriba)
	# cono de visión
	var cone := PackedVector2Array([p])
	var cols := PackedColorArray([Color(PURPLE_L, 0.45)])
	for i in 9:
		var a := ang - 0.5 + i / 8.0
		cone.append(p + Vector2(sin(a), -cos(a)) * 70.0 * s)
		cols.append(Color(PURPLE_L, 0.0))
	draw_polygon(cone, cols)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_circle(p, (19.0 + pulse * 6.0) * s, Color(PURPLE, 0.16 + 0.12 * (1.0 - pulse)))
	draw_circle(p, 14.0 * s, Color(0.05, 0.02, 0.12, 0.85))
	var tri := PackedVector2Array([Vector2(0, -16), Vector2(11, 11), Vector2(0, 5), Vector2(-11, 11)])
	var out := PackedVector2Array()
	for v in tri:
		out.append(p + (v * s).rotated(ang))
	draw_colored_polygon(out, PURPLE_L)
	ArenaStyle.outline(self, out, Color.WHITE, 2.0 * s)

func _draw_title() -> void:
	var s := _s()
	var o := Vector2(22 * s, 18 * s)
	# trazo de pincel morado detrás de FREERUNN
	var br := Rect2(o + Vector2(44 * s, 44 * s), Vector2(250 * s, 44 * s))
	var brush := PackedVector2Array()
	for i in 13:
		var x := br.position.x + br.size.x * i / 12.0
		brush.append(Vector2(x, br.position.y + sin(i * 2.1) * 4.0 * s))
	for i in 13:
		var x := br.end.x - br.size.x * i / 12.0 - 14 * s
		brush.append(Vector2(x, br.end.y + cos(i * 1.7) * 5.0 * s))
	draw_colored_polygon(brush, Color(PURPLE_D, 0.75))
	_crown(o + Vector2(22 * s, 18 * s), 21 * s)
	var fd := ArenaStyle.font("display")
	draw_string(fd, o + Vector2(52 * s, 34 * s) + Vector2(2, 3) * s, "PROFECT", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Color(0, 0, 0, 0.6))
	draw_string(fd, o + Vector2(52 * s, 34 * s), "PROFECT", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Color.WHITE)
	draw_string(fd, o + Vector2(52 * s, 80 * s) + Vector2(2, 3) * s, "FREERUNN", HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * s), Color(0, 0, 0, 0.6))
	draw_string(fd, o + Vector2(52 * s, 80 * s), "FREERUNN", HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * s), PURPLE_L)
	ArenaStyle.caps(self, o + Vector2(54 * s, 104 * s), "MAPA DEL MUNDO", int(13 * s), Color(1, 1, 1, 0.8), 3.0)

func _crown(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(-r, -r * 0.5), c + Vector2(-r * 0.45, 0),
		c + Vector2(0, -r * 0.8), c + Vector2(r * 0.45, 0), c + Vector2(r, -r * 0.5), c + Vector2(r, r * 0.5)])
	ArenaStyle.halo(self, c, r * 1.6, PURPLE, 0.5)
	ArenaStyle.outline(self, pts, PURPLE_L, maxf(2.0, r * 0.16))
	draw_line(pts[6], pts[0], PURPLE_L, maxf(2.0, r * 0.16), true)

func _draw_legend() -> void:
	var s := _s()
	# las filas de capas son interruptores (toca la fila para mostrarla u ocultarla)
	var yes := func(on: bool) -> String: return "SÍ" if on else "NO"
	var items := [["player", "Tu posición"], ["pin", "Distrito · toca para ver"]]
	if mode != "compete":
		items.append(["jump", "Saltos al agua: " + yes.call(filters.jump)])
	if mode != "train":
		items.append(["course", ("Recorridos (trazado)" if mode == "compete" else "Recorridos (salida)") + ": " + yes.call(filters.course)])
	items += [["home", "Punto de encuentro"], ["crown", "Rotonda de la Corona"]]
	if mode != "compete":
		items.append(["spots", "Spots de parkour: " + yes.call(show_spots)])
	if mode == "train" and show_spots:
		for t in ["rail", "bar", "box", "wall"]:
			items.append(["s_" + t, "   " + String(SPOT_NAMES[t]) + ": " + yes.call(filters[t])])
	var w := 238.0 * s
	var rh := 38.0 if items.size() <= 7 else 31.0
	var r := Rect2(Vector2(size.x - w - 20 * s, 20 * s), Vector2(w, (62 + items.size() * rh) * s))
	var pts := ArenaStyle.chamfer(r, 12 * s)
	ArenaStyle.shadow(self, pts, 0.8, 6 * s)
	draw_colored_polygon(pts, INK)
	ArenaStyle.outline(self, pts, Color(PURPLE, 0.75), 1.5 * s)
	ArenaStyle.hgrad(self, PackedVector2Array([r.position, r.position + Vector2(w, 0), r.position + Vector2(w, 42 * s), r.position + Vector2(0, 42 * s)]),
		Color(PURPLE_D, 0.95), Color(PURPLE_D, 0.2))
	draw_string(ArenaStyle.font("display"), r.position + Vector2(14 * s, 31 * s), "LEYENDA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s), Color.WHITE)
	for i in items.size():
		var c := r.position + Vector2(30 * s, (68 + i * rh) * s)
		match String(items[i][0]):
			"player":
				var tri := PackedVector2Array([c + Vector2(0, -12) * s, c + Vector2(9, 9) * s, c + Vector2(0, 4) * s, c + Vector2(-9, 9) * s])
				draw_colored_polygon(tri, PURPLE_L)
				ArenaStyle.outline(self, tri, Color.WHITE, 1.6 * s)
			"pin":
				draw_circle(c, 5.5 * s, PURPLE)
				draw_circle(c, 2.5 * s, Color.WHITE)
				draw_arc(c, 10 * s, 0, TAU, 20, Color(PURPLE, 0.7), 1.5 * s, true)
			"jump":
				var d := 7.0 * s
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), CYAN)
				_btns.append([Rect2(r.position.x, c.y - 18 * s, w, 36 * s), "f_jump"])
			"course":
				draw_circle(c, 6.5 * s, Color(0.05, 0.02, 0.12, 0.95))
				draw_circle(c, 4.5 * s, COURSE_COL.urbano)
				draw_line(c, c + Vector2(14, 0) * s, COURSE_COL.urbano, 3.0 * s)
				_btns.append([Rect2(r.position.x, c.y - 18 * s, w, 36 * s), "f_course"])
			"home":
				draw_circle(c, 13 * s, PURPLE_D)
				district_icon(self, "home", c, 18 * s, Color.WHITE)
			"crown":
				crown_icon(self, c, 11 * s, PURPLE_L)
			"spots":
				# los cuatro tipos en miniatura; toda la fila es un interruptor
				spot_icon(self, "rail", c + Vector2(-6, -6) * s, s * 0.62)
				spot_icon(self, "bar", c + Vector2(6, -6) * s, s * 0.62)
				spot_icon(self, "box", c + Vector2(-6, 6) * s, s * 0.62)
				spot_icon(self, "wall", c + Vector2(6, 6) * s, s * 0.62)
				_btns.append([Rect2(r.position.x, c.y - 18 * s, w, 36 * s), "spots"])
				if show_spots and not spots_on() and mode == "explore":
					ArenaStyle.text(self, c + Vector2(26 * s, 22 * s), "acerca el zoom para verlos", "cond", int(13 * s), Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, false)
			var sk:
				var kk := String(sk)
				if kk.begins_with("s_"):
					spot_icon(self, kk.substr(2), c + Vector2(14, 0) * s, s)
					_btns.append([Rect2(r.position.x, c.y - 18 * s, w, 36 * s), "f_" + kk.substr(2)])
		var off_row := String(items[i][1]).ends_with(": NO")
		ArenaStyle.text(self, c + Vector2(26 * s, 6 * s), String(items[i][1]), "cond", int(17 * s), Color(1, 1, 1, 0.45 if off_row else 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, false)

func _draw_compass() -> void:
	var s := _s()
	var c := Vector2(size.x - 78 * s, size.y - 160 * s)
	var r := 50.0 * s
	ArenaStyle.halo(self, c, r * 1.3, PURPLE, 0.35)
	draw_circle(c, r, INK)
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.75), 2.0 * s, true)
	draw_arc(c, r * 0.72, 0, TAU, 40, Color(1, 1, 1, 0.18), 1.0 * s, true)
	for i in 16:
		var a := i * TAU / 16.0
		var l := 0.12 if i % 4 == 0 else (0.07 if i % 2 == 0 else 0.04)
		draw_line(c + Vector2.from_angle(a) * r * (1.0 - l), c + Vector2.from_angle(a) * r, Color(1, 1, 1, 0.8), 1.5 * s)
	var f := ArenaStyle.font("head")
	for d in [["E", Vector2(1, 0)], ["S", Vector2(0, 1)], ["O", Vector2(-1, 0)]]:
		var q: Vector2 = c + (d[1] as Vector2) * r * 0.55
		draw_string(f, q + Vector2(-5, 5) * s, String(d[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * s), Color(1, 1, 1, 0.6))
	var north := PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.2, 0), c + Vector2(-r * 0.2, 0)])
	var south := PackedVector2Array([c + Vector2(0, r * 0.8), c + Vector2(r * 0.2, 0), c + Vector2(-r * 0.2, 0)])
	draw_colored_polygon(south, Color(1, 1, 1, 0.35))
	draw_colored_polygon(north, PURPLE_L)
	ArenaStyle.outline(self, north, Color(1, 1, 1, 0.9), 1.3 * s)
	draw_circle(c, 3.5 * s, Color.WHITE)
	draw_string(ArenaStyle.font("display"), c + Vector2(-8 * s, -r - 8 * s), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s), Color.WHITE)

## Barra de escala (50, 100 o 200 m según el zoom)
func _draw_scale() -> void:
	var s := _s()
	var m := 200.0
	for c in [25.0, 50.0, 100.0, 200.0]:
		if c * _ppm() >= 70.0 * s:
			m = c
			break
	var len := m * _ppm()
	var o := Vector2(26 * s, size.y - 80 * s)
	draw_rect(Rect2(o + Vector2(-6, -22) * s, Vector2(len + 12 * s, 30 * s)), Color(INK, 0.7))
	draw_line(o, o + Vector2(len, 0), Color.WHITE, 3.0 * s)
	draw_line(o + Vector2(0, -6 * s), o + Vector2(0, 2 * s), Color.WHITE, 2.0 * s)
	draw_line(o + Vector2(len, -6 * s), o + Vector2(len, 2 * s), Color.WHITE, 2.0 * s)
	draw_line(o + Vector2(len * 0.5, -4 * s), o + Vector2(len * 0.5, 0), Color(1, 1, 1, 0.7), 1.5 * s)
	ArenaStyle.text(self, o + Vector2(len * 0.5, -9 * s), "%d m" % roundi(m), "head", int(14 * s), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1)

func _draw_controls() -> void:
	var s := _s()
	# barra inferior de ayuda
	var hints := [["drag", "Mover"], ["pinch", "Zoom"], ["tap", "Ver · marcar destino"]]
	var x := 24.0 * s
	var y := size.y - 58 * s
	var bw := 18.0 * s
	for h in hints:
		bw += 56 * s + ArenaStyle.text_w(String(h[1]), "cond", int(19 * s))
	var bar := Rect2(Vector2(x, y), Vector2(bw, 42 * s))
	var pts := ArenaStyle.chamfer(bar, 10 * s)
	draw_colored_polygon(pts, INK)
	ArenaStyle.outline(self, pts, Color(1, 1, 1, 0.22), 1.2 * s)
	var hx := x + 18 * s
	for h in hints:
		var c := Vector2(hx + 10 * s, y + 21 * s)
		match String(h[0]):
			"drag":
				for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c, c + d * 9 * s, Color.WHITE, 2.0 * s)
					draw_colored_polygon(PackedVector2Array([c + d * 12 * s, c + d * 7 * s + d.orthogonal() * 3.5 * s, c + d * 7 * s - d.orthogonal() * 3.5 * s]), Color.WHITE)
			"pinch":
				draw_line(c + Vector2(-9, 9) * s, c + Vector2(-3, 3) * s, Color.WHITE, 2.0 * s)
				draw_line(c + Vector2(9, -9) * s, c + Vector2(3, -3) * s, Color.WHITE, 2.0 * s)
				draw_arc(c, 10 * s, 0, TAU, 20, Color(1, 1, 1, 0.6), 1.5 * s, true)
			"tap":
				draw_circle(c, 9 * s, Color.WHITE)
				draw_circle(c, 5 * s, Color(0.04, 0.03, 0.1))
		ArenaStyle.text(self, Vector2(hx + 26 * s, y + 28 * s), String(h[1]), "cond", int(19 * s), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		hx += 56 * s + ArenaStyle.text_w(String(h[1]), "cond", int(19 * s))
	# botones: volver, centrar en mí, acercar, alejar
	_button(Rect2(Vector2(x + bw + 12 * s, y), Vector2(130 * s, 42 * s)), "close", "VOLVER")
	var bx := size.x - 146 * s
	_button(Rect2(Vector2(bx - 52 * s, size.y - 296 * s), Vector2(44 * s, 44 * s)), "me", "")
	_button(Rect2(Vector2(bx, size.y - 296 * s), Vector2(44 * s, 44 * s)), "plus", "+")
	_button(Rect2(Vector2(bx + 52 * s, size.y - 296 * s), Vector2(44 * s, 44 * s)), "minus", "−")
	# lema en trazo de pincel
	var lr := Rect2(Vector2(size.x - 420 * s, size.y - 58 * s), Vector2(300 * s, 42 * s))
	draw_colored_polygon(ArenaStyle.skew(lr.grow_individual(10 * s, 3 * s, 10 * s, 3 * s), 16 * s), Color(PURPLE, 0.35))
	draw_colored_polygon(ArenaStyle.skew(lr, 14 * s), Color(PURPLE_D, 0.95))
	ArenaStyle.text(self, lr.position + Vector2(lr.size.x * 0.5, 29 * s), "EXPLORA · ENTRENA · SUPERA", "display", int(22 * s), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1)

func _button(r: Rect2, id: String, label: String) -> void:
	var s := _s()
	_btns.append([r, id])
	var pts := ArenaStyle.chamfer(r, 8 * s)
	var hot := id == "close" or id == "travel" or id == "poi_travel"
	ArenaStyle.shadow(self, pts, 0.7, 4 * s)
	if hot:
		ArenaStyle.vgrad(self, pts, Color(PURPLE, 0.98), Color(PURPLE_D, 0.98))
	else:
		draw_colored_polygon(pts, INK)
	ArenaStyle.outline(self, pts, PURPLE_L if hot else Color(PURPLE, 0.9), 1.6 * s)
	if id == "me":
		var c := r.get_center()
		draw_arc(c, 10 * s, 0, TAU, 20, Color.WHITE, 2.0 * s, true)
		draw_circle(c, 3.5 * s, Color.WHITE)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 12 * s, c + d * 16 * s, Color.WHITE, 2.0 * s)
		return
	var fs := int((30 if label.length() == 1 else 20) * s)
	ArenaStyle.text(self, r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5 + fs * 0.36), label, "display", fs, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1)

## Iconos de los distritos, dibujados con trazos (blancos, estilo pictograma)
static func district_icon(ci: CanvasItem, id: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.6, s * 0.09)
	match id:
		"mountain":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.5, 0.32) * s, c + Vector2(-0.12, -0.3) * s, c + Vector2(0.08, 0.0) * s,
				c + Vector2(0.2, -0.16) * s, c + Vector2(0.5, 0.32) * s]), col)
		"palm":
			ci.draw_line(c + Vector2(0.02, 0.42) * s, c + Vector2(0.1, -0.22) * s, col, w * 1.3, true)
			for a in [-2.6, -2.0, -1.2, -0.5, 0.1]:
				var tip := c + Vector2(0.1, -0.22) * s + Vector2.from_angle(a) * s * 0.36
				ci.draw_line(c + Vector2(0.1, -0.22) * s, tip, col, w * 1.6, true)
			ci.draw_line(c + Vector2(-0.45, 0.42) * s, c + Vector2(0.45, 0.42) * s, col, w, true)
		"gate":
			ci.draw_line(c + Vector2(-0.48, -0.34) * s, c + Vector2(0.48, -0.34) * s, col, w * 1.8, true)
			ci.draw_line(c + Vector2(-0.36, -0.16) * s, c + Vector2(0.36, -0.16) * s, col, w * 1.2, true)
			ci.draw_line(c + Vector2(-0.26, -0.34) * s, c + Vector2(-0.3, 0.42) * s, col, w * 1.4, true)
			ci.draw_line(c + Vector2(0.26, -0.34) * s, c + Vector2(0.3, 0.42) * s, col, w * 1.4, true)
		"skyline":
			for b in [[-0.46, 0.1], [-0.26, -0.3], [-0.04, -0.44], [0.18, -0.16], [0.36, -0.32]]:
				ci.draw_rect(Rect2(c + Vector2(b[0], b[1]) * s, Vector2(0.17, 0.42 - b[1]) * s), col)
		"runner":
			ci.draw_circle(c + Vector2(0.14, -0.36) * s, s * 0.1, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.06, -0.22) * s, c + Vector2(-0.06, 0.08) * s, c + Vector2(0.18, 0.22) * s, c + Vector2(0.12, 0.44) * s]), col, w * 1.3, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.06, 0.08) * s, c + Vector2(-0.22, 0.26) * s, c + Vector2(-0.42, 0.24) * s]), col, w * 1.3, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.3, -0.06) * s, c + Vector2(0.02, -0.16) * s, c + Vector2(0.3, -0.02) * s]), col, w * 1.2, true)
		"city":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.46, -0.16) * s, c + Vector2(0, -0.42) * s, c + Vector2(0.46, -0.16) * s]), col)
			for i in 4:
				var x := -0.33 + i * 0.22
				ci.draw_rect(Rect2(c + Vector2(x - 0.04, -0.1) * s, Vector2(0.08, 0.42) * s), col)
			ci.draw_rect(Rect2(c + Vector2(-0.48, 0.34) * s, Vector2(0.96, 0.08) * s), col)
		"cliff":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.48, 0.42) * s, c + Vector2(-0.48, -0.3) * s, c + Vector2(0.1, -0.3) * s,
				c + Vector2(0.02, 0.0) * s, c + Vector2(0.12, 0.42) * s]), col)
			for i in 3:
				var y := 0.1 + i * 0.13
				ci.draw_line(c + Vector2(0.2, y) * s, c + Vector2(0.48, y) * s, Color(col, 0.7), w, true)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.46, -0.02) * s, c + Vector2(0, -0.42) * s, c + Vector2(0.46, -0.02) * s]), col)
			ci.draw_rect(Rect2(c + Vector2(-0.32, -0.04) * s, Vector2(0.64, 0.44) * s), col)
		_:
			ci.draw_circle(c, s * 0.3, col)
