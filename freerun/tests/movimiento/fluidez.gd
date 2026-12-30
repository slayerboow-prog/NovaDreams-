extends "res://tests/movimiento/circuito.gd"
## FLUIDEZ A MÁXIMA VELOCIDAD: cada paso de obstáculo y cada mortal, a esprint, medido fotograma a fotograma en el cuerpo que se ve.
##   · parón: cuánto cae la velocidad de avance de la cadera respecto a la de carrera
##   · tirón: cambio de velocidad de la cadera, o giro de un hueso, de un fotograma al siguiente
##   · congelado: fotogramas seguidos en los que brazos y piernas casi no se mueven
##   godot --headless --fixed-fps 60 res://tests/movimiento/fluidez.tscn -- --solo=fluidez [--caso=…] [--tanda=i/n]
const CASOS := {      # nombre: [alto, fondo, técnica pedida ("" = la que salga con SALTO), distancia, mínimo de avance]
	"pasavallas": [0.75, 0.3, "", 1.3], "pasavallas_cerca": [0.75, 0.3, "", 0.8], "valla_lejos": [1.0, 0.06, "", 1.5], "valla_cerca": [1.0, 0.06, "", 0.8],
	"cajon": [0.5, 1.2, "", 1.2], "caja_auto": [1.0, 1.0, "", 1.5], "kong": [1.0, 1.0, "kong", 1.6], "kong_valla": [1.0, 0.06, "kong", 1.6], "kong_doble": [1.0, 1.9, "double_kong", 1.6],
	"kash": [1.0, 1.0, "kash", 1.5], "reverse": [0.9, 0.4, "reverse", 1.2], "thief": [0.9, 0.3, "thief", 1.2], "reverso_caja": [1.0, 0.8, "", 1.2],
	"subir_kong": [1.0, 3.6, "kong_up", 1.6], "sideflip_muro": [1.0, 0.6, "side", 4.0, 0.86], "sideflip_valla": [0.8, 0.3, "side", 3.8, 0.86],
	"front_muro": [0.95, 0.5, "front", 3.6], "front_medio": [0.9, 0.5, "front", 2.4, 0.86], "lado_a_tope": [0.95, 0.5, "side", 3.4], "salto_1pie": [0.0, 0.0, "", 0.5], "salto_2pies": [0.0, 0.0, "", 0.5]}
