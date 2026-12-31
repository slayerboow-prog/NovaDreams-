extends Node
## ¿Se agarran las barras como las busca una persona? Carrera hacia cada barra desde varios ángulos, saltando un poco antes o después y
## pasando algo a un lado, y AGARRAR una sola vez en el aire (o ninguna).   -- --lugar= [--n=10] [--parte=0/1]
var game
var p: PlayerController
var r: BcnRun
var _it := Callable()
var _f := 0

func _ready() -> void:
	var lu := ""
	var cu := 10
	var parte := 0
	var de := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--n="): cu = int(a.substr(4))
		if a.begins_with("--parte="):
			parte = int(a.get_slice("=", 1).get_slice("/", 0))
			de = int(a.get_slice("/", 1))
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for k in 5: await get_tree().process_frame
	p = game.player
	r = BcnRun.entrar(game, lu)
	game.camera.set_process(false)
	game.router.scripted = func(i: InputIntent, _x: int):
		if _it.is_valid(): _it.call(i)
		_f += 1
	var B: Array = r.distrito.man.red.filter(func(q): return String(q[3]) == "barra")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var R := {}                                # caso -> [cogidas, intentos]
	var hechas := 0
	var vistas := 0
	while hechas < cu and vistas < 400:
		vistas += 1
		var q: Array = B[rng.randi() % B.size()]
		if vistas % de != parte: continue
		var b := Vector3(q[0], q[1], q[2])
		r.distrito.reparte(b, true)
		for k in 2: await get_tree().physics_frame
		var g := p.sensor.ground_below(b - Vector3.UP * 0.3, 8.0)
		if g == -INF or b.y - g > 3.6 or b.y - g < 2.1: continue
		var w := Vector3(q[4], 0, q[5]).normalized()
		var rec := w.cross(Vector3.UP).normalized()
		var casos := []
		for ang: float in [0.0, 12.0, 22.0, 32.0, 45.0, 60.0, 75.0, 90.0]:
			for s: float in [1.0, -1.0]:
				casos.append([ang, rec.rotated(Vector3.UP, deg_to_rad(ang * s))])
		casos.append([-1.0, w, rec * 0.6])           # en paralelo a la barra, 60 cm a un lado
		casos.append([-1.0, w, rec * -0.6])
		var sirve := false
		for c: Array in casos:
			var d: Vector3 = c[1]
			var bb: Vector3 = b + (c[2] if c.size() > 2 else Vector3.ZERO)
			if not _libre(bb, d, g):
				d = -d
				if not _libre(bb, d, g): continue
			sirve = true
			for salto: float in [1.2, 1.9]:
				for pulsa: bool in [true, false]:
					var ok := await _prueba(bb, d, g, salto, pulsa)
					for cl: String in ["%2d°" % int(c[0]) if c[0] >= 0.0 else "al lado, " + ("pulsando" if pulsa else "sin pulsar"), "AGARRAR" if pulsa else "sin pulsar", "salto a %.1f m" % salto]:
						if not R.has(cl): R[cl] = [0, 0]
						R[cl][0] += int(ok)
						R[cl][1] += 1
		if sirve: hechas += 1
	var ks := R.keys()
	ks.sort()
	for k: String in ks: print("BARRA %s: %d de %d (%d %%)" % [k, R[k][0], R[k][1], 100 * R[k][0] / maxi(R[k][1], 1)])
	print("BARRAS probadas ", hechas)
	get_tree().quit()

func _libre(b: Vector3, d: Vector3, g: float) -> bool:
	for h: float in [0.4, 1.0, 1.7]:
		var a := Vector3(b.x, g + h, b.z)
		if not p.sensor.ray(a - d * 4.4, a + d * 0.8).is_empty(): return false
	var s := p.sensor.ground_below(b - d * 4.0 + Vector3.DOWN * 0.5, 6.0)
	return s != -INF and absf(s - g) < 0.35

func _prueba(b: Vector3, d: Vector3, g: float, salto: float, pulsa: bool) -> bool:
	_it = Callable()
	game.place_player_at(b - d * 4.0 + Vector3.UP * (g - b.y + 0.1), d)
	p.camera_yaw = atan2(-d.x, -d.z)
	for k in 6: await get_tree().physics_frame
	var st := {"s": -1}
	_f = 0
	_it = func(i: InputIntent):
		i.move = Vector2(0, 1)
		var x := (b - p.global_position).dot(d)
		if st.s < 0 and x < salto and p.state == PlayerController.State.GROUND:
			i.jump_pressed = true
			st.s = _f
		i.jump_held = st.s >= 0 and _f - st.s < 10
		if pulsa and st.s >= 0 and _f - st.s == 12:
			i.grab_pressed = true
	for k in 100:
		await get_tree().physics_frame
		if p.state == PlayerController.State.HANG and p.hang.get("bar", false): return true
		if st.s >= 0 and _f - st.s > 14 and p.state == PlayerController.State.GROUND: return false
	return false
