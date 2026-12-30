extends "res://tests/movimiento/circuito.gd"
## Trucos sacados de vídeos del usuario, medidos en el cuerpo que se ve: TD RAIZ (apoyo de una mano) y la patada del tirabuzón y medio.
##   godot --headless --fixed-fps 60 res://tests/movimiento/trucos.tscn -- --solo=trucos [--caso=td_raiz|td_raiz_izq]
var caso := ""

func _escenario() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--caso="): caso = a.substr(7)
	super._escenario()

func hueso(n: String) -> Vector3:
	var sk := rig.human.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n))).origin

func c_trucos() -> void:
	caja(Vector3(210, -0.5, -20), Vector3(12, 1, 120), Color(0.45, 0.47, 0.5))
	for n in ["td_raiz", "td_raiz_izq", "td_mantenido"]:
		if caso == "" or caso == n: await _raiz(n, -1 if n == "td_raiz_izq" else 1)
	for n: String in PATADA:
		if caso == "" or caso == n: await _patada(n, PATADA[n])
	if caso == "" or caso == "caida": await _caida()

const PATADA := {"atras_uno_y_medio": [-1.0, 1.0, 9.42], "delante_uno_y_medio": [1.0, 1.0, 9.42], "atras_izq": [-1.0, -1.0, 9.42], "delante_izq": [1.0, -1.0, 9.42], "atras_uno": [-1.0, 1.0, 6.28]}      # [flick, sentido del giro, giro]

func _patada(n: String, c: Array) -> void:
	Settings.trick_controls = 0
	await pon(Vector3(210, 0.05, -30))
	moves.clear()
	var d := {"tw": 0.0, "va": 0, "cae": -1, "alta": 0.0, "abre": 0.0, "ant": {}, "ant2": {}, "tiron": 0.0, "que": "", "p": Vector3.INF, "pie": false, "corre": 0.0, "bajo": 9.0}
	await corre(n, func(it, _k):
		it.stick_twist = true
		it.jump_pressed = f == 6
		it.flick = Vector2(0, c[0]) if f == 6 else Vector2.ZERO
		it.tuck = f < 31
		it.jump_held = f < 31
		it.twist = c[1] if f >= 14 and d.tw < float(c[2]) - (0.9 if c[0] < 0.0 else 2.2) else 0.0, 160, func(): return d.cae > 0 and f > d.cae + 36, func():
		var pl := hueso("ball_l")
		var pr := hueso("ball_r")
		var pe := hueso("pelvis")
		var ps := {"cabeza": hueso("Head"), "pelvis": pe, "pie_l": pl, "pie_r": pr}
		if d.va > 20:
			for h: String in ps:      # tirón = cambio de velocidad de un fotograma a otro
				if d.ant.has(h) and d.ant2.has(h):
					var a: float = ((ps[h] as Vector3) - (d.ant[h] as Vector3) * 2.0 + (d.ant2[h] as Vector3)).length()
					if a > d.tiron: d.tiron = a; d.que = "%s f%d" % [h, f]
		d.ant2 = d.ant
		d.ant = ps
		if d.cae < 0 and d.va > 20 or f == d.cae: d.abre = maxf(d.abre, rad_to_deg((pl - pe).angle_to(pr - pe)))
		if d.cae > 0 and f <= d.cae + 6: d.alta = maxf(d.alta, maxf(pl.y, pr.y))
		if d.cae > 0 and f <= d.cae + 20:
			var ap := pl if pl.y < pr.y else pr
			if d.p == Vector3.INF and f >= d.cae + 2: d.p = ap; d.pie = pl.y < pr.y
			if d.p != Vector3.INF: d.corre = maxf(d.corre, Vector2(ap.x - d.p.x, ap.z - d.p.z).length() if d.pie == (pl.y < pr.y) else 0.0)
		if caso != "" and f > 40: print("A %d pl %s pr %s pel %s w %.2f cl %.2f cr %.2f v %.1f u %.2f" % [f, pl, pr, pe, rig._pat_w, float(rig.contact_w.get("fl", 0.0)), float(rig.contact_w.get("fr", 0.0)), player.speed(), d.tw / TAU])
		if d.cae > 0: d.bajo = minf(d.bajo, minf(pl.y, pr.y))
		if player.state == S.AIR:
			d.va += 1
			d.tw = absf(float(player.tricks.total.twist))
			if caso != "": print("P %d tw %.2f flip %.2f ttg %.2f vy %.1f kind %s set %s goal %d" % [f, d.tw, float(player.tricks.total.pitch), player.time_to_ground(), player.velocity.y, rig.last_kind, str(player.tricks.settled.get("twist")), int(player.tricks.goal.twist)])
		elif d.va > 10 and d.cae < 0: d.cae = f, Vector3(1, 0.1, 0), func(): return f >= 6, 2, 3.4, 56)
	RenderingServer.render_loop_enabled = false
	var med := absf(float(c[2]) - 9.42) < 0.1      # uno y medio: patada en tijera y recepción con una pierna
	var ok: bool = absf(d.tw - float(c[2])) < 0.2 and d.tiron < 0.3 and d.bajo > -0.02
	ok = ok and (d.abre > 95.0 and d.alta > 0.95 and d.corre < 0.12 and "Kick Landing" in moves if med else d.abre < 70.0 and d.alta < 0.4)
	print("[%s] %s: giro %.2f vueltas, %d fotogramas de vuelo, piernas abiertas %.0f°, pie arriba al caer %.2f, el de apoyo corre %.2f, lo más bajo %.2f, tirón %.2f %s %s" % ["OK" if ok else "FAIL", n, d.tw / TAU, d.va, d.abre, d.alta, d.corre, d.bajo, d.tiron, d.que, moves])

