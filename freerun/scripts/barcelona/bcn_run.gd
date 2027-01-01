class_name BcnRun
extends OriginsRun
## BARCELONA · EL GÒTIC: mundo libre sobre datos reales. Se entra y se sale como en CiudadRun: no quita nada del juego.

var salida := [Vector3.ZERO, Vector3.FORWARD]
var distrito: BcnDistrito
var vida: BcnVida
var interactivo: BcnInteractivo
var secretos: BcnSecretos
var tapiados: BcnTapiados
var botines: BcnBotines
var bocas: BcnBocas
var tobogan: BcnTobogan
var escalon: BcnEscalon
var arena: BcnArena
var metro: BcnMetro
var gente: BcnGente
var sonido: BcnSonido
var trafico: BcnTrafico
var _antes := {}
var _agua: Array[AABB] = []

func _init() -> void:
	id = "barcelona"
	phase = "talk"

## donde: "" = El Gòtic; "forum" = Parc del Fòrum
static func entrar(g: Node, donde := "") -> BcnRun:
	if not hay(donde):                         # los trozos sueltos del casco antiguo ya no existen: son el centro
		donde = entero(donde)
	BcnDistrito.lugar = BcnDistrito.DIR + (donde + "/" if donde != "" else "")
	CreatorMode.close_silent(g)
	Origins.clear(g)
	_entra = donde
	OriginsRun.leave(g, false)
	suelta_paquetes(donde)
	_entra = "-"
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
	if donde == "forum":
		g.env.environment.fog_density *= 0.45      # sitio abierto: se ve el mar y la sierra
	if c.distrito.por_bloque > 0:
		g.env.environment.fog_density *= 0.4        # ciudad grande: desde una azotea se tiene que ver el otro extremo
	CameraRig.far_dist = 500.0 if donde == "" else 2600.0 if c.distrito.por_bloque > 0 else 1700.0
	if not (c.distrito.man.secretos as Dictionary).is_empty():
		c.secretos = BcnSecretos.new()
		c.root.add_child(c.secretos)
		c.secretos.monta(c)
	if c.distrito.man.has("mar"):          # mar de verdad: se nada y puntúan las entradas de cabeza (lo activa BcnDistrito donde hay agua)
		c._agua = g.player.water_volumes
	if not (c.distrito.man.get("carteles", []) as Array).is_empty():
		var ro := BcnRotulos.new()
		c.root.add_child(ro)
		ro.monta(c)
	var ar := BcnArena.new()
	c.root.add_child(ar)
	if ar.monta(c):
		c.arena = ar
	else:
		ar.queue_free()
	c.escalon = BcnEscalon.new()
	c.root.add_child(c.escalon)
	c.escalon.monta(c)
	if c.distrito.man.has("toboganes"):
		c.tobogan = BcnTobogan.new()
		c.root.add_child(c.tobogan)
		c.tobogan.monta(c, c.distrito.man)
	if not (c.distrito.man.get("metro", []) as Array).is_empty():
		c.metro = BcnMetro.new()
		c.root.add_child(c.metro)
		c.metro.monta(c, c.distrito.man)
		c._antes.kill_y = c.player.t.kill_y       # los túneles van muy hondos: la red de caídas al vacío, por debajo de ellos (al salir se devuelve)
		c.player.t.kill_y = -60.0
	c.tapiados = BcnTapiados.new()
	c.root.add_child(c.tapiados)
	c.tapiados.monta(c, donde)
	c.bocas = BcnBocas.new()
	c.root.add_child(c.bocas)
	c.bocas.monta(c, donde)
	c.botines = BcnBotines.new()
	c.root.add_child(c.botines)
	c.botines.monta(c, donde)
	c.vida = BcnVida.new()
	c.root.add_child(c.vida)
	c.vida.monta.call_deferred(c.player, c.distrito, c.salida[0] + Vector3(-10, 55, 85))
	c.gente = BcnGente.new()
	c.root.add_child(c.gente)
	if not c.gente.monta(c.player, c.distrito):
		c.gente.queue_free()
		c.gente = null
	g.camera.cam.make_current()
	c.salida = c.distrito.salida()
	c.cp = c.salida
	c.distrito.reparte(c.salida[0], true)
	c._go(c.salida)
	if c.gente:
		c.gente.puebla()
	if ResourceLoader.exists(BcnSonido.DIR + "viento_calle.ogg"):
		c.sonido = BcnSonido.new()
		c.root.add_child(c.sonido)
		c.sonido.monta(c)
	if BcnTrafico.hay():
		c.trafico = BcnTrafico.new()
		c.root.add_child(c.trafico)
		c.trafico.monta(c)
		c.trafico.puebla()
	c._cita()
	g._prewarm_shaders.call_deferred()
	return c

