extends Node3D
## Punto de entrada. Monta entorno, escenario, personaje, cámara, entrada, combos,
## interfaz y el modo de juego activo.
##
## Argumentos de usuario (tras `--`):
##   --mode=<freerun|tricking|water|challenge|freestyle>  salta el menú
##   --touch                                               fuerza controles táctiles

var level_info := {}
var course_tracker: CourseTracker      # cronómetro de los recorridos de parkour (modo libre)
var rpg: RpgSystem                     # progresión RPG: vida, resistencia, Focus, XP, coleccionables
var player: PlayerController
var rig: BodyRig
var suciedad: Suciedad
var musica: Musica
var camera: CameraRig
var replay: Replay
var router: InputRouter
var combo := ComboSystem.new()
var flow := FlowSystem.new()
var ui: GameUI
var mode: GameModes.Base
var sun: DirectionalLight3D
var env: WorldEnvironment
var crowd: Crowd
const PEDESTRIANS := false               # peatones (NPC) quitados del juego: el código sigue en Crowd
const CROWD_COUNT := [20, 60, 110]       # peatones por calidad gráfica
const CROWD_HEROES := [1, 4, 8]          # de ellos, con el modelo realista (los más cercanos)
const VIS_SCALE := [0.7, 0.85, 1.0]      # distancia de dibujado por calidad gráfica (con menos, se veían edificios y rocas a medias)     # distancia de dibujado por calidad gráfica
const RES_MAX := [0.6, 0.9, 1.0]        # escala de render máxima por calidad
## Móvil: millones de píxeles 3D por calidad. Los móviles tienen pantallas de densidad 2-3×
## (un iPhone Pro Max son 3,6 MP): a escala 1,0 se dibujaría todo eso en cada fotograma.
const MOBILE_MP := [0.55, 0.95, 1.5]
var _fps_avg := 60.0
var _res_t := 0.0
var in_menu := true
var atmosphere: ZoneAtmosphere
var paused := false
var minimapa: Minimapa                 # arriba a la derecha, con la flecha guía
var waypoint: Waypoint                 # destino marcado en el mapa
var encargos: Encargos                 # misiones secundarias que llegan por MENSAJES
var _menu_orbit := 0.0

func _ready() -> void:
	Rotulos.vigila(get_tree())
	_build_environment()
	_build_city()
	router = InputRouter.new()
	router.name = "Input"
	add_child(router)

	player = PlayerController.new()
	player.name = "Player"
	# Atributos del atleta (niveles): solo el jugador, los rivales no (RpgSystem los mantiene al día)
	player.t = Progression.tuned(SaveData.progress)
	add_child(player)
	player.router = router
	_wire_city()
	if PEDESTRIANS:
		crowd = Crowd.new()
		crowd.name = "Crowd"
		add_child(crowd)
		crowd.setup(player, CROWD_COUNT[clampi(Settings.graphics_preset, 0, 2)])
		crowd.set_heroes(CROWD_HEROES[clampi(Settings.graphics_preset, 0, 2)])
	rig = BodyRig.new()
	rig.name = "Rig"
	player.add_child(rig)
	rig.setup(player)

	var feedback := Feedback.new()
	feedback.name = "Feedback"
	add_child(feedback)
	feedback.setup(player, rig, combo)
	suciedad = Suciedad.new()
	suciedad.name = "Suciedad"
	add_child(suciedad)
	suciedad.setup(player, rig, feedback)
	musica = Musica.new()
	musica.name = "Musica"
	add_child(musica)
	musica.setup(self)

	camera = CameraRig.new()
	camera.name = "CameraRig"
	add_child(camera)
	camera.setup(player, router)
	camera.rig = rig
	replay = Replay.new()
	replay.name = "Replay"
	add_child(replay)
	replay.setup(self)
	course_tracker = CourseTracker.new()
	course_tracker.name = "Courses"
	add_child(course_tracker)
	course_tracker.setup(self)
	rpg = RpgSystem.new()
	rpg.name = "Rpg"
	add_child(rpg)
	rpg.setup(self)
	var nitro := Nitro.new()
	nitro.name = "Nitro"
	add_child(nitro)
	nitro.setup(player, rig)
	nitro.game_suelo = suciedad.superficie
	nitro.combo = combo
	camera.nitro = nitro
	nitro.camara = camera
	var ador := Adornos.new()
	ador.name = "Adornos"
	add_child(ador)
	ador.setup(player, rig)
	Artefactos.aplica(player, false)

	ui = GameUI.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	ui.setup(self)
	router.touch = ui.touch
	atmosphere = ZoneAtmosphere.new()
	atmosphere.name = "Atmosphere"
	add_child(atmosphere)
	atmosphere.setup(self)
	ui.touch.context_provider = player.gesture_context   # los patrones de parkour comprueban el entorno
	ui.trick_indicator.player = player
	waypoint = Waypoint.new()
	waypoint.name = "Waypoint"
	add_child(waypoint)
	waypoint.setup(self)
	encargos = Encargos.new()
	encargos.name = "Encargos"
	add_child(encargos)
	encargos.setup(self)
	minimapa = Minimapa.new()
	minimapa.name = "Minimapa"
	ui.add_child(minimapa)
	ui.move_child(minimapa, ui.hud.get_index() + 1)
	minimapa.setup(self)

	player.move_performed.connect(_on_move)
	player.landed.connect(_on_landed)
	player.ritmo_marcado.connect(_on_ritmo)
	player.bailed.connect(_on_bailed)
	player.entered_water.connect(_on_water)
	player.respawned.connect(_on_respawned)
	player.trick_started.connect(_on_trick_started)
	combo.combo_banked.connect(_on_banked)
	combo.combo_bailed.connect(_on_combo_bailed)
	ui.mode_selected.connect(start_mode)
	SaveData.outfit_changed.connect(apply_outfit)
	SaveData.tranquilo = func() -> bool:
		return in_menu or paused or not is_instance_valid(player) or (player.state == PlayerController.State.GROUND and player.speed() < 0.6)
	course_tracker.course_finished.connect(_on_course_result)
	rpg.game_over.connect(_on_game_over_screen)
	_prewarm_shaders.call_deferred()
	apply_outfit()
	ui.resume_requested.connect(func(): set_paused(false))
	_diag_start.call_deferred()
	if SaveData.load_note != "":
		_save_notice.call_deferred(SaveData.load_note)
	ui.restart_requested.connect(func():
		set_paused(false)
		if mode and mode.is_comp() and not mode.finished:
			ui.popup("En una partida competitiva no se puede reiniciar", Color(1, 0.6, 0.4))
			return
		if mode is OriginsRun:
			(mode as OriginsRun).restart()       # vuelve al último punto de control de la misión
			return
		# En el modo libre, si hace poco que se empezó un recorrido, REINICIAR vuelve a su salida
		if mode and mode.id == "freerun" and course_tracker.restart():
			return
		start_mode(mode.id if mode else "freerun"))
	ui.menu_requested.connect(func():
		set_paused(false)
		show_menu())
	ui.countdown.go.connect(func():
		if not in_menu and not (mode and mode.is_comp()):
			router.enabled = true)
	ui.respawn_requested.connect(func():
		set_paused(false)
		player.respawn())
	ui.extra_pressed.connect(func():
		if mode: mode.on_extra_button())

	apply_graphics()
	var args := OS.get_cmdline_user_args()
	if "--touch" in args:
		Settings.force_touch_ui = true
	var start := ""
	for a in args:
		if a.begins_with("--mode="):
			start = a.substr(7)
	if start != "":
		start_mode(start)
	else:
		show_menu()
	get_tree().create_timer(3.0).timeout.connect(MiPersonaje.abierto)      # el juego ha abierto: el personaje privado, si lo hay, ha cargado bien

