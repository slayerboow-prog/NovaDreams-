class_name RuinasRun
extends OriginsRun
## RUINAS OLVIDADAS · región del bloque 1: las Ruinas Exteriores (RuinasExteriores), el puente que se hunde
## y el Foro con sus tres mecanismos.
##   el peso (estatua sobre la losa) → palanca que saca la pasarela · el tiempo (interruptor y carrera) → la cámara del este
##   · la otra orilla. Con los tres, el Obelisco despierta.
## Al norte, el Tajo de los Canteros (TajoCanteros) lleva a la primera sala del Templo.
## La obra viene cocida en assets/ruinas (en la web se descarga al entrar: RuinasPaquete).

const DATOS := "res://assets/ruinas"
const CLAVE := "ruinas_foro"
const PALANCAS := [304, 314, 330]
const LOSA := Vector3(20, 0, 13.2)        # la losa que hace caer la columna del sur
## Pie de los sillares por los que se sale del foso, a los lados del final del puente
const SUBIDAS := [Vector3(-1.6, -3.6, -4.8), Vector3(-1.6, -3.6, 4.8)]
const CENTRO := [[2, 0.0], [1, 0.07], [3, 0.12]]   # primero se hunde el medio del arco: el hueco que hay que saltar
const MONEDAS := 150
const PX := 200

var plaza: MuestraRuinas
var mec: Mecanismos
var ext: RuinasExteriores
var agua: RuinasAgua
var tajo: TajoCanteros
var pre: Precursores
var rel: Reliquias
var nyra: VidaPersona
var cas: CascadaFuera
## Lugares con historia: se nombran la primera vez que se pisan. [centro, radio, nombre, lo que cuenta]
## Nyra, en el campamento: el arco caído, la losa del camino y la fuente. [dónde se pone, qué mira, qué hace, segundos, cómo llega]
const NYRA := [[Vector3(-101.7, 4.0, -22.0), Vector3(-99.6, 4.8, -23.4), "alcanza", 14.0, "walk_relaxed"],
	[Vector3(-106.5, 4.0, -31.6), Vector3(-106.5, 4.0, -33.4), "idle_lantern", 11.0, "texting_walk"],
	[Vector3(-102.7, 4.0, -32.9), Vector3(-102.0, 5.2, -35.0), "idle_foldarms", 9.0, "walk_relaxed"]]
const LUGARES := [
	[Vector3(29.5, 0, -7.5), 5.0, "LA GALERÍA DE LOS GUARDIANES", "Tres guardaban el agua del sur. Solo uno sigue en pie… y los carriles llevan a la losa."],
	[Vector3(9.4, 0, -4.8), 3.0, "LA CLEPSIDRA", "Siete marcas, siete segundos. El agua medía cuánto quedaba abierta la cámara."],
	[Vector3(55.8, 0, 0), 3.2, "EL CASTILLO DE AGUA", "La reja está echada, pero al sur se cayó un lienzo de la fachada."],
	[Vector3(63.5, 0, 2.0), 5.5, "EL PATIO DEL ARCA", "El canal nace en el arca. Arriba, la rueda que alza la compuerta."]]
var _vistos := []
var _aparte := false                        # el cartel enseña un reto, no el objetivo
var _guion := []
var _viejo := {}                          # ambiente y sol de la ciudad, para devolverlos al salir
var _puente_roto := false
var _en_foso := 0.0
var _haz: MeshInstance3D

func _init() -> void:
	id = "ruinas"

static func hecho() -> Dictionary:
	var s = SaveData.records.get(CLAVE, null)
	return s if s is Dictionary else {}

static func resumen() -> String:
	var s := hecho()
	if s.is_empty():
		return "NUEVA AVENTURA"
	if (s.get("sala1", {}) as Dictionary).has("sello"):
		return "SELLO 1 DE 7"
	return "FORO DESPIERTO" if bool(s.get("done", false)) else "MECANISMOS %d/3" % (s.get("palancas", []) as Array).size()

