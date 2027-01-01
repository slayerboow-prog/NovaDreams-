class_name DimBarrio
extends Dimension
## NO HAGAS RUIDO. Los saqueadores han llegado a por el cubo y hay que sacarlo del barrio sin que lo encuentren.
## Cinco tramos, siempre hacia delante:
##   1 · LOS PATIOS: se baja de la galería del quinto, terraza a terraza (1,4 m cada una). Una nave barre con su rayo: se espera
##       bajo los cobertizos a que pase.
##   2 · EL RASTREADOR: en el patio de manzana, un aparato que busca calor. Pegado a los motores de los aires no te distingue.
##   3 · LO QUE BUSCAN: un pasaje cubierto desde el que se oye hablar a dos saqueadores.
##   4 · AL OTRO LADO: tejados bajos, con otro rayo que va y viene.
##   5 · LA CORNISA: tres saqueadores vigilan la reja. Se pasa por encima, por una cornisa, solo mientras suena el autobús.

const SEMI := 6.0
const R_FOCO := 3.2
## Terrazas de la bajada: [z donde empieza, z donde acaba, altura]
const BAJADA := [[6.0, -4.0, 12.0], [-4.0, -9.0, 10.6], [-9.0, -14.0, 9.2], [-14.0, -19.0, 7.8], [-19.0, -24.0, 6.4], [-24.0, -29.0, 5.0], [-29.0, -34.0, 3.6], [-34.0, -38.0, 2.2], [-38.0, -44.0, 0.8]]
const REJA := Vector3(0.0, -4.5, -178.5)
const CORNISA := [-150.4, -166.0]             # entre estas z se camina por la cornisa (x = 5)
## Dónde esperar y qué mirar antes de seguir: [x, z, qué se espera («» nada, «f0» «f1» «f2» un foco, «bus» el autobús)]
const PLAN := [[0.0, -1.0, ""], [0.0, -16.6, "f0"], [0.0, -31.6, "f0"], [0.0, -45.5, "f1"], [4.3, -52.0, "f1"], [-4.3, -62.0, "f1"], [4.3, -72.0, "f1"], [-4.3, -82.0, "f1"],
	[0.0, -92.0, ""], [0.0, -99.0, "f2"], [0.0, -119.5, "f2"], [0.0, -136.0, ""], [5.0, -148.6, "bus"], [5.0, -167.4, ""], [2.0, -169.5, ""], [0.0, -172.5, ""], [0.0, -177.5, ""]]
var focos: Array = []                    # [{suelo: Vector3, de: Vector3, r, z0, z1, cono, charco, luz}]
var refugios: Array[AABB] = []           # dentro de estos huecos no te ven (cobertizos, sitios calientes, el pasaje)
var _abierta := false
var fase := 0                            # 0 la bajada · 1 el rastreador · 2 escuchando · 3 los tejados · 4 la cornisa · 5 dentro
var bus_x := -999.0
var _t := 0.0
var _visto := 0.0
var _oido := 0.0
var _naves: Array = []
var _dron: Node3D
var _bus: Node3D
var _saq: Array = []
var _r := RandomNumberGenerator.new()
var viva: CiudadViva
var _pint := 0
var guardian: Luchador                   # el que guarda la reja: no se pasa sin vérselas con él
var _duelo: CombateCine                  # el combate con él: una cinemática interactiva
var duelo_ganado := false
## El duelo se libra a lo largo del muro de la reja, en la franja despejada entre el muro y las cajas: así la cámara
## (que va por el lado del muro) no tiene nada delante
const PIE_DUELO := Vector3(0.65, -4.5, -178.1)         # el centro de esa franja: la pelea se mueve, y que tenga sitio a los cuatro lados
const MIRA_DUELO := Vector3(-1, 0, 0)
const PINTURAS := [Color(0.93, 0.86, 0.72), Color(0.90, 0.74, 0.58), Color(0.82, 0.80, 0.76), Color(0.94, 0.80, 0.66), Color(0.78, 0.74, 0.66), Color(0.92, 0.88, 0.80)]

