class_name KitPop
extends Control
## Rótulo de truco con el estilo de la hoja: pincelada del color del aviso, halo y
## letra deportiva en cursiva. Sirve para la recepción (PERFECTO, LIMPIO…) y los avisos.

var text := ""
var col := KitUI.YEL
var font_px := 22
var big := false

func setup(t: String, c: Color, px: int, is_big := false) -> KitPop:
	text = t
	col = c
	font_px = px
	big = is_big
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit()
	return self

func set_text(t: String, c: Color) -> void:
	text = t
	col = c
	_fit()
	queue_redraw()

func _fit() -> void:
	var w := KitUI.tw(text, font_px) + font_px * (2.4 if big else 1.6)
	custom_minimum_size = Vector2(w, font_px * (1.7 if big else 1.45))
	size = custom_minimum_size

## Texto oscuro sobre pinceladas claras (amarillo, verde, blanco); blanco sobre las oscuras
func _ink_on(c: Color) -> bool:
	return c.get_luminance() > 0.62

func _draw() -> void:
	if text == "":
		return
	var r := Rect2(Vector2.ZERO, size)
	var c := Color(col, 1.0)
	if big:
		KitUI.brush(self, r.grow_individual(18, 12, 18, 12), Color(c, 0.55), true)   # halo
	KitUI.brush(self, Rect2(r.position + Vector2(5, 4), r.size), Color(0, 0, 0, 0.45))  # sombra
	KitUI.brush(self, r, c)
	if big:                                                   # raya de acento debajo
		KitUI.brush(self, Rect2(r.position.x + r.size.x * 0.18, r.end.y - 4, r.size.x * 0.64, 7),
			Color(KitUI.MAG if c.h > 0.08 and c.h < 0.45 else KitUI.CYAN, 0.95))
	var ink := _ink_on(c)
	var base := Vector2(0, r.size.y * 0.5 + font_px * 0.36)
	KitUI.txt(self, base, text, font_px, KitUI.INK if ink else KitUI.WHITE, 0 if ink else 4,
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 800)
