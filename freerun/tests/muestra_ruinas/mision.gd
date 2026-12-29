extends Node3D
## El Foro jugado de principio a fin con el personaje real: puente, peso, tiempo y otra orilla.
##   godot res://tests/muestra_ruinas/mision.tscn -- --parte=puente|peso|reloj|orilla|foso|caida|escombros|dentro|losa|tajo|todo [--out=<dir>]
var game: Node
var player: PlayerController
var run: RuinasRun
var arg := {}
var meta := Vector3.INF          # hacia dónde camina
var corre := false
var agarra := false
var salta := false
var mantiene := 0
var bien := 0
var mal := 0
var _viejo = null

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await frames(3)
	_viejo = SaveData.records.get(RuinasRun.CLAVE, null)
	SaveData.records.erase(RuinasRun.CLAVE)
	run = RuinasRun.entrar(game)
	player = game.player
	game.router.scripted = _drive
	await frames(30)
	var p: String = arg.get("parte", "todo")
	for k in (["puente", "peso", "reloj", "orilla"] if p == "todo" else p.split(",")):
		await call("_" + k)
	var con := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	await _salir()
	print("RESULTADO bien ", bien, " mal ", mal, " dibujos ", con)
	SaveData.records.erase(RuinasRun.CLAVE)
	if _viejo != null:
		SaveData.records[RuinasRun.CLAVE] = _viejo
	SaveData.save()
	get_tree().quit(1 if mal else 0)

