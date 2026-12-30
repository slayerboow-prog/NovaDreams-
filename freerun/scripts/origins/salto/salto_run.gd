class_name SaltoRun
extends OriginsRun
## ORIGINS · EL SALTO ENTRE UNIVERSOS. El cubo se abre en el comedor de Sebastián y arrastra a Máximo por una dimensión tras otra.
## Cada portal es una ventana de verdad: por el hueco se ve, en directo, el mundo siguiente, y se entra en él corriendo, sin cortes.
##
## Cómo está hecho: el mundo que se pisa vive en el juego; el siguiente se levanta en su mismo sitio pero en otro espacio (un
## SubViewport con su propio mundo, su cielo y sus soles), y una segunda cámara, calcada de la del jugador, lo pinta dentro del
## hueco. Al cruzar el cristal, ese mundo pasa al espacio del juego y el anterior desaparece: la imagen del centro no cambia.

const REG := "origins_salto"
## Entre mundo y mundo siempre está El Entre, y cada vez es de una clase, a suertes: la caída con la mole, el puente de cristal
## que se cruza a nivel, los templos por los que se baja de ruina en ruina…
const ENTRES := ["entre", "puente", "templos"]
static var fuerza: Array = []            # las pruebas eligen aquí qué dos salen
var orden: Array[String] = []            # los mundos de esta partida, en orden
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
var cine: Camera3D                       # cámara de cine: la caída vista desde arriba y el aterrizaje de película
var _cine := false
var _yaw_fijo := false                   # mientras manda la cámara de cine, el mando se lee mirando al frente
var _velo: ColorRect
var _humano_antes: HumanModel            # el aspecto que traía el jugador (se le devuelve al salir)
var sebas: Companero                     # Sebastián, que viene contigo
var titulo: TituloCine                   # rótulos de película
var pelicula: Pelicula                   # el director de las escenas de película
var _luz_cara: OmniLight3D
var _velo_a := 0.0
var _at := {}                            # aterrizaje de película en curso
const T_MORTAL := 0.82                  # lo que tarda el mortal de entrada del atleta, con un pelo de margen
var _pre := {}                           # la escena de antes del portal: mortal y cámara, solos
var _mc := {}                            # el mando lo lleva una escena
var _mc_antes := Callable()
var _fl: ShaderMaterial
var _capa: CanvasLayer
var _antes := {}
var _lado := 1.0
var _fin_t := -1.0
var _hecho := false

func _init() -> void:
	id = "salto"
	phase = "salto"

## Lo propio de cada misión de la historia. Las demás heredan de esta (portales, cámara de cine, compañero, rótulos, puntos de
## control) y cambian solo esto: su registro, su nombre, su guion, sus mundos y cómo se despide.
## Dónde se pone el primer mundo. Un mapa abierto con sus propias medidas (Barcelona) va en el origen
func _base() -> Vector3:
	return BASE

func _reg() -> String:
	return REG

func _nombre() -> String:
	return "EL SALTO ENTRE UNIVERSOS"

func _texto() -> String:
	# frases todavía sin aprobar: se prueban desde una carpeta que no se sube ni se exporta
	var extra := ""
	if FileAccess.file_exists("res://_privado/escenas_sin_aprobar.txt"):
		extra = "\n" + FileAccess.get_file_as_string("res://_privado/escenas_sin_aprobar.txt")
	return SaltoGuion.TEXTO + extra

func _mundos() -> Array[String]:
	var e := ENTRES.duplicate()
	e.shuffle()
	if fuerza.size() >= 2:
		e = fuerza.duplicate()
	var out: Array[String] = ["casa", String(e[0]), "soles", String(e[1]), "hielo", "vuelta"]
	return out

func _primera() -> String:
	return "s_casa"

func _premio() -> Vector2i:
	return Vector2i(MONEDAS, PX)

func _despedida() -> Array:
	return ["OTRA VEZ EN CASA", "Sal al menú cuando quieras"]

## La misión ha llegado a su final (lo dice el mundo cuando no acaba en un portal)
func termina() -> void:
	if _fin_t < 0.0:
		_fin_t = 0.0

