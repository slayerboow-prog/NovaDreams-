class_name CiudadObra
extends RefCounted
## Constructor del casco antiguo: junta por trozo y material todo lo que se le da (cajas, cuñas de tejado, cilindros)
## y pone la colisión sin un nodo por pieza (en móvil, miles de nodos pesan más que las propias mallas).

const TROZO := 28.0
const T := "res://assets/ruinas/tex/"
## material: [textura, tinte, gris, repeticiones/m, relieve, revoco caído, mojado, rugosidad, metal, veta vertical]
const MAT := {
	"revoco": ["plaster", Vector3(1.0, 1.0, 1.0), 0.85, 0.30, 0.7, 0.40, 0.0, 1.0, 0.0, 0.0, 0.25],
	"ladrillo": ["brick", Vector3(0.95, 0.72, 0.60), 0.2, 0.42, 1.1, 0.0, 0.0, 1.0, 0.0, 0.0, 0.00],
	"piedra": ["trim", Vector3(0.92, 0.88, 0.80), 0.6, 0.42, 0.55, 0.0, 0.0, 0.95, 0.0, 0.0, 0.62],
	"mamposteria": ["rubble", Vector3(0.80, 0.77, 0.72), 0.6, 0.34, 1.3, 0.0, 0.0, 1.0, 0.0, 0.0, 0.15],
	"teja": ["roof", Vector3(1.15, 0.74, 0.58), 0.25, 0.45, 1.0, 0.0, 0.0, 0.85, 0.0, 0.0, 0.00],
	"suelo": ["brick", Vector3(0.52, 0.56, 0.62), 0.9, 0.62, 1.3, 0.0, 1.0, 0.9, 0.0, 0.0, 0.00],
	"losa": ["trim", Vector3(0.62, 0.64, 0.68), 0.8, 0.30, 0.45, 0.0, 0.7, 0.9, 0.0, 0.0, 0.60],
	"madera": ["wood", Vector3(0.86, 0.68, 0.54), 0.3, 0.55, 1.1, 0.0, 0.0, 0.9, 0.0, 0.0, 0.00],
	"madera_v": ["wood", Vector3(0.86, 0.68, 0.54), 0.3, 0.55, 1.1, 0.0, 0.0, 0.9, 0.0, 1.0, 0.00],
	"pintada": ["wood", Vector3(1.0, 1.0, 1.0), 0.95, 0.60, 0.8, 0.0, 0.0, 0.8, 0.0, 1.0, 0.50],
	"hierro": ["wood", Vector3(0.10, 0.11, 0.125), 0.95, 0.6, 0.4, 0.0, 0.0, 0.55, 0.55, 0.0, 0.00],
	"tela": ["plaster", Vector3(1.0, 1.0, 1.0), 0.95, 0.9, 0.35, 0.0, 0.0, 1.0, 0.0, 0.0, 0.85],
}
const LUZ := {
	"cristal": [0, Color(1, 1, 1), 1.15], "neon_c": [1, Color(0.10, 0.85, 1.0), 1.7], "neon_r": [1, Color(1.0, 0.13, 0.08), 1.8],
	"neon_n": [1, Color(1.0, 0.48, 0.06), 1.7], "tubo_c": [2, Color(0.25, 0.85, 1.0), 1.5], "tubo_r": [2, Color(1.0, 0.16, 0.08), 1.6],
	"tubo_a": [2, Color(1.0, 0.56, 0.20), 1.35], "torre": [3, Color(0.2, 0.75, 1.0), 0.8], "valla_c": [4, Color(0.10, 0.75, 1.0), 1.2], "valla_r": [4, Color(1.0, 0.14, 0.08), 1.3], "valla_n": [4, Color(1.0, 0.45, 0.06), 1.2],
}
const DETALLE := {"cristal": 75.0, "pintada": 62.0, "hierro": 62.0, "madera_v": 70.0, "tela": 90.0, "madera": 90.0}
const SIN_SOMBRA := ["pintada", "hierro", "madera_v", "valla_c", "valla_r", "valla_n", "neon_c", "neon_r", "neon_n", "suelo", "losa", "cristal", "torre", "tubo_c", "tubo_r", "tubo_a"]
static var _mats := {}