func _drive(i: InputIntent, _fr: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = corre
	i.jump_held = mantiene > 0
	mantiene -= 1
	i.tuck = false
	i.jump_pressed = salta
	salta = false
	i.grab_pressed = agarra
	agarra = false
	if meta != Vector3.INF:
		var d := meta - player.global_position
		d.y = 0.0
		if d.length() > 0.05:
			d = d.normalized()
			var y: float = player.camera_yaw
			i.move = Vector2(d.dot(Vector3(cos(y), 0, -sin(y))), d.dot(Vector3(-sin(y), 0, -cos(y))))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func ok(c: bool, t: String) -> void:
	bien += int(c)
	mal += int(not c)
	print("OK   " if c else "FALLO ", t, "" if c else "   pos %s estado %d" % [player.global_position, player.state])

## Camina en recto hasta quedar a menos de r (en planta); devuelve si llegó.
func ve(p: Vector3, r := 0.35, mx := 420) -> bool:
	meta = p
	for i in mx:
		var d := p - player.global_position
		if Vector2(d.x, d.z).length() < r:
			meta = Vector3.INF
			return true
		await get_tree().physics_frame
	meta = Vector3.INF
	return false

func pon(p: Vector3, d: Vector3) -> void:
	meta = Vector3.INF
	game.place_player_at(p, d)
	game.camera.snap()
	await frames(25)

func foto(n: String) -> void:
	if not arg.has("out"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [arg.out, n], 0.93)

## Salta de apoyo en apoyo hasta p; devuelve si se quedó encima.
func salto(p: Vector3, antes := 5, tiene := 10, r := 0.95) -> bool:
	meta = p
	await frames(antes)
	salta = true
	mantiene = tiene
	await frames(6)
	for i in 130:
		var d := p - player.global_position
		if Vector2(d.x, d.z).length() < 0.3 and player.state != PlayerController.State.AIR:
			meta = Vector3.INF
		if player.state == PlayerController.State.GROUND and absf(d.y) < 0.3 and Vector2(d.x, d.z).length() < r:
			meta = Vector3.INF
			await frames(12)
			d = p - player.global_position
			return absf(d.y) < 0.3 and Vector2(d.x, d.z).length() < r
		await get_tree().physics_frame
	meta = Vector3.INF
	return false

func _llegada() -> void:
	await foto("x_llegada")
	ok(player.global_position.y > 3.9 and player.global_position.x < -135.0, "aparece ante la Puerta del Origen")
	var vio := true
	for q in [Vector3(-126, 0, -38.2), Vector3(-104, 0, -41), Vector3(-86, 0, -40), Vector3(-80, 0, -28), Vector3(-80, 0, -13), Vector3(-80, 0, -1), Vector3(-62, 0, 0), Vector3(-41, 0, 0)]:
		vio = vio and await ve(q, 0.8, 900)
		if q.x == -86:
			await foto("x_via")
		if q.z == -13:
			await foto("x_escalinata")
	ok(vio and absf(player.global_position.y) < 0.4, "la vía baja por la escalinata hasta el puente")
	ok((run.cp[0] as Vector3).distance_to(Vector3(-41, 0.1, 0.3)) < 0.5, "punto de control del puente")

func _pilares() -> void:
	var l: Array = run.ext.pil
	await pon(l[0] + Vector3.UP * 0.1, l[1] - l[0])
	await foto("x_pilares")
	for i in range(1, l.size()):
		if not await salto(l[i]):
			ok(false, "pilar %d" % i)
			return
	ok(run.ext.hechos.has("pilares"), "once pilares sin tocar el suelo: eco de luz")
	var arriba := Vector3(-114.6, 9.35, -63.2)
	meta = arriba
	salta = true
	mantiene = 12
	for i in 240:
		if player.global_position.y > 9.2 and player.state == PlayerController.State.GROUND:
			break
		if i % 40 == 39:
			salta = true
			mantiene = 12
		await get_tree().physics_frame
	ok(player.global_position.y > 9.2, "del último pilar al canal del acueducto")

func _viga() -> void:
	await pon(Vector3(-115.0, 9.4, -64.0), Vector3(1, 0, 0))
	await foto("x_viga")
	ok(await ve(Vector3(-101.2, 0, -64), 0.5, 900) and player.global_position.y > 9.0, "cruza la Viga")
	await frames(40)                                # frena en la punta antes de bajar
	await ve(Vector3(-98.0, 0, -64), 1.0, 200)
	await frames(40)
	ok(player.global_position.y > 6.9 and player.global_position.y < 7.6, "de la viga al muro del Palacio")

func _palacio() -> void:
	await pon(Vector3(-88.0, 7.3, -62.5), Vector3(0, 0, -1))        # sobre el muro central
	await foto("x_palacio")
	var bien_ := await ve(Vector3(-88.0, 0, -74.4), 0.35, 500)
	ok(bien_ and player.global_position.y > 6.9, "recorre lo alto del muro")
	meta = Vector3(-84.5, 9, -75.5)
	salta = true
	mantiene = 14
	for i in 260:
		if player.global_position.y > 8.9 and player.state == PlayerController.State.GROUND:
			break
		if i % 45 == 44:
			salta = true
			mantiene = 14
		await get_tree().physics_frame
	ok(player.global_position.y > 8.9, "se encarama al suelo alto")
	await ve(Vector3(-79.2, 0, -76), 0.4)
	corre = true
	ok(await salto(Vector3(-74.6, 9.0, -76), 6, 12, 1.6), "salta al segundo suelo")
	corre = false
	await ve(Vector3(-72.4, 0, -76.4), 0.6)
	ok(run.ext.hechos.has("fragmento1"), "recoge el Fragmento de mapa 1")

func _laberinto() -> void:
	await pon(Vector3(-83.4, 4.1, -56.0), Vector3(0, 0, -1))
	var bien_ := true
	for q in [Vector3(-83.6, 0, -59.6), Vector3(-91.0, 0, -59.9), Vector3(-92.6, 0, -66), Vector3(-97.0, 0, -66), Vector3(-97.2, 0, -84), Vector3(-90, 0, -84.4), Vector3(-83.5, 0, -84.4)]:
		bien_ = bien_ and await ve(q, 0.7, 500)
	ok(bien_, "el laberinto se puede recorrer a pie hasta el fondo")

func _obeliscos() -> void:
	var l: Array = run.ext.obe
	await pon(l[0] + Vector3.UP * 0.1, l[1] - l[0])
	await foto("x_obeliscos")
	for i in range(1, l.size()):
		if not await salto(l[i], 5, 10, 0.8):
			ok(false, "obelisco %d" % i)
			return
	ok(run.ext.hechos.has("obeliscos"), "16 obeliscos: %.1f s" % float(run.ext.hechos.get("obeliscos", 0)))

func _escenario() -> void:
	await pon(Vector3(-58, 4.3, -24), Vector3(0, 0, -1))
	await foto("x_anfiteatro")
	for d in [["perfect", "Backflip", 1.0], ["perfect", "Backflip", 1.0], ["clean", "Front Flip", 1.0]]:
		player.landed.emit({"quality": d[0], "trick": {"name": d[1], "difficulty": d[2]}, "error": 0.0, "impact": 3.0, "rolled": false, "hard": false, "air_time": 0.8, "drop": 0.0})
	ok(run.ext.acto > 0.0 and run.ext.puntos == 256, "repetir acrobacia puntúa menos (%d)" % run.ext.puntos)
	run.ext.acto = 0.05
	await frames(10)
	ok(int(run.ext.hechos.get("escenario", -1)) == 0, "medalla de bronce")

func _puente() -> void:
	await pon(Vector3(-41, 0.1, 0.3), Vector3.RIGHT)
	await foto("a_llegada")
	corre = true
	meta = Vector3(3.5, 0, 0)
	var listo := false
	var v: Array = run.plaza.man.vanos
	var bordes := [float(v[3][1]) + 0.13, float(v[5][1]) + 0.13]     # el corredor ve el hueco y lo salta
	for i in 900:
		if not bordes.is_empty() and player.global_position.x > bordes[0]:
			bordes.pop_front()
			salta = true
			mantiene = 14
		if i == 200:
			await foto("b_puente")
		if player.global_position.x > 2.0:
			listo = true
			break
		await get_tree().physics_frame
	corre = false
	meta = Vector3.INF
	ok(listo and player.global_position.y > -0.5, "cruza el puente corriendo sin caer")
	await frames(20)
	ok(float(run.cp[0].x) > 0.0, "punto de control al llegar al Foro")
	await frames(150)
	ok(run._puente_roto, "el puente se ha hundido")
	await foto("c_foro")

## Se cae al foso con el puente hundiéndose y tiene que volver a subir por los trozos y acabar en el Foro.
func _caida() -> void:
	var der = run.plaza.derrumbe
	await pon(Vector3(-41, 0.1, 0.3), Vector3.RIGHT)
	corre = true
	meta = Vector3(3.5, 0, 0)
	for i in 900:                                # se para a mitad del puente y cae con él, entre los trozos
		if player.global_position.y < -2.0 or player.global_position.x > -13.0:
			break
		await get_tree().physics_frame
	corre = false
	meta = Vector3.INF
	var bajo := 0.0
	for i in 490:                                # puede caer y agarrarse enseguida a un trozo: cuenta lo más bajo que ha llegado
		bajo = minf(bajo, player.global_position.y)
		await get_tree().physics_frame
	ok(bajo < -2.0, "cae con el puente (hasta %.1f m)" % bajo)
	print("CAE en ", player.global_position.snapped(Vector3.ONE * 0.1), " salud ", game.rpg.health if "rpg" in game and "health" in game.rpg else "?")
	await foto("k_caida")
	await frames(60)
	await _remonta("nada más caer")
	# y desde cada hueco, entre los cascotes recién caídos y ya quietos
	for x: float in [-28.0, -26.0, -22.0, -18.0, -14.0, -10.0, -7.0, -4.0]:
		await pon(Vector3(x, 0.4, 0.4), Vector3.RIGHT)
		await frames(110)
		await _remonta("desde x %.0f" % x)
	ok(der.sepultado_max < 1.2, "nunca se queda dentro de una piedra (como mucho %.2f s)" % der.sepultado_max)

## El personaje cae con el puente o anda entre sus restos y se juega a correr y saltar como haría cualquiera:
## no puede quedarse «en el aire» sin moverse, ni dentro de una piedra, ni tropezar, y SALTO tiene que responder.
## --tramo=k/n reparte los casos entre procesos
func _escombros() -> void:
	var der = run.plaza.derrumbe
	var k := 0
	var n := 1
	if arg.has("tramo"):
		k = int(String(arg.tramo).split("/")[0])
		n = int(String(arg.tramo).split("/")[1])
	var tot := {"casos": 0, "colgado": 0, "clavado": 0, "sin_salto": 0, "caidas": 0, "hundido": 0, "ciega": 0}
	# 1) se para en un punto del puente y cae con él
	var j := 0
	for x: float in [-25.0, -24.0, -22.5, -17.0, -16.2, -14.5, -9.5]:       # sobre los arcos: las pilas aguantan más
		for z: float in [-1.4, 0.0, 0.8, 1.6]:
			j += 1
			if (j - 1) % n != k:
				continue
			run._levanta()
			der = run.plaza.derrumbe
			await pon(Vector3(-41, 0.1, z), Vector3.RIGHT)
			corre = true
			meta = Vector3(3.5, 0, z)
			for i in 600:
				if player.global_position.x > x or player.global_position.y < -1.0:
					break
				await get_tree().physics_frame
			corre = false
			meta = Vector3.INF
			for i in 420:
				if player.global_position.y < -0.8:
					break
				await get_tree().physics_frame
			if player.global_position.y > -0.8:
				print("NOCAE ", x, " ", z, " ", player.global_position)
				continue
			await _zarandea(j, "cae en %s" % player.global_position.snapped(Vector3.ONE * 0.1), der, tot, 600)
	# 2) ya hundido y quieto
	j = 0
	for x: float in ([] if arg.has("rapido") else [-36.0, -32.0, -28.0, -24.0, -20.0, -16.0, -12.0, -8.0, -4.0]):
		for z: float in [-2.4, -0.7, 0.7, 2.4]:
			j += 1
			if (j - 1) % n != k:
				continue
			game.place_player_at(Vector3(x, 0.6, z), Vector3.RIGHT)
			await frames(2)
			await _zarandea(j, "quieto en %.0f %.1f" % [x, z], der, tot, 420)
	print("ESCOMBROS ", tot)
	ok(tot.colgado == 0, "nunca se queda colgado en el aire entre los escombros (%d de %d)" % [tot.colgado, tot.casos])
	ok(tot.clavado == 0 and tot.sin_salto == 0, "corre y salta desde cualquier punto (%d clavado, %d sin salto)" % [tot.clavado, tot.sin_salto])
	ok(tot.caidas == 0, "no se tropieza con los trozos (%d)" % tot.caidas)
	ok(tot.hundido == 0, "nunca se queda dentro de una piedra (%d)" % tot.hundido)
	ok(tot.ciega == 0, "la cámara no se queda encerrada más de 1,5 s (%d)" % tot.ciega)

## Encima de una losa empinada, o encajado entre dos en V: SALTO tiene que saltar, no dar tirabuzones.
func _losa() -> void:
	for caso in [["losa a 55°", [[55.0, 0.0]]], ["losa a 60°", [[60.0, 0.0]]], ["V de 60°", [[60.0, -1.0], [-60.0, 1.0]]], ["V de 70°", [[70.0, -0.75], [-70.0, 0.75]]], ["V de 80°", [[80.0, -0.5], [-80.0, 0.5]]]]:
		var c := Vector3(12, 0.0, 0.0)
		var l := []
		for d in caso[1]:
			var b := RigidBody3D.new()
			b.freeze = true
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(4.0, 0.4, 3.0)
			cs.shape = bx
			b.add_child(cs)
			run.root.add_child(b)
			b.global_position = c + Vector3(float(d[1]), 3.0, 0)
			b.rotation.z = -deg_to_rad(float(d[0])) if d[1] <= 0.0 else -deg_to_rad(float(d[0]))
			l.append(b)
		game.place_player_at(c + Vector3(0.0, 5.2, 0), Vector3.RIGHT)
		meta = Vector3.INF
		var colgado := 0
		var peor := 0
		var ant := player.global_position
		var alto := 0.0
		var giro := 0.0
		for i in 240:
			if i % 60 == 40:
				salta = true
				mantiene = 10
			if i % 60 == 41:
				ant = player.global_position
			await get_tree().physics_frame
			var q := player.global_position
			colgado = colgado + 1 if player.state == PlayerController.State.AIR and player.velocity.y <= 0.5 and absf(q.y - ant.y) < 0.02 else 0
			peor = maxi(peor, colgado)
			if i % 60 > 41:
				alto = maxf(alto, q.y - ant.y)
			giro = maxf(giro, absf(player.tricks.total_pitch) + absf(player.tricks.basis.get_euler().y))
		ok(alto > 0.15 and peor < 25, "%s: SALTO salta (sube %.2f m, colgado %d f, giro %.1f, acaba %s)" % [caso[0], alto, peor, giro, player.global_position.snapped(Vector3.ONE * 0.01)])
		for b in l:
			b.free()

## Metido dentro de cada trozo ya caído (como si el derrumbe lo hubiera cubierto): tiene que salir solo y poder correr y saltar.
## Del Foro al Tajo de los Canteros, dentro de la Sala del Salto, fuera y otra vez dentro con la partida guardada
func _tajo() -> void:
	await pon(Vector3(20, 0.1, -37.5), Vector3.FORWARD)
	corre = true
	ok(await ve(Vector3(20, 0, -52), 0.8, 500), "se corre por la calzada hasta el tajo")
	await foto("t_tajo")
	ok(run.tajo._visto and run.cp[0] == TajoCanteros.VUELTA, "el tajo se presenta y guarda el punto")
	corre = false
	meta = Vector3(20, 0, -68)
	for i in 300:
		await get_tree().physics_frame
		if run.tajo.dentro and not run._busy: break
	meta = Vector3.INF
	await frames(60)
	await foto("t_dentro")
	var s: SalaSalto = run.tajo.sala
	ok(run.tajo.dentro and s != null and player.state == PlayerController.State.GROUND, "se entra andando en la Sala del Salto")
	ok(not run.plaza.visible and s.visible and run.marker() != null, "dentro solo se dibuja la sala y hay rombo de guía")
	if s == null: return
	await ve(TajoCanteros.SALA + Vector3(9.4, 0, 6.5), 0.4)
	await foto("t_sala")
	s._hecho("parejas")
	s._hecho("K03")
	game.place_player_at(TajoCanteros.SALA + Vector3(-8.6, 0.1, 7.0), Vector3.FORWARD)
	await frames(20)
	game.place_player_at(TajoCanteros.SALA + Vector3(5, -13.0, 40), Vector3.FORWARD)
	await frames(60)
	ok(s.to_local(player.global_position).distance_to(Vector3(-8.6, 0, 7.0)) < 0.6, "si se cae, vuelve al último punto de la sala")
	game.place_player_at(TajoCanteros.SALA + Vector3(12.0, 0.1, 6.5), Vector3.RIGHT)
	await frames(10)
	meta = TajoCanteros.SALA + Vector3(20, 0, 6.5)
	for i in 300:
		await get_tree().physics_frame
		if not run.tajo.dentro and not run._busy: break
	meta = Vector3.INF
	await frames(30)
	await foto("t_sale")
	ok(not run.tajo.dentro and run.plaza.visible and not s.visible and player.global_position.distance_to(TajoCanteros.VUELTA) < 1.5, "se sale por la puerta y vuelve el mapa")
	ok((RuinasRun.hecho().get("sala1", {}) as Dictionary).has("parejas") and RuinasRun.hecho().get("en", "") == "tajo", "la partida queda guardada")
	await _salir()
	run = RuinasRun.entrar(game)
	player = game.player
	game.router.scripted = _drive
	await frames(40)
	ok(player.global_position.distance_to(TajoCanteros.VUELTA) < 2.0, "al volver a la región se sigue desde el tajo")
	meta = Vector3(20, 0, -68)
	for i in 400:
		await get_tree().physics_frame
		if run.tajo.dentro and not run._busy: break
	meta = Vector3.INF
	await frames(20)
	ok(run.tajo.dentro and run.tajo.sala.hechos.has("parejas") and bool(run.tajo.sala.cofres["K03"].on), "y la sala está como se dejó")
	await _salir()
	run = RuinasRun.entrar(game)
	player = game.player
	game.router.scripted = _drive
	await frames(30)
	ok(run.plaza.visible and not run.tajo.dentro, "salir de la región desde dentro del Templo no deja nada roto")
	await pon(Vector3(20, 0.1, -37.5), Vector3.FORWARD)

func _dentro() -> void:
	var der = run.plaza.derrumbe
	await pon(Vector3(-41, 0.1, 0.0), Vector3.RIGHT)
	corre = true
	meta = Vector3(3.5, 0, 0)
	for i in 900:
		if player.global_position.y < -2.0 or player.global_position.x > -11.0:
			break
		await get_tree().physics_frame
	corre = false
	meta = Vector3.INF
	await frames(480)
	var tot := {"casos": 0, "colgado": 0, "clavado": 0, "sin_salto": 0, "caidas": 0, "hundido": 0, "ciega": 0}
	var l := []
	for v in der.vanos.values():
		for tr in v.trozos:
			if tr.libre and tr.tipo != "suelta" and is_instance_valid(tr.body) and tr.body.global_position.y < -3.0:
				l.append(tr.body.global_position)
	print("TROZOS ", l.size())
	for j in range(int(arg.get("desde", "0")), l.size(), int(arg.get("paso", "3"))):
		game.place_player_at(l[j] - Vector3(0, 0.5, 0), Vector3.RIGHT)
		await _zarandea(j, "dentro del trozo %d %s" % [j, (l[j] as Vector3).snapped(Vector3.ONE * 0.1)], der, tot, 240)
	print("DENTRO ", tot)
	ok(tot.casos > 8 and tot.colgado + tot.clavado + tot.sin_salto + tot.hundido + tot.ciega == 0, "metido en una piedra, sale solo y vuelve a correr y saltar (%s)" % tot)

func _zarandea(j: int, que: String, der, tot: Dictionary, dura: int) -> void:
	var aire := 0
	var aire_m := 0
	var quieto_m := 0
	var dentro := 0
	var dentro_m := 0
	var ciega := 0                    # cámara pegada al cuerpo: no se ve nada
	var ciega_m := 0
	var mov := 0.0
	var subio := 0
	var caidas := 0
	var de := []
	var est := player.state
	var ant := player.global_position
	var anc := ant
	var forma := CapsuleShape3D.new()
	forma.radius = 0.14
	forma.height = 1.3
	var pq := PhysicsShapeQueryParameters3D.new()
	pq.shape = forma
	pq.collision_mask = 0xffffffff
	pq.exclude = [player.get_rid()]
	for i in dura:
		# medio tiempo hacia la salida, como quien quiere cruzar; el otro medio, por donde sea
		var a := 0.0 if j % 2 == 0 or (i / 70) % 2 == 0 else TAU * float((j * 7 + i / 70) % 8) / 8.0
		meta = player.global_position + Vector3(cos(a), 0, sin(a)) * 5.0
		corre = i % 140 < 100
		if i % 45 == 30:
			salta = true
			mantiene = 10
		await get_tree().physics_frame
		var q := player.global_position
		mov += q.distance_to(ant)
		# en el aire y sin salir de una bola de 15 cm
		if player.state == PlayerController.State.AIR and q.distance_to(anc) < 0.15:
			aire += 1
		else:
			aire = 0
			anc = q
		if aire > quieto_m:
			quieto_m = aire
			de = [i, q.snapped(Vector3.ONE * 0.01), player.velocity.snapped(Vector3.ONE * 0.1)]
		if i % 45 > 30 and i % 45 < 44 and q.y > ant.y + 0.02 and player.state != PlayerController.State.CRASH:
			subio += 1
		if player.state != est and player.state == PlayerController.State.CRASH:
			caidas += 1
		est = player.state
		ant = q
		# dentro de una piedra, sea maciza o no: es lo que se ve atravesar
		pq.transform = Transform3D(Basis(), q + Vector3(0, 0.95, 0))
		var toca := false
		for h in player.get_world_3d().direct_space_state.intersect_shape(pq, 8):
			toca = toca or h.collider is RigidBody3D
		dentro = dentro + 1 if toca else 0
		dentro_m = maxi(dentro_m, dentro)
		ciega = ciega + 1 if game.camera.cam.global_position.distance_to(q + Vector3(0, 1.1, 0)) < 1.2 else 0
		ciega_m = maxi(ciega_m, ciega)
	meta = Vector3.INF
	corre = false
	tot.casos += 1
	tot.colgado += int(quieto_m > 24)
	tot.clavado += int(mov < dura * 0.015)
	tot.sin_salto += int(subio < 6)
	tot.caidas += caidas
	tot.hundido += int(dentro_m > 30)
	tot.ciega += int(ciega_m > 90)
	if quieto_m > 24 or mov < dura * 0.015 or subio < 6 or caidas > 0 or dentro_m > 30 or ciega_m > 90:
		print("PUNTO ", que, " · colgado ", quieto_m, " f ", de, " · recorre %.1f m · sube %d f · caídas %d · dentro %d f · cámara pegada %d f · acaba %s est %d" % [mov, subio, caidas, dentro_m, ciega_m, player.global_position.snapped(Vector3.ONE * 0.1), player.state])

func _remonta(que: String) -> void:
	await foto("k_%s" % que.validate_filename().replace(" ", "_"))
	var a := 192.5 if player.global_position.z > 0.0 else 167.5
	var ini := player.global_position
	# rodea hasta el pie de los sillares, pegado al muro del Foro; si algo estorba, salta como haría el jugador
	for q: Vector3 in [Vector3(ini.x, 0, 8.5 if a > 180.0 else -8.5), _esc(25.0, a, -4.6, 21.05, 0.0), _esc(21.05, a, -4.6, 21.05, 0.0)]:
		meta = q
		for i in 700:
			var d := q - player.global_position
			d.y = 0.0
			if d.length() < 0.8:
				break
			if i % 50 == 40 and Vector2(player.velocity.x, player.velocity.z).length() < 1.2:
				salta = true
				mantiene = 14
				# rodea el estorbo, una vez por cada lado
				var lat := d.normalized().cross(Vector3.UP) * (4.0 if (i / 50) % 4 < 2 else -4.0)
				meta = player.global_position + lat
			elif i % 50 == 30:
				meta = q
			await get_tree().physics_frame
	if player.global_position.distance_to(_esc(21.05, a, -4.6, 21.05, -5.9)) > 2.0:      # no ha llegado: qué lo estorba
		print('ESTORBO en ', player.global_position, ' hacia ', meta, ' v ', player.velocity, ' estado ', player.state)
		for i in player.get_slide_collision_count():
			var c := player.get_slide_collision(i)
			print('ESTORBO ', c.get_collider(), ' ', c.get_position(), ' n ', c.get_normal())
	var h := [[-2.6, 1.35], [-0.9, 2.75], [0.8, 4.25]]
	for k in 3:
		await _sube(_esc(21.05, a, h[k][0], 21.05, 0.0), -5.9 + float(h[k][1]) - 0.25)
	await foto("k_arriba")
	if player.global_position.y > -0.3 and player.global_position.x < 0.5 and absf(player.global_position.z) < 3.0:
		await _sube(Vector3(-1.0, 0, 0), 99.0)      # ha salido por los propios trozos: vuelve al eje del puente
	await _sube(Vector3(20, 0, 0), -0.2)
	if player.global_position.y > -0.3 and player.global_position.x <= 0.5:
		await ve(Vector3(2.0, 0, 0), 0.8)            # ya está arriba, en el arranque del puente: los últimos pasos andando
	ok(player.global_position.y > -0.3 and player.global_position.x > 0.0, "vuelve a subir y acaba en el Foro (%s, de %s a %s)" % [que, ini.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1)])

