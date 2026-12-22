class_name CreatorStage
extends RefCounted
## FREERUN CREATOR · escenario que rodea la plataforma de construcción.
##
## La plataforma del jugador es una isla de hormigón sobre pilotes en un puerto. Alrededor, al otro
## lado de un canal de agua, hay un distrito de parkour: terrazas de hormigón a varias alturas,
## torres en estructura con forjados y andamios, contenedores, grúas, escaleras, barandillas
## amarillas, banderas, palmeras y el gran aro rojo. Es solo decorado (sin colisión: caer de la
## plataforma sigue siendo caer al agua) y se fusiona por material, así que cuesta pocas llamadas
## de dibujo. Siempre sale igual (semilla fija) y se adapta al tamaño del mapa.

const CANAL := 11.0                     # agua entre la plataforma y el distrito
const DEPTH := 40.0                     # fondo del distrito

var k: CreatorKit3D
var rng := RandomNumberGenerator.new()
var side := 0                           # 0 fondo (-z) · 1 izquierda (-x) · 2 derecha (+x)
var half := 60.0

static func build(near: CreatorKit3D, h: float) -> void:
	var s := CreatorStage.new()
	s.k = near
	s.half = h
	s.rng.seed = 4711
	s._deck_edge()
	s._deck_paint()
	for sd in 3:
		s.side = sd
		s._district()

## Coordenadas del lado: u a lo largo del borde, d hacia fuera desde el borde de la plataforma
func _p(u: float, y: float, d: float) -> Vector3:
	match side:
		1: return Vector3(-half - d, y, u)
		2: return Vector3(half + d, y, u)
	return Vector3(u, y, -half - d)

func _bx(u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, m: String) -> void:
	var a := _p(u0, y0, d0)
	var b := _p(u1, y1, d1)
	k.box((a + b) * 0.5, (b - a).abs(), m, 0.0, false)

func _bv(u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, m: String) -> void:
	var a := _p(u0, y0, d0)
	var b := _p(u1, y1, d1)
	k.bevel_box((a + b) * 0.5, (b - a).abs(), m, 0.0, false, 0.08)

func _pipe(u0: float, y0: float, d0: float, u1: float, y1: float, d1: float, r: float, m: String) -> void:
	k.pipe(_p(u0, y0, d0), _p(u1, y1, d1), r, m, false)

# ------------------------------------------------------------------ plataforma

## Pintura deportiva del suelo (sin relieve ni colisión): calle perimetral, plaza central y calles
func _deck_paint() -> void:
	var flat := func(c: Vector3, sz: Vector2, m: String, yaw := 0.0) -> void:
		k.box(Vector3(c.x, 0.002, c.z), Vector3(sz.x, 0.012, sz.y), m, yaw, false)
	var e := half - 2.2
	for sg: float in [-1.0, 1.0]:
		flat.call(Vector3(0, 0, sg * e), Vector2(e * 2.0, 0.12), "stucco_w")
		flat.call(Vector3(sg * e, 0, 0), Vector2(0.12, e * 2.0), "stucco_w")
		flat.call(Vector3(0, 0, sg * (e - 1.6)), Vector2(e * 2.0 - 3.2, 0.12), "stucco_w")
		flat.call(Vector3(sg * (e - 1.6), 0, 0), Vector2(0.12, e * 2.0 - 3.2), "stucco_w")
		# flechas de sentido en la calle perimetral
		var u := -e + 6.0
		while u < e - 4.0:
			for w: float in [-1.0, 1.0]:
				flat.call(Vector3(u, 0, sg * (e - 0.8) + w * 0.24), Vector2(0.75, 0.14), "sport_yellow", w * sg * 40.0)
			u += 9.0
	# anillo de la plaza central
	for ring: Array in [[8.0, 0.16, "sport_yellow"], [7.4, 0.5, "sport_blue"]]:
		var n := 48
		for i in n:
			var a := TAU * i / n
			flat.call(Vector3(cos(a) * ring[0], 0, sin(a) * ring[0]), Vector2(ring[1], TAU * ring[0] / n + 0.03), ring[2], -rad_to_deg(a))

