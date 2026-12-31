class_name Dialogo
extends Control
## Conversaciones de la campaña en pantalla, sin quitar el control. Las escenas esperan su turno: nunca se
## pisan ni tapan un cartel, y cada una se oye una sola vez por partida. Una a medias se repite otro día.

const TOPE_IZQ := 0.24                     # hasta aquí llega la palanca (fracción del ancho)
const TOPE_DER := 0.665                    # y aquí empiezan los botones de acción
const ANCHO := 760.0                        # entre la palanca y los botones, en un lienzo de 720 de alto
const COLOR := {"SEBASTIÁN": Color("20bfff"), "TÚ": Color("ffc400"),
	"EL ECO": Color("7fd6ff"), "VOR": Color("ffd98a")}
const LETRAS := 46.0                        # letras por segundo al aparecer
const LETRA := preload("res://assets/fonts/SairaSemiCondensed-600.woff2")

## Visiones cósmicas (Estallido) que se ven justo antes de la primera frase de estas escenas
const VISION := {}

signal termina(id: String)
var _vision: Estallido
var ocupado := Callable()                   # devuelve true mientras haya otro cartel en pantalla
var quieto := Callable()                    # devuelve true si el juego está en pausa o en el menú
var _cola: Array[String] = []
var _id := ""
var _n := 0
var _t := 0.0
var _a := 0.0                               # opacidad
var _reloj := 0.0
var _parrafo := TextParagraph.new()
var _voz := AudioStreamPlayer.new()
var _marcas := []                           # cambios de expresión de la frase grabada
var _dura := 0.0
var _cara := ""                             # expresión a la vista
var _antes: Texture2D                       # la anterior, mientras se funden
var _cara_t := 0.0
var _entra := 0.0                           # 0..1: el retrato entra una vez y se queda mientras siga la escena
var _pres := []                             # presentación de la expedición: [capítulo, nombre, lema]
var _pres_t := 0.0
const PRES := 5.2                           # lo que dura

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_voz)

func _exit_tree() -> void:
	Retratos.suelta()

## Abre una expedición con Sebastián de cuerpo entero y el nombre del capítulo. No quita el control.
func presenta(capitulo: String) -> void:
	_pres = Guion.titulo(capitulo)
	_pres_t = 0.0

## Pide una escena. Devuelve false si ya se vio o ya espera. urgente: pasa delante de las que esperan.
func di(id: String, urgente := false) -> bool:
	if not Campana.abierta or Campana.vista(id) or id == _id or id in _cola:
		return false
	if Guion.escena(id).is_empty():
		push_error("No existe la escena %s" % id)
		return false
	if urgente:
		_cola.push_front(id)
	else:
		_cola.append(id)
	return true

func hablando() -> bool:
	return _id != "" or not _cola.is_empty() or not _pres.is_empty()

func linea() -> Array:
	return Guion.escena(_id).lineas[_n] if _id != "" else []

static func dura(texto: String) -> float:
	return clampf(1.0 + texto.length() / 16.0, 1.7, 9.0)

func _process(dt: float) -> void:
	if quieto.is_valid() and quieto.call():
		visible = false
		_voz.stream_paused = true
		return
	visible = true
	_voz.stream_paused = false
	_reloj += dt
	if not _pres.is_empty():
		_pres_t += dt
		if _pres_t > PRES:
			_pres = []
		queue_redraw()
		return
	if _id == "":
		_a = 0.0
		if _cola.is_empty() or (ocupado.is_valid() and ocupado.call()):
			return
		if VISION.has(_cola[0]) and _vision == null:
			_vision = Estallido.lanza(self, VISION[_cola[0]], true)
			return
		if is_instance_valid(_vision) and _vision.is_inside_tree() and not _vision.is_queued_for_deletion():
			return
		_vision = null
		_id = _cola.pop_front()
		_n = 0
		_t = 0.0
		_entra = 0.0
		_cara = ""
		_compone()
	_t += dt
	_entra = minf(_entra + dt * 3.2, 1.0)
	_gesto(dt)
	var d := _dura
	_a = clampf(_t / 0.16, 0.0, 1.0) * clampf((d - _t) / 0.14, 0.0, 1.0)
	if _t >= d:
		_n += 1
		_t = 0.0
		if _n >= Guion.escena(_id).lineas.size():
			var fin := _id
			_id = ""
			_antes = null
			if _cola.is_empty():
				Retratos.suelta()
			Campana.marca(fin)
			termina.emit(fin)
		else:
			_compone()
	queue_redraw()

