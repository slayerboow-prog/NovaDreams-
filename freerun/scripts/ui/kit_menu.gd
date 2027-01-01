class_name KitMenu
extends Control
## Menú principal con el estilo de la hoja del usuario: logo PROJECT FREERUNN, lista de pinceladas
## (JUGAR, ONLINE, AJUSTES, TIENDA, LOGROS, SALIR) y las pantallas SELECCIONA UN MODO / UN MUNDO.
## La ciudad sigue viéndose detrás.

signal shop_requested
signal online_requested
signal achievements_requested

var ui: GameUI
var t := 0.0
var screen := "main"               # main · modes · origins · comp · gen · challenges · train
var hub: ModeHub                   # SELECCIONA UN MODO: una pantalla de arte por modalidad
var page := 0
var main_btns: Array = []
var back_btn: KitUI.Btn            # «VOLVER AL JUEGO» (si hay partida)
var nav_back: KitUI.Btn            # «‹ VOLVER» en las pantallas de selección
var cards: Array = []
var cabeza: KitUI.Rotulo           # título de cada pantalla de selección
var prev_btn: KitUI.Btn
var next_btn: KitUI.Btn
var _thumbs := {}
var portada: MenuPortada           # fondo vivo del menú principal
## Fondo de cada pantalla de selección: el arte de su modalidad
const FONDOS := {"origins": "../modes/origins", "challenges": "../modes/desafios", "comp": "../modes/competitivo", "gen": "../modes/competitivo", "train": "../modes/train"}

const PER_PAGE := 4
## Las modalidades (cada una con su pantalla, sus reglas y sus recompensas):
##   ORIGINS        la historia: capítulos y mundos de aventura, niveles, XP, habilidades
##   COMPETITIVO    competir: carrera, freestyle battle, tricking battle, parkour challenge, arena
##   DESAFÍOS       Parque Extremo: pruebas con obstáculos móviles + contrarreloj con fantasma
##   ENTRENAMIENTO  practicar sin presión: ciudad, industrial, playa, gimnasio, tricking, agua
## Competitivo: [id, título, color, arte]. hub:<modo> abre el hub online con esa disciplina.
const COMP := [
	["hub:race", "CARRERA\nDE PARKOUR", "ffd21f", "online"], ["hub:freestyle", "FREESTYLE\nBATTLE", "d43cff", "freestyle"],
	["hub:flip", "TRICKING\nBATTLE", "27c8ff", "tricking"], ["generated", "PARKOUR\nCHALLENGE", "ff7a3c", "circuit"],
	["freestyle", "FREESTYLE\n90 SEGUNDOS", "d43cff", "freestyle"],
	["cups", "CAMPEONATOS", "3ef08a", "online"],
]
## Desafíos: pruebas del Parque Extremo (ChallengePark) + contrarreloj por checkpoints
const CHALLENGES := [
	["challenge", "CONTRA-\nRRELOJ", "ffd21f"],
]
## Entrenamiento libre: mundos y las instalaciones de práctica
const TRAIN := [      # una sola Barcelona (pedido por el autor): se entra por El Gòtic. El resto de mundos y barrios sigue en el juego, pero no se ofrece aquí
	["bcn", "BARCELONA", "bcn:", "", "ffb347", "bcn_centro"],
]
## Circuito generado: dificultades (el entorno se elige al azar con la semilla)
const GEN_MODULES := [6, 8, 10, 12]      # más difícil = más largo (pide más resistencia)
const GEN_DIFFS := [["FÁCIL", "3ef08a"], ["NORMAL", "27c8ff"], ["DIFÍCIL", "ffd21f"], ["EXPERTO", "ff3c6e"]]

