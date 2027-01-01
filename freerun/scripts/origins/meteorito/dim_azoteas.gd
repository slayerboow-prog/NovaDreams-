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
const VISTO := 0.7                               # s dentro de la luz para que os vean
const VUELO := 3.4                              # lo que tarda en cruzar el cielo
var _abierta := false
var fase := 0                           # 0 entrenando · 1 el meteorito en el aire · 2 ha caído · 3 cubo encontrado · 4 la huida · 5 a salvo
var foco := Vector3.ZERO                # dónde da ahora el foco del helicóptero (en las medidas de este mundo)
var _visto := 0.0
var _llamas_en: Array = []               # dónde ha prendido el fuego en el edificio del cráter
var _chispas_en: Array = []              # las puntas de los cables que cuelgan
var _llamas: Array = []
var _chispas: Array = []
var _arrimo := Vector2.ZERO               # cuánto se ha ido el foco detrás de quien tiene cerca
var _antena := -1.0                      # s que llevan parados en la antena (negativo: aún no han llegado)
const LLEGA := 2.4                      # s que tarda el helicóptero en llegar (con su plano)
var _llega := 0.0
var _f3 := 0.0
var _heli: Node3D
var _heli_son: AudioStreamPlayer3D
var _rotor: Node3D
var _haz: MeshInstance3D
var _estrobo: MeshInstance3D
var _disco: MeshInstance3D
var _disco_cola: MeshInstance3D
var _charco: MeshInstance3D
var _luz_foco: SpotLight3D
var _t := 0.0
var _mt := -1.0
var _bola: MeshInstance3D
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
	_destrozo(quemado)

