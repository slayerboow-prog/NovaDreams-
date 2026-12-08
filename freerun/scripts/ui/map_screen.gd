class_name MapScreen
extends Control
## Mapa del mundo: vista aérea REAL del mundo (se fotografía una vez desde arriba con una cámara
## ortográfica), los distritos con su icono y rótulo, tu posición y la brújula. Se mueve
## arrastrando, se acerca con el pellizco, la rueda o los botones, y tocando un distrito se viaja a él.

const AREA := Rect2(-200.0, -540.0, 400.0, 770.0)    # x, z del mundo que abarca la foto
const TEX_H := 2048
const PURPLE := Color("9b4dff")
const PURPLE_D := Color("5a1fb8")
const ZOOM_MIN := 1.0
const ZOOM_MAX := 6.0

## Distritos: clave de aparición, nombre, subtítulo, icono, color
const DISTRICTS := [
	["freerun", "URBAN CITY", "Ciudad Principal", "city", Color(0.85, 0.9, 1.0)],
	["origins", "ORIGINS", "El Origen", "mountain", Color(0.95, 0.85, 0.66)],
	["neon", "NEON DISTRICT", "Distrito Futurista", "gate", Color(1.0, 0.4, 0.85)],
	["skyline", "SKYLINE", "Rascacielos", "skyline", Color(1.0, 0.78, 0.45)],
	["academy", "FREERUNNING ACADEMY", "Centro de Entrenamiento", "runner", Color(0.72, 0.55, 1.0)],
	["beach", "MEDITERRANEAN COAST", "Costa y Playa", "palm", Color(0.45, 0.88, 1.0)],
	["punta", "LA PUNTA", "Acantilado", "cliff", Color(0.45, 0.88, 1.0)],
	["meeting", "PUNTO DE ENCUENTRO", "Refugio", "home", Color(1.0, 0.85, 0.55)],
]

signal closed

var game: Node
var tex: Texture2D
var zoom := 1.0
var center := Vector2(0.0, -155.0)            # punto del mundo (x, z) en el centro de la pantalla
var badges: Array = []                          # [{key, pos: Vector2, name, sub, icon, col, rect: Rect2}]
var rendering := false
var _touches := {}
var _press_pos := Vector2.ZERO
var _press_t := 0
var _moved := 0.0
var _pinch0 := 0.0
var _zoom0 := 1.0
var _t := 0.0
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
	_bg.color = Color("0b2a4a")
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
	closed.emit()

func _build_badges() -> void:
	badges.clear()
	var sp: Dictionary = game.level_info.get("spawns", {})
	for d in DISTRICTS:
		if not sp.has(d[0]):
			continue
		var w: Vector3 = sp[d[0]][0]
		badges.append({"key": d[0], "pos": Vector2(w.x, w.z), "name": d[1], "sub": d[2], "icon": d[3], "col": d[4], "rect": Rect2()})

# ------------------------------------------------------------------ foto aérea

