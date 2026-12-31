class_name DimCasa
extends Dimension
## EL PISO DE SEBASTIÁN, en el Eixample, segundos después de que el cubo estalle: la mesa volcada, los libros por el suelo, la
## lámpara todavía balanceándose y, donde estaba el frutero, un desgarro en el aire. Al final de la misión se vuelve aquí.

var vuelta := false                    # la segunda vez: ya no hay portal
var _lampara: Node3D
var _t := 0.0
var vida: VidaMundo
var _humo: Array = []
const CREMA := Color(0.86, 0.80, 0.68)

func levanta() -> void:
	titulo = "EL PISO DE SEBASTIÁN" if not vuelta else "OTRA VEZ EN CASA"
	meta = "Acércate al desgarro" if not vuelta else ""
	llegada = Vector3(0, 1.12, 1.2)
	suelo = 0.0
	salida = Vector3(0, 1.12, -2.4)
	portal_escala = 0.62
	portal_suelo = 1.12
	abre_a = 100.0
	caida = -3.0
	controles = [[Vector3(0.6, 0.05, 3.4), Vector3.FORWARD]]
	o = DimObra.new(self)
	vida = VidaMundo.new()
	add_child(vida)
	vida.monta(20270106)
	vida.motas(34, Color(1.0, 0.85, 0.65, 0.5), 0.022, Vector3(7, 3.2, 10), 0.04)          # polvo en suspensión, a la luz de la lámpara
	for sx: float in [-1.15, 1.15]:                                                         # las cortinas del balcón, movidas por el aire de la noche
		vida.estandarte(Vector3(sx, 2.45, 6.72), 2.3, 0.9, Color(0.92, 0.9, 0.84), 0.0)
	var r := RandomNumberGenerator.new(); r.seed = 7
	# caja del piso: salón pasante de 6,4 × 11 m y 3,1 de techo
	o.b(-3.2, -0.3, -5.0, 3.2, 0.0, 6.0, "baldosa")
	o.b(-3.2, 3.1, -5.0, 3.2, 3.3, 6.0, "pared", true, Color(0.92, 0.90, 0.84))
	o.b(-3.4, 0, -5.0, -3.2, 3.1, 6.0, "pared", true, CREMA)
	o.b(3.2, 0, -5.0, 3.4, 3.1, 6.0, "pared", true, Color(0.62, 0.70, 0.66))
	o.b(-3.2, 0, -5.2, 3.2, 3.1, -5.0, "pared", true, CREMA)
	for x: float in [-3.2, 1.3]:                            # la pared del balcón, con sus dos puertas
		o.b(x, 0, 6.0, x + 1.9, 3.1, 6.2, "pared", true, CREMA)
	o.b(-1.3, 2.5, 6.0, 1.3, 3.1, 6.2, "pared", true, CREMA)
	for k in 9:                                             # vigas y revoltones del techo
		o.b(-3.2, 2.94, -4.6 + k * 1.28, 3.2, 3.1, -4.42 + k * 1.28, "madera", false, Color(0.5, 0.42, 0.34))
	for z: float in [-5.0, 6.0]:                             # zócalo y moldura
		o.b(-3.2, 0, z - 0.03 * signf(z), 3.2, 0.14, z - 0.06 * signf(z), "pintada", false, Color(0.9, 0.88, 0.82))
	for x: float in [-3.2, 3.2]:
		o.b(x - 0.05 * signf(x), 0, -5.0, x - 0.02 * signf(x), 0.14, 6.0, "pintada", false, Color(0.9, 0.88, 0.82))
		o.b(x - 0.07 * signf(x), 2.78, -5.0, x, 2.9, 6.0, "pintada", false, Color(0.9, 0.88, 0.82))
	# balcón: puertas reventadas hacia fuera, barandilla de hierro y Barcelona de noche
	o.b(-1.3, -0.3, 6.2, 1.3, 0.0, 7.1, "losa")
	for x: float in [-1.25, 1.25]:
		o.caja(Vector3(x + 0.42 * signf(x), 1.25, 6.55), Vector3(0.05, 2.45, 0.86), "pintada", false, Color(0.20, 0.34, 0.30), Basis(Vector3.UP, 0.5 * signf(x)))
	for k in 14:
		o.barra(Vector3(-1.3 + k * 0.2, 0.0, 7.05), Vector3(-1.3 + k * 0.2, 1.0, 7.05), 0.012, "hierro", false)
	o.barra(Vector3(-1.3, 1.02, 7.05), Vector3(1.3, 1.02, 7.05), 0.025, "hierro", false)
	o.forma(Vector3(0, 0.6, 7.1), CiudadObra._box(Vector3(2.6, 1.2, 0.1)), Transform3D(Basis(), Vector3(0, 0.6, 7.1)))
	_ciudad(r)
	# lo que la onda expansiva ha dejado
	o.caja(Vector3(-2.0, 0.62, -2.9), Vector3(1.9, 0.07, 1.05), "madera", true, Color(0.62, 0.46, 0.34), Basis(Vector3.BACK, 1.25) * Basis(Vector3.UP, 0.3))     # la mesa, de canto contra la pared
	for q in [[-1.5, -1.9, 0.3], [-2.6, -3.6, -0.6]]:
		o.caja(Vector3(q[0], 0.4, q[1]), Vector3(0.06, 0.75, 0.06), "madera", false, Color(0.5, 0.36, 0.26), Basis(Vector3.RIGHT, q[2]))
	_silla(Vector3(2.2, 0, -3.6), 1.4, true); _silla(Vector3(-0.9, 0, 0.4), -0.6, true); _silla(Vector3(2.5, 0, 0.9), 0.2, false)
	# estantería vencida contra la pared, y los libros por el suelo
	o.caja(Vector3(2.75, 1.05, -1.2), Vector3(0.36, 2.1, 1.9), "madera", true, Color(0.42, 0.30, 0.22), Basis(Vector3.BACK, 0.22))
	for k in 4:
		o.caja(Vector3(2.62 - k * 0.022, 0.3 + k * 0.5, -1.2), Vector3(0.40, 0.03, 1.84), "madera", false, Color(0.5, 0.36, 0.26), Basis(Vector3.BACK, 0.22))
	for k in 46:
		var c := Color.from_hsv(r.randf(), r.randf_range(0.25, 0.7), r.randf_range(0.3, 0.8))
		var p := Vector3(r.randf_range(-0.6, 2.6), 0.03 + r.randf() * 0.05, r.randf_range(-3.6, 1.8))
		if absf(p.x) < 0.9 and p.z < -1.4: p.x += 1.4
		o.caja(p, Vector3(0.15, r.randf_range(0.025, 0.06), 0.22), "pintada", false, c, Basis(Vector3.UP, r.randf() * TAU))
	for k in 60:                                            # apuntes: cuatro días de papeles
		var p := Vector3(r.randf_range(-3.0, 3.0), 0.006 + k * 0.0004, r.randf_range(-4.6, 5.4))
		o.caja(p, Vector3(0.21, 0.002, 0.297), "luz", false, DimObra.brillo(Color(0.80, 0.78, 0.72), 0.28), Basis(Vector3.UP, r.randf() * TAU))
	# la pared de Sebastián: dibujos, hilos y fotos
	for k in 22:
		var p := Vector3(-3.19, r.randf_range(0.9, 2.4), r.randf_range(-4.4, 1.2))
		o.caja(p, Vector3(0.004, r.randf_range(0.18, 0.4), r.randf_range(0.15, 0.32)), "luz", false, DimObra.brillo(Color(0.78, 0.74, 0.62), 0.22), Basis(Vector3.RIGHT, r.randf_range(-0.15, 0.15)))
	for k in 9:
		var a := Vector3(-3.185, r.randf_range(1.0, 2.3), r.randf_range(-4.2, 1.0)); var b2 := Vector3(-3.185, r.randf_range(1.0, 2.3), r.randf_range(-4.2, 1.0))
		o.barra(a, b2, 0.004, "luz", false)
	# sofá, alfombra, tele rajada y plantas
	o.b(0.9, 0.0, 3.0, 2.9, 0.42, 3.95, "tela", true, Color(0.20, 0.30, 0.36))
	o.b(0.9, 0.42, 3.75, 2.9, 0.85, 3.95, "tela", true, Color(0.18, 0.27, 0.33))
	for x: float in [0.9, 2.72]:
		o.b(x, 0.42, 3.0, x + 0.18, 0.62, 3.75, "tela", false, Color(0.18, 0.27, 0.33))
	o.caja(Vector3(1.5, 0.5, 3.3), Vector3(0.45, 0.12, 0.42), "tela", false, Color(0.70, 0.42, 0.16), Basis(Vector3.BACK, 0.3))
	o.b(-1.6, 0.0, 1.6, 1.4, 0.012, 4.2, "tela", false, Color(0.42, 0.16, 0.14))
	o.b(-3.19, 1.1, 2.6, -3.14, 1.95, 4.1, "hierro", false)
	o.b(-3.135, 1.14, 2.64, -3.13, 1.91, 4.06, "luz", false, DimObra.brillo(Color(0.10, 0.12, 0.20), 0.2))
	o.b(-3.0, 0.0, 2.5, -2.55, 0.5, 4.2, "madera", true, Color(0.36, 0.27, 0.2))
	for q in [[-2.7, 5.4], [2.7, 5.2]]:
		o.cil(Vector3(q[0], 0.22, q[1]), 0.2, 0.44, "piedra", true, Basis(), 12, 0.26, Color(0.7, 0.42, 0.3))
		for k in 7:
			var a := TAU * k / 7.0
			o.caja(Vector3(q[0] + cos(a) * 0.16, 0.85, q[1] + sin(a) * 0.16), Vector3(0.05, 0.9, 0.14), "pintada", false, Color(0.10, 0.30, 0.14), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.35))
	# platos rotos, la taza que rueda y el frutero boca abajo
	for k in 16:
		o.caja(Vector3(r.randf_range(-1.6, 1.6), 0.012, r.randf_range(-3.4, -0.6)), Vector3(r.randf_range(0.05, 0.14), 0.012, r.randf_range(0.04, 0.1)), "luz", false, DimObra.brillo(Color(0.85, 0.86, 0.9), 0.3), Basis(Vector3.UP, r.randf() * TAU))
	o.cil(Vector3(1.1, 0.07, -1.0), 0.16, 0.12, "madera", false, Basis(Vector3.RIGHT, PI), 14, 0.09, Color(0.5, 0.36, 0.24))
	# grietas de la pared del fondo: por ellas asoma el ladrillo
	for k in 5:
		o.caja(Vector3(-1.6 + k * 0.8, 1.4 + r.randf_range(-0.5, 0.6), -4.99), Vector3(r.randf_range(0.3, 0.7), r.randf_range(0.5, 1.1), 0.02), "ladrillo", false, Color.WHITE, Basis(Vector3.BACK, r.randf_range(-0.6, 0.6)))
	tris = o.acaba()
	# la lámpara del techo, todavía moviéndose
	_lampara = Node3D.new()
	_lampara.position = Vector3(0.3, 3.05, 0.9)
	add_child(_lampara)
	var k2 := DimObra.new(_lampara)
	k2.barra(Vector3.ZERO, Vector3(0, -0.8, 0), 0.008, "hierro", false)
	k2.cil(Vector3(0, -0.92, 0), 0.26, 0.24, "tela", false, Basis(), 16, 0.12, Color(0.8, 0.7, 0.5))
	k2.cil(Vector3(0, -1.0, 0), 0.05, 0.08, "luz", false, Basis(), 8, 0.05, DimObra.brillo(Color(1.0, 0.75, 0.45), 2.0))
	k2.acaba()
	var bombilla := luz(Vector3(0, -1.05, 0), Color(1.0, 0.72, 0.42), 1.9, 9.0)
	remove_child(bombilla); _lampara.add_child(bombilla)
	luz(Vector3(0, 1.6, 6.6), Color(0.45, 0.60, 1.0), 0.9, 7.0)                       # la noche entra por el balcón
	if vuelta:                                                                       # el cubo, por fin quieto
		var cu := DimObra.new(self)
		cu.caja(Vector3(0, 0.09, -2.4), Vector3.ONE * 0.18, "basalto", false, Color(0.9, 0.9, 1.0), Basis(Vector3.UP, 0.5))
		cu.caja(Vector3(0, 0.09, -2.4), Vector3(0.186, 0.02, 0.186), "signo", false, DimObra.brillo(Color(0.55, 0.30, 1.0), 1.6), Basis(Vector3.UP, 0.5))
		cu.acaba()
		luz(Vector3(0, 0.5, -2.4), Color(0.55, 0.30, 1.0), 1.2, 4.0)
		# el café de antes de irse, en un taburete que ha quedado en pie: todavía echa humo
		var kf := DimObra.new(self)
		kf.b(0.62, 0.0, -1.62, 1.06, 0.46, -1.18, "madera", true, Color(0.5, 0.36, 0.26))
		kf.cil(Vector3(0.84, 0.53, -1.40), 0.07, 0.14, "luz", false, Basis(), 14, 0.06, DimObra.brillo(Color(0.92, 0.90, 0.86), 0.35))
		kf.cil(Vector3(0.84, 0.598, -1.40), 0.058, 0.006, "luz", false, Basis(), 14, 0.058, DimObra.brillo(Color(0.16, 0.08, 0.04), 0.2))
		kf.caja(Vector3(0.93, 0.53, -1.40), Vector3(0.05, 0.08, 0.02), "luz", false, DimObra.brillo(Color(0.92, 0.90, 0.86), 0.35))
		kf.acaba()
		luz(Vector3(0.84, 1.0, -1.1), Color(1.0, 0.82, 0.6), 0.9, 2.6)
		var mh := StandardMaterial3D.new()
		mh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mh.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mh.albedo_texture = _mota_humo()
		mh.vertex_color_use_as_albedo = true
		for i in 7:
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new(); qm.size = Vector2(0.22, 0.22)
			q.mesh = qm
			q.material_override = mh.duplicate()
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q)
			_humo.append(q)
	ambiente({"alto": Vector3(0.010, 0.014, 0.040), "medio": Vector3(0.05, 0.05, 0.11), "bajo": Vector3(0.30, 0.16, 0.10), "suelo": Vector3(0.02, 0.02, 0.03),
		"sol_a": Vector3(-0.5, 0.5, 1.0), "sol_a_c": Vector3(0.8, 0.85, 1.0), "sol_a_t": 0.022, "estrellas": 0.5, "nubes": 0.6, "nube_c": Vector3(0.30, 0.22, 0.22)},
		Color(0.42, 0.44, 0.62), 0.55, Color(0.10, 0.09, 0.14), 0.002)