func _compone() -> void:
	var s := _s()
	var l := linea()
	_parrafo.clear()
	_parrafo.width = (ANCHO - (ALTO_RETRATO if _con_retrato() else 0.0)) * s
	# en el móvil, los botones de la derecha empiezan al 68 % del ancho y la palanca acaba al 24 %: el cuadro
	# (retrato + texto) cabe entero entre los dos, y si la frase es larga da más líneas en vez de ensancharse
	if Settings.is_mobile():
		var hueco := (ALTO_RETRATO * Retratos.REL - 6.0) * s if _con_retrato() else 0.0
		_parrafo.width = minf(_parrafo.width, maxf(size.x * (TOPE_DER - TOPE_IZQ) - hueco - 96.0 * s, 200.0 * s))
	_parrafo.add_string(String(l[1]), LETRA, int(23 * s))
	var clave := Guion.clave(_id, _n)
	_voz.stream = Retratos.voz(l[0], clave)
	_marcas = Retratos.marcas(clave) if _voz.stream else []
	_dura = _voz.stream.get_length() + 0.35 if _voz.stream else dura(l[1])
	if _voz.stream:
		_voz.play()
	if l[0] == "TÚ" and is_instance_valid(AtletaMirada.mio):      # el atleta mueve la boca con lo que dice
		AtletaMirada.mio.decir(String(l[1]), _dura - 0.35 if _voz.stream else minf(_dura - 0.5, String(l[1]).length() * 0.075))

## Quién se ve: Sebastián, mientras habla. Cuando contesta otro, su ficha se retira.
func _con_retrato() -> bool:
	return Retratos.tiene(linea()[0])

func _gesto(dt: float) -> void:
	_cara_t += dt
	if not _con_retrato():
		_cara = ""
		return
	var e := Retratos.expresion(linea()[2], _marcas, _t)
	if e != _cara:
		_antes = Retratos.imagen(linea()[0], _cara) if _cara != "" else null
		_cara = e
		_cara_t = 0.0

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

const MARINO := HudEstilo.NOCHE
const HIELO := Color(0.96, 0.973, 1.0)
const ALTO_RETRATO := 176.0

func _draw() -> void:
	if not _pres.is_empty():
		_draw_presenta()
		return
	if _id == "" or _a <= 0.0:
		return
	var s := _s()
	var l := linea()
	var quien := String(l[0])
	var c: Color = COLOR.get(quien, Color("f5f8ff"))
	var retrato := _con_retrato()
	var radio := String(Guion.escena(_id).tipo) == "radio" and quien != "TÚ"
	var hueco := (ALTO_RETRATO * Retratos.REL - 6.0) * s if retrato else 0.0
	var ancho := maxf(_parrafo.get_size().x, 230.0 * s) + 96.0 * s
	var alto := maxf(_parrafo.get_size().y + 50.0 * s, 104.0 * s if retrato else 0.0)
	var r := Rect2(Vector2((size.x - ancho - hueco) * 0.5 + hueco, size.y * 0.79 - alto), Vector2(ancho, alto))
	if Settings.is_mobile():
		r.position.x = clampf(r.position.x, size.x * TOPE_IZQ + hueco, maxf(size.x * TOPE_DER - ancho, size.x * TOPE_IZQ + hueco))
	r.position.y += (1.0 - _a) * 8.0 * s
	HudEstilo.panel(self, r, s, _a, false, 0.84)
	if retrato:
		if Guion.escena(_id).cuerpo:
			_draw_cuerpo(r.position.x - hueco * 0.5, size.y * 0.9, size.y * 0.74, _a)
		else:
			_draw_retrato(Vector2(r.position.x - hueco + 2.0 * s, r.end.y - ALTO_RETRATO * s), ALTO_RETRATO * s, c)
	# quién habla: onda si llega por el pinganillo, rombo si está delante
	var o := r.position + Vector2(38.0 * s, alto * 0.5)
	if radio:
		var suena := _voz.playing or (_voz.stream == null and _t < String(l[1]).length() / LETRAS + 0.6)
		for i in 5:
			var h := (5.0 + 13.0 * absf(sin(_reloj * (7.0 + i * 1.7) + i * 1.3)) if suena else 4.0) * s
			var x := o.x + (i - 2) * 7.0 * s
			draw_line(Vector2(x, o.y - h * 0.5), Vector2(x, o.y + h * 0.5), Color(c, _a), 3.6 * s)
	else:
		var q := 10.0 * s
		draw_colored_polygon(PackedVector2Array([o - Vector2(0, q), o + Vector2(q, 0), o + Vector2(0, q), o - Vector2(q, 0)]), Color(c, _a))
	var x0 := r.position.x + 72.0 * s
	HudEstilo.txt(self, Vector2(x0, r.position.y + 27.0 * s), quien, int(18 * s), Color(HudEstilo.ORO, _a), 0.04)
	var ci := get_canvas_item()
	var y := r.position.y + 34.0 * s
	# con voz, el texto acompaña a la grabación; sin ella, aparece a su ritmo
	var quedan := int(_t * (String(l[1]).length() / maxf(_dura - 0.6, 0.4) if _voz.stream else LETRAS * 1.6))
	for i in _parrafo.get_line_count():
		var tramo := _parrafo.get_line_range(i)
		var rid := _parrafo.get_line_rid(i)
		y += _parrafo.get_line_ascent(i)
		var visto := clampf(float(quedan - tramo.x) / maxf(tramo.y - tramo.x, 1.0), 0.0, 1.0)
		if visto > 0.0:
			TextServerManager.get_primary_interface().shaped_text_draw(rid, ci, Vector2(x0, y), -1.0, _parrafo.get_line_width(i) * visto + 1.0, Color(HIELO, _a))
		y += _parrafo.get_line_descent(i)

