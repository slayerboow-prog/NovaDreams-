extends Node3D
## CIRCUITO DE PRUEBAS DE MOVIMIENTO. Escenario mínimo, el atleta real y las mismas entradas que el
## juego. Cada caso mide lo que se VE: distancia de manos y pies a la superficie que deberían tocar,
## deslizamiento de los apoyos y cambios bruscos de postura; y comprueba la mecánica.
##   godot --headless --fixed-fps 60 res://tests/movimiento/circuito.tscn [-- --solo=muro,colgado]
## Tiras de fotogramas:  xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 ... -- --fotos=<dir>

var player: PlayerController
var rig: BodyRig
var router: InputRouter
var cam: Camera3D
var fotos := ""
var adelanto := 0.0
var caso_malla := ""
var desde_foto := 0               # --desde=n: primer fotograma que se fotografía
var sin_choque := false           # --sin-choque: apaga la capa de contacto, para comparar
var girados := []                 # [inversa, medios, caja que lo envuelve, es cilindro]
var pasos := ["kong", "double_kong", "speed", "lazy", "dash", "kash", "reverse", "turn"]
var tanda := Vector2i.ZERO        # --tanda=i/n: reparte los casos largos entre varios procesos
var solo: PackedStringArray = []
var guion := Callable()
var f := 0
var moves: Array[String] = []
var bails := 0
var landings: Array = []
var results: Array = []
var _y0 := 0.0

func _ready() -> void:
	Settings.takeoff_cam = false
	Settings.slow_motion = false
	Settings.twist_slowmo = false
	Settings.rpg_survival = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--malla="):
			caso_malla = a.substr(8)
		if a.begins_with("--desde="): desde_foto = int(a.substr(8))
		if a == "--sin-choque": sin_choque = true
		if a.begins_with("--tanda="):
			tanda = Vector2i(int(a.substr(8).get_slice("/", 0)), int(a.get_slice("/", 1)))
		if a.begins_with("--vista="):
			var c := a.substr(8).split_floats(",")
			vista_vuelo = Vector3(c[0], c[1], c[2])
		if a.begins_with("--fotos="):
			fotos = a.substr(8)
			DirAccess.make_dir_recursive_absolute(fotos)
		elif a.begins_with("--solo="):
			solo = a.substr(7).split(",")
	_escenario()
	router = InputRouter.new()
	add_child(router)
	player = PlayerController.new()
	add_child(player)
	player.router = router
	router.scripted = _drive
	rig = BodyRig.new()
	player.add_child(rig)
	rig.setup(player)
	RenderingServer.render_loop_enabled = fotos == ""
	cam = Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.current = true
	player.move_performed.connect(func(n, _q, _i): moves.append(n))
	player.landed.connect(func(r): landings.append(r))
	player.bailed.connect(func(_r): bails += 1)
	await frames(5)
	for m in get_method_list():
		var n := String(m.name)
		if n.begins_with("c_") and (solo.is_empty() or n.substr(2) in solo):
			await call(n)
	var mal := 0
	for r in results:
		mal += 0 if r[1] else 1
	print("CIRCUITO %d/%d" % [results.size() - mal, results.size()])
	get_tree().quit(1 if mal else 0)

func check(n: String, ok: bool, d := "") -> void:
	results.append([n, ok])
	print(("[OK]   " if ok else "[FAIL] ") + n + ("  " + d if d != "" else ""))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _drive(it: InputIntent, _n: int) -> void:
	it.move = Vector2.ZERO
	it.sprint = false
	it.jump_held = false
	it.rot = Vector2.ZERO
	it.stick_twist = true                 # como en el móvil: los mortales van aparte, SALTO es SALTO
	if guion.is_valid():
		guion.call(it, f)
	f += 1

# ---------------------------------------------------------------- escenario

var solidos: Array[AABB] = []

func caja(c: Vector3, s: Vector3, col := Color(0.62, 0.6, 0.56)) -> void:
	solidos.append(AABB(c - s * 0.5, s))
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = s
	cs.shape = bx
	b.add_child(cs)
	b.position = c
	add_child(b)
	if fotos != "":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		bm.material = m
		mi.mesh = bm
		b.add_child(mi)

## Sólido girado o redondo.
const Z_MURO := 98.0
func _solido(forma: Shape3D, s: Vector3, t: Transform3D) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var m: PrimitiveMesh
	if forma is CylinderShape3D:
		forma.radius = s.x; forma.height = s.y
		m = CylinderMesh.new(); m.top_radius = s.x; m.bottom_radius = s.x; m.height = s.y
		s = Vector3(s.x * 2.0, s.y, s.x * 2.0)
	else:
		(forma as BoxShape3D).size = s
		m = BoxMesh.new(); m.size = s
	cs.shape = forma
	b.add_child(cs)
	b.transform = t
	add_child(b)
	girados.append([t.affine_inverse(), s * 0.5, t * AABB(-s * 0.5, s), forma is CylinderShape3D])
	if fotos != "":
		var mi := MeshInstance3D.new()
		mi.mesh = m
		b.add_child(mi)

func _hondo_girado(q: Vector3, t: Array) -> float:
	var l: Vector3 = (t[0] as Transform3D) * q
	var m: Vector3 = t[1]
	if t[3]: return maxf(minf(m.x - Vector2(l.x, l.z).length(), m.y - absf(l.y)), 0.0)
	return maxf(minf(m.x - absf(l.x), minf(m.y - absf(l.y), m.z - absf(l.z))), 0.0)

func _escenario() -> void:
	caja(Vector3(0, -0.5, 0), Vector3(400, 1, 400), Color(0.45, 0.47, 0.5))
	# muro largo a la derecha e izquierda (wall run) en x = 20 y x = 14
	caja(Vector3(21, 3, 0), Vector3(2, 6, 60))
	# muros para trepar y colgarse: 2,2 · 2,8 · 3,4 m
	caja(Vector3(40, 1.1, -10), Vector3(8, 2.2, 6))
	caja(Vector3(60, 1.4, -10), Vector3(8, 2.8, 6))
	caja(Vector3(80, 1.7, -10), Vector3(8, 3.4, 6))
	# escalones para recepciones: 0,5 · 0,9 · y torres de 1,5 · 3 · 4,6 · 8 m
	caja(Vector3(-20, 0.25, -14), Vector3(8, 0.5, 14))
	caja(Vector3(-35, 0.45, -14), Vector3(8, 0.9, 14))
	for e in [[-50, 1.5], [-65, 3.0], [-80, 4.6], [-95, 8.0]]:
		caja(Vector3(e[0], e[1] * 0.5, 6), Vector3(8, e[1], 12))
	# apoyos para zancadas: bloques cada 3 m
	for k in 6:
		caja(Vector3(-120, 0.25, -4.0 - 3.0 * k), Vector3(1.2, 0.5, 0.9))
	if fotos != "":
		var l := DirectionalLight3D.new()
		l.rotation = Vector3(-0.9, 0.7, 0)
		l.shadow_enabled = true
		l.shadow_bias = 0.04
		l.shadow_normal_bias = 0.8
		add_child(l)
		var e := WorldEnvironment.new()
		var en := Environment.new()
		en.background_mode = Environment.BG_COLOR
		en.background_color = Color(0.72, 0.78, 0.85)
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.ambient_light_color = Color(0.8, 0.85, 0.95)
		en.ambient_light_energy = 0.6
		e.environment = en
		add_child(e)

# ---------------------------------------------------------------- conducción

func pon(p: Vector3, dir := Vector3.FORWARD) -> void:
	guion = Callable()
	player.set_spawn(Transform3D(Basis(), p), dir)
	player.respawn()
	player.camera_yaw = atan2(-dir.x, -dir.z)
	await frames(20)
	moves.clear(); landings.clear(); bails = 0

## Corre `g` hasta `fin` o `maxf`; en cada paso llama a `mide`; guarda una tira de fotos (cada `cada`
## pasos entre f0 y f1) vista desde `lado` (dirección de la cámara respecto al atleta).
func corre(nombre: String, g: Callable, maxf: int, fin := Callable(), mide := Callable(), lado := Vector3(1, 0.12, 0), cuando := Callable(), cada := 4, dist := 4.6, tope := 24) -> int:
	f = 0
	guion = g
	var n := 0
	for i in maxf:
		await get_tree().physics_frame
		if fotos != "":
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--vista="):
					var vv := arg.trim_prefix("--vista=").split_floats(",")
					lado = Vector3(vv[0], vv[1], vv[2])
					dist = lado.length()
			var donde := player.global_position + player.velocity * adelanto      # cayendo a 22 m/s, entre colocar la cámara y la foto se sale del cuadro
			cam.global_position = donde + Vector3.UP * 1.0 + lado.normalized() * dist
			cam.look_at(donde + Vector3.UP * 0.95)
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--mira="):      # primer plano de un hueso, cada 2 pasos
					var hm := rig.human.skeleton
					var pm: Vector3 = (hm.global_transform * hm.get_bone_global_pose(hm.find_bone(arg.trim_prefix("--mira=")))).origin
					cam.global_position = pm + lado
					cam.look_at(pm)
					cada = 2
			if (not cuando.is_valid() or cuando.call()) and i % cada == 0 and n < tope:
				RenderingServer.render_loop_enabled = true      # solo se dibujan los fotogramas que se guardan
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [fotos, nombre, n], 0.85)
				n += 1
		if mide.is_valid():
			mide.call()
		if fin.is_valid() and fin.call():
			guion = Callable()
			return i
	guion = Callable()
	return maxf

func pie(s: String) -> Vector3:
	return rig.limb_end("f" + s)

func mano(s: String) -> Vector3:
	return rig.limb_end("h" + s)

func en(s: int) -> bool:
	return player.state == s

const S := PlayerController.State

func adelante(it: InputIntent) -> void:
	it.move = Vector2(0, 1)
	it.sprint = true

# ---------------------------------------------------------------- casos

func c_muro_der() -> void:
	await _muro(Vector3(18.9, 0.05, 25), Vector3(0.16, 0, -1), "muro_der", 20.0)

func c_muro_izq() -> void:
	await _muro(Vector3(18.9, 0.05, -25), Vector3(0.16, 0, 1), "muro_izq", 20.0)

func _muro(p: Vector3, dir: Vector3, nom: String, x: float) -> void:
	await pon(p - dir.normalized() * 4.0, dir.normalized())
	var d := {"cerca": [], "hueco": [], "toca_l": 0, "toca_r": 0, "n": 0, "dentro": 0.0}
	var mide := func():
		if not en(S.WALLRUN): return
		d.n += 1
		for s in ["l", "r"]:
			var g: float = x - pie(s).x
			d.dentro = maxf(d.dentro, -g)
			if g < 0.09: d["toca_" + s] += 1
		d.hueco.append(minf(x - pie("l").x, x - pie("r").x))
	await corre(nom, func(it, n):
		adelante(it)
		it.jump_held = n > 40
		it.jump_pressed = n == 42, 200, func(): return d.n > 5 and en(S.GROUND), mide, Vector3(-0.75, 0.15, 0.65 if dir.z < 0 else -0.65), func(): return en(S.WALLRUN) or d.n > 0, 4)
	var h: Array = d.hueco
	var med: float = 0.0
	for v in h: med += v / maxf(h.size(), 1)
	print("  %s: %d pasos · hueco medio pie-pared %.2f m · pasos tocando izq %d der %d · dentro %.2f" % [nom, d.n, med, d.toca_l, d.toca_r, d.dentro])
	check(nom + ": corre por la pared", "Wall Run" in moves, str(moves))
	check(nom + ": los dos pies pisan la pared", d.toca_l > 4 and d.toca_r > 4, "%d/%d de %d" % [d.toca_l, d.toca_r, d.n])

## En la pared sin velocidad hacia los lados (sube recto, o se queda quieto): la marcha tiene que tener dirección.
## Con la dirección nula, los giros de pies y pecho no se podían calcular y la postura de esos fotogramas salía mal.
func c_muro_recto() -> void:
	var h: HumanModel = rig.human
	var sk := h.skeleton
	for v in [Vector3.UP * 3.0, Vector3.ZERO, Vector3(0.0, -2.0, 0.0), Vector3(0.0, 1.0, 0.001)]:
		for n in [Vector3.RIGHT, Vector3.LEFT, Vector3(0.6, 0.0, 0.8)]:
			var malos := 0
			for k in 20:
				h.muro.aplica(n, player.global_position - n * 0.3, v, 1.0 / 60.0)
				if absf(h.muro._f.length() - 1.0) > 0.01 or absf(h.muro._f.dot(n)) > 0.01: malos += 1
				for i in sk.get_bone_count():
					var b := sk.get_bone_global_pose(i)
					var e := b.basis.get_scale() / sk.get_bone_global_rest(i).basis.get_scale()
					if not b.is_finite() or absf(e.x - 1.0) + absf(e.y - 1.0) + absf(e.z - 1.0) > 0.15: malos += 1
			check("muro recto: cuerpo entero con velocidad %s y normal %s" % [v, n], malos == 0, "%d fallos" % malos)
			h.muro.aplica(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 1.0)
			await get_tree().physics_frame

func c_trepa() -> void:
	await pon(Vector3(80, 0.05, -3.0))
	var d := {"n": 0, "pl": 0, "pr": 0, "ml": 0, "mr": 0}
	await corre("trepa", func(it, n):
		it.move = Vector2(0, 1)
		it.grab_pressed = player.global_position.z < -6.1 and en(S.GROUND) and n < 90, 230, func(): return d.n > 5 and en(S.GROUND), func():
			if en(S.WALLCLIMB):
				d.n += 1
				for s in ["l", "r"]:
					var hs := rig.human.skeleton      # el esqueleto que se ve: puntera y muñeca
					if (hs.global_transform * hs.get_bone_global_pose(hs.find_bone("ball_" + s))).origin.z + 7.0 < 0.08: d["p" + s] += 1
					if (hs.global_transform * hs.get_bone_global_pose(hs.find_bone("hand_" + s))).origin.z + 7.0 < 0.1: d["m" + s] += 1,
		Vector3(1, 0.1, 0.5), func(): return not en(S.GROUND), 4)
	print("  trepa: %d pasos · pie izq %d der %d · mano izq %d der %d" % [d.n, d.pl, d.pr, d.ml, d.mr], moves)
	check("trepa: sube por la pared", d.n > 5)
	check("trepa: pies y manos tocan la pared", mini(d.pl, d.pr) > 2 and mini(d.ml, d.mr) > 2)

func c_colgado() -> void:
	await pon(Vector3(60, 0.05, -4.0))
	var d := {"n": 0, "mano": 0.0, "z": 0.0, "poses": {}, "x0": 0.0, "x1": 0.0, "arr": 0.0}
	await corre("colgado", func(it, n):
		if n < 40: it.move = Vector2(0, 1)
		it.grab_pressed = n == 20
		if d.n > 60 and d.n < 170: it.move = Vector2(1, 0)
		it.jump_pressed = d.n == 200 and en(S.HANG), 420, func(): return d.n > 200 and en(S.GROUND), func():
			if en(S.HANG):
				if d.n == 60: d.x0 = player.global_position.x
				d.n += 1
				d.x1 = player.global_position.x
				if d.n > 25:
					for s in ["l", "r"]:
						d.mano = maxf(d.mano, absf(mano(s).y - 2.8)),
		Vector3(0.75, 0.15, 1), func(): return d.n > 55 or en(S.CLIMB_UP), 9)
	print("  colgado: %d pasos · mano-borde máx %.2f m · recorrido lateral %.2f" % [d.n, d.mano, d.x1 - d.x0], moves)
	check("colgado: se cuelga y se mueve de lado", d.n > 60 and absf(d.x1 - d.x0) > 0.8)
	check("colgado: acaba subido", player.global_position.y > 2.6)

func c_recepciones() -> void:
	for e in [["igual", 0.0, 0], ["sube05", -20.0, 0], ["sube09", -35.0, 0], ["baja15", -50.0, 1], ["baja30", -65.0, 1], ["baja46", -80.0, 1], ["baja80", -95.0, 1]]:
		var baja: bool = e[2] == 1
		var y0 := {"baja15": 1.5, "baja30": 3.0, "baja46": 4.6, "baja80": 8.0}.get(e[0], 0.0) as float
		await pon(Vector3(e[1], y0 + 0.05, 11.0 if baja else -1.0))
		var sale := {"v": false, "n": 0}
		await corre("rec_" + e[0], func(it, n):
			if not sale.v or n < 4: it.move = Vector2(0, 1)
			var z := player.global_position.z
			if not sale.v and (z < (0.9 if baja else -5.0)):
				it.jump_pressed = true
				sale.v = true, 330, func(): return sale.v and not en(S.AIR) and landings.size() > 0 and _y0 > 50, func():
					_y0 = _y0 + 1 if landings.size() > 0 else 0.0,
			Vector3(1, 0.12, 0.25), func(): return landings.size() > 0 or (en(S.AIR) and player.time_to_ground() < 0.25 and player.velocity.y < 0), 5)
		var r: Dictionary = landings[0] if landings.size() else {}
		print("  %s: impacto %.1f caída %.2f calidad %s rueda %s" % [e[0], r.get("impact", -1), r.get("drop", -9), r.get("quality", "-"), r.get("rolled", "-")], moves)
		check("recepción " + e[0] + ": llega", landings.size() > 0)

## Zancadas seguidas en llano: alternan pierna, el pie que empuja no resbala y no se frena.
func c_zancadas() -> void:
	await _zancadas("zancadas", Vector3(-150, 0.05, 30), 5)

func c_zancadas_bloques() -> void:
	await _zancadas("zancadas_bloques", Vector3(-120, 0.05, 8), 6)

