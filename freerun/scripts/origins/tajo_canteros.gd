class_name TajoCanteros
extends Node3D
## EL TAJO DE LOS ANCESTRALES · al norte del Foro, en el eje del Obelisco. La cantera de donde salieron las
## columnas del Templo: una portada a medio tallar en el acantilado, con sus tambores y su grúa. Por ella entraban
## los canteros, y por ella se llega a la Sala del Salto (SalaSalto).
## La sala vive aparte, lejos: dentro no se dibujan las ruinas y fuera no se dibuja la sala.

const SITIO := Vector3(20.0, 0.0, -62.0)
const SALA := Vector3(420.0, 0.0, -300.0)
const VUELTA := Vector3(20.0, 0.1, -56.5)      # delante de la portada, mirando al Obelisco
const PASO := 0.55                             # tamaño de las caras de la roca
const ESC := {"wall": 2.6, "trim": 1.7, "floor": 1.9, "wood": 1.3, "rubble": 2.4, "m_cliff": 7.0, "iron": 1.0, "dark": 1.0}

const PREMIO := {        # logro -> [título, detalle, monedas, XP]
	"parejas": ["LAS PAREJAS", "Cada columna sube a su pareja", 0, 40], "rueda": ["EL LABERINTO SE ABRE", "Míralo desde aquí arriba antes de bajar", 0, 40],
	"sello": ["SELLO 1 · SALTO", "Se abre el paso de vuelta a la puerta", 150, 250], "espigas": ["LAS ESPIGAS", "Cinco apoyos, un pie en cada uno", 40, 80],
	"cork": ["LA LOSA DEL CORK", "La hornacina se abre", 40, 80], "K01": ["COFRE DE LA GALERÍA", "", 60, 30], "K02": ["COFRE DEL RINCÓN", "", 70, 30],
	"K03": ["COFRE ANCESTRAL", "", 80, 40], "K05": ["COFRE DE LAS LANZAS", "", 50, 30], "M1": ["MONEDA 1 · EL SALTO", "Colección de los Ancestrales", 25, 30],
	"M2": ["MONEDA 2 · EL BARRO", "Estaba en el Palomar del Sello", 25, 30], "R13": ["RELIQUIA 13 · LA MANO ANCESTRAL", "La Cripta Ancestral", 100, 120]}
const AVISO := {"firma1": "PRIMERA FIRMA", "firma2": "SEGUNDA FIRMA · SE ABRE EL CORREDOR", "firma3": "¡CORRE!", "huida": "TERCERA FIRMA"}

var run: RuinasRun
var sala: SalaSalto
var dentro := false
var marcas := {}
var _st := {}
var _r := RandomNumberGenerator.new()
var _cuerpo: StaticBody3D
var _sello: StandardMaterial3D
var _fuera: Environment
var _aqui := ""
var _visto := false
var _ambiente: AudioStreamPlayer
var _gota := 3.0

func montar(r: RuinasRun, m: Dictionary) -> void:
	run = r
	marcas = m
	position = SITIO
	_r.seed = 27
	_cuerpo = StaticBody3D.new()
	add_child(_cuerpo)
	_abre_limite()
	_roca()
	_portada()
	_cantera()
	_calzada()
	_cierra()

# ------------------------------------------------------------------ piedra con el acabado del mapa

var _proy := Vector3.ZERO                      # en la roca, la proyección de cada cara entera
func _capa(mat: String) -> SurfaceTool:
	if not _st.has(mat):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st[mat] = s
	return _st[mat]

func _tono(mat: String) -> float:
	return float(_r.randi_range(4, 27)) + (_r.randf_range(0.1, 0.45) if mat == "wall" else 0.0)

func _pon(st: SurfaceTool, mat: String, p: Vector3, n: Vector3, tono: float, off: Vector2, luz: float, suc: float, musgo: float) -> void:
	var a := (_proy if _proy != Vector3.ZERO else n).abs()
	var uv := Vector2(p.x, p.z) if a.y >= a.x and a.y >= a.z else (Vector2(p.z, -p.y) if a.x > a.z else Vector2(p.x, -p.y))
	st.set_normal(n)
	st.set_uv(uv / float(ESC.get(mat, 2.0)) + off)
	st.set_uv2(Vector2(tono, suc))
	var c := (0.28 if n.y > 0.6 else (0.12 if n.y < -0.5 else 0.24)) * luz * (0.72 + 0.28 * clampf(p.y / 1.2, 0.0, 1.0) if n.y < 0.6 else 1.0)
	st.set_color(Color(c, c * 0.93, c * 0.95, musgo * (1.0 if p.y < 1.0 or n.y > 0.6 else 0.45)))
	st.add_vertex(p)

