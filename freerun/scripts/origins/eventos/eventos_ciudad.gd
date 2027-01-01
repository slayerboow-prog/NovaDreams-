class_name EventosCiudad
extends Node3D
## LA GENTE Y LOS SUCESOS DE LA CIUDAD (Barcelona de Origins): los turistas con cámara de los sitios turísticos y, de
## cuando en cuando, un robo en la calle que abre la secundaria «atrapar al ladrón». Lleva también lo que se ve en
## pantalla de todo ello: los avisos, la pregunta de aceptar o denegar y el contador de la persecución.
##   EventosCiudad.monta(run, distrito)          # run: la misión/ciudad de Origins (OriginsRun) con ese barrio
var run: OriginsRun
var game: Node
var jugador: PlayerController
var distrito: BcnDistrito
var azar := RandomNumberGenerator.new()
var turistas: Turistas
var ladron: Ladron
var capitulos: CapitulosCiudad         # el capítulo de la historia que toca, esperando en su sitio
var rival: Luchador                     # el cuerpo del ladrón cuando hay que pelear: se trae al montar, no en mitad
var robos := 0
var ultimo_caso := ""
var resultados: Array = []
var _proximo := 45.0                    # s hasta el próximo robo
var _capa: CanvasLayer
var _pint: Control
var _aviso := ["", "", Color.WHITE]
var _aviso_t := 9.0
var _preg := {}                         # {titulo, texto, responde}
var _sigue := ["", 0.0]

static func monta(r: OriginsRun, d: BcnDistrito) -> EventosCiudad:
	if r == null or d == null or not is_instance_valid(r.root):
		return null
	var e := EventosCiudad.new()
	e.run = r
	e.game = r.game
	e.jugador = r.game.player
	e.distrito = d
	e.azar.randomize()
	r.root.add_child(e)
	e.rival = Luchador.crea(r.game, "saqueador")
	e.rival.visible = false
	e.tree_exiting.connect(func() -> void:
		if is_instance_valid(e.rival): e.rival.queue_free())
	e.turistas = Turistas.new()
	e.add_child(e.turistas)
	e.turistas.monta(e)
	e._capa = CanvasLayer.new()
	e._capa.layer = 6
	e.add_child(e._capa)
	e._pint = Control.new()
	e._pint.set_anchors_preset(Control.PRESET_FULL_RECT)
	e._pint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e._pint.draw.connect(e._dibuja)
	e._capa.add_child(e._pint)
	return e

## Para la tarjeta de Barcelona de Origins: espera a que la ciudad esté en pie y le pone su gente
static func cuando_este(g: Node) -> void:
	var n := Node.new()
	g.add_child(n)
	var tope := 0
	while tope < 60 * 300:
		tope += 1
		await g.get_tree().process_frame
		if not is_instance_valid(g):
			return
		var r := OriginsRun.active
		if r is BcnRun and is_instance_valid(r.root) and (r as BcnRun).distrito != null and not g.in_menu and not is_instance_valid(BcnCarga.viva):
			var e := monta(r, (r as BcnRun).distrito)
			if e:
				e.capitulos = CapitulosCiudad.monta(e)
			break
	n.queue_free()

func avisa(titulo: String, texto: String, color: Color) -> void:
	_aviso = [titulo, texto, color]
	_aviso_t = 0.0

## Quita el aviso que hubiera en pantalla (al empezar un combate, que tiene sus propios rótulos)
func calla() -> void:
	_aviso_t = 9.0

func sigue(texto: String, queda: float) -> void:
	_sigue = [texto, queda]

func pregunta(titulo: String, texto: String, responde: Callable) -> void:
	_preg = {"titulo": titulo, "texto": texto, "responde": responde}

func cierra_pregunta() -> void:
	_preg = {}

func responde(si: bool) -> void:
	if _preg.is_empty():
		return
	var r: Callable = _preg.responde
	_preg = {}
	r.call(si)

## Un robo ahora (las pruebas lo piden; el juego lo llama solo cada cierto tiempo). `cual` vacío: uno distinto al último
func roba(cual := "") -> bool:
	if is_instance_valid(ladron) or is_instance_valid(Combate.activo) or is_instance_valid(Combate.cine) or is_instance_valid(CombateLibre.activo):
		return false
	if cual == "":
		var casos := Ladron.CASOS.keys()
		casos.erase(ultimo_caso)
		cual = String(casos[azar.randi() % casos.size()])
	ladron = Ladron.lanza(self, cual, rival)
	if ladron == null:
		return false
	ultimo_caso = cual
	robos += 1
	ladron.acabada.connect(func(como: String) -> void:
		resultados.append(como)
		_proximo = azar.randf_range(80.0, 150.0))
	return true

func _process(dt: float) -> void:
	_aviso_t += dt
	if not is_instance_valid(ladron) and not is_instance_valid(Combate.activo) and not is_instance_valid(Combate.cine) and not is_instance_valid(CombateLibre.activo) and not game.in_menu:
		_proximo -= dt
		if _proximo <= 0.0:
			_proximo = 20.0                              # si ahora no hay calle cerca, se vuelve a intentar enseguida
			roba()
	_pint.queue_redraw()

