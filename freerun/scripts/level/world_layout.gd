class_name WorldLayout
extends RefCounted
## DISTRIBUCIÓN DE LA ISLA. Los distritos del antiguo bloque norte se construyen con sus
## coordenadas de diseño y se colocan UNO A UNO alrededor de la rotonda de la Corona, separados
## por calles, prados y colinas (no como una franja ni como un bloque rectangular):
##   · Origins (con la playa oeste y el muelle largo) en la costa oeste.
##   · Neon al noroeste de la Corona; Skyline al suroeste, girado para mirar a la avenida.
##   · La Academia al norte de la Corona y el Punto de Encuentro al sur.
##   · El cabo del faro en la punta noroeste.
## El bloque sur (Urban City, polígono y puerto, residencial, azoteas, parque, cascadas y costa
## mediterránea) se queda donde está y forma la mitad este de la isla.
##
## Lo que se construye con z de diseño < CUT_Z mientras `active` está encendido se transforma con
## la región que lo contiene (mallas y colisiones al crearse, en WorldKit; datos del nivel al
## acabar la ciudad). Lo que no cae en ninguna región (las explanadas vacías del norte) no se
## construye. La costa, el terreno y las carreteras van después, ya en coordenadas finales.

const CUT_Z := -190.0
const CENTER := Vector3(-212.0, 0.0, 0.0)       # rotonda de la Corona: centro de la isla
const CROWN_R := 14.0

## [nombre, rectángulo de diseño (x0, z0, x1, z1), giro en grados, centro final (x, z)]
const REGIONS := [
	["origins", [-262.0, -425.0, -85.0, -190.0], 0.0, Vector2(-463.5, 0.0)],
	["neon", [-85.0, -425.0, 5.0, -190.0], 0.0, Vector2(-300.0, -137.5)],
	["skyline", [5.0, -425.0, 100.5, -190.0], 180.0, Vector2(-302.25, 137.5)],
	["academy", [-141.0, -508.0, -81.0, -425.0], 0.0, Vector2(-208.0, -126.5)],
	["meeting", [-55.0, -495.0, -5.0, -445.0], 0.0, Vector2(-212.0, 92.0)],
	["cape", [-215.0, -560.0, -158.0, -508.0], 0.0, Vector2(-428.5, -206.0)],
]

static var active := false
static var _xf: Array = []          # Transform3D por región
static var _dst: Array = []         # Rect2 final (x, z) por región

static func _init_regions() -> void:
	if not _xf.is_empty():
		return
	for r in REGIONS:
		var s: Array = r[1]
		var c := Vector3((s[0] + s[2]) * 0.5, 0.0, (s[1] + s[3]) * 0.5)
		var d: Vector2 = r[3]
		var b := Basis(Vector3.UP, deg_to_rad(r[2]))
		var t := Transform3D(b, Vector3(d.x, 0.0, d.y)) * Transform3D(Basis(), -c)
		_xf.append(t)
		var hx: float = (s[2] - s[0]) * 0.5
		var hz: float = (s[3] - s[1]) * 0.5
		if absf(fmod(r[2], 180.0)) > 1.0:
			var tmp: float = hx
			hx = hz
			hz = tmp
		_dst.append(Rect2(d.x - hx, d.y - hz, hx * 2.0, hz * 2.0))

## Región de un punto de diseño: índice, -1 = bloque sur (no se mueve), -2 = se descarta.
static func region_of(p: Vector3) -> int:
	if p.z >= CUT_Z:
		return -1
	_init_regions()
	for i in REGIONS.size():
		var s: Array = REGIONS[i][1]
		if p.x >= s[0] and p.x < s[2] and p.z >= s[1] and p.z < s[3]:
			return i
	return -2

## Transformación de una pieza construida en `p` (identidad en el bloque sur); `null` si se descarta.
static func piece_xf(p: Vector3) -> Variant:
	if not active:
		return Transform3D.IDENTITY
	var i := region_of(p)
	if i == -1:
		return Transform3D.IDENTITY
	if i == -2:
		return null
	return _xf[i]

static func xf_at(p: Vector3) -> Transform3D:
	var i := region_of(p)
	return _xf[i] if i >= 0 else Transform3D.IDENTITY

## Posición final de un punto de diseño (sin depender de `active`).
static func to_final(p: Vector3) -> Vector3:
	return xf_at(p) * p

## Aparición [posición, dirección] de un punto de diseño (la dirección gira con el distrito).
static func spawn(p: Vector3, dir: Vector3) -> Array:
	var t := xf_at(p)
	return [t * p, (t.basis * dir).normalized()]

## Rectángulos finales de los distritos colocados (para el terreno y la costa).
static func placed_rects() -> Array:
	_init_regions()
	return _dst.duplicate()

static func placed_rect(name: String) -> Rect2:
	_init_regions()
	for i in REGIONS.size():
		if REGIONS[i][0] == name:
			return _dst[i]
	return Rect2()

## Coordenadas de diseño de un punto del mundo final (para saber en qué distrito está).
static func design(p: Vector3) -> Vector3:
	_init_regions()
	for i in REGIONS.size():
		if _dst[i].has_point(Vector2(p.x, p.z)):
			return _xf[i].affine_inverse() * p
	return p

## Pasada única sobre los datos del nivel construidos en coordenadas de diseño.
static func move_data(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR3:
			return to_final(v)
		TYPE_AABB:
			var a: AABB = v
			return xf_at(a.get_center()) * a
		TYPE_RECT2:
			var r: Rect2 = v
			var a := AABB(Vector3(r.position.x, 0.0, r.position.y), Vector3(r.size.x, 0.0, r.size.y))
			a = xf_at(a.get_center()) * a
			return Rect2(a.position.x, a.position.z, a.size.x, a.size.z)
		TYPE_TRANSFORM3D:
			var t: Transform3D = v
			return xf_at(t.origin) * t
		TYPE_ARRAY:
			var arr: Array = v
			for i in arr.size():
				arr[i] = move_data(arr[i])
			return arr
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for k in d.keys():
				d[k] = move_data(d[k])
			return d
	return v