func _tri(st: SurfaceTool, mat: String, q: Array, nn: Array, fuera: Vector3, tono: float, off: Vector2, luz: float, suc: float, musgo: float) -> void:
	var g: Vector3 = (q[1] - q[0]).cross(q[2] - q[0])
	var o := [0, 1, 2] if g.dot(fuera) < 0.0 else [0, 2, 1]           # Godot: cara delantera en sentido horario
	for i: int in o: _pon(st, mat, q[i], nn[i], tono, off, luz, suc, musgo)

## Sillar de cantos matados. giro alrededor de Y, o una base entera.
func _piedra(c: Vector3, t: Vector3, mat: String, giro: Variant = 0.0, solido := false, luz := 1.0, musgo := 0.12, canto := 0.05) -> void:
	var b: Basis = giro if giro is Basis else Basis(Vector3.UP, float(giro))
	var st := _capa(mat)
	var h := t * 0.5
	var bv := minf(canto, minf(h.x, minf(h.y, h.z)) * 0.45)
	var tono := _tono(mat)
	var off := Vector2(_r.randf(), _r.randf())
	var suc := _r.randf_range(0.12, 0.4)
	var P := func(s: Vector3, e: int) -> Vector3:
		var q := s * (h - Vector3.ONE * bv)
		q[e] = s[e] * h[e]
		return c + b * q
	var esq := []
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]: esq.append(Vector3(x, y, z))
	var N := [b.x, b.y, b.z]
	for e in 3:
		var u := (e + 1) % 3
		var v := (e + 2) % 3
		for s: float in [-1.0, 1.0]:
			var q := []
			for w: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var k := Vector3.ZERO
				k[e] = s; k[u] = w.x; k[v] = w.y
				q.append(P.call(k, e))
			var n: Vector3 = N[e] * s
			_tri(st, mat, [q[0], q[1], q[2]], [n, n, n], n, tono, off, luz, suc, musgo)
			_tri(st, mat, [q[0], q[2], q[3]], [n, n, n], n, tono, off, luz, suc, musgo)
			for s2: float in [-1.0, 1.0]:                             # canto entre las caras e y u
				var k0 := Vector3.ZERO
				k0[e] = s; k0[u] = s2; k0[v] = -1.0
				var k1 := k0
				k1[v] = 1.0
				var n2: Vector3 = N[u] * s2
				var f := n + n2
				var a: Vector3 = P.call(k0, e); var a1: Vector3 = P.call(k1, e); var d: Vector3 = P.call(k0, u); var d1: Vector3 = P.call(k1, u)
				_tri(st, mat, [a, a1, d1], [n, n, n2], f, tono, off, luz, suc, musgo)
				_tri(st, mat, [a, d1, d], [n, n2, n2], f, tono, off, luz, suc, musgo)
	for s: Vector3 in esq:
		_tri(st, mat, [P.call(s, 0), P.call(s, 1), P.call(s, 2)], [N[0] * s.x, N[1] * s.y, N[2] * s.z], b * s, tono, off, luz, suc, musgo)
	if solido: _caja(c, t, b)

func _caja(c: Vector3, t: Vector3, b := Basis()) -> void:
	var s := CollisionShape3D.new()
	var x := BoxShape3D.new()
	x.size = t
	s.shape = x
	s.transform = Transform3D(b, c)
	_cuerpo.add_child(s)

