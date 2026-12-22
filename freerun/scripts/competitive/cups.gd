extends Node
## CUP SYSTEM (autoload "Cups"): copas, ligas, temporadas, recompensas estéticas, estadísticas e
## historial del modo competitivo. Se guarda en user://competitive.cfg con una suma de control:
## si el archivo se edita a mano, se detecta y se vuelve a los datos válidos anteriores.
##
## Las copas solo cambian a través de apply_result(), que valida el resultado (puntuaciones y
## duración posibles para ese modo). Abandonar una partida empezada cuenta como derrota (también si
## se cierra la app a mitad: se aplica al volver a abrir).
## Cuando el modo online (Supabase) esté activo, el servidor repite esta validación y es quien
## decide las copas; este archivo queda como copia local.

signal changed
signal season_changed(old_season: int, new_season: int, rewards: Array)

var PATH := SafeFile.path("competitive.cfg")     # (las pruebas usan otro archivo)
const SALT := "profect-freerunn-cups-v1"
const HISTORY_MAX := 25

var player_name := ""
var cups := 0
var best_cups := 0
var season := 0
var season_best := 0
var streak := 0                         # >0 victorias seguidas, <0 derrotas seguidas
var stats := {}                         # modo -> {"w", "l", "d", "best"}
var history: Array = []                 # últimas partidas (la más reciente primero)
var unlocked: Array = []                # ids de recompensas desbloqueadas
var equipped := {"title": "t_rookie", "emblem": "e_bronze", "celebration": "c_fist", "fx": "", "skin": ""}
var season_log: Array = []              # [{season, best_cups, family, rewards}]
var pending := {}                       # partida empezada y no terminada (abandono)
var tamper_detected := false
var last_result := {}

func _ready() -> void:
	load_data()
	check_season()
	if not pending.is_empty():
		# Se cerró la app con una partida en curso: cuenta como abandono
		var p := pending.duplicate()
		pending = {}
		apply_abandon(p)

# ------------------------------------------------------------------ persistencia

func _payload() -> Dictionary:
	return {"name": player_name, "cups": cups, "best": best_cups, "season": season, "season_best": season_best,
		"streak": streak, "stats": stats, "history": history, "unlocked": unlocked, "equipped": equipped,
		"season_log": season_log, "pending": pending}

static func _digest(d: Dictionary) -> String:
	return (JSON.stringify(d, "", true) + SALT).sha256_text()

func load_data() -> void:
	var cfg: ConfigFile = SafeFile.load_cfg(PATH).cfg
	if cfg.get_sections().is_empty():
		_defaults()
		return
	var d: Dictionary = cfg.get_value("cups", "data", {})
	var sig: String = cfg.get_value("cups", "sig", "")
	if d.is_empty() or _digest(d) != sig:
		tamper_detected = not d.is_empty()
		var bak: Dictionary = cfg.get_value("cups", "backup", {})
		var bsig: String = cfg.get_value("cups", "backup_sig", "")
		if not bak.is_empty() and _digest(bak) == bsig:
			d = bak
		else:
			_defaults()
			return
	player_name = String(d.get("name", ""))
	cups = int(d.get("cups", 0))
	best_cups = int(d.get("best", cups))
	season = int(d.get("season", 0))
	season_best = int(d.get("season_best", cups))
	streak = int(d.get("streak", 0))
	stats = d.get("stats", {})
	history = d.get("history", [])
	unlocked = d.get("unlocked", [])
	var eq: Dictionary = d.get("equipped", {})
	for k in eq:
		equipped[k] = eq[k]
	season_log = d.get("season_log", [])
	pending = d.get("pending", {})
	_unlock_by_cups()

func _defaults() -> void:
	player_name = "Atleta%04d" % (randi() % 10000)
	cups = 0
	best_cups = 0
	season = CompData.season_at(Time.get_unix_time_from_system())
	season_best = 0
	streak = 0
	stats = {}
	history = []
	unlocked = []
	season_log = []
	pending = {}
	_unlock_by_cups()
	save()