## Empujar de cerca: las palmas están en la piedra, los brazos hacen fuerza y la espalda va recta.
func _empuje_cerca(m) -> void:
	for caso in [["estatua", Vector3(32.6, 0.1, -7.5), Vector3(-1, 0, 0), 302], ["sillar", Vector3(26.8, 0.1, -12.6), Vector3(-1, 0, 0), 303]]:
		await pon(caso[1], caso[2])
		meta = player.global_position + (caso[2] as Vector3) * 12.0
		var sk: Skeleton3D = game.rig.human.skeleton
		var hueco := 0.0
		var codo := 180.0
		var cede := 0                                      # al recibir el peso el brazo cede un instante
		var n := 0
		for i in 130:
			await get_tree().physics_frame
			if arg.has("out") and i % 3 == 0:
				game.camera.set_process(false)
				var ca := get_viewport().get_camera_3d()
				ca.top_level = true
				ca.look_at_from_position(player.global_position + Vector3(-0.2, 1.25, 3.1), player.global_position + Vector3(-0.2, 0.95, 0))
				for cl in get_tree().root.find_children("*", "CanvasLayer", true, false): cl.visible = false
				await foto("%s_%03d" % [caso[0], i])
			if not player.manos_en.has("hl") or float(m.pz[caso[3]].v) < 0.5:
				continue
			n += 1
			for l in ["l", "r"]:
				var g := sk.global_transform
				var h := (g * sk.get_bone_global_pose(sk.find_bone("hand_" + l))).origin
				var c := (g * sk.get_bone_global_pose(sk.find_bone("lowerarm_" + l))).origin
				var s := (g * sk.get_bone_global_pose(sk.find_bone("upperarm_" + l))).origin
				if n > 6: hueco = maxf(hueco, absf((h - (player.manos_en["h" + l] as Vector3)).dot(player.manos_en.n)))
				var cd := rad_to_deg((s - c).angle_to(h - c))
				codo = minf(codo, cd)
				if cd < 80.0:
					cede += 1
		meta = Vector3.INF
		ok(n > 40 and hueco < 0.08, "%s: las palmas empujan sobre la piedra (muñeca a %.1f cm, %d fotogramas)" % [caso[0], hueco * 100.0, n])
		ok(cede <= 24 and codo > 60.0, "%s: brazos doblados para hacer fuerza, no encogidos (codo %.0f° como poco, %d fotogramas por debajo de 80°)" % [caso[0], codo, cede / 2])

