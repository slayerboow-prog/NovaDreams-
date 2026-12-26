class_name CiudadVieja
extends Node3D
## EL CASCO: ciudad amurallada, una sola pieza, pensada para no pisar el suelo.
##
## Cada calle tiene TRES alturas que se cruzan, y ninguna depende de los tejados:
##   bajo  (0,9–2,5 m)  cajas, carros, puestos con toldo, contraventanas, faroles con peana
##   medio (3,2 m)      la imposta corrida de todas las fachadas (manos y pies), balcones, vigas entre casas, pasajes que
##                      atraviesan los edificios por dentro y farolas con cabeza ancha
##   alto  (5,2–6,4 m)  barras de calle a calle, segunda imposta, andamios, rótulos y tablones
## Medidas del atleta: alcanza con las manos 2,6 m por encima de los pies, salto cómodo 3–4,5 m, barra a 1,8–2,5 m sobre los pies.
## `nodos` guarda cada apoyo (posición y clase) para comprobar que todas las calles se recorren de punta a punta por el aire.

const PLANTA := 3.2
const COLS := [[-52.0, -41.0], [-36.5, -25.5], [-21.5, -12.0], [12.0, 23.0], [27.0, 37.0], [41.5, 52.0]]
const FILAS := [[-52.0, -38.0], [-33.5, -20.5], [-16.5, -3.5], [1.0, 14.5], [19.0, 32.5], [37.0, 52.0]]
const MURO := 56.0
const TONOS := [Color(0.92, 0.72, 0.46), Color(0.84, 0.52, 0.38), Color(0.80, 0.76, 0.68), Color(0.46, 0.60, 0.62), Color(0.90, 0.82, 0.66),
	Color(0.62, 0.46, 0.42), Color(0.56, 0.62, 0.52)]
const PINTURAS := [Color(0.10, 0.27, 0.32), Color(0.34, 0.10, 0.08), Color(0.12, 0.22, 0.14), Color(0.42, 0.27, 0.10), Color(0.10, 0.14, 0.28)]
const TELAS := [Color(0.62, 0.12, 0.08), Color(0.10, 0.34, 0.42), Color(0.72, 0.42, 0.10), Color(0.62, 0.58, 0.50)]

var o: CiudadObra
var rng := RandomNumberGenerator.new()
var casas: Array = []          # {r: Rect2, h, plana, estilo, tono, pasaje: {eje, c}}
var nodos: Array = []          # [Vector3 apoyo de los pies (o manos en barra), clase]
var calles: Array = []         # [eje (0 = a lo largo de x, 1 = de z), centro, desde, hasta, ancho]
var rompibles: Array = []      # [posición, tamaño, clase, giro]
var luces: Array = []
var tris := 0

func levanta() -> void:
	rng.seed = 20260717
	o = CiudadObra.new(self)
	_reparte()
	_suelo()
	for c in casas:
		_casa(c)
	_calles()
	_plaza()
	_iglesia()
	_atalaya()
	_muralla()
	_lejos()
	tris = o.acaba()

func apoyo(p: Vector3, clase: String) -> void:
	nodos.append([p, clase])

# ------------------------------------------------------------------ trazado

func _reparte() -> void:
	for ci in COLS.size():
		for fi in FILAS.size():
			var x: Array = COLS[ci]
			var z: Array = FILAS[fi]
			# cada manzana son dos casas de distinta altura, pegadas o con un callejón de tic tac en medio
			var corte := lerpf(z[0], z[1], rng.randf_range(0.42, 0.58))
			var hueco := 1.1 if (ci + fi) % 3 == 0 else 0.0
			var a := {"r": Rect2(x[0], z[0], x[1] - x[0], corte - hueco - z[0])}
			var b := {"r": Rect2(x[0], corte + hueco, x[1] - x[0], z[1] - corte - hueco)}
			_viste(a, ci, fi, 0)
			_viste(b, ci, fi, 1)
			casas.append(a)
			casas.append(b)
	for f in [[19.0, 32.5], [37.0, 52.0]]:            # el eje de la plaza a la puerta: dos hileras con pasaje cubierto
		for x in [[-8.0, -2.2], [2.2, 8.0]]:
			var c := {"r": Rect2(x[0], f[0], x[1] - x[0], f[1] - f[0])}
			_viste(c, int(x[0]), int(f[0]), 0)
			c.pasaje = {}
			casas.append(c)
	for i in COLS.size() - 1:
		if i != 2:
			calles.append([1, (COLS[i][1] + COLS[i + 1][0]) * 0.5, -52.0, 52.0, COLS[i + 1][0] - COLS[i][1]])
	for i in FILAS.size() - 1:
		calles.append([0, (FILAS[i][1] + FILAS[i + 1][0]) * 0.5, -52.0, -12.0, FILAS[i + 1][0] - FILAS[i][1]])
		calles.append([0, (FILAS[i][1] + FILAS[i + 1][0]) * 0.5, 12.0, 52.0, FILAS[i + 1][0] - FILAS[i][1]])
	calles.append([1, 0.0, 19.0, 52.0, 4.4])
	calles.append([1, -10.0, 19.0, 52.0, 4.0])
	calles.append([1, 10.0, 19.0, 52.0, 4.0])

func _viste(c: Dictionary, i: int, j: int, k: int) -> void:
	c.pisos = [2, 3, 2, 3, 4, 3][absi(i * 5 + j * 3 + k * 4) % 6]
	c.h = float(c.pisos) * PLANTA + 0.4
	c.plana = absi(i + j * 2 + k) % 3 == 0
	c.estilo = absi(i * 7 + j * 5 + k * 3) % 4        # 0 revoco, 1 entramado de madera, 2 ladrillo, 3 mampostería y revoco
	c.tono = TONOS[absi(i * 3 + j * 5 + k * 2) % TONOS.size()]
	c.pintura = PINTURAS[absi(i + j * 3 + k) % PINTURAS.size()]
	c.pasaje = {}
	if absi(i * 2 + j + k * 3) % 4 == 1:
		c.pasaje = {"c": (c.r as Rect2).get_center().y}        # se cruza la casa por dentro, de calle a calle

func _suelo() -> void:
	o.b(-MURO, -0.5, -MURO, MURO, 0.0, MURO, "suelo")
	for c in calles:                                    # acera de losa y canalillo en medio
		if c[0] == 1:
			o.b(c[1] - 0.22, 0.0, c[2], c[1] + 0.22, 0.012, c[3], "losa", false, Color(0.55, 0.55, 0.58))
	o.b(-12, 0.0, -18, 12, 0.03, 17, "losa", false)

# ------------------------------------------------------------------ casas

