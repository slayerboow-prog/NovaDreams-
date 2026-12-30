extends Node
## El atleta de verdad sobre el distrito. -- --t=azoteas|muros|barras|trepa|sectores
var g: Node
var p: PlayerController
var r: BcnRun
var man: Dictionary
var hu: Array
var _s := Callable()
var _f := 0
var _t0 := 0
## tope de tiempo real: se imprime lo medido hasta ahí (y cuántos casos)
func tarde() -> bool: return Time.get_ticks_msec() - _t0 > 70000
var moves: Array = []
var ST := PlayerController.State
func _ready() -> void:
	var t := ""; var lu := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--t="): t = a.substr(4)
		if a.begins_with("--lugar="): lu = a.substr(8)
	RenderingServer.render_loop_enabled = false       # solo física; con --fixed-fps 60
	g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	await fr(10)
	print("¿está el mapa sin paquete? ", ResourceLoader.exists("res://assets/barcelona/s_f_f_base.glb"), " ", ResourceLoader.exists("res://assets/barcelona/forum/s_f_f_base.glb"))
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--pck="): print("paquete cargado: ", ProjectSettings.load_resource_pack(a_.substr(6), false), " · mapa dentro del juego antes de cargarlo: ", "ver línea anterior")
	if "--movil" in OS.get_cmdline_user_args(): Settings._mobile = 1; Settings.graphics_preset = 0      # se comporta como en un móvil en calidad Baja
	r = BcnRun.entrar(g, lu)
	p = g.player
	man = r.distrito.man
	hu = JSON.parse_string(FileAccess.get_file_as_string("res://tests/barcelona/huellas%s.json" % ("_" + lu if lu != "" else "")))
	for h in hu:
		var rs := []
		for q in h[1]:
			var v := PackedVector2Array()
			for c in q: v.append(Vector2(c[0], c[1]))
			rs.append(v)
		h[1] = rs
	g.router.scripted = func(i: InputIntent, _n: int):
		i.move = Vector2.ZERO; i.sprint = false; i.jump_held = false; i.tuck = false; i.action_held = false; i.rot = Vector2.ZERO; i.twist = 0.0
		if _s.is_valid(): _s.call(i, _f)
		_f += 1
	if p.has_signal("move_performed"): p.connect("move_performed", func(a = "", _b = null, _c = null): moves.append(str(a)))
	seed(3)
	Engine.max_fps = 0
	Engine.max_physics_steps_per_frame = 8
	_t0 = Time.get_ticks_msec()
	await call(t)
	get_tree().quit()
func fr(n: int) -> void:
	for i in n: await get_tree().physics_frame
func pon(q: Vector3, d: Vector3) -> void:
	_s = Callable()
	r.distrito.reparte(q, true)
	p.set_spawn(Transform3D(Basis(), q), d)
	p.respawn()
	p.camera_yaw = atan2(-d.x, -d.z)
	await fr(20)
	moves.clear()
func corre(s: Callable, n: int, c := Callable()) -> bool:
	_f = 0; _s = s
	for i in n:
		await get_tree().physics_frame
		if c.is_valid() and c.call():
			_s = Callable(); return true
	_s = Callable()
	return false
## altura del edificio en cuya huella está (−INF si está en la calle); margen: metros hacia dentro
func edificio(q: Vector3, margen := 0.0) -> float:
	var c := Vector2(q.x, q.z)
	var m := -INF
	for h in hu:
		if not Geometry2D.is_point_in_polygon(c, h[1][0]): continue
		var ok := true
		for i in range(1, h[1].size()):
			if Geometry2D.is_point_in_polygon(c, h[1][i]): ok = false
		if ok and margen > 0.0:
			for ring in h[1]:
				for i in ring.size() - 1:
					if Geometry2D.get_closest_point_to_segment(c, ring[i], ring[i + 1]).distance_to(c) < margen: ok = false
		if ok: m = maxf(m, h[0])
	return m
func calles() -> Array:
	return man.red.filter(func(q): return q[3] == "barra" and Geometry2D.is_point_in_polygon(Vector2(q[0], q[2]), _zona()))
func azoteas() -> void:
	var ok := 0; var mal := []; var n := 0
	var az: Array = man.azoteas.duplicate(); az.shuffle()
	for a in az:
		if tarde(): break
		if a[3] < 12.0 or false: continue
		if not Geometry2D.is_point_in_polygon(Vector2(a[0], a[2]), _zona()): continue
		n += 1
		await pon(Vector3(a[0], a[1] + 0.4, a[2]), Vector3.FORWARD)
		await corre(func(i, f): i.move = Vector2(sin(f * 0.05), 1.0), 55)
		var y := p.global_position.y
		var e := edificio(p.global_position, 0.05)
		if y > a[1] - 0.15 or (e == -INF) or y > e - 0.15: ok += 1
		else: mal.append([a, p.global_position, e])
	print("AZOTEAS pisables sin hundirse: %d de %d" % [ok, n], " ", mal.slice(0, 6))
func _zona() -> PackedVector2Array:
	var v := PackedVector2Array()
	for c in man.contorno: v.append(Vector2(c[0], c[1]))
	return v
func suelo_en(q: Array) -> Vector3:
	var h := p.sensor.ray(Vector3(q[0], q[1] - 0.3, q[2]), Vector3(q[0], q[1] - 8.0, q[2]))
	return h.position if not h.is_empty() else Vector3(q[0], q[1] - 3.1, q[2])
func muros() -> void:
	var c := calles(); c.shuffle()
	var dentro := 0; var caidas := 0; var n := 0; var ej := []
	for q in c.slice(0, 36):
		if tarde(): break
		r.distrito.reparte(Vector3(q[0], q[1], q[2]), true)
		await fr(2)
		var s := suelo_en(q) + Vector3.UP * 0.1
		for k in 4:
			var d := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 4.0 + randf() * 0.9)
			await pon(s, d)
			n += 1
			var st := {"m": false, "b": false}
			await corre(func(i, f):
				i.move = Vector2(0, 1); i.sprint = true
				i.jump_pressed = f % 45 == 25; i.jump_held = f % 45 > 25 and f % 45 < 33
				i.vault_pressed = f % 60 == 50, 110, func():
				var e := edificio(p.global_position + Vector3.UP * 0.3, 0.15)
				if e > -INF and p.global_position.y < e - 0.6 and r.distrito.cuerpos.size() > 0:
					var arr := p.sensor.ray(Vector3(p.global_position.x, e + 0.5, p.global_position.z), Vector3(p.global_position.x, e - 0.3, p.global_position.z))
					var qq := PhysicsPointQueryParameters3D.new(); qq.position = p.global_position + Vector3.UP * 0.95; qq.collision_mask = 1
					if not arr.is_empty() and not p.get_world_3d().direct_space_state.intersect_point(qq).is_empty(): st.m = true; st.p = p.global_position; st.e = e
				if p.global_position.y < s.y - 6.0: st.b = true
				return st.m or st.b)
			if st.m: dentro += 1; ej.append([s, d, st.p, st.e, moves.duplicate()])
			if st.b: caidas += 1; ej.append(["cae", s, p.global_position])
	print("MUROS %d carreras contra todo: dentro de un edificio %d, caídas bajo el suelo %d" % [n, dentro, caidas], " ", ej.slice(0, 5))
