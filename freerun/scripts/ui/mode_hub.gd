class_name ModeHub
extends Control
## Menú de modalidades con el arte de las imágenes de referencia: una pantalla por modo
## (HISTORIA, ORIGINS, NEON DISTRICT, DESAFÍOS, COMPETITIVO, FREERUN CREATOR y ENTRENAMIENTO).
## El arte se ve completo (logo, título, descripción y botones pintados); encima van los
## elementos que funcionan: zonas de pulsación sobre los botones pintados (con brillo y
## pulsación), el selector de dificultad, la barra de perfil con los valores reales, las
## fichas de Creator y el paso de una modalidad a otra (flechas, puntos y deslizar).
## Movimiento: nubes que pasan, pájaros, palmeras y banderas que se mecen (shader menu_art).

signal action(id: String)          # el menú (KitMenu) decide qué abre cada modalidad

const SHADER := preload("res://shaders/menu_art.gdshader")
const DIFFS := ["Fácil", "Normal", "Difícil"]

## size = tamaño del arte original (las coordenadas de abajo están en esos píxeles).
## hits: [id, Rect2, tipo]  tipo: btn (botón pintado) · page:<n> (ir a otra modalidad) ·
##       diff_l / diff_r / diff (selector) · chip:<n> (ficha con dato real)
## sky: banda del cielo en UV (y0, y1) para nubes y pájaros (vacío = sin nubes)
## fx: zonas con movimiento [tipo, x0, y0, x1, y1 (px), amplitud, velocidad]
const PAGES := [
	{"id": "historia", "art": "historia", "size": Vector2(831, 378), "sky": Vector2(0.10, 0.36), "birds": 3,
		"hits": [["play", Rect2(18, 311, 228, 50), "btn"], ["diff_l", Rect2(156, 145, 26, 30), "diff_l"],
			["diff_r", Rect2(228, 145, 26, 30), "diff_r"], ["diff", Rect2(181, 148, 46, 24), "diff"]],
		"fx": [[1, 278, 124, 332, 162, 0.004, 3.2], [1, 562, 52, 600, 96, 0.003, 2.6]]},
	{"id": "origins", "art": "origins", "layered": true, "mist": 0.30, "rays": 0.10, "vy": 0.06, "sparks": true, "size": Vector2(1672, 941), "sky": Vector2(0.04, 0.22), "birds": 4,
		"hits": [["play", Rect2(34, 690, 480, 110), "btn"]],
		"fx": [[2, 578, 556, 652, 750, 0.0016, 2.4], [2, 862, 552, 910, 652, 0.0014, 2.0], [2, 1178, 680, 1246, 815, 0.0014, 2.2],
			[3, 466, 92, 598, 192, 0.008, 0.9], [3, 940, 292, 1084, 412, 0.008, 0.7], [3, 1430, 138, 1586, 264, 0.008, 1.1],
			[0, 566, 774, 730, 910, 0.004, 1.3], [0, 1500, 480, 1672, 640, 0.004, 1.1], [4, 1296, 385, 1340, 610, 0.4, 3.0],
			[1, 946, 668, 984, 780, 0.003, 2.4]]},
	{"id": "neon", "art": "neon", "size": Vector2(831, 281), "sky": Vector2.ZERO, "birds": 0,
		"hits": [["play", Rect2(20, 233, 222, 40), "btn"]],
		"fx": [[4, 286, 52, 334, 276, 0.6, 5.0], [4, 640, 60, 790, 140, 0.35, 3.3], [4, 420, 20, 470, 110, 0.5, 6.1],
			[4, 690, 130, 760, 170, 0.5, 4.2], [0, 752, 140, 831, 240, 0.004, 1.2]]},
	{"id": "desafios", "art": "desafios", "layered": true, "rays": 0.07, "vy": 0.06, "size": Vector2(1672, 941), "sky": Vector2(0.03, 0.22), "birds": 3,
		"hits": [["play", Rect2(30, 748, 536, 110), "btn"]],
		"fx": [[1, 1362, 208, 1632, 368, 0.006, 3.6], [1, 750, 210, 804, 466, 0.003, 2.6], [1, 1318, 400, 1390, 596, 0.003, 2.2],
			[1, 570, 440, 598, 556, 0.003, 2.9], [0, 484, 350, 566, 530, 0.004, 1.2]]},
	{"id": "competitivo", "art": "competitivo", "layered": true, "rays": 0.06, "vy": 0.06, "confetti": true, "crowd": [Rect2(790, 512, 170, 34), Rect2(1140, 512, 130, 34), Rect2(1424, 490, 240, 50), Rect2(800, 594, 130, 26), Rect2(1424, 600, 240, 30)], "size": Vector2(1672, 941), "sky": Vector2(0.03, 0.24), "birds": 3,
		"hits": [["play", Rect2(32, 750, 528, 110), "btn"]],
		"fx": [[1, 678, 258, 786, 572, 0.003, 2.6], [1, 1290, 262, 1396, 580, 0.003, 2.9], [4, 1416, 290, 1640, 466, 0.18, 2.0],
			[4, 798, 416, 944, 506, 0.18, 2.4], [4, 830, 700, 1240, 800, 0.25, 1.6], [4, 960, 160, 1120, 380, 0.12, 1.3]]},
	{"id": "creator", "art": "creator_home", "size": Vector2(1672, 941), "sky": Vector2(0.03, 0.22), "birds": 4,
		"hits": [["page:0", Rect2(42, 226, 330, 76), "btn"], ["page:4", Rect2(42, 313, 318, 72), "btn"],
			["page:3", Rect2(42, 397, 318, 72), "btn"], ["page:6", Rect2(42, 480, 318, 72), "btn"],
			["creator", Rect2(32, 556, 350, 82), "btn"], ["back", Rect2(60, 660, 250, 56), "btn"],
			["play", Rect2(345, 705, 362, 92), "btn"], ["discover", Rect2(718, 705, 332, 92), "btn"],
			["chip:maps", Rect2(352, 818, 162, 46), "chip"], ["chip:pieces", Rect2(532, 818, 168, 46), "chip"],
			["chip:net", Rect2(716, 818, 200, 46), "chip"]],
		"fx": [[0, 330, 0, 560, 250, 0.006, 1.1], [0, 1352, 312, 1462, 420, 0.005, 1.3], [0, 1500, 640, 1672, 900, 0.004, 1.0],
			[0, 1150, 860, 1270, 941, 0.004, 1.4], [3, 1058, 112, 1300, 228, 0.008, 0.8], [1, 638, 88, 728, 248, 0.004, 2.2],
			[1, 1592, 330, 1650, 440, 0.004, 2.6]]},
	{"id": "train", "art": "train", "size": Vector2(834, 269), "sky": Vector2(0.18, 0.40), "birds": 4,
		"hits": [["play", Rect2(18, 311, 228, 50), "btn"]], "drawn": true,
		"fx": [[1, 236, 92, 272, 152, 0.004, 2.6], [1, 502, 88, 534, 130, 0.003, 3.0], [1, 556, 96, 592, 132, 0.003, 2.7],
			[3, 604, 64, 664, 112, 0.006, 1.2]]},
]

