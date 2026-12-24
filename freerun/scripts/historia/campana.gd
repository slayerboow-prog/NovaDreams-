class_name Campana
## LA RUNA DEL ORIGEN · progreso de la campaña: escenas vistas, documentos y fragmentos. Se guarda con el
## resto de la partida (SaveData.records). No paga recompensas: eso sigue en cada misión.

const CLAVE := "campana"
const DIMENSIONES := ["ruinas", "reino", "nexus9", "primitiva", "umbral"]
const FRAGMENTOS := ["paso", "memoria", "calculo", "aliento", "voz"]      # el n.º i se gana en la dimensión i
## Apagada hasta que exista la introducción jugable: sin ella, Sebastián hablaría sin haberse presentado.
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

static func gana_fragmento(id: String) -> void:
	assert(id in FRAGMENTOS)
	_pon("fragmentos", id)

static func fragmentos() -> int:
	return FRAGMENTOS.filter(func(f): return _tiene("fragmentos", f)).size()

## Ruinas está abierta desde el principio; cada fragmento abre la siguiente
static func dimension_abierta(d: String) -> bool:
	var i := DIMENSIONES.find(d)
	return i == 0 or (i > 0 and _tiene("fragmentos", FRAGMENTOS[i - 1]))