func levanta() -> void:
	titulo = "BARCELONA · DE MADRUGADA"
	meta = "Baja por los patios. Que no os toque el rayo"
	suelo_de = "losa"
	caida = -12.0
	salida = Vector3(0.0, REJA.y, REJA.z + 1.5)
	controles = [[Vector3(0, 12.05, 2.0), Vector3.FORWARD], [Vector3(0, 7.85, -16.6), Vector3.FORWARD], [Vector3(0, 3.65, -31.6), Vector3.FORWARD], [Vector3(0, 0.05, -46.5), Vector3.FORWARD],
		[Vector3(-4.3, 0.05, -62.0), Vector3.FORWARD], [Vector3(-4.3, 0.05, -82.0), Vector3.FORWARD], [Vector3(0, 0.05, -95.0), Vector3.FORWARD], [Vector3(0, 1.05, -119.5), Vector3.FORWARD], [Vector3(0, -0.35, -140.0), Vector3.FORWARD], [Vector3(5.0, -0.35, -167.6), Vector3.FORWARD]]
	for q: Array in PLAN:
		ruta.append(Vector2(q[0], q[1]))
	_r.seed = 20270104
	o = DimObra.new(self)
	viva = CiudadViva.new()
	add_child(viva)
	viva.monta(o, 20270105)
	_bajada()
	_patio_de_manzana()
	_pasaje()
	_tejados()
	_cornisa()
	_ciudad()
	# vida: palomas dormidas en el patio, humo en un par de chimeneas y un avión que cruza
	viva.palomas(Vector3(-2.6, 0.0, -57.8), 6)
	viva.palomas(Vector3(2.4, 1.0, -106.0), 8)
	viva.humo(Vector3(4.2, 3.0, -127.0))
	viva.humo(Vector3(-4.4, 3.0, -108.0))
	viva.avion()
	tris = o.acaba()
	_haz_focos()
	_haz_bus()
	ambiente({"alto": Vector3(0.006, 0.008, 0.030), "medio": Vector3(0.030, 0.028, 0.075), "bajo": Vector3(0.20, 0.10, 0.20), "suelo": Vector3(0.02, 0.02, 0.03),
		"sol_a": Vector3(-0.5, 0.7, -1.0), "sol_a_c": Vector3(0.80, 0.86, 1.0), "sol_a_t": 0.030, "estrellas": 1.0, "nubes": 0.32, "nube_c": Vector3(0.30, 0.20, 0.36)},
		Color(0.50, 0.50, 0.78), 1.45, Color(0.12, 0.10, 0.18), 0.0020)
	sol(Vector3(-0.5, 0.7, -1.0), Color(0.62, 0.72, 1.0), 1.45)
	sol(Vector3(0.6, 0.35, 0.7), Color(0.66, 0.42, 1.0), 0.55)             # el resplandor violeta de las naves, por detrás

# ------------------------------------------------------------------ la obra

func _cuerpo(z0: float, z1: float, y: float, _tono: Color) -> void:
	_pint += 1
	o.b(-SEMI, -26.0, z1, SEMI, y - 0.4, z0, "fachada", false, PINTURAS[_pint % PINTURAS.size()] * 0.85)

func _pretiles(z0: float, z1: float, y: float, alto := 1.1) -> void:
	for s: float in [-1.0, 1.0]:
		o.b(s * SEMI - 0.15 * (s + 1.0), y, z1, s * SEMI + 0.15 * (1.0 - s), y + alto, z0, "fachada", true, PINTURAS[_pint % PINTURAS.size()] * 0.9)

## Cobertizo: cuatro pies y un techo de chapa. Debajo no te ve nadie.
func _cobertizo(c: Vector3, t: Vector3) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			o.barra(c + Vector3(sx * t.x * 0.5, 0, sz * t.z * 0.5), c + Vector3(sx * t.x * 0.5, t.y, sz * t.z * 0.5), 0.04, "hierro", false)
	o.caja(c + Vector3(0, t.y + 0.04, 0), Vector3(t.x + 0.5, 0.08, t.z + 0.5), "chapa", false, Color(1.1, 1.15, 1.25), Basis(Vector3.RIGHT, 0.05))
	o.caja(c + Vector3(0, 0.012, 0), Vector3(t.x, 0.012, t.z), "signo", false, DimObra.brillo(Color(0.35, 0.9, 0.6), 0.35))       # la sombra segura, marcada
	refugios.append(AABB(c - Vector3(t.x * 0.5, 0.3, t.z * 0.5), Vector3(t.x, t.y + 0.3, t.z)))

func _bajada() -> void:
	for i in BAJADA.size():
		var q: Array = BAJADA[i]
		var tono := Color(0.58, 0.55, 0.56) * _r.randf_range(0.85, 1.05)
		o.b(-SEMI, float(q[2]) - 0.4, q[1], SEMI, q[2], q[0], "teja", true, Color(1.0, 0.95, 0.9) * _r.randf_range(0.85, 1.05))
		_cuerpo(q[0], q[1], q[2], tono)
		_pretiles(q[0], q[1], q[2])
		if i % 2 == 1:                                     # una bombilla de galería cada dos terrazas
			o.caja(Vector3(-SEMI + 0.4, float(q[2]) + 2.1, lerpf(q[0], q[1], 0.5)), Vector3(0.12, 0.12, 0.12), "luz", false, DimObra.brillo(Color(1.0, 0.78, 0.5), 2.4))
			luz(Vector3(-SEMI + 1.6, float(q[2]) + 2.0, lerpf(q[0], q[1], 0.5)), Color(1.0, 0.76, 0.48), 1.5, 8.0)
		# galerías de los vecinos a los lados: persianas, alguna luz, macetas
		for s: float in [-1.0, 1.0]:
			if _r.randf() < 0.6:
				o.caja(Vector3(s * (SEMI - 0.9), float(q[2]) + 0.25, lerpf(q[0], q[1], 0.5)), Vector3(0.5, 0.5, 0.5), "ladrillo", true, Color(0.8, 0.5, 0.4))
				o.caja(Vector3(s * (SEMI - 0.9), float(q[2]) + 0.75, lerpf(q[0], q[1], 0.5)), Vector3(0.6, 0.6, 0.6), "pintada", false, Color(0.12, 0.34, 0.16))
			if i % 2 == 0:
				viva.tendedero(Vector3(s * 3.4, float(q[2]) + 1.9, float(q[0]) - 0.4), Vector3(s * 3.4, float(q[2]) + 1.9, float(q[1]) + 0.4), 4)      # cuerda de tender, con la ropa al aire
	# la casa de Sebastián, detrás: la fachada con su ventana abierta y luz dentro
	o.b(-SEMI, 12.0, 6.0, SEMI, 20.0, 6.4, "fachada", true, PINTURAS[0])
	viva.ventanas(Vector3(-3.4, 16.0, 5.99), Vector3(0, 0, -1), 4.6, 8.0, 0.6, true)
	viva.ventanas(Vector3(3.4, 16.0, 5.99), Vector3(0, 0, -1), 4.6, 8.0, 0.6, true)
	o.caja(Vector3(0, 13.1, 5.98), Vector3(1.4, 2.1, 0.04), "luz", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 0.9))                 # el cubo, que no se apaga
	luz(Vector3(0, 13.4, 4.6), Color(0.62, 0.40, 1.0), 1.6, 8.0)
	# dos cobertizos donde esperar a que pase el rayo
	_cobertizo(Vector3(0, 7.8, -16.6), Vector3(4.4, 2.3, 3.0))
	_cobertizo(Vector3(0, 3.6, -31.6), Vector3(4.4, 2.3, 3.0))
	# el último escalón al suelo del patio
	o.b(-2.0, 0.0, -44.8, 2.0, 0.4, -44.0, "revoco", true)