func _zancadas(nom: String, desde: Vector3, cuantas: int) -> void:
	await pon(desde)
	var d := {"piernas": [], "res": 0.0, "pie": Vector3.INF, "vmin": 99.0, "y": 9.0, "carga": false}
	var bl := nom == "zancadas_bloques"
	await corre(nom, func(it, n):
		adelante(it)
		if d.piernas.size() >= cuantas: it.move = Vector2.ZERO
		if d.piernas.size() < cuantas:
			if not d.has("go"):
				if player.global_position.z < (-1.0 if bl else 20.0):
					it.jump_pressed = true
					d.go = true
			elif en(S.AIR) and player.velocity.y < 0 and player.time_to_ground() < 0.12:
				it.jump_pressed = true, 460, func(): return d.piernas.size() >= cuantas and en(S.GROUND) and player.zancada.cae.is_empty() and player.speed() < 0.1, func():
			var z = player.zancada
			if z.cargando:
				if not d.carga:
					d.piernas.append(z.pierna)
					d.pie = Vector3.INF
				var c := pie("r" if z.pierna > 0 else "l")
				var a := 1.0 - player.jump_load / player.jump_load_total
				if a > 0.3 and a < 0.8:
					if d.pie != Vector3.INF: d.res = maxf(d.res, ObstacleSensor.flat(c - d.pie).length())
					else: d.pie = c
			d.carga = z.cargando
			if d.piernas.size() > 1 and d.piernas.size() < cuantas:
				d.vmin = minf(d.vmin, player.speed())
				d.n = d.get("n", 0) + 1
				d.z0 = d.get("z0", player.global_position.z)
				d.z1 = player.global_position.z
				d.suelo = d.get("suelo", 0) + 1 if en(S.GROUND) else 0
				d.parada = maxi(d.get("parada", 0), d.suelo)
			if bl and d.piernas.size() > 1 and d.piernas.size() < cuantas: d.y = minf(d.y, player.global_position.y),
		Vector3(1, 0.1, 0.1), func(): return d.has("go"), 5, 5.2)
	var alt := true
	for i in range(1, d.piernas.size()):
		alt = alt and d.piernas[i] == -d.piernas[i - 1]
	print("  %s: piernas %s · resbala %.3f m · vel mín %.1f · y mín %.2f" % [nom, d.piernas, d.res, d.vmin, d.y], moves)
	check(nom + ": salen todas y alternan", d.piernas.size() >= cuantas and alt)
	check(nom + ": el pie de impulso no resbala", d.res < 0.03, "%.3f" % d.res)
	var media: float = absf(d.z1 - d.z0) / (float(d.n) / 60.0) if d.has("n") else 0.0
	print("  %s: media %.1f m/s · apoyo más largo %d pasos" % [nom, media, d.get("parada", 99)])
	check(nom + ": no se frena", media > (3.3 if bl else 5.0) and d.get("parada", 99) <= 14, "%.1f m/s" % media)
	if bl: check(nom + ": no toca el suelo entre apoyos", d.y > 0.4, "%.2f" % d.y)

## Lateral y diagonal a cada lado: empuja la pierna de fuera y se desplaza hacia ese lado.
func c_laterales() -> void:
	for e in [["lat_der", 1.0, 0.0], ["lat_izq", -1.0, 0.0], ["diag_der", 0.75, 0.75], ["diag_izq", -0.75, 0.75]]:
		await pon(Vector3(-170, 0.05, 30))
		var d := {"p": 0, "x": 0.0, "t": 99, "tipo": ""}
		await corre("salto_" + e[0], func(it, n):
			adelante(it)
			if n >= 45 and n < 85: it.move = Vector2(e[1], e[2])
			it.jump_pressed = n == 45
			if n >= 85: it.move = Vector2.ZERO, 200, func(): return f > 140, func():
				if player.zancada.cargando:
					d.p = player.zancada.pierna
					d.tipo = player.zancada.tipo
					d.x = player.global_position.x,
			Vector3(0.1, 0.15, 1), func(): return f > 44, 4)
		var dx: float = player.global_position.x - d.x
		print("  %s: %s pierna %d · desplaza %.2f m" % [e[0], d.tipo, d.p, dx], moves)
		check(e[0] + ": empuja la pierna de fuera", d.p == (-1 if e[1] > 0 else 1) and d.tipo == ("lateral" if e[2] == 0.0 else "diagonal"))
		check(e[0] + ": va hacia ese lado", dx * e[1] > 0.8)

## Zancada y soltar el joystick: se queda sobre una pierna y se equilibra.
func c_una_pierna() -> void:
	await pon(Vector3(-150, 0.05, 30))
	var d := {"n": 0, "quieto": 0, "otro": 9.0}
	await corre("una_pierna", func(it, n):
		if n < 150: adelante(it)
		it.jump_pressed = n == 50 or (n > 55 and not player.zancada.cargando and d.n == 0 and en(S.AIR) and player.time_to_ground() < 0.1 and player.velocity.y < 0)
		if player.air_kind == "stride": d.n = 1
		if d.n == 1: it.move = Vector2.ZERO, 260, func(): return d.quieto > 5 and player.zancada.cae.is_empty(), func():
			var c: Dictionary = player.zancada.cae
			if not c.is_empty() and c.quieto:
				d.quieto += 1
				if c.t > 0.25 and c.t < 0.7: d.otro = minf(d.otro, pie("l" if c.p > 0 else "r").y),
		Vector3(0.7, 0.1, -1), func(): return d.n == 1 or player.zancada.cargando, 5)
	print("  una_pierna: %d pasos en equilibrio · pie libre a %.2f m" % [d.quieto, d.otro], moves)
	check("una pierna: se equilibra", d.quieto > 40 and "One-Leg Landing" in moves)
	check("una pierna: la otra no toca", d.otro > 0.15)

## CAÍDAS: empujones desde los cuatro lados y mortales sin completar. El cuerpo no se hunde ni flota
## (se mide en la malla), las manos llegan al suelo y no se pone de pie de golpe.
func c_caidas() -> void:
	var M := MallaMedida.new(rig.human, 500)
	for e in [["adelante", Vector3(0, 1.0, -5)], ["atras", Vector3(0, 1.0, 5)], ["lado_der", Vector3(2.5, 1.0, 0)], ["lado_izq", Vector3(-2.5, 1.0, 0)], ["lado_fuerte_der", Vector3(6, 1.0, 0)], ["lado_fuerte_izq", Vector3(-6, 1.0, 0)]]:
		await pon(Vector3(-150, 0.05, 30))
		var d := {"min": 9.0, "alto": 0.0, "mano": 9.0, "dy": 0.0, "py": -1.0, "n": 0, "q": []}
		player.knock(e[1], "prueba")
		await corre("caida_" + e[0], func(_it, _n): pass, 170, func(): return d.n > 20 and en(S.GROUND) and player.state_time > 0.3, func():
			if en(S.CRASH) or d.n > 0:
				d.n += 1
				var y := M.minimo(["piel", "camiseta", "pantalon", "zapatilla"]).y
				if en(S.CRASH) and player.is_on_floor() and player.caida_t > 0.15:
					if y < -0.05: d.h = d.get("h", 0) + 1
					if y < d.min: d.q = M.culpable(["piel", "camiseta", "pantalon", "zapatilla"]) + ["%.2f" % player.caida_t]
					d.min = minf(d.min, y)
					d.alto = maxf(d.alto, y)
					d.mano = minf(d.mano, minf(mano("l").y, mano("r").y))
				var cab: float = (rig.joints.neck as Node3D).global_position.y
				if d.py >= 0.0: d.dy = maxf(d.dy, absf(cab - d.py) * 60.0)
				d.py = cab,
			Vector3(1, 0.25, 0.35), func(): return true, 6)
		print("  caida %s: %s · malla mín %.3f máx %.3f · mano %.2f · cabeza máx %.1f m/s · %d pasos · lo más bajo %s" % [e[0], player.caida.tipo, d.min, d.alto, d.mano, d.dy, d.n, d.q])
		check("caída %s: cae hacia ese lado" % e[0], String(e[0]).begins_with(player.caida.tipo) and (player.caida.tipo != "lado" or player.caida.lado == signf(e[1].x)))
		if player.caida.tipo == "lado":
			check("caída %s: la fuerte rueda entera y la normal no" % e[0], String(player.caida.get("clip", "")).begins_with("caida_rueda" if "fuerte" in e[0] else "caida_lado"))
		check("caída %s: ni se hunde ni flota" % e[0], d.get("h", 0) <= 4 and d.min > -0.1 and d.alto < 0.05, "%.3f / %.3f · %d pasos hundido" % [d.min, d.alto, d.get("h", 0)])
		check("caída %s: las manos llegan al suelo" % e[0], d.mano < 0.09)
		check("caída %s: no se levanta de golpe" % e[0], d.dy < 6.5 and d.n > 80, "%.1f m/s" % d.dy)

## Voltereta tras caer de alto: la espalda rueda por el suelo.
func c_rodar() -> void:
	var M := MallaMedida.new(rig.human, 500)
	await pon(Vector3(-80, 4.65, 11.0))
	var d := {"min": 9.0, "alto": 0.0, "n": 0, "s": false}
	await corre("rodar", func(it, n):
		it.move = Vector2(0, 1)
		if not d.s and player.global_position.z < 0.9:
			it.jump_pressed = true
			d.s = true, 330, func(): return d.n > 20 and en(S.GROUND) and player.state_time > 0.5, func():
				if en(S.ROLL):
					d.n += 1
					var y := M.minimo(["piel", "camiseta", "pantalon", "zapatilla"]).y
					if y < -0.05: d.h = d.get("h", 0) + 1
					if y < d.min: d.q = M.culpable(["piel", "camiseta", "pantalon", "zapatilla"]) + ["%.2f" % player.state_time]
					d.min = minf(d.min, y)
					if player.state_time > 0.08: d.alto = maxf(d.alto, y),
		Vector3(1, 0.12, 0.1), func(): return d.n > 0, 2)
	print("  rodar: %d pasos · malla mín %.3f máx %.3f · lo más bajo %s" % [d.n, d.min, d.alto, d.get("q", [])], moves)
	check("rodar: el cuerpo va pegado al suelo", d.n > 10 and d.get("h", 0) <= 3 and d.alto < 0.1, "%.3f / %.3f · %d pasos hundido" % [d.min, d.alto, d.get("h", 0)])

## Quieto de pie durante 12 s: las dos suelas se quedan en el suelo (la captura de reposo las levantaba 8 cm).
func c_reposo() -> void:
	var M := MallaMedida.new(rig.human, 1500)
	await pon(Vector3(-150, 0.05, 30))
	var d := {"a": 0.0, "b": 9.0, "x": 0.0, "p": []}
	await corre("reposo", func(_i, _n): pass, 720, Callable(), func():
		if f > 40 and f % 4 == 0:
			var s := M.suelas()
			d.a = maxf(d.a, maxf(s[0].y, s[1].y))
			d.b = minf(d.b, minf(s[0].y, s[1].y)), Vector3(0.6, 0.1, -1), func(): return f % 60 == 0, 1)
	print("  reposo: suela más alta %.3f · más baja %.3f" % [d.a, d.b])
	check("reposo: los dos pies pisan", d.a < 0.03 and d.b > -0.03, "%.3f / %.3f" % [d.a, d.b])

## Física del pantalón y del pelo: quieto no tiembla, al correr y en el mortal se mueve, y nunca se mete en el cuerpo.
func c_tela() -> void:
	var sk: Skeleton3D = rig.human.skeleton
	var per := sk.get_node("Pernera") as AtletaPernera
	var pelo := sk.get_node("Vaiven") as AtletaVaiven
	await pon(Vector3(-150, 0.05, 30))
	var F := {"quieto": [], "corre": [], "frena": [], "mortal": [], "cae": []}
	var fase := {"n": "quieto", "sentido": 0.0, "aire": 0}
	var mide := func():
		var t := 0.0
		var hondo := 0.0
		for i in 16:
			t = maxf(t, per.salida[i].length())
			hondo = minf(hondo, per.salida[i].dot(per._n[i]))
		F[fase.n].append([t, (pelo.salida[0] as Vector3).length(), hondo, per.salida[0], pelo.salida[0],
			rad_to_deg(sk.get_bone_pose_rotation(sk.find_bone("calf_l")).get_angle())])
	await corre("tela_quieto", func(_it, _n): pass, 240, Callable(), mide, Vector3(1, 0.2, 0.9), Callable(), 12, 3.0)
	fase.n = "corre"
	await corre("tela_corre", func(it, _n): adelante(it), 90, Callable(), mide, Vector3(1, 0.15, -0.5), Callable(), 4, 4.2)
	fase.n = "frena"
	await corre("tela_frena", func(_it, _n): pass, 60, Callable(), mide, Vector3(1, 0.15, -0.5), Callable(), 6, 3.0)
	for m in [["mortal", -2]]:
		fase.n = "mortal"
		await corre("tela_mortal", func(it, n):
			it.jump_held = n < 24
			it.jump_pressed = n == 4
			if n == 12: it.flip_press = m[1]
			it.flip_held = n >= 12 and n < 40
			it.tuck = it.flip_held, 110, Callable(), func():
				if en(S.AIR): fase.aire += 1
				mide.call(), Vector3(1, 0.1, -0.35), Callable(), 2, 3.8, 60)
	var maxi := func(n: String, k: int) -> float: return F[n].reduce(func(a, x): return maxf(a, x[k]), 0.0)
	var tiembla := 0.0
	for i in range(180, 240):
		if "--traza" in OS.get_cmdline_user_args(): print("T ", F.quieto[i][3], F.quieto[i][4])
		tiembla = maxf(tiembla, (F.quieto[i][3] as Vector3).distance_to(F.quieto[i - 1][3]))
	for n in ["quieto", "corre", "frena", "mortal"]:
		print("  tela %s: pantalón %.1f cm · pelo %.1f cm · hacia dentro %.1f cm" % [n, maxi.call(n, 0) * 100.0, maxi.call(n, 1) * 100.0, F[n].reduce(func(a, x): return minf(a, x[2]), 0.0) * 100.0])
	var tp := 0.0
	for i in range(180, 240):
		tp = maxf(tp, (F.quieto[i][4] as Vector3).distance_to(F.quieto[i - 1][4]))
	var rod := 0.0
	for i in range(181, 240):      # cuánto cambia de sentido la rodilla de un paso a otro (temblor), no cuánto se mueve
		rod = maxf(rod, absf(F.quieto[i][5] - 2.0 * F.quieto[i - 1][5] + F.quieto[i - 2][5]))
	check("tela: quieto, las rodillas no tiemblan", rod < 0.5, "%.2f° por paso" % rod)
	check("tela: quieto, ni el pantalón ni el pelo tiemblan", tiembla < 0.0012 and tp < 0.0012, "%.2f y %.2f mm por paso" % [tiembla * 1000.0, tp * 1000.0])
	check("tela: corriendo, el pantalón se mueve", maxi.call("corre", 0) > 0.02)
	check("tela: en el mortal el pantalón cede a la gravedad", fase.aire > 20 and maxi.call("mortal", 0) > 0.025, "%d pasos en el aire" % fase.aire)
	check("tela: el pantalón no se mete en la pierna", F.values().all(func(l): return l.all(func(x): return x[2] > -0.014)))
	check("tela: el pelo se mueve al correr y en el mortal", maxi.call("corre", 1) > 0.004 and maxi.call("mortal", 1) > 0.010)

## Comparación: la misma caída hacia atrás antes (posturas a mano) y ahora (captura real), de cerca.
func c_comparar() -> void:
	var cual := "caida_atras"                 # --caida=caida_lado_der: qué caída se filma
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--caida="):
			cual = a.trim_prefix("--caida=")
	var fuerte := cual.begins_with("caida_rueda")
	var empuja := Vector3(0, 0, 1.2) if cual == "caida_atras" else Vector3((4.5 if fuerte else 1.2) * (-1.0 if cual.ends_with("izq") else 1.0), 0, 0)
	var yo := ClipCuerpo.carga(cual)
	var vista := Vector3(1, 0.22, 0.45)
	var previa := ""                          # --previa=ruta de otra versión de la captura, para verlas juntas
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--previa="):
			previa = a.trim_prefix("--previa=")
		if a.begins_with("--malla="):
			caso_malla = a.substr(8)
		if a.begins_with("--vista="):
			var p := a.trim_prefix("--vista=").split_floats(",")
			vista = Vector3(p[0], p[1], p[2])
	var L := [["antes", false, yo], ["ahora", true, yo]]
	if previa == "no":
		L = [L[1]]
	elif previa != "":
		L.insert(1, ["previa", true, ClipCuerpo.lee(previa)])
	var vuelca := ""                          # --huesos=ruta: todos los huesos (con la tela) en cada fotograma, para medir la malla fuera
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--huesos="):
			vuelca = a.trim_prefix("--huesos=")
	if vuelca != "":
		var sk: Skeleton3D = rig.human.skeleton
		var out := FileAccess.open(vuelca, FileAccess.WRITE)
		sk.skeleton_updated.connect(func():
			if player.state != PlayerController.State.CRASH and player.state_time > 1.0: return
			out.store_float(player.caida_t if player.state == PlayerController.State.CRASH else 100.0 + player.state_time)
			var g := sk.global_transform
			for b in sk.get_bone_count():
				var x := g * sk.get_bone_global_pose(b)
				for v in [x.basis.x, x.basis.y, x.basis.z, x.origin]:
					out.store_float(v.x); out.store_float(v.y); out.store_float(v.z))
		var nb := FileAccess.open(vuelca + ".txt", FileAccess.WRITE)
		for b in sk.get_bone_count(): nb.store_line(sk.get_bone_name(b))
	for e in L:
		Caidas.captura = e[1]
		ClipCuerpo._cache[cual] = e[2]
		await pon(Vector3(-150, 0.05, 30))
		await corre("espera", func(_it, _n): pass, 30, Callable(), Callable(), Vector3(1, 0.2, 0.4), func(): return false)
		player.knock(empuja, "prueba")
		await corre("cmp_" + e[0], func(it, _n):
			if player.state == PlayerController.State.GROUND:      # de pie: a seguir corriendo hacia donde mira
				it.move = Vector2(player.facing.x, -player.facing.z).rotated(player.camera_yaw), 250, Callable(), Callable(), vista, func(): return true, 2, 3.6, 200)
	ClipCuerpo._cache[cual] = yo

