class_name DimGotic
extends Dimension
## EL GÒTIC, abierto: el barrio de verdad (el mapa de Barcelona del juego) como escenario de una misión. No es un pasillo:
## se entra y se va adonde se quiera. La misión pone encima sus objetivos, sus vecinos y lo que pasa.
## El mapa lo carga BcnDistrito por sectores alrededor de quien juega; aquí solo se le pide y se le pone la luz.

var distrito: BcnDistrito
var sitios: Array = []                 # los lugares con nombre del barrio: [{nombre, x, z}]
var _montado := false
## Lo que hay que hacer, todo a la vez y en el orden que se quiera: {id, nombre, pista, p (sitio), radio, hecho}
var objetivos: Array = []
var hechos := 0
var acto := 1                          # 1 la tarde libre (las apuestas) · 2 la antena (por construir)

## Las tres apuestas de la tarde: tres sitios del barrio, cada uno por donde se quiera llegar
const APUESTAS := [
	["catedral", "LA CATEDRAL", "El último que toque la escalinata paga la cena", "Catedral", 9.0],
	["rey", "LA PLAÇA DEL REI", "Hasta el Palau Reial, por arriba o por abajo", "Palau Reial Major", 9.0],
	["neri", "SANT FELIP NERI", "La plaza escondida. A ver quién la encuentra antes", "Sant Felip Neri", 9.0]]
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
	for q: Array in APUESTAS:
		for st: Dictionary in sitios:
			if String(st.nombre).contains(String(q[3])):
				objetivos.append({"id": q[0], "nombre": q[1], "pista": q[2], "p": Vector3(float(st.x), float(st.y), float(st.z)), "radio": float(q[4]), "hecho": false})
				break
	distrito = BcnDistrito.new()
	add_child(distrito)
	env = BcnRun.ambiente()
	sol(-BcnRun.SOL_TARDE, Color(1.0, 0.83, 0.60), 2.15)

## El objetivo pendiente más cercano: adonde apunta la marca
func cercano(p: Vector3) -> Dictionary:
	var mejor := {}
	var d := INF
	for o: Dictionary in objetivos:
		var dd := Vector2(p.x - (o.p as Vector3).x, p.z - (o.p as Vector3).z).length()
		if not o.hecho and dd < d:
			d = dd
			mejor = o
	return mejor

func marca() -> Variant:
	var pl := OriginsRun.active.player if OriginsRun.active != null else null
	if pl == null:
		return null
	var o := cercano(pl.global_position)
	return (o.p as Vector3) + Vector3.UP * 2.0 if not o.is_empty() else null

func _apuestas(p: Vector3, run: SaltoRun) -> void:
	for o: Dictionary in objetivos:
		if o.hecho:
			continue
		if Vector2(p.x - (o.p as Vector3).x, p.z - (o.p as Vector3).z).length() < float(o.radio):
			o.hecho = true
			hechos += 1
			controles.append([p, Vector3.FORWARD])               # cada apuesta ganada es un punto de control
			run.hud.flash("%s · %d DE %d" % [o.nombre, hechos, objetivos.size()])
			run.son("precursor", ["chime", 1.0, 0.8])
			run.registro(1, 0)
	var pend := cercano(p)
	if pend.is_empty():
		if acto == 1:
			acto = 2
			run.hud.objective("LA TARDE ES VUESTRA", "Tres de tres. Sebas señala la antena más alta del barrio")
	else:
		run.hud.objective("APUESTAS · %d DE %d" % [hechos, objetivos.size()], "%s: %s" % [pend.nombre, pend.pista])

func vive(_dt: float, _p: Vector3, run: SaltoRun) -> void:
	if _montado and not run.pelicula.activa:
		_apuestas(_p, run)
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
