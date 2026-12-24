class_name Musica
extends Node
## Música del juego: una pista para el menú y otra para la acción (Origins, Desafíos y Competitivo),
## con fundido entre ellas. Los archivos van en assets/music (menu / accion, .ogg o .mp3).
## Si solo hay una, es la canción de todo el juego: sigue sonando al entrar y salir de un modo, sin reiniciarse.

const DIR := "res://assets/music/"
const CREDITO := ""          # título y autor de la canción, para Ajustes → Audio
const FUNDIDO := 1.6          # segundos de cruce

var game
var pistas := {}               # "menu" / "accion" -> AudioStreamPlayer
var vol := {}                  # volumen actual 0..1 de cada una

static func ruta(n: String) -> String:
	for e in [".ogg", ".mp3"]:
		if ResourceLoader.exists(DIR + n + e):
			return DIR + n + e
	return ""

func setup(g) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["menu", "accion"]:
		var r := ruta(n)
		if r != "":
			poner(n, load(r))

## La pista que suena para ese momento: la suya o, si falta, la única que hay.
func pista(n: String) -> String:
	if n == "" or pistas.has(n) or pistas.is_empty():
		return n
	return pistas.keys()[0]

func poner(n: String, s: AudioStream) -> void:
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:
		s.set("loop", true)
	var a := AudioStreamPlayer.new()
	a.stream = s
	a.volume_db = -80.0
	add_child(a)
	pistas[n] = a
	vol[n] = 0.0

## Qué debe sonar ahora y con cuánta fuerza: [pista, 0..1].
func toca() -> Array:
	if game.in_menu:
		return ["menu", 0.8]
	var accion := false
	var en_juego := true
	if game.mode != null and game.mode.is_comp():
		accion = true
	elif OriginsRun.active != null:
		accion = true
		en_juego = OriginsRun.active.phase != "talk"
	elif ChallengePark.current != null and is_instance_valid(ChallengePark.current):
		accion = true
		en_juego = ChallengePark.current.running
	if not accion:
		return ["", 0.0]
	return ["accion", (1.0 if en_juego else 0.55) * (0.4 if game.paused else 1.0)]

func _process(dt: float) -> void:
	if game == null or pistas.is_empty():
		return
	var q := toca()
	var suena := pista(q[0])
	for n in pistas:
		var a: AudioStreamPlayer = pistas[n]
		var meta: float = float(q[1]) if n == suena else 0.0
		vol[n] = move_toward(float(vol[n]), meta, dt / FUNDIDO)
		if vol[n] > 0.0 and not a.playing:
			a.play()
		elif vol[n] <= 0.0 and a.playing:
			a.stop()
		a.volume_db = linear_to_db(maxf(float(vol[n]) * Settings.music_volume, 0.0001))
