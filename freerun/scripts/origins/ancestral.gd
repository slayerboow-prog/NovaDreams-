class_name Ancestral
extends Node3D
## Un Ancestral, esculpido: la figura encapuchada de túnica y manto, con los brazos abiertos, el halo,
## los anillos que giran a su alrededor y una galaxia en el pecho y en la mano. Mide 10 de alto (sin el halo)
## y mira hacia +Z; quien lo pone lo escala y lo gira.   Ancestral.crea(pose)
## pose 0: los dos brazos abiertos, ofreciendo · 1: un brazo en alto con el astro · 2: como la 0, más abierto

const TUNICA := Color(0.085, 0.09, 0.14, 0.0)
const MANTO := Color(0.80, 0.72, 0.60, 0.0)
const ORO := Color(1.0, 0.70, 0.28, 1.0)
const LUZ := Color(1.0, 0.88, 0.6)
const ROCA := Color(0.17, 0.15, 0.16, 0.0)

## alto, radio a lo ancho, radio de fondo, cuánto pliegue
const CUERPO := [[0.0, 4.9, 3.7, 0.16], [0.8, 4.0, 3.05, 0.16], [2.0, 3.05, 2.35, 0.14], [3.4, 2.35, 1.8, 0.11], [4.8, 1.85, 1.35, 0.08],
	[5.8, 1.8, 1.25, 0.05], [6.8, 2.0, 1.3, 0.03], [7.5, 2.1, 1.2, 0.02], [7.9, 1.5, 0.98, 0.0], [8.25, 0.85, 0.72, 0.0]]
const CAPUCHA := [[0.0, 1.02], [0.12, 1.16], [0.36, 1.3], [0.6, 1.1], [0.8, 0.72], [0.93, 0.36], [1.0, 0.03]]
const ALTO_CAP := 2.7
## hombro, codo y muñeca del brazo derecho (el izquierdo, en espejo) de cada pose
const BRAZOS := [
	[[Vector3(2.0, 7.5, 0.1), Vector3(3.6, 6.9, 0.7), Vector3(5.3, 7.7, 1.7)], [Vector3(2.0, 7.5, 0.1), Vector3(3.6, 6.9, 0.7), Vector3(5.3, 7.7, 1.7)]],
	[[Vector3(2.0, 7.6, 0.1), Vector3(3.4, 8.4, 0.5), Vector3(3.9, 10.5, 1.0)], [Vector3(2.0, 7.4, 0.2), Vector3(3.2, 6.2, 1.0), Vector3(4.1, 5.8, 2.8)]],
	[[Vector3(2.0, 7.5, 0.1), Vector3(3.9, 7.1, 0.6), Vector3(6.1, 8.1, 1.5)], [Vector3(2.0, 7.5, 0.1), Vector3(3.9, 7.1, 0.6), Vector3(6.1, 8.1, 1.5)]]]

static var _hechos := {}
static var _mats := {}
var _giran := []        # [nodo, radianes por segundo]
var _pulsan := []       # [material, alfa, fase]
var _t := 0.0

class Sup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	func pon(m: ArrayMesh, mat: Material) -> void:
		if i.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, mat)