func _aire(c: Vector3) -> void:
	# batería de máquinas de aire: echan calor. Pegado a ellas, el rastreador no distingue a nadie
	for k in 3:
		o.b(c.x - 0.5, 0.0 + k * 0.82, c.z - 0.45, c.x + 0.5, 0.78 + k * 0.82, c.z + 0.45, "chapa", true, Color(1.25, 1.28, 1.3))
		o.cil(Vector3(c.x - signf(c.x) * 0.515, 0.39 + k * 0.82, c.z), 0.28, 0.03, "metalp", false, Basis(Vector3.BACK, PI * 0.5), 14)
		o.caja(Vector3(c.x - signf(c.x) * 0.51, 0.4 + k * 0.82, c.z), Vector3(0.03, 0.5, 0.6), "luz", false, DimObra.brillo(Color(1.0, 0.5, 0.2), 1.3))
	luz(Vector3(c.x - signf(c.x) * 1.2, 1.1, c.z), Color(1.0, 0.55, 0.25), 1.6, 4.5)
	o.caja(Vector3(c.x - signf(c.x) * 1.25, 0.012, c.z), Vector3(1.9, 0.012, 2.6), "signo", false, DimObra.brillo(Color(1.0, 0.55, 0.2), 0.5))
	refugios.append(AABB(Vector3(c.x - signf(c.x) * 1.25 - 0.95, -0.3, c.z - 1.3), Vector3(1.9, 3.0, 2.6)))

func _patio_de_manzana() -> void:
	# el suelo del patio, las traseras de las casas a los lados y lo que hay por medio
	o.b(-SEMI, -0.5, -90.0, SEMI, 0.0, -44.0, "hormigon", true)
	for s: float in [-1.0, 1.0]:
		o.b(s * SEMI - 0.2 * (s + 1.0), 0.0, -90.0, s * SEMI + 0.2 * (1.0 - s), 9.0, -44.0, "fachada", true, PINTURAS[2 if s > 0.0 else 3] * 0.9)
		# las traseras de las casas dan al patio: ventanas de verdad, persianas a medio bajar, balcones con macetas
		viva.ventanas(Vector3(s * (SEMI - 0.41), 5.2, -67.0), Vector3(-s, 0, 0), 45.0, 7.6, 0.4, true)
	for q in [[4.6, -52.0], [-4.6, -62.0], [4.6, -72.0], [-4.6, -82.0]]:
		_aire(Vector3(q[0], 0, q[1]))
	# muretes y jardineras por medio (0,9 m): se pasan con las manos
	for q in [[-57.0, -2.5, 1.5], [-67.0, -1.5, 2.5], [-77.0, -2.5, 1.5]]:
		o.b(q[1], 0.0, float(q[0]) - 0.2, q[2], 0.9, float(q[0]) + 0.2, "ladrillo", true, Color(0.8, 0.55, 0.45))
	for k in 5:
		var x := _r.randf_range(-1.5, 1.5)
		var z := -49.0 - k * 8.5
		o.b(x - 0.5, 0.0, z - 0.5, x + 0.5, 0.55, z + 0.5, "ladrillo", true, Color(0.7, 0.48, 0.4))
		o.caja(Vector3(x, 1.1, z), Vector3(0.9, 1.1, 0.9), "pintada", false, Color(0.10, 0.28, 0.14))

