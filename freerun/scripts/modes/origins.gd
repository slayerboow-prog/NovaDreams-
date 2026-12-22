class_name Origins
extends Node
## ORIGINS: modo historia de 8 capítulos repartidos por los distritos de la isla.
## Cada capítulo lleva al atleta a su zona y tiene 3 misiones que solo cuentan dentro de ella
## (radio ZONE_R alrededor de la salida). Cada misión cumplida da monedas y XP; el capítulo
## completo da gemas. El capítulo n se abre con 2 misiones del capítulo n-1.
## El progreso se guarda en SaveData.records («origins_<cap>_<misión>» = 1).

const ZONE_R := 160.0

## Tipos de misión:
##   moves   hacer N movimientos dentro de la zona
##   chain   cerrar un combo de N movimientos o más
##   combo   cerrar un combo de N puntos o más
##   height  subir N metros por encima de la salida
const CHAPTERS := [
	{"title": "EL DESPERTAR", "zone": "ORIGINS", "spawn": "origins", "color": "ffd21f", "thumb": "city",
		"m": [["moves", 10], ["chain", 3], ["combo", 1500]]},
	{"title": "LUCES DE NEÓN", "zone": "NEON DISTRICT", "spawn": "neon", "color": "d43cff", "thumb": "freestyle",
		"m": [["moves", 15], ["chain", 4], ["combo", 3000]]},
	{"title": "HACIA EL CIELO", "zone": "SKYLINE", "spawn": "skyline", "color": "27c8ff", "thumb": "story3",
		"m": [["height", 3], ["moves", 15], ["combo", 4000]]},
	{"title": "LA ACADEMIA", "zone": "FREERUNNING ACADEMY", "spawn": "academy", "color": "8a6bff", "thumb": "gym",
		"m": [["moves", 20], ["chain", 5], ["combo", 5000]]},
	{"title": "ZONA INDUSTRIAL", "zone": "INDUSTRIAL", "spawn": "industrial", "color": "ff9d3c", "thumb": "industrial",
		"m": [["moves", 20], ["height", 3], ["combo", 6000]]},
	{"title": "LAS CASCADAS", "zone": "CASCADAS", "spawn": "cascades", "color": "3ad0ff", "thumb": "water",
		"m": [["moves", 20], ["chain", 5], ["combo", 7000]]},
	{"title": "LA COSTA", "zone": "MEDITERRANEAN COAST", "spawn": "beach", "color": "3ef08a", "thumb": "beach",
		"m": [["moves", 25], ["chain", 6], ["combo", 8000]]},
	{"title": "LA PUNTA", "zone": "ACANTILADO", "spawn": "punta", "color": "ff3c6e", "thumb": "mountain",
		"m": [["moves", 30], ["chain", 7], ["combo", 10000]]},
]

static var current: Origins

var game: Node
var ch := 0
var origin := Vector3.ZERO
var count := 0                 # movimientos en la zona (misión «moves»)
var best_h := 0.0
var hud: Control
var _layer: CanvasLayer
var _flash := 0.0
var _flash_txt := ""

# ------------------------------------------------------------------ progreso

static func key(c: int, m: int) -> String:
	return "origins_%d_%d" % [c, m]

static func done(c: int, m: int) -> bool:
	return SaveData.get_record(key(c, m), null) != null

static func stars(c: int) -> int:
	var n := 0
	for m in 3:
		if done(c, m):
			n += 1
	return n

static func unlocked(c: int) -> bool:
	return c == 0 or stars(c - 1) >= 2

static func total_stars() -> int:
	var n := 0
	for c in CHAPTERS.size():
		n += stars(c)
	return n

static func mission_text(t: String, v: int) -> String:
	match t:
		"moves": return "Haz %d movimientos en la zona" % v
		"chain": return "Encadena un combo de %d movimientos" % v
		"combo": return "Cierra un combo de %s puntos" % KitUI.fmt_int(v)
		"height": return "Sube %d m por encima de la salida" % v
	return t

static func reward(c: int) -> Array:            # [monedas, xp] por misión
	return [100 + 50 * c, 150 + 75 * c]

# ------------------------------------------------------------------ partida

static func start(g: Node, c: int) -> Origins:
	clear(g)
	var d: Dictionary = CHAPTERS[c]
	g.ui.mode_selected.emit("freerun")
	var o := Origins.new()
	o.name = "Origins"
	o.game = g
	o.ch = c
	g.add_child(o)
	current = o
	if g.level_info.spawns.has(String(d.spawn)):
		g.travel_to(String(d.spawn))
	o.origin = g.player.global_position
	o._connect()
	o._build_hud()
	g.ui.popup("ORIGINS · CAPÍTULO %d · %s" % [c + 1, d.title], Color(d.color))
	return o

