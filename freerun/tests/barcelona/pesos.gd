extends Node
func _ready() -> void:
	BcnDistrito.lugar = "res://assets/barcelona/"; var T := {}
	for f in DirAccess.get_files_at("res://assets/barcelona/"):
		if f.begins_with("pieza_") and f.ends_with(".glb"):
			var n := f.substr(6, f.length() - 10); var e: Node = (load("res://assets/barcelona/" + f) as PackedScene).instantiate(); var m: Mesh = (e.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; var t := 0; var lo := []
			for i in m.get_surface_count():
				t += m.surface_get_array_index_len(i) / 3; var d = RenderingServer.mesh_get_surface(m.get_rid(), i); lo.append((d.get("lods", []) as Array).size())
			T[n] = [t, m.get_surface_count(), lo]; e.free()
	for z in ["", "rambla/", "fabra/", "macba/", "forum/", "arc/", "sagrada_f/"]:
		var man: Dictionary = BcnDistrito._json("res://assets/barcelona/" + z + "distrito.json"); var best := {}
		for k in man.sectores:
			var d: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://assets/barcelona/%ss_%d_%d.bin" % [z, k[0], k[1]]).decompress_dynamic(-1, 3))
			for n in d.piezas: best[n] = best.get(n, 0) + d.piezas[n][0].size() / 8
		var L := []
		for n in best: if T.has(n): L.append([best[n] * T[n][0] / 1000, n, best[n], T[n][0]])
		L.sort_custom(func(a, b): return a[0] > b[0]); print("PESO ", z, " (k tri en total, clase, cuántos, tri cada uno): ", L.slice(0, 9))
	print("PESO superficies y niveles: ", ["a4b", "platano", "moto", "naranjo", "palmera", "maceta", "silla", "farol_pared", "puesto", "colgante"].map(func(n): return [n, T[n]]))
	get_tree().quit()
