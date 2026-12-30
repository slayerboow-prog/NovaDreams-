class_name DimObra
extends CiudadObra
## Constructor de los mundos del salto entre universos. Es el de El Casco (cajas, cilindros y colisión sin un nodo por pieza),
## con los materiales de cada mundo y piezas grandes: rocas, columnas colosales y escaleras.

const TEX := "res://assets/ruinas/tex/"
const RUIDO := "res://assets/ruinas/tex/ruido.png"
## material: [textura, tinte, gris, repeticiones/m, relieve, revoco caído, mojado, rugosidad, metal, veta vertical, suave]
const OBRA := {
	"piedra": ["plaster", Vector3(1.04, 0.90, 0.72), 0.60, 0.11, 0.9, 0.0, 0.0, 0.92, 0.0, 0.0, 0.30],
	"titan": ["plaster", Vector3(0.62, 0.70, 0.84), 0.92, 0.07, 1.1, 0.0, 0.0, 0.78, 0.0, 0.0, 0.20],
	"sillar": ["rubble", Vector3(0.96, 0.80, 0.62), 0.50, 0.16, 1.3, 0.0, 0.0, 1.0, 0.0, 0.0, 0.15],
	"roca": ["m_cliff", Vector3(0.84, 0.70, 0.58), 0.45, 0.055, 1.5, 0.0, 0.0, 1.0, 0.0, 0.0, 0.10],
	"losa": ["plaster", Vector3(0.86, 0.74, 0.60), 0.65, 0.16, 0.8, 0.0, 0.0, 0.80, 0.0, 0.0, 0.30],
	"basalto": ["m_cliff", Vector3(0.20, 0.21, 0.27), 0.90, 0.08, 1.3, 0.0, 0.0, 0.80, 0.0, 0.0, 0.10],
	"oro": ["trim", Vector3(1.10, 0.74, 0.26), 0.95, 0.40, 0.45, 0.0, 0.0, 0.30, 0.9, 0.0, 0.70],
	"revoco": ["plaster", Vector3(1.0, 1.0, 1.0), 0.85, 0.30, 0.7, 0.22, 0.0, 1.0, 0.0, 0.0, 0.25],
	"ladrillo": ["brick", Vector3(0.95, 0.72, 0.60), 0.20, 0.42, 1.1, 0.0, 0.0, 1.0, 0.0, 0.0, 0.00],
	"madera": ["wood", Vector3(0.86, 0.66, 0.50), 0.30, 0.55, 1.0, 0.0, 0.0, 0.70, 0.0, 0.0, 0.00],
	"pintada": ["wood", Vector3(1.0, 1.0, 1.0), 0.95, 0.60, 0.7, 0.0, 0.0, 0.70, 0.0, 1.0, 0.50],
	"tela": ["plaster", Vector3(1.0, 1.0, 1.0), 0.95, 0.90, 0.35, 0.0, 0.0, 1.0, 0.0, 0.0, 0.85],
	"hierro": ["wood", Vector3(0.10, 0.11, 0.125), 0.95, 0.60, 0.4, 0.0, 0.0, 0.50, 0.6, 0.0, 0.00],
	# la ciudad de verdad (fotos CC0 de ambientCG): terrado de adoquín mojado, fachada pintada, medianera desconchada, chapa…
	"teja": ["teja", Vector3(1.0, 0.92, 0.86), 0.10, 0.42, 1.2, 0.0, 0.55, 0.62, 0.0, 0.0, 0.10],
	"fachada": ["fachada", Vector3(1.0, 1.0, 1.0), 0.20, 0.30, 0.9, 0.0, 0.0, 0.95, 0.0, 0.0, 0.20],
	"medianera": ["medianera", Vector3(1.0, 1.0, 1.0), 0.10, 0.20, 1.2, 0.0, 0.0, 1.0, 0.0, 0.0, 0.05],
	"chapa": ["chapa", Vector3(0.80, 0.84, 0.90), 0.40, 0.55, 1.8, 0.0, 0.25, 0.42, 0.75, 0.0, 0.00],
	"hormigon": ["hormigon", Vector3(0.92, 0.92, 0.92), 0.50, 0.28, 0.9, 0.0, 0.50, 0.70, 0.0, 0.0, 0.15],
	"asfalto": ["asfalto", Vector3(0.80, 0.80, 0.86), 0.40, 0.30, 1.0, 0.0, 0.75, 0.50, 0.0, 0.0, 0.10],
	"metalp": ["metalp", Vector3(0.75, 0.78, 0.84), 0.50, 0.70, 0.6, 0.0, 0.20, 0.38, 0.85, 0.0, 0.20],
}
const HIELO := {"hielo": 0.12, "glaciar": 0.55, "nieve": 1.0}
const SIN_SOMBRA_D := ["luz", "signo", "baldosa", "nieve"]
static var _dm := {}