static func entrar(g: Node) -> RuinasRun:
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
	var o := RuinasRun.new()
	OriginsRun.active = o
	o.setup(g)
	if g.crowd:
		g.crowd.visible = false
	o._ambiente_guarda()
	o._levanta()
	o.plaza.ambiente(g.env.environment, g.sun)
	g.apply_graphics()
	if Settings.is_mobile():
		g.env.environment.glow_enabled = false
	g.mode = o
	g.in_menu = false
	g.ui.show_main_menu(false)
	g.ui.show_hud(true)
	g.router.enabled = true
	g.combo.reset_all()
	g.flow.reset()
	CameraRig.far_dist = 400.0
	g.camera.cam.make_current()
	o.hud = OriginsHud.new()
	o.hud.attach(o)
	o.cp = o._salida()
	o._go(o.cp)
	o._objetivo()
	if Campana.abierta and float(o.cp[0].x) < 0.0 and not Campana.vista("r_llegada"):
		o.hud.dialogo.presenta("01_ruinas")          # primera vez: la expedición se abre con Sebastián
	else:
		o.hud.title_card("RUINAS OLVIDADAS", "La Puerta del Origen" if float(o.cp[0].x) < 0.0 else "El Tajo de los Ancestrales")
	if float(o.cp[0].x) < 0.0:
		o.cuenta("r_llegada")
	g._prewarm_shaders.call_deferred()
	RuinasPaquete.montada()
	return o

const SOL := ["light_color", "light_energy", "shadow_enabled", "directional_shadow_max_distance", "directional_shadow_mode", "shadow_blur", "shadow_normal_bias", "shadow_bias", "global_transform"]

func _ambiente_guarda() -> void:
	_viejo.env = game.env.environment
	for k in SOL:
		_viejo[k] = game.sun.get(k)
	game.env.environment = Environment.new()
	# Móvil: una sola sombra (cada división vuelve a dibujar la obra entera), sin resplandor y mallas lejanas más ligeras
	game.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Settings.is_mobile() else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_viejo.lod = game.get_viewport().mesh_lod_threshold
	if Settings.is_mobile():
		game.get_viewport().mesh_lod_threshold = 3.0
	game.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED

## La obra entera, con el puente y las columnas en pie, y los mecanismos como los dejó la partida.
func _levanta() -> void:
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	_puente_roto = false
	root = Node3D.new()
	root.name = "Ruinas"
	game.add_child(root)
	plaza = MuestraRuinas.new()
	root.add_child(plaza)
	plaza.build(DATOS)
	var d := plaza.derrumbe
	d.enlazar(game)
	d.tramo_roto.connect(func(v, _s): if v == 200: d.ceder(201, 1.1))
	var v: Array = plaza.man.vanos
	var cen := CENTRO
	# [x que lo dispara, vano, segundos de aviso, orden en que se sueltan los tramos]
	_guion = [[v[1][1], 3, 1.0, cen], [v[1][1] + 1.5, 1, 1.5, []], [v[2][1] + 0.6, 2, 1.3, []], [v[3][1] + 0.4, 5, 1.0, cen],
		[v[4][1] + 0.2, 3, 0.0, [[0, 0.5], [4, 0.75]]], [v[4][1] + 0.6, 4, 1.4, []], [v[6][1] + 0.2, 5, 0.0, [[0, 0.45], [4, 0.7]]], [v[6][1] + 0.4, 6, 1.3, []]]
	mec = Mecanismos.new()
	root.add_child(mec)
	mec.sonido.connect(_on_sonido)
	mec.temblor.connect(d.temblor)
	mec.aviso.connect(func(t): hud.hint(t))
	mec.montar(plaza, player)
	agua = RuinasAgua.new()
	root.add_child(agua)
	agua.montar(plaza)
	for p in hecho().get("palancas", []):
		if int(p) in PALANCAS:
			mec.echar(int(p), true)
			agua.soltar(int(p), true)
	mec.palanca_echada.connect(_on_palanca)
	ext = RuinasExteriores.new()
	root.add_child(ext)
	ext.montar(plaza.man, player, (hecho().get("ext", {}) as Dictionary).duplicate())
	ext.nota.connect(func(t): hud.hint(t))
	ext.sonido.connect(_on_sonido)
	ext.logro.connect(_on_logro)
	ext.marcador.connect(func(a, b):
		_aparte = b != ""
		if _aparte:
			hud.objective(a, b)
		else:
			_objetivo())
	tajo = TajoCanteros.new()
	root.add_child(tajo)
	tajo.montar(self, (hecho().get("sala1", {}) as Dictionary).duplicate())
	pre = Precursores.new()
	root.add_child(pre)
	pre.montar(self, hecho().get("precursores", []))
	rel = Reliquias.new()
	root.add_child(rel)
	rel.montar(self)
	cas = CascadaFuera.new()
	root.add_child(cas)
	cas.montar(self)
	nyra = VidaPersona.nueva(self, "nyra", NYRA)
	root.add_child(nyra)
	var ver := RuinasVerde.new()
	root.add_child(ver)
	ver.montar()
	Artefactos.aplica(player, true)
	for p in [[Vector3(20, 3.6, -12.2), 300], [Vector3(32.4, 3.6, 0), 310]]:   # la luz entra en las cámaras cuando se abren
		var l := OmniLight3D.new()
		l.position = p[0]
		l.light_color = Color(1.0, 0.8, 0.55)
		l.omni_range = 7.0
		l.light_energy = 2.8
		root.add_child(l)
	_haz = _haz_nuevo()
	_haz.visible = bool(hecho().get("done", false))