## Tambor de columna, de pie o tumbado, con el canto redondeado
func _tambor(c: Vector3, r0: float, r1: float, alto: float, mat := "trim", b := Basis(), solido := false, luz := 1.0) -> void:
	var st := _capa(mat)
	var tono := _tono(mat)
	var off := Vector2(_r.randf(), _r.randf())
	var suc := _r.randf_range(0.15, 0.4)
	var n := 22
	var aro := [[r0 - 0.04, -alto * 0.5], [r0, -alto * 0.5 + 0.04], [r1, alto * 0.5 - 0.04], [r1 - 0.04, alto * 0.5]]
	for i in n:
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var a1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		for j in 3:
			var q0 := c + b * (a * float(aro[j][0]) + Vector3.UP * float(aro[j][1]))
			var q1 := c + b * (a1 * float(aro[j][0]) + Vector3.UP * float(aro[j][1]))
			var q2 := c + b * (a1 * float(aro[j + 1][0]) + Vector3.UP * float(aro[j + 1][1]))
			var q3 := c + b * (a * float(aro[j + 1][0]) + Vector3.UP * float(aro[j + 1][1]))
			_tri(st, mat, [q0, q1, q2], [b * a, b * a1, b * a1], b * (a + a1), tono, off, luz, suc, 0.15)
			_tri(st, mat, [q0, q2, q3], [b * a, b * a1, b * a], b * (a + a1), tono, off, luz, suc, 0.15)
		for s: float in [-1.0, 1.0]:
			var y := Vector3.UP * s * alto * 0.5
			var r := (r0 if s < 0.0 else r1) - 0.04
			_tri(st, mat, [c + b * y, c + b * (a * r + y), c + b * (a1 * r + y)], [b * Vector3.UP * s, b * Vector3.UP * s, b * Vector3.UP * s], b * Vector3.UP * s, tono, off, luz, suc, 0.2)
	if solido:
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = maxf(r0, r1); cy.height = alto
		cs.shape = cy
		cs.transform = Transform3D(b, c)
		_cuerpo.add_child(cs)

func _cierra() -> void:
	for mat: String in _st:
		var st: SurfaceTool = _st[mat]
		st.index()
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = run.plaza.material(mat)
		add_child(mi)
	_st.clear()

# ------------------------------------------------------------------ la obra

## El muro invisible del norte se abre delante del tajo y se prolonga por los lados hasta el acantilado.
func _abre_limite() -> void:
	for b: Node in run.plaza.get_children():
		if not b is StaticBody3D: continue
		for s: Node in b.get_children():
			if s is CollisionShape3D and s.shape is BoxShape3D and absf(s.position.z + 56.0) < 0.2 and s.shape.size.x > 60.0 and s.shape.size.z < 3.0:
				var x0: float = s.position.x - s.shape.size.x * 0.5
				var x1: float = s.position.x + s.shape.size.x * 0.5
				s.disabled = true
				for q: Array in [[x0, SITIO.x - 12.0], [SITIO.x + 12.0, x1]]:
					_caja(Vector3((float(q[0]) + float(q[1])) * 0.5, s.position.y, -56.0) - SITIO, Vector3(float(q[1]) - float(q[0]), 38.0, 2.0))
	for s: float in [-1.0, 1.0]: _caja(Vector3(12.5 * s, 11.0, 0.0), Vector3(1.0, 38.0, 13.0))
	_caja(Vector3(0, 24.0, -4.0), Vector3(26.0, 20.0, 1.0))
	_caja(Vector3(0, -0.5, -4.0), Vector3(26.0, 1.0, 22.0))              # el suelo sigue hasta la portada

func _ruido(p: Vector3) -> float:
	return sin(p.x * 0.9 + p.y * 1.7) * 0.4 + sin(p.y * 0.75 - p.z * 1.3 + 2.0) * 0.5 + sin(p.x * 2.7 + p.z * 2.1 + p.y * 0.6) * 0.22 + sin(p.y * 4.1 + p.x * 3.3) * 0.12