## El destrozo, de cerca: el canto del terrado roto en dientes con los hierros colgando, el suelo levantado en losas
## alrededor de donde se paró el cubo, grietas que aún brillan, lo que había en la obra (sacos, palés, ladrillos, la
## hormigonera, el andamio) volcado y quemado, cables que cuelgan, y fuego prendido aquí y allá. Nada de esto estorba el
## paso: el centro de la rampa, el camino al cubo y el boquete del fondo quedan limpios.
func _destrozo(quemado: Color) -> void:
	var oxido := Color(0.42, 0.24, 0.16)
	var hollin := Color(0.16, 0.14, 0.14)
	# --- el canto del agujero: trozos de forjado que cuelgan, y de cada uno, los hierros de la armadura doblados
	for k in 30:
		var lado := k % 3                                    # 0 izquierda · 1 derecha · 2 fondo
		var a := _r.randf()
		var p := Vector3(-4.6, -0.75, lerpf(-132.5, -116.6, a)) if lado == 0 else (Vector3(4.6, -0.75, lerpf(-132.5, -116.6, a)) if lado == 1 else Vector3(lerpf(-4.3, 4.3, a), -0.75, -133.0))
		var hacia := Vector3(1, 0, 0) if lado == 0 else (Vector3(-1, 0, 0) if lado == 1 else Vector3(0, 0, 1))
		var largo := _r.randf_range(0.3, 1.1)
		o.roca(p + hacia * largo * 0.4 + Vector3(0, -_r.randf_range(0.0, 0.25), 0), Vector3(_r.randf_range(0.7, 1.5), _r.randf_range(0.35, 0.6), _r.randf_range(0.7, 1.5)), "hormigon", k * 3.7, false, quemado * _r.randf_range(1.5, 2.3), 3)
		for j in 2:
			var de := p + hacia * (largo * 0.7) + Vector3(_r.randf_range(-0.3, 0.3), -0.1, _r.randf_range(-0.3, 0.3))
			var codo := de + hacia * _r.randf_range(0.3, 0.8) + Vector3(0, -_r.randf_range(0.1, 0.4), 0)
			o.barra(de, codo, 0.012, "hierro", false)
			o.barra(codo, codo + hacia * _r.randf_range(-0.1, 0.3) + Vector3(_r.randf_range(-0.2, 0.2), -_r.randf_range(0.4, 1.1), _r.randf_range(-0.2, 0.2)), 0.012, "hierro", false)
	# --- donde se paró el cubo: el suelo, levantado en losas alrededor, con grietas que todavía arden
	for k in 11:
		var an := TAU * k / 11.0 + _r.randf_range(-0.15, 0.15)
		var rr := _r.randf_range(1.5, 2.3)
		if absf(sin(an)) > 0.86 and cos(an) * 0 == 0 and absf(cos(an)) < 0.5:
			continue                                         # por delante y por detrás del cubo se pasa
		var c := Vector3(CRATER.x + cos(an) * rr, -3.86, CRATER.z + sin(an) * rr)
		var fuera := Vector3(cos(an), 0, sin(an))
		o.caja(c, Vector3(_r.randf_range(0.7, 1.2), 0.14, _r.randf_range(0.6, 1.0)), "losa", false, quemado * _r.randf_range(1.3, 2.0),
			Basis(Vector3.UP, -an) * Basis(Vector3(0, 0, 1), _r.randf_range(0.25, 0.6)) * Basis(Vector3.UP, _r.randf_range(-0.3, 0.3)))
		o.roca(c + fuera * 0.7 + Vector3(0, -0.05, 0), Vector3.ONE * _r.randf_range(0.2, 0.45), "sillar", k * 5.1, false, quemado * 1.8, 3)
	for k in 14:                                             # las grietas: quebradas, cada tramo más fino que el anterior
		var an2 := TAU * k / 14.0 + _r.randf_range(-0.12, 0.12)
		var l2 := _r.randf_range(1.6, 4.2)
		var tinte := DimObra.brillo(Color(1.0, 0.42, 0.16) if k % 3 else Color(0.62, 0.36, 1.0), _r.randf_range(0.7, 1.5))
		var pt := Vector3(CRATER.x + cos(an2) * 0.25, -3.988, CRATER.z + sin(an2) * 0.25)
		var ancho := _r.randf_range(0.022, 0.045)
		for tr in 5:
			var an3 := an2 + (_r.randf_range(-0.5, 0.5) if tr > 0 else 0.0)
			var lt := l2 / 5.0 * _r.randf_range(0.8, 1.25)
			var sig := pt + Vector3(cos(an3), 0, sin(an3)) * lt
			o.caja((pt + sig) * 0.5, Vector3(lt + ancho, 0.01, ancho * (1.0 - tr * 0.17)), "signo", false, tinte, Basis(Vector3.UP, -an3))
			if tr == 2 and k % 2 == 0:                         # una rama
				var an4 := an3 + (0.8 if k % 4 else -0.8)
				o.caja(sig + Vector3(cos(an4), 0, sin(an4)) * lt * 0.35, Vector3(lt * 0.7, 0.01, ancho * 0.45), "signo", false, tinte, Basis(Vector3.UP, -an4))
			pt = sig
	o.caja(Vector3(CRATER.x, -3.994, CRATER.z), Vector3(6.4, 0.008, 6.4), "losa", false, hollin, Basis(Vector3.UP, 0.4))            # la quemadura
	# --- lo que había en la obra: volcado, roto y tiznado (contra las paredes, lejos del paso)
	for q: Array in [[-4.9, -131.5, 0.3], [4.7, -124.5, -0.5], [-4.8, -121.5, 1.1]]:                   # palés de ladrillos, medio caídos
		var pb := Vector3(q[0], -3.92, q[1])
		o.caja(pb, Vector3(1.2, 0.14, 1.0), "madera", false, Color(0.34, 0.26, 0.2), Basis(Vector3.UP, q[2]))
		for j in 26:
			var fila := j / 9
			var pj := pb + Basis(Vector3.UP, float(q[2])) * Vector3(-0.42 + (j % 3) * 0.42, 0.14 + fila * 0.12, -0.3 + ((j / 3) % 3) * 0.3)
			if fila == 2 and j % 2 == 0:                       # los de arriba, por el suelo
				pj = pb + Vector3(_r.randf_range(-1.6, 1.6), -0.02, _r.randf_range(-1.4, 1.4))
			o.caja(pj, Vector3(0.36, 0.11, 0.17), "ladrillo", false, Color(0.62, 0.34, 0.26) * _r.randf_range(0.5, 1.0), Basis(Vector3.UP, float(q[2]) + (_r.randf_range(-0.9, 0.9) if fila == 2 else _r.randf_range(-0.05, 0.05))))
	for k in 9:                                              # sacos de cemento, reventados
		var ps := Vector3(4.6 + _r.randf_range(-0.6, 0.5), -3.88 + (k / 3) * 0.2, -130.6 + (k % 3) * 0.75 + _r.randf_range(-0.1, 0.1))
		o.roca(ps, Vector3(0.75, 0.24, 0.48), "revoco", k * 2.3, false, Color(0.62, 0.6, 0.56) * _r.randf_range(0.7, 1.0), 3)
	o.caja(Vector3(4.2, -3.985, -129.2), Vector3(2.4, 0.012, 2.6), "revoco", false, Color(0.7, 0.68, 0.64), Basis(Vector3.UP, 0.5))  # el cemento derramado
	# la hormigonera, tumbada
	o.cil(Vector3(-4.3, -3.4, -126.2), 0.55, 1.1, "hierro", false, Basis(Vector3(0, 0, 1), 1.25) * Basis(Vector3.UP, 0.4), 12, 0.34, Color(0.75, 0.36, 0.12))
	o.barra(Vector3(-4.9, -3.95, -126.8), Vector3(-4.0, -3.5, -125.6), 0.03, "hierro", false)
	o.barra(Vector3(-4.9, -3.95, -125.6), Vector3(-4.3, -3.3, -126.2), 0.03, "hierro", false)
	o.cil(Vector3(-5.2, -3.75, -127.0), 0.24, 0.06, "hierro", false, Basis(Vector3(0, 0, 1), PI * 0.5), 10, -1.0, Color(0.1, 0.1, 0.1))
	# el andamio de dentro, vencido contra la pared: tubos cruzados y un tablón partido
	for k in 9:
		var x0 := -5.2 + _r.randf_range(-0.3, 0.3)
		var z0 := -134.6 + _r.randf_range(-1.6, 1.6)
		o.barra(Vector3(x0, -3.95, z0), Vector3(x0 + _r.randf_range(0.2, 1.8), -3.95 + _r.randf_range(1.2, 3.2), z0 + _r.randf_range(-1.8, 1.8)), 0.024, "hierro", false)
	o.caja(Vector3(-4.6, -3.2, -134.9), Vector3(0.3, 0.05, 2.2), "madera", false, Color(0.5, 0.38, 0.26), Basis.from_euler(Vector3(0.5, 0.4, 0.2)))
	o.caja(Vector3(-4.2, -3.9, -133.3), Vector3(0.3, 0.05, 1.5), "madera", false, Color(0.2, 0.16, 0.14), Basis(Vector3.UP, 1.1))
	# cascotes sueltos por todo el piso, del tamaño de un puño al de una maleta (fuera del pasillo del centro)
	for k in 70:
		var pc := Vector3(_r.randf_range(-5.6, 5.6), -3.96, _r.randf_range(-137.4, -124.0))
		if absf(pc.x) < 1.5:
			continue
		var tam := _r.randf_range(0.10, 0.55) * (0.6 if k % 4 else 1.4)
		o.roca(pc + Vector3(0, tam * 0.3, 0), Vector3(tam, tam * _r.randf_range(0.5, 0.9), tam * _r.randf_range(0.7, 1.2)), "sillar" if k % 3 else "ladrillo", k * 1.9, false, quemado * _r.randf_range(1.2, 2.6), 3)
	# las paredes: el revoco saltado deja ver el ladrillo, y por encima, la mancha negra del humo
	for s2: float in [-1.0, 1.0]:
		for k in 7:
			var zc := _r.randf_range(-136.5, -117.5)
			var yc := _r.randf_range(-3.6, -0.4)
			o.caja(Vector3(s2 * (SEMI - 0.31), yc, zc), Vector3(0.03, _r.randf_range(0.5, 1.4), _r.randf_range(0.6, 1.9)), "ladrillo", false, Color(0.56, 0.3, 0.24) * _r.randf_range(0.5, 0.9), Basis(Vector3.RIGHT, _r.randf_range(-0.3, 0.3)))
		for k in 5:
			o.caja(Vector3(s2 * (SEMI - 0.325), _r.randf_range(-1.6, 0.3), _r.randf_range(-135.0, -119.0)), Vector3(0.02, _r.randf_range(1.4, 2.6), _r.randf_range(1.6, 3.2)), "revoco", false, hollin * _r.randf_range(0.7, 1.2))
	# cables que cuelgan del canto, con la lámpara de obra aún encendida a ratos
	for q: Array in [[-3.9, -129.0, 1.9], [3.6, -121.5, 2.4], [1.8, -132.9, 1.5]]:
		var arriba := Vector3(q[0], -0.6, q[1])
		var abajo := arriba + Vector3(_r.randf_range(-0.4, 0.4), -float(q[2]), _r.randf_range(-0.4, 0.4))
		o.barra(arriba, abajo, 0.008, "hierro", false)
		_chispas_en.append(abajo)
	# dónde ha prendido el fuego
	_llamas_en = [Vector3(-4.7, -3.7, -132.2), Vector3(4.5, -3.6, -124.8), Vector3(-4.9, -3.7, -121.2), Vector3(4.8, -3.7, -135.6), Vector3(-3.4, -0.4, -126.0), Vector3(3.8, -0.4, -129.5)]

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
	# (pocas capas: cada una es un cristal transparente del tamaño de la pantalla, y en un móvil se pagan caras)
	var ligero := Settings.is_mobile()
	for i in (2 if ligero else 3):
		var c := _mota(1.0, Color(0.72, 0.42, 1.0, 0.62 - i * 0.14))
		remove_child(c)
		_fuego.add_child(c)
		(c.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		c.scale = Vector3(10.0 + i * 9.0, 150.0, 1.0)
		c.position = Vector3(0, 62.0, 0)
	for i in (1 if ligero else 2):
		var c2 := _mota(1.0, Color(1.0, 0.55, 0.22, 0.6))
		remove_child(c2)
		_fuego.add_child(c2)
		c2.scale = Vector3.ONE * (30.0 + i * 22.0)
		c2.position = Vector3(0, 6.0 + i * 5.0, 0)
	_luz_fuego = OmniLight3D.new()
	_luz_fuego.light_color = Color(1.0, 0.55, 0.30)
	_luz_fuego.light_energy = 0.0
	_luz_fuego.omni_range = 60.0
	_luz_fuego.position = Vector3(0, 7.0, 0)
	_fuego.add_child(_luz_fuego)
	for i in (12 if ligero else 22):
		var b := _mota(0.35, Color(1.0, 0.62, 0.25, 0.9))
		remove_child(b)
		_fuego.add_child(b)
		_brasas.append(b)
	for i in (3 if ligero else 6):
		var h := _mota(9.0, Color(0.10, 0.09, 0.10, 0.6), false)
		remove_child(h)
		_fuego.add_child(h)
		_humos.append(h)
	# el fuego prendido en lo que había en la obra, y las chispas de los cables
	for en: Vector3 in _llamas_en:
		for j in 2:
			var ll := _mota(1.0, Color(1.0, 0.55 + j * 0.2, 0.18 + j * 0.2, 0.75))
			remove_child(ll)
			_fuego.add_child(ll)
			ll.position = en - _fuego.position + Vector3(0, 0.5, 0)
			_llamas.append(ll)
	for en2: Vector3 in _chispas_en:
		var ch := _mota(0.5, Color(0.75, 0.88, 1.0, 1.0))
		remove_child(ch)
		_fuego.add_child(ch)
		ch.position = en2 - _fuego.position
		_chispas.append(ch)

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
	_pj = p
	if fase == 0:
		_asoma(dt, run)
	_t += dt
	viva.vive(dt, p)
	var pe := run.pelicula
	if run.abriendo:                        # la presentación va delante: la misión aún no ha empezado
		return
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
				# …y al final miran al cielo: cruza una estrella fugaz y, desde que Sebas la nombra, otra luz con su cola que no pasa: crece
				pe.rueda("m1_antena", [pe.espaldas(3.6, 28.0, 0.5, 3.6, 60.0, 5.0), {"cobertura": "k_03"},
					pe.espaldas(7.5, [24.0, 17.0], 2.2, 3.2, 70.0, 40.0).merged({"charla": "k_03b", "espera": true, "corte": true, "miran": func() -> Vector3: return position + DE,
						"hace": func() -> void: estrella_fugaz(Vector3(0.55, 0.50, -0.67), Vector3(-0.05, 0.36, -0.93), 1.2)})], func() -> void:
					_bola.visible = false
					for e: MeshInstance3D in _estela:
						e.visible = false
						e.scale = Vector3.ONE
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

## Antes de caer se la ve venir: cuando Sebas dice «mira, una estrella fugaz» ya está en el cielo, pequeña y
## lejos, con su cola; mientras hablan crece, hasta que deja de pasar y viene
var _asoma_t := -1.0
func _asoma(dt: float, run: SaltoRun) -> void:
	if _asoma_t < 0.0:
		var ln: Array = run.charla.linea()
		if ln.size() < 2 or not String(ln[1]).contains("estrella fugaz"):
			return
		_asoma_t = 0.0
	_asoma_t += dt
	var u := clampf(_asoma_t / 9.0, 0.0, 1.0)
	var lejos := DE * 1.55 + Vector3(120.0, 40.0, 0.0)
	_bola.visible = true
	_bola.position = lejos.lerp(DE, u * u)
	_bola.scale = Vector3.ONE * lerpf(0.45, 1.6, u * u)
	var atras := (lejos - DE).normalized()
	for i in _estela.size():
		var e: MeshInstance3D = _estela[i]
		e.visible = i < 12
		e.scale = Vector3.ONE * lerpf(0.42, 1.0, u * u) * (1.0 - i / 14.0)
		e.position = _bola.position + atras * (i + 1) * lerpf(7.0, 12.0, u)

## El plano de la estrella: por detrás de los dos, con el cielo delante
func _plano_estrella() -> Array:
	var p := _pj
	var estrella := position + _bola.position
	var cabezas := position + p + Vector3(0, 1.6, 0)
	return [position + p + Vector3(1.7, 2.3, 4.2), cabezas.lerp(estrella, 0.80), 40.0]

var _pj := Vector3.ZERO

## El meteorito cruza el cielo: la cámara lo sigue, el tiempo se frena y toda la ciudad se tiñe de naranja
## El meteorito, de cerca: en el espacio, con el cubo brillando dentro; cayendo hacia la Tierra; y entrando sobre la
## ciudad, visto desde detrás. Luego se le ve llegar desde la antena.
func _rueda_meteoro(run: SaltoRun) -> void:
	var pe := run.pelicula
	var lejos := [position + Vector3(0, 400, 0), position + Vector3(0, 900, -400)]
	pe.rueda("m1_meteoro", EscenaEspacio.planos(run, lejos), func() -> void:
		EscenaEspacio.fuera(run)
		run.destello(0.9, 0.7, 1.0)
		fase = 1
		_mt = 0.0
		_bola.visible = true
		for e: MeshInstance3D in _estela:
			e.scale = Vector3.ONE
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
	for i in _llamas.size():                                  # las llamas bailan, cada una a su aire
		var ll: MeshInstance3D = _llamas[i]
		var b2 := 0.75 + 0.25 * sin(_t * (9.0 + i * 1.7) + i * 2.1) + 0.12 * sin(_t * 23.0 + i)
		ll.scale = Vector3((0.9 if i % 2 else 1.3) * (0.85 + 0.15 * b2), (1.5 if i % 2 else 1.1) * b2, 1.0)
	for i in _chispas.size():                                 # los cables, a chispazos
		var ch: MeshInstance3D = _chispas[i]
		var fase_c := fposmod(_t * 0.9 + i * 0.37, 1.0)
		ch.visible = fase_c < 0.06 or (fase_c > 0.11 and fase_c < 0.14)
		ch.scale = Vector3.ONE * (0.6 + 0.8 * fposmod(_t * 31.0 + i, 1.0))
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
	# de policía: fuselaje redondeado azul oscuro con su franja, morro de cristal, patines, viga de cola con su deriva y su
	# rotor, la turbina encima, el foco bajo el morro y las luces de posición (la de arriba, a destellos)
	var chapa := StandardMaterial3D.new()
	chapa.albedo_color = Color(0.045, 0.06, 0.11)
	chapa.metallic = 0.55
	chapa.roughness = 0.32
	var franja := StandardMaterial3D.new()
	franja.albedo_color = Color(0.86, 0.88, 0.92)
	franja.metallic = 0.3
	franja.roughness = 0.4
	franja.emission_enabled = true
	franja.emission = Color(0.5, 0.52, 0.56)
	franja.emission_energy_multiplier = 0.35
	var cristal := StandardMaterial3D.new()
	cristal.albedo_color = Color(0.02, 0.035, 0.06)
	cristal.metallic = 0.9
	cristal.roughness = 0.06
	cristal.emission_enabled = true
	cristal.emission = Color(0.20, 0.42, 0.55)
	cristal.emission_energy_multiplier = 0.18                 # el resplandor de los instrumentos, dentro
	var hierro := StandardMaterial3D.new()
	hierro.albedo_color = Color(0.10, 0.10, 0.11)
	hierro.metallic = 0.7
	hierro.roughness = 0.45
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 28
	esfera.rings = 14
	var pieza := func(padre: Node3D, malla: Mesh, mat: Material, pos: Vector3, escala: Vector3, giro := Vector3.ZERO) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = malla
		m.material_override = mat
		m.position = pos
		m.scale = escala
		m.rotation = giro
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		padre.add_child(m)
		return m
	var tubo := CylinderMesh.new()
	tubo.top_radius = 1.0
	tubo.bottom_radius = 1.0
	tubo.height = 1.0
	tubo.radial_segments = 14
	var cono_m := CylinderMesh.new()
	cono_m.top_radius = 0.34
	cono_m.bottom_radius = 1.0
	cono_m.height = 1.0
	cono_m.radial_segments = 14
	var caja_m := BoxMesh.new()
	pieza.call(_heli, esfera, chapa, Vector3(0, 0, 0.2), Vector3(1.05, 1.0, 2.35))                               # la cabina
	pieza.call(_heli, esfera, cristal, Vector3(0, 0.08, -0.95), Vector3(0.98, 0.86, 1.45))                       # el morro, de cristal
	pieza.call(_heli, esfera, chapa, Vector3(0, 0.95, 0.6), Vector3(0.62, 0.42, 1.5))                            # la turbina
	pieza.call(_heli, caja_m, franja, Vector3(0, -0.12, 0.75), Vector3(2.13, 0.16, 2.6))                         # la franja
	pieza.call(_heli, cono_m, chapa, Vector3(0, 0.32, 4.35), Vector3(0.36, 4.7, 0.36), Vector3(-PI * 0.5, 0, 0))  # la viga de cola
	pieza.call(_heli, caja_m, chapa, Vector3(0, 1.05, 6.45), Vector3(0.10, 1.7, 0.85), Vector3(-0.45, 0, 0))     # la deriva
	pieza.call(_heli, caja_m, chapa, Vector3(0, 0.38, 6.1), Vector3(1.7, 0.07, 0.5))                             # el estabilizador
	for sx: float in [-1.0, 1.0]:
		pieza.call(_heli, tubo, hierro, Vector3(sx * 1.02, -1.28, 0.1), Vector3(0.055, 3.5, 0.055), Vector3(PI * 0.5, 0, 0))     # patines
		for sz: float in [-0.9, 1.1]:
			pieza.call(_heli, tubo, hierro, Vector3(sx * 0.86, -0.98, sz), Vector3(0.04, 0.7, 0.04), Vector3(0, 0, sx * 0.5))   # sus patas
	pieza.call(_heli, tubo, hierro, Vector3(0, 1.38, 0.5), Vector3(0.09, 0.5, 0.09))                             # el mástil
	var foco_m := StandardMaterial3D.new()
	foco_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foco_m.albedo_color = Color(1.0, 1.0, 0.96) * 3.0
	pieza.call(_heli, tubo, hierro, Vector3(0, -1.0, -1.55), Vector3(0.24, 0.34, 0.24), Vector3(0.5, 0, 0))      # el foco y su lente
	pieza.call(_heli, esfera, foco_m, Vector3(0, -1.14, -1.63), Vector3(0.20, 0.12, 0.20))
	for q: Array in [[1.06, Color(0.2, 1.0, 0.3)], [-1.06, Color(1.0, 0.15, 0.15)]]:                             # verde a estribor, roja a babor
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = (q[1] as Color) * 2.4
		pieza.call(_heli, esfera, lm, Vector3(float(q[0]), 0.05, 0.3), Vector3.ONE * 0.07)
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(1.0, 0.25, 0.2) * 4.0
	_estrobo = pieza.call(_heli, esfera, em, Vector3(0, 1.45, 3.2), Vector3.ONE * 0.10)
	# los rotores: girando no se ven las palas, se ve el disco
	var disco_m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
uniform float fase = 0.0;
void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float a = atan(q.y, q.x) + fase;
	float palas = pow(abs(cos(a * 2.0)), 6.0);
	float borde = smoothstep(1.0, 0.94, r) * smoothstep(0.04, 0.10, r);
	ALBEDO = vec3(0.06, 0.065, 0.08);
	ALPHA = borde * (0.12 + 0.42 * palas * smoothstep(0.1, 0.5, r));
}
"""
	disco_m.shader = sh
	var plano_m := PlaneMesh.new()
	plano_m.size = Vector2(1.0, 1.0)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.66, 0.5)
	_heli.add_child(_rotor)
	_disco = pieza.call(_rotor, plano_m, disco_m, Vector3.ZERO, Vector3(10.6, 1.0, 10.6))
	var cola_m: ShaderMaterial = disco_m.duplicate()
	_disco_cola = pieza.call(_heli, plano_m, cola_m, Vector3(0.14, 1.15, 6.75), Vector3(1.9, 1.0, 1.9), Vector3(0, 0, PI * 0.5))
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
	_charco = _mota(R_FOCO * 2.15, Color(0.92, 0.96, 1.0, 0.9))
	(_charco.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_charco.rotation.x = -PI * 0.5
	_charco.visible = false
	_luz_foco = SpotLight3D.new()
	_luz_foco.light_color = Color(0.86, 0.92, 1.0)
	_luz_foco.light_energy = 9.0
	_luz_foco.spot_range = 60.0
	_luz_foco.spot_angle = 22.0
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
			run.camara(position + Vector3(p.x + 0.9, p.y + 1.35, minf(p.z + 2.2, -138.9)), position + c.lerp(p + Vector3(0, 1.4, -8.0), 0.22 * u), lerpf(24.0, 66.0, u * u), 5.0, dt)   # de teleobjetivo a angular: se le ve venir
		if _llega <= 0.0:
			Engine.time_scale = 1.0
			if run != null:
				run.camara_fuera()
	_heli.position = c
	_heli.rotation.y = atan2(-(9.0 * 0.31 * cos(_t * 0.31)), 12.0 * 0.31 * sin(_t * 0.31)) + PI
	_heli.rotation.z = 0.12 * sin(_t * 0.31)
	(_disco.material_override as ShaderMaterial).set_shader_parameter("fase", _t * 21.0)
	(_disco_cola.material_override as ShaderMaterial).set_shader_parameter("fase", _t * 33.0)
	_estrobo.visible = fposmod(_t, 1.1) < 0.09                # la luz de arriba, a destellos
	foco = Vector3(4.6 * sin(_t * 0.85), -8.2, lerpf(ZONA[0], ZONA[1], 0.5 + 0.42 * sin(_t * 0.33)))
	# busca: si pasa cerca de alguien, se le va detrás un poco (no deja de barrer, pero se arrima)
	var hacia := Vector2(p.x - foco.x, p.z - foco.z)
	var tira := hacia.normalized() * minf(hacia.length(), 1.3) if hacia.length() < 7.5 and p.y < -6.0 else Vector2.ZERO
	_arrimo = _arrimo.lerp(tira, clampf(dt * 1.6, 0.0, 1.0))
	foco += Vector3(_arrimo.x, 0, _arrimo.y)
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
	# lo que la luz toca, lo ve: da igual en qué parte de la cubierta (con algo encima que tape el haz, no)
	var lejos_foco := Vector2(p.x - foco.x, p.z - foco.z).length()
	var dentro := lejos_foco < R_FOCO and absf(p.y - foco.y) < 3.0
	if dentro:
		var esp := run.player.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(position + de, position + p + Vector3.UP * 1.0, 1)
		q.exclude = [run.player.get_rid()]
		dentro = esp.intersect_ray(q).is_empty()
	_visto = _visto + dt if dentro else maxf(_visto - dt * 0.7, 0.0)
	if dentro:
		run.velo(clampf(_visto / VISTO, 0.0, 1.0) * 0.6, Color(1.0, 1.0, 1.0))
		run.hud.hint("¡Sal de la luz!")
		Settings.vibrate(20)
	elif lejos_foco < R_FOCO + 2.2 and absf(p.y - foco.y) < 3.0:
		run.hud.hint("El foco viene hacia aquí")
	if _visto > VISTO:
		_visto = 0.0
		run.hud.flash("OS HAN VISTO")
		run.caido()