func _peso() -> void:
	var m := run.mec
	if arg.has("cerca"):
		await _empuje_cerca(m)
		return
	await pon(Vector3(25.5, 0.1, -5.0), Vector3(0, 0, -1))
	ok(not m.abierta(300), "puerta del peso cerrada")
	await ve(Vector3(25.5, 0, -7.5), 0.3)
	await frames(60)
	ok(not m.abierta(300) and float(m.pz[300].k) > 0.02, "solo con el atleta la losa tiembla y no abre (k %.2f)" % float(m.pz[300].k))
	await foto("d_poco_peso")
	# estatua: se empuja hacia el oeste hasta la placa
	await pon(Vector3(33.0, 0.1, -7.5), Vector3(-1, 0, 0))
	meta = Vector3(20, 0, -7.5)
	var foto_hecha := false
	for i in 900:
		if i == 170 and not foto_hecha:
			foto_hecha = true
			await foto("e_empuja")
		if m.centro(m.pz[302]).x < 25.6:
			break
		await get_tree().physics_frame
	meta = Vector3.INF
	print("estatua en ", m.centro(m.pz[302]))
	await frames(120)
	ok(m.abierta(300), "la estatua sobre la placa abre la losa")
	await foto("f_abierta")
	await ve(Vector3(22.5, 0, -5.6))
	await ve(Vector3(20, 0, -6.5))
	ok(await ve(Vector3(20, 0, -12.1), 0.4), "entra en la cámara del peso")
	await foto("g_camara")
	agarra = true
	await _usa()
	await foto("h_palanca")
	ok(m.echada(304), "palanca del peso echada")
	await frames(300)
	ok(float(m.pz[325].k) >= 1.0, "la pasarela ha emergido entera")
	ok(await ve(Vector3(20, 0, -6.5), 0.4), "sale de la cámara")

