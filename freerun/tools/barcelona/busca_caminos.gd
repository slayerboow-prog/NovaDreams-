extends Node
## Por dónde andan los peatones: desde la salida se inunda la calle a casillas de 1,5 m (escalones de hasta 40 cm y sitio para una persona) y se
## guarda la red en gente.bin: casilla (i, j), altura en cm y a qué vecinos se puede pasar.   -- --lugar=rambla [--out=res://...]
const C := 1.5
const DIR := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

func _ready() -> void:
	var lu := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): lu = a.substr(8)
	var g = load("res://scenes/main.tscn").instantiate()
	add_child(g)
	for k in 5: await get_tree().process_frame
	var r := BcnRun.entrar(g, lu)
	var d := r.distrito
	var p: PlayerController = g.player
	p.process_mode = Node.PROCESS_MODE_DISABLED
	d.set_physics_process(false)
	for k in d.sectores:
		if not d.cuerpos.has(k): d._choca(k)
	for k in 4: await get_tree().physics_frame
	var sp := p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	var rayo := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b, 1)
		q.exclude = ex
		return sp.intersect_ray(q)
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.75, 1.35, 0.75)
	var cabe := func(q: Vector3) -> bool:
		var s := PhysicsShapeQueryParameters3D.new()
		s.shape = caja
		s.collision_mask = 1
		s.exclude = ex
		s.transform = Transform3D(Basis(), q + Vector3.UP * 1.15)
		return sp.intersect_shape(s, 1).is_empty()
	# barrio con tráfico: la calzada no se pisa más que por los pasos de peatones
	var calz := {}
	if d.man.has("cruces") and BcnTrafico.hay():
		for l: Dictionary in BcnDistrito._json(BcnDistrito.lugar + "trafico.json"):
			for i in range(1, (l.p as Array).size()):
				var a := Vector2(l.p[i - 1][0], l.p[i - 1][2])
				var b := Vector2(l.p[i][0], l.p[i][2])
				var pe := (b - a).normalized().orthogonal()
				for t in ceili(a.distance_to(b) / 0.7) + 1:
					for o: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
						var q := a.lerp(b, minf(t * 0.7 / maxf(a.distance_to(b), 0.01), 1.0)) + pe * o
						calz[Vector2i(floori(q.x / C), floori(q.y / C))] = true
		for z: Array in d.man.cruces:
			var m := Vector2(z[0], z[1])
			var u := Vector2(z[2], z[3])
			for t in ceili(float(z[4]) / 0.6) + 7:
				for o: float in [-2.2, -1.5, -0.8, 0.0, 0.8, 1.5, 2.2]:
					var q := m + u * (t * 0.6 - float(z[4]) * 0.5 - 1.8) + u.orthogonal() * o
					calz.erase(Vector2i(floori(q.x / C), floori(q.y / C)))
	var N := {}                              # casilla -> altura
	var M := {}                              # casilla -> vecinos (4 bits)
	var sem: Array = [r.salida[0]]
	for q: Array in d.man.ruta: sem.append(Vector3(q[0], q[1], q[2]))
	for q: Array in d.man.get("tiendas", []):      # delante de cada tienda hay acera: así entran todas las manzanas, aunque la salida quede aislada
		var f := Vector3(q[0] + q[2] * 2.2, 0, q[1] + q[3] * 2.2)
		var h2: Dictionary = rayo.call(f + Vector3.UP * 90.0, f + Vector3.DOWN * 90.0)
		if not h2.is_empty(): sem.append(h2.position)
	var t0 := Time.get_ticks_msec()
	for o: Vector3 in sem:
		var k := Vector2i(floori(o.x / C), floori(o.z / C))
		if N.has(k) or calz.has(k): continue
		var c := Vector3((k.x + 0.5) * C, o.y, (k.y + 0.5) * C)
		var h: Dictionary = rayo.call(c + Vector3.UP * 1.5, c + Vector3.DOWN * 3.0)
		if h.is_empty() or (h.normal as Vector3).y < 0.85 or not cabe.call(h.position): continue
		N[k] = (h.position as Vector3).y
		M[k] = 0
		var cola: Array[Vector2i] = [k]
		var i := 0
		while i < cola.size():
			var a := cola[i]
			i += 1
			var pa := Vector3((a.x + 0.5) * C, N[a], (a.y + 0.5) * C)
			for w in 4:
				var b: Vector2i = a + DIR[w]
				if calz.has(b): continue
				var pb := Vector3((b.x + 0.5) * C, N[a], (b.y + 0.5) * C)
				if not N.has(b):
					var e: Dictionary = rayo.call(pb + Vector3.UP * 0.9, pb + Vector3.DOWN * 0.7)
					if e.is_empty() or (e.normal as Vector3).y < 0.85 or absf((e.position as Vector3).y - pa.y) > 0.4 or not cabe.call(e.position): continue
					N[b] = (e.position as Vector3).y
					M[b] = 0
					cola.append(b)
				if absf(float(N[b]) - pa.y) > 0.4: continue
				pb.y = N[b]
				var la := (pb - pa).normalized().cross(Vector3.UP) * 0.3
				var ok := true
				for hh: float in [0.45, 1.0, 1.6]:
					for s: float in [-1.0, 1.0]:
						if not (rayo.call(pa + la * s + Vector3.UP * hh, pb + la * s + Vector3.UP * hh) as Dictionary).is_empty(): ok = false
				var med: Dictionary = rayo.call((pa + pb) * 0.5 + Vector3.UP * 0.9, (pa + pb) * 0.5 + Vector3.DOWN * 0.8)
				if ok and not med.is_empty(): M[a] = int(M[a]) | (1 << w)
	# fuera las casillas sueltas o sin salida corta
	var b := StreamPeerBuffer.new()
	var n := 0
	for k: Vector2i in N:
		if M[k] == 0: continue
		b.put_16(k.x)
		b.put_16(k.y)
		b.put_16(roundi(float(N[k]) * 100.0))
		b.put_u8(M[k])
		n += 1
	var f := BcnDistrito.lugar + "gente.bin"
	FileAccess.open(f, FileAccess.WRITE).store_buffer(b.data_array.compress(FileAccess.COMPRESSION_GZIP))
	print("CAMINOS %s: %d casillas (%.0f m2) de %d · %.0f kB · %.0f s" % [lu, n, n * C * C, N.size(), FileAccess.get_file_as_bytes(f).size() / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()
