class_name Skills
## Árbol de habilidades. Cada habilidad se desbloquea sola al cumplir su nivel, sus atributos y la
## habilidad anterior. Las básicas están desde el principio: no se quita ningún movimiento que ya
## existía; lo que se desbloquea son las variantes avanzadas (dobles, combinaciones...).
##
## id -> [nombre, rama, nivel, {atributo: mínimo}, requisito previo ("" = ninguno), descripción]
const TREE := {
	"front_flip":   ["Mortal delantero", "Voltereta", 1, {}, "", "Mortal adelante agrupado"],
	"back_flip":    ["Mortal trasero", "Voltereta", 1, {}, "", "Mortal atrás (backflip)"],
	"double_flip":  ["Doble mortal", "Voltereta", 3, {"giro_volteta": 2}, "back_flip", "Dos vueltas en el aire"],
	"triple_flip":  ["Triple mortal", "Voltereta", 12, {"giro_volteta": 5}, "double_flip", "Tres vueltas en el aire"],
	"quad_flip":    ["Cuádruple mortal", "Voltereta", 25, {"giro_volteta": 9}, "triple_flip", "Cuatro vueltas: élite mundial"],
	"twist":        ["Tirabuzón", "Tirabuzón", 1, {}, "", "Giros sobre el eje del cuerpo (360, 540...)"],
	"flip_twist":   ["Voltereta + tirabuzón", "Tirabuzón", 5, {"giro_tirabuzon": 2}, "twist", "Cork, Full, mortal con giro"],
	"double_twist": ["Doble mortal con tirabuzón", "Tirabuzón", 1, {}, "", "Domina antes el doble mortal: cáelo limpio 5 veces. Después, dos toques de BACK FLIP durante la rondada aseguran el doble y tú solo piensas en el giro"],
	"kong":         ["Kong / Monkey Vault", "Parkour", 1, {}, "", "Paso de cajas con las dos manos"],
	"double_kong":  ["Kong avanzado (doble)", "Parkour", 4, {"fuerza": 2}, "kong", "Dos apoyos de manos en cajas largas"],
	"cat_leap":     ["Cat Leap", "Parkour", 1, {}, "", "Saltar a un borde y quedar colgado"],
	"wall_flip":    ["Wall Flip", "Parkour", 6, {"fuerza": 3}, "back_flip", "Mortal atrás impulsándose en una pared"],
	"giant":        ["Gigante en barra", "Barras", 5, {"fuerza": 2}, "", "Vueltas completas alrededor de la barra"],
}
## Las que se ganan DOMINANDO la anterior: id -> [contador de caídas limpias, cuántas, de qué]
const DOMINIO := {"double_twist": ["dobles_limpios", 5, "dobles mortales limpios"]}

## Caídas limpias que llevas de lo que hay que dominar.
static func dominio(id: String) -> int:
	return mini(int(SaveData.stats.get(DOMINIO[id][0], 0)), int(DOMINIO[id][1]))

const ORDER := ["front_flip", "back_flip", "double_flip", "triple_flip", "quad_flip", "twist", "flip_twist", "double_twist",
	"kong", "double_kong", "cat_leap", "wall_flip", "giant"]

static func unlocked(p: Dictionary, id: String) -> bool:
	if bool(p.get("unlock_all", false)) or not TREE.has(id):
		return true
	if DOMINIO.has(id) and dominio(id) < int(DOMINIO[id][1]):
		return false
	var d: Array = TREE[id]
	if int(p.get("level", 1)) < int(d[2]):
		return false
	var st: Dictionary = p.get("stats", {})
	for k in (d[3] as Dictionary):
		if int(st.get(k, 0)) < int(d[3][k]):
			return false
	return String(d[4]) == "" or unlocked(p, String(d[4]))

## Texto de lo que falta para desbloquearla ("" si ya está)
static func missing(p: Dictionary, id: String) -> String:
	if unlocked(p, id):
		return ""
	var d: Array = TREE[id]
	var parts := []
	if DOMINIO.has(id) and dominio(id) < int(DOMINIO[id][1]):
		parts.append("%d de %d %s" % [dominio(id), int(DOMINIO[id][1]), DOMINIO[id][2]])
	if int(p.get("level", 1)) < int(d[2]):
		parts.append("nivel %d" % int(d[2]))
	var st: Dictionary = p.get("stats", {})
	for k in (d[3] as Dictionary):
		if int(st.get(k, 0)) < int(d[3][k]):
			parts.append("%s %d" % [Progression.stat_name(k), int(d[3][k])])
	if String(d[4]) != "" and not unlocked(p, String(d[4])):
		parts.append(String(TREE[String(d[4])][0]))
	return "Necesita: " + ", ".join(parts)

## Vueltas de mortal permitidas (0 = sin tope)
static func max_flips(p: Dictionary) -> int:
	if unlocked(p, "quad_flip"):
		return 0
	if unlocked(p, "triple_flip"):
		return 3
	if unlocked(p, "double_flip"):
		return 2
	return 1
