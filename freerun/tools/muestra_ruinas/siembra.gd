extends Node
## Siembra la hierba y los helechos de las Ruinas: puntos sobre el terreno que no tapa ninguna losa, con más mata al pie de los muros.
##   godot --headless --fixed-fps 60 res://tools/muestra_ruinas/siembra.tscn      → assets/ruinas/hierba.res
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game = load("res://scenes/main.tscn").instantiate(); add_child(game)
	await get_tree().process_frame
	var r := RuinasRun.entrar(game)
	for i in 10: await get_tree().physics_frame
	var rg := RandomNumberGenerator.new(); rg.seed = 31
	var e := r.root.get_world_3d().direct_space_state
	# lo que hay que poder ver: textos, piezas, palancas, luces de objetivo
	var clave: Array[Vector3] = []
	for n: Node in [r.pre, r.rel, r.cas, r.mec]:
		for q in n.find_children("*", "Node3D", true, false): clave.append((q as Node3D).global_position)
	for l: Array in RuinasRun.LUGARES + RuinasExteriores.PUNTOS.map(func(p: Array) -> Array: return [p[1]]): clave.append(l[0])
	# el terreno, triángulo a triángulo
	var tr: Array = []; var ac := PackedFloat32Array(); var a := 0.0
	for p: Array in (load("res://assets/ruinas/plaza.res") as Resource).get_meta("piezas"):
		if String(p[1]) != "ground" or float(p[4]) > 0.0: continue
		var s := (p[0] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = s[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = s[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3):
			var t := [v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]]
			var nn: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
			var c: Vector3 = (t[0] + t[1] + t[2]) / 3.0
			if absf(nn.normalized().y) < 0.8 or c.x < -150 or c.x > 85 or absf(c.z + 20.0) > 85: continue
			a += nn.length() * 0.5; ac.append(a); tr.append(t)
	print("terreno ", int(a), " m² en ", tr.size(), " triángulos · claves ", clave.size())
	var hierba := PackedFloat32Array(); var mata := PackedFloat32Array()
	var ruido := FastNoiseLite.new(); ruido.seed = 4; ruido.frequency = 0.045
	for k in 200000:
		if hierba.size() / 5 >= 30000: break
		var t: Array = tr[ac.bsearch(rg.randf() * a)]
		var u := rg.randf(); var w := rg.randf()
		if u + w > 1.0: u = 1.0 - u; w = 1.0 - w
		var p: Vector3 = t[0] + (t[1] - t[0]) * u + (t[2] - t[0]) * w
		var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.2, p + Vector3.DOWN * 0.6, 1))
		if h.is_empty() or absf((h.position as Vector3).y - p.y) > 0.07: continue            # debajo de una losa o de un muro
		var muro := 9.0
		for d in 6:
			var di := Vector3.RIGHT.rotated(Vector3.UP, d * TAU / 6.0)
			var m := e.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.45, p + Vector3.UP * 0.45 + di * 2.4, 1))
			if not m.is_empty(): muro = minf(muro, (m.position as Vector3).distance_to(p + Vector3.UP * 0.45))
		if muro < 0.18: continue
		var den := clampf(ruido.get_noise_2d(p.x, p.z) * 1.6 + 0.42 + (0.45 if muro < 1.6 else 0.0), 0.04, 1.0)
		if rg.randf() > den: continue
		if clave.any(func(c: Vector3) -> bool: return c.distance_squared_to(p) < 1.7): continue
		if muro < 1.5 and rg.randf() < 0.16 and mata.size() / 5 < 520: mata.append_array([p.x, p.y, p.z, rg.randf_range(0.8, 1.7), rg.randf() * TAU])
		else: hierba.append_array([p.x, p.y, p.z, rg.randf_range(0.65, 1.25) * (1.25 if muro < 1.6 else 1.0), rg.randf() * TAU])
	var o := Resource.new()
	# las mallas de los helechos, del mirador
	var dm := DimMirador.new()
	dm._h = JSON.parse_string(FileAccess.get_file_as_string(DimMirador.DE + "mirador.json"))
	var dat := FileAccess.get_file_as_bytes(DimMirador.DE + "mirador.bin").decompress(int(dm._h.bytes), FileAccess.COMPRESSION_DEFLATE)
	o.set_meta("mallas", ["helecho0", "helecho1", "helecho2", "helecho3", "mata0", "mata1"].map(func(k: String) -> Array: return [dm._malla(dat, k), k.left(-1)]))
	dm.free()
	o.set_meta("hierba", hierba); o.set_meta("mata", mata)
	ResourceSaver.save(o, "res://assets/ruinas/hierba.res", ResourceSaver.FLAG_COMPRESS)
	print("hierba ", hierba.size() / 5, " · matas ", mata.size() / 5)
	get_tree().quit()
