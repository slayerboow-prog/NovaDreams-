class_name DimAzoteas
extends Dimension
## LAS AZOTEAS DEL EIXAMPLE, de noche. Máximo y Sebas entrenan de terrado en terrado: muretes de medianera que se pasan con las
## manos, patios de luces que se saltan, un terrado más alto al que se sube y otro más bajo al que se cae. A media carrera el
## cielo se enciende: un meteorito cruza la ciudad y cae cuatro terrados más allá. Al fondo del cráter espera el cubo.
## Medidas de verdad: muretes de 0,9 m, patios de 2,4 a 2,6 m, escalones de 0,45 m, una subida de 1 m y una bajada de 1,4 m.

const SEMI := 6.0                       # media anchura de los terrados
## Terrados del camino: [z donde empieza, z donde acaba, altura del suelo]
const TERRADOS := [[8.0, -12.0, 0.0], [-12.3, -18.0, 0.0], [-20.6, -26.0, 0.0], [-26.0, -40.0, 1.0], [-40.0, -58.0, -0.4],
	[-60.6, -76.0, -0.8], [-76.0, -92.0, 0.1], [-94.4, -110.0, 0.1], [-110.0, -116.0, -0.5]]
const CRATER := Vector3(0.0, -4.0, -127.0)      # donde está el cubo
const DE := Vector3(-150.0, 250.0, -470.0)      # de dónde viene el meteorito: de frente, alto y un poco a la izquierda
const PUERTA := Vector3(0.0, -8.6, -193.0)     # la puerta de la escalera por la que se escapan
const ZONA := [-153.0, -175.0]                  # entre estas z barre el foco del helicóptero
const R_FOCO := 3.1
const VUELO := 3.4                              # lo que tarda en cruzar el cielo
var _abierta := false
var fase := 0                           # 0 entrenando · 1 el meteorito en el aire · 2 ha caído · 3 cubo encontrado · 4 la huida · 5 a salvo
var foco := Vector3.ZERO                # dónde da ahora el foco del helicóptero (en las medidas de este mundo)
var _visto := 0.0
var _antena := -1.0                      # s que llevan parados en la antena (negativo: aún no han llegado)
const LLEGA := 2.4                      # s que tarda el helicóptero en llegar (con su plano)
var _llega := 0.0
var _f3 := 0.0
var _heli: Node3D
var _heli_son: AudioStreamPlayer3D
var _rotor: Node3D
var _haz: MeshInstance3D
var _charco: MeshInstance3D
var _luz_foco: SpotLight3D
var _t := 0.0
var _mt := -1.0
var _bola: MeshInstance3D
var _espacio: EscenaEspacio              # las tomas del meteorito en el espacio, mientras se ruedan
var _viene := -1.0                       # desde que se ve la luz que no se va (-1: no)
var _estela: Array = []
var _fuego: Node3D
var _luz_fuego: OmniLight3D
var _brasas: Array = []
var _humos: Array = []
var _cubo: Node3D
var _r := RandomNumberGenerator.new()
var _mat_luz: StandardMaterial3D
var viva: CiudadViva
## Colores de las fachadas del Eixample: cremas, ocres, salmón, gris piedra
const PINTURAS := [Color(0.93, 0.86, 0.72), Color(0.90, 0.74, 0.58), Color(0.82, 0.80, 0.76), Color(0.94, 0.80, 0.66), Color(0.78, 0.74, 0.66), Color(0.92, 0.88, 0.80)]

func levanta() -> void:
	titulo = "BARCELONA · EL EIXAMPLE"
	meta = "El último que llegue a la antena paga la cena"
	suelo_de = "losa"
	caida = -15.0
	salida = Vector3(0.0, PUERTA.y, PUERTA.z + 1.5)
	controles = [[Vector3(0, 0.05, 3.0), Vector3.FORWARD], [Vector3(0, -0.35, -43.0), Vector3.FORWARD], [Vector3(0, 0.15, -79.0), Vector3.FORWARD], [Vector3(0, 0.15, -97.0), Vector3.FORWARD],
		[Vector3(0, -3.95, -132.0), Vector3.FORWARD], [Vector3(0, -8.15, -152.0), Vector3.FORWARD], [Vector3(0, -8.55, -181.0), Vector3.FORWARD]]
	ruta = [Vector2(0, -11), Vector2(0, -27), Vector2(0, -41), Vector2(0, -59), Vector2(0, -77), Vector2(0, -95), Vector2(0, -111), Vector2(0, -117), Vector2(0, -124), Vector2(0, -127.5),
		Vector2(0, -137), Vector2(0, -142), Vector2(0, -150), Vector2(0, -177), Vector2(0, -190)]
	_r.seed = 20261229
	o = DimObra.new(self)
	viva = CiudadViva.new()
	add_child(viva)
	viva.monta(o, 20261230)
	for i in TERRADOS.size():
		_terrado(TERRADOS[i], i)
	_pasos()
	_edificio_del_crater()
	_huida()
	_ciudad()
	# las dos calles, abajo, a los lados de la manzana: farolas, plátanos, coches aparcados y coches que pasan
	for s: float in [-1.0, 1.0]:
		viva.calle(s * 15.2, 18.4, 40.0, -240.0, -26.0)
	viva.palomas(Vector3(-3.4, 0.0, -22.6))
	viva.palomas(Vector3(3.6, -0.8, -68.0), 9)
	viva.palomas(Vector3(-3.0, 0.1, -101.0))
	viva.avion()
	tris = o.acaba()
	_haz_meteorito()
	_haz_fuego()
	_haz_cubo()
	_haz_helicoptero()
	_heli_son = SaltoSonido.en_sitio(_heli, "helicoptero_bucle", 1.4, 140.0)       # se le oye venir y pasar por encima
	if _heli_son != null:
		_heli_son.stream_paused = true                 # hasta que aparezca
	ambiente({"alto": Vector3(0.014, 0.020, 0.070), "medio": Vector3(0.14, 0.085, 0.16), "bajo": Vector3(1.05, 0.46, 0.20), "suelo": Vector3(0.04, 0.03, 0.04),
		"sol_a": Vector3(0.55, 0.62, -1.0), "sol_a_c": Vector3(0.80, 0.86, 1.0), "sol_a_t": 0.034, "estrellas": 0.85, "nubes": 0.34, "nube_c": Vector3(0.95, 0.46, 0.30)},
		Color(0.44, 0.48, 0.70), 0.86, Color(0.16, 0.12, 0.14), 0.0016)
	sol(Vector3(0.55, 0.62, -1.0), Color(0.62, 0.72, 1.0), 1.05)
	sol(Vector3(-0.25, 0.10, -1.0), Color(1.0, 0.52, 0.26), 1.15)          # el último sol, rasante, desde el horizonte: tiñe de naranja lo que mira hacia él

# ------------------------------------------------------------------ la obra