func _salida() -> Array:
	if String(hecho().get("en", "")) == "tajo":            # la última vez se quedó en el Templo: se sigue desde su puerta
		tajo._visto = true
		return [TajoCanteros.VUELTA, Vector3.FORWARD]
	return [RuinasExteriores.LLEGADA, Vector3.RIGHT]

func _teardown() -> void:
	tajo.suelta()
	player.manos_en = {}
	player.guia = Vector3.INF
	Artefactos.aplica(player, false)
	if is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.free()
	if is_instance_valid(hud):
		hud.close()
	game.env.environment = _viejo.env
	RuinasPaquete.suelta()
	game.get_viewport().mesh_lod_threshold = _viejo.lod
	for k in SOL:
		game.sun.set(k, _viejo[k])
	game.atmosphere.process_mode = Node.PROCESS_MODE_INHERIT
	game.atmosphere._applied.clear()
	CameraRig.far_dist = 400.0

func _echadas() -> Array:
	return PALANCAS.filter(func(p): return mec.echada(p))

func _objetivo() -> void:
	if tajo and tajo.dentro:
		var o := tajo.objetivo()
		hud.objective(o[0], o[1])
		return
	if _aparte:
		return
	var p: Vector3 = player.global_position
	if p.x < 0.0 and float(cp[0].x) < 0.0:
		if p.y > 2.0:
			hud.objective("LAS RUINAS EXTERIORES", "Explora, o baja por la escalinata hacia el Foro")
		else:
			hud.objective("LA ENTRADA", "Cruza el puente… y no te pares")
	elif _echadas().size() < 3:
		hud.objective("LAS TRES AGUAS", "Devuelve el agua al Obelisco  (%d/3)" % _echadas().size())
	elif not tajo.marcas.has("sello"):
		hud.objective("EL FORO DESPIERTO", "Al norte, entre los fuegos, hay una puerta tallada en la roca")
	else:
		hud.objective("SELLO 1 DE 7", "Explora las ruinas a tu aire")

func _guarda() -> void:
	var s := hecho().duplicate(true)
	s.palancas = _echadas()
	s.ext = ext.hechos.duplicate()
	s.sala1 = tajo.marcas.duplicate()
	s.precursores = pre.cogidos.duplicate()
	s.time = float(s.get("time", 0.0)) + run_t
	run_t = 0.0
	SaveData.records[CLAVE] = s
	SaveData.save()

## Recuerda si la partida sigue por el Templo o por las ruinas.
func _en_tajo(si: bool) -> void:
	var s := hecho().duplicate(true)
	if (String(s.get("en", "")) == "tajo") == si:
		return
	s.en = "tajo" if si else ""
	SaveData.records[CLAVE] = s
	SaveData.save()

## Escena de la campaña (una vez por partida). Con la campaña cerrada no dice nada.
func cuenta(id: String, urgente := false) -> bool:
	return hud.dialogo.di(id, urgente)