## La ciudad: todo lo que cuelga de aquí se puede quitar entero (drop_city) y volver a montar
## (ensure_city). Las regiones de Origins se juegan con la ciudad fuera de la memoria.
var _city_nodes: Array = []

func has_city() -> bool:
	return not _city_nodes.is_empty()

func _build_city() -> void:
	var before := get_children()
	var li: Dictionary = LevelBuilder.new().build(self)
	li = WorldBuilder.new().build(self, li)
	level_info.clear()                       # mismo diccionario: el mapa y los modos lo tienen cogido
	level_info.merge(li)
	_city_nodes = get_children().filter(func(n): return not n in before)
	# Menos órdenes de dibujo: piezas sueltas juntas por material y sin sombra en lo plano
	var _t0 := Time.get_ticks_msec()
	var _nm := StaticBatch.merge(find_child("Level", true, false), 48.0, 200.0)
	for rn in ["OpenWorld", "Districts", "CityFill"]:
		_nm += StaticBatch.merge(find_child(rn, true, false), 64.0)
	print("StaticBatch: %d mallas juntas en %d ms" % [_nm, Time.get_ticks_msec() - _t0])
	for rn in ["Level", "OpenWorld", "Districts", "CityFill"]:
		StaticBatch.flat_no_shadow(find_child(rn, true, false))
	Rotulos.ajusta(self)
	_cap_label_ranges.call_deferred()

func drop_city() -> void:
	for n: Node in _city_nodes:
		if is_instance_valid(n):
			remove_child(n)
			n.free()
	_city_nodes.clear()
	ChallengePark.clear(self)
	# lista nueva y vacía del mismo tipo: con un [] suelto las que llevan tipo no se vaciaban y el mar de la ciudad seguía aquí, invisible
	for k in ["water_volumes", "stair_runs", "buoys", "trampolines", "sand_zones", "foam_zones"]:
		var v: Array = player.get(k)
		player.set(k, Array([], v.get_typed_builtin(), v.get_typed_class_name(), v.get_typed_script()))
	course_tracker.courses = []
	course_tracker.active = -1
	if rpg and rpg.collectibles:
		rpg.collectibles.visible = false
		rpg.collectibles.process_mode = Node.PROCESS_MODE_DISABLED

func ensure_city() -> void:
	if has_city():
		return
	_build_city()
	_wire_city()
	course_tracker.courses = level_info.get("courses", [])
	if rpg and rpg.collectibles:
		rpg.collectibles.visible = true
		rpg.collectibles.process_mode = Node.PROCESS_MODE_INHERIT
	apply_graphics()

func _wire_city() -> void:
	player.water_volumes = level_info.water
	player.stair_runs = level_info.get("world_stairs", [])
	player.buoys = level_info.get("buoys", [])
	player.trampolines = level_info.get("trampolines_list", [])
	player.sand_zones = level_info.get("sand", [])
	player.foam_zones = level_info.get("foam", [])

func _build_environment() -> void:
	env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	# Última hora de la tarde: azul profundo arriba, horizonte apagado y cálido; sol bajo, sombras largas y poca luz de relleno,
	# para que destellos, estelas y chispas destaquen
	sm.sky_top_color = Color(0.13, 0.22, 0.38)
	sm.sky_cover = preload("res://assets/textures/world/nubes_tarde.png")      # nubes con el sol de costado
	sm.sky_cover_modulate = Color(0.95, 0.88, 0.84)
	sm.sky_horizon_color = Color(0.72, 0.56, 0.46)
	sm.sky_curve = 0.17
	sm.ground_horizon_color = Color(0.46, 0.42, 0.44)
	sm.ground_bottom_color = Color(0.16, 0.17, 0.21)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	# Mapa de reflejos del cielo pequeño: el cielo es un degradado suave y un mapa grande solo
	# cuesta (sobre todo en el móvil) cada vez que el cielo cambia.
	sky.radiance_size = Sky.RADIANCE_SIZE_32 if Settings.is_mobile() else Sky.RADIANCE_SIZE_64
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	# Luz de relleno del propio cielo (las sombras quedan azuladas y las caras al sol cálidas)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color(0.56, 0.57, 0.66)
	e.ambient_light_sky_contribution = 0.3
	e.ambient_light_energy = 1.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.tonemap_exposure = 0.86
	# Perspectiva aérea suave, del color del horizonte (sin velo blanco encima de todo)
	e.fog_enabled = true
	e.fog_light_color = Color(0.50, 0.46, 0.50)
	e.fog_density = 0.0026
	e.fog_aerial_perspective = 0.35
	e.fog_sky_affect = 0.0
	# Resplandor (bloom) solo de lo muy brillante: neones, ventanas encendidas, sol en el agua
	e.glow_enabled = true
	e.glow_intensity = 0.60
	e.glow_strength = 1.0
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.2
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.02
	e.adjustment_saturation = 0.94
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-27, -52, 0)
	sun.light_energy = 1.55
	sun.light_color = Color(1.0, 0.80, 0.58)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.0
	# la sombra nace en la suela: con los márgenes por defecto se separaba varios centímetros del pie
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.8
	add_child(sun)

## Rótulos 3D del mundo sin distancia de dibujado: se dibujaban hasta el límite de la cámara
## (400 m), donde no se leen. Cada uno llega ahora hasta donde su texto aún se distingue
## (≈ 110 veces la altura de la letra, entre 90 y 320 m). Las fusiones y el resto no cambian.
func _cap_label_ranges() -> void:
	for rn in ["Level", "OpenWorld", "Districts", "CityFill", "Collectibles", "Courses"]:
		var r := find_child(rn, true, false)
		if r == null:
			continue
		var stack: Array = [r]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Label3D and (n as Label3D).visibility_range_end <= 0.0:
				var lb := n as Label3D
				var h := lb.pixel_size * float(lb.font_size) * maxf(lb.scale.y, 0.01)
				lb.visibility_range_end = clampf(h * 110.0, 90.0, 320.0)
				lb.visibility_range_end_margin = 10.0