func barras() -> void:
	var c := calles(); c.shuffle()
	var sinsitio := 0; var coge := 0; var mece := 0; var otra := 0; var llega := 0; var n := 0; var err := []
	for q in c.slice(0, 40):
		if tarde(): break
		var w := Vector3(q[4], 0, q[5]); var d := w.cross(Vector3.UP).normalized()
		r.distrito.reparte(Vector3(q[0], q[1], q[2]), true)
		await fr(2)
		var abajo: float = q[1] - suelo_en(q).y
		if abajo > 4.0: continue               # los cables altos se prueban desde la fachada
		if not p.sensor.ray(Vector3(q[0], q[1] - 1.5, q[2]) - d * 3.5, Vector3(q[0], q[1] - 1.5, q[2])).is_empty(): d = -d
		var de := w * 0.5 if q[1] - suelo_en(q).y < 2.9 else Vector3.ZERO     # en la farola, junto al poste no
		var libre := func(dd: Vector3) -> bool:
			var a := suelo_en([q[0] - dd.x * 3.4, q[1], q[2] - dd.z * 3.4])
			if edificio(a) > -INF: return false
			for hh: float in [0.35, 0.8, 1.5]:
				if not p.sensor.ray(a + Vector3.UP * hh - dd * 0.3, Vector3(q[0], a.y + hh, q[2])).is_empty(): return false
			return true
		if not libre.call(d): d = -d
		if not libre.call(d): sinsitio += 1; continue
		var ini := suelo_en([q[0] - d.x * 3.4 + de.x, q[1], q[2] - d.z * 3.4 + de.z])
		n += 1
		await pon(ini + Vector3.UP * 0.05, d)
		var col := func(): return p.state == ST.HANG and p.hang.get("bar", false)
		var piv := Vector3(q[0], q[1], q[2])
		var ok := await corre(func(i, f):
			i.move = Vector2(0, 1)
			var dist := (piv - p.global_position).dot(d)
			i.jump_pressed = f > 5 and dist < 1.75 and p.state == ST.GROUND; i.jump_held = p.state == ST.AIR
			i.grab_pressed = p.state == ST.AIR and f % 4 == 0; i.grab_held = p.state == ST.AIR, 110, col)
		if not ok: err.append([q.slice(0, 3), "no coge", moves.duplicate(), p.global_position.snapped(Vector3.ONE * 0.1)]); continue
		coge += 1
		var mx := {"v": 0.0}
		await corre(func(i, _f2): i.move = Vector2(0, 1), 260, func():
			if col.call(): mx.v = maxf(mx.v, absf(float(p.hang.get("phi", 0.0))))
			return not col.call())
		if mx.v > 0.5: mece += 1
		if not col.call(): continue
		var p0: Vector3 = p.hang.pivot
		await corre(func(i, _f2): i.move = Vector2(0, 1), 200, func(): return not col.call() or (float(p.hang.phi) > 0.45 and float(p.hang.omega) > 0.4))
		await corre(func(i, f): i.move = Vector2(0, 1); i.jump_pressed = f == 0; i.grab_pressed = f > 12 and f % 4 == 0, 150, func(): return _f > 8 and (p.state == ST.GROUND or (col.call() and (p.hang.pivot as Vector3).distance_to(p0) > 1.0)))
		if col.call(): otra += 1
		elif p.state == ST.GROUND: llega += 1
	print("BARRAS desde la calle %d: se agarra %d, se balancea %d, enlaza con la siguiente %d, cae de pie %d (sin carrerilla, no probados: %d)" % [n, coge, mece, otra, llega, sinsitio], " ", err.slice(0, 8))
func trepa() -> void:
	var c := calles(); c.shuffle()
	var n := 0; var sube := 0; var mur := 0; var al := []; var pasos := 0
	for q in c:
		if n >= 26 or Time.get_ticks_msec() - _t0 > 40000: break
		var w := Vector3(q[4], 0, q[5])
		r.distrito.reparte(Vector3(q[0], q[1], q[2]), true)
		await fr(2)
		var s := suelo_en(q)
		var h := p.sensor.ray(s + Vector3.UP * 1.2, s + Vector3.UP * 1.2 + w * 7.0)
		if h.is_empty() or s.y > q[1] - 2.6: continue
		n += 1
		var nn := ObstacleSensor.flat(h.normal).normalized()
		await pon((h.position as Vector3) - Vector3.UP * 1.15 + nn * 1.6, -nn)
		var y0 := p.global_position.y; var mx := {"y": y0}
		await corre(func(i, f):
			i.move = Vector2(0, 1)
			i.jump_pressed = f == 12 or f == 26 or (f > 40 and f % 40 == 0); i.jump_held = i.jump_pressed, 620, func():
			mx.y = maxf(mx.y, p.global_position.y); return mx.y > y0 + 9.0)
		al.append(snappedf(mx.y - y0, 0.1))
		if mx.y - y0 > 3.0: sube += 1
		# carrera por la pared
		var tg := nn.cross(Vector3.UP).normalized()
		await pon((h.position as Vector3) - Vector3.UP * 1.15 + nn * 0.62 - tg * 0.5, (tg - nn * 0.12).normalized())
		if await corre(func(i, f): i.move = Vector2(0, 1); i.sprint = true; i.jump_pressed = f == 30; i.jump_held = f >= 30, 100, func(): return p.state == ST.WALLRUN): mur += 1
	print("FACHADAS %d: trepa más de 3 m %d, wall run %d · altura ganada en 10 s: " % [n, sube, mur], al)
	# pretil: desde la azotea, corriendo hacia el borde
	var a: Array = man.azoteas.filter(func(z): return z[3] > 40.0 and absf(z[0]) < 110 and absf(z[2]) < 110); a.shuffle()
	var va := {}
	for z in a.slice(0, 24):
		if tarde(): break
		await pon(Vector3(z[0], z[1] + 0.2, z[2]), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU))
		await corre(func(i, f): i.move = Vector2(0, 1); i.vault_pressed = f % 12 == 6, 130, func(): return p.state == ST.VAULT)
		var k := "vault" if p.state == ST.VAULT else "otro"
		va[k] = va.get(k, 0) + 1
	print("AZOTEA corriendo con VAULT: ", va)
## de azotea a azotea por las barras encadenadas
func cruces() -> void:
	var ok := 0; var n := 0; var err := []
	for z in man.cadenas:
		if tarde(): break
		n += 1
		var o := Vector3(z[0], z[1], z[2]); var d := Vector3(z[3], 0, z[4]); var gap: float = z[5]; var nb: float = z[8]
		await pon(o - d * 0.12 + Vector3.UP * 0.96, d)
		var est := {"b": 0, "u": Vector3.INF}
		var lleg := func(): return (p.global_position - o).dot(d) > gap - 0.3 and p.state == ST.GROUND and p.global_position.y > float(z[6]) - 0.3
		await corre(func(i, f):
			i.move = Vector2(0, 1)
			var hg: bool = p.state == ST.HANG and p.hang.get("bar", false)
			if hg and (est.u as Vector3).distance_to(p.hang.pivot) > 1.0: est.u = p.hang.pivot; est.b += 1
			i.jump_pressed = (p.state == ST.GROUND and f == 6) or (hg and p.state_time > 0.3 and float(p.hang.phi) > 0.5 and float(p.hang.omega) > 0.3) or (p.state == ST.HANG and not hg and f % 20 == 0)
			i.jump_held = p.state == ST.AIR
			i.grab_pressed = p.state == ST.AIR and f % 3 == 0; i.grab_held = p.state == ST.AIR, 900, func(): return lleg.call() or p.global_position.y < o.y - 5.0)
		if lleg.call(): ok += 1
		else: err.append([snappedf(gap, 0.1), nb, est.b, snappedf(float(z[6]) - o.y, 0.1)])
	print("CRUCES por barras: llega %d de %d" % [ok, n], " [hueco, barras, cogidas, desnivel] ", err)
func vigas() -> void:
	var v := 0; var m := 0; var ev := []
	for z in man.vigas:
		if tarde(): break
		m += 1
		var d := Vector3(z[3], 0, z[4]); var a := Vector3(z[0], z[1], z[2]) - d * (float(z[5]) * 0.5 + 0.1)
		await pon(a + Vector3.UP * 0.05, d)
		await corre(func(i, _f2): i.move = Vector2(0, 0.45), 1700, func(): return (p.global_position - a).dot(d) > float(z[5]) or p.global_position.y < a.y - 2.0)
		if (p.global_position - a).dot(d) > float(z[5]) and p.global_position.y > a.y - 2.0: v += 1
		else: ev.append([snappedf(z[5], 0.1), snappedf((p.global_position - a).dot(d), 0.1), snappedf(p.global_position.y - a.y, 0.1)])
	print("CRUCES por viga: %d de %d" % [v, m], " ", ev)
var _log := []
func sectores() -> void:
	# cruza el distrito a 14 m/s con el reparto normal (sin «ya») y mira que siempre haya colisión bajo los pies
	r.distrito.atleta = null
	p.process_mode = Node.PROCESS_MODE_DISABLED       # quieto: si cae y reaparece, mueve los sectores en plena medida
	var falta := 0; var n := 0; var mx := 0
	r.distrito.reparte(Vector3(-140, 0, 0), true)
	for ruta in [[Vector3(-140, 0, 0), Vector3(140, 0, 20)], [Vector3(0, 0, 140), Vector3(20, 0, -140)]]:
		r.distrito.reparte(ruta[0], true)
		await fr(3)
		var L: float = ruta[0].distance_to(ruta[1])
		for i in int(L / 14.0 * 60.0):
			var q: Vector3 = ruta[0].lerp(ruta[1], i * 14.0 / 60.0 / L)
			if i % 6 == 0:
				var an: Array = r.distrito.cuerpos.keys()
				r.distrito.reparte(q)
				if an != r.distrito.cuerpos.keys(): _log.append([q.snapped(Vector3.ONE), an, r.distrito.cuerpos.keys()])
			await get_tree().physics_frame
			mx = maxi(mx, r.distrito.cuerpos.size())
			if i % 3 == 0 and Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), _zona()):
				n += 1
				if p.sensor.ray(q + Vector3.UP * 120, q - Vector3.UP * 12).is_empty():
					var ks := Vector2i(floori(q.x / 64.0), floori(q.z / 64.0)); print("  SECTORES falta ", ks, " cargado ", r.distrito.cuerpos.has(ks), " existe ", ks in r.distrito.sectores) 
					falta += 1
					var otra := 0
					for k in 4: otra += int(not p.sensor.ray(q + Vector3(cos(k * 1.57 + 0.4), 0, sin(k * 1.57 + 0.4)) * 0.03 + Vector3.UP * 120, q - Vector3.UP * 12).is_empty())
					print("  hueco en ", q, " a 3 cm hay suelo en ", otra, " de 4 · edificio ", edificio(q))
	var ch: Array = r.distrito.tiempos.choque_ms.duplicate(); ch.sort()
	print("  cargas ", _log)
	print("SECTORES %d puntos sobrevolados a 14 m/s: sin suelo %d · máx. sectores con colisión %d de %d · crear colisión (este PC) mediana %.1f ms, máx %.1f ms" % [n, falta, mx, r.distrito.sectores.size(), ch[ch.size() / 2], ch[-1]])
	p.process_mode = Node.PROCESS_MODE_INHERIT
	BcnRun.leave(g)
	await fr(5)
	print("SALIR: vuelve la ciudad del juego ", g.has_city(), " · nodo Barcelona quitado ", g.find_child("Barcelona", false, false) == null)