func _botones() -> Array:
	var tam := _pint.get_viewport_rect().size
	var g := tam.y / 720.0
	var y := tam.y * 0.5 + 44.0 * g
	return [Rect2(tam.x * 0.5 - 250.0 * g, y, 236.0 * g, 62.0 * g), Rect2(tam.x * 0.5 + 14.0 * g, y, 236.0 * g, 62.0 * g)]

func _input(e: InputEvent) -> void:
	if _preg.is_empty():
		return
	var p: Variant = null
	if e is InputEventScreenTouch and e.pressed:
		p = e.position
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		p = e.position
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_E or e.physical_keycode == KEY_ENTER:
			responde(true)
		elif e.physical_keycode == KEY_Q:
			responde(false)
		return
	if p != null:
		var b := _botones()
		if (b[0] as Rect2).has_point(p):
			get_viewport().set_input_as_handled()
			responde(true)
		elif (b[1] as Rect2).has_point(p):
			get_viewport().set_input_as_handled()
			responde(false)

func _dibuja() -> void:
	var c := _pint
	var tam := c.get_viewport_rect().size
	var g := tam.y / 720.0
	# el aviso: dos líneas, arriba al centro, unos segundos
	if _aviso_t < 3.2 and String(_aviso[0]) != "":
		var a := clampf(_aviso_t / 0.12, 0.0, 1.0) * (1.0 - smoothstep(2.6, 3.2, _aviso_t))
		var col: Color = _aviso[2]
		var f1 := HudEstilo.recta(int(26 * g), 0.14, 800)
		var f2 := HudEstilo.recta(int(17 * g), 0.1, 700)
		# (con su sombra: sobre el cielo claro de la tarde, las letras solas no se leen)
		c.draw_rect(Rect2(tam.x * 0.5 - 300 * g, 122 * g, 600 * g, 66 * g), Color(0.02, 0.04, 0.08, 0.6 * a))
		c.draw_string(f1, Vector2(0, 150 * g), String(_aviso[0]), HORIZONTAL_ALIGNMENT_CENTER, tam.x, int(26 * g), Color(col.r, col.g, col.b, a))
		c.draw_string(f2, Vector2(0, 178 * g), String(_aviso[1]), HORIZONTAL_ALIGNMENT_CENTER, tam.x, int(17 * g), Color(1, 1, 1, a * 0.92))
	# la persecución: a cuánto está y el tiempo que queda
	if String(_sigue[0]) != "":
		var f := HudEstilo.recta(int(18 * g), 0.12, 800)
		var ancho := 260.0 * g
		c.draw_string(f, Vector2(tam.x * 0.5 - ancho * 0.5, 96 * g), String(_sigue[0]), HORIZONTAL_ALIGNMENT_CENTER, ancho, int(18 * g), Color(1.0, 0.5, 0.35))
		c.draw_rect(Rect2(tam.x * 0.5 - ancho * 0.5, 104 * g, ancho, 6 * g), Color(1, 1, 1, 0.16))
		c.draw_rect(Rect2(tam.x * 0.5 - ancho * 0.5, 104 * g, ancho * float(_sigue[1]), 6 * g), Color(1.0, 0.5, 0.35))
	# la pregunta: aceptar o denegar
	if not _preg.is_empty():
		var ft := HudEstilo.recta(int(22 * g), 0.14, 800)
		var fx := HudEstilo.recta(int(16 * g), 0.1, 700)
		var caja := Rect2(tam.x * 0.5 - 290.0 * g, tam.y * 0.5 - 70.0 * g, 580.0 * g, 200.0 * g)
		c.draw_rect(caja, Color(0.03, 0.05, 0.09, 0.86))
		c.draw_rect(caja, Color(1.0, 0.5, 0.35, 0.9), false, 2.0 * g)
		c.draw_string(ft, Vector2(caja.position.x, caja.position.y + 42 * g), String(_preg.titulo), HORIZONTAL_ALIGNMENT_CENTER, caja.size.x, int(22 * g), Color(1.0, 0.5, 0.35))
		c.draw_string(fx, Vector2(caja.position.x, caja.position.y + 74 * g), String(_preg.texto), HORIZONTAL_ALIGNMENT_CENTER, caja.size.x, int(16 * g), Color(1, 1, 1, 0.95))
		var b := _botones()
		var rot := ["ACEPTAR", "DENEGAR"]
		var cols := [Color(0.35, 0.9, 0.55), Color(0.8, 0.84, 0.91)]
		for k in 2:
			var r: Rect2 = b[k]
			c.draw_rect(r, Color(0.02, 0.04, 0.08, 0.9))
			c.draw_rect(r, cols[k], false, 2.5 * g)
			c.draw_string(ft, Vector2(r.position.x, r.position.y + 41 * g), rot[k], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(20 * g), cols[k])