## Presets gráficos: escala de render, sombras y antialiasing.
func apply_graphics() -> void:
	if sun == null:
		return
	var p := Settings.graphics_preset
	var vp := get_viewport()
	# Móvil: si un fotograma va lento no se recuperan hasta 8 pasos de física de golpe (eso
	# lo hace aún más lento); como mucho 3 y el juego va un poco más despacio en vez de trabarse.
	Engine.max_physics_steps_per_frame = 3 if Settings.is_mobile() else 8
	_apply_draw_distance(VIS_SCALE[clampi(p, 0, 2)])
	if crowd:
		crowd.set_count(CROWD_COUNT[clampi(p, 0, 2)])
		crowd.set_heroes(CROWD_HEROES[clampi(p, 0, 2)])
	Engine.max_fps = 60
	Settings.fps_target = 60
	_res_floor_t = 0.0
	match p:
		0:
			sun.shadow_enabled = false
			vp.scaling_3d_scale = 0.6               # (móvil: pantallas de 3× píxeles; se nota poco y pesa mucho)
			vp.msaa_3d = Viewport.MSAA_DISABLED
			env.environment.fog_enabled = true          # (se ve bien en cualquier calidad: niebla y brillo siempre)
			env.environment.glow_enabled = true
		1:
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 22.0 if Settings.is_mobile() else 35.0
			vp.scaling_3d_scale = 0.9
			vp.msaa_3d = Viewport.MSAA_DISABLED
			env.environment.fog_enabled = true
			env.environment.glow_enabled = true
		_:
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 26.0 if Settings.is_mobile() else 60.0
			vp.scaling_3d_scale = 1.0
			# Móvil: sin MSAA (la resolución alta ya suaviza los bordes y el MSAA en WebGL cuesta)
			vp.msaa_3d = Viewport.MSAA_DISABLED if Settings.is_mobile() else Viewport.MSAA_2X
			env.environment.fog_enabled = true
			env.environment.glow_enabled = true
	if Settings.is_mobile():
		vp.scaling_3d_scale = res_top()

## Escala de render máxima: en móvil, la que da los megapíxeles de la calidad elegida en esta pantalla.
const MP_TOPE := 2.6          # hasta aquí sube sola la nitidez en los aparatos que van sobrados
var mp_sobra := 0.0           # megapíxeles de más que se ha ganado este aparato
var mp_modo := 0.0            # megapíxeles mínimos que pide el modo en marcha en el móvil (0 = los de la calidad elegida)
func res_top() -> float:
	var top: float = RES_MAX[clampi(Settings.graphics_preset, 0, 2)]
	if not Settings.is_mobile():
		return top
	var ws := DisplayServer.window_get_size()
	var px := float(maxi(ws.x, 1) * maxi(ws.y, 1))
	var mp: float = maxf(MOBILE_MP[clampi(Settings.graphics_preset, 0, 2)], mp_modo) * 1000000.0
	return clampf(sqrt((mp + (mp_sobra * 1000000.0 if mp_modo > 0.0 else 0.0)) / px), 0.35, 1.0 if mp_modo > 0.0 else top)

## Distancia de dibujado de los trozos del mundo (se guarda la original de cada malla).
func _apply_draw_distance(f: float) -> void:
	for root_name in ["OpenWorld", "Districts", "CityFill"]:
		var r := find_child(root_name, true, false)
		if r == null:
			continue
		for c in r.get_children():
			if c is MeshInstance3D:
				var mi := c as MeshInstance3D
				if not mi.has_meta("vis0"):
					mi.set_meta("vis0", mi.visibility_range_end)
				mi.visibility_range_end = float(mi.get_meta("vis0")) * f

## Resolución dinámica: si los FPS caen por debajo de 28 se baja la escala de render (hasta 0,6)
## y se recupera poco a poco cuando sobra (por encima de 50).
var _emergency := 0
var _res_play_t := 0.0          # segundos medidos (los primeros, con la carga, no bajan la calidad)
var _res_prueba := 0.0          # imágenes por segundo antes de bajar un escalón (0 = no se está probando)
var _res_antes := 1.0           # nitidez de antes de ese escalón: a la que se vuelve si no sirve
var _res_sube := 0              # medidas seguidas yendo sobrado
var _res_lleno := false         # ya no se prueba a subir más
var _res_cpu := false           # bajar la nitidez no ayuda en este aparato
var _res_floor_t := 0.0         # tiempo seguido en la resolución mínima sin llegar al objetivo
func _tick_resolution(dt: float) -> void:
	if dt <= 0.0:
		return
	_fps_avg = lerpf(_fps_avg, 1.0 / dt, minf(1.0, dt * 2.0))
	_res_t += dt
	if _res_t < 1.5:
		return
	_res_t = 0.0
	var vp := get_viewport()
	var top := res_top()
	var low := maxf(0.5, top * 0.75) if Settings.is_mobile() else 0.7   # (la calidad nunca se baja sola: solo un poco la resolución)
	if mp_modo > 0.0 and Settings.is_mobile():      # el modo pidió más nitidez: si no puede con ella, hasta la de siempre
		var ws := DisplayServer.window_get_size()
		low = minf(top, clampf(sqrt(minf(MOBILE_MP[clampi(Settings.graphics_preset, 0, 2)], 0.8) * 1000000.0 / float(maxi(ws.x * ws.y, 1))), 0.35, 1.0))      # en Alta, hasta 0,8 megapíxeles; antes no podía bajar nada
	_res_play_t += 1.5
	if _res_play_t <= 1.5: _res_prueba = 0.0; _res_cpu = false; _res_sube = 0; _res_lleno = false; mp_sobra = 0.0
	if _res_play_t <= 8.0:
		return                          # los primeros segundos (carga del mundo) no cuentan
	var mob := Settings.is_mobile()
	# Objetivo: 60 FPS (gama alta). Si con la resolución mínima no llega, 30 FPS estables (gama
	# media) en vez de ir a tirones entre 35 y 50.
	var want := float(Settings.fps_target) - (4.0 if Settings.fps_target == 60 else 3.0)
	# Aparato que va sobrado: cada 6 s sin perder ritmo, un escalón más de nitidez. En cuanto uno le cuesta, vuelve al anterior y ahí se queda
	if mp_modo > 0.0 and mob and not _res_lleno and _res_prueba <= 0.0 and not _res_cpu:
		if _fps_avg < want:
			if mp_sobra > 0.0:
				mp_sobra = maxf(mp_sobra - 0.35, 0.0)
				_res_lleno = true
				vp.scaling_3d_scale = res_top()
				print("Rendimiento: nitidez al máximo de este aparato, ", snappedf(vp.scaling_3d_scale, 0.01))
				return
		elif Settings.fps_target == 60 and vp.scaling_3d_scale > top - 0.01:
			_res_sube += 1
			if _res_sube >= 4:
				_res_sube = 0
				if maxf(MOBILE_MP[clampi(Settings.graphics_preset, 0, 2)], mp_modo) + mp_sobra < MP_TOPE and top < 0.99:
					mp_sobra += 0.35
					vp.scaling_3d_scale = res_top()
				else:
					_res_lleno = true
			return
	# Bajar la nitidez solo sirve si el atasco es de la gráfica: se prueba un escalón y, si no va al menos un 8 % más rápido, se
	# devuelve la nitidez y no se vuelve a tocar (antes se quedaba borroso y seguía igual de lento)
	if mp_modo > 0.0 and mob and _res_prueba > 0.0:
		if _fps_avg < _res_prueba * 1.08:
			_res_cpu = true
			vp.scaling_3d_scale = _res_antes
			print("Rendimiento: bajar la nitidez no acelera (", snappedf(_res_prueba, 0.1), " -> ", snappedf(_fps_avg, 0.1), "): se queda en la buena")
		_res_prueba = 0.0
		return
	if _res_cpu and mp_modo > 0.0:
		if _fps_avg < want and mob and Settings.fps_target == 60 and _fps_avg > 31.0:
			Settings.fps_target = 30          # entre 31 y 55: mejor 30 estables que a tirones
			Engine.max_fps = 30
		return
	if mp_modo > 0.0 and mob and _fps_avg < want and vp.scaling_3d_scale > low + 0.01:
		_res_prueba = maxf(_fps_avg, 1.0)
		_res_antes = vp.scaling_3d_scale
		vp.scaling_3d_scale = maxf(low, vp.scaling_3d_scale - 0.12)
	elif _fps_avg < want and vp.scaling_3d_scale > low + 0.01:
		vp.scaling_3d_scale = maxf(low, vp.scaling_3d_scale - 0.06)
	elif _fps_avg < want and mob and mp_modo > 0.0 and vp.msaa_3d != Viewport.MSAA_DISABLED:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	elif _fps_avg < want and mob and Settings.fps_target == 60:
		_res_floor_t += 1.5
		if _res_floor_t >= 6.0:
			# Gama media: 30 FPS estables y se recupera resolución (a 30 sobra para verse mejor)
			Settings.fps_target = 30
			Engine.max_fps = 30
			vp.scaling_3d_scale = top
			_res_floor_t = 0.0
			print("Rendimiento: 30 FPS estables (", snappedf(_fps_avg, 0.1), " FPS a 60)")
	elif _fps_avg > float(Settings.fps_target) - 2.0 and vp.scaling_3d_scale < top - 0.01:
		_res_floor_t = 0.0
		vp.scaling_3d_scale = minf(top, vp.scaling_3d_scale + 0.05)