static func hecho() -> Dictionary:
	return hecho_de(REG)

static func hecho_de(reg: String) -> Dictionary:
	var s = SaveData.records.get(reg, null)
	return s if s is Dictionary else {}

static func resumen_de(reg: String) -> String:
	var s := hecho_de(reg)
	if s.is_empty():
		return "NUEVA AVENTURA"
	return "COMPLETADO" if bool(s.get("done", false)) else "EMPEZADO"

static func resumen() -> String:
	var s := hecho()
	if s.is_empty():
		return "NUEVA AVENTURA"
	return "COMPLETADO" if bool(s.get("done", false)) else "EMPEZADO"

static func entrar(g: Node) -> SaltoRun:
	return empieza(g, SaltoRun.new())

## Arranca una misión de la historia hecha con esta base
static func empieza(g: Node, s: SaltoRun) -> SaltoRun:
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
	s.titulo.muestra(s.act.titulo, s._nombre())
	s.son("titulo", [], 0.8)
	s.charla.di(s._primera())
	var st := hecho_de(s._reg()).duplicate(true)
	st.veces = int(st.get("veces", 0)) + 1
	SaveData.records[s._reg()] = st
	g._prewarm_shaders.call_deferred()
	return s

# ------------------------------------------------------------------ montar y quitar

func _levanta() -> void:
	Guion.lee(_texto(), id, Guion._todo)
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
	cine = Camera3D.new()
	cine.far = 1400.0
	root.add_child(cine)
	game.get_tree().physics_frame.connect(_antes_de_mover)
	if player.has_signal("truco_en_el_aire"):
		player.connect("truco_en_el_aire", _truco_en_el_aire)
	orden = _mundos()
	for k: String in orden:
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
	act.position = _base()
	root.add_child(act)
	game.env.environment = act.env
	act.pisado(true)
	_prepara()
	_viste_a_maximo()
	sebas = Companero.new()
	sebas.name = "Companero"
	root.add_child(sebas)
	sebas.monta(game)

## En Origins quien juega es Máximo. Si en este aparato está cargado el personaje privado de Sebastián (su cara y su ropa),
## ese es Sebas: lo lleva el compañero, y el jugador viste el atleta de todos mientras dura la misión.
func _viste_a_maximo() -> void:
	var rig: BodyRig = game.rig
	var prueba := OS.get_environment("FR_PRUEBA_MAXIMO") == "1"          # para probar el cambio sin el archivo privado
	if rig == null or rig.human == null or not (rig.human.mio or prueba):
		return
	var h := HumanModel.new()
	h.name = "HumanMaximo"
	rig.body.add_child(h)
	h.wrists = rig.wrists
	if not h.build(rig.joints, HumanModel.NUEVO if rig.human.mio else HumanModel.MODEL):
		h.queue_free()
		return
	_humano_antes = rig.human
	_humano_antes.visible = false
	_humano_antes.process_mode = Node.PROCESS_MODE_DISABLED
	rig.human = h
	game.apply_outfit()

func _devuelve_aspecto() -> void:
	if not is_instance_valid(_humano_antes) or not is_instance_valid(game.rig):
		return
	var h: HumanModel = game.rig.human
	game.rig.human = _humano_antes
	_humano_antes.visible = true
	_humano_antes.process_mode = Node.PROCESS_MODE_INHERIT
	_humano_antes = null
	if is_instance_valid(h):
		h.queue_free()
	game.apply_outfit()

func _crea(k: String) -> Dimension:
	match k:
		"soles": return DimSoles.new()
		"hielo": return DimHielo.new()
		"entre", "puente", "templos":
			var e: DimEntre = DimEntre.new() if k == "entre" else (DimPuente.new() if k == "puente" else DimTemplos.new())
			e.variante = 0 if orden.find(k) == 1 else 1              # el segundo Entre de la partida, de otro color
			return e
		"vuelta":
			var c := DimCasa.new()
			c.vuelta = true
			return c
	return DimCasa.new()

