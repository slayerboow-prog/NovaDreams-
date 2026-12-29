class_name AltarUI
extends Control
## PANTALLAS DE LOS ANCESTRALES: lo que está escrito en cada lugar, la conversación entre Sebastián y quien juega, el altar donde
## se entregan Precursores y el códice con lo hallado. Mientras está abierta, la partida espera.

const H := preload("res://scripts/ui/hud_estilo.gd")
const AZUL := Color("5cc4ff")
const CPS := 52.0

var game: Node
var rel: Reliquias
var modo := ""                            # texto | charla | elige | responde | altar | codice
var id := ""
var sel := 0
var _n := 0
var _t := 0.0
var _op := 0
var _hecho := 0.0                         # destello al conseguir un artefacto
var _zonas := []                          # [Rect2, acción]
var _capa: CanvasLayer
var _aparta := {}
var _pausa_mia := false

func montar(g: Node, r: Reliquias) -> void:
	game = g
	rel = r
	_capa = CanvasLayer.new()
	_capa.layer = 9
	_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	g.add_child(_capa)
	_capa.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func fuera() -> void:
	cierra()
	_capa.queue_free()

func lee(que: String) -> void:
	id = que
	_nuevo = Artefactos.lee(que)
	_ch = RadioSebas.charla(que)
	_abre("texto")

var _nuevo := false
var _ch: Array = []

func altar() -> void:
	id = ""
	sel = 0
	for i in Artefactos.ORDEN.size():                   # se abre por lo primero que ya se puede conseguir
		if Artefactos.pega(Artefactos.ORDEN[i]) == "":
			sel = i
			break
	_abre("altar")

func _abre(m: String) -> void:
	_pasa(m)
	if visible:
		return
	visible = true
	if not game.paused:
		_pausa_mia = true
		game.paused = true
		get_tree().paused = true
	for n: Node in [game.ui, rel.run.hud]:             # los marcadores de la partida se apartan
		_aparta[n] = n.visible
		n.visible = false

func _pasa(m: String) -> void:
	modo = m
	_n = 0
	_t = 0.0

func cierra() -> void:
	if not visible:
		return
	visible = false
	for n: Variant in _aparta:
		if is_instance_valid(n): n.visible = _aparta[n]
	_aparta.clear()
	if _pausa_mia:
		_pausa_mia = false
		game.paused = false
		get_tree().paused = false
	if _nuevo and is_instance_valid(rel.run.hud):
		_nuevo = false
		rel.radio.espera = 25.0
		if Artefactos.TEXTOS[id].has("trae"):
			rel.run.hud.flash("%s GUARDADO: SEBASTIÁN LO ESTUDIARÁ CUANDO SALGAS" % Artefactos.TEXTOS[id].trae)
		for a: String in Artefactos.ORDEN:
			if Artefactos.CAT[a].texto == id:
				rel.run.hud.title_card(Artefactos.TEXTOS[id].t, "El altar ya puede darte: %s" % Artefactos.CAT[a].n)

func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	_hecho = maxf(_hecho - dt, 0.0)
	queue_redraw()

# ------------------------------------------------------------------ toques

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		for z: Array in _zonas:
			if (z[0] as Rect2).has_point(e.position):
				haz(z[1])
				return
		haz("sigue")

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e.pressed or e.echo:
		return
	get_viewport().set_input_as_handled()
	match (e as InputEventKey).physical_keycode:
		KEY_ESCAPE: haz("cierra")
		KEY_1: haz("op0")
		KEY_2: haz("op1")
		KEY_UP: haz("sel%d" % posmod(sel - 1, 6))
		KEY_DOWN: haz("sel%d" % posmod(sel + 1, 6))
		KEY_TAB: haz("codice" if modo == "altar" else "altar")
		_: haz("entrega" if modo == "altar" else "sigue")

