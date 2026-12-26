class_name Retratos
## Ilustraciones de los personajes para las conversaciones (Sebastián). Salen de su hoja de diseño con
## tools/historia/retratos.py. Se cargan al usarse y se sueltan al callar, para no ocupar memoria en el móvil.
## Voces: assets/voz/<personaje>/<clave>.ogg (o .mp3, .wav). Si el archivo existe, suena y manda en los tiempos.
## Cambios de expresión dentro de una frase grabada: historia/voz.json, {"r_llegada_02": [[0.0, "sonrisa"], [1.4, "sorpresa"]]}

const CARPETA := {"SEBASTIÁN": "sebastian"}
const EXPRESIONES := ["principal", "serio", "sonrisa", "abatido", "sorpresa", "tenso", "pensativo"]
const INCLINA := 0.125                      # inclinación de la ficha respecto a su alto (la de la hoja)
const REL := 1.045                          # ancho/alto de la imagen
static var _tex := {}
static var _marcas = null

static func tiene(quien: String) -> bool:
	return CARPETA.has(quien)

static func imagen(quien: String, cual: String) -> Texture2D:
	if not tiene(quien):
		return null
	var p := "res://assets/historia/%s/%s.png" % [CARPETA[quien], cual if cual != "" else "principal"]
	if not _tex.has(p):
		_tex[p] = load(p)
	return _tex[p]

static func suelta() -> void:
	_tex.clear()

static func voz(quien: String, clave: String) -> AudioStream:
	if tiene(quien):
		for e: String in ["ogg", "mp3", "wav"]:
			var p := "res://assets/voz/%s/%s.%s" % [CARPETA[quien], clave, e]
			if ResourceLoader.exists(p):
				return load(p)
	return null

static func marcas(clave: String) -> Array:
	if _marcas == null:
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://historia/voz.json"))
		_marcas = j if j is Dictionary else {}
	var m = _marcas.get(clave, [])
	return m if m is Array else []

## Expresión en el segundo t: la de la frase, o la última marca ya pasada
static func expresion(de_la_frase: String, m: Array, t: float) -> String:
	var e := de_la_frase if de_la_frase != "" else "principal"
	for q: Array in m:
		if t >= float(q[0]) and q[1] in EXPRESIONES:
			e = q[1]
	return e
