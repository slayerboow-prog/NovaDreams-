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
const LIB_CATS := [["all", "TODO", "all"], ["arch", "ARQUITECT.", "arch"], ["plat", "PLATAFORMAS", "plat"], ["park", "PARKOUR", "park"],
	["dyn", "OBSTÁCULOS", "obst"], ["env", "ENTORNO", "env"], ["fn", "FUNCIONALES", "func"]]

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
	var b := _b("", ico, "nav", r, cb, parent, int(15 * k()))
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
	_b("CREAR NUEVO", "plus", "pri", Rect2(size.x - 248 * K, 90 * K, 220 * K, 52 * K), func(): mode.new_project(), self, int(22 * K))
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
				func(): mode.new_project(), sc.content)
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

func _compact() -> bool:
	return size.x / k() < 1340.0

func _build_edit() -> void:
	if editor == null:
		return
	var K := k()
	var W := size.x
	var bh := 60.0 * K
	_rects["top"] = Rect2(0, 0, W, 72 * K)
	_b("", "back", "nav", Rect2(12 * K, 10 * K, 48 * K, 52 * K), func(): mode.exit_to_projects())
	# nombre (abre los ajustes del mapa) y estado de guardado
	var nm := String(mode.map.name).to_upper()
	var nw := clampf(CK.tw(nm, int(20 * K), 800) + 70 * K, 170 * K, 300 * K)
	_card(Rect2(70 * K, 10 * K, nw, 52 * K), func(c: CK.Card, pt: float):
		var r := Rect2(Vector2.ZERO, c.size)
		CK.panel(c, r, K, CK.NAVY_SOFT.lightened(0.08 * pt), CK.EDGE, 10, false)
		CK.text(c, Vector2(14 * K, 25 * K), CK.clip(nm, int(20 * K), r.size.x - 56 * K, 800), int(20 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		CK.text(c, Vector2(14 * K, 44 * K), "%d PIEZAS · AJUSTES" % mode.map.objs.size(), int(13 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
		CK.icon(c, "pencil", Vector2(r.size.x - 24 * K, r.size.y * 0.5), 20 * K, CK.YEL),
		func():
			modal = "map"
			_rebuild())
	var sx := 70 * K + nw + 8 * K
	var saved := not editor.dirty
	_card(Rect2(sx, 14 * K, 132 * K, 44 * K), func(c: CK.Card, pt: float):
		var r := Rect2(Vector2.ZERO, c.size)
		CK.panel(c, r, K, Color(CK.GREEN if saved else CK.ORANGE, 0.14 + 0.1 * pt), Color(CK.GREEN if saved else CK.ORANGE, 0.5), 22, false)
		CK.icon(c, "check_c" if saved else "dot", Vector2(22 * K, r.size.y * 0.5), 20 * K, CK.GREEN if saved else CK.ORANGE)
		CK.text_in(c, Rect2(38 * K, 0, r.size.x - 40 * K, r.size.y), "GUARDADO" if saved else "SIN GUARDAR", int(15 * K), CK.GREEN if saved else CK.ORANGE, HORIZONTAL_ALIGNMENT_LEFT, 800),
		func(): _save())
	# edición
	var acts := [["DESHACER", "undo", func(): editor.undo(), not editor.undo_stack.is_empty()],
		["REHACER", "redo", func(): editor.redo(), not editor.redo_stack.is_empty()],
		["COPIAR", "copy", func():
			editor.copy_sel()
			toast("Copiado: %d %s" % [editor.sel.size(), "pieza" if editor.sel.size() == 1 else "piezas"], CK.CYAN), not editor.sel.is_empty()],
		["PEGAR", "paste", func(): editor.paste(), not editor.clipboard.is_empty()],
		["ELIMINAR", "trash", func(): editor.delete_sel(), not editor.sel.is_empty()]]
	var right_w := (3 * 58.0 if _compact() else 128.0 + 172.0 + 150.0) * K + 3 * 8 * K
	var aw := 64.0 * K
	var ax := maxf(sx + 140 * K, (W - right_w - 12 * K + sx + 140 * K) * 0.5 - acts.size() * (aw + 4 * K) * 0.5)
	for a in acts:
		var b := _tb(String(a[0]), String(a[1]), Rect2(ax, 8 * K, aw, 56 * K), a[2], false, bool(a[3]))
		b.style = "ghost"
		ax += aw + 4 * K
	# guardar · probar · publicar
	var rx := W - 12 * K
	var rights := [["PUBLICAR", "rocket", "pri", 150.0, func(): _go_publish()], ["PROBAR MAPA", "play", "sec", 172.0, func(): _try_play()],
		["GUARDAR", "save", "nav", 128.0, func(): _save()]]
	for e in rights:
		if _compact():
			rx -= 58 * K
			var tb := _tb(String(e[0]).split(" ")[0], String(e[1]), Rect2(rx, 8 * K, 58 * K, 56 * K), e[4])
			tb.style = String(e[2])
		else:
			rx -= float(e[3]) * K
			_b(String(e[0]), String(e[1]), String(e[2]), Rect2(rx, 12 * K, float(e[3]) * K, 48 * K), e[4], self, int(18 * K))
		rx -= 8 * K
	# biblioteca
	if lib_open:
		_build_lib()
	else:
		var r := Rect2(10 * K, 82 * K, 58 * K, 150 * K)
		_rects["lib_tab"] = r
		_card(r, func(c: CK.Card, pt: float):
			var rr := Rect2(Vector2.ZERO, c.size)
			CK.panel(c, rr, K, CK.NAVY.lightened(0.08 * pt), CK.EDGE, 12, true)
			CK.icon(c, "layers", Vector2(rr.size.x * 0.5, 30 * K), 26 * K, CK.YEL)
			c.draw_set_transform(Vector2(rr.size.x * 0.5 + 6 * K, rr.size.y - 14 * K), -PI * 0.5, Vector2.ONE)
			CK.text(c, Vector2.ZERO, "BIBLIOTECA", int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800, false)
			c.draw_set_transform(Vector2.ZERO),
			func():
				lib_open = true
				_rebuild())
	# propiedades
	if not editor.sel.is_empty():
		if props_open:
			_build_props()
		else:
			var r2 := Rect2(W - 68 * K, 82 * K, 58 * K, 150 * K)
			_rects["props_tab"] = r2
			_card(r2, func(c: CK.Card, pt: float):
				var rr := Rect2(Vector2.ZERO, c.size)
				CK.panel(c, rr, K, CK.NAVY.lightened(0.08 * pt), CK.EDGE, 12, true)
				CK.icon(c, "gear", Vector2(rr.size.x * 0.5, 30 * K), 26 * K, CK.YEL)
				c.draw_set_transform(Vector2(rr.size.x * 0.5 + 6 * K, rr.size.y - 14 * K), -PI * 0.5, Vector2.ONE)
				CK.text(c, Vector2.ZERO, "PROPIEDADES", int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800, false)
				c.draw_set_transform(Vector2.ZERO),
				func():
					props_open = true
					_rebuild())
	_build_toolbar()

func _view_rect() -> Rect2:
	var K := k()
	var l := (350 * K) if lib_open else 76 * K
	var r := size.x - ((322 * K) if (editor and not editor.sel.is_empty() and props_open) else (76 * K if editor and not editor.sel.is_empty() else 10 * K))
	return Rect2(l, 72 * K, r - l, size.y - 72 * K)

func _build_toolbar() -> void:
	var K := k()
	var has := not editor.sel.is_empty()
	var tools := [["MOVER", "move", "move"], ["ROTAR", "rotate", "rotate"], ["ESCALAR", "scale", "scale"], ["ALTURA", "height", "height"]]
	var acts := [["DUPLICAR", "dup", func(): editor.duplicate_sel(), has],
		["MULTI", "multi", func():
			editor.multi = not editor.multi
			toast("Selección múltiple: toca varias piezas" if editor.multi else "Selección simple", CK.CYAN)
			_rebuild(), true],
		["DESAGRUPAR" if has and editor.sel_grouped() else "AGRUPAR", "ungroup" if has and editor.sel_grouped() else "group", func(): _toggle_group(), has and (editor.sel.size() > 1 or editor.sel_grouped())],
		["SOLTAR", "drop", func(): editor.drop_sel(), has],
		["CENTRAR", "focus", func(): editor.focus_selection(), has]]
	var bw := 66.0 * K
	var n := tools.size() + acts.size() + 1
	var w := n * (bw + 4 * K) + 2 * 14 * K + 8 * K
	var vr := _view_rect()
	var x := vr.get_center().x - w * 0.5
	x = clampf(x, vr.position.x + 6 * K, maxf(vr.end.x - w - 6 * K, vr.position.x + 6 * K))
	var y := size.y - 80 * K
	_rects["toolbar"] = Rect2(x, y, w, 72 * K)
	x += 8 * K
	for t in tools:
		var id: String = t[2]
		_tb(String(t[0]), String(t[1]), Rect2(x, y + 7 * K, bw, 58 * K), func():
			editor.tool = id
			editor.scale_axis = "all"
			_rebuild(), editor.tool == id, has)
		x += bw + 4 * K
	x += 14 * K
	for a in acts:
		var b := _tb(String(a[0]), String(a[1]), Rect2(x, y + 7 * K, bw, 58 * K), a[2], String(a[1]) == "multi" and editor.multi, bool(a[3]))
		b.set_meta("act", String(a[1]))
		x += bw + 4 * K
	x += 14 * K
	_tb(_grid_txt(), "grid", Rect2(x, y + 7 * K, bw, 58 * K), func():
		editor.cycle_grid()
		toast("Cuadrícula: %s" % _grid_txt(), CK.CYAN)
		_rebuild(), editor.grid_step() > 0.0)

func _toggle_group() -> void:
	if editor.sel_grouped():
		editor.ungroup_sel()
	else:
		editor.group_sel()

func _grid_txt() -> String:
	var g := editor.grid_step()
	return "LIBRE" if g <= 0.0 else ("%s m" % String.num(g, 2).trim_suffix("0").trim_suffix(".") if g < 1.0 else "%d m" % int(g))

func _save() -> void:
	var ok := mode.save_now()
	toast("Mapa guardado" if ok else "No se pudo guardar", CK.GREEN if ok else CK.RED)
	_rebuild()

func _try_play() -> void:
	var errs := CreatorMap.validate(mode.map)
	if not errs.is_empty():
		toast(String(errs[0]), CK.RED)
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
	var r := Rect2(10 * K, 82 * K, 330 * K, size.y - 92 * K)
	_rects["lib"] = r
	_b("", "chev_l", "ghost", Rect2(r.end.x - 48 * K, r.position.y + 8 * K, 40 * K, 40 * K), func():
		lib_open = false
		_rebuild())
	# categorías (columna)
	var cy := r.position.y + 56 * K
	var ch := minf(66.0 * K, (r.size.y - 66 * K) / LIB_CATS.size() - 4 * K)
	for c in LIB_CATS:
		var id: String = c[0]
		var b := _tb(String(c[1]), String(c[2]), Rect2(r.position.x + 8 * K, cy, 72 * K, ch), func():
			lib_cat = id
			_scrolls["lib"] = 0.0
			_rebuild(), lib_cat == id)
		b.font_size = int(14 * K)
		cy += ch + 4 * K
	# rejilla de piezas
	var detail_h := 176.0 * K if lib_pick != "" else 0.0
	var gr := Rect2(r.position.x + 88 * K, r.position.y + 56 * K, r.size.x - 96 * K, r.size.y - 64 * K - detail_h)
	var sc := _scroll("lib", gr)
	var items := _lib_items()
	var tw := (gr.size.x - 8 * K) * 0.5
	var th := tw * 0.92
	for i in items.size():
		var t: String = items[i]
		var tr := Rect2((i % 2) * (tw + 8 * K), (i / 2) * (th + 8 * K), tw, th)
		_card(tr, func(c: CK.Card, pt: float): _paint_tile(c, pt, t), func(): _tile_tap(t), sc.content, t)
	_scroll_done(sc, ceili(items.size() / 2.0) * (th + 8 * K))
	if lib_pick != "":
		var dr := Rect2(r.position.x + 8 * K, r.end.y - detail_h, r.size.x - 16 * K, detail_h - 8 * K)
		_rects["lib_detail"] = dr
		_b("AÑADIR", "plus", "pri", Rect2(dr.end.x - 150 * K, dr.end.y - 54 * K, 142 * K, 46 * K), func(): _add_piece(lib_pick), self, int(20 * K))

func _tile_tap(t: String) -> void:
	if lib_pick == t:
		_add_piece(t)
	else:
		lib_pick = t
		_rebuild()

func _paint_tile(c: CK.Card, pt: float, t: String) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var on := lib_pick == t
	var d := CreatorCatalog.info(t)
	CK.panel(c, r, K, (CK.NAVY_HI if on else CK.NAVY_SOFT).lightened(0.08 * pt), Color(CK.YEL, 0.9) if on else Color(1, 1, 1, 0.08), 10, false)
	c.draw_rect(Rect2(10 * K, 0, r.size.x - 20 * K, 3 * K), CreatorCatalog.cat_color(String(d.cat)))
	var tex: Texture2D = _thumbs.get(t)
	var ir := Rect2(6 * K, 6 * K, r.size.x - 12 * K, r.size.y - 34 * K)
	if tex:
		CK.fit_tex(c, tex, ir)
	else:
		c.draw_rect(Rect2(ir.get_center() - Vector2(20, 20) * K, Vector2(40, 40) * K), CreatorCatalog.mat_color(String(d.mat)))
	CK.text(c, Vector2(4 * K, r.size.y - 10 * K), CK.clip(String(d.name).to_upper(), int(14 * K), r.size.x - 8 * K, 700), int(14 * K), CK.YEL if on else CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8 * K, 700)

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
	CK.panel(self, r, K, CK.NAVY, CK.EDGE, 14, true)
	CK.icon(self, "layers", r.position + Vector2(26 * K, 28 * K), 22 * K, CK.YEL)
	CK.text(self, r.position + Vector2(46 * K, 36 * K), "BIBLIOTECA", int(22 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	CK.text(self, r.position + Vector2(160 * K, 36 * K), "%d PIEZAS" % _lib_items().size(), int(14 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)
	draw_line(r.position + Vector2(10 * K, 52 * K), Vector2(r.end.x - 10 * K, r.position.y + 52 * K), Color(1, 1, 1, 0.08), 1.0)
	if _rects.has("lib_detail"):
		var dr: Rect2 = _rects["lib_detail"]
		var d := CreatorCatalog.info(lib_pick)
		CK.panel(self, dr, K, CK.NAVY_DEEP, Color(CK.YEL, 0.5), 12, false)
		var tr := Rect2(dr.position + Vector2(8, 8) * K, Vector2(104, 104) * K)
		CK.panel(self, tr, K, CK.NAVY_SOFT, Color(0, 0, 0, 0), 10, false)
		CK.fit_tex(self, _thumbs.get(lib_pick), tr)
		var tx := tr.end.x + 12 * K
		var tw := dr.end.x - tx - 8 * K
		CK.text(self, Vector2(tx, dr.position.y + 30 * K), CK.clip(String(d.name).to_upper(), int(21 * K), tw, 800), int(21 * K), CK.YEL, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
		CK.text(self, Vector2(tx, dr.position.y + 50 * K), String(CreatorCatalog.cat_name(String(d.cat))), int(13 * K), CreatorCatalog.cat_color(String(d.cat)), HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
		draw_multiline_string(CK.font(500), Vector2(tx, dr.position.y + 72 * K), CreatorCatalog.desc(lib_pick), HORIZONTAL_ALIGNMENT_LEFT, tw, int(15 * K), 3, Color(CK.WHITE, 0.85))
		var s: Vector3 = d.size
		CK.icon(self, "cube", Vector2(dr.position.x + 20 * K, dr.end.y - 31 * K), 18 * K, CK.GREY)
		CK.text(self, Vector2(dr.position.x + 36 * K, dr.end.y - 24 * K), "%s × %s × %s m" % [_m(s.x), _m(s.y), _m(s.z)], int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

static func _m(v: float) -> String:
	return String.num(v, 2).trim_suffix("0").trim_suffix("0").trim_suffix(".")

# ------------------------------------------------------------------ propiedades

func _build_props() -> void:
	var K := k()
	var objs := editor.selected_objs()
	if objs.is_empty():
		return
	var o: Dictionary = objs[0]
	var d := CreatorCatalog.info(String(o.t))
	var r := Rect2(size.x - 312 * K, 82 * K, 302 * K, size.y - 92 * K)
	_rects["props"] = r
	_b("", "chev_r", "ghost", Rect2(r.end.x - 48 * K, r.position.y + 8 * K, 40 * K, 40 * K), func():
		props_open = false
		_rebuild())
	var sc := _scroll("props", Rect2(r.position.x + 10 * K, r.position.y + 112 * K, r.size.x - 20 * K, r.size.y - 120 * K))
	var cw := sc.size.x
	var y := 0.0
	var labels: Array = []
	var g := editor.grid_step()
	var pstep := g if g > 0.0 else 0.1
	var sections := [["POSICIÓN", [["X", "px", pstep, CK.AX_X], ["Y", "py", pstep * 0.5 if g > 0.0 else 0.05, CK.AX_Y], ["Z", "pz", pstep, CK.AX_Z]]],
		["ROTACIÓN", [["X", "rx", 15.0, CK.AX_X], ["Y", "ry", 15.0, CK.AX_Y], ["Z", "rz", 15.0, CK.AX_Z]]]]
	var axes := String(d.get("axes", "xyz"))
	var sst := pstep * 0.5 if g > 0.0 else 0.05
	sections.append(["TAMAÑO", [["X", "sx", sst, CK.AX_X], ["Y", "sy", sst, CK.AX_Y], ["Z", "sz", sst, CK.AX_Z]]])
	for sec in sections:
		labels.append([y, String(sec[0])])
		y += 26 * K
		var cwi := (cw - 12 * K) / 3.0
		var i := 0
		for f2 in sec[1]:
			var fld: String = f2[1]
			var stp: float = f2[2]
			var col: Color = f2[3]
			var axl: String = f2[0]
			var enabled := not fld.begins_with("s") or fld.substr(1) in axes
			var cell := _card(Rect2(i * (cwi + 6 * K), y, cwi, 50 * K), func(c: CK.Card, pt: float): _paint_cell(c, pt, axl, col, _val(fld), enabled),
				func(): pass, sc.content)
			if enabled:
				cell.pressed.connect(func():
					var left: bool = cell._start.x < cell.size.x * 0.5
					editor.nudge(fld, -stp if left else stp))
			else:
				cell.enabled = false
			i += 1
		y += 60 * K
	# acabado
	labels.append([y, "MATERIAL"])
	y += 26 * K
	var mats: Array = d.get("mats", [])
	var sw := (cw - 5 * 6 * K) / 6.0
	for j in mats.size():
		var mm: String = mats[j]
		var sr := Rect2((j % 6) * (sw + 6 * K), y + (j / 6) * (sw + 6 * K), sw, sw)
		_card(sr, func(c: CK.Card, pt: float):
			var rr := Rect2(Vector2.ZERO, c.size)
			var on := String(o.get("m", "")) == mm
			CK.panel(c, rr, K, CreatorCatalog.mat_color(mm), CK.YEL if on else Color(1, 1, 1, 0.2), 8, false)
			c.draw_circle(rr.get_center(), rr.size.x * 0.22, Color(0, 0, 0, 0.55 if on else 0.0))
			CK.icon(c, "check", rr.get_center(), rr.size.x * 0.34, CK.YEL if on else Color(0, 0, 0, 0)),
			func(): editor.set_material(mm), sc.content)
	y += ceili(mats.size() / 6.0) * (sw + 6 * K) + 10 * K
	# mecanismo
	var mech: Array = []
	if d.has("dyn"):
		for fl in CreatorCatalog.CFG_FIELDS.get(String(d.dyn), []):
			mech.append(fl)
	var fn := String(d.get("fn", ""))
	if not mech.is_empty() or fn in ["cp", "trigger"] or (d.has("dyn") and String(d.dyn) == "slide"):
		labels.append([y, "MECANISMO"])
		y += 26 * K
		for fl in mech:
			var key: String = fl[0]
			var stp2: float = fl[2]
			var lo: float = fl[3]
			var hi: float = fl[4]
			var lbl: String = fl[1]
			var cell2 := _card(Rect2(0, y, cw, 46 * K), func(c: CK.Card, pt: float): _paint_row(c, pt, lbl, String.num(float(o.c.get(key, lo)), 2)), func(): pass, sc.content)
			cell2.pressed.connect(func():
				var dv := -stp2 if cell2._start.x < cell2.size.x * 0.5 else stp2
				editor.set_cfg(key, clampf(float(o.c.get(key, lo)) + dv, lo, hi)))
			y += 52 * K
		if d.has("dyn") and String(d.dyn) == "slide":
			_b("EJE DEL RECORRIDO: %s" % String(o.c.get("axis", "x")).to_upper(), "swap", "nav", Rect2(0, y, cw, 42 * K), func():
				editor.set_cfg("axis", "z" if String(o.c.get("axis", "x")) == "x" else "x"), sc.content, int(16 * K))
			y += 50 * K
		if fn == "cp":
			var cell3 := _card(Rect2(0, y, cw, 46 * K), func(c: CK.Card, pt: float): _paint_row(c, pt, "ORDEN", str(int(o.c.get("n", 1)))), func(): pass, sc.content)
			cell3.pressed.connect(func():
				var n := int(o.c.get("n", 1)) + (-1 if cell3._start.x < cell3.size.x * 0.5 else 1)
				editor.set_cfg("n", clampi(n, 1, CreatorMap.MAX_CHECKPOINTS)))
			y += 52 * K
		if fn == "trigger":
			var acts := CreatorCatalog.TRIGGER_ACTIONS
			var cur := String(o.c.get("action", "boost"))
			var idx := 0
			for i2 in acts.size():
				if acts[i2][0] == cur:
					idx = i2
			var nxt: String = acts[(idx + 1) % acts.size()][0]
			_b("ACCIÓN: %s" % String(acts[idx][1]), "swap", "nav", Rect2(0, y, cw, 42 * K), func(): editor.set_cfg("action", nxt), sc.content, int(16 * K))
			y += 50 * K
	# acciones de la pieza
	y += 4 * K
	var bw := (cw - 12 * K) / 3.0
	_b("DUPLICAR", "dup", "nav", Rect2(0, y, bw, 44 * K), func(): editor.duplicate_sel(), sc.content, int(15 * K))
	_b("CENTRAR", "focus", "nav", Rect2(bw + 6 * K, y, bw, 44 * K), func(): editor.focus_selection(), sc.content, int(15 * K))
	_b("BORRAR", "trash", "danger", Rect2(2 * (bw + 6 * K), y, bw, 44 * K), func(): editor.delete_sel(), sc.content, int(15 * K))
	y += 56 * K
	var heads := labels.duplicate()
	var painter := _card(Rect2(0, 0, cw, y), func(c: CK.Card, _pt: float):
		for h in heads:
			CK.text(c, Vector2(0, float(h[0]) + 18 * K), String(h[1]), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800, false)
			c.draw_line(Vector2(CK.tw(String(h[1]), int(15 * K), 800) + 10 * K, float(h[0]) + 12 * K), Vector2(cw, float(h[0]) + 12 * K), Color(1, 1, 1, 0.08), 1.0),
		Callable(), sc.content)
	sc.content.move_child(painter, 0)
	_scroll_done(sc, y)

func _val(fld: String) -> String:
	var objs := editor.selected_objs()
	if objs.is_empty():
		return ""
	var o: Dictionary = objs[0]
	match fld.left(1):
		"p":
			var p := CreatorMap.obj_pos(o)
			return "%.2f" % {"x": p.x, "y": p.y, "z": p.z}[fld.substr(1)]
		"r":
			var r := CreatorMap.obj_rot(o)
			return "%d°" % int({"x": r.x, "y": r.y, "z": r.z}[fld.substr(1)])
		"s":
			var s := CreatorMap.obj_size(o)
			return "%.2f" % {"x": s.x, "y": s.y, "z": s.z}[fld.substr(1)]
	return ""

func _paint_cell(c: CK.Card, pt: float, ax: String, col: Color, val: String, enabled: bool) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	var a := 1.0 if enabled else 0.4
	CK.panel(c, r, K, Color(CK.NAVY_DEEP.lightened(0.1 * pt), CK.NAVY_DEEP.a * a), Color(col, 0.35 * a), 8, false)
	c.draw_rect(Rect2(0, 6 * K, 3 * K, r.size.y - 12 * K), Color(col, a))
	CK.text(c, Vector2(8 * K, 17 * K), ax, int(13 * K), Color(col, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 800, false)
	CK.text_in(c, Rect2(0, 6 * K, r.size.x, r.size.y), val, int(17 * K), Color(CK.WHITE, a), HORIZONTAL_ALIGNMENT_CENTER, 700)
	if enabled:
		CK.icon(c, "minus", Vector2(11 * K, r.size.y - 13 * K), 10 * K, Color(1, 1, 1, 0.45))
		CK.icon(c, "plus", Vector2(r.size.x - 11 * K, r.size.y - 13 * K), 10 * K, Color(1, 1, 1, 0.45))

func _paint_row(c: CK.Card, pt: float, lbl: String, val: String) -> void:
	var K := k()
	var r := Rect2(Vector2.ZERO, c.size)
	CK.panel(c, r, K, CK.NAVY_DEEP.lightened(0.1 * pt), CK.EDGE, 8, false)
	CK.icon(c, "minus", Vector2(22 * K, r.size.y * 0.5), 16 * K, CK.WHITE)
	CK.icon(c, "plus", Vector2(r.size.x - 22 * K, r.size.y * 0.5), 16 * K, CK.WHITE)
	CK.text_in(c, Rect2(44 * K, 0, r.size.x * 0.5, r.size.y), lbl, int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, 700)
	CK.text_in(c, Rect2(r.size.x * 0.5, 0, r.size.x * 0.5 - 46 * K, r.size.y), val, int(18 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 800)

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
	CK.panel(self, r, K, CK.NAVY, CK.EDGE, 14, true)
	var cc := CreatorCatalog.cat_color(String(d.cat))
	CK.text(self, r.position + Vector2(16 * K, 36 * K), "PROPIEDADES", int(22 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var pr := Rect2(r.position + Vector2(12 * K, 52 * K), Vector2(r.size.x - 24 * K, 54 * K))
	CK.panel(self, pr, K, CK.NAVY_DEEP, Color(cc, 0.45), 10, false)
	var tr := Rect2(pr.position + Vector2(4, 4) * K, Vector2(46, 46) * K)
	CK.panel(self, tr, K, CK.NAVY_SOFT, Color(0, 0, 0, 0), 8, false)
	CK.fit_tex(self, _thumbs.get(String(o.t)), tr)
	var ttl := String(d.name).to_upper()
	CK.text(self, Vector2(tr.end.x + 10 * K, pr.position.y + 24 * K), CK.clip(ttl, int(19 * K), pr.size.x - 70 * K, 800), int(19 * K), cc, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var sub := ("%d PIEZAS SELECCIONADAS" % objs.size()) if objs.size() > 1 else CreatorCatalog.cat_name(String(d.cat))
	if editor.sel_grouped():
		sub += " · GRUPO"
	CK.text(self, Vector2(tr.end.x + 10 * K, pr.position.y + 44 * K), sub, int(13 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)

# ------------------------------------------------------------------ visor

func _draw_edit() -> void:
	var K := k()
	var W := size.x
	CK.vgrad(self, Rect2(0, 0, W, 72 * K), Color(0.02, 0.035, 0.08, 0.97), Color(0.04, 0.06, 0.13, 0.93))
	draw_rect(Rect2(0, 72 * K, W, 2 * K), Color(CK.YEL, 0.75))
	var tb: Rect2 = _rects.get("toolbar", Rect2())
	if tb.size != Vector2.ZERO:
		CK.panel(self, tb, K, CK.NAVY, CK.EDGE, 16, true)
		var sep_x := tb.position.x + 8 * K + 4 * (70 * K) + 4 * K
		draw_line(Vector2(sep_x, tb.position.y + 14 * K), Vector2(sep_x, tb.end.y - 14 * K), Color(1, 1, 1, 0.12), 1.0)
		var sep2 := sep_x + 14 * K + 5 * (70 * K)
		draw_line(Vector2(sep2, tb.position.y + 14 * K), Vector2(sep2, tb.end.y - 14 * K), Color(1, 1, 1, 0.12), 1.0)
	_draw_lib()
	_draw_props()
	var vr := _view_rect()
	_draw_compass(Vector2(vr.end.x - 54 * K, vr.position.y + 58 * K), 34 * K)
	# indicador de la selección y ayuda
	var y := tb.position.y - 14 * K
	if not editor.sel.is_empty():
		var o: Dictionary = editor.selected_objs()[0]
		var p := CreatorMap.obj_pos(o)
		var s := CreatorMap.obj_size(o)
		var parts := [["X", "%.2f" % p.x, CK.AX_X], ["Y", "%.2f" % p.y, CK.AX_Y], ["Z", "%.2f" % p.z, CK.AX_Z]]
		var w := 300 * K + CK.tw("%s×%s×%s m" % [_m(s.x), _m(s.y), _m(s.z)], int(16 * K))
		var ir := Rect2(vr.position.x + 14 * K, y - 40 * K, w, 38 * K)
		CK.panel(self, ir, K, Color(CK.NAVY_DEEP, 0.85), CK.EDGE, 19, false)
		var x := ir.position.x + 14 * K
		for pp in parts:
			CK.text(self, Vector2(x, ir.position.y + 25 * K), String(pp[0]), int(15 * K), pp[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 800, false)
			CK.text(self, Vector2(x + 14 * K, ir.position.y + 25 * K), String(pp[1]), int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700, false)
			x += 80 * K
		CK.icon(self, "cube", Vector2(x + 6 * K, ir.position.y + 19 * K), 15 * K, CK.GREY)
		CK.text(self, Vector2(x + 20 * K, ir.position.y + 25 * K), "%s×%s×%s m" % [_m(s.x), _m(s.y), _m(s.z)], int(16 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 700, false)
		var hint: String = {"move": "ARRASTRA UNA FLECHA PARA MOVER EN SU EJE · ARRASTRA LA PIEZA PARA DESLIZARLA",
			"height": "ARRASTRA LA FLECHA VERDE O LA PIEZA ARRIBA / ABAJO",
			"rotate": "ARRASTRA EL ANILLO O LA PIEZA A LOS LADOS (15°)",
			"scale": "ARRASTRA LOS CUBOS DE CADA EJE · LA PIEZA ESCALA TODO"}.get(editor.tool, "")
		CK.text(self, Vector2(vr.position.x, ir.position.y - 12 * K), hint, int(14 * K), Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 700)
	else:
		CK.text(self, Vector2(vr.position.x, y - 10 * K), "TOCA UNA PIEZA PARA EDITARLA  ·  ARRASTRA PARA GIRAR LA VISTA  ·  DOS DEDOS PARA DESPLAZAR Y ACERCAR",
			int(14 * K), Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x, 700)

## Ejes del mundo vistos desde la cámara del editor
func _draw_compass(c: Vector2, r: float) -> void:
	if editor == null or editor.cam == null:
		return
	var K := k()
	draw_circle(c, r + 10 * K, Color(CK.NAVY_DEEP, 0.75))
	draw_arc(c, r + 10 * K, 0, TAU, 40, CK.EDGE, 1.2 * K, true)
	var inv := editor.cam.global_transform.basis.inverse()
	var ax := [[Vector3.RIGHT, CK.AX_X, "X"], [Vector3.UP, CK.AX_Y, "Y"], [Vector3.BACK, CK.AX_Z, "Z"]]
	ax.sort_custom(func(a, b): return (inv * (a[0] as Vector3)).z < (inv * (b[0] as Vector3)).z)
	for a in ax:
		var v: Vector3 = inv * (a[0] as Vector3)
		var e := c + Vector2(v.x, -v.y) * r
		draw_line(c, e, a[1], 3 * K, true)
		draw_circle(e, 9 * K, a[1])
		CK.text_in(self, Rect2(e - Vector2(9, 9) * K, Vector2(18, 18) * K), String(a[2]), int(12 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 800)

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
	CK.panel(c, r, K, CK.NAVY_DEEP, CK.EDGE, 16, true)
	CK.icon(c, "gear", r.position + Vector2(30 * K, 32 * K), 24 * K, CK.YEL)
	CK.text(c, r.position + Vector2(52 * K, 42 * K), "AJUSTES DEL MAPA", int(26 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var lbls := ["NOMBRE", "CIELO", "SUELO", "TAMAÑO", "MAR", "DIFICULTAD"]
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
	CK.panel(self, r, K, CK.NAVY_DEEP, CK.EDGE, 18, true)
	CK.title(self, r.position + Vector2(80 * K, 52 * K), "PUBLICAR MAPA", int(34 * K), CK.WHITE, int(3 * K))
	CK.text(self, r.position + Vector2(82 * K, 76 * K), "Comparte tu circuito con la comunidad de PROJECT FREERUN", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 500)
	draw_line(r.position + Vector2(20 * K, 88 * K), Vector2(r.end.x - 20 * K, r.position.y + 88 * K), Color(1, 1, 1, 0.08), 1.0)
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
	CK.text(self, Vector2(cr.position.x, y + 6 * K), "%d PIEZAS  ·  %d CHECKPOINTS  ·  AUTOR: %s" % [st.objs, st.cps, (Cups.player_name if Cups.player_name != "" else "Creador").to_upper()], int(14 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x, 600)
	# etiquetas del formulario
	var fx := cr.end.x + 36 * K
	var ry := r.position.y + 98 * K
	for l in [["NOMBRE", 0.0], ["DESCRIPCIÓN", 84.0], ["DIFICULTAD", 204.0], ["ETIQUETAS  (%d/%d)" % [(_pub.tags as Array).size(), CreatorMap.MAX_TAGS], 280.0]]:
		CK.text(self, Vector2(fx, ry + float(l[1]) * K - 4 * K), String(l[0]), int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	var tgy: Rect2 = _rects.get("pub_toggles_y", Rect2())
	CK.text(self, Vector2(fx, tgy.position.y - 8 * K), "VISIBILIDAD", int(15 * K), CK.GREY, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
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
	CK.panel(self, r, K, Color(CK.NAVY_DEEP, 0.86), CK.EDGE, 16, true)
	CK.hgrad(self, Rect2(r.position + Vector2(16 * K, r.size.y - 3 * K), Vector2(r.size.x - 32 * K, 3 * K)), Color(CK.YEL, 0.0), CK.YEL if pl.running else CK.BLUE)
	var lbl := "MODO DE PRUEBA" if testing else String(mode.map.name).to_upper()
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
	if pl.cp_total > 0:
		var cs := "CHECKPOINT %d/%d" % [pl.cp_reached.size(), pl.cp_total]
		var cw := CK.tw(cs, int(18 * K), 800) + 60 * K
		var cr := Rect2(r.end.x + 14 * K, r.position.y + 10 * K, cw, 48 * K)
		CK.panel(self, cr, K, Color(CK.NAVY_DEEP, 0.86), CK.EDGE, 12, true)
		CK.icon(self, "flag", Vector2(cr.position.x + 24 * K, cr.get_center().y), 20 * K, CK.CYAN if pl.cp_reached.size() < pl.cp_total else CK.GREEN)
		CK.text(self, Vector2(cr.position.x + 42 * K, cr.get_center().y + 7 * K), cs, int(18 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 800)
	if not pl.running and not pl.done:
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
	CK.panel(c, r, K, CK.NAVY_DEEP, Color(CK.YEL, 0.6), 18, true)
	CK.title(c, Vector2(r.position.x, r.position.y + 62 * K), "¡META!", int(48 * K), CK.YEL, int(4 * K), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	CK.text(c, Vector2(r.position.x, r.position.y + 132 * K), ChallengePark.fmt(float(_result.get("t", 0.0))), int(60 * K), CK.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 800)
	var sub := "¡NUEVO RÉCORD PERSONAL!" if bool(_result.get("best", false)) else ("RÉCORD %s" % CK.fmt_t(_result.get("prev")) if _result.get("prev") != null else "")
	if int(_result.get("falls", 0)) > 0:
		sub += "   ·   %d %s" % [int(_result.falls), "CAÍDA" if int(_result.falls) == 1 else "CAÍDAS"]
	CK.text(c, Vector2(r.position.x, r.position.y + 168 * K), sub, int(18 * K), CK.GREEN if bool(_result.get("best", false)) else CK.GREY, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 700)
	var testing := mode.play != null and mode.play.testing and mode.own
	var line := ""
	var col := CK.GREEN
	if testing:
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
	CK.panel(c, r, K, CK.NAVY.lightened(0.06 * pt), CK.EDGE, 14, true)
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
	CK.panel(c, r, K, CK.NAVY_DEEP, CK.EDGE, 18, true)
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
	CK.panel(self, lr, K, CK.NAVY, CK.EDGE, 16, true)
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