func save() -> void:
	var cfg := ConfigFile.new()
	var old := ConfigFile.new()
	if old.load(PATH) == OK:
		# copia de seguridad del último estado válido
		var od: Dictionary = old.get_value("cups", "data", {})
		var osig: String = old.get_value("cups", "sig", "")
		if not od.is_empty() and _digest(od) == osig:
			cfg.set_value("cups", "backup", od)
			cfg.set_value("cups", "backup_sig", osig)
	var d := _payload()
	cfg.set_value("cups", "data", d)
	cfg.set_value("cups", "sig", _digest(d))
	SafeFile.save_cfg(PATH, cfg)
	changed.emit()

# ------------------------------------------------------------------ ligas y recompensas

func league_index() -> int:
	return CompData.league_index(cups)

func league_name() -> String:
	return CompData.league_name(cups)

func wins(mode := "") -> int:
	return _sum("w", mode)

func losses(mode := "") -> int:
	return _sum("l", mode)

func draws(mode := "") -> int:
	return _sum("d", mode)

func _sum(k: String, mode: String) -> int:
	var n := 0
	for m in stats:
		if mode == "" or m == mode:
			n += int(stats[m].get(k, 0))
	return n

func matches_played() -> int:
	return wins() + losses() + draws()

func win_rate() -> float:
	var n := matches_played()
	return 0.0 if n == 0 else float(wins()) / float(n)

func is_unlocked(id: String) -> bool:
	return id in unlocked

## Desbloquea las recompensas por copas máximas alcanzadas. Devuelve las nuevas.
func _unlock_by_cups() -> Array:
	var fresh := []
	for r in CompData.REWARDS:
		if best_cups >= int(r.cups) and not (r.id in unlocked):
			unlocked.append(r.id)
			fresh.append(r.id)
	return fresh

func equip(id: String) -> bool:
	var r := CompData.reward(id)
	if r.is_empty() or not is_unlocked(id):
		return false
	equipped[r.type] = id
	save()
	return true

func equipped_title() -> String:
	return String(CompData.reward(String(equipped.get("title", ""))).get("name", ""))

# ------------------------------------------------------------------ temporadas

func season_days_left() -> float:
	return maxf(0.0, (CompData.season_end(season) - Time.get_unix_time_from_system()) / 86400.0)

func season_progress() -> float:
	var total := CompData.SEASON_DAYS
	return clampf(1.0 - season_days_left() / total, 0.0, 1.0)

## Al empezar una temporada nueva: recompensa por la mejor liga de la anterior y reinicio suave.
func check_season(now := -1.0) -> bool:
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	var s := CompData.season_at(now)
	if season <= 0:
		season = s
		save()
		return false
	if s <= season:
		return false
	var old := season
	var fam := CompData.league_family(season_best)
	var rewards := ["season_%d_%s" % [old, CompData.FAMILIES[fam].to_lower()]]
	season_log.append({"season": old, "best_cups": season_best, "family": fam, "rewards": rewards})
	for r in rewards:
		if not (r in unlocked):
			unlocked.append(r)
	cups = CompData.season_reset(cups)
	season = s
	season_best = cups
	streak = 0
	save()
	season_changed.emit(old, s, rewards)
	return true

# ------------------------------------------------------------------ copas

## Copas que se ganan o pierden. result: "win" | "loss" | "draw".
## Base según la dificultad; contra rivales con más copas se gana más y se pierde menos.
static func delta_for(result: String, tier: int, my_cups: int, opp_cups: int) -> int:
	var t: Dictionary = CompData.TIERS[clampi(tier, 0, CompData.TIERS.size() - 1)]
	var diff := clampf(float(opp_cups - my_cups) / 400.0, -0.6, 0.6)
	match result:
		"win":
			return maxi(int(round(float(t.win) * (1.0 + diff))), 5)
		"loss":
			var l := maxi(int(round(float(t.loss) * (1.0 - diff))), 3)
			if my_cups < 100:
				l = int(ceil(l * 0.5))        # protección de novato (Bronce I)
			return -l
		_:
			return int(round(float(t.win) * diff * 0.5))

