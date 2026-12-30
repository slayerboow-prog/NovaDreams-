class_name DimSoles
extends Dimension
## DOS SOLES. Una calzada de los Ancestrales sobre un mar de niebla, entre columnas tan altas que no se les ve el final. Aquí se
## aprende a correr y a saltar: la calzada se cae por detrás, faltan losas y al final solo quedan pilares.

const F := -2.4                         # altura de la calzada
const SOL_A := Vector3(-0.17, 0.27, -1.0)
const SOL_B := Vector3(0.40, 0.50, -1.0)
const ARENA := Color(1.0, 0.95, 0.88)
## Pilares del final: [x, z, altura de la cara de arriba, lado]
const PILARES := [[0.0, -84.4, 0.0, 2.6], [1.1, -89.6, 0.3, 2.4], [-0.6, -94.8, 0.6, 2.4], [0.8, -100.0, 0.6, 2.4], [-0.9, -105.2, 0.9, 2.4], [0.3, -110.4, 1.2, 2.4], [0.0, -116.0, 1.2, 3.4]]
var tramos: Array = []                  # la calzada del principio, por trozos que se caen: {n, z0, z1, t}
var _r := RandomNumberGenerator.new()
var vida: VidaMundo

func levanta() -> void:
	titulo = "DOS SOLES"
	meta = "Corre. Salta donde falte suelo"
	llegada = Vector3(0.0, F + 9.0, 6.0)               # se llega cayendo del cielo
	suelo = F
	llegada_pie = Vector3(0.0, F + 1.7, 9.0)             # …o corriendo, si el portal anterior estaba de pie
	salida = Vector3(0.0, 4.5, -120.6)
	portal_escala = 2.0
	caida = F - 9.0
	controles = [[Vector3(0, F + 0.05, -3.0), Vector3.FORWARD], [Vector3(0, F + 0.05, -52.0), Vector3.FORWARD], [Vector3(0, 0.05, -76.0), Vector3.FORWARD]]
	_r.seed = 20270101
	o = DimObra.new(self)
	vida = VidaMundo.new()
	add_child(vida)
	vida.monta(20270102)
	# plataforma tras los huecos: tambor caído y murete, y la escalinata
	_calzada(o, -48.6, -66.0, 4.0)
	o.cil(Vector3(0.2, F + 0.52, -56.0), 0.52, 7.2, "piedra", false, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.06), 16, 0.5, ARENA)
	o.forma(Vector3(0.2, F + 0.5, -56.0), CiudadObra._box(Vector3(7.2, 1.0, 0.84)), Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.2, F + 0.5, -56.0)))        # por arriba es plano: nadie se queda encajado en la curva
	o.b(-4.0, F, -62.2, 4.0, F + 0.85, -61.6, "sillar")
	o.b(-4.0, F + 0.85, -62.26, 4.0, F + 0.95, -61.54, "losa")
	o.escalera(Vector3(0, F, -66.0), Vector3.FORWARD, 6.0, -F, 6.0, "piedra")
	for x: float in [-3.6, 3.6]:
		o.b(x - 0.6, F, -72.0, x + 0.6, 1.0, -66.0, "sillar")
		o.b(x - 0.7, 1.0, -72.1, x + 0.7, 1.25, -65.9, "losa")
	# terraza y pilares
	o.b(-5.0, -1.4, -81.4, 5.0, 0.0, -72.0, "losa")
	o.b(-5.4, -40.0, -81.0, 5.4, -1.4, -72.4, "sillar", false)
	for k in 2:
		_signo(Vector3(-4.6 + k * 9.2, 0.012, -76.7), Vector3(0.18, 0.0, 8.6))
	for p: Array in PILARES:
		var l: float = p[3] * 0.5
		o.b(p[0] - l, p[2] - 0.5, p[1] - l, p[0] + l, p[2], p[1] + l, "losa")
		o.b(p[0] - l * 0.82, -40.0, p[1] - l * 0.82, p[0] + l * 0.82, p[2] - 0.5, p[1] + l * 0.82, "piedra", true, ARENA * _r.randf_range(0.85, 1.0))
		o.b(p[0] - l * 0.92, p[2] - 3.0, p[1] - l * 0.92, p[0] + l * 0.92, p[2] - 2.6, p[1] + l * 0.92, "sillar", false)
		_signo(Vector3(p[0], p[2] + 0.012, p[1] + l - 0.16), Vector3(p[3] - 0.5, 0.0, 0.12))
	# columnata: de dos en dos hasta perderse, unas enteras y otras partidas
	var z := 8.0
	var i := 0
	while z > -150.0:
		for s: float in [-1.0, 1.0]:
			# faltan columnas a los lados del principio: por esos huecos se ven los dos soles y el coloso
			if (s < 0.0 and z < 0.0 and z > -75.0) or (s > 0.0 and z < -10.0 and z > -45.0):
				_r.randf(); _r.randf()
				continue
			var rota := (i * 7 + int(s + 1.0) * 3) % 5 == 1
			var alto := _r.randf_range(15.0, 24.0) if rota else _r.randf_range(52.0, 70.0)
			o.columna(Vector3(s * 12.5, -40.0, z), 2.3, alto + 40.0, "piedra", i * 2 + int(s), not rota, ARENA * _r.randf_range(0.82, 1.0))
		z -= 15.0
		i += 1
	# dinteles que aún unen algunas columnas, altísimos
	for q in [[-82.0, 58.0], [-97.0, 62.0], [-127.0, 56.0]]:
		o.b(-14.8, q[1], q[0] - 2.4, 14.8, q[1] + 3.4, q[0] + 2.4, "piedra", false, ARENA * 0.9)
		_signo(Vector3(0, q[1] + 1.7, q[0] + 2.45), Vector3(22.0, 0.5, 0.0), 2.2)
	# lo que se ve al fondo: el arco roto y las mesetas
	_fondo()
	# la calzada, viva: braseros que aún arden, estandartes en los dinteles y en las columnas, polvo de oro en el aire y
	# bandadas alrededor de los colosos
	for k in 5:
		for sx: float in [-3.1, 3.1]:
			if (k + int(sx)) % 2 == 0:
				vida.brasero(o, Vector3(sx, F, 2.0 - k * 8.5))
	for sx: float in [-4.2, 4.2]:
		vida.brasero(o, Vector3(sx, 0.0, -73.5), Color(1.0, 0.6, 0.25), 1.3)
	for q in [[-82.0, 58.0], [-97.0, 62.0], [-127.0, 56.0]]:
		for sx: float in [-6.0, 0.0, 6.0]:
			vida.estandarte(Vector3(sx, float(q[1]) - 0.2, float(q[0]) + 2.6), 22.0, 3.4, Color(0.75, 0.22, 0.12) if sx != 0.0 else Color(0.85, 0.6, 0.2))
	for zc: float in [8.0, -82.0, -97.0, -112.0]:
		for sx: float in [-1.0, 1.0]:
			vida.estandarte(Vector3(sx * 10.1, 14.0, zc), 11.0, 1.8, Color(0.7, 0.2, 0.12), sx * PI * 0.5)
	vida.bandada(Vector3(-66.0, 100.0, -150.0), 34.0, 11, Color(0.08, 0.06, 0.06), 2.2)
	vida.bandada(Vector3(64.0, 112.0, -205.0), 40.0, 9, Color(0.08, 0.06, 0.06), 2.4)
	vida.bandada(Vector3(0.0, 26.0, -60.0), 22.0, 7, Color(0.1, 0.08, 0.08), 1.0)
	vida.motas(46, Color(1.0, 0.84, 0.5, 0.55), 0.06, Vector3(20, 10, 20), -0.25)
	tris = o.acaba()
	_tramos()
	plano(Vector2(1800, 1800), -34.0, "niebla", {"luz": Vector3(1.05, 0.74, 0.50), "sombra": Vector3(0.30, 0.24, 0.40), "sol": SOL_A, "radio": 780.0})
	ambiente({"alto": Vector3(0.050, 0.105, 0.300), "medio": Vector3(0.50, 0.36, 0.46), "bajo": Vector3(1.30, 0.74, 0.40), "suelo": Vector3(0.36, 0.26, 0.32),
		"sol_a": SOL_A, "sol_a_c": Vector3(1.0, 0.62, 0.30), "sol_a_t": 0.155, "sol_b": SOL_B, "sol_b_c": Vector3(0.72, 0.86, 1.0), "sol_b_t": 0.078,
		"astro": Vector3(-0.95, 0.70, -1.0), "astro_t": 0.40, "astro_c": Vector3(0.82, 0.70, 0.86), "estrellas": 0.5, "nubes": 0.40, "nube_c": Vector3(1.10, 0.72, 0.52)},
		Color(0.58, 0.52, 0.72), 0.62, Color(0.86, 0.60, 0.48), 0.0021)
	sol(SOL_A, Color(1.0, 0.72, 0.45), 1.75)
	sol(SOL_B, Color(0.62, 0.78, 1.0), 0.55)