## Ficha inclinada con el retrato: entra desde la izquierda, respira despacio y funde una expresión con otra
func _draw_retrato(o: Vector2, h: float, c: Color) -> void:
	var tex := Retratos.imagen(linea()[0], _cara)
	if tex == null:
		return
	var e := 1.0 - pow(1.0 - _entra, 3.0)
	var a := minf(e, _a if _n == 0 or _t > _dura * 0.5 else 1.0)
	o.x -= (1.0 - e) * 46.0 * h / ALTO_RETRATO
	var w := h * Retratos.REL
	var d := h * Retratos.INCLINA
	var p := PackedVector2Array([o + Vector2(d, 0), o + Vector2(w, 0), o + Vector2(w - d, h), o + Vector2(0, h)])
	var u := h / ALTO_RETRATO
	var atras := p.duplicate()
	for i in 4:
		atras[i] += Vector2(-7, 6) * u
	draw_colored_polygon(atras, Color(c, 0.9 * a))
	draw_colored_polygon(p, Color(MARINO, a))
	var f := smoothstep(0.0, 0.2, _cara_t)
	var golpe := 0.05 * pow(1.0 - clampf(_cara_t / 0.32, 0.0, 1.0), 2.0)      # al cambiar de gesto la imagen se acerca un poco
	var z := 1.0 / (1.035 + golpe + 0.012 * sin(_reloj * 0.7))
	if _antes and f < 1.0:
		_lamina(p, o, w, h, _antes, 1.0 / 1.035, a)
	_lamina(p, o, w, h, tex, z, a * (f if _antes else 1.0))
	# base oscura para que asiente en el cuadro, filo de luz y contorno
	var m := h * 0.72
	var q := PackedVector2Array([o + Vector2(d * 0.28, m), o + Vector2(w - d * 0.72, m), p[2], p[3]])
	draw_polygon(q, PackedColorArray([Color(MARINO, 0), Color(MARINO, 0), Color(MARINO, 0.62 * a), Color(MARINO, 0.62 * a)]))
	var b := p.duplicate()
	b.append(p[0])
	draw_polyline(b, Color(c, 0.95 * a), 2.2 * u, true)
	draw_line(p[0] + Vector2(2, 2) * u, p[0].lerp(p[1], 0.42) + Vector2(0, 2) * u, Color(HIELO, 0.9 * a), 2.0 * u, true)