func _raiz(n: String, lado: int) -> void:
	await pon(Vector3(210, 0.05, -30))
	moves.clear()
	var ma := "l" if lado > 0 else "r"
	var d := {"t": 0.0, "mano": 0, "otra": 9.0, "corre": 0.0, "p": Vector3.INF, "alta": 0.0, "gap": 9.0, "abre": 0.0, "bajo": 9.0, "ant": {}, "vl": 0.0, "vr": 0.0, "salto": 0.0, "que": "", "g0": 0.0}
	await corre(n, func(it, _k):
		it.move = Vector2.ZERO
		if n == "td_mantenido":      # el botón SCOOT pulsado 0,2 s: empieza como scoot y sale el raiz
			if f == 6: it.skill_request = "scoot"
			if f == 16: it.skill_request = "td_raiz"
		elif f == 6: player._start_skill("td_raiz", lado), 140, func(): return d.t > 0.0 and player.state == S.GROUND, func():
		if player.state != S.SKILL: return
		d.t += 1.0 / 60.0
		var m := hueso("hand_" + ma)
		var ps := {}
		for h in ["pelvis", "neck_01", "Head", "hand_l", "hand_r", "ball_l", "ball_r"]:
			ps[h] = hueso(h) if rig.human.skeleton.find_bone(h) >= 0 else Vector3.ZERO
			if d.ant.has(h) and d.t > 0.08 and (ps[h] as Vector3).distance_to(d.ant[h]) > d.salto: d.salto = (ps[h] as Vector3).distance_to(d.ant[h]); d.que = "%s s%.2f" % [h, player.skill.s]
			d.bajo = minf(d.bajo, (ps[h] as Vector3).y)
		d.vl = (ps.ball_l as Vector3).distance_to(d.ant.get("ball_l", ps.ball_l))
		d.vr = (ps.ball_r as Vector3).distance_to(d.ant.get("ball_r", ps.ball_r))
		d.ant = ps
		if float(rig.contact_w.get("h" + ma, 0.0)) > 0.98:
			d.mano += 1
			if d.p == Vector3.INF: d.p = m
			d.corre = maxf(d.corre, Vector2(m.x - d.p.x, m.z - d.p.z).length())
			d.gap = minf(d.gap, m.y)
			d.otra = minf(d.otra, hueso("hand_" + ("r" if ma == "l" else "l")).y)
			d.alta = maxf(d.alta, maxf(ps.ball_l.y, ps.ball_r.y))
			var v1: Vector3 = ps.ball_l - ps.pelvis
			d.abre = maxf(d.abre, rad_to_deg(v1.angle_to(ps.ball_r - ps.pelvis)))
		if caso != "": print("T s %.2f mano %s w %.2f pelvis %.2f cabeza %.2f pie_l %.2f pie_r %.2f vl %.2f vr %.2f" % [player.skill.s, m, float(rig.contact_w.get("h" + ma, 0.0)), ps.pelvis.y, ps.Head.y, ps.ball_l.y, ps.ball_r.y, d.vl, d.vr]), Vector3(1, 0.1, 0), func(): return f >= 6, 2, 3.4, 56)
	RenderingServer.render_loop_enabled = false
	var ok: bool = d.mano >= 12 and d.corre < 0.1 and d.otra > 0.25 and d.alta > 1.2 and d.abre > 95.0 and d.bajo > -0.02 and d.salto < 0.34
	print("[%s] %s: mano clavada %d fotogramas (corre %.2f, muñeca a %.2f), la otra a %.2f, pie más alto %.2f, piernas abiertas %.0f°, lo más bajo %.2f, mayor salto %.2f %s, dura %.2f" % ["OK" if ok else "FAIL", n, d.mano, d.corre, d.gap, d.otra, d.alta, d.abre, d.bajo, d.salto, d.que, d.t])


