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

var en_off := false

## Se cambia de sitio: lo que quedaba por decir del anterior ya no viene a cuento
func calla() -> void:
	_cola.clear()

## Cuando habla el atleta, mueve la boca
func _compone() -> void:
	super._compone()
	var l := linea()
	if en_off:                              # voz en off: se oye (se lee), pero nadie mueve la boca
		return
	if l.size() > 1 and String(l[0]) == "SEBASTIÁN" and OriginsRun.active is SaltoRun and is_instance_valid((OriginsRun.active as SaltoRun).sebas):
		(OriginsRun.active as SaltoRun).sebas.decir(String(l[1]), minf(_dura - 0.5, String(l[1]).length() * 0.075))
	if l.size() > 1 and String(l[0]) == "MÁXIMO" and is_instance_valid(AtletaMirada.mio):
		AtletaMirada.mio.decir(String(l[1]), minf(_dura - 0.5, String(l[1]).length() * 0.075))

## En una escena de película no hay caja ni retrato: los subtítulos los pone el director (Pelicula), sobre sus bandas
func _draw() -> void:
	var r := OriginsRun.active
	if r is SaltoRun and is_instance_valid((r as SaltoRun).pelicula) and (r as SaltoRun).pelicula.activa and _pres.is_empty():
		return
	super._draw()
