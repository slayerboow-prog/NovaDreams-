class_name Tesoro
extends Node3D
## PRECURSORES FUERA DE LAS RUINAS: los escondidos por El Casco y los que se ganan en las misiones secundarias (las pruebas de Desafíos).
## Van a la misma bolsa que los de las Ruinas (Artefactos.hallados).

## id -> pie del sitio. Todos están en apoyos de la ciudad a los que llega el atleta: arriba, en rincones o dentro de las casas.
const CASCO := {
	"tejado_n": Vector3(17.5, 11.6, -40.9), "tejado_e": Vector3(32.0, 12.1, 4.9), "contrafuerte_o": Vector3(-9.5, 8.4, -41.4), "contrafuerte_e": Vector3(9.5, 9.1, -33.4),
	"tejado_so": Vector3(-46.5, 15.2, -7.1), "tejado_se": Vector3(17.5, 15.5, 47.7), "tejado_ne": Vector3(46.7, 14.9, -30.5), "tejado_no": Vector3(-46.5, 14.6, -40.5),
	"adarve_ne": Vector3(55.8, 7.2, -45.0), "adarve_so": Vector3(-55.8, 7.2, 42.0), "abside": Vector3(0.0, 5.2, -19.0), "viga": Vector3(-50.4, 3.3, 16.7),
	"arco": Vector3(39.2, 3.4, 6.4), "casa_o": Vector3(-31.5, 3.2, 4.6), "casa_e": Vector3(49.0, 3.2, 4.6), "balcon": Vector3(-13.6, 9.6, -17.1),
	"fuente": Vector3(0.0, 3.7, -1.3), "callejon": Vector3(0.0, 0.0, -53.5)}
const COGE := 1.3

var game: Node
var _n := {}

static func ids() -> Array:
	return CASCO.keys().map(func(k: String) -> String: return "casco_" + k)

static func de_casco() -> int:
	return Artefactos.fuera().filter(func(k: String) -> bool: return k.begins_with("casco_")).size()

func montar(g: Node) -> void:
	game = g
	for q: String in CASCO:
		if ("casco_" + q) in Artefactos.fuera():
			continue
		var m := MeshInstance3D.new()
		m.mesh = Precursores.malla()
		m.position = (CASCO[q] as Vector3) + Vector3.UP * Precursores.ALTO
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 45.0
		add_child(m)
		_n[q] = m

func _physics_process(_dt: float) -> void:
	if game == null or game.in_menu:
		return
	var p: Vector3 = game.player.global_position + Vector3.UP * 0.9
	for q: String in _n.keys():
		var m: MeshInstance3D = _n[q]
		if p.distance_squared_to(m.position) < COGE * COGE:
			_n.erase(q)
			Precursores.recoge(m)
			gana(game, ["casco_" + q])
			game.ui.popup("PRECURSOR  %d / %d DE EL CASCO" % [de_casco(), CASCO.size()], H.ORO)

const H := preload("res://scripts/ui/hud_estilo.gd")

## Guarda los que no se tenían y devuelve cuántos son
static func gana(g: Node, l: Array) -> int:
	var n := Artefactos.gana(l)
	if n > 0:
		SaveData.add_coins(Precursores.MONEDAS * n)
		SaveData.add_xp(Precursores.PX * n)
		var fb := g.get_node_or_null("Feedback") as Feedback
		if fb: fb.play("chime", 0.7, 1.2)
	return n

## Prueba de Desafíos superada: un Precursor la primera vez y otro al sacar las tres estrellas
static func prueba(g: Node, id: String, estrellas: int) -> int:
	var n := gana(g, ["prueba_" + id] + (["prueba_%s_3" % id] if estrellas >= 3 else []))
	if n > 0:
		g.ui.popup("RECOMPENSA: %d PRECURSOR%s" % [n, "" if n == 1 else "ES"], H.ORO)
	return n