## Los trozos sueltos del casco antiguo (Gòtic, Rambla y MACBA) son ahora una sola ciudad: el centro entero, sin paredes entre ellos
static func entero(donde: String) -> String:
	return "centro" if donde in ["", "rambla", "macba"] else donde

## ¿Está el mapa en el juego (o ya descargado)?
static func hay(donde: String) -> bool:
	var b := BcnDistrito.DIR + (donde + "/" if donde != "" else "") + "s_f_f_base"
	return ResourceLoader.exists(b + ".scn") or ResourceLoader.exists(b + ".glb")

static func _fichero(donde: String) -> String:
	return "barcelona_" + (donde if donde != "" else "centro")

## Deja listo un barrio. En la web se bajan dos paquetes: el común (texturas y piezas, móvil o PC; una sola vez) y el del barrio
static var _entra := "-"            # barrio al que se está entrando: su paquete no se suelta al salir del anterior
static func trae(ui: Node, donde: String, titulo: String) -> bool:
	_entra = donde
	if not OS.has_feature("web"):
		return hay(donde)
	if not await RuinasPaquete.traer_extra(ui, "barcelona_comun", titulo, BcnDistrito.DIR + "pieza_vagon_metro.glb"):
		return false
	var b := BcnDistrito.DIR + (donde + "/" if donde != "" else "") + "s_f_f_base"
	var ok: bool = await RuinasPaquete.traer_extra(ui, _fichero(donde), titulo, b + (".glb" if donde == "forum" else ".scn"), true)
	if not ok:
		_entra = "-"
	return ok

## En la web el paquete bajado ocupa memoria: fuera los barrios que no se usan (el común se queda)
static func suelta_paquetes(menos := "-") -> void:
	if not OS.has_feature("web"):
		return
	for z: String in BcnBocas.NOMBRES.keys() + BcnBocas.TORREVIEJA.keys():
		var f := "/tmp/%s.pck" % _fichero(z)
		if z != menos and FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

## De un barrio a otro en metro o tren: monta el otro mapa y deja al atleta en el andén
static func viajar(g: Node, donde: String, tipo: String) -> void:
	if not await trae(g.ui, donde, "PRÓXIMA PARADA"):
		return
	await BcnCarga.entra(g, donde, "PRÓXIMA PARADA", null, func(c: BcnRun):
		if c.metro:
			c.metro.llega(tipo))

## Desde una boca de metro a cualquier barrio: se aparece delante de la boca de allí. Si no se puede descargar, se vuelve a la de aquí
static func viajar_a(g: Node, donde: String) -> void:
	var nom: String = BcnBocas.nombre(donde)
	g.router.enabled = false                   # mientras se descarga, el atleta no se va
	var ok: bool = await trae(g.ui, donde, BcnBocas.ciudad(donde) + " · " + nom.to_upper())
	g.router.enabled = true
	if not ok:
		g.ui.popup("No se ha podido llegar a %s. Revisa la conexión y vuelve a intentarlo." % nom, KitUI.YEL)
		var r := OriginsRun.active as BcnRun
		if r and r.bocas:
			r.bocas.fuera(0)
		return
	await BcnCarga.entra(g, donde, BcnBocas.ciudad(donde) + " · " + nom.to_upper(), BcnBocas.foto(donde), func(c: BcnRun): c.bocas.fuera(0))