var ui: GameUI
var page := 0
var t := 0.0
var _tex := {}                      # arte de cada pantalla: ruta (solo se carga la que se ve: 60 MB menos)
var _art: TextureRect
var _old: TextureRect               # arte anterior (fundido al cambiar)
var _panel: TextureRect             # páginas por capas: logo, textos y botón (encima del fondo)
var _bits: Array = []               # confeti y destellos
var _ext: TextureRect               # arte más estrecho que la pantalla: se completa en espejo
var _fade := 1.0
var _press := ""                    # botón pulsado (destello)
var _press_t := 0.0
var _drag_from := Vector2.INF
var _drag_dx := 0.0
var _cloud: Texture2D
var _clouds: Array = []
var _birds: Array = []
var _avatar: Texture2D

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for pg in PAGES:
		var a := String(pg.art)
		for p in ["res://assets/ui/modes/%s.jpg" % a, "res://assets/ui/thumbs/%s.jpg" % a]:
			if ResourceLoader.exists(p):
				_tex[a] = p
				break
	if ResourceLoader.exists("res://assets/ui/thumbs/skin0.jpg"):
		_avatar = load("res://assets/ui/thumbs/skin0.jpg")
	_old = _make_rect()
	_ext = _make_rect()
	_ext.flip_h = true
	_art = _make_rect()
	_panel = _make_rect()
	_panel.material = null
	for i in 46:
		_bits.append([randf(), randf(), randf_range(0.5, 1.0), randf() * TAU])
	_cloud = _make_cloud()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		_clouds.append({"x": rng.randf(), "y": rng.randf(), "s": rng.randf_range(0.6, 1.3), "v": rng.randf_range(0.006, 0.014), "a": rng.randf_range(0.25, 0.5)})
	for i in 5:
		_birds.append({"x": rng.randf(), "y": rng.randf(), "v": rng.randf_range(0.025, 0.045), "ph": rng.randf() * TAU, "s": rng.randf_range(0.7, 1.2)})
	show_page(0, false)