func _casa(c: Dictionary) -> void:
	var r: Rect2 = c.r
	var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y
	var h: float = c.h
	var bajo: String = ["revoco", "mamposteria", "ladrillo", "mamposteria"][c.estilo]
	var alto: String = ["revoco", "revoco", "ladrillo", "revoco"][c.estilo]
	var t: Color = c.tono
	var tb := t if bajo == "revoco" else Color.WHITE
	var ta := t if alto == "revoco" else Color.WHITE
	o.b(x0, 0, z0, x1, PLANTA, z1, bajo, true, tb)
	if c.pasaje.is_empty():
		o.b(x0, PLANTA, z0, x1, h, z1, alto, true, ta)
	else:
		var pc: float = c.pasaje.c
		o.b(x0, PLANTA, z0, x1, h, pc - 1.3, alto, true, ta)
		o.b(x0, PLANTA, pc + 1.3, x1, h, z1, alto, true, ta)
		o.b(x0, PLANTA + 2.75, pc - 1.3, x1, h, pc + 1.3, alto, true, ta)
		_interior(x0, x1, pc)
	o.b(x0 - 0.12, 0, z0 - 0.12, x1 + 0.12, 0.55, z1 + 0.12, "piedra")
	# impostas: la mano (y el pie de lado) corre por toda la fachada; dos molduras, la de arriba vuela más
	for p in range(1, int(c.pisos)):
		var y := p * PLANTA
		o.b(x0 - 0.30, y - 0.13, z0 - 0.30, x1 + 0.30, y, z1 + 0.30, "piedra") if c.pasaje.is_empty() or p > 1 else _imposta_partida(c, y)
		o.b(x0 - 0.17, y - 0.30, z0 - 0.17, x1 + 0.17, y - 0.13, z1 + 0.17, "piedra", false, Color(0.8, 0.8, 0.8))
	for e in [[x0, z0], [x1, z0], [x0, z1], [x1, z1]]:          # cadenas de sillares en las esquinas
		var y := 0.55
		var k := 0
		while y < h - 0.6:
			var a := 0.52 if k % 2 == 0 else 0.34
			var d := 0.86 - a
			var sx := signf(e[0] - r.get_center().x)
			var sz := signf(e[1] - r.get_center().y)
			o.b(e[0] - sx * a, y, e[1] - sz * d, e[0] + sx * 0.07, y + 0.37, e[1] + sz * 0.07, "piedra", false, Color(1, 1, 1) * (0.86 + 0.05 * (k % 4)))
			y += 0.40
			k += 1
	for l in 4:
		var n: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][l]
		_fachada(c, n)
	if c.plana:
		_azotea(c)
	else:
		_tejado(c)

func _imposta_partida(c: Dictionary, y: float) -> void:
	var r: Rect2 = c.r
	o.b(r.position.x - 0.30, y - 0.13, r.position.y - 0.30, r.end.x + 0.30, y, r.end.y + 0.30, "piedra")

## El pasaje por dentro: entablado, vigas, un neón y trastos; a cada lado, cristalera que se rompe al pasar
func _interior(x0: float, x1: float, zc: float) -> void:
	var y := PLANTA
	o.b(x0, y, zc - 1.3, x1, y + 0.03, zc + 1.3, "madera", false)
	var x := x0 + 1.2
	while x < x1 - 0.6:
		o.b(x - 0.09, y + 2.52, zc - 1.3, x + 0.09, y + 2.75, zc + 1.3, "madera", false)
		for s: float in [-1.0, 1.0]:
			o.b(x - 0.08, y, zc + s * 1.3, x + 0.08, y + 2.52, zc + s * 1.16, "madera_v", false)
		x += 2.1
	o.b(x0 + 1.0, y + 2.43, zc - 0.04, x1 - 1.0, y + 2.49, zc + 0.04, "tubo_c" if int(x0) % 2 == 0 else "tubo_a", false)
	luces.append([Vector3((x0 + x1) * 0.5, y + 2.1, zc), Color(0.35, 0.85, 1.0) if int(x0) % 2 == 0 else Color(1.0, 0.62, 0.3), 9.0])
	o.b(x0 + 3.0, y, zc - 1.3, x0 + 4.4, y + 0.85, zc - 0.75, "madera")
	for k in 4:
		rompibles.append([Vector3(x0 + 3.2 + k * 0.3, y + 0.85, zc - 1.0), Vector3(0.09, 0.3, 0.09), "botella", 0.0])
	for e in [[x0, -1.0], [x1, 1.0]]:
		rompibles.append([Vector3(e[0] - e[1] * 0.10, y + 0.02, zc), Vector3(0.05, 2.5, 2.44), "cristal", 0.0])
		_balcon(Vector3(e[0], y, zc), Vector3(e[1], 0, 0), 3.4, 1.15, false)
		for s: float in [-1.0, 1.0]:
			o.b(e[0] - e[1] * 0.1, y, zc + s * 1.3, e[0] + e[1] * 0.12, y + 2.75, zc + s * 1.5, "piedra", false)
		o.b(e[0] - e[1] * 0.1, y + 2.75, zc - 1.6, e[0] + e[1] * 0.22, y + 2.97, zc + 1.6, "piedra")
	apoyo(Vector3((x0 + x1) * 0.5, y, zc), "pasaje")
	x = x0
	while x <= x1:
		apoyo(Vector3(x, y, zc), "pasaje")
		x += 2.5

## Pieza sobre la fachada: punto de la pared (abajo), normal, ancho, alto, vuelo
func _p(q: Vector3, n: Vector3, an: float, al: float, vu: float, m: String, choca := false, t := Color.WHITE) -> void:
	var s := Vector3(absf(n.z), 0, absf(n.x)) * an + Vector3.UP * al + n.abs() * vu
	o.caja(q + Vector3.UP * al * 0.5 + n * vu * 0.5, s, m, choca, t, Basis(), -n)

func _fachada(c: Dictionary, n: Vector3) -> void:
	var r: Rect2 = c.r
	var l := Vector3(-n.z, 0, n.x)
	var ce := Vector3(r.get_center().x, 0, r.get_center().y)
	var med := (r.size.x if n.x != 0.0 else r.size.y) * 0.5
	var an := (r.size.y if n.x != 0.0 else r.size.x)
	var pared := ce + n * med
	# medianera con la casa de al lado: no se ve
	var fuera := pared + n * 0.8
	for q in casas:
		if q != c and (q.r as Rect2).grow(0.1).has_point(Vector2(fuera.x, fuera.z)):
			return
	var nv := maxi(int(an / 2.7), 1)
	var paso := an / nv
	for p in int(c.pisos):
		var y := p * PLANTA
		# la imposta es un camino: un apoyo cada 1,6 m
		if p > 0:
			var w := -an * 0.5
			while w <= an * 0.5:
				apoyo(pared + l * w + n * 0.15 + Vector3.UP * y, "imposta")
				w += 1.6
		for i in nv:
			var q := pared + l * (-an * 0.5 + paso * (i + 0.5))
			if p == 1 and not c.pasaje.is_empty() and n.x != 0.0 and absf(q.z - float(c.pasaje.c)) < 2.5:
				continue
			var s := rng.randf()
			if p == 0:
				if s < 0.34: _puerta(q, n, c)
				elif s < 0.60: _escaparate(q, n, c)
				else: _ventana(q + Vector3.UP * 1.05, n, 1.05, 1.35, c, s > 0.8)
			else:
				if s < 0.22 and paso > 2.4:
					_balcon(q + Vector3.UP * y, n, 2.2, 1.0, true)
					_ventana(q + Vector3.UP * (y + 0.03), n, 1.1, 2.15, c, false, false)
				else:
					_ventana(q + Vector3.UP * (y + 0.95), n, 1.0, 1.45, c, s < 0.62)
					if s > 0.86 and (c.pasaje.is_empty() or n.x == 0.0 or absf(q.z - float(c.pasaje.c)) > 5.0):
						_clima(q + Vector3.UP * (y + 0.12) + l * (paso * 0.5), n)
		if c.estilo == 1 and p > 0:                      # entramado: pies derechos, carreras y aspas
			for i in nv + 1:
				var q := pared + l * (-an * 0.5 + paso * i)
				_p(q + Vector3.UP * y, n, 0.18, PLANTA - 0.3, 0.07, "madera_v")
				if i < nv and rng.randf() < 0.45:
					var a := q + l * 0.1 + Vector3.UP * (y + 0.05)
					var b := q + l * (paso * 0.24) + Vector3.UP * (y + 0.95)
					o.caja((a + b) * 0.5 + n * 0.025, Vector3(0.05, (b - a).length(), 0.14) if n.x != 0.0 else Vector3(0.14, (b - a).length(), 0.05), "madera_v", false, Color.WHITE, Basis(n, -atan2(paso * 0.24 - 0.1, 0.9)))
			_p(pared + Vector3.UP * (y + 0.95), n, an, 0.13, 0.06, "madera")
	# bajante de cinc: se trepa
	if an > 5.0:
		var q := pared + l * (an * 0.5 - 0.75) + n * 0.10
		o.cil(q + Vector3.UP * (c.h * 0.5), 0.06, c.h, "hierro", false)
		for k in int(c.h / 1.6):
			_p(q - n * 0.10 + Vector3.UP * (0.8 + k * 1.6), n, 0.24, 0.06, 0.18, "hierro")
	# rótulo vertical
	if rng.randf() < 0.32 and c.h > 6.0 and (c.pasaje.is_empty() or n.x == 0.0 or absf(pared.z + l.z * (-an * 0.5 + 0.55) - float(c.pasaje.c)) > 2.2):
		var q := pared + l * (-an * 0.5 + 0.55) + Vector3.UP * 3.5
		var m: String = ["neon_c", "neon_r", "neon_n"][rng.randi() % 3]
		for k: float in [0.15, 2.2]:
			_p(q + Vector3.UP * k, n, 0.07, 0.07, 0.42, "hierro")
		_p(q + n * 0.40, n, 0.14, 2.5, 0.72, "hierro", true)
		for s: float in [-1.0, 1.0]:
			_p(q + n * 0.45 + l * s * 0.075 + Vector3.UP * 0.06, n, 0.02, 2.38, 0.62, m)
		apoyo(q + n * 0.75 + Vector3.UP * 2.5, "rotulo")
		luces.append([q + n * 1.1 + Vector3.UP * 1.2, CiudadObra.LUZ[m][1], 5.0])