func _saqueador(pie: Vector3, giro: float, agachado := false) -> void:
	var n := Node3D.new()
	n.position = pie
	n.rotation.y = giro
	add_child(n)
	var k := DimObra.new(n)
	var cuero := Color(0.9, 0.8, 1.2)
	var u := 1.12                                         # son más altos que una persona
	for sx: float in [-0.19, 0.19]:
		k.caja(Vector3(sx, 0.5, 0) * u, Vector3(0.20, 1.0, 0.24) * u, "basalto", false, cuero)
		k.caja(Vector3(sx, 0.08, -0.06) * u, Vector3(0.24, 0.16, 0.40) * u, "hierro", false)
	k.caja(Vector3(0, 1.32, 0) * u, Vector3(0.62, 0.72, 0.36) * u, "basalto", false, cuero)
	k.caja(Vector3(0, 1.42, -0.2) * u, Vector3(0.46, 0.44, 0.08) * u, "hierro", false, Color(2.0, 1.6, 2.6))      # peto
	k.caja(Vector3(0, 1.05, 0.26) * u, Vector3(0.44, 0.6, 0.24) * u, "hierro", false)                             # mochila
	for sx: float in [-0.42, 0.42]:
		k.caja(Vector3(sx, 1.62, 0) * u, Vector3(0.30, 0.20, 0.40) * u, "hierro", false, Color(2.0, 1.6, 2.6))    # hombreras
		k.caja(Vector3(sx, 1.18, -0.10) * u, Vector3(0.16, 0.66, 0.18) * u, "basalto", false, cuero, Basis(Vector3.RIGHT, 0.5))
	k.caja(Vector3(0, 1.90, 0) * u, Vector3(0.30, 0.34, 0.34) * u, "hierro", false)                               # casco
	k.caja(Vector3(0, 1.92, -0.176) * u, Vector3(0.24, 0.06, 0.02) * u, "luz", false, DimObra.brillo(Color(0.7, 0.3, 1.0), 3.0))   # visor
	k.caja(Vector3(0.12, 1.2, -0.46) * u, Vector3(0.10, 0.12, 0.62) * u, "hierro", false)                         # el rastreador que llevan
	k.caja(Vector3(0.12, 1.2, -0.78) * u, Vector3(0.06, 0.06, 0.03) * u, "luz", false, DimObra.brillo(Color(0.7, 0.3, 1.0), 2.4))
	k.acaba()
	if agachado:
		n.scale = Vector3(1, 0.86, 1)
	_saq.append(n)

func _pasaje() -> void:
	# pasaje cubierto entre el patio y la calle de atrás; a la derecha, tras una reja, dos saqueadores hablan
	o.b(-SEMI, -0.5, -100.0, SEMI, 0.0, -90.0, "hormigon", true, Color(0.8, 0.8, 0.82))
	o.b(-SEMI, 2.9, -100.0, 1.8, 3.2, -90.0, "medianera", false)               # el techo del pasaje
	o.b(-SEMI, 0.0, -100.0, -SEMI + 0.3, 2.9, -90.0, "medianera", true)
	o.b(-SEMI, 0.0, -90.3, -2.2, 2.9, -90.0, "medianera", true)
	o.b(2.2, 0.0, -90.3, SEMI, 9.0, -90.0, "medianera", true)
	for k in 9:                                            # la reja
		o.barra(Vector3(1.8, 0.0, -90.6 - k * 1.1), Vector3(1.8, 2.9, -90.6 - k * 1.1), 0.03, "hierro", false)
	o.forma(Vector3(1.8, 1.45, -95.0), CiudadObra._box(Vector3(0.1, 2.9, 10.0)), Transform3D(Basis(), Vector3(1.8, 1.45, -95.0)))
	o.barra(Vector3(1.8, 2.9, -90.0), Vector3(1.8, 2.9, -100.0), 0.03, "hierro", false)
	o.b(SEMI - 0.3, 0.0, -100.0, SEMI, 9.0, -90.3, "medianera", true)
	refugios.append(AABB(Vector3(-SEMI, -0.3, -100.0), Vector3(SEMI + 1.8, 3.2, 10.0)))
	_saqueador(Vector3(4.0, 0.0, -94.0), -1.9)
	_saqueador(Vector3(4.4, 0.0, -96.2), 2.4)
	luz(Vector3(4.2, 2.2, -95.0), Color(0.66, 0.42, 1.0), 3.0, 9.0)
	luz(Vector3(-2.5, 2.4, -95.0), Color(1.0, 0.8, 0.55), 1.2, 8.0)
	o.b(3.2, 0.0, -98.6, 5.4, 0.9, -97.6, "hierro", true, Color(1.6, 1.4, 2.2))                     # un cofre suyo
	o.caja(Vector3(4.3, 0.92, -98.1), Vector3(1.6, 0.03, 0.6), "luz", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 1.0))

func _tejados() -> void:
	# de la calle de atrás se sube a unos tejados bajos (1 m), con un patio de 2,6 m, un murete y una bajada de 1,4 m
	o.b(-SEMI, 0.5, -111.0, SEMI, 1.0, -100.0, "teja", true, Color(1.0, 0.95, 0.9) * _r.randf_range(0.85, 1.05))
	_cuerpo(-100.0, -111.0, 1.0, Color(0.52, 0.5, 0.5))
	o.b(-SEMI, 0.5, -134.0, SEMI, 1.0, -113.6, "teja", true, Color(1.0, 0.95, 0.9) * _r.randf_range(0.85, 1.05))
	_cuerpo(-113.6, -134.0, 1.0, Color(0.55, 0.52, 0.5))
	_pretiles(-100.0, -111.0, 1.0)
	_pretiles(-113.6, -134.0, 1.0)
	o.b(-SEMI, 1.0, -124.3, SEMI, 1.9, -124.0, "revoco", true, Color(0.62, 0.6, 0.6))
	_cobertizo(Vector3(0, 1.0, -119.5), Vector3(4.4, 2.3, 3.0))
	o.b(-SEMI, -0.9, -150.4, SEMI, -0.4, -134.0, "teja", true, Color(1.0, 0.95, 0.9) * _r.randf_range(0.85, 1.05))
	_cuerpo(-134.0, -150.4, -0.4, Color(0.5, 0.48, 0.5))
	_pretiles(-134.0, -150.4, -0.4)
	for k in 6:
		var x := (1.0 if k % 2 else -1.0) * _r.randf_range(3.3, 4.8)
		var z := -103.0 - k * 7.6
		var y := 1.0 if z > -134.0 else -0.4
		if absf(z + 112.3) < 2.0 or absf(z + 119.5) < 3.0:
			continue
		o.b(x - 0.32, y, z - 0.32, x + 0.32, y + 1.7, z + 0.32, "ladrillo", true, Color(0.8, 0.5, 0.42))
		o.b(x - 0.45, y + 1.7, z - 0.45, x + 0.45, y + 1.82, z + 0.45, "losa", false)