## Levanta el mundo siguiente detrás del cristal, en su propio espacio, y cuelga el portal en su sitio (todavía cerrado)
func _prepara() -> void:
	SaltoSonido.ambiente(game, orden[n] if n < orden.size() else "")       # lo que se oye en este mundo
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
	_velo = ColorRect.new()
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.color = Color(0.75, 0.45, 1.0, 0.0)
	_capa.add_child(_velo)
	titulo = TituloCine.new()
	_capa.add_child(titulo)
	pelicula = Pelicula.new()
	pelicula.run = self
	_capa.add_child(pelicula)

func _teardown() -> void:
	SaveData.save()
	SaltoSonido.calla(game)
	if is_instance_valid(pelicula) and pelicula.activa:
		pelicula._fin = Callable()
		pelicula._acaba(true)
	player.guia = Vector3.INF
	if game.get_tree().physics_frame.is_connected(_antes_de_mover):
		game.get_tree().physics_frame.disconnect(_antes_de_mover)
	if is_instance_valid(player):
		if player.has_signal("truco_en_el_aire") and player.is_connected("truco_en_el_aire", _truco_en_el_aire):
			player.disconnect("truco_en_el_aire", _truco_en_el_aire)
		if "caida_libre" in player:
			player.set("caida_libre", false)
	_fin_aterrizaje()
	Engine.time_scale = 1.0
	if _cine:
		game.camera.cam.make_current()
	_devuelve_aspecto()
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
		_fin_aterrizaje()
		Engine.time_scale = 1.0
		if not (act is DimEntre):
			camara_fuera()
		act.rehace()
		_go(cp))

## Lo ha cogido algo (el alud): vuelve al último punto de control
func caido() -> void:
	_fall()

# ------------------------------------------------------------------ duelos dentro de la misión

var duelo_ahora: Duelo
var _sebas_pega := 0.0                    # segundos que le quedan a Sebas de su golpe antes de volver a la guardia

## Un duelo en mitad de la misión. Mientras dura solo se ve el duelo (ni objetivo, ni frases, ni rótulos) y Sebas, si viene,
## pelea también, él solo: se pone en guardia a la espalda del rival (entre los dos lo rodeáis), entra a golpear cuando le rompes la guardia
## (así te deja servido el golpe final) y celebra contigo. Nadie lo maneja.
func duelo(rival: Luchador, sitio: Vector3, mira: Vector3, guion: Array = Duelo.GUION_CORTO, vidas := 3) -> Duelo:
	charla.calla()
	hud._layer.visible = false
	if is_instance_valid(sebas) and is_instance_valid(sebas.rotulo):
		sebas.rotulo.visible = false
	var d := Duelo.lanza(game, rival, guion, {"sitio": sitio, "mira": mira, "vidas": vidas})
	duelo_ahora = d
	_sebas_pega = 0.0
	_sebas_en_guardia(0.35)
	d.paso_resuelto.connect(func(i: int, bien: bool) -> void:
		if not bien or not is_instance_valid(sebas) or i >= d.pasos.size():
			return
		var paso: Dictionary = d.pasos[i]
		if String(paso.get("t", "")) == "machaca":            # guardia rota: Sebas entra por su lado y le da
			var lado := _lado_sebas(d)
			var r := d.rival.sitio()
			var de := d._eje * 0.85 + lado * 0.3                  # por la espalda del rival, un poco abierto para que se le vea
			sebas.actua("punch_cross", Vector3(r.x, sebas.cuerpo.global_position.y, r.z) + de, -de, 0.14, false)
			_sebas_pega = 1.15)
	d.fin.connect(func(gana: bool) -> void:
		duelo_ahora = null
		if is_instance_valid(hud) and is_instance_valid(hud._layer):
			hud._layer.visible = true
		if is_instance_valid(sebas):
			if is_instance_valid(sebas.rotulo):
				sebas.rotulo.visible = true
			if gana:
				sebas.actua("victory", null, null, 0.3, false)
			else:
				sebas.acto.para(0.3))
	return d

