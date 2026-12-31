extends Node
## Pasarelas de barras entre azoteas: de pie en equilibrio sobre el larguero y las barras, andar por él y saltar de barra en barra.   -- --lugar= [--n=8]
var game
var p: PlayerController
var _it := Callable()
var _f := 0

func _ready() -> void:
	var lu := ""
	var cu := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--n="): cu = int(a.substr(4))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	var r := BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _x: int):
		if _it.is_valid(): _it.call(i)
		_f += 1
	var R := {"larguero de pie": [0, 0], "larguero andando 3 m": [0, 0], "barra de pie": [0, 0], "salta a la siguiente": [0, 0]}
	var err := []
	var hechas := 0
	for z: Array in r.distrito.man.cadenas:
		if hechas >= cu: break
		var nb := int(z[8])
		if nb < 4: continue
		hechas += 1
		var o := Vector3(z[0], z[7], z[2])
		var d := Vector3(z[3], 0, z[4]).normalized()
		var u := d.cross(Vector3.UP)
		var gap: float = z[5]
		# larguero
		var l := o + u * 1.35 + d * (gap * 0.5)
		await _pon(l, d)
		var de_pie := _sobre(l.y)
		R["larguero de pie"][0] += int(de_pie); R["larguero de pie"][1] += 1
		if de_pie:
			_it = func(i): i.move = Vector2(0, 0.5)
			for k in 240:
				await get_tree().physics_frame
				if (p.global_position - l).dot(d) > 3.0 or p.global_position.y < l.y - 0.6: break
			R["larguero andando 3 m"][1] += 1
			var bien := (p.global_position - l).dot(d) > 2.9 and _sobre(l.y)
			R["larguero andando 3 m"][0] += int(bien)
			if not bien: err.append(["anda", l.snapped(Vector3.ONE * 0.1), p.global_position.snapped(Vector3.ONE * 0.1)])
		# barras cruzadas
		var paso := (gap - 2.6) / (nb - 1)
		var b := o + d * (1.3 + paso)
		await _pon(b, d)
		de_pie = _sobre(b.y)
		R["barra de pie"][0] += int(de_pie); R["barra de pie"][1] += 1
		if de_pie:
			_it = func(i):
				i.move = Vector2(0, 1) if _f >= 8 else Vector2.ZERO
				i.jump_pressed = _f == 10
				i.jump_held = _f >= 10 and _f < 30
			_f = 0
			for k in 150:
				await get_tree().physics_frame
				if _f > 20 and (p.state == PlayerController.State.GROUND or p.global_position.y < b.y - 1.0 or p.state == PlayerController.State.HANG): break
			_it = Callable()
			for k in 12: await get_tree().physics_frame
			var ok := _sobre(b.y) and absf((p.global_position - b).dot(d)) > paso * 0.7
			R["salta a la siguiente"][0] += int(ok); R["salta a la siguiente"][1] += 1
			if not ok: err.append(["salta", snappedf(paso, 0.1), (p.global_position - b).snapped(Vector3.ONE * 0.1), p.state])
	var mal := false
	for k in R:
		print("PASARELA %s: %d de %d" % [k, R[k][0], R[k][1]])
		mal = mal or R[k][0] < R[k][1]
	print("PASARELAS ", lu, " fallos ", err.slice(0, 8))
	get_tree().quit(1 if mal else 0)

func _sobre(y: float) -> bool:
	return absf(p.global_position.y - y) < 0.2 and p.state == PlayerController.State.GROUND

func _pon(q: Vector3, d: Vector3) -> void:
	_it = Callable()
	game.place_player_at(q + Vector3.UP * 0.12, d)
	(OriginsRun.active as BcnRun).distrito.reparte(q, true)
	p.camera_yaw = atan2(-d.x, -d.z)
	for k in 45: await get_tree().physics_frame
	_f = 0
