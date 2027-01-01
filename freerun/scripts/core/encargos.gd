class_name Encargos
extends Node
## ENCARGOS: las misiones secundarias llegan por MENSAJES. Un aliado escribe que ha dado con algo en un sitio del
## mundo libre; al aceptar en el chat se marca en el mapa y aparece el tesoro allí; al llegar, paga y contesta.
## El estado se guarda en SaveData.movil["enc"]: id → "si" (aceptado), "no" (para luego), "ok" (hecho).

static var actual: Encargos

const CERCA := 4.5                  # m en horizontal para cogerlo
const ALTO := 3.0                   # y a esa altura (los que están en alto hay que subirlos)
const SALTO_TP := 8.0               # m en un fotograma: eso no es correr, es un viaje rápido
const ALEJA := 60.0                 # tras un viaje rápido cerca del cofre hay que alejarse esto y volver por tu pie
const ORO := Color(1.0, 0.80, 0.30)

## lugar: "spawn:<clave>" o "salto:<nombre>" de game.level_info (si el mundo no lo tiene, el encargo espera).
const LISTA := [
	{"id": "cascadas", "de": "sebas", "titulo": "ALGO BRILLA EN LAS CASCADAS", "lugar": "spawn:cascades", "sitio": "las Cascadas", "monedas": 80, "xp": 100,
		"oferta": ["Oye, he estado mirando el mapa y hay algo raro.", "En las Cascadas brilla una cosa junto al agua. Para mí que es un cofre.", "¿Te acercas a mirar?"],
		"si": "Voy para allá", "no": "Ahora no puedo",
		"dentro": ["Te lo marco en el mapa. Sigue la flecha dorada."],
		"espera": ["Vale. Cuando quieras ir, me dices."], "retoma": "Venga, voy ahora",
		"fin": ["¡Lo sabía! Era un cofre.", "Dentro había 80 monedas. Tuyas."]},
	{"id": "academia", "de": "sebas", "titulo": "EL COFRE OLVIDADO", "lugar": "spawn:academy", "sitio": "la Academia", "monedas": 120, "xp": 140,
		"oferta": ["Tengo otra.", "Alguien se dejó un cofre en la Academia y lleva ahí años. Nadie lo ha abierto.", "¿Vas tú?"],
		"si": "Voy yo", "no": "Otro día",
		"dentro": ["Marcado en el mapa. Aprovecha y entrena un rato allí."],
		"espera": ["Hecho. Avísame cuando te apetezca."], "retoma": "Voy a la Academia",
		"fin": ["Sabía que había algo.", "120 monedas. Te las has ganado."]},
	{"id": "faro", "de": "sebas", "titulo": "EL COFRE DEL FARO", "lugar": "salto:Faro 18 m", "sitio": "lo alto del Faro", "monedas": 220, "xp": 250,
		"oferta": ["La última que tengo. Esta es buena.", "He investigado y resulta que arriba del Faro alguien dejó un cofre.", "Hay que subir hasta la plataforma. ¿Te atreves?"],
		"si": "Me atrevo", "no": "Luego",
		"dentro": ["Marcado. Está en la plataforma de arriba, no en la base."],
		"espera": ["Sin prisa. El cofre no se mueve de ahí."], "retoma": "Vale, voy al Faro",
		"fin": ["¡Vaya subida! Cofre encontrado.", "220 monedas para ti.", "No me queda nada más en el mapa. Si veo algo, te escribo."]},
	{"id": "grua", "de": "maximo", "titulo": "EL COFRE DE LA GRÚA", "lugar": "salto:Grúa 12 m", "sitio": "la Grúa del puerto", "monedas": 180, "xp": 220,
		"oferta": ["Te necesito en un sitio.", "He visto un cofre arriba de la Grúa del puerto, a doce metros. Yo no llego.", "¿Subes tú a por él?"],
		"si": "Subo yo", "no": "Ahora no",
		"dentro": ["Te lo marco. Cuidado al bajar: si saltas, que sea al agua."],
		"espera": ["Vale. Sigue ahí arriba, no se va a ir."], "retoma": "Voy a por el cofre",
		"fin": ["¡Lo tienes! Sabía que llegabas.", "Dentro había 180 monedas. Tuyas."]},
	{"id": "punta", "de": "maximo", "titulo": "EL TESORO DE LA PUNTA", "lugar": "spawn:punta", "sitio": "La Punta", "monedas": 260, "xp": 300,
		"oferta": ["He encontrado otra cosa.", "En lo más alto de La Punta hay un cofre. Treinta metros de acantilado.", "Es para alguien que suba bien. O sea, tú."],
		"si": "Voy a La Punta", "no": "Más tarde",
		"dentro": ["Marcado. Sube por los salientes, sin prisa."],
		"espera": ["Como veas. Avísame."], "retoma": "Ahora sí, voy",
		"fin": ["Desde ahí arriba se ve toda la isla, ¿eh?", "260 monedas por la subida."]},
	{"id": "cima", "de": "maximo", "titulo": "LA CIMA DE SKYLINE", "lugar": "spawn:sky_core", "sitio": "la cima de la torre de Skyline", "monedas": 320, "xp": 380,
		"oferta": ["La difícil.", "Arriba del todo de la torre de Skyline, a 48 metros, hay un cofre.", "Nadie ha subido a por él. ¿Lo intentas?"],
		"si": "Lo intento", "no": "Todavía no",
		"dentro": ["Marcado en el mapa. Si llegas, es todo tuyo."],
		"espera": ["Normal. Entrena y me dices."], "retoma": "Voy a por la cima",
		"fin": ["No me lo creo. Has llegado.", "320 monedas. Eres el primero.", "Era lo último que tenía. Si encuentro más, te aviso."]},
]

