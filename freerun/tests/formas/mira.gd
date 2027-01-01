extends Node
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 30: await get_tree().process_frame
	var hm: HumanModel = game.rig.human
	print("modelo ", HumanModel.modelo)
	for mi: MeshInstance3D in hm.skeleton.find_children("*", "MeshInstance3D", true, false):
		var l := ""
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			l += "%s[%s] " % [(m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else str(m.get_class() if m else "nada"), mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else ""]
		print("MALLA ", mi.name, " vis ", mi.visible, " aabb ", mi.mesh.get_aabb().size.snappedf(0.01), " | ", l)
	var b := ""
	for i in hm.skeleton.get_bone_count(): b += hm.skeleton.get_bone_name(i) + " "
	print("HUESOS ", b.left(1400))
	get_tree().quit()