## Un terrado: el suelo de rasilla, los pretiles de los lados, el cuerpo del edificio hasta la calle y lo que hay encima
func _terrado(q: Array, i: int) -> void:
	var z0: float = q[0]
	var z1: float = q[1]
	var y: float = q[2]
	var teja := Color(1.0, 0.62, 0.48) * _r.randf_range(0.82, 1.0)
	o.b(-SEMI, y - 0.5, z1, SEMI, y, z0, "teja", true, Color(1.0, 0.95, 0.9) * _r.randf_range(0.85, 1.05))
	var cuerpo: Color = PINTURAS[i % PINTURAS.size()] * _r.randf_range(0.9, 1.0)
	o.b(-SEMI, -26.0, z1, SEMI, y - 0.5, z0, "fachada", false, cuerpo)
	for s: float in [-1.0, 1.0]:                           # pretiles laterales: nadie se cae a la calle por los lados
		o.b(s * SEMI - 0.15 * (s + 1.0), y, z1, s * SEMI + 0.15 * (1.0 - s), y + 1.15, z0, "fachada", true, cuerpo)
		o.b(s * SEMI - 0.2 * (s + 1.0), y + 1.15, z1, s * SEMI + 0.2 * (1.0 - s), y + 1.22, z0, "losa", false)
	# lo que hay en cualquier terrado, siempre a los lados: el centro es la línea
	var largo := z0 - z1
	if largo < 7.0:
		return
	var n := int(largo / 4.5)
	for k in n:
		var z := z0 - 2.0 - k * (largo - 3.5) / maxf(n, 1.0) - _r.randf_range(0.0, 1.2)
		var s := 1.0 if (k + i) % 2 == 0 else -1.0
		var x := s * _r.randf_range(3.2, 4.9)
		match (k * 3 + i * 5) % 6:
			0:      # máquina de aire: una caja a la altura de la cadera
				o.b(x - 0.5, y + 0.08, z - 0.4, x + 0.5, y + 0.88, z + 0.4, "chapa", true, Color(1.25, 1.28, 1.3))
				o.b(x - 0.42, y + 0.88, z - 0.32, x + 0.42, y + 0.92, z + 0.32, "metalp", false)
				o.cil(Vector3(x - signf(x) * 0.51, y + 0.48, z), 0.3, 0.03, "metalp", false, Basis(Vector3.BACK, PI * 0.5), 14)                      # la rejilla del ventilador
				for sz: float in [-0.3, 0.3]:
					o.b(x - 0.45, y, z + sz - 0.05, x + 0.45, y + 0.08, z + sz + 0.05, "metalp", false)
				o.barra(Vector3(x + signf(x) * 0.5, y + 0.6, z), Vector3(signf(x) * (SEMI - 0.2), y + 0.25, z), 0.02, "metalp", false)                 # el tubo al pretil
			1:      # chimenea de obra con su sombrerete
				o.b(x - 0.32, y, z - 0.32, x + 0.32, y + 1.7, z + 0.32, "ladrillo", true, teja * 0.85)
				o.b(x - 0.45, y + 1.7, z - 0.45, x + 0.45, y + 1.82, z + 0.45, "losa", false)
				o.cil(Vector3(x, y + 2.05, z), 0.14, 0.46, "ladrillo", false, Basis(), 8, 0.11, teja * 0.7)
				if (k + i) % 2 == 0:
					viva.humo(Vector3(x, y + 2.3, z))
			2:      # depósito de agua sobre patas
				o.cil(Vector3(x, y + 1.25, z), 0.62, 1.3, "chapa", true, Basis(), 16, -1.0, Color(1.15, 1.18, 1.2))
				o.cil(Vector3(x, y + 1.93, z), 0.66, 0.06, "metalp", false, Basis(), 16)
				for a in 4:
					o.barra(Vector3(x + cos(a * PI * 0.5 + 0.8) * 0.5, y, z + sin(a * PI * 0.5 + 0.8) * 0.5), Vector3(x + cos(a * PI * 0.5 + 0.8) * 0.5, y + 0.62, z + sin(a * PI * 0.5 + 0.8) * 0.5), 0.035, "hierro", false)
			3:      # antena de televisión
				o.barra(Vector3(x, y, z), Vector3(x, y + 3.4, z), 0.025, "hierro", false)
				for a in 4:
					o.barra(Vector3(x - 0.55 + a * 0.05, y + 2.5 + a * 0.24, z), Vector3(x + 0.55 - a * 0.05, y + 2.5 + a * 0.24, z), 0.012, "hierro", false)
			4:      # tendedero con ropa
				o.barra(Vector3(x - 0.9, y, z), Vector3(x - 0.9, y + 1.9, z), 0.022, "hierro", false)
				o.barra(Vector3(x + 0.9, y, z), Vector3(x + 0.9, y + 1.9, z), 0.022, "hierro", false)
				viva.tendedero(Vector3(x - 0.9, y + 1.85, z), Vector3(x + 0.9, y + 1.85, z), 3)
			5:      # claraboya
				o.b(x - 0.7, y, z - 0.9, x + 0.7, y + 0.35, z + 0.9, "revoco", true, cuerpo)
				o.caja(Vector3(x, y + 0.42, z), Vector3(1.3, 0.05, 1.7), "luz", false, DimObra.brillo(Color(1.0, 0.82, 0.55), 0.35))
	# la caseta de la escalera, con su puerta y su bombilla
	if i in [0, 3, 6]:
		var cx := -SEMI + 1.5
		var cz := z0 - 1.6
		o.b(cx - 1.3, y, cz - 1.3, cx + 1.3, y + 2.5, cz + 1.3, "fachada", true, cuerpo)
		o.b(cx - 1.45, y + 2.5, cz - 1.45, cx + 1.45, y + 2.62, cz + 1.45, "losa", false)
		o.caja(Vector3(cx + 1.31, y + 1.0, cz), Vector3(0.02, 2.0, 0.85), "madera", false, Color(0.45, 0.6, 0.5))
		o.caja(Vector3(cx + 1.36, y + 2.2, cz), Vector3(0.10, 0.10, 0.10), "luz", false, DimObra.brillo(Color(1.0, 0.76, 0.45), 2.2))
		luz(Vector3(cx + 2.0, y + 2.0, cz), Color(1.0, 0.74, 0.44), 1.5, 8.0)