func _make_rect() -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = SHADER
	r.material = m
	r.show_behind_parent = true
	add_child(r)
	return r

## Nube suave generada (manchas gaussianas) para las que cruzan el cielo
static func _make_cloud() -> Texture2D:
	var w := 256
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var blobs := [[0.30, 0.62, 0.22], [0.50, 0.48, 0.26], [0.70, 0.60, 0.2], [0.42, 0.66, 0.2], [0.60, 0.70, 0.18]]
	for y in h:
		for x in w:
			var a := 0.0
			for b in blobs:
				var dx: float = (x / float(w) - b[0]) / b[2]
				var dy: float = (y / float(h) - b[1]) / (b[2] * 2.2)
				a += exp(-(dx * dx + dy * dy) * 2.6)
			a = clampf(a, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)

func pg() -> Dictionary:
	return PAGES[page]

func show_page(i: int, fade := true) -> void:
	i = wrapi(i, 0, PAGES.size())
	if fade and i != page:
		_old.texture = _art.texture
		_copy_fx(_old, _art)
		_old.position = _art.position
		_old.size = _art.size
		_old.material.set_shader_parameter("layered", false)
		_old.visible = true
		_fade = 0.0
	page = i
	_art.texture = load(_tex[String(pg().art)]) if is_visible_in_tree() and _tex.has(String(pg().art)) else null
	_apply_fx(_art)
	_ext.texture = _art.texture
	_apply_fx(_ext)
	_apply_layers()
	_layout()
	queue_redraw()

func layered() -> bool:
	return bool(pg().get("layered", false))

func _layer(suffix: String) -> Texture2D:
	var p := "res://assets/ui/modes/%s.png" % suffix
	return load(p) if is_visible_in_tree() and ResourceLoader.exists(p) else null

func _apply_layers() -> void:
	var on := layered() and _art.texture != null
	var m: ShaderMaterial = _art.material
	_panel.texture = _layer("%s_panel" % pg().art) if on else null
	_panel.visible = on
	m.set_shader_parameter("sky_mask", _layer("%s_sky" % pg().art) if on else null)
	m.set_shader_parameter("clouds", _layer("clouds") if on else null)
	m.set_shader_parameter("mist", float(pg().get("mist", 0.0)))
	m.set_shader_parameter("rays", float(pg().get("rays", 0.0)))
	m.set_shader_parameter("layered", on)

static func _copy_fx(dst: TextureRect, src: TextureRect) -> void:
	for k in ["zr", "zp", "zn"]:
		dst.material.set_shader_parameter(k, src.material.get_shader_parameter(k))

func _apply_fx(r: TextureRect) -> void:
	var sz: Vector2 = pg().size
	var zr := PackedVector4Array()
	var zp := PackedVector4Array()
	var fx: Array = pg().fx
	for i in 10:
		if i < fx.size():
			var f: Array = fx[i]
			zr.append(Vector4(f[1] / sz.x, f[2] / sz.y, f[3] / sz.x, f[4] / sz.y))
			zp.append(Vector4(f[0], f[5], f[6], i * 1.7))
		else:
			zr.append(Vector4.ZERO)
			zp.append(Vector4.ZERO)
	r.material.set_shader_parameter("zr", zr)
	r.material.set_shader_parameter("zp", zp)
	r.material.set_shader_parameter("zn", fx.size())

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _art:
		_layout()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _art:
		if is_visible_in_tree():
			show_page(page, false)
		else:                                  # jugando: el arte del menú no ocupa memoria
			for r: TextureRect in [_art, _old, _ext, _panel]:
				r.texture = null
			for k in ["sky_mask", "clouds"]:
				_art.material.set_shader_parameter(k, null)
			_fade = 1.0
			_art.modulate.a = 1.0
			_old.visible = false

