extends Node3D
## Prueba permanente de la ESCALADA LIBRE: doble SALTO para agarrarse, subir al objeto, trepar en todas direcciones, esquinas y cornisas.
var game: Node; var pl: PlayerController; var mv := Vector2.ZERO; var salta := false; var bien := 0; var tot := 0; var salida := ""; var fot := 0; var cam: Camera3D; var lado := 0.0; var ant_k := ""; var mat: StandardMaterial3D
var cajas := []; var ant := {}; var peor := {}; var cuenta := {}; var nf := 0; var mide := false; var sigue_q := 0; var zoom := ""; var que_hace := ""; var corre := false; var mantiene := false; var man := false
## Lo que hay metido un punto dentro de una caja (m); negativo = fuera
func dentro(q: Vector3) -> float:
	var m := -9.0
	for b: AABB in cajas:
		var d := (q - b.get_center()).abs() - b.size * .5
		m = maxf(m, -maxf(d.x, maxf(d.y, d.z)))
	return m
func nota(que: String, v: float, tope: float) -> void:
	var k := "%s · %s" % [que, etiqueta()]
	cuenta[que] = cuenta.get(que, 0) + int(v > tope)
	if v > tope and v > float(peor.get(k, [0.0])[0]): peor[k] = [v, "f%d s%.2f %s" % [nf, pl.escalada.fase(), (pl.global_position - Vector3(0, 60, 0)).snapped(Vector3.ONE * .01)]]
func etiqueta() -> String:
	return "%s [%s]" % [{3: "corre por el muro", 4: "sube corriendo", 5: "colgado", 6: String(pl.escalada.m.get("tipo", ""))}.get(int(pl.state), "?"), que_hace]