## La otra solución del peso: el sillar y el personaje subido encima.
func _sillar() -> void:
	var m := run.mec
	await pon(Vector3(25.5, 0.1, -14.4), Vector3(0, 0, 1))
	meta = Vector3(25.5, 0, 0)
	for i in 900:
		if m.centro(m.pz[303]).z > -7.7:
			break
		await get_tree().physics_frame
	meta = Vector3.INF
	print("sillar en ", m.centro(m.pz[303]))
	await frames(60)
	ok(not m.abierta(300), "el sillar solo no basta")
	await pon(m.centro(m.pz[303]) + Vector3(-1.5, 0.1, 0), Vector3(1, 0, 0))
	salta = true                                        # SALTO y SALTO en el aire: subirse encima
	mantiene = 6
	meta = m.centro(m.pz[303])
	await frames(10)
	salta = true
	for i in 90:
		if player.global_position.y > 0.8 and player.state == PlayerController.State.GROUND:
			break
		await get_tree().physics_frame
	meta = Vector3.INF
	await frames(100)
	ok(player.global_position.y > 0.8 and m.abierta(300), "sillar con el personaje encima: se abre")

func _reloj() -> void:
	var m := run.mec
	await pon(Vector3(11.0, 0.1, -4.0), Vector3(-1, 0, 0))
	await ve(Vector3(8.7, 0, -5.1), 0.3)
	await frames(5)
	ok(float(m.pz[311].get("queda", 0.0)) > 6.0, "el interruptor pone el reloj en marcha")
	await foto("i_reloj")
	corre = true
	var t0 := m.reloj
	await ve(Vector3(15.5, 0, -7.8), 1.0)
	await ve(Vector3(21, 0, -8.0), 1.0)
	await ve(Vector3(27.3, 0, -1.0), 0.8)
	corre = false
	var a := await ve(Vector3(32.2, 0, 0), 0.5, 200)
	ok(a, "llega corriendo antes de que se cierre (%.1f s de 7)" % (m.reloj - t0))
	await ve(Vector3(32.2, 0, -0.9), 0.35)
	await foto("j_camara_tiempo")
	agarra = true
	await _usa()
	await frames(75)
	ok(m.echada(314) and m.abierta(312), "palanca del tiempo echada y salida al este abierta")
	await frames(500)
	ok(m.abierta(310), "la puerta del tiempo queda abierta para siempre")