## CAÍDA LIBRE: de pecho, se ladea, se frena, encadena dos mortales sin tocar suelo (cada uno avisa) y cae como un héroe.
func _caida() -> void:
	Settings.trick_controls = 0
	caja(Vector3(210, -0.5, -30), Vector3(80, 1, 80), Color(0.45, 0.47, 0.5))
	await pon(Vector3(210, 0.05, -30))
	player.global_position = Vector3(210, 170, -30)
	player.velocity = Vector3.ZERO
	player._set_state(S.AIR)
	moves.clear()
	adelanto = float(OS.get_environment("ADEL")) if OS.has_environment("ADEL") else 0.05
	var d := {"avisos": [], "pecho": 0.0, "pecho2": 0.0, "lado": 0.0, "freno_v": 0.0, "v": 0.0, "cae": -1, "w_tras": 0.0, "x": 0.0, "heroe": false, "fin_eje": 9.0, "bajo": 9.0, "mano": 9.0, "rod": 9.0, "t1": -1}
	player.truco_en_el_aire.connect(func(n, _i): d.avisos.append("%s f%d" % [n, f]))
	await corre("caida", func(it, _k):
		it.stick_twist = true
		it.move = Vector2(-1, 0) if f >= 170 and f < 220 else (Vector2(0, -1) if f >= 235 and f < 285 else Vector2.ZERO)
		it.flick = Vector2(0, -1) if f == 300 else (Vector2(0, 1) if f == 400 else Vector2.ZERO)
		it.tuck = (f >= 300 and f < 322) or (f >= 400 and f < 422)
		it.twist = 1.0 if f >= 406 and f < 422 else 0.0, 900, func(): return d.cae > 0 and f > d.cae + 130, func():
		var c: RefCounted = player.caida_l
		var eje := (hueso("Head") - hueso("pelvis")).normalized()
		if f == 160: d.pecho = eje.y; d.v = -player.velocity.y; d.x = player.global_position.x
		if f == 219: d.lado = player.global_position.x - d.x
		if f == 284: d.freno_v = -player.velocity.y
		if d.avisos.size() == 1 and d.t1 < 0: d.t1 = f; d["fin_eje"] = eje.y
		if d.t1 > 0 and f == d.t1 + 50: d.w_tras = c.wp; d.pecho2 = eje.y
		if caso != "" and f % 6 == 0: print("C %d y %.1f vy %.1f w %.2f act %s heroe %s tr %s pitch %.2f eje %.2f st %d %s" % [f, player.global_position.y, player.velocity.y, c.w, c.activa, c.heroe, player.tricks.active, float(player.tricks.total.pitch), eje.y, player.state, rig.last_kind])
		if c.heroe: d.heroe = true
		if d.cae < 0 and f > 30 and player.state != S.AIR: d.cae = f
		if d.cae > 0 and f > d.cae + 20 and f < d.cae + 60:
			d.mano = minf(d.mano, hueso("hand_l").y)
			d.rod = minf(d.rod, hueso("calf_r").y)
			d.bajo = minf(d.bajo, hueso("pelvis").y), (Vector3(float(OS.get_environment("VX")), 0.7, float(OS.get_environment("VZ"))) if OS.has_environment("HEROE") else Vector3(2.4, 1.5, -3.2)), (func(): return (player.global_position.y < 9.0) if OS.has_environment("HEROE") else f > 120) if OS.has_environment("CADA") else Callable(), int(OS.get_environment("CADA")) if OS.has_environment("CADA") else 7, 3.4 if OS.has_environment("HEROE") else 5.6, 900 if OS.has_environment("CADA") else 110)
	adelanto = 0.0
	RenderingServer.render_loop_enabled = false
	check("caída: se echa de pecho sola", d.pecho < 0.3 and d.pecho > -0.6, "cabeza-cadera vertical %.2f" % d.pecho)
	check("caída: no pasa de la velocidad de un cuerpo abierto", d.v < 23.5 and d.v > 15.0, "%.1f m/s" % d.v)
	check("caída: el joystick lo lleva a un lado", d.lado < -2.0, "%.1f m" % d.lado)
	check("caída: se frena abriéndose", d.freno_v < d.v - 4.0, "%.1f → %.1f m/s" % [d.v, d.freno_v])
	check("caída: dos trucos en el aire, cada uno avisa", d.avisos.size() >= 2, str(d.avisos))
	check("caída: el mortal acaba mirando hacia la caída, no de pie", float(d.fin_eje) < 0.35, "cabeza-cadera vertical %.2f al completarlo" % float(d.fin_eje))
	check("caída: tras el truco vuelve a la postura de pecho", d.w_tras > 0.9 and d.pecho2 < 0.3, "w %.2f eje %.2f" % [d.w_tras, d.pecho2])
	check("caída: entra con el mortal y cae como un héroe", d.heroe and "Hero Landing" in moves and bails == 0, "%s caídas %d" % [str(moves), bails])
	check("caída: sentadilla honda con una mano en el suelo (rodillas sin tocarlo)", d.mano < 0.2 and d.rod > 0.12 and d.bajo < 0.5, "mano %.2f rodilla %.2f cadera %.2f" % [d.mano, d.rod, d.bajo])
	check("caída: acaba de pie", player.state == S.GROUND and hueso("Head").y > 1.5, "estado %d cabeza %.2f" % [player.state, hueso("Head").y])