## El lado del rival que no tapa la cámara del duelo: ahí se pone Sebas
func _lado_sebas(d: Duelo) -> Vector3:
	return -(d._eje.cross(Vector3.UP)).normalized()

func _sebas_en_guardia(mezcla: float) -> void:
	if not is_instance_valid(sebas) or not is_instance_valid(duelo_ahora):
		return
	var lado := _lado_sebas(duelo_ahora)
	var r := duelo_ahora.rival.sitio()
	var de := duelo_ahora._eje * 1.45 + lado * 0.6
	sebas.actua("fighting_idle", Vector3(r.x, sebas.cuerpo.global_position.y, r.z) + de, -de, mezcla, true)

func _vive_duelo(dt: float) -> void:
	if not is_instance_valid(duelo_ahora):
		return
	if _sebas_pega > 0.0:
		_sebas_pega -= dt
		if _sebas_pega <= 0.0:
			_sebas_en_guardia(0.3)

func tiembla(f: float, tono := 1.0) -> void:
	_sfx("quake", clampf(f, 0.2, 1.0), tono)
	hud.shake(f)
	if f > 0.6:
		Settings.vibrate(80)

# ------------------------------------------------------------------ cada fotograma

func tick(dt: float) -> void:
	if not is_instance_valid(root) or game.in_menu or act == null:
		return
	_vive_duelo(dt)
	run_t += dt
	var p: Vector3 = player.global_position
	var lp := p - act.position
	_velo_a = 0.0
	pelicula.tick(dt)
	SaltoSonido.agacha(charla.hablando(), dt)
	act.vive(dt, lp, self)
	if is_instance_valid(sebas):
		# cae a tu lado y a la vez que tú: en El Entre y al llegar del cielo a un mundo (si fuera con retraso, se quedaría colgado)
		var cae_ya := player.state == PlayerController.State.AIR and player.velocity.y < -7.0
		sebas.vive(dt, cae_ya and ((act is DimEntre and (act as DimEntre).en_el_aire()) or not _at.is_empty() or not _pre.is_empty()))
	_velo.color.a = move_toward(_velo.color.a, _velo_a, dt * 1.8)
	_mira_portal(p)
	_aterriza(dt)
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
		if _fin_t > 2.0 and not charla.hablando() and not pelicula.activa:
			_acaba()

func _mira_portal(p: Vector3) -> void:
	if portal == null or portal.roto:
		return
	var c := p + Vector3.UP * 0.9
	var d := portal.global_position.distance_to(c)
	if not portal.abierto and d < act.abre_a:
		portal.abrir()
		son("portal_abre", ["cristal", 1.0, 0.62, "whoosh", 0.8, 0.5])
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
	son("portal_cruza", ["cristal", 1.0, 0.8, "whoosh", 1.0, 0.7])
	hud.shake(0.5)
	Settings.vibrate(60)
	cp = _control(0)
	hud.objective(act.titulo, act.meta)
	if act.meta != "":
		titulo.muestra(act.titulo)
	charla.calla()
	charla.di("s_" + orden[n], true)
	_fin_aterrizaje()
	if not viejo.portal_giro.is_equal_approx(Basis()) and act.suelo > -1e9:
		_empieza_aterrizaje()                       # se llega cayendo: entrada de película
	elif not (act is DimEntre):
		camara_fuera()
	_prepara()
	if sig == null:
		_fin_t = 0.0

func _acaba() -> void:
	_hecho = true
	var s := hecho_de(_reg()).duplicate(true)
	var primera := not bool(s.get("done", false))
	s.done = true
	s.time = minf(run_t, float(s.get("time", INF)))
	s.falls = falls
	SaveData.records[_reg()] = s
	var pr := _premio()
	if primera:
		SaveData.add_coins(pr.x)
		SaveData.add_xp(pr.y)
	SaveData.save()
	son("completado", ["chime", 0.9, 1.2])
	titulo.muestra("COMPLETADO", _nombre(), "+%d MONEDAS · +%d XP" % [pr.x, pr.y] if primera else "", 5.5)
	var dp := _despedida()
	hud.objective(String(dp[0]), String(dp[1]))

