class_name CreatorUI
extends Control
## FREERUN CREATOR · interfaz.
##
## Estilo: paneles azul marino translúcidos con esquinas redondeadas, amarillo para la acción
## principal, azul eléctrico para la secundaria, Barlow Condensed e iconos vectoriales (CK).
##
## Pantallas (show_screen):
##   home      portada sobre el escenario 3D de muestra: logo, menú de modos, título, ENTRAR
##   maps      MIS MAPAS: portadas reales, estado (publicado · listo · borrador), editar,
##             duplicar, borrar, CREAR NUEVO
##   edit      editor: barra superior (volver, nombre, guardado, deshacer, rehacer, copiar, pegar,
##             eliminar, guardar, PROBAR MAPA, PUBLICAR), biblioteca lateral plegable con miniaturas
##             3D y ficha, panel de propiedades (posición, rotación, tamaño XYZ, acabado, mecanismo)
##             y barra de herramientas; el visor 3D ocupa el resto (gizmo de ejes en CreatorEditor)
##   publish   PUBLICAR MAPA: portada, nombre, descripción, dificultad, etiquetas, autor, público,
##             permitir copias
##   play      HUD del juego + franja de prueba (tiempo, récord, checkpoints, volver al editor) y
##             el resultado al cruzar la meta
##   discover  DESCUBRIR MAPAS: filtros, buscador, tarjetas con portada, favoritos y ficha
##   ranks     CLASIFICACIÓN de un mapa: global, semanal y mis tiempos
## Todo lo que no cae en un botón ni en un panel va al visor (CreatorEditor.handle_input).

const TAGS := ["PARKOUR", "FREERUN", "VELOCIDAD", "PRECISIÓN", "ESCALADA", "OBSTÁCULOS", "TRICKING", "BARRAS", "URBANO", "INDUSTRIAL", "NATURALEZA", "RETO"]
const SORTS := [["popular", "MÁS POPULARES", "flame"], ["recent", "MÁS RECIENTES", "clock"], ["rated", "MEJOR VALORADOS", "star"],
	["played", "MÁS JUGADOS", "eye"], ["fav", "MIS FAVORITOS", "heart"]]
var mode: CreatorMode
var editor: CreatorEditor
var screen := ""
var modal := ""                      # "" · map (ajustes del mapa) · detail (ficha) · result
var lib_open := true
var props_open := true
var lib_cat := "all"
var lib_pick := ""
var maps_filter := "all"
var disc_sort := "popular"
var disc_query := ""
var rank_scope := "global"
var _confirm_delete := ""
var _result := {}
var _online := {}
var _rated := 0
var _pub := {}
var _disc := {"state": "idle", "items": [], "error": ""}
var _ranks := {"state": "idle", "rows": [], "me": null, "total": 0, "error": ""}
var _detail := {}
var _req := 0
var _covers := {}                    # id remoto → textura
var _local_covers := {}              # id local → textura o null
var _thumbs := {}
var _widgets: Array = []
var _rects := {}                     # paneles dibujados que no pasan toques al visor
var _scrolls := {}                   # clave → desplazamiento guardado entre reconstrucciones
var _toast := ""
var _toast_col := Color.WHITE
var _toast_t := 0.0
var _top: Control
var _preview: CreatorPreview         # vista 3D de la pieza elegida (se dibuja solo al cambiar)
var _stick: CK.Stick
var _fld := "px"                     # campo activo del panel de propiedades
var _num := ""                       # lo escrito en el teclado numérico
var _cells: Array = []
var _tool_seps: Array = []
var _sheet_tab := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for t in CreatorCatalog.ITEMS:
		var p := "res://assets/ui/creator/%s.png" % t
		if ResourceLoader.exists(p):
			_thumbs[t] = load(p)
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.draw.connect(_draw_top)
	add_child(_top)

func k() -> float:
	return clampf(minf(size.y / 720.0, size.x / 1280.0), 0.6, 2.4)

## Compatibilidad: escala usada por pruebas antiguas
func f() -> float:
	return k()

func attach_editor(e: CreatorEditor) -> void:
	editor = e
	if not e.selection_changed.is_connected(_on_sel):
		e.selection_changed.connect(_on_sel)
		e.changed.connect(_rebuild)
		e.link_tapped.connect(_on_link_tap)

func _on_sel() -> void:
	if editor and not editor.sel.is_empty():
		props_open = true
	_rebuild()

func show_screen(s: String) -> void:
	screen = s
	modal = ""
	_result = {}
	_online = {}
	_confirm_delete = ""
	visible = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE if s == "play" else Control.MOUSE_FILTER_STOP
	if s == "maps":
		_local_covers.clear()
	if s == "publish":
		_pub_init()
	_rebuild()
	if s == "discover":
		_load_discover()
	if s == "ranks":
		_load_ranks()

func toast(msg: String, col := CK.YEL) -> void:
	_toast = msg
	_toast_col = col
	_toast_t = 2.8

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and screen != "":
		_rebuild()

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt
		_top.queue_redraw()
	if screen == "edit" and editor and is_instance_valid(_stick) and _stick.value != Vector2.ZERO:
		editor.pan(-_stick.value * 620.0 * dt)
	if screen in ["edit", "play", "home"]:
		queue_redraw()

# ================================================================== piezas de construcción

func _clear() -> void:
	for key in _scrolls.keys():
		var sc = _scrolls[key]
		if sc is CK.Scroll and is_instance_valid(sc):
			_scrolls[key] = (sc as CK.Scroll).off
	for w in _widgets:
		if is_instance_valid(w):
			w.queue_free()
	_widgets.clear()
	_rects.clear()

func _own(w: Control, parent: Control) -> void:
	parent.add_child(w)
	if parent == self:
		_widgets.append(w)

func _b(label: String, ico: String, style: String, r: Rect2, cb: Callable, parent: Control = self, fs := 0) -> CK.B:
	var b := CK.B.new(label, ico, style)
	b.k = k()
	b.position = r.position
	b.size = r.size
	b.font_size = fs if fs > 0 else int(clampf(r.size.y * 0.38, 12.0, 26.0 * k()))
	b.pressed.connect(cb)
	_own(b, parent)
	return b

## Botón de barra: icono arriba y texto pequeño debajo
func _tb(sub: String, ico: String, r: Rect2, cb: Callable, on := false, enabled := true, parent: Control = self) -> CK.B:
	var b := _b("", ico, "nav", r, cb, parent, int(16 * k()))
	b.sub = sub
	b.on = on
	b.enabled = enabled
	return b

func _card(r: Rect2, painter: Callable, cb: Callable, parent: Control = self, data = null) -> CK.Card:
	var c := CK.Card.new()
	c.k = k()
	c.position = r.position
	c.size = r.size
	c.painter = painter
	c.data = data
	if cb.is_valid():
		c.pressed.connect(cb)
	else:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_own(c, parent)
	return c

func _scroll(key: String, r: Rect2) -> CK.Scroll:
	var sc := CK.Scroll.new()
	sc.position = r.position
	sc.size = r.size
	_own(sc, self)
	var prev = _scrolls.get(key, 0.0)
	sc.set_meta("restore", float(prev) if typeof(prev) == TYPE_FLOAT else 0.0)
	_scrolls[key] = sc
	return sc

func _scroll_done(sc: CK.Scroll, h: float) -> void:
	sc.content_h = h
	sc.content.size = Vector2(sc.size.x, h)
	sc.scroll_to(float(sc.get_meta("restore", 0.0)))

func _field(r: Rect2, text: String, ph: String, maxlen: int, multi := false, parent: Control = self) -> Control:
	var K := k()
	var e: Control
	if multi:
		var te := TextEdit.new()
		te.text = text
		te.placeholder_text = ph
		te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		e = te
	else:
		var le := LineEdit.new()
		le.text = text
		le.placeholder_text = ph
		le.max_length = maxlen
		e = le
	e.position = r.position
	e.size = r.size
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = CK.NAVY_DEEP
		sb.border_color = CK.YEL if st == "focus" else CK.EDGE
		sb.set_border_width_all(maxi(1, int(1.5 * K)))
		sb.set_corner_radius_all(int(10 * K))
		sb.content_margin_left = 14 * K
		sb.content_margin_right = 14 * K
		sb.content_margin_top = 8 * K
		sb.content_margin_bottom = 8 * K
		e.add_theme_stylebox_override(st, sb)
	e.add_theme_font_override("font", CK.font(600))
	e.add_theme_font_size_override("font_size", int(20 * K))
	e.add_theme_color_override("font_color", CK.WHITE)
	e.add_theme_color_override("font_placeholder_color", CK.DIM)
	e.add_theme_color_override("caret_color", CK.YEL)
	_own(e, parent)
	return e

## Capa a pantalla completa que oscurece lo de debajo y se traga los toques (ventanas)
func _layer(painter: Callable, close_cb := Callable()) -> CK.Card:
	var c := _card(Rect2(Vector2.ZERO, size), painter, close_cb)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	return c

func _rebuild() -> void:
	if not is_inside_tree():
		return
	if editor and is_instance_valid(editor):
		editor.end_live()
	_clear()
	match screen:
		"home": _build_home()
		"maps": _build_maps()
		"edit": _build_edit()
		"publish": _build_publish()
		"play": _build_play()
		"discover": _build_discover()
		"ranks": _build_ranks()
	match modal:
		"new": _build_new()
		"map": _build_map_sheet()
		"detail": _build_detail()
		"result": _build_result()
	move_child(_top, -1)
	queue_redraw()

# ================================================================== portada

const MENU := [["MODO HISTORIA", "flag", "story"], ["COMPETITIVO", "trophy", "comp"], ["DESAFÍOS", "flame", "challenges"],
	["ENTRENAMIENTO", "gamepad", "train"], ["FREERUN CREATOR", "cube", ""]]

func _go_menu(target: String, stay := false) -> void:
	if stay:
		return
	var g := mode.game
	mode.exit_to_menu()
	var mm = g.ui.get_node_or_null("MainMenu")
	if mm and target != "":
		mm._go(target)

func _build_home() -> void:
	var K := k()
	var y := 176.0 * K
	for e in MENU:
		var target: String = e[2]
		var active := target == ""
		_card(Rect2(28 * K, y, 262 * K, 52 * K), func(c: CK.Card, pt: float):
			var r := Rect2(Vector2.ZERO, c.size)
			if active:
				CK.panel(c, r, K, CK.YEL, Color(1, 0.95, 0.6, 0.7), 10, true)
			else:
				CK.panel(c, r, K, Color(CK.NAVY, 0.55 + 0.3 * pt), Color(1, 1, 1, 0.08), 10, false)
			var fg := Color(0.05, 0.06, 0.1) if active else CK.WHITE
			CK.icon(c, String(e[1]), Vector2(30 * K, r.size.y * 0.5), 24 * K, fg if active else CK.GREY)
			CK.text_in(c, Rect2(58 * K, 0, r.size.x - 70 * K, r.size.y), String(e[0]), int(20 * K), fg, HORIZONTAL_ALIGNMENT_LEFT, 800)
			CK.icon(c, "chev_r", Vector2(r.size.x - 22 * K, r.size.y * 0.5), 18 * K, fg if active else Color(0, 0, 0, 0)),
			func(): _go_menu(target, active))
		y += 60 * K
	_b("MENÚ PRINCIPAL", "back", "ghost", Rect2(28 * K, y + 10 * K, 220 * K, 44 * K), func(): _go_menu(""), self, int(17 * K))
	var x0 := 350 * K
	var by := size.y * 0.30 + 290 * K
	_b("ENTRAR", "chev_r", "pri", Rect2(x0, by, 230 * K, 64 * K), func(): mode.enter_maps(), self, int(28 * K))
	_b("DESCUBRIR MAPAS", "globe", "sec", Rect2(x0 + 246 * K, by, 250 * K, 64 * K), func(): mode.enter_discover(), self, int(22 * K))

