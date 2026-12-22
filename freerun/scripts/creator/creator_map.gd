class_name CreatorMap
extends RefCounted
## FREERUN CREATOR · formato de los mapas.
##
## Un mapa es un diccionario JSON (versionado) con:
##   v        versión del formato (FORMAT)
##   id       identificador único (local: «loc_…»; publicado: el del servidor)
##   name     nombre · author  autor · desc  descripción · tags  etiquetas · diff  dificultad 1-4
##   created / updated   marcas de tiempo (unix)
##   env      entorno: {sky: dia|tarde|noche, ground: material del suelo, size: lado del suelo (m), sea: bool}
##   objs     piezas: [{i: id, t: tipo, p: [x,y,z], r: [rx,ry,rz] grados, s: [x,y,z] m, m: material,
##            g: grupo (0 = ninguno), c: ajustes}]
##   next     siguiente id de pieza
##
## Los números se guardan redondeados (mm y décimas de grado): archivos pequeños y estables.
## validate() comprueba la estructura entera (la usan el editor al cargar y el servidor al
## publicar): tipos conocidos, tamaños dentro de los límites de cada pieza, posiciones dentro del
## área, textos acotados y número de piezas, luces y mecanismos.

const FORMAT := 1
const MAX_OBJECTS := 800          # piezas por mapa
const MAX_LIGHTS := 24            # farolas con luz (coste por píxel en móvil)
const MAX_DYNAMIC := 60           # mecanismos (se mueven cada fotograma)
const MAX_CHECKPOINTS := 30
const HALF_AREA := 150.0          # el mapa cabe en 300 × 300 m
const MIN_Y := -10.0
const MAX_Y := 80.0
const MAX_NAME := 40
const MAX_DESC := 280
const MAX_TAGS := 6
const SKIES := ["dia", "tarde", "noche"]
const GROUNDS := ["arena_deck", "concrete", "grass", "sand", "asphalt", "plaza", "rubber"]

static func new_map(name: String, author: String) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {
		"v": FORMAT, "id": "loc_%d_%d" % [now, randi() % 100000], "name": name, "author": author,
		"desc": "", "tags": [], "diff": 2, "created": now, "updated": now,
		"env": {"sky": "dia", "ground": "arena_deck", "size": 60.0, "sea": true},
		"objs": [], "next": 1,
	}

## Pieza nueva del tipo t en la posición p (con los valores por defecto de la biblioteca)
static func make_obj(m: Dictionary, t: String, p: Vector3) -> Dictionary:
	var d := CreatorCatalog.info(t)
	var o := {"i": int(m.get("next", 1)), "t": t, "p": vec_arr(p), "r": [0.0, 0.0, 0.0],
		"s": vec_arr(d.size), "m": String(d.mat), "g": 0, "c": (d.get("cfg", {}) as Dictionary).duplicate(true)}
	m["next"] = int(m.get("next", 1)) + 1
	return o

static func vec_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]

static func arr_vec(a) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO

static func obj_pos(o: Dictionary) -> Vector3:
	return arr_vec(o.get("p"))

static func obj_size(o: Dictionary) -> Vector3:
	return arr_vec(o.get("s"))

static func obj_rot(o: Dictionary) -> Vector3:
	return arr_vec(o.get("r"))

static func obj_basis(o: Dictionary) -> Basis:
	var r := obj_rot(o)
	return Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)), EULER_ORDER_YXZ)

static func obj_xf(o: Dictionary) -> Transform3D:
	return Transform3D(obj_basis(o), obj_pos(o))

## Caja que ocupa la pieza en el mundo del mapa (para seleccionar, centrar y validar)
static func obj_world_aabb(o: Dictionary) -> AABB:
	var la := CreatorCatalog.local_aabb(String(o.t), obj_size(o), o.get("c", {}))
	var xf := obj_xf(o)
	var out := AABB(xf * la.position, Vector3.ZERO)
	for i in 8:
		out = out.expand(xf * (la.position + la.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1)))
	return out

## Ajusta el tamaño a los límites de la pieza (y respeta los ejes que no se pueden escalar)
static func clamp_size(t: String, s: Vector3) -> Vector3:
	var d := CreatorCatalog.info(t)
	var axes := String(d.get("axes", "xyz"))
	var def: Vector3 = d.size
	var mn: Vector3 = d.get("min", def)
	var mx: Vector3 = d.get("max", def)
	var out := s.clamp(mn, mx)
	if not "x" in axes:
		out.x = def.x
	if not "y" in axes:
		out.y = def.y
	if not "z" in axes:
		out.z = def.z
	return out

# ------------------------------------------------------------------ guardado

static func to_json(m: Dictionary) -> String:
	return JSON.stringify(m, "", false)

static func from_json(txt: String) -> Dictionary:
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return migrate(parsed)

