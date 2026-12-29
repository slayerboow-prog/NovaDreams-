class_name DimEntre
extends Dimension
## EL ENTRE. Lo que hay entre un mundo y el siguiente: no hay suelo. Se cae entre supernovas, esquirlas y trozos de otros mundos,
## pasando por aros de cristal, y al fondo espera el portal tumbado: se cae dentro y se entra al mundo siguiente desde el cielo.
## En el aire se pueden hacer los trucos de siempre; el atleta deja dos estelas y chispas, y cada truco clavado estalla en oro.

const FONDO := 170.0                    # metros de caída hasta el portal
const EJE := Vector2(0.0, -12.0)        # por dónde baja el eje (x, z)
const AROS := [38.0, 74.0, 108.0, 140.0]
const NOVAS := [56.0, 122.0]
const V_CAE := 24.0                     # no se cae más deprisa que esto: aquí el aire sostiene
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

func levanta() -> void:
	titulo = "EL ENTRE"
	meta = "Cae dentro del portal. En el aire, haz trucos"
	salida = Vector3(EJE.x, -FONDO, EJE.y)
	portal_escala = 3.0
	portal_giro = Basis(Vector3.RIGHT, -PI * 0.5)
	abre_a = 150.0
	caida = -FONDO - 30.0
	controles = [[Vector3(0, 0.3, -0.6), Vector3.FORWARD]]
	_r.seed = 20270103 + variante * 77
	o = DimObra.new(self)
	_decorado(-FONDO - 40.0, 24.0, 6.0)
	# aros de cristal: por dentro se pasa
	for k in AROS.size():
		var n := 26
		for j in n:
			var a := TAU * j / n
			var p := Vector3(EJE.x + cos(a) * 5.2, -AROS[k], EJE.y + sin(a) * 5.2)
			var bs := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, _r.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _r.randf_range(-0.4, 0.4))
			o.caja(p, Vector3(0.5, _r.randf_range(0.6, 1.9), 0.04), "signo", false, DimObra.brillo([Color(0.35, 0.80, 1.0), Color(0.75, 0.45, 1.0), Color(1.0, 0.60, 0.85), Color(1.0, 0.85, 0.45)][k], 1.5), bs)
	tris = o.acaba()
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
	_nova = 0
	_rastro = [[], []]
	_estela.clear_surfaces()

func truco(_nombre: String, _calidad: float) -> void:
	if not _cayendo:
		return
	_oro = 1.0
	_estallido.restart()
	_estallido.emitting = true

func vive(dt: float, p: Vector3, run: SaltoRun) -> void:
	var pl: PlayerController = run.player
	var prof := -p.y
	_cayendo = prof > 1.5 and pl.state != PlayerController.State.GROUND
	_suena(dt, clampf(-pl.velocity.y / V_CAE, 0.0, 1.0))
	if prof > 1.0:
		# el aire sostiene: se cae deprisa pero no a plomo, y cerca del portal frena
		var tope := lerpf(V_CAE, V_ENTRA, smoothstep(FONDO - 50.0, FONDO - 6.0, prof))
		if pl.velocity.y < -tope:
			pl.velocity.y = move_toward(pl.velocity.y, -tope, 46.0 * dt)
		# y el eje tira hacia sí, más cuanto más abajo: se puede pasear, pero al portal se llega
		var k := lerpf(0.35, 3.2, smoothstep(FONDO * 0.35, FONDO - 8.0, prof))
		var vh := Vector2(pl.velocity.x, pl.velocity.z)
		vh += ((EJE - Vector2(p.x, p.z)) * k * 1.6 - vh * (0.5 + k * 0.9)) * dt
		pl.velocity.x = vh.x
		pl.velocity.z = vh.y
	if _aro < AROS.size() and prof > AROS[_aro]:
		if Vector2(p.x, p.z).distance_to(EJE) < 5.0:
			run._sfx("chime", 0.9, 0.8 + _aro * 0.18)
			run.destello(0.35, 0.3)
			_oro = maxf(_oro, 0.6)
			_estallido.restart(); _estallido.emitting = true
		_aro += 1
	if _nova < NOVAS.size() and prof > NOVAS[_nova]:
		_estalla(run)
	_arde(dt)
	_pinta_estela(dt, pl)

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
