class_name DimEntre
extends Dimension
## EL ENTRE. Lo que hay entre un mundo y el siguiente: no hay suelo. Se cae entre supernovas, esquirlas y trozos de otros mundos,
## pasando por aros de cristal, y al fondo espera el portal tumbado: se cae dentro y se entra al mundo siguiente desde el cielo.
## En el aire se pueden hacer los trucos de siempre; el atleta deja dos estelas y chispas, y cada truco clavado estalla en oro.

const FONDO := 170.0                    # metros de caída hasta el portal
const EJE := Vector2(0.0, -12.0)        # por dónde baja el eje (x, z)
## Aros de cristal: [metros de caída, centro (x, z)]. Van a un lado y a otro: hay que buscarlos
const AROS := [[36.0, Vector2(-5.5, -10.0)], [70.0, Vector2(5.0, -15.5)], [104.0, Vector2(-4.5, -8.5)], [136.0, Vector2(1.5, -12.5)]]
const R_ARO := 3.7
const NOVAS := [56.0, 122.0]
const V_CAE := 21.0                     # no se cae más deprisa que esto: aquí el aire sostiene
const V_ENTRA := 9.0                    # y el portal frena
const DURA := 0.55                      # segundos que vive la estela
var variante := 0                       # cada caída es distinta: otro color, otras estrellas
var _aro := 0
var _nova := 0
var _nova_t := -1.0
var _r := RandomNumberGenerator.new()
var _estela: ImmediateMesh
var _rastro := [[], []]
var _oro := 0.0
var _chispas: CPUParticles3D
var _estallido: CPUParticles3D
var _zumba: AudioStreamPlayer
var _viento: AudioStreamPlayer
var _cayendo := false
var golpes := 0                          # veces que se ha chocado en esta caída
var cogidos := 0                         # Precursores cogidos en esta caída
var _pel: Array = []                     # lo que hay que esquivar: {tipo, n, c, r, vivo, …}
var _inmune := 0.0
var _rayos: ImmediateMesh
var _rotura: CPUParticles3D
var _limpia := false
var _picado := 0.0                       # mando adelante/atrás, suavizado: de cabeza o en estrella
var _ladeo := 0.0

func levanta() -> void:
	titulo = "EL ENTRE"
	meta = "Planea con el mando: esquiva, coge Precursores, cae en el portal"
	salida = Vector3(EJE.x, -FONDO, EJE.y)
	portal_escala = 3.0
	portal_giro = Basis(Vector3.RIGHT, -PI * 0.5)
	abre_a = 150.0
	caida = -FONDO - 30.0
	controles = [[Vector3(0, 0.3, -0.6), Vector3.FORWARD]]
	_r.seed = 20270103 + variante * 77
	o = DimObra.new(self)
	_decorado(-FONDO - 40.0, 24.0, 11.0)
	# aros de cristal: por dentro se pasa
	for k in AROS.size():
		var n := 22
		var ce: Vector2 = AROS[k][1]
		for j in n:
			var a := TAU * j / n
			var p := Vector3(ce.x + cos(a) * R_ARO, -float(AROS[k][0]), ce.y + sin(a) * R_ARO)
			var bs := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, _r.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _r.randf_range(-0.4, 0.4))
			o.caja(p, Vector3(0.45, _r.randf_range(0.6, 1.7), 0.04), "signo", false, DimObra.brillo([Color(0.35, 0.80, 1.0), Color(0.75, 0.45, 1.0), Color(1.0, 0.60, 0.85), Color(1.0, 0.85, 0.45)][k], 1.5), bs)
	tris = o.acaba()
	_haz_peligros()
	_haz_estela()
	_haz_chispas()
	_haz_sonido()
	ambiente({"ruido": load(DimObra.RUIDO), "celdas": load("res://assets/historia/cosmos/ruido.png"), "tinte": [Vector3(1.0, 1.0, 1.0), Vector3(0.45, 1.15, 0.95)][variante], "gira": variante * 2.1},
		[Color(0.50, 0.38, 0.95), Color(0.25, 0.75, 0.80)][variante], 0.75, Color(0.20, 0.08, 0.40), 0.0012, "vacio")
	sol(Vector3(0.2, -1.0, 0.15), Color(0.75, 0.50, 1.0), 1.5)                  # la garganta alumbra desde abajo
	sol(Vector3(-0.5, 0.6, 0.6), Color(0.35, 0.80, 1.0), 0.9)
	sol(Vector3(0.8, 0.1, -0.6), Color(1.0, 0.55, 0.30), 0.6)