## Huesos de verdad de la malla, en cada fotograma dibujado
func _process(dt: float) -> void:
	if not mide or pl == null or not pl.state in [3, 4, 5, 6]: ant.clear(); return
	nf += 1
	var r: BodyRig = game.rig; var sk: Skeleton3D = r.human.skeleton
	var g := func(b: String) -> Transform3D: return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))
	var a2 := {}
	for sd in ["l", "r"]:
		var ma: Transform3D = g.call("hand_" + sd); var co: Transform3D = g.call("lowerarm_" + sd); var ho: Transform3D = g.call("upperarm_" + sd)
		var nu: Vector3 = (g.call("middle_01_" + sd) as Transform3D).origin
		var pi: Transform3D = g.call("foot_" + sd); var bo: Transform3D = g.call("ball_" + sd); var ro: Transform3D = g.call("calf_" + sd); var ca: Transform3D = g.call("thigh_" + sd)
		var pun := 0.0
		for d in ["index", "middle", "ring", "pinky", "thumb"]:
			var a: Vector3 = (g.call("%s_02_%s" % [d, sd]) as Transform3D).origin; var b: Vector3 = (g.call("%s_03_%s" % [d, sd]) as Transform3D).origin
			pun = maxf(pun, dentro(b + (b - a).normalized() * .02))
		nota("dedos dentro cm", pun * 100, 1.0); nota("muñeca dentro cm", dentro(ma.origin) * 100, -2.0); nota("nudillos dentro cm", dentro(nu) * 100, -0.5)
		if OS.get_cmdline_user_args().has("--fila"):
			var mt: Array = r.human.hand_goals.get(sd, [Vector3.ZERO]); var nn: Vector3 = pl.escalada.agarre.get("n", Vector3.UP); var wp: Vector3 = pl.escalada.agarre.get("e", Vector3.ZERO)
			print("F%d %s %s s%.2f est%d | muñ %.1f meta %.1f pt %.1f | dif %.1f | ded %.1f w%.2f | hombro-meta %.1f | %s" % [nf, sd, que_hace, pl.escalada.fase(), pl.state, (ma.origin - wp).dot(nn) * 100, (mt[0] - wp).dot(nn) * 100, ((r.esc_ult.get("h" + sd, Vector3.ZERO) as Vector3) - wp).dot(nn) * 100, ma.origin.distance_to(mt[0]) * 100, pun * 100, float(r.contact_w.get("h" + sd, 0.0)), ho.origin.distance_to(mt[0]) * 100, (co.origin - ho.origin).snapped(Vector3.ONE * .01)])
		nota("codo dentro cm", dentro(co.origin) * 100, -1.0); nota("rodilla dentro cm", dentro(ro.origin) * 100, -5.0)
		var pta := bo.origin + (bo.origin - pi.origin).slide(Vector3.UP).normalized() * .07
		nota("puntera dentro cm", dentro(pta) * 100, 1.5); nota("planta dentro cm", dentro(bo.origin) * 100, 0.0)
		nota("muñeca grados", rad_to_deg((ma.origin - co.origin).angle_to(nu - ma.origin)), 75.0)
		var tob := rad_to_deg((ro.origin - pi.origin).angle_to(bo.origin - pi.origin)); nota("tobillo recogido grados", 90.0 - tob, 42.0); nota("tobillo estirado grados", tob, 160.0)
		nota("codo cerrado grados", 180.0 - rad_to_deg((ho.origin - co.origin).angle_to(ma.origin - co.origin)), 156.0)
		nota("rodilla cerrada grados", 180.0 - rad_to_deg((ca.origin - ro.origin).angle_to(pi.origin - ro.origin)), 158.0)
		var der := pl.facing.cross(Vector3.UP) * (1.0 if sd == "r" else -1.0)
		nota("rodilla cruzada cm", -(ro.origin - ca.origin).dot(der) * 100, 8.0 if pl.state != 3 else 22.0)      # corriendo por el muro los pies van por una línea
		var pun_m := {"mano": ma.origin, "codo": co.origin, "pie": pi.origin, "punta": bo.origin, "rodilla": ro.origin}
		for k in pun_m:
			var kk: String = k + sd; a2[kk] = pun_m[k]
			if ant.has(kk):
				var v: Vector3 = (pun_m[k] - ant[kk]) / dt; a2["v" + kk] = v
				if ant.has("v" + kk): nota("tirón %s m/s" % k, (v - ant["v" + kk]).length(), 6.0)
				var h: String = ("h" if k == "mano" else "f") + sd
				if k in ["mano", "punta"] and float(r.contact_w.get(h, 0.0)) > .9999 and float(ant.get("w" + h, 0.0)) > .9999: nota("resbala %s cm/s" % k, v.length() * 100, 12.0)
		a2["wh" + sd] = r.contact_w.get("h" + sd, 0.0); a2["wf" + sd] = r.contact_w.get("f" + sd, 0.0)
		a2["d" + sd] = ma.basis.orthonormalized(); a2["e" + sd] = pi.basis.orthonormalized()
		if ant.has("d" + sd): nota("giro mano grados/f", rad_to_deg((ant["d" + sd] as Basis).get_rotation_quaternion().angle_to((a2["d" + sd] as Basis).get_rotation_quaternion())), 22.0); nota("giro pie grados/f", rad_to_deg((ant["e" + sd] as Basis).get_rotation_quaternion().angle_to((a2["e" + sd] as Basis).get_rotation_quaternion())), 22.0)
	ant = a2
func drive(i: InputIntent, _f: int) -> void:
	i.move = mv; i.jump_pressed = salta; i.jump_held = salta or mantiene; salta = false; i.sprint = corre
func ok(n: String, b: bool, x := "") -> void:
	tot += 1; bien += int(b); print("[%s] %s  %s" % ["OK" if b else "FAIL", n, x])
func caja(c: Vector3, t: Vector3, col := Color(.55, .52, .47)) -> void:
	var b := StaticBody3D.new(); var s := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = t; s.shape = x; b.add_child(s)
	var m := MeshInstance3D.new(); var q := BoxMesh.new(); q.size = t; m.mesh = q; var mt := StandardMaterial3D.new(); mt.albedo_color = col; m.material_override = mat if mat and t.x < 50.0 else mt; b.add_child(m)
	add_child(b); b.global_position = c + Vector3(0, 60, 0); cajas.append(AABB(c + Vector3(0, 60, 0) - t * .5, t))