## La roca del acantilado, que avanza a los dos lados y por encima de la portada
func _roca() -> void:
	var linea := [Vector2(-17, -9), Vector2(-14, -3.5), Vector2(-10.5, 0.4), Vector2(-7.2, 1.0), Vector2(-6.3, 0.2), Vector2(-6.2, -1.7), Vector2(6.2, -1.7), Vector2(6.3, 0.2), Vector2(7.4, 1.2), Vector2(10.5, 0.3), Vector2(14, -4), Vector2(17, -9)]
	var pie := []
	for i in linea.size() - 1:
		var l: float = linea[i].distance_to(linea[i + 1])
		var n := maxi(ceili(l / PASO), 1)
		for j in n: pie.append([(linea[i] as Vector2).lerp(linea[i + 1], float(j) / n), i == 5])
	pie.append([linea[-1], false])
	var filas := 32
	var pts := []
	for q: Array in pie:
		var col := []
		var v: Vector2 = q[0]
		for f in filas + 1:
			var y := 16.5 * f / filas
			var cae := smoothstep(9.0, 16.5, y)
			var p := Vector3(v.x * (1.0 - 0.12 * cae), y, v.y - 7.0 * cae * cae)
			if q[1]: p.z -= 0.75 * (1.0 - smoothstep(10.0, 12.0, y))
			var libre: bool = q[1] or absf(v.x) < 6.35                 # junto a la obra la roca está cortada a cincel
			var w := 0.12 if libre and y < 10.6 else 1.0
			col.append(p + Vector3(_ruido(p + Vector3(7, 0, 3)) * 0.5, _ruido(Vector3(p.z, p.x, p.y)) * 0.3, _ruido(p) * 0.85 + absf(sin(p.y * 0.9 + p.x * 0.35)) * 0.35) * w)
		pts.append(col)
	var st := _capa("m_cliff")
	var cara := PackedVector3Array()
	var nor := []                                                      # normales suaves de la malla
	for i in pts.size():
		var col := []
		for f in filas + 1:
			var dx: Vector3 = pts[mini(i + 1, pts.size() - 1)][f] - pts[maxi(i - 1, 0)][f]
			var dy: Vector3 = pts[i][mini(f + 1, filas)] - pts[i][maxi(f - 1, 0)]
			col.append(dx.cross(dy).normalized())
		nor.append(col)
	for i in pts.size() - 1:
		for f in filas:
			if pie[i][1] and f < 9: continue                           # el vano
			var q := [pts[i][f], pts[i + 1][f], pts[i + 1][f + 1], pts[i][f + 1]]
			var m := [nor[i][f], nor[i + 1][f], nor[i + 1][f + 1], nor[i][f + 1]]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var a := [q[t[0]], q[t[1]], q[t[2]]]
				var n: Vector3 = (a[1] - a[0]).cross(a[2] - a[0]).normalized()
				var vv := []
				_proy = n
				for k: int in t: vv.append((n * 0.35 + m[k]).normalized())
				_tri(st, "m_cliff", a, vv, n, 15.0, Vector2.ZERO, 0.95, 0.05, 0.40)
				cara.append_array(a)
	_proy = Vector3.ZERO
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(cara)
	sh.backface_collision = true
	cs.shape = sh
	_cuerpo.add_child(cs)

