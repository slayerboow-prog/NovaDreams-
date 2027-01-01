extends Node
## Vuelca las mallas del atleta (postura de reposo, UV y pesos) para dibujar encima los mapas de energía: tools/formas/mapas.py
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	var out := "user://formas"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		if a == "--sebas": HumanModel.modelo = HumanModel.SEBAS
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 20: await get_tree().process_frame
	var hm: HumanModel = game.rig.human
	var sk := hm.skeleton
	var info := {"huesos": {}, "mallas": {}}
	for i in sk.get_bone_count():
		var o := sk.get_bone_global_rest(i)
		info.huesos[sk.get_bone_name(i)] = [o.origin.x, o.origin.y, o.origin.z]
	info["padres"] = {}
	for i in sk.get_bone_count(): info.padres[sk.get_bone_name(i)] = sk.get_bone_name(sk.get_bone_parent(i)) if sk.get_bone_parent(i) >= 0 else ""
	info["enlaces"] = []                                  # hueso de cada índice de la piel
	var piel := (sk.find_child("piel", true, false) as MeshInstance3D).skin
	for i in piel.get_bind_count(): info.enlaces.append(String(piel.get_bind_name(i)) if piel.get_bind_name(i) != &"" else sk.get_bone_name(piel.get_bind_bone(i)))
	for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n.begins_with("@") or n == "cejas": continue
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			var id := "%s_%d" % [n, s]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for par: Array in [["v", v.to_byte_array()], ["n", nr.to_byte_array()], ["uv", uv.to_byte_array()], ["i", ix.to_byte_array()], ["b", PackedInt32Array(a[Mesh.ARRAY_BONES]).to_byte_array()], ["w", PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS]).to_byte_array()]]:
				var f := FileAccess.open("%s/%s.%s" % [out, id, par[0]], FileAccess.WRITE)
				f.store_buffer(par[1]); f.close()
			var m := mi.get_active_material(s)
			info.mallas[id] = {"v": v.size(), "i": ix.size(), "mat": (m as ShaderMaterial).shader.resource_path if m is ShaderMaterial else "", "aabb": str(mi.mesh.get_aabb())}
	var g := FileAccess.open(out + "/info.json", FileAccess.WRITE)
	g.store_string(JSON.stringify(info, "\t")); g.close()
	get_tree().quit()
