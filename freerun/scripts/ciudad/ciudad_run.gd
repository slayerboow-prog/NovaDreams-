class_name CiudadRun
extends OriginsRun
## ENTRENAMIENTO · EL CASCO: la ciudad amurallada (CiudadVieja) en lugar del mapa antiguo.
## Se entra como en las regiones: la ciudad de antes sale de la memoria y al salir vuelve.

const SOL := ["light_color", "light_energy", "shadow_enabled", "directional_shadow_max_distance", "directional_shadow_mode", "shadow_blur", "shadow_normal_bias", "shadow_bias", "rotation"]
const SALIDA := [Vector3(0, 0.1, 53.0), Vector3.FORWARD]
const MAX_LUCES := 7

var ciudad: CiudadVieja
var romp: Rompibles
var _viejo := {}
var _bombillas: Array = []

func _init() -> void:
	id = "ciudad"
	phase = "talk"          # mundo libre: sin música de acción

static func entrar(g: Node) -> CiudadRun:
	CreatorMode.close_silent(g)
	Origins.clear(g)
	OriginsRun.leave(g, false)
	ProcCourseHost.clear(g)
	g._leave_comp()
	if g.mode:
		g.mode.stop()
		g.mode = null
	g.stop_slowmo()
	g.drop_city()
	var c := CiudadRun.new()
	OriginsRun.active = c
	c.setup(g)
	if g.crowd:
		g.crowd.visible = false
	c._levanta()
	RuinasPaquete.montada()            # el fichero bajado ya no hace falta: fuera de la memoria
	g.mode = c
	g.in_menu = false
	g.ui.show_main_menu(false)
	g.ui.show_hud(true)
	g.router.enabled = true
	g.combo.reset_all()
	g.flow.reset()
	CameraRig.far_dist = 420.0
	g.camera.cam.make_current()
	c.cp = SALIDA
	c._go(SALIDA)
	g._prewarm_shaders.call_deferred()
	return c

func _levanta() -> void:
	root = Node3D.new()
	root.name = "Casco"
	game.add_child(root)
	ciudad = CiudadVieja.new()
	root.add_child(ciudad)
	ciudad.levanta()
	romp = Rompibles.new()
	root.add_child(romp)
	romp.monta(player, ciudad.rompibles)
	romp.roto.connect(_on_roto)
	var te := Tesoro.new()
	root.add_child(te)
	te.montar(game)
	for i in MAX_LUCES:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.light_energy = 0.0
		root.add_child(l)
		_bombillas.append(l)
	var fb := game.get_node_or_null("Feedback") as Feedback
	if fb and not fb.sounds.has("cristal"):
		fb.add_rotos()
	_ambiente()

func _ambiente() -> void:
	_viejo.env = game.env.environment
	for k in SOL:
		_viejo[k] = game.sun.get(k)
	game.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED
	game.env.environment = ambiente()
	game.apply_graphics()
	var s: DirectionalLight3D = game.sun
	s.rotation = Vector3(deg_to_rad(-44.0), deg_to_rad(128.0), 0)
	s.light_color = Color(1.0, 0.80, 0.58)
	s.light_energy = 2.1
	s.shadow_blur = 1.1
	s.directional_shadow_max_distance = 26.0 if Settings.is_mobile() else 60.0

## Mirada de noche de neón a plena tarde: sombras azul petróleo, negros hondos y luces cálidas
static func ambiente() -> Environment:
	var e := Environment.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ciudad/cielo.gdshader")
	sm.set_shader_parameter("ruido", load(CiudadObra.T + "ruido.png"))
	var sk := Sky.new()
	sk.sky_material = sm
	sk.radiance_size = Sky.RADIANCE_SIZE_128
	sk.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = sk
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.60, 0.70)
	e.ambient_light_energy = 1.35
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.tonemap_white = 5.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.40, 0.53, 0.56)
	e.fog_sun_scatter = 0.25
	e.fog_density = 0.0042
	e.fog_sky_affect = 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.40
	e.glow_bloom = 0.02
	e.glow_hdr_threshold = 1.2
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.04
	e.adjustment_saturation = 1.06
	e.adjustment_color_correction = gradacion()
	return e

static var _lut: ImageTexture3D
## Tabla de color: sombras hacia el verde azulado, luces hacia el ámbar, curva en S
static func gradacion() -> ImageTexture3D:
	if _lut != null:
		return _lut
	var n := 17
	var capas: Array[Image] = []
	for b in n:
		var im := Image.create(n, n, false, Image.FORMAT_RGB8)
		for g in n:
			for r in n:
				var c := Vector3(r, g, b) / float(n - 1)
				var y := c.dot(Vector3(0.30, 0.59, 0.11))
				c = c.lerp(c * c * (Vector3.ONE * 3.0 - c * 2.0), 0.22)
				var so := 1.0 - smoothstep(0.0, 0.52, y)
				var lu := smoothstep(0.50, 1.0, y)
				c += Vector3(-0.030, 0.012, 0.034) * so * smoothstep(0.0, 0.10, y)
				c *= Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.05, 1.0, 0.90), lu)
				var verde := clampf(c.y - maxf(c.x, c.z), 0.0, 1.0)
				c.y -= verde * 0.35
				im.set_pixel(r, g, Color(clampf(c.x, 0, 1), clampf(c.y, 0, 1), clampf(c.z, 0, 1)))
		capas.append(im)
	_lut = ImageTexture3D.new()
	_lut.create(Image.FORMAT_RGB8, n, n, n, false, capas)
	return _lut

func _teardown() -> void:
	CiudadObra.suelta()
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	if _viejo.has("env"):
		game.env.environment = _viejo.env
		for k in SOL:
			game.sun.set(k, _viejo[k])
	game.atmosphere.process_mode = Node.PROCESS_MODE_INHERIT
	game.atmosphere._applied.clear()
	CameraRig.far_dist = 400.0

func restart() -> void:
	_go(cp)

func on_game_over() -> void:
	restart()

func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.2
	# pocas luces de verdad, siempre las más cercanas: el resto lo pone lo que brilla
	var p := player.global_position
	var l := ciudad.luces.filter(func(q): return p.distance_squared_to(q[0]) < 900.0)
	l.sort_custom(func(a, b): return p.distance_squared_to(a[0]) < p.distance_squared_to(b[0]))
	var tope := 4 if Settings.is_mobile() else MAX_LUCES
	for i in _bombillas.size():
		var b: OmniLight3D = _bombillas[i]
		b.visible = i < tope and i < l.size()
		if b.visible:
			b.position = l[i][0]
			b.light_color = l[i][1]
			b.omni_range = l[i][2]
			b.light_energy = 1.7 * smoothstep(30.0, 18.0, p.distance_to(l[i][0]))

func _on_roto(c: String, _p: Vector3) -> void:
	_sfx(c, 0.9, randf_range(0.92, 1.1))

func goal() -> String:
	return ""

func marker() -> Variant:
	return null

func status_text() -> String:
	return ""

func on_combo_banked(_n: int) -> void:
	pass

func on_respawn() -> void:
	pass
