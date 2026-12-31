extends Node
## Saca a WAV los sonidos que el juego calcula al arrancar (no hay archivos: se sintetizan en código),
## para que el tráiler use los sonidos reales del juego.
## Uso: cd freerun && godot --headless --fixed-fps 60 res://tests/pelicula_bcn/sonido/saca_sfx_juego.tscn

const DEST := "res://tests/pelicula_bcn/sonido/audio/juego/"

func _ready() -> void:
	var dir := ProjectSettings.globalize_path(DEST)
	DirAccess.make_dir_recursive_absolute(dir)
	var n := 0
	# 1) Feedback: pasos, salto, caída, mano, voltereta, giro... (scripts/fx/feedback.gd), con su misma semilla
	var fb := Feedback.new()
	fb._rng.seed = 11
	fb._build_sounds()
	for k: String in ["step", "jump", "land", "slap", "roll", "whoosh", "bail", "splash"]:
		n += _guarda(fb.sounds[k], dir + "fb_" + k + ".wav")
	fb.free()
	# 2) Ambientes de zona (scripts/level/zone_atmosphere.gd): bucles de 4 s
	for z: String in ["skyline", "origins", "neon"]:
		n += _guarda(ZoneAtmosphere.make_loop(z), dir + "zona_" + z + ".wav")
	# 3) Barcelona: golpes de materiales y claxon (scripts/barcelona/bcn_interactivo.gd)
	for s: String in ["claxon", "campana", "metal", "madera", "goma", "hojas", "piedra"]:
		n += _guarda(BcnInteractivo.sonido(s), dir + "bcn_" + s + ".wav")
	print("SFX_JUEGO guardados=", n, " en ", dir)
	get_tree().quit()

func _guarda(w: AudioStreamWAV, ruta: String) -> int:
	var e := w.save_to_wav(ruta)
	print("  ", ruta.get_file(), " hz=", w.mix_rate, " seg=", snappedf(w.get_length(), 0.001), " err=", e)
	return 1 if e == OK else 0
