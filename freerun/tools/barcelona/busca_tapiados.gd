extends Node
## Busca dónde caben las cámaras tapiadas (BcnTapiados): suelo llano fuera de la calzada y del borde, sin tapar tiendas ni portales, paso alrededor y 7 m de carrera.
##   godot --headless --fixed-fps 60 res://tools/barcelona/busca_tapiados.tscn -- --abierto --lugar=rambla --out=fichero.json
const POR_BARRIO := 12           # el juego sortea unas pocas cada vez (BcnTapiados.A_LA_VEZ)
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

## Triángulos de calzada (asfalto y pasos pintados) de lo que hay cargado, por casillas de 8 m: ahí no se levanta nada
var calz := {}
func calzada(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("calz"): continue
		mi.set_meta("calz", true)
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null or not m.resource_name in ["suelo", "asfalto"]: continue
			var a := mi.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for q in range(0, x.size(), 3):
				var t := [mi.global_transform * v[x[q]], mi.global_transform * v[x[q + 1]], mi.global_transform * v[x[q + 2]]]
				var t2 := [Vector2(t[0].x, t[0].z), Vector2(t[1].x, t[1].z), Vector2(t[2].x, t[2].z)]
				var r2 := Rect2(t2[0], Vector2.ZERO).expand(t2[1]).expand(t2[2])
				if r2.size.x > 200.0 or r2.size.y > 200.0: continue
				for cx in range(int(floor(r2.position.x / 8.0)), int(floor(r2.end.x / 8.0)) + 1):
					for cz in range(int(floor(r2.position.y / 8.0)), int(floor(r2.end.y / 8.0)) + 1):
						var k := Vector2i(cx, cz)
						if not calz.has(k): calz[k] = []
						calz[k].append(t2)

func en_calzada(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for t in calz.get(Vector2i(int(floor(q.x / 8.0)), int(floor(q.y / 8.0))), []):
		if Geometry2D.point_is_inside_triangle(q, t[0], t[1], t[2]): return true
	return false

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
	for i in 20: await get_tree().physics_frame
	var d := r.distrito
	d.atleta = null
	g.player.process_mode = Node.PROCESS_MODE_DISABLED
	ex = [g.player.get_rid()]
	sp = g.player.get_world_3d().direct_space_state
	var m: Dictionary = d.man
	var im := (load(BcnDistrito.lugar + "mapa_alto.png") as Texture2D).get_image()
	var sue := func(x: float, z: float) -> float:
		var u := Vector2((x - m.mapa[0]) / m.mapa[2], (z - m.mapa[1]) / m.mapa[2])
		if u.x < 0.03 or u.y < 0.03 or u.x > 0.97 or u.y > 0.97: return INF
		return im.get_pixel(int(u.x * im.get_width()), int(u.y * im.get_height())).r * BcnDistrito._cota.y + BcnDistrito._cota.x
	var pegas: Array = []                 # [x, z, radio]: lo que no se puede tapar
	for e in m.tiendas: pegas.append([e[0], e[1], 3.4])
	for e in m.aberturas:
		if float(e[5]) == 0.0: pegas.append([e[0], e[2], 2.6])
	for e in m.pozos: pegas.append([e[0], e[2], 6.0])
	for e in m.ascensores: pegas.append([e[0], e[2], 6.0]); pegas.append([e[3], e[5], 6.0])
	for q in m.sitios:                    # junto a un monumento, no
		if "Arc de" in String(q.nombre) or "Basílica" in String(q.nombre) or "Catedral" in String(q.nombre): pegas.append([q.x, q.z, 42.0])
	for t in m.metro:
		for v in t.vias:
			for q in v:
				if absf(q[1] - sue.call(q[0], q[2])) < 4.0: pegas.append([q[0], q[2], 8.0])
	if m.secretos.has("simon"): pegas.append([m.secretos.simon[0], m.secretos.simon[1], 26.0])
	var bor: Array = m.contorno               # la valla del borde del mapa no es una fachada
	var al_borde := func(x: float, z: float) -> float:
		var md := INF
		for i in bor.size():
			var a := Vector2(bor[i][0], bor[i][1])
			var b := Vector2(bor[(i + 1) % bor.size()][0], bor[(i + 1) % bor.size()][1])
			md = minf(md, Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b).distance_to(Vector2(x, z)))
		return md
	var sa: Vector3 = r.cp[0]
	var L: Array = []
	var ks: Array = d.sectores.duplicate()
	var bocas := "--bocas" in OS.get_cmdline_user_args()      # bocas de metro (BcnBocas): una cerca de la salida y otra lejos
	var abierto := bocas or lu == "forum" or "--abierto" in OS.get_cmdline_user_args()      # sueltas, sin fachada detrás (explanadas y parques)
	var fino := "--fino" in OS.get_cmdline_user_args()
	for k: Vector2i in ks:
		var l := float(m.sector_m)
		var c := Vector3((k.x + 0.5) * l, 0, (k.y + 0.5) * l)
		if sue.call(c.x, c.z) == INF: continue
		c.y = sue.call(c.x, c.z)
		d.reparte(c, true)
		calzada(d)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var de_aqui := 0
		if fino and bocas and Vector2(c.x - sa.x, c.z - sa.z).length() > 190.0: continue
		var fi := 32 if fino else 14              # --fino: rejilla de 2 m, para barrios con poco sitio
		for ix in fi:
			for iz in fi:
				var o := c + Vector3((ix - (fi - 1) * 0.5) * l / fi, 0, (iz - (fi - 1) * 0.5) * l / fi)
				o.y = sue.call(o.x, o.z)
				if o.y == INF or de_aqui > 5: continue
				var s := rayo(o + Vector3.UP * 2.0, o + Vector3.DOWN * 1.5)
				if s.is_empty() or absf(s.position.y - o.y) > 0.8 or not rayo(o + Vector3.UP * 1.9, o + Vector3.UP * 45.0).is_empty(): continue
				o = s.position
				for a in 8:
					var dir := Vector3(sin(a * PI / 4.0), 0, cos(a * PI / 4.0))
					var n := -dir
					var h := {}
					if not abierto:
						h = rayo(o + Vector3.UP * 1.2, o + Vector3.UP * 1.2 + dir * 9.0)
						if h.is_empty() or absf(h.normal.y) > 0.05: continue
						n = (h.normal as Vector3).normalized()
					var fa: Vector3 = Vector3(h.position.x, o.y, h.position.z) if not abierto else o
					var g0 := atan2(n.x, n.z)
					var lado := Vector3(n.z, 0, -n.x)
					var puesta := false
					for co: float in ([0.0] if abierto else [0.0, 1.2, -1.2, 2.4, -2.4, 3.6, -3.6]):      # se corre a lo largo de la fachada hasta que cabe
						var base: Vector3 = fa + lado * co + n * (BcnTapiados.MEDIDA.z + 0.02)       # centro del hueco
						var malo := false
						for q in pegas:
							if Vector2(q[0] - base.x + n.x * 2.3, q[1] - base.z + n.z * 2.3).length() < float(q[2]) + 1.5: malo = true; break
						if malo or base.distance_to(sa) < (9.0 if bocas else 25.0) or al_borde.call(base.x - n.x * 4.6, base.z - n.z * 4.6) < 7.0: continue
						var sb := rayo(base + Vector3.UP * 2.0, base + Vector3.DOWN * 1.5)
						if sb.is_empty(): continue
						base.y = sb.position.y
						if not _vale(Transform3D(Basis(Vector3.UP, g0), base), abierto): continue
						if _moja(base): continue      # ni en el agua ni donde llegan las olas
						if [Vector3(-2.6, 0, 0), Vector3(2.6, 0, 0), Vector3(-2.6, 0, -4.6), Vector3(2.6, 0, -4.6), Vector3(0, 0, -2.3)].any(func(q): return en_calzada(Transform3D(Basis(Vector3.UP, g0), base) * q)): continue
						if abierto and not libre(Transform3D(Basis(Vector3.UP, g0), base), Vector3(0, 2.0, -2.8), Vector3(6.4 if fino else 8.0, 3.0, 6.0 if fino else 7.0)): continue      # paso alrededor
						var rin := 0          # cuántas paredes la rodean de cerca: cuanto más recogido, más escondida
						for ar in 12:
							var hh := rayo(base + Vector3.UP * 5.0, base + Vector3.UP * 5.0 + Vector3(sin(ar * TAU / 12.0), 0, cos(ar * TAU / 12.0)) * 16.0)
							if not hh.is_empty(): rin += 1
						L.append([base, g0, rin])
						de_aqui += 1
						puesta = true
						break
					if puesta: break
	print("TAPIADOS ", lu, " candidatos ", L.size(), " casillas de calzada ", calz.size())
	if bocas:
		var fr: Vector3 = r.cp[1]           # nunca en mitad de la vista con la que se empieza
		var ce := L.filter(func(q): return q[0].distance_to(sa) < 60.0 and ((q[0] - sa).dot(fr) < 2.0 or absf((q[0] - sa).cross(fr).y) > 9.0))
		if not ce.is_empty(): L = ce + L.filter(func(q): return q[0].distance_to(sa) > 130.0)
	elif abierto and lu != "forum":          # las más recogidas, siempre que queden bastantes para repartir
		L.sort_custom(func(a, b): return a[2] > b[2])
		var corte: int = L[mini(60, L.size() - 1)][2] if not L.is_empty() else 0
		L = L.filter(func(q): return q[2] >= corte)
		print("   rincones ", L.size(), " con ", corte, " paredes o más de 12")
	# la primera, a la vuelta de la esquina; las demás, repartidas y lejos unas de otras
	var el: Array = []
	L.sort_custom(func(a, b): return absf(a[0].distance_to(sa) - (16.0 if bocas else 50.0)) < absf(b[0].distance_to(sa) - (16.0 if bocas else 50.0)))
	if not L.is_empty(): el.append(L[0])
	while el.size() < (2 if bocas else POR_BARRIO) and el.size() < L.size():
		var mejor: Array = []
		var md := -INF
		for q in L:
			var cerca := INF
			for e in el: cerca = minf(cerca, q[0].distance_to(e[0]))
			cerca = minf(cerca, 150.0) - 0.15 * q[0].distance_to(sa)
			if cerca > md: md = cerca; mejor = q
		if el.any(func(e): return e[0].distance_to(mejor[0]) < 30.0): break
		el.append(mejor)
	var S: Array = []
	for e in el:
		var nom := "la calle"
		var nd := 1e9
		for q in m.sitios:
			var dq := Vector2(q.x - e[0].x, q.z - e[0].z).length()
			if dq < nd: nd = dq; nom = String(q.nombre)
		if nd > 75.0: nom = ""
		S.append([snappedf(e[0].x, 0.01), snappedf(e[0].y, 0.01), snappedf(e[0].z, 0.01), snappedf(e[1], 0.001), nom, int(e[0].distance_to(sa))])
		print("   ", S[-1], " a ", int(nd), " m de ", nom)
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(S))
	get_tree().quit()