func _ventana(q: Vector3, n: Vector3, an: float, al: float, c: Dictionary, postigos: bool, alfeizar := true) -> void:
	var l := Vector3(-n.z, 0, n.x)
	if alfeizar:
		_p(q - Vector3.UP * 0.14, n, an + 0.42, 0.14, 0.26, "piedra", true)
		for s: float in [-1.0, 1.0]:
			_p(q - Vector3.UP * 0.30 + l * s * (an * 0.5), n, 0.13, 0.16, 0.16, "piedra")
	_p(q, n, an, al, 0.015, "cristal", false, Color(rng.randf(), rng.randf(), 0.0))
	for s: float in [-1.0, 1.0]:
		_p(q + l * s * (an * 0.5 + 0.07), n, 0.15, al, 0.10, "piedra")
	_p(q, n, 0.05, al, 0.05, "pintada", false, c.pintura)
	for k: float in [0.0, 0.36, 0.68, 0.97]:
		_p(q + Vector3.UP * al * k, n, an, 0.045, 0.05, "pintada", false, c.pintura)
	_p(q + Vector3.UP * al, n, an + 0.30, 0.20, 0.13, "piedra")
	_p(q + Vector3.UP * (al + 0.20), n, an + 0.44, 0.08, 0.22, "piedra", true)
	if postigos:
		for s: float in [-1.0, 1.0]:
			var w := q + l * s * (an * 0.5 + 0.42)
			_p(w, n, 0.50, al, 0.045, "pintada", false, c.pintura)
			for k in 9:
				_p(w + Vector3.UP * (0.10 + k * (al - 0.18) / 9.0), n, 0.38, 0.055, 0.075, "pintada", false, (c.pintura as Color) * 1.35)

func _puerta(q: Vector3, n: Vector3, c: Dictionary) -> void:
	var l := Vector3(-n.z, 0, n.x)
	_p(q, n, 1.15, 2.2, 0.04, "pintada", false, c.pintura)
	for k in 3:
		_p(q + Vector3.UP * (0.2 + k * 0.66), n, 0.85, 0.5, 0.07, "pintada", false, (c.pintura as Color) * 0.75)
	for s: float in [-1.0, 1.0]:
		_p(q + l * s * 0.71, n, 0.26, 2.2, 0.18, "piedra")
	_p(q + Vector3.UP * 2.2, n, 1.75, 0.26, 0.20, "piedra")
	_p(q + Vector3.UP * 2.46, n, 1.95, 0.10, 0.42, "piedra", true)          # guardapolvo: primer escalón a la imposta
	_p(q, n, 1.5, 0.16, 0.45, "piedra", true)
	apoyo(q + n * 0.25 + Vector3.UP * 2.56, "guardapolvo")
	_farol(q + l * 1.05 + Vector3.UP * 2.1, n)

func _farol(q: Vector3, n: Vector3) -> void:
	_p(q, n, 0.05, 0.05, 0.42, "hierro")
	_linterna(q + n * 0.40 - Vector3.UP * 0.20)

## Tienda: cristalera, rótulo de neón y toldo tenso por el que se corre
## Farol de hierro: cristal con la llama dentro, cuatro montantes, aro y tejadillo
func _linterna(q: Vector3) -> void:
	o.caja(q, Vector3(0.09, 0.17, 0.09), "tubo_a", false)
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			o.caja(q + Vector3(a * 0.095, 0, b * 0.095), Vector3(0.02, 0.32, 0.02), "hierro", false)
	o.caja(q - Vector3.UP * 0.17, Vector3(0.23, 0.03, 0.23), "hierro", false)
	o.caja(q + Vector3.UP * 0.02, Vector3(0.205, 0.015, 0.205), "hierro", false)
	o.cil(q + Vector3.UP * 0.22, 0.20, 0.13, "hierro", false, Basis(Vector3.UP, PI / 4), 4, 0.03)
	o.cil(q + Vector3.UP * 0.31, 0.03, 0.08, "hierro", false, Basis(), 6)

func _escaparate(q: Vector3, n: Vector3, c: Dictionary) -> void:
	var l := Vector3(-n.z, 0, n.x)
	_p(q, n, 2.1, 0.6, 0.12, "pintada", false, c.pintura)
	_p(q + Vector3.UP * 0.6, n, 2.0, 1.45, 0.02, "cristal", false, Color(rng.randf_range(0.7, 1.0), 1.0, 0.0))
	for s: float in [-1.0, 0.0, 1.0]:
		_p(q + l * s * 1.02 + Vector3.UP * 0.6, n, 0.09, 1.45, 0.10, "pintada", false, c.pintura)
	_p(q + Vector3.UP * 2.05, n, 2.2, 0.42, 0.10, ["neon_c", "neon_n", "neon_r"][rng.randi() % 3])
	var t: Color = TELAS[rng.randi() % TELAS.size()]
	var a := 0.34
	var b := Basis(l, a if n.dot(Vector3.UP.cross(l)) < 0.0 else -a)
	var m := q + n * 0.62 + Vector3.UP * 2.62
	var s := Vector3(absf(l.x) * 2.3, 0.07, absf(l.z) * 2.3) + n.abs() * 1.25
	o.caja(m, s, "tela", true, t, b)
	for k in 5:
		o.caja(m + l * (-0.92 + k * 0.46), Vector3(absf(l.x) * 0.22, 0.078, absf(l.z) * 0.22) + n.abs() * 1.252, "tela", false, Color(0.80, 0.76, 0.68), b)
	apoyo(m + Vector3.UP * 0.05, "toldo")