## Tramo de calzada: tablero, pretiles rotos y la pila que baja hasta la niebla
func _calzada(k: DimObra, z0: float, z1: float, semi: float, pila := true) -> void:
	k.b(-semi, F - 0.9, z1, semi, F, z0, "losa")
	k.b(-semi - 0.25, F - 1.5, z1, semi + 0.25, F - 0.9, z0, "sillar", false)
	for s: float in [-1.0, 1.0]:
		var z := z0
		while z > z1 + 0.5:
			var l := minf(_r.randf_range(1.2, 2.6), z - z1)
			if _r.randf() < 0.72:
				k.b(s * semi - 0.28 * (s + 1.0) * 0.5 + 0.0 * s, F, z - l, s * semi + 0.28 * (1.0 - s) * 0.5, F + _r.randf_range(0.35, 0.95), z, "sillar", true, ARENA * _r.randf_range(0.85, 1.0))
			z -= l + _r.randf_range(0.0, 0.5)
	if pila:
		var c := (z0 + z1) * 0.5
		k.b(-semi * 0.7, -40.0, c - 1.6, semi * 0.7, F - 1.5, c + 1.6, "piedra", false, ARENA * 0.9)

## Signo de los Ancestrales: una línea de luz hecha de trazos
func _signo(c: Vector3, t: Vector3, f := 1.0, k: DimObra = null) -> void:
	if k == null: k = o
	var largo := maxf(t.x, t.z)
	var n := maxi(int(largo / 2.6), 1)
	for i in n:
		if (i * 7) % 9 == 3: continue
		var u := (i + 0.5) / n - 0.5
		var p := c + (Vector3(u * t.x, 0, 0) if t.x > t.z else Vector3(0, 0, u * t.z))
		var s := Vector3(t.x / n * 0.93, maxf(t.y, 0.004), t.z) if t.x > t.z else Vector3(t.x, maxf(t.y, 0.004), t.z / n * 0.93)
		if t.z == 0.0: s.z = 0.02
		k.caja(p, s, "signo", false, DimObra.brillo(Color(1.0, 0.80, 0.45), f))