func esp(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		if OS.get_cmdline_user_args().has("--traza"):
			var k := "%d %s" % [pl.state, pl.escalada.m.get("tipo", "") if pl.state == 6 else ""]
			if k != ant_k or Engine.get_physics_frames() % 40 == 0: ant_k = k; print("T ", k, " ", (pl.global_position - Vector3(0, 60, 0)).snapped(Vector3.ONE * .01), " mv ", mv, " f ", pl.facing.snapped(Vector3.ONE * .1), " ", pl.air_kind)
		if salida != "":
			var f: Vector3 = pl.facing; var de := f.cross(Vector3.UP)
			var o := pl.global_position + Vector3.UP * 1.1
			cam.global_position = o - f * 2.6 * cos(lado) + de * 2.9 * sin(lado) + Vector3.UP * .5
			cam.look_at(o); cam.make_current()
			if zoom != "":
				var q: Vector3 = (game.rig.limb_end(zoom + "l") + game.rig.limb_end(zoom + "r")) * .5
				cam.global_position = q - f * .95 * cos(lado) + de * 1.0 * sin(lado) + Vector3.UP * (.35 if zoom == "h" else .15); cam.look_at(q)
			if i % 4 == 0: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [salida, fot]); fot += 1
func pon(p: Vector3, f := Vector3.FORWARD) -> void:
	mv = Vector2.ZERO; pl.set_spawn(Transform3D(Basis(), p + Vector3(0, 60, 0)), f); pl.respawn(); pl.camera_yaw = atan2(-f.x, -f.z); await esp(30)
func doble() -> void:
	salta = true; await esp(16); salta = true; await esp(24)