var last_mode := ""

## Repetición de los últimos segundos (cámara libre, POV, dron, cámara lenta).
func start_replay() -> void:
	if replay.start():
		ui.show_replay(true)

func stop_replay() -> void:
	replay.stop()
	ui.show_replay(false)                   # modo que se estaba jugando (botón «Volver al juego» del menú)

## Salir de una partida competitiva empezada = abandono (cuenta como derrota)
func _leave_comp() -> void:
	if mode and mode.is_comp() and not mode.finished:
		var sb: Dictionary = mode.summary_base()
		if sb.has("match_id") and Online.connected:
			Online.report(String(sb.match_id), {"result": "loss", "abandon": true, "my": 0.0, "duration": mode.elapsed, "progress": mode.progress()})
		var r := Cups.apply_abandon(sb)
		ui.popup("Partida abandonada: derrota (%+d copas)" % int(r.get("delta", 0)), Color(1, 0.45, 0.35))

func show_menu() -> void:
	CreatorMode.close_silent(self)
	OriginsRun.leave(self)
	if ui.countdown:
		ui.countdown.cancel()
	_leave_comp()
	if mode:
		last_mode = mode.id if not mode.is_comp() else last_mode
		mode.stop()
		mode = null
	in_menu = true
	stop_slowmo()
	combo.reset_all()
	flow.reset()
	ui.show_main_menu(true)
	ui.show_hud(false)
	router.enabled = false
	_place_player("freerun")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Cuenta atrás 3 · 2 · 1 · ¡YA! en la salida de un circuito: el atleta espera quieto y se suelta con el ¡YA!
func start_countdown() -> void:
	router.enabled = false
	player.velocity = Vector3.ZERO
	ui.countdown.start(_countdown_sfx)

func _countdown_sfx(n: int) -> void:
	var fb := get_node_or_null("Feedback")
	if fb:
		fb.play("chime", 0.8, 1.0 if n < 3 else 1.6)

## ¡NIVEL SUPERADO!: premio en monedas por terminar el circuito y estrellas conseguidas
func _on_course_result(res: Dictionary) -> void:
	var pts := int(res.get("points", 0))
	var coins := 50 + int(pts / 200)
	SaveData.add_coins(coins)
	SaveData.save()
	var nm := String(res.get("id", ""))
	for c in level_info.get("courses", []):
		if String(c.get("circuit", c.id)) == nm:
			nm = String(c.get("circuit_name", c.name))
			break
	ui.result_panel.show_result("level", {"name": nm, "points": pts, "coins": coins, "record": bool(res.get("record", false)),
		"stars": KitMenu.circuit_stars({"id": String(res.get("id", ""))}), "time_txt": CourseTracker._fmt(float(res.get("time", 0.0)))})

## PARTIDA TERMINADA (game over del modo supervivencia)
func _on_game_over_screen() -> void:
	if mode is OriginsRun:
		(mode as OriginsRun).on_game_over()
		return
	var score := int(combo.total_score)
	var rec := SaveData.submit_record("session_best_score", score)
	ui.result_panel.show_result("over", {"score": score, "combo": int(combo.best_combo), "record": rec and score > 0,
		"time_txt": CourseTracker._fmt(ui.play_time)})
	ui.play_time = 0.0

## Equipación comprada en la tienda (color de la ropa del atleta)
func apply_outfit() -> void:
	if rig and rig.human and is_instance_valid(rig.human):
		rig.human.apply_outfit(Shop.skin(Shop.equipped()))
		if suciedad: suciedad.viste()

## Precalentado de shaders. En el móvil (WebGL/Safari) cada material se compila la PRIMERA
## vez que se dibuja, y eso congela el juego entre 100 y 300 ms: el primer aterrizaje con
## partículas, el primer coleccionable, cada barrio que entra en la distancia de dibujado...
## y como la física no puede recuperar ese tiempo, los mortales salían distintos que en el
## PC. Aquí se dibuja una vez cada material (diminuto, delante de la cámara, en el menú)
## para que se compilen todos antes de jugar.
var _warm_seen := {}
func _prewarm_shaders() -> void:
	if camera == null or camera.cam == null:
		return
	var holder := Node3D.new()
	holder.name = "ShaderPrewarm"
	camera.cam.add_child(holder)
	var n := 0
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd == holder or not (nd is GeometryInstance3D):
			continue
		var mesh: Mesh = null
		if nd is MeshInstance3D:
			mesh = (nd as MeshInstance3D).mesh
		elif nd is CPUParticles3D:
			mesh = (nd as CPUParticles3D).mesh
		elif nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).multimesh:
			mesh = (nd as MultiMeshInstance3D).multimesh.mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var gi := nd as GeometryInstance3D
		var mats: Array[Material] = []
		if gi.material_override:
			mats.append(gi.material_override)
		else:
			for i in mesh.get_surface_count():
				var m: Material = null
				if nd is MeshInstance3D:
					m = (nd as MeshInstance3D).get_surface_override_material(i)
				if m == null:
					m = mesh.surface_get_material(i)
				if m:
					mats.append(m)
		for m in mats:
			var key := m.get_rid().get_id()
			if _warm_seen.has(key):
				continue
			_warm_seen[key] = true
			var w := MeshInstance3D.new()
			w.mesh = mesh
			w.material_override = m
			w.cast_shadow = gi.cast_shadow
			w.position = Vector3((n % 20 - 10) * 0.004, (n / 20 % 20 - 10) * 0.004, -0.6)
			w.scale = Vector3.ONE * (0.003 / maxf(mesh.get_aabb().size.length(), 0.01))
			holder.add_child(w)
			n += 1
	print("Shaders precalentados: ", n)
	if n == 0:
		holder.queue_free()
		return
	for i in 3:
		await get_tree().process_frame
	holder.queue_free()