func _cornisa() -> void:
	# el patio de la reja, abajo (4,1 m), con los tres que vigilan; a la derecha, pegada al muro, la cornisa
	o.b(-SEMI, -5.0, -182.0, SEMI, -4.5, -150.4, "hormigon", true, Color(0.8, 0.8, 0.84))
	o.b(SEMI - 0.2, -4.5, -182.0, SEMI, 6.0, -150.4, "medianera", true)
	o.b(-SEMI, -4.5, -182.0, -SEMI + 0.2, 2.0, -150.4, "fachada", true, PINTURAS[4])
	viva.ventanas(Vector3(-SEMI + 0.21, -1.2, -166.0), Vector3(1, 0, 0), 30.0, 6.0, 0.35, true)
	o.b(-SEMI, -4.5, -150.7, SEMI, -0.9, -150.4, "ladrillo", false, Color(0.6, 0.42, 0.36))
	o.b(4.45, -0.62, -166.0, SEMI - 0.2, -0.4, -150.4, "losa", true, Color(0.8, 0.78, 0.76))                 # la cornisa: un palmo de piedra
	o.b(4.45, -4.5, -166.0, SEMI - 0.2, -0.62, -165.7, "medianera", false)
	# al final de la cornisa, una pila de cajas de los saqueadores por la que se baja de 1,4 en 1,4 m
	o.b(3.6, -4.5, -169.2, SEMI - 0.2, -0.4, -166.0, "hierro", true, Color(1.5, 1.4, 2.0))
	o.b(0.8, -4.5, -171.2, 3.6, -1.8, -167.4, "hierro", true, Color(1.3, 1.2, 1.8))
	o.b(-1.4, -4.5, -174.2, 1.6, -3.2, -171.2, "hierro", true, Color(1.5, 1.4, 2.0))
	for q in [[4.7, -0.38, -167.6], [2.2, -1.78, -169.3], [0.1, -3.18, -172.7]]:
		o.caja(Vector3(q[0], q[1], q[2]), Vector3(1.6, 0.02, 0.12), "luz", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 0.8))
	# la reja de las alcantarillas, en el muro del fondo, entreabierta
	o.b(-SEMI, -4.5, -182.3, SEMI, 2.0, -182.0, "medianera", true)
	o.caja(Vector3(0, -3.55, -181.97), Vector3(1.9, 1.9, 0.05), "basalto", false, Color(0.2, 0.2, 0.25))
	for k in 7:
		o.barra(Vector3(-0.9 + k * 0.3, -4.5, -181.9), Vector3(-0.9 + k * 0.3, -2.6, -181.9), 0.025, "hierro", false)
	o.caja(Vector3(0, -2.45, -181.94), Vector3(2.1, 0.12, 0.08), "luz", false, DimObra.brillo(Color(0.4, 1.0, 0.6), 0.9))
	luz(Vector3(0, -3.2, -180.4), Color(0.4, 1.0, 0.6), 1.0, 5.0)
	# los tres: uno mira hacia aquí, dos de espaldas, alrededor de una lámpara suya
	_saqueador(Vector3(-1.6, -4.5, -158.0), PI)
	_saqueador(Vector3(0.6, -4.5, -161.0), 0.25)
	_saqueador(Vector3(-2.6, -4.5, -162.0), -0.3)
	o.cil(Vector3(-1.0, -4.1, -160.2), 0.25, 0.8, "hierro", false, Basis(), 10)
	o.caja(Vector3(-1.0, -3.6, -160.2), Vector3(0.3, 0.3, 0.3), "luz", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 3.0))
	luz(Vector3(-1.0, -3.2, -160.2), Color(0.62, 0.36, 1.0), 2.4, 9.0)