func _portada() -> void:
	var z := -1.5
	# hiladas de sillares a los dos lados del vano; arriba, el muro está sin terminar
	var y := 0.0
	var f := 0
	while y < 9.6:
		var h: float = [0.62, 0.55, 0.7, 0.58][f % 4]
		for s: float in [-1.0, 1.0]:
			var x := 2.2 if y < 4.9 else 0.0
			var tope := 6.25
			while x < tope - 0.1:
				var l := minf(_r.randf_range(0.8, 1.5), tope - x)
				if tope - x - l < 0.4: l = tope - x
				if y > 7.6 and _r.randf() < (y - 7.4) * 0.24: x += l; continue           # faltan: nunca se pusieron
				_piedra(Vector3(s * (x + l * 0.5), y + h * 0.5, z + _r.randf_range(-0.03, 0.03)), Vector3(l - 0.012, h - 0.012, 0.9), "trim", 0.0, false, 0.95, 0.14, 0.035)
				x += l
		y += h
		f += 1
	for s: float in [-1.0, 1.0]: _caja(Vector3(s * 4.25, 4.8, z), Vector3(4.1, 9.6, 0.9))
	_caja(Vector3(0, 7.3, z), Vector3(4.6, 5.0, 0.9))
	# vano: jambas profundas, dintel de una pieza y el sello encima
	for s: float in [-1.0, 1.0]:
		for i in 3: _piedra(Vector3(s * 1.85, 0.66 + 1.32 * i, z + 0.2), Vector3(0.86, 1.31, 1.7), "trim", 0.0, true, 0.9, 0.18)
		_piedra(Vector3(s * 1.85, 0.22, z + 0.35), Vector3(1.1, 0.44, 1.9), "trim", 0.0, true, 0.9, 0.3)
	_piedra(Vector3(0, 4.42, z + 0.3), Vector3(5.4, 0.92, 1.9), "trim", 0.0, true, 1.0, 0.1, 0.07)
	_piedra(Vector3(0, 5.03, z + 0.42), Vector3(5.9, 0.3, 2.2), "trim", 0.0, true, 1.0, 0.25, 0.06)
	_tambor(Vector3(0, 6.55, z + 0.5), 1.05, 0.98, 0.3, "trim", Basis(Vector3.RIGHT, PI * 0.5))
	_sello = StandardMaterial3D.new()
	_sello.albedo_color = Color(0.2, 0.19, 0.17)
	_sello.emission_enabled = true
	_sello.emission = Color(0.25, 0.78, 1.0)
	_sello.emission_energy_multiplier = 0.0
	_sello.roughness = 0.8
	var aro := TorusMesh.new()
	aro.inner_radius = 0.62; aro.outer_radius = 0.74
	SealTemple.mesh_node(self, aro, _sello, Vector3(0, 6.55, z + 0.66)).rotation.x = PI * 0.5
	for a in 7:                                          # siete rayos, uno por sala; el primero es el del Salto
		var b := BoxMesh.new()
		b.size = Vector3(0.07, 0.3, 0.05)
		var m := _sello if a == 0 else _apagado()
		var w := SealTemple.mesh_node(self, b, m, Vector3.ZERO)
		w.transform = Transform3D(Basis(Vector3.BACK, -TAU * a / 7), Vector3(0, 6.55, z + 0.66)) * Transform3D(Basis(), Vector3(0, 0.36, 0))
	if marcas.has("sello"): _sello.emission_energy_multiplier = 3.0
	# dentro: pasillo excavado que tuerce hacia lo oscuro
	for i in 6:
		_piedra(Vector3(0, -0.04, z - 0.5 - 1.0 * i), Vector3(3.0, 0.12, 0.99), "floor", 0.0, false, maxf(0.9 - 0.2 * i, 0.12), 0.05, 0.02)
		for s: float in [-1.0, 1.0]:
			for j in 4: _piedra(Vector3(s * 1.72, 0.5 + 1.0 * j, z - 0.9 - 1.0 * i), Vector3(0.6, 0.99, 0.99), "rubble", 0.0, false, maxf(0.75 - 0.18 * i, 0.08), 0.0, 0.05)
		_piedra(Vector3(0, 4.2, z - 0.9 - 1.0 * i), Vector3(4.0, 0.5, 0.99), "rubble", 0.0, false, maxf(0.5 - 0.14 * i, 0.06), 0.0, 0.05)
	for s: float in [-1.0, 1.0]: _caja(Vector3(s * 1.72, 2.0, z - 3.4), Vector3(0.6, 4.4, 6.4))
	_caja(Vector3(0, 4.2, z - 3.4), Vector3(4.0, 0.5, 6.4))
	_caja(Vector3(0, 2.0, z - 6.7), Vector3(4.0, 4.4, 0.4))
	_piedra(Vector3(0, 2.0, z - 6.5), Vector3(3.4, 4.4, 0.3), "dark")
	# columna del oeste, acabada; la del este se quedó en el bloque
	for s: float in [-1.0, 1.0]:
		_piedra(Vector3(s * 4.4, 0.25, 0.1), Vector3(1.9, 0.5, 1.9), "trim", 0.0, true, 1.0, 0.3)
	var yy := 0.5
	_tambor(Vector3(-4.4, yy + 0.16, 0.1), 0.86, 0.8, 0.32)
	yy += 0.32
	for i in 5:
		_tambor(Vector3(-4.4, yy + 0.62, 0.1), 0.68 - 0.022 * i, 0.68 - 0.022 * (i + 1), 1.23, "trim", Basis(Vector3.UP, i * 0.8))
		yy += 1.24
	_tambor(Vector3(-4.4, yy + 0.2, 0.1), 0.58, 0.86, 0.4)
	_piedra(Vector3(-4.4, yy + 0.6, 0.1), Vector3(1.9, 0.42, 1.9), "trim")
	_piedra(Vector3(-4.4, yy + 1.15, -0.35), Vector3(2.3, 0.7, 2.4), "trim", 0.0, true)
	_caja(Vector3(-4.4, yy * 0.5 + 0.3, 0.1), Vector3(1.25, yy, 1.25))
	_tambor(Vector3(4.4, 1.12, 0.1), 0.7, 0.68, 1.23)
	_piedra(Vector3(4.4, 2.5, 0.1), Vector3(1.44, 1.5, 1.44), "trim", 0.0, false, 1.0, 0.1, 0.16)      # a medio redondear
	_piedra(Vector3(4.42, 4.0, 0.08), Vector3(1.56, 1.48, 1.56), "trim", 0.06, false, 1.0, 0.1, 0.05)
	_caja(Vector3(4.4, 2.6, 0.1), Vector3(1.4, 4.3, 1.4))
	# pebeteros: los únicos fuegos del norte, para que se vea desde el Foro que aquí hay algo
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 2.9, 0, 1.0)
		_piedra(p + Vector3.UP * 0.5, Vector3(0.6, 1.0, 0.6), "trim", 0.0, true)
		_tambor(p + Vector3.UP * 1.12, 0.22, 0.42, 0.26)
		llama(self, p + Vector3.UP * 1.7, 1.15)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.2, 0.6)
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 2.4
	l.omni_range = 9.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	add_child(l)

