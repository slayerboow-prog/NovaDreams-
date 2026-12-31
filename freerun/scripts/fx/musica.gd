class_name Musica
extends Node
## Música del juego: una pista para el menú y otra para la acción (Origins, Desafíos y Competitivo),
## con fundido entre ellas. Los archivos van en assets/music (menu / accion, .ogg o .mp3).
## Si solo hay una, es la canción de todo el juego: sigue sonando al entrar y salir de un modo, sin reiniciarse.
## Desde el móvil del personaje el jugador puede elegir una canción (Settings.radio): suena en toda la partida, también en el mundo libre.

const DIR := "res://assets/music/"
const CREDITO := ""          # título y autor de la canción, para Ajustes → Audio
const FUNDIDO := 1.6          # segundos de cruce

## Las canciones del móvil: [archivo sin extensión, título, autor]. Para añadir una: el .ogg/.mp3 en assets/music,
## su copia .mp3 en web/musica y una línea aquí.
const CANCIONES := [
	["menu", "TEMA DEL MENÚ", ""],
	["accion", "TEMA DE ACCIÓN", ""],
]

## EN LA WEB la música la pone el navegador (musica/menu.mp3 y musica/accion.mp3, junto a la página): se va leyendo a
## trozos. Con el reproductor del motor, cada canción se descomprimía entera (77 MB en el juego y otros tantos en el
## navegador) y Safari en iPhone acababa cerrando la pestaña. Safari solo deja sonar tras tocar la pantalla: por eso
## cada toque vuelve a intentar lo que tenga que estar sonando. Con la página oculta, se calla.
const WEB := """
(function () {
	var C = window.AudioContext || window.webkitAudioContext, x = null, p = {};
	function crea(n) {
		var a = new Audio('musica/' + n + '.mp3');
		a.loop = true; a.preload = 'none'; a.setAttribute('playsinline', '');
		p[n] = {a: a, g: null, v: 0, listo: false};
	}
	window.__frcrea = crea;
	function toque() {
		if (!x && C) {
			x = new C();
			for (var n in p) {
				var g = x.createGain(); g.gain.value = p[n].v;
				x.createMediaElementSource(p[n].a).connect(g); g.connect(x.destination); p[n].g = g;
			}
		}
		if (x && x.state !== 'running') x.resume();
		for (var m in p) mira(p[m], true);
	}
	function mira(q, gesto) {
		var debe = q.v > 0.0005 && !document.hidden && x;
		if (debe && q.a.paused) { var r = q.a.play(); if (r) r.then(function () { q.listo = true; }, function () {}); }
		else if (!debe && !q.a.paused) q.a.pause();
		else if (gesto && !q.listo && !debe) {      // el permiso es de cada canción: se pide para las dos en el mismo toque
			q.listo = true;
			var s = q.a.play(); if (s) s.then(function () { if (q.v <= 0.0005) q.a.pause(); }, function () { q.listo = false; });
		}
	}
	['pointerup', 'touchend', 'keydown', 'click'].forEach(function (e) { window.addEventListener(e, toque, {capture: true, passive: true}); });
	document.addEventListener('visibilitychange', function () { for (var n in p) mira(p[n], false); });
	window.__frmus = {p: p, pon: function (n, v) {
		var q = p[n]; if (!q) return;
		q.v = v; if (q.g) q.g.gain.value = v;
		mira(q, false);
	}};
})();
"""
var _web = null
var _puesto := {}              # último volumen mandado al navegador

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
	if OS.has_feature("web"):
		JavaScriptBridge.eval(WEB, true)
		_web = JavaScriptBridge.get_interface("__frmus")
		for id: String in _todas():
			JavaScriptBridge.eval("window.__frcrea('%s')" % id, true)
			pistas[id] = null
			vol[id] = 0.0
		_radio_valida()
		return
	for id: String in _todas():
		var r := ruta(id)
		if r != "":
			poner(id, load(r))
	_radio_valida()

## Las pistas del juego (siempre) y las del catálogo del móvil
func _todas() -> Array:
	var l := ["menu", "accion"]
	for c in CANCIONES:
		if not l.has(String(c[0])): l.append(String(c[0]))
	return l

## Una canción guardada que ya no está en la lista vuelve a «música del juego»
func _radio_valida() -> void:
	if Settings.radio != "" and Settings.radio != "-" and not pistas.has(Settings.radio):
		Settings.radio = ""

## La pista que se oye de verdad ahora ("" si hay silencio)
func sonando() -> String:
	if Settings.music_volume <= 0.01: return ""
	var m := ""
	var mv := 0.05
	for n: String in vol:
		if float(vol[n]) > mv:
			mv = float(vol[n])
			m = n
	return m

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
	if Settings.radio == "-":      # el jugador ha quitado la música de la partida (el menú principal conserva la suya)
		return ["", 0.0]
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
	var fuerza := (1.0 if en_juego else 0.55) * (0.4 if game.paused else 1.0)
	if Settings.radio != "" and pistas.has(Settings.radio):      # la canción que ha puesto en el móvil suena en toda la partida
		return [Settings.radio, 0.9 * fuerza]
	if not accion:
		return ["", 0.0]
	return ["accion", fuerza]

func _process(dt: float) -> void:
	if game == null or pistas.is_empty():
		return
	var q := toca()
	var suena := pista(q[0])
	for n in pistas:
		var meta: float = float(q[1]) if n == suena else 0.0
		vol[n] = move_toward(float(vol[n]), meta, dt / FUNDIDO)
		if _web != null:
			var v := snappedf(float(vol[n]) * Settings.music_volume, 0.002)
			if v != _puesto.get(n, 0.0):
				_puesto[n] = v
				_web.pon(n, v)
			continue
		var a: AudioStreamPlayer = pistas[n]
		if vol[n] > 0.0 and not a.playing:
			a.play()
		elif vol[n] <= 0.0 and a.playing:
			a.stop()
		a.volume_db = linear_to_db(maxf(float(vol[n]) * Settings.music_volume, 0.0001))