## Lo que hay que pasar entre terrado y terrado
func _pasos() -> void:
	var gris := Color(0.66, 0.62, 0.60)
	# LA ANTENA: una torre de celosía con su luz roja, en el terrado alto
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			o.barra(Vector3(3.6 + sx, 1.0, -33.0 + sz), Vector3(3.6 + sx * 0.2, 13.0, -33.0 + sz * 0.2), 0.035, "hierro", false)
	for k in 8:
		var yy := 2.2 + k * 1.4
		var a := 0.5 * (1.0 - (yy - 1.0) / 12.0 * 0.8)
		o.barra(Vector3(3.6 - a, yy, -33.0 - a), Vector3(3.6 + a, yy + 1.2, -33.0 + a), 0.014, "hierro", false)
		o.barra(Vector3(3.6 + a, yy, -33.0 - a), Vector3(3.6 - a, yy + 1.2, -33.0 + a), 0.014, "hierro", false)
	o.caja(Vector3(3.6, 13.2, -33.0), Vector3(0.22, 0.22, 0.22), "luz", false, DimObra.brillo(Color(1.0, 0.12, 0.10), 3.0))
	o.b(3.0, 1.0, -33.6, 4.2, 1.25, -32.4, "revoco", true, gris)
	luz(Vector3(3.6, 12.6, -33.0), Color(1.0, 0.2, 0.15), 1.2, 9.0)
	# murete de medianera entre el primero y el segundo: 0,9 m, se pasa con las manos
	o.b(-SEMI, 0.0, -12.3, SEMI, 0.9, -12.0, "medianera", true)
	o.b(-SEMI, 0.9, -12.34, SEMI, 0.96, -11.96, "losa", false)
	# patio de luces: 2,6 m de hueco de pared a pared (se ven las ventanas encendidas de los pisos)
	_patio(-18.0, -20.6, 0.0)
	# el terrado alto: un metro de subida, con el canto marcado
	o.b(-SEMI, 1.0, -26.08, SEMI, 1.06, -25.9, "losa", false)
	# bajada de 1,4 m al terrado siguiente y el callejón de servicio: 2,6 m
	_patio(-58.0, -60.6, -0.6)
	# dos escalones de 0,45 m para subir al terrado de las chimeneas
	o.b(-2.2, -0.8, -75.2, 2.2, -0.35, -74.3, "revoco", true, gris)
	o.b(-2.2, -0.8, -76.0, 2.2, 0.1, -75.2, "revoco", true, gris)
	# una claraboya larga cruza el paso: 0,6 m, se salta o se pasa con las manos
	o.b(-3.4, 0.1, -85.2, 3.4, 0.7, -84.2, "revoco", true, gris)
	o.caja(Vector3(0, 0.74, -84.7), Vector3(6.4, 0.05, 0.8), "luz", false, DimObra.brillo(Color(1.0, 0.82, 0.55), 0.3))
	# otro patio de luces: 2,4 m
	_patio(-92.0, -94.4, 0.1)
	# murete de 0,6 m antes del edificio del cráter
	o.b(-SEMI, 0.1, -110.2, SEMI, 0.7, -109.95, "medianera", true)

## Hueco entre dos terrados: las paredes de dentro, con ventanas encendidas, y el fondo lejos
func _patio(z0: float, z1: float, y: float) -> void:
	for k in 9:
		for s: float in [0.0, 1.0]:
			if _r.randf() < 0.55:
				var z := z0 - 0.02 if s < 0.5 else z1 + 0.02
				var c := Color(1.0, 0.74, 0.42) if _r.randf() < 0.8 else Color(0.5, 0.74, 1.0)
				o.caja(Vector3(-4.6 + (k % 5) * 2.3, y - 2.0 - (k / 5) * 2.9, z), Vector3(0.9, 1.3, 0.03), "luz", false, DimObra.brillo(c, _r.randf_range(0.3, 0.8)))
	o.barra(Vector3(-SEMI, y - 1.2, (z0 + z1) * 0.5), Vector3(SEMI, y - 1.2, (z0 + z1) * 0.5), 0.008, "hierro", false)      # una cuerda de tender

## El edificio donde cae: medio terrado hundido, una rampa de cascotes y el piso de abajo abierto al cielo
func _edificio_del_crater() -> void:
	var quemado := Color(0.34, 0.30, 0.30)
	# lo que queda del terrado alrededor del agujero
	o.b(-SEMI, -1.0, -138.0, -4.6, -0.5, -116.0, "ladrillo", true, Color(0.7, 0.45, 0.36))
	o.b(4.6, -1.0, -138.0, SEMI, -0.5, -116.0, "ladrillo", true, Color(0.7, 0.45, 0.36))
	o.b(-4.6, -1.0, -138.0, 4.6, -0.5, -133.0, "ladrillo", true, Color(0.7, 0.45, 0.36))
	# el piso de abajo y sus paredes
	o.b(-SEMI, -4.5, -138.0, SEMI, -4.0, -116.0, "losa", true, quemado * 1.6)
	o.b(-SEMI, -26.0, -138.0, SEMI, -4.5, -110.0, "revoco", false, Color(0.5, 0.47, 0.46))
	for s: float in [-1.0, 1.0]:
		o.b(s * SEMI - 0.15 * (s + 1.0), -4.0, -138.0, s * SEMI + 0.15 * (1.0 - s), 0.6, -116.0, "revoco", true, quemado * 1.8)
	# la pared del fondo, reventada: por ese boquete se sale al andamio
	o.b(-SEMI, -4.0, -138.3, -1.2, 0.6, -138.0, "revoco", true, quemado * 1.8)
	o.b(1.2, -4.0, -138.3, SEMI, 0.6, -138.0, "revoco", true, quemado * 1.8)
	o.b(-1.2, -1.7, -138.3, 1.2, 0.6, -138.0, "revoco", true, quemado * 1.8)
	o.b(-SEMI, -4.0, -116.0, SEMI, -1.0, -115.7, "revoco", true, quemado * 1.8)
	# la rampa de cascotes: del canto del terrado al piso de abajo (3,5 m en 7 m)
	var ang := -atan2(3.5, 7.0)
	var nor := Vector3(0, cos(ang), sin(ang))
	o.caja(Vector3(0, -2.25, -119.5) - nor * 0.3, Vector3(4.6, 0.6, 7.9), "sillar", true, quemado * 2.2, Basis(Vector3.RIGHT, ang))
	for k in 34:
		var u := _r.randf()
		var p := Vector3(_r.randf_range(-4.4, 4.4), lerpf(-0.6, -4.0, u) + _r.randf_range(0.0, 0.25), lerpf(-116.2, -123.6, u) + _r.randf_range(-0.6, 0.6))
		if absf(p.x) < 1.4:
			continue                                   # el centro de la rampa queda limpio para bajar
		o.caja(p, Vector3(_r.randf_range(0.3, 0.9), _r.randf_range(0.2, 0.6), _r.randf_range(0.3, 0.9)), "sillar" if k % 3 else "ladrillo", false, quemado * _r.randf_range(1.4, 2.6), Basis.from_euler(Vector3(_r.randf(), _r.randf(), _r.randf()) * 1.2))
	luz(Vector3(0, -2.0, -130.0), Color(1.0, 0.6, 0.36), 1.6, 12.0)
	luz(Vector3(0, -2.6, -137.0), Color(0.8, 0.86, 1.0), 1.2, 7.0)
	# vigas caídas y cascotes en el piso
	for k in 7:
		var a := _r.randf_range(-0.9, 0.9)
		o.caja(Vector3(_r.randf_range(-4.5, 4.5), -3.2 + _r.randf_range(-0.4, 1.4), _r.randf_range(-136.0, -129.5)), Vector3(0.22, 0.26, _r.randf_range(3.0, 5.5)), "madera", false, Color(0.25, 0.2, 0.18), Basis.from_euler(Vector3(_r.randf_range(-0.5, 0.5), a, _r.randf_range(-0.3, 0.3))))
	# el surco que deja el cubo: una línea encendida hasta donde se paró
	for k in 9:
		o.caja(Vector3(sin(k * 0.6) * 0.12, -3.985, -124.4 - k * 0.3), Vector3(0.5 - k * 0.04, 0.012, 0.26), "signo", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 1.4 - k * 0.1))