func _levanta() -> void:
	root = Node3D.new()
	root.name = "Barcelona"
	game.add_child(root)
	distrito = BcnDistrito.new()
	root.add_child(distrito)
	interactivo = BcnInteractivo.new()
	root.add_child(interactivo)
	interactivo.monta(player, distrito)
	BcnDistrito.sol_fijo = (Settings.is_mobile() or Settings.graphics_preset == 0) and not BcnDistrito.noche and ResourceLoader.exists(BcnDistrito.lugar + "mapa_sol.png")
	distrito.monta(player)
	distrito.roto.connect(func(c: String, q: Vector3):      # se oye donde se rompe
		if c == "cristal" and sonido: sonido.toca_en("cristal%d" % (randi() % 2), q, 0.0, randf_range(0.92, 1.1), 8.0)
		else: _sfx(c, 0.9, randf_range(0.92, 1.1)))
	if BcnDistrito.sol_fijo:
		BcnSombra.pon(root, player, sol_dia())
	var fb := game.get_node_or_null("Feedback") as Feedback
	if fb and not fb.sounds.has("cristal"):
		fb.add_rotos()
	_antes.env = game.env.environment
	for k in CiudadRun.SOL:
		_antes[k] = game.sun.get(k)
	_antes.oc = game.get_viewport().use_occlusion_culling
	_antes.msaa = game.get_viewport().msaa_3d
	game.mp_modo = 1.3 if Settings.is_mobile() else 0.0      # más nítido que el resto del juego; si el aparato no llega, baja solo hasta lo de siempre
	game.get_viewport().use_occlusion_culling = not Settings.is_mobile()
	_filtros(not Settings.is_mobile())
	game.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED
	game.env.environment = ambiente()
	game.apply_graphics()
	if Settings.is_mobile():          # bordes limpios; si el aparato no llega, es lo primero que se quita (Game._tick_resolution)
		game.get_viewport().msaa_3d = Viewport.MSAA_2X
	elif Settings.graphics_preset > 0:
		game.get_viewport().msaa_3d = Viewport.MSAA_4X if Settings.graphics_preset > 1 else Viewport.MSAA_2X
	var ac := CanvasLayer.new()       # acabado de imagen por debajo de la interfaz (en el móvil no: copiar la pantalla cuesta)
	ac.layer = -1
	var rc := ColorRect.new()
	rc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ms := ShaderMaterial.new()
	ms.shader = load("res://shaders/barcelona/acabado.gdshader")
	ms.set_shader_parameter("nitidez", 0.0 if Settings.is_mobile() else 0.42)      # en móvil sin nitidez: son cuatro lecturas más por píxel
	if BcnDistrito.caracter == "costa" and not BcnDistrito.noche:      # luz de playa a mediodía: sin contraste añadido ni esquinas oscuras
		ms.set_shader_parameter("contraste", 0.05)
		ms.set_shader_parameter("vineta", 0.05)
		ms.set_shader_parameter("grano", 0.006)
		ms.set_shader_parameter("nitidez", 0.0 if Settings.is_mobile() else 0.22)
	rc.material = ms
	ac.add_child(rc)
	if Settings.is_mobile():          # móvil: la viñeta va como un degradado encima (no lee la pantalla, no cuesta); el color ya lo pone el entorno
		ac.free()
		var av := CanvasLayer.new()
		av.layer = -1
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gr.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.20)])
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 1.0)
		gt.width = 128
		gt.height = 128
		var tv := TextureRect.new()
		tv.texture = gt
		tv.stretch_mode = TextureRect.STRETCH_SCALE
		tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.add_child(tv)
		root.add_child(av)
	else:
		root.add_child(ac)
	var s: DirectionalLight3D = game.sun
	s.basis = Basis.looking_at(-(SOL_NOCHE if BcnDistrito.noche else sol_dia()).normalized())
	s.light_color = Color(1.0, 0.60, 0.34) if BcnDistrito.noche else Color(1.0, 0.95, 0.86) if BcnDistrito.caracter == "costa" else Color(1.0, 0.83, 0.60)
	s.light_energy = 1.6 if BcnDistrito.noche else 1.95
	s.directional_shadow_max_distance = 14.0 if BcnDistrito.sol_fijo else 90.0      # con las sombras de la ciudad ya calculadas, solo queda la del atleta
	s.shadow_bias = 0.1 if BcnDistrito.sol_fijo else 0.14      # sin esto el suelo llano se da sombra a sí mismo en los primeros metros
	s.shadow_normal_bias = 1.6 if BcnDistrito.sol_fijo else 2.6

## Cielos fotografiados (Poly Haven, CC0): tarde mediterránea o noche recién llovida
const SOL_TARDE := Vector3(0.652, 0.44, -0.758)
const SOL_COSTA := Vector3(0.368, 0.743, 0.559)      # mediodía largo, desde el mar: el mismo de tools/barcelona/sombras.py y cielo_costa.gd
static func sol_dia() -> Vector3:
	return SOL_COSTA if BcnDistrito.caracter == "costa" else SOL_TARDE
