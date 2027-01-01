class_name Atlas
extends Control
## EL ATLAS de Origins: el universo, el diario, el códice y las piezas que se llevan, en una sola pantalla. Mientras está abierto la
## partida espera. Se abre tocando el objetivo (arriba a la izquierda), con la tecla N o desde el menú de Origins.
##   Atlas.abre(game)            Atlas.abre(game, "diario")

const H := preload("res://scripts/ui/hud_estilo.gd")
const PAG := [["universo", "UNIVERSO"], ["diario", "DIARIO"], ["codice", "CÓDICE"], ["piezas", "ARTEFACTOS"]]
## El mapa pintado de cada mundo (la isla está hecha en 3D: tools/isla) y tres puntos para saber dónde cae en él un sitio del juego (x, z)
const FOTO := {"ruinas": ["res://assets/historia/atlas/valle.jpg", "VALLE ETERNO", [[Vector2(-83, -66), Vector2(0.2903, 0.200)], [Vector2(-58, -26), Vector2(0.2937, 0.395)], [Vector2(20, 0), Vector2(0.420, 0.478)]]]}
const CLASES := {"principal": [Color("ffc62e"), "Historia"], "ruina": [Color("8fd0ff"), "Ruinas"], "natural": [Color("8be0a4"), "Territorio"], "anomalia": [Color("c07bff"), "Anomalía"]}
const TINTA := Color(0.035, 0.045, 0.075)
static var abierto: Atlas

var game: Node
var pag := "universo"
var mundo := ""                           # el elegido en el universo
var dentro := ""                          # mirando su mapa
var sec := 0                              # apartado del códice
var sel := 0
var _t := 0.0
var _capa: CanvasLayer
var _fondo: ColorRect
var _bolas := {}                          # mundo -> ColorRect
var _zonas: Array = []                    # [Rect2, acción]
var _rueda := 0.0                         # desplazamiento de la lista
var _rueda2 := 0.0                        # y del texto
var _tope := 0.0
var _tope2 := 0.0
var _dedo := Vector2.INF
var _mov := 0.0
var _aparta := {}
var _mia := false
var _foto: Texture2D
var _lam: ColorRect                       # el mapa pintado
var _zoom := 1.0
var _quiere := 1.0
var _mira := Vector2(0.5, 0.5)            # centro de lo que se ve (0..1)
var _lugar := ""
var _dedos := {}
var _pinza := 0.0

static func abre(g: Node, que := "universo") -> Atlas:
	if is_instance_valid(abierto) or g == null or Universo.yendo:
		return abierto
	var a := Atlas.new()
	a.game = g
	a.pag = que
	a._capa = CanvasLayer.new()
	a._capa.layer = 20
	a._capa.process_mode = Node.PROCESS_MODE_ALWAYS
	a._capa.name = "Atlas"
	g.add_child(a._capa)
	abierto = a
	a._capa.add_child(a)
	return a

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ru: Texture2D = load("res://assets/historia/cosmos/ruido.png")
	_fondo = ColorRect.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fondo.show_behind_parent = true
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/universo/fondo.gdshader")
	m.set_shader_parameter("ruido", ru)
	_fondo.material = m
	add_child(_fondo)
	for k: String in Universo.conocidos():
		var d: Dictionary = Universo.MUNDOS[k]
		var b := ColorRect.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.show_behind_parent = true
		var q := ShaderMaterial.new(); q.shader = preload("res://shaders/universo/planeta.gdshader")
		q.set_shader_parameter("ruido", ru)
		for i in 4: q.set_shader_parameter(["hondo", "tierra", "alto", "aire"][i], d.piel[i])
		q.set_shader_parameter("nubes", d.nubes); q.set_shader_parameter("anillo", d.anillo)
		q.set_shader_parameter("vivo", 1.0 if Universo.estado(k) >= Universo.VISTO else 0.0)
		b.material = q
		add_child(b)
		_bolas[k] = b
	_lam = ColorRect.new()
	_lam.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lam.show_behind_parent = true
	_lam.visible = false
	add_child(_lam)
	mundo = "ruinas" if OriginsRun.active is RuinasRun or OriginsRun.active is CascadaRun or OriginsRun.active is MiradorRun else "tierra"
	if not game.in_menu and not game.paused:
		_mia = true
		game.paused = true
		get_tree().paused = true
	var hud: Variant = OriginsRun.active.hud if OriginsRun.active != null and "hud" in OriginsRun.active else null
	for n: Variant in [game.ui, hud]:
		if is_instance_valid(n):
			_aparta[n] = n.visible
			n.visible = false