func _balcon(q: Vector3, n: Vector3, an: float, vu: float, baranda: bool) -> void:
	var l := Vector3(-n.z, 0, n.x)
	_p(q - Vector3.UP * 0.16, n, an, 0.16, vu, "piedra", true)
	_p(q - Vector3.UP * 0.26, n, an - 0.16, 0.10, vu - 0.1, "piedra")
	for s: float in [-1.0, 1.0]:
		_p(q - Vector3.UP * 0.72 + l * s * (an * 0.5 - 0.25), n, 0.16, 0.46, 0.34, "piedra")
		_p(q - Vector3.UP * 0.46 + l * s * (an * 0.5 - 0.25), n, 0.16, 0.20, vu - 0.3, "piedra")
	apoyo(q + n * vu * 0.6, "balcon")
	if not baranda:
		return
	var y := 0.88
	_p(q + n * (vu - 0.07) + Vector3.UP * y, n, an, 0.06, 0.06, "hierro", true)
	for s: float in [-1.0, 1.0]:
		_p(q + l * s * (an * 0.5 - 0.09), n, 0.18, 0.34, vu, "piedra", true)      # costado bajo: se pasa corriendo de balcón en balcón
	var k := int(an / 0.16)
	for i in k + 1:
		_p(q + n * (vu - 0.055) + l * (-an * 0.5 + an * i / k), n, 0.022, y, 0.022, "hierro")
	if rng.randf() < 0.6:
		_p(q + n * (vu - 0.05) + Vector3.UP * 0.55, n, an * 0.6, 0.22, 0.2, "madera")
		_hoja(q + n * (vu + 0.05) + Vector3.UP * 0.85, l, an * 0.6)

## Jardinera: matas de hojas cruzadas, unas caen por fuera
func _hoja(q: Vector3, l: Vector3, an: float) -> void:
	var k := int(an / 0.09)
	for i in k:
		var m := q + l * (-an * 0.5 + an * i / k) + Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.12, 0.08), rng.randf_range(-0.07, 0.07))
		var b := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.4), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.3, 1.2))
		for g in 2:
			o.caja(m, Vector3(0.13, 0.30, 0.012) if g == 0 else Vector3(0.012, 0.26, 0.13), "tela", false, Color(0.12, 0.26, 0.09) * rng.randf_range(0.7, 1.6), b)

func _clima(q: Vector3, n: Vector3) -> void:
	_p(q, n, 0.78, 0.56, 0.34, "pintada", true, Color(0.50, 0.53, 0.55))
	_p(q + Vector3.UP * 0.08, n, 0.42, 0.40, 0.36, "hierro")
	apoyo(q + n * 0.2 + Vector3.UP * 0.56, "clima")

func _azotea(c: Dictionary) -> void:
	var r: Rect2 = c.r
	var h: float = c.h
	var x0 := r.position.x; var x1 := r.end.x; var z0 := r.position.y; var z1 := r.end.y
	o.b(x0 - 0.34, h - 0.16, z0 - 0.34, x1 + 0.34, h, z1 + 0.34, "piedra")
	o.b(x0, h, z0, x1, h + 0.02, z1, "losa", false)
	for e in [[x0, z0, x1, z0 + 0.28], [x0, z1 - 0.28, x1, z1], [x0, z0 + 0.28, x0 + 0.28, z1 - 0.28], [x1 - 0.28, z0 + 0.28, x1, z1 - 0.28]]:
		o.b(e[0], h, e[1], e[2], h + 0.55, e[3], "revoco", true, c.tono)
		o.b(e[0] - 0.05, h + 0.55, e[1] - 0.05, e[2] + 0.05, h + 0.65, e[3] + 0.05, "piedra")
	apoyo(Vector3(r.get_center().x, h, r.get_center().y), "tejado")
	var ce := Vector3(r.get_center().x, h, r.get_center().y)
	match rng.randi() % 3:
		0:                                             # aljibe sobre patas
			for a: float in [-1.0, 1.0]:
				for b: float in [-1.0, 1.0]:
					o.b(ce.x + a * 0.8 - 0.07, h, ce.z + b * 0.8 - 0.07, ce.x + a * 0.8 + 0.07, h + 1.5, ce.z + b * 0.8 + 0.07, "madera_v")
			o.cil(ce + Vector3.UP * 2.4, 1.15, 1.8, "madera_v", true, Basis(), 16)
			for y: float in [1.7, 2.4, 3.1]:
				o.cil(ce + Vector3.UP * y, 1.17, 0.06, "hierro", false, Basis(), 16)
			o.cil(ce + Vector3.UP * 3.65, 1.3, 0.7, "teja", false, Basis(), 16, 0.12)
		1:                                             # lucernario y casetón
			o.b(ce.x - 1.6, h, ce.z - 1.1, ce.x + 0.4, h + 2.3, ce.z + 1.1, "revoco", true, c.tono)
			o.b(ce.x - 1.8, h + 2.3, ce.z - 1.3, ce.x + 0.6, h + 2.45, ce.z + 1.3, "piedra")
			o.b(ce.x + 1.2, h, ce.z - 1.0, ce.x + 2.6, h + 0.5, ce.z + 1.0, "hierro")
			o.b(ce.x + 1.3, h + 0.5, ce.z - 0.9, ce.x + 2.5, h + 0.52, ce.z + 0.9, "cristal", false, Color(0.9, 1, 0))
		_:                                             # antenas y climatizadores
			for k in 3:
				o.b(ce.x - 2.2 + k * 1.6, h, ce.z - 0.6, ce.x - 1.1 + k * 1.6, h + 0.95, ce.z + 0.5, "pintada", true, Color(0.45, 0.48, 0.5))
				o.cil(Vector3(ce.x - 1.65 + k * 1.6, h + 0.97, ce.z - 0.05), 0.38, 0.05, "hierro", false, Basis(), 14)
			o.barra(ce + Vector3(2.8, 0, 1.0), ce + Vector3(2.8, 4.5, 1.0), 0.04, "hierro", false)
			o.b(ce.x + 2.75, h + 4.4, ce.z + 0.95, ce.x + 2.85, h + 4.5, ce.z + 1.05, "tubo_r", false)

