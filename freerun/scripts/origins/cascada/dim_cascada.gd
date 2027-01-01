class_name DimCascada
extends Dimension
## DETRÁS DE LA CASCADA. Una pared mojada de 57 m, siete pruebas y la cámara del final.
##   1 pilares que solo se ven donde les da la llama · 2 un pozo que se cierra por abajo · 3 correr detrás de la llama
##   4 anillos que se encienden con el mortal que dibujan · 5 piedras que bajan con tu peso y suben la siguiente
##   6 bloques en órbita · 7 todo seguido, con el suelo cayéndose
## No hay pistas en pantalla: lo que hay que hacer se ve en la sala. `pasos` dice por dónde va el camino (lo usa la prueba).

const ORO := Color(1.0, 0.62, 0.24)
const PIED := Color(0.92, 0.84, 0.74)
const FRIO := Color(0.52, 0.60, 0.76)

var pasos: Array = []                     # [sitio (pies), qué hay que hacer allí]
var tramo := 0                            # cuántas pruebas se han pasado (se abre la siguiente)
var vida: VidaMundo
var t := 0.0
var run_: SaltoRun

var _ruido: Texture2D
var _chorros: Array = []                  # {m, n, c: centro, y, t: desfase, d: dirección de la pared}
var _llama: Node3D
var _llama_m: ShaderMaterial
var _llama_l: OmniLight3D
var _oculto: ShaderMaterial
var _p1 := Vector2.ZERO                   # z de principio y fin de los pilares ocultos
var _pozo := {}
var _carrera := {}
var _aros: Array = []
var _pesas: Array = []
var _agujas: Array = []
var _orbitas: Array = []
var _losas: Array = []
var _sala := {}
var _final := ""
var _tf := 0.0
var _pos_antes := Vector3.ZERO

func levanta() -> void:
	titulo = ""
	meta = ""
	suelo = -2.0
	caida = -30.0
	_ruido = load(DimObra.RUIDO)
	o = DimObra.new(self)
	vida = VidaMundo.new()
	add_child(vida)
	vida.monta(20270111)
	vida.motas(46, Color(1.0, 0.74, 0.42, 0.55), 0.035, Vector3(16, 8, 16), -0.06)
	controles = [[Vector3(0, 0.05, 2.0), Vector3.FORWARD]]
	_haz_llama()
	var f := _pared_mojada()
	f = _pilares(f)
	f = _pozo_que_sube(f)
	f = _tras_la_llama(f)
	f = _anillos(f)
	f = _contrapesos(f)
	f = _bloques(f)
	f = _todo_junto(f)
	_camara(f)
	tris = o.acaba()
	ambiente({"alto": Vector3(0.004, 0.004, 0.007), "medio": Vector3(0.008, 0.007, 0.010), "bajo": Vector3(0.012, 0.009, 0.010), "suelo": Vector3.ZERO,
		"sol_a": Vector3.UP, "sol_a_c": Vector3.ZERO, "sol_a_t": 0.001, "estrellas": 0.0, "nubes": 0.0, "nube_c": Vector3.ZERO, "aurora": 0.0},
		FRIO, 1.25, Color(0.075, 0.090, 0.120), 0.0090)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.054, 0.074)
	sol(Vector3(0.35, 1.0, 0.60), Color(0.66, 0.78, 1.0), 0.95)          # claridad que baja de arriba: da volumen a la piedra
	sol(Vector3(-0.80, 0.25, -0.35), Color(1.0, 0.66, 0.38), 0.34)       # y un contraluz cálido

## Bajo tierra el sol no puede dar sombra (la taparía entera la roca de encima)
func pisado(_si: bool) -> void:
	pass

# ------------------------------------------------------------------ piezas que se repiten

