class_name RuinsKit
extends CreatorKit3D
## ORIGINS · constructor de las Ruinas Olvidadas. Mismas primitivas y colisión que el resto del juego
## con la piedra propia de la región (shaders/ruins.gdshader) y piezas de arquitectura: columnas con
## basa y capitel, arcos de dovelas, gradas, frisos y obeliscos.
## Un material acabado en «~» usa las coordenadas de la pieza (para lo que se mueve o gira).

const SH := preload("res://shaders/ruins.gdshader")
## material -> [tipo, color, color 2, alto de hilada, musgo, rugosidad, metal, brillo de los glifos]
const RU := {
	"ru_wall": [0, Color(0.8, 0.62, 0.41), Color(0.63, 0.45, 0.29), 0.6, 0.35, 0.92, 0.0, 0.0],
	"ru_big": [0, Color(0.76, 0.58, 0.38), Color(0.58, 0.42, 0.28), 1.2, 0.4, 0.94, 0.0, 0.0],
	"ru_dark": [0, Color(0.5, 0.39, 0.28), Color(0.37, 0.28, 0.21), 0.6, 0.5, 0.95, 0.0, 0.0],
	"ru_floor": [0, Color(0.74, 0.6, 0.43), Color(0.6, 0.47, 0.33), 1.2, 0.3, 0.86, 0.0, 0.0],
	"ru_red": [3, Color(0.78, 0.6, 0.41), Color(0.6, 0.44, 0.3), 0.6, 0.15, 0.9, 0.0, 0.0],
	"ru_stone": [1, Color(0.84, 0.68, 0.47), Color(0.68, 0.51, 0.34), 0.6, 0.25, 0.9, 0.0, 0.0],
	"ru_vieja": [1, Color(0.80, 0.60, 0.40), Color(0.62, 0.44, 0.29), 0.6, 0.12, 0.95, 0.0, 0.0],
	"ru_gold": [1, Color(1.0, 0.72, 0.24), Color(0.78, 0.5, 0.12), 0.6, 0.0, 0.38, 0.75, 0.0],
	"ru_bronze": [1, Color(0.42, 0.3, 0.17), Color(0.22, 0.32, 0.27), 0.6, 0.0, 0.5, 0.7, 0.0],
	"ru_panel": [1, Color(0.66, 0.43, 0.2), Color(0.42, 0.31, 0.17), 0.6, 0.0, 0.52, 0.3, 0.0],
	"ru_roce": [1, Color(0.86, 0.6, 0.3), Color(0.72, 0.48, 0.23), 0.6, 0.0, 0.4, 0.35, 0.0],
	"ru_glyph": [2, Color(0.72, 0.55, 0.37), Color(0.58, 0.42, 0.28), 1.0, 0.1, 0.9, 0.0, 0.0],
	"ru_glyph_on": [2, Color(0.6, 0.47, 0.34), Color(0.46, 0.35, 0.26), 1.0, 0.0, 0.8, 0.0, 2.2],
}
static var _ru := {}

static func ru_material(name: String) -> ShaderMaterial:
	if _ru.has(name):
		return _ru[name]
	var d: Array = RU[name.trim_suffix("~")]
	var m := ShaderMaterial.new()
	m.shader = SH
	m.set_shader_parameter("kind", d[0])
	m.set_shader_parameter("albedo", d[1])
	m.set_shader_parameter("albedo2", d[2])
	m.set_shader_parameter("course_h", d[3])
	m.set_shader_parameter("moss", d[4])
	m.set_shader_parameter("roughness_value", d[5])
	m.set_shader_parameter("metallic_value", d[6])
	m.set_shader_parameter("glow_e", d[7])
	m.set_shader_parameter("viejo", 1.0 if name == "ru_vieja" else 0.0)
	m.set_shader_parameter("local_space", 1.0 if name.ends_with("~") else 0.0)
	var tx: Array = WorldKit.world_texture("rock")
	m.set_shader_parameter("tex", tx[0])
	m.set_shader_parameter("tex_avg", Vector3(tx[1].r, tx[1].g, tx[1].b))
	_ru[name] = m
	return m

func material(name: String) -> ShaderMaterial:
	return ru_material(name) if name.begins_with("ru_") else super.material(name)

# ------------------------------------------------------------------ arquitectura

## Bloque por esquinas con el canto matado (colisión de caja exacta)
func slab(a: Vector3, b: Vector3, m: String, collide := true, bevel := 0.06) -> void:
	bevel_box((a + b) * 0.5, (b - a).abs(), m, 0.0, collide, bevel)

