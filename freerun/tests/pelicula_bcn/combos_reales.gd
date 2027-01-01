class_name CombosReales
extends RefCounted
## Combinaciones de freerunning y tricking de verdad, hechas con las órdenes del juego. Cada paso es [entrada, truco]:
##   entrada: "corre" (esprint) · "trota" · "in" (en el mismo bote) · "st" (swing-through: cae a un pie y sale con la otra pierna)
##            "ro" (rondada y rebota) · "roff" (rondada + flic-flac) · "34" (tres cuartos: cae de espaldas, pivota en el paso y mete la rondada en la misma dirección)
##   truco: lista de gestos (B atrás, F adelante, L lado, G medio giro más) o el nombre de un gesto del juego ("cork", "chutada"…)
const S := PlayerController.State
const B := Vector2(0, -1)
const F := Vector2(0, 1)
const L := Vector2(1, 0)
const G := Vector2(1, 0)                 # medio tirabuzón más, ya en el aire
const DIRECTA_S := 0.42                  # momento de la caída a un pie en que la pierna libre ya baja
const LISTA := {
	"chutada": [["corre", "chutada"]],
	"cork_in_back": [["trota", "cork"], ["in", [B]]],
	"doble_front": [["corre", [F, F]]],
	"doble_side": [["corre", [L, L]]],
	"front180_back": [["trota", [F, G]], ["in", [B]]],
	"side_in_back": [["trota", [L]], ["in", [B]]],
	"rudi": [["trota", [F, G, G, G]]],
	"randy": [["trota", [F, G, G, G, G, G]]],
	"rudi_back": [["trota", [F, G, G, G]], ["in", [B]]],
	"rudi_doble_back": [["trota", [F, G, G, G]], ["in", [B, B]]],
	"piru_in_back": [["ro", [B, G, G]], ["in", [B]]],
	"piru_in_piru": [["ro", [B, G, G]], ["in", [B, G, G]]],
	"back180_in_front": [["ro", [B, G]], ["in", [F]]],
	"cork_in_piru": [["trota", "cork"], ["in", [B, G, G]]],
	"doble_cork_34_chutada": [["trota", "doble_cork"], ["st", "chutada"]],
	"chutada_st_back": [["trota", "chutada"], ["st", [B]]],
	"cork_st_back_st_cork": [["trota", "cork"], ["st", [B]], ["st", "cork"]],
	"cork_st_cork_st_back": [["trota", "cork"], ["st", "cork"], ["st", [B]]],
	"cork_st_cork_34_ro_2piru": [["trota", "cork"], ["st", "cork"], ["34", [B, G, G, G, G]]],
	"cork_st_cork": [["trota", "cork"], ["st", "cork"]],
	"cork_st_doble_cork": [["trota", "cork"], ["st", "doble_cork"]],
	"cork_st_triple_cork": [["trota", "cork"], ["st", "triple_cork"]],
	"ro_doble_back": [["ro", [B, B]]],
	"ro_doble_piru": [["ro", [B, G, G, G, G]]],
	"roff_doble_back": [["roff", [B, B]]],
	"cork_in_back_ro_doble_piru": [["trota", "cork"], ["in", [B]], ["ro", [B, G, G, G, G]]],
	"doble_piru_st_doble_piru": [["ro", [B, G, G, G, G]], ["st", [B, G, G, G, G]]],
	"side_ro_piru_34_triple": [["trota", [L]], ["ro", [B, G, G, G]], ["ro", [B, G, G, G, G, G, G]]],
	"webster_rudi_ro_2piru5": [["trota", [F, G, G, G]], ["ro", [B, G, G, G, G, G]]],
	"webster_ro_doble_back": [["trota", [F]], ["ro", [B, B]]],
	"piru_st_back_st_doble_piru": [["ro", [B, G, G]], ["st", [B]], ["st", [B, G, G, G, G]]],
	"doble_piru_st_cork_medio_ro_triple": [["ro", [B, G, G, G, G]], ["st", "cork_medio"], ["ro", [B, G, G, G, G, G, G]]],
	"doble_piru_st_piru_34_triple": [["ro", [B, G, G, G, G]], ["st", [B, G, G, G]], ["ro", [B, G, G, G, G, G, G]]],
}