## El principio de la calzada va por trozos sueltos, para que puedan caerse, y las tres losas de los huecos
func _tramos() -> void:
	var z := 12.0
	while z > -33.0:
		_tramo(z, z - 6.0, 3.5, true)
		z -= 6.0
	_tramo(-36.6, -40.2, 2.6, false)            # hueco de 2,6 m antes y después
	_tramo(-42.8, -46.2, 2.6, false)

func _tramo(z0: float, z1: float, semi: float, pila: bool) -> void:
	var n := Node3D.new()
	add_child(n)
	var k := DimObra.new(n)
	_calzada(k, z0, z1, semi, pila)
	k.acaba()
	tramos.append({"n": n, "z0": z0, "z1": z1, "t": -1.0, "v": 0.0, "g": Vector3(_r.randf_range(-0.3, 0.3), 0, _r.randf_range(-0.2, 0.2))})

func _fondo() -> void:
	# el arco: dos torres de 200 m y un anillo partido, justo donde se ponen los soles
	for s: float in [-1.0, 1.0]:
		o.b(s * 150.0 - 22.0, -40.0, -520.0, s * 150.0 + 22.0, 190.0, -480.0, "basalto", false, Color(1.0, 0.72, 0.60))
		o.b(s * 150.0 - 30.0, 150.0, -528.0, s * 150.0 + 30.0, 166.0, -472.0, "basalto", false, Color(1.0, 0.72, 0.60))
	for k in 15:
		if k in [5, 6, 9]: continue
		var a := PI * (k + 0.5) / 15.0
		o.caja(Vector3(cos(a) * 150.0, 190.0 + sin(a) * 120.0, -500.0), Vector3(38.0, 22.0, 34.0), "basalto", false, Color(1.0, 0.72, 0.60), Basis(Vector3.BACK, a + PI * 0.5))
	# mesetas y agujas que salen de la niebla
	for q in [[-240.0, -260.0, 90.0, 60.0], [300.0, -340.0, 130.0, 44.0], [-380.0, -520.0, 150.0, 90.0], [210.0, -130.0, 60.0, 30.0], [-170.0, -60.0, 50.0, 22.0], [420.0, -620.0, 170.0, 110.0], [-90.0, -330.0, 40.0, 16.0]]:
		o.roca(Vector3(q[0], -40.0 + q[3] * 0.5, q[1]), Vector3(q[2], q[3] + 40.0, q[2] * 0.8), "roca", q[0], false, Color(1.0, 0.86, 0.80), 8)
	# una columnata lejana, a otra escala
	for k in 9:
		o.columna(Vector3(-200.0 + k * 21.0, -40.0, -210.0 - k * 9.0), 4.0, 120.0 + (k % 3) * 22.0, "piedra", 90 + k, k % 4 != 2, Color(1.0, 0.82, 0.72))

	# dos colosos de los Titanes guardan la calzada, y un tercero, mucho mayor, arrodillado al fondo
	# los tres miran hacia la calzada: se les ven los ojos y el signo del pecho encendidos
	_coloso(Vector3(-66.0, -40.0, -150.0), 150.0, PI + 0.41, 0)
	_coloso(Vector3(64.0, -40.0, -205.0), 165.0, PI - 0.30, 1)
	_coloso(Vector3(-20.0, -40.0, -760.0), 330.0, PI, 2)
	# islas que flotan, con ruinas encima y un hilo de luz que cae de ellas
	for q in [[150.0, 120.0, -330.0, 64.0], [-210.0, 150.0, -430.0, 90.0], [60.0, 170.0, -480.0, 52.0], [260.0, 70.0, -250.0, 40.0], [-40.0, 230.0, -620.0, 110.0]]:
		_isla(Vector3(q[0], q[1], q[2]), q[3])