func _on_logro(id: String, titulo: String, detalle: String, monedas: int, px: int) -> void:
	_guarda()
	if id == "":
		return
	SaveData.add_coins(monedas)
	SaveData.add_xp(px)
	SaveData.save()
	_sfx("chime", 0.9, 1.0)
	hud.title_card(titulo, "%s   +%d MONEDAS   +%d XP" % [detalle, monedas, px])
	if id in ["pilares", "fragmento1"]:
		cuenta({"pilares": "r_pilares", "fragmento1": "r_mapa"}[id])

func _on_palanca(p: int) -> void:
	agua.soltar(p)
	_guarda()
	_sfx("chime", 0.9, 0.8 + 0.2 * _echadas().size())
	_objetivo()
	hud.flash({304: "EL AGUA DEL SUR · SE ABRE EL PASO DEL ESTE", 314: "EL AGUA DEL TIEMPO", 330: "SE ABRE LA COMPUERTA"}[p])
	cuenta(["r_agua1", "r_agua2", "r_foro_vivo"][_echadas().size() - 1])
	if _echadas().size() == 3:
		var s := hecho().duplicate(true)
		if not bool(s.get("done", false)):
			s.done = true
			SaveData.records[CLAVE] = s
			SaveData.add_coins(MONEDAS)
			SaveData.add_xp(PX)
			SaveData.save()
			hud.title_card("EL FORO DESPIERTA", "+%d MONEDAS   +%d XP" % [MONEDAS, PX])
		plaza.derrumbe.temblor.call(0.6)
		_sfx("quake", 0.8, 1.1)
		_haz.visible = true

