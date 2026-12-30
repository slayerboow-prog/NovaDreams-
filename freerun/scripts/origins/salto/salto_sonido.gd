class_name SaltoSonido
## Sonidos propios del salto entre universos. Cada momento tiene un nombre; si en assets/audio/origins hay un archivo con ese
## nombre (.ogg), suena ese, y si no, el sonido de siempre del juego. Así se pueden ir cambiando uno a uno sin tocar la misión.

const DIR := "res://assets/audio/origins/"
static var _c := {}

static func de(nombre: String) -> AudioStream:
	if not _c.has(nombre):
		var ruta := DIR + nombre + ".ogg"
		_c[nombre] = load(ruta) if ResourceLoader.exists(ruta) else null
	return _c[nombre]

## Lo toca una vez, colgado de `padre` (se quita solo al acabar). Devuelve false si no hay archivo.
static func toca(padre: Node, nombre: String, vol := 1.0, tono := 1.0) -> bool:
	var s := de(nombre)
	if s == null or not is_instance_valid(padre):
		return false
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Master"
	p.volume_db = linear_to_db(clampf(vol, 0.02, 1.5)) - 3.0
	p.pitch_scale = tono
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return true
