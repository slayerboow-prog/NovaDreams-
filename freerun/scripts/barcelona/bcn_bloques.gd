class_name BcnBloques
extends Node
## Mundo abierto: la ciudad se parte en bloques de 256 m (4 x 4 sectores). Los edificios de toda la ciudad están siempre a la vista; el detalle, las
## colisiones y los mapas de luz de cada bloque van en su propio paquete, que en la web se baja solo mientras se juega, antes de llegar a él.
## En el ordenador (y en las pruebas) ya está todo en el disco: no se baja nada.

const PIDE := 230.0                     # m a los que se pide un bloque
const SUELTA := 520.0                   # y a los que se borra su paquete de la memoria (volver a él lo baja otra vez)
const FRENA := 26.0                     # si se llega tan cerca de un bloque que aún no está, el juego espera

var d: BcnDistrito
var listos := {}                        # bloque -> true
var _bajando := {}                      # bloque -> HTTPRequest
var _fallos := {}                       # bloque -> cuándo se puede volver a intentar (ms)
var _existe := {}
var _web := OS.has_feature("web")
var _aviso: CanvasLayer
var _base := ""
signal listo(b: Vector2i)

static func de(k: Vector2i, n: int) -> Vector2i:
	return Vector2i(floori(float(k.x) / n), floori(float(k.y) / n))

static func fichero(zona: String, b: Vector2i) -> String:
	return "barcelona_%s_%d_%d.pck" % [zona, b.x, b.y]

func monta(quien: BcnDistrito) -> void:
	d = quien
	name = "Bloques"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in d.sectores:
		_existe[de(k, d.por_bloque)] = true
	if _web:
		_base = str(JavaScriptBridge.eval("new URL('.', location.href).href", true))
	else:
		listos = _existe.duplicate()

func _lado() -> float:
	return float(d.man.sector_m) * d.por_bloque

func dist(b: Vector2i, p: Vector3) -> float:
	var l := _lado()
	return Vector2(maxf(maxf(b.x * l - p.x, p.x - (b.x + 1) * l), 0.0), maxf(maxf(b.y * l - p.z, p.z - (b.y + 1) * l), 0.0)).length()

func esta(k: Vector2i) -> bool:
	return listos.has(de(k, d.por_bloque))

## Los que faltan a menos de r metros
func faltan(p: Vector3, r: float) -> Array:
	return _existe.keys().filter(func(b): return not listos.has(b) and dist(b, p) < r)

func mira(p: Vector3) -> void:
	if not _web:
		return
	var L := faltan(p, PIDE)
	L.sort_custom(func(a, b): return dist(a, p) < dist(b, p))
	for b: Vector2i in L:
		if _bajando.size() >= 2:
			break
		if not _bajando.has(b) and Time.get_ticks_msec() > int(_fallos.get(b, 0)):
			_pide(b)
	for b: Vector2i in listos.keys():
		if dist(b, p) > SUELTA:
			listos.erase(b)
			d.olvida(b)
			var f := "/tmp/" + fichero(d.zona(), b)
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)
	_espera(not faltan(p, FRENA).is_empty())

func _pide(b: Vector2i) -> void:
	var h := HTTPRequest.new()
	h.use_threads = false
	h.accept_gzip = false
	h.download_file = "/tmp/" + fichero(d.zona(), b)
	h.timeout = 90.0
	add_child(h)
	_bajando[b] = h
	h.request_completed.connect(func(res: int, cod: int, _c, _q):
		_bajando.erase(b)
		h.queue_free()
		if res == HTTPRequest.RESULT_SUCCESS and cod == 200 and ProjectSettings.load_resource_pack(h.download_file, false):
			listos[b] = true
			listo.emit(b)
		else:
			_fallos[b] = Time.get_ticks_msec() + 3000)
	if h.request(_base + BcnBocas.sitio(d.zona()) + fichero(d.zona(), b) + "?v=" + GameUI.VERSION) != OK:
		_bajando.erase(b)
		_fallos[b] = Time.get_ticks_msec() + 3000
		h.queue_free()

## Mejor un segundo parado que caer por un suelo que todavía no ha llegado
func _espera(si: bool) -> void:
	if BcnCarga.viva != null:
		return
	if si and _aviso == null:
		_aviso = CanvasLayer.new()
		_aviso.layer = 90
		var c := Control.new()
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_aviso.add_child(c)
		c.draw.connect(func():
			var t := "Llegando…"
			c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(KitUI.INK, 0.45))
			KitUI.txt(c, Vector2(c.size.x * 0.5 - KitUI.tw(t, 30) * 0.5, c.size.y * 0.5), t, 30, KitUI.WHITE))
		add_child(_aviso)
		get_tree().paused = true
	elif not si and _aviso != null:
		_aviso.queue_free()
		_aviso = null
		get_tree().paused = false

func _process(_dt: float) -> void:
	if _aviso != null and d and is_instance_valid(d.atleta):      # con el juego parado, el distrito no pregunta
		mira(d.atleta.global_position)

func _exit_tree() -> void:
	if _aviso != null:
		get_tree().paused = false
	if _web and d:
		for b: Vector2i in _existe:
			var f := "/tmp/" + fichero(d.zona(), b)
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)