var _ori: Image
var _ori_visto := false
func _moja(p: Vector3) -> bool:
	if not _ori_visto:
		_ori_visto = true
		var f := ProjectSettings.globalize_path(BcnDistrito.lugar + "mapa_orilla.png")
		if FileAccess.file_exists(f): _ori = Image.load_from_file(f)
	if _ori == null: return false
	var m: Vector3 = BcnDistrito._mapa
	var q := Vector2(p.x - m.x, p.z - m.y) / m.z * _ori.get_width()
	if q.x < 0 or q.y < 0 or q.x >= _ori.get_width() or q.y >= _ori.get_height(): return false
	return (_ori.get_pixelv(Vector2i(q)).r * 255.0 - 128.0) / 8.0 > -12.0


func _vale(t: Transform3D, abierto: bool) -> bool:
	var M := BcnTapiados.MEDIDA
	for x: float in [-2.6, 0.0, 2.6]:            # suelo llano bajo la caseta y en la carrera
		for z: float in [-4.2, -2.1, 0.0, 2.0, 4.5, 7.0]:
			if z > 0.0 and x != 0.0: continue
			var p := t * Vector3(x, 0, z)
			var s := rayo(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.0)
			if s.is_empty() or absf(s.position.y - t.origin.y) > (0.10 if z <= 0.0 and x == 0.0 else 0.28): return false
	if not abierto:                              # fachada plana y ciega detrás
		for x: float in [-2.4, -1.2, 1.2, 2.4]:
			for y: float in [0.7, 2.0, 3.3, 6.5]:      # a 6,5 m también hay fachada: la valla del borde del mapa no vale
				var a := t * Vector3(x, y, -M.z + 0.6)
				var h := rayo(a, a - t.basis.z * 1.0)
				if h.is_empty() or absf((a - h.position).length() - 0.62) > (0.30 if y < 4.0 else 0.39): return false
	return libre(t, Vector3(0, 2.0, -M.z * 0.5 + 0.2), Vector3(M.x + 0.1, 3.2, M.z - 0.5)) and libre(t, Vector3(0, 2.2, 3.7), Vector3(2.8, 3.6, 7.2)) \
		and rayo(t * Vector3(0, 1.5, 0.3), t * Vector3(0, 1.5, 10.5)).is_empty()