func traza() -> void:
	for z in man.cadenas.slice(2, 7):
		var o := Vector3(z[0], z[1], z[2]); var d := Vector3(z[3], 0, z[4])
		print("--- hueco ", z[5], " barras ", z[8], " Y sobre azotea ", z[7] - z[1], " primera a ", z[5] / (z[8] + 1.0))
		await pon(o - d * 0.12 + Vector3.UP * 0.96, d)
		print("  tras posarse: ", (p.global_position - o).dot(d), " alto ", p.global_position.y - o.y, " estado ", p.state)
		var tr := []
		await corre(func(i, f):
			i.move = Vector2(0, 1); i.jump_pressed = f == 6; i.jump_held = p.state == ST.AIR; i.grab_pressed = p.state == ST.AIR and f % 3 == 0
			if f % 6 == 0: tr.append([f, p.state, snappedf((p.global_position - o).dot(d), 0.1), snappedf(p.global_position.y - o.y, 0.1)]), 70)
		print("  ", tr, moves)

func abiertas(p0: bool) -> Array:
	return man.aberturas.filter(func(a): return (a[5] == 0.0) == p0 and Geometry2D.is_point_in_polygon(Vector2(a[0] + a[3] * 6.0, a[2] + a[4] * 6.0), _zona()))
var cristales := 0
func _oye() -> void:
	r.distrito.roto.connect(func(c: String, _q: Vector3): cristales += int(c == "cristal"))
## entrar corriendo por la planta baja, atravesar y salir; y saltar a la calle desde dentro rompiendo el cristal
func dentro() -> void:
	_oye()
	var l := abiertas(true); l.shuffle(); var n := 0; var ent := 0; var rom := 0; var err := []
	for a in l:
		if n >= 22 or Time.get_ticks_msec() - _t0 > 26000: break
		var nn := Vector3(a[3], 0, a[4]); var c := Vector3(a[0], a[1], a[2])
		r.distrito.reparte(c, true); await fr(2)
		var de := c + nn * 4.0
		if not p.sensor.ray(c + nn * 5.0 + Vector3.UP * 1.0, c + nn * 0.3 + Vector3.UP * 1.0).is_empty(): de = c + nn * 1.5
		var h := p.sensor.ray(de + Vector3.UP * 1.9, de - Vector3.UP * 3.0)
		if h.is_empty(): continue
		n += 1
		await pon((h.position as Vector3) + Vector3.UP * 0.05, -nn)
		var k0 := cristales
		var ok := await corre(func(i, _f2): i.move = Vector2(0, 1); i.sprint = true, 110, func(): return (p.global_position - c).dot(-nn) > 1.2)
		if ok: ent += 1
		else: err.append([c.snapped(Vector3.ONE * 0.1), snappedf((p.global_position - c).dot(-nn), 0.1), snappedf(p.global_position.y - c.y, 0.1), moves.duplicate()])
		if cristales > k0: rom += 1
	print("DENTRO por la calle: entra %d de %d, rompe cristal %d" % [ent, n, rom], " ", err.slice(0, 5))
	var m := abiertas(false).filter(func(a): return a[5] <= 3.0); m.shuffle(); var q := 0; var sal := 0; var ro := 0; var vivo := 0; err = []
	for a in m:
		if q >= 26 or tarde(): break
		var nn := Vector3(a[3], 0, a[4]); var c := Vector3(a[0], a[1], a[2])
		r.distrito.reparte(c, true); await fr(2)
		if not p.sensor.ray(c - nn * 3.6 + Vector3.UP, c + Vector3.UP).is_empty(): continue
		q += 1
		await pon(c - nn * 3.4 + Vector3.UP * 0.05, nn)
		var k0 := cristales
		var ok := await corre(func(i, _f2): i.move = Vector2(0, 1); i.sprint = true; i.jump_pressed = (p.global_position - c).dot(nn) > -0.7 and p.state == ST.GROUND; i.jump_held = p.state == ST.AIR, 90, func(): return (p.global_position - c).dot(nn) > 1.2)
		if ok: sal += 1
		else: err.append([c.snapped(Vector3.ONE * 0.1), snappedf((p.global_position - c).dot(nn), 0.1), moves.duplicate()])
		if cristales > k0: ro += 1
		await corre(func(i, _f2): i.action_pressed = _f % 10 == 0, 160, func(): return p.state == ST.GROUND or p.state == ST.HANG)
		if p.state in [ST.GROUND, ST.HANG]: vivo += 1
	print("DENTRO salto por la ventana: sale %d de %d, rompe cristal %d, acaba de pie o colgado %d" % [sal, q, ro, vivo], " ", err.slice(0, 5))
## subir de planta en planta por el cajón y el agujero del forjado
func subir() -> void:
	var l: Array = man.agujeros.duplicate(); l.shuffle(); var n := 0; var ok := 0; var err := []
	for a in l:
		if n >= 26 or tarde(): break
		var d := Vector3(a[3], 0, a[4]); var c := Vector3(a[0], a[1], a[2])
		r.distrito.reparte(c, true); await fr(2)
		n += 1
		await pon(c - d * 0.55 + Vector3.UP * 1.25, d if n % 2 == 0 else -d)
		var y0 := p.global_position.y
		var y := await corre(func(i, f): i.move = Vector2(0, 1); i.jump_pressed = f % 34 == 6; i.jump_held = f % 34 > 6 and f % 34 < 20; i.grab_pressed = p.state == ST.AIR and f % 3 == 0, 420, func(): return p.global_position.y > float(a[5]) - 0.15 and p.state == ST.GROUND)
		if y: ok += 1
		else: err.append([snappedf(p.global_position.y - y0, 0.1), p.state, moves.slice(0, 6)])
	print("SUBIR de planta por dentro: %d de %d" % [ok, n], " ", err.slice(0, 6))
## la ruta larga: el atleta la corre por el suelo con un piloto sencillo
func ruta1() -> void: await ruta(0.0)
func ruta2() -> void: await ruta(0.33)
func ruta3() -> void: await ruta(0.66)
func ruta(desde := 0.0) -> void:
	var l: Array = man.ruta; l = l.slice(int(l.size() * desde), int(l.size() * (desde + 0.34)) + 1); var hecho := 0.0; var tot := 0.0; var atas := []
	for i in l.size() - 1: tot += Vector2(l[i][0] - l[i + 1][0], l[i][2] - l[i + 1][2]).length()
	var q := Vector3(l[0][0], l[0][1] + 0.2, l[0][2])
	await pon(q, Vector3(l[2][0] - l[0][0], 0, l[2][2] - l[0][2]).normalized())
	var est := {"i": 1, "t": 0, "s": 0}
	await corre(func(i, f):
		var di := Vector3(l[est.i][0] - l[est.i - 1][0], 0, l[est.i][2] - l[est.i - 1][2]).normalized()
		var b := Vector3(l[est.i][0], p.global_position.y, l[est.i][2]); var v := b - p.global_position
		if v.length() < 2.2 and est.i < l.size() - 1: est.i += 1; est.t = 0
		est.t += 1
		var y := p.camera_yaw; v = v.normalized()
		i.move = Vector2(v.x * cos(y) - v.z * sin(y), -v.x * sin(y) - v.z * cos(y)); i.sprint = true
		i.vault_pressed = est.t > 70 and est.t % 25 == 0; i.action_pressed = p.state == ST.HANG and est.t % 12 == 0
		if est.t > 260 and est.i < l.size() - 1:
			atas.append([p.global_position.snapped(Vector3.ONE * 0.1), b.snapped(Vector3.ONE * 0.1), p.state, moves.slice(-3)]); est.i += 1; est.t = 0; est.s += 1; p.global_position = b + Vector3.UP * 0.5
		r.distrito.reparte(p.global_position), 60 * 420, func(): return est.i >= l.size() - 1 or tarde())
	for i in est.i: hecho += Vector2(l[i][0] - l[i + 1][0], l[i][2] - l[i + 1][2]).length()
	print("RUTA larga: %d m de %d recorridos en %.0f s de juego, atascos %d" % [hecho, tot, _f / 60.0, est.s], " ", atas.slice(0, 8))