## Coloso de piedra de los Titanes: piernas, torso, hombros y cabeza coronada, con los signos encendidos en el pecho y los ojos.
## Pose 0: en pie con la espada clavada. 1: un brazo en alto sosteniendo un trozo de anillo. 2: arrodillado, cabeza baja.
func _coloso(pie: Vector3, alto: float, giro: float, pose: int) -> void:
	var u := alto / 10.0                                   # el coloso mide 10 unidades
	var bs := Basis(Vector3.UP, giro)
	var tono := Color(1.0, 0.76, 0.64) * (0.78 if pose == 2 else 0.92)
	var pon := func(c: Vector3, t: Vector3, m: String, extra := Basis(), col := tono) -> void:
		o.caja(pie + bs * (c * u), t * u, m, false, col, bs * extra)
	var luz := DimObra.brillo(Color(1.0, 0.78, 0.40), 2.6)
	var y0 := 0.0
	if pose == 2:
		# arrodillado: muslos hacia delante, el torso se inclina
		pon.call(Vector3(-0.75, 1.2, 0.6), Vector3(1.0, 2.4, 1.1), "basalto")
		pon.call(Vector3(0.75, 0.55, -0.2), Vector3(1.0, 1.1, 2.6), "basalto")
		pon.call(Vector3(-0.75, 2.5, -0.5), Vector3(1.05, 1.0, 2.6), "basalto")
		y0 = -2.2
	else:
		for sx: float in [-0.72, 0.72]:
			pon.call(Vector3(sx, 1.25, 0.0), Vector3(0.95, 2.5, 1.05), "basalto")          # espinillas
			pon.call(Vector3(sx, 3.45, 0.0), Vector3(1.10, 1.9, 1.20), "basalto")          # muslos
			pon.call(Vector3(sx, 2.45, -0.10), Vector3(1.22, 0.34, 1.32), "sillar")        # rodilleras
	pon.call(Vector3(0, 4.75 + y0, 0), Vector3(2.5, 0.9, 1.5), "sillar")                 # cintura
	var inc := Basis(Vector3.RIGHT, -0.32) if pose == 2 else Basis()
	pon.call(Vector3(0, 6.2 + y0, -0.1 if pose != 2 else -0.55), Vector3(2.7, 2.2, 1.55), "basalto", inc)   # torso
	pon.call(Vector3(0, 7.55 + y0, -0.1 if pose != 2 else -1.0), Vector3(4.3, 0.85, 1.8), "sillar", inc)    # hombros
	# el signo del pecho: el rombo de los Ancestrales, con su centro
	var zs := -0.92 if pose != 2 else -1.46
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		pon.call(Vector3(cos(a) * 0.42, 6.45 + y0 + sin(a) * 0.42, zs), Vector3(0.86, 0.12, 0.06), "signo", inc * Basis(Vector3.BACK, a + PI * 0.5), luz)
	pon.call(Vector3(0, 6.45 + y0, zs), Vector3(0.22, 0.22, 0.06), "signo", inc * Basis(Vector3.BACK, PI * 0.25), luz)
	var cy := 8.75 + y0 - (0.35 if pose == 2 else 0.0)
	var cz := -0.15 if pose != 2 else -1.55
	pon.call(Vector3(0, cy, cz), Vector3(1.15, 1.35, 1.25), "basalto", inc)               # cabeza
	pon.call(Vector3(0, cy + 0.85, cz), Vector3(1.6, 0.34, 1.6), "sillar", inc)           # corona
	for sx: float in [-0.55, 0.0, 0.55]:
		pon.call(Vector3(sx, cy + 1.3, cz), Vector3(0.24, 0.7, 0.24), "sillar", inc)
	for sx: float in [-0.27, 0.27]:
		pon.call(Vector3(sx, cy + 0.12, cz - 0.64), Vector3(0.24, 0.10, 0.05), "signo", inc, luz)     # los ojos
	match pose:
		0:      # los dos brazos bajan a la empuñadura de una espada clavada delante
			for sx: float in [-1.0, 1.0]:
				pon.call(Vector3(sx * 1.75, 6.2, -0.55), Vector3(0.8, 2.6, 0.85), "basalto", Basis(Vector3.RIGHT, -0.38))
				pon.call(Vector3(sx * 0.95, 4.6, -1.35), Vector3(0.75, 0.8, 1.9), "basalto", Basis(Vector3.UP, sx * 0.5))
			pon.call(Vector3(0, 2.6, -1.9), Vector3(0.55, 5.6, 0.22), "sillar")           # la hoja
			pon.call(Vector3(0, 5.15, -1.9), Vector3(2.0, 0.3, 0.42), "sillar")           # la guarda
			pon.call(Vector3(0, 2.6, -2.03), Vector3(0.10, 4.6, 0.04), "signo", Basis(), luz)
		1:      # un brazo caído y el otro en alto, con un trozo del anillo
			pon.call(Vector3(-1.85, 5.9, 0.0), Vector3(0.8, 3.0, 0.9), "basalto")
			pon.call(Vector3(1.95, 8.9, -0.1), Vector3(0.8, 3.0, 0.9), "basalto", Basis(Vector3.BACK, -0.22))
			for k in 4:
				var a := 0.5 + k * 0.42
				pon.call(Vector3(2.3 + cos(a) * 2.6 - 2.2, 10.6 + sin(a) * 2.6 - 1.2, -0.1), Vector3(1.5, 0.7, 0.8), "sillar", Basis(Vector3.BACK, a + PI * 0.5))
				pon.call(Vector3(2.3 + cos(a) * 2.6 - 2.2, 10.6 + sin(a) * 2.6 - 1.2, -0.52), Vector3(1.1, 0.10, 0.05), "signo", Basis(Vector3.BACK, a + PI * 0.5), luz)
		2:      # las manos apoyadas en el suelo, delante
			for sx: float in [-1.0, 1.0]:
				pon.call(Vector3(sx * 2.0, 3.2, -1.7), Vector3(0.8, 4.6, 0.9), "basalto", Basis(Vector3.RIGHT, -0.30))

