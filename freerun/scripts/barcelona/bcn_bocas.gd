class_name BcnBocas
extends Node3D
## BOCAS DE METRO: unen todos los barrios. Al entrar en una sale el plano (BcnPlano); se elige barrio y se aparece en la boca de allí.
## Son pabellones añadidos para jugar, no las bocas reales. Los sitios (bocas.json: x, y, z, giro) los busca
## tools/barcelona/busca_tapiados.gd con --bocas. Origen: centro de la entrada, a ras de suelo; +Z mira a la calle.

const FICHERO := "res://assets/barcelona/bocas.json"
const MEDIDA := Vector3(3.6, 3.1, 3.4)
const NOMBRES := {"centro": "El centro", "sagrada_f": "Sagrada Família", "eix": "Passeig de Gràcia", "arc": "Arc de Triomf", "mj": "Montjuïc", "fabra": "Fabra i Puig", "forum": "El Fòrum", "ripollet": "Ripollet", "cerdanyola": "Cerdanyola", "montcada": "Montcada"}
## Segundo mapa: Torrevieja y su costa. Allí no hay metro: se viaja en autobús
const TORREVIEJA := {"cura": "Playa del Cura", "torre": "El puerto", "locos": "Los Locos", "europa": "Plaza de Europa", "acq": "Parque de la Estación", "nac": "Parque de las Naciones", "salinas": "Las Salinas", "siesta": "La Siesta", "mata": "La Mata", "zorra": "Cala de la Zorra", "azul": "Mar Azul", "mosca": "Cala La Mosca", "capitan": "Cala Capitán", "zenia": "La Zenia", "campo": "Campoamor", "mil": "Mil Palmeras", "altos": "Los Altos y el Hospital", "balcones": "Los Balcones", "torretas": "Las Torretas", "laguna": "Laguna Rosa"}

var run: BcnRun
var donde := ""
var bocas: Array[Node3D] = []
var plano: BcnPlano
var _lista := true                             # false: hay que salir de la boca antes de que vuelva a abrir el plano

static func ciudad(b: String) -> String:
	return "TORREVIEJA" if TORREVIEJA.has(b) else "BARCELONA"

## De dónde se bajan sus paquetes en la web, respecto a la página del juego. Torrevieja tiene página propia: las dos ciudades juntas no caben en una (1 GB)
static func sitio(b: String) -> String:
	return "../freerun-torrevieja/" if TORREVIEJA.has(b) else ""

static func nombre(b: String) -> String:
	return String(TORREVIEJA.get(b, NOMBRES.get(b, b)))

## Los sitios a los que se puede ir desde aquí: los de la misma ciudad
static func destinos(b: String) -> Array:
	return TORREVIEJA.keys().filter(func(z: String): return not sitios(z).is_empty()) if TORREVIEJA.has(b) else Array(BcnTapiados.BARRIOS)

static func sitios(barrio: String) -> Array:
	if not FileAccess.file_exists(FICHERO):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHERO))
	return d.get(barrio if barrio != "" else "centro", []) if d is Dictionary else []

static func foto(barrio: String) -> Texture2D:
	var f := "res://assets/ui/thumbs/bcn_%s.jpg" % (barrio if barrio != "" else "centro")
	return load(f) if ResourceLoader.exists(f) else null

func monta(r: BcnRun, barrio: String) -> void:
	run = r
	donde = barrio
	for e: Array in sitios(barrio):
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(e[0], e[1], e[2])
		n.rotation.y = e[3]
		_pabellon(n)
		bocas.append(n)

## Recién llegado al barrio: dónde queda la boca más cercana
func anuncia() -> void:
	if bocas.is_empty():
		return
	var d := bocas[0].global_position - (run.salida[0] as Vector3)
	var f: Vector3 = run.salida[1]
	var de := d.dot(f)
	var la := d.dot(Vector3(-f.z, 0, f.x))
	var lado := "detrás de ti" if de < 0.0 and absf(la) < -de else "a tu derecha" if la > 0.0 else "a tu izquierda"
	run.game.ui.popup("%s a %d m, %s · lleva a los otros barrios" % ["Autobús" if TORREVIEJA.has(donde) else "Metro", int(d.length()), lado], KitUI.YEL)

