extends Node
## Prueba permanente de la ARRANCADA explosiva y el PIVOTAJE tras el esprint, con el juego de verdad.
##   godot --headless --fixed-fps 60 --path . res://tests/movimiento/giros.tscn
var game: Node
var p: PlayerController
var sk: Skeleton3D
var rig: BodyRig
var est := {"d": Vector2.ZERO, "corre": true}
var pos0 := Vector3.ZERO
var bien := 0
var mal := 0

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game.start_mode("freerun")
	p = game.player
	game.camera.set_process(false)
	rig = get_tree().root.find_children("*", "BodyRig", true, false)[0]
	sk = get_tree().root.find_children("*", "HumanModel", true, false)[0].skeleton
	game.router.scripted = func(i, _f):
		p.camera_yaw = 0.0
		i.move = est.d
		i.sprint = est.corre
	var pista := MovPrueba.crea_pista()
	game.add_child(pista)
	pista.global_position = MovPrueba.SITIO
	pos0 = MovPrueba.SITIO + Vector3(0, 0.05, 0)
	await _sin_arrancada()
	p.poderes.arranque = true          # la salida explosiva desde parado está apagada en el juego; aquí se sigue comprobando
	await _arranca(0.0, "recta")
	await _arranca(45.0, "en diagonal")
	await _arranca(180.0, "hacia atrás")
	for gr in [90.0, -90.0, 180.0, -178.0, 135.0]:
		await _pivota(gr, 100)
	for gr in [90.0, 180.0]:
		await _pivota(gr, 34)
	await _no_pivota("andando, media vuelta", 180.0, 0.45, false)
	await _no_pivota("esprintando, ajuste de 30°", 30.0, 1.0, true)
	await _no_pivota("esprintando, ajuste de 55°", 55.0, 1.0, true)
	await _curva()
	await _anda()
	await _salta("arrancada")
	await _salta("pivotaje")
	await _cambia()
	for q in [[180.0, 7], [180.0, 13], [-150.0, 9], [120.0, 11]]:
		await _pulgar(q[0], q[1])
	for gr in [180.0, -180.0, 150.0, -120.0]:
		await _derrape(gr)
	await _encadena()
	print("%d/%d pruebas superadas (GIROS)" % [bien, bien + mal])
	get_tree().quit(0 if mal == 0 else 1)

func _ok(c: bool, que: String, det := "") -> void:
	if c: bien += 1
	else: mal += 1
	print("[%s] %s  %s" % ["OK" if c else "FAIL", que, det])

func _pasos(k: int) -> void:
	for i in k: await get_tree().physics_frame

func _coloca() -> void:
	est.d = Vector2.ZERO
	est.corre = true
	await _pasos(30)
	p.global_position = pos0
	p.velocity = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	await _pasos(50)

func _dir(gr: float) -> Vector2:
	return Vector2(0, -1).rotated(deg_to_rad(gr))

func _q(n: String) -> Vector3:
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin

## Sigue k fotogramas y mide: pies apoyados que resbalan, rodillas, saltos de orientación y altura de la cadera
func _mide(k: int, vivo: Callable) -> Dictionary:
	var r := {"activo": 0, "resbala": 0.0, "rod_min": 180.0, "giro": 0.0, "cadera": 9.0, "vmax_salto": 0.0, "vel": [], "vmin": 99.0, "salto_pie": 0.0, "cuando": ""}
	var ant := {}
	var c0 := p.facing
	var v0 := p.speed()
	for i in k:
		await get_tree().process_frame
		var a: bool = vivo.call()
		for s in ["l", "r"]:
			var b := _q("ball_" + s)
			var ca := _q("thigh_" + s)
			var ro := _q("calf_" + s)
			var to := _q("foot_" + s)
			r.rod_min = minf(r.rod_min, rad_to_deg((ca - ro).angle_to(to - ro)))
			if ant.has(s):
				var m: Vector3 = b - ant[s]
				if a or r.activo > 0:                  # (antes de empezar, el pie aún viene de recolocar al personaje)
					r.salto_pie = maxf(r.salto_pie, m.length() * 60.0)
				if a and b.y - p.global_position.y < 0.05 and rig.contact_w.get("f" + s, 0.0) >= 1.0 and ant.get(s + "c", 0.0) >= 1.0:
					var ve := Vector2(m.x, m.z).length() * 60.0
					if ve > r.resbala:
						r.resbala = ve
						r.cuando = "%s f%d rodilla %.0f°" % [s, i, rad_to_deg((ca - ro).angle_to(to - ro))]
			ant[s] = b
			ant[s + "c"] = rig.contact_w.get("f" + s, 0.0)
		if a: r.activo += 1
		r.giro = maxf(r.giro, rad_to_deg(c0.angle_to(p.facing)))
		c0 = p.facing
		r.vmax_salto = maxf(r.vmax_salto, absf(p.speed() - v0))
		v0 = p.speed()
		r.vel.append(v0)
		r.vmin = minf(r.vmin, v0)
		r.cadera = minf(r.cadera, _q("pelvis").y - p.global_position.y)
	return r

