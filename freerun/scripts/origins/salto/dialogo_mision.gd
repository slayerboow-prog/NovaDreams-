class_name DialogoMision
extends Dialogo
## Conversaciones de una misión con los retratos y la caja de la campaña (Dialogo), pero con los textos de la propia misión:
## no dependen de que la campaña esté abierta y se pueden volver a oír si se repite la misión.

var dichas := {}

func di(id: String, urgente := false) -> bool:
	if dichas.has(id) or Guion.escena(id).is_empty():
		return false
	dichas[id] = true
	if urgente:
		_cola.clear()
		if _id != "":                       # corta lo que se estuviera diciendo
			_id = ""
			_voz.stop()
		_cola.push_front(id)
	else:
		_cola.append(id)
	return true

## Se cambia de sitio: lo que quedaba por decir del anterior ya no viene a cuento
func calla() -> void:
	_cola.clear()

## Cuando habla el atleta, mueve la boca
func _compone() -> void:
	super._compone()
	var l := linea()
	if l.size() > 1 and String(l[0]) == "SEBASTIÁN" and OriginsRun.active is SaltoRun and is_instance_valid((OriginsRun.active as SaltoRun).sebas):
		(OriginsRun.active as SaltoRun).sebas.decir(String(l[1]), minf(_dura - 0.5, String(l[1]).length() * 0.075))
	if l.size() > 1 and String(l[0]) == "MÁXIMO" and is_instance_valid(AtletaMirada.mio):
		AtletaMirada.mio.decir(String(l[1]), minf(_dura - 0.5, String(l[1]).length() * 0.075))

## En una escena de película no hay caja ni retrato: subtítulos, abajo, como en el cine
func _draw() -> void:
	var r := OriginsRun.active
	if not (r is SaltoRun and is_instance_valid((r as SaltoRun).pelicula) and (r as SaltoRun).pelicula.activa) or not _pres.is_empty():
		super._draw()
		return
	if _id == "" or _a <= 0.0:
		return
	var l := linea()
	if l.size() < 2:
		return
	var s := _s()
	var quien := String(l[0])
	var c: Color = COLOR.get(quien, Color("f5f8ff"))
	var fs := int(21.0 * s)
	var ancho := minf(size.x * 0.72, 900.0 * s)
	var f := HudEstilo.recta(fs, 0.4, 600)
	var alto := f.get_multiline_string_size(String(l[1]), HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, 3).y
	var y := size.y * 0.90 - alto * 0.5
	var nombre := HudEstilo.recta(int(13.0 * s), 3.0, 700)
	draw_string(nombre, Vector2((size.x - ancho) * 0.5, y - 6.0 * s), quien, HORIZONTAL_ALIGNMENT_CENTER, ancho, int(13.0 * s), Color(c, _a * 0.95))
	draw_multiline_string_outline(f, Vector2((size.x - ancho) * 0.5, y + fs), String(l[1]), HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, 3, int(5.0 * s), Color(0, 0, 0, _a * 0.85))
	draw_multiline_string(f, Vector2((size.x - ancho) * 0.5, y + fs), String(l[1]), HORIZONTAL_ALIGNMENT_CENTER, ancho, fs, 3, Color(1, 1, 1, _a))