func setup(g: GameUI) -> void:
	ui = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # el arte grande se reduce sin dientes
	mouse_filter = Control.MOUSE_FILTER_STOP
	portada = MenuPortada.new()
	add_child(portada)
	var items := [["JUGAR", "play", func(): _go("modes")], ["ONLINE", "globe", func(): online_requested.emit()],
		["AJUSTES", "gear", func(): ui.open_settings()], ["TIENDA", "cart", func(): shop_requested.emit()],
		["LOGROS", "trophy", func(): achievements_requested.emit()]]
	if not OS.has_feature("web"):
		items.append(["SALIR", "exit", func(): get_tree().quit()])
	for i in items.size():
		var b := KitUI.Btn.new(items[i][0], items[i][1], i == 0)
		b.pressed.connect(items[i][2])
		add_child(b)
		main_btns.append(b)
	back_btn = KitUI.Btn.new("VOLVER AL JUEGO", "restart", false)
	back_btn.accent = KitUI.CYAN
	back_btn.pressed.connect(func():
		if ui.game and String(ui.game.last_mode) != "":
			ui.mode_selected.emit(String(ui.game.last_mode)))
	back_btn.visible = false
	add_child(back_btn)
	cabeza = KitUI.Rotulo.new()
	cabeza.visible = false
	add_child(cabeza)
	nav_back = KitUI.Btn.new("VOLVER", "chev_l", false)
	nav_back.pressed.connect(func(): _go("comp" if screen == "gen" else ("modes" if screen in ["train", "origins", "challenges", "comp"] else "main")))
	add_child(nav_back)
	prev_btn = KitUI.Btn.new("", "chev_l", false)
	prev_btn.pressed.connect(func(): _page(-1))
	add_child(prev_btn)
	next_btn = KitUI.Btn.new("", "chev_r", false)
	next_btn.pressed.connect(func(): _page(1))
	add_child(next_btn)
	hub = ModeHub.new()
	hub.name = "ModeHub"
	add_child(hub)
	hub.setup(ui)
	hub.action.connect(_hub_action)
	_go("main")

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and visible:
		t = 0.0
		_go("main")
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and not is_visible_in_tree():
		_free_art()

## Ilustración de un mundo o fondo: se carga al enseñarla y se suelta al salir del menú (en el
## móvil todas juntas ocupaban más memoria que la ciudad entera).
func _thumb(k: String) -> Texture2D:
	if not _thumbs.has(k):
		var p := "res://assets/ui/thumbs/%s.jpg" % k
		if not is_visible_in_tree() or not ResourceLoader.exists(p):
			return null
		_thumbs[k] = load(p)
	return _thumbs[k]

func _free_art() -> void:
	_thumbs.clear()
	for c in cards:
		c.tex = null

func _go(s: String) -> void:
	screen = s
	page = 0
	for k in FONDOS.values():
		_thumbs.erase(k)
	if portada:
		portada.visible = s == "main"
	if hub:
		hub.visible = s == "modes"
	if cabeza:
		cabeza.visible = false                       # la enciende _head en las pantallas que la llevan
	_build_cards()
	_layout()

func _page(d: int) -> void:
	page = clampi(page + d, 0, maxi(_pages() - 1, 0))
	_build_cards()
	_layout()

## Tarjeta de Ruinas Olvidadas en ORIGINS (publicación autorizada el 23-12).
const RUINAS_LISTA := true

func _ruinas_n() -> int:
	return 6 if RUINAS_LISTA else 0        # La caída de la tarde, El salto entre universos, No hagas ruido, Barcelona, las Ruinas y el Atlas

func _pages() -> int:
	if screen in ["challenges", "comp", "train"]:
		return ceili(_list().size() / float(PER_PAGE))
	if screen == "origins":
		return ceili((Origins.CHAPTERS.size() + _ruinas_n()) / float(PER_PAGE))
	return 1

func _card(title: String, col: Color, art: String, cb: Callable) -> KitUI.Card:
	var c := KitUI.Card.new(title, col, art)
	c.tex = _thumb(art)
	c.pressed.connect(cb)
	add_child(c)
	cards.append(c)
	return c

