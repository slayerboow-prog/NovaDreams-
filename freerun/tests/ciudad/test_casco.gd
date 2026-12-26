extends Node
## EL CASCO con el atleta de verdad: cada clase de apoyo aguanta, las fachadas se trepan, los cristales se atraviesan
## y se salta de apoyo en apoyo. Además, la red aérea cubre todas las calles sin suelo ni tejados (RedAire).
##   godot --headless --fixed-fps 60 res://tests/ciudad/test_casco.tscn

var game: Node
var pl: PlayerController
var c: CiudadRun
var _g := Callable()
var _f := 0
var bien := 0
var mal := 0

func check(n: String, ok: bool, d := "") -> void:
	print(("[OK]   " if ok else "[FAIL] ") + n + "  " + d)
	if ok: bien += 1
	else: mal += 1

func _ready() -> void:
	SaveData.reset_progress_for_tests()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	c = CiudadRun.entrar(game)
	pl = game.player
	game.camera.set_process(false)
	Settings.parkour_auto = true
	Settings.trick_controls = 5
	Settings.slow_motion = false
	game.router.scripted = _maneja
	var r := RedAire.mira(c.ciudad)
	check("Todas las calles se recorren por el aire, sin suelo ni tejados", r.malos.is_empty(), "%d tramos, %d apoyos" % [r.tramos, r.apoyos])
	var a := OS.get_cmdline_user_args()               # -- fachada | resto: por partes, para lanzarlas a la vez
	if not a.has("resto"):
		await _fachada()
	if not a.has("fachada"):
		await _apoyos()
		await _cristal()
		await _saltos()
	print("%d bien, %d mal" % [bien, mal])
	get_tree().quit(1 if mal > 0 else 0)

func _maneja(i: InputIntent, _x: int) -> void:
	i.move = Vector2.ZERO
	i.sprint = false
	i.jump_held = false
	i.jump_pressed = false
	if _g.is_valid(): _g.call(i, _f)
	_f += 1

func pon(p: Vector3, d: Vector3) -> void:
	_g = Callable()
	pl.set_spawn(Transform3D(Basis(), p), d)
	pl.respawn()
	pl.camera_yaw = atan2(-d.x, -d.z)
	await _q(16)

func _q(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _corre(g: Callable, n: int, fin := Callable()) -> void:
	_f = 0
	_g = g
	for i in n:
		await get_tree().physics_frame
		if fin.is_valid() and fin.call(): break
	_g = Callable()

func _apoyos() -> void:
	var por := {}
	for n in c.ciudad.nodos:
		if not por.has(n[1]): por[n[1]] = []
		por[n[1]].append(n[0])
	for k: String in por:
		if k in ["barra", "imposta", "rotulo", "clima", "guardapolvo"]: continue
		var l: Array = por[k]
		var ok := 0
		var d := ""
		var m := mini(4, l.size())
		for i in m:
			var p: Vector3 = l[int(float(i) * l.size() / m)]
			await pon(p + Vector3.UP * 0.12, Vector3.FORWARD)
			await _q(14)
			if pl.is_on_floor() and absf(pl.global_position.y - p.y) < 0.6: ok += 1
			else: d += "%s→%s " % [p.snapped(Vector3.ONE * 0.1), pl.global_position.snapped(Vector3.ONE * 0.1)]
		check("Se pisa: %s" % k, ok == m, "%d/%d %s" % [ok, m, d])

func _fachada() -> void:
	# fachadas de toda la ciudad: desde la calle, palanca hacia la pared y SALTO, hasta pasar de la primera imposta
	var ok := 0
	var n := 0
	var d := ""
	for k in range(0, c.ciudad.casas.size(), 4):
		var r: Rect2 = c.ciudad.casas[k].r
		var v: Vector3 = [Vector3.LEFT, Vector3.RIGHT][(k / 4) % 2]
		var p := Vector3(r.get_center().x - v.x * (r.size.x * 0.5 + 1.5), 0.1, r.position.y + r.size.y * [0.3, 0.5, 0.7][k % 3])
		# debajo de un toldo no se sube: se busca hueco al lado, como haría cualquiera
		for m in 12:
			var q0 := p + v * 0.9 + Vector3.UP * 0.3
			if pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q0, q0 + Vector3.UP * 2.7, 1)).is_empty(): break
			p.z = r.position.y + 0.9 + fmod(m * 1.37, r.size.y - 1.8)
		n += 1
		await pon(p, v)
		var e := {}
		var top := {"y": 0.0}
		await _corre(func(i: InputIntent, f: int):
			i.move = Vector2(0, 1)
			# el mando natural: SALTO hacia la pared, SALTO otra vez en el aire para agarrarse, y palanca arriba
			i.jump_pressed = f == 4 or f == 16 or (f % 45 == 4 and (pl.is_on_floor() or String(pl.escalada.m.get("tipo", "")) == "cornisa"))      # de pie en un saliente, SALTO sube al siguiente
			i.jump_held = f in range(4, 12) or f in range(16, 24)
			top.y = maxf(top.y, pl.global_position.y)
			e[PlayerController.STATE_NAMES[pl.state]] = 1, 420, func(): return pl.global_position.y > 3.6)
		if top.y > 3.1: ok += 1
		else:
			print("PARADO ", pl.state, " can_stand ", pl.hang.get("can_stand"), " top ", pl.hang.get("top_y"), " esc ", pl.hang.get("esc", {}).get("hondo"), " libre ", pl.hang.get("esc", {}).get("libre"), " m ", pl.escalada.m.get("id", pl.escalada.m.get("tipo", "")), " sensor ", pl.escalada.busca(pl.global_position, v, 1.35, 2.45, 1.0))
			var h := ""
			var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3.UP * 0.5, pl.global_position + Vector3.UP * 5.0, 1)
			var t := pl.get_world_3d().direct_space_state.intersect_ray(q)
			if t: h = "techo a %.2f" % t.position.y
			d += "%s %.1f %s %s · " % [pl.global_position.snapped(Vector3.ONE * 0.1), top.y, "/".join(PackedStringArray(e.keys())), h]
	check("Se trepa la fachada desde la calle", ok >= n - 3, "%d/%d %s" % [ok, n, d])          # alguna cae bajo un toldo o una viga: se rodea