func cierra() -> void:
	for n: Variant in _aparta:
		if is_instance_valid(n): n.visible = _aparta[n]
	_aparta.clear()
	if _mia and is_instance_valid(game):
		game.paused = false
		get_tree().paused = false
	abierto = null
	_capa.queue_free()

## Unidad: la pantalla se diseña sobre 390 de alto (un iPhone tumbado)
func _u() -> float:
	return clampf(minf(size.y / 390.0, size.x / 760.0), 0.7, 4.0)

func _process(dt: float) -> void:
	_t += dt
	var u := _u()
	var ver := pag == "universo" and dentro == ""
	(_fondo.material as ShaderMaterial).set_shader_parameter("aspecto", size.x / maxf(size.y, 1.0))
	(_fondo.material as ShaderMaterial).set_shader_parameter("hondo", 1.0 if ver else 0.0)
	for k: String in _bolas:
		var b: ColorRect = _bolas[k]
		b.visible = ver or (pag == "universo" and dentro == k and not FOTO.has(k))
		var c := _centro(k); var r := _radio(k)
		if not ver:
			c = Vector2(size.x * 0.30, size.y * 0.56); r = 150.0 * u
		b.size = Vector2.ONE * r * 2.0 / 0.52
		b.position = c - b.size * 0.5
		(b.material as ShaderMaterial).set_shader_parameter("elegido", 1.0 if k == mundo else 0.0)
	_lam.visible = pag == "universo" and FOTO.has(dentro)
	if _lam.visible:
		_zoom = lerpf(_zoom, _quiere, 1.0 - exp(-dt * 9.0))
		var t := _ventana()
		_mira = _mira.clamp(t * 0.5, Vector2.ONE - t * 0.5)
		var m := _lam.material as ShaderMaterial
		m.set_shader_parameter("o", _mira - t * 0.5); m.set_shader_parameter("t", t)
	queue_redraw()

## Cuánto mapa cabe en la pantalla (0..1 de la imagen)
func _ventana() -> Vector2:
	var a := size.x / maxf(size.y, 1.0) / (_foto.get_size().x / _foto.get_size().y if _foto else 1.7778)
	return (Vector2(1.0, 1.0 / a) if a > 1.0 else Vector2(a, 1.0)) / _zoom

func _en(p: Vector2) -> Vector2:            # de la imagen a la pantalla
	return ((p - _mira) / _ventana() + Vector2(0.5, 0.5)) * size

func _campo() -> Rect2:                     # donde flotan los mundos: lo que deja libre la ficha
	var u := _u()
	return Rect2(14.0 * u, 52.0 * u, size.x - 306.0 * u, size.y - 64.0 * u)

func _centro(k: String) -> Vector2:
	var f := _campo()
	return f.position + f.size * (Universo.MUNDOS[k].sitio as Vector2) + Vector2(0, sin(_t * 0.5 + k.length()) * 2.0 * _u())

func _radio(k: String) -> float:
	return float(Universo.MUNDOS[k].tam) * _campo().size.y

# ------------------------------------------------------------------ toques

func _acerca(k: float, donde: Vector2) -> void:
	var v := _quiere
	_quiere = clampf(_quiere * k, 1.0, 3.2)
	_mira += (donde / size - Vector2(0.5, 0.5)) * _ventana() * (1.0 - v / _quiere)

func _input(e: InputEvent) -> void:         # dos dedos: acercar y alejar
	if not _lam.visible: return
	if e is InputEventScreenTouch:
		if e.pressed: _dedos[e.index] = e.position
		else: _dedos.erase(e.index)
		_pinza = 0.0
	elif e is InputEventScreenDrag:
		_dedos[e.index] = e.position
		if _dedos.size() >= 2:
			var p: Array = _dedos.values()
			var d := (p[0] as Vector2).distance_to(p[1])
			if _pinza > 1.0: _acerca(d / _pinza, (p[0] + p[1]) * 0.5)
			_pinza = d; _mov = 1e3
			get_viewport().set_input_as_handled()
	elif e is InputEventMagnifyGesture:
		_acerca(e.factor, e.position)

func _gui_input(e: InputEvent) -> void:
	if _lam.visible and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		_acerca(1.16 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16, e.position)
		return
	if _lam.visible and e is InputEventMouseMotion and _dedo != Vector2.INF:
		accept_event()
		_mov += e.relative.length()
		if _dedos.size() < 2: _mira -= e.relative / size * _ventana()
		return
	if e is InputEventMouseButton:
		accept_event()
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_desliza(e.position, 34.0 * _u() * (1.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0))
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_dedo = e.position; _mov = 0.0
			elif _dedo != Vector2.INF:
				if _mov < 10.0 * _u(): _toca(e.position)
				_dedo = Vector2.INF
	elif e is InputEventMouseMotion and _dedo != Vector2.INF:
		accept_event()
		_mov += e.relative.length()
		_desliza(_dedo, -e.relative.y)