# ------------------------------------------------------------------ cámara de cine

## Antes de cada paso de física: con la cámara de cine, «adelante» en el mando es siempre el frente del mundo
func _antes_de_mover() -> void:
	if _yaw_fijo and is_instance_valid(player):
		player.camera_yaw = 0.0

## Lleva la cámara de cine hacia `pos`, mirando a `mira`. La primera vez sale de donde estaba la cámara del juego.
func camara(pos: Vector3, mira: Vector3, fov: float, rap: float, dt: float, ladeo := 0.0) -> void:
	if not _cine:
		var c := game.get_viewport().get_camera_3d()
		cine.global_transform = c.global_transform
		cine.fov = c.fov
		cine.make_current()
		_cine = true
	_yaw_fijo = true
	var k := 1.0 - exp(-rap * dt)
	cine.global_position = cine.global_position.lerp(pos, k)
	var d := mira - cine.global_position
	if d.length() > 0.01:
		var arriba := Vector3.FORWARD if absf(d.normalized().y) > 0.96 else Vector3.UP
		var b := Basis.looking_at(d.normalized(), arriba) * Basis(Vector3.BACK, ladeo)
		cine.global_transform.basis = cine.global_transform.basis.orthonormalized().slerp(b.orthonormalized(), k)
	cine.fov = lerpf(cine.fov, fov, k)

## Coloca la cámara de cine de golpe (un corte): la usa el director de las escenas
func camara_plano(pos: Vector3, mira: Vector3, fov: float, ladeo := 0.0) -> void:
	if not _cine:
		cine.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		cine.make_current()
		_cine = true
	# la luz de las caras: la cámara del juego lleva la suya; la de cine, esta (a un lado y algo alta, como una principal suave)
	if _luz_cara == null:
		_luz_cara = OmniLight3D.new()
		_luz_cara.shadow_enabled = false
		_luz_cara.omni_range = 16.0
		_luz_cara.omni_attenuation = 0.5
		_luz_cara.light_color = Color(1.0, 0.94, 0.86)
		_luz_cara.light_specular = 0.25
		_luz_cara.light_energy = 1.5
		_luz_cara.light_cull_mask = 2
		_luz_cara.position = Vector3(0.9, 0.55, 0.2)
		cine.add_child(_luz_cara)
	_yaw_fijo = true
	cine.global_position = pos
	var d := mira - pos
	if d.length() > 0.01:
		var arriba := Vector3.FORWARD if absf(d.normalized().y) > 0.96 else Vector3.UP
		cine.global_transform.basis = Basis.looking_at(d.normalized(), arriba) * Basis(Vector3.BACK, ladeo)
	cine.fov = fov

## Devuelve la imagen a la cámara del juego, colocada ya detrás del atleta
func camara_fuera() -> void:
	_yaw_fijo = false
	if not _cine:
		return
	_cine = false
	game.camera.cam.make_current()
	game.camera.snap()

## Un velo de color sobre la pantalla (dentro de una nebulosa no se ve): hay que pedirlo cada fotograma
func velo(a: float, c := Color(0.75, 0.45, 1.0)) -> void:
	_velo.color = Color(c.r, c.g, c.b, _velo.color.a)
	_velo_a = maxf(_velo_a, a)

# ------------------------------------------------------------------ aterrizaje de película