## Fotografía el mundo desde arriba (una sola vez) con una cámara ortográfica en un SubViewport que
## comparte el mundo 3D. Se quitan un momento las distancias de dibujado para que salga todo.
func render_aerial() -> void:
	if DisplayServer.get_name() == "headless" or game == null:
		return
	rendering = true
	var vp := SubViewport.new()
	vp.size = Vector2i(int(TEX_H * AREA.size.x / AREA.size.y), TEX_H)
	vp.world_3d = game.get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.mesh_lod_threshold = 0.0
	vp.transparent_bg = true
	vp.positional_shadow_atlas_size = 0
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = AREA.size.y
	cam.near = 1.0
	cam.far = 900.0
	cam.position = Vector3(AREA.get_center().x, 600.0, AREA.get_center().y)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	var we: Environment = game.get_viewport().world_3d.environment
	if we:
		var e := we.duplicate() as Environment
		e.fog_enabled = false
		e.volumetric_fog_enabled = false
		e.ssao_enabled = false
		cam.environment = e
	vp.add_child(cam)
	add_child(vp)
	cam.current = true
	var saved := []
	for gi: GeometryInstance3D in game.find_children("*", "GeometryInstance3D", true, false):
		if gi is Label3D or gi is SpriteBase3D:
			if gi.visible:
				saved.append([gi, -1.0])
				gi.visible = false
			continue
		if gi.visibility_range_end > 0.0:
			saved.append([gi, gi.visibility_range_end])
			gi.visibility_range_end = 0.0
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	for s in saved:
		if is_instance_valid(s[0]):
			if s[1] < 0.0:
				s[0].visible = true
			else:
				s[0].visibility_range_end = s[1]
	vp.queue_free()
	rendering = false
	if img and not img.is_empty():
		img.adjust_bcs(1.03, 1.08, 1.12)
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
		queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(zoom * 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(zoom / 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
			_press(0, mb.position, mb.pressed)
		accept_event()
	elif ev is InputEventMouseMotion and not DisplayServer.is_touchscreen_available():
		if (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			_drag(0, (ev as InputEventMouseMotion).position)
		accept_event()
	elif ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		_press(st.index, st.position, st.pressed)
		accept_event()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		_drag(sd.index, sd.position)
		accept_event()

func _press(id: int, p: Vector2, down: bool) -> void:
	if down:
		_touches[id] = p
		if _touches.size() == 1:
			_press_pos = p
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

## Toque: botones, y si no, el distrito bajo el dedo (viaja a él).
func tap(p: Vector2) -> void:
	for b in _btns:
		if (b[0] as Rect2).grow(6.0).has_point(p):
			match String(b[1]):
				"close": close()
				"plus": set_zoom(zoom * 1.4, size * 0.5)
				"minus": set_zoom(zoom / 1.4, size * 0.5)
				"me":
					var pp: Vector3 = game.player.global_position
					center = Vector2(pp.x, pp.z)
					_clamp_center()
			return
	for b in badges:
		if (b.rect as Rect2).has_point(p) or w2s(b.pos).distance_to(p) < 22.0 * _s():
			travel(String(b.key))
			return

func travel(key: String) -> void:
	if game.mode and game.mode.is_comp():
		if game.ui:
			game.ui.popup("En una partida competitiva no se puede viajar", Color(1, 0.6, 0.4))
		return
	close()
	game.travel_to(key)

# ------------------------------------------------------------------ dibujo

func _draw() -> void:
	var s := _s()
	_draw_sea_pattern()
	var r := Rect2(w2s(AREA.position), AREA.size * _ppm())
	_img.visible = tex != null
	if tex:
		_img.texture = tex
		_img.position = r.position
		_img.size = r.size
	else:
		_draw_fallback()
	# viñeta suave en los bordes para que el mapa "flote" en el mar
	ArenaStyle.vgrad(self, PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, 110 * s), Vector2(0, 110 * s)]),
		Color(0.02, 0.03, 0.08, 0.75), Color(0.02, 0.03, 0.08, 0.0))
	ArenaStyle.vgrad(self, PackedVector2Array([Vector2(0, size.y - 90 * s), Vector2(size.x, size.y - 90 * s), Vector2(size.x, size.y), Vector2(0, size.y)]),
		Color(0.02, 0.03, 0.08, 0.0), Color(0.02, 0.03, 0.08, 0.7))
	_layout_badges()
	for b in badges:
		_draw_badge(b)
	_draw_player()
	_btns.clear()
	_draw_title()
	_draw_legend()
	_draw_compass()
	_draw_controls()
	if rendering:
		ArenaStyle.text(self, size * 0.5 + Vector2(0, 0), "Cargando mapa…", "head", int(30 * s), Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER, -1)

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

## Sin foto (servidor sin pantalla o mientras carga): tierra a partir de los rectángulos del mundo.
func _draw_fallback() -> void:
	var lr: Array = game.level_info.get("land_rects", []) if game else []
	for q in lr:
		var a := w2s(Vector2(q[0], q[1]))
		var b := w2s(Vector2(q[2], q[3]))
		draw_rect(Rect2(a, b - a).abs(), Color(0.86, 0.82, 0.72))

