extends Node3D
## DEMOSTRACIÓN DE ACTUACIÓN: Máximo y Sebas con las capturas de scripts/player/actuacion.gd, en nueve escenas con su
## cámara: conversación, gestos, reacción, andar hablando, un objeto que se acerca y lo esquiva, tropiezo y lo levantan,
## coger un objeto y un plano de cine.   godot res://scenes/demo_actuacion.tscn      (FILMA=carpeta guarda los fotogramas)

var game: Node
var run: SaltoRun
var cam: Camera3D
var hm: HumanModel
var am: Actuacion                  # Máximo (el jugador)
var as_: Actuacion                 # Sebas (el compañero)
var O: Vector3                     # centro del plató
var rotulo: Label
var _c0: Vector3
var _c1: Vector3
var _ct := 0.0
var _cd := 1.0
var _mira: Callable
var _foco := Vector3.INF
var _fov0 := 34.0
var _fov1 := 34.0
var _cuadro := 0
var _filma := ""
var caja: MeshInstance3D
var _caja_mano := false
var bola: MeshInstance3D
var _bola_v := Vector3.ZERO
var escenas_hechas := 0
signal fin

func _ready() -> void:
	_filma = OS.get_environment("FILMA")
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	run = SaltoRun.entrar(game)
	run.charla._cola.clear()
	for i in 90: await get_tree().physics_frame
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): cl.visible = false
	for cr in game.find_children("*", "CameraRig", true, false):
		cr.set_process(false)
		cr.set_physics_process(false)
	O = game.player.global_position + Vector3.UP * 80.0
	_plato()
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	hm = game.rig.human
	am = Actuacion.new()
	hm.acto = am
	as_ = run.sebas.acto
	await _guion()
	fin.emit()
	if _filma != "" or OS.get_environment("SALIR") != "": get_tree().quit()

func _plato() -> void:
	var piso := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	piso.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.30, 0.29, 0.28)
	mt.roughness = 0.9
	piso.material_override = mt
	add_child(piso)
	piso.global_position = O
	var sol := DirectionalLight3D.new()
	add_child(sol)
	sol.rotation_degrees = Vector3(-48, 35, 0)
	sol.light_energy = 1.25
	sol.shadow_enabled = OS.get_environment("FILMA") == ""      # las sombras, solo en el juego: al filmar sin tarjeta gráfica tardan demasiado
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)
	rotulo = Label.new()
	rotulo.add_theme_font_size_override("font_size", 30)
	rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	rotulo.add_theme_constant_override("outline_size", 8)
	rotulo.position = Vector2(28, 20)
	capa.add_child(rotulo)
	caja = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.16, 0.16)
	caja.mesh = bm
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.75, 0.5, 0.2)
	caja.material_override = mc
	caja.visible = false
	add_child(caja)
	bola = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	bola.mesh = sm
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.9, 0.25, 0.1)
	mb.emission_enabled = true
	mb.emission = Color(1.0, 0.35, 0.1)
	mb.emission_energy_multiplier = 2.0
	bola.material_override = mb
	bola.visible = false
	add_child(bola)

func _process(dt: float) -> void:
	if cam == null: return
	_ct = minf(_ct + dt, _cd)
	var u := smoothstep(0.0, 1.0, _ct / _cd)
	if _mira.is_valid():
		var f: Vector3 = _mira.call()
		_foco = f if _foco == Vector3.INF else _foco.lerp(f, 1.0 - exp(-dt * 6.0))      # sigue al actor sin tirones
		cam.fov = lerpf(_fov0, _fov1, u)
		cam.look_at_from_position(O + _c0.lerp(_c1, u), _foco)
	if bola.visible: bola.global_position += _bola_v * dt
	if _caja_mano: caja.global_position = _mano(hm, "hand_r")
	if _filma != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [_filma, _cuadro], 0.9)
		_cuadro += 1

func _mano(h: HumanModel, hueso: String) -> Vector3:
	var sk := h.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(hueso)).origin