var game: Node
var _obj := {}                      # id → Node3D del tesoro en el mundo
var _pos := {}                      # id → Vector3 de su sitio
var _veto := {}                     # id → true: has llegado en viaje rápido; no vale hasta alejarte y volver
var _antes = null                   # posición del jugador en el fotograma anterior
var _act: Array = []                # encargos aceptados (se repasa cada poco, no cada fotograma)
var _repaso := 0.0
var _era_jugable := false
var _aviso_veto := 0.0
var _t := 0.0

func setup(g: Node) -> void:
	game = g
	actual = self

func _exit_tree() -> void:
	if actual == self: actual = null

static func de(contacto: String) -> Array:
	var l := []
	for e: Dictionary in LISTA:
		if String(e.de) == contacto: l.append(e)
	return l

static func ficha(id: String) -> Dictionary:
	for e: Dictionary in LISTA:
		if String(e.id) == id: return e
	return {}

static func _tabla() -> Dictionary:
	var t = SaveData.movil.get("enc", {})
	return t if t is Dictionary else {}

static func estado(id: String) -> String:
	return String(_tabla().get(id, ""))

static func pon_estado(id: String, e: String) -> void:
	var t := _tabla()
	t[id] = e
	SaveData.movil["enc"] = t
	SaveData.cambia_movil()

## Los encargos aceptados y sin terminar
static func activos() -> Array:
	var l := []
	for e: Dictionary in LISTA:
		if estado(String(e.id)) == "si": l.append(String(e.id))
	return l

## Dónde está en el mundo actual (null si este mundo no tiene ese sitio)
func lugar(id: String) -> Variant:
	var f := ficha(id)
	if f.is_empty() or game == null: return null
	var li: Dictionary = game.level_info
	var q := String(f.lugar).split(":")
	if q.size() < 2: return null
	if q[0] == "spawn":
		var sp: Dictionary = li.get("spawns", {})
		if sp.has(q[1]) and sp[q[1]] is Array and sp[q[1]][0] is Vector3: return sp[q[1]][0]
	elif q[0] == "salto":
		var lp: Dictionary = li.get("launch_points", {})
		if lp.has(q[1]) and lp[q[1]] is Dictionary and lp[q[1]].get("pos") is Vector3: return lp[q[1]].pos
	return null

## ¿Se pueden jugar ahora? Solo en el mundo libre: ni en Origins, ni en competitivo, ni en un desafío, ni en el menú.
func jugable() -> bool:
	if game == null or game.in_menu or game.player == null or game.mode == null: return false
	if OriginsRun.active != null or game.mode.is_comp(): return false
	if ChallengePark.current != null and is_instance_valid(ChallengePark.current): return false
	return true

## Aceptado en el chat (o «marcar en el mapa»): flecha dorada hacia allí. Devuelve si este mundo tiene el sitio.
func marca(id: String) -> bool:
	if not jugable(): return false
	var p = lugar(id)
	if not (p is Vector3) or game.waypoint == null: return false
	game.waypoint.set_target(p)
	game.waypoint.fijo = true            # no se quita al pasar por debajo: se quita al coger el tesoro
	return true