## Llama animada de un pebetero (también la usa la sala)
static func llama(padre: Node3D, p: Vector3, alto: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(alto * 0.8, alto)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ruinas/fuego.gdshader")
	SealTemple.mesh_node(padre, q, m, p).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _apagado() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.19, 0.17)
	m.roughness = 0.9
	return m

## Lo que dejaron el último día: tambores a medio llevar, sillares apilados y la grúa de madera
func _cantera() -> void:
	var tumbado := Basis(Vector3.BACK, PI * 0.5)
	_tambor(Vector3(8.2, 0.68, 5.2), 0.7, 0.7, 1.24, "trim", Basis(Vector3.UP, 0.4) * tumbado, true)
	_tambor(Vector3(8.9, 0.68, 7.1), 0.7, 0.68, 1.24, "trim", Basis(Vector3.UP, 0.25) * tumbado, true)
	_tambor(Vector3(-8.0, 0.6, 4.6), 0.72, 0.7, 1.24, "trim", Basis(), true)
	for i in 2: _piedra(Vector3(8.2 + 0.1 * i, 0.08, 4.2 + 3.9 * i), Vector3(2.6, 0.16, 0.2), "wood", 0.35)
	for q: Array in [[-9.3, 0.35, 6.4, 0.1], [-7.9, 0.35, 6.7, -0.06], [-8.7, 1.05, 6.5, 0.2]]:
		_piedra(Vector3(q[0], q[1], q[2]), Vector3(1.35, 0.7, 0.8), "trim", float(q[3]), true, 1.0, 0.25)
	# la grúa: dos pies en A, viga y polea, con el sillar que nunca subió todavía colgado
	var g := Vector3(7.4, 0, 2.2)
	for s: float in [-1.0, 1.0]:
		_viga(g + Vector3(s * 1.1, 0, 0.9), g + Vector3(s * 0.12, 5.6, 0.0), 0.2)
	_viga(g + Vector3(0, 0, -1.9), g + Vector3(0, 5.6, 0.0), 0.18)
	_viga(g + Vector3(0.75, 1.9, 0.6), g + Vector3(-0.75, 1.9, 0.6), 0.13)
	_viga(g + Vector3(0.6, 5.5, 0.0), g + Vector3(-2.1, 6.0, 0.0), 0.2)
	_tambor(g + Vector3(-2.0, 5.72, 0), 0.2, 0.2, 0.12, "wood", Basis(Vector3.RIGHT, PI * 0.5))
	_viga(g + Vector3(-2.0, 5.6, 0), g + Vector3(-2.0, 3.55, 0), 0.05, "iron")
	_piedra(g + Vector3(-2.0, 3.1, 0), Vector3(1.0, 0.7, 0.8), "trim", 0.3, true)
	for s: float in [-1.0, 1.0]: _piedra(g + Vector3(-2.0 + 0.3 * s, 3.1, 0), Vector3(0.05, 0.76, 0.86), "iron", 0.3, false, 1.0, 0.0, 0.01)
	# la pared del tajo guarda las huellas de las cuñas: filas de agujeros junto a los bloques que ya sacaron
	for i in 9:
		_piedra(Vector3(-9.0 + 0.34 * i, 0.05 + 0.08 * _r.randf(), 2.4 + 0.12 * sin(i * 2.0)), Vector3(0.14, 0.14, 0.2), "rubble", _r.randf(), false, 0.9, 0.0, 0.03)
	for i in 14:
		var t := _r.randf_range(0.14, 0.38)
		_piedra(Vector3(_r.randf_range(-10, 10), t * 0.25, _r.randf_range(2.2, 8.0)), Vector3(t * 1.3, t, t), "rubble", Basis(Vector3.UP, _r.randf() * TAU) * Basis(Vector3.RIGHT, _r.randf_range(-0.4, 0.4)), false, 1.0, 0.2, 0.04)