## La ciudad alrededor: manzanas del Eixample con sus ventanas, y al fondo las agujas del templo y la torre de colores
func _ciudad() -> void:
	for ix in range(-9, 10):
		for iz in range(-9, 4):
			if absi(ix) <= 1:
				continue                               # la manzana del camino ya está hecha, y a sus lados van las calles
			var x := ix * 15.5 + _r.randf_range(-0.5, 0.5)
			var z := iz * 21.0 - 30.0
			var h := _r.randf_range(-5.0, 2.5) + (9.0 if (ix * 7 + iz * 3) % 11 == 0 else 0.0)
			var ancho := 13.2 if absi(ix) % 4 != 0 else 9.0          # cada cuatro, una calle
			var pint: Color = PINTURAS[(ix * 3 + iz * 5 + 40) % PINTURAS.size()] * _r.randf_range(0.55, 0.8)
			o.b(x - ancho * 0.5, -26.0, z - 9.4, x + ancho * 0.5, h, z + 9.4, "fachada", false, pint)
			var cara := -1.0 if ix > 0 else 1.0        # la fachada que mira al camino
			if absi(ix) == 2:
				# las casas de enfrente, al otro lado de la calle: ventanas de verdad, persianas y balcones
				viva.ventanas(Vector3(x + cara * (ancho * 0.5 + 0.01), h - 9.0, z), Vector3(cara, 0, 0), 18.4, 17.0, 0.4, true, false)
				o.b(x - ancho * 0.5, h, z - 9.4, x + ancho * 0.5, h + 1.0, z - 9.1, "fachada", false, pint)
				continue
			if absi(ix) > 5 or iz < -6:
				continue
			for k in 10:
				if _r.randf() < 0.5:
					var c := Color(1.0, 0.72, 0.40) if _r.randf() < 0.82 else Color(0.5, 0.74, 1.0)
					o.caja(Vector3(x + cara * (ancho * 0.5 + 0.02), h - 1.6 - (k / 5) * 2.9, z - 7.0 + (k % 5) * 3.4), Vector3(0.03, 1.3, 0.9), "luz", false, DimObra.brillo(c, _r.randf_range(0.25, 0.8)))
	# las agujas: ocho torres afiladas con la punta encendida, lejos y a la izquierda
	var t := Vector3(-150.0, -26.0, -330.0)
	for k in 8:
		var px := t.x + (k % 4) * 13.0 + (5.0 if k >= 4 else 0.0)
		var pz := t.z - (k / 4) * 26.0
		var alto := 104.0 if k in [1, 2, 5, 6] else 88.0
		o.cil(Vector3(px, -26.0 + alto * 0.5, pz), 4.6, alto, "sillar", false, Basis(), 10, 1.2, Color(0.55, 0.50, 0.46))
		o.cil(Vector3(px, -26.0 + alto + 3.5, pz), 1.5, 7.0, "luz", false, Basis(), 8, 0.2, DimObra.brillo(Color(1.0, 0.86, 0.6), 1.2))
	o.cil(Vector3(t.x + 22.0, -26.0 + 70.0, t.z - 13.0), 9.0, 140.0, "sillar", false, Basis(), 12, 2.0, Color(0.6, 0.55, 0.5))        # la torre central, la más alta
	o.cil(Vector3(t.x + 22.0, -26.0 + 146.0, t.z - 13.0), 2.4, 12.0, "luz", false, Basis(), 8, 0.3, DimObra.brillo(Color(1.0, 0.9, 0.7), 1.6))
	# la torre de colores: un obús de cristal, a la derecha
	var g := Vector3(210.0, -26.0, -300.0)
	o.cil(Vector3(g.x, g.y + 55.0, g.z), 16.0, 110.0, "basalto", false, Basis(), 18, 15.0, Color(0.5, 0.5, 0.7))
	o.cil(Vector3(g.x, g.y + 122.0, g.z), 15.0, 24.0, "basalto", false, Basis(), 18, 4.0, Color(0.5, 0.5, 0.7))
	for k in 60:
		var a := _r.randf() * TAU
		var yy := _r.randf_range(6.0, 118.0)
		var rr := 16.1 if yy < 110.0 else lerpf(16.1, 6.0, (yy - 110.0) / 24.0)
		var c := Color(0.25, 0.45, 1.0) if k % 3 else Color(1.0, 0.25, 0.3)
		o.caja(Vector3(g.x + cos(a) * rr, g.y + yy, g.z + sin(a) * rr), Vector3(1.6, 2.2, 0.2), "luz", false, DimObra.brillo(c, 1.1), Basis(Vector3.UP, -a + PI * 0.5))
	# luces de la ciudad en el horizonte
	for k in 160:
		var a := _r.randf() * TAU
		var d := _r.randf_range(260.0, 520.0)
		o.caja(Vector3(cos(a) * d, _r.randf_range(-20.0, 6.0), sin(a) * d - 60.0), Vector3(0.9, 0.9, 0.9), "luz", false, DimObra.brillo(Color(1.0, 0.78, 0.5), 0.8))

# ------------------------------------------------------------------ el meteorito, el fuego y el cubo