## Corte de cámara: de `a` a `b` (relativos al plató) en `dur` s, mirando a lo que devuelva `mira`
func _plano(a: Vector3, b: Vector3, dur: float, mira: Callable, fov0 := 34.0, fov1 := -1.0) -> void:
	_c0 = a
	_c1 = b
	_ct = 0.0
	_cd = maxf(dur, 0.01)
	_mira = mira
	_foco = Vector3.INF
	_fov0 = fov0
	_fov1 = fov1 if fov1 > 0.0 else fov0

func _espera(seg: float) -> void:
	var t := 0.0
	while t < seg:
		await get_tree().process_frame
		t += get_process_delta_time()

func _titulo(n: int, texto: String) -> void:
	rotulo.text = "%d · %s" % [n, texto]
	escenas_hechas = n

func _pecho(a: Actuacion) -> Vector3:
	return a.sitio_ahora() + Vector3.UP * 1.25

func _los_dos() -> Vector3:
	return (am.sitio_ahora() + as_.sitio_ahora()) * 0.5 + Vector3.UP * 1.1

## Los dos actores de una toma doble, colocados como se grabaron. Máximo hace `de_m` en `sitio` mirando a `mira`
func _pareja(de_m: String, de_s: String, sitio: Vector3, mira: Vector3, mezcla := 0.01, bucle: Variant = null) -> void:
	var p := Actuacion.coloca_pareja(de_m, de_s, sitio, mira)
	am.pon(de_m, sitio, mira, mezcla, bucle)
	run.sebas.actua(de_s, p[0], p[1], mezcla, bucle)