func _silla(p: Vector3, giro: float, tumbada: bool) -> void:
	var b2 := Basis(Vector3.UP, giro) * (Basis(Vector3.BACK, PI * 0.5) if tumbada else Basis())
	var c := p + Vector3.UP * (0.24 if tumbada else 0.0)
	var m := Color(0.46, 0.33, 0.24)
	o.caja(c + b2 * Vector3(0, 0.45, 0), Vector3(0.42, 0.04, 0.42), "madera", not tumbada, m, b2)
	o.caja(c + b2 * Vector3(0, 0.72, -0.2), Vector3(0.42, 0.5, 0.035), "madera", false, m, b2)
	for q in [[-0.18, -0.18], [0.18, -0.18], [-0.18, 0.18], [0.18, 0.18]]:
		o.caja(c + b2 * Vector3(q[0], 0.22, q[1]), Vector3(0.04, 0.44, 0.04), "madera", false, m, b2)

## Lo que se ve desde el balcón: las azoteas de enfrente, torres lejanas y luces
func _ciudad(r: RandomNumberGenerator) -> void:
	for k in 26:
		var x := -70.0 + k * 5.6 + r.randf_range(-1.0, 1.0)
		var z := r.randf_range(20.0, 26.0) + absf(x) * 0.12
		var h := r.randf_range(-3.0, 7.0)
		o.b(x, -22.0, z, x + 5.2, h, z + 12.0, "basalto", false, Color(0.5, 0.48, 0.5))
		for i in 12:
			if r.randf() < 0.42:
				var c := Color(1.0, 0.72, 0.38) if r.randf() < 0.8 else Color(0.5, 0.75, 1.0)
				o.b(x + 0.5 + (i % 4) * 1.15, h - 1.6 - (i / 4) * 2.3, z - 0.03, x + 1.15 + (i % 4) * 1.15, h - 0.6 - (i / 4) * 2.3, z, "luz", false, DimObra.brillo(c, r.randf_range(0.35, 0.9)))
	for k in 40:                                             # la ciudad lejos: torres y un monte con luces
		var x := r.randf_range(-260.0, 260.0); var z := r.randf_range(90.0, 240.0)
		var h := r.randf_range(2.0, 22.0) + (34.0 if k % 13 == 0 else 0.0)
		o.b(x, -30.0, z, x + r.randf_range(8.0, 16.0), h, z + 10.0, "basalto", false, Color(0.4, 0.4, 0.46))
		for i in 7:
			o.b(x + r.randf_range(0.5, 7.0), h - r.randf_range(1.0, 14.0), z - 0.1, x + r.randf_range(0.5, 7.0) + 0.9, h - r.randf_range(1.0, 14.0) + 0.7, z, "luz", false, DimObra.brillo(Color(1.0, 0.70, 0.40), r.randf_range(0.3, 0.8)))
	for k in 90:
		var a := r.randf_range(-1.0, 1.0)
		o.b(a * 300.0, 6.0 + (1.0 - a * a) * 26.0 * r.randf(), 300.0, a * 300.0 + 0.7, 6.6 + (1.0 - a * a) * 26.0 * r.randf(), 300.3, "luz", false, DimObra.brillo(Color(1.0, 0.8, 0.55), 0.7))