func _mat(c: Color, suma := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if suma else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = DimCasa._mota_humo()
	m.albedo_color = c
	m.disable_fog = true
	return m

func _mota(tam: float, c: Color, suma := true) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	q.mesh = qm
	q.material_override = _mat(c, suma)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = 400.0
	add_child(q)
	return q

func _haz_meteorito() -> void:
	_bola = _mota(60.0, Color(1.0, 0.92, 0.75, 1.0))
	_bola.visible = false
	var nucleo := _mota(22.0, Color(1.0, 1.0, 1.0, 1.0))
	remove_child(nucleo)
	_bola.add_child(nucleo)
	for i in 26:                                              # la cola: de blanca a naranja, de fina a ancha
		var u := i / 25.0
		var e := _mota(lerpf(40.0, 9.0, u), Color(1.0, lerpf(0.85, 0.35, u), lerpf(0.55, 0.08, u), lerpf(0.85, 0.0, u)))
		e.visible = false
		_estela.append(e)

func _haz_fuego() -> void:
	_fuego = Node3D.new()
	_fuego.position = Vector3(0, CRATER.y, CRATER.z - 2.0)
	_fuego.visible = false
	add_child(_fuego)
	# la columna de luz que deja: se ve desde cualquier terrado
	for i in 5:
		var c := _mota(1.0, Color(0.72, 0.42, 1.0, 0.5 - i * 0.07))
		remove_child(c)
		_fuego.add_child(c)
		(c.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		c.scale = Vector3(9.0 + i * 5.0, 150.0, 1.0)
		c.position = Vector3(0, 62.0, 0)
	for i in 3:
		var c2 := _mota(1.0, Color(1.0, 0.55, 0.22, 0.6))
		remove_child(c2)
		_fuego.add_child(c2)
		c2.scale = Vector3.ONE * (26.0 + i * 16.0)
		c2.position = Vector3(0, 6.0 + i * 5.0, 0)
	_luz_fuego = OmniLight3D.new()
	_luz_fuego.light_color = Color(1.0, 0.55, 0.30)
	_luz_fuego.light_energy = 0.0
	_luz_fuego.omni_range = 60.0
	_luz_fuego.position = Vector3(0, 7.0, 0)
	_fuego.add_child(_luz_fuego)
	for i in 22:
		var b := _mota(0.35, Color(1.0, 0.62, 0.25, 0.9))
		remove_child(b)
		_fuego.add_child(b)
		_brasas.append(b)
	for i in 9:
		var h := _mota(9.0, Color(0.10, 0.09, 0.10, 0.5), false)
		remove_child(h)
		_fuego.add_child(h)
		_humos.append(h)

func _haz_cubo() -> void:
	_cubo = Node3D.new()
	_cubo.position = CRATER + Vector3(0, 0.16, 0)
	_cubo.visible = false
	add_child(_cubo)
	var k := DimObra.new(_cubo)
	k.caja(Vector3.ZERO, Vector3.ONE * 0.24, "basalto", false, Color(0.9, 0.9, 1.0), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.3))
	for s in 3:
		var t := Vector3.ONE * 0.246
		t[s] = 0.02
		k.caja(Vector3.ZERO, t, "signo", false, DimObra.brillo(Color(0.62, 0.36, 1.0), 2.4), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.3))
	k.acaba()
	var l := OmniLight3D.new()
	l.light_color = Color(0.60, 0.36, 1.0)
	l.light_energy = 2.2
	l.omni_range = 7.0
	l.position = Vector3(0, 0.5, 0)
	_cubo.add_child(l)
	var halo := _mota(2.2, Color(0.62, 0.36, 1.0, 0.55))
	remove_child(halo)
	_cubo.add_child(halo)

func rehace() -> void:
	_visto = 0.0
	_llega = 0.0
	if fase == 1:                                  # si cae durante el vuelo, el meteorito ya ha caído cuando vuelve
		_cae(null)
	if fase == 0:
		_antena = -1.0

## La carrera de la presentación: por dónde compiten (en mis medidas) y dónde se prepara el truco antes de volar
## ("t": mortal · "l": mortal lateral)
func pista_presentacion() -> Array:
	return [[Vector3(0, 0, -11), ""], [Vector3(0, 0, -27), ""], [Vector3(0, 0, -38.6), "t"], [Vector3(0, 0, -41), ""], [Vector3(0, 0, -55.4), "l"], [Vector3(0, 0, -56.5), ""], [Vector3(0, 0, -66.5), ""]]

func marca() -> Variant:
	if fase >= 4:
		return position + PUERTA + Vector3(0, 1.0, 0)
	if fase >= 2:
		return position + CRATER + Vector3(0, 1.0, 0)
	return position + Vector3(0, 1.6, -33.0)

func piloto(_p: Vector3) -> Vector2:
	return Vector2.INF

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	_t += dt
	viva.vive(dt, p)
	var pe := run.pelicula
	if run.abriendo:                        # la presentación va delante: la misión aún no ha empezado
		return
	if _viene >= 0.0:
		# «las estrellas fugaces pasan. Esa viene»: una luz quieta en el cielo, que crece
		_viene += dt
		_bola.visible = _viene > 2.2
		_bola.position = DE + (DE - CRATER).normalized() * 520.0
		_bola.scale = Vector3.ONE * lerpf(0.35, 2.4, smoothstep(2.2, 9.0, _viene))
	match fase:
		0:
			if not _abierta:
				# apertura: Barcelona en naranja desde lo alto; la cámara baja y se pone detrás de quien juega
				_abierta = true
				var j := pe.j()
				pe.rueda("m1_apertura", [
					pe.general(j + Vector3(30, 36, 34), j + Vector3(10, 11, 20), j + Vector3(0, 0, -45), 6.0, 18.0).merged({"son": "cine_grave"}),
					{"dura": 2.6, "mm": [24.0, 28.0], "de": [j + Vector3(2.2, 3.0, 7.0), j + Vector3(0, 1.4, -14)], "a": [j + Vector3(0.5, 1.9, 3.8), j + Vector3(0, 1.3, -12)]}])
			if p.z < -9.0:
				run.charla.di("k_02")
			if _antena < 0.0 and p.z < -31.0 and p.y > 0.8:
				# la antena: se paran en lo más alto, de espaldas, con la ciudad encendiéndose delante
				_antena = 0.0
				run.hud.objective("LA ANTENA", "Lo más alto del barrio")
				# plano americano de los dos arriba del todo, la conversación en plano y contraplano, y la grúa que sube
				# por detrás de ellos hacia el cielo, que es por donde viene
				# …y al final miran al cielo: cruza una estrella fugaz, y otra luz, quieta, que no se va y crece
				pe.rueda("m1_antena", [pe.espaldas(3.6, 28.0, 0.5, 3.6, 60.0, 5.0), {"cobertura": "k_03"},
					pe.espaldas(7.5, [24.0, 17.0], 2.2, 3.2, 70.0, 40.0).merged({"charla": "k_03b", "espera": true, "corte": true, "miran": func() -> Vector3: return position + DE,
						"hace": func() -> void:
							estrella_fugaz(Vector3(0.55, 0.50, -0.67), Vector3(-0.05, 0.36, -0.93), 1.2)
							_viene = 0.0})], func() -> void:
					_viene = -1.0
					_bola.visible = false
					_rueda_meteoro(run))
		1:
			_vuela(dt, p, run)
		2, 3:
			_arde(dt)
			if fase == 2 and p.distance_to(CRATER) < 2.4 and p.y < CRATER.y + 1.0:
				fase = 3
				_f3 = 0.0
				run.hud.objective("EL CUBO", "No es una piedra")
				run.destello(0.5, 0.8)
				run.son("cubo", ["chime", 1.0, 0.6])
				# a ras de tierra, entre el humo, hacia lo que brilla en el fondo; lo que dicen; y una vuelta despacio al cubo
				var c := position + CRATER
				pe.rueda("m1_crater", [
					{"dura": 4.6, "mm": 24.0, "mano": 0.012, "de": [c + Vector3(4.6, 3.0, 6.6), c + Vector3(0, 0.6, 0)], "a": [c + Vector3(2.7, 1.3, 3.8), c + Vector3(0, 0.45, 0)]},
					{"cobertura": "k_05"},
					pe.orbita(c + Vector3(0, 0.4, 0), 1.5, 0.5, 1.5, 0.7, 4.2, 50.0)])
			if fase == 3:
				_f3 += dt
				if (_f3 > 4.0 and not run.charla.hablando() or _f3 > 90.0) and not pe.activa:
					_empieza_huida(run)
		4:
			_arde(dt)
			_helicoptero(dt, p, run)
			if p.distance_to(PUERTA) < 2.6:
				fase = 5
				run.hud.objective("A SALVO", "Escaleras abajo, con el cubo")
				run.son("a_salvo", ["chime", 0.9, 0.9])
				# el último plano: la grúa se va hacia arriba y deja el barrio con el foco todavía buscando
				var w := position + PUERTA
				pe.rueda("m1_final", [pe.general(w + Vector3(5, 5, 9), w + Vector3(13, 30, 26), position + Vector3(0, -4, -150), 6.0, 14.0).merged({"son": "completado"})], func() -> void: run.termina())
		5:
			_arde(dt)
			_helicoptero(dt, p, null)
	_cubo.rotation.y = _t * 0.6
	_cubo.position.y = CRATER.y + 0.34 + sin(_t * 1.7) * 0.05
	_cubo.visible = fase in [2, 3]                 # después lo llevan ellos