var _mh: ShaderMaterial
## Un lucernario roto: la losa del techo encendida, su haz de claridad y la luz que deja abajo
func _lucernario(p: Vector3, baja: float, ancho := 2.4, f := 3.0) -> void:
	if _mh == null:
		_mh = ShaderMaterial.new()
		_mh.shader = load("res://shaders/cascada/haz_frio.gdshader")
		_mh.set_shader_parameter("ruido", _ruido)
	o.b(p.x - ancho * 0.5, p.y - 0.05, p.z - ancho * 0.5, p.x + ancho * 0.5, p.y - 0.01, p.z + ancho * 0.5, "luz", false, DimObra.brillo(Color(0.62, 0.78, 1.0), 1.5))
	for s: float in [-1.0, 1.0]:
		o.b(p.x + s * ancho * 0.5, p.y - 0.35, p.z - ancho * 0.6, p.x + s * ancho * 0.62, p.y, p.z + ancho * 0.6, "piedra", false, PIED)
		o.b(p.x - ancho * 0.6, p.y - 0.35, p.z + s * ancho * 0.5, p.x + ancho * 0.6, p.y, p.z + s * ancho * 0.62, "piedra", false, PIED)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var d := Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0))
		var n := d.cross(Vector3.UP)
		for q: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(float(q[0]) * 0.5 + 0.5, q[1]))
			st.set_normal(n)
			st.add_vertex(d * float(q[0]) * ancho * (0.55 + 0.45 * float(q[1])) + Vector3.DOWN * baja * float(q[1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mh
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := luz(p + Vector3.DOWN * minf(baja * 0.45, 5.0), Color(0.60, 0.77, 1.0), f, 15.0)
	l.distance_fade_enabled = true; l.distance_fade_begin = 48.0; l.distance_fade_length = 14.0

## Lumbre en el muro: un cuenco de piedra con su fuego
func _lumbre(p: Vector3) -> void:
	vida.brasero(o, p, ORO, 0.8, "sillar", "basalto")

func _hito(p: Vector3, que := "") -> void:
	pasos.append([p, que])

func _control_en(p: Vector3) -> void:
	controles.append([p + Vector3.UP * 0.05, Vector3.FORWARD])

var _tramo_n := 0
## Cada sala está al aire, en medio de una caverna sin fondo: dos hileras de columnas de titán que salen de la niebla, el farallón
## detrás, cascadas que no se sabe dónde acaban y los creadores, esculpidos a tamaño de montaña, mirando el camino.
static var _me: StandardMaterial3D
## Un creador, pero tallado: la misma figura de siempre en piedra gastada, sin galaxias ni órbitas. Solo le queda oro en los filos
func _estatua(pose: int) -> Node3D:
	if _me == null:
		_me = StandardMaterial3D.new()
		_me.albedo_texture = load(DimObra.TEX + "plaster_c.jpg")
		_me.albedo_color = Color(0.72, 0.68, 0.64)
		_me.normal_enabled = true
		_me.normal_texture = load(DimObra.TEX + "m_cliff_n.png")
		_me.normal_scale = 1.3
		_me.uv1_triplanar = true
		_me.uv1_scale = Vector3.ONE * 0.45
		_me.roughness = 0.92
		_me.cull_mode = BaseMaterial3D.CULL_DISABLED
	var a := Ancestral.crea(pose)
	a.set_process(false)
	for i in a.get_child_count():
		var q := a.get_child(i) as MeshInstance3D
		if i > 0:
			q.visible = false
			continue
		q.set_surface_override_material(0, _me)
		for k in range(1, q.mesh.get_surface_count()):
			q.set_surface_override_material(k, DimObra.mat("oro"))
	return a

func _nave(x: float, y: float, z0: float, z1: float, _ancho: float, _alto: float, hondo: float) -> void:
	var largo := z0 - z1
	var fondo := y - maxf(hondo, 9.0)
	var nb := plano(Vector2(150.0, largo + 60.0), fondo + 1.5, "niebla", {"luz": Vector3(0.235, 0.265, 0.315), "sombra": Vector3(0.050, 0.060, 0.080), "sol": Vector3(0, 0.3, -1), "radio": 150.0})
	nb.position = Vector3(x, fondo + 1.5, (z0 + z1) * 0.5)
	var z := z0 - 4.0
	var i := 0
	while z > z1 + 1.0:
		for s: float in [-1.0, 1.0]:
			o.columna(Vector3(x + s * 17.5, fondo - 12.0, z), 2.1, 56.0, "piedra", 300 + i * 2 + int(s), true, PIED * 0.92)
			o.cil(Vector3(x + s * 17.5, y + 3.0, z), 2.14, 0.22, "signo", false, Basis(), 32, 2.14, DimObra.brillo(ORO, 0.8))
			o.cil(Vector3(x + s * 17.5, y + 18.0, z), 2.00, 0.22, "signo", false, Basis(), 32, 2.00, DimObra.brillo(ORO, 0.5))
			o.roca(Vector3(x + s * (48.0 + (i % 2) * 5.0), y + 6.0 + (i % 3) * 5.0, z - 4.0), Vector3(26.0, 84.0, 24.0), "roca", i * 3.1 + s + _tramo_n, false, Color(1.25, 1.30, 1.50), 6)
		o.b(x - 20.5, y + 40.5, z - 1.5, x + 20.5, y + 43.5, z + 1.5, "sillar", false, PIED * 0.7)
		if i % 2 == 0:
			_lucernario(Vector3(x + (5.0 if i % 4 == 0 else -6.0), y + 40.0, z - 8.0), 46.0, 5.0, 4.0)
			luz(Vector3(x, y + 7.0, z - 8.0), Color(0.62, 0.77, 1.0), 2.4, 20.0)
		i += 1
		z -= 16.0
	o.b(x - 60.0, y + 44.0, z1, x + 60.0, y + 47.0, z0, "roca", false, Color(0.4, 0.42, 0.5))
	var lado := 1.0 if _tramo_n % 2 == 0 else -1.0
	var an := _estatua(_tramo_n % 3)                               # 34 m de piedra
	an.scale = Vector3.ONE * 3.4
	an.position = Vector3(x + lado * 31.0, fondo - 4.0, lerpf(z0, z1, 0.62))
	an.rotation.y = -lado * PI * 0.5 + lado * 0.35
	add_child(an)
	luz(an.position + Vector3(-lado * 9.0, 22.0, 6.0), ORO, 7.0, 40.0)
	for q: Array in [[-lado * 33.0, 0.35, 11.0], [lado * 36.0, 0.12, 8.0]]:
		var h := _cortina(float(q[2]), 58.0, 1.0)
		h.position = Vector3(x + float(q[0]), fondo - 2.0, lerpf(z0, z1, float(q[1])))
		h.rotation.y = -signf(float(q[0])) * PI * 0.5
		(h.material_override as ShaderMaterial).set_shader_parameter("luz", 0.42)
		add_child(CascadaFuera.niebla(h.position + Vector3(0, 3.0, 0), Vector3(4.0, 0.5, 5.0), 10))
	_tramo_n += 1

## Portal entre prueba y prueba: una pared con su vano, su símbolo encima, un descansillo y dos fuegos
func _umbral(x: float, y: float, z0: float, z1: float, n: int) -> void:
	o.b(x - 4.2, y - 1.6, z1, x + 4.2, y, z0, "losa", true, PIED)
	for k in 3:
		o.roca(Vector3(x + (k - 1) * 2.4, y - 5.5 - (k % 2) * 2.0, (z0 + z1) * 0.5), Vector3(8.0 - k, 9.0, z0 - z1 + 1.0), "roca", z0 + k, false, Color(1.15, 1.10, 1.10), 6)
	for s: float in [-1.0, 1.0]:
		o.b(x + s * 4.2, y - 6.0, z1, x + s * 5.8, y + 7.0, z0, "sillar", true, PIED * 0.86)
		o.b(x + s * 1.7, y, z1 + 0.9, x + s * 4.2, y + 7.0, z1 + 2.0, "sillar", true, PIED * 0.92)
		o.b(x + s * 1.7, y, z1 + 0.7, x + s * 2.2, y + 3.3, z1 + 2.2, "piedra", true, PIED)
		_lumbre(Vector3(x + s * 3.2, y, z1 + 3.4))
	o.b(x - 2.5, y + 3.3, z1 + 0.7, x + 2.5, y + 4.1, z1 + 2.2, "piedra", true, PIED)
	o.b(x - 4.2, y + 3.3, z1 + 0.9, x + 4.2, y + 7.0, z1 + 2.0, "sillar", true, PIED * 0.9)
	o.b(x - 5.8, y + 7.0, z1, x + 5.8, y + 8.0, z0, "sillar", false, PIED * 0.6)
	_simbolo(Vector3(x, y + 5.5, z1 + 2.03), n)
	_control_en(Vector3(x, y, z0 - 1.6))
	_hito(Vector3(x, y, z0 - 2.0))
	_hito(Vector3(x, y, z1 + 0.6))

## Los mismos siete signos del Templo, hechos de trazos de luz
func _simbolo(c: Vector3, n: int) -> void:
	var l := []
	match n:
		1: l = [[-0.6, -0.5, -0.6, 0.1], [0.0, -0.5, 0.0, 0.4], [0.6, -0.5, 0.6, 0.7]]
		2: l = [[0.0, -0.7, 0.0, 0.8], [-0.4, 0.4, 0.0, 0.8], [0.4, 0.4, 0.0, 0.8], [-0.6, -0.7, 0.6, -0.7]]
		3: l = [[-0.7, 0.4, 0.5, 0.4], [-0.5, 0.0, 0.7, 0.0], [-0.7, -0.4, 0.5, -0.4]]
		4: for i in 9: l.append([cos(i * 0.6) * 0.65, sin(i * 0.6) * 0.65, cos((i + 1) * 0.6) * 0.65, sin((i + 1) * 0.6) * 0.65])
		5: l = [[-0.7, 0.3, 0.7, 0.3], [0.0, 0.3, 0.0, 0.8], [-0.7, 0.3, -0.7, -0.5], [0.7, 0.3, 0.7, 0.0]]
		6: l = [[0.0, -0.8, 0.0, 0.8], [-0.7, -0.3, 0.7, 0.3], [-0.7, 0.3, 0.7, -0.3]]
		_: for i in 7: l.append([0.0, 0.0, cos(i * TAU / 7.0) * 0.75, sin(i * TAU / 7.0) * 0.75])
	for q: Array in l:
		var a := Vector3(q[0], q[1], 0); var b2 := Vector3(q[2], q[3], 0)
		o.caja(c + (a + b2) * 0.5, Vector3(a.distance_to(b2) + 0.09, 0.09, 0.05), "signo", false, DimObra.brillo(ORO, 1.5), Basis(Vector3.BACK, atan2(b2.y - a.y, b2.x - a.x)))
	o.cil(c + Vector3(0, 0, -0.06), 1.15, 0.14, "piedra", false, Basis(Vector3.RIGHT, PI * 0.5), 28)

## Escalera de caracol de repisas por dentro de un pozo cuadrado de lado 2r. Cada lado: se trepa a una repisa, se salta un hueco.
## Devuelve el pie de la última repisa (esquina del fondo a la izquierda si `lados` % 4 == 1).
func _caracol(c: Vector3, r: float, w: float, a: float, hueco: float, lados: int, sube: float, paso: float, chorros: bool) -> Vector3:
	var D := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	var N := [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
	var y := 0.0
	var fin := Vector3.ZERO
	for k in lados:
		var d: Vector3 = D[k % 4]
		var n: Vector3 = N[k % 4]
		var e := c - d * r - n * r                                # la esquina de donde sale este lado
		var y1 := y + sube
		var y2 := y1 + paso
		_repisa(e, d, n, w, w + a, w, y1, sube + 0.25)
		_repisa(e, d, n, w + a + hueco, r * 2.0, w, y2, 0.9)
		var pie := e + n * w * 0.5
		_hito(pie + d * (w * 0.45) + Vector3.UP * y)
		_hito(pie + d * (w + 0.9) + Vector3.UP * y1, "trepa")
		_hito(pie + d * (w + a - 0.35) + Vector3.UP * y1, ("chorro%d" % _chorros.size()) if chorros and k % 2 == 1 else "")
		_hito(pie + d * (w + a + hueco + 0.8) + Vector3.UP * y2, "salta")
		fin = pie + d * (r * 2.0 - w * 0.5) + Vector3.UP * y2
		if chorros:
			if k % 2 == 1:
				_chorro(e + d * (w + a + hueco * 0.5) + n * 0.5, n, hueco * 0.9, y2)
			if k % 4 == 3:
				_control_en(fin)
		if k % 2 == 0:                                            # una lumbre en la pared, cada dos repisas
			var q := e + d * (w + a * 0.5) + n * 0.12 + Vector3.UP * (y1 + 2.3)
			o.caja(q, Vector3.ONE * 0.24, "signo", false, DimObra.brillo(ORO, 2.2))
			var l := luz(q + n * 0.9, ORO, 2.6, 10.0)
			l.distance_fade_enabled = true; l.distance_fade_begin = 26.0; l.distance_fade_length = 8.0
		y = y2
	return fin

func _repisa(e: Vector3, d: Vector3, n: Vector3, s0: float, s1: float, w: float, y: float, gr: float) -> void:
	var c := e + d * (s0 + s1) * 0.5 + n * w * 0.5 + Vector3.UP * (y - gr * 0.5)
	var t3 := d.abs() * (s1 - s0) + n.abs() * w + Vector3.UP * gr
	o.caja(c, t3, "losa", true, PIED * 0.95)
	o.caja(c + Vector3.UP * (gr * 0.5 - 0.10) + n * 0.05, d.abs() * (s1 - s0 + 0.06) + n.abs() * (w + 0.02) + Vector3.UP * 0.16, "piedra", false, PIED)

## Las cuatro paredes de un pozo, con su vano de entrada abajo (+Z) y el de salida arriba, en la esquina del fondo
func _brocal(c: Vector3, r: float, alto: float, sale_y: float, w: float) -> void:
	var g := 1.5
	for s: float in [-1.0, 1.0]:
		o.b(c.x + s * r, c.y - 2.0, c.z - r - g, c.x + s * (r + g), c.y + alto, c.z + r + g, "sillar", true, PIED * 0.84)
	# frente, con la puerta
	for s: float in [-1.0, 1.0]:
		o.b(c.x + s * 1.8, c.y - 2.0, c.z + r, c.x + s * r, c.y + alto, c.z + r + g, "sillar", true, PIED * 0.84)
	o.b(c.x - 1.8, c.y + 3.6, c.z + r, c.x + 1.8, c.y + alto, c.z + r + g, "sillar", true, PIED * 0.84)
	# fondo, con la salida arriba a la izquierda
	var x1 := c.x - r + w + 0.5
	o.b(x1, c.y - 2.0, c.z - r - g, c.x + r, c.y + alto, c.z - r, "sillar", true, PIED * 0.84)
	o.b(c.x - r, c.y - 2.0, c.z - r - g, x1, c.y + sale_y, c.z - r, "sillar", true, PIED * 0.84)
	o.b(c.x - r, c.y + sale_y + 3.4, c.z - r - g, x1, c.y + alto, c.z - r, "sillar", true, PIED * 0.84)
	var y := 7.0
	while y < alto:                                               # fajas de piedra labrada que ciñen el pozo
		for s: float in [-1.0, 1.0]:
			o.b(c.x + s * (r - 0.16), c.y + y, c.z - r, c.x + s * r, c.y + y + 0.5, c.z + r, "piedra", false, PIED)
			if s > 0.0 or absf(y - sale_y - 1.5) > 2.6:
				o.b(c.x - r, c.y + y, c.z + s * (r - 0.16), c.x + r, c.y + y + 0.5, c.z + s * r, "piedra", false, PIED)
		y += 9.0

# ------------------------------------------------------------------ la pared mojada

func _pared_mojada() -> Vector3:
	# la cueva de entrada: detrás queda el agua, con la luz del día
	o.b(-6.0, -1.5, -10.0, 6.0, 0.0, 8.0, "losa", true, PIED * 0.8)
	for s: float in [-1.0, 1.0]:
		for i in 4:
			o.roca(Vector3(s * 7.4, 3.0, 6.0 - i * 5.0), Vector3(5.0, 10.0, 6.5), "roca", i + s * 3.0, false, Color(0.85, 0.74, 0.66), 8)
		o.forma(Vector3(s * 6.0, 4, -1), CiudadObra._box(Vector3(1.6, 12, 20)), Transform3D(Basis(), Vector3(s * 6.2, 4, -1)))
	for i in 4:
		o.roca(Vector3(0, 8.4, 6.0 - i * 5.0), Vector3(15.0, 5.0, 6.6), "roca", i * 5.0, false, Color(0.7, 0.62, 0.56), 8)
	o.forma(Vector3(0, 4, 8.6), CiudadObra._box(Vector3(14, 12, 1)), Transform3D(Basis(), Vector3(0, 4, 8.6)))
	var mi := _cortina(9.5, 9.0, 1.0)
	mi.position = Vector3(0, -0.4, 8.2)
	mi.rotation.y = PI
	(mi.material_override as ShaderMaterial).set_shader_parameter("luz", 0.85)
	var l := luz(Vector3(0, 3.6, 5.6), Color(0.66, 0.86, 1.0), 3.2, 13.0)
	l.shadow_enabled = false
	add_child(CascadaFuera.niebla(Vector3(0, 0.3, 7.0), Vector3(4.0, 0.2, 0.6), 16))
	_hito(Vector3(0, 0, -7.0))
	var c := Vector3(0, 0, -18.5)
	var r := 7.0
	o.b(-r, -1.5, c.z - r, r, 0.0, c.z + r + 1.5, "losa", true, PIED * 0.7)
	_hito(Vector3(0, 0, c.z + r - 1.6))
	_hito(Vector3(-5.0, 0, c.z + 5.2))
	var fin := _caracol(c, r, 2.1, 4.0, 2.7, 21, 2.15, 0.55, true)
	_brocal(c, r, fin.y + 9.0, fin.y, 2.1)
	# arriba, la claridad por la que cae el agua; abajo, el charco
	_lucernario(Vector3(0, fin.y + 9.0, c.z), 46.0, 6.0, 5.0)
	for i in 4:
		luz(Vector3(0, 6.0 + i * 13.0, c.z), Color(0.56, 0.74, 1.0), 2.4, 17.0)
	o.b(-r, fin.y + 9.0, c.z - r, r, fin.y + 9.4, c.z + r, "luz", false, DimObra.brillo(Color(0.55, 0.72, 0.85), 1.2))
	for i in 3:
		var h := _cortina(2.2, fin.y + 9.0, 1.0)
		h.position = Vector3(-1.5 + i * 1.6, 0, c.z - 0.8 + (i % 2) * 1.7)
		h.rotation.y = i * 1.1
		(h.material_override as ShaderMaterial).set_shader_parameter("luz", 0.16)
	add_child(CascadaFuera.niebla(Vector3(0, 0.3, c.z), Vector3(3.0, 0.2, 3.0), 18))
	_hito(fin)
	return fin + Vector3(0, 0, -1.05 - 1.5)

func _cortina(w: float, h: float, fuerza: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CascadaFuera.cortina(w, h, 0.5)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cascada/cortina.gdshader")
	m.set_shader_parameter("ruido", _ruido)
	m.set_shader_parameter("alto", h)
	m.set_shader_parameter("ancho", w)
	m.set_shader_parameter("fuerza", fuerza)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Un golpe de agua en mitad de un hueco: cae y se corta. Antes de volver a caer, gotea
func _chorro(p: Vector3, n: Vector3, w: float, y: float) -> void:
	var mi := _cortina(w, 9.0, 0.0)
	mi.position = Vector3(p.x, y - 3.2, p.z)
	mi.rotation.y = atan2(n.x, n.z)
	(mi.material_override as ShaderMaterial).set_shader_parameter("luz", 0.22)
	_chorros.append({"m": mi.material_override, "n": n, "c": Vector3(p.x, y, p.z), "w": w, "f": _chorros.size() * 1.3, "k": 0.0})

const CHORRO_T := 4.2
## Cuánto cae un chorro ahora (0..1) y segundos que le quedan seco
func chorro(i: int) -> Array:
	var x := fposmod(t + float(_chorros[i].f), CHORRO_T)
	return [smoothstep(0.0, 0.25, x) * (1.0 - smoothstep(1.5, 1.8, x)), CHORRO_T - x if x > 1.8 else 0.0]

# ------------------------------------------------------------------ 1 · precisión

func _haz_llama() -> void:
	_llama = Node3D.new()
	add_child(_llama)
	var q := QuadMesh.new(); q.size = Vector2(1.5, 1.9)
	var mi := MeshInstance3D.new(); mi.mesh = q
	_llama_m = ShaderMaterial.new()
	_llama_m.shader = load("res://shaders/cascada/llama.gdshader")
	_llama_m.set_shader_parameter("ruido", _ruido)
	mi.material_override = _llama_m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	_llama.add_child(mi)
	_llama_l = OmniLight3D.new()
	_llama_l.light_color = ORO
	_llama_l.light_energy = 3.4
	_llama_l.omni_range = 13.0
	_llama.add_child(_llama_l)
	_llama.visible = false

func _pilares(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 1)
	var z := f.z - 9.0
	_oculto = ShaderMaterial.new()
	_oculto.shader = load("res://shaders/cascada/oculto.gdshader")
	_oculto.set_shader_parameter("tex", load(DimObra.TEX + "plaster_c.jpg"))
	_oculto.set_shader_parameter("ruido", _ruido)
	var xs := [0.0, 0.9, -0.3, -1.4, -0.6, 0.8, 1.8, 0.9, -0.5, -1.5, -0.4, 0.9, 0.2]
	_p1 = Vector2(z, z - 2.7 * (xs.size() + 1))
	_nave(x, y, z, _p1.y, 11.0, 9.0, 15.0)
	var pies := StaticBody3D.new()
	add_child(pies)
	for i in xs.size():
		var p := Vector3(x + float(xs[i]), y, z - 0.6 - 2.7 * (i + 0.5))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.25, 14.0, 1.25)
		mi.mesh = bm
		mi.material_override = _oculto
		mi.position = p - Vector3.UP * 7.0
		add_child(mi)
		var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(bm.size); cs.position = mi.position
		pies.add_child(cs)
		_hito(p, "salta")
	return Vector3(x, y, _p1.y)

# ------------------------------------------------------------------ 2 · escalada

func _pozo_que_sube(f: Vector3) -> Vector3:
	_umbral(f.x, f.y, f.z, f.z - 9.0, 2)
	var r := 4.8
	var c := Vector3(f.x, f.y, f.z - 9.0 - 1.5 - r)
	o.b(c.x - 1.8, c.y - 1.5, c.z + r, c.x + 1.8, c.y, c.z + r + 1.5, "losa", true, PIED)
	o.b(c.x - r, c.y - 0.5, c.z - r, c.x + r, c.y, c.z + r, "losa", true, PIED * 0.8)
	_hito(Vector3(c.x, c.y, c.z + r - 1.4))
	_hito(Vector3(c.x - 3.4, c.y, c.z + 3.4))
	var y0 := c.y
	var fin := _caracol(c, r, 1.9, 2.5, 2.2, 13, 2.1, 0.5, false)
	_brocal(c, r, fin.y - y0 + 8.0, fin.y - y0, 1.9)
	# la losa que sube: cierra el pozo entero, con pinchos de luz en el borde
	var b2 := AnimatableBody3D.new()
	b2.sync_to_physics = false
	b2.position = c + Vector3.DOWN * POZO_BAJO
	add_child(b2)
	var g := DimObra.new(b2)
	g.b(-r + 0.03, -2.0, -r + 0.03, r - 0.03, 0.0, r - 0.03, "basalto", false, Color(1.3, 1.1, 0.95))
	for i in 5:
		for s: float in [-1.0, 1.0]:
			g.b(-r + 0.3 + i * 0.9 - 0.03, 0.0, -r + 0.3, -r + 0.3 + i * 0.9 + 0.03, 0.02, r - 0.3, "signo", false, DimObra.brillo(Color(1.0, 0.30, 0.10), 1.3)) if s < 0.0 else \
			g.b(r - 0.3 - i * 0.9 - 0.03, 0.0, -r + 0.3, r - 0.3 - i * 0.9 + 0.03, 0.02, r - 0.3, "signo", false, DimObra.brillo(Color(1.0, 0.30, 0.10), 1.3))
	g.acaba()
	var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(Vector3(r * 2 - 0.06, 2.0, r * 2 - 0.06)); cs.position.y = -1.0
	b2.add_child(cs)
	_pozo = {"n": b2, "c": c, "r": r, "y0": y0, "fin": fin.y, "va": false, "t": 0.0}
	_hito(fin)
	return fin + Vector3(0, 0, -0.95 - 1.5)

const POZO_V := 0.52                      # m/s a los que sube la losa
const POZO_BAJO := 3.0                    # y desde cuánto más abajo sale
# ------------------------------------------------------------------ 3 · velocidad

func _tras_la_llama(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 3)
	var z := f.z - 9.0
	var z0 := z
	# [largo de suelo, hueco que sigue, qué hay encima]
	var tr := [[14.0, 2.8, ""], [11.0, 3.0, "muro"], [12.0, 2.6, "dintel"], [9.0, 3.2, ""], [13.0, 2.8, "muros"], [12.0, 3.0, "dintel"], [10.0, 3.2, "muro"], [15.0, 0.0, ""]]
	var largo := 0.0
	for q: Array in tr: largo += float(q[0]) + float(q[1])
	_nave(x, y, z, z - largo, 9.0, 8.5, 12.0)
	for q: Array in tr:
		var l: float = q[0]
		o.b(x - 2.6, y - 1.4, z - l, x + 2.6, y, z, "losa", true, PIED)
		for s: float in [-1.0, 1.0]:
			o.b(x + s * 2.35 - 0.05, y, z - l, x + s * 2.35 + 0.05, y + 0.015, z, "signo", false, DimObra.brillo(ORO, 0.8))
		match String(q[2]):
			"muro", "muros":
				for i in (2 if q[2] == "muros" else 1):
					o.b(x - 2.6, y, z - l * 0.45 - 0.25 - i * 4.0, x + 2.6, y + 0.85, z - l * 0.45 + 0.25 - i * 4.0, "sillar", true, PIED)
					_hito(Vector3(x, y, z - l * 0.45 - 1.6 - i * 4.0))
			"dintel":
				var d := z - l * 0.5
				o.b(x - 2.6, y + 1.14, d - 0.6, x + 2.6, y + 3.4, d + 0.6, "piedra", true, PIED)
				for s: float in [-1.0, 1.0]:
					o.b(x + s * 2.0, y, d - 0.7, x + s * 2.6, y + 1.14, d + 0.7, "piedra", true, PIED * 0.9)
				_hito(Vector3(x, y, d - 2.2))
		_hito(Vector3(x, y, z - l + 0.9))
		z -= l
		if float(q[1]) > 0.0:
			z -= float(q[1])
			_hito(Vector3(x, y, z - 1.0), "salta")
	_carrera = {"x": x, "y": y, "z0": z0, "z1": z, "s": 7.0, "va": false, "t": 0.0}
	return Vector3(x, y, z)

const LLAMA_V := 4.5
const LLAMA_LEJOS := 19.0
# ------------------------------------------------------------------ 4 · acrobacias

## 0 adelante · 1 atrás · 2 lateral · -1 no es un mortal (vale cualquiera de su familia, con o sin tirabuzón)
static func clase(nombre: String) -> int:
	var n := nombre.to_lower()
	for q: Array in [[2, ["sideflip", "aerial"]], [-1, ["handspring", "cartwheel", "round-off", "butterfly"]], [0, ["front", "webster", "rudi", "arabian", "dash bomb"]],
			[1, ["backflip", "back half", "gainer", "layout", "piru", "cork", "chutada", "full"]]]:
		if (q[1] as Array).any(func(x: String) -> bool: return n.contains(x)): return q[0]
	return -1

func _anillos(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 4)
	var z := f.z - 9.0
	var orden := [0, 2, 1, 0, 1]
	_nave(x, y, z, z - orden.size() * 9.4, 13.0, 10.0, 13.0)
	for i in orden.size():
		o.b(x - 3.4, y - 1.2, z - 7.0, x + 3.4, y, z, "losa", true, PIED)
		_corona(Vector3(x, y + 0.012, z - 3.2), 2.2, 0.05, "signo", DimObra.brillo(ORO, 0.9))
		_corona(Vector3(x, y + 0.012, z - 3.2), 1.7, 0.02, "signo", DimObra.brillo(ORO, 0.6))
		var n := Node3D.new()
		n.position = Vector3(x, y + 1.75, z - 3.2)
		add_child(n)
		var tm := TorusMesh.new(); tm.inner_radius = 1.52; tm.outer_radius = 1.66; tm.rings = 48; tm.ring_segments = 8
		var aro := MeshInstance3D.new(); aro.mesh = tm; aro.rotation.x = PI * 0.5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = ORO * 0.40
		aro.material_override = m
		aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(aro)
		_flecha(n, int(orden[i]), m)
		# la hoja de luz que cierra el paso hasta que el anillo arde
		var h := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(6.8, 4.0); h.mesh = qm
		h.position = Vector3(x, y + 2.0, z - 6.6)
		var hm := ShaderMaterial.new()
		hm.shader = load("res://shaders/cascada/hoja.gdshader")
		hm.set_shader_parameter("ruido", _ruido)
		h.material_override = hm
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(h)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(Vector3(6.8, 5.0, 0.2)); cs.position = Vector3(x, y + 2.5, z - 6.6)
		sb.add_child(cs); sb.set_meta("no_trepar", true)
		add_child(sb)
		_aros.append({"n": n, "m": m, "h": h, "hm": hm, "cs": cs, "cual": int(orden[i]), "p": Vector3(x, y, z - 3.2), "on": false, "k": 0.0})
		_hito(Vector3(x, y, z - 2.6), "mortal%d" % i)
		_hito(Vector3(x, y, z - 5.0))
		z -= 9.4
		_hito(Vector3(x, y, z - 0.9), "salta")
	return Vector3(x, y, z)

## El mortal que pide, dibujado: un giro con punta. Adelante y atrás, de perfil; el lateral, de frente con el cuerpo
func _flecha(n: Node3D, cual: int, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sg := 1.0 if cual != 1 else -1.0
	var p0 := Vector2(-0.75 * sg, -0.25) if cual < 2 else Vector2(-0.8, -0.1)
	var ant := Vector2.ZERO
	for i in 19:
		var u := i / 18.0
		var a := lerpf(PI * 1.08, -PI * 0.55, u)
		var q := Vector2(cos(a) * 0.72 * sg, sin(a) * 0.72)
		if i > 0:
			var d := (q - ant).normalized().orthogonal() * (0.05 + 0.05 * u)
			for v: Vector2 in [ant - d, ant + d, q + d, ant - d, q + d, q - d]:
				st.add_vertex(Vector3(v.x, v.y, 0))
		ant = q
	var di := Vector2(sin(-PI * 0.55) * -1.0 * sg, -cos(-PI * 0.55)).normalized() * -1.0
	di = Vector2(-0.98 * sg, 0.15).normalized()
	var la := di.orthogonal()
	for v: Vector2 in [ant + di * 0.36, ant + la * 0.22, ant - la * 0.22]:
		st.add_vertex(Vector3(v.x, v.y, 0))
	if cual == 2:                                        # lateral: dos brazos abiertos en cruz dentro del giro
		for v: Array in [[-0.42, 0.0, 0.42, 0.0, 0.05], [0.0, -0.36, 0.0, 0.30, 0.05]]:
			var a2 := Vector2(v[0], v[1]); var b2 := Vector2(v[2], v[3]); var d := (b2 - a2).normalized().orthogonal() * float(v[4])
			for w: Vector2 in [a2 - d, a2 + d, b2 + d, a2 - d, b2 + d, b2 - d]:
				st.add_vertex(Vector3(w.x, w.y, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mm := (m as StandardMaterial3D)
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)

func truco(nombre: String, _q: float) -> void:
	if run_ == null: return
	var p := run_.player.global_position - position
	var cl := clase(nombre)
	for a: Dictionary in _aros:
		if a.on or int(a.cual) != cl:
			continue
		if Vector2(p.x - a.p.x, p.z - a.p.z).length() < 3.2 and absf(p.y - a.p.y) < 2.5:
			a.on = true
			(a.cs as CollisionShape3D).set_deferred("disabled", true)
			run_.son("estrella", ["chime", 1.0, 0.8 + 0.1 * _aros.find(a)], 0.7)
			run_.destello(0.35, 0.5, 1.0)
			return

# ------------------------------------------------------------------ 5 · mecanismos

func _contrapesos(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 5)
	var z := f.z - 9.0
	var xs := [0.0, 1.6, 2.4, 1.2, -0.8, -2.2, -1.2, 0.0]
	var largo := 3.3 * xs.size() + 1.2
	_nave(x, y, z, z - largo, 13.0, 12.0, 16.0)
	for i in xs.size():
		var c := Vector3(x + float(xs[i]), y, z - 0.9 - 3.3 * (i + 0.5))
		var b2 := AnimatableBody3D.new()
		b2.sync_to_physics = false
		b2.position = c
		add_child(b2)
		var g := DimObra.new(b2)
		g.cil(Vector3(0, -0.35, 0), 0.95, 0.7, "losa", false, Basis(), 24, 1.05, PIED)
		_aro_en(g, 0.70)
		g.cil(Vector3(0, -8.0, 0), 0.34, 15.0, "basalto", false, Basis(), 10, 0.34)
		g.acaba()
		var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(Vector3(1.75, 0.7, 1.75)); cs.position.y = -0.35
		b2.add_child(cs)
		_pesas.append({"n": b2, "p": c, "k": 0.0 if i == 0 else 1.0, "on": false})      # k: 0 arriba · 1 hundida
		_hito(c, "pesa%d" % i)
	# el reloj del muro del fondo: una aguja por cada piedra que has movido
	var rel := Vector3(x, y + 7.4, z - largo + 0.25)
	o.cil(rel, 3.1, 0.3, "piedra", false, Basis(Vector3.RIGHT, PI * 0.5), 48, 3.1, PIED)
	o.b(x - 1.7, y + 3.9, z - largo, x + 1.7, y + 12.0, z - largo + 0.1, "sillar", false, PIED * 0.9)
	for i in xs.size():
		var a := PI * 0.5 - TAU * i / xs.size()
		o.caja(rel + Vector3(cos(a) * 2.6, sin(a) * 2.6, 0.18), Vector3(0.5, 0.14, 0.06), "signo", false, DimObra.brillo(ORO, 1.3), Basis(Vector3.BACK, a))
	var ag := Node3D.new(); ag.position = rel + Vector3(0, 0, 0.24); add_child(ag)
	var go := DimObra.new(ag)
	go.b(-0.07, -0.4, -0.03, 0.07, 2.1, 0.03, "oro", false)
	go.acaba()
	_agujas = [ag, 0.0]
	return Vector3(x, y, z - largo)

# ------------------------------------------------------------------ 6 · plataformas en órbita

func _bloques(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 6)
	var z := f.z - 9.0
	var R := 6.2
	var tam := 2.7
	var paso := R * 2.0 + tam + 1.6
	_nave(x, y, z, z - paso * 2.0 - 5.0, 21.0, 16.0, 18.0)
	for k in 2:
		var c := Vector3(x, y, z - 0.8 - tam * 0.5 - R)
		o.columna(c - Vector3.UP * 18.0, 2.0, 32.0, "piedra", 40 + k, true, PIED)
		for j in 3:
			o.cil(c + Vector3.UP * (1.5 + j * 3.2), 2.12, 0.16, "signo", false, Basis(), 32, 2.12, DimObra.brillo(ORO, 0.9))
		var bl := []
		for i in 5:
			var b2 := AnimatableBody3D.new()
			b2.sync_to_physics = false
			add_child(b2)
			var g := DimObra.new(b2)
			g.b(-tam * 0.5, -0.9, -tam * 0.5, tam * 0.5, 0.0, tam * 0.5, "losa", false, PIED)
			g.b(-tam * 0.5 - 0.05, -0.30, -tam * 0.5 - 0.05, tam * 0.5 + 0.05, -0.14, tam * 0.5 + 0.05, "oro", false)
			_aro_en(g, 0.85)
			g.acaba()
			var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(Vector3(tam, 0.9, tam)); cs.position.y = -0.45
			b2.add_child(cs)
			bl.append(b2)
		_orbitas.append({"c": c, "r": R, "v": 0.20 if k == 0 else -0.20, "b": bl, "a": 0.0})
		_hito(Vector3(x, y, c.z + R), "sube%d" % k)
		z = c.z - R - tam * 0.5 - 0.8
		o.b(x - 2.4, y - 1.4, z - (2.6 if k == 0 else 5.0), x + 2.4, y, z, "losa", true, PIED)
		_hito(Vector3(x, y, z - 1.2), "baja%d" % k)
		z -= 2.6 if k == 0 else 5.0
	return Vector3(x, y, z)

# ------------------------------------------------------------------ 7 · todo junto

func _todo_junto(f: Vector3) -> Vector3:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 7)
	var z := f.z - 9.0
	var z0 := z
	var tr := [[6.0, 2.6, 0.0, ""], [5.0, 2.8, 1.0, ""], [7.0, 2.6, 0.2, "muro"], [1.3, 1.9, 1.2, ""], [1.3, 1.9, 0.2, ""], [1.3, 2.0, -0.9, ""], [7.5, 2.8, -0.4, "dintel"], [5.0, 2.8, 0.6, ""],
		[7.0, 2.8, 0.0, "muro"], [1.3, 1.9, -1.0, ""], [1.3, 1.9, 0.0, ""], [7.5, 2.8, 0.6, "dintel"], [6.0, 2.6, 0.0, ""], [6.0, 0.0, 0.0, ""]]
	var largo := 0.0
	for q: Array in tr: largo += float(q[0]) + float(q[1])
	_nave(x, y, z, z - largo, 12.0, 11.0, 20.0)
	for i in tr.size():
		var q: Array = tr[i]
		var l: float = q[0]
		var cx := x + float(q[2])
		var an := 1.3 if l < 2.0 else 3.6
		var n := maxi(int(round(l / 2.0)), 1)                     # cada tramo son losas sueltas que se caen detrás de ti
		for j in n:
			var b2 := AnimatableBody3D.new()
			b2.sync_to_physics = false
			b2.position = Vector3(cx, y, z - l * (j + 0.5) / n)
			add_child(b2)
			var g := DimObra.new(b2)
			g.b(-an * 0.5, -0.8, -l / n * 0.5 + 0.01, an * 0.5, 0.0, l / n * 0.5 - 0.01, "losa", false, PIED * (0.9 + 0.1 * (j % 2)))
			g.b(-an * 0.5 + 0.12, 0.0, -0.04, an * 0.5 - 0.12, 0.012, 0.04, "signo", false, DimObra.brillo(ORO, 0.9))
			g.acaba()
			var cs := CollisionShape3D.new(); cs.shape = CiudadObra._box(Vector3(an, 0.8, l / n)); cs.position.y = -0.4
			b2.add_child(cs)
			_losas.append({"n": b2, "p": b2.position, "h": l / n * 0.5, "an": an * 0.5, "t": -1.0, "v": 0.0, "ult": i == tr.size() - 1})
		match String(q[3]):
			"muro":
				o.b(cx - 1.8, y, z - l * 0.5 - 0.22, cx + 1.8, y + 0.8, z - l * 0.5 + 0.22, "sillar", true, PIED)
				_hito(Vector3(cx, y, z - l * 0.5 - 1.5))
			"dintel":
				var d := z - l * 0.5
				o.b(cx - 2.2, y + 1.14, d - 0.5, cx + 2.2, y + 3.2, d + 0.5, "piedra", true, PIED)
				for s: float in [-1.0, 1.0]:
					o.b(cx + s * 1.8, y - 20.0, d - 0.6, cx + s * 2.4, y + 3.2, d + 0.6, "piedra", true, PIED * 0.9)
				_hito(Vector3(cx, y, d - 2.0))
		if l > 2.0:
			_hito(Vector3(cx, y, z - l + 0.7))
		z -= l + float(q[1])
		if i < tr.size() - 1:
			_hito(Vector3(x + float(tr[i + 1][2]), y, z - (0.65 if float(tr[i + 1][0]) < 2.0 else 1.0)), "salta")
	_sala.z7 = z0
	return Vector3(x, y, z)

# ------------------------------------------------------------------ la cámara del final

func _camara(f: Vector3) -> void:
	var x := f.x; var y := f.y
	_umbral(x, y, f.z, f.z - 9.0, 8)
	var R := 30.0
	var H := 42.0
	var c := Vector3(x, y, f.z - 9.0 - R + 1.0)
	var vet := ShaderMaterial.new()
	vet.shader = load("res://shaders/cascada/veta.gdshader")
	DimObra._dm["veta"] = vet                                      # el constructor la usa por su nombre
	o.cil(c - Vector3.UP * 1.0, R + 2.0, 2.0, "losa", true, Basis(), 64, R + 2.0, PIED * 0.8)
	for k in 5:                                                    # anillos del suelo, y los radios que salen del centro
		_corona(c + Vector3.UP * 0.012, 3.0 + k * 5.4, 0.16, "veta")
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector3(sin(a), 0, cos(a))
		var bs := Basis(Vector3.UP, a)
		o.caja(c + d * 14.4 + Vector3.UP * 0.006, Vector3(0.10, 0.012, 21.6), "veta", false, Color.WHITE, bs)
		if i != 0:                                                 # el muro, en dieciséis paños (el del sur es la puerta)
			o.caja(c + d * (R + 1.0) + Vector3.UP * H * 0.5, Vector3(12.6, H, 2.0), "sillar", true, PIED * 0.62, bs)
		else:
			for s: float in [-1.0, 1.0]:
				o.caja(c + d * (R + 1.0) + bs * Vector3(s * 4.2, H * 0.5, 0), Vector3(4.4, H, 2.0), "sillar", true, PIED * 0.62, bs)
			o.caja(c + d * (R + 1.0) + Vector3.UP * (H + 4.0) * 0.5, Vector3(4.4, H - 4.0, 2.0), "sillar", true, PIED * 0.62, bs)
		var e := Basis(Vector3.UP, a + PI / 16.0)
		var q := c + e * Vector3(0, 0, R - 2.6)
		o.columna(q, 1.25, H - 9.0, "piedra", i, true, PIED * 0.85)
		for s: float in [-0.55, 0.0, 0.55]:                        # vetas que suben por la columna y se juntan arriba
			o.caja(q + e * Vector3(s, (H - 9.0) * 0.5 + 0.8, -1.20), Vector3(0.07, H - 11.0, 0.08), "veta", false, Color.WHITE, e)
		var arr := c + e * Vector3(0, H - 7.6, R - 2.6)
		var cen := c + Vector3.UP * (H + 3.0) + e * Vector3(0, 0, 4.0)
		var dd := cen - arr                                         # nervios de la bóveda
		var yy := dd.normalized(); var xx := yy.cross(e * Vector3.BACK).normalized()
		var bn := Basis(xx, yy, xx.cross(yy))
		o.caja((arr + cen) * 0.5, Vector3(1.0, dd.length(), 1.2), "piedra", false, PIED * 0.6, bn)
		o.caja((arr + cen) * 0.5 + bn * Vector3(0, 0, -0.63), Vector3(0.10, dd.length(), 0.05), "veta", false, Color.WHITE, bn)
		o.caja((arr + cen) * 0.5 + bn * Vector3(0, 0, 0.63), Vector3(0.10, dd.length(), 0.05), "veta", false, Color.WHITE, bn)
	o.cil(c + Vector3.UP * (H + 5.0), R + 2.0, 2.0, "sillar", false, Basis(), 32, 6.0, PIED * 0.4)
	_sala.merge({"c": c, "r": R, "vet": vet, "onda": 0.0, "luces": []})
	for i in 4:                                                    # las luces de la sala, apagadas
		var a := TAU * (i + 0.5) / 4.0
		var l := luz(c + Vector3(sin(a) * 17.0, 11.0, cos(a) * 17.0), ORO, 0.0, 30.0)
		l.visible = false
		_sala.luces.append(l)
	_hito(c + Vector3(0, 0, R - 8.0))
	_hito(c + Vector3(0, 0, 3.0), "quieto")

func _aro_en(g: DimObra, r: float) -> void:
	for i in 32:
		var a0 := TAU * i / 32.0; var a1 := TAU * (i + 1) / 32.0
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		g.cuad(d0 * (r - 0.05) + Vector3.UP * 0.01, d1 * (r - 0.05) + Vector3.UP * 0.01, d1 * (r + 0.05) + Vector3.UP * 0.01, d0 * (r + 0.05) + Vector3.UP * 0.01, Vector3.UP, "signo", DimObra.brillo(ORO, 1.0))

func _corona(c: Vector3, r: float, w: float, m: String, tono := Color.WHITE) -> void:
	var n := 72
	for i in n:
		var a0 := TAU * i / n; var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		o.cuad(c + d0 * (r - w), c + d1 * (r - w), c + d1 * (r + w), c + d0 * (r + w), Vector3.UP, m, tono)

# ------------------------------------------------------------------ cada fotograma

func marca() -> Variant:
	return null

func rehace() -> void:
	_pozo.va = false
	_pozo.n.position.y = float(_pozo.c.y) - POZO_BAJO
	_carrera.va = false; _carrera.s = 7.0; _carrera.t = 0.0
	for l: Dictionary in _losas:
		l.t = -1.0; l.v = 0.0
		l.n.position = l.p
		l.n.visible = true
	for i in _pesas.size():
		_pesas[i].k = 0.0 if i == 0 else 1.0
		_pesas[i].on = false
	if _agujas.size() > 0: _agujas[1] = 0.0

func _physics_process(dt: float) -> void:
	if run_ == null or not is_inside_tree():
		return
	_mueve(dt)

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	run_ = run
	vida.vive(dt, p)
	# se ha caído: por debajo de su último punto de control (en los pozos, una vuelta entera más abajo)
	caida = (run.cp[0] as Vector3).y - position.y - 7.5
	for i in _chorros.size():
		var q: Array = chorro(i)
		_chorros[i].k = q[0]
		(_chorros[i].m as ShaderMaterial).set_shader_parameter("fuerza", q[0])
	_ve_la_llama(dt, p)
	for a: Dictionary in _aros:
		a.k = move_toward(float(a.k), 1.0 if a.on else 0.0, dt * 1.6)
		(a.m as StandardMaterial3D).albedo_color = ORO * lerpf(0.85 + 0.2 * sin(t * 2.0), 2.6, a.k)
		(a.hm as ShaderMaterial).set_shader_parameter("vivo", 1.0 - float(a.k))
		a.h.visible = a.k < 0.99
	if float(_sala.onda) <= 0.0:                                  # al entrar en la cámara se apaga la claridad: solo queda la llama
		var k := smoothstep(float(_sala.c.z) + float(_sala.r) + 8.0, float(_sala.c.z) + float(_sala.r) - 6.0, p.z) if p.y > _sala.c.y - 6.0 else 0.0
		env.ambient_light_energy = lerpf(1.25, 0.42, k)
		soles[0].light_energy = lerpf(0.95, 0.10, k); soles[1].light_energy = lerpf(0.34, 0.05, k)
	else:
		soles[0].light_energy = move_toward(soles[0].light_energy, 0.8, dt * 0.6)
	_ve_el_final(dt, p)

func _mueve(dt: float) -> void:
	t += dt
	var pl: PlayerController = run_.player
	var p := pl.global_position - position
	var suelo_ := pl.state == PlayerController.State.GROUND or pl.is_on_floor()
	# los golpes de agua arrancan de la pared al que está debajo
	for c: Dictionary in _chorros:
		if float(c.k) > 0.55 and absf(p.y - float(c.c.y)) < 3.0 and Vector2(p.x - c.c.x, p.z - c.c.z).length() < float(c.w) * 0.42 and not suelo_:
			pl.velocity = Vector3(c.n.x * 2.4, minf(pl.velocity.y, -3.0), c.n.z * 2.4)
	# la losa del pozo
	var z: Dictionary = _pozo
	if Vector2(p.x - z.c.x, p.z - z.c.z).length() < float(z.r) * 1.4 and p.z < float(z.c.z) + float(z.r) - 0.3 and p.y < float(z.fin) + 1.0:
		if not z.va and p.y > float(z.y0) - 1.0:
			z.va = true
			run_.tiembla(0.7, 0.6)
	if z.va:
		var y: float = z.n.position.y
		if y < float(z.fin) - 0.6:
			z.n.position.y = y + POZO_V * dt
		if p.z > float(z.c.z) - float(z.r) and p.y < y + 0.45 and p.y > y - 3.0 and y > float(z.y0) + 0.25 and not run_._busy:
			run_.caido()
	# las piedras que bajan con tu peso
	for i in _pesas.size():
		var w: Dictionary = _pesas[i]
		var d := p - (w.n as Node3D).position
		w.on = suelo_ and Vector2(d.x, d.z).length() < 1.15 and absf(d.y) < 0.35
		if w.on and i + 1 < _pesas.size():
			_pesas[i + 1].sube = t + 0.25
		var va := 0.0
		if w.on: va = 0.20                                        # por segundo: se hunde
		elif i > 0 and t < float(w.get("sube", -1.0)): va = -0.75      # la sube la anterior
		elif i > 0 and float(w.k) < 1.0 and not (i + 1 < _pesas.size() and _pesas[i + 1].on): va = 0.10
		elif i == 0: va = -0.5
		w.k = clampf(float(w.k) + va * dt, 0.0, 1.0)
		(w.n as Node3D).position.y = float(w.p.y) - 3.4 * smoothstep(0.0, 1.0, float(w.k))
		if w.on: _agujas[1] = float(i + 1)
	if _agujas.size() > 0:
		(_agujas[0] as Node3D).rotation.z = lerp_angle((_agujas[0] as Node3D).rotation.z, -TAU * float(_agujas[1]) / maxf(_pesas.size(), 1.0), 1.0 - exp(-dt * 4.0))
	# los bloques en órbita (llevan encima a quien los pisa)
	for q: Dictionary in _orbitas:
		if absf(p.z - float(q.c.z)) > 40.0: continue
		var a0: float = q.a
		q.a = a0 + float(q.v) * dt
		for i in q.b.size():
			var n: AnimatableBody3D = q.b[i]
			var a: float = float(q.a) + TAU * i / float(q.b.size())
			var nuevo: Vector3 = (q.c as Vector3) + Vector3(sin(a), 0, cos(a)) * float(q.r)
			n.position = nuevo
			n.constant_linear_velocity = Vector3(cos(a), 0, -sin(a)) * float(q.r) * float(q.v)
	# las losas que se caen detrás de ti
	for l: Dictionary in _losas:
		var d: Vector3 = p - (l.p as Vector3)
		if l.t < 0.0:
			if suelo_ and not l.ult and absf(d.x) < float(l.an) + 0.2 and absf(d.z) < float(l.h) + 0.1 and absf(d.y) < 0.4:
				l.t = 0.0
		else:
			l.t += dt
			if l.t > 0.85:
				l.v += 11.0 * dt
				l.n.position.y -= float(l.v) * dt
				l.n.rotation.z = (float(l.t) - 0.85) * 0.35
				if l.n.position.y < float(l.p.y) - 26.0: l.n.visible = false
			elif l.t > 0.4:
				l.n.position.y = float(l.p.y) + sin(t * 70.0) * 0.012

## La llama: alumbra los pilares, corre delante de ti y espera en la cámara del final
func _ve_la_llama(dt: float, p: Vector3) -> void:
	_oculto.set_shader_parameter("pies", p + position)
	var z1 := _p1.y
	if p.z < _p1.x + 12.0 and p.z > z1 - 2.0 and p.y > float(_pozo.y0) - 14.0 and p.y < float(_pozo.y0) + 6.0:
		_llama.visible = true
		var u := 0.5 - 0.5 * cos(t * 0.55)                        # va y viene, sin prisa
		_llama.position = Vector3(float(_pozo.c.x) + sin(t * 1.3) * 1.6, float(_pozo.y0) + 2.2 + sin(t * 2.1) * 0.3, lerpf(_p1.x - 1.0, z1 + 1.0, u))
		_oculto.set_shader_parameter("llama", _llama.position + position)
		_llama_m.set_shader_parameter("vida", 1.0)
		_llama_l.light_energy = 3.4
		return
	var c: Dictionary = _carrera
	if p.y > float(c.y) - 9.0 and p.z < float(c.z0) + 8.0 and p.z > float(c.z1) - 3.0:
		_llama.visible = true
		if p.z < float(c.z0) - 0.5 and not c.va:
			c.va = true
			run_.son("estrella", ["chime", 0.8, 1.3], 0.5)
		var delante: float = (float(c.z0) - float(c.s)) * -1.0 + p.z       # metros que te saca
		if c.va:
			c.s = minf(maxf(float(c.s) + LLAMA_V * dt, float(c.z0) - p.z + 5.0), float(c.z0) - float(c.z1) - 1.0)
			c.t = float(c.t) + dt if delante > LLAMA_LEJOS else maxf(float(c.t) - dt * 2.0, 0.0)
			if c.t > 2.2 and not run_._busy:
				run_.caido()
		var viva := clampf(1.0 - float(c.t) / 2.2, 0.0, 1.0)
		var s: float = c.s
		_llama.position = Vector3(float(c.x) + sin(s * 0.35) * 0.9, float(c.y) + 1.7 + absf(sin(s * 0.5)) * 0.5, float(c.z0) - s)
		_llama_m.set_shader_parameter("vida", viva)
		_llama_l.light_energy = 3.4 * viva
		return
	if _final != "" or (p.y > float(c.y) - 9.0 and p.z < float(_sala.c.z) + float(_sala.r) + 9.0):
		return
	_llama.visible = false

## La cámara del final: la luz huye de quien la persigue y viene a quien se para
func _ve_el_final(dt: float, p: Vector3) -> void:
	var c: Vector3 = _sala.c
	var vel := (p - _pos_antes).length() / maxf(dt, 0.001)
	_pos_antes = p
	if _final == "":
		if p.z > c.z + float(_sala.r) + 6.0 or p.y < c.y - 4.0:
			return
		_final = "huye"
		_llama.visible = true
		_llama.position = c + Vector3(0, 2.0, -6.0)
		_llama_m.set_shader_parameter("vida", 1.0)
		_llama_l.light_energy = 3.0
		_tf = 0.0
	_tf += dt
	match _final:
		"huye":
			var d := _llama.position - p; d.y = 0.0
			var q := _llama.position
			if vel > 0.5:
				_sala.quieto = 0.0
				if d.length() < 9.0:                                 # se aparta, rodeando la sala sin salirse
					var w := (d.normalized() + (c - q).normalized() * clampf(Vector2(q.x - c.x, q.z - c.z).length() / 20.0, 0.0, 1.4)).normalized()
					q += Vector3(w.x, 0, w.z) * (9.5 - d.length() * 0.6) * dt
			else:
				_sala.quieto = float(_sala.get("quieto", 0.0)) + dt
				if float(_sala.quieto) > 1.6:
					q = q.lerp(Vector3(p.x, q.y, p.z), 1.0 - exp(-dt * 0.9))
					if d.length() < 1.1:
						_final = "entra"; _tf = 0.0
						run_.toma_mando({})
			q.y = lerpf(q.y, p.y + 1.7 + sin(t * 1.6) * 0.15, 1.0 - exp(-dt * 2.0))
			_llama.position = q
		"entra":                                                     # se posa en el pecho y se apaga todo
			_llama.position = _llama.position.lerp(p + Vector3.UP * 1.25, 1.0 - exp(-dt * 5.0))
			_llama_m.set_shader_parameter("vida", 1.0 + _tf)
			if _tf > 0.9:
				_final = "estalla"; _tf = 0.0
				_sala.desde = p + Vector3.UP * 1.0
				var f := FormaPoder.pon(run_.game)
				_sala.forma = f
				var e := FusionEscena.empieza(run_.game, f, FormaPoder.ANCESTRAL)
				e.estalla.connect(func() -> void:
					_sala.onda = 0.5
					run_.tiembla(1.0, 0.5)
					run_.son("ancestral", ["chime", 1.0, 0.5], 1.0))
		"estalla":
			_llama.visible = _tf < 1.0
			if float(_sala.onda) > 0.0:
				_sala.onda = float(_sala.onda) + dt * (9.0 + float(_sala.onda) * 0.35)
				var v: ShaderMaterial = _sala.vet
				v.set_shader_parameter("centro", (_sala.desde as Vector3) + position)
				v.set_shader_parameter("onda", _sala.onda)
				for l: OmniLight3D in _sala.luces:
					l.visible = true
					l.light_energy = 3.2 * smoothstep(12.0, 34.0, float(_sala.onda))
				env.ambient_light_color = FRIO.lerp(Color(0.86, 0.66, 0.44), smoothstep(8.0, 40.0, float(_sala.onda)))
				env.ambient_light_energy = lerpf(0.42, 1.35, smoothstep(8.0, 40.0, float(_sala.onda)))
			if _tf > 3.2:
				_final = "despierto"; _tf = 0.0
				run_.suelta_mando()
				CascadaRun.guarda_luz()
				run_.charla.di("c_despierta", true)
		"despierto":
			if float(_sala.onda) < 80.0:
				_sala.onda = float(_sala.onda) + dt * 24.0
				(_sala.vet as ShaderMaterial).set_shader_parameter("onda", _sala.onda)
			if _tf > 6.0 and not run_.charla.hablando():
				_final = "fin"
				run_.termina()
