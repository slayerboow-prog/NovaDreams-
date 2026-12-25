class_name MovPruebaUI
extends Control
## Botonera de la zona de movimiento: dos filas abajo, entre el joystick y los botones de trucos, que se quedan como están.
class Tecla:
	extends Control
	var texto := ""
	var activa := false
	var accion: Callable

	func _init(t: String, a: Callable) -> void:
		texto = t
		accion = a
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed and e.index > 0):
			accept_event()
			accion.call()

	func _draw() -> void:
		var c := size.y * 0.22
		var q := PackedVector2Array([Vector2(c, 0), Vector2(size.x, 0), Vector2(size.x, size.y - c), Vector2(size.x - c, size.y), Vector2(0, size.y), Vector2(0, c)])
		draw_colored_polygon(q, Color(0.03, 0.06, 0.12, 0.78) if not activa else Color(0.03, 0.30, 0.62, 0.90))
		q.append(q[0])
		draw_polyline(q, Color(0.13, 0.75, 1.0, 0.5) if not activa else Color(1.0, 0.77, 0.1), 1.5, true)
		var fs := int(size.y * 0.42)
		while KitUI.tw(texto, fs) > size.x - 12.0 and fs > 9:
			fs -= 1
		KitUI.txt(self, Vector2((size.x - KitUI.tw(texto, fs)) * 0.5, size.y * 0.5 + fs * 0.36), texto, fs, Color(0.96, 0.97, 1.0), 0)

var prueba: MovPrueba
var _demos: Array = []
var _otras: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for d in MovPrueba.DEMOS:
		_demos.append(_pon(d, func(): prueba.haz(d)))
	_otras = [_pon("SALIR", func(): prueba.cerrar()), _pon("CÁMARA", func(): prueba.pon_vista(prueba.vista + 1)), _pon("LENTA", func(): prueba.pon_lenta(not prueba.lenta))]
	resized.connect(_ordena)
	_ordena()

func _pon(t: String, a: Callable) -> Tecla:
	var k := Tecla.new(t, a)
	add_child(k)
	return k

func _ordena() -> void:
	var s := clampf(size.y / 720.0, 0.55, 2.4)
	var x0 := 275.0 * s
	var ancho := minf(size.x - 575.0 * s, 700.0 * s) if size.x > 1000.0 * s else size.x - x0 * 2.0
	x0 += maxf(0.0, (size.x - 575.0 * s - ancho) * 0.5)
	var fila := func(ks: Array, y: float):
		var w := (ancho - 8.0 * s * (ks.size() - 1)) / ks.size()
		for i in ks.size():
			ks[i].position = Vector2(x0 + i * (w + 8.0 * s), y)
			ks[i].size = Vector2(w, 44.0 * s)
	fila.call(_otras, size.y - 116.0 * s)
	fila.call(_demos, size.y - 64.0 * s)

func _process(_dt: float) -> void:
	_otras[1].texto = "CÁMARA: " + String(MovPrueba.CAMARAS[prueba.vista][0])
	_otras[2].activa = prueba.lenta
	for k in _demos:
		k.activa = prueba.demo == k.texto
	for k in _otras + _demos:
		k.queue_redraw()
