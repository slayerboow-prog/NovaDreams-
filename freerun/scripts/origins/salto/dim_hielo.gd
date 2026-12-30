class_name DimHielo
extends Dimension
## EL HIELO. Un río helado que baja entre paredes de glaciar, al pie de una estatua tan grande que tarda en pasar. Hay puertas
## enterradas hasta el dintel: solo se cruzan resbalando por debajo. Y la ladera entera viene detrás.

const Y0 := -3.9                         # donde se cae al llegar
const Y1 := -11.8                        # primer rellano
const Y2 := -20.3                        # segundo rellano
const SOL := Vector3(0.55, 0.20, -0.75)
const PUERTAS := [[-66.0, Y1], [-77.0, Y1], [-134.0, Y2]]
var frente := 40.0                        # por dónde va el alud (z)
var suelto := false
var _alud: Node3D
var _atras := 0.0                         # s que le quedan al plano mirando atrás
var _nieve: CPUParticles3D
var _r := RandomNumberGenerator.new()
var vida: VidaMundo

func levanta() -> void:
	titulo = "EL HIELO"
	meta = "Baja el río. Resbala bajo las puertas"
	suelo_de = "hielo"
	polvo = Color(0.85, 0.94, 1.0)
	suelo_brilla = true
	llegada = Vector3(0.0, Y0 + 9.0, -2.0)             # se llega cayendo del cielo…
	llegada_pie = Vector3(0.0, Y0 + 1.7, 9.0)          # …o corriendo, si el portal estaba de pie
	suelo = Y0
	salida = Vector3(0.0, Y2 + 2.8, -157.2)
	portal_escala = 2.0
	caida = Y2 - 12.0
	controles = [[Vector3(0, Y0 + 0.05, -3.0), Vector3.FORWARD], [Vector3(0, Y1 + 0.05, -60.0), Vector3.FORWARD], [Vector3(0, Y2 + 0.05, -126.0), Vector3.FORWARD]]
	_r.seed = 20270102
	o = DimObra.new(self)
	vida = VidaMundo.new()
	add_child(vida)
	vida.monta(20270103)
	# el río: rellano, cuesta, rellano, cuesta, rellano y el trampolín del final
	o.b(-7.0, Y0 - 2.0, -8.0, 7.0, Y0, 14.0, "hielo")
	_cuesta(-8.0, -58.0, Y0, Y1)
	o.b(-7.0, Y1 - 2.0, -84.0, 7.0, Y1, -58.0, "hielo")
	_cuesta(-84.0, -124.0, Y1, Y2)
	o.b(-7.0, Y2 - 2.0, -147.0, 7.0, Y2, -124.0, "hielo")
	_cuesta(-147.0, -153.0, Y2, Y2 + 1.25)
	o.b(-7.0, Y2 - 30.0, -153.0, 7.0, Y2 - 2.0, -124.0, "glaciar", false)
	# las paredes del glaciar: bloques rotos, cada uno a su altura, que no se pueden trepar
	var z := 16.0
	while z > -170.0:
		var sz := _suelo(z)
		for s: float in [-1.0, 1.0]:
			var an := _r.randf_range(6.0, 11.0)
			var al := _r.randf_range(9.0, 24.0)
			var la := _r.randf_range(8.0, 13.0)
			_pared(Vector3(s * (5.6 + an * 0.5 + _r.randf_range(0.0, 1.2)), sz - 4.0 + al * 0.5, z - la * 0.5), Vector3(an, al, la + 1.5))
			if _r.randf() < 0.6:                              # y detrás, más alto
				_pared(Vector3(s * (15.0 + _r.randf_range(0.0, 6.0)), sz + al * 0.7, z - la * 0.5), Vector3(14.0, al * 1.9, la + 4.0), false)
		z -= 9.5
	# témpanos sueltos en el cauce (se saltan o se rodean)
	for q in [[-2.6, -24.0, 1.3], [2.9, -38.0, 1.6], [-3.4, -50.0, 1.1], [3.2, -96.0, 1.4], [-2.2, -108.0, 1.7], [1.2, -117.0, 1.0]]:
		var sy := _suelo(q[1])
		o.roca(Vector3(q[0], sy + 0.42, q[1]), Vector3(q[2] * 1.5, 0.95, q[2] * 1.3), "glaciar", q[1], true, Color.WHITE, 6)
	for p: Array in PUERTAS:
		_puerta(p[0], p[1])
		# a cada lado de la puerta, un fuego frío que no se ha apagado en siglos, y los estandartes helados de los Titanes
		for sx: float in [-5.2, 5.2]:
			vida.brasero(o, Vector3(sx, float(p[1]), float(p[0]) + 2.6), Color(0.45, 0.85, 1.0), 1.2, "titan", "titan")
			vida.estandarte(Vector3(sx * 0.85, float(p[1]) + 6.2, float(p[0]) + 1.02), 3.8, 1.7, Color(0.10, 0.20, 0.42))
	vida.bandada(Vector3(64.0, 70.0, -78.0), 30.0, 10, Color(0.9, 0.95, 1.0), 2.0)      # aves blancas alrededor de la cabeza de la estatua
	vida.bandada(Vector3(-20.0, 16.0, -100.0), 18.0, 6, Color(0.9, 0.95, 1.0), 1.0)
	vida.motas(40, Color(0.75, 0.92, 1.0, 0.7), 0.045, Vector3(16, 8, 16), 0.15)          # escarcha que brilla en el aire
	_estatua()
	_lejos()
	tris = o.acaba()
	_nevada()
	_haz_alud()
	ambiente({"alto": Vector3(0.006, 0.020, 0.050), "medio": Vector3(0.030, 0.090, 0.150), "bajo": Vector3(0.22, 0.42, 0.52), "suelo": Vector3(0.10, 0.16, 0.22),
		"sol_a": SOL, "sol_a_c": Vector3(0.80, 0.92, 1.0), "sol_a_t": 0.034, "estrellas": 1.0, "nubes": 0.25, "nube_c": Vector3(0.40, 0.60, 0.70), "aurora": 1.0},
		Color(0.40, 0.62, 0.78), 0.70, Color(0.30, 0.48, 0.60), 0.0058)
	sol(SOL, Color(0.74, 0.88, 1.0), 1.35)
	sol(Vector3(-0.35, 0.55, 0.75), Color(0.35, 0.95, 0.75), 0.75)                    # lo que alumbra la aurora