var raiz: Node3D
var _m := {}
var _cuerpos := {}
var cajas := 0
var formas := 0

func _init(padre: Node3D) -> void:
	raiz = Node3D.new()
	raiz.name = "Obra"
	padre.add_child(raiz)

## Al salir de la ciudad sus texturas se van de la memoria
static func suelta() -> void:
	_mats.clear()

static func material(n: String) -> ShaderMaterial:
	if _mats.has(n):
		return _mats[n]
	var m := ShaderMaterial.new()
	if LUZ.has(n):
		m.shader = load("res://shaders/ciudad/luz.gdshader")
		m.set_shader_parameter("tipo", LUZ[n][0])
		m.set_shader_parameter("color", LUZ[n][1])
		m.set_shader_parameter("fuerza", LUZ[n][2])
	else:
		var d: Array = MAT[n]
		m.shader = load("res://shaders/ciudad/obra.gdshader")
		m.set_shader_parameter("ta", load(T + d[0] + "_c.jpg"))
		m.set_shader_parameter("na", load(T + d[0] + "_n.png"))
		m.set_shader_parameter("tb", load(T + "brick_c.jpg"))
		m.set_shader_parameter("ruido", load(T + "ruido.png"))
		var k := ["tinte", "gris", "escala", "bump", "descon", "mojado", "rugo", "metal", "gira", "suave"]
		for i in k.size():
			m.set_shader_parameter(k[i], d[i + 1])
	_mats[n] = m
	return m

## Lo menudo (lamas, herrajes, junquillos) va en trozos pequeños que solo se dibujan de cerca
const TROZO_FINO := 14.0
const FINO := 0.30
func _g(p: Vector3, mat: String, fino := false) -> Array:
	var l := TROZO_FINO if fino else TROZO
	var k := [Vector2i(floori(p.x / l), floori(p.z / l)), mat, fino]
	if not _m.has(k):
		_m[k] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	return _m[k]

func forma(p: Vector3, sh: Shape3D, xf: Transform3D, trepa := true) -> void:
	var k := [Vector2i(floori(p.x / TROZO), floori(p.z / TROZO)), trepa]
	if not _cuerpos.has(k):
		var b := StaticBody3D.new()
		b.collision_layer = 1
		b.collision_mask = 0
		if not trepa:
			b.add_to_group("sin_trepar")
		raiz.add_child(b)
		_cuerpos[k] = b
	var b: StaticBody3D = _cuerpos[k]
	var o := b.create_shape_owner(b)
	b.shape_owner_set_transform(o, xf)
	b.shape_owner_add_shape(o, sh)
	formas += 1

static var _cache := {}
static func _box(t: Vector3) -> BoxShape3D:
	var k := t.snapped(Vector3.ONE * 0.001)
	if not _cache.has(k):
		var s := BoxShape3D.new()
		s.size = t
		_cache[k] = s
	return _cache[k]

## Caja: centro, tamaño, material, si choca, tono (color del vértice) y orientación
func caja(p: Vector3, t: Vector3, mat: String, choca := true, tono := Color.WHITE, b := Basis(), tapada := Vector3.ZERO) -> void:
	var medio := t.x + t.y + t.z - maxf(t.x, maxf(t.y, t.z)) - minf(t.x, minf(t.y, t.z))
	var a := _g(p, mat, not choca and medio < FINO and not LUZ.has(mat))
	var h := t * 0.5
	for e in 3:
		var u := Vector3.ZERO; u[(e + 1) % 3] = h[(e + 1) % 3]
		var w := Vector3.ZERO; w[(e + 2) % 3] = h[(e + 2) % 3]
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[e] = s
			if tapada != Vector3.ZERO and n.dot(tapada) > 0.9:
				continue                             # la cara pegada a la pared no se ve
			var c := n * h
			var i0: int = a[0].size()
			var bn := b * n
			for q: Vector3 in [c - u - w, c + u - w, c + u + w, c - u + w]:
				a[0].append(p + b * q); a[1].append(bn); a[2].append(tono)
			if s > 0.0:
				a[3].append_array(PackedInt32Array([i0, i0 + 2, i0 + 1, i0, i0 + 3, i0 + 2]))
			else:
				a[3].append_array(PackedInt32Array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3]))
	cajas += 1
	if choca:
		forma(p, _box(t), Transform3D(b, p))