func _ciudad() -> void:
	for ix in range(-8, 9):
		for iz in range(-10, 3):
			if ix == 0:
				continue
			var x := ix * 15.5 + _r.randf_range(-0.5, 0.5)
			var z := iz * 21.0 - 20.0
			var h := _r.randf_range(4.0, 16.0)
			o.b(x - 6.6, -26.0, z - 9.4, x + 6.6, h, z + 9.4, "fachada", false, PINTURAS[(ix * 3 + iz * 5 + 40) % PINTURAS.size()] * _r.randf_range(0.5, 0.75))
			if absi(ix) > 4:
				continue
			var cara := -1.0 if ix > 0 else 1.0
			for k in 12:
				if _r.randf() < 0.4:
					var c := Color(1.0, 0.72, 0.40) if _r.randf() < 0.8 else Color(0.5, 0.74, 1.0)
					o.caja(Vector3(x + cara * 6.62, h - 1.6 - (k / 4) * 2.9, z - 6.0 + (k % 4) * 4.0), Vector3(0.03, 1.3, 0.9), "luz", false, DimObra.brillo(c, _r.randf_range(0.2, 0.7)))
	# la calle del autobús, detrás del muro de la reja: farolas
	for k in 6:
		o.barra(Vector3(-50.0 + k * 20.0, -4.5, -190.0), Vector3(-50.0 + k * 20.0, 1.5, -190.0), 0.06, "hierro", false)
		o.caja(Vector3(-50.0 + k * 20.0, 1.6, -189.4), Vector3(0.3, 0.12, 0.9), "luz", false, DimObra.brillo(Color(1.0, 0.8, 0.5), 2.0))
	o.b(-80.0, -5.0, -196.0, 80.0, -4.5, -182.3, "asfalto", false)

# ------------------------------------------------------------------ naves, rayos, rastreador y autobús

func _mota(tam: float, c: Color, suma := true) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if suma else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = DimCasa._mota_humo()
	m.albedo_color = c
	m.disable_fog = true
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	return q

## Nave de los saqueadores: un casco afilado y oscuro, con los motores en violeta
func _nave(largo: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var k := DimObra.new(n)
	var u := largo / 10.0
	var casco := Color(0.55, 0.5, 0.75)
	k.caja(Vector3(0, 0, 0) * u, Vector3(3.2, 1.1, 7.0) * u, "basalto", false, casco)
	k.caja(Vector3(0, 0.1, -4.6) * u, Vector3(1.8, 0.7, 3.0) * u, "basalto", false, casco, Basis(Vector3.RIGHT, 0.14))
	k.caja(Vector3(0, 0.7, 0.6) * u, Vector3(1.6, 0.6, 3.0) * u, "hierro", false, Color(1.4, 1.2, 2.0))
	for sx: float in [-1.0, 1.0]:
		k.caja(Vector3(sx * 2.6, -0.1, 1.2) * u, Vector3(2.4, 0.3, 3.6) * u, "basalto", false, casco, Basis(Vector3.BACK, sx * 0.18))
		k.caja(Vector3(sx * 1.1, 0.0, 3.56) * u, Vector3(0.8, 0.6, 0.1) * u, "luz", false, DimObra.brillo(Color(0.66, 0.34, 1.0), 3.0))
	k.caja(Vector3(0, -0.58, -1.0) * u, Vector3(0.7, 0.1, 0.7) * u, "luz", false, DimObra.brillo(Color(0.8, 0.6, 1.0), 3.0))
	k.acaba()
	return n

func _foco(r: float, col: Color) -> Dictionary:
	var cono := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = r
	cm.height = 1.0
	cm.radial_segments = 20
	cm.cap_top = false
	cm.cap_bottom = false
	cono.mesh = cm
	var mh := StandardMaterial3D.new()
	mh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mh.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mh.cull_mode = BaseMaterial3D.CULL_DISABLED
	mh.albedo_color = Color(col.r, col.g, col.b, 0.16)
	mh.disable_fog = true
	cono.material_override = mh
	cono.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cono)
	var charco := _mota(r * 2.7, Color(col.r, col.g, col.b, 0.85))
	charco.rotation.x = -PI * 0.5
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = 8.0
	l.spot_range = 70.0
	l.spot_angle = 13.0
	add_child(l)
	return {"suelo": Vector3.ZERO, "de": Vector3.ZERO, "r": r, "cono": cono, "charco": charco, "luz": l}

func _haz_focos() -> void:
	var violeta := Color(0.72, 0.42, 1.0)
	for i in 3:
		var f := _foco(R_FOCO if i != 1 else 2.9, violeta if i != 1 else Color(1.0, 0.35, 0.5))
		focos.append(f)
	focos[0].z0 = -4.0;   focos[0].z1 = -44.0           # la nave sobre la bajada
	focos[1].z0 = -44.0;  focos[1].z1 = -90.0           # el rastreador del patio
	focos[2].z0 = -100.0; focos[2].z1 = -150.0          # la nave sobre los tejados
	_naves = [_nave(18.0), _nave(18.0), _nave(26.0), _nave(22.0)]
	_dron = Node3D.new()
	add_child(_dron)
	var k := DimObra.new(_dron)
	k.caja(Vector3.ZERO, Vector3(0.7, 0.3, 0.7), "hierro", false, Color(1.6, 1.4, 2.2))
	k.caja(Vector3(0, -0.2, 0), Vector3(0.3, 0.12, 0.3), "luz", false, DimObra.brillo(Color(1.0, 0.35, 0.5), 3.0))
	for a in 4:
		k.caja(Vector3(cos(a * PI * 0.5) * 0.5, 0.1, sin(a * PI * 0.5) * 0.5), Vector3(0.36, 0.04, 0.36), "hierro", false)
	k.acaba()