var _rodada := false
var _pie_t := 0.0
func vive(dt: float, _p: Vector3, _run: SaltoRun) -> void:
	_t += dt
	if not _rodada and _run != null and not _run.abriendo and _run._at.is_empty() and _run._pre.is_empty() and _run.player.state == PlayerController.State.GROUND:
		_pie_t += dt
		if _pie_t > 0.5:
			_rodada = true
			var pe := _run.pelicula
			var w := position + salida
			var suelo := position + Vector3(0, llegada.y, 0)
			if _run.cruces == 0:
				# el comedor patas arriba: travelling hacia el desgarro, la conversación, y los dos de espaldas ante él
				pe.rueda("s1_portal", [
					{"dura": 5.0, "mm": [24.0, 32.0], "mano": 0.01, "de": [suelo + Vector3(2.3, 1.5, 4.4), w + Vector3(0, 0.25, 0)], "a": [suelo + Vector3(0.9, 1.35, 1.7), w + Vector3(0, 0.3, 0)]},
					{"cobertura": "s_casa"},
					pe.espaldas(3.2, 28.0, 0.3, 2.2, 6.0, 1.2)])
			else:
				# otra vez en casa: los dos de frente, lo que se dicen, y la cámara que se retira y los deja en su comedor
				pe.rueda("s3_vuelta", [
					pe.dos(3.4, 35.0, 1.0, 3.0, 0.4),
					{"cobertura": "s_vuelta"},
					{"dura": 5.0, "mm": [32.0, 22.0], "de": func() -> Array: return [pe.medio() + pe.frente() * 2.4 + Vector3.UP * 1.4, pe.medio() + Vector3.UP * 1.25], "a": func() -> Array: return [suelo + Vector3(2.4, 2.0, 4.6), pe.medio() + Vector3.UP * 1.0]}])
	vida.vive(dt, _p)
	for i in _humo.size():                                   # el humo del café: sube ondeando, se abre y se pierde
		var u := fposmod(_t * 0.32 + i / float(_humo.size()), 1.0)
		var q: MeshInstance3D = _humo[i]
		q.position = Vector3(0.84 + sin(u * 5.0 + i * 1.7) * 0.05 * u, 0.62 + u * 0.75, -1.40 + cos(u * 4.0 + i) * 0.04 * u)
		q.scale = Vector3.ONE * (0.5 + u * 1.9)
		(q.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.97, 0.92, 0.42 * sin(u * PI) * (1.0 - u * 0.4))
	_lampara.rotation = Vector3(sin(_t * 1.9) * 0.34, 0, cos(_t * 1.45) * 0.22) * exp(-_t * 0.07)

## Una mota blanda (blanca en el centro, nada en el borde) para el humo
static func _mota_humo() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64; t.height = 64
	return t