func traza2() -> void:
	var l: Array = man.ruta
	await pon(Vector3(l[0][0], l[0][1] + 0.2, l[0][2]), Vector3(l[2][0] - l[0][0], 0, l[2][2] - l[0][2]).normalized())
	var b := Vector3(l[2][0], 0, l[2][2])
	await corre(func(i, f):
		var v := b - p.global_position; v.y = 0; v = v.normalized(); var y := p.camera_yaw
		i.move = Vector2(v.x * cos(y) - v.z * sin(y), -v.x * sin(y) - v.z * cos(y)); i.sprint = true
		if f % 10 == 0: print("  ", f, " ", p.global_position.snapped(Vector3.ONE * 0.1), " est ", p.state, " yaw ", snappedf(y, 0.01), " mv ", i.move.snapped(Vector2.ONE * 0.01), " v ", p.velocity.snapped(Vector3.ONE * 0.1), " meta ", b), 90)

## correr por la pared: solo donde hay 5 m de acera libre junto a una fachada lisa a la altura del cuerpo
func pared() -> void:
	var c := calles(); c.shuffle(); var n := 0; var ok := 0; var err := []; var sin := 0
	for q in c:
		if n >= 24 or tarde(): break
		var w := Vector3(q[4], 0, q[5])
		r.distrito.reparte(Vector3(q[0], q[1], q[2]), true); await fr(2)
		var s := suelo_en(q)
		var h := p.sensor.ray(s + Vector3.UP * 1.2, s + Vector3.UP * 1.2 + w * 14.0)
		if h.is_empty(): continue
		var nn := ObstacleSensor.flat(h.normal).normalized(); var tg := nn.cross(Vector3.UP).normalized()
		var a := (h.position as Vector3) - Vector3.UP * 1.15 + nn * 0.75
		var limpio := true
		for y: float in [0.3, 0.9, 1.6, 2.3]:
			if not p.sensor.ray(a + Vector3.UP * y - tg * 0.2, a + Vector3.UP * y + tg * 6.0).is_empty(): limpio = false
		for d: float in [1.5, 3.0, 4.5]:
			if p.sensor.ray(a + tg * d + Vector3.UP * 1.6, a + tg * d + Vector3.UP * 1.6 - nn * 1.1).is_empty(): limpio = false
		if not limpio: sin += 1; continue
		n += 1
		await pon(a, tg)
		if await corre(func(i, f):
			i.move = Vector2(-0.12 if tg.cross(Vector3.UP).dot(nn) > 0.0 else 0.12, 1.0); i.sprint = true; i.jump_pressed = f == 32; i.jump_held = f >= 32, 100, func(): return p.state == ST.WALLRUN): ok += 1
		else: err.append([p.global_position.snapped(Vector3.ONE * 0.1), snappedf((p.global_position - a).dot(nn), 0.1), moves.slice(0, 4)])
	print("SUBIR PARED wall run: %d de %d (sin tramo libre: %d) " % [ok, n, sin], err.slice(0, 6))

func toca1() -> void: await toca_todo(0)
func toca2() -> void: await toca_todo(1)
func toca_todo(mitad := 0) -> void:
	var it := r.interactivo; var res := {}; var falla := []
	var tod: Array = BcnInteractivo.MUEVE.keys() + BcnInteractivo.REACCIONA.keys()
	for idx in tod.size():
		var n: String = tod[idx]
		if idx % 2 != mitad or n in ["escaparate", "vapor"]: continue
		if tarde(): falla.append(n + " (sin tiempo)"); continue
		var a = null
		for k in r.distrito.sectores:
			var l: Array = _lista(k, n)
			for e in l:
				if e[1] < 6.0 and Geometry2D.is_point_in_polygon(Vector2(e[0], e[2]), _zona()): a = e; break
			if a != null: break
		if a == null: falla.append(n + " (no hay)"); continue
		var o := Vector3(a[0], a[1], a[2]); r.distrito.reparte(o, true); await fr(2)
		var c0: int = it.cuenta.get(n, 0)
		for ang in 5:
			var d := Vector3(cos(ang * 1.05), 0, sin(ang * 1.05)); var s := o + d * 3.0
			var h := p.sensor.ray(s + Vector3.UP * 2.2, s - Vector3.UP * 3.0)
			s = h.position + Vector3.UP * 0.05 if not h.is_empty() else o + Vector3.UP * 0.5
			await pon(s, -d)
			if n in ["turismo", "ranchera", "taxi", "furgoneta"]: await pon(o + Vector3.UP * 2.4, -d)
			await corre(func(i, _f2): i.move = Vector2(0, 1); i.sprint = true, 85, func(): return it.cuenta.get(n, 0) > c0)
			if it.cuenta.get(n, 0) > c0: break
		res[n] = it.cuenta.get(n, 0) > c0
		if not res[n]: falla.append(n)
	print("DENTRO interactivo: responden %d de %d clases" % [res.values().count(true), res.size()], " fallan ", falla)
	var l: Array = p.trampolines; var bote := 0; var m := 0
	for k in r.distrito.sectores:
		for z in r.distrito._lee(k).get("toldos", []):
			if m >= 8: break
			var q := Vector3(z[0], z[2] + 2.0, z[1])
			if not Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), _zona()): continue
			m += 1; r.distrito.reparte(q, true); await fr(2)
			p.set_spawn(Transform3D(Basis(), q), Vector3.FORWARD); p.respawn(); var sube := {"v": 0.0}
			await corre(func(_i, _f2): pass, 70, func(): sube.v = maxf(sube.v, p.velocity.y); return sube.v > 2.0)
			if sube.v > 2.0: bote += 1
	print("DENTRO toldos: rebota en %d de %d" % [bote, m])
func secretos() -> void:
	var s := r.secretos; SaveData.records.erase(BcnSecretos.CLAVE)
	for k in s.hecho: s.hecho[k] = false
	var va := func(q: Vector3) -> void:
		r.distrito.reparte(q, true); await fr(2); await pon(q, Vector3.FORWARD); await fr(8)
	var c := s._c
	var tapa := p.sensor.ray(c + Vector3(2, 40, 2), c + Vector3(2, 0.5, 2))
	print("SUBIR claustro cerrado: lo primero que se pisa está a ", snappedf(tapa.position.y - c.y, 0.1) if not tapa.is_empty() else -1.0, " m")
	var pos := {}
	for e in s._campanas: pos[e.n] = e.p
	await va.call(pos.ciudad + Vector3(1.3, 0.1, 0.6)); await fr(200)
	var malo: bool = s.hecho.claustro
	for n in BcnSecretos.ORDEN: await va.call(pos[n] + Vector3(0.0, 0.1, 1.1)); await fr(200)
	print("SUBIR campanas: orden malo abre ", malo, " · orden bueno abre ", s.hecho.claustro)
	await va.call(c + Vector3(2.5, 0.2, 0))
	print("SUBIR claustro abierto: el atleta está dentro a ", snappedf(p.global_position.y - c.y, 0.1), " m del suelo")
	await corre(func(i, f): i.jump_pressed = f == 3; i.jump_held = f >= 3 and f < 12; i.flick = Vector2(0, -1) if f == 8 else Vector2.ZERO; i.tuck = f > 8 and f < 20, 80)
	print("SUBIR easter egg de las ocas: ", s.hecho.ocas, " ", moves)
	for e in s._palancas: await va.call(e.p + Vector3(0.0, 0.1, 0.95))
	await fr(120)
	print("SUBIR palancas: cámara abierta ", s.hecho.cambra, " puertas que quedan ", s._puertas.size())
	var o := Vector3(s.d.simon[0], s.d.simon[2], s.d.simon[1])
	await va.call(o + Vector3(0, 0.3, 3.0))
	for vez in 12:
		if s.hecho.aguja: break
		await fr(330)
		for i in s._serie.duplicate():
			var b: Vector3 = s._bal[i].p
			p.global_position = o + Vector3(0, 1.4, 0); await fr(6)
			p.global_position = b + Vector3.UP * 0.05; p.velocity = Vector3.ZERO; await fr(8)
		p.global_position = o + Vector3(0, 0.3, 3.0)
	print("SUBIR serie de luces: escalera ", s.hecho.aguja, " · monedas ", SaveData.coins)
func parques() -> void:
	await _parques()
func obras() -> void:
	var ok := 0; var n := 0; var alt := []
	for z in man.obras:
		var q := Vector3(z[0], z[1] + 0.3, z[2]); r.distrito.reparte(q, true); await fr(2)
		for k in 2:
			if tarde(): break
			n += 1
			await pon(q + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)); var mx := {"y": 0.0, "m": 0}
			await corre(func(i, f): i.move = Vector2(sin(f * 0.013 + k), 1.0); i.sprint = true; i.jump_pressed = f % 34 == 5; i.jump_held = f % 34 > 5 and f % 34 < 18; i.vault_pressed = f % 34 == 25; i.grab_pressed = f % 5 == 0 and p.state == ST.AIR, 420, func(): mx.y = maxf(mx.y, p.global_position.y - q.y); return false)
			alt.append([snappedf(mx.y, 0.1), moves.size()])
	print("SUBIR obras [altura, movimientos] a ciegas 7 s: ", alt)