## El meteorito cruza el cielo: la cámara lo sigue, el tiempo se frena y toda la ciudad se tiñe de naranja
## El meteorito, de cerca: en el espacio, con el cubo brillando dentro; cayendo hacia la Tierra; y entrando sobre la
## ciudad, visto desde detrás. Luego se le ve llegar desde la antena.
func _rueda_meteoro(run: SaltoRun) -> void:
	var pe := run.pelicula
	var m := MeteoroCine.crea(self)
	m.visible = false
	# la entrada: llega al punto del cielo desde donde luego se le ve venir
	var q1 := position + DE
	var hasta := position + CRATER
	var rumbo := (hasta - q1).normalized()
	var q0 := q1 - rumbo * 300.0 + Vector3(0, 70.0, 0)
	var lado := rumbo.cross(Vector3.UP).normalized()
	var lejos := [position + Vector3(0, 400, 0), position + Vector3(0, 900, -400)]
	pe.rueda("m1_meteoro", [
		# en el espacio: la roca, de cerca, girando; el boquete con el cubo queda de cara, y detrás, la Tierra
		{"dura": 5.4, "de": lejos, "son": "cine_grave", "hace": func() -> void:
				_espacio = EscenaEspacio.abre(run._capa, pe)
				_espacio.toma(0),
			"sigue": func(u: float, _r: float) -> void:
				if is_instance_valid(_espacio): _espacio.avanza(u)},
		# la Tierra entera, de noche, con España encendida: la roca va hacia ella y empieza a arder
		{"dura": 5.2, "de": lejos, "hace": func() -> void:
				if is_instance_valid(_espacio): _espacio.toma(1),
			"sigue": func(u: float, _r: float) -> void:
				if is_instance_valid(_espacio): _espacio.avanza(u)},
		# sobre la Península: la bola de fuego baja a la costa de Barcelona
		{"dura": 4.6, "de": lejos, "son": "meteorito_viene", "hace": func() -> void:
				if is_instance_valid(_espacio): _espacio.toma(2),
			"sigue": func(u: float, _r: float) -> void:
				if is_instance_valid(_espacio): _espacio.avanza(u)},
		# y caemos con él: desde detrás, envuelto en fuego, con Barcelona viniéndose encima
		{"dura": 4.6, "mm": [16.0, 20.0], "mano": 0.06, "suave": "lin", "vivo": true, "corte": true,
			"de": func() -> Array: return [m.global_position - rumbo * 8.5 + Vector3.UP * 2.3 + lado * 1.3, m.global_position + rumbo * 60.0 - Vector3.UP * 4.0],
			"hace": func() -> void:
				if is_instance_valid(_espacio): _espacio.cierra()
				_espacio = null
				m.visible = true
				m.global_position = q0
				m._gira = Vector3(1.4, 2.2, 0.6)
				run.destello(0.8, 0.6, 1.0)
				run.tiembla(0.4, 3.6),
			"sigue": func(u: float, _r: float) -> void:
				m.global_position = q0.lerp(q1, u)
				m.calor(1.0, rumbo)}],
		func() -> void:
			if is_instance_valid(_espacio): _espacio.cierra()
			_espacio = null
			m.queue_free()
			fase = 1
			_mt = 0.0
			_bola.visible = true
			run.toma_mando({})
			run.tiembla(0.5, 0.6)
			run.hud.objective("¿QUÉ ES ESO?", "Esa no pasa. Esa viene"))

func _vuela(dt: float, p: Vector3, run: SaltoRun) -> void:
	_mt += dt / maxf(Engine.time_scale, 0.05) / VUELO
	var hasta := CRATER + Vector3(0, 2.0, -2.0)
	var u := clampf(_mt, 0.0, 1.0)
	var pos := DE.lerp(hasta, u) + Vector3(0, sin(u * PI) * 26.0, 0)
	_bola.position = pos
	_bola.scale = Vector3.ONE * lerpf(1.6, 1.0, u)
	for i in _estela.size():
		var e: MeshInstance3D = _estela[i]
		var ue := u - (i + 1) * 0.011
		e.visible = ue > 0.0
		e.position = DE.lerp(hasta, maxf(ue, 0.0)) + Vector3(0, sin(maxf(ue, 0.0) * PI) * 26.0, 0)
	env.ambient_light_color = Color(0.44, 0.48, 0.70).lerp(Color(1.0, 0.62, 0.36), sin(u * PI * 0.5) * 0.85)
	env.ambient_light_energy = 0.86 + 1.1 * u
	Engine.time_scale = 0.55
	# la cámara se aparta y mira al cielo, con los dos en primer término
	run.camara(position + p + Vector3(1.9, 1.1, 4.4), position + Vector3(lerpf(pos.x, p.x, 0.62), lerpf(pos.y, p.y + 2.0, 0.74), p.z - 40.0), 72.0, 3.0, dt)
	if _mt >= 1.0:
		_cae(run)

func _cae(run: SaltoRun) -> void:
	fase = 2
	_mt = -1.0
	_bola.visible = false
	for e: MeshInstance3D in _estela:
		e.visible = false
	_fuego.visible = true
	_cubo.visible = true
	Engine.time_scale = 1.0
	env.ambient_light_color = Color(0.52, 0.46, 0.62)
	env.ambient_light_energy = 0.92
	meta = "Llega al cráter"
	if run == null:
		return
	run.camara_fuera()
	run.suelta_mando()
	run.destello(1.0, 1.4, 1.0)
	run.tiembla(1.0, 0.4)
	run.son("meteorito_cae", ["quake", 1.0, 0.5, "cristal", 0.8, 0.4])
	Settings.vibrate(200)
	run.hud.objective("EL CRÁTER", "Ha caído en el solar de detrás del mercado. Llega hasta él")
	run.charla.di("k_04", true)