# ---------------------------------------------------------------- herramientas de escultor
## Una rejilla de puntos (filas de la misma longitud) hecha malla, con las normales suaves
static func _rejilla(s: Sup, f: Array, cierra: bool, col: Variant, nor: Variant = null) -> void:
	var nr := f.size()
	var nc: int = (f[0] as PackedVector3Array).size()
	var base := s.v.size()
	for i in nr:
		var fila: PackedVector3Array = f[i]
		var ant: PackedVector3Array = f[maxi(i - 1, 0)]
		var sig: PackedVector3Array = f[mini(i + 1, nr - 1)]
		for j in nc:
			var n: Vector3
			if nor != null:
				n = (nor[i] as PackedVector3Array)[j]
			else:
				var ja := (j - 1 + nc) % nc if cierra else maxi(j - 1, 0)
				var js := (j + 1) % nc if cierra else mini(j + 1, nc - 1)
				n = (sig[j] - ant[j]).cross(fila[js] - fila[ja])
				n = n.normalized() if n.length_squared() > 1e-14 else Vector3.UP
			s.v.append(fila[j])
			s.n.append(n)
			s.c.append(col if col is Color else (col[i] as PackedColorArray)[j])
			s.uv.append(Vector2(float(j) / float(maxi(nc - 1, 1)), float(i) / float(maxi(nr - 1, 1))))
	# el sentido de los triángulos, el que mira hacia donde apunta la normal
	var mi := (nr - 1) / 2
	var mj := (nc - 1) / 2
	var pa := base + mi * nc + mj
	var pb := base + mi * nc + (mj + 1) % nc
	var pc := base + (mi + 1) * nc + (mj + 1) % nc
	var vuelta := (s.v[pc] - s.v[pa]).cross(s.v[pb] - s.v[pa]).dot(s.n[pa]) < 0.0
	var tope := nc if cierra else nc - 1
	for i in nr - 1:
		for j in tope:
			var a := base + i * nc + j
			var b := base + i * nc + (j + 1) % nc
			var c := base + (i + 1) * nc + (j + 1) % nc
			var d := base + (i + 1) * nc + j
			if vuelta:
				s.i.append_array([a, c, b, a, d, c])
			else:
				s.i.append_array([a, b, c, a, c, d])

## Curva suave que pasa por todos los puntos de control
static func _curva(ctrl: Array, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m := ctrl.size()
	for k in n:
		var u := float(k) / float(n - 1) * float(m - 1)
		var i := mini(int(u), m - 2)
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, m - 1)]
		out.append(p1.cubic_interpolate(p2, p0, p3, u - float(i)))
	return out

static func _tabla(t: Array, y: float, k: int) -> float:
	var m := t.size()
	var i := 0
	while i < m - 2 and y > float(t[i + 1][0]):
		i += 1
	var w := clampf((y - float(t[i][0])) / (float(t[i + 1][0]) - float(t[i][0])), 0.0, 1.0)
	return cubic_interpolate(float(t[i][k]), float(t[i + 1][k]), float(t[maxi(i - 1, 0)][k]), float(t[mini(i + 2, m - 1)][k]), w)

## Tubo a lo largo de un camino. `radios`: uno, o uno por punto. `cuelga`: cuánto se estira hacia abajo la mitad de abajo (una manga)
static func _tubo(s: Sup, pts: PackedVector3Array, radios: Variant, lados: int, col: Variant, cuelga: Variant = null) -> void:
	var n := pts.size()
	var f := []
	var cs := []
	var t0 := (pts[1] - pts[0]).normalized()
	var nrm := t0.cross(Vector3.UP)
	if nrm.length_squared() < 0.01:
		nrm = t0.cross(Vector3.RIGHT)
	nrm = nrm.normalized()
	for i in n:
		var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		nrm = (nrm - t * nrm.dot(t)).normalized()
		var b := nrm.cross(t)
		var r: float = radios if radios is float else float(radios[i])
		var fila := PackedVector3Array()
		var fc := PackedColorArray()
		for j in lados:
			var a := TAU * float(j) / float(lados)
			var off := (nrm * cos(a) + b * sin(a)) * r
			if cuelga != null:
				var k := 0.5 + 0.5 * sin(a * 7.0 + float(i) * 0.4)
				if off.y < 0.0:
					off.y *= 1.0 + float(cuelga[i])
					off.x *= 1.0 + 0.10 * k
					off.z *= 1.0 + 0.10 * k
				var cc: Color = col
				fc.append(Color(cc.r * (0.55 + 0.45 * k), cc.g * (0.55 + 0.45 * k), cc.b * (0.55 + 0.45 * k), cc.a))
			fila.append(pts[i] + off)
		f.append(fila)
		cs.append(fc)
	_rejilla(s, f, true, cs if cuelga != null else col)