func _parques() -> void:
	var pa := []
	for z in man.parques:
		var q := Vector3(z[0], z[1] + 0.2, z[2]); r.distrito.reparte(q, true); await fr(2)
		var cl := {}
		for k in 4:
			await pon(q + Vector3(randf_range(-5, 5), 0.1, randf_range(-3, 3)), Vector3.FORWARD.rotated(Vector3.UP, k * 1.57 + 0.3))
			await corre(func(i, f): i.move = Vector2(sin(f * 0.02 + k * 1.7), 1.0); i.sprint = f % 200 < 120; i.jump_pressed = f % 40 == 5; i.jump_held = f % 40 > 5 and f % 40 < 18; i.vault_pressed = f % 40 == 28; i.grab_pressed = p.state == ST.AIR and f % 6 == 0, 260, func(): return Vector2(p.global_position.x - q.x, p.global_position.z - q.z).length() > 15.0)
			for u in moves: cl[u] = true
		pa.append(cl.keys())
	print("SUBIR parques, movimientos distintos a ciegas: ", pa.map(func(a): return a.size()), " ", pa[0])
	var s: Array = r.salida; await pon(s[0], s[1]); var a0 := p.global_position
	await corre(func(i, _f2): i.move = Vector2(0, 1); i.sprint = true, 150)
	print("SUBIR salida: avanza ", snappedf(p.global_position.distance_to(a0), 0.1), " m · dentro del claustro ", p.global_position.distance_to(r.secretos._c) < 14.0)
## mar: tirarse desde los muros del puerto y nadar (el estado SWIM es del juego)
func mar() -> void:
	var ok := 0; var n := 0; var sale := 0; var ent := []; var ce := Vector3.ZERO
	p.entered_water.connect(func(d: Dictionary): ent.append([d.quality, snappedf(d.height, 0.1)]))
	for b in man.varadas:
		if tarde() or n >= 14: break
		var c := Vector3(b[0], float(man.mar), b[1]); var d := Vector3.ZERO; r.distrito.reparte(c, true); await fr(2)
		for k in 16:                     # hacia dónde está el agua
			var v := Vector3(cos(k * 0.3927), 0, sin(k * 0.3927)); var h := p.sensor.ray(c + v * 14.0 + Vector3.UP * 12.0, c + v * 14.0 + Vector3.DOWN * 3.0); if h.is_empty(): d += v
		if d.length() < 0.5: continue
		d = d.normalized(); n += 1; await pon(c + d * 17.0 + Vector3.UP * 7.0, -d)
		if await corre(func(_i, _f2): pass, 240, func(): return p.state == ST.SWIM): ok += 1
		if await corre(func(i, _f2): var v := c - p.global_position; v = v.normalized(); var y := p.camera_yaw; i.move = Vector2(v.x * cos(y) - v.z * sin(y), -v.x * sin(y) - v.z * cos(y)), 1500, func(): return p.state == ST.GROUND and p.global_position.y > c.y + 0.5): sale += 1
	print("MAR entradas al agua ", ok, " de ", n, " · salen por la rampa ", sale, " · ", ent.slice(0, 8))
## reaparición y suelo bajo los pies en puntos al azar del recorrido y de los parques
func suelos() -> void:
	var mal := []; var n := 0
	for q in man.parques:
		if tarde(): break
		n += 1; await pon(Vector3(q[0] + 0.2, q[1] + 3.6, q[2] + 0.2), Vector3.FORWARD); await fr(70)
		if p.global_position.y < q[1] - 1.5: mal.append(q)
	print("DENTRO parques con suelo ", n - mal.size(), " de ", n, " ", mal)
## toboganes: se baja cada uno dos veces, sin tocar nada y esquivando (rayos por carriles; salto si lo de delante es bajo)
func toboganes() -> void:
	var tb := r.tobogan; var fin := {"n": "", "s": 0.0, "g": 0}; tb.bajada.connect(func(n: String, s: float, g2: int): fin.n = n; fin.s = s; fin.g = g2)
	var solo := -1; var con := []; tb.golpe.connect(func(q: String): con.append(q))
	for a in OS.get_cmdline_user_args(): if a.begins_with("--k="): solo = int(a.substr(4))
	for k in tb.T.size():
		if solo >= 0 and k != solo: continue
		var t: Dictionary = tb.T[k]; var v: PackedVector3Array = t.pts; var largo := 0.0
		for i in v.size() - 1: largo += v[i].distance_to(v[i + 1])
		for modo in [1]:
			if tarde(): break
			fin.n = ""; con.clear(); tb.golpes = 0; tb.en = -1; var d := ObstacleSensor.flat(v[2] - v[1]).normalized(); var md: Dictionary = man.toboganes[k]; var ent: Array = md.get("entrada", [])
			if ent.is_empty(): await pon(v[1] + Vector3.UP * 0.25, d)
			else: await pon(Vector3(ent[0], ent[1] + 0.6, ent[2]), d)          # atajo: se tira por la reja de la calle
			var mx := {"i": 0, "sl": 0, "f": 0, "salto": 0, "j": -99}
			var llega := await corre(func(i, f):
				mx.i = maxi(mx.i, tb.idx); mx.f = f; if p.state == ST.SLIDE: mx.sl += 1
				if modo == 0 or tb.en != k: return
				var c := tb.cerca(p.global_position); if c.is_empty(): return
				var dd: Vector3 = c[3]; var sd := dd.cross(Vector3.UP); var d3: Vector3 = (v[int(c[1]) + 1] - v[int(c[1])]).normalized(); var o := p.global_position - sd * float(c[2]); var w := float(t.w) - 0.45; var best := 0.0; var bl := float(c[2])
				for L in [0.0, -0.45, 0.45, -0.85, 0.85]:       # cada carril se mira siguiendo la curva del canal, a ras de su suelo
					var lib := 0.0; var k0 := int(c[1]); var ant := Vector3.INF
					for kq in range(k0, mini(k0 + 7, v.size() - 1)):
						var dk: Vector3 = ObstacleSensor.flat(v[kq + 1] - v[kq]).normalized(); var sk: Vector3 = dk.cross(Vector3.UP); var q0: Vector3 = v[kq] + sk * (L * w) + (v[kq + 1] - v[kq]) * (float(c[4]) if kq == k0 else 0.5)      # entre puntos: los obstáculos están en los puntos
						var su := p.sensor.ray(q0 + Vector3.UP * 2.2, q0 + Vector3.DOWN * 2.5); var pk: Vector3 = (su.position if not su.is_empty() else q0) + Vector3.UP * 0.5
						if ant != Vector3.INF:
							var hit := {}
							for an in [-0.34, 0.34]:
								var hh := p.sensor.ray(ant + sk * an, pk + sk * an); if not hh.is_empty() and (hit.is_empty() or ant.distance_to(hh.position) < ant.distance_to(hit.position)): hit = hh
							if not hit.is_empty(): lib += ant.distance_to(hit.position); break
							lib += ant.distance_to(pk)
						ant = pk
					if lib > best + 0.6: best = lib; bl = L * w
				if OS.has_environment("TRAZA") and f % 20 == 0 and f < 700: print("  f ", f, " idx ", tb.idx, " lat ", snappedf(c[2], 0.01), " carril ", snappedf(bl, 0.01), " libre ", snappedf(best, 0.1), " est ", p.state)
				var x := clampf((bl - float(c[2])) * 1.6, -1.0, 1.0); var y := p.camera_yaw; var vv := sd * x + dd * 0.3
				i.move = Vector2(vv.x * cos(y) - vv.z * sin(y), -vv.x * sin(y) - vv.z * cos(y))
				var a3 := p.global_position + Vector3.UP * 0.22; var bajo := p.sensor.ray(a3, a3 + d3 * 6.0); var a4 := p.global_position + Vector3.UP * 0.85
				var a5 := p.global_position + Vector3.UP * 0.58; var ancho := true        # un tronco cruza todo el canal: a los lados se ve a la misma distancia
				if not bajo.is_empty():
					for an in [-1.0, 1.0]:
						var hb := p.sensor.ray(a3 + sd * an, a3 + sd * an + d3 * 6.0); if hb.is_empty() or absf(a3.distance_to(bajo.position) - (a3 + sd * an).distance_to(hb.position)) > 0.5: ancho = false
				if not bajo.is_empty() and ancho and absf((bajo.normal as Vector3).y) < 0.5 and p.sensor.ray(a5, a5 + d3 * 7.0).is_empty() and p.sensor.ray(a4, a4 + d3 * 7.0).is_empty() and p.state == ST.SLIDE and f - mx.j > 45: mx.j = f; mx.salto += 1
				i.jump_pressed = f == mx.j; i.jump_held = f >= mx.j and f - mx.j < 9
				, 7200, func(): return fin.n != "" or tarde())
			print("TOBOGAN ", t.nombre, " (", snappedf(largo, 1.0), " m) ", "esquivando" if modo else "sin tocar nada", ": llega ", llega and fin.n != "", " en ", snappedf(fin.s, 0.1), " s de juego, golpes ", con.size(), ", tramo ", mx.i, "/", v.size(), ", deslizando ", int(100.0 * mx.sl / maxf(mx.f, 1)), " % del tiempo, saltos ", mx.salto, " · golpes contra ", con, " · anillas ", t.cog, "/", t.an.size(), " · saltos del recorrido ", Array(t.f).count(2), " · movimientos ", _cuenta(moves), " · acaba en ", p.global_position.snappedf(0.1), " estado ", p.state)
			if md.has("salida"):               # al final, quieto sobre la placa: aparece en la calle del destino
				var sa: Array = md.salida; await corre(func(i2, _f3): i2.move = Vector2.ZERO, 240, func(): return p.global_position.distance_to(Vector3(sa[0], sa[1], sa[2])) < 4.0)
				print("  ATAJO ", t.nombre, " → ", md.get("destino", ""), ": entra por la reja ", not ent.is_empty(), ", sale a la calle ", p.global_position.distance_to(Vector3(sa[0], sa[1], sa[2])) < 4.0, " a ", snappedf(Vector3(ent[0], ent[1], ent[2]).distance_to(Vector3(sa[0], sa[1], sa[2])) if not ent.is_empty() else 0.0, 1.0), " m de la entrada · acaba en ", p.global_position.snappedf(0.1), " estado ", p.state)