## Coloca los rótulos sin que se pisen: encima del punto, y si choca con otro, debajo, a un lado
## o más lejos (de arriba abajo en pantalla).
func _layout_badges() -> void:
	var s := _s()
	var f_name := ArenaStyle.font("display")
	var order := badges.duplicate()
	order.sort_custom(func(a, b): return w2s(a.pos).y < w2s(b.pos).y)
	var placed: Array[Rect2] = [Rect2(size.x - 270 * s, 0, 270 * s, 210 * s), Rect2(size.x - 300 * s, size.y - 320 * s, 300 * s, 320 * s),
		Rect2(0, size.y - 72 * s, size.x, 72 * s), Rect2(0, 0, 300 * s, 125 * s)]
	for b in order:
		var p := w2s(b.pos)
		var tw := maxf(f_name.get_string_size(String(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * s)).x,
			ArenaStyle.text_w(String(b.sub), "cond", int(13 * s)))
		var sz := Vector2(40.0 * s + tw + 30 * s, 50 * s)
		var cands := [Vector2(-sz.x * 0.5, -66 * s), Vector2(-sz.x * 0.5, 16 * s), Vector2(16 * s, -sz.y * 0.5),
			Vector2(-sz.x - 16 * s, -sz.y * 0.5), Vector2(-sz.x * 0.5, -122 * s), Vector2(-sz.x * 0.5, 72 * s)]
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

func _draw_badge(b: Dictionary) -> void:
	var s := _s()
	var p := w2s(b.pos)
	var col: Color = b.col
	var f_name := ArenaStyle.font("display")
	var fs_n := int(19 * s)
	var fs_s := int(13 * s)
	var ic := 40.0 * s
	var r: Rect2 = b.rect
	# pincho hacia el punto real (desde el borde del rótulo más cercano)
	var e := Vector2(clampf(p.x, r.position.x + 14 * s, r.end.x - 14 * s), clampf(p.y, r.position.y + 14 * s, r.end.y - 14 * s))
	var side := (p - e).normalized().orthogonal() * 8 * s
	draw_colored_polygon(PackedVector2Array([e - side, e + side, p]), Color(0.04, 0.03, 0.1, 0.88))
	var pts := ArenaStyle.chamfer(r, 12 * s)
	ArenaStyle.shadow(self, pts, 0.9, 6 * s)
	draw_colored_polygon(pts, Color(0.04, 0.03, 0.1, 0.88))
	ArenaStyle.outline(self, pts, Color(PURPLE, 0.85), 1.8 * s)
	draw_circle(p, 4.5 * s, Color(PURPLE, 0.95))
	draw_arc(p, 8.0 * s + sin(_t * 3.0) * 1.5 * s, 0, TAU, 20, Color(PURPLE, 0.6), 1.5 * s, true)
	var ic_c := r.position + Vector2(12 * s + ic * 0.5, r.size.y * 0.5)
	district_icon(self, String(b.icon), ic_c, ic * 0.78, Color(1, 1, 1, 0.97))
	var tx := r.position.x + 18 * s + ic
	draw_string(f_name, Vector2(tx, r.position.y + 23 * s), String(b.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs_n, col)
	ArenaStyle.text(self, Vector2(tx, r.position.y + 41 * s), String(b.sub), "cond", fs_s, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, false)

func _draw_player() -> void:
	if game == null or game.player == null:
		return
	var s := _s()
	var pp: Vector3 = game.player.global_position
	var p := w2s(Vector2(pp.x, pp.z))
	var f: Vector3 = game.player.facing
	var ang := atan2(f.x, -f.z)          # 0 = norte (arriba)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_circle(p, (18.0 + pulse * 6.0) * s, Color(PURPLE, 0.18 + 0.12 * (1.0 - pulse)))
	var tri := PackedVector2Array([Vector2(0, -17), Vector2(12, 12), Vector2(0, 6), Vector2(-12, 12)])
	var out := PackedVector2Array()
	for v in tri:
		out.append(p + (v * s).rotated(ang))
	draw_colored_polygon(out, PURPLE)
	ArenaStyle.outline(self, out, Color.WHITE, 2.2 * s)

func _draw_title() -> void:
	var s := _s()
	var o := Vector2(24 * s, 20 * s)
	_crown(o + Vector2(22 * s, 18 * s), 22 * s)
	var fd := ArenaStyle.font("display")
	var t1 := "PROFECT"
	draw_string(fd, o + Vector2(52 * s, 34 * s) + Vector2(2, 3) * s, t1, HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Color(0, 0, 0, 0.6))
	draw_string(fd, o + Vector2(52 * s, 34 * s), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Color.WHITE)
	var t2 := "FREERUNN"
	draw_string(fd, o + Vector2(52 * s, 78 * s) + Vector2(2, 3) * s, t2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * s), Color(0, 0, 0, 0.6))
	draw_string(fd, o + Vector2(52 * s, 78 * s), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(52 * s), PURPLE)
	ArenaStyle.caps(self, o + Vector2(54 * s, 100 * s), "MAPA DEL MUNDO", int(13 * s), Color(1, 1, 1, 0.8), 3.0)

