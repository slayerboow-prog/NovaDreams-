class_name SaltoRun
extends OriginsRun
## ORIGINS · EL SALTO ENTRE UNIVERSOS. El cubo se abre en el comedor de Sebastián y arrastra a Máximo por una dimensión tras otra.
## Cada portal es una ventana de verdad: por el hueco se ve, en directo, el mundo siguiente, y se entra en él corriendo, sin cortes.
##
## Cómo está hecho: el mundo que se pisa vive en el juego; el siguiente se levanta en su mismo sitio pero en otro espacio (un
## SubViewport con su propio mundo, su cielo y sus soles), y una segunda cámara, calcada de la del jugador, lo pinta dentro del
## hueco. Al cruzar el cristal, ese mundo pasa al espacio del juego y el anterior desaparece: la imagen del centro no cambia.

const REG := "origins_salto"
## Entre mundo y mundo siempre está El Entre: unas veces se cae, otras se cruza a nivel
const ORDEN := ["casa", "entre", "soles", "puente", "hielo", "vuelta"]
const BASE := Vector3(0.0, 400.0, 0.0)
const MONEDAS := 150
const PX := 250

var dims: Array[Dimension] = []
var n := 0
var act: Dimension
var sig: Dimension
var portal: PortalCristal
var vp: SubViewport
var ojo: Camera3D
var charla: DialogoMision
var cruces := 0
var _fl: ShaderMaterial
var _capa: CanvasLayer
var _antes := {}
var _lado := 1.0
var _fin_t := -1.0
var _hecho := false

func _init() -> void:
	id = "salto"
	phase = "salto"

static func hecho() -> Dictionary:
	var s = SaveData.records.get(REG, null)
	return s if s is Dictionary else {}

static func resumen() -> String:
	var s := hecho()
	if s.is_empty():
		return "NUEVA AVENTURA"
	return "COMPLETADO" if bool(s.get("done", false)) else "EMPEZADO"

static func entrar(g: Node) -> SaltoRun:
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
	var s := SaltoRun.new()
	OriginsRun.active = s
	s.setup(g)
	if g.crowd:
		g.crowd.visible = false
	s._levanta()
	RuinasPaquete.montada()
	g.mode = s
	g.in_menu = false
	g.ui.show_main_menu(false)
	g.ui.show_hud(true)
	g.router.enabled = true
	g.combo.reset_all()
	g.flow.reset()
	CameraRig.far_dist = 1400.0
	g.camera.cam.make_current()
	s.hud = OriginsHud.new()
	s.hud.attach(s)
	s.charla = DialogoMision.new()               # la caja de diálogo de la campaña, con los textos de esta misión
	s.charla.ocupado = s.hud.dialogo.ocupado
	s.charla.quieto = s.hud.dialogo.quieto
	s.hud.dialogo.queue_free()
	s.hud.dialogo = s.charla
	s.hud._layer.add_child(s.charla)
	s._pon_destello()
	s.cp = s._control(0)
	s._go(s.cp)
	s.hud.objective(s.act.titulo, s.act.meta)
	s.hud.title_card("EL SALTO ENTRE UNIVERSOS", "Origins · Barcelona")
	s.charla.di("s_casa")
	var st := hecho().duplicate(true)
	st.veces = int(st.get("veces", 0)) + 1
	SaveData.records[REG] = st
	g._prewarm_shaders.call_deferred()
	return s

# ------------------------------------------------------------------ montar y quitar

func _levanta() -> void:
	Guion.lee(SaltoGuion.TEXTO, "salto", Guion._todo)
	root = Node3D.new()
	root.name = "Salto"
	game.add_child(root)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.size = Vector2i(64, 64)
	root.add_child(vp)
	ojo = Camera3D.new()
	vp.add_child(ojo)
	ojo.current = true
	for k: String in ORDEN:
		var d := _crea(k)
		d.name = k.capitalize()
		d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		d.levanta()
		dims.append(d)
	var fb := game.get_node_or_null("Feedback") as Feedback
	if fb and not fb.sounds.has("cristal"):
		fb.add_rotos()
	_antes = {"env": game.env.environment, "sol": game.sun.visible}
	game.sun.visible = false
	game.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED
	n = 0
	act = dims[0]
	act.position = BASE
	root.add_child(act)
	game.env.environment = act.env
	act.pisado(true)
	_prepara()