func _desliza(donde: Vector2, cuanto: float) -> void:
	if donde.x < _corte():
		_rueda = clampf(_rueda + cuanto, 0.0, _tope)
	else:
		_rueda2 = clampf(_rueda2 + cuanto, 0.0, _tope2)

func _toca(p: Vector2) -> void:
	for i in range(_zonas.size() - 1, -1, -1):
		if (_zonas[i][0] as Rect2).has_point(p):
			haz(_zonas[i][1])
			return

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	match (e as InputEventKey).physical_keycode:
		KEY_ESCAPE: haz("vuelve" if dentro != "" else "cierra")
		KEY_N: haz("cierra")
		KEY_TAB: haz("pag" + String(PAG[(_num_pag() + 1) % PAG.size()][0]))
		KEY_UP: haz("sel%d" % maxi(sel - 1, 0))
		KEY_DOWN: haz("sel%d" % (sel + 1))
		KEY_ENTER: haz("viaja")

func _num_pag() -> int:
	for i in PAG.size():
		if PAG[i][0] == pag: return i
	return 0

func haz(que: String) -> void:
	if que == "cierra":
		cierra()
	elif que == "vuelve":
		dentro = ""
	elif que.begins_with("pag"):
		pag = que.substr(3); dentro = ""; sel = 0; sec = 0; _rueda = 0.0; _rueda2 = 0.0
	elif que.begins_with("sec"):
		sec = int(que.substr(3)); sel = 0; _rueda = 0.0; _rueda2 = 0.0
	elif que.begins_with("sel"):
		sel = clampi(int(que.substr(3)), 0, maxi(_fichas().size() - 1, 0)); _rueda2 = 0.0
	elif que.begins_with("mundo"):
		mundo = que.substr(5); _rueda2 = 0.0
	elif que == "mapa":
		dentro = mundo; _rueda2 = 0.0; _lugar = ""
		if FOTO.has(dentro):
			if _foto == null: _foto = load(FOTO[dentro][0])
			var m := ShaderMaterial.new(); m.shader = preload("res://shaders/universo/mapa.gdshader")
			m.set_shader_parameter("mapa", _foto); m.set_shader_parameter("ruido", load("res://assets/historia/cosmos/ruido.png"))
			m.set_shader_parameter("haz", Universo.MAPA[dentro].templo.en)
			_lam.material = m
			_zoom = 1.0; _quiere = 1.0
			_mira = Vector2(0.5, 0.0)                     # se abre enseñando lo alto: el Templo
	elif que.begins_with("lugar"):
		_lugar = que.substr(5)
	elif que in ["mas", "menos"]:
		_acerca(1.5 if que == "mas" else 1.0 / 1.5, size * 0.5)
	elif que == "viaja" and pag == "universo" and Universo.pega(mundo) == "":
		var g := game; var m := mundo
		cierra()
		Universo.viaja(g, m)

func _fichas() -> Array:
	match pag:
		"diario": return Diario.entradas()
		"codice":
			var s := Codice.secciones()
			return s[mini(sec, s.size() - 1)][1] if not s.is_empty() else []
		"piezas": return Codice.piezas()
	return []

# ------------------------------------------------------------------ dibujo

func _corte() -> float:                     # dónde acaba la lista y empieza la ficha
	return size.x - 292.0 * _u() if pag == "universo" else 14.0 * _u() + 262.0 * _u()

func _draw() -> void:
	_zonas.clear()
	var u := _u()
	match pag:
		"universo":
			if dentro == "": _universo(u)
			else: _mapa(u)
		_: _paginas(u)
	_cabecera(u)