func _tejado(c: Dictionary) -> void:
	var r: Rect2 = c.r
	var h: float = c.h
	var ex := r.size.x > r.size.y                        # la cumbrera va por el lado largo
	var la := (r.size.x if ex else r.size.y)
	var se := (r.size.y if ex else r.size.x) * 0.5
	var ce := Vector3(r.get_center().x, h, r.get_center().y)
	var u := Vector3.RIGHT if ex else Vector3.BACK
	var w := Vector3.BACK if ex else Vector3.RIGHT
	var sub := se * 0.50
	var a := atan2(sub, se)
	var vuelo := 0.42
	for s: float in [-1.0, 1.0]:
		var d: Vector3 = (w * s * se - Vector3.UP * sub).normalized()          # hacia el alero
		var n := (Vector3.UP * se + w * s * sub).normalized()
		var lg := Vector2(se, sub).length() + vuelo
		var m := ce + Vector3.UP * sub + d * lg * 0.5 + n * 0.02
		var bs := Basis(u, n, u.cross(n))
		o.caja(m, Vector3(la + 0.6, 0.16, lg), "teja", true, Color.WHITE, bs)
		var i := 0.0
		while i < la + 0.5:                              # canecillos
			o.caja(ce + u * (i - la * 0.5) + w * s * (se + 0.16) - Vector3.UP * 0.13, (u.abs() * 0.12 + w.abs() * 0.5 + Vector3.UP * 0.14), "madera", false)
			i += 0.62
		var g := 0.35                                    # hiladas de teja
		while g < lg - 0.1:
			o.caja(ce + Vector3.UP * sub + d * g + n * 0.11, Vector3(la + 0.62, 0.05, 0.10), "teja", false, Color(0.72, 0.72, 0.72), bs)
			g += 0.42
	o.caja(ce + Vector3.UP * (sub + 0.12), u.abs() * (la + 0.66) + w.abs() * 0.34 + Vector3.UP * 0.20, "teja", true, Color(0.85, 0.85, 0.85))
	var al: String = ["revoco", "revoco", "ladrillo", "revoco"][c.estilo]
	for s: float in [-1.0, 1.0]:                                 # hastiales
		var q := ce + u * s * la * 0.5
		o.tri(q - w * se, q + w * se, q + Vector3.UP * sub, u * s, al, c.tono if al == "revoco" else Color.WHITE)
		o.cil(q + Vector3.UP * sub * 0.45 + u * s * 0.03, 0.34, 0.08, "piedra", false, Basis(Quaternion(Vector3.UP, u)), 14)
		o.cil(q + Vector3.UP * sub * 0.45 + u * s * 0.05, 0.25, 0.08, "cristal", false, Basis(Quaternion(Vector3.UP, u)), 14, -1.0, Color(rng.randf(), 1, 0))
	var pr := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		for q in [w * -se, w * se, Vector3.UP * sub]:
			pts.append(u * s * la * 0.5 + q)
	pr.points = pts
	o.forma(ce, pr, Transform3D(Basis(), ce))
	apoyo(ce + Vector3.UP * (sub + 0.2), "tejado")
	for k in 1 + rng.randi() % 2:                         # chimeneas
		var q := ce + u * rng.randf_range(-la * 0.35, la * 0.35) + w * (se * 0.5 * (1 if k == 0 else -1))
		o.b(q.x - 0.36, h, q.z - 0.36, q.x + 0.36, h + sub + 1.0, q.z + 0.36, "ladrillo")
		o.b(q.x - 0.45, h + sub + 1.0, q.z - 0.45, q.x + 0.45, h + sub + 1.14, q.z + 0.45, "piedra")
		for j: float in [-0.17, 0.17]:
			o.cil(Vector3(q.x + j, h + sub + 1.34, q.z), 0.10, 0.4, "teja", false, Basis(), 8, 0.08)

# ------------------------------------------------------------------ calles: lo que cruza por el aire

func casa_en(x: float, z: float) -> Dictionary:
	for c in casas:
		if (c.r as Rect2).has_point(Vector2(x, z)):
			return c
	return {}

func _calles() -> void:
	var turno := 0
	for c: Array in calles:
		var u := Vector3.RIGHT if c[0] == 0 else Vector3.BACK
		var w := Vector3.BACK if c[0] == 0 else Vector3.RIGHT
		var t: float = c[2] + 1.6
		while t < c[3] - 1.0:
			var p: Vector3 = u * t + w * float(c[1])
			var med: float = float(c[4]) * 0.5
			var a: Vector3 = p - w * (med + 0.4)
			var b: Vector3 = p + w * (med + 0.4)
			var ca := casa_en(a.x, a.z)
			var cb := casa_en(b.x, b.z)
			if ca.is_empty() or cb.is_empty():
				# cruce de calles: farola de cabeza ancha en medio, y de una a otra se salta
				_farola(p)
				t += 3.4
				continue
			match turno % 6:
				0: _viga(p, u, w, med)
				1: _tendido(p, u, w, med, minf(ca.h, cb.h))
				2: _puesto(p - w * (med - 1.0), u, w)
				3: _arco(p, u, w, med)
				4: _andamio(p + w * (med - 0.75), u, w)
				5: _barra_calle(p, w, med)
			turno += 1
			t += 3.3

## Viga entre dos casas a la altura de la imposta: por encima se corre
func _viga(p: Vector3, u: Vector3, w: Vector3, med: float) -> void:
	o.caja(p + Vector3.UP * 3.18, w.abs() * (med * 2.0) + u.abs() * 0.34 + Vector3.UP * 0.30, "madera", true)
	for s: float in [-1.0, 1.0]:
		o.caja(p + w * s * (med - 0.4) + Vector3.UP * 2.72, Vector3(0.18, 1.0, 0.18), "madera_v", false, Color.WHITE, Basis(u, s * (0.8 if c_signo(u, w) else -0.8)))
	apoyo(p + Vector3.UP * 3.33, "viga")
	if rng.randf() < 0.5:
		_colgante(p + Vector3.UP * 3.0)

func c_signo(u: Vector3, w: Vector3) -> bool:
	return u.cross(w).y > 0.0

func _colgante(q: Vector3) -> void:
	o.barra(q, q - Vector3.UP * 0.35, 0.012, "hierro", false)
	_linterna(q - Vector3.UP * 0.64)
	luces.append([q - Vector3.UP * 0.6, Color(1.0, 0.62, 0.3), 5.5])

## Barra para columpiarse: 2 m por encima de la imposta
func _barra_calle(p: Vector3, w: Vector3, med: float) -> void:
	o.barra(p - w * med + Vector3.UP * 5.25, p + w * med + Vector3.UP * 5.25, 0.035)
	for s: float in [-1.0, 1.0]:
		o.caja(p + w * s * (med - 0.03) + Vector3.UP * 5.25, Vector3(0.22, 0.22, 0.22) - w.abs() * 0.14, "hierro", false)
	apoyo(p + Vector3.UP * 5.25, "barra")

## Ropa tendida y cables; la barra de la ropa también aguanta al atleta
func _tendido(p: Vector3, u: Vector3, w: Vector3, med: float, h: float) -> void:
	_barra_calle(p, w, med)
	var x := -med + 0.45
	while x < med - 0.5:
		var an := rng.randf_range(0.45, 0.8)
		var al := rng.randf_range(0.6, 1.05)
		o.caja(p + w * (x + an * 0.5) + Vector3.UP * (5.2 - al * 0.5), w.abs() * an + u.abs() * 0.015 + Vector3.UP * al, "tela", false, TELAS[rng.randi() % TELAS.size()].lerp(Color(0.7, 0.68, 0.64), 0.35))
		x += an + 0.14
	for k in 2:
		var y := minf(h - 0.5, 6.0 + k * 0.7)
		var q := p + u * (0.4 + k * 0.5)
		var a := q - w * med + Vector3.UP * y
		for i in 6:
			var f0 := i / 6.0; var f1 := (i + 1) / 6.0
			o.barra(a + w * (med * 2.0 * f0) - Vector3.UP * sin(f0 * PI) * 0.45, a + w * (med * 2.0 * f1) - Vector3.UP * sin(f1 * PI) * 0.45, 0.014, "hierro", false)