func _pabellon(n: Node3D) -> void:
	var a := MEDIDA.x * 0.5
	var h := MEDIDA.y
	var f := MEDIDA.z
	var pie := 0.5
	var t := 0.16
	BcnTapiados.obra(n, [
		[[[Vector3(-a + t * 0.5, (1.0 - pie) * 0.5, -f * 0.5), Vector3(t, 1.0 + pie, f)], [Vector3(a - t * 0.5, (1.0 - pie) * 0.5, -f * 0.5), Vector3(t, 1.0 + pie, f)], [Vector3(0, (h - pie) * 0.5, -f + t * 0.5), Vector3(MEDIDA.x, h + pie, t)]], "piedra"],
		[[[Vector3(-a + 0.08, h * 0.5, -0.08), Vector3(0.12, h, 0.12)], [Vector3(a - 0.08, h * 0.5, -0.08), Vector3(0.12, h, 0.12)], [Vector3(-a + 0.08, h * 0.5 + 0.5, -f * 0.5), Vector3(0.09, h - 1.0, 0.09)], [Vector3(a - 0.08, h * 0.5 + 0.5, -f * 0.5), Vector3(0.09, h - 1.0, 0.09)],
			[Vector3(0, h + 0.06, -f * 0.5 + 0.15), Vector3(MEDIDA.x + 0.5, 0.12, f + 0.5)], [Vector3(0, h - 0.24, 0.0), Vector3(MEDIDA.x, 0.42, 0.10)]], "hierro"]], 160.0)
	# el fondo: escalera a oscuras pintada en la pared y el plano iluminado a un lado
	var neg := StandardMaterial3D.new()
	neg.albedo_color = Color(0.015, 0.016, 0.02)
	neg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	BcnBotines._caja(n, Vector3(0, 1.25, -f + t + 0.02), Vector3(2.3, 2.5, 0.03), neg).visibility_range_end = 160.0
	for i in 6:
		var g := StandardMaterial3D.new()
		var k := 0.30 - 0.045 * i
		g.albedo_color = Color(k, k, k * 1.05)
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		BcnBotines._caja(n, Vector3(0, 0.10 + i * 0.17, -f + t + 0.045), Vector3(2.2 - i * 0.16, 0.05, 0.012), g)
	_rotulo(n, "AUTOBÚS" if TORREVIEJA.has(donde) else "METRO", Vector3(0, h - 0.24, 0.065), 0.0045, 72, Color(0.98, 0.80, 0.30), 160.0)
	_rotulo(n, "TODA " + ciudad(donde), Vector3(0, 1.95, -f + t + 0.06), 0.0035, 56, Color(0.96, 0.94, 0.88), 30.0)

func _rotulo(n: Node3D, t: String, pos: Vector3, px: float, tam: int, c: Color, vista: float) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = TituloCine.ancha(false, 760, 112, 4)
	l.font_size = tam
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 0
	l.double_sided = false
	l.visibility_range_end = vista
	n.add_child(l)
	l.position = pos

func dentro(q: Vector3) -> int:
	for i in bocas.size():
		var l := bocas[i].to_local(q)
		if absf(l.x) < MEDIDA.x * 0.5 and l.z < -0.5 and l.z > -MEDIDA.z and l.y > -0.6 and l.y < 1.6:
			return i
	return -1

func _physics_process(_dt: float) -> void:
	if plano or bocas.is_empty() or not is_instance_valid(run) or OriginsRun.active != run or is_instance_valid(BcnCarga.viva):
		return
	var i := dentro(run.player.global_position)
	if i < 0:
		_lista = true
	elif _lista:
		_lista = false
		abre(i)

func abre(i: int) -> void:
	plano = BcnPlano.pon(run.game, donde)
	plano.elegido.connect(func(b: String): BcnRun.viajar_a.call_deferred(run.game, b))
	plano.cerrado.connect(func():
		plano = null
		fuera(i))

## Delante de la boca, mirando a la calle
func fuera(i := 0) -> void:
	if i >= bocas.size():
		return
	var n := bocas[i]
	var q := n.global_transform * Vector3(0, 0.15, 1.6)
	run.cp = [q, n.global_basis.z]            # si aún se están bajando los bloques, la carga lo vuelve a poner aquí y no en la salida del barrio
	run.distrito.reparte(q, true)
	run.game.place_player_at(q, n.global_basis.z)
