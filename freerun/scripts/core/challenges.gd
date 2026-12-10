class_name Challenges
## Desafíos diarios: tres al día, iguales para todo el que juegue ese día (salen de la fecha).
## Cada uno da XP una sola vez. Se guardan en SaveData.progress.daily.

## tipo -> [texto (con %d), mínimo, máximo, XP]
const TYPES := {
	"flips":   ["Haz %d mortales", 8, 16, 220],
	"vaults":  ["Haz %d pasos de obstáculo (vaults)", 6, 12, 180],
	"combo":   ["Cobra un combo de %d puntos", 5000, 20000, 300],
	"perfect": ["Clava %d recepciones perfectas", 4, 9, 250],
	"collect": ["Recoge %d coleccionables", 3, 8, 200],
	"course":  ["Termina %d recorrido", 1, 1, 350],
	"bars":    ["Haz %d movimientos en barras", 4, 10, 200],
}

static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

## Los tres desafíos de una fecha (deterministas)
static func for_date(date: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("freerunn-daily-" + date)
	var keys: Array = TYPES.keys()
	var out := []
	while out.size() < 3:
		var k: String = keys[rng.randi_range(0, keys.size() - 1)]
		var dup := false
		for c in out:
			if c.type == k:
				dup = true
		if dup:
			continue
		var d: Array = TYPES[k]
		var target := rng.randi_range(int(d[1]), int(d[2]))
		if k == "combo":
			target = int(round(target / 1000.0)) * 1000
		out.append({"type": k, "target": target, "n": 0, "done": false, "xp": int(d[3])})
	return out

static func text(c: Dictionary) -> String:
	return String(TYPES[c.type][0]) % int(c.target)

## Al cambiar de día se reemplazan
static func ensure(p: Dictionary, date := "") -> Array:
	if date == "":
		date = today()
	var dl: Dictionary = p.get("daily", {})
	if String(dl.get("date", "")) != date:
		dl = {"date": date, "list": for_date(date)}
		p.daily = dl
	return dl.list

## Suma progreso a los desafíos de ese tipo; devuelve la XP ganada por los que se completen
static func progress(p: Dictionary, type: String, amount := 1, absolute := false) -> Array:
	var done := []
	for c in ensure(p):
		if c.type != type or c.done:
			continue
		c.n = maxi(int(c.n), amount) if absolute else int(c.n) + amount
		if int(c.n) >= int(c.target):
			c.n = int(c.target)
			c.done = true
			done.append(c)
	return done