func _cabecera(u: float) -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 46 * u), Vector2(0, 46 * u)]),
		PackedColorArray([Color(TINTA, 0.96), Color(TINTA, 0.96), Color(TINTA, 0.55), Color(TINTA, 0.55)]))
	draw_line(Vector2(0, 46 * u), Vector2(size.x, 46 * u), Color(H.ORO, 0.30), maxf(u, 1.0))
	H.rombo(self, Vector2(26, 23) * u, 9.0 * u)
	H.txt_recta(self, Vector2(42, 29.5) * u, "ATLAS", int(17 * u), H.BLANCO, 0.12)
	var x := 132.0 * u
	for p: Array in PAG:
		var on: bool = pag == p[0]
		var w := H.mide(p[1], int(14 * u), 0.08, 700, false) + 26.0 * u
		if on:
			draw_polygon(PackedVector2Array([Vector2(x, 2 * u), Vector2(x + w, 2 * u), Vector2(x + w, 45 * u), Vector2(x, 45 * u)]),
				PackedColorArray([Color(H.ORO, 0.0), Color(H.ORO, 0.0), Color(H.ORO, 0.24), Color(H.ORO, 0.24)]))
			draw_rect(Rect2(x + 6 * u, 43.5 * u, w - 12 * u, 2.5 * u), H.ORO)
		H.txt(self, Vector2(x + 13 * u, 28.5 * u), p[1], int(14 * u), H.BLANCO if on else H.GRIS, 0.08, 700, false)
		_zonas.append([Rect2(x, 0, w, 46 * u), "pag" + String(p[0])])
		x += w
	var c := Vector2(size.x - 27.0 * u, 23.0 * u)
	for s: float in [-1.0, 1.0]:
		draw_line(c + Vector2(-6, -6 * s) * u, c + Vector2(6, 6 * s) * u, H.BLANCO, 2.2 * u, true)
	_zonas.append([Rect2(size.x - 54 * u, 0, 54 * u, 46 * u), "cierra"])
	if pag == "universo" and dentro != "" and FOTO.has(dentro):      # la región, en la barra: el dibujo queda libre
		var wn := H.mide_recta(Universo.MUNDOS[dentro].nombre, int(14.5 * u), 0.02)
		var wr := H.mide("REGIÓN · %s" % FOTO[dentro][1], int(11 * u), 0.05, 600, false)
		H.txt_recta(self, Vector2(size.x - 62 * u - wn, 22 * u), Universo.MUNDOS[dentro].nombre, int(14.5 * u), H.BLANCO, 0.02)
		H.txt(self, Vector2(size.x - 62 * u - wr, 37 * u), "REGIÓN · %s" % FOTO[dentro][1], int(11 * u), H.ORO, 0.05, 600, false)

func _panel(r: Rect2, u: float) -> void:
	var k := 12.0 * u
	var p := PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x, r.end.y), r.position + Vector2(0, k)])
	draw_colored_polygon(p, Color(TINTA, 0.86))
	H.contorno(self, p, Color(H.ORO, 0.34), maxf(1.1 * u, 1.0))

