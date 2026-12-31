extends Node
## Une la parte lejana (base) de los sectores en una sola malla por material: j_base.scn. Dibujar cada sector por su lado eran cientos de
## órdenes por imagen, y eso es lo que más frena en un móvil. Se ve lo mismo.   godot --headless res://tools/barcelona/junta_bases.tscn -- --lugar=rambla

func _ready() -> void:
	var z := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lugar="): z = a.substr(8) + "/"
	if z == "/": z = ""
	var d := "res://assets/barcelona/" + z
	BcnDistrito.lugar = d
	var man: Dictionary = BcnDistrito._json(d + "distrito.json")
	var G := {}
	for s in man.sectores:
		var k := BcnBloques.de(Vector2i(int(s[0]), int(s[1])), int(man.por_bloque)) if man.has("por_bloque") else Vector2i.ZERO
		if not G.has(k): G[k] = []
		G[k].append(Vector2i(int(s[0]), int(s[1])))
	var antes := 0
	var tras := 0
	var bytes := 0
	var tris := 0
	for k: Vector2i in G:
		var J := {}                        # "clase|material" -> arrays unidos
		for s: Vector2i in G[k]:
			var f := BcnDistrito._ruta("s_%d_%d_base" % [s.x, s.y])
			if not ResourceLoader.exists(f): continue
			var e: Node = (load(f) as PackedScene).instantiate()
			for mi: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
				var x := mi.transform
				var pa := mi.get_parent()
				while pa is Node3D:
					x = (pa as Node3D).transform * x
					pa = pa.get_parent()
				for i in mi.mesh.get_surface_count():
					antes += 1
					var m := mi.mesh.surface_get_material(i)
					var c := ("parkour" if "parkour" in String(mi.name) else "real") + "|" + (m.resource_name if m else "piedra")
					var a := mi.mesh.surface_get_arrays(i)
					if not J.has(c): J[c] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "u": PackedVector2Array(), "i": PackedInt32Array()}
					var o: Dictionary = J[c]
					var b: int = o.v.size()
					var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
					o.v.append_array(x * v)
					var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
					o.n.append_array(Transform3D(x.basis.orthonormalized(), Vector3.ZERO) * nn)
					var cc = a[Mesh.ARRAY_COLOR]
					if cc == null or cc.size() != v.size():
						cc = PackedColorArray()
						cc.resize(v.size())
						cc.fill(Color.WHITE)
					o.c.append_array(cc)
					var uu = a[Mesh.ARRAY_TEX_UV]
					if uu == null or uu.size() != v.size():
						uu = PackedVector2Array()
						uu.resize(v.size())
					o.u.append_array(uu)
					var ii: PackedInt32Array = a[Mesh.ARRAY_INDEX]
					for q in ii.size(): ii[q] += b
					o.i.append_array(ii)
			e.free()
		var raiz := Node3D.new()
		raiz.name = "Base"
		for clase: String in ["real", "parkour"]:
			var im := ImporterMesh.new()
			for c: String in J:
				if not c.begins_with(clase + "|"): continue
				var o: Dictionary = J[c]
				tris += o.i.size() / 3
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = o.v; a[Mesh.ARRAY_NORMAL] = o.n; a[Mesh.ARRAY_COLOR] = o.c; a[Mesh.ARRAY_TEX_UV] = o.u; a[Mesh.ARRAY_INDEX] = o.i
				var m := StandardMaterial3D.new()
				m.resource_name = c.get_slice("|", 1)
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m, m.resource_name)      # sin comprimir: en 600 m, 16 bits serían 1 cm de error
			if im.get_surface_count() == 0: continue
			tras += im.get_surface_count()
			var mi := MeshInstance3D.new()
			mi.name = "%s_base" % clase
			mi.mesh = im.get_mesh()
			raiz.add_child(mi)
			mi.owner = raiz
		var ps := PackedScene.new()
		ps.pack(raiz)
		var f := d + ("j_%d_%d.scn" % [k.x, k.y] if man.has("por_bloque") else "j_base.scn")
		ResourceSaver.save(ps, f, ResourceSaver.FLAG_COMPRESS)
		bytes += FileAccess.get_file_as_bytes(f).size()
		raiz.free()
	print("BASES ", z, ": ", antes, " mallas de sector -> ", tras, " · tri ", tris, " · %.1f MB" % (bytes / 1e6))
	get_tree().quit()