static func mat(n: String) -> ShaderMaterial:
	if _dm.has(n):
		return _dm[n]
	var m := ShaderMaterial.new()
	if OBRA.has(n):
		var d: Array = OBRA[n]
		m.shader = load("res://shaders/ciudad/obra.gdshader")
		m.set_shader_parameter("ta", load(TEX + d[0] + "_c.jpg"))
		m.set_shader_parameter("na", load(TEX + d[0] + "_n.png"))
		m.set_shader_parameter("tb", load(TEX + "brick_c.jpg"))
		m.set_shader_parameter("ruido", load(TEX + "ruido.png"))
		var k := ["tinte", "gris", "escala", "bump", "descon", "mojado", "rugo", "metal", "gira", "suave"]
		for i in k.size():
			m.set_shader_parameter(k[i], d[i + 1])
	elif HIELO.has(n):
		m.shader = load("res://shaders/salto/hielo.gdshader")
		m.set_shader_parameter("ruido", load(RUIDO))
		m.set_shader_parameter("nieve", HIELO[n])
	elif n == "amatista":                         # cristal violeta de El Entre: el mismo sombreado del hielo, con otro color
		m.shader = load("res://shaders/salto/hielo.gdshader")
		m.set_shader_parameter("ruido", load(RUIDO))
		m.set_shader_parameter("hondo", Vector3(0.10, 0.03, 0.26))
		m.set_shader_parameter("claro", Vector3(0.72, 0.45, 1.0))
	elif n == "pared":
		m.shader = load("res://shaders/salto/pintura.gdshader")
		m.set_shader_parameter("ruido", load(RUIDO))
	elif n == "baldosa":
		m.shader = load("res://shaders/salto/baldosa.gdshader")
		m.set_shader_parameter("ruido", load(RUIDO))
	else:
		m.shader = load("res://shaders/salto/luz.gdshader")
		m.set_shader_parameter("pulso", 1.0 if n == "signo" else 0.0)
	_dm[n] = m
	return m

static func suelta_todo() -> void:
	_dm.clear()
	_mota = null

static var _mota: GradientTexture2D
## Punto de luz redondo y difuminado, para chispas y copos
static func mota() -> GradientTexture2D:
	if _mota == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		_mota = GradientTexture2D.new()
		_mota.gradient = g
		_mota.fill = GradientTexture2D.FILL_RADIAL
		_mota.fill_from = Vector2(0.5, 0.5)
		_mota.fill_to = Vector2(1.0, 0.5)
		_mota.width = 32; _mota.height = 32
	return _mota

## Color que brilla: la fuerza va en el alfa
static func brillo(c: Color, f := 1.0) -> Color:
	return Color(c.r, c.g, c.b, f * 0.25)

func cuad(a: Vector3, b2: Vector3, c: Vector3, d: Vector3, n: Vector3, m: String, tono := Color.WHITE) -> void:
	tri(a, b2, c, n, m, tono)
	tri(a, c, d, n, m, tono)

## Roca: cubo redondeado y roto, con la cara de arriba plana para poder pisarla. La colisión es su caja.
func roca(c: Vector3, t: Vector3, m := "roca", sem := 0.0, choca := true, tono := Color.WHITE, n := 4) -> void:
	var h := t * 0.5
	for e in 3:
		for s: float in [-1.0, 1.0]:
			var nr := Vector3.ZERO; nr[e] = s
			var u := Vector3.ZERO; u[(e + 1) % 3] = 1.0
			var v := Vector3.ZERO; v[(e + 2) % 3] = 1.0
			var g := []
			for j in n + 1:
				for i in n + 1:
					var q := nr + u * (2.0 * i / n - 1.0) + v * (2.0 * j / n - 1.0)
					var arriba := q.y > 0.999
					q = q.lerp(q.normalized() * 1.22, 0.30)
					q *= 1.0 + (WorldKit._snoise(q * 1.9 + Vector3.ONE * sem, sem) - 0.5) * 0.36
					q.x *= 1.0 + (WorldKit._snoise(q * 4.3, sem + 7.0) - 0.5) * 0.14
					if arriba: q.y = 1.0
					elif q.y > 1.0: q.y = 1.0
					g.append(c + q * h)
			for j in n:
				for i in n:
					var k := j * (n + 1) + i
					for w in [[k, k + 1, k + n + 2], [k, k + n + 2, k + n + 1]]:
						var p0: Vector3 = g[w[0]]; var p1: Vector3 = g[w[1]]; var p2: Vector3 = g[w[2]]
						var fn := (p1 - p0).cross(p2 - p0)
						if fn.length() < 1e-6: continue
						fn = fn.normalized()
						if fn.dot((p0 + p1 + p2) / 3.0 - c) < 0.0: fn = -fn
						tri(p0, p1, p2, fn, m, tono * (0.86 + 0.14 * clampf(fn.y + 0.5, 0.0, 1.0)))
	if choca:
		var sz := Vector3(t.x * 0.86, t.y, t.z * 0.86)
		forma(c, CiudadObra._box(sz), Transform3D(Basis(), c))

