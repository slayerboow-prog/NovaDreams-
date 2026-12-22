class_name CreatorStore
extends RefCounted
## FREERUN CREATOR · proyectos guardados en el dispositivo.
##
## user://creator/<id>.frmap   mapa comprimido (JSON + gzip)
## user://creator/<id>.bak     copia del guardado anterior (si el último se corta, se recupera)
## user://creator/index.json   lista ligera para el menú (nombre, piezas, fecha) sin abrir los mapas
##
## Cada guardado escribe primero un archivo temporal y luego lo renombra: un cierre a medias no
## deja un mapa roto. Los mapas descargados de la comunidad se guardan aparte (dl_<id>).

const DIR := "user://creator"
static var dir_override := ""           # pruebas automáticas: carpeta aparte

static func _dir() -> String:
	return dir_override if dir_override != "" else DIR

static func _ensure() -> void:
	DirAccess.make_dir_recursive_absolute(_dir())

static func _path(id: String, ext := "frmap") -> String:
	return "%s/%s.%s" % [_dir(), _safe(id), ext]

static func _safe(id: String) -> String:
	var out := ""
	for ch in id:
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-" else "_"
	return out.left(64)

static func save(m: Dictionary) -> bool:
	_ensure()
	m["updated"] = int(Time.get_unix_time_from_system())
	var id := String(m.id)
	var path := _path(id)
	var tmp := path + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_GZIP)
	if f == null:
		return false
	f.store_string(CreatorMap.to_json(m))
	f.close()
	var da := DirAccess.open(_dir())
	if FileAccess.file_exists(path):
		da.rename(path, _path(id, "bak"))
	if da.rename(tmp, path) != OK:
		return false
	_index_put(m)
	return true

static func load_map(id: String) -> Dictionary:
	for p in [_path(id), _path(id, "bak")]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
		if f == null:
			continue
		var m := CreatorMap.from_json(f.get_as_text())
		f.close()
		if not m.is_empty():
			return m
	return {}

static func delete(id: String) -> void:
	for ext in ["frmap", "bak", "jpg"]:
		var p := _path(id, ext)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var idx := _index()
	idx.erase(id)
	_index_save(idx)

## Proyectos: [{id, name, objs, updated, finish}] del más reciente al más antiguo
static func list() -> Array:
	var idx := _index()
	# mapas que no están en la lista (lista dañada o borrada): se vuelven a apuntar
	for f in DirAccess.get_files_at(_dir()) if DirAccess.dir_exists_absolute(_dir()) else PackedStringArray():
		if f.get_extension() in ["frmap", "bak"] and not idx.has(f.get_basename()):
			var m := load_map(f.get_basename())
			if not m.is_empty() and String(m.id) == f.get_basename():
				_index_put(m)
				idx = _index()
	var out: Array = []
	for id in idx:
		if FileAccess.file_exists(_path(id)) or FileAccess.file_exists(_path(id, "bak")):
			out.append(idx[id])
	out.sort_custom(func(a, b): return int(a.get("updated", 0)) > int(b.get("updated", 0)))
	return out

static func _index() -> Dictionary:
	var p := _dir() + "/index.json"
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

static func _index_save(idx: Dictionary) -> void:
	_ensure()
	var f := FileAccess.open(_dir() + "/index.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(idx))

static func _index_put(m: Dictionary) -> void:
	var idx := _index()
	var st := CreatorMap.stats(m)
	idx[String(m.id)] = {"id": String(m.id), "name": String(m.name), "objs": st.objs, "finish": st.finish and st.start,
		"updated": int(m.get("updated", 0)), "published": String(m.get("pub_id", "")),
		"verified": bool(m.get("verified", false)), "diff": int(m.get("diff", 2))}
	_index_save(idx)

# ------------------------------------------------------------------ portadas

## Portada del proyecto (JPEG 384×216 renderizado desde el propio mapa), o null.
static func cover(id: String) -> Texture2D:
	var p := _path(id, "jpg")
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(p)
	return ImageTexture.create_from_image(img) if img else null

static func save_cover(id: String, img: Image) -> void:
	_ensure()
	img.save_jpg(_path(id, "jpg"), 0.82)

static func cover_b64(id: String) -> String:
	var p := _path(id, "jpg")
	return Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(p)) if FileAccess.file_exists(p) else ""

## Copia de un proyecto con id y nombre nuevos (la portada también).
static func duplicate_project(id: String) -> String:
	var m := load_map(id)
	if m.is_empty():
		return ""
	var c := CreatorMap.new_map(String(m.name).left(CreatorMap.MAX_NAME - 7) + " (copia)", String(m.author))
	for k in CreatorMap.COPY_KEYS:
		if m.has(k):
			c[k] = m[k]
	save(c)
	var src := _path(id, "jpg")
	if FileAccess.file_exists(src):
		DirAccess.copy_absolute(src, _path(String(c.id), "jpg"))
	return String(c.id)

# ------------------------------------------------------------------ favoritos de la comunidad

static func favorites() -> Array:
	var p := _dir() + "/favorites.json"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	return parsed if typeof(parsed) == TYPE_ARRAY else []

static func toggle_favorite(map_id: String) -> bool:
	var fav := favorites()
	var on := not fav.has(map_id)
	if on:
		fav.append(map_id)
	else:
		fav.erase(map_id)
	_ensure()
	var f := FileAccess.open(_dir() + "/favorites.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(fav.slice(-200)))
	return on