func _guion() -> void:
	var X := Vector3.RIGHT
	# 1 · dos personajes conversando
	_titulo(1, "Conversación entre dos personajes")
	_pareja("habla_explica", "habla_escucha", O, X)
	_plano(Vector3(1.4, 1.5, 6.2), Vector3(1.1, 1.4, 4.6), 5.0, _los_dos, 34.0)
	await _espera(5.0)
	# 2 · gesticulación: plano medio de Máximo por encima del hombro de Sebas
	_titulo(2, "Gestos naturales al hablar")
	_plano(Vector3(2.4, 1.6, 1.6), Vector3(2.1, 1.6, 1.3), 3.8, func(): return _pecho(am) + Vector3.UP * 0.2, 30.0)
	await _espera(3.8)
	am.pon("encoge_hombros")
	run.sebas.actua("rie", null, null, 0.4)
	_plano(Vector3(1.2, 1.5, 4.4), Vector3(0.9, 1.5, 4.0), 2.6, _los_dos, 34.0)
	await _espera(2.6)
	# 3 · reacción emocional: Sebas se viene abajo y Máximo lo consuela
	_titulo(3, "Reacción emocional: tristeza y consuelo")
	run.sebas.actua("tristeza", null, null, 0.6)
	am.pon("idle_foldarms", null, null, 0.5)             # escucha con los brazos cruzados (biblioteca CC0)
	_plano(Vector3(3.6, 1.5, 3.2), Vector3(3.2, 1.4, 2.6), 3.6, func(): return _pecho(as_), 30.0)
	await _espera(3.6)
	_pareja("consuela", "consolado", O, X)
	_plano(Vector3(-1.0, 1.6, 4.2), Vector3(0.4, 1.5, 3.6), 4.2, _los_dos, 32.0)
	await _espera(4.2)
	# 4 · andar mientras hablan
	_titulo(4, "Caminar mientras hablan")
	_pareja("habla_andando_a", "habla_andando_b", O + Vector3(-3, 0, 0), X, 0.01, true)
	_plano(Vector3(5.6, 1.5, 3.4), Vector3(6.4, 1.4, 2.6), 5.2, _los_dos, 34.0)      # por delante, en tres cuartos: se ve a los dos
	await _espera(5.2)
	# 5 y 6 · un objeto se acerca y lo esquiva
	_titulo(5, "Un objeto se aproxima...")
	var sm := O
	am.pon("agacha", sm, X, 0.01, false)
	run.sebas.actua("miedo", sm + Vector3(-1.7, 0, -1.5), X, 0.01, false)      # detrás, al otro lado de la cámara
	bola.visible = true
	var llega := 1.55                                           # cuando Máximo está abajo del todo
	_bola_v = Vector3(-9.0, 0, 0)
	bola.global_position = sm + Vector3(9.0 * llega, 1.5, 0)
	_plano(Vector3(-4.2, 1.7, 2.6), Vector3(-3.6, 1.5, 2.9), 4.6, func(): return _pecho(am), 38.0)
	await _espera(llega - 0.5)
	_titulo(6, "...y lo esquiva agachándose")
	await _espera(4.6 - llega + 0.5)
	bola.visible = false
	# 7 · tropieza, y Sebas lo levanta del suelo
	_titulo(7, "Tropieza, cae al suelo y se levanta")
	am.pon("tropieza_andando", O + Vector3(-2, 0, 0), X, 0.01, false)
	run.sebas.actua("espera", O + Vector3(2.6, 0, 0.6), -X, 0.01)
	_plano(Vector3(0.5, 1.2, 5.4), Vector3(0.9, 1.2, 4.8), 4.2, func(): return _pecho(am), 34.0)
	await _espera(4.2)
	am.pon("death_a", O, X, 0.01, false)                 # se desploma de frente (biblioteca CC0)
	_plano(Vector3(3.4, 0.9, 3.6), Vector3(2.8, 0.7, 3.0), 4.4, func(): return _pecho(am) - Vector3.UP * 0.4, 34.0)
	await _espera(4.4)
	am.pon("levanta_bocabajo", null, null, 0.6, false)   # y se levanta desde boca abajo (captura real)
	_plano(Vector3(2.8, 0.7, 3.0), Vector3(1.6, 1.3, 4.2), 6.6, func(): return _pecho(am) - Vector3.UP * 0.3, 34.0)
	await _espera(6.6)
	_titulo(7, "Su compañero lo ayuda a ponerse en pie")
	_pareja("lo_levantan", "levanta_a_otro", O, X)
	_plano(Vector3(2.4, 1.0, 4.4), Vector3(1.2, 1.4, 4.0), 6.2, _los_dos, 34.0)
	await _espera(6.2)
	# 8 · coge un objeto del suelo
	_titulo(8, "Interacción: recoge un objeto del suelo")
	var sr := O
	var bajo := _punto_mas_bajo("recoge", sr, X)
	caja.global_position = bajo[1]
	caja.visible = true
	_caja_mano = false
	am.pon("recoge", sr, X, 0.01, false)
	run.sebas.actua("espera", O + Vector3(1.9, 0, -1.2), Vector3(-1, 0, 0.6), 0.01)
	_plano(Vector3(1.6, 1.1, 3.4), Vector3(1.2, 1.2, 3.0), 4.4, func(): return _pecho(am) - Vector3.UP * 0.25, 32.0)
	await _espera(float(bajo[0]))
	_caja_mano = true
	await _espera(4.4 - float(bajo[0]))
	_caja_mano = false
	caja.visible = false
	# 9 · plano de cine: se dan la mano mientras la cámara gira alrededor
	_titulo(9, "Plano de cine: se encuentran y se dan la mano")
	_pareja("mano_anda_a", "mano_anda_b", O, X)
	_plano(Vector3(-2.6, 0.7, 3.2), Vector3(3.0, 1.9, 3.6), 4.6, _los_dos, 40.0, 24.0)
	await _espera(2.4)
	am.pon("saluda", null, null, 0.4)
	run.sebas.actua("choca_mano", null, null, 0.4)
	await _espera(2.2)
	rotulo.text = ""
	am.para(0.5)
	as_.para(0.5)
	await _espera(0.7)

## Cuándo y dónde tiene la mano derecha más cerca del suelo en un clip (para dejar ahí el objeto que va a coger)
func _punto_mas_bajo(clip: String, sitio: Vector3, mira: Vector3) -> Array:
	var c := ClipCuerpo.carga(Actuacion.DIR + clip)
	var mejor := [0.0, sitio]
	var y := INF
	var t := 0.0
	while t < c.dur:
		c.aplica(hm.skeleton, t, 1.0, sitio + Basis.looking_at(-mira, Vector3.UP) * c.paso(0.0, t), mira)
		var m := _mano(hm, "hand_r")
		if m.y < y:
			y = m.y
			mejor = [t, m]
		t += 0.1
	return mejor