func _crea(k: String) -> Dimension:
	match k:
		"soles": return DimSoles.new()
		"entre": return DimEntre.new()
		"puente":
			var e := DimPuente.new()
			e.variante = 1
			return e
		"hielo": return DimHielo.new()
		"vuelta":
			var c := DimCasa.new()
			c.vuelta = true
			return c
	return DimCasa.new()

## Levanta el mundo siguiente detrás del cristal, en su propio espacio, y cuelga el portal en su sitio (todavía cerrado)
func _prepara() -> void:
	sig = null
	portal = null
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if n + 1 >= dims.size():
		return
	sig = dims[n + 1]
	var de_pie := act.portal_giro.is_equal_approx(Basis()) and sig.llegada_pie != Vector3.INF
	sig.position = act.position + act.salida - (sig.llegada_pie if de_pie else sig.llegada)
	vp.add_child(sig)
	ojo.environment = sig.env
	portal = PortalCristal.new()
	root.add_child(portal)
	portal.position = act.position + act.salida
	portal.basis = act.portal_giro
	portal.monta(act.portal_escala, act.portal_suelo, 41 + n * 7)
	portal.vista(vp.get_texture())
	_lado = 1.0

func _pon_destello() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 5
	game.add_child(_capa)
	var q := ColorRect.new()
	q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fl = ShaderMaterial.new()
	_fl.shader = load("res://shaders/salto/destello.gdshader")
	_fl.set_shader_parameter("fuerza", 0.0)
	q.material = _fl
	_capa.add_child(q)

func _teardown() -> void:
	SaveData.save()
	player.guia = Vector3.INF
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	for d in dims:
		if is_instance_valid(d) and not d.is_inside_tree():
			d.free()
	dims.clear()
	if is_instance_valid(_capa):
		_capa.queue_free()
	if is_instance_valid(hud):
		hud.close()
	DimObra.suelta_todo()
	game.env.environment = _antes.env
	game.sun.visible = _antes.sol
	game.atmosphere.process_mode = Node.PROCESS_MODE_INHERIT
	game.atmosphere._applied.clear()
	CameraRig.far_dist = 400.0

# ------------------------------------------------------------------ puntos de control y caídas

func _control(i: int) -> Array:
	var c: Array = act.controles[i]
	return [act.position + (c[0] as Vector3), c[1]]

func restart() -> void:
	finished = false
	if act == null:
		return
	act.rehace()
	_go(cp)
	hud.objective(act.titulo, act.meta)

func _fall() -> void:
	if _busy:
		return
	falls += 1
	_fade(func():
		act.rehace()
		_go(cp))

## Lo ha cogido algo (el alud): vuelve al último punto de control
func caido() -> void:
	_fall()

func tiembla(f: float, tono := 1.0) -> void:
	_sfx("quake", clampf(f, 0.2, 1.0), tono)
	hud.shake(f)
	if f > 0.6:
		Settings.vibrate(80)

# ------------------------------------------------------------------ cada fotograma

func tick(dt: float) -> void:
	if not is_instance_valid(root) or game.in_menu or act == null:
		return
	run_t += dt
	var p: Vector3 = player.global_position
	var lp := p - act.position
	act.vive(dt, lp, self)
	_mira_portal(p)
	if act == null or _busy:
		return
	lp = p - act.position
	if player.state == PlayerController.State.GROUND:
		for i in act.controles.size():
			var c := _control(i)
			var d: Vector3 = (c[0] as Vector3) - p
			if cp[0] != c[0] and Vector2(d.x, d.z).length() < 3.0 and absf(d.y) < 1.2:
				cp = c
				if i > 0:
					hud.flash("PUNTO DE CONTROL")
	if lp.y < act.caida:
		_fall()
	if _fin_t >= 0.0 and not _hecho:
		_fin_t += dt
		if _fin_t > 2.0 and not charla.hablando():
			_acaba()

func _mira_portal(p: Vector3) -> void:
	if portal == null or portal.roto:
		return
	var c := p + Vector3.UP * 0.9
	var d := portal.global_position.distance_to(c)
	if not portal.abierto and d < act.abre_a:
		portal.abrir()
		_sfx("cristal", 1.0, 0.62)
		_sfx("whoosh", 0.8, 0.5)
		hud.shake(0.35)
	var cam := game.get_viewport().get_camera_3d()
	var pinta: bool = portal.abierto and portal.ve > 0.0 and cam != null and portal.lado(cam.global_position) > -0.5 and d < 160.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if pinta else SubViewport.UPDATE_DISABLED
	if pinta:
		_mueve_ojo(cam)
	var l: float = portal.lado(c)
	# en el comedor, el desgarro tira de quien se acerca
	if act is DimCasa and portal.ve > 0.5 and d < 2.6 and l > 0.0:
		var h := portal.global_position - p
		h.y = 0.0
		player.guia = h.normalized()
		charla.di("s_tira", true)
	if portal.abierto and portal.abre > 0.9 and _lado > 0.0 and l <= 0.0 and portal.dentro(c):
		_cruza()
		return
	_lado = l

