class_name Guion
## LA RUNA DEL ORIGEN · lector del guion. El texto vive en res://historia/*.txt y de ahí sale también el
## documento (tools/historia/genera.py): el juego y el papel dicen siempre lo mismo.
##   # CAPÍTULO · NOMBRE · LEMA
##   @ id | tipo | título | cuándo ocurre [| cuerpo]     tipo: escena, radio, charla, eco, doc; cuerpo: la figura entera en vez del retrato
##   * acotación (no se dice)
##   QUIEN (expresión): lo que dice             sin expresión: el retrato principal

const CARPETA := "res://historia"
const ARCHIVOS := ["00_prologo", "01_ruinas", "02_reino", "03_puntual", "04_nexus9", "05_primitiva", "06_umbral", "07_final", "90_documentos"]
static var _todo := {}
static var _titulos := {}                   # archivo → [capítulo, nombre, lema]

## Todas las escenas: id → {id, tipo, titulo, cuando, capitulo, lineas: [[quién, texto]], notas}
static func todo() -> Dictionary:
	if _todo.is_empty():
		for a: String in ARCHIVOS:
			var t := FileAccess.get_file_as_string("%s/%s.txt" % [CARPETA, a])
			if t == "":
				push_error("Falta el guion %s" % a)
			lee(t, a, _todo)
	return _todo

static func lee(texto: String, capitulo: String, en: Dictionary) -> void:
	var e := {}
	for l: String in texto.split("\n"):
		l = l.strip_edges()
		if l.begins_with("#"):
			_titulos[capitulo] = Array(l.trim_prefix("#").split("·")).map(func(x): return x.strip_edges())
		if l == "" or l.begins_with("#"):
			continue
		if l.begins_with("@"):
			var c := l.trim_prefix("@").split("|")
			e = {"id": c[0].strip_edges(), "tipo": c[1].strip_edges(), "titulo": c[2].strip_edges(), "cuando": c[3].strip_edges(),
				"capitulo": capitulo, "lineas": [], "notas": 0, "cuerpo": c.size() > 4 and c[4].strip_edges() == "cuerpo"}
			en[e.id] = e
		elif l.begins_with("*"):
			e.notas += 1
		else:
			var k := l.find(": ")
			var q := l.left(k)
			var m := q.find(" (")
			e.lineas.append([q.left(m), l.substr(k + 2), q.substr(m + 2).trim_suffix(")")] if m > 0 else [q, l.substr(k + 2), ""])

static func escena(id: String) -> Dictionary:
	return todo().get(id, {})

static func titulo(capitulo: String) -> Array:
	todo()
	return _titulos.get(capitulo, [])

## Nombre fijo de cada frase: es el del archivo de su grabación (r_llegada_02 = segunda frase de r_llegada)
static func clave(id: String, n: int) -> String:
	return "%s_%02d" % [id, n + 1]