## El cráter después: la columna de luz late, las brasas suben y el humo se va con el viento
func _arde(dt: float) -> void:
	_luz_fuego.light_energy = 2.6 + sin(_t * 7.0) * 0.5 + sin(_t * 13.0) * 0.3
	for i in _brasas.size():
		var u := fposmod(_t * 0.22 + i * 0.137, 1.0)
		var b: MeshInstance3D = _brasas[i]
		b.position = Vector3(sin(i * 2.4) * 3.5 + sin(u * 6.0 + i) * 1.2, u * 24.0, cos(i * 1.7) * 3.0 + u * 5.0)
		(b.material_override as StandardMaterial3D).albedo_color.a = sin(u * PI) * 0.9
	for i in _humos.size():
		var u := fposmod(_t * 0.07 + i / float(_humos.size()), 1.0)
		var h: MeshInstance3D = _humos[i]
		h.position = Vector3(u * 16.0 + sin(i * 3.1) * 2.0, 4.0 + u * 46.0, u * 9.0)
		h.scale = Vector3.ONE * (0.6 + u * 2.6)
		(h.material_override as StandardMaterial3D).albedo_color.a = sin(u * PI) * 0.45

# ------------------------------------------------------------------ la huida

## Por dónde se escapan: el andamio de la fachada de atrás, la nave de abajo con sus lucernarios y el terrado de la escalera
func _huida() -> void:
	var tabla := Color(0.80, 0.62, 0.42)
	var gris := Color(0.60, 0.58, 0.58)
	# andamio: tres plataformas que bajan de 1,4 en 1,4 m
	var pl := [[-138.3, -141.6, -4.0], [-141.6, -145.6, -5.4], [-145.6, -149.6, -6.8]]
	for q: Array in pl:
		o.b(-2.4, float(q[2]) - 0.12, q[1], 2.4, q[2], q[0], "madera", true, tabla * _r.randf_range(0.8, 1.0))
		for sx: float in [-2.45, 2.45]:
			o.b(sx - 0.04, q[2], q[1], sx + 0.04, float(q[2]) + 1.0, q[0], "hierro", true)           # barandilla: nadie se cae por los lados
			o.barra(Vector3(sx, -26.0, q[0]), Vector3(sx, float(q[2]) + 2.0, q[0]), 0.03, "hierro", false)
		o.barra(Vector3(-2.45, float(q[2]) + 2.0, q[0]), Vector3(2.45, float(q[2]) + 2.0, q[0]), 0.03, "hierro", false)
		o.barra(Vector3(-2.45, float(q[2]) + 0.1, q[0]), Vector3(2.45, float(q[2]) + 1.9, q[0]), 0.02, "hierro", false)
	for q: Array in pl:                                    # un foco de obra en cada plataforma
		o.caja(Vector3(2.2, float(q[2]) + 1.7, float(q[0]) - 0.3), Vector3(0.22, 0.16, 0.10), "luz", false, DimObra.brillo(Color(1.0, 0.86, 0.6), 2.6))
		luz(Vector3(1.6, float(q[2]) + 1.6, float(q[0]) - 1.2), Color(1.0, 0.82, 0.56), 1.7, 7.5)
	# la nave: cubierta ancha con dos lucernarios bajos que cruzan (0,6 m)
	o.b(-SEMI, -8.7, -176.0, SEMI, -8.2, -149.6, "hormigon", true)
	o.b(-SEMI, -26.0, -176.0, SEMI, -8.7, -149.6, "ladrillo", false, Color(0.5, 0.36, 0.30))
	for z: float in [-158.0, -168.0]:
		o.b(-SEMI + 0.4, -8.2, z - 0.45, SEMI - 0.4, -7.6, z + 0.45, "revoco", true, gris * 0.9)
		o.caja(Vector3(0, -7.56, z), Vector3(SEMI * 2.0 - 1.2, 0.05, 0.7), "luz", false, DimObra.brillo(Color(0.75, 0.86, 1.0), 0.9))
		for sx: float in [-3.0, 3.0]:
			luz(Vector3(sx, -6.6, z), Color(0.70, 0.82, 1.0), 1.1, 8.0)
	for s: float in [-1.0, 1.0]:
		o.b(s * SEMI - 0.15 * (s + 1.0), -8.2, -176.0, s * SEMI + 0.15 * (1.0 - s), -7.3, -149.6, "revoco", true, gris)
	# patio de 2,6 m y el terrado de la escalera
	_patio(-176.0, -178.6, -8.4)
	o.b(-SEMI, -9.1, -200.0, SEMI, -8.6, -178.6, "teja", true)
	o.b(-SEMI, -26.0, -200.0, SEMI, -9.1, -178.6, "revoco", false, Color(0.56, 0.52, 0.5))
	for s: float in [-1.0, 1.0]:
		o.b(s * SEMI - 0.15 * (s + 1.0), -8.6, -200.0, s * SEMI + 0.15 * (1.0 - s), -7.5, -178.6, "revoco", true, gris)
	o.b(-SEMI, -8.6, -200.3, SEMI, -7.5, -200.0, "revoco", true, gris)
	# la caseta de la escalera, con la puerta abierta y luz dentro
	o.b(-1.6, -8.6, -198.6, 1.6, -6.0, -195.2, "revoco", true, gris * 1.05)
	o.b(-1.75, -6.0, -198.75, 1.75, -5.88, -195.05, "losa", false)
	o.caja(Vector3(0, -7.55, -195.18), Vector3(1.0, 2.1, 0.04), "luz", false, DimObra.brillo(Color(1.0, 0.80, 0.50), 1.5))
	luz(Vector3(0, -7.0, -193.6), Color(1.0, 0.76, 0.46), 2.0, 9.0)
	for k in 5:                                            # trastos del terrado, a los lados
		var x := (1.0 if k % 2 else -1.0) * _r.randf_range(3.4, 5.0)
		var z := -181.0 - k * 3.2
		o.b(x - 0.5, -8.6, z - 0.4, x + 0.5, -7.8, z + 0.4, "chapa", true, Color(1.25, 1.28, 1.3))

