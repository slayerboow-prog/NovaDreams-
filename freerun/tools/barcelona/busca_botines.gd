extends Node
## Busca paredes interiores donde cabe un cuarto de BcnBotines (edificios huecos; en el Fòrum, muros de hormigón al aire libre).
##   godot --headless --fixed-fps 60 res://tools/barcelona/busca_botines.tscn -- --lugar=rambla --out=fichero.json
const CUANTOS := 10
const CLASES := [1, 2, 0, 1, 3, 2, 0, 1, 2, 0]
var sp: PhysicsDirectSpaceState3D
var ex: Array[RID] = []

func rayo(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = ex
	return sp.intersect_ray(q)

func libre(t: Transform3D, centro: Vector3, tam: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := BoxShape3D.new()
	s.size = tam
	q.shape = s
	q.collision_mask = 1
	q.exclude = ex
	q.transform = Transform3D(t.basis, t * centro)
	return sp.intersect_shape(q, 1).is_empty()

func _ready() -> void:
	var lu := ""
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
		if a.begins_with("--out="): out = a.substr(6)
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for i in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, lu)
	for i in 10: await get_tree().physics_frame
	r.distrito.atleta = null
	g.player.process_mode = Node.PROCESS_MODE_DISABLED
	ex = [g.player.get_rid()]
	sp = g.player.get_world_3d().direct_space_state
	var m: Dictionary = r.distrito.man
	var P: Array = []                    # [punto dentro de una planta, edificio]
	if lu == "forum":
		for k: Vector2i in r.distrito.sectores:
			for i in 16:
				var c := Vector3((k.x + (i % 4 + 0.5) / 4.0) * m.sector_m, 0, (k.y + (i / 4 + 0.5) / 4.0) * m.sector_m)
				P.append([c, P.size()])
	else:                                # cada hueco de forjado marca una planta de un edificio
		var ed := -1
		var ant := Vector2(INF, INF)
		for h in m.agujeros:
			var v := Vector2(h[0], h[2])
			if v.distance_to(ant) > 14.0: ed += 1
			ant = v
			P.append([Vector3(h[0], h[1], h[2]), ed])
	var L: Array = []
	for q in P:
		var o: Vector3 = q[0]
		r.distrito.reparte(o, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if lu == "forum":
			var s := rayo(o + Vector3.UP * 30.0, o + Vector3.DOWN * 12.0)
			if s.is_empty() or (s.position as Vector3).y < float(m.mar) + 1.0: continue
			o = s.position
		var mejor: Array = []
		for ix in range(-3, 4):
			for iz in range(-3, 4):
				var c := o + Vector3(ix * 1.7, 1.2, iz * 1.7)
				var su := rayo(c, c + Vector3.DOWN * 1.6)
				if su.is_empty() or absf(su.position.y - o.y) > 0.3: continue
				if lu != "forum" and rayo(c, c + Vector3.UP * 2.6).is_empty(): continue      # sin techo no es interior
				for a in 16:
					var dir := Vector3(sin(a * TAU / 16.0), 0, cos(a * TAU / 16.0))
					var h := rayo(c, c + dir * 6.0)
					if h.is_empty() or absf(h.normal.y) > 0.05: continue
					var n: Vector3 = h.normal
					var b: Vector3 = Vector3(h.position.x, su.position.y, h.position.z) + n * (BcnBotines.MEDIDA.z + 0.03)
					var t := Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), b)
					if not _vale(t, m): continue
					var nota := b.distance_to(o)       # cuanto más lejos del hueco de subir, mejor
					if mejor.is_empty() or nota > mejor[2]: mejor = [b, atan2(n.x, n.z), nota]
		if not mejor.is_empty(): L.append([mejor[0], mejor[1], q[1]])
	print("BOTINES ", lu, " plantas ", P.size(), " cuartos posibles ", L.size())
	var el: Array = []
	var sa: Vector3 = r.cp[0]
	while el.size() < CUANTOS:
		var mejor: Array = []
		var md := -INF
		for q in L:
			if q in el: continue
			var cerca := 120.0
			var mismo := 0
			for e in el:
				cerca = minf(cerca, q[0].distance_to(e[0]))
				if e[2] == q[2]: mismo += 1
			if mismo > 1 or cerca < 3.0: continue
			var nota: float = cerca - 0.12 * q[0].distance_to(sa) - mismo * 40.0
			if nota > md: md = nota; mejor = q
		if mejor.is_empty(): break
		el.append(mejor)
	var S: Array = []
	for i in el.size():
		var e: Array = el[i]
		var ent: Array = []              # la entrada a pie de calle más cercana del mismo edificio, para la cruz de tiza
		var nd := 22.0
		for q in m.aberturas:
			var dq := Vector2(q[0] - e[0].x, q[2] - e[0].z).length()
			if float(q[5]) == 0.0 and dq < nd:
				nd = dq
				ent = [snappedf(q[0] + q[3] * 0.17 + q[4] * 1.15, 0.01), snappedf(q[1] + 1.45, 0.01), snappedf(q[2] + q[4] * 0.17 - q[3] * 1.15, 0.01), q[3], q[4]]
		S.append([snappedf(e[0].x, 0.01), snappedf(e[0].y, 0.01), snappedf(e[0].z, 0.01), snappedf(e[1], 0.001), CLASES[i], ent])
		print("   ", S[-1])
	if out != "": FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(S))
	get_tree().quit()

func _vale(t: Transform3D, m: Dictionary) -> bool:
	var M := BcnBotines.MEDIDA
	for x: float in [-0.8, 0.0, 0.8]:
		for z: float in [-1.45, -0.7, 0.1, 1.0, 1.9]:            # suelo entero: ni huecos ni escalones
			if z > 0.5 and x != 0.0: continue
			var p := t * Vector3(x, 0.8, z)
			var s := rayo(p, p + Vector3.DOWN * 1.2)
			if s.is_empty() or absf(s.position.y - t.origin.y) > 0.06: return false
	for x: float in [-0.75, 0.75]:                              # pared detrás, sin ventana
		for y: float in [0.5, 1.4, 2.2]:
			var a := t * Vector3(x, y, -M.z + 0.4)
			var h := rayo(a, a - t.basis.z * 0.8)
			if h.is_empty() or absf((a - h.position).length() - 0.43) > 0.12: return false
	for q in m.aberturas:
		var c := t * Vector3(0, 0, -0.8)
		if absf(q[1] - t.origin.y) < 1.5 and Vector2(q[0] - c.x, q[2] - c.z).length() < 1.9: return false
	return libre(t, Vector3(0, M.y * 0.5 + 0.06, -M.z * 0.5), Vector3(M.x - 0.02, M.y - 0.1, M.z)) and libre(t, Vector3(0, 1.1, 1.2), Vector3(1.1, 1.9, 2.2))