## Aro: en el plano XZ de `eje`, con centro `c`
static func _aro(s: Sup, c: Vector3, eje: Basis, radio: float, grueso: float, col: Color, seg := 56, lados := 6, a0 := 0.0, a1 := TAU) -> void:
	var f := []
	for i in seg + 1:
		var al := lerpf(a0, a1, float(i) / float(seg))
		var fila := PackedVector3Array()
		for j in lados:
			var ph := TAU * float(j) / float(lados)
			fila.append(c + eje * (Vector3(cos(al), 0, sin(al)) * (radio + grueso * cos(ph)) + Vector3(0, -grueso * sin(ph), 0)))
		f.append(fila)
	_rejilla(s, f, true, col)

static func _bola(s: Sup, c: Vector3, r: Vector3, col: Color, eje := Basis(), lat := 8, lon := 12) -> void:
	var f := []
	var ns := []
	for i in lat + 1:
		var la := lerpf(-PI * 0.5, PI * 0.5, float(i) / float(lat))
		var fila := PackedVector3Array()
		var fn := PackedVector3Array()
		for j in lon:
			var th := TAU * float(j) / float(lon)
			var d := Vector3(cos(la) * cos(th), sin(la), cos(la) * sin(th))
			fila.append(c + eje * (d * r))
			fn.append((eje * (d / r)).normalized())
		f.append(fila)
		ns.append(fn)
	_rejilla(s, f, true, col, ns)

## Monolito: prisma de caras planas, acabado en punta
static func _prisma(s: Sup, pie: Vector3, r: float, alto: float, col: Color, giro: float, inclina: Basis) -> void:
	var lados := 6
	var ps := []
	for j in lados:
		var a := giro + TAU * float(j) / float(lados)
		ps.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var punta := pie + inclina * Vector3(0, alto + r * 1.4, 0)
	for j in lados:
		var a: Vector3 = ps[j]
		var b: Vector3 = ps[(j + 1) % lados]
		var q := [pie + inclina * a, pie + inclina * b, pie + inclina * (b * 0.8 + Vector3(0, alto, 0)), pie + inclina * (a * 0.8 + Vector3(0, alto, 0))]
		var n := ((q[3] as Vector3) - (q[0] as Vector3)).cross((q[1] as Vector3) - (q[0] as Vector3)).normalized()
		var tinte := col * (0.8 + 0.4 * float(j % 3) / 2.0)
		tinte.a = col.a
		var base := s.v.size()
		for k in 4:
			s.v.append(q[k]); s.n.append(n); s.c.append(tinte); s.uv.append(Vector2.ZERO)
		s.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		var n2 := (punta - (q[3] as Vector3)).cross((q[2] as Vector3) - (q[3] as Vector3)).normalized()
		base = s.v.size()
		for p: Vector3 in [q[3], q[2], punta]:
			s.v.append(p); s.n.append(n2); s.c.append(tinte); s.uv.append(Vector2.ZERO)
		s.i.append_array([base, base + 1, base + 2])

## Cuadro para las luces: centro y los dos medios lados
static func _cuadro(s: Sup, c: Vector3, mx: Vector3, my: Vector3) -> void:
	var base := s.v.size()
	for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		s.v.append(c + mx * float(q[0]) + my * float(q[1]))
		s.n.append(Vector3.UP)
		s.c.append(Color.WHITE)
		s.uv.append(Vector2(float(q[0]) * 0.5 + 0.5, float(q[1]) * 0.5 + 0.5))
	s.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

## Cinta (un velo): a lo largo del camino, con el ancho hacia `lado`
static func _cinta(s: Sup, pts: PackedVector3Array, lado: Vector3, ancho0: float, ancho1: float) -> void:
	var f := []
	var n := pts.size()
	for i in n:
		var w := lerpf(ancho0, ancho1, float(i) / float(n - 1))
		var fila := PackedVector3Array()
		for j in 4:
			var u := float(j) / 3.0 - 0.5
			fila.append(pts[i] + lado * (u * w))
		f.append(fila)
	_rejilla(s, f, false, Color.WHITE)