## Altura del río en ese punto
func _suelo(z: float) -> float:
	if z > -8.0: return Y0
	if z > -58.0: return lerpf(Y0, Y1, (-8.0 - z) / 50.0)
	if z > -84.0: return Y1
	if z > -124.0: return lerpf(Y1, Y2, (-84.0 - z) / 40.0)
	return Y2

func _cuesta(z0: float, z1: float, y0: float, y1: float) -> void:
	var largo := absf(z1 - z0)
	var a := atan2(y1 - y0, largo)
	var bs := Basis(Vector3.RIGHT, a)
	var c := Vector3(0, (y0 + y1) * 0.5, (z0 + z1) * 0.5) + bs * Vector3.DOWN * 1.0
	o.caja(c, Vector3(14.0, 2.0, sqrt(largo * largo + (y1 - y0) * (y1 - y0)) + 0.05), "hielo", true, Color.WHITE, bs)

func _pared(c: Vector3, t: Vector3, choca := true) -> void:
	o.roca(c, t, "glaciar", c.z + c.x, false, Color.WHITE, 7)
	if choca:
		o.forma(c, CiudadObra._box(Vector3(t.x * 0.86, t.y, t.z)), Transform3D(Basis(), c), false)

## Puerta de los Titanes enterrada en el hielo: solo asoma el último metro. Se pasa resbalando.
func _puerta(z: float, y: float) -> void:
	var p := Color(0.95, 1.0, 1.08)
	for s: float in [-1.0, 1.0]:                                  # el muro, a los dos lados del vano, y las jambas
		o.b(s * 2.3, y, z - 0.9, s * 7.0, y + 6.4, z + 0.9, "titan", true, p)
		o.b(s * 2.3, y, z - 1.1, s * 3.0, y + 2.2, z + 1.1, "titan", true, p * 0.85)
	o.b(-2.3, y + 1.14, z - 0.9, 2.3, y + 6.4, z + 0.9, "titan", true, p)                      # el dintel, y todo lo que carga
	o.b(-2.9, y + 1.14, z - 1.15, 2.9, y + 2.0, z + 1.15, "titan", true, p * 0.82)
	o.b(-7.0, y + 6.4, z - 1.2, 7.0, y + 7.0, z + 1.2, "nieve", false)
	o.b(-2.0, y + 1.5, z + 1.16, 2.0, y + 1.62, z + 1.2, "signo", false, DimObra.brillo(Color(0.45, 0.85, 1.0), 1.4))
	for k in 9:                                                    # carámbanos del dintel
		var x := -2.6 + k * 0.65 + _r.randf_range(-0.15, 0.15)
		o.cil(Vector3(x, y + 1.14 + 0.5, z + 1.08), 0.02, _r.randf_range(0.5, 1.0), "hielo", false, Basis(), 6, 0.09)