## Columna completa: plinto, basa, fuste que se estrecha en tambores y capitel. Devuelve la altura.
func column(base: Vector3, h: float, r: float, m := "ru_stone", capital := true, collide := true) -> void:
	bevel_box(base + Vector3.UP * 0.15, Vector3(r * 2.7, 0.3, r * 2.7), m, 0.0, false, 0.05)
	cyl(base + Vector3.UP * 0.42, r * 1.22, 0.24, m, false, Basis(), 16)
	var y := 0.54
	var top := h - (0.75 if capital else 0.0)
	var n := maxi(int(round((top - y) / 1.7)), 1)
	var dh := (top - y) / n
	for i in n:
		var k := 1.0 - 0.13 * float(i) / float(maxi(n, 2))
		cyl(base + Vector3.UP * (y + dh * (i + 0.5)), r * k * (1.0 if i % 2 == 0 else 0.975), dh - 0.035, m, false, Basis(Vector3.UP, i * 0.7), 16)
	if capital:
		cyl(base + Vector3.UP * (h - 0.6), r * 1.08, 0.3, "ru_gold" if m == "ru_stone" else m, false, Basis(), 16)
		bevel_box(base + Vector3.UP * (h - 0.225), Vector3(r * 2.8, 0.45, r * 2.8), m, 0.0, false, 0.07)
	if collide:
		collider(base + Vector3.UP * h * 0.5, Vector3(r * 1.9, h, r * 1.9))
		if capital:
			collider(base + Vector3.UP * (h - 0.225), Vector3(r * 2.8, 0.45, r * 2.8))

## Pilar de paso (tapa cuadrada limpia donde se pisa, con remate dorado): el apoyo es exacto
func post(base: Vector3, h: float, s: float, m := "ru_stone") -> void:
	cyl(base + Vector3.UP * (h - 0.3) * 0.5, s * 0.42, h - 0.3, m, false, Basis(), 14)
	bevel_box(base + Vector3.UP * (h - 0.52), Vector3(s * 0.92, 0.12, s * 0.92), "ru_gold", 0.0, false, 0.02)
	bevel_box(base + Vector3.UP * (h - 0.23), Vector3(s, 0.46, s), m, 0.0, false, 0.05)
	collider(base + Vector3.UP * h * 0.5, Vector3(s, h, s))

## Arco de medio punto con dovelas (sin colisión), centro de la línea de arranque en `c`
func arch(c: Vector3, r: float, depth: float, m: String, thick := 0.7, yaw := 0.0, n := 9) -> void:
	var yb := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in n:
		var a := PI * (i + 0.5) / n
		var p := Vector3(cos(a), sin(a), 0.0) * (r + thick * 0.5)
		var key := i == n / 2
		box_basis(c + yb * p, Vector3(thick * (1.25 if key else 1.0), PI * (r + thick * 0.5) / n * 0.985, depth * (1.12 if key else 1.0)), yb * Basis(Vector3.BACK, a), "ru_gold" if key else m, false)

## Portada: jambas, dintel escalonado, friso con glifos y arco de descarga
func portal(c: Vector3, w: float, h: float, depth: float, m: String, glow := false, yaw := 0.0) -> void:
	var yb := Basis(Vector3.UP, deg_to_rad(yaw))
	for s: float in [-1.0, 1.0]:
		bevel_box(c + yb * Vector3(s * (w * 0.5 + 0.45), h * 0.5, 0), Vector3(0.9, h, depth), m, yaw, true, 0.06)
		bevel_box(c + yb * Vector3(s * (w * 0.5 + 0.45), 0.3, 0), Vector3(1.15, 0.6, depth + 0.24), m, yaw, false, 0.06)
		bevel_box(c + yb * Vector3(s * (w * 0.5 + 0.45), h - 0.25, 0), Vector3(1.1, 0.3, depth + 0.18), "ru_gold", yaw, false, 0.04)
	bevel_box(c + yb * Vector3(0, h + 0.5, 0), Vector3(w + 2.4, 1.0, depth + 0.1), "ru_glyph_on" if glow else "ru_glyph", yaw, true, 0.05)
	bevel_box(c + yb * Vector3(0, h + 1.14, 0), Vector3(w + 3.0, 0.28, depth + 0.5), m, yaw, false, 0.05)

