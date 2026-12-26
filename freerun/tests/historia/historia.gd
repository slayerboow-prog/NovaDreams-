extends Node
## LA RUNA DEL ORIGEN · el guion entero, y Ruinas jugada con la campaña abierta.
##   godot --headless --fixed-fps 60 res://tests/historia/historia.tscn [-- --graba=<dir>]
var bien := 0
var mal := 0
var game: Node
var run: RuinasRun
var dichas: Array[String] = []

func ok(c: bool, t: String, d := "") -> void:
	bien += int(c)
	mal += int(not c)
	print("[%s] %s%s" % ["OK" if c else "FAIL", t, "" if c else "  → " + d])

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--graba="):
			dir = a.trim_prefix("--graba=")
	if dir == "":
		_guion()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	var antes := {}
	for k in [Campana.CLAVE, RuinasRun.CLAVE]:
		antes[k] = SaveData.records.get(k, null)
		SaveData.records.erase(k)
	if dir != "":
		await _graba(dir)
	else:
		await _visiones()
		await _juego()
	OriginsRun.leave(game, false)
	for k in antes:
		SaveData.records.erase(k)
		if antes[k] != null:
			SaveData.records[k] = antes[k]
	SaveData.save()
	if dir == "":
		print("HISTORIA %d/%d" % [bien, bien + mal])
	get_tree().quit(1 if mal else 0)

func _guion() -> void:
	var g := Guion.todo()
	var ids := 0
	for a: String in Guion.ARCHIVOS:
		ids += FileAccess.get_file_as_string("res://historia/%s.txt" % a).count("\n@ ")
	ok(ids == g.size() and ids > 140, "ningún identificador repetido (%d escenas y documentos)" % g.size(), str(ids))
	var fallos := []
	var gente := {}
	for id in g:
		var e: Dictionary = g[id]
		if e.lineas.is_empty() or not e.tipo in ["escena", "radio", "charla", "eco", "doc"] or e.cuando == "" or e.titulo == "":
			fallos.append(id)
		for l in e.lineas:
			gente[l[0]] = true
			if String(l[1]).length() > 200 or String(l[0]) != String(l[0]).to_upper() or String(l[0]).length() > 20:
				fallos.append("%s: %s" % [id, l])
		if e.tipo == "radio" and e.lineas.size() > 7:
			fallos.append("%s: radio larga" % id)
	ok(fallos.is_empty(), "todas tienen título, momento y diálogo de tamaño legible", str(fallos))
	var habla := 0
	for id in g:
		habla += int(g[id].lineas.any(func(l): return l[0] == "TÚ"))
	var gestos := {}
	var malos := []
	for id in g:
		for l in g[id].lineas:
			if l[0] == "SEBASTIÁN":
				gestos[l[2] if l[2] != "" else "principal"] = true
			if l[2] != "" and (l[0] != "SEBASTIÁN" or not l[2] in Retratos.EXPRESIONES):
				malos.append([id, l])
	ok(malos.is_empty() and gestos.size() == Retratos.EXPRESIONES.size(), "Sebastián usa sus siete expresiones y ninguna otra", str(malos, gestos.keys()))
	for e: String in Retratos.EXPRESIONES + ["cuerpo"]:
		ok(Retratos.imagen("SEBASTIÁN", e) != null, "ilustración: %s" % e)
	Retratos.suelta()
	var m := [[0.5, "sonrisa"], [1.4, "sorpresa"], [2.0, "inventada"]]
	ok(Retratos.expresion("", m, 0.1) == "principal" and Retratos.expresion("serio", m, 0.1) == "serio"
		and Retratos.expresion("", m, 0.6) == "sonrisa" and Retratos.expresion("", m, 3.0) == "sorpresa", "la expresión cambia en el segundo marcado de la grabación")
	ok(habla > g.size() / 2, "el jugador habla en más de la mitad (%d)" % habla)
	for c: String in ["02_reino", "03_puntual", "04_nexus9", "05_primitiva", "07_final"]:
		ok(g.values().any(func(e): return e.capitulo == c and e.lineas.any(func(l): return l[0] == "LÁZARO")), "Lázaro habla en %s" % c)
	var todo := ""
	for a: String in Guion.ARCHIVOS:
		todo += FileAccess.get_file_as_string("res://historia/%s.txt" % a).to_lower()
	ok(not ["odín", "vikingo", "valhalla", "asgard", "escandinav", "nórdic"].any(func(x): return todo.contains(x)), "sin temática nórdica")

