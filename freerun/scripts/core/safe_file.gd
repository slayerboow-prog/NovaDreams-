class_name SafeFile
extends RefCounted
## Guardado a prueba de cortes para los archivos del jugador (progreso, ajustes, copas, identidad online).
##
## · Se escribe en <archivo>.tmp, se comprueba y solo entonces sustituye al bueno: un corte a media
##   escritura nunca deja el archivo a medias.
## · El anterior queda en .bak y el que se cargó al abrir el juego en .old.
## · Cabecera con número de guardado y suma de control al final: un archivo cortado o alterado se
##   detecta y se usa la copia válida más reciente. Son comentarios de ConfigFile, así que el archivo
##   sigue siendo legible por versiones anteriores, y los guardados antiguos (sin cabecera) valen.
## · Web: al ocultarse la página el navegador puede cerrarla sin dar tiempo a escribir en disco; esa
##   última copia va también a localStorage, que es inmediato (mirror_web()).

const HEAD := "; freerun-save "
const TAIL := "; sum="

static var _dir := ""
static var _seq := {}                # archivo -> número del último guardado
static var _good := {}               # archivo -> true si lo que hay en disco es válido

## Carpeta de datos: user:// en el juego; las pruebas (res://tests/…) usan una propia y vacía, para
## no tocar los datos del jugador ni estorbarse entre ellas.
static func dir() -> String:
	if _dir != "":
		return _dir
	_dir = "user://"
	for a in OS.get_cmdline_args():
		if a.begins_with("res://tests/") and a.ends_with(".tscn"):
			_dir = "user://test_%s/" % a.get_file().get_basename()
			DirAccess.make_dir_recursive_absolute(_dir)
			for f in DirAccess.get_files_at(_dir):
				DirAccess.remove_absolute(_dir + f)
	return _dir

static func path(file: String) -> String:
	return dir() + file

## Texto listo para guardar, con cabecera y suma
static func pack(cfg: ConfigFile, seq: int) -> String:
	var body := HEAD + "1 " + str(seq) + "\n" + cfg.encode_to_text()
	return body + TAIL + body.sha256_text() + "\n"

## {cfg, seq} si el texto es un guardado válido; {} si está cortado, alterado o no se entiende
static func unpack(text: String) -> Dictionary:
	if text.strip_edges() == "":
		return {}
	var seq := 0
	if text.begins_with(HEAD):
		var i := text.rfind(TAIL)
		if i < 0 or text.substr(i + TAIL.length()).strip_edges() != text.left(i).sha256_text():
			return {}
		seq = int(text.get_slice("\n", 0).get_slice(" ", 3))
	var cfg := ConfigFile.new()
	if cfg.parse(text) != OK or cfg.get_sections().is_empty():
		return {}
	return {"cfg": cfg, "seq": seq}

static func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	# bytes → texto a mano: un archivo dañado puede no ser UTF-8 válido
	return unpack(FileAccess.get_file_as_bytes(p).get_string_from_utf8())

## Devuelve {cfg, from}. from: "" normal · "copia" se recuperó otra · "nuevo" no había nada ·
## "perdido" había archivos pero ninguno sirve (cfg vacío).
static func load_cfg(p: String) -> Dictionary:
	var main := _read(p)
	var best := main
	var src := p
	var broken := main.is_empty() and FileAccess.file_exists(p)
	var any := broken
	for ext in [".tmp", ".bak", ".old"]:
		any = any or FileAccess.file_exists(p + ext)
		var d := _read(p + ext)
		# una copia solo gana si el principal no vale (el .tmp, también si es más nuevo)
		if not d.is_empty() and (best.is_empty() or (ext == ".tmp" and int(d.seq) > int(best.seq))):
			best = d
			src = p + ext
	var web := _web_get(p)
	if not web.is_empty() and (best.is_empty() or int(web.seq) > int(best.seq)):
		best = web
		src = "web"
	_good[p] = not main.is_empty()
	if best.is_empty():
		if any:
			_keep_broken(p)
		return {"cfg": ConfigFile.new(), "from": "perdido" if any else "nuevo"}
	_seq[p] = int(best.seq)
	if src == p:
		_write(p + ".old", FileAccess.get_file_as_string(p))
		return {"cfg": best.cfg, "from": ""}
	if main.is_empty():
		_keep_broken(p)
	save_cfg(p, best.cfg)
	return {"cfg": best.cfg, "from": "copia" if broken else ""}

static func save_cfg(p: String, cfg: ConfigFile) -> bool:
	var seq := int(_seq.get(p, 0)) + 1
	var text := pack(cfg, seq)
	if not _write(p + ".tmp", text) or FileAccess.get_file_as_bytes(p + ".tmp") != text.to_utf8_buffer():
		push_warning("No se pudo guardar " + p)          # disco lleno, permisos…: el bueno sigue intacto
		return false
	if FileAccess.file_exists(p) and _good.get(p, false):
		DirAccess.rename_absolute(p, p + ".bak")
	if DirAccess.rename_absolute(p + ".tmp", p) != OK:
		return false
	_seq[p] = seq
	_good[p] = true
	return true

static func _write(p: String, text: String) -> bool:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	return f.get_error() == OK

## El archivo dañado se conserva por si se puede rescatar a mano
static func _keep_broken(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.rename_absolute(p, p + ".broken")

# ------------------------------------------------------------------ navegador

static func _web_key(p: String) -> String:
	return "freerun_save_" + p.get_file()

## Copia inmediata al ocultarse la página
static func mirror_web(p: String, cfg: ConfigFile) -> void:
	if OS.has_feature("web"):
		var text := pack(cfg, int(_seq.get(p, 0)) + 1)
		JavaScriptBridge.eval("try{localStorage.setItem(%s,%s)}catch(e){}" % [JSON.stringify(_web_key(p)), JSON.stringify(text)], true)

static func _web_get(p: String) -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var t = JavaScriptBridge.eval("(function(){try{return localStorage.getItem(%s)||''}catch(e){return ''}})()" % JSON.stringify(_web_key(p)), true)
	return unpack(t) if t is String else {}