## Isla que flota: roca que se afila hacia abajo, unas columnas encima y un hilo de luz que cae
func _isla(c: Vector3, ancho: float) -> void:
	var tono := Color(1.0, 0.82, 0.72)
	o.roca(c, Vector3(ancho, ancho * 0.36, ancho * 0.8), "roca", c.x, false, tono, 9)
	o.roca(c + Vector3(ancho * 0.08, -ancho * 0.34, 0), Vector3(ancho * 0.55, ancho * 0.5, ancho * 0.45), "roca", c.z, false, tono * 0.9, 8)
	o.roca(c + Vector3(-ancho * 0.05, -ancho * 0.66, ancho * 0.04), Vector3(ancho * 0.26, ancho * 0.44, ancho * 0.22), "roca", c.x + 3.0, false, tono * 0.82, 7)
	vida.chorro(c + Vector3(ancho * 0.2, -ancho * 0.3, ancho * 0.1), ancho * 1.6, ancho * 0.06, Color(1.0, 0.82, 0.55, 0.42))                 # arena que se le escapa
	var n := 3 + int(absf(c.x)) % 3
	for i in n:
		var a := TAU * i / n + c.z * 0.1
		var entera := (i + int(absf(c.z))) % 3 != 0
		o.columna(c + Vector3(cos(a) * ancho * 0.26, ancho * 0.12, sin(a) * ancho * 0.2), ancho * 0.035, ancho * (0.5 if entera else 0.22), "piedra", int(c.x) + i, entera, ARENA * 0.9)
	o.caja(c + Vector3(0, ancho * 0.64, 0), Vector3(ancho * 0.62, ancho * 0.05, ancho * 0.5), "piedra", false, ARENA * 0.85)
	o.caja(c + Vector3(0, -ancho * 2.2, 0), Vector3(ancho * 0.012, ancho * 3.2, ancho * 0.012), "signo", false, DimObra.brillo(Color(1.0, 0.80, 0.45), 1.6))