## Canto de la plataforma: viga perimetral, franja de seguridad, defensas de muelle y pilotes
func _deck_edge() -> void:
	for sd in 4:
		var along := func(u: float, y: float, d: float) -> Vector3:
			match sd:
				0: return Vector3(u, y, -half - d)
				1: return Vector3(u, y, half + d)
				2: return Vector3(-half - d, y, u)
			return Vector3(half + d, y, u)
		var bar := func(u0: float, u1: float, y0: float, y1: float, d0: float, d1: float, m: String) -> void:
			var a: Vector3 = along.call(u0, y0, d0)
			var b: Vector3 = along.call(u1, y1, d1)
			k.box((a + b) * 0.5, (b - a).abs(), m, 0.0, false)
		bar.call(-half - 0.5, half + 0.5, -1.15, 0.06, 0.0, 0.5, "concrete")
		bar.call(-half - 0.5, half + 0.5, 0.06, 0.09, 0.05, 0.4, "hazard")
		var u := -half + 3.0
		while u < half:
			bar.call(u - 0.18, u + 0.18, -1.6, -0.15, 0.5, 0.78, "rubber")
			var q: Vector3 = along.call(u + 3.0, -2.6, -0.9)
			k.cyl(q, 0.55, 4.0, "concrete_d", false, Basis(), 10)
			var bl: Vector3 = along.call(u + 1.5, 0.3, 0.22)
			k.cyl(bl, 0.13, 0.42, "metal_y", false, Basis(), 8)
			u += 6.0

# ------------------------------------------------------------------ distrito

func _district() -> void:
	var u0 := -half - (CANAL + DEPTH if side == 0 else 0.0)
	var u1 := half + (CANAL + DEPTH if side == 0 else -4.0)
	# muelle: dos niveles de hormigón con canto y defensas
	_bx(u0, u1, -4.0, 1.4, CANAL, CANAL + DEPTH, "concrete")
	_bx(u0, u1, 1.4, 1.5, CANAL, CANAL + 0.6, "metal_y")
	var u := u0 + 2.0
	while u < u1:
		_bx(u - 0.2, u + 0.2, -1.5, 0.9, CANAL - 0.3, CANAL, "rubber")
		u += 5.0
	# primera fila: módulos distintos, sin repetir dos seguidos; segunda fila: volúmenes altos
	var kinds := ["terrace", "frame", "containers", "palms", "stairs", "tower", "terrace", "scaffold", "gate"]
	var i := side * 2
	u = u0 + 4.0
	while u < u1 - 8.0:
		var w := rng.randf_range(11.0, 16.0)
		_module(String(kinds[i % kinds.size()]), u, minf(u + w, u1 - 1.0), CANAL + 2.5)
		u += w + rng.randf_range(0.5, 2.5)
		i += 1
	u = u0 + 2.0
	i = side + 1
	while u < u1 - 8.0:
		var w2 := rng.randf_range(10.0, 15.0)
		_back(u, minf(u + w2, u1 - 1.0), CANAL + 19.0, i)
		u += w2 + rng.randf_range(0.0, 3.0)
		i += 1
	if side == 0:
		_ring(half * 0.12, CANAL + 7.0, 5.2)
		_crane(-half * 0.55, CANAL + 13.0)
		_crane(half * 0.8, CANAL + 15.0)
	elif side == 1:
		_crane(-half * 0.2, CANAL + 14.0)