func _viga(a: Vector3, b: Vector3, g: float, mat := "wood") -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var bb := Basis(x, d, x.cross(d))
	_piedra((a + b) * 0.5, Vector3(g, a.distance_to(b), g), mat, bb, g > 0.12, 1.0, 0.0, 0.02)

## Calzada de losas comida por la hierba, del borde del foso a la portada: lleva la vista y los pies
func _calzada() -> void:
	var z := 24.5
	while z > -0.6:
		var l := _r.randf_range(0.8, 1.2)
		var x := -1.9
		while x < 1.8:
			var a := minf(_r.randf_range(0.8, 1.3), 1.9 - x)
			if _r.randf() > 0.1 + 0.022 * maxf(z, 0.0):
				_piedra(Vector3(x + a * 0.5, -0.03 + _r.randf() * 0.025, z - l * 0.5), Vector3(a - 0.03, 0.14, l - 0.03), "floor", _r.randf_range(-0.02, 0.02), false, 1.0, 0.2 + 0.012 * z, 0.03)
			x += a
		z -= l

# ------------------------------------------------------------------ entrar y salir

## Dentro: el mismo sol, que entra por los huecos del techo, y penumbra cálida en vez de la luz del cielo
func _env() -> Environment:
	var e: Environment = _fuera.duplicate()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.5, 0.42)
	e.ambient_light_energy = 0.62
	e.ambient_light_sky_contribution = 0.0
	e.tonemap_exposure = 0.95
	e.fog_enabled = true
	e.fog_light_color = Color(0.3, 0.22, 0.15)
	e.fog_sky_affect = 0.0
	e.fog_density = 0.004
	return e

func _sala() -> void:
	if sala: return
	sala = SalaSalto.new()
	sala.position = SALA
	run.root.add_child(sala)
	sala.setup(run.player)
	sala.recuerda(marcas)
	sala.suena.connect(run._on_sound)
	sala.voz.connect(func(l): run.hud.talk(l))
	sala.pista.connect(func(t): run.hud.hint(t))
	sala.logro.connect(_logro)

func _cambia(d: bool) -> void:
	dentro = d
	var g := run.game
	if d:
		_sala()
		_fuera = g.env.environment
		g.env.environment = _env()
	else:
		g.env.environment = _fuera
	for n: Node3D in [run.plaza, run.mec, run.agua, run.ext, self]: n.visible = not d
	run._haz.visible = not d and bool(RuinasRun.hecho().get("done", false))
	sala.visible = d
	sala.process_mode = Node.PROCESS_MODE_INHERIT if d else Node.PROCESS_MODE_DISABLED
	_sonido(d)

func entra() -> void:
	run._fade(func():
		_cambia(true)
		_aqui = ""
		run.cp = [SALA + Vector3(14.6, 0.1, 6.5), Vector3.LEFT]
		run._go(run.cp)
		run._en_tajo(true)
		run._objetivo()
		run.hud.title_card("SALA DEL SALTO", "Templo de los Siete Sellos · Sala 1")
		run.cuenta("r_sala"))

func sale() -> void:
	run._fade(func():
		_cambia(false)
		run.cp = [VUELTA, Vector3.BACK]
		run._go(run.cp)
		run._guarda()
		run._objetivo())