## El coloso: enterrado hasta el pecho a la derecha del río, con un brazo tendido por encima
func _estatua() -> void:
	var p := Color(0.92, 0.98, 1.08)
	var c := Vector3(64.0, 0.0, -78.0)
	o.b(c.x - 26.0, -40.0, c.z - 16.0, c.x + 26.0, 36.0, c.z + 16.0, "titan", false, p)                       # pecho
	o.b(c.x - 34.0, 36.0, c.z - 17.0, c.x + 34.0, 54.0, c.z + 17.0, "titan", false, p)                        # hombros
	o.b(c.x - 7.0, 54.0, c.z - 7.0, c.x + 7.0, 62.0, c.z + 7.0, "titan", false, p * 0.9)                      # cuello
	o.b(c.x - 12.0, 62.0, c.z - 12.0, c.x + 12.0, 90.0, c.z + 11.0, "titan", false, p)                        # cabeza
	o.b(c.x - 13.5, 82.0, c.z - 13.0, c.x + 13.5, 96.0, c.z + 12.0, "titan", false, p * 0.85)                 # yelmo
	o.b(c.x - 2.0, 96.0, c.z - 13.0, c.x + 2.0, 106.0, c.z + 12.0, "titan", false, p * 0.8)                   # cresta
	for s: float in [-1.0, 1.0]:                                                                               # ojos: una raya de luz fría
		o.b(c.x - 12.06, 76.0, c.z + s * 5.5 - 3.0, c.x - 12.0, 77.4, c.z + s * 5.5 + 3.0, "signo", false, DimObra.brillo(Color(0.55, 0.90, 1.0), 2.4))
	# el brazo: sale del hombro, baja y cruza el río; la mano abierta queda encima del agua helada
	var h := Vector3(c.x - 30.0, 44.0, c.z - 10.0)
	var codo := Vector3(26.0, 22.0, -104.0)
	var mano := Vector3(-6.0, 8.0, -106.0)
	_miembro(h, codo, 9.0, p)
	_miembro(codo, mano, 7.5, p * 0.95)
	o.caja(mano + Vector3(-5.0, -1.0, 0.0), Vector3(13.0, 4.0, 11.0), "titan", false, p, Basis(Vector3.BACK, 0.25))
	for k in 4:
		o.caja(mano + Vector3(-13.0, -4.5 - (k % 2) * 1.2, -4.2 + k * 2.8), Vector3(2.4, 9.0, 2.2), "titan", false, p * 0.92, Basis(Vector3.BACK, 0.35 + k * 0.06))
	for q in [[c.x, 54.2, c.z, 66.0, 33.0], [c.x, 96.2, c.z, 26.0, 24.0], [mano.x - 5.0, mano.y + 1.6, mano.z, 12.0, 10.0]]:       # nieve encima
		o.b(q[0] - q[3] * 0.5, q[1] - 0.2, q[2] - q[4] * 0.5, q[0] + q[3] * 0.5, q[1] + 0.9, q[2] + q[4] * 0.5, "nieve", false)

func _miembro(a: Vector3, b2: Vector3, g: float, tono: Color) -> void:
	var d := b2 - a
	var y := d.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	o.caja((a + b2) * 0.5, Vector3(g, d.length() + g * 0.5, g * 1.15), "titan", false, tono, Basis(x, y, x.cross(y)))

func _lejos() -> void:
	for q in [[-150.0, -200.0, 120.0, 150.0], [190.0, -330.0, 170.0, 210.0], [-260.0, -420.0, 200.0, 260.0], [40.0, -480.0, 160.0, 300.0], [-90.0, 60.0, 90.0, 110.0], [150.0, 90.0, 100.0, 130.0]]:
		o.roca(Vector3(q[0], q[3] * 0.5 - 60.0, q[1]), Vector3(q[2], q[3], q[2] * 0.9), "glaciar", q[0], false, Color.WHITE, 5)
	for k in 5:                                                   # otras puertas, enteras, al fondo del valle
		var x := -40.0 + k * 22.0
		o.b(x - 6.0, -80.0, -300.0 - k * 6.0, x - 2.0, 10.0 + k * 6.0, -292.0 - k * 6.0, "titan", false, Color(0.9, 0.98, 1.08))
		o.b(x + 2.0, -80.0, -300.0 - k * 6.0, x + 6.0, 10.0 + k * 6.0, -292.0 - k * 6.0, "titan", false, Color(0.9, 0.98, 1.08))
		o.b(x - 7.0, 10.0 + k * 6.0, -301.0 - k * 6.0, x + 7.0, 16.0 + k * 6.0, -291.0 - k * 6.0, "titan", false, Color(0.9, 0.98, 1.08))