func _module(kind: String, a: float, b: float, d: float) -> void:
	match kind:
		"terrace":
			# bloques escalonados con cornisa, vegetación y barandilla
			var h := rng.randf_range(3.0, 4.5)
			_block(a, b, 1.4, 1.4 + h, d, d + 9.0, "arena_conc")
			var m := lerpf(a, b, 0.55)
			_block(m, b - 0.6, 1.4 + h, 1.4 + h + 2.6, d + 3.0, d + 9.0, "brutal_w")
			_rail(a + 0.3, m - 0.3, 1.4 + h, d + 0.3)
			_green(a + 1.0, m - 1.0, 1.4 + h, d + 7.5)
			_palm(_p(a + 1.6, 1.4 + h, d + 5.0), rng.randf_range(5.0, 7.0))
			_opening(lerpf(a, b, 0.2), 1.4, d)
		"frame":
			_frame(a, b, 1.4, d, 3, 3.4)
		"containers":
			var cols := ["cont_b", "cont_r", "cont_b", "cont_w"]
			var u := a
			var n := 0
			while u + 6.2 < b + 0.5:
				for lv in rng.randi_range(1, 3):
					_container(u + rng.randf_range(0.0, 0.5), 1.4 + lv * 2.6, d + 1.0, cols[(n + lv) % 4])
				_container(u, 1.4, d + 4.2, cols[(n + 1) % 4])
				u += 6.6
				n += 1
			_block(a, b, 1.4, 4.4, d + 7.4, d + 11.0, "concrete_d")
		"palms":
			_block(a, b, 1.4, 2.2, d, d + 8.0, "brutal")
			_green(a + 0.8, b - 0.8, 2.2, d + 1.5)
			_green(a + 0.8, b - 0.8, 2.2, d + 6.0)
			var u2 := a + 1.5
			while u2 < b - 1.0:
				_palm(_p(u2, 2.2, d + rng.randf_range(1.5, 6.5)), rng.randf_range(7.0, 10.0))
				u2 += 3.4
		"stairs":
			var h2 := 5.0
			_block(a, b, 1.4, 1.4 + h2, d + 6.0, d + 11.0, "arena_conc")
			var n2 := 14
			var mid := lerpf(a, b, 0.4)
			for i in n2:
				_bx(mid - 2.6, mid + 2.6, 1.4, 1.4 + h2 * (i + 1) / n2, d + 6.0 * i / n2, d + 6.0 * (i + 1) / n2, "concrete")
			_block(mid + 3.0, b, 1.4, 3.6, d + 1.0, d + 6.0, "brutal")
			_rail(a, mid - 3.0, 1.4 + h2, d + 6.3)
			_rail(mid + 3.0, b, 1.4 + h2, d + 6.3)
			_flag(_p(mid - 3.2, 1.4, d + 4.0), 6.5, "sport_blue")
			_flag(_p(mid + 3.2, 3.6, d + 4.6), 5.0, "mat_red")
		"tower":
			var c := (a + b) * 0.5
			_block(a, b, 1.4, 4.0, d, d + 9.0, "arena_conc")
			_frame(c - 3.4, c + 3.4, 4.0, d + 1.0, 4, 3.2)
			_flag(_p(a + 0.8, 4.0, d + 0.8), 5.5, "mat_red")
			_rail(a + 0.2, c - 3.6, 4.0, d + 0.3)
		"scaffold":
			_block(a, b, 1.4, 3.2, d + 3.0, d + 9.0, "concrete_d")
			_scaffold(a + 1.0, b - 1.0, 1.4, 9.0, d, d + 2.8)
			_container(a + 1.0, 3.2, d + 5.0, "cont_b")
		"gate":
			# pórtico rojo de celosía sobre dos torres bajas
			_block(a, a + 3.0, 1.4, 6.5, d, d + 6.0, "arena_conc")
			_block(b - 3.0, b, 1.4, 6.5, d, d + 6.0, "arena_conc")
			for z in [d + 1.2, d + 3.2]:
				_pipe(a + 1.0, 8.6, z, b - 1.0, 8.6, z, 0.14, "mat_red")
				_pipe(a + 1.0, 7.4, z, b - 1.0, 7.4, z, 0.14, "mat_red")
				var u3 := a + 1.0
				var up := true
				while u3 < b - 2.0:
					_pipe(u3, 7.4 if up else 8.6, z, u3 + 1.4, 8.6 if up else 7.4, z, 0.07, "mat_red")
					up = not up
					u3 += 1.4
			for uu in [a + 1.0, b - 1.0]:
				for z in [d + 1.2, d + 3.2]:
					_pipe(uu, 6.5, z, uu, 8.6, z, 0.16, "mat_red")
			_palm(_p((a + b) * 0.5, 1.4, d + 3.5), 6.0)