func _haz_bus() -> void:
	_bus = Node3D.new()
	add_child(_bus)
	var k := DimObra.new(_bus)
	k.caja(Vector3(0, 1.6, 0), Vector3(11.5, 2.9, 2.5), "hierro", false, Color(5.0, 0.6, 0.5))
	k.caja(Vector3(0, 2.1, -1.26), Vector3(10.6, 1.0, 0.04), "luz", false, DimObra.brillo(Color(1.0, 0.92, 0.75), 0.9))
	k.caja(Vector3(0, 0.45, 0), Vector3(11.6, 0.5, 2.54), "hierro", false, Color(0.5, 0.5, 0.5))
	for sz: float in [-0.8, 0.8]:
		k.caja(Vector3(5.78, 0.9, sz), Vector3(0.05, 0.25, 0.4), "luz", false, DimObra.brillo(Color(1.0, 0.95, 0.8), 3.5))
		k.caja(Vector3(-5.78, 0.9, sz), Vector3(0.05, 0.2, 0.3), "luz", false, DimObra.brillo(Color(1.0, 0.1, 0.1), 2.5))
	k.acaba()
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.9, 0.7)
	l.light_energy = 2.0
	l.omni_range = 16.0
	l.position = Vector3(7.5, 1.2, 0)
	_bus.add_child(l)

## ¿Suena ahora el autobús? (tapa los pasos en la cornisa)
func bus_suena() -> bool:
	return absf(bus_x) < 34.0

## Segundos de ruido que quedan
func bus_queda() -> float:
	return (34.0 - bus_x) / 11.0 if bus_suena() else 0.0

func en_refugio(p: Vector3) -> bool:
	for a in refugios:
		if a.has_point(p + Vector3(0, 0.4, 0)):
			return true
	return false

func rehace() -> void:
	_visto = 0.0
	_oido = 0.0
	if _duelo == null and not duelo_ganado and guardian != null and fase == 4:
		guardian.planta(position + REJA + Vector3(0, 0, 0.9), Vector3(0, 0, 1))

func marca() -> Variant:
	return position + REJA + Vector3(0, 1.0, 0)