func haz(que: String) -> void:
	if que == "cierra":
		cierra()
	elif que.begins_with("sel") and modo in ["altar", "codice"]:
		sel = int(que.substr(3))
		_t = 0.0
	elif que in ["altar", "codice"] and modo in ["altar", "codice"]:
		_pasa(que)
	elif que.begins_with("op") and modo == "elige":
		_op = int(que.substr(2))
		Artefactos.contesta(id, _op)
		_pasa("responde")
	elif que == "entrega" and modo == "altar":
		var a: String = Artefactos.ORDEN[sel]
		if Artefactos.entrega(a):
			_hecho = 1.4
			Artefactos.aplica(game.player, true)
			rel.run._sfx("chime", 1.0, 0.8)
			rel.run._sfx("quake", 0.5, 1.3)
	elif que == "sigue":
		_sigue()

func _frase() -> String:
	var x: Dictionary = Artefactos.TEXTOS.get(id, {})
	match modo:
		"texto": return x.dice[_n]
		"charla": return _ch[_n][1]
		"elige": return _ch[-1][1]
		"responde": return x.op[_op][1]
	return ""

func _quien() -> String:
	return _ch[_n][0] if modo == "charla" else (_ch[-1][0] if modo == "elige" else "SEBASTIÁN")

func _sigue() -> void:
	if modo in ["altar", "codice", "elige"]:
		return
	if _t * CPS < _frase().length():                  # el primer toque acaba de escribir la frase
		_t = 999.0
		return
	var x: Dictionary = Artefactos.TEXTOS[id]
	match modo:
		"texto":
			if _n + 1 < (x.dice as Array).size():
				_n += 1
				_t = 0.0
			else:
				_pasa("charla")
		"charla":
			if _n + 2 < _ch.size():
				_n += 1
				_t = 0.0
			else:
				_pasa("elige")
				_t = 0.0
		"responde": cierra()

# ------------------------------------------------------------------ dibujo

func _s() -> float:
	return clampf(minf(size.y / 720.0, size.x / 1280.0), 0.4, 3.0)

func _draw() -> void:
	_zonas.clear()
	var s := _s()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.03, 0.065, 0.80 if modo != "charla" else 0.66))
	if modo in ["altar", "codice"]:
		_tabla(s)
	elif id != "":
		_lectura(s)
	var x := Rect2(Vector2(size.x - 104 * s, 20 * s), Vector2(84, 84) * s)
	var c := x.get_center()
	draw_circle(c, 30 * s, Color(H.NOCHE, 0.9))
	draw_arc(c, 30 * s, 0, TAU, 40, H.LINEA, 2.0 * s, true)
	for k: float in [-1.0, 1.0]:
		draw_line(c - Vector2(10, 10 * k) * s, c + Vector2(10, 10 * k) * s, H.BLANCO, 3.0 * s, true)
	_zonas.push_front([x, "cierra"])