## pozos: se cae por la boca hasta la galería y se vuelve a subir
func pozos() -> void:
	var baja := 0; var sube := 0; var n := 0; var prof := []; var paso: int = maxi(1, man.pozos.size() / 5)
	for w in range(0, man.pozos.size(), paso):
		if tarde(): break
		var z: Array = man.pozos[w]; n += 1; var c := Vector3(z[0], z[1], z[2]); var y0 := float(z[3]); var H := c.y - y0; var nn := maxi(2, ceili(H / 1.85))
		var ce := 1.0; var AN := [Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0)]
		await pon(c + Vector3(0, 0.6, 0), Vector3.FORWARD)          # se tira por la boca sin tocar nada
		var vmax := [0.0]
		if await corre(func(_i, _f2): vmax[0] = minf(vmax[0], p.velocity.y), 1200, func(): return p.global_position.y < y0 + 0.4 and p.state == ST.GROUND): baja += 1; prof.append([snappedf(H, 0.1), "vel. máx", snappedf(vmax[0], 0.1)])
		else: prof.append([snappedf(H, 0.1), "se queda a", snappedf(p.global_position.y - y0, 0.1), c.snappedf(0.1), p.state, snappedf(vmax[0], 0.1)]); continue
		var pl := Vector3(c.x - 2.25, y0, c.z)
		await corre(func(i, _f2): var v := pl - p.global_position; i.move = Vector2(v.x, -v.z).limit_length(1.0) * 0.6 if Vector2(v.x, v.z).length() > 0.35 else Vector2.ZERO, 600, func(): return p.global_position.y > c.y - 0.5)
		if p.global_position.y > c.y - 0.5: sube += 1
	print("DENTRO pozos: baja hasta la galería ", baja, " de ", n, " · vuelve a la calle por la placa ", sube, " · profundidad ", prof)
## viaje: dentro del tren hasta el final del trayecto: tiene que aparecer en el andén del otro barrio, y al salir volver la ciudad del juego
func viaje() -> void:
	var g = r.game; var antes := BcnDistrito.lugar; var ida := []
	for v in 2:
		var mt: BcnMetro = (OriginsRun.active as BcnRun).metro; var t: Dictionary = mt.trenes[0]; t.s = t.L - 45.0; t.fase = "sale"; t.vel = 6.0
		await fr(3); var b: Node3D = t.coches[1]; g.place_player_at(b.global_transform * Vector3(0, 1.3, 0), Vector3.FORWARD)
		for i in 900:
			await get_tree().physics_frame
			if BcnDistrito.lugar != antes: break
		await fr(120); ida.append([BcnDistrito.lugar.trim_prefix(BcnDistrito.DIR), g.player.global_position.snappedf(0.1), g.player.state, g.player.is_on_floor()]); antes = BcnDistrito.lugar
	OriginsRun.leave(g, true); await fr(5); print("METRO viaje entre barrios: ", ida, " · al salir kill_y ", g.player.t.kill_y)
## metro: bajar en el ascensor de la calle, entrar andando en el vagón, viajar dentro, ir por el techo, saltar de coche a coche y de tren a tren
func metro() -> void:
	var mt := r.metro; var ls: Array = man.metro; mt.viaja = false
	for a_ in OS.get_cmdline_user_args(): if a_.begins_with("--k=") and a_.substr(4).is_valid_int(): ls = [ls[int(a_.substr(4))]]
	for li in ls.size():
		var l: Dictionary = ls[li]; var pasa := {"fin": 0, "vias": 0}
		mt.trayecto.connect(func(): pasa.fin += 1); mt.atropello.connect(func(): pasa.vias += 1)
		var tr: Array = mt.trenes.filter(func(q): return q.nombre == l.nombre and q.tipo == l.tipo); var t: Dictionary = tr[0]
		var a: Array = man.ascensores[man.metro.find(l) * 4]; var baja := false
		if a.size() > 0:
			await pon(Vector3(a[0], a[1] + 0.2, a[2]), Vector3.FORWARD); await fr(75); baja = p.global_position.distance_to(Vector3(a[3], a[4], a[5])) < 3.5
		# entrar por la puerta con el tren parado
		var dentro := func(c: int) -> Vector3: return (t.coches[c] as Node3D).global_transform.affine_inverse() * p.global_position
		await corre(func(_i, _f): pass, 5000, func(): return t.fase == "para" and t.t > 8.0)
		var b: Node3D = t.coches[1]; var o: Dictionary = tr[1]; var hacia := (b.global_position - mt._en(o, float(o.para))); var ld := signf(b.global_transform.basis.x.dot(hacia))
		await pon(b.global_transform * Vector3(ld * 3.0, 1.4, 4.5), -b.global_transform.basis.x * ld); var y0 := p.camera_yaw
		var entra := await corre(func(i, _f): var vv := b.global_transform * Vector3(0, 1.2, 4.5) - p.global_position; i.move = Vector2(vv.x * cos(p.camera_yaw) - vv.z * sin(p.camera_yaw), -vv.x * sin(p.camera_yaw) - vv.z * cos(p.camera_yaw)).limit_length(0.55) if Vector2(vv.x, vv.z).length() > 0.25 else Vector2.ZERO, 300, func(): return absf(dentro.call(1).x) < 0.5 and p.state == ST.GROUND)
		await corre(func(_i, _f): pass, 900, func(): return t.fase == "sale"); var q0 := p.global_position; var l0: Vector3 = dentro.call(1); var peor := [0.0]
		var trz := OS.has_environment("TRAZA")
		await corre(func(_i, f):
			if trz and f < 3000 and (f % 240 == 0 or (not p.is_on_floor() and f % 3 == 0) or p.state != ST.GROUND and f % 5 == 0): print("  tr f", f, " loc ", (dentro.call(1) as Vector3).snappedf(0.01), " est ", p.state, " suelo ", p.is_on_floor(), " vel ", snappedf(t.vel, 0.1), " s ", snappedf(t.s, 0.1), " fin ", pasa.fin)
			peor[0] = maxf(peor[0], (dentro.call(1) as Vector3).distance_to(l0) if pasa.fin == 0 and p.global_position.distance_to(b.global_position) < 9.0 else 0.0), 4200, func(): return pasa.fin > 0)
		var viaje := q0.distance_to(b.global_position)
		print("METRO ", l.tipo, " ", l.nombre, ": baja en ascensor ", baja, " · entra andando ", entra, " · viaja dentro ", snappedf(viaje, 1.0), " m, se mueve del sitio ", snappedf(peor[0], 0.01), " m · al final vuelve al andén ", pasa.fin > 0)
		# techo: corre y salta de coche en coche con el tren en marcha
		await corre(func(_i, _f): pass, 6000, func(): return t.fase == "para" and t.t < 2.0 and t.t > 1.0); var u: Node3D = t.coches[2]
		await pon(u.global_transform * Vector3(0, 3.8, 3.0), -u.global_transform.basis.z); await corre(func(_i, _f): pass, 900, func(): return t.vel > 6.0); var lz := [0]; var cae := [false]; var salt := [0]
		await corre(func(i, f):
			var k := -1
			for c in 3: if absf((dentro.call(c) as Vector3).z) < 7.0 and (dentro.call(c) as Vector3).y > 3.3 and absf((dentro.call(c) as Vector3).x) < 1.5: k = c
			if k >= 0 and p.is_on_floor(): lz[0] = maxi(lz[0], 2 - k)
			if trz and (f % 20 == 0 or not p.is_on_floor() and f % 4 == 0): print("  th f", f, " k ", k, " loc0 ", (dentro.call(0) as Vector3).snappedf(0.01), " est ", p.state, " suelo ", p.is_on_floor(), " v ", p.velocity.snappedf(0.1), " ", snappedf(t.vel, 0.1))
			if (dentro.call(0) as Vector3).y < 2.0: cae[0] = true
			var c0: Vector3 = dentro.call(maxi(k, 0)); i.move = Vector2(0, 1) if k != 0 or c0.z > 0.0 else Vector2.ZERO
			var fw := (t.coches[maxi(k - 1, 0)] as Node3D).global_transform * Vector3(0, 0, -3.0) - p.global_position; p.camera_yaw = atan2(-fw.x, -fw.z)
			i.jump_pressed = k > 0 and c0.z < -5.6 and p.is_on_floor() and f % 6 == 0; i.jump_held = i.jump_pressed
			if i.jump_pressed: salt[0] += 1
			, 420, func(): return cae[0] or (lz[0] == 2 and (dentro.call(0) as Vector3).z < 0.5))
		if cae[0]: print("  techo: acabó el trayecto ", pasa.fin > 1, " · local ", (dentro.call(0) as Vector3).snappedf(0.1), " · s ", snappedf(t.s, 1.0), "/", snappedf(t.L, 1.0))
		print("METRO techo: coches que ha saltado ", lz[0], " de 2, saltos ", salt[0], ", se cae ", cae[0], ", tren a ", snappedf(t.vel, 0.1), " m/s")
		# de tren a tren: con los dos en la estación, del techo de uno al del otro
		for q_ in [t, o]: q_.s = q_.para - 20.0; q_.vel = 6.0; q_.fase = "viene"
		await corre(func(_i, _f): pass, 1500, func(): return t.fase == "para" and o.fase == "para" and minf(t.t, o.t) > 3.0 or tarde())
		if t.fase == "para" and o.fase == "para":
			var m: Node3D = t.coches[1]; var d := (((o.coches[1] as Node3D).global_position - m.global_position) as Vector3); d.y = 0; d = d.normalized()
			await pon(m.global_transform * Vector3(0, 3.8, 0) - d * 0.9, d); p.camera_yaw = atan2(-d.x, -d.z)
			var ok := await corre(func(i, f): p.camera_yaw = atan2(-d.x, -d.z); i.move = Vector2(0, 1); i.jump_pressed = f == 6; i.jump_held = f >= 6 and f < 20, 90, func(): var z: Vector3 = (o.coches[1] as Node3D).global_transform.affine_inverse() * p.global_position; return absf(z.x) < 1.4 and z.y > 3.3 and p.is_on_floor())
			print("METRO de tren a tren: ", ok)
		else: print("METRO de tren a tren: no coinciden en la estación")
		await corre(func(_i, _f): pass, 5000, func(): return t.fase == "viene" and t.para - t.s > 55.0 and t.vel > 6.0); var v0: Vector3 = mt._en(t, t.s + 28.0)
		var n0: int = pasa.vias; await pon(v0 + Vector3(0, 0.2, 0), Vector3.FORWARD); await fr(200); print("METRO en la vía: lo aparta ", pasa.vias > n0, " · estado ", p.state, " · queda a ", snappedf(p.global_position.y - v0.y, 0.1), " m sobre el carril")