func y() -> float: return pl.global_position.y - 60.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): salida = a.substr(6); DirAccess.make_dir_recursive_absolute(salida)
		if a.begins_with("--lado="): lado = float(a.substr(7))
		if a.begins_with("--zoom="): zoom = a.substr(7)
		if a == "--manos": man = true
		if a == "--mide" or a == "--manos": mide = true; process_priority = 1000
	game = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 3: await get_tree().physics_frame
	game.start_mode("freerun"); pl = game.player; game.router.enabled = true; game.router.scripted = drive
	if salida != "":
		cam = Camera3D.new(); cam.fov = 55; add_child(cam); game.ui.visible = false
	if salida != "":
		mat = StandardMaterial3D.new(); mat.albedo_texture = load("res://assets/ruinas/tex/brick_c.jpg"); mat.normal_enabled = true; mat.normal_texture = load("res://assets/ruinas/tex/brick_n.png"); mat.uv1_triplanar = true; mat.uv1_world_triplanar = true; mat.uv1_scale = Vector3.ONE * .4
	caja(Vector3(0, -.5, 0), Vector3(80, 1, 80), Color(.75, .7, .6))
	caja(Vector3(0, 1.3, -6), Vector3(4, 2.6, 4))              # objeto alto
	caja(Vector3(14, 5, -6), Vector3(5, 10, 5))                # torre de 10 m
	caja(Vector3(-14, 1.75, -6), Vector3(5, 3.5, 5))           # bloque con borde a 3,5 m
	caja(Vector3(30, 5, -6), Vector3(6, 10, 1)); caja(Vector3(27.5, 5, -3), Vector3(1, 10, 5))   # rincón
	caja(Vector3(0, 5, 24), Vector3(60, 10, 1)); 
	var S := PlayerController.State
	if man: await manos(); informe(); get_tree().quit(); return
	if salida != "":
		if OS.get_cmdline_user_args().has("--cornisa"):
			await pon(Vector3(-13, .1, -2.9)); await doble(); salta = false; await esp(30); mv = Vector2(1, 0); await esp(200); mv = Vector2.ZERO; await esp(20); salta = true; await esp(80)
		elif OS.get_cmdline_user_args().has("--rincon"):
			await pon(Vector3(28.45, .1, -5.1)); await doble(); mv = Vector2(0, 1); await esp(240)
		else:
			await pon(Vector3(14, .1, -2.9)); await doble(); await esp(14); mv = Vector2(0, 1); await esp(135); mv = Vector2(1, 0); await esp(70); mv = Vector2(-.7, .7); await esp(70)
			mv = Vector2.ZERO; await esp(20); salta = true; await esp(70); salta = true; await esp(66)
		get_tree().quit(); return
	await pon(Vector3(0, .1, -3.3)); await doble()
	ok("doble SALTO delante de un objeto alto: agarrado", pl.state in [S.HANG, S.CLIMB_UP] and y() < 1.4, "estado %d y %.2f" % [pl.state, y()])
	salta = true; await esp(75)
	ok("otro SALTO: subido encima", pl.state == S.GROUND and absf(y() - 2.6) < .1, "y %.2f" % y())
	await pon(Vector3(14, .1, -2.9)); await doble()
	ok("doble SALTO delante de una pared: agarrado a ella", pl.trepar.activa(), "estado %d y %.2f" % [pl.state, y()])
	var y0 := y(); await esp(40)
	ok("quieto en la pared no resbala", pl.trepar.activa() and absf(y() - y0) < .08, "%.3f" % (y() - y0))
	mv = Vector2(0, 1); await esp(150); y0 = y()
	ok("joystick arriba: sube", pl.trepar.activa() and y0 > 2.0, "y %.2f" % y0)
	mv = Vector2.ZERO; await esp(40); y0 = y()
	var x0 := pl.global_position.x; mv = Vector2(1, 0); await esp(60)
	ok("derecha", pl.trepar.activa() and pl.global_position.x > x0 + .4 and absf(y() - y0) < .3, "%.2f" % (pl.global_position.x - x0))
	mv = Vector2.ZERO; await esp(40)
	x0 = pl.global_position.x; mv = Vector2(-1, 0); await esp(90)
	ok("izquierda", pl.trepar.activa() and pl.global_position.x < x0 - .6, "%.2f" % (pl.global_position.x - x0))
	mv = Vector2.ZERO; await esp(30); x0 = pl.global_position.x; y0 = y(); mv = Vector2(.7, .7); await esp(60)
	ok("diagonal", pl.global_position.x > x0 + .25 and y() > y0 + .25, "%.2f %.2f" % [pl.global_position.x - x0, y() - y0])
	mv = Vector2.ZERO; await esp(30); y0 = y(); mv = Vector2(0, -1); await esp(75)
	ok("abajo", pl.trepar.activa() and y() < y0 - .5, "%.2f" % (y() - y0))
	y0 = y(); mv = Vector2.ZERO; await esp(30); y0 = y(); salta = true; await esp(45)
	ok("SALTO en la pared: impulso largo", pl.trepar.activa() and y() > y0 + .55, "%.2f" % (y() - y0))
	mv = Vector2(1, 0); await esp(330)
	ok("dobla la esquina hacia fuera", pl.trepar.activa() and pl.facing.dot(Vector3.LEFT) > .9, "%s %s" % [pl.facing, pl.global_position - Vector3(14, 60, -6)])
	pl.camera_yaw = PI / 2
	mv = Vector2(0, 1)
	for i in 700:
		await esp(1)
		if pl.state == S.GROUND: break
	mv = Vector2.ZERO; await esp(20)
	ok("escala los 10 m hasta arriba y se sube", pl.state == S.GROUND and y() > 9.9, "estado %d y %.2f" % [pl.state, y()])
	await pon(Vector3(30, .1, -5.1)); await doble(); mv = Vector2(0, 1); await esp(70); mv = Vector2(-1, 0); await esp(260)
	ok("rincón: sigue por la pared de al lado", pl.trepar.activa() and pl.facing.dot(Vector3.LEFT) > .9, "%s %s" % [pl.facing, pl.global_position - Vector3(30, 60, -6)])
	mv = Vector2.ZERO; await esp(20); mv = Vector2(0, -1); pl.camera_yaw = PI / 2; await esp(260)
	ok("baja hasta el suelo y queda de pie", pl.state == S.GROUND and y() < .1, "estado %d y %.2f" % [pl.state, y()])
	await pon(Vector3(-14, .1, -2.9)); await doble(); mv = Vector2(0, 1)
	for i in 200:
		await esp(1)
		if pl.escalada.activa() and String(pl.escalada.m.get("tipo", "")) == "alcanza": pl.escalada.m.sigue = false; break
	mv = Vector2.ZERO; await esp(60)
	ok("llega al borde y se cuelga", pl.state == S.HANG, "estado %d y %.2f" % [pl.state, y()])
	x0 = pl.global_position.x; mv = Vector2(1, 0); await esp(80)
	ok("de lado por la cornisa", pl.global_position.x > x0 + .8 and pl.state in [S.HANG, S.CLIMB_UP], "%.2f" % (pl.global_position.x - x0))
	await esp(210)
	ok("la cornisa dobla la esquina", pl.facing.dot(Vector3.LEFT) > .9 and pl.state in [S.HANG, S.CLIMB_UP], "%s %s" % [pl.facing, pl.global_position - Vector3(-14, 60, -6)])
	mv = Vector2.ZERO; await esp(50); pl.camera_yaw = PI / 2; mv = Vector2(0, -1); await esp(70)
	ok("del borde baja a la pared", pl.trepar.activa(), "estado %d y %.2f" % [pl.state, y()])
	if mide: informe()
	print("%d/%d pruebas superadas (TREPAR)" % [bien, tot]); get_tree().quit()