## Rayas de luz (quietas: es el atleta quien pasa entre ellas), esquirlas y trozos de otros mundos a la deriva
func _decorado(y0: float, y1: float, cerca: float, eje := EJE) -> void:
	for i in 300:
		var a := _r.randf() * TAU
		var d := _r.randf_range(cerca, 46.0)
		var y := _r.randf_range(y0, y1)
		var l := _r.randf_range(5.0, 22.0)
		var c: Color = [Color(0.55, 0.35, 1.0), Color(0.30, 0.75, 1.0), Color(1.0, 0.55, 0.85), Color(0.9, 0.9, 1.0)][i % 4]
		o.caja(Vector3(eje.x + cos(a) * d, y, eje.y + sin(a) * d), Vector3(0.035, l, 0.035), "luz", false, DimObra.brillo(c, _r.randf_range(0.5, 1.6)))
	# esquirlas de cristal girando despacio (aquí, quietas y torcidas)
	for i in 150:
		var a := _r.randf() * TAU
		var d := _r.randf_range(cerca, 30.0)
		var p := Vector3(eje.x + cos(a) * d, _r.randf_range(y0, y1), eje.y + sin(a) * d)
		var g := _r.randf_range(0.15, 0.9)
		var bs := Basis.from_euler(Vector3(_r.randf() * TAU, _r.randf() * TAU, _r.randf() * TAU))
		o.caja(p, Vector3(g * 0.5, g * 2.2, 0.02), "luz", false, DimObra.brillo(Color(0.45, 0.40, 1.0), _r.randf_range(0.25, 0.8)), bs)
	# trozos de otros mundos, a la deriva: tambores de columna, sillares, témpanos
	for i in 34:
		var a := _r.randf() * TAU
		var d := _r.randf_range(cerca + 3.0, 44.0)
		var p := Vector3(eje.x + cos(a) * d, _r.randf_range(y0, y1), eje.y + sin(a) * d)
		var bs := Basis.from_euler(Vector3(_r.randf() * TAU, _r.randf() * TAU, _r.randf() * TAU))
		var g := _r.randf_range(0.8, 1.0) * (1.0 + d * 0.035)
		match i % 4:
			0: o.cil(p, 2.2 * g, 4.4 * g, "piedra", false, bs, 16, 2.1 * g, Color(1.0, 0.95, 0.88))
			1: o.caja(p, Vector3(3.0, 1.6, 5.0) * g, "sillar", false, Color.WHITE, bs)
			2: o.roca(p, Vector3(5.0, 4.0, 4.5) * g, "glaciar", i, false, Color.WHITE, 3)
			3: o.caja(p, Vector3(6.0, 0.5, 4.0) * g, "losa", false, Color.WHITE, bs)

func pisado(_si: bool) -> void:
	pass                                   # aquí nada da sombra

# ------------------------------------------------------------------ estelas, chispas y sonido

func _haz_estela() -> void:
	_estela = ImmediateMesh.new()
	var m := MeshInstance3D.new()
	m.mesh = _estela
	m.top_level = true
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16000.0
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.disable_fog = true
	m.material_override = mt
	add_child(m)

func _mota(color: Color, tam: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	m.albedo_texture = DimObra.mota()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	q.material = m
	return q

func _haz_chispas() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(0.5, 0.3, 1.0, 0.0))
	_chispas = CPUParticles3D.new()
	_chispas.amount = 48 if Settings.is_mobile() else 90
	_chispas.lifetime = 0.8
	_chispas.local_coords = false
	_chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_chispas.emission_sphere_radius = 0.35
	_chispas.direction = Vector3.UP
	_chispas.spread = 40.0
	_chispas.gravity = Vector3.ZERO
	_chispas.initial_velocity_min = 0.5
	_chispas.initial_velocity_max = 3.0
	_chispas.scale_amount_min = 0.5
	_chispas.scale_amount_max = 1.4
	_chispas.color_ramp = g
	_chispas.mesh = _mota(Color(0.6, 0.85, 1.0), 0.07)
	_chispas.emitting = false
	_chispas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_chispas)
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1)); g2.set_color(1, Color(1.0, 0.45, 0.1, 0.0))
	_estallido = CPUParticles3D.new()
	_estallido.amount = 70
	_estallido.lifetime = 0.9
	_estallido.one_shot = true
	_estallido.explosiveness = 1.0
	_estallido.local_coords = false
	_estallido.direction = Vector3.UP
	_estallido.spread = 180.0
	_estallido.gravity = Vector3.ZERO
	_estallido.initial_velocity_min = 3.0
	_estallido.initial_velocity_max = 9.0
	_estallido.damping_min = 4.0
	_estallido.damping_max = 7.0
	_estallido.color_ramp = g2
	_estallido.mesh = _mota(Color(1.0, 0.82, 0.35), 0.11)
	_estallido.emitting = false
	_estallido.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_estallido)

