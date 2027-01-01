class_name CascadaFuera
extends Node3D
## Lo que se ve desde las Ruinas: una piedra escrita en el rincón del Palacio Caído y, en el farallón de detrás, una cascada.
## El agua solo cae cuando el Foro ya ha despertado (es la misma agua que se le devolvió). No hay marcador ni aviso: se encuentra o no.

const PIEDRA := Vector3(-97.2, 4.0, -84.6)           # al pie de la piedra, mirando a +Z
const AGUA := Vector3(-72.0, 4.0, -99.2)             # donde toca la poza
const ALTO := 18.5
const ANCHO := 9.5
const CERCA := 2.0

var run: RuinasRun
var cerca := false
var cae := false
var charla: DialogoMision
var _letras: ShaderMaterial
var _voz: AudioStreamPlayer3D
var _entrando := false

func montar(r: RuinasRun) -> void:
	run = r
	cae = bool(RuinasRun.hecho().get("done", false))
	_piedra()
	_farallon()
	if cae:
		_agua()

func etiqueta() -> String:
	return "LEER" if cerca else ""

func leida() -> bool:
	return bool(RuinasRun.hecho().get("signos", false))

func _piedra() -> void:
	var n := Node3D.new()
	n.position = PIEDRA
	add_child(n)
	var k := RuinsKit.new(n, "Geo")
	k.vis_end = 90.0
	# una losa de otra obra, metida en el muro y partida en diagonal: falta la esquina de arriba
	k.slab(Vector3(-0.95, 0.55, -0.45), Vector3(0.95, 1.62, 0.0), "ru_vieja", true, 0.05)
	k.slab(Vector3(-0.95, 1.62, -0.45), Vector3(0.35, 2.05, -0.02), "ru_vieja", false, 0.07)
	k.slab(Vector3(-0.95, 2.05, -0.45), Vector3(-0.25, 2.36, -0.04), "ru_vieja", false, 0.08)
	k.slab(Vector3(-1.05, 0.0, -0.5), Vector3(1.05, 0.55, 0.06), "ru_vieja", true, 0.07)
	k.bevel_box(Vector3(0.78, 0.13, 0.62), Vector3(0.52, 0.26, 0.40), "ru_vieja", 0.6, true, 0.06)
	k.bevel_box(Vector3(0.25, 0.07, 0.86), Vector3(0.24, 0.14, 0.20), "ru_vieja", 1.1, false, 0.04)
	k.commit()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 0.86)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 1.10, 0.012)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_letras = ShaderMaterial.new()
	_letras.shader = preload("res://shaders/escritura.gdshader")
	_letras.set_shader_parameter("casillas", Vector2(8.0, 4.0))
	_letras.set_shader_parameter("semilla", 11.0)
	_letras.set_shader_parameter("vivo", 0.0)
	mi.material_override = _letras
	n.add_child(mi)

## La roca del farallón se parte en dos labios y deja un hueco negro detrás del agua
func _farallon() -> void:
	var o := DimObra.new(self)
	var t := Color(1.62, 0.92, 0.66)                              # la misma piedra roja del farallón
	# contrafuertes que bajan en escalón a los dos lados y una cornisa rota arriba, de la que salta el agua
	for q: Array in [[-7.4, 4.0, -0.6, 7.5, 12.0, 8.0], [7.6, 4.6, -0.2, 8.0, 13.0, 8.0], [-12.5, 2.4, -0.8, 7.0, 8.5, 7.5], [13.0, 2.0, -0.6, 7.5, 8.0, 7.0],
			[-7.9, 12.6, -2.6, 8.5, 9.5, 7.0], [8.2, 13.6, -2.8, 9.0, 9.0, 7.0], [-14.0, 9.0, -3.4, 8.0, 9.0, 6.0], [14.6, 9.6, -3.4, 8.5, 9.5, 6.0],
			[-3.6, 18.6, -4.4, 7.0, 3.6, 6.5], [3.4, 18.2, -4.6, 7.5, 3.0, 6.5], [-4.9, 0.7, 3.6, 2.8, 2.4, 2.8], [5.4, 0.6, 3.9, 3.4, 2.0, 2.6], [-9.5, 0.6, 3.8, 3.2, 2.2, 2.6]]:
		o.roca(AGUA + Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), "roca", float(q[0]) * 1.7 + float(q[1]), true, t * (0.92 + 0.08 * sin(float(q[0]))), 11)
	# la orilla de la poza: piedras rodadas
	var r := RandomNumberGenerator.new(); r.seed = 515
	for i in 26:
		var a := PI * (-0.05 + 1.1 * i / 25.0)
		var g := r.randf_range(0.5, 1.5)
		if absf(a - PI * 0.5) < 0.30: g *= 0.35                       # por delante se entra andando
		o.roca(AGUA + Vector3(cos(a) * r.randf_range(7.2, 8.4), g * 0.16, 1.5 + sin(a) * r.randf_range(6.6, 7.8)), Vector3(g * 1.3, g * 0.75, g), "roca", float(i), g > 0.9, t * r.randf_range(0.7, 0.95), 5)
	o.b(AGUA.x - 3.6, 3.9, AGUA.z - 3.2, AGUA.x + 3.6, 20.0, AGUA.z - 3.0, "luz", false, DimObra.brillo(Color(0, 0, 0), 0.0))
	o.acaba()

