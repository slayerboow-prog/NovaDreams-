class_name BcnRun
extends OriginsRun
## BARCELONA · EL GÒTIC: mundo libre sobre datos reales. Se entra y se sale como en CiudadRun: no quita nada del juego.

var salida := [Vector3.ZERO, Vector3.FORWARD]
var distrito: BcnDistrito
var vida: BcnVida
var _antes := {}

func _init() -> void:
	id = "barcelona"
	phase = "talk"

static func entrar(g: Node) -> BcnRun:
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
	var c := BcnRun.new()
	OriginsRun.active = c
	c.setup(g)
	if g.crowd:
		g.crowd.visible = false
	c._levanta()
	g.mode = c
	g.in_menu = false
	g.ui.show_main_menu(false)
	g.ui.show_hud(true)
	g.router.enabled = true
	g.combo.reset_all()
	g.flow.reset()
	CameraRig.far_dist = 500.0
	c.vida = BcnVida.new()
	c.root.add_child(c.vida)
	c.vida.monta.call_deferred(c.player, c.distrito, c.salida[0] + Vector3(-10, 55, 85))
	g.camera.cam.make_current()
	c.salida = c.distrito.salida()
	c.cp = c.salida
	c.distrito.reparte(c.salida[0], true)
	c._go(c.salida)
	g._prewarm_shaders.call_deferred()
	return c

func _levanta() -> void:
	root = Node3D.new()
	root.name = "Barcelona"
	game.add_child(root)
	distrito = BcnDistrito.new()
	root.add_child(distrito)
	distrito.monta(player)
	distrito.roto.connect(func(c: String, _p: Vector3): _sfx(c, 0.9, randf_range(0.92, 1.1)))
	var fb := game.get_node_or_null("Feedback") as Feedback
	if fb and not fb.sounds.has("cristal"):
		fb.add_rotos()
	_antes.env = game.env.environment
	for k in CiudadRun.SOL:
		_antes[k] = game.sun.get(k)
	_antes.oc = game.get_viewport().use_occlusion_culling
	game.get_viewport().use_occlusion_culling = true
	game.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED
	game.env.environment = ambiente()
	game.apply_graphics()
	var s: DirectionalLight3D = game.sun
	s.basis = Basis.looking_at(-SOL_CIELO.normalized())
	s.light_color = Color(1.0, 0.60, 0.34)
	s.light_energy = 1.6
	s.directional_shadow_max_distance = 40.0 if Settings.is_mobile() else 90.0

## Hora mágica después de llover: cielo fotografiado (Poly Haven, CC0), sol rasante y la ciudad encendida
const SOL_CIELO := Vector3(0.608, 0.27, -0.794)
static func ambiente() -> Environment:
	var e := Environment.new()
	var m := PanoramaSkyMaterial.new()
	m.panorama = load(BcnDistrito.DIR + "mat/cielo.hdr")
	m.energy_multiplier = 0.55
	var sk := Sky.new()
	sk.sky_material = m
	sk.radiance_size = Sky.RADIANCE_SIZE_128
	sk.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = sk
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.60, 0.76)
	e.ambient_light_energy = 0.62
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.18
	e.tonemap_white = 6.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.50, 0.42, 0.50)
	e.fog_density = 0.0034
	e.fog_sun_scatter = 0.35
	e.fog_sky_affect = 0.30
	e.glow_enabled = true
	e.glow_intensity = 0.75
	e.glow_strength = 1.05
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.95
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 1.02
	return e

func _teardown() -> void:
	BcnDistrito.suelta_materiales()
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	if _antes.has("env"):
		game.env.environment = _antes.env
		game.get_viewport().use_occlusion_culling = _antes.oc
		for k in CiudadRun.SOL:
			game.sun.set(k, _antes[k])
	game.atmosphere.process_mode = Node.PROCESS_MODE_INHERIT
	game.atmosphere._applied.clear()
	CameraRig.far_dist = 400.0

func restart() -> void:
	distrito.reparte(cp[0], true)
	_go(cp)

func on_game_over() -> void:
	restart()

func tick(_dt: float) -> void:
	pass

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