## En el juego, desde parado se corre sin más (no rompe el suelo) y SALTO despega enseguida
func _sin_arrancada() -> void:
	for gr in [0.0, 180.0]:
		await _coloca()
		var n0: int = p.arrancada.n
		est.d = _dir(gr)
		await _pasos(14)
		var viejo: Callable = game.router.scripted
		_pulsa_salto()
		var tarda := 0
		while p.state == PlayerController.State.GROUND and tarda < 40:
			tarda += 1
			await get_tree().physics_frame
		game.router.scripted = viejo
		_ok(p.arrancada.n == n0 and tarda < 20, "Desde parado a %.0f°: sin arrancada y salta enseguida" % gr, "%d fotogramas" % tarda)
		await _pasos(70)

func _arranca(gr: float, nom: String) -> void:
	await _coloca()
	var n0: int = p.arrancada.n
	est.d = _dir(gr)
	var x0 := p.global_position
	var r := await _mide(110, func(): return p.arrancada.activo)
	var v: Array = r.vel
	_ok(p.arrancada.n == n0 + 1 and p.arrancada.fin_n == p.arrancada.n, "Arrancada %s: salta una vez y termina" % nom, "%d fotogramas" % r.activo)
	_ok(v[9] < 2.8 and v[24] < 5.3 and v[24] > 2.0 and v[100] > 7.0, "Arrancada %s: la velocidad crece poco a poco" % nom, "%.1f · %.1f · %.1f · %.1f m/s a 0,15/0,4/0,75/1,7 s" % [v[9], v[24], v[45], v[100]])
	_ok(r.resbala < 1.6 and r.salto_pie < 26.0, "Arrancada %s: los pies apoyados no patinan" % nom, "máx %.2f m/s (%s), pie más rápido %.0f" % [r.resbala, r.cuando, r.salto_pie])
	_ok(r.rod_min > 35.0 and r.giro < 22.0, "Arrancada %s: rodillas y giro posibles" % nom, "rodilla %.0f°, giro/fotograma %.0f°" % [r.rod_min, r.giro])
	var fue := p.global_position - x0
	_ok(rad_to_deg(absf(Vector2(fue.x, -fue.z).angle_to(_dir(gr)))) < 6.0, "Arrancada %s: va adonde apunta el joystick" % nom, "%.1f m" % fue.length())

func _pivota(gr: float, antes: int) -> void:
	await _coloca()
	est.d = _dir(0.0)
	await _pasos(antes)
	var n0: int = p.pivote.n
	var ve := p.speed()
	est.d = _dir(gr)
	var r := await _mide(70, func(): return p.pivote.activo)
	var nom := "Pivotaje %+.0f° a %.1f m/s" % [gr, ve]
	_ok(p.pivote.n == n0 + 1 and p.pivote.fin_n == p.pivote.n, nom + ": salta una vez y termina", "%.2f s" % (r.activo / 60.0))
	_ok(r.resbala < 1.9 and r.salto_pie < 30.0, nom + ": el pie clavado no patina", "máx %.2f m/s (%s), pie más rápido %.0f" % [r.resbala, r.cuando, r.salto_pie])
	_ok(r.giro < 24.0 and r.rod_min > 35.0, nom + ": sin giro instantáneo ni rodilla imposible", "%.0f°/fotograma, rodilla %.0f°" % [r.giro, r.rod_min])
	_ok(r.vmin < ve * (0.62 if absf(gr) < 120.0 else 0.30) and r.vel[-1] > ve * 0.72, nom + ": frena y vuelve a acelerar sin pararse", "mín %.1f, a los 1,2 s %.1f" % [r.vmin, r.vel[-1]])
	_ok(r.cadera < 0.86, nom + ": baja el centro de gravedad", "cadera a %.2f" % r.cadera)
	var u := p.facing
	_ok(rad_to_deg(absf(Vector2(u.x, -u.z).angle_to(_dir(gr)))) < 6.0, nom + ": sale mirando al rumbo nuevo")

func _no_pivota(nom: String, gr: float, mag: float, corre: bool) -> void:
	await _coloca()
	est.corre = corre
	est.d = _dir(0.0) * mag
	await _pasos(90)
	var n0: int = p.pivote.n
	est.d = _dir(gr) * mag
	await _pasos(50)
	_ok(p.pivote.n == n0, "No pivota: " + nom, "a %.1f m/s" % p.speed())

func _curva() -> void:
	await _coloca()
	est.d = _dir(0.0)
	await _pasos(90)
	var n0: int = p.pivote.n
	for i in 90:
		est.d = _dir(i * 2.0)
		await get_tree().physics_frame
	_ok(p.pivote.n == n0, "No pivota: curva abierta de 180° en 1,5 s")