## Caja por esquinas
func b(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: String, choca := true, tono := Color.WHITE) -> void:
	caja(Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)), mat, choca, tono)

func tri(p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, mat: String, tono := Color.WHITE) -> void:
	var a := _g(p0, mat)
	var i0: int = a[0].size()
	if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
		var x := p1; p1 = p2; p2 = x
	for q: Vector3 in [p0, p1, p2]:
		a[0].append(q); a[1].append(n); a[2].append(tono)
	a[3].append_array(PackedInt32Array([i0, i0 + 1, i0 + 2]))

func cil(p: Vector3, r: float, h: float, mat: String, choca := true, bs := Basis(), seg := 10, r2 := -1.0, tono := Color.WHITE) -> void:
	if r2 < 0.0: r2 = r
	var a := _g(p, mat, not choca and minf(maxf(r, r2) * 2.0, h) < FINO and maxf(r, r2) < 0.25 and h < 1.0)
	var i0: int = a[0].size()
	for i in seg + 1:
		var an := TAU * i / seg
		var d := Vector3(cos(an), 0, sin(an))
		for s: float in [-1.0, 1.0]:
			a[0].append(p + bs * (d * (r if s < 0 else r2) + Vector3(0, s * h * 0.5, 0)))
			a[1].append((bs * d).normalized()); a[2].append(tono)
	for i in seg:
		var k := i0 + i * 2
		a[3].append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))
	for s: float in [-1.0, 1.0]:
		var c: int = a[0].size()
		a[0].append(p + bs * Vector3(0, s * h * 0.5, 0)); a[1].append(bs * Vector3(0, s, 0)); a[2].append(tono)
		for i in seg + 1:
			var an := TAU * i / seg
			a[0].append(p + bs * Vector3(cos(an) * (r if s < 0 else r2), s * h * 0.5, sin(an) * (r if s < 0 else r2)))
			a[1].append(bs * Vector3(0, s, 0)); a[2].append(tono)
		for i in seg:
			a[3].append_array(PackedInt32Array([c, c + 1 + i, c + 2 + i] if s > 0 else [c, c + 2 + i, c + 1 + i]))
	if choca:
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r, r2); sh.height = h
		forma(p, sh, Transform3D(bs, p))

## Barra entre dos puntos (fina: el atleta se cuelga y se balancea). La colisión es cuadrada para que la mano la encuentre siempre.
func barra(p: Vector3, q: Vector3, r: float, mat := "hierro", choca := true) -> void:
	var d := q - p
	var bs := Basis(Quaternion(Vector3.UP, d.normalized())) if absf(d.normalized().dot(Vector3.UP)) < 0.999 else Basis()
	cil((p + q) * 0.5, r, d.length(), mat, false, bs, 7)
	if choca:
		var x := d.normalized()
		var z := x.cross(Vector3.UP).normalized() if absf(x.y) < 0.99 else Vector3.RIGHT
		forma((p + q) * 0.5, _box(Vector3(d.length(), r * 2.0, r * 2.0)), Transform3D(Basis(x, z.cross(x).normalized(), z), (p + q) * 0.5))

func acaba() -> int:
	var tris := 0
	for k in _m:
		var a: Array = _m[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[0]; arr[Mesh.ARRAY_NORMAL] = a[1]; arr[Mesh.ARRAY_COLOR] = a[2]; arr[Mesh.ARRAY_INDEX] = a[3]
		var me := ArrayMesh.new()
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.name = "%s_%d_%d%s" % [k[1], k[0].x, k[0].y, "_fino" if k[2] else ""]
		mi.material_override = material(k[1])
		if k[1] in SIN_SOMBRA or k[2]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k[2]:
			mi.visibility_range_end = 32.0 if Settings.is_mobile() else 50.0
		elif DETALLE.has(k[1]):                       # lo menudo se deja de dibujar a lo lejos (la bruma lo tapa)
			mi.visibility_range_end = DETALLE[k[1]] * (0.7 if Settings.is_mobile() else 1.0)
		raiz.add_child(mi)
		tris += a[3].size() / 3
	_m.clear()
	return tris