## Puesto de mercado: mostrador, mercancía que se rompe y toldo plano de lona tensa
func _puesto(p: Vector3, u: Vector3, w: Vector3) -> void:
	var y := 2.35
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			o.cil(p + u * a * 1.05 + w * b * 0.75 + Vector3.UP * y * 0.5, 0.05, y, "madera_v", false, Basis(), 7)
	o.caja(p + Vector3.UP * 0.45, u.abs() * 2.0 + w.abs() * 0.75 + Vector3.UP * 0.9, "madera", true)
	o.caja(p + Vector3.UP * 0.93, u.abs() * 2.15 + w.abs() * 0.9 + Vector3.UP * 0.06, "madera", false)
	var t: Color = TELAS[rng.randi() % TELAS.size()]
	o.caja(p + Vector3.UP * y, u.abs() * 2.5 + w.abs() * 1.9 + Vector3.UP * 0.07, "tela", true, t)
	for k in 5:
		o.caja(p + u * (-1.0 + k * 0.5) + Vector3.UP * (y - 0.005), u.abs() * 0.24 + w.abs() * 1.92 + Vector3.UP * 0.075, "tela", false, Color(0.80, 0.76, 0.68))
		o.caja(p + u * (-1.0 + k * 0.5) + w * 0.95 + Vector3.UP * (y - 0.14), u.abs() * 0.24 + w.abs() * 0.02 + Vector3.UP * 0.24, "tela", false, Color(0.80, 0.76, 0.68))
	apoyo(p + Vector3.UP * (y + 0.04), "puesto")
	for k in 5:
		rompibles.append([p + u * (-0.8 + k * 0.38) + Vector3.UP * 0.96, Vector3(0.09, 0.30, 0.09), "botella", rng.randf() * TAU])
	rompibles.append([p + u * 1.55 + w * 0.2, Vector3(0.62, 0.5, 0.5), "carton", rng.randf_range(-0.4, 0.4)])
	rompibles.append([p + u * 1.6 + w * 0.15 + Vector3.UP * 0.5, Vector3(0.48, 0.4, 0.42), "carton", rng.randf_range(-0.8, 0.8)])

## Arco de contrarresto: dos casas que se sujetan; el lomo es un puente
func _arco(p: Vector3, u: Vector3, w: Vector3, med: float) -> void:
	var y := 3.0                      # el lomo queda casi a ras de los pasajes y las impostas: se entra corriendo
	o.caja(p + Vector3.UP * (y + 0.18), w.abs() * med * 2.0 + u.abs() * 0.9 + Vector3.UP * 0.36, "piedra", true)
	var n := 9
	for i in n:
		var a0 := PI * i / n; var a1 := PI * (i + 1) / n
		var m := (a0 + a1) * 0.5
		var q := p + w * cos(m) * (med - 0.12) + Vector3.UP * (y - 1.05 + sin(m) * 1.0)
		var lg := PI * med / n * 1.12
		var tg := (w * -sin(m) * med + Vector3.UP * cos(m) * 1.0).normalized()
		o.caja(q, Vector3(lg, 0.30, 0.8), "piedra", false, Color.WHITE * (0.82 + 0.06 * (i % 3)), Basis(tg, u.cross(tg) if u.cross(tg).y > 0 else -u.cross(tg), u))
	apoyo(p + Vector3.UP * (y + 0.36), "arco")

## Andamio de dos alturas con tablones
func _andamio(p: Vector3, u: Vector3, w: Vector3) -> void:
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			o.cil(p + u * a * 1.15 + w * b * 0.55 + Vector3.UP * 2.9, 0.04, 5.8, "hierro", false, Basis(), 7)
		for y: float in [1.7, 3.35, 5.7]:
			o.barra(p + u * a * 1.15 - w * 0.55 + Vector3.UP * (y - 0.08), p + u * a * 1.15 + w * 0.55 + Vector3.UP * (y - 0.08), 0.03, "hierro", false)
	for y: float in [1.7, 3.35]:
		for k in 4:
			o.caja(p + w * (-0.42 + k * 0.28) + Vector3.UP * y, u.abs() * 2.7 + w.abs() * 0.26 + Vector3.UP * 0.05, "madera", false, Color.WHITE * (0.85 + 0.08 * (k % 3)))
		o.forma(p, CiudadObra._box(u.abs() * 2.7 + w.abs() * 1.12 + Vector3.UP * 0.06), Transform3D(Basis(), p + Vector3.UP * y))
		apoyo(p + Vector3.UP * (y + 0.03), "andamio")
	for b: float in [-1.0, 1.0]:
		o.barra(p - u * 1.15 + w * b * 0.55 + Vector3.UP * 5.6, p + u * 1.15 + w * b * 0.55 + Vector3.UP * 5.6, 0.035)
		o.barra(p - u * 1.15 + w * b * 0.55 + Vector3.UP * 0.2, p + u * 1.15 + w * b * 0.55 + Vector3.UP * 1.6, 0.022, "hierro", false)
	rompibles.append([p + u * 0.7 + Vector3.UP * 1.73, Vector3(0.55, 0.42, 0.45), "carton", 0.3])

## Farola: fuste con anillos (se trepa), brazos para colgarse y remate de 0,6 m donde se posa el pie
func _farola(p: Vector3) -> void:
	o.cil(p + Vector3.UP * 0.3, 0.26, 0.6, "hierro", true, Basis(), 10, 0.18)
	o.cil(p + Vector3.UP * 1.7, 0.085, 3.0, "hierro", true, Basis(), 10, 0.07)
	for y: float in [0.65, 1.5, 2.35]:
		o.cil(p + Vector3.UP * y, 0.13, 0.08, "hierro", false, Basis(), 10)
	for a: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		o.barra(p - a * 0.95 + Vector3.UP * 2.72, p + a * 0.95 + Vector3.UP * 2.72, 0.035)
		for s: float in [-1.0, 1.0]:
			_linterna(p + a * s * 0.82 + Vector3.UP * 2.38)
	o.cil(p + Vector3.UP * 3.24, 0.14, 0.14, "hierro", false, Basis(), 12, 0.30)
	o.caja(p + Vector3.UP * 3.35, Vector3(0.62, 0.10, 0.62), "piedra", true)
	apoyo(p + Vector3.UP * 3.4, "farola")
	luces.append([p + Vector3.UP * 2.3, Color(1.0, 0.62, 0.3), 8.0])

# ------------------------------------------------------------------ hitos

func _plaza() -> void:
	# fuente de tres tazas con obelisco
	o.cil(Vector3(0, 0.3, -2), 3.4, 0.6, "piedra", true, Basis(), 24)
	o.cil(Vector3(0, 0.62, -2), 3.0, 0.02, "cristal", false, Basis(), 24, -1.0, Color(0, 0, 0))
	o.cil(Vector3(0, 1.1, -2), 0.8, 1.0, "piedra", true, Basis(), 12, 0.5)
	o.cil(Vector3(0, 1.75, -2), 0.6, 0.3, "piedra", true, Basis(), 16, 1.5)
	o.cil(Vector3(0, 2.7, -2), 0.45, 1.6, "piedra", true, Basis(), 10, 0.36)
	o.cil(Vector3(0, 3.6, -2), 0.36, 0.25, "piedra", true, Basis(), 14, 0.9)
	o.caja(Vector3(0, 6.2, -2), Vector3(0.55, 5.0, 0.55), "piedra", true)
	o.caja(Vector3(0, 8.8, -2), Vector3(0.7, 0.2, 0.7), "tubo_c", false)
	apoyo(Vector3(0, 3.75, -1.3), "fuente")
	# mercado: puestos en tres hileras escalonadas y farolas; se cruza la plaza por los toldos
	for z: float in [-14.0, -9.5, 4.5, 9.0, 13.5]:
		for x: float in [-9.0, -4.8, 4.8, 9.0]:
			_puesto(Vector3(x, 0, z), Vector3.RIGHT, Vector3.BACK)
	for z: float in [-11.8, 6.8, 11.3]:
		for x: float in [-6.9, 6.9, 0.0]:
			_farola(Vector3(x, 0, z))
	for x: float in [-7.0, 7.0]:
		for z: float in [-5.8, -2.0, 1.6]:
			_farola(Vector3(x, 0, z))
	for z: float in [-7.2, 3.2]:
		for x: float in [-3.6, 3.6]:
			_farola(Vector3(x, 0, z))
	_farola(Vector3(0, 0, 16.6))
	for x: float in [-10.0, -6.0, 6.0, 10.0]:
		_farola(Vector3(x, 0, 16.8))