## Escala del arte: a la altura de la pantalla, anclado a la izquierda (el panel, el logo y los
## botones nunca se cortan). Si el arte es más ancho se recorta por la derecha; si es más
## estrecho, el hueco se completa con el mismo arte en espejo.
func art_scale() -> float:
	var sz: Vector2 = pg().size
	return size.y / sz.y

func art_origin() -> Vector2:
	return Vector2.ZERO

## Rectángulo del arte original → pantalla. En la página dibujada (entrenamiento) el panel usa
## el mismo espacio que HISTORIA (831×378 a la altura de la pantalla).
func to_screen(r: Rect2) -> Rect2:
	if pg().get("drawn", false):
		var s2 := size.y / 378.0
		return Rect2(r.position * s2, r.size * s2)
	var s := art_scale()
	return Rect2(art_origin() + r.position * s, r.size * s)

func _layout() -> void:
	if _art == null:
		return
	var sz: Vector2 = pg().size
	var s := art_scale()
	if layered():                                 # el fondo llena la pantalla; el panel va a la altura
		var c := maxf(size.y / sz.y, size.x / sz.x) * (1.018 + 0.018 * sin(t * 0.11))   # acercamiento muy lento
		_art.size = sz * c
		_art.position = Vector2((size.x - sz.x * c) * (0.5 + 0.5 * sin(t * 0.07)), (size.y - sz.y * c) * float(pg().vy))
		_panel.position = Vector2.ZERO
		_panel.size = Vector2(sz.y * 648.0 / 941.0, sz.y) * s
		_ext.visible = false
		return
	_art.position = art_origin()
	_art.size = sz * s
	_ext.position = Vector2(_art.size.x, 0)
	_ext.size = _art.size
	_ext.visible = _art.size.x < size.x
	_ext.self_modulate = Color(0.8, 0.84, 0.92)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	t += dt
	if _fade < 1.0:
		_fade = minf(_fade + dt / 0.35, 1.0)
		_art.modulate.a = _fade
		_old.visible = _fade < 1.0
		if _fade >= 1.0:
			_old.texture = null
	if layered():
		_layout()
		_panel.modulate.a = _fade
	_press_t = maxf(_press_t - dt, 0.0)
	for c in _clouds:
		c.x = fmod(c.x + c.v * dt, 1.4)
	for b in _birds:
		b.x = fmod(b.x + b.v * dt, 1.3)
	queue_redraw()

# ------------------------------------------------------------------ entrada

func _hit_at(p: Vector2) -> Array:
	for h in pg().hits:
		if to_screen(h[1]).grow(4).has_point(p):
			return h
	return []

func _gui_input(e: InputEvent) -> void:
	var pressed := false
	var released := false
	var pos := Vector2.ZERO
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pressed = e.pressed
		released = not e.pressed
		pos = e.position
	elif e is InputEventScreenTouch:
		pressed = e.pressed
		released = not e.pressed
		pos = e.position
	elif (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT) or e is InputEventScreenDrag:
		if _drag_from != Vector2.INF:
			_drag_dx = e.position.x - _drag_from.x
		return
	else:
		return
	accept_event()
	if pressed:
		_drag_from = pos
		_drag_dx = 0.0
		var h := _hit_at(pos)
		_press = String(h[0]) if not h.is_empty() and String(h[2]) != "chip" else ""
		_press_t = 0.25
	elif released and _drag_from != Vector2.INF:
		_drag_from = Vector2.INF
		if absf(_drag_dx) > size.x * 0.08:
			show_page(page + (-1 if _drag_dx > 0 else 1))
			return
		for i in PAGES.size():
			if _dot_center(i).distance_to(pos) < 14 * _bar_k():
				show_page(i)
				return
		if _arrow_rect(1).has_point(pos):
			show_page(page + 1)
			return
		if _bar_gear().has_point(pos):
			ui.open_settings()
			return
		if _back_rect().has_point(pos) and String(pg().id) != "creator":
			action.emit("back")
			return
		var h := _hit_at(pos)
		if not h.is_empty():
			_activate(String(h[0]))

func _activate(id: String) -> void:
	match id:
		"diff_l", "diff":
			set_story_diff(story_diff() - 1 if id == "diff_l" else story_diff() + 1)
		"diff_r":
			set_story_diff(story_diff() + 1)
		"back":
			action.emit("back")
		"creator":
			pass
		"discover":
			action.emit("creator_discover")
		"play":
			action.emit(String(pg().id))
		_:
			if id.begins_with("page:"):
				show_page(int(id.substr(5)))

