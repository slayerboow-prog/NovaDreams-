class_name KitPop
extends Control
## Aviso de partida con el estilo del marcador: la recepción (PERFECTO, LIMPIO…) y los avisos cortos.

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

const H := preload("res://scripts/ui/hud_estilo.gd")

func _fit() -> void:
	var w := H.mide_recta(text, _px(), 0.10) + font_px * (3.0 if big else 2.2)
	custom_minimum_size = Vector2(w, font_px * (1.75 if big else 1.6))
	size = custom_minimum_size

## Banda azul noche que se apaga por los dos lados, línea fina arriba y abajo y texto recto.
## Los avisos corrientes van en blanco; el color se queda para lo bueno (amarillo) y lo malo (rojo).
func _draw() -> void:
	if text == "":
		return
	var c := H.BLANCO
	if col.h < 0.09 or col.h > 0.9:
		c = H.ROJO.lerp(H.BLANCO, 0.1) if col.s > 0.25 else H.BLANCO
	elif col.h < 0.2 and col.s > 0.25:
		c = H.ORO
	var m := size.x * 0.5
	var no := Color(H.NOCHE, 0.0)
	var si := Color(H.NOCHE, 0.68)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(m, 0), Vector2(m, size.y), Vector2(0, size.y)]), PackedColorArray([no, si, si, no]))
	draw_polygon(PackedVector2Array([Vector2(m, 0), Vector2(size.x, 0), size, Vector2(m, size.y)]), PackedColorArray([si, no, no, si]))
	var g := maxf(font_px * 0.05, 1.0)
	for y: float in [0.0, size.y]:
		var l := Color(c, 0.75 if big else 0.4)
		draw_polyline_colors(PackedVector2Array([Vector2(size.x * 0.12, y), Vector2(m, y), Vector2(size.x * 0.88, y)]), PackedColorArray([Color(l, 0), l, Color(l, 0)]), g, true)
	# letra recta y gruesa, espaciada (como el nombre del lugar en el rótulo de título)
	var px := _px()
	var base := size.y * 0.5 + px * 0.36
	H.txt_recta(self, Vector2(m - H.mide_recta(text, px, 0.10) * 0.5, base), text, px, c, 0.10)

## La letra recta y espaciada ocupa más que la cursiva de antes: un punto menos de cuerpo
func _px() -> int:
	return int(font_px * 0.88)