## Versiones antiguas del formato → la actual (hoy solo hay la 1: rellena lo que falte)
static func migrate(m: Dictionary) -> Dictionary:
	if not m.has("v"):
		m["v"] = FORMAT
	if not m.has("env") or typeof(m.env) != TYPE_DICTIONARY:
		m["env"] = {}
	var env: Dictionary = m.env
	for k in ["sky", "ground", "size", "sea"]:
		if not env.has(k):
			env[k] = {"sky": "dia", "ground": "arena_deck", "size": 120.0, "sea": true}[k]
	if not m.has("objs") or typeof(m.objs) != TYPE_ARRAY:
		m["objs"] = []
	for k in ["name", "author", "desc", "id"]:
		if not m.has(k):
			m[k] = ""
	if not m.has("tags"):
		m["tags"] = []
	if not m.has("diff"):
		m["diff"] = 2
	var mx := 0
	for o in m.objs:
		if typeof(o) == TYPE_DICTIONARY:
			mx = maxi(mx, int(o.get("i", 0)))
			if not o.has("g"):
				o["g"] = 0
			if not o.has("c"):
				o["c"] = {}
			if not o.has("r"):
				o["r"] = [0.0, 0.0, 0.0]
	m["next"] = maxi(int(m.get("next", 1)), mx + 1)
	return m

# ------------------------------------------------------------------ validación

## Piezas que enciende un emisor (los números del JSON llegan con decimales)
static func outs(o: Dictionary) -> Array:
	var out: Array = []
	var raw = (o.get("c", {}) as Dictionary).get("out", [])
	if typeof(raw) == TYPE_ARRAY:
		for x in raw:
			out.append(int(x))
	return out

## Lo que pasa a una copia del mapa (lo demás es de cada proyecto)
const COPY_KEYS := ["desc", "tags", "diff", "env", "objs", "next", "kind", "rules"]

## Tipo de nivel
const KINDS := [["speed", "VELOCIDAD"], ["freestyle", "FREESTYLE"], ["tech", "TÉCNICO"], ["ninja", "NINJA"], ["wipeout", "WIPEOUT"], ["acro", "ACROBACIAS"], ["extreme", "EXTREMO"]]

static func kind_name(m: Dictionary) -> String:
	for e in KINDS:
		if e[0] == String(m.get("kind", "speed")):
			return String(e[1])
	return ""

## Condiciones para completar: time = segundos máximos (0 = sin límite), falls = caídas permitidas
## (-1 = todas), stars = hay que recoger todas las estrellas
static func rules(m: Dictionary) -> Dictionary:
	var r = m.get("rules", {})
	var d: Dictionary = r if typeof(r) == TYPE_DICTIONARY else {}
	return {"time": clampi(int(d.get("time", 0)), 0, 1800), "falls": clampi(int(d.get("falls", -1)), -1, 99), "stars": bool(d.get("stars", false))}

static func rules_text(m: Dictionary) -> String:
	var r := rules(m)
	var out: Array = []
	if int(r.time) > 0:
		out.append("LÍMITE %d:%02d" % [int(r.time) / 60, int(r.time) % 60])
	if int(r.falls) == 0:
		out.append("SIN CAÍDAS")
	elif int(r.falls) > 0:
		out.append("MÁX. %d CAÍDAS" % int(r.falls))
	if bool(r.stars):
		out.append("TODAS LAS ESTRELLAS")
	return "  ·  ".join(out)

