extends "res://tests/movimiento/circuito.gd"
## SALTOS A UN PIE Y A DOS, contra todo tipo de obstáculos: qué pierna empuja, dónde cae y cómo recibe.
##   godot --headless --fixed-fps 60 res://tests/movimiento/saltos.tscn -- --solo=matriz [--tanda=i/n]

const OBST := {      # nombre: [alto, fondo, ancho]   (alto negativo = baja)
	"llano": [], "bordillo": [0.25, 3.0, 4.0], "cajon": [0.5, 1.2, 3.0], "bloque": [0.9, 2.5, 4.0], "murete": [0.75, 0.3, 4.0],
	"poste": [0.6, 0.4, 0.4], "valla": [1.0, 0.06, 4.0], "alto": [1.3, 3.0, 4.0], "medio": [1.0, 0.5, 4.0], "vallita": [0.7, 0.06, 4.0],
	"caja": [1.0, 1.0, 3.0], "larga": [1.0, 1.9, 3.0]}
const VEL := {"parado": 0.0, "andando": 0.45, "medio": 0.72, "corriendo": 1.0}

var caso := ""
func _escenario() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--caso="): caso = a.substr(7)
	super._escenario()

func hueso(n: String) -> Vector3:
	var sk := rig.human.skeleton
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin

func c_matriz() -> void:
	var k := 0
	for o: String in OBST:
		if o in ["medio", "vallita", "caja", "larga"]: continue
		for v: String in ["parado", "andando", "corriendo"]:
			for d: float in ([2.4] if o == "llano" else [0.8, 1.6, 2.6]):
				for pies in [1, 2]:
					k += 1
					if caso != "" and not caso in "%s,%s,%.1f,%d" % [o, v, d, pies]: continue
					if tanda.y > 0 and k % tanda.y != tanda.x: continue
					await _salto(o, v, d, pies, k)

## Los mismos obstáculos (y un muro medio) con el botón VAULT: ningún pie puede cruzar la pared.
func c_vaults() -> void:
	var k := 0
	for o: String in ["cajon", "bloque", "murete", "medio", "valla", "vallita"]:
		for v: String in ["andando", "medio", "corriendo"]:
			for d: float in [0.8, 1.3]:
				k += 1
				if caso != "" and not caso in "%s,%s,%.1f" % [o, v, d]: continue
				if tanda.y > 0 and k % tanda.y != tanda.x: continue
				await _salto(o, v, d, 0, k)

## KONG manteniendo SALTO: sale solo a su distancia, y los pies (hasta la puntera) pasan recogidos por encima.
func c_kongs() -> void:
	var k := 0
	for o: String in ["cajon", "murete", "medio", "valla", "caja", "larga", "bloque"]:
		for v: String in ["medio", "corriendo"]:
			for d: float in [0.6, 1.0, 3.0]:
				k += 1
				if caso != "" and not caso in "%s,%s,%.1f" % [o, v, d]: continue
				if tanda.y > 0 and k % tanda.y != tanda.x: continue
				await _salto(o, v, d, -1, k)