## Texto en varias líneas; devuelve lo que ocupa. Con `corta`, no pinta lo que se sale de ese hueco
func _parrafo(p: Vector2, t: String, w: float, fs: int, col: Color, peso := 600, corta := Rect2()) -> float:
	if t == "":
		return 0.0
	var f := H.letra(fs, 0.0, peso, false)
	var alto := fs * 1.34
	var y := p.y
	for par: String in t.split("\n"):
		var tp := TextParagraph.new()
		tp.width = w
		tp.add_string(par, f, fs)
		for i in tp.get_line_count():
			if corta.size == Vector2.ZERO or (y >= corta.position.y - 1.0 and y + alto <= corta.end.y + 1.0):
				draw_string(f, Vector2(p.x, y + fs), par.substr(tp.get_line_range(i).x, tp.get_line_range(i).y - tp.get_line_range(i).x).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			y += alto
	return y - p.y

func _boton(r: Rect2, t: String, que: String, u: float, fuerte := true) -> void:
	var k := 9.0 * u
	var p := PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x, r.end.y), r.position + Vector2(0, k)])
	draw_colored_polygon(p, H.ORO if fuerte else Color(H.NOCHE, 0.95))
	if not fuerte: H.contorno(self, p, Color(H.BLANCO, 0.45), maxf(u, 1.0))
	var fs := int(15 * u)
	draw_string(H.letra(fs, 0.08, 700, false), Vector2(r.get_center().x - H.mide(t, fs, 0.08, 700, false) * 0.5, r.get_center().y + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TINTA if fuerte else H.BLANCO)
	if que != "": _zonas.append([r, que])

func _universo(u: float) -> void:
	var con := Universo.conocidos()
	# las rutas que unen los mundos que se conocen
	for i in range(1, con.size()):
		var a := _centro(con[i - 1]); var b := _centro(con[i])
		var di := (b - a).normalized()
		a += di * _radio(con[i - 1]) * 1.06; b -= di * _radio(con[i]) * 1.06        # de borde a borde, sin cruzar por encima
		var q := PackedVector2Array(); var cs := PackedColorArray()
		for k in 25:
			var v := k / 24.0
			q.append(a.lerp(b, v) + Vector2(0, -sin(v * PI) * 16.0 * u))
			cs.append(Color(H.ORO, 0.10 + 0.34 * maxf(0.0, 1.0 - absf(fposmod(_t * 0.16, 1.4) - v) * 5.0)))
		draw_polyline_colors(q, cs, maxf(1.3 * u, 1.0), true)
	for k: String in con:
		var c := _centro(k); var r := _radio(k)
		var on := k == mundo
		var fs := int((15 if on else 13) * u)
		var w := H.mide(Universo.MUNDOS[k].nombre, fs, 0.06, 700, false)
		var y := minf(c.y + r * (1.13 if on else 1.0) + 17.0 * u, size.y - 10.0 * u)
		if on:
			draw_arc(c, r * 1.13, _t * 0.3, _t * 0.3 + 1.9, 28, Color(H.ORO, 0.9), 1.8 * u, true)
			draw_arc(c, r * 1.13, _t * 0.3 + PI, _t * 0.3 + PI + 1.9, 28, Color(H.ORO, 0.9), 1.8 * u, true)
		H.txt(self, Vector2(c.x - w * 0.5, y), Universo.MUNDOS[k].nombre, fs, H.ORO if on else H.BLANCO, 0.06, 700, false)
		var m := maxf(r * 1.15, 26.0 * u)
		_zonas.append([Rect2(c - Vector2.ONE * m, Vector2.ONE * m * 2.0), "mundo" + k])
	_ficha(u)

func _ficha(u: float) -> void:
	var r := Rect2(size.x - 290.0 * u, 56.0 * u, 278.0 * u, size.y - 68.0 * u)
	_panel(r, u)
	var d: Dictionary = Universo.MUNDOS[mundo]
	var x := r.position.x + 16 * u; var w := r.size.x - 32 * u
	var y := r.position.y + 14 * u
	H.txt_recta(self, Vector2(x, y + 16 * u), d.nombre, int(19 * u), H.BLANCO, 0.02)
	H.txt(self, Vector2(x, y + 34 * u), d.lema, int(13 * u), H.ORO, 0.0, 600, false)
	y += 44 * u
	y += _parrafo(Vector2(x, y), d.que, w, int(13 * u), H.GRIS) + 8 * u
	var l := Universo.cuentas(mundo)
	if not l.is_empty():
		var f := Universo.progreso(mundo)
		H.txt(self, Vector2(x, y + 11 * u), "EXPLORADO", int(12 * u), H.GRIS, 0.08, 700, false)
		var pc := "%d %%" % int(f * 100.0)
		H.txt(self, Vector2(x + w - H.mide(pc, int(14 * u), 0.0, 700, false), y + 12 * u), pc, int(14 * u), H.ORO, 0.0, 700, false)
		draw_rect(Rect2(x, y + 18 * u, w, 4 * u), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(x, y + 18 * u, w * f, 4 * u), H.ORO)
		y += 27 * u
		for c: Array in l:
			H.txt(self, Vector2(x, y + 12 * u), c[0], int(13 * u), H.BLANCO, 0.0, 600, false)
			var n := "%d / %d" % [c[1], c[2]]
			H.txt(self, Vector2(x + w - H.mide(n, int(13 * u), 0.0, 700, false), y + 12 * u), n, int(13 * u), H.ORO if int(c[1]) >= int(c[2]) else H.GRIS, 0.0, 700, false)
			y += 17 * u
	var by := r.end.y - 52 * u
	var pega := Universo.pega(mundo)
	var hay_mapa := not Universo.regiones(mundo).is_empty() and dentro == ""
	if hay_mapa:
		_boton(Rect2(x, by, (w - 10 * u) * 0.5 if pega == "" else w * 0.42, 40 * u), "MAPA", "mapa", u, false)
	if pega == "":
		_boton(Rect2(x + ((w + 10 * u) * 0.5 if hay_mapa else 0.0), by, (w - 10 * u) * 0.5 if hay_mapa else w, 40 * u), "VIAJAR", "viaja", u)
	else:
		_parrafo(Vector2(x + (w * 0.42 + 12 * u if hay_mapa else 0.0), by + (11 * u if not hay_mapa or pega.length() < 16 else 4 * u)), pega, w * 0.56 if hay_mapa else w, int(13 * u), H.HIELO)

## El mapa de un mundo por dentro, a pantalla entera: se arrastra, se acerca y se tocan sus lugares
func _mapa(u: float) -> void:
	var d: Dictionary = Universo.MUNDOS[dentro]
	if not FOTO.has(dentro):
		_regiones(u, d)
		return
	var l: Dictionary = Universo.MAPA[dentro]
	# lo que tapan las fichas: ahí no se pinta ni se toca ningún sitio
	var fichas: Array[Rect2] = [Rect2(size.x - 132 * u, 56 * u, 120 * u, (14 + 21 * CLASES.size()) * u), Rect2(size.x - 56 * u, 160 * u, 44 * u, 96 * u), Rect2(size.x - 152 * u, size.y - 52 * u, 140 * u, 40 * u), Rect2(12 * u, size.y - 84 * u, 288 * u, 72 * u)]
	var puestos: Array[Rect2] = []
	for k: String in l:
		var q := _en(l[k].en)
		if fichas.any(func(f: Rect2) -> bool: return f.grow(6 * u).has_point(q)): continue
		if q.x < -60 * u or q.x > size.x + 60 * u or q.y < 58 * u or q.y > size.y + 20 * u: continue
		var si := Universo.pisado(dentro, k)
		var on := k == _lugar
		var col: Color = CLASES[l[k].clase][0]
		var c := Color(col, 1.0 if si or on else 0.62)
		if on: draw_arc(q, (15 + 1.5 * sin(_t * 4.0)) * u, 0, TAU, 32, Color(col, 0.9), 1.6 * u, true)
		H.rombo(self, q, (10.0 if si or on else 8.0) * u, c)
		var fs := int(12.5 * u)
		var w := H.mide(l[k].nombre, fs, 0.05, 700, false)
		var r := Rect2(q + Vector2(15, -11) * u, Vector2(w + 16 * u, 22 * u))
		# el letrero, al lado que no tape una ficha ni otro letrero
		var iz := q.x - 15 * u - r.size.x
		for o: Vector2 in [Vector2(r.position.x, 0), Vector2(iz, 0), Vector2(r.position.x, 25 * u), Vector2(iz, 25 * u), Vector2(r.position.x, -25 * u), Vector2(iz, -25 * u)]:
			var t := Rect2(Vector2(o.x, q.y - 11 * u + o.y), r.size)
			if t.end.x > size.x - 8 * u or t.position.x < 8 * u or (fichas + puestos).any(func(f: Rect2) -> bool: return f.intersects(t)): continue
			r = t
			break
		puestos.append(r)
		draw_rect(r, Color(TINTA, 0.90 if on else 0.72))
		draw_rect(Rect2(r.position, Vector2(2 * u, r.size.y)), c)
		H.txt(self, r.position + Vector2(9 * u, 15.5 * u), l[k].nombre, fs, H.BLANCO if si or on else Color(H.GRIS, 0.88), 0.05, 700, false)
		_zonas.append([Rect2(minf(q.x - 20 * u, r.position.x), q.y - 20 * u, r.size.x + 40 * u, 40 * u), "lugar" + k])
	# dónde estás
	if dentro == "ruinas" and OriginsRun.active is RuinasRun and not (OriginsRun.active as RuinasRun).tajo.dentro:
		var g: Vector3 = game.player.global_position
		var q := _en(_a_mapa(Vector2(g.x, g.z)))
		var v: Vector3 = game.player.facing
		var di := (_a_mapa(Vector2(g.x + v.x, g.z + v.z)) - _a_mapa(Vector2(g.x, g.z))).normalized(); var la := di.orthogonal()
		draw_circle(q, (13.0 + 4.0 * sin(_t * 3.5)) * u, Color(H.HIELO, 0.22))
		var pf := PackedVector2Array([q + di * 12 * u, q - di * 7 * u + la * 8 * u, q - di * 3 * u, q - di * 7 * u - la * 8 * u])
		draw_colored_polygon(pf, H.BLANCO); H.contorno(self, pf, Color(TINTA, 0.9), 1.6 * u)
	# leyenda
	var e := Rect2(size.x - 132 * u, 56 * u, 120 * u, (14 + 21 * CLASES.size()) * u)
	_panel(e, u)
	var y := e.position.y + 17 * u
	for k: String in CLASES:
		H.rombo(self, Vector2(e.position.x + 18 * u, y), 5.5 * u, CLASES[k][0])
		H.txt(self, Vector2(e.position.x + 32 * u, y + 4.5 * u), CLASES[k][1], int(12.5 * u), H.BLANCO, 0.0, 600, false)
		y += 21 * u
	for i in 2:
		_boton(Rect2(size.x - 56 * u, e.end.y + (10 + i * 48) * u, 44 * u, 42 * u), ["+", "–"][i], ["mas", "menos"][i], u, false)
	_boton(Rect2(size.x - 152 * u, size.y - 52 * u, 140 * u, 40 * u), "UNIVERSO", "vuelve", u, false)
	# abajo a la izquierda: el lugar tocado o, si no, lo que toca hacer
	var f := Rect2(12 * u, size.y - 84 * u, 288 * u, 72 * u)
	_panel(f, u)
	var x := f.position.x + 16 * u
	if _lugar != "":
		var q: Dictionary = l[_lugar]
		H.txt_recta(self, Vector2(x, f.position.y + 22 * u), q.nombre, int(16 * u), H.BLANCO, 0.02)
		var si := Universo.pisado(dentro, _lugar)
		var es := "VISITADO" if si else ("SIN PISAR TODAVÍA" if q.de != "" else "SOLO SE VE DE LEJOS")
		H.txt(self, Vector2(x, f.position.y + 37 * u), es, int(12 * u), CLASES[q.clase][0], 0.06, 700, false)
		_parrafo(Vector2(x, f.position.y + 42 * u), q.que, f.size.x - 32 * u, int(12 * u), H.GRIS)
	else:
		var a := Diario.actual()
		H.txt(self, Vector2(x, f.position.y + 19 * u), "MISIÓN PRINCIPAL", int(11.5 * u), H.ORO, 0.08, 700, false)
		H.txt_recta(self, Vector2(x, f.position.y + 38 * u), a.get("titulo", "TODO HECHO, DE MOMENTO"), int(16 * u), H.BLANCO, 0.02)
		_parrafo(Vector2(x, f.position.y + 44 * u), a.get("nota", ""), f.size.x - 32 * u, int(12.5 * u), H.GRIS, 600, Rect2(x, f.position.y + 44 * u, 999 * u, 18 * u))

## Del suelo del juego (x, z) a la imagen: tres sitios que están en los dos lados fijan todo lo demás
func _a_mapa(p: Vector2) -> Vector2:
	var c: Array = FOTO[dentro][2]
	var a: Vector2 = c[0][0]; var b: Vector2 = c[1][0] - a; var d: Vector2 = c[2][0] - a
	var k := b.cross(d); var q := p - a
	return c[0][1] + (c[1][1] - c[0][1]) * (q.cross(d) / k) + (c[2][1] - c[0][1]) * (b.cross(q) / k)

func _regiones(u: float, d: Dictionary) -> void:
	var r := Rect2(size.x - 290.0 * u, 56.0 * u, 278.0 * u, size.y - 68.0 * u)
	_panel(r, u)
	var x := r.position.x + 16 * u; var w := r.size.x - 32 * u
	H.txt_recta(self, Vector2(x, r.position.y + 30 * u), d.nombre, int(19 * u), H.BLANCO, 0.02)
	var y := r.position.y + 46 * u
	for q: String in Universo.regiones(dentro):
		var g: Dictionary = Universo.REGIONES[q]
		var e := Universo.estado_region(q)
		H.rombo(self, Vector2(x + 7 * u, y + 9 * u), 6 * u, H.ORO if e == Universo.ENTERO else H.GRIS)
		H.txt(self, Vector2(x + 22 * u, y + 14 * u), g.nombre, int(14 * u), H.BLANCO, 0.03, 700, false)
		y += 20 * u
		y += _parrafo(Vector2(x + 22 * u, y), g.que, w - 22 * u, int(12.5 * u), H.GRIS)
		H.txt(self, Vector2(x + 22 * u, y + 12 * u), Universo.NOMBRES[e], int(11.5 * u), H.ORO if e == Universo.ENTERO else H.HIELO, 0.08, 700, false)
		y += 24 * u
	_boton(Rect2(x, r.end.y - 52 * u, w, 40 * u), "VOLVER AL UNIVERSO", "vuelve", u, false)

## Diario, códice y artefactos: lista a la izquierda, ficha a la derecha
func _paginas(u: float) -> void:
	var l := _fichas()
	var top := 56.0 * u
	if pag == "codice":
		var x := 14.0 * u
		var s := Codice.secciones()
		for i in s.size():
			var w := H.mide(s[i][0], int(13 * u), 0.06, 700, false) + 20 * u
			H.txt(self, Vector2(x + 10 * u, top + 19 * u), s[i][0], int(13 * u), H.ORO if i == sec else H.GRIS, 0.06, 700, false)
			if i == sec: draw_rect(Rect2(x + 10 * u, top + 26 * u, w - 20 * u, 2 * u), H.ORO)
			_zonas.append([Rect2(x, top - 8 * u, w, 44 * u), "sec%d" % i])
			x += w
		top += 38 * u
	if l.is_empty():
		H.centro(self, size * 0.5, {"diario": "TODAVÍA NO HAY NADA ESCRITO", "codice": "TODAVÍA NO HAS ENCONTRADO NADA", "piezas": "TODAVÍA NO LLEVAS NINGÚN ARTEFACTO"}[pag], int(17 * u), H.GRIS, 0.06, 700, false)
		return
	sel = clampi(sel, 0, l.size() - 1)
	var lista := Rect2(14 * u, top, 250 * u, size.y - top - 12 * u)
	var alto := 46.0 * u
	_tope = maxf(l.size() * (alto + 5 * u) - lista.size.y, 0.0)
	_rueda = clampf(_rueda, 0.0, _tope)
	for i in l.size():
		var y := lista.position.y + i * (alto + 5 * u) - _rueda
		if y < lista.position.y - 2 * u or y + alto > lista.end.y + 2 * u: continue
		var r := Rect2(lista.position.x, y, lista.size.x, alto)
		var on := i == sel
		draw_rect(r, Color(H.ORO, 0.16) if on else Color(TINTA, 0.72))
		draw_rect(Rect2(r.position, Vector2(3 * u, alto)), H.ORO if on else Color(H.GRIS, 0.3))
		var e: Dictionary = l[i]
		var hecha: bool = e.get("hecha", false)
		var col := Color(H.GRIS, 0.75) if hecha or e.get("falta", false) else H.BLANCO
		var fs := int(14 * u)
		while H.mide(e.titulo, fs, 0.02, 700, false) > r.size.x - (40 if hecha else 22) * u and fs > 9: fs -= 1
		H.txt(self, r.position + Vector2(13, 20) * u, e.titulo, fs, col, 0.02, 700, false)
		H.txt(self, r.position + Vector2(13, 37) * u, e.get("sub", e.get("clase", "")), int(11.5 * u), H.ORO if e.get("clase", "") == Diario.PRINCIPAL else H.HIELO, 0.04, 600, false)
		if hecha: _visto(Vector2(r.end.x - 18 * u, r.position.y + 15 * u), u)
		_zonas.append([r, "sel%d" % i])
	if _tope > 0.0:                                                        # cuánto queda por ver
		draw_rect(Rect2(lista.end.x + 3 * u, lista.position.y + lista.size.y * _rueda / (_tope + lista.size.y), 2 * u, lista.size.y * lista.size.y / (_tope + lista.size.y)), Color(H.ORO, 0.6))
	var f := Rect2(lista.end.x + 12 * u, 56 * u, size.x - lista.end.x - 24 * u, size.y - 68 * u)
	_panel(f, u)
	var e: Dictionary = l[sel]
	var x := f.position.x + 20 * u; var w := f.size.x - 40 * u
	H.txt_recta(self, Vector2(x, f.position.y + 31 * u), e.titulo, int(20 * u), H.BLANCO, 0.02)
	H.txt(self, Vector2(x, f.position.y + 50 * u), e.get("sub", e.get("donde", "")), int(13 * u), H.ORO, 0.03, 600, false)
	var caja := Rect2(x, f.position.y + 62 * u, w, f.size.y - 74 * u)
	var y := caja.position.y - _rueda2
	if e.get("cita", "") != "":
		y += _parrafo(Vector2(x, y), e.cita, w, int(14.5 * u), H.HIELO, 600, caja) + 9 * u
	y += _parrafo(Vector2(x, y), e.get("texto", e.get("nota", "")), w, int(14 * u), H.GRIS, 600, caja) + 8 * u
	for p: Array in e.get("pasos", []):
		if y >= caja.position.y and y + 20 * u <= caja.end.y:
			if p[1]: _visto(Vector2(x + 8 * u, y + 10 * u), u)
			else: draw_arc(Vector2(x + 8 * u, y + 10 * u), 5 * u, 0, TAU, 16, H.GRIS, 1.4 * u, true)
			H.txt(self, Vector2(x + 24 * u, y + 15 * u), p[0], int(14 * u), H.GRIS if p[1] else H.BLANCO, 0.0, 600, false)
		y += 23 * u
	_tope2 = maxf(y + _rueda2 - caja.end.y, 0.0)
	if _tope2 > 1.0:
		draw_rect(Rect2(f.end.x - 7 * u, caja.position.y + caja.size.y * _rueda2 / (_tope2 + caja.size.y), 2 * u, caja.size.y * caja.size.y / (_tope2 + caja.size.y)), Color(H.ORO, 0.6))

func _visto(c: Vector2, u: float) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-5, 0) * u, c + Vector2(-1.5, 4) * u, c + Vector2(5.5, -4.5) * u]), H.ORO, 2.2 * u, true)