## Los que empiezan en una pared, una barra o un kong: [receta de arranque, [gestos del primer truco], pasos que siguen]
const DESDE := {
	"pared_2piru_st_piru_34_triple": ["pared", [B, G, G, G, G], [["st", [B, G, G, G]], ["ro", [B, G, G, G, G, G, G]]]],
	"pared_piru_in_back": ["pared", [B, G, G], [["in", [B]]]],
	"barra_doble_back": ["barra", [B, B], []],
	"barra_piru_in_piru": ["barra", [B, G, G], [["in", [B, G, G]]]],
	"barra_2piru_st_2piru_34_side": ["barra", [B, G, G, G, G], [["st", [B, G, G, G, G, G]], ["ro", [B, G, G]]]],
	"kong_in_piru": ["kong", [], [["in", [B, G, G]]]],
}
static func base(id: String, run: BcnRun) -> Dictionary:
	var g: Array = DESDE[id][1]
	match String(DESDE[id][0]):
		"pared": return RecetasBcn._pared("centro", Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "truco", g, [])
		"barra": return RecetasBcn._coreo_barras("centro", run.distrito.man.cadenas, Vector3(54.59, 6.59, 131.38), g)
		_: return RecetasBcn.receta("kong_banco_catedral", run, null)

var _base: Callable = Callable()         # receta que lo arranca; los pasos siguen en cuanto cae
var _bf := 0
var _bvolo := 0
var _bmin := 0                           # fotograma a partir del que una recepción ya es la del truco
var pl: PlayerController
var dir := Vector3.FORWARD
var pasos: Array = []
var lado := 1                            # 1: el combo va por la derecha (rondada con la mano derecha primero) · -1: por la izquierda, todo en espejo
var k := 0                               # paso en curso
var hechos := 0
var fin := false
var _t := 0
var _fase := "entra"                     # entra · rueda (rondada) · pide · vuela · cola
var _aire := 0
var _cola := 0
var _serie := -1
var _pies := false
var cola_fotos := 30

func _init(p: PlayerController, d: Vector3, lista: Array) -> void:
	pl = p
	dir = d
	pasos = lista

func _esp(v: Vector2) -> Vector2:
	return Vector2(v.x * lado, v.y)

func _va(x: int) -> void:
	_fase = ["entra", "rueda", "vuela", "cola"][x]
	_t = 0

## Segundos de vuelo que pide cada truco, según sus medios tirabuzones: lo justo para acabar el giro y pisar, sin quedarse flotando.
## (Decisión de Sebastián: «sube mucho y hay mucha caída». Aquí se baja el impulso al despegar; en el juego lo lleva el control.)
const VUELO := {0: 0.58, 1: 0.60, 2: 0.65, 3: 0.70, 4: 0.76, 5: 0.79, 6: 0.82}
func _ajusta_vuelo(truco: Variant) -> void:
	var medios := 0
	if truco is Array:
		if (truco as Array).size() > 1 and truco[1] in [B, F]: return          # los dobles necesitan todo el vuelo
		if truco[0] == L: medios = 1
		for z in range(1, (truco as Array).size()): medios += 1
	elif truco == "cork_medio": medios = 3
	elif truco in ["cork", "chutada"]: medios = 2
	else: return
	pl.velocity.y = minf(pl.velocity.y, pl.t.gravity * float(VUELO[mini(medios, 6)]) * 0.5)

func _pide(i: InputIntent, truco: Variant) -> void:
	if truco is String:
		if pl.state == S.SKILL:
			pl.one_foot_side = lado                     # el juego alterna la pierna y el cork saldría al otro lado: en un combo, siempre el mismo
		match truco:
			"cork": i.pattern_request({"id": "cork", "twist": 1, "loops": 1}) if i.has_method("pattern_request") else pl._apply_pattern({"id": "cork", "twist": lado, "loops": 1})
			"doble_cork", "triple_cork", "cork_medio": pl._apply_pattern({"id": "cork", "twist": lado, "loops": 1})
			"chutada": pl._apply_pattern({"id": "chutada", "side": lado})
	else:
		i.jump_pressed = true
		i.flick = _esp((truco as Array)[0])
	_aire = 0
	_pies = false
	_va(2)