## Párrafo con sombra; devuelve lo que ocupa de alto
func _parr(p: Vector2, t: String, ancho: float, fs: int, col: Color, letras := -1, centro := false, peso := 600) -> float:
	var f := H.letra(fs, 0.0, peso, false)
	var al := HORIZONTAL_ALIGNMENT_CENTER if centro else HORIZONTAL_ALIGNMENT_LEFT
	var tp := TextParagraph.new()
	tp.add_string(t, f, fs)
	tp.width = ancho
	tp.alignment = al
	tp.line_spacing = fs * 0.12
	var y := p.y
	var van := 0
	for i in tp.get_line_count():
		var r := tp.get_line_range(i)
		var li := t.substr(r.x, r.y - r.x).strip_edges(false, true)
		var w := f.get_string_size(li, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if letras >= 0:
			li = li.left(maxi(letras - van, 0))
		van += r.y - r.x
		var q := Vector2(p.x + ((ancho - w) * 0.5 if centro else 0.0), y + f.get_ascent(fs))
		if li != "":
			draw_string_outline(f, q, li, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(fs * 0.12)), Color(0.02, 0.03, 0.07, 0.5 * col.a))
			draw_string(f, q, li, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		y += tp.get_line_size(i).y + fs * 0.12
	return y - p.y

func _alto(t: String, ancho: float, fs: int) -> float:
	var tp := TextParagraph.new()
	tp.add_string(t, H.letra(fs, 0.0, 600, false), fs)
	tp.width = ancho
	var y := 0.0
	for i in tp.get_line_count(): y += tp.get_line_size(i).y + fs * 0.12
	return y

func _lectura(s: float) -> void:
	var x: Dictionary = Artefactos.TEXTOS[id]
	var cx := size.x * 0.5
	var y := 112.0 * s
	H.centro(self, Vector2(cx, y), String(x.clase), int(20 * s), AZUL, 0.22, 600)
	H.centro(self, Vector2(cx, y + 52 * s), String(x.t), int(48 * s), H.BLANCO, 0.04)
	for k: float in [-1.0, 1.0]:
		H.raya(self, Vector2(cx + k * 20 * s, y + 76 * s), Vector2(cx + k * 320 * s, y + 76 * s), 2.0 * s, Color(H.ORO, 0.8))
	H.rombo(self, Vector2(cx, y + 76 * s), 9.0 * s, H.ORO)
	var an := minf(860.0 * s, size.x - 120 * s)
	var t := _frase()
	var letras := int(_t * CPS)
	if modo == "texto":
		var fs := int(34 * s)
		_parr(Vector2(cx - an * 0.5, size.y * 0.5 - _alto(t, an, fs) * 0.5), t, an, fs, Color("dff1ff"), letras, true)
	else:
		var fs := int(30 * s)
		var yy := size.y * 0.37
		if modo == "responde":
			H.txt(self, Vector2(cx - an * 0.5, yy), "TÚ", int(20 * s), H.ORO, 0.08)
			yy += 12 * s + _parr(Vector2(cx - an * 0.5, yy + 8 * s), String(x.op[_op][0]), an, int(26 * s), Color(H.GRIS, 0.9)) + 36 * s
		var de := _quien()
		H.txt(self, Vector2(cx - an * 0.5, yy), "SEBASTIÁN · DESDE LA TIERRA" if de == "SEBASTIÁN" else de, int(20 * s), AZUL if de == "SEBASTIÁN" else H.ORO, 0.08)
		yy += _parr(Vector2(cx - an * 0.5, yy + 10 * s), t, an, fs, H.BLANCO, letras) + 34 * s
		if modo == "elige" and _t * CPS > t.length() * 0.8:
			for i in 2:
				var r := Rect2(Vector2(cx - an * 0.5, yy + i * 98 * s), Vector2(an, 84 * s))
				draw_colored_polygon(H.tumbado(r, 0.2), Color(H.NOCHE.lightened(0.05), 0.94))
				H.contorno(self, H.tumbado(r, 0.2), Color(H.ORO, 0.75), 2.0 * s)
				H.txt(self, r.position + Vector2(42, 52) * s, String(x.op[i][0]), int(27 * s), H.BLANCO, 0.0, 700, false)
				_zonas.append([r, "op%d" % i])
	if modo != "elige" and _t * CPS > t.length():
		H.centro(self, Vector2(cx, size.y - 48 * s), "TOCA PARA SEGUIR", int(18 * s), Color(H.GRIS, 0.55 + 0.35 * sin(_t * 4.0)), 0.12, 600)

func _precursor(c: Vector2, r: float, a := 1.0) -> void:
	draw_arc(c, r, 0, TAU, 32, Color(H.ORO, a), r * 0.17, true)
	var q := Vector2(r * 0.4, r * 0.72)
	draw_colored_polygon(PackedVector2Array([c - Vector2(0, q.y), c + Vector2(q.x, 0), c + Vector2(0, q.y), c - Vector2(q.x, 0)]), Color(AZUL, a))

func _tabla(s: float) -> void:
	var m := maxf(56.0 * s, (size.x - 1500.0 * s) * 0.5)
	H.txt(self, Vector2(m, 74 * s), "ALTAR DE LOS ANCESTRALES", int(40 * s), H.BLANCO, 0.03)
	var x0 := m
	for q: Array in [["altar", "ARTEFACTOS"], ["codice", "CÓDICE"]]:
		var w := H.mide(q[1], int(22 * s), 0.06) + 56 * s
		var r := Rect2(Vector2(x0, 92 * s), Vector2(w, 64 * s))
		var on: bool = modo == q[0]
		H.txt(self, r.position + Vector2(8, 40) * s, q[1], int(22 * s), H.ORO if on else H.GRIS, 0.06)
		if on: draw_line(r.position + Vector2(8, 54) * s, r.position + Vector2(w / s - 40, 54) * s, H.ORO, 3.0 * s, true)
		_zonas.append([r, q[0]])
		x0 += w
	var t := str(Artefactos.saldo())
	var xs := size.x - 136 * s - H.mide(t, int(44 * s), 0.02)
	_precursor(Vector2(xs - 34 * s, 62 * s), 21 * s)
	H.txt(self, Vector2(xs, 78 * s), t, int(44 * s), H.BLANCO, 0.02)
	var top := 164.0 * s
	var fila := minf((size.y - top - 20 * s) / 6.0, 92.0 * s)
	var wl := minf(size.x * 0.40, 560 * s)
	for i in 6:
		var a: String = Artefactos.ORDEN[i]
		var c: Dictionary = Artefactos.CAT[a]
		var sabe := Artefactos.leido(c.texto)
		var tuyo := Artefactos.tiene(a)
		var r := Rect2(Vector2(m, top + i * fila), Vector2(wl, fila - 8 * s))
		var on := i == sel
		draw_colored_polygon(H.tumbado(r, 0.14), Color(0.10, 0.20, 0.36, 0.95) if on else Color(H.NOCHE, 0.85))
		if on: H.contorno(self, H.tumbado(r, 0.14), H.ORO, 2.4 * s)
		var cy := r.get_center().y
		if modo == "altar":
			_icono(a, Vector2(r.position.x + 54 * s, cy), 24 * s, H.ORO if tuyo else (H.BLANCO if sabe else Color(H.GRIS, 0.4)))
			H.txt(self, Vector2(r.position.x + 100 * s, cy + 9 * s), c.n, int(24 * s), H.BLANCO if sabe or tuyo else Color(H.GRIS, 0.55), 0.02)
			if Artefactos.despierto(a):
				var k := Vector2(r.end.x - 34 * s, cy)
				draw_polyline(PackedVector2Array([k + Vector2(-11, 0) * s, k + Vector2(-3, 9) * s, k + Vector2(12, -10) * s]), H.ORO, 4.0 * s, true)
			else:
				_precursor(Vector2(r.end.x - 62 * s, cy), 12 * s, 1.0 if sabe else 0.4)
				H.txt(self, Vector2(r.end.x - 42 * s, cy + 9 * s), str(Artefactos.precio(a)), int(25 * s), Color(H.BLANCO, 1.0 if sabe else 0.45))
		else:
			var x: Dictionary = Artefactos.TEXTOS[Artefactos.TEXTOS.keys()[i]]
			var ley: bool = Artefactos.leido(Artefactos.TEXTOS.keys()[i])
			H.txt(self, Vector2(r.position.x + 34 * s, cy - 6 * s), x.clase, int(15 * s), Color(AZUL, 1.0 if ley else 0.45), 0.12, 600)
			H.txt(self, Vector2(r.position.x + 34 * s, cy + 22 * s), x.t if ley else "Aún no lo has encontrado", int(23 * s), H.BLANCO if ley else Color(H.GRIS, 0.55), 0.01)
		_zonas.append([r, "sel%d" % i])
	var d := Rect2(Vector2(m + wl + 48 * s, top), Vector2(size.x - m * 2.0 - wl - 48 * s, fila * 6.0 - 8 * s))
	if modo == "altar": _ficha(d, s)
	else: _pagina(d, s)

func _ficha(r: Rect2, s: float) -> void:
	var a: String = Artefactos.ORDEN[sel]
	var c: Dictionary = Artefactos.CAT[a]
	var x: Dictionary = Artefactos.TEXTOS[c.texto]
	var pega := Artefactos.pega(a)
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(18 * s, 0), Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, 18 * s)]), Color(H.NOCHE, 0.9))
	var ci := r.position + Vector2(74, 72) * s
	if _hecho > 0.0:
		for i in 3: draw_arc(ci, (44 + (1.4 - _hecho) * 190 + i * 16) * s, 0, TAU, 48, Color(AZUL, _hecho * 0.5), 3.0 * s, true)
	draw_circle(ci, 44 * s, Color(0.06, 0.13, 0.25))
	draw_arc(ci, 44 * s, 0, TAU, 48, H.ORO if pega != "historia" else Color(H.GRIS, 0.5), 2.6 * s, true)
	_icono(a, ci, 32 * s, H.ORO if Artefactos.tiene(a) else H.BLANCO)
	H.txt(self, r.position + Vector2(138, 84) * s, c.n, int(34 * s), H.BLANCO, 0.02)
	var an := r.size.x - 64 * s
	var y := r.position.y + 138 * s
	y += _parr(Vector2(r.position.x + 32 * s, y), c.que, an, int(26 * s), H.BLANCO) + 14 * s
	y += _parr(Vector2(r.position.x + 32 * s, y), c.uso2 if Artefactos.tiene(a) else c.uso, an, int(21 * s), AZUL) + 14 * s
	var b := Rect2(Vector2(r.position.x + 32 * s, r.end.y - 112 * s), Vector2(an, 84 * s))
	match pega:
		"": 
			draw_colored_polygon(H.tumbado(b, 0.2), H.ORO)
			H.centro(self, b.get_center() + Vector2(0, 11 * s), "%s: %d PRECURSORES" % ["DESPERTAR" if Artefactos.tiene(a) else "ENTREGAR", Artefactos.precio(a)], int(28 * s), Color(0.07, 0.08, 0.12), 0.03)
			_zonas.append([b, "entrega"])
		"historia":
			H.txt(self, b.position + Vector2(0, 20) * s, "PRIMERO DESCUBRE SU HISTORIA", int(20 * s), H.ORO, 0.05)
			_parr(b.position + Vector2(0, 34 * s), "%s (%s)" % [x.donde, String(x.clase).to_lower()], an, int(22 * s), H.GRIS)
		"precursores":
			var f := Artefactos.precio(a) - Artefactos.saldo()
			H.txt(self, b.position + Vector2(0, 50) * s, "%sTE FALTA%s %d PRECURSOR%s" % ["PARA DESPERTARLO " if Artefactos.tiene(a) else "", "" if f == 1 else "N", f, "" if f == 1 else "ES"], int(24 * s), H.GRIS, 0.04)
		_:
			H.txt(self, b.position + Vector2(0, 50) * s, "DESPIERTO", int(26 * s), H.ORO, 0.05)