# ---------------------------------------------------------------- giros en el aire

## Un vuelo con mortal y, si se pide, tirabuzón. `giro(k)` recibe los fotogramas en el aire y devuelve la
## inclinación del GIRO. Devuelve el giro dibujado en cada fotograma.
var vista_vuelo := Vector3.ZERO       # --vista=x,y,z: desde dónde se fotografían los vuelos
func _vuelo(id: String, desde: Vector3, corre: bool, giro := Callable(), otra := -1, previo := "", nombre := "v") -> Dictionary:
	Settings.trick_controls = 5
	await pon(desde)
	moves.clear()
	landings.clear()
	bails = 0
	var r := {"m": [], "t": [], "fin": 0.0, "vy": 0.0}
	f = 0
	var e := {"hecho": -1, "aire": 0, "previo": false}
	guion = func(it: InputIntent, n: int) -> void:
		if corre:
			it.move = Vector2(0, 1)
			it.sprint = true
		var tr: TrickSystem = player.tricks
		var volando: bool = player.state == PlayerController.State.AIR and tr.active and e.hecho >= 0
		if previo != "" and not e.previo and n == 4:
			player._start_skill(previo, 1)
			e.previo = true
		var ya: bool = (player.state == PlayerController.State.SKILL and player.skill.get("linked", false)) if previo != "" and id != "" else n == (45 if corre else 5)
		if e.hecho < 0 and ya:
			e.hecho = n
			if id != "": it.pattern = {"id": id, "ok": true, "kind": "pattern", "side": 1}      # sin id: solo la acrobacia de manos
		if volando:
			e.aire += 1
			if giro.is_valid():
				var x: float = giro.call(e.aire)
				it.twist = x
				it.twist_held = x != 0.0
		if (volando and e.aire == otra) or (otra == -2 and e.hecho >= 0 and n == e.hecho + 5):
			if true:
				it.pattern = {"id": id, "ok": true, "kind": "pattern", "side": 1}
	var fo := 0
	for k in 330:
		await get_tree().physics_frame
		var tr: TrickSystem = player.tricks
		if fotos != "" and (e.hecho >= 0 or "--desde0" in OS.get_cmdline_user_args() and k > 2) and k % 2 == 0:
			cam.global_position = player.global_position + (Vector3(3.9, 1.3, 0.0) if vista_vuelo == Vector3.ZERO else vista_vuelo)
			cam.look_at(player.global_position + Vector3.UP * 1.0)
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [fotos, nombre, fo], 0.85)
			fo += 1
		if e.hecho >= 0 and player.state == PlayerController.State.AIR and tr.active:
			r.m.append(maxf(absf(tr.total_pitch), absf(tr.total_roll)))
			r.t.append(tr.shown_twist())
			r.vy = player.velocity.y
		elif id == "" and k > 20 and player.state == PlayerController.State.GROUND:
			break
		elif r.m.size() > 4 and player.state != PlayerController.State.AIR and (fotos == "" or player.state_time > (0.7 if "--desde0" in OS.get_cmdline_user_args() else 0.25)):
			break
	guion = Callable()
	r["cae"] = String(landings[-1].quality) if not landings.is_empty() else "?"
	r["err"] = float(landings[-1].error) if not landings.is_empty() else 99.0
	r["n"] = r.m.size()
	r["quieto"] = _quieto(r.m)
	r["giro_v"] = _ritmo(r.t)
	r["giro_quieto"] = _quieto(r.t)
	r["vueltas"] = absf(r.t[-1]) / TAU if r.t.size() > 0 else 0.0
	r["mortales"] = r.m[-1] / TAU if r.m.size() > 0 else 0.0
	return r

## Segundos finales del vuelo en que el ángulo ya no cambia (menos de 0,6 rad/s).
func _quieto(a: Array) -> float:
	var k := a.size() - 1
	while k > 0 and absf(float(a[k]) - float(a[k - 1])) * 60.0 < 0.6:
		k -= 1
	return float(a.size() - 1 - k) / 60.0

## [mínima, máxima] velocidad (rad/s) entre que el giro ya arrancó y el último instante antes de acabar.
func _ritmo(a: Array) -> Array:
	var v := []
	for k in range(1, a.size()):
		v.append(absf(float(a[k]) - float(a[k - 1])) * 60.0)
	while not v.is_empty() and v[0] < 0.6:
		v.pop_front()
	while not v.is_empty() and v[-1] < 0.6:
		v.pop_back()
	v = v.slice(4, maxi(v.size() - 2, 4))
	return [v.min(), v.max()] if v.size() > 2 else [0.0, 0.0]

func c_giros() -> void:
	var suelo := Vector3(0, 0.1, 30)
	var toda := func(_k): return 1.0
	var media := func(_k): return 0.6
	var tarde := func(k): return 1.0 if k > 16 else 0.0
	var casos := [
		["atrás parado", "back", suelo, false], ["adelante parado", "front", suelo, false], ["lateral parado", "side", suelo, false],
		["atrás corriendo", "back", suelo, true], ["adelante corriendo", "front", suelo, true], ["webster", "webster", suelo, true],
		["gainer", "gainer", suelo, true], ["chutada", "chutada", suelo, false],
		["rondada + atrás", "back", suelo, false, Callable(), -1, "roundoff"],
		["atrás desde 3 m", "back", Vector3(-65, 3.1, 11.4), false], ["adelante desde 3 m", "front", Vector3(-65, 3.1, 1.0), false],
		["atrás desde 8 m", "back", Vector3(-95, 8.1, 11.4), false],
		["atrás dos veces", "back", suelo, false, Callable(), 6],
		["atrás dos veces, rondada", "back", suelo, false, Callable(), 6, "roundoff"],
		["doble clic parado", "back", suelo, false, Callable(), -2], ["doble clic lateral", "side", suelo, false, Callable(), -2],
		["doble clic adelante", "front", suelo, true, Callable(), -2],
		["TB atrás parado", "back", suelo, false, toda], ["TB atrás, GIRO a medias", "back", suelo, false, media],
		["TB atrás, tarde", "back", suelo, false, tarde], ["TB atrás corriendo", "back", suelo, true, toda],
		["TB adelante", "front", suelo, false, toda], ["TB rondada + atrás", "back", suelo, false, toda, -1, "roundoff"],
		["TB flic + atrás", "back", suelo, false, toda, -1, "bhs"],
		["TB atrás desde 3 m", "back", Vector3(-65, 3.1, 11.4), false, toda],
		["TB soltado pronto", "back", suelo, false, func(k): return 1.0 if k < 9 else 0.0],
		["TB soltado a la vuelta", "back", suelo, false, func(k): return 1.0 if k < 20 else 0.0]]
	var ver := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ver="):
			for x in a.substr(6).split(","):
				ver.append(int(x))
	for i in casos.size():
		if not ver.is_empty() and not i in ver:
			continue
		var c: Array = casos[i]
		var r: Dictionary = await _vuelo(c[1], c[2], c[3], c[4] if c.size() > 4 else Callable(), c[5] if c.size() > 5 else -1, c[6] if c.size() > 6 else "", "g%02d" % i)
		print("GIRO %-26s vuelo %.2f s · mortal %.2f vueltas, parado al final %.2f s · tirabuzón %.2f, parado %.2f s, %.1f–%.1f rad/s · %s %.0f° %s" % [c[0], r.n / 60.0,
			r.mortales, r.quieto, r.vueltas, r.giro_quieto, r.giro_v[0], r.giro_v[1], r.cae, r.err, moves])
		var n := String(c[0])
		check("giros: %s, el mortal gira hasta el suelo y cae de pie" % n, r.n > 20 and r.quieto <= 0.05 and r.cae in ["perfect", "clean"], "%.2f s parado" % r.quieto)
		if n.begins_with("doble clic"):
			check("giros: %s = doble mortal" % n, r.mortales > 1.9, "%.2f vueltas" % r.mortales)
		if n.begins_with("TB"):
			check("giros: %s, el tirabuzón no se para antes del suelo" % n, r.vueltas > 0.9 and r.giro_quieto <= 0.05, "%.2f s" % r.giro_quieto)
			if not n.contains("soltado") and not n.contains("tarde"):
				check("giros: %s, todas las vueltas a la misma velocidad y creíble" % n, r.giro_v[1] <= r.giro_v[0] * 1.15 and r.giro_v[1] < 25.0, "%.1f–%.1f rad/s" % r.giro_v)

## La espalda en los mortales: al preparar y al recibir el tronco se inclina desde la cadera, sin hacer chepa.
## Se mide en los huesos: ángulo entre la pelvis y lo alto de la columna (+ = redondeada hacia delante).
func curva_espalda() -> float:
	var sk: Skeleton3D = rig.human.skeleton
	var a := (sk.get_bone_global_pose(sk.find_bone("pelvis")) * sk.get_bone_global_rest(sk.find_bone("pelvis")).affine_inverse()).basis.orthonormalized()
	var b := (sk.get_bone_global_pose(sk.find_bone("spine_03")) * sk.get_bone_global_rest(sk.find_bone("spine_03")).affine_inverse()).basis.orthonormalized()
	var d := a.inverse() * b
	return rad_to_deg(atan2(d.y.z, d.y.y))

func c_espalda() -> void:
	var suelo := Vector3(0, 0.1, 30)
	var solo_giro := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--giro="):
			solo_giro = a.substr(7)
	for est in [0, 1]:
		for c in [["atrás", "back", false], ["adelante", "front", false], ["lateral", "side", false], ["gainer", "gainer", true], ["webster", "webster", true], ["atrás corriendo", "back", true], ["adelante corriendo", "front", true], ["chutada", "chutada", false], ["doble", "back", false]]:
			Settings.flip_anim_style = est
			if solo_giro != "" and solo_giro != "%d%s" % [est, c[0]]:
				continue
			var m := {"prep": 0.0, "vuelo": 0.0, "cae": 0.0, "v": false, "t": "", "x": INF, "tiron": 0.0, "sk": null, "pies": 0.0, "n": 0, "arco": 0.0, "punta": 0.0, "tijera": 0.0, "rod": 180.0, "tumba": 0.0, "flex": 0.0, "vert": 99.0}
			var mira := func() -> void:
				var x := curva_espalda()
				var aire: bool = player.state == PlayerController.State.AIR and player.tricks.active
				if aire:
					m.v = true
				var k := "vuelo" if aire else ("cae" if m.v else "prep")
				if aire and player.velocity.y < 0.0 and player.time_to_ground() < 0.12:
					k = "cae"
				m[k] = maxf(m[k], x)
				var up: Vector3 = player.tricks.basis * Vector3.UP
				var atras := rad_to_deg(atan2(up.z, up.y))
				if aire:
					m.flex = maxf(m.flex, rad_to_deg(-maxf(float(rig.pose.knee_l.x), float(rig.pose.knee_r.x))))
				if aire and c[1] in ["front", "webster"] and atras > 5.0 and atras < 130.0:      # boca arriba: recogido y con las piernas juntas
					var J: Dictionary = rig.joints
					var ml: Vector3 = J.knee_l.global_position - J.hip_l.global_position
					var mr: Vector3 = J.knee_r.global_position - J.hip_r.global_position
					m.tijera = maxf(m.tijera, rad_to_deg(ml.angle_to(mr)))
					if maxf(float(rig.pose.knee_l.x), float(rig.pose.knee_r.x)) > -0.6 and x < -10.0:      # ya estirado: cuánto va tumbado hacia atrás
						var tro: Vector3 = J.neck.global_position - J.pelvis.global_position
						var fre: Vector3 = -player.global_basis.z
						m.tumba = maxf(m.tumba, rad_to_deg(atan2(-tro.dot(fre), tro.y)))
					if atras > 85.0:
						m.rod = minf(m.rod, rad_to_deg(-maxf(float(rig.pose.knee_l.x), float(rig.pose.knee_r.x))))
				if aire and player.velocity.y < 0.0 and c[1] in ["front", "webster"] and m.arco < -20.0 and m.vert > 90.0:      # primer fotograma ya vertical
					var tr2: Vector3 = rig.joints.neck.global_position - rig.joints.pelvis.global_position
					if atan2(tr2.dot(player.global_basis.z), tr2.y) < 0.14:
						m.vert = x
				if aire and player.velocity.y < 0.0 and atras > 10.0 and atras < 80.0 and x < m.arco:      # saliendo del mortal adelante
					m.arco = x
					m.punta = rad_to_deg(-minf(rig.human._tob.get("l", 0.0), rig.human._tob.get("r", 0.0)))
				if m.x < INF:
					m.tiron = maxf(m.tiron, absf(x - m.x))
				m.x = x
				if m.v and not aire:      # parado, los pies se quedan donde caen
					m.n += 1
					var pp := [rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("foot_l")).origin, rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("foot_r")).origin]
					if m.n == 5:
						m.sk = pp
					elif m.sk != null and m.n < 34:
						for q in 2:
							m.pies = maxf(m.pies, Vector2(pp[q].x - m.sk[q].x, pp[q].z - m.sk[q].z).length())
				m.t += " %.0f" % x
			get_tree().physics_frame.connect(mira)
			await _vuelo(c[1], suelo, c[2], Callable(), -2 if c[0] == "doble" else -1, "", "e%d_%s" % [est, String(c[0]).replace(" ", "_").replace("á", "a")])
			for k in 40:
				await get_tree().physics_frame
			get_tree().physics_frame.disconnect(mira)
			print("ESPALDA est %d %-20s prep %.0f · vuelo %.0f · cae %.0f · tirón %.0f · pies %.2f" % [est, c[0], m.prep, m.vuelo, m.cae, m.tiron, m.pies])
			var nom := "%s%s" % [c[0], ", capturado" if est == 1 else ""]
			check("espalda: %s, larga al preparar y al caer" % nom, m.prep < 8.0 and m.cae < 8.0, "%.0f° y %.0f°" % [m.prep, m.cae])
			if c[1] in ["front", "webster"]:
				check("espalda: %s, sale arqueado sacando pecho y con los pies en punta" % nom, m.arco < -28.0 and m.arco > -50.0 and m.punta > 25.0, "arco %.0f°, pies %.0f°" % [m.arco, m.punta])
				check("espalda: %s, boca arriba sigue agrupado, sin tijera ni tabla" % nom, m.tijera < 30.0 and m.rod > 50.0, "piernas separadas %.0f°, rodillas a %.0f°" % [m.tijera, m.rod])
				check("espalda: %s, al llegar a la vertical el arco ya ha terminado" % nom, m.vert > -14.0 and m.vert < 90.0, "%.0f°" % m.vert)
				check("espalda: %s, se abre erguido, no tumbado" % nom, m.tumba > 5.0 and m.tumba < 48.0, "tronco a %.0f° de la vertical" % m.tumba)
			check("espalda: %s, rodillas bien flexionadas al agruparse" % nom, m.flex > 110.0, "%.0f°" % m.flex)
			check("espalda: %s, sin tirones" % nom, m.tiron < 12.0, "%.0f° en un fotograma" % m.tiron)
			if "--traza" in OS.get_cmdline_user_args():
				print(m.t)
	Settings.flip_anim_style = 0

