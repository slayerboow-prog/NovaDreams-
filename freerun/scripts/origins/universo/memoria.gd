class_name Memoria
## LA MEMORIA DEL MUNDO: una sola lista de hechos (a quién se ayudó, qué se abrió, qué sitio se pisó) que miran los personajes, las
## misiones, los lugares y el Atlas para saber qué ha cambiado. Va con la partida. No sustituye a los guardados de cada misión.
##   Memoria.apunta("ladron.atrapado")    Memoria.suma("ladron.atrapados")    Memoria.sabe("ladron.atrapado")
##   Memoria.pisa("ruinas", "EL FORO", Vector3(...))                          Memoria.desde("ladron.atrapado")   # segundos que han pasado

const CLAVE := "memoria"
const VERSION := 1
## Se puede apagar: lo que se rueda o se prueba no deja recuerdo
static var muda := false

static func todo() -> Dictionary:
	var s = SaveData.records.get(CLAVE, null)
	return s if s is Dictionary else {}

static func _hechos() -> Dictionary:
	var h = todo().get("hechos", {})
	return h if h is Dictionary else {}

static func _sitios() -> Dictionary:
	var h = todo().get("sitios", {})
	return h if h is Dictionary else {}

static func _guarda(k: String, d: Dictionary) -> void:
	var s := todo().duplicate(true)
	s[k] = d
	s.version = VERSION
	SaveData.records[CLAVE] = s
	SaveData.save()

static func sabe(h: String) -> bool:
	return _hechos().has(h)

static func cuantos(h: String) -> int:
	var v = _hechos().get(h, null)
	return int(v[0]) if v is Array and v.size() == 2 else 0

## Segundos de calendario desde que pasó (-1: no ha pasado). Con esto se decide, al volver, qué ha sido de un sitio mientras no se miraba
static func desde(h: String) -> int:
	var v = _hechos().get(h, null)
	return maxi(int(Time.get_unix_time_from_system()) - int(v[1]), 0) if v is Array and v.size() == 2 else -1

static func apunta(h: String, n := 1) -> void:
	if muda or cuantos(h) == n:
		return
	var d := _hechos().duplicate(true)
	d[h] = [n, int(Time.get_unix_time_from_system())]
	_guarda("hechos", d)

static func suma(h: String) -> int:
	var n := cuantos(h) + 1
	apunta(h, n)
	return cuantos(h)

## Un sitio con nombre, la primera vez que se pisa. Devuelve si era nuevo
static func pisa(region: String, nombre: String, p: Vector3) -> bool:
	if muda:
		return false
	var d := _sitios().duplicate(true)
	var r: Dictionary = d.get(region, {}) if d.get(region, {}) is Dictionary else {}
	if r.has(nombre):
		return false
	r[nombre] = [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]
	d[region] = r
	_guarda("sitios", d)
	return true

## nombre -> [x, y, z]
static func sitios(region: String) -> Dictionary:
	var r = _sitios().get(region, {})
	return r if r is Dictionary else {}