## Un segundo antes de llegar: nadie toca el mando. El atleta echa un mortal y la cámara, que venía mirando abajo por encima
## de su hombro, baja a su lado sin perder de vista adónde cae.
## `falta`: metros que quedan hasta el final de esta caída; `hay_suelo`: si acaba en un suelo de este mundo (si no, acaba en
## el portal y el suelo es el del mundo siguiente, más abajo).
func pre_entrada(dt: float, falta := 0.0, hay_suelo := true) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	if _pre.is_empty():
		_pre = {"t": 0.0, "lado": 1.0 if cruces % 2 == 0 else -1.0, "mortal": false}
		toma_mando({})
	if not _pre.mortal:
		# el mortal sale cuando falta lo justo para acabarlo al tocar suelo: ni antes (se quedaría tieso en el aire) ni después
		var v := maxf(-player.velocity.y, 1.0)
		var g := maxf(float(player.call("_air_gravity_base")) if player.has_method("_air_gravity_base") else 20.0, 1.0)
		var h := 0.0
		if not hay_suelo and sig != null:
			h = maxf(sig.llegada.y - sig.suelo, 0.0)
		var t := maxf(falta, 0.0) / v + (-v + sqrt(v * v + 2.0 * g * h)) / g
		if t <= T_MORTAL:
			_pre.mortal = true
			son("mortal_entrada", [], 0.9)
			if player.has_method("entrada_heroe"):
				player.call("entrada_heroe")
			else:
				toma_mando({"flick": 2})
	_pre.t += real
	var k := smoothstep(0.0, 1.0, clampf(float(_pre.t) / 1.15, 0.0, 1.0))
	var p := player.global_position + Vector3.UP * 0.9
	var lado: float = _pre.lado
	camara(p + Vector3(2.6 * lado * k, lerpf(3.0, 0.5, k), lerpf(2.6, 1.3, k)), p + Vector3(0.0, lerpf(-4.0, -0.4, k), lerpf(-1.2, 0.0, k)), lerpf(64.0, 46.0, k), 9.0, real)
	Engine.time_scale = 0.8

## El mando pasa a la escena (lo que hubiera, la mano del jugador o un piloto, vuelve al soltarlo).
## `d`: move, sprint, flick (fotogramas con el gesto de mortal adelante), salta (fotogramas con SALTO pulsado)
func toma_mando(d: Dictionary) -> void:
	if _mc.is_empty():
		_mc_antes = game.router.scripted
		game.router.scripted = _mando_cine
	_mc = d.duplicate()
	_mc["tomado"] = true

func suelta_mando() -> void:
	if _mc.is_empty():
		return
	if game.router.scripted == Callable(self, "_mando_cine"):
		game.router.scripted = _mc_antes
	_mc = {}
	_mc_antes = Callable()

func _mando_cine(i: InputIntent, _f: int) -> void:
	i.move = _mc.get("move", Vector2.ZERO)
	i.sprint = bool(_mc.get("sprint", false))
	i.jump_held = false
	var fl := int(_mc.get("flick", 0))
	if fl > 0 and player.state == PlayerController.State.AIR:
		i.flick = Vector2(0, 1)
		_mc["flick"] = fl - 1
	var sa := int(_mc.get("salta", 0))
	if sa > 0:
		i.jump_pressed = not bool(_mc.get("saltado", false))
		i.jump_held = true
		_mc["saltado"] = true
		_mc["salta"] = sa - 1

func _suelta_mando() -> void:
	_pre = {}
	suelta_mando()

## Se llega cayendo del cielo: la cámara baja a ras de suelo, por delante, y lo ve caer; el tiempo se frena en el golpe
## y el suelo se rompe. La caída la aguanta el suelo, no el cuerpo (el poder que ya tiene el juego para eso).
func _empieza_aterrizaje() -> void:
	aterriza_en(act.position.y + act.suelo, act.suelo_de, act.polvo, act.suelo_brilla)

## Aterrizaje de película sobre un suelo a esa altura (del mundo), de ese material
func aterriza_en(suelo_y: float, mat: String, polvo: Color, brilla: bool) -> void:
	_at = {"fase": "cae", "t": 0.0, "suelo": suelo_y, "antes": player.poderes.caida, "lado": 1.0 if cruces % 2 == 0 else -1.0, "mat": mat, "polvo": polvo, "brilla": brilla}
	if not player.has_method("entrada_heroe"):
		player.poderes.caida = true                 # sin la entrada de héroe del atleta, la caída la aguanta el suelo
	elif "caida_libre" in player:
		player.set("caida_libre", true)                # llega cayendo: con la postura de caída y la entrada de héroe del atleta