## La segunda cámara: calcada de la del jugador. Recorta todo lo que quede antes del cristal.
func _mueve_ojo(cam: Camera3D) -> void:
	var v := game.get_viewport()
	var k: float = v.scaling_3d_scale * (0.75 if Settings.is_mobile() else 1.0)
	var s := Vector2i((Vector2(v.size) * k).max(Vector2(64, 64)))
	if vp.size != s:
		vp.size = s
	ojo.global_transform = cam.global_transform
	ojo.fov = cam.fov
	ojo.far = cam.far
	ojo.h_offset = cam.h_offset
	ojo.v_offset = cam.v_offset
	var inv := cam.global_transform.affine_inverse()
	var m := INF
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		m = minf(m, -(inv * portal.to_global(Vector3(q.x * portal.semi.x * 1.15, q.y * portal.semi.y * 1.15, 0.0))).z)
	ojo.near = clampf(m - 0.25, 0.06, 300.0)

## Ha atravesado el cristal: el mundo de detrás pasa a ser el que se pisa
func _cruza() -> void:
	var viejo := act
	var grande: bool = portal.e > 1.2
	portal.revienta()
	portal = null
	vp.remove_child(sig)
	root.add_child(sig)
	root.remove_child(viejo)
	viejo.queue_free()
	act = sig
	n += 1
	cruces += 1
	game.env.environment = act.env
	act.pisado(true)
	player.guia = Vector3.INF
	if player.global_position.y < act.position.y + act.suelo:
		player.global_position.y = act.position.y + act.suelo + 0.02
	_fl.set_shader_parameter("fuerza", 1.0)
	_fl.set_shader_parameter("lleno", 0.0 if grande else 1.0)
	var t := root.create_tween().set_parallel(true)
	t.tween_method(func(x: float): _fl.set_shader_parameter("fuerza", x), 1.0, 0.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if not grande:
		t.tween_method(func(x: float): _fl.set_shader_parameter("lleno", x), 1.0, 0.0, 0.5).set_ease(Tween.EASE_IN)
	_sfx("cristal", 1.0, 0.8)
	_sfx("whoosh", 1.0, 0.7)
	hud.shake(0.5)
	Settings.vibrate(60)
	cp = _control(0)
	hud.objective(act.titulo, act.meta)
	if act.meta != "":
		hud.flash(act.titulo)
	charla.di("s_" + ORDEN[n], true)
	_prepara()
	if sig == null:
		_fin_t = 0.0

func _acaba() -> void:
	_hecho = true
	var s := hecho().duplicate(true)
	var primera := not bool(s.get("done", false))
	s.done = true
	s.time = minf(run_t, float(s.get("time", INF)))
	s.falls = falls
	SaveData.records[REG] = s
	if primera:
		SaveData.add_coins(MONEDAS)
		SaveData.add_xp(PX)
	SaveData.save()
	_sfx("chime", 0.9, 1.2)
	hud.title_card("EL SALTO ENTRE UNIVERSOS", "Completado" + ("   +%d MONEDAS   +%d XP" % [MONEDAS, PX] if primera else ""))
	hud.objective("OTRA VEZ EN CASA", "Sal al menú cuando quieras")

## Fogonazo por los bordes de la pantalla
func destello(f: float, dura := 0.5) -> void:
	_fl.set_shader_parameter("lleno", 0.0)
	root.create_tween().tween_method(func(x: float): _fl.set_shader_parameter("fuerza", x), f, 0.0, dura).set_ease(Tween.EASE_OUT)

func on_move(nombre: String, q: float, _info: Dictionary) -> void:
	if act:
		act.truco(nombre, q)

func goal() -> String:
	return act.meta if act else ""

func marker() -> Variant:
	if portal != null and not portal.roto and portal.abierto:
		return portal.global_position
	return null

func on_combo_banked(points: int) -> void:
	SaveData.submit_record("origins_best_combo", points)