## Volúmenes altos del fondo del distrito: edificios de hormigón con ventanas y antenas
func _back(a: float, b: float, d: float, i: int) -> void:
	var h := rng.randf_range(9.0, 17.0)
	if i % 4 == 0:
		_frame(a, b, 1.4, d, 4, 3.6)
		return
	var m: String = ["brutal_w", "arena_conc", "brutal"][i % 3]
	_block(a, b, 1.4, 1.4 + h, d, d + 13.0, m)
	var y := 3.6
	while y < h - 0.6:
		var u := a + 1.4
		while u < b - 2.0:
			if rng.randf() < 0.75:
				_bx(u, u + 1.3, y, y + 1.6, d - 0.05, d + 0.1, "tower_glass")
				_bx(u - 0.12, u + 1.42, y - 0.15, y, d - 0.22, d, "concrete")
			if rng.randf() < 0.16:
				_bx(u - 0.3, u + 1.7, y - 0.3, y - 0.12, d - 1.2, d, "concrete")
				_rail(u - 0.3, u + 1.7, y - 0.12, d - 1.15)
			u += 2.6
		y += 3.2
	if h > 12.0:
		var c := (a + b) * 0.5
		_block(c - 2.0, c + 2.0, 1.4 + h, 1.4 + h + 3.5, d + 3.0, d + 8.0, "arena_conc")
		_pipe(c, 1.4 + h + 3.5, d + 5.0, c, 1.4 + h + 9.0, d + 5.0, 0.09, "mat_red")
	else:
		_rail(a + 0.2, b - 0.2, 1.4 + h, d + 0.3)
		_palm(_p(b - 2.0, 1.4 + h, d + 3.0), 5.0)
	k.cyl(_p(a + 2.0, 1.4 + h + 1.0, d + 4.0), 1.0, 2.0, "metal", false, Basis(), 14)

# ------------------------------------------------------------------ elementos

func _block(a: float, b: float, y0: float, y1: float, d0: float, d1: float, m: String) -> void:
	_bv(a, b, y0, y1, d0, d1, m)
	_bx(a - 0.12, b + 0.12, y1 - 0.28, y1 + 0.02, d0 - 0.12, d1 + 0.12, "concrete")

func _opening(u: float, y: float, d: float) -> void:
	_bx(u - 1.0, u + 1.0, y, y + 2.3, d - 0.06, d + 0.2, "graphite")
	_bx(u - 1.2, u + 1.2, y + 2.3, y + 2.55, d - 0.5, d + 0.1, "metal_y")

func _rail(a: float, b: float, y: float, d: float) -> void:
	if b - a < 0.8:
		return
	_pipe(a, y + 1.0, d, b, y + 1.0, d, 0.045, "metal_y")
	_pipe(a, y + 0.55, d, b, y + 0.55, d, 0.03, "metal_y")
	var n := maxi(int(ceil((b - a) / 1.8)), 1)
	for i in n + 1:
		var u := lerpf(a, b, float(i) / n)
		_pipe(u, y, d, u, y + 1.0, d, 0.04, "metal_y")

func _green(a: float, b: float, y: float, d: float) -> void:
	var u := a
	while u < b:
		var r := rng.randf_range(0.6, 1.1)
		k.blob(_p(u, y + r * 0.45, d + rng.randf_range(-0.4, 0.4)), Vector3(r, r * 0.75, r), "foliage" if rng.randf() < 0.6 else "jungle_leaf_l", rng.randf() * 9.0, 0.35, 5, 8)
		u += r * 1.5