## Espera a que se diga la escena entera
## Las visiones cósmicas: existen, duran lo suyo, paran el juego y lo devuelven
func _visiones() -> void:
	for esc in Dialogo.VISION:
		ok(not Guion.escena(esc).is_empty() and Estallido.existe(Dialogo.VISION[esc]), "la visión de %s existe" % esc)
	for id in Estallido.TOMAS:
		var e := Estallido.lanza(self, id, true)
		var fin := [false]
		e.terminado.connect(func(): fin[0] = true)
		e.manual = true
		var paro := get_tree().paused
		var s := 0.0
		while not fin[0] and s < 60.0:
			e.avanza(1.0 / 30.0)
			s += 1.0 / 30.0
		var golpes: int = e.eventos.filter(func(x): return x[1] == "golpe").size()
		await get_tree().process_frame
		await get_tree().process_frame
		ok(paro and not get_tree().paused and absf(s - Estallido.dura(id)) < 0.3 and golpes >= 2, "visión %s: %.1f s, %d golpes, para el juego y lo devuelve" % [id, s, golpes], str([paro, get_tree().paused, s]))

func oye(id: String, seg := 45.0) -> bool:
	for i in int(seg * 60):
		if id in dichas:
			return true
		await get_tree().physics_frame
	return false

func _entra() -> void:
	run = RuinasRun.entrar(game)
	run.hud.dialogo.termina.connect(func(id): dichas.append(id))

func _pon(p: Vector3, d := Vector3.RIGHT) -> void:
	game.place_player_at(p, d)
	game.camera.snap()
	await frames(20)