static func story_diff() -> int:
	return int(SaveData.get_record("story_difficulty_v", 1))

static func set_story_diff(v: int) -> void:
	SaveData.records["story_difficulty_v"] = wrapi(v, 0, DIFFS.size())
	SaveData.save()

# ------------------------------------------------------------------ dibujo

func _draw() -> void:
	var p := pg()
	var s := art_scale()
	_draw_sky(p)
	_draw_bits(p)
	if p.get("drawn", false):
		_draw_train_panel()
	for h in p.hits:
		var r := to_screen(h[1])
		match String(h[2]):
			"btn":
				_draw_btn_fx(r, String(h[0]))
			"diff":
				_draw_diff(r)
			"chip":
				_draw_chip(r, String(h[0]).substr(5))
	_draw_topbar()
	_draw_nav()

## Nubes y pájaros en la banda del cielo (por encima del arte, muy suaves)
func _draw_sky(p: Dictionary) -> void:
	var sky: Vector2 = p.sky
	if sky == Vector2.ZERO:
		return
	var ar := Rect2(_art.position, _art.size)
	var y0 := ar.position.y + ar.size.y * sky.x
	var hh := ar.size.y * (sky.y - sky.x)
	for c in ([] if layered() else _clouds):
		var w := size.y * 0.42 * float(c.s)
		var x := -w + float(c.x) / 1.4 * (size.x + w * 2.0)
		var y := y0 + hh * float(c.y) * 0.7
		draw_texture_rect(_cloud, Rect2(x, y, w, w * 0.375), false, Color(1, 1, 1, float(c.a) * 0.55))
	var n := int(p.get("birds", 0))
	for i in mini(n, _birds.size()):
		var b: Dictionary = _birds[i]
		var x0 := size.x * 0.36 if layered() else -40.0       # por capas: fuera del panel
		var x := x0 + float(b.x) / 1.3 * (size.x + 40.0 - x0)
		var y := y0 + hh * (0.2 + float(b.y) * 0.6) + sin(t * 0.8 + float(b.ph)) * 6.0
		var sc := size.y / 720.0 * 9.0 * float(b.s)
		var flap := sin(t * 9.0 + float(b.ph))
		var col := Color(0.08, 0.1, 0.16, 0.85)
		var c := Vector2(x, y)
		draw_polyline(PackedVector2Array([c + Vector2(-sc, -flap * sc * 0.6), c + Vector2(-sc * 0.4, -flap * sc * 0.15 - sc * 0.1), c,
			c + Vector2(sc * 0.4, -flap * sc * 0.15 - sc * 0.1), c + Vector2(sc, -flap * sc * 0.6)]), col, maxf(1.5, sc * 0.18), true)

## Punto del arte (px de la imagen) → pantalla
func _art_pt(v: Vector2) -> Vector2:
	return _art.position + v * _art.size / Vector2(pg().size)