func _fin_aterrizaje() -> void:
	_suelta_mando()
	if _at.is_empty():
		return
	if is_instance_valid(player):
		player.poderes.caida = _at.antes
		if "caida_libre" in player:
			player.set("caida_libre", false)            # ya en el suelo: los saltos vuelven a ser saltos
	_at = {}
	Engine.time_scale = 1.0

func _aterriza(dt: float) -> void:
	if _at.is_empty():
		return
	var real := dt / maxf(Engine.time_scale, 0.05)              # segundos de reloj, no de juego
	_at.t += real
	var p: Vector3 = player.global_position
	var pie := Vector3(p.x, _at.suelo, p.z)
	var lado: float = _at.lado
	if _at.fase == "cae":
		camara(pie + Vector3(2.4 * lado, 0.42, -5.4), p + Vector3.UP * 1.0, 40.0, 9.0, real)
		var falta := (p.y - float(_at.suelo)) / maxf(-player.velocity.y, 1.0)
		if falta < 0.16:
			Engine.time_scale = 0.35
		if player.state != PlayerController.State.AIR or _at.t > 4.0:
			_at.fase = "golpe"
			_at.t = 0.0
			_at.pie = pie
			var im := Impacto.new()
			act.add_child(im)
			im.global_position = pie
			im.monta(String(_at.mat), _at.polvo, bool(_at.brilla), 11 + cruces)
			tiembla(1.0, 0.6)
			son("aterriza", ["land", 1.0, 0.6])
			destello(0.6, 0.6)
			Engine.time_scale = 0.22
		return
	# el golpe: la cámara se acerca despacio rodeándolo, y el tiempo vuelve
	var k := clampf(float(_at.t) / 1.5, 0.0, 1.0)
	var c: Vector3 = _at.pie
	camara(c + Vector3((2.4 - 1.5 * k) * lado, 0.42 + 0.5 * k, -5.4 + 1.6 * k), c + Vector3.UP * (0.75 + 0.3 * k), lerpf(40.0, 34.0, k), 6.0, real)
	Engine.time_scale = lerpf(0.22, 1.0, smoothstep(0.25, 0.9, float(_at.t)))
	if _at.t > 1.5 or (_at.t > 0.5 and player.state == PlayerController.State.GROUND and player.velocity.length() > 2.5):
		_fin_aterrizaje()
		camara_fuera()

## Un momento de la misión que suena: con su archivo propio si lo hay (SaltoSonido); si no, con los sonidos de siempre
## (`de_siempre`: [nombre, volumen, tono, …] de tres en tres).
func son(momento: String, de_siempre: Array = [], vol := 1.0) -> void:
	if SaltoSonido.toca(root, momento, vol):
		return
	for i in range(0, de_siempre.size() - 2, 3):
		_sfx(String(de_siempre[i]), float(de_siempre[i + 1]), float(de_siempre[i + 2]))

## Fogonazo por los bordes de la pantalla
func destello(f: float, dura := 0.5, calido := 0.0) -> void:
	_fl.set_shader_parameter("lleno", 0.0)
	_fl.set_shader_parameter("calido", calido)
	root.create_tween().tween_method(func(x: float): _fl.set_shader_parameter("fuerza", x), f, 0.0, dura).set_ease(Tween.EASE_OUT)

## Un truco completado en plena caída, sin tocar suelo
func _truco_en_el_aire(nombre: String, _info: Dictionary) -> void:
	if act:
		act.truco(nombre, 1.0)

func on_move(nombre: String, q: float, _info: Dictionary) -> void:
	if act:
		act.truco(nombre, q)

## Lo que se lleva ganado en la misión (objetivos cumplidos, cosas encontradas): las misiones abiertas lo van sumando
var cumplidos := 0
var secretos := 0
func registro(objetivos: int, hallados: int) -> void:
	cumplidos += objetivos
	secretos += hallados

func goal() -> String:
	return act.meta if act else ""

func marker() -> Variant:
	if act != null and act.marca() != null:
		return act.marca()
	if portal != null and not portal.roto and portal.abierto:
		return portal.global_position
	return null

func on_combo_banked(points: int) -> void:
	SaveData.submit_record("origins_best_combo", points)
