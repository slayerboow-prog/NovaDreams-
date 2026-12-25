class_name VorPruebaUI
extends Control
## Botonera de la zona de pruebas de VOR: vistas abajo, acciones a la derecha, salir arriba.
var prueba: VorPrueba
var oculta := false
var _b: Array = []                       # [rect, texto, callable, activo, icono grande]
var _fps := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(dt: float) -> void:
	_fps = lerpf(_fps if _fps > 0.0 else 60.0, 1.0 / maxf(dt, 0.001), 0.06)
	queue_redraw()

func _s() -> float:
	return clampf(size.y / 720.0, 0.55, 2.4)

func _hace() -> void:
	_b.clear()
	var s := _s()
	var m := 46.0 * s                    # márgenes: esquinas redondeadas y muesca del teléfono
	_b.append([Rect2(m, 22 * s, 118 * s, 46 * s), "‹  SALIR", func(): prueba.cerrar(), false])
	_b.append([Rect2(size.x - m - 150 * s, 22 * s, 150 * s, 46 * s), "MOSTRAR" if oculta else "OCULTAR", func(): oculta = not oculta, false])
	if oculta:
		return
	var n := VorPrueba.VISTAS.size()
	var w := minf(150.0 * s, (size.x - m * 2.0) / n - 8.0 * s)
	var x := size.x * 0.5 - (w + 8.0 * s) * n * 0.5
	for i in n:
		_b.append([Rect2(x + i * (w + 8.0 * s), size.y - 66 * s, w, 46 * s), String(VorPrueba.VISTAS[i][0]), func(): prueba.pon_vista(i), prueba.vista == i])
	var xd := size.x - m - 210.0 * s
	var v := prueba.cosmos.vor
	_b.append([Rect2(xd, size.y * 0.5 - 60 * s, 210 * s, 52 * s), "MANIFESTAR", func(): prueba.reproduce_aparicion(), v.t_aparece >= 0.0])
	_b.append([Rect2(xd, size.y * 0.5 + 2 * s, 210 * s, 52 * s), "TENDER LA MANO", func(): prueba.reproduce_gesto(), v.t_gesto >= 0.0])
	for i in 4:
		_b.append([Rect2(m + (i % 2) * 62 * s, size.y * 0.5 - 60 * s + (i / 2) * 62 * s, 54 * s, 54 * s), ["+", "▲", "−", "▼"][i],
			[func(): prueba.acerca(0.8), func(): prueba.alza += 14.0, func(): prueba.acerca(1.25), func(): prueba.alza -= 14.0][i], false])

func _gui_input(e: InputEvent) -> void:
	_hace()
	var p := Vector2.INF
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		p = e.position
	if p != Vector2.INF:
		for b in _b:
			if (b[0] as Rect2).grow(4).has_point(p):
				(b[2] as Callable).call()
				accept_event()
				return
	prueba.gesto(e)
	accept_event()

func _draw() -> void:
	_hace()
	var s := _s()
	for b in _b:
		var r: Rect2 = b[0]
		var c := 9.0 * s
		var q := PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x, r.end.y), r.position + Vector2(0, c)])
		draw_colored_polygon(q, Color(0.03, 0.06, 0.12, 0.62) if not b[3] else Color(0.55, 0.36, 0.08, 0.80))
		q.append(q[0])
		draw_polyline(q, Color(0.13, 0.75, 1.0, 0.45) if not b[3] else Color(1.0, 0.77, 0.25, 0.95), maxf(1.0, 1.4 * s), true)
		var fs := int((26 if String(b[1]).length() == 1 else 20) * s)
		while KitUI.tw(b[1], fs) > r.size.x - 12 * s and fs > 9:
			fs -= 1
		KitUI.txt(self, Vector2(r.get_center().x - KitUI.tw(b[1], fs) * 0.5, r.get_center().y + fs * 0.36), b[1], fs, Color(0.96, 0.97, 1.0), 0)
	if not oculta:
		KitUI.txt(self, Vector2(46 + 134, 53) * s, "VOR — CÁMARA DE MANIFESTACIÓN", int(22 * s), Color(1.0, 0.86, 0.6), 0)
		if Settings.show_fps:
			KitUI.txt(self, Vector2(46, 92) * s, "%d FPS" % roundi(_fps), int(18 * s), Color(0.7, 0.85, 1.0), 0)