func _lamina(p: PackedVector2Array, o: Vector2, w: float, h: float, tex: Texture2D, z: float, a: float) -> void:
	var uv := PackedVector2Array()
	for q in p:
		uv.append((((q - o) / Vector2(w, h)) - Vector2(0.5, 0.5)) * z + Vector2(0.5, 0.5))
	draw_colored_polygon(p, Color(1, 1, 1, a), uv, tex)

## Sebastián de cuerpo entero, con los pies fundidos en la base
func _draw_cuerpo(x: float, suelo: float, h: float, a: float) -> void:
	var tex := Retratos.imagen("SEBASTIÁN", "cuerpo")
	var w := h * tex.get_width() / tex.get_height()
	var corte := 0.74
	var x0 := x - w * 0.5
	var y0 := suelo - h
	draw_texture_rect_region(tex, Rect2(x0, y0, w, h * corte), Rect2(0, 0, tex.get_width(), tex.get_height() * corte), Color(1, 1, 1, a))
	var ym := y0 + h * corte
	draw_polygon(PackedVector2Array([Vector2(x0, ym), Vector2(x0 + w, ym), Vector2(x0 + w, suelo), Vector2(x0, suelo)]),
		PackedColorArray([Color(1, 1, 1, a), Color(1, 1, 1, a), Color(1, 1, 1, 0), Color(1, 1, 1, 0)]),
		PackedVector2Array([Vector2(0, corte), Vector2(1, corte), Vector2(1, 1), Vector2(0, 1)]), tex)

func _draw_presenta() -> void:
	var s := _s()
	var t := _pres_t
	var a := clampf(t / 0.35, 0.0, 1.0) * clampf((PRES - t) / 0.45, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - clampf(t / 0.7, 0.0, 1.0), 3.0)
	var y0 := size.y * 0.3
	var y1 := size.y * 0.68
	var d := (y1 - y0) * Retratos.INCLINA
	# banda inclinada que se apaga hacia la derecha: el mundo sigue a la vista
	var fin := size.x * (0.35 + 0.65 * e)
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(fin, y0), Vector2(fin - d, y1), Vector2(0, y1)]),
		PackedColorArray([Color(MARINO, 0.94 * a), Color(MARINO, 0.12 * a), Color(MARINO, 0.12 * a), Color(MARINO, 0.94 * a)]))
	var azul := HudEstilo.BLANCO
	for y: float in [y0, y1]:
		draw_polygon(PackedVector2Array([Vector2(0, y - 1.5 * s), Vector2(fin, y - 1.5 * s), Vector2(fin, y + 1.5 * s), Vector2(0, y + 1.5 * s)]),
			PackedColorArray([Color(azul, a), Color(azul, 0), Color(azul, 0), Color(azul, a)]))
	_draw_cuerpo(size.x * 0.235 - (1.0 - e) * 90.0 * s + t * 3.0 * s, size.y * 0.99, size.y * 0.85, a)
	var x := size.x * 0.37 + (1.0 - e) * 60.0 * s
	HudEstilo.txt(self, Vector2(x + 8.0 * s, y0 + 58.0 * s), String(_pres[0]), int(25 * s), Color(azul, a))
	var tam := int(82 * s)
	while HudEstilo.mide(_pres[1], tam) > size.x * 0.58 and tam > 20:
		tam -= 2
	HudEstilo.txt(self, Vector2(x, y0 + 142.0 * s), String(_pres[1]), tam, Color(HIELO, a))
	var g := clampf((t - 0.35) / 0.5, 0.0, 1.0)
	var barra := minf(HudEstilo.mide(_pres[1], tam), size.x * 0.5) * (1.0 - pow(1.0 - g, 3.0))
	draw_colored_polygon(PackedVector2Array([Vector2(x + 3 * s, y0 + 162 * s), Vector2(x + 3 * s + maxf(barra, 1.0), y0 + 162 * s),
		Vector2(x + maxf(barra, 1.0) - 1 * s, y0 + 168 * s), Vector2(x, y0 + 168 * s)]), Color(HudEstilo.ORO, a))
	if _pres.size() > 2:
		HudEstilo.txt(self, Vector2(x + 4.0 * s, y0 + 208.0 * s), "LA RUNA DEL ORIGEN · " + String(_pres[2]), int(26 * s), Color(HudEstilo.ORO, a * g))