# ---------------------------------------------------------------- la figura
## Un punto de la túnica y lo que sobresale ahí el pliegue (0 valle, 1 cresta)
static func _piel(th: float, y: float) -> Array:
	var rx := _tabla(CUERPO, y, 1)
	var rz := _tabla(CUERPO, y, 2)
	var amp := _tabla(CUERPO, y, 3)
	var d := absf(wrapf(th - PI * 0.5, -PI, PI))
	var suave := smoothstep(0.2, 0.62, d)                   # delante, la estola: lisa
	var f := 0.6 * pow(0.5 + 0.5 * sin(th * 11.0 + 1.4 * sin(y * 0.8)), 1.5) + 0.4 * pow(0.5 + 0.5 * sin(th * 19.0 + 2.0 + y * 0.6), 1.5)
	var k := 1.0 + amp * suave * (f * 2.0 - 0.9)
	return [Vector3(cos(th) * rx * k, y, sin(th) * rz * k), lerpf(0.75, f, suave), suave]

static func _tinte(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)

static func _esculpe(pose: int) -> Dictionary:
	var s := Sup.new()          # piedra y oro
	var l := Sup.new()          # lo que da luz
	var haz := Sup.new()
	var gal := Sup.new()
	var velo := Sup.new()
	var brillos := []           # [dónde, tamaño, color]
	var orbitas := []           # [centro, eje, radio, grueso, planetas, velocidad]
	var r := RandomNumberGenerator.new()
	r.seed = 7 + pose

	# --- la túnica
	var f := []
	var cs := []
	for i in 30:
		var y := 8.25 * pow(float(i) / 29.0, 0.92)
		var fila := PackedVector3Array()
		var fc := PackedColorArray()
		for j in 60:
			var q := _piel(TAU * float(j) / 60.0, y)
			fila.append(q[0])
			fc.append(_tinte(TUNICA, (0.45 + 0.85 * float(q[1])) * lerpf(0.55, 1.0, float(q[2])) * lerpf(0.8, 1.15, y / 8.25)))
		f.append(fila)
		cs.append(fc)
	_rejilla(s, f, true, cs)
	# las dos cenefas de oro de la estola: de los hombros al pecho en uve, y rectas hasta el suelo
	for lado: float in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for i in 30:
			var y := lerpf(7.7, 0.04, float(i) / 29.0)
			var dl := lerpf(0.24, 0.95, smoothstep(6.0, 7.7, y))
			var p: Vector3 = _piel(PI * 0.5 + lado * dl, y)[0]
			pts.append(Vector3(p.x * 1.035, p.y, p.z * 1.035 + 0.03))
		_tubo(s, pts, 0.085, 6, ORO)
	# --- el manto de los hombros
	f = []
	cs = []
	var orla := PackedVector3Array()
	for i in 12:
		var u := float(i) / 11.0
		var fila := PackedVector3Array()
		var fc := PackedColorArray()
		for j in 60:
			var th := TAU * float(j) / 60.0
			var d := absf(wrapf(th - PI * 0.5, -PI, PI))
			var bajo := 6.7 - 0.6 * cos(th) * cos(th) + 0.85 * smoothstep(0.8, 0.2, d)      # el borde: baja en los hombros, sube delante
			var e := pow(sin(u * PI * 0.5), 0.75)
			var riza := 0.6 * pow(0.5 + 0.5 * sin(th * 13.0 + u * 2.0), 1.4) + 0.4 * pow(0.5 + 0.5 * sin(th * 23.0 + 1.0 - u * 3.0), 1.4)
			var k := 1.0 + 0.11 * u * (riza * 2.0 - 0.9)
			var p := Vector3(cos(th) * lerpf(0.86, 2.95, e) * k, lerpf(8.32, bajo - 0.22 * (riza - 0.5) * u, pow(u, 1.25)), sin(th) * lerpf(0.76, 1.62, e) * k)
			fila.append(p)
			fc.append(_tinte(MANTO, (0.45 + 0.6 * riza) * lerpf(1.05, 0.8, u)))
			if i == 11:
				orla.append(p * Vector3(1.02, 1.0, 1.02) + Vector3(0, -0.03, 0))
		f.append(fila)
		cs.append(fc)
	_rejilla(s, f, true, cs)
	orla.append(orla[0])
	_tubo(s, orla, 0.10, 6, ORO)

	# --- la capucha, con el hueco oscuro de la cara y su ribete
	var cap := Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 8.12, 0.05))
	f = []
	cs = []
	var ribete_a := PackedVector3Array()
	var ribete_b := PackedVector3Array()
	for i in 25:
		var u := float(i) / 24.0
		var rr := _tabla(CAPUCHA, u, 1)
		var w := 0.66 * sqrt(maxf(0.0, 1.0 - pow((u - 0.36) / 0.27, 2.0)))
		var fila := PackedVector3Array()
		var fc := PackedColorArray()
		for j in 44:
			var th := TAU * float(j) / 44.0
			var d := absf(wrapf(th - PI * 0.5, -PI, PI))
			var m := smoothstep(w, w * 0.7, d) if w > 0.03 else 0.0
			var k := 1.0 - 0.62 * m
			fila.append(cap * Vector3(cos(th) * rr * k, ALTO_CAP * u, sin(th) * rr * 1.08 * k + 0.1 * sin(u * PI)))
			fc.append(TUNICA.lerp(Color(0.004, 0.004, 0.01, 0.0), m) * Color(1.2, 1.2, 1.2, 1.0))
		f.append(fila)
		cs.append(fc)
		if w > 0.03:
			for lado: float in [-1.0, 1.0]:
				var th := PI * 0.5 + lado * w
				var p := cap * Vector3(cos(th) * rr * 1.04, ALTO_CAP * u, sin(th) * rr * 1.12 + 0.1 * sin(u * PI))
				if lado < 0.0:
					ribete_a.append(p)
				else:
					ribete_b.append(p)
	_rejilla(s, f, true, cs)
	ribete_b.reverse()
	ribete_a.append_array(ribete_b)
	ribete_a.append(ribete_a[0])
	_tubo(s, ribete_a, 0.065, 6, ORO)
	# la línea de luz de la cara, el halo y el haz que sube
	_cuadro(l, cap * Vector3(0, ALTO_CAP * 0.36, 0.74), cap.basis * Vector3(0.035, 0, 0), cap.basis * Vector3(0, 0.46, 0))
	brillos.append([cap * Vector3(0, ALTO_CAP * 0.36, 0.8), 0.7, Color(1.0, 0.9, 0.65, 0.3)])
	_aro(s, cap * Vector3(0, 1.2, -0.7), cap.basis * Basis(Vector3.RIGHT, PI * 0.5), 2.15, 0.09, ORO, 48)
	_aro(l, cap * Vector3(0, 1.2, -0.7), cap.basis * Basis(Vector3.RIGHT, PI * 0.5), 2.36, 0.03, LUZ, 48, 4)
	_aro(s, cap * Vector3(0, ALTO_CAP + 0.25, 0.0), cap.basis * Basis(Vector3.RIGHT, 0.2), 0.8, 0.055, ORO, 36)
	brillos.append([cap * Vector3(0, ALTO_CAP + 0.3, 0), 3.4, Color(1.0, 0.86, 0.55, 0.5)])
	for bx: Vector3 in [Vector3(0.8, 0, 0), Vector3(0, 0, 0.8)]:
		_cuadro(haz, cap.origin + Vector3(0, ALTO_CAP + 7.0, 0), bx, Vector3(0, 7.0, 0))

	# --- los grandes aros de detrás
	var de_pie := Basis(Vector3.RIGHT, PI * 0.5)
	var g := 1.15 if pose == 2 else 1.0
	_aro(s, Vector3(0, 7.3, -0.9), de_pie, 4.4 * g, 0.2, ORO, 64, 7)
	_aro(l, Vector3(0, 7.3, -0.9), de_pie, 4.78 * g, 0.035, LUZ, 64, 4)
	_aro(s, Vector3(0, 7.6, -1.15), Basis(Vector3.BACK, 0.35) * Basis(Vector3.RIGHT, PI * 0.5 - 0.42), 5.9 * g, 0.13, ORO, 64, 6)
	orbitas.append([Vector3(0, 6.2, -0.4), Basis(Vector3.BACK, -0.26) * Basis(Vector3.RIGHT, 0.34), 7.4 * g, 0.022, 3, 0.05])
	orbitas.append([Vector3(0, 3.0, 0.0), Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, -0.12), 6.3 * g, 0.02, 2, -0.035])

	# --- la galaxia del pecho, en su cerco de oro
	var pecho: Vector3 = _piel(PI * 0.5, 6.4)[0]
	_aro(s, pecho + Vector3(0, 0, 0.05), de_pie, 0.78, 0.06, ORO, 32)
	_cuadro(gal, pecho + Vector3(0, 0, 0.10), Vector3(0.74, 0, 0), Vector3(0, 0.74, 0))
	brillos.append([pecho + Vector3(0, 0, 0.3), 2.6, Color(0.75, 0.7, 1.0, 0.4)])

	# --- los brazos, las mangas que cuelgan y las manos, con lo que sostienen
	for lado in 2:
		var esp := Vector3(1.0 if lado == 0 else -1.0, 1.0, 1.0)
		var q: Array = BRAZOS[pose][lado]
		var hombro: Vector3 = (q[0] as Vector3) * esp
		var codo: Vector3 = (q[1] as Vector3) * esp
		var mun: Vector3 = (q[2] as Vector3) * esp
		var cam := _curva([hombro, codo, mun], 15)
		var rb := PackedFloat32Array()
		for i in 15:
			rb.append(lerpf(0.40, 0.25, float(i) / 14.0))
		_tubo(s, cam, rb, 9, ORO)
		var manga := PackedVector3Array()
		var rm := PackedFloat32Array()
		var cu := PackedFloat32Array()
		for i in 13:
			var u := float(i) / 12.0
			manga.append(cam[i])
			rm.append(lerpf(0.66, 0.98, u))
			cu.append(3.0 * u * u)
		_tubo(s, manga, rm, 22, MANTO, cu)
		_aro(s, cam[12], Basis(Quaternion(Vector3.UP, (cam[12] - cam[11]).normalized())), 0.5, 0.07, ORO, 20)
		# la mano, palma arriba
		var zh := (mun - codo).normalized()
		zh = (zh + Vector3(0, -0.15, 0)).normalized()
		var xh := Vector3.UP.cross(zh).normalized()
		var yh := zh.cross(xh)
		var mano := Basis(xh, yh, zh)
		var palma := mun + zh * 0.42
		_bola(s, palma, Vector3(0.5, 0.15, 0.48), ORO, mano, 6, 12)
		for d in 4:
			var ox := -0.36 + 0.24 * float(d)
			var largo := [0.78, 0.92, 0.88, 0.7][d] as float
			var b := palma + mano * Vector3(ox, 0.0, 0.4)
			var dedo := _curva([b, b + mano * Vector3(ox * 0.25, 0.04, largo * 0.42), b + mano * Vector3(ox * 0.4, 0.17, largo * 0.78), b + mano * Vector3(ox * 0.45, 0.36, largo)], 7)
			_tubo(s, dedo, PackedFloat32Array([0.095, 0.09, 0.085, 0.08, 0.072, 0.062, 0.02]), 6, ORO)
		var pl := -esp.x                               # el pulgar, hacia dentro
		var bp := palma + mano * Vector3(pl * 0.42, 0.0, 0.0)
		_tubo(s, _curva([bp, bp + mano * Vector3(pl * 0.3, 0.08, 0.3), bp + mano * Vector3(pl * 0.42, 0.26, 0.58)], 6), PackedFloat32Array([0.11, 0.105, 0.095, 0.085, 0.07, 0.02]), 6, ORO)
		# lo que flota sobre la palma: a un lado la galaxia, al otro el astro con sus órbitas
		var sobre := palma + Vector3(0, 1.25, 0)
		if lado == 1:
			var gb := Basis(Vector3.RIGHT, -1.05) * Basis(Vector3.BACK, 0.25 * esp.x)
			_cuadro(gal, sobre, gb * Vector3(1.55, 0, 0), gb * Vector3(0, 1.55, 0))
			brillos.append([sobre, 2.4, Color(1.0, 0.85, 0.7, 0.45)])
			orbitas.append([sobre, Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.BACK, 0.2), 1.9, 0.022, 1, 0.22])
			orbitas.append([sobre, Basis(Vector3.RIGHT, 0.2) * Basis(Vector3.BACK, -0.45), 2.4, 0.018, 1, -0.15])
		else:
			_bola(l, sobre, Vector3.ONE * 0.5, Color(1.0, 0.8, 0.45), Basis(), 8, 12)
			brillos.append([sobre, 4.2, Color(1.0, 0.78, 0.42, 0.7)])
			orbitas.append([sobre, Basis(Vector3.RIGHT, 0.4) * Basis(Vector3.BACK, 0.3), 1.2, 0.022, 1, 0.3])
			orbitas.append([sobre, Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, -0.5), 1.7, 0.018, 1, -0.2])
		# el velo que cae de la manga y se abre hacia fuera
		var v0 := cam[9] + Vector3(0, -1.6, 0.1)
		_cinta(velo, _curva([v0, v0 + Vector3(esp.x * 0.3, -2.4, 0.3), v0 + Vector3(esp.x * 1.1, -4.8, 0.2), Vector3(v0.x + esp.x * 2.4, 0.2, -0.4)], 12), Vector3(1.0, 0, 0.15).normalized(), 2.6, 5.2)

	# --- los velos que giran a sus pies
	for k in 2:
		var pts := PackedVector3Array()
		for i in 22:
			var a := lerpf(-0.4, 3.7, float(i) / 21.0) * (1.0 if k == 0 else -1.0) + (0.0 if k == 0 else 0.6)
			var rr := 6.2 + 1.6 * float(k)
			pts.append(Vector3(cos(a) * rr, lerpf(0.7, 3.2 + 1.6 * float(k), float(i) / 21.0), sin(a) * rr * 0.82))
		_cinta(velo, pts, Vector3.UP, 1.3, 2.6)

	# --- astros sueltos, y los monolitos a sus pies con la puerta de luz
	for q: Array in [[Vector3(-4.6, 10.6, -0.6), 0.22], [Vector3(7.0, 5.6, -0.8), 0.3], [Vector3(-7.4, 4.9, -0.4), 0.26]]:
		_bola(s, q[0], Vector3.ONE * float(q[1]), Color(0.75, 0.6, 0.42, 0.6), Basis(Vector3.RIGHT, 0.3), 7, 10)
		brillos.append([q[0], float(q[1]) * 5.0, Color(1.0, 0.82, 0.55, 0.35)])
	for i in 18:
		var a := lerpf(0.15, PI - 0.15, float(i) / 17.0) + r.randf_range(-0.07, 0.07)
		var dist := r.randf_range(4.9, 6.6)
		var alto := r.randf_range(0.8, 2.7) * (0.6 + 0.4 * absf(cos(a)))
		_prisma(s, Vector3(cos(a) * dist * 1.05, 0, sin(a) * dist * 0.92), r.randf_range(0.2, 0.36), alto, ROCA, r.randf() * TAU, Basis(Vector3.RIGHT, r.randf_range(-0.07, 0.07)) * Basis(Vector3.BACK, r.randf_range(-0.07, 0.07)))
	_aro(l, Vector3(0, 0.95, 4.3), de_pie, 0.46, 0.03, LUZ, 24, 4)
	brillos.append([Vector3(0, 0.95, 4.35), 2.0, Color(1.0, 0.85, 0.55, 0.65)])

	var m := ArrayMesh.new()
	s.pon(m, _mat("piedra"))
	l.pon(m, _mat("luz"))
	var fx := []
	for q: Array in [[haz, 0, 0.9], [gal, 1, 1.5], [velo, 2, 0.55]]:
		var mm := ArrayMesh.new()
		(q[0] as Sup).pon(mm, _mat("fx%d" % int(q[1]), int(q[1]), float(q[2])))
		fx.append(mm)
	return {"malla": m, "fx": fx, "brillos": brillos, "orbitas": orbitas, "tris": s.i.size() / 3 + l.i.size() / 3}