## Al desmontar la región con el atleta dentro.
func suelta() -> void:
	if _ambiente: _ambiente.stop()

func _logro(id: String) -> void:
	if AVISO.has(id): run.hud.flash(AVISO[id])
	if PREMIO.has(id):
		var p: Array = PREMIO[id]
		if int(p[2]): SaveData.add_coins(int(p[2]))
		SaveData.add_xp(int(p[3]))
		var gana := ("   +%d MONEDAS" % p[2] if int(p[2]) else "") + "   +%d XP" % p[3]
		if id in ["sello", "R13", "parejas", "rueda", "espigas", "cork"]: run.hud.title_card(p[0], String(p[1]) + gana)
		else:
			run.hud.flash(p[0])
			run.hud.hint((String(p[1]) + gana).strip_edges())
		run._sfx("levelup" if id == "sello" else "chime", 0.9, 1.0)
	for e: String in {"parejas": ["r_parejas", "r_eco"], "R13": ["r_cantero"], "sello": ["r_sello1"]}.get(id, []): run.cuenta(e)
	if id == "sello": _sello.emission_energy_multiplier = 3.0
	run._guarda()
	run._objetivo()

func cerca(p: Vector3) -> bool: return absf(p.x - SITIO.x) < 11.0 and p.z < -51.0 and p.z > -70.0 and p.y < 3.0

## Un paso de la región. Devuelve true si el atleta está dentro del Templo (lo de fuera no cuenta).
func tick(dt: float) -> bool:
	var p: Vector3 = run.player.global_position
	if not dentro:
		if cerca(p):
			if not _visto:
				_visto = true
				run.hud.title_card("EL TAJO DE LOS ANCESTRALES", "De aquí salieron las columnas del Templo")
				run.cuenta("r_tajo")
			if run.cp[0] != VUELTA and run.player.state == PlayerController.State.GROUND and p.z > -60.0:
				run.cp = [VUELTA, Vector3.FORWARD]
				run._en_tajo(true)
			if not run._busy and absf(p.x - SITIO.x) < 1.6 and p.z < SITIO.z - 4.2:
				entra()
		return false
	if run._busy: return true
	var q := sala.to_local(p)
	if sala.fuera(q):
		sale()
		return true
	if q.y < -12.0:
		run._fall()
		return true
	if run.player.state == PlayerController.State.GROUND:
		for c: Array in sala.puntos():
			if (c[0] == "" or sala.hechos.has(c[0])) and q.distance_to(c[1]) < float(c[2]) and _aqui != str(c[3]):
				_aqui = str(c[3])
				run.cp = [SALA + c[3] + Vector3.UP * 0.1, c[4]]
				if c[5] != "": run.hud.flash(c[5])
	_gota -= dt
	if _gota < 0.0:                                      # el aljibe gotea
		_gota = randf_range(2.5, 6.0)
		run._sfx("pickup", 0.06, randf_range(1.6, 2.1))
	run._objetivo()
	return true

func objetivo() -> Array: return sala.objetivo().slice(0, 2)

func marca() -> Variant:
	var o = sala.objetivo()[2]
	return SALA + o if o != null else null

# ------------------------------------------------------------------ sonido de la nave: aire en un sitio grande

func _sonido(on: bool) -> void:
	if _ambiente == null:
		_ambiente = AudioStreamPlayer.new()
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = 11025
		var n := 11025 * 5
		var d := PackedByteArray()
		d.resize(n * 2)
		var a := 0.0
		var b := 0.0
		for i in n:
			a += (_r.randf_range(-1.0, 1.0) - a) * 0.035
			b += (a - b) * 0.05
			var t := float(i) / n
			var v := b * 5.0 * (0.75 + 0.25 * sin(TAU * t * 2.0)) + 0.06 * sin(TAU * 275.0 * t) + 0.035 * sin(TAU * 412.0 * t)
			d.encode_s16(i * 2, int(clampf(v * minf(minf(t, 1.0 - t) * 40.0, 1.0) * 0.5 + v * 0.5, -1.0, 1.0) * 9000.0))
		w.data = d
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
		_ambiente.stream = w
		_ambiente.volume_db = -17.0
		add_child(_ambiente)
	if on: _ambiente.play()
	else: _ambiente.stop()