func _build_cards() -> void:
	for c in cards:
		c.queue_free()
	cards.clear()
	match screen:
		"origins":
			# Las misiones propias van primero, en el orden de la historia: Barcelona antes de las Ruinas
			var propias: Array[Callable] = []
			if RUINAS_LISTA:
				propias = [
					func():
						var mc := _card("LA CAÍDA\nDE LA TARDE", KitUI.YEL, "meteorito", func():
							# la misión ocurre en El Gòtic abierto: en la web hay que bajar antes el barrio, como en el modo libre
							if ui.game: Companero.con_sebas(ui, func():
								if await BcnRun.trae(ui, "", "LA CAÍDA DE LA TARDE"):
									GoticRun.entrar(ui.game)))
						mc.foot = SaltoRun.resumen_de(GoticRun.REG_G)
						mc.tooltip_text = "Barcelona · las azoteas",
					func():
						var sc := _card("EL SALTO ENTRE\nUNIVERSOS", KitUI.CYAN, "salto", func():
							if ui.game: Companero.con_sebas(ui, func(): SaltoRun.entrar(ui.game)))
						sc.foot = SaltoRun.resumen()
						sc.tooltip_text = "Barcelona · el primer portal",
					func():
						var gc := _card("NO HAGAS\nRUIDO", KitUI.CYAN, "sigilo", func():
							if ui.game: Companero.con_sebas(ui, func(): SigiloRun.entrar(ui.game)))
						gc.foot = SigiloRun.resumen()
						gc.tooltip_text = "Barcelona · los saqueadores",
					func():
						var bc := _card("BARCELONA", Color("ffb347"), "bcn_centro", func():
							_barcelona("", "BARCELONA")
							if ui.game: EventosCiudad.cuando_este(ui.game))      # en Origins, la ciudad tiene su gente: turistas y sucesos
						bc.foot = "CIUDAD ABIERTA"
						bc.tooltip_text = "Barcelona · antes del templo",
					func():
						var rc := _card("RUINAS\nOLVIDADAS", KitUI.YEL, "ruinas", _ruins_cb())
						rc.foot = RuinasRun.resumen()
						rc.tooltip_text = "El Foro dormido",
					func():
						var ac := _card("ATLAS", KitUI.CYAN, "atlas", func(): Atlas.abre(ui.game))
						ac.foot = "%d MUNDOS" % Universo.conocidos().size()
						ac.tooltip_text = "Universo, diario y códice",
				]
			for k in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, propias.size())):
				propias[k].call()
			for i in range(maxi(page * PER_PAGE - _ruinas_n(), 0), mini((page + 1) * PER_PAGE - _ruinas_n(), Origins.CHAPTERS.size())):
				var d: Dictionary = Origins.CHAPTERS[i]
				var c := _card("CAP. %d\n%s" % [i + 1, String(d.title)], Color(d.color), String(d.thumb), _origins_cb(i))
				c.locked = not Origins.unlocked(i)
				c.lock_text = "2 MISIONES DEL CAP. %d" % i
				c.foot = "%d/3" % Origins.stars(i) if not c.locked else String(d.zone)
				c.tooltip_text = String(d.zone)
		"train":
			for i in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, TRAIN.size())):
				var w: Array = TRAIN[i]
				var c := _card(w[1], Color(w[4]), String(w[5]) if w.size() > 5 else String(w[0]), _world_cb(w))
				c.locked = String(w[2]) == ""
		"comp":
			for i in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, COMP.size())):
				var e: Array = COMP[i]
				var c := _card(e[1], Color(e[2]), e[3], _comp_cb(String(e[0])))
				if e[0] == "cups":
					c.locked = true
				if e[0] == "generated":
					c.foot = "MISMO CIRCUITO"
		"challenges":
			var lst := _list()
			for i in range(page * PER_PAGE, mini((page + 1) * PER_PAGE, lst.size())):
				var e: Array = lst[i]
				var id := String(e[0])
				var c := _card(e[1], Color(e[2]), String(e[3]) if e.size() > 3 else id, _challenge_cb(id))
				if e.size() > 4:
					c.foot = String(e[4])
				c.tooltip_text = String(GameModes.info(id).get("desc", ""))
		"gen":
			for d in GEN_DIFFS.size():
				var gc := _card(GEN_DIFFS[d][0], Color(GEN_DIFFS[d][1]), "story%d" % (d + 1), _gen_cb(d))
				var miss := Progression.course_missing(SaveData.progress, d)
				gc.locked = not miss.is_empty()
				gc.foot = "NV %d" % int(Progression.COURSE_REQ[d].get("nivel", 1)) if gc.locked else "%d SECCIONES" % GEN_MODULES[d]

