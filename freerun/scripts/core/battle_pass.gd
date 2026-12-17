class_name BattlePass
extends RefCounted
## PASE DE TEMPORADA: 30 niveles que se suben con la experiencia ganada jugando (toda la XP del atleta
## cuenta también para el pase). Cada nivel tiene una recompensa GRATIS (monedas, gemas o una
## equipación exclusiva) y otra PREMIUM. La fila premium se ve pero aún no se puede comprar: el pago
## con dinero real llegará más adelante; hasta entonces no se cobra nada.
## Estado en SaveData.shop: pass_season, pass_xp, pass_free (niveles cobrados), pass_premium (bool).

const SEASON := 1
const SEASON_NAME := "TEMPORADA 1 · ORIGINS"
const TIERS := 30
const XP_PER_TIER := 800

## Equipaciones exclusivas del pase (no se venden en la tienda)
const PASS_SKINS := [
	{"id": "pase_lima", "name": "LIMA ÁCIDA", "desc": "Exclusiva del pase: nivel 10 gratis.", "price": 0, "pass": true,
		"top": Color(0.75, 1.3, 0.25), "bottom": Color(0.22, 0.24, 0.22), "shoes": Color(0.8, 1.3, 0.3)},
	{"id": "pase_oro", "name": "ORO OLÍMPICO", "desc": "Exclusiva del pase: nivel 20 gratis.", "price": 0, "pass": true,
		"top": Color(1.5, 1.15, 0.35), "bottom": Color(0.25, 0.22, 0.18), "shoes": Color(1.5, 1.2, 0.4)},
	{"id": "pase_noche", "name": "MEDIANOCHE", "desc": "Exclusiva del pase: nivel 30 gratis.", "price": 0, "pass": true,
		"top": Color(0.12, 0.12, 0.16), "bottom": Color(0.1, 0.1, 0.13), "shoes": Color(0.35, 0.9, 1.5)},
	{"id": "pase_magma", "name": "MAGMA", "desc": "Premium del pase: nivel 15.", "price": 0, "pass": true, "premium": true,
		"top": Color(1.4, 0.35, 0.1), "bottom": Color(0.15, 0.1, 0.1), "shoes": Color(1.5, 0.6, 0.15)},
	{"id": "pase_glaciar", "name": "GLACIAR", "desc": "Premium del pase: nivel 30.", "price": 0, "pass": true, "premium": true,
		"top": Color(0.6, 1.2, 1.6), "bottom": Color(0.85, 0.95, 1.2), "shoes": Color(1.4, 1.5, 1.6)},
]

## Recompensa de un nivel (1..TIERS) en la fila gratis o premium: {"kind": coins|gems|skin, "n"|"id"}
static func reward(tier: int, premium: bool) -> Dictionary:
	if premium:
		if tier == 15:
			return {"kind": "skin", "id": "pase_magma"}
		if tier == TIERS:
			return {"kind": "skin", "id": "pase_glaciar"}
		if tier % 5 == 0:
			return {"kind": "gems", "n": 20}
		return {"kind": "coins", "n": 150 + 10 * tier}
	match tier:
		10:
			return {"kind": "skin", "id": "pase_lima"}
		20:
			return {"kind": "skin", "id": "pase_oro"}
		30:
			return {"kind": "skin", "id": "pase_noche"}
	if tier % 5 == 0:
		return {"kind": "gems", "n": 5}
	return {"kind": "coins", "n": 50 + 5 * tier}

static func reward_text(r: Dictionary) -> String:
	match String(r.kind):
		"coins":
			return "%d monedas" % int(r.n)
		"gems":
			return "%d gemas" % int(r.n)
		_:
			return String(skin(String(r.id)).get("name", "Equipación"))

static func skin(id: String) -> Dictionary:
	for s in PASS_SKINS:
		if s.id == id:
			return s
	return {}

static func _st() -> Dictionary:
	var s: Dictionary = SaveData.shop
	if int(s.get("pass_season", 0)) != SEASON:
		s["pass_season"] = SEASON         # temporada nueva: el pase vuelve a empezar
		s["pass_xp"] = 0
		s["pass_free"] = []
		s["pass_prem"] = []
	return s

static func xp() -> int:
	return int(_st().get("pass_xp", 0))

static func tier() -> int:
	return mini(xp() / XP_PER_TIER, TIERS)

## Progreso dentro del nivel actual (0..1); 1 en el último nivel
static func tier_frac() -> float:
	if tier() >= TIERS:
		return 1.0
	return float(xp() % XP_PER_TIER) / XP_PER_TIER

static func premium() -> bool:
	return bool(_st().get("pass_premium", false))

static func add_xp(n: int) -> int:
	if n <= 0:
		return 0
	var before := tier()
	var s := _st()
	s["pass_xp"] = mini(int(s.get("pass_xp", 0)) + n, TIERS * XP_PER_TIER)
	return tier() - before

static func claimed(t: int, prem: bool) -> bool:
	return (_st().get("pass_prem" if prem else "pass_free", []) as Array).has(t)

static func can_claim(t: int, prem: bool) -> bool:
	return t >= 1 and t <= tier() and not claimed(t, prem) and (not prem or premium())

## Cobra la recompensa; devuelve "" si salió bien o el motivo si no
static func claim(t: int, prem: bool) -> String:
	if claimed(t, prem):
		return "Ya cobrada"
	if t > tier():
		return "Llega al nivel %d del pase" % t
	if prem and not premium():
		return "Pase PREMIUM: próximamente"
	var r := reward(t, prem)
	match String(r.kind):
		"coins":
			SaveData.add_coins(int(r.n))
		"gems":
			SaveData.gems += int(r.n)
			SaveData.coins_changed.emit()
		"skin":
			var o: Array = SaveData.shop.get("owned", [])
			if not o.has(String(r.id)):
				o.append(String(r.id))
			SaveData.shop["owned"] = o
	var key := "pass_prem" if prem else "pass_free"
	var c: Array = _st().get(key, [])
	c.append(t)
	SaveData.shop[key] = c
	SaveData.save()
	return ""

## Niveles con recompensa por cobrar (para el aviso del menú)
static func pending() -> int:
	var n := 0
	for t in range(1, tier() + 1):
		if can_claim(t, false):
			n += 1
		if premium() and can_claim(t, true):
			n += 1
	return n
