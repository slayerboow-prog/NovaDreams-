extends SceneTree
## Saca de la malla del atleta los puntos más salientes de cada hueso (en su propio espacio) para que
## AtletaChoque sepa hasta dónde llega de verdad cada dedo, el pie, la rodilla... Se vuelve a pasar si cambia el modelo:
##   godot --headless --path . -s tools/atleta/contorno.gd
func _init() -> void:
	var inst: Node3D = (load("res://assets/characters/atleta.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var por := {}
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or String(mi.name) in ["pelo", "cejas", "ojos"]:
			continue
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			if b.is_empty(): continue
			var k := b.size() / v.size()
			for i in v.size():
				var m := 0.0
				var q := 0
				for j in k:
					if w[i * k + j] > m:
						m = w[i * k + j]; q = b[i * k + j]
				var n := String(mi.skin.get_bind_name(q))
				if n == "": n = sk.get_bone_name(mi.skin.get_bind_bone(q))
				if n.begins_with("tela_"): continue
				if not por.has(n): por[n] = []
				por[n].append(mi.skin.get_bind_pose(q) * v[i])
	var dirs: Array[Vector3] = []
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if x != 0 or y != 0 or z != 0: dirs.append(Vector3(x, y, z).normalized())
	var out := "class_name AtletaContorno\nextends RefCounted\n## GENERADO por tools/atleta/contorno.gd: puntos salientes de la malla por hueso (espacio del hueso).\nconst PUNTOS := {\n"
	var total := 0
	for n in por:
		var el := {}
		for d in dirs:
			var mejor: Vector3 = por[n][0]
			for p: Vector3 in por[n]:
				if p.dot(d) > mejor.dot(d): mejor = p
			el[mejor.snapped(Vector3.ONE * 0.001)] = true
		var l := []
		for p: Vector3 in el:
			var cerca := false
			for o: Vector3 in l:
				if o.distance_to(p) < (0.006 if n.contains("_0") else 0.015): cerca = true
			if not cerca: l.append(p)
		total += l.size()
		out += "\t\"%s\": [%s],\n" % [n, ", ".join(l.map(func(p): return "Vector3(%.3f, %.3f, %.3f)" % [p.x, p.y, p.z]))]
	out += "}\n"
	FileAccess.open("res://scripts/player/atleta_contorno.gd", FileAccess.WRITE).store_string(out)
	print("puntos ", total, " huesos ", por.keys())
	quit()
