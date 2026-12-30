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

## El ambiente de un sitio: suena en bucle, bajito, y se cambia fundiendo cuando se pasa a otro mundo.
## AMBIENTES: qué se oye en cada mundo y a qué volumen
const AMBIENTES := {"azoteas": ["amb_ciudad", 0.55], "barrio": ["amb_ciudad", 0.42], "casa": ["amb_ciudad", 0.22], "vuelta": ["amb_ciudad", 0.22],
	"soles": ["amb_viento", 0.5], "hielo": ["amb_hielo", 0.6], "entre": ["ancestral", 0.35], "puente": ["amb_viento", 0.3], "templos": ["amb_viento", 0.35]}
static var _amb: AudioStreamPlayer
static var _amb_n := ""

static func ambiente(padre: Node, mundo: String) -> void:
	var q: Array = AMBIENTES.get(mundo, ["", 0.0])
	var nombre := String(q[0])
	if nombre == _amb_n and is_instance_valid(_amb):
		return
	calla(padre)
	_amb_n = nombre
	var s := de(nombre)
	if s == null or not is_instance_valid(padre):
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_amb = AudioStreamPlayer.new()
	_amb.stream = s
	_amb.bus = canal("Ambiente")
	_amb.volume_db = -50.0
	padre.add_child(_amb)
	_amb.play()
	padre.create_tween().tween_property(_amb, "volume_db", linear_to_db(float(q[1])) - 4.0, 1.6)

static func calla(padre: Node) -> void:
	if is_instance_valid(_amb):
		var viejo := _amb
		if is_instance_valid(padre):
			var t := padre.create_tween()
			t.tween_property(viejo, "volume_db", -50.0, 1.2)
			t.tween_callback(viejo.queue_free)
		else:
			viejo.queue_free()
	_amb = null
	_amb_n = ""

## Canales de mezcla propios (se crean si no existen): "Ambiente" para lo que suena de fondo y en los sitios
static func canal(nombre: String) -> String:
	if AudioServer.get_bus_index(nombre) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nombre)
		AudioServer.set_bus_send(i, "Master")
	return nombre

## Un sonido que está en un sitio del mundo y suena en bucle: se oye más cerca o más lejos, y a un lado o a otro
static func en_sitio(donde: Node3D, nombre: String, vol := 1.0, alcance := 30.0) -> AudioStreamPlayer3D:
	var s := de(nombre)
	if s == null or not is_instance_valid(donde):
		return null
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = canal("Ambiente")
	p.unit_size = alcance * 0.22
	p.max_distance = alcance
	p.volume_db = linear_to_db(clampf(vol, 0.02, 2.0))
	p.autoplay = true
	donde.add_child(p)
	return p

## Cuando alguien habla, lo de fondo baja para que se le entienda, y vuelve después
static func agacha(hablan: bool, dt: float) -> void:
	var i := AudioServer.get_bus_index("Ambiente")
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, move_toward(AudioServer.get_bus_volume_db(i), -9.0 if hablan else 0.0, dt * 14.0))