## El Obelisco encendido: una columna de luz que sube de la punta.
func _haz_nuevo() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 1.5
	c.bottom_radius = 0.3
	c.height = 60.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 20
	m.mesh = c
	m.position = Vector3(20, 51.0, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/ruinas/haz.gdshader")
	m.material_override = s
	root.add_child(m)
	return m

## REINICIAR: vuelve al punto de control; si aún no se ha cruzado, con el puente entero otra vez.
func restart() -> void:
	finished = false
	if _puente_roto and float(cp[0].x) < 0.0:
		_levanta()
	mec.recolocar()
	_go(cp)
	_objetivo()

func _fall() -> void:
	if _busy:
		return
	falls += 1
	_fade(func():
		if _puente_roto and float(cp[0].x) < 0.0:
			_levanta()
		_go(cp))

func tick(dt: float) -> void:
	if not is_instance_valid(root) or game.in_menu:
		return
	run_t += dt
	if tajo.tick(dt):
		return
	var p: Vector3 = player.global_position
	var d := plaza.derrumbe
	if float(cp[0].x) < 0.0 and player.state == PlayerController.State.GROUND:
		for q in RuinasExteriores.PUNTOS:
			var c: Vector3 = q[1]
			if cp[0] != c and Vector2(p.x - c.x, p.z - c.z).length() < 4.0 and absf(p.y - c.y) < 1.2:
				Memoria.pisa("ruinas", q[0], c)
				cp = [c, (q[2] as Vector3).normalized()]
				hud.flash(q[0])
				_objetivo()
	if absf(p.z) < 3.0 and p.x > -32.0 and p.y > -1.0:                 # solo cuenta quien va por el puente
		while not _guion.is_empty() and p.x > float(_guion[0][0]) and p.x < 6.0:
			var g: Array = _guion.pop_front()
			d.ceder(g[1], g[2], g[3])
			_puente_roto = true
			if g[3] == CENTRO:
				hud.hint("¡Se abre un hueco! SALTA")
	for i in d.vanos:                                  # la pila cede cuando ya no la sujetan los arcos de los lados
		if i > 100 and i < 200 and not d.cede(i):
			var a: Derrumbe.Vano = d.vanos.get(i - 101)
			var b: Derrumbe.Vano = d.vanos.get(i - 100)
			if a and b and [a, b].all(func(q): return q.trozos.all(func(t): return t.libre)):
				d.ceder(i, 0.8)
	if not d.cede(200) and Vector2(p.x - LOSA.x, p.z - LOSA.z).length() < 0.8 and absf(p.y) < 0.6:
		d.ceder(200, 1.6)
	var losa := plaza.grupo(290)
	losa.position.y = move_toward(losa.position.y, -0.11 if d.cede(200) else 0.0, 0.006)
	var en_foro := Vector2(p.x - 20.0, p.z).length() < 19.0 and p.y > -0.5 and player.state == PlayerController.State.GROUND
	if en_foro and (float(cp[0].x) < 0.0 or cp[0] == TajoCanteros.VUELTA):
		cp = [Vector3(3.5, 0.1, 0), Vector3.RIGHT]
		Memoria.pisa("ruinas", "EL FORO", Vector3(20.0, 0.0, 0.0))
		_en_tajo(false)
		_objetivo()
		hud.flash("PUNTO DE CONTROL")
		if _puente_roto:
			cuenta("r_puente")
		cuenta("r_foro")
	game.ui.touch.usable = {"cadena": "TIRAR", "rueda": "GIRAR"}.get(mec.pz[mec.cerca_de_palanca()].get("estilo", ""), "ACCIONAR") if mec.cerca_de_palanca() >= 0 else (rel.etiqueta() + cas.etiqueta() + nyra.etiqueta())
	if mec.cerca_de_palanca() >= 0:
		hud.hint({"cadena": "AGARRAR: tira de la cadena", "rueda": "AGARRAR: gira la rueda"}.get(mec.pz[mec.cerca_de_palanca()].get("estilo", ""), "AGARRAR: echa la palanca"))
	agua.clepsidra(float(mec.pz[311].get("queda", 0.0)))
	for l: Array in LUGARES:
		if not l[2] in _vistos and p.y > -0.5 and Vector2(p.x - l[0].x, p.z - l[0].z).length() < float(l[1]):
			_vistos.append(l[2])
			Memoria.pisa("ruinas", l[2], l[0])
			hud.flash(l[2])
			hud.hint(l[3])
			if l[2] == "LA GALERÍA DE LOS GUARDIANES":
				cuenta("r_guardianes")
	_en_foso = _en_foso + dt if p.y < -4.0 else 0.0
	if _en_foso > 0.8 and _en_foso - dt <= 0.8:
		hud.hint("Trepa por los sillares junto al puente: sube y termina de pasarlo")
		cuenta("r_foso", true)
	if not _busy and p.y < -11.0:
		_fall()

## Al Castillo de Agua: primero la brecha, luego el pie de la subida y al final la rueda.
func _hacia_la_rueda(p: Vector3) -> Vector3:
	if p.y > 2.6 and p.x > 58.7:
		return Vector3(69.2, 5.0, 3.95)
	return Vector3(62.4, 1.9, -4.3) if p.x > 58.8 else Vector3(57.4, 2.4, 5.4)

func marker() -> Variant:
	if tajo.dentro:
		return tajo.marca()
	var pp: Vector3 = player.global_position
	if pp.y < -1.0 and pp.x < 14.0:                      # en el foso: por dónde se sube
		return SUBIDAS[0 if pp.z < 0.0 else 1]
	if pp.x < 0.0 and float(cp[0].x) < 0.0:
		return RuinasExteriores.ESCALERA + Vector3.UP * 1.6 if pp.y > 2.0 and pp.z < -11.0 else Vector3(2.0, 1.6, 0.0)
	var mejor = null
	var cerca := INF
	for q in [[304, Vector3(25.5, 1.6, -7.5) if not mec.abierta(300) else Vector3(20, 1.8, -13.2)], [314, Vector3(8.5, 1.6, -5.2) if not mec.abierta(310) else Vector3(32.6, 1.8, -1.85)], [330, _hacia_la_rueda(pp)]]:
		if mec.echada(q[0]) or (q[0] == 330 and not mec.echada(304)):
			continue
		var l := (q[1] as Vector3).distance_to(player.global_position)
		if l < cerca:
			cerca = l
			mejor = q[1]
	if mejor == null and _echadas().size() == 3 and not tajo.marcas.has("sello"):
		return TajoCanteros.SITIO + Vector3.UP * 3.0
	return mejor

func _on_sonido(cual: String, vol: float, tono: float) -> void:
	match cual:
		"piedra": _sfx("quake", vol * 0.55, tono * 1.4)
		"golpe":
			_sfx("quake", vol * 0.8, tono)
			_sfx("land", vol, tono * 0.8)
		"roce": _sfx("roll", vol, tono * 0.6)
		"tic": _sfx("slap", vol, tono * 1.6)
		_: _sfx(cual, vol, tono)