## Acciones de la pantalla de modalidades (ModeHub)
func _hub_action(id: String) -> void:
	match id:
		"back": _go("main")
		"origins": _go("origins")
		"desafios": _go("challenges")
		"competitivo": _go("comp")
		"train": _go("train")
		"creator", "creator_discover":
			if ui.game:
				var cm := CreatorMode.open(ui.game)
				if id == "creator":
					cm.enter_maps()
				else:
					cm.enter_discover()

## Mundo de ORIGINS: región jugable. Se avisa antes porque montar la región tarda unos segundos.
func _ruins_cb() -> Callable:
	return func():
		if ui.game == null:
			return
		Companero.suelta()
		if not await RuinasPaquete.traer(self):
			ui.popup("No se han podido descargar las Ruinas. Revisa la conexión y vuelve a intentarlo.", KitUI.YEL)
			return
		MiradorRun.entrar(ui.game)

func _origins_cb(i: int) -> Callable:
	return func():
		if not Origins.unlocked(i):
			ui.popup("Consigue 2 misiones del capítulo %d para abrir este" % i, KitUI.YEL)
			return
		if ui.game:
			Origins.start(ui.game, i)

## Entradas de la pantalla actual (para paginar)
func _list() -> Array:
	match screen:
		"comp": return COMP
		"train": return TRAIN
		"challenges": return challenge_list()
	return []

## Desafíos: las pruebas del Parque Extremo primero, luego el contrarreloj clásico
static func challenge_list() -> Array:
	var out: Array = []
	for d in ChallengePark.LIST:
		var best = SaveData.get_record("park_" + String(d.id), null)
		out.append(["park:" + String(d.id), String(d.title), String(d.color), "park_" + String(d.id),
			("RÉCORD %s" % ChallengePark.fmt(float(best))) if best != null else String(d.tag)])
	return out + CHALLENGES

func _challenge_cb(id: String) -> Callable:
	return func():
		if id.begins_with("park:"):
			if ui.game:
				ChallengePark.start(ui.game, id.substr(5))
			return
		ui.mode_selected.emit(id)

func _comp_cb(id: String) -> Callable:
	return func():
		if id.begins_with("hub:"):
			ui.comp.sel_mode = id.substr(4)
			ui.comp.open_hub()
		elif id == "generated":
			_go("gen")
		elif id == "cups":
			ui.popup("Campeonatos: próximamente", KitUI.YEL)
		else:
			ui.mode_selected.emit(id)

func _world_cb(w: Array) -> Callable:
	return func():
		if String(w[0]) == "arena":
			_arena_cb().call()
			return
		if String(w[2]) == "":
			ui.popup("Montaña Extrema: próximamente", KitUI.YEL)
			return
		if String(w[2]) == "casco":
			_casco()
			return
		if String(w[2]).begins_with("bcn:"):
			_barcelona(String(w[2]).substr(4), String(w[1]).replace("\n", " · "))
			return
		ui.mode_selected.emit(String(w[2]))
		if String(w[3]) != "" and ui.game:
			ui.game.travel_to(String(w[3]))

## EL CASCO: la ciudad amurallada. Sus texturas viajan con el paquete de las Ruinas (en la web se descarga la primera vez).
func _casco() -> void:
	if ui.game == null:
		return
	if not await RuinasPaquete.traer(self, "EL CASCO", "Levantando la ciudad…"):
		ui.popup("No se ha podido descargar la ciudad. Revisa la conexión y vuelve a intentarlo.", KitUI.YEL)
		return
	CiudadRun.entrar(ui.game)