## ascensores: quieto en la plataforma, aparece arriba
func ascensores() -> void:
	var ok := 0
	for a in man.ascensores.slice(0, int(man.get("n_ascensores", 99))):
		await pon(Vector3(a[0], a[1] + 0.2, a[2]), Vector3.FORWARD); await fr(90)
		if p.global_position.distance_to(Vector3(a[3], a[4], a[5])) < 3.0 and p.state == ST.GROUND: ok += 1
		else: print("  ascensor ", a, " -> acaba en ", p.global_position.snappedf(0.1), " estado ", p.state)
	print("DENTRO ascensores: sube ", ok, " de ", int(man.get("n_ascensores", man.ascensores.size())))
func _cuenta(l: Array) -> Dictionary:
	var o := {}
	for m in l: o[m] = int(o.get(m, 0)) + 1
	return o

## Objetos sueltos: caer encima sostiene; andar contra ellos frena; correr contra ellos los lanza
func sueltos() -> void:
	var inter = r.interactivo; var zona_ := BcnDistrito.lugar
	for tipo: String in ["silla", "cubo", "papelera", "pizarra", "cono", "saco"]:
		var L := []
		for f in DirAccess.get_files_at(zona_):
			if f.begins_with("s_") and f.ends_with(".json"):
				for e in (BcnDistrito._json(zona_ + f).get("piezas", {}) as Dictionary).get(tipo, []): L.append(e)
		var n := 0; var pisa := 0; var vuela := 0
		for i in mini(6, L.size()):
			var e: Array = L[i * maxi(L.size() / 6, 1)]; var alto: float = BcnInteractivo.MUEVE[tipo][0].y * float(e[4]); var q := Vector3(e[0], e[1], e[2]); n += 1
			await pon(q + Vector3(0, alto + 0.6, 0), Vector3.FORWARD); await corre(func(_a, _b): pass, 60, func(): return false)
			if p.is_on_floor() and p.global_position.y > q.y + alto - 0.08: pisa += 1
			var antes := int(inter.cuenta.get(tipo, 0)); var dir := Vector3.FORWARD
			for a in 16:      # desde un lado despejado
				var d := Vector3(sin(a * PI / 8), 0, cos(a * PI / 8)); var ray := PhysicsRayQueryParameters3D.create(q + Vector3(0, 1.3, 0) + d * 0.6, q + Vector3(0, 1.3, 0) + d * 5.5, 1); var bajo := PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.45, 0) + d * 0.9, q + Vector3(0, 0.45, 0) + d * 5.5, 1)
				if p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and p.get_world_3d().direct_space_state.intersect_ray(bajo).is_empty(): dir = -d; break
			await pon(q - dir * 5.0 + Vector3(0, 0.1, 0), dir)
			await corre(func(inp, _b): inp.move = Vector2(0, 1); inp.sprint = true, 90, func(): return int(inter.cuenta.get(tipo, 0)) > antes)
			if int(inter.cuenta.get(tipo, 0)) > antes: vuela += 1
		print("SUELTOS ", tipo, ": ", n, " probados · sostiene al atleta ", pisa, " · sale despedido al correr ", vuela)

## Módulos añadidos a la calle: se saltan o se suben los bajos, se agarran las barras altas
func modulos() -> void:
	var bajos := []; var altas := []
	for f in DirAccess.get_files_at(BcnDistrito.lugar):
		if not (f.begins_with("s_") and f.ends_with(".json")): continue
		for q in (BcnDistrito._json(BcnDistrito.lugar + f).get("cajas", []) as Array):
			if q[0] != "parkour": continue
			var a := maxf(q[4], q[6]); var b := minf(q[4], q[6])
			if a > 1.5 and b < 0.9 and q[5] > 0.4 and q[5] < 1.5: bajos.append(q)
			elif a > 1.5 and b < 0.12 and q[5] < 0.12: altas.append(q)
	bajos.shuffle(); altas.shuffle(); var n := 0; var pasa := 0; var m := 0; var coge := 0; var como := {}
	for q: Array in bajos:
		if n >= 24 or Time.get_ticks_msec() - _t0 > 32000: break
		var c := Vector3(q[1], q[2] + q[5] * 0.5, q[3]); var u := Vector3(cos(q[7]), 0, -sin(q[7])); var d := (u if q[4] < q[6] else u.cross(Vector3.UP)).normalized(); r.distrito.reparte(c, true); await fr(2)
		var s := suelo_en([c.x - d.x * 3.0, c.y, c.z - d.z * 3.0]); var h := c.y - s.y
		if h < 0.35 or h > 1.3 or not p.sensor.ray(s + Vector3.UP * 1.5, c + Vector3.UP * 0.4 + d * 1.5).is_empty() or not p.sensor.ray(s + Vector3.UP * 0.25, c - d * 0.6 - Vector3.UP * (h - 0.25)).is_empty(): continue
		n += 1; await pon(s + Vector3.UP * 0.05, d); var y0 := s.y
		var ok := await corre(func(i, f): i.move = Vector2(0, 1); i.vault_pressed = f % 10 == 4; i.jump_pressed = f == 30, 130, func(): return (p.global_position - c).dot(d) > 0.5 or (p.is_on_floor() and p.global_position.y > y0 + h - 0.1))
		if ok: pasa += 1
		else: como[moves.duplicate()] = 1
	for q: Array in altas:
		if m >= 24 or Time.get_ticks_msec() - _t0 > 62000: break
		var c := Vector3(q[1], q[2], q[3]); var u := Vector3(cos(q[7]), 0, -sin(q[7])); var d := (u if q[4] < q[6] else u.cross(Vector3.UP)).normalized(); r.distrito.reparte(c, true); await fr(2)
		var s := suelo_en([c.x - d.x * 3.2, c.y, c.z - d.z * 3.2]); var h := c.y - s.y
		if h < 2.2 or h > 2.95 or not p.sensor.ray(s + Vector3.UP * 0.4, Vector3(c.x, s.y + 0.4, c.z)).is_empty() or not p.sensor.ray(s + Vector3.UP * 1.4, Vector3(c.x, s.y + 1.4, c.z)).is_empty(): continue
		m += 1; await pon(s + Vector3.UP * 0.05, d)
		if await corre(func(i, f):
			i.move = Vector2(0, 1); var x := (c - p.global_position).dot(d)
			i.jump_pressed = f > 5 and x < 1.75 and p.state == ST.GROUND; i.jump_held = p.state == ST.AIR; i.grab_pressed = p.state == ST.AIR and f % 4 == 0; i.grab_held = p.state == ST.AIR, 110, func(): return p.state == ST.HANG): coge += 1
	print("MODULOS en el barrio: ", bajos.size(), " muretes y bancos, ", altas.size(), " barras · pasa por encima ", pasa, " de ", n, " · se cuelga ", coge, " de ", m, " ", como.keys().slice(0, 3))

