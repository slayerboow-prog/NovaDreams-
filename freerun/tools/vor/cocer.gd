extends SceneTree
## Monta las cintas de energía de VOR: assets/vor/filamentos.bin (lo escribe modelo.py) → assets/vor/filamentos.res
##   godot --headless --path . -s tools/vor/cocer.gd
func _init() -> void:
	var f := FileAccess.open("res://assets/vor/filamentos.bin", FileAccess.READ)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	var tot := f.get_32()
	for i in tot:
		var m := f.get_32(); var tipo := f.get_32()
		var w := f.get_float(); var va := f.get_float(); var br := f.get_float(); var lum := f.get_float()
		var p := PackedVector3Array()
		for k in m: p.append(Vector3(f.get_float(), f.get_float(), f.get_float()))
		var b := v.size()
		for k in m:
			var t := (p[mini(k + 1, m - 1)] - p[maxi(k - 1, 0)]).normalized(); var u := float(k) / (m - 1)
			var peso := lerpf(-1.0 - br, 1.0, u) if br < 0.0 else br        # br < 0: recorre el brazo desde (-1 - br)
			for s in [-1.0, 1.0]:
				v.append(p[k]); n.append(t); uv.append(Vector2(s, u)); uv2.append(Vector2(w, fposmod(i * 0.61803, 1.0))); c.append(Color(lum / 4.0, va / 2.0, peso, tipo / 4.0))
			if k < m - 1: ix.append_array([b + k * 2, b + k * 2 + 1, b + k * 2 + 2, b + k * 2 + 2, b + k * 2 + 1, b + k * 2 + 3])
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	me.custom_aabb = AABB(Vector3(-120, -40, -120), Vector3(240, 420, 240))
	print("filamentos: ", tot, " vértices ", v.size(), " error ", ResourceSaver.save(me, "res://assets/vor/filamentos.res", ResourceSaver.FLAG_COMPRESS))
	quit()