## Lista de errores (vacía = mapa válido). strict: además exige salida (para publicar).
static func validate(m: Dictionary, strict := false) -> Array:
	var err: Array = []
	if int(m.get("v", 0)) < 1 or int(m.get("v", 0)) > FORMAT:
		err.append("versión de formato no compatible")
	if typeof(m.get("name")) != TYPE_STRING or String(m.name).strip_edges() == "" or String(m.name).length() > MAX_NAME:
		err.append("nombre vacío o demasiado largo")
	if typeof(m.get("desc", "")) != TYPE_STRING or String(m.get("desc", "")).length() > MAX_DESC:
		err.append("descripción demasiado larga")
	var tags = m.get("tags", [])
	if typeof(tags) != TYPE_ARRAY or tags.size() > MAX_TAGS:
		err.append("demasiadas etiquetas")
	var env = m.get("env")
	if typeof(env) != TYPE_DICTIONARY:
		err.append("entorno no válido")
	else:
		if not String(env.get("sky", "")) in SKIES:
			err.append("cielo no válido")
		if not String(env.get("ground", "")) in GROUNDS:
			err.append("suelo no válido")
		if float(env.get("size", 0)) < 20.0 or float(env.get("size", 0)) > HALF_AREA * 2.0:
			err.append("tamaño de suelo no válido")
	var objs = m.get("objs")
	if typeof(objs) != TYPE_ARRAY:
		err.append("lista de piezas no válida")
		return err
	if objs.size() > MAX_OBJECTS:
		err.append("demasiadas piezas (%d, máximo %d)" % [objs.size(), MAX_OBJECTS])
	var ids := {}
	var lights := 0
	var dyn := 0
	var starts := 0
	var finishes := 0
	var cps := 0
	for o in objs:
		if typeof(o) != TYPE_DICTIONARY:
			err.append("pieza no válida")
			continue
		var t := String(o.get("t", ""))
		var d := CreatorCatalog.info(t)
		if d.is_empty():
			err.append("pieza desconocida: %s" % t.left(20))
			continue
		var i := int(o.get("i", -1))
		if i <= 0 or ids.has(i):
			err.append("identificador de pieza repetido")
		ids[i] = true
		for k in ["p", "s", "r"]:
			var a = o.get(k)
			if typeof(a) != TYPE_ARRAY or a.size() != 3:
				err.append("datos de pieza incompletos")
				break
			for v in a:
				if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT or is_nan(float(v)) or is_inf(float(v)):
					err.append("número no válido en una pieza")
					break
		var p := obj_pos(o)
		if absf(p.x) > HALF_AREA or absf(p.z) > HALF_AREA or p.y < MIN_Y or p.y > MAX_Y:
			err.append("pieza fuera del área del mapa")
		var s := obj_size(o)
		var mn: Vector3 = d.get("min", d.size)
		var mx: Vector3 = d.get("max", d.size)
		if s.x < mn.x - 0.001 or s.y < mn.y - 0.001 or s.z < mn.z - 0.001 or s.x > mx.x + 0.001 or s.y > mx.y + 0.001 or s.z > mx.z + 0.001:
			err.append("tamaño fuera de límites: %s" % String(d.name))
		if not String(o.get("m", "")) in d.mats:
			err.append("material no permitido en %s" % String(d.name))
		if typeof(o.get("c", {})) != TYPE_DICTIONARY or JSON.stringify(o.get("c", {})).length() > 200:
			err.append("ajustes de pieza no válidos")
		elif d.has("dyn"):
			for f in CreatorCatalog.CFG_FIELDS.get(String(d.dyn), []):
				var v := float(o.c.get(f[0], f[3]))
				if v < float(f[3]) - 0.001 or v > float(f[4]) + 0.001:
					err.append("ajuste fuera de límites en %s" % String(d.name))
			for ch in CreatorParts.CHOICES.get(String(d.dyn), []):
				var ok := not (o.c as Dictionary).has(ch[0])
				for opt in ch[2]:
					ok = ok or str(opt[0]) == str(o.c.get(ch[0])) or (typeof(opt[0]) == TYPE_INT and str(float(opt[0])) == str(o.c.get(ch[0])))
				if not ok:
					err.append("ajuste no válido en %s" % String(d.name))
		if typeof(o.get("c", {})) == TYPE_DICTIONARY and (o.get("c", {}) as Dictionary).has("out") and (typeof(o.c.out) != TYPE_ARRAY or (o.c.out as Array).size() > CreatorParts.MAX_OUT):
			err.append("conexiones no válidas en %s" % String(d.name))
		if d.get("light", false):
			lights += 1
		if d.has("dyn"):
			dyn += 1
		match String(d.get("fn", "")):
			"start": starts += 1
			"finish": finishes += 1
			"cp": cps += 1
	if lights > MAX_LIGHTS:
		err.append("demasiadas farolas (%d, máximo %d)" % [lights, MAX_LIGHTS])
	if dyn > MAX_DYNAMIC:
		err.append("demasiados mecanismos (%d, máximo %d)" % [dyn, MAX_DYNAMIC])
	if cps > MAX_CHECKPOINTS:
		err.append("demasiados checkpoints")
	if starts > 1:
		err.append("solo puede haber una salida")
	if finishes > 1:
		err.append("solo puede haber una meta")
	if strict:
		if starts == 0:
			err.append("falta la salida")
		if finishes == 0:
			err.append("falta la meta")
		if bool(rules(m).stars) and int(stats(m).stars) == 0:
			err.append("la meta pide estrellas y no hay ninguna")
	return err

## Resumen para las fichas (piezas, mecanismos, checkpoints, si es un circuito con meta)
static func stats(m: Dictionary) -> Dictionary:
	var out := {"objs": 0, "dyn": 0, "cps": 0, "stars": 0, "start": false, "finish": false, "lights": 0}
	for o in m.get("objs", []):
		var d := CreatorCatalog.info(String(o.get("t", "")))
		out.objs += 1
		if d.has("dyn"):
			out.dyn += 1
		if String(o.get("t", "")) == "gem":
			out.stars += 1
		if d.get("light", false):
			out.lights += 1
		match String(d.get("fn", "")):
			"start": out.start = true
			"finish": out.finish = true
			"cp": out.cps += 1
	return out