## Ninguna mano ni antebrazo se mete en las piernas, en ningún mortal ni con ninguna de las animaciones.
const MANOS_MAX := 0.012            # la tela cede algo más de 1 cm al agarrarla
func c_manos() -> void:
	var suelo := Vector3(0, 0.1, 30)
	var alto := Vector3(-95, 8.1, 11.4)
	var toda := func(_k): return 1.0
	var casos := []
	for est in [0, 1]:
		var e := "" if est == 0 else ", capturado"
		casos.append_array([["atrás" + e, "back", suelo, false, Callable(), -1, "", est, false], ["atrás, segunda captura" + e, "back", suelo, false, Callable(), -1, "", est, true],
			["adelante" + e, "front", suelo, false, Callable(), -1, "", est], ["lateral" + e, "side", suelo, false, Callable(), -1, "", est],
			["webster" + e, "webster", suelo, true, Callable(), -1, "", est], ["chutada" + e, "chutada", suelo, false, Callable(), -1, "", est]])
	casos.append_array([["gainer", "gainer", suelo, true], ["atrás corriendo", "back", suelo, true], ["adelante corriendo", "front", suelo, true], ["lateral corriendo", "side", suelo, true],
		["rondada", "", suelo, false, Callable(), -1, "roundoff"], ["flic", "", suelo, false, Callable(), -1, "bhs"], ["rueda", "", suelo, false, Callable(), -1, "cartwheel"],
		["palm", "palm", Vector3(80, 0.1, -1.5), true], ["wall flip", "wall_flip", Vector3(80, 0.1, -1.5), true],
		["rondada + atrás", "back", suelo, false, Callable(), -1, "roundoff"], ["flic + atrás", "back", suelo, false, Callable(), -1, "bhs"],
		["doble atrás", "back", suelo, false, Callable(), -2], ["doble atrás corriendo", "back", suelo, true, Callable(), -2], ["doble adelante", "front", suelo, true, Callable(), -2], ["doble lateral", "side", suelo, false, Callable(), -2],
		["atrás desde 8 m", "back", alto, false], ["adelante desde 8 m", "front", alto, false], ["lateral desde 8 m", "side", alto, false], ["doble desde 8 m", "back", alto, false, Callable(), -2],
		["TB atrás", "back", suelo, false, toda], ["TB a medias", "back", suelo, false, func(_k): return 0.6], ["TB adelante", "front", suelo, false, toda], ["TB lateral", "side", suelo, false, toda],
		["TB soltado", "back", suelo, false, func(k): return 1.0 if k < 14 else 0.0], ["TB en doble", "back", suelo, false, toda, 6], ["TB rondada", "back", suelo, false, toda, -1, "roundoff"]])
	var ver := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ver="):
			for x in a.substr(6).split(","):
				ver.append(int(x))
	var malla := MallaMedida.new(rig.human)
	malla.prepara_brazos(rig.human)
	for i in casos.size():
		if not ver.is_empty() and not i in ver:
			continue
		var c: Array = casos[i]
		Settings.flip_anim_style = c[7] if c.size() > 7 else 0
		rig.fija_captura = (1 if c[8] else 0) if c.size() > 8 else -1
		var peor := {"brazo": [0.0], "antebrazo": [0.0], "mano": [0.0]}
		var salto := {"v": 0.0, "l": Vector3.INF, "r": Vector3.INF}
		var k := {"n": 0, "dentro": 0}
		var suelta := []
		var mira := func() -> void:
			if player.state != PlayerController.State.AIR and player.state != PlayerController.State.SKILL:
				return
			k.n += 1
			if rig.human.brazos.agarre > 0.97 and rig.human.brazos.peso > 0.97 and not rig.human.brazos.captura:
				suelta.append(rig.human.brazos.hueco())
			var m := malla.brazos_en_piernas()
			for x in m:
				if m[x][0] > peor[x][0]:
					peor[x] = m[x] + [k.n]
			if OS.has_environment("TRAZA") and not m.is_empty(): print("D f", k.n, " ", m, " st ", player.state, " z ", player.global_position.z)
			if not m.is_empty() and maxf(m.get("antebrazo", [0.0])[0], m.get("mano", [0.0])[0]) > MANOS_MAX:
				k.dentro += 1
			var sk: Skeleton3D = rig.human.skeleton      # la mano no puede dar tirones al apartarse
			var inv := sk.get_bone_global_pose(sk.find_bone("spine_03")).affine_inverse()
			for l in ["l", "r"]:
				var q := inv * sk.get_bone_global_pose(sk.find_bone("hand_" + l)).origin
				if salto[l] != Vector3.INF: salto.v = maxf(salto.v, q.distance_to(salto[l]))
				salto[l] = q
		get_tree().physics_frame.connect(mira)
		var r: Dictionary = await _vuelo(c[1], c[2], c[3], c[4] if c.size() > 4 else Callable(), c[5] if c.size() > 5 else -1, c[6] if c.size() > 6 else "", "h%02d" % i)
		get_tree().physics_frame.disconnect(mira)
		var t := ""
		for x in peor:
			t += " · %s %.1f cm%s" % [x, peor[x][0] * 100.0, "" if peor[x].size() < 2 else " (%s en %s %.2f, f%d)" % [peor[x][1], peor[x][2], peor[x][3], peor[x][4]]]
		print("MANOS %02d %-24s %d fotogramas, %d dentro%s · mano %.1f cm/f · %s" % [i, c[0], k.n, k.dentro, t, salto.v * 100.0, r.cae])
		if suelta.size() > 6:
			suelta.sort()
			check("manos: %s, agarrado de verdad a las piernas" % c[0], suelta[suelta.size() * 9 / 10] < 0.03, "palma a %.1f cm, %d fotogramas" % [suelta[suelta.size() * 9 / 10] * 100.0, suelta.size()])
		check("manos: %s, las manos no atraviesan las piernas" % c[0], k.n > 15 and maxf(maxf(peor.mano[0], peor.antebrazo[0]), peor.brazo[0]) <= MANOS_MAX)
	Settings.flip_anim_style = 0
	rig.fija_captura = -1

## Salto en carrera: las piernas se cruzan UNA vez (la de atrás pasa delante) y los dos pies llegan por delante del
## cuerpo para recibir. Se mide sobre los pies del atleta, desde que se pulsa SALTO hasta que toca.
func c_salto_carrera() -> void:
	Settings.trick_controls = 5
	caja(Vector3(120, 0.75, 0), Vector3(8, 1.5, 40))
	caja(Vector3(150, 1.5, 0), Vector3(8, 3.0, 40))
	caja(Vector3(180, 0.5, 14), Vector3(8, 1.0, 24))
	caja(Vector3(180, 0.5, -5.2), Vector3(8, 1.0, 8))
	var suelo := Vector3(0, 0.1, 30)
	# [nombre, sitio, carrera, fotograma del salto, mantiene SALTO (cae de pie en vez de rodar), captura del salto trotando]
	var casos := []
	for k in 6:
		casos.append(["esprintando %d" % k, suelo, 1.0, 66 + 4 * k, true, -1])
	casos.append_array([["corriendo y suelta", suelo, 1.0, 70, false, -1], ["trotando, captura A", suelo, 0.7, 60, true, 0], ["trotando, captura B", suelo, 0.7, 60, true, 1],
		["de plataforma a plataforma", Vector3(180, 1.1, 22), 1.0, 157, false, -1], ["desde 1,5 m", Vector3(120, 1.6, -4), 1.0, 122, true, -1], ["desde 3 m", Vector3(150, 3.1, -4), 1.0, 122, true, -1],
		["y rueda", suelo, 1.0, 70, false, -1]])
	var solo_ver := []
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--ver="):
			solo_ver = Array(x.trim_prefix("--ver=").split(",")).map(func(v): return int(v))
	for i in casos.size():
		if solo_ver.size() > 0 and not i in solo_ver:
			continue
		var c: Array = casos[i]
		await pon(c[1])
		rig.fija_salto = c[5]
		var e := {"aire": 0, "lado": 0, "cruces": 0, "l": 0.0, "r": 0.0, "clase": "", "max": 0.0, "salto": 0.0, "traza": ""}
		var ant := {}
		await corre("sc%02d" % i, func(it, k):
				var aire: bool = player.state == PlayerController.State.AIR
				e.aire += 1 if aire else 0
				it.move = Vector2(0, 0.0 if String(c[0]).ends_with("suelta") and e.aire > 6 else c[2])
				it.sprint = c[2] > 0.9
				if k == c[3]: e.salto = player.global_position.z
				it.jump_pressed = k == c[3]
				it.jump_held = k >= c[3] and (c[4] or k < c[3] + 8),
			260, func(): return e.aire > 5 and player.state != PlayerController.State.AIR and player.state_time > 0.35,
			func():
				if player.state != PlayerController.State.AIR or player.air_kind == "dive":
					return
				var fr := ObstacleSensor.flat(player.horizontal_velocity()).normalized()
				var cad: Vector3 = (rig.joints.pelvis as Node3D).global_position
				var l := (pie("l") - cad).dot(fr)
				var r := (pie("r") - cad).dot(fr)
				var lado := 1 if l - r > 0.12 else (-1 if r - l > 0.12 else 0)
				if lado != 0:
					e.cruces += 1 if e.lado != 0 and lado != e.lado else 0
					e.lado = lado
				e.l = l; e.r = r; e.clase = player.air_kind
				for s in ["l", "r"]:
					if ant.has(s): e.max = maxf(e.max, absf((l if s == "l" else r) - float(ant[s])))
				ant.l = l; ant.r = r
				if e.aire % 4 == 1: e.traza += "%.2f/%.2f " % [l, r],
			Vector3(1, 0.12, 0), func(): return e.aire > 0 or f >= int(c[3]) - 4, 2, 4.2, 48)
		rig.fija_salto = -1
		print("SALTO %-28s %s z %.1f %d f · cruces %d · al caer izq %.2f der %.2f m · máx %.2f m/f · %s · %s" % [c[0], e.clase, e.salto, e.aire, e.cruces, e.l, e.r, e.max, moves, e.traza])
		var rueda: bool = c[0] == "y rueda"
		check("salto_carrera: %s" % c[0], e.cruces <= 1 and (rueda or (minf(e.l, e.r) > 0.12 and absf(e.l - e.r) < 0.22)), "%d cruces, pies %.2f y %.2f m por delante" % [e.cruces, e.l, e.r])

## Salto de precisión parado, comparado con el vídeo de referencia: orden de los brazos (atrás, arriba, atrás), rodillas
## arriba a mitad de vuelo, piernas al frente al llegar y pies clavados en la carga y en la recepción.
func c_precision() -> void:
	Settings.trick_controls = 5
	caja(Vector3(130, 0.45, 4), Vector3(4, 0.9, 3)); caja(Vector3(130, 0.45, 0.0), Vector3(4, 0.9, 0.6))
	caja(Vector3(140, 0.75, 4), Vector3(4, 1.5, 3)); caja(Vector3(140, 0.2, -0.2), Vector3(4, 0.4, 1.4))
	for c in [["en llano", Vector3(0, 0.1, 30)], ["de muro a muro", Vector3(130, 1.0, 2.75)], ["a un muro más bajo", Vector3(140, 1.6, 2.75)]]:
		await pon(c[1])
		var i0: int = [0.0, 130.0, 140.0].find((c[1] as Vector3).x)
		var e := {"n": 0, "brazo": [], "rod": 0.0, "pies": 0.0, "desl_c": 0.0, "desl_r": 0.0, "salto": 0, "aire": 0, "cae": 0, "hund": 0.0, "flota": 0.0, "t": ""}
		var ant := {}
		await corre("pr%d" % i0, func(it, k):
				it.move = Vector2(0, 1.0 if k >= 8 and k < 24 and e.aire == 0 else 0.0)
				it.jump_pressed = k == 9
				it.jump_held = k >= 9 and k < 16,
			200, func(): return e.cae > 60,
			func():
				if f < 9: return
				e.n += 1
				var fr := ObstacleSensor.flat(player.facing).normalized()
				var hom: Vector3 = ((rig.joints.shoulder_l as Node3D).global_position + (rig.joints.shoulder_r as Node3D).global_position) * 0.5
				var man: Vector3 = (mano("l") + mano("r")) * 0.5 - hom
				var br := rad_to_deg(atan2(man.dot(fr), -man.y))          # 0 abajo, + delante, ±180 arriba
				var cad: Vector3 = (rig.joints.pelvis as Node3D).global_position
				var pp: Vector3 = (pie("l") + pie("r")) * 0.5
				var fase := "carga" if player.jump_load > 0.0 else ("aire" if en(S.AIR) else ("cae" if e.aire > 0 else ""))
				if fase == "aire": e.aire += 1
				if fase == "cae": e.cae += 1
				if fase == "": return
				if fase == "carga":
					e.salto += 1; e["atras"] = minf(e.get("atras", 0.0), br)
				if fase == "aire":
					e["arriba"] = maxf(e.get("arriba", -99.0), br) if e.aire < 8 else e.arriba
					e.rod = maxf(e.rod, rad_to_deg(-(rig.pose.knee_l as Vector3).x))
					e.pies = (pp - cad).dot(fr); e["llega"] = br
				if ant.has(fase):
					var m: float = ObstacleSensor.flat(pp - (ant[fase] as Vector3)).length()
					if fase == "carga" and e.salto > 3: e.desl_c = maxf(e.desl_c, m)
					if fase == "cae" and e.cae > 1: e.desl_r += m
				ant[fase] = pp
				if (e.n % 3) == 0: e.t += "%s br%.0f rod%.0f pie%.2f y%.2f | " % [fase.left(1), br, rad_to_deg(-(rig.pose.knee_l as Vector3).x), (pp - cad).dot(fr), pp.y - player.global_position.y],
			vista_vuelo if vista_vuelo != Vector3.ZERO else Vector3(1, 0.1, 0), func(): return f >= 8, 2, 3.9, 56)
		print("PRECISION %-20s carga %d f aire %d f · brazos atrás %.0f° arriba %.0f° al llegar %.0f° · rodilla %.0f° · pies %.2f m delante · desliza carga %.3f/f recepción %.3f · impacto %.1f %s %s\n   %s" % [c[0], e.salto, e.aire,
			e.get("atras", 0.0), e.get("arriba", 0.0), e.get("llega", 0.0), e.rod, e.pies, e.desl_c, e.desl_r, float(player.last_landing.get("impact", 0.0)), player.land_quality, moves, e.t])
		check("precision: %s" % c[0], e.get("atras", 0.0) < -60 and e.get("arriba", 0.0) > 100 and e.get("llega", 0.0) < 0 and e.rod > 85 and e.pies > 0.25 and e.desl_r < 0.12 and moves.has("Precision Jump"),
			"brazos %.0f°, %.0f° y %.0f°, rodilla %.0f°, pies %.2f m delante, deslizan %.2f m" % [e.get("atras", 0.0), e.get("arriba", 0.0), e.get("llega", 0.0), e.rod, e.pies, e.desl_r])

## Voltereta de hombro: el cuerpo entra en diagonal, apoya manos, hombro derecho, espalda y cadera izquierda, y la cabeza
## no carga nunca. Se mide sobre la malla la altura de cada parte en cada paso de la voltereta.
func c_hombro() -> void:
	Settings.trick_controls = 5
	caja(Vector3(150, 1.5, 0), Vector3(8, 3.0, 40))
	for c in [["tras salto en carrera", Vector3(0, 0.1, 30), 70], ["corriendo desde 3 m", Vector3(150, 3.1, -4), 122], ["corriendo por el suelo", Vector3(0, 0.1, 30), -70]]:
		await pon(c[1])
		var e := {"n": 0, "cab": 9.0, "hd": 9.0, "hi": 9.0, "t": "", "gira": 0.0, "aire": 0}
		var B := func(b: String) -> Vector3: return (rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone(b))).origin
		await corre("ho%d" % [70, 122, -70].find(c[2]), func(it, k):
				e.aire += 1 if en(S.AIR) else 0
				it.move = Vector2(0, 1); it.sprint = true
				it.jump_pressed = k == c[2]
				it.jump_held = c[2] > 0 and k >= c[2] and k < c[2] + 8
				it.action_pressed = k == -int(c[2]),
			260, func(): return e.n > 5 and not en(S.ROLL) and player.state_time > 0.4,
			func():
				if not en(S.ROLL): return
				e.n += 1
				var hd: Vector3 = B.call("upperarm_r")
				var hi: Vector3 = B.call("upperarm_l")
				var cab: Vector3 = B.call("Head")
				var cor: Vector3 = cab + (cab - (B.call("neck_01") as Vector3)).normalized() * 0.17
				var suelo := 0.0
				var ca := minf(cab.y - 0.09, cor.y) - suelo
				e.cab = minf(e.cab, ca); e.hd = minf(e.hd, hd.y); e.hi = minf(e.hi, hi.y)
				if minf(hd.y, hi.y) < 0.3 and not e.has("d"): e["d"] = hi.y - hd.y
				if e.n % 3 == 1: e.t += "[%d cab %.2f hd %.2f hi %.2f cd %.2f ci %.2f] " % [e.n, ca, hd.y, hi.y, (B.call("thigh_r") as Vector3).y, (B.call("thigh_l") as Vector3).y],
			vista_vuelo, func(): return e.n > 0 or (e.aire > (28 if vista_vuelo == Vector3.ZERO else 4)), 2, 3.8, 60)
		print("HOMBRO %-24s %d f · cabeza mín %.2f · hombro der %.2f izq %.2f m · %s\n   %s" % [c[0], e.n, e.cab, e.hd, e.hi, moves, e.t])
		check("hombro: %s" % c[0], e.n > 10 and e.cab > 0.0 and e.get("d", 0.0) > 0.12, "cabeza a %.2f m del suelo; al apoyar, el hombro derecho va %.2f m más bajo que el otro" % [e.cab, e.get("d", 0.0)])

