extends SceneTree
## Une en cada sector las superficies del mismo material que venían separadas por capa (ambiente, estimado, real): una orden de dibujo en vez de tres.
## Lo de parkour añadido, los interiores y el subsuelo siguen aparte (se pueden distinguir y se encienden y apagan por su cuenta).
## uso: godot --headless --path . --script res://tools/barcelona/junta_capas.gd -- zona carpeta_de_salida   (deja los .scn sin comprimir; los comprime junta_capas.py)
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var d := "res://assets/barcelona/%s/" % a[0]; var antes := 0; var luego := 0; var n := 0
	for f in DirAccess.get_files_at(d):
		if not f.ends_with("_det.scn.br"): continue
		var t := a[1] + "/" + f.trim_suffix(".br"); var w := FileAccess.open(t, FileAccess.WRITE); w.store_buffer(FileAccess.get_file_as_bytes(d + f).decompress_dynamic(-1, FileAccess.COMPRESSION_BROTLI)); w.close()
		var r: Node = (ResourceLoader.load(t, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(); var G := {}; var cambia := false
		for m: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			antes += m.mesh.get_surface_count(); var p := String(m.name).split("_")
			if p[0] in ["ambiente", "estimado", "real"] and p.size() == 2: (G.get_or_add(p[1], []) as Array).append(m)
			else: luego += m.mesh.get_surface_count()
		for suf: String in G:
			var L: Array = G[suf]; var M := {}; var orden := []
			if L.size() < 2: luego += L[0].mesh.get_surface_count(); continue
			for m: MeshInstance3D in L:
				for i in m.mesh.get_surface_count():
					var mat: Material = m.mesh.surface_get_material(i); var k := (mat.resource_name if mat else "") + "|" + str(m.mesh.surface_get_format(i) & 0x1f)
					if not M.has(k): M[k] = [mat, []]; orden.append(k)
					M[k][1].append([m, i])
			var me := ArrayMesh.new()
			for k: String in orden:
				var st := SurfaceTool.new()
				for q: Array in M[k][1]: st.append_from(q[0].mesh, q[1], (q[0] as MeshInstance3D).transform)
				st.commit(me, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); me.surface_set_material(me.get_surface_count() - 1, M[k][0]); me.surface_set_name(me.get_surface_count() - 1, String(k).get_slice("|", 0))
			luego += me.get_surface_count(); var nu := MeshInstance3D.new(); nu.name = "capas_" + suf; nu.mesh = me; var pa: Node = L[0].get_parent()
			for m: Node in L: pa.remove_child(m); m.free()
			pa.add_child(nu); nu.name = "real_" + suf; nu.owner = r; cambia = true
		if cambia:
			n += 1; var q := PackedScene.new(); q.pack(r)
			if ResourceSaver.save(q, t) != OK: printerr("MAL ", f)
		else: DirAccess.remove_absolute(t)
		r.free()
	print("JUNTA %s: %d sectores, superficies %d -> %d" % [a[0], n, antes, luego]); quit()