## Aviso sobre la partida guardada: por encima del menú y el tiempo suficiente para leerlo
func _save_notice(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var box := CenterContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.offset_top = 14
	box.offset_bottom = 70
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	var pill := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.05, 0.1, 0.94)
	st.border_color = Color(1, 0.8, 0.1)
	st.border_width_left = 5
	st.set_corner_radius_all(6)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	pill.add_theme_stylebox_override("panel", st)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb := Label.new()
	lb.text = text
	lb.add_theme_font_size_override("font_size", 22)
	pill.add_child(lb)
	box.add_child(pill)
	var tw := layer.create_tween()
	tw.tween_interval(8.0)
	tw.tween_property(pill, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)

func start_mode(id: String) -> void:
	CreatorMode.close_silent(self)
	OriginsRun.leave(self)                # sale de la región y vuelve a montar la ciudad si hacía falta
	Origins.clear(self)
	ProcCourseHost.clear(self)            # el circuito generado anterior ya no hace falta (se monta después si toca)
	ChallengePark.clear(self)             # ni la prueba de desafío: seguía viva y devolvía al atleta a su salida
	_leave_comp()
	if mode:
		mode.stop()
	mode = GameModes.create(id)
	mode.setup(self)
	if suciedad:
		suciedad.limpiar()
		suciedad.viste()                  # la ropa rota sigue rota hasta comprar otra en el vestuario
	_prewarm_shaders.call_deferred()      # materiales nuevos del modo (marcas, metas...)
	if crowd:
		crowd.visible = true
	in_menu = false
	ui.show_main_menu(false)
	ui.show_hud(true)
	router.enabled = true
	combo.reset_all()
	flow.reset()
	_place_player(mode.spawn_key())
	mode.start()
	ui.popup(GameModes.info(id).get("title", id), Color(0.6, 1, 0.9))
	_try_resume(id)

## Partida competitiva 1 vs 1 contra `opp` ({name, cups, skill, seed, ...})
func start_comp(mode_id: String, tier: int, opp: Dictionary) -> void:
	OriginsRun.leave(self)
	Origins.clear(self)
	ProcCourseHost.clear(self)
	_leave_comp()
	if mode:
		mode.stop()
	stop_slowmo()
	if crowd:
		crowd.visible = false
		crowd.clear()
	var m := CompModes.create(mode_id)
	m.configure(tier, opp)
	mode = m
	mode.setup(self)
	in_menu = false
	ui.show_main_menu(false)
	ui.comp.close_all()
	ui.show_hud(true)
	combo.reset_all()
	flow.reset()
	mode.start()
	camera.snap()

## Final de una partida competitiva: valida y aplica las copas y muestra el resultado
func comp_finished(m: GameModes.Base, summary: Dictionary) -> void:
	var res := {}
	if summary.has("match_id") and Online.connected:
		# Partida registrada en el servidor: él valida y decide las copas
		ui.comp.show_result(m, summary, {"pending": true, "before": Cups.cups, "after": Cups.cups})
		var rep := {"result": summary.result, "my": summary.my_score, "duration": summary.duration, "progress": summary.progress}
		if bool(summary.get("online", false)):
			rep["opp_seen"] = summary.opp_score
		var d: Dictionary = await Online.report(String(summary.match_id), rep)
		res = Cups.apply_server_result(summary, d)
		if String(d.get("mine", "")) != "" and m.get("result") != null:
			m.set("result", String(d.mine))         # el servidor tiene la última palabra
		ui.comp.result.set_res(res)
		return
	if not summary.is_empty():
		res = Cups.apply_result(summary)
	ui.comp.show_result(m, summary, res)

func place_player_at(pos: Vector3, dir: Vector3) -> void:
	player.set_spawn(Transform3D(Basis(), pos), dir)
	player.respawn()
	camera.snap()

func _place_player(key: String) -> void:
	var sp: Array = level_info.spawns.get(key, level_info.spawns.freerun)
	var dir: Vector3 = sp[1]
	var xf := Transform3D(Basis(), sp[0])
	player.set_spawn(xf, dir)
	player.respawn()
	camera.snap()

## Viaje desde la pausa a la aparición de un distrito (solo fuera del competitivo).
func travel_to(key: String) -> void:
	if not level_info.spawns.has(key) or (mode and mode.is_comp()) or mode is OriginsRun:
		return
	set_paused(false)
	_place_player(key)

## Viaje desde el mapa a un punto concreto (recorrido, salto al agua, spot, destino marcado).
func travel_to_point(pos: Vector3, dir: Vector3) -> void:
	if mode and mode.is_comp():
		return
	set_paused(false)
	get_tree().paused = false
	place_player_at(pos + Vector3.UP * 0.1, dir)

func respawn_player() -> void:
	if mode and mode.is_comp():
		player.respawn()
	elif mode is OriginsRun:
		(mode as OriginsRun).restart()
	elif mode:
		_place_player(mode.spawn_key())

func set_paused(v: bool) -> void:
	if in_menu:
		return
	paused = v
	get_tree().paused = v
	ui.show_pause(v)
	if v:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and not in_menu:
		if ui.map_screen and ui.map_screen.visible:
			ui.map_screen.close()
		else:
			set_paused(not paused)
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M and not in_menu:
		if ui.map_screen and ui.map_screen.visible:
			ui.map_screen.close()
		elif not (mode and mode.is_comp()):
			ui.open_map()

# ------------------------------------------------------------------ cámara lenta

## Cámara lenta al empezar un mortal: entra rápido, se mantiene y vuelve suave a velocidad
## normal. Dura medio segundo de tiempo real.
const SLOWMO_TIME := 0.5
const SLOWMO_SCALE := 0.5
const SLOWMO_IN := 0.08
const SLOWMO_HOLD := 0.25
var slowmo_t := -1.0                  # segundos (sin escalar) desde que empezó (-1 = inactiva)

## Cámara de despegue: al despegar cualquier mortal (adelante, lado o atrás) el tiempo va al 30 %
## un instante y la cámara se abre hacia un lado para ver el giro: da tiempo a meter los
## tirabuzones justo al comienzo del mortal (el momento perfecto) sin perder la sensación de juego.
const TAKEOFF_TIME := 0.5
const TAKEOFF_SCALE := 0.45
const TAKEOFF_IN := 0.05
const TAKEOFF_HOLD := 0.22
var slowmo_kind := ""                 # "long" (cámara lenta completa) · "takeoff"

func _on_trick_started(style: String) -> void:
	if not paused and not in_menu and not camera.en_comp: camera.empieza_mortal(style)
	if slowmo_t >= 0.0 or paused or in_menu:
		return
	if mode and mode.is_comp():
		return                                   # competitivo: el tiempo corre igual para los dos
	if Settings.slow_motion:
		slowmo_kind = "long"
	elif Settings.takeoff_cam and player and player.tricks.air_time < 0.3:
		slowmo_kind = "takeoff"
		camera.takeoff_side = camera.side_for_takeoff()
	else:
		return
	slowmo_t = 0.0