## Hombro con el brazo en cada altura: la carne y la manga giran alrededor de la articulación sin estrangularse. Se mide
## cuánto se acercan a ella los puntos del hombro respecto al reposo (1 = igual; por debajo de 0.6 se ve pellizcado).
func c_brazos() -> void:
	await pon(Vector3(0, 0.1, 30))
	await frames(20)
	rig.process_mode = Node.PROCESS_MODE_DISABLED
	var sk: Skeleton3D = rig.human.skeleton
	var mm := MallaMedida.new(rig.human, 6000, true)
	var cerca := {}
	var ju := {"l": sk.get_bone_global_rest(sk.find_bone("upperarm_l")).origin, "r": sk.get_bone_global_rest(sk.find_bone("upperarm_r")).origin}
	for pz in ["piel", "camiseta"]:
		for hu in mm.piezas[pz]:
			var v := Vector3.ZERO
			for e in hu: v += sk.get_bone_global_rest(e[0]) * (e[1] as Vector3) * float(e[2])
			for l in ju:
				var d: float = v.distance_to(ju[l])
				if d < 0.13: cerca.get_or_add(pz + l, []).append([hu, d])
	var g := sk.global_basis.get_scale().x
	for c in [["abajo", 0.1, 0.15], ["delante", 1.5, 0.15], ["cruz", 0.1, 1.5], ["alto", 2.4, 0.3], ["arriba", 3.0, 0.15], ["abierto", 2.4, 0.8], ["atras", -1.2, 0.2]]:
		for k in 30:
			await get_tree().process_frame
			rig.joints.shoulder_l.rotation = Vector3(c[1], 0, -c[2])
			rig.joints.shoulder_r.rotation = Vector3(c[1], 0, c[2])
			rig.joints.elbow_l.rotation = Vector3(0.5, 0, 0)
			rig.joints.elbow_r.rotation = Vector3(0.5, 0, 0)
			rig.human.sync()
		var peor := 9.0
		var t := ""
		for k in cerca:
			var j := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_" + String(k).right(1)))).origin
			var r := []
			for e in cerca[k]:
				var q := Vector3.ZERO
				for x in e[0]: q += (sk.global_transform * sk.get_bone_global_pose(x[0]) * (x[1] as Vector3)) * float(x[2])
				r.append(q.distance_to(j) / g / float(e[1]))
			r.sort()
			var m: float = r[r.size() / 20]
			peor = minf(peor, m)
			t += "%s %.2f  " % [k, m]
		var qc := (sk.get_bone_global_pose(sk.find_bone("clavicle_l")).basis * sk.get_bone_global_rest(sk.find_bone("clavicle_l")).basis.inverse()).get_rotation_quaternion()
		var qu := (sk.get_bone_global_pose(sk.find_bone("upperarm_l")).basis * sk.get_bone_global_rest(sk.find_bone("upperarm_l")).basis.inverse()).get_rotation_quaternion()
		var re := qc.inverse() * qu
		if re.w < 0.0: re = -re
		t += "giro %.0f° eje x %.2f" % [rad_to_deg(2.0 * acos(re.w)), Vector3(re.x, re.y, re.z).normalized().x]
		check("brazos: hombro con el brazo %s" % c[0], peor > 0.6, t)
		if fotos != "":
			var n := 0
			for v in [Vector3(0, 0.35, 1), Vector3(0.8, 0.5, 0.6), Vector3(0, 0.25, -1), Vector3(0, 1, 0.35)]:
				var o := player.global_position + Vector3.UP * 1.4
				cam.global_position = o + v.normalized() * 1.9
				cam.look_at(o)
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				get_viewport().get_texture().get_image().save_jpg("%s/br_%s_%d.jpg" % [fotos, c[0], n], 0.88)
				n += 1
	rig.process_mode = Node.PROCESS_MODE_INHERIT

## Dive roll sin botón: sale al caer de un salto a la carrera o de un desnivel; no si se pide otra cosa.
## La otra rodada: de cabeza (se pide). Sube en arco, pasa por encima de lo bajo y rueda por la espalda; a un muro más
## alto le pone las manos (kong).
func c_rodadas() -> void:
	Settings.trick_controls = 5
	caja(Vector3(120, 0.3, 20), Vector3(5, 0.6, 0.6))
	caja(Vector3(150, 0.45, 20), Vector3(5, 0.9, 0.5))
	caja(Vector3(180, 0.55, 20), Vector3(5, 1.1, 0.6))
	for c in [["en llano", Vector3(0, 0.1, 30), 22.0, "Dive Roll"], ["sobre un bloque de 0,6 m", Vector3(120, 0.1, 30), 22.7, "Dive Roll"],
			["sobre un muro de 0,9 m", Vector3(150, 0.1, 30), 23.3, "Dive Roll"], ["muro de 1,1 m: kong", Vector3(180, 0.1, 30), 22.8, "Dive Kong"]]:
		if OS.has_environment("TRAZA") and c[3] != "Dive Kong":
			continue
		await pon(c[1])
		var e := {"pide": false, "y0": 0.0, "sube": 0.0, "t_sube": 0, "baja": 0, "cabeza": 0.0, "z": 0.0}
		var n := await corre("rod_%d" % int(c[1].x), func(it, _k):
				it.move = Vector2(0, 1); it.sprint = true
				if not e.pide and player.global_position.z < c[2]:
					it.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
					e.pide = true; e.y0 = player.global_position.y
				if player.state == PlayerController.State.AIR and player.air_kind == "dive":
					e.sube = maxf(e.sube, player.global_position.y - e.y0)
					# desde que deja atrás el impulso hasta que las manos buscan el suelo, las piernas van estiradas
					if player.tricks.air_time > 0.22 and player.time_to_ground() > 0.2:
						var hs: Skeleton3D = rig.human.skeleton
						for l in ["l", "r"]:
							var q := func(b: String) -> Vector3: return (hs.global_transform * hs.get_bone_global_pose(hs.find_bone(b + l))).origin
							e["rod"] = maxf(float(e.get("rod", 0.0)), rad_to_deg((q.call("calf_") - q.call("thigh_")).angle_to(q.call("foot_") - q.call("calf_"))))
					if player.velocity.y > 0.0: e.t_sube += 1
					else: e.baja += 1
				if c[3] == "Dive Kong" and e.pide and player.global_position.z < 23.0:
					var km: Skeleton3D = rig.human.skeleton
					var o := func(b: String) -> Vector3: return (km.global_transform * km.get_bone_global_pose(km.find_bone(b))).origin
					var m: Vector3 = (o.call("hand_l") + o.call("hand_r")) * 0.5
					var h: Vector3 = (o.call("upperarm_l") + o.call("upperarm_r")) * 0.5
					var toca: bool = maxf(o.call("hand_l").y, o.call("hand_r").y) < 1.1 + 0.16 and m.z < 20.40           # la palma ya pisa la tapa (el hueso es la muñeca)
					if toca and not e.has("toca"):
						e["toca"] = h.z - 20.3                       # pecho por detrás del borde al apoyar
					e["n_toca"] = int(e.get("n_toca", 0)) + int(toca)
					if OS.has_environment("TRAZA"):
						print("K %s t%.2f s%.2f  mano z%.2f y%.2f  hombro z%.2f y%.2f  cadera y%.2f %s" % [player.state, player.state_time, player.vault_progress(), m.z - 20.3, m.y - 1.1, h.z - 20.3, h.y - 1.1, o.call("pelvis").y, toca])
				if player.state == PlayerController.State.VAULT:
					var sk: Skeleton3D = rig.human.skeleton
					var cad: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin.y
					if e.has("cad"):
						e["tiron"] = maxf(float(e.get("tiron", 0.0)), absf(cad - float(e.cad)))
					e["cad"] = cad
				if player.state == PlayerController.State.ROLL and player.state_time < 0.05:
					e.cabeza = player.roll_pitch0; e.z = player.global_position.z,
			260, func(): return e.pide and player.state == PlayerController.State.GROUND and player.state_time > 0.35 and moves.size() > 0,
			Callable(), Vector3(1, 0.12, 0), func(): return e.pide, 3, 5.2, 36)
		check("rodadas: de cabeza %s" % c[0], moves.has("Dive") and moves.has(c[3]) and bails == 0 and n < 259, "%s · sube %.2f m en %d f, baja %d f" % [moves, e.sube, e.t_sube, e.baja])
		check("rodadas: %s, sube en arco antes de caer" % c[0], e.sube > 0.6 and e.t_sube >= 12, "%.2f m" % e.sube)
		if c[3] == "Dive Kong":
			check("rodadas: %s, las manos apoyan antes de que el pecho llegue al muro" % c[0], float(e.get("toca", -1.0)) > 0.15, "hombros a %.2f m del borde, %d f apoyadas" % [float(e.get("toca", -1.0)), int(e.get("n_toca", 0))])
			check("rodadas: %s, la cadera pasa sin tirones" % c[0], float(e.get("tiron", 1.0)) < 0.085, "%.3f m en un fotograma" % float(e.get("tiron", 1.0)))
		if c[3] == "Dive Roll":
			check("rodadas: %s, piernas estiradas en el vuelo" % c[0], float(e.get("rod", 180.0)) < 15.0, "rodilla doblada %.0f° como mucho" % float(e.get("rod", 180.0)))
			check("rodadas: %s, entra con las manos y la espalda" % c[0], e.cabeza > 1.2 and (c[1].x < 1.0 or e.z < 19.4), "%.0f°, z %.1f" % [rad_to_deg(e.cabeza), e.z])

## Kong normal (SALTO corriendo hacia el muro) y kong que llega de cabeza: apoyo ancho, rodillas entre los brazos y brazos atrás tras empujar.
func c_kong() -> void:
	Settings.trick_controls = 5
	for i in 6:
		caja(Vector3(120 + i * 12, [0.5, 0.55, 0.65][i % 3], 20), Vector3(5, [1.0, 1.1, 1.3][i % 3], 0.6))
	caja(Vector3(187.5, 0.5, 19.55), Vector3(5, 1.0, 1.5))
	caja(Vector3(194, 0.5, 19.3), Vector3(5, 1.0, 2.0))
	for c in [["normal, caja larga de 1,5 m", 187.5, 1.0, false], ["doble, caja de 2 m", 194.0, 1.0, false], ["normal, muro de 1 m", 120.0, 1.0, false], ["normal, muro de 1,1 m", 132.0, 1.1, false], ["de cabeza, muro de 1,1 m", 168.0, 1.1, true], ["de cabeza, muro de 1,3 m", 180.0, 1.3, true]]:
		for vista in (["lado", "frente"] if fotos != "" else ["lado"]):
			await pon(Vector3(c[1], 0.1, 30))
			var e := {"n": 0, "lado": 9.0, "dentro": 0.0}
			var n := await corre("kong_%d_%s" % [int(c[1]), vista], func(it, _k):
					it.move = Vector2(0, 1); it.sprint = true
					if not e.has("pide") and player.global_position.z < (22.8 if c[3] else 21.9):
						e["pide"] = true
						if c[3]: it.pattern = {"id": "dive", "ok": true, "kind": "pattern", "side": 1, "name": "DIVE"}
						else: it.pattern = {"id": "double_kong" if c[0].begins_with("doble") else "kong", "ok": true, "kind": "parkour", "side": 1, "name": "KONG"}
					if player.state != S.VAULT: return
					e.n += 1
					var sk: Skeleton3D = rig.human.skeleton
					var o := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin
					var ml: Vector3 = o.call("hand_l"); var mr: Vector3 = o.call("hand_r")
					var cad: Vector3 = o.call("pelvis")
					# las dos manos a la misma distancia de su hombro: los brazos no se van hacia un lado
					e["desvio"] = maxf(float(e.get("desvio", 0.0)), absf((ml.x + mr.x) - (o.call("upperarm_l").x + o.call("upperarm_r").x)) * 0.5 if player.vault_progress() > 0.1 or c[3] else 0.0)
					# lanzándose: las dos manos a la misma altura · tras soltar: el pecho arriba, no de cabeza
					if player.state_time > 0.08:
						e["altura"] = maxf(float(e.get("altura", 0.0)), absf(ml.y - mr.y))
					# tras soltar, la cadera hace un solo arco: no baja para volver a subir
					if rig._kong_suelta() >= 0.0 and player.vault_progress() > rig._kong_suelta() - 0.1:
						e["bajo"] = minf(float(e.get("bajo", 99.0)), cad.y)
						e["bote"] = maxf(float(e.get("bote", 0.0)), minf(float(e.get("alto", cad.y)) - float(e.bajo), cad.y - float(e.bajo)))
						if cad.y > float(e.get("alto", -99.0)):
							e["alto"] = cad.y
							e["bajo"] = cad.y
					if int(e.get("atras", 0)) > 4:
						var tr: Vector3 = (o.call("upperarm_l") + o.call("upperarm_r")) * 0.5 - cad
						e["tronco"] = maxf(float(e.get("tronco", 0.0)), rad_to_deg(tr.angle_to(Vector3.UP)))
					# aire entre las piernas y la tapa mientras cruzan el muro
					var fin: float = 20.3 - (0.6 if c[1] < 185.0 else (1.5 if c[1] < 190.0 else 2.0))
					for b in ["calf_l", "calf_r", "foot_l", "foot_r"]:
						var q: Vector3 = o.call(b)
						if q.z < 20.3 and q.z > fin:
							var k: String = "aire_" + b.left(4)
							e[k] = minf(float(e.get(k, 9.0)), q.y - c[2])
					if maxf(ml.y, mr.y) < c[2] + 0.24 and maxf(ml.z, mr.z) < 20.4 and minf(ml.z, mr.z) > (18.2 if c[1] > 185.0 else 19.0):
						e["toca"] = int(e.get("toca", 0)) + 1
						# rodillas entre las manos mientras apoya
						for b in ["calf_l", "calf_r"]:
							e["cerca"] = minf(e.get("cerca", 9.0), absf(o.call(b).z - (ml.z + mr.z) * 0.5))
							if absf(o.call(b).z - (ml.z + mr.z) * 0.5) < 0.5: e.dentro = maxf(e.dentro, absf(o.call(b).x - (ml.x + mr.x) * 0.5) / maxf(absf(ml.x - mr.x) * 0.5, 0.01))
						e.erase("delante")
						# las manos no se arrastran por la tapa: cuánto avanzan mientras siguen a ras (el doble kong apoya dos veces)
						if player.vault.kind != "Double Kong" and int(e.toca) > 3:      # los 3 primeros fotogramas aún llega al borde
							var zm := (ml.z + mr.z) * 0.5
							if maxf(ml.y, mr.y) < c[2] + 0.1:
								e["z_max"] = maxf(float(e.get("z_max", zm)), zm); e["arrastra"] = maxf(float(e.get("arrastra", 0.0)), float(e.z_max) - zm)
						e["ancho"] = maxf(float(e.get("ancho", 0.0)), absf(ml.x - mr.x))
					elif e.has("toca"):
						# brazos por detrás de los hombros con las rodillas altas
						var h: Vector3 = (o.call("upperarm_l") + o.call("upperarm_r")) * 0.5
						var rod: float = (o.call("calf_l").y + o.call("calf_r").y) * 0.5
						e["delante"] = maxf(float(e.get("delante", 0.0)), h.z - (ml.z + mr.z) * 0.5)
						if (ml.z + mr.z) * 0.5 > h.z + 0.35 and rod > cad.y - 0.3:
							e["atras"] = int(e.get("atras", 0)) + 1
					if OS.has_environment("TRAZA"):
						var pec: Vector3 = (o.call("upperarm_l") + o.call("upperarm_r")) * 0.5
						var inc := rad_to_deg((pec - cad).normalized().angle_to(Vector3.UP))
						print("L %s s%.2f manos y izq %.2f der %.2f dif %.2f | tronco %.0f grados | giro %.2f | hombros %.2f %.2f" % [player.vault.kind, player.vault_progress(), ml.y - c[2], mr.y - c[2], ml.y - mr.y, inc, (rig.joints["shoulder_l"] as Node3D).rotation.x - (rig.joints["shoulder_r"] as Node3D).rotation.x, (rig.joints["shoulder_l"] as Node3D).rotation.x, (rig.joints["shoulder_r"] as Node3D).rotation.x])
						print("G w%.2f " % float(rig.contact_w.get("hl", 0.0)), "%s s%.2f mano z%.2f y%.2f sep%.2f cadera z%.2f y%.2f rodilla y%.2f pie y%.2f" % [player.vault.kind, player.vault_progress(), (ml.z + mr.z) * 0.5 - 20.3, (ml.y + mr.y) * 0.5 - c[2], absf(ml.x - mr.x), cad.z - 20.3, cad.y - c[2], (o.call("calf_l").y + o.call("calf_r").y) * 0.5 - c[2], minf(o.call("foot_l").y, o.call("foot_r").y) - c[2]]),
				260, func(): return e.has("pide") and e.n > 5 and player.state == S.GROUND and player.state_time > 0.3,
				Callable(), Vector3(1, 0.12, 0) if vista == "lado" else Vector3(0.0, 0.1, -1), func(): return e.has("pide"), 3, 4.2, 30)
			if vista == "frente": continue
			check("kong: %s, sale y pasa" % c[0], e.n > 5 and bails == 0 and n < 259 and player.global_position.z < (18.0 if c[1] > 185.0 else 19.0), str(moves))
			check("kong: %s, manos anchas y rodillas entre los brazos" % c[0], float(e.get("ancho", 0.0)) > 0.4 and e.dentro < 1.0 and float(e.get("cerca", 9.0)) < 0.5, "manos a %.2f m, rodilla al %.0f%%, a %.2f m de las manos" % [float(e.get("ancho", 0.0)), e.dentro * 100.0, float(e.get("cerca", 9.0))])
			check("kong: %s, las piernas pasan con aire sobre el muro" % c[0], float(e.get("aire_calf", 0.0)) > (0.1 if c[0].begins_with("doble") else 0.17) and float(e.get("aire_foot", 0.0)) > 0.14, "rodillas a %.2f m, tobillos a %.2f m" % [float(e.get("aire_calf", 9.0)), float(e.get("aire_foot", 9.0))])
			check("kong: %s, los brazos bajan rectos, cada uno por su lado" % c[0], float(e.get("desvio", 9.0)) < 0.06, "se van %.2f m a un lado" % float(e.get("desvio", 9.0)))
			check("kong: %s, los dos brazos a la misma altura" % c[0], float(e.get("altura", 9.0)) < 0.1, "diferencia %.2f m" % float(e.get("altura", 9.0)))
			check("kong: %s, tras empujar vuela en un solo arco" % c[0], float(e.get("bote", 9.0)) < 0.05, "bote de %.2f m" % float(e.get("bote", 9.0)))
			check("kong: %s, tras empujar el pecho se levanta" % c[0], float(e.get("tronco", 99.0)) < 65.0, "tronco a %.0f grados" % float(e.get("tronco", 99.0)))
			check("kong: %s, las manos no resbalan" % c[0], float(e.get("arrastra", 0.0)) < 0.2, "%.2f m" % float(e.get("arrastra", 0.0)))
			check("kong: %s, tras empujar los brazos van atrás con las rodillas altas" % c[0], int(e.get("atras", 0)) >= 6 and float(e.get("delante", 9.0)) < 0.15, "%d f, manos por delante %.2f m" % [int(e.get("atras", 0)), float(e.get("delante", 9.0))])