func _iglesia() -> void:
	var z0 := -51.0; var z1 := -22.0
	var ta := Color(0.95, 0.93, 0.90)
	o.b(-5.0, 0, z0, 5.0, 13.0, z1, "piedra", true, ta)                 # nave
	o.b(-8.6, 0, z0 + 2, 8.6, 6.4, z1, "piedra", true, ta)            # naves laterales
	o.b(-9.0, 6.4, z0 + 1.6, 9.0, 6.7, z1, "piedra")
	for y: float in [3.2, 9.6]:
		var w := 8.6 if y < 6.0 else 5.0
		o.b(-w - 0.32, y - 0.18, z0 + 1.6, w + 0.32, y, z1 + 0.32, "piedra")
	_cubierta(Vector3(0, 13.0, (z0 + z1) * 0.5), 5.0, z1 - z0, 3.6)
	# contrafuertes con pináculo: se corre de cabeza en cabeza, bajando
	for s: float in [-1.0, 1.0]:
		var k := 0
		var z := z1 - 3.4
		while z > z0 + 3.0:
			var h := 9.6 - 0.35 * k
			o.b(s * 8.6, 0, z - 0.5, s * 10.3, h, z + 0.5, "piedra", true, ta)
			o.b(s * 8.5, h, z - 0.62, s * 10.42, h + 0.16, z + 0.62, "piedra")
			apoyo(Vector3(s * 9.5, h + 0.16, z), "contrafuerte")
			o.b(s * 9.9, h + 0.16, z - 0.24, s * 10.36, h + 1.4, z + 0.24, "piedra", false)
			o.cil(Vector3(s * 10.13, h + 1.9, z), 0.30, 1.0, "piedra", false, Basis(Vector3.UP, PI / 4), 4, 0.02)
			for i in 5:                                       # arbotante
				var f := i / 4.0
				o.caja(Vector3(s * lerpf(8.6, 5.1, f), h - 0.2 + sin(f * PI * 0.5) * 1.6, z), Vector3(1.05, 0.34, 0.45), "piedra", i > 0, Color.WHITE, Basis(Vector3.BACK, -s * (1.0 - f) * 0.7))
			for y: float in [2.2, 4.6, 6.9]:
				o.b(s * 8.6, y, z - 0.6, s * 10.5, y + 0.14, z + 0.6, "piedra")
			_ojival(Vector3(s * 8.6, 1.2, z - 2.0), Vector3(s, 0, 0), 1.3, 3.6)
			_ojival(Vector3(s * 5.0, 7.4, z - 2.0), Vector3(s, 0, 0), 1.4, 4.0)
			z -= 4.0
			k += 1
	# fachada: tres portadas, galería de estatuas, rosetón, balaustrada y dos torres
	var f := Vector3(0, 0, z1)
	for x: float in [-6.6, 0.0, 6.6]:
		for k in 4:
			var a := 1.9 - k * 0.26
			o.b(x - a, 0, z1, x - a + 0.26, 3.4, z1 + 0.95 - k * 0.22, "piedra", false, Color.WHITE * (0.95 - 0.06 * k))
			o.b(x + a - 0.26, 0, z1, x + a, 3.4, z1 + 0.95 - k * 0.22, "piedra", false, Color.WHITE * (0.95 - 0.06 * k))
		o.b(x - 0.95, 0, z1, x + 0.95, 3.3, z1 + 0.06, "madera_v", false, Color(0.8, 0.6, 0.5))
		o.b(x - 1.9, 3.35, z1, x + 1.9, 3.62, z1 + 0.95, "piedra")
		apoyo(Vector3(x, 3.62, z1 + 0.5), "portada")
	o.b(-9.2, 5.6, z1, 9.2, 5.8, z1 + 0.75, "piedra")
	o.b(-9.2, 7.75, z1, 9.2, 7.95, z1 + 0.75, "piedra")
	for i in 13:
		var x := -8.4 + i * 1.4
		o.b(x - 0.09, 5.8, z1 + 0.5, x + 0.09, 7.75, z1 + 0.68, "piedra")
		if i < 12:
			o.cil(Vector3(x + 0.7, 6.45, z1 + 0.3), 0.24, 1.3, "piedra", false, Basis(), 8, 0.17)
			o.cil(Vector3(x + 0.7, 7.25, z1 + 0.3), 0.13, 0.28, "piedra", false, Basis(), 8, 0.11)
	apoyo(Vector3(0, 7.95, z1 + 0.4), "galeria")
	var ro := Vector3(0, 10.2, z1)
	var bz := Basis(Quaternion(Vector3.UP, Vector3.BACK))
	o.cil(ro + Vector3.BACK * 0.05, 1.95, 0.16, "piedra", true, bz, 28)
	o.cil(ro + Vector3.BACK * 0.13, 1.6, 0.04, "cristal", false, bz, 28, -1.0, Color(1, 1, 0))
	for i in 12:
		var a := TAU * i / 12.0
		o.barra(ro + Vector3(cos(a), sin(a), 0) * 0.35 + Vector3.BACK * 0.17, ro + Vector3(cos(a), sin(a), 0) * 1.62 + Vector3.BACK * 0.17, 0.05, "piedra", false)
	o.cil(ro + Vector3.BACK * 0.16, 0.38, 0.08, "piedra", false, bz, 14)
	o.b(-9.2, 12.6, z1 - 0.3, 9.2, 12.8, z1 + 0.6, "piedra")
	for s: float in [-1.0, 1.0]:                                  # torres
		var x: float = s * 7.1
		o.b(x - 2.1, 0, z1 - 4.2, x + 2.1, 19.0, z1, "piedra", true, ta)
		for y: float in [3.2, 5.6, 7.9, 10.2, 12.6, 14.9, 17.0, 19.0]:
			o.b(x - 2.4, y, z1 - 4.5, x + 2.4, y + 0.18, z1 + 0.3, "piedra")
		for y: float in [10.7, 15.4]:
			for n: Vector3 in [Vector3.BACK, Vector3(s, 0, 0), Vector3(-s, 0, 0)]:
				var q := Vector3(x, y, z1 - 2.1) + n * 2.1
				_ojival(q, n, 1.3, 1.9 if y < 12 else 1.4)
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				o.cil(Vector3(x + a * 2.0, 20.2, z1 - 2.1 + b * 2.0), 0.34, 2.0, "piedra", false, Basis(Vector3.UP, PI / 4), 4, 0.02)
		o.cil(Vector3(x, 22.4, z1 - 2.1), 1.9, 6.4, "teja", true, Basis(Vector3.UP, PI / 4), 4, 0.05, Color(0.5, 0.75, 0.8))
		apoyo(Vector3(x, 19.2, z1 + 0.1), "torre")