## BARCELONA (datos reales de OpenStreetMap). En la web se bajan al entrar el paquete común y el del barrio (BcnRun.trae).
func _barcelona(barrio: String, titulo: String) -> void:
	if ui.game == null:
		return
	barrio = BcnRun.entero(barrio)
	if not await BcnRun.trae(ui, barrio, titulo):
		ui.popup(BcnBocas.ciudad(barrio).capitalize() + " no está disponible en este dispositivo o no se ha podido descargar. Revisa la conexión y vuelve a intentarlo.", KitUI.YEL)
		return
	var r := await BcnCarga.entra(ui.game, barrio, titulo, _thumb("bcn_" + barrio))
	if r and r.bocas:
		r.bocas.anuncia()

## Arena FREERUN (entrenamiento libre): la arena de la imagen de referencia, sin cronómetro ni
## cuenta atrás: se entra y se practica libremente.
func _arena_cb() -> Callable:
	return func():
		if ui.game == null:
			return
		ui.mode_selected.emit("freerun")
		var g := ProcCourseHost.spawn_fixed(ui.game, false)
		ui.game.travel_to_point(g.info.start, g.info.dir)
		ui.popup("ARENA FREERUN · entrenamiento libre", KitUI.CYAN)

## Genera un circuito nuevo (semilla al azar), lo construye sobre el mar del este y lleva al
## atleta a la salida en carrera libre (con su cronómetro).
func _gen_cb(d: int) -> Callable:
	return func():
		if ui.game == null:
			return
		var miss := Progression.course_missing(SaveData.progress, d)
		if not miss.is_empty():
			ui.popup("Para %s necesitas: %s" % [String(GEN_DIFFS[d][0]), ", ".join(miss)], KitUI.YEL)
			return
		var seed_v := int(Time.get_unix_time_from_system()) % 1000000
		var env := "arena"            # modo de pruebas: siempre en la arena costera (el recorrido sí cambia)
		ui.mode_selected.emit("freerun")
		var g := ProcCourseHost.spawn(ui.game, seed_v, {"env": env, "diff": d, "modules": GEN_MODULES[d]})
		ui.game.travel_to_point(g.info.start, g.info.dir)
		ui.game.start_countdown()
		var m: Dictionary = g.report.metrics
		ui.popup("%s · %d interacciones · ~%d s" % [String(g.def.name), int(m.interactions), int(m.duration)], KitUI.CYAN)

func _circuit_cb(c: Dictionary) -> Callable:
	return func():
		ui.mode_selected.emit("freerun")
		if ui.game:
			ui.game.travel_to_point(c.start, c.dir)
			ui.game.start_countdown()

static func Courses_color(kind: String) -> Color:
	return {"urbano": KitUI.YEL, "vertical": KitUI.CYAN, "mortales": KitUI.MAG, "acro": Color("ff7a3c"), "mixto": KitUI.GREEN}.get(kind, KitUI.YEL)

static func _two_lines(s: String) -> String:
	if s.length() <= 12 or s.find(" ") < 0:
		return s
	var mid := s.length() / 2
	var best := -1
	for i in s.length():
		if s[i] == " " and (best < 0 or absi(i - mid) < absi(best - mid)):
			best = i
	return s.substr(0, best) + "\n" + s.substr(best + 1)

## Circuitos (la salida de cada uno; los de varios tramos cuentan una vez)
func _circuits() -> Array:
	var out := []
	if ui == null or ui.game == null:
		return out
	for c in ui.game.level_info.get("courses", []):
		if int(c.get("leg", 0)) == 0 and not c.get("generated", false):
			out.append(c)
	return out

