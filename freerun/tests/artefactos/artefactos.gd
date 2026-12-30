extends Node
## Artefactos de los Ancestrales. Partes (a la vez): sitios | historia | poderes | tesoro
##   godot --headless --fixed-fps 60 res://tests/artefactos/artefactos.tscn -- sitios
var mal := 0
var game: Node
var r: RuinasRun
var p: PlayerController
var mueve := Vector2.ZERO
var salta := false
var mant_salto := false

func ok(c: bool, t: String) -> void:
	mal += int(not c)
	print("[OK]   " if c else "[FAIL] ", t)

func fs(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ready() -> void:
	SaveData.records.erase(RuinasRun.CLAVE)
	SaveData.records.erase(Artefactos.CLAVE)
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await fs(10)
	r = RuinasRun.entrar(game)
	p = game.player
	game.router.enabled = true
	game.router.scripted = func(i: InputIntent, _n: int):
		i.move = mueve; i.sprint = mueve != Vector2.ZERO; i.jump_held = mant_salto; i.jump_pressed = salta
		salta = false
	await fs(60)
	var a := OS.get_cmdline_user_args()
	if a.is_empty() or "sitios" in a: await _sitios()
	if a.is_empty() or "historia" in a: await _historia()
	if a.is_empty() or "poderes" in a: await _poderes()
	for x in a:
		if x.begins_with("llegar"): await _llegar(int(x.substr(6)))
	if a.is_empty() or "tesoro" in a: await _tesoro()
	SaveData.records.erase(RuinasRun.CLAVE)
	SaveData.records.erase(Artefactos.CLAVE)
	SaveData.save()
	print("FIN: %d fallos" % mal)
	get_tree().quit(1 if mal else 0)

func _delante(id: String, m := 1.5) -> Vector3:
	var n: Node3D = r.rel._p[id].n
	return n.global_position + n.global_basis.z * m

func _sitios() -> void:
	var w := p.get_world_3d().direct_space_state
	for id: String in Reliquias.SITIOS:
		var n: Node3D = r.rel._p[id].n
		var propios: Array[RID] = []
		for b: Node in n.find_children("*", "CollisionObject3D", true, false): propios.append((b as CollisionObject3D).get_rid())
		var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(n.global_position + Vector3.UP * 1.0, n.global_position + Vector3.DOWN * 1.5, 1, propios))
		var d := n.global_position.y - (h.position as Vector3).y if h else 9.0
		var s := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(1.7, 1.9, 1.0) if not id.begins_with("altar") else Vector3(2.6, 1.9, 2.6)
		s.shape = b
		s.exclude = propios
		s.transform = Transform3D(n.global_basis, n.global_position + Vector3.UP * 1.25)
		var ch := w.intersect_shape(s)
		ok(absf(d) < 0.12 and ch.is_empty(), "sitio %s: suelo a %.2f, choca con %s" % [id, d, ch.map(func(x): return String(x.collider.name))])
		var lejos := 99.0
		for q: String in Precursores.FUERA: lejos = minf(lejos, (Precursores.FUERA[q] as Vector3).distance_to(n.global_position))
		ok(lejos > 1.5, "sitio %s: ningún Precursor encima (%.1f m)" % [id, lejos])
		game.place_player_at(_delante(id, 1.7) + Vector3.UP * 0.1, -n.global_basis.z)
		await fs(40)
		ok(r.rel.cerca == id and game.ui.touch.usable == r.rel.etiqueta(), "%s se alcanza de pie (%s, botón %s, atleta a %.2f)" % [id, r.rel.cerca, game.ui.touch.usable, p.global_position.distance_to(n.global_position)])

func _abre(id: String) -> void:
	game.place_player_at(_delante(id, 1.7) + Vector3.UP * 0.1, -(r.rel._p[id].n as Node3D).global_basis.z)
	await fs(40)
	p.usa_buffer = 0.2
	await get_tree().process_frame
	await get_tree().process_frame

