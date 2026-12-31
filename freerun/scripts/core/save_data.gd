extends Node
## Récords, estadísticas y progresión (autoload "SaveData"). Se guarda en user://save.cfg.
## Diseñado para crecer: logros, desbloqueos, ropa y ghosts se guardan en secciones propias.

var PATH := SafeFile.path("save.cfg")
const AUTOSAVE := 15.0              # segundos: lo ganado y aún sin guardar se escribe solo
var load_note := ""                 # aviso para el jugador si hubo que recuperar una copia
var _auto_t := 0.0
var _js_hide: JavaScriptObject      # (hay que conservar la referencia)

var records := {}       # clave -> valor (mejor puntuación, mejor tiempo...)
var stats := {}         # clave -> contador (movimientos realizados, caídas...)
var ghosts := {}        # clave de reto -> Array de muestras del mejor recorrido
var progress := {}      # nivel, XP, puntos y atributos del atleta (ver Progression)
var gems := 0           # moneda premium (para el pase de batalla; de momento solo se muestra)
var coins := 0          # monedas ganadas jugando (tienda de equipaciones, sin dinero real)
var shop := {}          # owned: equipaciones compradas · equipped · claimed: logros cobrados
var movil := {}         # el teléfono: chats (contacto -> respuestas elegidas) y visto (contacto -> mensajes leídos)
var _coin_frac := 0.0

signal coins_changed
signal outfit_changed

signal progress_changed
var _dirty := false

func _ready() -> void:
	load_data()
	if OS.has_feature("web"):
		_js_hide = JavaScriptBridge.create_callback(func(_a): _on_hide())
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _js_hide)
		JavaScriptBridge.get_interface("window").addEventListener("pagehide", _js_hide)

func load_data() -> void:
	var r := SafeFile.load_cfg(PATH)
	var cfg: ConfigFile = r.cfg
	load_note = {"copia": "Tu partida estaba dañada: se ha recuperado la última copia",
		"perdido": "No se ha podido leer tu partida guardada: se empieza de nuevo"}.get(r.from, "")
	records = _clean(_dict(cfg, "records"))
	stats = _clean(_dict(cfg, "stats"))
	ghosts = _dict(cfg, "ghosts")
	progress = _dict(cfg, "progress")
	shop = _dict(cfg, "shop")
	movil = _dict(cfg, "movil")
	coins = _count(cfg, "coins")
	gems = _count(cfg, "gems")
	_fix_progress()

## Cada dato se comprueba antes de usarlo: uno con otra forma se descarta sin arrastrar al resto
static func _dict(cfg: ConfigFile, key: String) -> Dictionary:
	var v = cfg.get_value("data", key, {})
	return v if v is Dictionary else {}

static func _count(cfg: ConfigFile, key: String) -> int:
	var v = cfg.get_value("data", key, 0)
	return maxi(int(v), 0) if (v is int or v is float) and is_finite(v) else 0

static func _clean(d: Dictionary) -> Dictionary:
	for k in d.keys():
		if d[k] == null or (d[k] is float and not is_finite(d[k])):
			d.erase(k)
	return d

## Escribir la partida en mitad de un truco es un parón: se espera a un momento tranquilo (como mucho, un minuto).
var tranquilo := Callable()
const AUTOSAVE_TOPE := 60.0
func _process(dt: float) -> void:
	_auto_t += dt
	if _dirty and _auto_t >= AUTOSAVE:
		if tranquilo.is_valid() and _auto_t < AUTOSAVE_TOPE and not tranquilo.call():
			return
		save()

## La página se oculta o se cierra: copia inmediata y guardado normal
func _on_hide() -> void:
	SafeFile.mirror_web(PATH, _cfg())
	if _dirty:
		save()

## Guarda un récord si mejora. higher_is_better=false para tiempos.
func submit_record(key: String, value: float, higher_is_better := true) -> bool:
	var has := records.has(key)
	var better: bool = not has or (value > records[key] if higher_is_better else value < records[key])
	if better:
		records[key] = value
		_dirty = true
		if not tranquilo.is_valid():
			save()                # en partida lo escribe el autoguardado, en un momento tranquilo; al cerrar la página, _on_hide
	return better

func get_record(key: String, default_value = null):
	return records.get(key, default_value)

func _fix_progress() -> void:
	progress = Progression.migrate(progress)

## XP de un combo; devuelve los niveles subidos
func add_xp(amount: int) -> int:
	var ups := Progression.add_xp(progress, amount)
	_dirty = true
	if ups > 0:
		save()
	progress_changed.emit()
	return ups

func spend_point(stat: String) -> bool:
	var ok := Progression.spend(progress, stat)
	if ok:
		save()
		progress_changed.emit()
	return ok

func reset_stat_points() -> void:
	Progression.reset_stats(progress)
	save()
	progress_changed.emit()

## Solo pruebas: atleta de nivel 1 sin atributos (no se guarda)
func reset_progress_for_tests() -> void:
	progress = Progression.default_progress()
	progress.unlock_all = true               # las pruebas antiguas usan todos los movimientos
	Settings.rpg_survival = false            # sin daño ni agotamiento (t_rpg lo activa)
	Settings.rpg_skill_locks = false         # todo desbloqueado (t_rpg prueba el bloqueo aparte)
	progress_changed.emit()

## Monedas: 1 por cada 5 de experiencia ganada (más premios de logros y circuitos)
const COINS_PER_XP := 0.2
func add_coins_from_xp(xp: int) -> void:
	_coin_frac += xp * COINS_PER_XP
	var n := int(_coin_frac)
	if n > 0:
		_coin_frac -= n
		add_coins(n)

func add_coins(n: int) -> void:
	coins += n
	_dirty = true
	coins_changed.emit()

func add_stat(key: String, amount := 1) -> void:
	stats[key] = stats.get(key, 0) + amount
	_dirty = true

## El móvil ha cambiado (un mensaje leído, una respuesta dada): se guardará con lo demás
func cambia_movil() -> void:
	_dirty = true

func _cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("data", "records", records)
	cfg.set_value("data", "stats", stats)
	cfg.set_value("data", "ghosts", ghosts)
	cfg.set_value("data", "progress", progress)
	cfg.set_value("data", "coins", coins)
	cfg.set_value("data", "gems", gems)
	cfg.set_value("data", "shop", shop)
	cfg.set_value("data", "movil", movil)
	return cfg

func save() -> void:
	_auto_t = 0.0
	if SafeFile.save_cfg(PATH, _cfg()):
		_dirty = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dirty:
			save()