## Estrellas de un circuito: 1 terminado, 2 con 10.000 pts, 3 con 25.000 pts
static func circuit_stars(c: Dictionary) -> int:
	var id := String(c.get("circuit", c.id))
	if SaveData.get_record("course_" + id, null) == null:
		return 0
	var pts := int(SaveData.get_record("course_pts_" + id, 0))
	return 1 + (1 if pts >= 10000 else 0) + (1 if pts >= 25000 else 0)

func stars() -> Array:
	var cs := _circuits()
	var n := 0
	for c in cs:
		n += circuit_stars(c)
	return [n, cs.size() * 3]

## Escala de la hoja: el panel del menú principal mide 834×346 (fondo anclado a la izquierda)
func _f() -> float:
	return size.y / 346.0

func _layout() -> void:
	if main_btns.is_empty():
		return
	var main := screen == "main"
	var f := _f()
	var m := 40.0
	# Lista del menú principal en el sitio exacto de la hoja (x 22, filas cada 29 desde y 178)
	var bh := 27.0 * f
	for i in main_btns.size():
		var b: KitUI.Btn = main_btns[i]
		b.visible = main
		b.font_size = int(15.5 * f) if i > 0 else int(17.0 * f)
		b.size = Vector2((190.0 if i == 0 else 168.0) * f, bh)
		b.position = Vector2(14.0 * f, (178.0 + 29.0 * i) * f - bh * 0.5)
	back_btn.visible = main and ui != null and ui.game != null and String(ui.game.get("last_mode")) != ""
	back_btn.size = Vector2(110, 26) * f
	back_btn.position = Vector2(size.x - 210.0 * f, 312.0 * f)
	back_btn.modulate.a = 0.0                     # se dibuja como la pista «◉ VOLVER» de la hoja
	nav_back.visible = not main and screen != "modes"
	nav_back.size = Vector2(170, 46)
	nav_back.position = Vector2(m - 10, size.y - m - 46)
	var pages := _pages()
	prev_btn.visible = not main and pages > 1
	next_btn.visible = prev_btn.visible
	if cards.is_empty():
		return
	var n := cards.size()
	var gap := 30.0
	var asp := 1.55 if screen == "modes" else 1.24
	var top := 108.0
	var avail_h := size.y - top - (70.0 if screen == "modes" else 110.0)
	var per := maxi(PER_PAGE, n) if screen == "modes" else PER_PAGE
	var cw := minf((size.x - 2 * m - 130 - gap * (per - 1)) / per, avail_h / asp)
	var ch := cw * asp
	top = maxf(top, (size.y - ch) * 0.5 + (24.0 if screen == "modes" else 0.0))
	var total := n * cw + (n - 1) * gap
	var x0 := (size.x - total) * 0.5
	for i in n:
		var c: KitUI.Card = cards[i]
		c.size = Vector2(cw, ch)
		c.position = Vector2(x0 + i * (cw + gap), top)
	prev_btn.size = Vector2(54, 64)
	next_btn.size = Vector2(54, 64)
	prev_btn.position = Vector2(x0 - 84, top + ch * 0.5 - 32)
	next_btn.position = Vector2(x0 + total + 30, top + ch * 0.5 - 32)

func _process(dt: float) -> void:
	if visible:
		t += dt
		queue_redraw()

func coins() -> int:
	var v = SaveData.get("coins")
	return int(v) if v != null else 0

func _draw() -> void:
	var f := _f()
	if screen == "main":
		KitUI.coin_chip(self, Vector2(size.x - 14.0 * f, 8.0 * f), coins(), 19.0 * f)
		_hints(f, back_btn.visible)
		return
	if screen == "modes":
		return                                    # la pantalla de modalidades la dibuja ModeHub
	KitUI.art_bg(self, size, _thumb(String(FONDOS.get(screen, "../modes/origins"))), 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.06, 0.50))
	KitUI.coin_chip(self, Vector2(size.x - 24, 22), coins(), 46.0)
	match screen:
		"modes":
			_head("SELECCIONA UN MODO")
		"train":
			_head("BARCELONA · ENTRENAMIENTO LIBRE")
		"comp":
			_head("COMPETITIVO")
		"challenges":
			_head("DESAFÍOS · PARQUE EXTREMO")
		"gen":
			_head("PARKOUR CHALLENGE")
		"origins":
			_head("ORIGINS · THE BEGINNING")
			var s := "%d/%d ★" % [Origins.total_stars(), Origins.CHAPTERS.size() * 3]
			KitUI.txt(self, Vector2(size.x - KitUI.tw(s, 30) - 40, size.y - 40), s, 30, KitUI.YEL, 6)