func _historia() -> void:
	var ui: AltarUI = r.rel.ui
	for id: String in Artefactos.TEXTOS:
		await _abre(id)
		ok(ui.visible and ui.id == id and game.paused and Artefactos.leido(id), "%s se abre con AGARRAR y la partida espera" % id)
		var n := 0
		while ui.modo != "elige" and n < 40:
			ui.haz("sigue"); n += 1
		ui._t = 99.0
		await get_tree().process_frame
		await get_tree().process_frame
		ok(ui.modo == "elige" and ui._zonas.any(func(z): return z[1] == "op1"), "%s: llega a la pregunta en %d toques, con respuestas" % [id, n])
		ui.haz("op1"); ui.haz("sigue"); ui.haz("sigue")
		ok(not ui.visible and not get_tree().paused and not game.paused, "%s: al acabar se sigue jugando" % id)
	ok(RadioSebas.charla("columna").size() == 7 and RadioSebas.charla("aire").size() == 7 and RadioSebas.charla("paso").size() == 4, "la conversación cambia con lo que ya se sabía")
	ok(Artefactos.lleva() == ["medidas", "columna"], "se lleva dos cosas para Sebastián %s" % [Artefactos.lleva()])
	ok(Artefactos.informe() == "nombre", "sin salir solo puede contar lo que no hay que llevarle")
	RadioSebas.marca("hola")
	r.rel.radio.espera = 0.0
	r.hud._lines.clear(); r.hud._flash_t = 0.0
	p.global_position += Vector3(4, 0, 0)
	await fs(3)
	ok(not r.hud._lines.is_empty() and Artefactos.contado("nombre"), "Sebastián llama por radio")
	r._levanta(); await fs(5)
	ok(Artefactos.lleva().is_empty() and Artefactos.informe() == "letra", "al salir, lo recibe y lo estudia")
	for i: String in ["letra", "hueco", "resta"]:
		ok(Artefactos.informe() == i, "siguiente llamada: " + i); Artefactos.cuenta(i)
	ok(Artefactos.informe() == "", "no repite llamadas")
	# el altar
	ui = r.rel.ui
	SaveData.records[RuinasRun.CLAVE] = {}
	ok(Artefactos.saldo() == 0 and not Artefactos.entrega("brasa"), "sin Precursores no se consigue nada")
	var h := RuinasRun.hecho().duplicate()
	h["precursores"] = Precursores.FUERA.keys() + Precursores.de_sala().keys()
	SaveData.records[RuinasRun.CLAVE] = h
	var suma := 0
	for a: String in Artefactos.ORDEN: suma += int(Artefactos.CAT[a].p)
	ok(Artefactos.saldo() == 30 and suma == 30, "treinta huellas dan justo para los seis (%d)" % suma)
	await _abre("altar_a")
	ok(ui.visible and ui.modo == "altar", "el altar se abre")
	for i in 6:
		ui.haz("sel%d" % i); ui.haz("entrega")
	ok(Artefactos.pega("brasa") == "precursores" and Artefactos.precio("brasa") == 3, "despertarlos pide más Precursores")
	ok(Artefactos.saldo() == 0 and p.poderes.alas and p.poderes.caida and p.poderes.salto > 1.0 and p.poderes.trepa > 1.0 and p.poderes.estela and p.poderes.pisada, "los seis se consiguen y se notan al momento")
	ui.haz("codice"); await get_tree().process_frame
	ui.haz("cierra")
	game.mode = null
	r._teardown(); await fs(2)
	ok(not p.poderes.alas and p.poderes.salto == 1.0 and p.poderes.trepa == 1.0 and not p.poderes.caida and p.poderes.estela, "fuera de la aventura solo queda lo que se ve")

## Los que no están en la red de apoyos: se sube de verdad desde la calle, trepando con la palanca y SALTO
const ALTOS := ["tejado_n", "tejado_e", "contrafuerte_o", "contrafuerte_e", "tejado_so", "tejado_se", "tejado_ne", "tejado_no", "balcon", "fuente"]
func _llegar(parte: int) -> void:
	game.mode = null
	r._teardown(); await fs(2)
	OriginsRun.active = null
	CiudadRun.entrar(game)
	game.camera.set_process(false)
	await fs(20)
	var w := p.get_world_3d().direct_space_state
	for k in ALTOS.size():
		if k % 5 != parte: continue
		var t: Vector3 = Tesoro.CASCO[ALTOS[k]]
		var alto := 0.0
		var con := ""
		for n in 20:
			var v: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][n % 4]
			var u: Vector3 = v.cross(Vector3.UP) * [0.0, 1.7, -1.7, 3.3, -3.3][n / 4]
			var q: Vector3 = t + u
			var libre := false
			for m in 40:                                   # hacia fuera hasta la calle
				q -= v * 0.5
				var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 40, q.z), Vector3(q.x, -1, q.z), 1))
				var h2 := w.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 40, q.z) - v * 0.7, Vector3(q.x, -1, q.z) - v * 0.7, 1))
				if h and h2 and h.position.y < 0.1 and h2.position.y < 0.1:
					libre = true; break
			if not libre: continue
			q = Vector3(q.x, 0.1, q.z) - v * 0.6
			p.set_spawn(Transform3D(Basis(), q), v); p.respawn()
			p.camera_yaw = atan2(-v.x, -v.z)
			await fs(12)
			var top := 0.0
			var sin := 0
			game.router.scripted = func(i: InputIntent, f0: int):
				var f := _fr; _fr += 1
				i.move = Vector2(0, 1); i.sprint = false
				i.jump_pressed = f == 4 or f == 16 or (f % 45 == 4 and (p.is_on_floor() or String(p.escalada.m.get("tipo", "")) == "cornisa"))
				i.jump_held = f in range(4, 12) or f in range(16, 24)
			_fr = 0
			for f in 1500:
				await get_tree().physics_frame
				sin += 1
				if p.global_position.y > top + 0.1: top = p.global_position.y; sin = 0
				if sin > 240 or (top > t.y - 0.4 and p.state == PlayerController.State.GROUND and p.global_position.y > t.y - 0.6): break
			if top > alto: alto = top; con = "%s desde %s" % [v, q.snapped(Vector3.ONE * 0.1)]
			if alto > t.y - 0.4: break
		ok(alto > t.y - 0.4, "%s: se sube desde la calle hasta %.1f de %.1f (%s)" % [ALTOS[k], alto, t.y, con])