func _haz_helicoptero() -> void:
	_heli = Node3D.new()
	_heli.visible = false
	add_child(_heli)
	var k := DimObra.new(_heli)
	var negro := Color(0.5, 0.55, 0.7)
	k.caja(Vector3(0, 0, 0), Vector3(1.9, 1.7, 4.4), "hierro", false, negro)                 # cabina
	k.caja(Vector3(0, 0.3, 4.4), Vector3(0.5, 0.5, 4.6), "hierro", false, negro)             # cola
	k.caja(Vector3(0, 1.1, 6.6), Vector3(0.14, 1.6, 0.7), "hierro", false, negro)
	k.caja(Vector3(0, -0.2, -2.0), Vector3(1.5, 0.9, 0.6), "luz", false, DimObra.brillo(Color(0.5, 0.7, 1.0), 0.25))     # cristal
	for sx: float in [-1.0, 1.0]:
		k.caja(Vector3(sx * 1.0, -1.25, 0), Vector3(0.1, 0.1, 3.6), "hierro", false, negro)     # patines
	k.caja(Vector3(0.0, -0.95, -1.6), Vector3(0.5, 0.4, 0.5), "luz", false, DimObra.brillo(Color(1.0, 1.0, 0.95), 3.0))   # el foco
	k.caja(Vector3(1.0, 0.2, 0.0), Vector3(0.12, 0.12, 0.12), "luz", false, DimObra.brillo(Color(0.2, 1.0, 0.3), 2.0))
	k.caja(Vector3(-1.0, 0.2, 0.0), Vector3(0.12, 0.12, 0.12), "luz", false, DimObra.brillo(Color(1.0, 0.15, 0.15), 2.0))
	k.acaba()
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.1, 0)
	_heli.add_child(_rotor)
	var kr := DimObra.new(_rotor)
	kr.caja(Vector3.ZERO, Vector3(10.4, 0.05, 0.36), "hierro", false, negro)
	kr.caja(Vector3.ZERO, Vector3(0.36, 0.05, 10.4), "hierro", false, negro)
	kr.acaba()
	# el haz: un cono de luz del helicóptero al suelo, y el charco de luz donde da
	_haz = MeshInstance3D.new()
	var cono := CylinderMesh.new()
	cono.top_radius = 0.25
	cono.bottom_radius = R_FOCO
	cono.height = 1.0
	cono.radial_segments = 20
	cono.cap_top = false
	cono.cap_bottom = false
	_haz.mesh = cono
	var mh := StandardMaterial3D.new()
	mh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mh.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mh.cull_mode = BaseMaterial3D.CULL_DISABLED
	mh.albedo_color = Color(0.85, 0.92, 1.0, 0.17)
	mh.disable_fog = true
	_haz.material_override = mh
	_haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haz.visible = false
	add_child(_haz)
	_charco = _mota(R_FOCO * 2.7, Color(0.92, 0.96, 1.0, 0.85))
	(_charco.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_charco.rotation.x = -PI * 0.5
	_charco.visible = false
	_luz_foco = SpotLight3D.new()
	_luz_foco.light_color = Color(0.86, 0.92, 1.0)
	_luz_foco.light_energy = 9.0
	_luz_foco.spot_range = 60.0
	_luz_foco.spot_angle = 14.0
	_luz_foco.visible = false
	add_child(_luz_foco)

func _empieza_huida(run: SaltoRun) -> void:
	fase = 4
	_visto = 0.0
	env.ambient_light_energy = 1.2
	meta = "Que no os coja la luz"
	run.tiembla(0.4, 1.4)
	run.son("helicoptero", ["whoosh", 0.9, 0.35])
	run.hud.objective("A CASA", "Por el boquete del fondo y andamio abajo. Que no os coja el foco")
	# se miran: plano corto de los dos, y un contrapicado con el cielo, que es de donde viene el ruido
	var pe := run.pelicula
	pe.rueda("m1_huida", [
		pe.dos(2.8, 50.0, -1.0, 3.4, 0.5).merged({"charla": "k_06", "mano": 0.02, "son": "tension"}),
		{"dura": 2.6, "mm": 24.0, "mano": 0.03, "de": func() -> Array: return [pe.medio() + pe.frente() * 2.3 + Vector3.UP * 0.35, pe.medio() + Vector3.UP * 1.7], "a": func() -> Array: return [pe.medio() + pe.frente() * 2.9 + Vector3.UP * 0.3, pe.medio() + Vector3.UP * 2.0]}],
		func() -> void: run.titulo.muestra("A CASA"))

## El helicóptero da vueltas sobre la nave y barre la cubierta con el foco. Si la luz os tiene un segundo, se acabó.
func _helicoptero(dt: float, p: Vector3, run: SaltoRun) -> void:
	if is_instance_valid(_heli_son):
		_heli_son.stream_paused = not _heli.visible
	var c := Vector3(9.0 * sin(_t * 0.31), -1.8 + sin(_t * 0.8) * 0.6, -166.0 + 10.0 * cos(_t * 0.31))
	if not _heli.visible:
		if p.z > -140.8:                                     # aún dentro: solo se le oye
			return
		_heli.visible = true                                 # al salir al andamio, aparece
		_haz.visible = true
		_charco.visible = true
		_luz_foco.visible = true
		_llega = LLEGA
	if _llega > 0.0:                                         # llega desde lejos, por encima de la ciudad, y la cámara lo mira
		_llega = maxf(_llega - dt / maxf(Engine.time_scale, 0.05), 0.0)
		var u := 1.0 - pow(_llega / LLEGA, 2.0)
		c = Vector3(60.0, 22.0, -250.0).lerp(c, u)
		if run != null and run._at.is_empty():
			Engine.time_scale = 0.6
			run.camara(position + Vector3(p.x + 0.9, p.y + 1.35, minf(p.z + 2.2, -138.9)), position + c.lerp(p + Vector3(0, 1.4, -8.0), 0.22), 74.0, 5.0, dt)
		if _llega <= 0.0:
			Engine.time_scale = 1.0
			if run != null:
				run.camara_fuera()
	_heli.position = c
	_heli.rotation.y = atan2(-(9.0 * 0.31 * cos(_t * 0.31)), 12.0 * 0.31 * sin(_t * 0.31)) + PI
	_heli.rotation.z = 0.12 * sin(_t * 0.31)
	_rotor.rotation.y = _t * 21.0
	foco = Vector3(4.6 * sin(_t * 0.85), -8.2, lerpf(ZONA[0], ZONA[1], 0.5 + 0.42 * sin(_t * 0.33)))
	var de := c + Vector3(0, -1.0, -1.6)
	_haz.position = (de + foco) * 0.5
	var d := foco - de
	var ey := -d.normalized()                                # el eje del cono: del suelo al helicóptero (la boca estrecha, arriba)
	var ex := ey.cross(Vector3.FORWARD).normalized()
	_haz.basis = Basis(ex, ey * d.length(), ex.cross(ey))
	_charco.position = foco + Vector3(0, 0.03, 0)
	_luz_foco.position = de
	_luz_foco.look_at(position + foco, Vector3.RIGHT)
	if run == null:
		return
	var dentro := p.z < ZONA[0] + 3.5 and p.z > ZONA[1] - 3.5 and Vector2(p.x - foco.x, p.z - foco.z).length() < R_FOCO
	_visto = _visto + dt if dentro else maxf(_visto - dt * 0.7, 0.0)
	if dentro:
		run.velo(clampf(_visto / 1.0, 0.0, 1.0) * 0.5, Color(1.0, 1.0, 1.0))
		run.hud.hint("¡Sal de la luz!")
	if _visto > 1.0:
		_visto = 0.0
		run.hud.flash("OS HAN VISTO")
		run.caido()