func slowmo_scale(t: float) -> float:
	if slowmo_kind == "takeoff":
		if t < 0.0 or t >= TAKEOFF_TIME:
			return 1.0
		if t < TAKEOFF_IN:
			return lerpf(1.0, TAKEOFF_SCALE, t / TAKEOFF_IN)
		if t < TAKEOFF_HOLD:
			return TAKEOFF_SCALE
		var q := (t - TAKEOFF_HOLD) / (TAKEOFF_TIME - TAKEOFF_HOLD)
		return lerpf(TAKEOFF_SCALE, 1.0, q * q * (3.0 - 2.0 * q))
	if t < 0.0 or t >= SLOWMO_TIME:
		return 1.0
	if t < SLOWMO_IN:
		return lerpf(1.0, SLOWMO_SCALE, t / SLOWMO_IN)
	if t < SLOWMO_HOLD:
		return SLOWMO_SCALE
	var k := (t - SLOWMO_HOLD) / (SLOWMO_TIME - SLOWMO_HOLD)
	return lerpf(SLOWMO_SCALE, 1.0, k * k * (3.0 - 2.0 * k))

func stop_slowmo() -> void:
	slowmo_t = -1.0
	slowmo_kind = ""
	Engine.time_scale = 1.0
	camera.slowmo = 0.0
	camera.takeoff = 0.0

func _tick_slowmo(dt: float) -> void:
	if slowmo_t < 0.0 or paused:
		return                                   # en pausa el tiempo no corre
	# Tiempo de juego sin escalar (dt viene frenado por la cámara lenta): no depende del reloj
	# del dispositivo ni de lo rápido que vaya (las pruebas automáticas van más rápido que el real)
	slowmo_t += dt / maxf(Engine.time_scale, 0.01)
	var tk := slowmo_kind == "takeoff"
	if slowmo_t >= (TAKEOFF_TIME + 0.5 if tk else SLOWMO_TIME) or (tk and player and player.state != PlayerController.State.AIR):
		stop_slowmo()
		return
	var sc := slowmo_scale(slowmo_t)
	Engine.time_scale = sc
	if tk:
		# El plano lateral se queda un poco más que la cámara lenta y vuelve suave detrás
		var k := clampf(slowmo_t / 0.12, 0.0, 1.0) * (1.0 - smoothstep(TAKEOFF_HOLD, TAKEOFF_TIME + 0.5, slowmo_t))
		camera.takeoff = k
		camera.slowmo = (1.0 - sc) / (1.0 - TAKEOFF_SCALE) * 0.5
	else:
		camera.slowmo = (1.0 - sc) / (1.0 - SLOWMO_SCALE)

## Cámara lenta a golpes al girar: al llegar al primer medio giro y a cada giro completo el tiempo se frena un
## instante, para que se vea que toca decidir (soltar GIRO ahí lo clava); entre medias va a velocidad normal. Es una ayuda
## breve: cada frenazo dura como mucho TWIST_TOPE segundos reales. El del medio giro es sólo para los mortales hacia delante.
const TWIST_TOPE := 0.26                 # s reales en cada marca: un guiño, sin que el mortal se quede colgado
const TWIST_PULSO := 0.45
var twist_slow := 1.0
var _pulso := [0.0, 0.0]              # marca en curso (vueltas) y segundos reales que lleva frenada

func _tick_twist_slow(dt: float) -> void:
	if slowmo_t >= 0.0 or paused or in_menu or player == null:
		if twist_slow != 1.0:
			twist_slow = 1.0
			if slowmo_t < 0.0:
				Engine.time_scale = 1.0
		return
	var want := 1.0
	if Settings.twist_slowmo and not (mode and mode.id == "race" and mode.is_comp()) and player.state == PlayerController.State.AIR and player.tricks.twist_manual \
			and router and absf(router.intent.twist) > 0.25 and not player.twist_lock:
		var m := TrickSystem.marca(absf(player.tricks.total_twist) / TAU)
		if m == 0.5 and not player.tricks.hacia_delante():
			m = 0.0
		if m != _pulso[0]:
			_pulso = [m, 0.0]
		if m > 0.0:
			_pulso[1] += dt / maxf(Engine.time_scale, 0.01)
			# la vuelta a velocidad normal (7 por segundo) también cuenta dentro del medio segundo
			if _pulso[1] < TWIST_TOPE - (1.0 - TWIST_PULSO) / 7.0:
				want = TWIST_PULSO
	else:
		_pulso = [0.0, 0.0]
	if want == 1.0 and twist_slow == 1.0:
		return                                   # no toca el tiempo (otros efectos pueden usarlo)
	var real_dt := dt / maxf(Engine.time_scale, 0.01)
	twist_slow = move_toward(twist_slow, want, real_dt * (16.0 if want < twist_slow else 7.0))
	Engine.time_scale = twist_slow

## FOCUS MODE (RPG): el tiempo va al 60 % mientras dura, con el mismo mecanismo que la cámara
## lenta de los mortales (gestionado aquí, en un solo sitio; nunca en competitivo ni en pausa).
## Si otra cámara lenta está activa, manda esa.
const FOCUS_SCALE := 0.6
var focus_slow := 1.0

## Media vuelta de cine: el juego espera, cargado, a que la cámara llegue detrás; al salir vuelve de golpe a su velocidad
var giro_slow := 1.0
func _tick_giro_cine(dt: float) -> void:
	if camera == null or camera.nitro == null or paused: return
	camera.nitro.con_cine = not in_menu and slowmo_t < 0.0 and twist_slow == 1.0 and focus_slow == 1.0 and not (mode and mode.is_comp())
	if camera.nitro.cine.is_empty() and giro_slow == 1.0: return
	var real_dt := dt / maxf(Engine.time_scale, 0.01)
	var want := camera.nitro.ritmo(real_dt) if not in_menu else 1.0
	giro_slow = want if want >= 1.0 else move_toward(giro_slow, want, real_dt * 9.0)
	if slowmo_t < 0.0 and twist_slow == 1.0: Engine.time_scale = giro_slow

func _tick_focus(dt: float) -> void:
	var want := FOCUS_SCALE if rpg and rpg.focus_active and not paused and not in_menu and not (mode and mode.is_comp()) else 1.0
	if want == 1.0 and focus_slow == 1.0:
		return
	var real_dt := dt / maxf(Engine.time_scale, 0.01)
	focus_slow = move_toward(focus_slow, want, real_dt * 3.0)
	if slowmo_t < 0.0 and twist_slow == 1.0:
		Engine.time_scale = focus_slow
		camera.slowmo = (1.0 - focus_slow) / (1.0 - FOCUS_SCALE) * 0.6

# ------------------------------------------------------------------ seguir donde estabas
## Si el navegador recarga la página (en iPhone, Safari la cierra sin avisar cuando le falta
## memoria), al volver a entrar en el mismo modo el atleta aparece donde estaba. Se guarda la
## posición cada RESUME_EVERY segundos mientras está de pie en el suelo, y vale RESUME_MAX_AGE.
const RESUME_EVERY := 12.0
const RESUME_MAX_AGE := 3600
var _resume_t := 0.0

func _resume_enabled() -> bool:
	return DisplayServer.get_name() != "headless"