func _mueve_focos() -> void:
	# la nave de la bajada: su rayo va y viene a lo largo de las terrazas, siguiendo la pendiente
	var z0 := -24.0 + 19.0 * sin(_t * 0.42)
	var y0 := 12.0
	for q: Array in BAJADA:
		if z0 <= float(q[0]) and z0 > float(q[1]):
			y0 = q[2]
	focos[0].suelo = Vector3(2.6 * sin(_t * 1.05), y0, z0)
	focos[0].de = Vector3(6.0 * sin(_t * 0.2), 30.0, z0 + 8.0)
	_naves[0].position = focos[0].de + Vector3(0, 0.9, 1.8)
	_naves[0].rotation.y = 0.3 * sin(_t * 0.2)
	# el rastreador: un aparato que flota a tres metros y pasea su círculo por el patio
	focos[1].suelo = Vector3(4.0 * sin(_t * 0.8), 0.0, -67.0 + 19.0 * sin(_t * 0.33))
	focos[1].de = focos[1].suelo + Vector3(0, 3.4, 0)
	_dron.position = focos[1].de + Vector3(0, 0.2, 0)
	_dron.rotation.y = _t * 1.5
	# la nave de los tejados
	var z2 := -125.0 + 21.0 * sin(_t * 0.36 + 1.0)
	focos[2].suelo = Vector3(3.0 * sin(_t * 0.9), 1.0 if z2 > -134.0 else -0.4, z2)
	focos[2].de = Vector3(-5.0 * sin(_t * 0.17), 26.0, z2 + 6.0)
	_naves[1].position = focos[2].de + Vector3(0, 0.9, 1.8)
	# otras dos, lejos, buscando en otras calles
	_naves[2].position = Vector3(-70.0 + 8.0 * sin(_t * 0.1), 44.0, -90.0)
	_naves[3].position = Vector3(64.0, 38.0 + 2.0 * sin(_t * 0.3), -160.0 + 12.0 * sin(_t * 0.08))
	_naves[3].rotation.y = 2.0
	for f: Dictionary in focos:
		var d: Vector3 = f.suelo - f.de
		var ey := -d.normalized()
		var ex := ey.cross(Vector3.FORWARD).normalized()
		(f.cono as MeshInstance3D).position = (f.de + f.suelo) * 0.5
		(f.cono as MeshInstance3D).basis = Basis(ex, ey * d.length(), ex.cross(ey))
		(f.charco as MeshInstance3D).position = f.suelo + Vector3(0, 0.03, 0)
		(f.luz as SpotLight3D).position = f.de
		(f.luz as SpotLight3D).look_at(position + f.suelo, Vector3.RIGHT)

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	_t += dt
	viva.vive(dt, p)
	_mueve_focos()
	# el autobús pasa cada once segundos por la calle de atrás
	var u := fposmod(_t, 11.0)
	bus_x = -60.0 + u * 11.0 if u < 10.9 else -999.0
	_bus.position = Vector3(clampf(bus_x, -90.0, 90.0), -4.5, -189.0)
	_bus.visible = bus_x > -90.0 and bus_x < 62.0
	var pe := run.pelicula
	if run.abriendo:                        # el cartel del capítulo va delante
		return
	if not _abierta:
		# apertura: el barrio desde arriba con los rayos buscando, lo que se dicen en la terraza, y la bajada que les espera
		_abierta = true
		var j := pe.j()
		pe.rueda("m4_apertura", [
			pe.general(j + Vector3(20, 22, 16), j + Vector3(9, 12, 9), j + Vector3(0, -4, -40), 5.5, 16.0).merged({"son": "cine_grave"}),
			{"cobertura": "k_19"},
			pe.espaldas(3.4, 24.0, 0.9, 3.0, 40.0, -4.0)],
			func() -> void:
				run.charla.dichas.erase("k_20")
				run.charla.di("k_20"))
	# en qué tramo va
	if fase == 0 and p.z < -44.0:
		fase = 1
		run.charla.di("k_21", true)
		run.hud.objective("EL RASTREADOR", "Busca calor. Pegado a los motores de los aires no os distingue")
		run.titulo.muestra("EL RASTREADOR")
	elif fase == 1 and p.z < -90.5:
		fase = 2
		run.hud.objective("LO QUE BUSCAN", "Escucha. Luego, sigue por el pasaje")
		# desde lo oscuro del pasaje, hacia los dos que hablan tras la reja: la cámara se acerca mientras dura lo que dicen
		var sq := position + Vector3(4.2, 1.3, -95.1)
		pe.rueda("m4_escucha", [
			{"dura": 7.0, "mm": [28.0, 36.0], "mano": 0.008, "charla": "k_22", "espera": true, "de": [position + Vector3(-1.6, 1.7, -90.6), sq], "a": [position + Vector3(-0.6, 1.55, -91.6), sq]},
			pe.dos(2.8, 50.0, -1.0, 2.6, 0.3)])
	elif fase == 2 and p.z < -100.5:
		fase = 3
		run.charla.di("k_23", true)
		run.hud.objective("AL OTRO LADO", "Por los tejados bajos, hasta la estación")
	elif fase == 3 and p.z < -146.0:
		fase = 4
		run.charla.di("k_24", true)
		run.hud.objective("LA CORNISA", "Tres vigilan la reja. Pasa por arriba solo cuando suene el autobús")
		run.titulo.muestra("LA CORNISA")
		if guardian == null:                              # se trae ahora, con tiempo, y espera de pie junto a la reja
			guardian = Luchador.crea(run.game, "saqueador")
		guardian.planta(position + REJA + Vector3(0, 0, 0.9), Vector3(0, 0, 1))
	elif fase == 4 and not duelo_ganado and _duelo == null and guardian != null and not pe.activa and not run.charla.hablando() and p.y < REJA.y + 0.6 and p.distance_to(REJA) < 3.6:
		# al pie de la reja, el cuarto: un duelo. Si se pierde, se vuelve a intentar desde donde se bajó
		run.charla.calla()
		run.player.global_position = position + PIE_DUELO + Vector3(0, 0.05, 0)        # (el corte de presentación tapa el cambio de sitio)
		run.player.velocity = Vector3.ZERO
		guardian.planta(position + PIE_DUELO + MIRA_DUELO * 1.6, -MIRA_DUELO)
		_duelo = CombateCine.empieza(run, guardian, {"vida": 110.0})
		if _duelo == null:
			return
		_duelo.fin.connect(func(gana: bool) -> void:
			_duelo = null
			duelo_ganado = gana
			if not gana:
				guardian.planta(position + REJA + Vector3(0, 0, 0.9), Vector3(0, 0, 1))
				run.caido())
	elif fase == 4 and duelo_ganado:
		fase = 5
		run.hud.objective("DENTRO", "La reja de las alcantarillas")
		run.son("a_salvo", ["chime", 0.9, 0.9])
		# el último plano: la cámara sube desde la reja y deja el barrio con los rayos todavía buscando
		var w := position + REJA
		pe.rueda("m4_final", [pe.general(w + Vector3(3, 2.2, 5), w + Vector3(8, 16, 18), position + Vector3(0, 2, -120), 6.0, 14.0).merged({"son": "completado"})], func() -> void: run.termina())
	if fase >= 5 or _duelo != null:
		return
	# ¿os ve algún rayo?
	var lit := false
	if not en_refugio(p):
		for f: Dictionary in focos:
			var s: Vector3 = f.suelo
			if p.z < float(f.z0) + 2.0 and p.z > float(f.z1) - 2.0 and Vector2(p.x - s.x, p.z - s.z).length() < float(f.r) and absf(p.y - s.y) < 2.6:
				lit = true
	_visto = _visto + dt if lit else maxf(_visto - dt * 0.8, 0.0)
	if lit:
		run.velo(clampf(_visto / 0.9, 0.0, 1.0) * 0.45, Color(0.8, 0.5, 1.0))
		run.hud.hint("¡Fuera del rayo!")
	if _visto > 0.9:
		_visto = 0.0
		run.hud.flash("OS HAN VISTO")
		run.caido()
		return
	# la cornisa: sin el autobús, cada paso se oye
	var en_cornisa := p.z < CORNISA[0] and p.z > CORNISA[1] and p.x > 4.0 and p.y > -1.2
	if en_cornisa:
		var anda: bool = Vector2(run.player.velocity.x, run.player.velocity.z).length() > 0.6
		if anda and not bus_suena():
			_oido += dt
			run.hud.hint("¡Quieto! Espera al autobús")
		else:
			_oido = maxf(_oido - dt * 0.5, 0.0)
			if bus_suena():
				run.hud.hint("¡Ahora! El autobús os tapa")
		if _oido > 0.7:
			_oido = 0.0
			run.hud.flash("OS HAN OÍDO")
			run.caido()
	elif fase == 4 and p.z > CORNISA[0] and not bus_suena():
		run.hud.hint("Espera al autobús")
