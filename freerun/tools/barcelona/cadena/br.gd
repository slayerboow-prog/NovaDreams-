extends SceneTree
func _init():
	for f in DirAccess.get_files_at("res://ent"):
		var q := PackedScene.new(); var n: Node = (load("res://ent/" + f) as PackedScene).instantiate(); q.pack(n)
		if ResourceSaver.save(q, "res://sal/" + f) != OK: print("MAL ", f)
		n.free()
	quit()