func _salto(o: String, v: String, dist: float, pies: int, k: int) -> void:
	var x := 210.0 + 0.0
	var z0 := -30.0
	var a: Array = OBST[o]
	var cuerpos := get_child_count()
	var nsol := solidos.size()
	# el suelo del circuito llega a 200 m: esta zona tiene el suyo
	caja(Vector3(x, -0.5, -20), Vector3(12, 1, 120), Color(0.45, 0.47, 0.5))
	if not a.is_empty(): caja(Vector3(x, a[0] * 0.5, z0 - a[1] * 0.5), Vector3(a[2], a[0], a[1]))
	var m: float = VEL[v]
	await pon(Vector3(x, 0.05, z0 + dist + (0.0 if m == 0.0 else 7.0)))
	var e := {"ant": [], "cuando": "", "salta": -1, "cae": -1, "sep": 0.0, "suelta": "", "ultimo": "", "toca": {}, "hondo": 0.0, "hq": "", "y": 0.0, "z": 0.0, "v": 0.0, "pies": Vector2.ZERO, "vs": 0.0, "rod": 180.0, "tipo": "", "aire": 0, "sube": 0.0, "fuera": 0}
	var est := {"ya": false, "n0": 0}
	var top: float = 0.0 if a.is_empty() else a[0]
	await corre("%s_%s_%.1f_%d" % [o, v, dist, pies], func(it, n):
		var falta := player.global_position.z - z0
		if not est.ya and (m == 0.0 and n > 10 or m > 0.0 and falta <= dist):
			est.ya = true
			est.n0 = n
			it.jump_pressed = pies > 0
			it.vault_pressed = pies == 0
			it.jump_pies = maxi(pies, 0)
			it.jump_charge = 0.05 if pies == 1 else 0.3
		it.kong_hold = pies < 0 and est.ya
		it.move = Vector2(0, m if m > 0.0 else (1.0 if est.ya and n < est.n0 + 40 else 0.0))
		if e.cae >= 0 and f > e.cae + 12: it.move = Vector2.ZERO, 520, func(): return e.cae >= 0 and f > e.cae + 70, func():
		var bl := hueso("ball_l")
		var br := hueso("ball_r")
		if est.ya and e.salta < 0:
			if player.state == S.GROUND: e.ultimo = ("I" if bl.y < 0.07 else "") + ("D" if br.y < 0.07 else "")
			else:
				e.salta = f
				e.suelta = e.ultimo
				e.vs = player.speed()
				e.tipo = player.air_kind if player.state == S.AIR else str(player.state)
		if e.salta >= 0 and e.cae < 0:
			e.aire += 1
			e.sube = maxf(e.sube, player.global_position.y)
			if e.aire == 5: e.sep = absf(bl.z - br.z)
			if player.state == S.GROUND or player.state == S.SKILL:
				e.cae = f
				e.y = player.global_position.y
				e.z = player.global_position.z - z0
				e.v = player.speed()
		if e.cae >= 0:
			for s: String in ["l", "r"]:
				var b := bl if s == "l" else br
				if not e.toca.has(s) and b.y < e.y + 0.07: e.toca[s] = f - e.cae
			if f < e.cae + 40:
				e.rod = minf(e.rod, 180.0 - rad_to_deg((hueso("calf_l") - hueso("thigh_l")).angle_to(hueso("foot_l") - hueso("calf_l"))))
		if e.salta >= 0:
			# el recorrido entero de cada punto, no fotogramas sueltos: a la carrera el pie cruza una valla fina entre dos
			var pts := [bl, br, hueso("foot_l"), hueso("foot_r"), bl + (bl - hueso("foot_l")).normalized() * 0.06, br + (br - hueso("foot_r")).normalized() * 0.06]
			for q in pts.size():
				var de: Vector3 = e.ant[q] if e.ant.size() else pts[q]
				for paso in 8:
					var b := de.lerp(pts[q], (paso + 1) / 8.0)
					for i in range(nsol + 1, solidos.size()):
						var c: AABB = solidos[i]
						if c.has_point(b):
							var h := c.end.y - b.y
							if c.size.z > 0.2: h = minf(h, minf(b.z - c.position.z, c.end.z - b.z))
							if h > e.hondo:
								e.hondo = h
								e.cuando = "%s s%.2f" % [["bl", "br", "fl", "fr", "tl", "tr"][q], player.vault_progress()]
			e.ant = pts, Vector3(1, 0.1, -0.25), func(): return est.ya and (e.cae < 0 or f < e.cae + 26), 5, 4.2, 16)
	RenderingServer.render_loop_enabled = false
	var qd: Dictionary = landings[-1] if landings.size() else {}
	print("S %-9s %-9s %.1f m  %d pie%s | sale %-2s sep %.2f %-9s v %.1f sube %.2f aire %2d | cae y %.2f z %+.2f v %.1f toca %s rod %3.0f dentro %.3f %s | fin z %+.2f y %.2f v %.1f est %d bails %d | %s" % [o, v, dist, pies, " " if pies == 1 else "s",
		e.suelta, e.sep, e.tipo, e.vs, e.sube, e.aire, e.y, e.z, e.v, str(e.toca).replace("\"", ""), e.rod, e.hondo, qd.get("quality", "-"), player.global_position.z - z0, player.global_position.y, player.speed(), player.state, bails, ",".join(moves)])
	# lo que no puede fallar: llega, cae flexionado, no se queda pegado delante y las piernas no se meten en el obstáculo
	var mal := []
	if bails > 0: mal.append("caída")
	if e.salta < 0 or e.cae < 0: mal.append("no salta")
	if top > 0.0 and player.global_position.z - z0 > 0.02: mal.append("se queda delante")
	if e.cae >= 0 and e.y > 0.2 and m == 0.0 and top < 1.2 and pies > 0 and e.rod > 135.0: mal.append("recepción tiesa")
	if e.hondo > (0.14 if pies > 0 else 0.08): mal.append("pie dentro %.2f (%s)" % [e.hondo, e.cuando])
	if m == 0.0 and e.salta >= 0 and top < 1.2 and pies > 0 and (e.sep > 0.25) != (pies == 1): mal.append("la batida no es de %d" % pies)
	print("[%s] salto %s %s %.1f m a %d: %s" % ["FAIL" if mal.size() else "OK", o, v, dist, pies, ", ".join(mal)])
	for i in range(get_child_count() - 1, cuerpos - 1, -1):
		var h := get_child(i)
		if h is StaticBody3D: h.free()
	solidos.resize(nsol)
