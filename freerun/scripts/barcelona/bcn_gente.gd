class_name BcnGente
extends Node3D
## PEATONES. Diez personas distintas (tools/barcelona/gente.py, recursos CC0 de MakeHuman y animaciones CC0 de Quaternius) dibujadas con MultiMesh:
## los huesos los mueve la gráfica, sin esqueletos. Andan por la red de calle de gente.bin (tools/barcelona/busca_caminos.gd), charlan en
## corrillos, se sientan en bancos y sillas, se apartan del atleta que viene corriendo y se paran a mirar cuando hace un mortal cerca.
## No tienen choque: en un juego de parkour no pueden ser un obstáculo con el que tropezar.

const DIR := "res://assets/barcelona/gente/"
const C := 1.5                           # lado de la casilla de gente.bin
const VEC := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const ESC := [1.0, 1.0, 1.0, 1.02, 0.92, 1.0, 1.12, 1.03, 1.0, 0.98]
const ROPA := [Color(0.80, 0.78, 0.72), Color(0.16, 0.20, 0.30), Color(0.55, 0.14, 0.12), Color(0.20, 0.34, 0.28), Color(0.72, 0.52, 0.24), Color(0.12, 0.12, 0.13),
	Color(0.36, 0.45, 0.60), Color(0.60, 0.60, 0.62), Color(0.70, 0.40, 0.36), Color(0.42, 0.32, 0.24)]
## fila de cada animación en la textura de huesos: [primera, cuántas, segundos]
const ANDA := [0, 32, 1.333]
const ESPERA := [64, 32, 2.5]
const CHARLA := [96, 48, 2.933]
const CORRE := [144, 24, 0.933]
const SENTADO := [168, 24, 1.667]
const SENTADO_CHARLA := [192, 32, 2.933]
const CERCA := 20.0                      # hasta aquí, la malla de 5.000 triángulos; más allá, la de 800
const NACE := Vector2(24.0, 62.0)
const MUERE := 74.0

var p: PlayerController
var dis: BcnDistrito
var red := {}                            # casilla -> altura en cm * 16 + vecinos
var L: Array[Dictionary] = []
var cuantos := 26
var clases := 10
var _mm: Array = []                      # [cerca, lejos] por persona
var _rng := RandomNumberGenerator.new()
var _turno := 0
var _nacer := 0.0
var _asientos := {}                      # sector -> [[pos, giro], ...]
var _ocupado := {}
var cerca_n := 0                         # gente a menos de 25 m: lo usa el sonido
var centro := Vector3.ZERO               # y dónde está, de media
var sustos := 0
var _som: MultiMesh                      # mancha de sombra bajo los pies, donde el motor no calcula sombras (móvil)
var miradas := 0

func monta(j: PlayerController, d: BcnDistrito) -> bool:
	p = j
	dis = d
	_rng.seed = 77
	var f := BcnDistrito.lugar + "gente.bin"
	if not FileAccess.file_exists(f) or not ResourceLoader.exists(DIR + "p0.res"):
		return false
	var b := FileAccess.get_file_as_bytes(f).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var fondo := int((float(d.man.mar) - 0.9) * 100.0) if d.man.get("mar") != null else -999999      # por el fondo del mar no pasea nadie
	for i in range(0, b.size(), 7):
		if b.decode_s16(i + 4) > fondo:
			red[Vector2i(b.decode_s16(i), b.decode_s16(i + 2))] = b.decode_s16(i + 4) * 16 + b[i + 6]
	var pr := clampi(Settings.graphics_preset, 0, 2)
	var movil := Settings.is_mobile()
	cuantos = [14, 20, 26][pr] if movil else [24, 44, 64][pr]
	clases = 6 if movil else 10
	for n in clases:
		var r: Resource = load(DIR + "p%d.res" % n)
		var m := BcnDistrito._sombreador("gente", {"ta": load(DIR + "p%d%s.png" % [n, "_m" if movil and ResourceLoader.exists(DIR + "p%d_m.png" % n) else ""]), "huesos": ImageTexture.create_from_image(r.get_meta("huesos"))})
		var par := []
		for cual: String in ["cerca", "lejos"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = r.get_meta(cual)
			mm.instance_count = 24
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cual == "cerca" and not movil else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-3000, -60, -3000), Vector3(6000, 200, 6000))
			add_child(mi)
			mi.visible = false
			par.append([mm, mi])
		_mm.append(par)
	if BcnDistrito.sol_fijo:
		_sombras()
	p.landed.connect(_cae)
	p.truco_en_el_aire.connect(func(_n, _i): _miran(16.0))
	return true