func informe() -> void:
	print("MIDE %d fotogramas" % nf)
	for k in cuenta:
		if cuenta[k] > 0: print("  %-28s %d fotogramas malos" % [k, cuenta[k]])
	var o := peor.keys(); o.sort()
	for k in o: print("    %-58s %.1f  %s" % [k, peor[k][0], peor[k][1]])
## Manos y pies en todas las direcciones: ocho rumbos con paso y con impulso, esquinas, cornisa y carrera por la pared
func manos() -> void:
	var rumbos := {"arriba": Vector2(0, 1), "arriba-der": Vector2(.7, .7), "derecha": Vector2(1, 0), "abajo-der": Vector2(.7, -.7), "abajo": Vector2(0, -1), "abajo-izq": Vector2(-.7, -.7), "izquierda": Vector2(-1, 0), "arriba-izq": Vector2(-.7, .7)}
	var solo := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--solo="): solo = a.substr(7)
	if solo in ["", "rumbos"]:
		que_hace = "agarrarse"; await pon(Vector3(14, .1, -2.9)); await doble(); que_hace = "arriba"; mv = Vector2(0, 1); await esp(150)
		for k in rumbos:
			que_hace = k; mv = rumbos[k]; await esp(75); que_hace = "parar " + k; mv = Vector2.ZERO; await esp(45)
			if k in ["arriba", "derecha", "izquierda", "abajo-izq"]:
				que_hace = "impulso " + k; mv = rumbos[k]; await esp(2); salta = true; await esp(24); mv = Vector2.ZERO; await esp(50)
	if solo in ["", "muro"]:
		for lz in [1.0, -1.0]:
			que_hace = "muro a la derecha" if lz > 0.0 else "muro a la izquierda"
			for v in 2:
				await pon(Vector3(-12.0 * lz, .1, 22.9), Vector3(lz, 0, 0)); corre = true; mv = Vector2(0, 1); await esp(62)
				mv = Vector2(0, 1); salta = true; mantiene = true
				for i in 120:
					await esp(1)
					if pl.state == 3 and v == 1 and pl.state_time > .35: salta = true; await esp(8); break
					if pl.state == 0 and i > 30: break
				corre = false; mantiene = false
		que_hace = "vertical"
		for v in 3:
			await pon(Vector3(14, .1, 2.5 if v < 2 else 4.5)); corre = v == 2; mv = Vector2(0, 1)
			for i in 200:
				await esp(1)
				if pl.global_position.z < -2.05 and pl.state == 0: salta = true
				if pl.state == 4 and v == 1 and pl.state_time > .25: que_hace = "vertical y se agarra"; salta = true; await esp(110); break
				if pl.state == 0 and i > 110: break
			corre = false; que_hace = "vertical"
	if solo in ["", "bordes"]:
		que_hace = "rincón arriba"; await pon(Vector3(28.45, .1, -5.1)); await doble(); mv = Vector2(0, 1); await esp(120); que_hace = "rincón dobla"; mv = Vector2(-1, 0); await esp(110)
		que_hace = "esquina"; await pon(Vector3(15.6, .1, -2.9)); await doble(); mv = Vector2(0, 1); await esp(50); mv = Vector2(1, 0); await esp(150)
		for sx in [1.0, -1.0]:
			que_hace = "cornisa " + ("der" if sx > 0 else "izq"); await pon(Vector3(-14, .1, -2.9)); await doble(); await esp(30); mv = Vector2(sx, 0); await esp(230)