## Kong con mortal atrás: el giro empieza con el empuje de las manos; encima del cajón ya va tumbado boca arriba y
## agrupado, nada más pasar el borde está cabeza abajo y llega de pie.
## Brazo de la malla: [codo hacia fuera, arriba y atrás respecto a la línea hombro-muñeca (m), flexión (°), torsión propia del
## húmero y del antebrazo (°): cuánto se aparta el eje de la bisagra del codo del plano real en que está doblado]
func brazo_mide(sd: String) -> Array:
	var sk: Skeleton3D = rig.human.skeleton
	var gl := func(b: String) -> Transform3D: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
	var u: Transform3D = gl.call("upperarm_" + sd); var l: Transform3D = gl.call("lowerarm_" + sd); var h: Transform3D = gl.call("hand_" + sd)
	var ej := (h.origin - u.origin).normalized()
	var d := (l.origin - u.origin) - ej * (l.origin - u.origin).dot(ej)
	var lado := player.facing.cross(Vector3.UP).normalized() * (1.0 if sd == "r" else -1.0)
	var a := (l.origin - u.origin).normalized()
	var b := (h.origin - l.origin).normalized()
	var n := a.cross(b).normalized()
	# el eje de la bisagra, medido en reposo con el mismo criterio
	var ru := sk.get_bone_global_rest(sk.find_bone("upperarm_" + sd)); var rl := sk.get_bone_global_rest(sk.find_bone("lowerarm_" + sd)); var rh := sk.get_bone_global_rest(sk.find_bone("hand_" + sd))
	var rn := (rl.origin - ru.origin).cross(rh.origin - rl.origin).normalized()
	var nu := (u.basis.orthonormalized() * (ru.basis.orthonormalized().inverse() * rn)).normalized()
	var nl := (l.basis.orthonormalized() * (rl.basis.orthonormalized().inverse() * rn)).normalized()
	return [d.dot(lado), d.y, d.dot(-player.facing), rad_to_deg(a.angle_to(b)), rad_to_deg(nu.signed_angle_to(n, a)), rad_to_deg(nl.signed_angle_to(n, b))]

## Lo que se ve, no el esqueleto: ni manos, ni zapatillas, ni pantalón se meten en el muro en ningún kong, y las dos palmas
## apoyan planas a la altura de la tapa.
func c_kong_malla() -> void:
	Settings.trick_controls = 5
	caja(Vector3(120, 0.5, 20), Vector3(5, 1.0, 0.6))
	caja(Vector3(132, 0.55, 20), Vector3(5, 1.1, 0.6))
	caja(Vector3(144, 0.65, 20), Vector3(5, 1.3, 0.6))
	caja(Vector3(-60, 0.6, 19.8), Vector3(5, 1.2, 1.0))
	caja(Vector3(187.5, 0.5, 19.55), Vector3(5, 1.0, 1.5))
	caja(Vector3(194, 0.5, 19.3), Vector3(5, 1.0, 2.0))
	var todo := MallaMedida.new(rig.human, 100000)
	var grupos := {}                     # nombre -> [[huesos...]]
	for pz in ["piel", "zapatilla", "pantalon"]:
		var k := 0
		for hu in todo.piezas.get(pz, []):
			k += 1
			var b := ""
			var w := 0.0
			for h in hu:
				if h[2] > w:
					w = h[2]
					b = todo.sk.get_bone_name(h[0])
			var n := ""
			if pz == "piel":
				if (b.begins_with("hand") or b.contains("_0")) and not b.begins_with("neck") and not b.begins_with("spine"):
					n = "mano_" + b.right(1)
			else:
				n = ("pie_" if pz == "zapatilla" else "pierna_") + ("l" if b.contains("_l") else "r")
			if n != "" and k % (2 if pz == "piel" else 9) == 0:
				if not grupos.has(n): grupos[n] = []
				grupos[n].append(hu)
	todo.piezas = grupos
	# [nombre, x, alto, z de detrás, qué pide]
	for c in [["muro de 1 m", 120.0, 1.0, 19.7, "kong"], ["muro de 1,1 m", 132.0, 1.1, 19.7, "kong"], ["muro de 1,3 m", 144.0, 1.3, 19.7, "kong"], ["caja de 1,5 m", 187.5, 1.0, 18.8, "kong"],
			["doble", 194.0, 1.0, 18.3, "double_kong"], ["de cabeza", 120.0, 1.0, 19.7, "dive"], ["mortal, 1 m", 120.0, 1.0, 19.7, "mortal"], ["mortal, 1,2 m", -60.0, 1.2, 19.3, "mortal"],
			["mortal en el apoyo", 120.0, 1.0, 19.7, "tarde"]]:
		if caso_malla != "" and caso_malla != c[4] + str(int(c[1])): continue
		await pon(Vector3(c[1], 0.1, 30))
		var e := {"n": 0, "peor": {}, "palma": [9.0, -9.0], "apoyo": 0, "llano": 0.0}
		await corre("km_%s_%d" % [c[4], int(c[1])], func(it, _k):
				it.move = Vector2(0, 1); it.sprint = true
				if not e.has("pide") and player.global_position.z < (22.8 if c[4] == "dive" else 21.9):
					e["pide"] = true
					if c[4] == "mortal": it.flip_press = -2
					else: it.pattern = {"id": "kong" if c[4] == "tarde" else c[4], "ok": true, "kind": "pattern" if c[4] == "dive" else "parkour", "side": 1, "name": "KONG"}
				elif c[4] == "tarde" and not e.has("pide2") and player.state == S.VAULT and player.vault_progress() > 0.12:
					e["pide2"] = true
					it.flip_press = -2
				elif c[4] == "mortal" or c[4] == "tarde": it.flip_press = 99
				if not e.has("pide") or absf(player.global_position.z - 20.0) > 3.0: return
				e.n += 1
				var linea := ""
				for g in grupos:
					var hondo := 0.0
					var bajo := 9.0
					for q in todo.puntos(g):
						if q.z < 20.3 and q.z > c[3]:
							bajo = minf(bajo, q.y - c[2])
							hondo = maxf(hondo, minf(c[2] - q.y, minf(20.3 - q.z, q.z - float(c[3]))))
					if hondo > float((e.peor as Dictionary).get(g, [0.0])[0]):
						e.peor[g] = [hondo, player.vault_progress() if player.state == S.VAULT else 9.0, e.n]
					if not g.begins_with("mano"): e["aire"] = minf(float(e.get("aire", 9.0)), bajo)
					linea += " %s %.0f/%.0f" % [g, hondo * 1000.0, minf(bajo, 0.999) * 1000.0]
				# manos de verdad en la tapa: en el doble, dos apoyos separados
				if player.state == S.VAULT:
					var hs: Skeleton3D = rig.human.skeleton
					var baja := -9.0
					for hb in ["hand_l", "hand_r"]: baja = maxf(baja, (hs.global_transform * hs.get_bone_global_pose(hs.find_bone(hb))).origin.y - c[2])
					if baja < 0.11 and baja > 0.05:
						if e.n - int(e.get("ult_apoyo", -9)) > 4: e["apoyos"] = int(e.get("apoyos", 0)) + 1
						e["ult_apoyo"] = e.n
						e["f_apoyo"] = int(e.get("f_apoyo", 0)) + 1
				# los dos brazos, en espejo: el codo no salta de lado ni se retuerce mientras apoya
				if player.state == S.VAULT and float(rig.contact_w.get("hl", 0.0)) > 0.45:
					var gl := brazo_mide("l"); var gr := brazo_mide("r")
					e["espejo"] = maxf(float(e.get("espejo", 0.0)), maxf(absf(gl[0] - gr[0]), absf(gl[2] - gr[2])))
					e["dentro"] = minf(float(e.get("dentro", 9.0)), minf(gl[0], gr[0]))
					e["dobla"] = maxf(float(e.get("dobla", 0.0)), maxf(gl[3], gr[3]))
					e["tuerce"] = maxf(float(e.get("tuerce", 0.0)), maxf(maxf(absf(gl[4]), absf(gr[4])), maxf(absf(gl[5]), absf(gr[5]))))
					if e.has("codo") and int(e.codo[2]) == e.n - 1: e["salto"] = maxf(float(e.get("salto", 0.0)), maxf(Vector2(gl[0] - e.codo[0].x, gl[2] - e.codo[0].y).length(), Vector2(gr[0] - e.codo[1].x, gr[2] - e.codo[1].y).length()))
					e["codo"] = [Vector2(gl[0], gl[2]), Vector2(gr[0], gr[2]), e.n]
				if OS.has_environment("TRAZA"):
					var sk: Skeleton3D = rig.human.skeleton
					var o := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin
					var ml: Vector3 = o.call("hand_l"); var mr: Vector3 = o.call("hand_r")
					var dl: Vector3 = (o.call("middle_01_l") - ml).normalized(); var dr: Vector3 = (o.call("middle_01_r") - mr).normalized()
					var hh := func(b: String) -> String:
						var q: Vector3 = o.call(b)
						return "%.2f/%.2f" % [q.z, q.y - c[2]]
					var br := ""
					for sd in ["l", "r"]:
						var g := brazo_mide(sd)
						br += " %s codo fuera %.2f arriba %.2f atras %.2f flex %.0f torsion %.0f/%.0f" % [sd, g[0], g[1], g[2], g[3], g[4], g[5]]
					print("B f%d%s" % [e.n, br])
					print("P f%d cad %s cabeza %s rodI %s rodD %s pieI %s pieD %s" % [e.n, hh.call("pelvis"), hh.call("Head"), hh.call("calf_l"), hh.call("calf_r"), hh.call("foot_l"), hh.call("foot_r")])
					print("M %s f%d %s s%.2f |%s | muñecas y %.3f %.3f z %.2f %.2f x %.2f %.2f dedos y %.2f %.2f z %.2f %.2f w %.2f %.2f" % [c[0], e.n, player.state, player.vault_progress() if player.state == S.VAULT else -1.0, linea, ml.y - c[2], mr.y - c[2], ml.z, mr.z, ml.x - c[1], mr.x - c[1], dl.y, dr.y, dl.z, dr.z, float(rig.contact_w.get("hl", 0.0)), float(rig.contact_w.get("hr", 0.0))]),
			260, func(): return e.has("pide") and e.n > 5 and player.state == S.GROUND and player.state_time > 0.3,
			Callable(), vista_vuelo if vista_vuelo != Vector3.ZERO else Vector3(1, 0.12, 0), func(): return e.has("pide"), 2, 3.4, 30)
		var t := ""
		var mal := false
		for g in e.peor:
			t += " %s %.0f mm (s %.2f)" % [g, e.peor[g][0] * 1000.0, e.peor[g][1]]
			mal = mal or e.peor[g][0] > (0.012 if g.begins_with("mano") else 0.02)
		check("kong visible: %s, brazos en espejo, sin torcerse" % c[0], e.has("codo") and e.espejo < 0.04 and e.dentro > -0.02 and e.tuerce < 25.0 and float(e.get("salto", 0.0)) < 0.09 and e.dobla < 105.0,
			"codos: diferencia %.2f m, hacia dentro %.2f, salto %.2f, flexión %.0f°, torsión %.0f°" % [float(e.get("espejo", 9.0)), float(e.get("dentro", -9.0)), float(e.get("salto", 0.0)), float(e.get("dobla", 0.0)), float(e.get("tuerce", 0.0))])
		var debe := 2 if String(c[0]).begins_with("doble") else 1
		check("kong visible: %s, las dos manos pisan la tapa" % c[0], int(e.get("apoyos", 0)) >= debe and int(e.get("f_apoyo", 0)) >= debe * 3, "%d apoyos, %d fotogramas" % [int(e.get("apoyos", 0)), int(e.get("f_apoyo", 0))])
		check("kong visible: %s, nada se mete en el muro" % c[0], not mal and e.n > 10 and grupos.size() == 6, "%s · piernas a %.0f mm de la tapa" % [t, float(e.get("aire", 9.0)) * 1000.0])

func c_gainer() -> void:
	Settings.trick_controls = 5
	caja(Vector3(172, 0.5, 20), Vector3(5, 1.0, 0.6))
	caja(Vector3(-60, 0.6, 19.8), Vector3(5, 1.2, 1.0))
	for c in [["cajón de 1 m", 172.0, 1.0, 19.7, false], ["cajón de 1,2 m", -60.0, 1.2, 19.3, false], ["pedido en el apoyo", 172.0, 1.0, 19.7, true]]:
		await pon(Vector3(c[1], 0.1, 30))
		var e := {"n": 0, "giro": 0.0, "cabeza": 9.0, "pies": 9.0}
		await corre("gainer_%d" % (int(c[1]) + (1 if c[4] else 0)), func(it, _k):
				it.move = Vector2(0, 1); it.sprint = true
				if not e.has("pide") and player.global_position.z < 21.9:
					e["pide"] = true
					if c[4]: it.pattern = {"id": "kong", "ok": true, "kind": "parkour", "side": 1, "name": "KONG"}
					else: it.flip_press = -2
				elif c[4] and not e.has("pide2") and player.state == S.VAULT and player.vault_progress() > 0.12:
					e["pide2"] = true
					it.flip_press = -2
				else: it.flip_press = 99
				if not (player.state == S.VAULT or player.state == S.AIR) or e.has("fin"): return
				e.n += 1
				var sk: Skeleton3D = rig.human.skeleton
				var o := func(b: String) -> Vector3: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin
				var ml: Vector3 = o.call("hand_l"); var mr: Vector3 = o.call("hand_r")
				var cad: Vector3 = o.call("pelvis"); var cab: Vector3 = o.call("Head")
				var t: Vector3 = (o.call("upperarm_l") + o.call("upperarm_r")) * 0.5 - cad
				var ang := rad_to_deg(atan2(t.z, t.y))      # 0 de pie · − pecho al suelo · 90 boca arriba · 180 cabeza abajo
				if ang < -120.0 and e.has("salta"): ang += 360.0
				var toca: bool = maxf(ml.y, mr.y) < c[2] + 0.16 and maxf(ml.z, mr.z) < 20.4 and minf(ml.z, mr.z) > c[3] - 0.1
				if toca and not e.has("salta"): e["toca"] = int(e.get("toca", 0)) + 1
				elif e.has("toca") and not e.has("salta"):
					e["salta"] = true
					e["t0"] = e.n
				var cm := (cad.z + (cad + t).z) * 0.5
				if e.has("salta"):
					if ang > 70.0 and not e.has("tumba"): e["tumba"] = cm; e["t_tumba"] = e.n - e.t0
					if ang > 160.0 and not e.has("inv"): e["inv"] = cm; e["t_inv"] = e.n - e.t0
				if cab.z < 20.3 and cab.z > c[3]: e.cabeza = minf(e.cabeza, cab.y - c[2])
				for b in ["foot_l", "foot_r", "calf_l", "calf_r"]:
					var q: Vector3 = o.call(b)
					if q.z < 20.3 and q.z > c[3]: e.pies = minf(e.pies, q.y - c[2])
				if OS.has_environment("TRAZA"):
					print("N %s %3d %s s%.2f ang %4.0f tronco z%.2f y%.2f manos y%.2f z%.2f %s cabeza y%.2f pies y%.2f vy %.1f" % [c[0], e.n, "V" if player.state == S.VAULT else "A", player.vault_progress() if player.state == S.VAULT else 0.0, ang, cm, cad.y - c[2], (ml.y + mr.y) * 0.5 - c[2], (ml.z + mr.z) * 0.5, "TOCA" if toca else "    ", cab.y - c[2], minf(o.call("foot_l").y, o.call("foot_r").y) - c[2], player.velocity.y]),
			260, func(): return e.has("pide") and e.n > 5 and player.state == S.GROUND and player.state_time > 0.4,
			Callable(), Vector3(1, 0.12, 0), func(): return e.has("pide"), 2, 4.6, 40)
		var malas := 0
		for l in landings: malas += 0 if l.quality in ["perfect", "clean"] else 1
		check("gainer: %s, kong con mortal atrás y cae de pie" % c[0], moves.has("Kong Gainer") and bails == 0 and malas == 0 and landings.size() > 0, "%s %s" % [moves, landings.map(func(l): return l.quality)])
		check("gainer: %s, tumbado boca arriba encima del cajón" % c[0], e.has("tumba") and float(e.tumba) > float(c[3]) - 0.1, "a %.2f m del borde de detrás, %d f tras soltar" % [float(e.get("tumba", -9.0)) - float(c[3]), int(e.get("t_tumba", -1))])
		check("gainer: %s, cabeza abajo nada más pasar" % c[0], e.has("inv") and float(e.inv) > float(c[3]) - 1.3, "a %.2f m del borde, %d f tras soltar" % [float(e.get("inv", -9.0)) - float(c[3]), int(e.get("t_inv", -1))])
		check("gainer: %s, nada roza el cajón" % c[0], e.cabeza > 0.15 and e.pies > 0.05, "cabeza a %.2f m, pies a %.2f m" % [e.cabeza, e.pies])