func _palm(p: Vector3, h: float) -> void:
	var a0 := rng.randf() * TAU
	var lean := h * rng.randf_range(0.05, 0.16)
	var pts: Array = []
	var rad: Array = []
	for i in 6:
		var f := i / 5.0
		pts.append(p + Vector3(cos(a0) * lean * f * f, h * f, sin(a0) * lean * f * f))
		rad.append(lerpf(0.24, 0.13, f))
	k.tube(pts, rad, "bark", 7)
	var c: Vector3 = pts[5]
	for i in 11:
		var a := TAU * i / 11.0 + a0
		var dir := Vector3(cos(a), 0, sin(a))
		var ln := h * 0.12 + rng.randf_range(1.9, 2.7)
		var up := 0.75 if i % 2 else 0.35
		k.tube([c, c + dir * ln * 0.35 + Vector3.UP * up, c + dir * ln * 0.75 + Vector3.UP * up * 0.3, c + dir * ln + Vector3.DOWN * 0.9],
			[0.08, 0.34, 0.26, 0.03], "jungle_leaf" if i % 3 else "jungle_leaf_l", 4)

func _flag(p: Vector3, h: float, m: String) -> void:
	k.cyl(p + Vector3.UP * h * 0.5, 0.07, h, "steel", false, Basis(), 8)
	var sz := Vector3(1.5, h * 0.55, 0.05) if side == 0 else Vector3(0.05, h * 0.55, 1.5)
	var off := Vector3(0.85, h * 0.7, 0) if side == 0 else Vector3(0, h * 0.7, 0.85)
	k.box(p + off, sz, m, 0.0, false)

func _container(u: float, y: float, d: float, m: String) -> void:
	_bx(u, u + 6.0, y, y + 2.58, d, d + 2.44, m)
	var x := u + 0.35
	while x < u + 5.8:
		_bx(x, x + 0.14, y + 0.2, y + 2.4, d - 0.05, d, m)
		x += 0.36
	for e in [u, u + 5.86]:
		_bx(e, e + 0.14, y, y + 2.6, d - 0.07, d + 2.5, "metal")
	_bx(u, u + 6.0, y + 2.45, y + 2.6, d - 0.07, d + 0.05, "metal")

## Estructura de hormigón sin cerrar: pilares, forjados, barandillas y una escalera de servicio
func _frame(a: float, b: float, y: float, d: float, floors: int, fh: float) -> void:
	var dep := 7.0
	var nb := maxi(int(round((b - a) / 4.0)), 1)
	for f in floors:
		var y0 := y + f * fh
		for i in nb + 1:
			var u := lerpf(a + 0.35, b - 0.35, float(i) / nb)
			for z in [d + 0.35, d + dep - 0.35]:
				_bx(u - 0.3, u + 0.3, y0, y0 + fh - 0.35, z - 0.3, z + 0.3, "arena_conc")
		_bx(a - 0.2, b + 0.2, y0 + fh - 0.35, y0 + fh, d - 0.2, d + dep + 0.2, "concrete")
		if f < floors - 1:
			_rail(a, lerpf(a, b, 0.6), y0 + fh, d)
			if f % 2 == 0:
				_bx(lerpf(a, b, 0.62), b, y0 + fh, y0 + fh * 1.88, d + 0.3, d + 0.5, "sport_blue")
			else:
				_bx(a, lerpf(a, b, 0.4), y0 + fh, y0 + fh * 1.88, d + dep - 0.5, d + dep - 0.3, "brutal_w")
	var yt := y + floors * fh
	_rail(a, b, yt, d)
	k.cyl(_p(b - 1.6, yt + 1.0, d + 3.0), 0.9, 2.0, "metal", false, Basis(), 14)
	_pipe(a + 1.0, yt, d + 3.0, a + 1.0, yt + 4.5, d + 3.0, 0.07, "mat_red")