func _juego() -> void:
	Campana.abierta = false
	_entra()
	await frames(400)
	ok(dichas.is_empty() and not run.hud.dialogo.hablando() and Campana.estado().is_empty(), "con la campaña cerrada, Ruinas sigue como estaba")
	OriginsRun.leave(game, false)
	SaveData.records.erase(RuinasRun.CLAVE)
	Campana.abierta = true
	_entra()
	await frames(100)
	ok(run.hud.dialogo._id == "" and not run.hud.dialogo._pres.is_empty() and run.hud._card.is_empty(), "la expedición se presenta con Sebastián, sin otro cartel ni voz encima")
	ok(await oye("r_llegada"), "Sebastián saluda al llegar")
	var pl: PlayerController = game.player
	await _pon(RuinasExteriores.BRUNO + Vector3(1.6, 0.1, 1.6))
	ok(await oye("r_bruno"), "primera charla con Bruno")
	await _pon(RuinasExteriores.BRUNO + Vector3(9.0, 0.1, 6.0))
	ok(await oye("r_bruno_radio"), "al alejarse, Sebastián comenta la lista")
	for q in ["r_bruno2", "r_bruno3"]:
		await _pon(RuinasExteriores.BRUNO + Vector3(1.6, 0.1, 1.6))
		ok(await oye(q), "Bruno: %s" % q)
		await _pon(RuinasExteriores.BRUNO + Vector3(9.0, 0.1, 6.0))
	await _pon(RuinasExteriores.BRUNO + Vector3(1.6, 0.1, 1.6))
	ok(not run.hud._lines.is_empty(), "después, Bruno vuelve a sus frases de siempre")
	await frames(700)
	await _pon(Vector3(3.5, 0.1, 0))
	ok(await oye("r_foro") and run._puente_roto and dichas.find("r_puente") in range(dichas.find("r_foro")), "al hundirse el puente lo comentan, y después el Foro", str(dichas))
	await _pon(Vector3(29.5, 0.1, -7.5))
	ok(await oye("r_guardianes"), "la Galería de los Guardianes")
	var n := 0
	for p in RuinasRun.PALANCAS:
		run.mec.echar(p, true)
		run._on_palanca(p)
		n += 1
		ok(await oye(["r_agua1", "r_agua2", "r_foro_vivo"][n - 1]), "agua %d de 3" % n)
	await _pon(TajoCanteros.VUELTA, Vector3.FORWARD)
	ok(await oye("r_tajo"), "el Tajo de los Canteros")
	run.tajo.entra()
	ok(await oye("r_sala"), "dentro de la Sala del Salto")
	run.tajo._logro("parejas")
	ok(await oye("r_parejas") and await oye("r_eco") and dichas.find("r_parejas") < dichas.find("r_eco"), "habla el Eco y después lo comentan")
	run.tajo._logro("sello")
	ok(await oye("r_sello1"), "el primer sello")
	var unicas := {}
	for d in dichas:
		unicas[d] = true
	ok(unicas.size() == dichas.size(), "ninguna se repite (%d)" % dichas.size(), str(dichas))
	# guardar, salir y volver
	SaveData.load_data()
	ok(Campana.vista("r_sello1") and Campana.vista("r_llegada"), "el progreso está en la partida guardada")
	OriginsRun.leave(game, false)
	var antes := dichas.size()
	_entra()
	await frames(500)
	ok(dichas.size() == antes and not run.hud.dialogo.hablando(), "al volver a entrar no se repite nada")
	# a medias no cuenta como vista
	run.cuenta("r_mapa")
	await frames(90)
	game.in_menu = true
	var t := run.hud.dialogo._t
	await frames(60)
	ok(is_equal_approx(t, run.hud.dialogo._t) and not run.hud.dialogo.visible, "en el menú la conversación espera")
	game.in_menu = false
	OriginsRun.leave(game, false)
	ok(not Campana.vista("r_mapa"), "una conversación a medias se podrá volver a oír")
	ok(Campana.dimension_abierta("ruinas") and not Campana.dimension_abierta("reino"), "el Reino está cerrado sin el primer fragmento")
	Campana.gana_fragmento("paso")
	Campana.gana_fragmento("paso")
	ok(Campana.dimension_abierta("reino") and not Campana.dimension_abierta("nexus9") and Campana.fragmentos() == 1, "el fragmento abre el Reino, y solo el Reino")
	SaveData.records[Campana.CLAVE] = {"vistas": 7, "fragmentos": []}
	ok(not Campana.vista("r_llegada") and Campana.fragmentos() == 0, "una partida estropeada no rompe la campaña")
	Campana.abierta = false

## Capturas a la resolución que diga la ventana (entre foto y foto no se dibuja: así va rápido)
func _graba(dir: String) -> void:
	Settings.force_touch_ui = OS.get_cmdline_user_args().has("--tactil")
	RenderingServer.render_loop_enabled = false
	Campana.abierta = true
	_entra()
	var d: Dialogo = run.hud.dialogo
	await _foto(dir, "0_presenta", 150)
	d._pres = []
	var pl := [["r_llegada", 0], ["r_sello1", 1], ["r_llegada", 2], ["r_disco_b", 2], ["r_foro_vivo", 1], ["r_foro", 0], ["r_llegada", 4], ["p_decision", 1]]
	for i in pl.size():
		d._cola.clear()
		d._id = pl[i][0]
		d._n = pl[i][1]
		d._t = 0.0
		d._entra = 1.0
		d._compone()
		await _foto(dir, "%d_%s_%d" % [i + 1, pl[i][0], pl[i][1]], 75)
	# el fundido entre dos gestos, a mitad
	d._id = "r_llegada"
	d._n = 0
	d._t = 0.5
	d._compone()
	await frames(20)
	d._n = 1
	d._t = 0.0
	d._compone()
	await _foto(dir, "9_fundido", 7)
	Campana.abierta = false

func _foto(dir: String, n: String, espera: int) -> void:
	await frames(espera)
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, n], 0.92)
	RenderingServer.render_loop_enabled = false