func obelisk(base: Vector3, h: float, s: float, m := "ru_stone") -> void:
	bevel_box(base + Vector3.UP * 0.35, Vector3(s * 1.7, 0.7, s * 1.7), m, 0.0, true, 0.06)
	var n := 5
	var hh := (h - 1.3) / n
	for i in n:
		var k := 1.0 - 0.08 * i
		bevel_box(base + Vector3.UP * (0.7 + hh * (i + 0.5)), Vector3(s * k, hh, s * k), "ru_glyph" if i == 1 or i == 3 else m, 0.0, false, 0.03)
	collider(base + Vector3.UP * h * 0.5, Vector3(s, h, s))
	bevel_box(base + Vector3.UP * (h - 0.35), Vector3(s * 0.5, 0.5, s * 0.5), "ru_gold", 45.0, false, 0.12)

## Escombro: sillares sueltos amontonados (sin colisión fina: solo los grandes)
func rubble(c: Vector3, spread: float, n: int, seed: int, m := "ru_wall") -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	for i in n:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * spread
		var s := r.randf_range(0.25, 0.8) * (1.25 - d / spread * 0.6)
		var b := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, r.randf_range(-0.3, 0.3))
		box_basis(c + Vector3(cos(a) * d, s * 0.3, sin(a) * d), Vector3(s * 1.4, s, s), b, m, false)

func palm(base: Vector3, h: float, seed: float) -> void:
	var lean := Vector3(sin(seed * 3.1), 0, cos(seed * 2.3)) * h * 0.14
	var pts := [base - Vector3.UP * 0.3, base + lean * 0.25 + Vector3.UP * h * 0.4, base + lean * 0.6 + Vector3.UP * h * 0.75, base + lean + Vector3.UP * h]
	tube(pts, [0.24, 0.17, 0.15, 0.16], "bark", 8)
	collider(base + Vector3.UP * h * 0.4, Vector3(0.35, h * 0.8, 0.35))
	var top: Vector3 = pts[3]
	for i in 11:
		var a := TAU * i / 11.0 + seed
		var d := Vector3(cos(a), 0, sin(a))
		var l := h * 0.42 * (0.85 + 0.3 * absf(sin(seed + i * 1.7)))
		var up := 0.5 if i % 2 == 0 else 0.12
		_frond(top, top + d * l * 0.55 + Vector3.UP * l * up, top + d * l + Vector3.DOWN * l * (0.28 if i % 2 == 0 else 0.6), l * 0.15)

func _frond(a: Vector3, b: Vector3, c: Vector3, w: float) -> void:
	var st := _st(a, "jungle_leaf")
	var n := 5
	var side := (c - a).cross(Vector3.UP).normalized()
	var pp := a
	var pw := 0.03
	for i in range(1, n + 1):
		var t := float(i) / n
		var q := a.lerp(b, t).lerp(b.lerp(c, t), t)
		var qw := w * sin(PI * minf(t * 0.85 + 0.15, 1.0)) + 0.02
		for s: float in [-1.0, 1.0]:
			var sag := Vector3.DOWN * qw * 0.5
			var psag := Vector3.DOWN * pw * 0.5
			_two(st, pp, pp + side * s * pw + psag, q + side * s * qw + sag, q)
		pp = q
		pw = qw

## Cuadrilátero visto por las dos caras
func _two(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	for q: Array in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:
		for v: Vector3 in q:
			st.set_color(Color.WHITE)
			st.set_normal(n)
			st.add_vertex(v)

func bush(c: Vector3, s: float, seed: float) -> void:
	for i in 3:
		var a := seed + i * 2.2
		blob(c + Vector3(cos(a) * s * 0.45, s * 0.35, sin(a) * s * 0.45), Vector3(s * 0.6, s * 0.5, s * 0.6), "jungle_leaf" if i % 2 == 0 else "jungle_leaf_l", seed + i, 0.35, 5, 8)

## Enredadera que cuelga de una cornisa
func vine(top: Vector3, l: float, seed: float) -> void:
	var pts := []
	var rr := []
	for i in 5:
		var t := i / 4.0
		pts.append(top + Vector3(sin(seed + t * 4.0) * 0.12, -l * t, cos(seed * 1.7 + t * 3.0) * 0.06))
		rr.append(0.05 - 0.03 * t)
	tube(pts, rr, "bark", 5)
	for i in int(l / 0.45):
		var p := top + Vector3(sin(seed + i * 2.4) * 0.16, -0.3 - i * 0.45, cos(seed + i) * 0.1)
		blob(p, Vector3(0.24, 0.17, 0.13), "jungle_leaf" if i % 3 else "jungle_leaf_l", seed + i, 0.4, 4, 6)