const HUESOS := ["thigh_l", "thigh_r", "calf_l", "calf_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "spine_02", "Head"]
var caso := ""

func _escenario() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--caso="): caso = a.substr(7)
	super._escenario()

func c_fluidez() -> void:
	var k := 0
	for n: String in CASOS:
		k += 1
		if caso != "" and caso != n: continue
		if tanda.y > 0 and k % tanda.y != tanda.x: continue
		await _uno(n, CASOS[n])

func _uno(n: String, c: Array) -> void:
	var x := 210.0
	var z0 := -30.0
	var cuerpos := get_child_count()
	caja(Vector3(x, -0.5, -20), Vector3(12, 1, 120), Color(0.45, 0.47, 0.5))
	if c[0] > 0.0: caja(Vector3(x, c[0] * 0.5, z0 - c[1] * 0.5), Vector3(4, c[0], c[1]))
	await pon(Vector3(x, 0.05, z0 + c[3] + 12.0))
	moves.clear()
	var sk := rig.human.skeleton
	var ids := []
	for h: String in HUESOS: ids.append(sk.find_bone(h))
	var d := {"va": -1, "sale": -1, "cae": -1, "z": [], "y": [], "g": [], "q": [], "s": [], "ff": 0, "palma": [], "pv": [], "pa": {}, "z_sale": 9999.0}
	await corre("%s" % n, func(it, _k):
		it.move = Vector2(0, 1.0 if c.size() < 5 else c[4])
		it.sprint = c.size() < 5
		if d.va < 0 and player.global_position.z - z0 <= c[3]:
			d.va = f
			if c[2] == "":
				it.jump_pressed = true
				it.jump_pies = 2 if n == "salto_2pies" else 1
				it.jump_charge = 0.3 if n == "salto_2pies" else 0.05
			elif c[2] in ["side", "front"]:
				it.flip_press = 0 if c[2] == "side" else 2
				it.jump_pressed = true
				Settings.trick_controls = 5
			else:
				player.vault_pref = c[2]
				player.vault_pref_t = 0.4
				it.vault_pressed = true, 520, func(): return d.cae >= 0 and f > d.cae + (80 if OS.has_environment("LARGO") else 36), func():
		if d.sale < 0 and d.va >= 0 and player.state != S.GROUND: d.sale = f
		if c[2] in ["side", "front"] and player.empuje.activo and caso != "": print("EMP t %.2f th %.2f hecho %s mano %.2f pos %s punto %s v %s" % [player.empuje.t, player.empuje.th, player.empuje.hecho, player.empuje.mano(), player.global_position, player.empuje.punto, player.velocity])
		if d.sale >= 0 and d.cae < 0 and player.state == S.GROUND:
			d.cae = f
			# dónde despega y dónde cae respecto al muro, y cuánto tiempo del vuelo llevan las piernas sin moverse
			var q: Array = d.pv
			var quietas := 0
			var racha := 0
			var peor := 0
			for v: float in q:
				racha = racha + 1 if v < 1.2 else 0
				peor = maxi(peor, racha)
				if v < 1.2: quietas += 1
			print("D %s: despega a %.2f m del muro, cae a %.2f m de él, %d fotogramas en el aire, piernas quietas %d (seguidos %d), cabeza a %.2f m del borde del muro, pico %.1f rad/s" % [n, d.z_sale - z0, (z0 - float(c[1])) - player.global_position.z, q.size(), quietas, peor, float(d.get("cab", 9.0)), q.max() if q.size() > 0 else 0.0])
		if d.sale >= 0 and d.cae < 0 and player.empuje.activo:
			var cz := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
			var pu: Vector3 = player.empuje.punto
			d["cab"] = minf(float(d.get("cab", 9.0)), Vector2(cz.z - pu.z, cz.y - pu.y).length())
		if OS.has_environment("PASO") and d.sale >= 0 and (d.cae < 0 or f < d.cae + 16):
			var bl := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_l")).origin
			var br := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_r")).origin
			var ang := []
			for sd in ["l", "r"]:
				var a1 := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("thigh_" + sd))).origin
				var a2 := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("calf_" + sd))).origin
				var a3 := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + sd))).origin
				ang.append(rad_to_deg((a2 - a1).angle_to(a3 - a2)))
			print("MALLA %d rodilla l %.0f r %.0f cerca %d hecho %s activo %s" % [f - d.sale, ang[0], ang[1], player.empuje.cerca, player.empuje.hecho, player.empuje.activo])
			print("L %d est %d raiz %.2f pie_l %.2f pie_r %.2f z_l %.2f z_r %.2f cad_l %s cad_r %s rod_l %.2f rod_r %.2f ttg %.2f" % [f - d.sale, player.state, player.global_position.y, bl.y, br.y, z0 - bl.z, z0 - br.z, rig.pose.hip_l, rig.pose.hip_r, rig.pose.knee_l.x, rig.pose.knee_r.x, player.time_to_ground()])
		if d.sale >= 0 and d.cae < 0:
			if d.z_sale > 9000.0: d.z_sale = player.global_position.z
			var vv := 0.0
			for j: String in ["hip_l", "hip_r", "knee_l", "knee_r"]:
				var r: Vector3 = (rig.joints[j] as Node3D).rotation
				if d.pa.has(j): vv = maxf(vv, (r - (d.pa[j] as Vector3)).length() * 60.0)
				d.pa[j] = r
			d.pv.append(vv)
		var pel := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
		# girando, lo que avanza parejo es el centro del cuerpo: la cadera da la vuelta alrededor de él
		var cen: Vector3 = rig.masa() if c[2] in ["side", "front"] else pel
		d.z.append(-cen.z); d.y.append(cen.y); d.s.append(f)
		# la palma que se ve sobre la tapa: cuánto le falta para tocarla (m) y cuánto lleva subido el hombro de ese brazo
		var top: float = c[0]
		var toca := [9.0, "", 0.0, 0.0]
		for sd: String in ["l", "r"]:
			var hm := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_" + sd)).origin
			var hd := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("middle_01_" + sd)).origin
			var pm := hm.lerp(hd, 0.7)
			var fz := z0 - pm.z
			if fz > -0.06 and fz < float(c[1]) + 0.06 and absf(pm.y - top) < absf(toca[0]):
				toca = [pm.y - top, sd, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_" + sd))).origin.y - top, fz]
		if d.va >= 0 and d.cae < 0: d.palma.append(toca)
		if caso != "" and d.va >= 0 and d.cae < 0: print("M %d palma %s %.3f a %.2f | hombro +%.2f | cadera +%.2f z %.2f | raíz %+.2f esqueleto hombro l %+.2f r %+.2f malla l %+.2f r %+.2f s %.2f %s" % [f - d.va, toca[1], toca[0], toca[3], toca[2], pel.y - top, z0 - pel.z, player.global_position.y - top, rig.joints.shoulder_l.global_position.y - top, rig.joints.shoulder_r.global_position.y - top, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_l"))).origin.y - top, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("upperarm_r"))).origin.y - top, player.vault_progress() if player.state == S.VAULT else 0.0, player.vault.get("hands", "") if f == d.va + 2 else ""])
		if OS.has_environment("PASO") and (player.apoyo_lat.activo or player.empuje.activo): print("PASO %d raiz %.3f %.3f pivot %.3f %.3f pel %.3f nuca %.3f u %.2f cad %.3f esp %.2f ma %s flim %s" % [f, -player.global_position.z, player.global_position.y, -rig.pivot.global_position.z, rig.pivot.global_position.y, -pel.z, -(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("neck_01"))).origin.z, player.apoyo_lat.avance(), -(rig.joints.hip_l as Node3D).global_position.z, (rig.joints.spine as Node3D).rotation.x, rig.mocap_active, rig.contact_w])
		var qs := []
		for b: int in ids: qs.append(sk.get_bone_pose_rotation(b))
		var giro := 0.0
		var peor := [0.0, ""]
		if d.q.size():
			for i in ids.size():
				var a: float = rad_to_deg((d.q[-1][i] as Quaternion).angle_to(qs[i]))
				if i < 8: giro += a / 8.0
				if a > peor[0]: peor = [a, HUESOS[i]]
			var gp := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).basis.get_rotation_quaternion()
			giro += rad_to_deg((d["gp"] as Quaternion if d.has("gp") else gp).angle_to(gp)) * 0.5      # el cuerpo entero girando también es moverse
			d["gp"] = gp
		d.q.append(qs); d.g.append([giro, peor]), Vector3(1, 0.1, -0.25), func(): return d.va >= 0 and (d.cae < 0 or f < d.cae + (76 if OS.has_environment("LARGO") else 24)), 3, 4.4, 70 if OS.has_environment("LARGO") else 40)
	RenderingServer.render_loop_enabled = false
	var i0: int = d.s.find(d.va)
	var i1: int = d.s.find(d.cae)
	var mal := []
	if i0 < 25 or i1 < 0 or bails > 0:
		mal.append("no lo hace")
		print("[FAIL] fluidez %s: %s %s" % [n, ", ".join(mal), str(moves)])
	else:
		var v := []
		var vy := []
		for i in d.z.size():
			var a := maxi(i - 1, 0)
			v.append((d.z[i] - d.z[a]) * 60.0)
			vy.append((d.y[i] - d.y[a]) * 60.0)
		var v0 := 0.0
		for i in range(i0 - 20, i0): v0 += v[i] / 20.0
		var vmin := [99.0, 0]
		var tir := [0.0, 0]
		var tiy := [0.0, 0]
		var quieto := [0, 0]
		var q := 0
		var hue := [0.0, "", 0]
		for i in range(i0, mini(i1 + 26, v.size() - 1)):
			var vm: float = (v[i - 1] + v[i] + v[i + 1]) / 3.0
			if vm < vmin[0]: vmin = [vm, i - i0]
			if absf(v[i + 1] - v[i]) > tir[0]: tir = [absf(v[i + 1] - v[i]), i - i0]
			if absf(vy[i + 1] - vy[i]) > tiy[0]: tiy = [absf(vy[i + 1] - vy[i]), i - i0]
			q = q + 1 if d.g[i][0] < 1.2 else 0
			if q > quieto[0]: quieto = [q, i - i0 - q + 1]
			if d.g[i][1][0] > hue[0]: hue = [d.g[i][1][0], d.g[i][1][1], i - i0]
		if caso != "":
			var li := ""
			for i in range(i0, mini(i1 + 26, v.size() - 1)): print("B %d %s %.1f %s rod_r %.0f rod_l %.0f mus_r %.0f" % [i - i0, d.g[i][1][1], d.g[i][1][0], "*" if i == i1 else ".", rad_to_deg((d.q[i][3] as Quaternion).get_angle()), rad_to_deg((d.q[i][2] as Quaternion).get_angle()), rad_to_deg((d.q[i][1] as Quaternion).get_angle())])
			for i in range(i0 - 2, mini(i1 + 26, v.size() - 1)): li += "%d:%.1f/%.1f/%.1f%s " % [i - i0, v[i], vy[i], d.g[i][0], "*" if i == i1 else ""]
			print("SERIE ", li)
		print("F %-17s carrera %.1f mínima %.1f (%2.0f%%, f%d) tirón %.1f f%d vert %.1f f%d quieto %d f%d hueso %.0f° %s f%d dura %d %s" % [n, v0, vmin[0], 100.0 * vmin[0] / v0, vmin[1], tir[0], tir[1], tiy[0], tiy[1], quieto[0], quieto[1], hue[0], hue[1], hue[2], i1 - i0, str(moves)])
		if vmin[0] < v0 * 0.72: mal.append("parón al %.0f%%" % (100.0 * vmin[0] / v0))
		if tir[0] > 1.6: mal.append("tirón de avance %.1f m/s" % tir[0])
		if quieto[0] > 4: mal.append("congelado %d fotogramas" % quieto[0])
		if hue[0] > (32.0 if String(hue[1]).begins_with("thigh") or String(hue[1]).begins_with("calf") else 46.0): mal.append("tirón de %s %.0f°" % [hue[1], hue[0]])
		print("[%s] fluidez %s: %s" % ["FAIL" if mal.size() else "OK", n, ", ".join(mal)])
	for i in range(get_child_count() - 1, cuerpos - 1, -1):
		var h := get_child(i)
		if h is StaticBody3D: h.free()
	solidos.resize(solidos.size() - (2 if c[0] > 0.0 else 1))
