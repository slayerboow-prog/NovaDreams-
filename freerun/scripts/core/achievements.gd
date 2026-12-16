class_name Achievements
extends RefCounted
## Logros con progreso real (contadores de SaveData) y premio en monedas al reclamarlos.

const LIST := [
	{"id": "mortal", "name": "Maestro del Mortal", "desc": "Realiza 10 backflips", "stat": "move_Backflip", "goal": 10, "reward": 150, "icon": "rematch"},
	{"id": "tirabuzon", "name": "Tirabuzón Legendario", "desc": "Completa 5 tirabuzones de 720°", "stat": "twists_720", "goal": 5, "reward": 300, "icon": "repeat"},
	{"id": "puntos", "name": "Parkour Extremo", "desc": "Alcanza 1.000.000 de puntos en total", "stat": "@points", "goal": 1000000, "reward": 1000, "icon": "bolt"},
	{"id": "mortales100", "name": "Acróbata", "desc": "Haz 100 mortales", "stat": "flips_total", "goal": 100, "reward": 200, "icon": "rematch"},
	{"id": "perfectos", "name": "Recepción Perfecta", "desc": "Aterriza 25 mortales perfectos", "stat": "perfect_landings", "goal": 25, "reward": 250, "icon": "target"},
	{"id": "circuito1", "name": "Primer Circuito", "desc": "Termina un circuito", "stat": "courses_done", "goal": 1, "reward": 100, "icon": "flag"},
	{"id": "circuitos10", "name": "Corredor Urbano", "desc": "Termina 10 circuitos", "stat": "courses_done", "goal": 10, "reward": 400, "icon": "route"},
	{"id": "movimientos", "name": "Mil Movimientos", "desc": "Encadena 1.000 movimientos", "stat": "moves_total", "goal": 1000, "reward": 300, "icon": "combo"},
	{"id": "explorador", "name": "Explorador", "desc": "Descubre 10 zonas de la isla", "stat": "discovered", "goal": 10, "reward": 250, "icon": "globe"},
	{"id": "fragmentos", "name": "Coleccionista", "desc": "Recoge 25 fragmentos", "stat": "collected_fragment", "goal": 25, "reward": 200, "icon": "rewards"},
	{"id": "nivel10", "name": "Atleta de Élite", "desc": "Llega al nivel 10", "stat": "@level", "goal": 10, "reward": 500, "icon": "rewards"},
]

static func value(a: Dictionary) -> int:
	match String(a.stat):
		"@level":
			return int(SaveData.progress.get("level", 1))
		"@points":
			return int(SaveData.stats.get("points_total", 0))
	return int(SaveData.stats.get(String(a.stat), 0))

static func done(a: Dictionary) -> bool:
	return value(a) >= int(a.goal)

static func claimed(a: Dictionary) -> bool:
	return (SaveData.shop.get("claimed", []) as Array).has(a.id)

static func count_done() -> int:
	var n := 0
	for a in LIST:
		if done(a):
			n += 1
	return n

## Cobra todos los logros terminados y no cobrados; devuelve las monedas ganadas
static func claim_all() -> int:
	var c: Array = SaveData.shop.get("claimed", [])
	var total := 0
	for a in LIST:
		if done(a) and not c.has(a.id):
			c.append(a.id)
			total += int(a.reward)
	SaveData.shop["claimed"] = c
	if total > 0:
		SaveData.add_coins(total)
		SaveData.save()
	return total