## Vida en la escena: confeti y flashes del público (COMPETITIVO), motas de luz (ORIGINS)
func _draw_bits(p: Dictionary) -> void:
	var k := size.y / 720.0
	if p.get("confetti", false):
		var cols := [KitUI.YEL, Color("2f8bff"), Color("ff3b5c"), Color.WHITE, Color("a855ff")]
		for i in _bits.size():
			var b: Array = _bits[i]
			var y := fposmod(b[1] + t * 0.045 * b[2], 1.0)
			var x: float = 0.45 + 0.55 * float(b[0]) + sin(t * 0.8 + b[3]) * 0.012
			var a: float = t * (1.5 + b[2] * 2.0) + b[3]
			var w: float = 10.0 * k * b[2]
			var u := Vector2(cos(a * 0.6), sin(a * 0.6)) * w
			var v := Vector2(-u.y, u.x) * 0.55 * cos(a)          # gira y se ve de canto
			var c := Vector2(x * size.x, y * size.y)
			if absf(cos(a)) > 0.08:
				draw_colored_polygon(PackedVector2Array([c - u - v, c + u - v, c + u + v, c - u + v]), Color(cols[i % cols.size()], 0.85 * smoothstep(0.0, 0.1, y) * smoothstep(1.0, 0.85, y)))
	var crowd: Array = p.get("crowd", [])
	for i in crowd.size() * 2:
		var n := floorf(t * 1.4 + i * 0.37)
		var f := fposmod(t * 1.4 + i * 0.37, 1.0)
		if f < 0.22:
			var r: Rect2 = crowd[i % crowd.size()]
			var h := Vector2(fposmod(sin(n * 12.9 + i * 78.2) * 43758.5, 1.0), fposmod(sin(n * 39.3 + i * 11.1) * 24634.6, 1.0))
			_glint(_art_pt(r.position + r.size * h), 13.0 * k, 1.0 - f / 0.22, Color.WHITE)
	if p.get("sparks", false):
		for i in 26:
			var b: Array = _bits[i]
			var y := fposmod(b[1] - t * 0.02 * b[2], 1.0)
			var x: float = 0.36 + 0.64 * float(b[0]) + sin(t * 0.5 + b[3]) * 0.015
			_glint(Vector2(x * size.x, y * size.y), 5.0 * k * b[2], (0.45 + 0.4 * sin(t * 2.0 + b[3])) * smoothstep(0.0, 0.2, y) * smoothstep(1.0, 0.8, y), Color(0.6, 0.9, 1.0))

func _glint(c: Vector2, r: float, a: float, col: Color) -> void:
	draw_circle(c, r * 0.9, Color(col, a * 0.16))
	draw_circle(c, r * 0.3, Color(col, a))
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(col, a * 0.7), maxf(1.0, r * 0.12))
	draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(col, a * 0.7), maxf(1.0, r * 0.12))

## Botón pintado: destello al pulsar y una franja de luz que lo recorre cada pocos segundos
func _draw_btn_fx(r: Rect2, id: String) -> void:
	if _press == id and _press_t > 0.0:
		draw_rect(r, Color(1, 1, 1, 0.28 * _press_t / 0.25))
	if id != "play":
		return
	var ph := fmod(t, 3.2) / 0.9
	if ph < 1.0:
		var x := r.position.x - r.size.y + (r.size.x + r.size.y * 2.0) * ph
		var pts := PackedVector2Array()
		var k := r.size.y * 0.55
		for q in [Vector2(x, r.end.y), Vector2(x + k, r.end.y), Vector2(x + k + r.size.y * 0.5, r.position.y), Vector2(x + r.size.y * 0.5, r.position.y)]:
			pts.append(Vector2(clampf(q.x, r.position.x + 4, r.end.x - 4), q.y))
		draw_colored_polygon(pts, Color(1, 1, 1, 0.22 * sin(ph * PI)))

## Selector de dificultad: tapa el «Normal» pintado con el valor elegido
func _draw_diff(r: Rect2) -> void:
	_round(r, Color(0.016, 0.09, 0.235), r.size.y * 0.2)
	var fs := int(r.size.y * 0.66)
	var s := String(DIFFS[story_diff()])
	KitUI.txt(self, Vector2(r.position.x + (r.size.x - KitUI.tw(s, fs, 600)) * 0.5, r.position.y + r.size.y * 0.78), s, fs, KitUI.WHITE)

## Fichas de Creator con los datos reales (tapan las pintadas)
func _draw_chip(r: Rect2, k: String) -> void:
	var col := Color(0.04, 0.07, 0.17, 0.96)
	_round(r, col, r.size.y * 0.3)
	draw_rect(r, Color(0.35, 0.55, 1.0, 0.35), false, 1.5)
	var n := CreatorStore.list().size()
	var s: String = {"maps": "%d %s" % [n, "MAPA" if n == 1 else "MAPAS"], "pieces": "%d PIEZAS" % CreatorCatalog.ITEMS.size(),
		"net": "EN LÍNEA" if _online() else "SIN CONEXIÓN"}.get(k, "")
	var ico: String = {"maps": "people", "pieces": "layers", "net": "globe"}.get(k, "dot")
	var fs := int(r.size.y * 0.42)
	var tw := KitUI.tw(s, fs) + r.size.y * 0.8
	var x := r.position.x + (r.size.x - tw) * 0.5
	CK.icon(self, ico, Vector2(x + r.size.y * 0.3, r.get_center().y), r.size.y * 0.5, KitUI.YEL if k == "pieces" else KitUI.WHITE)
	KitUI.txt(self, Vector2(x + r.size.y * 0.8, r.get_center().y + fs * 0.36), s, fs, KitUI.WHITE)