func _crown(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(-r, r * 0.5), c + Vector2(-r, -r * 0.5), c + Vector2(-r * 0.45, 0),
		c + Vector2(0, -r * 0.8), c + Vector2(r * 0.45, 0), c + Vector2(r, -r * 0.5), c + Vector2(r, r * 0.5)])
	ArenaStyle.outline(self, pts, PURPLE, maxf(2.0, r * 0.16))
	draw_line(pts[6], pts[0], PURPLE, maxf(2.0, r * 0.16), true)

func _draw_legend() -> void:
	var s := _s()
	var items := [["player", "Tu posición"], ["pin", "Distrito · toca para viajar"], ["home", "Punto de encuentro"]]
	var w := 236.0 * s
	var r := Rect2(Vector2(size.x - w - 20 * s, 20 * s), Vector2(w, (52 + items.size() * 40) * s))
	var pts := ArenaStyle.chamfer(r, 12 * s)
	draw_colored_polygon(pts, Color(0.04, 0.03, 0.1, 0.85))
	ArenaStyle.outline(self, pts, Color(PURPLE, 0.7), 1.5 * s)
	ArenaStyle.hgrad(self, PackedVector2Array([r.position, r.position + Vector2(w, 0), r.position + Vector2(w, 42 * s), r.position + Vector2(0, 42 * s)]),
		Color(PURPLE_D, 0.95), Color(PURPLE_D, 0.25))
	draw_string(ArenaStyle.font("display"), r.position + Vector2(14 * s, 31 * s), "LEYENDA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s), Color.WHITE)
	for i in items.size():
		var c := r.position + Vector2(30 * s, (68 + i * 40) * s)
		match String(items[i][0]):
			"player":
				var tri := PackedVector2Array([c + Vector2(0, -13) * s, c + Vector2(10, 10) * s, c + Vector2(0, 5) * s, c + Vector2(-10, 10) * s])
				draw_colored_polygon(tri, PURPLE)
				ArenaStyle.outline(self, tri, Color.WHITE, 1.6 * s)
			"pin":
				draw_circle(c, 5 * s, PURPLE)
				draw_arc(c, 10 * s, 0, TAU, 20, Color(PURPLE, 0.7), 1.5 * s, true)
			"home":
				district_icon(self, "home", c, 24 * s, Color.WHITE)
		ArenaStyle.text(self, c + Vector2(26 * s, 6 * s), String(items[i][1]), "cond", int(17 * s), Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, false)

func _draw_compass() -> void:
	var s := _s()
	var c := Vector2(size.x - 78 * s, size.y - 150 * s)
	var r := 50.0 * s
	draw_circle(c, r, Color(0.04, 0.03, 0.1, 0.8))
	draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.75), 2.0 * s, true)
	for i in 4:
		var a := i * PI * 0.5
		draw_line(c + Vector2.from_angle(a) * r * 0.82, c + Vector2.from_angle(a) * r * 1.12, Color(1, 1, 1, 0.8), 2.0 * s)
	var tri := PackedVector2Array([c + Vector2(0, -r * 0.78), c + Vector2(r * 0.3, r * 0.42), c + Vector2(0, r * 0.22), c + Vector2(-r * 0.3, r * 0.42)])
	draw_colored_polygon(tri, PURPLE)
	ArenaStyle.outline(self, tri, Color(1, 1, 1, 0.9), 1.5 * s)
	draw_string(ArenaStyle.font("display"), c + Vector2(-8 * s, -r - 8 * s), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, int(26 * s), Color.WHITE)