## Dos bucles hechos aquí mismo: un zumbido grave que late y el viento de caer
func _bucle(seg: float, f: Callable) -> AudioStreamWAV:
	var hz := 22050
	var n := int(seg * hz)
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		d.encode_s16(i * 2, int(clampf(float(f.call(float(i) / hz, i)), -1.0, 1.0) * 28000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = hz
	w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w

func _haz_sonido() -> void:
	# todas las frecuencias caben un número entero de veces en 4 s: el bucle no chasca
	_zumba = AudioStreamPlayer.new()
	_zumba.stream = _bucle(4.0, func(t: float, _i: int) -> float:
		var late := 0.6 + 0.4 * sin(TAU * 0.5 * t)
		return (sin(TAU * 55.0 * t) * 0.34 + sin(TAU * 82.5 * t) * 0.22 * late + sin(TAU * 110.25 * t) * 0.14 + sin(TAU * 164.75 * t) * 0.08 * (1.0 - late) + sin(TAU * 220.5 * t + sin(TAU * 0.25 * t) * 2.0) * 0.05))
	_zumba.bus = "Master"
	_zumba.volume_db = -60.0
	add_child(_zumba)
	var lp := [0.0, 0.0]
	var semilla := RandomNumberGenerator.new(); semilla.seed = 7
	var crudo := PackedFloat32Array(); crudo.resize(44100)
	for i in 44100:
		lp[0] += (semilla.randf_range(-1.0, 1.0) - lp[0]) * 0.12
		lp[1] += (lp[0] - lp[1]) * 0.25
		crudo[i] = lp[1]
	_viento = AudioStreamPlayer.new()
	_viento.stream = _bucle(2.0, func(_t: float, i: int) -> float:
		var k := clampf(float(i) / 4000.0, 0.0, 1.0)                      # el principio se funde con el final
		return (crudo[i] * k + crudo[(i + 22050) % 44100] * (1.0 - k)) * 2.6)
	_viento.bus = "Master"
	_viento.volume_db = -60.0
	add_child(_viento)

# ------------------------------------------------------------------ la caída

func rehace() -> void:
	_aro = 0
	golpes = 0
	_limpia = false
	for q: Dictionary in _pel:
		if String(q.tipo) == "precursor":
			continue
		q.vivo = true
		if q.has("n"):
			(q.n as Node3D).visible = true
	_nova = 0
	_rastro = [[], []]
	_estela.clear_surfaces()

func truco(_nombre: String, _calidad: float) -> void:
	if not _cayendo:
		return
	_oro = 1.0
	_estallido.restart()
	_estallido.emitting = true

## Por dónde baja el camino bueno: de la entrada al primer aro, de aro en aro y del último al portal. [metros de caída, (x, z)]
func _camino() -> Array:
	var c := [[0.0, Vector2(0.0, -1.5)]]
	c.append_array(AROS)
	c.append([FONDO, EJE])
	return c

## Dónde está el camino bueno a esa profundidad
func camino_en(prof: float) -> Vector2:
	var c := _camino()
	for i in c.size() - 1:
		if prof <= float(c[i + 1][0]):
			return (c[i][1] as Vector2).lerp(c[i + 1][1], clampf((prof - float(c[i][0])) / (float(c[i + 1][0]) - float(c[i][0])), 0.0, 1.0))
	return EJE

func piloto(p: Vector3) -> Vector2:
	return camino_en(-p.y + 5.0)

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	var pl: PlayerController = run.player
	var prof := -p.y
	_cayendo = prof > 1.5 and pl.state != PlayerController.State.GROUND
	_suena(dt, clampf(-pl.velocity.y / V_CAE, 0.0, 1.0))
	_inmune = maxf(_inmune - dt, 0.0)
	if prof > 1.0:
		# el aire sostiene: se cae deprisa pero no a plomo, y cerca del portal frena
		# la postura manda: de cabeza (mando adelante) se cae más deprisa; abierto en estrella (mando atrás), se frena
		var mm: Vector2 = pl.intent.move
		_picado = lerpf(_picado, mm.y, 1.0 - exp(-5.0 * dt))
		_ladeo = lerpf(_ladeo, mm.x, 1.0 - exp(-6.0 * dt))
		var cae := V_CAE + (6.5 * _picado if _picado > 0.0 else 8.5 * _picado)
		var tope := lerpf(cae, V_ENTRA, smoothstep(FONDO - 50.0, FONDO - 6.0, prof))
		if pl.velocity.y > -tope + 0.5 and pl.velocity.y < -6.0:
			pl.velocity.y = move_toward(pl.velocity.y, -tope, 14.0 * dt)      # y al cerrarse otra vez, vuelve a coger velocidad
		if pl.velocity.y < -tope:
			pl.velocity.y = move_toward(pl.velocity.y, -tope, 46.0 * dt)
		# se planea con el mando, como un paracaidista; el eje solo tira al final, para que al portal se llegue
		var vh := Vector2(pl.velocity.x, pl.velocity.z)
		var m: Vector2 = pl.intent.move
		vh += Vector2(m.x, -m.y) * 17.0 * dt
		vh -= vh * 1.15 * dt
		var al_eje := EJE - Vector2(p.x, p.z)
		var k := smoothstep(FONDO - 34.0, FONDO - 8.0, prof) * 3.4 + smoothstep(16.0, 24.0, al_eje.length()) * 2.0
		vh += (al_eje * k * 1.6 - vh * k * 0.9) * dt
		pl.velocity.x = vh.x
		pl.velocity.z = vh.y
		if prof > FONDO - 10.0:
			if pl.air_kind == "dive":                 # se endereza para el mortal de entrada
				pl.air_kind = "fall"
				pl.dive_pitch = 0.0
				pl.roll_on_land = false
			run.pre_entrada(dt)                    # un segundo antes del portal: mortal y cámara de película, solos
		else:
			# cae de pecho, tumbado en el aire, con la plancha que ya sabe hacer el atleta (entre truco y truco vuelve a ella)
			if pl.state == PlayerController.State.AIR and not pl.tricks.active and prof > 2.5:
				pl.air_kind = "dive"
				pl.dive_up = false
				pl.dive_pitch = 1.42 + (0.36 * _picado if _picado > 0.0 else 0.32 * _picado)      # cabeza abajo al picar, pecho arriba al frenar
				pl.dive_twist = -_ladeo * 0.6                                                     # y se ladea hacia donde va
			# la cámara, encima y algo detrás, mirando hacia donde se cae: se ve lo que viene
			var c := pl.global_position
			run.camara(c + Vector3(0.0, 3.9 - _picado * 0.5, 2.7), c + Vector3(vh.x * 0.2, -9.0, vh.y * 0.2 - 2.4), 72.0 + 7.0 * maxf(_picado, 0.0), 9.0, dt, -_ladeo * 0.12)
	if _aro < AROS.size() and prof > float(AROS[_aro][0]):
		if Vector2(p.x, p.z).distance_to(AROS[_aro][1]) < R_ARO:
			run._sfx("chime", 0.9, 0.8 + _aro * 0.18)
			run.destello(0.35, 0.3)
			run.hud.flash("¡POR EL ARO!")
			_oro = maxf(_oro, 0.8)
			_estallido.restart(); _estallido.emitting = true
		_aro += 1
	if _nova < NOVAS.size() and prof > NOVAS[_nova]:
		_estalla(run)
	_arde(dt)
	_peligros(dt, p, run)
	if not _limpia and prof > FONDO - 14.0:
		_limpia = true
		if golpes == 0:
			run.hud.flash("CAÍDA LIMPIA")
			run._sfx("chime", 1.0, 1.5)
	_pinta_estela(dt, pl)

# ------------------------------------------------------------------ lo que hay que esquivar

## Escombros que giran en mitad del camino, rayos que saltan entre dos cristales y nebulosas que ciegan
func _haz_peligros() -> void:
	var formas := [BoxMesh.new(), CylinderMesh.new(), BoxMesh.new()]
	(formas[0] as BoxMesh).size = Vector3(4.2, 2.6, 3.4)
	(formas[1] as CylinderMesh).top_radius = 1.9; (formas[1] as CylinderMesh).bottom_radius = 2.05; (formas[1] as CylinderMesh).height = 4.4
	(formas[2] as BoxMesh).size = Vector3(5.4, 0.9, 3.6)
	var de := ["sillar", "piedra", "glaciar"]
	var cam := _camino()
	var k := 0
	var sitios := []                                           # [profundidad, (x, z), radio]
	for q: Array in AROS:                                      # en el eje, a la altura de cada aro: quien baja recto, choca
		if (q[1] as Vector2).distance_to(EJE) > 4.5:
			sitios.append([float(q[0]) + 2.0, EJE.lerp(EJE * 2.0 - (q[1] as Vector2), 0.25), 2.1])
	for i in cam.size() - 1:
		var a: Vector2 = cam[i][1]
		var b: Vector2 = cam[i + 1][1]
		var m := (a + b) * 0.5
		var d := (b - a).normalized() if a.distance_to(b) > 0.1 else Vector2.RIGHT
		var nn := Vector2(-d.y, d.x)
		var pm := (float(cam[i][0]) + float(cam[i + 1][0])) * 0.5
		if i > 0:                                              # una puerta de escombros: se pasa por el medio
			sitios.append([pm - 3.0, m + nn * 5.8, 2.7])
			sitios.append([pm - 3.0, m - nn * 5.8, 2.7])
		if i in [1, 2, 3]:                                     # un rayo que cierra un lado
			var c0 := m + nn * 3.2
			var c1 := m + nn * 13.0
			_pel.append({"tipo": "rayo", "a": Vector3(c0.x, -(pm + 7.0), c0.y), "b": Vector3(c1.x, -(pm + 7.0) + 2.0, c1.y), "fase": i * 0.37, "vivo": true})
		if i in [1, 3]:                                        # y una nebulosa que ciega el otro
			_nebulosa(Vector3((m - nn * 8.2).x, -(pm + 8.0), (m - nn * 8.2).y), [Color(1.0, 0.35, 0.75), Color(0.45, 0.55, 1.0)][i / 2 % 2])
		for f: float in [0.3, 0.62, 0.9]:                      # Precursores a lo largo del camino bueno
			if i == cam.size() - 2 and f > 0.7: continue
			_precursor(Vector3(a.lerp(b, f).x, -lerpf(float(cam[i][0]), float(cam[i + 1][0]), f), a.lerp(b, f).y))
		if i > 0:                                              # y uno goloso, pegado a un escombro
			_precursor(Vector3((m + nn * 2.6).x, -(pm - 3.0), (m + nn * 2.6).y))
	for h: Array in sitios:
		var n := MeshInstance3D.new()
		n.mesh = formas[k % 3]
		n.material_override = DimObra.mat(de[k % 3])
		n.position = Vector3((h[1] as Vector2).x, -float(h[0]), (h[1] as Vector2).y)
		n.basis = Basis.from_euler(Vector3(_r.randf() * TAU, _r.randf() * TAU, _r.randf() * TAU))
		n.scale = Vector3.ONE * float(h[2]) / 2.7
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_pel.append({"tipo": "escombro", "n": n, "c": n.position, "r": float(h[2]), "vivo": true, "g": Vector3(_r.randf_range(-0.5, 0.5), _r.randf_range(-0.5, 0.5), _r.randf_range(-0.5, 0.5))})
		k += 1
	_rayos = ImmediateMesh.new()
	var mr := MeshInstance3D.new()
	mr.mesh = _rayos
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mr.extra_cull_margin = 16000.0
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	mt.disable_fog = true
	mr.material_override = mt
	add_child(mr)
	# lo que salta cuando se rompe un escombro
	_rotura = CPUParticles3D.new()
	_rotura.amount = 36
	_rotura.lifetime = 1.2
	_rotura.one_shot = true
	_rotura.explosiveness = 1.0
	_rotura.local_coords = false
	_rotura.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_rotura.emission_sphere_radius = 1.4
	_rotura.spread = 180.0
	_rotura.gravity = Vector3.ZERO
	_rotura.initial_velocity_min = 4.0
	_rotura.initial_velocity_max = 12.0
	_rotura.angular_velocity_min = -300.0
	_rotura.angular_velocity_max = 300.0
	_rotura.scale_amount_min = 0.5
	_rotura.scale_amount_max = 2.2
	var caja := BoxMesh.new()
	caja.size = Vector3(0.45, 0.3, 0.38)
	caja.material = DimObra.mat("sillar")
	_rotura.mesh = caja
	_rotura.emitting = false
	add_child(_rotura)

## Nube de luz espesa: dentro no se ve
func _nebulosa(c: Vector3, col: Color) -> void:
	for i in 9:
		var n := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var g := _r.randf_range(7.0, 12.0)
		qm.size = Vector2(g, g)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = DimObra.mota()
		m.albedo_color = Color(col.r, col.g, col.b, 0.30)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		qm.material = m
		n.mesh = qm
		n.position = c + Vector3(_r.randf_range(-3.5, 3.5), _r.randf_range(-3.0, 3.0), _r.randf_range(-3.5, 3.5))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	_pel.append({"tipo": "nebulosa", "c": c, "r": 6.0, "color": col, "vivo": true})

## Precursor flotando en la caída: se coge al pasar
func _precursor(c: Vector3) -> void:
	var n := MeshInstance3D.new()
	n.mesh = Precursores.malla()
	n.position = c
	n.scale = Vector3.ONE * 2.6
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	_pel.append({"tipo": "precursor", "n": n, "c": c, "r": 2.0, "vivo": true, "id": "entre%d_%d" % [variante, _pel.size()]})

func _peligros(dt: float, p: Vector3, run: SaltoRun) -> void:
	var ahora := Time.get_ticks_msec() * 0.001
	var c := p + Vector3.UP * 0.9
	_rayos.clear_surfaces()
	var ojo := run.cine.global_position - position
	for q: Dictionary in _pel:
		match String(q.tipo):
			"escombro":
				var n: MeshInstance3D = q.n
				if not q.vivo:
					continue
				n.rotation += (q.g as Vector3) * dt
				if c.distance_to(q.c) < float(q.r) + 0.4:
					q.vivo = false
					n.visible = false
					_rotura.position = q.c
					_rotura.restart(); _rotura.emitting = true
					_choca(run, q.c, 1.0)
			"rayo":
				var t := fmod(ahora + float(q.fase) * 2.4, 2.4)
				var cerca: bool = absf(c.y - (q.a as Vector3).y) < 60.0
				if not cerca:
					continue
				if t < 1.0:                                           # avisa: un hilo que tiembla
					_traza(q.a, q.b, ojo, 0.03 + 0.03 * t, Color(0.7, 0.8, 1.0, 0.25 + 0.4 * t), 0.25, int(ahora * 14.0))
				elif t < 1.4:                                         # descarga
					_traza(q.a, q.b, ojo, 0.32, Color(0.85, 0.92, 1.0, 1.0), 1.3, int(ahora * 30.0))
					_traza(q.a, q.b, ojo, 0.10, Color(1.0, 1.0, 1.0, 1.0), 0.9, int(ahora * 30.0) + 5)
					var ab: Vector3 = (q.b as Vector3) - (q.a as Vector3)
					var u := clampf((c - (q.a as Vector3)).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var pto: Vector3 = (q.a as Vector3) + ab * u
					if c.distance_to(pto) < 1.7:
						_choca(run, pto + Vector3.DOWN, 0.7)
			"precursor":
				if not q.vivo:
					continue
				var n: MeshInstance3D = q.n
				n.rotate_y(dt * 2.4)
				if c.distance_to(q.c) < float(q.r):
					q.vivo = false
					cogidos += 1
					Precursores.recoge(n)
					q.erase("n")
					if Tesoro.gana(run.game, [String(q.id)]) > 0:
						run.hud.flash("+1 PRECURSOR")
					else:
						run._sfx("chime", 0.7, 1.2)
					_oro = maxf(_oro, 0.7)
			"nebulosa":
				var d := c.distance_to(q.c)
				if d < float(q.r):
					run.velo(0.62 * smoothstep(float(q.r), float(q.r) * 0.45, d), q.color)

## Línea quebrada de luz entre dos puntos, de cara a la cámara
func _traza(a: Vector3, b: Vector3, ojo: Vector3, ancho: float, col: Color, quiebro: float, sem: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = sem
	var n := 14
	_rayos.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		if i > 0 and i < n:
			q += Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * quiebro
		var lado := (ojo - q).cross(b - a).normalized() * ancho
		_rayos.surface_set_color(col)
		_rayos.surface_add_vertex(position + q - lado)
		_rayos.surface_set_color(col)
		_rayos.surface_add_vertex(position + q + lado)
	_rayos.surface_end()

## Se ha dado contra algo: frena, sale despedido hacia el otro lado y lo nota la pantalla
func _choca(run: SaltoRun, desde: Vector3, f: float) -> void:
	if _inmune > 0.0:
		return
	_inmune = 0.9
	golpes += 1
	var pl: PlayerController = run.player
	var fuera := pl.global_position - position - desde
	fuera.y = 0.0
	fuera = fuera.normalized() if fuera.length() > 0.05 else Vector3.RIGHT
	pl.velocity.y = maxf(pl.velocity.y, -6.0)
	pl.velocity.x = fuera.x * 8.0
	pl.velocity.z = fuera.z * 8.0
	run.tiembla(0.9 * f, 1.3)
	run._sfx("cristal", 1.0, 1.4)
	run.destello(0.8 * f, 0.4)
	run.hud.flash("¡GOLPE!")
	Settings.vibrate(120)

func _suena(dt: float, rapidez: float) -> void:
	if not _zumba.playing:
		_zumba.play(); _viento.play()
	_zumba.volume_db = lerpf(_zumba.volume_db, -9.0, dt * 1.5)
	_viento.volume_db = lerpf(_viento.volume_db, lerpf(-30.0, -7.0, rapidez), dt * 3.0)
	_viento.pitch_scale = lerpf(0.7, 1.35, rapidez)

## Estalla una supernova: el cielo, la pantalla y el mando
func _estalla(run: SaltoRun) -> void:
	_nova += 1
	_nova_t = 0.0
	_cielo.set_shader_parameter("nova_d", Vector3(0.45 if _nova == 1 else -0.5, -0.25 if variante == 0 else 0.15, -1.0))
	run.tiembla(1.0, 0.45)
	run._sfx("cristal", 0.8, 0.4)
	run.destello(0.8, 0.9)
	if _nova == 1 and variante == 0:
		run.charla.di("s_nova")

func _arde(dt: float) -> void:
	if _nova_t < 0.0:
		return
	_nova_t += dt / 2.6
	_cielo.set_shader_parameter("nova", minf(_nova_t, 1.0))
	if _nova_t >= 1.0:
		_nova_t = -1.0
		_cielo.set_shader_parameter("nova", 0.0)

func _pinta_estela(dt: float, pl: PlayerController) -> void:
	var ahora := Time.get_ticks_msec() * 0.001
	var c := pl.global_position + Vector3.UP * 0.95
	var b := pl.global_transform.basis
	_oro = maxf(_oro - dt * 0.9, 0.0)
	_chispas.global_position = c
	_chispas.emitting = _cayendo
	_estallido.global_position = c
	for i in 2:
		var r: Array = _rastro[i]
		if _cayendo:
			r.append([c + b.x * (0.46 if i == 0 else -0.46) + b.y * 0.25, ahora])
		while not r.is_empty() and ahora - float(r[0][1]) > DURA:
			r.pop_front()
	_estela.clear_surfaces()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var ojo := cam.global_position
	var base := Color(0.35, 0.75, 1.0).lerp(Color(1.0, 0.78, 0.25), _oro)
	for i in 2:
		var r: Array = _rastro[i]
		if r.size() < 3:
			continue
		_estela.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in r.size():
			var q: Vector3 = r[j][0]
			var edad := 1.0 - (ahora - float(r[j][1])) / DURA            # 1 = recién salida
			var tg: Vector3 = (r[mini(j + 1, r.size() - 1)][0] as Vector3) - (r[maxi(j - 1, 0)][0] as Vector3)
			var lado := (ojo - q).cross(tg).normalized() * (0.02 + 0.09 * edad) * (1.0 + _oro * 0.8)
			var col := base.lerp(Color(0.6, 0.35, 1.0), 1.0 - edad)
			col.a = edad * edad
			_estela.surface_set_color(col)
			_estela.surface_add_vertex(q - lado)
			_estela.surface_set_color(col)
			_estela.surface_add_vertex(q + lado)
		_estela.surface_end()
