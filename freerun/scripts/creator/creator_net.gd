class_name CreatorNet
extends RefCounted
## FREERUN CREATOR · comunidad (función Edge "creator" en Supabase, misma identidad que el online).
## Todas las llamadas devuelven el JSON del servidor o {"error": texto legible}.

const FN := "creator"

static func _call(action: String, data := {}) -> Dictionary:
	var online: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Online")
	if online == null or not online.enabled:
		return {"error": "Sin conexión: el modo online está desactivado"}
	var d: Dictionary = await online.api(action, data, FN)
	if d.has("error"):
		var e := String(d.error)
		if e.begins_with("error 404") or e.contains("not found") or e.contains("NOT_FOUND"):
			d["error"] = "El servidor de mapas aún no está activo"
		elif e == "no autorizado":
			d["error"] = "Tu dispositivo aún no está registrado online"
	return d

static func publish(m: Dictionary, opts: Dictionary, cover_b64: String) -> Dictionary:
	return await _call("publish", {"map": CreatorMap.to_json(m), "name": opts.get("name", m.name), "desc": opts.get("desc", ""),
		"tags": opts.get("tags", []), "diff": opts.get("diff", 2), "public": opts.get("public", true),
		"allow_copy": opts.get("allow_copy", false), "cover": cover_b64})

static func mine() -> Dictionary:
	return await _call("mine")

static func unpublish(id: String) -> Dictionary:
	return await _call("unpublish", {"id": id})

## sort: popular · recent · rated · played ; ids: solo esos (favoritos)
static func list(sort: String, q := "", ids: Array = []) -> Dictionary:
	var data := {"sort": sort, "q": q}
	if not ids.is_empty():
		data["ids"] = ids
	return await _call("list", data)

static func get_map(id: String) -> Dictionary:
	return await _call("get", {"id": id})

static func played(id: String) -> void:
	await _call("play", {"id": id})

static func rate(id: String, stars: int) -> Dictionary:
	return await _call("rate", {"id": id, "stars": stars})

static func score(id: String, t: float) -> Dictionary:
	return await _call("score", {"id": id, "time": t})

## scope: global · week · mine
static func scores(id: String, scope: String) -> Dictionary:
	return await _call("scores", {"id": id, "scope": scope})

## Portada en base64 (del servidor) → textura
static func cover_tex(b64: String) -> Texture2D:
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_jpg_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	return ImageTexture.create_from_image(img)