func _sombras() -> void:
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gr.colors = PackedColorArray([Color(0.02, 0.02, 0.04, 0.62), Color(0.02, 0.02, 0.04, 0.36), Color(0.02, 0.02, 0.04, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 32
	gt.height = 32
	var m := StandardMaterial3D.new()
	m.albedo_texture = gt
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var q := PlaneMesh.new()
	q.size = Vector2(0.8, 1.15)
	q.material = m
	_som = MultiMesh.new()
	_som.transform_format = MultiMesh.TRANSFORM_3D
	_som.mesh = q
	_som.instance_count = 80
	_som.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _som
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3000, -60, -3000), Vector3(6000, 200, 6000))
	add_child(mi)

# ---------------------------------------------------------------- la red
func _casilla(q: Vector3) -> Vector2i:
	return Vector2i(floori(q.x / C), floori(q.z / C))

func alto(q: Vector3) -> float:
	var v: int = red.get(_casilla(q), -999999)
	return -INF if v == -999999 else (v >> 4) * 0.01

## ¿Se puede ir en línea recta de a a b? Se miran las casillas que cruza y que haya paso de una a otra
func recto(a: Vector3, b: Vector3) -> bool:
	var k := _casilla(a)
	if not red.has(k):
		return false
	var n := ceili(Vector2(a.x - b.x, a.z - b.z).length() / 0.5)
	for i in range(1, n + 1):
		var q := _casilla(a.lerp(b, float(i) / n))
		if q == k:
			continue
		if not red.has(q):
			return false
		var d := q - k
		var m: int = int(red[k]) & 15
		if d.x != 0 and d.y != 0:            # en diagonal, por cualquiera de las dos esquinas
			var u := Vector2i(k.x + d.x, k.y)
			var w := Vector2i(k.x, k.y + d.y)
			if not (red.has(u) and red.has(w)):
				return false
		elif m & (1 << VEC.find(d)) == 0:
			return false
		k = q
	return true

func _rumbo_libre(q: Vector3, g: float, largo: float) -> Array:
	for a: float in [0.0, 0.3, -0.3, 0.65, -0.65, 1.05, -1.05, 1.6, -1.6, 2.3, -2.3, PI]:
		var h := g + a + _rng.randf_range(-0.12, 0.12)
		var b := q + Vector3(sin(h), 0, cos(h)) * largo
		if recto(q, b):
			return [b, h]
	return []

# ---------------------------------------------------------------- aparecer y desaparecer
func _visto(q: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(q + Vector3.UP) and cam.global_position.distance_to(q) < 45.0

func _uno(q: Vector3, g: float, modo: String) -> Dictionary:
	var n := _rng.randi() % clases
	var a := {"n": n, "p": q, "g": g, "gm": g, "modo": modo, "f": _rng.randf(), "v": 0.0, "vm": _rng.randf_range(0.95, 1.45), "quieto": 1.0 if modo != "anda" else 0.0,
		"t": _rng.randf_range(4.0, 20.0), "b": q, "c": ROPA[_rng.randi() % ROPA.size()], "mira": 0.0, "esc": ESC[n] * _rng.randf_range(0.97, 1.03)}
	L.append(a)
	return a

func _nace(ya := false) -> void:
	var o := p.global_position
	# en bancos y sillas de los sectores cercanos
	if _rng.randf() < 0.35:
		for k: Vector2i in dis.detalle:
			if not _asientos.has(k):
				_asientos[k] = []
				var pz: Dictionary = dis._lee(k).get("piezas", {})
				for nom: String in ["silla", "banco"]:
					if pz.has(nom):
						var l: PackedFloat32Array = pz[nom][0]
						for i in range(0, l.size(), 8):
							_asientos[k].append([Vector3(l[i], l[i + 1], l[i + 2]), l[i + 3], nom])
			var S: Array = _asientos[k]
			if S.is_empty() or _rng.randf() < 0.5:
				continue
			var s: Array = S[_rng.randi() % S.size()]
			var ds := (s[0] as Vector3).distance_to(o)
			if _ocupado.has(s[0]) or ds > 45.0 or (not ya and (ds < 10.0 or _visto(s[0]))) or absf((s[0] as Vector3).y - alto(s[0] + Vector3(sin(s[1]), 0, cos(s[1])) * 1.0)) > 0.5:
				continue
			var a := _uno(s[0], s[1], "sienta")
			a.asiento = s[0]
			a.charla = _rng.randf() < 0.5
			_ocupado[s[0]] = true
			return
	for intento in 8:
		var an := _rng.randf() * TAU
		var r := _rng.randf_range(4.0 if ya else NACE.x, NACE.y)
		var q := o + Vector3(cos(an) * r, 0, sin(an) * r)
		var y := alto(q)
		if y == -INF or absf(y - o.y) > 30.0 or (not ya and _visto(Vector3(q.x, y, q.z))):
			continue
		q.y = y
		if L.any(func(e): return (e.p as Vector3).distance_squared_to(q) < 4.0):
			continue
		if _rng.randf() < 0.22:                # corrillo de dos o tres que charlan
			var m := _rng.randi_range(2, 3)
			var g0 := _rng.randf() * TAU
			var pu := []
			for i in m:
				var h := g0 + TAU * i / m
				var w := q + Vector3(sin(h), 0, cos(h)) * (0.70 if m == 2 else 0.85)
				if alto(w) == -INF:
					return
				pu.append([w, h + PI])
			for e: Array in pu:
				var c := _uno(Vector3(e[0].x, alto(e[0]), e[0].z), e[1] + _rng.randf_range(-0.25, 0.25), "charla")
				c.t = _rng.randf_range(25.0, 70.0)
			return
		var s2 := _rumbo_libre(q, _rng.randf() * TAU, 4.0)
		if s2.is_empty():
			continue
		var e1 := _uno(q, s2[1], "anda")
		e1.b = s2[0]
		var al := q + Vector3(cos(s2[1]), 0, -sin(s2[1])) * 0.75
		if _rng.randf() < 0.3 and recto(q, al):      # dos que pasean juntos
			var e2 := _uno(Vector3(al.x, alto(al), al.z), s2[1], "sigue")
			e2.con = e1
			e2.lado = 0.75
			e2.quieto = 0.0
		return

func _quita(a: Dictionary) -> void:
	if a.has("asiento"):
		_ocupado.erase(a.asiento)
	a.ido = true
	for i in L.size():
		if is_same(L[i], a):
			L.remove_at(i)
			return

# ---------------------------------------------------------------- lo que hacen con el atleta
func _cae(r: Dictionary) -> void:
	if float(r.get("impact", 0.0)) < 5.0:
		return
	var q := p.global_position
	for a in L:
		var d := (a.p as Vector3).distance_to(q)
		if d < 4.0 and a.modo in ["anda", "charla", "sigue"]:
			_aparta(a, q)

func _miran(r: float) -> void:
	for a in L:
		if a.modo in ["anda", "charla"] and float(a.mira) <= 0.0 and (a.p as Vector3).distance_to(p.global_position) < r and _rng.randf() < 0.7:
			a.mira = _rng.randf_range(2.0, 4.5)
			miradas += 1

func _aparta(a: Dictionary, q: Vector3) -> void:
	if a.modo == "huye":
		return
	var f := ObstacleSensor.flat((a.p as Vector3) - q)
	var g := atan2(f.x, f.z) if f.length() > 0.05 else _rng.randf() * TAU
	var s := _rumbo_libre(a.p, g, 3.0)
	if s.is_empty():
		return
	a.modo = "huye"
	a.b = s[0]
	a.gm = s[1]
	a.mira = 0.0
	sustos += 1

# ---------------------------------------------------------------- cada imagen
func _process(dt: float) -> void:
	if not is_instance_valid(p) or red.is_empty():
		return
	dt = minf(dt, 0.1)
	var o := p.global_position
	var vp := p.horizontal_velocity()
	_nacer -= dt
	if _nacer <= 0.0:
		_nacer = 0.25
		if L.size() < cuantos:
			_nace()
	_turno += 1
	var cn := 0
	var cs := Vector3.ZERO
	var ns := 0
	var U := []
	for n in clases:
		U.append([0, 0])
	for i in range(L.size() - 1, -1, -1):
		var a := L[i]
		var q: Vector3 = a.p
		var d := q.distance_to(o)
		if d > MUERE or (a.modo == "sigue" and a.con.get("ido", false)):
			if d > MUERE:
				_quita(a)
				continue
			a.modo = "anda"
			a.b = q
		if d < 25.0:
			cn += 1
			cs += q
		# lo lento, uno de cada cuatro fotogramas
		if (i + _turno) % 4 == 0 and d < 7.0 and a.modo != "huye" and a.modo != "sienta":
			var ha := ObstacleSensor.flat(q - o)
			if absf(o.y - q.y) < 2.2 and (d < 0.9 or (vp.length() > 3.0 and ha.length() < vp.length() * 0.9 and ha.normalized().dot(vp.normalized()) > 0.88)):
				_aparta(a, o)
		var vm := 0.0
		match String(a.modo):
			"anda", "huye":
				vm = float(a.vm) if a.modo == "anda" else 3.6
				if float(a.mira) > 0.0 and a.modo == "anda":
					a.mira = float(a.mira) - dt
					vm = 0.0
					a.gm = atan2(o.x - q.x, o.z - q.z)
				else:
					var f := Vector2((a.b as Vector3).x - q.x, (a.b as Vector3).z - q.z)
					if f.length() < 0.35:
						if a.modo == "huye":
							a.modo = "anda"
							a.mira = _rng.randf_range(1.0, 2.5)      # se vuelve a ver quién era
						var s := _rumbo_libre(q, a.gm, _rng.randf_range(3.0, 6.0))
						if s.is_empty():
							_quita(a)
							continue
						a.b = s[0]
						f = Vector2((a.b as Vector3).x - q.x, (a.b as Vector3).z - q.z)
					a.gm = atan2(f.x, f.y)
			"sigue":
				var e: Dictionary = a.con
				var t: Vector3 = (e.p as Vector3) + Vector3(cos(e.g), 0, -sin(e.g)) * float(a.lado)
				var f2 := Vector2(t.x - q.x, t.z - q.z)
				vm = clampf(f2.length() * 2.0, 0.0, float(e.v) + 0.8) if float(e.v) > 0.1 or f2.length() > 0.6 else 0.0
				a.gm = float(e.g) if f2.length() < 0.5 else atan2(f2.x, f2.y)
			"charla":
				if float(a.mira) > 0.0:
					a.mira = float(a.mira) - dt
				a.t = float(a.t) - dt
				if float(a.t) <= 0.0:
					a.modo = "anda"
					a.b = q
		a.v = move_toward(float(a.v), vm, dt * (6.0 if a.modo == "huye" else 2.2))
		a.g = lerp_angle(float(a.g), float(a.gm), minf(dt * (9.0 if a.modo == "huye" else 4.5), 1.0))
		if float(a.v) > 0.02:
			var n := q + Vector3(sin(a.g), 0, cos(a.g)) * float(a.v) * dt
			var y := alto(n)
			if y != -INF:
				n.y = lerpf(q.y, y, minf(dt * 9.0, 1.0))
				a.p = n
			else:
				a.gm = float(a.gm) + PI * 0.5
				a.b = q
		a.quieto = move_toward(float(a.quieto), 1.0 if float(a.v) < 0.15 and a.modo != "sienta" else 0.0, dt * 4.0)
		var an: Array = ANDA
		var paso := float(a.v) / 0.95
		match String(a.modo):
			"sienta":
				an = SENTADO_CHARLA if a.charla else SENTADO
				paso = 1.0
			"charla":
				an = CHARLA
				paso = 1.0
				a.quieto = 1.0 if float(a.mira) > 0.0 else 0.0
			"huye":
				if float(a.v) > 2.0:
					an = CORRE
					paso = float(a.v) / 6.0 + 0.35
		if float(a.quieto) > 0.6 and an == ANDA:
			paso = float(ANDA[2]) / float(ESPERA[2])
		a.f = fposmod(float(a.f) + dt * paso / float(an[2]), 1.0)
		if _som and d < 32.0 and ns < 80 and a.modo != "sienta":
			_som.set_instance_transform(ns, Transform3D(Basis(), (a.p as Vector3) + Vector3.UP * 0.03))
			ns += 1
		var cual := 0 if d < CERCA else 1
		var u: Array = U[a.n]
		if u[cual] < 24:
			var par: Array = _mm[a.n][cual]
			var mm: MultiMesh = par[0]
			mm.set_instance_transform(u[cual], Transform3D(Basis(Vector3.UP, a.g).scaled(Vector3.ONE * float(a.esc)), a.p))
			mm.set_instance_custom_data(u[cual], Color(an[0], an[1], a.f, a.quieto))
			mm.set_instance_color(u[cual], a.c)
			u[cual] += 1
	if _som:
		_som.visible_instance_count = ns
	cerca_n = cn
	if cn > 0:
		centro = cs / cn
	for n in clases:
		for cual in 2:
			var par: Array = _mm[n][cual]
			(par[0] as MultiMesh).visible_instance_count = U[n][cual]
			(par[1] as MultiMeshInstance3D).visible = U[n][cual] > 0

## Al entrar en el barrio la calle ya tiene gente
func puebla() -> void:
	for i in cuantos * 3:
		if L.size() >= cuantos:
			break
		_nace(true)