func _draw_home() -> void:
	var K := k()
	var W := size.x
	var H := size.y
	CK.hgrad(self, Rect2(0, 0, W * 0.62, H), Color(0.02, 0.04, 0.10, 0.92), Color(0.02, 0.04, 0.10, 0.0))
	CK.vgrad(self, Rect2(0, H * 0.7, W, H * 0.3), Color(0.02, 0.04, 0.10, 0.0), Color(0.02, 0.04, 0.10, 0.75))
	CK.vgrad(self, Rect2(0, 0, W, 120 * K), Color(0.02, 0.04, 0.10, 0.7), Color(0.02, 0.04, 0.10, 0.0))
	# logo
	CK.text(self, Vector2(32 * K, 58 * K), "P R O J E C T", int(17 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	CK.title(self, Vector2(28 * K, 112 * K), "FREERUN", int(58 * K), CK.YEL, int(5 * K))
	draw_rect(Rect2(32 * K, 126 * K, 64 * K, 4 * K), CK.BLUE)
	# título
	var x0 := 350 * K
	var y0 := H * 0.30
	CK.badge(self, Vector2(x0, y0), "NUEVO MODO", int(15 * K), CK.BLUE, CK.WHITE, K)
	CK.title(self, Vector2(x0 - 4 * K, y0 + 96 * K), "FREERUN", int(92 * K), CK.WHITE, int(6 * K))
	CK.title(self, Vector2(x0 - 4 * K, y0 + 178 * K), "CREATOR", int(92 * K), CK.YEL, int(6 * K))
	CK.text(self, Vector2(x0, y0 + 218 * K), "CREA  ·  JUEGA  ·  COMPARTE", int(26 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	draw_multiline_string(CK.font(500), Vector2(x0, y0 + 252 * K), "Construye tus propios circuitos de parkour, pruébalos con tu atleta y publícalos para que la comunidad compita en ellos.",
		HORIZONTAL_ALIGNMENT_LEFT, 520 * K, int(19 * K), 3, Color(CK.WHITE, 0.82))
	# datos reales
	var n := CreatorStore.list().size()
	var chips := ["%d %s" % [n, "MAPA" if n == 1 else "MAPAS"], "%d PIEZAS" % CreatorCatalog.ITEMS.size(), "ONLINE" if _online_on() else "SIN CONEXIÓN"]
	var cx := x0
	for i in chips.size():
		cx += CK.badge(self, Vector2(cx, size.y * 0.30 + 372 * K), chips[i], int(14 * K), CK.NAVY_SOFT, CK.GREEN if i == 2 and _online_on() else CK.GREY, K) + 8 * K
	CK.text(self, Vector2(0, H - 18 * K), "ESCENARIO CONSTRUIDO CON PIEZAS DEL EDITOR   ", int(13 * K), Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, W - 20 * K, 600)

func _online_on() -> bool:
	var o := get_node_or_null("/root/Online")
	return o != null and bool(o.enabled)

# ================================================================== cabecera de las pantallas de comunidad

func _build_header(title: String) -> void:
	var K := k()
	_b("", "back", "nav", Rect2(20 * K, 14 * K, 48 * K, 48 * K), func(): mode.enter_home())
	var tabs := [["maps", "MIS MAPAS", "folder"], ["discover", "DESCUBRIR", "globe"]]
	var tw := 190.0 * K
	var x := size.x * 0.5 - tw - 6 * K
	for t in tabs:
		var id: String = t[0]
		var b := _b(String(t[1]), String(t[2]), "nav", Rect2(x, 14 * K, tw, 48 * K), func(): _nav(id), self, int(19 * K))
		b.on = screen == id
		x += tw + 12 * K
	_rects["head"] = Rect2(0, 0, size.x, 76 * K)
	set_meta("title", title)

func _nav(id: String) -> void:
	if id == "maps":
		mode.enter_maps()
	else:
		mode.enter_discover()

func _draw_header() -> void:
	var K := k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.08, 0.80))
	CK.vgrad(self, Rect2(0, 0, size.x, 76 * K), Color(0.02, 0.03, 0.07, 0.98), Color(0.04, 0.06, 0.12, 0.92))
	draw_rect(Rect2(0, 76 * K, size.x, 2 * K), Color(CK.YEL, 0.85))
	CK.title(self, Vector2(84 * K, 50 * K), String(get_meta("title", "")), int(30 * K), CK.WHITE, int(3 * K))
	# jugador
	var nm := Cups.player_name if Cups.player_name != "" else "JUGADOR"
	var w := CK.tw(nm, int(18 * K), 700) + 96 * K
	var r := Rect2(size.x - w - 20 * K, 16 * K, w, 44 * K)
	CK.panel(self, r, K, CK.NAVY_SOFT, CK.EDGE, 22, false)
	draw_circle(r.position + Vector2(22 * K, 22 * K), 15 * K, CK.BLUE)
	CK.icon(self, "user", r.position + Vector2(22 * K, 22 * K), 18 * K, CK.WHITE)
	CK.text_in(self, Rect2(r.position.x + 44 * K, r.position.y, w, r.size.y), nm, int(18 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	draw_circle(Vector2(r.end.x - 16 * K, r.get_center().y), 5 * K, CK.GREEN if _online_on() else CK.DIM)

# ================================================================== mis mapas

func _status_of(e: Dictionary) -> String:
	if String(e.get("published", "")) != "":
		return "pub"
	if bool(e.get("verified", false)):
		return "ready"
	return "draft"

func _local_cover(id: String) -> Texture2D:
	if not _local_covers.has(id):
		_local_covers[id] = CreatorStore.cover(id)
	return _local_covers[id]

func _build_maps() -> void:
	var K := k()
	_build_header("MIS MAPAS")
	var all := CreatorStore.list()
	var counts := {"all": all.size(), "pub": 0, "ready": 0, "draft": 0}
	for e in all:
		counts[_status_of(e)] += 1
	var x := 28 * K
	for fl in [["all", "TODOS"], ["pub", "PUBLICADOS"], ["ready", "LISTOS"], ["draft", "BORRADORES"]]:
		var id: String = fl[0]
		var lbl := "%s  %d" % [fl[1], counts[id]]
		var w := CK.tw(lbl, int(17 * K), 700) + 36 * K
		var b := _b(lbl, "", "chip", Rect2(x, 96 * K, w, 40 * K), func():
			maps_filter = id
			_rebuild(), self, int(17 * K))
		b.on = maps_filter == id
		x += w + 10 * K
	_b("CREAR NUEVO", "plus", "pri", Rect2(size.x - 248 * K, 90 * K, 220 * K, 52 * K), func(): _ask_new(), self, int(22 * K))
	var items: Array = all.filter(func(e): return maps_filter == "all" or _status_of(e) == maps_filter)
	var area := Rect2(20 * K, 156 * K, size.x - 40 * K, size.y - 160 * K)
	var sc := _scroll("maps", area)
	var cols := maxi(2, int(area.size.x / (330 * K)))
	var gap := 18 * K
	var cw := (area.size.x - 16 * K - gap * (cols - 1)) / cols
	var cover_h := (cw - 16 * K) * 9.0 / 16.0
	var ch := cover_h + 140 * K
	var slots: Array = [null]
	slots.append_array(items)
	for i in slots.size():
		var r := Rect2(8 * K + (i % cols) * (cw + gap), 8 * K + (i / cols) * (ch + gap), cw, ch)
		if slots[i] == null:
			_card(r, func(c: CK.Card, pt: float):
				var rr := Rect2(Vector2.ZERO, c.size)
				CK.panel(c, rr, K, Color(CK.YEL, 0.08 + 0.1 * pt), Color(CK.YEL, 0.7), 14, false)
				var dash := 14.0 * K
				var x2 := 0.0
				while x2 < rr.size.x - 20 * K:
					c.draw_line(Vector2(10 * K + x2, 10 * K), Vector2(10 * K + x2 + dash * 0.6, 10 * K), Color(CK.YEL, 0.5), 2 * K)
					c.draw_line(Vector2(10 * K + x2, rr.size.y - 10 * K), Vector2(10 * K + x2 + dash * 0.6, rr.size.y - 10 * K), Color(CK.YEL, 0.5), 2 * K)
					x2 += dash
				c.draw_circle(rr.get_center() - Vector2(0, 26 * K), 40 * K, CK.YEL)
				CK.icon(c, "plus", rr.get_center() - Vector2(0, 26 * K), 40 * K, Color(0.05, 0.06, 0.1))
				CK.text(c, Vector2(0, rr.get_center().y + 54 * K), "CREAR NUEVO MAPA", int(24 * K), CK.YEL, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 800)
				CK.text(c, Vector2(0, rr.get_center().y + 80 * K), "Empieza con la salida y la meta colocadas", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 500),
				func(): _ask_new(), sc.content)
			continue
		var e: Dictionary = slots[i]
		var mid := String(e.id)
		_card(r, func(c: CK.Card, pt: float): _paint_map_card(c, pt, e, cover_h), func(): mode.open_id(mid), sc.content)
		var by := r.end.y - 54 * K
		_b("EDITAR", "pencil", "pri", Rect2(r.position.x + 12 * K, by, r.size.x - 24 * K - 2 * 54 * K, 44 * K), func(): mode.open_id(mid), sc.content, int(19 * K))
		_b("", "dup", "nav", Rect2(r.end.x - 12 * K - 98 * K, by, 44 * K, 44 * K), func():
			var nid := CreatorStore.duplicate_project(mid)
			toast("Mapa duplicado" if nid != "" else "No se pudo duplicar", CK.GREEN if nid != "" else CK.RED)
			_local_covers.clear()
			_rebuild(), sc.content)
		var del := _b("", "trash", "danger" if _confirm_delete == mid else "nav", Rect2(r.end.x - 12 * K - 44 * K, by, 44 * K, 44 * K), func():
			if _confirm_delete == mid:
				CreatorStore.delete(mid)
				_confirm_delete = ""
				toast("Mapa eliminado", CK.ORANGE)
			else:
				_confirm_delete = mid
				toast("Pulsa otra vez la papelera para eliminar «%s»" % String(e.name), CK.ORANGE)
			_rebuild(), sc.content)
		del.set_meta("id", mid)
	var rows := ceili(slots.size() / float(cols))
	_scroll_done(sc, 16 * K + rows * (ch + gap))

func _paint_map_card(c: CK.Card, pt: float, e: Dictionary, cover_h: float) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	CK.panel(c, r, K, CK.NAVY.lightened(0.05 * pt), CK.EDGE, 14, true)
	var cr := Rect2(8 * K, 8 * K, r.size.x - 16 * K, cover_h)
	var tex := _local_cover(String(e.id))
	if tex:
		CK.cover_tex(c, tex, cr)
	else:
		CK.placeholder(c, cr, K, "cube")
	CK.vgrad(c, Rect2(cr.position.x, cr.end.y - cover_h * 0.4, cr.size.x, cover_h * 0.4), Color(0, 0, 0, 0), Color(0.02, 0.03, 0.08, 0.7))
	var st := _status_of(e)
	var bl: String = {"pub": "PUBLICADO", "ready": "LISTO", "draft": "BORRADOR"}[st]
	var bc: Color = {"pub": CK.GREEN, "ready": CK.BLUE, "draft": Color(0.55, 0.6, 0.7)}[st]
	CK.badge(c, cr.position + Vector2(8, 8) * K, bl, int(13 * K), bc, CK.WHITE if st != "pub" else Color(0.03, 0.08, 0.05), K)
	var d := int(e.get("diff", 2))
	var dw := CK.tw(CK.diff_name(d), int(13 * K), 800) + 14 * K
	CK.badge(c, Vector2(cr.end.x - dw - 8 * K, cr.position.y + 8 * K), CK.diff_name(d), int(13 * K), CK.diff_color(d), Color(0.03, 0.04, 0.08), K)
	CK.text(c, Vector2(16 * K, cr.end.y + 32 * K), CK.clip(String(e.name).to_upper(), int(23 * K), r.size.x - 32 * K, 800), int(23 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var meta := "%d PIEZAS   ·   MODIFICADO %s" % [int(e.get("objs", 0)), CK.ago(int(e.get("updated", 0))).to_upper()]
	CK.icon(c, "clock", Vector2(23 * K, cr.end.y + 52 * K), 15 * K, CK.GREY)
	CK.text(c, Vector2(36 * K, cr.end.y + 58 * K), CK.clip(meta, int(14 * K), r.size.x - 50 * K, 600), int(14 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)

func _draw_maps() -> void:
	_draw_header()
	if CreatorStore.list().is_empty():
		var K := k()
		CK.text(self, Vector2(0, size.y - 60 * K), "Aún no tienes mapas: crea el primero y empieza a construir.", int(18 * K), CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, size.x, 500)

# ================================================================== editor

## Pantallas estrechas (16:9, móviles pequeños): solo cabe un panel lateral abierto a la vez
func _compact() -> bool:
	return size.x / k() < 1400.0

func _build_edit() -> void:
	if editor == null:
		return
	var K := k()
	var has := not editor.sel.is_empty()
	if _compact() and has and props_open and lib_open:
		lib_open = false
	var free := _view_rect()
	free.size.y -= 86 * K                 # la barra de herramientas tapa la franja inferior
	editor.view_rect = free
	_build_top()
	if editor.link_from >= 0:
		_build_link()
		return
	if lib_open:
		_build_lib()
	else:
		_side_tab("lib_tab", Rect2(10 * K, 84 * K, 74 * K, 84 * K), "layers", "PIEZAS", func():
			lib_open = true
			if _compact():
				props_open = false
			_rebuild())
	if has:
		if props_open:
			_build_props()
		else:
			_side_tab("props_tab", Rect2(size.x - 84 * K, 84 * K, 74 * K, 84 * K), "gear", "PROPIED.", func():
				props_open = true
				if _compact():
					lib_open = false
				_rebuild())
	_build_toolbar()
	if modal == "num":
		_build_numpad()

## Conectar: la escena queda libre y cada toque une o separa una pieza del emisor
func _build_link() -> void:
	var K := k()
	var r := Rect2(size.x * 0.5 - 420 * K, size.y - 96 * K, 840 * K, 82 * K)
	_rects["linkbar"] = r
	_b("LISTO", "check", "pri", Rect2(r.end.x - 166 * K, r.position.y + 12 * K, 154 * K, 58 * K), func(): editor.end_link(), self, int(24 * K))
	_side_tools(size.x - 10 * K, r.position.y - 12 * K, false)
	_add_stick(Vector2(20 * K, size.y - 232 * K))

func _draw_link_bar() -> void:
	var K := k()
	var r: Rect2 = _rects.get("linkbar", Rect2())
	if r.size == Vector2.ZERO:
		return
	var o := editor.obj(editor.link_from)
	if o.is_empty():
		return
	CK.glass(self, r, K, 18.0, Color(CK.YEL, 0.7))
	CK.fit_tex(self, _thumbs.get(String(o.t)), Rect2(r.position + Vector2(10, 6) * K, Vector2(70, 70) * K))
	var n := CreatorMap.outs(o).size()
	CK.text(self, r.position + Vector2(92, 34) * K, "TOCA LAS PIEZAS QUE DEBE ENCENDER", int(23 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.text(self, r.position + Vector2(92, 60) * K, "%s  ·  %d de %d conexiones  ·  toca otra vez para quitarla" % [String(CreatorCatalog.info(String(o.t)).name), n, CreatorParts.MAX_OUT], int(18 * K), CK.YEL if n > 0 else CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)

func _on_link_tap(err: String, id: int) -> void:
	if err != "":
		toast(err, CK.ORANGE)
	else:
		var nm := String(CreatorCatalog.info(String(editor.obj(id).t)).name)
		toast(("Conectado: %s" if id in CreatorMap.outs(editor.obj(editor.link_from)) else "Desconectado: %s") % nm, CK.GREEN)
	_rebuild()

func _ask_new() -> void:
	modal = "new"
	_rebuild()

## Elegir punto de partida: explanada vacía o el parque de ejemplo para modificarlo
func _build_new() -> void:
	var K := k()
	var close := func():
		modal = ""
		_rebuild()
	var r := Rect2(size * 0.5 - Vector2(410, 235) * K, Vector2(820, 470) * K)
	_layer(func(c: CK.Card, _pt: float):
		c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.05, 0.72))
		CK.glass(c, r, K, 18.0, Color(0.6, 0.75, 1.0, 0.35), 0.99)
		CK.text(c, r.position + Vector2(28, 52) * K, "NUEVO MAPA", int(36 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		CK.text(c, r.position + Vector2(28, 80) * K, "Elige cómo quieres empezar", int(20 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600), close)
	_b("", "close", "nav", Rect2(r.end.x - 70 * K, r.position.y + 16 * K, 54 * K, 54 * K), close)
	var opts := [[false, "EXPLANADA VACÍA", "Solo la salida y la meta", ["start", "platform", "finish"]],
		[true, "PARQUE DE EJEMPLO", "Circuito montado: cámbialo a tu gusto", ["block", "container", "stairs"]]]
	for i in 2:
		var o: Array = opts[i]
		var cr := Rect2(r.position + Vector2(28 + i * 390, 100) * K, Vector2(374, 340) * K)
		_card(cr, func(c: CK.Card, pt: float):
			var rr := Rect2(Vector2.ZERO, c.size)
			CK.rgrad(c, rr, 16 * K, Color(0.47, 0.56, 0.7).lightened(0.1 * pt), Color(0.08, 0.12, 0.21))
			var ts: Array = o[3]
			for j: int in [0, 2, 1]:
				var w := (190.0 if j == 1 else 150.0) * K
				CK.fit_tex(c, _thumbs.get(ts[j]), Rect2(rr.size.x * (0.22 + 0.28 * j) - w * 0.5, 125 * K - w * 0.5 + (20 * K if j == 1 else 0.0), w, w))
			CK.panel(c, rr, K, Color(0, 0, 0, 0), CK.YEL if o[0] else Color(0.7, 0.85, 1.0, 0.4), 16, false)
			CK.text(c, Vector2(0, rr.size.y - 66 * K), String(o[1]), int(28 * K), CK.YEL if o[0] else CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 800)
			CK.text(c, Vector2(0, rr.size.y - 34 * K), String(o[2]), int(19 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 600),
			func():
				modal = ""
				mode.new_project(bool(o[0])))

func _side_tab(key: String, r: Rect2, ico: String, txt: String, cb: Callable) -> void:
	_rects[key] = r
	var b := _tb(txt, ico, r, cb)
	b.radius = 14.0

## Fila superior: grupos flotantes sobre la escena (sin barra negra de lado a lado)
func _build_top() -> void:
	var K := k()
	var y := 10.0 * K
	var h := 62.0 * K
	var x := 10.0 * K
	_rects["top_a"] = Rect2(x, y, 0, h)
	_b("", "back", "nav", Rect2(x, y, 60 * K, h), func(): mode.exit_to_projects()).radius = 14.0
	x += 68 * K
	# nombre del mapa (abre sus ajustes) con el estado de guardado
	var nm := String(mode.map.name)
	var saved := not editor.dirty
	var nw := clampf(CK.tw(nm, int(24 * K), 800) + 74 * K, 200 * K, (230 if _compact() else 300) * K)
	_card(Rect2(x, y, nw, h), func(c: CK.Card, pt: float):
		var r := Rect2(Vector2.ZERO, c.size)
		CK.glass(c, r, K, 14.0)
		if pt > 0.0:
			CK.panel(c, r, K, Color(1, 1, 1, 0.08 * pt), Color(0, 0, 0, 0), 14, false)
		CK.text(c, Vector2(16 * K, 30 * K), CK.clip(nm, int(24 * K), r.size.x - 62 * K, 800), int(24 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		var col := CK.GREEN if saved else CK.ORANGE
		CK.icon(c, "check_c" if saved else "dot", Vector2(24 * K, 45 * K), 16 * K, col)
		CK.text(c, Vector2(37 * K, 51 * K), ("Guardado" if saved else "Sin guardar") + "  ·  %d piezas" % mode.map.objs.size(), int(16 * K), col, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		CK.icon(c, "pencil", Vector2(r.size.x - 26 * K, r.size.y * 0.5), 22 * K, CK.YEL),
		func():
			modal = "map"
			_rebuild())
	x += nw + 8 * K
	_rects["top_a"] = Rect2(10 * K, y, x - 18 * K, h)
	# salidas: ajustes · guardar · PROBAR · PUBLICAR
	var rx := size.x - 10 * K
	var small := _compact()
	for e in [["PUBLICAR", "rocket", "pri", 142.0 if small else 168.0, func(): _go_publish()], ["PROBAR" if small else "PROBAR MAPA", "gamepad", "sec", 134.0 if small else 196.0, func(): _try_play()]]:
		rx -= float(e[3]) * K
		_b(String(e[0]), String(e[1]), String(e[2]), Rect2(rx, y, float(e[3]) * K, h), e[4], self, int((21 if small else 24) * K)).radius = 14.0
		rx -= 8 * K
	rx -= 140 * K
	var gr := Rect2(rx, y, 140 * K, h)
	_rects["top_c"] = Rect2(rx, y, size.x - 10 * K - rx, h)
	_rects["g_save"] = gr
	_group([["AJUSTES", "gear", func():
			modal = "map"
			_rebuild(), true],
		["GUARDAR", "save", func(): _save(), true]], gr)
	# edición, centrada en el hueco
	var acts := [["DESHACER", "undo", func(): editor.undo(), not editor.undo_stack.is_empty()],
		["REHACER", "redo", func(): editor.redo(), not editor.redo_stack.is_empty()],
		["COPIAR", "copy", func():
			editor.copy_sel()
			toast("Copiado: %d %s" % [editor.sel.size(), "pieza" if editor.sel.size() == 1 else "piezas"], CK.CYAN)
			_rebuild(), not editor.sel.is_empty()],
		["PEGAR", "paste", func(): editor.paste(), not editor.clipboard.is_empty()]]
	var aw := acts.size() * 70.0 * K
	var ax := clampf((x + rx - 8 * K - aw) * 0.5, x, maxf(rx - 8 * K - aw, x))
	_rects["g_edit"] = Rect2(ax, y, aw, h)
	_group(acts, _rects["g_edit"])

## Botones iguales dentro de un grupo flotante
func _group(items: Array, r: Rect2) -> void:
	var K := k()
	var w := r.size.x / items.size()
	for i in items.size():
		var e: Array = items[i]
		var b := _tb(String(e[0]), String(e[1]), Rect2(r.position.x + i * w + 2 * K, r.position.y + 2 * K, w - 4 * K, r.size.y - 4 * K), e[2], false, bool(e[3]))
		b.style = "ghost"

func _lib_w() -> float:
	return (380.0 if _compact() else 462.0) * k()

const PROPS_W := 286.0

func _view_rect() -> Rect2:
	var K := k()
	if editor != null and editor.link_from >= 0:
		return Rect2(10 * K, 80 * K, size.x - 20 * K, size.y - 80 * K)
	var has := editor != null and not editor.sel.is_empty()
	var l := (_lib_w() + 18 * K) if lib_open else 92 * K
	var r := size.x - ((PROPS_W + 18) * K if has and props_open else (92 * K if has else 10 * K))
	return Rect2(l, 80 * K, r - l, size.y - 80 * K)

const TOOLS := [["SELECCIÓN", "cursor", "select", "Toca una pieza para elegirla · arrastra para girar la vista"],
	["MOVER", "move", "move", "Arrastra una flecha para mover en su eje, o la pieza para deslizarla"],
	["ROTAR", "rotate", "rotate", "Arrastra el anillo para girar de 15 en 15 grados"],
	["ESCALAR", "scale", "scale", "Arrastra el cubo de cada eje para cambiar el tamaño"],
	["ALTURA", "height", "height", "Arrastra la flecha verde para subir o bajar"]]

func _build_toolbar() -> void:
	var K := k()
	var has := not editor.sel.is_empty()
	var vr := _view_rect()
	var items: Array = []
	for t in TOOLS:
		var id: String = t[2]
		var tip: String = t[3]
		items.append([t[0], t[1], func():
			editor.tool = id
			editor.scale_axis = "all"
			toast(tip, CK.CYAN)
			_rebuild(), true, editor.tool == id])
	items.append(null)
	if has:
		var grouped := editor.sel_grouped()
		items.append(["DUPLICAR", "dup", func(): editor.duplicate_sel(), true, false])
		items.append(["DESAGRUPAR" if grouped else "AGRUPAR", "ungroup" if grouped else "group", func(): _toggle_group(), editor.sel.size() > 1 or grouped, false])
		items.append(["ELIMINAR", "trash", func(): editor.delete_sel(), true, false])
		items.append(null)
	items.append([_grid_txt(), "grid", func():
		editor.cycle_grid()
		toast("Ajuste a la cuadrícula: %s" % _grid_txt().to_lower(), CK.CYAN)
		_rebuild(), true, editor.grid_step() > 0.0])
	var nb := 0
	var sep := 0
	for it in items:
		if it == null:
			sep += 1
		else:
			nb += 1
	var bw := minf(76.0 * K, (vr.size.x - 24 * K - sep * 14 * K) / nb - 4 * K)
	var w := nb * (bw + 4 * K) + sep * 14 * K + 12 * K
	var bh := 76.0 * K
	var y := size.y - bh - 10 * K
	var x := clampf(vr.get_center().x - w * 0.5, vr.position.x + 4 * K, maxf(vr.end.x - w - 4 * K, vr.position.x + 4 * K))
	_rects["toolbar"] = Rect2(x, y, w, bh)
	_tool_seps.clear()
	x += 8 * K
	for it in items:
		if it == null:
			_tool_seps.append(x + 5 * K)
			x += 14 * K
			continue
		var b := _tb(String(it[0]), String(it[1]), Rect2(x, y + 6 * K, bw, bh - 12 * K), it[2], bool(it[4]), bool(it[3]))
		b.style = "tool"
		b.set_meta("act", String(it[1]))
		x += bw + 4 * K
	# ayudas de selección, a la derecha del visor
	_side_tools(vr.end.x, y - 12 * K, has)
	# palanca para recorrer el mapa
	_add_stick(Vector2(vr.position.x + 10 * K, y - 136 * K))

const VIEWS := {"free": ["LIBRE", "eye"], "top": ["AÉREA", "layers"], "player": ["JUGADOR", "park"]}

## Columna de ayudas: selección, vista y probar desde aquí
func _side_tools(x_end: float, bottom: float, has: bool) -> void:
	var K := k()
	var side: Array = [["MULTI", "multi", func():
		editor.multi = not editor.multi
		toast("Selección múltiple: toca varias piezas" if editor.multi else "Selección simple", CK.CYAN)
		_rebuild(), editor.multi]]
	if has:
		side.append(["SOLTAR", "drop", func(): editor.drop_sel(), false])
		side.append(["CENTRAR", "focus", func(): editor.focus_selection(), false])
	if editor.link_from >= 0:
		side.clear()
	var vw: Array = VIEWS[editor.view]
	side.append([vw[0], vw[1], func():
		editor.cycle_view()
		toast({"free": "Vista libre", "top": "Vista aérea: el mapa desde arriba", "player": "Vista del jugador: anda con la palanca y arrastra para mirar"}[editor.view], CK.CYAN)
		_rebuild(), editor.view != "free"])
	if has:
		side.append(["DESDE AQUÍ", "play", func(): _try_play(true), false])
	var sy := bottom
	for e in side:
		sy -= 66 * K
		var b2 := _tb(String(e[0]), String(e[1]), Rect2(x_end - 82 * K, sy, 76 * K, 60 * K), e[2], bool(e[3]))
		b2.set_meta("act", String(e[1]))
		b2.radius = 16.0

func _add_stick(pos: Vector2) -> void:
	var K := k()
	_stick = CK.Stick.new()
	_stick.k = K
	_stick.size = Vector2(124, 124) * K
	_stick.position = pos
	_own(_stick, self)

func _toggle_group() -> void:
	if editor.sel_grouped():
		editor.ungroup_sel()
	else:
		editor.group_sel()

func _grid_txt() -> String:
	var g := editor.grid_step()
	return "LIBRE" if g <= 0.0 else "%s m" % _m(g)

func _save() -> void:
	var ok := mode.save_now()
	toast("Mapa guardado" if ok else "No se pudo guardar", CK.GREEN if ok else CK.RED)
	_rebuild()

## here: empieza en la pieza elegida en vez de en la salida
func _try_play(here := false) -> void:
	var errs := CreatorMap.validate(mode.map)
	if not errs.is_empty():
		toast(String(errs[0]), CK.RED)
		return
	if here:
		mode.start_play(true, editor.test_spot())
		return
	if editor.world.funcs("start").is_empty():
		toast("Coloca una pieza INICIO para probar el mapa", CK.ORANGE)
		return
	mode.start_play(true)

func _go_publish() -> void:
	mode.save_now()
	await mode.refresh_cover()
	_local_covers.erase(String(mode.map.id))
	show_screen("publish")

# ------------------------------------------------------------------ biblioteca

func _lib_items() -> Array:
	if lib_cat == "all":
		var out: Array = []
		for c in CreatorCatalog.CATS:
			out.append_array(CreatorCatalog.items_in(String(c[0])))
		return out
	return CreatorCatalog.items_in(lib_cat)

func _build_lib() -> void:
	var K := k()
	var r := Rect2(10 * K, 80 * K, _lib_w(), size.y - 90 * K)
	_rects["lib"] = r
	_b("", "chev_l", "ghost", Rect2(r.end.x - 54 * K, r.position.y + 4 * K, 48 * K, 46 * K), func():
		lib_open = false
		_rebuild())
	var small := _compact()
	var catw := (78.0 if small else 142.0) * K
	var cy := r.position.y + 54 * K
	var cats: Array = [["all", "TODO", "", "all"]] + CreatorCatalog.CATS
	var ch := (r.size.y - 62 * K) / cats.size() - 4 * K
	for c in cats:
		var id: String = c[0]
		var txt: String = c[1]
		var ico: String = c[3]
		_card(Rect2(r.position.x + 8 * K, cy, catw, ch), func(cd: CK.Card, pt: float):
			var rr := Rect2(Vector2.ZERO, cd.size)
			var on := lib_cat == id
			if on:
				CK.rgrad(cd, rr, 11 * K, CK.YEL.lightened(0.18), Color("f5a800"))
				CK.panel(cd, rr, K, Color(0, 0, 0, 0), Color(1, 0.95, 0.65, 0.8), 11, false)
			else:
				CK.rgrad(cd, rr, 11 * K, Color(0.17, 0.23, 0.36, 0.85).lightened(0.1 * pt), Color(0.09, 0.13, 0.22, 0.9))
				CK.panel(cd, rr, K, Color(0, 0, 0, 0), Color(0.6, 0.75, 1.0, 0.14), 11, false)
			var fg := Color(0.05, 0.06, 0.1) if on else CK.WHITE
			if small:
				CK.icon(cd, ico, Vector2(rr.size.x * 0.5, rr.size.y * 0.36), minf(24 * K, rr.size.y * 0.44), fg)
				var fs := int(14 * K)
				while fs > 8 and CK.tw(txt, fs, 700) > rr.size.x - 6 * K:
					fs -= 1
				CK.text(cd, Vector2(0, rr.size.y - 6 * K), txt, fs, fg, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 700, false)
			else:
				CK.icon(cd, ico, Vector2(22 * K, rr.size.y * 0.5), 24 * K, fg)
				var fs2 := int(16 * K)
				while fs2 > 9 and CK.tw(txt, fs2, 800) > rr.size.x - 44 * K:
					fs2 -= 1
				CK.text_in(cd, Rect2(40 * K, 0, rr.size.x - 42 * K, rr.size.y), txt, fs2, fg, HORIZONTAL_ALIGNMENT_LEFT, 800),
			func():
				lib_cat = id
				lib_pick = ""
				_scrolls["lib"] = 0.0
				_rebuild())
		cy += ch + 4 * K
	# rejilla de piezas
	var detail_h := 172.0 * K if lib_pick != "" else 0.0
	var gx := r.position.x + catw + 16 * K
	var gr := Rect2(gx, r.position.y + 54 * K, r.end.x - gx - 8 * K, r.size.y - 62 * K - detail_h)
	var sc := _scroll("lib", gr)
	var items := _lib_items()
	var gap := 7.0 * K
	var tw := (gr.size.x - 2 * gap - 5 * K) / 3.0
	var th := tw + 36 * K
	for i in items.size():
		var t: String = items[i]
		_card(Rect2((i % 3) * (tw + gap), (i / 3) * (th + gap), tw, th), func(c: CK.Card, pt: float): _paint_tile(c, pt, t), func(): _tile_tap(t), sc.content, t)
	_scroll_done(sc, ceili(items.size() / 3.0) * (th + gap))
	if lib_pick != "":
		var dr := Rect2(gx, r.end.y - detail_h, gr.size.x, detail_h - 8 * K)
		_rects["lib_detail"] = dr
		_b("AÑADIR", "plus", "pri", Rect2(dr.end.x - 148 * K, dr.end.y - 58 * K, 140 * K, 50 * K), func(): _add_piece(lib_pick), self, int(24 * K))

func _tile_tap(t: String) -> void:
	if lib_pick == t:
		_add_piece(t)
	else:
		lib_pick = t
		_rebuild()

## Tarjeta: foto de la pieza real sobre fondo de estudio y nombre completo en una o dos líneas
func _paint_tile(c: CK.Card, pt: float, t: String) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var on := lib_pick == t
	var d := CreatorCatalog.info(t)
	CK.rgrad(c, r, 10 * K, Color(0.47, 0.55, 0.68).lightened(0.12 * pt), Color(0.13, 0.18, 0.29))
	var ir := Rect2(4 * K, 3 * K, r.size.x - 8 * K, r.size.x - 6 * K)
	# sombra de apoyo
	c.draw_set_transform(Vector2(r.size.x * 0.5, ir.end.y - 8 * K), 0.0, Vector2(1.0, 0.2))
	c.draw_circle(Vector2.ZERO, r.size.x * 0.36, Color(0, 0, 0, 0.16))
	c.draw_circle(Vector2.ZERO, r.size.x * 0.28, Color(0, 0, 0, 0.14))
	c.draw_set_transform(Vector2.ZERO)
	CK.fit_tex(c, _thumbs.get(t), ir)
	var nr := Rect2(0, r.size.y - 38 * K, r.size.x, 38 * K)
	CK.rgrad(c, nr, 10 * K, Color(0.05, 0.08, 0.15, 0.94), Color(0.03, 0.05, 0.1, 0.97))
	if on:
		CK.panel(c, r.grow(-0.5 * K), K * 2.0, Color(0, 0, 0, 0), CK.YEL, 5, false)
	else:
		CK.panel(c, r, K, Color(0, 0, 0, 0), Color(0.75, 0.86, 1.0, 0.22), 10, false)
	var fs := int(16 * K)
	var lines := _two_lines(String(d.name), fs, r.size.x - 8 * K)
	while fs > 9 and String(lines[-1]).ends_with("…"):
		fs -= 1
		lines = _two_lines(String(d.name), fs, r.size.x - 8 * K)
	var col := CK.YEL if on else CK.WHITE
	for i in lines.size():
		var ly := nr.position.y + (24.0 if lines.size() == 1 else (16.0 + i * 16.0)) * K
		CK.text(c, Vector2(4 * K, ly), String(lines[i]), fs, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8 * K, 700, false)

func _two_lines(s: String, fs: int, w: float) -> Array:
	if CK.tw(s, fs) <= w:
		return [s]
	var words := s.split(" ")
	var a := ""
	var i := 0
	while i < words.size() and CK.tw((a + " " + words[i]).strip_edges(), fs) <= w:
		a = (a + " " + words[i]).strip_edges()
		i += 1
	if a == "":
		return [CK.clip(s, fs, w)]
	return [a, CK.clip(" ".join(words.slice(i)), fs, w)]

func _add_piece(t: String) -> void:
	var id := editor.add_piece(t)
	if id == -1:
		toast(editor.can_add(), CK.RED)
	elif id == -2:
		toast("Solo puede haber una pieza %s: está seleccionada" % String(CreatorCatalog.info(t).name).to_upper(), CK.CYAN)
	else:
		toast("%s añadido" % String(CreatorCatalog.info(t).name), CK.GREEN)
	_rebuild()

func _draw_lib() -> void:
	var K := k()
	var r: Rect2 = _rects.get("lib", Rect2())
	if r.size == Vector2.ZERO:
		return
	CK.glass(self, r, K, 16.0)
	CK.icon(self, "layers", r.position + Vector2(28 * K, 29 * K), 25 * K, CK.YEL)
	CK.text(self, r.position + Vector2(50 * K, 38 * K), "BIBLIOTECA", int(26 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.text(self, Vector2(r.position.x + 62 * K + CK.tw("BIBLIOTECA", int(26 * K), 800), r.position.y + 37 * K), "%d piezas" % _lib_items().size(), int(17 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	if _rects.has("lib_detail"):
		var dr: Rect2 = _rects["lib_detail"]
		var d := CreatorCatalog.info(lib_pick)
		CK.rgrad(self, dr, 12 * K, Color(0.13, 0.19, 0.31, 0.98), Color(0.04, 0.06, 0.12, 0.98))
		CK.panel(self, dr, K, Color(0, 0, 0, 0), Color(CK.YEL, 0.7), 12, false)
		var tr := Rect2(dr.position + Vector2(8, 8) * K, Vector2(92, 92) * K)
		CK.rgrad(self, tr, 10 * K, Color(0.5, 0.58, 0.72), Color(0.17, 0.23, 0.35))
		CK.fit_tex(self, _thumbs.get(lib_pick), tr.grow(-2 * K))
		var tx := tr.end.x + 12 * K
		var tw := dr.end.x - tx - 8 * K
		CK.text(self, Vector2(tx, dr.position.y + 28 * K), CK.clip(String(d.name), int(23 * K), tw, 800), int(23 * K), CK.YEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		draw_multiline_string(CK.font(500), Vector2(tx, dr.position.y + 48 * K), CreatorCatalog.desc(lib_pick), HORIZONTAL_ALIGNMENT_LEFT, tw, int(16 * K), 3, Color(CK.WHITE, 0.9))
		var s: Vector3 = d.size
		CK.text(self, Vector2(dr.position.x + 12 * K, dr.end.y - 36 * K), "MEDIDAS", int(14 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700, false)
		CK.text(self, Vector2(dr.position.x + 12 * K, dr.end.y - 15 * K), "%s × %s × %s m" % [_m(s.x), _m(s.y), _m(s.z)], int(18 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

static func _m(v: float) -> String:
	return String.num(v, 2)

# ------------------------------------------------------------------ propiedades

func _step_of(fld: String) -> float:
	var g := editor.grid_step()
	match fld:
		"px", "pz": return g if g > 0.0 else 0.1
		"rx", "ry", "rz": return 15.0
	return g * 0.5 if g > 0.0 else 0.05

func _build_props() -> void:
	var K := k()
	var objs := editor.selected_objs()
	if objs.is_empty():
		return
	var o: Dictionary = objs[0]
	var d := CreatorCatalog.info(String(o.t))
	var r := Rect2(size.x - (PROPS_W + 10) * K, 80 * K, PROPS_W * K, size.y - 90 * K)
	_rects["props"] = r
	_b("", "chev_r", "ghost", Rect2(r.end.x - 50 * K, r.position.y + 4 * K, 46 * K, 46 * K), func():
		props_open = false
		_rebuild())
	if _preview == null:
		_preview = CreatorPreview.new(Vector2i(532, 248))
		add_child(_preview)
	_preview.show_piece(o)
	var top := r.position.y + 188 * K
	var sc := _scroll("props", Rect2(r.position.x + 10 * K, top, r.size.x - 16 * K, r.end.y - top - 8 * K))
	var cw := sc.size.x - 6 * K
	var y := 0.0
	var labels: Array = []
	var axes := String(d.get("axes", "xyz"))
	_cells.clear()
	# lo propio de la pieza, primero: señales y mecanismo
	var mech: Array = CreatorCatalog.CFG_FIELDS.get(String(d.get("dyn", "")), [])
	var fn := String(d.get("fn", ""))
	var slide := String(d.get("dyn", "")) == "slide"
	var choices: Array = CreatorParts.CHOICES.get(String(d.get("dyn", "")), [])
	if CreatorCatalog.can_emit(String(o.t)) or CreatorCatalog.can_receive(String(o.t)):
		y = _signal_props(sc.content, y, cw, o, labels)
	if not mech.is_empty() or not choices.is_empty() or fn in ["cp", "trigger"]:
		labels.append([y, "MECANISMO" if d.has("dyn") else "FUNCIÓN", ""])
		y += 26 * K
		for fl in mech:
			var key: String = fl[0]
			var stp2: float = fl[2]
			var lo: float = fl[3]
			var hi: float = fl[4]
			labels.append([y, String(fl[1]), "-"])
			y += 20 * K
			_stepper(sc.content, Rect2(0, y, cw, 50 * K), func() -> String: return String.num(float(_cfg_of(key, lo)), 2),
				func(sg: float): editor.set_cfg(key, clampf(float(_cfg_of(key, lo)) + sg * stp2, lo, hi)))
			y += 58 * K
		for ch in choices:
			labels.append([y, String(ch[1]), "-"])
			y += 20 * K
			y = _choice(sc.content, y, cw, String(ch[0]), ch[2])
		if slide:
			_b("RECORRIDO EN EJE %s" % String(o.c.get("axis", "x")).to_upper(), "swap", "nav", Rect2(0, y, cw, 50 * K), func():
				editor.set_cfg("axis", "z" if String(o.c.get("axis", "x")) == "x" else "x"), sc.content, int(18 * K))
			y += 58 * K
		if fn == "cp":
			labels.append([y, "ORDEN DEL CHECKPOINT", "-"])
			y += 20 * K
			_stepper(sc.content, Rect2(0, y, cw, 50 * K), func() -> String: return str(int(_cfg_of("n", 1))),
				func(sg: float): editor.set_cfg("n", clampi(int(_cfg_of("n", 1)) + int(sg), 1, CreatorMap.MAX_CHECKPOINTS)))
			y += 58 * K
		if fn == "trigger":
			var acts := CreatorCatalog.TRIGGER_ACTIONS
			var idx := 0
			for i2 in acts.size():
				if acts[i2][0] == String(o.c.get("action", "boost")):
					idx = i2
			var nxt: String = acts[(idx + 1) % acts.size()][0]
			_b(String(acts[idx][1]), "swap", "nav", Rect2(0, y, cw, 50 * K), func(): editor.set_cfg("action", nxt), sc.content, int(18 * K))
			y += 58 * K
	for sec in [["POSICIÓN", "p", "m"], ["ROTACIÓN", "r", "°"], ["ESCALA", "s", "m"]]:
		labels.append([y, String(sec[0]), String(sec[2])])
		y += 24 * K
		var cwi := (cw - 10 * K) / 3.0
		var pre: String = sec[1]
		for i in 3:
			var axl: String = ["X", "Y", "Z"][i]
			var fld := pre + axl.to_lower()
			var col: Color = [CK.AX_X, CK.AX_Y, CK.AX_Z][i]
			var enabled := pre != "s" or axl.to_lower() in axes
			var cell := _card(Rect2(i * (cwi + 5 * K), y, cwi, 46 * K), func(c: CK.Card, pt: float): _paint_cell(c, pt, axl, col, _val(fld), enabled, _fld == fld),
				func():
					_fld = "" if _fld == fld else fld
					_rebuild(), sc.content)
			cell.enabled = enabled
			_cells.append(cell)
		y += 52 * K
		if _fld.begins_with(pre) and _fld.length() == 2 and (pre != "s" or _fld.right(1) in axes):
			var f := _fld
			_stepper(sc.content, Rect2(0, y, cw, 54 * K), func() -> String: return _val(f),
				func(sg: float): editor.nudge(f, sg * _step_of(f)),
				func():
					_num = ""
					modal = "num"
					_rebuild())
			y += 60 * K
		y += 6 * K
	# acabado
	var mats: Array = d.get("mats", [])
	var col_i := int((o.get("c", {}) as Dictionary).get("col", 0))
	if not mats.is_empty():
		labels.append([y, "MATERIAL", ""])
		y += 24 * K
		var sw := (cw - 4 * 6 * K) / 5.0
		for j in mats.size():
			var mm: String = mats[j]
			_card(Rect2((j % 5) * (sw + 6 * K), y + (j / 5) * (sw + 6 * K), sw, sw), func(c: CK.Card, _pt: float): _paint_mat(c, mm, String(o.get("m", "")) == mm),
				func(): editor.set_material(mm), sc.content)
		y += ceili(mats.size() / 5.0) * (sw + 6 * K) + 8 * K
		labels.append([y, "COLOR", ""])
		y += 26 * K
		var cs := (cw - 5 * 5 * K) / 6.0
		for j in CreatorKit3D.TINTS.size():
			var ci := j
			_card(Rect2((j % 6) * (cs + 5 * K), y + (j / 6) * (cs + 5 * K), cs, cs), func(c: CK.Card, _pt: float):
				var m := c.size * 0.5
				var rad := c.size.x * 0.42
				var on := ci == col_i
				c.draw_circle(m + Vector2(0, 2 * K), rad, Color(0, 0, 0, 0.4))
				c.draw_circle(m, rad, CreatorKit3D.look_color(String(o.get("m", ""))) if ci == 0 else Color(CreatorKit3D.TINTS[ci]))
				if ci == 0:
					CK.text_in(c, Rect2(Vector2.ZERO, c.size), "AUTO", int(12 * K), Color(0.05, 0.06, 0.1) if CreatorKit3D.look_color(String(o.get("m", ""))).get_luminance() > 0.35 else CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800)
				c.draw_arc(m, rad + (3 if on else 0) * K, 0, TAU, 32, CK.YEL if on else Color(1, 1, 1, 0.3), (3.0 if on else 1.4) * K, true),
				func(): editor.set_cfg("col", ci), sc.content)
		y += ceili(CreatorKit3D.TINTS.size() / 6.0) * (cs + 5 * K) + 8 * K
	var painter := _card(Rect2(0, 0, cw, y), func(c: CK.Card, _pt: float):
		for h in labels:
			var small := String(h[2]) == "-"
			CK.text(c, Vector2(1 * K, float(h[0]) + (14 if small else 17) * K), String(h[1]).left(1).to_upper() + String(h[1]).substr(1).to_lower() if small else String(h[1]), int((16 if small else 17) * K), CK.GREY if small else Color(0.82, 0.88, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 700 if small else 800, false)
			if not small and String(h[2]) != "":
				CK.text(c, Vector2(0, float(h[0]) + 17 * K), String(h[2]), int(15 * K), CK.DIM, HORIZONTAL_ALIGNMENT_RIGHT, cw, 600, false),
		Callable(), sc.content)
	sc.content.move_child(painter, 0)
	_scroll_done(sc, y)

## Botón que pasa a la opción siguiente. Devuelve la y de lo siguiente.
func _choice(parent: Control, y: float, cw: float, key: String, opts: Array) -> float:
	var K := k()
	var idx := 0
	for i in opts.size():
		if str(opts[i][0]) == str(_cfg_of(key, opts[0][0])) or (typeof(opts[i][0]) == TYPE_INT and float(opts[i][0]) == float(_cfg_of(key, opts[0][0]))):
			idx = i
	var nxt = opts[(idx + 1) % opts.size()][0]
	_b(String(opts[idx][1]), "swap", "nav", Rect2(0, y, cw, 50 * K), func(): editor.set_cfg(key, nxt), parent, int(17 * K))
	return y + 58 * K

## Conexiones de la pieza: qué enciende y qué la enciende a ella
func _signal_props(parent: Control, y: float, cw: float, o: Dictionary, labels: Array) -> float:
	var K := k()
	labels.append([y, "SEÑALES", ""])
	y += 26 * K
	var id := int(o.i)
	if editor.sel.size() == 1 and CreatorCatalog.can_emit(String(o.t)):
		var n := CreatorMap.outs(o).size()
		_b("CONECTAR" if n == 0 else "CONECTADO A %d" % n, "link", "sec" if n == 0 else "nav", Rect2(0, y, cw, 54 * K), func(): editor.begin_link(id), parent, int(20 * K)).set_meta("act", "link")
		y += 62 * K
	if CreatorCatalog.can_receive(String(o.t)):
		var ins := editor.inputs_of(id).size()
		labels.append([y, "Funciona sola (sin conexiones)" if ins == 0 else "Recibe señal de %d %s" % [ins, "pieza" if ins == 1 else "piezas"], "-"])
		y += 24 * K
		if ins > 0 and String(o.t) != "combiner":
			y = _choice(parent, y, cw, "inv", [[0, "FUNCIONA CON SEÑAL"], [1, "SE PARA CON SEÑAL"]])
	return y + 4 * K

func _cfg_of(key: String, def):
	var objs := editor.selected_objs()
	return def if objs.is_empty() else (objs[0].get("c", {}) as Dictionary).get(key, def)

## [ − | valor | + ]: toque = un paso, mantener = repetir; el valor abre el teclado numérico
func _stepper(parent: Control, r: Rect2, value: Callable, step: Callable, edit := Callable()) -> void:
	var K := k()
	var bw := 70.0 * K
	var val := _card(Rect2(r.position + Vector2(bw + 4 * K, 0), Vector2(r.size.x - 2 * bw - 8 * K, r.size.y)), func(c: CK.Card, pt: float):
		var rr := Rect2(Vector2.ZERO, c.size)
		CK.panel(c, rr, K, Color(0.015, 0.03, 0.07, 0.95).lightened(0.1 * pt), Color(CK.CYAN, 0.6), 10, false)
		CK.text_in(c, rr, String(value.call()), int(27 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800), edit if edit.is_valid() else func(): pass, parent)
	for sg: float in [-1.0, 1.0]:
		var b := CK.Hold.new("", "minus" if sg < 0 else "plus", "nav")
		b.k = K
		b.position = r.position + Vector2(0 if sg < 0 else r.size.x - bw, 0)
		b.size = Vector2(bw, r.size.y)
		b.tick.connect(func():
			editor.begin_live()
			step.call(sg)
			val.queue_redraw()
			for c in _cells:
				if is_instance_valid(c):
					(c as Control).queue_redraw())
		b.done.connect(func(): editor.end_live())
		_own(b, parent)

func _build_numpad() -> void:
	var K := k()
	var r := Rect2(size.x - (PROPS_W + 306) * K, size.y * 0.5 - 200 * K, 280 * K, 400 * K)
	var close := func():
		modal = ""
		_rebuild()
	_layer(func(c: CK.Card, _pt: float):
		CK.glass(c, r, K, 16.0, Color(CK.CYAN, 0.5), 0.99)
		var nm: String = {"p": "Posición", "r": "Rotación", "s": "Escala"}.get(_fld.left(1), "") + " " + _fld.right(1).to_upper()
		CK.text(c, r.position + Vector2(16, 28) * K, nm, int(20 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		var vr := Rect2(r.position + Vector2(14, 38) * K, Vector2(r.size.x - 28 * K, 54 * K))
		CK.panel(c, vr, K, Color(0.01, 0.02, 0.05), Color(CK.CYAN, 0.6), 10, false)
		CK.text_in(c, vr, _num if _num != "" else _val(_fld), int(32 * K), CK.WHITE if _num != "" else CK.DIM, HORIZONTAL_ALIGNMENT_CENTER, 800), close)
	var keys := ["7", "8", "9", "4", "5", "6", "1", "2", "3", "±", "0", "."]
	var bw := (r.size.x - 28 * K - 12 * K) / 3.0
	for i in keys.size():
		var ky: String = keys[i]
		_b(ky, "", "nav", Rect2(r.position.x + 14 * K + (i % 3) * (bw + 6 * K), r.position.y + (102 + (i / 3) * 57) * K, bw, 51 * K), func():
			if ky == "±":
				_num = _num.substr(1) if _num.begins_with("-") else "-" + _num
			elif ky != "." or not "." in _num:
				_num = (_num + ky).left(8)
			_rebuild(), self, int(27 * K))
	_b("BORRAR", "", "nav", Rect2(r.position.x + 14 * K, r.end.y - 66 * K, bw * 1.3, 52 * K), func():
		_num = _num.left(-1)
		_rebuild(), self, int(20 * K))
	_b("ACEPTAR", "check", "pri", Rect2(r.position.x + 20 * K + bw * 1.3, r.end.y - 66 * K, r.size.x - 34 * K - bw * 1.3, 52 * K), func():
		var v := _num
		modal = ""
		if v.is_valid_float():
			editor.set_value(_fld, v.to_float())
		_rebuild(), self, int(20 * K))

func _val(fld: String) -> String:
	if editor == null or editor.sel.is_empty() or fld.length() != 2:
		return ""
	var v := editor.value_of(fld)
	return "%d°" % int(round(v)) if fld.begins_with("r") else "%.2f" % v

func _paint_cell(c: CK.Card, pt: float, ax: String, col: Color, val: String, enabled: bool, on := false) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var a := 1.0 if enabled else 0.4
	CK.panel(c, r, K, Color(Color(0.02, 0.035, 0.08).lightened(0.12 * pt + (0.1 if on else 0.0)), 0.95 * a), CK.CYAN if on else Color(col, 0.45 * a), 9, false)
	# pestaña del eje con su color
	var tr := Rect2(0, 0, 21 * K, r.size.y)
	CK.rgrad(c, tr, 8 * K, Color(col.lightened(0.1), a), Color(col.darkened(0.3), a))
	CK.text_in(c, tr, ax, int(18 * K), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 800)
	var fs := int(21 * K)
	while fs > 9 and CK.tw(val, fs) > r.size.x - 26 * K:
		fs -= 1
	CK.text_in(c, Rect2(22 * K, 0, r.size.x - 24 * K, r.size.y), val, fs, Color(CK.WHITE, a), HORIZONTAL_ALIGNMENT_CENTER, 700)

## Muestra de material: su textura real teñida con su color, con luz de bola de estudio
func _paint_mat(c: CK.Card, m: String, on: bool) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var col := CreatorKit3D.look_color(m)
	CK.panel(c, r, K, col.darkened(0.25), Color(0, 0, 0, 0), 9, false)
	var ir := r.grow(-2.5 * K)
	var tex := CreatorKit3D.look_texture(m)
	if tex:
		c.draw_rect(ir, col)
		c.draw_texture_rect_region(tex, ir, Rect2(Vector2.ZERO, Vector2(tex.get_size()) * 0.4), Color(1, 1, 1, 0.34))
	else:
		c.draw_rect(ir, col)
	CK.vgrad(c, ir, Color(1, 1, 1, 0.22), Color(0, 0, 0, 0.3))
	CK.panel(c, r, K * (2.4 if on else 1.0), Color(0, 0, 0, 0), CK.YEL if on else Color(1, 1, 1, 0.3), 4 if on else 9, false)
	if on:
		c.draw_circle(Vector2(r.end.x - 13 * K, r.end.y - 13 * K), 10 * K, CK.YEL)
		CK.icon(c, "check", Vector2(r.end.x - 13 * K, r.end.y - 13 * K), 13 * K, Color(0.05, 0.06, 0.1))

func _draw_props() -> void:
	var K := k()
	var r: Rect2 = _rects.get("props", Rect2())
	if r.size == Vector2.ZERO:
		return
	var objs := editor.selected_objs()
	if objs.is_empty():
		return
	var o: Dictionary = objs[0]
	var d := CreatorCatalog.info(String(o.t))
	CK.glass(self, r, K, 16.0)
	var ttl := String(d.name) if objs.size() == 1 else "%d piezas" % objs.size()
	CK.text(self, r.position + Vector2(14 * K, 29 * K), CK.clip(ttl, int(25 * K), r.size.x - 66 * K, 800), int(25 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var sub := CreatorCatalog.cat_name(String(d.cat)) + (" · GRUPO" if editor.sel_grouped() else "")
	CK.text(self, r.position + Vector2(14 * K, 47 * K), sub, int(15 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	var pr := Rect2(r.position + Vector2(10 * K, 56 * K), Vector2(r.size.x - 20 * K, 124 * K))
	CK.rgrad(self, pr, 12 * K, Color(0.5, 0.6, 0.76), Color(0.13, 0.19, 0.31))
	draw_set_transform(Vector2(pr.get_center().x, pr.end.y - 22 * K), 0.0, Vector2(1.0, 0.18))
	draw_circle(Vector2.ZERO, 82 * K, Color(0, 0, 0, 0.18))
	draw_circle(Vector2.ZERO, 62 * K, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2.ZERO)
	if _preview:
		CK.fit_tex(self, _preview.get_texture(), pr.grow(-3 * K))
	CK.panel(self, pr, K, Color(0, 0, 0, 0), Color(0.75, 0.87, 1.0, 0.35), 12, false)
	var s := CreatorMap.obj_size(o)
	var dim := "%s × %s × %s m" % [_m(s.x), _m(s.y), _m(s.z)]
	var dw := CK.tw(dim, int(16 * K)) + 18 * K
	var br := Rect2(pr.end.x - dw - 5 * K, pr.end.y - 28 * K, dw, 23 * K)
	CK.panel(self, br, K, Color(0.02, 0.035, 0.08, 0.85), Color(0, 0, 0, 0), 11, false)
	CK.text_in(self, br, dim, int(16 * K), CK.WHITE)

# ------------------------------------------------------------------ visor

func _draw_edit() -> void:
	var K := k()
	# viñeta suave arriba: los grupos flotantes se leen sobre el cielo
	CK.vgrad(self, Rect2(0, 0, size.x, 110 * K), Color(0.01, 0.03, 0.08, 0.5), Color(0.01, 0.03, 0.08, 0.0))
	for g in ["g_edit", "g_save"]:
		if _rects.has(g):
			CK.glass(self, _rects[g], K, 14.0)
	var tb: Rect2 = _rects.get("toolbar", Rect2())
	if tb.size != Vector2.ZERO:
		CK.glass(self, tb, K, 18.0)
		for x: float in _tool_seps:
			draw_line(Vector2(x, tb.position.y + 16 * K), Vector2(x, tb.end.y - 16 * K), Color(0.7, 0.85, 1.0, 0.22), maxf(1.0, 1.4 * K))
	if editor.link_from >= 0:
		_draw_link_bar()
		return
	_draw_lib()
	_draw_props()
	var vr := _view_rect()
	_draw_compass(Vector2(vr.end.x - 50 * K, vr.position.y + 52 * K), 28 * K)
	# lectura rápida cuando el panel está plegado
	if not editor.sel.is_empty() and not props_open:
		var o: Dictionary = editor.selected_objs()[0]
		var p := CreatorMap.obj_pos(o)
		var txt := "%s   X %.2f   Y %.2f   Z %.2f" % [String(CreatorCatalog.info(String(o.t)).name), p.x, p.y, p.z]
		var w := CK.tw(txt, int(19 * K)) + 32 * K
		var ir := Rect2(vr.get_center().x - w * 0.5, tb.position.y - 48 * K, w, 38 * K)
		CK.glass(self, ir, K, 19.0)
		CK.text_in(self, ir, txt, int(19 * K), CK.WHITE)

## Ejes del mundo vistos desde la cámara del editor
func _draw_compass(c: Vector2, r: float) -> void:
	if editor == null or editor.cam == null:
		return
	var K := k()
	draw_circle(c, r + 12 * K, Color(0.03, 0.06, 0.13, 0.6))
	draw_arc(c, r + 12 * K, 0, TAU, 40, Color(0.7, 0.85, 1.0, 0.35), 1.6 * K, true)
	var inv := editor.cam.global_transform.basis.inverse()
	var ax := [[Vector3.RIGHT, CK.AX_X, "X"], [Vector3.UP, CK.AX_Y, "Y"], [Vector3.BACK, CK.AX_Z, "Z"]]
	ax.sort_custom(func(a, b): return (inv * (a[0] as Vector3)).z < (inv * (b[0] as Vector3)).z)
	for a in ax:
		var v: Vector3 = inv * (a[0] as Vector3)
		var e := c + Vector2(v.x, -v.y) * r
		draw_line(c, e, a[1], 3.4 * K, true)
		draw_circle(e, 10 * K, a[1])
		CK.text_in(self, Rect2(e - Vector2(10, 10) * K, Vector2(20, 20) * K), String(a[2]), int(14 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800)

# ------------------------------------------------------------------ ajustes del mapa (ventana)

func _build_map_sheet() -> void:
	var K := k()
	var r := Rect2(size.x * 0.5 - 360 * K, 60 * K, 720 * K, size.y - 100 * K)
	_layer(func(c: CK.Card, _pt: float): _paint_sheet(c, r), func():
		modal = ""
		_rebuild())
	var env: Dictionary = mode.map.env
	_b("", "close", "ghost", Rect2(r.end.x - 54 * K, r.position.y + 10 * K, 44 * K, 44 * K), func():
		modal = ""
		_rebuild())
	var le := _field(Rect2(r.position.x + 150 * K, r.position.y + 70 * K, r.size.x - 174 * K, 46 * K), String(mode.map.name), "Nombre del mapa", CreatorMap.MAX_NAME) as LineEdit
	le.text_changed.connect(func(tx: String):
		if tx.strip_edges() != "":
			mode.map.name = tx.strip_edges()
			editor.dirty = true)
	for i in 2:
		var tb := _b(["ESCENARIO", "REGLAS DEL NIVEL"][i], "", "chip", Rect2(r.position.x + (300 + i * 170) * K, r.position.y + 14 * K, 162 * K, 38 * K), func():
			_sheet_tab = i
			_rebuild(), self, int(17 * K))
		tb.on = _sheet_tab == i
	if _sheet_tab == 1:
		_build_rules(r)
		return
	var y := r.position.y + 136 * K
	var rows := [["CIELO", "sky", [["dia", "DÍA"], ["tarde", "ATARDECER"], ["noche", "NOCHE"]]],
		["SUELO", "ground", [["arena_deck", "PISTA"], ["concrete", "HORMIGÓN"], ["grass", "CÉSPED"], ["sand", "ARENA"], ["asphalt", "ASFALTO"], ["plaza", "PLAZA"]]],
		["TAMAÑO", "size", [[60.0, "60 m"], [120.0, "120 m"], [200.0, "200 m"], [300.0, "300 m"]]],
		["MAR", "sea", [[true, "SÍ"], [false, "NO"]]]]
	for row in rows:
		var x := r.position.x + 150 * K
		for opt in row[2]:
			var key: String = row[1]
			var val = opt[0]
			var w := CK.tw(String(opt[1]), int(16 * K)) + 30 * K
			var b := _b(String(opt[1]), "", "chip", Rect2(x, y, w, 38 * K), func():
				if key == "size" and float(val) * 0.5 < _map_extent():
					toast("Hay piezas fuera de %d m" % int(val), CK.ORANGE)
					return
				editor.set_env(key, val)
				_rebuild(), self, int(16 * K))
			b.on = env.get(key) == val
			x += w + 8 * K
		y += 48 * K
	var dx := r.position.x + 150 * K
	for di in 4:
		var dv := di + 1
		var b2 := _b(CK.diff_name(dv), "", "chip", Rect2(dx, y, 110 * K, 38 * K), func():
			mode.map.diff = dv
			editor.dirty = true
			_rebuild(), self, int(16 * K))
		b2.on = int(mode.map.get("diff", 2)) == dv
		dx += 118 * K

func _paint_sheet(c: CK.Card, r: Rect2) -> void:
	var K := k()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.02, 0.05, 0.6))
	CK.glass(c, r, K, 16.0, Color(0.55, 0.68, 0.95, 0.3), 0.98)
	CK.icon(c, "gear", r.position + Vector2(30 * K, 32 * K), 24 * K, CK.YEL)
	CK.text(c, r.position + Vector2(52 * K, 42 * K), "AJUSTES DEL MAPA", int(26 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var lbls := ["NOMBRE", "CIELO", "SUELO", "TAMAÑO", "MAR", "DIFICULTAD"]
	if _sheet_tab == 1:
		lbls = ["NOMBRE"]
		for e in [["kind", "TIPO"], ["time", "TIEMPO MÁXIMO"], ["falls", "CAÍDAS"], ["stars", "ESTRELLAS"]]:
			if _rects.has("rule_" + String(e[0])):
				var rp: Rect2 = _rects["rule_" + String(e[0])]
				CK.text(c, Vector2(rp.position.x, rp.position.y + 26 * K), String(e[1]), int(16 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		var est := float(mode.map.get("est", 0.0))
		CK.text(c, Vector2(r.position.x + 24 * K, r.end.y - 118 * K), "TIEMPO ESTIMADO: " + (ChallengePark.fmt(est) + " (tu vuelta completa)" if est > 0.0 else "se calcula al completar el mapa"), int(17 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	for i in lbls.size():
		var y := r.position.y + (100 * K if i == 0 else 136 * K + (i - 1) * 48 * K + 26 * K)
		CK.text(c, Vector2(r.position.x + 24 * K, y), lbls[i], int(16 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var st := CreatorMap.stats(mode.map)
	var errs := CreatorMap.validate(mode.map, true)
	var y2 := r.end.y - 70 * K
	c.draw_line(Vector2(r.position.x + 20 * K, y2 - 24 * K), Vector2(r.end.x - 20 * K, y2 - 24 * K), Color(1, 1, 1, 0.08), 1.0)
	CK.text(c, Vector2(r.position.x + 24 * K, y2), "%d/%d PIEZAS  ·  %d MECANISMOS  ·  %d CHECKPOINTS  ·  %d LUCES" % [st.objs, CreatorMap.MAX_OBJECTS, st.dyn, st.cps, st.lights], int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	if errs.is_empty():
		CK.icon(c, "check_c", Vector2(r.position.x + 34 * K, y2 + 26 * K), 18 * K, CK.GREEN)
		var vtxt := "CIRCUITO COMPLETO" + ("  ·  VERIFICADO EN PRUEBA" if bool(mode.map.get("verified", false)) else "  ·  FALTA COMPLETARLO EN PROBAR MAPA")
		CK.text(c, Vector2(r.position.x + 50 * K, y2 + 32 * K), vtxt, int(15 * K), CK.GREEN if bool(mode.map.get("verified", false)) else CK.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	else:
		CK.text(c, Vector2(r.position.x + 24 * K, y2 + 32 * K), "PENDIENTE: " + ", ".join(errs.slice(0, 3)).to_upper(), int(15 * K), CK.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 48 * K, 700)

## Tipo de nivel y condiciones para completarlo
func _build_rules(r: Rect2) -> void:
	var K := k()
	var ru := CreatorMap.rules(mode.map)
	var y := r.position.y + 136 * K
	var rows := [["kind", CreatorMap.KINDS, String(mode.map.get("kind", "speed"))],
		["time", [[0, "SIN LÍMITE"], [30, "0:30"], [60, "1:00"], [90, "1:30"], [120, "2:00"], [180, "3:00"], [300, "5:00"]], int(ru.time)],
		["falls", [[-1, "SIN LÍMITE"], [0, "NINGUNA"], [1, "1"], [3, "3"], [5, "5"], [10, "10"]], int(ru.falls)],
		["stars", [[false, "NO HACEN FALTA"], [true, "RECOGER TODAS"]], bool(ru.stars)]]
	for row in rows:
		var key: String = row[0]
		var x := r.position.x + 170 * K
		_rects["rule_" + key] = Rect2(r.position.x + 24 * K, y, 1, 1)
		for opt in row[1]:
			var val = opt[0]
			var w := CK.tw(String(opt[1]), int(16 * K)) + 26 * K
			if x + w > r.end.x - 16 * K:
				x = r.position.x + 170 * K
				y += 44 * K
			var b := _b(String(opt[1]), "", "chip", Rect2(x, y, w, 38 * K), func():
				if key == "kind":
					mode.map["kind"] = val
				else:
					ru[key] = val
					mode.map["rules"] = ru
					mode.map["verified"] = false      # otras reglas: hay que volver a completarlo
				editor.dirty = true
				_rebuild(), self, int(16 * K))
			b.on = row[2] == val
			x += w + 8 * K
		y += 60 * K

func _map_extent() -> float:
	var mx := 0.0
	for o in mode.map.objs:
		var a := CreatorMap.obj_world_aabb(o)
		mx = maxf(mx, maxf(maxf(absf(a.position.x), absf(a.end.x)), maxf(absf(a.position.z), absf(a.end.z))))
	return mx

# ================================================================== publicar

func _pub_init() -> void:
	var m := mode.map
	var po: Dictionary = m.get("pub_opts", {})
	_pub = {"name": String(m.name), "desc": String(m.get("desc", "")), "diff": int(m.get("diff", 2)), "tags": (m.get("tags", []) as Array).duplicate(),
		"public": bool(po.get("public", true)), "allow_copy": bool(po.get("allow_copy", false)), "busy": false, "msg": "", "ok": false}

func _pub_checks() -> Array:
	var m := mode.map
	var errs := CreatorMap.validate(m, true)
	var name_ok := String(_pub.name).strip_edges().length() >= 2
	return [["Salida y meta colocadas", errs.is_empty()], ["Completado en PROBAR MAPA", bool(m.get("verified", false))],
		["Nombre del mapa", name_ok], ["Conexión online", _online_on()]]

func _build_publish() -> void:
	var K := k()
	var r := Rect2(size.x * 0.5 - 600 * K, 30 * K, 1200 * K, size.y - 60 * K)
	if r.size.x > size.x - 30 * K:
		r = Rect2(15 * K, 20 * K, size.x - 30 * K, size.y - 40 * K)
	_rects["pub"] = r
	_b("", "back", "nav", Rect2(r.position.x + 18 * K, r.position.y + 16 * K, 46 * K, 46 * K), func(): show_screen("edit"))
	var lx := r.position.x + 24 * K
	var lw := r.size.x * 0.38
	var cover_r := Rect2(lx, r.position.y + 104 * K, lw, lw * 9.0 / 16.0)
	_rects["pub_cover"] = cover_r
	_b("NUEVA PORTADA", "camera", "nav", Rect2(lx, cover_r.end.y + 10 * K, lw, 44 * K), func():
		toast("Haciendo la portada desde la vista del editor…", CK.CYAN)
		await mode.refresh_cover()
		_local_covers.erase(String(mode.map.id))
		_rebuild(), self, int(17 * K))
	var checks := _pub_checks()
	if not checks[1][1]:
		_b("PROBAR AHORA", "play", "sec", Rect2(lx, r.end.y - 70 * K, lw, 50 * K), func():
			show_screen("edit")
			_try_play(), self, int(19 * K))
	# formulario
	var fx := lx + lw + 36 * K
	var fw := r.end.x - fx - 24 * K
	var y := r.position.y + 104 * K
	var le := _field(Rect2(fx, y, fw, 48 * K), String(_pub.name), "Nombre del mapa", CreatorMap.MAX_NAME) as LineEdit
	le.text_changed.connect(func(tx: String): _pub.name = tx)
	y += 84 * K
	var te := _field(Rect2(fx, y, fw, 84 * K), String(_pub.desc), "Describe tu circuito: qué hay que hacer y qué lo hace especial", CreatorMap.MAX_DESC, true) as TextEdit
	te.text_changed.connect(func(): _pub.desc = te.text.left(CreatorMap.MAX_DESC))
	y += 120 * K
	var dx := fx
	for di in 4:
		var dv := di + 1
		var b := _b(CK.diff_name(dv), "", "chip", Rect2(dx, y, (fw - 24 * K) / 4.0, 40 * K), func():
			_pub.diff = dv
			_rebuild(), self, int(17 * K))
		b.on = int(_pub.diff) == dv
		dx += (fw - 24 * K) / 4.0 + 8 * K
	y += 76 * K
	var tx := fx
	for t in TAGS:
		var tag: String = t
		var w := CK.tw(tag, int(15 * K)) + 28 * K
		if tx + w > fx + fw:
			tx = fx
			y += 42 * K
		var b2 := _b(tag, "", "chip", Rect2(tx, y, w, 34 * K), func():
			var tags: Array = _pub.tags
			if tags.has(tag):
				tags.erase(tag)
			elif tags.size() < CreatorMap.MAX_TAGS:
				tags.append(tag)
			else:
				toast("Máximo %d etiquetas" % CreatorMap.MAX_TAGS, CK.ORANGE)
			_rebuild(), self, int(15 * K))
		b2.on = (_pub.tags as Array).has(tag)
		tx += w + 8 * K
	y += 56 * K
	_rects["pub_toggles_y"] = Rect2(fx, y, fw, 0)
	for i in 2:
		var key := "public" if i == 0 else "allow_copy"
		var tr := Rect2(fx + i * (fw * 0.5 + 6 * K), y, fw * 0.5 - 6 * K, 56 * K)
		_card(tr, func(c: CK.Card, pt: float):
			var rr := Rect2(Vector2.ZERO, c.size)
			var on := bool(_pub[key])
			CK.panel(c, rr, K, CK.NAVY_SOFT.lightened(0.08 * pt), Color(CK.YEL, 0.6) if on else CK.EDGE, 10, false)
			CK.icon(c, "globe" if key == "public" else "copy", Vector2(24 * K, rr.size.y * 0.5), 20 * K, CK.YEL if on else CK.GREY)
			CK.text(c, Vector2(44 * K, 25 * K), "PÚBLICO" if key == "public" else "PERMITIR COPIAS", int(17 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
			CK.text(c, Vector2(44 * K, 44 * K), ("Todos pueden encontrarlo" if on else "Solo con tu perfil") if key == "public" else ("Otros pueden editar una copia" if on else "Nadie puede copiarlo"), int(13 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
			var sw := Rect2(rr.size.x - 62 * K, rr.size.y * 0.5 - 13 * K, 48 * K, 26 * K)
			CK.panel(c, sw, K, CK.YEL if on else Color(1, 1, 1, 0.15), Color(0, 0, 0, 0), 13, false)
			c.draw_circle(Vector2(sw.end.x - 13 * K if on else sw.position.x + 13 * K, sw.get_center().y), 10 * K, CK.WHITE),
			func():
				_pub[key] = not bool(_pub[key])
				_rebuild())
	var ready := checks.all(func(ch): return bool(ch[1]))
	var pb := _b("PUBLICANDO…" if bool(_pub.busy) else "PUBLICAR MAPA", "rocket", "pri", Rect2(r.end.x - 284 * K, r.end.y - 72 * K, 260 * K, 56 * K), func(): _do_publish(), self, int(22 * K))
	pb.enabled = ready and not bool(_pub.busy)
	_b("CANCELAR", "", "nav", Rect2(r.end.x - 284 * K - 158 * K, r.end.y - 72 * K, 146 * K, 56 * K), func(): show_screen("edit"), self, int(19 * K))

func _do_publish() -> void:
	_pub.busy = true
	_pub.msg = ""
	_rebuild()
	var err := await mode.publish({"name": String(_pub.name), "desc": String(_pub.desc), "diff": int(_pub.diff), "tags": _pub.tags,
		"public": bool(_pub.public), "allow_copy": bool(_pub.allow_copy)})
	if not is_instance_valid(self) or screen != "publish":
		return
	_pub.busy = false
	_pub.ok = err == ""
	_pub.msg = "¡Mapa publicado! Ya aparece en DESCUBRIR MAPAS." if err == "" else err
	toast(String(_pub.msg), CK.GREEN if err == "" else CK.RED)
	_rebuild()

func _draw_publish() -> void:
	var K := k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.05, 0.72))
	var r: Rect2 = _rects.get("pub", Rect2())
	CK.glass(self, r, K, 18.0, Color(0.55, 0.68, 0.95, 0.3), 0.98)
	CK.title(self, r.position + Vector2(80 * K, 52 * K), "PUBLICAR MAPA", int(34 * K), CK.WHITE, int(3 * K))
	CK.text(self, r.position + Vector2(82 * K, 76 * K), "Comparte tu circuito con la comunidad de PROJECT FREERUN", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	draw_line(r.position + Vector2(20 * K, 83 * K), Vector2(r.end.x - 20 * K, r.position.y + 83 * K), Color(1, 1, 1, 0.08), 1.0)
	var cr: Rect2 = _rects.get("pub_cover", Rect2())
	CK.text(self, cr.position - Vector2(0, 0), "", 1, CK.WHITE)
	var tex := _local_cover(String(mode.map.id))
	CK.panel(self, cr.grow(3 * K), K, CK.NAVY_SOFT, Color(CK.YEL, 0.4), 12, false)
	if tex:
		CK.cover_tex(self, tex, cr)
	else:
		CK.placeholder(self, cr, K, "camera")
	CK.badge(self, cr.position + Vector2(10, 10) * K, "PORTADA", int(13 * K), Color(0, 0, 0, 0.6), CK.WHITE, K)
	# comprobaciones
	var y := cr.end.y + 86 * K
	for ch in _pub_checks():
		var ok: bool = ch[1]
		CK.icon(self, "check_c" if ok else "close", Vector2(cr.position.x + 12 * K, y - 6 * K), 18 * K, CK.GREEN if ok else CK.ORANGE)
		CK.text(self, Vector2(cr.position.x + 30 * K, y), String(ch[0]).to_upper(), int(16 * K), CK.WHITE if ok else CK.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		y += 28 * K
	var st := CreatorMap.stats(mode.map)
	CK.text(self, Vector2(cr.position.x, y + 26 * K), CreatorMap.kind_name(mode.map) + ("  ·  " + CreatorMap.rules_text(mode.map) if CreatorMap.rules_text(mode.map) != "" else "") + ("  ·  ≈ " + ChallengePark.fmt(float(mode.map.est)) if float(mode.map.get("est", 0.0)) > 0.0 else ""), int(14 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x, 700)
	CK.text(self, Vector2(cr.position.x, y + 6 * K), "%d PIEZAS  ·  %d CHECKPOINTS  ·  AUTOR: %s" % [st.objs, st.cps, (Cups.player_name if Cups.player_name != "" else "Creador").to_upper()], int(14 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x, 600)
	# etiquetas del formulario
	var fx := cr.end.x + 36 * K
	var ry := r.position.y + 98 * K
	for l in [["NOMBRE", 0.0], ["DESCRIPCIÓN", 84.0], ["DIFICULTAD", 204.0], ["ETIQUETAS  (%d/%d)" % [(_pub.tags as Array).size(), CreatorMap.MAX_TAGS], 280.0]]:
		CK.text(self, Vector2(fx, ry + float(l[1]) * K - (1 if l[1] == 0.0 else 4) * K), String(l[0]), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var tgy: Rect2 = _rects.get("pub_toggles_y", Rect2())
	CK.text(self, Vector2(fx, tgy.position.y - 5 * K), "VISIBILIDAD", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	if String(_pub.get("msg", "")) != "":
		CK.text(self, Vector2(fx, r.end.y - 36 * K), CK.clip(String(_pub.msg), int(16 * K), r.end.x - fx - 470 * K, 700), int(16 * K), CK.GREEN if bool(_pub.ok) else CK.RED, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

# ================================================================== partida

func _build_play() -> void:
	var K := k()
	if mode.play == null:
		return
	var testing := mode.play.testing and mode.own
	_b("VOLVER AL EDITOR" if testing else "SALIR", "back", "nav", Rect2(112 * K, 38 * K, 236 * K if testing else 130 * K, 54 * K), func():
		mode.back_to_editor(), self, int(18 * K))

func _draw_play() -> void:
	if mode.play == null:
		return
	var K := k()
	var pl := mode.play
	var testing := pl.testing and mode.own
	# Cronómetro: panel central superior con el tiempo grande y el récord debajo
	var w := 360 * K
	var r := Rect2(size.x * 0.5 - w * 0.5, 12 * K, w, 96 * K)
	CK.glass(self, r, K, 16.0, Color(0.55, 0.68, 0.95, 0.3), 0.88)
	CK.hgrad(self, Rect2(r.position + Vector2(16 * K, r.size.y - 3 * K), Vector2(r.size.x - 32 * K, 3 * K)), Color(CK.YEL, 0.0), CK.YEL if pl.running else CK.BLUE)
	var lbl := ("PRUEBA DESDE AQUÍ" if pl.from_here else "MODO DE PRUEBA") if testing else String(mode.map.name).to_upper()
	var bw := CK.tw(lbl, int(14 * K), 800) + 14 * K
	CK.badge(self, Vector2(r.get_center().x - bw * 0.5, r.position.y - 9 * K), CK.clip(lbl, int(14 * K), w - 20 * K, 800), int(14 * K), CK.YEL if testing else CK.BLUE, Color(0.05, 0.06, 0.1) if testing else CK.WHITE, K)
	var ts := ChallengePark.fmt(pl.time)
	var tw := CK.tw(ts, int(48 * K), 800)
	var x0 := r.get_center().x - (tw + 42 * K) * 0.5
	CK.icon(self, "timer", Vector2(x0 + 16 * K, r.position.y + 44 * K), 32 * K, CK.YEL if pl.running else CK.WHITE)
	CK.text(self, Vector2(x0 + 42 * K, r.position.y + 62 * K), ts, int(48 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var rec = SaveData.get_record("creator_" + String(mode.map.id), null)
	var rs := "RÉCORD  %s" % CK.fmt_t(rec)
	var rw := CK.tw(rs, int(15 * K), 800) + 20 * K
	var rr := Rect2(r.get_center().x - rw * 0.5, r.position.y + 70 * K, rw, 22 * K)
	draw_rect(rr, Color(CK.YEL, 0.16))
	CK.text(self, Vector2(rr.position.x, rr.position.y + 17 * K), rs, int(15 * K), CK.YEL, HORIZONTAL_ALIGNMENT_CENTER, rw, 800)
	# Checkpoints: pastilla propia a la derecha del cronómetro
	var x_r := r.end.x + 4 * K
	if pl.cp_total > 0:
		var cs := "CHECKPOINT %d/%d" % [pl.cp_reached.size(), pl.cp_total]
		var cw := CK.tw(cs, int(18 * K), 800) + 60 * K
		var cr := Rect2(r.end.x + 14 * K, r.position.y + 10 * K, cw, 48 * K)
		CK.glass(self, cr, K, 12.0, Color(0.55, 0.68, 0.95, 0.3), 0.88)
		CK.icon(self, "flag", Vector2(cr.position.x + 24 * K, cr.get_center().y), 20 * K, CK.CYAN if pl.cp_reached.size() < pl.cp_total else CK.GREEN)
		CK.text(self, Vector2(cr.position.x + 42 * K, cr.get_center().y + 7 * K), cs, int(18 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		x_r = cr.end.x
	if pl.world.logic.gems_total > 0:
		var gs := "%d/%d" % [pl.world.logic.gems_got, pl.world.logic.gems_total]
		var gr := Rect2(x_r + 10 * K, r.position.y + 10 * K, CK.tw(gs, int(20 * K), 800) + 58 * K, 48 * K)
		CK.glass(self, gr, K, 12.0, Color(0.55, 0.68, 0.95, 0.3), 0.88)
		CK.icon(self, "star", Vector2(gr.position.x + 24 * K, gr.get_center().y), 22 * K, CK.YEL)
		CK.text(self, Vector2(gr.position.x + 44 * K, gr.get_center().y + 7 * K), gs, int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var rt := CreatorMap.rules_text(mode.map)
	if rt != "" and not pl.from_here:
		if int(pl.rules.get("time", 0)) > 0:
			rt = rt.replace("LÍMITE", "TIEMPO")
		var tw2 := CK.tw(rt, int(15 * K), 700) + 28 * K
		var rr2 := Rect2(size.x * 0.5 - tw2 * 0.5, r.end.y + 8 * K, tw2, 28 * K)
		CK.panel(self, rr2, K, Color(0.35, 0.12, 0.02, 0.75), Color(CK.ORANGE, 0.6), 14, false)
		CK.text(self, Vector2(rr2.position.x, rr2.position.y + 20 * K), rt, int(15 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, tw2, 700)
		r.size.y += 34 * K
	if not pl.running and not pl.done and not pl.from_here:
		var hs := "EL TIEMPO EMPIEZA AL SALIR DE LA PLATAFORMA DE INICIO"
		var hw := CK.tw(hs, int(16 * K), 700) + 36 * K
		var hr := Rect2(size.x * 0.5 - hw * 0.5, r.end.y + 12 * K, hw, 32 * K)
		CK.panel(self, hr, K, Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 16, false)
		CK.text(self, Vector2(hr.position.x, hr.position.y + 22 * K), hs, int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, hw, 700)

func show_result(t: float, prev, best: bool, falls: int) -> void:
	_result = {"t": t, "prev": prev, "best": best, "falls": falls}
	_online = {}
	_rated = 0
	modal = "result"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rebuild()

## Respuesta del servidor al enviar el tiempo (mapas de la comunidad)
func online_result(d: Dictionary) -> void:
	_online = d
	if modal == "result":
		_rebuild()

func _build_result() -> void:
	var K := k()
	var r := Rect2(size.x * 0.5 - 300 * K, size.y * 0.5 - 200 * K, 600 * K, 400 * K)
	_rects["result"] = r
	_layer(func(c: CK.Card, _pt: float): _paint_result(c, r))
	var remote := not mode.remote.is_empty()
	var testing := mode.play != null and mode.play.testing and mode.own
	var by := r.end.y - 74 * K
	var btns: Array = [["REPETIR", "redo", "nav", func():
		_result = {}
		modal = ""
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rebuild()
		mode.play.restart()]]
	if testing:
		btns.append(["EDITOR", "pencil", "nav", func(): mode.back_to_editor()])
		if mode.play.failed == "" and not mode.play.from_here:
			btns.append(["PUBLICAR", "rocket", "pri", func(): _result_publish()])
	elif remote:
		var info := mode.remote.duplicate()
		btns.append(["CLASIFICACIÓN", "trophy", "sec", func(): mode.enter_ranks(info)])
		btns.append(["SALIR", "back", "nav", func(): mode.back_to_editor()])
	else:
		btns.append(["SALIR", "back", "nav", func(): mode.back_to_editor()])
	var bw := (r.size.x - 48 * K - (btns.size() - 1) * 10 * K) / btns.size()
	for i in btns.size():
		var e: Array = btns[i]
		_b(String(e[0]), String(e[1]), String(e[2]), Rect2(r.position.x + 24 * K + i * (bw + 10 * K), by, bw, 54 * K), e[3], self, int(19 * K))
	if remote and not bool(mode.remote.get("own", false)):
		for s in 5:
			var n := s + 1
			_card(Rect2(r.get_center().x - 5 * 26 * K + s * 52 * K, by - 70 * K, 48 * K, 48 * K), func(c: CK.Card, pt: float):
				var lit := n <= maxi(_rated, int(mode.remote.get("my_stars", 0)))
				CK._star(c, c.size * 0.5, 20 * K * (1.0 + 0.1 * pt), CK.YEL if lit else Color(1, 1, 1, 0.2)),
				func(): _rate(n))

func _result_publish() -> void:
	var cm := mode
	cm.back_to_editor()
	if cm.ui:
		cm.ui._go_publish()

func _play_remote(it: Dictionary) -> void:
	toast("Descargando el mapa…", CK.CYAN)
	var err := await mode.play_remote(it)
	if err != "" and is_instance_valid(self):
		toast(err, CK.RED)

func _copy_remote(it: Dictionary) -> void:
	var err := await mode.copy_remote(it)
	if err != "" and is_instance_valid(self):
		toast(err, CK.RED)

func _rate(n: int) -> void:
	_rated = n
	_rebuild()
	var d := await CreatorNet.rate(String(mode.remote.id), n)
	if is_instance_valid(self):
		toast("¡Gracias por valorar!" if not d.has("error") else String(d.error), CK.GREEN if not d.has("error") else CK.RED)

func _paint_result(c: CK.Card, r: Rect2) -> void:
	var K := k()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.02, 0.05, 0.6))
	CK.glass(c, r, K, 18.0, Color(CK.YEL, 0.6), 0.98)
	var lost := mode.play.failed if mode.play else ""
	CK.title(c, Vector2(r.position.x, r.position.y + 62 * K), "¡META!" if lost == "" else "NO SUPERADO", int(48 * K), CK.YEL if lost == "" else CK.RED, int(4 * K), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	CK.text(c, Vector2(r.position.x, r.position.y + 132 * K), ChallengePark.fmt(float(_result.get("t", 0.0))), int(60 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 800)
	var sub := "¡NUEVO RÉCORD PERSONAL!" if bool(_result.get("best", false)) else ("RÉCORD %s" % CK.fmt_t(_result.get("prev")) if _result.get("prev") != null else "")
	if int(_result.get("falls", 0)) > 0:
		sub += "   ·   %d %s" % [int(_result.falls), "CAÍDA" if int(_result.falls) == 1 else "CAÍDAS"]
	CK.text(c, Vector2(r.position.x, r.position.y + 168 * K), sub, int(18 * K), CK.GREEN if bool(_result.get("best", false)) else CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
	var testing := mode.play != null and mode.play.testing and mode.own
	var line := ""
	var col := CK.GREEN
	if lost != "":
		line = lost
		col = CK.ORANGE
	elif testing and mode.play.from_here:
		line = "PRÁCTICA DESDE UN PUNTO: PARA PUBLICAR, COMPLÉTALO DESDE LA SALIDA"
		col = CK.CYAN
	elif testing:
		line = "✓ MAPA COMPLETADO: YA PUEDES PUBLICARLO"
	elif not mode.remote.is_empty():
		if _online.is_empty():
			line = "ENVIANDO TU TIEMPO…"
			col = CK.GREY
		elif _online.has("error"):
			line = "TIEMPO NO ENVIADO: " + String(_online.error).to_upper()
			col = CK.ORANGE
		else:
			line = "¡NUEVA MEJOR MARCA ONLINE!" if bool(_online.get("best", false)) else "TIEMPO ENVIADO A LA CLASIFICACIÓN"
		if not bool(mode.remote.get("own", false)):
			CK.text(c, Vector2(r.position.x, r.end.y - 152 * K), "VALORA ESTE MAPA", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 800)
	CK.text(c, Vector2(r.position.x + 20 * K, r.position.y + 214 * K), line, int(17 * K), col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 40 * K, 800)

# ================================================================== descubrir

func _load_discover() -> void:
	_req += 1
	var my := _req
	var ids: Array = []
	if disc_sort == "fav":
		ids = CreatorStore.favorites()
		if ids.is_empty():
			_disc = {"state": "empty", "items": [], "error": "Aún no tienes favoritos: toca el corazón de un mapa para guardarlo aquí."}
			_rebuild()
			return
	_disc = {"state": "loading", "items": [], "error": ""}
	_rebuild()
	var d := await CreatorNet.list("recent" if disc_sort == "fav" else disc_sort, disc_query, ids)
	if not is_instance_valid(self) or my != _req or screen != "discover":
		return
	if d.has("error"):
		_disc = {"state": "error", "items": [], "error": String(d.error)}
	else:
		var items: Array = d.get("maps", [])
		for it in items:
			var id := String(it.get("id", ""))
			if not _covers.has(id):
				_covers[id] = CreatorNet.cover_tex(String(it.get("cover", "")))
		_disc = {"state": "empty" if items.is_empty() else "ok", "items": items,
			"error": "No hay mapas que coincidan con «%s»." % disc_query if disc_query != "" else "Todavía no hay mapas publicados. ¡Publica el primero!"}
	_rebuild()

func _build_discover() -> void:
	var K := k()
	_build_header("DESCUBRIR MAPAS")
	var x := 28 * K
	for s in SORTS:
		var id: String = s[0]
		var w := CK.tw(String(s[1]), int(16 * K), 700) + 58 * K
		var b := _b(String(s[1]), String(s[2]), "chip", Rect2(x, 96 * K, w, 42 * K), func():
			disc_sort = id
			_scrolls["disc"] = 0.0
			_load_discover(), self, int(16 * K))
		b.on = disc_sort == id
		x += w + 8 * K
	var sw := clampf(size.x - x - 40 * K, 180 * K, 340 * K)
	var le := _field(Rect2(size.x - sw - 28 * K, 94 * K, sw, 46 * K), disc_query, "Buscar mapas o creadores", 40) as LineEdit
	le.add_theme_constant_override("minimum_character_width", 0)
	le.right_icon = null
	le.text_submitted.connect(func(tx: String):
		disc_query = tx.strip_edges()
		_load_discover())
	_rects["search"] = Rect2(size.x - sw - 28 * K, 94 * K, sw, 46 * K)
	var area := Rect2(20 * K, 156 * K, size.x - 40 * K, size.y - 160 * K)
	match String(_disc.state):
		"error":
			_b("REINTENTAR", "redo", "sec", Rect2(size.x * 0.5 - 110 * K, size.y * 0.5 + 40 * K, 220 * K, 52 * K), func(): _load_discover(), self, int(19 * K))
			return
		"loading", "empty", "idle":
			return
	var sc := _scroll("disc", area)
	var items: Array = _disc.items
	var cols := maxi(2, int(area.size.x / (330 * K)))
	var gap := 18 * K
	var cw := (area.size.x - 16 * K - gap * (cols - 1)) / cols
	var cover_h := cw * 9.0 / 16.0
	var ch := cover_h + 104 * K
	for i in items.size():
		var it: Dictionary = items[i]
		var r := Rect2(8 * K + (i % cols) * (cw + gap), 8 * K + (i / cols) * (ch + gap), cw, ch)
		_card(r, func(c: CK.Card, pt: float): _paint_disc_card(c, pt, it, cover_h), func():
			_detail = it
			modal = "detail"
			_rebuild(), sc.content)
		var mid := String(it.id)
		_card(Rect2(r.end.x - 54 * K, r.position.y + 8 * K, 46 * K, 46 * K), func(c: CK.Card, pt: float):
			var fav := CreatorStore.favorites().has(mid)
			c.draw_circle(c.size * 0.5, 21 * K, Color(0, 0, 0, 0.5 + 0.2 * pt))
			CK.icon(c, "heart" if fav else "heart_o", c.size * 0.5, 24 * K, CK.RED if fav else CK.WHITE),
			func():
				var on := CreatorStore.toggle_favorite(mid)
				toast("Añadido a favoritos" if on else "Quitado de favoritos", CK.RED if on else CK.GREY)
				_rebuild(), sc.content)
	_scroll_done(sc, 16 * K + ceili(items.size() / float(cols)) * (ch + gap))

func _paint_disc_card(c: CK.Card, pt: float, it: Dictionary, cover_h: float) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	CK.glass(c, r, K, 14.0, Color(0.55, 0.68, 0.95, 0.3 + 0.4 * pt), 0.98)
	var cr := Rect2(0, 0, r.size.x, cover_h)
	var tex: Texture2D = _covers.get(String(it.get("id", "")))
	if tex:
		CK.cover_tex(c, tex, cr.grow(-2 * K))
	else:
		CK.placeholder(c, cr.grow(-2 * K), K, "cube")
	CK.vgrad(c, Rect2(0, cover_h * 0.55, r.size.x, cover_h * 0.45), Color(0, 0, 0, 0), Color(0.02, 0.03, 0.08, 0.85))
	var d := int(it.get("diff", 2))
	CK.badge(c, Vector2(10 * K, 10 * K), CK.diff_name(d), int(13 * K), CK.diff_color(d), Color(0.03, 0.04, 0.08), K)
	CK.text(c, Vector2(14 * K, cover_h - 14 * K), CK.clip(String(it.get("name", "")).to_upper(), int(24 * K), r.size.x - 28 * K, 800), int(24 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.icon(c, "user", Vector2(22 * K, cover_h + 24 * K), 16 * K, CK.CYAN)
	CK.text(c, Vector2(36 * K, cover_h + 30 * K), CK.clip(String(it.get("author", "?")), int(16 * K), r.size.x * 0.55, 700), int(16 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	var rating := float(it.get("rating", 0.0))
	CK.stars(c, Vector2(14 * K, cover_h + 62 * K), 8 * K, rating)
	CK.text(c, Vector2(110 * K, cover_h + 68 * K), "%.1f  (%d)" % [rating, int(it.get("votes", 0))], int(15 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	CK.icon(c, "eye", Vector2(r.size.x - 96 * K, cover_h + 62 * K), 16 * K, CK.GREY)
	CK.text(c, Vector2(r.size.x - 84 * K, cover_h + 68 * K), _short(int(it.get("plays", 0))), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	CK.icon(c, "cube", Vector2(r.size.x - 96 * K, cover_h + 24 * K), 14 * K, CK.GREY)
	CK.text(c, Vector2(r.size.x - 84 * K, cover_h + 30 * K), "%d" % int(it.get("objs", 0)), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

static func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 1000:
		return "%.1fK" % (n / 1000.0)
	return str(n)

func _draw_discover() -> void:
	_draw_header()
	var K := k()
	var sr: Rect2 = _rects.get("search", Rect2())
	if sr.size != Vector2.ZERO:
		CK.icon(self, "search", Vector2(sr.end.x - 24 * K, sr.get_center().y), 20 * K, CK.GREY)
	var cy := size.y * 0.5
	match String(_disc.state):
		"loading", "idle":
			var t := Time.get_ticks_msec() / 1000.0
			draw_arc(Vector2(size.x * 0.5, cy - 10 * K), 26 * K, t * 5.0, t * 5.0 + 4.2, 32, CK.YEL, 5 * K, true)
			CK.text(self, Vector2(0, cy + 50 * K), "CARGANDO MAPAS DE LA COMUNIDAD…", int(18 * K), CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, size.x, 700)
			queue_redraw()
		"error":
			CK.icon(self, "globe", Vector2(size.x * 0.5, cy - 50 * K), 54 * K, CK.ORANGE)
			CK.text(self, Vector2(0, cy + 16 * K), String(_disc.error).to_upper(), int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 800)
		"empty":
			CK.icon(self, "heart_o" if disc_sort == "fav" else "search", Vector2(size.x * 0.5, cy - 40 * K), 50 * K, CK.GREY)
			CK.text(self, Vector2(0, cy + 30 * K), String(_disc.error), int(19 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x, 600)

# ------------------------------------------------------------------ ficha de un mapa

func _build_detail() -> void:
	var K := k()
	var it := _detail
	var r := Rect2(size.x * 0.5 - 540 * K, 60 * K, 1080 * K, size.y - 100 * K)
	if r.size.x > size.x - 30 * K:
		r = Rect2(15 * K, 40 * K, size.x - 30 * K, size.y - 70 * K)
	_layer(func(c: CK.Card, _pt: float): _paint_detail(c, r), func():
		modal = ""
		_rebuild())
	_card(r, func(_c: CK.Card, _pt: float): pass, Callable()).mouse_filter = Control.MOUSE_FILTER_STOP
	_b("", "close", "ghost", Rect2(r.end.x - 54 * K, r.position.y + 10 * K, 44 * K, 44 * K), func():
		modal = ""
		_rebuild())
	var fx := r.position.x + r.size.x * 0.56
	var fw := r.end.x - fx - 24 * K
	var by := r.end.y - 76 * K
	_b("JUGAR", "play", "pri", Rect2(fx, by, fw * 0.5 - 5 * K, 56 * K), func(): _play_remote(it), self, int(24 * K))
	_b("CLASIFICACIÓN", "trophy", "sec", Rect2(fx + fw * 0.5 + 5 * K, by, fw * 0.5 - 5 * K, 56 * K), func(): mode.enter_ranks(it), self, int(19 * K))
	var mid := String(it.get("id", ""))
	var fav := CreatorStore.favorites().has(mid)
	_b("EN FAVORITOS" if fav else "AÑADIR A FAVORITOS", "heart" if fav else "heart_o", "nav", Rect2(fx, by - 56 * K, fw * 0.5 - 5 * K, 46 * K), func():
		CreatorStore.toggle_favorite(mid)
		_rebuild(), self, int(16 * K))
	var cb := _b("COPIAR Y EDITAR", "copy", "nav", Rect2(fx + fw * 0.5 + 5 * K, by - 56 * K, fw * 0.5 - 5 * K, 46 * K), func(): _copy_remote(it), self, int(16 * K))
	cb.enabled = bool(it.get("allow_copy", false))

func _paint_detail(c: CK.Card, r: Rect2) -> void:
	var K := k()
	var it := _detail
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.01, 0.02, 0.05, 0.65))
	CK.glass(c, r, K, 18.0, Color(0.55, 0.68, 0.95, 0.3), 0.98)
	var cw := r.size.x * 0.56 - 44 * K
	var cr := Rect2(r.position + Vector2(24, 24) * K, Vector2(cw, cw * 9.0 / 16.0))
	var tex: Texture2D = _covers.get(String(it.get("id", "")))
	if tex:
		CK.cover_tex(c, tex, cr)
	else:
		CK.placeholder(c, cr, K, "cube")
	var d := int(it.get("diff", 2))
	CK.badge(c, cr.position + Vector2(12, 12) * K, CK.diff_name(d), int(15 * K), CK.diff_color(d), Color(0.03, 0.04, 0.08), K)
	# datos bajo la portada
	var y := cr.end.y + 40 * K
	var stats := [["star", "%.1f" % float(it.get("rating", 0.0)), "%d VOTOS" % int(it.get("votes", 0))], ["eye", _short(int(it.get("plays", 0))), "PARTIDAS"],
		["cube", str(int(it.get("objs", 0))), "PIEZAS"], ["clock", CK.ago(int(it.get("updated", 0))).to_upper(), "ACTUALIZADO"]]
	var sw := cw / stats.size()
	for i in stats.size():
		var sx := cr.position.x + i * sw
		CK.icon(c, String(stats[i][0]), Vector2(sx + 14 * K, y - 8 * K), 18 * K, CK.YEL)
		CK.text(c, Vector2(sx + 30 * K, y), CK.clip(String(stats[i][1]), int(20 * K), sw - 34 * K, 800), int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		CK.text(c, Vector2(sx + 30 * K, y + 20 * K), String(stats[i][2]), int(12 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	# columna derecha
	var fx := r.position.x + r.size.x * 0.56
	var fw := r.end.x - fx - 60 * K
	CK.title(c, Vector2(fx, r.position.y + 62 * K), CK.clip(String(it.get("name", "")).to_upper(), int(36 * K), fw, 800), int(36 * K), CK.WHITE, int(3 * K))
	CK.icon(c, "user", Vector2(fx + 10 * K, r.position.y + 90 * K), 16 * K, CK.CYAN)
	CK.text(c, Vector2(fx + 26 * K, r.position.y + 96 * K), "POR " + String(it.get("author", "?")).to_upper(), int(17 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.stars(c, Vector2(fx, r.position.y + 124 * K), 10 * K, float(it.get("rating", 0.0)))
	var tx := fx
	var ty := r.position.y + 150 * K
	for t in it.get("tags", []):
		var w := CK.badge(c, Vector2(tx, ty), String(t), int(13 * K), CK.NAVY_SOFT, CK.WHITE, K)
		tx += w + 6 * K
	var desc := String(it.get("desc", ""))
	c.draw_multiline_string(CK.font(500), Vector2(fx, ty + 60 * K), desc if desc != "" else "El creador no ha añadido descripción.", HORIZONTAL_ALIGNMENT_LEFT,
		r.end.x - fx - 24 * K, int(18 * K), 6, Color(CK.WHITE, 0.85 if desc != "" else 0.5))

# ================================================================== clasificación

func _load_ranks() -> void:
	_req += 1
	var my := _req
	_ranks = {"state": "loading", "rows": [], "me": null, "total": 0, "error": ""}
	_rebuild()
	var d := await CreatorNet.scores(String(mode.remote.get("id", "")), rank_scope)
	if not is_instance_valid(self) or my != _req or screen != "ranks":
		return
	if d.has("error"):
		_ranks = {"state": "error", "rows": [], "me": null, "total": 0, "error": String(d.error)}
	else:
		var rows: Array = d.get("rows", [])
		_ranks = {"state": "empty" if rows.is_empty() else "ok", "rows": rows, "me": d.get("me"), "total": int(d.get("total", 0)), "error": ""}
	_rebuild()

func _build_ranks() -> void:
	var K := k()
	_build_header("CLASIFICACIÓN")
	var it := mode.remote
	var lr := Rect2(28 * K, 100 * K, 380 * K, size.y - 124 * K)
	_rects["rank_left"] = lr
	_b("JUGAR", "play", "pri", Rect2(lr.position.x + 16 * K, lr.end.y - 70 * K, lr.size.x - 32 * K, 54 * K), func(): _play_remote(it), self, int(24 * K))
	var rx := lr.end.x + 24 * K
	var x := rx
	for s in [["global", "GLOBAL", "globe"], ["week", "ESTA SEMANA", "clock"], ["mine", "MIS TIEMPOS", "user"]]:
		var id: String = s[0]
		var w := CK.tw(String(s[1]), int(17 * K), 700) + 64 * K
		var b := _b(String(s[1]), String(s[2]), "chip", Rect2(x, 100 * K, w, 44 * K), func():
			rank_scope = id
			_load_ranks(), self, int(17 * K))
		b.on = rank_scope == id
		x += w + 8 * K
	if String(_ranks.state) == "error":
		_b("REINTENTAR", "redo", "sec", Rect2(rx + (size.x - rx) * 0.5 - 110 * K, size.y * 0.5 + 40 * K, 220 * K, 52 * K), func(): _load_ranks(), self, int(19 * K))
	if String(_ranks.state) != "ok":
		return
	var area := Rect2(rx, 160 * K, size.x - rx - 28 * K, size.y - 160 * K - (78 * K if _ranks.me != null else 20 * K))
	var sc := _scroll("ranks", area)
	var rows: Array = _ranks.rows
	for i in rows.size():
		var row: Dictionary = rows[i]
		_card(Rect2(0, i * 62 * K, area.size.x, 56 * K), func(c: CK.Card, _pt: float): _paint_rank_row(c, row), Callable(), sc.content)
	_scroll_done(sc, rows.size() * 62 * K)

func _paint_rank_row(c: CK.Card, row: Dictionary) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var me := bool(row.get("me", false))
	CK.panel(c, r, K, Color(CK.YEL, 0.16) if me else CK.NAVY, Color(CK.YEL, 0.7) if me else CK.EDGE, 10, false)
	var pos := int(row.get("pos", 0))
	var medal: Color = [CK.YEL, Color(0.82, 0.86, 0.92), Color(0.86, 0.55, 0.3)][pos - 1] if pos >= 1 and pos <= 3 and rank_scope != "mine" else CK.NAVY_SOFT
	var pr := Rect2(10 * K, 8 * K, 54 * K, 40 * K)
	CK.panel(c, pr, K, medal, Color(0, 0, 0, 0), 8, false)
	CK.text_in(c, pr, str(pos), int(22 * K), Color(0.05, 0.06, 0.1) if pos <= 3 and rank_scope != "mine" else CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800)
	var nm := String(row.get("name", "?"))
	var hue := float(nm.hash() % 360) / 360.0
	c.draw_circle(Vector2(94 * K, r.size.y * 0.5), 20 * K, Color.from_hsv(absf(hue), 0.55, 0.85))
	CK.text_in(c, Rect2(74 * K, 0, 40 * K, r.size.y), nm.left(1).to_upper(), int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800)
	CK.text_in(c, Rect2(128 * K, 0, r.size.x - 300 * K, r.size.y), CK.clip(nm.to_upper(), int(20 * K), r.size.x - 300 * K, 800) + ("  (TÚ)" if me and rank_scope != "mine" else ""), int(20 * K), CK.YEL if me else CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 800)
	CK.icon(c, "timer", Vector2(r.size.x - 150 * K, r.size.y * 0.5), 20 * K, CK.GREY)
	CK.text_in(c, Rect2(r.size.x - 134 * K, 0, 120 * K, r.size.y), ChallengePark.fmt(float(row.get("time", 0.0))), int(22 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 800)

func _draw_ranks() -> void:
	_draw_header()
	var K := k()
	var it := mode.remote
	var lr: Rect2 = _rects.get("rank_left", Rect2())
	CK.glass(self, lr, K, 16.0, Color(0.55, 0.68, 0.95, 0.3), 0.98)
	var cr := Rect2(lr.position + Vector2(16, 16) * K, Vector2(lr.size.x - 32 * K, (lr.size.x - 32 * K) * 9.0 / 16.0))
	var tex: Texture2D = _covers.get(String(it.get("id", "")))
	if tex:
		CK.cover_tex(self, tex, cr)
	else:
		CK.placeholder(self, cr, K, "trophy")
	CK.text(self, Vector2(cr.position.x, cr.end.y + 34 * K), CK.clip(String(it.get("name", "")).to_upper(), int(26 * K), cr.size.x, 800), int(26 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.text(self, Vector2(cr.position.x, cr.end.y + 58 * K), "POR " + String(it.get("author", "?")).to_upper(), int(16 * K), CK.CYAN, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	var rec = SaveData.get_record("creator_" + String(mode.map.get("id", "")), null) if not mode.map.is_empty() else null
	var yy := cr.end.y + 96 * K
	CK.icon(self, "trophy", Vector2(cr.position.x + 12 * K, yy - 7 * K), 18 * K, CK.YEL)
	CK.text(self, Vector2(cr.position.x + 30 * K, yy), "PARTICIPANTES: %d" % int(_ranks.total) if String(_ranks.state) == "ok" else "", int(17 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
	if rec != null:
		CK.text(self, Vector2(cr.position.x + 30 * K, yy + 28 * K), "TU RÉCORD EN ESTE DISPOSITIVO: %s" % CK.fmt_t(rec), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	var rx := lr.end.x + 24 * K
	var cx := rx + (size.x - rx) * 0.5
	match String(_ranks.state):
		"loading", "idle":
			var t := Time.get_ticks_msec() / 1000.0
			draw_arc(Vector2(cx, size.y * 0.5), 26 * K, t * 5.0, t * 5.0 + 4.2, 32, CK.YEL, 5 * K, true)
			queue_redraw()
		"error":
			CK.text(self, Vector2(rx, size.y * 0.5 + 10 * K), String(_ranks.error).to_upper(), int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x - rx, 800)
		"empty":
			CK.icon(self, "trophy", Vector2(cx, size.y * 0.5 - 30 * K), 50 * K, CK.GREY)
			CK.text(self, Vector2(rx, size.y * 0.5 + 40 * K), "Nadie ha completado este mapa todavía. ¡Sé el primero!" if rank_scope != "mine" else "Aún no has completado este mapa.", int(19 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, size.x - rx, 600)
		"ok":
			if _ranks.me != null and rank_scope != "mine":
				var me: Dictionary = _ranks.me
				var br := Rect2(rx, size.y - 70 * K, size.x - rx - 28 * K, 54 * K)
				CK.panel(self, br, K, Color(CK.YEL, 0.18), Color(CK.YEL, 0.8), 12, true)
				CK.text_in(self, Rect2(br.position.x + 20 * K, br.position.y, br.size.x, br.size.y), "TU POSICIÓN:  %dº DE %d" % [int(me.get("pos", 0)), int(_ranks.total)], int(20 * K), CK.YEL, HORIZONTAL_ALIGNMENT_LEFT, 800)
				CK.text_in(self, Rect2(br.position.x, br.position.y, br.size.x - 20 * K, br.size.y), ChallengePark.fmt(float(me.get("time", 0.0))), int(22 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 800)

# ================================================================== dibujo y entrada

func _draw() -> void:
	match screen:
		"home": _draw_home()
		"maps": _draw_maps()
		"edit":
			if editor:
				_draw_edit()
		"publish": _draw_publish()
		"play": _draw_play()
		"discover": _draw_discover()
		"ranks": _draw_ranks()

func _draw_top() -> void:
	if _toast_t <= 0.0 or _toast == "":
		return
	var K := k()
	var fs := int(18 * K)
	var w := minf(CK.tw(_toast, fs, 700) + 70 * K, size.x - 40 * K)
	var tr := Rect2(size.x * 0.5 - w * 0.5, size.y - 150 * K, w, 48 * K)
	var a := clampf(_toast_t * 3.0, 0.0, 1.0)
	CK.panel(_top, tr, K, Color(CK.NAVY_DEEP, 0.95 * a), Color(_toast_col, 0.7 * a), 24, true)
	_top.draw_circle(tr.position + Vector2(26 * K, 24 * K), 6 * K, Color(_toast_col, a))
	CK.text_in(_top, Rect2(tr.position.x + 40 * K, tr.position.y, w - 52 * K, tr.size.y), CK.clip(_toast, fs, w - 60 * K, 700), fs, Color(CK.WHITE, a), HORIZONTAL_ALIGNMENT_LEFT, 700)

func _gui_input(e: InputEvent) -> void:
	if screen != "edit" or editor == null or modal != "":
		return
	var p := Vector2.ZERO
	if e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag:
		p = e.position
	# los paneles se tragan los toques (no se edita a través de ellos)
	var start: bool = (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
	if start:
		for key in _rects:
			if (_rects[key] as Rect2).has_point(p):
				accept_event()
				return
	if editor.handle_input(e):
		accept_event()