## Comprueba que un resultado es posible antes de tocar las copas.
static func validate(m: Dictionary) -> String:
	var mode := String(m.get("mode", ""))
	if not (mode in CompData.MODES):
		return "modo desconocido"
	var res := String(m.get("result", ""))
	if not (res in ["win", "loss", "draw"]):
		return "resultado desconocido"
	var dur := float(m.get("duration", 0.0))
	var my := float(m.get("my_score", 0.0))
	var opp := float(m.get("opp_score", 0.0))
	match mode:
		"flip":
			if my < -10.0 or my > 60.0 or opp < -10.0 or opp > 60.0:
				return "nota imposible"
			if dur < 6.0:
				return "partida demasiado corta"
		"race":
			# en carrera las "puntuaciones" son tiempos (0 = no terminó)
			var c := CompData.circuit_by_tier(int(m.get("tier", 0)))
			var min_t := CompData.path_length(c) / 12.0      # más rápido que 12 m/s de media es imposible
			if my > 0.0 and my < min_t:
				return "tiempo imposible"
			if dur < min_t * 0.8:
				return "partida demasiado corta"
		"freestyle":
			if my < -2000.0 or my > 60000.0 or opp > 60000.0:
				return "puntuación imposible"
			if dur < CompData.FS_TIME - 2.0:
				return "batalla incompleta"
	return ""

## Marca una partida como empezada (si no se termina, es un abandono = derrota)
func begin_match(m: Dictionary) -> void:
	pending = m.duplicate()
	save()

func cancel_pending() -> void:
	if not pending.is_empty():
		pending = {}
		save()

## Aplica el resultado de una partida. Devuelve el resumen para la pantalla final.
func apply_result(m: Dictionary) -> Dictionary:
	var err := validate(m)
	pending = {}
	if err != "":
		save()
		last_result = {"valid": false, "error": err, "delta": 0, "before": cups, "after": cups}
		return last_result
	var mode := String(m.mode)
	var res := String(m.result)
	var before := cups
	var lg_before := CompData.league_index(cups)
	var delta := delta_for(res, int(m.get("tier", 1)), cups, int(m.get("opp_cups", cups)))
	if res == "win" and streak >= 2:
		delta += mini(streak, 5)                 # racha: +1 por victoria seguida (máx. +5)
	cups = maxi(0, cups + delta)
	delta = cups - before
	best_cups = maxi(best_cups, cups)
	season_best = maxi(season_best, cups)
	var st: Dictionary = stats.get(mode, {"w": 0, "l": 0, "d": 0, "best": 0.0})
	match res:
		"win":
			st.w = int(st.w) + 1
			streak = maxi(streak, 0) + 1
		"loss":
			st.l = int(st.l) + 1
			streak = mini(streak, 0) - 1
		_:
			st.d = int(st.d) + 1
	var my := float(m.get("my_score", 0.0))
	if mode == "race":
		if my > 0.0 and (float(st.best) <= 0.0 or my < float(st.best)):
			st.best = my
	elif my > float(st.best):
		st.best = my
	stats[mode] = st
	var fresh := _unlock_by_cups()
	var entry := {"mode": mode, "tier": int(m.get("tier", 1)), "result": res, "delta": delta, "cups": cups,
		"opp": String(m.get("opp_name", "")), "opp_cups": int(m.get("opp_cups", 0)),
		"my": my, "opp_score": float(m.get("opp_score", 0.0)), "t": int(Time.get_unix_time_from_system()),
		"abandon": bool(m.get("abandon", false))}
	history.push_front(entry)
	while history.size() > HISTORY_MAX:
		history.pop_back()
	save()
	var lg_after := CompData.league_index(cups)
	last_result = {"valid": true, "delta": delta, "before": before, "after": cups, "result": res,
		"league_before": lg_before, "league_after": lg_after, "promoted": lg_after > lg_before,
		"demoted": lg_after < lg_before, "unlocked": fresh, "streak": streak}
	return last_result