const SOL_NOCHE := Vector3(0.608, 0.27, -0.794)
static func ambiente() -> Environment:
	var n := BcnDistrito.noche
	var e := Environment.new()
	var m := PanoramaSkyMaterial.new()
	var c := BcnDistrito.cielo()
	m.panorama = c[0]
	m.energy_multiplier = c[1]
	var sk := Sky.new()
	sk.sky_material = m
	sk.radiance_size = Sky.RADIANCE_SIZE_128
	sk.process_mode = Sky.PROCESS_MODE_QUALITY
	e.background_mode = Environment.BG_SKY
	e.sky = sk
	if not n:
		e.sky_rotation = Vector3(0, PI, 0)      # el sol del cielo, por el mismo lado del que viene la luz
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.60, 0.76) if n else Color(0.83, 0.79, 0.77) if BcnDistrito.sol_fijo else Color(0.80, 0.79, 0.80)
	e.ambient_light_energy = 0.62 if n else 2.8 if BcnDistrito.caracter != "" else 1.6      # con sombras de verdad en el móvil, lo que queda a la sombra necesita la luz del cielo
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.18 if n else 0.96
	e.tonemap_white = 6.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.50, 0.42, 0.50) if n else Color(0.72, 0.79, 0.90)
	e.fog_density = 0.0034 if n else 0.0010
	e.fog_sun_scatter = 0.35 if n else 0.15
	e.fog_sky_affect = 0.30 if n else 0.0
	e.glow_enabled = true
	e.glow_intensity = 0.75 if n else 0.30
	e.glow_strength = 1.05
	e.glow_bloom = 0.04 if n else 0.0
	e.glow_hdr_threshold = 0.95 if n else 1.6
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06 if n else 1.07
	e.adjustment_saturation = 1.02 if n else 1.08
	if BcnDistrito.caracter == "costa" and not n:
		e.adjustment_contrast = 1.0
		e.tonemap_exposure = 0.66      # las fachadas claras y los tejados de terracota al sol conservan su color
		e.adjustment_saturation = 1.12
		e.ambient_light_color = Color(0.74, 0.80, 0.88)      # la sombra la llena el cielo azul
	return e

## Las licencias obligan a citar las fuentes: una línea diminuta y casi transparente en la esquina, unos segundos.
## El detalle completo está en docs/BARCELONA.md
func _cita() -> void:
	var c := CanvasLayer.new()
	c.layer = 60
	var l := Label.new()
	var fu := String(distrito.man.get("atribucion", ""))      # de quién es cada dato de este mapa
	var icgc: bool = fu.contains("Cartogr") or distrito.man.has("mar") and not fu.contains("PNOA") or distrito.man.has("cota_mapa") and not fu.contains("PNOA")
	l.text = "© OpenStreetMap contributors · %s%s · Poly Haven" % ["ICGC" if icgc else "IGN", " · Catastro" if fu.contains("Catastro") else ""]
	l.add_theme_font_size_override("font_size", 8)
	l.modulate.a = 0.35
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -13
	l.offset_right = -6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	root.add_child(c)
	var t := l.create_tween()
	t.tween_interval(5.0)
	t.tween_property(l, "modulate:a", 0.0, 1.0)
	t.tween_callback(c.queue_free)

## Filtros de la cámara que releen la pantalla entera a la resolución del aparato (3 megapíxeles en un iPhone): el desenfoque de velocidad y
## el de nitidez. En el móvil costaban más que la ciudad, y el desenfoque, con pocas muestras, dejaba dobles imágenes al correr.
func _filtros(si: bool) -> void:
	game.camera.filtros = si

func _teardown() -> void:
	suelta_paquetes(_entra)
	if distrito and distrito.man.has("mar"):
		player.water_volumes = _agua
	player.trampolines = []
	if _antes.has("kill_y"):
		player.t.kill_y = _antes.kill_y
	BcnDistrito.suelta_materiales()
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	game.mp_modo = 0.0
	_filtros(true)
	if _antes.has("env"):
		game.env.environment = _antes.env
		game.get_viewport().use_occlusion_culling = _antes.oc
		game.get_viewport().msaa_3d = _antes.msaa
		if Settings.is_mobile():
			game.get_viewport().scaling_3d_scale = game.res_top()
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