## Trepar el monumento por sus hiladas salientes
func monumento() -> void:
	var col := {}
	for f in DirAccess.get_files_at(BcnDistrito.lugar):
		if not (f.begins_with("s_") and f.ends_with(".json")): continue
		for q in (BcnDistrito._json(BcnDistrito.lugar + f).get("cajas", []) as Array):
			if q[0] == "parkour" and absf(q[5] - 0.18) < 0.01 and minf(q[4], q[6]) < 0.4: var k := "%d_%d" % [roundi(q[1] / 1.5), roundi(q[3] / 1.5)]; col[k] = col.get(k, []) + [q]
	var sa := Vector3(man.salida[0], man.salida[2], man.salida[1]); var L := col.values().filter(func(l): return l.size() >= 5); L.shuffle(); var alto := L.filter(func(l): return l.size() > 18); L = alto if alto.size() > 4 else L; var n := 0; var al := []
	for l: Array in L:
		if n >= 4 or Time.get_ticks_msec() - _t0 > 130000: break
		l.sort_custom(func(a, b): return a[2] < b[2]); var q: Array = l[0]; var c := Vector3(q[1], q[2], q[3]); var u := Vector3(cos(q[7]), 0, -sin(q[7])); var w := (u if q[4] < q[6] else u.cross(Vector3.UP)).normalized(); r.distrito.reparte(c, true); await fr(2)
		if p.sensor.ray(c + w * 1.6 - Vector3.UP * 0.6, c - w * 0.6 - Vector3.UP * 0.6).is_empty(): w = -w
		var s := suelo_en([c.x + w.x * 1.6, c.y, c.z + w.z * 1.6])
		if c.y - s.y > 4.5 or c.y - s.y < 1.0: print('  descartada ', c, ' suelo ', s.y); continue
		n += 1; await pon(s + Vector3.UP * 0.05, -w); var y0 := s.y; var mx := {"y": y0}
		await corre(func(i, f): i.move = Vector2(0, 1); i.jump_pressed = f == 12 or f == 26 or (f > 40 and f % 40 == 0); i.jump_held = i.jump_pressed; i.grab_pressed = p.state == ST.AIR and f % 4 == 0, 1100, func(): mx.y = maxf(mx.y, p.global_position.y); return mx.y > y0 + 24.0)
		al.append(snappedf(mx.y - y0, 0.1)); print('  vía ', c.snappedf(0.1), ' sale de ', s.snappedf(0.1), ' sube ', mx.y - y0, ' acaba ', p.global_position.snappedf(0.1), ' ', moves.slice(0, 8))
	print("MONUMENTO: ", L.size(), " vías de escalada · altura ganada en 18 s: ", al)


func caso() -> void:
	var s := Vector3(-55.85, -3.777, 112.98); var d := Vector3(0.862046, 0.0, -0.506831)
	for k in 5:
		var dd := d.rotated(Vector3.UP, (k - 2) * 0.03); await pon(s, dd); var tr := []; var de := [0]
		await corre(func(i, f):
			i.move = Vector2(0, 1); i.sprint = true; i.jump_pressed = f % 45 == 25; i.jump_held = f % 45 > 25 and f % 45 < 33; i.vault_pressed = f % 60 == 50
			if f % 12 == 0: tr.append([p.global_position.snappedf(0.1), p.state]), 260, func():
			var qq := PhysicsPointQueryParameters3D.new(); qq.position = p.global_position + Vector3.UP * 0.95; qq.collision_mask = 1
			if not p.get_world_3d().direct_space_state.intersect_point(qq).is_empty(): de[0] += 1
			return false)
		print("CASO ", k, " fotogramas con el cuerpo dentro de algo ", de[0], " ", tr)

## Cuánto cuesta cada parte por paso (microsegundos), con el atleta parado y luego moviéndose por el barrio
func coste() -> void:
	var sa := Vector3(man.salida[0], man.salida[2], man.salida[1]); await pon(sa, Vector3.FORWARD); await fr(60)
	var N := []
	for n in [r] + r.root.find_children("*", "", true, false):
		if n is Object and n.get_script() != null and n is Node: N.append(n)
	for n: Node in N:
		for m in ["_process", "_physics_process"]:
			if n.has_method(m) and not n == p:
				var t0 := Time.get_ticks_usec()
				for i in 60: n.call(m, 1.0 / 60.0)
				var us := (Time.get_ticks_usec() - t0) / 60.0
				if us > 5.0: print("COSTE ", n.get_script().resource_path.get_file(), " ", m, " ", snappedf(us, 1.0), " us")
	var t1 := Time.get_ticks_usec(); for i in 60: r.tick(1.0 / 60.0)
	print("COSTE BcnRun.tick ", (Time.get_ticks_usec() - t1) / 60.0, " us")
	var d := r.distrito; var K: Array = d.man.sectores; var a := [0, 0, 0, 0, 0]; var mx := [0, 0, 0, 0, 0]
	for k in K.slice(0, 16):
		var kk := Vector2i(k[0], k[1]); d._datos.erase(kk)
		var t := Time.get_ticks_usec(); d._lee(kk); var t2 := Time.get_ticks_usec(); var viejo = d.cuerpos.get(kk); d.cuerpos.erase(kk)
		d._empieza(kk); var pasos := 0; var peor := 0; var t4 := Time.get_ticks_usec()
		while true:
			var q := Time.get_ticks_usec(); pasos += 1; var fin: bool = d._sigue(kk, q + d.PLAZO); peor = maxi(peor, Time.get_ticks_usec() - q)
			if fin: break
		var t5 := Time.get_ticks_usec(); d.cuerpos[kk].queue_free(); d.cuerpos.erase(kk)
		if viejo: d.cuerpos[kk] = viejo
		var v := [t2 - t, t5 - t4, peor, pasos]
		for i in 4: a[i] += v[i]; mx[i] = maxi(mx[i], v[i])
	print("COSTE sector (media/máx ms): leer datos ", a[0] / 16000.0, "/", mx[0] / 1000.0, " · choque entero ", a[1] / 16000.0, "/", mx[1] / 1000.0, " · peor paso ", a[2] / 16000.0, "/", mx[2] / 1000.0, " · pasos ", a[3] / 16.0)
	# paseo de verdad por la ruta, a 9 m/s: cuánto tarda cada paso de física del mapa
	var P: Array = man.ruta; var L := []; var gran := 0
	await fr(60); d.set_physics_process(false); r.interactivo.set_physics_process(false); p.set_physics_process(false)
	var i := 0.0
	while int(i) < P.size() - 1 and Time.get_ticks_msec() - _t0 < 55000:
		var q: Array = P[int(i)]; p.global_position = Vector3(q[0], 0.0 if q.size() < 3 else q[1], q[-1]); i += 0.075
		await get_tree().physics_frame
		var t := Time.get_ticks_usec(); d._physics_process(1.0 / 60.0); r.interactivo._physics_process(1.0 / 60.0); L.append((Time.get_ticks_usec() - t) / 1000.0)
	L.sort(); print("COSTE paseo de ", L.size(), " pasos (ms por paso): media ", snappedf(L.reduce(func(a_, b_): return a_ + b_, 0.0) / L.size(), 0.01), " · 99 % por debajo de ", L[int(L.size() * 0.99)], " · peores ", L.slice(-5), " · pasos de más de 4 ms: ", L.filter(func(v): return v > 4.0).size())
	print("COSTE objetos vigilados ", r.interactivo._sec.values().map(func(l): return l.size()))

func _lista(k: Vector2i, n: String) -> Array:
	var f: PackedFloat32Array = r.distrito._lee(k).piezas.get(n, [PackedFloat32Array()])[0]
	return range(f.size() / 8).map(func(i): return Array(f.slice(i * 8, i * 8 + 8)))