func mando(i: InputIntent) -> void:
	i.move = Vector2.ZERO; i.sprint = false; i.jump_pressed = false; i.jump_held = false; i.tuck = false; i.action_held = false
	i.rot = Vector2.ZERO; i.twist = 0.0; i.flick = Vector2.ZERO
	pl.camera_yaw = atan2(-dir.x, -dir.z)
	_t += 1
	if _base.is_valid():
		_base.call(i, _bf, pl)
		_bf += 1
		_bvolo = _bvolo + 1 if pl.state == S.AIR and pl.tricks.active else (_bvolo if pl.state != S.AIR else 0)
		if _bvolo == 12 and pl.state == S.AIR and pasos.size() > 0 and String(pasos[0][0]) == "st" and not pl.one_foot_q:
			i.one_foot = true
		if (_bvolo > 12 or _bmin > 0 and _bf > _bmin) and pl.state in [S.GROUND, S.SKILL, S.ROLL, S.CRASH]:
			_base = Callable()
			hechos += 1
			if pasos.is_empty(): _va(3)
			else: _va(0)
		return
	if fin:
		i.move = Vector2(0, 0.75)
		return
	if _fase == "cola":
		i.move = Vector2(0, 0.75)
		if _t > cola_fotos: fin = true
		return
	var paso: Array = pasos[k]
	var modo := String(paso[0])
	var truco: Variant = paso[1]
	match _fase:
		"entra":
			match modo:
				"corre", "trota":
					i.move = Vector2(0, 1.0 if modo == "corre" else 0.75); i.sprint = modo == "corre"
					if _t > 50: _pide(i, truco)
				"in":
					_pide(i, truco)
				"st":
					if pl.state == S.SKILL and float(pl.skill.get("s", 0.0)) > 0.12 or _t > 12: _pide(i, truco)
				"ro", "roff", "34":
					if k == 0 and _t <= 50:
						i.move = Vector2(0, 1); i.sprint = true
					elif k > 0:
						# La rondada que sigue a otro truco entra PISANDO, sin el saltito de la carrera: hacia la marcha y con la mano del lado del
						# combo. Si cae a un pie, pisa con la pierna libre cuando ya baja. (El juego aún no lo hace solo: encargado al control.)
						var a_un_pie: bool = pl.state == S.SKILL and String(pl.skill.get("id", "")) != "roundoff"
						if a_un_pie and float(pl.skill.get("s", 0.0)) < DIRECTA_S:
							pass
						elif not a_un_pie and pl.facing.dot(dir) < 0.2 and _t < 46:
							i.move = Vector2(0, 0.85)        # ha caído de espaldas: pivota antes
						elif pl.state in [S.GROUND, S.SKILL]:
							pl.facing = dir
							pl.velocity = dir * 3.2
							pl._start_skill("roundoff", lado, 0.13)
							_serie = -1
							_va(1)
					elif pl.state in [S.GROUND, S.SKILL]:
						i.skill_request = "roundoff"
						_serie = pl.skill_serial
						_va(1)
		"rueda":
			if pl.state == S.SKILL and pl.skill_serial != _serie and String(pl.skill.get("id", "")) in ["roundoff", "bhs"] and float(pl.skill.s) > 0.5:
				if modo == "roff" and String(pl.skill.id) == "roundoff":
					i.skill_request = "bhs"; _serie = pl.skill_serial; _t = 0
				else:
					_serie = pl.skill_serial
					i.jump_pressed = true
					i.flick = _esp((truco as Array)[0])
					_aire = 0; _pies = false
					_va(2)
			elif _t > 90: _sigue()
		"vuela":
			var gs: Array = truco if truco is Array else ([B] if truco in ["doble_cork"] else ([B, B] if truco == "triple_cork" else []))
			var desde := 1 if truco is Array else 0
			if pl.state == S.AIR:
				_aire += 1
				if _aire == 1: _ajusta_vuelo(truco)
				if _aire == 6 and truco is String and truco == "cork_medio":
					pl.tricks.add_twist_halves(1, signf(pl.tricks.rate.twist) if pl.tricks.rate.twist != 0.0 else float(lado))
				var q := _aire - 4
				if q >= 0 and q % 6 == 0 and q / 6 + desde < gs.size():
					i.flick = _esp(gs[q / 6 + desde])
				# si lo siguiente sale de un pie, se avisa en el aire (botón 1 PIE)
				if not _pies and _aire == 10 and k + 1 < pasos.size() and String(pasos[k + 1][0]) == "st" and not pl.one_foot_q:
					i.one_foot = true
					_pies = true
				elif not _pies and _aire == 10 and pl.one_foot_q and (k + 1 >= pasos.size() or String(pasos[k + 1][0]) != "st"):
					i.one_foot = true                    # el último cae a dos pies y sigue corriendo
					_pies = true
			elif _aire > 8 and pl.state in [S.GROUND, S.SKILL, S.ROLL, S.CRASH]:
				hechos += 1
				_sigue()
			elif _t > 150:
				_sigue()

func _sigue() -> void:
	k += 1
	_va(0 if k < pasos.size() else 3)
