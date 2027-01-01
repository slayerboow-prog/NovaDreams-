class_name CombosReales
extends RefCounted
## Combinaciones de freerunning y tricking de verdad, hechas con las órdenes del juego. Cada paso es [entrada, truco]:
##   entrada: "corre" (esprint) · "trota" · "in" (en el mismo bote) · "st" (swing-through: cae a un pie y sale con la otra pierna)
##            "ro" (rondada y rebota) · "roff" (rondada + flic-flac) · "34" (tres cuartos: del pie, a la rondada)
##   truco: lista de gestos (B atrás, F adelante, L lado, G medio giro más) o el nombre de un gesto del juego ("cork", "chutada"…)
const S := PlayerController.State
const B := Vector2(0, -1)
const F := Vector2(0, 1)
const L := Vector2(1, 0)
const G := Vector2(1, 0)                 # medio tirabuzón más, ya en el aire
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
	"cork_st_cork": [["trota", "cork"], ["st", "cork"]],
	"cork_st_doble_cork": [["trota", "cork"], ["st", "doble_cork"]],
	"cork_st_triple_cork": [["trota", "cork"], ["st", "triple_cork"]],
	"ro_doble_back": [["ro", [B, B]]],
	"ro_doble_piru": [["ro", [B, G, G, G, G]]],
	"roff_doble_back": [["roff", [B, B]]],
	"cork_in_back_ro_doble_piru": [["trota", "cork"], ["in", [B]], ["ro", [B, G, G, G, G]]],
	"doble_piru_st_doble_piru": [["ro", [B, G, G, G, G]], ["st", [B, G, G, G, G]]],
	"side_ro_piru_34_triple": [["trota", [L]], ["ro", [B, G, G]], ["34", [B, G, G, G, G, G, G]]],
	"webster_rudi_ro_2piru5": [["trota", [F, G, G, G]], ["ro", [B, G, G, G, G, G]]],
	"webster_ro_doble_back": [["trota", [F]], ["ro", [B, B]]],
	"piru_st_back_st_doble_piru": [["ro", [B, G, G]], ["st", [B]], ["st", [B, G, G, G, G]]],
	"doble_piru_st_piru_34_triple": [["ro", [B, G, G, G, G]], ["st", [B, G, G]], ["34", [B, G, G, G, G, G, G]]],
}

var pl: PlayerController
var dir := Vector3.FORWARD
var pasos: Array = []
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

func _va(x: int) -> void:
	_fase = ["entra", "rueda", "vuela", "cola"][x]
	_t = 0

func _pide(i: InputIntent, truco: Variant) -> void:
	if truco is String:
		match truco:
			"cork": i.pattern_request({"id": "cork", "twist": 1, "loops": 1}) if i.has_method("pattern_request") else pl._apply_pattern({"id": "cork", "twist": 1, "loops": 1})
			"doble_cork", "triple_cork": pl._apply_pattern({"id": "cork", "twist": 1, "loops": 1})
			"chutada": pl._apply_pattern({"id": "chutada", "side": 1})
	else:
		i.jump_pressed = true
		i.flick = (truco as Array)[0]
	_aire = 0
	_pies = false
	_va(2)

func mando(i: InputIntent) -> void:
	i.move = Vector2.ZERO; i.sprint = false; i.jump_pressed = false; i.jump_held = false; i.tuck = false; i.action_held = false
	i.rot = Vector2.ZERO; i.twist = 0.0; i.flick = Vector2.ZERO
	pl.camera_yaw = atan2(-dir.x, -dir.z)
	_t += 1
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
					i.flick = (truco as Array)[0]
					_aire = 0; _pies = false
					_va(2)
			elif _t > 90: _sigue()
		"vuela":
			var gs: Array = truco if truco is Array else ([B] if truco in ["doble_cork"] else ([B, B] if truco == "triple_cork" else []))
			var desde := 1 if truco is Array else 0
			if pl.state == S.AIR:
				_aire += 1
				var q := _aire - 4
				if q >= 0 and q % 6 == 0 and q / 6 + desde < gs.size():
					i.flick = (gs[q / 6 + desde] as Vector2)
				# si lo siguiente sale de un pie, se avisa en el aire (botón 1 PIE)
				if not _pies and _aire == 10 and k + 1 < pasos.size() and String(pasos[k + 1][0]) in ["st", "34"] and not pl.one_foot_q:
					i.one_foot = true
					_pies = true
			elif _aire > 8 and pl.state in [S.GROUND, S.SKILL, S.ROLL, S.CRASH]:
				hechos += 1
				_sigue()
			elif _t > 150:
				_sigue()

func _sigue() -> void:
	k += 1
	_va(0 if k < pasos.size() else 3)