func c_dive_auto() -> void:
	Settings.trick_controls = 5
	caja(Vector3(120, 0.75, 0), Vector3(8, 1.5, 40))
	caja(Vector3(150, 1.5, 0), Vector3(8, 3.0, 40))
	caja(Vector3(180, 2.0, 0), Vector3(8, 4.0, 26))
	caja(Vector3(200, 0.6, -2.0), Vector3(8, 1.2, 1.0))
	var suelo := Vector3(0, 0.1, 30)
	# [nombre, sitio, carrera, fotograma del salto (-1 no salta), suelta el mando, vuelve a pulsar SALTO, debe rodar]
	var casos := [["salto a la carrera", suelo, 1.0, 70, false, false, true], ["trotando", suelo, 0.45, 70, false, false, false],
		["soltando el mando en el aire", suelo, 1.0, 70, true, false, false], ["SALTO para encadenar", suelo, 1.0, 70, false, 0.45, false],
		["SALTO tarde, ya de cabeza", suelo, 1.0, 70, false, 0.1, true],
		["desnivel de 1,5 m corriendo", Vector3(120, 1.6, -8), 1.0, -1, false, false, true],
		["desnivel de 3 m corriendo", Vector3(150, 3.1, -8), 1.0, -1, false, false, true],
		["sin sitio: borde delante", Vector3(180, 4.1, 9.5), 1.0, 122, false, false, false],
		["sin sitio: muro delante", Vector3(200, 0.1, 18.5), 1.0, 104, false, false, false]]
	for c in casos:
		await pon(c[1])
		var e := {"aire": 0, "salta": 0}
		var n := await corre("dive%d" % casos.find(c), func(it, k):
				var aire: bool = player.state == PlayerController.State.AIR
				e.aire += 1 if aire else 0
				if player.state == PlayerController.State.ROLL:
					e["rodo"] = true
					if player.state_time < 0.05:
						var sk: Skeleton3D = rig.human.skeleton
						var y := func(b): return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin.y
						e["pies"] = minf(y.call("hand_l"), y.call("hand_r")) - maxf(y.call("foot_l"), y.call("foot_r"))
				if aire and e.has("rodo"): e["otro"] = true
				it.move = Vector2(0, 0.0 if c[4] and e.aire > 6 else c[2])
				it.sprint = c[2] > 0.9
				it.jump_pressed = k == c[3] or (c[5] and aire and player.velocity.y < 0.0 and player.time_to_ground() < float(c[5]) and e.salta == 0)
				if it.jump_pressed: e.salta += 1 if aire else 0
				it.jump_held = c[3] >= 0 and k >= c[3] and k < c[3] + 8,
			240, func(): return e.aire > 5 and player.state != PlayerController.State.AIR and player.state_time > (0.12 if String(c[0]).begins_with("sin") else 0.6),
			Callable(), Vector3(1, 0.15, 0), func(): return e.aire > 0, 2, 4.6, 44)
		var rueda := moves.has("Safety Roll") and not moves.has("Dive")
		if String(c[0]).begins_with("SALTO tarde"):
			check("dive_auto: el SALTO pulsado de cabeza sale al acabar de rodar", e.get("otro", false))
		if c[6]:
			check("dive_auto: %s, primero tocan los pies" % c[0], float(e.get("pies", -1.0)) > 0.18, "manos %.2f m por encima de los pies" % float(e.get("pies", -1.0)))
		check("dive_auto: %s" % c[0], rueda == c[6] and bails == 0 and n < 239, "%s %d v %.1f" % [moves, n, player.horizontal_velocity().length()])

## Fuerza: empujar, palanca, cofre y portón con piezas sencillas. Manos en la pieza y pies apoyados que no resbalan.
func c_fuerza() -> void:
	var o := Vector3(0, 0, 40)
	var mira := Vector3(0, 0, -1)
	var ver := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ver="):
			ver = Array(a.substr(6).split(","))
	for es: String in ["empuje", "palanca", "cofre", "porton"]:
		if not ver.is_empty() and not es in ver:
			continue
		await pon(o + Vector3(0, 0.05, 0))
		player.facing = mira
		await frames(25)
		var pieza := _pieza_fuerza(es)
		var t := 0.0
		var s := 0.0
		var v := 0.0
		var mano := 0.0
		var pies := {}
		var resbala := 0.0
		var salto := 0.0
		var cuando := 0.0
		var cabeza := Vector3.INF
		var n := 0
		var sitio := player.global_position
		var sk: Skeleton3D = rig.human.skeleton
		var dura := 4.6 if es == "empuje" else AgarreMec.dura(es) + 0.4
		while t < dura:
			player.facing = mira
			var g := {}
			if es == "empuje":
				var w := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(3.8, 4.3, t))
				v = move_toward(v, 1.0 if t > 0.6 and t < 3.6 else 0.0, 1.4 / 60.0)
				s += v / 60.0
				player.global_position = Vector3(sitio.x, player.global_position.y, sitio.z - s)
				pieza.position.z = sitio.z - s - 0.55
				var c := Vector3(o.x, 1.12, pieza.position.z)
				g = {"l": {"p": c + Vector3(-0.17, 0, 0), "w": w}, "r": {"p": c + Vector3(0.17, 0, 0), "w": w}}
				player.manos_en = {"hl": g.l.p, "hr": g.r.p, "w": w, "inclina": 0.66, "baja": 0.17, "n": -mira, "avance": s} if w > 0.0 else {}
			elif t < AgarreMec.dura(es):
				s = AgarreMec.fuerza(es, t)
				var k := AgarreMec.pieza(es, s) if s < 1.0 else 1.0
				_mueve_fuerza(es, pieza, k)
				var c := AgarreMec.cuerpo(es, t, sitio, mira)
				g = AgarreMec.agarre(es, pieza.global_transform, k, mira, float(c.manos))
				player.manos_en = {"cuerpo": c, "agarre": g}
			else:
				player.manos_en = {}
			await get_tree().physics_frame
			await get_tree().process_frame
			await _foto_fuerza(es, n)
			for sd in g:
				if float(g[sd].w) > 0.99:
					var h := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd))).origin
					mano = maxf(mano, h.distance_to(g[sd].p))
			for sd in ["l", "r"]:
				var b := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + sd))).origin
				var fijo := false
				if es == "empuje":
					var f0 := fposmod(s / (AgarreMec.PASO_L / AgarreMec.APOYO) + (0.06 if sd == "l" else 0.56), 1.0)
					fijo = t > 0.8 and t < 3.5 and f0 > 0.05 and f0 < AgarreMec.APOYO - 0.06
				else:
					fijo = s > 0.0 and s < 1.0
				if fijo and pies.has(sd):
					resbala = maxf(resbala, Vector2(b.x - pies[sd].x, b.z - pies[sd].z).length())
				elif fijo:
					pies[sd] = b
				else:
					pies.erase(sd)
			var cb := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
			if cabeza != Vector3.INF: 
				if cb.distance_to(cabeza) > salto:
					salto = cb.distance_to(cabeza)
					cuando = t
			cabeza = cb
			t += 1.0 / 60.0
			n += 1
		player.manos_en = {}
		pieza.queue_free()
		check("fuerza: %s, las manos en la pieza" % es, mano < 0.14, "muñeca a %.1f cm como mucho" % (mano * 100.0))
		check("fuerza: %s, el pie apoyado no resbala" % es, resbala < 0.035, "%.1f cm" % (resbala * 100.0))
		check("fuerza: %s, sin tirones" % es, salto < 0.05, "la cabeza se mueve %.1f cm por fotograma (en %.2f s)" % [salto * 100.0, cuando])

func _pieza_fuerza(es: String) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var o := player.global_position
	var cajas := []
	match es:
		"empuje": cajas = [[Vector3(0, 0.9, -0.7), Vector3(1.4, 1.8, 1.4), 0]]
		"palanca": cajas = [[Vector3(0, 0.6, 0), Vector3(0.06, 1.2, 0.06), 0], [Vector3(0, 1.17, 0), Vector3(0.5, 0.045, 0.045), 0], [Vector3(0, -0.25, 0), Vector3(0.5, 0.5, 0.3), 1]]
		"cofre": cajas = [[Vector3(0, 0.05, 0.25), Vector3(0.9, 0.1, 0.5), 0], [Vector3(0, -0.27, 0.25), Vector3(0.86, 0.52, 0.48), 1]]
		"porton": cajas = [[Vector3(0, 1.4, -0.12), Vector3(1.6, 2.8, 0.2), 0], [Vector3(-1.0, 1.6, -0.12), Vector3(0.36, 3.2, 0.4), 1], [Vector3(1.0, 1.6, -0.12), Vector3(0.36, 3.2, 0.4), 1]]
	n.position = {"empuje": o + Vector3(0, 0, -0.55), "palanca": o + Vector3(0, 0.5, -1.2), "cofre": o + Vector3(0, 0.56, -0.92), "porton": o + Vector3(0, 0.25, -0.4)}[es]
	for c in cajas:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = c[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.6, 0.52, 0.4) if c[2] == 0 else Color(0.42, 0.4, 0.38)
		bm.material = m
		mi.mesh = bm
		mi.position = c[0]
		n.add_child(mi)
		if c[2] == 1:
			mi.top_level = true
			mi.global_position = n.position + (c[0] as Vector3)
			if es == "porton": mi.global_position.y = 1.6
	if es != "empuje": _mueve_fuerza(es, n, 0.0)
	return n

func _mueve_fuerza(es: String, n: Node3D, k: float) -> void:
	match es:
		"palanca": n.rotation.x = 0.527 + 0.78 * k
		"cofre": n.rotation.x = -1.75 * k
		"porton": n.position.y = 0.25 + 1.62 * k

func _foto_fuerza(es: String, n: int) -> void:
	if fotos == "" or n % (5 if es == "porton" else 3) != 0:
		return
	var p := player.global_position + Vector3(0, 0.95, -0.35)
	for v in ([["a", Vector3(3.6, 0.25, 0.0)], ["b", Vector3(2.4, 0.7, 2.3)]] if es != "cofre" and es != "porton" else [["a", Vector3(3.4, 0.35, 1.6)], ["b", Vector3(2.0, 0.3, 3.2)]] if es == "porton" else [["a", Vector3(3.6, 0.25, 0.0)], ["b", Vector3(2.4, 0.9, -2.3)]]):
		cam.global_position = p + v[1]
		cam.look_at(p)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%s_%03d.jpg" % [fotos, es, v[0], n], 0.9)

## Una pulsación = un mortal, con cualquier ayuda de rotación; y el mortal atrás con el joystick hacia delante avanza (gainer).
func c_una() -> void:
	var antes := Settings.rotation_assist
	var suelo := Vector3(0, 0.1, 30)
	for ay in [0, 1, 2]:
		for c in [["webster", "webster", suelo, true], ["webster parado", "webster", suelo, false], ["webster desde 3 m", "webster", Vector3(-65, 3.1, 1.0), false],
				["palm flip", "palm", Vector3(80, 0.1, -1.5), true], ["wall flip", "wall_flip", Vector3(80, 0.1, -1.5), true], ["chutada", "chutada", suelo, false]]:
			Settings.rotation_assist = ay
			var r: Dictionary = await _vuelo(c[1], c[2], c[3])
			check("una: %s, ayuda %d, un toque = un mortal" % [c[0], ay], r.mortales > 0.95 and r.mortales < 1.05 and r.cae in ["perfect", "clean"], "%.2f vueltas, %s %s" % [r.mortales, r.cae, moves])
	Settings.rotation_assist = antes
	Settings.trick_controls = 5
	for c in [["parado y joystick adelante", 5], ["corriendo", 45]]:
		await pon(suelo)
		moves.clear(); landings.clear()
		guion = func(it: InputIntent, n: int) -> void:
			if n >= 5: it.move = Vector2(0, 1)
			if n == int(c[1]): it.pattern = {"id": "back", "ok": true, "kind": "pattern", "side": 1}
		f = 0
		var z0 := INF
		var ancho := 0.0
		for k in 200:
			await get_tree().physics_frame
			if player.state == PlayerController.State.AIR:
				if z0 == INF: z0 = player.global_position.z
				ancho = z0 - player.global_position.z
			elif z0 != INF:
				break
		guion = Callable()
		check("una: mortal atrás %s = avanza hacia delante" % c[0], ancho > 0.8 and landings.size() > 0, "avanza %.2f m %s" % [ancho, moves])


# ---------------------------------------------------------------- nada atraviesa nada

## Lo que se deja entrar (m): la carne y la ropa se aplastan al apoyar; más que esto ya se ve.
const HOLGURA := {"dedos": 0.015, "palma": 0.02, "antebrazo": 0.015, "brazo": 0.02, "cabeza": 0.01, "pelo": 0.02, "tronco": 0.03, "muslo": 0.03, "pierna": 0.03, "pie": 0.02}

## Toda la malla que se ve, repartida por partes del cuerpo.
func _partes() -> MallaMedida:
	var todo := MallaMedida.new(rig.human, 100000)
	var g := {}
	for pz in ["piel", "zapatilla", "zapatillas", "pantalon", "camiseta", "pelo", "cara"]:
		var k := 0
		for hu in todo.piezas.get(pz, []):
			k += 1
			var b := ""
			var w := 0.0
			for h in hu:
				if h[2] > w:
					w = h[2]
					b = todo.sk.get_bone_name(h[0])
			var n := ""
			var cada := 12
			if pz.begins_with("zapatilla"): n = "pie"
			elif pz == "pantalon": n = "pierna" if b.contains("calf") or b.contains("foot") or b.begins_with("tela_c") else "muslo"
			elif pz == "camiseta": n = "tronco"
			elif pz == "pelo": n = "pelo"; cada = 40
			elif b.begins_with("hand"): n = "palma"; cada = 4
			elif b.begins_with("thumb") or b.begins_with("index") or b.begins_with("middle") or b.begins_with("ring") or b.begins_with("pinky"): n = "dedos"; cada = 3
			elif b.begins_with("lowerarm"): n = "antebrazo"; cada = 6
			elif b.begins_with("upperarm"): n = "brazo"; cada = 6
			elif b.begins_with("head") or b.begins_with("neck"): n = "cabeza"
			if n != "" and k % cada == 0:
				if not g.has(n): g[n] = []
				g[n].append(hu)
	todo.piezas = g
	return todo