func _pagina(r: Rect2, s: float) -> void:
	draw_colored_polygon(PackedVector2Array([r.position + Vector2(18 * s, 0), Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, 18 * s)]), Color(H.NOCHE, 0.9))
	var q: String = Artefactos.TEXTOS.keys()[sel]
	var x: Dictionary = Artefactos.TEXTOS[q]
	var an := r.size.x - 64 * s
	var p := r.position + Vector2(32, 34) * s
	if not Artefactos.leido(q):
		H.txt(self, p + Vector2(0, 24) * s, "SIN DESCUBRIR", int(26 * s), H.GRIS, 0.04)
		_parr(p + Vector2(0, 44 * s), x.donde, an, int(23 * s), AZUL)
		return
	H.txt(self, p + Vector2(0, 14) * s, x.t, int(28 * s), H.ORO, 0.02)
	p.y += 34 * s
	var de := ""                                           # lo que Sebastián ha descifrado con esta página
	for i: String in Artefactos.INFORMES:
		if Artefactos.INFORMES[i].pag == q and Artefactos.contado(i): de = Artefactos.INFORMES[i].nota
	var fs := int(21 * s)                                  # la página se ajusta para caber entera
	while fs > int(12 * s) and p.y + _alto(x.dice[0], an, fs) + _alto(x.dice[1], an, fs) + _alto(x.nota, an, fs) + (_alto(de, an, fs) + 50 * s if de != "" else 0.0) + 50 * s > r.end.y: fs -= 1
	for d: String in x.dice:
		p.y += _parr(p, d, an, fs, Color("bfe3ff")) + 5 * s
	p.y += 10 * s
	p.y += _parr(p, x.nota, an, fs, H.BLANCO)
	if de != "":
		H.txt(self, p + Vector2(0, 32 * s), "SEBASTIÁN, DESDE LA TIERRA", int(17 * s), H.ORO, 0.08)
		_parr(p + Vector2(0, 40 * s), de, an, fs, Color("ffe2a0"))