func _anda() -> void:
	await _coloca()
	var n0: int = p.arrancada.n
	est.corre = false
	est.d = _dir(0.0) * 0.4
	await _pasos(60)
	_ok(p.arrancada.n == n0 and p.speed() < 3.5, "No arranca a tope: echar a andar", "%.1f m/s" % p.speed())

func _salta(que: String) -> void:
	await _coloca()
	est.d = _dir(0.0)
	if que == "pivotaje":
		await _pasos(90)
		est.d = _dir(180.0)
	await _pasos(16)
	var plan: RefCounted = p.arrancada if que == "arrancada" else p.pivote
	var estaba: bool = plan.activo
	var viejo: Callable = game.router.scripted
	_pulsa_salto()
	var volo := false
	for i in 30:
		await get_tree().physics_frame
		volo = volo or p.state != PlayerController.State.GROUND
	game.router.scripted = viejo
	_ok(estaba and volo and not plan.activo, "SALTO corta la " + que if que == "arrancada" else "SALTO corta el " + que, "estaba %s, voló %s" % [estaba, volo])
	await _pasos(90)

func _pulsa_salto() -> void:
	var viejo: Callable = game.router.scripted
	var c := {"n": 0}
	game.router.scripted = func(i, f):
		viejo.call(i, f)
		c.n += 1
		if c.n < 6:
			i.jump_pressed = c.n == 1
			i.jump_held = true

func _cambia() -> void:
	await _coloca()
	est.d = _dir(0.0)
	await _pasos(18)
	est.d = _dir(90.0)
	var r := await _mide(60, func(): return false)
	var u := p.facing
	_ok(r.giro < 24.0 and rad_to_deg(absf(Vector2(u.x, -u.z).angle_to(_dir(90.0)))) < 8.0 and p.speed() > 5.0, "Cambiar de rumbo en plena arrancada", "%.1f m/s, %.0f°/fotograma" % [p.speed(), r.giro])

## El pulgar cruza el joystick en k pasos: el derrape tiene que saltar igual que de golpe
func _pulgar(gr: float, k: int) -> void:
	await _coloca()
	est.d = _dir(0.0)
	est.corre = false
	await _pasos(100)
	var n0: int = p.pivote.n
	for i in k:
		est.d = _dir(0.0).lerp(_dir(gr), (i + 1.0) / (k + 1.0))
		await get_tree().physics_frame
	est.d = _dir(gr)
	var der := false
	for i in 80:
		await get_tree().physics_frame
		der = der or (p.pivote.activo and p.pivote.derrape)
	_ok(der and p.pivote.n == n0 + 1 and p.pivote.fin_n == p.pivote.n, "Derrape con pulgar lento: %.0f° en %d pasos" % [gr, k])

## Derrape de cerca: la mano se apoya sin hundirse, los pies tampoco, y nunca se queda parado
func _derrape(gr: float) -> void:
	await _coloca()
	est.d = _dir(0.0)
	await _pasos(100)
	est.d = _dir(gr)
	var mano := 9.0
	var hunde := 9.0
	var vmin := 99.0
	var toca := 0
	var cad := 9.0
	for i in 72:
		await get_tree().process_frame
		if not p.pivote.activo: continue
		var y0 := p.global_position.y
		var de := "l" if p.pivote.lado > 0.0 else "r"
		var bajo := 9.0
		for h: String in ["hand_", "middle_03_", "index_03_", "thumb_03_", "pinky_03_"]:
			bajo = minf(bajo, _q(h + de).y - y0)
		mano = minf(mano, bajo)
		if bajo < 0.05: toca += 1
		for s in ["l", "r"]: hunde = minf(hunde, minf(_q("ball_" + s).y, _q("foot_" + s).y) - y0)
		vmin = minf(vmin, p.speed())
		cad = minf(cad, _q("pelvis").y - y0)
	var hay := absf(gr) > 140.0
	_ok((toca >= 12) if hay else true, "Derrape %+.0f°: la mano se apoya" % gr, "%d fotogramas, a %.3f m" % [toca, mano])
	_ok(mano > -0.012 and hunde > -0.012, "Derrape %+.0f°: ni la mano ni los pies atraviesan el suelo" % gr, "mano %.3f, pies %.3f" % [mano, hunde])
	_ok(vmin > 0.5 and cad < 0.55, "Derrape %+.0f°: no se para en seco y baja la cadera" % gr, "mín %.1f m/s, cadera %.2f" % [vmin, cad])

## Dos derrapes seguidos y un salto, sin esperas
func _encadena() -> void:
	await _coloca()
	est.d = _dir(0.0)
	await _pasos(100)
	var n0: int = p.pivote.n
	est.d = _dir(180.0)
	await _pasos(86)
	est.d = _dir(0.0)
	await _pasos(20)
	_ok(p.pivote.n == n0 + 2 and p.pivote.derrape, "Encadena dos derrapes seguidos", "%.1f m/s" % p.speed())
	await _pasos(60)