func _online() -> bool:
	var o := get_node_or_null("/root/Online")
	return o != null and bool(o.get("connected"))

func _round(r: Rect2, col: Color, rad: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)

## ENTRENAMIENTO: no tiene imagen propia; el panel se dibuja con la misma composición
func _draw_train_panel() -> void:
	var k := size.y / 378.0
	var grad := Rect2(0, 0, 420 * k, size.y)
	var cols := PackedColorArray([Color(0.02, 0.05, 0.16, 0.92), Color(0.02, 0.05, 0.16, 0.0), Color(0.02, 0.05, 0.16, 0.0), Color(0.02, 0.05, 0.16, 0.92)])
	draw_polygon(PackedVector2Array([grad.position, Vector2(grad.end.x, 0), Vector2(grad.end.x, size.y), Vector2(0, size.y)]), cols)
	# logo
	KitUI.txt(self, Vector2(20, 30) * k, "PROJECT", int(15 * k), KitUI.WHITE)
	KitUI.txt(self, Vector2(18, 60) * k, "FREERUN", int(30 * k), KitUI.CYAN, int(3 * k))
	# insignia
	var b := Rect2(Vector2(18, 86) * k, Vector2(228, 48) * k)
	var poly := PackedVector2Array([b.position + Vector2(10 * k, 0), Vector2(b.end.x, b.position.y), Vector2(b.end.x - 10 * k, b.end.y), Vector2(b.position.x, b.end.y)])
	draw_colored_polygon(poly, Color("2fbf5a"))
	draw_polyline(poly + PackedVector2Array([poly[0]]), Color("9dffb8"), 2.0 * k, true)
	CK.icon(self, "gamepad", b.position + Vector2(34, 24) * k, 30 * k, KitUI.WHITE)
	KitUI.txt(self, b.position + Vector2(62, 34) * k, "ENTRENAMIENTO", int(22 * k), KitUI.WHITE, int(2 * k))
	var desc := ["Practica sin presión en la isla,", "la Arena FREERUN, el gimnasio", "y los saltos al agua."]
	for i in desc.size():
		KitUI.txt(self, Vector2(30, 168 + i * 18) * k, desc[i], int(14 * k), KitUI.WHITE)
	var feats := [["globe", "Mundo abierto"], ["flag", "Arena FREERUN"], ["clock", "Sin cronómetro"]]
	for i in feats.size():
		var y := (238 + i * 24) * k
		CK.icon(self, feats[i][0], Vector2(40 * k, y - 5 * k), 18 * k, KitUI.YEL)
		KitUI.txt(self, Vector2(58 * k, y), feats[i][1], int(13 * k), KitUI.WHITE)
	var pr := to_screen(Rect2(18, 311, 228, 50))
	var pp := PackedVector2Array([pr.position + Vector2(12 * k, 0), Vector2(pr.end.x, pr.position.y), Vector2(pr.end.x - 12 * k, pr.end.y), Vector2(pr.position.x, pr.end.y)])
	draw_colored_polygon(pp, KitUI.YEL)
	draw_polyline(pp + PackedVector2Array([pp[0]]), Color("fff3a0"), 2.0 * k, true)
	var fs := int(24 * k)
	var s := "ENTRAR"
	var tx := pr.position.x + (pr.size.x - KitUI.tw(s, fs) - 26 * k) * 0.5
	KitUI.txt(self, Vector2(tx, pr.get_center().y + fs * 0.36), s, fs, Color(0.06, 0.06, 0.1))
	CK.icon(self, "chev_r", Vector2(tx + KitUI.tw(s, fs) + 16 * k, pr.get_center().y), 22 * k, Color(0.06, 0.06, 0.1))

## Barra superior: perfil (avatar, nombre, nivel), monedas y gemas, ajustes — con datos reales
func _bar_k() -> float:
	return size.y / 720.0

func _bar_gear() -> Rect2:
	var k := _bar_k()
	return Rect2(size.x - 92 * k, 16 * k, 72 * k, 72 * k)

