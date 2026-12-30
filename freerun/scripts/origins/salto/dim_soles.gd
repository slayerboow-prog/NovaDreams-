class_name DimSoles
extends Dimension
## DOS SOLES. Una calzada de los Ancestrales sobre un mar de niebla, entre columnas tan altas que no se les ve el final. Aquí se
## aprende a correr y a saltar: la calzada se cae por detrás, faltan losas y al final solo quedan pilares.

const F := -2.4                         # altura de la calzada
const SOL_A := Vector3(-0.30, 0.16, -1.0)
const SOL_B := Vector3(0.42, 0.46, -1.0)
const ARENA := Color(1.0, 0.95, 0.88)
## Pilares del final: [x, z, altura de la cara de arriba, lado]
const PILARES := [[0.0, -84.4, 0.0, 2.6], [1.1, -89.6, 0.3, 2.4], [-0.6, -94.8, 0.6, 2.4], [0.8, -100.0, 0.6, 2.4], [-0.9, -105.2, 0.9, 2.4], [0.3, -110.4, 1.2, 2.4], [0.0, -116.0, 1.2, 3.4]]
var tramos: Array = []                  # la calzada del principio, por trozos que se caen: {n, z0, z1, t}
var _r := RandomNumberGenerator.new()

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
			var rota := (i * 7 + int(s + 1.0) * 3) % 5 == 1
			var alto := _r.randf_range(15.0, 24.0) if rota else _r.randf_range(52.0, 70.0)
			o.columna(Vector3(s * 12.5, -40.0, z), 2.3, alto + 40.0, "piedra", i * 2 + int(s), not rota, ARENA * _r.randf_range(0.82, 1.0))
		z -= 15.0
		i += 1
	# dinteles que aún unen algunas columnas, altísimos
	for q in [[-7.0, 60.0], [-52.0, 56.0], [-97.0, 62.0]]:
		o.b(-14.8, q[1], q[0] - 2.4, 14.8, q[1] + 3.4, q[0] + 2.4, "piedra", false, ARENA * 0.9)
		_signo(Vector3(0, q[1] + 1.7, q[0] + 2.45), Vector3(22.0, 0.5, 0.0), 2.2)
	# lo que se ve al fondo: el arco roto y las mesetas
	_fondo()
	tris = o.acaba()
	_tramos()
	plano(Vector2(1800, 1800), -34.0, "niebla", {"luz": Vector3(1.05, 0.74, 0.50), "sombra": Vector3(0.30, 0.24, 0.40), "sol": SOL_A, "radio": 780.0})
	ambiente({"alto": Vector3(0.050, 0.105, 0.300), "medio": Vector3(0.50, 0.36, 0.46), "bajo": Vector3(1.30, 0.74, 0.40), "suelo": Vector3(0.36, 0.26, 0.32),
		"sol_a": SOL_A, "sol_a_c": Vector3(1.0, 0.62, 0.30), "sol_a_t": 0.085, "sol_b": SOL_B, "sol_b_c": Vector3(0.72, 0.86, 1.0), "sol_b_t": 0.030,
		"astro": Vector3(-0.72, 0.52, -1.0), "astro_t": 0.30, "astro_c": Vector3(0.82, 0.70, 0.86), "estrellas": 0.35, "nubes": 0.75, "nube_c": Vector3(1.10, 0.72, 0.52)},
		Color(0.58, 0.52, 0.72), 0.62, Color(0.86, 0.60, 0.48), 0.0042)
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
		o.roca(Vector3(q[0], -40.0 + q[3] * 0.5, q[1]), Vector3(q[2], q[3] + 40.0, q[2] * 0.8), "roca", q[0], false, Color(1.0, 0.86, 0.80), 5)
	# una columnata lejana, a otra escala
	for k in 9:
		o.columna(Vector3(-200.0 + k * 21.0, -40.0, -210.0 - k * 9.0), 4.0, 120.0 + (k % 3) * 22.0, "piedra", 90 + k, k % 4 != 2, Color(1.0, 0.82, 0.72))

func rehace() -> void:
	for q: Dictionary in tramos:
		q.t = -1.0
		q.v = 0.0
		(q.n as Node3D).transform = Transform3D()
		(q.n as Node3D).visible = true
		(q.n as Node3D).process_mode = Node.PROCESS_MODE_INHERIT

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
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