## Dibujos de los artefactos, con línea
func _icono(a: String, c: Vector2, r: float, col: Color) -> void:
	var g := maxf(r * 0.13, 1.5)
	var l := func(p: Array) -> void:
		var v := PackedVector2Array()
		for q: Vector2 in p: v.append(c + q * r)
		draw_polyline(v, col, g, true)
	match a:
		"brasa":
			for i in 3:
				var y := -0.45 + 0.45 * i
				l.call([Vector2(-0.95, y + 0.12), Vector2(-0.2, y), Vector2(0.35 + 0.25 * (1 - absi(i - 1)), y)])
			draw_circle(c + Vector2(0.68, 0) * r, r * 0.26, col)
		"talon":
			l.call([Vector2(0.25, -1.0), Vector2(-0.35, 0.05), Vector2(0.15, 0.05), Vector2(-0.15, 0.62)])
			l.call([Vector2(-0.95, 0.72), Vector2(-0.45, 0.72), Vector2(-0.15, 0.95), Vector2(0.2, 0.72), Vector2(0.95, 0.72)])
		"manos":
			for i in 4:
				var x := -0.42 + 0.28 * i
				l.call([Vector2(x, 0.1), Vector2(x, [-0.6, -0.88, -0.82, -0.52][i])])
			l.call([Vector2(-0.42, 0.05), Vector2(-0.82, -0.18), Vector2(-0.5, 0.45), Vector2(-0.22, 0.9), Vector2(0.3, 0.9), Vector2(0.45, 0.4), Vector2(0.42, 0.05)])
		"monte":
			l.call([Vector2(-1.0, 0.6), Vector2(-0.2, -0.75), Vector2(0.2, -0.1), Vector2(0.42, -0.42), Vector2(1.0, 0.6), Vector2(-1.0, 0.6)])
			l.call([Vector2(-0.3, 0.95), Vector2(0.3, 0.95)])
		"bronce":
			draw_arc(c + Vector2(0, 0.55) * r, r * 0.42, 0, TAU, 28, col, g * 1.4, true)
			l.call([Vector2(0, 0.0), Vector2(0, -0.95)])
			l.call([Vector2(-0.36, -0.58), Vector2(0, -0.95), Vector2(0.36, -0.58)])
		"alas":
			for k: float in [-1.0, 1.0]:
				l.call([Vector2(0.10 * k, 0.55), Vector2(0.45 * k, -0.35), Vector2(1.0 * k, -0.75), Vector2(0.9 * k, -0.15), Vector2(0.62 * k, 0.12), Vector2(0.62 * k, 0.35), Vector2(0.10 * k, 0.55)])