func _tick_resume(dt: float) -> void:
	if not _resume_enabled() or mode == null or mode.is_comp() or mode is OriginsRun or ChallengePark.current != null or ProcCourseHost.current != null:
		return                                   # dentro de una prueba no: al volver al entrenamiento te mandaría a ella
	_resume_t += dt
	if _resume_t < RESUME_EVERY:
		return
	if player.state != PlayerController.State.GROUND or not player.is_on_floor():
		return
	_resume_t = 0.0
	var p := player.global_position
	SaveData.records["resume"] = {"v": 2, "mode": mode.id, "x": p.x, "y": p.y, "z": p.z, "yaw": player.camera_yaw, "t": int(Time.get_unix_time_from_system())}
	SaveData.save()

func _try_resume(id: String) -> void:
	if not _resume_enabled():
		return
	var r = SaveData.records.get("resume", null)
	if not (r is Dictionary) or str(r.get("mode", "")) != id or int(r.get("v", 0)) < 2:      # las de antes podían estar dentro de una prueba
		return
	if int(Time.get_unix_time_from_system()) - int(r.get("t", 0)) > RESUME_MAX_AGE:
		return
	var yaw := float(r.get("yaw", 0.0))
	place_player_at(Vector3(float(r.x), float(r.y) + 0.1, float(r.z)), Vector3(-sin(yaw), 0, -cos(yaw)))
	ui.popup("Sigues donde lo dejaste", Color(0.6, 1, 0.9))

# ------------------------------------------------------------------ diagnóstico de recargas (web)
## En el navegador, cada 5 s se apunta en localStorage cuánto llevas jugando y cuánta memoria usa el
## juego. Si la pestaña se cierra sola (Safari en iPhone la mata sin avisar cuando falta memoria y
## la vuelve a abrir), al volver a entrar no hubo «pagehide» y se enseña lo apuntado: así se sabe
## a qué minuto y con cuánta memoria ocurrió.
const DIAG_EVERY := 5.0
var _diag_t := 0.0
var _diag_play := 0.0
var last_reload_report := ""

func _diag_start() -> void:
	if not OS.has_feature("web"):
		return
	var js := """(function(){var r={};try{r.hb=localStorage.getItem('freerun_hb')||'';r.clean=localStorage.getItem('freerun_clean')||'1';
r.bg=localStorage.getItem('freerun_bg')||'0';localStorage.setItem('freerun_clean','0');localStorage.setItem('freerun_bg','0');}catch(e){}
if(!window.__frDiag){window.__frDiag=1;window.addEventListener('pagehide',function(){try{localStorage.setItem('freerun_clean','1')}catch(e){}});
document.addEventListener('visibilitychange',function(){try{localStorage.setItem('freerun_bg',document.hidden?'1':'0')}catch(e){}});}
return JSON.stringify(r);})()"""
	var res = JavaScriptBridge.eval(js, true)
	if not (res is String):
		return
	var r = JSON.parse_string(res)
	if not (r is Dictionary) or str(r.get("clean", "1")) == "1" or str(r.get("hb", "")) == "":
		return
	var hb = JSON.parse_string(str(r.hb))
	if not (hb is Dictionary):
		return
	if int(Time.get_unix_time_from_system()) - int(hb.get("t", 0)) > 1800:
		return
	last_reload_report = "La página se recargó sola: llevabas %.1f min · memoria %d MB (pico %d) · vídeo %d MB · %d FPS · %s%s · v%s" % [
		float(hb.get("min", 0.0)), int(hb.get("mem", 0)), int(hb.get("peak", 0)), int(hb.get("vmem", 0)), int(hb.get("fps", 0)),
		str(hb.get("where", "")), " · con la app en segundo plano" if str(r.get("bg", "0")) == "1" else "", str(hb.get("v", ""))]
	SaveData.records["last_reload"] = last_reload_report
	SaveData.save()
	_diag_send(hb, str(r.get("bg", "0")) == "1")
	# se queda un minuto en pantalla, para que dé tiempo a hacerle una captura (y sigue en el menú de pausa)
	ui.popup(last_reload_report, Color(1, 0.75, 0.4), 60.0)

## Manda el informe de la recarga al servidor del modo online (sin datos personales: minutos,
## memoria, FPS, zona, versión y navegador) para poder ver qué la provoca sin pedir capturas.
func _diag_send(hb: Dictionary, bg: bool) -> void:
	var info = JavaScriptBridge.eval("JSON.stringify({ua:navigator.userAgent,dpr:window.devicePixelRatio,w:screen.width,h:screen.height,standalone:!!(navigator.standalone||matchMedia('(display-mode: standalone)').matches)})", true)
	var data := hb.duplicate()
	data["bg"] = bg
	data["quality"] = Settings.graphics_preset
	var pi = JSON.parse_string(str(info)) if info is String else null
	if pi is Dictionary:
		data.merge(pi)
	for k in 8:
		await get_tree().create_timer(5.0).timeout
		if Online.connected:
			var d: Dictionary = await Online.api("diag", {"data": data})
			if not d.has("error"):
				return

## Memoria en uso (MB). En la web publicada Godot siempre da 0: se mide la de la página (nunca baja,
## así que también es el pico); la expone el script de export_presets.cfg (html/head_include).
static func _mem_mb() -> int:
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("window.__frheap?Math.round(window.__frheap()/1048576):0", true)
		return int(v) if v != null else 0
	return int(OS.get_static_memory_usage() / 1048576)

func _tick_diag(dt: float) -> void:
	if not OS.has_feature("web"):
		return
	_diag_play += dt
	_diag_t += dt
	if _diag_t < DIAG_EVERY:
		return
	_diag_t = 0.0
	var where := "menú" if in_menu else (mode.id if mode else "")
	if ui.map_screen and ui.map_screen.visible:
		where += " · mapa abierto"
	var hb := {"t": int(Time.get_unix_time_from_system()), "min": snappedf(_diag_play / 60.0, 0.1),
		"mem": _mem_mb(), "peak": _mem_mb(),
		"vmem": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		"fps": int(Engine.get_frames_per_second()), "where": where, "v": GameUI.VERSION,
		"pos": str(player.global_position.snapped(Vector3.ONE)) if player and not in_menu else "",
		"scale": snappedf(get_viewport().scaling_3d_scale, 0.01)}
	JavaScriptBridge.eval("try{localStorage.setItem('freerun_hb'," + JSON.stringify(JSON.stringify(hb)) + ")}catch(e){}", true)

## Medidor de rendimiento (Ajustes → «Medir rendimiento»): 60 s de juego normal en el
## dispositivo real y al final el informe (PerfPanel).
var perf := PerfMeter.new()

func start_perf_measure(secs := PerfMeter.DURATION) -> void:
	var ws := DisplayServer.window_get_size()
	var dev := OS.get_name()
	if OS.has_feature("web"):
		var ua = JavaScriptBridge.eval("navigator.userAgent", true)
		dev = String(ua) if ua != null else "Web"
	perf.start({"version": GameUI.VERSION, "date": Time.get_datetime_string_from_system(false, true),
		"device": dev, "mobile": Settings.is_mobile(), "screen": "%d×%d" % [ws.x, ws.y],
		"quality": ["Baja", "Media", "Alta"][clampi(Settings.graphics_preset, 0, 2)],
		"mode": mode.id if mode else "", "fps_target": Settings.fps_target}, secs)