## Abandonar (salir, cerrar la app o perder la conexión por tu parte) = derrota con +25 % de copas
func apply_abandon(m: Dictionary) -> Dictionary:
	var mm := m.duplicate()
	mm["result"] = "loss"
	mm["abandon"] = true
	mm["duration"] = maxf(float(mm.get("duration", 0.0)), 999.0)
	mm["my_score"] = 0.0
	if String(mm.get("mode", "")) == "race":
		mm["my_score"] = 0.0
	var r := apply_result(mm)
	if r.get("valid", false):
		var extra := int(round(float(r.delta) * 0.25))
		cups = maxi(0, cups + extra)
		r.delta = cups - int(r.before)
		r.after = cups
		if not history.is_empty():
			history[0].delta = r.delta
			history[0].cups = cups
		save()
	return r

# ------------------------------------------------------------------ perfil online (servidor)

var online_synced := false

## El perfil online manda: copas, récord y racha son los que guarda el servidor.
func adopt_server_profile(p: Dictionary) -> void:
	if p.is_empty():
		return
	player_name = String(p.get("name", player_name))
	cups = int(p.get("cups", cups))
	best_cups = int(p.get("best_cups", best_cups))
	season_best = int(p.get("season_best", season_best))
	streak = int(p.get("streak", streak))
	if int(p.get("season", 0)) > 0:
		season = int(p.season)
	online_synced = true
	_unlock_by_cups()
	save()

## Resultado decidido por el servidor: actualiza el perfil local y el historial.
## d: respuesta de Online.report() · m: resumen de la partida (modo, nivel, puntuaciones)
func apply_server_result(m: Dictionary, d: Dictionary) -> Dictionary:
	pending = {}
	var st_name := String(d.get("status", ""))
	if st_name != "done":
		save()
		var reason := String((d.get("result", {}) if typeof(d.get("result")) == TYPE_DICTIONARY else {}).get("reason", d.get("error", "sin respuesta del servidor")))
		last_result = {"valid": false, "error": reason, "delta": 0, "before": cups, "after": cups, "server": true}
		return last_result
	var before := cups
	var lg_before := CompData.league_index(cups)
	var res := String(d.get("mine", m.get("result", "")))
	adopt_server_profile(d.get("profile", {}))
	var c: Dictionary = d.get("cups", {}) if typeof(d.get("cups")) == TYPE_DICTIONARY else {}
	if c.has("before"):
		before = int(c.before)
		lg_before = CompData.league_index(before)
	var mode := String(m.get("mode", ""))
	var st: Dictionary = stats.get(mode, {"w": 0, "l": 0, "d": 0, "best": 0.0})
	match res:
		"win": st.w = int(st.w) + 1
		"loss": st.l = int(st.l) + 1
		_: st.d = int(st.d) + 1
	stats[mode] = st
	var fresh := _unlock_by_cups()
	history.push_front({"mode": mode, "tier": int(m.get("tier", 1)), "result": res, "delta": cups - before, "cups": cups,
		"opp": String(m.get("opp_name", "")), "opp_cups": int(m.get("opp_cups", 0)), "my": float(m.get("my_score", 0.0)),
		"opp_score": float(m.get("opp_score", 0.0)), "t": int(Time.get_unix_time_from_system()),
		"abandon": bool(m.get("abandon", false)), "online": true})
	while history.size() > HISTORY_MAX:
		history.pop_back()
	save()
	var lg_after := CompData.league_index(cups)
	last_result = {"valid": true, "delta": cups - before, "before": before, "after": cups, "result": res,
		"league_before": lg_before, "league_after": lg_after, "promoted": lg_after > lg_before,
		"demoted": lg_after < lg_before, "unlocked": fresh, "streak": streak, "server": true}
	return last_result