func c_atraviesa() -> void:
	Settings.trick_controls = 5
	var Z := 100.0
	var x := -180.0
	var casos := []
	var ad := func(it, _n): it.move = Vector2(0, 1)
	var ads := func(it, _n): it.move = Vector2(0, 1); it.sprint = true
	# --- muros de frente, de refilón, parado, de espaldas
	caja(Vector3(x, 2.5, Z - 3), Vector3(9, 5, 2))
	casos.append(["muro: camina contra él", Vector3(x, 0, Z + 1), Vector3.FORWARD, func(it, _n): it.move = Vector2(0, 0.45), 150])
	casos.append(["muro: corre contra él", Vector3(x, 0, Z + 6), Vector3.FORWARD, ad, 170])
	casos.append(["muro: esprinta contra él", Vector3(x, 0, Z + 9), Vector3.FORWARD, ads, 170])
	casos.append(["muro: llega y se queda parado", Vector3(x, 0, Z + 1), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 1) if n < 45 else Vector2.ZERO, 260])
	casos.append(["muro: gira pegado a él", Vector3(x, 0, Z + 1), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 1) if n < 45 else Vector2.RIGHT.rotated(n * 0.05) * 0.5, 260])
	casos.append(["muro: de espaldas a él", Vector3(x, 0, Z - 1.7), Vector3.BACK, func(it, n): it.move = Vector2(0, -0.5) if n < 60 else Vector2.ZERO, 200])
	casos.append(["muro: corre rozándolo", Vector3(x + 3.8, 0, Z - 1.4), Vector3(-1, 0, -0.18).normalized(), ad, 80])
	casos.append(["muro: anda rozándolo", Vector3(x + 3.8, 0, Z - 1.4), Vector3(-1, 0, -0.18).normalized(), func(it, _n): it.move = Vector2(0, 0.45), 200])
	casos.append(["muro: salta contra él", Vector3(x, 0, Z + 5), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 1); it.jump_pressed = n == 38, 170])
	casos.append(["muro: mortal atrás pegado", Vector3(x, 0, Z - 1.5), Vector3.BACK, func(it, n): it.flip_press = -2 if n == 10 else 99, 130])
	casos.append(["muro: mortal adelante hacia él", Vector3(x, 0, Z + 3), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 1) if n < 60 else Vector2.ZERO; it.flip_press = 2 if n == 30 else 99, 150])
	casos.append(["muro: rueda contra él", Vector3(x, 0, Z + 4), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 1); it.action_pressed = n == 38, 150])
	# --- escaleras de verdad: 8 peldaños de 17 x 30 cm
	x += 16
	for k in 8: caja(Vector3(x, 0.085 * (k + 1), Z - 2 - 0.3 * k), Vector3(5, 0.17 * (k + 1), 0.3))
	caja(Vector3(x, 0.68, Z - 6.25), Vector3(5, 1.36, 4.0))
	casos.append(["escalera: sube andando", Vector3(x, 0, Z), Vector3.FORWARD, func(it, _n): it.move = Vector2(0, 0.45), 200])
	casos.append(["escalera: sube corriendo", Vector3(x, 0, Z + 4), Vector3.FORWARD, ad, 110])
	casos.append(["escalera: baja andando", Vector3(x, 1.36, Z - 6), Vector3.BACK, func(it, _n): it.move = Vector2(0, 0.45), 230])
	casos.append(["escalera: baja corriendo", Vector3(x, 1.36, Z - 7.5), Vector3.BACK, ad, 110])
	casos.append(["escalera: parado en un peldaño", Vector3(x, 0, Z), Vector3.FORWARD, func(it, n): it.move = Vector2(0, 0.45) if n < 95 else Vector2.ZERO, 200])
	# --- escalón suelto y bordillo
	x += 14
	caja(Vector3(x, 0.15, Z - 4), Vector3(6, 0.3, 4))
	casos.append(["escalón de 30 cm: andando", Vector3(x, 0, Z), Vector3.FORWARD, func(it, _n): it.move = Vector2(0, 0.45), 240])
	casos.append(["escalón de 30 cm: corriendo", Vector3(x, 0, Z + 3), Vector3.FORWARD, ad, 110])
	# --- vallas y cajas con SALTO: el juego elige el movimiento
	for v in [[0.5, 0.4], [0.9, 0.3], [1.1, 0.6], [1.1, 1.6], [1.5, 0.6]]:
		x += 12
		caja(Vector3(x, v[0] * 0.5, Z - 3), Vector3(5, v[0], v[1]))
		var borde: float = Z - 3 + v[1] * 0.5
		for modo in [["andando", 0.5, false, 0.9, 1.5], ["corriendo", 1.0, false, 1.5, 6.0], ["esprintando", 1.0, true, 2.0, 9.0]]:
			var m: Array = modo
			var st := {"ya": false}
			casos.append(["obstáculo %.1f x %.1f m: %s" % [v[0], v[1], m[0]], Vector3(x, 0, borde + float(m[4])), Vector3.FORWARD, func(it, n):
				if n == 0: st.ya = false
				it.move = Vector2(0, m[1]); it.sprint = m[2]
				if not st.ya and player.global_position.z < borde + float(m[3]):
					st.ya = true
					it.jump_pressed = true, 150])
	# --- colgarse, moverse, subir, soltarse
	for alto in [2.2, 2.8]:
		x += 14
		caja(Vector3(x, alto * 0.5, Z - 5), Vector3(8, alto, 6))
		casos.append(["borde de %.1f m: cuelga, se mueve y sube" % alto, Vector3(x, 0, Z + 1), Vector3.FORWARD, func(it, n):
			if n < 45: it.move = Vector2(0, 1)
			it.grab_pressed = n in [20, 32, 44] and not en(S.HANG)
			if n > 110 and n < 170: it.move = Vector2(1, 0)
			if n > 190 and n < 240: it.move = Vector2(-1, 0)
			it.jump_pressed = n == 270 and en(S.HANG), 380])
		casos.append(["borde de %.1f m: cuelga y se suelta" % alto, Vector3(x, 0, Z + 1), Vector3.FORWARD, func(it, n):
			if n < 45: it.move = Vector2(0, 1)
			it.grab_pressed = n in [20, 32, 44] and not en(S.HANG)
			it.action_pressed = n == 130, 210])
		casos.append(["borde de %.1f m: corre y salta hacia él" % alto, Vector3(x, 0, Z + 6), Vector3.FORWARD, func(it, n):
			it.move = Vector2(0, 1); it.sprint = true
			it.jump_pressed = n == 52
			it.jump_held = n > 52, 240])
	x += 14
	caja(Vector3(x, 1.7, Z - 5), Vector3(8, 3.4, 6))
	casos.append(["trepa un muro de 3,4 m", Vector3(x, 0, Z + 3), Vector3.FORWARD, func(it, n):
		it.move = Vector2(0, 1)
		it.grab_pressed = player.global_position.z < Z - 1.1 and en(S.GROUND) and n < 110, 280])
	x += 14
	caja(Vector3(x, 3, Z - 10), Vector3(2, 6, 34))
	casos.append(["corre por la pared derecha", Vector3(x - 1.75, 0, Z + 6), Vector3(0.16, 0, -1).normalized(), func(it, n):
		it.move = Vector2(0, 1); it.sprint = true; it.jump_held = n > 40; it.jump_pressed = n == 42, 170])
	casos.append(["corre por la pared izquierda", Vector3(x + 1.75, 0, Z + 6), Vector3(-0.16, 0, -1).normalized(), func(it, n):
		it.move = Vector2(0, 1); it.sprint = true; it.jump_held = n > 40; it.jump_pressed = n == 42, 170])
	# --- rampa, caja girada, columna, pasillo, barandilla
	x = -180.0
	Z = 140.0
	_solido(BoxShape3D.new(), Vector3(5, 0.4, 6), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(x, 0.75, Z - 4)))
	casos.append(["rampa: sube corriendo", Vector3(x, 0, Z + 3), Vector3.FORWARD, ad, 110])
	casos.append(["rampa: sube andando", Vector3(x, 0, Z + 0.5), Vector3.FORWARD, func(it, _n): it.move = Vector2(0, 0.45), 240])
	x += 14
	_solido(BoxShape3D.new(), Vector3(5, 5, 2), Transform3D(Basis(Vector3.UP, 0.6), Vector3(x, 2.5, Z - 3)))
	casos.append(["muro girado: corre contra él", Vector3(x, 0, Z + 4), Vector3.FORWARD, ad, 150])
	casos.append(["muro girado: mortal atrás pegado", Vector3(x, 0, Z - 1.0), Vector3.BACK, func(it, n): it.flip_press = -2 if n == 10 else 99, 120])
	x += 14
	_solido(CylinderShape3D.new(), Vector3(0.6, 4, 0.6), Transform3D(Basis(), Vector3(x, 2, Z - 3)))
	casos.append(["columna: corre contra ella", Vector3(x, 0, Z + 4), Vector3.FORWARD, ad, 150])
	casos.append(["columna: pasa rozándola", Vector3(x + 0.8, 0, Z + 1), Vector3.FORWARD, func(it, _n): it.move = Vector2(0, 0.6), 150])
	x += 14
	caja(Vector3(x - 1.45, 1.5, Z - 6), Vector3(2, 3, 10)); caja(Vector3(x + 1.45, 1.5, Z - 6), Vector3(2, 3, 10))
	casos.append(["pasillo de 90 cm: corriendo", Vector3(x, 0, Z + 3), Vector3.FORWARD, ad, 130])
	casos.append(["pasillo de 90 cm: mortal atrás", Vector3(x, 0, Z - 6), Vector3.FORWARD, func(it, n): it.flip_press = -2 if n == 10 else 99, 120])
	casos.append(["pasillo de 90 cm: mortal lateral", Vector3(x, 0, Z - 6), Vector3.FORWARD, func(it, n): it.flip_press = 0 if n == 10 else 99, 120])
	x += 14
	caja(Vector3(x, 0.95, Z - 3), Vector3(5, 0.08, 0.08))
	for m2 in [["andando", 0.5, 0.9, 1.5], ["corriendo", 1.0, 1.5, 6.0]]:
		var mm: Array = m2
		var s2 := {"ya": false}
		casos.append(["barandilla: " + mm[0], Vector3(x, 0, Z - 3 + float(mm[3])), Vector3.FORWARD, func(it, n):
			if n == 0: s2.ya = false
			it.move = Vector2(0, mm[1])
			if not s2.ya and player.global_position.z < Z - 3 + float(mm[2]):
				s2.ya = true
				it.jump_pressed = true, 150])
	# --- los pasos con nombre, sobre muro fino y caja, y los trucos de pared
	x += 14
	caja(Vector3(x, 0.5, Z - 3), Vector3(5, 1.0, 0.6))
	var x1 := x
	x += 14
	caja(Vector3(x, 0.5, Z - 3.5), Vector3(5, 1.0, 1.6))
	for ob in [["muro de 1 m", x1], ["caja de 1,6 m", x]]:
		for id in pasos:
			var idd: String = id
			var s3 := {"ya": false}
			casos.append(["%s: %s" % [ob[0], idd], Vector3(ob[1], 0, Z + 6), Vector3.FORWARD, func(it, n):
				if n == 0: s3.ya = false
				it.move = Vector2(0, 1); it.sprint = true
				if not s3.ya and player.global_position.z < Z - 0.9:
					s3.ya = true
					it.pattern = {"id": idd, "ok": true, "kind": "parkour", "side": 1, "name": idd.to_upper()}, 130])
	x += 14
	caja(Vector3(x, 2.5, Z - 3), Vector3(9, 5, 2))
	for id in ["wall_flip", "palm"]:
		var idd: String = id
		var s4 := {"ya": false}
		casos.append(["pared: " + idd, Vector3(x, 0, Z + 3), Vector3.FORWARD, func(it, n):
			if n == 0: s4.ya = false
			it.move = Vector2(0, 1)
			if not s4.ya and player.global_position.z < Z - 0.6:
				s4.ya = true
				it.pattern = {"id": idd, "ok": true, "kind": "pattern", "side": 1, "name": idd.to_upper()}, 130])
	var todo := _partes()
	print("  partes: ", todo.piezas.keys().map(func(k): return "%s %d" % [k, todo.piezas[k].size()]))
	var i := -1
	for c in casos:
		i += 1
		if tanda.y > 0 and i % tanda.y != tanda.x: continue
		if caso_malla != "" and not String(c[0]).contains(caso_malla): continue
		if String(c[0]) == "muro: camina contra él": c[4] = 230
		await pon(c[1] + Vector3.UP * 0.05, c[2])
		var e := {"n": 0, "peor": {}, "largo": {}, "st": {}, "ant": {}, "tiembla": 0, "vel": {}, "donde": ""}
		if sin_choque: rig.human.choque.activo = false
		var pared: bool = String(c[0]) in ["muro: camina contra él", "muro: corre contra él", "muro: esprinta contra él"]
		await corre("at_%02d" % i, c[3], c[4], Callable(), func():
			e.n += 1
			e.st[S.keys()[player.state]] = true
			# temblor: muñeca o tobillo que va y vuelve de golpe respecto al cuerpo
			var cad: Vector3 = (rig.human.skeleton.global_transform * rig.human.skeleton.get_bone_global_pose(rig.human.skeleton.find_bone("pelvis"))).origin
			if e.has("cad"):
				var vc: Vector3 = cad - e.cad
				var ac: Vector3 = vc - e.get("vcad", vc)
				if ac.length() > 0.05: e["brinca"] = String(e.get("brinca", "")) + "%.0fcm@%d(%s) " % [ac.length() * 100.0, e.n, S.keys()[player.state]]
				e["vcad"] = vc
			e["cad"] = cad
			for hb in ["hand_l", "hand_r", "foot_l", "foot_r"]:
				var hs := rig.human.skeleton
				var p := (hs.global_transform * hs.get_bone_global_pose(hs.find_bone(hb))).origin - cad
				if e.ant.has(hb):
					var v: Vector3 = p - e.ant[hb]
					var u: Vector3 = e.vel.get(hb, Vector3.ZERO)
					if minf(v.length(), u.length()) > 0.03 and v.dot(u) < -0.5 * v.length() * u.length():
						e.tiembla += 1
						e.donde += "%s@%d " % [hb, e.n]
					e.vel[hb] = v
				e.ant[hb] = p
			if pared:
				var hs := rig.human.skeleton
				var sitio := func(b: String) -> float: return (hs.global_transform * hs.get_bone_global_pose(hs.find_bone(b))).origin.z - (Z_MURO)
				e["pecho"] = minf(float(e.get("pecho", 9.0)), sitio.call("spine_03"))
				e["queda"] = sitio.call("spine_03")
				var pal := [9.0, 9.0]          # la piel de cada palma, no el hueso
				for q in todo.puntos("palma"):
					var ld := 0 if q.x < player.global_position.x else 1
					pal[ld] = minf(pal[ld], q.z - Z_MURO)
				if e.has("toca") == false and maxf(pal[0], pal[1]) < 0.03: e["toca"] = [e.n, sitio.call("spine_03")]
				e["manos"] = maxf(pal[0], pal[1])
				if OS.has_environment("TRAZA") and e.n % 12 == 0:
					var lin := "P %d rec %s emp %s" % [e.n, rig.human.choque._rec, rig.human.choque._emp]
					for sd in ["l", "r"]:
						var hp: Transform3D = hs.global_transform * hs.get_bone_global_pose(hs.find_bone("hand_" + sd))
						lin += " | %s palma %.3f muñeca %s meta %s mira %s hombro %s" % [sd, pal[0 if sd == "l" else 1], hp.origin - Vector3(player.global_position.x, 0, Z_MURO), rig.human.choque._rec_p.get(sd, Vector3.ZERO) - Vector3(player.global_position.x, 0, Z_MURO), rig.human._palma(hp.basis.orthonormalized(), sd), (hs.global_transform * hs.get_bone_global_pose(hs.find_bone("upperarm_" + sd))).origin.z - Z_MURO]
					print(lin)
			if String(c[0]) in ["muro: corre rozándolo", "muro: anda rozándolo"] and e.n > 40:
				var dm := 9.0
				for q in todo.puntos("palma"): dm = minf(dm, q.z - Z_MURO)
				e["roza_n"] = int(e.get("roza_n", 0)) + 1
				if dm < 0.025: e["roza_si"] = int(e.get("roza_si", 0)) + 1
			if String(c[0]).contains("por la pared") and player.state == S.WALLRUN and rig.human.muro and rig.human.muro.w > 0.95:
				var ks := rig.human.skeleton
				var en_pecho := func(b: String) -> Vector3: return ks.get_bone_global_pose(ks.find_bone("spine_03")).affine_inverse() * ks.get_bone_global_pose(ks.find_bone(b)).origin
				if OS.has_environment("TRAZA"): print("W ", e.n, " l ", en_pecho.call("hand_l"), " r ", en_pecho.call("hand_r"), " rec ", rig.human.choque._rec, " asienta ", rig.human.choque._asienta)
				e["mu_n"] = int(e.get("mu_n", 0)) + 1
				var nw: Vector3 = rig.human.muro_n
				var dw := 9.0
				for q in todo.puntos("palma"): dw = minf(dw, (q - rig.human.muro_p).dot(nw))
				if dw < 0.025: e["mu_si"] = int(e.get("mu_si", 0)) + 1
				if int(e.mu_n) > 6:
					for b in ["hand_l", "hand_r", "lowerarm_l", "lowerarm_r"]:
						var pp: Vector3 = en_pecho.call(b)
						var lim: AABB = e.get("mu_" + b, AABB(pp, Vector3.ZERO))
						e["mu_" + b] = lim.expand(pp)
			var cerca: Array[AABB] = []
			for b in solidos:
				if b.grow(1.6).has_point(player.global_position): cerca.append(b)
			if OS.has_environment("TRAZA"):
				var ts := rig.human.skeleton
				print("M ", " ".join(["hand_l", "hand_r", "foot_l", "foot_r"].map(func(b): return str((ts.global_transform * ts.get_bone_global_pose(ts.find_bone(b))).origin))), " sk ", ts.global_transform.origin, " f ", e.n, " solidos ", cerca)
			for g in todo.piezas:
				var hondo := 0.0
				for q in todo.puntos(g):
					for t in girados:
						if (t[2] as AABB).grow(1.6).has_point(player.global_position): hondo = maxf(hondo, _hondo_girado(q, t))
					for b in cerca:
						if b.has_point(q):
							var h := minf(b.end.y - q.y, minf(minf(q.x - b.position.x, b.end.x - q.x), minf(q.z - b.position.z, b.end.z - q.z)))
							if h > hondo: hondo = h
				if hondo > float(HOLGURA[g]): e.largo[g] = int(e.largo.get(g, 0)) + 1
				if hondo > float((e.peor as Dictionary).get(g, [0.0])[0]):
					e.peor[g] = [hondo, e.n, S.keys()[player.state], String(player.vault.get("kind", "")) if player.state == S.VAULT else ""],
			(Vector3(0.6, 0.2, 0.75) if String(c[0]).contains("por la pared izq") else Vector3(-0.6, 0.2, 0.75)) if String(c[0]).contains("por la pared") else Vector3(1, 0.15, 0.35), func(): return f >= desde_foto)
		if pared:
			check("pared: %s, la recibe con las dos palmas antes de pegarse" % c[0], e.has("toca") and float(e.toca[1]) > 0.3, "tocan en %s, pecho mínimo %.2f m" % [e.get("toca"), e.pecho])
			check("pared: %s, las manos mantienen el cuerpo separado" % c[0], float(e.pecho) > 0.36 and float(e.queda) > 0.36 and float(e.manos) < 0.03, "pecho a %.2f m, palmas a %.3f" % [e.queda, e.manos])
		if e.has("mu_n"):
			var mueve := 0.0
			for b in ["hand_l", "hand_r", "lowerarm_l", "lowerarm_r"]: mueve = maxf(mueve, (e.get("mu_" + b, AABB()) as AABB).size.length())
			check("por la pared: %s, la palma va apoyada" % c[0], int(e.get("mu_si", 0)) > int(e.mu_n) * 0.75, "%d de %d fotogramas" % [e.get("mu_si", 0), e.mu_n])
			check("por la pared: %s, los brazos no se mueven" % c[0], mueve < 0.08, "%.1f cm como mucho" % (mueve * 100.0))
		if e.has("roza_n"): check("roza: %s, la palma va tocando la pared" % c[0], int(e.get("roza_si", 0)) > int(e.roza_n) * 0.9, "%d de %d fotogramas" % [e.get("roza_si", 0), e.roza_n])
		var mal := ""
		for g in e.peor:
			if float(e.peor[g][0]) > float(HOLGURA[g]):
				mal += " %s %.1f cm (%d f, en %d %s %s)" % [g, e.peor[g][0] * 100.0, e.largo[g], e.peor[g][1], e.peor[g][2], e.peor[g][3]]
		print("J ", c[0], " | ", e.get("brinca", ""))
		check("tiembla: " + c[0], e.tiembla <= 1, "%d vaivenes %s" % [e.tiembla, e.donde])
		check("atraviesa: " + c[0], mal == "", (mal if mal != "" else "limpio") + "  " + str(moves) + " " + str(e.st.keys()))
