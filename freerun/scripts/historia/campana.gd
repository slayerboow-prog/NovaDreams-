class_name Campana
## LA RUNA DEL ORIGEN · progreso de la campaña: escenas vistas, documentos y fragmentos. Se guarda con el
## resto de la partida (SaveData.records). No paga recompensas: eso sigue en cada misión.

const CLAVE := "campana"
const TOTAL := 5                            # fragmentos de la Runa, uno por dimensión
## Solo las dimensiones confirmadas por Sebastián, en orden. Las demás se añaden cuando él las defina.
const DIMENSIONES: Array[String] = ["ruinas"]
## Apagada hasta que exista la historia nueva dentro del juego.
static var abierta := false

static func estado() -> Dictionary:
	var s = SaveData.records.get(CLAVE, null)
	return s if s is Dictionary else {}

static func _pon(k: String, id: String) -> void:
	var s := estado().duplicate(true)
	var d: Dictionary = s.get(k, {}) if s.get(k, {}) is Dictionary else {}
	if d.has(id):
		return
	d[id] = true
	s[k] = d
	s.version = 1
	SaveData.records[CLAVE] = s
	SaveData.save()

static func _tiene(k: String, id: String) -> bool:
	var d = estado().get(k, {})
	return d is Dictionary and d.has(id)

static func vista(id: String) -> bool:
	return _tiene("vistas", id)

## Una escena terminada; si es un documento queda además en el archivo
static func marca(id: String) -> void:
	_pon("vistas", id)
	if String(Guion.escena(id).get("tipo", "")) == "doc":
		_pon("documentos", id)

static func gana_fragmento(dimension: String) -> void:
	assert(dimension in DIMENSIONES)
	_pon("fragmentos", dimension)

static func fragmentos() -> int:
	return DIMENSIONES.filter(func(f): return _tiene("fragmentos", f)).size()

## La primera está abierta desde el principio; cada fragmento abre la siguiente
static func dimension_abierta(d: String) -> bool:
	var i := DIMENSIONES.find(d)
	return i == 0 or (i > 0 and _tiene("fragmentos", DIMENSIONES[i - 1]))