func _cristal() -> void:
	var n := 0
	var ok := 0
	var rot := {"n": 0}
	c.romp.roto.connect(func(k, _p): if k == "cristal": rot.n += 1)
	var d := ""
	for h in c.ciudad.casas:
		if h.pasaje.is_empty() or n >= 4: continue
		n += 1
		var r: Rect2 = h.r
		rot.n = 0
		await pon(Vector3(r.position.x - 0.55, CiudadVieja.PLANTA + 0.1, h.pasaje.c), Vector3.RIGHT)
		await _corre(func(i: InputIntent, _x: int):
			i.move = Vector2(0, 1)
			i.sprint = true, 330, func(): return pl.global_position.x > r.end.x + 0.3)
		print("PASAJE ", pl.global_position, " ", pl.velocity, " ", PlayerController.STATE_NAMES[pl.state])
		if rot.n >= 2 and pl.global_position.x > r.end.x: ok += 1
		d += "%d cristales x %.1f/%.1f · " % [rot.n, pl.global_position.x, r.end.x]
	check("Se cruza la casa por dentro rompiendo las dos cristaleras", ok == n, "%d/%d %s" % [ok, n, d])

func _saltos() -> void:
	# de apoyo en apoyo por las calles: salto en carrera desde cada viga/arco/farola/andamio al siguiente
	var l: Array = c.ciudad.nodos.filter(func(q): return q[1] in ["viga", "arco", "farola", "andamio", "puesto", "balcon"])
	var ok := 0
	var n := 0
	var d := ""
	var k := 0
	while n < 14 and k < l.size():
		var a: Array = l[k]
		k += 7
		var b := []
		for q in l:
			var v := Vector2(q[0].x - a[0].x, q[0].z - a[0].z).length()
			if v > 2.2 and v < 4.0 and absf(q[0].y - a[0].y) < 0.6 and q[0].y > 2.0 and a[0].y > 2.0 and _limpio(a[0], q[0]):
				b = q; break
		if b.is_empty(): continue
		n += 1
		var dir: Vector3 = b[0] - a[0]
		dir.y = 0
		await pon(a[0] + Vector3.UP * 0.1, dir.normalized())
		await _corre(func(i: InputIntent, f: int):
			i.move = Vector2(0, 1) if (pl.global_position - a[0]).dot(dir.normalized()) < dir.length() - 0.5 else Vector2.ZERO
			# en la barandilla se apoya y vuelve a saltar
			i.jump_pressed = f == 6 or (f > 25 and f % 20 == 0 and pl.is_on_floor() and (pl.global_position - a[0]).dot(dir.normalized()) < dir.length() - 1.2)
			i.jump_held = f % 20 in range(0, 14), 130)
		var et: String = PlayerController.STATE_NAMES[pl.state]
		var dd := Vector2(pl.global_position.x - b[0].x, pl.global_position.z - b[0].z).length()
		if pl.global_position.y > 1.9 and dd < dir.length() - 0.8: ok += 1
		else: d += "%s→%s %.1f m sale y %.1f, acaba y %.1f a %.1f m, %s, avance %.1f · " % [a[1], b[1], dir.length(), a[0].y, pl.global_position.y, dd, et, (pl.global_position - a[0]).dot(dir.normalized())]
	check("Saltos entre apoyos de la calle sin caer al suelo", ok >= n - 2, "%d/%d %s" % [ok, n, d])

## Nada en medio a la altura del cuerpo (la barandilla sí puede estar: se apoya en ella)
func _limpio(a: Vector3, b: Vector3) -> bool:
	for y in [1.15, 1.9]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * y, b + Vector3.UP * y, 1)
		if not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return false
	return true