## Cabecera (arriba a la izquierda): el rótulo de las misiones, solo sobre el fondo
func _head(title: String) -> void:
	cabeza.visible = true
	cabeza.pon(title, 44, size.x * 0.52, false)
	cabeza.position = Vector2(56, 24)

## Pistas de mando abajo a la derecha: «◉ VOLVER  ✕ SELECCIONAR»
func _hints(f: float, can_back: bool) -> void:
	var fs := int(10.5 * f)
	var r := Rect2(Vector2(size.x - 210.0 * f, 312.0 * f), Vector2(198, 26) * f)
	KitUI.brush(self, r, Color(0.01, 0.01, 0.04, 0.85))
	var al := 1.0 if can_back else 0.5
	var x := r.position.x + 14.0 * f
	var cy := r.position.y + 13.0 * f
	draw_arc(Vector2(x + 6.0 * f, cy), 6.0 * f, 0, TAU, 24, Color(1, 1, 1, al), 1.6 * f, true)
	draw_circle(Vector2(x + 6.0 * f, cy), 2.4 * f, Color(1, 1, 1, al))
	KitUI.txt(self, Vector2(x + 16.0 * f, cy + 4.5 * f), "VOLVER", fs, Color(1, 1, 1, al))
	var x2 := x + 22.0 * f + KitUI.tw("VOLVER", fs) + 12.0 * f
	draw_line(Vector2(x2, cy - 5 * f), Vector2(x2 + 10 * f, cy + 5 * f), Color.WHITE, 2.0 * f)
	draw_line(Vector2(x2 + 10 * f, cy - 5 * f), Vector2(x2, cy + 5 * f), Color.WHITE, 2.0 * f)
	KitUI.txt(self, Vector2(x2 + 16.0 * f, cy + 4.5 * f), "SELECCIONAR", fs, Color.WHITE)

func _draw_logo(p: Vector2) -> void:
	var a := CompUI.ease_in(t, 0.0, 0.5)
	var x := p.x - 30.0 * (1.0 - a)
	var big := clampi(int(size.y * 0.16), 92, 150)
	var fw := KitUI.tw("FREERUNN", big)
	# trazo azul eléctrico detrás del logo
	KitUI.brush(self, Rect2(x - 20, p.y + big * 0.5, fw + 70, big * 1.0), Color(KitUI.CYAN, 0.35 * a), true)
	KitUI.brush(self, Rect2(x + fw * 0.35, p.y + big * 0.95, fw * 0.75, big * 0.32), Color(KitUI.MAG, 0.55 * a))
	KitUI.crown(self, Vector2(x + 40, p.y + 26), 50, Color(KitUI.YEL, a))
	KitUI.txt(self, Vector2(x + 78, p.y + 64), "PROJECT", int(big * 0.46), Color(KitUI.WHITE, a), 8)
	var by := p.y + 58 + big * 0.86
	draw_string_outline(KitUI.fi(), Vector2(x + 4, by), "FREERUNN", HORIZONTAL_ALIGNMENT_LEFT, -1, big, 22, Color(KitUI.CYAN, 0.35 * a))
	KitUI.txt(self, Vector2(x + 4, by), "FREERUNN", big, Color(KitUI.WHITE, a), 12)
	KitUI.txt(self, Vector2(x + 34, by + 34), "PARKOUR • FREERUNNING • NO LIMITS", int(big * 0.21), Color(KitUI.WHITE, 0.92 * a), 6, HORIZONTAL_ALIGNMENT_LEFT, -1, 700)