func _draw_topbar() -> void:
	var k := _bar_k()
	var y := 16 * k
	var h := 72 * k
	var edge := Color(0.2, 0.55, 1.0, 0.85)
	var bg := Color(0.03, 0.07, 0.2, 0.88)
	# ajustes
	var g := _bar_gear()
	_round(g, bg, 14 * k)
	draw_rect(g.grow(-1), Color(edge, 0.5), false, 2.0 * k)
	CK.icon(self, "gear", g.get_center(), 40 * k, KitUI.WHITE)
	# monedas y gemas
	var cw := 360 * k
	var cr := Rect2(g.position.x - 16 * k - cw, y, cw, h)
	_round(cr, bg, 16 * k)
	draw_rect(cr.grow(-1), Color(edge, 0.5), false, 2.0 * k)
	KitUI.coin(self, cr.position + Vector2(40, 36) * k, 20 * k)
	KitUI.txt(self, cr.position + Vector2(70, 47) * k, KitUI.fmt_int(SaveData.coins), int(30 * k), KitUI.WHITE)
	draw_line(cr.position + Vector2(cw * 0.55, 14 * k), cr.position + Vector2(cw * 0.55, h - 14 * k), Color(1, 1, 1, 0.2), 2.0 * k)
	KitUI.gem(self, cr.position + Vector2(cw * 0.55 + 40 * k, 36 * k), 18 * k)
	KitUI.txt(self, cr.position + Vector2(cw * 0.55 + 70 * k, 47 * k), KitUI.fmt_int(SaveData.gems), int(30 * k), KitUI.WHITE)
	# perfil
	var pw := 300 * k
	var pr := Rect2(cr.position.x - 16 * k - pw, y, pw, h)
	_round(pr, bg, 16 * k)
	draw_rect(pr.grow(-1), Color(edge, 0.5), false, 2.0 * k)
	var av := Rect2(pr.position + Vector2(8, 6) * k, Vector2(60, 60) * k)
	if _avatar:
		var ts := _avatar.get_size()
		draw_texture_rect_region(_avatar, av, Rect2(0, ts.y * 0.04, ts.x, ts.x))
	else:
		CK.icon(self, "user", av.get_center(), 40 * k, KitUI.WHITE)
	draw_rect(av, Color(edge, 0.9), false, 2.0 * k)
	var nm := String(Cups.player_name) if String(Cups.player_name) != "" else "ATLETA"
	KitUI.txt(self, pr.position + Vector2(82, 32) * k, CK.clip(nm, int(24 * k), pw - 96 * k), int(24 * k), KitUI.WHITE)
	KitUI.txt(self, pr.position + Vector2(82, 58) * k, "Nivel %d" % int(SaveData.progress.get("level", 1)), int(20 * k), Color(0.75, 0.82, 1.0))

## Paso entre modalidades: flechas a los lados, puntos abajo y «← MENÚ PRINCIPAL»
func _arrow_rect(d: int) -> Rect2:
	if d < 0:
		return Rect2()
	var k := _bar_k()
	var w := 56 * k
	return Rect2(size.x - w - 10 * k, size.y * 0.5 - w * 0.5, w, w)

func _dot_center(i: int) -> Vector2:
	var k := _bar_k()
	var gap := 22 * k
	return Vector2(size.x * 0.62 - (PAGES.size() - 1) * gap * 0.5 + i * gap, size.y - 30 * k)

func _back_rect() -> Rect2:
	var k := _bar_k()
	return Rect2(size.x - 270 * k, size.y - 62 * k, 250 * k, 46 * k)

func _draw_nav() -> void:
	var k := _bar_k()
	var r := _arrow_rect(1)
	_round(r, Color(0.03, 0.07, 0.2, 0.7), r.size.y * 0.5)
	CK.icon(self, "chev_r", r.get_center(), 34 * k, KitUI.WHITE)
	# puntos: una por modalidad
	for i in PAGES.size():
		var on := i == page
		draw_circle(_dot_center(i), (7 if on else 5) * k, KitUI.YEL if on else Color(1, 1, 1, 0.55))
	if String(pg().id) != "creator":
		var b := _back_rect()
		_round(b, Color(0.03, 0.07, 0.2, 0.8), 12 * k)
		CK.icon(self, "back", b.position + Vector2(28, 23) * k, 26 * k, KitUI.WHITE)
		KitUI.txt(self, b.position + Vector2(52, 31) * k, "MENÚ PRINCIPAL", int(20 * k), KitUI.WHITE)