func _orilla() -> void:
	var m := run.mec
	if not m.echada(304):
		m.echar(304)
		await frames(330)
	if not m.echada(314):
		m.echar(314)
		await frames(90)
	await pon(Vector3(32.4, 0.1, 0), Vector3(1, 0, 0))
	corre = true
	ok(await ve(Vector3(56, 0, 0), 0.6), "cruza la pasarela")
	await foto("k_pasarela")
	corre = false
	ok(not m.abierta(331), "la reja del Castillo de Agua está echada")
	await ve(Vector3(55.6, 0, 5.4), 0.4)
	await foto("k_fachada")
	await _sube(Vector3(57.0, 0, 5.4), 0.8)
	await _sube(Vector3(58.35, 0, 5.4), 1.9)
	ok(player.global_position.x > 58.2, "cruza la brecha de la fachada %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	await ve(Vector3(60.8, 0, 6.4), 0.5)
	await ve(Vector3(60.6, 0, 1.2), 0.5)
	await foto("k_patio")
	await ve(Vector3(60.6, 0, -4.3), 0.4)
	await _sube(Vector3(62.4, 0, -4.3), 0.95)
	await _sube(Vector3(64.8, 0, -4.5), 1.95)
	await _sube(Vector3(67.2, 0, -3.6), 2.8)
	ok(player.global_position.y > 2.7, "sube por los tambores al contrafuerte (y %.2f)" % player.global_position.y)
	await foto("k_salto")
	meta = Vector3(67.2, 0, 1.0)
	corre = true
	for i in 200:
		if player.global_position.z > -2.6 and player.state == PlayerController.State.GROUND and player.global_position.y > 2.7 and player.global_position.y < 3.2:
			salta = true
			mantiene = 14
		if player.state == PlayerController.State.HANG and i % 25 == 0:
			salta = true                              # si llega con las manos al borde, SALTO otra vez y se sube
		if player.global_position.y > 3.3 and player.global_position.z > 0.0 and player.state == PlayerController.State.GROUND:
			break
		await get_tree().physics_frame
	corre = false
	ok(player.global_position.y > 3.3, "salta del contrafuerte al arca (%s)" % player.global_position.snapped(Vector3.ONE * 0.1))
	ok(await ve(Vector3(68.45, 0, 3.95), 0.3) and player.global_position.y > 3.3, "llega andando a la rueda %s" % player.global_position.snapped(Vector3.ONE * 0.1))
	await frames(20)
	agarra = true
	await frames(150)
	await foto("k_rueda")
	await _usa()
	await frames(90)
	ok(m.abierta(331) and m.abierta(332), "la compuerta y la reja se abren")
	await foto("k_agua")
	ok(m.echada(330), "la rueda del Castillo de Agua, girada")
	ok(bool(RuinasRun.hecho().get("done", false)) and run._haz.visible, "el Obelisco despierta y queda guardado")
	await pon(Vector3(9, 0.1, 9), Vector3(0.7, 0, -0.7))
	await foto("l_obelisco")

## Salir del foso trepando por los sillares, sin ayuda.
func _foso() -> void:
	await pon(Vector3(38, -5.6, 8), Vector3(1, 0, 0))
	await frames(60)
	ok(player.global_position.y < -5.0, "en el fondo del foso")
	var r := 21.05
	for a: float in [212.0, 330.0]:
		await pon(_esc(r + 3.0, a, -5.0, r, -5.6), Vector3(0, 0, 1))
		var h := [[-2.6, 1.35], [-0.9, 2.75], [0.8, 4.25]]
		for k in 3:
			await _sube(_esc(r, a, h[k][0], r, 0.0), -5.9 + float(h[k][1]) - 0.25)
			if k == 1:
				await foto("m_foso%d" % a)
		await _sube(Vector3(20, 0, 0), -0.2)
		ok(player.global_position.y > -0.3, "sale del foso trepando (%d°) y %.2f" % [a, player.global_position.y])

func _esc(ra: float, a: float, d: float, r: float, y: float) -> Vector3:
	var b := deg_to_rad(a) + d / r
	return Vector3(20.0 + ra * cos(b), y, -ra * sin(b))

func _sube(p: Vector3, y: float) -> void:
	meta = p
	for i in (90 if y > 50.0 else 420):
		if player.global_position.y > y and player.state == PlayerController.State.GROUND:
			break
		if i % 40 == 20:
			salta = true
			mantiene = 14
		await get_tree().physics_frame
	meta = Vector3.INF
	await frames(8)

func _salir() -> void:
	game.show_menu()
	await frames(5)
	ok(OriginsRun.active == null and not is_instance_valid(run.root), "al salir no queda nada de las ruinas")
	game.start_mode("freerun")
	await frames(40)
	ok(player.state == PlayerController.State.GROUND, "la ciudad vuelve a funcionar")
	await foto("z_ciudad")

## Un vistazo a cada lugar de LAS TRES AGUAS, con los mecanismos ya despiertos.
func _lugares() -> void:
	var m := run.mec
	if arg.has("limpio"):
		game.ui.visible = false
		run.hud.visible = false
	await pon(Vector3(26.5, 0.1, -6.2), Vector3(1, 0, -0.25))
	await foto("q1_galeria")
	await pon(Vector3(13.4, 0.1, -3.0), Vector3(-1, 0, -0.45))
	m.pz[311]["queda"] = 5.0
	run.agua.clepsidra(5.0)
	await foto("q2_clepsidra")
	for i in [304, 314, 330]:
		m.echar(i)
	await pon(Vector3(55.4, 0.1, -1.2), Vector3(1, 0, 0.25))
	await foto("q3_fachada")
	await frames(240)
	await pon(Vector3(61.4, 0.1, -3.2), Vector3(0.8, 0, 1))
	await foto("q4_patio")
	await pon(Vector3(67.2, 3.45, 1.2), Vector3(0.6, 0, 1))
	await foto("q5_arca")
	await pon(Vector3(15.0, 0.1, -3.0), Vector3(1, 0, 0.5))
	await foto("q6_foro")
	ok(run.agua._c.all(func(c): return c.on), "el agua corre por todos los cauces")

## Espera a que termine de usar el mecanismo que acaba de agarrar.
func _usa() -> void:
	await frames(10)
	for i in 500:
		if run.mec._accion.is_empty():
			return
		await get_tree().physics_frame

## Palanca, cadena y rueda de cerca, desde varios lados: las manos van en la pieza y los pies no resbalan.
func _manos() -> void:
	var m := run.mec
	var cam: Camera3D = null
	if arg.has("out"):
		cam = Camera3D.new()
		cam.fov = 38.0
		add_child(cam)
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
	for q in [[304, 0.0], [304, PI], [304, PI * 0.5], [314, 0.0], [314, PI * 0.35], [330, 0.0]]:
		var e: Dictionary = m.pz[q[0]]
		if arg.has("solo") and int(arg.solo) != int(q[0]):
			continue
		var es: String = e.get("estilo", "palanca")
		e.on = false
		e.k = 0.0
		var d: Vector3 = e.dir
		var suelo := (e.p as Vector3).y - (1.15 if es == "rueda" else 0.5)
		var ini := (e.p as Vector3) - d.rotated(Vector3.UP, q[1]) * 1.4
		ini.y = suelo + 0.1
		await pon(m.plaza.to_global(ini), d.rotated(Vector3.UP, float(q[1]) + 0.4))
		var de := player.global_position
		agarra = true
		var peor := 0.0
		var medidas := 0
		var pies := {}
		var resb := 0.0
		var codo := 0.0
		var n := 0
		var sk: Skeleton3D = game.rig.human.skeleton
		for i in 420:
			await get_tree().physics_frame
			await get_tree().process_frame
			var a: Dictionary = m._accion
			if cam and not a.is_empty():
				var c := player.global_position + (a.mira as Vector3) * 0.3 + Vector3.UP * 0.95
				var l := (a.mira as Vector3).cross(Vector3.UP)
				cam.look_at_from_position(c + (l * 0.95 - (a.mira as Vector3) * 1.5 + Vector3.UP * 0.55 if q[0] == 314 else l * 2.9 + (a.mira as Vector3) * 0.4 + Vector3.UP * 0.35), c)
				cam.fov = 58.0 if q[0] == 314 else 38.0
				cam.current = true
				if i % 5 == 0:
					await foto("%d_%d_%03d" % [q[0], roundi(rad_to_deg(q[1])), i])
			if a.is_empty() and i > 5:
				break
			if a.is_empty() or a.va:
				continue
			n += 1
			var g: Dictionary = player.manos_en.get("agarre", {})
			for sd in g:
				if float(g[sd].w) > 0.99 and n > 34 and not g[sd].get("libre", false):
					var mano := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd)).origin
					var dd := mano.distance_to(g[sd].p)
					medidas += 1
					if dd > peor:
						peor = dd
						codo = AgarreMec.fuerza(es, a.t)
			if n > 34 and AgarreMec.fuerza(es, a.t) < 1.0:
				for f in ["ball_l", "ball_r"]:
					var pf := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(f)).origin
					if pies.has(f):
						resb = maxf(resb, (pf - (pies[f] as Vector3)).length())
					else:
						pies[f] = pf
		ok(m.echada(q[0]), "%s %d: queda echada (sale de %s)" % [es, q[0], m.plaza.to_local(de).snapped(Vector3.ONE * 0.1)])
		ok(medidas > 20 and peor < 0.13, "%s %d: las manos agarran la pieza (muñeca a %.1f cm como mucho, en %.2f, %d medidas)" % [es, q[0], peor * 100, codo, medidas])
		ok(not pies.is_empty() and resb < 0.03, "%s %d: los pies no resbalan (%.1f cm)" % [es, q[0], resb * 100])
	if cam:
		cam.queue_free()
	# la repetición enseña lo mismo que se vio: cada mano, en el mismo sitio, y la pieza moviéndose con ella
	var rp: Replay = game.replay
	var fr: Dictionary = {}
	for f: Dictionary in rp.frames:
		if float(f.g) > 0.8:
			fr = f
	ok(not fr.is_empty() and rp.start(), "se puede ver la repetición")
	if fr.is_empty():
		return
	rp.paused = true
	rp.play_t = fr.t
	await frames(3)
	await get_tree().process_frame
	var s2: Skeleton3D = game.rig.human.skeleton
	var difer := 0.0
	for i in fr.h.size():
		difer = maxf(difer, s2.get_bone_pose(i).origin.distance_to(fr.h[i].origin) + s2.get_bone_pose(i).basis.get_rotation_quaternion().angle_to((fr.h[i] as Transform3D).basis.get_rotation_quaternion()))
	ok(difer < 0.01, "la repetición coloca cada hueso como en el juego (difieren %.4f)" % difer)
	rp.stop()
