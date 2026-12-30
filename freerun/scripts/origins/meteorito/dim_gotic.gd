class_name DimGotic
extends Dimension
## EL GÒTIC, abierto: el barrio de verdad (el mapa de Barcelona del juego) como escenario de una misión. No es un pasillo:
## se entra y se va adonde se quiera. La misión pone encima sus objetivos, sus vecinos y lo que pasa.
## El mapa lo carga BcnDistrito por sectores alrededor de quien juega; aquí solo se le pide y se le pone la luz.

var distrito: BcnDistrito
var sitios: Array = []                 # los lugares con nombre del barrio: [{nombre, x, z}]
var _montado := false
var _cita := false

func levanta() -> void:
	titulo = "BARCELONA · EL GÒTIC"
	meta = "La tarde es vuestra"
	BcnDistrito.lugar = BcnDistrito.DIR
	BcnDistrito.noche = false
	var man: Dictionary = BcnDistrito._json(BcnDistrito.lugar + "distrito.json")
	var s: Array = man.salida
	llegada = Vector3(s[0], float(s[2]) + 0.2, s[1])
	llegada_pie = llegada
	salida = llegada + Vector3(0, 0, -4000.0)          # aquí no se sale por un portal
	sitios = man.get("sitios", [])
	caida = -60.0
	suelo = llegada.y - 0.2
	controles = [[llegada, Vector3(s[3], 0, s[4]).normalized()]]
	distrito = BcnDistrito.new()
	add_child(distrito)
	env = BcnRun.ambiente()
	sol(-BcnRun.SOL_TARDE, Color(1.0, 0.83, 0.60), 2.15)

func vive(_dt: float, _p: Vector3, run: SaltoRun) -> void:
	if not _montado:
		_montado = true
		distrito.monta(run.player)
		run.game.get_viewport().use_occlusion_culling = true
	if not _cita:
		# el mapa sale de datos abiertos: hay que decirlo, como hace el modo libre
		_cita = true
		var c := CanvasLayer.new()
		c.layer = 60
		var l := Label.new()
		l.text = "© OpenStreetMap contributors · %s · Poly Haven" % ("ICGC" if distrito.man.has("mar") else "IGN")
		l.add_theme_font_size_override("font_size", 8)
		l.modulate.a = 0.35
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -13
		l.offset_right = -6
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(l)
		add_child(c)
		var t := l.create_tween()
		t.tween_interval(6.0)
		t.tween_property(l, "modulate:a", 0.0, 1.0)
		t.tween_callback(c.queue_free)