## Cilindro (el de la obra de la ciudad saca las paredes mirando hacia dentro: aquí miran hacia fuera)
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
		a[3].append_array(PackedInt32Array([k, k + 2, k + 1, k + 1, k + 2, k + 3]))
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

## Columna colosal por tambores, cada uno algo movido; `entera`: con capitel. Devuelve la altura a la que acaba.
func columna(pie: Vector3, r: float, alto: float, m := "piedra", sem := 0, entera := true, tono := Color.WHITE) -> float:
	var rr := RandomNumberGenerator.new(); rr.seed = sem
	b(pie.x - r * 1.35, pie.y, pie.z - r * 1.35, pie.x + r * 1.35, pie.y + r * 0.5, pie.z + r * 1.35, m, false, tono * 0.92)
	cil(pie + Vector3.UP * r * 0.68, r * 1.2, r * 0.36, m, false, Basis(), 18, r * 1.06, tono)
	var y := r * 0.86
	while y < alto - 0.01:
		var hd := minf(r * rr.randf_range(1.5, 2.2), alto - y)
		var k := 1.0 - 0.14 * y / maxf(alto, 1.0)
		var k2 := 1.0 - 0.14 * (y + hd) / maxf(alto, 1.0)
		var d := Vector3(rr.randf_range(-1, 1), 0, rr.randf_range(-1, 1)) * r * 0.035
		cil(pie + d + Vector3.UP * (y + hd * 0.5), r * k, hd - 0.05, m, false, Basis(Vector3.UP, rr.randf() * TAU), 16, r * k2, tono * rr.randf_range(0.88, 1.04))
		y += hd
	if entera:
		cil(pie + Vector3.UP * (y + r * 0.3), r * 0.88, r * 0.6, m, false, Basis(), 18, r * 1.3, tono)
		b(pie.x - r * 1.45, pie.y + y + r * 0.6, pie.z - r * 1.45, pie.x + r * 1.45, pie.y + y + r * 0.95, pie.z + r * 1.45, m, false, tono)
		y += r * 0.95
	var sh := CylinderShape3D.new(); sh.radius = r; sh.height = y
	forma(pie, sh, Transform3D(Basis(), pie + Vector3.UP * y * 0.5))
	return pie.y + y

## Escalera de `a` hacia `d` (horizontal): peldaños que se ven y una rampa por debajo para subirla corriendo
func escalera(a: Vector3, d: Vector3, largo: float, sube: float, ancho: float, m := "piedra") -> void:
	var n := maxi(int(round(sube / 0.22)), 1)
	var l := Vector3(-d.z, 0, d.x).abs()
	for i in n:
		var hh := sube * (i + 1) / n
		caja(a + d * largo * (i + 0.5) / n + Vector3.UP * hh * 0.5, d.abs() * (largo / n) + l * ancho + Vector3.UP * hh, m, false)
	var sl := sqrt(largo * largo + sube * sube)
	var f := (d * largo + Vector3.UP * sube).normalized()           # por donde sube la rampa
	var der := d.cross(Vector3.UP).normalized()
	var arr := der.cross(f).normalized()
	var c := a + d * largo * 0.5 + Vector3.UP * sube * 0.5 - arr * 0.12
	forma(c, CiudadObra._box(Vector3(ancho, 0.24, sl)), Transform3D(Basis(der, arr, -f), c))

func acaba() -> int:
	var tris := 0
	for k: Array in _m:
		var a: Array = _m[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = a[0]; arr[Mesh.ARRAY_NORMAL] = a[1]; arr[Mesh.ARRAY_COLOR] = a[2]; arr[Mesh.ARRAY_INDEX] = a[3]
		var me := ArrayMesh.new()
		me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = me
		mi.name = "%s_%d_%d%s" % [k[1], k[0].x, k[0].y, "_fino" if k[2] else ""]
		mi.material_override = mat(k[1])
		if k[1] in SIN_SOMBRA_D or k[2]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k[2]:
			mi.visibility_range_end = 45.0 if Settings.is_mobile() else 70.0
		raiz.add_child(mi)
		tris += a[3].size() / 3
	_m.clear()
	return tris