static func _mat(n: String, modo := 0, fuerza := 1.0) -> Material:
	if _mats.has(n):
		return _mats[n]
	var m: Material
	if n == "piedra":
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/salto/ancestral.gdshader")
		sm.set_shader_parameter("grano", load("res://assets/ruinas/tex/m_cliff_c.jpg"))
		m = sm
	elif n == "luz":
		var st := StandardMaterial3D.new()
		st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		st.vertex_color_use_as_albedo = true
		st.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.disable_fog = true
		m = st
	else:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/salto/ancestral_fx.gdshader")
		sm.set_shader_parameter("modo", modo)
		sm.set_shader_parameter("fuerza", fuerza)
		m = sm
	_mats[n] = m
	return m

## `bruma` y `espesor`: la niebla propia de la figura (color, y cuánta por metro), en vez de la del mundo
static func crea(pose := 0, bruma := Color(0.9, 0.6, 0.45), espesor := 0.0) -> Ancestral:
	if not _hechos.has(pose):
		_hechos[pose] = _esculpe(pose)
	var d: Dictionary = _hechos[pose]
	var a := Ancestral.new()
	var mi := MeshInstance3D.new()
	mi.mesh = d.malla
	if espesor > 0.0:
		var clave_m := "p_%s_%f" % [bruma.to_html(), espesor]
		if not _mats.has(clave_m):
			var pm := (_mat("piedra") as ShaderMaterial).duplicate() as ShaderMaterial
			pm.set_shader_parameter("bruma", bruma)
			pm.set_shader_parameter("espesor", espesor)
			_mats[clave_m] = pm
		mi.set_surface_override_material(0, _mats[clave_m])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.add_child(mi)
	for mm: ArrayMesh in d.fx:
		var q := MeshInstance3D.new()
		q.mesh = mm
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(q)
	for b: Array in d.brillos:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * float(b[1])
		q.mesh = qm
		var st := StandardMaterial3D.new()
		st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		st.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		st.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		st.billboard_keep_scale = true
		st.albedo_texture = DimObra.mota()
		st.albedo_color = b[2]
		st.disable_fog = true
		st.no_depth_test = false
		q.material_override = st
		q.position = b[0]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(q)
		a._pulsan.append([st, (b[2] as Color).a, a._pulsan.size() * 1.7])
	for k in (d.orbitas as Array).size():
		var o: Array = d.orbitas[k]
		var clave := "o%d_%d" % [pose, k]
		if not _hechos.has(clave):
			var s := Sup.new()
			var l := Sup.new()
			_aro(l, Vector3.ZERO, Basis(), float(o[2]), float(o[3]), LUZ, 72, 4)
			for i in int(o[4]):
				var al := TAU * float(i) / float(o[4]) + float(k)
				_bola(l, Vector3(cos(al), 0, sin(al)) * float(o[2]), Vector3.ONE * float(o[2]) * (0.028 + 0.012 * float(i % 2)), Color(1.0, 0.86, 0.6), Basis(), 6, 8)
			var om := ArrayMesh.new()
			s.pon(om, _mat("piedra"))
			l.pon(om, _mat("luz"))
			_hechos[clave] = om
		var q := MeshInstance3D.new()
		q.mesh = _hechos[clave]
		q.transform = Transform3D(o[1], o[0])
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(q)
		a._giran.append([q, float(o[5])])
	return a

func _process(dt: float) -> void:
	_t += dt
	for g: Array in _giran:
		(g[0] as Node3D).rotate_object_local(Vector3.UP, float(g[1]) * dt)
	for p: Array in _pulsan:
		(p[0] as StandardMaterial3D).albedo_color.a = float(p[1]) * (0.82 + 0.18 * sin(_t * 0.9 + float(p[2])))