var _fr := 0
## Los de fuera de las Ruinas: El Casco, las pruebas y lo que se compra con ellos
func _tesoro() -> void:
	game.mode = null
	r._teardown(); await fs(2)
	OriginsRun.active = null
	var c := CiudadRun.entrar(game)
	await fs(30)
	var nodos: Array = c.ciudad.nodos
	var lejos := []
	# desde los toldos y los puestos (se suben desde la calle), hasta dónde se llega de apoyo en apoyo
	var ve := {}
	var pila := []
	for i in nodos.size():
		if nodos[i][0].y < 2.8: pila.append(i); ve[i] = true
	while not pila.is_empty():
		var i: int = pila.pop_back()
		for j in nodos.size():
			if not ve.has(j) and absf(nodos[j][0].x - nodos[i][0].x) < 4.2 and RedAire.pasa(nodos[i], nodos[j]):
				ve[j] = true; pila.append(j)
	for q: String in Tesoro.CASCO:
		var t: Vector3 = Tesoro.CASCO[q]
		var d := 99.0
		if t.y < 0.1: d = 0.0
		for i in ve: d = minf(d, (nodos[i][0] as Vector3).distance_to(t))
		game.place_player_at(t + Vector3.UP * 0.12, Vector3.FORWARD)
		await fs(25)
		var pl := p.global_position
		ok(p.state == PlayerController.State.GROUND and pl.distance_to(t) < 0.7 and ("casco_" + q) in Artefactos.fuera(), "El Casco %s: se pisa (%.2f) y se recoge" % [q, pl.distance_to(t)])
		if d > 0.3: lejos.append(q)
	print("fuera de la red de apoyos (se trepan, parte llegar): ", lejos)
	ok(Tesoro.de_casco() == 18 and Artefactos.saldo() == 18, "los dieciocho de la ciudad van a la bolsa")
	ok(Tesoro.gana(game, Tesoro.ids()) == 0, "no se cobran dos veces")
	game.mode = null
	c._teardown(); await fs(2)
	c = CiudadRun.entrar(game); await fs(5)
	ok(c.root.find_children("*", "Tesoro", true, false).is_empty() or (c.root.find_children("*", "Tesoro", true, false)[0] as Tesoro)._n.is_empty(), "al volver a la ciudad no salen otra vez")
	var n := 0
	for d: Dictionary in ChallengePark.LIST:
		n += Tesoro.prueba(game, d.id, 1); n += Tesoro.prueba(game, d.id, 3); n += Tesoro.prueba(game, d.id, 3)
	ok(n == 10, "las cinco pruebas dan dos cada una (%d)" % n)
	var pide := 0
	for a: String in Artefactos.ORDEN: pide += int(Artefactos.CAT[a].p2)
	ok(pide == Artefactos.saldo() and pide == 28, "lo de fuera da justo para despertar los seis (%d)" % pide)
	SaveData.records[RuinasRun.CLAVE] = {"precursores": Precursores.FUERA.keys() + Precursores.de_sala().keys()}
	for t: String in Artefactos.TEXTOS: Artefactos.lee(t)
	for k in 2:
		for a: String in Artefactos.ORDEN: ok(Artefactos.entrega(a), "%s %s" % ["despierta" if k else "consigue", a])
	Artefactos.aplica(p, true)
	ok(Artefactos.saldo() == 0 and not Artefactos.entrega("alas") and p.poderes.salto > 1.5 and p.poderes.vuela > 5.0 and p.poderes.trepa > 1.7 and p.poderes.blanda < 0.4 and p.poderes.empuje > 1.4 and p.poderes.brasa > 2.0, "despiertos dan más y no se cobran otra vez")