func _agua() -> void:
	var ruido: Texture2D = load(DimObra.RUIDO)
	for c: Array in [[0.0, ANCHO, 1.0], [-0.9, ANCHO * 0.72, 0.8]]:
		var mi := MeshInstance3D.new()
		mi.mesh = cortina(float(c[1]), ALTO, 2.2)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/cascada/cortina.gdshader")
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("alto", ALTO)
		m.set_shader_parameter("ancho", float(c[1]))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = AGUA + Vector3(0.4 * float(c[0]), 0.0, float(c[0]))
		add_child(mi)
	var pz := MeshInstance3D.new()
	var pl := PlaneMesh.new(); pl.size = Vector2(17.0, 17.0)
	pz.mesh = pl
	pz.position = AGUA + Vector3(0, 0.10, 1.8)
	var w := ShaderMaterial.new()
	w.shader = preload("res://shaders/cascada/poza.gdshader")
	w.set_shader_parameter("ruido", ruido)
	w.set_shader_parameter("radio", 8.5)
	w.set_shader_parameter("cae", Vector2(0.5, 0.40))
	pz.material_override = w
	pz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pz)
	add_child(niebla(AGUA + Vector3(0, 0.4, 0.6), Vector3(4.2, 0.3, 1.6), 26 if Settings.is_mobile() else 46))
	_voz = AudioStreamPlayer3D.new()
	_voz.position = AGUA + Vector3.UP * 3.0
	_voz.unit_size = 9.0
	_voz.max_distance = 70.0
	_voz.stream = rumor()
	_voz.volume_db = -4.0
	add_child(_voz)
	_voz.play()

## Lámina que cae: sale de la roca hacia delante y luego baja a plomo
static func cortina(w: float, h: float, vuela: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var l := 8
	for i in n + 1:
		var t := float(i) / n
		for j in l + 1:
			var u := float(j) / l
			st.set_uv(Vector2(u, t))
			st.set_normal(Vector3(0, 0.1, 1).normalized())
			st.add_vertex(Vector3((u - 0.5) * w * (0.82 + 0.24 * t), h * (1.0 - t), vuela * (sqrt(t) - 1.0) - absf(u - 0.5) * 1.2))
	for i in n:
		for j in l:
			var q := i * (l + 1) + j
			for k: int in [0, 1, l + 2, 0, l + 2, l + 1]:
				st.add_index(q + k)
	return st.commit()

## Agua pulverizada
static func niebla(p: Vector3, caja: Vector3, cuantas: int) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.position = p
	c.amount = cuantas
	c.lifetime = 2.6
	c.preprocess = 2.6
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = caja
	c.direction = Vector3(0, 1, 0.6)
	c.spread = 40.0
	c.gravity = Vector3(0, -0.5, 0.2)
	c.initial_velocity_min = 0.6
	c.initial_velocity_max = 2.0
	c.scale_amount_min = 1.2
	c.scale_amount_max = 3.2
	var g := Gradient.new()
	g.set_color(0, Color(0.9, 0.96, 1.0, 0.0)); g.add_point(0.3, Color(0.9, 0.96, 1.0, 0.20)); g.set_color(g.get_point_count() - 1, Color(0.9, 0.96, 1.0, 0.0))
	c.color_ramp = g
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = DimObra.mota()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

static var _rumor: AudioStreamWAV
## Rumor de agua, hecho aquí (ruido filtrado que se repite sin corte)
static func rumor() -> AudioStreamWAV:
	if _rumor:
		return _rumor
	var hz := 22050
	var n := hz * 3
	var r := RandomNumberGenerator.new(); r.seed = 9
	var s := PackedFloat32Array(); s.resize(n + 4000)
	var a := 0.0; var b := 0.0
	for i in s.size():
		var w := r.randf_range(-1.0, 1.0)
		a += (w - a) * 0.05
		b += (w - b) * 0.32
		s[i] = a * 1.5 + b * 0.22
	var d := PackedByteArray(); d.resize(n * 2)
	for i in n:
		var v := s[i]
		if i < 4000:                                   # el principio se funde con lo que venía después del final
			var k := i / 4000.0
			v = s[i] * sqrt(k) + s[n + i] * sqrt(1.0 - k)
		d.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	_rumor = AudioStreamWAV.new()
	_rumor.format = AudioStreamWAV.FORMAT_16_BITS
	_rumor.mix_rate = hz
	_rumor.data = d
	_rumor.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_rumor.loop_end = n
	return _rumor

func _process(dt: float) -> void:
	cerca = false
	if run == null or _entrando or not is_instance_valid(run.tajo) or run.tajo.dentro or run.game.in_menu or run._busy:
		return
	var p: PlayerController = run.player
	var q := p.global_position
	if not cae:
		return
	if p.state == PlayerController.State.GROUND and q.distance_to(PIEDRA + Vector3(0, 0, 1.0)) < CERCA:
		cerca = true
		if p.usa_buffer > 0.0 or p.grab_buffer > 0.0:
			p.usa_buffer = 0.0
			p.grab_buffer = 0.0
			lee()
	if absf(q.x - AGUA.x) < 3.2 and q.z < AGUA.z - 0.2 and q.z > AGUA.z - 5.0 and q.y < AGUA.y + 5.0:
		_entrando = true
		Memoria.pisa("ruinas", "LA CASCADA", AGUA)
		run._fade(func() -> void: CascadaRun.entrar.call_deferred(run.game))

func lee() -> void:
	run._sfx("chime", 0.6, 0.7)
	create_tween().tween_method(func(x: float) -> void: _letras.set_shader_parameter("vivo", x), float(_letras.get_shader_parameter("vivo")), 1.0, 1.4)
	if charla == null:
		Guion.lee(CascadaGuion.TEXTO, "cascada", Guion._todo)
		charla = DialogoMision.new()
		charla.ocupado = run.hud.dialogo.ocupado
		charla.quieto = run.hud.dialogo.quieto
		run.hud._layer.add_child(charla)
	charla.dichas.clear()
	charla.di("c_signos")
	var s := RuinasRun.hecho().duplicate(true)
	s.signos = true
	SaveData.records[RuinasRun.CLAVE] = s
	SaveData.save()