func _draw_controls() -> void:
	var s := _s()
	# barra inferior de ayuda
	var hints := [["drag", "Mover"], ["pinch", "Zoom"], ["tap", "Viajar"]]
	var x := 24.0 * s
	var y := size.y - 58 * s
	var bar := Rect2(Vector2(x, y), Vector2(410 * s, 42 * s))
	var pts := ArenaStyle.chamfer(bar, 10 * s)
	draw_colored_polygon(pts, Color(0.04, 0.03, 0.1, 0.82))
	ArenaStyle.outline(self, pts, Color(1, 1, 1, 0.25), 1.2 * s)
	var hx := x + 18 * s
	for h in hints:
		var c := Vector2(hx + 10 * s, y + 21 * s)
		match String(h[0]):
			"drag":
				for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c, c + d * 9 * s, Color.WHITE, 2.0 * s)
				draw_circle(c, 3.5 * s, Color.WHITE)
			"pinch":
				draw_line(c + Vector2(-9, 9) * s, c + Vector2(-3, 3) * s, Color.WHITE, 2.0 * s)
				draw_line(c + Vector2(9, -9) * s, c + Vector2(3, -3) * s, Color.WHITE, 2.0 * s)
				draw_arc(c, 10 * s, 0, TAU, 20, Color(1, 1, 1, 0.6), 1.5 * s, true)
			"tap":
				draw_circle(c, 9 * s, Color.WHITE)
				draw_circle(c, 5 * s, Color(0.04, 0.03, 0.1))
		ArenaStyle.text(self, Vector2(hx + 26 * s, y + 28 * s), String(h[1]), "cond", int(19 * s), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		hx += 26 * s + ArenaStyle.text_w(String(h[1]), "cond", int(19 * s)) + 30 * s
	# botones: volver, centrar en mí, acercar, alejar
	_button(Rect2(Vector2(x + 424 * s, y), Vector2(130 * s, 42 * s)), "close", "VOLVER")
	var bx := size.x - 146 * s
	_button(Rect2(Vector2(bx - 52 * s, size.y - 290 * s), Vector2(44 * s, 44 * s)), "me", "")
	_button(Rect2(Vector2(bx, size.y - 290 * s), Vector2(44 * s, 44 * s)), "plus", "+")
	_button(Rect2(Vector2(bx + 52 * s, size.y - 290 * s), Vector2(44 * s, 44 * s)), "minus", "−")
	# lema
	var lr := Rect2(Vector2(size.x - 420 * s, size.y - 58 * s), Vector2(300 * s, 42 * s))
	draw_colored_polygon(ArenaStyle.skew(lr, 14 * s), Color(PURPLE_D, 0.9))
	ArenaStyle.text(self, lr.position + Vector2(lr.size.x * 0.5, 29 * s), "EXPLORA · ENTRENA · SUPERA", "display", int(22 * s), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, -1)

func _button(r: Rect2, id: String, label: String) -> void:
	var s := _s()
	_btns.append([r, id])
	var pts := ArenaStyle.chamfer(r, 8 * s)
	draw_colored_polygon(pts, Color(PURPLE_D, 0.92) if id == "close" else Color(0.04, 0.03, 0.1, 0.85))
	ArenaStyle.outline(self, pts, Color(PURPLE, 0.9), 1.6 * s)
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
