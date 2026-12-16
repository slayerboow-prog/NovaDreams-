extends Node
## Récords, estadísticas y progresión (autoload "SaveData"). Se guarda en user://save.cfg.
## Diseñado para crecer: logros, desbloqueos, ropa y ghosts se guardan en secciones propias.

const PATH := "user://save.cfg"

var records := {}       # clave -> valor (mejor puntuación, mejor tiempo...)
var stats := {}         # clave -> contador (movimientos realizados, caídas...)
var ghosts := {}        # clave de reto -> Array de muestras del mejor recorrido
var progress := {}      # nivel, XP, puntos y atributos del atleta (ver Progression)
var gems := 0           # moneda premium (para el pase de batalla; de momento solo se muestra)
var coins := 0          # monedas ganadas jugando (tienda de equipaciones, sin dinero real)
var shop := {}          # owned: equipaciones compradas · equipped · claimed: logros cobrados
var _coin_frac := 0.0

signal coins_changed
signal outfit_changed

signal progress_changed
var _dirty := false

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		records = cfg.get_value("data", "records", {})
		stats = cfg.get_value("data", "stats", {})
		ghosts = cfg.get_value("data", "ghosts", {})
		progress = cfg.get_value("data", "progress", {})
		coins = int(cfg.get_value("data", "coins", 0))
		gems = int(cfg.get_value("data", "gems", 0))
		shop = cfg.get_value("data", "shop", {})
	_fix_progress()

## Guarda un récord si mejora. higher_is_better=false para tiempos.
func submit_record(key: String, value: float, higher_is_better := true) -> bool:
	var has := records.has(key)
	var better: bool = not has or (value > records[key] if higher_is_better else value < records[key])
	if better:
		records[key] = value
		_dirty = true
		save()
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

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("data", "records", records)
	cfg.set_value("data", "stats", stats)
	cfg.set_value("data", "ghosts", ghosts)
	cfg.set_value("data", "progress", progress)
	cfg.set_value("data", "coins", coins)
	cfg.set_value("data", "gems", gems)
	cfg.set_value("data", "shop", shop)
	cfg.save(PATH)
	_dirty = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _dirty:
			save()