func _process(dt: float) -> void:
	_t += dt
	_repaso -= dt
	_aviso_veto -= dt
	var vale := jugable()
	if vale != _era_jugable or _repaso <= 0.0:
		_repaso = 0.25
		_act = activos() if vale else []
		if not vale and game and game.waypoint and game.waypoint.fijo:
			game.waypoint.clear()            # la flecha del encargo no tiene sentido fuera del mundo libre
		if vale and not _era_jugable and not _act.is_empty() and game.waypoint and game.waypoint.target == null:
			if marca(String(_act[0])) and game.ui:      # al volver al mundo libre, la misión pendiente se vuelve a marcar
				game.ui.popup("MISIÓN  ·  " + String(ficha(String(_act[0])).titulo), ORO, 3.0)
		_era_jugable = vale
		for id: String in _obj.keys():      # los que ya no tocan se recogen
			if not _act.has(id):
				if is_instance_valid(_obj[id]): _obj[id].queue_free()
				_obj.erase(id)
				_pos.erase(id)
				_veto.erase(id)
		for id: String in _act:
			if _obj.has(id) and is_instance_valid(_obj[id]): continue
			var p = lugar(id)
			if not (p is Vector3): continue
			_obj[id] = _tesoro(p)
			_pos[id] = p
	if not vale:
		_antes = null
		return
	var j: Vector3 = game.player.global_position
	var viaje: bool = _antes == null or (j - (_antes as Vector3)).length() > SALTO_TP
	_antes = j
	for id: String in _obj.keys():
		if not is_instance_valid(_obj[id]): continue
		var p: Vector3 = _pos[id]
		var n: Node3D = _obj[id]
		if j.distance_squared_to(p) > 36.0:      # de lejos se va encarando al atleta; de cerca ya no se mueve
			n.rotation.y = atan2(j.x - p.x, j.z - p.z)
		var d := j.distance_to(p)
		if viaje and d < ALEJA: _veto[id] = true      # has aparecido al lado: así no vale
		elif d >= ALEJA: _veto.erase(id)
		if Vector2(j.x - p.x, j.z - p.z).length() < CERCA and absf(j.y - p.y) < ALTO and Encargos.estado(id) == "si":
			if _veto.has(id):
				if _aviso_veto <= 0.0 and game.ui:
					_aviso_veto = 6.0
					game.ui.popup("Has llegado en viaje rápido: aléjate y vuelve por tu propio pie", ORO, 3.2)
			else:
				_completa(id)

func _completa(id: String) -> void:
	var f := ficha(id)
	pon_estado(id, "ok")
	SaveData.add_coins(int(f.monedas))
	if game.rpg:
		game.rpg.add_xp(int(f.xp), "encargo")
	else:
		SaveData.add_xp(int(f.xp))
	var p = lugar(id)
	if game.waypoint and game.waypoint.target is Vector3 and p is Vector3 and (game.waypoint.target as Vector3).distance_to(p) < 1.0:
		game.waypoint.clear()
	if _obj.has(id):
		if is_instance_valid(_obj[id]):
			var c: Cofre = _obj[id]
			c.get_node("Haz").queue_free()
			c.abre()
			var t := c.create_tween()             # se queda abierto un rato y se hunde
			t.tween_interval(6.0)
			t.tween_property(c, "scale", Vector3.ONE * 0.01, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
			t.tween_callback(c.queue_free)
		_obj.erase(id)
	_pos.erase(id)
	_act.erase(id)
	if game.ui:
		game.ui.popup("TESORO ENCONTRADO  ·  +%d monedas  ·  +%d XP" % [int(f.monedas), int(f.xp)], ORO, 3.2)
		var nom := String(TelefonoApps.CHATS[String(f.de)].nombre) if TelefonoApps.CHATS.has(String(f.de)) else ""
		if nom != "":
			game.ui.popup(nom + " te ha escrito  ·  mira MENSAJES en el móvil", ORO, 3.6)

## El tesoro: un cofre apoyado en el suelo, con un haz de luz para verlo de lejos
func _tesoro(p: Vector3) -> Node3D:
	var n := Cofre.crea(3)
	n.name = "Tesoro"
	var haz := MeshInstance3D.new()
	haz.name = "Haz"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.34
	cm.bottom_radius = 0.52
	cm.height = 9.0
	cm.radial_segments = 20
	cm.rings = 0
	cm.cap_top = false
	cm.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/haz_tesoro.gdshader")
	cm.material = m
	haz.mesh = cm
	haz.position.y = 4.5
	haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(haz)
	game.add_child(n)
	# al suelo de debajo (los puntos del mapa están a la altura del atleta) y mirando a quien llega
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 3.0, 1)
	var c := game.get_viewport().world_3d.direct_space_state.intersect_ray(q)
	n.global_position = (c.position as Vector3) if not c.is_empty() else p
	return n
