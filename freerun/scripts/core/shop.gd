class_name Shop
extends RefCounted
## Tienda (sin dinero real): equipaciones de color para el atleta que se compran con las monedas
## ganadas jugando. Cada equipación tiñe la sudadera, el pantalón y las zapatillas del modelo.

const SKINS := [
	{"id": "urbana", "name": "SKIN URBANA", "desc": "Destaca en el parkour con estilo propio.", "price": 800, "thumb": 0,
		"top": Color(0.32, 0.32, 0.36), "bottom": Color(0.22, 0.22, 0.25), "shoes": Color(0.9, 0.9, 0.9)},
	{"id": "roja", "name": "FURIA ROJA", "desc": "Sudadera roja para no pasar desapercibido.", "price": 600, "thumb": 1,
		"top": Color(1.0, 0.25, 0.22), "bottom": Color(0.3, 0.3, 0.34), "shoes": Color(1, 1, 1)},
	{"id": "blanca", "name": "NIEVE", "desc": "Todo en blanco: limpia y elegante.", "price": 700, "thumb": 2,
		"top": Color(1.6, 1.6, 1.65), "bottom": Color(1.4, 1.4, 1.45), "shoes": Color(1.3, 1.3, 1.3)},
	{"id": "azul", "name": "AZUL ELÉCTRICO", "desc": "El color de la marca FREERUNN.", "price": 900, "thumb": 3,
		"top": Color(0.25, 0.6, 1.4), "bottom": Color(0.35, 0.35, 0.45), "shoes": Color(0.4, 0.85, 1.4)},
	{"id": "marino", "name": "AZUL MARINO", "desc": "Discreta para las rutas de noche.", "price": 1000, "thumb": 4,
		"top": Color(0.3, 0.35, 0.85), "bottom": Color(0.25, 0.25, 0.4), "shoes": Color(0.8, 0.8, 0.9)},
	{"id": "contraste", "name": "CONTRASTE", "desc": "Sudadera blanca y pantalón negro.", "price": 1100, "thumb": 5,
		"top": Color(1.6, 1.6, 1.65), "bottom": Color(0.2, 0.2, 0.22), "shoes": Color(0.3, 0.3, 0.32)},
	{"id": "neon", "name": "NEÓN", "desc": "Detalles rosa para brillar de noche en Neon.", "price": 1200, "thumb": 6,
		"top": Color(0.35, 0.3, 0.38), "bottom": Color(0.3, 0.25, 0.4), "shoes": Color(1.4, 0.5, 1.4)},
	{"id": "trazador", "name": "TRAZADOR", "desc": "Arenisca y oro. Se gana en ORIGINS, no se compra.", "price": 0, "thumb": 1,
		"quest": "Se consigue restaurando las Ruinas Olvidadas (ORIGINS)",
		"top": Color(1.35, 0.92, 0.42), "bottom": Color(0.5, 0.36, 0.26), "shoes": Color(0.45, 0.9, 1.3)},
	{"id": "original", "name": "ORIGINAL", "desc": "La equipación de siempre.", "price": 0, "thumb": 7,
		"top": Color(1, 1, 1), "bottom": Color(1, 1, 1), "shoes": Color(1, 1, 1)},
]

static func skin(id: String) -> Dictionary:
	for s in SKINS:
		if s.id == id:
			return s
	var ps := BattlePass.skin(id)          # equipaciones exclusivas del pase de temporada
	if not ps.is_empty():
		return ps
	return SKINS[SKINS.size() - 1]          # ORIGINAL

static func owned(id: String) -> bool:
	return id == "original" or (SaveData.shop.get("owned", []) as Array).has(id)

static func equipped() -> String:
	return String(SaveData.shop.get("equipped", "original"))

## Compra: devuelve "" si salió bien o el motivo si no
static func buy(id: String) -> String:
	if owned(id):
		return ""
	var s := skin(id)
	if bool(s.get("pass", false)):
		return "Solo se consigue en el PASE"
	if s.has("quest"):
		return String(s.quest)
	if SaveData.coins < int(s.price):
		return "Te faltan %d monedas" % (int(s.price) - SaveData.coins)
	SaveData.coins -= int(s.price)
	var o: Array = SaveData.shop.get("owned", [])
	o.append(id)
	SaveData.shop["owned"] = o
	SaveData.save()
	SaveData.coins_changed.emit()
	return ""

## Equipación ganada jugando (misiones)
static func grant(id: String) -> void:
	if owned(id):
		return
	var o: Array = SaveData.shop.get("owned", [])
	o.append(id)
	SaveData.shop["owned"] = o

static func equip(id: String) -> void:
	if owned(id):
		SaveData.shop["equipped"] = id
		SaveData.save()
		SaveData.outfit_changed.emit()