func rehace() -> void:
	for q: Dictionary in tramos:
		q.t = -1.0
		q.v = 0.0
		(q.n as Node3D).transform = Transform3D()
		(q.n as Node3D).visible = true
		(q.n as Node3D).process_mode = Node.PROCESS_MODE_INHERIT

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	vida.vive(dt, p)
	if p.z < -73.0 and p.y > -0.5:
		run.charla.di("s_pilares")
	for q: Dictionary in tramos:
		var n: Node3D = q.n
		if q.t < 0.0:
			if p.z < float(q.z1) - 3.2 and float(q.z0) > -34.0 or p.z < float(q.z1) - 1.0 and float(q.z0) <= -34.0 and p.y > F - 0.5:
				q.t = 0.0
				run.tiembla(0.35, 1.0 + float(q.z0) * 0.004)
			continue
		q.t += dt
		if q.t < 0.45:                                   # avisa: tiembla y suelta polvo
			n.position = Vector3(sin(q.t * 90.0), sin(q.t * 70.0) * 0.6, 0) * 0.03
		elif n.visible:
			q.v += 16.0 * dt
			n.position.y -= q.v * dt
			n.rotation += (q.g as Vector3) * dt
			if n.position.y < -45.0:
				n.visible = false
				n.process_mode = Node.PROCESS_MODE_DISABLED
