extends SceneTree
## Quita la malla de sombra (copia que solo ahorra trabajo en el pase de sombras) y comprime a tope. uso: carpeta con los .scn en res://ent -> res://sal
func _init():
	var a := 0; var b := 0
	for f in DirAccess.get_files_at("res://ent"):
		if not f.ends_with(".scn"): continue
		var n: Node = (load("res://ent/" + f) as PackedScene).instantiate(); var tri := 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): (m.mesh as ArrayMesh).shadow_mesh = null
		var q := PackedScene.new(); q.pack(n)
		if ResourceSaver.save(q, "res://sal/" + f, ResourceSaver.FLAG_COMPRESS) != OK: print("MAL ", f)
		a += FileAccess.get_file_as_bytes("res://ent/" + f).size(); b += FileAccess.get_file_as_bytes("res://sal/" + f).size(); n.free()
	print("ALIGERA %.1f -> %.1f MB" % [a / 1e6, b / 1e6]); quit()