func _tick_perf() -> void:
	if not perf.active:
		return
	if in_menu or get_tree().paused:
		perf.hold()
		ui.perf_panel.set_measuring(false)
		return
	var z := ""
	if player:
		z = String(DistrictBuilder.district_at(player.global_position).get("name", ""))
	var done := perf.tick(-1.0, {"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"scale": get_viewport().scaling_3d_scale, "fps_target": Settings.fps_target, "zone": z})
	ui.perf_panel.set_measuring(perf.active, perf.duration - perf.elapsed)
	if done:
		var r := perf.report()
		r["mem_mb"] = _mem_mb()
		r["vmem_mb"] = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		set_paused(true)
		ui.show_pause(false)
		ui.perf_panel.show_report(r)

func _process(dt: float) -> void:
	_tick_perf()
	if not in_menu:
		ui.update_flow(flow.value, flow.is_flowing())      # una vez por imagen (iba en cada paso de física: 5 o 6 por imagen en el móvil)
	_tick_diag(dt)
	camera.en_comp = mode != null and mode.is_comp()
	_tick_slowmo(dt)
	if not in_menu:
		_tick_resume(dt)
	if Engine.time_scale > 0.99:
		_tick_resolution(dt)
	_tick_twist_slow(dt)
	_tick_focus(dt)
	_tick_giro_cine(dt)
	if in_menu:
		_menu_orbit += dt * 0.08
		camera.yaw = _menu_orbit
		camera.pitch = -0.25
		return
	var S := PlayerController.State
	ui.touch.air_mode = player.state in [S.AIR, S.WALLRUN, S.WALLCLIMB, S.VAULT] or (player.state == S.HANG and bool(player.hang.get("bar", false)))
	ui.touch.one_foot_on = player.one_foot_q
	ui.touch.rebote = 1.0 - player.land_timer / PlayerController.BOTE_BIEN if player.rebote_abierto() else 0.0
	# Con controles táctiles el atleta se encuadra en el hueco libre entre los joysticks
	camera.frame_target = Vector2(0.56 if Settings.left_handed else 0.44, 0.42) if ui.touch.is_visible_in_tree() and Settings.camera_framing else Vector2(0.5, 0.5)
	var tw: float = player.tricks.rate.get("twist", 0.0) if player.state == S.AIR else 0.0
	ui.touch.twist_rate_ui = clampf(tw / maxf(Settings.twist_max_speed, 1.0), -1.0, 1.0)
	if absf(ui.touch.twist_rate_ui) > 0.03 or absf(tw) < 0.01:
		ui.touch.queue_redraw()
	if mode:
		mode.tick(dt)
		var title: String = GameModes.info(mode.id).get("title", "") if not mode.is_comp() else CompData.MODE_INFO[mode.id].title
		ui.update_hud(combo, player, mode.status_text(), title, mode.extra_button())
		if mode.is_comp():
			ui.comp.update_match(mode)

func _physics_process(dt: float) -> void:
	if in_menu:
		return
	var busy := player.state in [PlayerController.State.AIR, PlayerController.State.VAULT, PlayerController.State.WALLRUN,
		PlayerController.State.WALLCLIMB, PlayerController.State.HANG, PlayerController.State.CLIMB_UP, PlayerController.State.ROLL, PlayerController.State.SKILL]
	combo.tick(dt, busy, player.speed())
	flow.tick(dt, busy or player.speed() > 2.5)
	player.flow_boost = flow.boost()

# ------------------------------------------------------------------ eventos

func _on_move(name: String, quality: float, info: Dictionary) -> void:
	SaveData.add_stat("move_" + name)
	if name in ["Backflip", "Gainer"] and Settings.backflips_done() == Settings.BACKFLIP_REAL_UNLOCK:
		ui.popup("¡Desbloqueado: backflip de captura real! Actívalo en Ajustes", Color(1, 0.85, 0.3))
	if info.get("dive", false):
		# Dive Kong: distancia del despegue al muro y récord personal (para ir alargándola)
		var dist := float(info.distance)
		var best := float(SaveData.get_record("dive_kong_m", 0.0))
		var rec := SaveData.submit_record("dive_kong_m", dist)
		ui.show_landing("%s  %.1f m%s" % [MoveNames.es(name).to_upper(), dist,
			"  ·  ¡RÉCORD!" if rec and best > 0.0 else "  (récord %.1f m)" % maxf(best, dist)], Color(1, 0.85, 0.3))
	if name == "Perfect Bonus":
		var lv := int(info.get("level", 1))
		ui.popup("RECEPCIÓN PERFECTA  ·  +ALTURA  +GIRO%s" % ("  x%d" % lv if lv > 1 else ""), Color(1, 0.85, 0.25))
	combo.add_move(name, quality, info)
	flow.on_move(name, quality, info)
	if mode:
		mode.on_move(name, quality, info)

## Momento del rebote entre mortales: se le dice al jugador si acertó o por qué lado falló.
func _on_ritmo(como: String, seguidos: int) -> void:
	match como:
		"bien":
			ui.show_landing("¡A TIEMPO!" if seguidos < 2 else "¡A TIEMPO! ×%d" % seguidos, Color(0.45, 1.0, 0.6))
			Settings.vibrate(18)
		"pronto": ui.show_landing("PRONTO · SIN GIRO", Color(1, 0.6, 0.3))
		"tarde": ui.show_landing("TARDE · SIN ALTURA", Color(1, 0.6, 0.3))

func _on_landed(result: Dictionary) -> void:
	var q: String = result.quality
	var trick: Dictionary = result.trick
	flow.on_land(q, not trick.is_empty(), result.hard)
	if not trick.is_empty() or q == "crash" or result.hard:
		match q:
			"perfect": ui.show_landing("¡PERFECTO!", Color(1, 0.85, 0.2))
			"clean": ui.show_landing("LIMPIO", Color(0.8, 0.95, 1))
			"sloppy":
				ui.show_landing("FORZADO", Color(1, 0.75, 0.3))
				combo.penalize(0.5)
			"crash": ui.show_landing("¡CAÍDA!", Color(1, 0.35, 0.3))
		if result.hard and q != "crash":
			Settings.vibrate(35)
			ui.show_landing("RECEPCIÓN DURA — rueda al caer (botón RODAR / Ctrl)", Color(1, 0.6, 0.3))
	if mode:
		mode.on_land(result)

func _on_bailed(reason: String) -> void:
	if mode:
		mode.on_bail(reason)
	combo.bail()
	flow.on_land("crash", false, false)
	SaveData.add_stat("bails")
	Settings.vibrate(70)

func _on_water(result: Dictionary) -> void:
	if mode:
		mode.on_water(result)
	if mode == null or mode.id != "water":
		combo.bank()

func _on_respawned() -> void:
	stop_slowmo()
	if combo.active:
		combo.bank()
	if mode:
		mode.on_respawn()

func _on_banked(points: int, summary: Dictionary) -> void:
	if points <= 0:
		return
	var txt := "+%d" % points
	if summary.moves >= 3:
		txt += "   (%d movimientos, %d distintos)" % [summary.moves, summary.unique]
	ui.popup(txt, Color(1, 0.88, 0.3))
	if mode:
		mode.on_combo_banked(points)

func _on_combo_bailed(lost: int) -> void:
	if lost > 0:
		ui.popup("Combo perdido (-%d)" % lost, Color(1, 0.4, 0.35))