func _alto_salto(mant := false) -> Array:
	game.place_player_at(Vector3(-104, 4.1, -21.5), Vector3(1, 0, 0))
	await fs(30)
	var y0 := p.global_position.y
	salta = true
	var top := 0.0
	var fr := 0
	var vmin := 0.0
	mant_salto = true
	for i in 400:
		await get_tree().physics_frame
		if mant and fr == 14: mant_salto = false
		if mant and fr == 18: mant_salto = true
		if p.state == PlayerController.State.AIR:
			fr += 1
			top = maxf(top, p.global_position.y - y0)
			if fr > 60: vmin = minf(vmin, p.velocity.y)
		elif fr > 0: break
	mant_salto = false
	return [top, fr, vmin]

func _cae(alto: float) -> Array:
	game.place_player_at(Vector3(-104, 4.1, -21.5), Vector3(1, 0, 0))
	await fs(20)
	var v0: float = game.rpg.health if "rpg" in game and game.rpg else -1.0
	p.global_position.y += alto
	for i in 300:
		await get_tree().physics_frame
		if p.state != PlayerController.State.AIR and i > 5: break
	await fs(3)
	var res := [p.state, p.last_landing.has("posa"), v0 - (game.rpg.health if v0 >= 0.0 else -1.0), String(p.last_landing.get("quality", "?"))]
	await fs(150)
	return res

func _poderes() -> void:
	var a0: Array = await _alto_salto()
	p.poderes.salto = 1.38
	var a1: Array = await _alto_salto()
	ok(a1[0] > a0[0] * 1.6 and a1[0] < a0[0] * 2.1, "Bronce del Coloso: salta %.2f m en vez de %.2f" % [a1[0], a0[0]])
	var sin: Array = await _alto_salto(true)
	p.poderes.alas = true
	var con: Array = await _alto_salto(true)
	ok(con[1] > sin[1] * 1.45, "Sandalias Aladas: %.2f s en el aire en vez de %.2f" % [con[1] / 60.0, sin[1] / 60.0])
	p.poderes.salto = 1.0
	p.poderes.alas = false
	var c0: Array = await _cae(9.0)
	p.poderes.caida = true
	var c1: Array = await _cae(9.0)
	ok(c1[1] and c1[0] != PlayerController.State.CRASH and c1[2] <= 0.0, "Peso de la Montaña: 9 m con las manos en tierra, sin daño %s (antes %s)" % [c1, c0])
	var j1 := await _cae(0.8)
	ok(not j1[1], "una caída pequeña no cambia")
	# trepar: mismo movimiento, menos tiempo
	var n := game.get_children().filter(func(x): return x is Nitro)
	ok(n.size() == 1 and not n[0]._rayas.visible, "parado no hay rayas")
	# arrancar desde parado: siempre limpio, ni suelo roto ni estela, y se puede saltar enseguida
	game.place_player_at(Vector3(-104, 4.1, -21.5), Vector3(1, 0, 0))
	await fs(60)
	var roto := false
	for i in 50:
		mueve = Vector2(0, 1)
		await get_tree().physics_frame
		roto = roto or n[0]._pisa.visible or p.arrancada.activo or n[0].t < 0.5
	mueve = Vector2.ZERO
	ok(not roto and p.speed() > 3.5, "desde parado sale limpio (%.1f m/s)" % p.speed())
	# cambio de sentido
	var antes := 0.0
	for con_talon in [false, true]:
		p.poderes.pisada = con_talon; p.poderes.lanza = con_talon; p.poderes.estela = con_talon
		game.place_player_at(Vector3(-104, 4.1, -21.5), Vector3(1, 0, 0))
		await fs(60)
		mueve = Vector2(0, 1)
		await fs(80)
		var vm := 0.0
		var ray := false
		var ho := false
		var x0 := 0.0
		for i in 150:      # la cámara de cine ralentiza el giro
			mueve = Vector2(0, -1)
			await get_tree().physics_frame
			if n[0].t < 1.0: x0 += p.horizontal_velocity().length() / 60.0
			vm = maxf(vm, p.horizontal_velocity().length())
			ray = ray or n[0]._rayas.visible
			ho = ho or n[0]._pisa.visible
		mueve = Vector2.ZERO
		print("cambio de sentido, talón %s: %.2f m tras el empujón, %.2f m/s, rayas %s, suelo %s" % [con_talon, x0, vm, ray, ho])
		if con_talon: ok(x0 > antes * 1.10, "el Talón lanza: %.2f m en vez de %.2f" % [x0, antes])
		antes = x0
		if con_talon: ok(ray and ho, "con Brasa y Talón: estela y suelo quebrado al cambiar de sentido")
		else: ok(not ray and not ho, "con el nitro apagado, cambio de sentido limpio")