func _ojival(q: Vector3, n: Vector3, an: float, al: float) -> void:
	var l := Vector3(-n.z, 0, n.x)
	_p(q, n, an, al, 0.04, "cristal", false, Color(rng.randf_range(0.5, 1.0), 1, 0))
	for s: float in [-1.0, 0.0, 1.0]:
		_p(q + l * s * an * 0.5, n, 0.12, al, 0.14, "piedra")
	for k in 3:
		_p(q + Vector3.UP * al * (0.25 + 0.25 * k), n, an, 0.05, 0.08, "piedra")
	for s: float in [-1.0, 1.0]:
		var c := q + l * s * an * 0.27 + Vector3.UP * (al + an * 0.20) + n * 0.08
		o.caja(c, Vector3(0.16, 0.14 + an * 0.72, 0.16), "piedra", false, Color.WHITE, Basis(n, s * 0.85))
	_p(q - Vector3.UP * 0.16, n, an + 0.4, 0.16, 0.30, "piedra", true)

func _cubierta(ce: Vector3, se: float, la: float, sub: float) -> void:
	for s: float in [-1.0, 1.0]:
		var d: Vector3 = Vector3(s * se, -sub, 0).normalized()
		var n := Vector3(s * sub, se, 0).normalized()
		var lg := Vector2(se, sub).length() + 0.4
		o.caja(ce + Vector3.UP * sub + d * lg * 0.5, Vector3(la + 0.5, 0.18, lg), "teja", true, Color(0.55, 0.70, 0.74), Basis(Vector3.BACK, n, Vector3.BACK.cross(n)))
		o.tri(ce + Vector3(-se, 0, s * la * 0.5), ce + Vector3(se, 0, s * la * 0.5), ce + Vector3(0, sub, s * la * 0.5), Vector3.BACK * s, "piedra")
	o.caja(ce + Vector3.UP * (sub + 0.1), Vector3(0.36, 0.24, la + 0.5), "piedra", true)

## Torre vigía al este de la plaza: saliente cada 2,2 m, arriba voladizo con vigas
func _atalaya() -> void:
	var c := Vector3(0, 0, -19.0)
	# va adosada al ábside de la calle norte de la plaza: arco de paso por debajo
	o.b(-12.0, 4.6, -20.4, 12.0, 5.2, -18.2, "piedra")
	for x: float in [-11.4, 11.4]:
		o.b(x - 0.6, 0, -20.4, x + 0.6, 4.6, -18.2, "mamposteria")
	for x in range(-10, 11, 2):
		o.b(x - 0.35, 5.2, -18.5, x + 0.35, 6.0, -18.2, "piedra")
		apoyo(c + Vector3(x, 5.2, 0), "paso")

func _muralla() -> void:
	var a := MURO
	for s: float in [-1.0, 1.0]:
		for eje in 2:
			var u := Vector3.RIGHT if eje == 0 else Vector3.BACK
			var w := Vector3.BACK if eje == 0 else Vector3.RIGHT
			var c: Vector3 = w * s * (a + 1.6)
			var puerta: bool = eje == 0 and s > 0.0
			for t: float in ([-1.0, 1.0] if puerta else [0.0]):
				var lg := (a * 2.0 + 6.4 - 6.0) * 0.5 if puerta else a * 2.0 + 6.4
				o.caja(c + u * t * (lg * 0.5 + 3.0) + Vector3.UP * 3.5, u.abs() * lg + w.abs() * 3.2 + Vector3.UP * 7.0, "mamposteria")
			o.caja(c + Vector3.UP * 7.1, u.abs() * (a * 2.0 + 7.0) + w.abs() * 3.8 + Vector3.UP * 0.24, "piedra")
			for y: float in [2.3, 4.7]:                          # verdugadas: dos agarres hasta el adarve
				if not puerta:
					o.caja(c - w * s * 1.72 + Vector3.UP * y, u.abs() * a * 2.0 + w.abs() * 0.34 + Vector3.UP * 0.18, "piedra")
				else:
					for t: float in [-1.0, 1.0]:
						o.caja(c - w * s * 1.72 + u * t * (a * 0.5 + 1.8) + Vector3.UP * y, u.abs() * (a - 4.0) + w.abs() * 0.34 + Vector3.UP * 0.18, "piedra")
			var x := -a - 2.0
			while x < a + 2.0:                             # almenas por fuera
				o.caja(c + w * s * 1.55 + u * x + Vector3.UP * 7.85, u.abs() * 1.1 + w.abs() * 0.5 + Vector3.UP * 1.3, "mamposteria")
				x += 2.1
			x = -a + 2.0
			while x < a:
				apoyo(c - w * s * 1.8 + u * x + Vector3.UP * 7.2, "adarve")
				if int(x) % 3 == 0:
					luces.append([c - w * s * 2.2 + u * x + Vector3.UP * 3.0, Color(0.3, 0.8, 1.0), 6.0])
					o.caja(c - w * s * 1.66 + u * x + Vector3.UP * 3.4, u.abs() * 0.10 + w.abs() * 0.10 + Vector3.UP * 1.0, "tubo_c", false)
				x += 3.0
	for x: float in [-1.0, 1.0]:                                  # torres de las esquinas y de la puerta
		for z: float in [-1.0, 1.0]:
			_torreon(Vector3(x * (a + 1.6), 0, z * (a + 1.6)), 3.6, 11.0)
		_torreon(Vector3(x * 4.6, 0, a + 1.6), 2.4, 10.0)
	o.b(-3.0, 4.4, a, 3.0, 7.0, a + 3.2, "mamposteria")
	o.b(-3.0, 0, a + 2.0, 3.0, 4.4, a + 2.4, "madera_v")
	o.b(-2.6, 4.9, a - 0.14, 2.6, 6.0, a - 0.02, "neon_r", false)
	luces.append([Vector3(0, 4.5, a - 1.5), Color(1.0, 0.2, 0.1), 9.0])

func _torreon(p: Vector3, r: float, h: float) -> void:
	o.cil(p + Vector3.UP * h * 0.5, r, h, "mamposteria", true, Basis(), 14, r * 0.94)
	for y: float in [2.4, 4.7, 7.1, 9.3]:
		if y < h - 0.5:
			o.cil(p + Vector3.UP * y, r + 0.22, 0.2, "piedra", true, Basis(), 14)
	o.cil(p + Vector3.UP * (h + 0.1), r + 0.4, 0.3, "piedra", true, Basis(), 14)
	o.cil(p + Vector3.UP * (h + 2.2), r + 0.1, 3.9, "teja", true, Basis(), 14, 0.05)

## Más allá de la muralla, la ciudad de ahora: torres con ventanas y anuncios (sin colisión)
func _lejos() -> void:
	o.b(-420, -1.2, -420, 420, -0.8, 420, "losa", false, Color(0.4, 0.42, 0.46))
	for i in 74:
		var a := TAU * i / 74.0 + rng.randf_range(-0.03, 0.03)
		var d := rng.randf_range(95.0, 250.0)
		var h := rng.randf_range(32.0, 70.0) + d * rng.randf_range(0.05, 0.45)
		var t := Vector3(rng.randf_range(14, 30), h, rng.randf_range(14, 30))
		var p := Vector3(cos(a) * d, h * 0.5 - 1.0, sin(a) * d)
		o.caja(p, t, "torre", false)
		if rng.randf() < 0.5:
			o.caja(p + Vector3.UP * (h * 0.5 + 4.0), Vector3(t.x * 0.55, 8.0, t.z * 0.55), "torre", false)
		var n := -Vector3(signf(p.x), 0, 0) if absf(p.x) > absf(p.z) else -Vector3(0, 0, signf(p.z))
		if i % 3 == 0:
			var m: String = ["valla_c", "valla_r", "valla_n"][i % 9 / 3]
			_p(Vector3(p.x, h * 0.45, p.z) + n * (absf(n.x) * t.x + absf(n.z) * t.z) * 0.5, n, 6.0, h * 0.35, 0.4, m)