func _nevada() -> void:
	_nieve = CPUParticles3D.new()
	_nieve.amount = 220 if Settings.is_mobile() else 420
	_nieve.lifetime = 3.2
	_nieve.preprocess = 3.0
	_nieve.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_nieve.emission_box_extents = Vector3(14, 0.5, 18)
	_nieve.direction = Vector3(-0.5, -1, 0.3)
	_nieve.spread = 12.0
	_nieve.gravity = Vector3(-1.2, -2.6, 0.6)
	_nieve.initial_velocity_min = 1.5
	_nieve.initial_velocity_max = 3.5
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.9, 0.96, 1.0, 0.85)
	m.albedo_texture = DimObra.mota()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	_nieve.mesh = q
	_nieve.local_coords = false
	_nieve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_nieve)

## El alud: una pared de nieve que rueda cauce abajo
func _haz_alud() -> void:
	_alud = Node3D.new()
	add_child(_alud)
	var s := SphereMesh.new()
	s.radius = 1.0; s.height = 2.0; s.radial_segments = 14; s.rings = 7
	for i in 40:
		var m := MeshInstance3D.new()
		m.mesh = s
		m.material_override = DimObra.mat("nieve")
		# delante, bolas del tamaño de una casa; detrás y encima, las de la ladera entera: tapa el cielo
		var lejos := i >= 22
		var g := _r.randf_range(9.0, 22.0) if lejos else _r.randf_range(3.5, 8.0)
		m.scale = Vector3(g, g * _r.randf_range(0.7, 1.0), g)
		m.position = Vector3(_r.randf_range(-26.0, 26.0), _r.randf_range(6.0, 46.0), _r.randf_range(14.0, 46.0)) if lejos else Vector3(_r.randf_range(-9.0, 9.0), _r.randf_range(0.0, 9.0), _r.randf_range(0.0, 16.0))
		m.set_meta("p", m.position)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_alud.add_child(m)
	_alud.visible = false

func rehace() -> void:
	suelto = false
	_atras = 0.0
	frente = 40.0
	_alud.visible = false

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	vida.vive(dt, p)
	_nieve.position = Vector3(p.x, p.y + 9.0, p.z - 6.0)
	for q: Array in PUERTAS:
		if p.z < float(q[0]) + 16.0 and p.z > float(q[0]) + 3.0:
			run.hud.hint("Corre hacia el hueco: pasas resbalando por debajo")
	if not suelto:
		if p.z < -14.0:
			suelto = true
			frente = p.z + 46.0
			_alud.visible = true
			run.tiembla(1.0, 0.7)
			run.charla.di("s_alud")
			_atras = 2.1
		return
	# al soltarse la ladera, la cámara se pone delante y mira atrás un momento: se ve venir la montaña entera
	if _atras > 0.0:
		_atras -= dt / maxf(Engine.time_scale, 0.05)
		if _atras > 0.0 and run._at.is_empty() and run._pre.is_empty():
			run.camara(p + Vector3(1.6, 1.1, -6.5), p + Vector3(0.0, 5.5, 14.0), 66.0, 5.0, dt)
		else:
			_atras = 0.0
			run.camara_fuera()
	var d := frente - p.z
	frente -= dt * (11.0 if d > 34.0 else lerpf(2.8, 6.2, clampf((d - 6.0) / 20.0, 0.0, 1.0)))
	_alud.position = Vector3(0, _suelo(frente), frente)
	var t := Time.get_ticks_msec() * 0.001
	for m: Node3D in _alud.get_children():
		var b0: Vector3 = m.get_meta("p")
		m.position = b0 + Vector3(sin(t * 2.1 + b0.x), absf(sin(t * 3.0 + b0.z * 1.7)) * 1.6, sin(t * 2.6 + b0.y) * 1.2)
	if d < 22.0 and fmod(t, 1.4) < dt:
		run.tiembla(0.25, 0.8)
	if d < 2.0:
		run.caido()
