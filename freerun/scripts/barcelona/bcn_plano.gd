class_name BcnPlano
extends CanvasLayer
## El plano del metro: todos los barrios con su foto, en dos filas (tres si son muchos). Para el juego mientras está abierto (así los mandos táctiles no se quedan los toques).

signal elegido(barrio: String)
signal cerrado

var _c: Control
var _aqui := ""
var _botones: Array[Button] = []
var _listo := false

static func pon(g: Node, aqui: String) -> BcnPlano:
	var p := BcnPlano.new()
	p._aqui = aqui
	g.get_tree().root.add_child(p)
	return p

func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	get_tree().paused = true
	_c = Control.new()
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_c)
	_c.draw.connect(_pinta)
	for b: String in BcnBocas.destinos(_aqui):
		var bt := _boton()
		bt.disabled = b == _aqui
		bt.set_meta("barrio", b)
		bt.set_meta("foto", BcnBocas.foto(b))
		bt.draw.connect(_tarjeta.bind(bt))
		bt.pressed.connect(_elige.bind(b))
		_botones.append(bt)
	var v := _boton()
	v.name = "Volver"
	v.draw.connect(func():
		v.draw_rect(Rect2(Vector2.ZERO, v.size), Color(KitUI.INK, 0.7))
		v.draw_rect(Rect2(0, v.size.y - 2, v.size.x, 2), KitUI.YEL)
		var fs := int(v.size.y * 0.42)
		KitUI.txt(v, Vector2((v.size.x - KitUI.tw("VOLVER", fs)) * 0.5, v.size.y * 0.66), "VOLVER", fs, KitUI.WHITE))
	v.pressed.connect(cierra)
	_botones.append(v)
	_c.resized.connect(_coloca)
	_coloca()
	_c.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_c, "modulate:a", 1.0, 0.18)
	t.tween_callback(func(): _listo = true)      # el dedo con el que se corría no elige nada

func _boton() -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	for e: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	_c.add_child(b)
	return b

func _filas(n: int) -> int:
	return 2 if n <= 14 else 3

func _coloca() -> void:
	var s := _c.size
	var m := maxf(s.x * 0.045, 24.0)
	var hueco := s.x * 0.011
	var n := _botones.size() - 1
	var filas := _filas(n)
	var fila := ceili(n / float(filas))
	var paso := 0.68 / filas
	var al := s.y * (0.29 if filas == 2 else 0.18)      # caben y el dedo acierta también en el móvil
	var an := minf((s.x - m * 2.0 - hueco * (fila - 1)) / fila, al * (1.35 if filas == 2 else 1.9))
	for i in n:
		_botones[i].position = Vector2(m + (i % fila) * (an + hueco), s.y * (0.235 + paso * (i / fila)))
		_botones[i].size = Vector2(an, al)
		_botones[i].queue_redraw()
	_botones[n].size = Vector2(maxf(s.x * 0.16, 130.0), maxf(s.y * 0.095, 40.0))
	_botones[n].position = Vector2(s.x - m - _botones[n].size.x, s.y * 0.05)
	_c.queue_redraw()

func _pinta() -> void:
	var s := _c.size
	_c.draw_rect(Rect2(Vector2.ZERO, s), Color(KitUI.INK, 0.90))
	KitUI.titulo(_c, Vector2(maxf(s.x * 0.045, 24.0), s.y * 0.045), BcnBocas.ciudad(_aqui) + "\nELIGE BARRIO", int(s.y * 0.075), s.x * 0.6)
	var n := _botones.size() - 1
	var fila := ceili(n / float(_filas(n)))
	for f in _filas(n):                                # la línea del metro que une cada fila
		var u := mini((f + 1) * fila, n) - 1
		var y := _botones[f * fila].position.y - s.y * 0.022
		_c.draw_line(Vector2(_botones[f * fila].position.x + _botones[0].size.x * 0.5, y), Vector2(_botones[u].position.x + _botones[0].size.x * 0.5, y), Color(KitUI.YEL, 0.75), maxf(s.y * 0.006, 2.0))
	for i in n:
		var q := Vector2(_botones[i].position.x + _botones[i].size.x * 0.5, _botones[i].position.y - s.y * 0.022)
		var aqui: bool = _botones[i].disabled
		_c.draw_circle(q, s.y * 0.016, KitUI.YEL if aqui else KitUI.WHITE)
		_c.draw_circle(q, s.y * 0.009, KitUI.INK)

func _tarjeta(b: Button) -> void:
	var s := b.size
	var f: Texture2D = b.get_meta("foto")
	var viva := not b.disabled and (b.is_hovered() or b.button_pressed or b.has_focus())
	if f:
		var ts := f.get_size()
		var k := maxf(s.x / ts.x, s.y / ts.y)
		var r := s / k
		b.draw_texture_rect_region(f, Rect2(Vector2.ZERO, s), Rect2((ts - r) * 0.5, r), Color(1, 1, 1) if not b.disabled else Color(0.38, 0.40, 0.45))
	b.draw_rect(Rect2(0, s.y * 0.76, s.x, s.y * 0.24), Color(KitUI.INK, 0.82))
	var nom := BcnBocas.nombre(b.get_meta("barrio")).to_upper()
	var fs := int(s.y * 0.085)
	while fs > 9 and KitUI.tw(nom, fs) > s.x - 12.0:
		fs -= 1
	KitUI.txt(b, Vector2((s.x - KitUI.tw(nom, fs)) * 0.5, s.y * 0.90), nom, fs, KitUI.WHITE)
	if b.disabled:
		var t := "ESTÁS AQUÍ"
		var ft := int(s.y * 0.07)
		KitUI.txt(b, Vector2((s.x - KitUI.tw(t, ft)) * 0.5, s.y * 0.42), t, ft, KitUI.YEL)
	b.draw_rect(Rect2(Vector2.ONE, s - Vector2(2, 2)), KitUI.YEL if viva else Color(1, 1, 1, 0.22), false, 2.0)

func _elige(b: String) -> void:
	if not _listo:
		return
	_listo = false
	_suelta()
	elegido.emit(b)
	queue_free()

func cierra() -> void:
	if not _listo:
		return
	_listo = false
	_suelta()
	cerrado.emit()
	queue_free()

func _suelta() -> void:
	get_tree().paused = false

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cierra()

func _exit_tree() -> void:
	if _listo:
		_suelta()
