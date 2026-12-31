extends Node
## Que cada cosa suene cuando pasa: coches que se acercan, manos al trepar, roce al deslizarse, golpe desde alto, cristal, terraza.   -- --lugar=
var ok := 0
var n := 0
var _m := Vector2.ZERO
var _s := false
func check(que: String, bien: bool, nota := "") -> void:
	n += 1
	if bien: ok += 1
	print("OIDO [%s] %s %s" % ["OK" if bien else "FAIL", que, nota])

func _ready() -> void:
	RenderingServer.render_loop_enabled = false          # nada que dibujar (va con --fixed-fps)
	var lu := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
	var game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	var p: PlayerController = game.player
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _x: int):
		i.move = _m
		i.jump_pressed = _s
		i.jump_held = _s
	var s := r.sonido
	var cu := func(x: String) -> int:
		var t := 0
		for k: String in s.oidos: if k.begins_with(x): t += int(s.oidos[k])
		return t
	var va := func(q: Vector3, d: Vector3):
		r.distrito.reparte(q, true)
		p.set_spawn(Transform3D(Basis.IDENTITY, q), d)
		p.respawn()
		p.camera_yaw = atan2(-d.x, -d.z)
	var falta := []
	for f in ["coche0", "coche1", "coche2", "autobus1", "bocina0", "mano_piedra0", "mano_metal3", "agarre_cornisa2", "roce1", "caida_fuerte1", "cristal1", "vajilla2", "gaviota3"]:
		if s._trae(f) == null: falta.append(f)
	check("están todos los ficheros", falta.is_empty(), str(falta))
	# al lado del carril con más vida
	var T: Array = BcnDistrito._json(BcnDistrito.lugar + "trafico.json")
	T.sort_custom(func(a, b): return a.p.size() > b.p.size())
	var c: Array = T[0].p
	var m: Array = c[c.size() / 2]
	va.call(Vector3(m[0], float(m[1]) + 0.4, m[2]) + Vector3(5, 0, 0), Vector3.FORWARD)
	for k in 2400: 
		await get_tree().physics_frame
		if cu.call("coche") + cu.call("autobus") > 0: break
	check("se oye venir un coche", cu.call("coche") + cu.call("autobus") > 0, "coches cerca %d" % s.coches_n)
	# trepando por una bajante
	var u: Array = (r.distrito.man.subidas as Array).filter(func(x): return x[6] == 1 and float(x[3]) - float(x[1]) > 9.0)[3]
	var nn := Vector3(u[4], 0, u[5]).normalized()
	va.call(Vector3(u[0], float(u[1]) + 0.15, u[2]) + nn * 0.9, -nn)
	var a0: int = cu.call("mano") + cu.call("agarre")
	_m = Vector2(0, 1)
	for k in 420:
		_s = k % 26 in [12, 13]
		await get_tree().physics_frame
	_m = Vector2.ZERO
	_s = false
	check("las manos suenan al trepar", cu.call("mano") + cu.call("agarre") - a0 >= 3, "%d, metal %d" % [cu.call("mano") + cu.call("agarre") - a0, cu.call("mano_metal")])
	# caída desde muy alto
	s._cae({"impact": 16.0})
	check("golpe fuerte al caer de muy alto", cu.call("caida_fuerte") > 0)
	p._set_state(PlayerController.State.SLIDE)
	await get_tree().physics_frame
	check("roce al deslizarse", cu.call("roce") > 0)
	r.distrito.roto.emit("cristal", p.global_position + Vector3(2, 1, 0))
	check("el cristal suena donde se rompe", cu.call("cristal") > 0)
	# terraza
	va.call(r.salida[0] if r.salida[0] is Vector3 else p.global_position, Vector3.FORWARD)
	var hubo := false
	var vistas := 0
	for k: Vector2i in r.distrito.sectores:
		var pz: Dictionary = r.distrito._lee(k).piezas
		if not pz.has("mesa") or vistas > 7: continue
		var l: PackedFloat32Array = pz.mesa[0]
		var i: int = (l.size() / 16) * 8
		va.call(Vector3(l[i] + 1.6, l[i + 1] + 0.4, l[i + 2] + 1.6), Vector3.FORWARD)
		for q in 50: await get_tree().physics_frame
		if s.sitio != "calle": continue          # una mesa de dentro de un bar
		vistas += 1
		for q in 900:
			await get_tree().physics_frame
			if cu.call("vajilla") > 0: break
		hubo = true
		if cu.call("vajilla") > 0: break
	if hubo: check("vajilla junto a una terraza", cu.call("vajilla") > 0, s.sitio)
	print("OIDO %d/%d %s " % [ok, n, lu], s.oidos)
	get_tree().quit()