func _scaffold(a: float, b: float, y0: float, y1: float, d0: float, d1: float) -> void:
	var n := maxi(int((b - a) / 2.6), 1)
	for i in n + 1:
		var u := lerpf(a, b, float(i) / n)
		for z in [d0, d1]:
			_pipe(u, y0, z, u, y1, z, 0.06, "metal_y")
	var y := y0 + 2.4
	while y <= y1:
		_bx(a, b, y - 0.08, y, d0, d1, "arena_wood")
		_pipe(a, y + 0.9, d0, b, y + 0.9, d0, 0.04, "metal_y")
		for i in n:
			var ua := lerpf(a, b, float(i) / n)
			var ub := lerpf(a, b, float(i + 1) / n)
			_pipe(ua, y - 2.4, d0, ub, y, d0, 0.035, "metal_y")
		y += 2.4

## Aro rojo gigante sobre un pedestal (hito visual del distrito)
func _ring(u: float, d: float, r: float) -> void:
	var c := _p(u, 2.6 + r + 1.6, d)
	_block(u - 3.0, u + 3.0, 1.4, 3.2, d - 2.0, d + 2.0, "arena_conc")
	var n := 28
	for i in n:
		var a := TAU * i / n
		var b := Basis(Vector3.BACK, a)
		var sl := TAU * r / n * 1.06
		k.box_basis(c + b * Vector3(r, 0, 0), Vector3(0.7, sl, 1.1), b, "mat_red", false)
		if i % 2 == 0:
			k.box_basis(c + b * Vector3(r - 0.42, 0, 0), Vector3(0.12, sl * 0.9, 0.5), b, "stucco_w", false)
	for s in [-1.0, 1.0]:
		k.pipe(c + Vector3(s * r * 0.72, -r * 0.72, 0), Vector3(c.x + s * 2.4, 3.2, c.z), 0.22, "graphite", false)

## Grúa torre roja con pluma en celosía
func _crane(u: float, d: float) -> void:
	var h := 30.0
	for su in [-0.8, 0.8]:
		for sd in [-0.8, 0.8]:
			_pipe(u + su, 1.4, d + sd, u + su, h, d + sd, 0.11, "mat_red")
	var y := 2.4
	var fl := 1.0
	while y < h - 2.0:
		for z in [-0.8, 0.8]:
			_pipe(u - 0.8 * fl, y, d + z, u + 0.8 * fl, y + 2.0, d + z, 0.05, "mat_red")
		fl = -fl
		y += 2.0
	_bx(u - 1.2, u + 1.2, h, h + 2.0, d - 1.2, d + 1.2, "stucco_w")
	for z in [-0.6, 0.6]:
		_pipe(u - 8.0, h + 2.2, d + z, u + 24.0, h + 2.2, d + z, 0.1, "mat_red")
	_pipe(u - 8.0, h + 3.4, d, u + 24.0, h + 3.4, d, 0.1, "mat_red")
	var x := u - 8.0
	while x < u + 23.0:
		_pipe(x, h + 2.2, d - 0.6, x + 1.0, h + 3.4, d, 0.045, "mat_red")
		_pipe(x + 1.0, h + 3.4, d, x + 2.0, h + 2.2, d + 0.6, 0.045, "mat_red")
		x += 2.0
	_bx(u - 8.4, u - 5.5, h + 0.6, h + 2.2, d - 0.9, d + 0.9, "concrete_d")
	_pipe(u, h + 7.0, d, u + 18.0, h + 3.4, d, 0.03, "graphite")
	_pipe(u, h + 7.0, d, u - 7.0, h + 3.4, d, 0.03, "graphite")
	_pipe(u, h + 2.0, d, u, h + 7.0, d, 0.12, "mat_red")
	_pipe(u + 17.0, h + 2.2, d, u + 17.0, h - 9.0, d, 0.03, "graphite")