static func clear(g: Node) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
		if current.get_parent():
			current.get_parent().remove_child(current)
	current = null

func _connect() -> void:
	game.player.move_performed.connect(_on_move)
	game.combo.combo_banked.connect(_on_banked)

func _exit_tree() -> void:
	if game and is_instance_valid(game.player) and game.player.move_performed.is_connected(_on_move):
		game.player.move_performed.disconnect(_on_move)
	if game and game.combo and game.combo.combo_banked.is_connected(_on_banked):
		game.combo.combo_banked.disconnect(_on_banked)
	if _layer:
		_layer.queue_free()

func in_zone() -> bool:
	var p: Vector3 = game.player.global_position
	return Vector2(p.x - origin.x, p.z - origin.z).length() <= ZONE_R

func _missions() -> Array:
	return CHAPTERS[ch].m

## Registra un avance (también lo usan las pruebas automáticas)
func progress(t: String, value: float) -> void:
	var ms := _missions()
	for i in ms.size():
		if String(ms[i][0]) != t or done(ch, i):
			continue
		if value >= float(ms[i][1]):
			_complete(i)

func _complete(i: int) -> void:
	SaveData.submit_record(key(ch, i), 1.0)
	var r := reward(ch)
	SaveData.add_coins(int(r[0]))
	SaveData.add_xp(int(r[1]))
	var txt := "MISIÓN CUMPLIDA  +%d monedas · +%d XP" % [r[0], r[1]]
	if stars(ch) == 3:
		SaveData.gems += 10 + 5 * ch
		txt = "¡CAPÍTULO %d COMPLETADO!  +%d gemas" % [ch + 1, 10 + 5 * ch]
	SaveData.save()
	_flash = 3.0
	_flash_txt = txt
	if game.ui.has_method("popup"):
		game.ui.popup(txt, KitUI.YEL)

func _on_move(_n: String, _q: float, _info: Dictionary) -> void:
	if not in_zone():
		return
	count += 1
	progress("moves", count)

func _on_banked(points: int, summary: Dictionary) -> void:
	if not in_zone():
		return
	progress("combo", points)
	progress("chain", int(summary.get("moves", 0)))

func _process(dt: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	if in_zone():
		var h: float = game.player.global_position.y - origin.y
		if h > best_h:
			best_h = h
			progress("height", h)
	_flash = maxf(_flash - dt, 0.0)
	if hud:
		hud.visible = not bool(game.in_menu)
		hud.queue_redraw()

# ------------------------------------------------------------------ HUD de misiones

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	game.add_child(_layer)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	_layer.add_child(hud)

func _draw_hud() -> void:
	var d: Dictionary = CHAPTERS[ch]
	var col := Color(d.color)
	# arriba a la izquierda, junto a la pausa (libre de la puntuación y de los controles)
	var r := Rect2(124, 12, 450, 104)
	hud.draw_rect(r, Color(0.03, 0.05, 0.12, 0.72))
	hud.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), col)
	KitUI.txt(hud, r.position + Vector2(16, 22), "ORIGINS · CAP. %d · %s" % [ch + 1, String(d.title)], 15, col)
	var ms := _missions()
	for i in ms.size():
		var y := r.position.y + 46 + i * 21
		var ok := done(ch, i)
		var c := KitUI.GREEN if ok else KitUI.GREY
		hud.draw_arc(Vector2(r.position.x + 22, y - 5), 6, 0, TAU, 16, c, 2.0, true)
		if ok:
			hud.draw_circle(Vector2(r.position.x + 22, y - 5), 3.5, c)
		var t := String(ms[i][0])
		var s := mission_text(t, int(ms[i][1]))
		if not ok and t == "moves":
			s += "  (%d/%d)" % [mini(count, int(ms[i][1])), int(ms[i][1])]
		KitUI.txt(hud, Vector2(r.position.x + 36, y), s, 14, KitUI.WHITE if not ok else Color(1, 1, 1, 0.6))
	if not in_zone():
		KitUI.txt(hud, r.position + Vector2(16, r.size.y + 20), "Fuera de la zona: vuelve a %s" % d.zone, 14, Color("ff6b6b"))
	if _flash > 0.0:
		var a := clampf(_flash, 0.0, 1.0)
		var fs := 30
		var tw := KitUI.tw(_flash_txt, fs)
		var c2 := Vector2(hud.size.x * 0.5, hud.size.y * 0.22)
		KitUI.brush(hud, Rect2(c2.x - tw * 0.5 - 40, c2.y - 34, tw + 80, 56), Color(0.01, 0.01, 0.05, 0.85 * a))
		KitUI.txt(hud, Vector2(c2.x - tw * 0.5, c2.y + 6), _flash_txt, fs, Color(KitUI.YEL, a))
